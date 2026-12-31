import Foundation
import SwiftUI

// Arabic interface (2026-10-24), Urdu (2026-10-26), Indonesian, Malay and Turkish (2026-11-19), French, Bangla and
// Russian (2026-11-20). Interface text written in the code goes through `String(localized:)` or a
// SwiftUI literal, which the compiler extracts into Resources/Localizable.xcstrings. What this file covers is
// the other kind: the app's English DATA shown to the reader (an enum's raw value, a reciter's name). That
// stays English wherever it is stored, compared, searched or sent to the model, and is translated only at the
// display site. The Islam tab's articles (Faith & Proofs, Hadith & Its Sciences) are not translated yet and
// keep reading English (`AppLanguage.pinsArticlesEnglish`); the rest of that tab is translated.

extension String {
    /// A translated label set into the middle of a sentence ("Hold to %@.", "exit 3, %@"): lowercased by the
    /// interface language's own rules (Turkish İ becomes i, not i with a combining dot), except in German, where
    /// every noun keeps its capital ("Zu Favoriten hinzufügen", "Zungenspitze"; 2026-11-20). DISPLAY only.
    var midSentence: String {
        AppLanguage.code.hasPrefix("de") ? self : lowercased(with: Locale(identifier: AppLanguage.code))
    }

    /// This data string as the reader should see it: looked up in Localizable.xcstrings, or itself when the
    /// catalog has no entry for it. A translation's written-out digits follow the locale (`localizedDigits`).
    /// For DISPLAY only; never store, compare or key on the result.
    var localizedDisplay: String {
        #if os(watchOS)
        if let translated = DataStrings.translations[self] { return translated.localizedDigits }
        #endif
        let translated = Bundle.main.localizedString(forKey: self, value: self, table: nil)
        return translated == self ? shownMarks : translated.localizedDigits
    }

    /// This data string in the app's English, whatever the interface's language: an Arabic term with its
    /// marks ("Sahih al-Bukhari" gives "Ṣaḥīḥ al-Bukhārī"), or itself when the English has nothing to add. For
    /// a line that is English in every language: a citation, a shared text. DISPLAY only, like
    /// `localizedDisplay`.
    var englishDisplay: String {
        (AppLanguage.englishBundle?.localizedString(forKey: self, value: self, table: nil) ?? self).shownMarks
    }

    /// This prayer's key ("Dhuhr", "Dhuhr/Asr") as the reader calls it: the name they typed on Custom Prayer
    /// Names, or the default in the interface's language, with its marks when they asked for those. A screen
    /// that draws a prayer's key with `localizedDisplay` loses both. DISPLAY only, like `localizedDisplay`.
    var prayerDisplay: String {
        #if HAS_ADHAN
        return Settings.shared.shownPrayerName(for: self)
        #else
        return localizedDisplay
        #endif
    }

    /// A name the app stores and compares as written (a reciter, a riwayah), with its Arabic marks where the
    /// interface is English ("Mishary Alafasy" gives "Mishārī al-ʿAfāsī"), and as stored in every other
    /// language. DISPLAY only: the stored name is the reader's setting and history.
    var markedName: String { AppLanguage.isEnglish ? localizedDisplay : self }

    /// This display string with its digits written the way the interface writes numbers, so a number the app
    /// builds or a translation spells out matches every number Foundation and SwiftUI format: Arabic-Indic
    /// (٢:٢٥٥) where the locale writes them (Saudi Arabia, Egypt), Extended Arabic-Indic (۲:۲۵۵) where the
    /// reader picked Urdu digits in iOS, Western where it does not (an Arabic interface on a US-region phone
    /// is `ar_US`; Apple's Urdu locales write Western digits by default), untouched in English. For text the app
    /// builds itself ("\(surah):\(ayah)", `String(year)`, a count drawn verbatim) and for a translation that
    /// writes a number out ("٥ دقائق"). DISPLAY only: never store, compare or search the result.
    var localizedDigits: String {
        if let zero = AppLanguage.localeZero {
            // Western, Arabic-Indic and Extended Arabic-Indic (Urdu, Persian) alike become the locale's.
            return mappingDigits { value in
                switch value {
                case 0x30...0x39: return zero + value - 0x30
                case 0x660...0x669: return zero + value - 0x660
                case 0x6F0...0x6F9: return zero + value - 0x6F0
                default: return nil
                }
            }
        }
        // Western digits in an Arabic interface: the translations' Arabic-Indic and Persian digits, and
        // their decimal, thousands and percent signs, come back to the Western ones.
        guard AppLanguage.isRightToLeft else { return self }
        return mappingDigits { value in
            switch value {
            case 0x660...0x669: return value - 0x660 + 0x30
            case 0x6F0...0x6F9: return value - 0x6F0 + 0x30
            case 0x66B: return 0x2E   // ٫ decimal separator
            case 0x66C: return 0x2C   // ٬ thousands separator
            case 0x66A: return 0x25   // ٪ percent sign
            default: return nil
            }
        }
    }

