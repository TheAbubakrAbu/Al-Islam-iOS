#if os(iOS)
import Foundation
import CoreLocation
import Combine

// Flight Mode, part 4 of 4: the mode itself.
//
// One flight at a time (`plan`), typed in before boarding or noticed in the air, and the prayers
// along it (`timeline`). Everything else reads these two:
//
//   the Adhan tab        swaps its sky and prayer list for the flight's board while in the air
//   the scheduler        announces the flight's prayers, drops the ground list's times that fall
//                        inside the flight, and uses the destination's list after landing
//                        (`Settings.schedulePrayerTimeNotifications`)
//   the foreground adhan stays quiet for a ground time the flight replaces
//
// How a flight starts (Abu, 2026-11-26: "do we need both airports? ... shouldn't u be able to
// still tell? ... you could also base it off last known location for starting airport"):
//   one tap   Flight Mode > Turn On Flight Mode, with nothing typed. The flight starts from where
//             the phone was last seen on the ground (`lastGround`) and waits (`Status.waiting`) for
//             a fix in the air; from then on it follows the course being flown.
//   by GPS    a fix shows airliner speed and height (`note(fix:)`), and Flight Mode turns itself on
//             and then asks whether to keep it (Abu, 2026-12-21: "just turn it on but then have a
//             confirmation dialog saying u wanna revert? Similar to traveling mode").
//   at the    the phone settles at an airport (`noteArrival`), and a card on the Adhan tab asks. It
//   airport   never turns itself on there (the same message: "dont autoamtically turn it on in the
//             airport"). The banner behind the card waits until the phone has stayed half an hour
//             (`airportDwell`; Abu, 2026-12-12: "only do that if ive been there for a while").
//   in full   where it lands, chosen on the page's own card, and the ticket's two times if wanted.
//             That is what lets the times be worked out for the whole flight before boarding, so
//             they arrive even where GPS never reaches the seat.
// How it ends: a fix or a settled position on the ground away from the origin, the landing time
// passing, or by hand. Paused, it is kept and changes nothing until it is resumed.
//
// While the mode is off and the phone is plainly in the air, `offer` says so and the Adhan tab keeps
// a card up with one button, whatever was answered before (Abu, 2026-12-21: "Even if I cancel flight
// mode if I'm clearly on a plane put the section there asking if I want to turn it on").
//
// A GPS fix in the air is the best evidence there is, so each one re-anchors the route (window
// seats get them even in airplane mode; aisle seats mostly do not, and the timetable carries on).
// With nothing typed the fix is ALL there is, so while a flight wants one and the app is open the
// GPS is kept on until it answers (`askForFix`; Abu, 2026-12-12: "doesn't work unless i put my
// arrival"). It used to be asked in 90 second bursts with a minute between them, and not at all
// on a plane whose Wi-Fi made the phone look online: a cold GPS at 900 km/h rarely locks that fast.

/// A flight and the prayers along it, worked out once and read many times.
struct FlightTimeline: Equatable {
    let plan: FlightPlan
    let takeoff: Date
    let landing: Date
    /// Every prayer from the evening before the flight to the day after it, in order: on the ground
    /// at the origin, in the air, on the ground at the destination.
    let events: [FlightPrayerEvent]
    /// The calculation settings these were worked out with (`Settings.flightPrayerRules`).
    let rulesSignature: String

    var inFlight: [FlightPrayerEvent] { events.filter { $0.phase == .inFlight } }

    /// The last prayer to have come in by `now`, and the next one, across the whole journey.
    func current(at now: Date) -> FlightPrayerEvent? { events.last { $0.time <= now } }
    func next(after now: Date) -> FlightPrayerEvent? { events.first { $0.time > now } }

    /// How close to takeoff or landing the ground list and the flight can both claim one prayer.
    private static let seam: TimeInterval = 45 * 60

    /// Whether a prayer from the list of the place being LEFT still stands. Well before takeoff it
    /// does; inside the flight it does not (the flight's own time replaces it); after landing it
    /// does not either once a destination is known (that place's list takes over). At the seam the
    /// solver decides which side the prayer's sign fell on, so a Maghrib two minutes either side of
    /// wheels-up is announced exactly once.
    func keepsOriginPrayer(named name: String, at time: Date) -> Bool {
        if time < takeoff.addingTimeInterval(-Self.seam) { return true }
        if time > landing { return !plan.hasDestination }
        if time > takeoff.addingTimeInterval(Self.seam) { return false }
        if let match = nearestEvent(toGroundPrayer: name, at: time) { return match.phase == .beforeTakeoff }
        return time < takeoff
    }

    /// The same for a prayer from the destination's list: it stands once the aircraft is down.
    func keepsDestinationPrayer(named name: String, at time: Date) -> Bool {
        guard plan.hasDestination else { return false }
        if time > landing.addingTimeInterval(Self.seam) { return true }
        if time < landing.addingTimeInterval(-Self.seam) { return false }
        if let match = nearestEvent(toGroundPrayer: name, at: time) { return match.phase == .afterLanding }
        return time > landing
    }

    private func nearestEvent(toGroundPrayer name: String, at time: Date) -> FlightPrayerEvent? {
        events
            .filter { $0.kind.matches(groundName: name) && abs($0.time.timeIntervalSince(time)) < Self.seam }
            .min { abs($0.time.timeIntervalSince(time)) < abs($1.time.timeIntervalSince(time)) }
    }

    /// How long before sunset the sun is taken to have yellowed. No angle defines it, and from a
    /// height it comes later than on the ground; half an hour is this app's allowance.
    static let sunYellows: TimeInterval = 30 * 60

    /// When an in-flight prayer's time runs out for a traveler, who may join Dhuhr with Asr and
    /// Maghrib with Isha: Fajr at sunrise; Dhuhr and Asr when the sun yellows; Maghrib and Isha at
    /// the middle of the night (from that sunset to the next dawn). Nil for sunrise, and when the
    /// board does not reach far enough to say.
    ///
    /// These are the ends of the time a prayer should be prayed in, not of the time in which it
    /// still counts for one with an excuse (Asr to sunset; Isha, with Ibn Baz, to dawn). Ibn Baz
    /// words it so for the traveler who joins (Majmu' 12/296): Dhuhr and Asr "before the sun
    /// yellows", Maghrib and Isha "before the middle of the night", Fajr "before the sun rises";
    /// and one who would reach the ground only after the sun has yellowed prays Asr on board
    /// (his fatwa 21561). Until 2026-12-12 Asr ran to sunset here, the looser of the two limits.
    func windowEnd(for event: FlightPrayerEvent) -> Date? {
        func next(_ kind: FlightPrayerKind) -> Date? {
            events.first { $0.kind == kind && $0.time > event.time }?.time
        }
        switch event.kind {
        case .sunrise: return nil
        case .fajr: return next(.sunrise)
        case .dhuhr, .asr:
            guard let sunset = next(.maghrib) else { return nil }
            let yellowed = sunset.addingTimeInterval(-Self.sunYellows)
            // A winter day in the far north can bring Asr in later than that: sunset is then all
            // there is.
            let asr = event.kind == .asr ? event.time : next(.asr) ?? event.time
            return yellowed > asr ? yellowed : sunset
        case .maghrib, .isha:
            let sunset = event.kind == .maghrib
                ? event.time
                : events.last { $0.kind == .maghrib && $0.time <= event.time }?.time
            guard let sunset, let dawn = next(.fajr) else { return nil }
            return sunset.addingTimeInterval(dawn.timeIntervalSince(sunset) / 2)
        }
    }

    /// Whether that time is still running half an hour after wheels-down, so the prayer can wait
    /// for the ground (standing, facing the Qibla) if it cannot be prayed properly aboard. Nil
    /// when there is no landing to wait for, or no end to compare.
    func canWaitForLanding(_ event: FlightPrayerEvent) -> Bool? {
        guard plan.hasDestination, event.phase == .inFlight, let end = windowEnd(for: event) else { return nil }
        return end > landing.addingTimeInterval(30 * 60)
    }

    /// Whether an event's time rests on a recent fix (within two hours of it) or on the timetable.
    func isEstimate(_ event: FlightPrayerEvent) -> Bool {
        guard event.phase == .inFlight else { return false }
        guard let anchor = plan.anchor else { return true }
        return event.instant.timeIntervalSince(anchor.time) > 2 * 60 * 60 || event.instant < anchor.time
    }

    // MARK: Where to pray it (How to Pray on a Plane, "PLAN BEFORE YOU FLY" and "COMMON QUESTIONS")

    /// What the guide's plan says of a prayer that comes in on board. In its order of preference:
    /// on the ground before boarding, joined to the prayer already in; on the ground after landing,
    /// if its time (or its pair's) lasts that long; otherwise on board, before the time ends.
    enum Advice: Equatable {
        /// Asr with a Dhuhr that came in before takeoff, Isha with such a Maghrib: the pair may be
        /// prayed together on the ground before boarding. `end` is when its time ends if it is not.
        case joinBeforeBoarding(with: FlightPrayerKind, end: Date?)
        /// Its own time is still running half an hour after landing.
        case waitsForLanding
        /// Its own time ends in the air, but joined to the next of its pair it lasts until after landing.
        case joinAfterLanding(with: FlightPrayerKind)
        /// The time ends in the air (or too soon after landing): prayed on board.
        case onBoard(end: Date)
    }

    /// Half an hour on the ground at either end is the least in which a prayer can be found a place.
    private static let groundMargin: TimeInterval = 30 * 60

    func advice(for event: FlightPrayerEvent) -> Advice? {
        guard event.phase == .inFlight, event.kind != .sunrise, plan.hasDestination else { return nil }
        let end = windowEnd(for: event)

        // The second of a pair, whose first came in on the ground with time to pray before boarding.
        let partner: FlightPrayerKind? = event.kind == .asr ? .dhuhr : event.kind == .isha ? .maghrib : nil
        if let partner,
           let first = events.last(where: { $0.kind == partner && $0.time < event.time }),
           first.phase == .beforeTakeoff,
           first.time <= takeoff.addingTimeInterval(-(FlightPlan.taxiOut + Self.groundMargin)) {
            // Only worth saying when the alternative is praying it in a seat.
            if let end, end > landing.addingTimeInterval(Self.groundMargin) { return .waitsForLanding }
            return .joinBeforeBoarding(with: partner, end: end)
        }

        // No landing to wait for (the course is being followed): nothing can be said of where
        // its time ends.
        guard plan.hasDestination, let end else { return nil }
        let ground = landing.addingTimeInterval(Self.groundMargin)
        // The first of a pair has a time of its own (until the second comes in) and a joined one.
        let follower: FlightPrayerKind? = event.kind == .dhuhr ? .asr : event.kind == .maghrib ? .isha : nil
        if let follower {
            let ownEnd = events.first { $0.kind == follower && $0.time > event.time }?.time ?? end
            if min(ownEnd, end) > ground { return .waitsForLanding }
            return end > ground ? .joinAfterLanding(with: follower) : .onBoard(end: end)
        }
        return end > ground ? .waitsForLanding : .onBoard(end: end)
    }

    // MARK: Building

    /// The journey's prayers for a plan, or nil while the plan cannot be followed (`isWaiting`).
    /// One function for the app and for the widget extension, which reads the same stored plan
    /// (`FlightWidgetFeed`), so the two can never show different times.
    static func build(plan: FlightPlan, settings: Settings) -> FlightTimeline? {
        let path = plan.path
        guard path.isUsable else { return nil }
        let rules = settings.flightPrayerRules(on: plan.takeoff)
        // The evening before and the day after: the night either side of the flight is measured
        // whole, and the first prayers at the destination are on the board before landing.
        let start = plan.origin == nil ? path.takeoff : path.takeoff.addingTimeInterval(-18 * 60 * 60)
        let end = plan.destination == nil ? path.landing : path.landing.addingTimeInterval(18 * 60 * 60)
        let events = FlightPrayerSolver.events(along: path, rules: rules.rules, from: start, to: end)
        return FlightTimeline(
            plan: plan, takeoff: path.takeoff, landing: path.landing,
            events: matchedToGroundTables(events, plan: plan, settings: settings),
            rulesSignature: rules.signature)
    }

    /// The journey's prayers on the ground, set to the minute the app's own table gives for that
    /// city, so the board's "before takeoff" and "after you land" read exactly as the Adhan tab
    /// will there. The solver and the ground engine reach the same sun by different roads and
    /// agree within seconds (`FlightPrayerTests`), which can still fall either side of a minute;
    /// and where the high-latitude rule sets Fajr from the night's length, the engine measures the
    /// night after it and the solver the night it is in. One place, one time.
    private static func matchedToGroundTables(_ events: [FlightPrayerEvent], plan: FlightPlan,
                                              settings: Settings) -> [FlightPrayerEvent] {
        func table(for place: FlightPlace?, around time: Date) -> [Prayer] {
            guard let place else { return [] }
            let location = Location(city: place.spokenCity, latitude: place.latitude, longitude: place.longitude)
            return [-1, 0, 1].flatMap { offset -> [Prayer] in
                guard let day = Calendar.current.date(byAdding: .day, value: offset, to: time) else { return [] }
                return settings.getPrayerTimes(for: day, at: location, fullPrayers: true) ?? []
            }
        }
        return events.map { event in
            let place: FlightPlace?
            switch event.phase {
            case .beforeTakeoff: place = plan.origin
            case .afterLanding: place = plan.destination
            case .inFlight: return event
            }
            let own = table(for: place, around: event.time)
                .filter { event.kind.matches(groundName: $0.nameTransliteration)
                          && abs($0.time.timeIntervalSince(event.time)) < 20 * 60 }
                .min { abs($0.time.timeIntervalSince(event.time)) < abs($1.time.timeIntervalSince(event.time)) }
            guard let own else { return event }
            var matched = event
            matched.time = own.time
            return matched
        }
    }

