import XCTest
@testable import iPhone

/// The Quran in other languages: the catalog, the ayah order everything is filed by, the file a fetched text
/// is kept in, the voices' addresses, and search in the reader's own language. Nothing here goes online;
/// `Scripts/qa/quran_translations_check.py` asks the sources themselves.
final class QuranTranslationTests: XCTestCase {

    // MARK: The catalog

    func testEveryTranslationHasALanguageAndItsOwnID() {
        XCTAssertEqual(Set(QuranTranslation.all.map(\.id)).count, QuranTranslation.all.count)
        XCTAssertEqual(Set(QuranLanguage.all.map(\.code)).count, QuranLanguage.all.count)
        let languages = Set(QuranLanguage.all.map(\.code))
        for translation in QuranTranslation.all {
            XCTAssertTrue(languages.contains(translation.language), translation.id)
            XCTAssertFalse(translation.translator.isEmpty, translation.id)
        }
        // A language with nothing to read is there for its voice.
        for language in QuranLanguage.all where QuranTranslation.inLanguage(language.code).isEmpty {
            XCTAssertTrue(TranslationVoice.all.contains { $0.language == language.code }, language.englishName)
        }
    }

    /// The English ones to fetch are found by their ID like any other and are nobody's "own language": an English
    /// reader starts with the app's two, and the languages page counts 63 without English.
    func testTheEnglishOnesStandApart() throws {
        let english = QuranTranslation.english
        XCTAssertEqual(Set((QuranTranslation.all + english).map(\.id)).count, QuranTranslation.all.count + english.count)
        for translation in english {
            XCTAssertEqual(QuranTranslation.find(translation.id), translation)
            XCTAssertTrue(translation.isEnglish)
            XCTAssertFalse(translation.isRightToLeft)
            XCTAssertNotNil(translation.about, translation.id)
            XCTAssertEqual(translation.languageInfo, .english)
        }
        XCTAssertFalse(QuranTranslation.all.contains(where: \.isEnglish))
        XCTAssertNil(QuranTranslation.first(in: "en"))
        XCTAssertEqual(QuranTranslation.englishSummary(chosen: english[0]), "Hilali & Khan")
        XCTAssertNotEqual(QuranTranslation.englishSummary(chosen: try XCTUnwrap(QuranTranslation.first(in: "ur"))), "Muhammad Junagarhi")
        // One of them chosen by hand is kept when the phone's language changes, and stops the one-time question.
        XCTAssertEqual(step("fr", last: "en", chosen: "en.pickthall"), .note)
        XCTAssertEqual(step("ur", last: nil, chosen: "en.pickthall"), .note)
    }

    /// "Show English" speaks for the fetched English too: off leaves no English on screen, on brings the app's back.
    @MainActor
    func testShowEnglishCoversTheFetchedOne() {
        let settings = Settings.shared, display = QuranDisplay.shared
        let before = (settings.quranTranslationID, settings.showTransliteration, settings.showEnglishSaheeh, settings.showEnglishMustafa, settings.showArabicText)
        defer {
            (settings.quranTranslationID, settings.showTransliteration, settings.showEnglishSaheeh, settings.showEnglishMustafa, settings.showArabicText) = before
        }
        (settings.showTransliteration, settings.showEnglishSaheeh, settings.showEnglishMustafa) = (false, false, false)
        settings.quranTranslationID = "ur.jalandhry"
        XCTAssertFalse(display.showsAnyEnglish)
        display.showsAnyEnglish = false
        XCTAssertEqual(settings.quranTranslationID, "ur.jalandhry", "another language is not English to switch off")
        settings.quranTranslationID = "en.pickthall"
        XCTAssertTrue(display.showsAnyEnglish)
        display.showsAnyEnglish = false
        XCTAssertEqual(settings.quranTranslationID, "")
        XCTAssertTrue(settings.showArabicText)
        display.showsAnyEnglish = true
        XCTAssertTrue(settings.showEnglishSaheeh)
    }

