import Combine
import Compression
import Foundation
import Network
import SQLite3

// The Quran's meaning in other languages (2026-12-15). Abu: "Add support for Quran other languages (text and
// recitation...). Probably shouldn't be downloaded though. Download online."
//
// Nothing here ships inside the app. The catalog below is a list of names; the text of the ONE translation a
// reader chooses is fetched when they choose it (0.4 to 2 MB) and kept on the device, so it reads like the two
// English ones from then on: offline, at once, in the list, the pages, sharing and search.
//
// Two sources, both free to use with credit:
// - QuranEnc.com: one SQLite file a translation, zipped, with the translators' own footnotes. Its terms ask for
//   four things, and each has its place in the app: the text stays unchanged (so the [1] marks stay too), the
//   publisher and QuranEnc.com are named, the version is shown (`TranslationLanguagesView`), and the latest
//   version is used (`QuranTranslationStore.refreshIfStale`).
// - AlQuran Cloud: one JSON file a translation, for the languages QuranEnc does not have and for the texts a
//   spoken translation reads word for word (`TranslationVoice.textID`).
//
// All 85 were fetched and counted on 2026-12-15: 6,236 ayahs each, none of them blank
// (`Scripts/qa/quran_translations_check.py` does it again).
//
// English has five more besides the two in the app (2026-12-16, `QuranTranslation.english`), kept apart from
// `all`: they are never anybody's "own language", and have a page of their own (`EnglishTranslationsView`).

/// A language the Quran can be read or heard in, named in its own words and in English.
struct QuranLanguage: Identifiable, Equatable {
    /// ISO 639 (two letters, or three where the language has no two).
    let code: String
    let ownName: String
    let englishName: String
    var id: String { code }

    /// Written from right to left. The one list both the rows and the pages read.
    var isRightToLeft: Bool { Self.rightToLeft.contains(code) }

    /// Its name in the interface's language ("Urdu", "الأردية"): the system's, or the English name where the
    /// system has none.
    var displayName: String {
        guard let name = Self.interfaceLocale.localizedString(forLanguageCode: code), !name.isEmpty,
              name.lowercased() != code else { return englishName }
        return name.capitalized(with: Self.interfaceLocale)
    }

    private static let interfaceLocale = Locale(identifier: AppLanguage.code)

    /// Languages whose words run on without spaces, so a search cannot ask where a word begins.
    static let writtenWithoutSpaces: Set<String> = ["bo", "ja", "km", "lo", "my", "th", "zh"]

    private static let rightToLeft: Set<String> = ["dv", "fa", "ku", "nqo", "ps", "sd", "ug", "ur"]

    /// In the order of their English names.
    static let all: [QuranLanguage] = [
        QuranLanguage(code: "aa", ownName: "Qafar af", englishName: "Afar"),
        QuranLanguage(code: "ak", ownName: "Akan (Asante)", englishName: "Akan"),
        QuranLanguage(code: "sq", ownName: "Shqip", englishName: "Albanian"),
        QuranLanguage(code: "am", ownName: "አማርኛ", englishName: "Amharic"),
        QuranLanguage(code: "as", ownName: "অসমীয়া", englishName: "Assamese"),
        QuranLanguage(code: "az", ownName: "Azərbaycanca", englishName: "Azerbaijani"),
        QuranLanguage(code: "bn", ownName: "বাংলা", englishName: "Bangla"),
        QuranLanguage(code: "bs", ownName: "Bosanski", englishName: "Bosnian"),
        QuranLanguage(code: "ceb", ownName: "Bisaya", englishName: "Cebuano"),
        QuranLanguage(code: "zh", ownName: "中文", englishName: "Chinese"),
        QuranLanguage(code: "hr", ownName: "Hrvatski", englishName: "Croatian"),
        QuranLanguage(code: "dv", ownName: "ދިވެހި", englishName: "Divehi"),
        QuranLanguage(code: "nl", ownName: "Nederlands", englishName: "Dutch"),
        QuranLanguage(code: "fr", ownName: "Français", englishName: "French"),
        QuranLanguage(code: "ff", ownName: "Fulfulde", englishName: "Fulani"),
        QuranLanguage(code: "ka", ownName: "ქართული", englishName: "Georgian"),
        QuranLanguage(code: "de", ownName: "Deutsch", englishName: "German"),
        QuranLanguage(code: "gu", ownName: "ગુજરાતી", englishName: "Gujarati"),
        QuranLanguage(code: "ha", ownName: "Hausa", englishName: "Hausa"),
        QuranLanguage(code: "hi", ownName: "हिन्दी", englishName: "Hindi"),
        QuranLanguage(code: "id", ownName: "Bahasa Indonesia", englishName: "Indonesian"),
        QuranLanguage(code: "it", ownName: "Italiano", englishName: "Italian"),
        QuranLanguage(code: "ja", ownName: "日本語", englishName: "Japanese"),
        QuranLanguage(code: "kn", ownName: "ಕನ್ನಡ", englishName: "Kannada"),
        QuranLanguage(code: "kk", ownName: "Қазақша", englishName: "Kazakh"),
        QuranLanguage(code: "km", ownName: "ភាសាខ្មែរ", englishName: "Khmer"),
        QuranLanguage(code: "rw", ownName: "Ikinyarwanda", englishName: "Kinyarwanda"),
        QuranLanguage(code: "rn", ownName: "Ikirundi", englishName: "Kirundi"),
        QuranLanguage(code: "ku", ownName: "کوردی", englishName: "Kurdish"),
        QuranLanguage(code: "ky", ownName: "Кыргызча", englishName: "Kyrgyz"),
        QuranLanguage(code: "ln", ownName: "Lingála", englishName: "Lingala"),
        QuranLanguage(code: "lt", ownName: "Lietuvių", englishName: "Lithuanian"),
        QuranLanguage(code: "mk", ownName: "Македонски", englishName: "Macedonian"),
        QuranLanguage(code: "mdh", ownName: "Maguindanaon", englishName: "Maguindanaon"),
        QuranLanguage(code: "ms", ownName: "Bahasa Melayu", englishName: "Malay"),
        QuranLanguage(code: "ml", ownName: "മലയാളം", englishName: "Malayalam"),
        QuranLanguage(code: "mos", ownName: "Mooré", englishName: "Mooré"),
        QuranLanguage(code: "nqo", ownName: "ߒߞߏ", englishName: "N’Ko"),
        QuranLanguage(code: "om", ownName: "Afaan Oromoo", englishName: "Oromo"),
        QuranLanguage(code: "ps", ownName: "پښتو", englishName: "Pashto"),
        QuranLanguage(code: "fa", ownName: "فارسی", englishName: "Persian"),
        QuranLanguage(code: "pt", ownName: "Português", englishName: "Portuguese"),
        QuranLanguage(code: "pa", ownName: "ਪੰਜਾਬੀ", englishName: "Punjabi"),
        QuranLanguage(code: "ro", ownName: "Română", englishName: "Romanian"),
        QuranLanguage(code: "ru", ownName: "Русский", englishName: "Russian"),
        QuranLanguage(code: "sr", ownName: "Српски", englishName: "Serbian"),
        QuranLanguage(code: "sd", ownName: "سنڌي", englishName: "Sindhi"),
        QuranLanguage(code: "si", ownName: "සිංහල", englishName: "Sinhala"),
        QuranLanguage(code: "so", ownName: "Soomaali", englishName: "Somali"),
        QuranLanguage(code: "es", ownName: "Español", englishName: "Spanish"),
        QuranLanguage(code: "sw", ownName: "Kiswahili", englishName: "Swahili"),
        QuranLanguage(code: "sv", ownName: "Svenska", englishName: "Swedish"),
        QuranLanguage(code: "tl", ownName: "Tagalog", englishName: "Tagalog"),
        QuranLanguage(code: "tg", ownName: "Тоҷикӣ", englishName: "Tajik"),
        QuranLanguage(code: "ta", ownName: "தமிழ்", englishName: "Tamil"),
        QuranLanguage(code: "tt", ownName: "Татарча", englishName: "Tatar"),
        QuranLanguage(code: "te", ownName: "తెలుగు", englishName: "Telugu"),
        QuranLanguage(code: "th", ownName: "ไทย", englishName: "Thai"),
        QuranLanguage(code: "tr", ownName: "Türkçe", englishName: "Turkish"),
        QuranLanguage(code: "ur", ownName: "اردو", englishName: "Urdu"),
        QuranLanguage(code: "ug", ownName: "ئۇيغۇرچە", englishName: "Uyghur"),
        QuranLanguage(code: "uz", ownName: "Ўзбекча", englishName: "Uzbek"),
        QuranLanguage(code: "vi", ownName: "Tiếng Việt", englishName: "Vietnamese"),
        QuranLanguage(code: "yo", ownName: "Yorùbá", englishName: "Yoruba"),
    ]

