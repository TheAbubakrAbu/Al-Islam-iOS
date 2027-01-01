import XCTest
import CoreLocation
import Adhan
@testable import iPhone

/// Flight Mode (Abu, 2026-11-25: "i want it to be accurate telling u when to pray each prayer ON
/// the plane"): the route as a function of time, the prayers found along it, and the mode's own
/// rules (what counts as an aircraft, how a flight starts and ends, which ground times it replaces).
///
/// The anchor of the whole thing is the first test: where the route stands still on the ground, the
/// solver must give the times the app already shows for that place. Everything in the air is that
/// same sun, followed along a moving point and seen from a height.
@MainActor
final class FlightPrayerTests: XCTestCase {

    private struct Saved {
        let location: Location?
        let country: String
        let calculation: String
        let hanafi: Bool
        let automatic: Bool
        let snoozed: Double
        let planData: Data
        let traveling: Bool
        /// The stored Automatic calculation switch, as the store holds it (nil: never written).
        let automaticCalculation: Any?
    }
    private static var saved: Saved?

    /// 10 March 2026, 12:00 UTC: near an equinox, so no latitude here is in a polar season.
    private let day = Date(timeIntervalSince1970: 1_773_144_000)

    override func setUp() async throws {
        try await super.setUp()
        let settings = Settings.shared
        if Self.saved == nil {
            Self.saved = Saved(location: settings.currentLocation, country: settings.currentCountryCode,
                               calculation: settings.prayerCalculation, hanafi: settings.hanafiMadhab,
                               automatic: settings.flightAutomatic, snoozed: settings.flightAskSnoozedUntil,
                               planData: settings.flightPlanData,
                               traveling: settings.travelingMode,
                               automaticCalculation: UserDefaults.standard.object(forKey: "calculationAutomatic"))
        }
        // These tests move the location and the country (a flight ends in London; a refresh
        // geocodes wherever the test stands). With Automatic calculation on, the method would follow
        // and the next launch would announce a change nobody made. Off for the test, written to the
        // store itself: the property's didSet forgets which card was answered.
        UserDefaults.standard.set(false, forKey: "calculationAutomatic")
        settings.prayerCalculation = PrayerCalculationCatalog.muslimWorldLeagueID
        settings.hanafiMadhab = false
        settings.flightAutomatic = true
        settings.flightAskSnoozedUntil = 0
        FlightMode.shared.replacePlanForTesting(nil)
        settings.travelingMode = false
    }

    override func tearDown() async throws {
        let settings = Settings.shared
        FlightMode.shared.replacePlanForTesting(nil)
        if let saved = Self.saved {
            settings.prayerCalculation = saved.calculation
            settings.hanafiMadhab = saved.hanafi
            settings.flightAutomatic = saved.automatic
            settings.flightAskSnoozedUntil = saved.snoozed
            settings.flightPlanData = saved.planData
            settings.currentLocation = saved.location
            settings.currentCountryCode = saved.country
            settings.travelingMode = saved.traveling
            if let automatic = saved.automaticCalculation {
                UserDefaults.standard.set(automatic, forKey: "calculationAutomatic")
            } else {
                UserDefaults.standard.removeObject(forKey: "calculationAutomatic")
            }
        }
        try await super.tearDown()
    }

    // MARK: - Helpers

    private func place(_ code: String) throws -> FlightPlace {
        try XCTUnwrap(Airports.airport(code: code), "no airport \(code)").place
    }

    private func plan(_ from: String, _ to: String, departs: Date, hours: Double) throws -> FlightPlan {
        FlightPlan(origin: try place(from), destination: try place(to), departure: departs,
                   arrival: departs.addingTimeInterval(hours * 3600), anchor: nil, holdUntil: nil, detected: false)
    }

    private func timeline(_ plan: FlightPlan) throws -> FlightTimeline {
        FlightMode.shared.replacePlanForTesting(plan)
        return try XCTUnwrap(FlightMode.shared.currentTimeline())
    }

    private func nearest(_ kind: FlightPrayerKind, to time: Date, in events: [FlightPrayerEvent]) -> FlightPrayerEvent? {
        events.filter { $0.kind == kind }
            .min { abs($0.time.timeIntervalSince(time)) < abs($1.time.timeIntervalSince(time)) }
    }

    // MARK: - The sun on the ground

    /// On the board, a prayer on the ground reads exactly as that city's own table does.
    func testTheBoardsGroundRowsAreTheCitysOwnTimes() throws {
        let settings = Settings.shared
        let line = try timeline(try plan("JFK", "LHR", departs: day, hours: 7))
        var checked = 0
        for (phase, code) in [(FlightState.Phase.beforeTakeoff, "JFK"), (.afterLanding, "LHR")] {
            let here = try place(code)
            let location = Location(city: here.city, latitude: here.latitude, longitude: here.longitude)
            let tables = [-1, 0, 1].compactMap { offset in
                settings.getPrayerTimes(for: day.addingTimeInterval(Double(offset) * 86_400), at: location, fullPrayers: true)
            }.flatMap { $0 }
            for event in line.events where event.phase == phase {
                XCTAssertTrue(tables.contains { event.kind.matches(groundName: $0.nameTransliteration) && $0.time == event.time },
                              "\(code) \(event.kind) at \(event.time)")
                checked += 1
            }
        }
        XCTAssertGreaterThan(checked, 4)
    }

    /// Standing still at sea level, the route's prayers are the day's table for that place.
    func testARouteThatStandsStillGivesTheGroundTimes() throws {
        let settings = Settings.shared
        let rules = settings.flightPrayerRules(on: day).rules
        var worst: TimeInterval = 0
        for code in ["JED", "LHR", "CGK", "JFK", "CPT", "NRT", "GRU"] {
            let here = try place(code)
            // A flight that leaves two days from now: until then the traveler is at the origin.
            let plan = try plan(code, code == "JED" ? "LHR" : "JED", departs: day.addingTimeInterval(48 * 3600), hours: 6)
            let events = FlightPrayerSolver.events(along: plan.path, rules: rules,
                                                   from: day.addingTimeInterval(-30 * 3600), to: day.addingTimeInterval(30 * 3600))
            let location = Location(city: here.city, latitude: here.latitude, longitude: here.longitude)
            let table = try XCTUnwrap(settings.getPrayerTimes(for: day, at: location, fullPrayers: true))
            XCTAssertEqual(table.count, 6, code)
            for prayer in table {
                let kind = try XCTUnwrap(FlightPrayerKind.allCases.first { $0.matches(groundName: prayer.nameTransliteration) },
                                         prayer.nameTransliteration)
                let found = try XCTUnwrap(nearest(kind, to: prayer.time, in: events), "\(code) \(kind)")
                XCTAssertEqual(found.phase, .beforeTakeoff)
                let off = abs(found.time.timeIntervalSince(prayer.time))
                worst = max(worst, off)
                // The two round to the minute from instants a few seconds apart: never more than one.
                XCTAssertLessThanOrEqual(off, 60, "\(code) \(kind): \(found.time) against \(prayer.time)")
            }
        }
        print("FLIGHT ground agreement: worst \(Int(worst)) s")
    }

    /// The same comparison before any rounding: the instant the solver finds against the instant
    /// the ground engine finds. The two reach the sun's angle by different roads (a search along
    /// the route; Meeus's interpolation from midnight), and must meet within seconds.
    func testTheSolversInstantsAreTheGroundEnginesWithinSeconds() throws {
        let settings = Settings.shared
        let found = settings.flightPrayerRules(on: day)
        var parameters = settings.calculationParameters(forStoredLabel: settings.prayerCalculation)
        parameters.madhab = .shafi
        var worst: TimeInterval = 0
        for code in ["JED", "LHR", "CGK", "JFK", "CPT", "NRT", "GRU", "IST", "KUL", "LAX"] {
            let here = try place(code)
            parameters.highLatitudeRule = settings.resolvedHighLatitudeRule(latitude: here.latitude, parameters: parameters)
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = .current
            let date = calendar.dateComponents([.year, .month, .day], from: day)
            let ground = try XCTUnwrap(Settings.resolvedPrayerTimes(latitude: here.latitude, longitude: here.longitude,
                                                                    date: date, parameters: parameters), code)
            guard parameters.rounding == Rounding.none else { throw XCTSkip("this method rounds inside the engine") }
            let plan = try plan(code, code == "JED" ? "LHR" : "JED", departs: day.addingTimeInterval(48 * 3600), hours: 6)
            let events = FlightPrayerSolver.events(along: plan.path, rules: found.rules,
                                                   from: day.addingTimeInterval(-30 * 3600), to: day.addingTimeInterval(30 * 3600))
            let pairs: [(FlightPrayerKind, Date)] = [
                (.fajr, ground.fajr), (.sunrise, ground.sunrise), (.dhuhr, ground.dhuhr),
                (.asr, ground.asr), (.maghrib, ground.maghrib), (.isha, ground.isha),
            ]
            for (kind, engine) in pairs {
                let event = try XCTUnwrap(events.filter { $0.kind == kind }
                    .min { abs($0.instant.timeIntervalSince(engine)) < abs($1.instant.timeIntervalSince(engine)) })
                // The engine's instant carries the method's own minutes (Dhuhr +1 for this one).
                let mine = event.instant.addingTimeInterval(found.rules.adjustments[kind] ?? 0)
                    .addingTimeInterval(-Double(manualOffset(kind)) * 60)
                let off = abs(mine.timeIntervalSince(engine))
                // Where the high-latitude rule sets the time from the night's length, the engine
                // measures the night after that dawn and the solver the night the dawn ends: at
                // London in March the two nights differ by four minutes, a seventh of which shows.
                if event.fromNightPortion {
                    XCTAssertLessThanOrEqual(off, 120, "\(code) \(kind), from the night's length: \(off) s")
                    continue
                }
                worst = max(worst, off)
                XCTAssertLessThanOrEqual(off, 20, "\(code) \(kind): \(off) s")
            }
        }
        print("FLIGHT instant agreement: worst \(String(format: "%.1f", worst)) s")
    }

    private func manualOffset(_ kind: FlightPrayerKind) -> Int {
        let settings = Settings.shared
        switch kind {
        case .fajr: return settings.offsetFajr
        case .sunrise: return settings.offsetSunrise
        case .dhuhr: return settings.offsetDhuhr
        case .asr: return settings.offsetAsr
        case .maghrib: return settings.offsetMaghrib
        case .isha: return settings.offsetIsha
        }
    }

    // MARK: - The sun from a height

    func testTheHorizonDropsWithHeight() {
        XCTAssertEqual(FlightPrayerRules.horizonDip(altitude: 0), 0)
        XCTAssertEqual(FlightPrayerRules.horizonDip(altitude: 11_000), 3.63, accuracy: 0.05)
        XCTAssertEqual(FlightPrayerRules.horizonDip(altitude: 828), 1.0, accuracy: 0.05, "the Burj Khalifa's top: a degree")
    }

    /// The same point on the Earth, on the ground and 11 km above it: the sun sets later and rises
    /// earlier for the aircraft, dawn is earlier and nightfall later, and the two prayers read
    /// from the sun's height overhead (Dhuhr, Asr) do not move.
    func testAtCruisingHeightTheDayIsLongerAtBothEnds() throws {
        let settings = Settings.shared
        let rules = settings.flightPrayerRules(on: day).rules
        let cairo = try place("CAI")
        let location = Location(city: cairo.city, latitude: cairo.latitude, longitude: cairo.longitude)
        let table = try XCTUnwrap(settings.getPrayerTimes(for: day, at: location, fullPrayers: true))
        func ground(_ name: String) throws -> Date { try XCTUnwrap(table.first { $0.nameTransliteration == name }).time }

        // "Flying" from Cairo to Cairo for two days: always overhead, always at cruise height.
        let hover = FlightPlan(origin: cairo, destination: cairo, departure: day.addingTimeInterval(-24 * 3600),
                               arrival: day.addingTimeInterval(24 * 3600), anchor: nil, holdUntil: nil, detected: false)
        let events = FlightPrayerSolver.events(along: hover.path, rules: rules,
                                               from: day.addingTimeInterval(-20 * 3600), to: day.addingTimeInterval(20 * 3600))
        func air(_ kind: FlightPrayerKind, _ name: String) throws -> TimeInterval {
            let groundTime = try ground(name)
            let found = try XCTUnwrap(nearest(kind, to: groundTime, in: events))
            XCTAssertEqual(found.phase, .inFlight)
            XCTAssertEqual(found.altitude, 11_000, accuracy: 1)
            return found.time.timeIntervalSince(groundTime) / 60
        }

        let maghrib = try air(.maghrib, "Maghrib")
        XCTAssert((12...22).contains(maghrib), "Maghrib \(maghrib) min later")
        let sunrise = try air(.sunrise, "Shurooq")
        XCTAssert((-22 ... -12).contains(sunrise), "sunrise \(sunrise) min")
        XCTAssert(try air(.fajr, "Fajr") < -10, "dawn is seen earlier from above")
        XCTAssert(try air(.isha, "Isha") > 10, "the afterglow is seen longer from above")
        XCTAssertEqual(try air(.dhuhr, "Dhuhr"), 0, accuracy: 1)
        XCTAssertEqual(try air(.asr, "Asr"), 0, accuracy: 1)
    }

    // MARK: - The sun along a route

    /// Westbound with the sun, noon comes later than it would have at the origin and earlier than
    /// it will at the destination: the aircraft is between the two.
    func testFlyingWestNoonFallsBetweenTheTwoCities() throws {
        // London to New York, off the gate at 10:00 UTC, 8 hours.
        let start = Date(timeIntervalSince1970: (day.timeIntervalSince1970 / 86_400).rounded(.down) * 86_400 + 10 * 3600)
        let line = try timeline(try plan("LHR", "JFK", departs: start, hours: 8))
        let noon = try XCTUnwrap(line.inFlight.first { $0.kind == .dhuhr }, "no Dhuhr aboard")

        let settings = Settings.shared
        /// Noon that day for someone who stays in the city (a flight from it that has not left yet).
        func groundDhuhr(_ code: String) throws -> Date {
            let events = FlightPrayerSolver.events(
                along: try plan(code, code == "LHR" ? "JFK" : "LHR", departs: start.addingTimeInterval(72 * 3600), hours: 8).path,
                rules: settings.flightPrayerRules(on: start).rules,
                from: start.addingTimeInterval(-6 * 3600), to: start.addingTimeInterval(18 * 3600))
            return try XCTUnwrap(events.first { $0.kind == .dhuhr }).time
        }
        XCTAssertGreaterThan(noon.time, try groundDhuhr("LHR"))
        XCTAssertLessThan(noon.time, try groundDhuhr("JFK"))
    }

    /// On ordinary routes every prayer of the journey appears once, in the order a day runs,
    /// whatever the direction and however many time zones are crossed (the date line included).
    func testEveryPrayerOfAJourneyComesOnceAndInOrder() throws {
        let order: [FlightPrayerKind] = [.fajr, .sunrise, .dhuhr, .asr, .maghrib, .isha]
        let midnight = Date(timeIntervalSince1970: (day.timeIntervalSince1970 / 86_400).rounded(.down) * 86_400)
        let routes: [(String, String, Double, Double)] = [
            ("JFK", "LHR", 23, 7), ("LHR", "JFK", 10, 8), ("DXB", "CGK", 3, 8), ("JED", "CAI", 14, 2.2),
            ("LAX", "NRT", 19, 11.5), ("SYD", "LAX", 0, 13.5), ("IST", "GRU", 7, 13), ("DOH", "KUL", 20, 7.5),
        ]
        for (from, to, hour, length) in routes {
            let line = try timeline(try plan(from, to, departs: midnight.addingTimeInterval(hour * 3600), hours: length))
            XCTAssertFalse(line.events.isEmpty, "\(from)-\(to)")
            for (earlier, later) in zip(line.events, line.events.dropFirst()) {
                XCTAssertLessThan(earlier.time, later.time, "\(from)-\(to): \(earlier.kind) then \(later.kind)")
                let expected = order[(order.firstIndex(of: earlier.kind)! + 1) % order.count]
                XCTAssertEqual(later.kind, expected, "\(from)-\(to): \(later.kind) after \(earlier.kind)")
            }
            // Something comes in aboard a flight of two hours or more at these times of day.
            if length > 6 { XCTAssertFalse(line.inFlight.isEmpty, "\(from)-\(to)") }
        }
    }

