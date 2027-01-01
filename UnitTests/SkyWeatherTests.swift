import SwiftUI
import XCTest
import UserNotifications
@testable import iPhone

/// The sky's weather (SkyWeather.swift, 2026-10-11): the look a condition maps to, how it greys a
/// prayer's gradient, when a reading is fresh, and what a widget redraws for. Plus the two other
/// pure pieces that landed with it: the automatic-change cards' copy and the rule for when the Adhan
/// tab's permission cards stand (they replaced the permissions sheet, 2026-11-05).
final class SkyWeatherTests: XCTestCase {
    private func reading(condition: String, cover: Double, fetchedAt: Date = Date(), latitude: Double = 33.7,
                         longitude: Double = -117.8, tempC: Double = 20) -> SkyWeather {
        SkyWeather(fetchedAt: fetchedAt, latitude: latitude, longitude: longitude,
                   temperatureC: tempC, apparentC: tempC, highC: nil, lowC: nil, humidity: 0.5, dewPointC: 10,
                   uvIndex: 3, uvCategory: "Moderate", cloudCover: cover, condition: condition,
                   conditionText: condition, symbolName: "cloud", windKph: 10, windDirection: "N",
                   visibilityKm: 10, pressureHPa: 1013, pressureTrend: "Steady", precipitationChance: nil,
                   precipitationMm: 0, isDaylight: true)
    }

    // MARK: The look

    func testClearSkyIsClear() {
        XCTAssertTrue(SkyWeatherLook(condition: "clear", cloudCover: 0.02).isClear)
        XCTAssertTrue(SkyWeatherLook(condition: "mostlyClear", cloudCover: 0.0).isClear)
        XCTAssertFalse(SkyWeatherLook(condition: "cloudy", cloudCover: 0.9).isClear)
        XCTAssertFalse(SkyWeatherLook(condition: "foggy", cloudCover: 0.0).isClear, "fog veils a cloudless sky")
    }

    func testConditionsMapToPrecipitationAndStorms() {
        XCTAssertEqual(SkyWeatherLook(condition: "rain", cloudCover: 0.5).precipitation, .rain(0.6))
        XCTAssertEqual(SkyWeatherLook(condition: "heavySnow", cloudCover: 0.5).precipitation, .snow(1.0))
        let storm = SkyWeatherLook(condition: "thunderstorms", cloudCover: 0.3)
        XCTAssertTrue(storm.storm)
        XCTAssertGreaterThanOrEqual(storm.overcast, 0.95, "a storm is overcast whatever the cover says")
        XCTAssertEqual(SkyWeatherLook(condition: "foggy", cloudCover: 0.1).fog, 1.0)
        XCTAssertEqual(SkyWeatherLook(condition: "haze", cloudCover: 0.1).fog, 0.5)
    }

    func testRainIsOvercastEvenWithLittleCover() {
        let drizzle = SkyWeatherLook(condition: "drizzle", cloudCover: 0.2)
        XCTAssertGreaterThanOrEqual(drizzle.overcast, 0.6)
    }

    func testStarsHideBehindClouds() {
        XCTAssertEqual(SkyWeatherLook(condition: "clear", cloudCover: 0).starFactor, 1)
        XCTAssertEqual(SkyWeatherLook(condition: "cloudy", cloudCover: 1).starFactor, 0)
        XCTAssertEqual(SkyWeatherLook(condition: "partlyCloudy", cloudCover: 0.5).starFactor, 0.5, accuracy: 0.001)
    }

    // MARK: The countdown's readings

    /// The sky, the temperature and the UV index, and nothing else on the countdown (Abu, 2026-12-29).
    func testTheCountdownSaysTheUVIndexWhileThereIsAny() {
        var weather = reading(condition: "clear", cover: 0)
        weather.uvIndex = 6
        XCTAssertEqual(weather.countdownUV?.text, String(localized: "UV \(6)"))
        XCTAssertEqual(weather.countdownUV?.spoken.contains(weather.uvCategory), true, "VoiceOver says how strong it is")
        weather.uvIndex = 0
        XCTAssertNil(weather.countdownUV, "a cloudy dawn has none to say")
        weather.uvIndex = 6
        weather.isDaylight = false
        XCTAssertNil(weather.countdownUV, "none at night")
    }