    /// Not in `all`: two of its translations ship in the app, and the rest have a page of their own.
    static let english = QuranLanguage(code: "en", ownName: "English", englishName: "English")

    private static let byCode = Dictionary(uniqueKeysWithValues: all.map { ($0.code, $0) })

    static func named(_ code: String) -> QuranLanguage? { code == english.code ? english : byCode[code] }

    /// This list's code for one of the system's language tags ("pt-BR", "zh-Hans-CN", "fil-PH"). Nil for a tag
    /// whose reader writes the language in another script than its text here: Kurmanji's "ku" in Latin letters
    /// (the Kurdish text is Sorani, the system's "ckb"), or a script the tag names itself ("pa-Arab").
    static func code(ofTag tag: String) -> String? {
        let parts = tag.split(whereSeparator: { $0 == "-" || $0 == "_" }).map { $0.lowercased() }
        guard let base = parts.first else { return nil }
        if parts.count > 1, ["pa-arab", "pa-aran", "sd-deva", "ff-adlm", "uz-arab", "az-arab"].contains(base + "-" + parts[1]) { return nil }
        switch base {
        case "ku": return nil
        case "ckb": return "ku"
        case "fil": return "tl"
        default: return base
        }
    }
}

/// One published translation of the Quran's meaning into another language.
struct QuranTranslation: Identifiable, Equatable {
    enum Source: Equatable {
        case quranEnc
        case alQuranCloud

        var name: String {
            switch self {
            case .quranEnc: return "QuranEnc.com"
            case .alQuranCloud: return "Al Quran Cloud"
            }
        }
    }

    /// The source's own key for it, and what `Settings.quranTranslationID` stores.
    let id: String
    let language: String
    let translator: String
    let source: Source

    var languageInfo: QuranLanguage {
        QuranLanguage.named(language) ?? QuranLanguage(code: language, ownName: language, englishName: language)
    }

    var isRightToLeft: Bool { languageInfo.isRightToLeft }
    var isEnglish: Bool { language == QuranLanguage.english.code }

    /// The text already says each ayah's number, so a row does not say it again.
    var carriesAyahNumbers: Bool { ["uyghur_saleh", "lingala_zakaria"].contains(id) }

    /// "Urdu (Muhammad Junagarhi)": the language as the interface names it, then whose words they are.
    var displayName: String { "\(languageInfo.displayName) (\(translator))" }

    /// The name under a shared ayah, with the source its terms ask for.
    var creditLine: String { "\(translator), \(source.name)" }

    static func find(_ id: String) -> QuranTranslation? { id.isEmpty ? nil : byID[id] }

    private static let byID = Dictionary(uniqueKeysWithValues: (all + english).map { ($0.id, $0) })

    /// The English ones to fetch, best known first, for a reader who wants another beside or instead of Saheeh
    /// International and the Clear Quran, which the app carries and recommends (Abu, 2026-12-16). Al Quran Cloud
    /// has more: Maududi's and Daryabadi's are left out because its copies have words broken in two on their
    /// pages ("protec-tors", "bro ther"), and a text is shown as published; the rest are outside the app's scope
    /// or barely read. Translation Comparison still lists them all, an ayah at a time.
    /// Maududi's Urdu (`ur.maududi`) is left out for the same reason, counted on 2026-12-29: 273 words broken by a
    /// space in 252 ayahs, against 8 in Jalandhry's, and not one full stop. Quran.com's copy (97) has 272.
    static let english: [QuranTranslation] = [
        .init(id: "english_hilali_khan", language: "en", translator: "Hilali & Khan", source: .quranEnc),
        .init(id: "en.yusufali", language: "en", translator: "Abdullah Yusuf Ali", source: .alQuranCloud),
        .init(id: "en.pickthall", language: "en", translator: "Marmaduke Pickthall", source: .alQuranCloud),
        .init(id: "english_rwwad", language: "en", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "en.mubarakpuri", language: "en", translator: "Mubarakpuri", source: .alQuranCloud),
    ]

