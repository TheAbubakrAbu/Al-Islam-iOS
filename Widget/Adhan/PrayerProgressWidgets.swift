import SwiftUI
import WidgetKit

// The progress additions: a shared auto-filling bar showing how far the CURRENT prayer's window has
// elapsed (from its own start to the next prayer's time), plus the new progress-centric widgets -
// a lock-screen ring, a lock-screen countdown, the solar-wave rectangular, the "Prayer Day" medium
// board, and a fasting countdown. All ride the existing PrayersProvider; the bar and ring use
// `ProgressView(timerInterval:)` (iOS 16+), which WidgetKit animates continuously WITHOUT timeline
// reloads - the same mechanism as `Text(style: .timer)`.

// MARK: - Shared progress bar

/// A thin linear progress bar spanning the current prayer's window. On iOS 16+ it fills in real time;
/// on iOS 15 it falls back to a static fill computed at the entry's own date (entries are pre-built at
/// every prayer boundary, so even the static bar is never wildly stale).
struct PrayerIntervalProgressBar: View {
    let current: Prayer
    let next: Prayer
    /// The entry's date - NOT Date(): WidgetKit archives views when the timeline is built, so Date()
    /// would be the build time for every pre-built future entry.
    let entryDate: Date
    var tint: Color

    private var fallbackFraction: Double {
        let total = next.time.timeIntervalSince(current.time)
        guard total > 0 else { return 0 }
        return min(max(entryDate.timeIntervalSince(current.time) / total, 0), 1)
    }

    var body: some View {
        if current.time < next.time {
            Group {
                if #available(iOS 16.0, watchOS 9.0, *) {
                    ProgressView(timerInterval: current.time...next.time, countsDown: false,
                                 label: { EmptyView() }, currentValueLabel: { EmptyView() })
                } else {
                    ProgressView(value: fallbackFraction)
                }
            }
            .progressViewStyle(.linear)
            .tint(tint)
            // The system draws this bar 4pt thick and WidgetKit won't live-animate a custom style's
            // fraction, so the drawn bar is squashed to half thickness instead, keeping the live fill.
            //
            // The frame then has to MATCH the drawn 2pt, not the unsquashed 4pt. Measured on device:
            // the style's intrinsic height is exactly 4pt with no phantom label space (an older
            // comment here claimed otherwise), and `scaleEffect` is a paint-time transform that
            // leaves layout at 4pt - so a 4pt frame reserved a point of dead air above AND below
            // every bar in the app. At 2pt the reserved slot is exactly the ink.
            .scaleEffect(x: 1, y: 0.5, anchor: .center)
            .frame(height: 2)
        }
    }
}

/// The one "no data yet" state every home-screen prayer widget shows, so an empty gallery of them
/// reads as one app rather than a scatter of bare strings. Lock-screen widgets keep plain text - the
/// system's vibrant rendering does their styling.
struct PrayerWidgetEmptyState: View {
    var tint: Color
    /// true = rendered over a sky gradient: white styling instead of accent/secondary.
    var skyStyle: Bool = false

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "moon.stars")
                .font(.title3)
                .foregroundColor(skyStyle ? .white : tint)

            Text("Open app to get prayer times")
                .font(.caption)
                .foregroundColor(skyStyle ? .white.opacity(0.9) : .secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The date and the place: today's Hijri date and the city the times are computed for, the two lines of
/// context every medium and large layout carries (user rule, 2026-09-05). One row, date leading and city
/// trailing, where a layout has the width; stacked where it doesn't. Dimmed on both backgrounds: it is
/// context, never the message. The city is left out until the app has one.
struct PrayerWidgetContextRow: View {
    let entry: PrayersProvider.Entry
    /// true = over a sky gradient: white at reduced opacity instead of secondary.
    var skyStyle: Bool = false
    /// true = the date above the city (a narrow column) instead of side by side.
    var stacked: Bool = false
    /// The stacked pair's edge.
    var alignment: HorizontalAlignment = .leading
    var font: Font = .caption2

    var body: some View {
        Group {
            if stacked {
                VStack(alignment: alignment, spacing: 2) {
                    date
                    WidgetCityWeatherLine(city: entry.currentCity, weather: entry.weather)
                }
            } else {
                HStack(spacing: 8) {
                    date
                    Spacer(minLength: 0)
                    WidgetCityWeatherLine(city: entry.currentCity, weather: entry.weather)
                }
            }
        }
        .font(font)
        .foregroundColor(skyStyle ? .white.opacity(0.75) : .secondary)
        .lineLimit(1)
        // Its own height, whatever the column around it offers first. The date may shrink to fit a
        // narrow WIDTH, and a line that may shrink is also the one a stack squeezes when its first,
        // equal-share offer is a point short: on the Current Prayer board the date was drawn at three
        // quarters of the city's size beside a tall, half-empty arc (seen 2026-11-29, once the city
        // line stopped shrinking and the whole squeeze fell on the date).
        .fixedSize(horizontal: false, vertical: true)
    }

    /// The date keeps its size first (shrinking a little if it must); the place line truncates.
    private var date: some View {
        Text(AdhanWidgetDateFormatting.hijriDate(for: entry, style: .medium))
            .minimumScaleFactor(0.6)
            .layoutPriority(1)
    }
}

/// The city as every widget prints it: at the line's own size, never squeezed. A name too long for its
/// slot is SHORTENED, not shrunk: first the region goes ("Rancho Santa Margarita, CA" becomes "Rancho
/// Santa Margarita"), then the name ends in an ellipsis.
///
/// It used to be a bare `Text` that inherited its layout's `minimumScaleFactor` (0.5 or 0.6 on most
/// widgets), so a long city was set at half size between a full-size location arrow and a full-size
/// temperature, and often cut as well (Abu, 2026-11-29: "the city gets squished and looks ugly").
/// The 0.9 here is only the last few points before the ellipsis; it replaces whatever the layout set.
struct WidgetCityText: View {
    let city: String

    /// The city without its region, or nil when there is nothing to drop: no comma (Latin or Arabic),
    /// or a pair of coordinates standing in for a city that has no name yet ("(21.422, 39.826)").
    static func withoutRegion(_ city: String) -> String? {
        guard !city.hasPrefix("("), let comma = city.firstIndex(where: { $0 == "," || $0 == "\u{060C}" }) else { return nil }
        let name = city[..<comma].trimmingCharacters(in: .whitespaces)
        return name.count >= 3 ? name : nil
    }

    var body: some View {
        Group {
            if let short = Self.withoutRegion(city) {
                ViewThatFits(in: .horizontal) {
                    Text(city)
                    Text(short)
                }
            } else {
                Text(city)
            }
        }
        .lineLimit(1)
        .truncationMode(.tail)
        .minimumScaleFactor(0.9)
    }
}

/// The city with the weather to its RIGHT, on one line (Abu, 2026-10-11: "if you mention the temperature
/// put it to the right of location, if it can't fit then truncate"). The temperature never shrinks or
/// clips; the city name gives way, by `WidgetCityText`'s rule: shortened, never set smaller than the
/// arrow and the temperature beside it. With no city yet, the weather stands alone; with neither, nothing.
struct WidgetCityWeatherLine: View {
    let city: String
    let weather: SkyWeather?

    var body: some View {
        HStack(spacing: 6) {
            if !city.isEmpty {
                HStack(spacing: 3) {
                    Image(systemName: "location.fill")

                    WidgetCityText(city: city)
                }
            }
            WidgetWeatherChip(weather: weather)
                .fixedSize()
                .layoutPriority(1)
        }
        .lineLimit(1)
    }
}

/// The weather beside a widget's city: the condition's symbol and the temperature, in whatever font
/// and colour the line around it wears. Nothing at all without a fresh reading (SkyWeather.swift),
/// so a widget with the weather off is laid out exactly as before.
struct WidgetWeatherChip: View {
    let weather: SkyWeather?

    var body: some View {
        if let weather {
            HStack(spacing: 3) {
                Image(systemName: weather.symbolName)
                Text(weather.temperatureText)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(weather.conditionText), \(weather.temperatureText)")
        }
    }
}

// MARK: - Equals shrink together

/// Labels shown side by side as equals (the day's prayers across a row, a grid of prayer cells, the rows
/// of a prayer list) shrink TOGETHER, never one at a time. Each used to carry its own
/// `minimumScaleFactor`, which shrinks a label only if IT is long: at large text "Maghrib" came out
/// smaller than "Asr" beside it (Abu, 2026-12-10: "it's chopped"). This lays the whole group out at the
/// reader's text size, then one and two Dynamic Type sizes smaller, then (for a reader of very large text) at the
/// standard size and the one under it, and only when none of those fits
/// gives way to the group as it was drawn before, each label shrinking on its own: a widget is a fixed
/// canvas, with nowhere to scroll or reflow to. The widget twin of the app's `ShrinkTogether`, which
/// these targets do not compile.
///
/// `content` gets `lastGuard` true for that fallback only, and a label passes it to its own floor
/// (`.minimumScaleFactor(lastGuard ? 0.5 : 1)`). The tries before it are judged by their ideal size, so
/// they must ask for it honestly: text that does not stretch, and cells sharing a row equally measured
/// with `widgetMeasured(as:)`. `axes` is `.horizontal` for a row inside a stack (a stack's first offer of
/// height is no measure of the room); both axes where the group is given the widget's whole height.
struct WidgetShrinkTogether<Content: View>: View {
    private let axes: Axis.Set
    private let content: (_ lastGuard: Bool) -> Content

    @Environment(\.dynamicTypeSize) private var typeSize

    init(in axes: Axis.Set = .horizontal, @ViewBuilder content: @escaping (_ lastGuard: Bool) -> Content) {
        self.axes = axes
        self.content = content
    }

    var body: some View {
        if #available(iOS 16.0, watchOS 9.0, *) {
            ViewThatFits(in: axes) {
                content(false).minimumScaleFactor(1)
                content(false).minimumScaleFactor(1).dynamicTypeSize(smaller(by: 1))
                content(false).minimumScaleFactor(1).dynamicTypeSize(smaller(by: 2))
                content(false).minimumScaleFactor(1).dynamicTypeSize(min(smaller(by: 2), .large))
                content(false).minimumScaleFactor(1).dynamicTypeSize(min(smaller(by: 2), .medium))
                content(true)
            }
        } else {
            content(true)
        }
    }

    /// The text size `steps` below the reader's, stopping at the smallest.
    private func smaller(by steps: Int) -> DynamicTypeSize {
        let sizes = DynamicTypeSize.allCases
        guard let index = sizes.firstIndex(of: typeSize) else { return typeSize }
        return sizes[max(index - steps, 0)]
    }
}

extension View {
    /// Laid out at whatever width it is offered, but measured as `measure`, drawn hidden behind it. For
    /// cells that share a row equally (a grid's flexible columns, tiles or columns side by side): their
    /// own ideal width is the SUM of the cells' (or, for a `LazyVGrid`, nothing honest at all), and a row
    /// that passed as fitting by that sum still cut its widest cell, which only got an equal share.
    func widgetMeasured<Measure: View>(as measure: Measure) -> some View {
        ZStack {
            measure
                .hidden()
                .accessibilityHidden(true)

            self.frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity)
        }
    }
}

