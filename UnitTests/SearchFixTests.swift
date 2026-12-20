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
}
