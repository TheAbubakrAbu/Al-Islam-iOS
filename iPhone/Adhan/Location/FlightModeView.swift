#if os(iOS)
import SwiftUI
import Charts
import CoreLocation

// Flight Mode's screens.
//
//   FlightModeView        the page: Prayer Settings > Flight Mode, and the sheet the Adhan tab raises
//   FlightPassFrame       the one card every state of the mode wears: the sky of its hour, the
//                         mode's name and state, and what the screen has to say
//   FlightPass            that card on the ground: both ends and the route between them
//   FlightAloftCard       that card in the air: the globe (FlightGlobe.swift) with the aircraft on
//                         it, its speed, height and position; a tap on the globe opens it full
//                         screen (`FlightGlobeViewer`, EarthGlobe.swift)
//   FlightBoardSections   the flight's prayers and its sun as List sections; the page shows them,
//                         and in the air the Adhan tab shows them in place of its own sky and list
//   FlightCountdown       the time left, first on that board on the tab
//   FlightOfferCard       the card that asks, wherever Flight Mode is off and may be wanted: at an
//                         airport, in the air, after a flight was ended on the way
//   FlightModeBanner      the Adhan tab's one card for a flight waiting for its first fix, for one
//                         still to leave, for a paused one, and for the landing; both are the
//                         `JourneyCard` Traveling Mode wears (TravelingModeBanner.swift)
//   FlightLocationRow     the Adhan tab's location row in the air: the aircraft's place, not the
//                         city the phone last found on the ground, with the compass beside it
//   FlightQiblaRow        the Qiblah from the seat, right under that row
//   FlightSunSection      the sun from the window, takeoff to landing, with the prayers on it
//   FlightDraft           a flight being put together: its ends, its times, what stops it starting
//   FlightSetupView       the form for a flight already on: its two ends, the ticket's two times
//   AirportPickerView     the bundled airport list, searched in English and the interface's language
//
// The model is FlightMode.swift; nothing here computes a prayer time.

// MARK: - Words and numbers

enum FlightFormat {
    /// "3:42 PM", on this phone's clock or another place's.
    static func time(_ date: Date, in zone: TimeZone? = nil) -> String {
        Settings.shared.formatDate(date, in: zone).localizedDigits
    }

    private static let durationFormatter: DateComponentsFormatter = {
        let formatter = DateComponentsFormatter()
        formatter.unitsStyle = .abbreviated
        formatter.allowedUnits = [.hour, .minute]
        formatter.zeroFormattingBehavior = .dropAll
        return formatter
    }()

    /// "3h 12m" as the locale abbreviates it; under a minute is a minute.
    static func duration(_ interval: TimeInterval) -> String {
        (durationFormatter.string(from: max(60, interval)) ?? "").localizedDigits
    }

    static func distance(_ meters: Double) -> String {
        TravelingModeBanner.distanceText(meters).localizedDigits
    }

    private static let measure: MeasurementFormatter = {
        let formatter = MeasurementFormatter()
        formatter.unitOptions = .providedUnit
        formatter.unitStyle = .medium
        formatter.numberFormatter.maximumFractionDigits = 0
        return formatter
    }()

    private static var usesMetric: Bool {
        if #available(iOS 16, *) { return Locale.current.measurementSystem == .metric }
        return Locale.current.usesMetricSystem
    }

    /// Height the way a cabin announcement gives it: metres, or feet where feet are used, to the
    /// nearest hundred (the GPS's last digits are noise).
    static func altitude(_ meters: Double) -> String {
        let value = usesMetric
            ? Measurement(value: (meters / 100).rounded() * 100, unit: UnitLength.meters)
            : Measurement(value: (meters * 3.28084 / 100).rounded() * 100, unit: UnitLength.feet)
        return measure.string(from: value).localizedDigits
    }

    static func speed(_ metersPerSecond: Double) -> String {
        let value = usesMetric
            ? Measurement(value: (metersPerSecond * 3.6).rounded(), unit: UnitSpeed.kilometersPerHour)
            : Measurement(value: (metersPerSecond * 2.23694).rounded(), unit: UnitSpeed.milesPerHour)
        return measure.string(from: value).localizedDigits
    }

    /// "51.2° N, 30.4° W": where the aircraft is, to a tenth of a degree (about ten kilometres),
    /// which is as well as a route between two fixes knows it. The Adhan tab's own wording and
    /// direction rules (`formatCoordinates`).
    static func position(_ coordinate: FlightCoordinate) -> String {
        let latDir = coordinate.latitude >= 0 ? String(localized: "N") : String(localized: "S")
        let lonDir = coordinate.longitude >= 0 ? String(localized: "E") : String(localized: "W")
        let lat = SymbolNumber.degrees(abs(coordinate.latitude), places: 1)
        let lon = SymbolNumber.degrees(abs(coordinate.longitude), places: 1)
        return SymbolNumber.rightToLeftLine(String(localized: "\(lat) \(latDir), \(lon) \(lonDir)"))
    }

    /// Why the GPS cannot follow the plane, in a few words.
    static func locationProblem(_ problem: Settings.FlightLocationProblem) -> String {
        switch problem {
        case .off: return String(localized: "Location is off")
        case .approximate: return String(localized: "Precise Location is off")
        }
    }

    /// Fragments of a status line with the dot between them that the language uses (the catalog's
    /// "%@ · %@", which Arabic and Urdu write with a bullet), never a dot typed here.
    static func dotted(_ parts: [String]) -> String {
        guard let first = parts.first else { return "" }
        return parts.dropFirst().reduce(first) { String(localized: "\($0) · \($1)") }
    }

    /// How long the GPS has to have been looking before a screen says so. On the ground a search
    /// is answered within seconds, and a line that came and went every two minutes would be noise.
    static let searchWorthSaying: TimeInterval = 20

    /// One line of state for a flight that is on with nothing yet to follow, shared by the page's
    /// card and the Adhan tab's row. `looking` is how long the GPS has been searching, when it is.
    static func waitingStatus(for plan: FlightPlan, lookingFor looking: TimeInterval = 0) -> String {
        let searching = String(localized: "Looking for GPS: hold your phone beside a window").namingThisDevice
        if looking >= searchWorthSaying {
            return looking >= 60 ? dotted([searching, duration(looking)]) : searching
        }
        // Somebody who turned it on in the air is not waiting for takeoff.
        return plan.everAloft == true || FlightMode.shared.takeoffGuess() != nil
            ? searching
            : String(localized: "Waiting for takeoff: open the app in the air, beside a window")
    }

    /// "Santa Ana (SNA)" for an airport, the city alone for a place that is not one.
    static func placeName(_ place: FlightPlace) -> String {
        let city = place.spokenCity.cityDisplay
        return place.isAirport ? "\(city) (\(place.code))" : city
    }

    /// "London time": a zone by its place, which is how a traveler thinks of it.
    static func zoneName(_ zone: TimeZone) -> String {
        zone.localizedName(for: .generic, locale: .current) ?? zone.identifier
    }

    /// "Lands in 4h 51m, 10:14 PM in London": how long is left, and what the clocks there will say.
    static func landing(of timeline: FlightTimeline, at now: Date) -> String {
        guard now < timeline.landing else { return String(localized: "Landing") }
        let left = duration(timeline.landing.timeIntervalSince(now))
        guard let place = timeline.plan.destination else { return String(localized: "Lands in \(left)") }
        // On the gate's clock, as the arrivals board gives it.
        let clock = time(timeline.landing.addingTimeInterval(FlightPlan.taxiIn), in: place.timeZone)
        return String(localized: "Lands in \(left), \(clock) in \(place.spokenCity.cityDisplay)")
    }

    /// Where the Qibla lies from a seat facing the nose. `relative` is degrees clockwise from the
    /// direction of travel, -180...180.
    static func qiblaPhrase(relative: Double) -> String {
        let side = relative >= 0
        // To the nearest five: the route's course is an estimate, and so is the nose.
        let angle = Int((abs(relative) / 5).rounded() * 5)
        switch angle {
        case ..<10:
            return String(localized: "Straight ahead, toward the nose")
        case ..<80:
            return (side ? String(localized: "\(angle)° to the right of the nose")
                         : String(localized: "\(angle)° to the left of the nose")).localizedDigits
        case ...100:
            return side ? String(localized: "To the right, toward the wing") : String(localized: "To the left, toward the wing")
        case ..<170:
            return (side ? String(localized: "Behind you on the right, \(angle)° from the nose")
                         : String(localized: "Behind you on the left, \(angle)° from the nose")).localizedDigits
        default:
            return String(localized: "Straight behind, toward the tail")
        }
    }
}

// MARK: - The page

/// The page's one programmatic door: an end of the flight being put together, or the form of a
/// flight already on. One optional, so the flag and the target cannot disagree and two can never
/// be raised at once (`PushItemDestination`).
private enum FlightDoor: Hashable {
    case origin, destination, setup
}

extension FlightTimeline {
    /// Degrees clockwise from the nose to the Qiblah, -180...180; nil on the ground.
    func qiblaFromNose(at now: Date) -> Double? {
        guard let reading = reading(at: now), let course = reading.course else { return nil }
        let qibla = FlightGeometry.bearing(from: reading.coordinate, to: FlightGeometry.kaaba)
        var relative = (qibla - course).truncatingRemainder(dividingBy: 360)
        if relative > 180 { relative -= 360 }
        if relative < -180 { relative += 360 }
        return relative
    }
}

/// Flight Mode's one page, under one card in every state (`FlightPass`). Off: the card with where
/// the flight starts and, if wanted, where it lands, and the one button that turns the mode on;
/// nothing has to be chosen. On and waiting for a fix: what it is waiting for. With a board: the
/// board. Either end can be tapped on the card in every state, and a flight that is on can be
/// changed, paused or ended under it.
///
/// Abu, 2026-12-12: "Doesn't work unless i put my arrival. Need to make it simpler UI and
/// prettier. Add support for no airports at all." The separate Add Your Flight form is gone from
/// the start: the two ends are on the card, both optional, and the button works with either,
/// both or neither.
struct FlightModeView: View {
    private let settings = Settings.shared
    @ObservedObject private var flight = FlightMode.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// The place the flight would start from, and the city whose times stand while it waits.
    @ObservedObject private var live = LiveState.shared
    @State private var confirmsEnd = false
    /// The flight being put together on the card while the mode is off.
    @State private var draft = FlightDraft(existing: nil)
    @State private var door: FlightDoor?
    /// The flight's globe over the whole screen, and what it grows out of (iOS 18).
    /// Holds the flight it opened on, which may land while it is up.
    @State private var globe: FlightTimeline?
    @Namespace private var globeZoom
    /// The prayer whose sky the card wears on the ground, read once as the page opens.
    @State private var groundPeriod: String?

    var body: some View {
        ScrollViewReader { proxy in
            page
                #if DEBUG
                .onAppear { scrollForDebug(proxy) }
                #endif
        }
    }

