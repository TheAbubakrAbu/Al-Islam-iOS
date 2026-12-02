import XCTest
@testable import iPhone

/// The chains of narrators (HadithChains.swift): the app decodes from the shipped pack exactly the names
/// and words of transmission that Scripts/build_hadith_chains.py read (its generated
/// `HadithChainSamples`), out of the very narration the reader sees, and builds a diagram from them.
final class HadithChainsTests: XCTestCase {
    private func book(_ slug: String) throws -> HadithBookData {
        let url = try XCTUnwrap(HadithPack.bundledURL(slug), slug)
        return HadithBookData(pack: try XCTUnwrap(HadithPack(slug: slug, url: url), slug))
    }

    private func flatten(_ column: [(String, [String])]) -> [String] {
        column.map { "\($0.0)|\($0.1.joined(separator: "+"))" }
    }

    func testDecoderMatchesTheScript() throws {
        XCTAssertGreaterThan(HadithChainSamples.all.count, 20)
        var books: [String: HadithBookData] = [:]
        for sample in HadithChainSamples.all {
            let data = try books[sample.slug] ?? book(sample.slug)
            books[sample.slug] = data
            let hadith = try XCTUnwrap(data.hadith(numbered: sample.idInBook), "\(sample.slug) \(sample.idInBook)")
            let parsed = try XCTUnwrap(HadithChainDecoder.parse(sample.code), sample.code)
            let words = HadithChainDecoder.tokens(hadith.arabic)
            XCTAssertEqual(parsed.tokenCount, words.count, "\(sample.slug) \(sample.idInBook): the narration's words moved")
            let columns = HadithChainDecoder.columns(parsed, words)
            XCTAssertEqual(flatten(columns.top), sample.top, "\(sample.slug) \(sample.idInBook)")
            XCTAssertEqual(columns.branches.map(flatten), sample.branches, "\(sample.slug) \(sample.idInBook)")
        }
    }

    private func pack() throws -> HadithChainPack {
        let url = try XCTUnwrap(HadithChainPack.bundledURL(), "HadithChains.qpk is not bundled")
        return try XCTUnwrap(HadithChainPack(url: url), "HadithChains.qpk does not open")
    }

    func testEveryBookOfThePackReadsBackInOrder() throws {
        let pack = try pack()
        // Hadith-JSON-Engine's chains (Scripts/import_engine_chains.py, 2026-12-01): 18 books.
        XCTAssertEqual(pack.books.count, 18)
        XCTAssertGreaterThan(pack.chainCount, 70_000)
        var total = 0
        for (slug, book) in pack.books {
            let chains = pack.chains(slug: slug)
            XCTAssertEqual(chains.count, book.count, slug)
            XCTAssertEqual(chains.map(\.idInBook), chains.map(\.idInBook).sorted(), slug)
            XCTAssertTrue(chains.allSatisfy { HadithChainDecoder.parse($0.code) != nil }, slug)
            total += chains.count
        }
        XCTAssertEqual(total, pack.chainCount)
        XCTAssertNil(pack.code(slug: "bukhari", idInBook: 0))
        XCTAssertFalse(pack.contains(slug: "shahwaliullah40", idInBook: 1))
    }

    /// The engine's three marks: a chain its compiler gives without a link of his own ("s"), drawn with
    /// a gap above him; Abdullah ibn Ahmad at the foot of his own additions ("f"); and "وعنها", shown
    /// by the name of the Companion of the row before ("p").
    func testTheEnginesMarks() throws {
        let suspended = try XCTUnwrap(HadithChainDecoder.parse("189s:1.3.0@67"))
        XCTAssertTrue(suspended.suspended)
        XCTAssertNil(suspended.foot)
        XCTAssertEqual(suspended.tokenCount, 189)
        let foot = try XCTUnwrap(HadithChainDecoder.parse("48f1.2:5.8.4@667|10.12.9@268!33"))
        XCTAssertEqual(foot.foot, 1...2)
        XCTAssertFalse(foot.suspended)
        let pronoun = try XCTUnwrap(HadithChainDecoder.parse("29s:0.0.0p@2"))
        XCTAssertTrue(pronoun.shared[0][0].pronoun)
        XCTAssertEqual(pronoun.shared[0][0].narrator, 2)
        XCTAssertNil(HadithChainDecoder.parse("12x:1.2.0"))
        for sample in HadithChainSamples.all where !["bukhari", "muslim", "abudawud", "nasai", "malik", "tirmidhi"].contains(sample.slug) {
            let data = try book(sample.slug)
            let hadith = try XCTUnwrap(data.hadith(numbered: sample.idInBook), "\(sample.slug) \(sample.idInBook)")
            let parsed = try XCTUnwrap(HadithChainDecoder.parse(sample.code))
            let chain = try XCTUnwrap(HadithChainStore.shared.chain(slug: sample.slug, idInBook: sample.idInBook,
                                                                    arabic: hadith.arabic, bookTitle: sample.slug), sample.code)
            XCTAssertEqual(chain.suspended, parsed.suspended, sample.code)
            if parsed.foot != nil {
                XCTAssertEqual(chain.bottom.first?.nodes.first?.arabic, "عَبدُ اللَّهِ بنُ أَحمَدَ")
            }
            if let node = parsed.shared.flatMap({ $0 }).first(where: \.pronoun), let id = node.narrator {
                let profile = try XCTUnwrap(HadithNarratorStore.shared.profile(id: id))
                XCTAssertTrue(chain.top.flatMap(\.nodes).contains { $0.arabic == profile.name }, sample.code)
            }
        }
    }

