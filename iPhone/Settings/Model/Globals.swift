import SwiftUI
import Combine
#if canImport(UIKit)
import UIKit
#endif
import CoreText
#if os(watchOS)
import WatchKit
#endif

#if os(watchOS)
/// The 40 mm face (162 pt wide) truncates what every other watch fits: "Shurooq" in a prayer tile,
/// a surah's Arabic name beside its transliteration, "Remembrances" beside its icon (2026-09-06 watch
/// pass). Rows and tiles that stack or slim down for it key off this one number; the 41 mm (176 pt)
/// and up keep the wide layouts.
enum WatchScreen {
    static let isNarrow: Bool = WKInterfaceDevice.current().screenBounds.width < 170

    /// The least height of a List row, for every watch list (`ConditionalListStyle`).
    static let minRowHeight: CGFloat = 36

    /// A row's symbol chip. The phone's 29 pt took a fifth of the row's width from its words.
    static let chipSize: CGFloat = isNarrow ? 20 : 22

    /// Between a row's chip and its words.
    static let chipGap: CGFloat = isNarrow ? 6 : 8

    /// The reader's text on the wrist against the phone's sizes, which sync here as they are: 28 pt
    /// Arabic left three words to a line. The sizes set on the phone still lead; the wrist draws
    /// them a step smaller, the Arabic more than the translation, whose 17 pt starts lower.
    static let arabicScale: CGFloat = 0.8
    static let englishScale: CGFloat = 0.86
}
#endif

/// A size that differs on the wrist, at the spot that uses it: `WatchMetric.pick(8, watch: 6)`.
enum WatchMetric {
    @inline(__always)
    static func pick<T>(_ phone: T, watch: T) -> T {
        #if os(watchOS)
        return watch
        #else
        return phone
        #endif
    }
}

extension Font {
    /// What a page's sentences are set in: the body size, and on the wrist the size of a row's name,
    /// where the body size is seventeen points across a face that holds five words of it.
    static let prose: Font = WatchMetric.pick(Font.body, watch: Font.caption2)
}

// MARK: - User data that no longer decodes

/// The rule for a store of the reader's own data (a journal, a transcript, bookmarks) whose saved
/// form no longer decodes: never let the next save overwrite it. A decode failure used to leave the
/// store empty, and the first edit then wrote the empty store over the reader's file. Now the bytes
/// are kept aside ("<name>.corrupt-<time>" beside a file, "<key>.corrupt" for a defaults blob) and
/// the failure is logged, so the store can start fresh without destroying anything.
enum UserDataRescue {
    private static func stamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: Date())
    }

    /// Moves a file that failed to decode aside. Returns false only when the move itself failed, in
    /// which case the caller must not save over `url` this session.
    @discardableResult
    static func quarantine(file url: URL, error: Error?) -> Bool {
        let target = url.deletingLastPathComponent().appendingPathComponent(url.lastPathComponent + ".corrupt-" + stamp())
        do {
            try FileManager.default.moveItem(at: url, to: target)
            NSLog("USER DATA %@ did not decode (%@); kept as %@", url.lastPathComponent, String(describing: error), target.lastPathComponent)
            return true
        } catch let moveError {
            NSLog("USER DATA %@ did not decode (%@) and could not be moved aside (%@)", url.lastPathComponent, String(describing: error), String(describing: moveError))
            return false
        }
    }

    /// What a rescued defaults blob's key ends in. Device-only (never backed up, spared by a
    /// keep-content reset like the content it rescues): `Settings.isResetSpared`, `CloudManifest`.
    static let rescueSuffix = ".corrupt"

    /// Copies a defaults blob that failed to decode to "<key>.corrupt" (once: an earlier rescue is
    /// never overwritten by a later one), so the store can be rewritten without losing it.
    /// The write waits for the next main-queue turn: the stores decode inside getters that view
    /// bodies read, and a body must never write defaults. That turn still comes long before any edit
    /// could save over the original key.
    static func quarantine(defaultsKey key: String, data: Data, in defaults: UserDefaults = .standard, error: Error?) {
        let rescueKey = key + rescueSuffix
        NSLog("USER DATA defaults %@ did not decode (%@); %d bytes kept under %@", key, String(describing: error), data.count, rescueKey)
        DispatchQueue.main.async {
            if defaults.data(forKey: rescueKey) == nil { defaults.set(data, forKey: rescueKey) }
        }
    }

    /// One element of a stored list that decodes to nil instead of failing the whole list.
    struct Lossy<Value: Decodable>: Decodable {
        let value: Value?
        init(from decoder: Decoder) throws { value = try? Value(from: decoder) }
    }

    /// A defaults blob decoded, or nil. Empty data (the unset default) is nil without complaint; a
    /// blob that fails is kept under "<key>.corrupt" before nil comes back.
    static func decode<T: Decodable>(_ type: T.Type, from data: Data, key: String,
                                     decoder: JSONDecoder = JSONDecoder(), defaults: UserDefaults = .standard) -> T? {
        guard !data.isEmpty else { return nil }
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            quarantine(defaultsKey: key, data: data, in: defaults, error: error)
            return nil
        }
    }

    /// A defaults list decoded entry by entry: an entry this build cannot read is dropped (the blob
    /// kept under "<key>.corrupt" first) instead of failing, and emptying, the whole list.
    static func decodeList<T: Decodable>(_ type: T.Type, from data: Data, key: String,
                                         decoder: JSONDecoder = JSONDecoder(), defaults: UserDefaults = .standard) -> [T]? {
        guard !data.isEmpty else { return nil }
        do {
            let items = try decoder.decode([Lossy<T>].self, from: data)
            let values = items.compactMap(\.value)
            if values.count < items.count {
                quarantine(defaultsKey: key, data: data, in: defaults, error: nil)
                NSLog("USER DATA defaults %@: %d of %d entries unreadable", key, items.count - values.count, items.count)
            }
            return values
        } catch {
            quarantine(defaultsKey: key, data: data, in: defaults, error: error)
            return nil
        }
    }

    /// A file of the reader's own entries decoded entry by entry; nil when there is no file. A file
    /// that does not decode at all is moved aside; one that loses entries is copied aside first.
    static func loadList<T: Decodable>(_ type: T.Type, file url: URL, decoder: JSONDecoder = JSONDecoder()) -> [T]? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        do {
            let items = try decoder.decode([Lossy<T>].self, from: data)
            let values = items.compactMap(\.value)
            if values.count < items.count {
                let copy = url.deletingLastPathComponent().appendingPathComponent(url.lastPathComponent + ".corrupt-" + stamp())
                try? data.write(to: copy, options: .atomic)
                NSLog("USER DATA %@: %d of %d entries unreadable; the file was copied to %@",
                      url.lastPathComponent, items.count - values.count, items.count, copy.lastPathComponent)
            }
            return values
        } catch {
            quarantine(file: url, error: error)
            return nil
        }
    }
}

// MARK: - Typed amounts

/// A money or quantity amount as a person types it, on any keyboard: Western, Arabic-Indic or
/// Persian digits, the Arabic decimal and thousands marks (U+066B, U+066C), and either convention
/// for the two separators. The calculators kept "any numeric character" and then handed Arabic-Indic
/// digits to `Double(_:)`, which read them as nothing (every field 0), and a pasted "1.234,56" came
/// out as 1.23456, a zakah a thousand times too low (Quality Guide A11).
enum TypedAmount {
    private static let localeFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = .autoupdatingCurrent
        return formatter
    }()
    private static let lock = NSLock()

    /// The largest amount a field is read as: a thousand million million, past any sum of money in any
    /// currency. A longer run of digits (an account number pasted into Cash) made totals too large for a
    /// whole number, or no number at all, and the charts that draw them stopped the app, again on every
    /// opening since the field is remembered (2026-12-25).
    static let largest = 1e15

    static func parse(_ text: String) -> Double {
        let value = unbounded(text)
        return value.isFinite ? min(value, largest) : largest
    }

    private static func unbounded(_ text: String) -> Double {
        var plain = text.normalizingArabicIndicDigitsToWestern
        // The Arabic marks say which they are, so neither is left to a guess: the thousands mark goes, and
        // with the decimal mark there, any other separator is grouping too.
        let hasArabicDecimal = plain.contains("\u{066B}")
        plain = plain.replacingOccurrences(of: "\u{066C}", with: "")
        if hasArabicDecimal { plain.removeAll { $0 == "," || $0 == "." || $0 == "\u{060C}" } }
        plain = plain.replacingOccurrences(of: "\u{066B}", with: ".")
        plain = plain.replacingOccurrences(of: "\u{060C}", with: ",")      // Arabic comma
        let cleaned = String(plain.unicodeScalars.filter {
            ("0"..."9").contains($0) || $0 == "." || $0 == ","
        }.map(Character.init))
        guard cleaned.contains(where: \.isNumber) else { return 0 }

        // An Arabic decimal mark was typed: what is left is digits and one point.
        if hasArabicDecimal { return Double(cleaned) ?? 0 }

        // The device's own convention first (a German "1.234,56", an American "1,234.56"). Not where that
        // convention is the Arabic marks: neither "," nor "." is its separator, so the formatter stopped at
        // one ("12,000" came out as 12 on a phone set to Saudi Arabia, Egypt or Iran).
        lock.lock()
        let usesArabicMarks = localeFormatter.decimalSeparator == "\u{066B}"
        let localized = usesArabicMarks ? nil : localeFormatter.number(from: cleaned)?.doubleValue
        lock.unlock()
        if let localized, localized.isFinite { return localized }

        // Otherwise the LAST separator is the decimal one when both appear; a lone comma is decimal
        // only before one or two digits ("1,5"), a lone repeated separator is grouping ("1.000.000").
        let dots = cleaned.filter { $0 == "." }.count
        let commas = cleaned.filter { $0 == "," }.count
        var normalized = cleaned
        if dots > 0, commas > 0 {
            let decimal: Character = cleaned.lastIndex(of: ".")! > cleaned.lastIndex(of: ",")! ? "." : ","
            let grouping: Character = decimal == "." ? "," : "."
            normalized = cleaned.replacingOccurrences(of: String(grouping), with: "")
                .replacingOccurrences(of: String(decimal), with: ".")
        } else if commas > 0 {
            let tail = cleaned.split(separator: ",", omittingEmptySubsequences: false).last ?? ""
            normalized = commas == 1 && tail.count <= 2
                ? cleaned.replacingOccurrences(of: ",", with: ".")
                : cleaned.replacingOccurrences(of: ",", with: "")
        } else if dots > 1 {
            normalized = cleaned.replacingOccurrences(of: ".", with: "")
        }
        // Too long for any number reads as infinity, which `parse` holds at the largest amount:
        // turned away here as "not finite", four hundred pasted digits came out as zero (2026-12-25).
        guard let value = Double(normalized), !value.isNaN else { return 0 }
        return value
    }
}

// MARK: - Lists inside a sentence

/// How a list of phrases joins inside a sentence: "a and b" or "a or b".
enum SentenceListType {
    case and, or
}

extension Array where Element == String {
    /// These phrases as one list inside a sentence. In English the list reads exactly as the sentence
    /// always wrote it (`english`: some lists are commas only, some end on "and" with no serial comma).
    /// Every other language takes its own list format ("أ وب وج", "a, b, dan c", "a, b ve c"), never its
    /// phrases strung on an English "and" or a Latin ", " in Arabic. The formatter isolates only a phrase in
    /// another script ("Apple Watch"), so a list of Arabic phrases comes back as plain Arabic text.
    func sentenceList(_ type: SentenceListType = .and, english: ([String]) -> String) -> String {
        guard !AppLanguage.isEnglish else { return english(self) }
        let locale = Locale(identifier: AppLanguage.code)
        switch type {
        case .and: return formatted(.list(type: .and).locale(locale))
        case .or: return formatted(.list(type: .or).locale(locale))
        }
    }
}

// MARK: - The dotless rasm

/// The ONE table behind Hide Arabic Dots: the string transform (`String.removingArabicDots`) and the
/// tajweed projection (`TajweedStore.dotlessArabicScalar`) both map through it, so they can never
/// drift apart. Every entry is one BMP scalar to one BMP scalar: length-preserving by construction.
///
/// Noon maps to U+06BA (not U+066E like ba/ta/tha): in the early rasm a FINAL noon keeps its deep
/// bowl while ba/ta/tha finals stay flat, and U+06BA is exactly that skeleton, a bowl in isolated
/// and final position and a tooth elsewhere. The seated hamzas keep their seat and lose the hamza
/// (the early rasm wrote no hamza): ؤ becomes و and ئ a dotless ى. They mapped to a detached ء
/// until 2026-10-05, which dropped the seat's letter from the skeleton 1,613 times in the Hafs text.
/// The alef forms (hamza above or below, madda, wasla) become a bare alef, ta marbuta becomes ha.
enum ArabicRasm {
    static func dotless(_ scalar: Unicode.Scalar) -> Unicode.Scalar {
        switch scalar.value {
        case 0x0623, 0x0625, 0x0622, 0x0671: return "\u{0627}"
        case 0x0624: return "\u{0648}"
        case 0x0626: return "\u{0649}"
        case 0x0628, 0x062A, 0x062B: return "\u{066E}"
        case 0x0646: return "\u{06BA}"
        case 0x064A: return "\u{0649}"
        case 0x062C, 0x062E: return "\u{062D}"
        case 0x0630: return "\u{062F}"
        case 0x0632: return "\u{0631}"
        case 0x0634: return "\u{0633}"
        case 0x0636: return "\u{0635}"
        case 0x0638: return "\u{0637}"
        case 0x063A: return "\u{0639}"
        case 0x0641: return "\u{06A1}"
        case 0x0642: return "\u{066F}"
        case 0x0629: return "\u{0647}"
        default: return scalar
        }
    }

    /// The small zaa over the daad of 81:24 (بِضظَنِينٖ) is a sign and no letter of the skeleton. It stays a zaa, which
    /// the bundled faces draw small and without its dot after a daad that has lost its own (`Scripts/patch_quran_signs.py`).
    /// As a taa it stood beside the saad as one letter more (2026-12-24).
    static func dotless(_ scalar: Unicode.Scalar, after previous: Unicode.Scalar?) -> Unicode.Scalar {
        isSmallZaa(scalar, after: previous) ? scalar : dotless(scalar)
    }

    static func isSmallZaa(_ scalar: Unicode.Scalar, after previous: Unicode.Scalar?) -> Bool {
        scalar == "\u{0638}" && previous == "\u{0636}"
    }
}

// MARK: - The open tanween outside the app's own faces

/// The Quran's texts are typed the way the King Fahd Complex types them, and there the open tanweens (هُدٗى, غَفُورٞ,
/// عَظِيمٖ) are U+0657, U+065E and U+0656. To Unicode those are other signs: a damma turned over, a fatha with two
/// dots and a small alif under the letter. The bundled faces draw them as the Complex means them; the system's face,
/// Messages, Notes and every other app draw Unicode's sign, so the word was shown with an ending nobody reads.
///
/// Unicode's own open tanweens came later, U+08F0 to U+08F2. The system's face has them, and since 2026-12-24 every
/// bundled one does too, so a text goes over to them as the last thing before it is drawn by the system's face or
/// leaves the app: `Text`, `shownMarks`, the page in Basic. Never earlier: the tajweed, the search and the word
/// lookups compare a text with the stored one. One UTF-16 unit takes one's place, so ranges stay right.
///
/// Urdu does use U+0656 and U+0657 (بعینہٖ), so a word with a letter of its own is left alone.
enum QuranSigns {
    /// - Parameter asRead: also write the one word whose daad carries a small zaa over it as the zaa that is read
    ///   (بِضظَنِينٖ in 81:24, `Scripts/patch_quran_signs.py`), where no bundled face is there to draw it.
    static func standard(_ text: String, asRead: @autoclosure () -> Bool = false) -> String {
        guard let changes = changes(in: text, asRead: asRead) else { return text }
        var units = Array(text.utf16)
        for (index, unit) in changes { units[index] = unit }
        return String(decoding: units, as: UTF16.self)
    }

    /// The text for a view that sets its own face (a widget): nil, none and the system's face get what those can draw.
    static func standard(_ text: String, in fontName: String?) -> String {
        standard(text, asRead: (fontName ?? "").isEmpty || fontName == Settings.systemArabicFontName)
    }

    static func standard(_ text: AttributedString, asRead: @autoclosure () -> Bool = false) -> AttributedString {
        let string = String(text.characters)
        guard let changes = changes(in: string, asRead: asRead) else { return text }
        var out = text
        var index = out.unicodeScalars.startIndex
        var place = 0
        for (at, unit) in changes {
            while place < at {
                place += UTF16.width(out.unicodeScalars[index])
                index = out.unicodeScalars.index(after: index)
            }
            let next = out.unicodeScalars.index(after: index)
            let attributes = out[index..<next].runs.first?.attributes ?? AttributeContainer()
            guard let scalar = Unicode.Scalar(unit) else { continue }
            let offset = out.unicodeScalars.distance(from: out.unicodeScalars.startIndex, to: index)
            out.replaceSubrange(index..<next, with: AttributedString(String(scalar), attributes: attributes))
            index = out.unicodeScalars.index(out.unicodeScalars.startIndex, offsetBy: offset + 1)
            place += 1
        }
        return out
    }

    static func standard(_ text: NSAttributedString, asRead: @autoclosure () -> Bool = false) -> NSAttributedString {
        guard let changes = changes(in: text.string, asRead: asRead) else { return text }
        let out = NSMutableAttributedString(attributedString: text)
        for (index, unit) in changes {
            out.replaceCharacters(in: NSRange(location: index, length: 1), with: String(utf16CodeUnits: [unit], count: 1))
        }
        return out
    }

    /// Every UTF-16 unit to change, in order; nil when there is none, which is known from a look at the bytes.
    private static func changes(in text: String, asRead: () -> Bool) -> [(index: Int, unit: UInt16)]? {
        let found = signs(in: text)
        guard found.tanween || found.smallZaa else { return nil }
        let asRead = found.smallZaa && asRead()
        var result: [(index: Int, unit: UInt16)] = []
        var wordStart = 0
        var isUrdu = false
        var previous: UInt16 = 0
        for (index, unit) in text.utf16.enumerated() {
            switch unit {
            case 0x0657: result.append((index, 0x08F0))
            case 0x065E: result.append((index, 0x08F1))
            case 0x0656: result.append((index, 0x08F2))
            // The daad gives way to a joiner, which keeps the letter before it joined and the ranges in place.
            case 0x0638 where asRead && previous == 0x0636: result.append((index - 1, 0x200D))
            // With the dots hidden (`ArabicRasm`) it is a saad that gives way, and the zaa loses its dot as well.
            case 0x0638 where asRead && previous == 0x0635: result += [(index - 1, 0x200D), (index, 0x0637)]
            case _ where QuranicInline.isUrduLetter(UInt32(unit)): isUrdu = true
            case 0x0000...0x0040, 0x00A0, 0x060C, 0x061B, 0x061F, 0x06D4, 0x2000...0x200B, 0x2028:
                if isUrdu { result.removeSubrange(wordStart...) }
                wordStart = result.count
                isUrdu = false
            default: break
            }
            previous = unit
        }
        if isUrdu { result.removeSubrange(wordStart...) }
        return result.isEmpty ? nil : result
    }

    private static func signs(in text: String) -> (tanween: Bool, smallZaa: Bool) {
        var text = text
        return text.withUTF8 { bytes in
            var tanween = false, smallZaa = false
            var index = 0
            while index + 1 < bytes.count {
                if bytes[index] == 0xD9 {
                    let next = bytes[index + 1]
                    if next == 0x96 || next == 0x97 || next == 0x9E { tanween = true }
                } else if bytes[index] == 0xD8, bytes[index + 1] == 0xB6 || bytes[index + 1] == 0xB5, index + 3 < bytes.count,
                          bytes[index + 2] == 0xD8, bytes[index + 3] == 0xB8 {
                    smallZaa = true
                }
                index += 1
            }
            return (tanween, smallZaa)
        }
    }
}

// MARK: - App identifiers
/// Central place for reverse-DNS strings and the App Group name.
/// When you change these, update `Resources/Entitlements-Main.entitlements`,
/// `Resources/Entitlements-Widget.entitlements`, and `Resources/Info-Main.plist` to match.
enum AppIdentifiers {
    static let appFullName = "Al-Islam | Islamic Pillars"
    static let appName = "Al-Islam"
    /// The app's name as the interface shows it: الإسلام in Arabic, "Al-Islam" in English. For display only
    /// (`appName` is the identifier, the asset name and the file-name prefix).
    static var displayName: String { appName.localizedDisplay }
    
    static let mainColor = AccentColor.green
    static let mainColorString = "green"
    /// The accent of someone who never chose one: Multicolor where the app has several tabs to tell apart
    /// (Abu, 2026-12-22), the main color in the companion apps and wherever Multicolor is not offered.
    static var defaultAccent: AccentColor { AccentColor.offersMulticolor ? .multicolor : mainColor }
    
    /// Shared App Group for `UserDefaults` / data (matches entitlements).
    static let appGroupSuiteName = "group.com.IslamicPillars.AppGroup"

    /// Main iOS bundle ID and OSLog subsystem prefix (matches `PRODUCT_BUNDLE_IDENTIFIER` for the app target).
    static let bundleIdentifier = "com.Quran.Elmallah.Islamic-Pillars"

    /// The app's App Store id (the number in its store URL): the review links and the update dialog
    /// (AppUpdateCheck.swift) open the store page by it. The app picks its own number from the
    /// three by its bundle id, and these lines are the same in every app on purpose: this file is
    /// merged into the companion apps, and a single written-out number arrived there unchanged, so
    /// their "Leave a Review" and "Share" opened Al-Islam's page.
    static let appStoreIDs = [
        "com.Quran.Elmallah.Islamic-Pillars": "6449729655",
        "com.Quran.Elmallah.Beginner-Quran": "6474894373",
        "com.Quran.Elmallah.Prayer-Times": "6475015493",
    ]
    static let appStoreID = appStoreIDs[bundleIdentifier] ?? "6449729655"
    static var appStoreURL: URL { URL(string: "https://apps.apple.com/app/id\(appStoreID)")! }

    /// The app's own URL scheme (Info-Main.plist): what the widgets tap through, and what a shared
    /// link's web page falls back to. See AppLink.swift. It is the app's name in lowercase letters
    /// ("alislam", "alquran", "aladhan"), and it is DERIVED on purpose: this file is merged into the
    /// companion apps, where a written-out "alislam" would arrive unchanged and send their links
    /// to Al-Islam (`appStoreID` above arrived exactly that way). Each app's Info-Main.plist has to
    /// register the same word.
    static let linkScheme = appName.lowercased().filter(\.isLetter)
    /// Where a shared link lives on the web: `https://<linkHost><linkPath>?quran=2:255`. The host
    /// serves `.well-known/apple-app-site-association` (Al-Islam's Website folder, one file for the
    /// three apps), which is what lets iOS open the app straight from the link, and the page at
    /// `linkPath` sends everyone else to the App Store. The same host is named in the app's
    /// Associated Domains entitlement: change the three together. The path is the scheme's word,
    /// so each app has its own folder on the site.
    static let linkHost = "theabubakrabu.github.io"
    static let linkPath = "/\(linkScheme)/"

    static let backgroundFetchPrayerTimesTaskIdentifier = "\(bundleIdentifier).fetchPrayerTimes"
    /// The overnight BGProcessingTask twin of the refresh above. Processing tasks get the system's
    /// nightly maintenance windows (typically while charging) - the slot that actually lines up with
    /// refreshing before Fajr.
    static let backgroundProcessingRefreshTaskIdentifier = "\(bundleIdentifier).processingRefresh"
    static let reciterDownloadsBackgroundSessionIdentifier = "\(bundleIdentifier).reciter-downloads"
    static let networkMonitorQueueLabel = "\(bundleIdentifier).NetworkMonitor"
    static let reciterDownloadDedupeQueueLabel = "\(bundleIdentifier).reciter-dedupe"
}

enum AppPerformance {
    /// 3 GB-class and below - see `PerformanceProfile.isLowEndDevice` for the threshold's reasoning.
    static var isLowMemoryDevice: Bool {
        PerformanceProfile.isLowEndDevice
    }

    /// Live, not cached: the user can flip Low Power Mode at any moment, and every gate below should follow.
    /// LPM throttles background QoS hard, so optional work (prewarm sweeps, decorative animation) that is
    /// merely cheap in normal conditions becomes contention against the user's actual taps.
    static var isLowPowerMode: Bool {
        ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    static var shouldAvoidBroadPrewarm: Bool {
        #if os(watchOS)
        true
        #else
        #if DEBUG
        if debugAvoidsBroadPrewarm { return true }
        #endif
        return isLowMemoryDevice || isLowPowerMode
        #endif
    }

    #if DEBUG && !os(watchOS)
    /// "-avoidBroadPrewarm": a Low Power Mode launch on the simulator, which cannot enter that mode.
    /// The walk behind the launch screen builds the Quran tab alone and the prewarm sweeps stand
    /// down, so the first open of the Hadith, Islam and Settings tabs can be timed the way a phone
    /// in Low Power Mode pays for it.
    private static let debugAvoidsBroadPrewarm = ProcessInfo.processInfo.arguments.contains("-avoidBroadPrewarm")
    #endif

    /// The OS accessibility setting. Live like `isLowPowerMode` - the user can flip it any time.
    static var isReduceMotionEnabled: Bool {
        #if os(iOS)
        UIAccessibility.isReduceMotionEnabled
        #elseif os(watchOS)
        WKAccessibilityIsReduceMotionEnabled()
        #else
        false
        #endif
    }

    /// The one gate for DECORATIVE animation (starfield twinkle, forever pulses, spinners, launch
    /// springs): off under Low Power Mode (contention) and under Reduce Motion (accessibility).
    /// Functional state transitions (a row appearing, a toggle) stay animated - Reduce Motion asks for
    /// less MOTION, not a frozen UI.
    static var shouldReduceAnimations: Bool {
        isLowPowerMode || isReduceMotionEnabled
    }

    static var ayahRowCacheLimit: Int {
        #if os(watchOS)
        900
        #else
        isLowMemoryDevice ? 1800 : 5000
        #endif
    }

    static var preparedSurahCacheLimit: Int {
        #if os(watchOS)
        24
        #else
        isLowMemoryDevice ? 60 : 160
        #endif
    }

    static var tajweedAttributedCacheLimit: Int {
        #if os(watchOS)
        180
        #else
        isLowMemoryDevice ? 700 : 1800
        #endif
    }

    static var cleanArabicCacheLimit: Int {
        #if os(watchOS)
        400
        #else
        isLowMemoryDevice ? 1500 : 4000
        #endif
    }

    /// Capped everywhere now (Phase 5 step 9): nil on 3 GB+ devices pushed all 6,236 ayahs through
    /// a 5,000-entry cache that evicted itself mid-sweep, so the tail of the sweep undid its head.
    static var prewarmArabicAyahLimit: Int? {
        #if os(watchOS)
        20
        #else
        isLowMemoryDevice ? 32 : 40
        #endif
    }
}

// MARK: - Performance profile (live, observable)

/// The live performance tier, as an object views can react to.
///
/// `AppPerformance`'s static gates are correct but inert: a body reads them once and keeps whatever it
/// decided, so a view already on screen when the user flips Low Power Mode never notices. This object
/// re-reads the inputs on their notifications (power state, thermal state, Reduce Motion, Reduce
/// Transparency) and publishes only when the resolved flags actually change. The app root folds it into
/// `AppearanceEnvironment`, so one publish here re-evaluates every mounted view exactly once, together,
/// instead of each site subscribing on its own.
///
/// Main-thread only (every notification is delivered on the main queue; `shared` is first touched from
/// the app root).
final class PerformanceProfile: ObservableObject {
    static let shared = PerformanceProfile()