    private var page: some View {
        List {
            Group {
                stateSections
                // Once, outside the states above: the first fix swaps those, and a page pushed from
                // a row inside one of them went with it, in the middle of whatever was being typed.
                if let plan = flight.plan { manageSection(plan) }
                detectionSection
                lengthSection
                // The page's own two: how the mode works, and how to pray on board. The other
                // travel guides are a tap further, on How Flight Mode Works.
                TravelingGuideDoors(explainer: .flight, guides: ["PlanePrayerView"])
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(String(localized: "Flight Mode"))
        .pushDestination(item: $door) { door in
            switch door {
            case .origin:
                AirportPickerView(title: String(localized: "Departure Airport"), showsNearby: true, selection: originChoice)
            case .destination:
                AirportPickerView(title: String(localized: "Arrival Airport"), showsNearby: false, allowsNone: true,
                                  selection: destinationChoice)
            case .setup:
                FlightSetupView(existing: flight.plan)
            }
        }
        .fullScreenCover(item: $globe) { timeline in
            FlightGlobeViewer(timeline: timeline)
                .moonZoomTransition("flightGlobe", in: globeZoom)
        }
        .onAppear {
            flight.refresh()
            // Coming back from a door leaves what was chosen alone.
            if draft.destination == nil, !draft.originIsTheirs { freshDraft() }
            if groundPeriod == nil { groundPeriod = settings.skyPeriodName(at: Date()) }
            #if DEBUG
            applyDebugArguments()
            #endif
        }
        .onChange(of: draft.origin) { _ in draft.estimateArrival() }
        .onChange(of: draft.destination) { _ in draft.estimateArrival() }
        .onChange(of: draft.departure) { _ in draft.estimateArrival() }
        .onChange(of: flight.plan == nil) { off in
            // A flight that has ended leaves a clean card behind it, not its own two ends.
            guard off else { return }
            freshDraft()
        }
    }

    @ViewBuilder
    private var stateSections: some View {
        if let plan = flight.plan {
            if plan.isPaused {
                pausedSection(plan)
            } else if let timeline = flight.timeline {
                FlightBoardSections(timeline: timeline, showsQibla: true, globeZoom: globeZoom,
                                    openGlobe: { if door == nil { globe = timeline } },
                                    pickOrigin: { open(.origin) }, pickDestination: { openDestination() })
            } else {
                waitingSection(plan)
                locationProblemSection
            }
        } else {
            setupSections
        }
    }

    private func open(_ target: FlightDoor) {
        guard door == nil, globe == nil else { return }
        settings.hapticFeedback()
        door = target
    }

    /// Where it lands, for a flight that is on. Chosen on the ground it needs the time it leaves as
    /// well, which only the form asks for.
    private func openDestination() {
        open(flight.plan?.isWaiting == true && flight.takeoffGuess() == nil ? .setup : .destination)
    }

    /// Where the flight leaves from: the draft's while the mode is off, and at once the flight's own
    /// when it is on.
    private var originChoice: Binding<FlightPlace?> {
        Binding {
            flight.plan == nil ? draft.origin : flight.plan?.origin
        } set: { place in
            guard flight.plan != nil else {
                draft.origin = place
                draft.originIsTheirs = place != nil
                return
            }
            if let place { withAnimation { flight.choose(origin: place) } }
        }
    }

    private var destinationChoice: Binding<FlightPlace?> {
        Binding {
            flight.plan == nil ? draft.destination : flight.plan?.destination
        } set: { place in
            guard flight.plan != nil else {
                draft.destination = place
                return
            }
            _ = withAnimation { flight.choose(destination: place) }
        }
    }

    #if DEBUG
    /// `-flightScroll qibla|manage|automatic`: brings that part of the page up, for a screenshot
    /// of what lies under the card.
    private func scrollForDebug(_ proxy: ScrollViewProxy) {
        guard let target = UserDefaults.standard.string(forKey: "flightScroll") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { proxy.scrollTo("flight.\(target)", anchor: .top) }
    }

    @State private var appliedDebugArguments = false

    /// DEBUG launch arguments, for a simulator nobody can tap: `-flightDraftTo LHR` chooses where
    /// the flight being put together lands, `-flightDoor origin|destination|setup` opens that door.
    private func applyDebugArguments() {
        guard !appliedDebugArguments else { return }
        appliedDebugArguments = true
        let defaults = UserDefaults.standard
        if flight.plan == nil, let code = defaults.string(forKey: "flightDraftTo"),
           let place = Airports.airport(code: code)?.place {
            draft.destination = place
        }
        switch defaults.string(forKey: "flightDoor") {
        case "origin": door = .origin
        case "destination": door = .destination
        case "setup": door = .setup
        default: break
        }
    }
    #endif

    /// Where the flight leaves from, filled in once from where the phone last was: its airport,
    /// or the place itself where no airport is near (Abu, 2026-11-26: "base it off last known
    /// location for starting airport"). It can still be changed on the card.
    private func offerOrigin() {
        guard flight.plan == nil, !draft.originIsTheirs else { return }
        draft.origin = flight.lastKnownPlace()
    }

    /// A clean card, with the times of somebody already in the air where the phone thinks so.
    private func freshDraft() {
        draft = FlightDraft(existing: nil, takeoffGuess: flight.takeoffGuess())
        offerOrigin()
    }

    // MARK: Off

    /// The card and the button. Nothing is typed (Abu, 2026-11-26: "do we need both airports? ...
    /// shouldn't u be able to still tell?"): where it lands is the card's own optional slot, and
    /// the ticket's two times show only once that is chosen.
    @ViewBuilder
    private var setupSections: some View {
        Section {
            FlightPass(origin: draft.origin, destination: draft.destination, length: draft.length, distance: draft.wholeDistance,
                       period: groundPeriod, pickOrigin: { open(.origin) }, pickDestination: { open(.destination) }) {
                Text(offLine)
                    .font(.subheadline.weight(.semibold))
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }

        locationProblemSection

        if draft.destination != nil {
            Section(footer: Text(draft.arrivalFooter.localizedDigits)) {
                FlightTimeRows(draft: $draft)
            }
        }

        Section(footer: startFooter) {
            Button(action: start) {
                Text("Turn On Flight Mode")
                    .font(.body.weight(.semibold))
            }
            .buttonStyle(.glassAction)
            .disabled(!draft.canStart)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
    }

    /// What the card says while the mode is off: what the phone has noticed, if anything.
    private var offLine: String {
        switch flight.offer {
        case .flying: return String(localized: "You are on a plane")
        case .ended: return String(localized: "Your flight is kept: turn it on again to carry on")
        case let .lost(airport): return String(localized: "Last seen at \(FlightFormat.placeName(airport))")
        case .airport, nil: return String(localized: "Prayer times that follow the plane")
        }
    }

    /// What stops the flight starting, in red; otherwise how the mode finds the plane. What saying
    /// where it lands adds is said where that is chosen, not here: one thought under the button.
    @ViewBuilder
    private var startFooter: some View {
        if let problem = draft.problem {
            Text(problem.localizedDigits).foregroundColor(.red)
        } else if draft.destination == nil {
            Text(String(localized: "In the air your phone's GPS follows the plane, even in airplane mode. It reaches a phone best beside a window, with the app open.").namingThisDevice)
        }
    }

    private func start() {
        settings.hapticFeedback()
        if draft.destination == nil {
            // Only an airport they chose: one the phone guessed is the model's own to work out.
            withAnimation { flight.turnOn(from: draft.originIsTheirs ? draft.origin : nil) }
        } else if let plan = draft.plan(over: nil) {
            withAnimation { flight.begin(plan) }
        }
    }

    // MARK: On

    /// On, with nothing yet to follow: what Flight Mode is waiting for, in a line, and whose
    /// times stand meanwhile. While the GPS has been looking for a while it says so and for how
    /// long, and holds the screen on, so the lock does not cut the search short
    /// (`FlightMode.keepsScreenOn`).
    private func waitingSection(_ plan: FlightPlan) -> some View {
        Section {
            TimelineView(.periodic(from: .now, by: 15)) { context in
                let looking = flight.lookingForGPS(at: context.date)
                FlightPass(origin: plan.origin, destination: nil, plane: 0, period: groundPeriod,
                           badge: String(localized: "On"), pickOrigin: { open(.origin) },
                           pickDestination: { openDestination() }) {
                    if let problem = flight.locationProblem {
                        Text(FlightFormat.locationProblem(problem))
                            .font(.subheadline.weight(.semibold))
                    } else {
                        HStack(spacing: 8) {
                            // On the ground a search is answered in seconds, and says nothing.
                            if looking >= FlightFormat.searchWorthSaying {
                                ProgressView()
                                    .controlSize(.small)
                                    .tint(.white)
                            }
                            Text(FlightFormat.waitingStatus(for: plan, lookingFor: looking).localizedDigits)
                                .font(.subheadline.weight(.semibold))
                        }
                    }
                }
                .keepScreenAwake(while: flight.keepsScreenOn(at: context.date))
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        } footer: {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                waitingFooter(plan, looking: flight.lookingForGPS(at: context.date))
            }
        }
    }

    /// Under the waiting card, one thought: whose times stand until the plane is found, or, once
    /// the GPS has been looking for a few minutes, the way that needs no GPS at all.
    @ViewBuilder
    private func waitingFooter(_ plan: FlightPlan, looking: TimeInterval) -> some View {
        if flight.locationProblem != nil {
            EmptyView()
        } else if looking >= Self.offersNoGPSAfter {
            Text("No window? Choose where you land on the card, and the times are worked out without GPS.")
        } else if let here = settings.currentLocation?.displayCity, !here.isEmpty, plan.everAloft != true {
            Text("Until then the prayer times stay those of \(here).")
        }
    }

    /// How long the GPS looks before the page points at the other way to get the flight's times.
    private static let offersNoGPSAfter: TimeInterval = 3 * 60

    /// Location off for this app, or only approximate: the GPS can never follow the plane, and
    /// nothing on the page would say why it "never finds" the flight. Said once, with the way to
    /// mend it. A flight with both ends chosen still works: its times come from the ticket.
    @ViewBuilder
    private var locationProblemSection: some View {
        if let problem = flight.locationProblem {
            Section {
                HStack(alignment: .top, spacing: 12) {
                    AccentIconChip(systemImage: "location.slash.fill", tint: .orange)
                        .accessibilityHidden(true)
                    Text(problem == .off
                         ? String(localized: "Location is off for \(AppIdentifiers.displayName) in the Settings app. Prayer times and the Qiblah need it.")
                         : String(localized: "Precise Location is off for \(AppIdentifiers.displayName) in the Settings app. Flight Mode needs it to follow the plane."))
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 2)

                Button {
                    settings.hapticFeedback()
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url, options: [:], completionHandler: nil)
                    }
                } label: {
                    SettingsActionLabel(title: String(localized: "Open Settings"), systemImage: "gear")
                }
                .tint(settings.accentColor.color)
            }
        }
    }

    /// Paused: the flight as it was left, whose times stand meanwhile, and the way back into it.
    @ViewBuilder
    private func pausedSection(_ plan: FlightPlan) -> some View {
        Section {
            FlightPass(origin: plan.origin, destination: plan.destination,
                       arrives: plan.hasDestination ? plan.landing : nil,
                       length: plan.length, distance: plan.wholeDistance, plane: 0.5, period: groundPeriod, badge: String(localized: "Paused")) {
                Text(pausedLine)
                    .font(.subheadline.weight(.semibold))
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }

        Section {
            Button {
                settings.hapticFeedback()
                withAnimation { flight.resume() }
            } label: {
                Text("Resume Flight Mode")
                    .font(.body.weight(.semibold))
            }
            .buttonStyle(.glassAction)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
    }

    private var pausedLine: String {
        guard let here = settings.currentLocation?.displayCity, !here.isEmpty else {
            return String(localized: "Prayer times are the ground's until you resume")
        }
        return String(localized: "Prayer times are those of \(here) until you resume")
    }

    /// A door and two buttons, in cards of their own (Design Grammar, section 8: a card holds doors
    /// or controls, never both).
    @ViewBuilder
    private func manageSection(_ plan: FlightPlan) -> some View {
        Section(header: Text("THIS FLIGHT")) {
            NavigationLink(destination: LazyDestination { FlightSetupView(existing: plan) }) {
                SettingsRowLabel(title: String(localized: "Flight Details"), systemImage: "pencil",
                                 subtitle: String(localized: "Airports, times, a delay"), tint: SettingsTint.prayer)
            }
            .tint(settings.accentColor.color)
            .id("flight.manage")
        }

        Section(footer: Text("Paused, your flight is kept and prayer times go back to the ground's until you resume. Ending it removes it.")) {
            // Resuming is the card's own button.
            if !plan.isPaused {
                Button {
                    settings.hapticFeedback()
                    withAnimation { flight.pause() }
                } label: {
                    SettingsActionLabel(title: String(localized: "Pause Flight Mode"), systemImage: "pause.circle")
                }
                .tint(settings.accentColor.color)
            }

            Button {
                settings.hapticFeedback()
                confirmsEnd = true
            } label: {
                SettingsActionLabel(title: String(localized: "End Flight Mode"), systemImage: "xmark.circle")
            }
            .tint(settings.accentColor.color)
            // On the button that asks, so the dialog comes out of it (Abu, 2026-12-12).
            .confirmationDialog(String(localized: "End Flight Mode?"), isPresented: $confirmsEnd, titleVisibility: .visible) {
                Button(String(localized: "End Flight Mode")) {
                    settings.hapticFeedback()
                    withAnimation { flight.end(arrived: false) }
                }
                if !plan.isPaused {
                    Button(String(localized: "Pause Instead")) {
                        settings.hapticFeedback()
                        withAnimation { flight.pause() }
                    }
                }
            } message: {
                Text(String(localized: "Prayer times and notifications go back to the place your phone last found.").namingThisDevice)
            }
        }
    }

    /// Any two airports, or the closest and the farthest from one: a page of its own, as it has nothing to do with the
    /// flight that is on.
    private var lengthSection: some View {
        Section {
            NavigationLink(destination: LazyDestination { FlightLengthView() }) {
                SettingsRowLabel(title: FlightLengthView.title, systemImage: "globe.americas.fill",
                                 subtitle: String(localized: "Between two airports, or the closest and farthest"), tint: SettingsTint.prayer)
            }
            .tint(settings.accentColor.color)
            .id("flight.length")
        }
    }

    private var detectionSection: some View {
        Section(header: Text("AUTOMATIC")) {
            // The long version is on How Flight Mode Works; here, what it does in a line.
            SettingsToggle(String(localized: "Turn On Automatically"),
                           caption: Self.automaticCaption,
                           isOn: $adhanSettings.flightAutomatic)
                .id("flight.automatic")

            TabSectionToggle(section: .adhanFlight)
                .id("flight.onTab")
        }
    }

    /// Under the switch here and on the card that asks. Off, the card on the Adhan tab still asks.
    static let automaticCaption = String(localized: "On by itself in the air, and a notification at an airport")
}

/// The door to Flight Mode from a page outside the settings: the plane guide's own section on it.
struct FlightModeDoorRow: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var body: some View {
        NavigationLink(destination: LazyDestination { FlightModeView() }) {
            SettingsRowLabel(title: SettingsAdhanPage.flightMode.title, systemImage: SettingsAdhanPage.flightMode.systemImage,
                             subtitle: SettingsAdhanPage.flightMode.caption, tint: SettingsTint.prayer)
        }
        .tint(settings.accentColor.color)
    }
}

/// One point of the introduction: a chip, what it is, and the sentences that say it.
private struct FlightIntroRow: View {
    let systemImage: String
    let title: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AccentIconChip(systemImage: systemImage, tint: SettingsTint.prayer)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(title.localizedDigits)
                    .font(.body.weight(.semibold))
                    .foregroundColor(.primary)
                Text(text.localizedDigits)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - How Flight Mode Works

/// "How Flight Mode Works": what the mode does, how it finds the plane, what it changes on the
/// Adhan tab, and what stays the traveler's own call (Abu, 2026-12-09: "for flight mode and
/// traveling mode should be a button or something that says learn more and it opens the thing
/// about it"). The page's own introduction shows only while the mode is off; this is the whole
/// story at any time.
///
/// Two doors lead here, both under the page's name: the Flight Mode page's LEARN MORE group, which
/// pushes it, and the Learn More button under the flight's board on the Adhan tab, which raises it
/// as a sheet (`asSheet`). Wherever a sentence of the Flight Mode page says the same thing, this
/// page uses that sentence, so the two never drift apart.
struct FlightModeExplainer: View {
    /// The accent the page's doors and close button wear, kept live.
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    /// Raised over the Adhan tab: a sheet with the close button.
    var asSheet = false

    static var title: String { String(localized: "How Flight Mode Works") }

    var body: some View {
        List {
            Group {
                Section(header: Text("PRAYER TIMES IN THE AIR")) {
                    FlightIntroRow(systemImage: "airplane",
                                   title: String(localized: "Each prayer at the plane's own time"),
                                   text: String(localized: "A plane covers a time zone an hour, so the times for the city you left, or for the ground beneath you, are not when a prayer comes in for you. Flight Mode follows the plane and gives the time each prayer will reach it."))
                    DataChartBlock(title: String(localized: "How Much of the Day Passes in an Hour"),
                                   note: String(localized: "At \(Measurement(value: FlightDayPace.kilometresAnHour, unit: UnitSpeed.kilometersPerHour).formatted(.measurement(width: .abbreviated, usage: .general, numberFormatStyle: .number.precision(.fractionLength(0))))), as far north as Milan or Minneapolis. Flying east you meet the sun and the prayers come sooner; flying west you follow it and they come later.")) {
                        FlightDayPace()
                    }
                    FlightIntroRow(systemImage: NewerSymbol.named("sun.horizon.fill"),
                                   title: String(localized: "By the sun you can see"),
                                   text: String(localized: "From cruising height the sun sets about a quarter of an hour later than on the ground below, and dawn comes earlier. You pray, and break a fast, by the sky outside your own window, so the times allow for the height."))
                    DataChartBlock(title: String(localized: "Why the Sun Sets Later Up There"),
                                   note: String(localized: "The Earth's curve and the plane's height are drawn far larger than they are.")) {
                        FlightHorizonPicture()
                    }
                    FlightIntroRow(systemImage: "bell.fill",
                                   title: String(localized: "A notification for each one"),
                                   text: String(localized: "Once the plane's course is known, from GPS or from where you land, a notification is set for each prayer. They need no signal, so they arrive in airplane mode, with the phone's short tone instead of the adhan. After landing, the times are the arrival city's.").namingThisDevice)
                    FlightIntroRow(systemImage: "snowflake",
                                   title: String(localized: "Over the far north"),
                                   text: String(localized: "On a route over the Arctic the sun may not rise for a whole day in winter, or not set in summer. Five prayers are still due in every 24 hours, so there the times are estimated from the nearest place where the sun rises and sets, and the board marks each one as estimated."))
                }

                Section(header: Text("HOW IT WORKS")) {
                    DataChartBlock(title: String(localized: "From the gate to the ground again")) {
                        FlightStagesPicture()
                    }
                    FlightIntroRow(systemImage: "location.fill",
                                   title: String(localized: "One tap to start"),
                                   text: [String(localized: "Nothing to type: the flight starts from where your phone last was.").namingThisDevice,
                                          String(localized: "In the air your phone's GPS follows the plane, even in airplane mode. It reaches a phone best beside a window, with the app open.").namingThisDevice]
                                       .joined(separator: " "))
                    FlightIntroRow(systemImage: "airplane.arrival",
                                   title: String(localized: "Choose Where You Land"),
                                   text: String(localized: "With where you land, every prayer of the flight is worked out at once and its notification is set, so the times reach you even if GPS never reaches your seat."))
                    FlightIntroRow(systemImage: "wand.and.stars",
                                   title: String(localized: "Turn On Automatically"),
                                   text: [String(localized: "When your phone's GPS shows a plane's speed and height, Flight Mode turns itself on, then asks whether to keep it. At an airport it only asks, on the Adhan tab, and nothing changes until you answer.").namingThisDevice,
                                          String(localized: "With this off, nothing turns on by itself and no notification is sent, but the Adhan tab still asks.")]
                                       .joined(separator: " "))
                    FlightIntroRow(systemImage: "clock.arrow.circlepath",
                                   title: String(localized: "Times that correct themselves"),
                                   text: String(localized: "The airport your phone was last seen at is taken as where you left from, and the takeoff and landing are worked out from it. Each new GPS position corrects them, and you can change any of it."))
                    FlightIntroRow(systemImage: "pause.fill",
                                   title: String(localized: "Pause or end it"),
                                   text: String(localized: "Pausing goes back to the ground's prayer times and keeps the flight for when you resume. If you end it and are still in the air, the Adhan tab keeps a button to turn it on again."))
                }

                Section(header: Text("WHAT CHANGES")) {
                    FlightIntroRow(systemImage: "list.bullet",
                                   title: String(localized: "The flight's prayers on the Adhan tab"),
                                   text: String(localized: "In the air they stand in place of the sky and the prayer list, each at the time it reaches the plane."))
                    FlightIntroRow(systemImage: "globe.americas.fill",
                                   title: String(localized: "Where the plane is"),
                                   text: String(localized: "A globe shows the plane on its route, with its speed, height and position, and where night has fallen. Tap it to open it full screen, turn it and zoom in. It is drawn from a map kept inside the app, so it needs no signal."))
                    FlightIntroRow(systemImage: "arrow.triangle.merge",
                                   title: String(localized: "Where to pray each one"),
                                   text: String(localized: "Once it knows where you land, the board says beside each prayer that comes in during the flight whether it may be joined with the prayer before it on the ground before you board, whether it can wait for the ground after you land, or whether its time ends in the air, so it is prayed on board."))
                    DataChartBlock(title: String(localized: "Three Places to Pray"),
                                   note: String(localized: "The blue is the flight, the bar a prayer's time, and the check where you can pray it.")) {
                        FlightWherePicture()
                    }
                    DataChartBlock(title: String(localized: "When a time ends"),
                                   note: String(localized: "Fajr ends at sunrise. Dhuhr and Asr are to be prayed before the sun yellows, taken here as half an hour before sunset, and Maghrib and Isha before the middle of the night.")) {
                        FlightEndsPicture()
                    }
                    DataChartBlock(title: String(localized: "Qiblah from your seat"),
                                   note: String(localized: "The compass points from where the plane is, and under it the same direction is given from the nose, worked out from the route. If the two disagree, metal in the cabin has turned the compass: go by the route, the seat-back map or the crew. In an obligatory prayer, stand and face it if you are able, and turn if the plane turns. If you are not able, pray as you can.")) {
                        FlightSeatPicture()
                    }
                    FlightIntroRow(systemImage: "suitcase.fill",
                                   title: String(localized: "Traveling Mode"),
                                   text: String(localized: "It comes on with the takeoff, so prayers are shortened and combined. It stays on after you land if you are away from home."))
                    FlightIntroRow(systemImage: "airplane.arrival",
                                   title: String(localized: "After you land"),
                                   text: String(localized: "Once your phone finds itself on the ground, Flight Mode ends by itself, tells you, and the arrival city's times and notifications take over.").namingThisDevice)
                }

                Section(header: Text("YOUR CHOICE")) {
                    FlightIntroRow(systemImage: "eye.fill",
                                   title: String(localized: "The sky decides"),
                                   text: String(localized: "These times are a calculation. Where they and the sky disagree, go by the sky: Maghrib has not come while the sun is still in sight, and Fajr is prayed once the dawn is sure. If you are fasting, stop eating at the time shown."))
                    FlightIntroRow(systemImage: "figure.walk",
                                   title: String(localized: "You are a traveler"),
                                   text: String(localized: "Once you have left your own city, Dhuhr, Asr and Isha are 2 rakahs, and Dhuhr may be joined with Asr, Maghrib with Isha. At an airport inside your own city they are still prayed in full, and scholars differ on joining there: Ibn al-Uthaymin allowed it when the second prayer would otherwise be missed on the flight, and Ibn Baz did not."))
                }

                TravelingGuideDoors()
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(Self.title)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                if asSheet { ExplainerCloseButton() }
            }
        }
    }
}

// MARK: - The board

/// A flight's prayers, as List sections: the flight itself, what comes in before takeoff, what
/// comes in on board, where the Qibla is from the seat, and the first prayers after landing.
/// Each row keeps its own clock (a `TimelineView`), so the host never re-renders to count down.
struct FlightBoardSections: View {
    let timeline: FlightTimeline
    /// On the Adhan tab the flight's card opens the Flight Mode page; on that page it is nil. The tab's
    /// board also leads with the countdown, as the tab does on the ground, and its headers wear the
    /// icons every header of the tab wears.
    var open: (() -> Void)? = nil
    /// On the Adhan tab, the Learn More button under the board, raising How Flight Mode Works. The
    /// page has its own door to it, in LEARN MORE, and passes nil.
    var learnMore: (() -> Void)? = nil
    /// The Qiblah from the seat right under the card: on the page. On the Adhan tab it stands under
    /// the compass, above all of this (`DateAndLocationSection`).
    var showsQibla = false
    /// The globe over the whole screen, and the namespace it grows out of.
    var globeZoom: Namespace.ID? = nil
    var openGlobe: () -> Void = {}
    /// On the page, each end of the flight on the card opens its picker.
    var pickOrigin: (() -> Void)? = nil
    var pickDestination: (() -> Void)? = nil

    @ObservedObject private var flight = FlightMode.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.skyPageFill) private var skyPageFill
    /// The countdown has counted its last prayer: its section goes, instead of standing there empty.
    @State private var countdownIsOver = false

    private var plan: FlightPlan { timeline.plan }

    var body: some View {
        let now = Date()
        let aloft = flight.status == .inFlight
        let countsDown = open != nil && aloft && !countdownIsOver && FlightCountdown.pair(in: timeline, at: now) != nil

        if countsDown {
            Section(header: PrayerCountdown.header) {
                FlightCountdown(timeline: timeline) { countdownIsOver = true }
            }
        }

        Section {
            if skyPageFill {
                // The whole tab is the sky, so the card stands on the same ground as the tab's others.
                card(countsDown: countsDown)
            } else {
                card(countsDown: countsDown)
                    .listRowBackground(Color.clear)
            }
        }

        if aloft, showsQibla {
            // Why it may differ from the compass, and what to do when the seat cannot be left, are on
            // How Flight Mode Works and in the plane guide; the row says which way.
            Section(header: header(String(localized: "QIBLAH FROM YOUR SEAT"), icon: "location.north.line.fill")) {
                FlightQiblaRow(timeline: timeline)
                    .id("flight.qibla")
            }
        }

        if !aloft {
            let ahead = timeline.events.filter { $0.phase == .beforeTakeoff && $0.time > now.addingTimeInterval(-30 * 60) }
            if !ahead.isEmpty {
                Section(header: header(String(localized: "BEFORE TAKEOFF"), icon: "airplane.departure"), footer: originFooter) {
                    ForEach(ahead) { FlightPrayerRow(event: $0, timeline: timeline, zone: nil) }
                }
            }
        }

        Section(header: header(String(localized: "ON THIS FLIGHT"), icon: "clock.fill"), footer: Text(onBoardFooter.localizedDigits)) {
            let onBoard = timeline.inFlight
            if onBoard.isEmpty {
                if plan.hasDestination {
                    EmptyStateView("No prayer comes in during this flight.", symbol: "airplane")
                } else {
                    // With nowhere to land, the board only looks as far ahead as the course is held.
                    EmptyStateView(String(localized: "No prayer comes in over the next \(FlightFormat.duration(FlightPlan.openEndedHorizon)).").localizedDigits,
                                   symbol: "airplane")
                }
            } else {
                ForEach(onBoard) { FlightPrayerRow(event: $0, timeline: timeline, zone: nil) }
            }
        }

        FlightSunSection(timeline: timeline, header: header(String(localized: "THE SUN ON THIS FLIGHT"), icon: "sun.max.fill"))

        if let destination = plan.destination {
            let landed = Array(timeline.events.filter { $0.phase == .afterLanding }.prefix(3))
            if !landed.isEmpty {
                Section(header: header(String(localized: "AFTER YOU LAND"), icon: "airplane.arrival"),
                        footer: Text("In \(destination.spokenCity.cityDisplay), on its own clock (\(FlightFormat.zoneName(destination.timeZone))).")) {
                    ForEach(landed) { FlightPrayerRow(event: $0, timeline: timeline, zone: destination.timeZone) }
                }
            }
        }

        // Under the whole board, as the traveling list's Learn More sits under its list.
        if let learnMore {
            Section {
                LearnMoreButton(action: learnMore)
                    .listRowBackground(Color.clear)
            }
        }
    }

    private func card(countsDown: Bool) -> some View {
        FlightCard(timeline: timeline, open: open, showsNext: !countsDown, globeZoom: globeZoom, openGlobe: openGlobe,
                   pickOrigin: pickOrigin, pickDestination: pickDestination)
            .listRowInsets(EdgeInsets())
    }

    /// The tab's headers carry an icon, the settings pages' do not.
    private func header(_ title: String, icon: String) -> SectionIconHeader {
        SectionIconHeader(title, icon: open == nil ? nil : icon)
    }

    @ViewBuilder
    private var originFooter: some View {
        if let origin = plan.origin {
            Text("In \(origin.spokenCity.cityDisplay), before the plane leaves the ground.")
        }
    }

    /// Whose clock and, while nothing but the ticket says where the plane is, how sure. What a
    /// traveler prays, and that the sky outranks the table, are on How Flight Mode Works: said
    /// under every list they were a paragraph nobody read (Abu, 2026-12-12: "too much info").
    private var onBoardFooter: String {
        var sentences = [String(localized: "On your phone's clock (\(FlightFormat.zoneName(.current))).").namingThisDevice]
        if plan.anchor == nil {
            sentences.append(String(localized: "Estimated: allow 10 minutes either way, and go by the sky you can see."))
        }
        return sentences.joined(separator: " ")
    }
}

/// The flight on the board. In the air it is the globe (`FlightAloftCard`); before takeoff, and in
/// the minutes after the landing time, the pass with the route's arc.
private struct FlightCard: View {
    let timeline: FlightTimeline
    let open: (() -> Void)?
    /// Off where the countdown stands over the card and already says it.
    var showsNext = true
    var globeZoom: Namespace.ID? = nil
    var openGlobe: () -> Void = {}
    /// On the page, the way to say where the flight leaves from and lands; nil where the card is a
    /// button of its own.
    var pickOrigin: (() -> Void)? = nil
    var pickDestination: (() -> Void)? = nil

    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared

    private var plan: FlightPlan { timeline.plan }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let now = context.date
            Group {
                if let reading = timeline.reading(at: now) {
                    FlightAloftCard(timeline: timeline, reading: reading, now: now, period: period(at: now),
                                    open: open, showsNext: showsNext, globeZoom: globeZoom, openGlobe: openGlobe,
                                    pickOrigin: open == nil ? pickOrigin : nil,
                                    pickDestination: open == nil ? pickDestination : nil)
                } else {
                    FlightPass(origin: plan.origin, destination: plan.destination,
                               departs: plan.origin == nil ? nil : timeline.takeoff,
                               arrives: plan.hasDestination ? timeline.landing : nil,
                               length: plan.length, distance: plan.wholeDistance,
                               plane: now >= timeline.takeoff ? 1 : 0,
                               flown: now >= timeline.takeoff,
                               period: period(at: now),
                               badge: String(localized: "On"),
                               pickOrigin: open == nil ? pickOrigin : nil,
                               pickDestination: open == nil ? pickDestination : nil,
                               open: open) {
                        Text(statusLine(at: now).localizedDigits)
                            .font(.subheadline.weight(.semibold))
                        if showsNext, let next = FlightCard.nextLine(in: timeline, at: now) {
                            Text(next.localizedDigits)
                                .font(.subheadline.weight(.semibold))
                        }
                    }
                }
            }
            .onTapGesture {
                guard let open else { return }
                settings.hapticFeedback()
                open()
            }
            // Its parts stay apart for VoiceOver: the globe is a button of its own, and the header
            // carries the card's (`FlightPassFrame`).
            .accessibilityElement(children: .contain)
        }
    }

    /// The sky the card wears: the prayer that is in for the plane, so at Maghrib over the ocean
    /// the card is the colour of the window.
    private func period(at now: Date) -> String? {
        timeline.current(at: now).map { settings.flightPrayer(for: $0).nameTransliteration }
    }

    private func statusLine(at now: Date) -> String {
        if now < timeline.takeoff {
            return String(localized: "Takes off in \(FlightFormat.duration(timeline.takeoff.timeIntervalSince(now)))")
        }
        return String(localized: "Landing")
    }

    /// "Next: Fajr in 2h 37m": the one thing the card is opened for, wherever on the journey it falls.
    static func nextLine(in timeline: FlightTimeline, at now: Date) -> String? {
        guard let next = timeline.next(after: now) else { return nil }
        let name = Settings.shared.flightPrayer(for: next).displayName
        return String(localized: "Next: \(name) in \(FlightFormat.duration(next.time.timeIntervalSince(now)))")
    }
}

/// In the air: the Earth with the aircraft in the middle of it, the flight's two ends and how fast
/// and how high it is in the four corners (a globe leaves its corners free), and under it where it
/// is. Below the tear line, the one thing the card is opened for, the next prayer, and the landing.
///
/// Abu, 2026-12-12: "too overwhelming too much info. Make it prettier. Also I still can't find my
/// coordinates when I'm on a flight ... Would be cool to also tell me speed ... see the whole
/// globe and I can see where I am on the plane".
private struct FlightAloftCard: View {
    let timeline: FlightTimeline
    let reading: FlightReading
    let now: Date
    var period: String?
    var open: (() -> Void)? = nil
    var showsNext = true
    var globeZoom: Namespace.ID? = nil
    var openGlobe: () -> Void = {}
    /// On the page, the two upper corners open their pickers; an empty one asks where it lands.
    var pickOrigin: (() -> Void)? = nil
    var pickDestination: (() -> Void)? = nil