    /// Over the Arctic the sun can sit on the horizon for hours, or stay under it, and an aircraft
    /// crossing meridians near the pole can see it move backward. Whatever the sky does, the
    /// journey's prayers only ever run forward, and no Dhuhr or Asr comes while the sun is down.
    func testPolarRoutesStillRunForward() throws {
        let order: [FlightPrayerKind] = [.fajr, .sunrise, .dhuhr, .asr, .maghrib, .isha]
        let settings = Settings.shared
        // Midwinter, midsummer and the equinox; both directions over the top of the world.
        for stamp in [1_797_897_600.0, 1_782_000_000.0, day.timeIntervalSince1970] {
            let midnight = Date(timeIntervalSince1970: (stamp / 86_400).rounded(.down) * 86_400)
            for (from, to, hour, length) in [("LAX", "DXB", 0.0, 16.0), ("DXB", "LAX", 5.0, 16.5),
                                             ("JFK", "HND", 16.0, 14.0), ("DOH", "SEA", 4.0, 15.0)] {
                let plan = try plan(from, to, departs: midnight.addingTimeInterval(hour * 3600), hours: length)
                let rules = settings.flightPrayerRules(on: plan.takeoff).rules
                let events = FlightPrayerSolver.events(along: plan.path, rules: rules,
                                                       from: plan.takeoff.addingTimeInterval(-18 * 3600),
                                                       to: plan.landing.addingTimeInterval(18 * 3600))
                XCTAssertFalse(events.isEmpty, "\(from)-\(to)")
                for (earlier, later) in zip(events, events.dropFirst()) {
                    XCTAssertLessThan(earlier.instant, later.instant, "\(from)-\(to)")
                    let steps = (order.firstIndex(of: later.kind)! - order.firstIndex(of: earlier.kind)! + 6) % 6
                    XCTAssert((1...3).contains(steps), "\(from)-\(to) at \(stamp): \(later.kind) after \(earlier.kind)")
                }
                for event in events where event.kind == .dhuhr || event.kind == .asr {
                    let state = try XCTUnwrap(plan.path.state(at: event.instant))
                    let solar = SolarPosition(date: event.instant)
                    let dip = FlightPrayerRules.horizonDip(altitude: state.altitude)
                    // The sky the prayer was read from: the aircraft's own, or past the latitude
                    // where the sun stops rising or setting, the nearest one where it still does.
                    let sky = FlightPrayerRules.skyLatitude(for: state.coordinate.latitude, declination: solar.declination, dip: dip)
                    let sun = solar.altitude(latitude: sky, longitude: state.coordinate.longitude)
                    XCTAssertGreaterThan(sun + FlightPrayerRules.horizonAngle + dip,
                                         -0.01, "\(from)-\(to): \(event.kind) with the sun down")
                    // Marked as an estimate when it was one. A noon the aircraft can see for
                    // itself, under a midnight sun, is not.
                    let own = solar.altitude(latitude: state.coordinate.latitude, longitude: state.coordinate.longitude)
                    let seesNoon = event.kind == .dhuhr && own + FlightPrayerRules.horizonAngle + dip > 0
                    XCTAssertEqual(event.fromNearestLatitude, sky != state.coordinate.latitude && !seesNoon,
                                   "\(from)-\(to): \(event.kind)")
                }
            }
        }
    }

    // MARK: - Where the sun does not rise, or does not set

    /// The latitude whose sky is read: the aircraft's own wherever the sun rises and sets that
    /// day, and past that the nearest one where it does, with no jump at the line between them.
    func testTheSkyIsReadWhereTheSunStillRisesAndSets() {
        let dip = FlightPrayerRules.horizonDip(altitude: 11_000)
        // Ordinary latitudes read their own sky in every season.
        for declination in [-23.44, 0, 23.44] {
            for latitude in [-55.0, -30, 0, 25, 40, 58] {
                XCTAssertEqual(FlightPrayerRules.skyLatitude(for: latitude, declination: declination, dip: dip), latitude)
            }
        }
        // Midwinter in the far north: 65 degrees, the latitude the ground's own list falls back to.
        XCTAssertEqual(FlightPrayerRules.skyLatitude(for: 80, declination: -23.44, dip: dip), 65, accuracy: 0.01)
        XCTAssertEqual(FlightPrayerRules.skyLatitude(for: 89, declination: -23.44, dip: 0), 65, accuracy: 0.01)
        // Midsummer: from a height the sun is seen further round the Earth, so it stops setting sooner.
        XCTAssertEqual(FlightPrayerRules.skyLatitude(for: 80, declination: 23.44, dip: dip), 65 - dip, accuracy: 0.01)
        XCTAssertEqual(FlightPrayerRules.skyLatitude(for: 80, declination: 23.44, dip: 0), 65, accuracy: 0.01)
        // The south is the mirror of the north.
        XCTAssertEqual(FlightPrayerRules.skyLatitude(for: -80, declination: 23.44, dip: dip), -65, accuracy: 0.01)
        XCTAssertEqual(FlightPrayerRules.skyLatitude(for: -80, declination: -23.44, dip: dip), -(65 - dip), accuracy: 0.01)
        // At an equinox the sun rises and sets almost to the pole.
        XCTAssertEqual(FlightPrayerRules.skyLatitude(for: 80, declination: 0, dip: 0), 80)
        // No jump where the stand-in begins.
        XCTAssertEqual(FlightPrayerRules.skyLatitude(for: 64.99, declination: -23.44, dip: dip), 64.99, accuracy: 0.001)
        XCTAssertEqual(FlightPrayerRules.skyLatitude(for: 65.01, declination: -23.44, dip: dip), 65, accuracy: 0.011)
    }

    /// Los Angeles to Dubai in December leaves just before sunset, crosses the polar night and
    /// lands the next evening: the passenger's own sky shows no sunrise for about 26 hours, while a
    /// whole day passes on the ground below. Five prayers are due in every day and night (the
    /// Council of Senior Scholars' resolution 61, on the lands where the sun does not rise or set:
    /// estimate from the nearest land where it does), so the board must hold that day's prayers,
    /// in order, with the ones it had to estimate marked. It used to hold one Fajr.
    func testAPolarNightStillOwesADaysPrayers() throws {
        let midnight = Date(timeIntervalSince1970: 1_797_897_600)   // 22 December 2026, 00:00 UTC
        let line = try timeline(try plan("LAX", "DXB", departs: midnight, hours: 16))
        let aboard = line.inFlight.filter { $0.kind != .sunrise }
        // The evening it left in, then a whole day by estimate, then the evening it lands in.
        XCTAssertEqual(aboard.map(\.kind), [.maghrib, .isha, .fajr, .dhuhr, .asr, .maghrib, .isha])
        XCTAssertEqual(aboard.map(\.fromNearestLatitude), [false, false, true, true, true, false, false])
        // An estimate is only ever made past the latitude where the sun stops rising that day.
        for event in line.inFlight where event.fromNearestLatitude {
            XCTAssertGreaterThan(event.coordinate.latitude, 64.9, "\(event.kind)")
        }
        // Dhuhr and Asr of the estimated day are prayed before the sun the passenger does see,
        // further south, has yellowed.
        let dhuhr = try XCTUnwrap(aboard.first { $0.kind == .dhuhr })
        let sunset = try XCTUnwrap(aboard.last { $0.kind == .maghrib })
        XCTAssertEqual(line.windowEnd(for: dhuhr), sunset.time.addingTimeInterval(-FlightTimeline.sunYellows))
        // No two prayers of the journey more than a day apart: nothing was skipped.
        let prayers = line.events.filter { $0.kind != .sunrise }
        for (earlier, later) in zip(prayers, prayers.dropFirst()) {
            XCTAssertLessThan(later.time.timeIntervalSince(earlier.time), 16 * 3600, "\(earlier.kind) to \(later.kind)")
        }
        // Dubai's own next morning is on the board too (it was dropped as "the same Fajr again").
        let landed = line.events.filter { $0.phase == .afterLanding }.map(\.kind)
        XCTAssert(landed.contains(.fajr), "after landing: \(landed)")
    }

    /// A route that never goes near the pole reads its own sky from end to end.
    func testAnOrdinaryRouteEstimatesNothing() throws {
        let midnight = Date(timeIntervalSince1970: 1_797_897_600)
        for (from, to, hour, length) in [("JFK", "LHR", 23.0, 7.0), ("DXB", "CGK", 3.0, 8.0), ("JED", "CAI", 14.0, 2.2)] {
            let line = try timeline(try plan(from, to, departs: midnight.addingTimeInterval(hour * 3600), hours: length))
            XCTAssertFalse(line.events.contains { $0.fromNearestLatitude }, "\(from)-\(to)")
        }
    }

    /// The same flight in June never loses the sun. The short night the nearest land has is
    /// estimated for it, and the day still runs forward.
    func testAPolarDayStillRunsThroughANight() throws {
        let midnight = Date(timeIntervalSince1970: 1_782_000_000)   // 21 June 2026, 00:00 UTC
        let line = try timeline(try plan("LAX", "DXB", departs: midnight.addingTimeInterval(23 * 3600), hours: 16))
        let night = line.inFlight.filter { [.maghrib, .isha, .fajr].contains($0.kind) }
        XCTAssertEqual(night.map(\.kind), [.maghrib, .isha, .fajr], "the night the sun never showed")
        XCTAssert(night.allSatisfy(\.fromNearestLatitude))
        // Noon over the Arctic that day is one the passenger sees for himself: no estimate.
        let noon = try XCTUnwrap(line.inFlight.first { $0.kind == .dhuhr })
        XCTAssertGreaterThan(noon.coordinate.latitude, 62)
        XCTAssertFalse(noon.fromNearestLatitude)
        let order: [FlightPrayerKind] = [.fajr, .sunrise, .dhuhr, .asr, .maghrib, .isha]
        for (earlier, later) in zip(line.events, line.events.dropFirst()) {
            XCTAssertLessThan(earlier.time, later.time)
            let steps = (order.firstIndex(of: later.kind)! - order.firstIndex(of: earlier.kind)! + 6) % 6
            XCTAssert((1...3).contains(steps), "\(later.kind) after \(earlier.kind)")
        }
        let prayers = line.events.filter { $0.kind != .sunrise }
        for (earlier, later) in zip(prayers, prayers.dropFirst()) {
            XCTAssertLessThan(later.time.timeIntervalSince(earlier.time), 16 * 3600, "\(earlier.kind) to \(later.kind)")
        }
    }

    /// Doha to Seattle in December: Dhuhr and Asr come in over Russia, the plane crosses the
    /// polar night against the sun, and lands in a Seattle morning with that city's noon still
    /// ahead. The day the passenger has already prayed is not handed to him twice: his next
    /// prayer is Maghrib, five in his twenty-four hours.
    func testFlyingBackIntoTheMorningDoesNotRepeatTheDay() throws {
        let midnight = Date(timeIntervalSince1970: 1_797_897_600)
        let line = try timeline(try plan("DOH", "SEA", departs: midnight.addingTimeInterval(4 * 3600), hours: 15))
        XCTAssertEqual(line.inFlight.map(\.kind), [.dhuhr, .asr])
        XCTAssertEqual(line.events.first { $0.phase == .afterLanding }?.kind, .maghrib)
        let fajr = try XCTUnwrap(line.events.last { $0.kind == .fajr && $0.phase == .beforeTakeoff })
        let isha = try XCTUnwrap(line.events.first { $0.kind == .isha && $0.phase == .afterLanding })
        XCTAssertEqual(isha.time.timeIntervalSince(fajr.time) / 3600, 24, accuracy: 1.5)
    }

    // MARK: - Where the aircraft is

    /// What the card prints: on the route by the timetable until the GPS speaks, then the fix's
    /// own speed, height and heading while they are fresh.
    func testTheReadingFollowsTheRouteThenTheFix() throws {
        let start = Date(timeIntervalSince1970: (day.timeIntervalSince1970 / 86_400).rounded(.down) * 86_400 + 23 * 3600)
        var flying = try plan("JFK", "LHR", departs: start, hours: 7)
        var line = try timeline(flying)
        XCTAssertNil(line.reading(at: start), "still at the gate")
        XCTAssertNil(line.reading(at: line.landing.addingTimeInterval(600)), "on the ground again")

        let middle = line.takeoff.addingTimeInterval(line.landing.timeIntervalSince(line.takeoff) / 2)
        let estimated = try XCTUnwrap(line.reading(at: middle))
        XCTAssertNil(estimated.fixedAt)
        XCTAssertEqual(estimated.coordinate, try XCTUnwrap(flying.path.state(at: middle)).coordinate)
        XCTAssertEqual(estimated.altitude, 11_000, accuracy: 1)
        XCTAssert((200...290).contains(estimated.speed), "a jet's cruise, not \(estimated.speed) m/s")
        XCTAssertEqual(flying.path.speed(at: start), 0, "no speed at the gate")
        // Slower in the climb than in the cruise.
        XCTAssertLessThan(flying.path.speed(at: line.takeoff.addingTimeInterval(120)), estimated.speed)

        // A fix an hour short of the middle, off the planned track, slower and lower than the guess.
        let fixTime = middle.addingTimeInterval(-3600)
        flying.anchor = FlightFix(latitude: 52, longitude: -45, altitude: 10_300, speed: 231, course: 77, time: fixTime)
        line = try timeline(flying)
        let fresh = try XCTUnwrap(line.reading(at: fixTime.addingTimeInterval(60)))
        XCTAssertEqual(fresh.fixedAt, fixTime)
        XCTAssertEqual(fresh.speed, 231)
        XCTAssertEqual(fresh.altitude, 10_300)
        XCTAssertEqual(fresh.course, 77)
        XCTAssertLessThan(FlightGeometry.distance(from: fresh.coordinate, to: FlightCoordinate(latitude: 52, longitude: -45)), 20_000)
        // Ten minutes on the heading is the route's again; half an hour on, so are speed and height.
        let later = try XCTUnwrap(line.reading(at: fixTime.addingTimeInterval(600)))
        XCTAssertEqual(later.speed, 231)
        XCTAssertNotEqual(later.course, 77)
        let stale = try XCTUnwrap(line.reading(at: fixTime.addingTimeInterval(FlightTimeline.fixHolds + 60)))
        XCTAssertNotEqual(stale.speed, 231)
        XCTAssertEqual(stale.fixedAt, fixTime, "it still says how old the fix is")
        // The place is printed to a tenth of a degree, north and west named.
        let printed = FlightFormat.position(FlightCoordinate(latitude: 51.23, longitude: -30.44))
        XCTAssert(printed.contains("51.2") && printed.contains("30.4"), printed)
    }

    // MARK: - The globe

    /// The coastlines shipped for the globe: all there, the right way round, and on the sphere.
    func testTheWorldsLandIsWholeAndTheRightWayRound() throws {
        let rings = WorldLand.rings
        XCTAssertGreaterThan(rings.count, 400)
        XCTAssertGreaterThan(rings.reduce(0) { $0 + $1.points.count }, 12_000)
        XCTAssertEqual(rings.filter(\.isHole).count, 1, "the Caspian")
        for ring in rings {
            for point in ring.points {
                XCTAssertEqual((point * point).sum(), 1, accuracy: 0.001)
            }
        }
        /// Whether any coast passes within a few degrees of a place.
        func hasCoast(near latitude: Double, _ longitude: Double) -> Bool {
            let target = WorldLand.unit(latitude: latitude, longitude: longitude)
            return rings.contains { $0.points.contains { ($0 * target).sum() > 0.9986 } }   // about 3 degrees
        }
        XCTAssert(hasCoast(near: 21.5, 39.2), "Jeddah")
        XCTAssert(hasCoast(near: 51.1, 1.3), "Dover")
        XCTAssert(hasCoast(near: -33.9, 151.2), "Sydney")
        XCTAssert(hasCoast(near: 40.6, -74.0), "New York")
        XCTAssertFalse(hasCoast(near: 0, -30), "the middle of the Atlantic")
        XCTAssertFalse(hasCoast(near: -40, 100), "the southern Indian Ocean")
        // A file that is not the map draws no land instead of crashing.
        XCTAssert(WorldLand.parse([]).isEmpty)
        XCTAssert(WorldLand.parse(Array("WLND".utf8) + [1, 0, 9, 0, 200, 0]).isEmpty)
        XCTAssert(WorldLand.parse(Array("nope, not a map at all".utf8)).isEmpty)
    }

    /// The globe is the Earth seen from above the aircraft, north up, and its night side is where
    /// the sun is not.
    func testTheGlobeIsSeenFromAboveThePlane() throws {
        let view = FlightGlobeView(center: FlightCoordinate(latitude: 0, longitude: 0))
        let here = view.project(WorldLand.unit(latitude: 0, longitude: 0))
        XCTAssertEqual(here.x, 0, accuracy: 0.001)
        XCTAssertEqual(here.y, 0, accuracy: 0.001)
        XCTAssertEqual(here.depth, 1, accuracy: 0.001)
        // East is to the right, north is up, and the far side of the Earth is not drawn.
        XCTAssertEqual(view.project(WorldLand.unit(latitude: 0, longitude: 30)).x, 0.5, accuracy: 0.001)
        XCTAssertEqual(view.project(WorldLand.unit(latitude: 30, longitude: 0)).y, 0.5, accuracy: 0.001)
        let middle = CGPoint(x: 100, y: 100)
        XCTAssertNil(view.place(FlightCoordinate(latitude: 0, longitude: 170), middle: middle, radius: 90))
        let north = view.place(FlightCoordinate(latitude: 60, longitude: 0), middle: middle, radius: 90)
        XCTAssertLessThan(try XCTUnwrap(north).y, 100, "north is toward the top of the screen")

        // 10 March 2026, noon in Greenwich: the sun is overhead just south of the equator, near 0 E.
        let sun = FlightGlobeScene.subsolarPoint(at: day)
        XCTAssert((-6 ... -2).contains(sun.latitude), "\(sun.latitude)")
        XCTAssert((-1...6).contains(sun.longitude), "\(sun.longitude)")
        // Six hours on, it is over the Americas.
        XCTAssertEqual(FlightGlobeScene.subsolarPoint(at: day.addingTimeInterval(6 * 3600)).longitude, sun.longitude - 90, accuracy: 1)
        // Seen from under the sun the whole face is day; from the far side it is all night.
        XCTAssertNil(FlightGlobeView(center: sun).night(sun: sun, middle: middle, radius: 90))
        let far = FlightCoordinate(latitude: -sun.latitude, longitude: sun.longitude + 180)
        let night = try? XCTUnwrap(FlightGlobeView(center: far).night(sun: sun, middle: middle, radius: 90))
        XCTAssertEqual(night?.boundingRect.width ?? 0, 180, accuracy: 0.5)
        // From the line between them, about half of the face.
        let edge = FlightCoordinate(latitude: 0, longitude: sun.longitude + 90)
        let half = FlightGlobeView(center: edge).night(sun: sun, middle: middle, radius: 90)
        XCTAssertNotNil(half)
        XCTAssert((80...100).contains(half?.boundingRect.width ?? 0), "\(half?.boundingRect.width ?? 0)")
    }

