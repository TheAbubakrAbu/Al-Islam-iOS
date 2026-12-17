// watchOS is in scope too: only the iPhone can EDIT the palette (SkyColorsView is iOS-only), but the
// watch complications read it to paint the same sky gradient the home-screen widgets wear. The watch's
// copy arrives through `watchSyncedAppStorageKeys`.
#if os(iOS) || os(watchOS)
import SwiftUI

/// The two-stop gradient the sky card wears during each prayer, with the user's overrides applied.
///
/// Only the six real prayers are editable. Everything else - Friday's Jumuah, the traveling-mode pairs, the
/// optional night times - resolves to one of those six through `editableKey`, so renaming or recoloring
/// "Maghrib" also covers "Maghrib/Isha" without a second set of pickers to keep in sync.
enum SkyPalette {
    /// In the order they occur through the day, which is the order the settings screen lists them.
    static let editablePrayers = ["Fajr", "Shurooq", "Dhuhr", "Asr", "Maghrib", "Isha"]

    static let defaults: [String: [String]] = [
        "Fajr":    ["1A2748", "8F6B85"],
        "Shurooq": ["6A86B5", "F0AE7C"],
        "Dhuhr":   ["2B7FC4", "8FCBE8"],
        "Asr":     ["2F6FA8", "E5B074"],
        // The warm colour is the second one, at the horizon, where the sun has just gone down. It was
        // the other way up until 4.6.9: an orange sky over a purple horizon.
        "Maghrib": ["3A2A63", "DE7548"],
        "Isha":    ["0C1330", "25325C"],
    ]

    /// Maps any prayer the app can be "in" onto one of the six editable slots.
    static func editableKey(for transliteration: String?) -> String {
        switch transliteration {
        case "Fajr":                                        return "Fajr"
        case "Shurooq":                                     return "Shurooq"
        case "Dhuhr", "Jumuah", "Duhaa", "Dhuhr/Asr":       return "Dhuhr"
        case "Asr":                                         return "Asr"
        case "Maghrib", "Maghrib/Isha":                     return "Maghrib"
        case "Isha", "Islamic Midnight", "Last Third":      return "Isha"
        // No prayer resolved yet (no location, or before the first fetch): the night gradient reads as
        // "nothing to show" better than a bright midday sky would.
        default:                                            return "Isha"
        }
    }

    static func defaultHexes(for key: String) -> [String] {
        defaults[key] ?? defaults["Isha"]!
    }

    static func defaultColors(for key: String) -> [Color] {
        defaultHexes(for: key).map { Color(hex: $0) ?? .black }
    }
}

extension Settings {
    /// Decoded-overrides memo, keyed by the exact JSON it was decoded from. SkyView reads the gradient
    /// once per second while its clock ticks; without this every read re-ran `JSONDecoder` on a string
    /// that changes only when the user edits colors. The string compare is a few bytes.
    private static var skyGradientOverridesCache: (json: String, decoded: [String: [String]])?
    /// The memo is read and written from WidgetKit's background threads too (`sampleEntry()` for
    /// the placeholder and the gallery preview, several kinds at once), so it is locked the way
    /// `customColorLock` guards the accent memo (Quality Guide C6).
    private static let skyGradientOverridesLock = NSLock()

    private static let skyGradientSharedSuite = UserDefaults(suiteName: AppIdentifiers.appGroupSuiteName)

    /// The palette JSON as THIS process can see it: the app reads its own `@AppStorage`; a widget or
    /// other extension reads the app-group mirror (its standard defaults are its own, always empty),
    /// which is what lets the gradient widget wear the user's custom colors.
    private var resolvedSkyGradientsJSON: String {
        if Self.isAppProcess { return skyGradientsJSON }
        return Self.skyGradientSharedSuite?.string(forKey: "skyGradients") ?? skyGradientsJSON
    }