    private var plan: FlightPlan { timeline.plan }

    private static let globeSize: CGFloat = 196

    var body: some View {
        let next = showsNext ? FlightCard.nextLine(in: timeline, at: now) : nil
        FlightPassFrame(period: period, badge: String(localized: "In the air"), open: open) {
            VStack(spacing: 6) {
                ZStack {
                    globe
                    corners
                }
                .frame(height: Self.globeSize)

                position
                if plan.hasDestination, plan.origin != nil { FlightProgress(timeline: timeline, now: now) }
            }
            .frame(maxWidth: .infinity)
        } lines: {
            if let next {
                Text(next.localizedDigits)
                    .font(.headline)
            }
            if plan.hasDestination {
                Text(FlightFormat.landing(of: timeline, at: now).localizedDigits)
                    .font(showsNext ? .subheadline : .subheadline.weight(.semibold))
                    .opacity(showsNext ? 0.9 : 1)
            } else if next == nil {
                Text("In the air")
                    .font(.headline)
            }
        }
    }

    /// The Earth, a button of its own: it opens full screen to be turned and zoomed (Abu, 2026-12-21:
    /// "I can't open it and expand it and play around with it"). The arrows beside it say so.
    private var globe: some View {
        Button {
            Settings.shared.hapticFeedback()
            openGlobe()
        } label: {
            FlightGlobe(scene: .flight(timeline, reading: reading, at: now))
                .equatable()
                .frame(width: Self.globeSize, height: Self.globeSize)
                .modifier(FlightGlobeZoomSource(namespace: globeZoom))
                .contentShape(Circle())
                .overlay(alignment: .trailing) {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.footnote.weight(.bold))
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Color.white.opacity(0.22)))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                        .offset(x: 48)
                }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Globe with your plane on it"))
        .accessibilityHint(String(localized: "Opens full screen"))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("flightGlobe")
    }

    /// The two ends above, speed and height below. A fixed globe leaves them a fixed room, so they
    /// follow the reader's text size only part of the way.
    private var corners: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                if plan.origin != nil || pickOrigin != nil {
                    FlightPassEnd(place: plan.origin, label: String(localized: "From"), trailing: false,
                                  name: String(localized: "Departure Airport"), pick: pickOrigin, compact: true)
                }
                Spacer(minLength: 0)
                if plan.destination != nil || pickDestination != nil {
                    FlightPassEnd(place: plan.destination, label: String(localized: "To"), trailing: true,
                                  name: String(localized: "Arrival Airport"), pick: pickDestination, compact: true)
                }
            }
            Spacer(minLength: 0)
            HStack(alignment: .bottom, spacing: 0) {
                measure(String(localized: "Speed"), FlightFormat.speed(reading.speed), trailing: false)
                Spacer(minLength: 0)
                measure(String(localized: "Altitude"), FlightFormat.altitude(reading.altitude), trailing: true)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    private func measure(_ label: String, _ value: String, trailing: Bool) -> some View {
        VStack(alignment: trailing ? .trailing : .leading, spacing: 1) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .textCase(.uppercase)
                .opacity(0.75)
            Text(value)
                .font(.system(.subheadline, design: .rounded).weight(.bold).monospacedDigit())
        }
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }

    /// Where the aircraft is, and whether the GPS or the timetable says so.
    private var position: some View {
        VStack(spacing: 1) {
            Text(FlightFormat.position(reading.coordinate))
                .font(.subheadline.weight(.semibold).monospacedDigit())
            Text(source.localizedDigits)
                .font(.caption2)
                .opacity(0.8)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Position"))
        .accessibilityValue("\(FlightFormat.position(reading.coordinate)), \(source)")
    }

    private var source: String {
        guard let fixed = reading.fixedAt else {
            return String(localized: "Estimated from your flight's times · no GPS fix yet")
        }
        // A fix is taken once a minute, so one younger than two is the newest there is.
        let age = now.timeIntervalSince(fixed)
        guard age >= 2 * 60 else { return String(localized: "From GPS, just now") }
        return String(localized: "GPS \(FlightFormat.duration(age)) ago")
    }

}

