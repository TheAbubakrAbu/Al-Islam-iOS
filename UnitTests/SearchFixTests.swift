import XCTest
@testable import iPhone

/// Quran search, both lanes, against the app's own index (Quality Guide, Phase 8). Each case was a
/// wrong or empty result on 2026-10-04, measured on the shipped text.
final class SearchFixTests: XCTestCase {

    @MainActor
    private func snapshot() async throws -> QuranData.VerseSearchSnapshot {
        let data = QuranData.shared
        await data.waitUntilLoaded()
        data.ensureVerseSearchIndex()
        for await ready in data.$isVerseSearchReady.values where ready { break }
        return try XCTUnwrap(data.verseSearchSnapshot())
    }

    private func refs(_ entries: [VerseIndexEntry]) -> [String] {
        entries.map { "\($0.surah):\($0.ayah)" }
    }

    /// Q1: a hamza typed on its seat finds the mushaf's seatless spelling (شَيۡـًٔا, إِسۡرَٰٓءِيلَ), in the
    /// exact scan and the ranked lane alike. Both found nothing.
    @MainActor
    func testSeatedHamzaFindsTheMushafSpelling() async throws {
        let snapshot = try await snapshot()
        // شيئا
        let shayan = snapshot.search(term: "\u{0634}\u{064A}\u{0626}\u{0627}", limit: .max)
        XCTAssertGreaterThanOrEqual(shayan.count, 76)
        XCTAssertTrue(refs(shayan).contains("2:48"), "2:48 not among \(shayan.count)")
        // إسرائيل
        let israil = snapshot.search(term: "\u{0625}\u{0633}\u{0631}\u{0627}\u{0626}\u{064A}\u{0644}", limit: .max)
        XCTAssertGreaterThanOrEqual(israil.count, 41)
        XCTAssertTrue(refs(israil).contains("2:40"))

        let ranked = QuranRankedSearch.search("\u{0634}\u{064A}\u{0626}\u{0627}", snapshot: snapshot, limit: 200)
        XCTAssertGreaterThanOrEqual(ranked.total, 76)
        XCTAssertTrue(refs(ranked.hits).contains("2:48"))
    }

    /// Q1: a word that occurs as typed keeps exactly its own rows (the other spellings are a fallback).
    @MainActor
    func testATypedWordThatOccursIsNotRespelled() async throws {
        let snapshot = try await snapshot()
        // في, which would also be فى (folding to فا) if the fallback ran
        let fi = snapshot.search(term: "\u{0641}\u{064A}", limit: .max)
        let fiFolded = Settings.shared.cleanSearch("\u{0641}\u{064A}", whitespace: true)
        XCTAssertFalse(fi.isEmpty)
        XCTAssertTrue(fi.allSatisfy { $0.arabicBlob.contains(fiFolded) || $0.silentArabicBlob.contains(fiFolded) })
    }

    // MARK: A hamza on any seat (`SpelledOtherwise`, 2027-01-01)

    /// A mark typed on a letter is a question: another vowel there is not the answer, a letter at rest is, and where nothing
    /// in the Quran fits, the letters alone are looked for (Abu, 2027-01-01, of انْ لا finding ٱلۡقُرۡءَانِ لَا).
    @MainActor
    func testATypedMarkLeavesOutAnotherVowel() async throws {
        func verdict(_ typed: String, _ text: String) throws -> TashkeelRank.Verdict {
            TashkeelRank.verdict(try XCTUnwrap(TashkeelRank.Query(typed), typed), text: text)
        }
        XCTAssertEqual(try verdict("انْ لا", "أَن لَّا تَعۡبُدُوٓاْ"), .agrees, "the mushaf drops the sukoon before a lam")
        XCTAssertEqual(try verdict("انْ لا", "هَٰذَا ٱلۡقُرۡءَانِ لَا يَأۡتُونَ"), .differs)
        XCTAssertEqual(try verdict("انْ لا", "ان لا"), .unknown, "a text with no marks says nothing")
        XCTAssertEqual(try verdict("انْ لا", "قُلۡ هُوَ ٱللَّهُ"), .unknown)
        XCTAssertEqual(try verdict("مَلِك", "مَٰلِكِ"), .agrees)
        XCTAssertEqual(try verdict("مَلَك", "مَٰلِكِ"), .differs)
        XCTAssertEqual(try verdict("عَلَّم", "عَلِمَ"), .differs, "a shaddah asked for is not there")
        XCTAssertEqual(try verdict("قاَل", "قَالَ"), .agrees, "a vowel typed on the long letter after it")
        XCTAssertEqual(try verdict("سميعٌ", "سَمِيعُۢ بَصِيرٌ"), .agrees, "a tanween said as a meem")
        // One place of two is lit.
        let text = "ٱلۡقُرۡءَانِ لَا أَن لَّا"
        XCTAssertEqual(HighlightedSnippet.matchRanges(of: "ان لا", in: text).count, 2)
        XCTAssertEqual(HighlightedSnippet.matchRanges(of: "انْ لا", in: text).count, 1)

        let snapshot = try await snapshot()
        func found(_ term: String) -> [String] { refs(snapshot.search(term: term, limit: .max)) }
        let bare = found("ان لا"), marked = found("انْ لا")
        XCTAssertTrue(bare.contains("17:88"), "\(bare)")
        XCTAssertFalse(marked.contains("17:88"), "\(marked)")
        XCTAssertFalse(marked.isEmpty)
        XCTAssertTrue(Set(marked).isSubset(of: Set(bare)))
        XCTAssertEqual(refs(snapshot.search(term: "انْ لا", limit: 5, offset: 2)), Array(marked.dropFirst(2).prefix(5)), "the next page goes on")
        XCTAssertEqual(found("بِسْمُ"), found("بسم"), "no such word in the Quran: the letters alone")
        XCTAssertNil(snapshot.decidingMarks("ان لا"), "no marks typed")
        print("MARKS", bare.count, marked.count)
    }

    /// وَيَسۡـَٔلُونَكَ typed four ways, in Hafs and in the other riwayat: the same ayahs, and the word lit whole in each.
    /// يسئلونك was found and not lit, يسءلونك was not found, and neither counted on the page or in the surah.
    @MainActor
    func testAHamzaOnAnySeatIsTheSameWord() async throws {
        let snapshot = try await snapshot()
        let typed = ["ويسألونك", "ويسئلونك", "ويسءلونك", "ويسؤلونك"]
        let found = typed.map { refs(snapshot.search(term: $0, limit: .max)) }
        XCTAssertTrue(found[0].contains("2:219"), "\(found[0])")
        XCTAssertGreaterThanOrEqual(found[0].count, 6)
        for (word, rows) in zip(typed, found) { XCTAssertEqual(rows, found[0], word) }
        XCTAssertEqual(refs(snapshot.search(term: "=" + typed[1], limit: .max)), refs(snapshot.search(term: "=" + typed[0], limit: .max)),
                       "Whole Word reads it the same way")
        XCTAssertEqual(refs(snapshot.search(term: typed[2], limit: 3, offset: 3)), Array(found[0].dropFirst(3).prefix(3)), "the next page goes on")
        for word in typed {
            let ranked = QuranRankedSearch.search(word, snapshot: snapshot, limit: 50)
            XCTAssertTrue(Set(refs(ranked.hits)).isSuperset(of: found[0]), "Best Match, \(word): \(refs(ranked.hits))")
        }

        typealias Riwayah = Settings.Riwayah
        let riwayat: [String?] = [nil, Riwayah.warsh, Riwayah.qaloon, Riwayah.buzzi, Riwayah.qunbul, Riwayah.duri, Riwayah.susi, Riwayah.shubah]
        var checked = 0
        for riwayah in riwayat {
            for ayah in try XCTUnwrap(QuranData.shared.surah(2)).ayahs {
                let text = ayah.textArabic(for: riwayah, surahID: 2)
                guard text.contains("وَيَسۡـَٔلُونَكَ") else { continue }
                checked += 1
                for word in typed {
                    XCTAssertEqual(SpelledOtherwise(word)?.isIn(text), true, "\(riwayah ?? "Hafs") 2:\(ayah.id) \(word)")
                    let lit = HighlightedSnippet.matchRanges(of: word, in: text).map { String(text[$0]) }
                    XCTAssertFalse(lit.isEmpty, "\(riwayah ?? "Hafs") 2:\(ayah.id) \(word)")
                    XCTAssertTrue(lit.allSatisfy { $0 == "وَيَسۡـَٔلُونَكَ" }, "\(word) lit \(lit)")
                }
            }
        }
        XCTAssertGreaterThan(checked, riwayat.count, "the word was looked for in every riwayah")
    }

    /// Only where the letters as typed are nowhere, never for two letters, and never by a hamza the text has not got.
    func testAnotherSpellingIsStillTheSameLetters() throws {
        XCTAssertNil(SpelledOtherwise("في"))
        XCTAssertNil(SpelledOtherwise("كتب"))
        XCTAssertNil(SpelledOtherwise("mercy"))
        XCTAssertTrue(try XCTUnwrap(SpelledOtherwise("موسي")).isIn("مُوسَىٰ ٱلۡكِتَٰبَ"))
        XCTAssertFalse(try XCTUnwrap(SpelledOtherwise("علي")).isIn("فَعَلَا"), "a last ي is a ى, not any alif")
        XCTAssertTrue(try XCTUnwrap(SpelledOtherwise("شيئا")).isIn("نَّفۡسٖ شَيۡـٔٗا"))
        XCTAssertTrue(try XCTUnwrap(SpelledOtherwise("يا آدم")).isIn("وَقُلۡنَا يَٰٓـَٔادَمُ ٱسۡكُنۡ"))
        XCTAssertTrue(try XCTUnwrap(SpelledOtherwise("مسؤولا")).isIn("كَانَ مَسۡـُٔولٗا"))
        XCTAssertFalse(try XCTUnwrap(SpelledOtherwise("يسأل")).isIn("يُسَلِّمُوا۟"), "the hamza is a letter of it")
        XCTAssertEqual(HighlightedSnippet.matchRanges(of: "يسئلونك عن", in: "يَسۡـَٔلُونَكَ عَنِ ٱلۡخَمۡرِ").count, 1)
    }