    /// In every other language. Grouped by language in `QuranLanguage.all`'s order; the first of a language is the one a language's
    /// row opens on.
    static let all: [QuranTranslation] = [
        .init(id: "afar_hamza", language: "aa", translator: "Mahmoud Abdulqadir Hamza", source: .quranEnc),
        .init(id: "asante_harun", language: "ak", translator: "Harun Ismail", source: .quranEnc),
        .init(id: "albanian_rwwad", language: "sq", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "albanian_nahi", language: "sq", translator: "Hasan Nahi", source: .quranEnc),
        .init(id: "amharic_zain", language: "am", translator: "Muhammad Zain Zahruddin (Africa Academy)", source: .quranEnc),
        .init(id: "amharic_sadiq", language: "am", translator: "Muhammad Sadiq and Muhammad Thani Habib", source: .quranEnc),
        .init(id: "assamese_rafeeq", language: "as", translator: "Rafiqul Islam Habibur-Rahman", source: .quranEnc),
        .init(id: "azeri_musayev", language: "az", translator: "Alikhan Musayev", source: .quranEnc),
        .init(id: "bengali_rwwad", language: "bn", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "bosnian_rwwad", language: "bs", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "bosnian_mihanovich", language: "bs", translator: "Muhamed Mehanovic", source: .quranEnc),
        .init(id: "bs.korkut", language: "bs", translator: "Besim Korkut", source: .alQuranCloud),
        .init(id: "bisayan_rwwad", language: "ceb", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "chinese_suliman", language: "zh", translator: "Ma Jian, reviewed by Muhammad Sulaiman", source: .quranEnc),
        .init(id: "chinese_makin", language: "zh", translator: "Ma Jian (Muhammad Makin)", source: .quranEnc),
        .init(id: "croatian_rwwad", language: "hr", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "dv.divehi", language: "dv", translator: "Office of the President of Maldives", source: .alQuranCloud),
        .init(id: "dutch_center", language: "nl", translator: "Dutch Islamic Center", source: .quranEnc),
        .init(id: "french_rashid", language: "fr", translator: "Rachid Maach", source: .quranEnc),
        .init(id: "french_montada", language: "fr", translator: "Nabil Rudwan (Noor International)", source: .quranEnc),
        .init(id: "fulani_rwwad", language: "ff", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "georgian_rwwad", language: "ka", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "german_rwwad", language: "de", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "german_bubenheim", language: "de", translator: "Frank Bubenheim and Nadeem Elyas", source: .quranEnc),
        .init(id: "gujarati_omari", language: "gu", translator: "Rabila al-Umari", source: .quranEnc),
        .init(id: "hausa_gummi", language: "ha", translator: "Abubakar Mahmoud Gumi", source: .quranEnc),
        .init(id: "hindi_omari", language: "hi", translator: "Azizul Haq al-Umari", source: .quranEnc),
        .init(id: "indonesian_sabiq", language: "id", translator: "Sabiq Company", source: .quranEnc),
        .init(id: "indonesian_affairs", language: "id", translator: "Ministry of Religious Affairs", source: .quranEnc),
        .init(id: "it.piccardo", language: "it", translator: "Hamza Roberto Piccardo", source: .alQuranCloud),
        .init(id: "japanese_saeedsato", language: "ja", translator: "Saeed Sato", source: .quranEnc),
        .init(id: "kannada_hamza", language: "kn", translator: "Hamza Butur", source: .quranEnc),
        .init(id: "khmer_rwwad", language: "km", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "khmer_cambodia", language: "km", translator: "Cambodian Islamic Community Development", source: .quranEnc),
        .init(id: "kinyarwanda_assoc", language: "rw", translator: "Rwanda Muslim Association", source: .quranEnc),
        .init(id: "ikirundi_gehiti", language: "rn", translator: "Yusuf Gehiti", source: .quranEnc),
        .init(id: "kurdish_bamoki", language: "ku", translator: "Muhammad Salih Bamoki", source: .quranEnc),
        .init(id: "kyrgyz_hakimov", language: "ky", translator: "Shamsuddin Hakimov", source: .quranEnc),
        .init(id: "lingala_zakaria", language: "ln", translator: "Zakaria Muhammad Balangogo", source: .quranEnc),
        .init(id: "lithuanian_rwwad", language: "lt", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "macedonian_group", language: "mk", translator: "A group of Macedonian scholars", source: .quranEnc),
        .init(id: "maguindanao_rwwad", language: "mdh", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "ms.basmeih", language: "ms", translator: "Abdullah Muhammad Basmeih", source: .alQuranCloud),
        .init(id: "malayalam_kunhi", language: "ml", translator: "Cheriyamundam Abdul Hameed and Kunhi Muhammad", source: .quranEnc),
        .init(id: "moore_rwwad", language: "mos", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "ankobambara_dayyan", language: "nqo", translator: "Baba Mamadi Jani", source: .quranEnc),
        .init(id: "oromo_rwwad", language: "om", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "oromo_ababor", language: "om", translator: "Gali Ababor", source: .quranEnc),
        .init(id: "pashto_rwwad", language: "ps", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "persian_ih", language: "fa", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "portuguese_nasr", language: "pt", translator: "Helmi Nasr", source: .quranEnc),
        .init(id: "punjabi_arif", language: "pa", translator: "Arif Halim", source: .quranEnc),
        .init(id: "romanian_project", language: "ro", translator: "Islam4ro.com", source: .quranEnc),
        .init(id: "ru.kuliev", language: "ru", translator: "Elmir Kuliev", source: .alQuranCloud),
        .init(id: "ru.abuadel", language: "ru", translator: "Abu Adel", source: .alQuranCloud),
        .init(id: "serbian_rwwad", language: "sr", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "sd.amroti", language: "sd", translator: "Taj Mehmood Amroti", source: .alQuranCloud),
        .init(id: "sinhalese_mahir", language: "si", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "somali_yacob", language: "so", translator: "Abdullah Hasan Yaqub", source: .quranEnc),
        .init(id: "spanish_garcia", language: "es", translator: "Muhammad Isa Garcia", source: .quranEnc),
        .init(id: "spanish_montada_eu", language: "es", translator: "Noor International Center", source: .quranEnc),
        .init(id: "spanish_montada_latin", language: "es", translator: "Noor International Center (Latin America)", source: .quranEnc),
        .init(id: "swahili_rwwad", language: "sw", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "swahili_barawani", language: "sw", translator: "Ali Muhsin al-Barwani", source: .quranEnc),
        .init(id: "swedish_rwwad", language: "sv", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "tagalog_rwwad", language: "tl", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "tajik_arifi", language: "tg", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "tamil_omar_brief", language: "ta", translator: "Omar Sharif (abridged)", source: .quranEnc),
        .init(id: "tamil_omar", language: "ta", translator: "Omar Sharif", source: .quranEnc),
        .init(id: "tamil_baqavi", language: "ta", translator: "Abdulhamid Baqavi", source: .quranEnc),
        .init(id: "tt.nugman", language: "tt", translator: "Yakub ibn Nugman", source: .alQuranCloud),
        .init(id: "telugu_muhammad", language: "te", translator: "Abdurrahim ibn Muhammad", source: .quranEnc),
        .init(id: "thai_rwwad", language: "th", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "turkish_rwwad", language: "tr", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "turkish_shaban", language: "tr", translator: "Şaban Piriş", source: .quranEnc),
        .init(id: "turkish_shahin", language: "tr", translator: "Ali Özek and others", source: .quranEnc),
        .init(id: "tr.vakfi", language: "tr", translator: "Diyanet Vakfi", source: .alQuranCloud),
        .init(id: "urdu_junagarhi", language: "ur", translator: "Muhammad Junagarhi", source: .quranEnc),
        .init(id: "ur.jalandhry", language: "ur", translator: "Fateh Muhammad Jalandhry", source: .alQuranCloud),
        .init(id: "uyghur_saleh", language: "ug", translator: "Muhammad Salih", source: .quranEnc),
        .init(id: "uzbek_rwwad", language: "uz", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "uzbek_mansour", language: "uz", translator: "Alauddin Mansour", source: .quranEnc),
        .init(id: "uz.sodik", language: "uz", translator: "Muhammad Sodik Muhammad Yusuf", source: .alQuranCloud),
        .init(id: "vietnamese_rwwad", language: "vi", translator: "Rowwad Translation Center", source: .quranEnc),
        .init(id: "yoruba_mikail", language: "yo", translator: "Abu Rahimah Mikael Aikoyini", source: .quranEnc),
    ]

    static func inLanguage(_ code: String) -> [QuranTranslation] { all.filter { $0.language == code } }

    static func first(in code: String) -> QuranTranslation? { all.first { $0.language == code } }

    /// The one in the reader's own language (`ownLanguage`): what a new reader starts with. Nil in English and
    /// in Arabic, which the app carries itself.
    static let own: QuranTranslation? = first(in: ownLanguage)

    /// The interface's language, or the phone's where the interface does not come in it but the Quran does (a
    /// Persian phone: English menus, a Persian Quran). Read once: the interface is settled as the app starts,
    /// while the list behind it changes the moment another language is chosen in Settings.
    static let ownLanguage = ownLanguage(interface: AppLanguage.code, phone: AppLanguage.readerLanguages.first,
                                         interfaceLanguages: Bundle.main.localizations)

