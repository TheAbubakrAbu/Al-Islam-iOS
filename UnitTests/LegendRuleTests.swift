import XCTest
@testable import iPhone

/// The reader Legend's three pages (2026-12-21): the full list of Hafs's rules (`LegendRuleSection.hafs`),
/// the times each sign comes, and the reasons the word card gives for the rules that look like another.
@MainActor
final class LegendRuleTests: XCTestCase {
    private var rules: [LegendRule] { LegendRuleSection.hafs.flatMap(\.rules) }

    private func hafs(_ surah: Int, _ ayah: Int) async throws -> String {
        await QuranData.shared.waitUntilLoaded()
        return try XCTUnwrap(QuranData.shared.ayah(surah: surah, ayah: ayah), "\(surah):\(ayah)")
            .rawArabicText(surahId: surah, qiraahOverride: "")
    }

    private func causes(_ surah: Int, _ ayah: Int, _ token: Int) async throws -> [TajweedLegendCategory: TajweedRuleCause] {
        let text = try await hafs(surah, ayah)
        let found = TajweedStore.legendExamples.ruleCauses(surah: surah, ayah: ayah, text: text, wordRange: WordTokens.ranges(in: text)[token])
        return Dictionary(found.map { ($0.key.category, $0.value) }, uniquingKeysWith: { first, _ in first })
    }

    // MARK: Arabic inside a sentence

    /// An ayah's number or the next word of a list stays after the Arabic word it follows: a left-to-right mark
    /// stands behind every such word (2026-12-30, "The aa of (11:41) مجرىها leans").
    func testNumbersStayAfterTheirArabicWord() {
        func drawn(_ text: String) -> String {
            String(QuotedArabic.string(text, runs: QuotedArabic.runs(in: text), face: nil, size: 17, scale: 1).characters)
                .replacingOccurrences(of: "\u{00A0}", with: " ").trimmingCharacters(in: .whitespaces)
        }
        XCTAssertEqual(drawn("The aa of مَجۡر۪ىٰهَا (11:41) leans."), "The aa of مَجۡر۪ىٰهَا\u{200E} (11:41) leans.")
        // More Arabic than English, and an English sentence all the same.
        XCTAssertEqual(drawn("In four places: عِوَجَاۜ (18:1), مَّرۡقَدِنَاۜ (36:52), مَنۡۜ رَاقٖ (75:27) and بَلۡۜ رَانَ (83:14)."),
                       "In four places: عِوَجَاۜ\u{200E} (18:1), مَّرۡقَدِنَاۜ\u{200E} (36:52), مَنۡۜ رَاقٖ\u{200E} (75:27) and بَلۡۜ رَانَ\u{200E} (83:14).")
        // A word with English after it needs none, and an Arabic passage is left alone.
        XCTAssertFalse(drawn("In كُفُوًا and in هُزُوًا wherever it comes.").contains("\u{200E}"))
        XCTAssertTrue(QuotedArabic.runs(in: "قَالَ رَسُولُ اللَّهِ (Muslim 1), ثُمَّ قَالَ").isEmpty)
    }

    // MARK: The list

    /// Every example shows, inside its own words, the colors it says it paints; a rule with a color shows
    /// it somewhere; and a rule with none is never shown in one that is its own.
    func testEveryRuleShowsItsColor() async throws {
        await QuranData.shared.waitUntilLoaded()
        let painter = TajweedStore.legendExamples
        for rule in rules {
            let examples = rule.allExamples
            // More than one, since a rule meets its letters in more than one way (Abu, 2026-12-22).
            XCTAssertGreaterThan(examples.count, 1, "\(rule.id) has \(examples.count) examples")
            for list in [rule.examples] + rule.kinds.map(\.examples) {
                XCTAssertEqual(Set(list.map(\.id)).count, list.count, "\(rule.id) shows one place twice")
            }
            var shown = Set<TajweedLegendCategory>()
            for example in examples {
                let label = "\(rule.id) \(example.id)"
                let text = try await hafs(example.surah, example.ayah)
                let ranges = WordTokens.ranges(in: text)
                XCTAssertLessThan(example.last, ranges.count, label)
                guard example.last < ranges.count else { continue }
                var painted = Set<TajweedLegendCategory>()
                for token in example.first...example.last {
                    painted.formUnion(painter.wordRules(surah: example.surah, ayah: example.ayah, text: text, wordRange: ranges[token]).map(\.category))
                }
                for category in example.paints {
                    XCTAssertTrue(painted.contains(category), "\(label): \(category.rawValue) not painted, got \(painted.map(\.rawValue).sorted())")
                }
                shown.formUnion(example.paints)
                XCTAssertNotNil(painter.phraseText(surah: example.surah, ayah: example.ayah, text: text, first: example.first,
                                                   last: example.last, categories: example.paints), label)
            }
            if let color = rule.color { XCTAssertTrue(shown.contains(color), "\(rule.id) never shows its color") }
        }
    }

