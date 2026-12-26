// Fetches the sky's weather from Apple Weather and keeps the one reading every sky paints from
// (SkyWeather.swift). The app only: a widget reads the cache this writes to the app group, which is
// what keeps the whole family inside the free allowance (one app fetch per half hour at most, and
// no widget ever calls Apple on its own).
//
// Needs the WeatherKit capability on the app's App ID (Certificates, Identifiers & Profiles, and
// again under App Services) and the `com.apple.developer.weatherkit` entitlement, which
// Entitlements-Main carries. Without the capability every request fails with a JWT error and the
// sky simply stays plain, which is also what the simulator shows until the App ID is set up.
//
// Al-Islam only (`HAS_WEATHER`, like iCloud Backup's `HAS_ICLOUD_BACKUP`): the companion apps
// compile none of this, and their sync manifests skip the flag (Abu, 2026-10-11).
#if os(iOS) && canImport(WeatherKit) && HAS_WEATHER
import SwiftUI
import CoreLocation
import WeatherKit
import WidgetKit

@MainActor
final class SkyWeatherStore: ObservableObject {
    static let shared = SkyWeatherStore()

    /// The last reading, fresh or not; readers take `freshWeather`.
    @Published private(set) var weather: SkyWeather?
    /// The hours ahead that came with it, for the weather sheet's chart (SkyWeatherHours.swift).
    @Published private(set) var hours: [SkyWeatherHour] = []
    @Published private(set) var isFetching = false
    /// The last failure, for the detail sheet (the card itself never shows an error: no weather is
    /// just no weather).
    @Published private(set) var lastError: String?
    /// Apple's legal page for the attribution, from the service when it has answered, else the
    /// published address.
    @Published private(set) var legalURL = URL(string: "https://weatherkit.apple.com/legal-attribution.html")!
    /// A condition being tried on from the weather sheet (SkyWeatherCondition, Abu 2026-10-19: "allow
    /// me to preview somehow all the other conditions"). While set, every sky in the app paints the
    /// reading wearing it (`freshWeather`), whatever the switch and the reading's age say; the widgets
    /// never see it, since nothing is written to the cache. The sheet clears it on its way out.
    @Published var preview: SkyWeatherCondition?

    private var task: Task<Void, Never>?
    private var lastAttemptAt: Date?
    private var lastAttemptFailed = false
    /// After a failure the next try waits this long, so a missing capability or a dead network does
    /// not turn every tab appearance into a request.
    private static let retryAfterFailure: TimeInterval = 10 * 60
    /// The same wait when the reader asks by hand (the sheet's Refresh).
    private static let retryAfterFailureWhenAsked: TimeInterval = 15
    /// The place the last request was for (`holdsBack`).
    private var lastAskedPlace: (latitude: Double, longitude: Double)?

    private static let store = UserDefaults(suiteName: AppIdentifiers.appGroupSuiteName)

    private var observers: [NSObjectProtocol] = []

