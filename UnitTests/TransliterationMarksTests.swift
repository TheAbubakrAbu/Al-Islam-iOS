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

/// Settings › Tashkeel and Marks: the English without its transliteration marks (`LatinMarks`, `en-UM.lproj`),
/// and the Arabic without its vowel marks.
final class LatinMarksTests: XCTestCase {

    // MARK: What a text becomes

    func testMarksComeOff() {
        let cases: [(marked: String, plain: String)] = [
            ("Ṣaḥīḥ al-Bukhārī", "Sahih al-Bukhari"), ("ʿUmar", "Umar"), ("Ẓuhr, ʿAṣr and ʿIshāʾ", "Zuhr, Asr and Isha"),
            ("Saʿīd said ʿAṣr", "Said said Asr"), ("the third juzʾ", "the third juz"), ("Ṣād", "Sad"),
            ("SŪRAH YĀ SĪN", "SURAH YA SIN"), ("Read it (7:58).", "Read it (7:58)."), ("", ""),
        ]
        for (marked, plain) in cases { XCTAssertEqual(LatinMarks.plain(marked), plain) }
    }

    /// Where the mark is what is being said, it stays: a letter on its own, the names of the five dotted letters,
    /// and two words that would come out the same.
    func testMarksThatAreThePointStay() {
        let cases: [(marked: String, plain: String)] = [
            ("ṣ is heavy", "ṣ is heavy"), ("The ḥāʾ of Raḥmān", "The ḥa of Rahman"), ("Ṣād and sīn", "Ṣad and sin"),
            ("māliki, or maliki", "māliki, or maliki"),
        ]
        for (marked, plain) in cases { XCTAssertEqual(LatinMarks.plain(marked), plain) }
    }

    /// A line of transliteration is read, not explained: the article is part of its word, "lā" and "la" can stand in one
    /// ayah, and the surah's opening ṣād is only itself.
    func testALineOfTransliterationKeepsNoMark() {
        let cases: [(marked: String, plain: String)] = [
            ("3. Alladhīna yuʾminūna bi-l-ghaybi wa-yuqīmūna ṣ-ṣalāta", "3. Alladhina yuminuna bi-l-ghaybi wa-yuqimuna s-salata"),
            ("Ihdinā ṣ-ṣirāṭa", "Ihdina s-sirata"), ("the root ḍ-r-b", "the root ḍ-r-b"), ("Ṣād wa-l-qurʾāni dhī dh-dhikr", "Sad wa-l-qurani dhi dh-dhikr"),
            ("Lā yastawūna la-hum fīhā", "La yastawuna la-hum fiha"), ("Light ḥāʾ after a heavy ṣād", "Light ḥa after a heavy ṣad"),
        ]
        for (marked, plain) in cases { XCTAssertEqual(LatinMarks.plain(marked), plain) }
    }

    /// The whole Quran's: every ayah, but for the two where a word stands beside its own plural or opens on "Ā-l".
    func testEveryAyahReadsPlain() throws {
        let marks = CharacterSet(charactersIn: "āīūĀĪŪḥṣḍṭẓḤṢḌṬẒʿʾ")
        var left: [String] = []
        for surah in QuranData.shared.quran {
            for ayah in surah.ayahs where LatinMarks.plain(ayah.textTransliteration).rangeOfCharacter(from: marks) != nil {
                left.append("\(surah.id):\(ayah.id)")
            }
        }
        XCTAssertEqual(QuranData.shared.quran.count, 114)
        XCTAssertLessThanOrEqual(left.count, 2, left.prefix(10).joined(separator: " "))
    }

    /// French, Turkish and the rest keep their accents: only the letters of the transliteration are touched.
    func testOtherLanguagesKeepTheirAccents() {
        for text in ["Öğle", "prière à l’heure", "İkindi", "mañana", "Русский", "ﷺ", "ٱلرَّحۡمَٰنِ"] {
            XCTAssertEqual(LatinMarks.plain(text), text)
        }
    }

    /// The styled kinds keep every attribute on the letters it was on, though ʿ and ʾ take their room with them.
    func testStyledTextKeepsItsStyle() {
        var styled = AttributedString("Read ʿUmar’s Ṣaḥīḥ now")
        styled[styled.range(of: "Ṣaḥīḥ")!].link = URL(string: "https://example.com")
        let plain = LatinMarks.plain(styled)
        XCTAssertEqual(String(plain.characters), "Read Umar’s Sahih now")
        XCTAssertEqual(plain.runs.filter { $0.link != nil }.map { String(plain[$0.range].characters) }, ["Sahih"])

        let text = NSMutableAttributedString(string: "Read ʿUmar’s Ṣaḥīḥ now")
        let word = (text.string as NSString).range(of: "Ṣaḥīḥ")
        text.addAttribute(.underlineStyle, value: 1, range: word)
        let bare = LatinMarks.plain(text)
        XCTAssertEqual(bare.string, "Read Umar’s Sahih now")
        var range = NSRange()
        let at = (bare.string as NSString).range(of: "Sahih")
        XCTAssertEqual(bare.attribute(.underlineStyle, at: at.location, longestEffectiveRange: &range,
                                      in: NSRange(location: 0, length: bare.length)) as? Int, 1)
        XCTAssertEqual(range, at)
        XCTAssertEqual(LatinMarks.plain([word], of: text.string), [at], "a highlight moves with its word")
    }

    // MARK: The interface's second table

    /// `Scripts/simple_english.py` writes the table and `LatinMarks` strips the rest: one rule, in two languages.
    /// Every text of the app's English, through both.
    func testTheBuiltTableAndTheAppAgree() throws {
        XCTAssertTrue(AppLanguage.shipsSimpleEnglish, "the Simple English build phase did not run")
        func table(_ code: String, _ file: String) throws -> [String: Any] {
            let path = try XCTUnwrap(Bundle.main.path(forResource: file, ofType: nil, inDirectory: "\(code).lproj"))
            return try XCTUnwrap(NSDictionary(contentsOfFile: path) as? [String: Any])
        }
        let marked = try table("en", "Localizable.strings"), simple = try table(AppLanguage.simpleEnglish, "Localizable.strings")
        XCTAssertGreaterThan(marked.count, 5_000)
        var wrong: [String] = []
        for (key, value) in marked {
            guard let text = value as? String else { continue }
            let written = simple[key] as? String ?? key
            if written != LatinMarks.plain(text) { wrong.append("\(key): \(written)") }
        }
        XCTAssertEqual(wrong.count, 0, wrong.prefix(5).joined(separator: "\n"))
        // The counted lines ("1 book", "5 books") have a table of their own, and its plain form holds every one of them.
        func texts(_ value: Any) -> [String] {
            if let text = value as? String { return [text] }
            return (value as? [String: Any])?.sorted { $0.key < $1.key }.flatMap { texts($0.value) } ?? []
        }
        let counted = try table("en", "Localizable.stringsdict"), bare = try table(AppLanguage.simpleEnglish, "Localizable.stringsdict")
        XCTAssertGreaterThan(counted.count, 100)
        XCTAssertEqual(Set(counted.keys), Set(bare.keys))
        for (key, value) in counted {
            XCTAssertEqual(texts(bare[key] ?? ""), texts(value).map { LatinMarks.plain($0) }, key)
        }
    }

