#if os(iOS)
import SwiftUI
import CoreLocation

// The Adhan tab's traveling and flight cards (Abu, 2026-12-24: "it lowkey doesn't match the rest of
// the app. Make that and traveling mode section look prettier"). They were two slabs of solid accent
// among cards of dark glass. Both are a `JourneyCard` now: an ordinary row of the tab, in the grammar
// of its other notices (`AdhanPermissionSection`), with the way between two places drawn on it
// (`JourneyRoute`) where there is one.

// Traveling is a suitcase and flying a plane, everywhere (Abu, 2026-12-29: "should we use plane for traveling when
// flight has a plane?"): the two cards can stand one above the other, and by car there is no plane at all.

/// One notice about a journey, on or asked about: what it is, one line on what it changes, the way
/// from one place to the other, what can be done about it, and the switch that would do it unasked.
/// The List row's own background is its ground, so it wears whatever the tab's cards wear.
struct JourneyCard: View {
    /// A button under the words. The one that turns the mode on is the filled one.
    struct Action: Identifiable {
        let title: String
        /// What VoiceOver says, where the words around the button make its own words enough.
        var spoken: String? = nil
        var isMain = false
        let identifier: String
        let perform: () -> Void

        var id: String { identifier }
    }

    /// "Turn On Automatically", offered on the card only while it is off.
    struct Automatic {
        let caption: String
        let isOn: Binding<Bool>
    }

    let symbol: String
    let title: String
    let detail: String
    /// What the words and the route open; the card then ends in a chevron.
    var open: (() -> Void)? = nil
    var openHint = ""
    var route: JourneyRoute? = nil
    /// The X, for a card that can be answered with no.
    var close: (() -> Void)? = nil
    var closeLabel = String(localized: "Close")
    var closeIdentifier = "journeyClose"
    var actions: [Action] = []
    /// A quieter door under the buttons ("How Traveling Mode Works").
    var link: Action? = nil
    var automatic: Automatic? = nil
    /// In a card of its own over the page (`AutomaticQuestionCard`), where the words are what is read first.
    var isLarge = false