    /// Each scalar `map` returns a replacement for, replaced; the rest kept.
    private func mappingDigits(_ map: (UInt32) -> UInt32?) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in unicodeScalars {
            if let value = map(scalar.value), let mapped = UnicodeScalar(value) {
                scalars.append(mapped)
            } else {
                scalars.append(scalar)
            }
        }
        return String(scalars)
    }

    /// True when most of the letters are Arabic script, so content of unknown language (a model's
    /// answer, a source excerpt) can take its own direction: by majority rather than by the first
    /// letter, so an English answer that opens on an Arabic term still reads as English.
    var isMostlyArabicScript: Bool {
        var arabic = 0, latin = 0
        for scalar in unicodeScalars {
            switch scalar.value {
            case 0x0600...0x06FF, 0x0750...0x077F, 0x08A0...0x08FF, 0xFB50...0xFDFF, 0xFE70...0xFEFF:
                arabic += 1
            case 0x41...0x5A, 0x61...0x7A, 0xC0...0x24F:
                latin += 1
            default:
                break
            }
        }
        return arabic > latin
    }
}

enum AppLanguage {
    /// The language the interface is showing: the per-app choice in Settings > Al-Islam > Language, or the
    /// phone's when there is none. Not `Locale.current`, whose region and formats can differ from it.
    /// English without its marks (`simpleEnglish`) is English here: only `LatinMarks` tells the two apart.
    ///
    /// Read once, as everything below that is made from it: the interface's language is settled when the process
    /// starts (see `choose`), and asking the bundle each time was the reader's largest cost of our own after a
    /// change of colors (6% of the main thread, 2026-12-29: every row asks it several times).
    static let code: String = {
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        return code == simpleEnglish ? "en" : code
    }()

    static let isArabic = code.hasPrefix("ar")

    /// The app's English table as a bundle of its own, with or without the marks as the reader has it. It holds
    /// only the keys whose English differs from the key.
    fileprivate static let englishBundle: Bundle? = {
        let table = LatinMarks.hidden && shipsSimpleEnglish ? simpleEnglish : "en"
        return Bundle.main.path(forResource: table, ofType: "lproj").flatMap(Bundle.init(path:))
    }()

    static let isUrdu = code.hasPrefix("ur")

    /// The interface is English. Indonesian, Malay, Turkish (since 2026-11-19), French, Bangla, Russian, Hindi,
    /// German, Spanish, Malayalam, Tamil and Dutch (2026-11-20) read left to right like English, so they take the English layout everywhere
    /// `isArabicScript` branches; this is for
    /// what only English may do: write a date or a list in its own fixed English form ("Jumada I 13, 1448 AH",
    /// "a, b and c") instead of the locale's.
    static let isEnglish = code.hasPrefix("en")

    /// The Adhan tab's name. In English it is plain, like "Quran", "Hadith" and "Islam" beside it (Abu,
    /// 2026-12-23), while the key "Adhan" by itself is the call and its article, which keep their marks.
    static var adhanTab: String { isEnglish ? "Adhan" : String(localized: "Adhan") }

    /// Siri can run in the interface language, so a Siri phrase quoted on screen is in it. Not Urdu,
    /// Indonesian, Bangla, Hindi, Malayalam or Tamil: Siri has none of them (Apple's feature availability,
    /// 2026-11-19 and 2026-11-20; India has English Siri only), so those screens quote the English phrases, with
    /// the name Siri hears (Al-Islam), and they have no AppShortcuts.strings.
    static var siriSpeaksInterfaceLanguage: Bool {
        !(isUrdu || ["id", "bn", "hi", "ml", "ta"].contains(where: code.hasPrefix))
    }

    /// The interface is written in the Arabic script: Arabic, or Urdu (since 2026-10-26). Where a comment says
    /// "the Arabic interface" it means this: a surah, juz, riwayah, hadith book or letter is named once, by its
    /// Arabic name, with no Latin transliteration or English meaning beside it (those would be untranslated
    /// English in either language), and lists take the Arabic comma and semicolon (، ؛), which Urdu writes
    /// too. `isArabic` alone is for what only Arabic does: the name Siri says back.
    static let isArabicScript = isArabic || isUrdu

    /// Letter spacing for a small tracked caption ("AFTER NOON SAKINAH", "NEXT"): none in a script whose letters
    /// join (Arabic, Urdu) or hang from one headline stroke (Hindi, Bangla), where spacing pulls every word
    /// apart into loose letters (seen 2026-11-20 on the letter-family banner in all four), nor in Malayalam and
    /// Tamil, whose vowel signs and conjuncts are shaped as one cluster with their consonant. Every `.tracking`
    /// and `.kerning` in the app goes through it.
    static func letterSpacing(_ points: CGFloat) -> CGFloat { spacesLetters ? points : 0 }

    /// The interface script reads well with extra letter spacing (Latin, Cyrillic).
    static let spacesLetters = !(isArabicScript || ["hi", "bn", "ml", "ta"].contains(where: code.hasPrefix))

    /// The interface reads right to left. UIKit then lays out paging scroll views from the right on its own.
    /// A list, not `Locale.characterDirection(forLanguage:)`: that is deprecated on the iOS 16 floor, and its
    /// replacement does not exist on the companion apps' iOS 15.
    static let isRightToLeft: Bool = {
        let base = code.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? code
        return rightToLeftLanguages.contains(base)
    }()

    private static let rightToLeftLanguages: Set<String> = ["ar", "fa", "ur", "he", "ps", "sd", "ug", "yi", "ckb", "dv"]

    // MARK: Choosing the language inside the app

    /// One language the interface ships in.
    struct Choice: Identifiable, Equatable {
        let code: String
        var id: String { code }