    // MARK: - The route

    func testTheRouteLeavesTheOriginAndReachesTheDestination() throws {
        let plan = try plan("JFK", "LHR", departs: day, hours: 7)
        let path = plan.path
        XCTAssertEqual(plan.takeoff, day.addingTimeInterval(15 * 60), "wheels up after the taxi out")
        XCTAssertEqual(plan.landing, day.addingTimeInterval(7 * 3600 - 8 * 60), "wheels down before the taxi in")

        let start = try XCTUnwrap(path.state(at: plan.takeoff))
        XCTAssertEqual(start.coordinate.latitude, plan.origin!.latitude, accuracy: 0.001)
        XCTAssertEqual(start.altitude, 0, accuracy: 1)
        let end = try XCTUnwrap(path.state(at: plan.landing))
        XCTAssertEqual(end.coordinate.longitude, plan.destination!.longitude, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(path.state(at: day)).phase, .beforeTakeoff)
        XCTAssertEqual(try XCTUnwrap(path.state(at: plan.landing.addingTimeInterval(60))).phase, .afterLanding)

        // Midway: on the great circle (the two parts add up to the whole), at cruise, heading east.
        let middle = try XCTUnwrap(path.state(at: plan.takeoff.addingTimeInterval(plan.landing.timeIntervalSince(plan.takeoff) / 2)))
        let whole = FlightGeometry.distance(from: plan.origin!.coordinate, to: plan.destination!.coordinate)
        let parts = FlightGeometry.distance(from: plan.origin!.coordinate, to: middle.coordinate)
            + FlightGeometry.distance(from: middle.coordinate, to: plan.destination!.coordinate)
        XCTAssertEqual(parts, whole, accuracy: 1_000)
        XCTAssertEqual(whole, 5_540_000, accuracy: 30_000, "JFK to LHR is about 5,540 km")
        XCTAssertEqual(middle.altitude, 11_000, accuracy: 1)
        XCTAssert((40...110).contains(try XCTUnwrap(middle.course)), "course \(String(describing: middle.course))")
        // The North Atlantic track runs well north of both cities.
        XCTAssertGreaterThan(middle.coordinate.latitude, 51)

        var last = -1.0
        for minute in stride(from: 0.0, through: 7 * 60, by: 10) {
            let covered = path.progress(at: day.addingTimeInterval(minute * 60)).covered
            XCTAssertGreaterThanOrEqual(covered, last)
            last = covered
        }
        XCTAssertEqual(last, whole, accuracy: 1_000)
    }

    func testAHoldAtTheGateSlidesTheWholeFlight() throws {
        var plan = try plan("JFK", "LHR", departs: day, hours: 7)
        let length = plan.landing.timeIntervalSince(plan.takeoff)
        plan.holdUntil = day.addingTimeInterval(75 * 60)
        XCTAssertEqual(plan.takeoff, day.addingTimeInterval(75 * 60))
        XCTAssertEqual(plan.landing.timeIntervalSince(plan.takeoff), length, accuracy: 1, "the same flight, an hour later")
    }

    // MARK: - Which ground times a flight replaces

    func testGroundTimesGiveWayInsideTheFlightAndReturnAfterIt() throws {
        let line = try timeline(try plan("JFK", "LHR", departs: day, hours: 7))
        XCTAssertTrue(line.keepsOriginPrayer(named: "Dhuhr", at: line.takeoff.addingTimeInterval(-3 * 3600)))
        XCTAssertFalse(line.keepsOriginPrayer(named: "Asr", at: line.takeoff.addingTimeInterval(3 * 3600)))
        XCTAssertFalse(line.keepsOriginPrayer(named: "Isha", at: line.landing.addingTimeInterval(3 * 3600)),
                       "after landing the destination's list speaks")
        XCTAssertFalse(line.keepsDestinationPrayer(named: "Asr", at: line.landing.addingTimeInterval(-3 * 3600)))
        XCTAssertTrue(line.keepsDestinationPrayer(named: "Isha", at: line.landing.addingTimeInterval(3 * 3600)))

        // At the seam each of the journey's prayers has exactly one owner.
        for event in line.events where abs(event.time.timeIntervalSince(line.takeoff)) < 40 * 60 {
            let origin = line.keepsOriginPrayer(named: event.kind.name, at: event.time)
            XCTAssertEqual(origin, event.phase == .beforeTakeoff, "\(event.kind) at takeoff")
        }
        for event in line.events where abs(event.time.timeIntervalSince(line.landing)) < 40 * 60 {
            let destination = line.keepsDestinationPrayer(named: event.kind.name, at: event.time)
            XCTAssertEqual(destination, event.phase == .afterLanding, "\(event.kind) at landing")
        }
    }

    func testAPrayerWhoseTimeOutlastsTheFlightCanWaitForTheGround() throws {
        // Jeddah to Cairo, two hours and a quarter, leaving a little after noon in Jeddah.
        let midnight = Date(timeIntervalSince1970: (day.timeIntervalSince1970 / 86_400).rounded(.down) * 86_400)
        let line = try timeline(try plan("JED", "CAI", departs: midnight.addingTimeInterval(9 * 3600 + 40 * 60), hours: 2.25))
        for event in line.inFlight where event.kind != .sunrise {
            let end = try XCTUnwrap(line.windowEnd(for: event), "\(event.kind)")
            XCTAssertGreaterThan(end, event.time)
            XCTAssertEqual(line.canWaitForLanding(event), end > line.landing.addingTimeInterval(30 * 60))
        }
        // Dhuhr comes in at Jeddah before this flight or aboard it; either way its time, joined
        // with Asr's, runs to sunset, hours after landing.
        if let dhuhr = line.inFlight.first(where: { $0.kind == .dhuhr }) {
            XCTAssertEqual(line.canWaitForLanding(dhuhr), true)
        }
    }

    // MARK: - The mode

    func testOnlyAnAircraftMovesLikeThis() {
        XCTAssertTrue(FlightMode.isAirborne(speed: 250, altitude: 11_000), "an airliner in cruise")
        XCTAssertTrue(FlightMode.isAirborne(speed: 135, altitude: nil), "faster than any train, height unknown")
        XCTAssertTrue(FlightMode.isAirborne(speed: 90, altitude: 5_000), "a turboprop, or a climb")
        XCTAssertFalse(FlightMode.isAirborne(speed: 90, altitude: 40), "a high-speed train")
        XCTAssertFalse(FlightMode.isAirborne(speed: 40, altitude: 3_600), "a road over a mountain pass")
        XCTAssertFalse(FlightMode.isAirborne(speed: 0, altitude: 2_300), "standing in a high city")
    }

    /// Abu, 2026-12-21: "you don't even need permission ... just turn it on but then have a
    /// confirmation dialog saying u wanna revert". Turned off, it stays off for the flight, and the
    /// card stays up for as long as the phone is in the air.
    func testAFixInTheAirTurnsItselfOnAndTurningItOffIsRespected() throws {
        let flight = FlightMode.shared
        let fix = FlightFix(latitude: 50, longitude: -30, altitude: 11_200, speed: 245, course: 80, time: Date())
        flight.note(fix: fix)
        XCTAssertEqual(flight.plan?.anchor, fix, "no permission asked first")
        XCTAssertEqual(flight.plan?.startedItself, true, "the dialog asks afterwards")
        XCTAssertEqual(flight.status, .inFlight)
        XCTAssertNil(flight.offer, "on: nothing left to offer")

        flight.revertAutomaticStart()
        XCTAssertNil(flight.plan)
        XCTAssertEqual(flight.offer, .flying, "plainly in the air: the card stays")
        flight.note(fix: fix)
        XCTAssertNil(flight.plan, "turned off means not back on at the next fix")
        XCTAssertEqual(flight.offer, .flying)
        flight.declineOffer()
        XCTAssertEqual(flight.offer, .flying, "still in the air, still offered")

        // Taken back up from the card: the same flight, and nothing left to confirm.
        flight.turnOn()
        XCTAssertEqual(flight.plan?.anchor, fix)
        XCTAssertNil(flight.plan?.startedItself)

        flight.replacePlanForTesting(nil)
        Settings.shared.flightAskSnoozedUntil = 0
        Settings.shared.flightAutomatic = false
        flight.note(fix: fix)
        XCTAssertNil(flight.plan, "the switch is off")
        XCTAssertEqual(flight.offer, .flying)
    }

    func testKeepingAnAutomaticStartOnlyAnswersTheQuestion() throws {
        let flight = FlightMode.shared
        flight.note(fix: FlightFix(latitude: 50, longitude: -30, altitude: 11_200, speed: 245, course: 80, time: Date()))
        let before = try XCTUnwrap(flight.plan)
        flight.keepAutomaticStart()
        let after = try XCTUnwrap(flight.plan)
        XCTAssertNil(after.startedItself)
        XCTAssertEqual(before.route, after.route)
        flight.revertAutomaticStart()
        XCTAssertNotNil(flight.plan, "answered: there is nothing left to revert")
    }

    /// One wild reading must not turn anything on: speed alone needs a second fix behind it.
    func testOneWildReadingIsNotAFlight() {
        let now = Date()
        func fix(_ speed: Double, _ altitude: Double?, _ ago: TimeInterval) -> FlightFix {
            FlightFix(latitude: 50, longitude: -30, altitude: altitude, speed: speed, course: 80, time: now.addingTimeInterval(-ago))
        }
        XCTAssertTrue(FlightMode.isSurelyFlying(fix(245, 11_000, 0), after: nil))
        XCTAssertFalse(FlightMode.isSurelyFlying(fix(245, nil, 0), after: nil))
        XCTAssertFalse(FlightMode.isSurelyFlying(fix(245, 60, 0), after: nil))
        XCTAssertTrue(FlightMode.isSurelyFlying(fix(245, nil, 0), after: fix(240, nil, 20)))
        XCTAssertFalse(FlightMode.isSurelyFlying(fix(245, nil, 0), after: fix(240, nil, 1)), "the same burst")
        XCTAssertFalse(FlightMode.isSurelyFlying(fix(245, nil, 0), after: fix(240, nil, 3_600)))
        XCTAssertFalse(FlightMode.isSurelyFlying(fix(62, 2_600, 0), after: nil), "a slow, high fix is followed, not started from")
    }

    /// The GPS gives a fix a second while it is on. With no height in any of them, the run together
    /// is what says it, although no two in a row are three seconds apart.
    func testARunOfFixesASecondApartIsAFlight() {
        let flight = FlightMode.shared
        let now = Date()
        for second in 0..<3 {
            flight.note(fix: FlightFix(latitude: 50, longitude: -30 + Double(second) * 0.0035, altitude: nil, speed: 245, course: 80,
                                       time: now.addingTimeInterval(Double(second))))
        }
        XCTAssertNil(flight.plan, "two seconds of it could still be a wild reading")
        flight.note(fix: FlightFix(latitude: 50, longitude: -29.98, altitude: nil, speed: 245, course: 80, time: now.addingTimeInterval(4)))
        XCTAssertEqual(flight.plan?.startedItself, true)
    }

    /// A run that opens on a slow reading, or that has gone on longer than two fixes may be apart,
    /// still agrees with itself: what it is compared with moves along.
    func testASlowFirstFixDoesNotHoldTheRunBack() {
        let flight = FlightMode.shared
        let now = Date()
        flight.note(fix: FlightFix(latitude: 50, longitude: -30, altitude: 2_700, speed: 65, course: 80, time: now))
        flight.note(fix: FlightFix(latitude: 50, longitude: -29.98, altitude: nil, speed: 210, course: 80, time: now.addingTimeInterval(8)))
        XCTAssertNil(flight.plan)
        flight.note(fix: FlightFix(latitude: 50, longitude: -29.96, altitude: nil, speed: 230, course: 80, time: now.addingTimeInterval(14)))
        XCTAssertEqual(flight.plan?.startedItself, true)
    }

    func testStartingItselfFollowsTheCourseBeingFlown() throws {
        let flight = FlightMode.shared
        // With no last place to start from, the route begins at the fix.
        Settings.shared.currentLocation = nil
        let fix = FlightFix(latitude: 50, longitude: -30, altitude: 11_200, speed: 245, course: 90, time: Date())
        flight.note(fix: fix)
        let plan = try XCTUnwrap(flight.plan)
        XCTAssertTrue(plan.detected)
        XCTAssertNil(plan.destination)
        XCTAssertEqual(flight.status, .inFlight)

        let line = try XCTUnwrap(flight.currentTimeline())
        let hourOn = try XCTUnwrap(plan.path.state(at: fix.time.addingTimeInterval(3600)))
        XCTAssertEqual(hourOn.phase, .inFlight)
        // An hour at 245 m/s is 882 km, east from 30 W.
        XCTAssertEqual(FlightGeometry.distance(from: fix.coordinate, to: hourOn.coordinate), 882_000, accuracy: 5_000)
        XCTAssertGreaterThan(hourOn.coordinate.longitude, fix.longitude)
        XCTAssertTrue(line.events.allSatisfy { $0.phase == .inFlight })
        XCTAssertTrue(line.keepsOriginPrayer(named: "Isha", at: line.landing.addingTimeInterval(3600)),
                      "with no destination, nothing else speaks for the hours after the horizon")
    }

    func testAFixInTheAirReanchorsATypedFlight() throws {
        let flight = FlightMode.shared
        let departs = Date().addingTimeInterval(-2 * 3600)
        flight.replacePlanForTesting(try plan("JFK", "LHR", departs: departs, hours: 7))
        // Two hours out, somewhere south of the track the timetable assumed.
        let fix = FlightFix(latitude: 44, longitude: -50, altitude: 10_900, speed: 260, course: 70, time: Date())
        flight.note(fix: fix)
        let plan = try XCTUnwrap(flight.plan)
        XCTAssertEqual(plan.anchor, fix)

        let now = try XCTUnwrap(plan.path.state(at: fix.time.addingTimeInterval(1)))
        XCTAssertEqual(now.coordinate.latitude, 44, accuracy: 0.05)
        XCTAssertEqual(now.coordinate.longitude, -50, accuracy: 0.05)
        // The landing follows from the distance left at the speed measured.
        let left = FlightGeometry.distance(from: fix.coordinate, to: plan.destination!.coordinate)
        XCTAssertEqual(plan.landing.timeIntervalSince(fix.time), left / 260 + 8 * 60, accuracy: 1)
        let line = try XCTUnwrap(flight.currentTimeline())
        if let soon = line.inFlight.first(where: { $0.instant > fix.time && $0.instant < fix.time.addingTimeInterval(3600) }) {
            XCTAssertFalse(line.isEstimate(soon), "a prayer within two hours of a fix rests on the fix")
        }
    }

    func testAFixOnTheGroundAwayFromTheOriginEndsTheFlight() throws {
        let flight = FlightMode.shared
        var typed = try plan("JFK", "LHR", departs: Date().addingTimeInterval(-7 * 3600), hours: 7.2)
        typed.anchor = FlightFix(latitude: 52, longitude: -10, altitude: 9_000, speed: 240, course: 100,
                                 time: Date().addingTimeInterval(-3600))
        flight.replacePlanForTesting(typed)
        XCTAssertEqual(flight.status, .inFlight)

        let heathrow = try place("LHR")
        flight.note(fix: FlightFix(latitude: heathrow.latitude, longitude: heathrow.longitude, altitude: 25,
                                   speed: 8, course: nil, time: Date()))
        XCTAssertNil(flight.plan)
        XCTAssertEqual(flight.status, .off)
        XCTAssertEqual(flight.arrival?.place?.code, "LHR")
        XCTAssertEqual(flight.arrival?.adopted, false, "the fix says where the phone is: nothing is taken on trust")
    }