    // MARK: The day, for a surface that shows one (the widgets)

    /// The day as the traveler lives it around `moment`: from its Fajr to the Isha that follows,
    /// each prayer once. A flight has no calendar day of its own (eastbound, two dawns can fall
    /// inside one date on the phone's clock), so the day is counted the way it is prayed. Past the
    /// middle of the night it is the coming day, as a timetable turns over after midnight.
    func day(around moment: Date) -> [FlightPrayerEvent] {
        guard !events.isEmpty else { return [] }
        var start = events.lastIndex { $0.kind == .fajr && $0.time <= moment } ?? 0
        if let nextFajr = events.indices.first(where: { $0 > start && events[$0].kind == .fajr }) {
            let last = events[nextFajr - 1].time
            if moment > last.addingTimeInterval(events[nextFajr].time.timeIntervalSince(last) / 2) { start = nextFajr }
        }
        var day: [FlightPrayerEvent] = []
        for event in events[start...] {
            if event.kind == .fajr, !day.isEmpty { break }
            if day.contains(where: { $0.kind == event.kind }) { continue }
            day.append(event)
        }
        return day
    }

    /// What a widget shows at `moment` while this flight replaces the ground's list: nil before
    /// takeoff (the ground's own list stands), and nil once the journey's list runs out.
    func widgetDay(at moment: Date, settings: Settings) -> FlightWidgetDay? {
        guard moment >= takeoff, let lastEvent = events.last, moment < lastEvent.time else { return nil }
        // After landing the phone's own place rules as soon as the app hears of it, and the flight
        // ends. Until then the arrival city's list, which the journey already holds; with no
        // destination there is nothing to stand in.
        if moment > landing, !plan.hasDestination { return nil }
        let day = self.day(around: moment)
        guard !day.isEmpty else { return nil }
        let prayers = day.map { settings.flightPrayer(for: $0) }
        func prayer(for event: FlightPrayerEvent?) -> Prayer? {
            guard let event else { return nil }
            if let index = day.firstIndex(where: { $0.id == event.id }) { return prayers[index] }
            return settings.flightPrayer(for: event)
        }
        let city: String
        if let destination = plan.destination {
            city = moment > landing ? destination.spokenCity
                                    : String(localized: "Flying to \(destination.spokenCity)")
        } else {
            city = String(localized: "In the air")
        }
        let current = prayer(for: self.current(at: moment))
        return FlightWidgetDay(city: city, prayers: prayers, current: current,
                               next: prayer(for: next(after: moment)), skyPeriod: current?.nameTransliteration)
    }
}

/// Where the aircraft is at an instant, as far as the flight knows: what the card prints and the
/// globe is turned to (Abu, 2026-12-12: "I still can't find my coordinates when I'm on a flight
/// ... u keep to the old city and coordinates. Would be cool to also tell me speed").
struct FlightReading: Equatable {
    var coordinate: FlightCoordinate
    /// Metres per second over the ground.
    var speed: Double
    /// Metres up.
    var altitude: Double
    /// Degrees from true north.
    var course: Double?
    /// When the GPS last said where the aircraft was; nil when it never has, and all of this is
    /// the timetable's word.
    var fixedAt: Date?
}

extension FlightTimeline {
    /// How long a fix's own speed and height are taken as the aircraft's: a cruise holds both.
    static let fixHolds: TimeInterval = 20 * 60

    /// `now`, held inside the flight: just off the ground before the takeoff, just above it after the
    /// landing. Past its landing time and not yet known to be down, a plane has no `reading` of its own,
    /// and what fell back on the phone's last city was back where the flight began.
    func lastMomentAloft(at now: Date) -> Date {
        max(min(now, landing.addingTimeInterval(-1)), takeoff.addingTimeInterval(1))
    }

    /// Where the aircraft is at `now`: on the route, which passes through the newest fix and
    /// carries on from it. Nil on the ground at either end.
    func reading(at now: Date) -> FlightReading? {
        let path = plan.path
        guard let state = path.state(at: now), state.phase == .inFlight else { return nil }
        var reading = FlightReading(coordinate: state.coordinate, speed: path.speed(at: now), altitude: state.altitude,
                                    course: state.course, fixedAt: plan.anchor?.time)
        if let anchor = plan.anchor, now >= anchor.time, now.timeIntervalSince(anchor.time) <= Self.fixHolds {
            reading.speed = anchor.speed
            if let altitude = anchor.altitude { reading.altitude = altitude }
            // The heading turns sooner than the speed changes: the fix's own for a few minutes.
            if let course = anchor.course, now.timeIntervalSince(anchor.time) < 180 { reading.course = course }
        }
        return reading
    }
}

/// A flight's day as the widgets draw one: in place of the ground's list, city, current and next.
struct FlightWidgetDay {
    var city: String
    var prayers: [Prayer]
    var current: Prayer?
    var next: Prayer?
    var skyPeriod: String?
}

/// The flight as the widget extension sees it. The app mirrors the stored plan into the App Group
/// (`FlightMode.store`), and the extension builds the same timeline from it with its own copy of
/// the calculation settings, which `PrayersProvider.seedSettingsFromAppGroup` keeps the app's.
enum FlightWidgetFeed {
    static let planKey = "flightPlanData"
    private static var memo: (data: Data, signature: String, timeline: FlightTimeline?)?

    static func mirror(_ data: Data, in store: UserDefaults?) {
        guard let store else { return }
        if data.isEmpty {
            if store.object(forKey: planKey) != nil { store.removeObject(forKey: planKey) }
        } else if store.data(forKey: planKey) != data {
            store.set(data, forKey: planKey)
        }
    }

    /// The mirrored plan's bytes: part of what a widget timeline is keyed on (`PrayersProvider.Inputs`).
    static func planData(in store: UserDefaults?) -> Data? {
        guard let data = store?.data(forKey: planKey), !data.isEmpty else { return nil }
        return data
    }

    static func timeline(in store: UserDefaults?, settings: Settings) -> FlightTimeline? {
        guard let data = planData(in: store), let plan = try? JSONDecoder().decode(FlightPlan.self, from: data),
              plan.landing.timeIntervalSinceNow > -24 * 60 * 60 else { return nil }
        let signature = settings.flightPrayerRules(on: plan.takeoff).signature
        if let memo, memo.data == data, memo.signature == signature { return memo.timeline }
        let built = FlightTimeline.build(plan: plan, settings: settings)
        memo = (data, signature, built)
        return built
    }
}

final class FlightMode: ObservableObject {
    static let shared = FlightMode()

    enum Status: Equatable {
        case off
        /// On, and nothing yet says where the aircraft is (`FlightPlan.isWaiting`): the ground's
        /// own list stands, and the first fix in the air starts the board.
        case waiting
        /// A flight is set up and has not taken off.
        case upcoming
        case inFlight
        /// Kept, and changing nothing until it is resumed: the ground's own list stands.
        case paused
    }

    /// The question asked at an airport, before the flight.
    struct AirportQuestion: Equatable {
        var airport: FlightPlace
        /// When the phone settled there.
        var seenAt: Date
    }

    /// What the Adhan tab offers while Flight Mode is off: a card with Turn On, and why it is there.
    enum Offer: Equatable {
        /// The phone is at this airport.
        case airport(FlightPlace)
        /// The phone was last seen at this airport a while ago, and nothing has reached it since.
        case lost(FlightPlace)
        /// A fix has an aircraft's speed and height.
        case flying
        /// A flight was ended by hand in the air, and has not had the time to land.
        case ended
    }

    /// Where the phone was last seen on the ground.
    struct LastGround: Equatable {
        var place: FlightPlace
        var seenAt: Date
        /// It was at this airport's terminals, not only somewhere near it.
        var atAirport: Bool
    }

    /// One place the phone was seen at on the ground. The last few are kept, on this device only, so
    /// a flight turned on in the air with no signal still knows which airport it left and about when.
    private struct Sighting: Codable, Equatable {
        var latitude: Double
        var longitude: Double
        var accuracy: Double
        var time: Date
        var city: String
        var country: String

        var coordinate: FlightCoordinate { FlightCoordinate(latitude: latitude, longitude: longitude) }
    }

    /// The flight that just ended, for the "you have landed" line. Not persisted: it is news once.
    struct Arrival: Equatable {
        /// Where it landed: the destination, or the airport the phone is at. Nil when the flight
        /// was never seen to fly (set up and not taken).
        var place: FlightPlace?
        /// No fix had arrived, so the destination was taken as the phone's place until one does.
        var adopted = false
        var at: Date
    }

    private enum Ending {
        case byHand
        /// Waiting for a fix for a whole day, or paused past the landing: not taken, or long over.
        case expired
        /// The landing time passed.
        case clock
        /// A fix on the ground, away from the origin.
        case fix(FlightFix)
    }

    @Published private(set) var plan: FlightPlan?
    @Published private(set) var timeline: FlightTimeline?
    /// Published so the Adhan tab swaps its list for the board the minute the aircraft takes off:
    /// a status computed on demand would change with the clock and tell nobody.
    @Published private(set) var status: Status = .off
    @Published private(set) var airportQuestion: AirportQuestion?
    /// The card the Adhan tab shows while Flight Mode is off; nil while it is on, and on the ground.
    @Published private(set) var offer: Offer?
    @Published var arrival: Arrival?
    /// Since when the GPS has been looking for the plane on this flight's behalf without an answer;
    /// nil when it is not looking. The page counts up from it.
    @Published private(set) var searchingSince: Date?
    /// What stands between Flight Mode and the GPS, if anything does: location off for the app,
    /// or only approximate. Either way no fix with a speed ever arrives and the mode would wait
    /// for a plane it can never see, so the page says so (`Settings.flightLocationProblem`).
    @Published private(set) var locationProblem: Settings.FlightLocationProblem?

    private var settings: Settings { Settings.shared }
    private var statusTimer: Timer?
    /// The newest fix of any kind, in the air or not: where the phone itself last said it was.
    private var lastFix: FlightFix?
    /// The newest fix with an aircraft's speed, until a word from the ground replaces it.
    private var lastAloft: FlightFix?
    /// The fix a newer one of the same run in the air is compared with (`isSurelyFlying`).
    private var aloftSince: FlightFix?
    /// The places the phone was last seen at on the ground, oldest first (`Sighting`).
    private var sightings: [Sighting] = []
    private var sightingsSavedAt = Date.distantPast
    /// A position with no speed that would mean the flight is over, waiting for a second one from
    /// the same place (`saysLanded`).
    private var landingHint: (point: FlightCoordinate, time: Date)?
    /// When the phone turned up on the ground somewhere only a plane could have taken it, with
    /// nothing heard on the way (`crossedByAir`).
    private var crossedAt: Date?

    /// A flight taken for over, kept a while in case its plane is still in the air: late, with the
    /// landing gone by on the clock alone, or put down by a reading that was wrong.
    private struct Finished: Codable {
        var plan: FlightPlan
        var at: Date
        var byClock: Bool
    }

    private init() {
        plan = Self.storedPlan()
        Self.retireAirportQuestionIfOld(now: Date())
        if plan == nil { airportQuestion = Self.pendingAirportQuestion() }
        lastAloft = Self.stored(FlightFix.self, Self.lastAloftKey)
        sightings = Self.stored([Sighting].self, Self.sightingsKey) ?? []
        #if DEBUG
        if let demo = Self.demoPlan() { plan = demo }
        let arguments = ProcessInfo.processInfo.arguments
        // "-flightDetected": in the air with the mode off (declined, or the switch off), for a
        // simulator that reports no speed. "-flightStarted": turned on by itself, as the first fix
        // in cruise does it, with the dialog that asks whether to keep it.
        if arguments.contains("-flightDetected") || arguments.contains("-flightStarted") {
            let fix = FlightFix(latitude: 41.5, longitude: -84, altitude: 11_200, speed: 245, course: 80, time: Date())
            lastAloft = fix
            if arguments.contains("-flightStarted") {
                var started = FlightPlan(origin: Airports.airport(code: "LAX")?.place, destination: nil, departure: Date(),
                                         arrival: nil, anchor: nil, holdUntil: nil, detected: true, startedItself: true)
                Self.takeFirstFix(fix, into: &started)
                plan = started
            }
        }
        // "-flightLost LAX": last seen at that airport an hour and a half ago, and nothing since.
        if let index = arguments.firstIndex(of: "-flightLost"), arguments.indices.contains(index + 1),
           let airport = Airports.airport(code: arguments[index + 1]) {
            debugLostContact = LastGround(place: airport.place, seenAt: Date().addingTimeInterval(-90 * 60), atAirport: true)
        }
        // "-flightNoSignal": airplane mode, with no network and no answer to where the phone is.
        if arguments.contains("-flightNoSignal") { debugOutOfReach = true }
        // "-flightAtAirport LAX": the question as settling at that airport raises it.
        if let index = arguments.firstIndex(of: "-flightAtAirport"), arguments.indices.contains(index + 1),
           let airport = Airports.airport(code: arguments[index + 1]) {
            airportQuestion = AirportQuestion(airport: airport.place, seenAt: Date())
        }
        // "-flightVisitAt LAX": iOS reporting that the phone has settled at that airport, as a
        // visit does, so the banner's wait can be read with "-dumpNotifications".
        if let index = arguments.firstIndex(of: "-flightVisitAt"), arguments.indices.contains(index + 1),
           let airport = Airports.airport(code: arguments[index + 1]) {
            DispatchQueue.main.async { [weak self] in
                self?.noteArrival(at: airport.place.coordinate, accuracy: 50, settled: true)
            }
        }
        // "-flightWaiting": on with nothing typed, as the one-tap start leaves it. With
        // "-flightSearching", a minute and a half into looking for the plane.
        if arguments.contains("-flightWaiting") {
            plan = FlightPlan(origin: Airports.airport(code: "SNA")?.place, destination: nil, departure: Date(),
                              arrival: nil, anchor: nil, holdUntil: nil, detected: true, waitingSince: Date())
            if arguments.contains("-flightSearching") {
                searchingSince = Date().addingTimeInterval(-95)
                // A simulator always knows where it is; in airplane mode in the air a phone does not.
                ignoresKnownPosition = true
            }
        }
        // "-flightFollowed 58,-30,70": a flight nobody typed, found by GPS a minute ago at that
        // latitude and longitude on that heading, for a simulator whose fixes carry no speed.
        if let index = arguments.firstIndex(of: "-flightFollowed"), arguments.indices.contains(index + 1) {
            let parts = arguments[index + 1].split(separator: ",").compactMap { Double($0) }
            if parts.count == 3 {
                let found = Date().addingTimeInterval(-60)
                plan = FlightPlan(origin: nil, destination: nil, departure: found.addingTimeInterval(-40 * 60), arrival: nil,
                                  anchor: FlightFix(latitude: parts[0], longitude: parts[1], altitude: 11_280, speed: 247,
                                                    course: parts[2], time: found),
                                  holdUntil: nil, detected: true, everAloft: true)
            }
        }
        // "-flightLocationProblem off|approximate": what the page says when the GPS is not allowed.
        if let index = arguments.firstIndex(of: "-flightLocationProblem"), arguments.indices.contains(index + 1) {
            debugLocationProblem = arguments[index + 1] == "approximate" ? .approximate : .off
        }
        // "-flightPaused": whatever flight the other arguments set up, paused.
        if arguments.contains("-flightPaused") { plan?.pausedAt = Date().addingTimeInterval(-10 * 60) }
        #endif
        status = status(at: Date())
        offer = currentOffer(at: Date(), starting: true)
        // "Erase Everything" removes the stored flight, the places seen and the last word from the
        // air, and this object went on holding its copies: a flight under way stayed on the Adhan
        // tab, and the next fix wrote the places back to the storage just emptied (2026-12-25).
        // `queue: nil`: on the erasing thread, which is main, before anything reads this again.
        erasedObserver = NotificationCenter.default.addObserver(
            forName: Settings.contentErasedNotification, object: nil, queue: nil
        ) { [weak self] _ in self?.forgetEverything() }
    }