/// `columns` columns `spacing` apart, each as wide as the widest of `cells` (all of them drawn in every
/// column, on top of one another): the honest width of cells laid out in equal columns, for
/// `widgetMeasured(as:)`.
struct WidgetEqualColumns<Cells: View>: View {
    let columns: Int
    let spacing: CGFloat
    let cells: Cells

    init(columns: Int, spacing: CGFloat, @ViewBuilder cells: () -> Cells) {
        self.columns = columns
        self.spacing = spacing
        self.cells = cells()
    }

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(0..<columns, id: \.self) { _ in
                ZStack { cells }
            }
        }
    }
}

/// A traveler's list: a prayer's name over its time beside its symbol. "Maghrib/Isha" and "12:45 PM" are wider than a
/// small tile or half a medium one at any size that can be read, so the combined name shrank alone, to two thirds of
/// the rows above it. The short list has the height for two lines instead (2027-01-01).
struct PrayerStackedRow: View {
    let prayer: Prayer
    let color: Color
    var lastGuard = false

    /// Whether the day's list is a traveler's: four rows, with a combined name among them.
    static func suits(_ prayers: [Prayer]) -> Bool {
        prayers.count < 5 && prayers.contains { $0.nameTransliteration.contains("/") }
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: prayer.image)
                .font(.caption)
                .frame(width: 16, alignment: .center)

            VStack(alignment: .leading, spacing: 0) {
                Text(prayer.shortDisplayName.localizedDisplay)
                    .font(.caption.weight(.semibold))

                Text(ClockFormat.string(prayer.time))
                    .font(.caption2.monospacedDigit())
            }
        }
        .foregroundColor(color)
        .lineLimit(1)
        .minimumScaleFactor(lastGuard ? 0.5 : 1)
    }
}

/// The tier ladder every full-day prayer list shares: past prayers recede, the current one takes
/// the accent (white over a sky gradient), upcoming ones stay readable. One ladder - the same
/// three tiers used to be copied per widget, each hand-edited in lockstep.
func prayerTierColor(for prayer: Prayer, in prayers: [Prayer], entry: PrayersProvider.Entry, skyStyle: Bool = false) -> Color {
    guard let index = prayers.firstIndex(where: { $0.id == prayer.id }),
          let currentIndex = prayers.firstIndex(where: {
              $0.nameTransliteration == entry.currentPrayer?.nameTransliteration
          }) else { return skyStyle ? .white.opacity(0.6) : .secondary }

    if index < currentIndex { return skyStyle ? .white.opacity(0.6) : .secondary }
    if index == currentIndex { return skyStyle ? .white : entry.accentColor.color }
    return skyStyle ? .white.opacity(0.8) : .primary
}

/// True when this prayer is the one the day is currently in, by the same name match the app's own
/// layouts use (`currentPrayerName`), so a widget fills exactly the tile the tab does.
func isCurrentPrayer(_ prayer: Prayer, entry: PrayersProvider.Entry) -> Bool {
    guard let current = entry.currentPrayer?.nameTransliteration else { return false }
    return current == prayer.nameTransliteration
}

/// The rounded well under a Prayer Tiles cell, from the app's `PrayerCellWell` (iPhone/Adhan/Prayers/
/// PrayerList.swift). The current prayer's well fills with the accent at 20% behind a 45% border; every
/// other gets a bare 5% neutral so the grid still reads as tiles. Over a sky gradient the accent is
/// unreadable, so there the fill is white and the neutral drops out (the gradient IS the background).
///
/// Only Prayer Tiles wears it. Prayer Grid and Prayer Split had it from 2026-10-05 and went back to their
/// flat 4.6.4 cells on 2026-10-19; the tiled look came back on 2026-10-28 as a widget of its own.
///
/// No `softShadow` (the app's well carries one): a widget is a still archived image and the shadow
/// cost a visible halo on the gradient without adding depth.
struct PrayerWidgetCellWell: View {
    let isCurrent: Bool
    let accent: Color
    var cornerRadius: CGFloat = 10
    var skyStyle: Bool = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let fill: Color = isCurrent
            ? (skyStyle ? Color.white.opacity(0.22) : accent.opacity(0.2))
            : (skyStyle ? .clear : Color.primary.opacity(0.05))
        let border: Color = isCurrent
            ? (skyStyle ? Color.white.opacity(0.55) : accent.opacity(0.45))
            : .clear
        shape
            .fill(fill)
            .overlay(shape.strokeBorder(border, lineWidth: 1))
    }
}