    enum Tier: Equatable {
        /// Materials, shadows, decorative animation, broad prewarms.
        case full
        /// Low Power Mode, a serious/critical thermal state, or a 3 GB-class device: flat fills instead of
        /// material blurs, no drop shadows, decorative animation off, prewarms narrowed to what is on screen.
        case reduced
    }

    @Published private(set) var tier: Tier = .full
    @Published private(set) var isLowPowerMode = false
    @Published private(set) var isThermallyThrottled = false
    /// Low Power Mode or heat, and nothing else. `tier` also reads `.reduced` on every device under
    /// 3.5 GB, which is every Apple Watch: the three places that mean "now is the wrong time to use
    /// the radio" asked the tier, so a Watch never sent its fast message to the phone, always waited
    /// two seconds before syncing, and kept its place for fifteen minutes instead of five (2026-12-26).
    var isSavingPower: Bool { isLowPowerMode || isThermallyThrottled }
    @Published private(set) var isReduceMotionEnabled = false
    @Published private(set) var isReduceTransparencyEnabled = false

    /// 3 GB-class and below (iPhone 8, X, XR, the SE line). Memory is the one stable proxy for the GPU
    /// generation that struggles with stacked material blurs; core count is no use (every iPhone since the
    /// A11 reports six). 3.5 GB rather than 3: a "3 GB" device reports a little under 3_000_000_000 and
    /// a "4 GB" one a little under 4_000_000_000, so the old `< 3 GB` test let the XR and X through as fast.
    static let isLowEndDevice: Bool = ProcessInfo.processInfo.physicalMemory < 3_500_000_000

    /// Decorative animation off: starfield twinkle, forever pulses, launch springs. Functional
    /// transitions stay animated (Reduce Motion asks for less motion, not a frozen UI).
    var shouldReduceAnimations: Bool { isLowPowerMode || isReduceMotionEnabled }

    /// Flat fills instead of material blurs, on the pre-Liquid-Glass fallback. Each material is a
    /// backdrop pass; the Adhan tab alone stacks ~35 of them, which is the single biggest GPU cost on
    /// A11-A13 hardware. Reduce Transparency is the same request made through accessibility.
    var shouldFlattenMaterials: Bool { tier == .reduced || isReduceTransparencyEnabled }

    /// Drop shadows are offscreen render passes; skipped entirely on the reduced tier (`.softShadow`).
    var shouldDropShadows: Bool { tier == .reduced }

    /// Glass that repeats down a scrolling list (a row's number pill, its buttons, a grid tile) draws
    /// the Classic Look's fill instead of Liquid Glass: on a hot phone (a serious or critical thermal
    /// state) and on a 3 GB-class one. Every glass shape costs 2.5 to 4 ms of main thread when its row
    /// is built, the largest single cost of scrolling, and the fill costs nothing measurable
    /// (Performance Guide, section 19). Bars, cards, buttons and sheets keep their glass (Abu,
    /// 2026-11-13). Low Power Mode is not part of it: that has its own switch
    /// (`Settings.classicLookInLowPower`), and someone who turned it off asked to keep the glass.
    ///
    /// Since 2026-11-22 the rows' pills, buttons and tiles are content surfaces, which draw the fill
    /// on every phone (`View.contentSurface`), so this only reaches the glass that is left in a row:
    /// the buttons that act (the ayah actions sheet's tiles, a name row's View First Found), and a
    /// surface under the Adhan tab's sky.
    var shouldPlainRowGlass: Bool {
        #if DEBUG
        // "-perfTierReduced" stands in for the 3 GB phone the simulator cannot be.
        if ProcessInfo.processInfo.arguments.contains("-perfTierReduced") { return true }
        #endif
        return isThermallyThrottled || Self.isLowEndDevice
    }

    private var observers: [NSObjectProtocol] = []

    private init() {
        refresh()
        ObjectPublishCounter.attach(self, label: "PerformanceProfile")

        var names: [Notification.Name] = [
            .NSProcessInfoPowerStateDidChange,
            ProcessInfo.thermalStateDidChangeNotification
        ]
        #if os(iOS)
        names.append(UIAccessibility.reduceMotionStatusDidChangeNotification)
        names.append(UIAccessibility.reduceTransparencyStatusDidChangeNotification)
        #elseif os(watchOS)
        names.append(NSNotification.Name.WKAccessibilityReduceMotionStatusDidChange)
        #endif
        // `.main` queue: the power-state notification arrives on an arbitrary thread, and the
        // `@Published` writes below must happen where SwiftUI reads them.
        observers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.refresh()
            }
        }
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
    }

    private func refresh() {
        #if DEBUG
        // "-lowPowerMode": pretend Low Power Mode is on (the simulator has no switch for it): the
        // reduced tier plus everything keyed on the flag itself, such as the Classic Look's automatic rule.
        let lpm = ProcessInfo.processInfo.isLowPowerModeEnabled
            || ProcessInfo.processInfo.arguments.contains("-lowPowerMode")
        #else
        let lpm = ProcessInfo.processInfo.isLowPowerModeEnabled
        #endif
        let thermal = ProcessInfo.processInfo.thermalState
        let throttled = thermal == .serious || thermal == .critical
        let reduceMotion = AppPerformance.isReduceMotionEnabled
        #if os(iOS)
        let reduceTransparency = UIAccessibility.isReduceTransparencyEnabled
        #else
        let reduceTransparency = false
        #endif
        var tier: Tier = (lpm || throttled || Self.isLowEndDevice) ? .reduced : .full
        #if DEBUG
        // "-perfTierReduced": force the reduced tier on the simulator, where Low Power Mode cannot be
        // switched on and the host Mac's memory reads as a fast device - the only way to screenshot
        // the flat-material / no-shadow path headlessly.
        if ProcessInfo.processInfo.arguments.contains("-perfTierReduced") { tier = .reduced }
        #endif

        // Assign only what changed: each `@Published` write is a publish, and the root re-renders per publish.
        if isLowPowerMode != lpm { isLowPowerMode = lpm }
        if isThermallyThrottled != throttled { isThermallyThrottled = throttled }
        if isReduceMotionEnabled != reduceMotion { isReduceMotionEnabled = reduceMotion }
        if isReduceTransparencyEnabled != reduceTransparency { isReduceTransparencyEnabled = reduceTransparency }
        if self.tier != tier { self.tier = tier }
    }
}

// MARK: - The tab a view belongs to

/// Which tab a view sits in, the one thing the Multicolor accent paints by: the same
/// `settings.accentColor.color` is gold on the Adhan tab and blue on the Hadith tab.
///
/// It travels as a UIKit trait bridged to the SwiftUI environment, because ONE dynamic color has to answer
/// for both: about a thousand sites read the accent, from a `Text` to an attributed string in a
/// `UITextView`, and every one resolves its color through the traits of where it is drawn. Bridged traits
/// need iOS 17; before it Multicolor is not offered, and a stored one paints the main color.
enum AccentPlace: Int {
    /// Nobody said: a sheet (UIKit presents it outside the tab's own traits), an alert, a picture drawn
    /// off screen. It wears the tab the reader is on.
    case here
    /// Settings, the launch screen, the welcome: the app's own color.
    case app
    case adhan, quran, hadith, islam

    static var isSupported: Bool {
        #if os(iOS)
        if #available(iOS 17.0, *) { return true }
        #endif
        return false
    }

    /// The tab the reader is on (`MainTabView`), for `here`.
    nonisolated(unsafe) static var current = AccentPlace.app

    /// This place, with `here` answered.
    var resolved: AccentPlace { self == .here ? Self.current : self }
}

private struct AccentPlaceKey: EnvironmentKey {
    static let defaultValue = AccentPlace.here
}

extension EnvironmentValues {
    /// Both branches say the same words and mean different subscripts. Only inside the iOS 17 check does the compiler
    /// take the one for bridged keys, which carries the place on to the UIKit trait the colors read. Without the check
    /// it silently takes the plain one: the value is there to read, and every color still hears `here`.
    var accentPlace: AccentPlace {
        get {
            #if os(iOS)
            if #available(iOS 17.0, *) { return self[AccentPlaceKey.self] }
            #endif
            return self[AccentPlaceKey.self]
        }
        set {
            #if os(iOS)
            if #available(iOS 17.0, *) {
                self[AccentPlaceKey.self] = newValue
                return
            }
            #endif
            self[AccentPlaceKey.self] = newValue
        }
    }
}

#if os(iOS)
@available(iOS 17.0, *)
struct AccentPlaceTrait: UITraitDefinition {
    static let defaultValue = AccentPlace.here
    /// Dynamic colors are resolved again when it changes.
    static let affectsColorAppearance = true
}

@available(iOS 17.0, *)
extension AccentPlaceKey: UITraitBridgedEnvironmentKey {
    static func read(from traitCollection: UITraitCollection) -> AccentPlace { traitCollection[AccentPlaceTrait.self] }
    static func write(to mutableTraits: inout UIMutableTraits, value: AccentPlace) { mutableTraits[AccentPlaceTrait.self] = value }
}
#endif

/// One color per accent. `accent1` and `accent2` both resolve to it, so a screen can keep saying "this section
/// is the second accent" while the two currently look the same - the split stays wired up without a two-color
/// accent existing to drive it.
enum AccentColor: String, CaseIterable, Identifiable {
    var id: String { self.rawValue }

    case red, orange, yellow, green, blue, indigo, cyan, teal, mint, purple, pink, brown, custom
    /// No one accent: each tab in its own main color (`AccentPlace`).
    case multicolor

    /// Whether this app has Multicolor to offer: more than one tab, and a system that can paint by tab.
    static var offersMulticolor: Bool {
        #if os(iOS) && HAS_ADHAN && HAS_QURAN && HAS_HADITH
        return AccentPlace.isSupported
        #else
        return false
        #endif
    }

    /// The app's own look, which the Al-Islam glow belongs to.
    var isAppsOwn: Bool { self == .multicolor || self == AppIdentifiers.mainColor }

    var displayName: String {
        switch self {
        case .red: return String(localized: "Red")
        case .orange: return String(localized: "Orange")
        case .yellow: return String(localized: "Yellow")
        case .green: return String(localized: "Green")
        case .blue: return String(localized: "Blue")
        case .indigo: return String(localized: "Indigo")
        case .cyan: return String(localized: "Cyan")
        case .teal: return String(localized: "Teal")
        case .mint: return String(localized: "Mint")
        case .purple: return String(localized: "Purple")
        case .pink: return String(localized: "Pink")
        case .brown: return String(localized: "Brown")
        case .custom: return String(localized: "Custom")
        case .multicolor: return String(localized: "Multicolor", comment: "Accent color: every tab has its own")
        }
    }

    /// The accent as the app paints it: text, icons, controls and tints alike, ~1,000 call sites.
    ///
    /// On iOS it reads at 4.5:1 or better wherever it lands (2026-09-26). The system colors are tuned for
    /// fills, not text: in light mode only indigo reached the 4.5:1 that text under 18 pt needs (green
    /// 2.2:1, yellow 1.5:1, blue 4.0:1 on white). So each appearance takes the system color moved only as
    /// far as it has to go (`AccentContrast.legibleColor`): light starts from the system's own Increase
    /// Contrast shade, dark keeps the system color (only indigo moves). The watch keeps the plain colors.
    var color: Color {
        #if os(iOS)
        if self == .custom { return Self.cachedCustomColor(hex: Self.customHexForThisProcess) }
        if self == .multicolor { return Self.byPlace }
        return Self.legiblePresets[self] ?? systemColor
        #else
        return systemColor
        #endif
    }

    /// The color FAMILY, for a swatch that names the choice: the plain system color, or the picked hex.
    /// `color` is what the app paints with, and in light mode that is a deeper shade; drawn as swatches
    /// those shades read Yellow as brown and Cyan and Teal as one color (2026-09-26 screenshot).
    var swatchColor: Color {
        if self == .custom { return Color(hex: Self.customHexForThisProcess) ?? .green }
        return systemColor
    }

    /// The plain system color, as every accent was painted before 2026-09-26.
    private var systemColor: Color {
        switch self {
        case .red: return .red
        case .orange: return .orange
        case .yellow: return .yellow
        case .green: return .green
        case .blue: return .blue
        case .indigo: return .indigo
        case .cyan: return .cyan
        case .teal: return .teal
        case .mint: return .mint
        case .purple: return .purple
        case .pink: return .pink
        case .brown: return .brown
        // Resolved from the user's stored hex. Views observe `settings`, so changing the hex re-renders them.
        // Cached per hex: `.color`/`.accent1`/`.accent2` are read by nearly every row of every list, and
        // re-parsing the hex string on each read made the custom theme measurably slower than the built-ins.
        case .custom: return Self.cachedCustomColor(hex: Self.customHexForThisProcess)
        case .multicolor: return AppIdentifiers.mainColor.systemColor
        }
    }

    #if os(iOS)
    /// Multicolor's own swatch: the tabs' colors side by side, bright as every swatch is.
    static let placeSwatches: [Color] = [Color(red: 250 / 255, green: 191 / 255, blue: 46 / 255), .green, hadithBlue, islamRed]
    private static let hadithBlue = Color(red: 0.24, green: 0.56, blue: 0.96)
    /// A deep red, not the system's: that one means "delete" and "wrong", and to a color-blind reader it sits
    /// closer to the Quran tab's green (`Scripts/audit_accent_colors.py`).
    private static let islamRed = Color(red: 215 / 255, green: 38 / 255, blue: 61 / 255)

    /// Multicolor: one dynamic color that answers with the tab it is drawn in.
    private static let byPlace: Color = {
        let main = AccentContrast.legibleUIColor(AppIdentifiers.mainColor.systemUIColor ?? .systemGreen)
        guard #available(iOS 17.0, *) else { return Color(main) }
        let quran = AccentContrast.legibleUIColor(.systemGreen)
        let hadith = AccentContrast.legibleUIColor(UIColor(hadithBlue))
        let islam = AccentContrast.legibleUIColor(UIColor(islamRed))
        return Color(UIColor { traits in
            let color: UIColor
            switch traits[AccentPlaceTrait.self].resolved {
            case .here, .app: color = main
            case .adhan: color = AdhanShade.tab
            case .quran: color = quran
            case .hadith: color = hadith
            case .islam: color = islam
            }
            return color.resolvedColor(with: traits)
        })
    }()

    /// The color as it is painted on one tab, for a picture drawn outside the app's own screens (CarPlay).
    func fixedColor(at place: AccentPlace, with traits: UITraitCollection) -> UIColor {
        guard #available(iOS 17.0, *) else { return UIColor(color).resolvedColor(with: traits) }
        return UIColor(color).resolvedColor(with: traits.modifyingTraits { $0[AccentPlaceTrait.self] = place })
    }

    /// The UIKit system color behind each preset (the same colors SwiftUI's `.green` and friends are).
    private var systemUIColor: UIColor? {
        switch self {
        case .red: return .systemRed
        case .orange: return .systemOrange
        case .yellow: return .systemYellow
        case .green: return .systemGreen
        case .blue: return .systemBlue
        case .indigo: return .systemIndigo
        case .cyan: return .systemCyan
        case .teal: return .systemTeal
        case .mint: return .systemMint
        case .purple: return .systemPurple
        case .pink: return .systemPink
        case .brown: return .systemBrown
        case .custom, .multicolor: return nil
        }
    }

    /// Built once: `color` is read by nearly every row, and a fresh `Color` per read would also defeat
    /// every Equatable row that compares its accent (a dynamic color is equal only to itself).
    private static let legiblePresets: [AccentColor: Color] = Dictionary(
        uniqueKeysWithValues: allCases.compactMap { accent in
            accent.systemUIColor.map { (accent, AccentContrast.legibleColor($0)) }
        }
    )
    #endif

    /// The custom-accent hex as THIS process can see it. The app reads the live property; a widget or
    /// complication reads the App Group mirror the app writes on every change, so painting `.custom`
    /// no longer costs the extension the whole `Settings.init` (three location decodes, ~240 stored
    /// properties) for one string. Read once per extension process - it is a short-lived one.
    /// Read from the App Group on every use, not once per process: WidgetKit reuses an extension
    /// process across reloads, and a cached hex kept painting the previous custom accent (P11).
    /// (The defaults read is served from memory; `cachedCustomColor` still memoizes the parse.)
    private static let appGroupStore = UserDefaults(suiteName: AppIdentifiers.appGroupSuiteName)
    private static var extensionCustomHex: String {
        appGroupStore?.string(forKey: "customAccentColorHex") ?? "34C759"
    }
    private static var customHexForThisProcess: String {
        Settings.isAppProcess ? Settings.shared.customAccentColorHex : extensionCustomHex
    }

    private static let customColorLock = NSLock()
    nonisolated(unsafe) private static var customColorCache: (hex: String, color: Color)?

    private static func cachedCustomColor(hex: String) -> Color {
        customColorLock.lock()
        defer { customColorLock.unlock() }
        if let cached = customColorCache, cached.hex == hex { return cached.color }
        let parsed = Color(hex: hex) ?? .green
        // A picked color gets the same legibility as the presets (see `color`). The PICKER reads the
        // stored hex itself, never this, so the swatch shows exactly what was picked and never drifts.
        #if os(iOS)
        let painted = AccentContrast.legibleColor(UIColor(parsed))
        #else
        let painted = parsed
        #endif
        customColorCache = (hex, painted)
        return painted
    }

    /// Kept so the (many) gradient/second-accent call sites still compile - it is simply the accent itself, so
    /// every "gradient" collapses to a solid fill that renders exactly like the flat color.
    var secondaryColor: Color { color }

    /// No accent has two stops any more, so views keep their plain rendering.
    var isGradient: Bool { false }

    var gradientColors: [Color] { [color, secondaryColor] }

    func gradient(from start: UnitPoint = .topLeading, to end: UnitPoint = .bottomTrailing) -> LinearGradient {
        LinearGradient(colors: gradientColors, startPoint: start, endPoint: end)
    }

    /// For rings and arcs.
    var angularGradient: AngularGradient {
        AngularGradient(colors: [color, secondaryColor, color], center: .center)
    }

    // MARK: - The two accents, by name
    //
    // Sections declare which of the two they belong to (leading toolbar / location on the first, trailing
    // toolbar / prayer times on the second). Both resolve to the selected color today - picking a color takes
    // both - but the wiring stays, so a two-color accent can be reintroduced by changing only `secondaryColor`.

    /// The primary accent. Leading toolbar, location, and every "first" section.
    var accent1: Color { color }
    /// The secondary accent. Trailing toolbar, prayer times, and every "second" section.
    var accent2: Color { secondaryColor }
}

/// Preset swatches shown in Appearance. Not `.custom`, which the color picker drives, nor `.multicolor`,
/// which has a row of its own above them.
let accentColors: [AccentColor] = AccentColor.allCases.filter { $0 != .custom && $0 != .multicolor }

#if os(iOS)
/// WCAG 2 contrast arithmetic for the accent, in sRGB (the way Accessibility Inspector measures it).
enum AccentContrast {
    struct RGB: Equatable {
        var r: Double, g: Double, b: Double
    }

    /// The light ground accent text is held to: the grouped background (242, 242, 247), the darkest of
    /// the light grounds it sits on (rows are white), so 4.5:1 here is 4.5:1 or better on all of them.
    static let lightGround = RGB(r: 242 / 255, g: 242 / 255, b: 247 / 255)
    /// The dark ground: an inset-grouped row (28, 28, 30), where most accent text sits.
    static let darkGround = RGB(r: 28 / 255, g: 28 / 255, b: 30 / 255)

    /// Text under 18 pt (WCAG AA, the table Apple's accessibility page uses); Increase Contrast gets AAA.
    static let textRatio = 4.5
    static let increasedRatio = 7.0

    static func rgb(_ color: UIColor) -> RGB {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        func clamp(_ v: CGFloat) -> Double { Double(max(0, min(1, v))) }
        return RGB(r: clamp(r), g: clamp(g), b: clamp(b))
    }

    static func luminance(_ c: RGB) -> Double {
        func channel(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b)
    }

    static func ratio(_ a: RGB, _ b: RGB) -> Double {
        let (la, lb) = (luminance(a), luminance(b))
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    /// `top` laid over `bottom` at `opacity`.
    static func blend(_ top: RGB, over bottom: RGB, opacity: Double) -> RGB {
        RGB(r: bottom.r + (top.r - bottom.r) * opacity,
            g: bottom.g + (top.g - bottom.g) * opacity,
            b: bottom.b + (top.b - bottom.b) * opacity)
    }

    /// `color` moved just far enough to read at `target` against `ground`, keeping its hue: scaled toward
    /// black on a light ground, mixed toward white on a dark one. Unchanged when it already reads.
    static func legible(_ color: RGB, against ground: RGB, target: Double) -> RGB {
        guard ratio(color, ground) < target else { return color }
        // 0.18 is where black and white text tie, i.e. which way "more contrast" lies.
        let towardBlack = luminance(ground) > 0.18
        func moved(_ t: Double) -> RGB {
            towardBlack
                ? RGB(r: color.r * (1 - t), g: color.g * (1 - t), b: color.b * (1 - t))
                : blend(RGB(r: 1, g: 1, b: 1), over: color, opacity: t)
        }
        var low = 0.0, high = 1.0
        for _ in 0..<20 {
            let mid = (low + high) / 2
            if ratio(moved(mid), ground) >= target { high = mid } else { low = mid }
        }
        return moved(high)
    }

    static func uiColor(_ c: RGB) -> UIColor {
        UIColor(red: CGFloat(c.r), green: CGFloat(c.g), blue: CGFloat(c.b), alpha: 1)
    }

    /// `color` as it resolves in one appearance.
    static func resolved(_ color: UIColor, dark: Bool, increased: Bool = false) -> RGB {
        let style: UIUserInterfaceStyle = dark ? .dark : .light
        let contrast: UIAccessibilityContrast = increased ? .high : .normal
        let traits: UITraitCollection
        if #available(iOS 17.0, *) {
            traits = UITraitCollection { mutable in
                mutable.userInterfaceStyle = style
                mutable.accessibilityContrast = contrast
            }
        } else {
            traits = UITraitCollection(traitsFrom: [
                UITraitCollection(userInterfaceStyle: style),
                UITraitCollection(accessibilityContrast: contrast)
            ])
        }
        return rgb(color.resolvedColor(with: traits))
    }

    /// An accent that reads as text in every appearance, as ONE dynamic color with its four shades
    /// worked out once. Light: the system color if it already reads, otherwise the system's own
    /// Increase Contrast shade (a tuned darker hue, not a muddy one), then `legible` for whatever is
    /// still missing. Dark: the system color, lifted only if it falls short (of the presets, indigo).
    /// Increase Contrast holds both to 7:1.
    static func legibleColor(_ base: UIColor) -> Color { Color(legibleUIColor(base)) }

    static func legibleUIColor(_ base: UIColor) -> UIColor {
        let lightPlain = resolved(base, dark: false)
        let lightHigh = resolved(base, dark: false, increased: true)
        let lightStart = ratio(lightPlain, lightGround) >= textRatio ? lightPlain : lightHigh
        let light = uiColor(legible(lightStart, against: lightGround, target: textRatio))
        let lightIncreased = uiColor(legible(lightHigh, against: lightGround, target: increasedRatio))
        let dark = uiColor(legible(resolved(base, dark: true), against: darkGround, target: textRatio))
        let darkIncreased = uiColor(legible(resolved(base, dark: true, increased: true),
                                            against: darkGround, target: increasedRatio))
        return UIColor { traits in
            let increased = traits.accessibilityContrast == .high
            if traits.userInterfaceStyle == .dark { return increased ? darkIncreased : dark }
            return increased ? lightIncreased : light
        }
    }
}
#endif

// MARK: - Multicolor on the Adhan and Quran tabs
//
// The two tabs that wear several colors of their own already (2026-12-22, Docs/Product/Motto Redesign
// Research.md): under Multicolor each symbol says what it is about, a prayer in the color of its time of
// day, a calendar in the sunset's, and the words stay neutral. With one accent chosen, every `adhanInk`
// is that accent.

/// What a color stands for on the Adhan and Quran tabs.
enum AdhanInk {
    /// What is on now: the current prayer's well, the countdown's bar.
    case now
    /// One prayer, by its time of day (`Prayer.nameTransliteration`).
    case prayer(String)
    case calendar, place, stats, tracker, night
    /// Where the reader left off in the Quran, in that tab's green.
    case reading
    /// The same in the Hadith books, in that tab's blue.
    case hadithReading
    /// Help, About, the resources: here, and never the point.
    case quiet
    /// Words, and a button's words.
    case words
}

extension Settings {
    /// The app on its Multicolor accent. Not the widgets, which wear the main color under it: a widget
    /// sits among other apps', where one color is what tells it apart.
    var wearsMulticolor: Bool {
        #if os(iOS)
        return accentColor == .multicolor && AccentPlace.isSupported && Self.isAppProcess
        #else
        return false
        #endif
    }

    func adhanInk(_ ink: AdhanInk) -> Color {
        #if os(iOS)
        if wearsMulticolor { return AdhanShade.ink(ink) }
        #endif
        return accentColor.color
    }

    /// Help, About and the resources, on any tab: quiet beside the doors people come for.
    var quietInk: Color { adhanInk(.quiet) }