/// How much of the flight is behind the plane: a line with the plane on it, and "5h 32m of 10h 23m flown".
private struct FlightProgress: View {
    let timeline: FlightTimeline
    let now: Date

    var body: some View {
        let whole = max(timeline.landing.timeIntervalSince(timeline.takeoff), 60)
        let flown = min(max(now.timeIntervalSince(timeline.takeoff), 0), whole)
        VStack(spacing: 3) {
            GeometryReader { geometry in
                let width = geometry.size.width, at = 9 + (width - 18) * CGFloat(flown / whole)
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.28)).frame(height: 4)
                    Capsule().fill(Color.white).frame(width: at, height: 4)
                    Image(systemName: "airplane")
                        .font(.system(size: 14, weight: .bold))
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                        .position(x: at, y: 9)
                }
                .frame(height: 18)
            }
            .frame(height: 18)
            .environment(\.layoutDirection, .leftToRight)
            .flipsForRightToLeftLayoutDirection(true)

            Text(String(localized: "\(FlightFormat.duration(flown)) of \(FlightFormat.duration(whole)) flown").localizedDigits)
                .font(.caption.weight(.semibold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.top, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Flight Time"))
        .accessibilityValue(String(localized: "\(FlightFormat.duration(flown)) of \(FlightFormat.duration(whole)) flown"))
    }
}

/// The card's globe as what the full-screen one grows out of, where there is a namespace for it.
private struct FlightGlobeZoomSource: ViewModifier {
    let namespace: Namespace.ID?

    func body(content: Content) -> some View {
        if let namespace {
            content.moonZoomSource("flightGlobe", in: namespace)
        } else {
            content
        }
    }
}

// MARK: - The pass

/// The card every state of the mode wears: the sky of its hour, the mode's name and its state in
/// a word across the top, whatever the state has to show (`middle`), a tear line, and under it
/// what the screen has to say (`lines`). One face for the page (Abu, 2026-12-12: "simpler UI and
/// prettier").
///
/// The sky is the Adhan tab's own (`SkyPalette`, the traveler's colours if they changed them)
/// under the same kind of scrim the sky card uses, so white reads on whichever two were picked.
struct FlightPassFrame<Middle: View, Lines: View>: View {
    /// The prayer whose sky the card wears.
    var period: String?
    /// The state in a word, in the corner ("On", "In the air"); nil shows none.
    var badge: String? = nil
    /// What the whole card opens (the Adhan tab's): it says so with a chevron, and VoiceOver finds
    /// the button on the header.
    var open: (() -> Void)? = nil
    /// The card's name; How Long Is a Flight? wears the card under its own.
    var title = String(localized: "Flight Mode")
    @ViewBuilder var middle: () -> Middle
    @ViewBuilder var lines: () -> Lines

    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    /// The Adhan tab with the sky all over it: the row's own ground is the card's then.
    @Environment(\.skyPageFill) private var skyPageFill

    /// A List card's own corners, which this one stands among.
    private static var cornerRadius: CGFloat {
        if #available(iOS 26.0, *) { return 26 }
        return 18
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)

        VStack(alignment: .leading, spacing: 12) {
            if let open {
                header
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { open() }
            } else {
                header
            }

            middle()

            FlightTearLine()
                .stroke(style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [3, 5]))
                .frame(height: 1)
                .opacity(0.38)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                lines()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundColor(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if !skyPageFill { sky.clipShape(shape) }
        }
        .overlay {
            if !skyPageFill { shape.strokeBorder(Color.white.opacity(0.12), lineWidth: 1) }
        }
        .contentShape(shape)
    }

    private var header: some View {
        HStack(spacing: 6) {
            Image(systemName: "airplane")
                .font(.caption2.weight(.heavy))
                .accessibilityHidden(true)
            Text(title)
                .font(.caption2.weight(.heavy))
                .textCase(.uppercase)

            Spacer(minLength: 8)

            if let badge {
                Text(badge)
                    .font(.caption2.weight(.heavy))
                    .textCase(.uppercase)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(ChipShape(.caption2).fill(Color.white.opacity(0.24)))
            }
            if open != nil {
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .opacity(0.8)
                    .accessibilityHidden(true)
            }
        }
    }

    private var sky: some View {
        let key = SkyPalette.editableKey(for: period)
        return ZStack {
            LinearGradient(colors: settings.skyGradientColors(forPrayer: period), startPoint: .top, endPoint: .bottom)
            if key == "Isha" || key == "Fajr" {
                FlightStars().opacity(key == "Isha" ? 1 : 0.5)
            }
            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.34), location: 0),
                    .init(color: .black.opacity(0.22), location: 0.5),
                    .init(color: .black.opacity(0.48), location: 1),
                ],
                startPoint: .top, endPoint: .bottom)
        }
    }
}

/// The card on the ground, a boarding pass: FROM and TO in the airports' own letters and the route
/// between them with the plane on it. Off, waiting for a fix, and set up with a flight still to
/// leave all wear it; in the air the globe takes the route's place (`FlightAloftCard`).
struct FlightPass<Lines: View>: View {
    var origin: FlightPlace?
    var destination: FlightPlace?
    /// Printed under each end, on that end's own clock.
    var departs: Date? = nil
    var arrives: Date? = nil
    /// How long the whole flight is and how far, under the arc (Abu, 2027-01-01: "mention clearly in flight mode how
    /// long the flight is"); nil where it is not known.
    var length: TimeInterval? = nil
    var distance: Double? = nil
    /// Where the plane is drawn along the route, 0...1.
    var plane: Double = 0.5
    /// Whether the way behind the plane is drawn as flown.
    var flown = false
    /// The prayer whose sky the pass wears.
    var period: String?
    /// The state in a word, in the corner ("On"); nil shows none.
    var badge: String? = nil
    var title = String(localized: "Flight Mode")
    /// Each end as a button, while the flight is being put together.
    var pickOrigin: (() -> Void)? = nil
    var pickDestination: (() -> Void)? = nil
    /// What the whole pass opens (the Adhan tab's).
    var open: (() -> Void)? = nil
    @ViewBuilder var lines: () -> Lines