    /// The page shows all seventeen colors, each explained at length by one rule that wears it.
    func testEveryColorIsOnThePage() {
        XCTAssertEqual(Set(rules.map(\.id)).count, rules.count, "duplicate ids")
        XCTAssertEqual(Set(rules.compactMap(\.color)), Set(TajweedLegendCategory.allCases))
        for category in TajweedLegendCategory.allCases {
            let id = LegendRule.standsFor[category]
            XCTAssertEqual(rules.first { $0.id == id }?.color, category, "\(category.rawValue) has no rule standing for it")
        }
        for id in rules.flatMap(\.families) { XCTAssertNotNil(LetterTraits.family(id: id), id) }
    }

    /// The first page (2026-12-22): every colored rule stands behind exactly one tile, in its own color and
    /// held as long as the tile says; every color has a tile; and no row ends in one wide tile.
    func testEveryColoredRuleIsBehindOneTile() {
        let keys = LegendKeySection.hafs.flatMap(\.keys)
        XCTAssertEqual(Set(keys.map(\.id)).count, keys.count, "duplicate ids")
        XCTAssertEqual(Set(keys.map(\.color)), Set(TajweedLegendCategory.allCases))
        XCTAssertEqual(keys.flatMap(\.ruleIDs).sorted(), rules.filter { $0.color != nil }.map(\.id).sorted())
        for section in LegendKeySection.hafs { XCTAssertTrue(section.keys.count.isMultiple(of: 2), section.id) }
        for key in keys {
            XCTAssertEqual(key.rules.count, key.ruleIDs.count, key.id)
            for rule in key.rules {
                XCTAssertEqual(rule.color, key.color, "\(key.id): \(rule.id)")
                XCTAssertEqual(rule.length, key.counts, "\(key.id): \(rule.id)")
            }
            if key.ruleIDs.count > 1 { XCTAssertFalse(key.gist.isEmpty || key.arabic.isEmpty, key.id) }
        }
    }

    /// A tile and a card lead with one word (2026-12-23). It is one of the rule's own examples, and it wears
    /// every color the card says something about: the color key's, and the letters'.
    func testEveryRuleLeadsWithAWordThatShowsItsColors() {
        for rule in rules {
            guard let lead = rule.lead else { XCTFail("\(rule.id) has no word"); continue }
            XCTAssertTrue(rule.allExamples.contains(lead), "\(rule.id) leads with a word it does not list")
            if let color = rule.color { XCTAssertTrue(lead.paints.contains(color), "\(rule.id) leads with a word without its color") }
            for part in rule.parts { XCTAssertTrue(lead.paints.contains(part.color), "\(rule.id): \(part.text)") }
            if let color = rule.lettersWear { XCTAssertTrue(lead.paints.contains(color), "\(rule.id): its letters") }
            XCTAssertNotNil(LegendRuleSection.section(of: rule.id), rule.id)
        }
        // The letter that makes a hidden noon heavy is colored in every example (Abu, 2026-12-23).
        for example in rules.first(where: { $0.id == "ikhfaaHeavy" })?.examples ?? [] {
            XCTAssertEqual(Set(example.paints), [.ikhfaaHeavy, .tafkhim], example.id)
        }
        // No two tiles of the first page share a name.
        let names = LegendKeySection.hafs.flatMap(\.keys).map(\.name)
        XCTAssertEqual(Set(names).count, names.count)
    }

    /// Every sign's tile has a word of the Quran that carries it, a letter or more of it, and more on its row.
    func testEverySignHasAWordForItsTile() async throws {
        await QuranData.shared.waitUntilLoaded()
        for sign in StopSignInfo.all {
            let short = try XCTUnwrap(sign.tileWords(wide: false), sign.key), wide = try XCTUnwrap(sign.tileWords(wide: true), sign.key)
            for words in [short, wide] {
                XCTAssertTrue(words.unicodeScalars.contains { sign.marks.contains($0.value) }, "\(sign.key): \(words)")
                XCTAssertTrue(words.unicodeScalars.contains { (0x0621...0x064A).contains($0.value) }, "\(sign.key): \(words)")
            }
            XCTAssertLessThanOrEqual(WordTokens.tokens(in: short).count, 2, "\(sign.key): \(short)")
            XCTAssertGreaterThan(WordTokens.tokens(in: wide).count, 1, "\(sign.key): \(wide)")
        }
    }