    /// The binary search finds, for every sample, exactly the code the script wrote for it.
    func testThePackHoldsTheScriptsCodes() throws {
        let pack = try pack()
        for sample in HadithChainSamples.all {
            XCTAssertTrue(pack.contains(slug: sample.slug, idInBook: sample.idInBook), "\(sample.slug) \(sample.idInBook)")
            XCTAssertEqual(pack.code(slug: sample.slug, idInBook: sample.idInBook), sample.code, "\(sample.slug) \(sample.idInBook)")
        }
    }

    func testPackLoadsAndEveryChainFitsItsNarration() throws {
        // Every chain of al-Bukhari decodes against its row: none was read from different words.
        let bukhari = try book("bukhari")
        let chains = try pack().chains(slug: "bukhari")
        XCTAssertGreaterThan(chains.count, 5_000)
        var drawn = 0
        for (id, code) in chains {
            let hadith = try XCTUnwrap(bukhari.hadith(numbered: id))
            if HadithChainDecoder.chain(code: code, arabic: hadith.arabic, compilerArabic: "البُخَارِيُّ", bookTitle: "Sahih al-Bukhari") != nil {
                drawn += 1
            }
        }
        XCTAssertEqual(drawn, chains.count)
    }

    func testTheFirstHadithOfAlBukhari() throws {
        let hadith = try XCTUnwrap(try book("bukhari").hadith(numbered: 1))
        let chain = try XCTUnwrap(HadithChainStore.shared.chain(slug: "bukhari", idInBook: 1, arabic: hadith.arabic, bookTitle: "Sahih al-Bukhari"))
        XCTAssertTrue(HadithChainStore.shared.hasChain(slug: "bukhari", idInBook: 1))
        // The Prophet ﷺ, 'Umar, 'Alqamah, Muhammad ibn Ibrahim, Yahya ibn Sa'id, Sufyan, al-Humaydi.
        let names = chain.top.flatMap(\.nodes).map(\.arabic)
        XCTAssertEqual(names.count, 7)
        XCTAssertTrue(names[1].contains("عُمَرَ"))
        XCTAssertTrue(names.last?.contains("الْحُمَيْدِيُّ") == true)
        XCTAssertEqual(chain.bottom.first?.nodes.first?.arabic, "البُخَارِيُّ")
        XCTAssertEqual(chain.bottom.first?.title, "حَدَّثَنَا")
        // Every narrator named (the Prophet ﷺ and the collector aside) opens his page; the group of
        // chains that are this one is only there when another narration carries it.
        XCTAssertEqual(names.count - 1, chain.top.flatMap(\.nodes).compactMap(\.narratorID).count)
        let code = try XCTUnwrap(HadithChainStore.shared.pack?.code(slug: "bukhari", idInBook: 1))
        XCTAssertEqual(HadithChainDecoder.parse(code)?.group, HadithChainStore.shared.chainGroup(slug: "bukhari", idInBook: 1))
        // A memory warning empties the cache; the next question inflates the book again.
        HadithChainStore.shared.purge()
        XCTAssertTrue(HadithChainStore.shared.hasChain(slug: "bukhari", idInBook: 1))
    }