    // MARK: Typed as it is heard (`HeardSearch`, 2026-12-29)

    /// نبأ بني, the connecting alif of ٱبۡنَيۡ left out as it is when recited: the one ayah, by the words, by Whole Word
    /// and by All Words, with both words lit.
    @MainActor
    func testWordsTypedAsTheyAreHeardAreFound() async throws {
        let snapshot = try await snapshot()
        let typed = "نبأ بني"
        XCTAssertEqual(refs(snapshot.search(term: typed, limit: .max)), ["5:27"])
        XCTAssertEqual(refs(snapshot.search(term: "=" + typed, limit: .max)), ["5:27"])
        XCTAssertEqual(refs(snapshot.search(term: typed + " & !موسى", limit: .max)), ["5:27"])
        XCTAssertEqual(refs(snapshot.search(term: typed + " & !بالحق", limit: .max)), [], "Without still leaves an ayah out")
        XCTAssertEqual(refs(snapshot.search(term: typed, limit: 10, offset: 1)), [], "a later page holds nothing more")

        let text = try XCTUnwrap(QuranData.shared.ayah(surah: 5, ayah: 27)).rawArabicText(surahId: 5, qiraahOverride: nil)
        let spans = HighlightedSnippet.matchSpans(in: text, term: typed, guaranteeMatch: true)
        XCTAssertEqual(spans.count, 1)
        let lit = spans.first.map { (text as NSString).substring(with: $0) } ?? ""
        XCTAssertEqual(lit.split(separator: " ").count, 2, lit)
        XCTAssertEqual(Settings.shared.cleanSearch(lit, whitespace: true), Settings.shared.cleanSearch("نبأ ابني", whitespace: true))
    }

    /// The alif is let go only as reading lets it go: ولد is not in وَٱلدَّار, and a letter that is said has to be typed.
    func testALetterThatIsSaidIsNotLetGo() throws {
        let home = "وَٱلدَّارُ ٱلۡأٓخِرَةُ"
        XCTAssertFalse(try XCTUnwrap(HeardSearch("ولد")).isIn(home), "part of a word")
        XCTAssertTrue(try XCTUnwrap(HeardSearch("ودار")).isIn(home), "the whole word, its laam not said either")
        XCTAssertTrue(try XCTUnwrap(HeardSearch("ودار لاخرة")).isIn(home))
        XCTAssertFalse(try XCTUnwrap(HeardSearch("ودار اخرة")).isIn(home), "the laam before a hamza is said")
        XCTAssertFalse(try XCTUnwrap(HeardSearch("ودر لاخرة")).isIn(home), "a long alif is said")
        XCTAssertNil(HeardSearch("رب"), "too short to ask")
        XCTAssertNil(HeardSearch("mercy"))
        XCTAssertNil(HeardSearch("ءامن الله"), "a hamza asked for by name")
    }

    /// Every two words of the Quran that a connecting alif joins, typed without it.
    @MainActor
    func testEveryJoinedPairOfWordsIsFoundWithoutItsAlif() async throws {
        let data = QuranData.shared
        await data.waitUntilLoaded()
        let settings = Settings.shared
        var pairs = 0, missed: [String] = [], unlike: [String] = []
        for surah in data.quran {
            for ayah in surah.ayahs {
                let text = ayah.rawArabicText(surahId: surah.id, qiraahOverride: nil)
                let line = HeardSearch.Line(text)
                let folded = String(String.UnicodeScalarView(text.unicodeScalars.compactMap { SearchFoldTables.letter($0).flatMap(UnicodeScalar.init) }))
                    .split(separator: " ").joined(separator: " ")
                if folded != settings.cleanSearch(text, whitespace: true) { unlike.append("\(surah.id):\(ayah.id)") }
                let words = text.split(separator: " ").map(String.init)
                for index in words.indices.dropFirst() where words[index].hasPrefix("\u{0671}") || words[index].unicodeScalars.first?.value == 0x0671 {
                    let second = String(String.UnicodeScalarView(words[index].unicodeScalars.dropFirst()))
                    guard let heard = HeardSearch(words[index - 1] + " " + second) else { continue }
                    pairs += 1
                    if !heard.isIn(line) { missed.append("\(surah.id):\(ayah.id) \(words[index - 1]) \(words[index])") }
                }
            }
        }
        XCTAssertGreaterThan(pairs, 8000)
        XCTAssertEqual(missed.prefix(12).map { $0 }, [], "\(missed.count) of \(pairs)")
        XCTAssertEqual(unlike.prefix(12).map { $0 }, [], "\(unlike.count) ayahs fold another way letter by letter")
    }

    /// Q5: a final ya typed for an alef maqsura (موسي for موسى) finds the same ayahs, in both lanes.
    @MainActor
    func testFinalYaMeetsAlefMaqsura() async throws {
        let snapshot = try await snapshot()
        let typed = snapshot.search(term: "\u{0645}\u{0648}\u{0633}\u{064A}", limit: .max)
        let printed = snapshot.search(term: "\u{0645}\u{0648}\u{0633}\u{0649}", limit: .max)
        XCTAssertGreaterThan(printed.count, 100)
        XCTAssertEqual(refs(typed), refs(printed))

        let ranked = QuranRankedSearch.search("\u{0645}\u{0648}\u{0633}\u{064A}", snapshot: snapshot, limit: 300)
        XCTAssertGreaterThan(ranked.total, 100)
        XCTAssertTrue(refs(ranked.hits).contains("2:51"))
    }

    /// Q4: a word typed with a bare ء is ranked as itself, not as its hamza-less stub: every ماء row
    /// carries ماء, and the particle ما leads nothing.
    @MainActor
    func testRankedLaneKeepsATypedHamza() async throws {
        let snapshot = try await snapshot()
        let maa = "\u{0645}\u{0627}\u{0621}"
        let ranked = QuranRankedSearch.search(maa, snapshot: snapshot, limit: 40)
        XCTAssertFalse(ranked.hits.isEmpty)
        let filter = try XCTUnwrap(Settings.HamzaPrecisionFilter(query: maa))
        for hit in ranked.hits {
            XCTAssertTrue(filter.matches(lanes: hit.hamzaArabicBlob), "\(hit.surah):\(hit.ayah) has no ماء")
        }
        XCTAssertLessThan(ranked.total, 400, "the particle's ayahs are back (2,714 before)")
    }

    /// Abu's screenshot of 10:59 (2026-12-29): ءالله found the ayah by its hamza and then lit all three "Allah" of it.
    /// A typed hamza counts in the paint as it does in the search, in the page and the list, with the marks shown and
    /// hidden, and in the words the family sweep adds.
    @MainActor
    func testATypedHamzaIsPaintedWhereItStands() async throws {
        func lit(_ term: String, _ surah: Int, _ ayah: Int, clean: Bool = false) throws -> [String] {
            let text = try XCTUnwrap(QuranData.shared.ayah(surah: surah, ayah: ayah)).displayArabicText(surahId: surah, clean: clean, qiraahOverride: "")
            let list = HighlightedSnippet.matchRanges(of: term, in: text).map { String(text[$0]) }
            let whole = NSRange(text.startIndex..., in: text)
            XCTAssertEqual(MushafPageTextView.matchRanges(of: term, in: text, within: whole).map { (text as NSString).substring(with: $0) }, list)
            XCTAssertEqual(HighlightedSnippet.matchSpans(in: text, term: term, guaranteeMatch: true).map { (text as NSString).substring(with: $0) }, list)
            // The words around them, as the family sweep names them.
            let tokens = WordTokens.tokens(in: text)
            let swept = CrossLanguageWordHighlight.matchedArabicTokens(query: term, displayText: text).map { tokens[$0] }
            XCTAssertTrue(swept.allSatisfy { HighlightedSnippet.hasHamza($0[...]) }, "\(term) in \(surah):\(ayah) sweeps \(swept)")
            XCTAssertEqual(swept.count, list.count)
            return list
        }
        for clean in [false, true] {
            XCTAssertEqual(try lit("ءالله", 10, 59, clean: clean).count, 1, "clean \(clean)")
            XCTAssertEqual(try lit("ءالله", 27, 59, clean: clean).count, 1, "clean \(clean)")
            XCTAssertEqual(try lit("ءالآن", 10, 51, clean: clean).count, 1, "clean \(clean)")
            XCTAssertEqual(try lit("ءالذكرين", 6, 143, clean: clean).count, 1, "clean \(clean)")
            XCTAssertEqual(try lit("ءأنذرتهم", 2, 6, clean: clean).count, 1, "clean \(clean)")
            // 2:22 has ٱلسَّمَآءَ, بِنَآءٗ and مَآءٗ, and no ما; 2:74 has ٱلۡمَآءُ beside three لَمَا.
            XCTAssertEqual(try lit("ماء", 2, 74, clean: clean).count, 1, "clean \(clean)")
        }
        // The hamza itself is lit, and nothing past the letters typed.
        let first = try XCTUnwrap(lit("ءالله", 10, 59).first)
        XCTAssertTrue(first.unicodeScalars.first?.value == 0x0621, first)
        // Without the hamza every Allah is still lit.
        let text = try XCTUnwrap(QuranData.shared.ayah(surah: 10, ayah: 59)).displayArabicText(surahId: 10, clean: false, qiraahOverride: "")
        XCTAssertEqual(HighlightedSnippet.matchRanges(of: "الله", in: text).count, 3)

        // Best Match hands its rows the word as typed, and every row lights something.
        let snapshot = try await snapshot()
        for term in ["ءالله", "ماء", "نساء", "شيء", "سماء", "جاء"] {
            let ranked = QuranRankedSearch.search(term, snapshot: snapshot, limit: 60)
            XCTAssertFalse(ranked.hits.isEmpty, term)
            for hit in ranked.hits {
                let text = try XCTUnwrap(QuranData.shared.ayah(surah: hit.surah, ayah: hit.ayah)).displayArabicText(surahId: hit.surah, clean: false, qiraahOverride: "")
                let ranges = HighlightedSnippet.matchRanges(of: ranked.highlight(for: hit), in: text, guaranteeMatch: true)
                XCTAssertFalse(ranges.isEmpty, "\(term): \(hit.surah):\(hit.ayah) lights nothing")
            }
        }
        XCTAssertEqual(QuranRankedSearch.search("ءالله", snapshot: snapshot, limit: 10).highlightQuery, "ءالله")
    }