    /// Every riwayah with a print gets its colored rules and how long it holds each madd.
    func testEveryRiwayahHasItsMadds() async {
        await QuranData.shared.waitUntilLoaded()
        for option in Settings.Riwayah.allOptions where QiraahTajweedStore.fileName(for: option.tag) != nil {
            let madds = LegendHeldMadd.all(tag: option.tag)
            let warsh = Settings.Riwayah.canonicalTag(option.tag) == Settings.Riwayah.warsh
            XCTAssertEqual(madds.count, warsh ? 7 : 6, option.tag)
            // A beta riwayah's text may be closed, and its tile then shows the rule's letters.
            for entry in QiraahTajweedStore.shared.legend(for: option.tag) {
                XCTAssertNotNil(LegendPrintedWord.letters[entry.key], "\(option.tag) \(entry.key): no letters")
            }
            for entry in QiraahTajweedStore.shared.legend(for: option.tag) where QiraahTajweedStore.shared.exampleAyah(tag: option.tag, ruleKey: entry.key) != nil {
                XCTAssertNotNil(TajweedLegendExamples.riwayahWord(entry, tag: option.tag), "\(option.tag) \(entry.key): no painted word")
                // And more words, unless its print colors no other.
                let count = QiraahTajweedStore.shared.ruleWordCounts(for: option.tag)[entry.key] ?? 0
                let more = TajweedLegendExamples.riwayahWords(entry, tag: option.tag)
                if count > 60 { XCTAssertEqual(more.count, 3, "\(option.tag) \(entry.key)") }
            }
        }
    }

    /// Every riwayah's rule names are voweled in the pack the app reads. The loose files had their vowels
    /// for two days before the pack was made again from them (2026-12-24).
    func testEveryRiwayahRuleNameIsVoweled() {
        let vowels = Set("\u{064B}\u{064C}\u{064D}\u{064E}\u{064F}\u{0650}".unicodeScalars)
        var names = 0
        for option in Settings.Riwayah.allOptions {
            for entry in QiraahTajweedStore.shared.legend(for: option.tag) {
                for word in entry.arabic.split(separator: " ") {
                    XCTAssertTrue(word.unicodeScalars.contains(where: vowels.contains), "\(option.tag) \(entry.key): \(word)")
                }
                names += 1
            }
        }
        XCTAssertGreaterThan(names, 60)
    }

    // MARK: The signs

    /// The counts and the places on the Signs page are the text's own.
    func testSignCountsAreTheTextsOwn() async throws {
        await QuranData.shared.waitUntilLoaded()
        var counts: [String: Int] = [:]
        var places: [String: [StopSignInfo.Place]] = [:]
        var ayahs = 0
        for surah in QuranData.shared.quran {
            for ayah in surah.ayahs where ayah.existsInQiraah("", surahID: surah.id) {
                ayahs += 1
                let text = ayah.rawArabicText(surahId: surah.id, qiraahOverride: "")
                let tokens = WordTokens.tokens(in: text)
                for sign in StopSignInfo.all where sign.key != "shortPause" && sign.key != "ayahEnd" {
                    let found = text.unicodeScalars.filter { sign.marks.contains($0.value) }.count
                    guard found > 0 else { continue }
                    counts[sign.key, default: 0] += found
                    places[sign.key, default: []].append(.init(surah: surah.id, ayah: ayah.id))
                }
                // 69:28 may be a pause or a merge: its note says so, and the four pauses leave it out.
                let pauses = tokens.indices.contains { index in WordSigns.signs(tokens: tokens, index: index).contains { $0.key == "shortPause" } }
                if pauses, !(surah.id == 69 && ayah.id == 28) {
                    counts["shortPause", default: 0] += 1
                    places["shortPause", default: []].append(.init(surah: surah.id, ayah: ayah.id))
                }
            }
        }
        counts["ayahEnd"] = ayahs
        // The triplets come in pairs.
        XCTAssertEqual(counts["stopAtOne"], 6)
        counts["stopAtOne"] = 3
        for sign in StopSignInfo.all {
            XCTAssertEqual(sign.count, counts[sign.key] ?? 0, sign.key)
            if sign.count > 0, sign.count < 5 {
                XCTAssertEqual(sign.places, places[sign.key], "\(sign.key): its places")
            } else {
                XCTAssertTrue(sign.places.isEmpty, sign.key)
            }
        }
    }

    // MARK: Rules that look like another