    /// The words on the settings row, the What's New line and the picker count these.
    func testTheCountsTheAppStates() {
        XCTAssertEqual(Set(QuranTranslation.all.map(\.language)).count, 63)
        XCTAssertEqual(TranslationVoice.all.count, 19)
    }

    func testALanguageIsRightToLeftExactlyWhenItsOwnNameIs() {
        for language in QuranLanguage.all where language.code != "ku" {
            XCTAssertEqual(language.ownName.readsRightToLeft, language.isRightToLeft, language.englishName)
        }
    }

    func testDirectionIsReadFromTheFirstLetter() {
        XCTAssertTrue("1. اللہ کے نام سے".readsRightToLeft)
        XCTAssertTrue("[1] بسم الله".readsRightToLeft)
        XCTAssertTrue("ދިވެހި".readsRightToLeft)
        XCTAssertFalse("1. Au nom d'Allah (الله)".readsRightToLeft)
        XCTAssertFalse("शुरू अल्लाह के नाम से".readsRightToLeft)
        XCTAssertFalse("123".readsRightToLeft)
        XCTAssertFalse("".readsRightToLeft)
    }

    // MARK: The reader's own language

    private func own(_ interface: String, _ phone: String?) -> String {
        QuranTranslation.ownLanguage(interface: interface, phone: phone,
                                     interfaceLanguages: ["en", "ar", "ur", "id", "fr", "tr", "Base"])
    }

    func testTheReadersLanguageIsTheInterfacesUnlessOnlyTheQuranHasIt() {
        XCTAssertEqual(own("en", "en-US"), "en")
        XCTAssertEqual(own("ur", "ur-PK"), "ur")
        XCTAssertEqual(own("ar", "ar-EG"), "ar")
        // The menus do not come in these; the Quran does.
        XCTAssertEqual(own("en", "fa-IR"), "fa")
        XCTAssertEqual(own("ar", "so-SO"), "so")
        XCTAssertEqual(own("en", "fil-PH"), "tl")
        // French menus chosen on an English phone, or the other way round: what is on screen.
        XCTAssertEqual(own("fr", "en-US"), "fr")
        XCTAssertEqual(own("en", "fr-FR"), "en")
        // A language with neither, a text in another script than the reader's, and no list at all.
        XCTAssertEqual(own("en", "fi-FI"), "en")
        XCTAssertEqual(own("en", "ku-TR"), "en")
        XCTAssertEqual(own("en", "pa-Arab-PK"), "en")
        XCTAssertEqual(own("en", "pa-IN"), "pa")
        XCTAssertEqual(own("ur", nil), "ur")
    }

    func testEveryLanguageOfTheInterfaceButEnglishAndArabicHasATextOfItsOwn() {
        for tag in Bundle.main.localizations where tag != "Base" {
            let code = QuranLanguage.code(ofTag: tag) ?? ""
            XCTAssertEqual(QuranTranslation.first(in: code) == nil, ["en", "ar"].contains(code), tag)
        }
    }

    private func step(_ language: String, last: String?, isNew: Bool = false, chosen: String = "") -> QuranTranslationStore.Step {
        QuranTranslationStore.step(language: language, last: last, isNewReader: isNew, chosen: chosen)
    }

    func testANewReaderStartsInTheirOwnLanguage() throws {
        let urdu = try XCTUnwrap(QuranTranslation.first(in: "ur"))
        XCTAssertEqual(urdu.id, "urdu_junagarhi")
        XCTAssertEqual(step("ur", last: nil, isNew: true), .follow(urdu))
        XCTAssertEqual(step("en", last: nil, isNew: true), .follow(nil))
        XCTAssertEqual(step("ar", last: nil, isNew: true), .follow(nil))
        // Chosen already, as by a backup put back before this ran.
        XCTAssertEqual(step("ur", last: nil, isNew: true, chosen: "ur.jalandhry"), .note)
    }