    /// The table is never offered as a language, and the app calls itself English under it.
    func testTheTableIsNotALanguage() {
        XCTAssertFalse(AppLanguage.choices.contains { $0.code == AppLanguage.simpleEnglish })
        XCTAssertNotEqual(AppLanguage.code, AppLanguage.simpleEnglish)
    }

    /// App Store Connect refuses a folder that is not a language with, at most, a script and a real country (ITMS-90176:
    /// `en-simple`, and in other apps `es-formal` and `sr-SP`), and some that are: `en-GS`. Every bundle this build
    /// ships, and every folder in it.
    func testEveryLanguageFolderHasANameAppleTakes() throws {
        let app = Bundle.main.bundleURL
        let bundles = [app] + ["PlugIns", "Watch"].flatMap { folder in
            (FileManager.default.enumerator(at: app.appendingPathComponent(folder), includingPropertiesForKeys: nil)?
                .compactMap { $0 as? URL } ?? []).filter { ["appex", "app"].contains($0.pathExtension) }
        }
        let countries = Set(Locale.isoRegionCodes).subtracting(["XK"]), languages = Set(Locale.isoLanguageCodes)
        var checked = 0
        for bundle in bundles {
            for folder in try FileManager.default.contentsOfDirectory(atPath: bundle.path) where folder.hasSuffix(".lproj") {
                let name = String(folder.dropLast(6)), parts = name.split(separator: "-").map(String.init)
                checked += 1
                guard name != "Base" else { continue }
                XCTAssertFalse(["en-simple", "en-GS"].contains(name), "\(bundle.lastPathComponent) ships a name Apple refused")
                XCTAssertTrue(languages.contains(parts[0]), "\(bundle.lastPathComponent)/\(folder)")
                for part in parts.dropFirst() {
                    XCTAssertTrue(part.count == 4 || countries.contains(part), "\(bundle.lastPathComponent)/\(folder)")
                }
            }
        }
        XCTAssertGreaterThan(checked, 15)
        XCTAssertGreaterThan(bundles.count, 1, "the widget's bundle was not found")
    }

    /// No phone opens the table by accident: every language this iOS knows, and English in every country.
    func testNoPhoneFallsIntoTheTable() {
        let shipped = Bundle.main.localizations.filter { $0 != "Base" }
        XCTAssertTrue(shipped.contains(AppLanguage.simpleEnglish))
        let phones = Set(Locale.availableIdentifiers.map { $0.replacingOccurrences(of: "_", with: "-") })
            .union((Locale.isoRegionCodes + ["001", "150"]).map { "en-\($0)" })
        XCTAssertGreaterThan(phones.count, 1_000)
        let caught = phones.filter {
            Bundle.preferredLocalizations(from: shipped, forPreferences: [$0]).first == AppLanguage.simpleEnglish
        }
        XCTAssertEqual(caught.sorted(), [AppLanguage.simpleEnglish], "only a phone set to that place itself")
        XCTAssertEqual(Bundle.preferredLocalizations(from: shipped, forPreferences: [AppLanguage.simpleEnglish, "en-US"]).first,
                       AppLanguage.simpleEnglish, "and the app can ask for it")
    }

    /// A phone whose marks were off under the table's old name keeps them off under the new one.
    func testTheOldNameMovesOver() {
        XCTAssertEqual(AppLanguage.movingRetiredTable(["en-simple", "en-US", "fr-FR"]), [AppLanguage.simpleEnglish, "en-US", "fr-FR"])
        XCTAssertEqual(AppLanguage.movingRetiredTable(["en-simple", "en", "fr-FR"]), [AppLanguage.simpleEnglish, "en", "fr-FR"])
        XCTAssertEqual(AppLanguage.movingRetiredTable(["en-GS", "en-US"]), [AppLanguage.simpleEnglish, "en-US"], "its second name")
        for own in [nil, [], ["en-US"], ["fr", "en-US"], [AppLanguage.simpleEnglish, "en-US"]] as [[String]?] {
            XCTAssertNil(AppLanguage.movingRetiredTable(own))
        }
    }

    /// What the app asks the system for, by the language chosen, the phone's own and the switch.
    func testTheLanguagesAskedFor() {
        func asked(_ chosen: String?, _ phone: [String], _ code: String, _ hides: Bool) -> [String]? {
            AppLanguage.preferences(chosen: chosen, phone: phone, phoneCode: code, hidesMarks: hides)
        }
        XCTAssertNil(asked(nil, ["en-US"], "en", false), "nothing to say: the app follows the phone")
        XCTAssertEqual(asked(nil, ["en-US", "fr-FR"], "en", true), [AppLanguage.simpleEnglish, "en-US", "fr-FR"])
        XCTAssertNil(asked(nil, ["fr-FR", "en-US"], "fr", true), "French has no marked table of its own")
        XCTAssertEqual(asked("fr", ["en-US"], "en", true), ["fr", "en-US"])
        XCTAssertEqual(asked("en", ["fr-FR"], "fr", true), [AppLanguage.simpleEnglish, "en", "fr-FR"])
        XCTAssertEqual(asked("en", ["fr-FR"], "fr", false), ["en", "fr-FR"])
    }

    /// The Settings app lists the table too: a pick there moves the switch, and nothing else does.
    func testAPickInTheSettingsAppMovesTheSwitch() {
        func hides(_ own: [String]?, _ code: String, _ hidden: Bool, _ wrote: Bool) -> Bool? {
            AppLanguage.marksHidden(byPick: own, code: code, hidden: hidden, wroteSimple: wrote)
        }
        XCTAssertEqual(hides([AppLanguage.simpleEnglish, "en-US"], "en", false, false), true, "picked there")
        XCTAssertEqual(hides(nil, "en", true, true), false, "English picked there, after the switch was off")
        XCTAssertNil(hides([AppLanguage.simpleEnglish, "en-US"], "en", true, true), "as the switch left it")
        XCTAssertNil(hides(nil, "en", false, false))
        XCTAssertNil(hides(nil, "en", true, false), "a switch that came from iCloud: the table is still to be chosen")
        XCTAssertNil(hides(["fr", "en-US"], "fr", true, true), "another language says nothing about the marks")
    }