/// Three-ish letters so a prayer name survives tiny lock-screen surfaces; combined traveling rows keep
/// only their first member's abbreviation.
func prayerAbbreviation(_ prayer: Prayer) -> String {
    switch prayer.nameTransliteration {
    case "Fajr":                    return String(localized: "FJR", comment: "Three-letter prayer abbreviation")
    case "Shurooq":                 return String(localized: "SHQ", comment: "Three-letter prayer abbreviation")
    case "Duhaa":                   return String(localized: "DUH", comment: "Three-letter prayer abbreviation")
    case "Dhuhr", "Dhuhr/Asr":      return String(localized: "DHR", comment: "Three-letter prayer abbreviation")
    case "Jumuah":                  return String(localized: "JUM", comment: "Three-letter prayer abbreviation")
    case "Asr":                     return String(localized: "ASR", comment: "Three-letter prayer abbreviation")
    case "Maghrib", "Maghrib/Isha": return String(localized: "MGB", comment: "Three-letter prayer abbreviation")
    case "Isha":                    return String(localized: "ISH", comment: "Three-letter prayer abbreviation")
    default:                        return String(prayer.shortDisplayName.localizedDisplay.prefix(3)).localizedUppercase
    }
}

// MARK: - Lock screen: progress ring

/// An accessoryCircular ring that fills as the current prayer's window elapses, with the prayer's
/// symbol and a compact name in the middle.
@available(iOS 16.0, *)
struct PrayerProgressRingView: View {
    var entry: PrayersProvider.Entry

    var body: some View {
        if let current = entry.currentPrayer, let next = entry.nextPrayer, current.time < next.time {
            ZStack {
                ProgressView(timerInterval: current.time...next.time, countsDown: false,
                             label: { EmptyView() }, currentValueLabel: { EmptyView() })
                    .progressViewStyle(.circular)

                VStack(spacing: 0) {
                    Image(systemName: current.image)
                        .font(.caption2)

                    Text(prayerAbbreviation(current))
                        .font(.system(size: 9, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .padding(10)
            }
        } else {
            Image(systemName: "moon.stars")
                .font(.title3)
        }
    }
}

@available(iOS 16.0, *)
struct PrayerProgressRingWidget: Widget {
    let kind: String = AdhanWidgetKind.PrayerProgressRingWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            PrayerProgressRingView(entry: entry)
                .widgetContainerBackground(accessory: true)
        }
        .supportedFamilies([.accessoryCircular])
        .configurationDisplayName("Prayer Progress Ring")
        .description("A ring that fills as the current prayer time passes")
    }
}

// MARK: - Lock screen: current prayer countdown

/// An accessoryCircular live countdown: the current prayer's symbol and name with the time remaining
/// until the next prayer, ticking down. (The existing circular widget shows the NEXT prayer's clock
/// time; this one answers "how long do I have left".)
@available(iOS 16.0, *)
struct PrayerCountdownCircularView: View {
    var entry: PrayersProvider.Entry

    var body: some View {
        VStack(spacing: 0) {
            if let current = entry.currentPrayer, let next = entry.nextPrayer {
                if !current.nameTransliteration.contains("/") {
                    Image(systemName: current.image)
                        .font(.system(size: 10))
                }

                Text(current.shortDisplayName.localizedDisplay)
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)

                Text(next.time, style: .timer)
                    .font(.caption2.monospacedDigit())
                    .lineLimit(1)
            } else {
                Text("Open app")
                    .font(.caption2)
            }
        }
        .multilineTextAlignment(.center)
        .minimumScaleFactor(0.6)
    }
}

@available(iOS 16.0, *)
struct PrayerCountdownCircularWidget: Widget {
    let kind: String = AdhanWidgetKind.PrayerCountdownCircularWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            PrayerCountdownCircularView(entry: entry)
                .widgetContainerBackground(accessory: true)
        }
        .supportedFamilies([.accessoryCircular])
        .configurationDisplayName("Current Prayer Countdown")
        .description("The current prayer and the time remaining in it")
    }
}

// MARK: - Lock screen: solar wave

/// The day's solar curve in miniature - the same cosine arc as the app's sky card - with a dot at each
/// mandatory prayer and the sun at the entry's moment, over the current prayer's name and countdown.
@available(iOS 16.0, *)
struct PrayerWaveView: View {
    var entry: PrayersProvider.Entry

    /// Fraction of the civil day (midnight → midnight) for a time. The in-app card centers its window on
    /// solar noon; at this size the difference is under a pixel, so the simpler window wins.
    private func dayFraction(of date: Date) -> Double {
        let start = Calendar.current.startOfDay(for: date)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
        let length = end.timeIntervalSince(start)
        guard length > 0 else { return 0 }
        return min(max(date.timeIntervalSince(start) / length, 0), 1)
    }

    /// Solar-noon fraction: midpoint of Shurooq and Maghrib when both exist, else clock noon.
    private var noonFraction: Double {
        let full = entry.fullPrayers
        guard let sunrise = full.first(where: { $0.nameTransliteration == "Shurooq" })?.time,
              let sunset = full.first(where: { $0.nameTransliteration == "Maghrib" })?.time
        else { return 0.5 }
        return (dayFraction(of: sunrise) + dayFraction(of: sunset)) / 2
    }

    /// Normalized -1…1 curve height, mapped so the peak lands at solar noon (see SkyView's SolarCurve).
    private func height(at fraction: Double) -> Double {
        cos(2 * .pi * (fraction - noonFraction))
    }

    private var dotPrayers: [Prayer] {
        entry.prayers.filter { Settings.adhanEligiblePrayerNames.contains($0.nameTransliteration) }
    }

    var body: some View {
        VStack(spacing: 2) {
            if let current = entry.currentPrayer, let next = entry.nextPrayer {
                WaveGraph(
                    noonFraction: noonFraction,
                    dotFractions: dotPrayers.map { dayFraction(of: $0.time) },
                    sunFraction: dayFraction(of: entry.date)
                )

                HStack {
                    Text(current.shortDisplayName.localizedDisplay)
                        .font(.headline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)

                    Spacer()

                    Text(next.time, style: .timer)
                        .font(.subheadline.monospacedDigit())
                        .multilineTextAlignment(.trailing)
                }
            } else {
                Text("Open app to get prayer times")
                    .font(.caption)
            }
        }
    }

    /// The arc itself: the dashed cosine curve, one dot per mandatory prayer, and the sun at the
    /// entry's moment. All positions are precomputed fractions - the graph only maps them into its rect.
    private struct WaveGraph: View {
        let noonFraction: Double
        let dotFractions: [Double]
        let sunFraction: Double

        private func point(at fraction: Double, in rect: CGRect) -> CGPoint {
            let inset: CGFloat = 4
            let usable = rect.height - 2 * inset
            let height = cos(2 * .pi * (fraction - noonFraction))
            return CGPoint(
                x: rect.minX + CGFloat(fraction) * rect.width,
                y: rect.maxY - inset - CGFloat((height + 1) / 2) * usable
            )
        }

        var body: some View {
            GeometryReader { geo in
                let rect = CGRect(origin: .zero, size: geo.size)

                ZStack {
                    Path { path in
                        let steps = 48
                        for i in 0...steps {
                            let p = point(at: Double(i) / Double(steps), in: rect)
                            i == 0 ? path.move(to: p) : path.addLine(to: p)
                        }
                    }
                    .stroke(Color.white.opacity(0.55), style: StrokeStyle(lineWidth: 1.5, dash: [2, 3]))

                    ForEach(dotFractions, id: \.self) { fraction in
                        Circle()
                            .fill(Color.white.opacity(0.85))
                            .frame(width: 3.5, height: 3.5)
                            .position(point(at: fraction, in: rect))
                    }

                    Circle()
                        .fill(Color.white)
                        .frame(width: 7, height: 7)
                        .position(point(at: sunFraction, in: rect))
                }
            }
        }
    }
}