    private var erasedObserver: NSObjectProtocol?

    /// Everything this object remembers of flights and places, dropped: the storage under it was erased.
    private func forgetEverything() {
        stopStatusTimer()
        plan = nil
        timeline = nil
        landingHint = nil
        lastFix = nil
        lastAloft = nil
        aloftSince = nil
        lastPosition = nil
        crossedAt = nil
        touchdown = nil
        sightings = []
        sightingsSavedAt = .distantPast
        if airportQuestion != nil { airportQuestion = nil }
        if arrival != nil { arrival = nil }
        if searchingSince != nil { searchingSince = nil }
        updateStatus()
    }

    private func updateStatus(now: Date = Date()) {
        let current = status(at: now)
        if current != status { status = current }
        matchTravelingMode(now: now)
        updateOffer(now: now)
    }

    private func updateOffer(now: Date = Date()) {
        let current = currentOffer(at: now)
        if current != offer { offer = current }
    }

    /// Traveling Mode goes with the flight (Abu, 2026-12-21: "On flight mode shouldn't it also be
    /// traveling mode too?"): on with the takeoff, once, so turning it off by hand in the air
    /// stands. A flight that turns out to be still at the gate takes back what it turned on.
    private func matchTravelingMode(now: Date) {
        guard Settings.isAppProcess, var plan, !plan.isPaused else { return }
        let flying = status == .inFlight || (plan.isWaiting && seemsAirborne(at: now))
        if flying, plan.turnedTravelOn == nil {
            plan.turnedTravelOn = settings.turnOnTravelingModeForFlight()
            storeQuietly(plan)
        } else if status == .upcoming, plan.turnedTravelOn != nil, plan.everAloft != true {
            if plan.turnedTravelOn == true { settings.turnOffTravelingModeAfterFlight() }
            plan.turnedTravelOn = nil
            storeQuietly(plan)
        }
    }

    // MARK: - Reading

    func status(at now: Date = Date()) -> Status {
        guard let plan else { return .off }
        if plan.isPaused { return .paused }
        if plan.isWaiting { return .waiting }
        if now < plan.takeoff { return .upcoming }
        return .inFlight
    }

    /// The timeline, rebuilt first if the plan or the calculation settings moved under it. The
    /// scheduler and the screens both come through here, so they can never disagree.
    @discardableResult
    func currentTimeline() -> FlightTimeline? {
        guard let plan, !plan.isWaiting, !plan.isPaused else {
            if timeline != nil { timeline = nil }
            return nil
        }
        let signature = settings.flightPrayerRules(on: plan.takeoff).signature
        if let timeline, timeline.plan.route == plan.route, timeline.rulesSignature == signature { return timeline }
        let built = FlightTimeline.build(plan: plan, settings: settings)
        if timeline != built { timeline = built }
        return built
    }

    /// Where the phone last was on the ground, as a flight's origin: the airport it was at or near,
    /// or failing one the place itself under the app's own name for it. Nil with no location at all.
    func lastKnownPlace() -> FlightPlace? {
        if let airport = airportQuestion?.airport { return airport }
        if let ground = lastGround() { return ground.place }
        // Never seen by this build: the app's own place, unless that is already the sky.
        guard lastAloft == nil, let here = settings.currentLocation, here.latitude != 1000, here.longitude != 1000 else { return nil }
        let point = FlightCoordinate(latitude: here.latitude, longitude: here.longitude)
        if let airport = Airports.nearest(to: point, within: Self.airportReach) { return airport.place }
        return FlightPlace.place(named: here.displayCity, latitude: here.latitude, longitude: here.longitude,
                                 country: settings.currentCountryCode)
    }

    /// Whether the flight says what Traveling Mode is, and the distance from home does not
    /// (`Settings.checkIfTraveling`): from the takeoff until the landing. Paused on the way too: the
    /// last place on record is then still the city left behind, and "you are back home" would be said
    /// over the ocean. And just landed, until that place has caught up (`touchdown`).
    var holdsTravelingMode: Bool {
        guard let plan else { return awaitsLandedPlace }
        if plan.isPaused { return plan.turnedTravelOn != nil }
        return status(at: Date()) == .inFlight || (plan.isWaiting && plan.turnedTravelOn != nil)
    }

    /// Where the flight that just ended came down. The app's own place follows seconds later, once the
    /// new city has a name, and until then the distance from home is the old city's: "You are back in
    /// Irvine" was said in New York (seen 2026-12-22).
    private var touchdown: (point: FlightCoordinate, at: Date)?

    private var awaitsLandedPlace: Bool {
        guard let touchdown, abs(Date().timeIntervalSince(touchdown.at)) < 10 * 60,
              let here = settings.currentLocation, here.latitude != 1000, here.longitude != 1000 else { return false }
        return FlightGeometry.distance(from: FlightCoordinate(latitude: here.latitude, longitude: here.longitude),
                                       to: touchdown.point) > 50_000
    }

    /// How far from its city an airport can be and still be the one the phone would fly from.
    private static let airportReach = 60_000.0

    /// Where the phone was last seen on the ground, and when (Abu, 2026-12-21: "If I was at an
    /// airport last I touched the app and then I'm flying and I turn on flight mode manually u
    /// should be able to guess/assume that the last place I was at was my departure airport").
    ///
    /// The airport it stood at counts for as long as it has not been seen away from it since: the
    /// last word before a takeoff is often from the runway's far end, or a cell tower beyond it.
    func lastGround() -> LastGround? {
        #if DEBUG
        if let debugLostContact { return debugLostContact }
        #endif
        guard let last = sightings.last else { return nil }
        let home = settings.homeLocation.map { FlightCoordinate(latitude: $0.latitude, longitude: $0.longitude) }
        for sighting in sightings.reversed() {
            guard last.time.timeIntervalSince(sighting.time) < 6 * 60 * 60,
                  FlightGeometry.distance(from: sighting.coordinate, to: last.coordinate) < 15_000 else { break }
            // At home is at home, however near the runway: no signal there is not a flight.
            if let home, FlightGeometry.distance(from: home, to: sighting.coordinate) < 1_500 { continue }
            if sighting.accuracy <= 3_000,
               let airport = Airports.nearest(to: sighting.coordinate, within: 4_000), airport.size != "S" {
                return LastGround(place: airport.place, seenAt: last.time, atAirport: true)
            }
        }
        if let airport = Airports.nearest(to: last.coordinate, within: Self.airportReach) {
            return LastGround(place: airport.place, seenAt: last.time, atAirport: false)
        }
        guard !last.city.isEmpty else { return nil }
        return LastGround(place: .place(named: last.city, latitude: last.latitude, longitude: last.longitude, country: last.country),
                          seenAt: last.time, atAirport: false)
    }

    // MARK: - In the air, or not

    /// How long a fix in the air goes on saying the phone is in the air.
    private static let aloftHolds: TimeInterval = 30 * 60

    /// The newest fix in the air, while it is recent enough to follow.
    private func recentAloft(at now: Date, within age: TimeInterval = 20 * 60) -> FlightFix? {
        lastAloft.flatMap { now.timeIntervalSince($0.time) <= age ? $0 : nil }
    }

    /// Last seen at an airport a while ago, no position of any kind since, and no signal: the phone
    /// in airplane mode somewhere over the way. Not proof, so nothing turns itself on for it; it is
    /// enough to stop asking "when do you leave?" of somebody who has left.
    private func lostContact(at now: Date) -> LastGround? {
        #if DEBUG
        if let debugLostContact { return debugLostContact }
        #endif
        guard let last = sightings.last else { return nil }
        let quiet = now.timeIntervalSince(max(last.time, lastPositionAt ?? .distantPast))
        guard quiet >= 15 * 60, quiet < 18 * 60 * 60,
              isOutOfReach(at: now),
              let ground = lastGround(), ground.atAirport else { return nil }
        return ground
    }

    /// Nothing says where the phone is: no network of any kind, or a search that has found nothing.
    private func isOutOfReach(at now: Date) -> Bool {
        #if DEBUG
        if let debugOutOfReach { return debugOutOfReach }
        #endif
        return !Settings.isOnline || lookingForGPS(at: now) >= 45
    }

    /// `takeoffGuess` for a phone never seen at the airport: location is allowed only while the app is
    /// open, and it was last open at home. Hours of nothing and no signal now is no proof of a flight
    /// (so nothing asks or turns itself on for it), but somebody setting one up like that is on it.
    /// Two hours from there to the sky, and half an hour up at the least.
    private func unseenTakeoffGuess(at now: Date) -> Date? {
        guard let last = sightings.last else { return nil }
        let quiet = now.timeIntervalSince(max(last.time, lastPositionAt ?? .distantPast))
        guard quiet >= 60 * 60, quiet < 18 * 60 * 60, isOutOfReach(at: now) else { return nil }
        return min(max(last.time.addingTimeInterval(2 * 60 * 60), now.addingTimeInterval(-16 * 60 * 60)),
                   now.addingTimeInterval(-30 * 60))
    }

    /// Whether this phone is most likely in the air now: a recent fix says so, or everything but a
    /// fix does (`lostContact`).
    func seemsAirborne(at now: Date = Date()) -> Bool {
        recentAloft(at: now, within: Self.aloftHolds) != nil || lostContact(at: now) != nil
    }

    /// When the wheels left the ground, as near as the phone can tell with no fix to work back
    /// from: twenty-five minutes after it was last seen at the airport (doors, taxi and the queue).
    /// Nil on the ground, where the flight has yet to leave.
    func takeoffGuess(at now: Date = Date()) -> Date? {
        if let plan, plan.everAloft == true { return plan.takeoff }
        if let fix = recentAloft(at: now, within: Self.aloftHolds) {
            let ground = lastGround()
            return Self.takeoff(workedBackFrom: fix, origin: ground?.place, seenAt: ground?.seenAt).time
        }
        guard let ground = lostContact(at: now) else { return unseenTakeoffGuess(at: now) }
        let guess = ground.seenAt.addingTimeInterval(25 * 60)
        return min(max(guess, now.addingTimeInterval(-16 * 60 * 60)), now.addingTimeInterval(-5 * 60))
    }

    /// `starting` is `init`, which must not reach for `Settings` (see `storedPlan`): the one case
    /// that needs it waits for the first `refresh`.
    private func currentOffer(at now: Date, starting: Bool = false) -> Offer? {
        guard plan == nil else { return nil }
        if recentAloft(at: now, within: Self.aloftHolds) != nil { return .flying }
        if Self.endedPlan(at: now) != nil { return .ended }
        if let question = airportQuestion {
            return lostContact(at: now) == nil ? .airport(question.airport) : .lost(question.airport)
        }
        // Asked whether Automatic is on or off, like the question at an airport: a card on a tab already
        // open sends nothing and changes nothing (Abu, 2026-12-24).
        guard !starting, Settings.isAppProcess,
              now.timeIntervalSince1970 > UserDefaults.standard.double(forKey: Self.lostDeclinedKey),
              !hasJustLanded(at: now),
              let ground = lostContact(at: now) else { return nil }
        return .lost(ground.place)
    }