    func testAChainFromOtherWordsIsNotDrawn() throws {
        let code = try XCTUnwrap(HadithChainSamples.all.first?.code)
        XCTAssertNil(HadithChainDecoder.chain(code: code, arabic: "حَدَّثَنَا فُلاَنٌ", compilerArabic: "", bookTitle: ""))
    }

    // MARK: - The chain as one English line (the hadith row draws it beside its English)

    private func englishLine(_ slug: String, _ idInBook: Int) throws -> String? {
        let hadith = try XCTUnwrap(try book(slug).hadith(numbered: idInBook), "\(slug) \(idInBook)")
        return HadithChainStore.shared.englishLine(slug: slug, idInBook: idInBook, arabic: hadith.arabic)
    }

    func testTheEnglishLineReadsInTheOrderOfTheArabic() throws {
        // One road, from the collector's teacher up to the narrator below the last one: 'Umar opens
        // the hadith itself ("Narrated 'Umar bin Al-Khattab:"), so the line stops at 'Alqamah.
        // Since 2026-12-01 each name is its narrator page's, one person by sunnah.com's tags: Sufyan is
        // ibn Uyainah, and the "my father" of "حَدَّثَنَا أَبِي" is named, Mu'adh ibn Mu'adh.
        XCTAssertEqual(try englishLine("bukhari", 1),
                       "Al-Humaidi narrated to us, Sufyan ibn Uyainah narrated to us, Yahya ibn Sa'id narrated to us, Muhammad ibn Ibrahim at-Taimi informed me, he heard Alqamah ibn Waqqas")
        XCTAssertEqual(try englishLine("bukhari", 6058), "Qutaibah ibn Sa'id narrated to us, Hammad ibn Zaid narrated to us, from Kathir ibn Shinzir, from Ata'")
        XCTAssertEqual(try englishLine("muslim", 5840),
                       "Ubaidullah ibn Mu'adh al-Anbari narrated it to me, Mu'adh ibn Mu'adh narrated to us, Shu'bah narrated to us, from Muhammad ibn Ziyad")
    }

    func testTheEnglishLineReadsRoadByRoad() throws {
        // Two roads that each name the narrator where they meet, by their own word.
        XCTAssertEqual(try englishLine("muslim", 4892),
                       "Qutaibah ibn Sa'id narrated to us, al-Laith narrated to us; and Muhammad ibn Rumh narrated to me, al-Laith informed us, from Nafi'")
        // Three roads that name him once: "كُلُّهُمْ عَنْ عُبَيْدِ اللَّهِ".
        XCTAssertEqual(try englishLine("muslim", 1648),
                       "Abu Bakr ibn Abi Shaibah narrated to us, Abu Usamah narrated to us; and Muhammad ibn Abdullah ibn Numair narrated to us, Abdullah ibn Numair narrated to us; and Zuhair ibn Harb and Muhammad ibn al-Muthanna narrated to me, Yahya ibn Sa'id narrated to us; all from Ubaidullah ibn Umar, from Nafi'")
        // Two: "كِلاَهُمَا عَنْ نَافِعٍ".
        let both = try englishLine("muslim", 4965)
        XCTAssertEqual(both?.hasSuffix("ad-Dahhak ibn Uthman informed us; both from Nafi'"), true, both ?? "no line")
    }

    func testNoEnglishLineWhereItWouldBeAGuess() throws {
        // The roads meet at two narrators the text names road by road: which road heard which of
        // the two is not in the code, so nothing is written.
        XCTAssertNil(try englishLine("muslim", 6555))
        // Other words than the chain was read from.
        let code = try XCTUnwrap(HadithChainStore.shared.pack?.code(slug: "bukhari", idInBook: 1))
        let parsed = try XCTUnwrap(HadithChainDecoder.parse(code))
        XCTAssertNil(HadithChainDecoder.englishLine(parsed, arabic: "حَدَّثَنَا فُلاَنٌ", english: HadithIsnadEnglish(slug: "bukhari")))
    }