    /// A prayer's symbol where it may differ from the words beside it; nil follows them.
    func prayerSymbolInk(_ prayer: Prayer, dimmed: Bool = false) -> Color? {
        guard wearsMulticolor else { return nil }
        return adhanInk(.prayer(prayer.nameTransliteration)).opacity(dimmed ? 0.6 : 1)
    }

    /// How strongly a card's ground takes the accent. Not at all under Multicolor: gold over the sky's navy
    /// cards turns olive, so the symbols carry the color and the grounds stay clear.
    func adhanWash(_ amount: Double) -> Double? { wearsMulticolor ? nil : amount }

    /// An icon chip's ground and the glyph on it.
    func adhanChip(_ ink: AdhanInk) -> (fill: Color, glyph: Color) {
        #if os(iOS)
        if wearsMulticolor { return AdhanShade.chip(ink) }
        #endif
        return (accentColor.color, .white)
    }
}

#if os(iOS)
/// The tab's palette. Each shade is made once (a dynamic color equals only itself, and the tab's
/// Equatable rows compare theirs). The ink is for marks (symbols, bars, outlines), never for words, so in
/// light mode it keeps 3:1 instead of the 4.5:1 text needs: gold held to 4.5:1 turns brown. Increase
/// Contrast takes it to 7:1.
enum AdhanShade {
    private typealias Pair = (ink: Color, plain: Color)
    typealias RGB = (Double, Double, Double)

    private static func uiColor(_ c: RGB) -> UIColor { UIColor(red: c.0 / 255, green: c.1 / 255, blue: c.2 / 255, alpha: 1) }

    private static func shade(_ dark: RGB, light: RGB, strong: RGB) -> Pair {
        let (base, light, strong) = (uiColor(dark), uiColor(light), uiColor(strong))
        let ink = UIColor { traits in
            if traits.userInterfaceStyle == .dark { return base }
            return traits.accessibilityContrast == .high ? strong : light
        }
        return (Color(ink), Color(base))
    }

    private static let gold: RGB = (250, 191, 46)
    /// The tab's own color, where words wear it too (`AccentPlace.adhan`).
    static let tab = AccentContrast.legibleUIColor(uiColor(gold))

    private static let dawnPair = shade((246, 140, 190), light: (231, 81, 160), strong: (170, 6, 109))
    private static let sunrisePair = shade((255, 180, 124), light: (210, 112, 0), strong: (136, 71, 3))
    private static let noonPair = shade(gold, light: (175, 131, 1), strong: (113, 83, 2))
    private static let afternoonPair = shade((255, 163, 58), light: (199, 119, 1), strong: (129, 75, 2))
    private static let sunsetPair = shade((255, 128, 98), light: (242, 84, 47), strong: (168, 39, 1))
    private static let nightPair = shade((126, 142, 255), light: (111, 125, 255), strong: (67, 69, 202))
    private static let greenPair = shade((72, 208, 112), light: (4, 159, 71), strong: (1, 102, 43))
    private static let bluePair = shade((82, 158, 250), light: (36, 122, 224), strong: (12, 74, 150))

    private static let neutral = Color.primary.opacity(0.82)
    private static let chipGray = Color(white: 0.42)
    private static let darkGlyph = Color.black.opacity(0.82)

    /// The hour's own color: rose before the sun, peach as it rises, gold at noon, amber after it, coral
    /// as it sets and periwinkle once it is dark.
    private static func hour(_ prayer: String?) -> Pair {
        switch prayer {
        case "Fajr": return dawnPair
        case "Shurooq": return sunrisePair
        case "Dhuhr", "Jumuah", "Duhaa", "Dhuhr/Asr": return noonPair
        case "Asr": return afternoonPair
        case "Maghrib", "Maghrib/Isha": return sunsetPair
        default: return nightPair
        }
    }

    /// Nil for what stays neutral.
    private static func pair(_ ink: AdhanInk) -> Pair? {
        switch ink {
        case .now: return hour(LiveState.shared.currentPrayer?.nameTransliteration)
        case .prayer(let name): return hour(name)
        case .calendar: return sunsetPair
        case .place, .tracker, .reading: return greenPair
        case .stats: return noonPair
        case .hadithReading: return bluePair
        case .night: return nightPair
        case .quiet, .words: return nil
        }
    }

    static func ink(_ ink: AdhanInk) -> Color { pair(ink)?.ink ?? neutral }

    /// A chip carries its color as a fill, so it keeps the bright shade in light mode too.
    static func chip(_ ink: AdhanInk) -> (fill: Color, glyph: Color) {
        pair(ink).map { ($0.plain, darkGlyph) } ?? (chipGray, .white)
    }
}
#endif

// MARK: - Rounded design, app-wide
//
// Every system font in the app renders in SF Rounded. That is set once, as `.fontDesign(.rounded)` on the root
// view: `fontDesign` propagates down the environment, so it covers all ~2,200 `.font(.headline)`-style call sites
// without any of them being touched.
//
// The catch is that `fontDesign` overrides the design of *every* font in its subtree, `.custom(...)` faces
// included, which would silently replace the Quranic Arabic faces (Uthmani / Qiraat / IndoPak) with a system one.
// So each view that renders Arabic must declare which face it is actually using via `arabicFontDesign(custom:)`.

extension View {
    /// Applies the app-wide rounded design. Called once, on the root view.
    ///
    /// `fontDesign` needs iOS 16.1, and the app deploys to 15.0, so on older systems this is a no-op and the app
    /// keeps the default system face. That is a purely visual fallback: nothing below depends on the design.
    @ViewBuilder
    func appFontDesign() -> some View {
        if #available(iOS 16.1, macOS 13.0, watchOS 9.1, *) {
            self.fontDesign(.rounded)
        } else {
            self
        }
    }

    #if os(iOS)
    /// iPad and Mac: the same 17 pt body text that fills an iPhone reads small on an 834-1366 pt
    /// canvas, so the pad idiom runs one Dynamic Type step above the user's setting whenever that
    /// setting is at the default `.large` or below (a user who already chose a larger size keeps it).
    /// Only SwiftUI text follows this: the reader's stored point sizes have their own iPad defaults
    /// (`Settings.readerDefaultScale`), and UIKit bars keep the system size. 2026-09-06 iPad/Mac pass.
    func regularIdiomTypeBoost() -> some View {
        modifier(RegularIdiomTypeBoost())
    }
    #endif

    /// Declares how Arabic text in this subtree should interact with the app-wide rounded design.
    ///
    /// Pass `true` when a real bundled Arabic face (Uthmani / Qiraat / IndoPak) is in play, which opts the subtree
    /// out of the rounded design so the face renders as authored. Pass `false` when the reader picked "Basic" and
    /// the Arabic is really the system face, which keeps it rounded like the rest of the UI.
    ///
    /// A view that opts out is responsible for naming `design: .rounded` on any *system* font it still draws - the
    /// environment no longer supplies one. That case is real: an ayah keeps its Uthmani number marker even when the
    /// body text is "Basic", so the row must opt out yet still round its body.
    @ViewBuilder
    func arabicFontDesign(custom: Bool) -> some View {
        if #available(iOS 16.1, macOS 13.0, watchOS 9.1, *) {
            self.fontDesign(custom ? nil : .rounded)
        } else {
            self
        }
    }

}

#if os(iOS)
/// See `regularIdiomTypeBoost()`. Idiom-based, not size-class based: an iPad window in Slide Over
/// shows the iPhone layouts, but its text is still read from an iPad's distance.
private struct RegularIdiomTypeBoost: ViewModifier {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let boosts: Bool = UIDevice.current.userInterfaceIdiom != .phone

    func body(content: Content) -> some View {
        content
            // The size as the reader set it, for `splitSidebarColumn()` to restore.
            .environment(\.unboostedDynamicTypeSize, dynamicTypeSize)
            .dynamicTypeSize(Self.boosts ? max(dynamicTypeSize, .xLarge) : dynamicTypeSize)
    }
}
#endif

/// The reader's own Dynamic Type size, before `regularIdiomTypeBoost()` stepped the pad idiom up: what
/// `splitSidebarColumn()` restores inside a sidebar. Nil where no boost is in force.
private struct UnboostedDynamicTypeSizeKey: EnvironmentKey {
    static let defaultValue: DynamicTypeSize? = nil
}

/// True inside a `NavigationSplitView` sidebar (`splitSidebarColumn()`): the one column in the app
/// narrower than an iPhone, where a settings row drops its trailing read-out and a summary tile's
/// title may take a third line.
private struct IsSidebarColumnKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var unboostedDynamicTypeSize: DynamicTypeSize? {
        get { self[UnboostedDynamicTypeSizeKey.self] }
        set { self[UnboostedDynamicTypeSizeKey.self] = newValue }
    }

    var isSidebarColumn: Bool {
        get { self[IsSidebarColumnKey.self] }
        set { self[IsSidebarColumnKey.self] = newValue }
    }
}

/// The indent + accent rail behind `settingsDependent()`. Reads the accent straight off Settings:
/// every view that uses the rail already observes Settings, so the rail follows accent changes
/// without observing anything itself (and the watch, which has no appearance environment, compiles).
extension String {
    /// آ (U+0622) written as its canonical parts: ا + the combining maddah (U+0653).
    ///
    /// The KFGQPC Hafs face - the one the Quran is set in, and the only one whose tajweed colouring
    /// stays crisp - ships no precomposed آ, because the Madinah mushaf itself writes the maddah as a
    /// separate mark. Ordinary Arabic prose (hadith, adhkar, duas, the 99 Names) uses the precomposed
    /// character constantly, so rendering it in that face left thousands of characters to the system
    /// fallback mid-word. The face DOES carry both pieces and positions marks (`mark`/`mkmk` GPOS), so
    /// swapping in the decomposition renders identically without touching the font itself - which the
    /// KFGQPC licence forbids ("no modifying, altering").
    ///
    /// Canonical equivalence, so search, copy and share are unaffected; the other faces (IndoPak,
    /// system) draw the decomposed form the same way they draw the composed one.
    ///
    /// Same output as the Foundation form this replaced (`contains` + `replacingOccurrences`, both
    /// non-literal), which is pinned by `AlefMaddaEquivalenceTests` over every hadith display string in
    /// the 17 packs and the Fortress of the Muslim. Those two Foundation calls compared composed
    /// character sequences with NFC normalization on every string, and they were 88% of the hadith
    /// text-block inflate in the profiler (the Reminder of the Day's pack parse alone spent 2 s of CPU
    /// in them; Phase 10.11). Their rule, kept here: a bare آ is swapped; an آ that is followed by a
    /// combining mark (a fatha, a shadda, a superscript alef) is one composed sequence with it and the
    /// needle never matched it, so it stays as written.
    var decomposingAlefMadda: String {
        // U+0622 is the two UTF-8 bytes D8 A2; a lead byte is never a continuation byte, so the pair
        // cannot occur inside any other scalar. Most strings leave here without an allocation.
        //
        // The search and the copying are libc's (memmem, then whole runs appended at once), not a
        // byte-at-a-time Swift loop (10.16): walking `unicodeScalars` and appending to a
        // `UnicodeScalarView` was still 58% of a hadith block's inflate once the Foundation search was
        // gone, and a byte loop of the app's own costs the same in a Debug build. Only the scalar AFTER
        // an آ is decoded, to ask whether it extends it.
        var text = self
        return text.withUTF8 { bytes -> String in
            guard let base = bytes.baseAddress, bytes.count >= 2,
                  memmem(base, bytes.count, Self.alefMaddaBytes, 2) != nil else { return self }
            var out: [UInt8] = []
            out.reserveCapacity(bytes.count + 8)
            var copied = 0                         // bytes[..<copied] are in `out` already
            var changed = false
            while copied + 2 <= bytes.count,
                  let hit = memmem(base + copied, bytes.count - copied, Self.alefMaddaBytes, 2) {
                let index = UnsafeRawPointer(hit) - UnsafeRawPointer(base)
                out.append(contentsOf: UnsafeBufferPointer(rebasing: bytes[copied..<index]))
                if Self.extendsComposedSequence(Self.scalar(in: bytes, at: index + 2)) {
                    out.append(0xD8); out.append(0xA2)
                } else {
                    out.append(0xD8); out.append(0xA7)   // ا
                    out.append(0xD9); out.append(0x93)   // U+0653
                    changed = true
                }
                copied = index + 2
            }
            guard changed else { return self }
            out.append(contentsOf: UnsafeBufferPointer(rebasing: bytes[copied...]))
            return String(decoding: out, as: UTF8.self)
        }
    }

    private static let alefMaddaBytes: [UInt8] = [0xD8, 0xA2]

    /// The scalar whose UTF-8 sequence starts at `index`, or nil at the end. The bytes come from a
    /// Swift string, so they are well formed; a malformed lead byte still answers nil rather than trap.
    private static func scalar(in bytes: UnsafeBufferPointer<UInt8>, at index: Int) -> Unicode.Scalar? {
        guard index < bytes.count else { return nil }
        let lead = bytes[index]
        var value: UInt32
        var continuationCount: Int
        switch lead {
        case 0x00...0x7F: return Unicode.Scalar(lead)
        case 0xC0...0xDF: value = UInt32(lead & 0x1F); continuationCount = 1
        case 0xE0...0xEF: value = UInt32(lead & 0x0F); continuationCount = 2
        case 0xF0...0xF7: value = UInt32(lead & 0x07); continuationCount = 3
        default: return nil
        }
        guard index + continuationCount < bytes.count else { return nil }
        for offset in 1...continuationCount {
            let continuation = bytes[index + offset]
            guard continuation & 0xC0 == 0x80 else { return nil }
            value = value << 6 | UInt32(continuation & 0x3F)
        }
        return Unicode.Scalar(value)
    }

    /// Whether `scalar` continues the composed character sequence of the base before it, the way
    /// Foundation's non-literal search groups them: the Grapheme_Extend scalars (every combining
    /// mark, the zero-width non-joiner, the variation selectors), the zero-width joiner and the emoji
    /// skin-tone modifiers. Nil (end of string) extends nothing.
    private static func extendsComposedSequence(_ scalar: Unicode.Scalar?) -> Bool {
        guard let scalar else { return false }
        if scalar.properties.isGraphemeExtend { return true }
        switch scalar.value {
        case 0x200D, 0x1F3FB...0x1F3FF: return true
        default: return false
        }
    }
}

extension Font {
    /// The app's Arabic font resolver. A real bundled face (Uthmani / Qiraat / IndoPak) renders as
    /// authored; the "Basic" sentinel resolves to the ROUNDED system face explicitly. A bare
    /// `.custom(sentinel, ...)` fell back to the DEFAULT design - the `fontDesign` environment never
    /// reaches `.custom` fonts - so Basic Arabic was the one text in the app that wasn't rounded.
    static func arabic(_ name: String, size: CGFloat) -> Font {
        name == Settings.systemArabicFontName
            ? .system(size: size, design: .rounded)
            : .custom(drawable(name), size: size)
    }

    /// The watch ships four of the phone's Arabic faces; one it lacks is drawn in Uthmani there, never in
    /// the system font a missing name falls back to.
    private static func drawable(_ name: String) -> String {
        #if os(watchOS)
        return Settings.drawableArabicFontName(name)
        #else
        return name
        #endif
    }

    /// `relativeTo` variant. The Basic branch keeps the fixed size (`.system(size:design:)` has no
    /// text-style anchor) - the trade for guaranteed rounding.
    static func arabic(_ name: String, size: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        name == Settings.systemArabicFontName
            ? .system(size: size, design: .rounded)
            : .custom(drawable(name), size: size, relativeTo: style)
    }

    /// A text style for Arabic in the system face, `scale` times larger (Islam Settings' Arabic size):
    /// the style itself at 1, so a screen that sets its Arabic at a style is unchanged until the slider
    /// moves. Larger, it is the style's point size at the device's text size, times `scale`.
    static func arabicStyle(_ style: Font.TextStyle, scale: CGFloat, weight: Font.Weight? = nil) -> Font {
        #if os(iOS)
        if scale > 1 {
            let point = UIFont.preferredFont(forTextStyle: style.uiKitStyle).pointSize
            return .system(size: (point * scale).rounded(), weight: weight ?? (style == .headline ? .semibold : .regular))
        }
        #endif
        return weight.map { Font.system(style).weight($0) } ?? Font.system(style)
    }
}

#if os(iOS)
extension Font.TextStyle {
    /// The UIKit style of the same name, for its point size at the device's text size.
    var uiKitStyle: UIFont.TextStyle {
        switch self {
        case .largeTitle: return .largeTitle
        case .title: return .title1
        case .title2: return .title2
        case .title3: return .title3
        case .headline: return .headline
        case .subheadline: return .subheadline
        case .callout: return .callout
        case .footnote: return .footnote
        case .caption: return .caption1
        case .caption2: return .caption2
        default: return .body
        }
    }
}
#endif

// MARK: - Quranic marks inside other text

/// Arabic that carries the mushaf's own marks (the wasl alef ٱ, the Uthmani sukoon, the small high and
/// low signs, the imalah dot, the open tanween) inside English prose or a label. The system face has no
/// proper glyphs for most of them and drew the wasl alef as a Latin-looking "Î" on Riwayat on the Page
/// (Abu, 2026-10-27: "why not use Arabic text?"), so a run carrying one is set in the Hafs Uthmani face
/// the app's Quran is drawn in, a little larger because that face draws small for its point size.
/// Plain Arabic (a term like جُمُعَة) keeps the system face, which draws it well.
enum QuranicInline {
    static let scale: CGFloat = 1.3

    static func isQuranicMark(_ value: UInt32) -> Bool {
        switch value {
        case 0x0671, 0x0656, 0x0657, 0x065C, 0x065E, 0x06D6...0x06ED, 0x08F0...0x08FF: return true
        default: return false
        }
    }

    fileprivate static func isArabic(_ value: UInt32) -> Bool {
        switch value {
        case 0x0600...0x06FF, 0x0750...0x077F, 0x08A0...0x08FF, 0xFB50...0xFDFF, 0xFE70...0xFEFF: return true
        default: return false
        }
    }

    /// A letter Urdu has and the Quran does not. A word with one is Urdu whatever signs it carries: بعینہٖ is
    /// written with the U+0656 that is an open tanween in the Quran's texts. Kurdish's ڤ and Kazakh's ڭ too.
    static func isUrduLetter(_ value: UInt32) -> Bool {
        switch value {
        case 0x0679, 0x067E, 0x0686, 0x0688, 0x0691, 0x0698, 0x06A4, 0x06A9, 0x06AD, 0x06AF, 0x06BE, 0x06C1...0x06C3, 0x06CC, 0x06D2, 0x06D3: return true
        default: return false
        }
    }

    /// Whether an article sets `words` in the system's face: the Arabic ones lack Urdu's, Persian's, Kurdish's and
    /// Kazakh's letters, and a word in two faces does not join (أڭادير, 2026-12-29). ں is not in `isUrduLetter`, being
    /// also the noon of a text whose dots are hidden (`ArabicRasm`); in an article it is Urdu's (ماں).
    static func isForeign(_ words: String) -> Bool {
        words.unicodeScalars.contains { isUrduLetter($0.value) || $0.value == 0x06BA }
    }

    /// The UTF-16 ranges of the Arabic runs in `text` that carry a Quranic mark. Words joined by a single
    /// space are one run, so a phrase is set in one face.
    ///
    /// - Parameter prose: the text around the Quran's words is in Arabic script too (`proseRanges`).
    static func ranges(in text: String, prose: Bool = AppLanguage.isArabicScript) -> [NSRange] {
        guard text.unicodeScalars.contains(where: { isQuranicMark($0.value) }) else { return [] }
        if prose { return proseRanges(in: text) }
        let scalars = Array(text.unicodeScalars)
        var result: [NSRange] = []
        var offset = 0
        var i = 0
        while i < scalars.count {
            guard isArabic(scalars[i].value) else {
                offset += scalars[i].utf16.count
                i += 1
                continue
            }
            let start = offset
            var marked = false
            while i < scalars.count {
                let value = scalars[i].value
                if isArabic(value) {
                    marked = marked || isQuranicMark(value)
                } else if !(value == 0x20 && i + 1 < scalars.count && isArabic(scalars[i + 1].value)) {
                    break
                }
                offset += scalars[i].utf16.count
                i += 1
            }
            if marked { result.append(NSRange(location: start, length: offset - start)) }
        }
        return result
    }

    /// `ranges` in Arabic or Urdu prose, where a run of Arabic script is the whole clause: one ٱلۡ put every word up to
    /// the next full stop in the mushaf's face, larger than its neighbours, في without its dots and صفحة ١٤ with a ring
    /// for a number (2026-12-24, some 1,800 sentences). Here a run is the Quran's words alone: those that carry its
    /// marks, and the vowelled words beside them (مِن رَّبِّهِمۡ), without the prose's comma.
    private static func proseRanges(in text: String) -> [NSRange] {
        var result: [NSRange] = []
        var run: NSRange?
        var runIsMarked = false
        func close() {
            if let run, runIsMarked { result.append(run) }
            run = nil
            runIsMarked = false
        }
        var start = 0, end = 0, offset = 0
        var marked = false, vowelled = false, urdu = false, inWord = false
        func closeWord() {
            guard inWord else { return }
            inWord = false
            guard !urdu, marked || vowelled, end > start else { return close() }
            // One space and nothing else since the word before: the same phrase.
            if let open = run, NSMaxRange(open) + 1 == start {
                run = NSRange(location: open.location, length: end - open.location)
            } else {
                close()
                run = NSRange(location: start, length: end - start)
            }
            runIsMarked = runIsMarked || marked
        }
        for scalar in text.unicodeScalars {
            let value = scalar.value
            let width = scalar.utf16.count
            switch value {
            case 0x060C, 0x061B, 0x061F, 0x06D4:
                // The comma, the semicolon, the question mark and Urdu's full stop end the phrase.
                closeWord()
                close()
            case _ where isArabic(value):
                if !inWord { (inWord, start, marked, vowelled, urdu) = (true, offset, false, false, false) }
                end = offset + width
                marked = marked || isQuranicMark(value)
                vowelled = vowelled || (0x064E...0x0650).contains(value) || value == 0x0653
                urdu = urdu || isUrduLetter(value)
            default:
                closeWord()
                if value != 0x20 { close() }
            }
            offset += width
        }
        closeWord()
        close()
        return result
    }

    /// Every Arabic run in `text`, marks or not: what an article's prose sets in an Arabic face
    /// (`ArabicInline`). Words joined by a single space are one run.
    static func arabicRuns(in text: String) -> [(range: NSRange, quranic: Bool)] {
        let scalars = Array(text.unicodeScalars)
        var result: [(NSRange, Bool)] = []
        var offset = 0
        var i = 0
        while i < scalars.count {
            guard isArabic(scalars[i].value) else {
                offset += scalars[i].utf16.count
                i += 1
                continue
            }
            let start = offset
            var marked = false
            while i < scalars.count {
                let value = scalars[i].value
                if isArabic(value) {
                    marked = marked || isQuranicMark(value)
                } else if !(value == 0x20 && i + 1 < scalars.count && isArabic(scalars[i + 1].value)) {
                    break
                }
                offset += scalars[i].utf16.count
                i += 1
            }
            result.append((NSRange(location: start, length: offset - start), marked))
        }
        return result
    }

    /// Whether `text` is mostly Arabic: a passage that IS Arabic, not prose quoting it.
    static func isMostlyArabic(_ text: String) -> Bool {
        var arabic = 0, other = 0
        for scalar in text.unicodeScalars where scalar.properties.isAlphabetic {
            if isArabic(scalar.value) { arabic += 1 } else { other += 1 }
        }
        return arabic > other
    }

    #if canImport(UIKit)
    /// The same over a UIKit string: each Quranic run takes the Uthmani face at its own size times `scale`.
    /// (Holding the lines to the text's own height to close the gap the taller face opens made TextKit
    /// overlap the lines, 2026-10-27; the slightly taller line is the lesser cost.)
    static func apply(to string: NSMutableAttributedString) {
        for range in ranges(in: string.string) {
            let size = (string.attribute(.font, at: range.location, effectiveRange: nil) as? UIFont)?.pointSize ?? 17
            guard let face = UIFont(name: Settings.bareUthmaniFontName(for: Settings.currentUthmaniFontName), size: size * scale) else { continue }
            string.addAttribute(.font, value: face, range: range)
        }
    }
    #endif
}

/// Arabic quoted inside an article's English (Abu, 2026-12-01: "when mentioning Arabic from the Quran
/// or Hadith especially when giving examples please make it bigger and use Arabic font. Do that for
/// all articles"). Every Arabic run, not only the ones carrying the mushaf's marks, is set in an Arabic
/// face and larger than the prose round it: the Uthmani face where the run carries a Quranic mark (the
/// system face cannot draw them), the reader's Islam face otherwise (Uthmani by default; Basic keeps
/// the system face, still larger). A paragraph that is itself Arabic is left as it is.
///
/// **Even lines (Abu, 2026-12-07: "whenever there's arabic in the text in uthmani or whatever it messes
/// up the size of the lines").** The Uthmani face declares a line box of 1.76 em, far taller than its
/// letters, so TextKit drew every line holding a quoted word much taller than the rest of its paragraph
/// (36 pt between baselines beside 24 pt), and a lone mark such as ـۡ did it as surely as a phrase. So
/// each run's INK is measured here (`InlineArabicInk`) and each paragraph that quotes Arabic carries one
/// line pitch for all its lines (`InlineArabicLines`), only as tall as its Arabic really reaches: a
/// paragraph whose Arabic fits the prose's own lines keeps the prose's spacing, one with taller words
/// opens every line a little, evenly. `SelectableTextView` lays such a paragraph out with those lines.
///
/// **The prose's own lines (Abu, 2026-12-29, on the Zakah Calculator's IN SHORT card: "this looks chopped ...
/// do not mess up the spacing between lines").** Evenly was still too far apart: one quoted ayah opened its
/// whole paragraph to a third more than English has. So the Arabic of a paragraph comes down in size to the
/// room its lines have (`fit`), to `smallestFit` at the least, and the lines stay the prose's.
///
/// **A mark on its own (Abu, 2026-12-07: "the sukoon isn't very clear").** A run that is one letter
/// carrying its marks (بۡ, or a mark on a tatweel, ـِ) is there to show the MARK, so it is set larger
/// still (`markScale`).
enum ArabicInline {
    /// The Uthmani and Islam faces draw small for their point size; the system face less so.
    static let scale: CGFloat = 1.42
    static let systemScale: CGFloat = 1.22
    /// A mark shown on its own letter: large enough to read the mark, still inside the prose's lines.
    static let markScale: CGFloat = 1.8
    /// How far the Arabic may come down to keep the prose's lines: still a little larger than the letters beside it.
    static let smallestFit: CGFloat = 0.8