    static func ownLanguage(interface: String, phone: String?, interfaceLanguages: [String]) -> String {
        let shown = QuranLanguage.code(ofTag: interface) ?? "en"
        guard let phone, let first = QuranLanguage.code(ofTag: phone), first != shown,
              !interfaceLanguages.contains(where: { QuranLanguage.code(ofTag: $0) == first }),
              Self.first(in: first) != nil else { return shown }
        return first
    }

    /// The translation to offer first: the reader's own language, or the first of the phone's languages the
    /// catalog has. Nil for a reader whose languages are English or Arabic.
    static var suggested: QuranTranslation? {
        if let own { return own }
        return AppLanguage.readerLanguages.lazy.compactMap { QuranLanguage.code(ofTag: $0).flatMap(first(in:)) }.first
    }
}

/// The Hafs numbering the translations are stored in: 6,236 ayahs in one line.
enum QuranAyahIndex {
    static let total = 6236

    /// How many ayahs come before each surah; the 115th entry is the total.
    private static let starts: [Int] = {
        let counts = [
            7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135, 112, 78, 118, 64,
            77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83, 182, 88, 75, 85, 54, 53, 89, 59, 37, 35, 38, 29, 18, 45, 60,
            49, 62, 55, 78, 96, 29, 22, 24, 13, 14, 11, 11, 18, 12, 12, 30, 52, 52, 44, 28, 28, 20, 56, 40, 31, 50, 40, 46,
            42, 29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11, 11, 8, 3, 9, 5, 4, 7, 3, 6, 3,
            5, 4, 5, 6,
        ]
        return counts.reduce(into: [0]) { $0.append($0[$0.count - 1] + $1) }
    }()

    /// 0-based; nil for an ayah Hafs does not have.
    static func index(surah: Int, ayah: Int) -> Int? {
        guard (1...114).contains(surah), ayah >= 1 else { return nil }
        let index = starts[surah - 1] + ayah - 1
        return index < starts[surah] ? index : nil
    }

    static func reference(_ index: Int) -> (surah: Int, ayah: Int)? {
        guard index >= 0, index < total, let surah = starts.lastIndex(where: { $0 <= index }) else { return nil }
        return (surah + 1, index - starts[surah] + 1)
    }
}

/// A translation's text as it is kept on the device: one mapped file, so opening it costs a page or two of
/// memory and reading an ayah is a slice. Immutable, so any thread may read it.
///
/// The file: "QTR1", the version's length and bytes, 6,237 text offsets, 6,237 note offsets, the texts, the notes.
final class QuranTranslationText: @unchecked Sendable {
    let translationID: String
    let version: String
    private let data: Data
    private let textOffsets: Int
    private let noteOffsets: Int
    private let textStart: Int
    private let noteStart: Int
    /// Where the text as a search reads it is kept; nil keeps it in memory.
    private let searchFile: URL?

    private static let magic = Data("QTR1".utf8)

    init?(id: String, data: Data, searchFile: URL? = nil) {
        guard data.count > 8, data.prefix(4) == Self.magic else { return nil }
        let data = data.startIndex == 0 ? data : Data(data)
        let versionLength = Int(Self.word(data, at: 4))
        let table = (QuranAyahIndex.total + 1) * 4
        let offsets = 8 + versionLength
        guard versionLength < 64, data.count >= offsets + 2 * table else { return nil }
        self.translationID = id
        self.version = String(decoding: data[8..<offsets], as: UTF8.self)
        self.data = data
        self.searchFile = searchFile
        self.textOffsets = offsets
        self.noteOffsets = offsets + table
        self.textStart = offsets + 2 * table
        self.noteStart = textStart + Int(Self.word(data, at: noteOffsets - 4))
        guard data.count == noteStart + Int(Self.word(data, at: textStart - 4)) else { return nil }
    }

    func text(surah: Int, ayah: Int) -> String? {
        QuranAyahIndex.index(surah: surah, ayah: ayah).map(text(at:))
    }

    func text(at index: Int) -> String { slice(index, offsets: textOffsets, start: textStart) }

    /// The translators' own footnotes on this ayah, as published; nil where there are none.
    func notes(surah: Int, ayah: Int) -> String? {
        guard let index = QuranAyahIndex.index(surah: surah, ayah: ayah) else { return nil }
        let notes = slice(index, offsets: noteOffsets, start: noteStart)
        return notes.isEmpty ? nil : notes
    }

    private let searchLock = NSLock()
    private var searchText: QuranTranslationSearchText?

    /// The text as a search reads it: opened from its file, or made and kept there when it is not there yet or
    /// was made by other folding rules. The store asks for it once as a text arrives, so a search finds it
    /// ready. Never on the main thread.
    func foldedForSearch() -> QuranTranslationSearchText {
        searchLock.lock()
        defer { searchLock.unlock() }
        if let searchText { return searchText }
        let mark = fingerprint
        func kept() -> QuranTranslationSearchText? {
            guard let searchFile, let data = try? Data(contentsOf: searchFile, options: .alwaysMapped) else { return nil }
            return QuranTranslationSearchText(data: data, fingerprint: mark)
        }
        if let kept = kept() {
            searchText = kept
            return kept
        }
        let made = QuranTranslationSearchText(fingerprint: mark, rows: (0..<QuranAyahIndex.total).lazy.map {
            self.folded(Self.withoutNoteMarks(self.text(at: $0)))
        })
        // Read back from the file, so what was just made leaves the memory again.
        let text = searchFile.flatMap { (try? made.data.write(to: $0, options: .atomic)) == nil ? nil : kept() } ?? made
        searchText = text
        return text
    }

    /// `Settings.cleanSearch`, with the apostrophe of French and Italian read as the space between two words it
    /// is: dropped like other punctuation, it made "l'endurance" one word that "endurance" does not begin.
    /// In one spelling of every letter, because a search compares bytes: a keyboard may type a Bengali or an
    /// accented letter in two pieces where the text has it in one.
    func folded(_ text: String) -> String {
        let words = ["fr", "it"].contains(QuranTranslation.find(translationID)?.language ?? "")
            ? text.replacingOccurrences(of: "'", with: " ").replacingOccurrences(of: "\u{2019}", with: " ")
            : text
        return Settings.shared.cleanSearch(words, whitespace: true).precomposedStringWithCanonicalMapping
    }

    /// Says which text a search file was made from, and by which folding rules: every letter of the alphabets the
    /// translations are written in goes through them, so a change to the rules makes the file again by itself.
    private var fingerprint: UInt64 {
        let alphabets = String(String.UnicodeScalarView((UInt32(0x21)...0x1FFF).compactMap(UnicodeScalar.init).flatMap { [$0, " "] }))
        return [folded(alphabets), translationID, version, String(data.count)].joined(separator: "\n").utf8
            .reduce(0xCBF2_9CE4_8422_2325) { ($0 ^ UInt64($1)) &* 0x0000_0100_0000_01B3 }
    }

    static func withoutNoteMarks(_ text: String) -> String {
        guard text.contains("[") else { return text }
        return text.replacingOccurrences(of: "\\[[0-9]+\\]", with: "", options: .regularExpression)
    }

    private func slice(_ index: Int, offsets: Int, start: Int) -> String {
        guard index >= 0, index < QuranAyahIndex.total else { return "" }
        let from = start + Int(Self.word(data, at: offsets + index * 4))
        let to = start + Int(Self.word(data, at: offsets + (index + 1) * 4))
        guard from < to, to <= data.count else { return "" }
        return String(decoding: data[from..<to], as: UTF8.self)
    }