    /// Notes a place the phone was seen at on the ground, and puts away whatever said it was flying.
    private func noteGround(at point: FlightCoordinate, accuracy: Double, time: Date) {
        if let last = sightings.last, time < last.time { return }
        if let last = sightings.last, Self.crossedByAir(from: last, to: point, at: time) { crossedAt = time }
        if crossedAt == time || lastAloft != nil { noteLanding(at: time) }
        if let landed = arrival, landed.adopted {
            // Where it landed was taken on trust, and this is the phone's own word.
            let isThere = landed.place.map { FlightGeometry.distance(from: point, to: $0.coordinate) < 150_000 } ?? false
            arrival = Arrival(place: isThere ? landed.place : nil, at: landed.at)
        }
        let here = settings.currentLocation.flatMap { place -> Location? in
            let known = FlightCoordinate(latitude: place.latitude, longitude: place.longitude)
            return FlightGeometry.distance(from: known, to: point) < 30_000 && !place.city.contains("(") ? place : nil
        }
        let sighting = Sighting(latitude: point.latitude, longitude: point.longitude, accuracy: accuracy, time: time,
                                city: here?.displayCity ?? "", country: here == nil ? "" : settings.currentCountryCode)
        var moved = true
        if let last = sightings.last, FlightGeometry.distance(from: last.coordinate, to: point) < 1_000 {
            moved = false
            // The same place: seen later, and kept as sharply as it was ever seen.
            var kept = last.accuracy <= accuracy ? last : sighting
            kept.time = time
            if kept.city.isEmpty { kept.city = sighting.city; kept.country = sighting.country }
            sightings[sightings.count - 1] = kept
        } else {
            sightings.append(sighting)
        }
        // Two days and a dozen places are more than any trip to an airport needs.
        sightings.removeAll { time.timeIntervalSince($0.time) > 48 * 60 * 60 }
        if sightings.count > 12 { sightings.removeFirst(sightings.count - 12) }
        if moved || abs(time.timeIntervalSince(sightingsSavedAt)) >= 120 {
            sightingsSavedAt = time
            Self.save(sightings, Self.sightingsKey)
        }
        let defaults = UserDefaults.standard
        if defaults.object(forKey: Self.finishedKey) != nil { defaults.removeObject(forKey: Self.finishedKey) }
        if lastAloft != nil || defaults.object(forKey: Self.endedPlanKey) != nil || defaults.object(forKey: Self.startDeclinedKey) != nil {
            // Down again: a flight ended by hand is over, and the next one may turn itself on.
            lastAloft = nil
            aloftSince = nil
            for key in [Self.lastAloftKey, Self.endedPlanKey, Self.startDeclinedKey] { defaults.removeObject(forKey: key) }
            if settings.flightAskSnoozedUntil != 0 { settings.flightAskSnoozedUntil = 0 }
        }
    }

    /// Whether only a plane covers the way from one place on the ground to another in the time: faster
    /// than any train from door to door, or a very long way at a motorway's pace. From an airport's own
    /// terminals less is enough; from anywhere else it may be the fast train to the airport.
    private static func crossedByAir(from last: Sighting, to point: FlightCoordinate, at time: Date) -> Bool {
        let distance = FlightGeometry.distance(from: last.coordinate, to: point)
        let elapsed = time.timeIntervalSince(last.time)
        guard distance > 150_000, elapsed > 0 else { return false }
        let pace = distance / elapsed
        if pace > 90 || (distance > 700_000 && pace > 25) { return true }
        guard pace > 15, last.accuracy <= 3_000, let airport = Airports.nearest(to: last.coordinate, within: 4_000) else { return false }
        return airport.size != "S"
    }

    private func noteLanding(at time: Date) {
        UserDefaults.standard.set(time.timeIntervalSince1970, forKey: Self.landedKey)
    }

    /// Off a plane within the last hour and a half. At an airport then, the phone is on its way out
    /// or to another gate, and "Flying Today?" is a question about the flight that just ended. Still
    /// there after that, it is a connection.
    private func hasJustLanded(at time: Date) -> Bool {
        let since = time.timeIntervalSince1970 - UserDefaults.standard.double(forKey: Self.landedKey)
        return since >= 0 && since < 90 * 60
    }

    private func noteAloft(_ fix: FlightFix) {
        if sightings.isEmpty, lastAloft == nil, let here = settings.currentLocation, here.latitude != 1000, here.longitude != 1000 {
            // The first this build hears is from the air. The app's own place is still the ground's
            // word at this moment: the location pipeline commits this fix right after.
            noteGround(at: FlightCoordinate(latitude: here.latitude, longitude: here.longitude), accuracy: 3_000,
                       time: min(Settings.lastLocationFixAt ?? fix.time, fix.time))
        }
        lastAloft = fix
        Self.save(fix, Self.lastAloftKey)
    }

    private static func stored<Value: Decodable>(_ type: Value.Type, _ key: String) -> Value? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    private static func save<Value: Encodable>(_ value: Value, _ key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    // Raw keys in the standard defaults, like the airport question's below: this device only.
    private static let sightingsKey = "flightGroundSightings"
    private static let lastAloftKey = "flightLastAloft"
    private static let endedPlanKey = "flightEndedPlan"
    private static let lostDeclinedKey = "flightLostDeclinedUntil"
    private static let finishedKey = "flightFinished"
    /// Ended by hand in the air: nothing turns itself on until then, or until the phone is down.
    private static let startDeclinedKey = "flightStartDeclinedUntil"
    private static let landedKey = "flightLandedAt"

    /// A flight ended by hand in the air, until it is due to land: what Turn On brings back.
    private static func endedPlan(at now: Date) -> FlightPlan? {
        guard let plan = stored(FlightPlan.self, endedPlanKey) else { return nil }
        // The last twenty minutes are when somebody already on the ground ends a flight by hand.
        return now < plan.landing.addingTimeInterval(-20 * 60) ? plan : nil
    }

    /// The flight the clock has just ended, with nothing heard from the ground since, for somebody who
    /// turns Flight Mode on again: the plane is late, and its landing is still ahead.
    private static func latePlan(at now: Date) -> FlightPlan? {
        guard let last = stored(Finished.self, finishedKey), last.byClock, now.timeIntervalSince(last.at) < 90 * 60 else { return nil }
        var plan = last.plan
        plan.setLandingAhead(of: now)
        return plan
    }

    /// The flight taken for over, if this fix in the air is still that flight: on its way, or circling
    /// where it lands. Heading away from there it is the next one.
    private static func unfinishedPlan(seenIn fix: FlightFix) -> FlightPlan? {
        guard let last = stored(Finished.self, finishedKey) else { return nil }
        let since = fix.time.timeIntervalSince(last.at)
        guard since > -60, since < (last.byClock ? 90 : 30) * 60 else { return nil }
        guard let destination = last.plan.destination else { return last.plan }
        let left = FlightGeometry.distance(from: fix.coordinate, to: destination.coordinate)
        let toward = FlightGeometry.bearing(from: fix.coordinate, to: destination.coordinate)
        let off = fix.course.map { abs(($0 - toward + 540).truncatingRemainder(dividingBy: 360) - 180) } ?? 0
        return left < 100_000 || (left < 300_000 && off < 100) || isOnTheWay(fix, of: last.plan) ? last.plan : nil
    }

    // MARK: - Starting, changing, ending

    /// A flight typed into the form, or the form's changes to the one under way (the form starts
    /// from the plan it is changing, so a fix already taken in the air travels with it).
    func begin(_ newPlan: FlightPlan, now: Date = Date()) {
        clearQuestion()
        arrival = nil
        forgetEndedPlan()
        store(joiningTheAir(newPlan, at: now).withFreshEstimate())
        askForFix(now: now)
    }

    /// "Turn On Flight Mode", with nothing typed. If the phone already knows it is in the air the
    /// flight follows that fix at once; otherwise it starts from where the phone was last seen on
    /// the ground (or from `origin`, when the traveler chose one) and waits for the first fix in
    /// the air. A flight ended by hand on the way is picked up where it was, details and all.
    func turnOn(from origin: FlightPlace? = nil, now: Date = Date()) {
        let ended = Self.endedPlan(at: now) ?? Self.latePlan(at: now)
        let question = airportQuestion
        if let code = question?.airport.code {
            // Said yes here: its banner is wanted, however often it went unanswered before.
            var ignored = Self.ignoredAirports()
            if ignored.removeValue(forKey: code) != nil {
                UserDefaults.standard.set(ignored, forKey: Self.ignoredAirportsKey)
            }
        }
        // Read before the question is cleared: the airport it asks about is the first answer.
        let ground = lastGround()
        let from = origin ?? lastKnownPlace()
        clearQuestion()
        arrival = nil
        forgetEndedPlan()
        if origin == nil, var plan = ended {
            plan.pausedAt = nil
            plan.startedItself = nil
            plan.turnedTravelOn = nil
            store(joiningTheAir(plan, at: now).withFreshEstimate())
            askForFix(now: now)
            return
        }
        var plan = FlightPlan(origin: from, destination: nil, departure: now, arrival: nil,
                              anchor: nil, holdUntil: nil, detected: true,
                              originSeenAt: question?.seenAt ?? ground?.seenAt ?? Settings.lastLocationFixAt ?? now,
                              waitingSince: now)
        if origin != nil { plan.originIsTheirs = true }
        store(joiningTheAir(plan, at: now))
        // The sooner a fix arrives, the sooner there is a board.
        askForFix(now: now)
    }

    /// The plan with the newest fix in the air already in it, when there is one: turned on, or
    /// typed in, by somebody whose phone has just seen the plane move.
    private func joiningTheAir(_ plan: FlightPlan, at now: Date) -> FlightPlan {
        guard let fix = recentAloft(at: now), plan.anchor.map({ $0.time < fix.time }) ?? true else { return plan }
        // A flight typed for later is not this one, unless this is its way.
        guard plan.isWaiting || plan.departure < now.addingTimeInterval(45 * 60) || Self.isOnTheWay(fix, of: plan) else { return plan }
        var plan = plan
        if plan.isWaiting, plan.everAloft != true {
            Self.takeFirstFix(fix, into: &plan)
        } else {
            Self.reanchor(&plan, on: fix)
        }
        return plan
    }

    /// "Not Now" on the card about an airport (at it, or last seen at it). An airport turned down
    /// twice is not asked about again: someone works there, or lives beside it. Being seen in the
    /// air is another matter, and this answer says nothing about it.
    func declineOffer(now: Date = Date()) {
        let defaults = UserDefaults.standard
        if let airport = airportQuestion?.airport {
            var declined = Self.declinedAirports()
            declined[airport.code, default: 0] += 1
            defaults.set(declined, forKey: Self.declinedAirportsKey)
        }
        defaults.set(now.addingTimeInterval(12 * 60 * 60).timeIntervalSince1970, forKey: Self.lostDeclinedKey)
        clearQuestion()
        updateOffer(now: now)
    }

    /// "Keep On" in the dialog that follows a flight Flight Mode turned on by itself.
    func keepAutomaticStart() {
        guard var plan, plan.startedItself == true else { return }
        plan.startedItself = nil
        storeQuietly(plan)
    }

    /// "Turn Off" in that dialog. Nothing turns itself on again for the rest of this flight; the
    /// card stays on the Adhan tab for as long as the phone is in the air.
    func revertAutomaticStart() {
        guard plan?.startedItself == true else { return }
        finish(.byHand)
    }

    /// Automatic has been turned off: a banner still waiting out its stay is taken back, and the card stays.
    func automaticTurnedOff() {
        let defaults = UserDefaults.standard
        guard let due = airportBannerDue, due > Date() else { return }
        settings.cancelFlightSuggestion()
        defaults.removeObject(forKey: Self.airportBannerDueKey)
    }

    private func clearQuestion() {
        if airportQuestion != nil { airportQuestion = nil }
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: Self.pendingAirportKey)
        // Answered, or overtaken: a banner still waiting out the stay has nothing left to ask.
        if defaults.object(forKey: Self.airportBannerDueKey) != nil {
            if Date().timeIntervalSince1970 < defaults.double(forKey: Self.airportBannerDueKey) {
                settings.cancelFlightSuggestion()
            }
            defaults.removeObject(forKey: Self.airportBannerDueKey)
        }
        defaults.removeObject(forKey: Self.airportVisitKey)
        defaults.removeObject(forKey: Self.airportSureKey)
    }

