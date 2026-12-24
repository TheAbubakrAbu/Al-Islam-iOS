import XCTest
@testable import iPhone

/// The app's one English spelling of Arabic (ṣaḥīḥ, ḥāfiẓ, Ramaḍān) and what must go on working around it:
/// a search typed any other way, the settings saved under the old spelling, and the fourteen translations.
/// The rules are in Docs/Product/Transliteration Design.md.
final class TransliterationMarksTests: XCTestCase {

    // MARK: Search

    /// Each way a reader types a word reaches the letters the app writes it with, marks dropped.
    func testTypedSpellingsReachTheMarkedWord() {
        let cases: [(typed: String, written: String)] = [
            ("saheeh", "Ṣaḥīḥ"), ("sahih", "Ṣaḥīḥ"), ("ṣaḥīḥ", "Ṣaḥīḥ"), ("bukhaaree", "al-Bukhārī"),
            ("dhuhr", "Dhuhr"), ("zuhr", "Dhuhr"), ("dhuhr", "Ṣalāt aẓ-Ẓuhr"), ("shuruq", "Shurooq"), ("aqeedah", "ʿAqīdah"), ("ramadhan", "Ramaḍān"), ("ramadan", "Ramaḍān"),
            ("tawheed", "Tawḥīd"), ("du'a", "duʿāʾ"), ("duaa", "duʿāʾ"), ("eid", "ʿĪd"), ("isha", "Isha"), ("ishaa", "Isha"),
            ("wudoo", "wuḍūʾ"), ("wudhu", "wuḍūʾ"), ("tajweed", "Tajwīd"), ("salaah", "Ṣalāh"), ("zakaah", "Zakāh"),
            ("jumu'ah", "Jumuah"), ("jummah", "Jumuah"), ("jumuah", "Sūrah al-Jumuʿah"), ("haafidh", "ḥāfiẓ"), ("qur'an", "Quran"), ("koran", "Quran"), ("aishah", "ʿĀʾishah"), ("ibraheem", "Ibrāhīm"),
            ("yaseen", "Yā-Sīn"), ("moosa", "Mūsā"), ("shaafi'ee", "Shāfiʿī"), ("riyaadh", "Riyāḍ"),
        ]
        for (typed, written) in cases {
            let page = written.foldedForLatinSearch.replacingOccurrences(of: "-", with: "")
            let ways = LatinSpelling.alternatives(of: typed).map { $0.replacingOccurrences(of: "-", with: "") }
            XCTAssertTrue(page.containsAny(of: ways), "\(typed) tried \(ways), and \(written) reads \(page)")
        }
    }

    /// A word half typed is already respelled: the list narrows as the reader types.
    func testHalfTypedWordsAreRespelled() {
        for (typed, written) in [("sahee", "Ṣaḥīḥ"), ("aqee", "ʿAqīdah"), ("dhuh", "Dhuhr"), ("zuh", "Dhuhr"), ("tawhee", "Tawḥīd")] {
            XCTAssertTrue(written.foldedForLatinSearch.containsAny(of: LatinSpelling.alternatives(of: typed)), typed)
        }
    }

    /// An English word is never read as an Arabic one.
    func testEnglishWordsAreLeftAlone() {
        for word in ["book", "moon", "food", "good", "see", "keep", "feel", "zoo", "sleep", "need", "deed", "week", "door",
                     "between", "school", "root", "look", "soon", "tree", "fear", "hadith", "allah", "islam", "makkah"] {
            XCTAssertEqual(LatinSpelling.alternatives(of: word), [word])
        }
    }

    /// A hadith cited in an article opens however its collection is spelled: marked as the app writes it,
    /// plain as a published text does, or with doubled vowels as the articles used to.
    func testCitationsAreReadInEverySpelling() {
        let cases: [(text: String, slug: String, number: String)] = [
            ("(Ṣaḥīḥ al-Bukhārī 831)", "bukhari", "831"), ("(Sahih al-Bukhari 831)", "bukhari", "831"),
            ("SaHeeH al-Bukhaari 831", "bukhari", "831"), ("al-Bukhārī 7320", "bukhari", "7320"),
            ("Ṣaḥīḥ Muslim 8a", "muslim", "8a"), ("Ṣaḥīḥ Muslim Introduction 9", "muslim", "intro-9"),
            ("Jāmiʿ at-Tirmidhī 2516", "tirmidhi", "2516"), ("Jami` at-Tirmidhi 2516", "tirmidhi", "2516"),
            ("Sunan Abī Dāwūd 499", "abudawud", "499"), ("Sunan an-Nasāʾī 12", "nasai", "12"),
            ("Sunan Ibn Mājah 3871", "ibnmajah", "3871"), ("Muwaṭṭaʾ Mālik 7", "malik", "7"),
            ("Riyāḍ aṣ-Ṣāliḥīn 40", "riyad_assalihin", "40"), ("Bulūgh al-Marām 9", "bulugh_almaram", "9"),
            ("Sunan ad-Dārimī 8", "darimi", "8"), ("al-Adab al-Mufrad 3", "aladab_almufrad", "3"),
        ]
        for (text, slug, number) in cases {
            XCTAssertEqual(ScriptureCitations.hits(in: text).first?.link, .hadith(slug: slug, reference: number), text)
        }
        XCTAssertTrue(ScriptureCitations.hits(in: "Aḥmad 5").isEmpty, "also just a name")
    }