    func testAReaderWhoHadTheAppIsAskedOnceAndNothingChangesByItself() throws {
        let urdu = try XCTUnwrap(QuranTranslation.first(in: "ur"))
        XCTAssertEqual(step("ur", last: nil), .ask(urdu))
        XCTAssertEqual(step("ur", last: "ur"), .stay)
        XCTAssertEqual(step("ur", last: nil, chosen: "french_rashid"), .note)
        XCTAssertEqual(step("en", last: nil), .note)
        XCTAssertEqual(step("ar", last: nil), .note)
    }

    func testTheTranslationFollowsTheAppsLanguageUntilOneIsChosenByHand() throws {
        let french = try XCTUnwrap(QuranTranslation.first(in: "fr"))
        XCTAssertEqual(step("fr", last: "ur", chosen: "urdu_junagarhi"), .follow(french))
        XCTAssertEqual(step("fr", last: "en"), .follow(french))
        XCTAssertEqual(step("en", last: "ur", chosen: "urdu_junagarhi"), .follow(nil))
        XCTAssertEqual(step("ar", last: "en"), .follow(nil))
        // Another translator, another language, or none at all: theirs to keep.
        XCTAssertEqual(step("fr", last: "ur", chosen: "ur.jalandhry"), .note)
        XCTAssertEqual(step("fr", last: "en", chosen: "urdu_junagarhi"), .note)
        XCTAssertEqual(step("fr", last: "ur", chosen: ""), .note)
    }

    // MARK: The order of the ayahs

    func testTheAyahOrderIsTheMushafs() {
        XCTAssertEqual(ScriptureCitations.ayahCounts.reduce(0, +), QuranAyahIndex.total)
        var place = 0
        for (offset, count) in ScriptureCitations.ayahCounts.enumerated() {
            for ayah in 1...count {
                XCTAssertEqual(QuranAyahIndex.index(surah: offset + 1, ayah: ayah), place)
                let reference = QuranAyahIndex.reference(place)
                XCTAssertEqual(reference?.surah, offset + 1)
                XCTAssertEqual(reference?.ayah, ayah)
                place += 1
            }
            XCTAssertNil(QuranAyahIndex.index(surah: offset + 1, ayah: count + 1))
        }
        XCTAssertNil(QuranAyahIndex.index(surah: 0, ayah: 1))
        XCTAssertNil(QuranAyahIndex.index(surah: 115, ayah: 1))
        XCTAssertNil(QuranAyahIndex.index(surah: 1, ayah: 0))
        XCTAssertNil(QuranAyahIndex.reference(QuranAyahIndex.total))
        XCTAssertNil(QuranAyahIndex.reference(-1))
    }

    // MARK: The kept file

    private func rows() -> [(text: String, notes: String)] {
        (0..<QuranAyahIndex.total).map { (text: "آیت \($0) é 文", notes: $0.isMultiple(of: 100) ? "[1] note \($0)" : "") }
    }

    func testAKeptFileGivesBackEveryAyah() throws {
        let file = try XCTUnwrap(QuranTranslationText.pack(version: "1.0.7", rows: rows()))
        let text = try XCTUnwrap(QuranTranslationText(id: "test", data: file))
        XCTAssertEqual(text.version, "1.0.7")
        for (index, row) in rows().enumerated() { XCTAssertEqual(text.text(at: index), row.text) }
        XCTAssertEqual(text.text(surah: 2, ayah: 1), "آیت 7 é 文")
        XCTAssertEqual(text.notes(surah: 1, ayah: 1), "[1] note 0")
        XCTAssertNil(text.notes(surah: 1, ayah: 2))
        XCTAssertEqual(text.text(at: QuranAyahIndex.total), "")
        XCTAssertEqual(text.text(at: -1), "")
    }