    /// Stored as JSON in `@AppStorage` because `@AppStorage` can't hold a dictionary. Absent keys fall back to
    /// the defaults, so a partially-customized palette is fine and a future seventh slot needs no migration.
    private var skyGradientOverrides: [String: [String]] {
        get {
            let json = resolvedSkyGradientsJSON
            Self.skyGradientOverridesLock.lock()
            let cached = Self.skyGradientOverridesCache
            Self.skyGradientOverridesLock.unlock()
            if let cached, cached.json == json {
                return cached.decoded
            }
            let decoded: [String: [String]]
            if let data = json.data(using: .utf8),
               let parsed = try? JSONDecoder().decode([String: [String]].self, from: data) {
                decoded = parsed
            } else {
                decoded = [:]
            }
            Self.skyGradientOverridesLock.lock()
            Self.skyGradientOverridesCache = (json, decoded)
            Self.skyGradientOverridesLock.unlock()
            return decoded
        }
        set {
            guard let data = try? JSONEncoder().encode(newValue),
                  let json = String(data: data, encoding: .utf8) else { return }
            skyGradientsJSON = json
        }
    }

    /// Hex pair for an editable slot: the user's, or the default.
    func skyGradientHexes(for key: String) -> [String] {
        guard let stored = skyGradientOverrides[key], stored.count == 2,
              stored.allSatisfy({ Color(hex: $0) != nil })
        else { return SkyPalette.defaultHexes(for: key) }
        return stored
    }

    /// The gradient to paint for whatever prayer is showing.
    func skyGradientColors(forPrayer transliteration: String?) -> [Color] {
        skyGradientHexes(for: SkyPalette.editableKey(for: transliteration))
            .map { Color(hex: $0) ?? .black }
    }

    /// The TRUE prayer period at `date`, resolved against the FULL, uncombined prayer set - never the
    /// traveling-mode pairs. This is what the sky is painted from: past Isha the sky wears Isha's colors
    /// and at Asr time Asr's, even while the list (and the current-prayer label) reads "Maghrib/Isha" or
    /// "Dhuhr/Asr" (user rule). Before the day's Fajr the previous night's period still holds, which is
    /// what the second pass over yesterday is for.
    ///
    /// It lives here, beside the palette, because every surface that paints a sky has to answer this the
    /// same way. The widgets used to answer it with the COMBINED timeline, which has no Isha boundary at
    /// all while traveling: a traveler's home screen sat on Maghrib's colors all night long while the app
    /// beside it had turned to Isha hours earlier (Abu, 2026-09-09).
    func skyPeriodName(at date: Date) -> String? {
        let calendar = Calendar.current
        for dayOffset in [0, -1] {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: date),
                  let table = getPrayerTimes(for: day, fullPrayers: true) else { continue }
            if let period = prayersIncludingOptional(table, for: day).last(where: { $0.time <= date }) {
                return period.nameTransliteration
            }
        }
        return nil
    }

    func setSkyGradient(top: Color, bottom: Color, for key: String) {
        var overrides = skyGradientOverrides
        let pair = [top.hexString, bottom.hexString]
        // Storing a pair identical to the default would make `hasCustomSkyGradients` lie, and the reset
        // button would offer to undo nothing.
        if pair == SkyPalette.defaultHexes(for: key) {
            overrides.removeValue(forKey: key)
        } else {
            overrides[key] = pair
        }
        skyGradientOverrides = overrides
    }

    var hasCustomSkyGradients: Bool { !skyGradientOverrides.isEmpty }

    func resetSkyGradients() {
        skyGradientsJSON = ""
    }
}

/// The night sky's stars, the same field wherever a sky is drawn: forty-four bright enough to place,
/// and as many faint ones behind them, which is what gives the field its depth.
///
/// A widget draws one still frame of the field (`draw(in:size:time:opacity:)`), since a widget cannot
/// animate. The app draws the `still` ones once and leaves the `twinkling` ones to Core Animation
/// (`StarFieldView`), and slides the whole field with the hour (`drift(at:)`). Sharing the generator is
/// what makes them the same sky, and both come out at the same hour.
enum SkyStars {
    struct Star {
        let x, y, radius, phase, brightness: Double
    }