@available(iOS 16.0, *)
struct PrayerWaveWidget: Widget {
    let kind: String = AdhanWidgetKind.PrayerWaveWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            PrayerWaveView(entry: entry)
                .widgetContainerBackground(accessory: true)
        }
        .supportedFamilies([.accessoryRectangular])
        .configurationDisplayName("Prayer Wave")
        .description("The day's prayers on the solar arc, with the current prayer's countdown")
    }
}

// MARK: - Home screen: Prayer Day board

/// The whole day on one medium widget: the current prayer and its live countdown up top, the
/// auto-filling progress bar across the middle, and every prayer of the day along the bottom with the
/// current one accented and underlined.
struct PrayerDayView: View {
    var entry: PrayersProvider.Entry
    /// true = rendered inside the sky-gradient twin: white tiers replace accent/secondary
    /// (accent-on-gradient is unreadable). Layout is untouched.
    var skyStyle: Bool = false

    private func tint(_ prayer: Prayer) -> Color {
        if skyStyle { return .white }
        return prayer.nameTransliteration == "Shurooq" ? .primary : entry.accentColor.color
    }

    private func isCurrent(_ prayer: Prayer) -> Bool {
        isCurrentPrayer(prayer, entry: entry)
    }

    var body: some View {
        if let current = entry.currentPrayer, let next = entry.nextPrayer {
            VStack(spacing: 8) {
                // The prayer and its countdown at the two ends, the date and city on their own line
                // beneath: the date used to sit between them, which left no room for the city.
                VStack(spacing: 3) {
                    HStack {
                        HStack(spacing: 6) {
                            Image(systemName: current.image)
                                .font(.subheadline)

                            Text(current.shortDisplayName.localizedDisplay)
                                .font(.headline)
                        }
                        .foregroundColor(tint(current))

                        Spacer()

                        Text(next.time, style: .timer)
                            .font(.subheadline.monospacedDigit())
                            .multilineTextAlignment(.trailing)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                    PrayerWidgetContextRow(entry: entry, skyStyle: skyStyle)
                }
                // Its own height, and the arc below takes what is left: these lines may shrink to fit a narrow width,
                // and a full stack squeezed them for height instead, the prayer's name at two thirds of its size.
                .fixedSize(horizontal: false, vertical: true)

                PrayerIntervalProgressBar(
                    current: current,
                    next: next,
                    entryDate: entry.date,
                    tint: skyStyle ? .white : entry.accentColor.color
                )

                // The day's solar arc through the middle - between the countdown block above and
                // the prayer columns below - soaking up the leftover height the centered stack
                // used to leave as margins.
                SolarArcGraph(entry: entry, skyStyle: skyStyle, compact: true)
                    .frame(minHeight: 12, maxHeight: .infinity)
                    .layoutPriority(-1)

                // Pinned to both edges: spacers only BETWEEN the columns (the tracker's rule). The
                // columns shrink as one, never a long name on its own (`WidgetShrinkTogether`).
                WidgetShrinkTogether { lastGuard in
                    // By their feet, so the times stand on one line where a long name had to be set smaller.
                    HStack(alignment: .bottom, spacing: 0) {
                        ForEach(Array(entry.prayers.enumerated()), id: \.element.id) { index, prayer in
                            if index > 0 { Spacer(minLength: 4) }
                            dayColumn(prayer, lastGuard: lastGuard)
                        }
                    }
                }
            }
        } else {
            PrayerWidgetEmptyState(tint: entry.accentColor.color, skyStyle: skyStyle)
        }
    }

    /// One prayer's column along the bottom: its name over its time, underlined when it is current.
    private func dayColumn(_ prayer: Prayer, lastGuard: Bool) -> some View {
        let current = isCurrent(prayer)
        let accent: Color = skyStyle ? .white : entry.accentColor.color
        return VStack(spacing: 3) {
            Text(prayer.shortDisplayName.localizedDisplay)
                .font(.caption2.weight(current ? .bold : .semibold))

            Text(ClockFormat.string(prayer.time))
                .font(.caption2.monospacedDigit())

            // The underline marking the current prayer, mirrored from the row highlight
            // the app's list uses; a clear twin under the others keeps the row heights even.
            Capsule()
                .fill(current ? accent : .clear)
                .frame(width: 24, height: 2)
        }
        .foregroundColor(current ? accent : (skyStyle ? .white.opacity(0.8) : .primary))
        .lineLimit(1)
        .minimumScaleFactor(lastGuard ? 0.5 : 1)
    }
}

struct PrayerDayWidget: Widget {
    let kind: String = AdhanWidgetKind.PrayerDayWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            PrayerDayView(entry: entry)
                .widgetContainerBackground(legacyPadding: true)
        }
        .supportedFamilies([.systemMedium])
        .configurationDisplayName("Prayer Day")
        .description("Every prayer of the day, with the current prayer's live countdown and progress")
    }
}

/// The Prayer Day widget, unchanged, over the current prayer's sky gradient.
struct PrayerDaySkyWidget: Widget {
    let kind: String = AdhanWidgetKind.PrayerDaySkyWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            PrayerDayView(entry: entry, skyStyle: true)
                .modifier(PrayerSkyChrome(entry: entry))
        }
        .supportedFamilies([.systemMedium])
        .configurationDisplayName("Prayer Day Sky")
        .description("Every prayer of the day, over the current prayer's sky gradient")
    }
}

// MARK: - Home screen: fasting countdown

/// Suhoor/iftar countdown for anyone fasting - Ramadan or a voluntary fast. During fasting hours
/// (Fajr → Maghrib) it counts down to iftar with the day's progress filling behind it; outside them it
/// counts down to Fajr, when the next fast would begin.
struct FastingCountdownView: View {
    var entry: PrayersProvider.Entry
    /// true = rendered inside the sky-gradient twin: white replaces accent/secondary. Layout untouched.
    var skyStyle: Bool = false

    private var accent: Color {
        skyStyle ? .white : entry.accentColor.color
    }

    private var hijriDate: String {
        AdhanWidgetDateFormatting.hijriDate(for: entry, style: .full)
    }

    /// (label, deadline, windowStart): iftar with the Fajr→Maghrib window while fasting, otherwise the
    /// next Fajr with the Maghrib→Fajr night window.
    private var phase: (label: String, deadline: Date, windowStart: Date)? {
        let full = entry.fullPrayers
        guard let fajr = full.first(where: { $0.nameTransliteration == "Fajr" })?.time,
              let maghrib = full.first(where: { $0.nameTransliteration == "Maghrib" })?.time,
              fajr < maghrib else { return nil }

        let now = entry.date
        if now < fajr {
            let lastMaghrib = Calendar.current.date(byAdding: .day, value: -1, to: maghrib) ?? maghrib
            return ("Suhoor ends in", PrayerMinute.suhoorEnd(forFajr: fajr), lastMaghrib)
        }
        if now < maghrib {
            return ("Iftar in", maghrib, fajr)
        }
        let nextFajr = entry.nextFajr ?? Calendar.current.date(byAdding: .day, value: 1, to: fajr) ?? fajr
        return ("Suhoor ends in", PrayerMinute.suhoorEnd(forFajr: nextFajr), maghrib)
    }

    /// The phase label as the reader sees it; `phase.label` stays the English key the icon matches on.
    private func phaseLabel(_ label: String) -> String {
        label == "Iftar in" ? String(localized: "Iftar in") : String(localized: "Suhoor ends in")
    }