    /// One letter (or a bare tatweel) and the marks on it: a mark shown as a specimen.
    static func isMarkSpecimen(_ run: String) -> Bool {
        var letters = 0
        var marks = 0
        for scalar in run.unicodeScalars {
            switch scalar.value {
            case 0x0640, 0x20: continue                       // tatweel, space
            case 0x064B...0x065F, 0x0670, 0x06D6...0x06ED, 0x08D3...0x08FF: marks += 1
            default: letters += 1
            }
        }
        return marks > 0 && letters <= 1
    }

    #if canImport(UIKit)
    static func apply(to string: NSMutableAttributedString) {
        guard !QuranicInline.isMostlyArabic(string.string) else { return }
        separateListedWords(in: string)
        let text = string.string
        let face = Settings.shared.islamArabicFace
        let nsText = text as NSString
        var runs: [NSRange] = []
        for run in QuranicInline.arabicRuns(in: text) {
            let size = (string.attribute(.font, at: run.range.location, effectiveRange: nil) as? UIFont)?.pointSize ?? 17
            let words = nsText.substring(with: run.range)
            let specimen = isMarkSpecimen(words)
            let lift = specimen ? markScale / scale : 1
            let font: UIFont?
            // A line of Urdu or Persian poetry in an English tafsir: the Arabic faces have no ی, ک or ہ, and a word in
            // two faces does not join. The system's draws all of it.
            if QuranicInline.isForeign(words) {
                font = UIFont.roundedSystemFont(ofSize: size * systemScale)
            } else if run.quranic {
                font = UIFont(name: Settings.bareUthmaniFontName(for: Settings.currentUthmaniFontName), size: size * scale * lift)
            } else if face == .basic {
                font = UIFont.roundedSystemFont(ofSize: size * systemScale * lift)
            } else {
                font = UIFont(name: face.fontName, size: size * scale * lift)
            }
            guard let font else { continue }
            string.addAttribute(.font, value: font, range: run.range)
            runs.append(run.range)
        }
        guard !runs.isEmpty else { return }
        seatLoneSigns(in: string)
        holdShortPhrasesTogether(runs, in: string)
        markInk(of: runs, in: string)
        evenLines(in: string, runs: runs)
    }

    /// The small signs after a name (ؐ ؑ ؒ ؓ ؔ) where no Arabic letter stands under them, "Ibn Masʿūd ؓ said".
    static func loneSigns(in text: String) -> [NSRange] {
        let units = Array(text.utf16)
        return units.indices.compactMap { index in
            guard (0x0610...0x0614).contains(units[index]) else { return nil }
            if index > 0, QuranicInline.isArabic(UInt32(units[index - 1])) { return nil }
            return NSRange(location: index, length: 1)
        }
    }

    /// Such a sign is a mark, made to float above a letter: on its own it took no room and was drawn over the word after
    /// it (Maarif-ul-Quran has some 3,800, 2026-12-26). Here it stands beside the name: the system's face, which every
    /// phone has it in, a little larger and lower, with room of its own, and never at the start of a line.
    private static func seatLoneSigns(in string: NSMutableAttributedString) {
        for sign in loneSigns(in: string.string) {
            let beside = max(0, sign.location - 1)
            let size = (string.attribute(.font, at: beside, effectiveRange: nil) as? UIFont)?.pointSize ?? 17
            string.addAttributes([.font: UIFont.systemFont(ofSize: size * 1.7), .kern: size * 0.85, .baselineOffset: size * -0.35],
                                 range: sign)
            if sign.location > 0, (string.string as NSString).character(at: beside) == 0x20 {
                string.replaceCharacters(in: NSRange(location: beside, length: 1), with: "\u{00A0}")
            }
        }
    }

    /// "قَالَ, قَالُوٓاْ and يَقُولُ": an English list of Arabic words. The bidi algorithm counts the comma
    /// between two Arabic words as part of one right-to-left stretch, so the list printed backwards,
    /// قَالُوٓاْ ,قَالَ (Abu's screenshot of the Words of the Quran key terms, 2026-12-08). A left-to-right
    /// mark after the comma (or semicolon) ends the stretch there. An Arabic comma (،) belongs to the
    /// Arabic and keeps its order.
    private static func separateListedWords(in string: NSMutableAttributedString) {
        let runs = QuranicInline.arabicRuns(in: string.string)
        guard runs.count > 1 else { return }
        let text = string.string as NSString
        var marks: [Int] = []
        for (first, next) in zip(runs, runs.dropFirst()) {
            let gap = NSRange(location: NSMaxRange(first.range), length: next.range.location - NSMaxRange(first.range))
            guard gap.length > 0 else { continue }
            let between = text.substring(with: gap)
            let separator = between.trimmingCharacters(in: .whitespaces)
            guard separator == "," || separator == ";", between.hasPrefix(separator) else { continue }
            marks.append(gap.location + 1)
        }
        // From the end, so each insertion leaves the offsets before it alone; the mark takes the
        // comma's attributes.
        for location in marks.reversed() {
            string.replaceCharacters(in: NSRange(location: location, length: 0), with: "\u{200E}")
        }
    }

    /// A quoted phrase of two or three words (بَعۡدَ مَا, إِلۡ يَاسِينَ, a root's ق و ل) stays on one line: the
    /// Words of the Quran split بَعۡدَ from مَا and إِلۡ from يَاسِينَ across lines. Its spaces become
    /// no-break spaces, which both Arabic faces draw as a space. A longer quotation may still wrap.
    private static func holdShortPhrasesTogether(_ runs: [NSRange], in string: NSMutableAttributedString) {
        let text = string.string as NSString
        for run in runs {
            let spaces = (run.location..<NSMaxRange(run)).filter { text.character(at: $0) == 0x20 }
            guard !spaces.isEmpty, spaces.count <= 2 else { continue }
            for location in spaces {
                string.replaceCharacters(in: NSRange(location: location, length: 1), with: "\u{00A0}")
            }
        }
    }

    /// How far each run's letters and marks really reach above and below the baseline.
    private static func markInk(of runs: [NSRange], in string: NSMutableAttributedString) {
        for range in runs {
            let line = CTLineCreateWithAttributedString(string.attributedSubstring(from: range) as CFAttributedString)
            let bounds = CTLineGetImageBounds(line, nil)
            guard !bounds.isNull, bounds.height.isFinite else { continue }
            let ink = InlineArabicInk(above: max(0, bounds.maxY), below: max(0, -bounds.minY))
            string.addAttribute(.inlineArabicInk, value: ink, range: range)
        }
    }

    /// The Arabic of a paragraph brought down to the room its lines have, all of it by as much as the tallest needs, so
    /// that it stays one size. A mark shown on its own letter is larger on purpose, and fitted by itself.
    private static func fit(_ runs: [NSRange], in string: NSMutableAttributedString, above: CGFloat, below: CGFloat) {
        func share(_ ink: InlineArabicInk) -> CGFloat {
            max(smallestFit, min(1, above / max(ink.above, 1), below / max(ink.below, 1)))
        }
        func shrink(_ range: NSRange, by share: CGFloat) {
            guard share < 1, let font = string.attribute(.font, at: range.location, effectiveRange: nil) as? UIFont,
                  let ink = string.attribute(.inlineArabicInk, at: range.location, effectiveRange: nil) as? InlineArabicInk else { return }
            string.addAttributes([.font: font.withSize(font.pointSize * share),
                                  .inlineArabicInk: InlineArabicInk(above: ink.above * share, below: ink.below * share)], range: range)
        }
        let text = string.string as NSString
        var words: [(range: NSRange, share: CGFloat)] = []
        for range in runs {
            guard let ink = string.attribute(.inlineArabicInk, at: range.location, effectiveRange: nil) as? InlineArabicInk else { continue }
            if isMarkSpecimen(text.substring(with: range)) { shrink(range, by: share(ink)) } else { words.append((range, share(ink))) }
        }
        guard let least = words.map(\.share).min() else { return }
        for word in words { shrink(word.range, by: least) }
    }

    /// One pitch for every line of each paragraph that quotes Arabic: the prose's own line height, or
    /// as much more as the paragraph's tallest Arabic needs to clear the lines above and below it.
    private static func evenLines(in string: NSMutableAttributedString, runs: [NSRange]) {
        let nsText = string.string as NSString
        var location = 0
        while location < nsText.length {
            let paragraph = nsText.paragraphRange(for: NSRange(location: location, length: 0))
            location = NSMaxRange(paragraph)
            let inside = runs.filter { NSIntersectionRange($0, paragraph).length > 0 }
            guard !inside.isEmpty else { continue }

            // The prose's face: the first character of the paragraph that is not Arabic.
            var proseFont: UIFont?
            var index = paragraph.location
            while index < NSMaxRange(paragraph), proseFont == nil {
                if !inside.contains(where: { NSLocationInRange(index, $0) }) {
                    proseFont = string.attribute(.font, at: index, effectiveRange: nil) as? UIFont
                }
                index += 1
            }
            guard let prose = proseFont else { continue }
            let spacing = (string.attribute(.paragraphStyle, at: paragraph.location, effectiveRange: nil) as? NSParagraphStyle)?
                .lineSpacing ?? 0

            let descent = -prose.descender
            // The tallest Latin ink above a baseline: the ascenders of l, h, k stand a little over the capitals.
            let rise = prose.capHeight + prose.pointSize * 0.05
            // The highest mark may stand this far into the room for the tails of the line above, which few letters use.
            let lean = prose.pointSize * 0.12
            fit(inside, in: string, above: prose.lineHeight - descent + spacing + lean, below: prose.lineHeight - rise + spacing + lean)

            var above: CGFloat = 0
            var below: CGFloat = 0
            for range in inside {
                guard let ink = string.attribute(.inlineArabicInk, at: range.location, effectiveRange: nil) as? InlineArabicInk
                else { continue }
                above = max(above, ink.above)
                below = max(below, ink.below)
            }
            // To a third of a point, a pixel of every iPhone: a whole one opened the lines by most of a point for nothing.
            let least = max(prose.lineHeight, above + descent - spacing - lean, below + rise - spacing - lean)
            let pitch = (least * 3).rounded(.up) / 3
            let lines = InlineArabicLines(pitch: pitch, baseline: pitch - descent, descent: descent,
                                          ascent: prose.ascender)
            string.addAttribute(.inlineArabicLines, value: lines, range: paragraph)
        }
    }
    #endif
}

/// How much larger than the English beside it each Arabic face is set, for letters of the same height. An
/// alif stands 0.64 em in Uthmani and 0.66 in IndoPak, 0.76 in Kufi and 0.98 in Hijazi (the system's:
/// 0.71): at one scale for all, Kufi and Hijazi towered over the words beside them and wrapped lines that
/// fit in the others.
enum ArabicFaceScale {
    static func of(_ name: String) -> CGFloat {
        if name == Settings.kufiFontName { return 1.04 }
        if Settings.isHijaziFontName(name) { return 0.92 }
        return 1.28
    }
}

#if canImport(UIKit)
/// A passage that IS Arabic (an Arabic tafsir, a surah's introduction): its words in the reader's Arabic
/// face, never the system's (Abu, 2026-12-15: "for all Arabic in Quran and Hadith make sure to stick to
/// Arabic font"). Only its words: the Uthmani face draws a number as an ayah's ring and the IndoPak face
/// draws a bracket as nothing, so numbers, brackets and quotation marks keep the system face.
enum ArabicPassage {
    /// Under `ArabicInline.scale`: whole pages are read at it, where that one lifts a word out of English.
    /// 1.2 in Uthmani, and as much in the others as makes their letters the same height.
    static func scale(_ name: String) -> CGFloat { ArabicFaceScale.of(name) * 0.94 }

    private static let letters = "\\u0610-\\u061A\\u061C-\\u061F\\u060C\\u0620-\\u065F\\u066E-\\u06DC\\u06DE-\\u06EF\\u06FA-\\u06FF\\u0750-\\u077F\\u08A0-\\u08FF\\uFB50-\\uFD3D\\uFE70-\\uFEFC"
    private static let words = try? NSRegularExpression(pattern: "[\(letters)]+(?: +[\(letters)]+)*")
    /// A quoted ayah: between the Quran's brackets, or in { } as as-Saadi has it.
    private static let quotes = try? NSRegularExpression(pattern: "﴿[^﴿﴾]*﴾|\\{[^{}]*\\}")

    /// The words of `text` that are the Quran's: the quoted ayahs, or the whole of a paragraph with no brackets that has the
    /// mushaf's own letters (an English tafsir sets each ayah on a line of its own).
    private static func ayahs(in text: String, whole: NSRange) -> [NSRange] {
        let quoted = quotes?.matches(in: text, range: whole).map(\.range) ?? []
        if quoted.isEmpty, text.unicodeScalars.contains(where: { $0.value == 0x0671 }) { return [whole] }
        return quoted
    }

    /// Whether a paragraph of a stored text is an ayah and nothing else. Asked before the text is written (`ArabicWriting`):
    /// after that the scholar's own words have the mushaf's sukoon too. A « » holds a hadith.
    static func isAyah(_ stored: String) -> Bool {
        stored.unicodeScalars.contains { QuranicInline.isQuranicMark($0.value) } && !stored.contains("«") && !stored.contains("﴿")
            && !stored.contains("{") && !stored.unicodeScalars.contains { $0.isASCII && $0.properties.isAlphabetic }
    }

    /// { } as ﴿ ﴾, the brackets as-Saadi's edition has instead of the Quran's own. It sets an ayah's number right against the
    /// ayah, {7}{خَتَمَ ٱللَّهُ}: the two get a space.
    static func bracketed(_ text: String) -> String {
        guard text.contains("{") else { return text }
        return text.replacingOccurrences(of: "}{", with: "} {").replacingOccurrences(of: "{", with: "﴿").replacingOccurrences(of: "}", with: "﴾")
    }

    /// Whether a face draws ﴿ and ﴾ itself: the Uthmani one with dots, IndoPak and Kufi do.
    private static func hasBrackets(_ face: String) -> Bool {
        guard face != Settings.systemArabicFontName, let font = UIFont(name: face, size: 17) else { return false }
        var signs: [UniChar] = [0xFD3E, 0xFD3F], glyphs: [CGGlyph] = [0, 0]
        return CTFontGetGlyphsForCharacters(font, &signs, &glyphs, 2)
    }

    /// Sets the words of `string`, whose plain text is `size` points. The faces have one weight, so a
    /// heading and a phrase in bold are thickened by a stroke.
    ///
    /// An ayah is set whole in the mushaf's face: Uthmani with its bare final yaa, or the reader's own IndoPak, Kufi or Hijazi,
    /// which have every sign of the Quran. Only the ayahs, since the prose has the mushaf's sukoon too (`ArabicWriting`), and
    /// taking each word with a sign in it for the Quran's set one sentence in two faces.
    ///
    /// Every ayah is marked (`.quotedAyah`) for the page to colour; `isAyah` says that the whole string is one.
    static func apply(to string: NSMutableAttributedString, size: CGFloat, face: String, isAyah: Bool = false) {
        let whole = NSRange(location: 0, length: string.length)
        let isSystem = face == Settings.systemArabicFontName
        let ayahFace = isSystem ? Settings.hafsUthmaniFontName : Settings.bareUthmaniFontName(for: face)
        var bold: [NSRange] = []
        string.enumerateAttribute(.font, in: whole) { value, range, _ in
            if let current = value as? UIFont, current.fontDescriptor.symbolicTraits.contains(.traitBold) { bold.append(range) }
        }
        let spoken = words?.matches(in: string.string, range: whole).map(\.range) ?? []
        var found: [NSRange] = []
        if !isSystem, let font = UIFont(name: face, size: size * scale(face)) {
            for range in spoken { string.addAttribute(.font, value: font, range: range) }
            found = spoken
        }
        // The system's face has no wasl alif: it drew ٱ as a Latin letter.
        let quoted = isAyah ? [whole] : ayahs(in: string.string, whole: whole)
        for ayah in quoted { string.addAttribute(.quotedAyah, value: true, range: ayah) }
        if ayahFace != face, let font = UIFont(name: ayahFace, size: size * scale(ayahFace)) {
            for ayah in quoted {
                for range in spoken {
                    let both = NSIntersectionRange(ayah, range)
                    guard both.length > 0 else { continue }
                    string.addAttribute(.font, value: font, range: both)
                    if isSystem { found.append(both) }
                }
            }
        }
        // The mushaf's face has no ﴿ ﴾, and each took the shape of what it stood beside: a pair could be two shapes.
        let bracketFace = hasBrackets(face) ? face : Settings.hafsUthmaniProseFontName
        if let font = UIFont(name: bracketFace, size: size * scale(bracketFace)) {
            let text = string.string as NSString
            for ayah in quoted where ayah.length > 1 && text.character(at: ayah.location) == 0xFD3F {
                string.addAttribute(.font, value: font, range: NSRange(location: ayah.location, length: 1))
                string.addAttribute(.font, value: font, range: NSRange(location: NSMaxRange(ayah) - 1, length: 1))
            }
        }
        for stretch in bold {
            for range in found {
                let both = NSIntersectionRange(stretch, range)
                if both.length > 0 { string.addAttribute(.strokeWidth, value: -2.2, range: both) }
            }
        }
    }
}

extension NSAttributedString.Key {
    /// On an ayah quoted in a scholar's words, brackets and all (`ArabicPassage`): the page gives it the accent.
    static let quotedAyah = NSAttributedString.Key("AlIslamQuotedAyah")
    /// On an Arabic run quoted in prose: how far its ink reaches (`InlineArabicInk`).
    static let inlineArabicInk = NSAttributedString.Key("AlIslamInlineArabicInk")
    /// On a paragraph that quotes Arabic: the one line pitch all its lines take (`InlineArabicLines`).
    static let inlineArabicLines = NSAttributedString.Key("AlIslamInlineArabicLines")
}

/// How far a quoted Arabic run's letters and marks reach above and below the baseline, in points.
final class InlineArabicInk: NSObject {
    let above: CGFloat
    let below: CGFloat

    init(above: CGFloat, below: CGFloat) {
        self.above = above
        self.below = below
    }

    // Compared by value: `SelectableTextView` re-sets its text only when the string really changed.
    override func isEqual(_ object: Any?) -> Bool {
        guard let other = object as? InlineArabicInk else { return false }
        return above == other.above && below == other.below
    }

    override var hash: Int { above.hashValue ^ below.hashValue }
}

/// The lines of a paragraph that quotes Arabic, all one height (see `ArabicInline`).
final class InlineArabicLines: NSObject {
    /// Every line's height, the spacing under it aside.
    let pitch: CGFloat
    /// From the top of a line to its baseline.
    let baseline: CGFloat
    /// How far the prose's own letters reach below the baseline.
    let descent: CGFloat
    /// How far they reach above it: all the text's first line needs over its baseline, unless its own
    /// Arabic stands taller.
    let ascent: CGFloat

    init(pitch: CGFloat, baseline: CGFloat, descent: CGFloat, ascent: CGFloat) {
        self.pitch = pitch
        self.baseline = baseline
        self.descent = descent
        self.ascent = ascent
    }

    override func isEqual(_ object: Any?) -> Bool {
        guard let other = object as? InlineArabicLines else { return false }
        return pitch == other.pitch && baseline == other.baseline && descent == other.descent && ascent == other.ascent
    }

    override var hash: Int { pitch.hashValue ^ baseline.hashValue ^ descent.hashValue }
}
#endif

extension Text {
    /// `text` as written, with any Arabic run that carries Quranic marks set in the Uthmani face
    /// (`QuranicInline`); `size` is the point size of the text around it. Built by concatenating
    /// segments, each with its own font: font runs in an `AttributedString` were not drawn (2026-10-27).
    init(quranicInline text: String, size: CGFloat, relativeTo style: Font.TextStyle = .body) {
        let found = QuranicInline.ranges(in: text)
        guard !found.isEmpty else {
            self.init(verbatim: text)
            return
        }
        let string = text as NSString
        let face = Font.custom(Settings.bareUthmaniFontName(for: Settings.currentUthmaniFontName), size: size * QuranicInline.scale, relativeTo: style)
        var result = Text(verbatim: "")
        var cursor = 0
        for range in found {
            if range.location > cursor {
                result = result + Text(verbatim: string.substring(with: NSRange(location: cursor, length: range.location - cursor)))
            }
            result = result + Text(verbatim: string.substring(with: range)).font(face)
            cursor = range.location + range.length
        }
        if cursor < string.length {
            result = result + Text(verbatim: string.substring(from: cursor))
        }
        self = result
    }
}

#if canImport(UIKit)
extension UIFont {
    /// The rounded system face. The `fontDesign` environment only reaches SwiftUI text, so the UIKit-drawn surfaces
    /// (the mushaf page, the share-image renderer) have to ask for the design themselves to match the rest of the app.
    static func roundedSystemFont(ofSize size: CGFloat, weight: UIFont.Weight = .regular) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = base.fontDescriptor.withDesign(.rounded) else { return base }
        return UIFont(descriptor: descriptor, size: size)
    }
}
#endif

extension Color {
    /// Creates a color from a 6-digit RGB hex string ("RRGGBB", leading "#" optional). Returns nil if invalid.
    init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let rgb = UInt64(s, radix: 16) else { return nil }
        self = Color(
            red: Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255
        )
    }

    /// 6-digit RGB hex string for this color.
    var hexString: String {
        #if canImport(UIKit)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a)
        let clamp = { (v: CGFloat) in Int(round(max(0, min(1, v)) * 255)) }
        return String(format: "%02X%02X%02X", clamp(r), clamp(g), clamp(b))
        #else
        return "000000"
        #endif
    }
}

struct CustomColorSchemeKey: EnvironmentKey {
    static let defaultValue: ColorScheme? = nil
}

extension EnvironmentValues {
    var customColorScheme: ColorScheme? {
        get { self[CustomColorSchemeKey.self] }
        set { self[CustomColorSchemeKey.self] = newValue }
    }
}

/// The twelve months of the Hijri year, in order.
///
/// One table, because three screens need it: the Hijri Calendar in the Adhan tab, the Hijri Date Converter, and
/// the Hijri reference page in Pillars. Each had its own hardcoded list, and only one of them carried the Arabic.
struct HijriMonth: Identifiable {
    var id: Int { number }

    /// 1...12, matching `Calendar(identifier: .islamicUmmAlQura)`'s month component.
    let number: Int
    /// The catalog's key: shown through `localizedDisplay`, which adds the marks in English ("Shaʿbān").
    let english: String
    let arabic: String
    /// The four sacred months (al-ashhur al-hurum), in which fighting is forbidden: Quran 9:36.
    let isSacred: Bool
    let note: String
}

extension HijriMonth {
    /// The months as an English date line writes them ("Jumādā I 13, 1448 AH"): the two pairs numbered, the
    /// way Apple's own Hijri dates do, and every name with its marks.
    static let englishDateNames = ["Muḥarram", "Ṣafar", "Rabīʿ I", "Rabīʿ II", "Jumādā I", "Jumādā II", "Rajab",
                                   "Shaʿbān", "Ramaḍān", "Shawwāl", "Dhul-Qaʿdah", "Dhul-Ḥijjah"]

    /// The same for a line with little room ("Jum. II 13, 1448 AH").
    static let shortEnglishDateNames = ["Muḥ.", "Ṣafar", "Rab. I", "Rab. II", "Jum. I", "Jum. II", "Rajab",
                                        "Shaʿb.", "Ram.", "Shaw.", "Dhul-Q.", "Dhul-Ḥ."]
}

extension DateFormatter {
    /// Gives an English Hijri formatter the app's month names in place of the system's "Shaʻban" and
    /// "Dhuʻl-Hijjah". Call it after the calendar and the locale are set; any other language keeps its own.
    func useMarkedHijriMonths() {
        guard locale.identifier.hasPrefix("en") else { return }
        monthSymbols = HijriMonth.englishDateNames
        standaloneMonthSymbols = HijriMonth.englishDateNames
        shortMonthSymbols = HijriMonth.shortEnglishDateNames
        shortStandaloneMonthSymbols = HijriMonth.shortEnglishDateNames
    }
}

let hijriMonths: [HijriMonth] = [
    HijriMonth(number: 1,  english: "Muharram",       arabic: "مُحَرَّم",        isSacred: true,  note: String(localized: "A sacred month. The Day of Ashura falls on the 10th.")),
    HijriMonth(number: 2,  english: "Safar",          arabic: "صَفَر",           isSacred: false, note: String(localized: "No worship is tied to this month, and there is no bad omen in it.")),
    HijriMonth(number: 3,  english: "Rabi al-Awwal",  arabic: "رَبِيع الأَوَّل",  isSacred: false, note: String(localized: "The month the Prophet ﷺ migrated to Madinah.")),
    HijriMonth(number: 4,  english: "Rabi al-Thani",  arabic: "رَبِيع الثَّانِي", isSacred: false, note: String(localized: "The second of the two Rabi months.")),
    HijriMonth(number: 5,  english: "Jumada al-Ula",  arabic: "جُمَادَى الأُولَى", isSacred: false, note: String(localized: "The first of the two Jumada months.")),
    HijriMonth(number: 6,  english: "Jumada al-Thani", arabic: "جُمَادَى الآخِرَة", isSacred: false, note: String(localized: "The second of the two Jumada months.")),
    HijriMonth(number: 7,  english: "Rajab",          arabic: "رَجَب",           isSacred: true,  note: String(localized: "A sacred month, standing alone between the others.")),
    HijriMonth(number: 8,  english: "Sha'ban",        arabic: "شَعبَان",         isSacred: false, note: String(localized: "The Prophet ﷺ fasted more in Sha'ban than in any month but Ramadan.")),
    HijriMonth(number: 9,  english: "Ramadan",        arabic: "رَمَضَان",        isSacred: false, note: String(localized: "The month of the obligatory fast, and the month the Quran was sent down.")),
    HijriMonth(number: 10, english: "Shawwal",        arabic: "شَوَّال",         isSacred: false, note: String(localized: "Eid al-Fitr is on the 1st, followed by the six recommended fasts.")),
    HijriMonth(number: 11, english: "Dhul Qi'dah",    arabic: "ذُو القَعدَة",     isSacred: true,  note: String(localized: "A sacred month, and one of the months of Hajj.")),
    HijriMonth(number: 12, english: "Dhul Hijjah",    arabic: "ذُو الحِجَّة",     isSacred: true,  note: String(localized: "A sacred month. Hajj is performed, and Eid al-Adha is on the 10th.")),
]