    /// The pills' words read on a tint of every temperature's colour and every step of the UV index, over a sky
    /// lighter than the card's own top is at midday or in snow, and heat and cold are not two shades of one colour.
    func testThePillsColoursCarryTheirWords() {
        let sky = SkyRGB(red: 0.24, green: 0.36, blue: 0.50)
        for celsius in stride(from: -40.0, through: 55, by: 0.5) {
            XCTAssertGreaterThanOrEqual(SkyHeat.contrast(on: SkyHeat.temperature(celsius), over: sky), 4.5, "\(celsius) degrees")
        }
        for index in 0...15 { XCTAssertGreaterThanOrEqual(SkyHeat.contrast(on: SkyHeat.uv(index), over: sky), 4.5, "UV \(index)") }
        let cold = SkyHeat.temperature(-5), mild = SkyHeat.temperature(18), hot = SkyHeat.temperature(40)
        XCTAssertGreaterThan(cold.blue, cold.red + 0.4)
        XCTAssertGreaterThan(hot.red, hot.blue + 0.4)
        XCTAssertGreaterThan(mild.green, max(mild.red, mild.blue))
        // The World Health Organization's five steps.
        XCTAssertEqual([0, 3, 6, 8, 11].map { SkyHeat.uv($0) }, [2, 5, 7, 10, 14].map { SkyHeat.uv($0) })
    }

    /// The land and the air show the heat and the cold, and snow lies only where water freezes.
    func testTheSkyFeelsTheHeatAndTheCold() {
        XCTAssertEqual(SkyHeat.feel(nil), 0, "no weather, nothing to show")
        for mild in [0.1, 4, 15, 28] { XCTAssertEqual(SkyHeat.feel(mild), 0, "\(mild) degrees") }
        for freezing in [0.0, -8, -30] { XCTAssertEqual(SkyHeat.feel(freezing), -1, "\(freezing) degrees: one soft snow") }
        XCTAssertEqual(SkyHeat.feel(34), 0.5, accuracy: 0.001)
        XCTAssertEqual(SkyHeat.feel(50), 1)
    }

    // MARK: The whole-tab sky

    /// White words stand on the page, and grey captions on its cards, at every hour and over a sky the reader
    /// made as light as can be.
    @MainActor
    func testWordsReadOnThePageAndItsCards() {
        let skies = SkyPalette.editablePrayers.map { ($0, SkyPalette.defaultColors(for: $0)) }
            + [("white", [Color.white, .white]), ("yellow", [Color.yellow, .white]), ("black", [Color.black, .black])]
        for (name, colors) in skies {
            for (at, tone) in SkyGradient.pageTones(colors) where at < 0.9 {
                XCTAssertGreaterThanOrEqual(SkyGradient.contrast((1, 1, 1), tone), 3, "\(name): a header at \(at)")
                let card = SkyGradient.pageCard(colors)
                let ground = SkyGradient.mix(tone, card.tone, card.opacity)
                XCTAssertGreaterThanOrEqual(SkyGradient.contrast(SkyGradient.mix(ground, (0.92, 0.92, 0.96), 0.6), ground), 4.5,
                                            "\(name): a grey caption on a card at \(at)")
            }
        }
    }