    var body: some View {
        FlightPassFrame(period: period, badge: badge, open: open, title: title) {
            HStack(alignment: .top, spacing: 10) {
                FlightPassEnd(place: origin, label: String(localized: "From"), time: departs, trailing: false,
                              name: String(localized: "Departure Airport"), pick: pickOrigin)
                VStack(spacing: 0) {
                    FlightArc(plane: plane, flown: flown, openEnded: destination == nil)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                    if let length { FlightLengthWords(length: length, distance: distance) }
                }
                .padding(.top, 10)
                FlightPassEnd(place: destination, label: String(localized: "To"), time: arrives, trailing: true,
                              name: String(localized: "Arrival Airport"), pick: pickDestination)
            }
        } lines: {
            lines()
        }
    }
}

/// How long the whole flight is, the largest words between its two ends, and how far under them.
private struct FlightLengthWords: View {
    let length: TimeInterval
    var distance: Double? = nil

    var body: some View {
        VStack(spacing: 0) {
            Text(FlightFormat.duration(length))
                .font(.system(.title3, design: .rounded).weight(.bold).monospacedDigit())
            if let distance {
                Text(FlightFormat.distance(distance))
                    .font(.caption.weight(.semibold))
                    .opacity(0.85)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Flight Time"))
        .accessibilityValue([FlightFormat.duration(length), distance.map(FlightFormat.distance)].compactMap { $0 }.joined(separator: ", "))
    }
}

/// One end of the flight: its label, the airport's letters (a pin for a place that is not an
/// airport, a dashed slot for one not chosen), and the city and time under them. `compact` is a
/// corner of the globe's card, where there is room for the letters alone, or for the city's name
/// where there are none.
struct FlightPassEnd: View {
    var place: FlightPlace?
    var label: String
    var time: Date? = nil
    var trailing: Bool
    /// What VoiceOver calls this end.
    var name: String
    var pick: (() -> Void)? = nil
    var compact = false

    var body: some View {
        if let pick {
            Button(action: pick) { column.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(name)
                .accessibilityValue(place.map(FlightFormat.placeName) ?? String(localized: "Not set"))
                .accessibilityAddTraits(.isButton)
        } else {
            column
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(name)
                .accessibilityValue(place.map(FlightFormat.placeName) ?? String(localized: "Not set"))
        }
    }

    private var column: some View {
        VStack(alignment: trailing ? .trailing : .leading, spacing: 1) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .textCase(.uppercase)
                .opacity(0.75)

            if compact, let place, !place.isAirport {
                Text(verbatim: place.spokenCity.cityDisplay)
                    .font(.subheadline.weight(.bold))
                    .lineLimit(2)
                    .multilineTextAlignment(trailing ? .trailing : .leading)
            } else {
                letters
            }

            if let place, !compact {
                Text(verbatim: place.spokenCity.cityDisplay)
                    .font(.caption.weight(.semibold))
                if let time {
                    Text(FlightFormat.time(time, in: place.timeZone))
                        .font(.caption2)
                        .opacity(0.85)
                }
            } else if place == nil {
                Text(pick == nil ? String(localized: "Not set") : String(localized: "Choose"))
                    .font(.caption.weight(.semibold))
                if pick != nil, trailing, !compact {
                    Text("OPTIONAL")
                        .font(.caption2)
                        .opacity(0.75)
                }
            }
        }
        .lineLimit(compact ? 2 : 1)
        .minimumScaleFactor(0.75)
        .frame(maxWidth: compact ? 96 : 128, alignment: trailing ? .trailing : .leading)
        .fixedSize(horizontal: true, vertical: false)
    }

    private var letters: some View {
        HStack(spacing: 4) {
            if let place, place.isAirport {
                Text(verbatim: place.code)
                    .font(.system(.title, design: .rounded).weight(.bold))
                    .lineLimit(1)
            } else if place != nil {
                Image(systemName: "mappin.and.ellipse")
                    .font(.title2.weight(.bold))
            } else {
                Image(systemName: pick == nil ? "questionmark" : "plus")
                    .font(.subheadline.weight(.bold))
                    .frame(width: 48, height: 30)
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                        .opacity(0.8))
            }
            if pick != nil, place != nil {
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.heavy))
                    .opacity(0.7)
            }
        }
        .frame(minHeight: 36)
    }
}

/// The pass's tear line.
private struct FlightTearLine: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        }
    }
}

/// A night sky's stars: the same few every time, so the card does not twinkle as it redraws.
private struct FlightStars: View {
    private static let stars: [(x: CGFloat, y: CGFloat, size: CGFloat, alpha: Double)] = [
        (0.06, 0.30, 1.6, 0.7), (0.14, 0.12, 1.2, 0.5), (0.23, 0.44, 1.4, 0.45), (0.31, 0.20, 2.0, 0.8),
        (0.39, 0.07, 1.2, 0.5), (0.47, 0.36, 1.3, 0.4), (0.55, 0.15, 1.8, 0.75), (0.63, 0.48, 1.2, 0.4),
        (0.70, 0.09, 1.4, 0.6), (0.78, 0.28, 2.0, 0.8), (0.86, 0.14, 1.2, 0.5), (0.93, 0.40, 1.5, 0.55),
        (0.18, 0.62, 1.2, 0.3), (0.52, 0.66, 1.3, 0.3), (0.84, 0.60, 1.2, 0.3),
    ]

    var body: some View {
        Canvas { context, size in
            for star in Self.stars {
                let rect = CGRect(x: star.x * size.width, y: star.y * size.height, width: star.size, height: star.size)
                context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(star.alpha)))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The route as an arc with the plane on it. It runs from the origin's side to the destination's,
/// so it mirrors with the layout (the card names the origin first on whichever side the language
/// starts from). With nowhere to land, the far half fades out and ends on an open ring.
private struct FlightArc: View {
    var plane: Double
    var flown: Bool
    var openEnded: Bool

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width, height = geometry.size.height
            let start = CGPoint(x: 5, y: height - 6)
            let end = CGPoint(x: max(width - 5, 6), y: height - 6)
            let route = Path { path in
                path.move(to: start)
                path.addQuadCurve(to: end, control: CGPoint(x: width / 2, y: 18 - height))
            }
            let at = min(max(plane, 0), 1)
            let here = Self.point(on: route, at: at) ?? start
            let ahead = Self.point(on: route, at: min(1, at + 0.03)) ?? end
            let behind = Self.point(on: route, at: max(0, at - 0.03)) ?? start

            ZStack {
                route
                    .stroke(Color.white.opacity(0.65), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.5, 6]))
                    .mask(
                        LinearGradient(colors: [.white, .white, openEnded ? .white.opacity(0.15) : .white],
                                       startPoint: .leading, endPoint: .trailing))
                if flown {
                    route.trimmedPath(from: 0, to: at)
                        .stroke(Color.white, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                }
                Circle()
                    .fill(Color.white)
                    .frame(width: 7, height: 7)
                    .position(start)
                Group {
                    if openEnded {
                        Circle().strokeBorder(Color.white.opacity(0.55), lineWidth: 1.5)
                    } else {
                        Circle().fill(Color.white)
                    }
                }
                .frame(width: 7, height: 7)
                .position(end)

                Image(systemName: "airplane")
                    .font(.system(size: 17, weight: .bold))
                    .rotationEffect(.radians(atan2(ahead.y - behind.y, ahead.x - behind.x)))
                    .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
                    .position(here)
            }
        }
        // Laid out left to right inside, then mirrored once as a whole. A right-to-left layout
        // already mirrors `.position`, so the flip below mirrored the dots and the plane a second
        // time, back to the left-to-right side, while the route (a path, which a layout never
        // mirrors) was mirrored once: in Arabic the plane sat at the wrong end of its own line (2026-12-25).
        .environment(\.layoutDirection, .leftToRight)
        .flipsForRightToLeftLayoutDirection(true)
        .accessibilityHidden(true)
    }

    /// The point a fraction of the way along a path, by length.
    private static func point(on path: Path, at fraction: Double) -> CGPoint? {
        path.trimmedPath(from: 0, to: max(fraction, 0.001)).currentPoint
    }
}

/// One prayer of the journey: its symbol and name, its time, and how long until it (or that it has
/// come). Aboard, a second line says whether its time outlasts the flight.
private struct FlightPrayerRow: View {
    let event: FlightPrayerEvent
    let timeline: FlightTimeline
    /// The clock the time is printed on: nil is the phone's.
    let zone: TimeZone?

    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var body: some View {
        let prayer = settings.flightPrayer(for: event)
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let now = context.date
            let isCurrent = timeline.current(at: now)?.id == event.id
            let isPast = event.time <= now && !isCurrent
            HStack(alignment: .center, spacing: 12) {
                AccentIconChip(systemImage: prayer.image,
                               tint: isCurrent ? settings.accentColor.color : SettingsTint.prayer)
                    .opacity(isPast ? 0.5 : 1)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(prayer.displayName)
                        .font(.body.weight(isCurrent ? .bold : .semibold))
                        .foregroundColor(isPast ? .secondary : .primary)
                    if let note = note(at: now) {
                        Text(note.localizedDigits)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    Text(FlightFormat.time(event.time, in: zone))
                        .font(.body.weight(.semibold).monospacedDigit())
                        .foregroundColor(isPast ? .secondary : .primary)
                    Text(relative(at: now, isCurrent: isCurrent))
                        .font(.caption)
                        .foregroundColor(isCurrent ? settings.accentColor.color : .secondary)
                }
            }
            .padding(.vertical, 2)
            .accessibilityElement(children: .combine)
        }
    }

    private func relative(at now: Date, isCurrent: Bool) -> String {
        if isCurrent { return String(localized: "Now") }
        if event.time > now { return String(localized: "in \(FlightFormat.duration(event.time.timeIntervalSince(now)))") }
        return String(localized: "\(FlightFormat.duration(now.timeIntervalSince(event.time))) ago")
    }

    /// The second line: what a traveler needs to decide where to pray this one, as it stands at
    /// this minute. Once on board, "before you board" is no longer advice, and once a time has
    /// run out there is nothing left to say of it.
    private func note(at now: Date) -> String? {
        if event.kind == .sunrise { return String(localized: "Fajr's time ends") }
        if event.kind == .maghrib, let until = event.sunReturnsUntil, event.phase == .beforeTakeoff {
            return String(localized: "The sun comes back into view as the plane climbs, until \(FlightFormat.time(until)). Maghrib has already come in.")
        }
        guard event.phase == .inFlight else { return nil }
        if event.fromNearestLatitude {
            return String(localized: "Estimated from the nearest place where the sun rises and sets today")
        }
        if event.fromNightPortion {
            // In summer the sky never gets dark enough for the angle; on a winter night cut short
            // by flying east it would, but later than the far north's rule lets Isha wait. Either
            // way this is what was done, which is all the row should claim.
            return String(localized: "Set from the length of the night, the rule for the far north")
        }
        // Where to pray it, in the order the guide gives (How to Pray on a Plane): on the ground
        // before boarding, on the ground after landing, and on board only when the time would
        // otherwise run out.
        func name(_ kind: FlightPrayerKind) -> String { kind.name.prayerDisplay }
        func onBoard(until end: Date?) -> String? {
            guard let end, end > now else { return nil }
            return String(localized: "Its time ends in the air, at \(FlightFormat.time(end)): pray it on board")
        }
        switch timeline.advice(for: event) {
        case let .joinBeforeBoarding(with: partner, end):
            // The gate closes well before the wheels leave the ground.
            guard now < timeline.takeoff.addingTimeInterval(-FlightPlan.taxiOut) else { return onBoard(until: end) }
            return String(localized: "May be joined with \(name(partner)) on the ground before you board")
        case .waitsForLanding:
            return String(localized: "Its time lasts until after you land")
        case let .joinAfterLanding(with: follower):
            return String(localized: "May wait for the ground, joined with \(name(follower)) after you land")
        case let .onBoard(end):
            return onBoard(until: end)
        case nil:
            return nil
        }
    }
}