    /// A flight set up and never taken. When its landing time passes the phone is still at home and
    /// says so, and the location must not be moved to the destination.
    func testAFlightNeverTakenLeavesThePhoneWhereItIs() throws {
        let flight = FlightMode.shared
        let settings = Settings.shared
        let home = Location(city: "Irvine, CA", latitude: 33.6846, longitude: -117.8265)
        settings.currentLocation = home
        flight.replacePlanForTesting(try plan("LAX", "LHR", departs: Date().addingTimeInterval(-12 * 3600), hours: 10.5))
        // The phone, sitting at home, reports in (a fix that moves nothing, so nothing is committed).
        flight.note(fix: FlightFix(latitude: home.latitude, longitude: home.longitude, altitude: 20,
                                   speed: 0, course: nil, time: Date()))
        XCTAssertNil(flight.plan, "on the ground far from the origin airport, hours after takeoff: the flight is over")
        XCTAssertNil(flight.arrival?.place, "not at the destination")
        XCTAssertEqual(settings.currentLocation?.city, "Irvine, CA")

        // The same when it is the clock that ends the flight: the phone last spoke from a freeway
        // in California (too fast to be standing at a gate, far too slow to be an aircraft).
        flight.replacePlanForTesting(try plan("JFK", "LHR", departs: Date().addingTimeInterval(-12 * 3600), hours: 7))
        flight.note(fix: FlightFix(latitude: home.latitude, longitude: home.longitude, altitude: 20,
                                   speed: 31, course: 90, time: Date()))
        XCTAssertNotNil(flight.plan)
        flight.end(arrived: true)
        XCTAssertNil(flight.plan)
        XCTAssertEqual(flight.arrival?.adopted, false)
        XCTAssertNil(flight.arrival?.place)
        XCTAssertEqual(settings.currentLocation?.city, "Irvine, CA")

        // And a traveler who lives beside the departure airport and never left: six hours past the
        // printed takeoff the flight stops sliding and ends.
        flight.replacePlanForTesting(try plan("SNA", "LHR", departs: Date().addingTimeInterval(-7 * 3600), hours: 10.5))
        flight.note(fix: FlightFix(latitude: home.latitude, longitude: home.longitude, altitude: 20,
                                   speed: 0, course: nil, time: Date()))
        XCTAssertNil(flight.plan)
        XCTAssertEqual(settings.currentLocation?.city, "Irvine, CA")
    }

    func testStillAtTheGateAfterThePrintedTakeoffHoldsTheFlight() throws {
        let flight = FlightMode.shared
        flight.replacePlanForTesting(try plan("JFK", "LHR", departs: Date().addingTimeInterval(-40 * 60), hours: 7))
        let kennedy = try place("JFK")
        flight.note(fix: FlightFix(latitude: kennedy.latitude, longitude: kennedy.longitude, altitude: 4,
                                   speed: 3, course: nil, time: Date()))
        let plan = try XCTUnwrap(flight.plan, "a fix at the origin is not a landing")
        XCTAssertGreaterThan(plan.takeoff, Date())
        XCTAssertEqual(flight.status, .upcoming)
    }

    // MARK: - Nothing typed (Abu, 2026-11-26: "do we need both airports?")

    private let irvine = Location(city: "Irvine, CA", latitude: 33.6846, longitude: -117.8265)

    /// One tap: the flight starts from where the phone last was and waits. The ground's list
    /// stands until a fix in the air gives it a course to follow.
    func testTurningOnNeedsNothingTyped() throws {
        let flight = FlightMode.shared
        Settings.shared.currentLocation = irvine
        flight.turnOn()
        var plan = try XCTUnwrap(flight.plan)
        XCTAssertTrue(plan.isWaiting)
        XCTAssertEqual(flight.status, .waiting)
        XCTAssertEqual(plan.origin?.code, "SNA", "the airport beside where the phone last was")
        XCTAssertNil(flight.currentTimeline(), "nothing to follow yet: the ground's own times stand")

        // Forty minutes on, a fix in the climb out over the desert.
        let fix = FlightFix(latitude: 35.2, longitude: -114.3, altitude: 10_400, speed: 235, course: 62,
                            time: Date().addingTimeInterval(40 * 60))
        flight.note(fix: fix)
        plan = try XCTUnwrap(flight.plan)
        XCTAssertFalse(plan.isWaiting)
        XCTAssertEqual(plan.anchor, fix)
        XCTAssertEqual(plan.origin?.code, "SNA")
        XCTAssertEqual(plan.everAloft, true)
        XCTAssertLessThan(plan.takeoff, fix.time)
        XCTAssertGreaterThan(plan.takeoff, fix.time.addingTimeInterval(-60 * 60), "360 km at a climb's speed is under an hour")
        let line = try XCTUnwrap(flight.currentTimeline())
        XCTAssertEqual(flight.status(at: fix.time.addingTimeInterval(60)), .inFlight)
        XCTAssertFalse(line.inFlight.isEmpty && line.events.isEmpty)
        // The route passes through the fix and carries on along its course.
        let later = try XCTUnwrap(plan.path.state(at: fix.time.addingTimeInterval(1800)))
        XCTAssertGreaterThan(later.coordinate.longitude, fix.longitude)
    }

    /// The phone's last place is where a flight starts only if the plane could have come from
    /// there: a place it was still at too recently for the distance is dropped.
    func testAnOriginThePlaneCouldNotHaveComeFromIsDropped() throws {
        let now = Date()
        let fix = FlightFix(latitude: 50, longitude: -30, altitude: 11_000, speed: 250, course: 80, time: now)
        // "At Santa Ana ten minutes ago" and "over the Atlantic now" cannot both be this flight.
        var stale = FlightPlan(origin: try place("SNA"), destination: nil, departure: now, arrival: nil, anchor: nil,
                               holdUntil: nil, detected: true, originSeenAt: now.addingTimeInterval(-600))
        FlightMode.takeFirstFix(fix, into: &stale)
        XCTAssertNil(stale.origin)
        XCTAssertEqual(stale.takeoff.timeIntervalSince(fix.time), -60, accuracy: 1)

        // Seen there nine hours ago: that is this flight, and it left no earlier than it was seen.
        var real = FlightPlan(origin: try place("JFK"), destination: nil, departure: now, arrival: nil, anchor: nil,
                              holdUntil: nil, detected: true, originSeenAt: now.addingTimeInterval(-9 * 3600))
        FlightMode.takeFirstFix(fix, into: &real)
        XCTAssertEqual(real.origin?.code, "JFK")
        XCTAssertLessThan(real.takeoff, fix.time.addingTimeInterval(-2 * 3600))
        XCTAssertGreaterThanOrEqual(real.takeoff, now.addingTimeInterval(-9 * 3600))
        XCTAssertEqual(real.anchor, fix)
    }

    /// While it waits, the origin follows the phone on the ground (the drive to the airport), a
    /// day with no fix in the air ends it without a word, and a flight once followed ends at the
    /// first fix on the ground.
    func testAWaitingFlightFollowsThePhoneAndDoesNotWaitForever() throws {
        let flight = FlightMode.shared
        let settings = Settings.shared
        settings.currentLocation = irvine
        flight.turnOn()
        // An hour's drive north, standing at Los Angeles International.
        let lax = try place("LAX")
        flight.note(fix: FlightFix(latitude: lax.latitude, longitude: lax.longitude, altitude: 30, speed: 1,
                                   course: nil, time: Date().addingTimeInterval(3600)))
        XCTAssertEqual(flight.plan?.origin?.code, "LAX")
        XCTAssertEqual(flight.status, .waiting)

        flight.refresh(now: Date().addingTimeInterval(25 * 3600))
        XCTAssertNil(flight.plan, "a day with no fix in the air: not taken, or long over")
        XCTAssertEqual(settings.flightAskSnoozedUntil, 0, "nothing was answered, so nothing is snoozed")

        // Followed, then lost for longer than the course can be trusted, then the ground.
        settings.currentLocation = irvine
        flight.turnOn()
        let fix = FlightFix(latitude: 40, longitude: -100, altitude: 11_000, speed: 240, course: 70,
                            time: Date().addingTimeInterval(2 * 3600))
        flight.note(fix: fix)
        XCTAssertEqual(flight.plan?.everAloft, true)
        flight.refresh(now: fix.time.addingTimeInterval(FlightPlan.openEndedHorizon + 60))
        let lost = try XCTUnwrap(flight.plan, "the fix is too old to follow, but the flight is not over")
        XCTAssertTrue(lost.isWaiting)
        let kennedy = try place("JFK")
        flight.note(fix: FlightFix(latitude: kennedy.latitude, longitude: kennedy.longitude, altitude: 5, speed: 4,
                                   course: nil, time: fix.time.addingTimeInterval(8 * 3600)))
        XCTAssertNil(flight.plan, "it has flown, and this is the ground")
    }

    // MARK: - At the airport (Abu, 2026-11-26: "Send notification if assumed u are on plane")

    func testOnlyATerminalCountsAsBeingAtAnAirport() throws {
        let lax = try place("LAX")
        XCTAssertEqual(FlightMode.airport(around: lax.coordinate, accuracy: 65, home: nil)?.code, "LAX")
        XCTAssertNil(FlightMode.airport(around: lax.coordinate, accuracy: 3_000, home: nil), "a fix that coarse could be the motorway")
        XCTAssertNil(FlightMode.airport(around: lax.coordinate, accuracy: 65,
                                        home: FlightCoordinate(latitude: lax.latitude + 0.02, longitude: lax.longitude)),
                     "the traveler lives beside it")
        let fiveKilometresOff = FlightGeometry.destination(from: lax.coordinate, bearing: 0, distance: 5_000)
        XCTAssertNil(FlightMode.airport(around: fiveKilometresOff, accuracy: 65, home: nil))
        XCTAssertNil(FlightMode.airport(around: FlightCoordinate(latitude: irvine.latitude, longitude: irvine.longitude),
                                        accuracy: 20, home: nil), "a city, not an airport")
    }

    func testSettlingAtAnAirportAsksOnceAndYesStartsFromIt() throws {
        let flight = FlightMode.shared
        let settings = Settings.shared
        let savedHome = settings.homeLocation
        defer { settings.homeLocation = savedHome }
        settings.homeLocation = irvine
        let heathrow = try place("LHR")
        flight.noteArrival(at: heathrow.coordinate, accuracy: 50, inline: true)
        XCTAssertEqual(flight.airportQuestion?.airport.code, "LHR")
        XCTAssertEqual(flight.offer, .airport(heathrow), "a card on the Adhan tab, not only a banner")
        XCTAssertNil(flight.plan, "asking is not turning on: never by itself at an airport")

        flight.turnOn()
        let plan = try XCTUnwrap(flight.plan)
        XCTAssertTrue(plan.isWaiting)
        XCTAssertEqual(plan.origin?.code, "LHR")
        XCTAssertNil(flight.airportQuestion)

        // A second settling in the same wait at the gate asks nothing more.
        flight.end(arrived: false)
        settings.flightAskSnoozedUntil = 0
        flight.noteArrival(at: heathrow.coordinate, accuracy: 50, inline: true)
        XCTAssertNil(flight.airportQuestion)
    }

    // MARK: - The airport's banner waits out a stay

    /// Heathrow with the traveler's home far from it, and no banner left behind for the simulator.
    private func atHeathrow(_ body: (FlightMode, FlightPlace) throws -> Void) throws {
        let settings = Settings.shared
        let savedHome = settings.homeLocation
        defer {
            settings.homeLocation = savedHome
            settings.cancelFlightSuggestion()
        }
        settings.homeLocation = irvine
        try body(FlightMode.shared, try place("LHR"))
    }

    /// Metres north of a place, near enough for a few kilometres.
    private nonisolated func north(of place: FlightPlace, by metres: Double) -> FlightCoordinate {
        FlightCoordinate(latitude: place.latitude + metres / 111_320, longitude: place.longitude)
    }

    /// Abu, 2026-12-12: "sometimes u give me a notification of me at an airport when im a couple
    /// miles away so only do that if ive been there for a while (u can keep the airport question
    /// on the screen...)". The card asks at once; the banner is set for half an hour after iOS
    /// said the phone settled there.
    func testTheAirportBannerWaitsOutAStay() throws {
        try atHeathrow { flight, heathrow in
            let settled = Date()
            flight.noteArrival(at: heathrow.coordinate, accuracy: 50, time: settled, settled: true, inline: true)
            XCTAssertNotNil(flight.airportQuestion, "the card asks at once")
            let due = try XCTUnwrap(flight.airportBannerDue)
            XCTAssertEqual(due.timeIntervalSince(settled), FlightMode.airportDwell, accuracy: 1)
            XCTAssertGreaterThanOrEqual(FlightMode.airportDwell, 20 * 60, "longer than a drop-off")
        }
    }

    /// A still fix with the app open raises the card and owes no banner, however sharp: it cannot
    /// tell a wait at the gate from a stop at the lights, and with the app closed nothing would
    /// say the phone had driven on. iOS reporting the stay then earns it, from when the card rose.
    func testAStillFixAloneOwesNoBanner() throws {
        try atHeathrow { flight, heathrow in
            let seen = Date().addingTimeInterval(-6 * 60)
            flight.noteArrival(at: heathrow.coordinate, accuracy: 10, time: seen, inline: true)
            XCTAssertEqual(flight.airportQuestion?.airport.code, "LHR")
            XCTAssertNil(flight.airportBannerDue)

            flight.noteArrival(at: north(of: heathrow, by: 300), accuracy: 800, time: Date(), settled: true, inline: true)
            let due = try XCTUnwrap(flight.airportBannerDue)
            XCTAssertEqual(due.timeIntervalSince(seen), FlightMode.airportDwell, accuracy: 1)
        }
    }

    /// A coarse visit near an airport raises the card (it only asks, on a screen already open)
    /// and owes no banner: its circle of doubt reaches past the terminals. A sharp fix at the
    /// terminal then earns it, counted from when the phone first settled.
    func testACoarseVisitNearAnAirportOwesNoBanner() throws {
        try atHeathrow { flight, heathrow in
            let airport = try XCTUnwrap(Airports.airport(code: "LHR"))
            let near = north(of: heathrow, by: 2_000)
            XCTAssertFalse(FlightMode.isSurely(at: airport, point: near, accuracy: 1_200))
            XCTAssertTrue(FlightMode.isSurely(at: airport, point: heathrow.coordinate, accuracy: 50))

            let settled = Date().addingTimeInterval(-10 * 60)
            flight.noteArrival(at: near, accuracy: 1_200, time: settled, settled: true, inline: true)
            XCTAssertEqual(flight.airportQuestion?.airport.code, "LHR")
            XCTAssertNil(flight.airportBannerDue, "perhaps the terminal, perhaps the motorway past it")

            flight.noteArrival(at: heathrow.coordinate, accuracy: 50, inline: true)
            let due = try XCTUnwrap(flight.airportBannerDue)
            XCTAssertEqual(due.timeIntervalSince(settled), FlightMode.airportDwell, accuracy: 1)
        }
    }

    /// A drop-off: the visit ends before the banner was due, so nothing is sent, and the wait at
    /// the gate for a real flight later the same day is asked about again.
    func testLeavingBeforeTheBannerTakesTheQuestionBack() throws {
        try atHeathrow { flight, heathrow in
            flight.noteArrival(at: heathrow.coordinate, accuracy: 50, settled: true, inline: true)
            XCTAssertNotNil(flight.airportBannerDue)
            flight.noteDeparture(from: heathrow.coordinate, time: Date().addingTimeInterval(8 * 60))
            XCTAssertNil(flight.airportQuestion)
            XCTAssertNil(flight.airportBannerDue)

            flight.noteArrival(at: heathrow.coordinate, accuracy: 50, settled: true, inline: true)
            XCTAssertNotNil(flight.airportQuestion, "back for the flight itself")
            XCTAssertNotNil(flight.airportBannerDue)
        }
    }

    /// Abu, 2026-12-24: "So the settings don't send u notifications or automatically turn it on but the
    /// sections are still there". With Automatic off the card asks at the airport and nothing is sent.
    func testWithAutomaticOffTheAirportAsksAndSendsNothing() throws {
        try atHeathrow { flight, heathrow in
            Settings.shared.flightAutomatic = false
            flight.noteArrival(at: heathrow.coordinate, accuracy: 50, settled: true, inline: true)
            XCTAssertEqual(flight.offer, .airport(heathrow), "the card is there")
            XCTAssertNil(flight.airportBannerDue, "and no banner behind it")
            XCTAssertNil(flight.plan)
        }
    }

    /// Turned off while a banner is still waiting out its stay: the banner is taken back, the card stays.
    func testTurningAutomaticOffTakesTheBannerBack() throws {
        try atHeathrow { flight, heathrow in
            flight.noteArrival(at: heathrow.coordinate, accuracy: 50, settled: true, inline: true)
            XCTAssertNotNil(flight.airportBannerDue)
            Settings.shared.flightAutomatic = false
            XCTAssertNil(flight.airportBannerDue)
            XCTAssertEqual(flight.offer, .airport(heathrow))
        }
    }