    func testEveryChainOfAlBukhariHasItsEnglishLine() throws {
        // Every narration the row cuts at its last narrator has the line to go with the cut, and
        // the line is English throughout: no name fell back to its Arabic, no generation is empty.
        let bukhari = try book("bukhari")
        let english = HadithIsnadEnglish(slug: "bukhari")
        var cut = 0
        for (id, code) in try pack().chains(slug: "bukhari") {
            let hadith = try XCTUnwrap(bukhari.hadith(numbered: id))
            let parsed = try XCTUnwrap(HadithChainDecoder.parse(code))
            guard HadithChainDecoder.matnStart(parsed, arabic: hadith.arabic) != nil else { continue }
            cut += 1
            // The one line left out on purpose (`englishLine`): roads that meet at two narrators the
            // text names road by road, where the code does not say which road heard which.
            if !parsed.branches.isEmpty, (parsed.shared.first?.count ?? 0) > 1,
               HadithChainDecoder.englishLine(parsed, arabic: hadith.arabic, english: english) == nil { continue }
            let line = try XCTUnwrap(HadithChainDecoder.englishLine(parsed, arabic: hadith.arabic, english: english), "bukhari \(id)")
            XCTAssertFalse(line.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) }, "bukhari \(id): \(line)")
            XCTAssertFalse(line.contains(", ,") || line.contains("  ") || line.hasSuffix(" "), "bukhari \(id): \(line)")
        }
        XCTAssertGreaterThan(cut, 5_000)
    }

    func testAWordOfTransmissionBesideAName() {
        XCTAssertEqual(HadithIsnadEnglish.phrase("Sufyan", transmission: "narrated to us"), "Sufyan narrated to us")
        XCTAssertEqual(HadithIsnadEnglish.phrase("Nafi'", transmission: "from"), "from Nafi'")
        XCTAssertEqual(HadithIsnadEnglish.phrase("Khilas", transmission: "I heard"), "I heard Khilas")
        XCTAssertEqual(HadithIsnadEnglish.phrase("Alqamah", transmission: "heard"), "he heard Alqamah")
        // The table's pronoun is the name itself once the name stands beside the word.
        XCTAssertEqual(HadithIsnadEnglish.phrase("Amrah", transmission: "she narrated to me"), "Amrah narrated to me")
        XCTAssertEqual(HadithIsnadEnglish.phrase("Urwah", transmission: "that he"), "that Urwah")
        XCTAssertEqual(HadithIsnadEnglish.phrase("Malik", transmission: ""), "Malik")
    }

    func testMyFatherAndUbayyAreToldApartByTheirVowels() {
        let english = HadithIsnadEnglish(slug: "bukhari")
        XCTAssertEqual(english.narrator(arabic: "أَبِي", id: nil), "my father")
        XCTAssertEqual(english.narrator(arabic: "أُبَيٍّ", id: nil), "Ubayy")
        XCTAssertEqual(english.narrator(arabic: "أبي", id: nil), "")
        XCTAssertEqual(english.narrator(arabic: "أَبِيهِ", id: nil), "his father")
        // Set in braces by the text (al-Bukhari 2464): the brace is punctuation, as in the script.
        XCTAssertEqual(english.narrator(arabic: "أَبِيهِ\u{200F}}\u{200F}", id: nil), "his father")
        XCTAssertEqual(english.transmission("\u{200F}{\u{200F}عَنْ"), "from")
    }
}

/// A hadith's share (ShareHadith.swift, ShareHadithChain.swift): the chain as its card draws it, down
/// or across, the tree of every chain, and the same in words.
final class HadithShareTests: XCTestCase {
    private func firstOfAlBukhari() throws -> (book: HadithCatalogBook, hadith: HadithBookData.Hadith, chain: IsnadChain) {
        let book = try XCTUnwrap(HadithCatalogBook.bySlug["bukhari"])
        let url = try XCTUnwrap(HadithPack.bundledURL("bukhari"))
        let data = HadithBookData(pack: try XCTUnwrap(HadithPack(slug: "bukhari", url: url)))
        let hadith = try XCTUnwrap(data.hadith(numbered: 1))
        let chain = try XCTUnwrap(HadithChainStore.shared.chain(slug: "bukhari", idInBook: 1, arabic: hadith.arabic,
                                                               bookTitle: book.englishTitle, english: true))
        return (book, hadith, chain)
    }

    /// A chain the collector gives by two roads: the Prophet ﷺ, a Companion, two roads of two, the collector.
    private var forked: IsnadChain {
        func layer(_ title: String, _ names: String...) -> IsnadLayer {
            IsnadLayer(title: title, nodes: names.map { IsnadNode(name: "Narrator \($0)", arabic: $0) })
        }
        return IsnadChain(
            top: [IsnadLayer(title: "", nodes: [IsnadNode(name: "The Messenger of Allah ﷺ", arabic: "رَسُولُ اللَّهِ ﷺ", role: .prophet)]),
                  layer("عَنْ", "أَنَس")],
            branches: [IsnadBranch(id: "a", highlighted: true, layers: [layer("عَنْ", "قَتَادَة"), layer("حَدَّثَنَا", "شُعْبَة")]),
                       IsnadBranch(id: "b", highlighted: true, layers: [layer("عَنْ", "ثَابِت"), layer("حَدَّثَنَا", "حَمَّاد")])],
            bottom: [layer("حَدَّثَنَا", "البُخَارِيّ")])
    }