    /// A countdown that holds at 0:00 once the deadline passes. Suhoor ends a minute before Fajr and
    /// the timeline's next entry is at Fajr, so for that minute the suhoor entry is still on screen,
    /// and the plain `.timer` style would count back up from zero.
    private func countdown(to deadline: Date) -> Text {
        if #available(iOS 16.0, *) {
            return Text(timerInterval: min(entry.date, deadline)...deadline, countsDown: true)
        }
        return Text(deadline, style: .timer)
    }

    var body: some View {
        if let phase {
            VStack(spacing: 8) {
                HStack {
                    HStack(spacing: 6) {
                        Image(systemName: phase.label == "Iftar in" ? "sunset.fill" : "sunrise.fill")
                            .font(.subheadline)

                        // Led right to left in Arabic (`Text.rightToLeftLine`): the key is two arguments.
                        Text("\(phaseLabel(phase.label)) \(countdown(to: phase.deadline))")
                            .rightToLeftLine()
                            .font(.headline)
                    }
                    .foregroundColor(accent)

                    Spacer()

                    Text(ClockFormat.string(phase.deadline))
                        .font(.subheadline.monospacedDigit())
                        .foregroundColor(skyStyle ? .white.opacity(0.75) : .secondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)

                Group {
                    if #available(iOS 16.0, *), phase.windowStart < phase.deadline {
                        ProgressView(timerInterval: phase.windowStart...phase.deadline, countsDown: false,
                                     label: { EmptyView() }, currentValueLabel: { EmptyView() })
                    } else {
                        ProgressView(value: staticFraction(for: phase))
                    }
                }
                .progressViewStyle(.linear)
                .tint(accent)
                // Same half-thickness squash + phantom-label-space trim as `PrayerIntervalProgressBar`.
                .scaleEffect(x: 1, y: 0.5, anchor: .center)
                .frame(height: 4)

                // Header at the top, footer at the bottom - the same anchoring `PrayerDayView` gets
                // for free from its greedy arc. Without it these three fixed-height rows clumped in
                // the vertical middle with a wide dead margin above and below, which is what made
                // this medium tile read as a different height from the ones beside it.
                Spacer(minLength: 0)

                HStack {
                    if !entry.currentCity.isEmpty {
                        Image(systemName: "location.fill")
                            .font(.caption2)
                            .foregroundColor(accent)

                        WidgetCityText(city: entry.currentCity)
                            .font(.caption2)
                    }

                    Spacer()

                    Text(hijriDate)
                        .font(.caption2)
                        .foregroundColor(skyStyle ? .white.opacity(0.75) : .secondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            PrayerWidgetEmptyState(tint: accent, skyStyle: skyStyle)
        }
    }

    private func staticFraction(for phase: (label: String, deadline: Date, windowStart: Date)) -> Double {
        let total = phase.deadline.timeIntervalSince(phase.windowStart)
        guard total > 0 else { return 0 }
        return min(max(entry.date.timeIntervalSince(phase.windowStart) / total, 0), 1)
    }
}

struct FastingCountdownWidget: Widget {
    let kind: String = AdhanWidgetKind.FastingCountdownWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            FastingCountdownView(entry: entry)
                .widgetContainerBackground(legacyPadding: true)
        }
        .supportedFamilies([.systemMedium])
        .configurationDisplayName("Fasting Countdown")
        .description("Counts down to iftar while fasting, and to suhoor's end overnight")
    }
}

/// The Fasting Countdown widget, unchanged, over the current prayer's sky gradient.
struct FastingCountdownSkyWidget: Widget {
    let kind: String = AdhanWidgetKind.FastingCountdownSkyWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            FastingCountdownView(entry: entry, skyStyle: true)
                .modifier(PrayerSkyChrome(entry: entry))
        }
        .supportedFamilies([.systemMedium])
        .configurationDisplayName("Fasting Countdown Sky")
        .description("The suhoor and iftar countdown, over the current prayer's sky gradient")
    }
}

// MARK: - Lock screen: prayer row

/// The whole day in one accessoryRectangular strip: a column per mandatory prayer - abbreviation, its
/// symbol, and its time - with the current one at full strength and the rest dimmed.
///
/// Every column is set at ONE size, the largest the whole row fits at. Each text used to shrink on its
/// own (`minimumScaleFactor`) to fit its fifth of 160pt, so "12:30 PM" came out smaller than "5:30 AM"
/// beside it, the labels over them sat at different heights, and the row filled half the widget's
/// height (Abu, 2026-12-08, a lock screen photo: "the text for the times are different looks so
/// hideous"). The times drop AM/PM, which is what pushed them to 9pt: five of them in order, from Fajr
/// to Isha, say which half of the day each is in. A 24-hour phone gets its own "17:30".
@available(iOS 16.0, *)
struct PrayerRowLockView: View {
    var entry: PrayersProvider.Entry

    private var rowPrayers: [Prayer] {
        entry.prayers.filter { Settings.adhanEligiblePrayerNames.contains($0.nameTransliteration) }
    }

    /// The sizes the row tries, largest first. `ViewThatFits` takes the first whose texts all fit at full
    /// size, so the five columns can never disagree.
    private static let sizes: [CGFloat] = [13, 12, 11, 10]

    var body: some View {
        if rowPrayers.isEmpty {
            Text("Open app to get prayer times")
                .font(.caption)
        } else {
            ViewThatFits(in: .horizontal) {
                ForEach(Self.sizes, id: \.self) { size in
                    row(size: size)
                }
                // Past the smallest size (a very long localized label): that size, shrunk as one.
                row(size: Self.sizes.last ?? 10)
                    .minimumScaleFactor(0.7)
            }
        }
    }

    private func row(size: CGFloat) -> some View {
        // A gap of half the type size at least, so the chosen size never runs two times together
        // ("12:03 2:33" read as one number at a size that only just fit).
        HStack(alignment: .top, spacing: (size / 2).rounded()) {
            ForEach(rowPrayers, id: \.nameTransliteration) { prayer in
                let isCurrent = isCurrentPrayer(prayer, entry: entry)

                VStack(spacing: 3) {
                    Text(prayerAbbreviation(prayer))
                        .font(.system(size: size, weight: isCurrent ? .bold : .semibold))

                    // One height for every symbol: the sunrise ones are shorter than the moon, and a
                    // symbol's own height moved its column's time up or down.
                    Image(systemName: prayer.image)
                        .font(.system(size: size + 1))
                        .frame(height: size + 4)

                    Text(ClockFormat.parts(prayer.time).digits)
                        .font(.system(size: size, weight: isCurrent ? .bold : .medium).monospacedDigit())
                }
                .fixedSize()
                .frame(maxWidth: .infinity)
                .opacity(isCurrent ? 1 : 0.6)
            }
        }
        .lineLimit(1)
    }
}

@available(iOS 16.0, *)
struct PrayerRowLockWidget: Widget {
    let kind: String = AdhanWidgetKind.PrayerRowLockWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            PrayerRowLockView(entry: entry)
                .widgetContainerBackground(accessory: true)
        }
        .supportedFamilies([.accessoryRectangular])
        .configurationDisplayName("Prayer Row")
        .description("All of today's prayers in one row, with the current one highlighted")
    }
}

// MARK: - Lock screen: current prayer progress

/// The current prayer's name over its window's auto-filling bar, with the live countdown and what it
/// lands on beneath - "where you are and how long is left".
@available(iOS 16.0, *)
struct NextPrayerProgressView: View {
    var entry: PrayersProvider.Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            if let current = entry.currentPrayer, let next = entry.nextPrayer {
                HStack {
                    if !current.nameTransliteration.contains("/") {
                        Image(systemName: current.image)
                            .font(.caption)
                            .padding(.trailing, -4)
                    }

                    Text(current.shortDisplayName.localizedDisplay)
                        .font(.headline)

                    Spacer()

                    Text(next.time, style: .timer)
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.secondary)
                }

                PrayerIntervalProgressBar(
                    current: current,
                    next: next,
                    entryDate: entry.date,
                    tint: .primary
                )

                Text("Next: \(next.shortDisplayName.localizedDisplay) \(Text(ClockFormat.string(next.time)))")
                    .font(.caption)
            } else {
                Text("Open app to get prayer times")
                    .font(.caption)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }
}