/// Where the Qibla is from a seat: a plane seen from above, nose up, with the Qibla on its rim.
/// Under the compass on the Adhan tab and under the card on the page (Abu, 2026-12-21: "put the
/// flight qibla at the top underneath that").
struct FlightQiblaRow: View {
    let timeline: FlightTimeline

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            if let relative = timeline.qiblaFromNose(at: context.date) {
                HStack(spacing: 14) {
                    dial(relative: relative)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(FlightFormat.qiblaPhrase(relative: relative))
                            .font(.body.weight(.semibold))
                        Text("From the plane's route: your compass should agree")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
            } else if context.date >= timeline.landing {
                // On the runway the nose follows the taxiways, not the route.
                EmptyStateView("The plane is landing, so go by the Qiblah compass now.", symbol: "location.north.line")
            } else {
                EmptyStateView("The Qiblah from your seat shows once the plane is in the air.", symbol: "location.north.line")
            }
        }
    }

    /// Left to right whatever the language: a right-to-left layout mirrors rotations, and the
    /// Qibla would point to the wrong wing (the compass's own rule, `QiblaView`).
    private func dial(relative: Double) -> some View {
        ZStack {
            Circle()
                .stroke(Color.secondary.opacity(0.35), lineWidth: 1.5)
            Image(systemName: "airplane")
                .font(.system(size: 22, weight: .semibold))
                .rotationEffect(.degrees(-90))
                .foregroundColor(.secondary)
            Image(systemName: "arrowtriangle.up.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(settings.accentColor.color)
                .offset(y: -31)
                .rotationEffect(.degrees(relative))
        }
        .frame(width: 72, height: 72)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

// MARK: - The Adhan tab's row

/// The time left and the bar in the air, on the flight's own times: the tab's plain countdown card, in a
/// row of its own (Abu, 2026-12-24: "for flight mode section put it underneath countdown", which the tab
/// did not have in the air). It moves on by itself as each prayer comes in.
struct FlightCountdown: View {
    @ObservedObject private var adhanSettings = AdhanSettings.shared

    let timeline: FlightTimeline
    /// Nothing is left to count.
    var ended: () -> Void = {}

    var body: some View {
        // A schedule's last time never draws (measured 2026-12-28), so one that never comes stands after the
        // flight's last prayer: that one came in without this being drawn again, and `ended` was not called.
        TimelineView(.explicit(timeline.events.map(\.time) + [.distantFuture])) { _ in
            if let pair = Self.pair(in: timeline, at: Date()) {
                PrayerCountdown(presentation: .flight, flight: pair)
                    .equatable()
            } else {
                Color.clear.frame(height: 1).onAppear(perform: ended)
            }
        }
    }

    /// The prayer that is in for the plane and the one after it; nil without both.
    static func pair(in timeline: FlightTimeline, at now: Date) -> PrayerCountdown.Pair? {
        guard let current = timeline.current(at: now), let next = timeline.next(after: now) else { return nil }
        let settings = Settings.shared
        return .init(current: settings.flightPrayer(for: current), next: settings.flightPrayer(for: next))
    }
}

/// The Adhan tab's one card for Flight Mode outside the flight itself: a flight set up and still to
/// leave (opens the page), and the landing (its X puts it away). The same card Traveling Mode wears
/// (`JourneyCard`). In the air the tab shows the whole board instead (`FlightBoardSections`).
struct FlightModeBanner: View {
    enum Kind: Equatable {
        /// On, with nothing yet to follow (`FlightPlan.isWaiting`).
        case waiting(FlightPlan)
        case upcoming(FlightTimeline)
        /// Kept, and changing nothing until it is resumed.
        case paused(FlightPlan)
        case arrived(FlightMode.Arrival)
    }

    let kind: Kind
    let action: () -> Void

    @ObservedObject private var systemSettings = SystemSettings.shared

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            JourneyCard(symbol: symbol, title: title, detail: detail(at: context.date),
                        open: hasLanded ? nil : action, route: route,
                        close: hasLanded ? action : nil, closeIdentifier: "flightLandedClose")
                // The search runs only while the app is in front: the lock must not end it.
                .keepScreenAwake(while: isWaiting && FlightMode.shared.keepsScreenOn(at: context.date))
        }
    }

    /// Both ends in the airports' own letters, with how long it takes over the line. Drawn once it is
    /// known where the plane lands.
    private var route: JourneyRoute? {
        let plan: FlightPlan
        var length: String?
        switch kind {
        case .waiting(let waiting), .paused(let waiting):
            plan = waiting
        case .upcoming(let timeline):
            plan = timeline.plan
            length = FlightFormat.duration(timeline.landing.timeIntervalSince(timeline.takeoff))
        case .arrived:
            return nil
        }
        guard let origin = plan.origin, let destination = plan.destination else { return nil }
        return JourneyRoute(from: Self.end(origin, label: String(localized: "From")),
                            to: Self.end(destination, label: String(localized: "To")), note: length)
    }

    /// "LAX" under its city; a place that is no airport under "From".
    private static func end(_ place: FlightPlace, label: String) -> JourneyRoute.End {
        place.isAirport ? .init(label: place.spokenCity.cityDisplay, name: place.code)
                        : .init(label: label, name: place.spokenCity.cityDisplay)
    }

    private var hasLanded: Bool {
        if case .arrived = kind { return true }
        return false
    }

    private var isWaiting: Bool {
        if case .waiting = kind { return true }
        return false
    }

    private var symbol: String {
        switch kind {
        case .arrived: return "airplane.arrival"
        case .paused: return "pause.fill"
        case .waiting, .upcoming: return "airplane.departure"
        }
    }

    private var title: String {
        switch kind {
        case .waiting:
            return String(localized: "Flight Mode is on")
        case let .upcoming(timeline):
            if let city = timeline.plan.destination?.spokenCity.cityDisplay {
                return String(localized: "Flight Mode · to \(city)")
            }
            return String(localized: "Flight Mode")
        case .paused:
            return String(localized: "Flight Mode is paused")
        case let .arrived(arrival):
            guard let city = arrival.place?.spokenCity.cityDisplay else { return String(localized: "Flight Mode has ended") }
            return String(localized: "Landed in \(city)")
        }
    }

    private func detail(at now: Date) -> String {
        switch kind {
        case let .waiting(plan):
            if let problem = FlightMode.shared.locationProblem { return FlightFormat.locationProblem(problem) }
            return FlightFormat.waitingStatus(for: plan, lookingFor: FlightMode.shared.lookingForGPS(at: now))
        case let .upcoming(timeline):
            let leaves = String(localized: "Takes off in \(FlightFormat.duration(timeline.takeoff.timeIntervalSince(now)))")
            let count = timeline.inFlight.filter { $0.kind != .sunrise }.count
            let onBoard = count == 0 ? String(localized: "no prayer comes in on board")
                                     : String(localized: "prayers on board: \(count)")
            return FlightFormat.dotted([leaves, onBoard])
        case .paused:
            return String(localized: "Your flight is kept: open to resume or end it")
        case let .arrived(arrival):
            // Only when the destination was taken on trust: with a fix, the phone's own place rules.
            if arrival.adopted, let city = arrival.place?.spokenCity.cityDisplay {
                return String(localized: "Prayer times are for \(city) now, until your phone finds where you are").namingThisDevice
            }
            return String(localized: "Prayer times follow your phone's location again").namingThisDevice
        }
    }
}

// MARK: - The Adhan tab's location in the air

/// The Adhan tab's location row while the aircraft is in the air: where it is now, in place of
/// the city the phone last found on the ground (Abu, 2026-12-12: "I still can't find my
/// coordinates when I'm on a flight u don't tell me u keep to the old city and coordinates"), with
/// the compass beside it as on the ground. It pointed from that old city, and was taken away for it;
/// now it points from the aircraft (Abu, 2026-12-21, on a real flight: "Surprisingly the qibla works
/// properly on the airplane ... so maybe keep that there"). Written as the ground's row is
/// (`CurrentLocationRow`): the place, and the date under it.
struct FlightLocationRow<Compass: View>: View {
    @ObservedObject private var adhanSettings = AdhanSettings.shared

    let timeline: FlightTimeline
    /// The compass at the row's end, the Adhan tab's own (`DateAndLocationSection`).
    @ViewBuilder let compass: () -> Compass

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @Environment(\.appearance) private var appearance