    private static func word(_ data: Data, at offset: Int) -> UInt32 {
        data.withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self)) }
    }

    /// The file's bytes for `rows`, which must be every ayah in order.
    static func pack(version: String, rows: [(text: String, notes: String)]) -> Data? {
        var pages = Pages()
        for row in rows { pages.append(text: row.text, notes: row.notes) }
        return pages.parts(version: version)?.reduce(into: Data()) { $0.append($1) }
    }

    /// The file being put together, ayah by ayah, with no more in memory than what goes into it.
    struct Pages {
        private var texts = QuranAyahRows()
        private var notes = QuranAyahRows()
        private var hasBlank = false
        var count: Int { texts.count }

        mutating func append(text: String, notes note: String) {
            if text.isEmpty { hasBlank = true }
            texts.append(text)
            notes.append(note)
        }

        /// The file in the pieces it is written in; nil unless every ayah is there and none is blank.
        func parts(version: String) -> [Data]? {
            guard count == QuranAyahIndex.total, !hasBlank else { return nil }
            let versionBytes = Data(version.utf8.prefix(32))
            var head = QuranTranslationText.magic
            QuranAyahRows.append(versionBytes.count, to: &head)
            return [head + versionBytes, texts.table, notes.table, texts.bytes, notes.bytes]
        }
    }
}

/// Rows of text one after the other, and the table of where each one starts (one entry more than there are rows).
struct QuranAyahRows {
    private(set) var bytes = Data()
    private(set) var table = Data()
    private(set) var count = 0

    init() { Self.append(0, to: &table) }

    mutating func append(_ row: String) {
        bytes.append(contentsOf: row.utf8)
        count += 1
        Self.append(bytes.count, to: &table)
    }

    static func append(_ value: Int, to data: inout Data) {
        withUnsafeBytes(of: UInt32(value).littleEndian) { data.append(contentsOf: $0) }
    }
}

/// A translation as a search reads it: every ayah folded the way a typed query is
/// (`QuranTranslationText.folded`), without the marks of its footnotes, a space before and after it. Made once
/// and kept beside the text as a mapped file, so a search starts at once, holds no second copy of the Quran in
/// memory, and compares bytes.
///
/// The file: "QTF1", the fingerprint, 6,237 offsets, the rows.
final class QuranTranslationSearchText: @unchecked Sendable {
    fileprivate let data: Data
    private static let magic = Data("QTF1".utf8)
    private static let rowStart = 12 + (QuranAyahIndex.total + 1) * 4

    /// Nil for a file that is damaged, or made from another text or by other rules.
    fileprivate init?(data: Data, fingerprint: UInt64) {
        guard data.count > Self.rowStart, data.prefix(4) == Self.magic,
              data.withUnsafeBytes({ UInt64(littleEndian: $0.loadUnaligned(fromByteOffset: 4, as: UInt64.self)) }) == fingerprint
        else { return nil }
        self.data = data
        guard offset(QuranAyahIndex.total) == data.count else { return nil }
    }

    fileprivate init(fingerprint: UInt64, rows: some Sequence<String>) {
        var block = QuranAyahRows()
        for row in rows { block.append(" " + row + " ") }
        var file = Self.magic
        withUnsafeBytes(of: fingerprint.littleEndian) { file.append(contentsOf: $0) }
        file.append(block.table)
        file.append(block.bytes)
        data = file
    }

    private func offset(_ row: Int) -> Int {
        Self.rowStart + data.withUnsafeBytes { Int(UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: 12 + row * 4, as: UInt32.self))) }
    }

    private func range(_ index: Int) -> Range<Int>? {
        guard index >= 0, index < QuranAyahIndex.total else { return nil }
        let from = offset(index), to = offset(index + 1)
        return from < to && to <= data.count ? from..<to : nil
    }

    /// Whether the ayah holds `needle`, the folded query's bytes; a space at either end of it asks for a word's
    /// start or end.
    func contains(_ needle: [UInt8], at index: Int) -> Bool {
        guard !needle.isEmpty, let range = range(index), range.count >= needle.count else { return false }
        return data.withUnsafeBytes { memmem($0.baseAddress! + range.lowerBound, range.count, needle, needle.count) != nil }
    }

    /// The ayah's length in bytes, spaces and all.
    func length(at index: Int) -> Int { range(index)?.count ?? 0 }

    func text(at index: Int) -> String {
        guard let range = range(index), range.count > 2 else { return "" }
        return String(decoding: data[(range.lowerBound + 1)..<(range.upperBound - 1)], as: UTF8.self)
    }
}

/// Fetches the chosen translation, keeps it, and hands it to every screen that shows an ayah's meaning.
///
/// What the views observe is not this object but `Settings.quranTranslationStamp`, which changes when a text
/// arrives or goes: an ayah row redraws on its settings signature, and the stamp is part of it. Only the
/// language page observes the store itself, for the fetch's progress.
final class QuranTranslationStore: ObservableObject {
    static let shared = QuranTranslationStore()

    enum Phase: Equatable {
        case fetching
        /// Why it did not arrive, in words for the page.
        case failed(String)
    }

    /// The fetches under way and the ones that failed, by translation.
    @Published private(set) var phases: [String: Phase] = [:]

    private let lock = NSLock()
    private var loaded: QuranTranslationText?
    /// A translation whose file is known to be missing, so a row on screen does not ask the disk again.
    private var missing: String?

    // MARK: Reading

    /// The text of `id` if it is on the device. Cheap: the open file is kept, so after the first call this is a
    /// string comparison. Any thread.
    func text(for id: String) -> QuranTranslationText? {
        guard !id.isEmpty else { return nil }
        lock.lock()
        defer { lock.unlock() }
        if let loaded, loaded.translationID == id { return loaded }
        if missing == id { return nil }
        guard let data = try? Data(contentsOf: Self.fileURL(id), options: .alwaysMapped),
              let text = QuranTranslationText(id: id, data: data, searchFile: Self.searchURL(id)) else {
            missing = id
            return nil
        }
        loaded = text
        missing = nil
        return text
    }

    /// Whether `id` is kept on this device, for the language page's rows.
    func isKept(_ id: String) -> Bool { FileManager.default.fileExists(atPath: Self.fileURL(id).path) }