    /// Q2: a stem found inside an unrelated word (صلاه in يَصۡلَىٰهَا, "burn in it") no longer throws out
    /// the ayahs whose ٱلصَّلَوٰةَ the skeleton matched whole.
    @MainActor
    func testPrayerIsNotBurning() async throws {
        let snapshot = try await snapshot()
        // الصلاة
        let ranked = QuranRankedSearch.search("\u{0627}\u{0644}\u{0635}\u{0644}\u{0627}\u{0629}", snapshot: snapshot, limit: 100)
        XCTAssertGreaterThanOrEqual(ranked.total, 50)
        let top = refs(Array(ranked.hits.prefix(10)))
        XCTAssertFalse(top.contains("92:15"))
        XCTAssertFalse(top.contains("17:18"))
        XCTAssertTrue(refs(ranked.hits).contains("2:3"))
    }

    /// Q9: the index for a riwayah chosen after the Quran loaded. A build that landed for a riwayah no
    /// longer on screen was dropped and nothing was started for the one that is, and the field's own
    /// build was for the riwayah the LOAD published, dropped the same way, so the search sat on
    /// "Preparing ayah search…" for good under any other riwayah (2026-11-11). Two switches in a row,
    /// the second before the first one's index lands, and no keystroke after.
    @MainActor
    func testIndexArrivesForTheRiwayahOnScreenAfterASwitch() async throws {
        let data = QuranData.shared
        let settings = Settings.shared
        let saved = settings.displayQiraah
        addTeardownBlock { @MainActor in
            settings.displayQiraah = saved
            _ = await Self.keystrokeSnapshot(timeout: 180)
        }
        await data.waitUntilLoaded()
        let fatihah3 = try XCTUnwrap(data.ayah(surah: 1, ayah: 3))
        guard fatihah3.rawArabicText(surahId: 1, qiraahOverride: Settings.Riwayah.qaloon).contains("مَلِكِ") else {
            throw XCTSkip("Qalun's text is not loaded in this simulator (showOtherQiraatReciters is off)")
        }
        let others = [Settings.Riwayah.warsh, Settings.Riwayah.qaloon, ""]
            .filter { $0 != (settings.displayQiraahForArabic ?? "") }
        let launchSnapshot = await Self.keystrokeSnapshot(timeout: 180)
        XCTAssertNotNil(launchSnapshot, "no index for the launch riwayah")

        settings.displayQiraah = others[0]
        XCTAssertNil(data.verseSearchSnapshot(), "an index built for another riwayah was served")
        settings.displayQiraah = others[1]
        let expected = settings.displayQiraahForArabic ?? ""

        let deadline = Date().addingTimeInterval(180)
        while !data.isVerseSearchReady, Date() < deadline {
            try await Task.sleep(nanoseconds: 250_000_000)
        }
        XCTAssertTrue(data.isVerseSearchReady, "still preparing 180 s after the switch")
        XCTAssertEqual(data.verseSearchSnapshot()?.qiraahKey, expected)
    }