    // MARK: Arabic

    /// In a sentence the words lose their vowels, and a letter shown with its mark keeps it.
    func testArabicInASentence() {
        XCTAssertEqual(IslamTashkeel.bareProse("The word قِرَاءَة means reading, and بَ is a baa with a fatha."),
                       "The word قراءة means reading, and بَ is a baa with a fatha.")
        XCTAssertEqual(IslamTashkeel.bareProse("No Arabic here."), "No Arabic here.")
    }

    /// The one switch moves the three, and is on while any place still shows the marks.
    func testOneSwitchMovesEveryPlace() {
        let settings = Settings.shared
        let before = (settings.cleanArabicText, settings.hideHadithTashkeel, settings.hideIslamTashkeel)
        defer { (settings.cleanArabicText, settings.hideHadithTashkeel, settings.hideIslamTashkeel) = before }

        settings.showsTashkeel = true
        XCTAssertFalse(settings.cleanArabicText || settings.hideHadithTashkeel || settings.hideIslamTashkeel)
        XCTAssertEqual("رَبِّ".shownTashkeel, "رَبِّ")

        settings.showsTashkeel = false
        XCTAssertTrue(settings.cleanArabicText && settings.hideHadithTashkeel && settings.hideIslamTashkeel)
        XCTAssertEqual("رَبِّ".shownTashkeel, "رب")
        XCTAssertEqual(HadithTashkeel.name("مُسلِم"), "مسلم")

        settings.hideHadithTashkeel = false
        XCTAssertTrue(settings.showsTashkeel)
    }

    /// A reminder is no `Text`, so it takes the reader's tashkeel as it is written, and a queue already waiting to be
    /// sent is told apart from one written the other way.
    @MainActor func testRemindersFollowTheSwitch() throws {
        let settings = Settings.shared
        let before = (settings.cleanArabicText, settings.hideHadithTashkeel, settings.hideIslamTashkeel)
        defer { (settings.cleanArabicText, settings.hideHadithTashkeel, settings.hideIslamTashkeel) = before }
        let sunnah = try XCTUnwrap(SunnahReminderPreset.all.first { $0.transliteration == "Sūrat al-Mulk" })
        var config = ExtraReminderConfig()
        config.duaEnabled = true
        let dua = ExtraRemindersStore.BuildInputs.DuaCard(arabic: "رَبِّ زِدنِي عِلمًا", transliteration: "Rabbi zidnī ʿilman",
                                                          english: "My Lord, increase me in knowledge", source: "Quran 20:114", isDhikr: false)
        let inputs = ExtraRemindersStore.BuildInputs(
            custom: [], config: config, lastRead: nil, readToday: false, hadithLastRead: nil, hadithReadToday: false,
            streak: ActivityLog.Streak(), corpus: [dua], surahNames: [:], dayKey: "2026-12-24", now: Date())
        func written() throws -> (surah: String, dua: String, signature: String) {
            let body = try XCTUnwrap(ExtraRemindersStore.buildRequests(inputs).first?.content.body)
            return (SunnahReminderStore.content(for: sunnah).title, body, ExtraRemindersStore.signature(of: inputs))
        }

        settings.showsTashkeel = true
        let marked = try written()
        XCTAssertTrue(marked.surah.hasSuffix("سُورَةُ المُلك"), marked.surah)
        XCTAssertTrue(marked.dua.hasPrefix("رَبِّ زِدنِي عِلمًا\n"), marked.dua)

        settings.showsTashkeel = false
        let bare = try written()
        XCTAssertTrue(bare.surah.hasSuffix("سورة الملك"), bare.surah)
        XCTAssertTrue(bare.dua.hasPrefix("رب زدني علما\n"), bare.dua)
        XCTAssertNotEqual(bare.signature, marked.signature)
    }

    /// Whatever moves the tashkeel, the app hears of it once and writes the widgets and the reminders again.
    func testAChangeOfTashkeelIsToldOnce() {
        let settings = Settings.shared
        let before = (settings.cleanArabicText, settings.hideHadithTashkeel, settings.hideIslamTashkeel)
        defer { (settings.cleanArabicText, settings.hideHadithTashkeel, settings.hideIslamTashkeel) = before }
        settings.showsTashkeel = true
        let settled = expectation(description: "the queue is empty")
        DispatchQueue.main.async { settled.fulfill() }
        wait(for: [settled], timeout: 5)

        let told = expectation(forNotification: Settings.tashkeelDidChangeNotification, object: nil)
        told.assertForOverFulfill = true
        settings.showsTashkeel = false
        wait(for: [told], timeout: 5)
    }
}

/// The line under a hadith: sunnah.com's verdicts and graders in the app's spelling (`HadithGradeSpelling`).
final class HadithGradeSpellingTests: XCTestCase {

    func testAVerdictTakesItsMarks() {
        let cases: [(written: String, shown: String)] = [
            ("Hasan Sahih", "Ḥasan Ṣaḥīḥ"), ("Isnaad Da'if", "Isnād Ḍaʿīf"), ("Very Da'if", "Very Ḍaʿīf"), ("Mawdu", "Mawḍūʿ"),
            ("Mauquf Sahih Lighairihi", "Mawqūf Ṣaḥīḥ li-ghayrihi"), ("[Sahih li ghairihi]", "[Ṣaḥīḥ li-ghayrihi]"),
            ("Hasan (li ghairih)", "Ḥasan (li-ghayrihi)"), ("Sahih Maqtu'", "Ṣaḥīḥ Maqṭūʿ"), ("Muttafaqun 'alayh", "Muttafaqun ʿalayh"),
            ("Sahih [ alBukhari (2904) and Muslim (1757)]", "Ṣaḥīḥ [ al-Bukhārī (2904) and Muslim (1757)]"),
            ("Da'if because of the weakness of 'Ali bin Zaid bin Jud'an", "Ḍaʿīf because of the weakness of ʿAlī ibn Zayd ibn Judʿān"),
            ("Da'if because Al-Harith al-A’war is Da'if", "Ḍaʿīf because Al-Ḥārith al-Aʿwar is Ḍaʿīf"),
            ("Part 1 (Hamnah bint Jahsh's hadith): Hasan", "Part 1 (Ḥamnah bint Jaḥsh's hadith): Ḥasan"),
            ("Qawi, apart the words 'at night', which are a mistake", "Qawī, apart the words 'at night', which are a mistake"),
            ("Agreed upon", "Agreed upon"), ("Munkar", "Munkar"), ("", ""),
        ]
        for (written, shown) in cases { XCTAssertEqual(HadithGradeSpelling.marked(written), shown) }
    }