        /// The language in its own words ("Français", "العربية"): the name its own readers look for,
        /// whatever language the list around it is in.
        var ownName: String {
            let locale = Locale(identifier: code)
            return (locale.localizedString(forLanguageCode: code) ?? code).capitalized(with: locale)
        }

        /// Its name in the language on screen now ("French").
        var localName: String {
            let locale = Locale(identifier: AppLanguage.code)
            return (locale.localizedString(forLanguageCode: code) ?? code).capitalized(with: locale)
        }
    }

    /// Every language the app ships, English first and then in the order they were added, which is
    /// also roughly by how many readers each has. Anything the bundle holds beyond that list follows.
    static var choices: [Choice] {
        let shipped = shippedLocalizations
        let order = ["en", "ar", "ur", "id", "ms", "tr", "fr", "bn", "ru", "hi", "de", "es", "ml", "ta", "nl"]
        return (order.filter(shipped.contains) + shipped.filter { !order.contains($0) }.sorted()).map(Choice.init)
    }

    /// Where iOS keeps an app's own language (`chosenCode`). A settings reset leaves it alone.
    static let storageKey = "AppleLanguages"

    /// The language chosen for THIS app, nil while it follows the phone. iOS keeps a per-app language
    /// as `AppleLanguages` in the app's own defaults (it is what Settings > the app > Language writes),
    /// so the app's own domain is read, not the merged view `UserDefaults.standard` gives, which
    /// always has the phone's list in it.
    static var chosenCode: String? {
        guard let bundleID = Bundle.main.bundleIdentifier,
              let own = UserDefaults.standard.persistentDomain(forName: bundleID)?[storageKey] as? [String],
              let first = own.first else { return nil }
        // Written by the Transliteration Marks switch while the app followed the phone: still no choice of a language.
        if first == simpleEnglish, UserDefaults.standard.bool(forKey: simpleFollowsPhoneKey) { return nil }
        return shipped(for: [first])
    }

    /// The language the phone's own list would give the app.
    static var systemCode: String {
        if let code = shipped(for: phoneLanguages) { return code }
        // The phone's list could not be read: while the app follows the phone, the language on screen IS
        // the answer.
        return chosenCode == nil ? code : "en"
    }

    /// The phone's preferred languages, from the any-application domain. Measured inside the app on the
    /// simulator (2026-11-29), with the phone at `en-US, ar-US` and French chosen in the app:
    /// `CFPreferencesCopyAppValue(_, kCFPreferencesAnyApplication)` gave `en-US, ar-US`; `UserDefaults.standard`,
    /// `Locale.preferredLanguages` and the app's own domain gave `fr`; `CFPreferencesCopyValue` naming the
    /// user and host, and `persistentDomain(forName: globalDomain)`, gave nothing at all in the sandbox (that
    /// is what lost a choice's fallbacks and hid the Open Settings row on every phone).
    private static var phoneLanguages: [String] {
        if let global = CFPreferencesCopyAppValue("AppleLanguages" as CFString, kCFPreferencesAnyApplication) as? [String],
           !global.isEmpty {
            return global
        }
        // While the app follows the phone, its own list IS the phone's.
        return chosenCode == nil ? readerLanguages : []
    }

    /// Whether the Settings app has a Language row on this app's page. iOS offers it only while the phone
    /// itself lists more than one language (checked 2026-11-29 on iOS 26.5: `en-US` alone, no row at all;
    /// `en-US, ar-US`, "Preferred Language: Language"), so with one the door there leads nowhere.
    static var settingsOffersLanguageRow: Bool { phoneLanguages.count > 1 }

    /// `Locale.preferredLanguages` as the reader set it: the second English table stands at its head while the marks
    /// are off (`simpleEnglish`), and is no language of theirs.
    static var readerLanguages: [String] { Locale.preferredLanguages.filter { $0 != simpleEnglish } }

    /// The shipped language a list of preferences resolves to, by the system's own matching.
    private static func shipped(for preferences: [String]) -> String? {
        guard !preferences.isEmpty else { return nil }
        return Bundle.preferredLocalizations(from: shippedLocalizations, forPreferences: preferences).first
    }

    /// The languages the bundle holds. English without its marks is a second table of one of them, not a language.
    private static var shippedLocalizations: [String] {
        Bundle.main.localizations.filter { $0 != "Base" && $0 != simpleEnglish }
    }

    /// Sets the app's own language, or (nil) hands it back to the phone. It is the same value the
    /// Settings app writes, so the two agree. The interface is resolved once, as the process starts
    /// (`Bundle.main.preferredLocalizations`, and every `String(localized:)` with it), so the choice
    /// shows the next time the app opens: there is no switching a running app, and an app may not
    /// quit itself.
    static func choose(_ code: String?) {
        let list = preferences(chosen: code, phone: phoneLanguages, phoneCode: code ?? systemCode,
                               hidesMarks: LatinMarks.isHiddenChoice && shipsSimpleEnglish)
        UserDefaults.standard.set(code == nil && list != nil, forKey: simpleFollowsPhoneKey)
        UserDefaults.standard.set(list?.first == simpleEnglish, forKey: wroteSimpleEnglishKey)
        if let list {
            UserDefaults.standard.set(list, forKey: storageKey)
        } else {
            UserDefaults.standard.removeObject(forKey: storageKey)
        }
        #if DEBUG
        NSLog("AppLanguage.choose %@ -> %@", code ?? "the phone's", list?.joined(separator: ",") ?? "none")
        #endif
    }

    // MARK: English without its transliteration marks