    static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("QuranTranslations", isDirectory: true)
    }

    private static func fileURL(_ id: String) -> URL { folder.appendingPathComponent(id + ".qtr") }
    private static func searchURL(_ id: String) -> URL { folder.appendingPathComponent(id + ".fold") }

    // MARK: Choosing

    /// Makes `translation` the one shown with the Arabic, fetching it first time; nil shows none. Only the chosen
    /// translation is kept on the device, so the old one's file goes: once the new one is here (`arrived`), not
    /// before, or choosing offline would leave nothing to go back to.
    @MainActor
    func choose(_ translation: QuranTranslation?) {
        let settings = Settings.shared
        let previous = settings.quranTranslationID
        // Taking the last line off the rows brings the Arabic back, or an ayah would be a number alone.
        if translation == nil, !settings.showTransliteration, !settings.showEnglishSaheeh, !settings.showEnglishMustafa {
            settings.showArabicText = true
        }
        guard previous != translation?.id ?? "" else {
            if let translation, text(for: translation.id) == nil { fetch(translation) }
            return
        }
        // Going back to the Arabic and the English as they are, or on to another English one, which is read
        // beside them: nothing is left to take the English's place.
        if translation?.isEnglish ?? true { defaults.removeObject(forKey: Key.replacesEnglish) }
        phases[previous] = nil
        settings.quranTranslationID = translation?.id ?? ""
        // Also while the new text is on its way: the stamp says which text is on screen, and that is none.
        stamp()
        if let translation {
            phases[translation.id] = nil
            if text(for: translation.id) == nil { fetch(translation) } else { discard(except: translation.id) }
        } else {
            discard(except: nil)
        }
    }

    /// At launch: the chosen text is made ready now, and again whenever the choice changes from elsewhere (an
    /// iCloud restore, the paired iPhone, a reset).
    @MainActor
    func start(isNewReader: Bool = false) {
        guard choiceObservation == nil else { return }
        #if os(iOS)
        settle(isNewReader: isNewReader)
        #endif
        prepare()
        choiceObservation = QuranDisplay.shared.objectWillChange
            .debounce(for: .seconds(0.5), scheduler: DispatchQueue.main)
            .sink { [weak self] in
                guard let self else { return }
                #if os(iOS)
                // A reset erased the answer with the rest of the settings: back to what a new reader gets.
                if self.isSettled, self.defaults.string(forKey: Key.language) == nil { self.settle(isNewReader: true) }
                #endif
                if self.prepared != Settings.shared.quranTranslationID { self.prepare() }
            }
    }

    private var choiceObservation: AnyCancellable?
    private var prepared: String?

    /// Fetches a chosen text this device does not have, and looks for a newer version once a week.
    @MainActor
    private func prepare() {
        let id = Settings.shared.quranTranslationID
        prepared = id
        // Before any fetch, so a text that comes back under the same name (a phone put back from a backup, which
        // carries the stamp and not the file) is a change the rows see.
        stamp()
        guard let chosen = QuranTranslation.find(id) else {
            // Taken away by a reset or another device rather than by `choose`: its file goes too.
            return discard(except: nil)
        }
        guard let kept = text(for: chosen.id) else { return fetch(chosen) }
        refreshIfStale(chosen, kept: kept)
        // What a fetch the app was closed in the middle of left behind.
        Task.detached(priority: .utility) {
            guard !Self.strays(except: chosen.id).isEmpty else { return }
            await MainActor.run { self.discard(except: Settings.shared.quranTranslationID) }
        }
    }

    /// Tells the views which text is on screen now (see the class note).
    @MainActor
    private func stamp() {
        let text = text(for: Settings.shared.quranTranslationID)
        if text != nil { replaceEnglish() }
        let value = text.map(Self.stampValue) ?? ""
        guard Settings.shared.quranTranslationStamp != value else { return }
        Settings.shared.quranTranslationStamp = value
        #if os(iOS)
        // A text that has just arrived: made ready for search now, while nobody waits for it.
        if let text { Task.detached(priority: .utility) { _ = text.foldedForSearch() } }
        #endif
        // The widgets' cards carry the ayah in this language (`Settings.oneMeaning`).
        Settings.shared.refreshQuranWidgets(.all)
    }

    private static func stampValue(_ text: QuranTranslationText) -> String { text.translationID + " " + text.version }

    /// Every kept file goes but `id`'s. One text at a time, however the choice was changed.
    private func discard(except id: String?) {
        lock.lock()
        if loaded?.translationID != id { loaded = nil }
        if missing != id { missing = nil }
        lock.unlock()
        for file in Self.strays(except: id) { try? FileManager.default.removeItem(at: file) }
    }

    /// The files that are not `id`'s text or its search copy. One being written right now is not a stray.
    private static func strays(except id: String?) -> [URL] {
        let kept = id.map { [fileURL($0).lastPathComponent, searchURL($0).lastPathComponent] } ?? []
        let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])
        return (files ?? []).filter { file in
            guard !kept.contains(file.lastPathComponent) else { return false }
            guard file.pathExtension == "new" else { return true }
            let written = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            return Date().timeIntervalSince(written ?? .distantPast) > 3600
        }
    }

    // MARK: The reader's own language

    // Abu, 2026-12-16: "if I speak Urdu and my phone is Urdu the app is automatically in Urdu right? Well how
    // will the Quran translation work?" It comes with the language, the way the menus do:
    // - A new reader starts with the translation in their own language (`QuranTranslation.own`) in place of the
    //   English, which stays until the text has arrived. In Arabic: the Arabic alone.
    // - It follows a change of the app's language, until they choose a translation, or none, themselves.
    // - Someone who already had the app is asked, once, the first time they open the Quran (`question`).
    // The iPhone decides; the watch is sent its choice. The audio is never chosen for anyone.

    private let defaults = UserDefaults.standard

    private enum Key {
        /// The language the choice was last settled for. Together with `Settings.quranTranslationID` it says who
        /// chose: while the ID is that language's first translation, or none where it has none, nobody did.
        static let language = "quranTranslationLanguage"
        /// The English makes way for the chosen translation once its text is here. This device's, like the text.
        static let replacesEnglish = "quranTranslationReplacesEnglish"
        static let checkedAt = "quranTranslationCheckedAt"
    }

    enum Step: Equatable {
        case stay
        /// Nothing changes, and the language is noted.
        case note
        case ask(QuranTranslation)
        case follow(QuranTranslation?)
    }

    /// What to do for a reader whose language is `language`, last settled for `last` (nil: never), with `chosen`
    /// on now.
    static func step(language: String, last: String?, isNewReader: Bool, chosen: String) -> Step {
        guard last != language else { return .stay }
        let own = QuranTranslation.first(in: language)
        if last == nil, !isNewReader {
            guard let own, chosen.isEmpty else { return .note }
            return .ask(own)
        }
        let untouched = last.flatMap(QuranTranslation.first(in:))?.id ?? ""
        return chosen == untouched ? .follow(own) : .note
    }

    /// The language has been settled this session, so finding it gone means a reset took it.
    private var isSettled = false

    /// The translation to ask a reader about who had the app before it read the Quran in their language.
    @MainActor
    var question: QuranTranslation? {
        guard case .ask(let own) = step(isNewReader: Settings.shared.firstLaunch) else { return nil }
        return own
    }

    /// Their answer, which is final: either way they are not asked again.
    @MainActor
    func answerQuestion(with translation: QuranTranslation?) {
        note()
        guard let translation else { return }
        defaults.set(true, forKey: Key.replacesEnglish)
        choose(translation)
    }

    @MainActor
    private func step(isNewReader: Bool) -> Step {
        Self.step(language: QuranTranslation.ownLanguage, last: defaults.string(forKey: Key.language),
                  isNewReader: isNewReader, chosen: Settings.shared.quranTranslationID)
    }

    private func note() {
        defaults.set(QuranTranslation.ownLanguage, forKey: Key.language)
        isSettled = true
    }

    @MainActor
    private func settle(isNewReader: Bool) {
        switch step(isNewReader: isNewReader) {
        case .ask: break
        case .stay: isSettled = true
        case .note: note()
        case .follow(let translation):
            note()
            follow(translation)
        }
    }

    @MainActor
    private func follow(_ translation: QuranTranslation?) {
        let settings = Settings.shared
        // Only the English as the app ships it makes way: anything else was switched on by hand.
        let english = settings.showEnglishSaheeh && !settings.showEnglishMustafa
        if let translation {
            if english { defaults.set(true, forKey: Key.replacesEnglish) }
            choose(translation)
            return
        }
        choose(nil)
        if QuranTranslation.ownLanguage == "ar" {
            guard english else { return }
            settings.showEnglishSaheeh = false
            settings.showArabicText = true
        } else if !settings.showEnglishSaheeh, !settings.showEnglishMustafa {
            settings.showEnglishSaheeh = true
        }
    }

    /// The text is here: the English it was chosen in place of goes.
    @MainActor
    private func replaceEnglish() {
        guard defaults.bool(forKey: Key.replacesEnglish) else { return }
        defaults.removeObject(forKey: Key.replacesEnglish)
        let settings = Settings.shared
        if settings.showEnglishSaheeh { settings.showEnglishSaheeh = false }
        if settings.showEnglishMustafa { settings.showEnglishMustafa = false }
        // Pages set in English too; the Arabic ones stay what they are.
        if [MushafPageLanguage.saheeh, .clearQuran].map(\.rawValue).contains(settings.mushafPageLanguage) {
            settings.mushafPageLanguage = MushafPageLanguage.translation.rawValue
        }
    }

    // MARK: Fetching

    @MainActor
    func fetch(_ translation: QuranTranslation) {
        attemptsOnceOnline = 0
        fetchNow(translation)
    }

    @MainActor
    private func fetchNow(_ translation: QuranTranslation) {
        guard phases[translation.id] != .fetching else { return }
        phases[translation.id] = .fetching
        Task.detached(priority: .userInitiated) {
            do {
                try await self.arrived(translation, at: Self.download(translation))
            } catch {
                await self.missed(translation, error: error)
            }
        }
    }

    /// The fetched text, already on the disk beside the kept one (`write`), takes its place: a rename, so the
    /// main thread never waits for a couple of megabytes.
    @MainActor
    private func arrived(_ translation: QuranTranslation, at fresh: URL) throws {
        phases[translation.id] = nil
        // Another one was chosen while this was on its way.
        guard Settings.shared.quranTranslationID == translation.id else {
            try? FileManager.default.removeItem(at: fresh)
            return
        }
        guard rename(fresh.path, Self.fileURL(translation.id).path) == 0 else { throw CocoaError(.fileWriteUnknown) }
        lock.lock()
        loaded = nil
        missing = nil
        lock.unlock()
        discard(except: translation.id)
        stamp()
    }

    @MainActor
    private func missed(_ translation: QuranTranslation, error: Error) {
        #if DEBUG
        NSLog("QuranTranslationStore: %@ did not arrive: %@", translation.id, String(describing: error))
        #endif
        let offline = (error as? URLError).map { [.notConnectedToInternet, .dataNotAllowed, .networkConnectionLost].contains($0.code) } ?? false
        if offline { fetchOnceOnline() }
        phases[translation.id] = .failed(offline
            ? String(localized: "You are offline. It will be fetched when you are back online.")
            : String(localized: "It could not be fetched. Tap to try again."))
    }

    private var connection: NWPathMonitor?
    /// How often the network came back and the text still did not arrive: a connection that drops every fetch
    /// is not asked for ever.
    private var attemptsOnceOnline = 0

    /// The promise the offline message makes: the chosen text is asked for again when the network is back.
    @MainActor
    private func fetchOnceOnline() {
        guard connection == nil, attemptsOnceOnline < 5 else { return }
        attemptsOnceOnline += 1
        let monitor = NWPathMonitor()
        connection = monitor
        monitor.pathUpdateHandler = { path in
            guard path.status == .satisfied else { return }
            monitor.cancel()
            Task { @MainActor [weak self] in
                // A moment for the connection to settle; the path says "satisfied" at once when the network
                // was there all along and only this fetch was dropped.
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                guard let self else { return }
                self.connection = nil
                guard let chosen = QuranTranslation.find(Settings.shared.quranTranslationID),
                      self.text(for: chosen.id) == nil else { return }
                self.fetchNow(chosen)
            }
        }
        monitor.start(queue: .global(qos: .utility))
    }

    /// Puts a fetched text on the disk under a name of its own, if it is whole. Off the main thread.
    private static func write(_ pages: QuranTranslationText.Pages, version: String) throws -> URL {
        guard let parts = pages.parts(version: version) else { throw FetchError.incomplete }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // Fetched again on any other device, so it has no place in a backup.
        var marked = folder
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? marked.setResourceValues(values)
        let fresh = folder.appendingPathComponent(UUID().uuidString + ".new")
        do {
            try Data().write(to: fresh)
            let handle = try FileHandle(forWritingTo: fresh)
            defer { try? handle.close() }
            for part in parts { try handle.write(contentsOf: part) }
        } catch {
            // A full disk: no half of it stays behind.
            try? FileManager.default.removeItem(at: fresh)
            throw error
        }
        return fresh
    }

    /// QuranEnc asks apps to keep to the latest version. Once a week, quietly.
    @MainActor
    private func refreshIfStale(_ translation: QuranTranslation, kept: QuranTranslationText) {
        guard translation.source == .quranEnc,
              Date().timeIntervalSince1970 - defaults.double(forKey: Key.checkedAt) > 7 * 86_400 else { return }
        Task.detached(priority: .utility) {
            guard let entry = try? await Self.quranEncEntry(translation, quietly: true) else { return }
            if entry.version != kept.version {
                // Not noted as looked up until the new one is here, so a fetch that fails is tried again at the
                // next launch rather than next week.
                guard let fresh = try? await Self.download(translation, quietly: true),
                      (try? await self.arrived(translation, at: fresh)) != nil else { return }
            }
            self.defaults.set(Date().timeIntervalSince1970, forKey: Key.checkedAt)
        }
    }

    enum FetchError: Error { case badAnswer, notInCatalog, incomplete }

    /// The whole translation, checked (every ayah there, none blank), as a file beside the kept one. `quietly`:
    /// nobody asked for it just now, so it waits for a connection that is not in Low Data Mode.
    ///
    /// From disk to disk: the archive is mapped, unpacked in small pieces and read an ayah at a time, because the
    /// Urdu one is 7 MB open and used to pass through memory four times over.
    static func download(_ translation: QuranTranslation, quietly: Bool = false) async throws -> URL {
        switch translation.source {
        case .quranEnc:
            let entry = try await quranEncEntry(translation, quietly: quietly)
            let (archive, response) = try await URLSession.shared.download(for: request(entry.database, quietly: quietly))
            defer { try? FileManager.default.removeItem(at: archive) }
            try check(response)
            let database = FileManager.default.temporaryDirectory.appendingPathComponent("translation-\(UUID().uuidString).sqlite")
            defer { try? FileManager.default.removeItem(at: database) }
            try ZipEntry.unpack(Data(contentsOf: archive, options: .alwaysMapped), suffix: ".sqlite", to: database)
            return try write(quranEncPages(database), version: entry.version)
        case .alQuranCloud:
            guard let url = URL(string: "https://api.alquran.cloud/v1/quran/\(translation.id)") else { throw FetchError.notInCatalog }
            let answer = try JSONDecoder().decode(CloudEdition.self, from: try await load(url, quietly: quietly))
            var pages = QuranTranslationText.Pages()
            for ayah in answer.data.surahs.flatMap(\.ayahs).sorted(by: { $0.number < $1.number }) {
                pages.append(text: ayah.text.trimmingCharacters(in: .whitespacesAndNewlines), notes: "")
            }
            return try write(pages, version: "")
        }
    }

    private static func request(_ url: URL, quietly: Bool) -> URLRequest {
        // Asked of the source itself: the text is kept in a file of its own, and a copy in the shared cache would
        // only push the app's other answers out (and could be last month's version).
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.allowsConstrainedNetworkAccess = !quietly
        return request
    }

    private static func check(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else { throw FetchError.badAnswer }
    }

    private static func load(_ url: URL, quietly: Bool) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: request(url, quietly: quietly))
        try check(response)
        return data
    }

    private struct CloudEdition: Decodable {
        struct Body: Decodable { let surahs: [Surah] }
        struct Surah: Decodable { let ayahs: [Ayah] }
        struct Ayah: Decodable { let number: Int; let text: String }
        let data: Body
    }

    private struct EncList: Decodable {
        struct Entry: Decodable { let key: String; let version: String; let database_url: String }
        let translations: [Entry]
    }

    private static func quranEncEntry(_ translation: QuranTranslation, quietly: Bool) async throws -> (version: String, database: URL) {
        guard let url = URL(string: "https://quranenc.com/api/v1/translations/list/\(translation.language)") else { throw FetchError.notInCatalog }
        let list = try JSONDecoder().decode(EncList.self, from: try await load(url, quietly: quietly))
        guard let entry = list.translations.first(where: { $0.key == translation.id }),
              let database = URL(string: entry.database_url) else { throw FetchError.notInCatalog }
        return (entry.version, database)
    }

    /// The ayahs of a QuranEnc database: `translations(sura, aya, translation, footnotes)`.
    private static func quranEncPages(_ database: URL) throws -> QuranTranslationText.Pages {
        var handle: OpaquePointer?
        defer { sqlite3_close(handle) }
        guard sqlite3_open_v2(database.path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else { throw FetchError.badAnswer }
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(handle, "SELECT sura, aya, translation, footnotes FROM translations ORDER BY sura, aya",
                                 -1, &statement, nil) == SQLITE_OK else { throw FetchError.badAnswer }
        func column(_ index: Int32) -> String {
            sqlite3_column_text(statement, index).map { String(cString: $0) }?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        }
        var pages = QuranTranslationText.Pages()
        while sqlite3_step(statement) == SQLITE_ROW {
            let place = (Int(sqlite3_column_int(statement, 0)), Int(sqlite3_column_int(statement, 1)))
            // In order and with no gap: a missing ayah would give every later one its neighbour's meaning.
            guard QuranAyahIndex.index(surah: place.0, ayah: place.1) == pages.count else { throw FetchError.incomplete }
            autoreleasepool { pages.append(text: column(2), notes: column(3)) }
        }
        return pages
    }
}