    /// Every verdict and every grader the packs hold: none keeps an old spelling, a verdict spelled once is left alone
    /// the second time, and with the marks off none keeps a mark.
    func testTheWholeShelf() throws {
        var verdicts = Set<String>(), graders = Set<String>()
        for book in HadithCatalogBook.all {
            guard let url = HadithPack.bundledURL(book.slug) else { continue }
            let pack = try XCTUnwrap(HadithPack(slug: book.slug, url: url), book.slug)
            pack.readGradings(where: { _ in true }) { _, given in
                for entry in given { verdicts.insert(entry.grade); graders.insert(entry.name) }
            }
        }
        XCTAssertGreaterThan(verdicts.count, 2_400)
        XCTAssertGreaterThan(graders.count, 12)

        let old = try NSRegularExpression(pattern: "[A-Za-z]*(?:aa|ee|oo|uu|[a-z]['’‘`](?!s\\b)[a-z])[A-Za-z']*")
        let marks = CharacterSet(charactersIn: "ḥṣḍṭẓāīūʿʾḤṢḌṬẒĀĪŪ")
        // English, and two slips of the pen that are left as they were typed.
        let left: Set<String> = ["Agreed", "three", "between", "meet", "freed", "freeing", "book", "see", "See", "sheep",
                                 "Saheel", "inuuqati'"]
        var kept = Set<String>()
        for text in verdicts {
            let shown = HadithGradeSpelling.marked(text)
            XCTAssertEqual(HadithGradeSpelling.marked(shown), shown)
            XCTAssertNil(LatinMarks.plain(shown).rangeOfCharacter(from: marks), LatinMarks.plain(shown))
            for match in old.matches(in: shown, range: NSRange(shown.startIndex..., in: shown)) {
                let word = (shown as NSString).substring(with: match.range)
                if !left.contains(word) { kept.insert(word) }
            }
            for word in ["Sahih", "Hasan", "Da'if", "Isnaad", "isnad", "Bukhari", "Mauquf", "Lighairihi", "ghairih"] where shown.contains(word) {
                kept.insert(word)
            }
        }
        XCTAssertEqual(kept, [])
    }

    /// A grader is one name everywhere: under a hadith as in Hadith Settings.
    func testAGraderIsNamedAsInSettings() throws {
        try XCTSkipUnless(AppLanguage.isEnglish && !LatinMarks.hidden)
        let names = ["Al-Albani", "Zubair Ali Zai", "Darussalam", "Shuaib Al Arnaut", "Abu Ghuddah", "Muhammad Fouad Abd al-Baqi",
                     "Muhammad Muhyi Al-Din Abdul Hamid", "Ahmad Muhammad Shakir", "Bashar Awad Maarouf"]
        XCTAssertEqual(names.map { HadithGrader.named($0)?.title }, names.map(HadithGradeSpelling.grader))
        XCTAssertEqual(HadithGradeSpelling.grader("Shuaib Al Arnaut"), "Shuʿayb al-Arnāʾūṭ")
        XCTAssertEqual(HadithGradeSpelling.grader("Muhammad Muhyi Al-Din Abdul Hamid"), "Muḥammad Muḥyī ad-Dīn ʿAbd al-Ḥamīd")
        XCTAssertEqual(HadithGradeSpelling.grader("Salim al-Hilali"), "Sālim al-Hilālī", "he is not on the settings page")
        XCTAssertEqual(HadithGradeLine.joined([("Zubair Ali Zai", "Isnaad Hasan"), ("", "Maqtu")]), "Isnād Ḥasan (Zubayr ʿAlī Zaʾī) · Maqṭūʿ")
    }
}

/// The words the graders use and what they mean (`HadithGradeTerm`): what a tap on a grade explains.
final class HadithGradeTermTests: XCTestCase {

    func testAVerdictIsReadForItsTerms() {
        let cases: [(verdict: String, terms: [HadithGradeTerm])] = [
            ("Sahih", [.rung(.sahih)]), ("Sahih Lighairihi", [.sahihThroughOthers]), ("Hasan (li ghairih)", [.hasanThroughOthers]),
            ("Hasan Sahih", [.hasanSahih]), ("Hasan, Sahih", [.rung(.sahih), .rung(.hasan)]),
            ("Isnaad Hasan", [.rung(.hasan), .isnad]), ("Da'if in chain", [.rung(.daif), .isnad]), ("Sanad Da'if Jiddan", [.veryDaif, .isnad]),
            ("Very Da'if", [.veryDaif]), ("Mauquf Sahih Lighairihi", [.sahihThroughOthers, .mawqoof]),
            ("Sahih Isnaad Maqtu'", [.rung(.sahih), .maqtoo, .isnad]), ("Mawdu (fabricated)", [.rung(.mawdoo)]),
            ("No basis (la asla lahu)", [.noBasis]), ("Batil", [.batil]), ("Da'if Munkar", [.rung(.daif), .munkar]),
            ("Agreed upon", [.agreedUpon]), ("Muttafaqun 'alayh", [.agreedUpon]), ("Sahih Muslim", [.inMuslim]),
            ("Isnaad Sahih Sahih Muslim (379 Mukhtasar)", [.rung(.sahih), .inMuslim, .isnad, .abridged]),
            ("Sahih, al-Bukhari (4533) and Muslim (627)", [.rung(.sahih), .bothSahihs]),
            ("Sahih according to the conditions of al-Bukhari and Muslim", [.rung(.sahih), .conditions]),
            ("Hasan because of corroborating evidence; this is a Da'if isnad", [.rung(.hasan), .rung(.daif), .isnad, .corroborating]),
            ("Sahih as mauquf, with the force of marfu', and Sahih as marfu'", [.rung(.sahih), .mawqoof, .marfoo, .forceOfMarfoo]),
            // A narrator's name is no grade and no book.
            ("Da'if because of the weakness of Muslim bin Salam", [.rung(.daif)]),
            ("Da'if Jiddan because Hasan bin Dhakwan Da'if", [.veryDaif]),
            ("Sahih in chain from al-Hasan (al-Basri)", [.rung(.sahih), .isnad]),
            ("Qawi", [.qawi]), ("munqati\u{2019} (interrupted)", [.interrupted]), ("A repeat of the previous report", []), ("", []),
        ]
        for (verdict, terms) in cases { XCTAssertEqual(HadithGradeTerm.read(verdict), terms, verdict) }
    }