    func testABrokenFileIsRefused() throws {
        let file = try XCTUnwrap(QuranTranslationText.pack(version: "1", rows: rows()))
        XCTAssertNil(QuranTranslationText(id: "test", data: file.dropLast()))
        XCTAssertNil(QuranTranslationText(id: "test", data: file.prefix(100)))
        XCTAssertNil(QuranTranslationText(id: "test", data: Data()))
        XCTAssertNil(QuranTranslationText(id: "test", data: Data("PK".utf8) + file))
    }

    /// One missing or blank ayah would give every later one its neighbour's meaning, or none.
    func testAnIncompleteTextIsNeverKept() {
        XCTAssertNil(QuranTranslationText.pack(version: "1", rows: Array(rows().dropLast())))
        var blank = rows()
        blank[40].text = ""
        XCTAssertNil(QuranTranslationText.pack(version: "1", rows: blank))
    }

    func testFootnoteMarksAreLeftOutOfSearchAlone() {
        XCTAssertEqual(QuranTranslationText.withoutNoteMarks("le Miséricordieux[1], le[12] Très"), "le Miséricordieux, le Très")
        XCTAssertEqual(QuranTranslationText.withoutNoteMarks("[le] Roi"), "[le] Roi")
    }

    // MARK: The voices

    func testEveryVoiceHasAnAddressForEveryAyahAndReadsATextTheAppHas() {
        XCTAssertEqual(Set(TranslationVoice.all.map(\.id)).count, TranslationVoice.all.count)
        XCTAssertEqual(Set(TranslationVoice.all.map(\.language)).count, TranslationVoice.all.count, "one voice a language")
        for voice in TranslationVoice.all {
            XCTAssertNotNil(voice.url(surah: 1, ayah: 1), voice.id)
            XCTAssertNotNil(voice.url(surah: 114, ayah: 6), voice.id)
            if let textID = voice.textID {
                XCTAssertEqual(QuranTranslation.find(textID)?.language, voice.language, voice.id)
            }
        }
    }

    func testTheVoicesAddressesAreTheOnesChecked() {
        XCTAssertEqual(TranslationVoice.find("en.walk")?.url(surah: 114, ayah: 6)?.absoluteString,
                       "https://cdn.islamic.network/quran/audio/192/en.walk/6236.mp3")
        XCTAssertEqual(TranslationVoice.find("french_rashid")?.url(surah: 2, ayah: 255)?.absoluteString,
                       "https://d.quranenc.com/data/audio/french_rashid/002255.mp3")
        XCTAssertNil(TranslationVoice.find("en.walk")?.url(surah: 1, ayah: 8))
    }

    /// The player goes around a voice whose server is silent, and only around a voice.
    func testAVoicesFileIsToldFromARecitation() throws {
        for voice in TranslationVoice.all {
            XCTAssertTrue(TranslationVoice.reads(try XCTUnwrap(voice.url(surah: 2, ayah: 255))), voice.id)
        }
        for address in ["https://cdn.islamic.network/quran/audio/128/ar.alafasy/262.mp3",
                        "https://everyayah.com/data/Minshawy_Mujawwad_192kbps/002255.mp3",
                        "https://server8.mp3quran.net/afs/002.mp3"] {
            XCTAssertFalse(TranslationVoice.reads(try XCTUnwrap(URL(string: address))), address)
        }
    }

    // MARK: Search