    /// يَٰٓأَيُّهَا, هَٰٓأَنتُمۡ, هَٰٓؤُلَآءِ: one word in the writing, two in the reading. Every separated madd whose
    /// hamzah is in its own word is one of these, 240 in all.
    func testASeparatedMaddInOneWordIsTwoWords() async throws {
        let antum = try await causes(3, 66, 0)
        XCTAssertEqual(antum[.maddSeparated]?.kind, .maddSeparatedInOne(.pointer))
        XCTAssertEqual(antum[.maddSeparated]?.letters.last, "أَنتُمۡ")
        XCTAssertEqual(antum[.maddSeparated]?.named?.name, "Madd Munfaṣil Ḥukmī")
        let ayyuha = try await causes(109, 1, 1)
        XCTAssertEqual(ayyuha[.maddSeparated]?.kind, .maddSeparatedInOne(.call))
        let haulaa = try await causes(2, 31, 11)
        XCTAssertEqual(haulaa[.maddSeparated]?.kind, .maddSeparatedInOne(.pointer))
        XCTAssertEqual(haulaa[.maddConnected]?.kind, .maddConnected)
        // أُوْلَٰٓئِكَ looks the same and is one word.
        let ulaaika = try await causes(2, 5, 0)
        XCTAssertNil(ulaaika[.maddSeparated])
        XCTAssertEqual(ulaaika[.maddConnected]?.kind, .maddConnected)

        var found = 0
        for surah in QuranData.shared.quran {
            for ayah in surah.ayahs {
                let text = ayah.rawArabicText(surahId: surah.id, qiraahOverride: "")
                for range in WordTokens.ranges(in: text) {
                    let word = (text as NSString).substring(with: range)
                    // The long vowel sign on a dagger alif over a yaa or a haa near the word's start.
                    guard word.unicodeScalars.contains(where: { $0.value == 0x0653 }),
                          word.prefix(3).contains(where: { "يه".unicodeScalars.contains($0.unicodeScalars.first!) }) else { continue }
                    let kinds = TajweedStore.legendExamples.ruleCauses(surah: surah.id, ayah: ayah.id, text: text, wordRange: range).values.map(\.kind)
                    if kinds.contains(.maddSeparatedInOne(.call)) || kinds.contains(.maddSeparatedInOne(.pointer)) { found += 1 }
                }
            }
        }
        XCTAssertEqual(found, 240)
    }

    func testTheOtherSpecialCasesSayWhatTheyAre() async throws {
        // بِأَيۡيْدٖ (51:47): two yaas, one read. أُوْلَٰٓئِكَ: a waaw that is never read.
        let aydin = try await causes(51, 47, 2)
        XCTAssertEqual(aydin[.droppedLetter]?.kind, .silentSecondYaa)
        let ulaaika = try await causes(2, 5, 0)
        XCTAssertEqual(ulaaika[.droppedLetter]?.kind, .silentLetter)
        XCTAssertTrue(ulaaika[.droppedLetter]?.reason.contains("ḍammah") ?? false)
        // ءَآللَّهُ (10:59), the asking hamzah; ٱلضَّآلِّينَ (1:7) is an ordinary one.
        for (surah, ayah, token) in [(10, 59, 13), (27, 59, 8), (10, 51, 6), (6, 143, 9)] {
            let asks = try await causes(surah, ayah, token)
            XCTAssertEqual(asks[.maddNecessary]?.kind, .maddQuestion, "\(surah):\(ayah)")
        }
        let daalleen = try await causes(1, 7, 8)
        XCTAssertEqual(daalleen[.maddNecessary]?.kind, .maddNecessary)
        // The haa of "him": إِنَّهُۥ (86:8), مَالَهُۥٓ before a hamzah (104:3), and فِيهِۦ مُهَانًا (25:69), held after a yaa.
        let innahu = try await causes(86, 8, 0)
        XCTAssertEqual(innahu[.maddNaturalMiniature]?.kind, .silah(afterSukoon: false))
        let maalahu = try await causes(104, 3, 2)
        XCTAssertEqual(maalahu[.maddSeparated]?.kind, .silahBeforeHamzah)
        let words = WordTokens.tokens(in: try await hafs(25, 69))
        let feehi = try await causes(25, 69, try XCTUnwrap(words.firstIndex { $0.hasPrefix("فِيهِ") }))
        XCTAssertEqual(feehi[.maddNaturalMiniature]?.kind, .silah(afterSukoon: true))
        // وَتَبَّ (111:1): a doubled baa, stopped on. أَحَدٌ (112:1) is the plain stop.
        let tabb = try await causes(111, 1, 4)
        XCTAssertEqual(tabb[.qalqalah]?.kind, .bounceStopDoubled)
        let ahad = try await causes(112, 1, 3)
        XCTAssertEqual(ahad[.qalqalah]?.kind, .bounceStop)
    }