    /// The countdown the Adhan tab leads with in the air runs between the two prayers of the flight's own
    /// board, and there is none before the first of them or after the last.
    func testTheCountdownInTheAirRunsOnTheFlightsOwnTimes() throws {
        let now = Date()
        let timeline = try timeline(plan("LAX", "JFK", departs: now.addingTimeInterval(-2 * 60 * 60), hours: 5))
        let events = timeline.events
        XCTAssertGreaterThan(events.count, 1)
        for (current, next) in zip(events, events.dropFirst()) {
            let pair = try XCTUnwrap(FlightCountdown.pair(in: timeline, at: current.time))
            XCTAssertEqual(pair.current.time, current.time)
            XCTAssertEqual(pair.next.time, next.time)
        }
        XCTAssertNil(FlightCountdown.pair(in: timeline, at: events[0].time.addingTimeInterval(-1)))
        XCTAssertNil(FlightCountdown.pair(in: timeline, at: events[events.count - 1].time))
    }

    /// Driving on: a fix on the ground well clear of the airport takes the question with it. One
    /// still on the airport's roads does not.
    func testAGroundFixClearOfTheAirportTakesTheQuestionBack() throws {
        try atHeathrow { flight, heathrow in
            func driving(_ metres: Double) -> FlightFix {
                let point = north(of: heathrow, by: metres)
                return FlightFix(latitude: point.latitude, longitude: point.longitude, altitude: 30, speed: 20,
                                 course: nil, time: Date())
            }
            flight.noteArrival(at: heathrow.coordinate, accuracy: 50, settled: true, inline: true)
            flight.note(fix: driving(3_000), accuracy: 30)
            XCTAssertNotNil(flight.airportQuestion)
            XCTAssertNotNil(flight.airportBannerDue)
            flight.note(fix: driving(9_000), accuracy: 30)
            XCTAssertNil(flight.airportQuestion)
            XCTAssertNil(flight.airportBannerDue)
        }
    }

    /// Most fixes indoors carry no speed (Wi-Fi, cell towers). One of those at home, an hour's
    /// drive from the airport, is enough to say the phone is not at it any more.
    func testAPositionWithNoSpeedFarAwayTakesTheQuestionBack() throws {
        try atHeathrow { flight, heathrow in
            func position(_ coordinate: FlightCoordinate) -> CLLocation {
                CLLocation(coordinate: CLLocationCoordinate2D(latitude: coordinate.latitude, longitude: coordinate.longitude),
                           altitude: 0, horizontalAccuracy: 65, verticalAccuracy: -1, course: -1, speed: -1, timestamp: Date())
            }
            flight.noteArrival(at: heathrow.coordinate, accuracy: 50, settled: true, inline: true)
            flight.note(fix: position(north(of: heathrow, by: 1_000)))
            XCTAssertNotNil(flight.airportQuestion, "still there")
            flight.note(fix: position(north(of: heathrow, by: 40_000)))
            XCTAssertNil(flight.airportQuestion)
            XCTAssertNil(flight.airportBannerDue)
        }
    }

    /// Once the stay has been long enough for the banner, a visit ending keeps the card: a visit
    /// also ends when the plane leaves the ground, and the card is then all there is to ask with.
    func testAVisitEndingAfterTheStayKeepsTheQuestion() throws {
        try atHeathrow { flight, heathrow in
            flight.noteArrival(at: heathrow.coordinate, accuracy: 50, time: Date().addingTimeInterval(-40 * 60),
                               settled: true, inline: true)
            XCTAssertLessThan(try XCTUnwrap(flight.airportBannerDue), Date(), "stayed already: the banner goes at once")
            flight.noteDeparture(from: heathrow.coordinate)
            XCTAssertNotNil(flight.airportQuestion)
        }
    }

    // MARK: - Nothing has to be chosen

    /// Abu, 2026-12-12: "Doesn't work unless i put my arrival ... Add support for no airports at
    /// all." The page's button starts a flight with both ends, one, or neither.
    func testAFlightStartsWithNeitherAirport() throws {
        var draft = FlightDraft(existing: nil)
        XCTAssertNil(draft.origin)
        XCTAssertNil(draft.destination)
        XCTAssertTrue(draft.canStart)
        XCTAssertEqual(draft.plan(over: nil)?.isWaiting, true, "it starts as a flight that follows the GPS")

        // With somewhere to land and nowhere to leave from there is nothing to measure.
        draft.destination = try place("LHR")
        XCTAssertFalse(draft.canStart)
        draft.origin = try place("JFK")
        draft.estimateArrival()
        XCTAssertTrue(draft.canStart)
        XCTAssertEqual(draft.plan(over: nil)?.destination?.code, "LHR")

        let flight = FlightMode.shared
        let settings = Settings.shared
        settings.currentLocation = nil
        flight.turnOn()
        var plan = try XCTUnwrap(flight.plan)
        XCTAssertTrue(plan.isWaiting)
        XCTAssertNil(plan.origin, "no airport, and no place either: the first fix in the air is all it needs")
        XCTAssertEqual(flight.status, .waiting)

        // The first fix in the air makes the board, with nothing ever chosen.
        flight.note(fix: FlightFix(latitude: 40, longitude: -30, altitude: 11_000, speed: 240, course: 70, time: Date()))
        plan = try XCTUnwrap(flight.plan)
        XCTAssertFalse(plan.isWaiting)
        XCTAssertNotNil(plan.anchor)
        XCTAssertNotNil(flight.currentTimeline())
        XCTAssertEqual(flight.status, .inFlight)
        flight.end(arrived: false)

        // Turned on again while that fix is fresh, the flight follows it at once. (Where it left
        // from is then checked against the clock, `takeFirstFix`: this simulator stood on the
        // ground seconds ago, so no origin survives over the Atlantic.)
        flight.turnOn(from: try place("LAX"))
        plan = try XCTUnwrap(flight.plan)
        XCTAssertFalse(plan.isWaiting)
        XCTAssertNotNil(plan.anchor)

        // On the ground: the card's own choice of where it leaves from wins over where the phone
        // last was, and left alone it is the airport beside that.
        flight.replacePlanForTesting(nil)
        settings.currentLocation = irvine
        flight.turnOn(from: try place("LAX"))
        XCTAssertEqual(flight.plan?.origin?.code, "LAX")
        XCTAssertEqual(flight.plan?.isWaiting, true)
        flight.end(arrived: false)
        flight.turnOn()
        XCTAssertEqual(flight.plan?.origin?.code, "SNA")
    }

    /// Turned on with no fix to follow, Flight Mode goes looking for one itself, and says so until
    /// one arrives.
    func testWaitingGoesLookingForTheGPS() throws {
        let status = CLLocationManager().authorizationStatus
        try XCTSkipUnless(status == .authorizedAlways || status == .authorizedWhenInUse, "needs location access on this simulator")
        let flight = FlightMode.shared
        flight.turnOn(from: try place("SNA"))
        XCTAssertNotNil(flight.searchingSince)
        XCTAssertEqual(FlightFormat.waitingStatus(for: try XCTUnwrap(flight.plan), lookingFor: 10),
                       FlightFormat.waitingStatus(for: try XCTUnwrap(flight.plan)))
        XCTAssertNotEqual(FlightFormat.waitingStatus(for: try XCTUnwrap(flight.plan), lookingFor: 90),
                          FlightFormat.waitingStatus(for: try XCTUnwrap(flight.plan)))
        // On the ground the phone still knows where it is without the GPS: that is a wait for
        // takeoff, and the page does not call it a search.
        XCTAssertGreaterThan(flight.lookingForGPS(at: Date().addingTimeInterval(300)), 290)
        // A search that long is cut short by the lock, so the screen is held for it: not for a
        // search of seconds, and not for the whole flight.
        XCTAssertFalse(flight.keepsScreenOn(at: Date().addingTimeInterval(5)))
        XCTAssertTrue(flight.keepsScreenOn(at: Date().addingTimeInterval(300)))
        XCTAssertFalse(flight.keepsScreenOn(at: Date().addingTimeInterval(20 * 60)))
        flight.note(fix: CLLocation(coordinate: CLLocationCoordinate2D(latitude: 33.6757, longitude: -117.8678),
                                    altitude: 0, horizontalAccuracy: 65, verticalAccuracy: -1, course: -1, speed: -1,
                                    timestamp: Date().addingTimeInterval(60)))
        XCTAssertLessThan(flight.lookingForGPS(at: Date().addingTimeInterval(70)), 15)
        XCTAssertNotNil(flight.searchingSince, "the GPS itself is still being asked")

        flight.note(fix: FlightFix(latitude: 33.6757, longitude: -117.8678, altitude: 15, speed: 0, course: nil, time: Date()), accuracy: 20)
        XCTAssertNil(flight.searchingSince, "found")
        XCTAssertEqual(flight.lookingForGPS(), 0)
    }

    // MARK: - What a real flight taught it (Abu, 2026-12-21)

    /// A fix on the ground at a place, some minutes ago.
    private func seen(at place: FlightPlace, minutesAgo: Double, speed: Double = 0) -> FlightFix {
        FlightFix(latitude: place.latitude, longitude: place.longitude, altitude: 20, speed: speed, course: nil,
                  time: Date().addingTimeInterval(-minutesAgo * 60))
    }

    /// A position with no speed, as Wi-Fi and cell towers give one.
    private func note(_ point: FlightCoordinate, at time: Date, hasSignal: Bool = true) {
        FlightMode.shared.note(position: point, accuracy: 65, time: time, hasSignal: hasSignal)
    }

    /// "If I was at an airport last I touched the app and then I'm flying and I turn on flight mode
    /// manually u should be able to guess/assume that the last place I was at was my departure
    /// airport." The last word before takeoff is often from beyond the runway's end.
    func testTheAirportThePhoneWasLastAtIsWhereItLeftFrom() throws {
        let flight = FlightMode.shared
        let settings = Settings.shared
        settings.currentLocation = irvine
        let lax = try place("LAX")
        flight.note(fix: seen(at: lax, minutesAgo: 170), accuracy: 20)
        let offTheRunway = FlightGeometry.destination(from: lax.coordinate, bearing: 265, distance: 6_500)
        flight.note(fix: FlightFix(latitude: offTheRunway.latitude, longitude: offTheRunway.longitude, altitude: 30, speed: 5,
                                   course: nil, time: Date().addingTimeInterval(-150 * 60)), accuracy: 1_500)
        let ground = try XCTUnwrap(flight.lastGround())
        XCTAssertEqual(ground.place.code, "LAX")
        XCTAssertTrue(ground.atAirport)

        flight.turnOn()
        XCTAssertEqual(flight.plan?.origin?.code, "LAX")
        // And the plane found over Texas left there about when the distance says.
        flight.note(fix: FlightFix(latitude: 33.5, longitude: -98, altitude: 11_000, speed: 245, course: 85, time: Date()))
        let plan = try XCTUnwrap(flight.plan)
        XCTAssertEqual(plan.origin?.code, "LAX")
        let hours = Date().timeIntervalSince(plan.takeoff) / 3600
        XCTAssertGreaterThan(hours, 1.7)
        XCTAssertLessThan(hours, 2.6)
    }

    /// The same when it turned itself on: the origin is known without a word typed.
    func testStartingItselfKnowsTheAirportItLeft() throws {
        let flight = FlightMode.shared
        Settings.shared.currentLocation = irvine
        flight.note(fix: seen(at: try place("LAX"), minutesAgo: 150), accuracy: 20)
        flight.note(fix: FlightFix(latitude: 33.5, longitude: -98, altitude: 11_000, speed: 245, course: 85, time: Date()))
        XCTAssertEqual(flight.plan?.origin?.code, "LAX")
        XCTAssertEqual(flight.plan?.startedItself, true)
    }

    /// "it said boarding in ten minutes I'm like dawg Im obviously flying": last heard of at an
    /// airport two hours ago, and choosing where it lands must not make it a flight still to leave.
    func testChoosingADestinationInTheAirIsNotADepartureStillToCome() throws {
        let flight = FlightMode.shared
        Settings.shared.currentLocation = irvine
        let lax = try place("LAX")
        var waiting = FlightPlan(origin: lax, destination: nil, departure: Date(), arrival: nil, anchor: nil, holdUntil: nil,
                                 detected: true, originSeenAt: Date().addingTimeInterval(-2 * 3600), waitingSince: Date())
        waiting.destination = try place("JFK")
        waiting.leftInTheAir(around: Date().addingTimeInterval(-95 * 60), now: Date())
        waiting = waiting.withFreshEstimate()
        XCTAssertLessThan(waiting.takeoff, Date())
        XCTAssertGreaterThan(waiting.landing, Date().addingTimeInterval(2 * 3600))
        flight.replacePlanForTesting(waiting)
        XCTAssertEqual(flight.status, .inFlight)

        // A guess so old that the flight would be over is brought forward: nobody aboard has landed.
        var stale = waiting
        stale.arrival = nil
        stale.leftInTheAir(around: Date().addingTimeInterval(-12 * 3600), now: Date())
        stale = stale.withFreshEstimate()
        XCTAssertGreaterThan(stale.landing, Date().addingTimeInterval(15 * 60))

        // The form says the same: opened over the ocean, it starts in the air.
        var draft = FlightDraft(existing: nil, takeoffGuess: Date().addingTimeInterval(-95 * 60))
        XCTAssertTrue(draft.isFlying)
        draft.origin = lax
        draft.destination = try place("JFK")
        draft.estimateArrival()
        let saved = try XCTUnwrap(draft.plan(over: nil))
        XCTAssertLessThan(saved.takeoff, Date())
        XCTAssertGreaterThan(saved.landing, Date())
    }

    /// On the ground nobody knows when it leaves, so the form asks instead of the app guessing.
    func testChoosingADestinationOnTheGroundAsksForTheTime() throws {
        let flight = FlightMode.shared
        Settings.shared.currentLocation = irvine
        flight.note(fix: seen(at: try place("LAX"), minutesAgo: 1), accuracy: 20)
        flight.turnOn()
        XCTAssertNil(flight.takeoffGuess())
        XCTAssertFalse(flight.choose(destination: try place("JFK")))
        XCTAssertNil(flight.plan?.destination)
        XCTAssertFalse(FlightDraft(existing: nil, takeoffGuess: flight.takeoffGuess()).isFlying)
    }

    /// "But what happens if always on isn't on": the phone was last heard of at home hours ago, never at
    /// an airport, and nothing answers now. Setting up a flight then is not setting up one still to leave.
    func testLastSeenAtHomeWithNoSignalIsStillInTheAir() throws {
        let flight = FlightMode.shared
        Settings.shared.currentLocation = irvine
        // Mission Viejo: a drive from every airport.
        let home = FlightCoordinate(latitude: 33.5965, longitude: -117.6590)
        defer { flight.setOutOfReachForTesting(nil) }

        flight.note(fix: FlightFix(latitude: home.latitude, longitude: home.longitude, altitude: 30, speed: 0, course: nil,
                                   time: Date().addingTimeInterval(-5 * 3600)), accuracy: 20)
        flight.setOutOfReachForTesting(true)
        // Nothing asks or turns itself on for it: no signal at home looks the same.
        XCTAssertFalse(flight.seemsAirborne())
        XCTAssertNil(flight.offer)
        // Whoever is setting a flight up is told apart from somebody still to leave.
        let guess = try XCTUnwrap(flight.takeoffGuess())
        XCTAssertLessThanOrEqual(guess, Date().addingTimeInterval(-29 * 60))
        XCTAssertGreaterThan(guess, Date().addingTimeInterval(-5 * 3600))
        XCTAssertTrue(FlightDraft(existing: nil, takeoffGuess: guess).isFlying)
        flight.turnOn()
        XCTAssertTrue(flight.choose(destination: try place("JFK")))
        XCTAssertEqual(flight.status, .inFlight)
        XCTAssertGreaterThan(try XCTUnwrap(flight.plan?.landing), Date())
        // And the prayers of the flight are there to be announced, with no fix at all.
        XCTAssertNotNil(flight.currentTimeline())

        // With a signal, or seen minutes ago, it has not left.
        flight.setOutOfReachForTesting(false)
        flight.replacePlanForTesting(nil)
        flight.note(fix: FlightFix(latitude: home.latitude, longitude: home.longitude, altitude: 30, speed: 0, course: nil,
                                   time: Date().addingTimeInterval(-5 * 3600)), accuracy: 20)
        XCTAssertNil(flight.takeoffGuess())
        flight.setOutOfReachForTesting(true)
        flight.note(fix: FlightFix(latitude: home.latitude, longitude: home.longitude, altitude: 30, speed: 0, course: nil,
                                   time: Date().addingTimeInterval(-20 * 60)), accuracy: 20)
        XCTAssertNil(flight.takeoffGuess())
    }

    /// The full-screen globe always has a plane to draw: past the landing time, and before the takeoff,
    /// it had none, and an empty screen has no X to close it with.
    func testTheGlobeHasAPlaneToDrawAtAnyMoment() throws {
        let plan = FlightPlan(origin: try place("LAX"), destination: try place("JFK"), departure: Date().addingTimeInterval(-6 * 3600),
                              arrival: Date().addingTimeInterval(-5 * 60), anchor: nil, holdUntil: nil, detected: true)
        let timeline = try XCTUnwrap(FlightTimeline.build(plan: plan, settings: Settings.shared))
        XCTAssertNil(timeline.reading(at: Date()), "past the landing time")
        for moment in [Date(), timeline.landing.addingTimeInterval(3600), timeline.takeoff.addingTimeInterval(-3600)] {
            XCTAssertNotNil(timeline.reading(at: timeline.lastMomentAloft(at: moment)))
        }
        let middle = timeline.takeoff.addingTimeInterval(3600)
        XCTAssertEqual(timeline.lastMomentAloft(at: middle), middle)
    }