    private let type = ShareChainType(arabicFontName: "")

    private func assertOnTheCard(_ drawing: ShareChainDrawing, file: StaticString = #filePath, line: UInt = #line) {
        let bounds = CGRect(origin: .zero, size: drawing.size).insetBy(dx: -0.5, dy: -0.5)
        for chip in drawing.chips {
            XCTAssertTrue(bounds.contains(chip.frame), "\(chip.arabic) at \(chip.frame) leaves \(drawing.size)", file: file, line: line)
            XCTAssertGreaterThan(chip.frame.width, 40, chip.arabic, file: file, line: line)
        }
        for (index, chip) in drawing.chips.enumerated() {
            for other in drawing.chips[(index + 1)...] {
                XCTAssertFalse(chip.frame.insetBy(dx: 1, dy: 1).intersects(other.frame), "\(chip.arabic) over \(other.arabic)", file: file, line: line)
            }
        }
    }

    private func count(_ chain: IsnadChain) -> Int {
        (chain.top + chain.branches.flatMap(\.layers) + chain.bottom).reduce(0) { $0 + $1.nodes.count }
    }

    func testAChainDrawnDownKeepsEveryNarratorOnTheCard() throws {
        let chain = try firstOfAlBukhari().chain
        let drawing = ShareChainDrawing.vertical(chain, width: 300, type: type)
        XCTAssertEqual(drawing.chips.count, count(chain))
        assertOnTheCard(drawing)
        // The Prophet ﷺ at the head and the collector at the foot, the two filled ends.
        let byHeight = drawing.chips.sorted { $0.frame.minY < $1.frame.minY }
        XCTAssertEqual(byHeight.first?.arabic, "رَسُولُ اللَّهِ ﷺ")
        XCTAssertEqual(byHeight.first?.style, .filled)
        XCTAssertEqual(byHeight.last?.style, .filled)
        XCTAssertEqual(byHeight.last?.detail, "Sahih al-Bukhari")
        // Every link below the head carries the word it was received by.
        XCTAssertFalse(drawing.labels.isEmpty)
    }

    func testAForkedChainIsDrawnRoadByRoad() {
        let down = ShareChainDrawing.vertical(forked, width: 300, type: type)
        XCTAssertEqual(down.chips.count, 7)
        assertOnTheCard(down)
        // The roads stand side by side, the first one at the right.
        let first = down.chips.first { $0.arabic == "قَتَادَة" }, second = down.chips.first { $0.arabic == "ثَابِت" }
        XCTAssertEqual(first?.frame.minY, second?.frame.minY)
        XCTAssertGreaterThan(first?.frame.minX ?? 0, second?.frame.maxX ?? .infinity)
    }

    func testTheTextNamesTheChainFromTheProphetToTheCompiler() throws {
        let chain = try firstOfAlBukhari().chain
        let across = HadithShareText.chainLines(chain, layout: .horizontal, english: true, hideTashkeel: false)
        XCTAssertFalse(across.contains("\n"))
        let names = across.components(separatedBy: " → ")
        XCTAssertEqual(names.count, count(chain))
        XCTAssertEqual(names.first, HadithIsnadEnglish.prophet)
        XCTAssertTrue(names.contains("Umar ibn al-Khattab") || names.contains { $0.contains("Umar") }, across)

        let down = HadithShareText.chainLines(chain, layout: .vertical, english: true, hideTashkeel: false)
        let lines = down.components(separatedBy: "\n")
        XCTAssertEqual(lines.count, names.count)
        XCTAssertEqual(lines.first, "1. \(HadithIsnadEnglish.prophet)")

        // Without the English the narration's own Arabic, read right to left.
        let arabic = HadithShareText.chainLines(chain, layout: .horizontal, english: false, hideTashkeel: true)
        XCTAssertTrue(arabic.hasPrefix("رسول الله ﷺ ← "), arabic)

        // Two roads: a line each across, a list each down.
        XCTAssertEqual(HadithShareText.chainLines(forked, layout: .horizontal, english: true, hideTashkeel: false)
                        .components(separatedBy: "\n").count, 2)
    }