    /// The card explains what its heading has not: the grade once, and every other word once.
    func testAHadithsVerdictsAreExplainedOnce() {
        let verdicts = ["Hasan Sahih", "Hasan Sahih", "Sahih Lighairihi", "Isnaad Hasan"]
        XCTAssertEqual(HadithGradeTerm.terms(in: verdicts, explained: .sahih), [.hasanSahih, .sahihThroughOthers, .rung(.hasan), .isnad])
        XCTAssertEqual(HadithGradeTerm.terms(in: ["Sahih", "Sahih"], explained: .sahih), [])
        XCTAssertEqual(HadithGradeTerm.terms(in: ["Sahih", "Da'if"]), [.rung(.sahih), .rung(.daif)])
    }

    /// Every verdict the packs hold: each word of the science in it is explained, and each has its Arabic and a
    /// meaning short enough for the card.
    func testTheWholeShelfIsExplained() throws {
        var verdicts = Set<String>()
        for book in HadithCatalogBook.all {
            guard let url = HadithPack.bundledURL(book.slug) else { continue }
            let pack = try XCTUnwrap(HadithPack(slug: book.slug, url: url), book.slug)
            pack.readGradings(where: { _ in true }) { _, given in given.forEach { verdicts.insert($0.grade) } }
        }
        XCTAssertGreaterThan(verdicts.count, 2_400)

        // Each word as the packs write it, and the terms any one of which explains it.
        let words: [(words: Set<String>, terms: Set<HadithGradeTerm>)] = [
            (["lighairihi", "ghairih", "ghairihi"], [.sahihThroughOthers, .hasanThroughOthers]),
            (["isnaad", "isnad", "isnads", "sanad", "chain"], [.isnad]), (["mauquf", "mawqoof"], [.mawqoof]), (["maqtu"], [.maqtoo]),
            (["marfu", "marfoo"], [.marfoo, .forceOfMarfoo]), (["shadh"], [.shadh]), (["munkar"], [.munkar]), (["jiddan"], [.veryDaif]),
            (["mawdu", "mawdoo", "fabricated"], [.rung(.mawdoo)]), (["qawi"], [.qawi]), (["jayyid"], [.jayyid]), (["matn"], [.matn]),
            (["mutawatir"], [.mutawaatir]), (["mursal"], [.mursal]), (["munqati", "interrupted"], [.interrupted]),
            (["malool"], [.malool]), (["muallaq"], [.muallaq]), (["thiqat"], [.reliable]), (["unknown"], [.unknown]),
            (["corroborating", "supporting", "shawahidihi", "bishawahidihi", "lishawahidihi", "bituruqihi"], [.corroborating]),
            (["muttafaqun", "agreed"], [.agreedUpon]), (["mukhtasar"], [.abridged]), (["batil"], [.batil]), (["basis"], [.noBasis, .corroborating]),
            (["daif"], [.rung(.daif), .veryDaif]),
        ]
        var unexplained = Set<String>(), used = Set<HadithGradeTerm>()
        for verdict in verdicts {
            let terms = Set(HadithGradeTerm.read(verdict))
            used.formUnion(terms)
            let written = Set(verdict.lowercased().filter { !"'\u{2018}\u{2019}`".contains($0) }.split(whereSeparator: { !$0.isLetter }).map(String.init))
            for (names, explain) in words where !written.isDisjoint(with: names) && terms.isDisjoint(with: explain) { unexplained.insert(verdict) }
            // A verdict that names a grade has it explained, by itself or by the term that carries it.
            // "This Hadith is Hasan Sahih" (at-Tirmidhi, on two hadiths) is coloured Ḥasan and explained as both.
            if let tier = HadithVerdictTier.of(verdict), !terms.contains(where: { $0.tier == tier }),
               !(tier == .hasan && terms.contains(.hasanSahih)) { unexplained.insert(verdict) }
        }
        XCTAssertEqual(unexplained, [])
        for term in used {
            XCTAssertFalse(term.title.isEmpty)
            XCTAssertNil(term.arabic.rangeOfCharacter(from: CharacterSet(charactersIn: "a"..."z")), term.arabic)
            XCTAssertLessThan(term.meaning.count, 160, term.title)
        }
        // None is written that no hadith on the shelf needs.
        let every: [HadithGradeTerm] = [
            .rung(.sahih), .rung(.hasan), .rung(.daif), .rung(.mawdoo), .sahihThroughOthers, .hasanThroughOthers, .hasanSahih, .veryDaif,
            .batil, .noBasis, .qawi, .jayyid, .agreedUpon, .bothSahihs, .inBukhari, .inMuslim, .conditions, .shadh, .munkar, .preserved,
            .marfoo, .mawqoof, .maqtoo, .forceOfMarfoo, .isnad, .matn, .mutawaatir, .connected, .mursal, .interrupted, .muallaq, .malool,
            .unknown, .reliable, .corroborating, .abridged,
        ]
        XCTAssertEqual(used, Set(every))
    }
}

/// The hadiths' own English: its Arabic names and words carry their marks (Scripts/hadith_english_marks.py), and a
/// name is spelled one way in every book (Scripts/hadith_english_names.py).
final class HadithEnglishMarksTests: XCTestCase {

    private func pack(_ slug: String) throws -> HadithPack {
        try XCTUnwrap(HadithPack(slug: slug, url: try XCTUnwrap(HadithPack.bundledURL(slug), slug)), slug)
    }