    /// A home four kilometres from the runway is a home: losing the signal there asks about no flight.
    func testAHomeBesideTheAirportIsNotTheAirport() throws {
        let flight = FlightMode.shared
        let settings = Settings.shared
        let before = settings.homeLocation
        defer {
            settings.homeLocation = before
            flight.setOutOfReachForTesting(nil)
        }
        let sna = try place("SNA")
        let home = FlightGeometry.destination(from: sna.coordinate, bearing: 70, distance: 3_500)
        settings.currentLocation = irvine
        settings.homeLocation = Location(city: "Irvine, CA", latitude: home.latitude, longitude: home.longitude)
        flight.setOutOfReachForTesting(true)

        flight.note(fix: FlightFix(latitude: home.latitude, longitude: home.longitude, altitude: 20, speed: 0, course: nil,
                                   time: Date().addingTimeInterval(-40 * 60)), accuracy: 20)
        XCTAssertEqual(flight.lastGround()?.place.code, "SNA", "still the likeliest airport to leave from")
        XCTAssertEqual(flight.lastGround()?.atAirport, false)
        XCTAssertFalse(flight.seemsAirborne())

        // At the terminal, the same silence says something.
        flight.note(fix: seen(at: sna, minutesAgo: 30), accuracy: 20)
        XCTAssertEqual(flight.lastGround()?.atAirport, true)
        XCTAssertTrue(flight.seemsAirborne())
    }

    /// "I should be able to put a departure airport without putting arrival I've told u this before."
    func testADepartureAirportAloneIsEnough() throws {
        var draft = FlightDraft(existing: nil)
        draft.origin = try place("ORD")
        draft.originIsTheirs = true
        XCTAssertNil(draft.problem)
        XCTAssertTrue(draft.canSave)
        let plan = try XCTUnwrap(draft.plan(over: nil))
        XCTAssertEqual(plan.origin?.code, "ORD")
        XCTAssertNil(plan.destination)
        XCTAssertTrue(plan.isWaiting)

        // Chosen, it stands: neither the drive there nor a fix elsewhere on the ground moves it.
        let flight = FlightMode.shared
        Settings.shared.currentLocation = irvine
        flight.replacePlanForTesting(plan)
        flight.note(fix: seen(at: try place("LAX"), minutesAgo: 0), accuracy: 20)
        XCTAssertEqual(flight.plan?.origin?.code, "ORD")

        // On a flight already followed, the airport alone moves the takeoff and nothing else.
        flight.replacePlanForTesting(nil)
        flight.note(fix: FlightFix(latitude: 40.5, longitude: -100, altitude: 11_000, speed: 240, course: 85, time: Date()))
        flight.choose(origin: try place("LAX"))
        let near = try XCTUnwrap(flight.plan?.takeoff)
        flight.choose(origin: try place("HNL"))
        let far = try XCTUnwrap(flight.plan?.takeoff)
        XCTAssertLessThan(far, near.addingTimeInterval(-3 * 3600), "farther away, so it left sooner")
        XCTAssertNil(flight.plan?.destination)
        XCTAssertEqual(flight.status, .inFlight)
    }

    /// "if I give u a departure airport and an arrival airport and the time I got there update the
    /// arrival time." An arrival nobody typed follows the airports and the departure; a typed one
    /// stands.
    func testTheArrivalFollowsWhatItWasWorkedOutFrom() throws {
        let flight = FlightMode.shared
        let departs = Date().addingTimeInterval(2 * 3600)
        var draft = FlightDraft(existing: nil)
        draft.origin = try place("LAX")
        draft.destination = try place("JFK")
        draft.departure = departs
        draft.departureIsTheirs = true
        draft.estimateArrival()
        let first = try XCTUnwrap(draft.plan(over: nil)).withFreshEstimate()
        XCTAssertEqual(first.arrivalIsEstimate, true)
        let hours = try XCTUnwrap(first.arrival).timeIntervalSince(departs) / 3600
        XCTAssertGreaterThan(hours, 4.5)
        XCTAssertLessThan(hours, 6)

        // Another destination on the live flight: the arrival goes with it.
        flight.replacePlanForTesting(first)
        XCTAssertTrue(flight.choose(destination: try place("LHR")))
        let longer = try XCTUnwrap(flight.plan?.arrival)
        XCTAssertGreaterThan(longer, try XCTUnwrap(first.arrival).addingTimeInterval(3 * 3600))

        // An hour later in the form: an hour later at the other end.
        var later = FlightDraft(existing: first)
        later.departure = departs.addingTimeInterval(3600)
        later.estimateArrival()
        XCTAssertEqual(later.arrival.timeIntervalSince(try XCTUnwrap(first.arrival)), 3600, accuracy: 90)

        // Typed off a ticket, it stands.
        var typed = try plan("LAX", "JFK", departs: departs, hours: 5.5)
        let ticket = typed.arrival
        typed = typed.withFreshEstimate()
        XCTAssertEqual(typed.arrival, ticket)
        XCTAssertNil(typed.arrivalIsEstimate)
    }

    /// A flight typed for this evening, and a fix on its own way this morning: the time was typed
    /// wrong, and the plane is where the GPS says.
    func testAMistypedDepartureGivesWayToThePlane() throws {
        let flight = FlightMode.shared
        flight.replacePlanForTesting(try plan("LAX", "JFK", departs: Date().addingTimeInterval(9 * 3600), hours: 5.3))
        XCTAssertEqual(flight.status, .upcoming)
        flight.note(fix: FlightFix(latitude: 38.8, longitude: -98, altitude: 11_200, speed: 245, course: 72, time: Date()))
        XCTAssertEqual(flight.status, .inFlight)
        XCTAssertLessThan(try XCTUnwrap(flight.plan?.takeoff), Date().addingTimeInterval(-3600))

        // Going the other way it is some other flight, and the one typed for later stands.
        flight.replacePlanForTesting(try plan("LAX", "JFK", departs: Date().addingTimeInterval(9 * 3600), hours: 5.3))
        flight.note(fix: FlightFix(latitude: 38.8, longitude: -98, altitude: 11_200, speed: 245, course: 255, time: Date()))
        XCTAssertEqual(flight.status, .upcoming)
        XCTAssertNil(flight.plan?.anchor)
    }

    /// "Have an option to pause flight mode rather than end it so there's pause and end."
    func testPausedItKeepsTheFlightAndChangesNothing() throws {
        let flight = FlightMode.shared
        flight.replacePlanForTesting(try plan("JFK", "LHR", departs: Date().addingTimeInterval(-3 * 3600), hours: 7))
        XCTAssertNotNil(flight.currentTimeline())
        let before = try XCTUnwrap(flight.plan)

        flight.pause()
        XCTAssertEqual(flight.status, .paused)
        XCTAssertNil(flight.currentTimeline(), "the ground's own times stand")
        XCTAssertNil(flight.offer, "paused is an answer: nothing asks")
        XCTAssertEqual(flight.plan?.origin?.code, "JFK")
        flight.note(fix: FlightFix(latitude: 51, longitude: -30, altitude: 11_000, speed: 245, course: 80, time: Date()))
        XCTAssertEqual(flight.status, .paused, "a fix in the air does not resume it")
        XCTAssertNil(flight.plan?.anchor)

        flight.resume()
        XCTAssertEqual(flight.status, .inFlight)
        XCTAssertNotNil(flight.plan?.anchor, "it carries on from the newest fix")
        XCTAssertEqual(flight.plan?.arrival, before.arrival)
        XCTAssertNotNil(flight.currentTimeline())
        XCTAssertNil(FlightMode.shared.plan?.pausedAt)
    }

    /// "Should be able to tell when I land too." Off the plane the phone is on Wi-Fi and towers,
    /// which give a position and no speed. Two from one place, a minute apart, are a landing; one
    /// is not, and neither is a cabin's Wi-Fi with no mobile signal over the ocean.
    func testLandingIsHeardFromTowersAndWiFi() throws {
        let flight = FlightMode.shared
        let heathrow = try place("LHR")
        let now = Date()
        func fly() throws {
            var typed = try plan("JFK", "LHR", departs: now.addingTimeInterval(-7 * 3600), hours: 7.3)
            typed.anchor = FlightFix(latitude: 51.8, longitude: -3, altitude: 7_000, speed: 210, course: 100,
                                     time: now.addingTimeInterval(-25 * 60))
            typed.everAloft = true
            flight.replacePlanForTesting(typed)
        }
        try fly()
        note(heathrow.coordinate, at: now)
        XCTAssertNotNil(flight.plan, "one position is not enough")
        note(heathrow.coordinate, at: now.addingTimeInterval(20))
        XCTAssertNotNil(flight.plan, "nor two in the same breath")
        note(heathrow.coordinate, at: now.addingTimeInterval(80))
        XCTAssertNil(flight.plan)
        XCTAssertEqual(flight.arrival?.place?.code, "LHR")

        // Mid-ocean, the router's last address twice over: no signal, nowhere near the landing.
        try fly()
        let shannon = FlightCoordinate(latitude: 52.7, longitude: -8.92)
        note(shannon, at: now, hasSignal: false)
        note(shannon, at: now.addingTimeInterval(120), hasSignal: false)
        XCTAssertNotNil(flight.plan)

        // Moving, the second position is kilometres on: still flying.
        try fly()
        note(FlightGeometry.destination(from: heathrow.coordinate, bearing: 270, distance: 40_000), at: now)
        note(FlightGeometry.destination(from: heathrow.coordinate, bearing: 270, distance: 25_000), at: now.addingTimeInterval(90))
        XCTAssertNotNil(flight.plan)
    }

    // MARK: How it starts, how it ends, and coming on in the middle (Abu, 2026-12-22)

    /// JFK to London, down to the last half hour, last seen by the GPS a few minutes ago.
    private func nearlyThere(landsIn minutes: Double = 20, seen ago: Double = 5) throws -> FlightPlan {
        let lands = Date().addingTimeInterval(minutes * 60 + FlightPlan.taxiIn)
        var typed = try plan("JFK", "LHR", departs: lands.addingTimeInterval(-7.3 * 3600), hours: 7.3)
        typed.anchor = FlightFix(latitude: 51.8, longitude: -3, altitude: 7_000, speed: 140, course: 100,
                                 time: Date().addingTimeInterval(-ago * 60))
        typed.everAloft = true
        return typed
    }

    /// The fix that ends a flight is a phone standing still at an airport, which is also what asks
    /// "Flying Today?". Just landed, it is not a departure.
    func testHavingJustLandedIsNotFlyingToday() throws {
        let flight = FlightMode.shared
        let savedHome = Settings.shared.homeLocation
        defer { Settings.shared.homeLocation = savedHome }
        Settings.shared.homeLocation = irvine
        let heathrow = try place("LHR")
        flight.replacePlanForTesting(try nearlyThere())
        flight.note(fix: seen(at: heathrow, minutesAgo: 0), accuracy: 20)
        XCTAssertEqual(flight.arrival?.place?.code, "LHR")
        flight.noteArrival(at: heathrow.coordinate, accuracy: 20, inline: true)
        XCTAssertNil(flight.airportQuestion)
        XCTAssertNil(flight.offer)
        flight.noteArrival(at: heathrow.coordinate, accuracy: 50, settled: true, inline: true)
        XCTAssertNil(flight.airportBannerDue, "and no banner for the walk to the bags")

        // Still in airplane mode at the bags: quiet, and not in the air.
        flight.replacePlanForTesting(try nearlyThere(landsIn: -20, seen: 45))
        flight.note(fix: seen(at: heathrow, minutesAgo: 25), accuracy: 20)
        flight.setOutOfReachForTesting(true)
        defer { flight.setOutOfReachForTesting(nil) }
        flight.refresh()
        XCTAssertNil(flight.offer)
    }

    /// Two hours after landing and still at the airport is a connection, whatever was asked at the
    /// first airport this morning.
    func testAConnectionIsAskedAbout() throws {
        let flight = FlightMode.shared
        let savedHome = Settings.shared.homeLocation
        defer { Settings.shared.homeLocation = savedHome }
        Settings.shared.homeLocation = irvine
        let heathrow = try place("LHR")
        flight.replacePlanForTesting(try nearlyThere(landsIn: -115, seen: 140))
        UserDefaults.standard.set(Date().addingTimeInterval(-10 * 3600).timeIntervalSince1970, forKey: "flightLastAirportQuestionAt")
        flight.note(fix: seen(at: heathrow, minutesAgo: 120), accuracy: 20)
        XCTAssertNil(flight.plan)
        flight.noteArrival(at: heathrow.coordinate, accuracy: 20, inline: true)
        XCTAssertEqual(flight.airportQuestion?.airport.code, "LHR")
    }

    /// Set up and not taken: at home the phone is on Wi-Fi, which says where it is with no speed. That
    /// is still the phone's own word, and prayer times must not become the other city's.
    func testAFlightNotTakenIsBelievedFromWiFiToo() throws {
        let flight = FlightMode.shared
        let settings = Settings.shared
        settings.currentLocation = irvine
        flight.replacePlanForTesting(try plan("LAX", "LHR", departs: Date().addingTimeInterval(-12 * 3600), hours: 11))
        note(FlightCoordinate(latitude: irvine.latitude, longitude: irvine.longitude), at: Date())
        flight.end(arrived: true)
        XCTAssertNotNil(flight.arrival, "answered at once: nothing to wait for")
        XCTAssertEqual(flight.arrival?.adopted, false)
        XCTAssertNil(flight.arrival?.place)
        XCTAssertEqual(settings.currentLocation?.city, "Irvine, CA")
    }

    /// Taken on trust until the phone speaks, and then what the phone says.
    func testALandingTakenOnTrustIsPutRight() throws {
        let flight = FlightMode.shared
        let heathrow = try place("LHR")
        flight.arrival = FlightMode.Arrival(place: heathrow, adopted: true, at: Date())
        note(heathrow.coordinate, at: Date())
        XCTAssertEqual(flight.arrival?.adopted, false)
        XCTAssertEqual(flight.arrival?.place?.code, "LHR")

        flight.replacePlanForTesting(nil)
        flight.arrival = FlightMode.Arrival(place: heathrow, adopted: true, at: Date())
        note(FlightCoordinate(latitude: irvine.latitude, longitude: irvine.longitude), at: Date())
        XCTAssertNil(flight.arrival?.place)
    }

    /// Ended at the gate is not "no" to the flight: in the air it comes on by itself, and asks.
    func testEndedOnTheGroundItStillComesOnInTheAir() throws {
        let flight = FlightMode.shared
        Settings.shared.currentLocation = irvine
        flight.note(fix: seen(at: try place("LAX"), minutesAgo: 90), accuracy: 20)
        flight.turnOn()
        flight.end(arrived: false)
        XCTAssertNil(flight.plan)
        flight.note(fix: FlightFix(latitude: 35.2, longitude: -112, altitude: 11_000, speed: 245, course: 70, time: Date()))
        XCTAssertEqual(flight.plan?.startedItself, true)
        XCTAssertEqual(flight.plan?.origin?.code, "LAX")
    }

    /// Turned on at the gate and never found in the air (an aisle seat, a phone in a bag): on the
    /// ground at the other end the flight is over, however short it was and whoever chose the airport.
    func testAFlightNobodySawIsOverWhereItLands() throws {
        let flight = FlightMode.shared
        Settings.shared.currentLocation = irvine
        let lax = try place("LAX")
        for (code, hours, chosen) in [("LAS", 2.0, false), ("JFK", 7, false), ("JFK", 7, true), ("LAS", 4, true)] {
            let label = "\(code) after \(hours) h, chosen: \(chosen)"
            flight.replacePlanForTesting(nil)
            flight.note(fix: seen(at: lax, minutesAgo: hours * 60), accuracy: 20)
            flight.turnOn(from: chosen ? lax : nil)
            XCTAssertEqual(flight.status, .waiting, label)
            note(try place(code).coordinate, at: Date())
            XCTAssertNil(flight.plan, label)
            XCTAssertEqual(flight.arrival?.place?.code, code, label)
        }

        // With no mobile signal it may be a cabin's Wi-Fi answering with somewhere else: twice, then.
        flight.replacePlanForTesting(nil)
        flight.note(fix: seen(at: lax, minutesAgo: 7 * 60), accuracy: 20)
        flight.turnOn()
        note(try place("JFK").coordinate, at: Date().addingTimeInterval(-90), hasSignal: false)
        XCTAssertEqual(flight.status, .waiting)
        note(try place("JFK").coordinate, at: Date(), hasSignal: false)
        XCTAssertNil(flight.plan)

        // The fast train to the airport is not a flight.
        flight.replacePlanForTesting(nil)
        let lyon = FlightCoordinate(latitude: 45.7603, longitude: 4.8590)
        flight.note(fix: FlightFix(latitude: lyon.latitude, longitude: lyon.longitude, altitude: 170, speed: 0, course: nil,
                                   time: Date().addingTimeInterval(-2 * 3600)), accuracy: 20)
        flight.turnOn()
        note(try place("CDG").coordinate, at: Date())
        XCTAssertEqual(flight.status, .waiting)
        XCTAssertEqual(flight.plan?.origin?.code, "CDG")

        // The drive to the airport is not a flight, and neither is a long one to a far airport.
        flight.replacePlanForTesting(nil)
        flight.note(fix: FlightFix(latitude: irvine.latitude, longitude: irvine.longitude, altitude: 20, speed: 0, course: nil,
                                   time: Date().addingTimeInterval(-3 * 3600)), accuracy: 20)
        flight.turnOn()
        note(try place("SAN").coordinate, at: Date())
        XCTAssertEqual(flight.status, .waiting)
        XCTAssertEqual(flight.plan?.origin?.code, "SAN")
    }