    private func forgetEndedPlan() {
        for key in [Self.endedPlanKey, Self.lostDeclinedKey, Self.finishedKey, Self.startDeclinedKey] {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    /// When a plane now at `fix` left `origin`, worked back from the distance: a climb covers
    /// ground slower than the cruise the fix was taken in. `possible` is false when the phone was
    /// still seen at the origin too recently for any plane to have covered it.
    static func takeoff(workedBackFrom fix: FlightFix, origin: FlightPlace?, seenAt: Date?) -> (time: Date, possible: Bool) {
        let latest = fix.time.addingTimeInterval(-60)
        guard let origin else { return (latest, true) }
        let distance = FlightGeometry.distance(from: origin.coordinate, to: fix.coordinate)
        let takeoff = fix.time.addingTimeInterval(-max(60, distance / max(fix.speed * 0.9, 150)))
        guard let seenAt, seenAt > takeoff else { return (takeoff, true) }
        // Still on the ground there later than that: either the flight was quicker (it left at
        // `seenAt` at the earliest), or this is not where it came from.
        guard fix.time.timeIntervalSince(seenAt) >= distance / 330 else { return (latest, false) }
        return (min(seenAt, latest), true)
    }

    /// The first fix in the air of a flight nobody typed: it becomes the anchor, and the takeoff
    /// is worked back from how far the fix is from the origin. An origin the aircraft could not
    /// have come from in the time (the phone's last place was stale) is dropped, and the route
    /// then starts at the fix; one the traveler chose is kept whatever the clock says.
    static func takeFirstFix(_ fix: FlightFix, into plan: inout FlightPlan) {
        plan.anchor = fix
        plan.everAloft = true
        plan.waitingSince = nil
        plan.detected = true
        plan.holdUntil = nil
        let theirs = plan.originIsTheirs == true
        let worked = takeoff(workedBackFrom: fix, origin: plan.origin, seenAt: theirs ? nil : plan.originSeenAt)
        if !worked.possible { plan.origin = nil }
        plan.departure = worked.time
        plan.departureIsGuess = true
    }

    /// A fix in the air for a flight that has a timetable: the route passes through it from now on.
    /// The first one also checks the timetable's takeoff, which may have been typed wrong, guessed,
    /// or missed by an hour on the taxiway.
    static func reanchor(_ plan: inout FlightPlan, on fix: FlightFix) {
        let first = plan.anchor == nil
        let early = fix.time <= plan.takeoff
        if first || early {
            let worked = takeoff(workedBackFrom: fix, origin: plan.origin, seenAt: nil).time
            if early || plan.departureIsGuess == true {
                plan.setTakeoff(worked)
            } else if let origin = plan.origin, worked > plan.takeoff.addingTimeInterval(15 * 60),
                      FlightGeometry.distance(from: origin.coordinate, to: fix.coordinate) < 1_500_000 {
                // Too close to home to have left when the ticket said: it left late.
                plan.holdUntil = worked
            }
        }
        plan.anchor = fix
        plan.everAloft = true
        plan.waitingSince = nil
        plan = plan.withFreshEstimate()
    }

    /// Whether a fix lies along a flight's own way: how a plane already in the air is told to be
    /// the one typed in for later (the time was wrong), and not some other flight before it.
    static func isOnTheWay(_ fix: FlightFix, of plan: FlightPlan) -> Bool {
        guard let origin = plan.origin, let destination = plan.destination, let detour = plan.detour(through: fix.coordinate) else { return false }
        let whole = FlightGeometry.distance(from: origin.coordinate, to: destination.coordinate)
        guard detour < whole * 0.12 + 100_000 else { return false }
        guard let course = fix.course else { return true }
        let toward = FlightGeometry.bearing(from: fix.coordinate, to: destination.coordinate)
        let off = abs((course - toward + 540).truncatingRemainder(dividingBy: 360) - 180)
        return off < 60
    }

    // MARK: One airport at a time, on the flight that is on

    /// Where it leaves from, chosen on the card. Whatever was worked out from the old airport is
    /// worked out again; what the traveler typed stands.
    func choose(origin place: FlightPlace, now: Date = Date()) {
        guard var plan else { return }
        plan.origin = place
        plan.originIsTheirs = true
        if let anchor = plan.anchor, plan.departureIsGuess == true {
            plan.setTakeoff(Self.takeoff(workedBackFrom: anchor, origin: place, seenAt: nil).time)
        }
        store(plan.withFreshEstimate())
    }

    /// Where it lands, or nil to go back to following the course being flown.
    ///
    /// A flight still waiting to be found has no timetable, so one is made for it: in the air it left
    /// about when the phone was last heard from (`takeoffGuess`). False on the ground, where only the
    /// traveler knows when it leaves; the form asks.
    @discardableResult
    func choose(destination place: FlightPlace?, now: Date = Date()) -> Bool {
        guard var plan else { return false }
        if place != nil, plan.isWaiting {
            guard let guess = takeoffGuess(at: now) else { return false }
            plan.destination = place
            plan.leftInTheAir(around: guess, now: now)
        }
        plan.destination = place
        plan.arrival = nil
        plan.arrivalIsEstimate = nil
        if plan.isWaiting { plan.waitingSince = now }
        store(plan.withFreshEstimate())
        askForFix(now: now)
        return true
    }

    /// Where the aircraft is now, as the app's own place would be written: for the Qibla compass,
    /// which would otherwise point from the city left behind. Nil on the ground. Held for ten seconds
    /// (two kilometres): a compass asks several times for each reading, ten times a second.
    func aircraftLocation(at now: Date = Date()) -> Location? {
        guard status == .inFlight, let timeline else { return nil }
        if let held = heldAircraft, held.plan == timeline.plan, abs(now.timeIntervalSince(held.at)) < 10 { return held.location }
        guard let place = timeline.reading(at: timeline.lastMomentAloft(at: now))?.coordinate else { return nil }
        let location = Location(city: String(localized: "In the air"), latitude: place.latitude, longitude: place.longitude)
        heldAircraft = (now, timeline.plan, location)
        return location
    }

    private var heldAircraft: (at: Date, plan: FlightPlan, location: Location)?

    // MARK: Pause (Abu, 2026-12-21: "Have an option to pause flight mode rather than end it")

    /// Everything goes back to the ground's own times, and the flight is kept: its airports, its
    /// times and the last fix. Resumed, it carries on from the newest one.
    func pause(now: Date = Date()) {
        guard var plan, !plan.isPaused else { return }
        plan.pausedAt = now
        plan.startedItself = nil
        store(plan)
        settings.fetchPrayerTimes(force: true, notification: true)
    }

    func resume(now: Date = Date()) {
        guard var plan, plan.isPaused else { return }
        plan.pausedAt = nil
        // Lost for as long as it was paused: a course followed that long ago is no longer the plane's.
        if !plan.hasDestination, now > plan.landing {
            plan.anchor = nil
            plan.waitingSince = now
        }
        store(joiningTheAir(plan, at: now).withFreshEstimate())
        askForFix(now: now)
        settings.fetchPrayerTimes(force: true, notification: true)
    }

    /// Ends the flight: by hand (`arrived` false), or because its landing time has passed.
    func end(arrived: Bool) {
        finish(arrived ? .clock : .byHand)
    }

    /// `seenAt`: where the phone is, for an ending that carries no fix of its own.
    private func finish(_ ending: Ending, seenAt: FlightCoordinate? = nil) {
        guard let finished = plan else { return }
        let now = Date()
        let hadFlown = finished.everAloft == true || finished.anchor != nil
        // In the air by its timetable, and nothing from the ground has said otherwise since: an aisle
        // seat, where the GPS never reached. (On the ground a position clears it within the minute.)
        let flyingByTheClock = status(at: now) == .inFlight && lastPositionAt.map { $0 < finished.takeoff } ?? true
        plan = nil
        timeline = nil
        landingHint = nil
        settings.flightPlanData = Data()
        FlightWidgetFeed.mirror(Data(), in: settings.appGroupUserDefaults)
        settings.reloadWidgets(deferred: true)
        stopStatusTimer()
        if searchingSince != nil { searchingSince = nil }
        switch ending {
        case .expired:
            // On for a day with no fix in the air: nothing to say, and nothing was changed.
            break
        case .byHand:
            // No airport asks for the rest of the day. Ended in the air, the next fix would also turn it
            // straight back on. (Ended at the gate it may: that was no answer about being in the air.)
            let until = now.addingTimeInterval(12 * 60 * 60).timeIntervalSince1970
            settings.flightAskSnoozedUntil = until
            if hadFlown || flyingByTheClock || seemsAirborne(at: now) {
                UserDefaults.standard.set(until, forKey: Self.startDeclinedKey)
                if !finished.isWaiting { Self.save(finished, Self.endedPlanKey) }
            }
        case let .fix(fix):
            // The phone knows where it is, and the location pipeline commits that fix next.
            touchdown = (fix.coordinate, now)
            var place = Self.isWhereItLands(fix.coordinate, of: finished) ? finished.destination : nil
            if place == nil, hadFlown {
                place = Airports.nearest(to: fix.coordinate, within: Self.airportReach)?.place
            }
            let landed = Arrival(place: place, at: fix.time)
            arrival = landed
            if hadFlown || place != nil {
                noteLanding(at: fix.time)
                settings.notifyLanded(landed)
            }
            if hadFlown { Self.save(Finished(plan: finished, at: fix.time, byClock: false), Self.finishedKey) }
        case .clock:
            settleByClock(finished)
        }
        if finished.turnedTravelOn == true {
            var point = seenAt
            var isSettledLater = false
            switch ending {
            case let .fix(fix): point = fix.coordinate
            // `settleByClock` settles it with the place it decides on. The app's own place is still the
            // city left behind here, and measured from there every flight from home had just come home.
            case .clock: isSettledLater = finished.destination != nil
            case .byHand, .expired: break
            }
            if !isSettledLater { settings.settleTravelingModeAfterFlight(at: point, landed: point != nil) }
        }
        updateStatus(now: now)
        if case .expired = ending { return }
        settings.fetchPrayerTimes(force: true, notification: true)
    }

    /// Whether a point is where a flight lands: in reach of the destination, and not nearer to where it
    /// left from (Los Angeles to San Diego is 175 km, and a home between them is neither).
    private static func isWhereItLands(_ point: FlightCoordinate, of plan: FlightPlan) -> Bool {
        guard let destination = plan.destination else { return false }
        let left = FlightGeometry.distance(from: point, to: destination.coordinate)
        guard left < 150_000 else { return false }
        return plan.origin.map { left < FlightGeometry.distance(from: point, to: $0.coordinate) } ?? true
    }

    /// The landing time has passed and no fix on the ground has said so. Where is the phone?
    ///
    /// Its own word comes first: a fix since the landing means the phone is wherever that fix put
    /// it, the destination or not (a flight set up and never taken ends here, still at home, and
    /// must not be moved to another continent). Only with no fix at all, which is the passenger
    /// who opens the app in airplane mode on the taxiway, does the destination stand in, so the
    /// list and the notifications are the arrival city's from the first minute. One is asked for
    /// first, and given a few seconds.
    private func settleByClock(_ finished: FlightPlan) {
        guard let destination = finished.destination else { return }
        let landing = finished.landing
        // With a speed or without: at home the phone is on Wi-Fi, and that is its own word too. Only a
        // flight that was seen in the air doubts one that comes with no mobile signal from somewhere
        // else, which is what a cabin's Wi-Fi gives.
        let word = { [weak self] () -> FlightCoordinate? in
            guard let last = self?.lastPosition, last.time > landing.addingTimeInterval(-10 * 60),
                  last.isSure || finished.everAloft != true || Self.isWhereItLands(last.point, of: finished) else { return nil }
            return last.point
        }
        let decide = { [weak self] in
            guard let self, self.plan == nil else { return }
            if let point = word() {
                self.touchdown = (point, Date())
                let isThere = Self.isWhereItLands(point, of: finished)
                if finished.turnedTravelOn == true {
                    self.settings.settleTravelingModeAfterFlight(at: point, landed: isThere || finished.everAloft == true)
                }
                if isThere { self.noteLanding(at: Date()) }
                self.arrival = Arrival(place: isThere ? destination : nil, at: Date())
                return
            }
            self.noteLanding(at: Date())
            self.settings.adoptFlightDestination(destination)
            if finished.turnedTravelOn == true {
                self.settings.settleTravelingModeAfterFlight(at: destination.coordinate, landed: true)
            }
            self.arrival = Arrival(place: destination, adopted: true, at: Date())
            self.settings.fetchPrayerTimes(force: true, notification: true)
        }
        if word() != nil {
            decide()
            return
        }
        // Not known yet, and nothing is decided from the city left behind meanwhile.
        touchdown = (destination.coordinate, Date())
        Self.save(Finished(plan: finished, at: Date(), byClock: true), Self.finishedKey)
        settings.refreshLocationIfStale(olderThan: 0)
        DispatchQueue.main.asyncAfter(deadline: .now() + 8, execute: decide)
    }

    private func store(_ newPlan: FlightPlan) {
        plan = newPlan
        let data = (try? JSONEncoder().encode(newPlan)) ?? Data()
        settings.flightPlanData = data
        // The widgets read the same plan (`FlightWidgetFeed`), so their list is the board's. A
        // paused flight is no flight to them.
        FlightWidgetFeed.mirror(newPlan.isPaused ? Data() : data, in: settings.appGroupUserDefaults)
        currentTimeline()
        updateStatus()
        startStatusTimer()
        // The schedule changes whenever the flight does: its prayers in, the ground's out.
        settings.scheduleNotifications(deferred: true)
        settings.reloadWidgets(deferred: true)
    }

    /// A change that moves no prayer (a waiting plan's origin following the phone): saved, and
    /// nothing rescheduled.
    private func storeQuietly(_ newPlan: FlightPlan) {
        plan = newPlan
        let data = (try? JSONEncoder().encode(newPlan)) ?? Data()
        settings.flightPlanData = data
        FlightWidgetFeed.mirror(newPlan.isPaused ? Data() : data, in: settings.appGroupUserDefaults)
    }

    private static func storedPlan() -> FlightPlan? {
        // Read from the store itself, not through `Settings.shared` (the same key, `flightPlanData`):
        // this runs in `init`, and must not be what first builds `Settings` or be built from inside it.
        guard let data = UserDefaults.standard.data(forKey: "flightPlanData"), !data.isEmpty,
              let plan = try? JSONDecoder().decode(FlightPlan.self, from: data) else { return nil }
        // A flight whose landing is more than a day behind is over, whatever became of it.
        return plan.landing.timeIntervalSinceNow < -24 * 60 * 60 ? nil : plan
    }

    // The question asked at an airport outlives the process that asked it: the app is woken in the
    // background to ask, and may be gone by the time the notification is tapped. Kept in the
    // standard defaults under keys of its own (this device only, like the plan).
    private static let pendingAirportKey = "flightPendingAirport"
    private static let lastAirportQuestionKey = "flightLastAirportQuestionAt"
    private static let declinedAirportsKey = "flightDeclinedAirports"
    /// When the banner behind the question goes out (`airportDwell` after the phone settled);
    /// absent when none is owed.
    private static let airportBannerDueKey = "flightAirportBannerDue"
    /// Airports whose banner went out and was never answered, and how often.
    private static let ignoredAirportsKey = "flightIgnoredAirportBanners"
    /// The two things a banner has to have earned, about the question now standing. iOS itself
    /// has said the phone settled there (a visit: reported only after minutes of staying, and
    /// its end is reported too, so the banner can be taken back). And a reading has put the phone
    /// at the terminals beyond its own doubt (`isSurely`). A still fix with the app open gives the
    /// second but never the first: it cannot tell a wait at the gate from a stop at the lights,
    /// and once the app is closed nothing would say the phone had driven on.
    private static let airportVisitKey = "flightAirportVisit"
    private static let airportSureKey = "flightAirportSure"
    /// How long the question stands. It was four hours, "about as long as anyone waits at a gate",
    /// and was gone by the time a traveler who had boarded came looking for it (Abu, 2026-12-21: "I
    /// got the notification asking if I was going to fly but I never saw a section in the app").
    private static let airportQuestionLife: TimeInterval = 12 * 60 * 60
    /// How long the phone must have stayed at an airport before the banner goes out (Abu,
    /// 2026-12-12: "sometimes u give me a notification of me at an airport when im a couple miles
    /// away so only do that if ive been there for a while"). Half an hour outlasts a drop-off, a
    /// pick-up and a wait at the lights beside the runway, and is still well ahead of boarding.
    static let airportDwell: TimeInterval = 30 * 60
    /// How far from the airport a fix has to be before the phone has plainly left it.
    private static let airportLeftDistance = 5_000.0

    private static func declinedAirports() -> [String: Int] {
        (UserDefaults.standard.dictionary(forKey: declinedAirportsKey) as? [String: Int]) ?? [:]
    }

    private static func ignoredAirports() -> [String: Int] {
        (UserDefaults.standard.dictionary(forKey: ignoredAirportsKey) as? [String: Int]) ?? [:]
    }

    /// When the banner for the question now standing goes out, or went; nil when none is owed.
    var airportBannerDue: Date? {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: Self.airportBannerDueKey) != nil else { return nil }
        return Date(timeIntervalSince1970: defaults.double(forKey: Self.airportBannerDueKey))
    }

    private static func pendingAirportQuestion(now: Date = Date()) -> AirportQuestion? {
        let defaults = UserDefaults.standard
        guard let code = defaults.string(forKey: pendingAirportKey),
              now.timeIntervalSince1970 - defaults.double(forKey: lastAirportQuestionKey) < airportQuestionLife,
              now.timeIntervalSince1970 > defaults.double(forKey: "flightAskSnoozedUntil"),
              let airport = Airports.airport(code: code) else { return nil }
        return AirportQuestion(airport: airport.place,
                               seenAt: Date(timeIntervalSince1970: defaults.double(forKey: lastAirportQuestionKey)))
    }

    /// A question nobody answered in its time is over. If its banner had gone out by then,
    /// the airport is one whose banner was ignored: after two of those it keeps the card on the
    /// Adhan tab and sends no banner (someone works beside it, or prays near it).
    private static func retireAirportQuestionIfOld(now: Date) {
        let defaults = UserDefaults.standard
        guard let code = defaults.string(forKey: pendingAirportKey),
              now.timeIntervalSince1970 - defaults.double(forKey: lastAirportQuestionKey) >= airportQuestionLife else { return }
        if defaults.object(forKey: airportBannerDueKey) != nil,
           defaults.double(forKey: airportBannerDueKey) <= now.timeIntervalSince1970 {
            var ignored = ignoredAirports()
            ignored[code, default: 0] += 1
            defaults.set(ignored, forKey: ignoredAirportsKey)
        }
        defaults.removeObject(forKey: pendingAirportKey)
        defaults.removeObject(forKey: airportBannerDueKey)
        defaults.removeObject(forKey: airportVisitKey)
        defaults.removeObject(forKey: airportSureKey)
    }

    // MARK: - The clock

    /// Called when the app comes forward and once a minute while a flight is on: a flight whose
    /// landing time has passed is over.
    func refresh(now: Date = Date()) {
        if Settings.isAppProcess {
            var problem = settings.flightLocationProblem
            #if DEBUG
            if let forced = debugLocationProblem { problem = forced }
            #endif
            if problem != locationProblem { locationProblem = problem }
        }
        guard var plan else {
            // No flight here means no flight in the widgets: their copy of the plan lives in the App
            // Group, which outlasts this app's own store (a restore, a reinstall beside a sibling
            // app, a launch that cleared the plan), and a copy left there kept the lock screen "In
            // the air" with the flight's times while the app showed the ground's (seen 2026-11-26).
            // Only the app: the extension keeps no plan of its own, and must never clear the app's.
            if Settings.isAppProcess, FlightWidgetFeed.planData(in: settings.appGroupUserDefaults) != nil {
                FlightWidgetFeed.mirror(Data(), in: settings.appGroupUserDefaults)
                settings.reloadWidgets(deferred: true)
            }
            // A question asked at an airport hours ago is no longer a question.
            if airportQuestion != nil, Self.pendingAirportQuestion(now: now) == nil {
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("-flightAtAirport") { return }
                #endif
                Self.retireAirportQuestionIfOld(now: now)
                clearQuestion()
            }
            updateOffer(now: now)
            // Last seen at an airport, and nothing since: the GPS is worth keeping on for longer
            // than the ordinary look at where the phone is, because the plane it may find is what
            // turns Flight Mode on.
            if Settings.isAppProcess, case .lost = offer, lastSearchForAPlane.map({ now.timeIntervalSince($0) > 20 * 60 }) ?? true {
                lastSearchForAPlane = now
                settings.searchForFlightFix(maxDuration: Self.coldSearch)
            }
            return
        }
        startStatusTimer()
        if plan.isPaused {
            // Paused and forgotten: over once it has landed, or after a day.
            let since = plan.pausedAt ?? now
            if now.timeIntervalSince(since) > 24 * 60 * 60 || (plan.hasDestination && now > plan.landing.addingTimeInterval(20 * 60)) {
                finish(.expired)
            } else {
                updateStatus(now: now)
            }
            return
        }
        if plan.isWaiting {
            // On for a day with no fix in the air: not taken, or long over.
            if now.timeIntervalSince(plan.waitingSince ?? plan.departure) > 24 * 60 * 60 {
                finish(.expired)
                return
            }
            updateStatus(now: now)
            askForFix(now: now)
            return
        }
        if !plan.hasDestination {
            // No destination: the horizon is only how far ahead the course was followed. Past it
            // the fix is too old to say where the aircraft is, and the flight waits for another.
            if now > plan.landing {
                plan.anchor = nil
                plan.waitingSince = now
                store(plan)
                askForFix(now: now)
                return
            }
        } else if now > plan.landing.addingTimeInterval(plan.departureIsGuess == true && plan.anchor == nil ? 60 * 60 : 20 * 60),
                  recentAloft(at: now, within: 10 * 60) == nil {
            // Twenty minutes past wheels-down the traveler is at the gate. An hour, when even the
            // takeoff was a guess. Never while the GPS says otherwise.
            end(arrived: true)
            return
        }
        // In the air, a fix older than ten minutes (or none yet) is worth replacing: a course held
        // for hours drifts from the route, and a timetable is only a timetable.
        askForFix(now: now)
        currentTimeline()
        updateStatus(now: now)
    }

    /// Whether the flight wants a new fix now: never while paused, and otherwise by where it is.
    private func wantsFix(at now: Date) -> Bool {
        guard let plan, !plan.isPaused else { return false }
        let fix = lastFix.map { now.timeIntervalSince($0.time) } ?? .infinity
        if plan.isWaiting { return fix >= 90 }
        if now < plan.takeoff {
            // The last hour and a half before the timetable's takeoff. A time typed wrong, or
            // guessed, reads "takes off in ten minutes" over the ocean until something looks (Abu,
            // 2026-12-21: "I'm like dawg Im obviously flying"). On the ground any position answers.
            let position = lastPositionAt.map { now.timeIntervalSince($0) } ?? .infinity
            return plan.takeoff.timeIntervalSince(now) < 90 * 60 && min(fix, position) >= 10 * 60
        }
        let anchor = plan.anchor.map { now.timeIntervalSince($0.time) } ?? .infinity
        // Coming down, and until something says it is down: closer together, so the landing is
        // noticed on the runway and not at the hotel. Every minute while the plane is low or slow, and
        // always with nowhere to land chosen: a flight that turned itself on starts like that, and
        // nothing else would say its landing is near.
        if let last = plan.anchor, last.speed < 150 || (last.altitude ?? .infinity) < 5_000 { return min(anchor, fix) >= 50 }
        if !plan.hasDestination || plan.landing.timeIntervalSince(now) < 40 * 60 { return min(anchor, fix) >= 3 * 60 }
        return anchor > 10 * 60 && fix >= 120
    }

    /// When the GPS was last kept on to see whether this phone is on a plane (`Offer.lost`).
    private var lastSearchForAPlane: Date?

    /// How long one search runs before it is looked at again. Nothing ends it early but a fix; a
    /// search that runs out while the flight still wants one starts again (`fixSearchEnded`), so
    /// in the air the GPS stays on for as long as the app is open.
    private static let coldSearch: TimeInterval = 8 * 60
    private static let warmSearch: TimeInterval = 3 * 60

    /// A fix, asked for while the app is running (`refresh` is called as it comes forward and by a
    /// timer that only runs then): what turns a waiting flight into a board and keeps a followed
    /// course honest. In the air this is the GPS alone, which needs a view of the sky and, with
    /// no network to help it, minutes of looking without a break. So the search is Flight Mode's
    /// own (`Settings.searchForFlightFix`): kept on until a fix arrives, whatever the network says.
    /// (It used to go through `refreshLocationIfStale`, whose bursts stop after 90 seconds and
    /// which asks only once, at coarse accuracy, when a plane's Wi-Fi makes the phone look online.)
    private func askForFix(now: Date = Date(), atOnce: Bool = false) {
        guard Settings.isAppProcess else { return }
        guard atOnce || wantsFix(at: now) else {
            if searchingSince != nil { searchingSince = nil }
            return
        }
        let wasLooking = settings.isSearchingForFlightFix
        let looking = settings.searchForFlightFix(maxDuration: plan?.isWaiting == true ? Self.coldSearch : Self.warmSearch)
        if looking {
            if !wasLooking { searchBeganAt = Date() }
            if searchingSince == nil { searchingSince = now }
        } else if searchingSince != nil {
            searchingSince = nil
        }
    }

    /// The phone has a network again (`Settings.ensureNetworkMonitorStarted`). On a flight that is
    /// mostly airplane mode coming off with the wheels down, so where it is gets looked at now, and not
    /// when the next position is due.
    func signalReturned(now: Date = Date()) {
        guard status(at: now) == .inFlight || plan?.isWaiting == true, plan?.isPaused != true else { return }
        askForFix(now: now, atOnce: true)
    }

    /// When the search now running, or the last one, began.
    private var searchBeganAt: Date?

    /// `Settings.endLocationRefinement`: the search stopped, with a fix or out of time. A flight
    /// that still wants one looks again at once. Unless it was over within seconds: then it was
    /// answered by something this flight could not use, and asking again this instant would be
    /// answered the same way. The minute's timer looks next (`refresh`), so nothing can spin.
    func fixSearchEnded() {
        if let began = searchBeganAt, Date().timeIntervalSince(began) < 20 { return }
        askForFix()
    }

    /// The phone's last position of any kind, with a speed or without. Sure when it came with a speed,
    /// or with a mobile signal: a cabin's Wi-Fi can answer with somewhere else.
    private var lastPosition: (point: FlightCoordinate, time: Date, isSure: Bool)?
    private var lastPositionAt: Date? { lastPosition?.time }

    private func notePosition(_ point: FlightCoordinate, time: Date, isSure: Bool) {
        if let last = lastPosition, time < last.time { return }
        lastPosition = (point, time, isSure)
    }

    /// How long the GPS has been looking with nothing to show for it, for the screens that say
    /// so. Before the flight has been in the air, a phone that still knows where it is (Wi-Fi,
    /// cell towers) is waiting for takeoff, not searching: the count starts when that stops, as
    /// it does in airplane mode in the air. A flight that was followed and lost is a search
    /// whatever else answers.
    func lookingForGPS(at now: Date = Date()) -> TimeInterval {
        guard var since = searchingSince else { return 0 }
        if plan?.everAloft != true, !ignoresKnownPosition, let known = lastPositionAt, known > since { since = known }
        return max(0, now.timeIntervalSince(since))
    }

    /// Only ever set by the DEBUG launch argument "-flightSearching".
    private var ignoresKnownPosition = false

    #if DEBUG
    /// Only ever set by the DEBUG launch argument "-flightLocationProblem".
    private var debugLocationProblem: Settings.FlightLocationProblem?
    /// Only ever set by the DEBUG launch argument "-flightLost".
    private var debugLostContact: LastGround?
    /// Set by a test, or by the DEBUG launch argument "-flightNoSignal": the Mac under a simulator is
    /// always online.
    private var debugOutOfReach: Bool?
    func setOutOfReachForTesting(_ value: Bool?) { debugOutOfReach = value }
    #endif

    /// Whether the screen should be kept on for the search. A cold GPS in airplane mode needs
    /// minutes of looking without a break, and the search only runs while the app is in front
    /// (there is no background location): a screen that locks after thirty seconds ends it each
    /// time, which on a real flight looks exactly like "it never finds me". Only for a flight
    /// with nothing else to go on, only while the phone truly has no position, and for a quarter
    /// of an hour at most, so a phone left face up on a tray table does not run flat.
    func keepsScreenOn(at now: Date = Date()) -> Bool {
        guard plan?.isWaiting == true, locationProblem == nil else { return false }
        let looking = lookingForGPS(at: now)
        return looking >= Self.screenHoldAfter && looking < Self.screenHoldFor
    }

    static let screenHoldAfter: TimeInterval = 20
    static let screenHoldFor: TimeInterval = 15 * 60

    private func startStatusTimer() {
        guard statusTimer == nil, Settings.isAppProcess else { return }
        let timer = Timer(timeInterval: 60, repeats: true) { [weak self] _ in self?.refresh() }
        RunLoop.main.add(timer, forMode: .common)
        statusTimer = timer
    }

    private func stopStatusTimer() {
        statusTimer?.invalidate()
        statusTimer = nil
    }

    // MARK: - GPS

    /// Whether a speed and height can only be an aircraft's. Faster than any train (130 m/s is
    /// 470 km/h), or fast AND high: a turboprop or a climb, where no road or railway runs at
    /// 215 km/h two and a half kilometres up.
    static func isAirborne(speed: Double, altitude: Double?) -> Bool {
        if speed >= 130 { return true }
        return speed >= 60 && (altitude ?? 0) >= 2_500
    }

    /// Every fix the location manager delivers comes through here before it is committed
    /// (`Settings.locationManager(_:didUpdateLocations:)`).
    func note(fix location: CLLocation) {
        guard Settings.isAppProcess,
              location.horizontalAccuracy > 0, location.horizontalAccuracy <= 5_000,
              abs(location.timestamp.timeIntervalSinceNow) <= 120 else { return }
        let point = FlightCoordinate(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
        guard location.speed >= 0 else {
            // No speed: a position from Wi-Fi or cell towers (most fixes indoors, and every one a
            // simulator is handed). Nothing to follow a flight with, and plenty to say where the
            // phone is while it is on the ground.
            note(position: point, accuracy: location.horizontalAccuracy, time: location.timestamp, hasSignal: Settings.hasCellular)
            return
        }
        let altitude = location.verticalAccuracy > 0 ? location.altitude : nil
        let fix = FlightFix(latitude: point.latitude, longitude: point.longitude,
                            altitude: altitude, speed: location.speed,
                            course: location.course >= 0 ? location.course : nil, time: location.timestamp)
        note(fix: fix, accuracy: location.horizontalAccuracy)
    }

    func note(fix: FlightFix, accuracy: Double = 0) {
        // The GPS has answered: whatever the page was counting, it is found.
        if searchingSince != nil { searchingSince = nil }
        defer { updateOffer(now: max(fix.time, Date())) }
        lastFix = fix
        notePosition(fix.coordinate, time: fix.time, isSure: true)
        if Self.isAirborne(speed: fix.speed, altitude: fix.altitude) {
            noteInTheAir(fix)
        } else if fix.speed < 45 {
            // A drive counts as leaving the airport; a takeoff roll and the climb after it do not.
            noteAway(at: fix.coordinate, accuracy: accuracy, time: fix.time)
            guard fix.speed < 30 else { return }
            guard isOnTheGround(fix, accuracy: accuracy) else {
                // Rough, it is worth what a position from a tower is: a second one has to agree.
                if (fix.altitude ?? 0) < Self.highestGround {
                    note(position: fix.coordinate, accuracy: accuracy, time: fix.time, hasSignal: Settings.hasCellular)
                }
                return
            }
            noteGround(at: fix.coordinate, accuracy: accuracy, time: fix.time)
            noteOnTheGround(fix)
        }
    }

    /// No airport, and no town, stands higher than this.
    private static let highestGround = 5_500.0

    /// Whether a slow fix can be believed that the phone is on the ground. On a flight one bad reading
    /// would end it and throw away what was typed, so there it has to be sharp, and not at a height
    /// where nothing stands still.
    private func isOnTheGround(_ fix: FlightFix, accuracy: Double) -> Bool {
        let isFlying = lastAloft != nil || plan.map { !$0.isWaiting && !$0.isPaused && fix.time > $0.takeoff } ?? false
        return !isFlying || (accuracy <= 200 && (fix.altitude ?? 0) < Self.highestGround)
    }

    // MARK: In the air

    private func noteInTheAir(_ fix: FlightFix) {
        // The first fix of this run in the air: one a second is how the GPS talks while it is on, and
        // measured from the fix just before, no two would ever be far enough apart to agree.
        if let last = lastAloft, fix.time.timeIntervalSince(last.time) < 10 * 60 {
            if aloftSince == nil { aloftSince = last }
        } else {
            aloftSince = nil
        }
        let earlier = aloftSince
        // Read first: a first word from the air notes the ground it left, which puts this away.
        let unfinished = plan == nil ? Self.unfinishedPlan(seenIn: fix) : nil
        noteAloft(fix)
        // Moved up from a climb too slow to prove anything, and every few minutes of a long run.
        if earlier.map({ $0.speed < 130 || fix.time.timeIntervalSince($0.time) > 5 * 60 }) ?? true { aloftSince = fix }
        landingHint = nil

        guard var plan else {
            if var plan = unfinished {
                // Taken for landed, and here it is: the same flight goes on, whoever turned it on.
                arrival = nil
                forgetEndedPlan()
                if plan.turnedTravelOn == true { plan.turnedTravelOn = nil }
                Self.reanchor(&plan, on: fix)
                store(plan)
                return
            }
            guard settings.flightAutomatic,
                  fix.time.timeIntervalSince1970 > UserDefaults.standard.double(forKey: Self.startDeclinedKey) else { return }
            if Self.isSurelyFlying(fix, after: earlier) {
                startItself(from: fix)
            } else if earlier == nil {
                lookAgain()
            }
            return
        }
        // Paused is paused: the fix is kept (`lastAloft`) for when it is resumed.
        guard !plan.isPaused else { return }

        if plan.isWaiting {
            if plan.everAloft == true {
                // Followed before, lost, found again: the takeoff it was given stands.
                plan.anchor = fix
                plan.waitingSince = nil
            } else {
                if plan.origin == nil, let ground = lastGround() {
                    plan.origin = ground.place
                    plan.originSeenAt = ground.seenAt
                }
                Self.takeFirstFix(fix, into: &plan)
            }
            store(plan)
            return
        }

        // Not this flight: a fix in the air hours before one typed for tomorrow. Unless it is on
        // that flight's own way, which is a time typed wrong.
        guard fix.time > plan.departure.addingTimeInterval(-45 * 60) || Self.isOnTheWay(fix, of: plan) else { return }
        // One anchor a minute is plenty; each one rebuilds the timeline and the schedule.
        if let last = plan.anchor, fix.time.timeIntervalSince(last.time) < 60 { return }
        Self.reanchor(&plan, on: fix)
        store(plan)
    }

    /// One fix at an aircraft's speed with nothing to say how high: worth a second now, and not at the
    /// app's next look in five minutes.
    private func lookAgain() {
        guard Settings.isAppProcess else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
            guard let self, self.plan == nil, self.lastAloft != nil else { return }
            self.settings.searchForFlightFix(maxDuration: 90)
        }
    }

    /// Whether a fix is enough to turn Flight Mode on without asking. More is wanted than to follow
    /// a flight already on: an airliner's speed AND height in one fix (no railway runs at 270 km/h
    /// two and a half kilometres up), or a speed no train reaches in two fixes running, since a
    /// single wild reading is a thing GPS does.
    static func isSurelyFlying(_ fix: FlightFix, after earlier: FlightFix?) -> Bool {
        if fix.speed >= 75, (fix.altitude ?? 0) >= 2_500 { return true }
        guard fix.speed >= 130, let earlier, earlier.speed >= 130 else { return false }
        let gap = fix.time.timeIntervalSince(earlier.time)
        return gap >= 3 && gap < 10 * 60
    }

    /// Flight Mode turns itself on, and the Adhan tab then asks whether to keep it
    /// (`plan.startedItself`, stored, so the question outlives the process).
    private func startItself(from fix: FlightFix) {
        let ground = lastGround()
        let question = airportQuestion
        clearQuestion()
        arrival = nil
        forgetEndedPlan()
        var plan = FlightPlan(origin: question?.airport ?? ground?.place, destination: nil, departure: fix.time, arrival: nil,
                              anchor: nil, holdUntil: nil, detected: true,
                              originSeenAt: ground?.seenAt ?? question?.seenAt, startedItself: true)
        Self.takeFirstFix(fix, into: &plan)
        // Before the schedule is rebuilt under it: the banner says why every time just moved.
        settings.notifyFlightStarted(from: plan.origin)
        store(plan)
    }

    // MARK: On the ground

    /// A position with no speed (Wi-Fi, cell towers). It was good for nothing here but leaving an
    /// airport, so a phone that landed and came back to life on the city's towers stayed "in the
    /// air" until the timetable ran out (Abu, 2026-12-21: "Should be able to tell when I land too").
    ///
    /// The one thing it must not do is end a flight that is still flying: a cabin's Wi-Fi can answer
    /// with the router's last address, and a tower can be caught on the way down. `hasSignal` is
    /// whether the phone has a mobile network, which it does not at cruise.
    func note(position point: FlightCoordinate, accuracy: Double, time: Date, hasSignal: Bool, settled: Bool = false) {
        defer { updateOffer(now: max(time, Date())) }
        notePosition(point, time: time, isSure: hasSignal || settled)
        noteAway(at: point, accuracy: accuracy, time: time)
        guard accuracy > 0, accuracy <= 3_000 else { return }

        var believed = true
        if let aloft = lastAloft {
            // Minutes after an aircraft's fix, and where that aircraft could have got to.
            let since = time.timeIntervalSince(aloft.time)
            believed = since >= 4 * 60
                && FlightGeometry.distance(from: aloft.coordinate, to: point) <= 330 * since + 50_000
        }
        let flying = plan.map { !$0.isWaiting && !$0.isPaused && time > $0.takeoff } ?? false
        if believed, lastAloft != nil || flying {
            believed = settled || saysLanded(at: point, time: time, hasSignal: hasSignal)
        } else if let last = sightings.last {
            // A jump no plane covers is an address and not a place.
            let moved = FlightGeometry.distance(from: last.coordinate, to: point)
            if moved > 100_000, moved > 300 * max(0, time.timeIntervalSince(last.time)) {
                believed = false
            } else if !hasSignal, !settled, plan?.isWaiting == true, Self.crossedByAir(from: last, to: point, at: time) {
                // The other end of the flight, or a cabin's Wi-Fi: a second one from there says which.
                believed = isSecondWord(at: point, time: time)
            }
        }
        guard believed else { return }
        landingHint = nil
        noteGround(at: point, accuracy: accuracy, time: time)
        noteOnTheGround(FlightFix(latitude: point.latitude, longitude: point.longitude, altitude: nil, speed: 0, course: nil, time: time))
    }

    /// Whether a position with no speed says the plane is down: one with a mobile signal, or near
    /// where the flight lands about when it should, and a second from the same place a minute or
    /// more later. At any speed a plane flies at, the second is kilometres away.
    private func saysLanded(at point: FlightCoordinate, time: Date, hasSignal: Bool) -> Bool {
        let expected = plan.map { plan in
            guard let destination = plan.destination else { return false }
            return FlightGeometry.distance(from: point, to: destination.coordinate) <= 60_000
                && time > plan.landing.addingTimeInterval(-45 * 60)
        } ?? false
        guard hasSignal || expected else { return false }
        return isSecondWord(at: point, time: time)
    }

    /// Whether the phone has said it is here before, a minute or more ago.
    private func isSecondWord(at point: FlightCoordinate, time: Date) -> Bool {
        if let hint = landingHint, FlightGeometry.distance(from: hint.point, to: point) < 3_000 {
            let gap = time.timeIntervalSince(hint.time)
            if gap >= 60, gap <= 45 * 60 { return true }
            if gap < 60 { return false }
        }
        landingHint = (point, time)
        return false
    }

    /// The phone is on the ground at `fix`: what that means for the flight that is on.
    private func noteOnTheGround(_ fix: FlightFix) {
        guard var plan else { return }
        let here = fix.coordinate
        let crossed = crossedAt == fix.time

        if plan.isPaused {
            let away = plan.origin.map { FlightGeometry.distance(from: here, to: $0.coordinate) > 40_000 } ?? true
            if plan.everAloft == true || crossed, away { finish(.expired, seenAt: here) }
            return
        }

        // Flown with nothing heard on the way: the flight that was waiting to be found, or one typed for
        // a later date than it left on.
        if crossed, plan.isWaiting || (fix.time < plan.takeoff && Self.isWhereItLands(here, of: plan)) {
            plan.everAloft = true
            self.plan = plan
            finish(.fix(fix))
            return
        }

        if plan.isWaiting {
            if plan.everAloft == true {
                // It has flown, and this is the ground: wherever this is, the flight is over.
                finish(.fix(fix))
                return
            }
            // Not flown yet. The origin is wherever the phone is on the ground (the drive to the
            // airport moves it); a jump no road covers means the flight went by unseen.
            if let origin = plan.origin {
                let moved = FlightGeometry.distance(from: origin.coordinate, to: here)
                let elapsed = fix.time.timeIntervalSince(plan.originSeenAt ?? plan.departure)
                // An airport the traveler chose is where the flight leaves from, however far from
                // it the phone still is.
                if plan.originIsTheirs == true, moved > 40_000 { return }
                if moved > 700_000, elapsed > 0, moved / elapsed > 25 {
                    plan.everAloft = true
                    self.plan = plan
                    finish(.fix(fix))
                    return
                }
                guard moved > 5_000 || elapsed > 30 * 60 else { return }
            }
            if plan.originIsTheirs != true {
                plan.origin = Self.groundPlace(at: fix, named: settings.currentLocation?.displayCity,
                                               country: settings.currentCountryCode) ?? plan.origin
            }
            plan.originSeenAt = fix.time
            storeQuietly(plan)
            return
        }

        let fromOrigin = plan.origin.map { FlightGeometry.distance(from: here, to: $0.coordinate) } ?? .infinity
        let atOrigin = fromOrigin < 40_000
        let isThere = Self.isWhereItLands(here, of: plan)
        let printedTakeoff = plan.departure.addingTimeInterval(plan.detected ? 0 : FlightPlan.taxiOut)
        if atOrigin, plan.anchor == nil {
            if fix.time > printedTakeoff.addingTimeInterval(6 * 60 * 60) {
                // Six hours on, still at the origin: that is not a delay, the flight was not taken.
                // (Held any longer, a traveler who lives beside the airport would have his own
                // city's prayers kept quiet behind a flight that slides forever.)
                finish(.fix(fix))
            } else if fix.time > plan.takeoff.addingTimeInterval(-60) {
                // Still at the gate or on the taxiway after the printed takeoff: the flight slides.
                plan.holdUntil = fix.time.addingTimeInterval(5 * 60)
                store(plan)
            }
            return
        }
        // An origin nobody chose, and the phone on the ground a drive away from it: the guess was
        // the wrong airport, not a landing.
        if plan.anchor == nil, !crossed, plan.originIsTheirs != true, plan.departureIsGuess == true,
           fix.time < printedTakeoff.addingTimeInterval(6 * 60 * 60), !isThere, fromOrigin < 300_000,
           let place = Self.groundPlace(at: fix, named: settings.currentLocation?.displayCity, country: settings.currentCountryCode) {
            plan.origin = place
            plan.originSeenAt = fix.time
            plan.holdUntil = max(plan.takeoff, fix.time.addingTimeInterval(5 * 60))
            store(plan.withFreshEstimate())
            return
        }
        // Never seen in the air, and the phone a drive from where it leaves: the flight is late and the
        // traveler not at the airport yet. It slides, as it does at the gate.
        if plan.anchor == nil, plan.everAloft != true, !crossed, !isThere, fromOrigin < 300_000,
           fix.time < printedTakeoff.addingTimeInterval(6 * 60 * 60) {
            if fix.time > plan.takeoff.addingTimeInterval(-60) {
                plan.holdUntil = fix.time.addingTimeInterval(5 * 60)
                store(plan)
            }
            return
        }
        // On the ground and not at the origin, once the flight has been in the air: it has landed
        // (at the destination or somewhere else; the fix itself now says where).
        let wasFlying = plan.anchor != nil || fix.time > plan.takeoff.addingTimeInterval(20 * 60)
        if wasFlying, fix.time > plan.takeoff {
            finish(.fix(fix))
        }
    }

    /// The place a ground fix is at, as an origin: its airport if it is at or near one, else the
    /// point itself under the name the app last had for the phone's place.
    private static func groundPlace(at fix: FlightFix, named city: String?, country: String) -> FlightPlace? {
        if let airport = Airports.nearest(to: fix.coordinate, within: 60_000) { return airport.place }
        guard let city, !city.isEmpty else { return nil }
        return FlightPlace.place(named: city, latitude: fix.latitude, longitude: fix.longitude, country: country)
    }

    // MARK: - At the airport

    /// The airport a settled phone is at, if it is one worth asking about: a large or medium one
    /// (an airstrip sits inside its village), near enough to be the terminal and not the motorway
    /// past it, and not the one the traveler lives beside.
    static func airport(around point: FlightCoordinate, accuracy: Double, home: FlightCoordinate?) -> Airport? {
        guard accuracy > 0, accuracy <= 1_500 else { return nil }
        guard let airport = Airports.nearest(to: point, within: 3_000), airport.size != "S" else { return nil }
        let away = FlightGeometry.distance(from: point, to: FlightCoordinate(latitude: airport.latitude, longitude: airport.longitude))
        guard away <= terminalRadius(of: airport) else { return nil }
        if let home, FlightGeometry.distance(from: home, to: FlightCoordinate(latitude: airport.latitude, longitude: airport.longitude)) < 5_000 {
            return nil
        }
        return airport
    }

    /// How far from an airport's centre its terminals reach: a hub's stand two kilometres and more
    /// from the middle of the field (Paris CDG's Terminal 2, Istanbul), a regional airport's do not.
    private static func terminalRadius(of airport: Airport) -> Double {
        airport.size == "L" ? 2_500 : 1_500
    }

    /// Whether a point is at the airport beyond what its own accuracy could explain: the whole
    /// circle of doubt lies inside the terminals' reach. The card may be raised on less (it only
    /// asks, on a screen already open); the banner may not, because a coarse fix two miles off
    /// that happens to land inside the reach is how a banner said "You are at the airport" to
    /// someone who was not (Abu, 2026-12-12).
    static func isSurely(at airport: Airport, point: FlightCoordinate, accuracy: Double) -> Bool {
        let away = FlightGeometry.distance(from: point, to: FlightCoordinate(latitude: airport.latitude, longitude: airport.longitude))
        return away + accuracy <= terminalRadius(of: airport)
    }

    /// The phone has settled somewhere: iOS says so (a visit, `Settings.locationManager(_:didVisit:)`,
    /// `settled`), or a still, sharp fix arrived with the app open. At an airport, with no flight
    /// on, Flight Mode asks before the flight (Abu, 2026-11-26: "Send notification if assumed u
    /// are on plane"): this is the one moment iOS will run the app for it. In the air in airplane
    /// mode nothing wakes an app, so a question left for the cruise reaches only someone who opens
    /// the app there.
    ///
    /// The card is raised at once, by either. The banner behind it has to be earned (a visit, and
    /// a reading surely at the terminals: `airportVisitKey`), waits until the phone has stayed
    /// `airportDwell`, and is taken back if the phone leaves first (`noteAway`, `noteDeparture`).
    func noteArrival(at point: FlightCoordinate, accuracy: Double, time: Date = Date(), settled: Bool = false,
                     inline: Bool = false) {
        // Settled, says iOS, while a flight is on or was ended in the air: it is down.
        // (A stay that began before the flight did is the wait at the gate, delivered late.)
        if settled, plan != nil || lastAloft != nil, time > lastAloft?.time ?? plan?.takeoff ?? time {
            note(position: point, accuracy: accuracy, time: max(time, Date()), hasSignal: true, settled: true)
        }
        // A question already standing about an airport can still earn its banner: the first word
        // of a stay is often a still fix, or a coarse visit, and the other follows.
        guard airportQuestion != nil || mayAskAtAnAirport(at: time) else { return }
        let home = settings.homeLocation.map { FlightCoordinate(latitude: $0.latitude, longitude: $0.longitude) }
        // The airport list is unpacked the first time it is read (a few milliseconds), and a fix
        // standing still arrives at every launch: off the main thread, so no launch pays for it.
        // (`inline` is for tests, which read the answer on the next line.)
        let look = { () -> (airport: Airport, sure: Bool)? in
            guard let airport = Self.airport(around: point, accuracy: accuracy, home: home) else { return nil }
            return (airport, Self.isSurely(at: airport, point: point, accuracy: accuracy))
        }
        let settle = { [weak self] (found: (airport: Airport, sure: Bool)) in
            guard let self else { return }
            if let standing = self.airportQuestion?.airport.code {
                guard standing == found.airport.code else { return }
            } else {
                guard self.ask(at: found.airport, time: time) else { return }
            }
            let defaults = UserDefaults.standard
            if settled { defaults.set(true, forKey: Self.airportVisitKey) }
            if found.sure { defaults.set(true, forKey: Self.airportSureKey) }
            self.oweBannerIfEarned(for: found.airport)
        }
        if inline {
            if let found = look() { settle(found) }
            return
        }
        DispatchQueue.global(qos: .utility).async {
            guard let found = look() else { return }
            DispatchQueue.main.async { settle(found) }
        }
    }

    /// Whether a question at an airport may be raised at all: the cheap half, checked before the
    /// airport list is touched, and again when its answer comes back.
    private func mayAskAtAnAirport(at time: Date) -> Bool {
        guard Settings.isAppProcess, plan == nil, airportQuestion == nil,
              abs(time.timeIntervalSinceNow) < 60 * 60,
              time.timeIntervalSince1970 > settings.flightAskSnoozedUntil else { return false }
        guard !hasJustLanded(at: time) else { return false }
        // Once a visit: a second settling inside the same wait at the gate asks nothing. A landing since
        // then makes it another airport, and another flight.
        let defaults = UserDefaults.standard
        let asked = defaults.double(forKey: Self.lastAirportQuestionKey)
        return time.timeIntervalSince1970 - asked > 12 * 60 * 60 || defaults.double(forKey: Self.landedKey) > asked
    }

    /// Raises the card about `airport`. False when it may not be asked about (answered lately,
    /// turned down twice).
    private func ask(at airport: Airport, time: Date) -> Bool {
        guard mayAskAtAnAirport(at: time), Self.declinedAirports()[airport.code, default: 0] < 2 else { return false }
        let defaults = UserDefaults.standard
        defaults.set(airport.code, forKey: Self.pendingAirportKey)
        defaults.set(time.timeIntervalSince1970, forKey: Self.lastAirportQuestionKey)
        for key in [Self.airportBannerDueKey, Self.airportVisitKey, Self.airportSureKey] {
            defaults.removeObject(forKey: key)
        }
        airportQuestion = AirportQuestion(airport: airport.place, seenAt: time)
        // The last flight's news gives way to the next one's question.
        if arrival != nil { arrival = nil }
        updateOffer(now: max(time, Date()))
        return true
    }

    /// Sets the banner behind the question standing about `airport`, once it has been earned
    /// (`airportVisitKey`), for `airportDwell` after the phone settled there (at once, if it
    /// already has stayed that long: iOS often reports a visit well after it began). Once per
    /// question, and not for an airport whose banner went unanswered twice. iOS delivers it
    /// whether or not the app is still running then; leaving first takes it back. With Automatic off
    /// there is none: the card on the Adhan tab asks, and nothing is sent.
    private func oweBannerIfEarned(for airport: Airport) {
        let defaults = UserDefaults.standard
        guard settings.flightAutomatic, defaults.bool(forKey: Self.airportVisitKey), defaults.bool(forKey: Self.airportSureKey),
              defaults.object(forKey: Self.airportBannerDueKey) == nil,
              Self.ignoredAirports()[airport.code, default: 0] < 2 else { return }
        let settled = defaults.double(forKey: Self.lastAirportQuestionKey)
        let due = Date(timeIntervalSince1970: settled).addingTimeInterval(Self.airportDwell)
        defaults.set(due.timeIntervalSince1970, forKey: Self.airportBannerDueKey)
        settings.notifyFlightSuggested(at: airport.place, after: due.timeIntervalSinceNow)
    }

    /// A fix on the ground. If a question is standing about an airport and this is plainly not
    /// there, the phone has left without flying, and the question goes with it.
    private func noteAway(at point: FlightCoordinate, accuracy: Double, time: Date) {
        guard plan == nil, let airport = airportQuestion?.airport else { return }
        let away = FlightGeometry.distance(from: point, to: airport.coordinate)
        guard away - max(accuracy, 0) > Self.airportLeftDistance else { return }
        withdrawAirportQuestion(at: time)
    }

    /// iOS says a visit has ended (`Settings.locationManager(_:didVisit:)`). If it was a stay at
    /// the airport a question is standing about and no banner has gone out (not due yet, or never
    /// earned), it was a drop-off, not a flight, and the question goes with it. After the banner
    /// the question stays: a visit also ends when the plane leaves the ground, and the card is
    /// then the only thing left to ask with.
    func noteDeparture(from point: FlightCoordinate, time: Date = Date()) {
        guard plan == nil, let airport = airportQuestion?.airport,
              FlightGeometry.distance(from: point, to: airport.coordinate) <= Self.airportLeftDistance else { return }
        // Whatever comes next there is a new stay, which has to earn its banner again.
        UserDefaults.standard.removeObject(forKey: Self.airportVisitKey)
        if let due = airportBannerDue, time >= due { return }
        withdrawAirportQuestion(at: time)
    }

    /// The phone left the airport its question was about. Before the banner was due nothing is
    /// sent, and a real wait at the gate later the same day may be asked about again; after it,
    /// only the card comes down (it would say "You are at" an airport the phone has left).
    private func withdrawAirportQuestion(at time: Date) {
        let defaults = UserDefaults.standard
        let due = airportBannerDue
        if due.map({ time < $0 }) ?? true {
            defaults.removeObject(forKey: Self.lastAirportQuestionKey)
        }
        clearQuestion()
        updateOffer()
    }

    // MARK: - Screenshots and tests

    #if DEBUG
    /// "-flightDemo JFK,LHR,-120,300": a flight from JFK to LHR that left the gate 120 minutes ago
    /// and reaches the gate in 300, so the board can be opened on a simulator that never flies.
    /// A positive first number is a flight still to leave.
    private static func demoPlan() -> FlightPlan? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-flightDemo"), arguments.indices.contains(index + 1) else { return nil }
        let parts = arguments[index + 1].split(separator: ",").map(String.init)
        guard parts.count == 4, let from = Airports.airport(code: parts[0]), let to = Airports.airport(code: parts[1]),
              let left = Double(parts[2]), let arrives = Double(parts[3]) else { return nil }
        let now = Date()
        return FlightPlan(origin: from.place, destination: to.place,
                          departure: now.addingTimeInterval(left * 60), arrival: now.addingTimeInterval(arrives * 60),
                          anchor: nil, holdUntil: nil, detected: false)
    }
    #endif

    /// For tests: a plan put in place without touching the stored one or the schedule.
    func replacePlanForTesting(_ newPlan: FlightPlan?) {
        plan = newPlan
        timeline = nil
        airportQuestion = nil
        arrival = nil
        lastFix = nil
        lastAloft = nil
        aloftSince = nil
        sightings = []
        sightingsSavedAt = .distantPast
        landingHint = nil
        lastSearchForAPlane = nil
        searchingSince = nil
        searchBeganAt = nil
        lastPosition = nil
        crossedAt = nil
        touchdown = nil
        for key in [Self.pendingAirportKey, Self.lastAirportQuestionKey, Self.declinedAirportsKey,
                    Self.airportBannerDueKey, Self.ignoredAirportsKey, Self.airportVisitKey, Self.airportSureKey,
                    Self.sightingsKey, Self.lastAloftKey, Self.endedPlanKey, Self.lostDeclinedKey,
                    Self.finishedKey, Self.startDeclinedKey, Self.landedKey] {
            UserDefaults.standard.removeObject(forKey: key)
        }
        updateStatus()
        if newPlan == nil { stopStatusTimer() }
    }
}
#endif