/// An ayah's meaning as a screen shows it: the words, whose they are, and which way they run.
struct AyahMeaning: Equatable {
    let text: String
    /// "Saheeh International", "Muhammad Junagarhi".
    let name: String
    let isRightToLeft: Bool
    /// The ayah's number is already in the text (`QuranTranslation.carriesAyahNumbers`).
    var carriesNumber = false
    /// The translator's footnotes to the [1] marks in the text.
    var notes: String? = nil
}

extension Settings {
    /// The translation in another language, while one is chosen and its text is on the device.
    var otherTranslation: (info: QuranTranslation, text: QuranTranslationText)? {
        guard let info = QuranTranslation.find(quranTranslationID),
              let text = QuranTranslationStore.shared.text(for: info.id) else { return nil }
        return (info, text)
    }

    /// The ayah in that translation. The text follows Hafs, like the two English ones, so a caller shows it
    /// where it shows those.
    func otherMeaning(surah: Int, ayah: Int) -> AyahMeaning? {
        guard let (info, text) = otherTranslation, let words = text.text(surah: surah, ayah: ayah) else { return nil }
        return AyahMeaning(text: words, name: info.translator, isRightToLeft: info.isRightToLeft,
                           carriesNumber: info.carriesAyahNumbers, notes: text.notes(surah: surah, ayah: ayah))
    }