    /// The index of narrators and the kinds of hadith read a name typed any way.
    @MainActor
    func testNarratorsAndKindsAreFoundTypedAnyWay() {
        let model = HadithNarratorsIndexModel()
        for (typed, name) in [("aishah", "ʿĀʾishah Umm al-Muʾminīn"), ("aisha", "ʿĀʾishah Umm al-Muʾminīn"),
                              ("ʿĀʾishah", "ʿĀʾishah Umm al-Muʾminīn"), ("Aa'ishah", "ʿĀʾishah Umm al-Muʾminīn")] {
            model.query = typed
            XCTAssertTrue(model.buckets.flatMap(\.rows).contains { $0.english == name }, typed)
        }
        for typed in ["mutawātir", "mutawatir", "mutawaatir"] {
            XCTAssertEqual(HadithClass.parse(typed), HadithClass(.mutawaatir), typed)
        }
    }

    func testTheTypedSpellingComesFirstAndDigitsStay() {
        XCTAssertEqual(LatinSpelling.alternatives(of: "Saheeh 12").first, "saheeh 12")
        XCTAssertEqual(LatinSpelling.alternatives(of: "Saheeh 12").last, "sahih 12")
        XCTAssertEqual(LatinSpelling.alternatives(of: "2:255"), ["2:255"])
        XCTAssertEqual(LatinSpelling.alternatives(of: ""), [""])
    }

    /// "Du'a" is one word of this app, "Allah's" and "don't" are not.
    func testApostrophesJoinOnlyArabicWords() {
        XCTAssertEqual(LatinSpelling.joiningApostrophes(in: "du'a for rain"), "dua for rain")
        XCTAssertEqual(LatinSpelling.joiningApostrophes(in: "Allah's mercy"), "Allah's mercy")
        XCTAssertEqual(LatinSpelling.joiningApostrophes(in: "don't"), "don't")
    }

    /// A recited line is found however its words are run together.
    func testRecitedLinesAreFoundTypedAnyWay() {
        let line = "Bismi llāhi r-raḥmāni r-raḥīm"
        let folded = line.foldedForLatinSearch
        for typed in ["bismillah", "bismillahir rahmanir raheem", "Bismillaahir Rahmaanir", "rahmanir rahim"] {
            XCTAssertNotNil(LatinSpelling.recitedRange(of: typed, inFolded: folded, of: line), typed)
        }
        XCTAssertNil(LatinSpelling.recitedRange(of: "alhamdulillah", inFolded: folded, of: line))
        XCTAssertEqual(LatinSpelling.recited("Wa-l-ʿaṣri"), "Wal 'asri")
        XCTAssertEqual(LatinSpelling.recited("Praise be to Allah"), "Praise be to Allah")
    }

    // MARK: Letters

    /// Every letter of the alphabet pages has its spellings, and this app's is the letter the Reading Test
    /// and the word cards write.
    func testEveryLetterHasItsSpellings() throws {
        for (letter, sign) in ReadingScheme.consonants {
            let spellings = try XCTUnwrap(LetterSpellings.of(letter), letter)
            XCTAssertEqual(spellings.app.first, sign, letter)
        }
        for letter in LetterSpellings.letters {
            let spellings = try XCTUnwrap(LetterSpellings.of(letter))
            for list in [spellings.app, spellings.everyday, spellings.books, spellings.texting] {
                XCTAssertFalse(list.isEmpty, letter)
                XCTAssertEqual(Set(list).count, list.count, "\(letter) lists a spelling twice")
            }
        }
        XCTAssertNil(LetterSpellings.of("پ"))
    }