    func testThePagesLightFollowsTheSun() {
        let sunrise = Date(timeIntervalSinceReferenceDate: 800_000_000), sunset = sunrise.addingTimeInterval(11 * 3600)
        func light(_ hours: Double) -> SkyPageLight {
            SkyPageLight(moment: sunrise.addingTimeInterval(hours * 3600), sunrise: sunrise, sunset: sunset)
        }
        XCTAssertEqual(light(5.5).x, 0.5, accuracy: 0.001)
        XCTAssertEqual(light(5.5).day, 1, accuracy: 0.001)
        XCTAssertEqual(light(5.5).warmth, 0, accuracy: 0.001)
        XCTAssertLessThan(light(0.2).x, 0.2, "it rises on the left")
        XCTAssertGreaterThan(light(10.8).x, 0.8, "and sets on the right")
        for hours in [0.0, 11] { XCTAssertEqual(light(hours).warmth, 1, accuracy: 0.001) }
        XCTAssertEqual(light(14), SkyPageLight(moment: sunset.addingTimeInterval(3 * 3600), sunrise: sunrise, sunset: sunset))
        XCTAssertEqual(light(14).night, 1, accuracy: 0.001)
        // No jump as it crosses the horizon.
        for edge in [0.0, 11] {
            XCTAssertEqual(light(edge - 0.001).warmth, light(edge + 0.001).warmth, accuracy: 0.01)
            XCTAssertEqual(light(edge - 0.001).x, light(edge + 0.001).x, accuracy: 0.01)
            XCTAssertEqual(light(edge - 0.001).day, light(edge + 0.001).day, accuracy: 0.01)
        }
    }

    // MARK: The phone's clock

    /// White over the sky is the page's own answer: a page pushed over it gives its own.
    @MainActor
    func testOnlyThePageOnTopAnswersForThePhonesClock() {
        let page = UIViewController(), holder = UIViewController(), clock = WhiteClock.Page()
        let navigation = UINavigationController(rootViewController: page)
        XCTAssertNil(navigation.childForStatusBarStyle, "a page that does not ask")
        page.addChild(holder)
        holder.addChild(clock)
        XCTAssertIdentical(navigation.childForStatusBarStyle, clock)
        XCTAssertEqual(clock.preferredStatusBarStyle, .lightContent)
        navigation.pushViewController(UIViewController(), animated: false)
        XCTAssertNil(navigation.childForStatusBarStyle, "a page pushed over it")
        navigation.popViewController(animated: false)
        XCTAssertIdentical(navigation.childForStatusBarStyle, clock)
        clock.removeFromParent()
        XCTAssertNil(navigation.childForStatusBarStyle, "the sky no longer fills the page")
    }