    /// The folder of the app's second English table, the same words without their marks ("Sahih", not "Ṣaḥīḥ").
    /// `Scripts/simple_english.py` writes it into every target from the marked one, at each build.
    ///
    /// It is named for a place: English as in the United States' outlying islands, where nobody lives. App Store
    /// Connect refused `en-simple` and then `en-GS` (ITMS-90176, 2026-12-29 and 30), though South Georgia has a real
    /// country code, so a name has to be one of the older, widely listed locales. No phone opens it by accident: of
    /// iOS 27's languages only `en-UM` itself does (`testNoPhoneFallsIntoTheTable`), where `en-PN` caught British
    /// phones, `en-CX` Australian ones and `en-x-plain` every one. Dates, numbers and units stay the region's own.
    static let simpleEnglish = "en-UM"

    /// What the table was called before (4.7.0's test builds), still in `AppleLanguages` where the marks were off.
    private static let retiredSimpleEnglish: Set = ["en-simple", "en-GS"]

    /// The list `own` with the table's name of today at its head, nil when there is nothing to move.
    static func movingRetiredTable(_ own: [String]?) -> [String]? {
        guard let own, let first = own.first, retiredSimpleEnglish.contains(first) else { return nil }
        return [simpleEnglish] + own.dropFirst()
    }

    /// Moves a phone whose marks are off over to the table's name of today. It has to come before anything asks the
    /// bundle for a text, which settles this run's language: then the very first start is right already. Later it
    /// would show the marks once, and `marksPickedInSettingsApp` would take the old name for a pick of English.
    static let retiredTableMoved: Void = {
        guard let bundleID = Bundle.main.bundleIdentifier,
              let list = movingRetiredTable(UserDefaults.standard.persistentDomain(forName: bundleID)?[storageKey] as? [String])
        else { return }
        UserDefaults.standard.set(list, forKey: storageKey)
    }()

    /// Set while `AppleLanguages` names that table only for its marks, with the app still following the phone.
    private static let simpleFollowsPhoneKey = "simpleEnglishFollowsPhone"
    /// Whether that table was at the head of the list the app last wrote (`marksPickedInSettingsApp`).
    private static let wroteSimpleEnglishKey = "simpleEnglishWritten"

    static let shipsSimpleEnglish = Bundle.main.path(forResource: simpleEnglish, ofType: "lproj") != nil

    /// Whether the Transliteration Marks switch has something to change: an interface in Arabic script writes the
    /// Arabic names in their own letters.
    static var offersMarksChoice: Bool { shipsSimpleEnglish && !isArabicScript }

    /// What the app's own `AppleLanguages` has to say, nil for nothing (it follows the phone). The phone's own
    /// languages stay behind the choice, in their order, as the fallbacks.
    static func preferences(chosen: String?, phone: [String], phoneCode: String, hidesMarks: Bool) -> [String]? {
        func base(_ tag: String) -> String { tag.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? tag }
        let own = chosen.map { code in [code] + phone.filter { base($0) != base(code) } }
        guard hidesMarks, base(chosen ?? phoneCode) == "en" else { return own }
        return [simpleEnglish] + (own ?? phone)
    }

    /// The Settings app lists the second table on this app's Language page, beside "English" and under its place's
    /// name, on a phone with more than one language. A pick made there is the same wish as the Transliteration Marks switch, so the
    /// switch takes it over. Once, as the app starts and before anything reads the switch; not in an extension or on
    /// the Watch, whose own list may simply not have caught up with the switch yet.
    static let marksPickedInSettingsApp: Void = {
        #if os(iOS)
        retiredTableMoved
        guard shipsSimpleEnglish, Bundle.main.bundlePath.hasSuffix(".app"), let bundleID = Bundle.main.bundleIdentifier else { return }
        let own = UserDefaults.standard.persistentDomain(forName: bundleID)?[storageKey] as? [String]
        guard let hides = marksHidden(byPick: own, code: chosenCode ?? systemCode, hidden: LatinMarks.isHiddenChoice,
                                      wroteSimple: UserDefaults.standard.bool(forKey: wroteSimpleEnglishKey)) else { return }
        UserDefaults(suiteName: AppIdentifiers.appGroupSuiteName)?.set(hides, forKey: LatinMarks.storageKey)
        UserDefaults.standard.set(hides, forKey: wroteSimpleEnglishKey)
        #endif
    }()

    /// What a pick on the Settings app's page says about the marks, nil when it says nothing: `own` is the app's list
    /// as it stands, `code` the language that gives, `wroteSimple` whether the app left the second table at its head.
    static func marksHidden(byPick own: [String]?, code: String, hidden: Bool, wroteSimple: Bool) -> Bool? {
        let picked = own?.first == simpleEnglish
        if picked { return hidden ? nil : true }
        return hidden && wroteSimple && code == "en" ? false : nil
    }

    /// Brings `AppleLanguages` in line with the Transliteration Marks switch, for the next time this process
    /// starts: when the switch is flipped, and at every launch, for a choice that arrived another way (iCloud, the
    /// Watch, a reset). An extension and the Watch app each keep their own.
    static func applyMarksChoice() {
        retiredTableMoved
        guard shipsSimpleEnglish, let bundleID = Bundle.main.bundleIdentifier else { return }
        let own = UserDefaults.standard.persistentDomain(forName: bundleID)?[storageKey] as? [String]
        let chosen = chosenCode
        let wanted = preferences(chosen: chosen, phone: phoneLanguages, phoneCode: systemCode,
                                 hidesMarks: LatinMarks.isHiddenChoice)
        guard (own?.first == simpleEnglish) != (wanted?.first == simpleEnglish) else { return }
        choose(chosen)
    }