    /// The ONE meaning a place with room for one shows (a widget, a daily card, a compact row, a sheet's
    /// heading): the language the reader chose, else the English that is on, Saheeh International first.
    func oneMeaning(of ayah: Ayah, surah: Int) -> AyahMeaning {
        if let other = otherMeaning(surah: surah, ayah: ayah.id) { return other }
        return showEnglishSaheeh || !showEnglishMustafa
            ? AyahMeaning(text: ayah.textEnglishSaheeh, name: "Saheeh International", isRightToLeft: false)
            : AyahMeaning(text: ayah.textEnglishMustafa, name: "Clear Quran (Mustafa Khattab)", isRightToLeft: false)
    }
}

/// The one thing a zip is read for here: a named entry, written out as a file of its own. The sizes come from the
/// central directory, at the archive's end, because an entry's own header may leave them blank.
enum ZipEntry {
    enum Failure: Error { case notFound, damaged }

    static func unpack(_ archive: Data, suffix: String, to file: URL) throws {
        let (entry, method, size) = try find(in: archive, suffix: suffix)
        try Data().write(to: file)
        let handle = try FileHandle(forWritingTo: file)
        defer { try? handle.close() }
        if method == 0 { return try handle.write(contentsOf: archive[entry]) }
        guard method == 8 else { throw Failure.damaged }
        var at = entry.lowerBound
        let inflate = try InputFilter(.decompress, using: .zlib) { (count: Int) -> Data? in
            let piece = archive[at..<min(at + count, entry.upperBound)]
            at = piece.endIndex
            return piece.isEmpty ? nil : piece
        }
        var written = 0
        while let piece = try inflate.readData(ofLength: 1 << 16), !piece.isEmpty {
            written += piece.count
            guard written <= size else { throw Failure.damaged }
            try handle.write(contentsOf: piece)
        }
        guard written == size else { throw Failure.damaged }
    }

    /// Where the entry's bytes lie, how they are packed, and how many they are unpacked.
    private static func find(in archive: Data, suffix: String) throws -> (Range<Int>, method: Int, size: Int) {
        try archive.withUnsafeBytes { bytes in
            func u16(_ at: Int) -> Int { Int(bytes[at]) | Int(bytes[at + 1]) << 8 }
            func u32(_ at: Int) -> Int { u16(at) | u16(at + 2) << 16 }
            guard bytes.count > 22,
                  let end = stride(from: bytes.count - 22, through: max(0, bytes.count - 22 - 65_535), by: -1)
                    .first(where: { u32($0) == 0x0605_4B50 }) else { throw Failure.damaged }
            var at = u32(end + 16)
            for _ in 0..<u16(end + 10) {
                guard at + 46 <= bytes.count, u32(at) == 0x0201_4B50 else { throw Failure.damaged }
                let method = u16(at + 10), packed = u32(at + 20), size = u32(at + 24)
                let nameLength = u16(at + 28), header = u32(at + 42)
                guard at + 46 + nameLength <= bytes.count else { throw Failure.damaged }
                if String(decoding: bytes[(at + 46)..<(at + 46 + nameLength)], as: UTF8.self).hasSuffix(suffix) {
                    guard header + 30 <= bytes.count, size > 0, size < 64 << 20 else { throw Failure.damaged }
                    let start = header + 30 + u16(header + 26) + u16(header + 28)
                    guard start + packed <= bytes.count else { throw Failure.damaged }
                    return (start..<(start + packed), method, size)
                }
                at += 46 + nameLength + u16(at + 30) + u16(at + 32)
            }
            throw Failure.notFound
        }
    }
}