    private let settings = Settings.shared
    @Environment(\.appearance) private var appearance
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let open {
                Button {
                    settings.hapticFeedback()
                    open()
                } label: {
                    VStack(alignment: .leading, spacing: 12) {
                        header
                        route
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(openHint)
            } else {
                header
                route
            }

            if !actions.isEmpty { buttons }

            if let link {
                Button {
                    settings.hapticFeedback()
                    link.perform()
                } label: {
                    Text(link.title)
                        .font(.footnote.weight(.medium))
                        .foregroundColor(appearance.accent)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, minHeight: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier(link.identifier)
            }

            if let automatic {
                Divider()
                Toggle(isOn: automatic.isOn) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Turn On Automatically")
                            .font(.subheadline)
                            .foregroundColor(.primary)
                        Text(automatic.caption.localizedDigits)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
                .tint(appearance.accent)
                .accessibilityIdentifier("journeyAutomatic")
            }
        }
        .padding(.vertical, 4)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            AccentIconChip(systemImage: symbol, size: 34)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(isLarge ? .headline : .subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                Text(detail.localizedDigits)
                    .font(isLarge ? .subheadline : .caption)
                    .foregroundColor(.secondary)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)

            if open != nil {
                // Forward, not right: the disclosure points the way the row reads (left in Arabic).
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(height: 34)
                    .accessibilityHidden(true)
            } else if let close {
                Button {
                    settings.hapticFeedback()
                    close()
                } label: {
                    Image(systemName: "xmark")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(closeLabel)
                .accessibilityIdentifier(closeIdentifier)
            }
        }
    }

    /// Two buttons share the card's whole width (Abu, 2026-12-29: "both of them together should take up the row").
    /// Of three, the one that turns the mode on has a row to itself. At the accessibility sizes, one under another.
    private var buttons: some View {
        let lead = actions.count > 2 ? actions.first(where: \.isMain) : nil
        let rest = actions.filter { $0.id != lead?.id }
        let isTall = dynamicTypeSize.isAccessibilitySize
        let row = isTall ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return VStack(spacing: 8) {
            if let lead { chip(lead).fixedSize(horizontal: false, vertical: true) }
            // As tall as the taller of the two, whichever language makes one wrap.
            row { ForEach(rest) { chip($0) } }.fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Borderless: several buttons in one List row each keep their own tap.
    private func chip(_ action: Action) -> some View {
        let accent = appearance.accent
        return Button {
            settings.hapticFeedback()
            action.perform()
        } label: {
            Text(action.title)
                .font(.footnote.weight(.semibold))
                .multilineTextAlignment(.center)
                .foregroundColor(action.isMain ? .white : accent)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, 10)
                .padding(.vertical, 9)
                .background(ChipShape(.footnote).fill(action.isMain
                    ? TravelingModeBanner.fill(for: accent, dark: colorScheme == .dark) : accent.opacity(0.14)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(action.spoken ?? action.title)
        .accessibilityIdentifier(action.identifier)
    }
}

/// The way between two places: their names at the two ends, and the way itself: for a flight a plane on the
/// dotted line between them, with how long over it; from home, a road drawn to scale under them (`TravelRoad`).
/// At the accessibility sizes they stand under each other.
struct JourneyRoute: View {
    struct End {
        /// What the place is ("Your home city", "From").
        let label: String
        let name: String
    }

    let from: End
    let to: End
    /// "2,439 mi", or "5h 10m".
    var note: String? = nil
    /// Metres from home, for the way from home to here.
    var away: CLLocationDistance? = nil

    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 10) {
                    end(from, trailing: false)
                    if let note {
                        Label(note.localizedDigits, systemImage: away == nil ? "airplane" : "suitcase.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)
                    }
                    end(to, trailing: false)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else if let away {
                VStack(spacing: 7) {
                    HStack(alignment: .top, spacing: 12) {
                        end(from, trailing: false)
                        Spacer(minLength: 0)
                        end(to, trailing: true)
                    }
                    TravelRoad(away: away, note: note)
                }
            } else {
                HStack(alignment: .journeyLine, spacing: 10) {
                    end(from, trailing: false)
                        .layoutPriority(1)
                    VStack(spacing: 3) {
                        if let note {
                            Text(note.localizedDigits)
                                .font(.caption2.weight(.semibold).monospacedDigit())
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                                .fixedSize()
                        }
                        line
                    }
                    .frame(minWidth: 64, maxWidth: .infinity)
                    end(to, trailing: true)
                        .layoutPriority(1)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func end(_ end: End, trailing: Bool) -> some View {
        VStack(alignment: trailing ? .trailing : .leading, spacing: 2) {
            Text(end.label)
                .font(.caption2)
                .foregroundColor(.secondary)
            Text(end.name)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.primary)
                .alignmentGuide(.journeyLine) { $0[VerticalAlignment.center] }
        }
        .multilineTextAlignment(trailing ? .trailing : .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var line: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(appearance.accent)
                .frame(width: 6, height: 6)
            dots
            Image(systemName: "airplane")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(appearance.accent)
                // The way the row reads: a plane flying left in Arabic.
                .flipsForRightToLeftLayoutDirection(true)
            dots
            Circle()
                .strokeBorder(appearance.accent, lineWidth: 1.5)
                .frame(width: 8, height: 8)
        }
        .alignmentGuide(.journeyLine) { $0[VerticalAlignment.center] }
        .accessibilityHidden(true)
    }

    private var dots: some View {
        JourneyDots.line(Color.primary.opacity(0.4))
    }
}

/// The road from home to here, the whole width of the card: home at one end, the suitcase at the other, the
/// distance on it, and the 48-mile line where it falls (`TravelScale`): far off for a town two hours away, right
/// beside home from the other side of the world. Short of it, the mode turned on by hand, there is no line.
private struct TravelRoad: View {
    let away: CLLocationDistance
    let note: String?

    @Environment(\.appearance) private var appearance
    @ScaledMetric(relativeTo: .caption2) private var height: CGFloat = 17
    private static let mark: CGFloat = 17, gap: CGFloat = 5

    var body: some View {
        let limit = away > Settings.travelThresholdM ? CGFloat(1 / TravelScale.reach(away)) : nil
        VStack(spacing: 1) {
            GeometryReader { geometry in
                let road = max(geometry.size.width - 2 * (Self.mark + Self.gap), 0)
                HStack(spacing: Self.gap) {
                    symbol("house.fill")
                    if let limit {
                        // Two pieces of road with the line between them. The distance is on the longer.
                        let first = max(road * limit - 1, 0)
                        HStack(spacing: 0) {
                            stretch(note: limit > 0.5 ? note : nil, color: Color.primary.opacity(0.4)).frame(width: first)
                            Capsule().fill(appearance.accent).frame(width: 2, height: 11)
                            stretch(note: limit > 0.5 ? nil : note, color: appearance.accent)
                        }
                    } else {
                        stretch(note: note, color: Color.primary.opacity(0.4))
                    }
                    symbol("suitcase.fill")
                }
                .frame(height: geometry.size.height)
            }
            .frame(height: height)

            if let limit {
                // Its name, centered under the line. Laid out by the two pieces' own widths, so it turns
                // round with the road in Arabic.
                GeometryReader { geometry in
                    let road = max(geometry.size.width - 2 * (Self.mark + Self.gap), 0)
                    HStack(spacing: 0) {
                        Color.clear.frame(width: Self.mark + Self.gap + road * limit)
                        Text(verbatim: TravelingModeBanner.distanceText(Settings.travelThresholdM))
                            .font(.caption2.monospacedDigit())
                            .foregroundColor(.secondary)
                            .fixedSize()
                            .frame(width: 0)
                    }
                }
                .frame(height: height * 0.8)
                .accessibilityHidden(true)
            }
        }
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(appearance.accent)
            .frame(width: Self.mark)
            .accessibilityHidden(true)
    }

    private func stretch(note: String?, color: Color) -> some View {
        HStack(spacing: 6) {
            JourneyDots.line(color)
            if let note {
                Text(note.localizedDigits)
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundColor(.primary)
                    .lineLimit(1)
                    .fixedSize()
                JourneyDots.line(color)
            }
        }
        .padding(.horizontal, 3)
    }
}

private struct JourneyDots: Shape {
    static func line(_ color: Color) -> some View {
        JourneyDots()
            .stroke(color, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [0.5, 4.5]))
            .frame(height: 2)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }


    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        }
    }
}

private extension VerticalAlignment {
    private enum JourneyLine: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[VerticalAlignment.center] }
    }

    /// The middle of the two names, where the line between them runs.
    static let journeyLine = VerticalAlignment(JourneyLine.self)
}

/// Traveling Mode on the Adhan tab, under the countdown and above the list it explains. On, it says
/// what Qasr changed and opens the Traveling Mode page. Off and far from home, it asks (Abu,
/// 2026-12-24: "whether automatic is on or off always put the section there saying learn more do u want
/// to automatically turn it on and hey we believe ur home city is here if its wrong change").
/// "Show on the Adhan Tab" puts both away (`TabSection.adhanTraveling`).
struct TravelingModeBanner: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var live = LiveState.shared
    @ObservedObject private var flight = FlightMode.shared
    @State private var confirmingRemove = false

    /// Opens Adhan settings on the Traveling Mode screen (the tab's own settings sheet).
    let openTravelSettings: () -> Void
    /// How Traveling Mode Works, in the same one sheet.
    let learnMore: () -> Void
    /// The home city's map.
    let changeHome: () -> Void

    /// Whether to ask: the mode is off, this phone is past the traveling distance, and the automatic
    /// switch is off, since on it turns the mode on without asking.
    static func asks(home: Location?, here: Location?, traveling: Bool, automatic: Bool) -> Bool {
        guard !traveling, !automatic, let meters = TravelingDistance.meters(home: home, here: here) else { return false }
        return meters >= Settings.travelThresholdM
    }

    var body: some View {
        if settings.travelingMode {
            onCard
        } else {
            askingCard
                .confirmsTabSectionRemoval(.adhanTraveling, isPresented: $confirmingRemove)
        }
    }

    /// With a flight on, the flight's own card draws the way: this one keeps to its words.
    private var onCard: some View {
        let isBrief = flight.plan != nil
        let shows = isBrief ? nil : journey
        return JourneyCard(symbol: "suitcase.fill",
                           title: fullPrayers ? String(localized: "Traveling Mode · Full Prayers") : String(localized: "Traveling Mode · Praying Qasr"),
                           detail: shows == nil ? String(localized: "\(whatChanged) · \(distanceLine)") : whatChanged,
                           open: openTravelSettings, openHint: String(localized: "Opens Travel Settings"), route: shows,
                           actions: isBrief ? [] : [learnMoreAction, homeAction],
                           automatic: isBrief ? nil : automatic)
    }

    private var askingCard: some View {
        JourneyCard(symbol: "suitcase.fill", title: String(localized: "Are You Traveling?"),
                    detail: String(localized: "Traveling Mode would shorten and combine your prayers here. If \(homeCity) is not your home city, change it."),
                    route: journey,
                    close: { confirmingRemove = true }, closeLabel: String(localized: "Remove \(TabSection.adhanTraveling.name)?"),
                    closeIdentifier: "travelingAskClose",
                    actions: [.init(title: String(localized: "Turn On"), spoken: String(localized: "Turn On Traveling Mode"), isMain: true,
                                    identifier: "travelingAskOn") {
                        settings.setTravelingModeManually(true)
                    }, learnMoreAction, homeAction],
                    automatic: automatic)
    }

    private var learnMoreAction: JourneyCard.Action {
        .init(title: String(localized: "Learn More"), identifier: "travelingLearnMore", perform: learnMore)
    }

    private var homeAction: JourneyCard.Action {
        .init(title: settings.homeLocation == nil ? String(localized: "Set Home City") : String(localized: "Change Home City"),
              identifier: "travelingChangeHome", perform: changeHome)
    }

    /// Offered while it is off and there is a home to measure from. Turned on from the question it sets
    /// the mode too, by hand, so the check that follows finds it right and has nothing to announce.
    private var automatic: JourneyCard.Automatic? {
        guard !settings.travelAutomatic, settings.homeLocation != nil else { return nil }
        return .init(caption: String(localized: "On past 48 mi (77 km) from home, off once back"),
                     isOn: Binding(get: { settings.travelAutomatic }, set: { on in
                         guard on else { return }
                         settings.hapticFeedback()
                         let asked = !settings.travelingMode
                         withAnimation(.easeInOut) { settings.travelAutomatic = true }
                         if asked { settings.setTravelingModeManually(true) } else { settings.fetchPrayerTimes() }
                     }))
    }

    // MARK: - Values

    private var fullPrayers: Bool { settings.travelingShowFullPrayers }

    private var whatChanged: String {
        fullPrayers
            ? String(localized: "Full times shown; you may still shorten and combine")
            : String(localized: "Dhuhr + Asr and Maghrib + Isha, shortened and combined")
    }

    private var homeCity: String {
        settings.homeLocation?.displayCity.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    /// The way from home to here; nil when either end has no name, or they are one place.
    private var journey: JourneyRoute? { Self.journey(settings: settings, live: live) }

    static func journey(settings: Settings, live: LiveState) -> JourneyRoute? {
        let homeCity = settings.homeLocation?.displayCity.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let here = live.currentLocation?.displayCity.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !homeCity.isEmpty, !here.isEmpty,
              let away = TravelingDistance.meters(home: settings.homeLocation, here: live.currentLocation) else { return nil }
        return JourneyRoute(from: .init(label: String(localized: "Your home city"), name: homeCity),
                            to: .init(label: String(localized: "Here"), name: here), note: Self.distanceText(away), away: away)
    }

    /// "412 mi from Los Angeles", or the reason without a number when one side is unknown.
    private var distanceLine: String {
        guard let home = settings.homeLocation,
              // In the air it is the plane that is far from home, not the city it left.
              let here = flight.aircraftLocation() ?? live.currentLocation,
              here.latitude != 1000, here.longitude != 1000
        else {
            return homeCity.isEmpty ? String(localized: "away from home") : String(localized: "away from \(homeCity)")
        }
        // Inside the home city the distance is GPS noise ("0.0 mi"): traveling mode was set by hand.
        guard let distance = TravelingDistance.fromHome(home: home, here: here) else {
            return homeCity.isEmpty ? String(localized: "at home, turned on by hand") : String(localized: "in \(homeCity), turned on by hand")
        }
        return homeCity.isEmpty ? String(localized: "\(distance) from home") : String(localized: "\(distance) from \(homeCity)")
    }

    /// Miles or kilometres as the locale measures ("412 mi" in the US, "663 km" elsewhere): one unit,
    /// since the row has one line for it.
    private static let distanceFormatter: MeasurementFormatter = {
        let formatter = MeasurementFormatter()
        formatter.unitOptions = .naturalScale
        // Medium, not short: short prints "2,451mi" with no space before the unit.
        formatter.unitStyle = .medium
        formatter.numberFormatter.maximumFractionDigits = 0
        return formatter
    }()

    static func distanceText(_ meters: CLLocationDistance) -> String {
        distanceFormatter.string(from: Measurement(value: meters, unit: UnitLength.meters))
    }

    // MARK: - Color

    /// The accent, darkened only as far as white text needs to read at 4.5:1. Worked out where it is drawn:
    /// a fixed shade took Multicolor's color from the tab the app was on, so a badge drawn while coming from
    /// Settings stayed green on the gold Adhan tab.
    static func fill(for accent: Color, dark: Bool) -> Color {
        let base = UIColor(accent)
        let style = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
        let white = AccentContrast.RGB(r: 1, g: 1, b: 1)
        return Color(UIColor { traits in
            let shade = AccentContrast.rgb(base.resolvedColor(with: UITraitCollection(traitsFrom: [traits, style])))
            return AccentContrast.uiColor(AccentContrast.legible(shade, against: white, target: AccentContrast.textRatio))
        })
    }
}

// MARK: - What changed by itself

/// Something the app changed on its own and the reader may put back: Traveling Mode on or off, a new
/// country's calculation method, Flight Mode in the air. Each stands until one of its two answers is
/// taken, wherever that is.
///
/// It was a system dialog, which came up over whatever page was open, the Prayer Calendar included, and
/// any tap beside it counted as yes. It is the app's own card now, at the city it is about and only on
/// the Adhan tab itself (Abu, 2026-12-30: "we can't make traveling mode a popover by the way with
/// buttons? Would make it look prettier"). A touch anywhere closes such a card, a scroll too, so closing
/// it answers nothing: the same words and buttons wait under the countdown instead (`AutomaticQuestions`).
enum AutomaticQuestion: String, Identifiable {
    case travelOn, travelOff, calculation, flight

    var id: String { rawValue }

    /// The first one standing. The mode is checked beside its flag: a card must never offer to keep on
    /// what is already off.
    static func standing(_ settings: Settings) -> AutomaticQuestion? {
        if settings.ownsTravelingModeAutoCheck {
            if settings.travelTurnOnAutomatic, settings.travelingMode { return .travelOn }
            if settings.travelTurnOffAutomatic, !settings.travelingMode { return .travelOff }
        }
        if settings.ownsAutomaticCalculationCheck, settings.calculationAutoChanged { return .calculation }
        if FlightMode.shared.plan?.startedItself == true { return .flight }
        return nil
    }
}

/// Which question was closed without an answer. It is not raised again by itself, on this launch or the
/// next: it waits as a card on the Adhan tab.
final class AutomaticQuestions: ObservableObject {
    static let shared = AutomaticQuestions()
    private static let key = "automaticQuestionAside"

    @Published private(set) var aside: AutomaticQuestion?

    private init() {
        aside = UserDefaults.standard.string(forKey: Self.key).flatMap(AutomaticQuestion.init)
    }

    func putAside(_ question: AutomaticQuestion?) {
        guard aside != question else { return }
        withAnimation(.easeInOut) { aside = question }
        UserDefaults.standard.set(question?.rawValue, forKey: Self.key)
    }

    /// Answered, or turned round by a new verdict: the next one is asked afresh.
    func forget(unless standing: AutomaticQuestion?) {
        if let aside, aside != standing { putAside(nil) }
    }
}

/// One of those questions with its two answers: accept first, put back second, no red, since neither loses
/// anything. The same card stands at the city and waits under the countdown.
struct AutomaticQuestionCard: View {
    let question: AutomaticQuestion
    /// Over the page, in the card at the city.
    var isLarge = false
    /// How Traveling Mode Works, which ends in the same two answers.
    var explain: () -> Void = {}
    /// The Flight Mode page, for where it lands.
    var chooseLanding: () -> Void = {}
    /// Either answer was taken: the card over the page goes.
    var answered: () -> Void = {}

    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var live = LiveState.shared
    @ObservedObject private var flight = FlightMode.shared

    var body: some View {
        switch question {
        case .travelOn:
            let card = settings.autoChangeCard(.travelOn)
            journeyCard("suitcase.fill", card,
                        route: TravelingModeBanner.journey(settings: settings, live: live),
                        link: card.explainTitle.map { .init(title: $0, identifier: "questionExplain", perform: explain) },
                        keep: { settings.confirmTravelAutomaticChange() },
                        putBack: { settings.overrideTravelingMode(keepOn: false) })
        case .travelOff:
            journeyCard("house.fill", settings.autoChangeCard(.travelOff),
                        keep: { settings.confirmTravelAutomaticChange() },
                        putBack: { settings.overrideTravelingMode(keepOn: true) })
        case .calculation:
            journeyCard("function", settings.autoChangeCard(.calculation),
                        keep: { settings.confirmAutomaticCalculationChange() },
                        putBack: { settings.overrideAutomaticCalculationKeepingPrevious() })
        case .flight:
            journeyCard("airplane", .init(title: String(localized: "Flight Mode On"), message: flightMessage,
                                          confirmTitle: String(localized: "Keep On"), overrideTitle: String(localized: "Turn Off")),
                        link: .init(title: String(localized: "Choose Where You Land"), identifier: "questionLanding") {
                            flight.keepAutomaticStart()
                            chooseLanding()
                        },
                        keep: { flight.keepAutomaticStart() },
                        putBack: { flight.revertAutomaticStart() })
        }
    }

    private func journeyCard(_ symbol: String, _ card: Settings.AutoChangeCard, route: JourneyRoute? = nil,
                             link: JourneyCard.Action? = nil, keep: @escaping () -> Void,
                             putBack: @escaping () -> Void) -> JourneyCard {
        JourneyCard(symbol: symbol, title: card.title, detail: card.message, route: route,
                    actions: [.init(title: card.confirmTitle, isMain: true, identifier: "questionKeep") {
                        withAnimation(.easeInOut) { keep() }
                        answered()
                    }, .init(title: card.overrideTitle, identifier: "questionPutBack") {
                        withAnimation(.easeInOut) { putBack() }
                        answered()
                    }],
                    link: link, isLarge: isLarge)
    }

    /// The evidence (so the change does not come from nowhere), then what changed.
    private var flightMessage: String {
        let what = String(localized: "Prayer times now follow the plane, and Traveling Mode is on with it.")
        guard let fix = flight.plan?.anchor else { return what }
        let reading = fix.altitude.map {
            String(localized: "You are moving at \(FlightFormat.speed(fix.speed)), \(FlightFormat.altitude($0)) up.")
        } ?? String(localized: "You are moving at \(FlightFormat.speed(fix.speed)).")
        return "\(reading) \(what)"
    }
}

extension View {
    /// The question's card, at the control it is about. `question` goes back to nil when it is closed,
    /// and a question closed without an answer is put aside.
    func asksAutomaticQuestion(_ question: Binding<AutomaticQuestion?>, explain: @escaping () -> Void = {},
                               chooseLanding: @escaping () -> Void = {}) -> some View {
        cardPopover(isPresented: Binding(get: { question.wrappedValue != nil }, set: { isOpen in
            guard !isOpen, let asked = question.wrappedValue else { return }
            question.wrappedValue = nil
            if AutomaticQuestion.standing(Settings.shared) == asked { AutomaticQuestions.shared.putAside(asked) }
        })) {
            if let asked = question.wrappedValue {
                AutomaticQuestionCard(question: asked, isLarge: true, explain: {
                    // The explanation ends in the same two answers. Closed without one, the card is there.
                    question.wrappedValue = nil
                    AutomaticQuestions.shared.putAside(asked)
                    explain()
                }, chooseLanding: {
                    question.wrappedValue = nil
                    chooseLanding()
                }, answered: { question.wrappedValue = nil })
                    .padding(16)
                    .popoverCardWidth(340)
            }
        }
    }
}

/// The badge the PRAYER TIMES header wears while traveling, so the combined list labels itself.
struct QasrHeaderBadge: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @Environment(\.appearance) private var appearance
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let fill = TravelingModeBanner.fill(for: appearance.accent, dark: colorScheme == .dark)
        HStack(spacing: 4) {
            Image(systemName: "suitcase.fill")
                .font(.caption2.weight(.bold))
                .accessibilityHidden(true)
            Text(settings.travelingShowFullPrayers ? "TRAVELING" : "QASR")
                .font(.caption2.weight(.heavy))
                .tracking(AppLanguage.letterSpacing(0.6))
        }
        .foregroundColor(.white)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(ChipShape(.caption2).fill(fill))
        .fixedSize()
        .accessibilityElement(children: .combine)
        .accessibilityLabel(settings.travelingShowFullPrayers ? "Traveling mode on" : "Traveling mode on, Qasr prayers")
    }
}
#endif