    /// The Islam tab's articles have no translation yet: in Arabic they read English, laid out left to right
    /// (`ArticleLanguage`), and the few labels inside them whose key a translated screen shares ("Read the
    /// hadith") keep English with them rather than mixing. Everything else on that tab is translated.
    static var pinsArticlesEnglish: Bool { !code.hasPrefix("en") }

    /// Interface text inside an article: the English as written while the articles stay English, even where a
    /// translated screen shares the key, and the translation once the articles are translated.
    static func article(_ english: String) -> String {
        pinsArticlesEnglish ? english : english.localizedDisplay
    }

    /// The zero of the locale's digits when they are not the Western ones (U+0660 for Arabic-Indic), the
    /// digits every number Foundation and SwiftUI format is written in. Cached per locale.
    static var localeZero: UInt32? {
        let identifier = Locale.current.identifier
        zeroLock.lock()
        defer { zeroLock.unlock() }
        if let cached = zeroCache, cached.locale == identifier { return cached.zero }
        let formatter = NumberFormatter()
        formatter.locale = Locale.current
        let scalar = formatter.string(from: 0)?.unicodeScalars.first { $0.properties.numericType == .decimal }
        let zero = scalar.flatMap { $0.value == 0x30 ? nil : $0.value }
        zeroCache = (identifier, zero)
        return zero
    }

    private static let zeroLock = NSLock()
    private static var zeroCache: (locale: String, zero: UInt32?)?
}

// MARK: - Transliteration marks

/// The marks on the app's English transliteration (ḥ ṣ ḍ ṭ ẓ ʿ ʾ ā ī ū), and the reader's switch that takes them
/// off (Settings > Tashkeel and Marks; Abu, 2026-12-24). On by default.
///
/// The interface's own text comes without them from a second table (`AppLanguage.simpleEnglish`), which iOS picks
/// as the app starts, so everything else follows from the next start too (`hidden`): the articles, which are
/// written in the code, and the data packs, both through the `Text` initializers at the foot of this file. Search
/// never needed them (`foldingLatinDiacritics`). A prayer's name has a switch of its own (`prayerNameMarks`).
///
/// A mark stays where it is all that tells two letters or words apart, or the text would say something false:
///   * a letter on its own, being explained ("ṣ is a heavy s", "a long ā"), though not the article: "ṣ-ṣalāh"
///   * the names of the five letters whose dot is the letter: ḥāʾ is "ḥa" beside hāʾ's "ha"
///   * two words of one text that would come out the same: "māliki, or maliki in the others". A whole line of
///     transliteration (an ayah, a dua) tells nothing apart, and keeps no mark
/// and in a lesson the pronunciation written beside a word (`Text(marked:)`).
///
/// `Scripts/simple_english.py` follows the same rules, and `LatinMarksTests` holds the two together.
enum LatinMarks {
    static let storageKey = "hideTransliterationMarks"

    /// The switch as it is set now, which shows the next time the app opens.
    static var isHiddenChoice: Bool {
        UserDefaults(suiteName: AppIdentifiers.appGroupSuiteName)?.bool(forKey: storageKey) ?? false
    }

    /// Whether this run of the app leaves the marks off. Read once, as the interface's own table is.
    static let hidden: Bool = {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-plainTransliteration") { return true }
        #endif
        AppLanguage.marksPickedInSettingsApp
        return isHiddenChoice
    }()

    /// `text` without its marks, whatever the switch says.
    static func plain(_ text: String) -> String {
        guard let units = replacements(in: text) else { return text }
        var out = String.UnicodeScalarView()
        for case let unit? in units { out.append(unit) }
        return String(out)
    }

    static func plain(_ text: AttributedString) -> AttributedString {
        guard let units = replacements(in: String(text.characters)) else { return text }
        var out = AttributedString()
        var at = 0
        for run in text.runs {
            let count = text.unicodeScalars[run.range].count
            var piece = String.UnicodeScalarView()
            for case let unit? in units[at..<min(at + count, units.count)] { piece.append(unit) }
            out.append(AttributedString(String(piece), attributes: run.attributes))
            at += count
        }
        return out
    }

    static func plain(_ text: NSAttributedString) -> NSAttributedString {
        guard let units = replacements(in: text.string) else { return text }
        let out = NSMutableAttributedString(attributedString: text)
        let scalars = Array(text.string.unicodeScalars)
        var end = out.length
        for index in scalars.indices.reversed() {
            let width = scalars[index].utf16.count
            end -= width
            guard units[index] != scalars[index] else { continue }
            out.replaceCharacters(in: NSRange(location: end, length: width), with: units[index].map(String.init) ?? "")
        }
        return out
    }

    /// Where `ranges` of `text` (counted in UTF-16, as an `NSString` is) fall in `text.shownMarks`: ʿ and ʾ take no
    /// room once they are gone.
    static func shown(_ ranges: [NSRange], of text: String) -> [NSRange] {
        hidden ? plain(ranges, of: text) : ranges
    }