/// What sits between an ayah's last word and its number ornament wherever the two flow in one run
/// of text, so that a line can never OPEN with the number: the last word goes down with it (Abu,
/// 2026-11-30: "Never let an ayah number be the first thing on the next line. Either put the whole
/// ayah on one line or push the last word on the next line too but try ur best to always squeeze it
/// to one line").
///
/// Two forms, because the two text engines disagree (measured 2026-11-30, `Uthmani.ttf`):
///
/// - `string`, a no-break space, for text SwiftUI or CoreText breaks (`Text`, a drawn share card).
///   The Quranic faces draw it with their space glyph, so nothing gets wider.
/// - `tracked`, a space followed by a word joiner, for a run TextKit breaks and the app sets gap by
///   gap (the mushaf page, the tappable list text). TextKit will not break in front of the joiner,
///   and the space is an ordinary space, so it takes `.tracking` like every other gap. A no-break
///   space cannot do this job there: TextKit ignores tracking on U+00A0, so the gap would neither
///   stretch with a justified line nor close up in a tightened one (lines stopped short of the
///   margin with the number hugging its word). And the joiner cannot do the other job: CoreText's
///   own breaker ignores it and breaks after the space.
///
/// The renderers that set their own lines also TIGHTEN a line to keep the pair on it before they
/// let it wrap: the mushaf page (`MushafPageComposer.balanceParagraph`), the tappable list text
/// (`AyahNumberSqueeze`) and the word-by-word study rows.
enum AyahNumberGlue {
    static let string = "\u{00A0}"
    static let tracked = " \u{2060}"
    /// The word joiner that follows the glue's space in a `tracked` run.
    static let joiner: UInt16 = 0x2060
    /// The number as it trails its ayah in text SwiftUI breaks: the glue, then the digits.
    static func suffix(_ arabicNumber: String) -> String { string + arabicNumber }
    /// The number that closes ayah `id`'s Arabic: Arabic-Indic digits, which the Quran faces ring as
    /// the mushaf's medallion, or with English Ayah Numbers on, the digits a reader of English knows
    /// between the ornate Quranic brackets, "﴿22﴾" (Abu, 2026-12-01: "a setting off by default where
    /// instead of at the end of an ayah in arabic its arabic make it english"). The brackets keep the
    /// end of the ayah marked once the ring is gone; the Hafs face has none, so they come from the
    /// system's Arabic face, the right way round in a right-to-left line (logical order U+FD3F, the
    /// number, U+FD3E). `western` is passed by the composers that run off the main thread.
    static func number(_ id: Int, western: Bool = Settings.shared.westernAyahNumbers) -> String {
        western ? "\u{FD3F}\(id)\u{FD3E}" : arabicNumberString(from: id)
    }
    /// The same for a run TextKit breaks and the app tracks.
    static func trackedSuffix(_ arabicNumber: String) -> String { tracked + arabicNumber }
    /// Whether the character at `index` of a `tracked` run is a space a line may break at: a space,
    /// and not the glue's (which the joiner follows).
    static func isBreakableSpace(_ text: NSString, at index: Int) -> Bool {
        guard text.character(at: index) == 0x20 else { return false }
        return index + 1 >= text.length || text.character(at: index + 1) != joiner
    }
    /// The least a word gap keeps of its font's own space when a line is tightened to hold an ayah's
    /// number. Below this share of the bare space the words start to read as one.
    static let squeezeFloor: CGFloat = 0.62
}

func arabicNumberString(from number: Int) -> String {
    let arabicNumbers = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]
    return String(number).map { ch -> String in
        guard let digit = ch.wholeNumberValue, digit >= 0, digit <= 9 else { return String(ch) }
        return arabicNumbers[digit]
    }.joined()
}

/// Which numbers an Arabic face can draw in Arabic-Indic digits.
///
/// The Quran faces (the KFGQPC Hafs face, its Warsh twin and the retired Qiraat face) draw a number
/// as the end-of-ayah medallion, and they carry one medallion per NUMBER, only as far as the Quran
/// needs: the longest surah has 286 ayahs. A bigger number has no medallion of its own and the face
/// breaks it into two rings side by side ("٢٨" and "٨" for 288). Ayah, surah and Name numbers never
/// get there; a hadith book's chapter count can (the Musnad had 1,287 sections on 2026-11-10; Abu,
/// 2026-11-12: "if there's something bigger than 286 then use another font for Arabic numbers").
/// The other faces (IndoPak, Kufi, Hijazi, the system face) write plain digits of any length.
///
/// A site that sets a number of no fixed ceiling in the Arabic face asks `draws` first and sets
/// the number in the system face when the answer is no.
enum ArabicNumberFace {
    /// The last number the medallion faces ring whole.
    static let medallionLimit = 286

    static func draws(_ number: Int, in fontName: String) -> Bool {
        guard fontName.hasPrefix("KFGQPC") else { return true }
        return (0...medallionLimit).contains(number)
    }
}

/// Tashkeel (U+064B...U+065F), the Quran's annotation signs (U+06D6...U+06ED), the dagger alif, the high hamza, and
/// the open tanweens a copied ayah carries (U+08F0...U+08F2, `QuranSigns`).
/// A range test, not a `Set`: with Hide Tashkeel on this is asked for every letter of every Arabic line drawn.
private func isQuranStripScalar(_ scalar: UnicodeScalar) -> Bool {
    switch scalar.value {
    case 0x064B...0x065F, 0x06D6...0x06ED, 0x0670, 0x0674, 0x08F0...0x08F2: return true
    default: return false
    }
}

extension String {
    /// Whether the text carries any Arabic-script characters - drives script-aware search across the app
    /// (an Arabic query is only ever found in an Arabic field, a Latin one only in the English). Lives here
    /// with the other Arabic string utilities so every screen that searches (Quran, Hadith, Letters, 99
    /// Names, Duas, Adhkar) shares one definition.
    var containsArabicScript: Bool {
        unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) || (0x0750...0x077F).contains($0.value) || (0x08A0...0x08FF).contains($0.value) }
    }

    /// Latin letters with accents folded to their plain letters, and the transliteration marks for 'ayn
    /// and hamza dropped: "Sunan Abī Dāwūd" reads "Sunan Abi Dawud", "Ṣaḥīḥ" reads "Sahih", "Jāmiʿ"
    /// reads "Jami". References and names are often written, or pasted, in academic transliteration,
    /// while every book name, alias and translation the searches match against is spelled plainly
    /// (Abu, 2026-09-29: "allow me to search this up with diacritics, so strip it"). Arabic script, and
    /// everything else outside the Latin blocks, passes through untouched: the Arabic folds decide what
    /// their own marks mean, and some of them (hamza) have to keep them. See `LatinFold`.
    var foldingLatinDiacritics: String {
        // Most text has nothing to fold; say so without building a copy.
        guard unicodeScalars.contains(where: LatinFold.affects) else { return self }
        var out = String.UnicodeScalarView()
        out.reserveCapacity(unicodeScalars.count)
        for scalar in unicodeScalars where !LatinFold.isDropped(scalar) {
            out.append(LatinFold.base(scalar) ?? scalar)
        }
        return String(out)
    }

    /// Every script's decimal digits as 0 to 9: Arabic (٣), Persian and Urdu (۳), and, since 2026-12-25,
    /// Bangla, Hindi, Tamil and Malayalam too. Their keyboards type their own digits, and an amount typed
    /// that way in the zakah calculator counted as nothing. Everything else passes through untouched.
    var normalizingArabicIndicDigitsToWestern: String {
        guard unicodeScalars.contains(where: { !$0.isASCII }) else { return self }
        var out = String.UnicodeScalarView()
        out.reserveCapacity(unicodeScalars.count)
        for scalar in unicodeScalars {
            if !scalar.isASCII, scalar.properties.numericType == .decimal,
               let value = scalar.properties.numericValue, let digit = UnicodeScalar(0x30 + UInt32(value)) {
                out.append(digit)
            } else {
                out.append(scalar)
            }
        }
        return String(out)
    }

    var removingArabicDiacriticsAndSigns: String {
        var out = String.UnicodeScalarView()
        out.reserveCapacity(unicodeScalars.count)

        for scalar in unicodeScalars {
            switch scalar.value {
            case 0x0671: // ٱ  hamzatul-wasl
                out.append(UnicodeScalar(0x0627)!)
            default:
                if !isQuranStripScalar(scalar) { out.append(scalar) }
            }
        }
        return String(out)
    }

    var removingArabicSukoon: String {
        String(unicodeScalars.filter { $0.value != 0x0652 })
    }

    /// Replaces the ayah-search operator characters (`# ^ % $ & | !`) with spaces. The search parser
    /// consumes these as operators, so they must be removed before the residual text is matched against
    /// (or highlighted within) ayah content - otherwise a query like `#الله` keeps the `#`, never matches
    /// the source, and nothing highlights. Operators become spaces (not deleted) to preserve word breaks.
    var removingAyahSearchOperators: String {
        // The operators are all ASCII, so one byte scan decides whether anything changes; the source
        // texts this folds (ayah and hadith tokens, gloss words) almost never carry one, and the old
        // form allocated a Set and rebuilt every string regardless (13% of the lexicon build).
        guard utf8.contains(where: Self.isAyahSearchOperatorByte) else { return self }
        var out = String.UnicodeScalarView()
        out.reserveCapacity(unicodeScalars.count)
        for scalar in unicodeScalars {
            out.append(scalar.isASCII && Self.isAyahSearchOperatorByte(UInt8(scalar.value)) ? " " : scalar)
        }
        return String(out)
    }

    /// `# ^ % $ & | ! =`, the ayah search operators.
    private static func isAyahSearchOperatorByte(_ byte: UInt8) -> Bool {
        switch byte {
        case 0x23, 0x5E, 0x25, 0x24, 0x26, 0x7C, 0x21, 0x3D: return true
        default: return false
        }
    }

    var removingSilentArabicLettersForSearch: String {
        // The same grapheme walk and the same per-cluster decisions as before (2026-10-03, Phase 10.1):
        // only the bookkeeping changed. Each cluster used to become a `String` and an `Array` of its
        // scalars and then take six `contains` passes; the index build ran this four times per ayah,
        // and it was the single largest slice of that build in the profiler. The cluster's scalars are
        // read in place, once, and appended as scalars (the same string: `String.append(Character)`
        // and appending the character's scalars produce identical contents).
        var out = String.UnicodeScalarView()
        out.reserveCapacity(unicodeScalars.count)

        for cluster in self {
            let scalars = cluster.unicodeScalars
            var base: UInt32 = 0
            var hasStandardSukoon = false
            var hasDaggerAlif = false
            var hasShadda = false
            var hasUthmaniSukoon = false
            var hasArabicVowel = false
            for scalar in scalars {
                let v = scalar.value
                if base == 0, (0x0621...0x064A).contains(v) || v == 0x0671 { base = v }
                switch v {
                case 0x0652: hasStandardSukoon = true
                case 0x0670: hasDaggerAlif = true
                case 0x0651: hasShadda = true
                case 0x06E1: hasUthmaniSukoon = true
                case 0x064E, 0x064F, 0x0650, 0x064B, 0x064C, 0x064D, 0x0656, 0x0657, 0x065A, 0x065E, 0x08F0...0x08F2:
                    hasArabicVowel = true
                default: break
                }
            }
            guard base != 0 else {
                out.append(contentsOf: scalars)
                continue
            }

            // ٱ (hamzatul-wasl) is KEPT - `cleanSearch` folds it to a plain ا downstream. Dropping the
            // whole cluster here made the silent-lane blob start "لذين" instead of "الذين", so every
            // silent-letter query beginning with ال missed for a reason users could never see.

            switch base {
            case 0x0627, 0x0648, 0x064A, 0x0649:
                if hasStandardSukoon && !hasUthmaniSukoon {
                    continue
                }
            case 0x0644:
                if hasStandardSukoon {
                    continue
                }
            default:
                break
            }

            if base == 0x0648, hasDaggerAlif, !hasArabicVowel, !hasShadda, !hasStandardSukoon, !hasUthmaniSukoon {
                continue
            }

            out.append(contentsOf: scalars)
        }

        return String(out)
    }

    /// Search twin of the mushaf's alif al-wiqaya: every whitespace-delimited token ending in "وا"
    /// loses that final silent alif (ءامنوا → ءامنو, وعملوا → وعملو). Applied to the ALREADY FOLDED
    /// corpus lane AND the folded query alike, so spellings with the alif, without it, or mixing
    /// both converge to identical bytes - the mushaf-sukoon fold above can't do that for queries,
    /// which carry no sukoon marks. Runs only on folded search text; NEVER fold this into the
    /// highlighter's per-cluster normalization, where a context-sensitive rule desyncs its index map.
    var removingAlifWiqayaForSearch: String {
        guard contains("وا") else { return self }
        var out = ""
        out.reserveCapacity(count)
        var token = ""

        func flushToken() {
            if token.hasSuffix("وا") {
                token.removeLast()
            }
            out += token
            token = ""
        }

        for character in self {
            if character == " " {
                flushToken()
                out.append(" ")
            } else {
                token.append(character)
            }
        }
        flushToken()

        return out
    }

    /// Search-lane twin of the dagger alif: the mushaf writes some long-a sounds as a superscript alef
    /// (يَٰنِسَآءَ, إِبۡرَٰهِـۧمَ). `cleanSearch` folds that dagger into a full ا - matching a typed
    /// "يانساء" / "ابراهيم" - and THIS fold removes it instead, matching the equally common typed
    /// spellings that omit the alif ("ينساء" / "ابرهيم"). Run it on the RAW text BEFORE `cleanSearch`
    /// (afterwards the dagger is already a full ا) and index both lanes so either spelling finds the ayah.
    var removingDaggerAlifForSearch: String {
        guard unicodeScalars.contains(where: { $0.value == 0x0670 }) else { return self }
        return String(unicodeScalars.filter { $0.value != 0x0670 })
    }

    /// Query-side twin of the mushaf's attached vocative: the Uthmani script writes "يا + noun" as ONE
    /// word (يَٰنِسَآءَ, يَٰٓأَيُّهَا), so a typed "يا نساء" can never substring-match the folded corpus,
    /// where the يا is glued to the word it calls. Joining a standalone folded "يا" token onto the token
    /// after it converges the typed form with the mushaf's. Whole tokens only - a word merely ENDING in
    /// "يا" (الدنيا) is untouched. Applied to FOLDED QUERIES as an additional lane, never to corpus blobs
    /// (which carry no standalone يا) and never inside the highlighter's per-cluster fold, where any
    /// context-sensitive rule desyncs its index map.
    var joiningVocativeYaForSearch: String {
        guard contains("يا ") else { return self }
        let tokens = split(separator: " ", omittingEmptySubsequences: true)
        var out: [String] = []
        out.reserveCapacity(tokens.count)
        var index = 0
        while index < tokens.count {
            if tokens[index] == "يا", index + 1 < tokens.count {
                out.append("يا" + tokens[index + 1])
                index += 2
            } else {
                out.append(String(tokens[index]))
                index += 1
            }
        }
        return out.joined(separator: " ")
    }

    /// Whether the text carries a BARE hamza (ء) - the one the reader has to go out of their way to
    /// type, and therefore the one that should mean something. Seated hamzas (أ إ آ ؤ ئ) don't count:
    /// they come along for free with ordinary spellings.
    var containsBareHamza: Bool {
        unicodeScalars.contains { $0.value == 0x0621 }
    }

    /// The dagger-alif variants a corpus text has to be checked against, deduplicated. The mushaf writes
    /// some long-a sounds as a superscript alef; the main fold turns it into a full ا and this pairs that
    /// with the spelling that omits it, which is the same two-lane treatment the search index uses.
    var arabicDaggerVariantsForSearch: [String] {
        let dropped = removingDaggerAlifForSearch
        return dropped == self ? [self] : [self, dropped]
    }

    /// The text with every dotted letter swapped for its dotless skeleton (`ArabicRasm.dotless`),
    /// scalar by scalar: the harakat stay where they are and the UTF-16 length never changes.
    ///
    /// It used to map whole Characters, which only matched a letter with no mark on it: with the
    /// tashkeel shown, 110,383 of the Hafs text's 124,850 dotted letters kept their dots, and every
    /// alef + maddah (U+0627 U+0653, canonically equal to the key "آ") collapsed to a bare alef,
    /// deleting the maddah 2,872 times and shortening the string, which is what crashed page mode
    /// (Quality Guide C1, A1).
    var removingArabicDots: String {
        var scalars = String.UnicodeScalarView()
        scalars.reserveCapacity(unicodeScalars.count)
        var previous: Unicode.Scalar?
        for scalar in unicodeScalars {
            scalars.append(ArabicRasm.dotless(scalar, after: previous))
            previous = scalar
        }
        return String(scalars)
    }
    
    func removeDiacriticsFromLastLetter() -> String {
        guard !isEmpty else { return self }

        let shaddah = UnicodeScalar(0x0651)!
        let scalars = Array(unicodeScalars)
        var idx = scalars.count
        var trailingShaddahCount = 0
        var removedNonShaddah = false

        // Remove trailing Arabic marks from final letter cluster, but keep shaddah.
        while idx > 0, isQuranStripScalar(scalars[idx - 1]) {
            if scalars[idx - 1] == shaddah {
                trailingShaddahCount += 1
            } else {
                removedNonShaddah = true
            }
            idx -= 1
        }

        guard removedNonShaddah else { return self }

        var out = String.UnicodeScalarView()
        out.reserveCapacity(idx + trailingShaddahCount)
        for scalar in scalars[0..<idx] { out.append(scalar) }
        for _ in 0..<trailingShaddahCount { out.append(shaddah) }
        return String(out)
    }

    subscript(_ r: Range<Int>) -> Substring {
        let lower = Swift.max(0, Swift.min(r.lowerBound, count))
        let upper = Swift.max(lower, Swift.min(r.upperBound, count))
        let start = index(startIndex, offsetBy: lower, limitedBy: endIndex) ?? endIndex
        let end = index(startIndex, offsetBy: upper, limitedBy: endIndex) ?? endIndex
        return self[start..<end]
    }
}

// MARK: - Spelling fold (romanized Arabic names)

/// One forgiving comparison for every list of ROMANIZED ARABIC NAMES the app searches: the 114
/// surahs, the Names of Allah, the reciters (Abu, 2026-09-20: "Rahman versus Rahmaan ... Ayoub,
/// Ayyoub, Ayub"). There is no standard romanization, so the same name arrives as Yasin, Yaseen,
/// Ya-Sin and Yacine, and a plain substring test only knows the one spelling the data happens to
/// carry. Enumerating spellings by hand cannot keep up with that; folding BOTH sides to one key can.
///
/// Two keys, tried in order, and ONLY when the ordinary search found nothing, so a query that works
/// today returns exactly what it returned before:
///
///  1. `key`: every vowel run becomes one "a", so length and quality stop mattering (Rahman,
///     Rahmaan, Rehman; Yusuf, Yousef, Yoosuf), while the consonants and their ORDER still do.
///  2. `skeleton`: the vowels go entirely, which also forgives an elided one (Baqra for Baqarah).
///
/// Both keys fold the consonants people swap: q/k/c, dh/z, th/s, kh/h, gh/g/j, v/w, ph/f, doubled
/// letters, and a trailing h (Baqarah, Baqara). `y` and `w` count as vowels except at the start of
/// a word, which is what makes Layl/Lail, Quraysh/Quraish, Kawthar/Kausar/Kevser and Maryam/Mariam
/// meet. Different NAMES for one thing (Bara'ah for at-Tawbah) are not spelling and cannot be
/// folded: those live in the curated tables next to each list.
///
/// A match must be a whole word, or the START of one (so it still works while typing): never an
/// arbitrary substring, because a key this lossy is short, and "ab" sits inside half the list.
enum SpellingFold {
    private static let articles: Set<String> = [
        "al", "el", "ul", "il", "ar", "as", "ash", "at", "ath", "ad", "adh", "an", "az", "ats", "adz"
    ]
    private static let vowels: Set<Character> = ["a", "e", "i", "o", "u"]
    /// Longest first: a digraph has to be read before either of its letters is.
    private static let consonantFolds: [(String, String)] = [
        ("ph", "f"), ("ck", "k"), ("dh", "z"), ("th", "s"), ("kh", "h"), ("gh", "j"), ("sh", "$"),
        ("q", "k"), ("c", "k"), ("g", "j"), ("v", "w")
    ]

    /// The words of `text`: lowercased, accents stripped, apostrophes dropped (they are a letter in
    /// some romanizations and nothing in others), split on anything that is not a letter or digit.
    private static func words(_ text: String) -> [String] {
        var plain = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).lowercased()
        plain = plain.replacingOccurrences(of: "\u{131}", with: "i")   // Turkish dotless i is not an accent
        var out: [String] = []
        var current = ""
        for character in plain {
            if character == "'" || character == "\u{2019}" || character == "\u{2018}" || character == "`"
                || character == "\u{2BF}" || character == "\u{2BE}" { continue }
            if character.isLetter || character.isNumber {
                current.append(character)
            } else if !current.isEmpty {
                out.append(current)
                current = ""
            }
        }
        if !current.isEmpty { out.append(current) }
        return out
    }

    private static func foldWord(_ word: String, keepVowels: Bool) -> String {
        var folded = word
        for (from, to) in consonantFolds {
            folded = folded.replacingOccurrences(of: from, with: to)
        }
        var out = ""
        var previous: Character?
        let characters = Array(folded)
        for (index, character) in characters.enumerated() {
            // y and w lead a syllable only at the very start of a word; anywhere else they are the
            // tail of a diphthong or a glide, and romanizations disagree about writing them at all.
            let isVowel = vowels.contains(character) || ((character == "y" || character == "w") && index > 0)
            let symbol: Character = isVowel ? "a" : character
            if symbol == previous { continue }   // doubled letters and vowel runs collapse alike
            previous = symbol
            if isVowel, !keepVowels, !out.isEmpty { continue }   // the skeleton keeps only a leading vowel
            out.append(symbol)
        }
        // Baqarah / Baqara, Nuh / Nu: a closing h after a vowel is written by some and not others.
        if out.hasSuffix(keepVowels ? "ah" : "h"), out.count > 2 { out.removeLast() }
        return out
    }

    /// The words of a NAME, articles dropped: they are assimilated, glued or omitted at will.
    private static func nameWords(_ name: String) -> [String] {
        let all = words(name)
        return all.count > 1 ? all.filter { !articles.contains($0) } : all
    }

    /// `foldWord(_:keepVowels: true)` with each vowel run kept as its CLASS instead of "a", for the
    /// as-you-type tier: a is A; i and y are I; o, u and w are U; e is E, which is either a or i
    /// (Rehman, Ebrahim). A run is classed by its first letter ("ou" is U, "ai" is A). One symbol
    /// per symbol of the key, so a prefix of one is a prefix of the other.
    fileprivate static func classedWord(_ word: String) -> String {
        var folded = word
        for (from, to) in consonantFolds {
            folded = folded.replacingOccurrences(of: from, with: to)
        }
        var out = ""
        var previous: Character?
        var inRun = false
        for (index, character) in folded.enumerated() {
            let isVowel = vowels.contains(character) || ((character == "y" || character == "w") && index > 0)
            if isVowel {
                if inRun { continue }
                inRun = true
                let symbol: Character
                switch character {
                case "a": symbol = "A"
                case "e": symbol = "E"
                case "i", "y": symbol = "I"
                default: symbol = "U"
                }
                out.append(symbol)
                previous = symbol
            } else {
                inRun = false
                if character == previous { continue }
                previous = character
                out.append(character)
            }
        }
        // The key's closing-h rule: a final h after a vowel is written by some and not others.
        if out.count > 2, out.hasSuffix("h"), let vowel = out.dropLast().last, "AEIU".contains(vowel) {
            out.removeLast()
        }
        return out
    }

    /// Whether `typed` is the start of `name`, both classed: consonants must be equal and vowels of
    /// one class, except that E meets A or I.
    fileprivate static func startsClassed(_ name: String, with typed: String) -> Bool {
        guard typed.count <= name.count else { return false }
        for (a, b) in zip(typed, name) where a != b {
            guard (a == "E" && (b == "A" || b == "I")) || (b == "E" && (a == "A" || a == "I")) else { return false }
        }
        return true
    }

    /// Everything a query could be the start of, precomputed per name: each word, and the run of
    /// words from each word onward glued together (so "abdelbaset" meets "Abdul Basit").
    struct Entry: Equatable {
        fileprivate let keyed: [String]
        fileprivate let skeletons: [String]
        /// The keyed forms with their vowels classed (`classedWord`), for the prefix tier only.
        fileprivate let classed: [String]

        init(names: [String]) {
            var keyed = Set<String>()
            var skeletons = Set<String>()
            var classed = Set<String>()
            func forms(of name: String, _ fold: (String) -> String) -> [String] {
                let raw = SpellingFold.nameWords(name)
                let parts = raw.map(fold)
                var out = parts.indices.flatMap { [parts[$0], parts[$0...].joined()] }
                // An article glued onto the word ("Alafasy"): also reachable without it ("Afasy").
                for (index, word) in raw.enumerated() where word.count >= 6 && (word.hasPrefix("al") || word.hasPrefix("el")) {
                    let bare = fold(String(word.dropFirst(2)))
                    out.append(bare)
                    out.append(([bare] + parts[(index + 1)...]).joined())
                }
                return out.filter { $0.count >= 2 }
            }
            for name in names {
                keyed.formUnion(forms(of: name) { SpellingFold.foldWord($0, keepVowels: true) })
                skeletons.formUnion(forms(of: name) { SpellingFold.foldWord($0, keepVowels: false) })
                classed.formUnion(forms(of: name, SpellingFold.classedWord))
            }
            // Sorted: a Set's order is not stable, and rows that hold an entry compare with `==`.
            self.keyed = keyed.sorted()
            self.skeletons = skeletons.sorted()
            self.classed = classed.sorted()
        }
    }

    /// A query folded once, then asked about many entries.
    struct Query {
        fileprivate let keyed: [String]
        fileprivate let skeletons: [String]
        fileprivate let classed: [String]
        /// Letters typed, all words together: a long query whose skeleton is two letters says little.
        fileprivate let letters: Int

        /// `nil` when the text has nothing foldable to say (digits only, Arabic script, too short).
        init?(_ text: String) {
            let parts = SpellingFold.words(text)
            guard !parts.isEmpty, parts.contains(where: { $0.contains(where: \.isLetter) }),
                  parts.joined().allSatisfy({ $0.isASCII }) else { return nil }
            var forms = [parts]
            if parts.count > 1, let first = parts.first, SpellingFold.articles.contains(first) {
                forms.append(Array(parts.dropFirst()))
            }
            // A glued, unassimilated article ("alrahman" for ar-Rahman): try the rest of the word too.
            if parts.count == 1, let only = parts.first, only.count >= 5,
               only.hasPrefix("al") || only.hasPrefix("el") {
                forms.append([String(only.dropFirst(2))])
            }
            // `c` has no one reading: k in "Mecca", j in the Turkish "Cuma" and "Casiye", s in the
            // French "Yacine"; "ch" is sh in "Rachid" and kh in the older Indonesian "Ichlas". Picking
            // one sent "cebbar" to al-Kabeer instead of al-Jabbar, so a query with a c is asked every
            // way and the match tiers decide. Names themselves keep the plain reading (c as k).
            forms = forms.flatMap { form -> [[String]] in
                guard form.contains(where: { $0.contains("c") }) else { return [form] }
                var readings: [[String]] = []
                for digraph in ["sh", "kh"] {
                    for single in ["k", "j", "s"] {
                        let reading = form.map {
                            $0.replacingOccurrences(of: "ch", with: digraph).replacingOccurrences(of: "c", with: single)
                        }
                        if !readings.contains(reading) { readings.append(reading) }
                    }
                }
                return readings
            }
            func fold(_ word: (String) -> String) -> [String] {
                var seen = Set<String>()
                return forms.map { $0.map(word).joined() }
                    .filter { $0.count >= 2 && seen.insert($0).inserted }
            }
            keyed = fold { SpellingFold.foldWord($0, keepVowels: true) }
            skeletons = fold { SpellingFold.foldWord($0, keepVowels: false) }
            classed = fold(SpellingFold.classedWord)
            letters = parts.joined().count
            guard !keyed.isEmpty || !skeletons.isEmpty else { return nil }
        }
    }

    enum Strength: Int, Comparable {
        case skeletonPrefix, skeletonExact, keyPrefix, keyExact
        static func < (lhs: Strength, rhs: Strength) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    static func strength(of query: Query, in entry: Entry) -> Strength? {
        if query.keyed.contains(where: entry.keyed.contains) { return .keyExact }
        // The as-you-type tier compares vowels by class. With every vowel read as "a", "musa" was
        // the start of al-Masad, al-Mathani and al-Masabih, so a prophet's name listed five surahs
        // it has nothing to do with. The exact tiers stay vowel-blind: Rahmaan IS Rahman.
        // A prefix this short would be the start of everything.
        if query.classed.contains(where: { typed in
            typed.count >= 3 && entry.classed.contains { SpellingFold.startsClassed($0, with: typed) }
        }) {
            return .keyPrefix
        }
        var best: Strength?
        for needle in query.skeletons {
            // Two consonants are all "ayyub" and "abu" have in common once the vowels go: a
            // skeleton that short only counts for a query about as short.
            if entry.skeletons.contains(needle), needle.count >= 3 || query.letters <= 3 { return .skeletonExact }
            if needle.count >= 3, entry.skeletons.contains(where: { $0.hasPrefix(needle) }) { best = .skeletonPrefix }
        }
        return best
    }

    /// The items the fold finds, best tier only: when some name IS the query once folded, a merely
    /// similar start is noise ("ayub" is Ayyub, not also Abu and Abdul). Order within the tier is
    /// the caller's own.
    static func matches<Item>(_ text: String, in items: [Item], entry: (Item) -> Entry) -> [Item] {
        guard let query = Query(text) else { return [] }
        var best: Strength?
        var scored: [(Item, Strength)] = []
        for item in items {
            guard let strength = strength(of: query, in: entry(item)) else { continue }
            scored.append((item, strength))
            if best.map({ strength > $0 }) ?? true { best = strength }
        }
        return scored.filter { $0.1 == best }.map(\.0)
    }
}