    var body: some View {
        HStack {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                place(timeline.reading(at: context.date))
            }
            Spacer(minLength: 8)
            compass()
        }
        .foregroundColor(.primary)
        .contentShape(Rectangle())
    }

    private func place(_ reading: FlightReading?) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "airplane")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(settings.adhanInk(.place))
                    .accessibilityHidden(true)
                Text("In the air")
                    .font(.headline)
            }
            if let hijriDate = settings.hijriDate {
                Text(AppLanguage.isArabicScript ? appearance.tashkeel(hijriDate.arabic.localizedDigits) : hijriDate.companionLine)
                    .font(.subheadline)
                    .foregroundStyle(Color.primary.opacity(0.75))
            }
            if let reading {
                Text(FlightFormat.position(reading.coordinate))
                    .font(.caption.monospacedDigit())
                    .foregroundColor(.secondary)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .contentShape(Rectangle())
        .contextMenu {
            if let reading {
                Button {
                    settings.hapticFeedback()
                    AppClipboard.copy(String(format: "%.4f, %.4f", reading.coordinate.latitude,
                                                         reading.coordinate.longitude))
                } label: {
                    Label("Copy Coordinates", systemImage: "doc.on.doc")
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The card that asks

/// Flight Mode is off and may be wanted: at an airport, in the air with it off, last heard from at an
/// airport, or after a flight was ended on the way (`FlightMode.offer`). A card on the Adhan tab that
/// stays until it is answered. It was only a dialog, and any tap beside that dialog put the question
/// away for twelve hours (Abu, 2026-12-21: "I got the notification asking if I was going to fly but I
/// never saw a section in the app to choose").
///
/// It asks whether Automatic is on or off (Abu, 2026-12-24): off, nothing is sent and nothing turns
/// itself on, and the card carries the switch.
struct FlightOfferCard: View {
    let offer: FlightMode.Offer
    /// Turned on: the page opens, with where it lands to choose.
    let turnedOn: () -> Void
    /// How Flight Mode Works, in the tab's one sheet.
    let learnMore: () -> Void

    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared

    var body: some View {
        JourneyCard(symbol: symbol, title: title, detail: message,
                    // In the air there is nothing to put off: the card goes when the phone is down.
                    close: canDecline ? { withAnimation(.easeInOut) { FlightMode.shared.declineOffer() } } : nil,
                    closeLabel: String(localized: "Not Now"), closeIdentifier: "flightOfferNo",
                    actions: [.init(title: String(localized: "Turn On"), spoken: String(localized: "Turn On Flight Mode"), isMain: true,
                                    identifier: "flightOfferOn") {
                        withAnimation(.easeInOut) { FlightMode.shared.turnOn() }
                        turnedOn()
                    }, .init(title: String(localized: "Learn More"), identifier: "flightLearnMore", perform: learnMore)],
                    automatic: automatic)
    }

    private var automatic: JourneyCard.Automatic? {
        guard !settings.flightAutomatic else { return nil }
        return .init(caption: FlightModeView.automaticCaption,
                     isOn: Binding(get: { settings.flightAutomatic }, set: { on in
                         settings.hapticFeedback()
                         withAnimation(.easeInOut) { settings.flightAutomatic = on }
                     }))
    }

    private var canDecline: Bool {
        switch offer {
        case .airport, .lost: return true
        case .flying, .ended: return false
        }
    }

    private var symbol: String {
        switch offer {
        case .airport: return "airplane.departure"
        case .lost, .flying, .ended: return "airplane"
        }
    }

    private var title: String {
        switch offer {
        case .airport: return String(localized: "Flying Today?")
        case .lost: return String(localized: "Are You in the Air?")
        case .flying: return String(localized: "You Are on a Plane")
        case .ended: return String(localized: "Still Flying?")
        }
    }

    private var message: String {
        switch offer {
        case let .airport(place):
            return String(localized: "You are at \(place.name). Turn on Flight Mode and each prayer's time will follow the plane.")
        case let .lost(place):
            return String(localized: "Your phone was last seen at \(place.name). Flight Mode gives each prayer's time for where the plane is.").namingThisDevice
        case .flying:
            return String(localized: "The times below are for the ground. Flight Mode gives each prayer's time for where the plane is.")
        case .ended:
            return String(localized: "You ended Flight Mode on the way. Turn it on again and your flight carries on where it is now.")
        }
    }
}

// MARK: - The sun from the window

/// The sun over the whole flight, seen from the plane: how high it stands over the horizon outside the
/// window, with each prayer on the line where it comes in (Abu, 2026-12-21: "I still want a solar
/// graph"). The day's own chart (`DayAndNightView`) is drawn for one city; in the air the sun is
/// chased or met, so its day is longer or shorter than any city's.
struct FlightSunSection: View {
    let timeline: FlightTimeline
    let header: SectionIconHeader

    var body: some View {
        if let curve = FlightSunCurve(timeline) {
            Section(header: header) {
                TimelineView(.everyMinute) { context in
                    DataChartBlock(title: String(localized: "How high the sun is from the plane"), note: note) {
                        FlightSunChart(curve: curve, now: context.date)
                    }
                }
                .id("flight.sun")
            }
        }
    }

    private var note: String {
        String(localized: "Measured from the horizon outside your window, which lies lower from the air. Flying east the sun's day runs shorter, and flying west longer.")
    }
}

/// The sun's height along a flight: a hundred or so points, cheap enough to work out as it is drawn.
struct FlightSunCurve: Equatable {
    struct Sample: Identifiable, Equatable {
        let date: Date
        /// Degrees over the horizon as it is seen from there: 0 is the sun's edge going under it.
        let height: Double
        var id: Date { date }
    }

    struct Marker: Identifiable, Equatable {
        let event: FlightPrayerEvent
        let height: Double
        var id: String { event.id }
    }

    let start: Date
    let end: Date
    let takeoff: Date
    let landing: Date
    let samples: [Sample]
    let markers: [Marker]

    /// An hour on the ground either side of the flight, where there is ground to stand on.
    @MainActor
    init?(_ timeline: FlightTimeline) {
        let plan = timeline.plan, path = plan.path
        let margin: TimeInterval = 60 * 60
        let start = plan.origin == nil ? timeline.takeoff : timeline.takeoff.addingTimeInterval(-margin)
        let end = plan.hasDestination ? timeline.landing.addingTimeInterval(margin) : timeline.landing
        func height(at date: Date) -> Double? {
            guard let state = path.state(at: date) else { return nil }
            return SunQibla.position(at: date, latitude: state.coordinate.latitude, longitude: state.coordinate.longitude).altitude
                + FlightPrayerRules.horizonAngle + FlightPrayerRules.horizonDip(altitude: state.altitude)
        }
        // Every five minutes, and never more points than the chart has pixels for.
        let step = max(5 * 60, end.timeIntervalSince(start) / 240)
        let samples = stride(from: 0, through: end.timeIntervalSince(start), by: step).compactMap { offset -> Sample? in
            let date = start.addingTimeInterval(offset)
            return height(at: date).map { Sample(date: date, height: $0) }
        }
        guard samples.count > 2 else { return nil }
        self.start = start
        self.end = end
        self.takeoff = timeline.takeoff
        self.landing = timeline.landing
        self.samples = samples
        self.markers = timeline.events.filter { $0.time >= start && $0.time <= end }.compactMap { event in
            height(at: event.time).map { Marker(event: event, height: $0) }
        }
    }

    func fraction(_ date: Date) -> Double {
        date.timeIntervalSince(start) / max(end.timeIntervalSince(start), 1)
    }

    func height(near date: Date) -> Double? {
        samples.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }?.height
    }

    /// Whole hours for the axis: as few as read at a glance.
    var hours: [Date] {
        let span = end.timeIntervalSince(start) / 3600
        let step = span <= 5 ? 1 : span <= 9 ? 2 : span <= 14 ? 3 : 4
        let calendar = Calendar.current
        var hour = calendar.dateInterval(of: .hour, for: start)?.start ?? start
        var result: [Date] = []
        while hour <= end {
            if hour >= start, calendar.component(.hour, from: hour) % step == 0 { result.append(hour) }
            hour = hour.addingTimeInterval(3600)
        }
        return result
    }
}

private struct FlightSunChart: View {
    @ObservedObject private var adhanSettings = AdhanSettings.shared

    let curve: FlightSunCurve
    let now: Date

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var body: some View {
        let accent = settings.accentColor.color
        let heights = curve.samples.map(\.height)
        // Whole 15° steps, with room over the highest point for a prayer's name.
        let low = min(((heights.min() ?? -15) / 15).rounded(.down) * 15, -15)
        let high = max(((heights.max() ?? 30) / 15).rounded(.up) * 15 + 15, 15)
        let here = now >= curve.start && now <= curve.end ? curve.height(near: now) : nil

        Chart {
            ForEach(curve.samples) { sample in
                AreaMark(x: .value("Time", sample.date),
                         yStart: .value("Horizon", 0),
                         yEnd: .value("Height", max(sample.height, 0)))
                    .foregroundStyle(accent.opacity(0.16))
            }
            ForEach(curve.samples) { sample in
                LineMark(x: .value("Time", sample.date), y: .value("Height", sample.height))
                    .foregroundStyle(accent)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
            RuleMark(y: .value("Horizon", 0))
                .foregroundStyle(Color.secondary)
                .lineStyle(StrokeStyle(lineWidth: 1))
            // Where the wheels leave the ground and touch it again.
            ForEach([(curve.takeoff, "airplane.departure"), (curve.landing, "airplane.arrival")], id: \.1) { moment, symbol in
                if (0.001...0.999).contains(curve.fraction(moment)) {
                    RuleMark(x: .value("Time", moment))
                        .foregroundStyle(Color.secondary.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 1))
                    // Under the top edge, beside its line: at the bottom it sat on the hours.
                    PointMark(x: .value("Time", moment), y: .value("Height", high))
                        .symbolSize(0)
                        .annotation(position: .bottomTrailing, spacing: 3) {
                            Image(systemName: symbol)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                }
            }
            if let here {
                RuleMark(x: .value("Now", now))
                    .foregroundStyle(Color.secondary)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                PointMark(x: .value("Time", now), y: .value("Height", here))
                    .symbol {
                        Circle()
                            .fill(accent)
                            .frame(width: 12, height: 12)
                            .background(Circle().fill(.background).padding(-2.5))
                    }
            }
            ForEach(curve.markers) { marker in
                PointMark(x: .value("Time", marker.event.time), y: .value("Height", marker.height))
                    .foregroundStyle(accent)
                    .symbolSize(40)
                    .annotation(position: labelPosition(marker), spacing: 4) {
                        Text(name(marker))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .fixedSize()
                    }
            }
        }
        .chartXScale(domain: curve.start...curve.end)
        .chartYScale(domain: low...high)
        .chartXAxis {
            AxisMarks(values: curve.hours) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                // Not at the two ends, where the label would spill out of the card.
                if let date = value.as(Date.self), (0.07...0.9).contains(curve.fraction(date)) {
                    AxisValueLabel(format: ClockFormat.hourFormat)
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: stride(from: (low / 30).rounded(.up) * 30, through: high, by: 30).map { $0 }) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                AxisValueLabel(anchor: .trailing) {
                    if let degrees = value.as(Double.self) { Text(verbatim: "\(Int(degrees).formatted())°") }
                }
            }
        }
        // The time under the finger and how high the sun stands; within ten minutes of a prayer it
        // snaps to the prayer's own minute, as the day's chart does.
        .dataChartScrub { proxy, location in
            guard let near = proxy.dataNearest(curve.samples, toX: location.x, at: \.date) else { return nil }
            var date = near.item.date
            var height = near.item.height
            var x = near.x
            var title = FlightFormat.time(date)
            if let marker = curve.markers.min(by: { abs($0.event.time.timeIntervalSince(date)) < abs($1.event.time.timeIntervalSince(date)) }),
               abs(marker.event.time.timeIntervalSince(date)) <= 600, let markerX = proxy.position(forX: marker.event.time) {
                date = marker.event.time
                height = marker.height
                x = markerX
                title = [FlightFormat.time(date), name(marker)].joined(separator: JoinSeparator.dot)
            }
            return DataScrubPoint(
                id: date, x: x,
                dots: proxy.position(forY: height).map { [DataScrubPoint.Dot(y: $0, color: accent)] } ?? [],
                callout: DataCallout(title, value: DayAndNightView.heightText(height)))
        }
        .frame(height: 220)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "How high the sun is from the plane"))
        .accessibilityValue(curve.markers.map { marker in
            "\(name(marker)), \(FlightFormat.time(marker.event.time)), \(DayAndNightView.heightText(marker.height))"
        }.joined(separator: "; "))
    }

    private func name(_ marker: FlightSunCurve.Marker) -> String {
        settings.flightPrayer(for: marker.event).displayName
    }

    /// Over the line by day and under it by night, and inside the card at its two ends.
    private func labelPosition(_ marker: FlightSunCurve.Marker) -> AnnotationPosition {
        let place = curve.fraction(marker.event.time)
        let before = curve.height(near: marker.event.time.addingTimeInterval(-600)) ?? marker.height
        let after = curve.height(near: marker.event.time.addingTimeInterval(600)) ?? marker.height
        // On the side the line does not run through, and never out over the card's edge.
        if after - before > 0.5 {
            return place < 0.15 || (marker.event.kind == .fajr && place < 0.85) ? .bottomTrailing : .topLeading
        }
        if before - after > 0.5 {
            return place > 0.85 || (marker.event.kind == .isha && place > 0.15) ? .bottomLeading : .topTrailing
        }
        return place < 0.15 ? .topTrailing : place > 0.85 ? .topLeading : .top
    }
}

// MARK: - Setting up a flight

/// A flight being put together: its two ends and the ticket's two times, what the distance makes
/// of them, and what stops it being started. The page's card fills one in while the mode is off
/// (both ends optional), and the form fills one in for a flight already on.
///
/// It keeps apart what the traveler chose from what was worked out: a chosen airport or time stands,
/// and everything else follows (Abu, 2026-12-21: "if I give u a departure airport and an arrival
/// airport and the time I got there update the arrival time").
struct FlightDraft: Equatable {
    var origin: FlightPlace?
    /// The traveler chose the origin, rather than the phone guessing it.
    var originIsTheirs: Bool
    var destination: FlightPlace?
    /// Leaving the gate; or leaving the ground, for a flight already in the air (`isFlying`).
    var departure: Date
    var departureIsTheirs: Bool
    var arrival: Date
    /// Once the traveler has set the arrival, the estimate stops overwriting it.
    var arrivalIsTheirs: Bool
    /// Already in the air: the departure is when it took off, and there is no gate time to wait for.
    var isFlying: Bool
    /// The fix of a flight already being followed in the air: there is no gate time to give
    /// then, only where it lands, and what is left is measured from here.
    var anchor: FlightFix?
    /// When the phone thinks the plane took off, if it thinks it is in the air.
    private var takeoffGuess: Date?

    /// `takeoffGuess`: the phone thinks it is in the air, and left about then
    /// (`FlightMode.takeoffGuess`). Without it a flight set up over the ocean was read as leaving in
    /// ten minutes (Abu, 2026-12-21: "I'm like dawg Im obviously flying").
    init(existing: FlightPlan?, takeoffGuess: Date? = nil) {
        self.takeoffGuess = takeoffGuess
        origin = existing?.origin
        originIsTheirs = existing?.originIsTheirs == true
        destination = existing?.destination
        if let existing, !existing.isWaiting {
            isFlying = existing.detected
            departure = existing.departure
            departureIsTheirs = existing.departureIsGuess != true
        } else {
            // Nothing is known of when it leaves: in the air, about when the phone was last heard
            // from; on the ground, most likely the next departure on the board.
            isFlying = takeoffGuess != nil
            departure = takeoffGuess.map(Self.toFiveMinutes) ?? Self.nextQuarterHour()
            departureIsTheirs = false
        }
        arrival = existing?.arrival ?? departure.addingTimeInterval(3 * 60 * 60)
        arrivalIsTheirs = existing?.arrival != nil && existing?.arrivalIsEstimate != true
        anchor = existing?.detected == true ? existing?.anchor : nil
    }

    /// A flight being followed in the air from a fix.
    var isAloft: Bool { anchor != nil }

    private static func nextQuarterHour() -> Date {
        let quarter: TimeInterval = 15 * 60
        return Date(timeIntervalSinceReferenceDate: (Date().timeIntervalSinceReferenceDate / quarter).rounded(.up) * quarter)
    }

    private static func toFiveMinutes(_ date: Date) -> Date {
        let step: TimeInterval = 5 * 60
        return Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / step).rounded(.down) * step)
    }

    /// "Already in the Air", on or off: the departure starts again from what that makes likely.
    mutating func setFlying(_ flying: Bool) {
        guard flying != isFlying else { return }
        isFlying = flying
        departureIsTheirs = false
        departure = flying ? Self.toFiveMinutes(takeoffGuess ?? Date().addingTimeInterval(-30 * 60)) : Self.nextQuarterHour()
        estimateArrival()
    }

    /// From where the flight is measured: the origin, or for a flight in the air its last fix.
    var distance: Double? {
        guard let start = anchor?.coordinate ?? origin?.coordinate, let destination else { return nil }
        return FlightGeometry.distance(from: start, to: destination.coordinate)
    }

    /// Gate to gate for a flight still to leave: the distance at an airliner's cruise, plus the
    /// taxi and the slower climb and descent. In the air: what is left, at the speed the GPS gave.
    var estimatedArrival: Date? {
        guard let distance else { return nil }
        if let anchor {
            return anchor.time.addingTimeInterval(distance / max(anchor.speed, 180) + 8 * 60 + FlightPlan.taxiIn)
        }
        return departure.addingTimeInterval((isFlying ? 0 : FlightPlan.taxiOut) + FlightPlan.airTime(over: distance) + FlightPlan.taxiIn)
    }

    /// Keeps the arrival at the estimate until the traveler sets their own.
    mutating func estimateArrival() {
        if isFlying, !isAloft, !departureIsTheirs, let distance {
            // Nobody aboard has landed yet: a guess that says so is too early.
            let latest = Self.toFiveMinutes(Date().addingTimeInterval(25 * 60 - FlightPlan.airTime(over: distance)))
            if departure < latest { departure = latest }
        }
        guard !arrivalIsTheirs, let estimatedArrival else { return }
        arrival = estimatedArrival
    }

    /// Under the two times: how far, how long, and which of them are only estimates so far.
    /// How long the whole flight is, gate to gate, by the two times set for it (or worked out); nil while nobody knows.
    var length: TimeInterval? {
        guard destination != nil, origin != nil, !isAloft, arrival > departure else { return nil }
        return arrival.timeIntervalSince(isFlying ? departure.addingTimeInterval(-FlightPlan.taxiOut) : departure)
    }

    /// From one end to the other, wherever the plane is now.
    var wholeDistance: Double? {
        guard let origin, let destination else { return nil }
        return FlightGeometry.distance(from: origin.coordinate, to: destination.coordinate)
    }

    var arrivalFooter: String {
        guard destination != nil, let distance else {
            return String(localized: "Each time is on its own airport's clock, as your ticket prints it.")
        }
        // The flight's length and its distance are on the card over the times, or in a row under them.
        var sentences: [String] = isAloft ? [String(localized: "\(FlightFormat.distance(distance)) to go.")] : []
        if length == nil, !isAloft { sentences.append("\(FlightFormat.distance(distance)).") }
        switch (isAloft || departureIsTheirs, arrivalIsTheirs) {
        case (false, false): sentences.append(String(localized: "Both times are estimates: set them to your ticket's."))
        case (true, false): sentences.append(String(localized: "The arrival is an estimate from the distance: set it to your ticket's."))
        case (false, true): sentences.append(String(localized: "The departure is an estimate: set it to your ticket's."))
        case (true, true): if !isAloft { sentences.append(String(localized: "Each time is on its own airport's clock, as your ticket prints it.")) }
        }
        return sentences.joined(separator: " ")
    }

    /// What stops the flight from being saved, in words; nil when nothing does.
    var problem: String? {
        guard let destination else { return nil }
        if !isAloft {
            // The button is off without it, and nothing said why.
            guard let origin else { return String(localized: "Choose where you leave from.") }
            if origin.isAirport, origin.code == destination.code {
                return String(localized: "The two airports are the same.")
            }
            let hours = arrival.timeIntervalSince(departure) / 3600
            if hours <= 0 {
                return String(localized: "The arrival is before the departure. Each time is on its own airport's clock.")
            }
            // Slower than a light aircraft or faster than an airliner: one of the two times is wrong.
            if let distance {
                let taxi = (isFlying ? 0 : FlightPlan.taxiOut) + FlightPlan.taxiIn
                let airborne = max(arrival.timeIntervalSince(departure) - taxi, 60)
                let speed = distance / airborne
                if speed > 330 {
                    return String(localized: "That is too fast for \(FlightFormat.distance(distance)). Check the two times: each is on its own airport's clock.")
                }
                if speed < 45, distance > 150_000 {
                    return String(localized: "That is too slow for \(FlightFormat.distance(distance)). Check the two times: each is on its own airport's clock.")
                }
            }
        }
        if isAloft || isFlying, arrival <= Date() {
            return String(localized: "The arrival has already passed.")
        }
        return nil
    }

    /// Whether the form can be saved. Neither end is required (Abu, 2026-12-21: "I should be able to
    /// put a departure airport without putting arrival I've told u this before"): with nowhere to
    /// land the flight is followed by GPS. With somewhere to land there has to be somewhere to
    /// measure from.
    var canSave: Bool {
        guard problem == nil else { return false }
        return destination == nil || isAloft || origin != nil
    }

    /// Whether the page's button can start it.
    var canStart: Bool { canSave }

    /// The plan this draft makes of `existing`, the flight as it stands now (a new one when there is
    /// none); nil while it cannot be saved.
    func plan(over existing: FlightPlan?) -> FlightPlan? {
        guard canSave else { return nil }
        var plan = existing ?? FlightPlan(origin: origin, destination: nil, departure: departure,
                                          arrival: nil, anchor: nil, holdUntil: nil, detected: false)
        let originMoved = plan.origin != origin
        plan.origin = origin
        plan.originIsTheirs = originIsTheirs ? true : nil
        plan.destination = destination

        // The plane was found while the form was open: what the GPS says of the takeoff is better than
        // the guess still standing here.
        let found = plan.anchor != nil && plan.detected && !departureIsTheirs
        if isAloft || found {
            if originMoved, let origin, let fix = plan.anchor, plan.departureIsGuess == true {
                plan.setTakeoff(FlightMode.takeoff(workedBackFrom: fix, origin: origin, seenAt: nil).time)
            }
        } else if destination != nil {
            // From here on the flight runs to a timetable: a gate time, a taxi, a route; or the moment
            // it took off, for one already in the air.
            if plan.departure != departure || plan.detected != isFlying { plan.holdUntil = nil }
            plan.detected = isFlying
            plan.waitingSince = nil
            plan.departure = departure
            plan.departureIsGuess = departureIsTheirs ? nil : true
        }

        guard destination != nil else {
            // Followed by GPS, or waiting for it.
            plan.arrival = nil
            plan.arrivalIsEstimate = nil
            if plan.anchor == nil {
                plan.detected = true
                plan.waitingSince = plan.waitingSince ?? Date()
            }
            return plan
        }
        plan.arrival = arrival
        plan.arrivalIsEstimate = arrivalIsTheirs ? nil : true
        return plan
    }
}