    static func plain(_ ranges: [NSRange], of text: String) -> [NSRange] {
        guard !ranges.isEmpty, let units = replacements(in: text) else { return ranges }
        var places = [0]
        for (scalar, unit) in zip(text.unicodeScalars, units) {
            let start = places[places.count - 1], width = unit?.utf16.count ?? 0
            for step in 1...scalar.utf16.count { places.append(start + min(step, width)) }
        }
        func place(_ index: Int) -> Int { places[max(0, min(index, places.count - 1))] }
        return ranges.map { NSRange(location: place($0.location), length: place(NSMaxRange($0)) - place($0.location)) }
    }

    /// Each scalar of `text` as it is to be drawn, nil for one that goes; nil when the text has nothing to change.
    /// It runs as a text is drawn, so words are compared by number (`wordKey`) and never copied out.
    private static func replacements(in text: String) -> [Unicode.Scalar?]? {
        guard mayHoldMarks(text) else { return nil }
        let scalars = Array(text.unicodeScalars)
        var words: [(range: Range<Int>, marked: Bool)] = []
        var longCount = 0, markedCount = 0
        var start: Int?, marked = false, anyMarked = false
        func close(at end: Int) {
            guard let from = start else { return }
            words.append((from..<end, marked))
            if end - from > 1 {
                longCount += 1
                if marked { markedCount += 1 }
            }
            anyMarked = anyMarked || marked
            start = nil
        }
        for (index, scalar) in scalars.enumerated() {
            if isWord(scalar.value) {
                if start == nil { start = index; marked = false }
                if plainLetter(scalar.value) != nil { marked = true }
            } else {
                close(at: index)
            }
        }
        close(at: scalars.count)
        guard anyMarked else { return nil }

        // A line of Arabic in English letters (a dua), not a sentence with a few such words: more than a third of its
        // words are marked, so nothing in it is being told apart. An ayah's has no punctuation past its number either.
        let isLine = longCount > 3 && 3 * markedCount > longCount
        let isAyah = isLine && isUnpunctuated(scalars)
        // The surah's own name, and its first letter.
        let namesSurah = words.count == 1 || isAyah && 2 * markedCount >= longCount

        // The words that would be told apart by nothing once their marks are gone.
        var first: [UInt64: UInt64] = [:]
        var clashes = Set<UInt64>()
        if words.count > 1, !isLine {
            for word in words where word.range.count > 1 {
                let letters = scalars[word.range]
                let plain = wordKey(letters, plain: true)
                guard plain.length > 1, !sharedWithEnglish.contains(plain.key) else { continue }
                let written = word.marked ? wordKey(letters, plain: false).key : plain.key
                guard !dottedLetterNames.contains(written) else { continue }
                if let other = first[plain.key], other != written { clashes.insert(plain.key) } else { first[plain.key] = written }
            }
        }

        var out = scalars.map(Optional.some)
        for word in words where word.marked {
            if word.range.count == 1, !isAyah, !isArticle(at: word.range.lowerBound, in: scalars) { continue }
            let letters = scalars[word.range]
            let written = wordKey(letters, plain: false).key
            let isLetterName = dottedLetterNames.contains(written) && !(written == saad && namesSurah)
            if !isLetterName, !clashes.isEmpty, clashes.contains(wordKey(letters, plain: true).key) { continue }
            for index in word.range {
                let value = scalars[index].value
                guard let plain = plainLetter(value) else { continue }
                if isLetterName, isDottedConsonant(value) { continue }
                out[index] = plain == 0 ? nil : Unicode.Scalar(plain)
            }
        }
        return out
    }

    /// A word as a number (FNV-1a), whatever its capitals, with its marks or without them, and how many letters it has.
    private static func wordKey<Letters: Sequence>(_ letters: Letters, plain: Bool) -> (key: UInt64, length: Int)
    where Letters.Element == Unicode.Scalar {
        var key: UInt64 = 0xCBF2_9CE4_8422_2325
        var length = 0
        func add(_ value: UInt32) { key = (key ^ UInt64(value)) &* 0x100_0000_01B3 }
        for letter in letters {
            var value = letter.value
            if plain, let bare = plainLetter(value) {
                if bare == 0 { continue }
                value = bare
            }
            length += 1
            if value < 0x80 || plainLetter(value) != nil {
                add(lowercased(value))
            } else {
                for lower in letter.properties.lowercaseMapping.unicodeScalars { add(lower.value) }
            }
        }
        return (key, length)
    }

    /// Whether the letter at `index` is the article as it is said, part of the word after it: "ṣ-ṣalāh". A letter of
    /// a root is not: "ḍ-r-b".
    private static func isArticle(at index: Int, in scalars: [Unicode.Scalar]) -> Bool {
        let value = scalars[index].value
        guard isDottedConsonant(value), value != 0x1E25, value != 0x1E24, index + 4 < scalars.count,
              scalars[index + 1] == "-" else { return false }
        return scalars[(index + 2)...(index + 4)].allSatisfy { isWord($0.value) }
    }

    /// Words, spaces and hyphens alone, after a number at most: "2. Dhālika l-kitābu lā rayba".
    private static func isUnpunctuated(_ scalars: [Unicode.Scalar]) -> Bool {
        scalars.drop { ("0"..."9").contains($0) || $0 == ":" || $0 == "." || $0 == " " }
            .allSatisfy { isWord($0.value) || $0 == " " || $0 == "-" }
    }