    func testAShareDrawsTheNearestChainItHas() throws {
        let chain = try firstOfAlBukhari().chain
        var options = HadithShareOptions()
        var source = HadithShareSource()
        XCTAssertEqual(options.chain(for: source), .off)
        options.chain = .all
        XCTAssertEqual(options.chain(for: source), .off, "a narration with no chain draws none")
        source.chain = chain
        XCTAssertEqual(options.chain(for: source), .own, "no tree: its own chain")
        source.treeSummary = HadithIsnadTreesPack.Summary(tree: 7, narrations: 3, books: 2, chains: 3)
        XCTAssertEqual(options.chain(for: source), .all)
        options.chain = .own
        source.chain = nil
        XCTAssertEqual(options.chain(for: source), .off, "a compilation's row with a tree and no chain of its own")
    }

    func testTheWordsSharedByDefaultAreWhatTheyAlwaysWere() throws {
        let (book, hadith, chain) = try firstOfAlBukhari()
        let text = hadith.allText
        let plain = HadithShareText.compose(book: book, hadith: hadith, options: HadithShareOptions(), source: HadithShareSource(), note: nil)
        XCTAssertEqual(plain, "[\(book.arabicTitle) ١]\n\(text.arabic)\n\n[Sahih al-Bukhari 1]\n\(text.narrator)\n\n\(text.text)")

        // Each choice adds its own paragraph, after the narration.
        var options = HadithShareOptions()
        options.fullTitle = true
        options.compiler = true
        options.chain = .own
        var source = HadithShareSource()
        source.chain = chain
        let more = HadithShareText.compose(book: book, hadith: hadith, options: options, source: source, note: "mine")
        XCTAssertTrue(more.hasPrefix(plain))
        XCTAssertTrue(more.contains(book.name.fullTransliteration))
        XCTAssertTrue(more.contains(book.authorEnglish))
        XCTAssertTrue(more.contains("256"))
        XCTAssertTrue(more.contains(" → "))
        XCTAssertTrue(more.hasSuffix("mine"))
    }

    /// Root, one Companion, then three roads to three compilers.
    private var smallTree: HadithIsnadTree {
        typealias Node = HadithIsnadTree.Node
        func narrator(_ text: String, _ id: Int, _ children: [Int]) -> Node {
            Node(kind: .narrator, narratorIDs: [id], text: text, raised: true, children: children, slug: "", refs: [])
        }
        func compiler(_ slug: String, _ id: Int) -> Node {
            Node(kind: .compiler, narratorIDs: [], text: "", raised: true, children: [], slug: slug,
                 refs: [HadithIsnadTree.Ref(idInBook: id, raised: true)])
        }
        return HadithIsnadTree(id: 1, nodes: [
            Node(kind: .root, narratorIDs: [], text: "", raised: true, children: [1], slug: "", refs: []),
            narrator("أَنَس", 10, [2, 4, 6]),
            narrator("قَتَادَة", 11, [3]), compiler("bukhari", 13),
            narrator("ثَابِت", 12, [5]), compiler("muslim", 44),
            narrator("حُمَيْد", 13, [7]), compiler("nasai", 5013),
        ])
    }

    /// The chain of the first road (Anas, Qatadah, al-Bukhari), as the narration's own text gives it.
    private var smallTreeChain: IsnadChain {
        func layer(_ title: String, _ arabic: String, _ id: Int?) -> IsnadLayer {
            IsnadLayer(title: title, nodes: [IsnadNode(name: "", arabic: arabic, narratorID: id)], subtitle: "from")
        }
        return IsnadChain(top: [IsnadLayer(title: "", nodes: [IsnadNode(name: "", arabic: "رَسُولُ اللَّهِ ﷺ", role: .prophet)]),
                                layer("عَنْ", "أَنَس", 10)],
                          branches: [IsnadBranch(id: "a", highlighted: true, layers: [layer("سَمِعْتُ", "قَتَادَة", 11)])],
                          bottom: [layer("حَدَّثَنَا", "البُخَارِيّ", nil)])
    }