    /// The search's own copy of the text: folded like a query, the note marks gone, and a space at both ends of
    /// an ayah, so a needle that begins with one asks for a word's start in its first word too.
    func testTheSearchTextIsMadeOnceAndReadBack() throws {
        var rows = rows()
        rows[0].text = "Cherchez l\u{2019}endurance[1] É"
        rows[1].text = "ক\u{09DC}"   // one letter, which a keyboard may type in two pieces
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".fold")
        defer { try? FileManager.default.removeItem(at: file) }
        func open(version: String) throws -> QuranTranslationText {
            try XCTUnwrap(QuranTranslationText(id: "french_rashid", data: XCTUnwrap(QuranTranslationText.pack(version: version, rows: rows)),
                                               searchFile: file))
        }
        let text = try open(version: "1")
        let search = text.foldedForSearch()
        XCTAssertEqual(search.text(at: 0), text.folded("cherchez l'endurance é"))
        XCTAssertTrue(search.contains(Array(" cherchez".utf8), at: 0))
        XCTAssertTrue(search.contains(Array(" endurance ".utf8), at: 0))
        XCTAssertFalse(search.contains(Array(" ndurance".utf8), at: 0))
        XCTAssertFalse(search.contains(Array("cherchez".utf8), at: 1), "an ayah's neighbour is not searched")
        XCTAssertTrue(search.contains(Array(text.folded("\u{09A1}\u{09BC}").utf8), at: 1))
        XCTAssertFalse(search.contains([], at: 0))
        XCTAssertFalse(search.contains(Array("a".utf8), at: QuranAyahIndex.total))
        XCTAssertEqual(search.text(at: QuranAyahIndex.total - 1), text.folded("آیت \(QuranAyahIndex.total - 1) é 文"))