    /// A quick no for nearly every text: the first bytes these letters can have in UTF-8, of which Arabic script
    /// has none.
    private static func mayHoldMarks(_ text: String) -> Bool {
        var text = text
        return text.withUTF8 { bytes in bytes.contains { $0 == 0xC4 || $0 == 0xC5 || $0 == 0xCA || $0 == 0xE1 } }
    }

    private static func isWord(_ value: UInt32) -> Bool {
        switch value {
        case 0x41...0x5A, 0x61...0x7A, 0xC0...0x24F, 0x2BE, 0x2BF, 0x300...0x36F, 0x1E00...0x1EFF: return true
        default: return false
        }
    }

    /// The plain letter a marked one becomes, 0 for ʿ and ʾ, which become nothing, and nil for any other letter.
    private static func plainLetter(_ value: UInt32) -> UInt32? {
        switch value {
        case 0x2BE, 0x2BF: return 0                    // ʾ ʿ
        case 0x101: return 0x61                        // ā
        case 0x12B: return 0x69                        // ī
        case 0x16B: return 0x75                        // ū
        case 0x100: return 0x41                        // Ā
        case 0x12A: return 0x49                        // Ī
        case 0x16A: return 0x55                        // Ū
        case 0x1E25: return 0x68                       // ḥ
        case 0x1E63: return 0x73                       // ṣ
        case 0x1E0D: return 0x64                       // ḍ
        case 0x1E6D: return 0x74                       // ṭ
        case 0x1E93: return 0x7A                       // ẓ
        case 0x1E24: return 0x48                       // Ḥ
        case 0x1E62: return 0x53                       // Ṣ
        case 0x1E0C: return 0x44                       // Ḍ
        case 0x1E6C: return 0x54                       // Ṭ
        case 0x1E92: return 0x5A                       // Ẓ
        default: return nil
        }
    }

    /// ḥ ṣ ḍ ṭ ẓ and their capitals.
    private static func isDottedConsonant(_ value: UInt32) -> Bool { value > 0x1E00 && plainLetter(value) != nil }

    /// The small letter of an ASCII one or a marked one, whose capital comes right before it.
    private static func lowercased(_ value: UInt32) -> UInt32 {
        switch value {
        case 0x41...0x5A: return value + 0x20
        case 0x100, 0x12A, 0x16A, 0x1E24, 0x1E62, 0x1E0C, 0x1E6C, 0x1E92: return value + 1
        default: return value
        }
    }

    private static func keys(_ words: [String]) -> Set<UInt64> { Set(words.map { wordKey($0.unicodeScalars, plain: false).key }) }

    private static let dottedLetterNames = keys(["ḥāʾ", "ṣād", "ḍād", "ṭāʾ", "ẓāʾ", "ḥāʾs", "ṣāds", "ḍāds", "ṭāʾs", "ẓāʾs"])
    private static let saad = wordKey("ṣād".unicodeScalars, plain: false).key
    /// Everyday words an Arabic one may come out as ("Saʿīd said"): the reader is not misled, so the marks go.
    private static let sharedWithEnglish = keys([
        "as", "at", "an", "in", "is", "al", "ad", "said", "arab", "quran", "muhammad", "adam", "islam", "allah", "sahih",
        "surah", "surahs",
    ])
}

extension String {
    /// This text as the reader has the transliteration marks: as written, or without them; its open tanweens as every
    /// face knows them (`QuranSigns`). For text a `Text` does not draw (a text view, an image, a notification).
    /// DISPLAY only: never store, compare or key on it.
    var shownMarks: String {
        QuranSigns.standard(LatinMarks.hidden ? LatinMarks.plain(self) : self, asRead: Settings.shared.quranUsesSystemArabicFont)
    }

    /// `shownMarks` for text that leaves the app (the pasteboard, a share, a notification), where the system's face
    /// draws the Quran too.
    var sentText: String { QuranSigns.standard(shownMarks, asRead: true) }
}

extension NSAttributedString {
    /// `String.shownMarks`, with every attribute kept.
    var shownMarks: NSAttributedString {
        QuranSigns.standard(LatinMarks.hidden ? LatinMarks.plain(self) : self, asRead: Settings.shared.quranUsesSystemArabicFont)
    }
}

// The app's own `Text(_:)`, in place of SwiftUI's for every call in this module: Swift prefers a declaration of the
// module's own to an imported one of the same signature. So a text drawn from the code or from a data pack follows
// the Transliteration Marks switch on every screen, and the next screen written will too, and an open tanween is the
// one the system's face knows (`QuranSigns`; a styled text only where that face draws the Quran, since every other
// face reads both and the copy costs more). Text from the interface's
// table (`Text("...")`) comes without its marks already, and is left to SwiftUI.
//
// `@_disfavoredOverload` as SwiftUI has it on the same initializers: without it a literal would be taken for a
// `String` or an `AttributedString`, and drop out of the catalog. For the same reason nothing here touches
// `LocalizedStringKey`: an interpolation of the module's own makes the compiler skip the whole key when it collects
// the catalog's. A name filled into such a text passes through `shownMarks` where it is written.
extension Text {
    @_disfavoredOverload
    init<S: StringProtocol>(_ content: S) {
        self = Text.SwiftUI::init(verbatim: String(content).shownMarks)
    }

    init(verbatim content: String) {
        self = Text.SwiftUI::init(verbatim: content.shownMarks)
    }

