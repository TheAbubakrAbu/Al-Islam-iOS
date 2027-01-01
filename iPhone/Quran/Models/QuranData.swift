import SwiftUI
import UIKit
import CoreText
import Combine
#if canImport(AppKit)
import AppKit
#endif
import os

struct Surah: Codable, Identifiable, Equatable {
    let id: Int
    let idArabic: String

    /// A globally unique identity for one of this surah's ayahs, for use as a SwiftUI view identity.
    ///
    /// `Ayah.id` is the ayah's number WITHIN its surah, so on its own it repeats across all 114
    /// surahs. Any list that can change which surah it shows without being rebuilt keys its rows on
    /// this instead (`SurahView`'s reading list). It was added for the 2026-10-05 report of rows
    /// painting the previous surah's text after a swap, but those words came from the row's display
    /// cache, not from its identity (see `SurahView.listAyahs`).
    func ayahKey(_ ayahID: Int) -> String { "\(id):\(ayahID)" }

    let nameArabic: String
    let nameTransliteration: String
    let nameEnglish: String
    let similarNames: [String]

    let type: String
    let numberOfAyahs: Int

    let revelationOrder: Int?
    let revelationExceptions: String?

    let pageStart: Int?
    let pageEnd: Int?
    let numberOfPages: Int?
    let isLessThanOnePage: Bool?

    let firstJuz: Int?
    let lastJuz: Int?
    let juzs: [Int]?
    let juzChangesWithinSurah: Bool

    let wordCount: Int
    let letterCount: Int

    let ayahs: [Ayah]

    enum CodingKeys: String, CodingKey {
        case id, nameArabic, nameTransliteration, nameEnglish, similarNames, type, numberOfAyahs
        case revelationOrder, revelationExceptions
        case pageStart, pageEnd, numberOfPages, isLessThanOnePage
        case firstJuz, lastJuz, juzs, juzChangesWithinSurah
        case wordCount, letterCount
        case ayahs
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)

        id = try c.decode(Int.self, forKey: .id)
        nameArabic = try c.decode(String.self, forKey: .nameArabic)
        nameTransliteration = try c.decode(String.self, forKey: .nameTransliteration)
        nameEnglish = try c.decode(String.self, forKey: .nameEnglish)
        similarNames = try c.decodeIfPresent([String].self, forKey: .similarNames) ?? []
        type = try c.decode(String.self, forKey: .type)
        numberOfAyahs = try c.decode(Int.self, forKey: .numberOfAyahs)

        revelationOrder = try c.decodeIfPresent(Int.self, forKey: .revelationOrder)
        revelationExceptions = try c.decodeIfPresent(String.self, forKey: .revelationExceptions)

        pageStart = try c.decodeIfPresent(Int.self, forKey: .pageStart)
        pageEnd = try c.decodeIfPresent(Int.self, forKey: .pageEnd)
        numberOfPages = try c.decodeIfPresent(Int.self, forKey: .numberOfPages)
        isLessThanOnePage = try c.decodeIfPresent(Bool.self, forKey: .isLessThanOnePage)

        firstJuz = try c.decodeIfPresent(Int.self, forKey: .firstJuz)
        lastJuz = try c.decodeIfPresent(Int.self, forKey: .lastJuz)
        juzs = try c.decodeIfPresent([Int].self, forKey: .juzs)
        juzChangesWithinSurah = try c.decodeIfPresent(Bool.self, forKey: .juzChangesWithinSurah)
            ?? ((juzs?.count ?? 0) > 1 || (firstJuz != nil && lastJuz != nil && firstJuz != lastJuz))

        let decodedAyahs = try c.decode([Ayah].self, forKey: .ayahs)
        ayahs = decodedAyahs
        // Always the sum of its ayahs, which count by the app's one rule (`Ayah.counts`); the dataset's own
        // surah totals take the ۞ for a word.
        wordCount = decodedAyahs.reduce(0) { $0 + $1.wordCount }
        letterCount = decodedAyahs.reduce(0) { $0 + $1.letterCount }

        idArabic = arabicNumberString(from: id)
    }

    init(
        id: Int,
        idArabic: String,
        nameArabic: String,
        nameTransliteration: String,
        nameEnglish: String,
        similarNames: [String] = [],
        type: String,
        numberOfAyahs: Int,
        revelationOrder: Int? = nil,
        revelationExceptions: String? = nil,
        pageStart: Int? = nil,
        pageEnd: Int? = nil,
        numberOfPages: Int? = nil,
        isLessThanOnePage: Bool? = nil,
        firstJuz: Int? = nil,
        lastJuz: Int? = nil,
        juzs: [Int]? = nil,
        juzChangesWithinSurah: Bool = false,
        ayahs: [Ayah]
    ) {
        self.id = id
        self.idArabic = idArabic
        self.nameArabic = nameArabic
        self.nameTransliteration = nameTransliteration
        self.nameEnglish = nameEnglish
        self.similarNames = similarNames
        self.type = type
        self.numberOfAyahs = numberOfAyahs
        self.revelationOrder = revelationOrder
        self.revelationExceptions = revelationExceptions

        self.pageStart = pageStart
        self.pageEnd = pageEnd
        self.numberOfPages = numberOfPages
        self.isLessThanOnePage = isLessThanOnePage

        self.firstJuz = firstJuz
        self.lastJuz = lastJuz
        self.juzs = juzs
        self.juzChangesWithinSurah = juzChangesWithinSurah

        self.ayahs = ayahs
        self.wordCount = ayahs.reduce(0) { $0 + $1.wordCount }
        self.letterCount = ayahs.reduce(0) { $0 + $1.letterCount }
    }

    var wordCountLabel: String { String(localized: "\(wordCount) Words") }
    var letterCountLabel: String { String(localized: "\(letterCount) Letters") }

    /// The name a reader sees: the Arabic name in an Arabic interface (cleaned the way the surah rows
    /// and the reader's title pill draw it), the transliteration otherwise. Display only: search,
    /// sorting, aliases, stored records and the on-device model keep `nameTransliteration`.
    var displayName: String {
        AppLanguage.isArabicScript ? Self.arabicLabel(nameArabic) : nameTransliteration.shownMarks
    }

    /// An Arabic NAME used as a label: vowel marks follow the clean-Arabic setting, but the letters keep
    /// their dots. Hide Arabic Dots is a way of reading the Quran's text, and a dotless name was unreadable.
    static func arabicLabel(_ name: String) -> String {
        Settings.shared.cleanArabicText ? name.removingArabicDiacriticsAndSigns : name
    }

    /// The meaning drawn under or beside the name ("The Cow"), or nil in an Arabic interface, where the
    /// Arabic name already says it.
    var displayMeaning: String? {
        AppLanguage.isArabicScript ? nil : localizedMeaning.shownMarks
    }

    /// The meaning in the interface's language ("The Cow", "Sapi Betina", "İnek"): one catalog key per
    /// surah, `surah.meaning.<id>`, whose English is `nameEnglish` (2026-11-19, for the left-to-right
    /// languages after English). DISPLAY only: search, the on-device model, the English share cards and
    /// stored records keep `nameEnglish`.
    var localizedMeaning: String {
        guard !AppLanguage.isEnglish else { return nameEnglish }
        return Bundle.main.localizedString(forKey: "surah.meaning.\(id)", value: nameEnglish, table: nil)
    }

    /// `displayName` for a surah known only by its number (a stored record), falling back to the
    /// stored name when the number is out of range. A record keeps the name it was saved under, so one
    /// saved before the names had their marks is still shown with them.
    static func displayName(id: Int, stored: String) -> String {
        if AppLanguage.isArabicScript { return QuranData.shared.surah(id)?.displayName ?? stored }
        return (transliterations.indices.contains(id - 1) ? transliterations[id - 1] : stored).shownMarks
    }

    /// Whether what was typed is part of one of the surah's own names: Latin in any spelling
    /// (`LatinSpelling`), the meaning, or the Arabic.
    func isNamed(_ typed: String) -> Bool {
        let spellings = LatinSpelling.alternatives(of: typed)
        return [nameTransliteration, nameEnglish, localizedMeaning].contains { $0.foldedForLatinSearch.containsAny(of: spellings) }
            || nameArabic.contains(typed)
    }

    /// The Latin names in mushaf order, for a name wanted before the Quran has loaded: quran.qpk's own
    /// `nameTransliteration`, which SurahNamesTests holds this to.
    static let transliterations = [
        "Al-Fātiḥah", "Al-Baqarah", "Āli ʿImrān", "An-Nisāʾ", "Al-Māʾidah", "Al-Anʿām", "Al-Aʿrāf", "Al-Anfāl",
        "At-Tawbah", "Yūnus", "Hūd", "Yūsuf", "Ar-Raʿd", "Ibrāhīm", "Al-Ḥijr", "An-Naḥl", "Al-Isrāʾ", "Al-Kahf",
        "Maryam", "Ṭā-Hā", "Al-Anbiyāʾ", "Al-Ḥajj", "Al-Muʾminūn", "An-Nūr", "Al-Furqān", "Ash-Shuʿarāʾ", "An-Naml",
        "Al-Qaṣaṣ", "Al-ʿAnkabūt", "Ar-Rūm", "Luqmān", "As-Sajdah", "Al-Aḥzāb", "Sabaʾ", "Fāṭir", "Yā-Sīn",
        "Aṣ-Ṣāffāt", "Ṣād", "Az-Zumar", "Ghāfir", "Fuṣṣilat", "Ash-Shūrā", "Az-Zukhruf", "Ad-Dukhān", "Al-Jāthiyah",
        "Al-Aḥqāf", "Muḥammad", "Al-Fatḥ", "Al-Ḥujurāt", "Qāf", "Adh-Dhāriyāt", "Aṭ-Ṭūr", "An-Najm", "Al-Qamar",
        "Ar-Raḥmān", "Al-Wāqiʿah", "Al-Ḥadīd", "Al-Mujādilah", "Al-Ḥashr", "Al-Mumtaḥanah", "Aṣ-Ṣaff", "Al-Jumuʿah",
        "Al-Munāfiqūn", "At-Taghābun", "Aṭ-Ṭalāq", "At-Taḥrīm", "Al-Mulk", "Al-Qalam", "Al-Ḥāqqah", "Al-Maʿārij",
        "Nūḥ", "Al-Jinn", "Al-Muzzammil", "Al-Muddaththir", "Al-Qiyāmah", "Al-Insān", "Al-Mursalāt", "An-Nabaʾ",
        "An-Nāziʿāt", "ʿAbasa", "At-Takwīr", "Al-Infiṭār", "Al-Muṭaffifīn", "Al-Inshiqāq", "Al-Burūj", "Aṭ-Ṭāriq",
        "Al-Aʿlā", "Al-Ghāshiyah", "Al-Fajr", "Al-Balad", "Ash-Shams", "Al-Layl", "Aḍ-Ḍuḥā", "Ash-Sharḥ", "At-Tīn",
        "Al-ʿAlaq", "Al-Qadr", "Al-Bayyinah", "Az-Zalzalah", "Al-ʿĀdiyāt", "Al-Qāriʿah", "At-Takāthur", "Al-ʿAṣr",
        "Al-Humazah", "Al-Fīl", "Quraysh", "Al-Māʿūn", "Al-Kawthar", "Al-Kāfirūn", "An-Naṣr", "Al-Masad",
        "Al-Ikhlāṣ", "Al-Falaq", "An-Nās"
    ]

    var pageCount: Int {
        if let n = numberOfPages, n > 0 { return n }
        if let start = pageStart, let end = pageEnd, end >= start {
            return (end - start) + 1
        }
        return 1
    }

    var pageChangesWithinSurah: Bool {
        pageCount > 1 || Set(ayahs.compactMap(\.page)).count > 1
    }

    var pageOrJuzChangesWithinSurah: Bool {
        pageChangesWithinSurah || juzChangesWithinSurah
    }

    /// How much of the mushaf the surah fills, in twelfths of a page: whole pages plus a quarter, third,
    /// half, two thirds or three quarters (Abu, 2026-10-11). Counted from the 15-line print's lines, and
    /// rounded so the 114 add up to the Quran's 604 pages (`SurahPageLength`).
    var pageLengthTwelfths: Int { SurahPageLength.twelfths(surahID: id) ?? pageCount * 12 }

    /// "2. Al-Baqarah": the one way a surah's number and name stand side by side, in every list, title and menu. They were
    /// written four ways ("2 Al-Baqarah", "2 - Al-Baqarah", "2: Al-Baqarah"; Abu, 2027-01-01: "can we have some
    /// consistency with how we use numbers").
    var numberedName: String { Self.numbered(id, displayName) }

    /// The same for a surah known by its number and a name already chosen (a record, a chart's own list).
    static func numbered(_ id: Int, _ name: String) -> String { "\(id). \(name)".localizedDigits }

    /// "¾ Page", "1 Page", "2⅓ Pages".
    var pageCountLabel: String {
        #if os(iOS)
        SurahPageLength.label(twelfths: pageLengthTwelfths)
        #else
        SurahPageLength.label(twelfths: pageLengthTwelfths, short: true)
        #endif
    }

    /// Hafs's count while the riwayah's text is still loading, never "0 Ayahs".
    func ayahCountLabel(for displayQiraah: String? = nil) -> String {
        let own = displayQiraah == nil ? 0 : numberOfAyahs(for: displayQiraah)
        let count = own > 0 ? own : numberOfAyahs
        return count == 1 ? String(localized: "1 Ayah") : String(localized: "\(count) Ayahs")
    }

    /// Ayah count for the given qiraah (e.g. Baqarah has 286 in Hafs but 285 in Warsh). Use for display and range selection.
    func numberOfAyahs(for displayQiraah: String?) -> Int {
        guard let qIn = displayQiraah, !qIn.isEmpty else { return numberOfAyahs }
        let q = Settings.normalizeLegacyRiwayahTag(qIn)
        guard !q.isEmpty, q != Settings.Riwayah.hafsTag, q != "Hafs" else { return numberOfAyahs }
        let key = "\(id)|\(q)"
        if let cached = QiraahAyahCountCache.count(for: key) { return cached }
        let count = ayahs.filter { $0.existsInQiraah(displayQiraah, surahID: id) }.count
        QiraahAyahCountCache.store(count, for: key)
        return count
    }
}

/// Surah lengths on a grid of quarters and thirds of a page (`Surah.pageLengthTwelfths`).
///
/// Each length is the surah's share of the 15-line mushaf's lines, title and basmala lines included,
/// page by page (pages 1 and 2 have 8 lines, the rest 15), measured on the layout the Hafs printed-mushaf
/// PDF is set on: the same pages `ayah.page` follows. Rounding every surah up would add
/// more than five pages to the Quran, so each takes the grid mark just below or above its exact length,
/// whichever keeps the total error least with all 114 summing to exactly 604.
enum SurahPageLength {
    static func twelfths(surahID: Int) -> Int? {
        pageLengthTwelfths.indices.contains(surahID - 1) ? pageLengthTwelfths[surahID - 1] : nil
    }

    /// "¾ Page", "1 Page", "2⅓ Pages" ("¾ Pg", "2⅓ Pgs" short, for the watch).
    static func label(twelfths: Int, short: Bool = false) -> String {
        if AppLanguage.isArabicScript { return arabicLabel(twelfths: twelfths) }
        let whole = twelfths / 12
        let part: String
        switch twelfths % 12 {
        case 3: part = "¼"
        case 4: part = "⅓"
        case 6: part = "½"
        case 8: part = "⅔"
        case 9: part = "¾"
        default: part = ""
        }
        let amount = whole == 0 && !part.isEmpty ? part : "\(whole)\(part)"
        if twelfths > 12 {
            return short ? String(localized: "\(amount) Pgs") : String(localized: "\(amount) Pages")
        }
        return short ? String(localized: "\(amount) Pg") : String(localized: "\(amount) Page")
    }

    /// The Arabic interface counts pages in words, the way Arabic says a length: "نصف صفحة",
    /// "صفحتان وثلث", "٤٨ صفحة". A fraction glyph glued to Arabic-Indic digits, under one noun for
    /// every count ("٢⅓ صفحة"), read as broken. The same on the watch, where it is no longer.
    private static func arabicLabel(twelfths: Int) -> String {
        let whole = twelfths / 12
        let part = twelfths % 12
        if whole == 0 {
            switch part {
            case 3: return String(localized: "a quarter of a page")
            case 4: return String(localized: "a third of a page")
            case 6: return String(localized: "half a page")
            case 8: return String(localized: "two thirds of a page")
            case 9: return String(localized: "three quarters of a page")
            default: break
            }
        }
        let pages = String(localized: "\(whole) pages")
        switch part {
        case 3: return String(localized: "\(pages) and a quarter")
        case 4: return String(localized: "\(pages) and a third")
        case 6: return String(localized: "\(pages) and a half")
        case 8: return String(localized: "\(pages) and two thirds")
        case 9: return String(localized: "\(pages) and three quarters")
        default: return pages
        }
    }

    // BEGIN GENERATED SURAH PAGE LENGTHS
    /// Each surah's length in twelfths of a page, index = surah id - 1. Generated by
    /// Scripts/build_surah_page_lengths.py from the Hafs PDF's 15-line layout; do not edit by hand.
    static let pageLengthTwelfths: [Int] = [
        12, 576, 324, 352, 260, 276, 312, 120, 252, 162, 168, 162,
        75, 81, 64, 176, 140, 136, 87, 117, 120, 120, 96, 117,
        87, 120, 102, 132, 99, 76, 48, 36, 120, 78, 69, 69,
        84, 63, 108, 117, 72, 75, 81, 36, 42, 54, 48, 52,
        32, 33, 33, 30, 32, 33, 39, 39, 52, 40, 42, 30,
        20, 16, 18, 24, 24, 24, 28, 27, 24, 21, 21, 24,
        18, 21, 15, 21, 20, 18, 18, 12, 12, 9, 16, 12,
        12, 6, 8, 9, 15, 9, 8, 8, 6, 4, 4, 8,
        4, 9, 6, 6, 6, 4, 3, 4, 4, 4, 4, 3,
        4, 4, 4, 3, 4, 4,
    ]
    // END GENERATED SURAH PAGE LENGTHS
}

/// `Surah.numberOfAyahs(for:)` memo (Phase 10.8). The answer depends on the loaded texts (purged when
/// the Quran reloads with or without the riwayat overlays) and on the beta switch (purged from its
/// `didSet`), and on nothing else.
enum QiraahAyahCountCache {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var counts: [String: Int] = [:]

    static func count(for key: String) -> Int? {
        lock.lock(); defer { lock.unlock() }
        return counts[key]
    }

    static func store(_ count: Int, for key: String) {
        lock.lock(); defer { lock.unlock() }
        counts[key] = count
    }

    static func purge() {
        lock.lock(); defer { lock.unlock() }
        counts.removeAll()
    }
}

/// Thread-safe memoization for the diacritic-stripping in `Ayah.textCleanArabic`. The cleaned
/// result is a pure function of the raw Arabic text + the `removeArabicDots` flag, so the same
/// ayah rendered repeatedly (SwiftUI re-evaluations, scrolling) reuses the cached string instead
/// of re-running two O(n) Unicode passes each time. NSCache is thread-safe and self-evicting.
private enum CleanArabicTextCache {
    static let cache: NSCache<NSString, NSString> = {
        let c = NSCache<NSString, NSString>()
        c.countLimit = AppPerformance.cleanArabicCacheLimit
        return c
    }()
}

struct Ayah: Codable, Identifiable, Equatable {
    let id: Int
    let idArabic: String

    let textHafs: String
    let textTransliteration: String
    let textEnglishSaheeh: String
    let textEnglishMustafa: String

    let juz: Int?
    let page: Int?

    let textShubah: String?
    
    let textBuzzi: String?
    let textQunbul: String?
    
    let textWarsh: String?
    let textQaloon: String?

    let textDuri: String?
    let textSusi: String?

    let wordCount: Int
    let letterCount: Int

    enum CodingKeys: String, CodingKey {
        case id
        case textHafs = "textArabic"
        case textTransliteration, textEnglishSaheeh, textEnglishMustafa
        case juz, page
        case textWarsh, textQaloon, textDuri, textBuzzi, textQunbul, textShubah, textSusi
        case wordCount, letterCount
    }

    /// Raw Arabic for the given display qiraah. Nil = Hafs.
    ///
    /// `surahID` is only needed to reach the beta riwayat, whose text lives in a side
    /// table keyed by surah (see `BetaQiraatStore`) rather than in this struct. Callers
    /// that don't pass it still get every bundled riwayah.
    func textArabic(for displayQiraah: String?, surahID: Int? = nil) -> String {
        let raw: String? = {
            guard let qIn = displayQiraah else { return nil }
            let q = Settings.normalizeLegacyRiwayahTag(qIn)
            switch q {
            case Settings.Riwayah.warsh: return textWarsh
            case Settings.Riwayah.qaloon: return textQaloon
            case Settings.Riwayah.duri: return textDuri
            case Settings.Riwayah.buzzi: return textBuzzi
            case Settings.Riwayah.qunbul: return textQunbul
            case Settings.Riwayah.shubah: return textShubah
            case Settings.Riwayah.susi: return textSusi
            default:
                #if os(iOS)
                guard Settings.shared.betaQiraatEnabled, let surahID else { return nil }
                return BetaQiraatStore.shared.text(tag: q, surah: surahID, ayah: id)
                #else
                return nil
                #endif
            }
        }()
        // No trim: every text this returns is stored trimmed. Verified 2026-09-04 over quran.qpk (24,944
        // strings) and qiraat.qpk (43,538), zero with edge whitespace; the beta side table trims at
        // parse (`BetaQiraatStore.load`). This runs per ayah on every index build, sweep and row.
        return raw ?? textHafs
    }
    /// Clean (no diacritics) Arabic for the given display qiraah.
    /// `removeDots` nil follows the app setting; a per-ayah pin (see `AyahDisplayOverride`) and the
    /// off-main page composer pass it explicitly, so neither reads Settings for it.
    func textCleanArabic(for displayQiraah: String?, surahID: Int? = nil, removeDots: Bool? = nil) -> String {
        // `surahID` matters for the 12 BETA riwayat: without it `textArabic` cannot reach the
        // BetaQiraatStore side-table and SILENTLY falls back to Hafs - the search-index-vs-display
        // desync bug (index said 3:65 matched, the reader showed the riwayah's own 3:65 = different
        // words). Every caller that has the surah must pass it.
        let raw = textArabic(for: displayQiraah, surahID: surahID)
        let removeDots = removeDots ?? Settings.shared.removeArabicDots
        let key = ((removeDots ? "D1:" : "D0:") + raw) as NSString
        if let cached = CleanArabicTextCache.cache.object(forKey: key) {
            return cached as String
        }
        let base = raw.removingArabicDiacriticsAndSigns
        let result = removeDots ? base.removingArabicDots : base
        CleanArabicTextCache.cache.setObject(result as NSString, forKey: key)
        return result
    }

    /// The vocalized text with its dots removed when Hide Dots is on: the skeleton, still carrying
    /// every harakah.
    ///
    /// This is the half of Hide Dots that was missing (2026-09-11). `removingArabicDots` ran in
    /// exactly one place, inside `textCleanArabic`, so the option could only ever take effect while
    /// Hide Tashkeel was ALSO on - switch on Hide Dots by itself and the reader did not change by a
    /// pixel. The settings screen hid the contradiction rather than fixing it, by rendering the Hide
    /// Dots row only while Hide Tashkeel was on and force-clearing it whenever Hide Tashkeel went
    /// off, so the inert state was simply unreachable. Both halves belong to one bug: the switch now
    /// stands on its own in the UI, and here is where it earns that.
    ///
    /// Dots without vowels is a real reading, not a curiosity: the vowel marks were added to the
    /// mushaf BEFORE the consonant pointing was universal, so a dotless text that keeps its harakat
    /// is a stage the script genuinely passed through.
    ///
    /// Cached in the same NSCache as the clean text, under its own key prefix, because this now runs
    /// per ayah on every row of the list reader.
    private func vocalized(_ raw: String, removeDots: Bool?) -> String {
        guard removeDots ?? Settings.shared.removeArabicDots else { return raw }
        let key = ("V1:" + raw) as NSString
        if let cached = CleanArabicTextCache.cache.object(forKey: key) {
            return cached as String
        }
        let result = raw.removingArabicDots
        CleanArabicTextCache.cache.setObject(result as NSString, forKey: key)
        return result
    }

    /// True if this ayah exists as its own verse in the given qiraah. In Hafs every ayah exists; in Warsh/Qaloon/etc. some Hafs ayahs are merged, so we only show ayahs that have qiraah-specific text (e.g. Baqarah has 286 in Hafs but 285 in Warsh).
    func existsInQiraah(_ displayQiraah: String?, surahID: Int? = nil) -> Bool {
        guard let qIn = displayQiraah, !qIn.isEmpty, qIn != "Hafs" else {
            return !textHafs.isEmpty
        }
        let q = Settings.normalizeLegacyRiwayahTag(qIn)
        switch q {
        case Settings.Riwayah.hafsTag: return !textHafs.isEmpty
        case Settings.Riwayah.warsh: return textWarsh != nil
        case Settings.Riwayah.qaloon: return textQaloon != nil
        case Settings.Riwayah.duri: return textDuri != nil
        case Settings.Riwayah.buzzi: return textBuzzi != nil
        case Settings.Riwayah.qunbul: return textQunbul != nil
        case Settings.Riwayah.shubah: return textShubah != nil
        case Settings.Riwayah.susi: return textSusi != nil
        default:
            #if os(iOS)
            // Beta riwayat merge/split ayahs like the bundled ones do; without a surah
            // to look in, assume it exists (callers that have one get the real answer).
            guard Settings.shared.betaQiraatEnabled, Settings.Riwayah.isBeta(q) else { return true }
            guard let surahID else { return true }
            return BetaQiraatStore.shared.text(tag: q, surah: surahID, ayah: id) != nil
            #else
            return true
            #endif
        }
    }

    /// Current riwayah's Arabic (uses Settings.displayQiraahForArabic). Used for display, search, share.
    var textArabic: String { textArabic(for: Settings.shared.displayQiraahForArabic) }
    var textCleanArabic: String { textCleanArabic(for: Settings.shared.displayQiraahForArabic) }

    /// Clean Bismillah (no diacritics). Shown for Fatiha 1 when the riwayah’s first ayah is ta'awwudh.
    static let bismillahCleanArabic = "بسم الله الرحمن الرحيم"

    /// Whether a RAW (vocalized, dotted) ayah text opens with the ta'awwudh: the one case where
    /// clean mode shows al-Fatihah's 1:1 as the basmala. Tested with the signs stripped and never on
    /// a dotless or cleaned display string.
    static func opensWithTaawwudh(_ raw: String) -> Bool {
        let stripped = raw.removingArabicDiacriticsAndSigns.trimmingCharacters(in: .whitespacesAndNewlines)
        return stripped.hasPrefix("أعوذ") || stripped.hasPrefix("اعوذ")
    }

    /// The basmalah a surah opens with, in the riwayah on screen, from the Quran the app ships.
    static var openingBasmalah: String {
        QuranData.shared.ayah(surah: 1, ayah: 1)?
            .openingBasmalah(qiraah: Settings.shared.displayQiraahForArabic ?? "") ?? ""
    }

    /// Asked of al-Fatihah 1:1: that ayah, vocalized, where the riwayah numbers the basmalah as 1:1,
    /// and the Hafs text where it does not. The Madani, Basri and Shami counts open with al-hamd, and
    /// reading 1:1 blindly put "الحمد لله رب العالمين" above every surah in Warsh, Qalun and the rest
    /// (2026-12-15).
    /// - Parameter qiraah: The riwayah's tag; "" for Hafs.
    func openingBasmalah(qiraah: String) -> String {
        let own = textArabic(for: qiraah.isEmpty ? nil : qiraah, surahID: 1)
            .removingArabicDiacriticsAndSigns.trimmingCharacters(in: .whitespacesAndNewlines)
        return displayArabicText(surahId: 1, clean: false, qiraahOverride: own.hasPrefix("بسم") ? qiraah : "")
    }

    /// Arabic to show in UI. For Fatiha ayah 1 with clean mode, if the ayah doesn’t start with بسم (e.g. ta'awwudh), shows Bismillah instead.
    /// - Parameter qiraahOverride: When non-nil, use this qiraah instead of Settings (e.g. comparison mode). Use "" for Hafs.
    /// - Parameter removeDots: Whether the dots go, with or without `clean`. Nil follows the app setting.
    /// - Parameter waslSign: Which hamzat al-wasl notation shows (WaslSigns.swift). Nil follows the
    ///   setting, resolved for this riwayah; the off-main page composer passes its snapshot.
    func displayArabicText(surahId: Int, clean: Bool, removeDots: Bool? = nil, qiraahOverride: String? = nil,
                           waslSign: Settings.WaslSignStyle? = nil) -> String {
        let qiraah: String? = if let override = qiraahOverride {
            (override.isEmpty || override == "Hafs") ? nil : override
        } else {
            Settings.shared.displayQiraahForArabic
        }
        // Clean/no-dots applies to EVERY riwayah, not just Hafs: the transforms are pure string
        // maps (all 20 texts ship fully vocalized; the skeleton is derived at render time), and
        // stripping tashkeel + signs is exactly what exposes the shared Uthmani rasm across qiraat.
        let text = if qiraah == nil {
            clean ? textCleanArabic(for: qiraah, removeDots: removeDots)
                  : vocalized(waslShaped(textArabic(for: qiraah, surahID: surahId), qiraah: nil, surahId: surahId, style: waslSign),
                              removeDots: removeDots)
        } else if clean {
            textCleanArabic(for: qiraah, surahID: surahId, removeDots: removeDots)
        } else {
            // The riwayah texts keep U+0652, the small circle on a letter that is written and not
            // read (كَفَرُواْ, أُوْلَٰٓئِكَ), exactly as the Hafs text above does and as every page prints
            // it. It used to be filtered out here, a leftover from when these texts typed every
            // sukoon with that code; since Scripts/sukoon.py (2026-09-16) the code means the same
            // in all twenty texts, about 3,985 times in each, and in a riwayah it can be the whole
            // reading (Qunbul's وَلَاْ أَدۡرَىٰكُم at 10:16, Ibn Amir's فَخَرۡاْجُ at 23:72).
            vocalized(waslShaped(textArabic(for: qiraah, surahID: surahId), qiraah: qiraah, surahId: surahId, style: waslSign),
                      removeDots: removeDots)
        }
        // Al-Fatihah 1:1 in clean mode: only a ta'awwudh gives way to the basmala, tested on the RAW
        // text with the signs stripped (the composer's own check). "Does not start with بسم" also
        // caught every riwayah whose 1:1 is al-hamd (Warsh, the Madani, Basri and Shami counts),
        // which lost its first ayah to a second basmala, and the dotless "ٮسم" under Hide Dots.
        if surahId == 1 && id == 1 && clean {
            if Self.opensWithTaawwudh(textArabic(for: qiraah, surahID: surahId)) {
                return (removeDots ?? Settings.shared.removeArabicDots)
                    ? Self.bismillahCleanArabic.removingArabicDots : Self.bismillahCleanArabic
            }
        }
        return text
    }

    /// The RAW text: fully vocalized and dotted whatever Hide Dots says. What tajweed painting, the
    /// word-by-word packs, the riwayah word cards and every token alignment address: they key on
    /// letters, and a dotless ٮ is no longer the qalqalah ب. (`displayArabicText(clean: false)`
    /// follows Hide Dots since 2026-09-11, so it stopped meaning "raw" for the callers that used it so.)
    func rawArabicText(surahId: Int, qiraahOverride: String? = nil) -> String {
        displayArabicText(surahId: surahId, clean: false, removeDots: false, qiraahOverride: qiraahOverride, waslSign: .print)
    }

    /// The hamzat al-wasl notation the reader asked for (`Settings.WaslSignStyle`), applied to one
    /// ayah's vocalized text from the engine's per-word codes (WaslSigns.swift). Nothing is derived
    /// here: the codes say which alef changes and what it carries. Hide Tashkeel never reaches this
    /// (the stripped text has neither notation), and `rawArabicText` pins `.print`.
    private func waslShaped(_ raw: String, qiraah: String?, surahId: Int, style: Settings.WaslSignStyle?) -> String {
        let style = style ?? Settings.shared.waslSign(for: qiraah)
        guard style != .print,
              let codes = WaslSignStore.shared.codes(qiraah: qiraah, surah: surahId, ayah: id, style: style) else { return raw }
        let key = ("W:" + codes + "|" + raw) as NSString
        if let cached = CleanArabicTextCache.cache.object(forKey: key) { return cached as String }
        let result = WaslSignTransform.apply(raw, codes: codes)
        CleanArabicTextCache.cache.setObject(result as NSString, forKey: key)
        return result
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(Int.self, forKey: .id)
        textHafs = try c.decode(String.self, forKey: .textHafs)
        textTransliteration = try c.decode(String.self, forKey: .textTransliteration)
        textEnglishSaheeh = try c.decode(String.self, forKey: .textEnglishSaheeh)
        textEnglishMustafa = try c.decode(String.self, forKey: .textEnglishMustafa)
        juz = try c.decodeIfPresent(Int.self, forKey: .juz)
        page = try c.decodeIfPresent(Int.self, forKey: .page)
        textWarsh = try c.decodeIfPresent(String.self, forKey: .textWarsh)
        textQaloon = try c.decodeIfPresent(String.self, forKey: .textQaloon)
        textDuri = try c.decodeIfPresent(String.self, forKey: .textDuri)
        textBuzzi = try c.decodeIfPresent(String.self, forKey: .textBuzzi)
        textQunbul = try c.decodeIfPresent(String.self, forKey: .textQunbul)
        textShubah = try c.decodeIfPresent(String.self, forKey: .textShubah)
        textSusi = try c.decodeIfPresent(String.self, forKey: .textSusi)
        idArabic = arabicNumberString(from: id)
        let counted = Ayah.counts(
            words: (try? c.decodeIfPresent(Int.self, forKey: .wordCount)) ?? textHafs.split(separator: " ").filter { !$0.isEmpty }.count,
            letters: (try? c.decodeIfPresent(Int.self, forKey: .letterCount)) ?? textHafs.unicodeScalars.filter {
                ($0.value >= 0x0621 && $0.value <= 0x063A) || ($0.value >= 0x0641 && $0.value <= 0x064A) || $0.value == 0x0671
            }.count,
            in: textHafs)
        wordCount = counted.words
        letterCount = counted.letters
    }

    /// An ayah's words and letters as the app counts them everywhere, from the dataset's own two counts.
    /// The words are the ones read, so the ۞ that opens a quarter of a hizb is not one: the dataset took
    /// it for a word, 199 times, and gave the Quran 77,629 words for its 77,430. The letters are the 28 as
    /// they are written, so the hamza that stands on the line (ء, 2,783 times) is left out, as the Letters
    /// in the Quran page leaves it out: 322,604, not 325,387. One rule here, so a surah's facts, a juz's
    /// facts, Quran Stats, Your Stats and the Letters page cannot disagree (they did until 2026-12-22).
    static func counts(words: Int, letters: Int, in text: String) -> (words: Int, letters: Int) {
        var ornaments = 0, hamzas = 0
        var previous: UInt8 = 0
        // ۞ is DB 9E and ء is D8 A1 in UTF-8; a lead byte is never a continuation, so no other pair matches.
        for byte in text.utf8 {
            if previous == 0xDB, byte == 0x9E { ornaments += 1 } else if previous == 0xD8, byte == 0xA1 { hamzas += 1 }
            previous = byte
        }
        return (max(words - ornaments, 0), max(letters - hamzas, 0))
    }

    init(id: Int, idArabic: String, textHafs: String, textTransliteration: String, textEnglishSaheeh: String, textEnglishMustafa: String, juz: Int? = nil, page: Int? = nil, textWarsh: String?, textQaloon: String?, textDuri: String?, textBuzzi: String?, textQunbul: String?, textShubah: String?, textSusi: String?) {
        self.id = id
        self.idArabic = idArabic
        self.textHafs = textHafs
        self.textTransliteration = textTransliteration
        self.textEnglishSaheeh = textEnglishSaheeh
        self.textEnglishMustafa = textEnglishMustafa
        self.juz = juz
        self.page = page
        self.textWarsh = textWarsh
        self.textQaloon = textQaloon
        self.textDuri = textDuri
        self.textBuzzi = textBuzzi
        self.textQunbul = textQunbul
        self.textShubah = textShubah
        self.textSusi = textSusi
        let counted = Ayah.counts(
            words: textHafs.split(separator: " ").filter { !$0.isEmpty }.count,
            letters: textHafs.unicodeScalars.filter {
                ($0.value >= 0x0621 && $0.value <= 0x063A) || ($0.value >= 0x0641 && $0.value <= 0x064A) || $0.value == 0x0671
            }.count,
            in: textHafs)
        self.wordCount = counted.words
        self.letterCount = counted.letters
    }

    // (A `displayArabic(qiraah:clean:)` convenience used to live here. Deleted: it had no callers,
    // and with no `surahID` it could never serve beta-riwayat text - the silent-Hafs-fallback trap.
    // Use `displayArabicText(surahId:clean:qiraahOverride:)`.)
}

/// Where a face begins each glyph of a word. A glyph is drawn in the colour of its FIRST character only
/// (CoreText keeps a ligature across colour-only attribute runs), so any colour on a later character of
/// a ligature never shows: the painter reads this to put the colour where it can (see
/// `TajweedStore.tinyMeemPaintRanges` and `paintWholeGlyphs`). Shaped once per word and face.
enum FontGlyphs {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var cache: [String: [Int]] = [:]
    /// The Quran has about 18,000 distinct word forms; past this the cache just starts over.
    private static let capacity = 40_000

    /// The UTF-16 offsets in `word` where `fontName` starts a glyph, ascending. A face that does not
    /// load answers every offset, so nothing counts as shared and the paint is left as it is.
    static func starts(word: String, fontName: String) -> [Int] {
        let key = fontName + "|" + word
        lock.lock()
        if let hit = cache[key] { lock.unlock(); return hit }
        lock.unlock()

        let length = word.utf16.count
        var starts: [Int]
        if let font = QuranFontCache.font(name: fontName, size: 40) {
            var found = Set<Int>()
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: word, attributes: [.font: font]))
            for run in (CTLineGetGlyphRuns(line) as? [CTRun]) ?? [] {
                let count = CTRunGetGlyphCount(run)
                var indices = [CFIndex](repeating: 0, count: count)
                CTRunGetStringIndices(run, CFRange(location: 0, length: count), &indices)
                indices.forEach { found.insert(Int($0)) }
            }
            starts = found.sorted()
            if starts.first != 0 { starts.insert(0, at: 0) }
        } else {
            starts = Array(0..<length)
        }
        lock.lock()
        if cache.count >= capacity { cache.removeAll(keepingCapacity: true) }
        cache[key] = starts
        lock.unlock()
        return starts
    }

    /// Where a glyph's first character is plain (`painted` false) and every painted character inside it
    /// has the same colour, the whole glyph takes that colour, so the rule shows on the glyph that carries
    /// it. A glyph whose first character has a colour of its own, or that carries two, can show only one
    /// and keeps the first. Words split on spaces; only a word with a plain character before a painted
    /// one is shaped at all. A colour `staysOnItsLetters` names is never spread.
    static func colourWholeGlyphs(_ attributed: NSMutableAttributedString, painted: [Bool], fontName: String,
                                  staysOnItsLetters: (AnyObject) -> Bool = { _ in false }) {
        let text = attributed.string as NSString
        let length = text.length
        guard painted.count == length else { return }
        var wordStart = 0
        for end in 0...length where end == length || text.character(at: end) == 0x20 {
            defer { wordStart = end + 1 }
            guard end - wordStart > 1 else { continue }
            var sawPlain = false, plainThenPainted = false
            for i in wordStart..<end {
                if !painted[i] { sawPlain = true } else if sawPlain { plainThenPainted = true; break }
            }
            guard plainThenPainted else { continue }
            let glyphStarts = starts(word: text.substring(with: NSRange(location: wordStart, length: end - wordStart)),
                                     fontName: fontName)
            for (k, start) in glyphStarts.enumerated() {
                let glyphStart = wordStart + start
                let glyphEnd = wordStart + (k + 1 < glyphStarts.count ? glyphStarts[k + 1] : end - wordStart)
                guard glyphEnd - glyphStart > 1, !painted[glyphStart] else { continue }
                var colour: AnyObject?
                var mixed = false
                for i in (glyphStart + 1)..<glyphEnd where painted[i] {
                    guard let here = attributed.attribute(.foregroundColor, at: i, effectiveRange: nil) as AnyObject? else { continue }
                    if let colour, !colour.isEqual(here) { mixed = true; break }
                    colour = here
                }
                if let colour, !mixed, !staysOnItsLetters(colour) {
                    attributed.addAttribute(.foregroundColor, value: colour,
                                            range: NSRange(location: glyphStart, length: glyphEnd - glyphStart))
                }
            }
        }
    }

    /// The sajdah overline (U+06E4, on the 26 words that call for the prostration) is drawn plain. The
    /// face bakes most of those words, line included, into ONE glyph, and a glyph takes one colour, so a
    /// coloured word drew a coloured line: خَرُّواْ heavy blue end to end, ٱسۡجُدۡ grey (Abu, 2026-10-28:
    /// "just dont make the line colored ... keep it for now"). The glyph carrying the line goes plain; a
    /// letter the face leaves outside it (the وَ of وَٱسۡجُدُواْ) keeps its colour.
    static func plainSajdahLine(_ attributed: NSMutableAttributedString, fontName: String, plain: AnyObject) {
        let text = attributed.string as NSString
        let length = text.length
        var wordStart = 0
        for end in 0...length where end == length || text.character(at: end) == 0x20 {
            defer { wordStart = end + 1 }
            let lines = (wordStart..<end).filter { text.character(at: $0) == 0x06E4 }
            guard !lines.isEmpty else { continue }
            let glyphStarts = starts(word: text.substring(with: NSRange(location: wordStart, length: end - wordStart)),
                                     fontName: fontName)
            for line in lines {
                let offset = line - wordStart
                let start = glyphStarts.last { $0 <= offset } ?? offset
                let next = glyphStarts.first { $0 > offset } ?? (end - wordStart)
                attributed.addAttribute(.foregroundColor, value: plain,
                                        range: NSRange(location: wordStart + start, length: next - start))
            }
        }
    }

    /// ٱلۡأٓخِرَةِ: the madd of a laam alif's أٓ is on its alif alone (Abu, 2026-12-24: "how the whole thing is
    /// gold"). The two faces of the King Fahd Complex draw three letters there, as in ءَا: the laam, a hamza with its
    /// fatha on the أ, and the alif on the madd sign (`Scripts/patch_word_ligature_colors.py` and
    /// `Scripts/patch_warsh_joined_letters.py`), so the أ goes back to plain. In every other face the أ and its
    /// alif are one glyph, which keeps the color.
    static func plainMaddSeatHamza(_ attributed: NSMutableAttributedString, fontName: String, plain: AnyObject) {
        guard Settings.isHafsUthmaniFontName(fontName) || fontName == Settings.warshUthmaniFontName else { return }
        let text = attributed.string as NSString
        for i in 0..<max(text.length - 1, 0) where text.character(at: i) == 0x0623 && text.character(at: i + 1) == 0x0653 {
            attributed.addAttribute(.foregroundColor, value: plain, range: NSRange(location: i, length: 1))
        }
    }

    /// For each small iqlab meem (ۢ U+06E2, ۭ U+06ED) of `word`, by its UTF-16 offset, the offset of the
    /// first character of the glyph that draws it: itself when the meem is a glyph of its own.
    static func tinyMeemGlyphStarts(word: String, fontName: String) -> [Int: Int] {
        let units = Array(word.utf16)
        let meems = units.indices.filter { units[$0] == 0x06E2 || units[$0] == 0x06ED }
        guard !meems.isEmpty else { return [:] }
        let glyphStarts = starts(word: word, fontName: fontName)
        var result: [Int: Int] = [:]
        for meem in meems {
            // The glyph holding the meem is the one that starts last at or before it.
            result[meem] = glyphStarts.last { $0 <= meem } ?? meem
        }
        return result
    }
}

final class TajweedStore {
    static let shared = TajweedStore()
    /// A second painter whose snapshot sees EVERY category, for the legend's rule examples
    /// (`exampleText`): a rule hidden in the reader still shows what it colors. Its caches are its own,
    /// so the reader's paints never see its all-visible signature.
    static let legendExamples = TajweedStore(allCategoriesVisible: true)
    /// See `legendExamples`.
    private let allCategoriesVisible: Bool
    private static let fatha = UnicodeScalar(0x064E)!
    private static let damma = UnicodeScalar(0x064F)!
    private static let fathatayn = UnicodeScalar(0x064B)!
    private static let dammatayn = UnicodeScalar(0x064C)!
    private static let kasra = UnicodeScalar(0x0650)!
    private static let kasratayn = UnicodeScalar(0x064D)!
    private static let specialFathatayn = UnicodeScalar(0x0657)!
    private static let specialDammatayn = UnicodeScalar(0x065E)!
    private static let specialKasratayn = UnicodeScalar(0x0656)!
    private static let sukoon = UnicodeScalar(0x0652)!
    private static let sukoonUthmani = UnicodeScalar(0x06E1)!
    private static let shadda = UnicodeScalar(0x0651)!
    private static let bareHamza = UnicodeScalar(0x0621)!
    private static let daggerAlif = UnicodeScalar(0x0670)!
    private static let hamzaAbove = UnicodeScalar(0x0654)!
    private static let hamzaBelow = UnicodeScalar(0x0655)!
    private static let maddah = UnicodeScalar(0x0653)!
    private static let hamzatWasl = UnicodeScalar(0x0671)!
    private static let highHamza = UnicodeScalar(0x0674)!
    private static let smallHighUprightRectangularZero = UnicodeScalar(0x06E0)!
    private static let smallWaw = UnicodeScalar(0x06E5)!
    private static let smallYeh = UnicodeScalar(0x06E6)!
    /// Small high yeh (ۧ), e.g. ٱلنَّبِيِّـۧنَ - another miniature natural-madd mark, treated like smallYeh.
    private static let smallHighYeh = UnicodeScalar(0x06E7)!
    private static let smallHighNoon = UnicodeScalar(0x06E8)!
    private static let tatweel = UnicodeScalar(0x0640)!
    private static let smallHighMeem = UnicodeScalar(0x06E2)!
    private static let smallLowMeem = UnicodeScalar(0x06ED)!
    /// Small high seen (ۜ): the ص under it is read as seen (يَبۡصُۜطُ 2:245, بَصۜۡطَةٗ 7:69).
    private static let smallHighSeen = UnicodeScalar(0x06DC)!

    /// Words from `madd_muttasil_analysis.json` `proper_words`. Each is written with a superscript madd
    /// letter (dagger-alif ٰ / small-waw ۥ / small-yeh ۦ) carrying a maddah and immediately followed by a
    /// hamzah inside the same written word - which normally reads as madd muttaṣil - but here that specific
    /// sequence is recited as madd munfaṣil ḥukmī (a يا/ها particle joined to a following hamzah). Only that
    /// superscript-carrier sequence is reclassified; any genuine madd muttaṣil elsewhere in the same word
    /// (e.g. لَآءِ in هَٰٓؤُلَآءِ, a real alif) is left untouched. Stored NFC-normalized so the exact-word
    /// match is independent of combining-mark order.
    static let hukmiMunfasilProperWords: Set<String> = Set([
        "يَٰٓأَيُّهَا", "هَٰٓؤُلَآءِ", "يَٰٓأَهۡلَ", "يَٰٓأَبَتِ", "يَٰٓأُوْلِي",
        "يَٰٓـَٔادَمُ", "هَٰٓأَنتُمۡ", "أَهَٰٓؤُلَآءِ", "يَٰٓأَبَانَا", "هَٰٓؤُلَآءِۚ",
        "يَٰٓإِبۡرَٰهِيمُ", "يَٰٓأَبَانَآ", "يَٰٓإِبۡلِيسُ", "وَيَٰٓـَٔادَمُ", "يَٰٓأَرۡضُ",
        "يَٰٓأَسَفَىٰ", "وَهَٰٓؤُلَآءِ", "يَٰٓأُخۡتَ", "يَٰٓإِبۡرَٰهِيمُۖ", "يَٰٓأَيُّهَ",
        "يَٰٓأَيَّتُهَا",
    ].map { $0.precomposedStringWithCanonicalMapping })

    /// Higher value wins when painting overlapping UTF-16 units.
    private enum PaintPriority {
        static let tafkhim = 1
        static let droppedLetter = 2
        static let lamShamsiyah = 3
        static let qalqalah = 4
        static let idghamBiGhunnahLight = 5
        static let idghamBiGhunnahHeavy = 6
        static let ikhfaa = 7
        static let iqlaab = 8
        static let idghamBilaGhunnah = 9
        static let generalGhunnah = 10
        static let finalRaaTafkhim = 52
        static let tinyMeemIqlaab = 51
        static let maddNatural2 = 12
        /// Miniature madd scalars (U+06E5, U+06E6, U+0670) use same category as natural madd; slightly higher priority than letter-body natural madd.
        static let maddNatural2MiniatureScalars = 13
        static let maddAaridLisSukoon = 17
        static let maddNecessary6 = 18
        static let maddSeparated = 19
        static let maddConnected = 20
        static let explicitMaddConnected = 21
        static let explicitMaddSeparated = 22
        static let explicitMaddNecessary = 23
        static let hamzatWaslSilent = 50
    }

    /// Boxes the `AttributedString` value so it can live in an `NSCache` (which requires class types).
    private final class AttributedStringBox {
        let value: AttributedString
        init(_ value: AttributedString) { self.value = value }
    }

    /// Self-evicting (and thread-safe) tajweed attributed-string cache. Replaces a plain dict whose only
    /// eviction was a full `removeAll` once it crossed the limit - a cliff that wiped the entire cache
    /// mid-scroll on long surahs (Baqarah), forcing the expensive projection+painting to re-run. `NSCache`
    /// drops just the coldest entries at `countLimit` and also evicts automatically under memory pressure.
    /// The final per-ayah paint ops, cached under the SAME key as the styled string. They carry
    /// the rule categories, which is what the word-meaning card's "rules in this word" list reads -
    /// the colors alone couldn't say WHICH rule painted a letter.
    private final class PaintOpsBox {
        let ops: [PaintOp]
        init(_ ops: [PaintOp]) { self.ops = ops }
    }
    private let opsCache: NSCache<NSString, PaintOpsBox> = {
        let c = NSCache<NSString, PaintOpsBox>()
        c.countLimit = 128
        return c
    }()

    private let attributedCache: NSCache<NSString, AttributedStringBox> = {
        let c = NSCache<NSString, AttributedStringBox>()
        c.countLimit = AppPerformance.tajweedAttributedCacheLimit
        return c
    }()
    /// The category visibility every paint reads, snapshotted from Settings at the start of each
    /// `attributedText` call (Phase 5 step 1). The paint is a pure function of (text, snapshot), so
    /// it runs on the prewarm queues as well as on main; a toggle that lands mid-paint is caught by
    /// the end-of-paint signature check, which then refuses to cache that result.
    private var visibleCategories: Set<TajweedLegendCategory> = []
    private let visibilityLock = NSLock()
    private let settings = Settings.shared

    private func isVisible(_ category: TajweedLegendCategory) -> Bool {
        visibilityLock.lock(); defer { visibilityLock.unlock() }
        return visibleCategories.contains(category)
    }

    /// The snapshot's signature: one "1"/"0" per category, then "#" and the reader's custom rule
    /// colors (`TajweedColorOverrides`). The paint ops and the painted strings both bake the colors
    /// in, so a recolored rule has to miss both caches the way a hidden one does.
    private func snapshotVisibility() -> String {
        if allCategoriesVisible {
            let signature = Self.allVisibleSignature()
            visibilityLock.lock()
            visibleCategories = Set(TajweedLegendCategory.allCases)
            visibilityLock.unlock()
            return signature
        }
        // The memoized signature carries the same 17 flags (Phase 10.3): read it once instead of the
        // 17 toggles per ayah per paint (and per row lookup on main).
        let signature = settings.tajweedCategoryVisibilitySignature
        let visible = settings.tajweedVisibleCategories(fromSignature: signature)
        visibilityLock.lock()
        visibleCategories = visible
        visibilityLock.unlock()
        return signature
    }


    private struct PaintOp {
        let range: NSRange
        let priority: Int
        let category: TajweedLegendCategory
        let color: Color?
        /// The rule's own name when it is painted in another rule's color (`TajweedRuleAlias`).
        let alias: TajweedRuleAlias?

        init(range: NSRange, priority: Int, category: TajweedLegendCategory, color: Color? = nil,
             alias: TajweedRuleAlias? = nil) {
            self.range = range
            self.priority = priority
            self.category = category
            self.color = color
            self.alias = alias
        }
    }

    private static let bareTashkeelScalars: Set<UInt32> = [
        0x064B, 0x064C, 0x064D, 0x064E, 0x064F, 0x0650,
        0x0651, 0x0652, 0x0653, 0x0656, 0x0657, 0x065E, 0x0670,
        0x06E1, 0x06E5, 0x06E6
    ]

    private init(allCategoriesVisible: Bool = false) {
        self.allCategoriesVisible = allCategoriesVisible
    }

    /// The signature of a snapshot with every category visible (`legendExamples`): the same shape as
    /// the Settings one, so the custom colors still key the caches.
    private static func allVisibleSignature() -> String {
        String(repeating: "1", count: TajweedLegendCategory.allCases.count) + "#" + TajweedColorOverrides.shared.signature
    }

    /// Stable fingerprint so cache invalidates when verse text changes (qiraah, data updates).
    private static func stableTextDigest(_ string: String) -> UInt64 {
        var hash: UInt64 = 1469598103934665603
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1099511628211
        }
        return hash
    }

    private func paintCacheKey(
        surah: Int, ayah: Int, text: String, requestedDisplayText: String?,
        cleanDisplayText: Bool, beginnerSpacing: Bool, removeArabicDots: Bool, visibilitySignature: String,
        waslSign: Settings.WaslSignStyle = .print
    ) -> NSString {
        let requestedDisplayDigest = requestedDisplayText.map(Self.stableTextDigest) ?? 0
        // The face too: where a colour can go depends on which characters the face draws as one glyph
        // (`tinyMeemPaintRanges`, `paintWholeGlyphs`).
        return "\(surah):\(ayah):\(Self.stableTextDigest(text)):\(requestedDisplayDigest):\(cleanDisplayText ? 1 : 0):\(beginnerSpacing ? 1 : 0):\(removeArabicDots ? 1 : 0):\(waslSign.rawValue):\(visibilitySignature):\(drawingFontName)" as NSString
    }

    /// What the caches know about one ayah's paint, for a row that must not paint in its body.
    enum CachedPaint {
        case painted(AttributedString)
        /// A finished paint that coloured nothing (`attributedText` returned nil).
        case nothing
    }

    /// Keys whose settled paint coloured nothing, so `cachedAttributedText` can answer `.nothing`
    /// instead of sending such an ayah through `paintOffMain` on every render.
    private let unpaintedKeys: NSCache<NSString, NSNumber> = {
        let cache = NSCache<NSString, NSNumber>()
        cache.countLimit = 2000
        return cache
    }()
    /// Keys with a `paintOffMain` task in flight. Main-only.
    private var inFlightPaintKeys = Set<String>()

    /// A cache-only lookup with the same inputs as `attributedText`: `.painted` or `.nothing` when the
    /// paint has run, nil when it has not. Nil is the row's cue to call `paintOffMain`.
    func cachedAttributedText(
        surah: Int,
        ayah: Int,
        text: String,
        displayText requestedDisplayText: String? = nil,
        cleanDisplayText: Bool = false,
        beginnerSpacing: Bool = false,
        removeArabicDots: Bool? = nil,
        waslSign: Settings.WaslSignStyle? = nil
    ) -> CachedPaint? {
        // Hide Dots stands on its own (2026-09-11): it never waits for Hide Tashkeel.
        let shouldRemoveArabicDots = removeArabicDots ?? settings.removeArabicDots
        let shouldWaslSign = waslSign ?? settings.waslSign(for: nil)
        let cacheKey = paintCacheKey(
            surah: surah, ayah: ayah, text: text, requestedDisplayText: requestedDisplayText,
            cleanDisplayText: cleanDisplayText, beginnerSpacing: beginnerSpacing,
            removeArabicDots: shouldRemoveArabicDots, visibilitySignature: snapshotVisibility(), waslSign: shouldWaslSign
        )
        if let cached = attributedCache.object(forKey: cacheKey) { return .painted(cached.value) }
        if unpaintedKeys.object(forKey: cacheKey) != nil { return .nothing }
        return nil
    }

    /// Paints one ayah on a user-initiated task (the paint is pure and the caches are `NSCache`s) and
    /// calls `completion` on main once the caches hold the result, one flight per key. For a row that
    /// scrolled in ahead of `SurahView.prewarmTajweed`: it renders plain this frame and coloured on
    /// the next, instead of running the cluster analysis in its body.
    @MainActor
    func paintOffMain(
        surah: Int,
        ayah: Int,
        text: String,
        displayText requestedDisplayText: String? = nil,
        cleanDisplayText: Bool = false,
        beginnerSpacing: Bool = false,
        removeArabicDots: Bool? = nil,
        waslSign: Settings.WaslSignStyle? = nil,
        completion: @escaping @MainActor () -> Void
    ) {
        // Hide Dots stands on its own (2026-09-11): it never waits for Hide Tashkeel.
        let shouldRemoveArabicDots = removeArabicDots ?? settings.removeArabicDots
        let shouldWaslSign = waslSign ?? settings.waslSign(for: nil)
        let cacheKey = paintCacheKey(
            surah: surah, ayah: ayah, text: text, requestedDisplayText: requestedDisplayText,
            cleanDisplayText: cleanDisplayText, beginnerSpacing: beginnerSpacing,
            removeArabicDots: shouldRemoveArabicDots, visibilitySignature: snapshotVisibility(), waslSign: shouldWaslSign
        ) as String
        guard !inFlightPaintKeys.contains(cacheKey) else { return }
        inFlightPaintKeys.insert(cacheKey)
        #if DEBUG
        if RenderCounter.enabled { NSLog("TAJWEED PAINT off-main %d:%d", surah, ayah) }
        #endif
        Task.detached(priority: .userInitiated) { [self] in
            _ = self.attributedText(
                surah: surah, ayah: ayah, text: text, displayText: requestedDisplayText,
                cleanDisplayText: cleanDisplayText, beginnerSpacing: beginnerSpacing,
                removeArabicDots: shouldRemoveArabicDots, waslSign: shouldWaslSign
            )
            await MainActor.run {
                self.inFlightPaintKeys.remove(cacheKey)
                completion()
            }
        }
    }

    func attributedText(
        surah: Int,
        ayah: Int,
        text: String,
        displayText requestedDisplayText: String? = nil,
        cleanDisplayText: Bool = false,
        beginnerSpacing: Bool = false,
        removeArabicDots: Bool? = nil,
        waslSign: Settings.WaslSignStyle? = nil
    ) -> AttributedString? {
        // The visibility is PART of the key now: toggling a legend category used to wipe all 1,800
        // entries; now it just misses, and toggling back finds the old entries still there.
        let visibilitySignature = snapshotVisibility()

        // Hide Dots stands on its own (2026-09-11): it never waits for Hide Tashkeel.
        let shouldRemoveArabicDots = removeArabicDots ?? settings.removeArabicDots
        let shouldWaslSign = waslSign ?? settings.waslSign(for: nil)

        // Key the cache on the INPUTS, not on the projected `displayText`. `displayText` is a pure function of
        // (text, requestedDisplayText, cleanDisplayText, beginnerSpacing, shouldRemoveArabicDots), so keying on
        // those is equivalent - but it lets a cache HIT skip `tajweedProjection` (a full per-scalar pass)
        // entirely. Previously the projection ran on every call just to build the key, even on hits, which is
        // the per-scroll-render cost. (surah/ayah are in the key because they change the painting, not the text.)
        let cacheKey = paintCacheKey(
            surah: surah, ayah: ayah, text: text, requestedDisplayText: requestedDisplayText,
            cleanDisplayText: cleanDisplayText, beginnerSpacing: beginnerSpacing,
            removeArabicDots: shouldRemoveArabicDots, visibilitySignature: visibilitySignature, waslSign: shouldWaslSign
        )
        if let cached = attributedCache.object(forKey: cacheKey) {
            return cached.value
        }
        return paint(
            surah: surah, ayah: ayah, text: text, requestedDisplayText: requestedDisplayText,
            cleanDisplayText: cleanDisplayText, beginnerSpacing: beginnerSpacing,
            removeArabicDots: shouldRemoveArabicDots, waslSign: shouldWaslSign, cacheKey: cacheKey, visibilitySignature: visibilitySignature
        ).string
    }

    /// One ayah with ONE rule's letters in that rule's color and every other letter plain: the legend's
    /// example block (Abu, 2026-11-01: "give an example in more detail using Arabic font and
    /// everything"). Only `legendExamples` answers (its snapshot sees every category, so a rule hidden
    /// in the reader still shows its example); the shared painter returns nil. The RAW text is painted,
    /// without the reader's projections, so the caller shows `text` exactly as passed. The ops come
    /// from the same pipeline as the reader's colors, so an example never shows a letter the reader
    /// would not color. Nil when the engine paints nothing of `category` in this ayah.
    func exampleText(surah: Int, ayah: Int, text: String, category: TajweedLegendCategory) -> AttributedString? {
        guard allCategoriesVisible, !text.isEmpty else { return nil }
        let signature = snapshotVisibility()
        let cacheKey = paintCacheKey(
            surah: surah, ayah: ayah, text: text, requestedDisplayText: nil,
            cleanDisplayText: false, beginnerSpacing: false, removeArabicDots: false,
            visibilitySignature: signature
        )
        // The finished example by (ayah, rule): the legend's cards build every example on each body
        // pass, and the glyph pass below is not free. The signature in the key carries the custom colors.
        let exampleKey = "\(cacheKey)|example:\(category.rawValue)" as NSString
        if let cached = exampleCache.object(forKey: exampleKey) { return cached.value }
        let painted = buildExampleText(surah: surah, ayah: ayah, text: text, category: category,
                                       cacheKey: cacheKey, signature: signature)
        if let painted { exampleCache.setObject(AttributedStringBox(painted), forKey: exampleKey) }
        return painted
    }

    /// `exampleText` and `phraseText` by key (the legend's eighteen Hafs ayahs and some forty phrases).
    private let exampleCache: NSCache<NSString, AttributedStringBox> = {
        let cache = NSCache<NSString, AttributedStringBox>()
        cache.countLimit = 260
        return cache
    }()

    private func buildExampleText(surah: Int, ayah: Int, text: String, category: TajweedLegendCategory,
                                  cacheKey: NSString, signature: String) -> AttributedString? {
        let ops: [PaintOp]
        if let cached = opsCache.object(forKey: cacheKey) {
            ops = cached.ops
        } else {
            ops = paint(
                surah: surah, ayah: ayah, text: text, requestedDisplayText: nil,
                cleanDisplayText: false, beginnerSpacing: false, removeArabicDots: false,
                cacheKey: cacheKey, visibilitySignature: signature
            ).ops
        }
        // An op's `category` is the color's category: a rule painted in another rule's color by
        // design (`TajweedRuleAlias`) is part of that color's example, as it is in the reader.
        let mine = ops.filter { $0.category == category }
        guard !mine.isEmpty else { return nil }

        let attributed = NSMutableAttributedString(string: text)
        let length = attributed.length
        attributed.addAttribute(.foregroundColor, value: platformLabelColor(), range: NSRange(location: 0, length: length))
        let skip = Self.utf16IndicesOfWaqfOrnaments(in: text)
        var priorities = [Int](repeating: 0, count: length)
        let color = platformTajweedColor(category.color)
        for op in mine {
            let upper = min(op.range.location + op.range.length, length)
            guard op.range.location >= 0, op.range.location < upper else { continue }
            for index in op.range.location..<upper where !skip.contains(index) {
                priorities[index] = 1
                attributed.addAttribute(.foregroundColor, value: color, range: NSRange(location: index, length: 1))
            }
        }
        guard priorities.contains(1) else { return nil }
        paintWholeGlyphs(attributed, painted: priorities.map { $0 > 0 }, fontName: drawingFontName)
        FontGlyphs.plainSajdahLine(attributed, fontName: drawingFontName, plain: platformLabelColor())
        return AttributedString(attributed)
    }

    /// A few words of an ayah, the whitespace tokens `first...last`, painted in `categories` (each in its
    /// own color, resolved as the reader resolves them) with the pause signs left off: the legend's short
    /// examples (`TajweedPhraseExample`; Abu, 2026-12-09: "make sure theyre basic and simple examples").
    /// The whole ayah is painted and then cut, so a phrase shows exactly the colors it has in the reader.
    /// An empty `categories` returns the phrase unpainted (the laam before a moon letter). Nil when the
    /// tokens are not there, or none of `categories` is painted inside them. Only `legendExamples` answers.
    func phraseText(surah: Int, ayah: Int, text: String, first: Int, last: Int,
                    categories: [TajweedLegendCategory]) -> AttributedString? {
        guard allCategoriesVisible, !text.isEmpty, first >= 0, last >= first else { return nil }
        let signature = snapshotVisibility()
        let cacheKey = paintCacheKey(
            surah: surah, ayah: ayah, text: text, requestedDisplayText: nil,
            cleanDisplayText: false, beginnerSpacing: false, removeArabicDots: false,
            visibilitySignature: signature
        )
        let phraseKey = "\(cacheKey)|phrase:\(first)-\(last):\(categories.map(\.rawValue).joined(separator: ","))" as NSString
        if let cached = exampleCache.object(forKey: phraseKey) { return cached.value }

        let ns = text as NSString
        var tokens: [NSRange] = []
        var tokenStart: Int?
        for index in 0...ns.length {
            let isSpace = index == ns.length || CharacterSet.whitespacesAndNewlines.contains(UnicodeScalar(ns.character(at: index)) ?? " ")
            if isSpace, let start = tokenStart {
                tokens.append(NSRange(location: start, length: index - start))
                tokenStart = nil
            } else if !isSpace, tokenStart == nil {
                tokenStart = index
            }
        }
        guard last < tokens.count else { return nil }
        let phrase = NSRange(location: tokens[first].location, length: NSMaxRange(tokens[last]) - tokens[first].location)

        let ops: [PaintOp]
        if let cached = opsCache.object(forKey: cacheKey) {
            ops = cached.ops
        } else {
            ops = paint(
                surah: surah, ayah: ayah, text: text, requestedDisplayText: nil,
                cleanDisplayText: false, beginnerSpacing: false, removeArabicDots: false,
                cacheKey: cacheKey, visibilitySignature: signature
            ).ops
        }
        let wanted = Set(categories)
        let attributed = NSMutableAttributedString(string: text)
        let length = attributed.length
        attributed.addAttribute(.foregroundColor, value: platformLabelColor(), range: NSRange(location: 0, length: length))
        let skip = Self.utf16IndicesOfWaqfOrnaments(in: text)
        // Every op, so a letter two rules claim shows the one the reader shows; only the wanted ones color.
        var winner = [(priority: Int, category: TajweedLegendCategory)?](repeating: nil, count: length)
        let ordered = ops.enumerated().sorted {
            $0.element.priority == $1.element.priority ? $0.offset < $1.offset : $0.element.priority < $1.element.priority
        }
        for (_, op) in ordered {
            let hit = NSIntersectionRange(op.range, phrase)
            guard hit.length > 0 else { continue }
            for index in hit.location..<min(NSMaxRange(hit), length) {
                if let current = winner[index], op.priority < current.priority { continue }
                winner[index] = (op.priority, op.category)
            }
        }
        var priorities = [Int](repeating: 0, count: length)
        for index in phrase.location..<min(NSMaxRange(phrase), length) where !skip.contains(index) {
            guard let category = winner[index]?.category, wanted.contains(category) else { continue }
            priorities[index] = 1
            attributed.addAttribute(.foregroundColor, value: platformTajweedColor(category.color),
                                    range: NSRange(location: index, length: 1))
        }
        if !categories.isEmpty, !priorities.contains(1) { return nil }
        paintWholeGlyphs(attributed, painted: priorities.map { $0 > 0 }, fontName: drawingFontName)

        let cut = NSMutableAttributedString(attributedString: attributed.attributedSubstring(from: phrase))
        // The pause signs belong to the ayah, not to a few words of it.
        let cutText = cut.string as NSString
        for index in stride(from: cutText.length - 1, through: 0, by: -1) {
            let unit = cutText.character(at: index)
            if (0x06D6...0x06DB).contains(unit) || unit == 0x06DE || unit == 0x06E9 {
                cut.deleteCharacters(in: NSRange(location: index, length: 1))
            }
        }
        let result = AttributedString(cut)
        exampleCache.setObject(AttributedStringBox(result), forKey: phraseKey)
        return result
    }

    /// One paint on an established cache miss: the styled string (nil when nothing was coloured) and
    /// the ops that made it. Both land in their caches when the visibility held throughout.
    private func paint(
        surah: Int,
        ayah: Int,
        text: String,
        requestedDisplayText: String?,
        cleanDisplayText: Bool,
        beginnerSpacing: Bool,
        removeArabicDots shouldRemoveArabicDots: Bool,
        waslSign: Settings.WaslSignStyle = .print,
        cacheKey: NSString,
        visibilitySignature: String
    ) -> (string: AttributedString?, ops: [PaintOp]) {
        // The hamzat al-wasl codes for THIS ayah of the Hafs text (this painter is Hafs-only): nil
        // under Follow the Print and Saad, where the raw text already is the display text, and under
        // Hide Tashkeel, which strips both notations.
        let waslCodes = cleanDisplayText ? nil : WaslSignStore.shared.codes(qiraah: nil, surah: surah, ayah: ayah, style: waslSign)
        // Only now run the expensive projection + painting.
        let projection = (requestedDisplayText != nil || cleanDisplayText || beginnerSpacing || shouldRemoveArabicDots || waslCodes != nil)
            ? tajweedProjection(
                from: text,
                requestedDisplayText: requestedDisplayText,
                cleanDisplayText: cleanDisplayText,
                beginnerSpacing: beginnerSpacing,
                removeArabicDots: shouldRemoveArabicDots,
                waslCodes: waslCodes
            )
            : nil
        let displayText = projection?.displayText ?? text

        guard !text.isEmpty else { return (nil, []) }
        // Only the category bits: a custom color's hex after the "#" may well carry a "1".
        guard visibilitySignature.prefix(TajweedLegendCategory.allCases.count).contains("1") else { return (nil, []) }

        // Use NSAttributedString for UTF-16 painting. Per-code-unit Swift `Range(NSRange,in: String)` often
        // fails inside Arabic grapheme clusters, so `AttributedString.Index(..., within:)` skipped all colors.
        let attributed = NSMutableAttributedString(string: displayText)
        let fullRange = NSRange(location: 0, length: attributed.length)
        attributed.addAttribute(.foregroundColor, value: platformLabelColor(), range: fullRange)

        let utf16Count = attributed.length
        var priorityPerUTF16 = [Int](repeating: 0, count: utf16Count)

        var ops: [PaintOp] = []
        let clusters = characterClusters(in: text)
        let muqattaatProtectedIndices = muqattaatProtectedClusterIndices(surah: surah, ayah: ayah, clusters: clusters)

        if isVisible(.tafkhim) {
            for index in clusters.indices where shouldUseHeavyColor(clusters: clusters, index: index) {
                appendTafkhimPaintOps(clusters: clusters, index: index, into: &ops)
            }
        }

        if isVisible(.droppedLetter) {
            for index in clusters.indices where hasStandardSukoon(clusters[index]) {
                let cluster = clusters[index]
                guard let base = cluster.primaryArabicLetter, isArabicLetterBase(base) else { continue }
                if TajweedRules.qalqalahLetters.contains(base), isVisible(.qalqalah) {
                    continue
                }
                if shouldUseHeavyColor(clusters: clusters, index: index) {
                    continue
                }
                ops.append(PaintOp(range: nsRange(for: cluster), priority: PaintPriority.droppedLetter, category: .droppedLetter))
            }
        }

        if isVisible(.lamShamsiyah) {
            for index in clusters.indices where isLamShamsiyah(clusters: clusters, index: index) {
                ops.append(PaintOp(range: nsRange(for: clusters[index]), priority: PaintPriority.lamShamsiyah, category: .lamShamsiyah))
            }
        }

        if isVisible(.qalqalah) {
            let verseFinalQalqalahIndex = indexOfVerseFinalQalqalahCluster(clusters: clusters)
            for idx in clusters.indices {
                let cluster = clusters[idx]
                guard let base = cluster.primaryArabicLetter, TajweedRules.qalqalahLetters.contains(base) else { continue }
                // If the qalqalah letter itself carries maddah, treat it as madd-driven instead of qalqalah.
                guard !hasMaddah(cluster) else { continue }
                let uthmaniHere = hasUthmaniSukoon(cluster)
                let splitUthmani = !uthmaniHere && idx + 1 < clusters.count
                    && clusterIsOnlyUthmaniSukoonMark(clusters[idx + 1])
                if uthmaniHere || hasStandardSukoon(cluster) {
                    // Letter + the specific diacritic scalar only (no NSUnionRange).
                    appendQalqalahClusterPaintOps(clusters: clusters, index: idx, priority: PaintPriority.qalqalah, into: &ops)
                    continue
                }
                if splitUthmani {
                    // Sukoon is in the next cluster - emit letter here, sukoon scalar there.
                    let letterRange = primaryArabicLetterScalarRange(in: cluster) ?? nsRange(for: cluster)
                    ops.append(PaintOp(range: letterRange, priority: PaintPriority.qalqalah, category: .qalqalah))
                    if let sRange = scalarRange(in: clusters[idx + 1], scalar: Self.sukoonUthmani) {
                        ops.append(PaintOp(range: sRange, priority: PaintPriority.qalqalah, category: .qalqalah))
                    }
                    continue
                }
                guard verseFinalQalqalahIndex == idx else { continue }
                // Verse-final: the letter, and its shaddah where it has one (وَتَبَّ, 111:1). The doubling is what
                // makes a stop on it the strongest bounce, so the mark that says "doubled" wears the color with
                // its letter (Abu, 2026-12-29: "For qalqalah Akbar color the shaddah too").
                let letterRange = primaryArabicLetterScalarRange(in: cluster) ?? nsRange(for: cluster)
                ops.append(PaintOp(range: letterRange, priority: PaintPriority.qalqalah, category: .qalqalah))
                if let doubled = scalarRange(in: cluster, scalar: Self.shadda) {
                    ops.append(PaintOp(range: doubled, priority: PaintPriority.qalqalah, category: .qalqalah))
                }
            }
        }

        let _ = wordClusterRanges(clusters: clusters)

        appendNuunMeemGhunnahHeuristicPaintOps(text: text, into: &ops)

        collectMaddAndWaslPaintOps(surah: surah, ayah: ayah, text: text, clusters: clusters, into: &ops)
        appendBareConsonantSilentPaintOps(clusters: clusters, muqattaatProtectedIndices: muqattaatProtectedIndices, into: &ops)
        appendMuqattaatBareRaaTafkhimPaintOps(clusters: clusters, protectedIndices: muqattaatProtectedIndices, into: &ops)
        appendMuqattaatMaddLazimPaintOps(clusters: clusters, protectedIndices: muqattaatProtectedIndices, into: &ops)
        ops = filteredMuqattaatPaintOps(ops, clusters: clusters, protectedIndices: muqattaatProtectedIndices)
        // The seat of a hamza is no long vowel, nor part of the letter it is written on: it wears no color.
        if let seat = daggerAlifUnderAStillHamza(in: text) {
            ops.removeAll { $0.range == NSRange(location: seat, length: 1) }
        }
        // A category toggled while this paint ran: the ops mix two visibilities. Return them (this
        // frame) but cache nothing; the next call snapshots afresh and paints the settled set.
        let settled = tajweedVisibilitySignature() == visibilitySignature
        if settled { opsCache.setObject(PaintOpsBox(ops), forKey: cacheKey) }

        let rawWaqfUTF16Skip = Self.utf16IndicesOfWaqfOrnaments(in: text)
        let waqfUTF16Skip = Self.utf16IndicesOfWaqfOrnaments(in: displayText)
        let orderedOps = ops.enumerated().sorted {
            if $0.element.priority == $1.element.priority { return $0.offset < $1.offset }
            return $0.element.priority < $1.element.priority
        }
        for (_, op) in orderedOps {
            let targetIndices = projectedPaintIndices(for: op.range, projection: projection, rawWaqfUTF16Skip: rawWaqfUTF16Skip)
            // The colour resolves once per op, not once per code unit (Phase 10.8): `op.category.color`
            // takes the overrides lock, builds a `Color` and bridges it to `UIColor` each time, and this
            // ran per unit of every painted ayah on every prewarm. Consecutive accepted units take one
            // `addAttribute`: an attribute over a run is the same attributed string as one per unit.
            var color: AnyObject?
            var runStart = -1
            var runEnd = -1
            for i in targetIndices {
                guard i >= 0, i < utf16Count else { continue }
                if waqfUTF16Skip.contains(i) { continue }
                guard op.priority >= priorityPerUTF16[i] else { continue }
                priorityPerUTF16[i] = op.priority
                if runStart >= 0, i == runEnd + 1 {
                    runEnd = i
                    continue
                }
                if runStart >= 0, let color {
                    attributed.addAttribute(.foregroundColor, value: color,
                                            range: NSRange(location: runStart, length: runEnd - runStart + 1))
                }
                if color == nil { color = platformTajweedColor(op.color ?? op.category.color) }
                runStart = i
                runEnd = i
            }
            if runStart >= 0, let color {
                attributed.addAttribute(.foregroundColor, value: color,
                                        range: NSRange(location: runStart, length: runEnd - runStart + 1))
            }
        }

        let anyPainted = priorityPerUTF16.contains { $0 > 0 }
        guard anyPainted else {
            if settled { unpaintedKeys.setObject(NSNumber(value: true), forKey: cacheKey) }
            return (nil, ops)
        }
        paintWholeGlyphs(attributed, painted: priorityPerUTF16.map { $0 > 0 }, fontName: drawingFontName)
        FontGlyphs.plainSajdahLine(attributed, fontName: drawingFontName, plain: platformLabelColor())

        let result = AttributedString(attributed)
        if settled { attributedCache.setObject(AttributedStringBox(result), forKey: cacheKey) }
        return (result, ops)
    }

    /// The visible tajweed rules whose painted range touches `wordRange` of the RAW ayah text,
    /// in legend order. Runs the same pipeline as `attributedText` (and warms the same caches),
    /// so the list always agrees with the colors on screen. Empty when tajweed can't paint here.
    func ruleCategories(surah: Int, ayah: Int, text: String, wordRange: NSRange) -> [TajweedLegendCategory] {
        var seen = Set<TajweedLegendCategory>()
        return wordRules(surah: surah, ayah: ayah, text: text, wordRange: wordRange)
            .map(\.category)
            .filter { seen.insert($0).inserted }
    }

    /// The same rules as `ruleCategories`, each under its own name: a rule painted in another
    /// rule's color by design (`TajweedRuleAlias`) is listed as itself, in the color it is painted.
    func wordRules(surah: Int, ayah: Int, text: String, wordRange: NSRange) -> [TajweedWordRule] {
        let winners = wordRuleWinners(surah: surah, ayah: ayah, text: text, wordRange: wordRange)
        let present = Set(winners.compactMap { $0 })
        let legendOrder = Dictionary(uniqueKeysWithValues: TajweedLegendCategory.allCases.enumerated().map { ($1, $0) })
        return present.sorted {
            let (a, b) = (legendOrder[$0.category] ?? 0, legendOrder[$1.category] ?? 0)
            return a != b ? a < b : $0.id < $1.id
        }
    }

    /// The letters of the word each of its rules is painted on (Abu, 2026-11-29: "say which letter has the
    /// tajweed rule"): every letter, its marks included, holding a character the rule wins, in the word's
    /// order. A tatweel that only carries a mark (the dagger alif of ٱلرَّحۡمَـٰنِ) belongs to the letter
    /// before it, and the pause signs are left off.
    func wordRuleLetters(surah: Int, ayah: Int, text: String, wordRange: NSRange) -> [TajweedWordRule: [TajweedRuleLetter]] {
        let winners = wordRuleWinners(surah: surah, ayah: ayah, text: text, wordRange: wordRange)
        guard !winners.isEmpty else { return [:] }
        let word = (text as NSString).substring(with: wordRange)
        // The word's letters as (text, first utf16 slot), a tatweel-led grapheme folded into the letter before.
        var units: [(text: String, start: Int)] = []
        var offset = 0
        for character in word {
            if character.unicodeScalars.first?.value == 0x0640, let last = units.popLast() {
                units.append((last.text + String(character), last.start))
            } else {
                units.append((String(character), offset))
            }
            offset += character.utf16.count
        }
        var out: [TajweedWordRule: [TajweedRuleLetter]] = [:]
        for unit in units {
            var shown = String.UnicodeScalarView()
            var painted: [TajweedWordRule: Set<Int>] = [:]
            var slot = unit.start
            for scalar in unit.text.unicodeScalars {
                defer { slot += scalar.utf16.count }
                let v = scalar.value
                if v == 0x0640, slot < winners.count, let rule = winners[slot], rule.category == .maddConnected {
                    // The small waaw the face draws on this tatweel (17:7).
                    out[rule, default: []].append(TajweedRuleLetter(text: Self.drawnSmallWaaw, painted: [0, 1]))
                }
                // Pause signs and the tatweel are not part of the letter.
                if (0x06D6...0x06DB).contains(v) || v == 0x06DE || v == 0x06E9 || v == 0x0640 { continue }
                if slot < winners.count, let rule = winners[slot] {
                    painted[rule, default: []].insert(shown.count)
                }
                shown.append(scalar)
            }
            guard !shown.isEmpty else { continue }
            let letterText = String(shown)
            for (rule, indices) in painted where out[rule]?.contains(where: { $0.text == letterText }) != true {
                out[rule, default: []].append(TajweedRuleLetter(text: letterText, painted: indices))
            }
        }
        return out
    }

    /// The word letter by letter, each letter with the rules painted on it, for the word card's walkthrough
    /// (`TajweedWordSteps`). `painted` false (tajweed colors off): the letters only, no rules.
    func wordSteps(surah: Int, ayah: Int, text: String, wordRange: NSRange, painted: Bool) -> TajweedWordSteps {
        let ns = text as NSString
        guard wordRange.location >= 0, wordRange.length > 0, NSMaxRange(wordRange) <= ns.length else {
            return TajweedWordSteps(word: "", letters: [], painters: [], rules: [])
        }
        let word = ns.substring(with: wordRange)
        var painters = painted
            ? wordRuleWinners(surah: surah, ayah: ayah, text: text, wordRange: wordRange)
            : []
        if painters.count != wordRange.length { painters = Array(repeating: nil, count: wordRange.length) }
        let legendOrder = Dictionary(uniqueKeysWithValues: TajweedLegendCategory.allCases.enumerated().map { ($1, $0) })
        func ordered(_ rules: Set<TajweedWordRule>) -> [TajweedWordRule] {
            rules.sorted {
                let (a, b) = (legendOrder[$0.category] ?? 0, legendOrder[$1.category] ?? 0)
                return a != b ? a < b : $0.id < $1.id
            }
        }

        var units: [(text: String, start: Int, end: Int, base: Character)] = []
        var offset = 0
        for character in word {
            let length = character.utf16.count
            defer { offset += length }
            guard let first = character.unicodeScalars.first else { continue }
            let value = first.value
            if value == 0x06DE || value == 0x06E9 || first.properties.isWhitespace { continue }
            let shown = String(String.UnicodeScalarView(character.unicodeScalars.filter {
                !(0x06D6...0x06DB).contains($0.value)
            }))
            // A tatweel carrying a mark, a small waaw or yaa: part of the letter before.
            if value == 0x0640 || value == 0x06E5 || value == 0x06E6, let last = units.popLast() {
                units.append((last.text + shown, last.start, offset + length, last.base))
                continue
            }
            guard !shown.isEmpty else { continue }
            units.append((shown, offset, offset + length, Character(first)))
        }
        let letters = units.enumerated().map { index, unit in
            let rules = Set((unit.start..<unit.end).compactMap { painters.indices.contains($0) ? painters[$0] : nil })
            return TajweedWordSteps.Letter(id: index, text: unit.text, range: unit.start..<unit.end,
                                           base: unit.base, rules: ordered(rules))
        }
        return TajweedWordSteps(word: word, letters: letters, painters: painters,
                                rules: ordered(Set(painters.compactMap { $0 })))
    }

    /// Who paints each utf16 character of `wordRange` (nil: nothing), resolved exactly as
    /// `attributedText` paints.
    private func wordRuleWinners(surah: Int, ayah: Int, text: String, wordRange: NSRange) -> [TajweedWordRule?] {
        guard wordRange.location >= 0, wordRange.length > 0 else { return [] }
        // Hide Dots pinned off in the key: the ops are computed on the raw text whatever the display
        // does (keyed on the setting, a reader with dots hidden stored them under another key and
        // this lookup never found them).
        let visibilitySignature = snapshotVisibility()
        let cacheKey = paintCacheKey(
            surah: surah, ayah: ayah, text: text, requestedDisplayText: nil, cleanDisplayText: false,
            beginnerSpacing: false, removeArabicDots: false, visibilitySignature: visibilitySignature
        )
        // The ops cache holds 128 ayahs, the attributed cache many more, and an `NSCache` may let go of
        // an entry it was just handed: so a miss here repaints and reads the ops straight off that
        // paint, never off the cache a second time. (Until 2026-10-11 a miss asked `attributedText`,
        // which answered from the still-cached string and never rebuilt the ops, so the word card
        // listed no rules for every other ayah past the 128th; the 2026-10-12 rerun then caught one
        // ayah in 6,236 whose fresh ops the cache had already dropped before the read-back.)
        let ops: [PaintOp]
        if let box = opsCache.object(forKey: cacheKey) {
            ops = box.ops
        } else {
            ops = paint(
                surah: surah, ayah: ayah, text: text, requestedDisplayText: nil, cleanDisplayText: false,
                beginnerSpacing: false, removeArabicDots: false, cacheKey: cacheKey,
                visibilitySignature: visibilitySignature
            ).ops
        }

        // Only the rule that actually WINS a character is listed - resolved exactly the way
        // `attributedText` paints (ascending priority, later op wins a tie), so a letter two rules
        // both claim (the bare wasl alef of ٱللَّهِ, which the dropped-letter pass also marks before
        // the wasl rule outpaints it) reports only the color the reader sees.
        var winner = [(priority: Int, rule: TajweedWordRule)?](repeating: nil, count: wordRange.length)
        let ordered = ops.enumerated().sorted {
            if $0.element.priority == $1.element.priority { return $0.offset < $1.offset }
            return $0.element.priority < $1.element.priority
        }
        for (_, op) in ordered {
            let hit = NSIntersectionRange(op.range, wordRange)
            guard hit.length > 0 else { continue }
            for i in hit.location ..< hit.location + hit.length {
                let slot = i - wordRange.location
                if let current = winner[slot], op.priority < current.priority { continue }
                winner[slot] = (op.priority, TajweedWordRule(category: op.category, alias: op.alias))
            }
        }
        return winner.map { $0?.rule }
    }

    /// Who paints each utf16 character of a word read one way or the other: kept going into what follows,
    /// or stopped on there (Abu, 2026-12-21: "make the tajweed colors apply like if we keep going if we
    /// stop"). The reader's own paint of the passage as it is then read, never a second set of rules: a
    /// stop ends the passage at the word, which is how the paint already reads an ayah's last word, and an
    /// ayah's last word kept going is given the word that opens the next ayah.
    ///
    /// `startingHere`: the word opens the reading too, so nothing before it reaches it. The laam of ٱللَّهِ
    /// is light after بِسۡمِ and heavy when the reading starts on it.
    func wordPainters(surah: Int, ayah: Int, text: String, wordRange: NSRange, stopping: Bool,
                      startingHere: Bool = false) -> [TajweedWordRule?] {
        guard let read = wordAsRead(surah: surah, ayah: ayah, text: text, wordRange: wordRange,
                                    stopping: stopping, startingHere: startingHere) else { return [] }
        return wordRuleWinners(surah: surah, ayah: read.ayah, text: read.text, wordRange: read.range)
    }

    /// Why each of those colors is there (`ruleCauses`), read the same way.
    func wordCauses(surah: Int, ayah: Int, text: String, wordRange: NSRange, stopping: Bool,
                    startingHere: Bool = false) -> [TajweedWordRule: TajweedRuleCause] {
        guard let read = wordAsRead(surah: surah, ayah: ayah, text: text, wordRange: wordRange,
                                    stopping: stopping, startingHere: startingHere) else { return [:] }
        return ruleCauses(surah: surah, ayah: read.ayah, text: read.text, wordRange: read.range)
    }

    /// The passage a word is read in: from the ayah's start, or from the word, up to a stop on it or on into
    /// what follows.
    private func wordAsRead(surah: Int, ayah: Int, text: String, wordRange: NSRange, stopping: Bool,
                            startingHere: Bool) -> (ayah: Int, text: String, range: NSRange)? {
        let whole = text as NSString
        let end = NSMaxRange(wordRange)
        guard wordRange.location >= 0, wordRange.length > 0, end <= whole.length else { return nil }
        let start = startingHere ? wordRange.location : 0
        var passage = whole.substring(with: NSRange(location: start, length: end - start))
        if !stopping {
            let rest = whole.substring(from: end)
            passage += rest.contains(where: \.isLetter) ? rest : " " + firstWord(ofAyahAfter: surah, ayah).text
        }
        // The letters that open a surah are known by their ayah and stand first in it: a passage that starts
        // further in has none, and its first word is not one of them.
        return (start > 0 ? 0 : ayah, passage, NSRange(location: wordRange.location - start, length: wordRange.length))
    }

    /// The word a reader goes on to, and what stands between it and the word before.
    struct NextWord: Equatable {
        enum Place { case sameAyah, nextAyah, basmalah, nextSurah }
        let text: String
        let place: Place
    }

    /// The word a reader goes on to from the place `end` of an ayah: the next one in it, or the first of what
    /// follows the ayah.
    func wordReadInto(surah: Int, ayah: Int, text: String, from end: Int) -> NextWord {
        let whole = text as NSString
        if end <= whole.length, let word = Self.firstWord(in: whole.substring(from: end)) {
            return NextWord(text: word, place: .sameAyah)
        }
        return firstWord(ofAyahAfter: surah, ayah)
    }

    /// The next ayah's first word, or the basmalah that opens the next surah (Abu, 2026-12-22: "for end of an
    /// ayah should we do next ayah? End of Surah do bismillah?"). At-Tawbah has none, so al-Anfaal is read into
    /// its first word.
    private func firstWord(ofAyahAfter surah: Int, _ ayah: Int) -> NextWord {
        func opening(_ surah: Int, _ ayah: Int) -> String? {
            QuranData.shared.ayah(surah: surah, ayah: ayah)
                .flatMap { Self.firstWord(in: $0.rawArabicText(surahId: surah, qiraahOverride: "")) }
        }
        if let word = opening(surah, ayah + 1) { return NextWord(text: word, place: .nextAyah) }
        if surah == 8, let word = opening(9, 1) { return NextWord(text: word, place: .nextSurah) }
        return NextWord(text: "بِسۡمِ", place: .basmalah)
    }

    /// The first word that is read: 199 ayahs open on the ۞ of a quarter hizb, which stands as a word alone.
    private static func firstWord(in text: String) -> String? {
        text.split(whereSeparator: \.isWhitespace).first { $0.contains(where: \.isLetter) }.map(String.init)
    }

    /// A word on its own in the colors of `painters`, one for each of its utf16 characters, drawn as the
    /// reader draws them (`paint`): the pause signs plain, a rule on a character inside a joined glyph shown
    /// on the glyph, the sajdah line plain. `fontName` is the face it will be set in.
    func paintedWord(_ word: String, painters: [TajweedWordRule?], fontName: String) -> AttributedString {
        let attributed = NSMutableAttributedString(string: word, attributes: [.foregroundColor: platformLabelColor()])
        guard painters.count == attributed.length else { return AttributedString(word) }
        let ornaments = Self.utf16IndicesOfWaqfOrnaments(in: word)
        var painted = Array(repeating: false, count: painters.count)
        for (index, rule) in painters.enumerated() where !ornaments.contains(index) {
            guard let rule else { continue }
            painted[index] = true
            attributed.addAttribute(.foregroundColor, value: platformTajweedColor(rule.color),
                                    range: NSRange(location: index, length: 1))
        }
        paintWholeGlyphs(attributed, painted: painted, fontName: fontName)
        FontGlyphs.plainSajdahLine(attributed, fontName: fontName, plain: platformLabelColor())
        return AttributedString(attributed)
    }

    /// Why each rule painted on the word is there (Abu, 2026-12-09: "mention what makes the rule happen like
    /// if yarmaloon and whatnot and if I tap on it it explains it"): the letter the rule wears and the letter
    /// that sets it off, found from the first character each rule wins (`wordRuleWinners`, the same answer
    /// as the colors), so a reason is never given for a rule the reader does not color. A rule this cannot
    /// explain is left out, and the card lists it without a reason.
    func ruleCauses(surah: Int, ayah: Int, text: String, wordRange: NSRange) -> [TajweedWordRule: TajweedRuleCause] {
        let winners = wordRuleWinners(surah: surah, ayah: ayah, text: text, wordRange: wordRange)
        guard !winners.isEmpty else { return [:] }
        let units = noteUnits(in: text)
        guard !units.isEmpty else { return [:] }

        func isTanween(_ unit: NoteUnit) -> Bool {
            if unit.has(Self.fathatayn, Self.dammatayn, Self.kasratayn,
                        Self.specialFathatayn, Self.specialDammatayn, Self.specialKasratayn) { return true }
            // A noon with no vowel turns into a meem itself (مِنۢ); one with a vowel carries a tanween (عَوَانُۢ).
            return (unit.base != "ن" || unit.isVowelled) && unit.has(Self.noteSmallHighMeem, Self.noteSmallLowMeem)
        }
        /// Sounded while reading on (the reading notes' test): not under the silent sign, and not the
        /// alif or alif maqSoorah that only carries a tanween fath.
        func isRead(_ j: Int) -> Bool {
            isSounded(j, in: units)
        }
        func nextRead(_ i: Int) -> Int? {
            guard i + 1 < units.count else { return nil }
            return ((i + 1)..<units.count).first(where: isRead)
        }
        func previousRead(_ i: Int) -> Int? {
            guard i > 0 else { return nil }
            return stride(from: i - 1, through: 0, by: -1).first(where: isRead)
        }
        func previousLetterInWord(_ i: Int) -> Int? {
            var j = i - 1
            while j >= 0, units[j].word == units[i].word {
                if units[j].isLetter { return j }
                j -= 1
            }
            return nil
        }
        let maddLetters: Set<Character> = ["ا", "و", "ي", "ى"]
        /// The long vowel as two letters, the one carrying the vowel and the long letter after it, when
        /// the long letter is written in full; else the one letter.
        func maddPair(_ i: Int) -> [Int] {
            if let base = units[i].base, maddLetters.contains(base), !units[i].has(Self.maddah),
               let p = previousLetterInWord(i) {
                return [p, i]
            }
            if i + 1 < units.count, units[i + 1].word == units[i].word, let base = units[i + 1].base,
               maddLetters.contains(base), !units[i].has(Self.maddah) {
                return [i, i + 1]
            }
            return [i]
        }
        /// A small waaw or yaa after the haa that ends its word: the silah.
        func joinsHaa(_ i: Int) -> Bool {
            guard units[i].base == nil, !units[i].isHamzah, let p = previousLetterInWord(i), units[p].base == "ه" else { return false }
            return !units[(i + 1)...].prefix { $0.word == units[i].word }.contains { $0.isLetter }
        }
        func make(_ kind: TajweedRuleCause.Kind, _ indices: [Int], painted: Int, tanween: Bool = false) -> TajweedRuleCause {
            TajweedRuleCause(kind: kind,
                             letters: indices.map { Self.noteLetter(units[$0].text) },
                             paintedIndex: painted,
                             crossesWords: Set(indices.map { units[$0].word }).count > 1,
                             bases: indices.map { units[$0].base ?? "ء" },
                             isTanween: tanween)
        }

        var firstSlot: [TajweedWordRule: Int] = [:]
        for (slot, rule) in winners.enumerated() {
            if let rule, firstSlot[rule] == nil { firstSlot[rule] = slot }
        }
        var out: [TajweedWordRule: TajweedRuleCause] = [:]
        for (rule, slot) in firstSlot {
            let absolute = wordRange.location + slot
            guard let i = units.lastIndex(where: { $0.start <= absolute }) else { continue }
            let unit = units[i]
            let n = nextRead(i)
            let following = n.map { units[$0] }
            let tanween = isTanween(unit)
            let noonSound = unit.base == "ن" || tanween
            var cause: TajweedRuleCause?

            switch rule.category {
            case .idghamBilaGhunnah:
                if let n, let next = following?.base, noonSound {
                    if rule.alias == .idghamWithGhunnah || TajweedRules.noonTanweenSplitIdghamLetters.contains(next) {
                        cause = make(.noonMerge(ghunnah: true, complete: next == "م"), [i, n], painted: 0, tanween: tanween)
                    } else if TajweedRules.noonTanweenSourceOnlyIdghamLetters.contains(next) {
                        cause = make(.noonMerge(ghunnah: false, complete: true), [i, n], painted: 0, tanween: tanween)
                    }
                }
                if cause == nil, let n, unit.base != nil { cause = make(.mergedLetter, [i, n], painted: 0) }
            case .idghamGhunnah:
                if let n, unit.base == "م", !tanween, following?.base == "م" {
                    cause = make(.meemMerge, [i, n], painted: 0)
                } else if let n, noonSound, following?.base == "ن" {
                    cause = make(.noonMerge(ghunnah: true, complete: true), [i, n], painted: 0, tanween: tanween)
                }
            case .generalGhunnah:
                if let base = unit.base, ["ن", "م", "ي", "و"].contains(base), let p = previousRead(i) {
                    let before = units[p]
                    let plain = !before.isVowelled && !before.has(Self.sukoonUthmani)
                    let fromMeem = before.base == "م" && plain && !isTanween(before)
                    if fromMeem || isTanween(before) || (before.base == "ن" && plain) {
                        cause = make(.ghunnahReceived(fromMeem: fromMeem), [p, i], painted: 1, tanween: isTanween(before))
                    }
                }
                if cause == nil, unit.has(Self.shadda), let base = unit.base, base == "ن" || base == "م" {
                    cause = make(.shaddahGhunnah, [i], painted: 0)
                }
            case .ikhfaaLight, .ikhfaaHeavy:
                if let n, noonSound {
                    cause = make(.noonHidden(heavy: rule.category == .ikhfaaHeavy), [i, n], painted: 0, tanween: tanween)
                } else if let n, unit.base == "م", following?.base == "ب" {
                    cause = make(.meemHidden, [i, n], painted: 0)
                }
            case .iqlaab:
                if let n {
                    if rule.alias == .ikhfaaShafawi || (unit.base == "م" && !tanween && following?.base == "ب") {
                        cause = make(.meemHidden, [i, n], painted: 0)
                    } else if noonSound {
                        cause = make(.noonToMeem, [i, n], painted: 0, tanween: tanween)
                    }
                }
            case .lamShamsiyah:
                if let n { cause = make(.sunLetter, [i, n], painted: 0) }
            case .qalqalah:
                if unit.base != nil {
                    cause = make(unit.has(Self.sukoonUthmani) || unit.has(Self.sukoon) ? .bounceSukoon
                        : unit.has(Self.shadda) ? .bounceStopDoubled : .bounceStop, [i], painted: 0)
                }
            case .tafkhim:
                if let base = unit.base {
                    if base == "ر" {
                        cause = make(.heavyRaa, [i], painted: 0)
                    } else if base == "ل" {
                        cause = make(.heavyLaam, [i], painted: 0)
                    } else if TajweedRules.heavyBaseLetters.contains(base) {
                        cause = make(.heavyLetter, [i], painted: 0)
                    }
                }
            case .maddNatural:
                // ٱلۡأٓخِرَةِ: the laam alif's spelling of ءَا, two counts, not a long vowel after a vowel. In a
                // face that joins the two letters the madd is painted on the laam too, so the rule's first slot
                // can be the laam.
                let seat = [i, i + 1].first { j in
                    j < units.count && units[j].word == unit.word && (units[j].base == "أ" || units[j].base == "آ")
                        && units[j].has(Self.maddah)
                }
                if let seat {
                    cause = make(.hamzaThenAlif, [seat], painted: 0)
                } else {
                    let pair = maddPair(i)
                    cause = make(.longVowel, pair, painted: pair.count - 1)
                }
            case .maddNaturalMiniature:
                if unit.base == nil, let p = previousLetterInWord(i) {
                    if joinsHaa(i) {
                        let before = previousLetterInWord(p).map { units[$0] }
                        cause = make(.silah(afterSukoon: before.map { !$0.isVowelled } ?? false), [p, i], painted: 1)
                    } else {
                        cause = make(.smallLongVowel, [p, i], painted: 1)
                    }
                } else {
                    cause = make(.smallLongVowel, [i], painted: 0)
                }
            case .maddSeparated, .maddConnected:
                let pair = maddPair(i)
                if rule.category == .maddConnected, unit.base == nil, unit.isHamzah {
                    // لِيَسُـُٔواْ (17:7): the long uu is the small waaw drawn over the hamza's own tatweel.
                    cause = TajweedRuleCause(kind: .maddConnected, letters: [Self.drawnSmallWaaw, Self.noteLetter(unit.text)],
                                             paintedIndex: 0, crossesWords: false, bases: ["و", "ء"], isTanween: false)
                } else if let last = pair.last, let h = nextRead(last) {
                    if rule.category == .maddSeparated, units[h].word == units[last].word {
                        // One word in the writing and two in the reading: the particle, then its word.
                        let rest = units[h...].prefix { $0.word == units[h].word }.map { Self.noteLetter($0.text) }.joined()
                        cause = TajweedRuleCause(kind: .maddSeparatedInOne(units[last].base == "ه" ? .pointer : .call),
                                                 letters: [Self.noteLetter(units[last].text), rest], paintedIndex: 0,
                                                 crossesWords: true, bases: [units[last].base ?? "ي", units[h].base ?? "ء"],
                                                 isTanween: false)
                    } else if rule.category == .maddSeparated, joinsHaa(last), let p = previousLetterInWord(last) {
                        cause = make(.silahBeforeHamzah, [p, last, h], painted: 1)
                    } else {
                        cause = make(rule.category == .maddSeparated ? .maddSeparated : .maddConnected,
                                     [last, h], painted: 0)
                    }
                }
            case .maddNecessary:
                let pair = maddPair(i)
                // Past a laam merged into the letter after it: ءَآللَّهُ, ءَآلذَّكَرَيۡنِ.
                let struck = pair.last.flatMap(nextRead).map { h -> Int in
                    guard units[h].isBare, let past = nextRead(h), units[past].word == units[h].word,
                          units[past].has(Self.shadda) else { return h }
                    return past
                }
                if let last = pair.last, let h = struck, units[h].word == units[last].word,
                   units[h].has(Self.shadda) || units[h].has(Self.sukoonUthmani) {
                    let opening = units.filter { $0.word == unit.word }.compactMap(\.base).prefix(3)
                    cause = make(String(opening) == "ءال" ? .maddQuestion : .maddNecessary, [last, h], painted: 0)
                } else {
                    cause = make(.maddNecessaryLetter, [i], painted: 0)
                }
            case .maddSukoon:
                let pair = maddPair(i)
                if let last = pair.last {
                    let leen = units[last].has(Self.sukoonUthmani) && (units[last].base == "و" || units[last].base == "ي")
                    if let s = nextRead(last), units[s].word == units[last].word {
                        cause = make(leen ? .leenStop : .maddStop, [last, s], painted: 0)
                    } else {
                        cause = make(leen ? .leenStop : .maddStop, [last], painted: 0)
                    }
                }
            case .hamzatWaslSilent:
                cause = make(.connectingAlif, [i], painted: 0)
            case .droppedLetter:
                let base = unit.base
                let p = previousLetterInWord(i)
                if base == "ا", unit.has(Self.smallHighUprightRectangularZero) {
                    cause = make(.stopOnlyAlif, [i], painted: 0)
                } else if unit.has(Self.sukoon) {
                    if base == "ا", let p, units[p].base == "و" {
                        cause = make(.silentPluralAlif, [p, i], painted: 1)
                    } else if base == "ي", let p, units[p].base == "ي" {
                        cause = make(.silentSecondYaa, [p, i], painted: 1)
                    } else {
                        cause = make(.silentLetter, [i], painted: 0)
                    }
                } else if let base, base == "ا" || base == "ى" || base == "ي", let p,
                          units[p].hasFathatan || units[p].has(Self.noteSmallHighMeem, Self.noteSmallLowMeem) {
                    cause = make(.silentTanweenSeat, [p, i], painted: 1)
                } else if let base, base == "و" || base == "ي" || base == "ى", unit.has(Self.daggerAlif) {
                    // ٱلصَّلَوٰةَ: the waaw is only the seat of the small alif, which is read.
                    cause = make(.smallAlifSeat, [i], painted: 0)
                } else if let base, maddLetters.contains(base), let n, units[n].word != unit.word,
                          units[n].base == Character(Self.hamzatWasl) {
                    cause = make(.droppedBeforeWasl, [i, n], painted: 0)
                } else if let n, base != nil {
                    cause = make(.mergedLetter, [i, n], painted: 0)
                }
            }
            if let cause { out[rule] = cause }
        }
        return out
    }

    /// How heavy each letter of the word is read whose weight is a question (Abu, 2026-11-29: "if there is
    /// a raa that isn't heavy just to make it clear and also let's say lighter heavy like some letters are
    /// lighter when there is a kasra"): the seven isti'la letters, every raa and the laam of Allah's name,
    /// decided by the tests the tajweed colors use (`shouldUseHeavyColor`), whatever colors are shown.
    ///
    /// A heavy letter under a kasra is at the lowest of the five levels of tafkheem. Of the seven, the
    /// four that clamp the tongue (ص ض ط ظ) stay clearly heavy there; the three that only raise it
    /// (ق غ خ) are the lightest heavy sound of all (قِيلَ, غِيضَ, خِيفَةٗ), and still never light. The
    /// ayah's last letter is stopped on with a sukoon, so its kasra is not heard.
    func letterWeights(text: String, wordRange: NSRange) -> [TajweedLetterWeight] {
        guard wordRange.location >= 0, wordRange.length > 0 else { return [] }
        let clusters = characterClusters(in: text)
        let wordSlots = wordRange.location..<(wordRange.location + wordRange.length)
        let finalIndex = indexOfFinalPronouncedArabicLetterCluster(clusters: clusters)
        let units = noteUnits(in: text)
        var out: [TajweedLetterWeight] = []
        for index in clusters.indices where wordSlots.contains(clusters[index].utf16Range.lowerBound) {
            let cluster = clusters[index]
            guard let base = cluster.primaryArabicLetter else { continue }
            let stopped = index == finalIndex
            let shown = String(String.UnicodeScalarView(cluster.text.unicodeScalars.filter {
                !(0x06D6...0x06DB).contains($0.value) && $0.value != 0x06DE && $0.value != 0x06E9
            }))
            let offset = cluster.utf16Range.lowerBound - wordRange.location
            func add(_ kind: TajweedLetterWeight.Kind, _ reason: String) {
                out.append(TajweedLetterWeight(letter: shown, base: base, kind: kind, reason: reason, offset: offset))
            }

            if TajweedRules.heavyBaseLetters.contains(base) {
                // The saad read as a seen (يَبۡصُۜطُ) is light, and is not one of these.
                guard isHeavyBaseLetter(clusters: clusters, index: index) else { continue }
                let clamps = Self.clampedLetters.contains(base)
                if hasKasraFamily(cluster), !stopped {
                    if clamps {
                        add(.heavyLighter, String(localized: "A kasra makes every heavy letter lighter, but this one clamps the tongue, so it stays clearly heavy."))
                    } else {
                        add(.heavyLightest, String(localized: "A kasra, on a letter that raises the tongue without clamping it: the lightest heavy sound there is. Keep the back of the tongue up; it is never read light."))
                    }
                } else {
                    add(.heavy, clamps
                        ? String(localized: "One of the four heaviest letters: the tongue rises and clamps.")
                        : String(localized: "One of the seven heavy letters: the back of the tongue rises."))
                }
            } else if base == "ر" {
                let heavy = isHeavyRaa(clusters: clusters, index: index)
                let unit = units.firstIndex { $0.start == cluster.utf16Range.lowerBound }
                // What a stop on it goes by, where it ends its word.
                let atStop = unit.flatMap { i -> StoppedRaaCause? in
                    let endsWord = !units[(i + 1)...].prefix { $0.word == units[i].word }.contains { $0.isLetter }
                    return endsWord ? stoppedRaaCause(i, in: units) : nil
                }
                add(heavy ? .heavy : .light,
                    raaWeightReason(clusters: clusters, index: index, heavy: heavy, stopped: stopped, atStop: atStop))
            } else if base == "ل", isPronouncedLamOfAllah(clusters: clusters, index: index) {
                let heavy = shouldUseHeavyAllahLam(clusters: clusters, index: index)
                add(heavy ? .heavy : .light, heavy
                    ? String(localized: "The laam of Allah's name is heavy after a fatha or a damma, and when you start on the name.")
                    : String(localized: "The laam of Allah's name is light after a kasra."))
            }
        }
        return out
    }

    /// The four isti'la letters that also clamp the tongue (itbaq), the heaviest of the seven.
    private static let clampedLetters: Set<Character> = ["ص", "ض", "ط", "ظ"]

    /// Why a raa is heavy or light, in the terms `isHeavyRaa` decides it by.
    ///
    /// `atStop`: what decides once the reader stops on it, for a raa that ends its word (Abu, 2026-12-21:
    /// "Raa when heavy or not explain why especially at end of word and like a yaa behind it"). At the end
    /// of an ayah that is the reading; elsewhere it is added where the stop leaves the weight as it was,
    /// since the card's own note says it where the stop turns it.
    private func raaWeightReason(clusters: [CharacterClusterInfo], index: Int, heavy: Bool, stopped: Bool,
                                 atStop: StoppedRaaCause?) -> String {
        let cluster = clusters[index]
        if stopped {
            if hasFathatayn(cluster) {
                return String(localized: "At the stop its tanween becomes an alif, and the raa keeps its fatha.")
            }
            if let atStop, atStop.weight == (heavy ? .heavy : .light) {
                return String(localized: "You stop on it here, so its own vowel is not said, and what comes before it decides:") + " " + atStop.reason
            }
            return heavy
                ? String(localized: "When you stop on it: the vowel before it is a fatha or a damma, or a long a or oo.")
                : String(localized: "When you stop on it: the vowel before it is a kasra, or a long ee.")
        }
        // مَجۡر۪ىٰهَا (11:41), the one imaalah of Hafs: the raa leans toward ee, marked by the low dot.
        if !heavy, cluster.contains("\u{06EA}") {
            return String(localized: "Read with imaalah: its sound leans toward ee.")
        }
        let own = hasKasraFamily(cluster) ? String(localized: "The raa carries a kasra.")
            : hasHeavyOpenVowel(cluster) ? String(localized: "The raa carries a fatha or a damma.") : nil
        if let own {
            guard let atStop, !hasFathatayn(cluster), atStop.weight == (heavy ? .heavy : .light) else { return own }
            return own + " " + String(localized: "Stop on it and what comes before it decides:") + " " + atStop.reason
        }
        if hasSukoon(cluster) {
            if case .hamzatWasl = saakinRaaVowelContext(clusters: clusters, index: index) {
                return String(localized: "It comes right after a hamzat al-wasl, whose kasra does not thin it.")
            }
            let previous = previousPronouncedArabicLetterClusterIndex(clusters: clusters, before: index).map { clusters[$0] }
            if heavy, let previous, hasKasraFamily(previous) {
                return String(localized: "A kasra comes before it, but a heavy letter follows it in the same word.")
            }
            return heavy
                ? String(localized: "The raa has a sukoon, and the vowel before it is a fatha or a damma.")
                : String(localized: "The raa has a sukoon, and the vowel before it is a kasra.")
        }
        return heavy ? String(localized: "Read heavy here.") : String(localized: "Read light here.")
    }

    // MARK: Reading notes (what the colors do not say)

    /// One letter of the ayah as the reading notes see it: a base character with its marks. A tatweel
    /// that only carries marks (كـَلَّا) is folded into the letter before it; a tatweel carrying a hamzah
    /// (شَيۡـًٔا) is a letter of its own.
    private struct NoteUnit {
        var text: String
        /// Its place in the ayah (utf16).
        let start: Int
        /// Which whitespace-separated word it is in.
        let word: Int
        /// The Arabic letter; nil for a small waw or yaa, a hamzah on a tatweel, an ornament.
        let base: Character?

        func has(_ wanted: UnicodeScalar...) -> Bool {
            text.unicodeScalars.contains { wanted.contains($0) }
        }

        var isHamzah: Bool {
            if let base, base == "ء" || base == "أ" || base == "إ" || base == "ؤ" || base == "ئ" { return true }
            return has(TajweedStore.hamzaAbove, TajweedStore.hamzaBelow, TajweedStore.highHamza)
        }

        /// A sound of its own.
        var isLetter: Bool { base != nil || isHamzah }

        var hasFathatan: Bool { has(TajweedStore.fathatayn, TajweedStore.specialFathatayn) }

        /// The tanween fath written as a fatha and a small meem (سَمِيعَۢا): the same ending at a stop.
        var hasMeemFathatan: Bool {
            has(TajweedStore.fatha) && has(TajweedStore.noteSmallHighMeem, TajweedStore.noteSmallLowMeem)
        }

        var isVowelled: Bool {
            has(TajweedStore.fatha, TajweedStore.damma, TajweedStore.kasra, TajweedStore.shadda,
                TajweedStore.fathatayn, TajweedStore.dammatayn, TajweedStore.kasratayn,
                TajweedStore.specialFathatayn, TajweedStore.specialDammatayn, TajweedStore.specialKasratayn)
        }

        /// No mark that gives it a sound or a ruling of its own.
        var isBare: Bool {
            !isVowelled && !has(TajweedStore.sukoonUthmani, TajweedStore.sukoon, TajweedStore.maddah, TajweedStore.daggerAlif,
                                TajweedStore.smallHighUprightRectangularZero, TajweedStore.noteSakt)
        }
    }

    private static let noteSmallHighMeem = UnicodeScalar(0x06E2)!
    private static let noteSmallLowMeem = UnicodeScalar(0x06ED)!
    private static let noteSakt = UnicodeScalar(0x06DC)!
    private static let noteThroatLetters: Set<Character> = ["ه", "ع", "ح", "غ", "خ"]
    private static let noteMoonLetters: Set<Character> = ["ب", "ج", "ح", "خ", "ع", "غ", "ف", "ق", "ك", "م", "ه", "و", "ي"]
    /// Bare letters that are no merged consonant: the noon (its rules have colors), the long vowels,
    /// the hamzatul wasl.
    private static let noteNeverMerged: Set<Character> = ["ن", "ا", "و", "ى", "ي", "\u{0671}"]
    /// Pairs that merge because they leave the mouth from one place (mutajaanisayn).
    private static let noteSameExitGroups: [Set<Character>] = [["ت", "د", "ط"], ["ث", "ذ", "ظ"], ["ب", "م"]]
    /// The two words that open like al- before a moon letter and are not the article: imperatives of
    /// لعن and لغو, whose laam is the verb's own (33:68, 41:26). Checked against the corpus roots for
    /// all 5,372 such words.
    private static let noteLaamIsNotTheArticle: Set<String> = ["33:68:وٱلعنهم", "41:26:وٱلغوا"]
    /// The dot over the meem of تَأۡمَ۬نَّا (12:11) and the alif of ءَا۬عۡجَمِيّٞ (41:44).
    private static let noteRoundDot = UnicodeScalar(0x06EC)!

    /// The words Hafs reads in a way no mark on them shows, by surah:ayah:skeleton. The marked ones
    /// (the seen over a saad, the round dot, the seen of a short pause) are found by their marks.
    private enum NoteSpecialWord {
        /// The Daad of 30:54's three words: a fatha or a damma.
        case fathaOrDamma
        /// فِرۡقٖ (26:63): the raa heavy or light.
        case raaEitherWay
        /// ءَاتَىٰنِۦَ (27:36): stop on the yaa or on the noon.
        case stopOnYaaOrNoon
        /// سَلَٰسِلَاْ (76:4): stop on the alif or on the laam.
        case stopOnAlifOrLaam
        /// ٱلِٱسۡمُ (49:11): start on the connecting alif or on the laam.
        case startOnAlifOrLaam
        /// أَسۡرِ and يَسۡرِ: a yaa was dropped after the raa, so a stop on it is read both ways, and
        /// light is the preferred one (Ibn al-Jazari, an-Nashr, the tanbeehaat of the raa chapter).
        /// وَنُذُرِ of al-Qamar is left out: an-Nashr does not name it and teachers differ over it.
        case stopRaaAfterDroppedYaa
    }

    private static let noteSpecialWords: [String: NoteSpecialWord] = [
        "30:54:ضعف": .fathaOrDamma, "30:54:ضعفا": .fathaOrDamma,
        "26:63:فرق": .raaEitherWay,
        "27:36:ءاتىن": .stopOnYaaOrNoon,
        "76:4:سلسلا": .stopOnAlifOrLaam,
        "49:11:ٱلٱسم": .startOnAlifOrLaam,
        "11:81:فأسر": .stopRaaAfterDroppedYaa, "15:65:فأسر": .stopRaaAfterDroppedYaa, "44:23:فأسر": .stopRaaAfterDroppedYaa,
        "20:77:أسر": .stopRaaAfterDroppedYaa, "26:52:أسر": .stopRaaAfterDroppedYaa, "89:4:يسر": .stopRaaAfterDroppedYaa,
    ]

    /// How a raa that ends its word is read when it is stopped on with a sukoon.
    private enum StoppedRaa {
        case heavy, light
        /// Both, where a heavy saakin letter stands between a kasra and the raa (مِصۡرَ, ٱلۡقِطۡرِ).
        case either
    }

    /// Whether unit `j` is sounded while reading on: not under the silent sign, and not the alif or alif
    /// maqSoorah that only carries a tanween fath (عَلِيمًا, سَمِيعَۢا).
    private func isSounded(_ j: Int, in units: [NoteUnit]) -> Bool {
        let unit = units[j]
        guard unit.isLetter, !unit.has(Self.sukoon) else { return false }
        if let base = unit.base, base == "ا" || base == "ى", unit.isBare, j > 0, units[j - 1].word == unit.word,
           units[j - 1].hasFathatan || units[j - 1].has(Self.noteSmallHighMeem, Self.noteSmallLowMeem) {
            return false
        }
        return true
    }

    /// What a raa stopped on with a sukoon takes its weight from.
    private enum StoppedRaaCause {
        case yaa, kasra, kasraPastSukoon, openVowel, longVowel, openPastSukoon, heavyLetterPastKasra

        var weight: StoppedRaa {
            switch self {
            case .yaa, .kasra, .kasraPastSukoon: return .light
            case .openVowel, .longVowel, .openPastSukoon: return .heavy
            case .heavyLetterPastKasra: return .either
            }
        }

        /// The end of "... decides: ".
        var reason: String {
            switch self {
            case .yaa: return String(localized: "a yaa with no vowel, so it is light.")
            case .kasra: return String(localized: "a kasra, so it is light.")
            case .kasraPastSukoon: return String(localized: "a letter with a sukoon, and before that a kasra, so it is light.")
            case .openVowel: return String(localized: "a fatha or a damma, so it is heavy.")
            case .longVowel: return String(localized: "a long aa or oo, so it is heavy.")
            case .openPastSukoon: return String(localized: "a letter with a sukoon, and before that a fatha or a damma, so it is heavy.")
            case .heavyLetterPastKasra: return String(localized: "a heavy letter with a sukoon, and before that a kasra, so it may be heavy or light.")
            }
        }
    }

    /// A word-final raa stopped on with a sukoon takes its weight from what comes before it: light after a
    /// kasra or a yaa with no vowel (long or soft), heavy after a fatha, a damma, or a long aa or oo. A
    /// saakin letter in between is looked past, to the vowel before it.
    private func stoppedRaaCause(_ i: Int, in units: [NoteUnit]) -> StoppedRaaCause? {
        func soundedBefore(_ i: Int) -> Int? {
            var j = i - 1
            while j >= 0, units[j].word == units[i].word {
                if isSounded(j, in: units) { return j }
                j -= 1
            }
            return nil
        }
        guard let b = soundedBefore(i) else { return nil }
        let before = units[b]
        if before.base == "ي" || before.base == "ى", before.isBare || before.has(Self.sukoonUthmani) { return .yaa }
        if before.has(Self.daggerAlif), !before.has(Self.kasra) { return .longVowel }
        if before.has(Self.kasra) { return .kasra }
        if before.has(Self.fatha, Self.damma) { return .openVowel }
        if before.base == "ا" || before.base == "و", !before.isVowelled, !before.has(Self.sukoonUthmani) { return .longVowel }
        guard before.has(Self.sukoonUthmani), let a = soundedBefore(b) else { return nil }
        if units[a].has(Self.kasra) {
            return before.base.map(TajweedRules.heavyBaseLetters.contains) == true ? .heavyLetterPastKasra : .kasraPastSukoon
        }
        return .openPastSukoon
    }

    private func noteUnits(in text: String) -> [NoteUnit] {
        var out: [NoteUnit] = []
        var word = 0
        for cluster in characterClusters(in: text) {
            if isWhitespaceOnly(cluster) {
                word += 1
                continue
            }
            let scalars = cluster.text.unicodeScalars
            let carriesHamzah = scalars.contains { $0 == Self.hamzaAbove || $0 == Self.hamzaBelow || $0 == Self.highHamza }
            if scalars.first?.value == 0x0640, !carriesHamzah, let last = out.indices.last, out[last].word == word {
                out[last].text += String(String.UnicodeScalarView(scalars.dropFirst()))
                continue
            }
            out.append(NoteUnit(text: cluster.text, start: cluster.utf16Range.lowerBound, word: word, base: cluster.primaryArabicLetter))
        }
        return out
    }

    /// The kind of note a unit's tanween gets: stacked, staggered, or with a small meem. A small meem
    /// with a vowel is the tanween's (عَلِيمُۢ, يَقِينَۢا); a noon with a small meem and no vowel is a noon
    /// sakin's (مِنۢ), which is not a tanween.
    private static func tanweenForm(of unit: NoteUnit) -> TajweedReadingNote.Kind? {
        if unit.has(fathatayn, dammatayn, kasratayn) { return .tanweenStacked }
        if unit.has(specialFathatayn, specialDammatayn, specialKasratayn) { return .tanweenStaggered }
        if unit.has(noteSmallHighMeem, noteSmallLowMeem), unit.has(fatha, damma, kasra) { return .tanweenMeem }
        return nil
    }

    /// The first letter of the ayah after `ayah`, which an ayah's last tanween is written for; nil after a
    /// surah's last ayah, where what comes next (a basmala, or at-Tawbah's بَرَآءَةٞ) opens on a baa.
    private func firstUnit(ofAyahAfter surah: Int, _ ayah: Int) -> NoteUnit? {
        guard let next = QuranData.shared.ayah(surah: surah, ayah: ayah + 1) else { return nil }
        return noteUnits(in: next.rawArabicText(surahId: surah, qiraahOverride: "")).first { $0.isLetter }
    }

    /// What a tanween is, what its written form says, and what the letter after it does to its noon.
    /// `before` nil: the surah's last word, joined to the baa that opens the next surah.
    private static func tanweenDetail(_ form: TajweedReadingNote.Kind, before next: NoteUnit?, endsAyah: Bool) -> String {
        let what = String(localized: "A tanween is the noon sound that ends a word, written as a doubled vowel: -an, -in or -un.")
        let shape: String
        switch form {
        case .tanweenStacked:
            shape = String(localized: "Here its two marks are stacked, one over the other: the mushaf's sign that the noon is said clearly.")
        case .tanweenMeem:
            shape = String(localized: "Here a small meem takes the place of its second mark: the mushaf's sign that the noon is said as a meem.")
        default:
            shape = String(localized: "Here its two marks are staggered, the second set a little after the first: the mushaf's sign that the noon is not said clearly.")
        }
        guard let next else {
            return [what, shape, String(localized: "This word ends the surah. Joined to the start of the next surah, which opens on a baa, the noon turns into a hidden meem, held with a hum of two counts (iqlaab).")].joined(separator: " ")
        }
        let name = TajweedRuleCause.name(of: next.base ?? "ء")
        let outcome: String
        if next.base == Character(hamzatWasl) {
            outcome = endsAyah
                ? String(localized: "This word ends the ayah. Joined to the next ayah, which starts with a connecting alif, the noon takes a kasra to join the two.")
                : String(localized: "The next word starts with a connecting alif, so the noon takes a kasra to join the two words.")
        } else if next.isHamzah || (next.base.map(noteThroatLetters.contains) ?? false) {
            outcome = endsAyah
                ? String(localized: "This word ends the ayah. Joined to the next ayah, which starts with a \(name), a throat letter, the noon is said plainly, with no hum (idhaar).")
                : String(localized: "The next word starts with a \(name), a throat letter, so the noon is said plainly, with no hum (idhaar).")
        } else if let base = next.base, "ينمو".contains(base) {
            outcome = endsAyah
                ? String(localized: "This word ends the ayah. Joined to the next ayah, which starts with a \(name), the noon merges into it with a hum of two counts (idghaam with ghunnah).")
                : String(localized: "The next word starts with a \(name), one of the letters of يَنۡمُو, so the noon merges into it with a hum of two counts (idghaam with ghunnah).")
        } else if let base = next.base, base == "ل" || base == "ر" {
            outcome = endsAyah
                ? String(localized: "This word ends the ayah. Joined to the next ayah, which starts with a \(name), the noon merges into it completely, with no hum (idghaam without ghunnah).")
                : String(localized: "The next word starts with a \(name), so the noon merges into it completely, with no hum (idghaam without ghunnah).")
        } else if next.base == "ب" {
            outcome = endsAyah
                ? String(localized: "This word ends the ayah. Joined to the next ayah, which starts with a baa, the noon turns into a hidden meem, held with a hum of two counts (iqlaab).")
                : String(localized: "The next word starts with a baa, so the noon turns into a hidden meem, held with a hum of two counts (iqlaab).")
        } else {
            outcome = endsAyah
                ? String(localized: "This word ends the ayah. Joined to the next ayah, which starts with a \(name), the noon is hidden: a hum of two counts while the tongue gets ready for the \(name) (ikhfaa).")
                : String(localized: "The next word starts with a \(name), so the noon is hidden: a hum of two counts while the tongue gets ready for the \(name) (ikhfaa).")
        }
        return [what, shape, outcome].joined(separator: " ")
    }

    /// A unit's text as a note shows it: the pause signs and ornaments left off.
    /// The small waaw and its madd sign as the mushaf's face draws them at 17:7, where the text has neither.
    private static let drawnSmallWaaw = "\u{06E5}\u{0653}"

    private static func noteLetter(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.filter {
            !(0x06D6...0x06DC).contains($0.value) && $0.value != 0x06DE && $0.value != 0x06E9
        }))
    }

    /// What the tajweed colors do not say about how this word is read (Abu, 2026-12-07: "it doesn't
    /// change the color but if I double tap a word it can mention that ... do that with a bunch of
    /// other things"). Nothing here paints: each note names a rule that has no color (a clear noon or
    /// meem, a moon-letter laam), says more about a letter a broad color covers (which qalqalah, which
    /// two letters merged, why a long vowel is grey), or says how the word starts and stops.
    ///
    /// Read off the Hafs text's own orthography, which marks the rule on the letter: a noon or meem
    /// that is read clearly carries the sukoon sign (hidden and merged ones are left bare), a merged
    /// consonant is bare before a shaddah, a tanween read clearly is the stacked form. The starting
    /// vowel of a hamzatul wasl comes from `WaslSignStore`. `UnitTests/ReadingNoteTests` pins the
    /// counts over all 6,236 ayahs.
    func readingNotes(surah: Int, ayah: Int, text: String, wordRange: NSRange) -> [TajweedReadingNote] {
        guard wordRange.location >= 0, wordRange.length > 0 else { return [] }
        let units = noteUnits(in: text)
        let slots = wordRange.location..<(wordRange.location + wordRange.length)
        let mine = units.indices.filter { slots.contains(units[$0].start) }
        guard let firstMine = mine.first else { return [] }
        let word = units[firstMine].word
        let skeleton = String(mine.compactMap { units[$0].base })
        let special = Self.noteSpecialWords["\(surah):\(ayah):\(skeleton)"]

        /// Sounded while reading on: not under the silent sign, and not the alif that only carries a
        /// tanween fath (عَلِيمًا, سَمِيعَۢا).
        func isRead(_ j: Int) -> Bool {
            isSounded(j, in: units)
        }
        func next(_ i: Int) -> Int? {
            guard i + 1 < units.count else { return nil }
            return ((i + 1)..<units.count).first(where: isRead)
        }
        /// The letter before it in the same word.
        func previous(_ i: Int) -> Int? {
            var j = i - 1
            while j >= 0, units[j].word == units[i].word {
                if units[j].isLetter { return j }
                j -= 1
            }
            return nil
        }
        /// A bare alif, waw or yaa lengthening the vowel before it.
        func isMadd(_ i: Int) -> Bool {
            let unit = units[i]
            guard isRead(i), let base = unit.base, unit.isBare, let before = previous(i).map({ units[$0] }) else { return false }
            switch base {
            case "ا": return before.has(Self.fatha) && !before.has(Self.daggerAlif)
            case "و": return before.has(Self.damma)
            case "ي": return before.has(Self.kasra)
            case "ى": return (before.has(Self.fatha) && !before.has(Self.daggerAlif)) || before.has(Self.kasra)
            default: return false
            }
        }
        let last = units.indices.last(where: isRead)
        var notes: [TajweedReadingNote] = []
        func add(_ kind: TajweedReadingNote.Kind, _ i: Int, _ detail: String, showing letter: String? = nil) {
            notes.append(TajweedReadingNote(kind: kind, letter: letter ?? Self.noteLetter(units[i].text), detail: detail,
                                            offset: units[i].start - wordRange.location))
        }

        for i in mine where units[i].isLetter {
            let unit = units[i]
            let nextIndex = next(i)
            let following = nextIndex.map { units[$0] }
            let sameWord = following?.word == unit.word
            let beforeThroat = following.map { $0.isHamzah || ($0.base.map(Self.noteThroatLetters.contains) ?? false) } ?? false
            let beforeWasl = following?.base == Character(Self.hamzatWasl)

            // Noon sakin read clearly: before a throat letter, or before و / ي inside one word.
            if unit.base == "ن", unit.has(Self.sukoonUthmani), !unit.has(Self.noteSakt), let following {
                if beforeThroat {
                    add(.clearNoon, i, String(localized: "A throat letter follows, so the noon is read clearly, with no held nasal sound."))
                } else if sameWord, following.base == "و" || following.base == "ي" {
                    add(.clearNoonOneWord, i, String(localized: "The noon comes before a waw or a yaa inside one word, so it is read clearly and never merged. Only four words in the Quran do this."))
                }
            }
            // The tanween, as the mushaf writes it and what the next letter does to it (Abu, 2026-12-13:
            // "explain tanween whether it's staggered ... or normal idhaar ... and for ending tanween explain
            // what it is how it will be idghaam if merging to the next one"). The Madinah mushaf writes every
            // tanween for the letter after it: stacked before a throat letter or a connecting alif, staggered
            // before the letters that merge or hide it, a small meem before a baa. An ayah's last tanween is
            // written for the next ayah's first letter, and a surah's last for the baa that opens the next
            // surah. Checked over every tanween of the Hafs text (2026-12-13): no exception. This note took
            // over the stacked tanween's clear-noon and joined-with-a-kasra notes.
            if let form = Self.tanweenForm(of: unit) {
                if let following, !sameWord {
                    add(form, i, Self.tanweenDetail(form, before: following, endsAyah: false))
                } else if following == nil {
                    if let opening = firstUnit(ofAyahAfter: surah, ayah) {
                        add(form, i, Self.tanweenDetail(form, before: opening, endsAyah: true))
                    } else {
                        add(form, i, Self.tanweenDetail(form, before: nil, endsAyah: true))
                    }
                }
            }
            // Meem sakin read clearly: before every letter but م and ب.
            if unit.base == "م", unit.has(Self.sukoonUthmani), let following, following.base != "م", following.base != "ب" {
                add(.clearMeem, i, following.base == "و" || following.base == "ف"
                    ? String(localized: "The meem sakin is read clearly. Take care before a waw or a faa: close the lips fully, and do not hide the meem.")
                    : String(localized: "The meem sakin is read clearly: the lips close and open, with no held nasal sound."))
            }
            // The laam of al- before a moon letter.
            if unit.base == "ل", unit.has(Self.sukoonUthmani), sameWord, let following,
               following.isHamzah || (following.base.map(Self.noteMoonLetters.contains) ?? false),
               let alif = previous(i), units[alif].base == Character(Self.hamzatWasl),
               mine.filter({ $0 < alif && units[$0].isLetter }).count <= 2 {
                if !Self.noteLaamIsNotTheArticle.contains("\(surah):\(ayah):\(skeleton)") {
                    add(.moonLetter, i, String(localized: "A moon letter follows, so the laam of al- is read clearly.")
                        + " " + String(localized: "The marks tell you: the laam has a sukoon on it, and the letter after it has no shaddah."))
                }
            }
            // The first laam of Allah's name: written, and not read on its own.
            if unit.base == "ل", unit.isBare, isUnreadLaamOfAllah(at: unit.start, in: text) {
                add(.firstLaamOfAllah, i, String(localized: "The name is written with two laams. This first one is not read on its own: it merges into the second, which is doubled.")
                    + " " + String(localized: "The marks tell you: this laam has none on it, and the laam after it has a shaddah."))
            }
            // Which qalqalah. A letter name of the opening letters (قٓ) ends on another sound.
            if let base = unit.base, TajweedRules.qalqalahLetters.contains(base), !unit.has(Self.maddah) {
                if i == last, !unit.hasFathatan, !unit.hasMeemFathatan {
                    add(.greaterQalqalah, i, unit.has(Self.shadda)
                        ? String(localized: "You stop on this letter at the end of the ayah and it has a shaddah: the strongest bounce there is. Some teachers give it a name of its own, Qalqalah Akbar.")
                        : String(localized: "You stop on this letter at the end of the ayah, so the bounce is stronger."))
                } else if i != last, unit.has(Self.sukoonUthmani) {
                    add(.lesserQalqalah, i, String(localized: "The sukoon belongs to the word and you read on, so the bounce is light."))
                }
            }
            // A soft letter: و or ي with sukoon after a fatha.
            if unit.base == "و" || unit.base == "ي", unit.has(Self.sukoonUthmani), let before = previous(i), units[before].has(Self.fatha) {
                add(.softLetter, i, String(localized: "A waw or yaa with sukoon after a fatha. It is a soft sound, not a long vowel: reading on, do not lengthen it."))
            }
            // An alif after a heavy letter is heavy with it: a written one, held longer or not (قَالَ,
            // ٱلضَّآلِّينَ), or a dagger alif seated on a yaa (طَغَىٰ). Not the alif that only carries a
            // tanween, and not one that drops before the next word's hamzatul wasl.
            let soundsAlif = unit.base == "ا"
                ? isRead(i) && !unit.isVowelled && !unit.has(Self.sukoonUthmani, Self.smallHighUprightRectangularZero)
                : unit.base == "ى" && unit.has(Self.daggerAlif)
            if soundsAlif, !beforeWasl || sameWord,
               let before = previous(i).map({ units[$0] }), before.has(Self.fatha), !before.has(Self.daggerAlif),
               let letter = before.base, TajweedRules.heavyBaseLetters.contains(letter) || letter == "ر" {
                add(.heavyAlif, i, String(localized: "An alif has no weight of its own. It follows the heavy letter before it, so it is read heavy too."))
            }
            // Madd badal: the hamzah, then its long vowel.
            if unit.isHamzah, !unit.has(Self.maddah) {
                var isBadal = unit.has(Self.fatha) && unit.has(Self.daggerAlif)
                if !isBadal, sameWord, let nextIndex, nextIndex == i + 1, isMadd(nextIndex) {
                    let after = next(nextIndex).map { units[$0] }
                    let closedInWord = after.map { $0.word == unit.word && $0.has(Self.sukoonUthmani, Self.shadda) } ?? false
                    let droppedBeforeWasl = after.map { $0.word != unit.word && $0.base == Character(Self.hamzatWasl) } ?? false
                    isBadal = !closedInWord && !droppedBeforeWasl
                }
                if isBadal {
                    add(.maddBadal, i, String(localized: "The hamzah comes first and its long vowel follows. Two counts in Hafs, like a natural madd."))
                }
            }
            // Two letters merged: a bare consonant before a shaddah. The noon rules, a meem before م or
            // ب, and the laam of al- have colors of their own.
            if let base = unit.base, unit.isBare, !unit.isHamzah, let following, let target = following.base,
               !Self.noteNeverMerged.contains(base) {
                if following.has(Self.shadda) {
                    if base == "م", target == "م" || target == "ب" {
                        // idgham shafawi / ikhfaa shafawi
                    } else if base == "ل", sameWord {
                        // the article
                    } else if base == target {
                        add(.mergedSame, i, String(localized: "The same letter twice. The first has no vowel, so it is not read on its own: the second is read with a shaddah."))
                    } else if Self.noteSameExitGroups.contains(where: { $0.contains(base) && $0.contains(target) }) {
                        add(.mergedSameExit, i, String(localized: "Two letters from the same place in the mouth. The first is not read: the second is read with a shaddah."))
                    } else if (base == "ل" && target == "ر") || (base == "ق" && target == "ك") {
                        add(.mergedClose, i, String(localized: "Two letters from places close together in the mouth. The first is not read: the second is read with a shaddah."))
                    }
                } else if sameWord, base == "ط", target == "ت" {
                    add(.mergedIncomplete, i, String(localized: "The heavy letter ط merges into the ت after it but keeps its heaviness: clamp the tongue for ط, then release a ت."))
                }
            }
            // A long vowel before a hamzatul wasl: painted grey, and this is why.
            if isMadd(i), following != nil, !sameWord, beforeWasl {
                add(.longVowelDropped, i, String(localized: "Reading on, this long vowel is not held: the next word begins with a connecting alif, so the short vowel runs straight into it. If you stop on this word, the long vowel is read."))
            }
            // The alif under the oval sign (أَنَا۠).
            if unit.has(Self.smallHighUprightRectangularZero) {
                add(.alifAtStop, i, String(localized: "Reading on, this alif is not read. It is read as a long aa only when you stop on the word."))
            }

            // The words Hafs reads in a way their letters do not show, as the notes at the back of
            // the Madinah mushaf give them.
            if unit.has(Self.noteSakt) {
                if unit.base == "ص" {
                    // Over a saad inside a word the small seen is no pause. The mushaf prints it under
                    // the saad of ٱلۡمُصَيۡطِرُونَ (52:37), where the saad is the better known reading;
                    // this text has it above there too (`isHeavyBaseLetter`).
                    if skeleton == "ٱلمصيطرون" {
                        add(.saadOrSeen, i, String(localized: "Hafs reads this word with a Saad, the better known way. Reading it with a seen is sound too."), showing: unit.text)
                    } else {
                        add(.saadAsSeen, i, String(localized: "The small seen over the Saad means Hafs reads this word with a seen, not a Saad."), showing: unit.text)
                    }
                } else if unit.base == "ه" {
                    add(.pauseOrMerge, i, String(localized: "Hafs reads this in two ways. Read the haa clearly, pause for a moment without a breath, then read the next word: most reciters follow this, and it is the way the mushaf marks. Or merge the two haas into one doubled haa, with no pause."), showing: unit.text)
                } else if unit.base == "ن" || unit.base == "ل" {
                    add(.pauseKeepsClear, i, String(localized: "The short pause keeps this letter from merging into the raa after it. Read it clearly, pause without a breath, then read on."), showing: unit.text)
                }
            }
            if unit.has(Self.noteRoundDot) {
                if unit.base == "ا" {
                    add(.softHamzah, i, String(localized: "The dot marks the second hamzah as softened: read it between a hamzah and an alif, without the full catch of a hamzah. This is the one word where Hafs always softens a hamzah."), showing: unit.text)
                } else {
                    add(.ishmam, i, String(localized: "The dot marks a damma that was dropped when the two noons merged. Hold the doubled noon and round the lips as if for a damma, with no sound of it. A second way is sound too: sound most of that damma, about two thirds of it, on the first noon."), showing: unit.text)
                }
            }
            if special == .fathaOrDamma, i == firstMine {
                add(.fathaOrDamma, i, String(localized: "Hafs reads the Daad of this word with a fatha or with a damma. Both are sound, and the fatha is given first."))
            }
            if special == .raaEitherWay, unit.base == "ر" {
                add(.raaEitherWay, i, String(localized: "This raa is read both ways. Light, because a kasra comes before it. Or heavy, because a heavy letter follows it in the word. The kasra under that heavy letter is why both are sound, and light is the better known."))
            }
        }

        // How the word starts. ٱلِٱسۡمُ (49:11) has two connecting alifs and two ways to begin.
        if special == .startOnAlifOrLaam, let first = mine.first(where: { units[$0].isLetter }) {
            add(.startEitherWay, first, String(localized: "Start this word in either of two ways. Read the connecting alif with a fatha and then the laam with its kasra, which is preferred. Or leave the alif out and start on the laam with its kasra."), showing: "ٱلِ")
        } else if let first = mine.first(where: { units[$0].isLetter }), units[first].has(Self.shadda) {
            // A word never begins on a doubled letter of its own: the shaddah is the merge from the
            // word before, which the mushaf marks across an ayah's end as well (لَّا opens 2:225).
            add(.startSingle, first, String(localized: "The shaddah is there only because the word before merges into this letter when you read on. Start on this word and the letter is read once."))
        } else if let first = mine.first(where: { units[$0].isLetter }), units[first].base == Character(Self.hamzatWasl),
           let codes = WaslSignStore.shared.codes(qiraah: nil, surah: surah, ayah: ayah, style: .dot) {
            let spaceWord = (text as NSString).substring(to: wordRange.location).unicodeScalars.filter { $0.value == 0x20 }.count
            let codeList = Array(codes.unicodeScalars)
            if spaceWord < codeList.count, (0x31...0x39).contains(codeList[spaceWord].value) {
                switch (Int(codeList[spaceWord].value) - 0x31) % 3 {
                case 0:
                    add(.startFatha, first, String(localized: "The connecting alif of al- is always read with a fatha."), showing: "أَ")
                case 1:
                    add(.startKasra, first, String(localized: "Read the connecting alif with a kasra."), showing: "إِ")
                default:
                    add(.startDamma, first, String(localized: "Read the connecting alif with a damma, because the third letter of the verb carries a damma."), showing: "أُ")
                }
            }
        }

        // How the word stops.
        let sounded = mine.filter(isRead)
        if let end = sounded.last {
            let ending = units[end]
            let endsOnAlif = ending.hasFathatan || ending.hasMeemFathatan
            if ending.base == "ة" {
                add(.stopTaaMarbootah, end, String(localized: "The taa marbuuTah is read as a haa with sukoon, and its vowel is dropped."))
            } else if endsOnAlif {
                add(.stopIwad, end, String(localized: "The tanween is dropped and an alif is held for two counts in its place."))
            } else if ending.has(Self.dammatayn, Self.kasratayn, Self.specialDammatayn, Self.specialKasratayn) {
                add(.stopTanweenDropped, end, String(localized: "The tanween is dropped and the last letter is read with a sukoon."))
            }
            // A doubled last letter stays doubled.
            if ending.has(Self.shadda), ending.base != "ة", !endsOnAlif {
                if ending.base == "ن" || ending.base == "م" {
                    add(.stopDoubled, end, String(localized: "The shaddah stays when you stop. Hold the nasal sound of the doubled letter for two counts, then end on a sukoon."))
                } else if let base = ending.base, TajweedRules.qalqalahLetters.contains(base) {
                    add(.stopDoubled, end, String(localized: "The shaddah stays when you stop. Press on the doubled letter, then let it bounce: this is the strongest bounce there is."))
                } else {
                    add(.stopDoubled, end, String(localized: "The shaddah stays when you stop. Press on the letter so that the doubling is clearly heard."))
                }
            }
            // The ayah's last word already wears these as colors (ending madd, qalqalah).
            let isLastWord = last.map { units[$0].word == word } ?? false
            // A raa that ends the word: HEAVY AND LIGHT gives its weight for reading on, and a stop
            // can turn it over. The ayah's last raa is weighed as stopped on already.
            if special == .stopRaaAfterDroppedYaa, ending.base == "ر" {
                add(.stopRaaEitherWay, end, String(localized: "When you stop on this raa it is read both ways: heavy by the rule, or light, because a yaa was dropped from the end of the word. Light is preferred."))
            } else if !isLastWord, ending.base == "ر", !endsOnAlif, let stopped = stoppedRaaCause(end, in: units) {
                let lightReadingOn = ending.has(Self.kasra, Self.kasratayn, Self.specialKasratayn)
                let heavyReadingOn = ending.has(Self.fatha, Self.damma, Self.dammatayn, Self.specialDammatayn)
                switch stopped.weight {
                case .heavy where lightReadingOn:
                    add(.stopRaaHeavy, end, String(localized: "Reading on, its kasra keeps this raa light. Stop on it and the kasra is not said, so what comes before the raa decides:") + " " + stopped.reason)
                case .light where heavyReadingOn:
                    add(.stopRaaLight, end, String(localized: "Reading on, its vowel makes this raa heavy. Stop on it and the vowel is not said, so what comes before the raa decides:") + " " + stopped.reason)
                case .either where heavyReadingOn:
                    add(.stopRaaEitherWay, end, String(localized: "When you stop on this raa it is read both ways, because a heavy letter with sukoon stands between it and the kasra. Heavy is preferred, as it is when reading on."))
                case .either where lightReadingOn:
                    add(.stopRaaEitherWay, end, String(localized: "When you stop on this raa it is read both ways, because a heavy letter with sukoon stands between it and the kasra. Light is preferred, as it is when reading on."))
                default:
                    break
                }
            }
            if !isLastWord, ending.isVowelled, !endsOnAlif {
                if let base = ending.base, TajweedRules.qalqalahLetters.contains(base) {
                    add(.stopQalqalah, end, String(localized: "The last letter loses its vowel and bounces."))
                }
                if sounded.count >= 2 {
                    let before = sounded[sounded.count - 2]
                    let carrier = units[before]
                    // A dagger alif is the long vowel too: on its own letter (ٱلرَّحۡمَٰنِ), or on a waw or
                    // yaa that only seats it (ٱلصَّلَوٰةَ).
                    let seatsDaggerAlif = (carrier.base == "و" || carrier.base == "ى")
                        && (previous(before).map { units[$0].has(Self.fatha) } ?? false)
                    let daggerMadd = carrier.has(Self.daggerAlif) && !carrier.has(Self.maddah)
                        && (carrier.has(Self.fatha) || seatsDaggerAlif)
                    if isMadd(before) || daggerMadd {
                        add(.stopMadd, before, String(localized: "The long vowel before the last letter may be held 2, 4 or 6 counts."))
                    } else if carrier.base == "و" || carrier.base == "ي", carrier.has(Self.sukoonUthmani),
                              let opener = previous(before), units[opener].has(Self.fatha) {
                        add(.stopLeen, before, String(localized: "The soft letter before the last letter may be held 2, 4 or 6 counts."))
                    }
                }
            }
        }
        // The two words with two ways to stop.
        if special == .stopOnYaaOrNoon, let end = sounded.last {
            add(.stopEitherWay, end, String(localized: "Reading on, the yaa is read with a fatha. When you stop, either keep the yaa as a long ee, or drop it and stop on the noon with a sukoon."))
        } else if special == .stopOnAlifOrLaam, let alif = mine.last(where: { units[$0].base == "ا" }) {
            add(.stopEitherWay, alif, String(localized: "Reading on, the last alif is not read. When you stop, either read it as a long aa, or drop it and stop on the laam with a sukoon."), showing: units[alif].text)
        }
        return notes
    }

    private struct TajweedProjection {
        let displayText: String
        let rawUTF16ToDisplayRange: [Range<Int>?]
        let fallbackDisplayRangeByRawUTF16: [NSRange?]
    }

    private func tajweedProjection(
        from rawText: String,
        requestedDisplayText: String?,
        cleanDisplayText: Bool,
        beginnerSpacing: Bool,
        removeArabicDots: Bool,
        waslCodes: String? = nil
    ) -> TajweedProjection {
        var projectedScalars = String.UnicodeScalarView()
        projectedScalars.reserveCapacity(rawText.unicodeScalars.count * (beginnerSpacing ? 2 : 1))
        // Hamzat al-wasl in the dot notation (WaslSigns.swift): one code per word, applied to the
        // word's first U+0671 exactly as `displayArabicText` applies it, so the projected text stays
        // byte-identical to the row's. Words are counted over the same U+0020 gaps the splice uses.
        let codes: [Character] = waslCodes.map(Array.init) ?? []
        var wordIndex = 0
        var waslaSeenInWord = false

        let rawUTF16Count = rawText.utf16.count
        var rawUTF16ToDisplayRange = [Range<Int>?](repeating: nil, count: rawUTF16Count)
        var fallbackDisplayRangeByRawUTF16 = [NSRange?](repeating: nil, count: rawUTF16Count)

        var rawUTF16Offset = 0
        var displayUTF16Offset = 0
        // Beginner spacing goes BETWEEN emitting clusters, never after the last one - every caller
        // builds its display text with `joined(separator: " ")`, and the projection must come out
        // byte-identical to it or every consumer that aligns the two by offset (the mushaf page's
        // justification transplant, word-by-word's equality check) drifts by the stray trailing space.
        var pendingBeginnerSpacer = false
        var previousScalar: UnicodeScalar?

        for character in rawText {
            let clusterRawStart = rawUTF16Offset
            let clusterDisplayStart = displayUTF16Offset
            var primaryRange: NSRange?
            var emittedVisibleClusterContent = false

            // Beginner Mode writes a laam alif's أٓ out as ءَ ا, exactly as `String.beginnerSpaced`
            // does (only when the seat and the madd sign both survive, so with the marks and dots
            // shown). Both raw units map onto the alif, so the madd's colour lands there and the
            // hamza stays plain.
            if beginnerSpacing, !cleanDisplayText, !removeArabicDots, character == String.beginnerMaddSeat {
                if pendingBeginnerSpacer {
                    projectedScalars.append(" ")
                    displayUTF16Offset += 1
                }
                for scalar in String.beginnerMaddWrittenOut.unicodeScalars.dropLast() {
                    projectedScalars.append(scalar)
                    displayUTF16Offset += utf16Length(of: scalar)
                }
                let alif = UnicodeScalar(0x0627)!
                let alifStart = displayUTF16Offset
                projectedScalars.append(alif)
                displayUTF16Offset += 1
                let rawLength = character.utf16.count
                for rawUnit in clusterRawStart..<(clusterRawStart + rawLength) where rawUnit < rawUTF16Count {
                    rawUTF16ToDisplayRange[rawUnit] = alifStart..<displayUTF16Offset
                    fallbackDisplayRangeByRawUTF16[rawUnit] = NSRange(location: alifStart, length: 1)
                }
                rawUTF16Offset += rawLength
                pendingBeginnerSpacer = true
                continue
            }

            for scalar in String(character).unicodeScalars {
                let rawLength = utf16Length(of: scalar)
                let outScalars: [UnicodeScalar]
                if scalar.value == 0x20 {
                    wordIndex += 1
                    waslaSeenInWord = false
                    outScalars = displayScalars(for: scalar, after: previousScalar, cleanDisplayText: cleanDisplayText, removeArabicDots: removeArabicDots)
                } else if scalar == WaslSignTransform.wasla, !cleanDisplayText, wordIndex < codes.count,
                          let expansion = WaslSignTransform.expansion(forCode: codes[wordIndex]) {
                    // the word's first wasla takes the join vowel and the start sign; a later one is bare
                    let shaped = waslaSeenInWord ? [WaslSignTransform.alef] : expansion
                    outScalars = removeArabicDots ? shaped.map { dotlessArabicScalar($0) } : shaped
                    waslaSeenInWord = true
                } else {
                    outScalars = displayScalars(for: scalar, after: previousScalar, cleanDisplayText: cleanDisplayText, removeArabicDots: removeArabicDots)
                }
                if pendingBeginnerSpacer, !outScalars.isEmpty {
                    projectedScalars.append(" ")
                    displayUTF16Offset += 1
                    pendingBeginnerSpacer = false
                }
                let outStart = displayUTF16Offset

                for outScalar in outScalars {
                    projectedScalars.append(outScalar)
                    displayUTF16Offset += utf16Length(of: outScalar)
                }

                if displayUTF16Offset > outStart {
                    emittedVisibleClusterContent = true
                    let displayRange = outStart..<displayUTF16Offset
                    for rawUnit in rawUTF16Offset..<(rawUTF16Offset + rawLength) where rawUnit < rawUTF16ToDisplayRange.count {
                        rawUTF16ToDisplayRange[rawUnit] = displayRange
                    }
                    if primaryRange == nil, isArabicLetterScalar(scalar) {
                        primaryRange = NSRange(location: outStart, length: displayUTF16Offset - outStart)
                    }
                }

                rawUTF16Offset += rawLength
                previousScalar = scalar
            }

            if beginnerSpacing, emittedVisibleClusterContent {
                pendingBeginnerSpacer = true
            }

            let fallback: NSRange?
            if let primaryRange {
                fallback = primaryRange
            } else if displayUTF16Offset > clusterDisplayStart {
                fallback = NSRange(location: clusterDisplayStart, length: displayUTF16Offset - clusterDisplayStart)
            } else {
                fallback = nil
            }

            for rawUnit in clusterRawStart..<rawUTF16Offset where rawUnit < fallbackDisplayRangeByRawUTF16.count {
                fallbackDisplayRangeByRawUTF16[rawUnit] = fallback
            }
        }

        let projectedText = String(projectedScalars)
        return TajweedProjection(
            displayText: projectedText == requestedDisplayText ? (requestedDisplayText ?? projectedText) : projectedText,
            rawUTF16ToDisplayRange: rawUTF16ToDisplayRange,
            fallbackDisplayRangeByRawUTF16: fallbackDisplayRangeByRawUTF16
        )
    }

    private func projectedPaintIndices(
        for rawRange: NSRange,
        projection: TajweedProjection?,
        rawWaqfUTF16Skip: Set<Int>
    ) -> [Int] {
        guard let projection else {
            let lo = rawRange.location
            let hi = rawRange.location + rawRange.length
            guard hi >= lo else { return [] }
            return Array(lo..<hi)
        }

        var indices = Set<Int>()
        let lo = max(0, rawRange.location)
        let hi = min(projection.rawUTF16ToDisplayRange.count, rawRange.location + rawRange.length)
        guard hi > lo else { return [] }

        for rawIndex in lo..<hi where !rawWaqfUTF16Skip.contains(rawIndex) {
            if let displayRange = projection.rawUTF16ToDisplayRange[rawIndex] {
                for displayIndex in displayRange { indices.insert(displayIndex) }
            }
        }

        if indices.isEmpty {
            for rawIndex in lo..<hi where !rawWaqfUTF16Skip.contains(rawIndex) {
                guard let fallback = projection.fallbackDisplayRangeByRawUTF16[rawIndex] else { continue }
                let end = fallback.location + fallback.length
                for displayIndex in fallback.location..<end { indices.insert(displayIndex) }
            }
        }

        return indices.sorted()
    }

    private func displayScalars(for scalar: UnicodeScalar, after previous: UnicodeScalar?, cleanDisplayText: Bool, removeArabicDots: Bool) -> [UnicodeScalar] {
        let visibleScalar: UnicodeScalar?
        if cleanDisplayText {
            switch scalar.value {
            case 0x0671:
                visibleScalar = UnicodeScalar(0x0627)!
            default:
                visibleScalar = shouldStripForCleanArabic(scalar) ? nil : scalar
            }
        } else {
            visibleScalar = scalar
        }

        guard var out = visibleScalar else { return [] }
        // Dots go whether or not the tashkeel does: "dots hidden, tashkeel shown" is the early
        // manuscript stage the option exists for (with the old `cleanDisplayText &&` the
        // projection kept every dot there, while the plain row dropped them).
        if removeArabicDots {
            out = ArabicRasm.dotless(out, after: previous)
        }
        return [out]
    }

    private func shouldStripForCleanArabic(_ scalar: UnicodeScalar) -> Bool {
        switch scalar.value {
        case 0x064B...0x065F:
            return true
        case 0x06D6...0x06ED:
            return true
        case 0x0670, 0x0674:
            return true
        default:
            return false
        }
    }

    private func isArabicLetterScalar(_ scalar: UnicodeScalar) -> Bool {
        let v = scalar.value
        return (0x0621...0x063A).contains(v) || (0x0641...0x064A).contains(v) || v == 0x0671
    }

    /// The shared table (`ArabicRasm.dotless`, Globals.swift), which `removingArabicDots` also maps
    /// through: one table, so the projection and the string transform stay in lockstep.
    private func dotlessArabicScalar(_ scalar: UnicodeScalar) -> UnicodeScalar {
        ArabicRasm.dotless(scalar)
    }

    private func platformLabelColor() -> AnyObject {
        #if canImport(UIKit)
        #if os(watchOS)
        return UIColor(Color.primary)
        #else
        return UIColor.label
        #endif
        #elseif canImport(AppKit)
        return NSColor.labelColor
        #else
        return Color.primary as AnyObject
        #endif
    }

    private func platformTajweedColor(_ color: Color) -> AnyObject {
        #if canImport(UIKit)
        return UIColor(color)
        #elseif canImport(AppKit)
        return NSColor(color)
        #else
        return color as AnyObject
        #endif
    }

    private static func utf16IndicesOfWaqfOrnaments(in text: String) -> Set<Int> {
        var out = Set<Int>()
        var offset = 0
        for ch in text {
            let s = String(ch)
            var scalarOffset = offset
            for sc in s.unicodeScalars {
                let hit = TajweedRules.shouldSkipWaqfColoring(sc)
                if hit {
                    let len = sc.utf16.count
                    for j in 0..<len { out.insert(scalarOffset + j) }
                }
                scalarOffset += sc.utf16.count
            }
            offset += s.utf16.count
        }
        return out
    }

    private func collectMaddAndWaslPaintOps(surah: Int, ayah: Int, text: String, clusters: [CharacterClusterInfo], into ops: inout [PaintOp]) {
        let words = wordClusterRanges(clusters: clusters)
        // An opening's letters spelled out by name (the reader's Actual Pronunciation line, the one text painted
        // as surah 0 ayah 0): its last name is not a word stopped on. The sukoon ending مِيٓمۡ is the letter's
        // own, so the long vowel before it is the six-count Madd Lazim its sign says, never the stopping madd
        // (Abu, 2026-12-25: "the meem isn't made lazim its madd tabee why??").
        let spelledOutLetters = surah == 0 && ayah == 0
        let finalAaridCarrier = spelledOutLetters ? nil : finalWordMaddAaridCarrierIndex(words: words, clusters: clusters)

        // A lone madd letter at the very end of the last word of the ayah (e.g. the final آ in أَقۡفَالُهَآ)
        // is read as a natural 2-count madd at waqf, not madd lazim. Don't highlight it - except in the
        // muqatta'at openings, where a final maddah letter genuinely is madd lazim (e.g. صٓ, نٓ).
        let muqattaatOpening = TajweedRules.surahsOpeningMuqattaat.contains(surah)
            && (ayah == 1 || (surah == 42 && ayah == 2))
        let ayahFinalMaddNaturalIndex: Int? = muqattaatOpening || spelledOutLetters
            ? nil
            : indexOfFinalPronouncedArabicLetterCluster(clusters: clusters)

        if isVisible(.maddNaturalMiniature) {
            appendScalarPaintOps(
                text: text,
                scalars: [Self.daggerAlif.value],
                priority: PaintPriority.maddNatural2MiniatureScalars,
                category: .maddNaturalMiniature,
                into: &ops
            )
            // The silah ۥ / ۦ on an ayah's LAST letter (عِظَامَهُۥ 75:3, بِيَمِينِهِۦ 84:7) is not read at the
            // stop, and every ayah end is painted as a stop; those 26 were painted as a two-count madd
            // (2026-10-04). Anywhere else in the ayah it is read, and painted. Both marks are modifier
            // letters, so each is a cluster of its own AFTER that letter: the range runs to the end.
            appendScalarPaintOps(
                text: text,
                scalars: [Self.smallWaw.value, Self.smallYeh.value],
                priority: PaintPriority.maddNatural2MiniatureScalars,
                category: .maddNaturalMiniature,
                outside: indexOfFinalArabicLetterCluster(clusters: clusters).map {
                    clusters[$0].utf16Range.lowerBound..<text.utf16.count
                },
                into: &ops
            )

            // Small high yeh (ۧ) sits on a tatweel (e.g. ـۧ in ٱلنَّبِيِّـۧنَ) and the font won't paint a
            // foreground color onto the bare mark, so color the whole carrier cluster instead, so it's
            // actually visible.
            for cluster in clusters where clusterHasSmallHighYehMaddMark(cluster) {
                for range in smallHighYehMaddPaintRanges(in: cluster) {
                    appendPaintOpIfVisible(
                        range: range,
                        priority: PaintPriority.maddNatural2MiniatureScalars,
                        category: .maddNaturalMiniature,
                        into: &ops
                    )
                }
            }
        }

        appendExplicitMaddahPaintOps(text: text, clusters: clusters, words: words, finalAaridCarrier: finalAaridCarrier, ayahFinalNaturalIndex: ayahFinalMaddNaturalIndex, spelledOutLetters: spelledOutLetters, into: &ops)

        // لِيَسُـُٔواْ (17:7): a long uu before the hamza, which this text leaves out of its characters and the mushaf's
        // face draws over the tatweel, a small waaw under its madd sign (`Scripts/patch_word_ligature_colors.py`).
        if isVisible(.maddConnected) {
            for index in clusters.indices where carriesUnwrittenLongUu(clusters: clusters, index: index) {
                guard let range = scalarRange(in: clusters[index], scalar: Self.tatweel) else { continue }
                ops.append(PaintOp(range: range, priority: PaintPriority.explicitMaddConnected, category: .maddConnected))
            }
        }

        if isVisible(.maddNecessary) {
            for index in clusters.indices where isLazimCombinedAlifCluster(clusters[index]) {
                if index == finalAaridCarrier { continue }
                if hasMiniatureMaddScalar(clusters[index]) { continue }
                if strongerMaddRuleCovers(range: nsRange(for: clusters[index]), ops: ops) { continue }
                ops.append(PaintOp(range: nsRange(for: clusters[index]), priority: PaintPriority.maddNecessary6, category: .maddNecessary))
            }
            // Three more Lazim loops stood here until 2026-10-04: alif + maddah after an istila letter,
            // waw + maddah before a silent alif, and any maddah in ayah 1 of a muqatta'at surah. Each
            // painted whatever maddah the explicit pass above had not covered, so hiding Madd Munfasil
            // or Madd Muttasil in the legend turned those sites dark red, and the waw loop had no true
            // site at all: its 522 sites are all munfasil, bar the ayah-final one of 20:92, which is a
            // two-count madd at the stop. `appendExplicitMaddahPaintOps` and
            // `appendMuqattaatMaddLazimPaintOps` between them already paint every one of the 148
            // Lazim sites of the Hafs text.
        }

        if isVisible(.maddConnected) {
            for w in words {
                let lo = w.lowerBound, hi = w.upperBound
                guard hi - lo >= 3 else { continue }
                for i in lo..<(hi - 1) {
                    if isLastMeaningfulWord(w, in: words, clusters: clusters) { continue }
                    if hasMiniatureMaddScalar(clusters[i]) { continue }
                    if isLazimWawThenAlifSukoon(clusters: clusters, wawIndex: i) { continue }
                    if isLazimCombinedAlifCluster(clusters[i]) { continue }
                    guard isNaturalMaddCarrier(clusters: clusters, index: i, wordStart: lo) else { continue }
                    guard i + 1 < hi, hasStandardSukoon(clusters[i + 1]) else { continue }
                    var foundHamza = false
                    var k = i + 2
                    while k < hi {
                        if isHamzaCarrier(clusters[k]) { foundHamza = true; break }
                        k += 1
                    }
                    if foundHamza {
                        appendNaturalMaddPaintOps(
                            clusters: clusters,
                            index: i,
                            priority: PaintPriority.maddConnected,
                            category: .maddConnected,
                            into: &ops
                        )
                    }
                }
            }
        }

        if isVisible(.maddSeparated) {
            for wi in words.indices.dropLast() {
                let w1 = words[wi], w2 = words[wi + 1]
                guard w1.upperBound - w1.lowerBound >= 2 else { continue }
                let pen = w1.upperBound - 2
                let last = w1.upperBound - 1
                if hasMiniatureMaddScalar(clusters[pen]) || hasMiniatureMaddScalar(clusters[last]) { continue }
                if isLazimWawThenAlifSukoon(clusters: clusters, wawIndex: pen) { continue }
                if isLazimCombinedAlifCluster(clusters[last]) { continue }
                guard isNaturalMaddCarrier(clusters: clusters, index: pen, wordStart: w1.lowerBound) else { continue }
                guard hasStandardSukoon(clusters[last]) else { continue }
                let firstNext = w2.lowerBound
                guard firstNext < clusters.count, isHamzaCarrier(clusters[firstNext]) else { continue }
                appendNaturalMaddPaintOps(
                    clusters: clusters,
                    index: pen,
                    priority: PaintPriority.maddSeparated,
                    category: .maddSeparated,
                    into: &ops
                )
            }
        }

        // No fallback here any more (2026-10-04). It painted every maddah the passes above left
        // uncovered as Madd Lazim, which undid the two-count classes (madd badal, a madd letter at
        // a stop) and recoloured 2,308 munfasil or 1,567 muttasil sites as Lazim the moment their
        // own category was hidden. `explicitMaddahCategory` classifies every maddah; a class the
        // reader has hidden stays unpainted.

        if isVisible(.maddSukoon),
           let finalCarrier = finalAaridCarrier,
           !strongerMaddRuleCoversCluster(index: finalCarrier, ops: ops, clusters: clusters) {
            appendAaridMaddPaintOps(
                clusters: clusters,
                index: finalCarrier,
                priority: PaintPriority.maddAaridLisSukoon,
                category: .maddSukoon,
                into: &ops
            )
        }

        if isVisible(.maddNatural) {
            for w in words {
                let lo = w.lowerBound, hi = w.upperBound
                for i in lo..<hi {
                    if i == finalAaridCarrier { continue }
                    if isFinalFathataynSilentAlifMadd(clusters: clusters, index: i) {
                        // Madd 'iwad: at the END of the ayah (waqf) the tanwin fath is dropped and the final
                        // alif / alif-maqsura IS pronounced as a 2-count natural madd, so colour it (not
                        // silent). Mid-ayah those alifs stay silent. Covers both fathatayn forms (ً 064B and
                        // Uthmani ٗ 0657) via hasFathatayn, for alif and alif-maqsura.
                        if strongerMaddRuleCoversCluster(index: i, ops: ops, clusters: clusters) { continue }
                        appendLetterOnlyMaddPaintOps(
                            clusters: clusters,
                            index: i,
                            priority: PaintPriority.maddNatural2,
                            category: .maddNatural,
                            into: &ops
                        )
                        continue
                    }
                    guard shouldOfferNaturalMadd2(clusters: clusters, index: i, wordStart: lo) else { continue }
                    if strongerMaddRuleCoversCluster(index: i, ops: ops, clusters: clusters) { continue }
                    appendNaturalMaddPaintOps(
                        clusters: clusters,
                        index: i,
                        priority: PaintPriority.maddNatural2,
                        category: .maddNatural,
                        into: &ops
                    )
                }
            }
        }

        if isVisible(.hamzatWaslSilent),
           let firstContentUTF16 = utf16StartOfFirstNonWhitespace(clusters: clusters) {
            for index in clusters.indices where clusters[index].contains(Self.hamzatWasl) {
                let cl = clusters[index]
                if cl.utf16Range.lowerBound > firstContentUTF16 {
                    ops.append(PaintOp(range: nsRange(for: cl), priority: PaintPriority.hamzatWaslSilent, category: .hamzatWaslSilent))
                }
            }
        }

        // The other silent letters share the wasl's grey and its priority (the grey must win over a madd
        // rule claiming the same letter), but they are "Written but Not Pronounced", not a joining
        // hamzah: painted under `.hamzatWaslSilent` until 2026-10-12, the word card called 4,172 of them
        // (3,722 alifs, 439 waws, 11 yas) "Joining Hamzah". Their own legend switch gates them now.
        if isVisible(.droppedLetter) {
            // Standard sukun (ْ) on و / ي / ا: silent (not read); Uthmani ۡ (U+06E1) is excluded so وۡ can still be a madd carrier.
            for cl in clusters {
                guard hasStandardSukoon(cl), !hasUthmaniSukoon(cl) else { continue }
                if cl.contains(Self.hamzatWasl) { continue }
                guard let base = cl.primaryArabicLetter else { continue }
                let silentCarrier = base == "و" || isYaBase(cl) || (base == "ا" && isBareAlifForMadd(cl))
                guard silentCarrier else { continue }
                ops.append(PaintOp(range: nsRange(for: cl), priority: PaintPriority.hamzatWaslSilent, category: .droppedLetter))
            }

            // Waw carrying a dagger-alif can be either pronounced or silent depending on attached voweling.
            // Keep pronounced cases (e.g. صَلَوَٰتِهِمۡ) untouched; only gray the silent-form waw.
            for cl in clusters {
                guard cl.primaryArabicLetter == "و", cl.contains(Self.daggerAlif) else { continue }
                guard !hasArabicVowelOnCluster(cl), !hasShadda(cl), !hasStandardSukoon(cl), !hasUthmaniSukoon(cl) else {
                    continue
                }
                guard let wawLetterRange = primaryArabicLetterScalarRange(in: cl) else { continue }
                ops.append(PaintOp(range: wawLetterRange, priority: PaintPriority.hamzatWaslSilent, category: .droppedLetter))
            }
        }
    }

    /// Necessary / sukoon / separated / connected madd already paint this cluster; skip natural madd.
    private func strongerMaddRuleCoversCluster(index: Int, ops: [PaintOp], clusters: [CharacterClusterInfo]) -> Bool {
        let r = nsRange(for: clusters[index])
        return strongerMaddRuleCovers(range: r, ops: ops)
    }

    private func strongerMaddRuleCovers(range: NSRange, ops: [PaintOp]) -> Bool {
        let blocking: Set<TajweedLegendCategory> = [.maddNecessary, .maddSukoon, .maddSeparated, .maddConnected]
        for op in ops where blocking.contains(op.category) {
            let olo = op.range.location, ohi = olo + op.range.length
            if range.location < ohi && range.location + range.length > olo { return true }
        }
        return false
    }

    private func appendExplicitMaddahPaintOps(text: String, clusters: [CharacterClusterInfo], words: [Range<Int>], finalAaridCarrier: Int?, ayahFinalNaturalIndex: Int?, spelledOutLetters: Bool = false, into ops: inout [PaintOp]) {
        let hukmiOverrideIndices = hukmiMunfasilOverrideClusterIndices(clusters: clusters, words: words)
        for index in clusters.indices where hasMaddah(clusters[index]) {
            if index == finalAaridCarrier { continue }
            if hasMiniatureMaddMark(clusters[index]) { continue }
            // In an opening's letters spelled out by name, the madd sign is written on exactly the names held six
            // counts (`Muqattaat`), and a name's last letter is left bare where it merges or hides into the next
            // name (سِيٓن مِيٓمۡ), which the walk for a sukoon below would read as an ordinary two-count vowel.
            var classification = spelledOutLetters
                ? (category: TajweedLegendCategory.maddNecessary, priority: PaintPriority.explicitMaddNecessary)
                : explicitMaddahCategory(
                    clusters: clusters,
                    index: index,
                    allowHukmiMunfasilOverride: hukmiOverrideIndices.contains(index)
                )
            // Ayah-final lone madd letter: read as natural madd at waqf, not the highlighted madd lazim catch-all.
            if index == ayahFinalNaturalIndex, classification.category == .maddNecessary {
                classification = (.maddNatural, PaintPriority.maddNatural2)
            }
            guard isVisible(classification.category) else { continue }
            appendSpecialMaddPaintOps(
                text: text,
                range: nsRange(for: clusters[index]),
                priority: classification.priority,
                category: classification.category,
                into: &ops
            )
        }
    }

    /// Cluster indices that belong to a `proper_words` (hukmī munfaṣil) exact-match word, so the superscript
    /// madd carrier + same-word hamzah inside them is reclassified munfaṣil instead of muttaṣil.
    private func hukmiMunfasilOverrideClusterIndices(clusters: [CharacterClusterInfo], words: [Range<Int>]) -> Set<Int> {
        guard !Self.hukmiMunfasilProperWords.isEmpty else { return [] }
        var result = Set<Int>()
        for word in words {
            let wordText = word.map { clusters[$0].text }.joined().precomposedStringWithCanonicalMapping
            if Self.hukmiMunfasilProperWords.contains(wordText) {
                result.formUnion(word)
            }
        }
        return result
    }

    private func explicitMaddahCategory(
        clusters: [CharacterClusterInfo],
        index: Int,
        allowHukmiMunfasilOverride: Bool = false
    ) -> (category: TajweedLegendCategory, priority: Int) {
        let hasTashkeelMaddCarrier = scalarRange(in: clusters[index], scalar: Self.daggerAlif) != nil ||
            scalarRange(in: clusters[index], scalar: Self.smallWaw) != nil ||
            scalarRange(in: clusters[index], scalar: Self.smallYeh) != nil ||
            scalarRange(in: clusters[index], scalar: Self.smallHighYeh) != nil

        if index + 1 < clusters.count,
           !isWhitespaceOnly(clusters[index + 1]),
           hasShadda(clusters[index + 1]) {
            return (.maddNecessary, PaintPriority.explicitMaddNecessary)
        }

        var sawWordBreak = false
        var scanIndex = index + 1
        while scanIndex < clusters.count {
            let cluster = clusters[scanIndex]
            if isWhitespaceOnly(cluster) {
                sawWordBreak = true
                scanIndex += 1
                continue
            }
            if shouldIgnoreForExplicitMaddahScan(cluster) {
                scanIndex += 1
                continue
            }
            // Check hamza before the Arabic-letter guard so tatweel+hamza (e.g. ـَٔ) is caught as muttasil.
            if isHamzaCarrier(cluster) {
                if sawWordBreak {
                    return (.maddSeparated, PaintPriority.explicitMaddSeparated)
                }
                // Exception: in the `proper_words` hukmī munfaṣil words, a superscript madd carrier
                // (dagger-alif / small-waw / small-yeh) followed by a hamzah in the SAME written word is
                // recited as madd munfaṣil, not muttaṣil. Only the superscript-carrier sequence is
                // overridden - a real madd letter + hamzah in these words stays muttaṣil.
                if allowHukmiMunfasilOverride, hasTashkeelMaddCarrier {
                    return (.maddSeparated, PaintPriority.explicitMaddSeparated)
                }
                return (.maddConnected, PaintPriority.explicitMaddConnected)
            }
            guard cluster.primaryArabicLetter != nil else {
                scanIndex += 1
                continue
            }
            break
        }

        if hasTashkeelMaddCarrier {
            return (.maddNaturalMiniature, PaintPriority.maddNatural2MiniatureScalars)
        }

        // No hamza and no shadda right after it. This used to return Madd Lazim for everything
        // that got here, which painted the madd badal أٓ (ٱلۡأٓخِرَةِ 2:4, لِأٓدَمَ 2:34, 277 sites) and
        // ضَلُّوٓاْ at 20:92 as a six-count madd (2026-10-04). Only a sukoon after the madd makes it
        // lazim; the rest are two counts.
        if maddahIsLazim(clusters: clusters, index: index) {
            return (.maddNecessary, PaintPriority.explicitMaddNecessary)
        }
        return (.maddNatural, PaintPriority.maddNatural2)
    }

    /// Whether a maddah that no hamza and no immediate shadda follows is still Madd Lazim: it rides
    /// a muqatta'at letter (any base other than a madd letter or the badal أ), or the first marked
    /// letter after it in the same word carries a shadda or a sukoon. The walk steps over unmarked
    /// letters, which is the silent lam of ٱل in ءَآللَّهُ (10:59, 27:59) and ءَآلذَّكَرَيۡنِ (6:143, 6:144);
    /// the sukoon case is ءَآلۡـَٰٔنَ (10:51, 10:91).
    private func maddahIsLazim(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        if let base = clusters[index].primaryArabicLetter,
           !(base == "ا" || base == "و" || base == "ي" || base == "ى" || base == "أ") {
            return true
        }
        var next = index + 1
        while next < clusters.count {
            let cluster = clusters[next]
            if isWhitespaceOnly(cluster) { return false }
            guard cluster.primaryArabicLetter != nil else {
                next += 1
                continue
            }
            if hasShadda(cluster) || hasUthmaniSukoon(cluster) { return true }
            if !hasAnyTashkeel(cluster) {
                next += 1
                continue
            }
            return false
        }
        return false
    }

    private func hasMiniatureMaddMark(_ cluster: CharacterClusterInfo) -> Bool {
        // If the miniature mark carries an explicit maddah (U+0653), treat it as explicit madd - not natural.
        guard !cluster.contains(Self.maddah) else { return false }
        return hasMiniatureMaddScalar(cluster)
    }

    private func hasMiniatureMaddScalar(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.contains(Self.daggerAlif) || cluster.contains(Self.smallWaw) || cluster.contains(Self.smallYeh) || cluster.contains(Self.smallHighYeh)
    }

    private func shouldIgnoreForExplicitMaddahScan(_ cluster: CharacterClusterInfo) -> Bool {
        if cluster.contains(Self.hamzatWasl) { return true }
        guard let base = cluster.primaryArabicLetter else { return false }
        if hasStandardSukoon(cluster) {
            if base == "و" || isYaBase(cluster) || isBareAlifForMadd(cluster) {
                return true
            }
        }
        if !hasAnyTashkeel(cluster) {
            return true
        }
        return false
    }

    private func appendTafkhimPaintOps(clusters: [CharacterClusterInfo], index: Int, into ops: inout [PaintOp]) {
        let cluster = clusters[index]
        let tanweenScalars: Set<UInt32> = [
            Self.fathatayn.value,
            Self.dammatayn.value,
            Self.kasratayn.value,
            Self.specialFathatayn.value,
            Self.specialDammatayn.value,
            Self.specialKasratayn.value,
        ]
        let priority = cluster.primaryArabicLetter == "ر" && indexOfFinalPronouncedArabicLetterCluster(clusters: clusters) == index
            ? PaintPriority.finalRaaTafkhim
            : PaintPriority.tafkhim

        // Always color the Arabic base letter.
        var letterRange: NSRange?
        var offset = cluster.utf16Range.lowerBound
        for scalar in cluster.text.unicodeScalars {
            let length = utf16Length(of: scalar)
            let v = scalar.value
            if (0x0621...0x063A).contains(v) || (0x0641...0x064A).contains(v) || v == 0x0671 {
                letterRange = NSRange(location: offset, length: length)
                break
            }
            offset += length
        }
        guard let letterRange else { return }
        ops.append(PaintOp(range: letterRange, priority: priority, category: .tafkhim))

        // Ayah-final pronounced heavy letter → letter only (tashkeel is silent at waqf).
        if indexOfFinalPronouncedArabicLetterCluster(clusters: clusters) == index { return }

        // Otherwise: color all non-tanween tashkeel scalars on this cluster too.
        offset = cluster.utf16Range.lowerBound
        for scalar in cluster.text.unicodeScalars {
            let length = utf16Length(of: scalar)
            if TajweedRules.tashkeelScalars.contains(scalar.value) && !tanweenScalars.contains(scalar.value) {
                ops.append(PaintOp(
                    range: NSRange(location: offset, length: length),
                    priority: priority,
                    category: .tafkhim
                ))
            }
            offset += length
        }
    }

    /// True when no Arabic letter follows in the same word (next non-decoration, non-whitespace is whitespace or end of ayah).
    private func isClusterWordFinal(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        var next = index + 1
        while next < clusters.count {
            let cl = clusters[next]
            if isWhitespaceOnly(cl) { return true }
            if cl.primaryArabicLetter != nil { return false }
            next += 1
        }
        return true // end of ayah
    }

    private func appendNaturalMaddPaintOps(
        clusters: [CharacterClusterInfo],
        index: Int,
        priority: Int,
        category: TajweedLegendCategory,
        into ops: inout [PaintOp]
    ) {
        let cluster = clusters[index]
        let skipScalars: Set<UInt32> = [Self.daggerAlif.value, Self.smallWaw.value, Self.smallYeh.value, Self.smallHighYeh.value]
        var u = cluster.utf16Range.lowerBound
        for s in cluster.text.unicodeScalars {
            if !skipScalars.contains(s.value) {
                let len = utf16Length(of: s)
                ops.append(PaintOp(range: NSRange(location: u, length: len), priority: priority, category: category))
            }
            u += utf16Length(of: s)
        }
    }

    private func appendLetterOnlyMaddPaintOps(
        clusters: [CharacterClusterInfo],
        index: Int,
        priority: Int,
        category: TajweedLegendCategory,
        into ops: inout [PaintOp]
    ) {
        let cluster = clusters[index]
        let range = primaryArabicLetterScalarRange(in: cluster) ?? nsRange(for: cluster)
        ops.append(PaintOp(range: range, priority: priority, category: category))
    }

    private func appendAaridMaddPaintOps(
        clusters: [CharacterClusterInfo],
        index: Int,
        priority: Int,
        category: TajweedLegendCategory,
        into ops: inout [PaintOp]
    ) {
        let cluster = clusters[index]
        if hasMiniatureMaddScalar(cluster) {
            let small = smallHighYehMaddPaintRanges(in: cluster)
            for range in small.isEmpty ? specialMaddScalarRanges(in: cluster) : small {
                ops.append(PaintOp(range: range, priority: priority, category: category))
            }
        } else {
            ops.append(PaintOp(range: nsRange(for: cluster), priority: priority, category: category))
        }
    }

    private func utf16Length(of scalar: UnicodeScalar) -> Int {
        scalar.value > 0xFFFF ? 2 : 1
    }

    /// The small alif of فَٱدَّٰرَٰءۡتُمۡ (2:72) only seats the hamza after it: it is read raʾ, for no long vowel comes
    /// before a hamza with a sukoon inside a word. The one such place in the Hafs text.
    private func daggerAlifUnderAStillHamza(in text: String) -> Int? {
        let units = Array(text.utf16)
        guard units.count > 3 else { return nil }
        for index in 0..<(units.count - 3)
        where units[index] == 0x0670 && units[index + 1] == 0x0621 && units[index + 2] == 0x06E1 && units[index + 3] != 0x20 {
            return index
        }
        return nil
    }

    /// A tatweel that carries a hamza with a damma, straight after a damma: read with a long uu between them.
    private func carriesUnwrittenLongUu(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        guard index > 0, !isWhitespaceOnly(clusters[index - 1]) else { return false }
        let cluster = clusters[index]
        return cluster.contains(Self.tatweel) && cluster.contains(Self.hamzaAbove) && cluster.contains(Self.damma)
            && clusters[index - 1].contains(Self.damma)
    }

    private func appendScalarPaintOps(
        text: String,
        scalars: [UInt32],
        priority: Int,
        category: TajweedLegendCategory,
        outside excluded: Range<Int>? = nil,
        into ops: inout [PaintOp]
    ) {
        let want = Set(scalars)
        var u16 = 0
        for s in text.unicodeScalars {
            let w = utf16Length(of: s)
            if want.contains(s.value), !(excluded?.contains(u16) ?? false) {
                ops.append(PaintOp(range: NSRange(location: u16, length: w), priority: priority, category: category))
            }
            u16 += w
        }
    }

    private func isWhitespaceOnly(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.text.allSatisfy { $0.isWhitespace }
    }

    /// Uthmani end-of-ayah marker and similar ornaments (not a spoken letter).
    private func isAyahEndOrDecorativeCluster(_ cluster: CharacterClusterInfo) -> Bool {
        guard let v = cluster.base?.unicodeScalars.first?.value else { return false }
        switch v {
        case 0x06DD: return true // ۝ end of ayah
        // ۞ start of rub el hizb. Listed as U+061E (the triple-dot punctuation, which the text never
        // uses) until 2026-10-12, so the 199 ayahs opening with the ornament counted it as content.
        case 0x06DE: return true
        default: return false
        }
    }

    /// True when the cluster is only U+06E1 (Uthmani sukun mark), optional VS / whitespace.
    private func clusterIsOnlyUthmaniSukoonMark(_ cluster: CharacterClusterInfo) -> Bool {
        var found = false
        for s in cluster.text.unicodeScalars {
            if s.value == Self.sukoonUthmani.value {
                found = true
                continue
            }
            if s.value == 0xFE0E || s.value == 0xFE0F { continue }
            if CharacterSet.whitespacesAndNewlines.contains(UnicodeScalar(s.value)!) { continue }
            return false
        }
        return found
    }

    /// Appends qalqalah PaintOps for one cluster using separate scalar-level ops (never NSUnionRange).
    /// - Sukoon case: letter op + sukoon scalar op
    /// - Shaddah case: letter op + shaddah scalar op  (nothing else between them)
    /// - Verse-final / no mark: letter op only
    private func appendQalqalahClusterPaintOps(
        clusters: [CharacterClusterInfo],
        index i: Int,
        priority: Int,
        into ops: inout [PaintOp]
    ) {
        let cl = clusters[i]

        // Always color the Arabic letter scalar itself.
        let letterRange = primaryArabicLetterScalarRange(in: cl) ?? NSRange(location: cl.utf16Range.lowerBound, length: 1)
        ops.append(PaintOp(range: letterRange, priority: priority, category: .qalqalah))

        // Standard sukoon (U+0652) or Uthmani sukoon (U+06E1) → also color that scalar.
        if let r = scalarRange(in: cl, scalar: Self.sukoon) {
            ops.append(PaintOp(range: r, priority: priority, category: .qalqalah))
        } else if let r = scalarRange(in: cl, scalar: Self.sukoonUthmani) {
            ops.append(PaintOp(range: r, priority: priority, category: .qalqalah))
        } else if let r = scalarRange(in: cl, scalar: Self.shadda) {
            // Shaddah → also color only the shaddah scalar (nothing in between).
            ops.append(PaintOp(range: r, priority: priority, category: .qalqalah))
        }
        // Verse-final / no explicit mark → letter only (already emitted above).
    }

    /// Last qalqalah letter of the ayah (waqf implies sukun), skipping trailing space and ۝.
    private func indexOfVerseFinalQalqalahCluster(clusters: [CharacterClusterInfo]) -> Int? {
        var i = clusters.count - 1
        while i >= 0 {
            let cl = clusters[i]
            if isWhitespaceOnly(cl) {
                i -= 1
                continue
            }
            if isAyahEndOrDecorativeCluster(cl) {
                i -= 1
                continue
            }
            guard let p = cl.primaryArabicLetter else {
                i -= 1
                continue
            }
            if isSilentFinalLetter(clusters: clusters, index: i) {
                if isFinalFathataynSilentAlifMadd(clusters: clusters, index: i) {
                    return nil
                }
                i -= 1
                continue
            }
            if TajweedRules.qalqalahLetters.contains(p) {
                return i
            }
            if isArabicLetterBase(p) {
                return nil
            }
            i -= 1
        }
        return nil
    }

    private func indexOfFinalArabicLetterCluster(clusters: [CharacterClusterInfo]) -> Int? {
        var i = clusters.count - 1
        while i >= 0 {
            let cl = clusters[i]
            if isWhitespaceOnly(cl) || isAyahEndOrDecorativeCluster(cl) {
                i -= 1
                continue
            }
            if cl.primaryArabicLetter != nil {
                return i
            }
            i -= 1
        }
        return nil
    }

    private func indexOfFinalPronouncedArabicLetterCluster(clusters: [CharacterClusterInfo]) -> Int? {
        var i = clusters.count - 1
        while i >= 0 {
            let cl = clusters[i]
            if isWhitespaceOnly(cl) || isAyahEndOrDecorativeCluster(cl) {
                i -= 1
                continue
            }
            guard cl.primaryArabicLetter != nil else {
                i -= 1
                continue
            }
            if isSilentFinalLetter(clusters: clusters, index: i) || isUnderTheSilentSign(cl) {
                i -= 1
                continue
            }
            return i
        }
        return nil
    }

    /// A letter written and never read, the alif of تَعُولُواْ: a stop falls on the letter before it. Counted as the
    /// last letter, it made the waaw of 4:3 and 53:62 an ending madd (2026-12-21); nothing is read after
    /// that waaw, so it is two counts.
    private func isUnderTheSilentSign(_ cluster: CharacterClusterInfo) -> Bool {
        hasStandardSukoon(cluster) && !hasUthmaniSukoon(cluster)
    }

    /// The cluster that holds the tanween a word's last alif is written for: the letter before it, or a hamza on
    /// the line, which has no letter under it (شَيۡـٔٗا: its alif went ungreyed mid-ayah and uncolored at the end
    /// of 19:9 and five more, 2026-12-21).
    private func tanweenCarrierIndex(clusters: [CharacterClusterInfo], before index: Int) -> Int? {
        if index > 0, clusters[index - 1].primaryArabicLetter == nil,
           hasFathatayn(clusters[index - 1]) || clusterHasTinyMeemIqlaabMark(clusters[index - 1]) {
            return index - 1
        }
        return previousArabicLetterClusterIndex(clusters: clusters, before: index)
    }

    private func isSilentFinalLetter(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        guard clusters.indices.contains(index), let base = clusters[index].primaryArabicLetter else { return false }
        if base == "ا" || base == "ى" {
            guard !hasAnyTashkeel(clusters[index]) || clusters[index].contains(Self.smallHighUprightRectangularZero) else {
                return false
            }
            if let previous = tanweenCarrierIndex(clusters: clusters, before: index) {
                return hasFathatayn(clusters[previous])
            }
        }
        if base == "و" || isYaBase(clusters[index]) {
            return clusters[index].contains(Self.smallHighUprightRectangularZero)
        }
        return false
    }

    private func isFinalFathataynSilentAlifMadd(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        guard clusters.indices.contains(index) else { return false }
        guard let base = clusters[index].primaryArabicLetter, base == "ا" || base == "ى" else { return false }
        guard indexOfFinalArabicLetterCluster(clusters: clusters) == index else { return false }
        guard let previous = tanweenCarrierIndex(clusters: clusters, before: index) else { return false }
        // Tanwin fath at the end of an ayah → madd 'iwad (the helper alif / alif-maqsura is a 2-count
        // natural madd on waqf, not silent). It is written two ways and BOTH qualify:
        //   • fathatayn (ـً 064B / Uthmani ٗ 0657), e.g. غَفُورًا - caught by isSilentFinalLetter + hasFathatayn.
        //   • the Uthmani iqlaab form: a fatha + tiny high/low meem (the meem replaces the tanwin's noon),
        //     e.g. رُوَيۡدَۢا / سَمِيعَۢا - caught by isSilentFinalLetterAfterTinyMeem. We don't pronounce the
        //     tanwin at a stop, so the alif elongates here exactly like the fathatayn form.
        if isSilentFinalLetter(clusters: clusters, index: index), hasFathatayn(clusters[previous]) { return true }
        return isSilentFinalLetterAfterTinyMeem(clusters: clusters, index: index, previousIndex: previous)
    }

    private func wordClusterRanges(clusters: [CharacterClusterInfo]) -> [Range<Int>] {
        var out: [Range<Int>] = []
        var start = 0
        for idx in clusters.indices {
            if isWhitespaceOnly(clusters[idx]) {
                if start < idx { out.append(start..<idx) }
                start = idx + 1
            }
        }
        if start < clusters.count { out.append(start..<clusters.count) }
        return out
    }

    private func isLastMeaningfulWord(_ word: Range<Int>, in words: [Range<Int>], clusters: [CharacterClusterInfo]) -> Bool {
        guard let last = words.last else { return false }
        return word == last && last.contains(where: { clusters.indices.contains($0) && clusters[$0].primaryArabicLetter != nil })
    }

    private func finalWordNaturalMaddCarrierIndex(words: [Range<Int>], clusters: [CharacterClusterInfo]) -> Int? {
        guard let finalWord = words.last else { return nil }
        var candidate: Int?
        for i in finalWord {
            guard shouldOfferNaturalMadd2(clusters: clusters, index: i, wordStart: finalWord.lowerBound) else { continue }
            candidate = i
        }
        return candidate
    }

    private func finalWordMaddAaridCarrierIndex(words: [Range<Int>], clusters: [CharacterClusterInfo]) -> Int? {
        guard let finalWord = words.last else { return nil }

        // A word ending in madd 'iwad (a silent final alif/alif-maqsurah preceded by tanwin fath, e.g.
        // مَّذۡكُورًا) is recited as a 2-count 'iwad madd on waqf - never aarid lil sukoon. Stripping that
        // silent alif would otherwise shift the "second-to-last" letter onto the preceding madd letter
        // (the waw here), wrongly flagging it. Bail so only a genuine second-to-last carrier qualifies.
        let rawFinalLetters = finalWord.filter { clusters.indices.contains($0) && clusters[$0].primaryArabicLetter != nil }
        if let rawLast = rawFinalLetters.last,
           let base = clusters[rawLast].primaryArabicLetter, base == "ا" || base == "ى",
           let prev = tanweenCarrierIndex(clusters: clusters, before: rawLast),
           (isSilentFinalLetter(clusters: clusters, index: rawLast) && hasFathatayn(clusters[prev]))
             || isSilentFinalLetterAfterTinyMeem(clusters: clusters, index: rawLast, previousIndex: prev) {
            return nil
        }

        let pronouncedLetters = effectivePronouncedArabicLetterIndices(in: finalWord, clusters: clusters)
        guard pronouncedLetters.count >= 2 else { return nil }
        let requiredCarrierIndex = pronouncedLetters[pronouncedLetters.count - 2]

        if let finalIndex = pronouncedLetters.last {
            // A hamza on the line with a vowel stands between the two (كَهَيۡـَٔةِ, أَسَٰٓـُٔواْ): it is a letter of its own, so
            // what comes before it does not run into the last one.
            let between = clusters[(requiredCarrierIndex + 1)..<finalIndex]
            if between.contains(where: { $0.contains(Self.hamzaAbove) && hasArabicVowelOnCluster($0) && !$0.contains(Self.daggerAlif) }) {
                return nil
            }
            // ءَاتَىٰنِۦَ (27:36): the small yaa is the word's last letter, a long vowel at a stop.
            if clusters.indices.contains(finalIndex + 1), clusters[finalIndex].primaryArabicLetter != "ه",
               clusters[finalIndex + 1].primaryArabicLetter == nil,
               clusters[finalIndex + 1].contains(Self.smallYeh) || clusters[finalIndex + 1].contains(Self.smallWaw) {
                return nil
            }
        }

        // A small waw or ya written between the last two letters (ٱلۡغَاوُۥنَ 26:94 and 26:224, يَسۡتَوُۥنَ
        // 32:18) IS the madd letter: a modifier letter, so a cluster of its own with no base letter,
        // which the walk above does not see. It carries the ending madd when the letter before it has
        // the matching vowel (until 2026-10-12 it got only the two-count Tiny Madd).
        if let finalIndex = pronouncedLetters.last, finalIndex == requiredCarrierIndex + 2 {
            let small = clusters[requiredCarrierIndex + 1]
            let carrier = clusters[requiredCarrierIndex]
            if isBareSmallMaddLetterCluster(small),
               (small.contains(Self.smallWaw) && hasDammaFamily(carrier)) || (small.contains(Self.smallYeh) && hasKasraFamily(carrier)) {
                return requiredCarrierIndex + 1
            }
            // The same two on the line: a small high yaa (ٱلنَّبِيِّـۧنَ), or a hamza with its small alif (ٱلۡـَٰٔنَ).
            // Neither ends an ayah; a word stopped on in the middle of one is read the same way (`wordPainters`).
            if small.primaryArabicLetter == nil, !hasMaddah(small),
               (small.contains(Self.smallHighYeh) && !hasArabicVowelOnCluster(small) && hasKasraFamily(carrier))
                || (small.contains(Self.daggerAlif) && hasFathaFamily(small)) {
                return requiredCarrierIndex + 1
            }
        }

        var candidate: Int?
        for index in finalWord {
            guard index == requiredCarrierIndex else { continue }
            guard isAaridMaddCarrier(
                clusters: clusters,
                index: index,
                wordStart: finalWord.lowerBound,
                finalPronouncedIndex: pronouncedLetters.last
            ) else { continue }
            candidate = index
        }
        
        return candidate
    }

    /// A cluster that is only a small waw ۥ or small ya ۦ (modifier letters, so never part of the
    /// letter before them), with no maddah riding it.
    private func isBareSmallMaddLetterCluster(_ cluster: CharacterClusterInfo) -> Bool {
        guard cluster.primaryArabicLetter == nil, !hasMaddah(cluster) else { return false }
        return cluster.contains(Self.smallWaw) || cluster.contains(Self.smallYeh)
    }

    private func effectivePronouncedArabicLetterIndices(in word: Range<Int>, clusters: [CharacterClusterInfo]) -> [Int] {
        var indices = word.filter {
            clusters.indices.contains($0) && clusters[$0].primaryArabicLetter != nil && !isUnderTheSilentSign(clusters[$0])
        }
        while let last = indices.last, isSilentFinalLetter(clusters: clusters, index: last) {
            indices.removeLast()
        }
        return indices
    }

    private func isAaridMaddCarrier(
        clusters: [CharacterClusterInfo],
        index: Int,
        wordStart: Int,
        finalPronouncedIndex: Int?
    ) -> Bool {
        guard clusters.indices.contains(index) else { return false }
        let cluster = clusters[index]
        // A small alif rides the letter it lengthens, which can be the word's first (قَٰلَ).
        guard index > wordStart || (cluster.contains(Self.daggerAlif) && hasFathaFamily(cluster)) else { return false }
        // Reaching for a hamza (أَبۡنَٰٓؤُاْ), its length is its own, at a stop as well.
        if hasMiniatureMaddScalar(cluster), hasMaddah(cluster) { return false }

        if isLeenMaddCarrier(clusters: clusters, index: index, finalPronouncedIndex: finalPronouncedIndex) {
            return true
        }
        
        // Check for clusters with miniature madd marks (dagger alif, small waw, small yeh)
        // These should also be recognized as madd arid carriers
        if hasMiniatureMaddScalar(cluster) {
            // A dagger alef rides the consonant it lengthens (مَٰ in ٱلرَّحۡمَٰنُ), so the base test below never
            // passed for it: 55 ayahs ending like 55:1, 2:197 ٱلۡأَلۡبَٰبِ and 3:13 ٱلۡأَبۡصَٰرِ kept the two-count
            // Tiny Madd while ٱلۡعَذَابِ got Ending Madd (2026-10-04). The fatha on that consonant is the
            // vowel the madd extends.
            if cluster.contains(Self.daggerAlif), hasFathaFamily(cluster), !hasFathatayn(cluster) { return true }
            guard let base = cluster.primaryArabicLetter else { return false }
            // Miniature marks should be on actual letter bases
            if base == "ا" || base == "و" || base == "ي" || base == "ى" {
                // Verify previous letter has appropriate vowel
                if index > 0 {
                    let previous = clusters[index - 1]
                    // For miniature marks, check if previous has any vowel or is appropriate carrier
                    if hasFathaFamily(previous) || hasDammaFamily(previous) || hasKasraFamily(previous) {
                        return !hasFathatayn(previous)
                    }
                }
            }
            return false
        }
        
        if cluster.primaryArabicLetter == "ى" {
            if isAlifMaqsurahWithDaggerAlif(cluster) { return false }
            guard !hasStandardSukoon(cluster), !cluster.contains(Self.hamzatWasl), !cluster.contains(Self.smallHighUprightRectangularZero) else {
                return false
            }
            let previous = clusters[index - 1]
            guard hasFathaFamily(previous), !hasFathatayn(previous) else { return false }
            return true
        }
        return shouldOfferNaturalMadd2(clusters: clusters, index: index, wordStart: wordStart)
    }

    private func isLeenMaddCarrier(
        clusters: [CharacterClusterInfo],
        index: Int,
        finalPronouncedIndex: Int?
    ) -> Bool {
        guard clusters.indices.contains(index),
              index > 0,
              let finalPronouncedIndex,
              clusters.indices.contains(finalPronouncedIndex),
              finalPronouncedIndex > index,
              indexOfFinalPronouncedArabicLetterCluster(clusters: clusters) == finalPronouncedIndex,
              clusters[finalPronouncedIndex].primaryArabicLetter != nil,
              !isSilentFinalLetter(clusters: clusters, index: finalPronouncedIndex) else {
            return false
        }
        let cluster = clusters[index]
        guard cluster.primaryArabicLetter == "و" || isYaBase(cluster) else { return false }
        guard hasUthmaniSukoon(cluster), !hasStandardSukoon(cluster) else { return false }
        guard !hasUnmarkedVowelLetterAfter(clusters: clusters, index: index) else { return false }
        // Past the silent alif of لِشَاْيۡءٍ (18:23).
        let previous = clusters[index > 1 && isUnderTheSilentSign(clusters[index - 1]) ? index - 2 : index - 1]
        guard !isWhitespaceOnly(previous), hasFathaFamily(previous), !hasFathatayn(previous) else { return false }
        return true
    }

    private func hasUnmarkedVowelLetterAfter(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        var nextIndex = index + 1
        while nextIndex < clusters.count {
            let cluster = clusters[nextIndex]
            if isWhitespaceOnly(cluster) { break }
            if isUnmarkedVowelLetterCluster(cluster) { return true }
            nextIndex += 1
        }
        return false
    }

    private func isUnmarkedVowelLetterCluster(_ cluster: CharacterClusterInfo) -> Bool {
        guard let base = cluster.primaryArabicLetter,
              base == "ا" || base == "ى" || base == "و" || base == "ي" else {
            return false
        }
        return !cluster.text.unicodeScalars.contains { isArabicMarkScalar($0) }
    }

    private func isArabicMarkScalar(_ scalar: UnicodeScalar) -> Bool {
        switch scalar.value {
        case 0x064B...0x065F,
             0x0670,
             0x06D6...0x06ED:
            return true
        default:
            return false
        }
    }

    /// The start of the ayah's first LETTER cluster: whitespace and the ۞ ornament before it do not
    /// count (24:35, 30:54, 37:22 and 45:12 open with ۞ then a hamzat wasl, painted silent as if
    /// mid-ayah until 2026-10-12, though a reciter starting there pronounces it).
    private func utf16StartOfFirstNonWhitespace(clusters: [CharacterClusterInfo]) -> Int? {
        clusters.first(where: { !isWhitespaceOnly($0) && !isAyahEndOrDecorativeCluster($0) })?.utf16Range.lowerBound
    }

    private func hasMaddah(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.contains(Self.maddah)
    }

    private func isBareAlifForMadd(_ cluster: CharacterClusterInfo) -> Bool {
        (cluster.primaryArabicLetter == "ا" || cluster.primaryArabicLetter == "ى") && !cluster.contains(Self.hamzatWasl)
    }

    private func isAlifMaqsurahWithDaggerAlif(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.primaryArabicLetter == "ى" && cluster.contains(Self.daggerAlif)
    }

    private func isLazimCombinedAlifCluster(_ cluster: CharacterClusterInfo) -> Bool {
        hasMaddah(cluster) && isBareAlifForMadd(cluster) && hasStandardSukoon(cluster)
    }

    private func isLazimWawThenAlifSukoon(clusters: [CharacterClusterInfo], wawIndex: Int) -> Bool {
        guard wawIndex + 1 < clusters.count else { return false }
        let w = clusters[wawIndex], a = clusters[wawIndex + 1]
        guard w.primaryArabicLetter == "و", hasMaddah(w) else { return false }
        return isBareAlifForMadd(a) && hasStandardSukoon(a)
    }

    private func hasArabicVowelOnCluster(_ cluster: CharacterClusterInfo) -> Bool {
        hasHeavyOpenVowel(cluster) || hasKasraFamily(cluster)
    }

    private func hasFathaFamily(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.contains(Self.fatha) ||
        cluster.contains(Self.fathatayn) ||
        cluster.contains(Self.specialFathatayn)
    }

    private func hasDammaFamily(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.contains(Self.damma) ||
        cluster.contains(Self.dammatayn) ||
        cluster.contains(Self.specialDammatayn)
    }

    private func isYaBase(_ cluster: CharacterClusterInfo) -> Bool {
        guard let p = cluster.primaryArabicLetter else { return false }
        return p == "ي"
    }

    private func isHamzaCarrier(_ cluster: CharacterClusterInfo) -> Bool {
        if cluster.contains(Self.hamzatWasl) { return false }
        if cluster.contains(Self.bareHamza)
            || cluster.contains(Self.hamzaAbove)
            || cluster.contains(Self.hamzaBelow)
            || cluster.contains(Self.highHamza) {
            return true
        }
        guard let b = cluster.primaryArabicLetter else { return false }
        switch b {
        case "ء", "أ", "إ", "ئ", "ؤ", "آ", "ٴ", "ٶ", "ٷ", "ٸ": return true
        default: return false
        }
    }

    private func nextMeaningfulClusterIndex(clusters: [CharacterClusterInfo], after index: Int) -> Int? {
        var nextIndex = index + 1
        while nextIndex < clusters.count {
            if !isWhitespaceOnly(clusters[nextIndex]) {
                return nextIndex
            }
            nextIndex += 1
        }
        return nil
    }

    private func nextArabicLetterClusterIndex(
        clusters: [CharacterClusterInfo],
        after index: Int,
        skipFathataynCarrier: Bool = false
    ) -> Int? {
        var nextIndex = index + 1
        var skippedFollower = false
        while nextIndex < clusters.count {
            if isWhitespaceOnly(clusters[nextIndex]) {
                nextIndex += 1
                continue
            }
            if let letter = clusters[nextIndex].primaryArabicLetter {
                if skipFathataynCarrier,
                   !skippedFollower,
                   TajweedRules.fathataynFollowerSkipLetters.contains(letter) {
                    skippedFollower = true
                    nextIndex += 1
                    continue
                }
                return nextIndex
            }
            nextIndex += 1
        }
        return nil
    }

    private func hasAnyTashkeel(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.text.unicodeScalars.contains { TajweedRules.tashkeelScalars.contains($0.value) }
    }

    private func hasAnyArabicMark(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.text.unicodeScalars.contains { isArabicMarkScalar($0) }
    }

    private func appendBareConsonantSilentPaintOps(clusters: [CharacterClusterInfo], muqattaatProtectedIndices: Set<Int>, into ops: inout [PaintOp]) {
        guard isVisible(.droppedLetter) else { return }
        let ayahFinalLetterIndex = indexOfFinalArabicLetterCluster(clusters: clusters)
        for index in clusters.indices {
            if muqattaatProtectedIndices.contains(index) { continue }
            let cluster = clusters[index]
            guard let base = cluster.primaryArabicLetter else { continue }
            // The alif under the small upright zero (U+06E0) is dropped in connected reading:
            // أَنَا۠ and its وَ / فَ forms, and لَّٰكِنَّا۠ at 18:38, 62 sites. The mark made the guard below
            // skip every one of them, so they stayed in the default colour (2026-10-04). The four
            // that END an ayah (33:10, 33:66, 33:67, 76:15) are recited at the stop and are left alone.
            if base == "ا", cluster.contains(Self.smallHighUprightRectangularZero), index != ayahFinalLetterIndex,
               let letterRange = primaryArabicLetterScalarRange(in: cluster) {
                ops.append(PaintOp(range: letterRange, priority: PaintPriority.droppedLetter, category: .droppedLetter))
                continue
            }
            // A stop sign riding the letter is punctuation, not a vowel: يَلۡهَثۚ ذَّٰلِكَ (7:176) kept its
            // merged ث in the default colour because the ۚ counted as a mark, and so did the silent
            // alif after a tanween at 334 pause marks (مَرَضٗاۖ 2:10), whose tanween was already painted
            // merging into the next word (2026-10-04). Pause marks are painted for reading on, like
            // every other rule here. Only the letter is painted below, never the sign.
            guard !cluster.text.unicodeScalars.contains(where: {
                isArabicMarkScalar($0) && !TajweedRules.stopSignScalars.contains($0.value)
            }) else { continue }
            if hasDetachedArabicMarkAfter(clusters, index: index) { continue }
            if cluster.contains(Self.hamzatWasl),
               rangeIncludesFirstAyahLetterHamzatWasl(nsRange(for: cluster), clusters: clusters) {
                continue
            }
            if isFathataynHelperBeforeIdghamBilaGhunnah(clusters: clusters, index: index) { continue }
            if base == "ل", isLamConnectedToAllahWord(clusters: clusters, index: index) { continue }
            // بَسَطتَ, أَحَطتُ, فَرَّطتُمۡ, فَرَّطتُ: the ط of an incomplete merge. It wears no sukoon, like a merged
            // letter, but the ت after it wears no shaddah either, and that is the mushaf's sign that the ط is still
            // half read (its heaviness stays). Grey says "not read", so the printed tajweed mushaf leaves it black,
            // and so does this: checked 2026-12-29 against two public tajweed texts drawn from that print, neither
            // of which marks the ط in any of the four (Abu: "why is it not grayed out? ... how do masaahif do it").
            if base == "ط", clusters.indices.contains(index + 1), clusters[index + 1].primaryArabicLetter == "ت",
               !hasShadda(clusters[index + 1]) {
                continue
            }
            // The ayah-FINAL bare consonant (e.g. the meem of أَمۡثَٰلَكُم at waqf) has no tashkeel and meets no
            // other rule - it is pronounced with a waqf sukoon, not dropped, so leave it in the default color.
            // This exception is limited to the ayah's final letter: word-final bare consonants elsewhere in the
            // ayah still get the normal silent/dropped coloring. (Madd letters ا/و/ي can be genuinely silent
            // word-final, so they keep their existing behavior even at the ayah end.)
            let isMaddLetter = base == "ا" || base == "ى" || base == "و" || base == "ي"
            if !isMaddLetter, index == ayahFinalLetterIndex { continue }
            // An unmarked alif / alif-maqsura / ya is only genuinely silent when there is a reason for it:
            //   (A) the next word begins with hamzatul-wasl (ٱ), e.g. فِي ٱلۡأَرۡضِ, or
            //   (B) the preceding letter carries fathatayn (ً or ٗ), e.g. خُشَّعًا / هُدٗى.
            // Without either, leave it in the default color (a madd rule may color it instead) rather than
            // graying these letters at random. (و keeps its existing behavior.)
            if base == "ا" || base == "ى" || base == "ي" {
                let prevIdx = tanweenCarrierIndex(clusters: clusters, before: index)
                let justifiedByNextHamzatWasl = nextWordStartsWithHamzatWasl(clusters: clusters, index: index)
                let justifiedByPrecedingFathatayn = prevIdx.map { hasFathatayn(clusters[$0]) } ?? false
                // (C) Iqlab tanwin: the previous letter carries the tiny high/low meem (e.g. سَمِيعَۢا),
                // which leaves a silent carrier alif just like fathatayn does - gray it too.
                let justifiedByPrecedingIqlaab = prevIdx.map {
                    isSilentFinalLetterAfterTinyMeem(clusters: clusters, index: index, previousIndex: $0)
                } ?? false
                if !justifiedByNextHamzatWasl, !justifiedByPrecedingFathatayn, !justifiedByPrecedingIqlaab { continue }
            }
            let range = primaryArabicLetterScalarRange(in: cluster) ?? nsRange(for: cluster)
            ops.append(PaintOp(range: range, priority: PaintPriority.droppedLetter, category: .droppedLetter))
        }
    }

    /// True when `index` is a word-final letter whose following word begins with hamzatul-wasl (ٱ),
    /// e.g. the ya of `فِي ٱلۡأَرۡضِ`. Requires an intervening word boundary so only a *next word* counts.
    private func nextWordStartsWithHamzatWasl(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        var i = index + 1
        var sawWordBoundary = false
        while i < clusters.count {
            let cl = clusters[i]
            if isWhitespaceOnly(cl) { sawWordBoundary = true; i += 1; continue }
            if isAyahEndOrDecorativeCluster(cl) { i += 1; continue }
            guard cl.primaryArabicLetter != nil else { i += 1; continue }
            return sawWordBoundary && cl.contains(Self.hamzatWasl)
        }
        return false
    }

    private func isFathataynHelperBeforeIdghamBilaGhunnah(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        guard clusters.indices.contains(index),
              let base = clusters[index].primaryArabicLetter,
              TajweedRules.fathataynFollowerSkipLetters.contains(base),
              isSilentFinalLetter(clusters: clusters, index: index),
              let previous = tanweenCarrierIndex(clusters: clusters, before: index),
              hasFathatayn(clusters[previous]),
              let nextIndex = nextArabicLetterClusterIndex(clusters: clusters, after: index),
              let nextBase = clusters[nextIndex].primaryArabicLetter else {
            return false
        }
        return TajweedRules.noonTanweenSourceOnlyIdghamLetters.contains(nextBase)
    }

    private func muqattaatProtectedClusterIndices(surah: Int, ayah: Int, clusters: [CharacterClusterInfo]) -> Set<Int> {
        if surah == 42, ayah == 1 || ayah == 2 {
            return Set(clusters.indices.filter { clusters[$0].primaryArabicLetter != nil })
        }

        if ayah == 1, TajweedRules.completeAyahMuqattaatSurahs.contains(surah) {
            return Set(clusters.indices.filter { clusters[$0].primaryArabicLetter != nil })
        }

        if ayah == 1, TajweedRules.firstWordOnlyMuqattaatSurahs.contains(surah),
           let firstWord = wordClusterRanges(clusters: clusters).first {
            return Set(firstWord.filter { clusters[$0].primaryArabicLetter != nil })
        }

        return []
    }

    private func appendMuqattaatMaddLazimPaintOps(
        clusters: [CharacterClusterInfo],
        protectedIndices: Set<Int>,
        into ops: inout [PaintOp]
    ) {
        guard isVisible(.maddNecessary) else { return }
        for index in protectedIndices where clusters.indices.contains(index) && hasMaddah(clusters[index]) {
            ops.append(
                PaintOp(
                    range: nsRange(for: clusters[index]),
                    priority: PaintPriority.explicitMaddNecessary,
                    category: .maddNecessary
                )
            )
        }
    }

    private func appendMuqattaatBareRaaTafkhimPaintOps(
        clusters: [CharacterClusterInfo],
        protectedIndices: Set<Int>,
        into ops: inout [PaintOp]
    ) {
        guard isVisible(.tafkhim) else { return }
        for index in protectedIndices where clusters.indices.contains(index) {
            let cluster = clusters[index]
            guard isBareMuqattaatHeavyRaa(cluster) else { continue }
            appendTafkhimPaintOps(clusters: clusters, index: index, into: &ops)
        }
    }

    private func filteredMuqattaatPaintOps(
        _ ops: [PaintOp],
        clusters: [CharacterClusterInfo],
        protectedIndices: Set<Int>
    ) -> [PaintOp] {
        guard !protectedIndices.isEmpty else { return ops }
        return ops.filter { op in
            let intersectingProtected = protectedIndices.filter {
                clusters.indices.contains($0) && nsRangesOverlap(op.range, nsRange(for: clusters[$0]))
            }
            guard !intersectingProtected.isEmpty else { return true }

            for index in intersectingProtected {
                let cluster = clusters[index]
                if hasMaddah(cluster) {
                    if op.category != .maddNecessary { return false }
                    continue
                }

                if !hasAnyTashkeel(cluster) {
                    if isHeavyCarrier(clusters: clusters, index: index) || isBareMuqattaatHeavyRaa(cluster) {
                        if op.category != .tafkhim { return false }
                    } else {
                        return false
                    }
                }
            }

            return true
        }
    }

    private func nsRangesOverlap(_ lhs: NSRange, _ rhs: NSRange) -> Bool {
        lhs.location < rhs.location + rhs.length && lhs.location + lhs.length > rhs.location
    }

    private func isBareMuqattaatHeavyRaa(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.primaryArabicLetter == "ر" && !hasAnyTashkeel(cluster)
    }

    private func containsAnySpecialNextLetterTrigger(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.text.unicodeScalars.contains { TajweedRules.specialNextLetterTriggerScalars.contains($0.value) }
    }

    private func appendPaintOpIfVisible(
        range: NSRange,
        priority: Int,
        category: TajweedLegendCategory,
        alias: TajweedRuleAlias? = nil,
        into ops: inout [PaintOp]
    ) {
        guard isVisible(category) else { return }
        ops.append(PaintOp(range: range, priority: priority, category: category, color: category.color, alias: alias))
    }

    /// Noon/tanween behavior where next-letter coloring is allowed only for idgham variants.
    private func appendNoonSoundPaintOps(
        sourceRange: NSRange,
        targetRange: NSRange,
        nextLetter: Character,
        into ops: inout [PaintOp]
    ) {
        if TajweedRules.noonTanweenTargetOnlyIdghamLetters.contains(nextLetter) {
            // Noon/tanween before noon: leave source normal, color the target as ghunnah.
            appendPaintOpIfVisible(range: targetRange, priority: PaintPriority.generalGhunnah, category: .generalGhunnah, into: &ops)
            return
        }

        if TajweedRules.noonTanweenSplitIdghamLetters.contains(nextLetter) {
            // Noon/tanween before meem/yaa/waw: a merge WITH ghunnah. The noon itself is not heard, so
            // it is drawn in the silent grey, under its own name; the ghunnah is drawn on the target.
            appendPaintOpIfVisible(range: sourceRange, priority: PaintPriority.idghamBilaGhunnah, category: .idghamBilaGhunnah,
                                   alias: .idghamWithGhunnah, into: &ops)
            appendPaintOpIfVisible(range: targetRange, priority: PaintPriority.generalGhunnah, category: .generalGhunnah, into: &ops)
            return
        }

        if TajweedRules.noonTanweenSourceOnlyIdghamLetters.contains(nextLetter) {
            // Noon/tanween before laam/raa: color source only.
            appendPaintOpIfVisible(range: sourceRange, priority: PaintPriority.idghamBilaGhunnah, category: .idghamBilaGhunnah, into: &ops)
            return
        }

        // Non-idgham cases keep color on source only.
        guard let category = TajweedRules.categoryForNoTashkeelNoonOrProxy(nextLetter: nextLetter) else { return }
        let priority: Int
        switch category {
        case .ikhfaaLight, .ikhfaaHeavy:
            priority = PaintPriority.ikhfaa
        case .iqlaab:
            priority = PaintPriority.iqlaab
        case .idghamBilaGhunnah:
            priority = PaintPriority.idghamBilaGhunnah
        case .idghamGhunnah, .generalGhunnah:
            priority = PaintPriority.generalGhunnah
        default:
            priority = PaintPriority.idghamBiGhunnahHeavy
        }
        appendPaintOpIfVisible(range: sourceRange, priority: priority, category: category, into: &ops)
    }

    private func appendMeemNoTashkeelPaintOps(
        sourceRange: NSRange,
        targetRange: NSRange,
        nextLetter: Character,
        into ops: inout [PaintOp]
    ) {
        guard let category = TajweedRules.categoryForNoTashkeelMeem(nextLetter: nextLetter) else { return }
        if category == .idghamGhunnah {
            appendPaintOpIfVisible(range: sourceRange, priority: PaintPriority.idghamBiGhunnahHeavy, category: .idghamGhunnah, into: &ops)
            appendPaintOpIfVisible(range: targetRange, priority: PaintPriority.generalGhunnah, category: .generalGhunnah, into: &ops)
            return
        }
        let priority = category == .iqlaab ? PaintPriority.iqlaab : PaintPriority.ikhfaa
        // Meem before baa is ikhfaa shafawi, drawn in iqlab's color (the same lip-closed nasal).
        appendPaintOpIfVisible(range: sourceRange, priority: priority, category: category,
                               alias: category == .iqlaab ? .ikhfaaShafawi : nil, into: &ops)
    }

    /// Madd before ٱ merges (e.g. بِٱلله); not a stand-alone two-count madd.
    private func nextClusterIsHamzatWasl(clusters: [CharacterClusterInfo], after i: Int) -> Bool {
        guard var nextIndex = nextMeaningfulClusterIndex(clusters: clusters, after: i) else { return false }
        // The plural waw is followed by its silent alif before the next word (وَعَمِلُواْ ٱلصَّٰلِحَٰتِ 2:25).
        // The test stopped at that alif, so the waw kept its two-count madd colour at 495 sites
        // where it is dropped exactly like the ya of فِي ٱلۡأَرۡضِ (2026-10-04). Look past it.
        if isBareAlifForMadd(clusters[nextIndex]), hasStandardSukoon(clusters[nextIndex]), !hasMaddah(clusters[nextIndex]),
           let afterSilentAlif = nextMeaningfulClusterIndex(clusters: clusters, after: nextIndex) {
            nextIndex = afterSilentAlif
        }
        return clusters[nextIndex].contains(Self.hamzatWasl)
    }

    /// ي / ى carrying natural madd: kasrah on the letter before the ya.
    private func isYaaMaddLetterCluster(clusters: [CharacterClusterInfo], yaIndex: Int) -> Bool {
        guard yaIndex > 0, yaIndex < clusters.count else { return false }
        guard isYaBase(clusters[yaIndex]) else { return false }
        return hasKasraFamily(clusters[yaIndex - 1])
    }

    private func isNaturalMaddCarrier(clusters: [CharacterClusterInfo], index i: Int, wordStart: Int) -> Bool {
        guard i >= wordStart, i > 0 else { return false }
        let cur = clusters[i], prev = clusters[i - 1]
        if isWhitespaceOnly(cur) || isWhitespaceOnly(prev) { return false }
        // Explicit maddah (ٓ) must never be classified as madd tabi'i.
        if hasMaddah(cur) { return false }
        guard !hasArabicVowelOnCluster(cur) else { return false }
        if isLazimCombinedAlifCluster(cur) { return false }
        if isBareAlifForMadd(cur) {
            if isAlifMaqsurahWithDaggerAlif(cur) { return false }
            if hasStandardSukoon(cur) { return false }
            if cur.contains(Self.hamzatWasl) { return false }
            if cur.contains(Self.smallHighUprightRectangularZero) { return false }
            guard hasFathaFamily(prev) else { return false }
            // Tanwin fath (regular ً or Uthmani ٗ on previous letter) + following alif: not colored as natural madd.
            if hasFathatayn(prev) { return false }
            // Iqlab tanwin (fatha + tiny high/low meem on previous letter, e.g. سَمِيعَۢا): the following
            // alif is a silent tanwin carrier, not natural madd - let the silent painter color it instead.
            if clusterHasTinyMeemIqlaabMark(prev) { return false }
            return !nextClusterIsHamzatWasl(clusters: clusters, after: i)
        }
        if cur.primaryArabicLetter == "و" {
            if hasStandardSukoon(cur) { return false }
            if hasMaddah(cur), i + 1 < clusters.count,
               isBareAlifForMadd(clusters[i + 1]), hasStandardSukoon(clusters[i + 1]) {
                return false
            }
            let ok = hasDammaFamily(prev)
            return ok && !nextClusterIsHamzatWasl(clusters: clusters, after: i)
        }
        if isYaBase(cur) {
            if hasStandardSukoon(cur) { return false }
            let ok = hasKasraFamily(prev)
            return ok && !nextClusterIsHamzatWasl(clusters: clusters, after: i)
        }
        return false
    }

    private func hasDetachedArabicMarkAfter(_ clusters: [CharacterClusterInfo], index: Int) -> Bool {
        guard index + 1 < clusters.count else { return false }
        let next = clusters[index + 1]
        guard next.primaryArabicLetter == nil else { return false }
        return hasAnyArabicMark(next)
    }

    private func shouldOfferNaturalMadd2(clusters: [CharacterClusterInfo], index i: Int, wordStart: Int) -> Bool {
        guard isNaturalMaddCarrier(clusters: clusters, index: i, wordStart: wordStart) else { return false }
        if isLazimWawThenAlifSukoon(clusters: clusters, wawIndex: i) { return false }
        if isLazimCombinedAlifCluster(clusters[i]) { return false }
        return true
    }

    private func nsRange(for info: CharacterClusterInfo) -> NSRange {
        NSRange(location: info.utf16Range.lowerBound, length: info.utf16Range.upperBound - info.utf16Range.lowerBound)
    }

    /// The LIVE Settings visibility (not the snapshot): the end-of-paint check compares this against
    /// the signature the paint started from.
    private func tajweedVisibilitySignature() -> String {
        if allCategoriesVisible { return Self.allVisibleSignature() }
        return TajweedLegendCategory.allCases
            .map { settings.isTajweedCategoryVisible($0) ? "1" : "0" }
            .joined(separator: "") + "#" + TajweedColorOverrides.shared.signature
    }

    private struct CharacterClusterInfo {
        let text: String
        let utf16Range: Range<Int>

        /// The full Swift grapheme (may bundle letter + diacritics).
        var base: Character? { text.first }

        /// First main Arabic letter in this cluster. `base` alone is wrong for sets like `heavyBaseLetters`
        /// because `Character("ضَّ")` ≠ `Character("ض")`.
        var primaryArabicLetter: Character? {
            for s in text.unicodeScalars {
                let v = s.value
                if (0x0621...0x063A).contains(v) || (0x0641...0x064A).contains(v) || v == 0x0671 {
                    return Character(s)
                }
            }
            return nil
        }

        func contains(_ scalar: UnicodeScalar) -> Bool {
            text.unicodeScalars.contains(scalar)
        }
    }

    private func characterClusters(in text: String) -> [CharacterClusterInfo] {
        var clusters: [CharacterClusterInfo] = []
        clusters.reserveCapacity(text.count)
        var currentUTF16Offset = 0
        for character in text {
            let clusterText = String(character)
            let utf16Count = clusterText.utf16.count
            let utf16Range = currentUTF16Offset..<(currentUTF16Offset + utf16Count)
            clusters.append(CharacterClusterInfo(text: clusterText, utf16Range: utf16Range))
            currentUTF16Offset += utf16Count
        }
        return clusters
    }

    private func isArabicLetterBase(_ c: Character) -> Bool {
        guard let v = c.unicodeScalars.first?.value else { return false }
        return (0x0600...0x06FF).contains(v)
            || (0x0750...0x077F).contains(v)
            || (0x08A0...0x08FF).contains(v)
    }

    private func hasStandardSukoon(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.contains(Self.sukoon)
    }

    private func hasUthmaniSukoon(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.contains(Self.sukoonUthmani)
    }

    private func hasShadda(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.contains(Self.shadda)
    }


    private func rangeIntersectsCluster(_ range: NSRange, clusterIndex: Int, clusters: [CharacterClusterInfo]) -> Bool {
        guard clusters.indices.contains(clusterIndex) else { return false }
        let lo = range.location
        let hi = range.location + range.length
        let clusterRange = clusters[clusterIndex].utf16Range
        return lo < clusterRange.upperBound && hi > clusterRange.lowerBound
    }

    private func rangeIntersectsWord(_ range: NSRange, word: Range<Int>, clusters: [CharacterClusterInfo]) -> Bool {
        let lo = range.location
        let hi = range.location + range.length
        for index in word where clusters.indices.contains(index) {
            let clusterRange = clusters[index].utf16Range
            if lo < clusterRange.upperBound && hi > clusterRange.lowerBound {
                return true
            }
        }
        return false
    }

    private func appendSpecialTanweenPaintOps(
        text: String,
        range: NSRange,
        priority: Int,
        category: TajweedLegendCategory,
        into ops: inout [PaintOp]
    ) {
        let clusters = characterClusters(in: text)
        var paintedTanween = false
        for (idx, cluster) in clusters.enumerated() {
            guard utf16RangesOverlap(cluster.utf16Range, range) else { continue }
            if category == .iqlaab, clusterHasTinyMeemIqlaabMark(cluster) {
                paintedTanween = true
                continue
            }
            guard let tanweenRange = tanweenScalarRange(in: cluster) else { continue }
            // Waqf: a tanween at the end of the ayah - the last letter (e.g. نٌ), or with only a final
            // silent alif/yaa after it (نًا / نًى) - isn't pronounced when stopping, so never color it.
            // Mark it as "painted" so the whole-range fallback below doesn't end up coloring it instead.
            if isTanweenClusterAtAyahEnd(clusters: clusters, index: idx) {
                paintedTanween = true
                continue
            }
            ops.append(PaintOp(range: tanweenRange, priority: priority, category: category, color: category.color))
            paintedTanween = true
        }

        if !paintedTanween {
            ops.append(PaintOp(range: range, priority: priority, category: category, color: category.color))
        }
    }

    /// True when the tanween-carrying cluster sits at a waqf (ayah-end) position: it is the final Arabic
    /// letter, or the only thing after it is the ayah's final silent alif / alif-maqsura / yaa (نًا / نًى).
    /// Tanween is not pronounced at waqf, so its mark must never be colored there. Applies to all six
    /// tanween marks (tanweenScalarRange already matches every form).
    private func isTanweenClusterAtAyahEnd(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        guard let finalIdx = indexOfFinalArabicLetterCluster(clusters: clusters) else { return false }
        if index == finalIdx { return true }
        guard let nextIdx = nextArabicLetterClusterIndex(clusters: clusters, after: index) else { return true }
        guard nextIdx == finalIdx else { return false }
        if let base = clusters[finalIdx].primaryArabicLetter, base == "ا" || base == "ى" { return true }
        return isYaBase(clusters[finalIdx])
    }

    /// Ghunnah for a noon/meem with shadda colours the whole cluster - EXCEPT a trailing tanween at waqf
    /// (ayah end), which is dropped when stopping and so must stay uncoloured (e.g. وَلَا جَآنّٞ: the نّ stays
    /// green, the final tanween ٞ does not), and except a tanween the caller has painted under its own
    /// rule (`excludingTanween`: the ikhfa of مُّسَمّٗى فَ sits on the mark, the ghunnah on the letter).
    /// Otherwise the tanween is pronounced as part of the sound, so the whole cluster colours.
    private func appendShaddaGhunnahPaintOps(clusters: [CharacterClusterInfo], index: Int, excludingTanween: Bool = false, into ops: inout [PaintOp]) {
        let cluster = clusters[index]
        let full = nsRange(for: cluster)

        guard let tanweenRange = tanweenScalarRange(in: cluster),
              excludingTanween || isTanweenClusterAtAyahEnd(clusters: clusters, index: index) else {
            appendPaintOpIfVisible(range: full, priority: PaintPriority.generalGhunnah, category: .generalGhunnah, into: &ops)
            return
        }

        // Colour everything in the cluster except the tanween scalar.
        let beforeLength = tanweenRange.location - full.location
        if beforeLength > 0 {
            appendPaintOpIfVisible(range: NSRange(location: full.location, length: beforeLength), priority: PaintPriority.generalGhunnah, category: .generalGhunnah, into: &ops)
        }
        let afterLocation = tanweenRange.location + tanweenRange.length
        let afterLength = (full.location + full.length) - afterLocation
        if afterLength > 0 {
            appendPaintOpIfVisible(range: NSRange(location: afterLocation, length: afterLength), priority: PaintPriority.generalGhunnah, category: .generalGhunnah, into: &ops)
        }
    }

    private func appendQalqalahTreePaintOps(
        text: String,
        range: NSRange,
        priority: Int,
        into ops: inout [PaintOp]
    ) {
        let clusters = characterClusters(in: text)
        var painted = false
        for idx in clusters.indices {
            let cluster = clusters[idx]
            guard utf16RangesOverlap(cluster.utf16Range, range) else { continue }
            guard let base = cluster.primaryArabicLetter, TajweedRules.qalqalahLetters.contains(base) else { continue }
            guard isQalqalahEligible(clusters: clusters, index: idx) else { continue }
            // Use scalar-level ops (letter + specific diacritic) - never NSUnionRange.
            appendQalqalahClusterPaintOps(clusters: clusters, index: idx, priority: priority, into: &ops)
            painted = true
        }

        _ = painted
    }

    private func tanweenScalarRange(in cluster: CharacterClusterInfo) -> NSRange? {
        var offset = cluster.utf16Range.lowerBound
        for scalar in cluster.text.unicodeScalars {
            let length = utf16Length(of: scalar)
            if scalar == Self.fathatayn ||
                scalar == Self.dammatayn ||
                scalar == Self.kasratayn ||
                scalar == Self.specialFathatayn ||
                scalar == Self.specialDammatayn ||
                scalar == Self.specialKasratayn {
                return NSRange(location: offset, length: length)
            }
            offset += length
        }
        return nil
    }

    private func sourceRangeForNoonSound(in cluster: CharacterClusterInfo) -> NSRange {
        if let tanweenRange = tanweenScalarRange(in: cluster) {
            return tanweenRange
        }
        return nsRange(for: cluster)
    }

    private func clusterHasTinyMeemIqlaabMark(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.contains(Self.smallHighMeem) || cluster.contains(Self.smallLowMeem)
    }

    private func shouldSuppressTinyMeemIqlaab(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        guard clusters.indices.contains(index) else { return false }
        let cluster = clusters[index]
        let suppressesAtFinalSound = cluster.contains(Self.smallHighMeem) || cluster.contains(Self.smallLowMeem) || hasFathatayn(cluster)
        guard suppressesAtFinalSound else { return false }

        var next = index + 1
        while next < clusters.count {
            let cluster = clusters[next]
            if isWhitespaceOnly(cluster) || isAyahEndOrDecorativeCluster(cluster) {
                next += 1
                continue
            }
            guard cluster.primaryArabicLetter != nil else {
                next += 1
                continue
            }
            if isSilentFinalLetter(clusters: clusters, index: next) ||
                isSilentFinalLetterAfterTinyMeem(clusters: clusters, index: next, previousIndex: index) {
                next += 1
                continue
            }
            return false
        }
        return true
    }

    private func isSilentFinalLetterAfterTinyMeem(clusters: [CharacterClusterInfo], index: Int, previousIndex: Int) -> Bool {
        guard clusters.indices.contains(index),
              clusters.indices.contains(previousIndex),
              clusterHasTinyMeemIqlaabMark(clusters[previousIndex]),
              let base = clusters[index].primaryArabicLetter,
              base == "ا" || base == "ى" else {
            return false
        }
        return !hasAnyTashkeel(clusters[index]) || clusters[index].contains(Self.smallHighUprightRectangularZero)
    }

    /// A face draws some runs of characters as ONE glyph, and a glyph shows only its first character's
    /// colour, so a rule painted on a later character of it never showed. A whole-Quran audit against
    /// KFGQPC HAFS (2026-10-27) found 738 such characters: the madd of the alif inside every lam-alif
    /// (لۡأٓ of ٱلۡأٓخِرَةِ, about 270 places), the alif of بِـَٔا (بِـَٔايَٰتِنَا, 119), and a handful of word bakes
    /// (the dagger-alif forms, the sajdah words). The بِـَٔا bake was then taken out of the face (2026-10-31,
    /// `Scripts/patch_bi_hamza_alif_ligature.py`): spread, its madd turned the baa gold too, and unbaked the
    /// word keeps its shape, so only the hamza and alif carry it now. The lam-alif was cut into its letters
    /// on 2026-12-24 (`Scripts/patch_word_ligature_colors.py`), so its madd shows on the alif alone, and so were
    /// the joined letters of the Warsh, IndoPak and Kufi faces (`patch_warsh_joined_letters.py`,
    /// `patch_indopak_kufi_joined_letters.py`). Where a glyph is still shared, its first character is plain and every
    /// painted character inside it has the same colour, the whole glyph takes that colour, so the rule
    /// shows on the glyph that carries it. A glyph whose first character has a rule of its own, or that
    /// carries two different rules (some sajdah words), can show only one and keeps the first.
    private func paintWholeGlyphs(_ attributed: NSMutableAttributedString, painted: [Bool], fontName: String) {
        // The greys say "not pronounced": spread over a glyph they would silence letters that are read
        // (the sajdah word سُجَّدٗاۤ 19:58 went grey from end to end), so they stay on their own letters.
        // Lam shamsiyah too: its grey is the same "not pronounced", and with the other three greys
        // recolored it would otherwise be the one grey left free to spread.
        let silent = [TajweedLegendCategory.hamzatWaslSilent, .droppedLetter, .idghamBilaGhunnah, .lamShamsiyah]
            .map { platformTajweedColor($0.color) }
        FontGlyphs.colourWholeGlyphs(attributed, painted: painted, fontName: fontName,
                                     staysOnItsLetters: { colour in silent.contains { $0.isEqual(colour) } })
        FontGlyphs.plainMaddSeatHamza(attributed, fontName: fontName, plain: platformLabelColor())
    }

    /// The face the Hafs text is actually drawn in: the reader's pick resolved through the script style
    /// (Maghribi sets even Hafs in the Warsh face), the same choke point every renderer reads. Which
    /// characters share a glyph is the face's to decide.
    private var drawingFontName: String {
        Settings.quranArabicFontName(selectedFontName: settings.fontArabic, qiraah: nil, style: settings.arabicScriptStyle)
    }

    /// The iqlab colour goes on the small meem itself, above (ۢ) or below (ۭ), and the letter carrying it
    /// keeps its own rule (Abu, 2026-10-27: "it was just supposed to be bottom and top meem"). The whole
    /// letter was painted from 4.4.0, which hid the weight of 33 raas (بَصِيرُۢ) and 14 isti'la letters.
    ///
    /// The paint follows the GLYPH, though: a glyph takes the colour of its FIRST character, so a meem
    /// drawn inside a bigger glyph shows no colour of its own. The face shipped with 136 meems baked into
    /// the letter (حِلُّۢ, مُحِيطُۢ, كَافِرِۭ, the noon of أَنۢبِئۡهُم: 21 `calt` ligatures), so the whole letter
    /// was painted there until `Scripts/patch_iqlab_meem_glyphs.py` split each into the letter and the
    /// meem, drawn where they were (Abu, 2026-12-08: "the tiny meem isnt colored the whole letter is").
    /// The 61 meems that shared one mark with the kasra over them (قِۭ) were cut from it on 2026-12-24
    /// (`Scripts/patch_word_ligature_colors.py`). Another face may bake more, so the range still starts
    /// where the glyph that draws the meem starts.
    private func tinyMeemPaintRanges(clusters: [CharacterClusterInfo], index: Int) -> [NSRange] {
        let cluster = clusters[index]
        guard clusterHasTinyMeemIqlaabMark(cluster) else { return [] }
        var first = index, last = index
        while first > 0, !isWhitespaceOnly(clusters[first - 1]) { first -= 1 }
        while last + 1 < clusters.count, !isWhitespaceOnly(clusters[last + 1]) { last += 1 }
        let wordStart = clusters[first].utf16Range.lowerBound
        let glyphStarts = FontGlyphs.tinyMeemGlyphStarts(word: clusters[first...last].map(\.text).joined(),
                                                         fontName: drawingFontName)
        var ranges: [NSRange] = []
        var offset = cluster.utf16Range.lowerBound
        for scalar in cluster.text.unicodeScalars {
            let length = utf16Length(of: scalar)
            if scalar == Self.smallHighMeem || scalar == Self.smallLowMeem {
                // Never reach back past this letter, whatever the font did.
                let start = max(wordStart + (glyphStarts[offset - wordStart] ?? offset - wordStart), cluster.utf16Range.lowerBound)
                ranges.append(NSRange(location: start, length: offset + length - start))
            }
            offset += length
        }
        return ranges
    }

    private func clusterHasSmallHighYehMaddMark(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.contains(Self.smallHighYeh)
    }

    private func smallHighYehMaddPaintRanges(in cluster: CharacterClusterInfo) -> [NSRange] {
        // Color the whole carrier cluster (e.g. the ـۧ in ٱلنَّبِيِّـۧنَ), not just the bare small high yeh
        // mark, so this miniature natural madd actually shows (the font will not colour the bare mark).
        guard clusterHasSmallHighYehMaddMark(cluster) else { return [] }
        return [nsRange(for: cluster)]
    }

    private func hasFathatayn(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.contains(Self.fathatayn) || cluster.contains(Self.specialFathatayn)
    }

    private func isQalqalahEligible(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        guard clusters.indices.contains(index) else { return false }
        let cluster = clusters[index]
        if hasUthmaniSukoon(cluster) || hasStandardSukoon(cluster) {
            return true
        }
        return indexOfVerseFinalQalqalahCluster(clusters: clusters) == index
    }

    private func sourceRangeForSpecialNoonProxyMark(in cluster: CharacterClusterInfo) -> NSRange {
        for scalar in [UnicodeScalar(0x0657)!, UnicodeScalar(0x065E)!, UnicodeScalar(0x0656)!] {
            if let hit = scalarRange(in: cluster, scalar: scalar) {
                return hit
            }
        }
        return nsRange(for: cluster)
    }

    private func scalarRange(in cluster: CharacterClusterInfo, scalar wanted: UnicodeScalar) -> NSRange? {
        var offset = cluster.utf16Range.lowerBound
        for scalar in cluster.text.unicodeScalars {
            let length = utf16Length(of: scalar)
            if scalar == wanted {
                return NSRange(location: offset, length: length)
            }
            offset += length
        }
        return nil
    }

    private func primaryArabicLetterScalarRange(in cluster: CharacterClusterInfo) -> NSRange? {
        var offset = cluster.utf16Range.lowerBound
        for scalar in cluster.text.unicodeScalars {
            let length = utf16Length(of: scalar)
            let v = scalar.value
            if (0x0621...0x063A).contains(v) || (0x0641...0x064A).contains(v) || v == 0x0671 {
                return NSRange(location: offset, length: length)
            }
            offset += length
        }
        return nil
    }

    private func appendSpecialMaddPaintOps(
        text: String,
        range: NSRange,
        priority: Int,
        category: TajweedLegendCategory,
        into ops: inout [PaintOp]
    ) {
        let clusters = characterClusters(in: text)
        if category == .maddNatural,
           rangeContainsTanweenFathAlifMaddCarrier(range, clusters: clusters) {
            return
        }
        var paintedSpecialMark = false

        for cluster in clusters {
            guard utf16RangesOverlap(cluster.utf16Range, range) else { continue }
            if hasMaddah(cluster) {
                for maddRange in explicitMaddahPaintRanges(in: cluster) {
                    ops.append(PaintOp(range: maddRange, priority: priority, category: category, color: category.color))
                }
                paintedSpecialMark = true
                continue
            }
            let specialRanges = specialMaddScalarRanges(in: cluster)
            if specialRanges.isEmpty { continue }
            paintedSpecialMark = true
            for specialRange in specialRanges {
                ops.append(PaintOp(range: specialRange, priority: priority, category: category, color: category.color))
            }
        }

        if !paintedSpecialMark {
            ops.append(PaintOp(range: range, priority: priority, category: category, color: category.color))
        }
    }

    private func rangeContainsTanweenFathAlifMaddCarrier(_ range: NSRange, clusters: [CharacterClusterInfo]) -> Bool {
        for index in clusters.indices {
            let cluster = clusters[index]
            guard utf16RangesOverlap(cluster.utf16Range, range) else { continue }
            guard isBareAlifForMadd(cluster),
                  let previous = previousArabicLetterClusterIndex(clusters: clusters, before: index) else {
                continue
            }
            if hasFathatayn(clusters[previous]) {
                return true
            }
        }
        return false
    }

    private func utf16RangesOverlap(_ lhs: Range<Int>, _ rhs: NSRange) -> Bool {
        let rhsLower = rhs.location
        let rhsUpper = rhs.location + rhs.length
        return lhs.lowerBound < rhsUpper && lhs.upperBound > rhsLower
    }

    private func specialMaddScalarRanges(in cluster: CharacterClusterInfo) -> [NSRange] {
        var offset = cluster.utf16Range.lowerBound
        var ranges: [NSRange] = []
        for scalar in cluster.text.unicodeScalars {
            let length = utf16Length(of: scalar)
            if scalar == Self.daggerAlif || scalar == Self.maddah || scalar == Self.smallWaw || scalar == Self.smallYeh || scalar == Self.smallHighYeh {
                ranges.append(NSRange(location: offset, length: length))
            }
            offset += length
        }
        return ranges
    }

    private func explicitMaddahPaintRanges(in cluster: CharacterClusterInfo) -> [NSRange] {
        let hasTashkeelMaddCarrier = scalarRange(in: cluster, scalar: Self.daggerAlif) != nil ||
            scalarRange(in: cluster, scalar: Self.smallWaw) != nil ||
            scalarRange(in: cluster, scalar: Self.smallYeh) != nil ||
            scalarRange(in: cluster, scalar: Self.smallHighYeh) != nil
        if hasTashkeelMaddCarrier {
            return specialMaddScalarRanges(in: cluster)
        }

        var ranges: [NSRange] = []
        if let letterRange = primaryArabicLetterScalarRange(in: cluster) {
            ranges.append(letterRange)
        }
        if let maddahRange = scalarRange(in: cluster, scalar: Self.maddah) {
            ranges.append(maddahRange)
        }
        return ranges.isEmpty ? [nsRange(for: cluster)] : ranges
    }

    private func appendNuunMeemGhunnahHeuristicPaintOps(text: String, into ops: inout [PaintOp]) {
        let clusters = characterClusters(in: text)
        for idx in clusters.indices {
            let cluster = clusters[idx]

            // The small meem of iqlab, above (ۢ) or below (ۭ): only the glyph that draws it.
            if clusterHasTinyMeemIqlaabMark(cluster),
               !shouldSuppressTinyMeemIqlaab(clusters: clusters, index: idx) {
                for range in tinyMeemPaintRanges(clusters: clusters, index: idx) {
                    appendPaintOpIfVisible(range: range, priority: PaintPriority.tinyMeemIqlaab, category: .iqlaab, into: &ops)
                }
            }

            let base = cluster.primaryArabicLetter

            // نُـۨجِي (21:88): its second noon is written small over a tatweel, and hides before the jeem as a full
            // one would.
            if let noon = scalarRange(in: cluster, scalar: Self.smallHighNoon),
               let nextIndex = nextArabicLetterClusterIndex(clusters: clusters, after: idx),
               let nextBase = clusters[nextIndex].primaryArabicLetter {
                appendNoonSoundPaintOps(sourceRange: noon, targetRange: nsRange(for: clusters[nextIndex]), nextLetter: nextBase, into: &ops)
                continue
            }

            if let base,
               (base == "ن" || base == "م") && hasShadda(cluster) {
                // Global ghunnah: any noon or meem with shaddah. A tanween on that same letter is a
                // noon sound of its own (مُّسَمّٗى فَ 2:282, صُمّٞ وَ 6:39, مَنّٗا وَ 2:262: 24 sites): its
                // ikhfa or idgham into the next word is painted on the tanween mark, exactly as on a
                // letter without shadda, and the ghunnah then stops short of that mark so both show.
                // Until 2026-10-12 this branch left before the tanween was classified, so the rule
                // went unpainted (an izhar tanween, مًّ عِ 6:2, paints nothing and keeps the full ghunnah).
                var tanweenOps: [PaintOp] = []
                let tanweenRange = tanweenScalarRange(in: cluster)
                if let tanweenRange,
                   !isTanweenClusterAtAyahEnd(clusters: clusters, index: idx),
                   let nextIndex = tanweenFollowerIndex(clusters: clusters, after: idx),
                   let nextBase = clusters[nextIndex].primaryArabicLetter {
                    appendNoonSoundPaintOps(
                        sourceRange: tanweenRange,
                        targetRange: nsRange(for: clusters[nextIndex]),
                        nextLetter: nextBase,
                        into: &tanweenOps
                    )
                }
                let tanweenPainted = tanweenRange.map { range in
                    tanweenOps.contains { NSIntersectionRange($0.range, range).length > 0 }
                } ?? false
                appendShaddaGhunnahPaintOps(clusters: clusters, index: idx, excludingTanween: tanweenPainted, into: &ops)
                ops.append(contentsOf: tanweenOps)
                continue
            }

            // Tanween follows noon-sound rules; color source as tanween mark only.
            // Note: a tanween cluster that also carries the iqlaab tiny-meem mark (e.g. taa-marbuta ةٌۢ before
            // baa) still colors its tanween source as iqlaab - the tiny-meem mark above is painted separately.
            if tanweenScalarRange(in: cluster) != nil {
                guard let nextIndex = tanweenFollowerIndex(clusters: clusters, after: idx),
                      let nextBase = clusters[nextIndex].primaryArabicLetter else {
                    continue
                }
                appendNoonSoundPaintOps(
                    sourceRange: sourceRangeForNoonSound(in: cluster),
                    targetRange: nsRange(for: clusters[nextIndex]),
                    nextLetter: nextBase,
                    into: &ops
                )
                continue
            }

            // Meem with no tashkeel: classify from the next Arabic letter (ignoring spaces).
            if base == "م" && !hasAnyTashkeel(cluster) {
                guard let nextIndex = nextArabicLetterClusterIndex(clusters: clusters, after: idx),
                      let nextBase = clusters[nextIndex].primaryArabicLetter else {
                    continue
                }
                appendMeemNoTashkeelPaintOps(
                    sourceRange: nsRange(for: cluster),
                    targetRange: nsRange(for: clusters[nextIndex]),
                    nextLetter: nextBase,
                    into: &ops
                )
                continue
            }

            // Noon with no tashkeel: classify from the next Arabic letter (ignoring spaces).
            if base == "ن" && !hasAnyTashkeel(cluster) {
                // A noon carrying the small meem (مِنۢ, 270 sites) is the iqlab the meem above already
                // paints; painting the noon too coloured the whole letter.
                if clusterHasTinyMeemIqlaabMark(cluster) { continue }
                guard let nextIndex = nextArabicLetterClusterIndex(clusters: clusters, after: idx),
                      let nextBase = clusters[nextIndex].primaryArabicLetter else {
                    continue
                }
                appendNoonSoundPaintOps(
                    sourceRange: nsRange(for: cluster),
                    targetRange: nsRange(for: clusters[nextIndex]),
                    nextLetter: nextBase,
                    into: &ops
                )
                continue
            }

            // Special Uthmani marks requested by rule: دٗ / مٞ / تٖ style clusters.
            // Apply noon-sound mapping with idgham-only target coloring.
            if containsAnySpecialNextLetterTrigger(cluster) {
                guard let nextIndex = nextArabicLetterClusterIndex(
                    clusters: clusters,
                    after: idx,
                    skipFathataynCarrier: true
                ),
                      let nextBase = clusters[nextIndex].primaryArabicLetter else {
                    continue
                }
                appendNoonSoundPaintOps(
                    sourceRange: sourceRangeForSpecialNoonProxyMark(in: cluster),
                    targetRange: nsRange(for: clusters[nextIndex]),
                    nextLetter: nextBase,
                    into: &ops
                )
            }
        }
    }

    /// The letter a tanween's noon sound meets: the next Arabic letter past the word's silent tanween
    /// carrier, the alif or ى after a fathatayn and the alif after a dammatayn (بَلَٰٓؤٞاْ مُّبِينٌ 44:33,
    /// whose idgham went unpainted until 2026-10-04 because the lookup stopped on that alif).
    private func tanweenFollowerIndex(clusters: [CharacterClusterInfo], after index: Int) -> Int? {
        let skipFollower = hasFathatayn(clusters[index])
        guard var nextIndex = nextArabicLetterClusterIndex(
            clusters: clusters,
            after: index,
            skipFathataynCarrier: skipFollower
        ) else {
            return nil
        }
        if !skipFollower, isBareAlifForMadd(clusters[nextIndex]), hasStandardSukoon(clusters[nextIndex]),
           !hasMaddah(clusters[nextIndex]),
           let afterSilentAlif = nextArabicLetterClusterIndex(clusters: clusters, after: nextIndex) {
            nextIndex = afterSilentAlif
        }
        return nextIndex
    }

    private func isAlifLike(_ c: Character?) -> Bool {
        guard let c else { return false }
        return c == "ا" || c == "أ" || c == "إ" || c == "ئ" || c == "ؤ" || c == "آ" || c == "\u{671}"
    }

    /// Either laam of the Name. Neither is grayed, though the first one merges into the second and is not
    /// said: the King Fahd Complex's own tajweed mushaf prints both in black and only the alif in gray, and
    /// so does Quran.com (checked 2026-12-24, when Abu asked for the first). The Name has to END its word:
    /// ٱللَّهۡوِ (62:11) and ٱللَّهَبِ (77:31) are ordinary words, whose first laam is gray in both.
    private func isLamInAllahWord(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        let isFirstLam =
            index >= 1 &&
            isAlifLike(clusters[index - 1].primaryArabicLetter) &&
            index + 2 < clusters.count &&
            clusters[index + 1].primaryArabicLetter == "ل" &&
            clusters[index + 2].primaryArabicLetter == "ه" &&
            nameEndsTheWordAtHeh(clusters: clusters, index: index + 2)
        let isSecondLam =
            index >= 2 &&
            isAlifLike(clusters[index - 2].primaryArabicLetter) &&
            clusters[index - 1].primaryArabicLetter == "ل" &&
            index + 1 < clusters.count &&
            clusters[index + 1].primaryArabicLetter == "ه" &&
            nameEndsTheWordAtHeh(clusters: clusters, index: index + 1)
        return isFirstLam || isSecondLam
    }

    /// The laam of Allah's name that is written and not read: the first of the two in ٱللَّه, which merges into
    /// the second. `start` is the laam's place in `text` (utf16). لِلَّهِ has no such laam: its first is the
    /// preposition, read with its kasra.
    private func isUnreadLaamOfAllah(at start: Int, in text: String) -> Bool {
        let clusters = characterClusters(in: text)
        guard let index = clusters.firstIndex(where: { $0.utf16Range.lowerBound == start }) else { return false }
        return !hasAnyArabicMark(clusters[index]) && isLamInAllahWord(clusters: clusters, index: index)
            && !isPronouncedLamOfAllah(clusters: clusters, index: index)
    }

    private func isFirstLamOfAllahWord(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        guard clusters[index].primaryArabicLetter == "ل" else { return false }
        if index + 2 < clusters.count,
           clusters[index + 1].primaryArabicLetter == "ل",
           clusters[index + 2].primaryArabicLetter == "ه" {
            return nameEndsTheWordAtHeh(clusters: clusters, index: index + 2)
        }
        return index + 1 < clusters.count &&
            clusters[index + 1].primaryArabicLetter == "ه" &&
            hasShadda(clusters[index])
    }

    /// The laam of the name of Allah that is actually PRONOUNCED - the second one, the one carrying
    /// the shadda. The name is spelled with two laams (ٱ ل ل َّ ه): the first is silent, assimilated
    /// into the second, and the shadda on the second is what records that merge. So the heavy/light
    /// weight belongs to this cluster, and it is this cluster the color goes on.
    ///
    /// Both spellings are matched: `ٱللَّه` with the hamzat wasl, and the alif-less `لِلَّه` / `وَلِلَّه`,
    /// where the opening لِ is the preposition and the name's own first laam follows it.
    ///
    /// Note the two laams are separate grapheme CLUSTERS - the first carries no mark at all - so this
    /// looks at the previous and next cluster rather than inside this one. (Before the baked ٱللَّه
    /// ligature was removed from Uthmani.ttf in 2026-10-07 the whole name rendered as ONE glyph and
    /// no laam could be colored on its own, which is why this rule sat disabled.)
    private func isPronouncedLamOfAllah(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        guard clusters[index].primaryArabicLetter == "ل", hasShadda(clusters[index]) else { return false }
        // ... ه follows (the name always ends ـه) ...
        guard index + 1 < clusters.count, clusters[index + 1].primaryArabicLetter == "ه" else { return false }
        // ... and the name ENDS THE WORD at that ه. Without this the two look-alikes are painted as
        // the name: `ٱللَّهۡوِ` (62:11, the amusement) and `ٱللَّهَبِ` (111:1, the flame), whose letters run
        // ل + ل + ه and then keep going. The one word allowed to continue is the vocative `ٱللَّهُمَّ`
        // (Allahumma), which IS the name. This is the same test the red Highlight Allah makes
        // (`nameEndsTheWord` in Highlighted.swift) - the two must agree on what the name is.
        guard nameEndsTheWordAtHeh(clusters: clusters, index: index + 1) else { return false }
        // ... and a laam precedes it, which is the silent first laam of the name.
        //
        // That laam is NOT required to be bare. In `ٱللَّه` it is (the hamzat wasl carries the vowel),
        // but in the alif-less `لِلَّه` / `وَلِلَّه` the preposition's own kasra sits on it - and those are
        // 500+ of the name's sites. Requiring a bare laam here silently dropped every one of them.
        guard index >= 1, clusters[index - 1].primaryArabicLetter == "ل" else { return false }
        return true
    }

    /// Whether the ه at `index` ends its word - so the ل ل ه before it spells the NAME and not the
    /// opening of a longer word. A space, an ayah medallion, a stop sign or the end of the text all
    /// end it; so does م + the end, which is the vocative `ٱللَّهُمَّ`.
    private func nameEndsTheWordAtHeh(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        guard let next = nextArabicLetterClusterIndexInWord(clusters: clusters, after: index) else { return true }
        guard clusters[next].primaryArabicLetter == "م" else { return false }
        return nextArabicLetterClusterIndexInWord(clusters: clusters, after: next) == nil
    }

    /// The next Arabic LETTER inside THIS word - marks, stop signs and medallions are skipped, but a
    /// space ends the search and returns nil. Stopping at the word boundary is the whole point: the
    /// name is nearly always followed by another word (`ٱللَّهُ أَحَدٌ`), and scanning on into it made the
    /// word-end test read the NEXT word's first letter, which rejected all 2,703 real sites.
    private func nextArabicLetterClusterIndexInWord(clusters: [CharacterClusterInfo], after index: Int) -> Int? {
        var next = index + 1
        while next < clusters.count {
            let cluster = clusters[next]
            if isWhitespaceOnly(cluster) { return nil }
            if let base = cluster.primaryArabicLetter, isArabicLetterBase(base) { return next }
            next += 1
        }
        return nil
    }

    private func isLamConnectedToAllahWord(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        guard clusters[index].primaryArabicLetter == "ل" else { return false }
        if isLamInAllahWord(clusters: clusters, index: index) { return true }
        if isFirstLamOfAllahWord(clusters: clusters, index: index) { return true }
        let isSecondLamWithoutWasl =
            index > 0 &&
            clusters[index - 1].primaryArabicLetter == "ل" &&
            index + 1 < clusters.count &&
            clusters[index + 1].primaryArabicLetter == "ه"
        return isSecondLamWithoutWasl
    }

    private func isHamzatWaslConnectedToAllahWord(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        guard clusters[index].contains(Self.hamzatWasl), index + 3 < clusters.count else { return false }
        return clusters[index + 1].primaryArabicLetter == "ل" &&
            clusters[index + 2].primaryArabicLetter == "ل" &&
            clusters[index + 3].primaryArabicLetter == "ه"
    }

    private func isLamShamsiyah(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        guard clusters[index].primaryArabicLetter == "ل" else { return false }
        // Only the exact article shape ٱ + bare ل can trigger lam shamsiyyah.
        // Plain ا + ل appears inside normal words too, e.g. ٱلثَّالِثَةَ, and must not silence the لِ.
        guard !hasAnyArabicMark(clusters[index]) else { return false }
        if isLamInAllahWord(clusters: clusters, index: index) { return false }
        guard index >= 1 else { return false }
        guard clusters[index - 1].contains(Self.hamzatWasl) else { return false }
        guard index + 1 < clusters.count, let next = clusters[index + 1].primaryArabicLetter, TajweedRules.sunLetters.contains(next) else {
            return false
        }
        return true
    }

    private func rangeIncludesFirstAyahLetterHamzatWasl(_ range: NSRange, clusters: [CharacterClusterInfo]) -> Bool {
        guard let firstContentUTF16 = utf16StartOfFirstNonWhitespace(clusters: clusters),
              let firstCluster = clusters.first(where: { $0.utf16Range.lowerBound == firstContentUTF16 }),
              firstCluster.contains(Self.hamzatWasl) else {
            return false
        }
        return range.location < firstCluster.utf16Range.upperBound &&
            range.location + range.length > firstCluster.utf16Range.lowerBound
    }

    private func previousCluster(in clusters: [CharacterClusterInfo], before index: Int) -> CharacterClusterInfo? {
        guard index > 0 else { return nil }
        return clusters[index - 1]
    }

    private func previousArabicLetterClusterIndex(clusters: [CharacterClusterInfo], before index: Int) -> Int? {
        var i = index - 1
        while i >= 0 {
            let cluster = clusters[i]
            if isWhitespaceOnly(cluster) { return nil }
            if cluster.primaryArabicLetter != nil {
                return i
            }
            i -= 1
        }
        return nil
    }

    private func previousPronouncedArabicLetterClusterIndex(clusters: [CharacterClusterInfo], before index: Int) -> Int? {
        var i = index - 1
        while i >= 0 {
            let cluster = clusters[i]
            if isWhitespaceOnly(cluster) { return nil }
            guard cluster.primaryArabicLetter != nil else {
                i -= 1
                continue
            }
            if isSilentFinalLetter(clusters: clusters, index: i) {
                i -= 1
                continue
            }
            return i
        }
        return nil
    }

    private func hasHeavyOpenVowel(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.contains(Self.fatha) ||
        cluster.contains(Self.damma) ||
        cluster.contains(Self.fathatayn) ||
        cluster.contains(Self.dammatayn) ||
        cluster.contains(Self.specialFathatayn) ||
        cluster.contains(Self.specialDammatayn)
    }

    private func hasKasraFamily(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.contains(Self.kasra) ||
        cluster.contains(Self.kasratayn) ||
        cluster.contains(Self.specialKasratayn)
    }

    private func hasSukoon(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.contains(Self.sukoon) || cluster.contains(Self.sukoonUthmani)
    }

    private func hasDaggerAlif(_ cluster: CharacterClusterInfo) -> Bool {
        cluster.contains(Self.daggerAlif)
    }

    /// Heavy or light for the PRONOUNCED laam of the name, at `index`.
    ///
    /// The weight comes from the sound immediately before the NAME, not before this laam: heavy
    /// after a fatha or a damma (خَتَمَ ٱللَّهُ, هُوَ ٱللَّهُ), light after a kasra (بِسۡمِ ٱللَّهِ, فِي ٱللَّهِ).
    /// So the walk starts one cluster further back, past the name's own silent first laam - the
    /// laam that `isPronouncedLamOfAllah` just confirmed sits at `index - 1`. Starting at `index - 1`
    /// would read that laam's own fatha and call every site heavy, the basmala included.
    ///
    /// From there it also steps over the hamzat wasl (which has no sound of its own) and the silent
    /// carriers, so `وَمَا ٱللَّهُ` is heavy on the fatha of مَا and `فِي ٱللَّهِ` is light on the kasra of فِ.
    private func shouldUseHeavyAllahLam(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        // The laam's OWN vowel says nothing here, and must not be consulted: this laam always carries
        // the name's fatha (ل + shadda + fatha), so reading it would call every site heavy.
        //
        // Start the walk just before the NAME, not just before this laam. `index - 1` is the name's
        // silent first laam; in the `ٱللَّه` spelling that laam is bare and skipping it is all that is
        // needed, but in the alif-less `لِلَّه` / `وَلِلَّه` it IS the preposition and carries the kasra
        // that governs the weight - so step over it only when it has no vowel of its own.
        var previousIndex = index - 1
        if previousIndex >= 0, !hasAnyArabicMark(clusters[previousIndex]) {
            previousIndex -= 1
        }

        while previousIndex >= 0 {
            let previous = clusters[previousIndex]
            if isWhitespaceOnly(previous) || previous.contains(Self.hamzatWasl) || isAyahEndOrDecorativeCluster(previous) {
                previousIndex -= 1
                continue
            }
            if hasKasraFamily(previous) { return false }
            if hasFathaFamily(previous) || hasDammaFamily(previous) { return true }
            // An unvowelled carrier: the alif of `وَمَا ٱللَّهُ`, the ya of `فِي ٱللَّهِ`, the waw of
            // `أَبۡنَٰٓؤُاْ ٱللَّهِ`. It is silent, so the sound that governs the laam is the one before IT.
            // (`isSilentCarrierForAllahLamScan` wants an explicit sukoon, which these bare alifs do
            // not carry, so the walk used to stop here and call every one of them light.)
            if isSilentCarrierForAllahLamScan(previous) || isBareAlifForMadd(previous)
                || previous.primaryArabicLetter == "و" || isYaBase(previous) {
                previousIndex -= 1
                continue
            }
            return false
        }
        // Nothing before it: the name OPENS the ayah (2:15 ٱللَّهُ يَسۡتَهۡزِئُ, 2:255 ٱللَّهُ لَآ إِلَٰهَ, 31
        // sites). Started from there, the hamzat wasl is pronounced with a fatha, so the laam is
        // HEAVY - the same reading a reciter beginning at the ayah gives it.
        return true
    }

    private func isSilentCarrierForAllahLamScan(_ cluster: CharacterClusterInfo) -> Bool {
        guard let base = cluster.primaryArabicLetter else { return false }
        if cluster.contains(Self.hamzatWasl) { return true }
        if hasStandardSukoon(cluster), !hasUthmaniSukoon(cluster) {
            return base == "و" || isYaBase(cluster) || (base == "ا" && isBareAlifForMadd(cluster))
        }
        if base == "و", cluster.contains(Self.daggerAlif),
           !hasArabicVowelOnCluster(cluster), !hasShadda(cluster), !hasStandardSukoon(cluster), !hasUthmaniSukoon(cluster) {
            return true
        }
        return false
    }

    private func shouldUseHeavyColor(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        guard let base = clusters[index].primaryArabicLetter else { return false }

        // Seven istila letters: always tafkhim in coloring; vowels on the letter are ignored (sukun still gets its own higher-priority color).
        if isHeavyBaseLetter(clusters: clusters, index: index) {
            return true
        }

        if base == "ر" {
            return isHeavyRaa(clusters: clusters, index: index)
        }

        // The laam of the name of Allah: the one letter in the Quran whose weight depends on the
        // sound BEFORE it. Heavy after a fatha or a damma (ٱللَّهُ, قَالَ ٱللَّهُ), light after a kasra
        // (بِٱللَّهِ, لِلَّهِ). `shouldUseHeavyAllahLam` walks back past the hamzat wasl and the silent
        // carriers to find that sound.
        //
        // It is the SECOND laam that is pronounced (the first is silent, assimilated into the
        // shadda it carries), so the cluster this fires on is the shadda-bearing one:
        // `isPronouncedLamOfAllah` matches that, not the bare laam before it.
        if base == "ل", isPronouncedLamOfAllah(clusters: clusters, index: index) {
            return shouldUseHeavyAllahLam(clusters: clusters, index: index)
        }

        // Alif maqsuurah (ى) should NOT inherit heaviness from previous letters
        if base == "ى" {
            return false
        }

        if TajweedRules.alifFollowerLetters.contains(base), index > 0 {
            // The alif under the small upright zero (U+06E0) is dropped in connected reading, and the four
            // that end an ayah are left unpainted (`appendBareConsonantSilentPaintOps`). After a heavy raa
            // it took the raa's weight instead: قَوَارِيرَا۠ (76:15) was the one alif in the Quran drawn heavy
            // until 2026-10-28.
            if clusters[index].contains(Self.smallHighUprightRectangularZero) { return false }
            if let previous = previousArabicLetterClusterIndex(clusters: clusters, before: index),
               hasFathatayn(clusters[previous]),
               isSilentFinalLetter(clusters: clusters, index: index) {
                return false
            }
            return isHeavyCarrier(clusters: clusters, index: index - 1)
        }

        return false
    }

    /// The seven isti'la letters are heavy, with one written exception: a ص carrying the small high
    /// seen (ۜ U+06DC) is READ as seen, a light letter (يَبۡصُۜطُ 2:245, بَصۜۡطَةٗ 7:69; painted heavy
    /// until 2026-10-12). The Madinah mushaf writes the small seen BELOW the ص of ٱلۡمُصَيۡطِرُونَ
    /// (52:37), where the reading is the ص itself with seen only permitted; the app's text has it
    /// above there (a source-text defect, noted 2026-10-12), so that one word, ص then يۡ then ط,
    /// keeps its weight whichever mark it carries.
    private func isHeavyBaseLetter(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        guard let base = clusters[index].primaryArabicLetter, TajweedRules.heavyBaseLetters.contains(base) else { return false }
        return !isSadReadAsSeen(clusters: clusters, index: index)
    }

    private func isSadReadAsSeen(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        let cluster = clusters[index]
        guard cluster.primaryArabicLetter == "ص", cluster.contains(Self.smallHighSeen) else { return false }
        if let yaIndex = nextArabicLetterClusterIndexInWord(clusters: clusters, after: index),
           isYaBase(clusters[yaIndex]),
           hasUthmaniSukoon(clusters[yaIndex]) || hasStandardSukoon(clusters[yaIndex]),
           let taIndex = nextArabicLetterClusterIndexInWord(clusters: clusters, after: yaIndex),
           clusters[taIndex].primaryArabicLetter == "ط" {
            return false
        }
        return true
    }

    private func isHeavyCarrier(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        guard let base = clusters[index].primaryArabicLetter else { return false }
        if isHeavyBaseLetter(clusters: clusters, index: index) {
            return true
        }
        if base == "ر" {
            return isHeavyRaa(clusters: clusters, index: index)
        }
        return false
    }

    /// Heavy ra: normal connected reading follows local vowels; ayah-final raa follows the stopped sound.
    private func isHeavyRaa(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        guard clusters[index].primaryArabicLetter == "ر" else { return false }
        let current = clusters[index]
        if indexOfFinalPronouncedArabicLetterCluster(clusters: clusters) == index {
            // A tanween fath is not stopped on a sukoon: it turns into the 'iwad alif and the raa keeps
            // its fatha, so it is heavy whatever comes before it (سَعِيرًا 33:64, ذِكۡرٗا 18:70). The
            // letter-before rule below is for a raa stopped on a sukoon. 131 ayah ends were painted
            // light until 2026-10-27, 117 of them after a madd yaa.
            if hasFathatayn(current) { return true }
            guard let previousIndex = previousPronouncedArabicLetterClusterIndex(clusters: clusters, before: index) else { return false }
            let previous = finalRaaVowelContextCluster(clusters: clusters, previousIndex: previousIndex)
            if hasKasraFamily(previous) { return false }
            // A vowelled letter decides by its vowel, a waw included: past the saakin taa of وَٱلۡوَتۡرِ
            // (89:3) the waw is a consonant with a fatha, which the madd-waw test (a bare waw, or one
            // with a damma) painted light until 2026-10-27.
            if hasFathaFamily(previous) || hasDammaFamily(previous) { return true }
            // A bare madd waw or alif is heavy (ٱلۡأُمُورُ, ٱلنَّارِ); a bare madd yaa is not (قَدِيرٞ).
            if let base = previous.primaryArabicLetter, base == "و" || base == "ا" || base == "ى" {
                return !hasAnyTashkeel(previous)
            }
            return false
        }
        if hasKasraFamily(current) { return false }
        if hasHeavyOpenVowel(current) { return true }
        if hasSukoon(current) {
            switch saakinRaaVowelContext(clusters: clusters, index: index) {
            case .none:
                return false
            case .hamzatWasl:
                return true
            case .letter(let previous):
                // After a kasra a saakin raa is light, unless an isti'la letter that carries no kasra
                // follows it in the same word: قِرۡطَاسٖ 6:7, وَإِرۡصَادٗا 9:107, فِرۡقَةٖ 9:122, مِرۡصَادٗا 78:21,
                // لَبِٱلۡمِرۡصَادِ 89:14 were painted light until 2026-10-04. فِرۡقٖ at 26:63 (the qaf has a
                // kasra) may be read either way and stays light.
                if hasKasraFamily(previous) { return isFollowedInWordByOpenIstilaLetter(clusters: clusters, index: index) }
                if hasFathaFamily(previous) || hasDammaFamily(previous) { return true }
                if previous.primaryArabicLetter == "و" {
                    return !hasAnyTashkeel(previous)
                }
                if previous.primaryArabicLetter == "ا" || previous.primaryArabicLetter == "ى" {
                    return !hasAnyTashkeel(previous)
                }
                return false
            }
        }
        if hasShadda(current) { return true }
        guard let prev = previousCluster(in: clusters, before: index) else { return false }
        if hasKasraFamily(prev) { return true }
        if isYaaMaddLetterCluster(clusters: clusters, yaIndex: index - 1) { return true }
        return false
    }

    /// What a saakin raa leans on for its weight.
    private enum SaakinRaaVowelContext {
        /// The pronounced letter before it; its vowel decides.
        case letter(CharacterClusterInfo)
        /// Hamzatul-wasl comes right before it: always heavy.
        case hamzatWasl
        case none
    }

    /// A saakin raa right after hamzatul-wasl is heavy wherever it stands. Only an original kasra in
    /// the raa's own word thins a saakin raa, and a hamzatul-wasl never supplies one: read on from
    /// the word before, any kasra there is incidental (إِنِ ٱرۡتَبۡتُمۡ 5:106, أَمِ ٱرۡتَابُوٓاْ 24:50) or belongs to
    /// another word (رَبِّ ٱرۡجِعُونِ 23:99, ٱلَّذِي ٱرۡتَضَىٰ 24:55); started on, the hamza's own kasra is
    /// incidental too (ٱرۡجِعُوٓاْ 12:81, ٱرۡجِعۡ 27:37, ٱرۡجِعِيٓ 89:28).
    ///
    /// Until 2026-10-04 this reached back across the word boundary for a vowel and, at an ayah
    /// start, asked the third-letter rule for the hamza's own. A kasra found either way made the
    /// raa light, which was wrong at 12 of the 51 sites: the seven above, 17:24, 21:28, 65:4,
    /// 72:27, and 22:77, where the lookup landed on a silent alif.
    private func saakinRaaVowelContext(clusters: [CharacterClusterInfo], index: Int) -> SaakinRaaVowelContext {
        // Stops at the word boundary, so this only ever finds a hamzatul-wasl that sits in the raa's own word.
        guard let previousIndex = previousPronouncedArabicLetterClusterIndex(clusters: clusters, before: index) else {
            return .none
        }
        guard clusters[previousIndex].contains(Self.hamzatWasl) else {
            return .letter(clusters[previousIndex])
        }
        return .hamzatWasl
    }

    /// True when the next letter of the same word is one of the seven isti'la letters and carries no
    /// kasra. An isti'la letter in the NEXT word does not count (فَٱصۡبِرۡ صَبۡرٗا 70:5 stays light).
    private func isFollowedInWordByOpenIstilaLetter(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        var next = index + 1
        while next < clusters.count {
            let cluster = clusters[next]
            if isWhitespaceOnly(cluster) { return false }
            guard cluster.primaryArabicLetter != nil else {
                next += 1
                continue
            }
            return isHeavyBaseLetter(clusters: clusters, index: next) && !hasKasraFamily(cluster)
        }
        return false
    }

    private func finalRaaVowelContextCluster(clusters: [CharacterClusterInfo], previousIndex: Int) -> CharacterClusterInfo {
        let previous = clusters[previousIndex]
        guard hasSukoonOnClusterOrDetachedAfter(clusters: clusters, index: previousIndex),
              let beforeSukoonIndex = previousPronouncedArabicLetterClusterIndex(clusters: clusters, before: previousIndex) else {
            return previous
        }
        return clusters[beforeSukoonIndex]
    }

    private func hasSukoonOnClusterOrDetachedAfter(clusters: [CharacterClusterInfo], index: Int) -> Bool {
        guard clusters.indices.contains(index) else { return false }
        if hasSukoon(clusters[index]) { return true }
        guard index + 1 < clusters.count else { return false }
        let next = clusters[index + 1]
        guard next.primaryArabicLetter == nil else { return false }
        return hasSukoon(next)
    }

}
final class QuranData: ObservableObject {
    enum LoadState: Equatable {
        case idle
        case loadingCore
        case buildingIndexes
        case ready
        case failed
    }

    private enum RevelationSearchMode {
        case makkan
        case madinan
    }

    private static let makkanAliases: Set<String> = [
        "makkah", "makkan", "makki"
    ]

    private static let madinanAliases: Set<String> = [
        "madinah", "madinan", "madina", "madani"
    ]

    /// Surahs that should always display as less than one page in UI metadata.
    private static let forcedLessThanOnePageSurahIDs: Set<Int> = Set([82, 86, 87]).union(Set(90...114))

    struct SurahSearchIndexEntry: Identifiable, Codable, Equatable {
        let surahID: Int
        let nameEnglishUpper: String
        let nameTransliterationUpper: String
        let searchableBlob: String
        /// EACH name with its own spaces removed, NOT the whole blob glued into one string.
        ///
        /// The compacted form exists so a multi-word name survives being typed without its spaces
        /// ("albaqarah", "aliimran", "thecow") - 107 of the 114 surahs have at least one such name,
        /// so it is load-bearing. Compacting the whole BLOB, as this did until 2026-09-22, also
        /// deleted the spaces BETWEEN names and let a query match across the join: Maryam's
        /// "maryam" + "mary" became "maryammary", which contains "amma", so searching amma returned
        /// Maryam (Abu noticed). Per name, "amma" starts neither "maryam" nor "mary", and it still
        /// matches Muhammad, where it really is inside the word.
        ///
        /// Measured over all 114 surahs before the change: 0 real queries stop working - every name
        /// as written, every name compacted, and every single word of a name still resolves to its
        /// own surah.
        let compactSearchableNames: [String]

        var id: Int { surahID }

        /// True when `query` (already cleaned and space-stripped) appears in any ONE name.
        func matchesCompact(_ query: String) -> Bool {
            guard !query.isEmpty else { return false }
            return compactSearchableNames.contains { $0.contains(query) }
        }
    }

    struct JuzSearchIndexEntry: Identifiable, Codable, Equatable {
        let juzID: Int
        let searchableBlob: String
        let compactSearchableBlob: String

        var id: Int { juzID }
    }

    enum CountOperator {
        case equal
        case lessThan
        case lessThanOrEqual
        case greaterThan
        case greaterThanOrEqual
    }

    struct CountFilter {
        let op: CountOperator
        let value: Int
    }

    struct PageSectionData: Identifiable, Codable, Equatable {
        let page: Int
        let surahIDs: [Int]

        var id: Int { page }
    }

    struct JuzSectionData: Identifiable, Codable, Equatable {
        struct Row: Identifiable, Codable, Equatable {
            enum Kind: Codable, Equatable {
                case plain
                case start(ayah: Int)
                case end(ayah: Int)
            }

            let surahID: Int
            let kind: Kind

            var id: String {
                switch kind {
                case .plain:
                    return "\(surahID)-plain"
                case .start(let ayah):
                    return "\(surahID)-start-\(ayah)"
                case .end(let ayah):
                    return "\(surahID)-end-\(ayah)"
                }
            }

            /// The ayah the row says and opens, in the reader's own count. The juz table counts as Hafs does, and
            /// Juz 3 begins at 2:251 in Warsh, not 2:253 (2026-12-28: the row said 2:253 and opened there).
            var readerAyah: Int? {
                switch kind {
                case .plain: return nil
                case .start(let ayah): return QiraahComparison.readerNumber(forHafs: ayah, surahID: surahID)
                case .end(let ayah): return QiraahComparison.readerSpan(forHafs: ayah, surahID: surahID).upperBound
                }
            }
        }

        let juz: Juz
        let surahIDs: [Int]
        let rows: [Row]

        var id: Int { juz.id }
    }

    static let shared: QuranData = {
        let q = QuranData()
        // The watch defers the parse (quran.qpk + surahinfos.qpk, ~1.3 MB of LZMA on an S-series CPU)
        // until the launch cover has lifted - `AlIslamApp.warmUnderCover` kicks it right after the
        // reveal, and `QuranView.onAppear` is the backstop. A user who raised the wrist for prayer
        // times was paying the whole Quran load before seeing them.
        #if !os(watchOS)
        q.startLoading()
        #endif
        return q
    }()

    /// Starts the load if it has never run. Idempotent: a load in flight or finished is left alone.
    func ensureLoading() {
        guard loadState == .idle, loadTask == nil else { return }
        startLoading()
    }

    /// Set once the full "warm every surah" prewarm pass has completed (whether driven from the app root when
    /// the Adhan tab appears, or from QuranView). Shared so neither site repeats the broad pass.
    @MainActor static var didBroadPrewarm = false

    private let settings = Settings.shared

    @Published private(set) var quran: [Surah] = []
    @Published private(set) var loadState: LoadState = .idle {
        didSet { loadStateMirror.send(loadState) }
    }
    /// A thread-safe mirror of `loadState` for `waitForLoadState`. `$loadState` is the property
    /// wrapper's publisher, created lazily inside the wrapper, and two launch tasks reaching for it
    /// at once from worker threads raced on that creation (Thread Sanitizer, "Swift access race in
    /// QuranData.$loadState.getter", the 2026-10-12 stress walk). A `CurrentValueSubject` replays the
    /// current value to a new subscriber just as `@Published` does, and is safe from any thread.
    private let loadStateMirror = CurrentValueSubject<LoadState, Never>(.idle)
    /// Whether the published ayahs carry the seven verified riwayat's texts. A launch with Show
    /// Riwayah / Qiraah off leaves them out (`loadAttempt`). Thread-safe, as `loadStateMirror` is.
    private let qiraatTextsMirror = CurrentValueSubject<Bool, Never>(false)
    /// A screen that reads every riwayah asked for their texts (`qiraatTexts()`): every load keeps them
    /// from then on, whatever Show Riwayah / Qiraah says. Main thread.
    private var qiraatTextsWanted = false
    /// `qiraatTexts()` started the reload that brings them; later callers only wait for it.
    private var qiraatReloadRequested = false
    /// Notified on the main thread each time new ayahs are published (a launch, a reload): whatever was
    /// worked out from the old ones (the Qiraat Explorer's built places) is stale.
    static let didPublishAyahs = Notification.Name("QuranDataDidPublishAyahs")
    @Published private(set) var pageSections: [PageSectionData] = []
    @Published private(set) var juzSections: [JuzSectionData] = []
    @Published private(set) var revelationOrderSurahIDs: [Int] = []
    @Published private(set) var surahSearchIndex: [SurahSearchIndexEntry] = []
    @Published private(set) var isVerseSearchReady = false
    private(set) var verseIndex: [VerseIndexEntry] = []

    /// What `ayah(surah:ayah:)` and `surah(_:)` read: the surahs and both indexes as ONE value,
    /// swapped under a lock in the same step that publishes `quran`. They used to be three
    /// properties assigned one after another on the main actor while the word card's comparison,
    /// the hadith rows' highlight and the dua resolver read them from background tasks, so a reader
    /// could pair a new index with the old array (an out-of-range trap) or copy an array the main
    /// thread was releasing: the suspected source of the 2026-09-21 heap corruption (Quality Guide C5).
    private struct Lookup {
        var quran: [Surah] = []
        var surahIndex: [Int: Int] = [:]
        var ayahIndex: [[Int: Int]] = []
    }
    private let lookupLock = NSLock()
    private var lookupStorage = Lookup()
    private var lookup: Lookup {
        lookupLock.lock()
        defer { lookupLock.unlock() }
        return lookupStorage
    }
    /// Qiraah key the verse index was built for ("" = Hafs). Rebuild when display qiraah changes.
    private var cachedVerseIndexQiraah: String? = nil
    /// Qiraah key the boundary model was built for ("" = Hafs). Rebuild when display qiraah changes.
    private var cachedBoundaryQiraah: String? = nil
    /// Qiraah key for first page/juz ayah lookup tables ("" = Hafs).
    private var cachedFirstAyahLookupQiraah: String? = nil
    private var surahBoundaryModels = [Int: SurahBoundaryModel]()
    private var firstAyahByPage = [Int: (surah: Int, ayah: Int)]()
    private var firstAyahByJuz = [Int: (surah: Int, ayah: Int)]()
    /// Cached contiguous index list to avoid reallocating Array(verseIndex.indices) on every query.
    private var allVerseIndices: [Int] = []
    /// The immutable per-keystroke search snapshot, reused until the index is (re)built. Built/read only on
    /// the main actor (`verseSearchSnapshot()` is called from a View before its detached search task), and
    /// nil'd wherever the underlying index arrays change. Avoids reconstructing the 9-field struct each keystroke.
    private var cachedVerseSearchSnapshot: VerseSearchSnapshot?
    private var surahIDsByAyahCount = [Int: [Int]]()
    private var surahIDsByPageCount = [Int: [Int]]()
    private var surahIDsByJuz = [Int: [Int]]()
    private var juzSearchIndex: [JuzSearchIndexEntry] = []
    private var cachedSajdahAyahResults: [(surah: Surah, ayah: Ayah)]?
    private var cachedMuqattaatAyahResults: [(surah: Surah, ayah: Ayah)]?
    private var cachedPageAyahResults: [(page: Int, surah: Surah, ayah: Ayah)]?

    private var loadTask: Task<Void, Never>?
    private var searchIndexBuildTask: Task<Void, Never>?
    private var loadErrorDescription: String? = nil

    private init() { ObjectPublishCounter.attach(self, label: "QuranData") }

    private static let arFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "ar")
        return f
    }()

    struct VerseSearchSnapshot {
        let qiraahKey: String
        let verseIndex: [VerseIndexEntry]
        let allVerseIndices: [Int]
        /// The texts the entries were built from (a main-thread COW copy), for the on-demand lanes.
        let surahs: [Surah]
        let displayQiraah: String?
        /// The translation in another language the reader chose, searched beside the two in the index. Nil
        /// under another riwayah, where no translation is shown.
        var translation: QuranTranslationText? = nil

        private func ayah(of entry: VerseIndexEntry) -> (surahID: Int, ayah: Ayah)? {
            let si = Int(entry.surahOffset), ai = Int(entry.ayahOffset)
            guard surahs.indices.contains(si), surahs[si].ayahs.indices.contains(ai) else { return nil }
            return (surahs[si].id, surahs[si].ayahs[ai])
        }

        /// The Hafs ayah(s) whose transliteration and translations an entry's Latin was built from (see
        /// `buildVerseIndexEntries`): the row's own ayah on Hafs, the alignment's span under another
        /// riwayah. The exact and Search In lanes, and the ranked lanes, read through this so they test
        /// the words the index matched rather than Hafs's verse of the same NUMBER.
        func latinAyahs(of entry: VerseIndexEntry) -> [Ayah] {
            guard let hit = ayah(of: entry) else { return [] }
            return QuranData.latinAyahs(for: hit.ayah, in: surahs[Int(entry.surahOffset)],
                                        displayQiraah: displayQiraah, quranData: QuranData.shared)
        }

        /// The three Latin texts of `ayahs` in the index's own order (both translations, then the
        /// transliteration), each joined across an aligned span.
        static func latinText(_ ayahs: [Ayah]) -> String {
            [ayahs.map(\.textEnglishSaheeh).joined(separator: " "),
             ayahs.map(\.textEnglishMustafa).joined(separator: " "),
             recitedText(ayahs)].joined(separator: " ")
        }

        /// The transliteration as it is shown, then as it is typed (`LatinSpelling.recited`).
        static func recitedText(_ ayahs: [Ayah]) -> String {
            let line = ayahs.map(\.textTransliteration).joined(separator: " ")
            return line + " " + LatinSpelling.recited(line)
        }

        /// The entry's own Arabic, marks and all, in the riwayah the index was built from: what the
        /// ranked lane reads to put typed tashkeel first (`TashkeelRank`).
        func arabicText(of entry: VerseIndexEntry) -> String {
            guard let hit = ayah(of: entry) else { return "" }
            return hit.ayah.textArabic(for: displayQiraah, surahID: hit.surahID)
        }

        /// The tashkeel skeleton of the entry's raw Arabic, computed per candidate for `#` queries.
        private func tashkeelBlob(of entry: VerseIndexEntry) -> String {
            guard let hit = ayah(of: entry) else { return "" }
            return QuranBooleanQuery.tashkeelBlob(hit.ayah.textArabic(for: displayQiraah, surahID: hit.surahID))
        }

        /// The lowercased, whitespace-normalised English (Saheeh, Mustafa, transliteration), per candidate.
        private func exactEnglishBlob(of entry: VerseIndexEntry) -> String {
            let latin = latinAyahs(of: entry)
            guard !latin.isEmpty else { return "" }
            let own = translation?.text(surah: entry.surah, ayah: entry.ayah).map { " " + $0 } ?? ""
            return QuranBooleanQuery.exactPhraseBlob(Self.latinText(latin) + own)
        }

        /// The entry in the reader's own translation, folded; "" while there is none.
        private func translated(_ entry: VerseIndexEntry) -> String {
            guard let translation, let index = QuranAyahIndex.index(surah: entry.surah, ayah: entry.ayah) else { return "" }
            return translation.foldedForSearch().text(at: index)
        }

        /// The cleaned text of ONE lane of an entry (the translations, or the transliteration), built
        /// on demand from the raw ayah: the index keeps all three in one `englishBlob`, which is
        /// what a Search In filter has to see past. Nil for `.all`, where the blob itself is the answer.
        private func laneHaystack(of entry: VerseIndexEntry, lane: QuranSearchFilters.Lane) -> String? {
            guard lane != .all else { return nil }
            let latin = latinAyahs(of: entry)
            guard !latin.isEmpty else { return nil }
            let settings = Settings.shared
            switch lane {
            case .all:
                return nil
            case .translation:
                return settings.cleanSearch(latin.map(\.textEnglishSaheeh).joined(separator: " ")) + " "
                    + settings.cleanSearch(latin.map(\.textEnglishMustafa).joined(separator: " "))
                    + (translation == nil ? "" : " " + translated(entry))
            case .transliteration:
                return settings.transliterationSearchLanes(latin.map(\.textTransliteration).joined(separator: " "))
            }
        }

        /// Whether an ayah's own text holds the typed letters as typed (Exact Letters), read on demand:
        /// the Arabic for an Arabic query, every Latin text (or the one Search In names) for the rest.
        func holdsLetters(_ entry: VerseIndexEntry, _ scope: QuranSearchScope?) -> Bool {
            guard let scope, let letters = scope.letters else { return true }
            if letters.isArabic, letters.hold(in: arabicText(of: entry)) { return true }
            if letters.isArabic, translation == nil { return false }
            let latin = latinAyahs(of: entry)
            let own = translation == nil ? "" : " " + translated(entry)
            let text: String
            switch scope.lane {
            case .all: text = Self.latinText(latin) + own
            case .translation: text = latin.map(\.textEnglishSaheeh).joined(separator: " ") + " " + latin.map(\.textEnglishMustafa).joined(separator: " ") + own
            case .transliteration: text = Self.recitedText(latin)
            }
            return letters.hold(in: text)
        }

        /// `scope` narrows WHERE the scan looks (chosen surahs or juz, Makkan / Madinan, one Latin lane);
        /// it is tested before the text, so a narrow scope also makes the scan cheaper. Offsets count
        /// matches inside the scope, which keeps Load More honest as long as the scope is unchanged.
        /// `descending` scans from an-Nas back to al-Fatihah, so the first page is the last matches
        /// (the Quran tab's Desc, Abu 2026-11-30); offsets then count from the end, so Load More
        /// carries on backwards.
        func search(term raw: String, limit: Int = 10, offset: Int = 0, scope: QuranSearchScope? = nil,
                    descending: Bool = false) -> [VerseIndexEntry] {
            guard !verseIndex.isEmpty else { return [] }

            let q = Settings.shared.cleanSearch(raw, whitespace: true)
            guard !q.isEmpty else { return [] }
            if q.rangeOfCharacter(from: .decimalDigits) != nil { return [] }

            let booleanQuery = QuranBooleanQuery(raw)
            if let booleanQuery, booleanQuery.groups.isEmpty { return [] }

            let useArabic = raw.containsArabicLetters
            // The marks typed, where they decide what is found.
            let marks = scope?.letters == nil ? decidingMarks(raw) : nil

            if let booleanQuery {
                let found = booleanSearchResults(booleanQuery, useArabic: useArabic, heard: false, limit: limit,
                                                 offset: offset, scope: scope, descending: descending, marks: marks)
                // The letters are in the Quran with the marks typed: where they are not in this scope, nothing is.
                if marks != nil { return found }
                // Nothing at all (and not only nothing more): a word may have been typed from the ear.
                guard found.isEmpty, useArabic, scope?.letters == nil, booleanQuery.mayBeHeard,
                      offset == 0 || booleanSearchResults(booleanQuery, useArabic: true, heard: false, limit: 1,
                                                          offset: 0, scope: scope).isEmpty else { return found }
                return booleanSearchResults(booleanQuery, useArabic: true, heard: true, limit: limit,
                                            offset: offset, scope: scope, descending: descending)
            }

            let silentQuery = useArabic
                ? Settings.shared.cleanSearchIgnoringSilentArabicLetters(raw, whitespace: true)
                : nil
            let typed = regularSearchResults(
                for: q,
                rawQuery: raw,
                silentQuery: silentQuery,
                useArabic: useArabic,
                limit: limit,
                offset: offset,
                scope: scope,
                descending: descending,
                marks: marks
            )
            guard useArabic, typed.isEmpty, marks == nil else { return typed }
            // The typed spelling found nothing (on a later page: possibly just ran out, so ask once
            // more from the top). Then the spellings the mushaf uses for it, the first that occurs:
            // شيئا found none of the 76 ayahs with شَيۡـًٔا, موسي none of موسى's (2026-10-04, see
            // `SearchFoldTables.arabicQuerySpellings`). A spelling that occurs keeps its own rows only.
            if offset > 0, !regularSearchResults(for: q, rawQuery: raw, silentQuery: silentQuery, useArabic: true,
                                                 limit: 1, offset: 0, scope: scope).isEmpty {
                return typed
            }
            // The same letters first, a hamza on any seat and a last ي for a ى (`SpelledOtherwise`).
            if scope?.letters == nil, let spelled = SpelledOtherwise(raw) {
                let found = lineSearchResults(limit: limit, offset: offset, scope: scope, descending: descending) { spelled.isIn($0) }
                if !found.isEmpty { return found }
                if offset > 0, !lineSearchResults(limit: 1, offset: 0, scope: scope, descending: false, holds: { spelled.isIn($0) }).isEmpty {
                    return []
                }
            }
            let settings = Settings.shared
            for spelling in SearchFoldTables.arabicQuerySpellings(of: raw) {
                let folded = settings.cleanSearch(spelling, whitespace: true)
                guard !folded.isEmpty, folded != q else { continue }
                let silent = settings.cleanSearchIgnoringSilentArabicLetters(spelling, whitespace: true)
                guard !regularSearchResults(for: folded, rawQuery: spelling, silentQuery: silent, useArabic: true,
                                            limit: 1, offset: 0, scope: scope).isEmpty else { continue }
                return regularSearchResults(for: folded, rawQuery: spelling, silentQuery: silent, useArabic: true,
                                            limit: limit, offset: offset, scope: scope, descending: descending)
            }
            // Last, the words as they are heard, without the letters that joining drops (نبأ بني for نَبَأَ ٱبۡنَيۡ).
            guard scope?.letters == nil, let heard = HeardSearch(raw) else { return typed }
            return lineSearchResults(limit: limit, offset: offset, scope: scope, descending: descending) { heard.isIn($0) }
        }

        /// What the last searches typed with marks came to, by riwayah and words: the page's find asks again on every step.
        private static let marksAsked = NSCache<NSString, NSNumber>()

        /// The marks of an Arabic search, where they decide what it finds: some ayah of the Quran has the typed letters with
        /// those marks on them (`TashkeelRank.verdict`). Asked of the whole Quran whatever is searched, so the page, the surah and
        /// the Quran count by one rule. Nil where no marks were typed or nothing fits them: then the letters alone are looked for.
        func decidingMarks(_ raw: String) -> TashkeelRank.Query? {
            guard raw.containsArabicLetters else { return nil }
            let words = raw.removingAyahSearchOperators
            guard let marks = TashkeelRank.Query(words) else { return nil }
            let key = "\(displayQiraah ?? "")|\(words)" as NSString
            if let known = Self.marksAsked.object(forKey: key) { return known.boolValue ? marks : nil }
            let settings = Settings.shared, letters = settings.cleanSearch(words, whitespace: true)
            guard !letters.isEmpty, !verseIndex.isEmpty else { return nil }
            let silent = settings.cleanSearchIgnoringSilentArabicLetters(words, whitespace: true)
            var decides = false
            for (place, entry) in verseIndex.enumerated() {
                if place & 0x1FF == 0, Task.isCancelled { return nil }
                guard regularSearchEntryMatches(entry, cleanedQuery: letters, joinedQuery: nil, mushafQuery: nil, silentQuery: silent,
                                                joinedSilentQuery: nil, hamzaFilter: nil, useArabic: true),
                      TashkeelRank.verdict(marks, text: arabicText(of: entry)) == .agrees else { continue }
                decides = true
                break
            }
            Self.marksAsked.setObject(NSNumber(value: decides), forKey: key)
            return decides ? marks : nil
        }

        private func booleanSearchResults(_ query: QuranBooleanQuery, useArabic: Bool, heard: Bool, limit: Int, offset: Int,
                                          scope: QuranSearchScope?, descending: Bool = false,
                                          marks: TashkeelRank.Query? = nil) -> [VerseIndexEntry] {
            var filtered: [VerseIndexEntry] = []
            filtered.reserveCapacity(limit == .max ? 64 : min(limit, 64))

            var skipped = 0
            var scanned = 0
            let order: [Int] = descending ? verseIndex.indices.reversed() : Array(verseIndex.indices)
            for position in order {
                let entry = verseIndex[position]
                // Same abandoned-keystroke early-out as the regular scan - operator queries use the heavier
                // per-term matcher and never break at `limit` on rare matches, so they were the slowest AND
                // the only uninterruptible scan.
                scanned += 1
                if scanned & 0x1FF == 0, Task.isCancelled { break }
                if let scope, !scope.contains(surah: entry.surah, ayah: entry.ayah) { continue }
                guard matchesBooleanAyahSearch(entry: entry, useArabic: useArabic, query: query, lane: scope?.lane ?? .all,
                                               heard: heard ? HeardSearch.Line(arabicText(of: entry)) : nil),
                      holdsLetters(entry, scope) else { continue }
                if let marks, TashkeelRank.verdict(marks, text: arabicText(of: entry)) == .differs { continue }
                if skipped < offset { skipped += 1; continue }
                filtered.append(entry)
                if limit != .max, filtered.count >= limit { break }
            }
            return filtered
        }

        /// The ayahs whose own Arabic passes `holds`, for the searches that read it and not the index.
        private func lineSearchResults(limit: Int, offset: Int, scope: QuranSearchScope?, descending: Bool,
                                       holds: (String) -> Bool) -> [VerseIndexEntry] {
            var results: [VerseIndexEntry] = []
            var skipped = 0
            var scanned = 0
            for index in descending ? allVerseIndices.reversed() : allVerseIndices {
                scanned += 1
                if scanned & 0x1FF == 0, Task.isCancelled { break }
                guard verseIndex.indices.contains(index) else { continue }
                let entry = verseIndex[index]
                if let scope, !scope.contains(surah: entry.surah, ayah: entry.ayah) { continue }
                guard holds(arabicText(of: entry)) else { continue }
                if skipped < offset { skipped += 1; continue }
                results.append(entry)
                if limit != .max, results.count >= limit { break }
            }
            return results
        }

        /// The typed query plus its vocative-joined twin ("يا نساء" → "يانساء"), or nil when joining
        /// changes nothing. An ADDITIONAL lane, so the original spaced query still matches everything
        /// it used to.
        private func joinedArabicQueryVariant(_ query: String) -> String? {
            let joined = query.joiningVocativeYaForSearch
            return joined == query ? nil : joined
        }

        private func regularSearchResults(
            for cleanedQuery: String,
            rawQuery: String,
            silentQuery: String?,
            useArabic: Bool,
            limit: Int,
            offset: Int,
            scope: QuranSearchScope? = nil,
            descending: Bool = false,
            marks: TashkeelRank.Query? = nil
        ) -> [VerseIndexEntry] {
            // Plain substring search, returned in mushaf order. Word and sentence boundaries don't matter - a
            // query matches anywhere it appears (e.g. "رب" inside "ربهم"). Use the `=` operator for whole-word
            // / phrase matching, or `#` for an exact (case- and tashkeel-sensitive) substring. The scan exits
            // early at `limit` and runs off the main thread.
            var results: [VerseIndexEntry] = []
            results.reserveCapacity(limit == .max ? 64 : min(limit, 64))

            // Joined once per query, not per entry - the scan below visits up to 6,236 entries.
            let joinedQuery = useArabic ? joinedArabicQueryVariant(cleanedQuery) : nil
            // The mushaf's own spelling of the waw nouns (الزكاة is ٱلزَّكَوٰةَ there), tried beside the
            // typed one: the same word, so not a fallback (`SearchFoldTables.mushafReading`).
            let mushafQuery = useArabic ? SearchFoldTables.mushafReading(ofFolded: cleanedQuery) : nil
            let joinedSilentQuery = useArabic ? silentQuery.flatMap(joinedArabicQueryVariant) : nil
            // Built once too. Non-nil only when the reader typed a bare ء, and then it REPLACES the
            // ordinary Arabic test: the hamza lane is strictly stricter, so passing it implies passing
            // the plain one. Filtering here (not at the call site) keeps limit/offset paging honest.
            let hamzaFilter = useArabic ? Settings.HamzaPrecisionFilter(query: rawQuery) : nil

            let ownText = translation?.foldedForSearch()
            let ownQuery = translation?.folded(rawQuery) ?? ""
            let ownBytes = Array(ownQuery.utf8)
            func ownTextHolds(_ entry: VerseIndexEntry) -> Bool {
                guard let ownText, let index = QuranAyahIndex.index(surah: entry.surah, ayah: entry.ayah) else { return false }
                return ownText.contains(ownBytes, at: index)
            }

            var skipped = 0
            var scanned = 0
            for index in descending ? allVerseIndices.reversed() : allVerseIndices {
                // A superseded keystroke's scan (the task is cancelled the moment the next character
                // arrives) stops paying for the rest of the 6,236 entries - it matters most under Low
                // Power Mode, where every wasted scan competes with the keystroke that replaced it.
                scanned += 1
                if scanned & 0x1FF == 0, Task.isCancelled { break }
                guard verseIndex.indices.contains(index) else { continue }
                let entry = verseIndex[index]
                if let scope, !scope.contains(surah: entry.surah, ayah: entry.ayah) { continue }
                guard regularSearchEntryMatches(
                    entry,
                    cleanedQuery: cleanedQuery,
                    joinedQuery: joinedQuery,
                    mushafQuery: mushafQuery,
                    silentQuery: silentQuery,
                    joinedSilentQuery: joinedSilentQuery,
                    hamzaFilter: hamzaFilter,
                    useArabic: useArabic
                ) || ownTextHolds(entry) else { continue }
                // One Latin lane only: the blob matched somewhere in translation + transliteration, so
                // ask the chosen lane alone. Only blob matches pay for the on-demand fold.
                if !useArabic, let scope, scope.lane != .all,
                   let haystack = laneHaystack(of: entry, lane: scope.lane),
                   !haystack.contains(cleanedQuery), ownQuery.isEmpty || !haystack.contains(ownQuery) { continue }
                // Exact Letters, asked last: only what the folded text matched pays for reading its own.
                guard holdsLetters(entry, scope) else { continue }
                if let marks, TashkeelRank.verdict(marks, text: arabicText(of: entry)) == .differs { continue }
                if skipped < offset {
                    skipped += 1
                    continue
                }
                results.append(entry)
                if limit != .max, results.count >= limit { break }
            }
            return results
        }

        private func regularSearchEntryMatches(
            _ entry: VerseIndexEntry,
            cleanedQuery: String,
            joinedQuery: String?,
            mushafQuery: String?,
            silentQuery: String?,
            joinedSilentQuery: String?,
            hamzaFilter: Settings.HamzaPrecisionFilter?,
            useArabic: Bool
        ) -> Bool {
            // Pure substring (`contains`) - boundaries don't matter. Whole-word / phrase matching lives in
            // the `=` operator instead.
            if useArabic {
                // A bare ء in the query is a deliberate keystroke, so it has to survive the fold on BOTH
                // sides. This lane subsumes the ones below (dropping the hamza can only merge more words
                // together), so it stands alone rather than adding to them.
                if let hamzaFilter { return hamzaFilter.matches(lanes: entry.hamzaArabicBlob) }
                if entry.arabicBlob.contains(cleanedQuery) { return true }
                if let joinedQuery, entry.arabicBlob.contains(joinedQuery) { return true }
                if let mushafQuery, entry.arabicBlob.contains(mushafQuery) { return true }
                guard let silentQuery, !silentQuery.isEmpty else { return false }
                if entry.silentArabicBlob.contains(silentQuery) { return true }
                if let joinedSilentQuery, entry.silentArabicBlob.contains(joinedSilentQuery) { return true }
                return false
            }

            return entry.englishBlob.contains(cleanedQuery)
        }

        private func matchesBooleanAyahSearch(entry: VerseIndexEntry, useArabic: Bool, query: QuranBooleanQuery,
                                              lane: QuranSearchFilters.Lane = .all, heard: HeardSearch.Line? = nil) -> Bool {
            // A Search In lane swaps the Latin haystack for that lane's own text (built once per entry).
            let laneText = useArabic ? nil : laneHaystack(of: entry, lane: lane)
            let own = laneText == nil ? translated(entry) : ""
            // An Arabic term reads every lane the plain scan reads (the silent-letter fold, and the
            // hamza lane for a word typed with a bare ء): "Without" has to recognise a word wherever
            // searching for that word alone would find it.
            return query.matches(
                haystack: (useArabic ? entry.arabicBlob : (laneText ?? entry.englishBlob)) + (own.isEmpty ? "" : " " + own),
                tokens: (useArabic ? entry.arabicTokens : (laneText.map(searchTokens(from:)) ?? entry.englishTokens))
                    + (own.isEmpty ? [] : searchTokens(from: own)),
                silent: useArabic ? entry.silentArabicBlob : nil,
                heard: heard,
                hamzaLanes: useArabic ? { entry.hamzaArabicBlob } : nil,
                tashkeel: { tashkeelBlob(of: entry) },
                exactEnglish: { exactEnglishBlob(of: entry) }
            )
        }

        private func searchTokens(from cleanedText: String) -> [String] {
            cleanedText
                .split(separator: " ")
                .map(String.init)
                .filter { !$0.isEmpty }
        }
    }

    /// Internal, not private: the surah-list query grammar (`QuranData.surahListResults`, in
    /// QuranView.swift) resolves Arabic-Indic digits through it too.
    func arabicToEnglishNumber(_ arabicNumber: String) -> Int? {
        Self.arFormatter.number(from: arabicNumber)?.intValue
    }

    /// One-time cleanup: the static/dynamic plist cache layer is gone (the bundled .qpk packs made it
    /// redundant - they ARE the preprocessed form), but shipped versions left multi-MB cache files in
    /// Application Support. Delete the whole directory so users get the disk back.
    private static func purgeLegacyDerivedCaches() {
        // One-shot: after the first successful run the directory is gone; skip the syscall forever.
        let purgeFlag = "didPurgeLegacyQuranCaches"
        guard !UserDefaults.standard.bool(forKey: purgeFlag) else { return }
        defer { UserDefaults.standard.set(true, forKey: purgeFlag) }
        let fileManager = FileManager.default
        guard let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return }
        let directoryURL = baseURL
            .appendingPathComponent(AppIdentifiers.bundleIdentifier, isDirectory: true)
            .appendingPathComponent("QuranCache", isDirectory: true)
        try? fileManager.removeItem(at: directoryURL)
    }

    /// Source for a deferred index build: the texts the last load published, keyed by the qiraah they
    /// were read for. The index itself is built from this on the first search-field focus (or in its
    /// post-reveal slot on the full tier), never on the launch path any more.
    private var pendingVerseIndexSource: (qiraahKey: String, surahs: [Surah])?
    /// Set once any caller has asked for the index this session: from then on a reload (a qiraah
    /// switch) rebuilds it immediately, so an in-progress search is never left without one.
    private var verseIndexWanted = false
    private var verseIndexBuildGeneration = 0
    private var verseIndexBuildInFlight = false

    /// Build the ayah search index if it has not been built for the current text yet. Idempotent and
    /// cheap on every keystroke: a ready index or a build in flight returns at once. `.userInitiated`
    /// when someone is (about to be) waiting on it, `.utility` for the post-reveal prebuild.
    @MainActor
    func ensureVerseSearchIndex(priority: TaskPriority = .userInitiated) {
        #if !os(watchOS)
        verseIndexWanted = true
        guard !isVerseSearchReady, !verseIndexBuildInFlight,
              let source = pendingVerseIndexSource else { return }
        // For the riwayah on screen, not the one the load published: a riwayah switch reloads nothing,
        // and a build for the load's riwayah was thrown away as stale when it landed (2026-11-11).
        scheduleVerseSearchIndexBuild(qiraahKey: settings.displayQiraahForArabic ?? "", surahs: source.surahs, priority: priority)
        #endif
    }

    /// The Hafs ayah(s) an index row's Latin comes from, as `buildVerseIndexEntries` resolves them: the
    /// row's own ayah on Hafs; under another riwayah the ayah(s) the alignment pairs it with, and none
    /// when it pairs it with none. Every lane that reads an entry's Latin afresh goes through this.
    static func latinAyahs(for ayah: Ayah, in surah: Surah, displayQiraah: String?, quranData: QuranData) -> [Ayah] {
        guard let displayQiraah,
              let alignment = QiraahComparison.alignment(surahID: surah.id, tag: displayQiraah, quranData: quranData) else {
            return [ayah]
        }
        let span = alignment.hafsRangeForRiwayah[ayah.id].map(Array.init) ?? []
        return span.compactMap { number in
            surah.ayahs.indices.contains(number - 1) && surah.ayahs[number - 1].id == number
                ? surah.ayahs[number - 1] : surah.ayahs.first { $0.id == number }
        }
    }

    /// The same for an ayah known by its surah's number, from any thread: the surah's own search and the
    /// page find read the English and the transliteration through this, or under Warsh the verse beside the
    /// right one answers.
    static func latinAyahs(for ayah: Ayah, surahID: Int, displayQiraah: String?) -> [Ayah] {
        guard let displayQiraah,
              let alignment = QiraahComparison.alignment(surahID: surahID, tag: displayQiraah, quranData: .shared) else { return [ayah] }
        return (alignment.hafsRangeForRiwayah[ayah.id].map(Array.init) ?? []).compactMap { QuranData.shared.ayah(surah: surahID, ayah: $0) }
    }

    /// The lowercased, whitespace-normalised English of one index hit, computed on demand now that
    /// the index no longer stores it (the best-hit ranking's exact-phrase lane). The aligned Hafs
    /// ayah(s) under another riwayah, like the index's own `englishBlob`.
    @MainActor
    func exactEnglishBlob(for entry: VerseIndexEntry) -> String {
        let si = Int(entry.surahOffset), ai = Int(entry.ayahOffset)
        guard quran.indices.contains(si), quran[si].ayahs.indices.contains(ai) else { return "" }
        let latin = Self.latinAyahs(for: quran[si].ayahs[ai], in: quran[si],
                                    displayQiraah: settings.displayQiraahForArabic, quranData: self)
        return exactPhraseBlob(VerseSearchSnapshot.latinText(latin))
    }

    /// Off-main build of the 6,236-entry index, published atomically on the main actor. A `[weak self]`
    /// task at the caller's priority: the user is blocked on it when it comes from a search-field
    /// focus (`.userInitiated`, and `.utility` is the tier Low Power Mode throttles hardest - under LPM
    /// a utility build could take tens of seconds to appear, which read as "search is broken"). Only
    /// ever runs from a main-thread COW copy of the texts, never the live published array.
    @MainActor
    private func scheduleVerseSearchIndexBuild(qiraahKey: String, surahs: [Surah], priority: TaskPriority) {
        #if !os(watchOS)
        searchIndexBuildTask?.cancel()
        verseIndexBuildGeneration &+= 1
        let generation = verseIndexBuildGeneration
        verseIndexBuildInFlight = true

        searchIndexBuildTask = Task(priority: priority) { [weak self] in
            guard let self else { return }
            let built = await self.buildVerseIndexEntries(qiraahKey: qiraahKey, surahs: surahs)
            await MainActor.run {
                if self.verseIndexBuildGeneration == generation { self.verseIndexBuildInFlight = false }
                guard let built, !Task.isCancelled else { return }
                let currentQiraahKey = self.settings.displayQiraahForArabic ?? ""
                guard currentQiraahKey == qiraahKey else {
                    // The riwayah changed while this built. Nothing else asks again until a keystroke,
                    // and the search sat on "Preparing ayah search…" until then (2026-11-11).
                    if self.verseIndexBuildGeneration == generation {
                        self.scheduleVerseSearchIndexBuild(qiraahKey: currentQiraahKey, surahs: self.quran, priority: priority)
                    }
                    return
                }
                self.verseIndex = built
                self.allVerseIndices = Array(built.indices)
                self.cachedVerseIndexQiraah = qiraahKey
                self.cachedVerseSearchSnapshot = nil
                self.isVerseSearchReady = true
            }
        }
        #endif
    }

    /// The entries, or nil if cancelled part-way. Read out of the precomputed pack for this qiraah key
    /// when there is one (`VerseSearchPack`, Phase 10.14: the shipped Hafs pack, or the one this build
    /// wrote to Caches for another riwayah); an ayah the pack has no record for (one only another
    /// riwayah numbers, whose Hafs text is empty) is folded live, exactly as every ayah used to be.
    private func buildVerseIndexEntries(qiraahKey: String, surahs: [Surah], allowPack: Bool = true) async -> [VerseIndexEntry]? {
        let displayQiraah = qiraahKey.isEmpty ? nil : qiraahKey
        var vIndex: [VerseIndexEntry] = []
        vIndex.reserveCapacity(surahs.reduce(0) { $0 + $1.ayahs.count })
        let pack = allowPack ? VerseSearchPack.pack(for: qiraahKey, surahs: surahs) : nil
        #if DEBUG
        let started = DispatchTime.now().uptimeNanoseconds
        var computed = 0
        #endif

        for (surahOffset, surah) in surahs.enumerated() {
            // Another riwayah's rows are ITS ayahs, numbered its own way, while the translations and
            // the transliteration are Hafs's. Each row was given the Latin of the Hafs ayah with the same
            // NUMBER (2026-10-04): under Warsh, "no doubt" listed 2:2, whose Arabic there is Hafs 2:3,
            // and the matching ayah, Warsh 2:1, was not found. The Latin now comes from the Hafs
            // ayah(s) the alignment pairs the row with, and none when it pairs it with none.
            let alignment = displayQiraah.flatMap { QiraahComparison.alignment(surahID: surah.id, tag: $0, quranData: self) }
            for (ayahOffset, ayah) in surah.ayahs.enumerated() {
                if Task.isCancelled { return nil }
                // Only the ayahs the riwayah numbers: a row past its count holds Hafs's text, and
                // Warsh's index offered a "2:286" (2026-10-04).
                if let displayQiraah, !ayah.existsInQiraah(displayQiraah, surahID: surah.id) { continue }
                if let pack, let index = pack.recordIndex(surah: surah.id, ayah: ayah.id) {
                    vIndex.append(Self.verseIndexEntry(from: pack, record: pack.record(at: index),
                                                       surahOffset: surahOffset, ayahOffset: ayahOffset))
                    continue
                }
                #if DEBUG
                computed += 1
                #endif
                // surahID is REQUIRED for beta riwayat - without it both reads silently fall
                // back to Hafs and the index desyncs from what the reader displays.
                let raw = ayah.textArabic(for: displayQiraah, surahID: surah.id)
                // `removeDots: false`: the default follows the Hide Arabic Dots switch, and a dotless
                // clean lane is not what a typed query folds to (and not what the shipped pack holds).
                let clean = ayah.textCleanArabic(for: displayQiraah, surahID: surah.id, removeDots: false)
                let latin: [Ayah]
                if let alignment {
                    let span = alignment.hafsRangeForRiwayah[ayah.id].map(Array.init) ?? []
                    latin = span.compactMap { number in
                        surah.ayahs.indices.contains(number - 1) && surah.ayahs[number - 1].id == number
                            ? surah.ayahs[number - 1] : surah.ayahs.first { $0.id == number }
                    }
                } else {
                    latin = [ayah]
                }
                vIndex.append(
                    makeVerseIndexEntry(
                        surahID: surah.id,
                        ayahID: ayah.id,
                        surahOffset: surahOffset,
                        ayahOffset: ayahOffset,
                        rawArabic: raw,
                        cleanArabic: clean,
                        englishSaheeh: latin.map(\.textEnglishSaheeh).joined(separator: " "),
                        englishMustafa: latin.map(\.textEnglishMustafa).joined(separator: " "),
                        transliteration: LatinSpelling.recited(latin.map(\.textTransliteration).joined(separator: " "))
                    )
                )
            }
            await Task.yield()
        }
        #if DEBUG
        if RenderCounter.enabled {
            let ms = Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000
            NSLog("VERSE INDEX %@ %d entries %.1f ms (%d folded live)", pack == nil ? "built" : "from pack", vIndex.count, ms, computed)
        }
        #endif
        return Task.isCancelled ? nil : vIndex
    }

    /// The index entry a pack record stands for: the same four blobs the fold produced, the ids and the
    /// positions into the live texts filled in here.
    private static func verseIndexEntry(from pack: VerseSearchPack.Pack, record: VerseSearchPack.Pack.Record,
                                        surahOffset: Int, ayahOffset: Int) -> VerseIndexEntry {
        VerseIndexEntry(
            id: "\(record.surah):\(record.ayah)",
            surah: record.surah,
            ayah: record.ayah,
            surahOffset: Int32(surahOffset),
            ayahOffset: Int32(ayahOffset),
            arabicBlob: pack.string(record, field: VerseSearchPack.Field.arabic),
            silentArabicBlob: pack.string(record, field: VerseSearchPack.Field.silent),
            hamzaArabicBlob: record.flags & VerseSearchPack.Flag.hamzaPresent != 0
                ? pack.string(record, field: VerseSearchPack.Field.hamza) : nil,
            englishBlob: pack.string(record, field: VerseSearchPack.Field.english)
        )
    }

    #if DEBUG
    /// `PrecomputedPackTests`: the index built the slow way and the index read out of the pack, so the
    /// two can be compared entry by entry.
    func buildVerseIndexEntriesForTests(qiraahKey: String, surahs: [Surah], allowPack: Bool) async -> [VerseIndexEntry]? {
        await buildVerseIndexEntries(qiraahKey: qiraahKey, surahs: surahs, allowPack: allowPack)
    }
    #endif

    #if !os(watchOS)
    /// The missed-invalidation escape hatch for `verseSearchSnapshot()`: the index's qiraah didn't match the
    /// display qiraah and no scheduled build is in flight, so rebuild off-main from a main-thread copy of
    /// `quran` and publish atomically. MUST be called on the main actor (it snapshots `quran` there).
    @MainActor
    private func scheduleFallbackVerseIndexRebuild(qiraahKey: String) {
        scheduleVerseSearchIndexBuild(qiraahKey: qiraahKey, surahs: quran, priority: .userInitiated)
    }
    #endif

    private func startLoading() {
        guard loadTask == nil else { return }
        // `.userInitiated`: this fires at app launch (QuranData.shared is created up front) while the app
        // opens on the Adhan tab. It runs on a BACKGROUND thread (it's a detached parse + index build), so it
        // doesn't block the Adhan tab's first paint - and the heavy launch *main-thread* work (prayer-time
        // scheduling) is now deferred off the synchronous path separately, so this no longer contends with it.
        // The higher QoS gets the Quran data ready before the user navigates to the Quran tab, so opening it
        // doesn't catch the load mid-flight (which lands data while the view is on screen and stutters). The
        // search-index build remains a separate lower-priority task.
        loadTask = Task(priority: .userInitiated) { [weak self] in
            await self?.load()
        }
    }

    /// Re-merge the data when the user toggles "show qiraah" on (qiraat overlays are skipped at launch
    /// for speed when it is off). Runs in the background and keeps the already-shown data visible until
    /// the new data is ready, so there is no lag or launch-screen flash. No-op until the first load finishes.
    func reloadForQiraahAvailabilityChange() {
        guard loadState == .ready || loadState == .failed else { return }
        loadTask?.cancel()
        loadTask = Task(priority: .utility) { [weak self] in
            guard let self else { return }
            try? await self.loadAttempt()
            await MainActor.run { self.loadTask = nil }
        }
    }

    private func invalidateDerivedResultCaches() {
        cachedSajdahAyahResults = nil
        cachedMuqattaatAyahResults = nil
        cachedPageAyahResults = nil
        invalidatePageJuzResultMemos()
    }

    private func searchTokens(from cleanedText: String) -> [String] {
        cleanedText
            .split(separator: " ")
            .map(String.init)
            .filter { !$0.isEmpty }
    }

    private func exactPhraseBlob(_ text: String) -> String {
        text
            .lowercased()
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    private func makeVerseIndexEntry(
        surahID: Int,
        ayahID: Int,
        surahOffset: Int,
        ayahOffset: Int,
        rawArabic: String,
        cleanArabic: String,
        englishSaheeh: String,
        englishMustafa: String,
        transliteration: String
    ) -> VerseIndexEntry {
        // Three Arabic lanes per ayah: the raw fold (dagger alif → full ا: "يانسا", "ابراهيم"), the
        // pre-cleaned display text, and the dagger-DROPPED fold ("ينسا", "ابرهيم") - so typed spellings
        // with or without the alif the mushaf writes as a superscript both land. The dagger lane is
        // dropped when it folds to the same bytes as the raw one (~30% of ayahs carry no dagger alif),
        // so those entries don't pay for a duplicate copy of their own text.
        let rawArabicFold = settings.cleanSearch(rawArabic)
        let daggerlessFold = settings.cleanSearch(rawArabic.removingDaggerAlifForSearch)
        let arabicBlob = ([rawArabicFold, settings.cleanSearch(cleanArabic)]
            + (daggerlessFold == rawArabicFold ? [] : [daggerlessFold]))
            .joined(separator: " ")
        // Each text's silent fold once, for this lane and the hamza lane below (Phase 10.1).
        let rawSilent = rawArabic.removingSilentArabicLettersForSearch
        let cleanSilent = cleanArabic.removingSilentArabicLettersForSearch
        let silentArabicBlob = [
            settings.cleanSearchIgnoringSilentArabicLetters(silentFold: rawSilent),
            settings.cleanSearchIgnoringSilentArabicLetters(silentFold: cleanSilent)
        ].joined(separator: " ")
        // The transliteration rides twice: as typed in the pack, and vowel-folded (see
        // `Settings.foldedTransliterationForSearch`), so "rahmaan" and "rahman" both land.
        let englishBlob = ([englishSaheeh, englishMustafa, transliteration]
            .map { settings.cleanSearch($0) }
            + [settings.foldedTransliterationForSearch(transliteration)])
            .joined(separator: " ")
        return VerseIndexEntry(
            id: "\(surahID):\(ayahID)",
            surah: surahID,
            ayah: ayahID,
            surahOffset: Int32(surahOffset),
            ayahOffset: Int32(ayahOffset),
            arabicBlob: arabicBlob,
            silentArabicBlob: silentArabicBlob,
            hamzaArabicBlob: Settings.HamzaPrecisionFilter.corpusLanes(for: [rawArabic, cleanArabic],
                                                                       silentFolds: [rawSilent, cleanSilent]),
            englishBlob: englishBlob
        )
    }

    func waitUntilLoaded() async {
        await waitForLoadState { $0 == .ready || $0 == .failed }
    }

    func waitUntilCoreLoaded() async {
        await waitForLoadState { $0 == .buildingIndexes || $0 == .ready || $0 == .failed }
    }

    /// Suspend until `loadState` satisfies `done`. Subscribes to the published state rather than
    /// polling it: `@Published` replays the current value to a new subscriber, so a store that is already
    /// there returns at once, and a store still loading wakes exactly when the state changes. The 25 ms
    /// sleep loops this replaces were timers Low Power Mode throttles, with a dozen launch tasks each
    /// running one. A store whose load never started (the watch defers it past the reveal) returns too:
    /// there is nothing to wait for. A cancelled caller leaves at the next state change.
    private func waitForLoadState(_ done: @escaping (LoadState) -> Bool) async {
        for await state in loadStateMirror.values {
            if done(state) || Task.isCancelled { return }
            if await MainActor.run(body: { self.loadTask == nil }) { return }
        }
    }

    var isReadyForUI: Bool {
        loadState == .ready
    }

    /// Whether every verified riwayah's text is in the ayahs now (`qiraatTexts()`).
    var carriesQiraatTexts: Bool { qiraatTextsMirror.value }

    /// The Qiraat Explorer reads every riwayah, and a launch with Show Riwayah / Qiraah off (the default)
    /// leaves the seven verified riwayat's texts out, so the Explorer read them all as missing (Warsh "not
    /// a separate ayah" at 2:9, 2026-11-30). Asks for them, reloading in the background as turning the
    /// setting on does, and returns once the ayahs carry them: true, or false if the load failed or took
    /// more than 15 seconds. Returns at once when they are in.
    func qiraatTexts() async -> Bool {
        if qiraatTextsMirror.value { return true }
        await MainActor.run { self.qiraatTextsWanted = true }
        // A load already running read the setting before the wish: let it land, then reload if it
        // still came without them. The first reload request wins; later callers only wait.
        await waitForLoadState { $0 == .ready || $0 == .failed }
        if qiraatTextsMirror.value { return true }
        await MainActor.run {
            guard !self.qiraatTextsMirror.value, !self.qiraatReloadRequested else { return }
            self.qiraatReloadRequested = true
            self.reloadForQiraahAvailabilityChange()
        }
        let mirror = qiraatTextsMirror
        return await withTaskGroup(of: Bool.self) { group in
            group.addTask {
                for await carries in mirror.values where carries { return true }
                return false
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: 15_000_000_000)
                return false
            }
            let first = await group.next() ?? false
            group.cancelAll()
            return first
        }
    }

    var isCoreReadyForUI: Bool {
        loadState == .buildingIndexes || loadState == .ready
    }

    var shouldWaitForFullLaunchReadiness: Bool {
        // Reveal as soon as the core Quran data is applied (loadState == .buildingIndexes). The verse-search
        // index finishes building a moment later in the background (see `scheduleVerseSearchIndexBuild`),
        // and search shows a brief "preparing" state until it does - no reason to hold the launch screen.
        false
    }

    var hasLoadFailed: Bool {
        loadState == .failed
    }

    private func load() async {
        await MainActor.run {
            self.loadState = .loadingCore
            self.loadErrorDescription = nil
            self.isVerseSearchReady = false
        }

        #if DEBUG
        // "-slowQuranLoad": hold the core load for 3 s, so a launch can be made to LOSE the race the
        // page-mode auto-open ran against it (`QuranView.openMushafWhereLeftOff`, 2026-10-22). On
        // the simulator the text lands in ~300 ms and that race was never visible without this.
        if ProcessInfo.processInfo.arguments.contains("-slowQuranLoad") {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
        }
        #endif
        // Off the load path: reclaim the disk the retired plist cache layer left behind.
        Task.detached(priority: .background) {
            Self.purgeLegacyDerivedCaches()
        }

        defer {
            Task { @MainActor in
                self.loadTask = nil
            }
        }

        let maxAttempts = 2
        for attempt in 1...maxAttempts {
            do {
                try await loadAttempt()
                await MainActor.run {
                    self.loadState = .ready
                    LaunchClock.mark("quran data: ready")
                    // The Quran-widget snapshot writer silently no-ops while `quran` is still empty, and
                    // its other triggers (page flip, backgrounding) can all fire before the load finishes -
                    // after which nothing retried, so the widgets sat on sample data until the next reading
                    // session. Data just became available: write the snapshot now, but only if the one on
                    // disk is missing or from an earlier day (every launch used to rebuild and reload all four).
                    if Settings.isAppProcess {
                        Settings.shared.refreshQuranWidgetsIfStale()
                    }
                }
                return
            } catch {
                let message = "Failed to load Quran attempt \(attempt)/\(maxAttempts): \(error.localizedDescription)"
                logger.error("\(message)")
                await MainActor.run {
                    self.loadErrorDescription = message
                }

                if attempt < maxAttempts {
                    // Small backoff avoids repeated pressure spikes on slower devices.
                    try? await Task.sleep(nanoseconds: 180_000_000)
                    continue
                }
            }
        }

        await MainActor.run {
            self.loadState = .failed
        }
    }

    private func loadAttempt() async throws {
        // A reload changes which riwayah texts the ayahs carry (see `includeQiraat` below).
        QiraahAyahCountCache.purge()
        // Most users never look at other qiraat, so decoding the 7 overlay columns on every launch is
        // wasted work. Only include them when the user actually shows qiraah (or has a non-Hafs display
        // selected). When they later enable it, `reloadForQiraahAvailabilityChange()` re-runs this in the
        // background so there is no lag.
        let includeQiraat = await MainActor.run {
            settings.showQiraahDetails || settings.displayQiraahForArabic != nil || self.qiraatTextsWanted
        }

        // The bundled .qpk packs are the only source: what used to be 16.8 MB of JSON is 3.1 MB,
        // memory-mapped, with ayah text staying on disk until a block is actually read, and no JSON
        // decode at all. `QuranPackLoader` was verified to produce models identical to the retired
        // JSON path (216,885 assertions, with and without qiraat), so everything downstream - derived
        // metadata, boundary models, search indexes - is untouched and unaware.
        guard let packed = QuranPackLoader.quran(includeQiraat: includeQiraat) else {
            throw NSError(domain: "QuranData", code: 1, userInfo: [NSLocalizedDescriptionKey: "quran.qpk missing or unreadable"])
        }
        let surahsToPublish = applyDerivedSurahMetadata(to: packed, displayQiraah: nil)

        let (sIndex, aIndex) = buildIndexes(for: surahsToPublish)
        let preprocessedSections = buildPreprocessedSections(for: surahsToPublish)
        let surahSearchIndex = buildSurahSearchIndex(for: surahsToPublish)
        let countIndexes = buildSurahCountIndexes(for: surahsToPublish)
        let surahIDsByJuz = Dictionary(uniqueKeysWithValues: preprocessedSections.juzSections.map { ($0.juz.id, $0.surahIDs) })
        let juzSearchIndex = buildJuzSearchIndex()

        // Single main-actor hop so QuranView re-renders once, not twice (publishing `quran` and then the
        // index batch separately triggered two heavy first builds in a row).
        await MainActor.run {
            self.quran = surahsToPublish
            // Again, at the publish: the purge at the top of this function ran while the OLD surahs
            // were still on screen, and a row rendered during the pack read re-filled the cache from
            // texts without the overlays (Warsh al-Baqarah counted 286 until the next relaunch).
            QiraahAyahCountCache.purge()
            self.invalidateDerivedResultCaches()
            self.lookupLock.lock()
            self.lookupStorage = Lookup(quran: surahsToPublish, surahIndex: sIndex, ayahIndex: aIndex)
            self.lookupLock.unlock()
            self.pageSections = preprocessedSections.pageSections
            self.juzSections = preprocessedSections.juzSections
            self.revelationOrderSurahIDs = preprocessedSections.revelationOrderSurahIDs
            self.surahSearchIndex = surahSearchIndex
            self.surahIDsByAyahCount = countIndexes.ayah
            self.surahIDsByPageCount = countIndexes.page
            self.surahIDsByJuz = surahIDsByJuz
            self.juzSearchIndex = juzSearchIndex
            self.loadState = .buildingIndexes
            self.qiraatTextsMirror.send(includeQiraat)
            NotificationCenter.default.post(name: Self.didPublishAyahs, object: self)
            LaunchClock.mark("quran data: core ready")
        }

        let displayQiraah = await MainActor.run { settings.displayQiraahForArabic }

        let boundaryModels = buildBoundaryModels(for: surahsToPublish, displayQiraah: displayQiraah)
        let firstAyahLookups = buildFirstAyahLookups(for: surahsToPublish, displayQiraah: displayQiraah)
        let finalizedQiraahKey = displayQiraah ?? ""

        await MainActor.run {
            self.verseIndex = []
            self.allVerseIndices = []
            self.cachedVerseIndexQiraah = finalizedQiraahKey
            self.surahBoundaryModels = boundaryModels
            self.cachedBoundaryQiraah = finalizedQiraahKey
            self.firstAyahByPage = firstAyahLookups.page
            self.firstAyahByJuz = firstAyahLookups.juz
            self.cachedFirstAyahLookupQiraah = finalizedQiraahKey
            self.isVerseSearchReady = false
        }

        // The ayah search index is no longer built on every launch (300-800 ms of CPU and ~10 MB for
        // a search most sessions never run). It waits for the first search-field focus
        // (`ensureVerseSearchIndex`) or its post-reveal slot on the full tier; only a session that has
        // already asked for it rebuilds straight away here (a qiraah switch mid-search).
        await MainActor.run {
            self.pendingVerseIndexSource = (finalizedQiraahKey, surahsToPublish)
            if self.verseIndexWanted {
                self.scheduleVerseSearchIndexBuild(qiraahKey: finalizedQiraahKey, surahs: surahsToPublish, priority: .userInitiated)
            }
            self.loadState = .ready
        }
    }

    private func applyDerivedSurahMetadata(to surahs: [Surah], displayQiraah: String?) -> [Surah] {
        guard !surahs.isEmpty else { return surahs }

        return surahs.enumerated().map { index, surah in
            let derivedLessThanOnePage: Bool = {
                if Self.forcedLessThanOnePageSurahIDs.contains(surah.id) { return true }
                if let explicit = surah.isLessThanOnePage { return explicit }
                guard surah.pageCount == 1 else { return false }
                guard index + 1 < surahs.count else { return false }

                let ayahsForQiraah = surah.ayahs.filter { $0.existsInQiraah(displayQiraah, surahID: surah.id) }
                guard let currentLastAyah = ayahsForQiraah.last,
                      let currentLastPage = currentLastAyah.page else {
                    return false
                }

                let nextSurah = surahs[index + 1]
                guard let nextFirstAyah = nextSurah.ayahs.first(where: { $0.existsInQiraah(displayQiraah, surahID: nextSurah.id) }),
                      let nextFirstPage = nextFirstAyah.page else {
                    return false
                }

                return currentLastPage == nextFirstPage
            }()

            return Surah(
                id: surah.id,
                idArabic: surah.idArabic,
                nameArabic: surah.nameArabic,
                nameTransliteration: surah.nameTransliteration,
                nameEnglish: surah.nameEnglish,
                similarNames: surah.similarNames,
                type: surah.type,
                numberOfAyahs: surah.numberOfAyahs,
                revelationOrder: surah.revelationOrder,
                revelationExceptions: surah.revelationExceptions,
                pageStart: surah.pageStart,
                pageEnd: surah.pageEnd,
                numberOfPages: surah.numberOfPages,
                isLessThanOnePage: derivedLessThanOnePage,
                firstJuz: surah.firstJuz,
                lastJuz: surah.lastJuz,
                juzs: surah.juzs,
                juzChangesWithinSurah: surah.juzChangesWithinSurah,
                ayahs: surah.ayahs
            )
        }
    }

    // NOTE: There is deliberately no synchronous rebuildVerseIndex() anymore. The full 6,236-entry index
    // build MUST run off-main (`scheduleVerseSearchIndexBuild` / `scheduleFallbackVerseIndexRebuild`):
    // running it inline on the main thread - which the search path once did on a keystroke - froze the app
    // long enough under Low Power Mode's CPU throttle for the watchdog to kill it.

    private func rebuildBoundaryModels() {
        let displayQiraah = settings.displayQiraahForArabic
        surahBoundaryModels = buildBoundaryModels(for: quran, displayQiraah: displayQiraah)
        cachedBoundaryQiraah = displayQiraah ?? ""
    }

    private func rebuildFirstAyahLookups() {
        let displayQiraah = settings.displayQiraahForArabic
        let lookups = buildFirstAyahLookups(for: quran, displayQiraah: displayQiraah)
        firstAyahByPage = lookups.page
        firstAyahByJuz = lookups.juz
        cachedFirstAyahLookupQiraah = displayQiraah ?? ""
    }

    private func boundaryText(from oldAyah: Ayah, to newAyah: Ayah, in surah: Surah?) -> String? {
        let pageChanged = oldAyah.page != newAyah.page
        let juzChanged = oldAyah.juz != newAyah.juz
        guard pageChanged || juzChanged else { return nil }

        if let page = newAyah.page, let juz = newAyah.juz {
            return "\(mushafPageLabel(forAbsolutePage: page, in: surah)) • Juzʾ \(juz)"
        }
        if let page = newAyah.page {
            return mushafPageLabel(forAbsolutePage: page, in: surah)
        }
        if let juz = newAyah.juz {
            return "Juzʾ \(juz)"
        }
        return nil
    }

    private func boundaryText(for ayah: Ayah, in surah: Surah?) -> String? {
        if let page = ayah.page, let juz = ayah.juz {
            return "\(mushafPageLabel(forAbsolutePage: page, in: surah)) • Juzʾ \(juz)"
        }
        if let page = ayah.page {
            return mushafPageLabel(forAbsolutePage: page, in: surah)
        }
        if let juz = ayah.juz {
            return "Juzʾ \(juz)"
        }
        return nil
    }

    private func boundaryStyle(pageChanged: Bool, juzChanged: Bool) -> BoundaryDividerStyle {
        if pageChanged {
            return juzChanged ? .allAccent : .pageAccentJuzSecondary
        }
        if juzChanged {
            return .allAccent
        }
        return .allSecondary
    }

    private func dividerModel(from text: String, style: BoundaryDividerStyle) -> BoundaryDividerModel {
        if let juzRange = text.range(of: "Juzʾ ") {
            let prefix = String(text[..<juzRange.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            if prefix.isEmpty {
                return BoundaryDividerModel(
                    text: text,
                    pageSegment: text,
                    juzSegment: nil,
                    style: style
                )
            }
            let pageSegment = prefix.trimmingCharacters(in: CharacterSet(charactersIn: " -•").union(.whitespacesAndNewlines))
            let juzSegment = String(text[juzRange.lowerBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            return BoundaryDividerModel(
                text: text,
                pageSegment: pageSegment,
                juzSegment: juzSegment,
                style: style
            )
        }

        return BoundaryDividerModel(
            text: text,
            pageSegment: text,
            juzSegment: nil,
            style: style
        )
    }

    private func buildBoundaryModels(for surahs: [Surah], displayQiraah: String?) -> [Int: SurahBoundaryModel] {
        var result = [Int: SurahBoundaryModel]()
        result.reserveCapacity(surahs.count)

        for (index, surah) in surahs.enumerated() {
            let ayahsForQiraah = surah.ayahs.filter { $0.existsInQiraah(displayQiraah, surahID: surah.id) }
            guard !ayahsForQiraah.isEmpty else {
                result[surah.id] = SurahBoundaryModel(
                    startDivider: nil,
                    startDividerHighlighted: false,
                    dividerBeforeAyah: [:],
                    endOfSurahDivider: nil,
                    endDivider: nil,
                    endDividerHighlighted: false
                )
                continue
            }

            let startDividerText = ayahsForQiraah.first.flatMap { boundaryText(for: $0, in: surah) }
            let startDividerHighlighted: Bool = {
                guard index > 0,
                      let firstAyah = ayahsForQiraah.first else { return false }
                let previousSurah = surahs[index - 1]
                let previousLastAyah = previousSurah.ayahs.last { $0.existsInQiraah(displayQiraah, surahID: previousSurah.id) }
                guard let previousLastAyah else { return false }
                return previousLastAyah.page != firstAyah.page || previousLastAyah.juz != firstAyah.juz
            }()
            let startDividerStyle: BoundaryDividerStyle = {
                if surah.id == 1 { return .allGreen }
                guard index > 0,
                      let firstAyah = ayahsForQiraah.first else { return .allSecondary }
                let previousSurah = surahs[index - 1]
                let previousLastAyah = previousSurah.ayahs.last { $0.existsInQiraah(displayQiraah, surahID: previousSurah.id) }
                guard let previousLastAyah else { return .allSecondary }
                return boundaryStyle(
                    pageChanged: previousLastAyah.page != firstAyah.page,
                    juzChanged: previousLastAyah.juz != firstAyah.juz
                )
            }()

            var dividerBeforeAyah = [Int: BoundaryDividerModel]()
            if ayahsForQiraah.count > 1 {
                for i in 1..<ayahsForQiraah.count {
                    let prev = ayahsForQiraah[i - 1]
                    let current = ayahsForQiraah[i]
                    if let text = boundaryText(from: prev, to: current, in: surah) {
                        dividerBeforeAyah[current.id] = dividerModel(
                            from: text,
                            style: boundaryStyle(pageChanged: prev.page != current.page, juzChanged: prev.juz != current.juz)
                        )
                    }
                }
            }

            var endDividerText: String? = nil
            var endDividerHighlighted = false
            var endOfSurahDividerText: String? = nil
            var endBoundaryJuzChanged = false
            var endBoundaryPageChanged = false
            var nextFirstAyah: Ayah? = nil
            if index + 1 < surahs.count {
                let nextSurah = surahs[index + 1]
                if let lastAyah = ayahsForQiraah.last,
                   let nextAyah = nextSurah.ayahs.first(where: { $0.existsInQiraah(displayQiraah, surahID: nextSurah.id) }) {
                    nextFirstAyah = nextAyah
                    // Cross-surah boundary: the page belongs to the next surah, so it is shown without a
                    // surah-relative annotation - an "(N)" here would read as the next surah's page count.
                    endDividerText = boundaryText(from: lastAyah, to: nextAyah, in: nil)
                    endBoundaryPageChanged = lastAyah.page != nextAyah.page
                    endBoundaryJuzChanged = lastAyah.juz != nextAyah.juz
                    endDividerHighlighted = lastAyah.page != nextAyah.page || lastAyah.juz != nextAyah.juz
                }
            }

            if let nextFirstAyah {
                endOfSurahDividerText = boundaryText(for: nextFirstAyah, in: nil)
            } else if let lastAyah = ayahsForQiraah.last {
                endOfSurahDividerText = boundaryText(for: lastAyah, in: nil)
            }
            let endDividerStyle = boundaryStyle(pageChanged: endBoundaryPageChanged, juzChanged: endBoundaryJuzChanged)
            let endOfSurahDividerStyle: BoundaryDividerStyle = {
                if surah.id == 114 { return .allGreen }
                return endDividerStyle
            }()

            result[surah.id] = SurahBoundaryModel(
                startDivider: startDividerText.map { dividerModel(from: $0, style: startDividerStyle) },
                startDividerHighlighted: startDividerHighlighted,
                dividerBeforeAyah: dividerBeforeAyah,
                endOfSurahDivider: endOfSurahDividerText.map { dividerModel(from: $0, style: endOfSurahDividerStyle) },
                endDivider: endDividerText.map { dividerModel(from: $0, style: endDividerStyle) },
                endDividerHighlighted: endDividerHighlighted
            )
        }

        return result
    }

    private func buildIndexes(for surahs: [Surah]) -> ([Int:Int], [[Int:Int]]) {
        let sIndex = Dictionary(uniqueKeysWithValues: surahs.enumerated().map { ($1.id, $0) })
        let aIndex = surahs.map { surah in
            Dictionary(uniqueKeysWithValues: surah.ayahs.enumerated().map { ($1.id, $0) })
        }
        return (sIndex, aIndex)
    }

    private func buildSurahSearchIndex(for surahs: [Surah]) -> [SurahSearchIndexEntry] {
        surahs.map { surah in
            // Each name kept SEPARATE here, so the compacted form can be built per name rather than
            // across the whole blob - see `SurahSearchIndexEntry.compactSearchableNames`.
            let names: [String] = [
                settings.cleanSearch(surah.nameArabic),
                settings.cleanSearch(surah.nameTransliteration),
                settings.cleanSearch(surah.nameEnglish),
                settings.cleanSearch(String(surah.id)),
                settings.cleanSearch(surah.idArabic)
            ] + surah.normalizedSearchNames.map { settings.cleanSearch($0) }
                // The meaning the list shows outside English ("Sapi Betina", "İnek", "Корова") finds
                // the surah too. English adds nothing: its meaning is `nameEnglish`, already above.
                + (AppLanguage.isEnglish ? [] : [settings.cleanSearch(surah.localizedMeaning)])

            // The space-joined blob is UNCHANGED: it is what the ordinary substring search reads,
            // and its spaces are exactly what keep one name from running into the next.
            let searchableBlob = names.joined(separator: " ")

            return SurahSearchIndexEntry(
                surahID: surah.id,
                nameEnglishUpper: surah.nameEnglish.uppercased(),
                nameTransliterationUpper: surah.nameTransliteration.foldingLatinDiacritics.uppercased(),
                searchableBlob: searchableBlob,
                compactSearchableNames: names
                    .map { $0.replacingOccurrences(of: " ", with: "") }
                    .filter { !$0.isEmpty }
            )
        }
    }

    private func buildSurahCountIndexes(for surahs: [Surah]) -> (ayah: [Int: [Int]], page: [Int: [Int]]) {
        var ayah = [Int: [Int]]()
        var page = [Int: [Int]]()

        for surah in surahs {
            ayah[surah.numberOfAyahs, default: []].append(surah.id)
            // By the length its row prints, a part of a page as one: "pages = 2" answered with al-A'la,
            // which touches two pages and reads "⅔ Page".
            page[max(1, (surah.pageLengthTwelfths + 11) / 12), default: []].append(surah.id)
        }

        return (ayah: ayah, page: page)
    }

    private func buildJuzSearchIndex() -> [JuzSearchIndexEntry] {
        Self.juzList.map { juz in
            let searchableBlob = [
                settings.cleanSearch(juz.nameArabic),
                settings.transliterationSearchLanes(juz.nameTransliteration),
                settings.cleanSearch("juz \(juz.id)"),
                settings.cleanSearch("juz\(juz.id)"),
                settings.cleanSearch("para \(juz.id)")
            ].joined(separator: " ")

            return JuzSearchIndexEntry(
                juzID: juz.id,
                searchableBlob: searchableBlob,
                compactSearchableBlob: searchableBlob.replacingOccurrences(of: " ", with: "")
            )
        }
    }

    private func buildFirstAyahLookups(
        for surahs: [Surah],
        displayQiraah: String?
    ) -> (
        page: [Int: (surah: Int, ayah: Int)],
        juz: [Int: (surah: Int, ayah: Int)]
    ) {
        var pageLookup = [Int: (surah: Int, ayah: Int)]()
        var juzLookup = [Int: (surah: Int, ayah: Int)]()

        for surah in surahs {
            for ayah in surah.ayahs where ayah.existsInQiraah(displayQiraah, surahID: surah.id) {
                if let page = ayah.page, pageLookup[page] == nil {
                    pageLookup[page] = (surah: surah.id, ayah: ayah.id)
                }
                if let juz = ayah.juz, juzLookup[juz] == nil {
                    juzLookup[juz] = (surah: surah.id, ayah: ayah.id)
                }
            }
        }

        #if DEBUG
        // Data-regression tripwire. Everything downstream trusts `ayah.page`/`ayah.juz` from the JSON,
        // and a gap fails SILENTLY at runtime (a page query just returns nothing, the Pages list skips
        // the page with no indication). Only meaningful for the full corpus - a partial build or an
        // in-flight qiraah merge legitimately has holes.
        if !surahs.isEmpty, surahs.count == 114 {
            let expectedLastPage = surahs.last?.pageEnd ?? 604
            let missingPages = (1...expectedLastPage).filter { pageLookup[$0] == nil }
            let missingJuz = (1...30).filter { juzLookup[$0] == nil }
            if !missingPages.isEmpty { logger.debug("Mushaf page map has gaps: \(missingPages)") }
            if !missingJuz.isEmpty { logger.debug("Juz map has gaps: \(missingJuz)") }
        }
        #endif

        return (page: pageLookup, juz: juzLookup)
    }

    private func buildPreprocessedSections(for surahs: [Surah]) -> (
        pageSections: [PageSectionData],
        juzSections: [JuzSectionData],
        revelationOrderSurahIDs: [Int]
    ) {
        let pageSections: [PageSectionData] = {
            let pairs = surahs.compactMap { surah -> (Int, Int)? in
                guard let page = surah.pageStart ?? surah.ayahs.compactMap(\.page).min() else { return nil }
                return (page, surah.id)
            }
            let grouped = Dictionary(grouping: pairs, by: { $0.0 })
            return grouped.keys.sorted().map { page in
                let surahIDs = (grouped[page] ?? []).map(\.1).sorted()
                return PageSectionData(page: page, surahIDs: surahIDs)
            }
        }()

        let juzSections: [JuzSectionData] = Self.juzList.sorted(by: { $0.id < $1.id }).map { juz in
            let surahIDs = surahs
                .filter { $0.id >= juz.startSurah && $0.id <= juz.endSurah }
                .map(\.id)
            let rows = buildPreprocessedJuzRows(juz: juz, surahs: surahs)
            return JuzSectionData(juz: juz, surahIDs: surahIDs, rows: rows)
        }

        let revelationOrderSurahIDs = surahs
            .sorted {
                let left = $0.revelationOrder ?? Int.max
                let right = $1.revelationOrder ?? Int.max
                if left == right {
                    return $0.id < $1.id
                }
                return left < right
            }
            .map(\.id)

        return (pageSections, juzSections, revelationOrderSurahIDs)
    }

    private func buildPreprocessedJuzRows(juz: Juz, surahs: [Surah]) -> [JuzSectionData.Row] {
        let surahByID = Dictionary(uniqueKeysWithValues: surahs.map { ($0.id, $0) })
        var rows: [JuzSectionData.Row] = []

        guard juz.startSurah <= juz.endSurah else { return rows }
        for surahID in juz.startSurah...juz.endSurah {
            guard let surah = surahByID[surahID] else { continue }
            let totalAyahs = surah.numberOfAyahs

            if surahID == juz.startSurah && surahID == juz.endSurah {
                rows.append(.init(surahID: surahID, kind: .start(ayah: juz.startAyah)))
                if juz.endAyah < totalAyahs {
                    rows.append(.init(surahID: surahID, kind: .end(ayah: juz.endAyah)))
                }
                continue
            }

            if surahID == juz.startSurah {
                rows.append(.init(surahID: surahID, kind: .start(ayah: juz.startAyah)))
                continue
            }

            if surahID == juz.endSurah {
                // Keep one plain surah entry first so this surah is not shown only as an "end" row.
                rows.append(.init(surahID: surahID, kind: .plain))
                if juz.endAyah < totalAyahs {
                    rows.append(.init(surahID: surahID, kind: .end(ayah: juz.endAyah)))
                }
                continue
            }

            rows.append(.init(surahID: surahID, kind: .plain))
        }

        return rows
    }
    
    func surah(_ number: Int) -> Surah? {
        let lookup = self.lookup
        return lookup.surahIndex[number].map { lookup.quran[$0] }
    }

    // MARK: - Surah Info (bundled, lazily loaded)

    private var surahInfosCache: [Int: [SurahInfoSource]] = [:]

    /// The available info sources (e.g. Maududi, Ibn Ashur) for a surah, loaded once from surahinfos.qpk
    /// and cached. Returns an empty array when no info is bundled for that surah.
    func surahInfoSources(for surahNumber: Int) -> [SurahInfoSource] {
        if let cached = surahInfosCache[surahNumber] { return cached }
        // One block per surah in the pack, decompressed on first request for exactly that surah -
        // opening "About this surah" no longer decompresses the other 113.
        let sources = QuranPackLoader.surahInfo(surah: surahNumber)
        surahInfosCache[surahNumber] = sources
        return sources
    }

    /// Safe from any thread (it reads `lookup`, one value published under a lock).
    func ayah(surah: Int, ayah: Int) -> Ayah? {
        let lookup = self.lookup
        guard let sIdx = lookup.surahIndex[surah], lookup.ayahIndex.indices.contains(sIdx),
              let aIdx = lookup.ayahIndex[sIdx][ayah] else { return nil }
        return lookup.quran[sIdx].ayahs[aIdx]
    }

    /// How much of a whole is done, in whole percent: "100%" only when all of it is. Rounded to the nearest,
    /// 6,210 of the 6,236 ayahs already read as a finished khatm.
    static func wholePercent(_ done: Int, of total: Int) -> Int {
        guard total > 0, done > 0 else { return 0 }
        guard done < total else { return 100 }
        return min(99, Int((Double(done) / Double(total) * 100).rounded()))
    }

    private static let writtenReference = try? NSRegularExpression(
        pattern: #"^(?:(?:surah|surat|sura|sūrah|سورة|سوره)\s+)?(\S.*?)\s*[,،]?\s+(?:ayah|ayat|aayah|āyah|aya|verse|v|آية|اية|ايه|الآية|الاية)\s*\.?\s*([0-9٠-٩۰-۹]+)$"#,
        options: [.caseInsensitive])
    private static let surahWordReference = try? NSRegularExpression(
        pattern: #"^(?:surah|surat|sura|sūrah|سورة|سوره)\s+(\S.*?)(\s*:\s*|\s+)([0-9٠-٩۰-۹]+)$"#, options: [.caseInsensitive])

    /// A reference written out in words in the short form every reference parser reads: "surah 2 ayah 255",
    /// "al-Baqarah, verse 255" and "surah 2:255" all come back as "2:255" or "al-Baqarah:255". Any other
    /// text comes back trimmed and otherwise as typed.
    static func referenceText(_ raw: String) -> String {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.last?.isNumber == true, text.count <= 60 else { return text }
        let whole = NSRange(text.startIndex..., in: text)
        for (regex, numberGroup) in [(writtenReference, 2), (surahWordReference, 3)] {
            guard let match = regex?.firstMatch(in: text, range: whole),
                  let place = Range(match.range(at: 1), in: text), let number = Range(match.range(at: numberGroup), in: text) else { continue }
            return "\(text[place].trimmingCharacters(in: .whitespaces)):\(text[number])"
        }
        return text
    }

    func resolveSurahIdentifier(_ raw: String) -> Surah? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // A number names the surah of that number or none: the looser lanes below found the "0" of "0:1" inside
        // "10" and opened Yunus.
        if let number = Int(trimmed) ?? arabicToEnglishNumber(trimmed) {
            return (1...114).contains(number) ? surah(number) : nil
        }

        let cleaned = settings.cleanSearch(trimmed)
        let compactCleaned = cleaned.replacingOccurrences(of: " ", with: "")
        guard !cleaned.isEmpty else { return nil }

        if let exact = quran.first(where: { surah in
            let exactNames = [
                settings.cleanSearch(surah.nameArabic),
                settings.cleanSearch(surah.nameTransliteration),
                settings.cleanSearch(surah.nameEnglish)
            ] + surah.normalizedSearchNames.map { settings.cleanSearch($0) }
            let compactExactNames = exactNames.map { $0.replacingOccurrences(of: " ", with: "") }
            return exactNames.contains(cleaned) || compactExactNames.contains(compactCleaned)
        }) {
            return exact
        }

        if let loose = surahSearchIndex.first(where: {
            $0.searchableBlob.contains(cleaned) || $0.matchesCompact(compactCleaned)
        }).flatMap({ surah($0.surahID) }) {
            return loose
        }
        // A spelling nothing above carries ("yaseen"): only a folded name that IS the query, and only
        // when it names one surah; this picks a surah to act on, so a near miss must stay a miss.
        let folded = SurahSpelling.matches(trimmed, in: quran, exactOnly: true)
        return folded.count == 1 ? folded.first : nil
    }

    /// True when `raw` plainly names `surah`: one of its names or known spellings in full, or the
    /// start of a word in one of its three OWN names ("baq", "بقر"). `resolveSurahIdentifier` is far
    /// looser (any run of letters inside any alias), which suits "baq:255" but not a caller that
    /// turns a bare word into an offer: "رب" sits inside ربما, another name of al-Hijr, and the page
    /// find bar offered "Go to 15. Al-Hijr" to someone searching for a word.
    func plainlyNames(_ raw: String, surah: Surah) -> Bool {
        let cleaned = settings.cleanSearch(raw, whitespace: true)
        guard !cleaned.isEmpty else { return false }
        if Int(cleaned) != nil || arabicToEnglishNumber(cleaned) != nil { return true }
        let compact = cleaned.replacingOccurrences(of: " ", with: "")

        let ownNames = [surah.nameArabic, surah.nameTransliteration, surah.nameEnglish]
            .map { settings.cleanSearch($0, whitespace: true) }
        let allNames = ownNames + surah.normalizedSearchNames.map { settings.cleanSearch($0, whitespace: true) }
        if allNames.contains(where: { $0 == cleaned || $0.replacingOccurrences(of: " ", with: "") == compact }) {
            return true
        }
        guard compact.count >= 3 else { return false }
        return ownNames.contains { name in
            var starts = name.split(whereSeparator: { $0 == " " || $0 == "-" }).map(String.init)
            starts.append(name.replacingOccurrences(of: " ", with: ""))
            // The Arabic article is written onto its word: البقرة also starts at بقرة.
            starts += starts.filter { $0.hasPrefix("ال") && $0.count > 3 }.map { String($0.dropFirst(2)) }
            return starts.contains { $0.hasPrefix(compact) }
        }
    }

    /// The surah list under the search's Match button. The list's own matching is "anywhere", down to
    /// a run of letters inside an alternate name, so Whole Word for رب still listed al-Hijr (ربما),
    /// al-Anbya (اقترب) and al-Falaq (برب). Under a rule a surah stays only when one of its names
    /// holds the query the way the rule asks. Numbers, references and makki / madani are not name
    /// searches and pass through untouched.
    func surahs(_ surahs: [Surah], namedBy query: String, rule: SearchWordRule) -> [Surah] {
        guard rule != .anywhere else { return surahs }
        var text = query.trimmingCharacters(in: .whitespacesAndNewlines).foldingLatinDiacritics
        if text.lowercased().hasPrefix("surah ") { text = String(text.dropFirst(6)) }
        let cleaned = settings.cleanSearch(text, whitespace: true)
        guard !cleaned.isEmpty, !cleaned.contains(where: { $0.isNumber }) else { return surahs }
        let compact = cleaned.replacingOccurrences(of: " ", with: "")
        let revelationWords = Self.makkanAliases.union(Self.madinanAliases)
        if revelationWords.contains(where: { compact.hasPrefix($0) || (compact.count >= 4 && $0.hasPrefix(compact)) }) {
            return surahs
        }

        return surahs.filter { surah in
            // Exact Letters: a name as it is written, with and without the article on its word.
            if let letters = rule.letters {
                let written = [surah.nameArabic, surah.nameTransliteration, surah.nameEnglish]
                let bare = surah.nameArabic.split(separator: " ").map { word in
                    word.hasPrefix("ال") || word.hasPrefix("ٱل") ? String(word.dropFirst(2)) : String(word)
                }
                return (written + [bare.joined(separator: " ")]).contains { letters.hold(in: $0) }
            }
            var names = ([surah.nameArabic, surah.nameTransliteration, surah.nameEnglish] + surah.normalizedSearchNames)
                .map { settings.cleanSearch($0, whitespace: true) }
            // The article is written onto its word, and نور is rightly a whole-word hit on النور.
            names += names.filter { $0.contains("ال") }.map { name in
                name.split(separator: " ")
                    .map { $0.hasPrefix("ال") && $0.count > 3 ? String($0.dropFirst(2)) : String($0) }
                    .joined(separator: " ")
            }
            return names.contains { name in
                var from = name.startIndex
                while from < name.endIndex, let found = name.range(of: cleaned, range: from..<name.endIndex) {
                    if rule.accepts(found, in: name) { return true }
                    from = name.index(after: found.lowerBound)
                }
                return false
            }
        }
    }

    func resolveJuzIdentifier(_ raw: String) -> Int? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let number = Int(trimmed) ?? arabicToEnglishNumber(trimmed), (1...30).contains(number) {
            return number
        }

        let cleaned = settings.cleanSearch(trimmed)
        let compactCleaned = cleaned.replacingOccurrences(of: " ", with: "")
        guard !cleaned.isEmpty else { return nil }

        if let exact = juzSearchIndex.first(where: {
            $0.searchableBlob.split(separator: " ").map(String.init).contains(cleaned)
                || $0.compactSearchableBlob.split(separator: " ").map(String.init).contains(compactCleaned)
        }) {
            return exact.juzID
        }

        return juzSearchIndex.first(where: {
            $0.searchableBlob.contains(cleaned) || $0.compactSearchableBlob.contains(compactCleaned)
        })?.juzID
    }

    func surahs(inJuz juzID: Int?) -> [Surah] {
        guard let juzID else { return [] }
        return (surahIDsByJuz[juzID] ?? []).compactMap { surah($0) }
    }

    struct JuzStats: Equatable {
        let surahCount: Int
        let ayahCount: Int
        let wordCount: Int
        let letterCount: Int
        let pageCount: Int
    }

    /// Aggregate counts for a single juz, computed from the ayahs actually assigned to it
    /// (`ayah.juz == juz.id`) so surahs that straddle a juz boundary are split correctly. A page two juz
    /// share is counted in the juz of its first ayah, as Quran Stats draws it, so the thirty add up to 604
    /// (they came to 608 while each juz counted every page it touched).
    func juzStats(for juz: Juz) -> JuzStats {
        var surahIDs = Set<Int>()
        var ayahCount = 0
        var wordCount = 0
        var letterCount = 0
        var pages = Set<Int>()
        // The page the juz before it ends on is that juz's.
        let before = juz.startAyah > 1
            ? surah(juz.startSurah)?.ayahs.last { $0.id < juz.startAyah }?.page
            : surah(juz.startSurah - 1)?.ayahs.last?.page

        for surahID in juz.startSurah...juz.endSurah {
            guard let surah = surah(surahID) else { continue }
            for ayah in surah.ayahs where ayah.juz == juz.id {
                surahIDs.insert(surahID)
                ayahCount += 1
                wordCount += ayah.wordCount
                letterCount += ayah.letterCount
                if let page = ayah.page, page != before { pages.insert(page) }
            }
        }

        return JuzStats(
            surahCount: surahIDs.count,
            ayahCount: ayahCount,
            wordCount: wordCount,
            letterCount: letterCount,
            pageCount: pages.count
        )
    }

    func surahsMatchingCount(ayahFilter: CountFilter?, pageFilter: CountFilter?) -> [Surah] {
        func matchingIDs(from index: [Int: [Int]], filter: CountFilter?) -> Set<Int>? {
            guard let filter else { return nil }

            if filter.value < 1 { return [] }
            switch filter.op {
            case .equal:
                return Set(index[filter.value] ?? [])
            case .lessThan:
                return Set(index.filter { $0.key < filter.value }.flatMap { $0.value })
            case .lessThanOrEqual:
                return Set(index.filter { $0.key <= filter.value }.flatMap { $0.value })
            case .greaterThan:
                return Set(index.filter { $0.key > filter.value }.flatMap { $0.value })
            case .greaterThanOrEqual:
                return Set(index.filter { $0.key >= filter.value }.flatMap { $0.value })
            }
        }

        let ayahIDs = matchingIDs(from: surahIDsByAyahCount, filter: ayahFilter)
        let pageIDs = matchingIDs(from: surahIDsByPageCount, filter: pageFilter)

        let selectedIDs: Set<Int>
        switch (ayahIDs, pageIDs) {
        case let (a?, p?): selectedIDs = a.intersection(p)
        case let (a?, nil): selectedIDs = a
        case let (nil, p?): selectedIDs = p
        case (nil, nil):
            return quran
        }

        return quran.filter { selectedIDs.contains($0.id) }
    }

    /// The riwayah the two lists below were numbered for.
    private var markedAyahsQiraah: String?

    /// The lists are found in the Hafs text and drawn by the reader's rows, which take an ayah by the
    /// displayed riwayah's number: each is handed over as that riwayah's own ayah, once.
    private func readerNumbered(_ found: [(surah: Surah, ayah: Ayah)]) -> [(surah: Surah, ayah: Ayah)] {
        guard settings.displayQiraahForArabic != nil else { return found }
        var seen: Set<Int> = []
        return found.compactMap { item in
            let number = QiraahComparison.readerNumber(forHafs: item.ayah.id, surahID: item.surah.id)
            guard seen.insert(item.surah.id * 1000 + number).inserted else { return nil }
            return (surah: item.surah, ayah: ayah(surah: item.surah.id, ayah: number) ?? item.ayah)
        }
    }

    private func dropMarkedAyahsOfAnotherQiraah() {
        let shown = settings.displayQiraahForArabic
        guard markedAyahsQiraah != shown else { return }
        markedAyahsQiraah = shown
        cachedSajdahAyahResults = nil
        cachedMuqattaatAyahResults = nil
    }

    func sajdahAyahResults() -> [(surah: Surah, ayah: Ayah)] {
        dropMarkedAyahsOfAnotherQiraah()
        if let cachedSajdahAyahResults {
            return cachedSajdahAyahResults
        }

        let results = readerNumbered(quran.flatMap { surah in
            surah.ayahs.compactMap { ayah in
                ayah.textHafs.contains("۩") ? (surah: surah, ayah: ayah) : nil
            }
        })
        cachedSajdahAyahResults = results
        return results
    }

    func muqattaatAyahResults() -> [(surah: Surah, ayah: Ayah)] {
        dropMarkedAyahsOfAnotherQiraah()
        if let cachedMuqattaatAyahResults {
            return cachedMuqattaatAyahResults
        }

        let openingSurahs = TajweedRules.surahsOpeningMuqattaat
        let found = quran
            .filter { openingSurahs.contains($0.id) }
            .flatMap { surah -> [(surah: Surah, ayah: Ayah)] in
                if surah.id == 42 {
                    return surah.ayahs
                        .filter { (1...2).contains($0.id) }
                        .map { (surah: surah, ayah: $0) }
                }

                guard let firstAyah = surah.ayahs.first(where: { $0.id == 1 }) else { return [] }
                return [(surah: surah, ayah: firstAyah)]
            }
        let results = readerNumbered(found)
        cachedMuqattaatAyahResults = results
        return results
    }

    /// First ayah of every mushaf page, in page order - used by the "Pages" browse mode (Sajdah-style).
    func pageAyahResults() -> [(page: Int, surah: Surah, ayah: Ayah)] {
        if let cachedPageAyahResults {
            return cachedPageAyahResults
        }

        var seenPages = Set<Int>()
        var results: [(page: Int, surah: Surah, ayah: Ayah)] = []
        for surah in quran {
            for ayah in surah.ayahs {
                guard let page = ayah.page, !seenPages.contains(page) else { continue }
                seenPages.insert(page)
                results.append((page: page, surah: surah, ayah: ayah))
            }
        }
        results.sort { $0.page < $1.page }
        cachedPageAyahResults = results
        return results
    }

    /// One-entry memos for the page/juz search results: the search sections re-evaluate these on every
    /// body pass while a "page N" / "juz N" query is active, and the unmemoized version flatMapped all
    /// 6,236 ayahs per render. Invalidated alongside the other derived caches when `quran` reloads.
    private var cachedAyahsOnPage: (page: Int, results: [(surah: Surah, ayah: Ayah)])?
    private var cachedAyahsInJuz: (juz: Int, results: [(surah: Surah, ayah: Ayah)])?

    func invalidatePageJuzResultMemos() {
        cachedAyahsOnPage = nil
        cachedAyahsInJuz = nil
    }

    /// Every ayah on a given mushaf page, in order - used by page search results. Page numbers ascend
    /// monotonically through the mushaf, so the scan skips whole surahs before the page and stops at
    /// the first ayah past it.
    func ayahs(onPage page: Int) -> [(surah: Surah, ayah: Ayah)] {
        if let cached = cachedAyahsOnPage, cached.page == page { return cached.results }
        var results: [(surah: Surah, ayah: Ayah)] = []
        outer: for surah in quran {
            if let end = surah.pageEnd, end < page { continue }
            for ayah in surah.ayahs {
                guard let p = ayah.page else { continue }
                if p == page {
                    results.append((surah: surah, ayah: ayah))
                } else if p > page {
                    break outer
                }
            }
        }
        cachedAyahsOnPage = (page, results)
        return results
    }

    /// Every ayah in a given juz, in order - used by juz search results. Juz numbers ascend through the
    /// corpus the same way pages do.
    func ayahs(inJuz juz: Int) -> [(surah: Surah, ayah: Ayah)] {
        if let cached = cachedAyahsInJuz, cached.juz == juz { return cached.results }
        var results: [(surah: Surah, ayah: Ayah)] = []
        outer: for surah in quran {
            for ayah in surah.ayahs {
                guard let j = ayah.juz else { continue }
                if j == juz {
                    results.append((surah: surah, ayah: ayah))
                } else if j > juz {
                    break outer
                }
            }
        }
        cachedAyahsInJuz = (juz, results)
        return results
    }

    private static let translationVocabularyLock = NSLock()
    private static var translationVocabulary: Set<String> = []

    /// The ranked search hands its translation vocabulary over when it builds it (that file is not in
    /// every target this one is, so the words travel this way). Empty until the lanes are built (the
    /// post-reveal slot or the search field's focus), and always empty on the Watch, which has no ayah
    /// search: there a surah name is the only answer on offer, so its fallback stays forgiving.
    static func adoptTranslationVocabulary(_ words: Set<String>) {
        translationVocabularyLock.lock()
        translationVocabulary = words
        translationVocabularyLock.unlock()
    }

    /// True for one plain Latin word that the shown translation uses.
    static func isTranslationWord(_ text: String) -> Bool {
        let word = text.lowercased()
        guard !word.isEmpty, word.unicodeScalars.allSatisfy({ (97...122).contains($0.value) }) else { return false }
        translationVocabularyLock.lock()
        defer { translationVocabularyLock.unlock() }
        return translationVocabulary.contains(word)
    }

    func filteredSurahs(query rawQuery: String) -> [Surah] {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return quran }

        let cleanedQuery = settings.cleanSearch(trimmed.replacingOccurrences(of: ":", with: ""))
        let upperQuery = trimmed.foldingLatinDiacritics.uppercased()
        let normalizedQuery = cleanedQuery.replacingOccurrences(of: " ", with: "")
        let surahAyahPair = trimmed.split(separator: ":").map(String.init)
        let numericQuery: Int? = {
            if surahAyahPair.count == 2 {
                if let resolved = resolveSurahIdentifier(surahAyahPair[0]) {
                    return resolved.id
                }
                return Int(surahAyahPair[0]) ?? arabicToEnglishNumber(surahAyahPair[0])
            }
            return Int(cleanedQuery) ?? arabicToEnglishNumber(cleanedQuery)
        }()

        let revelationSearchMode: RevelationSearchMode? = {
            guard !normalizedQuery.isEmpty else { return nil }

            // Treat the query as a revelation-place filter only when it's a deliberate word, not an incidental
            // prefix. Typing a single letter like "m" used to prefix-match "makkah" and silently swap the whole
            // list for all 86 Meccan surahs (and "d" → every Madinan one). Require at least 4 characters before
            // a *partial* alias counts; a fully-typed alias ("makki", "madina", …) still matches at any point.
            let minRevelationPrefix = 4
            func hits(_ aliases: Set<String>) -> Bool {
                aliases.contains { alias in
                    normalizedQuery.hasPrefix(alias)
                        || (normalizedQuery.count >= minRevelationPrefix && alias.hasPrefix(normalizedQuery))
                }
            }

            if hits(Self.makkanAliases) { return .makkan }
            if hits(Self.madinanAliases) { return .madinan }

            return nil
        }()

        let direct: [Surah] = surahSearchIndex.compactMap { entry -> Surah? in
            if let revelationSearchMode {
                guard let s = surah(entry.surahID) else { return nil }
                switch revelationSearchMode {
                case .makkan:
                    return s.type == "makkan" ? s : nil
                case .madinan:
                    return s.type == "madinan" ? s : nil
                }
            }

            if let numericQuery, entry.surahID == numericQuery {
                return surah(entry.surahID)
            }
            if upperQuery.contains(entry.nameEnglishUpper)
                || upperQuery.contains(entry.nameTransliterationUpper)
                || entry.searchableBlob.contains(cleanedQuery)
                || entry.matchesCompact(normalizedQuery) {
                return surah(entry.surahID)
            }
            return nil
        }

        // Nothing spelled that way: fold the spelling and ask again ("yaseen", "bakara", "rehman").
        // A fallback only, so a query that already finds a surah returns exactly what it did, and
        // never for a number or a Makkan/Madinan filter, which are not names at all.
        // A word the translation itself uses ("mercy") is a search for ayahs, not a misspelt name: its
        // fold merely STARTS like Marjam and Mursalat, and those two led the page over 300 ayahs of
        // mercy. Such a word must BE a name once folded ("yaseen" still is) to bring a surah back.
        let matches = (direct.isEmpty && numericQuery == nil && revelationSearchMode == nil)
            ? SurahSpelling.matches(trimmed, in: quran, wholeKeyOnly: Self.isTranslationWord(trimmed))
            : direct

        guard settings.quranSortMode == .revelation else {
            return matches
        }

        return matches.sorted {
            let left = $0.revelationOrder ?? Int.max
            let right = $1.revelationOrder ?? Int.max
            if left == right {
                return $0.id < $1.id
            }
            return left < right
        }
    }

    func firstAyahResult(page: Int? = nil, juz: Int? = nil) -> (surah: Surah, ayah: Ayah)? {
        guard page != nil || juz != nil else { return nil }

        let currentKey = settings.displayQiraahForArabic ?? ""
        if cachedFirstAyahLookupQiraah != currentKey {
            rebuildFirstAyahLookups()
        }

        if let page, let hit = firstAyahByPage[page], let s = surah(hit.surah), let a = ayah(surah: hit.surah, ayah: hit.ayah) {
            return (surah: s, ayah: a)
        }

        if let juz, let hit = firstAyahByJuz[juz], let s = surah(hit.surah), let a = ayah(surah: hit.surah, ayah: hit.ayah) {
            return (surah: s, ayah: a)
        }

        return nil
    }

    @MainActor
    func verseSearchSnapshot() -> VerseSearchSnapshot? {
        #if os(watchOS)
        return nil
        #else
        guard isVerseSearchReady else { return nil }
        let currentKey = settings.displayQiraahForArabic ?? ""
        if cachedVerseIndexQiraah != currentKey {
            // A missed invalidation (index built for another qiraah). This used to run the FULL 6,236-entry
            // rebuild synchronously right here, on the main thread, on a search KEYSTROKE - under Low Power
            // Mode's CPU throttle that is long enough for the watchdog to kill the app, which presents as
            // "search crashed when I retyped." Rebuild off-main instead: flip to not-ready (the search UI
            // shows its preparing state and re-runs automatically when this lands) and hand the build to the
            // same background pipeline every other rebuild uses.
            isVerseSearchReady = false
            cachedVerseSearchSnapshot = nil
            scheduleFallbackVerseIndexRebuild(qiraahKey: currentKey)
            return nil
        }
        guard !verseIndex.isEmpty else { return nil }

        // Reuse the immutable snapshot across keystrokes; it's nil'd whenever the index is (re)built, so a
        // stale one can't be returned. The qiraah guard is belt-and-suspenders against any missed invalidation.
        let translation = settings.isHafsDisplay ? settings.otherTranslation?.text : nil
        if let cached = cachedVerseSearchSnapshot, cached.qiraahKey == currentKey, cached.translation === translation {
            return cached
        }

        let snapshot = VerseSearchSnapshot(
            qiraahKey: currentKey,
            verseIndex: verseIndex,
            allVerseIndices: allVerseIndices,
            surahs: quran,
            displayQiraah: settings.displayQiraahForArabic,
            translation: translation
        )
        cachedVerseSearchSnapshot = snapshot
        return snapshot
        #endif
    }

    func boundaryModel(forSurah surahID: Int) -> SurahBoundaryModel? {
        let currentKey = settings.displayQiraahForArabic ?? ""
        if cachedBoundaryQiraah != currentKey {
            rebuildBoundaryModels()
        }
        return surahBoundaryModels[surahID]
    }

    #if DEBUG
    /// "-auditJuzTables": every `juzList` start and end against the pack's per-ayah juz, one NSLog
    /// line per disagreement and a summary ("JUZ AUDIT ..."). The two tables disagreed about 3:92
    /// and 9:93 until 2026-09-28 (Quality Guide A4).
    @MainActor
    static func auditJuzTables() {
        let data = QuranData.shared
        var packStart: [Int: (Int, Int)] = [:]
        var packEnd: [Int: (Int, Int)] = [:]
        for surah in data.quran {
            for ayah in surah.ayahs {
                guard let juz = ayah.juz else { continue }
                if packStart[juz] == nil { packStart[juz] = (surah.id, ayah.id) }
                packEnd[juz] = (surah.id, ayah.id)
            }
        }
        var problems = 0
        for juz in juzList {
            let start = packStart[juz.id], end = packEnd[juz.id]
            if start.map({ $0 != (juz.startSurah, juz.startAyah) }) ?? true
                || end.map({ $0 != (juz.endSurah, juz.endAyah) }) ?? true {
                problems += 1
                NSLog("JUZ AUDIT juz %d: table %d:%d-%d:%d, pack %@", juz.id, juz.startSurah, juz.startAyah,
                      juz.endSurah, juz.endAyah, start.map { "\($0.0):\($0.1)-\(end?.0 ?? 0):\(end?.1 ?? 0)" } ?? "none")
            }
        }
        NSLog("JUZ AUDIT DONE: %d of %d juz disagree", problems, juzList.count)
    }
    #endif

    /// Each juz by the words it opens with, written as the surah names are: every vowel, no sukoon, no madd sign.
    static let juzList: [Juz] = [
        Juz(id: 1,
            nameArabic: "الم",
            nameTransliteration: "Alif Lām Mīm",
            startSurah: 1, startAyah: 1,
            endSurah: 2, endAyah: 141
        ),

        Juz(id: 2,
            nameArabic: "سَيَقُول",
            nameTransliteration: "Sayaqūlu",
            startSurah: 2, startAyah: 142,
            endSurah: 2, endAyah: 252
        ),

        Juz(id: 3,
            nameArabic: "تِلكَ ٱلرُّسُل",
            nameTransliteration: "Tilka r-Rusul",
            startSurah: 2, startAyah: 253,
            endSurah: 3, endAyah: 92
        ),

        // Juz 4 and juz 11 open at the printed Madani mushaf's ۞ mark: 3:93 (second line of page 62)
        // and 9:93 (page 201), as Tanzil and Quran.com have them. The ayah at the top of the page
        // (3:92, 9:94) is NOT the start, and the popular names Lan Tanaloo and Ya'tadhiroon belong
        // to the Indo-Pak split. quran.qpk carried that page-top split for 3:92 and 9:93 until
        // 2026-09-29 (Quality Guide A4, D3). The names follow the opening words.
        // `-auditJuzTables` checks all thirty against the pack.
        Juz(id: 4,
            nameArabic: "كُلُّ ٱلطَّعَامِ",
            nameTransliteration: "Kullu ṭ-Ṭaʿām",
            startSurah: 3, startAyah: 93,
            endSurah: 4, endAyah: 23
        ),

        Juz(id: 5,
            nameArabic: "وَٱلمُحصَنَات",
            nameTransliteration: "Wa-l-Muḥṣanāt",
            startSurah: 4, startAyah: 24,
            endSurah: 4, endAyah: 147
        ),

        Juz(id: 6,
            nameArabic: "لَا يُحِبُّ ٱللَّهُ",
            nameTransliteration: "Lā Yuḥibbu llāh",
            startSurah: 4, startAyah: 148,
            endSurah: 5, endAyah: 81
        ),

        Juz(id: 7,
            nameArabic: "لَتَجِدَنَّ أَشَدّ",
            nameTransliteration: "La-Tajidanna Ashadd",
            startSurah: 5, startAyah: 82,
            endSurah: 6, endAyah: 110
        ),

        Juz(id: 8,
            nameArabic: "وَلَو أَنَّنَا",
            nameTransliteration: "Wa-Law Annanā",
            startSurah: 6, startAyah: 111,
            endSurah: 7, endAyah: 87
        ),

        Juz(id: 9,
            nameArabic: "قَالَ ٱلمَلَأُ",
            nameTransliteration: "Qāla l-Malaʾ",
            startSurah: 7, startAyah: 88,
            endSurah: 8, endAyah: 40
        ),

        Juz(id: 10,
            nameArabic: "وَٱعلَمُوا",
            nameTransliteration: "Wa-ʿlamū",
            startSurah: 8, startAyah: 41,
            endSurah: 9, endAyah: 92
        ),

        Juz(id: 11,
            nameArabic: "إِنَّمَا ٱلسَّبِيلُ",
            nameTransliteration: "Innamā s-Sabīl",
            startSurah: 9, startAyah: 93,
            endSurah: 11, endAyah: 5
        ),

        Juz(id: 12,
            nameArabic: "وَمَا مِن دَابَّة",
            nameTransliteration: "Wa-Mā Min Dābbah",
            startSurah: 11, startAyah: 6,
            endSurah: 12, endAyah: 52
        ),

        Juz(id: 13,
            nameArabic: "وَمَا أُبَرِّئُ",
            nameTransliteration: "Wa-Mā Ubarriʾu",
            startSurah: 12, startAyah: 53,
            endSurah: 14, endAyah: 52
        ),

        Juz(id: 14,
            nameArabic: "رُبَمَا",
            nameTransliteration: "Rubamā",
            startSurah: 15, startAyah: 1,
            endSurah: 16, endAyah: 128
        ),

        Juz(id: 15,
            nameArabic: "سُبحَانَ ٱلَّذِي",
            nameTransliteration: "Subḥāna lladhī",
            startSurah: 17, startAyah: 1,
            endSurah: 18, endAyah: 74
        ),

        Juz(id: 16,
            nameArabic: "قَالَ أَلَم",
            nameTransliteration: "Qāla Alam",
            startSurah: 18, startAyah: 75,
            endSurah: 20, endAyah: 135
        ),

        Juz(id: 17,
            nameArabic: "ٱقتَرَبَ لِلنَّاسِ",
            nameTransliteration: "Iqtaraba li-n-Nās",
            startSurah: 21, startAyah: 1,
            endSurah: 22, endAyah: 78
        ),

        Juz(id: 18,
            nameArabic: "قَد أَفلَحَ",
            nameTransliteration: "Qad Aflaḥa",
            startSurah: 23, startAyah: 1,
            endSurah: 25, endAyah: 20
        ),

        Juz(id: 19,
            nameArabic: "وَقَالَ ٱلَّذِينَ",
            nameTransliteration: "Wa-Qāla lladhīna",
            startSurah: 25, startAyah: 21,
            endSurah: 27, endAyah: 55
        ),

        Juz(id: 20,
            nameArabic: "فَمَا كَانَ جَوَاب",
            nameTransliteration: "Fa-Mā Kāna Jawāb",
            startSurah: 27, startAyah: 56,
            endSurah: 29, endAyah: 45
        ),

        Juz(id: 21,
            nameArabic: "وَلَا تُجَادِلُوا",
            nameTransliteration: "Wa-Lā Tujādilū",
            startSurah: 29, startAyah: 46,
            endSurah: 33, endAyah: 30
        ),

        Juz(id: 22,
            nameArabic: "وَمَن يَقنُت",
            nameTransliteration: "Wa-Man Yaqnut",
            startSurah: 33, startAyah: 31,
            endSurah: 36, endAyah: 27
        ),

        Juz(id: 23,
            nameArabic: "وَمَا أَنزَلنَا",
            nameTransliteration: "Wa-Mā Anzalnā",
            startSurah: 36, startAyah: 28,
            endSurah: 39, endAyah: 31
        ),

        Juz(id: 24,
            nameArabic: "فَمَن أَظلَم",
            nameTransliteration: "Fa-Man Aẓlam",
            startSurah: 39, startAyah: 32,
            endSurah: 41, endAyah: 46
        ),

        Juz(id: 25,
            nameArabic: "إِلَيهِ يُرَدّ",
            nameTransliteration: "Ilayhi Yuradd",
            startSurah: 41, startAyah: 47,
            endSurah: 45, endAyah: 37
        ),

        Juz(id: 26,
            nameArabic: "حم",
            nameTransliteration: "Ḥāʾ Mīm",
            startSurah: 46, startAyah: 1,
            endSurah: 51, endAyah: 30
        ),

        Juz(id: 27,
            nameArabic: "قَالَ فَمَا خَطبُكُم",
            nameTransliteration: "Qāla Fa-Mā Khaṭbukum",
            startSurah: 51, startAyah: 31,
            endSurah: 57, endAyah: 29
        ),

        Juz(id: 28,
            nameArabic: "قَد سَمِعَ",
            nameTransliteration: "Qad Samiʿa",
            startSurah: 58, startAyah: 1,
            endSurah: 66, endAyah: 12
        ),

        Juz(id: 29,
            nameArabic: "تَبَارَك",
            nameTransliteration: "Tabārak",
            startSurah: 67, startAyah: 1,
            endSurah: 77, endAyah: 50
        ),

        Juz(id: 30,
            nameArabic: "عَمَّ",
            nameTransliteration: "ʿAmma",
            startSurah: 78, startAyah: 1,
            endSurah: 114, endAyah: 6
        )
    ]
}

// MARK: - Qiraah comparison engine (ayah alignment + word-level diff)

/// The smart-comparison engine. Two jobs:
///
/// 1. ALIGNMENT. The overlay riwayah texts are numbered 1..N in each riwayah's OWN counting
///    tradition, not in Hafs numbers - the Madani/Basri/Makki/Dimashqi counts merge or split
///    neighbors of the Kufi (Hafs) count, drifting by up to a handful per surah. So "row 2 of
///    Warsh" is NOT "Hafs 2:2"; asking a riwayah for a Hafs number needs a mapping. The mapping is
///    recovered from the texts themselves: word counts per ayah are compared with a greedy walk
///    that pairs one riwayah ayah against one, two, or three Hafs ayahs (and the reverse for
///    splits) - at a genuine merge point the word-count evidence is unambiguous, and identical
///    totals short-circuit to identity (all the Kufi-counted riwayat).
///
/// 2. WORD DIFF. Ranges in a riwayah's display text whose words differ from a reference text
///    (usually the selected riwayah), computed as folded-word LCS - the search fold strips
///    tashkeel and normalizes hamza carriers, so vocalization and orthography differences don't
///    light whole ayahs up, while real word differences (يخدعون / يخادعون, ملك / مالك) do.
// Not main-actor bound: the word card's riwayah comparison and the explorer's warm-up run it from
// detached tasks, and every shared table here sits behind `cacheLock` (Quality Guide C5).
enum QiraahComparison {
    struct Alignment {
        /// Hafs ayah number → the riwayah's own ayah number whose text contains that Hafs ayah.
        let riwayahNumberForHafs: [Int: Int]
        /// Riwayah ayah number → the Hafs ayah number(s) its text spans (more than one = merged).
        let hafsRangeForRiwayah: [Int: ClosedRange<Int>]
    }

    nonisolated(unsafe) private static var alignmentCache: [String: Alignment] = [:]
    nonisolated(unsafe) private static var diffCache: [String: [(Int, Int)]] = [:]
    /// Guards the three tables (this pair and `hafsSideCache`): the word cards compare a word across
    /// the riwayat OFF the main thread now (2026-09-16: a cold Al-Baqarah cost 550 ms on it, paid
    /// while the sheet was still animating in), and the explorer's prewarm already did, while the
    /// comparison rows read the same tables on it. Held for the lookups and the stores only, never
    /// across a computation, so a cold surah on one thread never stalls the other; two threads
    /// computing the same alignment once each is the accepted price.
    private static let cacheLock = NSLock()

    /// Memory-warning purge (AppLifecycle): both tables rebuild on demand from the immutable texts.
    static func purgeCaches() {
        cacheLock.lock(); defer { cacheLock.unlock() }
        alignmentCache.removeAll()
        diffCache.removeAll()
        hafsSideCache.removeAll()
    }

    /// The alignment for one surah of one riwayah, cached for the app's lifetime (texts are
    /// immutable). Nil for Hafs itself, unknown tags, or a riwayah with no text for this surah.
    static func alignment(surahID: Int, tag: String, quranData: QuranData) -> Alignment? {
        let canonical = Settings.Riwayah.canonicalTag(tag)
        guard !canonical.isEmpty else { return nil }
        // Locked, a beta riwayah's text falls back to Hafs, and its alignment is Hafs's with itself: kept
        // apart from the real one, as the page and row caches do (`MushafPagination.betaMark`). Without the
        // mark, "Use the Beta Text" kept the locked alignment until the app was opened again (2026-12-26).
        let isLocked = Settings.Riwayah.isBeta(canonical) && !UserDefaults.standard.bool(forKey: "betaQiraatEnabled")
        let key = "\(surahID)|\(canonical)" + (isLocked ? "|locked" : "")
        cacheLock.lock()
        let cachedAlignment = alignmentCache[key]
        cacheLock.unlock()
        if let cachedAlignment { return cachedAlignment }
        #if DEBUG
        var phase = Date()
        func lap(_ slot: Int) {
            let elapsed = Date().timeIntervalSince(phase) * 1000
            cacheLock.lock(); phaseMillis[slot] += elapsed; cacheLock.unlock()
            phase = Date()
        }
        #else
        func lap(_ slot: Int) {}
        #endif

        // Each side's texts are read and split ONCE: word counts for the count walk, rasm sets for
        // the word check. Hafs's side serves all nineteen riwayat of this surah.
        guard let hafs = hafsSide(surahID: surahID, quranData: quranData),
              let riwayahTexts = texts(surahID: surahID, tag: canonical, quranData: quranData) else { return nil }
        let riwayah = Side(texts: riwayahTexts)
        lap(0)

        var result = countWalk(riwayahWords: riwayah.counts, hafsWords: hafs.counts)
        lap(3)

        // WORD COUNTS ARE NOT ENOUGH. The count walk decides from counts alone, and equal counts
        // do not imply equal boundaries: al-Fatiha has seven ayahs in every tradition, yet the
        // Madani and Basri counts do not number the basmalah and split the last ayah, so every
        // verse sits one place off - the identity short-circuit then aligned Warsh 1:3
        // (مَلِكِ يَوْمِ ٱلدِّينِ) to Hafs 1:3 (ٱلرَّحْمَٰنِ ٱلرَّحِيمِ); Al Imran keeps its 200
        // through one merge and one split each way. So the mapping is CHECKED against the words
        // themselves, and re-derived from content where it fails - a surah the counts got right
        // keeps exactly the mapping it had.
        let countScore = agreement(result.hafsRangeForRiwayah, riwayah: riwayah.rasm, hafs: hafs.rasm)
        lap(1)
        var finalScore = countScore.mean
        var walkScore: Double? = nil
        // The gate is the WORST ayah, not the average: a long surah hides one misplaced ayah
        // behind a high mean (one slip in Baqarah still averages 0.996), while the misplaced ayah
        // itself scores near zero - and mere wording differences never drag one below about 0.7.
        if countScore.worst < 0.6 {
            let repaired = contentAlignment(riwayah: riwayah.rasm, hafs: hafs.rasm)
            lap(2)
            let repairedScore = agreement(repaired.hafsRangeForRiwayah, riwayah: riwayah.rasm, hafs: hafs.rasm)
            lap(1)
            walkScore = repairedScore.mean
            if repairedScore.mean > countScore.mean + 0.005 {
                result = repaired
                finalScore = repairedScore.mean
            }
        }
        cacheLock.lock()
        #if DEBUG
        diagnostics["\(surahID)|\(canonical)"] = Diagnostics(countScore: countScore.mean, finalScore: finalScore, walkScore: walkScore)
        #endif
        alignmentCache[key] = result
        cacheLock.unlock()
        return result
    }

    /// The greedy count walk: pairs one riwayah ayah against one, two, or three Hafs ayahs (and
    /// the reverse for splits) by word counts alone - at a genuine merge point the count evidence
    /// is unambiguous, and identical totals short-circuit to identity. Right for most surahs,
    /// and checked against the words by `alignment` for the rest.
    private static func countWalk(riwayahWords: [Int], hafsWords: [Int]) -> Alignment {
        var rForH: [Int: Int] = [:]
        var hForR: [Int: ClosedRange<Int>] = [:]

        if riwayahWords.count == hafsWords.count {
            // Same count = same numbering (every Kufi-counted riwayah): identity.
            for i in 1...hafsWords.count {
                rForH[i] = i
                hForR[i] = i...i
            }
        } else {
            var h = 0
            var r = 0
            while h < hafsWords.count, r < riwayahWords.count {
                let one = abs(riwayahWords[r] - hafsWords[h])
                let merge2 = h + 1 < hafsWords.count
                    ? abs(riwayahWords[r] - (hafsWords[h] + hafsWords[h + 1])) : Int.max
                let merge3 = h + 2 < hafsWords.count
                    ? abs(riwayahWords[r] - (hafsWords[h] + hafsWords[h + 1] + hafsWords[h + 2])) : Int.max
                let split2 = r + 1 < riwayahWords.count
                    ? abs((riwayahWords[r] + riwayahWords[r + 1]) - hafsWords[h]) : Int.max

                let best = min(one, merge2, merge3, split2)
                if best == one {
                    // Ties break toward 1:1 on purpose - merges must EARN the pairing.
                    rForH[h + 1] = r + 1
                    hForR[r + 1] = (h + 1)...(h + 1)
                    h += 1; r += 1
                } else if best == merge2 {
                    rForH[h + 1] = r + 1
                    rForH[h + 2] = r + 1
                    hForR[r + 1] = (h + 1)...(h + 2)
                    h += 2; r += 1
                } else if best == merge3 {
                    rForH[h + 1] = r + 1
                    rForH[h + 2] = r + 1
                    rForH[h + 3] = r + 1
                    hForR[r + 1] = (h + 1)...(h + 3)
                    h += 3; r += 1
                } else {
                    // Split: the riwayah divides this Hafs ayah - both riwayah pieces map to it,
                    // and the Hafs number points at the piece that STARTS it.
                    rForH[h + 1] = r + 1
                    hForR[r + 1] = (h + 1)...(h + 1)
                    hForR[r + 2] = (h + 1)...(h + 1)
                    h += 1; r += 2
                }
            }
            // Leftovers (a desynced tail can only be a data defect): map 1:1 so lookups still land.
            while h < hafsWords.count {
                let r0 = min(r, riwayahWords.count - 1)
                rForH[h + 1] = r0 + 1
                h += 1
            }
        }
        return Alignment(riwayahNumberForHafs: rForH, hafsRangeForRiwayah: hForR)
    }

    // MARK: Content check

    /// A word reduced to its bare rasm: marks dropped, hamza seats folded to their carrier, the
    /// dotless letters and alef maqsura folded back. What every riwayah of one ayah shares is the
    /// skeleton, so this is what alignment can be checked against - vowels, hamza spellings and
    /// dots differ by design.
    nonisolated static func wordSkeleton<S: StringProtocol>(_ token: S) -> String {
        var out = String.UnicodeScalarView()
        for scalar in token.unicodeScalars {
            switch scalar.value {
            case 0x0622, 0x0623, 0x0625, 0x0671: out.append(Self.alef)     // hamza seats, wasl alef
            case 0x0624: out.append(Self.waw)
            case 0x0626, 0x0649, 0x06CC: out.append(Self.ya)              // ya seat, alef maqsura, Farsi ya
            case 0x066E, 0x067E: out.append(Self.ba)                      // dotless beh, peh
            case 0x066F: out.append(Self.qaf)
            case 0x06A1: out.append(Self.fa)
            case 0x06BA: out.append(Self.noon)
            case 0x0621, 0x0640: continue                                 // bare hamza, tatweel: no rasm
            case 0x0627...0x064A: out.append(scalar)
            default: continue                                             // marks, digits, ornaments
            }
        }
        return String(out)
    }

    private nonisolated static let alef: Unicode.Scalar = "ا"
    private nonisolated static let waw: Unicode.Scalar = "و"
    private nonisolated static let ya: Unicode.Scalar = "ي"
    private nonisolated static let ba: Unicode.Scalar = "ب"
    private nonisolated static let qaf: Unicode.Scalar = "ق"
    private nonisolated static let fa: Unicode.Scalar = "ف"
    private nonisolated static let noon: Unicode.Scalar = "ن"

    /// One reading's surah, split once: each ayah's word count and its set of rasm words.
    private struct Side {
        let counts: [Int]
        let rasm: [Set<String>]

        init(texts: [String]) {
            var counts: [Int] = []
            var rasm: [Set<String>] = []
            counts.reserveCapacity(texts.count)
            rasm.reserveCapacity(texts.count)
            for text in texts {
                var words = Set<String>()
                var count = 0
                for token in text.split(whereSeparator: { $0.isWhitespace }) {
                    count += 1
                    let skeleton = wordSkeleton(token)
                    if !skeleton.isEmpty { words.insert(skeleton) }
                }
                counts.append(count)
                rasm.append(words)
            }
            self.counts = counts
            self.rasm = rasm
        }
    }

    /// Surah → the Hafs side, shared by every riwayah's alignment of that surah.
    nonisolated(unsafe) private static var hafsSideCache: [Int: Side] = [:]

    private static func hafsSide(surahID: Int, quranData: QuranData) -> Side? {
        cacheLock.lock()
        let cachedSide = hafsSideCache[surahID]
        cacheLock.unlock()
        if let cachedSide { return cachedSide }
        guard let texts = texts(surahID: surahID, tag: nil, quranData: quranData) else { return nil }
        let side = Side(texts: texts)
        cacheLock.lock()
        hafsSideCache[surahID] = side
        cacheLock.unlock()
        return side
    }

    /// The ayah texts of one reading for a surah (nil tag = Hafs), in that reading's own
    /// numbering. Nil when the surah has no text there. numberOfAyahs > 0 also protects the
    /// `1...` range - a truncated pack decodes surah metas with count 0.
    private static func texts(surahID: Int, tag: String?, quranData: QuranData) -> [String]? {
        guard let surah = quranData.surah(surahID), surah.numberOfAyahs > 0 else { return nil }
        var out: [String] = []
        if let tag {
            var n = 1
            while let a = quranData.ayah(surah: surahID, ayah: n), a.existsInQiraah(tag, surahID: surahID) {
                out.append(a.textArabic(for: tag, surahID: surahID))
                n += 1
            }
        } else {
            for n in 1...surah.numberOfAyahs {
                guard let a = quranData.ayah(surah: surahID, ayah: n) else { return nil }
                out.append(a.textArabic(for: nil))
            }
        }
        return out.isEmpty ? nil : out
    }

    /// How much of each riwayah ayah's rasm actually appears in the Hafs ayah(s) it was mapped to:
    /// the average over the surah, and the single worst ayah. Containment (not Jaccard) so a
    /// genuine merge or split still scores 1: the question is whether the riwayah's words are IN
    /// the span, not whether the span is the same size. An unmapped ayah scores 0.
    private static func agreement(_ mapping: [Int: ClosedRange<Int>],
                                  riwayah: [Set<String>], hafs: [Set<String>]) -> (mean: Double, worst: Double) {
        guard !riwayah.isEmpty else { return (0, 0) }
        var total = 0.0
        var worst = 1.0
        for (index, words) in riwayah.enumerated() {
            // An ayah with no rasm at all (marks only) says nothing either way.
            guard !words.isEmpty else { total += 1; continue }
            var score = 0.0
            if let span = mapping[index + 1] {
                var union = Set<String>()
                for n in span where n >= 1 && n <= hafs.count { union.formUnion(hafs[n - 1]) }
                score = containment(words, union)
            }
            total += score
            worst = min(worst, score)
        }
        return (total / Double(riwayah.count), worst)
    }

    private static func containment(_ a: Set<String>, _ b: Set<String>) -> Double {
        guard !a.isEmpty, !b.isEmpty else { return 0 }
        return Double(a.intersection(b).count) / Double(min(a.count, b.count))
    }

    /// The content alignment proper: a banded dynamic-programming alignment of the two ayah
    /// sequences, scored by the words themselves. A block pairs one riwayah ayah with up to five
    /// Hafs ayahs (a merge), up to five riwayah ayahs with one Hafs ayah (a split - Ta-Ha 40 is
    /// FOUR ayahs in the Shami count), or leaves an ayah on either side unpaired (a Hafs ayah this
    /// counting does not number at all - the basmalah - or a riwayah ayah Hafs has no counterpart
    /// for). A block earns its shared words and pays half for every word only one side has, so a
    /// merge or split wins only where the extra ayah's words are genuinely there; a wider block
    /// pays a hair more, so a tie between absorbing a neighbor and leaving it alone goes to
    /// leaving it alone. Globally optimal, so a many-piece split or an early drift cannot throw
    /// the rest of the surah off the way a greedy step does.
    ///
    /// Every distinct rasm word in the surah gets one bit, so an ayah (or a run of them) is a few
    /// UInt64 lanes and a block's shared-word count is a few popcounts - the table scores tens of
    /// thousands of blocks for a long surah.
    private static func contentAlignment(riwayah: [Set<String>], hafs: [Set<String>]) -> Alignment {
        let n = riwayah.count, m = hafs.count
        guard n > 0, m > 0 else { return Alignment(riwayahNumberForHafs: [:], hafsRangeForRiwayah: [:]) }

        var bitOf: [String: Int] = [:]
        for words in riwayah { for word in words where bitOf[word] == nil { bitOf[word] = bitOf.count } }
        for words in hafs { for word in words where bitOf[word] == nil { bitOf[word] = bitOf.count } }
        let lanes = max(1, (bitOf.count + 63) / 64)
        let maxSpan = 5

        // Flat lane buffers, [width - 1][ayah][lane]: width 1 is the ayahs themselves, wider
        // slots the unions of that many consecutive ayahs (clamped at the end - such blocks are
        // never scored anyway). `counts` holds each slot's popcount.
        func buffers(_ sets: [Set<String>]) -> (bits: [UInt64], counts: [Int]) {
            let count = sets.count
            var bits = [UInt64](repeating: 0, count: maxSpan * count * lanes)
            for (index, words) in sets.enumerated() {
                for word in words {
                    guard let bit = bitOf[word] else { continue }
                    bits[index * lanes + (bit >> 6)] |= 1 << UInt64(bit & 63)
                }
            }
            for width in 2...maxSpan {
                let base = (width - 1) * count * lanes
                let prev = (width - 2) * count * lanes
                for index in 0..<count {
                    let last = min(index + width - 1, count - 1) * lanes
                    for lane in 0..<lanes {
                        bits[base + index * lanes + lane] = bits[prev + index * lanes + lane] | bits[last + lane]
                    }
                }
            }
            var counts = [Int](repeating: 0, count: maxSpan * count)
            for slot in 0..<(maxSpan * count) {
                var total = 0
                for lane in 0..<lanes { total += bits[slot * lanes + lane].nonzeroBitCount }
                counts[slot] = total
            }
            return (bits, counts)
        }
        let r = buffers(riwayah)
        let h = buffers(hafs)

        // (riwayah ayahs consumed, Hafs ayahs consumed).
        var moves: [(dr: Int, dh: Int)] = [(1, 1)]
        for width in 2...maxSpan { moves.append((1, width)) }
        for width in 2...maxSpan { moves.append((width, 1)) }
        moves.append((0, 1))
        moves.append((1, 0))
        // The true path never strays further from the diagonal than the counts differ, plus a few
        // local merge/split pairs that cancel out - the band keeps the table small.
        let band = abs(n - m) + 8
        let stride = m + 1
        var best = [Double](repeating: -.infinity, count: (n + 1) * stride)
        var from = [Int](repeating: -1, count: (n + 1) * stride)
        best[0] = 0
        r.bits.withUnsafeBufferPointer { rp in
            h.bits.withUnsafeBufferPointer { hp in
                best.withUnsafeMutableBufferPointer { bp in
                    from.withUnsafeMutableBufferPointer { fp in
                        for i in 0...n {
                            let lo = max(0, i - band), hi = min(m, i + band)
                            guard lo <= hi else { continue }
                            for j in lo...hi {
                                let here = bp[i * stride + j]
                                guard here > -.infinity else { continue }
                                for (index, move) in moves.enumerated() {
                                    let ni = i + move.dr, nj = j + move.dh
                                    guard ni <= n, nj <= m else { continue }
                                    let score: Double
                                    if move.dr == 0 {
                                        // Leaving an ayah unpaired costs exactly what pairing it
                                        // with nothing would: half its words.
                                        score = -0.5 * Double(h.counts[j])
                                    } else if move.dh == 0 {
                                        score = -0.5 * Double(r.counts[i])
                                    } else {
                                        let ra = ((move.dr - 1) * n + i) * lanes
                                        let hb = ((move.dh - 1) * m + j) * lanes
                                        var common = 0
                                        for lane in 0..<lanes {
                                            common += (rp[ra + lane] & hp[hb + lane]).nonzeroBitCount
                                        }
                                        let only = r.counts[(move.dr - 1) * n + i] + h.counts[(move.dh - 1) * m + j] - 2 * common
                                        score = Double(common) - 0.5 * Double(only) - 0.01 * Double(move.dr + move.dh - 2)
                                    }
                                    let total = here + score
                                    let slot = ni * stride + nj
                                    if total > bp[slot] {
                                        bp[slot] = total
                                        fp[slot] = index
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Walk the chosen blocks back from the end. Same conventions as the count walk: every
        // piece of a split maps to its one Hafs ayah, and a Hafs ayah points at the riwayah ayah
        // that STARTS its block. A skipped ayah simply has no entry.
        var rForH: [Int: Int] = [:]
        var hForR: [Int: ClosedRange<Int>] = [:]
        var i = n, j = m
        while i > 0 || j > 0 {
            let index = from[i * stride + j]
            guard index >= 0 else { break }
            let move = moves[index]
            let ri = i - move.dr, hj = j - move.dh
            if move.dr > 0, move.dh > 0 {
                let hafsSpan = (hj + 1)...(hj + move.dh)
                for piece in (ri + 1)...(ri + move.dr) { hForR[piece] = hafsSpan }
                for hafsNumber in hafsSpan { rForH[hafsNumber] = ri + 1 }
            }
            i = ri; j = hj
        }
        return Alignment(riwayahNumberForHafs: rForH, hafsRangeForRiwayah: hForR)
    }

    #if DEBUG
    struct Diagnostics {
        let countScore: Double
        let finalScore: Double
        /// What the content alignment scored, when it was tried at all.
        let walkScore: Double?
        var repaired: Bool { finalScore > countScore }
    }

    /// "surahID|tag" → how the count-derived mapping scored and what shipped, filled in as
    /// alignments are computed.
    static var diagnostics: [String: Diagnostics] = [:]
    /// Milliseconds spent per phase across every alignment computed: 0 = reading and splitting
    /// the texts, 1 = agreement scoring, 2 = the content alignment table, 3 = the count walk.
    static var phaseMillis = [0.0, 0.0, 0.0, 0.0]

    /// "-auditQiraahAlignment" - align every surah of every riwayah and print what the word check
    /// made of it. Alignment is the one part of the reader that cannot be verified by looking at a
    /// page, and a silent one-ayah shift reads as perfectly ordinary text.
    static func auditAlignments(quranData: QuranData) {
        var repairs: [String] = []
        var weak: [String] = []
        var weakCount = 0
        var worst = 1.0
        var count = 0
        let started = Date()
        var slowest = (ms: 0.0, pair: "")
        for option in Settings.Riwayah.allOptions where !Settings.Riwayah.canonicalTag(option.tag).isEmpty {
            let tag = Settings.Riwayah.canonicalTag(option.tag)
            for surahID in 1...114 {
                let t0 = Date()
                let aligned = alignment(surahID: surahID, tag: tag, quranData: quranData) != nil
                let ms = Date().timeIntervalSince(t0) * 1000
                if ms > slowest.ms { slowest = (ms, "\(option.label) surah \(surahID)") }
                guard aligned, let diagnostic = diagnostics["\(surahID)|\(tag)"] else { continue }
                count += 1
                worst = min(worst, diagnostic.finalScore)
                if diagnostic.repaired {
                    repairs.append(String(format: "  %@ surah %d: %.3f -> %.3f",
                                          option.label, surahID, diagnostic.countScore, diagnostic.finalScore))
                } else if diagnostic.finalScore < 0.75 {
                    weakCount += 1
                    weak.append(String(format: "  %@ surah %d: %.3f (word check scored %.3f, kept the count mapping)",
                                       option.label, surahID, diagnostic.finalScore, diagnostic.walkScore ?? -1))
                    weak.append(contentsOf: weakDetail(surahID: surahID, tag: tag, quranData: quranData))
                }
            }
        }
        print("ALIGNMENT AUDIT: \(count) surah/riwayah pairs, worst score \(String(format: "%.3f", worst))")
        print(String(format: "ALIGNMENT AUDIT: %.0f ms total, slowest %.1f ms (%@)",
                     Date().timeIntervalSince(started) * 1000, slowest.ms, slowest.pair))
        print(String(format: "ALIGNMENT AUDIT phases: texts %.0f ms, agreement %.0f ms, content table %.0f ms, count walk %.0f ms",
                     phaseMillis[0], phaseMillis[1], phaseMillis[2], phaseMillis[3]))
        print("ALIGNMENT AUDIT: \(repairs.count) repaired by the word check")
        repairs.forEach { print($0) }
        print("ALIGNMENT AUDIT: \(weakCount) still below 0.75")
        weak.forEach { print($0) }
        print("ALIGNMENT AUDIT: done")
        fflush(stdout)
    }

    /// Per-ayah detail for one weak pair: each riwayah ayah whose rasm is not fully inside the
    /// Hafs ayah(s) it maps to, with the words that went missing.
    private static func weakDetail(surahID: Int, tag: String, quranData: QuranData) -> [String] {
        guard let alignment = alignment(surahID: surahID, tag: tag, quranData: quranData),
              let hafs = hafsSide(surahID: surahID, quranData: quranData),
              let riwayahTexts = texts(surahID: surahID, tag: tag, quranData: quranData) else { return [] }
        let riwayah = Side(texts: riwayahTexts)
        var lines = ["    \(riwayah.rasm.count) ayahs here vs \(hafs.rasm.count) in Hafs"]
        for (index, words) in riwayah.rasm.enumerated() {
            guard let span = alignment.hafsRangeForRiwayah[index + 1] else {
                lines.append("    r\(index + 1): unmapped")
                continue
            }
            var union = Set<String>()
            for n in span where n >= 1 && n <= hafs.rasm.count { union.formUnion(hafs.rasm[n - 1]) }
            let missing = words.subtracting(union)
            guard !missing.isEmpty else { continue }
            lines.append("    r\(index + 1) -> h\(span.lowerBound)-\(span.upperBound): missing [\(missing.sorted().joined(separator: " "))] hafs [\(union.sorted().joined(separator: " "))]")
        }
        return lines
    }
    #endif

    /// The Hafs anchor for a riwayah's own ayah number - what "\(riwayahNumber)" means in Hafs
    /// terms when reading that riwayah. Identity for Hafs/unknown.
    static func hafsAnchor(surahID: Int, ayahNumber: Int, tag: String?, quranData: QuranData) -> Int {
        guard let tag, !Settings.Riwayah.canonicalTag(tag).isEmpty,
              let alignment = alignment(surahID: surahID, tag: tag, quranData: quranData),
              let span = alignment.hafsRangeForRiwayah[ayahNumber] else { return ayahNumber }
        return span.lowerBound
    }

    // MARK: The reader's numbering

    /// The number the reader's riwayah gives an ayah of the Hafs count. The corpora, the themes, the
    /// articles and the links all number by Hafs; the reader numbers by the riwayah on screen, and some
    /// count a surah's ayahs differently (Warsh's Ayat al-Kursi is 2:253 and 2:254: the first of the two). The
    /// same number under Hafs, and where the riwayah does not number the ayah.
    static func readerNumber(forHafs ayah: Int, surahID: Int) -> Int {
        guard let tag = Settings.shared.displayQiraahForArabic else { return ayah }
        return alignment(surahID: surahID, tag: tag, quranData: .shared)?.riwayahNumberForHafs[ayah] ?? ayah
    }

    /// The reader's ayahs that carry a Hafs ayah: one, or two where the riwayah splits it (Ayat al-Kursi in Warsh).
    static func readerSpan(forHafs ayah: Int, surahID: Int) -> ClosedRange<Int> {
        let first = readerNumber(forHafs: ayah, surahID: surahID)
        guard let tag = Settings.shared.displayQiraahForArabic,
              let alignment = alignment(surahID: surahID, tag: tag, quranData: .shared) else { return first...first }
        var last = first
        while alignment.hafsRangeForRiwayah[last + 1] == ayah...ayah { last += 1 }
        return first...last
    }

    /// The number an ayah of one riwayah's count has in another's ("" is Hafs), through the Hafs count every
    /// riwayah is aligned to. The same number inside one count, and where either does not number the ayah.
    static func number(_ ayah: Int, surahID: Int, from: String, to: String, quranData: QuranData = .shared) -> Int {
        let source = Settings.Riwayah.canonicalTag(from), target = Settings.Riwayah.canonicalTag(to)
        guard source != target else { return ayah }
        let hafs = hafsAnchor(surahID: surahID, ayahNumber: ayah, tag: source, quranData: quranData)
        guard !target.isEmpty else { return hafs }
        return alignment(surahID: surahID, tag: target, quranData: quranData)?.riwayahNumberForHafs[hafs] ?? hafs
    }

    /// The Hafs ayahs the reader's `ayah` holds: one, or a few where the riwayah joins them.
    static func hafsSpan(forReader ayah: Int, surahID: Int) -> ClosedRange<Int> {
        guard let tag = Settings.shared.displayQiraahForArabic else { return ayah...ayah }
        return alignment(surahID: surahID, tag: tag, quranData: .shared)?.hafsRangeForRiwayah[ayah] ?? ayah...ayah
    }

    // MARK: Word diff

    private static func tokens(of text: String) -> [(range: Range<String.Index>, folded: String)] {
        var result: [(Range<String.Index>, String)] = []
        var cursor = text.startIndex
        while cursor < text.endIndex {
            while cursor < text.endIndex, text[cursor].isWhitespace { cursor = text.index(after: cursor) }
            guard cursor < text.endIndex else { break }
            let start = cursor
            while cursor < text.endIndex, !text[cursor].isWhitespace { cursor = text.index(after: cursor) }
            let range = start..<cursor
            result.append((range, HighlightedSnippet.normalizeForSearchText(String(text[range]), trimWhitespace: true)))
        }
        return result
    }

    /// Ranges in `text` whose words are not part of the folded-word LCS with `reference` - the
    /// words this riwayah reads differently from the reference riwayah. Cached per text pair.
    static func differingRanges(in text: String, vs reference: String) -> [Range<String.Index>] {
        guard text != reference else { return [] }
        let key = "\(text)\u{0}\(reference)"
        cacheLock.lock()
        let cachedSpans = diffCache[key]
        cacheLock.unlock()
        if let spans = cachedSpans {
            return spans.compactMap { span in
                guard let lo = utf16Index(span.0, in: text), let hi = utf16Index(span.1, in: text), lo < hi else { return nil }
                return lo..<hi
            }
        }

        let a = tokens(of: text)
        let b = tokens(of: reference)
        // Standalone marks fold to nothing (pause signs) - never diff-worthy on their own.
        let aFolded = a.map(\.folded)
        let bFolded = b.map(\.folded)

        // Classic LCS table - ayah-sized inputs, dozens of words at most.
        var table = Array(repeating: Array(repeating: 0, count: bFolded.count + 1), count: aFolded.count + 1)
        if !aFolded.isEmpty, !bFolded.isEmpty {
            for i in stride(from: aFolded.count - 1, through: 0, by: -1) {
                for j in stride(from: bFolded.count - 1, through: 0, by: -1) {
                    table[i][j] = aFolded[i] == bFolded[j]
                        ? table[i + 1][j + 1] + 1
                        : max(table[i + 1][j], table[i][j + 1])
                }
            }
        }

        var common = Set<Int>()
        var i = 0
        var j = 0
        while i < aFolded.count, j < bFolded.count {
            if aFolded[i] == bFolded[j] {
                common.insert(i)
                i += 1; j += 1
            } else if table[i + 1][j] >= table[i][j + 1] {
                i += 1
            } else {
                j += 1
            }
        }

        var ranges: [Range<String.Index>] = []
        for (index, token) in a.enumerated() where !common.contains(index) && !token.folded.isEmpty {
            ranges.append(token.range)
        }
        let spans = ranges.map { range in
            (text.utf16.distance(from: text.startIndex, to: range.lowerBound),
             text.utf16.distance(from: text.startIndex, to: range.upperBound))
        }
        cacheLock.lock()
        diffCache[key] = spans
        if diffCache.count > 4_000 { diffCache.removeAll(keepingCapacity: true) }
        cacheLock.unlock()
        return ranges
    }

    private static func utf16Index(_ offset: Int, in text: String) -> String.Index? {
        text.utf16.index(text.utf16.startIndex, offsetBy: offset, limitedBy: text.utf16.endIndex)
            .flatMap { $0.samePosition(in: text) }
    }

    /// The display text as an AttributedString with its differing words tinted - ready to feed a
    /// `HighlightedSnippet.preStyledSource` (an active search term still wins, by that view's rule).
    static func diffAttributed(text: String, reference: String, baseColor: Color, diffColor: Color) -> AttributedString {
        var attributed = AttributedString(text)
        attributed.foregroundColor = baseColor
        for range in differingRanges(in: text, vs: reference) {
            // A differing word can carry a stop-sign ornament on its last letter - tint around it
            // (user rule: stop signs are never highlighted), splitting the word into the runs between.
            for run in stopSignFreeSubranges(of: range, in: text) { attributed.paint(run, of: text, diffColor) }
        }
        return attributed
    }

    /// `range` minus the waqf stop-sign scalars inside it, as the contiguous runs between them. Walked at
    /// SCALAR granularity: the stop signs are combining marks riding a word's last letter, so they live
    /// INSIDE that letter's grapheme cluster - a character-level walk could never separate them.
    /// `AttributedString.paint` is what can colour a run that ends inside a cluster.
    private static func stopSignFreeSubranges(of range: Range<String.Index>, in text: String) -> [Range<String.Index>] {
        let scalars = text.unicodeScalars
        var runs: [Range<String.Index>] = []
        var runStart = range.lowerBound
        var cursor = range.lowerBound
        while cursor < range.upperBound {
            let next = scalars.index(after: cursor)
            if TajweedRules.stopSignScalars.contains(scalars[cursor].value) {
                if runStart < cursor { runs.append(runStart..<cursor) }
                runStart = next
            }
            cursor = next
        }
        if runStart < range.upperBound { runs.append(runStart..<range.upperBound) }
        return runs
    }
}

extension AttributedString {
    /// Colours `range` of `text`, the string this one was made from. Through the scalars, because
    /// `AttributedString.Index(_:within:)` hands back nil for a place inside a character, and a stop sign is
    /// one character with the letter under it: a differing word at a pause (48:6's ٱلسَّوۡءِۖ) was asked to be
    /// coloured up to its sign and stayed plain (2026-12-15).
    mutating func paint(_ range: Range<String.Index>, of text: String, _ color: Color) {
        guard !range.isEmpty else { return }
        let all = text.unicodeScalars
        let low = unicodeScalars.index(startIndex, offsetBy: all.distance(from: all.startIndex, to: range.lowerBound))
        let high = unicodeScalars.index(low, offsetBy: all.distance(from: range.lowerBound, to: range.upperBound))
        self[low..<high].foregroundColor = color
    }
}