    /// Light or Dark goes on the window. On the root it colors the phone's clock as well, and no page is asked
    /// (2026-12-31: black over the night sky for whoever keeps the app on Light).
    @MainActor
    func testAppearanceIsPinnedOnTheWindow() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let settings = Settings.shared, before = settings.colorSchemeString
        defer { settings.colorSchemeString = before; RootAppearance.shared.refresh() }
        for (name, style) in [("light", UIUserInterfaceStyle.light), ("dark", .dark), ("system", .unspecified)] {
            settings.colorSchemeString = name
            RootAppearance.shared.refresh()
            let window = UIWindow(windowScene: scene)
            // The scheme is said inside too, as every list does for the sheets it stands in.
            let host = UIHostingController(rootView: Color.clear.preferredColorScheme(settings.colorScheme).appearanceEnvironment().windowAppearance())
            window.rootViewController = host
            window.isHidden = false
            window.layoutIfNeeded()
            try await Task.sleep(nanoseconds: 300_000_000)
            XCTAssertEqual(window.overrideUserInterfaceStyle, style, name)
            XCTAssertEqual(host.preferredStatusBarStyle, UIStatusBarStyle.default, "\(name): the root must not color the clock")
            window.isHidden = true
        }
    }

    /// A banner's window is the top one, and the top one colors the clock: it says what the app under it says.
    @MainActor
    func testABannerLeavesTheClockToTheAppUnderIt() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let settings = Settings.shared, before = settings.colorSchemeString
        defer { settings.colorSchemeString = before; RootAppearance.shared.refresh() }
        settings.colorSchemeString = "light"
        RootAppearance.shared.refresh()
        let known = Set(scene.windows.map(ObjectIdentifier.init))
        let banner = BannerWindow { Color.clear }
        banner.present()
        defer { banner.dismiss() }
        let raised = try XCTUnwrap(scene.windows.first { !known.contains(ObjectIdentifier($0)) })
        try await Task.sleep(nanoseconds: 300_000_000)
        var front = try XCTUnwrap(scene.windows.first { $0.windowLevel == .normal }?.rootViewController)
        while let child = front.childForStatusBarStyle { front = child }
        let host = try XCTUnwrap(raised.rootViewController)
        XCTAssertNil(host.childForStatusBarStyle)
        XCTAssertEqual(host.preferredStatusBarStyle, front.preferredStatusBarStyle)
        XCTAssertNotEqual(host.preferredStatusBarStyle, UIStatusBarStyle.darkContent, "black over the night sky in a light app")
    }

    // MARK: The tint

    func testClearLookLeavesTheGradientAlone() {
        let blue = SkyRGB(hex: "2B7FC4")!
        XCTAssertEqual(SkyWeatherTint.tint(blue, look: .clear), blue)
    }

    func testOvercastGreysADaySkyAndDarkensANightSky() {
        let overcast = SkyWeatherLook(condition: "cloudy", cloudCover: 1.0)
        let dhuhr = SkyRGB(hex: "2B7FC4")!
        let tintedDay = SkyWeatherTint.tint(dhuhr, look: overcast)
        // Toward grey: the blue's channels close up on each other.
        XCTAssertLessThan(abs(tintedDay.blue - tintedDay.red), abs(dhuhr.blue - dhuhr.red))
        XCTAssertNotEqual(tintedDay, dhuhr)
        // Never flattened: still bluer than it is red.
        XCTAssertGreaterThan(tintedDay.blue, tintedDay.red)

        let isha = SkyRGB(hex: "0C1330")!
        let tintedNight = SkyWeatherTint.tint(isha, look: overcast)
        XCTAssertLessThan(tintedNight.luminance, 0.2, "a night sky greys toward charcoal, never toward silver")
    }

    func testFogVeilsLighter() {
        let fog = SkyWeatherLook(condition: "foggy", cloudCover: 0.2)
        let dhuhr = SkyRGB(hex: "2B7FC4")!
        let cloudyOnly = SkyWeatherTint.tint(dhuhr, look: SkyWeatherLook(overcast: fog.overcast, fog: 0,
                                                                          cloudCover: 0.2, precipitation: .none, storm: false))
        let foggy = SkyWeatherTint.tint(dhuhr, look: fog)
        XCTAssertGreaterThan(foggy.luminance, cloudyOnly.luminance)
    }

    func testTintedColorsKeepStopCount() {
        let colors = SkyWeatherTint.colors(hexes: ["C2582C", "4B2B63"], look: SkyWeatherLook(condition: "rain", cloudCover: 0.9))
        XCTAssertEqual(colors.count, 2)
    }

    // MARK: Freshness and place

    func testFreshnessWindows() {
        let now = Date()
        XCTAssertTrue(reading(condition: "clear", cover: 0, fetchedAt: now).isFresh(at: now))
        XCTAssertFalse(reading(condition: "clear", cover: 0, fetchedAt: now.addingTimeInterval(-4 * 3600)).isFresh(at: now))
        XCTAssertFalse(reading(condition: "clear", cover: 0, fetchedAt: now.addingTimeInterval(-10 * 60)).needsRefresh(at: now))
        XCTAssertTrue(reading(condition: "clear", cover: 0, fetchedAt: now.addingTimeInterval(-31 * 60)).needsRefresh(at: now))
    }

    func testAReadingDescribesItsOwnPlaceButNotTheNextCity() {
        let here = reading(condition: "clear", cover: 0)
        XCTAssertTrue(here.describes(latitude: 33.71, longitude: -117.79))
        XCTAssertFalse(here.describes(latitude: 34.05, longitude: -118.24), "Los Angeles is 60 km away")
    }

    func testCacheRoundTrip() {
        let suite = UserDefaults(suiteName: "SkyWeatherTests.\(UUID().uuidString)")!
        let now = Date()
        let original = reading(condition: "partlyCloudy", cover: 0.4, fetchedAt: now)
        suite.set(try! JSONEncoder().encode(original), forKey: SkyWeather.storageKey)
        let back = SkyWeather.freshCached(in: suite, at: now)
        XCTAssertEqual(back?.condition, "partlyCloudy")
        XCTAssertEqual(back?.cloudCover ?? 0, 0.4, accuracy: 0.0001)
        XCTAssertNil(SkyWeather.freshCached(in: suite, at: now.addingTimeInterval(5 * 3600)), "stale readings are not served")
    }

    /// A reader's 4.6.5 report: Weather turned off and on again left the card without weather until the
    /// app was quit. Turning it off drops the reading, so nothing should hold back the request that
    /// turning it on makes; a failure's back-off still stands.
    @MainActor
    func testTurningWeatherBackOnAsksAtOnce() {
        #if HAS_WEATHER
        let store = SkyWeatherStore.shared
        let now = Date()
        store.debugRecordAttempt(at: now.addingTimeInterval(-60), failed: false)
        XCTAssertTrue(store.holdsBack(at: now), "a reading a minute old holds Refresh back")
        store.clear()
        XCTAssertFalse(store.holdsBack(at: now), "switched off, the next request is not held back")

        store.debugRecordAttempt(at: now.addingTimeInterval(-60), failed: true)
        store.clear()
        XCTAssertTrue(store.holdsBack(at: now), "a failure's back-off outlives the switch")
        // 2026-12-25: a tap on Refresh waits seconds after a failure, and a new place is asked for at once.
        XCTAssertFalse(store.holdsBack(at: now, forced: true), "Refresh by hand, a minute after a failure, asks")
        XCTAssertTrue(store.holdsBack(at: now.addingTimeInterval(-55), forced: true), "but not five seconds after it")
        store.debugRecordAttempt(at: now.addingTimeInterval(-60), failed: false)
        XCTAssertTrue(store.holdsBack(at: now, forced: true), "a reading a minute old still holds a tap back")
        XCTAssertFalse(store.holdsBack(at: now, samePlaceAsLastAsked: false), "another place's reading holds nothing back")
        store.debugRecordAttempt(at: .distantPast, failed: false)
        #endif
    }

    // MARK: The widgets

    func testWidgetSignatureIgnoresSmallChanges() {
        let a = reading(condition: "partlyCloudy", cover: 0.41)
        let b = reading(condition: "partlyCloudy", cover: 0.44)
        XCTAssertEqual(a.widgetSignature, b.widgetSignature)
        let c = reading(condition: "partlyCloudy", cover: 0.41, tempC: 27)
        XCTAssertNotEqual(a.widgetSignature, c.widgetSignature, "a different temperature redraws")
    }

    // MARK: The automatic-change cards

    func testTravelCardsAreShortAndNameTheOutcomes() {
        let on = Settings.AutoChangeCard.travel(turnOn: true, homeCity: "Irvine")
        XCTAssertEqual(on.title, "Traveling Mode On")
        XCTAssertTrue(on.message.contains("Irvine"))
        XCTAssertEqual(on.confirmTitle, "Keep On")
        XCTAssertEqual(on.overrideTitle, "Turn Off")
        XCTAssertLessThan(on.message.count, 90)

        let off = Settings.AutoChangeCard.travel(turnOn: false, homeCity: nil)
        XCTAssertEqual(off.title, "Traveling Mode Off")
        XCTAssertEqual(off.confirmTitle, "OK")
        XCTAssertEqual(off.overrideTitle, "Keep On")
    }

    func testCalculationCardNamesTheCountry() {
        let card = Settings.AutoChangeCard.calculation(previous: "Muslim World League", detected: "Umm al-Qura", regionCode: "SA")
        XCTAssertEqual(card.title, "Calculation Method Updated")
        XCTAssertTrue(card.message.contains("Umm al-Qurā"))
        XCTAssertFalse(card.message.contains(" SA"), "the raw region code never shows")
        XCTAssertEqual(card.confirmTitle, "Use Umm al-Qurā")
        XCTAssertEqual(card.overrideTitle, "Keep Muslim World League")
        let unknown = Settings.AutoChangeCard.calculation(previous: "A", detected: "B", regionCode: "")
        XCTAssertTrue(unknown.message.contains("this region"))
    }

    // MARK: The Adhan tab's permission cards

    /// Turn On Location stands until location is allowed; only over times from a stored place can it be
    /// put away, since with no times it is all the tab has to show.
    func testLocationCardStandsUntilLocationIsAllowed() {
        XCTAssertTrue(PermissionAsk.showsLocation(allowed: false, hasTimes: false, neverAskAgain: false))
        XCTAssertFalse(PermissionAsk.showsLocation(allowed: true, hasTimes: false, neverAskAgain: false), "allowed")
        XCTAssertFalse(PermissionAsk.showsLocation(allowed: true, hasTimes: true, neverAskAgain: false), "allowed")
        XCTAssertTrue(PermissionAsk.showsLocation(allowed: false, hasTimes: true, neverAskAgain: false), "times from a stored place")
        XCTAssertFalse(PermissionAsk.showsLocation(allowed: false, hasTimes: true, neverAskAgain: true), "put away over the times")
        XCTAssertTrue(PermissionAsk.showsLocation(allowed: false, hasTimes: false, neverAskAgain: true),
                      "with no times the card cannot be put away")
    }

    /// Turn On Notifications stands while the permission is unanswered or denied, the app's own Allow
    /// Notifications is on, and the card has not been put away.
    func testNotificationCardStandsOnlyForAMissingPermission() {
        func shows(_ status: UNAuthorizationStatus?, enabled: Bool = true, never: Bool = false) -> Bool {
            PermissionAsk.showsNotifications(status: status, enabledInApp: enabled, neverAskAgain: never)
        }
        XCTAssertTrue(shows(.notDetermined))
        XCTAssertTrue(shows(.denied))
        XCTAssertFalse(shows(.authorized))
        XCTAssertFalse(shows(.provisional))
        XCTAssertFalse(shows(nil), "not looked at yet: no card flashes at launch")
        XCTAssertFalse(shows(.notDetermined, enabled: false), "Allow Notifications is off in the app")
        XCTAssertFalse(shows(.denied, never: true), "put away")
    }

    /// The first fix becomes the home city (`seedHomeLocationIfNeeded`), and readers who installed away from
    /// home did not know (Abu, 2026-10-31): the Location card says so and, once a city is known, names it.
    func testLocationCardNamesTheHomeCityOnceItIsKnown() {
        XCTAssertTrue(PermissionCards.locationText.contains("home city"), "the card says the first place is saved as home")
        let home = Location(city: "San Francisco, CA", latitude: 37.7749, longitude: -122.4194)
        XCTAssertEqual(PermissionCards.homeCity(locationAllowed: true, home: home), "San Francisco, CA")
        XCTAssertNil(PermissionCards.homeCity(locationAllowed: false, home: home), "no row before location is allowed")
        XCTAssertNil(PermissionCards.homeCity(locationAllowed: true, home: nil), "no row until the first fix names a city")
        XCTAssertNil(PermissionCards.homeCity(locationAllowed: true, home: Location(city: "  ", latitude: 1, longitude: 2)),
                     "a blank label is no city")
    }

    // MARK: Motion (2026-10-21, Abu: "make rain and conditions move")

    private let box = CGSize(width: 300, height: 200)

    func testWrappedKeepsAValueInsideItsSpan() {
        XCTAssertEqual(SkyWeatherField.wrapped(-10, span: 100), 90)
        XCTAssertEqual(SkyWeatherField.wrapped(250, span: 100), 50)
        XCTAssertEqual(SkyWeatherField.wrapped(100, span: 100), 0)
        XCTAssertEqual(SkyWeatherField.wrapped(42, span: 100), 42)
    }

    func testRainStreaksFallAlongTheirLean() {
        let before = SkyWeatherField.rain(amount: 0.6, size: box, time: 100)
        let after = SkyWeatherField.rain(amount: 0.6, size: box, time: 100.05)
        XCTAssertEqual(before.count, after.count)
        for (p, q) in zip(before, after) {
            let fell = SkyWeatherField.wrapped(q.y - p.y, span: box.height)
            XCTAssertGreaterThan(fell, 0, "every streak moved down")
            XCTAssertLessThan(fell, box.height * 0.1, "a twentieth of a second moves a streak a little, never a wrap")
            let leaned = SkyWeatherField.wrapped(p.x - q.x, span: box.width)
            XCTAssertEqual(leaned, fell * 0.25, accuracy: 0.001, "it slides along its own lean")
            XCTAssertEqual(p.length, q.length)
        }
    }

    func testRainStaysInTheBoxAndThickensAsItPours() {
        let drizzle = SkyWeatherField.rain(amount: 0.3, size: box, time: 1234.5)
        let pour = SkyWeatherField.rain(amount: 1.0, size: box, time: 1234.5)
        XCTAssertLessThan(drizzle.count, pour.count)
        for streak in pour {
            XCTAssertTrue((0..<box.width).contains(streak.x) && (0..<box.height).contains(streak.y))
            XCTAssertGreaterThanOrEqual(streak.length, 9)
        }
        XCTAssertEqual(pour, SkyWeatherField.rain(amount: 1.0, size: box, time: 1234.5), "the same moment is the same frame")
    }

    func testSnowFallsSlowerThanRainAndSways() {
        let before = SkyWeatherField.snow(amount: 0.6, size: box, time: 100)
        let after = SkyWeatherField.snow(amount: 0.6, size: box, time: 100.05)
        let slowestRain = zip(SkyWeatherField.rain(amount: 0.6, size: box, time: 100),
                              SkyWeatherField.rain(amount: 0.6, size: box, time: 100.05))
            .map { SkyWeatherField.wrapped($1.y - $0.y, span: box.height) }.min()!
        var swayed = false
        for (p, q) in zip(before, after) {
            let fell = SkyWeatherField.wrapped(q.y - p.y, span: box.height)
            XCTAssertGreaterThan(fell, 0, "every flake moved down")
            XCTAssertLessThan(fell, slowestRain, "snow falls slower than the slowest raindrop")
            let dx = abs(q.x - p.x)
            let sway = min(dx, box.width - dx)
            if sway > 0.01 { swayed = true }
            XCTAssertLessThan(sway, 20, "a sway, not a jump")
            XCTAssertEqual(p.radius, q.radius)
            XCTAssertTrue((0..<box.width).contains(q.x) && (0..<box.height).contains(q.y))
        }
        XCTAssertTrue(swayed, "flakes drift sideways as they fall")
        XCTAssertLessThan(SkyWeatherField.snow(amount: 0.3, size: box, time: 1).count,
                          SkyWeatherField.snow(amount: 1.0, size: box, time: 1).count)
    }

    func testCloudsDriftWithTheWindAcrossTheUpperSky() {
        let before = SkyWeatherField.clouds(cover: 0.7, size: box, time: 50)
        let after = SkyWeatherField.clouds(cover: 0.7, size: box, time: 51)
        XCTAssertEqual(before.count, 6, "nine puffs at full cover, in proportion below it")
        XCTAssertTrue(SkyWeatherField.clouds(cover: 0.1, size: box, time: 50).isEmpty, "a few percent of cloud draws nothing")
        for (p, q) in zip(before, after) {
            let drifted = SkyWeatherField.wrapped(p.x - q.x, span: box.width + 2 * p.width)
            XCTAssertGreaterThan(drifted, 0, "a puff drifts left, the way the rain leans")
            XCTAssertLessThan(drifted, box.width * 0.05, "slowly: a second moves it a sliver")
            XCTAssertEqual(p.y, q.y, "it keeps its height")
            XCTAssertEqual(p.width, q.width)
            XCTAssertTrue((box.height * 0.05 ... box.height * 0.55).contains(p.y), "clouds live in the upper sky")
            XCTAssertGreaterThan(p.width, p.height, "a puff is wider than it is tall")
        }
    }

    func testFogBanksSitLowAndDrift() {
        let before = SkyWeatherField.fogBanks(size: box, time: 10)
        let after = SkyWeatherField.fogBanks(size: box, time: 11)
        XCTAssertFalse(before.isEmpty)
        for (p, q) in zip(before, after) {
            XCTAssertGreaterThanOrEqual(p.y, box.height * 0.5, "fog sits near the ground")
            XCTAssertEqual(p.y, q.y)
            let drifted = SkyWeatherField.wrapped(p.x - q.x, span: box.width + 2 * p.width)
            XCTAssertGreaterThan(drifted, 0, "a bank drifts left")
            XCTAssertLessThan(drifted, box.width * 0.05)
        }
    }

    /// The moving sky slides each puff along its lane and starts over after a lap (`SkyWeatherLayers`), so
    /// a lap has to end exactly where it began, out of sight.
    func testACloudsLapComesRoundWithoutAJump() {
        for lane in SkyWeatherField.cloudLanes(cover: 1, size: box) + SkyWeatherField.fogLanes(size: box) {
            XCTAssertGreaterThan(lane.speed, 0)
            let lap = lane.lap(across: box.width)
            let start = lane.puff(at: 400, across: box.width), end = lane.puff(at: 400 + lap / lane.speed, across: box.width)
            XCTAssertEqual(SkyWeatherField.wrapped(end.x - start.x + 1, span: lap), 1, accuracy: 0.001)
            XCTAssertGreaterThanOrEqual(lap, box.width + lane.width, "it is off one side before it comes in at the other")
        }
    }
}

