import SwiftUI
import Adhan
import CoreLocation
import Network
import UserNotifications
import WidgetKit
import WatchConnectivity
import os

// [Al-Adhan] This entire file is the Al-Adhan domain - copy it into that companion app whole,
// and delete it from companions that do not ship this domain.

struct AdhanSoundOption: Identifiable, Equatable {
    let id: String
    let title: String
}

/// The last calls a nag cascade ends on, on top of its regular interval (`Settings.naggingCascade`).
/// `both` is what nagging mode always did.
enum NaggingLastCalls: String, CaseIterable, Identifiable {
    case both, five, none

    var id: String { rawValue }

    var minutes: [Int] {
        switch self {
        case .both: return [10, 5]
        case .five: return [5]
        case .none: return []
        }
    }

    var title: String {
        switch self {
        case .both: return String(localized: "10 and 5 min")
        case .five: return String(localized: "5 min")
        case .none: return String(localized: "None")
        }
    }
}

extension Settings {
    /// Each adhan is one bundled recording, `<id>.caf` (AAC, the whole adhan), and two cuts a notification
    /// can carry: `<id>-30.caf` (its opening 30 seconds) and `<id>-short.caf` (a 5–15 second excerpt). iOS
    /// rejects notification sounds longer than 30 seconds and only plays PCM/IMA4, so a notification gets one
    /// of the two cuts - which one is a per-prayer choice - while in-app playback and the settings preview get
    /// the full recording. The cuts are not bundled: `AdhanClipStore` renders the selected adhan's two into
    /// Library/Sounds (where `UNNotificationSound` looks) from the full recording, which took 7 MB of IMA4 off
    /// every install. The tones (echo, takbir, chime, ring, alarm) are seconds long and ship as three
    /// identical bundled clips, as before.
    static let supportedAdhanSounds: [AdhanSoundOption] = [
        .init(id: "default", title: String(localized: "Default")),
        // A 3.6-second chime, not a call to prayer - for being told without being called. All three of its
        // clips are the same recording, because there is nothing to cut down.
        .init(id: "echo", title: String(localized: "Echo")),
        // A 2.6-second SINGLE takbir ("Allahu Akbar"), the second tone-not-adhan option: instantly
        // recognizable as the prayer app without being a full call. Like echo, all three clips are the
        // same recording. Cut from the opening of the Aaqib Azeez adhan below, ending on the first
        // takbir's decay (the RMS dip before the second "Allahu" - the pair is sung in one breath, so
        // there is no silence to cut at; a prior CC0 field recording was dropped because its second
        // takbir was clipped in the source). Mastered to match the adhan clips' loudness, hotter than
        // echo, for the "tones are too quiet" complaint. CC BY-SA 4.0, see CREDITS.md.
        .init(id: "takbir", title: String(localized: "Takbir")),

        // The three "cuts through a noisy room" tones, added for listeners who cannot pick a prayer
        // notification out of everyday background noise. Echo and Takbir both sit at 300-750 Hz, which
        // is exactly where traffic, kitchens, HVAC and speech put their own energy, so they mask easily.
        // These three put their fundamentals at 1.2-2.6 kHz (above most room noise, still below the
        // range age-related hearing loss takes first) and repeat the figure two or three times, because
        // a repeated pattern is far easier to detect in noise than one hit. All CC0, see CREDITS.md.
        // Like echo and takbir, all three clips of each are the same recording: there is nothing to cut.
        //
        // A rising three-note bell (A6-B6-E7, so 1.8-2.6 kHz), the figure struck three times, each
        // strike decaying in about half a second. The gentlest and the highest-pitched of the three.
        .init(id: "chime", title: String(localized: "Chime")),
        // A rising three-note signal (C6-D6-E6, 1.0-1.3 kHz) whose last note rings out for a full
        // second, played twice. The lowest of the three, so the one that survives a phone in a pocket.
        .init(id: "ring", title: String(localized: "Ring")),
        // Twelve 110ms beeps in three groups of four, 1.2 kHz with strong harmonics through 4.6 kHz.
        // The loudest and most cutting tone in the app, and the only one that sounds like an alarm.
        .init(id: "alarm", title: String(localized: "Alarm")),

        .init(id: "egypt", title: String(localized: "Egypt")),
        .init(id: "makkah", title: String(localized: "Makkah")),
        .init(id: "madina", title: String(localized: "Madina")),
        .init(id: "alaqsa", title: String(localized: "Al-Aqsa")),
        .init(id: "alaqsa-2", title: String(localized: "Al-Aqsa 2")),
        // Clean solo-voice adhan, CC0 via Wikimedia Commons ("Beautiful adhan" by Adam-synagda) - the
        // uploader is not the muadhin's stage name, so it's titled by style, not by name. See CREDITS.md.
        .init(id: "serene", title: String(localized: "Serene")),

        // Adhan by Aaqib Azeez, CC BY-SA 4.0 via Wikimedia Commons (see CREDITS.md). Its -30 cut ends on a
        // natural phrase boundary at ~27.7s rather than a mid-phrase fade.
        .init(id: "aaqib", title: "ʿĀqib ʿAzīz"),
        .init(id: "abdulbaset", title: "ʿAbd al-Bāsiṭ"),
        .init(id: "abdulghaffar", title: "ʿAbd al-Ghaffār"),
        .init(id: "al-qatami", title: "Al-Qaṭāmī"),
        // The two Minshawi recordings are SWAPPED relative to their clip names: the one bundled as
        // `minshawi-2.caf` is the one titled "Minshawi 1", and vice versa. The titles moved, the ids did
        // not - an id is what a selection is stored as, so renaming the ids (or the .caf files) would have
        // silently handed every existing listener the other recording. Listed in title order so the picker
        // still reads 1 then 2.
        .init(id: "minshawi-2", title: "Al-Minshāwī 1"),
        .init(id: "minshawi-1", title: "Al-Minshāwī 2"),
        // Mishary Alafasy, from Islamic Network (aladhan.com), added on Abu's word on 2026-12-30: the site lets apps
        // bundle it, but nothing found shows permission from him. If he or his team object, this line, its cuts, its
        // credit and `mishary.caf` go together; whoever had chosen it falls back to the default adhan.
        .init(id: "mishary", title: "Mishārī al-ʿAfāsī"),
        .init(id: "zakariya", title: "Zakariyyā")
    ]

    /// What the ALERT TONE picker offers: the system sound and the short tones, never a call to prayer.
    /// The alert tone plays for prenotifications, the optional times, and prayers whose adhan is
    /// switched off - exactly the moments an adhan would defeat the point. Ordered by how far each one
    /// carries, from the soft Echo up to Alarm, so a listener who cannot hear one can walk down the list.
    static let alertToneIDs: Set<String> = ["default", "echo", "takbir", "chime", "ring", "alarm"]
    static let supportedAlertTones: [AdhanSoundOption] = supportedAdhanSounds.filter {
        alertToneIDs.contains($0.id)
    }
    static let supportedAlertToneIDs = Set(supportedAlertTones.map(\.id))

    /// The calls to prayer alone: the second group of the ADHAN SOUND picker, which lists the tones
    /// (`supportedAlertTones`, "Default" included) first and these after them, so a listener picking an
    /// adhan is not reading Chime and Alarm in the same run as Makkah and Madina.
    static let supportedAdhanRecordings: [AdhanSoundOption] = supportedAdhanSounds.filter {
        !alertToneIDs.contains($0.id)
    }

    /// The adhan a fresh install gets: whichever clip is *titled* "Minshawi 1", which after the swap above
    /// is the one bundled as `minshawi-2`.
    static let defaultAdhanSoundID = "minshawi-2"
    static let adhanNotificationClipSuffix = "-30"
    static let adhanShortClipSuffix = "-short"

    /// Which cut of the adhan a prayer's notification plays. Both fit inside iOS's 30-second ceiling.
    enum AdhanClipLength {
        case full, short
        var suffix: String {
            switch self {
            case .full: return Settings.adhanNotificationClipSuffix
            case .short: return Settings.adhanShortClipSuffix
            }
        }
    }

    /// Per-prayer opt-in to the short cut. Prayers with no toggle of their own - Friday's Jumuah and the
    /// traveling-mode pairs - inherit from whichever prayer owns their notification preferences, matching
    /// how `notifTable` already routes them.
    func adhanClipLength(forPrayer transliteration: String) -> AdhanClipLength {
        let useShort: Bool
        switch transliteration {
        case "Fajr":                          useShort = shortAdhanFajr
        case "Dhuhr", "Jumuah", "Dhuhr/Asr":  useShort = shortAdhanDhuhr
        case "Asr":                           useShort = shortAdhanAsr
        case "Maghrib", "Maghrib/Isha":       useShort = shortAdhanMaghrib
        case "Isha":                          useShort = shortAdhanIsha
        default:                              useShort = false
        }
        return useShort ? .short : .full
    }

    /// Whether this prayer's at-time notification carries the chosen adhan, or just the system sound.
    /// Routed the same way as `adhanClipLength`, so Jumuah and the traveling pairs follow their base prayer.
    func playsAdhanSound(forPrayer transliteration: String) -> Bool {
        switch transliteration {
        case "Fajr":                          return adhanSoundFajr
        case "Dhuhr", "Jumuah", "Dhuhr/Asr":  return adhanSoundDhuhr
        case "Asr":                           return adhanSoundAsr
        case "Maghrib", "Maghrib/Isha":       return adhanSoundMaghrib
        case "Isha":                          return adhanSoundIsha
        // Shurooq and the optional times never carry an adhan; `prayerNotificationSound` already returns
        // `.default` for them before this is consulted.
        default:                              return false
        }
    }

    static let supportedAdhanSoundIDs = Set(supportedAdhanSounds.map(\.id))
    private static var adhanSoundResourceCache: [String: String?] = [:]

    /// Forget every resolved clip: the on-device cuts just changed (rendered, or pruned).
    static func invalidateAdhanSoundResourceCache() {
        assert(Thread.isMainThread, "invalidateAdhanSoundResourceCache must be called on the main thread")
        adhanSoundResourceCache.removeAll()
    }

    /// Resolves a picker id to a `.caf` resource name, or `nil` for "Default" and for any id whose clip
    /// isn't available yet. `variant` picks the full recording ("") or one of the two cuts. The full
    /// recordings and the tones' clips are bundled; an adhan's cuts are rendered on the device by
    /// `AdhanClipStore` (a nil here means "not rendered yet" - the store reschedules once they are).
    private func adhanSoundResource(for selection: String, variant: String) -> String? {
        // The static cache is a plain Dictionary; every current caller is main-confined and this keeps
        // that invariant enforced rather than remembered.
        assert(Thread.isMainThread, "adhanSoundResource(for:variant:) must be called on the main thread")
        let resource = selection + variant
        if let cached = Self.adhanSoundResourceCache[resource] {
            return cached
        }

        let resolved: String? = {
            guard selection != "default", Self.supportedAdhanSoundIDs.contains(selection) else { return nil }
            #if os(iOS)
            if !variant.isEmpty, AdhanClipStore.cuts[selection] != nil {
                return AdhanClipStore.isReady(resource: resource) ? resource : nil
            }
            #endif
            guard Bundle.main.path(forResource: resource, ofType: "caf") != nil else { return nil }
            return resource
        }()

        Self.adhanSoundResourceCache[resource] = resolved
        return resolved
    }

    /// Resource name (no extension) of the full-length adhan, for in-app playback and the preview button.
    func adhanFullSoundResource(for selection: String) -> String? {
        adhanSoundResource(for: selection, variant: "")
    }

    /// Filename of the notification cut, for `UNNotificationSound` (which finds the rendered cuts in
    /// Library/Sounds by name). Falls back to the 30-second cut when the requested short clip isn't
    /// available, so a missing asset degrades to a longer adhan rather than silence.
    func adhanNotificationSoundFilename(for selection: String, length: AdhanClipLength = .full) -> String? {
        let resource = adhanSoundResource(for: selection, variant: length.suffix)
            ?? adhanSoundResource(for: selection, variant: Self.adhanNotificationClipSuffix)
        return resource.map { "\($0).caf" }
    }

    // MARK: - Alert tone

    /// The tone for notifications that are TELLING rather than CALLING: a pre-alert ("Dhuhr in 15
    /// minutes"), one of the non-obligatory times (Shurooq, Duhaa, Islamic Midnight, Last Third), or a
    /// prayer whose adhan the user has switched off.
    ///
    /// All of those used to fall through to `UNNotificationSound.default`: the system tri-tone, which
    /// is indistinguishable from every other app's alert, so a reader had no way to know a notification
    /// came from the prayer app at all. That was the whole of the complaint, and it was never a missing
    /// recording: `echo` has been bundled the entire time, described in `supportedAdhanSounds` as "a
    /// 3.6-second chime, not a call to prayer, for being told without being called". Nothing consulted
    /// it for these notifications because the guards returned `.default` first.
    ///
    /// Always the `-short` cut. A pre-alert that plays 30 seconds of adhan and is then followed by the
    /// real adhan 15 minutes later is worse than the tri-tone, not better.
    static let defaultAlertToneID = "echo"

    /// Filename of the alert tone, for `UNNotificationSound`. Nil means "use the system sound", either
    /// because the user chose Default or because the clip is missing from the bundle. Same resolver
    /// as the adhan (short cut, -30 fallback) - only the Default escape differs.
    func alertToneSoundFilename(for selection: String) -> String? {
        guard selection != "default" else { return nil }
        return adhanNotificationSoundFilename(for: selection, length: .short)
    }

    /// Repairs a selection stored by an older build, or pushed over by a Watch still running one: ids used
    /// to carry the `-30` suffix of the notification clip, and now name the adhan itself.
    static func normalizedAdhanSoundID(_ stored: String) -> String {
        let base = stored.hasSuffix(adhanNotificationClipSuffix)
            ? String(stored.dropLast(adhanNotificationClipSuffix.count))
            : stored
        return supportedAdhanSoundIDs.contains(base) ? base : defaultAdhanSoundID
    }

    func normalizeAdhanSoundSelection() {
        let normalized = Self.normalizedAdhanSoundID(adhanNotificationSound)
        if normalized != adhanNotificationSound {
            adhanNotificationSound = normalized
        }
    }

    private static let didAdoptMinshawiDefaultKey = "didAdoptMinshawiAdhanDefault"

    /// One-time startup migrations for the adhan sound selection. These write straight to `UserDefaults`
    /// (where `@Setting` reads from) instead of going through the property, so they can run inside
    /// `Settings.init` without the `didSet` kicking off a prayer-time refresh mid-initialization.
    func runAdhanSoundStartupMigrations() {
        let defaults = UserDefaults.standard
        let key = "adhanNotificationSound"

        if let stored = defaults.string(forKey: key) {
            let normalized = Self.normalizedAdhanSoundID(stored)
            if normalized != stored {
                defaults.set(normalized, forKey: key)
            }
        }

        // The alert tone stopped offering adhans (it plays exactly where the adhan was declined).
        // A selection stored by an older build may still name one - clamp it to the chime, the
        // closest legal thing to "a distinct app sound".
        if let storedTone = defaults.string(forKey: "alertToneSound"),
           !Self.supportedAlertToneIDs.contains(storedTone) {
            defaults.set(Self.defaultAlertToneID, forKey: "alertToneSound")
        }

        // Minshawi 1 became the app's adhan. Adopt it once for everyone, including users who had already
        // picked something else, then never touch the choice again - the flag is what keeps a later re-pick
        // from being stomped on the next launch.
        if !defaults.bool(forKey: Self.didAdoptMinshawiDefaultKey) {
            defaults.set(true, forKey: Self.didAdoptMinshawiDefaultKey)
            // An explicit prior choice is NEVER overwritten. The old behavior force-adopted Minshawi 1
            // over whatever was stored - so a user who had deliberately chosen "Default" tapped a
            // notification, the relaunch ran this migration, and their selection silently became
            // Minshawi 1. A device that never set the key already resolves to `defaultAdhanSoundID`
            // through the `@Setting` default, which is all the adoption this migration ever needed.
            //
            // Nor is there a migration for the title swap above: anyone already listening to a Minshawi
            // adhan keeps the exact recording they picked (the ids never moved). It is now labelled with
            // the other number in the picker, which is the point of the swap.
        }
    }

    /// Accuracy while simply tracking where you are. 100 m costs a fraction of the power of `Best` (which
    /// pins the GPS chip), and is far finer than prayer times need: 100 m of longitude shifts solar noon by
    /// about a quarter of a second, and the Qibla bearing by a rounding error. `Best` is switched on only for
    /// the bounded refinement burst in `beginLocationRefinement`.
    static let restingAccuracy = kCLLocationAccuracyHundredMeters

    static let locationManager: CLLocationManager = {
        let lm = CLLocationManager()
        lm.desiredAccuracy = restingAccuracy
        lm.distanceFilter = halfMile
        return lm
    }()

    // MARK: - Location accuracy / refinement state
    //
    // iOS uses coarse significant-location-change monitoring in the background (battery friendly), so a
    // single, possibly-rough fix tends to "stick" while you stay in one place. When an accuracy-sensitive
    // view is open we briefly switch to high-accuracy continuous updates to lock in the exact spot, then
    // stop. While actually moving (road trip / walk / flight) we throttle commits so prayer times and the
    // city label don't churn on every cell-tower hop.
    private static var isRefiningLocation = false
    /// The burst under way is Flight Mode's search for the plane (`searchForFlightFix`): it ends on
    /// the first fix good enough to follow a route from, and tells Flight Mode when it stops.
    private static var isFlightSearch = false
    /// A fix this sharp ends a flight search. A route is followed across hundreds of kilometres,
    /// so the compass's 12 m would only keep the GPS on (and commit a new place every second at
    /// an aircraft's speed) for nothing.
    private static let flightSearchTargetAccuracy: CLLocationDistance = 100   // m
    private static var refinementStartedAt: Date?
    private static var refinementTimeout: DispatchWorkItem?
    private static var lastFixAccuracy: CLLocationDistance?

    private static let lastFixAtKey = "lastLocationFixAt"
    /// When the last location fix was committed. Persisted (app group), so a cold launch in airplane
    /// mode knows how old the saved city label really is instead of assuming it's current.
    private static var lastLocationCommitAt: Date? {
        get { anchorStore?.object(forKey: lastFixAtKey) as? Date }
        set {
            guard let store = anchorStore else { return }
            if let newValue {
                store.set(newValue, forKey: lastFixAtKey)
            } else {
                store.removeObject(forKey: lastFixAtKey)
            }
        }
    }

    private static let lastFixSeenAtKey = "lastLocationSeenAt"
    /// When a usable fix last arrived, committed or not. A phone that has not moved commits nothing, so
    /// the stamp above can be days old at home; this one says the place was looked at and still holds.
    private static var lastLocationSeenAt: Date? {
        get { anchorStore?.object(forKey: lastFixSeenAtKey) as? Date }
        set { anchorStore?.set(newValue, forKey: lastFixSeenAtKey) }
    }

    /// The place being committed, while its city is looked up. `currentLocation` is still the old one until
    /// then, and a forced fetch in between looked the OLD one up again, which cancelled the new.
    @MainActor private static var committingCoord: CLLocationCoordinate2D?

    /// The name `setCityNameAside` took off the place, and where it was good.
    private static var cityInDoubt: (city: String, countryCode: String, anchor: CLLocation)?

    /// When the phone's place was last committed from a fix: how fresh "where the phone last was"
    /// is, for a flight that starts from it (`FlightMode.turnOn`).
    static var lastLocationFixAt: Date? { lastLocationCommitAt }

    /// Stop the high-accuracy burst once a fix this good arrives.
    private static let refinementTargetAccuracy: CLLocationDistance = 12   // m
    /// Hard cap on how long the burst runs, in case a good fix never arrives.
    private static let refinementMaxDuration: TimeInterval = 25            // s
    /// The cap actually in force for the current burst (offline acquisition uses a longer one).
    private static var activeRefinementMaxDuration: TimeInterval = refinementMaxDuration
    /// Offline (airplane-mode) GPS acquisition burst cap. A one-shot `requestLocation` almost never
    /// locks without network assistance data - unassisted GPS needs continuous acquisition time, and a
    /// cold start can take a minute. This is why a whole flight used to pass with zero fixes.
    private static let offlineAcquisitionMaxDuration: TimeInterval = 90    // s
    /// Ignore sub-jitter coordinate changes when refining in place.
    /// A refining fix is committed only when it moves the saved point this far or sharpens the
    /// accuracy by `refineMinAccuracyGain`. Each commit is a `currentLocation` publish (a JSON encode,
    /// an App Group write and ~40 Adhan-tab observers), and indoors the burst used to commit every
    /// 8 m / 5 m wobble for its full 25 s - that relayout was the "lag" people reported.
    private static let refineMinMove: CLLocationDistance = 30              // m
    private static let refineMinAccuracyGain: CLLocationDistance = 20      // m
    /// While moving, don't recompute more often than this even past the distance threshold.
    private static let movingCommitMinInterval: TimeInterval = 30          // s
    /// A move at least this large commits immediately even inside `movingCommitMinInterval`: a road trip
    /// covers about a kilometre in 30 s, so anything bigger is a flight, a wake after a long gap or a
    /// simulated jump - exactly the fixes the traveling check must not lose. Smaller moves inside the
    /// interval are deferred to its end rather than dropped (see `deferMovingCommit`).
    private static let movingCommitBypassDistance: CLLocationDistance = 8_000   // m ≈ 5 mi
    private static var deferredMovingCommit: DispatchWorkItem?
    /// Refinements that move at least this far also recompute prayer times (smaller moves don't matter).
    private static let prayerRecomputeDistance: CLLocationDistance = 75    // m
    
    private static let geocoder = CLGeocoder()
    private static var cachedPlacemark: (coord: CLLocationCoordinate2D, city: String, countryCode: String)?
    private static var latestGeocodeCoord: CLLocationCoordinate2D?
    private struct RawPrayerCacheKey: Hashable {
        let year: Int
        let month: Int
        let day: Int
        let latitude: Double
        let longitude: Double
        let calculation: String
        let hanafiMadhab: Bool
        let highLatitudeRule: String
        let offsets: [Int]
        /// The angles behind "Custom Angles" - in the KEY, not just handled by didSet invalidation,
        /// because write paths that bypass the didSet (watch-sync apply writes raw defaults) would
        /// otherwise serve stale times for already-computed days. Same bug class as the Hijri offset.
        let customAngles: [Double]
        /// In the key because the Umm al-Qura Ramadan Isha extension consults the ADJUSTED hijri month.
        let hijriOffset: Int
    }

    private static var rawPrayerCache: [RawPrayerCacheKey: [Prayer]] = [:]
    /// Insertion order for eviction. Room for the 13-month prayer calendar (~400 days) plus the
    /// countdown, widget and tracker days: a `[Prayer]` is a handful of small structs, so 420 entries
    /// is well under a megabyte. The old cap of 96 was smaller than the calendar it served, so the
    /// build evicted its own first months and every later render recomputed them. Eviction drops only
    /// the OLDEST entry - the older cap-10 `removeAll` wipe meant a month calendar render thrashed the
    /// cache to zero hits and even evicted *today* out from under the countdown.
    private static var rawPrayerCacheOrder: [RawPrayerCacheKey] = []
    /// Index of the oldest live entry in `rawPrayerCacheOrder`: eviction advances it instead of
    /// `removeFirst()` (a shift of the whole array), and the consumed prefix is dropped in one go
    /// once it grows.
    private static var rawPrayerCacheEvictionHead = 0
    private static let rawPrayerCacheLimit = 420

    /// Drops memoized prayer times. Needed when something that is *baked into* a cached `Prayer` changes but
    /// isn't part of the cache key - custom prayer names, which alter the struct without altering the times.
    static func invalidatePrayerComputationCache() {
        rawPrayerCache.removeAll(keepingCapacity: true)
        rawPrayerCacheOrder.removeAll(keepingCapacity: true)
        rawPrayerCacheEvictionHead = 0
    }
    private static let geocodeActor = GeocodeActor()
    /// The interface language the stored city label was geocoded in (`fetchPrayerTimes` re-asks on a change).
    private static let cityLabelLanguageKey = "currentLocationLabelLanguage"
    /// The same for the home city's label (`refreshHomeLabelForLanguage`).
    private static let homeLabelLanguageKey = "homeLocationLabelLanguage"

    /// The region half of a "City, Region" label. An Arabic label with a Latin state code ("إيرفين، CA") reads
    /// broken, so Arabic takes the country's name when the geocoder answers with a code.
    private static func labelRegion(_ placemark: CLPlacemark) -> String? {
        if let area = placemark.administrativeArea, !(AppLanguage.isArabicScript && area.allSatisfy(\.isASCII)) { return area }
        return placemark.country
    }

    /// The home city's label in the interface language: it was saved in whichever language was active when it
    /// was set, and the traveling banner shows it. Once per language; the coordinates stay as saved. Favorites
    /// are left alone, because their labels are matched as keys.
    func refreshHomeLabelForLanguage() {
        // A label made before this key existed was made in English: an English install is not stale, and
        // never re-geocodes (and rewrites) a home it already has.
        guard Self.isAppProcess, !Self.homeRelabelInFlight, let home = homeLocation, !home.city.contains("("),
              (UserDefaults.standard.string(forKey: Self.homeLabelLanguageKey) ?? "en") != AppLanguage.code else { return }
        let locale = Locale(identifier: AppLanguage.code)
        Self.homeRelabelInFlight = true
        Task { @MainActor in
            defer { Self.homeRelabelInFlight = false }
            let location = CLLocation(latitude: home.latitude, longitude: home.longitude)
            guard let placemark = try? await CLGeocoder().reverseGeocodeLocation(location, preferredLocale: locale).first,
                  let city = placemark.locality ?? placemark.subLocality ?? placemark.subAdministrativeArea ?? placemark.name
            else { return }
            let label = Self.labelRegion(placemark).map { "\(city), \($0)" } ?? city
            // Only if home is still where it was when the lookup started.
            if let now = homeLocation, now.latitude == home.latitude, now.longitude == home.longitude, now.city != label {
                homeLocation = Location(city: label, latitude: home.latitude, longitude: home.longitude)
            }
            UserDefaults.standard.set(AppLanguage.code, forKey: Self.homeLabelLanguageKey)
        }
    }
    /// One home relabel at a time: a failed lookup writes no language, so every refresh would start another.
    private static var homeRelabelInFlight = false
    private static let networkMonitor = NWPathMonitor()
    private static let networkMonitorQueue = DispatchQueue(label: AppIdentifiers.networkMonitorQueueLabel)
    private static var didStartNetworkMonitor = false
    private static var isNetworkReachable = true
    /// Whether anything at all answers: in airplane mode, over the ocean, nothing does (Flight Mode).
    static var isOnline: Bool { isNetworkReachable }
    /// Whether the phone has a mobile network, which it does not at cruise.
    private(set) static var hasCellular = false
    private static var pendingGeocodeCoord: CLLocationCoordinate2D?
    
    private static let oneMile: CLLocationDistance = 1609.34   // m
    private static let halfMile: CLLocationDistance = 500      // m
    private static let maxAge: TimeInterval = 180              // s
    
    /// The distance from home at which prayers may be shortened (qasr). 48 miles is the classical
    /// two-marhalah threshold. The single source of truth - `checkIfTraveling` compares against this, and
    /// nothing else should restate the number.
    static let travelThresholdM: CLLocationDistance = 48 * oneMile   // ≈ 77 249 m

    /// How far back inside the threshold you must come before traveling mode switches itself OFF again. Kept to
    /// a single mile: enough that GPS jitter alone can't flip the mode back and forth on the 48-mile line, small
    /// enough that the threshold stays essentially exact.
    static let travelHysteresisM: CLLocationDistance = 1 * oneMile   // ≈ 1 609 m

    /// Inside this window an auto-change banner is posted silently and replaces the previous one, instead of
    /// ringing again. A backstop for the case hysteresis can't cover: genuinely crossing back and forth over
    /// the line (a commute that straddles it). It never drops an announcement - see `postAutoChangeNotification`.
    static let travelNotifyCooldown: TimeInterval = 30 * 60

    /// How far you can be from where a city name was *resolved* and still plausibly be in that city. Wide
    /// enough to cover a large metro area and a commute across it; narrow enough that a long drive, or the
    /// first hour of a flight, stops the app from claiming you are somewhere you left.
    private static let sameCityRadius: CLLocationDistance = 25_000   // 25 km ≈ 15.5 mi

    private static let cityAnchorLatitudeKey = "cityAnchorLatitude"
    private static let cityAnchorLongitudeKey = "cityAnchorLongitude"
    private static let anchorStore = UserDefaults(suiteName: AppIdentifiers.appGroupSuiteName)

    /// The coordinate at which the current city label was last resolved by the geocoder. Persisted, so a cold
    /// launch in airplane mode still knows whether the saved city name is still true.
    private static var cityAnchor: CLLocation? {
        get {
            guard let store = anchorStore, store.object(forKey: cityAnchorLatitudeKey) != nil else { return nil }
            return CLLocation(latitude: store.double(forKey: cityAnchorLatitudeKey),
                              longitude: store.double(forKey: cityAnchorLongitudeKey))
        }
        set {
            guard let store = anchorStore else { return }
            guard let newValue else {
                store.removeObject(forKey: cityAnchorLatitudeKey)
                store.removeObject(forKey: cityAnchorLongitudeKey)
                return
            }
            store.set(newValue.coordinate.latitude, forKey: cityAnchorLatitudeKey)
            store.set(newValue.coordinate.longitude, forKey: cityAnchorLongitudeKey)
        }
    }

    private static func ensureNetworkMonitorStarted() {
        // Extensions (widgets) don't geocode or refetch on reconnect; a path monitor there is pure overhead.
        guard Settings.isAppProcess else { return }
        guard !didStartNetworkMonitor else { return }
        didStartNetworkMonitor = true

        // The handler arrives on the monitor's own queue, but every piece of state it touches
        // (`isNetworkReachable`, `pendingGeocodeCoord`) is read by the main-confined prayer pipeline - so hop
        // to main FIRST and do all reads/writes there. This keeps the entire location/prayer state
        // main-confined, with no cross-thread mutation left anywhere in the pipeline.
        networkMonitor.pathUpdateHandler = { path in
            let isNowReachable = (path.status == .satisfied)
            let hasMobileNetwork = path.availableInterfaces.contains { $0.type == .cellular }
            Task { @MainActor in
                let becameReachable = isNowReachable && !isNetworkReachable
                #if os(iOS)
                let changed = isNowReachable != isNetworkReachable
                hasCellular = hasMobileNetwork
                #endif
                isNetworkReachable = isNowReachable
                #if os(iOS)
                // Signal lost or found: the two things that most often mean a door closed or a
                // plane landed. Flight Mode looks again at which it is.
                if changed { FlightMode.shared.refresh() }
                if becameReachable { FlightMode.shared.signalReturned() }
                #endif

                guard becameReachable else { return }

                let pending = pendingGeocodeCoord
                pendingGeocodeCoord = nil
                guard pending != nil else { return }
                // Geocode where we are *now*, not the coordinate that was queued when the signal dropped.
                // `updateCity` writes the coordinates it is handed straight into `currentLocation`, so feeding
                // it the stale one would teleport a passenger who lost signal over the Atlantic back there the
                // moment their phone reconnects on the ground in Istanbul.
                let coord = committingCoord ?? Settings.shared.currentLocation.map {
                    CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude)
                } ?? pending!

                // Ask for a fresh fix too: significant-change monitoring leans on cell towers, so a flight in
                // airplane mode delivers no updates at all, and the newest coordinate we hold may be the
                // departure airport.
                Settings.locationManager.requestLocation()

                await Settings.shared.updateCity(latitude: coord.latitude, longitude: coord.longitude)
                Settings.shared.fetchPrayerTimes(force: true)
            }
        }

        networkMonitor.start(queue: networkMonitorQueue)
    }

    private func queueGeocodeForReconnect(_ coord: CLLocationCoordinate2D) {
        Self.pendingGeocodeCoord = coord
    }

    private func isNetworkGeocodeError(_ error: Error) -> Bool {
        if let clError = error as? CLError {
            return clError.code == .network
        }

        let nsError = error as NSError
        return nsError.domain == kCLErrorDomain && nsError.code == CLError.Code.network.rawValue
    }
    
    // AUTHORIZATION CHANGES
    func locationManager(_ mgr: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        // The location question has an answer: whatever waited on it goes now (the Adhan tab's
        // notification question, see `requestLocationIfUndetermined`). The callback that arrives with
        // the manager itself reports `.notDetermined` and releases nothing. Here because this is the
        // callback the app implements: if `locationManagerDidChangeAuthorization(_:)` is ever adopted,
        // iOS stops calling this one, so move the release with it. Missing it would degrade, not hang:
        // the next activation's refresh asks for notifications anyway.
        if status != .notDetermined, !Self.locationAnswerWaiters.isEmpty {
            let waiters = Self.locationAnswerWaiters
            Self.locationAnswerWaiters.removeAll()
            DispatchQueue.main.async { waiters.forEach { $0() } }
        }
        #if os(iOS)
        // The welcome's page and the Adhan tab's cards show the status (`PermissionAsker`, PermissionsSheet.swift).
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: Self.locationAuthorizationDidChange, object: nil)
        }
        #endif

        switch status {
        case .authorizedAlways, .authorizedWhenInUse:
            // Guarded: this path runs on every authorization callback, and the guard keeps even the
            // defaults write off it (a `@Setting` write of an unchanged value publishes nothing, but
            // still touches the store).
            if showLocationAlert { showLocationAlert = false }
            // One self-terminating fix. The watch used to also `startUpdatingLocation()` here, which kept
            // 100 m continuous updates streaming for its entire foreground life; a wrist app that shows
            // prayer times needs one fix on wake plus the foreground cadence (`AppLifecycle`), not a
            // live track.
            mgr.requestLocation()
            #if os(iOS)
            mgr.startMonitoringSignificantLocationChanges()
            // Visits: iOS's own low-power notice that the phone has settled somewhere. At an
            // airport that is the moment to offer Flight Mode (`FlightMode.noteArrival`).
            mgr.startMonitoringVisits()
            #endif
            
        case .denied where !locationNeverAskAgain:
            showLocationAlert = true

        case .restricted, .notDetermined:
            logger.debug("Location authorization is restricted or not determined.")
            break

        default: break
        }
    }
    
    // MAIN LOCATION CALLBACK
    func locationManager(_ mgr: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        guard let loc = locs.last else { return }

        let isValid = loc.horizontalAccuracy > 0
        // An approximate location is worked out only a few times an hour, so its newest fix can be older than five
        // minutes (2026-12-26).
        let isFresh = abs(loc.timestamp.timeIntervalSinceNow) <= (mgr.accuracyAuthorization == .reducedAccuracy ? 3600 : 300)
        guard isValid && isFresh else { return }
        noteFixSeen(loc)

        // Altitude rides along with the fix (shown under the expanded Qibla compass). A
        // non-positive `verticalAccuracy` means this fix carries no usable altitude at all - keep
        // whatever the last good one said rather than replacing it with a fabricated 0 m.
        if loc.verticalAccuracy > 0 {
            let reading = (metres: loc.altitude, accuracy: loc.verticalAccuracy)
            Task { @MainActor in
                let altitude = LiveAltitude.shared
                // Guarded: this runs on every fix, and an unchanged publish re-renders the row. The
                // only reader prints whole metres (`formatElevation`) and never the accuracy, so a fix
                // that would print the same number does not publish (Phase 10.8: the GPS burst's
                // sub-metre jitter re-rendered every LiveState observer on the tab once a second).
                if altitude.reading.map({ $0.metres.rounded() }) != reading.metres.rounded() {
                    altitude.reading = reading
                }
            }
        }

        #if os(iOS)
        // Flight Mode reads the fix first (speed and height: in an aircraft, landed, held at the
        // gate), so the commit below already schedules against the re-anchored flight.
        FlightMode.shared.note(fix: loc)
        // Standing still, with a sharp fix: if that is an airport, Flight Mode offers itself on
        // the Adhan tab. (The banner is only ever earned by a visit, below.)
        if loc.speed >= 0, loc.speed < 2, loc.horizontalAccuracy <= 100 {
            FlightMode.shared.noteArrival(
                at: FlightCoordinate(latitude: loc.coordinate.latitude, longitude: loc.coordinate.longitude),
                accuracy: loc.horizontalAccuracy, time: loc.timestamp)
        }
        #endif

        if Self.isRefiningLocation {
            commitLocation(loc, refining: true)
            let elapsed = Date().timeIntervalSince(Self.refinementStartedAt ?? Date())
            // Flight Mode's search is for the GPS itself: a sharp position with no speed is Wi-Fi
            // or cell towers answering (on a plane, the cabin router's last address), and ending
            // on it would stop the search the moment it began, every time.
            let found = Self.isFlightSearch
                ? loc.horizontalAccuracy <= Self.flightSearchTargetAccuracy && loc.speed >= 0
                    && abs(loc.timestamp.timeIntervalSinceNow) <= 120
                : loc.horizontalAccuracy <= Self.refinementTargetAccuracy
            if found || elapsed >= Self.activeRefinementMaxDuration {
                endLocationRefinement()
            }
        } else {
            commitLocation(loc, refining: false)
        }
    }

    #if os(iOS)
    /// The phone has settled somewhere, or left (iOS decides; delivered in the background too, to
    /// an app allowed Always). Both matter only to Flight Mode: settling at an airport raises its
    /// question and earns the banner behind it, and leaving again takes the banner back.
    func locationManager(_ mgr: CLLocationManager, didVisit visit: CLVisit) {
        guard visit.horizontalAccuracy > 0 else { return }
        let point = FlightCoordinate(latitude: visit.coordinate.latitude, longitude: visit.coordinate.longitude)
        guard visit.departureDate == .distantFuture else {
            // Left again: a stop at an airport too short to be a flight takes its banner back.
            FlightMode.shared.noteDeparture(from: point, time: visit.departureDate)
            return
        }
        FlightMode.shared.noteArrival(
            at: point, accuracy: visit.horizontalAccuracy,
            time: visit.arrivalDate == .distantPast ? Date() : visit.arrivalDate, settled: true)
    }
    #endif

    /// Seeds the home location from the current location the first time we have a valid fix.
    /// A freshly installed app - or an existing user who never set a home - automatically adopts the
    /// first location it gets as home, so Traveling Mode and travel-distance work out of the box.
    /// Once a home exists it is never overwritten here.
    @MainActor
    func seedHomeLocationIfNeeded() {
        guard homeLocation == nil,
              let current = currentLocation,
              current.latitude != 1000,
              current.longitude != 1000 else { return }
        withAnimation {
            homeLocation = current
        }
    }

    #if os(iOS)
    /// The place prayer times are for, chosen on a map by someone who keeps location off (App Store suggestion:
    /// "Allow to choose city manually"). It stands where a fix would: the times, the Qiblah, the widgets and the
    /// Watch all read `currentLocation`. A real fix takes over the moment there is one (`noteFixSeen`), so turning
    /// location on later never leaves an old choice behind.
    ///
    /// Home comes along when it was only ever this choice: a first pick changed for another city is no journey,
    /// and Traveling Mode measures from home.
    func chooseCity(_ place: Location) {
        guard CLLocationCoordinate2DIsValid(place.coordinate) else { return }
        let homeWasChosenHere = cityChosenByHand && homeLocation != nil && homeLocation == currentLocation
        currentLocation = place
        // Unknown until the lookup below; the method chosen by country waits for it.
        currentCountryCode = ""
        cityChosenByHand = true
        if homeLocation == nil || homeWasChosenHere { homeLocation = place }
        fetchPrayerTimes(force: true)
        reloadWidgets(deferred: true)
        Task { @MainActor in
            await updateCity(latitude: place.latitude, longitude: place.longitude)
            // The lookup names the city its own way ("Cairo, Cairo Governorate"): home keeps the same words, so
            // the next change still sees them as one place.
            if cityChosenByHand, homeLocation?.latitude == place.latitude, homeLocation?.longitude == place.longitude,
               let current = currentLocation {
                homeLocation = current
            }
            // With the country known, the method for it.
            fetchPrayerTimes(force: true)
        }
    }
    #endif

    /// A usable fix has arrived, whether or not it is worth committing. A name set aside for want of one
    /// comes back when the phone turns out to be where the name was good.
    private func noteFixSeen(_ loc: CLLocation) {
        if cityChosenByHand { cityChosenByHand = false }
        // Written at most once a minute: a burst brings a fix every second.
        if Self.lastLocationSeenAt.map({ abs(Date().timeIntervalSince($0)) >= 60 }) ?? true { Self.lastLocationSeenAt = Date() }

        #if os(iOS)
        // A cell tower's guess is too wide to say which city this is.
        guard let aside = Self.cityInDoubt, loc.horizontalAccuracy <= 5_000 else { return }
        Self.cityInDoubt = nil
        guard aside.anchor.distance(from: loc) <= Self.sameCityRadius,
              let cur = currentLocation, cur.city.contains("(") else { return }
        withAnimation {
            currentLocation = Location(city: aside.city, latitude: cur.latitude, longitude: cur.longitude)
            currentCountryCode = aside.countryCode
        }
        Self.cityAnchor = aside.anchor
        reloadWidgets(deferred: true)
        #endif
    }

    /// Decide whether a new reading is worth saving, and update only as much as needed.
    /// - `refining`: true during a high-accuracy burst (accept small accuracy improvements in place);
    ///   false for passive significant-change updates while moving (only real, throttled moves commit).
    private func commitLocation(_ loc: CLLocation, refining: Bool) {
        let newCoord = loc.coordinate

        guard let cur = currentLocation else {
            Self.lastLocationCommitAt = Date()
            Self.lastFixAccuracy = loc.horizontalAccuracy
            Task { @MainActor in
                await updateCity(latitude: newCoord.latitude, longitude: newCoord.longitude)
                // Fresh install: now that the first fix has a city, adopt it as home.
                seedHomeLocationIfNeeded()
                fetchPrayerTimes(force: false)
                refreshSkyWeatherForLocation()
            }
            return
        }

        let prev = CLLocation(latitude: cur.latitude, longitude: cur.longitude)
        let moved = prev.distance(from: loc)

        if refining {
            // Sitting in one place: accept a meaningfully better fix (or a small genuine move) so the
            // saved coordinate converges on the exact spot instead of keeping the first rough fix.
            let moreAccurate = loc.horizontalAccuracy + Self.refineMinAccuracyGain <= (Self.lastFixAccuracy ?? .greatestFiniteMagnitude)
            guard moved >= Self.refineMinMove || moreAccurate else { return }
        } else {
            // Moving: only commit once you've actually relocated, and not more than once per interval,
            // so a road trip / walk / flight doesn't constantly recompute.
            guard moved >= Self.halfMile else { return }
            if let last = Self.lastLocationCommitAt {
                let remaining = Self.movingCommitMinInterval - Date().timeIntervalSince(last)
                if remaining > 0, moved < Self.movingCommitBypassDistance {
                    // Inside the interval: DEFER, never drop. A dropped fix used to be the last word when
                    // nothing followed it (the phone went still right after), leaving the city, the times
                    // and the traveling check on the previous point until the next unrelated fix.
                    deferMovingCommit(loc, after: remaining)
                    return
                }
            }
        }

        Self.deferredMovingCommit?.cancel()
        Self.deferredMovingCommit = nil
        Self.lastLocationCommitAt = Date()
        Self.lastFixAccuracy = loc.horizontalAccuracy

        let cityLikelyChanged = moved >= Self.halfMile
        let shouldRecomputePrayers = !refining || moved >= Self.prayerRecomputeDistance

        Task { @MainActor in
            if cityLikelyChanged {
                Self.committingCoord = newCoord
                await updateCity(latitude: newCoord.latitude, longitude: newCoord.longitude)
                if let committing = Self.committingCoord,
                   committing.latitude == newCoord.latitude, committing.longitude == newCoord.longitude {
                    Self.committingCoord = nil
                }
            } else {
                // Same place, just a sharper fix - keep the city label, sharpen the coordinates so the
                // Qibla bearing and display use the most accurate position available. A plain write:
                // nothing visible moves (the city and the times are the same), and inside
                // `withAnimation` the publish re-laid out the whole tab in an animation transaction.
                currentLocation = Location(city: cur.city, latitude: newCoord.latitude, longitude: newCoord.longitude)
            }
            // Existing user with a location but no home yet: adopt the current location as home.
            seedHomeLocationIfNeeded()
            if shouldRecomputePrayers {
                // Forced: the non-forced fetch keys staleness on (city label, day), so a real move that
                // KEEPS the label - 20 km across one metro - never recomputed, and times/adhans kept the
                // old coordinate all day. The thresholds above already gate how often this can fire.
                fetchPrayerTimes(force: true)
                refreshSkyWeatherForLocation()
            }
        }
    }

    /// The sky's weather follows the fix (SkyWeatherStore.swift): a reading for another place, or an
    /// old one, is replaced. A background significant-change wake lands here too, which is what keeps
    /// the widgets' weather current without the app being opened. No-op while the switch is off.
    @MainActor
    private func refreshSkyWeatherForLocation() {
        guard Self.isAppProcess else { return }
        NotificationCenter.default.post(name: Self.skyWeatherRefreshRequested, object: nil)
    }

    /// Re-runs `commitLocation` for `loc` once the moving-commit interval has elapsed, unless a newer fix
    /// commits first (every commit cancels the pending one). It goes through the same guards again, so a
    /// fix that a later commit has made redundant is filtered like any other.
    private func deferMovingCommit(_ loc: CLLocation, after delay: TimeInterval) {
        Self.deferredMovingCommit?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Self.deferredMovingCommit = nil
            self?.commitLocation(loc, refining: false)
        }
        Self.deferredMovingCommit = work
        DispatchQueue.main.asyncAfter(deadline: .now() + max(delay, 0.1), execute: work)
    }

    /// Briefly switch to high-accuracy continuous updates to lock in a precise fix, then auto-stop.
    /// Call when an accuracy-sensitive view appears (Qibla / prayer times). Bounded by accuracy target
    /// and a hard timeout so it never drains battery; coarse significant-change monitoring keeps running.
    func beginLocationRefinement(maxDuration: TimeInterval = Settings.refinementMaxDuration) {
        #if os(iOS)
        let status = Self.locationManager.authorizationStatus
        guard status == .authorizedAlways || status == .authorizedWhenInUse else { return }
        guard !Self.isRefiningLocation else { return }

        Self.isRefiningLocation = true
        Self.refinementStartedAt = Date()
        Self.activeRefinementMaxDuration = maxDuration
        Self.locationManager.desiredAccuracy = kCLLocationAccuracyBest
        Self.locationManager.distanceFilter = kCLDistanceFilterNone
        Self.locationManager.startUpdatingLocation()

        let timeout = DispatchWorkItem { [weak self] in self?.endLocationRefinement() }
        Self.refinementTimeout = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + maxDuration, execute: timeout)
        #endif
    }

    /// Flight Mode's search for the plane: the GPS itself at full accuracy, kept on for up to
    /// `maxDuration` or until a fix good enough to follow a route from (`flightSearchTargetAccuracy`).
    /// Unlike `refreshLocationIfStale` it does not ask the network first: an aircraft's Wi-Fi makes
    /// the phone look online, and the one coarse request sent then never wakes a cold GPS. A burst
    /// already running becomes the flight's, with the flight's time from now. Returns whether a
    /// search is running; `FlightMode.fixSearchEnded` is told when it stops.
    /// What keeps the GPS from Flight Mode: location turned off for the app, or left on with
    /// Precise Location off (iOS then hands over a circle kilometres wide with no speed, and
    /// nothing in it can be an aircraft). Nil when neither, and before the question was ever asked.
    enum FlightLocationProblem: Equatable { case off, approximate }

    var flightLocationProblem: FlightLocationProblem? {
        #if os(iOS)
        switch Self.locationManager.authorizationStatus {
        case .denied, .restricted:
            return .off
        case .authorizedAlways, .authorizedWhenInUse:
            return Self.locationManager.accuracyAuthorization == .reducedAccuracy ? .approximate : nil
        default:
            return nil
        }
        #else
        return nil
        #endif
    }

    /// Whether Flight Mode's own search is running now.
    var isSearchingForFlightFix: Bool {
        #if os(iOS)
        return Self.isRefiningLocation && Self.isFlightSearch
        #else
        return false
        #endif
    }

    @discardableResult
    func searchForFlightFix(maxDuration: TimeInterval) -> Bool {
        #if os(iOS)
        let status = Self.locationManager.authorizationStatus
        guard status == .authorizedAlways || status == .authorizedWhenInUse else { return false }
        if Self.isRefiningLocation {
            Self.isFlightSearch = true
            Self.locationManager.activityType = .airborne
            Self.refinementStartedAt = Date()
            Self.activeRefinementMaxDuration = maxDuration
            Self.refinementTimeout?.cancel()
            let timeout = DispatchWorkItem { [weak self] in self?.endLocationRefinement() }
            Self.refinementTimeout = timeout
            DispatchQueue.main.asyncAfter(deadline: .now() + maxDuration, execute: timeout)
            return true
        }
        beginLocationRefinement(maxDuration: maxDuration)
        Self.isFlightSearch = Self.isRefiningLocation
        // An aircraft's fix is nothing like a walker's or a car's, and Core Location is told so.
        if Self.isFlightSearch { Self.locationManager.activityType = .airborne }
        return Self.isRefiningLocation
        #else
        return false
        #endif
    }

    /// The expanded Qibla compass's burst: the one surface where a 12 m fix beats a 100 m one. Skipped
    /// on the reduced tier (Low Power Mode is the wrong time to pin the GPS for 25 s) and when the
    /// last commit is recent and already sharp. `refreshLocationIfStale`'s offline acquisition keeps
    /// its own path through `beginLocationRefinement`: that one is about having a fix at all.
    /// Returns true only when THIS call started the burst, so the caller knows whether it owns it.
    /// `endLocationRefinement` is global and not reference counted, so a view that ends a burst it
    /// merely joined cancels the one its real owner is waiting on.
    @discardableResult
    func beginLocationRefinementForCompass() -> Bool {
        #if os(iOS)
        if PerformanceProfile.shared.tier == .reduced {
            Self.logLocationBurst("skipped: reduced tier")
            return false
        }
        if let last = Self.lastLocationCommitAt, Date().timeIntervalSince(last) < 5 * 60,
           let accuracy = Self.lastFixAccuracy, accuracy <= 50 {
            Self.logLocationBurst("skipped: fix \(Int(Date().timeIntervalSince(last))) s old at \(Int(accuracy)) m")
            return false
        }
        if Self.isRefiningLocation {
            Self.logLocationBurst("already running")
            return false
        }
        Self.logLocationBurst("start (compass)")
        beginLocationRefinement()
        return Self.isRefiningLocation
        #else
        return false
        #endif
    }

    /// `-renderCounter` (DEBUG): "LOCATION BURST ..." lines, so the burst gating can be read off the
    /// simulator log next to the render counts.
    private static func logLocationBurst(_ message: String) {
        #if DEBUG
        guard RenderCounter.enabled else { return }
        NSLog("LOCATION BURST %@", message)
        #endif
    }

    func endLocationRefinement() {
        #if os(iOS)
        guard Self.isRefiningLocation else { return }
        let wasFlightSearch = Self.isFlightSearch
        Self.isFlightSearch = false
        Self.isRefiningLocation = false
        Self.refinementStartedAt = nil
        Self.refinementTimeout?.cancel()
        Self.refinementTimeout = nil

        // Stop the continuous burst; significant-change monitoring stays active for background movement.
        // Accuracy goes back to the cheap resting value - leaving it on `Best` would keep the GPS awake for
        // every subsequent one-shot fix.
        Self.locationManager.stopUpdatingLocation()
        Self.locationManager.distanceFilter = Self.halfMile
        Self.locationManager.desiredAccuracy = Self.restingAccuracy
        if wasFlightSearch { Self.locationManager.activityType = .other }
        Self.logLocationBurst("end")
        // After the state above is settled: a flight still without its fix starts the search again.
        if wasFlightSearch, Self.isAppProcess {
            DispatchQueue.main.async { FlightMode.shared.fixSearchEnded() }
        }
        #endif
    }

    // MARK: - Location freshness (foreground)
    //
    // Significant-change monitoring needs cell towers, so it goes silent exactly when movement is fastest:
    // on a plane, or just after landing abroad before roaming kicks in. Nothing then asks the GPS for a fix,
    // and the screen keeps showing the last city (LAX all the way into Tokyo). These two hooks fill that gap
    // with single one-shot fixes - no continuous updates, no extra radio time when the last fix is recent.

    /// How stale the last committed fix may get while the app is frontmost before a one-shot refresh.
    /// 15 minutes on the reduced tier: Low Power Mode is the wrong time to wake the GPS every five.
    private static var foregroundLocationMaxAge: TimeInterval {
        PerformanceProfile.shared.isSavingPower ? 15 * 60 : 5 * 60
    }
    private static var foregroundLocationTimer: Timer?

    /// Requests a fresh fix if the last committed one is older than `maxAge` (or none exists).
    /// Online, one cheap self-terminating `requestLocation()` suffices (assisted GPS locks fast).
    /// Offline it does NOT: without assistance data a one-shot never acquires, which is how a whole
    /// flight used to pass with zero fixes and a frozen departure-city label - so offline runs a
    /// bounded continuous-GPS burst instead, and separately degrades a too-stale city label to
    /// honest coordinates.
    func refreshLocationIfStale(olderThan maxAge: TimeInterval = Settings.foregroundLocationMaxAge) {
        let status = Self.locationManager.authorizationStatus
        guard status == .authorizedAlways || status == .authorizedWhenInUse else { return }

        #if os(iOS)
        // Runs regardless of any in-flight burst: it depends only on how old the last fix is.
        degradeCityLabelIfFixTooStale()
        #endif

        // A refinement burst is already streaming fresh fixes; a one-shot request on top is redundant (and
        // mixing `requestLocation` with `startUpdatingLocation` is discouraged).
        guard !Self.isRefiningLocation else { return }
        // Looked at, not only moved: a phone lying still commits nothing, so with no signal the GPS searched
        // for up to a minute and a half of every five (2026-12-25).
        let looked = [Self.lastLocationCommitAt, Self.lastLocationSeenAt].compactMap { $0 }.max()
        if let looked, Date().timeIntervalSince(looked) < maxAge { return }

        #if os(iOS)
        if !Self.isNetworkReachable {
            beginLocationRefinement(maxDuration: Self.offlineAcquisitionMaxDuration)
            return
        }
        #endif
        Self.locationManager.requestLocation()
    }

    #if os(iOS)
    /// How long the app tolerates having NO fix at all while offline before it stops vouching for the
    /// saved city name. Long enough that a stationary signal-less phone whose occasional GPS fixes keep
    /// landing never trips it; short enough that a flight shows coordinates well before landing.
    private static let staleCityMaxAge: TimeInterval = 30 * 60

    /// The offline honesty backstop for when even the GPS bursts can't get a lock (window seats get real
    /// coordinate updates; aisle seats get this): once no fix has arrived for `staleCityMaxAge`
    /// with no network, the saved city may be long gone, so show the last fix's raw coordinates instead.
    /// The label heals automatically - the reconnect handler re-geocodes as soon as network returns, and
    /// any successful offline fix goes through `applyLabelWithoutGeocode` as usual.
    /// (iOS-only: the watch's reachability flag is unreliable - see `updateCity`.)
    private func degradeCityLabelIfFixTooStale() {
        guard !Self.isNetworkReachable else { return }
        guard let cur = currentLocation, !cur.city.contains("(") else { return }
        guard Self.cityIsInDoubt(committed: Self.lastLocationCommitAt, seen: Self.lastLocationSeenAt, now: Date()) else { return }
        setCityNameAside()
    }

    /// Whether the newest word on where the phone is has grown too old to vouch for the city's name. A fix
    /// that moved nothing counts: until 2026-12-25 only a committed one did, and a phone at home, which
    /// commits none for days, lost its city's name whenever it was opened with no signal.
    static func cityIsInDoubt(committed: Date?, seen: Date?, now: Date) -> Bool {
        guard let committed else { return false }
        return now.timeIntervalSince(max(committed, seen ?? committed)) >= staleCityMaxAge
    }

    /// Coordinates in place of the city's name, which is kept for `noteFixSeen` to bring back.
    func setCityNameAside() {
        guard let cur = currentLocation, !cur.city.contains("(") else { return }
        Self.cityInDoubt = (cur.city, currentCountryCode,
                            Self.cityAnchor ?? CLLocation(latitude: cur.latitude, longitude: cur.longitude))
        withAnimation {
            currentLocation = Location(
                city: "(\(cur.latitude.stringRepresentation), \(cur.longitude.stringRepresentation))",
                latitude: cur.latitude,
                longitude: cur.longitude
            )
            currentCountryCode = ""
            Self.cityAnchor = nil
            reloadWidgets(deferred: true)
        }
    }
    #endif

    /// While the app is frontmost, checks staleness every 5 minutes. Deliberately infrequent: the point is
    /// "the times update over a long flight with the app open", not live tracking. Stopped on backgrounding.
    func beginForegroundLocationCadence() {
        Self.foregroundLocationTimer?.invalidate()
        let timer = Timer(timeInterval: Self.foregroundLocationMaxAge, repeats: true) { [weak self] _ in
            self?.refreshLocationIfStale(olderThan: Self.foregroundLocationMaxAge - 30)
        }
        // .common so the checks still fire while the user is scrolling.
        RunLoop.main.add(timer, forMode: .common)
        Self.foregroundLocationTimer = timer
    }

    func endForegroundLocationCadence() {
        Self.foregroundLocationTimer?.invalidate()
        Self.foregroundLocationTimer = nil
    }

    // ERROR HANDLER
    func locationManager(_ mgr: CLLocationManager, didFailWithError err: Error) {
        logger.error("CLLocationManager failed: \(err.localizedDescription)")
    }

    /// What waits on the location question's answer (`requestLocationIfUndetermined`). Main thread.
    private static var locationAnswerWaiters: [() -> Void] = []

    /// Posted (on the main queue) whenever CoreLocation reports a new authorization status, so a
    /// screen showing the status (the permissions sheet) can follow it.
    static let locationAuthorizationDidChange = Notification.Name("AlIslam.locationAuthorizationDidChange")

    /// Launch's half of `requestLocationAuthorization`: an install that has already answered starts its
    /// monitoring and its fix as before; one that has not only starts the network monitor, and is asked
    /// on the Adhan tab once the welcome is over.
    func startLocationAtLaunch() {
        if Self.locationManager.authorizationStatus == .notDetermined {
            Self.ensureNetworkMonitorStarted()
        } else {
            requestLocationAuthorization()
        }
    }

    /// Asks the location question if this install has never answered it, and calls `next` once it has
    /// (at once when there is nothing to ask), so two system prompts never stand on top of each other.
    func requestLocationIfUndetermined(then next: @escaping () -> Void) {
        guard Self.locationManager.authorizationStatus == .notDetermined else {
            next()
            return
        }
        Self.locationAnswerWaiters.append(next)
        requestLocationAuthorization()
    }

    // PERMISSION REQUEST
    func requestLocationAuthorization() {
        Self.ensureNetworkMonitorStarted()

        switch Self.locationManager.authorizationStatus {
        case .notDetermined:
            Self.locationManager.requestAlwaysAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            #if os(iOS)
            // While-Using is enough with the app open, but the background significant-change events -
            // what keep widgets and the automatic traveling check current WITHOUT opening the app - are
            // only delivered with Always. iOS grants exactly one in-use → Always upgrade prompt per
            // install; asking when we're stuck at While-Using is how that prompt ever appears (repeat
            // calls are silent no-ops, so this can safely run every launch).
            if Self.locationManager.authorizationStatus == .authorizedWhenInUse {
                Self.locationManager.requestAlwaysAuthorization()
            }
            Self.locationManager.startMonitoringSignificantLocationChanges()
            Self.locationManager.startMonitoringVisits()
            #endif

            // The watch takes only this one-shot fix (see `didChangeAuthorization`).
            Self.locationManager.requestLocation()
        default:
            break
        }
    }
    
    actor GeocodeActor {
        private var inFlight: (location: CLLocation, task: Task<CLPlacemark?, Error>)?

        /// One request per point. Two callers asking for (practically) the same point share the request
        /// in flight; a caller asking for a different point supersedes it. The old single-geocoder
        /// version cancelled whatever was in flight on every call, so the launch fetch and the first
        /// commit - which ask within the same second - cancelled each other and paid a 2 s retry
        /// (kCLErrorDomain 10) on every launch.
        func placemark(for location: CLLocation) async throws -> CLPlacemark? {
            if let inFlight, inFlight.location.distance(from: location) < 100 {
                return try await inFlight.task.value
            }
            inFlight?.task.cancel()
            // In the interface's language: the label is shown as is, so an Arabic interface gets "إيرفين".
            let locale = Locale(identifier: AppLanguage.code)
            let task = Task { try await CLGeocoder().reverseGeocodeLocation(location, preferredLocale: locale).first }
            inFlight = (location, task)
            defer { if inFlight?.task == task { inFlight = nil } }
            return try await task.value
        }
    }
    
    /// Label to show when reverse-geocoding can't resolve a real place name. We prefer an honest city
    /// name and never invent one: if a previously-resolved city is still nearby it stays (a momentary
    /// geocode failure shouldn't flip a known place to raw numbers), but once we've moved far enough that
    /// the old name would be wrong, raw coordinates are shown instead of a stale/"fake" city.
    private func cityFallback(latitude: Double, longitude: Double) -> String {
        if let cur = currentLocation, !cur.city.contains("(") {
            // Measured from where the name was actually resolved, not from the last (possibly sharpened) fix - 
            // otherwise a chain of small offline moves drags the reference along with you and the name never
            // expires. Falls back to the saved coordinate for anyone upgrading without an anchor yet.
            let anchor = Self.cityAnchor ?? CLLocation(latitude: cur.latitude, longitude: cur.longitude)
            let moved = anchor.distance(from: CLLocation(latitude: latitude, longitude: longitude))
            if moved <= Self.sameCityRadius { return cur.city }
        }
        return "(\(latitude.stringRepresentation), \(longitude.stringRepresentation))"
    }

    /// The best label we can produce without a geocoder: the saved city while we are plausibly still inside
    /// it, otherwise honest coordinates. Called on every fix that arrives while offline - no signal, airplane
    /// mode, mid-flight - so standing still keeps the city name and travelling far enough drops it.
    ///
    /// Writes only on an actual change, since this runs for every committed fix.
    @MainActor
    private func applyLabelWithoutGeocode(latitude: Double, longitude: Double) {
        let label = cityFallback(latitude: latitude, longitude: longitude)
        let unchanged = currentLocation?.city == label
            && currentLocation?.latitude == latitude
            && currentLocation?.longitude == longitude
        guard !unchanged else { return }

        withAnimation {
            currentLocation = Location(city: label, latitude: latitude, longitude: longitude)
            // Once the label degrades to coordinates we no longer know the country, so automatic
            // calculation-method switching must not keep acting on a stale one.
            if label.contains("(") {
                currentCountryCode = ""
                Self.cityAnchor = nil
            }
            reloadWidgets(deferred: true)
        }
    }

    /// The label is unchanged but the point moved: keep the city, take the coordinates. Without this a
    /// move that stays under one geocode label (across a metro, a county-level label, the simulator's
    /// default city) never updated `currentLocation`, so prayer times, the Qibla and the traveling check
    /// kept computing from where the label was first resolved. A plain write: nothing visible changes.
    @MainActor
    private func adoptCoordinatesKeepingCity(latitude: Double, longitude: Double) {
        guard let cur = currentLocation, cur.latitude != latitude || cur.longitude != longitude else { return }
        currentLocation = Location(city: cur.city, latitude: latitude, longitude: longitude)
        reloadWidgets(deferred: true)
    }

    /// Reverse‑geocode utilities.
    ///
    /// `maxAttempts` defaults higher than one round-trip because watchOS reverse-geocoding (which often
    /// has to relay through the paired iPhone) is slower and flakier than on iOS; persisting through a few
    /// backed-off retries is what keeps a real city label from prematurely degrading to raw coordinates.
    @MainActor
    func updateCity(latitude: Double, longitude: Double, attempt: Int = 0, maxAttempts: Int = 5) async {
        // App processes only: a widget/complication with a coordinate-placeholder city must not run
        // CLGeocoder inside its short-lived extension process on every timeline refresh - the app
        // resolves the city and republishes it via the app group. Owned here, not at the call sites,
        // so all six of them inherit the rule (mirrors ensureNetworkMonitorStarted's guard).
        guard Self.isAppProcess else { return }
        Self.ensureNetworkMonitorStarted()

        let coord = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        // The newest point asked for. A request that has been superseded by a newer point (a slow
        // geocode finishing late, or a retry after the newer request cancelled it) must not write its
        // label - or, through `adoptCoordinatesKeepingCity`, its coordinates - back over the newer one.
        if attempt == 0 { Self.latestGeocodeCoord = coord }
        func superseded() -> Bool {
            guard let latest = Self.latestGeocodeCoord else { return false }
            return latest.latitude != coord.latitude || latest.longitude != coord.longitude
        }

        // On watchOS, `NWPathMonitor` frequently reports `.unsatisfied` even though `CLGeocoder` still
        // resolves fine by relaying through the paired iPhone - and because the path never "becomes
        // reachable," the queued retry never fires, so the watch would sit on raw coordinates forever. So we
        // only trust the reachability flag to pre-empt the geocode on iOS; on the watch we always attempt it
        // and let a real geocode error (handled in the catch below) decide whether to defer.
        #if os(iOS)
        if !Self.isNetworkReachable {
            queueGeocodeForReconnect(coord)
            // Re-evaluate the label every time, not just when it is missing. The old check only ever *added* a
            // label, so a phone that lost signal in one city and landed in another kept displaying - and
            // country-matching - the city it left.
            applyLabelWithoutGeocode(latitude: latitude, longitude: longitude)
            return
        }
        #endif

        if let cached = Self.cachedPlacemark,
           CLLocation(latitude: cached.coord.latitude, longitude: cached.coord.longitude)
             .distance(from: CLLocation(latitude: coord.latitude, longitude: coord.longitude)) < 100,
                     cached.city == currentLocation?.city,
                     cached.countryCode == currentCountryCode {
            adoptCoordinatesKeepingCity(latitude: latitude, longitude: longitude)
            return
        }

        let location = CLLocation(latitude: latitude, longitude: longitude)

        do {
            guard let placemark = try await Self.geocodeActor.placemark(for: location) else {
                throw CLError(.geocodeFoundNoResult)
            }
            guard !superseded() else { return }

            let newCity: String = {
                let cityLike = placemark.locality
                           ?? placemark.subLocality
                           ?? placemark.subAdministrativeArea
                           ?? placemark.name
                let region = Self.labelRegion(placemark)
                if let c = cityLike, let r = region { return "\(c), \(r)" }
                if let c = cityLike { return c }
                if let r = region { return r }
                return cityFallback(latitude: latitude, longitude: longitude)
            }()

            let detectedCountryCode = placemark.isoCountryCode?.uppercased() ?? ""

            if newCity != currentLocation?.city || detectedCountryCode != currentCountryCode {
                withAnimation {
                    currentLocation = Location(city: newCity, latitude: latitude, longitude: longitude)
                    currentCountryCode = detectedCountryCode
                }
                // `reloadWidgets` owns the "never from an extension" guard and the coalescing; a raw
                // WidgetKit call had no business inside a withAnimation block anyway.
                reloadWidgets(deferred: true)
            } else {
                adoptCoordinatesKeepingCity(latitude: latitude, longitude: longitude)
            }

            Self.cachedPlacemark = (coord, newCity, detectedCountryCode)
            UserDefaults.standard.set(AppLanguage.code, forKey: Self.cityLabelLanguageKey)
            // Anchor the name to where it was resolved, so `cityFallback` can later tell "still here" from
            // "long gone" without a network.
            Self.cityAnchor = CLLocation(latitude: latitude, longitude: longitude)

        } catch {
            // Superseded: the newer point's own request owns the label now; nothing to retry or defer.
            guard !superseded() else { return }
            // On iOS an unreachable path means "wait for reconnect." On watchOS the path flag is unreliable
            // (see above), so only a genuine network geocode error defers - otherwise we fall through to the
            // backed-off retry, which is what actually lands a city on the watch.
            #if os(iOS)
            let networkDefer = isNetworkGeocodeError(error) || !Self.isNetworkReachable
            #else
            let networkDefer = isNetworkGeocodeError(error)
            #endif
            if networkDefer {
                queueGeocodeForReconnect(coord)
                applyLabelWithoutGeocode(latitude: latitude, longitude: longitude)
                logger.warning("Geocode deferred until network returns")
                return
            }

            logger.warning("Geocode attempt \(attempt+1) failed: \(error.localizedDescription)")
            guard attempt + 1 < maxAttempts else {
                // Only degrade the visible label to coordinates when we don't already have a still-valid
                // nearby city (handled by `cityFallback`); a far move yields honest coordinates.
                applyLabelWithoutGeocode(latitude: latitude, longitude: longitude)
                return
            }
            // Backed-off retry, capped so the tail attempts don't stretch the wait out indefinitely.
            let delaySeconds = min(pow(2.0, Double(attempt)) * 2.0, 10.0)
            let delay = UInt64(delaySeconds * 1_000_000_000)
            try? await Task.sleep(nanoseconds: delay)
            await updateCity(latitude: latitude, longitude: longitude, attempt: attempt + 1, maxAttempts: maxAttempts)
        }
    }
    
    /// Read by the tap handler too (AppDelegate): a tap on this banner opens the Adhan tab, where
    /// the "Traveling Mode On" card is waiting.
    static let travelingNotificationId = "\(AppIdentifiers.appName).TravelingMode"
    /// The "are you on a flight?" banner; a tap opens the Adhan tab too, where its card is.
    static let flightNotificationId = "\(AppIdentifiers.appName).FlightMode"
    /// The one set for the timetable's landing. Under a prefix the scheduler owns, so a flight that
    /// changes moves it and a flight that ends takes it away.
    static let flightLandingNotificationId = "FlightLanding-notice"
    static let calculationNotificationId = "\(AppIdentifiers.appName).CalculationMode"

    /// Which method a country uses, derived from the catalogue so the mapping can never disagree with the
    /// method list (and so no country can be claimed by two methods).
    private static var countryCalculationMap: [String: String] { PrayerCalculationCatalog.byCountry }

    // MARK: - High latitude rule

    static let automaticHighLatitudeRule = "Automatic"

    /// Picker labels, in the order they read best. `Automatic` is `seventhOfTheNight` past the latitude
    /// where the method's own angles stop being reached in summer, `middleOfTheNight` short of it
    /// (`highLatitudeRuleUnderAutomatic(latitude:parameters:)`).
    static let highLatitudeRuleOptions: [String] = [
        automaticHighLatitudeRule,
        "Middle of the Night",
        "Seventh of the Night",
        "Twilight Angle"
    ]

    private static let highLatitudeRuleValues: [String: HighLatitudeRule] = [
        "Middle of the Night": .middleOfTheNight,
        "Seventh of the Night": .seventhOfTheNight,
        "Twilight Angle": .twilightAngle
    ]

    private static let highLatitudeRuleLabels: [HighLatitudeRule: String] = [
        .middleOfTheNight: "Middle of the Night",
        .seventhOfTheNight: "Seventh of the Night",
        .twilightAngle: "Twilight Angle"
    ]

    /// The rule actually applied at a latitude under a method. `Automatic` resolves per location and per
    /// method, so viewing another city's times in the map picker uses the rule for *that* latitude.
    func resolvedHighLatitudeRule(latitude: Double, parameters: CalculationParameters) -> HighLatitudeRule {
        Self.highLatitudeRuleValues[highLatitudeRule]
            ?? Self.highLatitudeRuleUnderAutomatic(latitude: latitude, parameters: parameters)
    }

    /// What `Automatic` applies: Seventh of the Night past the latitude where the method's deeper
    /// twilight angle stops being reached around the summer solstice, Middle of the Night short of it.
    ///
    /// The rules are clamps: Seventh of the Night moves Fajr later and Isha earlier whenever the angle's
    /// time falls outside the night's last and first sevenths, on EVERY night, reached or not. Adhan's
    /// own recommendation applies it past a fixed 48 degrees, which is where an 18 degree angle stops
    /// being reached (90 - 23.44 - 18 = 48.56, less half a degree). Under a 12 degree method that clamp
    /// overrode times the sun gives: Paris, Musulmans de France, late June, Fajr 36 minutes after the
    /// method's own dawn (found 2026-10-04). The same margin on the method's own angle, 66 minus the
    /// angle, keeps 48 for every 18 degree method and gives 54 for 12, 51 for 15, 46 for 20. Short of
    /// it the angle is reached every night of the year and its times stand; past it the clamp holds
    /// all year, so no night jumps when the angle first fails (Berlin under MWL in May would otherwise
    /// see Fajr move by hours overnight). An Isha set as minutes after Maghrib has no angle to lose.
    static func highLatitudeRuleUnderAutomatic(latitude: Double, parameters: CalculationParameters) -> HighLatitudeRule {
        let ishaAngle = parameters.ishaInterval > 0 ? 0 : parameters.ishaAngle
        let deepest = max(parameters.fajrAngle, ishaAngle)
        return abs(latitude) > 66 - deepest ? .seventhOfTheNight : .middleOfTheNight
    }

    /// Label for the rule `Automatic` would pick here under the current method, shown under the picker
    /// so the choice isn't opaque.
    func recommendedHighLatitudeRuleLabel(atLatitude latitude: Double) -> String {
        let rule = Self.highLatitudeRuleUnderAutomatic(
            latitude: latitude, parameters: calculationParameters(forStoredLabel: prayerCalculation))
        return Self.highLatitudeRuleDisplayName(Self.highLatitudeRuleLabels[rule] ?? "Middle of the Night")
    }

    /// A stored rule label (`highLatitudeRuleOptions`) as the reader sees it. The stored label stays English.
    static func highLatitudeRuleDisplayName(_ label: String) -> String {
        switch label {
        case automaticHighLatitudeRule: return String(localized: "Automatic")
        case "Middle of the Night": return String(localized: "Middle of the Night")
        case "Seventh of the Night": return String(localized: "Seventh of the Night")
        case "Twilight Angle": return String(localized: "Twilight Angle")
        default: return label
        }
    }

    // MARK: - Custom prayer names

    /// Prayers a user may rename. Sunrise and the optional times are excluded - they aren't prayers.
    static let renameablePrayerNames = ["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"]

    /// The user's spelling of a prayer, or `nil` when they haven't set one. Blank entries count as unset.
    func customPrayerName(for transliteration: String) -> String? {
        guard let custom = customPrayerNames[transliteration]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !custom.isEmpty else { return nil }
        return custom
    }

    /// The prayers' names with the marks that say which Arabic letters they have. The rest of the app's
    /// transliteration is always marked; these names are plain unless the reader asks (`prayerNameMarks`).
    /// Fajr and Maghrib have nothing to mark.
    static let markedPrayerNames = ["Dhuhr": "Ẓuhr", "Asr": "ʿAṣr", "Isha": "ʿIshāʾ", "Shurooq": "Shurūq",
                                    "Jumuah": "Jumuʿah", "Duhaa": "Ḍuḥā"]

    /// The marked name of a prayer, where the interface writes it as English does. French and Dutch say
    /// "Dhuhr" too; Turkish says "Öğle", which has no Arabic letters to show. None at all while the app's
    /// transliteration has its marks off (Tashkeel and Marks).
    static func markedPrayerName(for transliteration: String) -> String? {
        guard !LatinMarks.hidden, let marked = markedPrayerNames[transliteration],
              transliteration.localizedDisplay == transliteration.englishDisplay else { return nil }
        return marked
    }

    /// Whether the marks would change any of the five names in this language, so the switch has work to do.
    static var prayerNamesTakeMarks: Bool {
        renameablePrayerNames.contains { markedPrayerName(for: $0) != nil }
    }

    /// A prayer's name before any the reader typed: marked if they asked for the marks, else the everyday one.
    func defaultPrayerName(for transliteration: String) -> String {
        (prayerNameMarks ? Self.markedPrayerName(for: transliteration) : nil) ?? transliteration.localizedDisplay
    }

    /// A prayer as this reader calls it, from its key: the name they typed, else the default. A traveling pair
    /// ("Dhuhr/Asr") is its two names. Every screen that names a prayer from a key goes through here; one that
    /// holds a `Prayer` reads its `displayName`, which says the same.
    func shownPrayerName(for transliteration: String) -> String {
        let halves = transliteration.split(separator: "/").map(String.init)
        guard halves.count > 1 else {
            return customPrayerName(for: transliteration) ?? defaultPrayerName(for: transliteration)
        }
        guard customDisplayName(forPrayerKey: transliteration) != nil else { return transliteration.localizedDisplay }
        return halves.map { shownPrayerName(for: $0) }.joined(separator: "/")
    }

    /// The symbol a prayer wears on the Adhan tab.
    static func prayerSymbol(for transliteration: String) -> String {
        // Sunrise is filed under its English name; without this it wore the night's moon.
        prayerProtos[transliteration == "Shurooq" ? "Sunrise" : transliteration]?.img ?? "moon"
    }

    private func automaticCalculationMethod(for countryCode: String) -> String {
        Self.countryCalculationMap[countryCode] ?? PrayerCalculationCatalog.muslimWorldLeagueID
    }

    /// Recommended calculation-method label for an arbitrary ISO country code.
    /// Used when viewing/comparing other cities so each city can use the method
    /// appropriate to its country instead of the app's single global method.
    func recommendedCalculationMethod(forCountryCode countryCode: String) -> String {
        canonicalPrayerCalculationMethod(automaticCalculationMethod(for: countryCode.uppercased()))
    }

    /// Resolves a stored label to a real method id: an exact catalogue hit, a legacy alias, or the global
    /// default. Nothing else in the app should have to know that old labels ever existed.
    func canonicalPrayerCalculationMethod(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed == PrayerCalculationCatalog.customID { return trimmed }
        if PrayerCalculationCatalog.method(id: trimmed) != nil { return trimmed }
        if let alias = PrayerCalculationCatalog.legacyAliases[trimmed] { return alias }
        return PrayerCalculationCatalog.muslimWorldLeagueID
    }

    /// Whether THIS device may auto-switch `prayerCalculation` from the detected region.
    ///
    /// Exactly the `ownsTravelingModeAutoCheck` rule, and for exactly the same reason. Both devices can
    /// derive this one - unlike traveling mode it needs no home location, only a geocode - so a **paired**
    /// watch geocodes its own position, reaches its own verdict, and writes its own `prayerCalculation`.
    /// That verdict then travels back and argues with the phone's: it clobbers a manual Override, and where
    /// it lands on a method the phone doesn't hold, the phone's next fetch re-detects a "change" and
    /// re-raises the confirmation card the user already answered - the "Calculation Method Changed card
    /// keeps coming back" bug, which is the traveling-mode bug wearing a different hat.
    ///
    /// The iPhone is the authority and syncs the resulting method to the watch (one-way; see
    /// `watchSyncSnapshot`). A **standalone** watch (no companion iPhone app) has no phone to defer to and
    /// keeps the check. Before WCSession activation resolves the answer isn't known yet - treat that as
    /// "not mine": skipping one early check is harmless (the next fetch re-runs it), overwriting the
    /// phone's method is not.
    var ownsAutomaticCalculationCheck: Bool {
        #if os(watchOS)
        // Queried directly (rather than via WatchConnectivityManager) so this also compiles in targets that
        // don't include the manager source, e.g. the watch Complication extension.
        let session = WCSession.default
        return session.activationState == .activated && !session.isCompanionAppInstalled
        #else
        return true
        #endif
    }

    /// Returns `true` if it switched `prayerCalculation`, so the enclosing fetch recomputes the prayer list.
    @discardableResult
    func checkAutomaticPrayerCalculation() -> Bool {
        guard Bundle.main.bundleIdentifier?.contains("Widget") != true else { return false }

        guard ownsAutomaticCalculationCheck else {
            // A paired watch defers to the phone, same as `checkIfTraveling`. Any standing auto-change flag
            // here is a leftover from a build where the watch still ran this check itself (or from before
            // pairing): presenting its dialog would offer buttons that flip the just-synced method right
            // back, so retire the flag instead of showing it.
            if calculationAutoChanged { calculationAutoChanged = false }
            return false
        }

        guard calculationAutomatic,
              let currentLocation = currentLocation,
              currentLocation.latitude != 1000,
              currentLocation.longitude != 1000
        else { return false }

        let countryCode = currentCountryCode.uppercased()
        guard !countryCode.isEmpty else { return false }

        let detectedRaw = automaticCalculationMethod(for: countryCode)
        let detectedMethod = canonicalPrayerCalculationMethod(detectedRaw)
        let detectedParams = calculationParameters(forStoredLabel: detectedMethod)

        let previousMethod = prayerCalculation
        // Nothing to do only when we are ALREADY on the detected method. The check used to compare the computed
        // angles instead, which quietly stranded anyone on "Custom Angles": its defaults (18°/17°) are the same
        // numbers Muslim World League uses, so the params matched, this returned early, and turning Automatic on
        // appeared to do nothing at all. Identity is the question being asked here - "am I on the method this
        // country uses?" - and Custom is never that method, whatever its angles happen to be set to.
        //
        // Canonicalized on both sides: a stored legacy alias IS the detected method, and treating it as a
        // different one would switch the label and announce a change that isn't one.
        if canonicalPrayerCalculationMethod(previousMethod) == detectedMethod {
            return false
        }

        // Has the user already answered the card for THIS detection - same region, same recommendation? Both
        // Confirm and Override are final answers, so asking again is never right; whatever moved
        // `prayerCalculation` off their answer (a peer's copy of it, a restore, a method that was retired
        // from the catalogue), re-raising the card is how the user experiences it as a bug. The method still
        // switches to the region's - only the prompt, and its announcement, are retired.
        let alreadyAnswered = !countryCode.isEmpty
            && calculationAutoAnsweredCountryCode == countryCode
            && calculationAutoAnsweredMethod == detectedMethod

        let currentParams = calculationParameters(forStoredLabel: previousMethod)
        withAnimation {
            prayerCalculation = detectedMethod
        }

        // A card still waiting for its answer names the method the reader last chose: the one before the
        // FIRST change. Two borders crossed with the app closed (home, a layover, the arrival) left the
        // card offering to "keep" the layover's method, which the reader never used; and a trip there and
        // back raised a card about a change back to the method they always had (2026-12-26).
        let standingBefore = calculationAutoChanged ? calculationAutoPreviousMethod : nil
        if let standingBefore, canonicalPrayerCalculationMethod(standingBefore) == detectedMethod {
            // Back on the method the card would have kept: there is nothing left to ask.
            calculationAutoChanged = false
            return true
        }
        calculationAutoPreviousMethod = standingBefore ?? previousMethod
        calculationAutoDetectedMethod = detectedMethod
        calculationAutoDetectedCountryCode = countryCode
        calculationAutoChanged = !alreadyAnswered

        // The method switched either way, but the prayer TIMES only actually move if the angles differ. When they
        // don't (Custom sitting on the MWL angles, or two catalogue methods that agree), skip the push
        // notification - it would announce a change to times that are identical to the ones already on screen.
        guard !alreadyAnswered, detectedParams != currentParams else { return true }

        #if os(iOS)
        // Same rate limit as the traveling-mode announcement (see `postAutoChangeNotification`): the
        // method always switches and is always announced; inside the cooldown the banner is silent and
        // replaces the previous one, so a border area (or geocode noise flipping the detected country)
        // can't ring on every flip.
        if postAutoChangeNotification(
            id: Self.calculationNotificationId,
            title: String(localized: "Calculation Method Updated"),
            body: String(localized: "Prayer calculation switched to \(detectedMethod.localizedDisplay) for \(Self.spokenPlace(currentLocation.city))."),
            lastAnnouncedAt: lastCalculationNotificationAt
        ) {
            lastCalculationNotificationAt = Date()
        }
        #endif
        return true
    }

    // Runs synchronously inside `fetchPrayerTimes` (its only caller), which itself always runs on the main
    // thread - hopping there with `sync`, never `async`, so the check can never be reordered against the
    // caller that asked for it. Whether a manual change suppresses this check is carried by the
    // `runAutoChecks` parameter, not by mutable state.
    //
    /// Whether THIS device may auto-toggle `travelingMode`.
    ///
    /// The iPhone always may - it is the sole authority for traveling mode and syncs the verdict to the
    /// watch (one-way; see `watchSyncSnapshot`). A **paired** watch must NOT run its own check: it senses
    /// its own location against its own independently-seeded home (`seedHomeLocationIfNeeded` runs on the
    /// watch too), so its verdict can disagree with the phone's and silently flip the just-synced value
    /// right back - the "traveling mode works on the phone but keeps reverting on the watch" bug. And since
    /// the key syncs one way, the phone never learns about the flip, so the two devices disagree forever.
    /// A **standalone** watch (no companion iPhone app) has no phone to defer to and keeps the check.
    /// Before WCSession activation resolves the answer isn't known yet - treat that as "not mine": skipping
    /// one early check is harmless (the next fetch re-runs it), flipping a paired watch's mode is not.
    var ownsTravelingModeAutoCheck: Bool {
        #if os(watchOS)
        // The watch NEVER decides traveling mode for itself, paired or standalone (Abu, 2026-09-16:
        // "no automatic travel mode and no home city on apple watch"). Qasr is a ruling the wearer
        // makes deliberately; a wrist device flipping it from a drifting GPS fix, with no home city
        // set there to measure from, decides it for them. A paired watch follows the phone, and a
        // standalone one is toggled by hand in its own settings.
        return false
        #else
        return true
        #endif
    }

    /// Returns `true` if it changed `travelingMode`, so the enclosing fetch recomputes the prayer list.
    @discardableResult
    func checkIfTraveling() -> Bool {
        guard Bundle.main.bundleIdentifier?.contains("Widget") != true else { return false }

        guard ownsTravelingModeAutoCheck else {
            // A paired watch defers to the phone. Any standing auto-change flag here is a leftover from a
            // build where the watch still ran this check itself (or from before pairing): presenting its
            // dialog would offer override buttons that flip the just-synced value right back - the "watch
            // randomly says traveling mode turned on" bug - so retire the flags instead of showing them.
            if travelTurnOnAutomatic { travelTurnOnAutomatic = false }
            if travelTurnOffAutomatic { travelTurnOffAutomatic = false }
            return false
        }

        #if os(iOS)
        // In the air Flight Mode holds the mode (`turnOnTravelingModeForFlight`): the last place on
        // record may still be home, and measured from there this would turn it off over the ocean.
        if Self.isAppProcess, FlightMode.shared.holdsTravelingMode { return false }
        #endif

        guard travelAutomatic,
              let currentLocation = currentLocation,
              let homeLocation = homeLocation,
              currentLocation.latitude != 1000,
              currentLocation.longitude != 1000
        else { return false }

        let here  = CLLocation(latitude: currentLocation.latitude, longitude: currentLocation.longitude)
        let home  = CLLocation(latitude: homeLocation.latitude, longitude: homeLocation.longitude)
        // Compared in metres against the one declared threshold, rather than re-deriving 48 miles here with a
        // second copy of the metres-per-mile constant.
        let distance = here.distance(from: home)

        // HYSTERESIS. A single threshold is what made this spam: sitting anywhere near 48 miles - or simply
        // having the GPS wander by a few hundred metres, which it does constantly - flipped `travelingMode`
        // back and forth, and every flip fired a notification AND queued a confirmation dialog. Turning ON
        // still happens at the threshold, but turning OFF requires coming a clear margin back inside it, so a
        // borderline position settles on one answer instead of oscillating.
        let isAway: Bool
        if travelingMode {
            isAway = distance > Self.travelThresholdM - Self.travelHysteresisM
        } else {
            isAway = distance >= Self.travelThresholdM
        }

        let hereName = Self.spokenPlace(currentLocation.city)
        let homeName = homeLocation.city.contains("(") ? String(localized: "your home") : String(localized: "your home city of \(homeLocation.displayCity)")
        if isAway {
            if !travelingMode {
                withAnimation { travelingMode = true }
                travelTurnOffAutomatic = false
                travelTurnOnAutomatic  = true
                notifyTravelingModeChanged(turnedOn: true, body: travelingTurnOnAnnouncement(hereName: hereName, homeName: homeName))
                return true
            }
            // Already on: a standing "turned off" flag can only be stale (the mode is on), and its card
            // would offer to confirm turning off what is on. Retire it. Guarded writes - a flag write is
            // a publish, and this runs on every fetch.
            if travelTurnOffAutomatic { travelTurnOffAutomatic = false }
        } else {
            if travelingMode {
                withAnimation { travelingMode = false }
                travelTurnOnAutomatic  = false
                travelTurnOffAutomatic = true
                notifyTravelingModeChanged(turnedOn: false, body: String(localized: "Traveling mode automatically turned off at \(hereName), near \(homeName)"))
                return true
            }
            if travelTurnOnAutomatic { travelTurnOnAutomatic = false }
        }
        return false
    }

    /// A place name fit for a sentence: the coordinate placeholder that stands in for a city while
    /// offline ("(36.17, -115.14)") reads as "your current location" instead. Display text, so an Arabic
    /// name takes the Arabic comma (`String.cityDisplay`).
    private static func spokenPlace(_ city: String) -> String {
        city.contains("(") ? String(localized: "your current location") : city.cityDisplay
    }

    /// The auto-toggle's announcement. See `postAutoChangeNotification` for the rate limit. Titled
    /// with what happened ("Traveling Mode On"): the app's name, which it used to carry, is already
    /// printed above every banner.
    private func notifyTravelingModeChanged(turnedOn: Bool, body: String) {
        #if os(iOS)
        let title = turnedOn ? String(localized: "Traveling Mode On") : String(localized: "Traveling Mode Off")
        if postAutoChangeNotification(id: Self.travelingNotificationId, title: title, body: body, lastAnnouncedAt: lastTravelingNotificationAt) {
            lastTravelingNotificationAt = Date()
        }
        #endif
    }

    // MARK: - Traveling Mode, explained as it turns on

    /// What the automatic turn-on says, a line each:
    ///
    /// 1. what happened and where, as always;
    /// 2. between a pair (see `travelingGapPrayer`): that the second prayer still gets its notification;
    /// 3. the FIRST time only, the whole story: where the home city came from, how far this is, what
    ///    the mode changes and where to turn it off (Abu, 2026-11-25: people met four combined
    ///    prayers with no idea why). Marked sent only when a banner can actually go out.
    func travelingTurnOnAnnouncement(hereName: String, homeName: String, now: Date = Date()) -> String {
        var lines = [String(localized: "Traveling mode automatically turned on at \(hereName), away from \(homeName)")]
        if let gap = travelingGapPrayer(now: now) {
            lines.append(String(localized: "\(gap.gap.displayName) still gets its own notification this time, at \(formatDate(gap.gap.time))."))
        }
        if !travelingIntroNotified {
            lines.append(Self.travelingIntroduction)
            if notificationsEnabled, Self.notificationsDeliverable != false { travelingIntroNotified = true }
        }
        return lines.joined(separator: "\n").localizedDigits
    }

    /// The first-time paragraph of the turn-on banner.
    static var travelingIntroduction: String {
        String(localized: "Your home city was saved when you first opened the app, and you are now more than 48 mi (77 km) from it, so you can pray as a traveler. Dhuhr and Asr now arrive as one notification and so do Maghrib and Isha, and the 4-rakah prayers are shortened to 2. Open the app to learn more, change your home city or turn Traveling Mode off.")
    }

    /// The pairs Traveling Mode joins: the prayer whose time carries the pair's one notification, and
    /// the prayer that rides with it. Friday's Jumuah stands where Dhuhr does.
    private static let travelingPairs: [(first: [String], second: String)] = [
        (["Dhuhr", "Jumuah"], "Asr"), (["Maghrib"], "Isha"),
    ]

    /// The prayer a turn-on at `stamp` leaves without a notification, from that day's FULL list.
    ///
    /// A pair has ONE notification while traveling, at the first prayer's time. Turned on between
    /// the two (after Dhuhr came in, before Asr), that moment is already behind: Dhuhr went out
    /// under the home list, alone, and the combined list has nothing more to say until Maghrib.
    /// Someone who does not know the mode waits for an Asr that never comes (Abu, 2026-11-25). So
    /// the second prayer of THAT pair keeps its own notification, that one time.
    static func travelingGapPrayer(turnedOnAt stamp: Date, in fullDay: [Prayer]) -> (gap: Prayer, first: Prayer)? {
        for pair in travelingPairs {
            guard let first = fullDay.first(where: { pair.first.contains($0.nameTransliteration) }),
                  let second = fullDay.first(where: { $0.nameTransliteration == pair.second }),
                  first.time <= stamp, stamp < second.time
            else { continue }
            return (second, first)
        }
        return nil
    }

    /// The same for the mode as it stands: nil while it is off, when it came on outside a pair, and
    /// once that prayer's time has come. A stamp older than a day cannot have a prayer still ahead,
    /// so a long trip never computes its first day again on every pass.
    ///
    /// Three days' lists, not one: a list is computed for a civil DATE at the prayer location, and a
    /// traveler's clock is often still in the zone he left (measured 2026-11-25: Tokyo on a Central
    /// clock, where the Dhuhr and Asr around "now" belong to tomorrow's date). The same reason
    /// `askedPrayer` reads three.
    func travelingGapPrayer(now: Date = Date()) -> (gap: Prayer, first: Prayer)? {
        guard travelingMode, let since = travelingModeOnSince, since <= now,
              now.timeIntervalSince(since) < 24 * 60 * 60
        else { return nil }
        for offset in [0, 1, -1] {
            guard let day = Calendar.current.date(byAdding: .day, value: offset, to: since),
                  let fullDay = getPrayerTimes(for: day, fullPrayers: true),
                  let found = Self.travelingGapPrayer(turnedOnAt: since, in: fullDay)
            else { continue }
            return found.gap.time > now ? found : nil
        }
        return nil
    }

    // MARK: - Flight Mode (FlightMode.swift)

    #if os(iOS)
    /// The traveler's calculation settings in the form the flight solver takes, and a stamp of them:
    /// a timeline worked out under one stamp is rebuilt when it changes.
    ///
    /// The same choices `_computeRawPrayers` makes for a place on the ground: the method's angles
    /// and the minutes its publisher adds, the madhab's Asr, the manual offsets, Umm al-Qura's longer
    /// Isha in Ramadan, and the high-latitude rule (resolved per night, at the latitude the aircraft
    /// is at when the sun sets).
    func flightPrayerRules(on date: Date) -> (rules: FlightPrayerRules, signature: String) {
        let method = prayerCalculation
        let params = calculationParameters(forStoredLabel: method)
        var ishaExtra = 0
        if usesUmmAlQuraRamadanExtension(method) {
            let reference = date.addingTimeInterval(86_400)
            let adjusted = Self.hijriCalendarAR.date(byAdding: .day, value: hijriOffset, to: reference) ?? reference
            if Self.hijriCalendarAR.dateComponents([.month], from: adjusted).month == 9 { ishaExtra = 30 }
        }
        func seconds(_ method: Int, _ manual: Int) -> TimeInterval { Double(method + manual) * 60 }
        let rules = FlightPrayerRules(
            fajrAngle: params.fajrAngle,
            ishaAngle: params.ishaAngle,
            ishaInterval: Double(params.ishaInterval) * 60,
            maghribAngle: params.maghribAngle,
            asrShadow: hanafiMadhab ? 2 : 1,
            adjustments: [
                .fajr: seconds(params.adjustments.fajr, offsetFajr),
                .sunrise: seconds(params.adjustments.sunrise, offsetSunrise),
                .dhuhr: seconds(params.adjustments.dhuhr, offsetDhuhr),
                .asr: seconds(params.adjustments.asr, offsetAsr),
                .maghrib: seconds(params.adjustments.maghrib, offsetMaghrib),
                .isha: seconds(params.adjustments.isha + ishaExtra, offsetIsha),
            ],
            nightPortions: { [self] latitude in
                switch resolvedHighLatitudeRule(latitude: latitude, parameters: params) {
                case .middleOfTheNight: return (0.5, 0.5)
                case .seventhOfTheNight: return (1.0 / 7, 1.0 / 7)
                case .twilightAngle: return (params.fajrAngle / 60, params.ishaAngle / 60)
                }
            })
        let stamp: [String] = [
            method, hanafiMadhab ? "h" : "s", highLatitudeRule,
            "\(offsetFajr),\(offsetSunrise),\(offsetDhuhr),\(offsetAsr),\(offsetMaghrib),\(offsetIsha)",
            "\(customFajrAngle),\(customIshaAngle)", "\(ishaExtra)",
        ]
        return (rules, stamp.joined(separator: "|"))
    }

    /// A row of the flight's board: the solver's event as the `Prayer` every other surface draws
    /// (the names, the custom spelling, the symbol, the rakahs).
    func flightPrayer(for event: FlightPrayerEvent) -> Prayer {
        prayer(from: event.kind == .sunrise ? "Sunrise" : event.kind.name, time: event.time)
    }

    /// Flight Mode has just turned itself on: the banner behind the Adhan tab's dialog, for whoever
    /// has the app open on another tab. Rate limited like the traveling one.
    func notifyFlightStarted(from origin: FlightPlace?) {
        let body = String(localized: "You are in the air, so prayer times now follow the plane and Traveling Mode is on. Open the app to choose where you land, or to turn it off.")
        if postAutoChangeNotification(id: Self.flightNotificationId, title: String(localized: "Flight Mode On"),
                                      body: body, lastAnnouncedAt: flightLastNotificationAt) {
            flightLastNotificationAt = Date()
        }
    }

    /// The phone is on the ground again after a flight it followed. It takes the place of the one
    /// scheduled for the timetable's landing (`makeFlightLandingRequest`), whether that has gone out
    /// or not: one landing, one banner.
    func notifyLanded(_ arrival: FlightMode.Arrival) {
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [Self.flightLandingNotificationId])
        let title = arrival.place.map { String(localized: "Landed in \($0.spokenCity.cityDisplay)") } ?? String(localized: "You Have Landed")
        postAutoChangeNotification(id: Self.flightNotificationId, title: title,
                                   body: String(localized: "Flight Mode is off, and prayer times are for where you are now."),
                                   lastAnnouncedAt: nil)
    }

    /// Ten minutes after the timetable's landing, for a phone that spends the whole flight asleep in
    /// a pocket: nothing runs the app on the taxiway, so the message is set before it is needed. It
    /// says whose times come next, which by then are already the arrival city's.
    private func makeFlightLandingRequest(for flight: FlightTimeline) -> (spec: PendingNotificationSpec, date: Date)? {
        guard let destination = flight.plan.destination else { return nil }
        let when = flight.landing.addingTimeInterval(10 * 60)
        guard when > Date(), !areNotificationsPaused(at: when) else { return nil }
        let city = destination.spokenCity.cityDisplay
        var body = String(localized: "You should be on the ground in \(city) now. Prayer times are \(city)\u{2019}s from here on.")
        if let next = flight.next(after: when), next.kind != .sunrise {
            body += " " + String(localized: "Next is \(flightPrayer(for: next).displayName) at \(formatDate(next.time, in: destination.timeZone)).")
        }
        var comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: when)
        comps.timeZone = Calendar.current.timeZone
        let spec = PendingNotificationSpec(identifier: Self.flightLandingNotificationId, body: body.localizedDigits, soundFile: nil,
                                           categoryIdentifier: nil, intendedFireDate: when, trigger: comps)
        return (spec, when)
    }

    // A flight is a journey (Abu, 2026-12-21: "On flight mode shouldn't it also be traveling mode
    // too?"). These three move Traveling Mode with it and raise no card of their own: Flight Mode's
    // own dialog says what came on.

    /// At takeoff. True when this turned it on, false when it was on already.
    func turnOnTravelingModeForFlight() -> Bool {
        guard !travelingMode else { return false }
        withAnimation { travelingMode = true }
        resetTravelAutomaticFlags()
        fetchPrayerTimes(force: true, runAutoChecks: false)
        return true
    }

    /// The flight has not left after all.
    func turnOffTravelingModeAfterFlight() {
        guard travelingMode else { return }
        withAnimation { travelingMode = false }
        resetTravelAutomaticFlags()
        fetchPrayerTimes(force: true, runAutoChecks: false)
    }

    /// The flight that turned it on is over. Back near home the journey is too; anywhere else it
    /// goes on, unless the flight was called off by somebody who keeps the switch by hand.
    func settleTravelingModeAfterFlight(at point: FlightCoordinate?, landed: Bool) {
        guard travelingMode else { return }
        let here = point ?? currentLocation.map { FlightCoordinate(latitude: $0.latitude, longitude: $0.longitude) }
        let home = homeLocation.map { FlightCoordinate(latitude: $0.latitude, longitude: $0.longitude) }
        var isNearHome = false
        if let here, let home { isNearHome = FlightGeometry.distance(from: here, to: home) < Self.travelThresholdM - Self.travelHysteresisM }
        if isNearHome || (!landed && !travelAutomatic) { turnOffTravelingModeAfterFlight() }
    }

    /// The phone has settled at an airport and no flight is on: the banner behind the card that
    /// asks before the flight, sent while there is still a signal to send it with. It goes out
    /// `delay` seconds from now, once the phone has stayed long enough to be a traveler's and not
    /// a driver's (`FlightMode.airportDwell`); iOS holds it meanwhile, so it arrives whether or not
    /// the app is still running, and `cancelFlightSuggestion` takes it back if the phone leaves.
    func notifyFlightSuggested(at airport: FlightPlace, after delay: TimeInterval = 1) {
        let body = String(localized: "You are at \(airport.name). If you are flying, turn on Flight Mode before you board and each prayer's time will follow the plane.")
        if postAutoChangeNotification(id: Self.flightNotificationId, title: String(localized: "Flying Today?"),
                                      body: body, lastAnnouncedAt: flightLastNotificationAt, delay: delay) {
            flightLastNotificationAt = Date()
        }
    }

    /// Takes back a "Flying Today?" banner that has not gone out yet.
    func cancelFlightSuggestion() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.flightNotificationId])
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-dumpNotifications") {
            NSLog("AUTOCHANGENOTIF %@ | cancelled", Self.flightNotificationId)
        }
        #endif
    }

    /// The flight is over and the phone has not said where it is (airplane mode, no GPS yet): the
    /// destination stands in as the place, so the list and the notifications are the arrival
    /// city's from the first minute. `FlightMode.settleByClock` decides when; a real fix replaces it.
    func adoptFlightDestination(_ place: FlightPlace) {
        withAnimation {
            currentLocation = Location(city: place.spokenCity, latitude: place.latitude, longitude: place.longitude)
            currentCountryCode = place.country
        }
        Self.cityAnchor = CLLocation(latitude: place.latitude, longitude: place.longitude)
        reloadWidgets(deferred: true)
    }
    #endif

    #if os(iOS)
    /// Posts an auto-change announcement (traveling mode, calculation method). EVERY change is posted, so
    /// the banner always states the current verdict: the previous cooldown dropped the whole announcement,
    /// which is how a genuine flip inside 30 min of an earlier one - a wobble near home followed by the
    /// real departure, or the launch-time check against the stored location followed by the fresh fix -
    /// switched the mode without a word (reproduced 2026-09-13). The cooldown now only decides whether the
    /// banner makes a SOUND, and a banner inside it replaces the earlier one (the same identifier replaces
    /// a pending request; a delivered one is removed explicitly), so a route that straddles the 48-mile
    /// line shows one quiet, up-to-date banner instead of a stack of loud ones. A stamp in the future (a
    /// clock set back) counts as expired rather than silencing every announcement until the clock catches
    /// up. Returns whether the announcement was audible, i.e. whether the caller should refresh its stamp.
    ///
    /// `delay` is how long iOS holds the banner before showing it (a second, unless the caller is
    /// waiting something out).
    @discardableResult
    private func postAutoChangeNotification(id: String, title: String? = nil, body: String, lastAnnouncedAt: Date?,
                                            delay: TimeInterval = 1) -> Bool {
        // Allow Notifications off: the verdict still applies (the mode or method changed), only the banner
        // is withheld, and the stamp stays so the next one while it is on is audible.
        guard notificationsEnabled else { return false }
        let now = Date()
        let inCooldown: Bool = {
            guard let last = lastAnnouncedAt, last <= now else { return false }
            return now.timeIntervalSince(last) < Self.travelNotifyCooldown
        }()

        let content = UNMutableNotificationContent()
        content.title = title ?? AppIdentifiers.displayName
        content.body  = body.shownMarks
        content.sound = inCooldown ? nil : .default
        #if DEBUG
        // "-dumpNotifications": the banner as written, since a simulator without notification
        // permission never shows it.
        if ProcessInfo.processInfo.arguments.contains("-dumpNotifications") {
            NSLog("AUTOCHANGENOTIF %@ | %@ | %@ | in %d s", id, content.title,
                  body.replacingOccurrences(of: "\n", with: " // "), Int(max(1, delay)))
        }
        #endif
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, delay), repeats: false)
        let req = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        let center = UNUserNotificationCenter.current()
        center.removeDeliveredNotifications(withIdentifiers: [id])
        center.add(req) { error in
            if let error { logger.error("Auto-change notification failed: \(error.localizedDescription)") }
        }
        if inCooldown { logger.debug("Auto-change notification posted silently (cooldown): \(id)") }
        return !inCooldown
    }
    #endif
    
    // Every static calendar and formatter here is in the AUTO-UPDATING zone. Built with the zone of
    // first use, they kept the departure city's clock for the whole process: landed from Tokyo in Los
    // Angeles, the app built tomorrow's table as today from 08:00, Jumu'ah showed on Thursday, and
    // notification bodies printed Tokyo times (Quality Guide P1).
    private static let hijriCalendarAR: Calendar = {
        var c = Calendar(identifier: .islamicUmmAlQura)
        c.locale = Locale(identifier: "ar")
        c.timeZone = .autoupdatingCurrent
        return c
    }()

    private static let hijriFormatterAR: DateFormatter = {
        let f = DateFormatter()
        f.calendar = hijriCalendarAR
        f.timeZone = .autoupdatingCurrent
        f.locale   = Locale(identifier: "ar")
        f.dateFormat = "d MMMM، yyyy"
        return f
    }()

    /// The Latin-script line (`HijriDate.english`): "Jumada I 13, 1448 AH" in English, and in every other
    /// left-to-right language the locale's own long Hijri date ("13 Jumadilawal 1448 H", "Hicri 13
    /// Cemaziyelevvel 1448", "13 джумада I 1448 г. хиджры"), with that language's own month names.
    private static let hijriFormatterEN: DateFormatter = {
        let f = DateFormatter()
        f.calendar = hijriCalendarAR
        f.timeZone = .autoupdatingCurrent
        f.locale   = AppLanguage.isEnglish ? Locale(identifier: "en") : .current
        f.dateStyle = .long
        f.useMarkedHijriMonths()
        return f
    }()
    
    private static let gregorian: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.locale = .current
        c.timeZone = .autoupdatingCurrent
        return c
    }()
    
    @inline(__always)
    func arabicNumberString<S: StringProtocol>(from ascii: S) -> String {
        var out = String();  out.reserveCapacity(ascii.count)
        for ch in ascii {
            if let d = ch.asciiDigitValue {
                out.unicodeScalars.append(UnicodeScalar(0x0660 + d)!)   // ٠…٩
            } else {
                out.append(ch)
            }
        }
        return out
    }

    func formatArabicDate(_ date: Date) -> String {
        arabicNumberString(from: DateFormatter.timeAR.string(from: date))
    }

    /// A time as the reader has the app write it (`ClockFormat`).
    func formatDate(_ date: Date) -> String {
        ClockFormat.string(date)
    }

    /// The same short time on another place's clock: a prayer at the destination of a flight is
    /// announced after landing, when the phone's clock has moved to that zone (nil = this one's).
    func formatDate(_ date: Date, in zone: TimeZone?) -> String {
        guard let zone, zone.identifier != TimeZone.current.identifier else { return formatDate(date) }
        return ClockFormat.string(date, in: zone)
    }

    func effectiveHijriReferenceDate(now: Date = Date()) -> Date {
        guard switchHijriDateAtMaghrib else { return now }
        guard let prayers = getPrayerTimes(for: now, fullPrayers: true) else { return now }
        guard let maghrib = prayers.first(where: { $0.nameTransliteration == "Maghrib" })?.time else { return now }
        guard now >= maghrib else { return now }
        return Self.gregorian.date(byAdding: .day, value: 1, to: now) ?? now
    }
    
    func updateDates() {
        let now = Date()
        let effectiveDate = effectiveHijriReferenceDate(now: now)
        // Same-day AND same-offset: a cache computed under a different Hijri adjustment is stale
        // even within the day (the adjustment stepper must repaint immediately). Made today too: the
        // Arabic interface's Gregorian line (`HijriDate.companionLine`) turns over at midnight while a
        // Hijri day switched at Maghrib does not.
        if let h = hijriDate, Self.gregorian.isDate(h.date, inSameDayAs: effectiveDate), h.offset == hijriOffset,
           let made = h.computedAt, Self.gregorian.isDate(made, inSameDayAs: now), h.language == AppLanguage.code,
           h.zone == TimeZone.current.identifier {
            return
        }

        let base = Self.hijriCalendarAR.date(byAdding: .day, value: hijriOffset, to: effectiveDate) ?? effectiveDate
        let arabic = arabicHijriText(for: base)
        let english = Self.hijriFormatterEN.string(from: base)

        withAnimation {
            hijriDate = HijriDate(english: english, arabic: arabic, date: effectiveDate, offset: hijriOffset, computedAt: now,
                                  language: AppLanguage.code, zone: TimeZone.current.identifier)
        }
    }

    /// An already adjusted Hijri date the way the header writes it in Arabic ("١٣ جمادى الأولى، ١٤٤٨ هـ"),
    /// shared with the moon viewer so the two never differ.
    func arabicHijriText(for adjusted: Date) -> String {
        arabicNumberString(from: Self.hijriFormatterAR.string(from: adjusted)) + " هـ"
    }
    
    /// The parameters for a stored method label. Everything routes through `PrayerCalculationCatalog`, so a
    /// method is data (a name plus its angles) rather than a case of the Adhan package's enum - which is what
    /// lets the app carry regional methods the package never shipped, and the user's own angles.
    func calculationParameters(forStoredLabel name: String) -> CalculationParameters {
        let id = canonicalPrayerCalculationMethod(name)
        if id == PrayerCalculationCatalog.customID {
            return PrayerCalculationCatalog
                .custom(fajrAngle: customFajrAngle, ishaAngle: customIshaAngle)
                .parameters
        }
        // Double fallback: an unknown stored label falls to Muslim World League; if THAT entry ever
        // leaves the catalog, standard 18/17 angles - never a trap on a settings string.
        guard let method = PrayerCalculationCatalog.method(id: id)
                ?? PrayerCalculationCatalog.method(id: PrayerCalculationCatalog.muslimWorldLeagueID) else {
            return PrayerCalculationCatalog.custom(fajrAngle: 18, ishaAngle: 17).parameters
        }
        return method.parameters
    }

    /// True when this method's Isha is Umm al-Qura's 90-minute interval, which stretches to 120 in Ramadan.
    private func usesUmmAlQuraRamadanExtension(_ label: String) -> Bool {
        canonicalPrayerCalculationMethod(label) == "Saudi Arabia (Umm Al-Qura)"
    }

    private struct NotifPrefs {
        let enabled: ReferenceWritableKeyPath<Settings, Bool>
        let preMinutes: ReferenceWritableKeyPath<Settings, Int>
        let nagging: ReferenceWritableKeyPath<Settings, Bool>
    }
    
    private struct Proto {
        let ar, tr, en, img, rakah, sunnahB, sunnahA: String
    }

    // Sunnah columns carry their emphasis: "primary" = mu'akkadah (the Prophet ﷺ prayed it
    // consistently), "secondary" = ghayr mu'akkadah. Mirrors the Rakaah Guide in PrayerList.
    private static let prayerProtos: [String: Proto] = [
        "Fajr":      .init(ar:"الفَجر",  tr:"Fajr",   en:"Dawn",     img:NewerSymbol.named("sun.horizon"),       rakah:"2", sunnahB:"2 (primary)", sunnahA:"0"),
        "Sunrise":   .init(ar:"الشُّرُوق", tr:"Shurooq",en:"Sunrise",  img:"sunrise",  rakah:"0", sunnahB:"0", sunnahA:"0"),
        "Dhuhr":     .init(ar:"الظُّهر",  tr:"Dhuhr",  en:"Noon",     img:"sun.max",       rakah:"4", sunnahB:"4 (primary)", sunnahA:"2 (primary)"),
        "Asr":       .init(ar:"العَصر",  tr:"Asr",    en:"Afternoon",img:"sun.min",       rakah:"4", sunnahB:"4 (secondary)", sunnahA:"0"),
        "Maghrib":   .init(ar:"المَغرِب",tr:"Maghrib",en:"Sunset",   img:"sunset",        rakah:"3", sunnahB:"2 (secondary)", sunnahA:"2 (primary)"),
        "Isha":      .init(ar:"العِشَاء", tr:"Isha",   en:"Night",    img:"moon",          rakah:"4", sunnahB:"2 (secondary)", sunnahA:"2 (primary)"),
        // grouped (travel) variants
        "Dhuhr/Asr":    .init(ar:"الظُّهر وَالعَصر", tr:"Dhuhr/Asr",   en:"Daytime",   img:"sun.max", rakah:"2 and 2", sunnahB:"0", sunnahA:"0"),
        "Maghrib/Isha": .init(ar:"المَغرِب وَالعِشَاء", tr:"Maghrib/Isha", en:"Nighttime", img:"sunset", rakah:"3 and 2",sunnahB:"0", sunnahA:"0")
    ]
    
    @inline(__always)
    private func prayer(from key: String, time: Date) -> Prayer {
        // An unknown key is a programmer error (every caller passes a literal that exists in the
        // dict above), but a future misspelling must degrade to a generic row, not take the app down.
        let p = Self.prayerProtos[key]
            ?? Proto(ar: key, tr: key, en: key, img: "moon", rakah: "0", sunnahB: "0", sunnahA: "0")
        return Prayer(
            nameArabic: p.ar,
            nameTransliteration: p.tr,
            nameEnglish: p.en,
            time: time,
            image: p.img,
            rakah: p.rakah,
            sunnahBefore: p.sunnahB,
            sunnahAfter: p.sunnahA,
            nameCustom: customDisplayName(forPrayerKey: p.tr)
        )
    }

    /// The name for a prayer key where it is not the everyday one: typed by the reader, or marked
    /// (`prayerNameMarks`). The traveling-mode pairs included: "Dhuhr/Asr" reads as the two spellings joined, and
    /// only differs from the default when at least one half does. `marks: false` asks for the typed names alone.
    func customDisplayName(forPrayerKey key: String, marks: Bool = true) -> String? {
        func name(_ key: String) -> String? {
            customPrayerName(for: key) ?? (marks && prayerNameMarks ? Self.markedPrayerName(for: key) : nil)
        }
        let halves = key.split(separator: "/").map(String.init)
        guard halves.count > 1 else { return name(key) }

        guard halves.contains(where: { name($0) != nil }) else { return nil }
        return halves.map { name($0) ?? $0 }.joined(separator: "/")
    }
    
    /// Ultra‑fast prayer generator. Returns `nil` if location is not valid.
    func getPrayerTimes(for date: Date, fullPrayers: Bool = false) -> [Prayer]? {
        guard let here = currentLocation else { return nil }
        return getPrayerTimes(for: date, at: here, fullPrayers: fullPrayers)
    }

    /// Computes prayer times for an explicit location without changing the app's saved current location.
    /// Pass `calculationOverride` to use a specific calculation method (e.g. one matched to the
    /// viewed city's country) instead of the app's global `prayerCalculation`.
    func getPrayerTimes(for date: Date, at location: Location, fullPrayers: Bool = false, calculationOverride: String? = nil) -> [Prayer]? {
        let rawPrayers = _computeRawPrayers(for: date, at: location, calculationOverride: calculationOverride)
        guard !rawPrayers.isEmpty else { return nil }
        
        if fullPrayers || !travelingMode {
            return rawPrayers
        }
        
        return _filterTravelingMode(rawPrayers)
    }    

    /// Optimized getter that computes both normal and full prayer lists in a single calculation pass
    func getPrayerTimesNormalAndFull(for date: Date) -> (normal: [Prayer], full: [Prayer])? {
        let rawPrayers = _computeRawPrayers(for: date)
        guard !rawPrayers.isEmpty else { return nil }
        
        let fullList = rawPrayers
        let normalList = travelingMode ? _filterTravelingMode(rawPrayers) : rawPrayers
        
        return (normal: normalList, full: fullList)
    }    

    /// `prayersIncludingOptional` plus any optional TIME that a nag cascade needs even though the
    /// user has not switched it on as a displayed prayer (Abu, 2026-09-19: "add it for midnight too
    /// even if midnight is not an optional prayer").
    ///
    /// Only the scheduler uses this. `prayersIncludingOptional` still answers "what does the user
    /// want to SEE", so turning on the Isha deadline does not put Islamic Midnight into the prayer
    /// list, the sky card or the widgets - it only makes the time available to schedule against.
    func prayersIncludingNaggedTimes(_ base: [Prayer], for date: Date) -> [Prayer] {
        var list = prayersIncludingOptional(base, for: date)
        #if os(iOS)
        guard naggingMode, naggingIslamicMidnight,
              !list.contains(where: { $0.nameTransliteration == "Islamic Midnight" }),
              let here = currentLocation else { return list }
        let midnight = optionalPrayers(for: date, at: here,
                                       duha: false, islamicMidnight: true, lastThird: false)
        guard !midnight.isEmpty else { return list }
        list = (list + midnight).sorted { $0.time < $1.time }
        #endif
        return list
    }

    func prayersIncludingOptional(_ base: [Prayer], for date: Date) -> [Prayer] {
        let optional = getOptionalPrayers(for: date)
        guard !optional.isEmpty else { return base }

        let existingNames = Set(base.map(\.nameTransliteration))
        let missingOptional = optional.filter { !existingNames.contains($0.nameTransliteration) }
        return (base + missingOptional).sorted { $0.time < $1.time }
    }

    /// Computes the raw unfiltered prayer times for a given date. This internal function
    /// handles all PrayerTimes calculation logic once, avoiding duplicate computations.
    /// The times at the nearest latitude that still has a sunrise and a sunset (65 degrees, on the
    /// same meridian), for a place in polar day or night. Nil if even that fails.
    static func polarFallbackTimes(latitude: Double, longitude: Double, date: DateComponents,
                                   parameters: CalculationParameters) -> PrayerTimes? {
        guard abs(latitude) > 65 else { return nil }
        let nearest = Coordinates(latitude: latitude > 0 ? 65 : -65, longitude: longitude)
        return PrayerTimes(coordinates: nearest, date: date, calculationParameters: parameters)
    }

    /// Whether a day's six times run in the order a day runs.
    ///
    /// In the weeks on either side of polar night the sun still clears the horizon, so the solar
    /// math answers, but its noon is too low for the Asr shadow to ever be reached and Asr comes
    /// back as nonsense: before Dhuhr, after Maghrib, once two days early (Tromso, 9 January 2026;
    /// 44 such days there across 2026 and 2027, found 2026-10-04).
    static func isChronological(_ times: PrayerTimes) -> Bool {
        times.fajr <= times.sunrise && times.sunrise < times.dhuhr && times.dhuhr < times.asr
            && times.asr <= times.maghrib && times.maghrib <= times.isha
    }

    /// A day's times at a place: its own when the sun gives a usable day there, otherwise the
    /// nearest latitude's (`polarFallbackTimes`). A day that is out of order below 65 degrees has no
    /// stand-in and keeps its own times.
    static func resolvedPrayerTimes(latitude: Double, longitude: Double, date: DateComponents,
                                    parameters: CalculationParameters) -> PrayerTimes? {
        let own = PrayerTimes(coordinates: Coordinates(latitude: latitude, longitude: longitude),
                              date: date, calculationParameters: parameters)
        if let own, isChronological(own) { return own }
        return polarFallbackTimes(latitude: latitude, longitude: longitude, date: date, parameters: parameters) ?? own
    }

    private func _computeRawPrayers(for date: Date) -> [Prayer] {
        guard let here = currentLocation else { return [] }
        return _computeRawPrayers(for: date, at: here)
    }

    private func _computeRawPrayers(for date: Date, at here: Location, calculationOverride: String? = nil) -> [Prayer] {
        // `rawPrayerCache` (and its eviction) is a plain static Dictionary. All callers are main-confined
        // today - SwiftUI bodies, @MainActor intents, and the widget provider's DispatchQueue.main.sync -
        // and this trips in debug if a future caller breaks that instead of corrupting the cache.
        assert(Thread.isMainThread, "_computeRawPrayers must be called on the main thread")
        guard here.latitude != 1000, here.longitude != 1000 else { return [] }

        let method = calculationOverride ?? prayerCalculation

        let comps = Self.gregorian.dateComponents([.year, .month, .day], from: date)
        let cacheKey = RawPrayerCacheKey(
            year: comps.year ?? 0,
            month: comps.month ?? 0,
            day: comps.day ?? 0,
            latitude: here.latitude,
            longitude: here.longitude,
            calculation: method,
            hanafiMadhab: hanafiMadhab,
            highLatitudeRule: highLatitudeRule,
            offsets: [offsetFajr, offsetSunrise, offsetDhuhr, offsetAsr, offsetMaghrib, offsetIsha],
            customAngles: [customFajrAngle, customIshaAngle],
            hijriOffset: hijriOffset
        )

        if let cached = Self.rawPrayerCache[cacheKey] {
            return cached
        }

        var params = calculationParameters(forStoredLabel: method)
        params.madhab = hanafiMadhab ? Madhab.hanafi : Madhab.shafi
        params.highLatitudeRule = resolvedHighLatitudeRule(latitude: here.latitude, parameters: params)

        // Umm Al-Qura delays Isha by 30 minutes throughout Ramadan. The reference date is pushed a day forward
        // because taraweeh on the night *before* 1 Ramadan already follows the Ramadan timing. The user's
        // Hijri offset applies here too - "is it Ramadan" must agree with the calendar the app displays
        // (the fasting Live Activity already applies it; these two used to disagree by the offset).
        if usesUmmAlQuraRamadanExtension(method) {
            let reference = date.addingTimeInterval(86_400)
            let adjustedReference = Self.hijriCalendarAR.date(byAdding: .day, value: hijriOffset, to: reference) ?? reference
            let hijriMonth = Self.hijriCalendarAR.dateComponents([.month], from: adjustedReference).month
            if hijriMonth == 9 {
                params.adjustments.isha += 30
            }
        }

        // Polar day and polar night (above about 67.4 degrees, the sun neither sets nor rises): the
        // solar math has no answer and the list came back empty, with no notifications and no word
        // why. The times of the nearest latitude where day and night are still told apart (65 degrees,
        // same meridian and clock) stand in: the "nearest land" approach the scholars give for such
        // regions (Quality Guide P6, decision D5 taken this way; see Decisions).
        // The weeks beside polar night answer too, but out of order: those take the stand-in as well.
        guard let raw = Self.resolvedPrayerTimes(latitude: here.latitude, longitude: here.longitude,
                                                 date: comps, parameters: params)
        else {
            // Cached too (and in the eviction order): the failure used to rerun the solar math on every call.
            Self.rawPrayerCache[cacheKey] = []
            Self.rawPrayerCacheOrder.append(cacheKey)
            return []
        }

        @inline(__always) func off(_ d: Date, by m: Int) -> Date {
            d.addingTimeInterval(Double(m) * 60)
        }

        // `.none` is every row whose publisher sets no rounding of its own: each time goes to its safe
        // side here (a start up, sunrise down). MUIS's rows come back already rounded up by the engine.
        let roundsToSafeSide = params.rounding == Rounding.none
        @inline(__always) func minute(_ d: Date, endsATime: Bool = false) -> Date {
            roundsToSafeSide ? PrayerMinute.rounded(d, endsATime: endsATime) : d
        }

        let fajr     = off(minute(raw.fajr),                      by: offsetFajr)
        let sunrise  = off(minute(raw.sunrise, endsATime: true),  by: offsetSunrise)
        let dhuhr    = off(minute(raw.dhuhr),                     by: offsetDhuhr)
        let asr      = off(minute(raw.asr),                       by: offsetAsr)
        let maghrib  = off(minute(raw.maghrib),                   by: offsetMaghrib)
        let isha     = off(minute(raw.isha),                      by: offsetIsha)

        let isFriday = Self.gregorian.component(.weekday, from: date) == 6

        var list: [Prayer] = [
            prayer(from: "Fajr",    time: fajr),
            prayer(from: "Sunrise", time: sunrise)
        ]

        // Dhuhr / Jumuah switch
        if isFriday {
            list.append(
                Prayer(nameArabic: "الجُمُعَة",
                       nameTransliteration: "Jumuah",
                       nameEnglish: "Friday",
                       time: dhuhr,
                       image: "sun.max.fill",
                       rakah: "2",
                       sunnahBefore: "0",
                       sunnahAfter: "2 and 2 (masjid) or 2 (home)",
                       nameCustom: customDisplayName(forPrayerKey: "Jumuah"),
                       sunnahNote: "Pray 4 sunnah rakahs after Jumuah (as 2 then 2) when praying at the masjid (Sahih Muslim 881), or 2 rakahs when praying at home (Sahih al-Bukhari 937).")
            )
        } else {
            list.append(prayer(from: "Dhuhr", time: dhuhr))
        }

        list += [
            prayer(from: "Asr",     time: asr),
            prayer(from: "Maghrib", time: maghrib),
            prayer(from: "Isha",    time: isha)
        ]

        // Manual offsets reach +/-190 minutes, which is more than enough to push Fajr past Sunrise. The list
        // is consumed as a chronology - widgets slice its head and tail, the countdown walks it, the calendar
        // prints it - so order it by time rather than by the sequence it happens to be built in. Sorted on
        // (time, build index) because `sort` isn't stable and two prayers can share a minute once offsets
        // collide; ties then keep their canonical order.
        list = list.enumerated()
            .sorted { ($0.element.time, $0.offset) < ($1.element.time, $1.offset) }
            .map(\.element)

        while Self.rawPrayerCache.count >= Self.rawPrayerCacheLimit,
              Self.rawPrayerCacheEvictionHead < Self.rawPrayerCacheOrder.count {
            let oldest = Self.rawPrayerCacheOrder[Self.rawPrayerCacheEvictionHead]
            Self.rawPrayerCacheEvictionHead += 1
            Self.rawPrayerCache.removeValue(forKey: oldest)
        }
        if Self.rawPrayerCacheEvictionHead >= 128 {
            Self.rawPrayerCacheOrder.removeFirst(Self.rawPrayerCacheEvictionHead)
            Self.rawPrayerCacheEvictionHead = 0
        }
        Self.rawPrayerCache[cacheKey] = list
        Self.rawPrayerCacheOrder.append(cacheKey)
        return list
    }

    /// The Asr time computed with the *opposite* madhab to the user's current setting (Hanafi ↔ Standard),
    /// for the day of `referenceTime` at the current location, using the same calculation method and Asr
    /// offset as the shown times. Used to display "the other Asr" in the Asr detail. Nil if no valid location.
    /// `location` and `calculationOverride` are for a page showing another city (Adhan Stats).
    func otherMadhabAsrTime(onSameDayAs referenceTime: Date, at location: Location? = nil,
                            calculationOverride: String? = nil) -> Date? {
        guard let loc = location ?? currentLocation, loc.latitude != 1000, loc.longitude != 1000 else { return nil }
        var params = calculationParameters(forStoredLabel: calculationOverride ?? prayerCalculation)
        params.madhab = hanafiMadhab ? Madhab.shafi : Madhab.hanafi
        let comps = Self.gregorian.dateComponents([.year, .month, .day], from: referenceTime)
        guard let raw = Self.resolvedPrayerTimes(
            latitude: loc.latitude, longitude: loc.longitude,
            date: comps,
            parameters: params
        ) else { return nil }
        let asr = params.rounding == Rounding.none ? PrayerMinute.rounded(raw.asr, endsATime: false) : raw.asr
        return asr.addingTimeInterval(Double(offsetAsr) * 60)
    }

    /// Computes the enabled optional prayer times (Duhaa, Islamic Midnight, Last Third) for a given date.
    /// These are NOT stored in `prayers` (which is shared with widgets) and NOT shown in widgets.
    func getOptionalPrayers(for date: Date) -> [Prayer] {
        // Check the toggles BEFORE computing: with all three off (every widget/complication process,
        // and most users), the old order computed TWO days of prayer times per call - and
        // `prayerBoundaryTimeline` makes this call three times per widget refresh, all discarded.
        guard showDuha || showIslamicMidnight || showLastThird else { return [] }
        guard let here = currentLocation else { return [] }
        return optionalPrayers(
            for: date,
            at: here,
            duha: showDuha,
            islamicMidnight: showIslamicMidnight,
            lastThird: showLastThird
        )
    }

    /// The optional times for an explicit location and an explicit set of toggles, so a view-only
    /// screen (City Prayer Times) can show Duhaa, Islamic Midnight and Last Third for another city
    /// without touching the user's own toggles. `calculationOverride` follows the same rule as
    /// `getPrayerTimes(for:at:fullPrayers:calculationOverride:)`.
    func optionalPrayers(
        for date: Date,
        at location: Location,
        calculationOverride: String? = nil,
        duha: Bool,
        islamicMidnight: Bool,
        lastThird: Bool
    ) -> [Prayer] {
        guard duha || islamicMidnight || lastThird else { return [] }

        let raw = _computeRawPrayers(for: date, at: location, calculationOverride: calculationOverride)
        guard !raw.isEmpty else { return [] }

        guard
            let sunrise = raw.first(where: { $0.nameTransliteration == "Shurooq" })?.time,
            let maghrib = raw.first(where: { $0.nameTransliteration == "Maghrib" })?.time
        else { return [] }

        var result: [Prayer] = []

        if duha {
            result.append(Prayer(
                nameArabic: "صَلَاةُ الضُّحَى",
                nameTransliteration: "Duhaa",
                nameEnglish: "Forenoon Prayer",
                // Fifteen minutes after the sun is up, counted from the END of sunrise's shown minute:
                // that minute is rounded down, so counting from its start could open Duha early.
                time: sunrise.addingTimeInterval(16 * 60),
                image: "sun.haze.fill",
                // Two at the least; scholars differ on the most. Optional, so no screen calls it fard.
                rakah: "2+",
                sunnahBefore: "0",
                sunnahAfter: "0",
                nameCustom: customDisplayName(forPrayerKey: "Duhaa")
            ))
        }

        // Tomorrow's Fajr is only needed for the two night times, so skip that second day of
        // astronomy when neither is on.
        guard islamicMidnight || lastThird else { return result }

        let nextDay = Calendar.current.date(byAdding: .day, value: 1, to: date) ?? date
        let nextRaw = _computeRawPrayers(for: nextDay, at: location, calculationOverride: calculationOverride)
        guard let fajrNext = nextRaw.first(where: { $0.nameTransliteration == "Fajr" })?.time else { return result }

        let nightDuration = fajrNext.timeIntervalSince(maghrib)

        if islamicMidnight {
            result.append(Prayer(
                nameArabic: "نِصفُ اللَّيلِ الشَّرعِيُّ",
                nameTransliteration: "Islamic Midnight",
                nameEnglish: "Islamic Middle of Night",
                // It ENDS Isha's chosen time, so it rounds down, and a minute comes off first: Maghrib and
                // Fajr are shown rounded up, which can put their midpoint up to a minute late.
                time: PrayerMinute.rounded(maghrib.addingTimeInterval(nightDuration / 2 - 60), endsATime: true),
                image: "moon.fill",
                rakah: "0",
                sunnahBefore: "0",
                sunnahAfter: "0"
            ))
        }

        if lastThird {
            result.append(Prayer(
                nameArabic: "الثُّلُثُ الأَخِيرُ مِنَ اللَّيلِ",
                nameTransliteration: "Last Third",
                nameEnglish: "Last Third of Night",
                time: PrayerMinute.rounded(fajrNext.addingTimeInterval(-nightDuration / 3), endsATime: false),
                image: "moon.stars.fill",
                rakah: "0",
                sunnahBefore: "0",
                sunnahAfter: "0"
            ))
        }

        return result
    }

    // Always runs on the main thread, and always runs *synchronously* with respect to its caller.
    //
    // Both halves matter. It mutates `@Published` UI state (`prayers`, `currentPrayer`, `travelingMode` via
    // the auto-check) yet is invoked from background contexts - the BGTask handler, App Intents, the widget
    // provider - so off-main callers must hop to main. But the hop must be `sync`, not `async`: an async
    // deferral would reorder it against whatever its caller does next, and callers reason about this as an
    // inline call.
    //
    // `runAutoChecks` is how a caller says "this refresh must not second-guess what just happened." A manual
    // travel/calculation change passes `false`, so the automatic detection can never immediately override the
    // user's (or the paired device's) explicit choice. This used to be communicated through one-shot mutable
    // flags consumed at the next fetch - a message passed through time - which twice produced spam bugs when
    // execution order shifted. A parameter cannot arrive late.
    //
    // Deadlock safety: nothing on the main thread ever blocks waiting on the queues that call this
    // (BGTaskScheduler's queue, the App Intents queue, the widget provider's queue), so `main.sync` from
    // them cannot deadlock.
    func fetchPrayerTimes(force: Bool = false, notification: Bool = false, runAutoChecks: Bool = true, calledFrom: StaticString = #function, completion: (() -> Void)? = nil) {
        if Thread.isMainThread {
            fetchPrayerTimesCore(force: force, notification: notification, runAutoChecks: runAutoChecks, calledFrom: calledFrom, completion: completion)
        } else {
            DispatchQueue.main.sync {
                self.fetchPrayerTimesCore(force: force, notification: notification, runAutoChecks: runAutoChecks, calledFrom: calledFrom, completion: completion)
            }
        }
    }

    /// Trailing-debounced `fetchPrayerTimes` for property `didSet`s.
    ///
    /// About sixty settings recompute prayer times from their didSet, and each recompute is the whole
    /// pipeline: the network check, a Hijri-date decode, the travel and calculation checks, the solar
    /// math, a `Prayers` JSON encode plus App Group write, a 60-request notification reschedule and a
    /// reload of every widget - then a publish to every Settings observer. An offset Stepper held down
    /// fired that once per tick. This coalesces a burst (150 ms trailing) into one fetch carrying the
    /// strongest flags seen: any `force` forces, any `notification` reschedules, and auto-checks stay
    /// off if any caller asked for them off (the watch-sync apply's rule). Callers that need the
    /// result synchronously (a `completion`, the background task) keep using `fetchPrayerTimes`.
    func fetchPrayerTimesDebounced(force: Bool = false, notification: Bool = false, runAutoChecks: Bool = true, calledFrom: StaticString = #function) {
        // A widget or complication process seeds ~10 of these properties from the App Group and then
        // calls `fetchPrayerTimes()` itself, exactly once; the didSet-driven fetch 150 ms later was a
        // second full recompute per extension launch that nothing read.
        guard Self.isAppProcess else { return }
        guard Thread.isMainThread else {
            DispatchQueue.main.async {
                self.fetchPrayerTimesDebounced(force: force, notification: notification, runAutoChecks: runAutoChecks, calledFrom: calledFrom)
            }
            return
        }
        pendingFetchFlags = (
            pendingFetchFlags.force || force,
            pendingFetchFlags.notification || notification,
            pendingFetchFlags.runAutoChecks && runAutoChecks
        )
        pendingFetchWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.pendingFetchWorkItem = nil
            let flags = self.pendingFetchFlags
            self.pendingFetchFlags = (false, false, true)
            self.fetchPrayerTimes(force: flags.force, notification: flags.notification, runAutoChecks: flags.runAutoChecks, calledFrom: calledFrom)
        }
        pendingFetchWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: work)
    }

    private func fetchPrayerTimesCore(force: Bool, notification: Bool, runAutoChecks: Bool, calledFrom: StaticString, completion: (() -> Void)?) {
        Self.ensureNetworkMonitorStarted()
        updateDates()

        guard let loc = currentLocation, loc.latitude  != 1000, loc.longitude != 1000 else {
            logger.debug("No valid location – skip refresh")
            // Hijri-event reminders are date-based and don't need a location, so still (re)schedule
            // them even when prayer times can't be computed yet (the scheduler skips the prayer
            // parts and leaves existing prayer notifications untouched when there's no location).
            scheduleNotifications(deferred: true, completion: completion)
            return
        }
        
        // Also when the interface language changed since the label was made: the geocoder answers in the
        // language it is asked in, and the label stayed in the old one until the user moved.
        let labelLanguageStale = (UserDefaults.standard.string(forKey: Self.cityLabelLanguageKey) ?? "en") != AppLanguage.code
        refreshHomeLabelForLanguage()
        if force || loc.city.contains("(") || labelLanguageStale {
            // watchOS: attempt the geocode regardless of the path-monitor flag (it under-reports on the watch,
            // see `updateCity`). iOS: only when the network is actually reachable, otherwise defer.
            // Structured as a local launch + per-platform gate (not a constant boolean) so the watch build
            // doesn't carry a provably-dead else branch ("will never be executed").
            func launchGeocode() {
                Task { @MainActor in
                    let point = Self.committingCoord ?? CLLocationCoordinate2D(latitude: loc.latitude, longitude: loc.longitude)
                    await updateCity(latitude: point.latitude, longitude: point.longitude)
                    if Self.isAppProcess,
                       runAutoChecks,
                       checkAutomaticPrayerCalculation() {
                        // The method changed after this fetch already computed, so recompute with it. Checks
                        // stay off: the switch was just made from a fresh placemark, nothing to re-detect.
                        fetchPrayerTimes(force: true, runAutoChecks: false)
                    }
                }
            }

            #if os(iOS)
            if Self.isNetworkReachable {
                launchGeocode()
            } else {
                queueGeocodeForReconnect(CLLocationCoordinate2D(latitude: loc.latitude, longitude: loc.longitude))
                logger.debug("Skipping geocode while offline; will retry on reconnect")
            }
            #else
            launchGeocode()
            #endif
        }

        // The automatic travel/calculation checks report whether they changed state; a change makes THIS
        // fetch recompute the prayer list below. (Previously a change here relied on an app-level `.onChange`
        // firing a second, later fetch to pick it up.)
        // Any .appex counts: the old bundle-id test missed the watch complication, which then ran the
        // traveling/auto-calculation checks against its own fallback-default settings (see isAppProcess).
        let isWidget = !Self.isAppProcess
        var autoStateChanged = false
        if !isWidget, runAutoChecks {
            // No `travelAutomatic`/`homeLocation` preconditions here: `checkIfTraveling` re-guards both
            // itself, and on a paired watch its non-owner path also retires stale auto-change flags - it
            // must run even when those preconditions are false.
            if checkIfTraveling() {
                autoStateChanged = true
            }
            // No `calculationAutomatic` precondition either, for the same reason as above: the check
            // re-guards it itself, and on a paired watch its non-owner path also retires stale auto-change
            // flags - it must run even when that precondition is false.
            // Coordinate placeholder city means ISO country may still be wrong or empty; geocode runs
            // asynchronously above - the check reruns from that Task once the placemark is known.
            if !loc.city.contains("("), checkAutomaticPrayerCalculation() {
                autoStateChanged = true
            }
        }

        // Decide if we need fresh prayers
        let today      = Date()
        let stored     = prayers
        let staleCity  = stored?.city != currentLocation?.city
        let staleDate  = !(stored?.day.isSameDay(as: today) ?? false)
        let emptyList  = stored?.prayers.isEmpty ?? true
        let needsFetch = force || autoStateChanged || stored == nil || staleCity || staleDate || emptyList

        // The notification reschedule is ALWAYS deferred and coalesced; a caller with a completion (the
        // background-refresh task, the Adhan tab's post-refresh dialog) gets it run after the deferred
        // pass instead of forcing the whole 60-request build onto the synchronous path. Only the widget
        // reload still runs inline for a completion caller: the background task may be suspended
        // before a deferred reload fires, and a reload is one cheap call.
        let deferWork = completion == nil
        var reschedules = false

        if needsFetch {
            logger.debug("Fetching prayer times – caller: \(calledFrom)")
            
            // Single calculation – both filtered and full lists derived from same source
            let rawPrayers    = _computeRawPrayers(for: today)
            let todayPrayers  = travelingMode ? _filterTravelingMode(rawPrayers) : rawPrayers
            let fullPrayers   = rawPrayers  // Full list already computed
            
            prayers = Prayers(
                day: today,
                city: currentLocation?.city ?? loc.city,
                prayers: todayPrayers,
                fullPrayers: fullPrayers,
                setNotification: false
            )
            
            reschedules = true
            reloadWidgets(deferred: deferWork)
        } else if notification || Self.simulatorScheduleIsStale {
            // Notification preferences only: no widget shows them, so no reload. This branch is the
            // didSet of ~45 properties, and reloading all 37 kinds from each one exhausted WidgetKit's
            // daily budget in a minute of toggling (stale widgets later in the day).
            // Also a simulator whose pending requests still carry sound (never true on a device).
            reschedules = true
        }
        
        updateCurrentAndNextPrayer()
        if reschedules {
            scheduleNotifications(deferred: true, completion: completion)
        } else {
            completion?()
        }
    }
    
    /// Condenses the day into the traveling (Qasr) list: Fajr, Sunrise, Dhuhr+Asr, Maghrib+Isha.
    ///
    /// Looked up by name rather than by position: the source list is sorted by time, so a large enough manual
    /// offset moves prayers around in it, and on Friday index 2 is Jumuah rather than Dhuhr. Returns the list
    /// unchanged if any prayer it needs is missing, so a partial day can never yield a wrong combination.
    private func _filterTravelingMode(_ rawPrayers: [Prayer]) -> [Prayer] {
        func prayer(named names: String...) -> Prayer? {
            for name in names {
                if let match = rawPrayers.first(where: { $0.nameTransliteration == name }) { return match }
            }
            return nil
        }

        guard let fajr = prayer(named: "Fajr"),
              let sunrise = prayer(named: "Shurooq"),
              // Friday replaces Dhuhr with Jumuah, but the combined traveling prayer keeps its own name.
              let dhuhr = prayer(named: "Dhuhr", "Jumuah"),
              let maghrib = prayer(named: "Maghrib")
        else { return rawPrayers }

        return [
            fajr,
            sunrise,
            self.prayer(from: "Dhuhr/Asr", time: dhuhr.time),
            self.prayer(from: "Maghrib/Isha", time: maghrib.time)
        ]
        .enumerated()
        .sorted { ($0.element.time, $0.offset) < ($1.element.time, $1.offset) }
        .map(\.element)
    }

    /// The optional times a widget counts to without listing them (`nextIncludesOptionalPrayers`), for
    /// yesterday, today and tomorrow around `now`, sorted: each the same `Prayer` its row in the app
    /// shows, so the same minute. Widget extension only: it reads the names the app mirrored
    /// (`widgetOptionalPrayersKey`, reseeded by the provider). The app has those times in its list
    /// already, so for it this is always empty.
    func nextOnlyStops(around now: Date = Date()) -> [Prayer] {
        guard !Self.isAppProcess else { return [] }
        let names = Set(UserDefaults.standard.stringArray(forKey: Self.widgetOptionalPrayersKey) ?? [])
        let duha = names.contains("Duhaa") && !showDuha
        let midnight = names.contains("Islamic Midnight") && !showIslamicMidnight
        let lastThird = names.contains("Last Third") && !showLastThird
        guard duha || midnight || lastThird, let here = currentLocation else { return [] }
        let calendar = Calendar.current
        return [-1, 0, 1]
            .compactMap { calendar.date(byAdding: .day, value: $0, to: now) }
            .flatMap { optionalPrayers(for: $0, at: here, duha: duha, islamicMidnight: midnight, lastThird: lastThird) }
            .sorted { $0.time < $1.time }
    }

    /// The prayers each next-only stop may follow as current. A stop counts only inside its own
    /// stretch: Duhaa after Shurooq, the two night times after Isha (or after a listed midnight). In
    /// the far north midnight can come before a late Isha; it is then simply skipped, rather than
    /// shown as next while Maghrib is current.
    static let nextStopFollows: [String: Set<String>] = [
        "Duhaa": ["Shurooq"],
        "Islamic Midnight": ["Isha", "Maghrib/Isha"],
        "Last Third": ["Isha", "Maghrib/Isha", "Islamic Midnight"],
    ]

    /// What comes next at `moment`: the first boundary of `timeline` after it, unless one of `stops`
    /// (`nextOnlyStops`) falls before that boundary inside its own stretch, when it is that stop.
    /// Current is left alone: past midnight it is still Isha and next is Fajr (or the last third), so
    /// the lists and grids keep their highlight. The app and the widget provider both resolve next
    /// here, so they agree.
    static func nextMoment(after moment: Date, current: Prayer?, timeline: [Prayer], stops: [Prayer]) -> Prayer? {
        let next = timeline.first { $0.time > moment }
        guard !stops.isEmpty, let current, let next else { return next }
        return stops.first {
            $0.time > moment && $0.time > current.time && $0.time < next.time
                && nextStopFollows[$0.nameTransliteration]?.contains(current.nameTransliteration) == true
        } ?? next
    }

    /// The merged, sorted prayer timeline for yesterday/today/tomorrow around `now`, including optional
    /// prayers. This is what current/next are resolved against - shared with the widget provider, which
    /// walks the same timeline to pre-build one entry per prayer boundary (so widgets flip at the exact
    /// prayer time without depending on WidgetKit granting a reload on schedule).
    /// `forcingFullPrayers` ignores the traveling rule and always walks the uncombined set. That is what
    /// the SKY runs on, in the app and in the widgets alike: the gradient has to turn at the real Isha
    /// even when the prayer list is holding "Maghrib/Isha", so the widget timeline needs an entry at that
    /// instant, and the combined timeline has none to give it. Nothing about the displayed current/next
    /// prayer goes through this door - those still follow the rule below.
    /// `daysAhead` is 2 for the widgets, whose entries reach past tomorrow's last prayer.
    func prayerBoundaryTimeline(around now: Date = Date(), forcingFullPrayers: Bool = false, daysAhead: Int = 1) -> [Prayer] {
        guard let prayerObj = prayers, !prayerObj.prayers.isEmpty else { return [] }

        // "View Full Prayers" while traveling: the countdown and current/next follow the UNCOMBINED
        // five, so passing Asr time rolls the current prayer to Asr instead of holding "Dhuhr/Asr".
        let useFullPrayers = forcingFullPrayers || showsFullPrayersWhileTraveling
        let calendar = Calendar.current
        return (-1...daysAhead)
            .compactMap { calendar.date(byAdding: .day, value: $0, to: now) }
            .flatMap { date -> [Prayer] in
                let base = calendar.isDate(date, inSameDayAs: prayerObj.day)
                    ? (useFullPrayers ? prayerObj.fullPrayers : prayerObj.prayers)
                    : (getPrayerTimes(for: date, fullPrayers: useFullPrayers) ?? [])
                return prayersIncludingOptional(base, for: date)
            }
            .sorted { $0.time < $1.time }
    }

    /// Traveling, with the five prayers shown apart instead of joined.
    var showsFullPrayersWhileTraveling: Bool { travelingMode && travelingShowFullPrayers }

    /// Whether two prayers are the same moment under the same names (2026-12-26). `Prayer ==` is by id,
    /// and an optional time (Duha, Islamic Midnight, the Last Third) or a traveler's joined pair is made
    /// with a new id on every call, so with one of them current or next every check looked like a change:
    /// two encodes and two stored writes, the whole Adhan tab drawn again, the delivered notifications
    /// swept and the Control Center control reloaded, on each return to the tab and to the app.
    private static func isSamePrayer(_ one: Prayer?, _ other: Prayer?) -> Bool {
        guard let one, let other else { return one == nil && other == nil }
        return one.time == other.time && one.nameTransliteration == other.nameTransliteration
            && one.nameArabic == other.nameArabic && one.nameEnglish == other.nameEnglish
            && one.image == other.image && one.rakah == other.rakah
            && one.sunnahBefore == other.sunnahBefore && one.sunnahAfter == other.sunnahAfter
            && one.nameCustom == other.nameCustom && one.sunnahNote == other.sunnahNote
    }

    func updateCurrentAndNextPrayer() {
        guard prayers?.prayers.isEmpty == false else {
            logger.debug("No prayer list to compute current/next")
            // No times here: the previous location's current and next prayer must not linger (P6).
            if currentPrayer != nil { currentPrayer = nil }
            if nextPrayer != nil { nextPrayer = nil }
            return
        }

        let now = Date()
        let timeline = prayerBoundaryTimeline(around: now)

        guard !timeline.isEmpty else {
            logger.debug("No prayer timeline to compute current/next")
            return
        }

        let resolvedCurrent = timeline.last { $0.time <= now } ?? timeline.first
        let resolvedNext = Self.nextMoment(after: now, current: resolvedCurrent, timeline: timeline,
                                           stops: nextOnlyStops(around: now))

        if !Self.isSamePrayer(currentPrayer, resolvedCurrent) {
            currentPrayer = resolvedCurrent
            #if os(iOS)
            // A new prayer has come in: everything delivered about the one before it is over (Abu,
            // 2026-10-19: "get rid of them all once a new prayer comes in"). Its own adhan fires AT
            // this instant and stays.
            if let began = resolvedCurrent?.time {
                removeDeliveredPrayerNotifications(firedBefore: began)
            }
            #endif
        }
        if !Self.isSamePrayer(nextPrayer, resolvedNext) {
            nextPrayer = resolvedNext
            // The Control Center control has no timeline: it shows the prayer it was last reloaded with,
            // and nothing reloaded it as a prayer passed, so it named one already gone (2026-12-25).
            if Self.isAppProcess { Self.reloadPrayerTimesControl() }
        }
    }

    /// Whether THIS device should schedule prayer notifications locally.
    ///
    /// The iPhone always schedules. The Watch schedules **only when it is standalone** - i.e. there is no
    /// paired iPhone running this app's companion. When a companion iPhone exists it owns prayer
    /// notifications, so the Watch stays silent to avoid double-alerting the user across both devices.
    /// `companionPhoneExists` keys off installation (not Bluetooth range), so a phone left at home still
    /// counts; and it is re-evaluated on every scheduling pass, so the behavior tracks a user who later
    /// pairs an iPhone (Watch goes silent) or unpairs one (Watch resumes scheduling).
    var shouldScheduleNotificationsLocally: Bool {
        #if os(watchOS)
        // Query WCSession directly (rather than via WatchConnectivityManager) so this also compiles in
        // targets that don't include the manager source, e.g. the watch Complication extension.
        // `isCompanionAppInstalled` reflects installation, not Bluetooth range, so a phone left at home
        // still counts as "exists"; it's re-read on every scheduling pass, so the behavior tracks a user
        // who later pairs an iPhone (Watch goes silent) or unpairs one (Watch resumes scheduling).
        let session = WCSession.default
        let companionPhoneExists = session.activationState == .activated && session.isCompanionAppInstalled
        return !companionPhoneExists
        #elseif os(iOS)
        return true
        #else
        return false
        #endif
    }

    /// Whether the standalone-vs-companion question can even be ANSWERED yet. WCSession activation is
    /// async, and before it completes `activationState` reads `.notActivated` - which made the launch
    /// scheduling pass conclude "no phone → I'm standalone" and schedule local adhans on a paired watch.
    /// If the wrist dropped before activation resolved (the normal raise-and-drop interaction), those
    /// survived and the user heard every adhan TWICE. Until this is true, a scheduling pass must neither
    /// schedule nor wipe - `activationDidCompleteWith` reschedules the moment the answer exists.
    var watchNotificationOwnershipResolved: Bool {
        #if os(watchOS)
        return WCSession.default.activationState == .activated
        #else
        return true
        #endif
    }

    /// Whether notifications can be delivered, as the last authorization check found it (nil until
    /// one ran). While false, the scheduler builds nothing: with permission denied a single traveling
    /// flip built and added 61 requests that all failed (Quality Guide P14). The first check that
    /// finds it allowed again reschedules.
    static var notificationsDeliverable: Bool?

    /// Whether the last check this install ran found notifications refused, kept across launches.
    ///
    /// `notificationsDeliverable` starts each launch as nil, so "allowed again" could only be seen
    /// inside one launch. Notifications refused, then allowed in iOS Settings with the app closed:
    /// the next launch found them allowed, found nothing that had been blocked, and rescheduled
    /// nothing, and with today's times already fetched no other pass was due: no adhan until the
    /// day turned (2026-12-25).
    private static let notificationsBlockedKey = "notificationsLastFoundBlocked"

    /// Records what an authorization check found. True when it is the first to find notifications
    /// allowed after they were refused, in this launch or the one before: the caller reschedules.
    @discardableResult
    static func noteNotificationsDeliverable(_ deliverable: Bool) -> Bool {
        let defaults = UserDefaults.standard
        let storedBlocked = defaults.bool(forKey: notificationsBlockedKey)
        let wasBlocked = notificationsDeliverable == false || (notificationsDeliverable == nil && storedBlocked)
        notificationsDeliverable = deliverable
        if storedBlocked == deliverable { defaults.set(!deliverable, forKey: notificationsBlockedKey) }
        return deliverable && wasBlocked
    }

    /// `askIfUndetermined`: false leaves an unanswered permission alone (reports false) instead of
    /// raising the system prompt. The phone's Adhan tab always passes false: its Turn On Notifications
    /// card is the one door to that prompt (`AdhanPermissionSection`, PermissionsSheet.swift); the
    /// welcome's page, that card and Settings' Request Access ask.
    @MainActor
    func requestNotificationAuthorization(askIfUndetermined: Bool = true) async -> Bool {
        let deliverable = await notificationAuthorizationResult(askIfUndetermined: askIfUndetermined)
        if Self.noteNotificationsDeliverable(deliverable) {
            scheduleNotifications(deferred: true)
            // The other reminders too. Whatever was switched on while iOS refused never reached the queue, and
            // stayed out of it until the app was closed and opened again (2026-12-25).
            NotificationCenter.default.post(name: Self.notificationsEnabledDidChangeNotification, object: nil)
        }
        return deliverable
    }

    @MainActor
    private func notificationAuthorizationResult(askIfUndetermined: Bool) async -> Bool {
        #if os(watchOS)
        guard shouldScheduleNotificationsLocally else { return true }
        #endif
        #if os(iOS) || os(watchOS)
        let center = UNUserNotificationCenter.current()
        let status = await center.notificationSettings().authorizationStatus

        switch status {
        case .authorized:
            // Guarded: this runs on every Adhan tab appear, and the guard keeps even the defaults
            // write off it (a `@Setting` write of an unchanged value publishes nothing).
            if showNotificationAlert { showNotificationAlert = false }
            return true

        case .provisional, .ephemeral:
            // Both allow delivering notifications, so treat them like authorized and keep scheduling.
            if showNotificationAlert { showNotificationAlert = false }
            return true

        case .denied:
            // Not nagged about the system switch while the app's own switch is off.
            showNotificationAlert = !notificationNeverAskAgain && notificationsEnabled
            logger.debug("Notification permission denied")
            return false

        case .notDetermined:
            #if DEBUG
            // Headless screenshots: the system prompt cannot be dismissed without a tap and covers the
            // middle of every screen on a fresh simulator, so `-skipNotificationPrompt` leaves the
            // permission undetermined instead of asking. DEBUG builds only.
            if ProcessInfo.processInfo.arguments.contains("-skipNotificationPrompt") { return false }
            #endif
            // Nor prompted for it: the prompt comes when the app's switch is on and a screen asks again.
            guard askIfUndetermined, notificationsEnabled else { return false }
            do {
                let granted = try await center.requestAuthorization(options: [.alert, .sound])
                showNotificationAlert = !granted && !notificationNeverAskAgain
                if granted { fetchPrayerTimes(notification: true) }
                return granted
            } catch {
                logger.error("Notification request failed: \(error.localizedDescription)")
                showNotificationAlert = !notificationNeverAskAgain
                return false
            }

        @unknown default:
            return false
        }
        #else
        return true
        #endif
    }
    
    func requestNotificationAuthorization(askIfUndetermined: Bool = true, completion: (() -> Void)? = nil) {
        Task { @MainActor in
            _ = await requestNotificationAuthorization(askIfUndetermined: askIfUndetermined)
            completion?()
        }
    }
    
    /// Debug-only dump of pending notifications. Gated so it never round-trips to the notification daemon in
    /// release builds (it used to be called on every `fetchPrayerTimes`, i.e. several times per launch).
    func printAllScheduledNotifications() {
        #if DEBUG
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { (requests) in
            // NSLog, not `logger.debug`: this is read off `simctl spawn log stream` during a headless
            // check, and the identifier matters as much as the text - it is what proves a wording
            // change actually replaced the pending request rather than leaving a stale one behind
            // (see `notificationContentSignature`).
            NSLog("PENDINGNOTIFS count=%d", requests.count)
            for request in requests.sorted(by: { $0.identifier < $1.identifier }) {
                NSLog("PENDINGNOTIF %@ | %@", request.identifier, request.content.body)
            }
        }
        #endif
    }

    /// Reschedule prayer/event notifications, coalescing the launch burst. `deferred == false` runs it
    /// synchronously (callers that must finish before reporting done - e.g. background refresh). `deferred ==
    /// true` trailing-debounces it on the main queue so the multiple `fetchPrayerTimes` calls fired during
    /// launch / setting changes collapse to one run, off the synchronous first-paint path.
    /// `completion` runs after the pass, on main. With `deferred`, every completion handed in while a
    /// pass is pending is kept and run when that one coalesced pass finishes, so the background
    /// refresh task (which must not report done before its reschedule) and the Adhan tab's
    /// post-refresh dialog both get the deferred, coalesced path instead of forcing a synchronous one.
    func scheduleNotifications(deferred: Bool, completion: (() -> Void)? = nil) {
        // Only the APP schedules notifications. A widget whose cached prayers had gone stale used to reach
        // this through `fetchPrayerTimesCore` and schedule (or prune) the user's notifications from inside
        // the extension - and, via `reloadWidgets`, trigger a widget reload FROM a widget. Both were saved
        // only by the extension usually dying before the 0.35s defer fired.
        guard Settings.isAppProcess else {
            completion?()
            return
        }
        if let completion { pendingNotificationScheduleCompletions.append(completion) }
        pendingNotificationScheduleWorkItem?.cancel()
        pendingNotificationScheduleWorkItem = nil
        guard deferred else {
            schedulePrayerTimeNotifications(completion: takePendingNotificationScheduleCompletions())
            return
        }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.pendingNotificationScheduleWorkItem = nil
            self.schedulePrayerTimeNotifications(completion: self.takePendingNotificationScheduleCompletions())
        }
        pendingNotificationScheduleWorkItem = work
        // Under the launch cover, push the (up to 60-request) scheduling pass past the reveal: it
        // used to land 0.35s after the launch `fetchPrayerTimes`, i.e. in the middle of the
        // under-cover warm the launch screen waits on. The requests are for future prayer times -
        // a few seconds' delay changes nothing about when they fire. A caller waiting on a
        // completion (the background task, which has no cover to wait for) keeps the short delay.
        // Off-main callers (there are none today; the compute path asserts main) keep the old
        // 0.35s rather than trap in `assumeIsolated`.
        let revealed = Thread.isMainThread ? MainActor.assumeIsolated({ AppReveal.revealed }) : true
        let delay: TimeInterval = (revealed || !pendingNotificationScheduleCompletions.isEmpty) ? 0.35 : 3.0
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    /// The completions waiting on the next pass, taken at the pass's start so one handed in while the
    /// pass's off-main stage runs waits for the pass after it. They run on main once the requests
    /// are added (a background-refresh caller must not end its task before that).
    private func takePendingNotificationScheduleCompletions() -> (() -> Void)? {
        let completions = pendingNotificationScheduleCompletions
        pendingNotificationScheduleCompletions.removeAll()
        guard !completions.isEmpty else { return nil }
        return { completions.forEach { $0() } }
    }

    /// A notification the pass wants scheduled, as plain values. The pass collects these on main (it
    /// reads ~50 Settings properties and the main-confined prayer cache) and hands the list to
    /// `notificationBuildQueue`, where the `UNNotificationRequest`s are built, the up-to-60 `center.add`
    /// XPC calls go out and the stale ones are pruned. That build-and-add half was half the pass's
    /// main-thread time (measured 4 to 10 ms of 10 to 21 on the simulator).
    struct PendingNotificationSpec {
        var identifier: String
        let body: String
        /// Bundled sound file, nil for the system default.
        let soundFile: String?
        let categoryIdentifier: String?
        /// The absolute instant the notification is FOR (see `intendedFireDateUserInfoKey`).
        let intendedFireDate: Date
        let trigger: DateComponents
    }

    private static let notificationBuildQueue = DispatchQueue(label: "\(AppIdentifiers.appName).NotificationBuild", qos: .userInitiated)
    private static let notificationPassGenerationLock = NSLock()
    private static var notificationPassGeneration = 0

    /// Bumps the pass generation and returns the new value; a build stage that finds a newer
    /// generation when it runs has been superseded and adds nothing.
    static func nextNotificationPassGeneration() -> Int {
        notificationPassGenerationLock.lock()
        defer { notificationPassGenerationLock.unlock() }
        notificationPassGeneration += 1
        return notificationPassGeneration
    }

    private static func isCurrentNotificationPass(_ generation: Int) -> Bool {
        notificationPassGenerationLock.lock()
        defer { notificationPassGenerationLock.unlock() }
        return generation == notificationPassGeneration
    }

    /// Builds the request for one spec. Off main by design (`notificationBuildQueue`); nothing in it
    /// touches Settings. The one-shot schedulers below call it inline on main for their single request.
    static func buildNotificationRequest(from spec: PendingNotificationSpec) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = AppIdentifiers.displayName
        content.body = spec.body.shownMarks
        // No sound in a simulator (`mutesAdhanInSimulator`); the banner arrives all the same.
        if !mutesAdhanInSimulator {
            #if os(iOS)
            content.sound = spec.soundFile.map(notificationSound(named:)) ?? .default
            #else
            content.sound = .default
            #endif
        }
        content.userInfo[intendedFireDateUserInfoKey] = spec.intendedFireDate.timeIntervalSince1970
        #if os(iOS)
        if #available(iOS 15.0, *) {
            content.interruptionLevel = .timeSensitive
        }
        if let category = spec.categoryIdentifier { content.categoryIdentifier = category }
        #endif
        let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComponents(for: spec), repeats: false)
        return UNNotificationRequest(identifier: spec.identifier, content: content, trigger: trigger)
    }

    /// The night the clocks go back has one hour twice, and a clock time in it means the first: an alert for
    /// 1:47 the second time round went out an hour early. Only then is the moment itself given, in GMT; every
    /// other one stays a time on the clock.
    static func triggerComponents(for spec: PendingNotificationSpec) -> DateComponents {
        let calendar = spec.trigger.calendar ?? Calendar.current
        guard let read = calendar.date(from: spec.trigger), spec.intendedFireDate.timeIntervalSince(read) >= 1_800 else { return spec.trigger }
        var gmt = Calendar(identifier: .gregorian)
        gmt.timeZone = TimeZone(identifier: "GMT") ?? gmt.timeZone
        var moment = gmt.dateComponents([.year, .month, .day, .hour, .minute, .second], from: spec.intendedFireDate)
        moment.timeZone = gmt.timeZone
        moment.calendar = gmt
        return moment
    }

    /// Static lookup table
    private static let notifTable: [String: NotifPrefs] = [
        "Fajr":          .init(enabled: \.notificationFajr,  preMinutes: \.preNotificationFajr,  nagging: \.naggingFajr),
        "Shurooq":       .init(enabled: \.notificationSunrise, preMinutes: \.preNotificationSunrise, nagging: \.naggingSunrise),
        "Dhuhr":         .init(enabled: \.notificationDhuhr, preMinutes: \.preNotificationDhuhr, nagging: \.naggingDhuhr),
        "Dhuhr/Asr":         .init(enabled: \.notificationDhuhr, preMinutes: \.preNotificationDhuhr, nagging: \.naggingDhuhr),
        "Jumuah":       .init(enabled: \.notificationDhuhr, preMinutes: \.preNotificationDhuhr, nagging: \.naggingDhuhr),
        "Asr":           .init(enabled: \.notificationAsr,   preMinutes: \.preNotificationAsr,   nagging: \.naggingAsr),
        "Maghrib":       .init(enabled: \.notificationMaghrib, preMinutes: \.preNotificationMaghrib, nagging: \.naggingMaghrib),
        "Maghrib/Isha":         .init(enabled: \.notificationMaghrib, preMinutes: \.preNotificationMaghrib, nagging: \.naggingMaghrib),
        "Isha":          .init(enabled: \.notificationIsha,  preMinutes: \.preNotificationIsha,  nagging: \.naggingIsha),
        "Duhaa":         .init(enabled: \.notificationDuha, preMinutes: \.preNotificationDuha, nagging: \.naggingDuha),
        "Islamic Midnight": .init(enabled: \.notificationIslamicMidnight, preMinutes: \.preNotificationIslamicMidnight, nagging: \.naggingIslamicMidnight),
        "Last Third":    .init(enabled: \.notificationLastThird, preMinutes: \.preNotificationLastThird, nagging: \.naggingLastThird)
    ]

    /// What each prayer's name MEANS, for the optional English gloss in a notification body:
    /// "Time for Maghrib (sunset)". Abu turned the old version of this off because some notifications
    /// kept their previous wording; see `notificationContentSignature` for why that happened and what
    /// now prevents it.
    ///
    /// Lowercase on purpose - these are descriptions ("sunset"), not proper names, and they read as an
    /// aside to the prayer's own name rather than as a second title. Shurooq and Jumuah already carried
    /// a gloss before this setting existed, so they keep exactly the words they had.
    static let prayerEnglishMeanings: [String: String] = [
        "Fajr":             String(localized: "dawn"),
        "Shurooq":          String(localized: "end of Fajr"),
        "Dhuhr":            String(localized: "midday"),
        "Dhuhr/Asr":        String(localized: "midday and afternoon"),
        "Jumuah":           String(localized: "Friday"),
        "Asr":              String(localized: "afternoon"),
        "Maghrib":          String(localized: "sunset"),
        "Maghrib/Isha":     String(localized: "sunset and night"),
        "Isha":             String(localized: "night"),
        "Duhaa":            String(localized: "mid-morning"),
        "Islamic Midnight": String(localized: "midpoint of the night"),
        "Last Third":       String(localized: "last third of the night"),
    ]

    /// A short stamp of every setting that changes what a prayer notification SAYS, appended to each
    /// prayer identifier so a wording change forces a real replacement instead of leaving stale text
    /// behind. See the comment at the `id` construction in `makePrayerNotificationRequest`.
    ///
    /// Deliberately only the settings that affect the BODY. The prayer's time, its name and the day are
    /// already in the identifier, and the sound is not part of the text, so neither belongs here: a
    /// signature that moved for unrelated reasons would churn the whole schedule on every launch, which
    /// is exactly what the stable-identifier design was built to avoid.
    ///
    /// `~` as the separator because it cannot appear in a prayer name, so the prefix match in
    /// `ownedNotificationIDPrefixes` (which keys on "<name>-") is unaffected.
    static func notificationContentSignature(_ settings: Settings) -> String {
        var stamp = ""
        if settings.prayerNotificationEnglishNames { stamp += "e" }
        // Off is the stamp, so the default (on) keeps every identifier as it was.
        if !settings.prayerNotificationEndTimes { stamp += "n" }
        if settings.prayerNotificationEndTimes && settings.prayerNotificationIshaEndsAtFajr { stamp += "f" }
        if settings.travelingMode { stamp += "t" }
        // The clock the times are written on, when it is not the phone's own.
        if let clock = ClockFormat.Hours(rawValue: settings.clockHours), clock != .automatic { stamp += "h" + clock.rawValue }
        if !settings.clockShowsPeriod { stamp += "p" }
        // The interface language writes every body (Arabic since 2026-10-24): a switch has to rebuild the
        // queue. English adds nothing, so English schedules keep their identifiers.
        let language = AppLanguage.code.filter(\.isLetter).lowercased()
        if !language.hasPrefix("en") { stamp += "l" + language }
        // The transliteration marks are off ("Salah", not "Ṣalāh").
        if LatinMarks.hidden { stamp += "m" }
        return stamp.isEmpty ? "" : "~\(stamp)"
    }

    /// The identifier namespaces this scheduler OWNS and may prune: its prayer requests
    /// ("<name>-<minutes>-Y-M-D", one prefix per `notifTable` name), Hijri-event reminders and the
    /// clock-change heads-up ("Event-")
    /// and refresh nags ("RefreshReminder-"). Every other pending identifier belongs to another
    /// feature and must be left alone - the blanket "not in desiredIDs → stale" prune used to delete
    /// the Quran planner's daily reminder on every prayer reschedule (i.e. every launch), because the
    /// planner only re-adds it when its own settings change.
    private static let ownedNotificationIDPrefixes: [String] =
        notifTable.keys.map { "\($0)-" } + ["Event-", "RefreshReminder-", "FlightLanding-", iqamahNotificationPrefix]
    /// The iqamah reminders' requests (IqamahTimes.swift).
    static let iqamahNotificationPrefix = "Iqamah-"

    /// The Sunnah reminders' share of the pending budget, read straight from the defaults so every
    /// target that schedules prayers (the app, the watch, the extensions) sees the same count
    /// without compiling the reminders module. `SunnahReminderStore` writes this key.
    /// How far ahead at-time adhans are scheduled (days, today included), and how far ahead a Hijri
    /// event may be queued with them.
    static let adhanHorizonDays = 14
    /// The fewest requests the prayer scheduler keeps for itself, whatever the other reminders hold.
    static let minimumPrayerNotificationBudget = 20

    enum SunnahReminderBudget {
        static let defaultsKey = "sunnahReminders"
        /// The reader's own reminders and the dua/nudge switches (ReminderKinds.swift) live under
        /// these keys; counted here because the widget target compiles this file but not that one.
        static let customKey = "customReminders"
        static let extraKey = "extraReminders"
        /// Look-ahead days for the one-shot nudges, and the cap on queued dua notifications.
        static let nudgeDays = 3
        static let duaCap = 8

        private struct Config: Decodable { var enabled: Bool? }
        private struct CustomRow: Decodable { var enabled: Bool? }
        private struct Extra: Decodable {
            var duaEnabled: Bool?
            var lastReadEnabled: Bool?
            var streakEnabled: Bool?
            var hadithLastReadEnabled: Bool?
        }

        /// Pending slots the reader's own reminders, the dua notifications and the nudges can hold.
        static func extraCount(in defaults: UserDefaults = .standard) -> Int {
            var count = 0
            if let data = defaults.data(forKey: customKey),
               let rows = try? JSONDecoder().decode([CustomRow].self, from: data) {
                count += rows.filter { $0.enabled == true }.count
            }
            if let data = defaults.data(forKey: extraKey),
               let extra = try? JSONDecoder().decode(Extra.self, from: data) {
                if extra.duaEnabled == true { count += duaCap }
                if extra.lastReadEnabled == true { count += nudgeDays }
                if extra.streakEnabled == true { count += nudgeDays }
                if extra.hadithLastReadEnabled == true { count += nudgeDays }
            }
            return count
        }

        /// The last total decoded from the standard defaults, kept until either reminder store saves
        /// (`invalidateLiveCount`): a prayer pass used to decode three defaults blobs every time.
        /// Main-confined, like the pass and the stores.
        private static var liveEnabledCount: Int?

        static func invalidateLiveCount() {
            liveEnabledCount = nil
        }

        /// Every slot the Sunnah presets and the extra kinds together can hold.
        static func enabledCount(in defaults: UserDefaults = .standard) -> Int {
            let isStandard = defaults === UserDefaults.standard
            if isStandard, let liveEnabledCount { return liveEnabledCount }
            // The Quran Planner's daily reminder is one request for each weekday (PlannerReminder.swift).
            var count = extraCount(in: defaults) + (defaults.bool(forKey: "quranPlannerReminderEnabled") ? 7 : 0)
            if let data = defaults.data(forKey: defaultsKey),
               let decoded = try? JSONDecoder().decode([String: Config].self, from: data) {
                count += decoded.values.filter { $0.enabled == true }.count
            }
            if isStandard { liveEnabledCount = count }
            return count
        }
    }

    /// Pre‑computes the full list of minutes‑before offsets for a prayer.
    /// The distinct minutes-before offsets a prayer should fire at. Deduplicated: a prenotification of 15
    /// minutes and a nagging step at 15 minutes describe the same notification, and every offset consumes one
    /// slot of iOS's 64-request budget - a duplicate would silently cost a *later* prayer its adhan.
    ///
    /// `includeNags` is the per-prayer, per-day verdict from `nagCascadeIsAnswered`: a cascade whose
    /// question is already answered ("yes, I prayed it" - or tracking is paused) is never scheduled at
    /// all, instead of being scheduled and then cancelled.
    private func offsets(for prefs: NotifPrefs, before prayer: Prayer, includeNags: Bool = true) -> [Int] {
        var result: Set<Int> = []

        // Islamic Midnight can be in the list only as the Isha deadline (`prayersIncludingNaggedTimes`),
        // not as a time the user asked to see. Then it carries its cascade and nothing else: its own
        // alert is on by default, and "Time for Islamic Midnight" arrived for a time never switched on.
        let announces = self[keyPath: prefs.enabled]
            && (prayer.nameTransliteration != "Islamic Midnight" || showIslamicMidnight)
        if announces { result.insert(0) }

        let minutes = self[keyPath: prefs.preMinutes]
        if announces, minutes > 0, !arePreNotificationsPaused(at: prayer.time.addingTimeInterval(-Double(minutes) * 60)) {
            result.insert(minutes)
        }

        if includeNags && naggingMode && self[keyPath: prefs.nagging] {
            // A paused nag is left out here rather than built and dropped, so a pause frees its
            // slots for the days further out instead of spending them on silence.
            result.formUnion(naggingCascade(forCascadeBefore: prayer.nameTransliteration)
                .filter { !isNaggingPaused(at: prayer.time.addingTimeInterval(-Double($0) * 60)) })
        }
        // "Pause All" for today holds back every one of them, the adhan too (`pauseForToday`).
        return result
            .filter { minutes in
                minutes == 0 ? !isAdhanPaused(prayer.nameTransliteration, at: prayer.time)
                    : !areNotificationsPaused(at: prayer.time.addingTimeInterval(-Double(minutes) * 60))
            }
            .sorted(by: >)
    }

    /// True when the nag cascade leading up to `prayer` on `day` already has its answer, so scheduling
    /// it would only nag about a prayer that is already recorded - prayed on time, prayed late, or
    /// missed: any mark is an answer. The cascade before a prayer asks about the PREVIOUS trackable
    /// prayer of that day; the cascade before the day's first (Fajr) asks about the night prayer begun
    /// the previous civil day (Isha). Menses pause silences every cascade.
    private func nagCascadeIsAnswered(for prayer: Prayer, in dayList: [Prayer], on day: Date) -> Bool {
        if isTrackerExempt(on: day) || isTrackerExempt(on: Date()) { return true }

        if let previous = dayList
            .filter({ $0.time < prayer.time
                && $0.nameTransliteration != prayer.nameTransliteration
                && Self.trackablePrayerNames.contains($0.nameTransliteration) })
            .max(by: { $0.time < $1.time }) {
            return isPrayerMarked(previous.nameTransliteration, on: day)
        }

        guard let previousDay = Calendar.current.date(byAdding: .day, value: -1, to: day) else { return false }
        return isPrayerMarked("Isha", on: previousDay)
    }

    /// The reminder cascade leading up to a prayer: 30, 15, 10, 5 minutes before, by default.
    ///
    /// A *set*, because the arithmetic overlaps for some starting values - a start of 20 walks down to 5, and
    /// the trailing `[10, 5]` re-adds 5. Duplicates each claimed a notification slot while resolving to the
    /// same identifier, so the second silently replaced the first and the budget was spent for nothing.
    ///
    /// Static and pure so the settings screen can describe the exact schedule it is about to build
    /// (`naggingScheduleLine`'s "30, 15, 10 and 5 minutes before") instead of a paraphrase that drifts.
    static func naggingCascade(start: Int, interval: Int, lastCalls: NaggingLastCalls) -> Set<Int> {
        guard start > 0 else { return [] }
        let step = effectiveNaggingInterval(interval, forStart: start)
        var m = start
        var out: Set<Int> = []
        while m > step { out.insert(m); m -= step }
        if m >= 5 { out.insert(m) }
        out.formUnion(lastCalls.minutes.filter { $0 < start })
        return out
    }

    /// The interval a cascade really walks at. iOS holds 64 pending notifications for the whole app
    /// and six deadlines share them with the adhans, so one cascade never takes more than
    /// `naggingMaxStepsPerCascade` steps: a two-hour lead at five-minute spacing would be 24 requests
    /// per prayer and would push tomorrow's adhans out of the queue. The settings screen offers only
    /// the intervals that fit the chosen lead (`naggingIntervalChoices`); this clamp is for a value
    /// that arrives some other way (a synced watch, an older build, a per-deadline lead).
    static func effectiveNaggingInterval(_ interval: Int, forStart start: Int) -> Int {
        let wanted = max(5, interval)
        return naggingIntervalOptions.first { $0 >= wanted && start / $0 <= naggingMaxStepsPerCascade }
            ?? naggingIntervalOptions.last ?? 30
    }

    static let naggingMaxStepsPerCascade = 8
    static let naggingIntervalOptions = [5, 10, 15, 20, 30]
    static let naggingStartOptions = [10, 15, 20, 30, 45, 60, 90, 120]
    static let naggingFollowUpOptions = [0, 10, 15, 20, 30, 45, 60]

    /// The intervals the picker may offer for a lead time: every one whose walk fits the step cap.
    static func naggingIntervalChoices(forStart start: Int) -> [Int] {
        naggingIntervalOptions.filter { start / $0 <= naggingMaxStepsPerCascade }
    }

    var naggingLastCalls: NaggingLastCalls {
        get { NaggingLastCalls(rawValue: naggingLastCallsRaw) ?? .both }
        set { naggingLastCallsRaw = newValue.rawValue }
    }

    /// The deadline a cascade belongs to, by the name of the time it runs down to. The ids are
    /// `NaggingDeadline.id` (SettingsAdhanView.swift); the combined traveling rows share their
    /// parent's, the same way `notifTable` shares the parent's switches.
    static func nagDeadlineID(forCascadeBefore name: String) -> String? {
        switch name {
        case "Shurooq": return "shurooq"
        case "Asr": return "asr"
        case "Maghrib", "Maghrib/Isha": return "maghrib"
        case "Isha": return "isha"
        case "Islamic Midnight": return "midnight"
        case "Fajr": return "fajr"
        default: return nil
        }
    }

    /// Decoded `naggingDeadlineStartsData`, keyed on the bytes it was decoded from rather than
    /// cleared by a didSet: a watch sync writes the defaults key raw, past every didSet.
    private static var naggingDeadlineStartsCache: (data: Data, starts: [String: Int])?

    private var naggingDeadlineStarts: [String: Int] {
        let data = naggingDeadlineStartsData
        if let cached = Self.naggingDeadlineStartsCache, cached.data == data { return cached.starts }
        let decoded = (try? JSONDecoder().decode([String: Int].self, from: data)) ?? [:]
        Self.naggingDeadlineStartsCache = (data, decoded)
        return decoded
    }

    /// How many minutes ahead of its deadline a cascade starts: the deadline's own lead when
    /// "Different for Each Prayer" is on and one is stored, else the shared one.
    func naggingStart(forDeadline id: String?) -> Int {
        guard naggingPerDeadlineStart, let id, let own = naggingDeadlineStarts[id], own > 0 else {
            return naggingStartOffset
        }
        return own
    }

    func setNaggingStart(_ minutes: Int, forDeadline id: String) {
        var starts = naggingDeadlineStarts
        starts[id] = minutes
        naggingDeadlineStartsData = (try? JSONEncoder().encode(starts)) ?? Data()
    }

    /// The minutes-before a cascade fires at, for the time named `name`.
    func naggingCascade(forCascadeBefore name: String) -> Set<Int> {
        Self.naggingCascade(
            start: naggingStart(forDeadline: Self.nagDeadlineID(forCascadeBefore: name)),
            interval: naggingInterval,
            lastCalls: naggingLastCalls
        )
    }

    // MARK: Nagging: pause

    /// True while `date` falls inside a pause. Only the "Did you pray?" reminders read this: the
    /// adhans and the plain pre-notifications keep their times through a pause.
    func isNaggingPaused(at date: Date) -> Bool {
        naggingPausedUntil > 0 && date.timeIntervalSince1970 < naggingPausedUntil
    }

    /// The moment the current pause ends, or nil when nothing is paused (or the pause has run out).
    var naggingPauseEnd: Date? {
        guard naggingPausedUntil > Date().timeIntervalSince1970 else { return nil }
        return Date(timeIntervalSince1970: naggingPausedUntil)
    }

    func pauseNagging(forHours hours: Int) {
        naggingPausedUntil = Date().addingTimeInterval(Double(hours) * 3600).timeIntervalSince1970
    }

    func resumeNagging() {
        naggingPausedUntil = 0
    }

    // MARK: Pausing for today

    /// What "Pause for Today" can quiet (Abu, 2026-12-14: "pause nagging (if on), pause pre
    /// notifications, pause all notifications for the day"): the nags, the reminders before a
    /// prayer, or every prayer notification (the adhans too).
    enum NotificationPause: String, CaseIterable {
        case nagging, preNotifications, all
    }

    /// Kept beside `naggingPausedUntil`, in the same store, but not as `@Setting`s: a pause is a moment
    /// on this phone, never synced, and these two publish through the nagging pause's slice.
    private static let preNotificationsPausedUntilKey = "preNotificationsPausedUntil"
    private static let notificationsPausedUntilKey = "notificationsPausedUntil"

    var preNotificationsPausedUntil: Double {
        get { UserDefaults.standard.double(forKey: Self.preNotificationsPausedUntilKey) }
        set { writePause(newValue, key: Self.preNotificationsPausedUntilKey) }
    }

    var notificationsPausedUntil: Double {
        get { UserDefaults.standard.double(forKey: Self.notificationsPausedUntilKey) }
        set { writePause(newValue, key: Self.notificationsPausedUntilKey) }
    }

    private func writePause(_ value: Double, key: String) {
        guard UserDefaults.standard.double(forKey: key) != value else { return }
        settingWillChange("naggingPausedUntil")
        UserDefaults.standard.set(value, forKey: key)
        fetchPrayerTimesDebounced(notification: true)
    }

    /// True while every prayer notification is held back at `date`.
    func areNotificationsPaused(at date: Date) -> Bool {
        notificationsPausedUntil > 0 && date.timeIntervalSince1970 < notificationsPausedUntil
    }

    /// True while `prayer`'s own adhan, sounding at `date`, is held back. The pause ends at a Fajr, and that
    /// Fajr always sounds: its minute moves when the person travels or changes how the times are worked out,
    /// and one that came a minute before the stored end was silent with nothing to say so (2026-12-19).
    func isAdhanPaused(_ prayer: String, at date: Date) -> Bool {
        guard areNotificationsPaused(at: date) else { return false }
        return !(prayer == "Fajr" && notificationsPausedUntil - date.timeIntervalSince1970 < 90 * 60)
    }

    /// True while the reminders before a prayer are held back at `date` (pausing all holds them too).
    func arePreNotificationsPaused(at date: Date) -> Bool {
        areNotificationsPaused(at: date)
            || (preNotificationsPausedUntil > 0 && date.timeIntervalSince1970 < preNotificationsPausedUntil)
    }

    /// When a pause of `kind` ends, or nil when it is not paused now.
    func pauseEnd(_ kind: NotificationPause) -> Date? {
        let until: Double
        switch kind {
        case .nagging: until = naggingPausedUntil
        case .preNotifications: until = preNotificationsPausedUntil
        case .all: until = notificationsPausedUntil
        }
        guard until > Date().timeIntervalSince1970 else { return nil }
        return Date(timeIntervalSince1970: until)
    }

    /// The pauses running now, the widest first: all, then the pre-notifications, then the nags.
    var activePauses: [NotificationPause] {
        [.all, .preNotifications, .nagging].filter { pauseEnd($0) != nil }
    }

    /// Where "today" ends for a pause: the Fajr of the next day on the calendar. Taken in the evening it
    /// runs through the night's reminders about Isha to tomorrow's Fajr; taken after midnight it
    /// covers the day ahead rather than ending at the dawn a few hours away.
    func endOfTodayForPause(from now: Date = Date()) -> Date {
        Self.endOfTodayForPause(from: now) { day in
            self.getPrayerTimes(for: day, fullPrayers: true)?.first { $0.nameTransliteration == "Fajr" }?.time
        }
    }

    /// By the calendar's day and not by how far off the Fajr is: until 2026-12-19 a Fajr less than six
    /// hours away was passed over for the next one, so "Pause for Today" at 11 PM before a 4:30 Fajr kept
    /// the whole of tomorrow silent.
    static func endOfTodayForPause(from now: Date, calendar: Calendar = .current, fajrOn: (Date) -> Date?) -> Date {
        for offset in 1...2 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: now), let fajr = fajrOn(day), fajr > now
            else { continue }
            return fajr
        }
        return calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now.addingTimeInterval(86_400)
    }

    func pauseForToday(_ kind: NotificationPause) {
        let until = endOfTodayForPause().timeIntervalSince1970
        switch kind {
        case .nagging: naggingPausedUntil = until
        case .preNotifications: preNotificationsPausedUntil = until
        case .all: notificationsPausedUntil = until
        }
    }

    func resumePause(_ kind: NotificationPause) {
        switch kind {
        case .nagging: resumeNagging()
        case .preNotifications: preNotificationsPausedUntil = 0
        case .all: notificationsPausedUntil = 0
        }
    }

    func resumeAllPauses() {
        NotificationPause.allCases.forEach(resumePause)
    }

    /// True when a prayer reminder before the time is switched on for any prayer, so "Pause
    /// Pre-Notifications" has something to pause.
    var hasPreNotifications: Bool {
        Self.notifTable.values.contains { self[keyPath: $0.enabled] && self[keyPath: $0.preMinutes] > 0 }
    }

    // MARK: Nagging: the last call's verse

    /// The verses the last call may carry ("Add a Verse to the Last Call"). Saheeh International, word
    /// for word as quran.qpk ships them (checked against the pack, 2026-09-20). 2:238, 20:14 and 2:45
    /// are whole ayahs; 4:103 and 29:45 are one complete sentence of theirs, cited as such.
    static let nagAyat: [(text: String, reference: String)] = [
        ("Indeed, prayer has been decreed upon the believers a decree of specified times.", "Quran 4:103"),
        ("Maintain with care the [obligatory] prayers and [in particular] the middle prayer and stand before Allah, devoutly obedient.", "Quran 2:238"),
        ("Indeed, I am Allah. There is no deity except Me, so worship Me and establish prayer for My remembrance.", "Quran 20:14"),
        ("And seek help through patience and prayer, and indeed, it is difficult except for the humbly submissive [to Allah]", "Quran 2:45"),
        ("Indeed, prayer prohibits immorality and wrongdoing, and the remembrance of Allah is greater.", "Quran 29:45"),
    ]

    /// Walks the list by day and by time of day, so neither a day's prayers nor one prayer's week
    /// keeps repeating the same verse.
    private static func nagAyah(for prayerTime: Date) -> (text: String, reference: String) {
        let calendar = Calendar(identifier: .gregorian)
        let day = calendar.ordinality(of: .day, in: .era, for: prayerTime) ?? 0
        let hour = calendar.component(.hour, from: prayerTime)
        return nagAyat[abs(day &+ hour / 4) % nagAyat.count]
    }

    private func makeRefreshNagRequest(
        inDays offset: Int = 2,
        hour: Int = 12,
        minute: Int = 0
    ) -> (spec: PendingNotificationSpec, date: Date)? {
        guard let day = Calendar.current.date(byAdding: .day, value: offset, to: Date()) else { return nil }

        var comps = Calendar.current.dateComponents([.year, .month, .day], from: day)
        comps.hour = hour
        comps.minute = minute

        guard let date = Calendar.current.date(from: comps), date > Date() else { return nil }

        // Pinned to the scheduling zone + stamped with its intended instant, same as the prayer requests.
        comps.timeZone = Calendar.current.timeZone

        // Unique per-day id so we don’t collide across days
        let id = String(format: "RefreshReminder-%04d-%02d-%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
        let spec = PendingNotificationSpec(
            identifier: id,
            body: String(localized: "Please open the app to refresh today’s prayer times and notifications."),
            soundFile: nil,
            categoryIdentifier: nil,
            intendedFireDate: date,
            trigger: comps
        )
        return (spec, date)
    }


    /// Collects the wanted notifications on main and schedules them from `notificationBuildQueue`;
    /// `completion` runs on main after the requests are added.
    func schedulePrayerTimeNotifications(completion: (() -> Void)? = nil) {
        #if DEBUG
        let passStarted = Date()
        var passCollected = passStarted
        defer {
            if RenderCounter.enabled {
                let ms = { (a: Date, b: Date) in Int(b.timeIntervalSince(a) * 1000) }
                NSLog("SCHEDULE PASS main %d ms (collect %d, cap %d)",
                      ms(passStarted, Date()), ms(passStarted, passCollected), ms(passCollected, Date()))
            }
        }
        #endif
        #if os(watchOS)
        // Activation still pending: standalone-vs-companion is UNKNOWN. Scheduling would double-alert a
        // paired user; wiping would strand a truly standalone watch that suspends before activation.
        // Do neither - `activationDidCompleteWith` reschedules as soon as the answer exists.
        guard watchNotificationOwnershipResolved else {
            completion?()
            return
        }
        guard shouldScheduleNotificationsLocally else {
            // A companion iPhone now owns notifications - clear anything this Watch scheduled while it was
            // standalone so the two devices can't double-alert for the same prayer.
            _ = Self.nextNotificationPassGeneration()
            UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
            completion?()
            return
        }
        #endif
        #if os(iOS)
        // The adhan's notification cuts are rendered on the device. If the selected adhan's aren't there
        // yet (first launch, a new recording, a re-render), this pass goes out with the system sound and
        // the store runs it again the moment the cuts exist - the app never blocks on the render.
        AdhanClipStore.ensureClips(for: adhanNotificationSound) { [weak self] rendered in
            if rendered { self?.scheduleNotifications(deferred: true) }
        }
        #endif
        #if os(iOS) || os(watchOS)
        #if DEBUG
        let plansAnyway = ProcessInfo.processInfo.arguments.contains("-dumpNotifications")
        #else
        let plansAnyway = false
        #endif
        guard notificationsEnabled || plansAnyway else {
            // Allow Notifications is off (`notificationsEnabledDidChange`): nothing is built, and the queue
            // is cleared here too, so a pass raised while it is off (a location fix, a settings change, a
            // launch) can never bring an alert back.
            logger.debug("Prayer schedule skipped: Allow Notifications is off")
            _ = Self.nextNotificationPassGeneration()
            UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
            Self.noteSimulatorScheduleBuilt()
            completion?()
            return
        }
        if Self.notificationsDeliverable == nil, !plansAnyway {
            // No authorization check has run yet this launch: a traveling flip at launch schedules
            // before the Adhan tab asks, and built 61 requests that all failed with permission denied
            // (Quality Guide P14, caught by the final sweep). Read the status without prompting, then
            // come back through the gate below.
            UNUserNotificationCenter.current().getNotificationSettings { [weak self] notificationSettings in
                let status = notificationSettings.authorizationStatus
                DispatchQueue.main.async {
                    guard let self else { completion?(); return }
                    if Self.notificationsDeliverable == nil {
                        #if os(iOS)
                        let allowed = status == .authorized || status == .provisional || status == .ephemeral
                        #else
                        let allowed = status == .authorized || status == .provisional
                        #endif
                        // Allowed again since the last launch: this pass builds the prayers' alerts,
                        // and the other reminders are told to come back too (2026-12-25).
                        if Self.noteNotificationsDeliverable(allowed) {
                            NotificationCenter.default.post(name: Self.notificationsEnabledDidChangeNotification, object: nil)
                        }
                    }
                    self.schedulePrayerTimeNotifications(completion: completion)
                }
            }
            return
        }
        if Self.notificationsDeliverable == false, !plansAnyway {
            logger.debug("Prayer schedule skipped: notifications are not authorized")
            Self.noteSimulatorScheduleBuilt()
            completion?()
            return
        }
        logger.debug("Scheduling prayer time notifications")
        let center = UNUserNotificationCenter.current()
        #if os(iOS)
        // The lock-screen buttons name each prayer in the user's own spelling (see
        // `prayerNotificationCategories`), so the categories go out with every pass: a rename or a
        // traveling flip changes the titles.
        center.setNotificationCategories(prayerNotificationCategories())
        #endif

        // iOS keeps at most 64 pending notifications and silently drops the rest. The app can build far
        // more than that (multiple prayers × offsets × days × nags + events), which is why adhan /
        // notification sounds previously "didn't always work" - later prayers got dropped. Collect every
        // candidate, then add them in priority order under a safe cap so the at-time adhan always survives.
        var maxPending = 60
        #if os(iOS)
        // Every enabled Sunnah reminder is a repeating request of its own (`SunnahReminderStore`,
        // outside this scheduler's prune prefixes); it comes out of this budget so the whole queue
        // stays under iOS's 64.
        maxPending -= SunnahReminderBudget.enabledCount()
        #endif
        // A floor for the prayers themselves: enough Sunnah presets, duas, nudges and custom reminders
        // (the custom ones are uncapped) took this to zero or below, nothing was added, and the prune
        // then deleted every pending adhan (Quality Guide P2, decision D4).
        maxPending = max(Self.minimumPrayerNotificationBudget, maxPending)

        var adhanRequests: [(spec: PendingNotificationSpec, date: Date)] = []
        var reminderRequests: [(spec: PendingNotificationSpec, date: Date)] = []
        // Days past the near window, collected separately so they can only ever spend LEFTOVER budget:
        // the near window's reminders and nag cascades always win over a day-10 adhan, but a day-10 adhan
        // beats an empty slot. This is what keeps notifications alive for a user who doesn't open the app
        // (and whose background refresh iOS never grants, e.g. after a force-quit) for a week or more -
        // the schedule used to go silent after 4 days.
        var extendedAdhanRequests: [(spec: PendingNotificationSpec, date: Date)] = []
        var extendedReminderRequests: [(spec: PendingNotificationSpec, date: Date)] = []
        // A flight's prayers that came in minutes ago by its newest times (`makeOverdueFlightRequest`).
        var overdueFlightSpecs: [PendingNotificationSpec] = []

        // Prayer notifications need a resolved location + computed prayer times. Hijri-event reminders and
        // refresh nags below do NOT, so they're collected regardless of location - date notifications work
        // even before (or without) a location fix, instead of being silently skipped by an early return.
        let hasPrayers = currentLocation?.city != nil && prayers != nil
        // The city as the notification text shows it (`Location.displayCity`): it is only ever read
        // into the bodies below.
        if let city = currentLocation?.displayCity, let prayerObj = prayers {
            // A flight changes whose times are announced (FlightMode.swift): its own prayers in
            // the air, the departure city's only up to takeoff, the arrival city's from landing.
            #if os(iOS)
            let flight = Self.isAppProcess ? FlightMode.shared.currentTimeline() : nil
            let arrivalPlace = flight?.plan.destination
            let arrivalLocation = arrivalPlace.map {
                Location(city: $0.spokenCity, latitude: $0.latitude, longitude: $0.longitude)
            }
            /// The prayers taken from the arrival city's list, which name that city on that city's clock.
            var arrivalPrayerIDs: Set<UUID> = []
            func journeyList(_ own: [Prayer], for date: Date) -> [Prayer] {
                guard let flight else { return own }
                var list = own.filter { flight.keepsOriginPrayer(named: $0.nameTransliteration, at: $0.time) }
                if let arrivalLocation, let there = getPrayerTimes(for: date, at: arrivalLocation) {
                    let landed = there.filter { flight.keepsDestinationPrayer(named: $0.nameTransliteration, at: $0.time) }
                    landed.forEach { arrivalPrayerIDs.insert($0.id) }
                    list = (list + landed).sorted { $0.time < $1.time }
                }
                return list
            }
            #else
            func journeyList(_ own: [Prayer], for date: Date) -> [Prayer] { own }
            #endif

            func collectPrayer(_ prayer: Prayer, _ minutes: Int?, extended: Bool = false) {
                #if os(iOS)
                let atArrival = arrivalPrayerIDs.contains(prayer.id)
                let built = makePrayerNotificationRequest(
                    for: prayer, preNotificationTime: minutes,
                    city: atArrival ? (arrivalLocation?.displayCity ?? city) : city,
                    timeZone: atArrival ? arrivalPlace?.timeZone : nil)
                #else
                let built = makePrayerNotificationRequest(for: prayer, preNotificationTime: minutes, city: city)
                #endif
                guard let built else { return }
                if built.isAdhan {
                    extended ? extendedAdhanRequests.append((built.spec, built.date))
                             : adhanRequests.append((built.spec, built.date))
                } else {
                    extended ? extendedReminderRequests.append((built.spec, built.date))
                             : reminderRequests.append((built.spec, built.date))
                }
            }

            let todayList = journeyList(prayersIncludingNaggedTimes(prayerObj.prayers, for: prayerObj.day), for: prayerObj.day)
            for prayer in todayList {
                guard let prefs = Self.notifTable[prayer.nameTransliteration] else { continue }
                let includeNags = !nagCascadeIsAnswered(for: prayer, in: todayList, on: prayerObj.day)
                for minutes in offsets(for: prefs, before: prayer, includeNags: includeNags) {
                    collectPrayer(prayer, minutes == 0 ? nil : minutes)
                }
                if let followUp = makeNagFollowUpRequest(for: prayer, in: todayList, on: prayerObj.day, city: city) {
                    reminderRequests.append(followUp)
                }
            }
            #if os(iOS)
            // The mosque's iqamahs (IqamahTimes.swift), never those of the city a flight is going to.
            reminderRequests += makeIqamahRequests(for: todayList.filter { !arrivalPrayerIDs.contains($0.id) })
            #endif

            // Traveling Mode came on between a pair: the second prayer still announces itself, this
            // once, at its own time and under its own switch (see `travelingGapPrayer`). An at-time
            // adhan like any other, so it sits in tier 1 and its id ("Asr-0-...") is one the prune owns.
            if let found = travelingGapPrayer(),
               journeyList([found.gap], for: prayerObj.day).contains(where: { $0.id == found.gap.id }),
               let prefs = Self.notifTable[found.gap.nameTransliteration], self[keyPath: prefs.enabled],
               !isAdhanPaused(found.gap.nameTransliteration, at: found.gap.time) {
                let note = String(localized: "2 rakahs; after this it arrives with \(found.first.displayName)")
                if let built = makePrayerNotificationRequest(for: found.gap, preNotificationTime: nil, city: city, note: note) {
                    adhanRequests.append((built.spec, built.date))
                }
            }

            // The flight's own prayers: one notification each, at the minute the sun reaches the
            // angle for the aircraft, under that prayer's own switch. Never paired, even in Traveling
            // Mode: in the air it is each prayer's own time that the traveler is waiting to know.
            #if os(iOS)
            if let flight {
                for event in flight.inFlight {
                    guard let prefs = Self.notifTable[event.kind.name], self[keyPath: prefs.enabled],
                          !isAdhanPaused(event.kind.name, at: event.time) else { continue }
                    let notice = FlightNotice(
                        destination: flight.plan.destination?.spokenCity.cityDisplay,
                        isEstimate: flight.isEstimate(event),
                        // Fajr's notification says when it ends: the flight's own sunrise.
                        endsAt: event.kind == .fajr
                            ? flight.events.first(where: { $0.kind == .sunrise && $0.time > event.time })?.time : nil)
                    let prayer = flightPrayer(for: event)
                    if let built = makePrayerNotificationRequest(for: prayer, preNotificationTime: nil, city: city, flight: notice) {
                        adhanRequests.append((built.spec, built.date))
                    } else if let late = makeOverdueFlightRequest(for: prayer, city: city, notice: notice) {
                        overdueFlightSpecs.append(late)
                    }
                    // The reminder before it, as on the ground: there is more to do before a prayer in
                    // a cabin, not less.
                    let minutes = self[keyPath: prefs.preMinutes]
                    let remindsAt = event.time.addingTimeInterval(-Double(minutes) * 60)
                    if minutes > 0, !arePreNotificationsPaused(at: remindsAt), !areNotificationsPaused(at: remindsAt),
                       let built = makePrayerNotificationRequest(for: prayer, preNotificationTime: minutes, city: city, flight: notice) {
                        reminderRequests.append((built.spec, built.date))
                    }
                }
                if let landing = makeFlightLandingRequest(for: flight) { adhanRequests.append(landing) }
            }
            #endif

            // The near window keeps its full fidelity (pre-reminders + nag cascades); nagging mode stays
            // at 1 day because its cascades are budget-hungry and go stale as tracker answers land.
            let futureDays = naggingMode ? 1 : 3
            // Beyond it, collect at-time notifications out to two weeks. Times that far ahead are still
            // exact - they're computed locally per date for the stored location - and any location change
            // reschedules everything anyway. No cascades out there: a cascade's premise (yesterday's
            // tracker answer) is unknowable that far ahead.
            let extendedHorizonDays = Self.adhanHorizonDays - 1
            // Yesterday's list first. Its tail belongs to this morning: the Islamic Midnight and Last
            // Third of the night that began yesterday evening, a summer Isha past 00:00 in the north,
            // and the nags leading up to them. A pass run after midnight (the app opened for qiyam)
            // never collected them, so the prune below deleted every one that was still to come.
            // What has already passed drops out in `makePrayerNotificationRequest`.
            for dayOffset in [-1] + Array(1...extendedHorizonDays) {
                let extended = dayOffset > futureDays
                let date = Calendar.current.date(byAdding: .day, value: dayOffset, to: prayerObj.day) ?? Date()
                guard let list = getPrayerTimes(for: date) else { continue }
                let dayList = journeyList(prayersIncludingNaggedTimes(list, for: date), for: date)
                for prayer in dayList {
                    guard let prefs = Self.notifTable[prayer.nameTransliteration] else { continue }
                    let includeNags = !extended && !nagCascadeIsAnswered(for: prayer, in: dayList, on: date)
                    for minutes in offsets(for: prefs, before: prayer, includeNags: includeNags) {
                        collectPrayer(prayer, minutes == 0 ? nil : minutes, extended: extended)
                    }
                    // Near window only, like the cascades: a follow-up's premise (the prayer is
                    // still unmarked) cannot be known days ahead.
                    if !extended, let followUp = makeNagFollowUpRequest(for: prayer, in: dayList, on: date, city: city) {
                        reminderRequests.append(followUp)
                    }
                }
                #if os(iOS)
                let iqamahs = makeIqamahRequests(for: dayList.filter { !arrivalPrayerIDs.contains($0.id) })
                if extended { extendedReminderRequests += iqamahs } else { reminderRequests += iqamahs }
                #endif
            }
        }

        var eventRequests: [(spec: PendingNotificationSpec, date: Date)] = []
        if dateNotifications {
            for event in specialEvents {
                if let built = makeEventNotificationRequest(for: event) { eventRequests.append(built) }
                // The day-before heads-up (on by default): "Ramadan begins tomorrow evening" beats
                // finding out at suhoor time. The hand-written "Day Before Ashura" table row already
                // IS a day-before reminder, so it never gets one of its own.
                if dateNotificationsDayBefore, !event.0.hasPrefix("Day Before"),
                   let built = makeEventNotificationRequest(for: event, dayBefore: true) {
                    eventRequests.append(built)
                }
            }
            // Only the events inside the adhan horizon: all 23 requests sat in tier 3 ahead of every
            // near reminder and extended adhan, months early, and on defaults took 46 slots, ending
            // adhan coverage around day 6 instead of 14 (with nagging on, after tomorrow). Each pass
            // reaches further, so an event is scheduled two weeks ahead of it (D4).
            let horizonEnd = Calendar.current.date(byAdding: .day, value: Self.adhanHorizonDays + 1,
                                                   to: Calendar.current.startOfDay(for: Date())) ?? .distantFuture
            eventRequests.removeAll { $0.date > horizonEnd }
        }
        // The evening before the clocks change, while any prayer notification is on: tier 3 with the
        // day-before Islamic date reminders it is modelled on. Needs no location, like them.
        if let built = makeClockChangeNotificationRequest() { eventRequests.append(built) }
        #if os(iOS)
        // The fasts someone asked to be reminded of (FastingReminders.swift), off until asked for.
        eventRequests += makeFastingReminderRequests(horizonDays: Self.adhanHorizonDays)
        #endif

        var nagRequests: [(spec: PendingNotificationSpec, date: Date)] = []
        if naggingMode, let built = makeRefreshNagRequest(inDays: 1) { nagRequests.append(built) }
        // Asked of somebody who has prayer or Islamic date alerts to keep going, not of one who has them all off.
        if dateNotifications || Self.notifTable.values.contains(where: { self[keyPath: $0.enabled] }) {
            if let built = makeRefreshNagRequest(inDays: 2) { nagRequests.append(built) }
            if let built = makeRefreshNagRequest(inDays: 3) { nagRequests.append(built) }
        }
        #if DEBUG
        passCollected = Date()
        #endif

        // Add in priority order, soonest-first within each tier, capped under iOS's 64 limit:
        //   1. near-window at-time adhan (the actual sound) - must never be dropped
        //   2. refresh nags - keep the rolling schedule alive so future days get rescheduled
        //   3. special-event reminders
        //   4. near-window pre-/nagging reminders
        //   5. extended-window at-time adhans - fill leftover budget out to the horizon
        //   6. end-of-coverage nags (slots reserved in 5) - "open the app" lands right before the
        //      schedule would actually run dry, not while adhans are still flowing
        //   7. extended-window pre-reminders - whatever is left
        var finalSpecs: [PendingNotificationSpec] = []
        var latestAdhanFireDate: Date?
        func appendCapped(
            _ items: [(spec: PendingNotificationSpec, date: Date)],
            reserving reserve: Int = 0,
            trackAdhanCoverage: Bool = false
        ) {
            for item in items.sorted(by: { $0.date < $1.date }) where finalSpecs.count < maxPending - reserve {
                finalSpecs.append(item.spec)
                if trackAdhanCoverage {
                    latestAdhanFireDate = max(latestAdhanFireDate ?? .distantPast, item.date)
                }
            }
        }
        appendCapped(adhanRequests, trackAdhanCoverage: true)
        appendCapped(nagRequests)
        appendCapped(eventRequests)
        appendCapped(reminderRequests)
        appendCapped(extendedAdhanRequests, reserving: 2, trackAdhanCoverage: true)

        // The fixed +2/+3 nags above cover the "background refresh is dead AND the app stays closed"
        // case early; these two cover the schedule's true horizon. Only when coverage actually extends
        // past the fixed nags - otherwise the ids collide and the slot is wasted.
        if let latest = latestAdhanFireDate {
            let cal = Calendar.current
            let endOffset = cal.dateComponents(
                [.day],
                from: cal.startOfDay(for: Date()),
                to: cal.startOfDay(for: latest)
            ).day ?? 0
            if endOffset > 3 {
                var endNags: [(spec: PendingNotificationSpec, date: Date)] = []
                for offset in [endOffset - 1, endOffset] where offset > 3 {
                    if let built = makeRefreshNagRequest(inDays: offset) { endNags.append(built) }
                }
                appendCapped(endNags)
            }
        }
        appendCapped(extendedReminderRequests)

        // Two prayers of consecutive days can fall on one date and so on one identifier (Islamic
        // Midnight at 00:00:30 one night and 23:59:30 the next, a Middle of the Night Isha, a large
        // offset), and the second add replaced the first: that night's notification was lost (Quality
        // Guide P5). The later-firing one takes a stable "#2" AFTER everything the parsers read
        // (name and minutes lead the id; `cancelPendingNags` accepts the form).
        var byID: [String: [Int]] = [:]
        for (index, spec) in finalSpecs.enumerated() { byID[spec.identifier, default: []].append(index) }
        for indices in byID.values where indices.count > 1 {
            let ordered = indices.sorted { finalSpecs[$0].intendedFireDate < finalSpecs[$1].intendedFireDate }
            for (rank, index) in ordered.enumerated() where rank > 0 {
                finalSpecs[index].identifier += "#\(rank + 1)"
            }
        }

        #if DEBUG
        logger.debug("Prayer schedule: \(finalSpecs.count)/\(maxPending) requests, adhan coverage through \(latestAdhanFireDate.map { $0.formatted() } ?? "none")")
        // "-dumpNotifications" also prints the PLAN: every request this pass is about to hand to iOS,
        // with its sound. The pending dump below only shows what iOS accepted, which is nothing on
        // a simulator whose notification permission is denied (and `simctl privacy` cannot grant
        // it), so the plan is the only way to check the nag cascade's arithmetic there.
        if ProcessInfo.processInfo.arguments.contains("-dumpNotifications") {
            NSLog("PLANNEDNOTIFS count=%d of %d", finalSpecs.count, maxPending)
            for spec in finalSpecs {
                NSLog("PLANNEDNOTIF %@ | %@ | %@ | %@", spec.identifier, spec.soundFile ?? "system sound",
                      spec.categoryIdentifier ?? "-", spec.body.replacingOccurrences(of: "\n", with: " // "))
            }
        }
        #endif

        // Incremental refresh instead of wiping everything first: adding a request with an existing
        // identifier replaces it in place, so unchanged notifications are never torn down - no brief
        // window with zero pending, less churn, faster, and the system keeps the already-scheduled fire
        // times steady.
        //
        // An identifier is stable for a given (prayer, offset, day) AND wording: the trailing content
        // signature moves when a body-affecting setting changes, which is deliberate. That is what makes
        // a wording change reach notifications this pass does not re-add - their old ids are no longer
        // desired, so the prune below removes them. Without it, flipping the English-meanings switch
        // left days of already-scheduled notifications reading the old way (Abu's report, and the reason
        // he had turned that feature off).
        // Afterwards, prune only the now-stale ones (past days,
        // prayers turned off, items pushed out by the cap).
        // The rest runs off main: building the request objects, the up-to-60 `center.add` XPC calls and
        // the prune. `UNUserNotificationCenter` is safe to call from any thread; the specs are values;
        // nothing below reads Settings. A pass started after this one supersedes it (generation check),
        // so back-to-back passes cannot add in the wrong order.
        let desiredIDs = Set(finalSpecs.map(\.identifier))
        // Without prayers this pass leaves the pending prayer requests as they are (see the prune).
        if hasPrayers { Self.noteSimulatorScheduleBuilt() }
        let generation = Self.nextNotificationPassGeneration()
        Self.notificationBuildQueue.async {
            #if DEBUG
            let buildStarted = Date()
            #endif
            guard Self.isCurrentNotificationPass(generation) else {
                if let completion { DispatchQueue.main.async(execute: completion) }
                return
            }
            // PRUNE FIRST, then add. Added first, a pass that changes every identifier (a traveling
            // flip's "Dhuhr/Asr", the English-names switch) briefly held both sets, over 120 requests:
            // iOS kept the soonest 64 (the events and far adhans went first), then the prune removed
            // the old set, leaving about half a schedule (Quality Guide P3). Unchanged requests keep
            // their ids and are never removed, so there is no silent window for them.
            center.getPendingNotificationRequests { pending in
                guard Self.isCurrentNotificationPass(generation) else {
                    if let completion { DispatchQueue.main.async(execute: completion) }
                    return
                }
                let stale = pending.map(\.identifier).filter { id in
                    guard !desiredIDs.contains(id) else { return false }
                    // Only identifiers in this scheduler's own namespaces are candidates. This is what spares
                    // the one-shot traveling/calculation alerts (scheduled with a ~1s trigger by the very
                    // state changes that trigger this reschedule - pruning them deleted the alert before
                    // delivery) and every other feature's notifications, like the Quran planner's daily
                    // reminder, which this prune used to silently kill on every reschedule.
                    guard Self.ownedNotificationIDPrefixes.contains(where: { id.hasPrefix($0) }) else { return false }
                    // When there were no prayers to rebuild (no location yet), only prune the categories we DID
                    // rebuild - events and refresh nags. Leaving prayer notifications alone means a momentary
                    // location gap can't wipe a working adhan schedule.
                    if !hasPrayers { return id.hasPrefix("Event-") || id.hasPrefix("RefreshReminder-") }
                    return true
                }
                if !stale.isEmpty {
                    center.removePendingNotificationRequests(withIdentifiers: stale)
                }
                // A flight's prayer whose time moved to a few minutes ago while it was still waiting
                // to be announced: said now. (Each fix in the air moves the times, and one that
                // slipped from just ahead to just behind was pruned here without ever being heard.)
                let waiting = Set(pending.map(\.identifier))
                for spec in overdueFlightSpecs where waiting.contains(spec.identifier) && !desiredIDs.contains(spec.identifier) {
                    center.add(Self.buildNotificationRequest(from: spec))
                }
                for spec in finalSpecs {
                    center.add(Self.buildNotificationRequest(from: spec)) { error in
                        if let error { logger.debug("Notification add failed: \(error.localizedDescription)") }
                    }
                }
                #if DEBUG
                if RenderCounter.enabled {
                    NSLog("SCHEDULE PASS off-main prune+build+add %d ms", Int(Date().timeIntervalSince(buildStarted) * 1000))
                }
                #endif
                if let completion { DispatchQueue.main.async(execute: completion) }
                #if DEBUG
                // "-dumpNotifications": print every pending request (id + body) once the prune and
                // the adds have run. The check that matters for a wording change is that NO pending
                // body is left over from the previous setting.
                if ProcessInfo.processInfo.arguments.contains("-dumpNotifications") {
                    NSLog("PENDINGNOTIFS pruned=%d", stale.count)
                    Settings.shared.printAllScheduledNotifications()
                }
                #endif
            }
        }

        // No `prayers?.setNotification = true` here: nothing reads the flag, and the write re-encoded
        // `prayersData` and published it, so every notification toggle rendered the Adhan tab twice.
        #else
        completion?()
        return
        #endif
    }
    
    #if os(iOS)
    /// The next at-time adhan the in-app foreground player should sound: a main prayer (not Shurooq /
    /// optional) whose "at time" notification is enabled, with a fire time still ahead. Returns its date,
    /// name, and the matching scheduled-notification identifier so the now-redundant notification can be
    /// pruned when the app plays the adhan itself.
    func nextForegroundAdhan(after now: Date = Date()) -> (date: Date, name: String, notificationID: String)? {
        guard let prayerObj = prayers else { return nil }

        var candidates: [(date: Date, name: String)] = []
        for prayer in prayersIncludingOptional(prayerObj.prayers, for: prayerObj.day) {
            candidates.append((prayer.time, prayer.nameTransliteration))
        }
        // Yesterday's list too: in a northern summer its Isha falls after midnight, on today's clock.
        if let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: prayerObj.day),
           let list = getPrayerTimes(for: yesterday) {
            for prayer in list where prayer.time > now {
                candidates.append((prayer.time, prayer.nameTransliteration))
            }
        }
        // Include tomorrow so the Isha → next-Fajr gap is covered.
        if let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: prayerObj.day),
           let list = getPrayerTimes(for: tomorrow) {
            for prayer in prayersIncludingOptional(list, for: tomorrow) {
                candidates.append((prayer.time, prayer.nameTransliteration))
            }
        }

        guard let next = candidates
            // Paused for today (`pauseForToday(.all)`): the app keeps as quiet as the notifications do.
            .filter({ $0.date > now && isForegroundAdhanEligible($0.name) && !flightReplaces($0.name, at: $0.date)
                      && !isAdhanPaused($0.name, at: $0.date) })
            .min(by: { $0.date < $1.date })
        else { return nil }

        return (next.date, next.name, Self.foregroundAdhanNotificationID(name: next.name, date: next.date))
    }

    /// The most recent at-time adhan that has ALREADY passed, if it passed less than `window` ago.
    ///
    /// The mirror of `nextForegroundAdhan`, and the whole of the catch-up the in-app player needs: the
    /// foreground player can only sound an adhan for a moment the app was OPEN for, so an adhan that
    /// arrived as a notification while the app was closed was simply never heard in full - which is
    /// exactly the case Silent Mode override exists for (Abu, 2026-09-14: "if the adhan notification
    /// goes in and I open the app I would like it to play the adhan").
    ///
    /// Yesterday is included alongside today: the window is small, but a prayer a few minutes before
    /// midnight is still a few minutes ago at 00:01.
    ///
    /// The days are counted from `now`, NEVER from `prayers.day`. The app is usually suspended, not
    /// killed, so on the activation that matters most (unlocking at Fajr) `prayers` is still
    /// YESTERDAY's snapshot: built from it, the candidates were yesterday and the day before, today's
    /// Fajr was not among them, and the adhan silently never played (Abu, 2026-09-20). The stored
    /// snapshot is reused only when it really is the day being asked about.
    func recentForegroundAdhan(within window: TimeInterval, now: Date = Date()) -> (date: Date, name: String, notificationID: String)? {
        guard window > 0 else { return nil }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        var candidates: [(date: Date, name: String)] = []
        // Tomorrow too, not only yesterday: a day's table is computed for the LOCATION, so when the
        // device clock's zone is not the location's (a traveler before the zone updates, or a manual
        // zone), a prayer of day D+1 can fall on local day D. The `<= now` and window filters below
        // make the extra day harmless everywhere else, and `rawPrayerCache` makes it cheap.
        for offset in [0, -1, 1] {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            let list: [Prayer]?
            if let prayerObj = prayers, calendar.isDate(prayerObj.day, inSameDayAs: day) {
                list = prayerObj.prayers
            } else {
                list = getPrayerTimes(for: day)
            }
            guard let list else { continue }
            for prayer in prayersIncludingOptional(list, for: day) {
                candidates.append((prayer.time, prayer.nameTransliteration))
            }
        }

        guard let recent = candidates
            .filter({ $0.date <= now && now.timeIntervalSince($0.date) < window && isForegroundAdhanEligible($0.name)
                      && !flightReplaces($0.name, at: $0.date) && !isAdhanPaused($0.name, at: $0.date) })
            .max(by: { $0.date < $1.date })
        else { return nil }

        return (recent.date, recent.name, Self.foregroundAdhanNotificationID(name: recent.name, date: recent.date))
    }

    /// The at-time identifier `makePrayerNotificationRequest` builds (minutes == nil → "0"), so a played
    /// adhan can prune the notification that would otherwise sound for the same moment.
    ///
    /// It must include the SAME content signature the scheduler appends, or this stops matching the
    /// request it is meant to cancel and the notification fires over the adhan the app is already
    /// playing. Rebuilt here rather than searched for because the caller has only a name and a date.
    private static func foregroundAdhanNotificationID(name: String, date: Date) -> String {
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "\(name)-0-\(comps.year ?? 0)-\(comps.month ?? 0)-\(comps.day ?? 0)"
            + notificationContentSignature(.shared)
    }

    /// Whether a time from this place's list falls inside a flight, which announces its own
    /// (FlightMode.swift): the full adhan must not sound for a prayer that, for the aircraft, has
    /// not come in or came in an hour ago.
    private func flightReplaces(_ name: String, at time: Date) -> Bool {
        guard Self.isAppProcess, let flight = FlightMode.shared.currentTimeline() else { return false }
        return !flight.keepsOriginPrayer(named: name, at: time)
    }

    private func isForegroundAdhanEligible(_ name: String) -> Bool {
        // The in-app adhan stands in for the at-time notification, so Allow Notifications off silences it
        // too ("no prayer alerts or adhan"): with the switch off and the app open at Dhuhr, the full
        // recording still played, and opening the app after a prayer still played or offered it.
        guard notificationsEnabled else { return false }
        guard Self.adhanEligiblePrayerNames.contains(name) else { return false }
        // A prayer whose adhan sound is off gets the system notification sound; playing the recording in-app
        // anyway would be the exact thing the user turned off.
        guard playsAdhanSound(forPrayer: name) else { return false }
        guard let prefs = Self.notifTable[name] else { return false }
        return self[keyPath: prefs.enabled]
    }
    #endif

    /// The nag cascade's body: name the prayer it is actually ASKING ABOUT, not just the one whose
    /// time is approaching (Abu, 2026-09-19: "mention for each prayer what it is nagging for").
    ///
    /// "15m until Shurooq" told you a time was coming; it never said why you were being nagged. The
    /// cascade before Shurooq exists because FAJR's window closes then, so the notification now
    /// reads "Did you pray Fajr? Shurooq in 15m ..." - the question first, the deadline as context.
    private func nagBody(asked: String, cascade: Prayer, minutes: Int, city: String, timeZone: TimeZone? = nil) -> String {
        // The gloss goes on the prayer being ASKED about, not on the deadline: "Did you pray Maghrib
        // (sunset)? Isha in 30m" reads as one question, where glossing both would read as two.
        // By the reader's own name for it (2026-12-26), as the button under it and every other notification say it.
        let askedName = shownPrayerName(for: asked)
        let askedPart = prayerNotificationEnglishNames
            ? askedName + (Self.prayerEnglishMeanings[asked].map { " (\($0))" } ?? "")
            : askedName
        let deadline = String(localized: "\(cascade.displayName) in \(minutes)m")
        let when = "[\(formatDate(cascade.time, in: timeZone))]"
        return String(localized: "Did you pray \(askedPart)? \(deadline) in \(city)")
             + (travelingMode ? " " + String(localized: "(traveling)") : "")
             + " \(when)"
    }

    /// A flight's prayer: "Time for Asr at about 3:42 PM on your flight to London". "About" while
    /// the time rests on the timetable alone; without it once a GPS fix within two hours stands
    /// behind it.
    private func flightBody(prayer: Prayer, minutesBefore: Int? = nil, notice: FlightNotice) -> String {
        let name = prayer.displayName + englishGloss(for: prayer)
        let time = formatDate(prayer.time)
        if let minutesBefore, minutesBefore > 0 {
            let until = String(localized: "\(name) in \(minutesBefore)m on your flight")
            return "\(until) [\(time)]".localizedDigits
        }
        var body: String
        switch (notice.destination, notice.isEstimate) {
        case let (city?, true): body = String(localized: "Time for \(name) at about \(time) on your flight to \(city)")
        case let (city?, false): body = String(localized: "Time for \(name) at \(time) on your flight to \(city)")
        case (nil, true): body = String(localized: "Time for \(name) at about \(time) on your flight")
        case (nil, false): body = String(localized: "Time for \(name) at \(time) on your flight")
        }
        if let endsAt = notice.endsAt, endsAt > prayer.time {
            body += " [\(String(localized: "ends at \(formatDate(endsAt))"))]"
        }
        return body.localizedDigits
    }

    /// " (sunset)": the prayer's meaning, for the notifications that carry it (see `buildBody`).
    private func englishGloss(for prayer: Prayer) -> String {
        switch prayer.nameTransliteration {
        case "Shurooq": return " (\(String(localized: "end of Fajr")))"
        case "Jumuah": return " (\(String(localized: "Friday")))"
        default: break
        }
        guard prayerNotificationEnglishNames,
              let meaning = Self.prayerEnglishMeanings[prayer.nameTransliteration] else { return "" }
        return " (\(meaning))"
    }

    /// The "Time for ..." notification today's Maghrib brings, worded by the current settings: the
    /// preview on the notification wording page. Before the app has its prayer times, a sample Maghrib
    /// at 6:00 PM in Makkah ending at 7:20 PM, so the switches still show what they do.
    func prayerNotificationPreviewBody() -> String {
        // Today's real Maghrib where the app knows the place: the stored list, or worked out now when
        // that list is not loaded yet (the settings page can open before the Adhan tab has run).
        if let here = currentLocation,
           let maghrib = (prayers?.prayers ?? getPrayerTimes(for: Date()))?
            .first(where: { $0.nameTransliteration == "Maghrib" }) {
            return buildBody(prayer: maghrib, minutesBefore: nil, city: here.displayCity)
        }
        // No place yet: a sample Maghrib in Makkah, all of it made up together. Passing a time zone
        // keeps `buildBody` from pairing the sample with a real Isha as its end.
        let calendar = Calendar.current
        let time = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: Date()) ?? Date()
        let sample = Prayer(nameArabic: "\u{0627}\u{0644}\u{0645}\u{063A}\u{0631}\u{0628}", nameTransliteration: "Maghrib",
                            nameEnglish: "Sunset", time: time, image: "sunset", rakah: "3", sunnahBefore: "0", sunnahAfter: "2")
        let body = buildBody(prayer: sample, minutesBefore: nil, city: String(localized: "Makkah"), timeZone: .current)
        guard prayerNotificationEndTimes else { return body }
        return body + " [\(String(localized: "ends at \(formatDate(time.addingTimeInterval(80 * 60)))"))]"
    }

    private func buildBody(prayer: Prayer, minutesBefore: Int?, city: String, timeZone: TimeZone? = nil) -> String {
        let englishPart: String = {
            // Shurooq and Jumuah have always carried their gloss, switch or no switch: "Shurooq" alone
            // does not say that Fajr's window just closed, and "Jumuah" is the one whose day matters.
            switch prayer.nameTransliteration {
            case "Shurooq":
                return " (\(String(localized: "end of Fajr")))"
            case "Jumuah":
                return " (\(String(localized: "Friday")))"
            default:
                break
            }
            // Everything else only when asked for (Abu, 2026-09-19). The gloss is looked up by the
            // prayer's TRANSLITERATION, not its display name, so a custom prayer name still gets the
            // right meaning - and a name with no entry simply gets nothing rather than a guess.
            guard prayerNotificationEnglishNames,
                  let meaning = Self.prayerEnglishMeanings[prayer.nameTransliteration] else { return "" }
            return " (\(meaning))"
        }()

        if let m = minutesBefore {
            // “n m until …”
            return String(localized: "\(m)m until \(prayer.displayName)\(englishPart) in \(city)")
                 + (travelingMode ? " " + String(localized: "(traveling)") : "")
                 + " [\(formatDate(prayer.time, in: timeZone))]"
        } else if prayer.nameTransliteration == "Fajr", timeZone == nil,
                  // Fajr ends at sunrise - found by name, because a manual offset can move Sunrise off index 1.
                  // The sunrise of the Fajr's OWN day: read from the stored (today's) list, it was
                  // before every later day's Fajr, so only today's notification ever said when it ends.
                  let sunrise = (getPrayerTimes(for: prayer.time, fullPrayers: true) ?? prayers?.prayers)?
                    .first(where: { $0.nameTransliteration == "Shurooq" })?.time,
                  sunrise > prayer.time {
            return String(localized: "Time for \(prayer.displayName)\(englishPart) at \(formatDate(prayer.time)) in \(city)")
                 + (travelingMode ? " " + String(localized: "(traveling)") : "")
                 + " [\(String(localized: "ends at \(formatDate(sunrise))"))]"
        } else {
            // (A Fajr in another place, `timeZone` set, comes here: the sunrise this list knows is
            // not that place's.)
            let body = String(localized: "Time for \(prayer.displayName)\(englishPart) at \(formatDate(prayer.time, in: timeZone)) in \(city)")
                 + (travelingMode ? " " + String(localized: "(traveling)") : "")
            guard let end = notificationWindowEnd(for: prayer, timeZone: timeZone) else { return body }
            return body + " [\(String(localized: "ends at \(formatDate(end))"))]"
        }
    }

    /// When the prayer a "Time for ..." notification announces runs out, for "Say When Each Prayer
    /// Ends": Dhuhr and Jumuah at Asr, Asr at Maghrib, Maghrib at Isha, Isha at Islamic midnight, a
    /// combined travel row where its second prayer ends. Exactly the end the tracker asks against
    /// (`prayerWindowEnd(forSlot:on:)`), except that Isha (and a combined Maghrib/Isha) ends at the
    /// next Fajr when the reader chose that (`prayerNotificationIshaEndsAtFajr`). Nil for another
    /// place's list (`timeZone` set: these times are the user's own place), for Fajr (its own branch
    /// above), Shurooq and the optional times, and when the end is not a sensible few hours on (an
    /// Isha after civil midnight would otherwise be handed the NEXT night's midpoint).
    private func notificationWindowEnd(for prayer: Prayer, timeZone: TimeZone?) -> Date? {
        guard prayerNotificationEndTimes, timeZone == nil,
              prayer.nameTransliteration != "Fajr",
              Self.adhanEligiblePrayerNames.contains(prayer.nameTransliteration) else { return nil }
        let toFajr = prayerNotificationIshaEndsAtFajr
            && Self.canonicalCoverage(of: prayer.nameTransliteration).contains("Isha")
        // A winter night far north runs past twelve hours from Isha to Fajr; `fajr(after:)` already
        // takes the first Fajr after the prayer, so the longer bound cannot reach a later night.
        guard let end = toFajr ? fajr(after: prayer.time)
                               : prayerWindowEnd(forSlot: prayer.nameTransliteration, on: prayer.time),
              end > prayer.time, end.timeIntervalSince(prayer.time) < (toFajr ? 20 : 12) * 3600 else { return nil }
        return end
    }

    /// The first Fajr after `time` at the user's own place: the end of Isha for a reader who counts it
    /// to Fajr. The calendar day of `time` first (an Isha after civil midnight is followed by that
    /// morning's Fajr), then the day after.
    private func fajr(after time: Date) -> Date? {
        guard let here = currentLocation else { return nil }
        let calendar = Calendar.current
        for offset in 0...1 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: time),
                  let fajr = getPrayerTimes(for: day, at: here, fullPrayers: true)?
                    .first(where: { $0.nameTransliteration == "Fajr" })?.time else { continue }
            if fajr > time { return fajr }
        }
        return nil
    }

    /// The five obligatory prayers (and the names that route to them) - the ONLY notifications allowed
    /// to carry an adhan. Everything else - Shurooq, Duhaa, Islamic Midnight, Last Third, and any name
    /// added later - falls through to the system default sound by construction, not by enumeration.
    static let adhanEligiblePrayerNames: Set<String> = [
        "Fajr", "Dhuhr", "Jumuah", "Dhuhr/Asr", "Asr", "Maghrib", "Maghrib/Isha", "Isha"
    ]

    // MARK: - Prayer tracker

    /// The prayers the tracker records: the obligatory ones (including the traveling-mode combined
    /// names) - the same set that may carry an adhan.
    static var trackablePrayerNames: Set<String> { adhanEligiblePrayerNames }

    /// The trackable prayers of `date` as the list shows them - traveling-aware (combined rows) and
    /// Friday-aware (Jumuah) - i.e. exactly the slots a person actually prays that day. Lives here,
    /// not beside the tracker's views, because the whole-day fill and the widget need it too.
    func trackableSlots(for date: Date) -> [Prayer] {
        let list: [Prayer]
        if Calendar.current.isDate(date, inSameDayAs: Date()), let prayers = prayers {
            list = prayers.prayers
        } else {
            list = getPrayerTimes(for: date) ?? []
        }
        return list
            .filter { Settings.trackablePrayerNames.contains($0.nameTransliteration) }
            .sorted { $0.time < $1.time }
    }

    /// The five obligatory prayers in day order. Every tracker statistic is computed against these
    /// canonical names, whatever name a prayer was *recorded* under.
    static let canonicalObligatoryPrayers = ["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"]

    /// Which of the five obligatory prayers a recorded (or displayed) name stands for. This is what makes
    /// a traveling-mode "Dhuhr/Asr" count as BOTH Dhuhr and Asr, "Maghrib/Isha" count as both, and a
    /// Friday "Jumuah" count as Dhuhr - in the tracker row, the history views, and every statistic.
    static func canonicalCoverage(of prayerName: String) -> Set<String> {
        switch prayerName {
        case "Dhuhr/Asr":    return ["Dhuhr", "Asr"]
        case "Maghrib/Isha": return ["Maghrib", "Isha"]
        case "Jumuah":       return ["Dhuhr"]
        default:             return canonicalObligatoryPrayers.contains(prayerName) ? [prayerName] : []
        }
    }

    /// The canonical prayers marked PRAYED (on time or late) on `date`, resolved through
    /// `canonicalCoverage` - so a day recorded while traveling ("Dhuhr/Asr") reads correctly after
    /// traveling mode turns off, and vice versa. A prayer recorded as missed is not covered.
    func coveredCanonicalPrayers(on date: Date) -> Set<String> {
        coveredCanonicalPrayers(forDayKey: prayerTrackerKey(for: date))
    }

    func coveredCanonicalPrayers(forDayKey key: String) -> Set<String> {
        Set(canonicalMarks(forDayKey: key).filter { $0.value.isPrayed }.keys)
    }

    /// Whether any prayer was ever marked. The first marked day ends the look.
    var hasTrackedPrayers: Bool { loadPrayerTracker().contains { !$0.value.isEmpty } }

    /// Simple Mode's gate for the Adhan tab's PRAYER TRACKER: any mark within the last
    /// `SimpleMode.trackerWindowDays`. Cheap enough for the countdown tick that re-renders the tab:
    /// the tracker is cached, and this is at most fourteen lookups into it.
    func trackerMarkedRecently(now: Date = Date()) -> Bool {
        SimpleMode.markedRecently(loadPrayerTracker(), today: now, dayKey: prayerTrackerKey(for:))
    }

    /// Every canonical prayer recorded on the day, with its mark. See `canonicalMarks(of:)`.
    /// The last day asked for is memoized until the next tracker write (`trackerGeneration` bumps on
    /// every save): the tracker card and the prayer list resolve the same day a dozen times per pass
    /// (Phase 10.8). Main-thread memo; other threads compute directly.
    private static var canonicalMarksMemo: (key: String, generation: Int, marks: [String: PrayerMark])?
    func canonicalMarks(forDayKey key: String) -> [String: PrayerMark] {
        let generation = trackerGeneration
        if Thread.isMainThread, let memo = Self.canonicalMarksMemo, memo.key == key, memo.generation == generation {
            return memo.marks
        }
        let marks = loadPrayerTracker()[key].map(Self.canonicalMarks(of:)) ?? [:]
        if Thread.isMainThread { Self.canonicalMarksMemo = (key, generation, marks) }
        return marks
    }

    /// Resolves one stored day (recorded name → mark) to canonical prayer → mark: a traveling-day
    /// "Dhuhr/Asr" entry yields both prayers under its mark, a "Jumuah" entry yields Dhuhr. Where two
    /// stored entries cover the same prayer (only possible in a record older than the marks, where
    /// "Jumuah" and "Dhuhr" could sit side by side), the stronger mark wins - prayed beats missed, on
    /// time beats late - so a duplicate can never hide a prayer that was prayed.
    static func canonicalMarks(of day: [String: PrayerMark]) -> [String: PrayerMark] {
        var marks: [String: PrayerMark] = [:]
        for (stored, mark) in day {
            for canonical in canonicalCoverage(of: stored) {
                if let existing = marks[canonical], existing.rank >= mark.rank { continue }
                marks[canonical] = mark
            }
        }
        return marks
    }

    /// Prayer names that can OWN a nag cascade (have a nagging preference): the next one of these
    /// after a prayer is where that prayer's nags are scheduled.
    private static let nagCascadeOwnerNames: Set<String> = [
        "Fajr", "Shurooq", "Dhuhr", "Dhuhr/Asr", "Jumuah", "Asr", "Maghrib", "Maghrib/Isha", "Isha"
    ]

    /// The category every nag carried until 2026-10-19 ("Yes, on time" / "Yes, but late"). Still
    /// registered, so the notifications an older build already scheduled keep their buttons.
    static let nagCategoryIdentifier = "PRAYER_NAG"
    /// The two action identifiers are shared by every category below: the delegate only needs to
    /// know "prayed" from "prayed late", whichever notification the button sat on.
    static let nagActionMarkPrayedIdentifier = "PRAYER_NAG_MARK_PRAYED"
    static let nagActionMarkPrayedLateIdentifier = "PRAYER_NAG_MARK_PRAYED_LATE"
    /// The two buttons after the answers: they open the app, on the pause choices or on Notification
    /// Settings.
    static let pauseTodayActionIdentifier = "PRAYER_PAUSE_TODAY"
    static let notificationSettingsActionIdentifier = "PRAYER_NOTIFICATION_SETTINGS"

    /// The per-prayer categories (Abu, 2026-10-19: every prayer notification, not only the nags,
    /// answers "Did you pray X?" when pressed and held). The asked prayer's tracker name follows the
    /// prefix - "PRAYER_ASK:Dhuhr", "PRAYER_ASK_LATE:Dhuhr/Asr" - because the button titles name
    /// the prayer, and a title is fixed per category.
    private static let prayerAskCategoryPrefix = "PRAYER_ASK:"
    private static let prayerAskLateCategoryPrefix = "PRAYER_ASK_LATE:"

    /// The category a notification asking about `prayerName` carries: one "Yes, I prayed X" button,
    /// or "on time" / "late" when `offersLate`.
    static func prayerCategoryIdentifier(asking prayerName: String, offersLate: Bool) -> String {
        (offersLate ? prayerAskLateCategoryPrefix : prayerAskCategoryPrefix) + prayerName
    }

    private static let prayerTrackerDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        // Pinned explicitly (the Quran-side dayKey does the same): tracker keys must stay Gregorian
        // "yyyy-MM-dd" even when the iPhone's SYSTEM calendar is Hijri - every lexicographic key
        // comparison (pruning, menses ranges, earliest-day) depends on it.
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = .autoupdatingCurrent   // not the zone of first use (P1)
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    /// Decoded tracker, cached - rows read this on every render and the underlying data only changes
    /// through `savePrayerTracker`. Day key → recorded prayer name → its mark.
    private static var prayerTrackerCache: [String: [String: PrayerMark]]?

    private func prayerTrackerKey(for date: Date) -> String {
        Self.prayerTrackerDayFormatter.string(from: date)
    }

    private func loadPrayerTracker() -> [String: [String: PrayerMark]] {
        if let cached = Self.prayerTrackerCache { return cached }
        let tracker = Self.decodePrayerTracker(prayerTrackerData, rescueKey: "prayerTrackerData")
        Self.prayerTrackerCache = tracker
        return tracker
    }

    /// Two on-disk shapes decode: the current `[day: [name: mark]]`, and the original `[day: [name]]`
    /// of the single-checkmark tracker, whose every entry meant "prayed" and reads as on time. Nothing
    /// is migrated or rewritten until the next mark is saved. The legacy shape is tried second, so a
    /// store written by this version never round-trips through it.
    /// With `rescueKey`, a blob neither shape can read is kept under "<key>.corrupt" before the
    /// empty tracker comes back, so the next mark cannot save over ten years of history.
    static func decodePrayerTracker(_ data: Data, rescueKey: String? = nil) -> [String: [String: PrayerMark]] {
        guard !data.isEmpty else { return [:] }
        let decoder = JSONDecoder()
        if let marked = try? decoder.decode([String: [String: String]].self, from: data) {
            return marked.mapValues { day in
                day.reduce(into: [String: PrayerMark]()) { result, entry in
                    // A raw value this build doesn't know (a mark added later) still says the prayer
                    // was recorded: read it as prayed rather than dropping it from the record.
                    result[entry.key] = PrayerMark(rawValue: entry.value) ?? .onTime
                }
            }
        }
        if let legacy = try? decoder.decode([String: [String]].self, from: data) {
            return legacy.mapValues { names in
                names.reduce(into: [String: PrayerMark]()) { $0[$1] = .onTime }
            }
        }
        if let rescueKey { UserDataRescue.quarantine(defaultsKey: rescueKey, data: data, error: nil) }
        return [:]
    }

    /// Ten years, like the Activity log (`ActivityLog.keepDays`). At five, each new day marked deleted the oldest
    /// one for good (2026-12-26).
    static let trackerRetentionDays = 3_660

    private func savePrayerTracker(_ tracker: [String: [String: PrayerMark]]) {
        var pruned = tracker
        // "yyyy-MM-dd" sorts lexicographically, so pruning is a string compare. Ten years of history:
        // the year-by-year tracker views need real history, and a full year of marks is only a few KB.
        if let cutoffDate = Calendar.current.date(byAdding: .day, value: -Self.trackerRetentionDays, to: Date()) {
            let cutoff = prayerTrackerKey(for: cutoffDate)
            pruned = pruned.filter { $0.key >= cutoff }
        }
        Self.prayerTrackerCache = pruned
        let encodable = pruned.mapValues { $0.mapValues(\.rawValue) }
        prayerTrackerData = (try? JSONEncoder().encode(encodable)) ?? Data()
    }

    #if DEBUG
    /// `-seedTrackerDemo`: seven months of made-up marks, Fajr the weakest and every prayer slipping a
    /// little further back in time, so Insights and its charts can be screenshotted headlessly. Only on
    /// a tracker with nothing in it: a real history is never touched.
    func seedTrackerDemoIfEmpty() {
        guard loadPrayerTracker().isEmpty else { return }
        var tracker: [String: [String: PrayerMark]] = [:]
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        for back in 1...210 {
            guard let day = calendar.date(byAdding: .day, value: -back, to: today) else { continue }
            var marks: [String: PrayerMark] = [:]
            for (index, name) in Self.canonicalObligatoryPrayers.enumerated() {
                let roll = (back * 7 + index * 13 + back / 9) % 20
                let drift = back / 30
                let lateCut = (index == 0 ? 6 : 2) + drift
                let missedCut = (index == 0 ? 2 : 0) + drift / 3
                marks[name] = roll < missedCut ? .missed : (roll < lateCut ? .late : .onTime)
            }
            tracker[prayerTrackerKey(for: day)] = marks
        }
        savePrayerTracker(tracker)
    }
    #endif

    /// The mark shown for `prayerName` on `date`, or nil while it is unmarked. A combined row
    /// ("Dhuhr/Asr") reads as the mark its members share, or the weaker one when they differ (a late
    /// Asr makes the pair read late, a missed member makes it read missed), and stays unmarked while
    /// any member is; a "Dhuhr" row reads the day's "Dhuhr", "Jumuah", or combined record.
    func prayerMark(for prayerName: String, on date: Date = Date()) -> PrayerMark? {
        let key = prayerTrackerKey(for: date)
        let target = Self.canonicalCoverage(of: prayerName)
        guard !target.isEmpty else { return loadPrayerTracker()[key]?[prayerName] }
        let marks = canonicalMarks(forDayKey: key)
        var result: PrayerMark?
        for canonical in target {
            guard let mark = marks[canonical] else { return nil }
            if let current = result, current.rank <= mark.rank { continue }
            result = mark
        }
        return result
    }

    /// True when everything `prayerName` stands for was PRAYED (on time or late) on `date`: a combined
    /// "Dhuhr/Asr" row reads prayed only when BOTH are covered; a "Dhuhr" row reads prayed if the day
    /// recorded "Dhuhr", "Jumuah", or a combined "Dhuhr/Asr". A missed mark is not prayed.
    func isPrayerMarkedPrayed(_ prayerName: String, on date: Date = Date()) -> Bool {
        prayerMark(for: prayerName, on: date)?.isPrayed ?? false
    }

    /// True when `prayerName` carries ANY mark on `date` - prayed on time, late, or missed. This is the
    /// question the nagging reminders care about: a recorded answer, whichever it is.
    func isPrayerMarked(_ prayerName: String, on date: Date = Date()) -> Bool {
        prayerMark(for: prayerName, on: date) != nil
    }

    /// How many of `prayerNames` are marked prayed on `date` (the tracker row's "3/5").
    func trackedPrayerCount(_ prayerNames: [String], on date: Date = Date()) -> Int {
        let covered = coveredCanonicalPrayers(on: date)
        return prayerNames.filter { name in
            let target = Self.canonicalCoverage(of: name)
            return !target.isEmpty && target.isSubset(of: covered)
        }.count
    }

    /// The single-checkmark entry point, kept for the callers that only know "prayed": marking is
    /// recorded as on time, unmarking clears the record.
    func setPrayerPrayed(_ prayerName: String, on date: Date = Date(), prayed: Bool) {
        setPrayerMark(prayerName, on: date, mark: prayed ? .onTime : nil)
    }

    /// Records `mark` for `prayerName` on `date`; nil clears it back to unmarked.
    func setPrayerMark(_ prayerName: String, on date: Date = Date(), mark: PrayerMark?) {
        var tracker = loadPrayerTracker()
        let key = prayerTrackerKey(for: date)
        var day = tracker[key] ?? [:]

        let target = Self.canonicalCoverage(of: prayerName)
        if target.isEmpty {
            // A name outside the five: stored and cleared verbatim.
            day[prayerName] = mark
        } else {
            // Whatever covered any of these prayers before gives way. A stored entry that covers MORE
            // than the target (marking "Dhuhr" on a day recorded as "Dhuhr/Asr") is replaced by its
            // residual coverage under its own mark, so the other half keeps its record.
            for (stored, storedMark) in day where !Self.canonicalCoverage(of: stored).isDisjoint(with: target) {
                day[stored] = nil
                for residual in Self.canonicalCoverage(of: stored).subtracting(target) {
                    day[residual] = storedMark
                }
            }
            if let mark = mark {
                // Combined rows are stored as their canonical members, so the record stays meaningful
                // in whatever mode it is later read. Jumuah is kept as itself - "prayed Jumuah" is
                // worth remembering, and its coverage makes it count as Dhuhr everywhere.
                if prayerName == "Jumuah" {
                    day[prayerName] = mark
                } else {
                    for canonical in target { day[canonical] = mark }
                }
            }
        }
        tracker[key] = day.isEmpty ? nil : day
        savePrayerTracker(tracker)
        // "In congregation" describes a prayer that was prayed: it goes with the mark when the mark
        // is cleared or becomes missed, and stays through a change between on time and late.
        if mark?.isPrayed != true, !target.isEmpty {
            clearCongregation(of: target, forDayKey: key)
        }

        // Yesterday's Isha still has live nags: they fire before TODAY's Fajr, under today's identifier
        // (marking Isha in the small hours records it on the previous civil day - see `trackerDate`).
        let affectsLiveNags = Calendar.current.isDateInToday(date)
            || (Calendar.current.isDateInYesterday(date) && target.contains("Isha"))

        if mark != nil {
            #if os(iOS)
            // The ones already shown go first: the adhan, the follow-up and any nags still sitting in
            // Notification Center asked this very question (Abu, 2026-10-19: "it's annoying seeing a
            // million notifications").
            removeDeliveredPrayerNotifications(asking: prayerName, on: date)
            #endif
            // Any answer settles the question the nags keep asking - prayed on time, prayed late, or
            // missed - so today's remaining ones go silent (they live under the NEXT prayer's
            // identifier).
            if Calendar.current.isDateInToday(date) {
                cancelNagsAboutPrayer(prayerName)
            } else if affectsLiveNags {
                cancelPendingNags(cascadePrayerName: "Fajr", on: Date())
            }
            if affectsLiveNags, target.contains("Isha") {
                cancelMidnightNags(aboutIshaOf: date)
            }
            // And the "Have you prayed it yet?" follow-up, which asks about this very prayer.
            if affectsLiveNags {
                cancelNagFollowUps(about: prayerName, on: date)
            }
            // A nag that shares its minute with the next prayer's pre-notification is spared above
            // (the reminder is still wanted) but was written as the question. The rebuild rewrites
            // it as the plain reminder; everything else it would schedule is already as it should be.
            if naggingMode, affectsLiveNags {
                scheduleNotifications(deferred: true)
            }
        } else if naggingMode, affectsLiveNags {
            // Clearing re-arms them: the schedule is rebuilt, and the builder re-adds any nag
            // cascade that is no longer answered (see `nagCascadeIsAnswered`).
            fetchPrayerTimes(notification: true)
        }
    }

    // MARK: - Prayer tracker: exempt days (menses pause)

    /// Decoded exempt-day set, cached for the same reason as the tracker cache.
    private static var exemptDaysCache: Set<String>?

    private func loadExemptDays() -> Set<String> {
        if let cached = Self.exemptDaysCache { return cached }
        let decoded = UserDataRescue.decode([String].self, from: trackerExemptDaysData, key: "prayerTrackerExemptDaysData") ?? []
        let days = Set(decoded)
        Self.exemptDaysCache = days
        return days
    }

    private func saveExemptDays(_ days: Set<String>) {
        var pruned = days
        if let cutoffDate = Calendar.current.date(byAdding: .day, value: -Self.trackerRetentionDays, to: Date()) {
            let cutoff = prayerTrackerKey(for: cutoffDate)
            pruned = pruned.filter { $0 >= cutoff }
        }
        Self.exemptDaysCache = pruned
        trackerExemptDaysData = (try? JSONEncoder().encode(Array(pruned).sorted())) ?? Data()
    }

    var mensesPauseStartDate: Date? {
        mensesPauseStartStamp > 0 ? Self.pauseStart(fromStamp: mensesPauseStartStamp) : nil
    }

    /// The day a pause begins, kept as that date at noon UTC (and one second, which marks it) and read back in
    /// whatever time zone the phone is in. The stamp was the day's own midnight until 2026-12-25: begun in New
    /// York and read in Los Angeles, that is nine in the evening of the day before, and one more day was exempt.
    static func pauseStamp(for day: Date, calendar: Calendar = .current) -> Double {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? utc.timeZone
        var civil = Calendar(identifier: .gregorian)
        civil.timeZone = calendar.timeZone
        var parts = civil.dateComponents([.year, .month, .day], from: day)
        (parts.hour, parts.minute, parts.second) = (12, 0, 1)
        return (utc.date(from: parts) ?? calendar.startOfDay(for: day)).timeIntervalSince1970
    }

    static func pauseStart(fromStamp stamp: Double, calendar: Calendar = .current) -> Date {
        let moment = Date(timeIntervalSince1970: stamp)
        guard stamp.truncatingRemainder(dividingBy: 86_400) == 43_201 else { return moment }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? utc.timeZone
        var civil = Calendar(identifier: .gregorian)
        civil.timeZone = calendar.timeZone
        guard let day = civil.date(from: utc.dateComponents([.year, .month, .day], from: moment)) else { return moment }
        return calendar.startOfDay(for: day)
    }

    /// True when `date` is exempt from tracking: a recorded exempt day, or any day covered by the
    /// currently-active menses pause (its start through today, and every future day while it stays on).
    func isTrackerExempt(on date: Date) -> Bool {
        if isTrackerExempt(forDayKey: prayerTrackerKey(for: date)) { return true }
        if mensesPauseActive {
            let day = Calendar.current.startOfDay(for: date)
            let start = Calendar.current.startOfDay(for: mensesPauseStartDate ?? Date())
            return day >= start
        }
        return false
    }

    func isTrackerExempt(forDayKey key: String) -> Bool {
        if loadExemptDays().contains(key) { return true }
        guard mensesPauseActive, let start = mensesPauseStartDate else { return false }
        return key >= prayerTrackerKey(for: start)
    }

    /// Starts or ends the menses pause. Ending it writes the finished days into the exempt-days set
    /// and the day it ended on into the resume-days set (`pauseEnd`: nothing for a pause ended the
    /// day it began), so the pause is remembered by the history views after it is over, and the
    /// tracker is back the moment the switch goes off. Both directions rebuild notifications,
    /// because the pause silences nagging reminders.
    func setMensesPause(_ active: Bool) {
        guard active != mensesPauseActive else { return }
        if active {
            mensesPauseStartStamp = Self.pauseStamp(for: Date())
            mensesPauseActive = true
        } else {
            // The day the card is tracking, which is still yesterday until Fajr: that is the day
            // that has to come back.
            let end = Self.pauseEnd(from: mensesPauseStartDate ?? Date(), openDay: currentTrackerDay())
            if !end.exempt.isEmpty {
                var days = loadExemptDays()
                for day in end.exempt { days.insert(prayerTrackerKey(for: day)) }
                saveExemptDays(days)
            }
            if let resumed = end.resumeDay { markTrackerResumeDay(resumed) }
            mensesPauseActive = false
            mensesPauseStartStamp = 0
        }
        fetchPrayerTimes(notification: true)
    }

    /// What a pause begun on `start` leaves behind when it is switched off while `openDay` is the
    /// day being tracked: every day from its start up to the day BEFORE the open one is exempt, and
    /// the open day is the day tracking resumed on (`isTrackerResumeDay`). The open day is not
    /// exempt: until 2026-11-18 it was, so the Adhan tab still hid the five prayers behind "Today
    /// is exempt" with the switch already off (Abu: "if I turn it off, the tracking does not come
    /// back"). A pause ended the day it began leaves nothing: no period is shorter than a day, so
    /// it was a mistaken tap or a look (a reader's 4.6.5 report, fixed 2026-10-28).
    static func pauseEnd(from start: Date, openDay: Date, calendar: Calendar = .current) -> (exempt: [Date], resumeDay: Date?) {
        var days: [Date] = []
        var day = calendar.startOfDay(for: start)
        let open = calendar.startOfDay(for: openDay)
        guard day < open else { return ([], nil) }
        while day < open {
            days.append(day)
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            // Re-anchored: where the clocks skip midnight the running date drifts to 01:00 and
            // would never land on a start of day again.
            day = calendar.startOfDay(for: next)
        }
        return (days, open)
    }

    // MARK: - Prayer tracker: the day a pause ended

    /// Decoded resume-day set, cached like the exempt days.
    private static var resumeDaysCache: Set<String>?

    private func loadResumeDays() -> Set<String> {
        if let cached = Self.resumeDaysCache { return cached }
        let decoded = UserDataRescue.decode([String].self, from: trackerResumeDaysData, key: "prayerTrackerResumeDaysData") ?? []
        let days = Set(decoded)
        Self.resumeDaysCache = days
        return days
    }

    private func saveResumeDays(_ days: Set<String>) {
        var pruned = days
        if let cutoffDate = Calendar.current.date(byAdding: .day, value: -Self.trackerRetentionDays, to: Date()) {
            let cutoff = prayerTrackerKey(for: cutoffDate)
            pruned = pruned.filter { $0 >= cutoff }
        }
        Self.resumeDaysCache = pruned
        trackerResumeDaysData = (try? JSONEncoder().encode(Array(pruned).sorted())) ?? Data()
    }

    /// Whether tracking resumed partway through `date`: a pause ended on it, or its exemption was
    /// lifted from the card while it was the open day. Some of its prayers were not owed, and the
    /// tracker cannot tell which, so the day can only ever count FOR the reader: complete, it is a
    /// complete day; incomplete, it ends no streak and its unanswered prayers are not counted.
    func isTrackerResumeDay(on date: Date) -> Bool {
        loadResumeDays().contains(prayerTrackerKey(for: date))
    }

    /// Records `date` as a day tracking resumed on. See `isTrackerResumeDay`.
    func markTrackerResumeDay(_ date: Date) {
        var days = loadResumeDays()
        guard days.insert(prayerTrackerKey(for: date)).inserted else { return }
        saveResumeDays(days)
    }

    /// The prayer day "now" belongs to: YESTERDAY until today's Fajr begins (the rule the Adhan
    /// tab's card states at `PrayerTrackerSection.trackerDay`), so the page's hero, the card and the
    /// end of a pause never disagree about which day is the open one.
    func currentTrackerDay(now: Date = Date()) -> Date {
        let calendar = Calendar.current
        let fajr: Date? = {
            if let today = prayers, calendar.isDate(today.day, inSameDayAs: now) {
                return today.prayers.first { $0.nameTransliteration == "Fajr" }?.time
            }
            return getPrayerTimes(for: calendar.startOfDay(for: now))?
                .first { $0.nameTransliteration == "Fajr" }?.time
        }()
        if let fajr, now < fajr, let yesterday = calendar.date(byAdding: .day, value: -1, to: now) {
            return yesterday
        }
        return now
    }

    /// Manual per-day correction from the history views. Days inside the ACTIVE pause range can't be
    /// individually un-exempted (end the pause instead) - the range is a single fact, not per-day marks.
    func setTrackerExempt(_ exempt: Bool, on date: Date) {
        let key = prayerTrackerKey(for: date)
        var days = loadExemptDays()
        if exempt { days.insert(key) } else { days.remove(key) }
        saveExemptDays(days)
        if Calendar.current.isDateInToday(date) || date > Date() {
            fetchPrayerTimes(notification: true)
        }
    }

    /// Whether the exempt state of `date` may be edited directly: false only for days covered by the
    /// live pause (turn the pause off to end it).
    func canEditExemption(on date: Date) -> Bool {
        guard mensesPauseActive, let start = mensesPauseStartDate else { return true }
        let day = Calendar.current.startOfDay(for: date)
        return day < Calendar.current.startOfDay(for: start)
    }

    // MARK: - Prayer tracker: prayed in congregation

    /// Decoded congregation record, cached like the tracker: day key to the canonical prayers of
    /// that day prayed in congregation.
    private static var congregationCache: [String: Set<String>]?

    private func loadCongregation() -> [String: Set<String>] {
        if let cached = Self.congregationCache { return cached }
        let record = Self.decodeDayNameSets(trackerCongregationData, rescueKey: "prayerTrackerCongregationData")
        Self.congregationCache = record
        return record
    }

    private func saveCongregation(_ record: [String: Set<String>]) {
        let pruned = prunedToTrackerRetention(record)
        Self.congregationCache = pruned
        trackerCongregationData = Self.encodeDayNameSets(pruned)
    }

    /// True when everything `prayerName` stands for was prayed in congregation on `date` (both
    /// halves of a combined "Dhuhr/Asr" row; a "Jumuah" row reads the day's Dhuhr).
    func isPrayedInCongregation(_ prayerName: String, on date: Date = Date()) -> Bool {
        let target = Self.canonicalCoverage(of: prayerName)
        guard !target.isEmpty, let day = loadCongregation()[prayerTrackerKey(for: date)] else { return false }
        return target.isSubset(of: day)
    }

    /// Records or clears "in congregation" for `prayerName` on `date`. Only a prayer marked prayed
    /// can carry it: on an unmarked or missed prayer this does nothing.
    func setPrayedInCongregation(_ prayerName: String, on date: Date = Date(), _ inCongregation: Bool) {
        let target = Self.canonicalCoverage(of: prayerName)
        guard !target.isEmpty else { return }
        if inCongregation, !isPrayerMarkedPrayed(prayerName, on: date) { return }
        let key = prayerTrackerKey(for: date)
        var record = loadCongregation()
        var day = record[key] ?? []
        let before = day
        if inCongregation { day.formUnion(target) } else { day.subtract(target) }
        guard day != before else { return }
        record[key] = day.isEmpty ? nil : day
        saveCongregation(record)
    }

    private func clearCongregation(of target: Set<String>, forDayKey key: String) {
        var record = loadCongregation()
        guard var day = record[key], !day.isDisjoint(with: target) else { return }
        day.subtract(target)
        record[key] = day.isEmpty ? nil : day
        saveCongregation(record)
    }

    // MARK: - Prayer tracker: Sunnah prayers

    /// Decoded Sunnah record, cached like the tracker: day key to the `SunnahPrayer` raw values
    /// ticked that day. Kept as raw strings, so a prayer a later build adds survives a save here.
    private static var sunnahCache: [String: Set<String>]?

    private func loadSunnah() -> [String: Set<String>] {
        if let cached = Self.sunnahCache { return cached }
        let record = Self.decodeDayNameSets(trackerSunnahData, rescueKey: "prayerTrackerSunnahData")
        Self.sunnahCache = record
        return record
    }

    /// The Sunnah prayers ticked on `date`.
    func sunnahPrayed(on date: Date = Date()) -> Set<SunnahPrayer> {
        guard let day = loadSunnah()[prayerTrackerKey(for: date)] else { return [] }
        return Set(day.compactMap(SunnahPrayer.init(rawValue:)))
    }

    func setSunnahPrayed(_ prayer: SunnahPrayer, on date: Date = Date(), _ prayed: Bool) {
        let key = prayerTrackerKey(for: date)
        var record = loadSunnah()
        var day = record[key] ?? []
        let before = day
        if prayed { day.insert(prayer.rawValue) } else { day.remove(prayer.rawValue) }
        guard day != before else { return }
        record[key] = day.isEmpty ? nil : day
        let pruned = prunedToTrackerRetention(record)
        Self.sunnahCache = pruned
        trackerSunnahData = Self.encodeDayNameSets(pruned)
    }

    /// The two parallel records as they are stored, for the insight numbers: one consistent read
    /// instead of a lookup per day.
    func trackerExtrasSnapshot() -> (congregation: [String: Set<String>], sunnah: [String: Set<String>]) {
        (loadCongregation(), loadSunnah())
    }

    /// `[day: [name]]` as sets. A blob that does not decode is kept under "<key>.corrupt" before
    /// the empty record comes back, as the marks are (`decodePrayerTracker`).
    static func decodeDayNameSets(_ data: Data, rescueKey: String? = nil) -> [String: Set<String>] {
        guard !data.isEmpty else { return [:] }
        if let decoded = try? JSONDecoder().decode([String: [String]].self, from: data) {
            return decoded.mapValues(Set.init)
        }
        if let rescueKey { UserDataRescue.quarantine(defaultsKey: rescueKey, data: data, error: nil) }
        return [:]
    }

    /// Sorted names and sorted keys: the same record always encodes to the same bytes.
    static func encodeDayNameSets(_ record: [String: Set<String>]) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(record.mapValues { $0.sorted() })) ?? Data()
    }

    /// The tracker's ten years of history, applied to a day-keyed record (`savePrayerTracker`).
    private func prunedToTrackerRetention<Value>(_ record: [String: Value]) -> [String: Value] {
        guard let cutoffDate = Calendar.current.date(byAdding: .day, value: -Self.trackerRetentionDays, to: Date()) else { return record }
        let cutoff = prayerTrackerKey(for: cutoffDate)
        return record.filter { $0.key >= cutoff }
    }

    // MARK: - Prayer tracker: when a prayer's time runs out

    /// When the time of the slot named `slotName` runs out on `day`: sunrise for Fajr, the next
    /// obligatory prayer for Dhuhr, Asr and Maghrib, and the middle of the night for Isha (Sahih
    /// Muslim 612). A combined traveling row ends where its second prayer does, and Jumuah where
    /// Dhuhr does. Nil when the times cannot be worked out (no location yet).
    ///
    /// This decides only whether a tap ASKS: past this moment a tap on the slot offers "on time or
    /// late" instead of recording on time, and the answer is the reader's own. The app still does
    /// not rule on where Isha's time ends (the nagging deadlines keep both midnight and Fajr).
    func prayerWindowEnd(forSlot slotName: String, on day: Date) -> Date? {
        guard let last = Self.canonicalObligatoryPrayers.last(where: {
            Self.canonicalCoverage(of: slotName).contains($0)
        }) else { return nil }
        guard let here = currentLocation,
              let full = getPrayerTimes(for: day, at: here, fullPrayers: true) else { return nil }
        func time(_ names: String...) -> Date? {
            full.first(where: { names.contains($0.nameTransliteration) })?.time
        }
        switch last {
        case "Fajr": return time("Shurooq")
        case "Dhuhr": return time("Asr")
        case "Asr": return time("Maghrib")
        case "Maghrib": return time("Isha")
        default:
            return optionalPrayers(for: day, at: here, duha: false, islamicMidnight: true, lastThird: false)
                .first(where: { $0.nameTransliteration == "Islamic Midnight" })?.time
        }
    }

    /// Whether the slot's time on `day` is over at `now`. A day before yesterday needs no
    /// astronomy: every one of its prayers ended long ago.
    func prayerWindowHasEnded(forSlot slotName: String, on day: Date, at now: Date = Date()) -> Bool {
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: day)
        let today = calendar.startOfDay(for: now)
        if dayStart > today { return false }
        if let gap = calendar.dateComponents([.day], from: dayStart, to: today).day, gap >= 2 { return true }
        guard let end = prayerWindowEnd(forSlot: slotName, on: day) else {
            // No times to judge by: yesterday is over, today is given the benefit of the doubt.
            return dayStart < today
        }
        return now >= end
    }

    // MARK: - Prayer tracker: a whole day, and the missed prayers

    /// Fills in or clears every slot of `day` at once. With a mark, only the slots still unmarked
    /// (and already begun) take it: an answer already given is never overwritten by a bulk fill.
    /// With nil the whole day is cleared.
    func setWholeDay(_ mark: PrayerMark?, on day: Date) {
        for slot in trackableSlots(for: day) {
            let name = slot.nameTransliteration
            if let mark {
                guard prayerMark(for: name, on: day) == nil,
                      canMarkPrayer(startingAt: slot.time, on: day) else { continue }
                setPrayerMark(name, on: day, mark: mark)
            } else if prayerMark(for: name, on: day) != nil {
                setPrayerMark(name, on: day, mark: nil)
            }
        }
        // A day recorded under other names than today's slots (marked while traveling, read at
        // home): whatever is still stored goes too.
        if mark == nil {
            for canonical in Self.canonicalObligatoryPrayers where prayerMark(for: canonical, on: day) != nil {
                setPrayerMark(canonical, on: day, mark: nil)
            }
        }
    }

    /// One prayer recorded as missed, for the make-up list.
    struct MissedPrayer: Identifiable, Equatable {
        let dayKey: String
        let date: Date
        /// One of the five canonical names.
        let prayerName: String
        var id: String { dayKey + "|" + prayerName }
    }

    /// Every prayer marked missed, newest day first and in day order within a day. Exempt days are
    /// left out: nothing was owed on them.
    func missedPrayers() -> [MissedPrayer] {
        let snapshot = trackerSnapshot()
        var result: [MissedPrayer] = []
        for (key, stored) in snapshot.marks where Self.isWellFormedTrackerDayKey(key) {
            if snapshot.exemptDays.contains(key) { continue }
            if let start = snapshot.activePauseStartKey, key >= start { continue }
            let marks = Self.canonicalMarks(of: stored)
            guard marks.values.contains(.missed),
                  let date = Self.prayerTrackerDayFormatter.date(from: key) else { continue }
            for name in Self.canonicalObligatoryPrayers where marks[name] == .missed {
                result.append(MissedPrayer(dayKey: key, date: date, prayerName: name))
            }
        }
        let order = Dictionary(uniqueKeysWithValues: Self.canonicalObligatoryPrayers.enumerated().map { ($1, $0) })
        return result.sorted {
            $0.dayKey != $1.dayKey
                ? $0.dayKey > $1.dayKey
                : (order[$0.prayerName] ?? 0) < (order[$1.prayerName] ?? 0)
        }
    }

    // MARK: - Prayer tracker: statistics support

    /// The tracker's day key for `date` - public counterpart of `prayerTrackerKey` for the stats engine.
    func trackerDayKey(for date: Date) -> String {
        prayerTrackerKey(for: date)
    }

    /// The day a tracker key names, at midday (so it reads back to the same key on a night the
    /// clocks change). Nil for anything that is not a well-formed key.
    func trackerDate(forDayKey key: String) -> Date? {
        guard Self.isWellFormedTrackerDayKey(key),
              let start = Self.prayerTrackerDayFormatter.date(from: key) else { return nil }
        return start.addingTimeInterval(12 * 3600)
    }

    /// One consistent snapshot of everything the statistics are computed from. Handing the decoded
    /// dictionaries out once lets the stats engine walk a whole year without a lookup-per-day through
    /// the accessor methods.
    func trackerSnapshot() -> (marks: [String: [String: PrayerMark]], exemptDays: Set<String>, activePauseStartKey: String?, resumeDays: Set<String>) {
        let startKey = mensesPauseActive ? mensesPauseStartDate.map(prayerTrackerKey(for:)) : nil
        return (loadPrayerTracker(), loadExemptDays(), startKey, loadResumeDays())
    }

    /// Drops the presence-checked tracker caches so the next read re-decodes from storage. Needed by the
    /// reset flows: after a defaults-domain wipe these caches kept serving the erased marks and exempt
    /// days until a cold launch (they don't key on the underlying data like the memo-style caches do).
    static func invalidateTrackerCaches() {
        prayerTrackerCache = nil
        exemptDaysCache = nil
        resumeDaysCache = nil
        congregationCache = nil
        sunnahCache = nil
    }

    /// The first day that has any mark or exemption - "tracking since". Nil until something is
    /// recorded. Only well-formed "yyyy-MM-dd" keys count: a single foreign or corrupt key (they
    /// tend to sort LOW) used to poison the lexicographic min AND send the stats walk on a
    /// years-long main-thread loop that read as a crash on the affected device.
    func trackerEarliestDayKey() -> String? {
        let marks = loadPrayerTracker().keys.filter(Self.isWellFormedTrackerDayKey).min()
        let exempt = loadExemptDays().filter(Self.isWellFormedTrackerDayKey).min()
        switch (marks, exempt) {
        case let (m?, e?): return min(m, e)
        default: return marks ?? exempt
        }
    }

    /// Exactly ten ASCII bytes, digits with dashes at 4 and 7 - the only shape every tracker key
    /// comparison in this file is valid for.
    static func isWellFormedTrackerDayKey(_ key: String) -> Bool {
        let bytes = Array(key.utf8)
        guard bytes.count == 10,
              bytes[4] == UInt8(ascii: "-"),
              bytes[7] == UInt8(ascii: "-") else { return false }
        for (index, byte) in bytes.enumerated() where index != 4 && index != 7 {
            guard byte >= UInt8(ascii: "0"), byte <= UInt8(ascii: "9") else { return false }
        }
        return true
    }

    // MARK: - The question a prayer notification asks

    /// A prayer notification reduced to what it announced: which time, how far ahead, and the instant
    /// that time falls on. Built by the scheduler for the notification it is about to write, and read
    /// back from a delivered one when it is tapped (`tappedPrayerNotification(from:deliveredAt:)`).
    struct PrayerNotificationMoment: Equatable {
        /// The time the notification is ABOUT: "Asr" for both "Time for Asr" and "30m until Asr".
        let name: String
        /// How many minutes before `prayerTime` it fires; 0 for the at-time notification.
        let minutesBefore: Int
        /// When `name` begins.
        let prayerTime: Date
    }

    /// "Did you pray X?", resolved: which prayer, the tracker day its answer belongs to, and when its
    /// window closes.
    struct PrayerQuestion: Equatable {
        /// The tracker name asked about ("Asr", "Jumuah", "Dhuhr/Asr").
        let prayerName: String
        /// What a person reads for it: the user's own spelling when the prayer was renamed.
        let displayName: String
        /// When the asked prayer began.
        let prayerTime: Date
        /// The civil day its answer is recorded on.
        let trackerDay: Date
        /// When its window closes, nil when that could not be worked out. Before this moment a prayer
        /// that was prayed was prayed on time, so "late" is not an answer anyone can honestly give
        /// (Abu, 2026-09-20: "only present the late option if it's clicked after the prayer time").
        let windowEnd: Date?

        func allowsLateAnswer(at now: Date = Date()) -> Bool {
            guard let windowEnd else { return true }
            return now >= windowEnd
        }
    }

    /// The obligatory prayer a notification is about, and the day the tracker files it under.
    ///
    /// "Time for Asr" is about Asr. Everything else - a reminder BEFORE a time, and the two deadlines
    /// that are not prayers (Shurooq, Islamic Midnight) - is about the prayer whose window that time
    /// closes: the last obligatory one to begin before it, so "30m until Asr" asks about Dhuhr and a
    /// pre-Fajr reminder asks about the Isha that began the previous evening.
    ///
    /// Resolved against the prayer lists of the days around the notification's OWN time, never
    /// against "now". The helpers this replaces (`naggedPrayerName`, `trackerDate(forMarking:)`) read
    /// today's stored list at the moment they ran, which went wrong three ways: Islamic Midnight is
    /// never a row of that list, so its cascade asked "Did you pray Islamic Midnight?" and its "Yes"
    /// recorded a mark under that name; a cascade scheduled in the morning checked YESTERDAY's answer
    /// (today's Dhuhr had not begun), so a diligent tracker lost the question from the body; and a
    /// notification tapped a day late marked today instead of the day it asked about.
    private func askedPrayer(for moment: PrayerNotificationMoment) -> (prayer: Prayer, day: Date, instances: [(prayer: Prayer, day: Date)])? {
        // Duhaa and the Last Third are nafl: nothing is owed, the tracker records only the five, and
        // neither closes an obligatory prayer's window, so they have nothing to ask.
        if Self.optionalPrayerNames.contains(moment.name), moment.name != "Islamic Midnight" { return nil }

        // Three lists, not two. The day before, because a pre-Fajr reminder asks about the Isha that
        // began the previous evening. The day after, because a list is computed for a civil DATE at
        // the prayer location: with the phone's clock in another zone than that location (a trip, a
        // manual city), "tomorrow's" Fajr can fall on today's date here - and a Shurooq tap that
        // could not see it asked about yesterday's Isha instead (measured: Mecca on a Pacific clock).
        var instances: [(prayer: Prayer, day: Date)] = []
        for offset in [-1, 0, 1] {
            guard let day = Calendar.current.date(byAdding: .day, value: offset, to: moment.prayerTime),
                  let list = getPrayerTimes(for: day) else { continue }
            instances += list
                .filter { Self.trackablePrayerNames.contains($0.nameTransliteration) }
                .map { ($0, day) }
        }
        instances.sort { $0.prayer.time < $1.prayer.time }

        let asked: (prayer: Prayer, day: Date)?
        if moment.minutesBefore == 0, Self.trackablePrayerNames.contains(moment.name) {
            // Matched by what the name COVERS, so a "Dhuhr/Asr" notification written while traveling
            // still finds Dhuhr once traveling mode is off (and the other way round).
            let coverage = Self.canonicalCoverage(of: moment.name)
            func distance(_ instance: (prayer: Prayer, day: Date)) -> TimeInterval {
                abs(instance.prayer.time.timeIntervalSince(moment.prayerTime))
            }
            asked = instances
                .filter { !Self.canonicalCoverage(of: $0.prayer.nameTransliteration).isDisjoint(with: coverage) }
                .min { distance($0) < distance($1) }
        } else {
            asked = instances.last { $0.prayer.time < moment.prayerTime.addingTimeInterval(-60) }
        }
        return asked.map { ($0.prayer, $0.day, instances) }
    }

    /// The question a prayer notification asks, or nil when it asks none (the nafl times, no location).
    func prayerQuestion(for moment: PrayerNotificationMoment) -> PrayerQuestion? {
        guard let asked = askedPrayer(for: moment) else { return nil }
        let name = asked.prayer.nameTransliteration

        let windowEnd: Date? = {
            // Isha's window closes at Islamic Midnight (Sahih Muslim 612), the EARLIEST deadline anyone
            // holds. From then on both answers are offered, and the one who holds that it runs to
            // Fajr answers "on time": the app still never rules on it (see the nagging deadlines).
            if Self.canonicalCoverage(of: name).contains("Isha") {
                guard let here = currentLocation else { return nil }
                return optionalPrayers(for: asked.day, at: here, duha: false, islamicMidnight: true, lastThird: false)
                    .first?.time
            }
            if name == "Fajr" {
                return getPrayerTimes(for: asked.day, fullPrayers: true)?
                    .first { $0.nameTransliteration == "Shurooq" }?.time
            }
            return asked.instances.first { $0.prayer.time > asked.prayer.time }?.prayer.time
        }()

        return PrayerQuestion(
            prayerName: name,
            displayName: asked.prayer.displayName,
            prayerTime: asked.prayer.time,
            trackerDay: asked.day,
            windowEnd: windowEnd
        )
    }

    /// Whether `question` still needs asking: not on an exempt day (the menses pause silences every
    /// "Did you pray?"), and not once it has ANY answer - prayed, late or recorded missed. Asking
    /// again would be exactly the nagging the mark was supposed to end.
    func isUnanswered(_ question: PrayerQuestion) -> Bool {
        !isTrackerExempt(on: question.trackerDay) && !isPrayerMarked(question.prayerName, on: question.trackerDay)
    }

    #if os(iOS)
    /// Reads a delivered prayer notification back into its moment, or nil for every other kind (Hijri
    /// events, refresh nags, the planner, the Quran reminders).
    ///
    /// Parsed from the IDENTIFIER ("<name>-<minutes>-y-m-d~<signature>", the name never contains "-")
    /// rather than from a new userInfo key, so the two weeks of notifications an older build already
    /// scheduled answer the same way as the ones this build writes.
    static func tappedPrayerNotification(from request: UNNotificationRequest, deliveredAt delivered: Date) -> PrayerNotificationMoment? {
        let fields = request.identifier.split(separator: "-")
        guard fields.count >= 2 else { return nil }
        let name = String(fields[0])
        guard notifTable[name] != nil else { return nil }

        let fired = (request.content.userInfo[intendedFireDateUserInfoKey] as? TimeInterval)
            .map(Date.init(timeIntervalSince1970:)) ?? delivered

        // A follow-up ("Dhuhr-a30-..."): it fired AFTER the prayer began and asks about that very
        // prayer, which is exactly what the at-time moment resolves to.
        if fields[1].hasPrefix(nagFollowUpMarker), let after = Int(fields[1].dropFirst()), after > 0 {
            return PrayerNotificationMoment(
                name: name,
                minutesBefore: 0,
                prayerTime: fired.addingTimeInterval(-TimeInterval(after) * 60)
            )
        }

        guard let minutes = Int(fields[1]), minutes >= 0 else { return nil }
        return PrayerNotificationMoment(
            name: name,
            minutesBefore: minutes,
            prayerTime: fired.addingTimeInterval(TimeInterval(minutes) * 60)
        )
    }
    #endif

    /// Whether a tracker slot can be marked yet: not before its time has come in.
    ///
    /// Only TODAY is ever gated. Past days must stay editable - filling in what you forgot to mark at
    /// the time is what the history views are for - and future days are already blocked a whole day at
    /// a time by `isFuture`. This was a switch ("Mark Only After the Time Begins", off by default)
    /// until 2026-10-19; it is the one behaviour now (Abu), so the row reads as "what is left to
    /// pray" rather than "what is left to tick".
    ///
    /// Takes the slot's own `time` rather than looking the prayer up by name, so combined traveling
    /// rows ("Dhuhr/Asr") and Jumuah gate off the time actually shown for them.
    func canMarkPrayer(startingAt start: Date, on date: Date, at now: Date = Date()) -> Bool {
        guard Calendar.current.isDate(date, inSameDayAs: now) else { return true }
        return start <= now
    }

    /// The full "Yes, I prayed it" handling shared by the notification's action buttons and the in-app
    /// question: the mark goes on the day the question was about, and the reminders still asking it
    /// go quiet. `setPrayerMark` silences the cascades it can work out from the day; the one the
    /// answered notification itself belongs to is cancelled by name, whatever day it is from.
    func answer(_ question: PrayerQuestion, mark: PrayerMark, from moment: PrayerNotificationMoment) {
        #if os(iOS)
        if mark.isPrayed { UsageLog.prayerMarked(question.prayerName, on: question.trackerDay) }
        #endif
        setPrayerMark(question.prayerName, on: question.trackerDay, mark: mark)
        if moment.minutesBefore > 0 {
            cancelNagCascade(before: moment.name, at: moment.prayerTime)
        }
    }

    #if os(iOS)
    /// Another reminder's buttons (the Quran Planner's), registered with the prayers': a registration replaces them all.
    static var otherNotificationCategories: Set<UNNotificationCategory> = []

    /// The category set handed to `setNotificationCategories`: the buttons a prayer notification
    /// shows when it is pressed and held.
    ///
    /// A category's buttons are fixed when the notification is SCHEDULED - iOS cannot add or drop
    /// one after delivery - so "late" is decided per notification from when it fires (see
    /// `makePrayerNotificationRequest`), and the prayer's name is in every title: "30m until Asr"
    /// asks about Dhuhr, and a bare "Yes, I prayed it" under it would be read as Asr. One pair of
    /// categories per tracker name, titled with the user's own spelling; every scheduling pass
    /// re-registers them, so a rename or a traveling flip reaches the titles. No `.foreground`
    /// option: answering from the lock screen marks the tracker and silences the remaining
    /// reminders without ever opening the app.
    func prayerNotificationCategories() -> Set<UNNotificationCategory> {
        func action(_ identifier: String, _ title: String) -> UNNotificationAction {
            UNNotificationAction(identifier: identifier, title: title, options: [])
        }
        // After the answers, on every prayer notification (Abu, 2026-12-14: hold it down to "pause
        // for today and change notification settings"). A notification's buttons cannot hold a
        // menu, so "Pause for Today" opens the app on the three choices (`PauseNotificationsDialog`)
        // and the other opens Notification Settings. Four buttons at most, which is what iOS shows.
        let rest = [
            UNNotificationAction(identifier: Self.pauseTodayActionIdentifier,
                                 title: String(localized: "Pause for Today"), options: [.foreground]),
            UNNotificationAction(identifier: Self.notificationSettingsActionIdentifier,
                                 title: String(localized: "Notification Settings"), options: [.foreground]),
        ]
        var categories: Set<UNNotificationCategory> = [
            UNNotificationCategory(
                identifier: Self.nagCategoryIdentifier,
                actions: [
                    action(Self.nagActionMarkPrayedIdentifier, String(localized: "Yes, on time")),
                    action(Self.nagActionMarkPrayedLateIdentifier, String(localized: "Yes, but late")),
                ] + rest,
                intentIdentifiers: [],
                options: []
            ),
        ]
        for name in Self.trackablePrayerNames.sorted() {
            let shown = shownPrayerName(for: name)
            categories.insert(UNNotificationCategory(
                identifier: Self.prayerCategoryIdentifier(asking: name, offersLate: false),
                actions: [action(Self.nagActionMarkPrayedIdentifier, String(localized: "Yes, I prayed \(shown)"))] + rest,
                intentIdentifiers: [],
                options: []
            ))
            categories.insert(UNNotificationCategory(
                identifier: Self.prayerCategoryIdentifier(asking: name, offersLate: true),
                actions: [
                    action(Self.nagActionMarkPrayedIdentifier, String(localized: "Prayed \(shown) on time")),
                    action(Self.nagActionMarkPrayedLateIdentifier, String(localized: "Prayed \(shown) late")),
                ] + rest,
                intentIdentifiers: [],
                options: []
            ))
        }
        return categories.union(Self.otherNotificationCategories)
    }

    /// Removes the delivered (already shown) prayer notifications that ask about `prayerName` on
    /// `day`. Once it is marked, the adhan, the follow-up and any nags still sitting in Notification
    /// Center are answered, and a stack of them was the "million notifications" (Abu, 2026-10-19).
    /// Acting on one of them removes that one by itself; this takes the rest. Resolved through the
    /// same question a tap asks, so it finds a traveling day's "Dhuhr/Asr" for "Dhuhr" and never
    /// touches the Hijri events, the Sunnah reminders or the planner (none of them read as a prayer
    /// notification to `tappedPrayerNotification`).
    func removeDeliveredPrayerNotifications(asking prayerName: String, on day: Date) {
        let target = Self.canonicalCoverage(of: prayerName)
        guard !target.isEmpty else { return }
        let center = UNUserNotificationCenter.current()
        center.getDeliveredNotifications { delivered in
            guard !delivered.isEmpty else { return }
            // The resolver reads Settings and the prayer cache: main-confined.
            DispatchQueue.main.async {
                let ids = delivered.filter { notification in
                    guard let moment = Self.tappedPrayerNotification(from: notification.request, deliveredAt: notification.date),
                          let question = self.prayerQuestion(for: moment) else { return false }
                    return Calendar.current.isDate(question.trackerDay, inSameDayAs: day)
                        && !Self.canonicalCoverage(of: question.prayerName).isDisjoint(with: target)
                }.map(\.request.identifier)
                if !ids.isEmpty {
                    center.removeDeliveredNotifications(withIdentifiers: ids)
                }
            }
        }
    }

    /// Removes every delivered prayer notification that fired before `boundary`, the start of the
    /// prayer that has just come in: "get rid of them all once a new prayer comes in" (Abu,
    /// 2026-10-19). The new prayer's own adhan fires AT the boundary and stays; everything about the
    /// prayer before it - its adhan, its reminders, the nags that asked about it - is over. Runs when
    /// the current prayer rolls over while the app is open, and on the next launch or refresh
    /// otherwise; nothing of the app runs on the lock screen in between.
    func removeDeliveredPrayerNotifications(firedBefore boundary: Date) {
        let center = UNUserNotificationCenter.current()
        center.getDeliveredNotifications { delivered in
            let ids = delivered.filter { notification in
                guard Self.tappedPrayerNotification(from: notification.request, deliveredAt: notification.date) != nil else {
                    return false
                }
                let fired = (notification.request.content.userInfo[Self.intendedFireDateUserInfoKey] as? TimeInterval)
                    .map(Date.init(timeIntervalSince1970:)) ?? notification.date
                return fired < boundary
            }.map(\.request.identifier)
            if !ids.isEmpty {
                center.removeDeliveredNotifications(withIdentifiers: ids)
            }
        }
    }
    #endif

    /// Cancels the pending nags leading up to `prayerTime`. A cascade can straddle civil midnight
    /// (Islamic Midnight at 00:10 starts nagging at 23:40), and its identifiers carry the day each nag
    /// FIRES on, so both days are swept.
    private func cancelNagCascade(before cascadePrayerName: String, at prayerTime: Date) {
        let lead = naggingStart(forDeadline: Self.nagDeadlineID(forCascadeBefore: cascadePrayerName))
        let firstNag = prayerTime.addingTimeInterval(-Double(lead) * 60)
        cancelPendingNags(cascadePrayerName: cascadePrayerName, on: prayerTime)
        if !Calendar.current.isDate(firstNag, inSameDayAs: prayerTime) {
            cancelPendingNags(cascadePrayerName: cascadePrayerName, on: firstNag)
        }
    }

    /// Isha has a second deadline with a cascade of its own, Islamic Midnight, which is never a row of
    /// the stored list - so the successor walk in `cancelNagsAboutPrayer` cannot find it, and marking
    /// Isha in the tracker left that cascade asking. `day` is the civil day Isha was recorded on.
    private func cancelMidnightNags(aboutIshaOf day: Date) {
        guard naggingMode, naggingIslamicMidnight, let here = currentLocation,
              let midnight = optionalPrayers(for: day, at: here, duha: false, islamicMidnight: true, lastThird: false)
                .first?.time
        else { return }
        cancelNagCascade(before: "Islamic Midnight", at: midnight)
    }

    /// Removes today's still-pending nag notifications scheduled under `cascadePrayerName`. Only the
    /// nag-cascade offsets go - the at-time adhan (minutes 0) and the user's own single
    /// pre-notification minute survive, since those announce the NEXT prayer, which is still coming.
    func cancelPendingNags(cascadePrayerName: String, on date: Date = Date()) {
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: date)
        guard let y = comps.year, let m = comps.month, let d = comps.day else { return }
        // The date is no longer the END of the identifier: a content signature may follow it (see
        // `notificationContentSignature`), so this matches the date SEGMENT rather than a suffix.
        // Matched without the signature on purpose - a nag scheduled under the previous wording must
        // still be cancellable, or answering the tracker would leave yesterday's cascade nagging.
        let datePart = "-\(y)-\(m)-\(d)"
        let prefix = "\(cascadePrayerName)-"

        var cancellableMinutes = naggingCascade(forCascadeBefore: cascadePrayerName)
        // The pre-notification's minute is spared only if there is a pre-notification: with the
        // prayer's alerts off, that minute is a nag like the rest, and it kept asking after the mark.
        if let prefs = Self.notifTable[cascadePrayerName], self[keyPath: prefs.enabled] {
            cancellableMinutes.remove(self[keyPath: prefs.preMinutes])
        }
        cancellableMinutes.remove(0)
        guard !cancellableMinutes.isEmpty else { return }

        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter { id in
                // Either "…-y-m-d" or "…-y-m-d~<signature>"; the signature can only be last.
                guard id.hasPrefix(prefix),
                      id.hasSuffix(datePart) || id.contains(datePart + "~") || id.contains(datePart + "#") else { return false }
                // "Name-minutes-y-m-d": the name never contains "-", so minutes is the 2nd field.
                let fields = id.split(separator: "-")
                guard fields.count >= 2, let minutes = Int(fields[1]) else { return false }
                return cancellableMinutes.contains(minutes)
            }
            if !ids.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: ids)
            }
        }
    }

    /// Silences today's remaining nags ABOUT `prayerName` - they are scheduled under the next
    /// nag-owning prayer's identifier, so resolve that successor and cancel its cascade.
    ///
    /// Matched by canonical coverage, not name equality, so marking "Dhuhr" from the history view still
    /// finds the traveling-mode "Dhuhr/Asr" row (and vice versa). When there is no successor left today
    /// (Isha, or the combined Maghrib/Isha), the nags about it live under TOMORROW's Fajr - cancel there.
    private func cancelNagsAboutPrayer(_ prayerName: String) {
        guard let ordered = prayers?.prayers.sorted(by: { $0.time < $1.time }) else { return }
        let target = Self.canonicalCoverage(of: prayerName)
        guard let index = ordered.firstIndex(where: {
            $0.nameTransliteration == prayerName
                || !Self.canonicalCoverage(of: $0.nameTransliteration).isDisjoint(with: target)
        }) else { return }

        if let successor = ordered.dropFirst(index + 1).first(where: {
            Self.nagCascadeOwnerNames.contains($0.nameTransliteration)
        }) {
            cancelPendingNags(cascadePrayerName: successor.nameTransliteration)
        } else if let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date()) {
            cancelPendingNags(cascadePrayerName: "Fajr", on: tomorrow)
        }
    }

    /// userInfo key carrying the absolute instant (epoch seconds) a scheduled notification is FOR. The
    /// foreground delegate compares it to "now" at delivery and silences anything that arrives late.
    static let intendedFireDateUserInfoKey = "intendedFireDate"

    // MARK: A simulator stays quiet

    /// A simulator's sound comes out of the Mac it runs on, and one booted from the command line has
    /// no window to show it is there. One left running kept its two weeks of scheduled adhans and
    /// rang them through the Mac at its own location's times: San Francisco by default, ten to
    /// twenty minutes after Irvine's (Abu, 2026-11-16: "adhan randomly playing especially late on my
    /// mac"). So in a simulator nothing the clock starts makes a sound: the scheduled prayer
    /// notifications carry none, and the in-app adhan plays at volume zero. Banners, the playing
    /// card and every decision are unchanged. To hear them there, launch once with
    /// `-seedBool simulatorAdhanSound=1` (`=0` goes quiet again). Always false on a device.
    static var mutesAdhanInSimulator: Bool {
        #if targetEnvironment(simulator)
        return !UserDefaults.standard.bool(forKey: simulatorAdhanSoundKey)
        #else
        return false
        #endif
    }

    static let simulatorAdhanSoundKey = "simulatorAdhanSound"
    static let simulatorScheduleSoundKey = "simulatorScheduleBuiltWithSound"

    /// True while a simulator's pending schedule was built before the rule above, or under the other
    /// answer to it. A fetch then rebuilds it once (`fetchPrayerTimesCore`): a plain launch
    /// reschedules nothing while today's times are current, so without this a simulator already
    /// holding two weeks of adhans kept ringing, and the switch did nothing until the next day.
    static var simulatorScheduleIsStale: Bool {
        #if targetEnvironment(simulator)
        return (UserDefaults.standard.object(forKey: simulatorScheduleSoundKey) as? Bool) != !mutesAdhanInSimulator
        #else
        return false
        #endif
    }

    /// A pass has settled the pending prayer requests under the current answer: it rebuilt them, or
    /// it cleared the queue, or nothing can be delivered at all.
    static func noteSimulatorScheduleBuilt() {
        #if targetEnvironment(simulator)
        UserDefaults.standard.set(!mutesAdhanInSimulator, forKey: simulatorScheduleSoundKey)
        #endif
    }

    /// One `UNNotificationSound` per filename: a scheduling pass builds a few hundred candidate
    /// requests, and every one of them made its own sound object for one of the two or three files
    /// in play. Touched from `notificationBuildQueue` (serial) and, for the one-shot schedulers, main;
    /// the two never overlap in practice, and a duplicate sound object would be harmless.
    #if os(iOS)
    private static var notificationSoundCache: [String: UNNotificationSound] = [:]

    private static func notificationSound(named filename: String) -> UNNotificationSound {
        if let cached = notificationSoundCache[filename] { return cached }
        let sound = UNNotificationSound(named: UNNotificationSoundName(filename))
        notificationSoundCache[filename] = sound
        return sound
    }
    #endif

    /// The bundled sound file for a prayer notification, nil for the system default. A filename, not a
    /// `UNNotificationSound`: the sound object is built with the request, off main.
    private func prayerNotificationSoundFile(for prayer: Prayer, minutesBefore: Int?,
                                             nag: (isNag: Bool, isLastCall: Bool) = (false, false)) -> String? {
        #if os(iOS)
        // A nag may play a tone of its own, and its last call may play Alarm whatever the rest play:
        // the one reminder of the cascade there is no later chance to hear.
        if nag.isLastCall, naggingLoudLastCall, let alarm = alertToneSoundFilename(for: "alarm") {
            return alarm
        }
        if nag.isNag, Self.supportedAlertToneIDs.contains(naggingSound) {
            return alertToneSoundFilename(for: naggingSound)
        }

        // Only an obligatory prayer's AT-TIME notification may play the adhan. Everything else - a
        // pre-alert, one of the non-obligatory times (Shurooq, Duhaa, Islamic Midnight, Last Third), or a
        // prayer whose adhan is switched off - is TELLING rather than CALLING, and gets the alert tone.
        //
        // Those three cases used to return `.default`, so they were the system tri-tone and gave no clue
        // which app they came from. See `alertToneSoundFilename`.
        let callsToPrayer = Self.adhanEligiblePrayerNames.contains(prayer.nameTransliteration)
            && minutesBefore == nil
            && playsAdhanSound(forPrayer: prayer.nameTransliteration)

        if callsToPrayer {
            let length = adhanClipLength(forPrayer: prayer.nameTransliteration)
            return adhanNotificationSoundFilename(for: adhanNotificationSound, length: length)
        }

        return alertToneSoundFilename(for: alertToneSound)
        #else
        // The Watch schedules its own notifications and bundles no clips at all (its 43 cafs were dead
        // weight until 2026-08-29: nothing on the watch ever played one).
        return nil
        #endif
    }

    /// Whether the reminder `minutes` before `prayer` is a nag delivery, and whether it is the LAST one
    /// of its cascade (the one that may play Alarm and carry a verse).
    ///
    /// The pause is part of this test, not only of `offsets(for:before:)`: a plain pre-notification
    /// that merely shares a cascade's minute must stay plain while nagging is paused, instead of
    /// asking "Did you pray?" through the pause. iOS only, like the question itself: the tracker the
    /// nags ask about does not exist on the watch.
    private func nagDelivery(minutes: Int?, before prayer: Prayer, firingAt triggerTime: Date) -> (isNag: Bool, isLastCall: Bool) {
        #if os(iOS)
        guard let m = minutes, m != 0, naggingMode,
              let prefs = Self.notifTable[prayer.nameTransliteration],
              self[keyPath: prefs.nagging],
              !isNaggingPaused(at: triggerTime) else { return (false, false) }
        let cascade = naggingCascade(forCascadeBefore: prayer.nameTransliteration)
        guard cascade.contains(m) else { return (false, false) }
        return (true, m == cascade.min())
        #else
        return (false, false)
        #endif
    }

    // MARK: Nagging: the follow-up after the adhan

    /// Whether any switched-on deadline asks about `name`, which is what entitles it to a follow-up:
    /// someone who turned off both Isha deadlines to keep their nights quiet does not want
    /// "Have you prayed Isha yet?" at 10 PM either. The mapping is `NaggingDeadline.all` read the
    /// other way round (the prayer asked about, to the deadlines that ask it).
    private func nagFollowUpApplies(to name: String) -> Bool {
        switch name {
        case "Fajr": return naggingSunrise
        case "Dhuhr", "Jumuah": return naggingAsr
        case "Asr", "Dhuhr/Asr": return naggingMaghrib
        case "Maghrib": return naggingIsha
        case "Isha", "Maghrib/Isha": return naggingIslamicMidnight || naggingFajr
        default: return false
        }
    }

    /// When the check-in after `prayer` arrives, or nil when it is off, not wanted for this prayer, or would
    /// land inside the reminders that close the prayer's time. Marks and pauses are the caller's.
    private func nagFollowUpTime(for prayer: Prayer, in dayList: [Prayer]) -> Date? {
        guard naggingMode, naggingFollowUpMinutes > 0, nagFollowUpApplies(to: prayer.nameTransliteration) else { return nil }
        let fireDate = prayer.time.addingTimeInterval(Double(naggingFollowUpMinutes) * 60)
        guard let next = dayList.filter({ $0.time > prayer.time }).min(by: { $0.time < $1.time }) else { return fireDate }
        var takeover = next.time.addingTimeInterval(-5 * 60)
        if let prefs = Self.notifTable[next.nameTransliteration], self[keyPath: prefs.nagging] {
            let lead = naggingStart(forDeadline: Self.nagDeadlineID(forCascadeBefore: next.nameTransliteration))
            takeover = next.time.addingTimeInterval(-Double(lead) * 60)
        }
        return fireDate < takeover ? fireDate : nil
    }

    // MARK: A day of notifications, for the preview

    /// One prayer's part of a day of notifications: what Prayer Notifications' preview draws in one line.
    struct NotificationDayRow: Identifiable, Equatable {
        /// The canonical name, a traveler's pair included ("Dhuhr/Asr").
        let name: String
        let displayName: String
        let begins: Date
        /// The prayer's own switch.
        let isOn: Bool
        /// On, and with the adhan rather than the alert tone.
        let playsAdhan: Bool
        /// The reminder before it.
        let reminder: Date?
        /// Every "Did you pray?" about it, the check-in included, in order.
        let questions: [Date]
        var id: String { name }
    }

    /// The day `day` as the current choices would send it, prayer by prayer, whether or not its moments have
    /// passed. Marks in the tracker are left out: they stop a question on the day itself, and this is the
    /// usual day. Empty with no place to work the times out for.
    func notificationDay(on day: Date = Date(), keeping kept: Set<String> = []) -> [NotificationDayRow] {
        guard let base = getPrayerTimes(for: day) else { return [] }
        let nextFajr = Calendar.current.date(byAdding: .day, value: 1, to: day)
            .flatMap { getPrayerTimes(for: $0) }?.first { $0.nameTransliteration == "Fajr" }
        return notificationDay(prayersIncludingNaggedTimes(base, for: day), nextFajr: nextFajr, keeping: kept)
    }

    /// The same, from the day's list (`prayersIncludingNaggedTimes`) and the Fajr that ends its night. The
    /// scheduler's own rules throughout (`offsets(for:before:)`, `naggingCascade(forCascadeBefore:)`,
    /// `nagFollowUpTime`), so the preview cannot promise what the app would not send. `kept` are the optional
    /// times that keep their line though they are off: the ones just turned off there.
    func notificationDay(_ list: [Prayer], nextFajr: Prayer?, keeping kept: Set<String> = []) -> [NotificationDayRow] {
        let list = list.sorted { $0.time < $1.time }
        let asksNow = naggingMode && naggingPauseEnd == nil

        // Each time that ends a prayer asks about the obligatory prayer before it (`nagCascadeIsAnswered`). The
        // day's own Fajr asks about last night's Isha, so tonight's is asked about by tomorrow's.
        var questions: [String: [Date]] = [:]
        if asksNow {
            for end in list + (nextFajr.map { [$0] } ?? []) {
                guard let prefs = Self.notifTable[end.nameTransliteration], self[keyPath: prefs.nagging],
                      let asked = list.last(where: { $0.time < end.time && $0.nameTransliteration != end.nameTransliteration
                          && Self.trackablePrayerNames.contains($0.nameTransliteration) })
                else { continue }
                questions[asked.nameTransliteration, default: []] += naggingCascade(forCascadeBefore: end.nameTransliteration)
                    .map { end.time.addingTimeInterval(-Double($0) * 60) }
            }
        }

        return list.compactMap { prayer in
            let name = prayer.nameTransliteration
            guard let prefs = Self.notifTable[name] else { return nil }
            let isObligatory = Self.trackablePrayerNames.contains(name)
            // Islamic Midnight can be here only as the end of Isha (see `offsets(for:before:)`).
            let isOn = self[keyPath: prefs.enabled] && (name != "Islamic Midnight" || showIslamicMidnight)
            // The optional times and Shurooq only while they send something: the five are the page's subject.
            guard isObligatory || isOn || kept.contains(name) else { return nil }
            let lead = self[keyPath: prefs.preMinutes]
            let reminds = isOn && lead > 0 && pauseEnd(.preNotifications) == nil
            let checkIn = asksNow && isObligatory ? nagFollowUpTime(for: prayer, in: list) : nil
            return NotificationDayRow(
                name: name, displayName: prayer.displayName, begins: prayer.time, isOn: isOn,
                playsAdhan: isOn && isObligatory && adhanNotificationSound != "default" && playsAdhanSound(forPrayer: name),
                reminder: reminds ? prayer.time.addingTimeInterval(-Double(lead) * 60) : nil,
                questions: ((questions[name] ?? []) + (checkIn.map { [$0] } ?? [])).sorted())
        }
    }

    /// One prayer's own notification, by the name its row carries (a pair's is its first prayer's).
    func setNotification(_ on: Bool, forPrayer name: String) {
        guard let prefs = Self.notifTable[name], self[keyPath: prefs.enabled] != on else { return }
        self[keyPath: prefs.enabled] = on
    }

    /// The identifier marker of a follow-up: "Dhuhr-a30-2026-9-20". The "a" (after) keeps the second
    /// field from parsing as minutes-BEFORE, so `cancelPendingNags` never mistakes one for a cascade
    /// step, while the "<name>-" prefix keeps it inside this scheduler's prune namespace. Its date
    /// is the PRAYER's day, not the day it fires on (an Isha follow-up can fire past midnight), so
    /// marking a prayer can cancel exactly its own.
    private static let nagFollowUpMarker = "a"

    /// "Have you prayed Dhuhr yet?", `naggingFollowUpMinutes` after it began, while it is unmarked.
    ///
    /// The deadline cascades only speak when a window is about to close, which teaches praying at
    /// the last minute. This is the other half: one nudge early in the window. It is skipped when it
    /// would land inside the closing cascade (which has taken over by then) or past the next time.
    private func makeNagFollowUpRequest(for prayer: Prayer, in dayList: [Prayer], on day: Date, city: String) -> (spec: PendingNotificationSpec, date: Date)? {
        #if os(iOS)
        let name = prayer.nameTransliteration
        let after = naggingFollowUpMinutes
        guard naggingMode, after > 0,
              Self.trackablePrayerNames.contains(name),
              nagFollowUpApplies(to: name),
              !isTrackerExempt(on: day), !isPrayerMarked(name, on: day) else { return nil }

        guard let fireDate = nagFollowUpTime(for: prayer, in: dayList), fireDate > Date(),
              !isNaggingPaused(at: fireDate), !areNotificationsPaused(at: fireDate) else { return nil }

        // The next time on the list closes (or, for Isha, nearly closes) this prayer's window.
        let next = dayList.filter { $0.time > prayer.time }.min { $0.time < $1.time }

        let askedPart = prayerNotificationEnglishNames
            ? prayer.displayName + (Self.prayerEnglishMeanings[name].map { " (\($0))" } ?? "")
            : prayer.displayName
        // "ends at" only where the end is not in dispute: Isha's is (Islamic Midnight or Fajr), and
        // the app does not rule on it (see the nagging deadlines).
        let endsPart: String = {
            guard let next, !Self.canonicalCoverage(of: name).contains("Isha") else { return "" }
            return " [\(String(localized: "ends at \(formatDate(next.time))"))]"
        }()
        let body = String(localized: "Have you prayed \(askedPart) yet? It began \(after)m ago in \(city)")
            + (travelingMode ? " " + String(localized: "(traveling)") : "")
            + endsPart

        var trigger = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fireDate)
        trigger.timeZone = Calendar.current.timeZone
        let stamp = Calendar.current.dateComponents([.year, .month, .day], from: day)
        let id = "\(name)-\(Self.nagFollowUpMarker)\(after)-\(stamp.year ?? 0)-\(stamp.month ?? 0)-\(stamp.day ?? 0)"
            + Self.notificationContentSignature(self)
        // Its buttons follow the rule every prayer notification follows (see
        // `makePrayerNotificationRequest`): it fires inside the window, so one "Yes, I prayed X".
        let followUpMoment = PrayerNotificationMoment(name: name, minutesBefore: 0, prayerTime: prayer.time)
        let category = prayerQuestion(for: followUpMoment).map {
            Self.prayerCategoryIdentifier(asking: $0.prayerName, offersLate: $0.allowsLateAnswer(at: fireDate))
        } ?? Self.nagCategoryIdentifier
        let spec = PendingNotificationSpec(
            identifier: id,
            body: body,
            soundFile: prayerNotificationSoundFile(for: prayer, minutesBefore: after, nag: (true, false)),
            categoryIdentifier: category,
            intendedFireDate: fireDate,
            trigger: trigger
        )
        return (spec, fireDate)
        #else
        return nil
        #endif
    }

    /// Removes the pending follow-ups about `prayerName` on `day` (the prayer's own day, which is
    /// what their identifiers carry). Matched by coverage, so marking "Dhuhr" from the history view
    /// still finds a traveling day's "Dhuhr/Asr" follow-up.
    private func cancelNagFollowUps(about prayerName: String, on day: Date) {
        #if os(iOS)
        let target = Self.canonicalCoverage(of: prayerName)
        guard !target.isEmpty else { return }
        let comps = Calendar.current.dateComponents([.year, .month, .day], from: day)
        guard let y = comps.year, let m = comps.month, let d = comps.day else { return }
        let datePart = "-\(y)-\(m)-\(d)"

        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let ids = requests.map(\.identifier).filter { id in
                guard id.hasSuffix(datePart) || id.contains(datePart + "~") else { return false }
                let fields = id.split(separator: "-")
                guard fields.count >= 2, fields[1].hasPrefix(Self.nagFollowUpMarker),
                      Int(fields[1].dropFirst()) != nil else { return false }
                return !Self.canonicalCoverage(of: String(fields[0])).isDisjoint(with: target)
            }
            if !ids.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: ids)
            }
        }
        #endif
    }

    /// Builds an at-time / pre-notification prayer request. `isAdhan` marks the at-time notification of a
    /// main prayer (the one that carries the adhan sound) so the scheduler can prioritize it.
    ///
    /// `note` is a bracketed aside after the body, like Fajr's "[ends at 6:12 AM]": the one prayer
    /// Traveling Mode announces apart from its pair says so there (`travelingGapPrayer`).
    /// What makes a prayer notification one of a flight's (`FlightTimeline.inFlight`): where the
    /// flight is going, whether the time rests on the timetable or on a recent fix, and for Fajr
    /// the flight's own sunrise.
    struct FlightNotice {
        var destination: String?
        var isEstimate: Bool
        var endsAt: Date?
    }

    #if os(iOS)
    /// The announcement of a flight's prayer that, by the newest fix, came in within the last
    /// quarter of an hour. Used only if the one set for its earlier time is still waiting to go out.
    private func makeOverdueFlightRequest(for prayer: Prayer, city: String, notice: FlightNotice) -> PendingNotificationSpec? {
        let since = Date().timeIntervalSince(prayer.time)
        guard since >= 0, since < 15 * 60 else { return nil }
        return makePrayerNotificationRequest(for: prayer, preNotificationTime: nil, city: city, flight: notice,
                                             firingAt: Date().addingTimeInterval(10))?.spec
    }
    #endif

    /// `timeZone`: the clock the body's times are printed on, for a prayer in another place (the
    /// arrival city of a flight). `flight`: the prayer comes in aboard an aircraft.
    private func makePrayerNotificationRequest(for prayer: Prayer, preNotificationTime minutes: Int?, city: String, note: String? = nil,
                                               timeZone: TimeZone? = nil, flight: FlightNotice? = nil,
                                               firingAt: Date? = nil) -> (spec: PendingNotificationSpec, date: Date, isAdhan: Bool)? {
        let triggerTime: Date = firingAt ?? {
            if let m = minutes, m != 0 {
                return Calendar.current.date(byAdding: .minute, value: -m, to: prayer.time) ?? prayer.time
            }
            return prayer.time
        }()

        guard triggerTime > Date() else { return nil }

        // Every prayer notification carries the "Did you pray X?" buttons, not only the nags (Abu,
        // 2026-10-19): the adhan, a plain pre-notification and a nag alike answer from the lock
        // screen. The question comes from the same resolver a tap uses, so the buttons, the body and
        // the in-app question can never name different prayers.
        //
        // WHICH buttons is settled here, because iOS fixes a notification's actions when it is
        // scheduled and cannot add or drop one after delivery. "Late" is offered only when the asked
        // prayer's window has already closed by the time this fires (a pre-Fajr reminder asking
        // about Isha, Shurooq asking about Fajr, Islamic Midnight asking about Isha); until then a
        // prayer that was prayed was prayed on time, so there is one "yes". Read after the window
        // closes, that single button still records on time; the in-app question a tap raises is the
        // one that can offer "late" then (`PrayerNotificationPrompt`).
        var categoryIdentifier: String?
        /// Set for a nag delivery: the body names the prayer being asked about instead of only the
        /// approaching time (see `nagBody`).
        var nagAskedName: String?
        let delivery = nagDelivery(minutes: minutes, before: prayer, firingAt: triggerTime)
        #if os(iOS)
        let moment = PrayerNotificationMoment(name: prayer.nameTransliteration, minutesBefore: minutes ?? 0, prayerTime: prayer.time)
        // A time that is not itself one of the five (Shurooq) asks about "the prayer before it", and
        // that is read off THIS place's list. Aboard a flight or in the arrival city the prayer
        // before it is another one (measured: a sunrise over the Atlantic asked "Did you pray
        // Isha?", Irvine's current prayer at that instant), so such a notification asks nothing.
        let asksAboutAnotherPlace = (flight != nil || timeZone != nil)
            && !Self.trackablePrayerNames.contains(prayer.nameTransliteration)
        if !asksAboutAnotherPlace, !(flight != nil && minutes != nil), let question = prayerQuestion(for: moment) {
            categoryIdentifier = Self.prayerCategoryIdentifier(
                asking: question.prayerName,
                offersLate: question.allowsLateAnswer(at: triggerTime)
            )
            // Already answered (prayed, late, or recorded missed): the cascade is still scheduled for
            // tomorrow, but TODAY's remaining nags must not ask again - that is the nagging the mark
            // was meant to end. `cancelPendingNags` handles the live case; this covers a reschedule
            // that happens after the answer.
            // Nor during the menses pause: its cascades are never scheduled, but an ordinary reminder set
            // for one of a cascade's minutes still is, and it asked (found 2026-12-25).
            if delivery.isNag, isUnanswered(question), !isTrackerExempt(on: Date()) {
                nagAskedName = question.prayerName
            }
        }
        #endif
        // One that asks nothing is an ordinary reminder, and sounds like one.
        let nag = nagAskedName == nil ? (isNag: false, isLastCall: false) : delivery

        var comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: triggerTime)
        // Pin the trigger to the zone the prayer time was computed in. Without an explicit timeZone,
        // iOS re-interprets these WALL-CLOCK components in whatever zone the device is in at delivery -
        // fly across time zones and a "1:30 PM Dhuhr/Asr" fires when the NEW local clock reads 1:30,
        // which can land anywhere in the day (the "Dhuhr/Asr adhan past Isha" report). Pinned, the
        // trigger stays the absolute instant the prayer actually occurs.
        comps.timeZone = Calendar.current.timeZone

        // The signature is part of the IDENTIFIER, and that is what makes a wording change actually
        // land (Abu, 2026-09-19: "some notifications wouldn't be updated").
        //
        // `center.add` replaces a pending request only when the identifier matches exactly, and the
        // prune only removes ids this pass did not ask for. So with a body-independent id, a pending
        // notification whose id matched but whose TEXT had changed kept the old text forever: the add
        // replaced it with identical-looking content only if this pass happened to re-add that exact
        // day, and everything past the ~60-request cap was never revisited at all. Flipping the
        // English-names switch left days of already-scheduled notifications reading the old way.
        //
        // Folding the body-affecting settings into the id means those stale requests no longer match
        // anything desired, so the prune deletes them and the new wording is added in their place.
        // A flight's prayer carries "f": its time is the aircraft's, so it must never share an
        // identifier with (and be replaced by, or replace) the ground list's prayer of that day.
        let signature = Self.notificationContentSignature(self)
        let id = "\(prayer.nameTransliteration)-\(minutes ?? 0)-\(comps.year ?? 0)-\(comps.month ?? 0)-\(comps.day ?? 0)"
            + (flight == nil ? signature : (signature.isEmpty ? "~f" : signature + "f"))
        // `intendedFireDate` is the absolute instant this notification is FOR. The foreground delegate
        // reads it and silences any delivery that arrives well past its moment - an adhan belongs to its
        // prayer time, never to "whenever the system got around to it".
        let spec = PendingNotificationSpec(
            identifier: id,
            body: {
                #if os(iOS)
                if let asked = nagAskedName, let m = minutes {
                    let question = nagBody(asked: asked, cascade: prayer, minutes: m, city: city, timeZone: timeZone)
                    guard nag.isLastCall, naggingAyahInLastCall else { return question }
                    let ayah = Self.nagAyah(for: prayer.time)
                    return question + "\n\u{201C}\(ayah.text)\u{201D} (\(ayah.reference))"
                }
                #endif
                if let flight { return flightBody(prayer: prayer, minutesBefore: minutes, notice: flight) }
                let body = buildBody(prayer: prayer, minutesBefore: minutes, city: city, timeZone: timeZone)
                return note.map { "\(body) [\($0.localizedDigits)]" } ?? body
            }(),
            // In a cabin the adhan is not this phone's to sound: a flight's prayers arrive with the
            // system's short tone, whatever the adhan settings say.
            soundFile: flight == nil ? prayerNotificationSoundFile(for: prayer, minutesBefore: minutes, nag: nag) : nil,
            categoryIdentifier: categoryIdentifier,
            intendedFireDate: triggerTime,
            trigger: comps
        )

        let isAdhan = minutes == nil
            && prayer.nameTransliteration != "Shurooq"
            && !Self.optionalPrayerNames.contains(prayer.nameTransliteration)
        return (spec, triggerTime, isAdhan)
    }

    /// `dayBefore` builds the evening-before heads-up instead: it fires at 6 PM on the previous day
    /// ("X begins tomorrow"), rather than pre-dawn on the day itself.
    func makeEventNotificationRequest(for event: (String, DateComponents, String, String),
                                      dayBefore: Bool = false) -> (spec: PendingNotificationSpec, date: Date)? {
        let (titleText, hijriComps, eventSubTitle, _) = event
        // A night opens the Hijri day it is numbered by: the 27th night begins at Maghrib on the 26th
        // day and is over by Fajr of the 27th. Reminded like a day, these two arrived when the night
        // was ending (and the heads-up said "tomorrow" on the very evening it began); they are
        // anchored on the civil day whose evening starts them (found 2026-10-04).
        let isNight = Self.nightEventTitles.contains(titleText)

        let gregorianCalendar = Calendar(identifier: .gregorian)

        // The Hijri components carry the current Hijri year, so an event that already passed this year
        // would otherwise produce no notification at all (its Gregorian date is in the past). Roll the
        // occurrence forward one Hijri year at a time until it lands in the future, so each event always
        // has an upcoming reminder scheduled - even late in the Hijri year after all of this year's
        // events are behind us.
        var comps = hijriComps
        var finalDate: Date?
        var beforeFajr = false
        for _ in 0...1 {
            guard let hijriDate = hijriCalendar.date(from: comps) else { return nil }
            // The event's hijri components are the ADJUSTED date the user sees; its real Gregorian day
            // reverses the manual offset, exactly like the calendar screens. Without this the
            // "First Day of Ramadan" suhoor reminder fired on the unadjusted Umm al-Qura day.
            let offsetCorrected = hijriCalendar.date(byAdding: .day, value: -hijriOffset, to: hijriDate) ?? hijriDate
            let hijriDay = gregorianCalendar.startOfDay(for: offsetCorrected)
            let eventDay = isNight ? (gregorianCalendar.date(byAdding: .day, value: -1, to: hijriDay) ?? hijriDay) : hijriDay
            let candidate: Date?
            if dayBefore {
                // The heads-up lands the EVENING before, when there is still time to plan (intend the
                // fast, prepare suhoor) - not pre-dawn of a day that hasn't started mattering yet.
                let previousDay = gregorianCalendar.date(byAdding: .day, value: -1, to: eventDay) ?? eventDay
                candidate = gregorianCalendar.date(bySettingHour: 18, minute: 0, second: 0, of: previousDay)
                beforeFajr = false
            }
            // Fire 30 minutes before Fajr on the event day (useful for fasting days - suhoor / intention).
            // Fajr needs computed prayer times, which need a location; if those aren't available, fall back
            // to 5:00 AM so the reminder still lands pre-dawn.
            // Found by name, not by position: a large manual Fajr offset can move it out of first place
            // now that the day is ordered chronologically.
            else if let fajr = getPrayerTimes(for: eventDay, fullPrayers: true)?
                .first(where: { $0.nameTransliteration == "Fajr" }) {
                candidate = gregorianCalendar.date(byAdding: .minute, value: -30, to: fajr.time)
                beforeFajr = true
            } else {
                candidate = gregorianCalendar.date(bySettingHour: 5, minute: 0, second: 0, of: eventDay)
                beforeFajr = false
            }
            if let candidate, candidate > Date() {
                finalDate = candidate
                break
            }
            comps.year = (comps.year ?? hijriCalendar.component(.year, from: Date())) + 1
        }

        guard let finalDate else { return nil }
        var gregorianComps = gregorianCalendar.dateComponents([.year, .month, .day, .hour, .minute], from: finalDate)
        // Pinned to the scheduling zone + stamped with its intended instant, same as the prayer
        // requests - see `makePrayerNotificationRequest`.
        gregorianComps.timeZone = gregorianCalendar.timeZone
        // And to the calendar they were read in. A trigger with no calendar is matched in the
        // device's own, so on a Buddhist or Hijri device "2027" named a year centuries away and no
        // Islamic date reminder ever fired. (The prayer requests read theirs from `Calendar.current`.)
        gregorianComps.calendar = gregorianCalendar

        let body: String
        if isNight {
            if dayBefore {
                body = String(localized: "Tomorrow night: \(Self.specialEventDisplayTitle(titleText)). \(eventSubTitle).")
            } else {
                body = beforeFajr
                    ? String(localized: "Tonight at Maghrib: \(Self.specialEventDisplayTitle(titleText)). \(eventSubTitle). Sent 30 minutes before Fajr.")
                    : String(localized: "Tonight at Maghrib: \(Self.specialEventDisplayTitle(titleText)). \(eventSubTitle).")
            }
        } else if dayBefore {
            body = String(localized: "\(Self.specialEventDisplayTitle(titleText)) is tomorrow: \(eventSubTitle).")
        } else {
            body = beforeFajr
                ? String(localized: "\(Self.specialEventDisplayTitle(titleText)) is today: \(eventSubTitle). Sent 30 minutes before Fajr.")
                : String(localized: "\(Self.specialEventDisplayTitle(titleText)) is today: \(eventSubTitle).")
        }

        // Stable identifier (title + date) so incremental rescheduling updates the same request in place
        // instead of churning a new UUID every refresh. The day-before variant stays under the "Event-"
        // prefix so the owned-prefix prune covers it.
        let id = "Event-\(dayBefore ? "DayBefore-" : "")\(titleText)-\(gregorianComps.year ?? 0)-\(gregorianComps.month ?? 0)-\(gregorianComps.day ?? 0)"
        let spec = PendingNotificationSpec(
            identifier: id,
            body: body.localizedDigits,
            soundFile: nil,
            categoryIdentifier: nil,
            intendedFireDate: finalDate,
            trigger: gregorianComps
        )
        return (spec, finalDate)
    }

    /// The heads-up for a clock change inside the schedule's horizon (Abu, 2026-10-28: "for daylight
    /// savings give a notification if any prayer notifications are true the day before so its like a
    /// normal islamic hijri calendar notification but the day before"). 6 PM the evening before, like
    /// the day-before Islamic date reminders, and only while some prayer notification is on: those are
    /// the alerts the change moves. Nil once that evening has passed; the prayer list's footer
    /// (`ClockChangeFooter`) says it from then on.
    func makeClockChangeNotificationRequest(now: Date = Date()) -> (spec: PendingNotificationSpec, date: Date)? {
        guard Self.notifTable.values.contains(where: { self[keyPath: $0.enabled] }) else { return nil }
        let calendar = Calendar(identifier: .gregorian)
        guard let change = ClockChange.next(after: now, in: calendar.timeZone, horizonDays: Self.adhanHorizonDays,
                                            calendar: calendar),
              let fireDate = change.headsUpDate(calendar: calendar), fireDate > now
        else { return nil }
        var comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        // Zone and calendar pinned as on the event requests (see `makeEventNotificationRequest`).
        comps.timeZone = calendar.timeZone
        comps.calendar = calendar
        // Under "Event-", so the owned-prefix prune removes it once the change is behind us.
        let id = "Event-ClockChange-\(comps.year ?? 0)-\(comps.month ?? 0)-\(comps.day ?? 0)"
        let spec = PendingNotificationSpec(
            identifier: id,
            body: change.headsUpBody(timeFormatter: ClockFormat.formatter).localizedDigits,
            soundFile: nil,
            categoryIdentifier: nil,
            intendedFireDate: fireDate,
            trigger: comps
        )
        return (spec, fireDate)
    }

    @inline(__always)
    private func binding<T>(_ key: ReferenceWritableKeyPath<Settings, T>, default value: T) -> Binding<T> {
        Binding(
            get: { self[keyPath: key] },
            set: { self[keyPath: key] = $0 }
        )
    }

    func currentNotification(prayerTime: Prayer) -> Binding<Bool> {
        guard let prefs = Self.notifTable[prayerTime.nameTransliteration] else {
            return .constant(false)
        }
        return binding(prefs.enabled, default: false)
    }

    func currentPreNotification(prayerTime: Prayer) -> Binding<Int> {
        guard let prefs = Self.notifTable[prayerTime.nameTransliteration] else {
            return .constant(0)
        }
        return binding(prefs.preMinutes, default: 0)
    }

    enum PrayerNotificationMode {
        case off
        case atTime
        case preNotification

        var symbolName: String {
            switch self {
            case .off:
                return "bell.slash"
            case .atTime:
                return "bell"
            case .preNotification:
                return "bell.fill"
            }
        }
    }

    func notificationMode(for prayerTime: Prayer) -> PrayerNotificationMode {
        guard let prefs = Self.notifTable[prayerTime.nameTransliteration] else { return .off }

        let enabled = self[keyPath: prefs.enabled]
        let preMinutes = self[keyPath: prefs.preMinutes]

        if enabled && preMinutes > 0 {
            return .preNotification
        }

        if enabled {
            return .atTime
        }

        return .off
    }

    func setNotificationMode(_ mode: PrayerNotificationMode, for prayerTime: Prayer) {
        guard let prefs = Self.notifTable[prayerTime.nameTransliteration] else { return }

        switch mode {
        case .off:
            self[keyPath: prefs.preMinutes] = 0
            self[keyPath: prefs.enabled] = false
        case .atTime:
            self[keyPath: prefs.preMinutes] = 0
            self[keyPath: prefs.enabled] = true
        case .preNotification:
            self[keyPath: prefs.preMinutes] = 15
            self[keyPath: prefs.enabled] = true
        }
    }

    @discardableResult
    func cycleNotificationMode(for prayerTime: Prayer) -> PrayerNotificationMode {
        let nextMode: PrayerNotificationMode

        switch notificationMode(for: prayerTime) {
        case .off:
            nextMode = .atTime
        case .atTime:
            nextMode = .preNotification
        case .preNotification:
            nextMode = .off
        }

        setNotificationMode(nextMode, for: prayerTime)
        return nextMode
    }

    func shouldShowFilledBell(prayerTime: Prayer) -> Bool {
        notificationMode(for: prayerTime) == .preNotification
    }

    func shouldShowOutlinedBell(prayerTime: Prayer) -> Bool {
        notificationMode(for: prayerTime) == .atTime
    }

    // MARK: - Travel & automatic calculation (UI prompts)

    /// The three automatic-change cards the Adhan tab and the settings sheet raise, in one place so
    /// the two never drift. Rewritten 2026-10-11 (Abu: the dialogs were "ugly, too long and hard"):
    /// a short title that says what already happened, one plain sentence of why, and two buttons that
    /// name the two outcomes ("Keep On" / "Turn Off") instead of "Override: Turn Off" and "Confirm:
    /// Keep On", which had to be decoded before they could be chosen. No destructive red: neither
    /// answer loses anything.
    struct AutoChangeCard: Equatable {
        enum Kind { case travelOn, travelOff, calculation }

        let title: String
        let message: String
        /// Accepts what was detected (the first button).
        let confirmTitle: String
        /// Puts it back (the second button).
        let overrideTitle: String
        /// A third button that opens the explanation instead of answering: on the first
        /// "Traveling Mode On" card only (`travelingModeExplained`). Its page carries the same two
        /// answers, so nothing is lost by taking it.
        var explainTitle: String? = nil

        /// The name the explanation goes by: the card's button, the settings page's door and the
        /// page's own title.
        static var explainerTitle: String { String(localized: "How Traveling Mode Works") }

        /// The country a region code names, in the user's language ("SA" is "Saudi Arabia").
        static func countryName(forRegionCode code: String) -> String? {
            let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            return Locale.current.localizedString(forRegionCode: trimmed) ?? trimmed
        }

        static func travel(turnOn: Bool, homeCity: String?) -> AutoChangeCard {
            let home = homeCity?.trimmingCharacters(in: .whitespacesAndNewlines)
            let named = home.map { !$0.isEmpty } ?? false
            if turnOn {
                return AutoChangeCard(
                    title: String(localized: "Traveling Mode On"),
                    message: named
                        ? String(localized: "You are away from \(home!), so prayers are shortened and combined.")
                        : String(localized: "You are traveling, so prayers are shortened and combined."),
                    confirmTitle: String(localized: "Keep On"),
                    overrideTitle: String(localized: "Turn Off"))
            }
            return AutoChangeCard(
                title: String(localized: "Traveling Mode Off"),
                message: named
                    ? String(localized: "You are back in \(home!), so prayers are full length again.")
                    : String(localized: "You are home again, so prayers are full length again."),
                confirmTitle: String(localized: "OK"),
                overrideTitle: String(localized: "Keep On"))
        }

        static func calculation(previous: String, detected: String, regionCode: String) -> AutoChangeCard {
            let place = countryName(forRegionCode: regionCode)
            // The two buttons carry the short name ("Use ISNA"): the message over them has just said it
            // in full, and side by side a whole name was a button three lines tall.
            let use = PrayerCalculationCatalog.shortName(of: detected.localizedDisplay, atComma: true)
            let keep = PrayerCalculationCatalog.shortName(of: previous.localizedDisplay, atComma: true)
            return AutoChangeCard(
                title: String(localized: "Calculation Method Updated"),
                message: place.map { String(localized: "Prayer times now use \(detected.localizedDisplay), the method for \($0).") }
                    ?? String(localized: "Prayer times now use \(detected.localizedDisplay) for this region."),
                confirmTitle: String(localized: "Use \(use)"),
                overrideTitle: String(localized: "Keep \(keep)"))
        }
    }

    func autoChangeCard(_ kind: AutoChangeCard.Kind) -> AutoChangeCard {
        switch kind {
        case .travelOn:
            var card = AutoChangeCard.travel(turnOn: true, homeCity: homeLocation?.displayCity)
            #if os(iOS)
            if !travelingModeExplained { card.explainTitle = AutoChangeCard.explainerTitle }
            #endif
            return card
        case .travelOff: return .travel(turnOn: false, homeCity: homeLocation?.displayCity)
        case .calculation:
            return .calculation(previous: calculationAutoPreviousMethod, detected: calculationAutoDetectedMethod,
                                regionCode: calculationAutoDetectedCountryCode)
        }
    }

    func automaticTravelMessage(turnOn: Bool) -> String {
        autoChangeCard(turnOn ? .travelOn : .travelOff).message
    }

    var automaticCalculationMessage: String {
        autoChangeCard(.calculation).message
    }

    func resetTravelAutomaticFlags() {
        travelTurnOnAutomatic = false
        travelTurnOffAutomatic = false
    }

    // MARK: Manual changes
    //
    // Every manual travel/calculation change funnels through one of these four, and all of them refresh with
    // `runAutoChecks: false` - the refresh that applies a person's explicit choice must never be the same
    // refresh that lets the automatic detection argue with it.

    /// The user flipped the Traveling Mode toggle themselves.
    func setTravelingModeManually(_ on: Bool) {
        withAnimation {
            travelingMode = on
        }
        resetTravelAutomaticFlags()
        fetchPrayerTimes(force: true, runAutoChecks: false)
    }

    /// The user picked a calculation method themselves (which also ends automatic selection).
    func setPrayerCalculationManually(_ method: String) {
        calculationAutomatic = false
        calculationAutoChanged = false
        withAnimation {
            prayerCalculation = method
        }
        fetchPrayerTimes(force: true, runAutoChecks: false)
    }

    func overrideTravelingMode(keepOn: Bool) {
        noteTravelCardAnswered()
        withAnimation {
            travelingMode = keepOn
        }
        travelAutomatic = false
        resetTravelAutomaticFlags()
        fetchPrayerTimes(force: true, runAutoChecks: false)
    }

    func confirmTravelAutomaticChange() {
        noteTravelCardAnswered()
        resetTravelAutomaticFlags()
    }

    /// The first "Traveling Mode On" card has been answered (either button, the explanation, or a
    /// tap outside): later cards are the two plain answers. Guarded, so the write is one publish.
    private func noteTravelCardAnswered() {
        if travelTurnOnAutomatic, !travelingModeExplained { travelingModeExplained = true }
    }

    func overrideAutomaticCalculationKeepingPrevious() {
        withAnimation {
            prayerCalculation = calculationAutoPreviousMethod
        }
        calculationAutomatic = false
        recordAutomaticCalculationAnswer()
        fetchPrayerTimes(force: true, runAutoChecks: false)
    }

    func confirmAutomaticCalculationChange() {
        recordAutomaticCalculationAnswer()
    }

    /// Files the user's answer to the calculation card against the *detection* it answered, not just as a
    /// "dismissed" bit. Clearing `calculationAutoChanged` alone was never durable: anything that later moved
    /// `prayerCalculation` away from the answer made the next fetch see a fresh region change and set the
    /// flag again, so the same card returned. Recording the (region, recommended method) pair means the
    /// detection they answered is answered for good - see `checkAutomaticPrayerCalculation`. Re-arming
    /// "Choose Automatically" clears it (see `calculationAutomatic`'s didSet), because that is the user
    /// explicitly asking to be told again.
    private func recordAutomaticCalculationAnswer() {
        calculationAutoAnsweredCountryCode = calculationAutoDetectedCountryCode
        calculationAutoAnsweredMethod = calculationAutoDetectedMethod
        calculationAutoChanged = false
    }
}