    func testTheTreeStandsOnItsOwnRoadDownTheMiddle() {
        let tree = smallTree
        let layout = HadithIsnadTreeLayout(tree: tree, source: ("bukhari", 13), english: true)
        let drawing = ShareChainDrawing.tree(layout, labels: HadithIsnadTreeLabels())
        XCTAssertEqual(drawing.chips.count, tree.nodes.count)
        XCTAssertEqual(drawing.links.count, tree.nodes.count - 1)
        assertOnTheCard(drawing)
        // This narration's own road is filled, the Prophet ﷺ to its compiler: 4 chips.
        XCTAssertEqual(drawing.chips.filter { $0.style == .filled }.count, 4)
        XCTAssertEqual(drawing.chips.filter { $0.style == .outlined }.count, 2)
        // The Prophet ﷺ at the top, and his road straight down under him to al-Bukhari (Abu,
        // 2026-12-01: "have the prophet ﷺ be in the middle rather than on the right").
        let top = drawing.chips[0]
        XCTAssertEqual(drawing.chips.map(\.frame.minY).min(), top.frame.minY)
        let own = drawing.chips.filter { $0.style == .filled }
        XCTAssertEqual(Set(own.map { $0.frame.midX.rounded() }).count, 1)
        XCTAssertEqual(layout.spineX, top.frame.midX, accuracy: 0.5)
        XCTAssertEqual(layout.spineX, layout.width / 2, accuracy: 0.5, "the Prophet ﷺ in the middle of the whole")
        // The two other roads branch off to either side of it.
        let thabit = drawing.chips.first { $0.arabic == "ثَابِت" }, humaid = drawing.chips.first { $0.arabic == "حُمَيْد" }
        let sides = [thabit, humaid].compactMap { $0?.frame.midX }.map { $0 > top.frame.midX }
        XCTAssertEqual(Set(sides).count, 2, "one road on each side")
        // No word on a link without the narration's chain to take it from.
        XCTAssertTrue(drawing.labels.allSatisfy { !$0.count.isEmpty })
    }

    func testTheSharedTreeCarriesTheWordsOfItsOwnRoad() {
        let tree = smallTree
        let layout = HadithIsnadTreeLayout(tree: tree, source: ("bukhari", 13), english: true, gap: ShareChainDrawing.treeGap(words: true))
        let drawing = ShareChainDrawing.tree(layout, labels: HadithIsnadTreeLabels(), chain: smallTreeChain, type: type)
        assertOnTheCard(drawing)
        let words = drawing.labels.filter { $0.count.isEmpty }
        // Anas from the Prophet ﷺ, Qatadah from Anas, al-Bukhari from Qatadah: three words, all on
        // the middle road, each between two of its chips.
        XCTAssertEqual(words.map(\.arabic), ["عَنْ", "سَمِعْتُ", "حَدَّثَنَا"])
        for word in words {
            XCTAssertEqual(word.center.x, layout.spineX, accuracy: 0.5)
            XCTAssertFalse(drawing.chips.contains { $0.frame.insetBy(dx: -1, dy: -1).contains(word.center) })
        }
        // The arrow into each narrator of the road below its word.
        XCTAssertEqual(drawing.links.filter(\.arrow).count, 3)
    }

    func testTheTreeIsWrittenARoadALine() {
        let tree = smallTree
        // In words: a line a road, ending in the book and the number.
        let lines = HadithShareText.treeLines(tree, labels: HadithIsnadTreeLabels(), english: true, hideTashkeel: false)
            .components(separatedBy: "\n")
        XCTAssertEqual(lines.count, 3)
        XCTAssertTrue(lines[0].hasPrefix(HadithIsnadEnglish.prophet))
        XCTAssertTrue(lines[0].hasSuffix("Sahih al-Bukhari 13"), lines[0])
    }

