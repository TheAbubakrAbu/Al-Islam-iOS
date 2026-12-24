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
        return translated == self ? self : translated.localizedDigits
    }

    /// This data string in the app's English, whatever the interface's language: an Arabic term with its
    /// marks ("Sahih al-Bukhari" gives "Ṣaḥīḥ al-Bukhārī"), or itself when the English has nothing to add. For
    /// a line that is English in every language: a citation, a shared text. DISPLAY only, like
    /// `localizedDisplay`.
    var englishDisplay: String {
        AppLanguage.englishBundle?.localizedString(forKey: self, value: self, table: nil) ?? self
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
    static var code: String { Bundle.main.preferredLocalizations.first ?? "en" }

    static var isArabic: Bool { code.hasPrefix("ar") }

    /// en.lproj as a bundle of its own. Its table holds only the keys whose English differs from the key.
    fileprivate static let englishBundle: Bundle? = Bundle.main.path(forResource: "en", ofType: "lproj").flatMap(Bundle.init(path:))

    static var isUrdu: Bool { code.hasPrefix("ur") }

    /// The interface is English. Indonesian, Malay, Turkish (since 2026-11-19), French, Bangla, Russian, Hindi,
    /// German, Spanish, Malayalam, Tamil and Dutch (2026-11-20) read left to right like English, so they take the English layout everywhere
    /// `isArabicScript` branches; this is for
    /// what only English may do: write a date or a list in its own fixed English form ("Jumada I 13, 1448 AH",
    /// "a, b and c") instead of the locale's.
    static var isEnglish: Bool { code.hasPrefix("en") }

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
    static var isArabicScript: Bool { isArabic || isUrdu }

    /// Letter spacing for a small tracked caption ("AFTER NOON SAKINAH", "NEXT"): none in a script whose letters
    /// join (Arabic, Urdu) or hang from one headline stroke (Hindi, Bangla), where spacing pulls every word
    /// apart into loose letters (seen 2026-11-20 on the letter-family banner in all four), nor in Malayalam and
    /// Tamil, whose vowel signs and conjuncts are shaped as one cluster with their consonant. Every `.tracking`
    /// and `.kerning` in the app goes through it.
    static func letterSpacing(_ points: CGFloat) -> CGFloat { spacesLetters ? points : 0 }

    /// The interface script reads well with extra letter spacing (Latin, Cyrillic).
    static var spacesLetters: Bool { !(isArabicScript || ["hi", "bn", "ml", "ta"].contains(where: code.hasPrefix)) }

    /// The interface reads right to left. UIKit then lays out paging scroll views from the right on its own.
    /// A list, not `Locale.characterDirection(forLanguage:)`: that is deprecated on the iOS 16 floor, and its
    /// replacement does not exist on the companion apps' iOS 15.
    static var isRightToLeft: Bool {
        let base = code.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? code
        return rightToLeftLanguages.contains(base)
    }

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
        let shipped = Bundle.main.localizations.filter { $0 != "Base" }
        let order = ["en", "ar", "ur", "id", "ms", "tr", "fr", "bn", "ru", "hi", "de", "es", "ml", "ta", "nl"]
        return (order.filter(shipped.contains) + shipped.filter { !order.contains($0) }.sorted()).map(Choice.init)
    }

    /// The language chosen for THIS app, nil while it follows the phone. iOS keeps a per-app language
    /// as `AppleLanguages` in the app's own defaults (it is what Settings > the app > Language writes),
    /// so the app's own domain is read, not the merged view `UserDefaults.standard` gives, which
    /// always has the phone's list in it.
    static var chosenCode: String? {
        guard let bundleID = Bundle.main.bundleIdentifier,
              let own = UserDefaults.standard.persistentDomain(forName: bundleID)?["AppleLanguages"] as? [String],
              let first = own.first else { return nil }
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
        return chosenCode == nil ? Locale.preferredLanguages : []
    }

    /// Whether the Settings app has a Language row on this app's page. iOS offers it only while the phone
    /// itself lists more than one language (checked 2026-11-29 on iOS 26.5: `en-US` alone, no row at all;
    /// `en-US, ar-US`, "Preferred Language: Language"), so with one the door there leads nowhere.
    static var settingsOffersLanguageRow: Bool { phoneLanguages.count > 1 }

    /// The shipped language a list of preferences resolves to, by the system's own matching.
    private static func shipped(for preferences: [String]) -> String? {
        guard !preferences.isEmpty else { return nil }
        let shipped = Bundle.main.localizations.filter { $0 != "Base" }
        return Bundle.preferredLocalizations(from: shipped, forPreferences: preferences).first
    }

    /// Sets the app's own language, or (nil) hands it back to the phone. It is the same value the
    /// Settings app writes, so the two agree. The interface is resolved once, as the process starts
    /// (`Bundle.main.preferredLocalizations`, and every `String(localized:)` with it), so the choice
    /// shows the next time the app opens: there is no switching a running app, and an app may not
    /// quit itself.
    static func choose(_ code: String?) {
        guard let code else {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
            return
        }
        // The phone's own languages stay behind the choice, in their order, as the fallbacks.
        func base(_ tag: String) -> String { tag.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? tag }
        let rest = phoneLanguages.filter { base($0) != base(code) }
        UserDefaults.standard.set([code] + rest, forKey: "AppleLanguages")
        #if DEBUG
        NSLog("AppLanguage.choose %@ -> %@", code, ([code] + rest).joined(separator: ","))
        #endif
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