/// Scrub or scroll on the sky card (`SkyScrubDirection`, 2026-12-12 and 12-19): a sideways swipe moves the
/// sun and an upright one scrolls the tab, with more room for the sun when the finger is holding it.
final class SkyScrubDirectionTests: XCTestCase {

    /// A swipe of `travel` points, `slant` degrees from level.
    private func verdict(_ slant: Double, travel: Double = 10, isHolding: Bool = false) -> Bool? {
        let angle = slant * .pi / 180
        return SkyScrubDirection.verdict(dx: CGFloat(travel * cos(angle)), dy: CGFloat(-travel * sin(angle)), isHolding: isHolding)
    }

    func testNoVerdictUntilTheFingerHasTravelled() {
        XCTAssertNil(SkyScrubDirection.verdict(dx: 0, dy: 0))
        XCTAssertNil(SkyScrubDirection.verdict(dx: 5, dy: -4), "jitter under the decision distance")
        XCTAssertNotNil(SkyScrubDirection.verdict(dx: SkyScrubDirection.decisionDistance, dy: 0))
    }

    func testSidewaysScrubsAtOnceEitherWay() {
        for slant in [0.0, 20, 35, 44, 136, 160, 180] { XCTAssertEqual(verdict(slant), true, "\(slant) degrees") }
    }