    func testTheCardIsDrawnOnEveryDesignAndWidensForATree() throws {
        let (book, hadith, chain) = try firstOfAlBukhari()
        let text = hadith.allText
        var source = HadithShareSource()
        source.chain = chain
        func card(_ options: HadithShareOptions, _ backdrop: ShareBackdrop, _ source: HadithShareSource) -> UIImage {
            HadithShareCard.compose(HadithShareCard.Input(
                book: book, idInBook: 1, number: "1", arabic: text.arabic, narrator: text.narrator, english: text.text,
                grades: [], note: nil, options: options, source: source, backdrop: backdrop, arabicFontName: "",
                accent: .systemGreen, highlightAllahNames: true, screenWidth: 402))
        }
        let width = ShareCardComposer.width(screenWidth: 402)
        var heights: [CGFloat] = []
        for backdrop in ShareBackdrop.allCases {
            let plain = card(HadithShareOptions(), backdrop, source)
            XCTAssertEqual(plain.size.width, width, backdrop.rawValue)
            XCTAssertGreaterThan(plain.size.height, 300, backdrop.rawValue)
            var options = HadithShareOptions()
            options.chain = .own
            let chained = card(options, backdrop, source)
            XCTAssertEqual(chained.size.width, width, "a chain keeps the card's width")
            XCTAssertGreaterThan(chained.size.height, plain.size.height + 200, backdrop.rawValue)
            heights.append(chained.size.height)
        }
        XCTAssertEqual(heights.count, 5)

        // A tree of twelve roads is too wide to read at a phone's width: the card grows to hold it.
        typealias Node = HadithIsnadTree.Node
        var nodes: [Node] = [Node(kind: .root, narratorIDs: [], text: "", raised: true, children: [1], slug: "", refs: []),
                             Node(kind: .narrator, narratorIDs: [], text: "أَنَس", raised: true, children: (0..<12).map { 2 + $0 * 2 }, slug: "", refs: [])]
        for road in 0..<12 {
            nodes.append(Node(kind: .narrator, narratorIDs: [], text: "راوٍ", raised: true, children: [nodes.count + 1], slug: "", refs: []))
            nodes.append(Node(kind: .compiler, narratorIDs: [], text: "", raised: true, children: [], slug: "bukhari",
                              refs: [HadithIsnadTree.Ref(idInBook: road + 1, raised: true)]))
        }
        source.tree = HadithIsnadTree(id: 9, nodes: nodes)
        source.treeSummary = HadithIsnadTreesPack.Summary(tree: 9, narrations: 12, books: 1, chains: 12)
        var options = HadithShareOptions()
        options.chain = .all
        let wide = card(options, .classic, source)
        XCTAssertGreaterThan(wide.size.width, width * 2)
        XCTAssertLessThanOrEqual(wide.size.width, ShareCardComposer.widestCard)
        XCTAssertLessThanOrEqual(wide.size.width * wide.scale * wide.size.height * wide.scale, ShareCardComposer.mostPixels * 1.01)
    }
}

extension HadithShareTests {
    func testAnIntroductionRowIsNumberedInArabicInItsArabicReference() {
        XCTAssertEqual(HadithShareText.arabicNumber("1907a"), "١٩٠٧a")
        XCTAssertEqual(HadithShareText.arabicNumber("Introduction 3"), "المقدمة ٣")
        XCTAssertFalse(HadithShareText.arabicReference(book: HadithCatalogBook.bySlug["muslim"]!, number: "Introduction 3",
                                                       hideTashkeel: true).contains("Introduction"))
    }
}

extension HadithChainsTests {
    private func profile(narrations: Int, fromProphet: Int, teacher: Int, ends: Int) -> HadithNarratorProfile {
        HadithNarratorProfile(id: 0, name: "", english: "", key: "", generation: 1, forms: [], narrations: narrations,
                              fromProphet: fromProphet, teacher: teacher, ends: ends, grades: [], books: [])
    }

    /// A narrator's card names the place in the chain he most often stands in, as his page counts
    /// them: a Companion's narrations from the Prophet ﷺ, a compiler's teacher's, the middle links
    /// that are neither end; nothing for a narrator with no narration.
    @MainActor
    func testANarratorsCardNamesWhereHeMostlyStands() throws {
        let titles = Dictionary(uniqueKeysWithValues: HadithListModel.places.map { ($0.role, $0.title) })
        let companion = try XCTUnwrap(HadithNarratorCard.mainPlace(profile(narrations: 10, fromProphet: 6, teacher: 0, ends: 1)))
        XCTAssertEqual(companion.count, 6)
        XCTAssertEqual(companion.title, titles[.top])
        let teacher = try XCTUnwrap(HadithNarratorCard.mainPlace(profile(narrations: 10, fromProphet: 0, teacher: 7, ends: 0)))
        XCTAssertEqual(teacher.count, 7)
        XCTAssertEqual(teacher.title, titles[.teacher])
        let link = try XCTUnwrap(HadithNarratorCard.mainPlace(profile(narrations: 10, fromProphet: 1, teacher: 2, ends: 0)))
        XCTAssertEqual(link.count, 7)
        XCTAssertEqual(link.title, titles[.link])
        XCTAssertNil(HadithNarratorCard.mainPlace(profile(narrations: 0, fromProphet: 0, teacher: 0, ends: 0)))
    }
}