    @_disfavoredOverload
    init(_ content: AttributedString) {
        let shown = LatinMarks.hidden ? LatinMarks.plain(content) : content
        self = Text.SwiftUI::init(Settings.shared.drawsArabicInSystemFace
                                    ? QuranSigns.standard(shown, asRead: Settings.shared.quranUsesSystemArabicFont) : shown)
    }

    /// A pronunciation that is the lesson ("māliki" beside "maliki"): it keeps its marks whatever the switch says.
    init(marked content: String) {
        self = Text.SwiftUI::init(verbatim: content)
    }
}

extension Label where Title == Text, Icon == Image {
    @_disfavoredOverload
    init(_ title: String, systemImage name: String) {
        self.init { Text(title) } icon: { Image(systemName: name) }
    }
}

extension Button where Label == Text {
    @_disfavoredOverload
    init(_ title: String, action: @escaping () -> Void) {
        self.init(action: action) { Text(title) }
    }

    @_disfavoredOverload
    init(_ title: String, role: ButtonRole?, action: @escaping () -> Void) {
        self.init(role: role, action: action) { Text(title) }
    }
}

extension View {
    @_disfavoredOverload
    func navigationTitle(_ title: String) -> some View {
        navigationTitle(Text(title))
    }
}

#if os(watchOS)
/// The Watch's translated data text (the tajweed course and the like), English to the reader's language. As
/// ordinary strings tables it was 15 MB of a watch app that may not pass 75 MB, so `Scripts/trim_strings.py`
/// ships it compressed, one file in each language's folder, and only `localizedDisplay` reads it. Empty in
/// English and in the complication, which ships no data.
private enum DataStrings {
    static let translations: [String: String] = {
        guard let url = Bundle.main.url(forResource: "DataStrings", withExtension: "deflate"),
              let packed = try? Data(contentsOf: url),
              let json = try? (packed as NSData).decompressed(using: .zlib) as Data,
              let table = try? JSONDecoder().decode([String: String].self, from: json)
        else { return [:] }
        return table
    }()
}
#endif

extension String {
    /// Whether its first letter belongs to a script written from right to left (Arabic, Thaana, N'Ko).
    var readsRightToLeft: Bool {
        guard let first = unicodeScalars.first(where: \.properties.isAlphabetic)?.value else { return false }
        return (0x0590...0x08FF).contains(first) || (0xFB1D...0xFDFF).contains(first) || (0xFE70...0xFEFF).contains(first)
    }
}

extension View {
    /// English CONTENT (a translation of the Quran, a transliteration, a hadith's English) keeps its own
    /// left-to-right direction inside the Arabic interface, the way a browser resolves dir="auto": pushed to
    /// the right edge by an Arabic layout it reads as a layout bug, not as English. Put it on the text (or a
    /// stack of text only), never on a row whose chrome should follow the interface.
    func leftToRightContent() -> some View {
        environment(\.layoutDirection, .leftToRight)
    }

    /// The same for content that may be in any language (an ayah in the translation its reader chose): its own
    /// direction, read from its first letter, whatever the interface's. `applies: false` leaves the
    /// interface's alone.
    func contentDirection(of text: String, applies: Bool = true) -> some View {
        transformEnvironment(\.layoutDirection) { direction in
            if applies { direction = text.readsRightToLeft ? .rightToLeft : .leftToRight }
        }
    }

    /// An Islam-tab ARTICLE screen while the articles are still English (`AppLanguage.pinsArticlesEnglish`): in
    /// a right-to-left interface the whole page reads left to right, as it does in English, rather than
    /// English paragraphs pushed against the right edge. Put it on the screen's List (or its root), BELOW the
    /// NavigationStack: the navigation bar keeps the interface's direction, and the sheets and screens the
    /// article opens get it back on their own. Never on a tab root or a NavigationStack: a pin there drew
    /// Lists mirrored, letters backwards (2026-10-24). A no-op in English.
    func englishArticle() -> some View {
        leftToRightContent(AppLanguage.pinsArticlesEnglish)
            // So the page's opening card can say so (`EnglishOnlyNotice`, in every language but English).
            .environment(\.isEnglishArticle, true)
    }

    /// `leftToRightContent()` only while `isEnglish`: for a view that shows English or Arabic content by a
    /// setting or by what the data holds (a hadith in Arabic-only mode, an Arabic tafsir). Arabic content
    /// keeps the direction it inherits, and the view's structure is the same either way.
    func leftToRightContent(_ isEnglish: Bool) -> some View {
        modifier(LeftToRightContentModifier(isEnglish: isEnglish))
    }
}

/// Set by `englishArticle()`: the screen is one of the articles that stay English in every interface
/// language. `ResourceHero` reads it to put "Available in English only" at the top of the page.
private struct IsEnglishArticleKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var isEnglishArticle: Bool {
        get { self[IsEnglishArticleKey.self] }
        set { self[IsEnglishArticleKey.self] = newValue }
    }
}

private struct LeftToRightContentModifier: ViewModifier {
    let isEnglish: Bool
    @Environment(\.layoutDirection) private var inherited

    func body(content: Content) -> some View {
        content.environment(\.layoutDirection, isEnglish ? .leftToRight : inherited)
    }
}

/// Separators for text joined in CODE rather than through a catalog key, in the interface's punctuation:
/// the catalog writes the middle dot as a bullet in Arabic, and a line built outside it should match.
enum JoinSeparator {
    /// " · ", or " • " in Arabic.
    static var dot: String { AppLanguage.isArabicScript ? " • " : " · " }
}