    func testKnownHadithsShowTheirMarks() throws {
        let samples: [(slug: String, id: Int, words: [String])] = [
            ("bukhari", 1, ["Narrated ʿUmar ibn al-Khaṭṭāb:"]), ("bukhari", 2, ["Narrated ʿĀʾishah:", "al-Ḥārith ibn Hishām"]),
            ("bukhari", 1717, ["month of Dhul-Ḥijjah", "assume Iḥrām for Ḥajj", "Iḥrām for ʿUmrah", "at-Tanʿīm"]), ("nawawi40", 2, ["perform ṣalāh", "pay the zakāh", "Ramaḍān"]),
            ("nasai", 3735, ["from Ṭāwūs", "ʿUmrā and Ruqbā"]), ("riyad_assalihin", 5, ["Abū Saʿīd al-Khudrī"]),
            ("malik", 822, ["hunted in the Ḥaram"]), ("nasai", 4325, ["they are Ḥarām"]),
            ("abudawud", 44, ["Narrated Abū Hurayrah:", "He (Abū Hurayrah) said"]), ("abudawud", 11, ["Abū ʿAbd ar-Raḥmān, has this"]),
            ("muslim", 1002, ["al-ʿAbbās ibn ʿAbd al-Muṭṭalib"]), ("nasai", 2522, ["Abū Saʿīd al-Khudrī"]),
            ("bukhari", 3029, ["Jubayr ibn Ḥayyah"]), ("riyad_assalihin", 762, ["Abū ad-Dardāʾ"]),
            ("bukhari", 2433, ["O ʿAbd ibn Zamʿah"]), ("riyad_assalihin", 653, ["ʿUqbah ibn ʿĀmir al-Juhanī"]),
            ("muslim", 2916, ["month of Rajab."]), ("aladab_almufrad", 291, ["He replied, 'Umm ad-Dardāʾ"]),
        ]
        for sample in samples {
            let pack = try pack(sample.slug)
            let row = try XCTUnwrap(pack.rows.firstIndex { Int($0.idInBook) == sample.id }, "\(sample.slug) \(sample.id)")
            let shown = pack.strings(row: row)
            for words in sample.words { XCTAssertTrue((shown.narrator + " " + shown.text).contains(words), "\(sample.slug) \(sample.id): \(words)") }
        }
    }

    /// Every hadith on the shelf: a name typed the plain way finds the row that shows it with its marks, none of the
    /// best known names is still written plain or in another spelling, none is stuck to the word before it, and with
    /// the marks off none keeps one.
    func testTheWholeShelf() throws {
        let marks = CharacterSet(charactersIn: "ḥṣḍṭẓāīūʿʾḤṢḌṬẒĀĪŪ")
        let plain = try NSRegularExpression(pattern: "\\b(?:Muhammad|Bukhari|Tirmidhi|Khudri|Khattab|Ramadan|Ihram|Aishah?|Abu (?!')|Ibn Umar|Ka'bah?)\\b")
        let other = try NSRegularExpression(pattern: "\\b(?:H[uo]raira?h?|Hurayra|ʿUmra|ʿĀʾisha|Ab[ūī][A-ZʿḤṢḌṬ]\\w*|ʿAbd[aiu][lrsnzt] \\w+|Abdu[lr][ -]\\w+|\\w+ bin [A-ZʿḤṢḌṬĀ]\\w+)(?!\\w)")
        // An apostrophe where ʿ belongs ("al-'As", "ibn 'Amr", "the 'Id prayer"), and the same name with nothing at all.
        let stray = try NSRegularExpression(pattern: "\\b(?:(?:[Ii]bn|bint) |[Aa]l-)['‘’][A-Za-zʿĀĪŪḤṢḌṬẒ]\\w*|(?<!\\w)['‘]I[dD]\\b|\\bal-As\\b")
        var marked = 0, left: [String] = [], unfound: [String] = [], stubborn = 0
        for book in HadithCatalogBook.all {
            let pack = try pack(book.slug)
            for row in 0..<pack.rows.count {
                let shown = pack.strings(row: row), text = shown.narrator + " " + shown.text
                guard text.rangeOfCharacter(from: marks) != nil else { continue }
                marked += 1
                let whole = NSRange(text.startIndex..., in: text)
                if let match = plain.firstMatch(in: text, range: whole) ?? other.firstMatch(in: text, range: whole) ?? stray.firstMatch(in: text, range: whole) { left.append("\(book.slug) \(row): \((text as NSString).substring(with: match.range))") }
                guard row % 40 == 0 else { continue }
                if LatinMarks.plain(text).rangeOfCharacter(from: marks) != nil { stubborn += 1 }
                if let word = text.split(whereSeparator: \.isWhitespace).map(String.init)
                    .first(where: { $0.rangeOfCharacter(from: marks) != nil && HadithFold.english($0).count > 3 }),
                   pack.matchingRows(in: row..<(row + 1), query: HadithFold.query(HadithFold.english(word)), limit: 1) != [row] {
                    unfound.append("\(book.slug) \(row): \(word)")
                }
            }
        }
        XCTAssertGreaterThan(marked, 46_000)
        XCTAssertEqual(left, [])
        XCTAssertEqual(unfound, [])
        XCTAssertLessThan(stubborn, 25)                       // a letter named on its own keeps its mark
    }

    /// A bookmark, a last read and a History row saved before the marks came keep their old words until they are read
    /// again from the book, once; everything else about them stays.
    @MainActor func testSavedLinesAreReadAgain() async throws {
        let keys = ["hadithBookmarks", "hadithLastReadByBook", "hadithViewedLog", "hadithSavedTexts3"], defaults = UserDefaults.standard
        // The app the tests run in does its own refresh at launch: let it finish first.
        for _ in 0..<100 where !defaults.bool(forKey: keys[3]) { try await Task.sleep(nanoseconds: 100_000_000) }
        let before = keys.map { defaults.object(forKey: $0) }
        let replaced = { NotificationCenter.default.post(name: Settings.storedContentReplacedNotification, object: nil) }
        defer {
            for (key, value) in zip(keys, before) { defaults.set(value, forKey: key) }
            replaced()
            defaults.set(before[3], forKey: keys[3])
        }
        let old = "It was narrated from Tawus that the Messenger of Allah made 'Umra and Ruqba binding.", saved = Date(timeIntervalSince1970: 1_700_000_000)
        let mark = HadithBookmark(slug: "nasai", idInBook: 3735, reference: "Sunan an-Nasa'i 3726", preview: old, chapterId: 34,
                                  arabicPreview: "", englishPreview: old, note: "mine", citation: "3726", createdAt: saved)
        let gone = HadithBookmark(slug: "nasai", idInBook: 999_999, reference: "kept", preview: old)
        let read = HadithLastRead(slug: "nasai", idInBook: 3735, reference: "Sunan an-Nasa'i 3726", arabicPreview: "", englishPreview: old,
                                  timestamp: saved, chapterId: 34)
        let seen = HadithStore.ViewedEntry(slug: "nasai", idInBook: 3735, reference: "Sunan an-Nasa'i 3726", arabicPreview: "",
                                           englishPreview: old, viewedAt: saved, chapterId: 34)
        defaults.set(try JSONEncoder().encode([mark, gone]), forKey: keys[0])
        defaults.set(try JSONEncoder().encode(["nasai": read]), forKey: keys[1])
        defaults.set(try JSONEncoder().encode([seen]), forKey: keys[2])
        replaced()
        XCTAssertFalse(defaults.bool(forKey: keys[3]), "a restore asks for the lines again")
        XCTAssertEqual(HadithUserData.shared.bookmarks.first?.englishPreview, old)

        await HadithStore.shared.refreshSavedTexts()

        let bookmark = try XCTUnwrap(HadithUserData.shared.bookmarks.first)
        XCTAssertEqual(bookmark.englishPreview?.contains("from Ṭāwūs"), true)
        XCTAssertEqual(bookmark.preview, bookmark.englishPreview)
        XCTAssertFalse((bookmark.arabicPreview ?? "").isEmpty)
        XCTAssertEqual([bookmark.note, bookmark.citation, bookmark.reference], ["mine", "3726", "Sunan an-Nasa'i 3726"])
        XCTAssertEqual(bookmark.createdAt, saved)
        XCTAssertEqual(HadithUserData.shared.bookmarks.last, gone)
        XCTAssertEqual(HadithStore.shared.lastRead(for: "nasai")?.englishPreview.contains("ʿUmrā and Ruqbā"), true)
        XCTAssertEqual(HadithStore.shared.lastRead(for: "nasai")?.timestamp, saved)
        XCTAssertEqual(HadithStore.shared.viewed.first?.englishPreview.contains("from Ṭāwūs"), true)
        XCTAssertEqual(HadithStore.shared.viewed.first?.viewedAt, saved)
        XCTAssertTrue(defaults.bool(forKey: keys[3]))
    }