    private init() {
        weather = SkyWeather.cached(in: Self.store)
        if weather != nil { hours = SkyWeatherHour.kept() }
        #if DEBUG
        if let fake = Self.debugFake() {
            weather = fake
            hours = SkyWeatherHour.fake(for: fake)
            Self.write(fake)
        }
        #endif
        // Settings posts rather than calls (its files compile into the widget, which has no store).
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: Settings.skyWeatherSwitchDidChange, object: nil, queue: .main) { _ in
            Task { @MainActor in
                if Settings.shared.skyShowsWeather {
                    SkyWeatherStore.shared.refreshIfNeeded(force: true)
                } else {
                    SkyWeatherStore.shared.clear()
                }
            }
        })
        observers.append(center.addObserver(forName: Settings.skyWeatherRefreshRequested, object: nil, queue: .main) { _ in
            Task { @MainActor in SkyWeatherStore.shared.refreshIfNeeded() }
        })
    }

    /// The reading while it is still fresh and the switch is on; nil paints a plain sky. A preview
    /// from the sheet wins while it stands: the real reading wearing the chosen condition, or a sample
    /// in it when nothing has been fetched yet.
    var freshWeather: SkyWeather? {
        if let preview {
            if let weather { return weather.wearing(preview) }
            let location = Settings.shared.currentLocation
            return SkyWeather.sample(preview, latitude: location?.latitude ?? 21.4225, longitude: location?.longitude ?? 39.8262)
        }
        guard Settings.shared.skyShowsWeather, let weather, weather.isFresh() else { return nil }
        #if DEBUG
        if Self.debugFake() != nil { return weather }
        #endif
        // Another place's reading is no reading: after a change of city, by hand or by travelling, the
        // sky and the card went on showing the last city's weather under the new city's name, for up
        // to three hours (2026-12-25). A plain sky until the new place's reading lands.
        if let place = Settings.shared.currentLocation, place.latitude != 1000, place.longitude != 1000,
           !weather.describes(latitude: place.latitude, longitude: place.longitude) {
            return nil
        }
        return weather
    }

    /// How long ago the reading was taken, for the sheet ("Updated 12 min ago").
    var updatedText: String? {
        guard let weather else { return nil }
        let minutes = Int(Date().timeIntervalSince(weather.fetchedAt) / 60)
        if minutes < 1 { return String(localized: "Updated just now") }
        if minutes < 60 { return String(localized: "Updated \(minutes) min ago") }
        let hours = minutes / 60
        return hours == 1 ? String(localized: "Updated \(hours) hour ago") : String(localized: "Updated \(hours) hours ago")
    }

    /// Asks Apple for the stored location when the reading is missing, half an hour old, or for
    /// another place. `force` (the sheet's Refresh) skips the age check but never the five-minute floor,
    /// so a tap cannot run up the allowance; after a failure it waits seconds, not the ten minutes an
    /// unasked request waits (`holdsBack`).
    func refreshIfNeeded(force: Bool = false) {
        guard Settings.isAppProcess, Settings.shared.skyShowsWeather else { return }
        #if DEBUG
        if Self.debugFake() != nil { return }
        #endif
        guard let location = Settings.shared.currentLocation,
              location.latitude != 1000, location.longitude != 1000 else { return }
        if let weather, !force,
           weather.describes(latitude: location.latitude, longitude: location.longitude),
           !weather.needsRefresh() {
            return
        }
        let now = Date()
        let askedHereLast = lastAskedPlace.map {
            SkyWeather.metres(fromLatitude: $0.latitude, longitude: $0.longitude,
                              toLatitude: location.latitude, longitude: location.longitude) <= SkyWeather.describesWithinMetres
        } ?? true
        if holdsBack(at: now, forced: force, samePlaceAsLastAsked: askedHereLast) { return }
        guard task == nil else { return }
        lastAttemptAt = now
        lastAskedPlace = (location.latitude, location.longitude)
        isFetching = true
        let fetch = Task { [weak self] in
            guard let self else { return }
            await self.fetch(latitude: location.latitude, longitude: location.longitude)
        }
        task = fetch
        Task { [weak self] in
            await fetch.value
            // Only the fetch still on record clears the flags: `clear()` (the switch going off) drops a
            // fetch mid-flight, and a refresh started after it must not be marked finished by the old one
            // (which also let a third request start beside the second).
            guard let self, self.task == fetch else { return }
            self.task = nil
            self.isFetching = false
            // The place changed while the reading was on its way (a request already out is never
            // doubled): what landed is for the place left behind, so the new one is asked for now.
            if let reading = self.weather, let place = Settings.shared.currentLocation,
               place.latitude != 1000, place.longitude != 1000,
               !reading.describes(latitude: place.latitude, longitude: place.longitude) {
                self.refreshIfNeeded()
            }
        }
    }

    /// Whether the last request still holds the next one back: ten minutes after a failure, five after
    /// a success.
    /// - `forced`: the reader tapped Refresh. After a failure that waits fifteen seconds, not ten
    ///   minutes: back in range, a tap on Refresh did nothing for ten minutes (2026-12-25).
    /// - `samePlaceAsLastAsked`: false when the place asked for now is not the one asked for last. A
    ///   success's hold is about a reading already on screen, and for a new place there is none: the
    ///   hold kept the last city's weather up for five minutes after the city changed (2026-12-25).
    func holdsBack(at now: Date, forced: Bool = false, samePlaceAsLastAsked: Bool = true) -> Bool {
        guard let lastAttemptAt else { return false }
        let floor: TimeInterval
        if lastAttemptFailed {
            floor = forced ? Self.retryAfterFailureWhenAsked : Self.retryAfterFailure
        } else {
            if !samePlaceAsLastAsked { return false }
            floor = 5 * 60
        }
        return now.timeIntervalSince(lastAttemptAt) < floor
    }

    /// The switch went off: the reading is dropped everywhere, the widgets included. A success's
    /// five-minute hold goes with it: it keeps Refresh from asking again for a reading already on
    /// screen, and switched back on there is none (a reader's 4.6.5 report: off and on again left the
    /// card without weather until the app was quit). A failure's back-off stays. A fetch still in flight
    /// has not failed: `lastAttemptFailed` is the request BEFORE it (whose back-off had already run out,
    /// or this one could not have started), so dropping it leaves no hold either.
    func clear() {
        let droppedInFlight = task != nil
        task?.cancel()
        task = nil
        isFetching = false
        weather = nil
        hours = []
        SkyWeatherHour.keep([])
        preview = nil
        if droppedInFlight || !lastAttemptFailed { lastAttemptAt = nil }
        Self.store?.removeObject(forKey: SkyWeather.storageKey)
        Settings.shared.reloadWidgets(deferred: true)
    }

    private func fetch(latitude: Double, longitude: Double) async {
        // Kept for the companion apps, which still deploy to iOS 15: every WeatherKit type is iOS 16+.
        guard #available(iOS 16.0, *) else {
            lastAttemptFailed = true
            lastError = String(localized: "Weather needs iOS 16.")
            return
        }
        let location = CLLocation(latitude: latitude, longitude: longitude)
        let service = WeatherService.shared
        do {
            let (current, hourly, daily) = try await service.weather(for: location, including: .current, .hourly, .daily)
            let now = Date()
            let hour = hourly.forecast.first { $0.date <= now && now < $0.date.addingTimeInterval(3600) }
                ?? hourly.forecast.first
            let today = daily.forecast.first { Calendar.current.isDate($0.date, inSameDayAs: now) }
            let reading = SkyWeather(
                fetchedAt: now,
                latitude: latitude,
                longitude: longitude,
                temperatureC: current.temperature.converted(to: .celsius).value,
                apparentC: current.apparentTemperature.converted(to: .celsius).value,
                highC: today?.highTemperature.converted(to: .celsius).value,
                lowC: today?.lowTemperature.converted(to: .celsius).value,
                humidity: current.humidity,
                dewPointC: current.dewPoint.converted(to: .celsius).value,
                uvIndex: current.uvIndex.value,
                uvCategory: current.uvIndex.category.description,
                cloudCover: current.cloudCover,
                condition: current.condition.rawValue,
                conditionText: current.condition.description,
                symbolName: current.symbolName,
                windKph: current.wind.speed.converted(to: .kilometersPerHour).value,
                windDirection: current.wind.compassDirection.abbreviation,
                visibilityKm: current.visibility.converted(to: .kilometers).value,
                pressureHPa: current.pressure.converted(to: .hectopascals).value,
                pressureTrend: current.pressureTrend.description,
                precipitationChance: hour?.precipitationChance,
                precipitationMm: hour?.precipitationAmount.converted(to: .millimeters).value ?? 0,
                isDaylight: current.isDaylight
            )
            guard !Task.isCancelled else { return }
            let previous = weather
            weather = reading
            hours = hourly.forecast.filter { $0.date > now.addingTimeInterval(-3600) }.prefix(28).map {
                SkyWeatherHour(date: $0.date, temperatureC: $0.temperature.converted(to: .celsius).value, rainChance: $0.precipitationChance,
                               windKph: $0.wind.speed.converted(to: .kilometersPerHour).value, uvIndex: $0.uvIndex.value, symbolName: $0.symbolName)
            }
            SkyWeatherHour.keep(hours)
            lastError = nil
            lastAttemptFailed = false
            Self.write(reading)
            // The widgets paint from the cache: tell them only when their picture changes.
            if previous?.widgetSignature != reading.widgetSignature {
                Settings.shared.reloadWidgets(deferred: true)
            }
            if let attribution = try? await service.attribution {
                legalURL = attribution.legalPageURL
            }
        } catch {
            guard !Task.isCancelled else { return }
            lastAttemptFailed = true
            lastError = error.localizedDescription
            NSLog("SKY WEATHER fetch failed: %@", error.localizedDescription)
        }
    }

    private static func write(_ reading: SkyWeather) {
        guard let data = try? JSONEncoder().encode(reading) else { return }
        store?.set(data, forKey: SkyWeather.storageKey)
    }

    #if DEBUG
    /// For SkyWeatherTests: a request on record, as `refreshIfNeeded` and `fetch` leave it.
    func debugRecordAttempt(at date: Date, failed: Bool) {
        lastAttemptAt = date
        lastAttemptFailed = failed
    }

    /// `-fakeWeather <preset>[,<celsius>]` (see `SkyWeather.fake`).
    private static func debugFake() -> SkyWeather? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-fakeWeather"), arguments.indices.contains(index + 1) else { return nil }
        let parts = arguments[index + 1].split(separator: ",").map(String.init)
        let location = Settings.shared.currentLocation
        return SkyWeather.fake(preset: parts[0], celsius: parts.count > 1 ? Double(parts[1]) : nil,
                               latitude: location?.latitude ?? 21.4225, longitude: location?.longitude ?? 39.8262)
    }
    #endif
}
#endif