    func testFirstLettersAreCapitalizedPastTheSigns() {
        XCTAssertEqual("ʿayn".capitalizingFirstLetter, "ʿAyn")
        XCTAssertEqual("ṣād".capitalizingFirstLetter, "Ṣād")
        XCTAssertEqual("".capitalizingFirstLetter, "")
    }

    // MARK: The catalog

    private func table(_ language: String) throws -> Bundle {
        try XCTUnwrap(Bundle.main.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:)), language)
    }

    /// The key stays plain, so what is saved and compared is what it was; only English shows the marks. The prayers'
    /// names have none: a reader who does not know ẓ would say Zuhr.
    func testKeysStayPlainAndEnglishIsMarked() throws {
        let english = try table("en")
        for (key, shown) in [("Dhuhr", "Dhuhr"), ("Asr", "Asr"), ("Isha", "Isha"), ("Jumuah", "Jumuah"), ("Shurooq", "Shurooq"), ("Duhaa", "Duha"),
                             ("Dhuhr/Asr", "Dhuhr/Asr"), ("Adhan", "Adhān"),
                             ("Fajr", "Fajr"), ("Maghrib", "Maghrib"), ("Ramadan", "Ramaḍān")] {
            XCTAssertEqual(english.localizedString(forKey: key, value: key, table: nil), shown)
        }
        // A key that lost its translations would come back as itself.
        for language in ["ar", "ur", "tr", "ru", "bn", "hi", "ta", "ml"] {
            let text = try table(language).localizedString(forKey: "Adhan", value: nil, table: nil)
            XCTAssertNotEqual(text, "Adhan", language)
            XCTAssertFalse(text.isEmpty, language)
        }
    }

    /// An article's Diagrams version draws its own title: as marked as the full page's, never the plain key ("TaraaweeH").
    func testDiagramTitlesAreMarked() throws {
        XCTAssertGreaterThan(ArticleVisuals.titles.count, 100)
        for (article, title) in ArticleVisuals.titles {
            let shown = title.englishDisplay
            XCTAssertNil(shown.range(of: "[a-z][A-Z]|‘", options: .regularExpression), "\(article): \(shown)")
        }
        for (article, title) in ["TaraweehView": "How to Pray Tarāwīḥ", "ProphetAyyubView": "Ayyūb",
                                 "ProphetYaqubView": "Yaʿqūb / Isrāʾīl", "AdhanOtherView": "Adhān"] {
            XCTAssertEqual(ArticleVisuals.titles[article]?.englishDisplay, title)
        }
    }

    /// A setting, a pin or an Ask AI citation saved before the marks still opens its page.
    func testSettingsSavedUnderTheOldSpellingOpen() {
        for entry in SettingsSearchEntry.all {
            let plain = entry.id.foldingLatinDiacritics
            XCTAssertNotNil(SettingsSearchEntry.entry(withID: plain), entry.id)
        }
    }

    // MARK: Names drawn from data

    /// The five prayers are plain until the reader asks for the marks, and a name they typed is always theirs.
    @MainActor
    func testPrayerNamesTakeTheMarksOnlyWhenAsked() throws {
        try XCTSkipUnless(Settings.prayerNamesTakeMarks, "this interface names the prayers in its own words")
        let settings = Settings.shared
        let before = (settings.prayerNameMarks, settings.customPrayerNames)
        defer { (settings.prayerNameMarks, settings.customPrayerNames) = before }

        settings.customPrayerNames = [:]
        settings.prayerNameMarks = false
        XCTAssertEqual(Settings.renameablePrayerNames.map(settings.shownPrayerName(for:)), ["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"])
        XCTAssertNil(settings.customDisplayName(forPrayerKey: "Dhuhr"))

        settings.prayerNameMarks = true
        XCTAssertEqual(Settings.renameablePrayerNames.map(settings.shownPrayerName(for:)), ["Fajr", "Ẓuhr", "ʿAṣr", "Maghrib", "ʿIshāʾ"])
        XCTAssertEqual(settings.shownPrayerName(for: "Dhuhr/Asr"), "Ẓuhr/ʿAṣr")
        XCTAssertEqual("Jumuah".prayerDisplay, "Jumuʿah")
        XCTAssertEqual(settings.customDisplayName(forPrayerKey: "Isha"), "ʿIshāʾ", "what a Prayer carries to the widgets and the watch")
        XCTAssertNil(settings.customDisplayName(forPrayerKey: "Isha", marks: false), "Ask AI is told the everyday name")

        settings.customPrayerNames = ["Dhuhr": "Zuhr", "Asr": "  "]
        XCTAssertEqual(settings.shownPrayerName(for: "Dhuhr"), "Zuhr")
        XCTAssertEqual(settings.shownPrayerName(for: "Asr"), "ʿAṣr", "a blank name is no name")
        XCTAssertEqual(settings.shownPrayerName(for: "Dhuhr/Asr"), "Zuhr/ʿAṣr")
    }

    /// The names an article's SOURCES rows show are written with their marks: those rows are drawn as they are
    /// written, so a plain catalog key ("Al-Albani") would stay plain on the page.
    func testSourceRowsAreWrittenWithTheirMarks() {
        for (article, sources) in ArticleSources.table {
            for text in sources.flatMap({ [$0.title, $0.subtitle] }) {
                XCTAssertEqual(text.englishDisplay, text, article)
            }
        }
    }

    /// Where each reading is recited today is looked up, whole, in every language's table: a mark written into
    /// the sentence in Swift would cost it its translation.
    func testWhereAReadingIsRecitedIsTranslated() throws {
        let arabic = try table("ar")
        let masters = QiraatProfiles.masters(in: QiraatProfiles.sevenIDs + QiraatProfiles.threeIDs)
        XCTAssertEqual(masters.count, 10)
        let texts = masters.map { QiraatProfiles.recitedToday(master: $0.id) }
            + masters.flatMap { QiraatProfiles.narrators(ofMaster: $0.id) }.map { QiraatProfiles.recitedToday(narrator: $0.id) }
        XCTAssertEqual(texts.count, 30)
        for text in texts {
            XCTAssertNotEqual(arabic.localizedString(forKey: text, value: text, table: nil), text)
        }
        XCTAssertEqual(QiraatProfiles.recitedTodayShort(master: Settings.Riwayah.asimTeacher), "Most of the Muslim world, through Ḥafṣ")
        XCTAssertEqual(RiwayahColorCodeModel.shortName(Settings.Riwayah.duri), "ad-Dūrī (Abū ʿAmr)")
    }

    // MARK: The Quran

    /// The surah names carry their marks in both scripts, and no name kept a doubled vowel.
    @MainActor
    func testSurahNames() async throws {
        await QuranData.shared.waitUntilLoaded()
        XCTAssertEqual(QuranData.shared.quran.count, 114)
        for surah in QuranData.shared.quran {
            let name = surah.nameTransliteration
            for old in ["aa", "ee", "oo", "'", "`", "‘"] { XCTAssertFalse(name.contains(old), name) }
            // The four named by their opening letters have no vowels to write.
            if ![20, 36, 38, 50].contains(surah.id) {
                XCTAssertNotNil(surah.nameArabic.rangeOfCharacter(from: CharacterSet(charactersIn: "\u{064B}"..."\u{0651}")), surah.nameArabic)
            }
            XCTAssertNil(surah.nameArabic.rangeOfCharacter(from: CharacterSet(charactersIn: "\u{0652}")), surah.nameArabic)
        }
        for (id, name) in [(2, "Al-Baqarah"), (3, "Āli ʿImrān"), (36, "Yā-Sīn"), (38, "Ṣād"), (55, "Ar-Raḥmān"), (103, "Al-ʿAṣr"), (112, "Al-Ikhlāṣ")] {
            XCTAssertEqual(QuranData.shared.surah(id)?.nameTransliteration, name)
        }
    }

    /// The reader's line and the word card are the same words: one Latin word for each Arabic one.
    @MainActor
    func testTheAyahLineHasAWordForEachArabicWord() async throws {
        await QuranData.shared.waitUntilLoaded()
        var wrong: [String] = []
        var checked = 0
        for surah in QuranData.shared.quran {
            for ayah in surah.ayahs where !ayah.textHafs.isEmpty {
                checked += 1
                let latin = ayah.textTransliteration.split(separator: " ").count
                let arabic = ayah.spokenWordCount      // the ۞ in the text is no word
                if latin != arabic { wrong.append("\(surah.id):\(ayah.id) \(latin) for \(arabic)") }
            }
        }
        XCTAssertEqual(checked, 6236)
        XCTAssertEqual(wrong.prefix(10).map { $0 }, [], "\(wrong.count) lines")
        XCTAssertEqual(QuranData.shared.surah(1)?.ayahs.first?.textTransliteration, "Bismi llāhi r-raḥmāni r-raḥīm")
    }
}