/// Defers building a `NavigationLink` destination until navigation actually presents it. Constructing a view
/// struct is usually cheap, but it is not free (stored-property and `@State` default expressions run), and a
/// list of eager links pays that cost for every destination on every body pass.
/// A pushed screen whose content turned out to be missing: it shows nothing and immediately closes
/// itself, instead of leaving a blank page on the navigation stack.
///
/// A door whose target is missing when its push builds closes itself, instead of leaving a blank page
/// on the navigation stack. Since 2026-10-11 the doors carry their target in the one state that opens
/// them (`pushDestination(item:)`), so this should never show; it stays as the floor under a teardown
/// that clears a target mid-push, and DEBUG logs when it fires, because a push that lands here is a bug.
struct EmptyDoor: View {
    let close: () -> Void

    var body: some View {
        Color.clear
            .onAppear {
                #if DEBUG
                NSLog("[doors] EmptyDoor closed a push with no target (a door opened before its target was readable)")
                #endif
                close()
            }
            .accessibilityHidden(true)
    }
}

#if os(iOS)
/// What a page looks like before it is there, in outline (see `PageOpening`).
enum SkeletonShape: Equatable {
    /// Cards of rows: a settings page, an index, what a sheet holds.
    case list
    /// The same under a hero card: a resource of the Islam tab.
    case resource
    /// A hero and cards of text.
    case article
    /// A surah as a list: an ayah to a card.
    case ayahs
    /// A hadith chapter: a longer card each.
    case hadiths
    /// Rows alone, for a section whose card the list draws (`LoadingRows`).
    case rows
    /// The same for rows of Arabic over its translation: ayahs a search finds.
    case ayahRows
    /// A picture being made, to share.
    case picture
    /// What the page itself draws, from what will stand on it (a page of the mushaf, `MushafOutline`).
    case drawn(SkeletonDrawing)
}

/// An outline drawn by the page it is of.
struct SkeletonDrawing: Equatable {
    /// What it is of: the same is not drawn twice.
    let id: String
    /// Which way its light passes over it: the way it is read.
    let leftToRight: Bool
    /// On a canvas of this size: the bars, and what wears the reader's color.
    let draw: @MainActor (CGSize) -> (bars: CGPath, tints: CGPath)

    static func == (one: Self, other: Self) -> Bool { one.id == other.id && one.leftToRight == other.leftToRight }
}

/// A page on its way in (Abu, 2026-12-30: "In any place there is lag to open have the skeleton thing hiding
/// the data until ready to load. I don't want any lag, I'd rather that happen").
///
/// A push or a sheet used to wait for the page it opens: SwiftUI builds the whole destination, a List's
/// every section with it, before the first frame of the slide, so a long page held the tap still for a
/// third of a second. Now the page slides in at once on a skeleton (`SkeletonPage`, Placeholders.swift),
/// its title and buttons already in place, and its list is built behind it.
///
/// Only a page that takes its time does (Abu, the same day: "I think a cause of the lag is the skeleton, so
/// maybe only show skeleton for slow things that last a while"). A quick page opens whole, as pages always
/// did: a few frames of gray in front of one that needs no more than that was a hiccup of its own. `PagePace`
/// knows which is which on this device.
///
/// One per push or sheet, handed down by `OpeningHost` (every `LazyDestination`, so nearly every push in the
/// app, and every sheet's presentation modifier). The list style reads it (`OpensOnSkeleton`), so a page
/// needs nothing of its own. A tab's root has none and opens as it always did.
@MainActor
final class PageOpening: ObservableObject {
    enum Stage { case skeleton, building, shown }

    /// Not `@Published`: a quick page is whole before its first frame, which is settled while it is drawn (`meet`).
    private(set) var stage: Stage { willSet { if met { objectWillChange.send() } } }
    /// The outline over a page that is up while its rows are changed for others (`cover`).
    @Published private(set) var covered: SkeletonShape?
    private var began: Bool
    private var met: Bool
    private let heavy: Bool
    private var name = ""
    private var waiting: [@MainActor () -> Void] = []

    /// What a page loads while its skeleton is up. SwiftUI redraws a view for a `@State` only once the view has
    /// READ it, and what only a row reads, or the closure of a `ScrollViewReader`, nobody has read yet: set as the
    /// page appears, it was never drawn (the city's sheet said "No prayer times available" for the reader's own
    /// city, 2026-12-30). So a page drawn while an opening is under way reads its turn too (`watch`, called by
    /// everything a page's body names on its way to a gate), and is drawn again as its rows are made.
    private let turn: AnyObject?
    private struct UnderWay { weak var opening: PageOpening? }
    private static var underWay: [UnderWay] = []

    static func watch() {
        guard #available(iOS 17, *) else { return }
        for one in underWay { _ = (one.opening?.turn as? OpeningTurn)?.count }
    }

    private func redrawPage() {
        settled()
        if #available(iOS 17, *) { (turn as? OpeningTurn)?.count += 1 }
    }

    private func settled() { Self.underWay.removeAll { $0.opening == nil || $0.opening === self } }

    /// For a page that is a view of its own. Whole before iOS 17, where a page cannot watch its opening.
    static func ofPage(heavy: Bool = false) -> PageOpening {
        if #available(iOS 17, *) { return PageOpening(heavy: heavy) }
        return PageOpening(shown: true)
    }

    /// `shown`: a page that must be whole from its first frame. `heavy`: one to take for slow until it is known.
    init(shown: Bool = false, heavy: Bool = false) {
        stage = shown ? .shown : .skeleton
        began = shown
        met = shown
        self.heavy = heavy
        if #available(iOS 17, *), !shown { turn = OpeningTurn() } else { turn = nil }
        guard !shown else { return }
        Self.underWay.removeAll { $0.opening == nil }
        Self.underWay.append(UnderWay(opening: self))
    }

    /// The page is about to be drawn for the first time: whole, if it is quick here. One that has not been
    /// timed yet goes by its outline: those that name one of their own are the long ones.
    func meet(_ page: @autoclosure () -> String, shape: SkeletonShape) {
        guard !met else { return }
        name = page()
        if PagePace.isQuick(name, untimed: shape == .list && !heavy) {
            stage = .shown
            began = true
            settled()
            time(name)
        }
        met = true
    }

    /// From now to the first frame with the page in it.
    private func time(_ name: String) {
        let started = CACurrentMediaTime()
        Task { @MainActor in
            await FrameWait.frames(1)
            PagePace.took(name, CACurrentMediaTime() - started)
        }
    }

    fileprivate func built(_ action: @escaping @MainActor () -> Void) {
        if stage == .shown { DispatchQueue.main.async { action() }; return }
        waiting.append(action)
        // A page with no list to hold back never begins: its rows were there all along.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self, !self.began else { return }
            self.runWaiting()
        }
    }

    /// For a page that is up and about to lay out other rows (another surah, another chapter, the list for
    /// the mushaf). Quick ones just change. For the others the skeleton goes over the page at once, `change`
    /// is made when that is on the screen, and it lifts as the new rows are laid out. The page stays where it
    /// is, with all it knows.
    func cover(_ shape: SkeletonShape, as page: String, _ change: @escaping @MainActor () -> Void) {
        guard stage == .shown, covered == nil else { change(); return }
        let name = "to " + page
        guard !PagePace.isQuick(name, untimed: false) else {
            time(name)
            change()
            return
        }
        covered = shape
        Task { @MainActor in
            await FrameWait.frames(1)
            let started = CACurrentMediaTime()
            change()
            await FrameWait.frames(2)
            Self.lift(name, since: started) { covered = nil }
        }
    }

    /// The page is there: outright after a blink, else fading in over its skeleton.
    private static func lift(_ name: String, since started: CFTimeInterval, _ change: () -> Void) {
        let took = CACurrentMediaTime() - started
        PagePace.took(name, took)
        if took < 0.1 {
            change()
        } else {
            withAnimation(.easeOut(duration: 0.15)) { change() }
        }
    }

    private func runWaiting() {
        let ready = waiting
        waiting = []
        ready.forEach { $0() }
    }

    #if DEBUG
    /// `-openingTrace`: how long each page took behind its skeleton, and which came up with none and how
    /// long those held the tap.
    static let traces = ProcessInfo.processInfo.arguments.contains("-openingTrace")
    private let made = CACurrentMediaTime()

    /// Into tmp/openings.txt of the app's container.
    private static func write(_ line: String) {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("openings.txt")
        let text = ((try? String(contentsOf: file, encoding: .utf8)) ?? "") + line + "\n"
        try? text.write(to: file, atomically: true, encoding: .utf8)
    }

    func trace(_ page: Any.Type) {
        guard Self.traces else { return }
        Task { @MainActor in
            await FrameWait.frames(2)
            let took = (CACurrentMediaTime() - made) * 1000
            let names = String(reflecting: page).split { !$0.isLetter && $0 != "." }
                .filter { $0.hasPrefix("iPhone.") }.map { $0.dropFirst(7) }.prefix(4).joined(separator: ">")
            Self.write(String(format: "%@ after %.0f ms: %@ %@", stage == .shown ? "whole" : "skeleton", took, name, names))
        }
    }
    #endif

    /// The skeleton is on the page. A frame later, when it is on the SCREEN and the slide has begun, the
    /// content is built behind it; the slide and the skeleton's pulse are the render server's, so they go on
    /// while the main thread is busy.
    func begin() {
        guard !began else { return }
        #if DEBUG
        // "-holdSkeleton": the page stays on its skeleton, to be looked at.
        if ProcessInfo.processInfo.arguments.contains("-holdSkeleton") { return }
        #endif
        began = true
        Task { @MainActor in
            await FrameWait.frames(1)
            let started = CACurrentMediaTime()
            stage = .building
            redrawPage()
            await FrameWait.frames(1)
            if !waiting.isEmpty {
                runWaiting()
                await FrameWait.frames(2)
            }
            #if DEBUG
            if Self.traces { Self.write(String(format: "built in %.0f ms: %@", (CACurrentMediaTime() - started) * 1000, name)) }
            #endif
            Self.lift(name, since: started) { stage = .shown }
        }
    }
}

@available(iOS 17, *)
@Observable
private final class OpeningTurn {
    var count = 0
}

/// How long each page takes to build on this device, by the place in the code that draws its list: what
/// decides whether it opens whole or on its skeleton (`PageOpening`). Learned as the pages open, and kept
/// until the next version, whose pages are other pages.
///
/// Measured on 2026-12-30, ten Settings pages three ways (a simulator on a crowded Mac, 150 to 400 ms a
/// page). Whole: that long before anything moved. Always a skeleton: moving after 75 ms, and there 60 to 80
/// ms LATER than whole. A plain page whose gray waited a quarter of a second: as soon as whole, but it slid
/// in empty, which looked worst of all. So the choice is made before the page is drawn.
@MainActor
enum PagePace {
    /// The longest a tap is held for a page to open whole.
    static let limit: CFTimeInterval = 0.15

    private struct Record: Codable { var version: String, pace: [String: Double] }
    private static let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
    private static let file = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("page-pace.json")
    private static var saving = false
    /// The pages this launch has opened.
    private static var opened: Set<String> = []
    private static var pace: [String: Double] = {
        guard let file, let data = try? Data(contentsOf: file), let record = try? JSONDecoder().decode(Record.self, from: data),
              record.version == version else { return [:] }
        return record.pace
    }()

    /// The first opening of a launch is a page of its own: it reads the fonts, the symbols and the code, and
    /// takes two or three times what the next one does (the Prayer Tracker 257 ms, then 123).
    private static func key(_ page: String) -> String { opened.contains(page) ? page : first(page) }
    private static func first(_ page: String) -> String { page + " first" }

    static func isQuick(_ page: String, untimed: Bool) -> Bool {
        #if DEBUG
        // `-openingWay whole|skeleton`: every page that way, for a film or a measurement.
        if let way { return way == "whole" }
        #endif
        if let known = pace[key(page)] { return known < limit }
        // Quick on its first opening is quick on the next.
        return untimed || pace[first(page)].map { $0 < limit } ?? false
    }

    /// Falls at once and rises by half, so one busy moment does not make a slow page of a quick one for long.
    static func took(_ page: String, _ seconds: CFTimeInterval) {
        let took = min(seconds, 1), key = key(page)
        pace[key] = pace[key].map { min(took, ($0 + took) / 2) } ?? took
        opened.insert(page)
        guard !saving, let file else { return }
        saving = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            saving = false
            let record = Record(version: version, pace: pace)
            DispatchQueue.global(qos: .utility).async { try? JSONEncoder().encode(record).write(to: file, options: .atomic) }
        }
    }

    #if DEBUG
    private static let way: String? = {
        let all = ProcessInfo.processInfo.arguments
        guard !all.contains("-holdSkeleton") else { return "skeleton" }
        guard let at = all.firstIndex(of: "-openingWay"), all.indices.contains(at + 1) else { return nil }
        return all[at + 1]
    }()
    #endif
}

/// Waits for whole frames of the display, which a sleep cannot promise.
@MainActor
private final class FrameWait: NSObject {
    private var left: Int
    private var done: CheckedContinuation<Void, Never>?
    private var link: CADisplayLink?

    private init(_ frames: Int) { left = frames }

    static func frames(_ count: Int) async {
        let wait = FrameWait(count)
        await withCheckedContinuation { wait.start($0) }
    }

    private func start(_ done: CheckedContinuation<Void, Never>) {
        self.done = done
        // The link holds its target, so the wait lives until its last frame.
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    @objc private func tick() {
        left -= 1
        guard left <= 0 else { return }
        link?.invalidate()
        link = nil
        done?.resume()
        done = nil
    }
}

/// Hands a page its `PageOpening`.
struct OpeningHost<Content: View>: View {
    @State private var opening = PageOpening.ofPage()
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .environment(\.pageOpening, opening)
            #if DEBUG
            .onAppear { opening.trace(Content.self) }
            #endif
    }
}
#else
/// The watch and the widgets open their pages whole.
final class PageOpening {
    static func watch() {}
    @MainActor fileprivate func built(_ action: @escaping @MainActor () -> Void) { DispatchQueue.main.async { action() } }
}
#endif

private struct PageOpeningKey: EnvironmentKey {
    static let defaultValue: PageOpening? = nil
}

extension EnvironmentValues {
    /// The push or the sheet this view is opening in; nil on a tab's root, and for a page that must be whole
    /// on its first frame (set it to nil on that page).
    var pageOpening: PageOpening? {
        get { self[PageOpeningKey.self] }
        set { self[PageOpeningKey.self] = newValue }
    }
}

extension Optional where Wrapped == PageOpening {
    /// Runs `action` once the page's rows exist: behind the skeleton, just before it lifts, or a turn from now
    /// on a page that is up. For a LIST that opens on one of its own rows: it appears on its skeleton, a
    /// moment before it has any row to scroll to, and this way it is seen once, already in its place.
    @MainActor func whenBuilt(_ action: @escaping @MainActor () -> Void) {
        if let self { self.built(action) } else { DispatchQueue.main.async { action() } }
    }
}

struct LazyDestination<Content: View>: View {
    let build: () -> Content

    /// A view builder, so a destination that branches (`if let chapter { ... } else { ... }`) can be
    /// deferred exactly as written: the `_ConditionalContent` it builds is the type the link's own
    /// destination closure built, so the pushed screen is the same view either way.
    init(@ViewBuilder build: @escaping () -> Content) {
        self.build = build
    }

    #if os(iOS)
    /// The page it builds opens on its skeleton (`PageOpening`).
    var body: some View { OpeningHost(content: build) }
    #else
    var body: Content { build() }
    #endif
}

/// A settings page's hold on a reader row it shows as its preview (Abu, 2026-11-29: the previews
/// "are inaccurate"). The size pages used to draw a picture of the row by hand, and the picture
/// drifted from the row every time the row changed: no Compact scale, no ayah-end mark, no
/// translation caption, no chain card. They host the reader's OWN row now (`AyahRow`, `HadithRow`),
/// so the preview cannot disagree with the reader, and this is the one thing the row is told:
/// the sizes under a slider's thumb, which are not written until the thumb lifts.
///
/// Non-nil also means the row is a picture of itself: it offers no swipe actions and no menu,
/// because a List reads those off whatever its row contains and the settings row would wear them.
struct ReaderRowPreview: Equatable {
    /// The Arabic size while a slider's thumb is down; nil reads the setting.
    var arabicSize: Double? = nil
    /// The English size while a slider's thumb is down; nil reads the setting.
    var englishSize: Double? = nil
}

/// Pushes `destination` onto the enclosing navigation stack when `isPresented` turns true, through
/// `navigationDestination(isPresented:)`, never through a hidden `NavigationLink(isActive:)` row: inside a
/// `NavigationStack(path:)` such a row crashed (EXC_BAD_ACCESS in SwiftUI's NavigationLinkViewRule.dismiss,
/// 3 of 6 launches on iOS 26.5) when its push raced the page-mode mushaf auto-open, and a zero-height link
/// is still a List row that draws a band. Attach it to the List itself (a lazy row's destination never
/// fires). No-op before iOS 16 / watchOS 9.
///
/// Its users: the Settings root's doors, the Quran and Hadith summary doors, the Islam screens'
/// programmatic doors, the DEBUG "open this screen on launch" hooks (`debugPushDestination`), and the
/// article search, whose results open an article's index first and then push the article on top of it
/// (`ArticleAutoOpen`).
///
/// The destination goes in as a `LazyDestination`. `navigationDestination(isPresented:)` calls its
/// closure on the spot and keeps the VIEW it returns, so handing it `destination` built every door's
/// screen on every pass of the page that carries the modifier, pushed or not, and AttributeGraph laid
/// out every case of a door switch (the Hadith summary door's eight screens, the Settings grid door's
/// pages) at launch. Wrapped, it keeps a closure and builds the screen when the push shows it
/// (Performance Guide, Phase 11, item 1).
struct PushDestination<Destination: View>: ViewModifier {
    @Binding var isPresented: Bool
    @ViewBuilder let destination: () -> Destination

    func body(content: Content) -> some View {
        if #available(iOS 16.0, watchOS 9.0, *) {
            content.navigationDestination(isPresented: $isPresented) { LazyDestination(build: destination) }
        } else {
            content
        }
    }
}

/// `PushDestination` for a door that carries WHAT it opens: one optional state is both the flag and
/// the target, presented while it is non-nil and cleared by the pop, and the destination is built from
/// the value it was presented with.
///
/// Never pair a Bool flag with a separately stored target instead. SwiftUI builds the destination the
/// moment the flag's attribute turns true, and that build read the target's attribute STALE: nil the
/// first time (so the `EmptyDoor` fallback closed the push before it showed), the previous door after
/// that (so the last page opened, then swapped). The Settings tiles did exactly this on 2026-10-11
/// (Abu: "Look and feel opened a couple times as a blank tab then after a couple loaded properly";
/// the simulator log showed `openDoor` raising the door and `EmptyDoor` closing it in the same
/// hundredth of a second, four taps out of five). With ONE attribute the flag and the content cannot
/// disagree: a stale read shows the door closed, and the fresh pass opens it with its value. The
/// Quran and Hadith summaries' doors always worked this way, by hand; this is that shape, named.
struct PushItemDestination<Item, Destination: View>: ViewModifier {
    @Binding var item: Item?
    @ViewBuilder let destination: (Item) -> Destination

    func body(content: Content) -> some View {
        content.pushDestination(isPresented: Binding(get: { item != nil }, set: { if !$0 { item = nil } })) {
            if let item {
                destination(item)
            } else {
                EmptyDoor { self.item = nil }
            }
        }
    }
}

extension View {
    func pushDestination<Destination: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        modifier(PushDestination(isPresented: isPresented, destination: destination))
    }

    /// Pushes `destination(item)` while `item` is non-nil; see `PushItemDestination` for why a door's
    /// target and its flag must be one piece of state.
    func pushDestination<Item, Destination: View>(
        item: Binding<Item?>,
        @ViewBuilder destination: @escaping (Item) -> Destination
    ) -> some View {
        modifier(PushItemDestination(item: item, destination: destination))
    }

    #if DEBUG
    /// The DEBUG launch hooks' spelling of `pushDestination`, kept so their call sites read as what they are.
    func debugPushDestination<Destination: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        pushDestination(isPresented: isPresented, destination: destination)
    }
    #endif
}

/// What the mushaf page reader draws as a page's body text. `arabic` is the mushaf itself; the English
/// cases swap the page's text wholesale for a Latin-script rendering (same canonical page boundaries,
/// same fit-to-page). Raw values are persisted in `Settings.mushafPageLanguage`.
enum MushafPageLanguage: String, CaseIterable, Identifiable {
    case arabic
    /// The bundled printed-mushaf facsimile for the selected riwayah (see `MushafPDFLibrary`). Page mode
    /// only - a printed page has no list equivalent - and only offered when that riwayah's PDF is bundled.
    case pdf
    case transliteration
    case clearQuran
    case saheeh
    /// The translation in another language the reader chose (`Settings.quranTranslationID`); offered only
    /// while its text is on the device, and an Arabic page stands in when it is not.
    case translation

    var id: String { rawValue }
    /// A page of plain prose in place of the mushaf: the English ones, and `translation`, which is set the
    /// same way. The PDF is Arabic, but it is NOT composed text: it renders as a page image, so everything gated on
    /// "is this page English" (tajweed, qiraat comparison, the text composer) must treat it as neither.
    var isEnglish: Bool { self != .arabic && self != .pdf }
    var isPDF: Bool { self == .pdf }

    var displayName: String {
        switch self {
        case .arabic:          return String(localized: "Arabic")
        case .pdf:             return String(localized: "Printed Mushaf")
        case .transliteration: return String(localized: "Transliteration (English)")
        case .clearQuran:      return String(localized: "The Clear Quran (English)")
        case .saheeh:          return String(localized: "Saheeh International (English)")
        case .translation:
            #if HAS_QURAN
            if let chosen = QuranTranslation.find(Settings.shared.quranTranslationID) { return chosen.displayName }
            #endif
            return String(localized: "Other Languages")
        }
    }

    /// The name under its button in the reader's book menu, where "Language" stands over them all.
    var shortName: String {
        switch self {
        case .arabic:          return String(localized: "Arabic")
        case .pdf:             return displayName
        case .transliteration: return String(localized: "Transliteration")
        case .clearQuran:      return String(localized: "Clear Quran", comment: "A translation's name: The Clear Quran")
        case .saheeh:          return String(localized: "Saheeh", comment: "A translation's short name: Saheeh International")
        case .translation:
            #if HAS_QURAN
            if let chosen = QuranTranslation.find(Settings.shared.quranTranslationID) { return chosen.languageInfo.displayName }
            #endif
            return displayName
        }
    }