    static let all: [Star] = {
        // A tiny linear congruential generator: deterministic, and no dependency on the Foundation RNG.
        var seed: UInt64 = 0x5EED_1517
        func next() -> Double {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double((seed >> 33) & 0xFFFF) / Double(0xFFFF)
        }
        // The faint ones come after the bright, so the first forty-four stay exactly where they were.
        let bright: [Star] = (0..<44).map { _ in
            Star(
                x: next(),
                // Bias toward the top: on the app's card the horizon runs 79-112 pt down its 200 pt
                // (see `SkyCard.arcTopInset`), and stars below it would be underground. The fraction
                // carries to a widget of any size.
                y: next() * 0.44,
                radius: 0.6 + next() * 1.1,
                phase: next(),
                brightness: 0.35 + next() * 0.55
            )
        }
        let faint: [Star] = (0..<44).map { _ in
            Star(x: next(), y: next() * 0.50, radius: 0.35 + next() * 0.25, phase: next(),
                 brightness: 0.25 + next() * 0.30)
        }
        return bright + faint
    }()

    /// The few bright enough to be seen twinkling, and everything else.
    static let twinkling = all.filter { $0.radius > twinkleRadius }
    static let still = all.filter { $0.radius <= twinkleRadius }
    private static let twinkleRadius = 1.25

    /// How much wider than the sky the app draws the field, so there are stars to bring in at either
    /// side as it slides, and how much of the sky's height holds any.
    static let tileWidth = 1 + 2 * maxDrift
    static let tileHeight = 0.64
    private static let maxDrift = 0.30

    /// How far across the sky the stars have moved at `date`, as a share of its width: none at midnight,
    /// further east before it and west after, the way the whole field turns through a real night. Slower
    /// than the moon on its path, so the two part as the night goes on. It jumps back at noon, when no
    /// star is out.
    static func drift(at date: Date, calendar: Calendar = .current) -> Double {
        let hours = date.timeIntervalSince(calendar.startOfDay(for: date)) / 3600
        let fromMidnight = hours < 12 ? hours : hours - 24
        return min(max(fromMidnight / 12, -1), 1) * maxDrift
    }

    /// Stars come out at night: full through Isha and the late-night times, fading in over Maghrib and
    /// back out through Fajr, and gone once the sun is up. Keyed on the TRUE (full-set) period, so the
    /// stars agree with the gradient while traveling - see `Settings.skyPeriodName(at:)`.
    static func opacity(forPeriod period: String?) -> Double {
        switch period {
        case "Isha", "Islamic Midnight", "Last Third": return 1
        case "Fajr":                                   return 0.5
        case "Maghrib":                                return 0.3
        default:                                       return 0
        }
    }

    /// One frame of the field. `time` drives the twinkle: the app passes its timeline's date, a widget
    /// passes its entry's, which freezes the field at that instant.
    static func draw(in context: inout GraphicsContext, size: CGSize, time: TimeInterval, opacity: Double) {
        guard opacity > 0.01 else { return }
        for star in all {
            // Each star twinkles on its own cycle, offset by its phase.
            let twinkle = 0.55 + 0.45 * sin(2 * .pi * (time / 4.0 + star.phase))
            draw(star, in: context, size: size, alpha: star.brightness * twinkle * opacity)
        }
    }

    /// A bloom's radius, in star radii.
    static let bloom = 2.8

    /// One star. A small hard point in a faint bloom reads as a star; the flat disc it used to be, at
    /// the same size and a third of the light, read as a grey dot.
    static func draw(_ star: Star, in context: GraphicsContext, size: CGSize, alpha: Double) {
        let center = CGPoint(x: star.x * size.width, y: star.y * size.height)
        func disc(_ radius: Double) -> Path {
            Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        }
        let tint = warmth(star).color
        if star.radius > 1.1 {
            context.fill(disc(star.radius * bloom), with: .radialGradient(
                Gradient(colors: [tint.opacity(alpha * 0.45), tint.opacity(0)]),
                center: center, startRadius: 0, endRadius: star.radius * bloom))
        }
        context.fill(disc(star.radius * 0.72), with: .color(tint.opacity(min(alpha * 1.35, 1))))
    }

    /// Most stars are white; a few burn warm and a few cold, as real ones do.
    enum Warmth: Int {
        case white, warm, cold

        var color: Color {
            switch self {
            case .white: return .white
            case .warm: return Color(red: 1, green: 0.90, blue: 0.76)
            case .cold: return Color(red: 0.78, green: 0.87, blue: 1)
            }
        }
    }

    static func warmth(_ star: Star) -> Warmth {
        switch star.phase {
        case ..<0.18: return .warm
        case 0.80...: return .cold
        default: return .white
        }
    }
}
#endif