        // Read back as it is; made again for another version of the text, and when the file is damaged.
        let kept = try Data(contentsOf: file)
        _ = try open(version: "1").foldedForSearch()
        XCTAssertEqual(try Data(contentsOf: file), kept)
        rows[0].text = "Autre"
        XCTAssertEqual(try open(version: "2").foldedForSearch().text(at: 0), "autre")
        XCTAssertNotEqual(try Data(contentsOf: file), kept)
        try kept.prefix(kept.count / 2).write(to: file)
        XCTAssertEqual(try open(version: "2").foldedForSearch().text(at: 0), "autre")
    }

    /// Two ayahs of a made-up French, so a word of it can be told from the English and the Arabic.
    @MainActor
    private func snapshot() async throws -> QuranData.VerseSearchSnapshot {
        let data = QuranData.shared
        await data.waitUntilLoaded()
        data.ensureVerseSearchIndex()
        for _ in 0..<600 where data.verseSearchSnapshot() == nil { try await Task.sleep(nanoseconds: 100_000_000) }
        var snapshot = try XCTUnwrap(data.verseSearchSnapshot())
        var rows = (0..<QuranAyahIndex.total).map { _ in (text: "xyzzy", notes: "") }
        rows[try XCTUnwrap(QuranAyahIndex.index(surah: 2, ayah: 153))].text = "Cherchez secours dans l'endurance[1] et la Salât, ô croyants qui avez la foi."
        rows[try XCTUnwrap(QuranAyahIndex.index(surah: 103, ayah: 3))].text = "S'enjoignent l'endurance."
        rows[try XCTUnwrap(QuranAyahIndex.index(surah: 3, ayah: 200))].text = "Soyez endurants."
        let file = try XCTUnwrap(QuranTranslationText.pack(version: "1", rows: rows))
        snapshot.translation = QuranTranslationText(id: "french_rashid", data: file)
        return snapshot
    }

    @MainActor
    func testAWordOfTheChosenLanguageFindsItsAyahs() async throws {
        let snapshot = try await snapshot()
        let ranked = QuranRankedSearch.search("secours", snapshot: snapshot, limit: 10)
        XCTAssertEqual(ranked.hits.map(\.id), ["2:153"])
        XCTAssertTrue(ranked.corrections.isEmpty, "a word of the reader's language is not a typo of an English one")
        // Accents typed or not, and a footnote's mark in the middle of the words.
        XCTAssertEqual(QuranRankedSearch.search("salat o croyants", snapshot: snapshot, limit: 10).hits.map(\.id), ["2:153"])
        XCTAssertEqual(QuranRankedSearch.search("endurance et la salat", snapshot: snapshot, limit: 10).hits.map(\.id), ["2:153"])
        XCTAssertEqual(QuranRankedSearch.search("l'endurance", snapshot: snapshot, limit: 10).hits.map(\.id), ["103:3", "2:153"])
        XCTAssertEqual(snapshot.search(term: "dans l\u{2019}endurance et", limit: 10).map(\.id), ["2:153"])
        XCTAssertEqual(snapshot.search(term: "endurants", limit: 10).map(\.id), ["3:200"])
        // Words apart.
        XCTAssertEqual(QuranRankedSearch.search("croyants secours", snapshot: snapshot, limit: 10).hits.map(\.id), ["2:153"])
    }

    /// "patien" begins a word of both: it stays an English search until it is a whole word of the other language,
    /// rather than changing hands on the way to "patience".
    @MainActor
    func testHalfAnEnglishWordIsNotTakenOver() async throws {
        var snapshot = try await snapshot()
        var rows = (0..<QuranAyahIndex.total).map { _ in (text: "xyzzy", notes: "") }
        rows[0].text = "patientez"
        rows[1].text = "patien"
        snapshot.translation = QuranTranslationText(id: "french_rashid", data: try XCTUnwrap(QuranTranslationText.pack(version: "1", rows: rows)))
        var without = snapshot
        without.translation = nil
        XCTAssertEqual(QuranRankedSearch.search("patie", snapshot: snapshot, limit: 40).hits.map(\.id),
                       QuranRankedSearch.search("patie", snapshot: without, limit: 40).hits.map(\.id))
        XCTAssertEqual(QuranRankedSearch.search("patien", snapshot: snapshot, limit: 1).hits.map(\.id), ["1:2"])
        XCTAssertEqual(QuranRankedSearch.search("patientez", snapshot: snapshot, limit: 40).hits.map(\.id), ["1:1"])
    }

    /// Another English translation is searched in its own words, and in the app's own where no ayah of the app's
    /// two has them all.
    @MainActor
    func testAFetchedEnglishIsFoundByWhatIsReadInIt() async throws {
        var snapshot = try await snapshot()
        snapshot.translation = nil
        // Three words the app's English has, and never in one ayah.
        let typed = "elephant camel spider"
        XCTAssertTrue(QuranRankedSearch.search(typed, snapshot: snapshot, limit: 10).relaxed)
        var rows = (0..<QuranAyahIndex.total).map { _ in (text: "xyzzy", notes: "") }
        rows[try XCTUnwrap(QuranAyahIndex.index(surah: 59, ayah: 22))].text = "An elephant, a camel and a spider. He knoweth."
        func fetched(_ id: String) throws -> QuranTranslationText {
            try XCTUnwrap(QuranTranslationText(id: id, data: XCTUnwrap(QuranTranslationText.pack(version: "", rows: rows))))
        }
        snapshot.translation = try fetched("en.pickthall")
        XCTAssertEqual(QuranRankedSearch.search(typed, snapshot: snapshot, limit: 10).hits.map(\.id), ["59:22"])
        XCTAssertEqual(QuranRankedSearch.search("knoweth", snapshot: snapshot, limit: 10).hits.map(\.id), ["59:22"])
        // Another language keeps to words of its own.
        snapshot.translation = try fetched("french_rashid")
        XCTAssertTrue(QuranRankedSearch.search(typed, snapshot: snapshot, limit: 10).relaxed)
    }

    @MainActor
    func testEnglishAndArabicSearchesAreWhatTheyWere() async throws {
        var snapshot = try await snapshot()
        let queries = ["patience", "mercy", "patiance", "alhamdulillah", "صبر", "الصلاة", "straight path"]
        let with = queries.map { QuranRankedSearch.search($0, snapshot: snapshot, limit: 40).hits.map(\.id) }
        let plain = queries.map { snapshot.search(term: $0, limit: 40).map(\.id) }
        snapshot.translation = nil
        XCTAssertEqual(with, queries.map { QuranRankedSearch.search($0, snapshot: snapshot, limit: 40).hits.map(\.id) })
        XCTAssertEqual(plain, queries.map { snapshot.search(term: $0, limit: 40).map(\.id) })
    }
}