    /// A name typed the way another book or website writes it finds every hadith the app's spelling does.
    func testANameIsFoundHoweverItIsTyped() throws {
        let cases: [(typed: [String], written: String)] = [
            (["abu huraira", "abu hurairah", "Abu Hurayra", "abu hureira", "abi huraira"], "abu hurayrah"),
            (["umar bin al-khattab", "umar bin alkhattab", "omar ibn al-khattab"], "umar ibn al-khattab"),
            (["aisha", "ayesha", "aysha"], "aishah"), (["al-zuhri", "alzuhri"], "az-zuhri"), (["umaiya", "umayya"], "umayyah"),
            (["abdur rahman bin auf", "abdurrahman bin auf", "abd al-rahman ibn awf"], "abd ar-rahman ibn awf"),
            (["abdul aziz", "abdulaziz"], "abd al-aziz"), (["hudaibiya", "hudaibiyah"], "hudaybiyah"), (["abul qasim"], "abu al-qasim"),
            (["dhul hijjah", "dhul-hijja", "zul hijjah"], "dhul-hijjah"), (["hussain", "hussein"], "husayn"),
        ]
        let packs = try HadithCatalogBook.all.map { try pack($0.slug) }
        func rows(_ query: String) -> [Set<Int>] {
            packs.map { Set($0.matchingRows(in: 0..<$0.rows.count, query: HadithFold.query(query), limit: .max)) }
        }
        for (typed, written) in cases {
            let wanted = rows(written)
            XCTAssertGreaterThan(wanted.reduce(0) { $0 + $1.count }, 10, written)
            for spelling in typed {
                let missed = zip(wanted, rows(spelling)).reduce(0) { $0 + $1.0.subtracting($1.1).count }
                XCTAssertEqual(missed, 0, "\(spelling) misses \(missed) hadiths of \(written)")
            }
        }
    }

    /// An English word is searched as it is typed, and nothing else.
    func testEnglishWordsHaveOneSpelling() {
        for word in ["status", "said", "main", "rain", "again", "because", "cause", "certain", "week", "book", "between", "mountain", "camel",
                     "gelatin", "gratis", "hiatus", "say", "praise", "raise", "food", "wood", "sleep"] {
            XCTAssertEqual(HadithFold.query(word).spellings, [word])
        }
    }

    /// العمرى, a gift for life, is not العمرة, the pilgrimage the chapter was named for.
    func testNasaisLifelongGiftIsNotThePilgrimage() throws {
        let pack = try pack("nasai")
        let chapter = try XCTUnwrap(HadithBookData(pack: pack).chapters.first { $0.id == 34 })
        XCTAssertEqual(chapter.english, "The Book of al-ʿUmrā")
    }
}

/// No word the app shows has a capital inside it (Abu, 2026-12-25). They came from the app's old way of writing Arabic letters
/// ("Hamzatul-WaSl"), from typing slips in the hadith books ("GlorioUS") and from the tafsirs' scan ("nAllah's"). What puts
/// them right is named in Scripts/qa/inner_capitals.py, which reads every file; this reads what the app itself opens.
final class CapitalsInsideWordsTests: XCTestCase {
    private let inside = try? NSRegularExpression(pattern: "[\\p{L}ʿʾ]*[\\p{Ll}ʿʾ]\\p{Lu}[\\p{L}ʿʾ]*")
    /// Names written that way, and Arabic letters that open a name behind their sign: ʿUmar.
    private let names = try? NSRegularExpression(pattern: "^[ʿʾ]\\p{Lu}[\\p{Ll}ʿʾ]*$|iCloud|iPhone|iPad|iOS|iTunes|iMessage|macOS|watchOS|AirDrop|AirPods|AirPlay|CarPlay|YouTube|GitHub|WhatsApp|VoiceOver|"
        + "QuranEnc|HadeethEnc|QiraatHub|EveryAyah|IndoPak|ODbL|IslamQA|MyIslam|SunCalc|GabFitzgerald|OpenITI|UsefulCharts|"
        + "CheeseWithSauce|HadithsJSONFormat|OpenStreetMap|PDFs|URLs|IDs|McDonald|SwiftUI|AboutIslam|QuranWBW|GPLv")

    private func slips(_ text: String) -> [String] {
        guard let inside, let names else { return ["no pattern"] }
        // A grammar lesson's color code is not shown: "{muDaaf|kitābu}".
        let whole = text.replacingOccurrences(of: "\\{[A-Za-z]+\\|", with: "", options: .regularExpression) as NSString
        return inside.matches(in: whole as String, range: NSRange(location: 0, length: whole.length)).map { whole.substring(with: $0.range) }
            .filter { $0.range(of: "\\p{Ll}", options: .regularExpression) != nil }
            .filter { names.firstMatch(in: $0, range: NSRange(location: 0, length: ($0 as NSString).length)) == nil }
    }

    func testTheCheckItself() {
        XCTAssertEqual(slips("the GlorioUS, nAllah's, Hamzat al-WaSl"), ["GlorioUS", "nAllah", "WaSl"])
        XCTAssertEqual(slips("Hamzat al-Waṣl, ʿUmar ibn al-Khaṭṭāb, an iPhone, Al-Islam, MAKKAH, DUʿĀʾ, Sūrat al-ʿAlaq, {muDaaf|kitābu}"), [])
    }