    /// A date typed a day late, and the phone already there.
    func testAMistypedDateIsOverOnceThePhoneIsThere() throws {
        let flight = FlightMode.shared
        flight.replacePlanForTesting(try plan("LAX", "JFK", departs: Date().addingTimeInterval(18 * 3600), hours: 5.3))
        flight.note(fix: seen(at: try place("LAX"), minutesAgo: 7 * 60), accuracy: 20)
        XCTAssertEqual(flight.status, .upcoming)
        note(try place("JFK").coordinate, at: Date())
        XCTAssertNil(flight.plan)
        XCTAssertEqual(flight.arrival?.place?.code, "JFK")
    }

    /// The airline said it is late, so the traveler is still at home, an hour's drive from the gate.
    /// That is a delay: the flight slides, and is not thrown away or called landed.
    func testLateAndStillAtHomeIsADelay() throws {
        let flight = FlightMode.shared
        let home = FlightFix(latitude: irvine.latitude, longitude: irvine.longitude, altitude: 20, speed: 0, course: nil, time: Date())
        for destination in ["JFK", "SAN"] {
            flight.replacePlanForTesting(try plan("LAX", destination, departs: Date().addingTimeInterval(-50 * 60), hours: 5.3))
            flight.note(fix: home, accuracy: 20)
            XCTAssertEqual(flight.plan?.destination?.code, destination)
            XCTAssertEqual(flight.status, .upcoming, destination)
            XCTAssertNil(flight.arrival)
        }
    }

    /// One rough reading, or one from cruising height, does not land a plane and throw its flight away.
    func testOneRoughReadingDoesNotLandThePlane() throws {
        let flight = FlightMode.shared
        flight.replacePlanForTesting(try nearlyThere(landsIn: 180))
        flight.note(fix: FlightFix(latitude: 52, longitude: -30, altitude: nil, speed: 0, course: nil, time: Date()), accuracy: 1_400)
        XCTAssertEqual(flight.plan?.destination?.code, "LHR", "rough")
        flight.note(fix: FlightFix(latitude: 52, longitude: -30, altitude: 11_000, speed: 2, course: nil, time: Date()), accuracy: 30)
        XCTAssertEqual(flight.plan?.destination?.code, "LHR", "standing still at 11 km")
    }

    /// Circling London twenty-five minutes after the ticket said it would be down.
    func testAPlaneStillInTheAirHasNotLanded() throws {
        let flight = FlightMode.shared
        var late = try nearlyThere(landsIn: -25)
        late.anchor = nil
        flight.replacePlanForTesting(late)
        let west = FlightGeometry.destination(from: try place("LHR").coordinate, bearing: 260, distance: 70_000)
        flight.note(fix: FlightFix(latitude: west.latitude, longitude: west.longitude, altitude: 3_600, speed: 125, course: 200, time: Date()))
        flight.refresh()
        XCTAssertEqual(flight.plan?.destination?.code, "LHR")
        XCTAssertGreaterThan(try XCTUnwrap(flight.plan?.landing), Date())
    }

    /// The clock ended it, and the plane was late: the next fix in the air carries the same flight on,
    /// with where it lands, and does not ask about a new one.
    func testAFlightTheClockEndedTooSoonCarriesOn() throws {
        let flight = FlightMode.shared
        Settings.shared.flightAutomatic = false
        var late = try nearlyThere(landsIn: -25)
        late.anchor = nil
        flight.replacePlanForTesting(late)
        flight.refresh()
        XCTAssertNil(flight.plan)
        let west = FlightGeometry.destination(from: try place("LHR").coordinate, bearing: 260, distance: 200_000)
        flight.note(fix: FlightFix(latitude: west.latitude, longitude: west.longitude, altitude: 9_000, speed: 220, course: 85, time: Date()))
        XCTAssertEqual(flight.plan?.destination?.code, "LHR")
        XCTAssertEqual(flight.plan?.origin?.code, "JFK")
        XCTAssertNil(flight.plan?.startedItself)
        XCTAssertNil(flight.arrival, "not landed after all")

        // The next plane out, over the North Sea and heading away, is another flight.
        flight.replacePlanForTesting(late)
        flight.refresh()
        let east = FlightGeometry.destination(from: try place("LHR").coordinate, bearing: 80, distance: 200_000)
        flight.note(fix: FlightFix(latitude: east.latitude, longitude: east.longitude, altitude: 9_000, speed: 220, course: 80, time: Date()))
        XCTAssertNil(flight.plan)
        XCTAssertEqual(flight.offer, .flying)

        // No fix, and the traveler says so: the same flight, with its landing still ahead.
        flight.replacePlanForTesting(late)
        flight.refresh()
        flight.turnOn()
        XCTAssertEqual(flight.plan?.destination?.code, "LHR")
        XCTAssertEqual(flight.status, .inFlight)
        XCTAssertGreaterThan(try XCTUnwrap(flight.plan?.landing), Date().addingTimeInterval(10 * 60))

        // Once the phone has been seen on the ground there, turning it on is the next flight.
        flight.replacePlanForTesting(late)
        flight.refresh()
        note(try place("LHR").coordinate, at: Date())
        flight.turnOn()
        XCTAssertNil(flight.plan?.destination)
        XCTAssertEqual(flight.plan?.origin?.code, "LHR")
    }

    /// On landing the app's own place is still the city left behind until the new one has a name. Measured
    /// from there, "you are back in Irvine" was said in New York.
    func testLandingAwayIsNotBackHome() throws {
        let flight = FlightMode.shared
        let settings = Settings.shared
        let saved = (settings.homeLocation, settings.travelAutomatic)
        defer { (settings.homeLocation, settings.travelAutomatic) = saved }
        settings.homeLocation = irvine
        settings.travelAutomatic = true
        settings.currentLocation = irvine
        let heathrow = try place("LHR")

        // The phone says where it landed, and its city follows seconds later.
        flight.replacePlanForTesting(try nearlyThere())
        flight.refresh()
        XCTAssertTrue(settings.travelingMode)
        flight.note(fix: seen(at: heathrow, minutesAgo: 0), accuracy: 20)
        XCTAssertNil(flight.plan)
        XCTAssertFalse(settings.checkIfTraveling())
        XCTAssertTrue(settings.travelingMode, "in London, whatever the last city on record")
        XCTAssertFalse(settings.travelTurnOffAutomatic, "and no card about being home")
        settings.currentLocation = Location(city: "London", latitude: heathrow.latitude, longitude: heathrow.longitude)
        XCTAssertFalse(flight.holdsTravelingMode, "its own place again: the distance decides")
        settings.checkIfTraveling()
        XCTAssertTrue(settings.travelingMode)

        // The clock says so, with no word from the phone.
        settings.currentLocation = irvine
        var unheard = try nearlyThere(landsIn: -25)
        unheard.anchor = nil
        flight.replacePlanForTesting(unheard)
        flight.refresh()
        XCTAssertNil(flight.plan)
        settings.checkIfTraveling()
        XCTAssertTrue(settings.travelingMode)
        XCTAssertFalse(settings.travelTurnOffAutomatic)

        // Home again: over, with nothing to answer.
        flight.replacePlanForTesting(nil)
        settings.travelingMode = false
        var homeward = try plan("JFK", "SNA", departs: Date().addingTimeInterval(-5.5 * 3600), hours: 5.8)
        homeward.everAloft = true
        flight.replacePlanForTesting(homeward)
        flight.refresh()
        XCTAssertTrue(settings.travelingMode)
        flight.note(fix: seen(at: try place("SNA"), minutesAgo: 0), accuracy: 20)
        XCTAssertFalse(settings.travelingMode)
    }

    /// With nowhere to land chosen nothing says when the landing is near, so the plane is looked for
    /// every few minutes, and every minute once it is low. When the signal comes back, at once.
    func testALandingIsLookedFor() throws {
        let status = CLLocationManager().authorizationStatus
        try XCTSkipUnless(status == .authorizedAlways || status == .authorizedWhenInUse, "needs location access on this simulator")
        let flight = FlightMode.shared
        func fly(altitude: Double, speed: Double, seen ago: Double, to destination: String? = nil) throws {
            Settings.shared.endLocationRefinement()
            flight.replacePlanForTesting(FlightPlan(
                origin: try place("LAX"), destination: try destination.map { try place($0) },
                departure: Date().addingTimeInterval(-2 * 3600), arrival: destination.map { _ in Date().addingTimeInterval(4 * 3600) },
                anchor: FlightFix(latitude: 38, longitude: -98, altitude: altitude, speed: speed, course: 70,
                                  time: Date().addingTimeInterval(-ago * 60)),
                holdUntil: nil, detected: true, everAloft: true))
            flight.refresh()
        }
        defer { Settings.shared.endLocationRefinement() }
        try fly(altitude: 11_000, speed: 245, seen: 4)
        XCTAssertNotNil(flight.searchingSince, "nowhere to land chosen")
        try fly(altitude: 11_000, speed: 245, seen: 4, to: "JFK")
        XCTAssertNil(flight.searchingSince, "hours still to go")
        flight.signalReturned()
        XCTAssertNotNil(flight.searchingSince, "airplane mode is off")
        try fly(altitude: 3_000, speed: 140, seen: 1)
        XCTAssertNotNil(flight.searchingSince, "coming down")
        try fly(altitude: 11_000, speed: 245, seen: 1)
        XCTAssertNil(flight.searchingSince, "seen a minute ago")
    }

    /// "Even if I cancel flight mode if I'm clearly on a plane put the section there asking if I
    /// want to turn it on." It brings back the same flight.
    func testEndedInTheAirItOffersTheSameFlightBack() throws {
        let flight = FlightMode.shared
        let typed = try plan("JFK", "LHR", departs: Date().addingTimeInterval(-3 * 3600), hours: 7)
        flight.replacePlanForTesting(typed)
        flight.end(arrived: false)
        XCTAssertNil(flight.plan)
        XCTAssertEqual(flight.offer, .ended)
        flight.turnOn()
        XCTAssertEqual(flight.plan?.destination?.code, "LHR")
        XCTAssertEqual(flight.plan?.arrival, typed.arrival)
        XCTAssertNil(flight.offer)

        // Down again, the offer goes: two hours' drive from nowhere near the sky.
        flight.end(arrived: false)
        XCTAssertEqual(flight.offer, .ended)
        flight.note(fix: seen(at: try place("LHR"), minutesAgo: 0), accuracy: 20)
        XCTAssertNil(flight.offer)
        XCTAssertEqual(Settings.shared.flightAskSnoozedUntil, 0, "and the next flight may turn itself on")
    }

    /// "On flight mode shouldn't it also be traveling mode too?" On with the takeoff and once, so
    /// turning it off by hand in the air stands; back off only if the flight turned it on and has
    /// come home.
    func testAFlightIsTraveling() throws {
        let flight = FlightMode.shared
        let settings = Settings.shared
        let savedHome = settings.homeLocation
        defer { settings.homeLocation = savedHome }
        settings.homeLocation = irvine
        let fix = FlightFix(latitude: 50, longitude: -30, altitude: 11_200, speed: 245, course: 80, time: Date())
        flight.note(fix: fix)
        XCTAssertTrue(settings.travelingMode)
        XCTAssertEqual(flight.plan?.turnedTravelOn, true)
        XCTAssertTrue(flight.holdsTravelingMode)

        settings.travelingMode = false
        flight.refresh()
        XCTAssertFalse(settings.travelingMode, "turned off by hand, it stays off")
        flight.pause()
        XCTAssertTrue(flight.holdsTravelingMode, "paused on the way, the journey goes on")
        flight.resume()

        // Landed in London: the journey goes on. Landed at home: it is over.
        settings.travelingMode = true
        settings.settleTravelingModeAfterFlight(at: try place("LHR").coordinate, landed: true)
        XCTAssertTrue(settings.travelingMode)
        settings.settleTravelingModeAfterFlight(at: try place("SNA").coordinate, landed: true)
        XCTAssertFalse(settings.travelingMode)

        // Waiting at the gate is not a journey yet.
        flight.replacePlanForTesting(nil)
        flight.note(fix: seen(at: try place("LAX"), minutesAgo: 1), accuracy: 20)
        flight.turnOn()
        XCTAssertFalse(settings.travelingMode)
    }

    /// A flight that ends by the clock, with no fix yet: the app's own place is still home, and the journey
    /// ended the moment the plane landed in London.
    func testALandingByTheClockIsStillAJourney() throws {
        let flight = FlightMode.shared
        let settings = Settings.shared
        let saved = (settings.homeLocation, settings.travelAutomatic)
        defer { (settings.homeLocation, settings.travelAutomatic) = saved }
        settings.homeLocation = irvine
        settings.currentLocation = irvine
        for automatic in [true, false] {
            settings.travelAutomatic = automatic
            var flown = try plan("LAX", "LHR", departs: Date().addingTimeInterval(-12 * 3600), hours: 11)
            flown.everAloft = true
            flown.turnedTravelOn = true
            flight.replacePlanForTesting(flown)
            settings.travelingMode = true
            flight.end(arrived: true)
            XCTAssertNil(flight.plan)
            XCTAssertTrue(settings.travelingMode, "measured from the city left behind")
        }

        // Never taken: the phone says it is at home, and so the journey is over at once.
        var untaken = try plan("LAX", "LHR", departs: Date().addingTimeInterval(-12 * 3600), hours: 11)
        untaken.turnedTravelOn = true
        flight.replacePlanForTesting(untaken)
        settings.travelingMode = true
        note(FlightCoordinate(latitude: irvine.latitude, longitude: irvine.longitude), at: Date())
        flight.end(arrived: true)
        XCTAssertFalse(settings.travelingMode)
    }

    /// Paused on the way and landed: where the phone is decides, not the city it left.
    func testAPausedFlightLandsWhereThePhoneIs() throws {
        let flight = FlightMode.shared
        let settings = Settings.shared
        let saved = (settings.homeLocation, settings.travelAutomatic)
        defer { (settings.homeLocation, settings.travelAutomatic) = saved }
        settings.homeLocation = irvine
        settings.currentLocation = irvine
        settings.travelAutomatic = true
        var flown = try plan("LAX", "LHR", departs: Date().addingTimeInterval(-11 * 3600), hours: 11.5)
        flown.everAloft = true
        flown.turnedTravelOn = true
        flown.pausedAt = Date().addingTimeInterval(-3600)
        flight.replacePlanForTesting(flown)
        settings.travelingMode = true
        flight.note(fix: seen(at: try place("LHR"), minutesAgo: 0), accuracy: 20)
        XCTAssertNil(flight.plan)
        XCTAssertTrue(settings.travelingMode)
    }

    /// The names on the small Earth never print over each other: "New York, NY" was over "Irvine, CA".
    func testTheGlobesNamesNeverMeet() {
        let size = CGSize(width: 140, height: 140)
        let here = CGPoint(x: 40, y: 45), home = CGPoint(x: 34, y: 24), makkah = CGPoint(x: 110, y: 70)
        let spots = FlightGlobe.nameSpots([(here, 70, true), (makkah, 45, false), (home, 60, true)], marks: [here, makkah, home], in: size)
        let shown = spots.compactMap { $0 }
        XCTAssertNotNil(spots[0], "where you are is always named")
        XCTAssertEqual(shown.count, 3)
        for (index, spot) in shown.enumerated() {
            XCTAssertTrue(CGRect(origin: .zero, size: size).contains(spot), "\(spot)")
            for other in shown[(index + 1)...] { XCTAssertFalse(spot.intersects(other), "\(spot) meets \(other)") }
        }
        // Two cities side by side: home keeps its house and loses its name, over nobody's.
        let near = CGPoint(x: 44, y: 47)
        let crowded = FlightGlobe.nameSpots([(here, 70, true), (near, 60, true)], marks: [here, near], in: size)
        XCTAssertNotNil(crowded[0])
        if let other = crowded[1] { XCTAssertFalse(other.intersects(crowded[0]!)) }
        // One name alone stays where it always was.
        XCTAssertEqual(FlightGlobe.nameSpots([(makkah, 45, false)], marks: [makkah], in: size)[0]?.midY, makkah.y - 12)
    }