    func testUpAndDownScrollsAtOnce() {
        for slant in [61.0, 75, 90, 119, -61, -90] { XCTAssertEqual(verdict(slant), false, "\(slant) degrees") }
    }

    /// A thumb swings in an arc: between the two it is followed a little further before it is called.
    func testASlantInBetweenIsWatchedALittleLonger() {
        for slant in [47.0, 52, 58] { XCTAssertNil(verdict(slant, travel: 12), "\(slant) degrees") }
        XCTAssertEqual(verdict(50, travel: 17), true)
        XCTAssertEqual(verdict(55, travel: 17), false)
        XCTAssertLessThan(SkyScrubDirection.patience, 20, "the list must not feel held back")
    }

    /// On the sun, or after a rest, only a swipe close to straight up or down is a scroll.
    func testAFingerHoldingTheSunMovesItUnlessItGoesStraightUpOrDown() {
        for slant in [0.0, 45, 59] { XCTAssertEqual(verdict(slant, isHolding: true), true, "\(slant) degrees") }
        for slant in [76.0, 90] { XCTAssertEqual(verdict(slant, isHolding: true), false, "\(slant) degrees") }
        XCTAssertNil(verdict(65, travel: 12, isHolding: true))
        XCTAssertEqual(verdict(65, travel: 17, isHolding: true), true)
        XCTAssertEqual(verdict(72, travel: 17, isHolding: true), false)
    }

    func testTheSunIsHeldFromAFingersWidthAway() {
        let sun = CGPoint(x: 200, y: 80)
        XCTAssertTrue(SkyScrubDirection.isOnMarker(CGPoint(x: 220, y: 100), marker: sun))
        XCTAssertFalse(SkyScrubDirection.isOnMarker(CGPoint(x: 240, y: 80), marker: sun))
    }
}