    func testTheAppsOwnWords() throws {
        for language in Bundle.main.localizations where language != "Base" {
            guard let path = Bundle.main.path(forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: language),
                  let table = NSDictionary(contentsOfFile: path) as? [String: Any] else { continue }
            let found = table.values.compactMap { $0 as? String }.flatMap(slips)
            XCTAssertEqual(Array(Set(found)).sorted().prefix(20), [], language)
        }
    }

    func testTheHadithBooks() throws {
        for book in HadithCatalogBook.all {
            let pack = try XCTUnwrap(HadithPack(slug: book.slug, url: try XCTUnwrap(HadithPack.bundledURL(book.slug), book.slug)), book.slug)
            var found: [String] = []
            for row in 0..<pack.rows.count {
                let shown = pack.strings(row: row)
                found += slips(shown.narrator) + slips(shown.text)
            }
            XCTAssertEqual(found.prefix(20), [], book.slug)
        }
    }

    func testTheEnglishTafsirsAndTheIntroductions() throws {
        for slug in ["en-tafsir-ibn-kathir", "en-tafsir-maarif-ul-quran"] {
            let pack = try XCTUnwrap(TafsirPack(slug: slug, url: try XCTUnwrap(TafsirPack.bundledURL(slug), slug)), slug)
            var found: [String] = [], last = ""
            for surah in QuranData.shared.quran {
                for ayah in surah.ayahs {
                    guard let text = pack.entry(surah: surah.id, ayah: ayah.id)?.content, text != last else { continue }
                    last = text
                    found += slips(text)
                }
            }
            XCTAssertEqual(found.prefix(20), [], slug)
        }
        for surah in 1...114 {
            for source in QuranPackLoader.surahInfo(surah: surah) { XCTAssertEqual(slips(source.contents), [], "surah \(surah), \(source.name)") }
        }
    }

    /// The caption under a dua collection is looked up in the catalog. One that is not a key there is shown as the file has it,
    /// in every language: "Refuge from harm, evil, envy, and ShayTaan."
    func testEveryDuaCollectionCaptionIsInTheCatalog() throws {
        let library = try XCTUnwrap(HisnDuasStore.shared.loaded())
        let french = try XCTUnwrap(Bundle.main.path(forResource: "fr", ofType: "lproj").flatMap(Bundle.init(path:)))
        XCTAssertGreaterThan(library.collections.count, 10)
        for shelf in library.collections {
            XCTAssertNotEqual(french.localizedString(forKey: shelf.subtitle, value: "missing", table: nil), "missing", shelf.id)
        }
    }
}

/// Slips the app's sources were printed with, put right on 2026-12-26: chapter titles ending in the leftovers of a broken quotation
/// mark, duas with a space before each comma, questions printed without their question mark. The rules are in
/// Scripts/hadith_heading_shape.py, Scripts/transliteration_packs.py and Scripts/tafsir_questions.py; a pack built without them fails here.
final class TypingSlipsTests: XCTestCase {
    private func found(_ pattern: String, in texts: [String]) -> [String] {
        texts.filter { $0.range(of: pattern, options: .regularExpression) != nil }
    }

    /// "â€™" is a quotation mark read in the wrong alphabet.
    @MainActor func testChapterTitlesAreClean() throws {
        let index = HadithChapterHeadingIndex.shared
        for slug in HadithChapterHeadingSamples.counts.keys {
            let rows = try XCTUnwrap(index.rowCount(slug: slug), slug)
            let titles = index.placements(slug: slug, rows: 0..<rows).values
                .flatMap { $0.above + $0.trailing + $0.closing }.map(\.english)
            XCTAssertGreaterThan(titles.count, 10, slug)
            XCTAssertEqual(found("â€|Ã|\u{FFFD}|  | [,;]", in: titles).prefix(10), [], slug)
        }
    }

    func testDuasHaveNoSpaceBeforeAComma() throws {
        let entries = try XCTUnwrap(HisnDuasStore.shared.loaded()).entries
        let texts = entries.flatMap { [$0.translation, $0.duaTranslation ?? ""] }
        XCTAssertGreaterThan(texts.count, 200)
        XCTAssertEqual(found(" [,;.!?](?!\\.)", in: texts).prefix(10), [])
        for text in texts {
            XCTAssertEqual(text.filter { $0 == "(" }.count, text.filter { $0 == ")" }.count, text)
            XCTAssertEqual(text.filter { $0 == "[" }.count, text.filter { $0 == "]" }.count, text)
        }
    }

    func testTheMiracleArticlesReadRight() throws {
        let articles = try XCTUnwrap(MiraclesStore.shared.library()).articles
        let texts = articles.flatMap(\.blocks).compactMap { block -> String? in
            switch block {
            case .claim(let text, _), .lead(let text, _), .text(let text, _), .closer(let text, _): return text
            case .quote(let text, _, _): return text
            case .ayah, .image: return nil
            }
        }
        XCTAssertGreaterThan(texts.count, 200)
        XCTAssertEqual(found("1400 before|!400|colorful maintains|\\bortrayed\\b|\\bthan than\\b|ʿĀd addressed his people", in: texts).prefix(10), [])
        XCTAssertFalse(found("When Hūd addressed his people, ʿĀd,", in: texts).isEmpty)
    }

    /// An-Naba opens on a question, and Ibn Kathir's page asks it.
    func testIbnKathirsQuestionsAreAsked() throws {
        let slug = "en-tafsir-ibn-kathir"
        let pack = try XCTUnwrap(TafsirPack(slug: slug, url: try XCTUnwrap(TafsirPack.bundledURL(slug), slug)), slug)
        let naba = try XCTUnwrap(pack.entry(surah: 78, ayah: 1)?.content)
        XCTAssertTrue(naba.contains("What are they asking about?"), String(naba.prefix(300)))
    }

    /// English says one hadith and two hadiths.
    func testOneIsNotCountedAsMany() throws {
        let english = try XCTUnwrap(Bundle.main.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:)))
        func line(_ key: String, _ count: Int) -> String {
            String(format: english.localizedString(forKey: key, value: nil, table: nil), locale: Locale(identifier: "en"), count)
        }
        XCTAssertEqual(line("%lld hadiths", 1), "1 hadith")
        XCTAssertEqual(line("%lld hadiths", 2), "2 hadiths")
        XCTAssertEqual(line("%lld books", 1), "1 book")
        XCTAssertEqual(line("%lld books", 7), "7 books")
    }
}