@available(iOS 16.0, *)
struct NextPrayerProgressWidget: Widget {
    let kind: String = AdhanWidgetKind.NextPrayerProgressWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            NextPrayerProgressView(entry: entry)
                .widgetContainerBackground(accessory: true)
        }
        .supportedFamilies([.accessoryRectangular])
        .configurationDisplayName("Current Prayer Progress")
        .description("The current prayer with a live countdown, progress bar, and what's up next")
    }
}

// MARK: - Prayer Ring (lock screen and home screen)

/// The ring the Prayer Ring widgets wear: the capacity gauge's look (a dim track, the bright arc running
/// clockwise from twelve) holding how much of the current prayer's window has PASSED, so it fills as
/// the next prayer comes and is whole when its time is in, with the current prayer's symbol in the
/// middle. Abu, 2026-11-16, from a lock screen photo: "add a widget like that as a lock screen and maybe
/// home screen too".
///
/// It held what was LEFT of the window until 2026-11-26 and so emptied, as the photo's did. On a ring
/// that reads as progress that was backwards (Abu: "if im 5 hours away from a prayer it's almost full
/// if im like 30 minutes it's empty"): the nearer the prayer, the fuller the ring now, the way every
/// progress bar in these widgets already fills (`PrayerIntervalProgressBar`).
///
/// In a widget a circular `ProgressView(timerInterval:)` IS that gauge and WidgetKit runs it live between
/// timeline entries. Outside a widget the same view is the indeterminate spinner, so the in-app gallery
/// (`previewWidgetFamily` set) draws the gauge itself from the entry's own moment.
@available(iOS 16.0, *)
struct PrayerWindowRing: View {
    let current: Prayer
    let next: Prayer
    /// The entry's date, for the gallery's still gauge (never `Date()`, see `PrayerIntervalProgressBar`).
    let entryDate: Date
    /// nil on the lock screen, where the system's vibrant rendering colours it.
    var tint: Color? = nil
    var symbolFont: Font = .system(size: 17, weight: .semibold)
    /// The ring's width on screen. A widget's ring follows its frame (measured on a real lock screen,
    /// 2026-11-26: framed at 46 it drew 46, its stroke the system's own). The gallery's stand-in does
    /// not: the capacity gauge keeps its 58 pt whatever frame it is given, and framed at 46 it ran
    /// over the lines beside it, so there it is laid out at its own size and scaled.
    var diameter: CGFloat = PrayerWindowRing.gaugeDiameter
    /// The time to write in the middle in place of the current prayer's symbol: the lock screen's ring
    /// holds the time it is filling toward (see `PrayerRingLockView`).
    var clock: Date? = nil

    /// The capacity gauge's own size on an iPhone, outside a widget.
    static let gaugeDiameter: CGFloat = 58

    @Environment(\.previewWidgetFamily) private var previewWidgetFamily

    /// The share of the window from the current prayer's time to the next one's that lies behind `date`.
    static func elapsedFraction(from start: Date, to end: Date, at date: Date) -> Double {
        let total = end.timeIntervalSince(start)
        guard total > 0 else { return 0 }
        return min(max(date.timeIntervalSince(start) / total, 0), 1)
    }