    /// Why a raa at the end of its word is heavy or light, a yaa behind it above all.
    func testARaaAtTheEndOfItsWordSaysWhatDecides() async throws {
        func weight(_ surah: Int, _ ayah: Int, _ token: Int) async throws -> TajweedLetterWeight {
            let text = try await hafs(surah, ayah)
            return try XCTUnwrap(TajweedStore.shared.letterWeights(text: text, wordRange: WordTokens.ranges(in: text)[token]).last { $0.base == "ر" })
        }
        // قَدِيرٞ ends 2:20: a yaa before it, so the damma it is written with is not said and it is light.
        let qadeer = try await weight(2, 20, 24)
        XCTAssertEqual(qadeer.kind, .light)
        XCTAssertTrue(qadeer.reason.contains("a yāʾ with no vowel"), qadeer.reason)
        // وَٱلۡعَصۡرِ ends 103:1: heavy, though it is written with a kasra.
        let asr = try await weight(103, 1, 0)
        XCTAssertEqual(asr.kind, .heavy)
        XCTAssertTrue(asr.reason.contains("a letter with a sukūn"), asr.reason)
        // خَيۡرٞ mid-ayah (97:3): heavy reading on, and the stop note says the yaa turns it light.
        let text = try await hafs(97, 3)
        let range = WordTokens.ranges(in: text)[2]
        let khayr = try await weight(97, 3, 2)
        XCTAssertEqual(khayr.kind, .heavy)
        let stop = TajweedStore.shared.readingNotes(surah: 97, ayah: 3, text: text, wordRange: range).first { $0.kind == .stopRaaLight }
        XCTAssertTrue(stop?.detail.contains("a yāʾ with no vowel") ?? false, stop?.detail ?? "no note")
    }

    /// The pause sign over the Name is the mushaf's, not part of the Name (Abu, 2026-12-21, 58:10).
    func testAPauseSignOverTheNameIsNotColored() async throws {
        let text = try await hafs(58, 10)
        let word = try XCTUnwrap(WordTokens.tokens(in: text).first { $0.contains("ٱللَّ") && $0.unicodeScalars.contains { (0x06D6...0x06DB).contains($0.value) } })
        let ranges = HighlightedSnippet.arabicAllahRanges(in: word)
        XCTAssertEqual(ranges.count, 1)
        for range in ranges {
            XCTAssertFalse(word.unicodeScalars[range].contains { (0x06D6...0x06DB).contains($0.value) })
        }
    }

    /// In Latin letters the name is a word too, not five letters in the middle of one (2:36, "fa-azallahumā").
    func testTheNameInLatinLettersIsAWord() async throws {
        func names(_ text: String) -> [String] { HighlightedSnippet.latinAllahRanges(in: text).map { String(text[$0]) } }
        XCTAssertEqual(names("Allah is One, and Allāhu akbar, Allāhumma"), ["Allah", "Allāh", "Allāh"])
        XCTAssertEqual(names("ʿAbdallāh ibn ʿUmar, RasulAllah, wallahi, “Allah’s”"), ["allāh", "Allah", "allah", "Allah"])
        XCTAssertEqual(names("fa-azallahumā sh-shayṭānu"), [])
        XCTAssertEqual(names("wa-aḍallahu, wa man tawallāhu"), [])
        XCTAssertEqual(names("mā wallāhum ʿan qiblatihimu"), [], "2:142, turned them")
        XCTAssertEqual(names("wallāhi, tallāhi"), ["allāh", "allāh"])

        // Over the whole Quran: whatever is left out is one of these verbs, never the name.
        await QuranData.shared.waitUntilLoaded()
        var left: Set<String> = []
        for surah in QuranData.shared.quran {
            for ayah in surah.ayahs {
                let line = ayah.textTransliteration
                let kept = Set(HighlightedSnippet.latinAllahRanges(in: line).map(\.lowerBound))
                var from = line.startIndex
                while let match = line.range(of: "allah", options: [.caseInsensitive, .diacriticInsensitive], range: from..<line.endIndex) {
                    if !kept.contains(match.lowerBound) {
                        let word = line[..<match.lowerBound].split(whereSeparator: { " -".contains($0) }).last.map(String.init) ?? ""
                        left.insert((word + line[match]).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil))
                    }
                    from = match.upperBound
                }
            }
        }
        print("NOT THE NAME", left.sorted())
        XCTAssertFalse(left.isEmpty)
    }
}