/// The ticket's two times as rows, each on its own airport's clock. Shown once there is somewhere
/// to land; the departure only until the GPS has found the plane.
struct FlightTimeRows: View {
    @Binding var draft: FlightDraft

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var body: some View {
        if !draft.isAloft, let origin = draft.origin {
            SettingsToggle(String(localized: "Already in the Air"),
                           isOn: Binding(get: { draft.isFlying }, set: { draft.setFlying($0) }))
            DatePicker(selection: departureBinding, displayedComponents: [.date, .hourAndMinute]) {
                FlightFormLabel(title: draft.isFlying ? String(localized: "Took Off") : String(localized: "Departs"),
                                caption: FlightFormat.zoneName(origin.timeZone))
            }
            .environment(\.timeZone, origin.timeZone)
            .environment(\.locale, ClockFormat.locale)
            .tint(settings.accentColor.color)
        }
        if let destination = draft.destination {
            DatePicker(selection: arrivalBinding, displayedComponents: [.date, .hourAndMinute]) {
                FlightFormLabel(title: String(localized: "Arrives"), caption: FlightFormat.zoneName(destination.timeZone))
            }
            .environment(\.timeZone, destination.timeZone)
            .environment(\.locale, ClockFormat.locale)
            .tint(settings.accentColor.color)
        }
    }

    private var departureBinding: Binding<Date> {
        Binding(get: { draft.departure }, set: {
            draft.departure = $0
            draft.departureIsTheirs = true
        })
    }

    private var arrivalBinding: Binding<Date> {
        Binding(get: { draft.arrival }, set: {
            draft.arrival = $0
            draft.arrivalIsTheirs = true
        })
    }
}

/// The form for a flight already on: its two ends, neither of them required, and the two times
/// printed on the ticket, each on its own airport's clock.
/// (A flight not yet on is put together on the page's own card.)
struct FlightSetupView: View {
    /// The flight being changed; nil for a new one.
    let existing: FlightPlan?

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var live = LiveState.shared
    @Environment(\.dismiss) private var dismiss

    @State private var draft: FlightDraft

    init(existing: FlightPlan?) {
        self.existing = existing
        _draft = State(initialValue: FlightDraft(existing: existing, takeoffGuess: FlightMode.shared.takeoffGuess()))
    }

    var body: some View {
        List {
            Group {
                Section(header: Text("FROM")) {
                    airportLink(title: String(localized: "Departure Airport"), place: draft.origin,
                                picks: originChoice, nearby: true)
                }

                Section(header: Text("TO"), footer: destinationFooter) {
                    airportLink(title: String(localized: "Arrival Airport"), place: draft.destination,
                                picks: $draft.destination, nearby: false)
                }

                if draft.destination != nil {
                    Section(footer: Text(draft.arrivalFooter.localizedDigits)) {
                        FlightTimeRows(draft: $draft)
                        // The page's card says it; this form has no card.
                        if let length = draft.length {
                            HStack(spacing: 10) {
                                Text("Flight Time")
                                Spacer(minLength: 8)
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(FlightFormat.duration(length))
                                        .fontWeight(.semibold)
                                    if let distance = draft.wholeDistance {
                                        Text(FlightFormat.distance(distance))
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .monospacedDigit()
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }

                Section(footer: Text(draft.problem ?? "").foregroundColor(.red)) {
                    Button {
                        settings.hapticFeedback()
                        save()
                    } label: {
                        Text(existing == nil ? String(localized: "Start Flight Mode") : String(localized: "Save"))
                            .font(.body.weight(.semibold))
                    }
                    .buttonStyle(.glassAction)
                    .disabled(!draft.canSave)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(String(localized: "Flight Details"))
        .onAppear(perform: offerOrigin)
        .onChange(of: draft.origin) { _ in draft.estimateArrival() }
        .onChange(of: draft.destination) { _ in draft.estimateArrival() }
        .onChange(of: draft.departure) { _ in draft.estimateArrival() }
    }

    private var originChoice: Binding<FlightPlace?> {
        Binding {
            draft.origin
        } set: { place in
            draft.origin = place
            draft.originIsTheirs = place != nil
        }
    }

    @ViewBuilder
    private var destinationFooter: some View {
        if draft.destination == nil {
            Text("Optional. Without it Flight Mode follows the plane by GPS; with it, every prayer of the flight is worked out from the start.")
        }
    }

    private func airportLink(title: String, place: FlightPlace?, picks: Binding<FlightPlace?>, nearby: Bool) -> some View {
        NavigationLink(destination: LazyDestination {
            AirportPickerView(title: title, showsNearby: nearby, allowsNone: !nearby, selection: picks)
        }) {
            HStack(spacing: 10) {
                Text(title)
                    .foregroundColor(.primary)
                Spacer(minLength: 8)
                if let place {
                    Text(verbatim: FlightFormat.placeName(place))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                } else {
                    Text("Choose")
                        .foregroundColor(settings.accentColor.color)
                }
            }
        }
    }

    /// Where the flight leaves from, filled in once from where the phone last was: its airport,
    /// or the place itself where no airport is near. It can still be changed.
    private func offerOrigin() {
        guard !draft.isAloft, draft.origin == nil else { return }
        draft.origin = FlightMode.shared.lastKnownPlace()
    }

    private func save() {
        // Over the flight as it is now, not as it was when the form opened: a fix may have come in.
        guard let plan = draft.plan(over: FlightMode.shared.plan ?? existing) else { return }
        withAnimation { FlightMode.shared.begin(plan) }
        dismiss()
    }
}

/// A form row's label: what the row is, and under it the clock it is on.
private struct FlightFormLabel: View {
    let title: String
    let caption: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(caption)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}

/// The airport list, searched by city, name or code. Before anything is typed, the departure's
/// picker lists the airports around the phone, which is where most flights start; the arrival's
/// lists nothing (nobody flies to where they are).
struct AirportPickerView: View {
    let title: String
    var showsNearby = true
    /// The end being chosen may be left empty (where the flight lands): once one is chosen, the
    /// list leads with the row that takes it back.
    var allowsNone = false
    /// What leaving it empty or filling it does, under the list's first card.
    var why = String(localized: "With where you land, every prayer of the flight is worked out at once and its notification is set, so the times reach you even if GPS never reaches your seat.")
    @Binding var selection: FlightPlace?

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var live = LiveState.shared
    @Environment(\.dismiss) private var dismiss
    /// DEBUG launch argument `-airportQuery <text>`: the search as typed, for a simulator whose
    /// keyboard is in another script.
    @State private var query: String = {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-airportQuery"), arguments.indices.contains(index + 1) {
            return arguments[index + 1]
        }
        #endif
        return ""
    }()

    var body: some View {
        let typed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let results = typed.isEmpty ? (showsNearby ? nearby : []) : Airports.search(typed)
        List {
            Group {
                if allowsNone, typed.isEmpty, let chosen = selection {
                    Section(footer: Text(why)) {
                        Button {
                            settings.hapticFeedback()
                            selection = nil
                            dismiss()
                        } label: {
                            SettingsRowLabel(title: String(localized: "Remove"), systemImage: "xmark",
                                             subtitle: FlightFormat.placeName(chosen), tint: SettingsTint.prayer)
                        }
                        .tint(settings.accentColor.color)
                    }
                }
                if results.isEmpty {
                    Section(footer: Text(allowsNone && typed.isEmpty && selection == nil ? why : "")) {
                        // Names are matched in the interface's language and in English; the code is
                        // the same in every script.
                        EmptyStateView(message: Text(typed.isEmpty ? String(localized: "Type a city, an airport or its three-letter code.")
                                                                   : String(localized: "No airport matches. Try the three-letter code on your ticket, or the name of the country.")),
                                       symbol: typed.isEmpty ? "airplane" : "magnifyingglass", size: .page)
                    }
                } else {
                    Section(header: Text(typed.isEmpty ? String(localized: "NEAR YOU") : String(localized: "AIRPORTS"))) {
                        ForEach(results) { airport in
                            Button {
                                settings.hapticFeedback()
                                selection = airport.place
                                dismiss()
                            } label: {
                                AirportRow(airport: airport, isChosen: selection?.code == airport.code)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(title)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: Text("City, airport or code"))
        .autocorrectionDisabled()
        .task { await Task.detached(priority: .userInitiated) { Airports.warmSearch() }.value }
    }

    private var nearby: [Airport] {
        guard let here = live.currentLocation, here.latitude != 1000, here.longitude != 1000 else { return [] }
        return Airports.near(FlightCoordinate(latitude: here.latitude, longitude: here.longitude),
                             within: 250_000, limit: 8)
    }
}

struct AirportRow: View {
    let airport: Airport
    let isChosen: Bool
    /// How long the flight there is, and how far, at the row's end (How Long Is a Flight?).
    var time: String? = nil
    var distance: String? = nil

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @Environment(\.colorScheme) private var colorScheme

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                // The name has the row's width to itself: beside the letters and the time it was cut to a syllable.
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        letters
                        Spacer(minLength: 8)
                        figures
                        check
                    }
                    names
                }
            } else {
                HStack(spacing: 12) {
                    letters
                    names
                    Spacer(minLength: 8)
                    figures
                    check
                }
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(["\(airport.displayName), \(airport.cityAndCountry), \(airport.code)", time, distance].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    /// The accent darkened until white reads on it, as on the flight's card.
    private var letters: some View {
        Text(verbatim: airport.code)
            .font(.subheadline.weight(.bold).monospaced())
            .foregroundColor(.white)
            .fixedSize()
            .padding(.horizontal, 6)
            .frame(minWidth: 50, minHeight: 30)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(settings.accentColor.color.underWhiteText(dark: colorScheme == .dark)))
            .accessibilityHidden(true)
    }

    private var names: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: airport.displayName)
                .font(.body)
                .foregroundColor(.primary)
                .lineLimit(3)
            Text(verbatim: airport.cityAndCountry)
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
        }
    }

    @ViewBuilder
    private var figures: some View {
        if let time {
            VStack(alignment: .trailing, spacing: 2) {
                Text(time)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                if let distance {
                    Text(distance)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize()
        }
    }

    @ViewBuilder
    private var check: some View {
        if isChosen {
            Image(systemName: "checkmark")
                .font(.body.weight(.semibold))
                .foregroundColor(settings.accentColor.color)
        }
    }
}
#endif