    var body: some View {
        ZStack {
            Group {
                if previewWidgetFamily != nil {
                    Gauge(value: Self.elapsedFraction(from: current.time, to: next.time, at: entryDate)) { EmptyView() }
                        .gaugeStyle(.accessoryCircularCapacity)
                        .frame(width: Self.gaugeDiameter, height: Self.gaugeDiameter)
                        .scaleEffect(diameter / Self.gaugeDiameter)
                } else {
                    ProgressView(timerInterval: current.time...next.time, countsDown: false,
                                 label: { EmptyView() }, currentValueLabel: { EmptyView() })
                        .progressViewStyle(.circular)
                }
            }
            .tint(tint)
            .frame(width: diameter, height: diameter)

            if let clock {
                // 8 pt in from the ring's outer edge on each side, past its stroke with room to spare
                // (Abu, 2026-11-30: the time "padding is off it's too small" at 7).
                PrayerRingClock(time: clock, width: diameter - 16)
            } else {
                Image(systemName: current.image)
                    .font(symbolFont)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// A prayer's time set to sit inside a ring: the clock over its AM or PM ("3:45" above a small "PM"),
/// or the clock alone on a 24-hour phone ("15:45"). One size for every prayer: "12:45" is the widest a
/// clock gets and is what the size is chosen for, so Dhuhr's time is not set smaller than Asr's. The
/// digits are the condensed width (2026-11-30): at the regular width "12:45" ran into the ring.
@available(iOS 16.0, *)
struct PrayerRingClock: View {
    let time: Date
    /// The room between the ring's strokes.
    let width: CGFloat

    var body: some View {
        let parts = ClockFormat.parts(time)
        VStack(spacing: -2) {
            Text(parts.digits)
                .font(.system(size: 11, weight: .bold).width(.condensed))

            if let period = parts.period {
                Text(period)
                    .font(.system(size: 7.5, weight: .semibold))
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(width: width)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(ClockFormat.spoken(time)))
    }
}

/// The home screen Prayer Ring widgets' first line: the NEXT prayer's name with the time it comes in
/// beside it ("Asr 3:45 PM"), the name in `nameFont`, the time a step lighter and in `timeColor`
/// (Abu, 2026-11-26: "would be fire if it mentions the time of the next prayer"). One run of text, so
/// the two shrink together where the line is tight and never each on its own. The lock screen widget
/// wore it too until 2026-11-29; its column was too narrow for the pair, and its time is inside the
/// ring now (`PrayerRingClock`).
@available(iOS 16.0, *)
struct PrayerRingNameLine: View {
    let next: Prayer
    var nameFont: Font = .headline.bold()
    var timeFont: Font = .subheadline
    var timeColor: Color? = nil

    var body: some View {
        Text(next.shortDisplayName.localizedDisplay).font(nameFont)
            + Text(verbatim: " ")
            + Text(ClockFormat.string(next.time)).font(timeFont).foregroundColor(timeColor)
    }
}

/// Lock screen, rectangular: the ring with the NEXT prayer's time written inside it, that prayer's name
/// and the live countdown beside it, and the city on a line of its own across the bottom.
///
/// Fourth pass, 2026-11-29 (Abu: "still so chopped ... all 3 text look so ugly"). Until then the ring
/// held the current prayer's symbol and three lines shared the 92 pt beside it: the name with its time,
/// the countdown, the city. That column is too narrow for any of them at a size worth reading. "Maghrib
/// 5:45 PM" shrank to fit while "Asr 3:45 PM" did not (a different size before every prayer, and a
/// traveler's "Maghrib/Isha" lost its time to an ellipsis), and a city as long as "Rancho Santa
/// Margarita, CA" was either set at 6 pt or cut. Each pass since 2026-11-26 moved a size and left the
/// arrangement, so the three lines stayed three unrelated sizes.
///
/// So each thing has the room it needs now, and one size whatever the prayer:
/// - the time is inside the ring, the way the lock screen's own alarm widget sets one: the ring fills
///   toward the time written in it, and the name line no longer has to carry it;
/// - the name (a headline) and the countdown (a subheadline) have the column to themselves;
/// - the city has the widget's whole width, where 26 characters fit at 11 pt without shrinking.
///   `WidgetCityText` drops the region and then truncates a longer one; it never shrinks.
///
/// The ring is 40 pt, 4 pt over the city's line: 57 of the widget's 58 pt of content. It was 44 with
/// the city 1 pt under it until 2026-11-30 (Abu: "vertical padding between city and the circle").
@available(iOS 16.0, *)
struct PrayerRingLockView: View {
    var entry: PrayersProvider.Entry

    var body: some View {
        if let current = entry.currentPrayer, let next = entry.nextPrayer, current.time < next.time {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    PrayerWindowRing(current: current, next: next, entryDate: entry.date,
                                     diameter: 40, clock: next.time)

                    VStack(alignment: .leading, spacing: -1) {
                        Text(next.shortDisplayName.localizedDisplay)
                            .font(.headline)
                            // For a name the column cannot hold whole (a traveler's "Maghrib/Isha",
                            // a long translation); every single prayer's name fits at full size.
                            .minimumScaleFactor(0.7)

                        PrayerRingTimer(entry: entry, next: next)
                            .font(.subheadline.weight(.medium).monospacedDigit())
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                // At its own height whatever the stack offers. A VStack first offers each child an
                // equal share (half the widget here), and under that offer the name, the one line
                // allowed to shrink, was set at its floor although the row then took its 44 pt.
                .fixedSize(horizontal: false, vertical: true)

                // The location arrow before the city, as on every other widget that names one
                // (Abu, 2026-12-08: "for prayer ring use the location sf sumbol").
                if !entry.currentCity.isEmpty {
                    HStack(spacing: 3) {
                        Image(systemName: "location.fill")
                            .font(.system(size: 9))
                            .accessibilityHidden(true)
                        WidgetCityText(city: entry.currentCity)
                    }
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        } else {
            Text("Open app to get prayer times")
                .font(.caption)
        }
    }
}

/// The time left until the next prayer, ticking down live and stopping at zero (a `.timer` style
/// counts back UP once its date passes, until the timeline's next entry lands).
@available(iOS 16.0, *)
struct PrayerRingTimer: View {
    let entry: PrayersProvider.Entry
    let next: Prayer

    var body: some View {
        Text(timerInterval: min(entry.date, next.time)...next.time, countsDown: true)
    }
}

/// `PrayerRingTimer` in a slot exactly as wide as the countdown reads at this entry's start, for a
/// countdown that hugs its own width beside something that takes the rest of the row (a bar).
///
/// NEVER fix a live timer text's own width in a widget (`.fixedSize()`, or `horizontal: true`). On
/// iOS 27 its ideal width is not a number once the system's widget renderer lays the row out, and when
/// that reaches a live `ProgressView(timerInterval:)` bar in the same stack SwiftUI stops the renderer
/// ("view origin is invalid: (nan, 3.0)"). That one process draws every app's widgets, so all of them,
/// lock screen and home screen, blank and come back again and again (4.6.8 to 4.6.9; found 2026-12-19
/// from 82 `WidgetRenderer_Default` crash reports on Abu's phone). Fixing only its height is safe.
/// The width comes from still text instead: the same time left written out once, hidden, with the live
/// countdown drawn over it.
@available(iOS 16.0, *)
struct PrayerRingTimerSlot: View {
    let entry: PrayersProvider.Entry
    let next: Prayer

    @Environment(\.locale) private var locale

    var body: some View {
        Text(widest)
            .fixedSize()
            .hidden()
            .accessibilityHidden(true)
            .overlay(alignment: .trailing) {
                PrayerRingTimer(entry: entry, next: next)
                    .multilineTextAlignment(.trailing)
            }
    }

    /// The countdown as it reads when this entry begins, which is its longest: it only loses digits
    /// from there ("1:59:12", then "59:59", then "9:59"), and it stays against the slot's far edge.
    private var widest: String {
        let left = max(next.time.timeIntervalSince(entry.date), 0)
        return Duration.seconds(left).formatted(
            .time(pattern: left >= 3600 ? .hourMinuteSecond : .minuteSecond).locale(locale))
    }
}

@available(iOS 16.0, *)
struct PrayerRingLockWidget: Widget {
    let kind: String = AdhanWidgetKind.PrayerRingLockWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            PrayerRingLockView(entry: entry)
                .widgetContainerBackground(accessory: true)
        }
        .supportedFamilies([.accessoryRectangular])
        .configurationDisplayName("Prayer Ring")
        .description("A ring that fills as the next prayer comes, with its time, countdown and your city")
    }
}

/// Home screen, small: the same ring and lines, stacked. The ring sits top-leading in the accent, the
/// next prayer with its time and its countdown hold the bottom, and the city (with the weather when
/// it is on) closes.
@available(iOS 16.0, *)
struct PrayerRingSmallView: View {
    var entry: PrayersProvider.Entry
    /// true = rendered inside the sky-gradient twin: everything recolors to white.
    var skyStyle: Bool = false

    var body: some View {
        if let current = entry.currentPrayer, let next = entry.nextPrayer, current.time < next.time {
            VStack(alignment: .leading, spacing: 0) {
                PrayerWindowRing(current: current, next: next, entryDate: entry.date,
                                 tint: skyStyle ? .white : entry.accentColor.color,
                                 symbolFont: .system(size: 18, weight: .semibold), diameter: 56)
                    .foregroundColor(skyStyle ? .white : entry.accentColor.color)

                Spacer(minLength: 4)

                PrayerRingNameLine(next: next, timeColor: skyStyle ? .white.opacity(0.75) : .secondary)
                    .foregroundColor(skyStyle ? .white : entry.accentColor.color)

                PrayerRingTimer(entry: entry, next: next)
                    .font(.title.bold().monospacedDigit())
                    .foregroundColor(skyStyle ? .white : .primary)

                WidgetCityWeatherLine(city: entry.currentCity, weather: entry.weather)
                    .font(.caption)
                    .foregroundColor(skyStyle ? .white.opacity(0.75) : .secondary)
                    .padding(.top, 1)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        } else {
            PrayerWidgetEmptyState(tint: entry.accentColor.color, skyStyle: skyStyle)
        }
    }
}

@available(iOS 16.0, *)
struct PrayerRingWidget: Widget {
    let kind: String = AdhanWidgetKind.PrayerRingWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            PrayerRingSmallView(entry: entry)
                .widgetContainerBackground(legacyPadding: true)
        }
        .supportedFamilies([.systemSmall])
        .configurationDisplayName("Prayer Ring")
        .description("A ring that fills as the next prayer comes, with its time, countdown and your city")
    }
}

/// The Prayer Ring widget, unchanged, over the current prayer's sky gradient.
@available(iOS 16.0, *)
struct PrayerRingSkyWidget: Widget {
    let kind: String = AdhanWidgetKind.PrayerRingSkyWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            PrayerRingSmallView(entry: entry, skyStyle: true)
                .modifier(PrayerSkyChrome(entry: entry))
        }
        .supportedFamilies([.systemSmall])
        .configurationDisplayName("Prayer Ring Sky")
        .description("The Prayer Ring over the current prayer's sky gradient")
    }
}

// MARK: - Home screen: small prayer list

/// Every prayer of the day as compact rows in a small widget - the whole schedule at a glance where
/// only the grid layouts existed before, and those start at medium.
struct PrayerListSmallView: View {
    var entry: PrayersProvider.Entry
    /// true = rendered inside the sky-gradient twin: white tiers replace accent/secondary/primary.
    var skyStyle: Bool = false

    var body: some View {
        if entry.prayers.isEmpty {
            PrayerWidgetEmptyState(tint: entry.accentColor.color, skyStyle: skyStyle)
        } else {
            // Rows spread across the whole tile instead of clustering in a fixed-spacing stack in
            // the middle of it - the same fill the other small widgets already do, so a page mixing
            // them doesn't show one tile's content sitting visibly higher than its neighbour's.
            // ONLY for the full six-row list: traveling mode's combined 4 rows spread across a whole
            // small tile read as rows adrift in empty space (user rule), so a short list keeps a
            // fixed-spacing stack centered in the tile instead.
            //
            // The rows shrink as one (`WidgetShrinkTogether`), so "Maghrib 5:45 PM" is never set smaller
            // than "Asr 3:45 PM" above it; tried against the whole tile, its height included.
            let spread = entry.prayers.count >= 5
            WidgetShrinkTogether(in: [.horizontal, .vertical]) { lastGuard in
                if PrayerStackedRow.suits(entry.prayers) {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(entry.prayers) { PrayerStackedRow(prayer: $0, color: tier($0), lastGuard: lastGuard) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    VStack(spacing: spread ? 0 : 5) {
                        ForEach(Array(entry.prayers.enumerated()), id: \.element.id) { index, prayer in
                            if spread, index > 0 { Spacer(minLength: 2) }
                            listRow(prayer, lastGuard: lastGuard)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func tier(_ prayer: Prayer) -> Color {
        prayerTierColor(for: prayer, in: entry.prayers, entry: entry, skyStyle: skyStyle)
    }

    private func listRow(_ prayer: Prayer, lastGuard: Bool) -> some View {
        HStack {
            Image(systemName: prayer.image)
                .font(.caption2)
                .frame(width: 12, alignment: .center)

            Text(prayer.shortDisplayName.localizedDisplay)
                .font(.caption.weight(.semibold))

            Spacer(minLength: 4)

            Text(ClockFormat.string(prayer.time))
                .font(.caption.monospacedDigit())
        }
        .foregroundColor(tier(prayer))
        .lineLimit(1)
        .minimumScaleFactor(lastGuard ? 0.5 : 1)
    }
}

struct PrayerListSmallWidget: Widget {
    let kind: String = AdhanWidgetKind.PrayerListSmallWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            PrayerListSmallView(entry: entry)
                .widgetContainerBackground(legacyPadding: true)
        }
        .supportedFamilies([.systemSmall])
        .configurationDisplayName("Prayer List")
        .description("All of today's prayer times as a compact list")
    }
}

/// The Prayer List widget, unchanged, over the current prayer's sky gradient.
struct PrayerListSmallSkyWidget: Widget {
    let kind: String = AdhanWidgetKind.PrayerListSmallSkyWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            PrayerListSmallView(entry: entry, skyStyle: true)
                .modifier(PrayerSkyChrome(entry: entry))
        }
        .supportedFamilies([.systemSmall])
        .configurationDisplayName("Prayer List Sky")
        .description("All of today's prayer times, as a compact list over the current prayer's sky gradient")
    }
}

// MARK: - Home screen: next prayer board

/// A medium split: the CURRENT prayer with its live countdown, what's next, the date and city, the
/// day's arc and the window's progress on the left; the full day's list on the right with the current
/// prayer accented.
struct NextPrayerBoardView: View {
    var entry: PrayersProvider.Entry
    /// true = rendered inside the sky-gradient twin: white tiers replace accent/secondary/primary.
    var skyStyle: Bool = false

    var body: some View {
        if let current = entry.currentPrayer, let next = entry.nextPrayer {
            // `.top`, not `.center`: the left column is greedy (the solar arc takes every spare
            // point) while the right one is only as tall as six caption rows. Centering the short
            // column against the tall one is what left the list floating in the middle of a
            // full-height divider, with dead space above Fajr and below Isha.
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    // The prayer and its countdown on ONE line (the "CURRENT" label above them and the
                    // title-sized timer beneath are gone): the two lines that freed hold the date and
                    // the city, which this layout had no room for (user request, 2026-09-05).
                    //
                    // A traveler's combined prayer ("Maghrib/Isha") is too long for this half-width
                    // column beside its symbol and the countdown: it was set at half size and still
                    // cut ("Maghrib/Is..."). It drops the symbol, as the lock screen widgets do for a
                    // combined name, and steps down one size; the name takes its width first.
                    let combined = current.nameTransliteration.contains("/")
                    HStack(spacing: 5) {
                        if !combined {
                            Image(systemName: current.image)
                                .font(.subheadline)
                        }

                        Text(current.shortDisplayName.localizedDisplay)
                            .font(combined ? .subheadline.weight(.semibold) : .headline)
                            .layoutPriority(1)

                        Spacer(minLength: 4)

                        Text(next.time, style: .timer)
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundColor(skyStyle ? .white : .primary)
                            .multilineTextAlignment(.trailing)
                    }
                    .foregroundColor(skyStyle ? .white : (current.nameTransliteration == "Shurooq" ? .primary : entry.accentColor.color))

                    Text("Next: \(next.shortDisplayName.localizedDisplay) \(Text(ClockFormat.string(next.time)))")
                        .font(.caption)
                        .foregroundColor(skyStyle ? .white.opacity(0.75) : .secondary)

                    PrayerWidgetContextRow(entry: entry, skyStyle: skyStyle, stacked: true)

                    // The day's solar arc fills what used to be dead space between the countdown
                    // and the progress bar - nothing below moved, the flexible gap just draws now.
                    // Lowest priority, so it takes only what the lines above leave. At equal priority the stack
                    // split the spare height between the arc and the date-and-city pair, and with the weather on
                    // (a fixed-size chip, so the city line cannot give) the date shrank to its 0.6 floor (2026-10-28).
                    SolarArcGraph(entry: entry, skyStyle: skyStyle, compact: true)
                        .frame(minHeight: 20, maxHeight: .infinity)
                        .padding(.vertical, 1)
                        .layoutPriority(-1)

                    PrayerIntervalProgressBar(
                        current: current,
                        next: next,
                        entryDate: entry.date,
                        tint: skyStyle ? .white : entry.accentColor.color
                    )
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

                Divider()
                    .background(skyStyle ? Color.white.opacity(0.7) : entry.accentColor.color)

                // Flexible gaps rather than a fixed 3pt stack: the rows spread to span exactly the
                // height the left column occupies, so Fajr lines up with CURRENT and Isha with the
                // progress bar. Full six-row lists only - traveling mode's combined 4 rows spread
                // over the same height read as rows adrift in empty space (user rule), so a short
                // list keeps a fixed-spacing stack instead.
                //
                // The rows shrink as one (`WidgetShrinkTogether`), never a long name on its own; only
                // past two sizes smaller do they fall back to the 0.5 floor the whole board carries.
                let spread = entry.prayers.count >= 5
                WidgetShrinkTogether(in: [.horizontal, .vertical]) { lastGuard in
                    if PrayerStackedRow.suits(entry.prayers) {
                        VStack(alignment: .leading, spacing: 5) {
                            ForEach(entry.prayers) { prayer in
                                PrayerStackedRow(prayer: prayer,
                                                 color: prayerTierColor(for: prayer, in: entry.prayers, entry: entry, skyStyle: skyStyle),
                                                 lastGuard: lastGuard)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        VStack(spacing: spread ? 0 : 4) {
                            ForEach(Array(entry.prayers.enumerated()), id: \.element.id) { index, prayer in
                                if spread, index > 0 { Spacer(minLength: 2) }
                                listRow(prayer)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
        } else {
            PrayerWidgetEmptyState(tint: entry.accentColor.color, skyStyle: skyStyle)
        }
    }

    private func listRow(_ prayer: Prayer) -> some View {
        HStack {
            Image(systemName: prayer.image)
                .font(.caption2)
                .frame(width: 12, alignment: .center)

            Text(prayer.shortDisplayName.localizedDisplay)
                .font(.caption2.weight(.semibold))

            Spacer(minLength: 4)

            Text(ClockFormat.string(prayer.time))
                .font(.caption2.monospacedDigit())
        }
        .foregroundColor(prayerTierColor(for: prayer, in: entry.prayers, entry: entry, skyStyle: skyStyle))
    }
}

struct NextPrayerBoardWidget: Widget {
    let kind: String = AdhanWidgetKind.NextPrayerBoardWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            NextPrayerBoardView(entry: entry)
                .widgetContainerBackground(legacyPadding: true)
        }
        .supportedFamilies([.systemMedium])
        .configurationDisplayName("Current Prayer")
        .description("The current prayer with a live countdown beside the full day's times")
    }
}

/// The Current Prayer widget, unchanged, over the current prayer's sky gradient.
struct NextPrayerBoardSkyWidget: Widget {
    let kind: String = AdhanWidgetKind.NextPrayerBoardSkyWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            NextPrayerBoardView(entry: entry, skyStyle: true)
                .modifier(PrayerSkyChrome(entry: entry))
        }
        .supportedFamilies([.systemMedium])
        .configurationDisplayName("Current Prayer Sky")
        .description("The current prayer beside the full day's times, over the current prayer's sky gradient")
    }
}
