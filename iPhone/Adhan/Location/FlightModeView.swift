#if os(iOS)
import SwiftUI
import CoreLocation

// Flight Mode's screens.
//
//   FlightModeView        the page: Prayer Settings > Flight Mode, and the sheet the Adhan tab raises
//   FlightPassFrame       the one card every state of the mode wears: the sky of its hour, the
//                         mode's name and state, and what the screen has to say
//   FlightPass            that card on the ground: both ends and the route between them
//   FlightAloftCard       that card in the air: the globe (FlightGlobe.swift) with the aircraft on
//                         it, its speed, height and position
//   FlightBoardSections   the flight's prayers as List sections; the page shows them, and in the
//                         air the Adhan tab shows them in place of its own sky and prayer list
//   FlightModeBanner      the Adhan tab's one row for a flight waiting for its first fix, for one
//                         still to leave, and for the landing
//   FlightLocationRow     the Adhan tab's location row in the air: the aircraft's place, not the
//                         city the phone last found on the ground
//   FlightDraft           a flight being put together: its ends, its times, what stops it starting
//   FlightSetupView       the form for a flight already on: where it lands, the ticket's two times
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
        return plan.everAloft == true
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

/// Flight Mode's one page, under one card in every state (`FlightPass`). Off: the card with where
/// the flight starts and, if wanted, where it lands, and the one button that turns the mode on;
/// nothing has to be chosen. On and waiting for a fix: what it is waiting for. With a board: the
/// board, and the ways to change or end it.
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
                if let timeline = flight.timeline {
                    FlightBoardSections(timeline: timeline,
                                        pickDestination: timeline.plan.hasDestination ? nil : { open(.setup) })
                    manageSection(timeline.plan)
                } else if let plan = flight.plan {
                    waitingSection(plan)
                    locationProblemSection
                    manageSection(plan)
                } else {
                    setupSections
                }
                detectionSection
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
                AirportPickerView(title: String(localized: "Departure Airport"), showsNearby: true, selection: $draft.origin)
            case .destination:
                AirportPickerView(title: String(localized: "Arrival Airport"), showsNearby: false, allowsNone: true,
                                  selection: $draft.destination)
            case .setup:
                FlightSetupView(existing: flight.plan)
            }
        }
        .onAppear {
            flight.refresh()
            offerOrigin()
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
            draft = FlightDraft(existing: nil)
            offerOrigin()
        }
    }

    private func open(_ target: FlightDoor) {
        guard door == nil else { return }
        settings.hapticFeedback()
        door = target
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
        if draft.origin == nil { draft.origin = flight.lastKnownPlace() }
    }

    // MARK: Off

    /// The card and the button. Nothing is typed (Abu, 2026-11-26: "do we need both airports? ...
    /// shouldn't u be able to still tell?"): where it lands is the card's own optional slot, and
    /// the ticket's two times show only once that is chosen.
    @ViewBuilder
    private var setupSections: some View {
        Section {
            FlightPass(origin: draft.origin, destination: draft.destination, period: groundPeriod,
                       pickOrigin: { open(.origin) }, pickDestination: { open(.destination) }) {
                Text("Prayer times that follow the plane")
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
            withAnimation { flight.turnOn(from: draft.origin) }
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
                           badge: String(localized: "On"), pickDestination: { open(.setup) }) {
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
            Text("No window? Choose where you land below, and the times are worked out without GPS.")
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

    /// A door and a button, each in its own card (Design Grammar, section 8: a card holds doors or
    /// controls, never both).
    @ViewBuilder
    private func manageSection(_ plan: FlightPlan) -> some View {
        Section(header: Text("THIS FLIGHT")) {
            NavigationLink(destination: LazyDestination { FlightSetupView(existing: plan) }) {
                SettingsRowLabel(
                    title: plan.hasDestination ? String(localized: "Change Flight") : String(localized: "Choose Where You Land"),
                    systemImage: plan.hasDestination ? "pencil" : "airplane.arrival",
                    subtitle: plan.hasDestination ? String(localized: "Airports, times, a delay")
                        : plan.isWaiting ? String(localized: "Works without GPS, for the whole flight")
                                         : String(localized: "For the rest of the flight's prayers"),
                    tint: SettingsTint.prayer)
            }
            .tint(settings.accentColor.color)
            .id("flight.manage")
        }

        Section {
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
            } message: {
                Text(String(localized: "Prayer times and notifications go back to the place your phone last found.").namingThisDevice)
            }
        }
    }

    private var detectionSection: some View {
        Section(header: Text("AUTOMATIC")) {
            // The long version is on How Flight Mode Works; here, what it does in a line.
            SettingsToggle(String(localized: "Ask When I Am Flying"),
                           caption: String(localized: "At an airport, or when the GPS shows a flight"),
                           isOn: $adhanSettings.flightAutomatic)
                .id("flight.automatic")
        }
    }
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
                    FlightIntroRow(systemImage: "sun.horizon.fill",
                                   title: String(localized: "By the sun you can see"),
                                   text: String(localized: "From cruising height the sun sets about a quarter of an hour later than on the ground below, and dawn comes earlier. You pray, and break a fast, by the sky outside your own window, so the times allow for the height."))
                    FlightIntroRow(systemImage: "bell.fill",
                                   title: String(localized: "A notification for each one"),
                                   text: String(localized: "Once the plane's course is known, from GPS or from where you land, a notification is set for each prayer. They need no signal, so they arrive in airplane mode, with the phone's short tone instead of the adhan. After landing, the times are the arrival city's.").namingThisDevice)
                    FlightIntroRow(systemImage: "snowflake",
                                   title: String(localized: "Over the far north"),
                                   text: String(localized: "On a route over the Arctic the sun may not rise for a whole day in winter, or not set in summer. Five prayers are still due in every 24 hours, so there the times are estimated from the nearest place where the sun rises and sets, and the board marks each one as estimated."))
                }

                Section(header: Text("HOW IT WORKS")) {
                    FlightIntroRow(systemImage: "location.fill",
                                   title: String(localized: "One tap to start"),
                                   text: [String(localized: "Nothing to type: the flight starts from where your phone last was.").namingThisDevice,
                                          String(localized: "In the air your phone's GPS follows the plane, even in airplane mode. It reaches a phone best beside a window, with the app open.").namingThisDevice]
                                       .joined(separator: " "))
                    FlightIntroRow(systemImage: "airplane.arrival",
                                   title: String(localized: "Choose Where You Land"),
                                   text: String(localized: "With where you land, every prayer of the flight is worked out before you board and its notification is set, so the times reach you even if GPS never reaches your seat."))
                    FlightIntroRow(systemImage: "questionmark.bubble.fill",
                                   title: String(localized: "Ask When I Am Flying"),
                                   text: String(localized: "When your phone settles at an airport, or its GPS shows a plane's speed and height, a notification and the Adhan tab ask whether to turn Flight Mode on. Nothing changes until you answer.").namingThisDevice)
                }

                Section(header: Text("WHAT CHANGES")) {
                    FlightIntroRow(systemImage: "list.bullet",
                                   title: String(localized: "The flight's prayers on the Adhan tab"),
                                   text: String(localized: "In the air they stand in place of the sky and the prayer list, each at the time it reaches the plane."))
                    FlightIntroRow(systemImage: "globe.americas.fill",
                                   title: String(localized: "Where the plane is"),
                                   text: String(localized: "A globe shows the plane on its route, with its speed, height and position, and where night has fallen. It is drawn from a map kept inside the app, so it needs no signal."))
                    FlightIntroRow(systemImage: "arrow.triangle.merge",
                                   title: String(localized: "Where to pray each one"),
                                   text: String(localized: "Once it knows where you land, the board says beside each prayer that comes in during the flight whether it may be joined with the prayer before it on the ground before you board, whether it can wait for the ground after you land, or whether its time ends in the air, so it is prayed on board."))
                    FlightIntroRow(systemImage: "hourglass",
                                   title: String(localized: "When a time ends"),
                                   text: String(localized: "Fajr ends at sunrise. Dhuhr and Asr are to be prayed before the sun yellows, taken here as half an hour before sunset, and Maghrib and Isha before the middle of the night."))
                    FlightIntroRow(systemImage: "location.north.fill",
                                   title: String(localized: "Qiblah from your seat"),
                                   text: String(localized: "This comes from the route, because a phone's compass cannot be trusted inside an aircraft; the seat-back map or the crew can confirm it. In an obligatory prayer, stand and face it if you are able, and turn if the plane turns. If you are not able, pray as you can."))
                    FlightIntroRow(systemImage: "airplane.arrival",
                                   title: String(localized: "After you land"),
                                   text: String(localized: "The arrival city's times and notifications take over, on its own clock, and Flight Mode ends by itself."))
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
    /// On the Adhan tab the flight's card opens the Flight Mode page; on that page it is nil.
    var open: (() -> Void)? = nil
    /// On the Adhan tab, the Learn More button under the board, raising How Flight Mode Works. The
    /// page has its own door to it, in LEARN MORE, and passes nil.
    var learnMore: (() -> Void)? = nil
    /// On the page, for a flight followed with nowhere to land yet: the card's empty end opens
    /// the form that asks where.
    var pickDestination: (() -> Void)? = nil

    @ObservedObject private var flight = FlightMode.shared

    private var plan: FlightPlan { timeline.plan }

    var body: some View {
        let now = Date()
        let aloft = flight.status == .inFlight

        Section {
            FlightCard(timeline: timeline, open: open, pickDestination: pickDestination)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
        }

        if !aloft {
            let ahead = timeline.events.filter { $0.phase == .beforeTakeoff && $0.time > now.addingTimeInterval(-30 * 60) }
            if !ahead.isEmpty {
                Section(header: Text("BEFORE TAKEOFF"), footer: originFooter) {
                    ForEach(ahead) { FlightPrayerRow(event: $0, timeline: timeline, zone: nil) }
                }
            }
        }

        Section(header: Text("ON THIS FLIGHT"), footer: Text(onBoardFooter.localizedDigits)) {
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

        if aloft {
            // Why it is not the compass, and what to do when the seat cannot be left, are on How
            // Flight Mode Works and in the plane guide; the row says which way.
            Section(header: Text("QIBLAH FROM YOUR SEAT")) {
                FlightQiblaRow(timeline: timeline)
                    .id("flight.qibla")
            }
        }

        if let destination = plan.destination {
            let landed = Array(timeline.events.filter { $0.phase == .afterLanding }.prefix(3))
            if !landed.isEmpty {
                Section(header: Text("AFTER YOU LAND"),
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
    /// On the page, the way to say where a followed flight lands; nil where the card is a button.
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
                                    showsChevron: open != nil,
                                    pickDestination: open == nil ? pickDestination : nil)
                } else {
                    FlightPass(origin: plan.origin, destination: plan.destination,
                               departs: plan.origin == nil ? nil : timeline.takeoff,
                               arrives: plan.hasDestination ? timeline.landing : nil,
                               plane: now >= timeline.takeoff ? 1 : 0,
                               flown: now >= timeline.takeoff,
                               period: period(at: now),
                               badge: String(localized: "On"),
                               pickDestination: open == nil ? pickDestination : nil,
                               showsChevron: open != nil) {
                        Text(statusLine(at: now).localizedDigits)
                            .font(.subheadline.weight(.semibold))
                        if let next = FlightCard.nextLine(in: timeline, at: now) {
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
            .accessibilityElement(children: open == nil ? .contain : .combine)
            .accessibilityAddTraits(open == nil ? [] : .isButton)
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
    var showsChevron = false
    /// On the page, for a flight with nowhere to land yet: the empty corner asks where.
    var pickDestination: (() -> Void)? = nil

    private var plan: FlightPlan { timeline.plan }

    private static let globeSize: CGFloat = 196
    /// How far ahead the course is drawn for a flight with nowhere to land: far enough to show
    /// past the aircraft's own symbol which way it is heading, not the six hours the times are
    /// worked out for.
    private static let courseShown: TimeInterval = 2 * 60 * 60

    var body: some View {
        let next = FlightCard.nextLine(in: timeline, at: now)
        FlightPassFrame(period: period, badge: String(localized: "In the air"), showsChevron: showsChevron) {
            VStack(spacing: 6) {
                ZStack {
                    FlightGlobe(scene: scene)
                        .equatable()
                        .frame(width: Self.globeSize, height: Self.globeSize)
                    corners
                }
                .frame(height: Self.globeSize)

                position
            }
            .frame(maxWidth: .infinity)
        } lines: {
            if let next {
                Text(next.localizedDigits)
                    .font(.headline)
            }
            if plan.hasDestination {
                Text(landing.localizedDigits)
                    .font(.subheadline)
                    .opacity(0.9)
            } else if next == nil {
                Text("In the air")
                    .font(.headline)
            }
        }
    }

    /// The two ends above, speed and height below. A fixed globe leaves them a fixed room, so they
    /// follow the reader's text size only part of the way.
    private var corners: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                if plan.origin != nil {
                    FlightPassEnd(place: plan.origin, label: String(localized: "From"), trailing: false,
                                  name: String(localized: "Departure Airport"), compact: true)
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

    private var landing: String {
        now >= timeline.landing
            ? String(localized: "Landing")
            : String(localized: "Lands in \(FlightFormat.duration(timeline.landing.timeIntervalSince(now)))")
    }

    /// The globe, turned to the aircraft: the way it came drawn solid, the way ahead dotted.
    private var scene: FlightGlobeScene {
        let path = plan.path
        func route(from start: Date, to end: Date) -> [FlightCoordinate] {
            let span = end.timeIntervalSince(start)
            guard span > 0 else { return [] }
            return (0...40).compactMap { path.state(at: start.addingTimeInterval(span * Double($0) / 40))?.coordinate }
        }
        let aheadUntil = plan.hasDestination ? timeline.landing
                                             : min(timeline.landing, now.addingTimeInterval(Self.courseShown))
        return FlightGlobeScene(
            center: reading.coordinate, course: reading.course,
            origin: plan.origin?.coordinate, destination: plan.destination?.coordinate,
            flown: route(from: timeline.takeoff, to: now), ahead: route(from: now, to: aheadUntil),
            sun: FlightGlobeScene.subsolarPoint(at: now))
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
    /// The whole card opens something (the Adhan tab's): it says so with a chevron.
    var showsChevron = false
    @ViewBuilder var middle: () -> Middle
    @ViewBuilder var lines: () -> Lines

    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)

        VStack(alignment: .leading, spacing: 12) {
            header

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
        .background(sky.clipShape(shape))
        .overlay(shape.strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
        .contentShape(shape)
    }

    private var header: some View {
        HStack(spacing: 6) {
            Image(systemName: "airplane")
                .font(.caption2.weight(.heavy))
                .accessibilityHidden(true)
            Text("Flight Mode")
                .font(.caption2.weight(.heavy))
                .textCase(.uppercase)

            Spacer(minLength: 8)

            if let badge {
                Text(badge)
                    .font(.caption2.weight(.heavy))
                    .textCase(.uppercase)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.white.opacity(0.24)))
            }
            if showsChevron {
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
    /// Where the plane is drawn along the route, 0...1.
    var plane: Double = 0.5
    /// Whether the way behind the plane is drawn as flown.
    var flown = false
    /// The prayer whose sky the pass wears.
    var period: String?
    /// The state in a word, in the corner ("On"); nil shows none.
    var badge: String? = nil
    /// Each end as a button, while the flight is being put together.
    var pickOrigin: (() -> Void)? = nil
    var pickDestination: (() -> Void)? = nil
    /// The whole pass opens something (the Adhan tab's): it says so with a chevron.
    var showsChevron = false
    @ViewBuilder var lines: () -> Lines

    var body: some View {
        FlightPassFrame(period: period, badge: badge, showsChevron: showsChevron) {
            HStack(alignment: .top, spacing: 10) {
                FlightPassEnd(place: origin, label: String(localized: "From"), time: departs, trailing: false,
                              name: String(localized: "Departure Airport"), pick: pickOrigin)
                FlightArc(plane: plane, flown: flown, openEnded: destination == nil)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .padding(.top, 10)
                FlightPassEnd(place: destination, label: String(localized: "To"), time: arrives, trailing: true,
                              name: String(localized: "Arrival Airport"), pick: pickDestination)
            }
        } lines: {
            lines()
        }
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
        func name(_ kind: FlightPrayerKind) -> String { kind.name.localizedDisplay }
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
private struct FlightQiblaRow: View {
    let timeline: FlightTimeline

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            if let reading = reading(at: context.date) {
                HStack(spacing: 14) {
                    dial(relative: reading.relative)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(FlightFormat.qiblaPhrase(relative: reading.relative))
                            .font(.body.weight(.semibold))
                        Text("Worked out from the route, not the compass")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
            } else {
                EmptyStateView("The Qiblah from your seat shows once the plane is in the air.", symbol: "location.north.line")
            }
        }
    }

    private func reading(at now: Date) -> (relative: Double, qibla: Double, course: Double)? {
        guard let state = timeline.plan.path.state(at: now), state.phase == .inFlight else { return nil }
        // A fix from the last few minutes knows the course actually flown; otherwise the route's.
        var course = state.course ?? 0
        if let anchor = timeline.plan.anchor, let measured = anchor.course, now.timeIntervalSince(anchor.time) < 180 {
            course = measured
        }
        let qibla = FlightGeometry.bearing(from: state.coordinate, to: FlightGeometry.kaaba)
        var relative = (qibla - course).truncatingRemainder(dividingBy: 360)
        if relative > 180 { relative -= 360 }
        if relative < -180 { relative += 360 }
        return (relative, qibla, course)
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

/// The Adhan tab's one row for Flight Mode outside the flight itself: a flight set up and still to
/// leave (opens the page), and the landing (a tap puts it away). In the air the tab shows the whole
/// board instead (`FlightBoardSections`).
struct FlightModeBanner: View {
    enum Kind: Equatable {
        /// On, with nothing yet to follow (`FlightPlan.isWaiting`).
        case waiting(FlightPlan)
        case upcoming(FlightTimeline)
        case arrived(FlightMode.Arrival)
    }

    let kind: Kind
    let action: () -> Void

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let fill = TravelingModeBanner.fill(for: settings.accentColor.color, dark: colorScheme == .dark)
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)

        Button {
            settings.hapticFeedback()
            action()
        } label: {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                HStack(spacing: 12) {
                    Image(systemName: symbol)
                        .font(.system(size: 16, weight: .bold))
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Color.white.opacity(0.22)))
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.subheadline.weight(.bold))
                        Text(detail(at: context.date).localizedDigits)
                            .font(.caption)
                            .opacity(0.9)
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 8)

                    Image(systemName: trailingSymbol)
                        .font(.footnote.weight(.semibold))
                        .opacity(0.8)
                        .accessibilityHidden(true)
                }
                .foregroundColor(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(shape.fill(fill))
                .contentShape(shape)
                // The search runs only while the app is in front: the lock must not end it.
                .keepScreenAwake(while: isWaiting && FlightMode.shared.keepsScreenOn(at: context.date))
            }
        }
        .buttonStyle(.plain)
    }

    private var isWaiting: Bool {
        if case .waiting = kind { return true }
        return false
    }

    private var symbol: String {
        if case .arrived = kind { return "airplane.arrival" }
        return "airplane.departure"
    }

    private var trailingSymbol: String {
        if case .arrived = kind { return "xmark" }
        return "chevron.forward"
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
        case .arrived:
            return String(localized: "Flight Mode has ended")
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
/// coordinates when I'm on a flight u don't tell me u keep to the old city and coordinates").
/// No compass beside it: its needle would point from that old city, a phone's compass cannot be
/// trusted inside an aircraft, and the board below has the Qiblah from the seat.
struct FlightLocationRow: View {
    let timeline: FlightTimeline

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let reading = timeline.reading(at: context.date)
            HStack(spacing: 4) {
                Image(systemName: "airplane")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 18, height: 18)
                    .foregroundColor(settings.accentColor.color)
                    .padding(.trailing, 8)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 1) {
                    Text("In the air")
                        .font(.subheadline)
                    if let reading {
                        Text(FlightFormat.position(reading.coordinate))
                            .font(.caption.monospacedDigit())
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .conditionalGlassEffect()
            .contextMenu {
                if let reading {
                    Button {
                        settings.hapticFeedback()
                        AppClipboard.copy(String(format: "%.4f, %.4f", reading.coordinate.latitude,
                                                             reading.coordinate.longitude))
                    } label: {
                        Label("Copy Coordinates", systemImage: "location.circle")
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundColor(.primary)
            .accessibilityElement(children: .combine)
        }
    }
}

// MARK: - Setting up a flight

/// A flight being put together: its two ends and the ticket's two times, what the distance makes
/// of them, and what stops it being started. The page's card fills one in while the mode is off
/// (both ends optional), and the form fills one in for a flight already on.
struct FlightDraft: Equatable {
    var origin: FlightPlace?
    var destination: FlightPlace?
    var departure: Date
    var arrival: Date
    /// Once the traveler has set the arrival, the estimate stops overwriting it.
    var arrivalIsTheirs: Bool
    /// The fix of a flight already being followed in the air: there is no gate time to give
    /// then, only where it lands, and what is left is measured from here.
    var anchor: FlightFix?

    init(existing: FlightPlan?) {
        // A flight turned on with nothing typed left about when it was turned on; a new one is
        // most likely the next departure on the board.
        let start: Date
        if let existing, existing.isWaiting {
            start = Self.fiveMinutes(before: existing.waitingSince ?? existing.departure)
        } else {
            start = existing?.departure ?? Self.nextQuarterHour()
        }
        origin = existing?.origin
        destination = existing?.destination
        departure = start
        arrival = existing?.arrival ?? start.addingTimeInterval(3 * 60 * 60)
        arrivalIsTheirs = existing?.arrival != nil
        anchor = existing?.detected == true ? existing?.anchor : nil
    }

    /// A flight being followed in the air from a fix.
    var isAloft: Bool { anchor != nil }

    private static func nextQuarterHour() -> Date {
        let quarter: TimeInterval = 15 * 60
        return Date(timeIntervalSinceReferenceDate: (Date().timeIntervalSinceReferenceDate / quarter).rounded(.up) * quarter)
    }

    private static func fiveMinutes(before date: Date) -> Date {
        let step: TimeInterval = 5 * 60
        return Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / step).rounded(.down) * step)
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
        return departure.addingTimeInterval(distance / 230 + 35 * 60)
    }

    /// Keeps the arrival at the estimate until the traveler sets their own.
    mutating func estimateArrival() {
        guard !arrivalIsTheirs, let estimatedArrival else { return }
        arrival = estimatedArrival
    }

    /// Under the two times: how far, how long, and that the arrival is only an estimate so far.
    var arrivalFooter: String {
        guard destination != nil, let distance else {
            return String(localized: "Each time is on its own airport's clock, as your ticket prints it.")
        }
        var sentences: [String] = []
        if isAloft {
            sentences.append(String(localized: "\(FlightFormat.distance(distance)) to go."))
        } else {
            sentences.append(String(localized: "\(FlightFormat.distance(distance)), \(FlightFormat.duration(arrival.timeIntervalSince(departure))) gate to gate."))
        }
        if !arrivalIsTheirs {
            sentences.append(String(localized: "The arrival is an estimate from the distance: set it to your ticket's."))
        }
        return sentences.joined(separator: " ")
    }

    /// What stops the flight from being saved, in words; nil when nothing does.
    var problem: String? {
        guard let destination else { return nil }
        if !isAloft {
            guard let origin else { return nil }
            if origin.isAirport, origin.code == destination.code {
                return String(localized: "The two airports are the same.")
            }
            let hours = arrival.timeIntervalSince(departure) / 3600
            if hours <= 0 {
                return String(localized: "The arrival is before the departure. Each time is on its own airport's clock.")
            }
            // Slower than a light aircraft or faster than an airliner: one of the two times is wrong.
            if let distance {
                let airborne = max(arrival.timeIntervalSince(departure) - FlightPlan.taxiOut - FlightPlan.taxiIn, 60)
                let speed = distance / airborne
                if speed > 330 {
                    return String(localized: "That is too fast for \(FlightFormat.distance(distance)). Check the two times: each is on its own airport's clock.")
                }
                if speed < 45, distance > 150_000 {
                    return String(localized: "That is too slow for \(FlightFormat.distance(distance)). Check the two times: each is on its own airport's clock.")
                }
            }
        } else if arrival <= Date() {
            return String(localized: "The arrival has already passed.")
        }
        return nil
    }

    /// Whether the form can be saved: it is the form of a flight with somewhere to land.
    var canSave: Bool {
        guard destination != nil, problem == nil else { return false }
        return isAloft || origin != nil
    }

    /// Whether the page's button can start it. With nowhere to land there is nothing to get
    /// wrong: the flight starts from wherever the phone is and follows the GPS.
    var canStart: Bool { destination == nil || canSave }

    /// The plan this draft makes of `existing` (a new one when there is none); nil while it
    /// cannot be saved.
    func plan(over existing: FlightPlan?) -> FlightPlan? {
        guard canSave, let destination else { return nil }
        var plan = existing ?? FlightPlan(origin: origin, destination: destination, departure: departure,
                                          arrival: arrival, anchor: nil, holdUntil: nil, detected: false)
        plan.destination = destination
        plan.arrival = arrival
        if !isAloft {
            // From here on the flight runs to a timetable (a gate time, a taxi, a route), whether
            // it was first turned on with nothing typed or not.
            plan.detected = false
            plan.waitingSince = nil
            plan.origin = origin
            // A new departure is a new timetable: an old hold at the gate belonged to the old one.
            if plan.departure != departure { plan.holdUntil = nil }
            plan.departure = departure
        }
        return plan
    }
}

/// The ticket's two times as rows, each on its own airport's clock. Shown once there is somewhere
/// to land; the departure only for a flight still on the ground.
struct FlightTimeRows: View {
    @Binding var draft: FlightDraft

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    var body: some View {
        if !draft.isAloft, let origin = draft.origin {
            DatePicker(selection: $draft.departure, displayedComponents: [.date, .hourAndMinute]) {
                FlightFormLabel(title: String(localized: "Departs"), caption: FlightFormat.zoneName(origin.timeZone))
            }
            .environment(\.timeZone, origin.timeZone)
            .tint(settings.accentColor.color)
        }
        if let destination = draft.destination {
            DatePicker(selection: arrivalBinding, displayedComponents: [.date, .hourAndMinute]) {
                FlightFormLabel(title: String(localized: "Arrives"), caption: FlightFormat.zoneName(destination.timeZone))
            }
            .environment(\.timeZone, destination.timeZone)
            .tint(settings.accentColor.color)
        }
    }

    private var arrivalBinding: Binding<Date> {
        Binding(get: { draft.arrival }, set: {
            draft.arrival = $0
            draft.arrivalIsTheirs = true
        })
    }
}

/// The form for a flight already on: where it lands, and the two times printed on the ticket,
/// each on its own airport's clock. For a flight being followed in the air, only where it lands.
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
        _draft = State(initialValue: FlightDraft(existing: existing))
    }

    var body: some View {
        List {
            Group {
                if !draft.isAloft {
                    Section(header: Text("FROM")) {
                        airportLink(title: String(localized: "Departure Airport"), place: draft.origin,
                                    picks: $draft.origin, nearby: true)
                    }
                }

                Section(header: Text("TO")) {
                    airportLink(title: String(localized: "Arrival Airport"), place: draft.destination,
                                picks: $draft.destination, nearby: false)
                }

                if draft.destination != nil {
                    Section(footer: Text(draft.arrivalFooter.localizedDigits)) {
                        FlightTimeRows(draft: $draft)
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
        .navigationTitle(pageTitle)
        .onAppear(perform: offerOrigin)
        .onChange(of: draft.origin) { _ in draft.estimateArrival() }
        .onChange(of: draft.destination) { _ in draft.estimateArrival() }
        .onChange(of: draft.departure) { _ in draft.estimateArrival() }
    }

    /// The page under the name of the door that opened it.
    private var pageTitle: String {
        guard let existing, existing.hasDestination else { return String(localized: "Choose Where You Land") }
        return String(localized: "Change Flight")
    }

    private func airportLink(title: String, place: FlightPlace?, picks: Binding<FlightPlace?>, nearby: Bool) -> some View {
        NavigationLink(destination: LazyDestination { AirportPickerView(title: title, showsNearby: nearby, selection: picks) }) {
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
        guard let plan = draft.plan(over: existing) else { return }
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
                    Section(footer: Text(whyChoose)) {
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
                    Section(footer: Text(allowsNone && typed.isEmpty && selection == nil ? whyChoose : "")) {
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
    }

    /// What an optional end is for, under the list's first card.
    private var whyChoose: String {
        String(localized: "With where you land, every prayer of the flight is worked out before you board and its notification is set, so the times reach you even if GPS never reaches your seat.")
    }

    private var nearby: [Airport] {
        guard let here = live.currentLocation, here.latitude != 1000, here.longitude != 1000 else { return [] }
        return Airports.near(FlightCoordinate(latitude: here.latitude, longitude: here.longitude),
                             within: 250_000, limit: 8)
    }
}

private struct AirportRow: View {
    let airport: Airport
    let isChosen: Bool

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 12) {
            // The accent darkened until white reads on it, as on the flight's card.
            Text(verbatim: airport.code)
                .font(.subheadline.weight(.bold).monospaced())
                .foregroundColor(.white)
                .frame(width: 50, height: 30)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(TravelingModeBanner.fill(for: settings.accentColor.color, dark: colorScheme == .dark)))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: airport.displayName)
                    .font(.body)
                    .foregroundColor(.primary)
                    .lineLimit(2)
                Text(verbatim: airport.cityAndCountry)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            if isChosen {
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundColor(settings.accentColor.color)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(airport.displayName), \(airport.cityAndCountry), \(airport.code)")
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
#endif
