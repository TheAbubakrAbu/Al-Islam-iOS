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

    /// The rows that do not give their whole chain name the row that holds the rest (the pack's last
    /// block, from the engine's db/isnad/carries.json): the row before them in the book, with a chain.
    func testTheRowsThatCarryOnNameTheRowTheyCarryOnFrom() throws {
        let pack = try pack()
        XCTAssertGreaterThan(HadithChainSamples.carriesCount, 1_000)
        XCTAssertEqual(pack.carriesCount, HadithChainSamples.carriesCount)
        XCTAssertGreaterThan(HadithChainSamples.carries.count, 5)
        for (slug, row, source) in HadithChainSamples.carries {
            XCTAssertEqual(pack.carriesOn(slug: slug, idInBook: row), source, "\(slug) \(row)")
            XCTAssertLessThan(source, row, "\(slug) \(row)")
            XCTAssertTrue(pack.contains(slug: slug, idInBook: source), "\(slug) \(source) has no chain to carry on from")
            // The row opens a chain sheet whether or not it names a narrator itself.
            XCTAssertTrue(HadithChainStore.shared.hasChain(slug: slug, idInBook: row), "\(slug) \(row)")
        }
        // A hadith that stands on its own words names none.
        XCTAssertNil(pack.carriesOn(slug: "bukhari", idInBook: 1))
        // A citation is not a continuation: "وقال الليث حدثني يونس" (al-Bukhari 1105, row 1066).
        XCTAssertNil(pack.carriesOn(slug: "bukhari", idInBook: 1066))
        XCTAssertNil(pack.carriesOn(slug: "no such book", idInBook: 1))
    }

    /// The links the other way round (Abu, 2026-12-08, decision J): each row that carries on is listed
    /// under the row it carries on from, in book order, and that row lists nothing else.
    func testTheRowCarriedOnFromListsTheRowsThatCarryOn() throws {
        let pack = try pack()
        XCTAssertEqual(pack.carriedCount, pack.carriesCount)
        for (slug, row, source) in HadithChainSamples.carries {
            let listed = pack.carriedOnBy(slug: slug, idInBook: source)
            XCTAssertTrue(listed.contains(row), "\(slug) \(source) does not list \(row)")
            XCTAssertEqual(listed, listed.sorted(), "\(slug) \(source)")
            for other in listed {
                XCTAssertEqual(pack.carriesOn(slug: slug, idInBook: other), source, "\(slug) \(other)")
            }
        }
        // al-Bukhari 484 (row 475): the eight reports of Musa ibn Uqbah from Nafi' that stand under its chain.
        XCTAssertEqual(pack.carriedOnBy(slug: "bukhari", idInBook: 475), Array(476...483))
        XCTAssertEqual(pack.carriedOnBy(slug: "bukhari", idInBook: 238), [239])
        XCTAssertEqual(pack.carriedOnBy(slug: "bukhari", idInBook: 1), [])
        XCTAssertEqual(pack.carriedOnBy(slug: "no such book", idInBook: 1), [])
    }

    /// al-Bukhari 485 (row 476), "وأن عبد الله بن عمر حدثه", stands under the chain of 484 (row 475):
    /// its own chain is Ibn Umar alone, and under the compiler it says where it carries on from, not
    /// that he cites it without a chain.
    func testAChainThatCarriesOnSaysSoUnderTheCompiler() throws {
        let hadith = try XCTUnwrap(try book("bukhari").hadith(numbered: 476))
        XCTAssertEqual(HadithChainStore.shared.carriesOn(slug: "bukhari", idInBook: 476), 475)
        let alone = try XCTUnwrap(HadithChainStore.shared.chain(slug: "bukhari", idInBook: 476, arabic: hadith.arabic,
                                                                bookTitle: "Sahih al-Bukhari"))
        XCTAssertTrue(alone.suspended)
        XCTAssertEqual(alone.bottom.last?.nodes.first?.detail, "Sahih al-Bukhari · " + HadithIsnadEnglish.noChainOfHisOwn)
        let carried = try XCTUnwrap(HadithChainStore.shared.chain(slug: "bukhari", idInBook: 476, arabic: hadith.arabic,
                                                                  bookTitle: "Sahih al-Bukhari", carriesOnFrom: "484"))
        XCTAssertEqual(carried.bottom.last?.nodes.first?.detail, "Sahih al-Bukhari · " + HadithIsnadEnglish.carriesOn("484"))
        // A chain that is the compiler's own never says it: the link only replaces the citation's note.
        let first = try XCTUnwrap(try book("bukhari").hadith(numbered: 1))
        let own = try XCTUnwrap(HadithChainStore.shared.chain(slug: "bukhari", idInBook: 1, arabic: first.arabic,
                                                              bookTitle: "Sahih al-Bukhari", carriesOnFrom: "484"))
        XCTAssertEqual(own.bottom.last?.nodes.first?.detail, "Sahih al-Bukhari")
    }

    // MARK: Chains joined across rows (Abu, 2026-12-08: "Build joined chains"; engine docs/16)

    private func field(_ link: HadithChainPack.Link?) -> String {
        guard let link else { return "" }
        return "\(link.from)" + (link.at.map { ".\($0)" } ?? "") + (link.roads.map { ">\($0)" } ?? "")
    }

    private func rows(_ data: HadithBookData) -> (Int) -> HadithChainStore.SourceRow? {
        { id in data.hadith(numbered: id).map { ($0.arabic, HadithCatalogBook.displayNumber($0.displayNumber)) } }
    }

    private func names(_ layers: [IsnadLayer]) -> [String] {
        layers.flatMap { $0.nodes.filter { $0.role != .prophet }.map(\.arabic) }
    }

    /// The pack's joins block holds the engine's joins.json field for field, and a row with a join
    /// opens a chain sheet.
    func testTheJoinsBlockReadsBackAsTheEngineWroteIt() throws {
        let pack = try pack()
        XCTAssertGreaterThan(HadithChainSamples.joinsCount, 50)
        XCTAssertGreaterThan(HadithChainSamples.joins.count, 5)
        for (slug, row, join, also) in HadithChainSamples.joins {
            let joined = try XCTUnwrap(pack.joined(slug: slug, idInBook: row), "\(slug) \(row)")
            XCTAssertEqual(field(joined.join), join, "\(slug) \(row)")
            XCTAssertEqual(joined.also.map { ($0.link.map { self.field($0) + ">" } ?? "") + $0.code }, also, "\(slug) \(row)")
            if !join.isEmpty {
                XCTAssertTrue(HadithChainStore.shared.hasChain(slug: slug, idInBook: row), "\(slug) \(row)")
                XCTAssertNotNil(HadithChainStore.shared.joinedFrom(slug: slug, idInBook: row), "\(slug) \(row)")
            }
        }
        XCTAssertNil(pack.joined(slug: "bukhari", idInBook: 1))
        // A join's roads have nothing after their "=": read only as roads.
        XCTAssertNotNil(HadithChainDecoder.parse("27:1.1.0@44^23=", roadsOnly: true))
        XCTAssertNil(HadithChainDecoder.parse("27:1.1.0@44^23="))
        XCTAssertNil(HadithChainDecoder.parse("27:1.1.0@44", roadsOnly: true))
    }

    /// Muslim 432b (row 875) names only three roads, "بهذا الإسناد": they meet al-A'mash's chain of
    /// 432a (row 874), drawn above them up to Abu Mas'ud and the Prophet ﷺ.
    func testRoadsMeetTheChainOfTheRowTheyGoOnIn() throws {
        let data = try book("muslim")
        let hadith = try XCTUnwrap(data.hadith(numbered: 875))
        XCTAssertNil(HadithChainStore.shared.chain(slug: "muslim", idInBook: 875, arabic: hadith.arabic, bookTitle: "Sahih Muslim"))
        let chain = try XCTUnwrap(HadithChainStore.shared.joinedChain(slug: "muslim", idInBook: 875, arabic: hadith.arabic,
                                                                      bookTitle: "Sahih Muslim", row: rows(data)))
        XCTAssertEqual(chain.top.first?.nodes.first?.role, .prophet)
        let top = names(chain.top).map(HadithChainDecoder.clean)
        XCTAssertEqual(top.count, 4)
        XCTAssertTrue(top.first?.contains("مَسْعُودٍ") ?? false, "\(top)")
        XCTAssertTrue(top.last?.contains("الأَعْمَشِ") ?? false, "\(top)")
        XCTAssertEqual(chain.branches.count, 3)
        XCTAssertEqual(chain.branches.map { names($0.layers).count }, [2, 2, 2])
        // Each road reaches al-A'mash by the row's own word: "بهذا الإسناد".
        for branch in chain.branches {
            XCTAssertTrue(branch.layers.first?.title.contains("هَذَا") ?? false, branch.layers.first?.title ?? "")
        }
        let earlier = try XCTUnwrap(data.hadith(numbered: 874))
        XCTAssertEqual(chain.bottom.last?.nodes.first?.detail,
                       "Sahih Muslim · " + HadithIsnadEnglish.carriesOn(HadithCatalogBook.displayNumber(earlier.displayNumber)))
    }

    /// al-Bukhari 239, "وبإسناده قال": the row names no one, and its chain is all of 238's.
    func testARowThatNamesNoOneTakesTheWholeChain() throws {
        let data = try book("bukhari")
        let hadith = try XCTUnwrap(data.hadith(numbered: 239))
        let earlier = try XCTUnwrap(data.hadith(numbered: 238))
        let chain = try XCTUnwrap(HadithChainStore.shared.joinedChain(slug: "bukhari", idInBook: 239, arabic: hadith.arabic,
                                                                      bookTitle: "Sahih al-Bukhari", row: rows(data)))
        let source = try XCTUnwrap(HadithChainStore.shared.chain(slug: "bukhari", idInBook: 238, arabic: earlier.arabic,
                                                                 bookTitle: "Sahih al-Bukhari"))
        XCTAssertEqual(names(chain.top), names(source.top))
        XCTAssertEqual(chain.top.map(\.title), source.top.map(\.title))
        XCTAssertEqual(chain.bottom.last?.nodes.first?.detail, "Sahih al-Bukhari · " + HadithIsnadEnglish.carriesOn("238"))
        XCTAssertEqual(HadithChainStore.shared.furtherChains(slug: "bukhari", idInBook: 239, arabic: hadith.arabic,
                                                              bookTitle: "Sahih al-Bukhari", row: rows(data)).count, 0)
    }

    /// Muslim 109b (row 207) has its own chain up to Abu Salih ("ذكوان") and goes on in 109a's: Abu
    /// Hurairah stands above him, received by 109a's own word.
    func testAChainThatStopsBelowItsTopTakesTheRestFromTheRowBefore() throws {
        let data = try book("muslim")
        let hadith = try XCTUnwrap(data.hadith(numbered: 207))
        let own = try XCTUnwrap(HadithChainStore.shared.chain(slug: "muslim", idInBook: 207, arabic: hadith.arabic, bookTitle: "Sahih Muslim"))
        let chain = try XCTUnwrap(HadithChainStore.shared.joinedChain(slug: "muslim", idInBook: 207, arabic: hadith.arabic,
                                                                      bookTitle: "Sahih Muslim", row: rows(data)))
        XCTAssertEqual(names(chain.top).count, names(own.top).count + 1)
        XCTAssertTrue(HadithChainDecoder.clean(names(chain.top).first ?? "").contains("هُرَيْرَةَ"))
        XCTAssertEqual(chain.top.first?.nodes.first?.role, .prophet)
        XCTAssertEqual(chain.branches.count, own.branches.count)
    }

    /// The further chains a row gives: Muslim 480e's two roads that add Ibn Abbas; Muslim 1474c's road of
    /// the book's transmitter, Abu Ishaq, standing at its foot; al-Bukhari's "وزادني محمد عن أبي النعمان",
    /// joined to the row's own chain and saying nothing of another hadith.
    func testTheFurtherChainsARowGives() throws {
        let muslim = try book("muslim")
        let row982 = try XCTUnwrap(muslim.hadith(numbered: 982))
        let ibnAbbas = HadithChainStore.shared.furtherChains(slug: "muslim", idInBook: 982, arabic: row982.arabic,
                                                              bookTitle: "Sahih Muslim", row: rows(muslim))
        XCTAssertEqual(ibnAbbas.count, 1)
        XCTAssertEqual(ibnAbbas.first?.branches.count, 2)
        XCTAssertTrue(names(ibnAbbas.first?.top ?? []).map(HadithChainDecoder.clean).contains { $0.contains("عَبَّاسٍ") })

        let row3557 = try XCTUnwrap(muslim.hadith(numbered: 3557))
        let transmitter = try XCTUnwrap(HadithChainStore.shared.furtherChains(slug: "muslim", idInBook: 3557, arabic: row3557.arabic,
                                                                               bookTitle: "Sahih Muslim", english: true,
                                                                               row: rows(muslim)).first)
        let foot = try XCTUnwrap(transmitter.bottom.last?.nodes.first)
        XCTAssertEqual(HadithIsnadEnglish.key(foot.arabic), "ابو اسحاق ابراهيم")
        XCTAssertEqual(foot.name, "Abū Isḥāq Ibrāhīm ibn Sufyān")
        XCTAssertTrue(HadithChainDecoder.clean(names(transmitter.top).first ?? "").contains("عَائِشَةَ"))

        let bukhari = try book("bukhari")
        let row4414 = try XCTUnwrap(bukhari.hadith(numbered: 4414))
        let added = try XCTUnwrap(HadithChainStore.shared.furtherChains(slug: "bukhari", idInBook: 4414, arabic: row4414.arabic,
                                                                         bookTitle: "Sahih al-Bukhari", row: rows(bukhari)).first)
        XCTAssertEqual(names(added.top).count, 5)
        XCTAssertEqual(added.bottom.last?.nodes.first?.detail, "Sahih al-Bukhari")
    }

    /// Every join and further chain in the pack draws against the words of the rows it is read from.
    func testEveryJoinedAndFurtherChainIsDrawn() throws {
        let pack = try pack()
        var drawn = 0
        for slug in pack.books.keys.sorted() where !pack.joinedRows(slug: slug).isEmpty {
            let data = try book(slug)
            for id in pack.joinedRows(slug: slug) {
                let joined = try XCTUnwrap(pack.joined(slug: slug, idInBook: id))
                let hadith = try XCTUnwrap(data.hadith(numbered: id), "\(slug) \(id)")
                if joined.join != nil {
                    XCTAssertNotNil(HadithChainStore.shared.joinedChain(slug: slug, idInBook: id, arabic: hadith.arabic,
                                                                        bookTitle: slug, row: rows(data)), "\(slug) \(id)")
                }
                XCTAssertEqual(HadithChainStore.shared.furtherChains(slug: slug, idInBook: id, arabic: hadith.arabic,
                                                                      bookTitle: slug, row: rows(data)).count,
                               joined.also.count, "\(slug) \(id)")
                drawn += 1
            }
        }
        XCTAssertEqual(drawn, HadithChainSamples.joinsCount)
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
        // ibn Uyainah. A relation is read as the Arabic writes it (2026-12-05, Abu: "Make sure they match"):
        // "حَدَّثَنَا أَبِي" is "my father narrated to us", though his page knows him as Mu'adh ibn Mu'adh.
        // Since 2026-12-13 a page is titled by the narrator's name in full (Abu: "A lot of narrators dont
        // have full names make sure no overlap"), and the line reads it: "شُعْبَةُ" is Shu'bah ibn
        // al-Hajjaj, "يَحْيَى بْنُ سَعِيدٍ" here is al-Ansari, and al-Qattan in Muslim 1648 below.
        XCTAssertEqual(try englishLine("bukhari", 1),
                       "Al-Ḥumaydī ʿAbdullāh ibn az-Zubayr narrated to us, Sufyān ibn ʿUyaynah narrated to us, Yaḥyā ibn Saʿīd al-Anṣārī narrated to us, Muḥammad ibn Ibrāhīm at-Taymī informed me, he heard ʿAlqamah ibn Waqqāṣ")
        XCTAssertEqual(try englishLine("bukhari", 6058), "Qutaybah ibn Saʿīd narrated to us, Ḥammād ibn Zayd narrated to us, from Kathīr ibn Shinẓīr al-Māzinī, from ʿAṭāʾ ibn Abī Rabāḥ")
        XCTAssertEqual(try englishLine("muslim", 5840),
                       "ʿUbaydullāh ibn Muʿādh al-ʿAnbarī narrated it to me, my father narrated to us, Shuʿbah ibn al-Ḥajjāj narrated to us, from Muḥammad ibn Ziyād al-Qurashī")
    }

    func testTheEnglishLineReadsRoadByRoad() throws {
        // Two roads that each name the narrator where they meet, by their own word.
        XCTAssertEqual(try englishLine("muslim", 4892),
                       "Qutaybah ibn Saʿīd narrated to us, al-Layth ibn Saʿd narrated to us; and Muḥammad ibn Rumḥ narrated to me, al-Layth ibn Saʿd informed us, from Nāfiʿ mawlā Ibn ʿUmar")
        // Three roads that name him once: "كُلُّهُمْ عَنْ عُبَيْدِ اللَّهِ".
        XCTAssertEqual(try englishLine("muslim", 1648),
                       "Abū Bakr ibn Abī Shaybah narrated to us, Abū Usāmah narrated to us; and Muḥammad ibn ʿAbdullāh ibn Numayr narrated to us, my father narrated to us; and Zuhayr ibn Ḥarb and Muḥammad ibn al-Muthannā narrated to me, Yaḥyā ibn Saʿīd al-Qaṭṭān narrated to us; all from ʿUbaydullāh ibn ʿUmar al-ʿAdawī, from Nāfiʿ mawlā Ibn ʿUmar")
        // Two: "كِلاَهُمَا عَنْ نَافِعٍ".
        let both = try englishLine("muslim", 4965)
        XCTAssertEqual(both?.hasSuffix("aḍ-Ḍaḥḥāk ibn ʿUthmān informed us; both from Nāfiʿ mawlā Ibn ʿUmar"), true, both ?? "no line")
    }

    func testOtherWordsThanTheChainWasReadFromHaveNoLine() throws {
        let code = try XCTUnwrap(HadithChainStore.shared.pack?.code(slug: "bukhari", idInBook: 1))
        let parsed = try XCTUnwrap(HadithChainDecoder.parse(code))
        XCTAssertNil(HadithChainDecoder.englishLine(parsed, arabic: "حَدَّثَنَا فُلاَنٌ", english: HadithIsnadEnglish(slug: "bukhari")))
    }

    /// Abu, 2026-12-05: "Every arabic chain should have english chain". Every narration the row cuts
    /// at its last narrator, in every book, has the line to go with the cut, with and without that
    /// last narrator (a row with no English text shows him too), and the line is English throughout:
    /// no name fell back to its Arabic, no generation is empty, and no narrator is left as "an
    /// unnamed narrator" (Scripts/chain_phrases.py gives each one the text describes an English).
    func testEveryChainTheRowSetsApartHasItsEnglishLine() throws {
        let pack = try pack()
        var cut = 0
        var nameless: [String] = []
        for slug in pack.books.keys.sorted() {
            let data = try book(slug)
            let english = HadithIsnadEnglish(slug: slug)
            for (id, code) in pack.chains(slug: slug) {
                let hadith = try XCTUnwrap(data.hadith(numbered: id), "\(slug) \(id)")
                let parsed = try XCTUnwrap(HadithChainDecoder.parse(code))
                guard HadithChainDecoder.matnStart(parsed, arabic: hadith.arabic) != nil else {
                    // No cut, no line: a chain that is its last narrator alone.
                    if parsed.shared.count == 1, parsed.branches.isEmpty {
                        XCTAssertNil(HadithChainDecoder.englishLine(parsed, arabic: hadith.arabic, english: english, includingTop: true), "\(slug) \(id)")
                    }
                    continue
                }
                cut += 1
                for whole in [false, true] {
                    let line = try XCTUnwrap(HadithChainDecoder.englishLine(parsed, arabic: hadith.arabic, english: english, includingTop: whole),
                                             "\(slug) \(id)")
                    XCTAssertFalse(line.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) }, "\(slug) \(id): \(line)")
                    XCTAssertFalse(line.contains(", ,") || line.contains("  ") || line.hasSuffix(" ") || line.hasPrefix(",") || line.contains(" ,"),
                                   "\(slug) \(id): \(line)")
                    if whole, line.contains(HadithIsnadEnglish.unnamedNarrator) || line.contains(HadithIsnadEnglish.someNarrator) {
                        nameless.append("\(slug) \(id)")
                    }
                }
            }
        }
        XCTAssertGreaterThan(cut, 65_000)
        XCTAssertEqual(nameless, [], "\(nameless.count) chains name someone only as \"a narrator\"")
    }

    /// Abu, 2026-12-05: "Every arabic chain should have english chain / Make sure they match too
    /// soemtimes they dont match". The line says what the Arabic says, narrator for narrator: a name
    /// as the chain writes it, a man it only describes, a doubt between two, two roads, and nothing a
    /// word of the report was mistaken for.
    func testTheEnglishLineSaysWhatTheArabicSays() throws {
        func whole(_ slug: String, _ idInBook: Int) throws -> String? {
            let hadith = try XCTUnwrap(try book(slug).hadith(numbered: idInBook), "\(slug) \(idInBook)")
            return HadithChainStore.shared.englishLine(slug: slug, idInBook: idInBook, arabic: hadith.arabic, includingTop: true)
        }
        // A name the narrator's page is titled by reads as the page does: "عَنِ الزُّهْرِيِّ" is on the page
        // of Ibn Shihab az-Zuhri, whose title holds both names he is written by (until 2026-12-13 it was
        // "Ibn Shihab", and the line read "az-Zuhri" as written). A name the title does not hold is still
        // read as written: "ابْنُ عُلَيَّةَ" in an-Nasa'i 3774 below, on Isma'il ibn Ibrahim's page.
        XCTAssertEqual(try englishLine("bukhari", 7),
                       "Abū al-Yamān narrated to us, Shuʿayb ibn Abī Ḥamzah informed us, from Ibn Shihāb az-Zuhrī, ʿUbaydullāh ibn ʿAbdullāh ibn ʿUtbah informed me, that ʿAbdullāh ibn ʿAbbās")
        // A narrator the chain describes and does not name has his words, not a gap.
        XCTAssertEqual(try whole("nasai", 3774),
                       "Ziyād ibn Ayyūb informed me, Ibn ʿUlayyah narrated to us, Yaḥyā ibn Abī Isḥāq narrated to us, a man of Banū Ghifār narrated to me, Sālim ibn ʿAbdullāh said, I heard ʿAbdullāh ibn ʿUmar")
        XCTAssertEqual(try whole("abudawud", 3062),
                       "ʿAbdullāh ibn Maslamah narrated to us, from Mālik ibn Anas, from Rabīʿah ibn Abī ʿAbd ar-Raḥmān, from more than one")
        XCTAssertEqual(try englishLine("abudawud", 1989)?.hasSuffix("the messenger of Marwān informed me"), true)
        // A doubt between two names is an "or" in one generation, not two generations.
        XCTAssertEqual(try whole("bukhari", 5681),
                       "ʿAmr ibn ʿAlī narrated to me, Muʿādh ibn Hāniʾ al-Qaysī narrated to us, Hammām ibn Yaḥyā narrated to us, Qatādah ibn Diʿāmah narrated to us, from Anas ibn Mālik or a man, from Abū Hurayrah")
        XCTAssertEqual(try whole("muslim", 46)?.hasSuffix("from Abū Ṣāliḥ, from Abū Hurayrah or Abū Saʿīd al-Khudrī"), true)
        // Two at the top, both named when the top is asked for. Each "الحسن" is the man his neighbours
        // make him (the engine's rule 8, 2026-12-13): Ahmad's teacher is Hasan ibn Musa, and the one
        // Humaid narrates from beside Anas is al-Hasan al-Basri.
        XCTAssertEqual(try englishLine("ahmed", 13413), "Ḥasan ibn Mūsā narrated to us, Ḥammād ibn Salamah narrated to us, from Ḥumayd ibn Abī Ḥumayd aṭ-Ṭawīl")
        XCTAssertEqual(try whole("ahmed", 13413), "Ḥasan ibn Mūsā narrated to us, Ḥammād ibn Salamah narrated to us, from Ḥumayd ibn Abī Ḥumayd aṭ-Ṭawīl, from Anas ibn Mālik and al-Ḥasan al-Baṣrī")
        // The Musnad's "قَرَأْتُ عَلَى عَبْدِ الرَّحْمَنِ : مَالِكٌ" is two narrators; where the line starts
        // again and meets Malik, two roads.
        XCTAssertEqual(try whole("ahmed", 3306), "I read to ʿAbd ar-Raḥmān ibn Mahdī, Mālik ibn Anas, from Ibn Shihāb az-Zuhrī, from Sulaymān ibn Yasār, from ʿAbdullāh ibn ʿAbbās")
        XCTAssertEqual(try englishLine("ahmed", 5257),
                       "I read to ʿAbd ar-Raḥmān ibn Mahdī, Mālik ibn Anas; and Isḥāq narrated to us, Mālik ibn Anas informed me, from Muslim ibn Abī Maryam, from ʿAlī ibn ʿAbd ar-Raḥmān al-Muʿāwī")
        // Two women of one name ("عَنْ عَائِشَةَ بِنْتِ طَلْحَةَ عَنْ خَالَتِهَا عَائِشَةَ") stay two.
        XCTAssertEqual(try whole("nasai", 1952)?.hasSuffix("from ʿĀʾishah bint Ṭalḥah, from ʿĀʾishah Umm al-Muʾminīn"), true)
        // "أَنَّ عَائِشَةَ حَدَّثَتْهَا": the verb after her name is no part of it.
        XCTAssertEqual(try whole("bukhari", 296), "Abū Nuʿaym narrated to us, he heard Zuhayr ibn Muʿāwiyah, from Manṣūr ibn ʿAbd ar-Raḥmān al-Qurashī, that his mother, that ʿĀʾishah Umm al-Muʾminīn")
        // "سَمِعَهُ مِنْ": he heard it from him.
        let heard = try XCTUnwrap(try englishLine("muslim", 5078))
        XCTAssertTrue(heard.contains(", he heard it from "), heard)
        // A row with no chain of its own has no line (Riyad as-Salihin's "وعنه", Mishkat's "وعن").
        XCTAssertNil(try whole("riyad_assalihin", 1278))
        XCTAssertNil(try whole("mishkat_almasabih", 68))
    }

    func testAWordOfTransmissionBesideAName() {
        XCTAssertEqual(HadithIsnadEnglish.phrase("Sufyan", transmission: "narrated to us"), "Sufyan narrated to us")
        XCTAssertEqual(HadithIsnadEnglish.phrase("Nafi'", transmission: "from"), "from Nafi'")
        XCTAssertEqual(HadithIsnadEnglish.phrase("Khilas", transmission: "I heard"), "I heard Khilas")
        XCTAssertEqual(HadithIsnadEnglish.phrase("Alqamah", transmission: "heard"), "he heard Alqamah")
        XCTAssertEqual(HadithIsnadEnglish.phrase("Jabir", transmission: "heard it"), "he heard it from Jabir")
        // The table's pronoun is the name itself once the name stands beside the word.
        XCTAssertEqual(HadithIsnadEnglish.phrase("Amrah", transmission: "she narrated to me"), "Amrah narrated to me")
        XCTAssertEqual(HadithIsnadEnglish.phrase("Urwah", transmission: "that he"), "that Urwah")
        XCTAssertEqual(HadithIsnadEnglish.phrase("Malik", transmission: ""), "Malik")
    }

    func testMyFatherAndUbayyAreToldApartByTheirVowels() {
        let english = HadithIsnadEnglish(slug: "bukhari")
        XCTAssertEqual(english.narrator(arabic: "أَبِي", id: nil), "my father")
        XCTAssertEqual(english.narrator(arabic: "أُبَيٍّ", id: nil), "Ubayy")
        // With no vowels and no page it is the relation ("حدثني أبي" in Riyad as-Salihin): a kunyah is
        // joined to its name by the engine, and a bare Ubayy is filed under his page.
        XCTAssertEqual(english.narrator(arabic: "أبي", id: nil), "my father")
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
        XCTAssertEqual(plain, "[\(book.arabicTitle) ١]\n\(text.arabic)\n\n[Ṣaḥīḥ al-Bukhārī 1]\n\(text.narrator)\n\n\(text.text)")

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
        XCTAssertTrue(more.contains(book.markedAuthor))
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
        XCTAssertTrue(lines[0].hasSuffix("Ṣaḥīḥ al-Bukhārī 13"), lines[0])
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
        XCTAssertEqual(HadithShareText.arabicNumber("Introduction 3"), "المُقَدِّمَة ٣")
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