    var systemImage: String {
        switch self {
        case .arabic:              return "character.ar"
        case .pdf:                 return "doc.richtext"
        case .transliteration:     return "character.textbox"
        case .clearQuran, .saheeh: return "text.book.closed"
        case .translation:         return "character.book.closed"
        }
    }
}

/// The ground the Quran is read on (`Settings.quranBackground`): the app's own theme, or one of the four reading
/// themes for the Quran alone.
enum QuranGround: String, CaseIterable, Identifiable {
    case app, light, dark, gray, sepia

    var id: String { rawValue }

    static var current: QuranGround { QuranGround(rawValue: Settings.shared.quranBackground) ?? .app }

    var name: String {
        switch self {
        case .app: return String(localized: "Same as App")
        case .light: return String(localized: "appearance.light", defaultValue: "Light")
        case .dark: return String(localized: "Dark")
        case .gray: return String(localized: "Gray")
        case .sepia: return String(localized: "Sepia")
        }
    }

    /// The scheme it is drawn in; nil leaves the app's.
    var colorScheme: ColorScheme? {
        switch self {
        case .app: return nil
        case .light, .sepia: return .light
        case .dark, .gray: return .dark
        }
    }
}

/// How the printed-mushaf facsimile is lit. `auto` (the default) follows the app's light/dark
/// appearance; `light` always shows the printed page as printed; `night` always applies the
/// hue-preserving invert. Raw values are persisted in `Settings.mushafPDFAppearance`.
enum MushafPDFAppearance: String, CaseIterable, Identifiable {
    case auto
    case light
    case night

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .auto:  return String(localized: "Automatic")
        case .light: return String(localized: "appearance.light", defaultValue: "Light")
        case .night: return String(localized: "Dark")
        }
    }

    var systemImage: String {
        switch self {
        case .auto:  return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .night: return "moon"
        }
    }

    /// Whether the invert applies, given whether the surrounding appearance is dark.
    func isNight(inDarkScheme dark: Bool) -> Bool {
        self == .night || (self == .auto && dark)
    }
}

/// Which Hafs facsimile the printed mushaf shows. Hafs alone has more than one edition bundled (every
/// other riwayah has its one Islamweb volume): the app's own typesetting on the Madinah page layout
/// (the default) and the Islamweb volume the app shipped before 4.6.6. A scanned Madinah print was
/// tried too (2026-10-20) and dropped: scanned pages are 96 dpi JPEGs, 32 MB even as JPEG 2000,
/// against a 3 MB ceiling. Raw values are persisted in `Settings.mushafHafsPDFEdition`; an edition
/// whose file is not in the bundle hides itself from the picker and the reader falls back to the
/// default (`MushafPDFLibrary.bundledURL`).
enum MushafHafsPDFEdition: String, CaseIterable, Identifiable {
    case alIslam = "alislam"
    case islamweb

    var id: String { rawValue }

    /// File base name in `Resources/Mushaf PDFs` (see `MushafPDFLibrary.fileName`).
    var fileName: String {
        switch self {
        case .alIslam:  return "01-asim-hafs"
        case .islamweb: return "01-asim-hafs-islamweb"
        }
    }

    var displayName: String {
        switch self {
        case .alIslam:  return "Al-Islam"
        case .islamweb: return "Islamweb"
        }
    }

    var systemImage: String {
        switch self {
        case .alIslam:  return "book.closed"
        case .islamweb: return "globe"
        }
    }
}

/// True once the launch/splash cover has been lifted and the tabs are actually on screen. Views that fire
/// user-facing side effects on appear (e.g. AdhanView's prayer-calculation confirmation dialogs) read this so
/// they don't present while they're only being built behind the launch screen. Defaults to `true`, so anywhere
/// it isn't explicitly set (the Watch app, previews) behaves normally. Defined here because this file is shared
/// by both the iPhone and Watch targets; it's only *set* by the iPhone app root.
struct AppRevealedKey: EnvironmentKey { static let defaultValue = true }
extension EnvironmentValues {
    var appRevealed: Bool {
        get { self[AppRevealedKey.self] }
        set { self[AppRevealedKey.self] = newValue }
    }
}

/// The DEBUG launch stopwatch (`-launchTiming`): "LAUNCH TIMING <label> +<ms>" lines, measured from the
/// app struct's init (pre-main time is constant across builds and not something these phases touch). The
/// marks sit at the hand-offs the launch is built from - stores ready, Quran tab settled, warm, finale,
/// reveal - so a session can read where a cold launch spends its time instead of guessing from sleeps.
enum LaunchClock {
    nonisolated(unsafe) private(set) static var start = Date()
    static func elapsedMS() -> Int { Int(Date().timeIntervalSince(start) * 1000) }
    #if DEBUG
    static let enabled = ProcessInfo.processInfo.arguments.contains("-launchTiming")
    static func mark(_ label: String) {
        guard enabled else { return }
        // A mark made on the main thread also says how much CPU that thread has used so far. The
        // wall clock swings by hundreds of milliseconds with whatever else the Mac is doing (other
        // builds, other simulators); the thread's own CPU time swings less, so it is the better
        // number to compare two builds by. Less, not nothing: on a Mac at a load average over 100 it
        // still drifted by 400 to 900 ms across runs made minutes apart (2026-12-12), so compare two
        // builds in ALTERNATING runs, never one batch after the other.
        if Thread.isMainThread {
            NSLog("LAUNCH TIMING %@ +%d ms (main cpu %d ms)", label, elapsedMS(), threadCPUMS())
        } else {
            NSLog("LAUNCH TIMING %@ +%d ms", label, elapsedMS())
        }
    }
    /// CPU time the calling thread has used since it started, in milliseconds.
    private static func threadCPUMS() -> Int {
        var time = timespec()
        guard clock_gettime(CLOCK_THREAD_CPUTIME_ID, &time) == 0 else { return 0 }
        return time.tv_sec * 1000 + time.tv_nsec / 1_000_000
    }
    /// Called from `didFinishLaunching`, which iOS never prewarms: when the app struct was initialized
    /// long before it (iOS prewarming ran the process ahead of the tap; one run read "stores ready
    /// +67,517 ms"), the clock restarts here and says so, so every later mark is from the real launch
    /// (Quality Guide T9). A normal launch reaches this about 150 ms after init and keeps its start.
    static func rebaseIfPrewarmed() {
        guard enabled else { return }
        let early = elapsedMS()
        guard early > 1_000 else { return }
        start = Date()
        NSLog("LAUNCH TIMING rebased at did finish launching: the app was prewarmed %d ms earlier +0 ms", early)
    }
    private static var marked: Set<String> = []
    private static var stallObserver: CFRunLoopObserver?
    /// "-stallWatch": the same watch for the whole run, not only the launch, so a screen's taps can be
    /// timed (the Qiraat Explorer's steps, 2026-10-09). A stall "after beforeWaiting" is the run loop
    /// asleep with nothing to do; any other activity is the main thread busy.
    static let watchesWholeRun = ProcessInfo.processInfo.arguments.contains("-stallWatch")
    /// Logs every main run-loop iteration over 40 ms in the first 10 s: "stall <from>-<to> ms".
    /// With the marks, says what held the main thread between two of them.
    static func installStallWatch() {
        guard enabled || watchesWholeRun, stallObserver == nil else { return }
        var last = 0
        var lastActivity = ""
        stallObserver = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.allActivities.rawValue, true, 0) { _, activity in
            let now = elapsedMS()
            guard now < 10_000 || watchesWholeRun else { return }
            if last > 0, now - last > 40 {
                NSLog("LAUNCH TIMING stall %d-%d ms (%d) after %@", last, now, now - last, lastActivity)
            }
            last = now
            switch activity {
            case .entry: lastActivity = "entry"
            case .beforeTimers: lastActivity = "beforeTimers"
            case .beforeSources: lastActivity = "beforeSources"
            case .beforeWaiting: lastActivity = "beforeWaiting"
            case .afterWaiting: lastActivity = "afterWaiting"
            case .exit: lastActivity = "exit"
            default: lastActivity = "other"
            }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), stallObserver, .commonModes)
    }
    /// `mark` the first time only (for a body, which runs again).
    static func markOnce(_ label: String) {
        guard enabled, marked.insert(label).inserted else { return }
        mark(label)
    }
    #else
    @inline(__always) static func mark(_ label: String) {}
    @inline(__always) static func rebaseIfPrewarmed() {}
    #endif
}

/// `-renderCounter` (DEBUG): counts the SwiftUI body evaluations of the views that call `hit` and logs
/// "RENDER COUNT <label> n, ..." once per second, only for seconds that had any. The way to prove
/// "zero body evaluations per second while idle" headlessly, where the SwiftUI instrument cannot run.
/// Bodies run on the main thread, so the dictionary needs no lock.
enum RenderCounter {
    #if DEBUG
    static let enabled = ProcessInfo.processInfo.arguments.contains("-renderCounter")
    private static var counts: [String: Int] = [:]
    /// The same counts, cleared only by `drain` (the once-a-second log clears `counts`).
    private static var sinceDrain: [String: Int] = [:]
    private static var flushScheduled = false

    static func hit(_ label: String) {
        guard enabled else { return }
        counts[label, default: 0] += 1
        sinceDrain[label, default: 0] += 1
        guard !flushScheduled else { return }
        flushScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            flushScheduled = false
            let line = counts.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")
            counts.removeAll(keepingCapacity: true)
            NSLog("RENDER COUNT %@", line)
        }
    }

    /// The counts since the last drain, as "Label:n,..." and cleared: the transition stopwatch reads
    /// them per step (`bodies=`), so a line says which bodies its action ran.
    static func drain() -> String {
        guard enabled else { return "" }
        let line = sinceDrain.sorted { $0.key < $1.key }.map { "\($0.key):\($0.value)" }.joined(separator: ",")
        sinceDrain.removeAll(keepingCapacity: true)
        return line
    }
    #else
    @inline(__always) static func hit(_ label: String) {}
    #endif
}

#if DEBUG
/// `-printChanges` (DEBUG): calls `_printChanges()` from the bodies that also call `RenderCounter.hit`, so
/// a burst of body evaluations can be read as "which dependency woke this body" (SwiftUI names the
/// changed @State / @ObservedObject / environment). The lines go to stdout, not the unified log: capture
/// them with `simctl launch --stdout=<file>`.
enum ChangePrinter {
    static let enabled = ProcessInfo.processInfo.arguments.contains("-printChanges")
    static func hit<V: View>(_ type: V.Type) {
        guard enabled else { return }
        V._printChanges()
    }
}
#else
enum ChangePrinter {
    @inline(__always) static func hit<V: View>(_ type: V.Type) {}
}
#endif

/// A link that lands on a tab (a shared link, a widget, a citation, a card's "Open") sets the tab's
/// pending target, and the tab pushes the page a beat later, never in the update that switches the
/// tab: a push made in that same update is one the stack has not mounted for.
enum LinkLanding {
    /// The beat. It has to put the push after the turn of the run loop that draws the tab switch,
    /// and a delayed block normally runs on a later turn than the one that set it. It was 0.35 s
    /// until 2026-12-14, which made every link wait a third of a second on a page already drawn (a
    /// hadith opened by reference waited twice, 0.7 s, before its chapter slid in).
    ///
    /// The short beat is only for where it was shown to hold, iOS 26 and 27: every link step of
    /// the timed walks finds its page, pushes and settles, a recording shows the tab change and
    /// then each slide in order, and a link into a tab that was never built lands the same. An
    /// older system and the Mac were never tried, and a stack change made inside a transition is
    /// the case an older UIKit drops, so they keep the 0.35 s.
    ///
    /// Not for a push that follows a POP: that one waits out the pop's own animation (0.35 to
    /// 0.45 s at each site), and a push inside a pop is dropped.
    static let settle: TimeInterval = {
        #if targetEnvironment(macCatalyst)
        return 0.35
        #else
        if ProcessInfo.processInfo.isiOSAppOnMac { return 0.35 }
        if #available(iOS 26, *) { return 0.05 }
        return 0.35
        #endif
    }()
}

#if DEBUG
/// `-tsanSelfTest` (DEBUG): a deliberate data race (two threads bump one global with no lock), so a
/// Thread Sanitizer build of the app can be PROVEN to report before its silence on the real screens is
/// believed. A TSan run that logs "TSAN SELF TEST" and no "WARNING: ThreadSanitizer" is not instrumented.
enum SanitizerSelfTest {
    nonisolated(unsafe) private static var counter = 0

    static func race() {
        for _ in 0..<2 {
            Thread.detachNewThread {
                for _ in 0..<200_000 { counter &+= 1 }
            }
        }
        NSLog("TSAN SELF TEST: race started")
    }
}
#endif

#if DEBUG
/// `-renderCounter` companion: the process's physical footprint, for before/after checks of image
/// decodes (the Wallpapers screen, the app-icon tiles). `MemoryFootprint.log("label")` writes one
/// "FOOTPRINT label 123.4 MB" line; silent without the argument.
enum MemoryFootprint {
    static var megabytes: Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }
        return Double(info.phys_footprint) / 1_048_576
    }

    static func log(_ label: String) {
        guard RenderCounter.enabled else { return }
        NSLog("FOOTPRINT %@ %.1f MB", label, megabytes)
    }

    /// Log now and again after `delay`, so a lazy decode that lands a frame later is counted too.
    static func logLater(_ label: String, delay: Double = 3) {
        guard RenderCounter.enabled else { return }
        log(label)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { log(label + " +\(Int(delay))s") }
    }
}
#endif

#if canImport(UIKit)
/// `UIFont(name:size:)` resolves the face through the font registry every call; the mushaf composer
/// asked for it ~450 times per page fit and the word-by-word layout once per cell (Phase 5 step 11).
/// Keyed by name and exact size (a rounded key would hand the word-by-word layout a font a hair off the
/// size SwiftUI draws the same word at), thread-safe.
///
/// Bounded: each page fit's bisection adds about a hundred sizes that are never asked for again, and
/// nothing evicted them (Quality Guide F7). A full cache starts over, and a memory warning purges it
/// (`MemoryTrim`).
enum QuranFontCache {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var fonts: [String: UIFont] = [:]
    private static let capacity = 600

    static func font(name: String, size: CGFloat) -> UIFont? {
        let key = "\(name)|\(size)"
        lock.lock()
        if let hit = fonts[key] { lock.unlock(); return hit }
        lock.unlock()
        guard let font = UIFont(name: name, size: size) else { return nil }
        lock.lock()
        if fonts.count >= capacity { fonts.removeAll(keepingCapacity: true) }
        fonts[key] = font
        lock.unlock()
        return font
    }

    static func purge() {
        lock.lock(); fonts.removeAll(); lock.unlock()
    }
}

#if os(iOS)
/// The readers' title pill (the surah and hadith-chapter `Menu` labels in the navigation bar) is
/// navigation-bar chrome: like the system's inline title it stops following Dynamic Type at the
/// extra-large step, or it outgrows the 44 pt bar and draws over the back and gear buttons (seen at the
/// largest non-accessibility size with "Sahih al-Bukhari" plus its Arabic). `typeSizeCeiling` clamps the
/// pill's SwiftUI text styles; `pointSize` applies the same ceiling to the UIKit metric the pills size
/// their Arabic from, which the SwiftUI clamp never reaches.
enum NavigationTitlePill {
    static let typeSizeCeiling: DynamicTypeSize = .xLarge

    static func pointSize(_ style: UIFont.TextStyle, at size: DynamicTypeSize) -> CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: contentSizeCategory(min(size, typeSizeCeiling)))
        return UIFont.preferredFont(forTextStyle: style, compatibleWith: traits).pointSize
    }

    private static func contentSizeCategory(_ size: DynamicTypeSize) -> UIContentSizeCategory {
        switch size {
        case .xSmall: return .extraSmall
        case .small: return .small
        case .medium: return .medium
        case .large: return .large
        case .xLarge: return .extraLarge
        case .xxLarge: return .extraExtraLarge
        case .xxxLarge: return .extraExtraExtraLarge
        case .accessibility1: return .accessibilityMedium
        case .accessibility2: return .accessibilityLarge
        case .accessibility3: return .accessibilityExtraLarge
        case .accessibility4: return .accessibilityExtraExtraLarge
        case .accessibility5: return .accessibilityExtraExtraExtraLarge
        @unknown default: return .large
        }
    }
}
#endif
#endif

/// `-renderCounter` companion for the OTHER observable objects (DEBUG): counts every `objectWillChange`
/// of an attached object per second and logs "OBJECT PUBLISH <label> n, ...". `Settings` has its own
/// counter (`-publishCounter`); this one answers "which store woke the readers up?".
enum ObjectPublishCounter {
    #if DEBUG
    private static var counts: [String: Int] = [:]
    private static var flushScheduled = false
    private static var subscriptions: [AnyCancellable] = []

    static func attach<Object: ObservableObject>(_ object: Object, label: String) {
        guard RenderCounter.enabled else { return }
        subscriptions.append(object.objectWillChange.sink { _ in note(label) })
    }

    /// `-publishStackOf <label>`: the call stack of every publish of that one object, which names the
    /// writer (a count says an object published, never who wrote it). `-publishStackOf updates`: of every
    /// object, and only the publishes made while a view was being worked out ("Publishing changes from within
    /// view updates is not allowed").
    private static let stackLabel: String? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-publishStackOf"), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }()

    private static func note(_ label: String) {
        counts[label, default: 0] += 1
        if label == stackLabel {
            NSLog("PUBLISH STACK OF %@\n%@", label, Thread.callStackSymbols.dropFirst(3).prefix(16).joined(separator: "\n"))
        } else if stackLabel == "updates", Thread.isMainThread {
            let stack = Thread.callStackSymbols
            if stack.contains(where: { $0.contains("11UpdateStack6update") }) {
                NSLog("PUBLISH IN AN UPDATE BY %@\n%@", label, stack.dropFirst(3).prefix(24).joined(separator: "\n"))
            }
        }
        guard !flushScheduled else { return }
        flushScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            flushScheduled = false
            let line = counts.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")
            counts.removeAll(keepingCapacity: true)
            NSLog("OBJECT PUBLISH %@", line)
        }
    }
    #else
    @inline(__always) static func attach<Object: ObservableObject>(_ object: Object, label: String) {}
    #endif
}

/// `-renderCounter` companion for the bundled-pack parses of the Tilawa stores (DEBUG): every parse
/// logs "PACK PARSE <name> <inflated KB> <ms> MAIN|bg", so a main-thread parse at launch is a grep
/// the way `HADITH BLOCK ... MAIN` is for the hadith packs (Tilawa Guide, Phase 8 step 4). `parse`
/// returns the result with the inflated byte count it parsed (0 when it never got that far).
enum PackTrace {
    #if DEBUG
    static func measure<T>(_ name: String, _ parse: () -> (result: T, bytes: Int)) -> T {
        guard RenderCounter.enabled else { return parse().result }
        let start = DispatchTime.now().uptimeNanoseconds
        let outcome = parse()
        let ms = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
        NSLog("PACK PARSE %@ %d KB %.1f ms %@", name, outcome.bytes / 1024, ms, Thread.isMainThread ? "MAIN" : "bg")
        return outcome.result
    }
    #else
    @inline(__always) static func measure<T>(_ name: String, _ parse: () -> (result: T, bytes: Int)) -> T { parse().result }
    #endif
}

/// Live mirror of the reveal state for code that checks it from ESCAPING tasks. A value-type modifier's
/// captured `@Environment(\.appRevealed)` snapshot freezes at capture time - the review prompt's retry
/// loop, whose capture chain starts before the launch cover lifts, read a stale `false` forever and
/// silently suppressed the prompt for the whole session. Defaults to `true` for the same reason as the
/// environment key (Watch app, previews); only the iPhone app root writes it.
@MainActor enum AppReveal {
    static var revealed = true {
        didSet {
            guard revealed else { return }
            let parked = waiters
            waiters.removeAll()
            parked.forEach { $0.resume() }
        }
    }

    private static var waiters: [CheckedContinuation<Void, Never>] = []

    /// Parks a task until the launch/splash cover has lifted. Deferred launch work (the 17-book
    /// hadith sweep, the broad surah sweep, the NLEmbedding probe) waits on this so the under-cover
    /// warm - the window the launch screen's reveal is actually gated on - keeps the main actor and
    /// the disk to itself. A continuation, not a poll: a dozen tasks park here at launch, and their
    /// 100 ms wakeups were timers Low Power Mode throttles and the launch window paid for. A parked
    /// task resumes on the reveal (always within seconds) and checks its own cancellation after.
    static func waitUntilRevealed() async {
        if revealed || Task.isCancelled { return }
        await withCheckedContinuation { continuation in
            if revealed {
                continuation.resume()
            } else {
                waiters.append(continuation)
            }
        }
    }
}

/// Which tabs the reader has opened this session, so the data only one tab uses (its search tables, its
/// study packs) loads with the first visit to it and not at every launch. Someone who opens the app for
/// a prayer time and puts it away used to pay for the articles, the ayah search and the word grammar
/// each time: about 45 MB held and half a second of processor time (2026-12-15). Every one of those loads
/// still has its own last-moment trigger (a search field's focus, a page opening), as on the reduced tier.
///
/// An app root reports through `note` and turns `isReported` on; under a root that does not (Al-Quran,
/// Al-Adhan), every tab counts as opened and the loads keep their old slots.
@MainActor enum TabVisits {
    enum Tab: String { case adhan, quran, hadith, islam, settings }

    static var isReported = false
    private static var opened: Set<Tab> = []
    private static var waiters: [(tabs: Set<Tab>, continuation: CheckedContinuation<Void, Never>)] = []

    static func note(_ tab: Tab) {
        guard opened.insert(tab).inserted else { return }
        let ready = waiters.filter { $0.tabs.contains(tab) }
        waiters.removeAll { $0.tabs.contains(tab) }
        ready.forEach { $0.continuation.resume() }
    }

    static func hasOpened(_ tabs: Set<Tab>) -> Bool { !isReported || !opened.isDisjoint(with: tabs) }

    /// Returns once the reader has opened any of `tabs`, a moment after the switch so the tab's own
    /// first frames have the processor to themselves; at once when they already had.
    static func waitForVisit(to tabs: Set<Tab>) async {
        if hasOpened(tabs) || Task.isCancelled { return }
        await withCheckedContinuation { waiters.append((tabs, $0)) }
        try? await Task.sleep(nanoseconds: 300_000_000)
    }
}

/// The Latin half of search folding: accented letters to their plain letters, and the marks
/// transliteration uses for 'ayn and hamza dropped. Scalar by scalar, so a byte-level fold (the
/// Encyclopedia's `foldEnglish`) and the String one (`String.foldingLatinDiacritics`) agree exactly.
/// Only Latin-1 Supplement, Latin Extended-A/B, Latin Extended Additional, the four modifier marks and
/// the combining accents are touched; Arabic script never is. The hadith packs carry the same table,
/// built into their search text by `HadithFold.english` (a copy from Hadith-JSON-Engine, so it cannot
/// call this); UnitTests/SearchFoldTests.swift holds the two to one answer per scalar.
enum LatinFold {
    /// ʻ ʼ ʾ ʿ, the 'ayn and hamza marks of academic transliteration ("Jāmiʿ", "Nasāʾī"), and the
    /// combining accents U+0300-036F, which is how a pasted "ā" arrives when it was typed decomposed.
    static func isDropped(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x02BB, 0x02BC, 0x02BE, 0x02BF, 0x0300...0x036F: return true
        default: return false
        }
    }

    /// The plain letter for an accented Latin letter ("ā" -> "a", "Ḥ" -> "H"), or nil.
    static func base(_ scalar: Unicode.Scalar) -> Unicode.Scalar? {
        switch scalar.value {
        case 0x00C0...0x024F, 0x1E00...0x1EFF: return table[scalar.value]
        default: return nil
        }
    }

    /// Whether folding changes this scalar at all: the fast path's test.
    static func affects(_ scalar: Unicode.Scalar) -> Bool {
        isDropped(scalar) || base(scalar) != nil
    }

    /// Every scalar the fold changes and what it becomes (nil: dropped), for a fold that runs from a
    /// scalar table of its own (`Settings.cleanSearch`).
    static var scalarMap: [Unicode.Scalar: Unicode.Scalar?] {
        var map: [Unicode.Scalar: Unicode.Scalar?] = [:]
        for (value, plain) in table {
            if let scalar = Unicode.Scalar(value) { map.updateValue(plain, forKey: scalar) }
        }
        for value in [UInt32(0x02BB), 0x02BC, 0x02BE, 0x02BF] + Array(UInt32(0x0300)...0x036F) {
            if let scalar = Unicode.Scalar(value) { map.updateValue(nil, forKey: scalar) }
        }
        return map
    }

    /// Each accented letter's base letter, from its canonical decomposition (kept only when that
    /// base is plain ASCII), plus the few letters romanizations use that have none. Built once.
    private static let table: [UInt32: Unicode.Scalar] = {
        var table: [UInt32: Unicode.Scalar] = [:]
        for value in Array(UInt32(0x00C0)...0x024F) + Array(UInt32(0x1E00)...0x1EFF) {
            guard let scalar = Unicode.Scalar(value),
                  let first = String(scalar).decomposedStringWithCanonicalMapping.unicodeScalars.first,
                  first.value < 0x80, first != scalar, first.properties.isAlphabetic else { continue }
            table[value] = first
        }
        let undecomposed: [(UInt32, Unicode.Scalar)] = [
            (0x0131, "i"), (0x0141, "L"), (0x0142, "l"), (0x00D8, "O"), (0x00F8, "o"),
            (0x0110, "D"), (0x0111, "d"), (0x0126, "H"), (0x0127, "h"),
        ]
        for (value, plain) in undecomposed { table[value] = plain }
        return table
    }()
}

// MARK: - Best match first