    /// What a keystroke does (`QuranView.handleAyahSearchChange`): ask for the index, read it when it is
    /// there. Nil when no index for the riwayah on screen arrives in time.
    @MainActor
    private static func keystrokeSnapshot(timeout: TimeInterval) async -> QuranData.VerseSearchSnapshot? {
        let data = QuranData.shared
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            data.ensureVerseSearchIndex()
            if data.isVerseSearchReady, let snapshot = data.verseSearchSnapshot(),
               snapshot.qiraahKey == (Settings.shared.displayQiraahForArabic ?? "") {
                return snapshot
            }
            try? await Task.sleep(nanoseconds: 250_000_000)
        }
        return nil
    }

    /// Q8: an en or em dash is a word break, so words it joins neither glue nor match across it.
    func testDashIsAWordBreak() {
        XCTAssertEqual(Settings.shared.cleanSearch("forefathers\u{2014}Abraham", whitespace: true), "forefathers abraham")
        XCTAssertEqual(Settings.shared.cleanSearch("2020\u{2013}24", whitespace: true), "2020 24")
        XCTAssertEqual(Settings.shared.cleanSearch("All-Knowing", whitespace: true), "allknowing")
    }

    /// The spellings helper itself: the seats go (a word-initial alef keeps its hamza seat), the final
    /// ya and alef maqsura swap, and a word with nothing to change has no other spelling.
    func testArabicQuerySpellings() {
        // شيئا -> شيا
        XCTAssertTrue(SearchFoldTables.arabicQuerySpellings(of: "\u{0634}\u{064A}\u{0626}\u{0627}")
            .contains("\u{0634}\u{064A}\u{0627}"))
        // أسألك keeps its first أ: أسلك
        XCTAssertTrue(SearchFoldTables.arabicQuerySpellings(of: "\u{0623}\u{0633}\u{0623}\u{0644}\u{0643}")
            .contains("\u{0623}\u{0633}\u{0644}\u{0643}"))
        // موسي -> موسى
        XCTAssertTrue(SearchFoldTables.arabicQuerySpellings(of: "\u{0645}\u{0648}\u{0633}\u{064A}")
            .contains("\u{0645}\u{0648}\u{0633}\u{0649}"))
        // كتب
        XCTAssertEqual(SearchFoldTables.arabicQuerySpellings(of: "\u{0643}\u{062A}\u{0628}"), [])
        XCTAssertEqual(SearchFoldTables.arabicQuerySpellings(of: "mercy"), [])
    }

    // MARK: - 2026-12-19: the mushaf's waw nouns, Without, and stems

    /// The seven nouns the mushaf writes with a waw (ٱلزَّكَوٰة, ٱلصَّلَوٰة, ٱلۡحَيَوٰة ...) are found by their
    /// modern spelling in the exact scan, with the article or bare. The scan listed none of them.
    @MainActor
    func testModernSpellingFindsTheMushafsWawNouns() async throws {
        let snapshot = try await snapshot()
        // الزكاة
        let zakah = snapshot.search(term: "\u{0627}\u{0644}\u{0632}\u{0643}\u{0627}\u{0629}", limit: .max)
        XCTAssertEqual(zakah.count, 28)
        XCTAssertTrue(refs(zakah).contains("2:43"))
        XCTAssertEqual(refs(zakah), refs(zakah.sorted { ($0.surah, $0.ayah) < ($1.surah, $1.ayah) }), "mushaf order")
        // زكاة, bare: the same ayahs and the two that say it without the article (18:81, 19:13)
        let bare = refs(snapshot.search(term: "\u{0632}\u{0643}\u{0627}\u{0629}", limit: .max))
        XCTAssertTrue(Set(refs(zakah)).isSubset(of: Set(bare)))
        XCTAssertTrue(bare.contains("19:13"))
        // الصلاة
        let salah = snapshot.search(term: "\u{0627}\u{0644}\u{0635}\u{0644}\u{0627}\u{0629}", limit: .max)
        XCTAssertEqual(salah.count, 61)
        XCTAssertTrue(refs(salah).contains("2:3"))
        XCTAssertFalse(refs(salah).contains("92:15"), "burning is not prayer")
        // الحياة الدنيا, a phrase with one of them inside
        let life = refs(snapshot.search(term: "\u{0627}\u{0644}\u{062D}\u{064A}\u{0627}\u{0629} \u{0627}\u{0644}\u{062F}\u{0646}\u{064A}\u{0627}", limit: .max))
        XCTAssertEqual(life.count, 61)
        XCTAssertTrue(life.contains("2:85"))
        // كمشكاة, بالغداة
        XCTAssertEqual(refs(snapshot.search(term: "\u{0643}\u{0645}\u{0634}\u{0643}\u{0627}\u{0629}", limit: .max)), ["24:35"])
        XCTAssertEqual(refs(snapshot.search(term: "\u{0628}\u{0627}\u{0644}\u{063A}\u{062F}\u{0627}\u{0629}", limit: .max)), ["6:52", "18:28"])
    }

    /// The reading helper: only a word that IS the noun, behind its clitics, with the ta marbuta closing it.
    func testMushafReadingIsOnlyForTheNounItself() {
        func reading(_ text: String) -> String? {
            SearchFoldTables.mushafReading(ofFolded: Settings.shared.cleanSearch(text, whitespace: true))
        }
        // الزكاة -> الزكوه, وبالصلاة -> وبالصلوه, الحياة الدنيا -> الحيوه الدنيا
        XCTAssertEqual(reading("\u{0627}\u{0644}\u{0632}\u{0643}\u{0627}\u{0629}"), "\u{0627}\u{0644}\u{0632}\u{0643}\u{0648}\u{0647}")
        XCTAssertEqual(reading("\u{0648}\u{0628}\u{0627}\u{0644}\u{0635}\u{0644}\u{0627}\u{0629}"), "\u{0648}\u{0628}\u{0627}\u{0644}\u{0635}\u{0644}\u{0648}\u{0647}")
        XCTAssertEqual(reading("\u{0627}\u{0644}\u{062D}\u{064A}\u{0627}\u{0629} \u{0627}\u{0644}\u{062F}\u{0646}\u{064A}\u{0627}"), "\u{0627}\u{0644}\u{062D}\u{064A}\u{0648}\u{0647} \u{0627}\u{0644}\u{062F}\u{0646}\u{064A}\u{0627}")
        // زكاها (91:9), نجاهم, علمناه, صلاتهم: other words
        XCTAssertNil(reading("\u{0632}\u{0643}\u{0627}\u{0647}\u{0627}"))
        XCTAssertNil(reading("\u{0646}\u{062C}\u{0627}\u{0647}\u{0645}"))
        XCTAssertNil(reading("\u{0639}\u{0644}\u{0645}\u{0646}\u{0627}\u{0647}"))
        XCTAssertNil(reading("\u{0635}\u{0644}\u{0627}\u{062A}\u{0647}\u{0645}"))
        XCTAssertNil(reading("mercy"))
    }

    /// Abu, 2026-12-19: "Without: الزكاة" over a search for ألز listed 2:43, 2:83 and 2:110, the very
    /// ayahs of ٱلزَّكَوٰةَ. A Without word leaves out every ayah a search for that word would list.
    @MainActor
    func testWithoutLeavesOutTheMushafsSpelling() async throws {
        let snapshot = try await snapshot()
        var filters = QuranSearchFilters()
        let typed = "\u{0623}\u{0644}\u{0632}"   // ألز
        let all = refs(snapshot.search(term: filters.compile(typed).exact, limit: .max))
        XCTAssertTrue(all.contains("2:43"), "the control: 2:43 is found before the filter")
        filters.excluded = "\u{0627}\u{0644}\u{0632}\u{0643}\u{0627}\u{0629}"
        let without = snapshot.search(term: filters.compile(typed).exact, limit: .max)
        XCTAssertFalse(without.isEmpty)
        let zakah = Set(refs(snapshot.search(term: "\u{0627}\u{0644}\u{0632}\u{0643}\u{0627}\u{0629}", limit: .max)))
        XCTAssertTrue(Set(refs(without)).isDisjoint(with: zakah), "\(Set(refs(without)).intersection(zakah).sorted())")
        for gone in ["2:43", "2:83", "2:110"] { XCTAssertFalse(refs(without).contains(gone), gone) }
        // Nothing else goes: what is left is the unfiltered list minus the ayahs of the word.
        XCTAssertEqual(Set(refs(without)), Set(all).subtracting(zakah))
    }

    /// A Without word typed with a bare ء reads as that word, not as its hamza-less stub: "ماء" folded
    /// to "ما" and left out every ayah with the particle.
    @MainActor
    func testWithoutKeepsATypedHamza() async throws {
        let snapshot = try await snapshot()
        var filters = QuranSearchFilters()
        filters.excluded = "\u{0645}\u{0627}\u{0621}"   // ماء
        let typed = "\u{0627}\u{0646}\u{0632}\u{0644}"       // انزل
        let without = refs(snapshot.search(term: filters.compile(typed).exact, limit: .max))
        // 2:4: بِمَآ أُنزِلَ إِلَيۡكَ, the particle and no water
        XCTAssertTrue(without.contains("2:4"), "\(without.count) ayahs")
        // 2:22: وَأَنزَلَ مِنَ ٱلسَّمَآءِ مَآءٗ
        XCTAssertFalse(without.contains("2:22"))
        let water = Set(refs(snapshot.search(term: "\u{0645}\u{0627}\u{0621}", limit: .max)))
        XCTAssertTrue(Set(without).isDisjoint(with: water))
    }

    /// Abu, 2026-12-19: Best Match for الميزان ended with 67:8, 8:37 and 3:179 (تَمَيَّزُ, لِيَمِيزَ, يَمِيزَ:
    /// "to tell apart"), reached because the word stems to the letters ميز. A stem counts where it
    /// stands as a word's stem, not as letters inside another word.
    @MainActor
    func testAStemIsNotLettersInsideAnotherWord() async throws {
        let snapshot = try await snapshot()
        let scale = QuranRankedSearch.search("\u{0627}\u{0644}\u{0645}\u{064A}\u{0632}\u{0627}\u{0646}", snapshot: snapshot, limit: 200)
        XCTAssertEqual(Set(refs(scale.hits)), ["6:152", "7:85", "11:84", "11:85", "42:17", "55:7", "55:8", "55:9", "57:25"])
        // المؤمنون still reaches its inflections: 2:8 has بِمُؤۡمِنِينَ and no المؤمنون
        let believers = QuranRankedSearch.search("\u{0627}\u{0644}\u{0645}\u{0624}\u{0645}\u{0646}\u{0648}\u{0646}", snapshot: snapshot, limit: 2000)
        XCTAssertTrue(refs(believers.hits).contains("2:8"))
        // الوالدين reaches بِوَٰلِدَيۡهِ (19:14, 31:14, 46:15: the stem with two endings)
        let parents = QuranRankedSearch.search("\u{0627}\u{0644}\u{0648}\u{0627}\u{0644}\u{062F}\u{064A}\u{0646}", snapshot: snapshot, limit: 2000)
        XCTAssertTrue(refs(parents.hits).contains("46:15"), "\(refs(parents.hits))")
    }

    /// A row reached through a stem paints the stem it carries; a row carrying the typed word paints that.
    @MainActor
    func testAStemRowPaintsItsStem() async throws {
        let snapshot = try await snapshot()
        let typed = "\u{0627}\u{0644}\u{0645}\u{0624}\u{0645}\u{0646}\u{0648}\u{0646}"
        let believers = QuranRankedSearch.search(typed, snapshot: snapshot, limit: 2000)
        let folded = Settings.shared.cleanSearch(typed, whitespace: true)
        let stem = QuranRankedSearch.stemArabic(folded)
        XCTAssertNotEqual(stem, folded)
        let inflected = try XCTUnwrap(believers.hits.first { $0.surah == 2 && $0.ayah == 8 })
        XCTAssertEqual(believers.highlight(for: inflected), stem)
        let direct = try XCTUnwrap(believers.hits.first { $0.arabicBlob.contains(folded) })
        XCTAssertEqual(believers.highlight(for: direct), believers.highlightQuery)
        XCTAssertEqual(believers.highlightQuery, folded)
    }

    /// The ranked list knows the mushaf's spelling too: Best Match for الصلاة and الزكاة is the exact
    /// list's ayahs (one more for الزكاة, زَكَّىٰهَا in 91:9), and the rows paint the letters they carry.
    @MainActor
    func testBestMatchKnowsTheMushafsSpelling() async throws {
        let snapshot = try await snapshot()
        let salah = "\u{0627}\u{0644}\u{0635}\u{0644}\u{0627}\u{0629}"
        let plain = Set(refs(snapshot.search(term: salah, limit: .max)))
        let ranked = QuranRankedSearch.search(salah, snapshot: snapshot, limit: 7000)
        XCTAssertEqual(Set(refs(ranked.hits)), plain)
        XCTAssertEqual(ranked.highlightQuery, "\u{0627}\u{0644}\u{0635}\u{0644}\u{0648}\u{0647}")
        let zakah = QuranRankedSearch.search("\u{0627}\u{0644}\u{0632}\u{0643}\u{0627}\u{0629}", snapshot: snapshot, limit: 7000)
        XCTAssertEqual(Set(refs(zakah.hits)).subtracting(refs(snapshot.search(term: "\u{0627}\u{0644}\u{0632}\u{0643}\u{0627}\u{0629}", limit: .max))), ["91:9"])
    }

    /// The mushaf writes ٱلَّيۡل with one lam: a typed الليل listed nothing in the exact scan, and Best
    /// Match reached it through the letters ليل alone, with قَلِيلٗا in 80 ayahs beside it.
    @MainActor
    func testTheNightIsFoundAsTheMushafWritesIt() async throws {
        let snapshot = try await snapshot()
        let night = "\u{0627}\u{0644}\u{0644}\u{064A}\u{0644}"
        let plain = refs(snapshot.search(term: night, limit: .max))
        XCTAssertEqual(plain.count, 65)
        // 92:1 وَٱلَّيۡلِ, 37:138 وَبِٱلَّيۡلِ, 2:164 ٱلَّيۡلِ وَٱلنَّهَارِ
        for ayah in ["92:1", "37:138", "2:164"] { XCTAssertTrue(plain.contains(ayah), ayah) }
        let phrase = refs(snapshot.search(term: "\u{0627}\u{0644}\u{0644}\u{064A}\u{0644} \u{0648}\u{0627}\u{0644}\u{0646}\u{0647}\u{0627}\u{0631}", limit: .max))
        XCTAssertTrue(phrase.contains("2:164"), "\(phrase)")
        let ranked = QuranRankedSearch.search(night, snapshot: snapshot, limit: 7000)
        XCTAssertTrue(Set(plain).isSubset(of: Set(refs(ranked.hits))))
        // 2:41: ثَمَنٗا قَلِيلٗا and no night
        XCTAssertFalse(refs(ranked.hits).contains("2:41"))
        XCTAssertEqual(ranked.highlightQuery, "\u{0627}\u{0644}\u{064A}\u{0644}")
        // The row paints the word: the typed spelling lit a fragment before.
        let spans = HighlightedSnippet.matchSpans(in: "\u{0648}\u{064E}\u{0671}\u{0644}\u{064E}\u{0651}\u{064A}\u{06E1}\u{0644}\u{0650} \u{0625}\u{0650}\u{0630}\u{064E}\u{0627} \u{064A}\u{064E}\u{063A}\u{06E1}\u{0634}\u{064E}\u{0649}\u{0670}", term: night, guaranteeMatch: true)
        XCTAssertEqual(spans.count, 1)
        XCTAssertGreaterThanOrEqual(spans.first?.length ?? 0, 5)
        // اللاتي (4:15) and اللذان (4:16)
        XCTAssertTrue(refs(snapshot.search(term: "\u{0627}\u{0644}\u{0644}\u{0627}\u{062A}\u{064A}", limit: .max)).contains("4:15"))
        XCTAssertTrue(refs(snapshot.search(term: "\u{0627}\u{0644}\u{0644}\u{0630}\u{0627}\u{0646}", limit: .max)).contains("4:16"))
    }

    /// What may stand around a stem: the asking أ, the calling يا, an opened ta marbuta, the mushaf's
    /// ـٰت, the pronoun with its small waw. And what may not: the س of the future before a noun.
    @MainActor
    func testAStemStandsBehindItsCliticsAndEndings() async throws {
        let snapshot = try await snapshot()
        func ranked(_ word: String) -> [String] { refs(QuranRankedSearch.search(word, snapshot: snapshot, limit: 7000).hits) }
        // عذابا: 26:204 أَفَبِعَذَابِنَا
        XCTAssertTrue(ranked("\u{0639}\u{0630}\u{0627}\u{0628}\u{0627}").contains("26:204"))
        // الوالدين: 19:32 بِوَٰلِدَتِي, and not 7:133 وَٱلدَّمَ (blood)
        let parents = ranked("\u{0627}\u{0644}\u{0648}\u{0627}\u{0644}\u{062F}\u{064A}\u{0646}")
        XCTAssertTrue(parents.contains("19:32"))
        XCTAssertFalse(parents.contains("7:133"))
        // السموات: 71:15 سَبۡعَ سَمَٰوَٰتٖ
        XCTAssertTrue(ranked("\u{0627}\u{0644}\u{0633}\u{0645}\u{0648}\u{0627}\u{062A}").contains("71:15"))
        // الكتاب: 84:7 كِتَٰبَهُۥ
        XCTAssertTrue(ranked("\u{0627}\u{0644}\u{0643}\u{062A}\u{0627}\u{0628}").contains("84:7"))
        // قومهم: 11:50 قَالَ يَٰقَوۡمِ, and not 44:43 شَجَرَتَ ٱلزَّقُّومِ
        let people = ranked("\u{0642}\u{0648}\u{0645}\u{0647}\u{0645}")
        XCTAssertTrue(people.contains("11:50"))
        XCTAssertFalse(people.contains("44:43"))
        // الموت: not 2:33 غَيۡبَ ٱلسَّمَٰوَٰتِ (the heavens are no "will die")
        let death = ranked("\u{0627}\u{0644}\u{0645}\u{0648}\u{062A}")
        XCTAssertTrue(death.contains("3:185"))
        XCTAssertFalse(death.contains("2:33"))
        // يعلمون: 26:227 وَسَيَعۡلَمُ, the future before a verb
        XCTAssertTrue(ranked("\u{064A}\u{0639}\u{0644}\u{0645}\u{0648}\u{0646}").contains("26:227"))
        // الدين: not 28:20 أَقۡصَا ٱلۡمَدِينَةِ
        XCTAssertFalse(ranked("\u{0627}\u{0644}\u{062F}\u{064A}\u{0646}").contains("28:20"))
    }

    /// A stem row whose word differs from the typed one only in its alifs paints the typed word: the
    /// highlight reads past alifs and lights all of ٱلسَّمَٰوَٰتِ, not the three letters سمو.
    @MainActor
    func testAStemRowWithTheWordPaintsTheWord() async throws {
        let snapshot = try await snapshot()
        let heavens = QuranRankedSearch.search("\u{0627}\u{0644}\u{0633}\u{0645}\u{0648}\u{0627}\u{062A}", snapshot: snapshot, limit: 7000)
        let row = try XCTUnwrap(heavens.hits.first { $0.surah == 2 && $0.ayah == 33 })
        XCTAssertEqual(heavens.highlight(for: row), Settings.shared.cleanSearch("\u{0627}\u{0644}\u{0633}\u{0645}\u{0648}\u{0627}\u{062A}", whitespace: true))
        let spans = HighlightedSnippet.matchSpans(in: "\u{0644}\u{064E}\u{0647}\u{064F}\u{06E5} \u{0645}\u{064E}\u{0627} \u{0641}\u{0650}\u{064A} \u{0671}\u{0644}\u{0633}\u{064E}\u{0651}\u{0645}\u{064E}\u{0670}\u{0648}\u{064E}\u{0670}\u{062A}\u{0650} \u{0648}\u{064E}\u{0645}\u{064E}\u{0627} \u{0641}\u{0650}\u{064A} \u{0671}\u{0644}\u{06E1}\u{0623}\u{064E}\u{0631}\u{06E1}\u{0636}\u{0650}", term: heavens.highlight(for: row), guaranteeMatch: true)
        XCTAssertEqual(spans.count, 1)
        XCTAssertGreaterThanOrEqual(spans.first?.length ?? 0, 10)
    }

    // MARK: - 2026-12-20: a stem counts by the word's root

    /// The table the root rule reads: every word of the Hafs text lines up with the morphology
    /// pack, and every word the Arabic lane holds is a word of the table (the lane's three folds of
    /// an ayah are the table's three folds of each word).
    @MainActor
    func testEveryWordOfTheLanesHasItsRootEntry() async throws {
        let snapshot = try await snapshot()
        try XCTSkipUnless(MorphologyStore.isBundled)
        let started = Date()
        let table = try XCTUnwrap(QuranRankedSearch.WordRoots(surahs: snapshot.surahs))
        print("WORDROOTS built in \(Int(Date().timeIntervalSince(started) * 1000)) ms: \(table.packs.count) words, blob \(table.blob.count) bytes")
        XCTAssertEqual(table.unaligned, 0)
        var unknown: [String] = []
        for entry in snapshot.verseIndex {
            for word in entry.arabicTokens where table.roots(of: word) == nil { unknown.append("\(entry.id) \(word)") }
        }
        XCTAssertTrue(unknown.isEmpty, "\(unknown.count) lane words the table lacks: \(unknown.prefix(12))")
        func letters(_ word: String) -> [String] {
            (table.roots(of: Settings.shared.cleanSearch(word, whitespace: true)) ?? []).compactMap { MorphologyStore.shared.root(id: $0)?.letters }
        }
        // الميزان is filed under و ز ن, يميز under م ي ز, العلم and يعلمون under ع ل م
        XCTAssertEqual(letters("\u{0627}\u{0644}\u{0645}\u{064A}\u{0632}\u{0627}\u{0646}"), ["\u{0648} \u{0632} \u{0646}"])
        XCTAssertEqual(letters("\u{064A}\u{0645}\u{064A}\u{0632}"), ["\u{0645} \u{064A} \u{0632}"])
        XCTAssertEqual(letters("\u{0627}\u{0644}\u{0639}\u{0644}\u{0645}"), ["\u{0639} \u{0644} \u{0645}"])
        XCTAssertEqual(letters("\u{064A}\u{0639}\u{0644}\u{0645}\u{0648}\u{0646}"), ["\u{0639} \u{0644} \u{0645}"])
        // فرعون is a word of the Quran with no root
        XCTAssertEqual(table.roots(of: Settings.shared.cleanSearch("\u{0641}\u{0631}\u{0639}\u{0648}\u{0646}", whitespace: true)), [])
    }

    /// Word: only what was typed. A stem counts behind the particles and endings a word takes, and
    /// never inside a word the corpus files under another root. A word of the SAME root with other
    /// letters around the stem (يَعۡلَمُونَ for العلم) is Match: Root's to find, not this list's.
    @MainActor
    func testWordListsOnlyTheTypedWord() async throws {
        let snapshot = try await snapshot()
        try XCTSkipUnless(MorphologyStore.isBundled)
        func ranked(_ word: String) -> [String] { refs(QuranRankedSearch.search(word, snapshot: snapshot, limit: 7000).hits) }
        // العلم: 67:26 إِنَّمَا ٱلۡعِلۡمُ عِندَ ٱللَّهِ, and not 2:13 وَلَٰكِن لَّا يَعۡلَمُونَ (the verb and no noun)
        let knowledge = QuranRankedSearch.search("\u{0627}\u{0644}\u{0639}\u{0644}\u{0645}", snapshot: snapshot, limit: 7000)
        print("WORD ilm \(knowledge.total)")
        XCTAssertTrue(refs(knowledge.hits).contains("67:26"))
        XCTAssertFalse(refs(knowledge.hits).contains("2:13"), "\(knowledge.total) ayahs")
        // الموت: 3:185 ذَآئِقَةُ ٱلۡمَوۡتِ, not 3:102 وَلَا تَمُوتُنَّ (Root's), not 2:33 (ٱلسَّمَٰوَٰتِ, another root)
        let death = ranked("\u{0627}\u{0644}\u{0645}\u{0648}\u{062A}")
        XCTAssertTrue(death.contains("3:185"))
        XCTAssertFalse(death.contains("3:102"))
        XCTAssertFalse(death.contains("2:33"))
        // الميزان: the nine ayahs of the word, يَمِيزَ is another root
        XCTAssertEqual(Set(ranked("\u{0627}\u{0644}\u{0645}\u{064A}\u{0632}\u{0627}\u{0646}")), ["6:152", "7:85", "11:84", "11:85", "42:17", "55:7", "55:8", "55:9", "57:25"])
        // المال: not 1:4 مَٰلِكِ يَوۡمِ ٱلدِّينِ (master: مال and ك by its letters), not 47:1 أَعۡمَٰلَهُمۡ
        let wealth = ranked("\u{0627}\u{0644}\u{0645}\u{0627}\u{0644}")
        XCTAssertTrue(wealth.contains("18:46"))
        XCTAssertFalse(wealth.contains("1:4"))
        XCTAssertFalse(wealth.contains("47:1"))
        // النهار: not 2:25 تَجۡرِي مِن تَحۡتِهَا ٱلۡأَنۡهَٰرُ (rivers)
        XCTAssertFalse(ranked("\u{0627}\u{0644}\u{0646}\u{0647}\u{0627}\u{0631}").contains("2:25"))
        // كتابهم: not 20:122 فَتَابَ عَلَيۡهِ (the stemmer reads its ك as a preposition and leaves تاب, "repented")
        XCTAssertFalse(ranked("\u{0643}\u{062A}\u{0627}\u{0628}\u{0647}\u{0645}").contains("20:122"))
        // الأمر: 3:154 إِنَّ ٱلۡأَمۡرَ كُلَّهُۥ لِلَّهِ, and not 111:4 وَٱمۡرَأَتُهُۥ (his wife)
        let command = ranked("\u{0627}\u{0644}\u{0623}\u{0645}\u{0631}")
        XCTAssertTrue(command.contains("3:154"))
        XCTAssertFalse(command.contains("111:4"))
        // The typed words name their roots, for the Word | Root switch and the ROOTS AND WORDS rows
        let scale = QuranRankedSearch.search("\u{0627}\u{0644}\u{0645}\u{064A}\u{0632}\u{0627}\u{0646}", snapshot: snapshot, limit: 10)
        XCTAssertEqual(scale.roots.compactMap { MorphologyStore.shared.root(id: $0)?.letters }, ["\u{0648} \u{0632} \u{0646}"])
        XCTAssertEqual(scale.asked, "\u{0627}\u{0644}\u{0645}\u{064A}\u{0632}\u{0627}\u{0646}")
        XCTAssertEqual(scale.words, 1)
        // ...two for a spelling two words share: الإيمان is faith (ء م ن) and, as ٱلۡأَيۡمَٰن, oaths (ي م ن)
        let faith = QuranRankedSearch.search("\u{0627}\u{0644}\u{0625}\u{064A}\u{0645}\u{0627}\u{0646}", snapshot: snapshot, limit: 10)
        XCTAssertEqual(Set(faith.roots.compactMap { MorphologyStore.shared.root(id: $0)?.letters }), ["\u{0621} \u{0645} \u{0646}", "\u{064A} \u{0645} \u{0646}"])
        // ...one per word of a phrase, and none for a particle
        let nightAndDay = QuranRankedSearch.search("\u{0627}\u{0644}\u{0644}\u{064A}\u{0644} \u{0648}\u{0627}\u{0644}\u{0646}\u{0647}\u{0627}\u{0631}", snapshot: snapshot, limit: 10)
        XCTAssertEqual(nightAndDay.words, 2)
        XCTAssertEqual(nightAndDay.roots.compactMap { MorphologyStore.shared.root(id: $0)?.letters }, ["\u{0644} \u{064A} \u{0644}", "\u{0646} \u{0647} \u{0631}"])
        XCTAssertTrue(QuranRankedSearch.search("\u{0645}\u{0646}", snapshot: snapshot, limit: 10).roots.isEmpty)
        // What the screen asks when the ranked lane sat out says the same
        let asked = QuranRankedSearch.typedRoots("\u{0627}\u{0644}\u{0645}\u{064A}\u{0632}\u{0627}\u{0646}", snapshot: snapshot)
        XCTAssertEqual(asked.roots, scale.roots)
        XCTAssertEqual(asked.words, 1)
        XCTAssertTrue(asked.hits.isEmpty)
    }

    /// Abu, 2026-12-20: "allow me to only search just for what I searched or all roots". Root lists
    /// every ayah holding a word of the typed word's root, whatever its letters: الميزان lists
    /// ٱلۡوَزۡنُ and مَوَٰزِينُهُۥ. The same ayahs in both orders, each row painting its own words.
    @MainActor
    func testRootListsEveryWordOfTheRoot() async throws {
        let snapshot = try await snapshot()
        try XCTSkipUnless(MorphologyStore.isBundled)
        let scale = "\u{0627}\u{0644}\u{0645}\u{064A}\u{0632}\u{0627}\u{0646}"
        let inOrder = QuranRankedSearch.rootSearch(scale, snapshot: snapshot, ranked: false, limit: .max)
        // و ز ن: 23 words in 21 ayahs
        XCTAssertEqual(inOrder.total, 21)
        XCTAssertEqual(inOrder.hits.count, 21)
        XCTAssertEqual(inOrder.roots.compactMap { MorphologyStore.shared.root(id: $0)?.letters }, ["\u{0648} \u{0632} \u{0646}"])
        XCTAssertTrue(inOrder.rootless.isEmpty)
        let list = refs(inOrder.hits)
        // 7:8 وَٱلۡوَزۡنُ يَوۡمَئِذٍ ٱلۡحَقُّ, 101:6 مَن ثَقُلَتۡ مَوَٰزِينُهُۥ, 26:182 وَزِنُواْ, 55:9 ٱلۡمِيزَانَ
        for ayah in ["7:8", "101:6", "26:182", "55:9"] { XCTAssertTrue(list.contains(ayah), ayah) }
        // The mushaf's order
        XCTAssertEqual(list, list.sorted { first, second in
            let one = first.split(separator: ":").compactMap { Int($0) }, other = second.split(separator: ":").compactMap { Int($0) }
            return (one[0], one[1]) < (other[0], other[1])
        })
        XCTAssertEqual(refs(QuranRankedSearch.rootSearch(scale, snapshot: snapshot, ranked: false, descending: true, limit: .max).hits), list.reversed())
        // Best Match: the same ayahs, the nine with the typed word first
        let best = QuranRankedSearch.rootSearch(scale, snapshot: snapshot, ranked: true, limit: .max)
        XCTAssertEqual(best.total, 21)
        XCTAssertEqual(Set(refs(best.hits)), Set(list))
        let word = Set(refs(QuranRankedSearch.search(scale, snapshot: snapshot, limit: 7000).hits))
        XCTAssertEqual(Set(refs(Array(best.hits.prefix(word.count)))), word)
        // A page of it keeps the true total
        let page = QuranRankedSearch.rootSearch(scale, snapshot: snapshot, ranked: false, limit: 5, offset: 5)
        XCTAssertEqual(page.total, 21)
        XCTAssertEqual(refs(page.hits), Array(list[5..<10]))
        // Each row paints its own words of the root, whole: 7:8 has ٱلۡوَزۡنُ and مَوَٰزِينُهُۥ
        func clean(_ word: String) -> String { Settings.shared.cleanSearch(word, whitespace: true) }
        let weighing = try XCTUnwrap(inOrder.rowHighlights["7:8"])
        XCTAssertEqual(weighing.split(separator: " ").map(String.init), [clean("\u{0648}\u{064E}\u{0671}\u{0644}\u{06E1}\u{0648}\u{064E}\u{0632}\u{06E1}\u{0646}\u{064F}"), clean("\u{0645}\u{064E}\u{0648}\u{064E}\u{0670}\u{0632}\u{0650}\u{064A}\u{0646}\u{064F}\u{0647}\u{064F}\u{06E5}")])
        XCTAssertEqual(inOrder.wholeWordRows.count, 21)
        // ...and the row's painter finds them in the ayah as written
        let ayah = try XCTUnwrap(snapshot.surahs.first { $0.id == 7 }?.ayahs.first { $0.id == 8 }).textHafs
        let spans = HighlightedSnippet.matchSpans(in: ayah, term: weighing, guaranteeMatch: true, wordRule: .wholeWord)
        XCTAssertEqual(spans.count, 2, "\(weighing) in \(ayah)")
        // ...and by place, which is what the row lights: words 0 and 5, with the marks or without
        XCTAssertEqual(inOrder.rowWords["7:8"], [0, 5])
        XCTAssertEqual(inOrder.rowWords.count, 21)
        let verse = try XCTUnwrap(snapshot.surahs.first { $0.id == 7 }?.ayahs.first { $0.id == 8 })
        for clean in [false, true] {
            let shown = verse.displayArabicText(surahId: 7, clean: clean, removeDots: false)
            let lit = try XCTUnwrap(CrossLanguageWordHighlight.quranSpans(
                litWords: [0, 5], surah: 7, ayah: 8, rawText: verse.displayArabicText(surahId: 7, clean: false, removeDots: false),
                displayText: shown, saheeh: verse.textEnglishSaheeh, mustafa: verse.textEnglishMustafa))
            let words = lit.arabic.map { (shown as NSString).substring(with: $0).removingArabicDiacriticsAndSigns }
            XCTAssertEqual(words.count, 2)
            XCTAssertTrue(words[0].hasSuffix("\u{0648}\u{0632}\u{0646}"), "\(words)")
            XCTAssertTrue(words[1].hasPrefix("\u{0645}\u{0648}"), "\(words)")
            // "And the weighing [of deeds] that Day will be the truth. So those whose scales are heavy"
            let english = lit.saheeh.map { (verse.textEnglishSaheeh as NSString).substring(with: $0).lowercased() }
            XCTAssertTrue(english.contains { $0.contains("weighing") }, "\(english)")
            XCTAssertTrue(english.contains { $0.contains("scales") }, "\(english)")
        }
        // The text without its marks spells the second word another way: its spelling follows
        let cleanRows = QuranRankedSearch.rootSearch(scale, snapshot: snapshot, ranked: false, cleanText: true, limit: .max)
        let cleanSpans = HighlightedSnippet.matchSpans(in: verse.displayArabicText(surahId: 7, clean: true, removeDots: false),
                                                       term: try XCTUnwrap(cleanRows.rowHighlights["7:8"]), guaranteeMatch: true, wordRule: .wholeWord)
        XCTAssertEqual(cleanSpans.count, 2)

        // العلم: 2:13 وَلَٰكِن لَّا يَعۡلَمُونَ is here. ع ل م: 854 words in 728 ayahs
        let knowledge = QuranRankedSearch.rootSearch("\u{0627}\u{0644}\u{0639}\u{0644}\u{0645}", snapshot: snapshot, ranked: true, limit: .max)
        XCTAssertEqual(knowledge.total, 728)
        XCTAssertTrue(refs(knowledge.hits).contains("2:13"))
        // ...below the ayahs that have the noun: 67:26 إِنَّمَا ٱلۡعِلۡمُ عِندَ ٱللَّهِ
        let order = refs(knowledge.hits)
        XCTAssertLessThan(try XCTUnwrap(order.firstIndex(of: "67:26")), try XCTUnwrap(order.firstIndex(of: "2:13")))
        // الجنة: 72:1 نَفَرٞ مِّنَ ٱلۡجِنِّ, the jinn of the same root ج ن ن
        XCTAssertTrue(refs(QuranRankedSearch.rootSearch("\u{0627}\u{0644}\u{062C}\u{0646}\u{0629}", snapshot: snapshot, ranked: false, limit: .max).hits).contains("72:1"))
    }

    /// Root with more than a word, with Without, and with a word that has no root.
    @MainActor
    func testRootHonoursWordsAndWithout() async throws {
        let snapshot = try await snapshot()
        try XCTSkipUnless(MorphologyStore.isBundled)
        func root(_ words: String, any: Bool = false, without: [String] = []) -> QuranRankedSearch.Outcome {
            QuranRankedSearch.rootSearch(words, snapshot: snapshot, anyWord: any, without: without, ranked: false, limit: .max)
        }
        let scale = "\u{0627}\u{0644}\u{0645}\u{064A}\u{0632}\u{0627}\u{0646}", book = "\u{0627}\u{0644}\u{0643}\u{062A}\u{0627}\u{0628}"
        let scales = Set(refs(root(scale).hits)), books = Set(refs(root(book).hits))
        // Every word: an ayah holding a word of each root. 57:25 ٱلۡكِتَٰبَ وَٱلۡمِيزَانَ, 42:17 too
        let both = root(scale + " " + book)
        XCTAssertEqual(Set(refs(both.hits)), scales.intersection(books))
        XCTAssertTrue(refs(both.hits).contains("57:25"))
        XCTAssertEqual(both.words, 2)
        XCTAssertEqual(both.roots.count, 2)
        // Any word: either
        XCTAssertEqual(Set(refs(root(scale + " " + book, any: true).hits)), scales.union(books))
        // Without الحق: 7:8 وَٱلۡوَزۡنُ يَوۡمَئِذٍ ٱلۡحَقُّ leaves, 101:6 stays
        let truth = "\u{0627}\u{0644}\u{062D}\u{0642}"
        let kept = Set(refs(root(scale, without: [truth]).hits))
        XCTAssertFalse(kept.contains("7:8"))
        XCTAssertTrue(kept.contains("101:6"))
        XCTAssertTrue(kept.isSubset(of: scales))
        XCTAssertLessThan(kept.count, scales.count)
        // فرعون has no root: matched as typed, and said so
        let pharaoh = "\u{0641}\u{0631}\u{0639}\u{0648}\u{0646}"
        let named = root(pharaoh)
        XCTAssertEqual(named.rootless, [pharaoh])
        XCTAssertTrue(named.roots.isEmpty)
        XCTAssertEqual(Set(refs(named.hits)), Set(refs(QuranRankedSearch.search(pharaoh, snapshot: snapshot, limit: 7000).hits)))
        // ...named as it was typed: موسى, which the lanes fold to موسا
        XCTAssertEqual(root("\u{0645}\u{0648}\u{0633}\u{0649}").rootless, ["\u{0645}\u{0648}\u{0633}\u{0649}"])
        // ...beside a word that has one: 28:38 وَقَالَ فِرۡعَوۡنُ ... مَا عَلِمۡتُ
        let knew = root(pharaoh + " " + "\u{0627}\u{0644}\u{0639}\u{0644}\u{0645}")
        XCTAssertEqual(knew.rootless, [pharaoh])
        XCTAssertTrue(refs(knew.hits).contains("28:38"))
        // A scope keeps it to its surahs
        let inSeven = QuranRankedSearch.rootSearch(scale, snapshot: snapshot, scope: QuranSearchScope(surahs: [7], ranges: [], lane: .all), ranked: false, limit: .max)
        XCTAssertEqual(Set(refs(inSeven.hits)), scales.filter { $0.hasPrefix("7:") })
    }

    /// Root is one more Match choice: only for Arabic words, and only where a whole-Quran list is.
    func testMatchRootCompilesOnlyForArabicWords() {
        var filters = QuranSearchFilters()
        filters.match = .root
        let scale = "\u{0627}\u{0644}\u{0645}\u{064A}\u{0632}\u{0627}\u{0646}"
        XCTAssertEqual(filters.compile(scale).root, scale)
        XCTAssertEqual(filters.compile(scale).exact, scale)
        // Latin words have no root here: Root reads as Contains
        XCTAssertNil(filters.compile("mercy").root)
        XCTAssertEqual(filters.compile("mercy"), { var plain = QuranSearchFilters(); plain.match = .contains; return plain.compile("mercy") }())
        // Any other Match: no root
        filters.match = .wholeWord
        XCTAssertNil(filters.compile(scale).root)
        XCTAssertNil(QuranSearchFilters().compile(scale).root)
        // Root is the Word | Root switch's, never a line of a Match menu
        XCTAssertFalse(QuranSearchFilters.Match.wordCases.contains(.root))
        XCTAssertTrue(QuranSearchFilters.Match.allCases.contains(.root))
    }

    /// Word | Root heads every Quran search (Abu, 2026-12-21: "shouldnt word and root also be at
    /// the top? by default word?"). Word is the default, Root is a way of searching and not a
    /// filter (no chip, no Reset, no count on the Filters button), and a Match rule chosen under
    /// Word comes back when the switch returns to it.
    func testWordOrRootIsASwitchNotAFilter() {
        var filters = QuranSearchFilters()
        XCTAssertFalse(filters.byRoot, "Word is the default")
        XCTAssertEqual(filters.wordRule, .contains)
        XCTAssertFalse(filters.hasSessionFilters)
        XCTAssertEqual(filters.activeCount, 0)

        filters.byRoot = true
        XCTAssertEqual(filters.match, .root)
        XCTAssertFalse(filters.hasSessionFilters, "Root alone raises no Reset chip")
        XCTAssertEqual(filters.activeCount, 0, "Root alone is not counted as a filter")
        filters.byRoot = false
        XCTAssertEqual(filters.match, .contains)

        // A word rule survives a trip through Root
        filters.wordRule = .wholeWord
        XCTAssertTrue(filters.hasSessionFilters)
        XCTAssertEqual(filters.activeCount, 1)
        filters.exactLetters = true
        XCTAssertEqual(filters.activeCount, 2)
        filters.byRoot = true
        XCTAssertEqual(filters.match, .root)
        XCTAssertEqual(filters.wordRule, .wholeWord, "the rule waits behind Root")
        // ... and while it waits, neither spelling rule is counted or offers Reset
        XCTAssertEqual(filters.activeCount, 0)
        XCTAssertFalse(filters.hasSessionFilters)
        filters.byRoot = false
        XCTAssertEqual(filters.activeCount, 2)
        filters.exactLetters = false
        filters.byRoot = true
        filters.byRoot = true   // choosing Root again changes nothing
        XCTAssertEqual(filters.wordRule, .wholeWord)
        filters.byRoot = false
        XCTAssertEqual(filters.match, .wholeWord)
        XCTAssertFalse(filters.byRoot)

        // Choosing a word rule while Root is on leaves Root
        filters.byRoot = true
        filters.wordRule = .startsWith
        XCTAssertFalse(filters.byRoot)
        XCTAssertEqual(filters.match, .startsWith)
        // A Match menu can never hand Root in
        filters.wordRule = .root
        XCTAssertEqual(filters.match, .contains)

        // Reset clears the filters and leaves the switch where it is
        filters.wordRule = .exact
        filters.byRoot = true
        filters.resetSession()
        XCTAssertTrue(filters.byRoot)
        XCTAssertEqual(filters.wordRule, .contains)
        XCTAssertFalse(filters.hasSessionFilters)
    }

    /// Root is the root, and every row of it lights by place (Abu, 2026-12-20, on the list of what
    /// the first Root left undone: "Can we fix this"). A word that has a root is never answered by
    /// a look-alike of another root, which is also what used to leave a row lit by spelling.
    @MainActor
    func testRootNeverListsALookAlikeAndLightsEveryRowByPlace() async throws {
        let snapshot = try await snapshot()
        try XCTSkipUnless(MorphologyStore.isBundled)
        func root(_ words: String, surahs: Set<Int> = []) -> QuranRankedSearch.Outcome {
            QuranRankedSearch.rootSearch(words, snapshot: snapshot,
                                         scope: surahs.isEmpty ? nil : QuranSearchScope(surahs: surahs, ranges: [], lane: .all),
                                         ranked: false, limit: .max)
        }
        // الأمر: 20:85 and 20:87 have ٱلسَّامِرِيُّ, a name. النهار: 9:109 has فَٱنۡهَارَ ("it collapsed").
        // الناس: 25:49 has وَأَنَاسِيَّ, which the corpus files under ء ن س.
        let command = root("\u{0627}\u{0644}\u{0623}\u{0645}\u{0631}")
        XCTAssertFalse(refs(command.hits).contains("20:85"))
        XCTAssertFalse(refs(command.hits).contains("20:87"))
        // 3:154 هَل لَّنَا مِنَ ٱلۡأَمۡرِ مِن شَيۡءٖ stays
        XCTAssertTrue(refs(command.hits).contains("3:154"))
        XCTAssertFalse(refs(root("\u{0627}\u{0644}\u{0646}\u{0647}\u{0627}\u{0631}").hits).contains("9:109"))
        let people = root("\u{0627}\u{0644}\u{0646}\u{0627}\u{0633}")
        XCTAssertFalse(refs(people.hits).contains("25:49"))
        // ...while أُنَاس is the same word, of a root the lexicons join to it: 2:60 كُلُّ أُنَاسٖ مَّشۡرَبَهُمۡ
        XCTAssertTrue(refs(people.hits).contains("2:60"))
        XCTAssertEqual(people.rowWords["2:60"]?.count, 1)
        // المن in Aal Imran: 3:164 لَقَدۡ مَنَّ ٱللَّهُ is a word of م ن ن; 3:17 وَٱلۡمُنفِقِينَ only wears its letters
        let favour = root("\u{0627}\u{0644}\u{0645}\u{0646}", surahs: [3])
        XCTAssertTrue(refs(favour.hits).contains("3:164"))
        XCTAssertFalse(refs(favour.hits).contains("3:17"))
        // Every lit word of a rooted search is a word of its root, or a rootless word that is it
        for word in ["\u{0627}\u{0644}\u{0623}\u{0645}\u{0631}", "\u{0627}\u{0644}\u{0646}\u{0647}\u{0627}\u{0631}", "\u{0642}\u{0644}",
                     "\u{0627}\u{0644}\u{0639}\u{0644}\u{0645}", "\u{0627}\u{0644}\u{0645}\u{0646}"] {
            let outcome = root(word)
            let roots = Set(outcome.roots)
            XCTAssertFalse(roots.isEmpty, word)
            for entry in outcome.hits {
                let ids = try XCTUnwrap(MorphologyStore.shared.ids(surah: entry.surah, ayah: entry.ayah)).roots
                let lit = try XCTUnwrap(outcome.rowWords[entry.id], "\(word) \(entry.id)")
                XCTAssertFalse(lit.isEmpty, "\(word) \(entry.id)")
                for place in lit {
                    XCTAssertTrue(ids[place] == 0 || roots.contains(ids[place]), "\(word) \(entry.id) word \(place)")
                }
            }
        }
        // By place, every row of every search: words with a root, names and particles without one,
        // and several words together
        let queries = ["الجنة", "الناس", "الرحمة", "الصلاة", "الأمر", "قل", "الكتاب", "يوم", "الأرض", "الميزان", "النهار",
                       "الليل والنهار", "الله", "موسى", "الإيمان", "الزكاة", "صبر", "العلم", "فرعون", "من", "في", "إبراهيم",
                       "الحمد لله", "رب العالمين", "جهنم", "إن الله", "الذين آمنوا", "محمد", "عيسى ابن مريم", "على", "هارون",
                       "السماوات والأرض", "يا أيها الذين آمنوا", "نوح", "المن", "ذلك الكتاب"]
        let started = Date()
        for query in queries {
            let outcome = root(query)
            XCTAssertGreaterThan(outcome.total, 0, query)
            XCTAssertEqual(outcome.rowWords.count, outcome.hits.count, query)
            XCTAssertEqual(outcome.wholeWordRows.count, outcome.hits.count, query)
            print("ROOTROWS \(query) total=\(outcome.total) lit=\(outcome.rowWords.count)")
        }
        print("ROOTROWS all \(queries.count) in \(Int(Date().timeIntervalSince(started) * 1000)) ms")
    }

    /// Page mode lights a Root row's words by their PLACE in the ayah, as the row and the list reader
    /// do, so it lights the same word whatever the page writes: tashkeel shown or hidden. By
    /// spelling, 3:164 opened from المن lit every مِن of the ayah beside مَنَّ (Abu, 2026-12-20:
    /// "Can we fix this").
    @MainActor
    func testPageModeLightsARootRowsWordsByPlace() async throws {
        let snapshot = try await snapshot()
        try XCTSkipUnless(MorphologyStore.isBundled)
        let favour = QuranRankedSearch.rootSearch("\u{0627}\u{0644}\u{0645}\u{0646}", snapshot: snapshot,
                                                  scope: QuranSearchScope(surahs: [3], ranges: [], lane: .all),
                                                  ranked: false, limit: .max)
        let places = try XCTUnwrap(favour.rowWords["3:164"])
        XCTAssertEqual(places, [1], "3:164 has one word of the root: its second, مَنَّ")
        let raw = try XCTUnwrap(QuranData.shared.ayah(surah: 3, ayah: 164)?.textHafs)

        func lit(_ ayah: String) -> [String]? {
            let page = "\u{0642}\u{0628}\u{0644} " + ayah + " \u{0628}\u{0639}\u{062F}"
            let range = (page as NSString).range(of: ayah)
            return MushafPageTextView.placeRanges(of: places, surahID: 3, ayahID: 164, in: page, within: range)?
                .map { (page as NSString).substring(with: $0) }
        }
        // As the mushaf writes it: one word, the second, and none of the ayah's three مِن
        let shown = try XCTUnwrap(lit(raw))
        XCTAssertEqual(shown.count, 1)
        XCTAssertEqual(shown.first, WordTokens.tokens(in: raw)[1])
        // Tashkeel hidden: the same place, though the bare word is spelled like every مِن beside it
        let bare = raw.removingArabicDiacriticsAndSigns
        XCTAssertEqual(lit(bare), [WordTokens.tokens(in: bare)[1]])
        // A page that does not show those words (one word short) answers nil, and the caller falls
        // back to the spelling
        let short = WordTokens.tokens(in: raw).dropLast(2).joined(separator: " ")
        XCTAssertNil(lit(short))
    }

    // MARK: Bug hunt, round two (2026-12-25)

    /// A number typed in a hadith list finds the hadith that shows it, and 2564a for 2564, not every one that
    /// starts with those digits.
    func testANumberNamesItsOwnHadith() {
        func hadith(_ citation: String) -> HadithBookData.Hadith {
            HadithBookData.Hadith(id: 1, idInBook: 1, chapterId: 1, citation: citation, arabic: "", english: .init(narrator: "", text: "T"))
        }
        XCTAssertTrue(HadithListModel.isNumbered("2564", hadith("2564")))
        XCTAssertTrue(HadithListModel.isNumbered("2564", hadith("2564a")))
        XCTAssertFalse(HadithListModel.isNumbered("256", hadith("2564")))
    }

    /// A reminder saved while its target was written with the mark still opens its ayah.
    func testAReminderOpensItsAyahInBothSpellings() {
        for spelling in ["ayah:2:255", "āyah:2:255"] {
            guard case .ayah(let surah, let ayah)? = DailyReminderTarget(encoded: spelling) else { return XCTFail(spelling) }
            XCTAssertEqual([surah, ayah], [2, 255])
        }
    }

    /// The Bookmarks list keeps to the grades picked, by the test the hadiths under it pass (2026-12-28).
    @MainActor
    func testTheBookmarksFollowTheGradeFilter() throws {
        func open(_ slug: String) throws -> (HadithCatalogBook, HadithBookData) {
            let book = try XCTUnwrap(HadithCatalogBook.bySlug[slug])
            return (book, try XCTUnwrap(HadithStore.shared.book(book)))
        }
        var filters = HadithSearchFilters()
        filters.grader = .all
        let (tirmidhi, data) = try open("tirmidhi")
        let ids = Set(data.hadiths.prefix(120).map(\.idInBook))
        XCTAssertFalse(filters.narrowsBookmarks)
        XCTAssertEqual(filters.kept(ids, of: tirmidhi, data: data), ids, "no filter keeps them all")

        filters.grades = [.daif]
        XCTAssertTrue(filters.narrowsBookmarks)
        let weak = filters.kept(ids, of: tirmidhi, data: data)
        XCTAssertFalse(weak.isEmpty)
        XCTAssertLessThan(weak.count, ids.count)
        for id in ids {
            let row = try XCTUnwrap(data.hadith(numbered: id)).row
            let classes = HadithSearchFilters.classes(slug: "tirmidhi", grades: data.pack.grades(row: row), grader: .all)
            XCTAssertEqual(weak.contains(id), classes.contains(.daif), "tirmidhi \(id)")
        }
        let (bukhari, sahih) = try open("bukhari")
        XCTAssertTrue(filters.kept([1, 2, 3], of: bukhari, data: sahih).isEmpty, "nothing of al-Bukhari is among the weak")
        filters.grades = [.sahih]
        XCTAssertEqual(filters.kept([1, 2, 3], of: bukhari, data: sahih), [1, 2, 3])
        XCTAssertTrue(filters.kept([9_999_999], of: bukhari, data: sahih).isEmpty, "a bookmark the book does not hold")
    }

    /// Reset All Settings names the room the downloads take: the audio, not the timings of a streamed surah.
    func testTheDownloadsSizeIsTheAudioAlone() async throws {
        let support = try XCTUnwrap(FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first)
        let folder = support.appendingPathComponent("ReciterDownloads/unit-test", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let before = await StorageUse.downloadedRecitations()
        try Data(count: 400_000).write(to: folder.appendingPathComponent("001.timings.json"))
        let timings = await StorageUse.downloadedRecitations()
        XCTAssertEqual(timings, before)
        try Data(count: 400_000).write(to: folder.appendingPathComponent("001.mp3"))
        let audio = await StorageUse.downloadedRecitations()
        XCTAssertGreaterThanOrEqual(audio, before + 400_000)
    }

    /// Only a place, a speaker or a tag is still something written.
    func testAnEntryWithOnlyAPlaceIsNotEmpty() {
        var entry = JournalEntry()
        XCTAssertTrue(entry.isEmpty)
        entry.place = "Masjid"
        XCTAssertFalse(entry.isEmpty)
        entry = JournalEntry()
        entry.tags = ["patience"]
        XCTAssertFalse(entry.isEmpty)
    }

    /// A streak longer than two months is counted whole.
    func testTheKhatmStreakGoesPastTwoMonths() {
        let history = Dictionary(uniqueKeysWithValues: (1...200).map { (QuranPlan.dayKey(daysAgo: $0), 3) })
        XCTAssertEqual(QuranPlannerMath.streak(history: QuranPlannerMath.trimmed(history), doneToday: 1), 201)
        let long = Dictionary(uniqueKeysWithValues: (1...600).map { (QuranPlan.dayKey(daysAgo: $0), 3) })
        XCTAssertEqual(QuranPlannerMath.trimmed(long).count, QuranPlannerMath.keptDays)
    }
}