    /// Past its landing time and not yet known to be down, the plane is where it lands: with no place of
    /// its own there, the compass and the Earth went back to the city it had left.
    func testPastItsLandingTimeThePlaneIsAtTheArrival() throws {
        let flight = FlightMode.shared
        let destination = try place("JFK")
        flight.replacePlanForTesting(FlightPlan(origin: try place("LAX"), destination: destination, departure: Date().addingTimeInterval(-6 * 3600),
                                                arrival: Date().addingTimeInterval(-5 * 60), anchor: nil, holdUntil: nil, detected: true))
        let timeline = try XCTUnwrap(flight.currentTimeline())
        XCTAssertNil(timeline.reading(at: Date()), "past the landing time")
        XCTAssertEqual(flight.status, .inFlight)
        let here = try XCTUnwrap(flight.aircraftLocation())
        XCTAssertEqual(here.latitude, destination.latitude, accuracy: 0.2)
        XCTAssertEqual(here.longitude, destination.longitude, accuracy: 0.2)
    }

    /// The compass on the Adhan tab is the aircraft's while it flies: from the city left behind it
    /// pointed at a different Makkah.
    func testTheCompassStandsWhereThePlaneIs() throws {
        let flight = FlightMode.shared
        flight.note(fix: FlightFix(latitude: 50, longitude: -30, altitude: 11_200, speed: 245, course: 80, time: Date()))
        let here = try XCTUnwrap(flight.aircraftLocation())
        XCTAssertEqual(here.latitude, 50, accuracy: 0.2)
        XCTAssertEqual(here.longitude, -30, accuracy: 0.3)
        flight.pause()
        XCTAssertNil(flight.aircraftLocation())
    }

    // MARK: - Where to pray it (How to Pray on a Plane)

    /// The guide's plan, in its order: on the ground before boarding, joined; on the ground after
    /// landing; on board only when the time would otherwise run out.
    func testTheBoardAdvisesWhatTheGuideSays() throws {
        let midnight = Date(timeIntervalSince1970: (day.timeIntervalSince1970 / 86_400).rounded(.down) * 86_400)
        func hour(_ hours: Double) -> Date { midnight.addingTimeInterval(hours * 3600) }

        // Jeddah to Kuala Lumpur, leaving mid-afternoon and flying into the night. Dhuhr came in
        // two hours before; Asr comes in on board and the sun sets on board.
        let east = try timeline(try plan("JED", "KUL", departs: hour(11.5), hours: 9))
        let dhuhrEast = try XCTUnwrap(nearest(.dhuhr, to: east.takeoff, in: east.events))
        XCTAssertEqual(dhuhrEast.phase, .beforeTakeoff)
        let asrEast = try XCTUnwrap(east.inFlight.first { $0.kind == .asr })
        guard case let .joinBeforeBoarding(with: partner, end: end)? = east.advice(for: asrEast) else {
            return XCTFail("Asr over the Indian Ocean: \(String(describing: east.advice(for: asrEast)))")
        }
        XCTAssertEqual(partner, .dhuhr)
        XCTAssertEqual(end, east.inFlight.first { $0.kind == .maghrib }?.time.addingTimeInterval(-FlightTimeline.sunYellows),
                       "Asr is prayed before the sun, as the plane sees it, has yellowed")
        let maghribEast = try XCTUnwrap(east.inFlight.first { $0.kind == .maghrib })
        guard case .onBoard? = east.advice(for: maghribEast) else {
            return XCTFail("Maghrib and Isha both end before a landing at four in the morning")
        }

        // Jeddah to Cairo, two hours and a quarter around noon: Dhuhr comes in on board and
        // Asr is hours after landing.
        let short = try timeline(try plan("JED", "CAI", departs: hour(9.1), hours: 2.25))
        let dhuhrShort = try XCTUnwrap(short.inFlight.first { $0.kind == .dhuhr })
        XCTAssertEqual(short.advice(for: dhuhrShort), .waitsForLanding)

        // Jeddah to New York, thirteen hours westward with the sun: Dhuhr and Asr both come in on
        // board, and the sun sets after landing.
        let west = try timeline(try plan("JED", "JFK", departs: hour(8.5), hours: 13))
        let dhuhrWest = try XCTUnwrap(west.inFlight.first { $0.kind == .dhuhr })
        let asrWest = try XCTUnwrap(west.inFlight.first { $0.kind == .asr })
        XCTAssertEqual(west.advice(for: dhuhrWest), .joinAfterLanding(with: .asr))
        XCTAssertEqual(west.advice(for: asrWest), .waitsForLanding)

        // Fajr is joined to nothing: aboard an overnight flight that lands after sunrise it is
        // prayed on board, and sunrise is when its time ends.
        let night = try timeline(try plan("JFK", "LHR", departs: hour(26.5), hours: 7))
        if let fajr = night.inFlight.first(where: { $0.kind == .fajr }),
           let sunrise = night.inFlight.first(where: { $0.kind == .sunrise && $0.time > fajr.time }) {
            XCTAssertEqual(night.advice(for: fajr), .onBoard(end: sunrise.time))
        }
        // And with no landing known, nothing is claimed about where a time ends.
        var open = FlightPlan(origin: nil, destination: nil, departure: hour(9).addingTimeInterval(-60), arrival: nil,
                              anchor: FlightFix(latitude: 30, longitude: 40, altitude: 11_000, speed: 240, course: 300, time: hour(9)),
                              holdUntil: nil, detected: true)
        open.everAloft = true
        let followed = try timeline(open)
        for event in followed.inFlight { XCTAssertNil(followed.advice(for: event)) }
    }

    // MARK: - The widgets

    /// In the air a widget lists the flight's own day, names the flight, and agrees with the
    /// board on the current and the next prayer; before takeoff it is the ground's.
    func testTheWidgetsFollowTheFlight() throws {
        let departs = Date().addingTimeInterval(-3 * 3600)
        let line = try timeline(try plan("JFK", "LHR", departs: departs, hours: 7))
        let settings = Settings.shared
        XCTAssertNil(line.widgetDay(at: line.takeoff.addingTimeInterval(-600), settings: settings), "the ground's own list stands")

        let now = Date()
        let aloft = try XCTUnwrap(line.widgetDay(at: now, settings: settings))
        XCTAssertEqual(aloft.city, "Flying to London")
        XCTAssertEqual(aloft.current?.time, line.current(at: now)?.time)
        XCTAssertEqual(aloft.next?.time, line.next(after: now)?.time)
        let names = aloft.prayers.map(\.nameTransliteration)
        XCTAssertEqual(Set(names).count, names.count, "each prayer once")
        XCTAssertLessThanOrEqual(names.count, 6)
        XCTAssertTrue(zip(aloft.prayers, aloft.prayers.dropFirst()).allSatisfy { $0.time < $1.time }, "in the order they come")

        let landed = try XCTUnwrap(line.widgetDay(at: line.landing.addingTimeInterval(3600), settings: settings))
        XCTAssertEqual(landed.city, "London")

        // The extension builds the same journey from the plan the app mirrored.
        let suite = "flight-widget-test"
        let store = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        FlightWidgetFeed.mirror(try JSONEncoder().encode(line.plan), in: store)
        let mirrored = try XCTUnwrap(FlightWidgetFeed.timeline(in: store, settings: settings))
        XCTAssertEqual(mirrored.events.map(\.time), line.events.map(\.time))
        FlightWidgetFeed.mirror(Data(), in: store)
        XCTAssertNil(FlightWidgetFeed.timeline(in: store, settings: settings))
    }

    /// The widgets fly only while the app does. Their copy of the plan lives in the App Group, which
    /// outlasts the app's own store, and one left there with no flight behind it kept the lock screen
    /// "In the air" on the flight's times (seen 2026-11-26): the app clears it when it comes forward.
    func testAWidgetCopyWithNoFlightBehindItIsCleared() throws {
        let flight = FlightMode.shared
        let store = try XCTUnwrap(Settings.shared.appGroupUserDefaults)
        let saved = store.data(forKey: FlightWidgetFeed.planKey)
        defer { FlightWidgetFeed.mirror(saved ?? Data(), in: store) }

        // A copy in the App Group, and no flight in the app (the helper installs the plan it is given).
        let line = try timeline(try plan("JFK", "LHR", departs: Date().addingTimeInterval(-3600), hours: 7))
        FlightWidgetFeed.mirror(try JSONEncoder().encode(line.plan), in: store)
        flight.replacePlanForTesting(nil)
        XCTAssertNotNil(FlightWidgetFeed.planData(in: store))
        XCTAssertNil(flight.plan)
        flight.refresh()
        XCTAssertNil(FlightWidgetFeed.planData(in: store), "no flight in the app, none in the widgets")

        // A flight that is on keeps its copy through the same call.
        Settings.shared.currentLocation = irvine
        flight.turnOn()
        XCTAssertNotNil(FlightWidgetFeed.planData(in: store))
        flight.refresh()
        XCTAssertNotNil(FlightWidgetFeed.planData(in: store))
    }

    // MARK: - The Qibla from a seat

    func testTheQiblaIsToldFromTheNose() {
        XCTAssertEqual(FlightFormat.qiblaPhrase(relative: 3), "Straight ahead, toward the nose")
        XCTAssertEqual(FlightFormat.qiblaPhrase(relative: 44), "45° to the right of the nose")
        XCTAssertEqual(FlightFormat.qiblaPhrase(relative: -30), "30° to the left of the nose")
        XCTAssertEqual(FlightFormat.qiblaPhrase(relative: -92), "To the left, toward the wing")
        XCTAssertEqual(FlightFormat.qiblaPhrase(relative: 135), "Behind you on the right, 135° from the nose")
        XCTAssertEqual(FlightFormat.qiblaPhrase(relative: -178), "Straight behind, toward the tail")
    }

    func testTheBearingToTheKaabaMatchesTheCompass() throws {
        // London's Qibla is about 119 degrees, Jakarta's about 295.
        XCTAssertEqual(FlightGeometry.bearing(from: try place("LHR").coordinate, to: FlightGeometry.kaaba), 119, accuracy: 1.5)
        XCTAssertEqual(FlightGeometry.bearing(from: try place("CGK").coordinate, to: FlightGeometry.kaaba), 295, accuracy: 1.5)
    }

    // MARK: - The airports

    func testTheAirportListIsWholeAndSearchable() throws {
        XCTAssertGreaterThan(Airports.all.count, 3_500)
        let jeddah = try XCTUnwrap(Airports.airport(code: "jed"))
        XCTAssertEqual(jeddah.timeZoneID, "Asia/Riyadh")
        XCTAssertNotNil(TimeZone(identifier: jeddah.timeZoneID))
        // Every zone in the file is one this system knows: a bad one would silently fall to the phone's.
        let unknown = Set(Airports.all.map(\.timeZoneID)).filter { TimeZone(identifier: $0) == nil }
        XCTAssertTrue(unknown.isEmpty, "\(unknown)")

        XCTAssertEqual(Airports.search("LHR").first?.code, "LHR")
        XCTAssertEqual(Airports.search("jeddah").first?.code, "JED")
        XCTAssertEqual(Airports.search("Sao Paulo").first?.city, "São Paulo")
        let tokyo = Airports.search("tokyo").map(\.code)
        XCTAssertTrue(tokyo.contains("HND") && tokyo.contains("NRT"), "\(tokyo)")
        XCTAssertTrue(Airports.search("   ").isEmpty)

        let kennedy = try place("JFK")
        XCTAssertEqual(Airports.nearest(to: kennedy.coordinate, within: 80_000)?.code, "JFK")
        XCTAssertNil(Airports.nearest(to: FlightCoordinate(latitude: 0, longitude: -30), within: 80_000), "mid-Atlantic")
    }

    /// The airports and their cities are named in every language the app is translated into, and
    /// a search does not tell apart the letters a keyboard writes differently.
    func testAirportsAreNamedInTheInterfacesLanguage() throws {
        XCTAssertTrue(Airports.localNames(language: "en").isEmpty, "English is the list itself")
        for language in ["ar", "ur", "id", "ms", "tr", "fr", "bn", "ru", "hi", "de", "es", "ml", "ta", "nl"] {
            let names = Airports.localNames(language: language)
            XCTAssertGreaterThan(names.count, 300, language)
            XCTAssertTrue(names.keys.allSatisfy { Airports.airport(code: $0) != nil }, "\(language): a code the list does not have")
            XCTAssertFalse(names.values.contains { ($0.name ?? "").contains("\u{2014}") || ($0.city ?? "").contains("\u{2014}") }, language)
        }
        let arabic = Airports.localNames(language: "ar")
        XCTAssertEqual(arabic["JED"]?.city, "جدة")
        XCTAssertEqual(arabic["LHR"]?.city, "لندن")
        XCTAssertEqual(Airports.localNames(language: "fr")["LHR"]?.city, "Londres")
        XCTAssertEqual(Airports.localNames(language: "ru")["CAI"]?.city, "Каир")
        XCTAssertEqual(Airports.localNames(language: "fr-CA")["LHR"]?.city, "Londres", "a regional variant reads its language's file")

        XCTAssertEqual(Airports.fold("جدّة"), Airports.fold("جده"))
        XCTAssertEqual(Airports.fold("إسطنبول"), Airports.fold("اسطنبول"))
        XCTAssertEqual(Airports.fold("کراچی"), Airports.fold("كراچي"), "an Urdu keyboard's kaf and yaa")
        XCTAssertEqual(Airports.fold("São Paulo"), "sao paulo")
    }

    // MARK: How long a flight is

    /// The estimate against what airlines print: gate to gate, give or take the wind.
    func testAFlightsLengthIsWhatATicketSays() throws {
        for (from, to, hours) in [("JFK", "LHR", 7.2), ("LAX", "JFK", 5.4), ("SIN", "JFK", 18.8), ("JED", "MED", 1.1), ("DXB", "LHR", 7.3), ("LAX", "JED", 16.4)] {
            let meters = FlightGeometry.distance(from: try place(from).coordinate, to: try place(to).coordinate)
            XCTAssertEqual(FlightPlan.gateToGate(over: meters) / 3600, hours, accuracy: 0.75, "\(from) to \(to)")
            XCTAssertEqual(FlightPlan.distance(gateToGate: FlightPlan.gateToGate(over: meters)), meters, accuracy: 1)
        }
        XCTAssertEqual(FlightPlan.distance(gateToGate: 0), 0)
    }

    /// Flight Mode's card says what the ticket's two times say, and nothing while an end is missing.
    func testThePlanKnowsItsLength() throws {
        let arrival = day.addingTimeInterval(7.5 * 3600)
        var plan = FlightPlan(origin: try place("JFK"), destination: try place("LHR"), departure: day, arrival: arrival)
        XCTAssertEqual(try XCTUnwrap(plan.length), 7.5 * 3600, accuracy: 60)
        XCTAssertEqual(try XCTUnwrap(plan.wholeDistance), 5_540_000, accuracy: 30_000)
        var draft = FlightDraft(existing: plan)
        XCTAssertEqual(try XCTUnwrap(draft.length), 7.5 * 3600, accuracy: 60)
        draft.destination = nil
        XCTAssertNil(draft.length)
        plan.destination = nil
        XCTAssertNil(plan.length)
        XCTAssertNil(plan.wholeDistance)
    }

    func testTheClosestAndTheFarthestAirport() throws {
        for code in ["LAX", "JED", "SYD", "LHR"] {
            let from = try place(code)
            for small in [false, true] {
                let reach = FlightReach.from(from, small: small)
                XCTAssertFalse(reach.stops.contains { $0.id == code }, "not itself")
                XCTAssertEqual(reach.stops.map(\.meters), reach.stops.map(\.meters).sorted())
                XCTAssertEqual(reach.closest.first?.meters, reach.stops.map(\.meters).min())
                XCTAssertEqual(reach.farthest.first?.meters, reach.stops.map(\.meters).max())
                XCTAssertEqual([reach.closest.count, reach.farthest.count], [5, 5])
            }
        }
        XCTAssertEqual(FlightReach.from(try place("LHR"), small: false).closest.first?.id, "LGW")
        XCTAssertEqual(FlightReach.from(try place("LHR"), small: false).farthest.first?.id, "CHC")
    }

    /// On the map round an airport every other one stands at its true distance from the middle, and its true way.
    func testTheMapRoundAnAirportKeepsDistanceAndDirection() throws {
        let from = try place("LAX").coordinate, disc = CGRect(x: 0, y: 0, width: 400, height: 400)
        let map = FlightReachProjection(middle: from, span: FlightReachProjection.farSide)
        for code in ["JFK", "JED", "SYD", "ZSE", "LGB"] {
            let to = try place(code).coordinate, at = map.point(to, in: disc)
            XCTAssertEqual(hypot(at.x - 200, at.y - 200), map.radius(FlightGeometry.distance(from: from, to: to), in: disc), accuracy: 0.5, code)
            let way = atan2(Double(at.x - 200), Double(200 - at.y)) * 180 / .pi
            XCTAssertEqual(DialTurnSurface.shortest(way - FlightGeometry.bearing(from: from, to: to)), 0, accuracy: code == "LGB" ? 4 : 1, code)
        }
    }
}