/// Orders what a list search ALREADY matched, so the best answer leads.
///
/// Nearly every list search in the app is a filter: it keeps the rows that carry the typed words and
/// shows them in the order they were written down. That is right for which rows appear and wrong for
/// which comes first: "ya" listed nine surahs before Ya-Sin, and a dua named for the query sat under
/// every dua that merely mentions it. This never changes WHAT a search finds. It reorders the rows a
/// search found by how well each row's NAME answers the query:
///
///   the name itself  >  the name starts with it  >  a word of the name starts with it
///   >  each typed word starts a word of the name  >  the name contains it  >  the name contains each word
///
/// Rows of one tier keep the order they came in (mushaf order, book order, the order of a catalogue),
/// and so does a row matched only by its body, after the rows whose names answered. An article is
/// not part of a name: "fatihah" IS "Al-Fatihah". One fold serves both sides (`Settings.cleanSearch`:
/// accents, case, Arabic letter forms and marks), so an Arabic name ranks like a Latin one.
enum SearchRank {
    /// A query folded once, for scoring many names.
    struct Query {
        let folded: String
        let terms: [String]

        init?(_ text: String) {
            let folded = SearchRank.fold(text)
            guard !folded.isEmpty else { return nil }
            self.folded = folded
            terms = folded.split(separator: " ").map(String.init)
        }
    }

    /// The search fold, with the joiners of a name read as word breaks: "Al-Fatihah" is two words.
    static func fold(_ text: String) -> String {
        var spaced = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x2D, 0x2F, 0x5F, 0x2010...0x2015: spaced.append(" ")     // - / _ and the dashes
            default: spaced.append(scalar)
            }
        }
        return Settings.shared.cleanSearch(String(spaced), whitespace: true)
    }

    /// How well `name` answers the query: 0 when the query is not in it, 1000 when it IS the name.
    static func score(_ query: Query, name: String) -> Int {
        let folded = fold(name)
        guard !folded.isEmpty else { return 0 }
        var best = score(query, folded: folded)
        // "Al-Fatihah" answers "fatihah" as a name, not as a word inside one.
        if best < 1000, let bare = withoutArticle(folded) {
            best = max(best, score(query, folded: bare))
        }
        return best
    }

    private static func score(_ query: Query, folded name: String) -> Int {
        let typed = query.folded
        if name == typed { return 1000 }
        if name.hasPrefix(typed) { return 800 }
        if (" " + name).contains(" " + typed) { return 600 }
        if query.terms.count > 1 {
            let words = name.split(separator: " ")
            if query.terms.allSatisfy({ term in words.contains { $0.hasPrefix(term) } }) { return 500 }
        }
        if name.contains(typed) { return 400 }
        if query.terms.count > 1, query.terms.allSatisfy({ name.contains($0) }) { return 300 }
        return 0
    }

    private static let latinArticles: Set<Substring> = [
        "al", "ar", "as", "ash", "an", "at", "ad", "az", "adh", "ath", "el", "ul", "the", "a",
    ]

    /// The name without the article it opens on, or nil when it opens on none.
    private static func withoutArticle(_ name: String) -> String? {
        if name.hasPrefix("ال"), name.count > 3 { return String(name.dropFirst(2)) }
        guard let space = name.firstIndex(of: " "), latinArticles.contains(name[..<space]) else { return nil }
        let rest = name[name.index(after: space)...]
        return rest.isEmpty ? nil : String(rest)
    }

    /// The best score over an item's names. The first is its title; the others (a subtitle, an
    /// Arabic or English twin, an alias) count for a little less, so a title match leads its tier.
    static func score<Names: Sequence>(_ query: Query, names: Names) -> Int where Names.Element == String {
        var best = 0
        for (index, name) in names.enumerated() where !name.isEmpty {
            let worth = score(query, name: name) - (index == 0 ? 0 : 50)
            if worth > best { best = worth }
        }
        return best
    }

    /// `items` with the ones whose names answer `text` first, best first. Everything else, and every
    /// tie, keeps the order it came in. The same items come back, always.
    ///
    /// Arabic typed with tashkeel goes first of all (`TashkeelRank`): the rows whose names, or `texts`
    /// (a dua's Arabic, say, which is no name), carry the typed marks lead, most marks first, and the
    /// name tiers order each group.
    static func sorted<Item>(_ items: [Item], by text: String, names: (Item) -> [String],
                             texts: ((Item) -> [String])? = nil) -> [Item] {
        guard items.count > 1 else { return items }
        let query = Query(text)
        let marked = TashkeelRank.Query(text)
        guard query != nil || marked != nil else { return items }
        var scores: [Int] = []
        var marks: [Int] = []
        scores.reserveCapacity(items.count)
        var any = false
        for item in items {
            let itemNames = names(item)
            let worth = query.map { score($0, names: itemNames) } ?? 0
            if worth > 0 { any = true }
            scores.append(worth)
            if let marked {
                let agreed = TashkeelRank.score(marked, texts: itemNames + (texts?(item) ?? []))
                if agreed > 0 { any = true }
                marks.append(agreed)
            }
        }
        guard any else { return items }
        return items.indices
            .sorted {
                if marked != nil, marks[$0] != marks[$1] { return marks[$0] > marks[$1] }
                return scores[$0] != scores[$1] ? scores[$0] > scores[$1] : $0 < $1
            }
            .map { items[$0] }
    }
}

// MARK: - Several terms, every one

/// Terms separated by commas, every one required (Abu, 2026-11-30: "separate key terms by tags. Like
/// buraq, Aisha and it searches for stuff that has both"). Two or more terms between commas (the Latin
/// comma, the Arabic ، or a full-width one) ask for the results that carry EVERY term, each as it was
/// typed (a term of several words is one phrase), in any order and anywhere in the result. A single
/// term with a comma at its end is still one term, and a query with digits is a reference or a count
/// ("2:43, 110", "bukhari 1, 2"), never terms. The Quran, Hadith and Islam searches all read it here.
enum SearchTags {
    static let separators: Set<Character> = [",", "\u{060C}", "\u{FF0C}", "\u{3001}"]

    /// The terms, trimmed, in the order typed; nil unless there are two or more.
    static func terms(_ query: String) -> [String]? {
        guard query.contains(where: { separators.contains($0) }),
              !query.unicodeScalars.contains(where: { CharacterSet.decimalDigits.contains($0) }) else { return nil }
        let parts = query.split(whereSeparator: { separators.contains($0) })
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return parts.count > 1 ? parts : nil
    }

    /// The query with its commas taken out, for the lanes that read plain words (the AI lanes).
    static func plain(_ query: String) -> String {
        String(query.map { separators.contains($0) ? " " : $0 })
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }
}

// MARK: - Typed tashkeel first

/// Arabic typed WITH tashkeel: the rows whose own text carries the typed marks come first (Abu,
/// 2026-11-29: "when I search in Arabic and I write with tashkeel ... match top results for that which
/// matches with tashkeel or the highest tashkeel count doesn't have to be exact then show all other
/// matches with no tashkeel so if I say بُ I wanna see that first").
///
/// Every search in the app folds the marks away (`Settings.cleanSearch`), so بُ finds every ب, and that
/// stays: this never changes WHAT a search finds. It reorders what it found. A row's worth is how many of
/// the typed marks agree with the letters under them, at the occurrence that agrees best: مَلَك (angel)
/// gives مَلَكٌ 2, مَلِكِ 1 and مُلۡكُ 0. Rows with more come first, and every row with none (other
/// vowels, or a text with no marks at all, which most hadith texts are) follows in the order it came.
/// Nothing at all changes for a query typed without marks.
///
/// The letters are read the search fold's way (hamza seats and wasla to their letters, ة to ه, ى to ا),
/// the mushaf's own spellings of a mark are the typed ones (its sukoon ۡ is ْ, its open tanween ࣰ is ً),
/// and the mushaf's small letters (the dagger alif ٰ, small waw ۥ and yaa ۦ) may be passed over, so
/// رحمن with marks still lines up with ٱلرَّحۡمَٰنِ.
///
/// Where the answers stand in the Quran's own order there is no "first" to give them (the find's arrows step through the
/// pages), so there a typed mark is a question: `verdict` says whether a text answers it. A letter with another vowel
/// does not, and is left out wherever the Quran has one that does (Abu, 2027-01-01, of انْ لا and ٱلۡقُرۡءَانِ لَا: "Since
/// there is a sukoon on the nun I want to give precedence to that which has sukoon should I ignore that with no
/// sukoon that has something else"). A bare letter answers a sukoon: the mushaf drops the sign where a letter goes into the
/// next (أَن لَّا). Where nothing in the Quran fits, the marks are ignored, as they always were.
enum TashkeelRank {
    /// One letter and the marks on it, as a bit set.
    fileprivate struct Letter {
        var base: UInt32
        var marks: UInt16
        /// A letter the mushaf writes small (the dagger alif): a typed query may leave it out.
        var optional: Bool
    }

    /// A query read once, for scoring many texts. Nil unless it holds an Arabic letter with a mark.
    struct Query {
        fileprivate let letters: [Letter]
        /// How many marks were typed: the best a row can score.
        let markCount: Int

        init?(_ text: String) {
            let letters = TashkeelRank.letters(of: text)
            let marks = letters.reduce(0) { $0 + $1.marks.nonzeroBitCount }
            guard marks > 0, letters.contains(where: { $0.base != TashkeelRank.space }) else { return nil }
            // A space at either end only narrows where the query can land; the search ignores it.
            var trimmed = letters[...]
            while trimmed.first?.base == TashkeelRank.space { trimmed = trimmed.dropFirst() }
            while trimmed.last?.base == TashkeelRank.space { trimmed = trimmed.dropLast() }
            self.letters = Array(trimmed)
            markCount = marks
        }
    }

    fileprivate static let space: UInt32 = 0x20
    private static let sukoon: UInt16 = 1 << 3, shadda: UInt16 = 1 << 4
    /// Every vowel sign, a sukoon and the tanweens among them.
    private static let vowels: UInt16 = 0b1110_1111

    enum Verdict {
        /// The typed letters stand here with the marks typed on them.
        case agrees
        /// They stand here, and nowhere without another mark on one of them.
        case differs
        /// They are not here as one run of letters, or the text is written without marks: nothing to go by.
        case unknown
    }

    static func verdict(_ query: Query, text: String) -> Verdict {
        let target = letters(of: text)
        guard target.contains(where: { $0.marks != 0 }) else { return .unknown }
        var verdict = Verdict.unknown
        for start in target.indices where target[start].base == query.letters.first?.base {
            var fits = true
            guard aligned(query.letters, in: target, from: start, { if !answers($0, $1) { fits = false } }) else { continue }
            if fits { return .agrees }
            verdict = .differs
        }
        return verdict
    }

    /// The places a text is lit at, without the ones whose marks say otherwise, where any place has the marks typed.
    static func kept(_ places: [Range<String.Index>], in source: String, term: String) -> [Range<String.Index>] {
        guard places.count > 1, let query = Query(term.removingAyahSearchOperators) else { return places }
        let verdicts = places.map { verdict(query, text: String(source[$0])) }
        guard verdicts.contains(.agrees) else { return places }
        return zip(places, verdicts).filter { $1 != .differs }.map(\.0)
    }

    /// Whether what is written on a letter answers what was typed on it.
    private static func answers(_ typed: Letter, _ written: Letter) -> Bool {
        if typed.marks & shadda != 0, written.marks & shadda == 0 { return false }
        let asked = typed.marks & vowels, has = written.marks & vowels
        guard asked != 0 else { return true }
        // Nothing on it: a letter at rest, or one that only makes the vowel before it long, which people type a vowel on.
        guard has != 0 else { return asked & sukoon != 0 || [0x0627, 0x0648, 0x064A].contains(written.base) }
        return asked & has != 0
    }

    /// Lines the typed letters up with the text's from `start`, the letters the mushaf writes small passed over, and
    /// hands each pair to `each`; false where they are not there to the last one.
    private static func aligned(_ typed: [Letter], in target: [Letter], from start: Int, _ each: (Letter, Letter) -> Void) -> Bool {
        var t = start, q = 0
        while q < typed.count, t < target.count {
            if target[t].base == typed[q].base {
                each(typed[q], target[t])
                q += 1
                t += 1
            } else if target[t].optional {
                t += 1
            } else {
                return false
            }
        }
        return q == typed.count
    }

    /// True when `text` holds an Arabic letter carrying a mark: the cheap test before any ranking.
    static func carriesMarks(_ text: String) -> Bool {
        var sawLetter = false
        for scalar in text.unicodeScalars {
            let value = scalar.value
            if markBit(value) != 0 { if sawLetter { return true } } else if (0x0621...0x064A).contains(value) || value == 0x0671 {
                sawLetter = true
            }
        }
        return false
    }

    /// The mark a scalar spells, as one bit, or 0 when it is no mark this ranks by.
    private static func markBit(_ value: UInt32) -> UInt16 {
        switch value {
        case 0x064E: return 1 << 0                  // fatha
        case 0x064F: return 1 << 1                  // damma
        case 0x0650: return 1 << 2                  // kasra
        case 0x0652, 0x06E1: return 1 << 3          // sukoon, and the mushaf's ۡ
        case 0x0651: return 1 << 4                  // shadda
        // Each tanween, and the open one as the texts type it and as Unicode does (`QuranSigns`).
        case 0x064B, 0x0657, 0x08F0: return 1 << 5  // fathatan
        case 0x064C, 0x065E, 0x08F1: return 1 << 6  // dammatan
        case 0x064D, 0x0656, 0x08F2: return 1 << 7  // kasratan
        case 0x0653: return 1 << 8                  // maddah
        default: return 0
        }
    }

    /// The letter a scalar is read as, the search fold's way: nil for a scalar that is no letter here
    /// (punctuation, the mushaf's stop signs, a hamza or tatweel the fold drops), `space` for whitespace.
    private static func baseLetter(_ scalar: Unicode.Scalar) -> (base: UInt32, optional: Bool)? {
        let value = scalar.value
        switch value {
        case 0x0671, 0x0622, 0x0623, 0x0625, 0x0672, 0x0673, 0x0675, 0x0649: return (0x0627, false)
        case 0x0670: return (0x0627, true)                       // dagger alif
        case 0x0624, 0x0676, 0x0677: return (0x0648, false)
        case 0x06E5: return (0x0648, true)                       // small waw
        case 0x0626, 0x0678: return (0x064A, false)
        case 0x06E6, 0x06E7: return (0x064A, true)               // small yaa
        case 0x0629: return (0x0647, false)
        case 0x0621, 0x0674, 0x0640: return nil                  // the fold drops hamza and tatweel
        case 0x0627...0x064A: return (value, false)
        default:
            if scalar.properties.isWhitespace { return (space, false) }
            if scalar.properties.isAlphabetic || scalar.properties.numericType != nil {
                // Latin and digits keep their place in the line; lower case, the fold's way.
                let lowered = scalar.properties.lowercaseMapping.unicodeScalars.first?.value ?? value
                return (lowered, false)
            }
            return nil
        }
    }

    fileprivate static func letters(of text: String) -> [Letter] {
        var out: [Letter] = []
        out.reserveCapacity(text.unicodeScalars.count / 2)
        // Marks after a scalar the fold drops (a hamza, a tatweel carrier) belong to no letter.
        var attached = false
        for scalar in ArabicWriting.dottingYaas(text).unicodeScalars {
            let bit = markBit(scalar.value)
            if bit != 0 {
                if attached, !out.isEmpty { out[out.count - 1].marks |= bit }
                continue
            }
            // A tanween before a ب is one vowel and the small meem it is said as (سَمِيعُۢ): the tanween typed.
            if scalar.value == 0x06E2 || scalar.value == 0x06ED {
                if attached, !out.isEmpty { out[out.count - 1].marks |= (out[out.count - 1].marks & 0b111) << 5 }
                continue
            }
            guard let letter = baseLetter(scalar) else {
                // A dropped hamza or tatweel: what follows sits on nothing. Other dropped scalars
                // (the mushaf's stop signs, small marks) leave the letter before them as it was.
                if scalar.value == 0x0621 || scalar.value == 0x0674 || scalar.value == 0x0640 { attached = false }
                continue
            }
            if letter.base == space {
                if out.last?.base != space, !out.isEmpty { out.append(Letter(base: space, marks: 0, optional: false)) }
                attached = false
                continue
            }
            out.append(Letter(base: letter.base, marks: 0, optional: letter.optional))
            attached = true
        }
        return out
    }

    /// How many of the typed marks agree with `text` where it agrees best; 0 when the typed letters are
    /// not in it as one run, or no mark agrees.
    static func score(_ query: Query, text: String) -> Int {
        let target = letters(of: text)
        let typed = query.letters
        guard let firstBase = typed.first?.base, !target.isEmpty else { return 0 }
        var best = 0
        // In a text with marks, a letter with none is at rest: it answers a typed sukoon (أَن لَّا).
        let isMarked = target.contains { $0.marks != 0 }
        for start in target.indices where target[start].base == firstBase {
            var agreed = 0
            let isHere = aligned(typed, in: target, from: start) { typed, written in
                agreed += (written.marks & typed.marks).nonzeroBitCount
                if isMarked, typed.marks & sukoon != 0, written.marks & vowels == 0 { agreed += 1 }
            }
            guard isHere, agreed > best else { continue }
            best = agreed
            if best == query.markCount { break }
        }
        return best
    }

    /// The best score over several texts of one row (its Arabic, a title, a name).
    static func score<Texts: Sequence>(_ query: Query, texts: Texts) -> Int where Texts.Element == String {
        var best = 0
        for text in texts where !text.isEmpty {
            best = max(best, score(query, text: text))
            if best == query.markCount { break }
        }
        return best
    }

    /// The positions of `scores` in the order they should be shown: highest first, ties and zeros
    /// in the order they came. Nil when nothing scored, so a caller keeps its own order untouched.
    static func order(of scores: [Int]) -> [Int]? {
        guard scores.contains(where: { $0 > 0 }) else { return nil }
        return scores.indices.sorted { scores[$0] != scores[$1] ? scores[$0] > scores[$1] : $0 < $1 }
    }

    /// `items` with the ones whose texts carry the marks typed in `text` first, most marks first.
    /// Everything else, and every tie, keeps the order it came in. The same items come back, always,
    /// and exactly `items` when `text` carries no marks.
    static func sorted<Item>(_ items: [Item], by text: String, texts: (Item) -> [String]) -> [Item] {
        guard items.count > 1, let query = Query(text) else { return items }
        let scores = items.map { score(query, texts: texts($0)) }
        guard let order = order(of: scores) else { return items }
        return order.map { items[$0] }
    }
}

// MARK: - Stored settings (2026-10-21, Performance Guide section 18)

/// What a `@Setting` asks of the object it lives on: a word BEFORE the value moves, with the defaults
/// key, so the object can publish once and route the change to whoever owns that key.
protocol SettingsHost: AnyObject {
    func settingWillChange(_ key: String)
}

/// The value shapes a `@Setting` holds: exactly what `@AppStorage` held in this model (Bool, Int,
/// Double, String, Data, an optional String), read and written through the same `UserDefaults`
/// calls, so every key keeps its stored form and a `defaults read` shows the same thing.
protocol SettingStorable: Equatable {
    /// The stored value, or nil when the key is absent (the wrapper then answers its default).
    static func readSetting(_ defaults: UserDefaults, key: String) -> Self?
    func writeSetting(_ defaults: UserDefaults, key: String)
}

extension Bool: SettingStorable {
    static func readSetting(_ defaults: UserDefaults, key: String) -> Bool? { defaults.object(forKey: key) as? Bool }
    func writeSetting(_ defaults: UserDefaults, key: String) { defaults.set(self, forKey: key) }
}

extension Int: SettingStorable {
    static func readSetting(_ defaults: UserDefaults, key: String) -> Int? { defaults.object(forKey: key) as? Int }
    func writeSetting(_ defaults: UserDefaults, key: String) { defaults.set(self, forKey: key) }
}

extension Double: SettingStorable {
    static func readSetting(_ defaults: UserDefaults, key: String) -> Double? { defaults.object(forKey: key) as? Double }
    func writeSetting(_ defaults: UserDefaults, key: String) { defaults.set(self, forKey: key) }
}

extension String: SettingStorable {
    static func readSetting(_ defaults: UserDefaults, key: String) -> String? { defaults.object(forKey: key) as? String }
    func writeSetting(_ defaults: UserDefaults, key: String) { defaults.set(self, forKey: key) }
}

extension Data: SettingStorable {
    static func readSetting(_ defaults: UserDefaults, key: String) -> Data? { defaults.object(forKey: key) as? Data }
    func writeSetting(_ defaults: UserDefaults, key: String) { defaults.set(self, forKey: key) }
}

extension Optional: SettingStorable where Wrapped: SettingStorable {
    /// Always `.some`: an absent key IS the value (nil), never a fall-through to a default.
    static func readSetting(_ defaults: UserDefaults, key: String) -> Wrapped?? {
        .some(Wrapped.readSetting(defaults, key: key))
    }

    func writeSetting(_ defaults: UserDefaults, key: String) {
        if let value = self {
            value.writeSetting(defaults, key: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }
}

/// A user setting stored in standard defaults under `key`, on a `SettingsHost` class.
///
/// The replacement for `@AppStorage` inside `Settings`. The SwiftUI wrapper, hosted by an
/// `ObservableObject`, published that object on its own set, again when its defaults observer
/// echoed the write, and once more for ANY defaults write in the process (a store saving its own
/// key republished every view observing `Settings`), and it published for a write of the value
/// already stored. Measured 2026-10-21 (`UnitTests/SettingPublishTests`): three to four publishes per
/// changed write, two per unchanged one, one per foreign key.
///
/// This wrapper reads the store through (a raw write by a restore or a `-seedBool` shows at the next
/// read), writes the same key the same way, and tells the host ONCE, right after the write, only when the
/// value changes. The host publishes and routes; the wrapper never echoes.
/// The key behind a `@Setting`, readable through a `Mirror` of the host: the slice test walks every
/// stored setting this way and fails on one that no slice owns.
protocol SettingKeyed {
    var settingKey: String { get }
}

@propertyWrapper
struct Setting<Value: SettingStorable>: SettingKeyed {
    let key: String
    let defaultValue: Value

    var settingKey: String { key }

    init(wrappedValue: Value, _ key: String) {
        self.key = key
        self.defaultValue = wrappedValue
    }

    /// `@Setting("key") var x: String?`: the default is nil, as `@AppStorage` had it.
    init(_ key: String) where Value: ExpressibleByNilLiteral {
        self.init(wrappedValue: nil, key)
    }

    @available(*, unavailable, message: "@Setting lives on a stored property of a SettingsHost class")
    var wrappedValue: Value {
        get { fatalError("@Setting is read through its host") }
        set { fatalError("@Setting is written through its host") }
    }

    static subscript<Host: SettingsHost>(
        _enclosingInstance host: Host,
        wrapped _: ReferenceWritableKeyPath<Host, Value>,
        storage storageKeyPath: ReferenceWritableKeyPath<Host, Self>
    ) -> Value {
        get {
            let wrapper = host[keyPath: storageKeyPath]
            return Value.readSetting(.standard, key: wrapper.key) ?? wrapper.defaultValue
        }
        set {
            let wrapper = host[keyPath: storageKeyPath]
            let current = Value.readSetting(.standard, key: wrapper.key) ?? wrapper.defaultValue
            // Written even when equal: the first write of a default value lands the key in the
            // store, exactly as the SwiftUI wrapper did.
            newValue.writeSetting(.standard, key: wrapper.key)
            // Stored first, then published. Publishing can make SwiftUI draw at once, to finish an update that
            // was already waiting: told before the write, that draw read the OLD value and used up the news, and
            // the view stayed as it was. List to Pages or Printed PDF did nothing one time in four that way
            // (Abu, 2026-12-23: "I can't switch to pdf when I am in list mode"). No subscriber wants the old value.
            if current != newValue {
                host.settingWillChange(wrapper.key)
            }
        }
    }
}

/// The SF Symbols the app uses that are newer than its floor (iOS 16.0, watchOS 9.0), each with the stand-in
/// drawn where it does not exist yet. A name the system does not know draws NOTHING, not even a gap of the
/// right size: on iOS 16 Fajr's prayer row, the Today doors and the duas led with a blank, and on iOS 16 and
/// 17 so did Arabic Text in Settings (Abu, 2026-12-21: "fix the iOS 16 blank icons too").
///
/// Every newer name goes through `named(_:)`, where it is written: `NewerSymbol.named("flask")`.
/// `NewerSymbolTests` reads the app's source against Apple's own list of when each symbol arrived and fails
/// on a newer name written bare, so a new one needs its line here first. Each stand-in is the nearest
/// picture that exists back to iOS 16.0.
enum NewerSymbol {
    static func named(_ name: String) -> String {
        guard let entry = standIns[name] else { return name }
        return entry.since.isHere ? name : entry.standIn
    }

    enum Since {
        case iOS16_1, iOS17, iOS18

        var isHere: Bool {
            switch self {
            case .iOS16_1: if #available(iOS 16.1, watchOS 9.1, *) { return true }
            case .iOS17: if #available(iOS 17.0, watchOS 10.0, *) { return true }
            case .iOS18: if #available(iOS 18.0, watchOS 11.0, *) { return true }
            }
            return false
        }
    }

    static let standIns: [String: (since: Since, standIn: String)] = [
        "arrow.down.left.and.arrow.up.right": (.iOS17, "arrow.up.left.and.arrow.down.right"),
        "book.pages": (.iOS17, "book"),
        "book.pages.fill": (.iOS17, "book.fill"),
        "calendar.badge.checkmark": (.iOS17, "calendar"),
        "car.side.fill": (.iOS16_1, "car.fill"),
        "character.magnify": (.iOS17, "text.magnifyingglass"),
        "character.square.ar": (.iOS18, "character.textbox.ar"),
        "ear.badge.waveform": (.iOS17, "ear.and.waveform"),
        "flask": (.iOS17, "testtube.2"),
        "gauge.with.dots.needle.33percent": (.iOS17, "gauge.medium"),
        "hands.and.sparkles": (.iOS17, "hands.sparkles"),
        "hands.and.sparkles.fill": (.iOS17, "hands.sparkles.fill"),
        // The Adhan tab's own symbol, and what the tab bar shows before it.
        "mecca": (.iOS18, "safari"),
        "mountain.2": (.iOS16_1, "figure.hiking"),
        "mountain.2.fill": (.iOS16_1, "triangle.fill"),
        "pencil.and.scribble": (.iOS17, "pencil.line"),
        "point.topleft.down.to.point.bottomright.curvepath": (.iOS17, "point.topleft.down.curvedto.point.bottomright.up"),
        "slider.horizontal.2.square": (.iOS17, "slider.horizontal.below.square.filled.and.square"),
        "sun.horizon": (.iOS17, "sunrise"),
        "sun.horizon.fill": (.iOS17, "sunrise.fill"),
        "textformat.ar": (.iOS18, "textformat.size.ar"),
    ]
}
