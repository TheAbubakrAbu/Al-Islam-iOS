import SwiftUI
import WidgetKit

/// Whether this render can wear the sky gradient.
///
/// A watch FACE flattens every complication into the face's own tint (`.accented` / `.vibrant`), so a
/// colored background there is either dropped or smeared into one tone - the families that only live on
/// the face (inline, corner) never see it at all. The Smart Stack renders `.fullColor`, and that is the
/// surface that reads as a black card today, so the gradient is drawn exactly there and the face keeps
/// the clear container it always had.
func complicationSkyStyle(_ mode: WidgetRenderingMode) -> Bool {
    guard #available(watchOS 10.0, *) else { return false }
    return mode == .fullColor
}

/// The home-screen widgets' sky treatment, on the watch: the current prayer's two-stop gradient (the
/// user's own palette included - it rides over from the phone via `watchSyncedAppStorageKeys`) under the
/// same bottom-weighted scrim, so white complication text stays legible against a bright midday sky.
/// Mirrors `PrayerSkyBackground` in the Widget target, which the complication can't import.
struct ComplicationSkyGradient: View {
    let entry: PrayersProvider.Entry

    var body: some View {
        LinearGradient(
            colors: entry.skyColors,
            startPoint: .top,
            endPoint: .bottom
        )
        // The same night stars the phone's sky widgets wear, from the same shared field, between the
        // gradient and the scrim - the mirror is only a mirror if the night looks like night here too.
        .overlay {
            Canvas { context, size in
                SkyStars.draw(in: &context,
                              size: size,
                              time: entry.date.timeIntervalSinceReferenceDate,
                              opacity: SkyStars.opacity(forPeriod: entry.skyPeriod))
            }
            .allowsHitTesting(false)
        }
        .overlay(
            LinearGradient(
                colors: [.black.opacity(0.10), .black.opacity(0.28)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }
}

/// watchOS 10 requires every widget to declare its background via `containerBackground(for:)` - without
/// it, complications built against the newer SDK render as an "adopt containerBackground" placeholder
/// instead of their content. Full-color renders take the sky gradient; everything else stays `.clear` so
/// the system applies its own vibrant treatment. This is also where the app-wide rounded design reaches
/// the complication tree (the watch app's root modifier can't reach a widget extension).
struct ComplicationChrome: ViewModifier {
    @Environment(\.widgetRenderingMode) private var renderingMode

    let entry: PrayersProvider.Entry

    func body(content: Content) -> some View {
        Group {
            if #available(watchOS 10.0, *) {
                if complicationSkyStyle(renderingMode) {
                    content
                        .containerBackground(for: .widget) { ComplicationSkyGradient(entry: entry) }
                        .shadow(color: .black.opacity(0.35), radius: 1.5, x: 0, y: 1)
                } else {
                    content.containerBackground(.clear, for: .widget)
                }
            } else {
                content
            }
        }
        .appFontDesign()
        // Never the system's gray shapes while it loads (see `widgetContainerBackground`).
        .unredacted()
    }
}

extension View {
    func complicationContainer(entry: PrayersProvider.Entry) -> some View {
        modifier(ComplicationChrome(entry: entry))
    }
}

extension PrayersEntry {
    /// How far the current prayer interval has elapsed, 0...1 - drives the corner capacity gauge. Mirrors
    /// `PrayerCountdown.progressValue()`, including the overnight-boundary wrap, but is evaluated at the
    /// entry's date (a gauge can't self-update, so like the battery gauge it steps at each timeline entry).
    var dayProgress: Double {
        guard var start = currentPrayer?.time, var end = nextPrayer?.time else { return 0 }
        let now = date
        if start > now { start.addTimeInterval(-86_400) }
        if end <= start { end.addTimeInterval(86_400) }
        let total = end.timeIntervalSince(start)
        guard total > 0 else { return 0 }
        let remaining = end.timeIntervalSince(now)
        return max(0, min(1, 1 - remaining / total))
    }
}

/// The single-slot families (inline, corner, circular) lead with the CURRENT prayer - the one you are
/// actually in - and express what's next through the countdown or the gauge. Only the rectangular has the
/// room to name both, so only it carries an explicit "Up Next" line.
struct PrayersEntryView: View {
    var entry: PrayersProvider.Entry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    /// Over the sky gradient everything goes white - accent-on-gradient is unreadable there, exactly as
    /// on the home-screen sky widgets.
    private var skyStyle: Bool { complicationSkyStyle(renderingMode) }

    func accent(for prayer: Prayer) -> Color {
        if skyStyle { return .white }
        return prayer.nameTransliteration == "Shurooq" ? .primary : entry.accentColor.color
    }

    private var secondaryColor: Color { skyStyle ? .white.opacity(0.75) : .secondary }

    var body: some View {
        switch family {
        case .accessoryInline:
            inline
        case .accessoryRectangular:
            rectangular
        case .accessoryCorner:
            corner
        default:
            circular
        }
    }

    @ViewBuilder
    var inline: some View {
        if let currentPrayer = entry.currentPrayer, let nextPrayer = entry.nextPrayer {
            Label {
                Text("\(currentPrayer.shortDisplayName.localizedDisplay) \(nextPrayer.time, style: .timer)")
            } icon: {
                Image(systemName: currentPrayer.image)
            }
        } else {
            Label("Open app", systemImage: "moon.stars.fill")
        }
    }

    // Corner: the current prayer's icon at the tip, and a curved capacity Gauge along the bezel showing how
    // far its window has elapsed - the same "progressive" arc the battery complication uses.
    @ViewBuilder
    var corner: some View {
        if let currentPrayer = entry.currentPrayer {
            Image(systemName: currentPrayer.image)
                .font(.title3)
                .foregroundColor(accent(for: currentPrayer))
                // On tinted faces the icon joins the face's accent group instead of going flat gray.
                .widgetAccentable()
                .widgetLabel {
                    Gauge(value: entry.dayProgress) {
                        Text(currentPrayer.shortDisplayName.localizedDisplay)
                    }
                    .tint(accent(for: currentPrayer))
                }
        } else {
            Image(systemName: "moon.stars.fill")
                .foregroundColor(entry.accentColor.color)
                .widgetLabel { Text("Open app") }
        }
    }

    var circular: some View {
        ZStack {
            // The gradient IS the background in full color; the system's frosted disc only belongs on the
            // tinted watch face.
            if !skyStyle {
                AccessoryWidgetBackground()
            }

            if let currentPrayer = entry.currentPrayer {
                // The ring shows how far the current prayer's window has elapsed (stepped per timeline
                // entry, like the battery gauge), so the dial reads prayer + time + progress at a glance
                // instead of a flat icon on a disc.
                Gauge(value: entry.dayProgress) {
                    EmptyView()
                } currentValueLabel: {
                    VStack(spacing: 0) {
                        Image(systemName: currentPrayer.image)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(accent(for: currentPrayer))
                            .widgetAccentable()

                        Text(ClockFormat.string(currentPrayer.time))
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(accent(for: currentPrayer))
                    }
                }
                .gaugeStyle(.accessoryCircular)
                .tint(accent(for: currentPrayer))
            } else {
                Text("Open app")
                    .font(.caption2)
                    .foregroundColor(skyStyle ? .white : entry.accentColor.color)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            if entry.prayers.isEmpty {
                Text("Open app to get prayer times")
                    .font(.caption)
            } else if let currentPrayer = entry.currentPrayer, let nextPrayer = entry.nextPrayer {
                HStack {
                    if entry.prayers.count == 6 {
                        Image(systemName: currentPrayer.image)
                            .font(.body)
                            .padding(.trailing, -4)
                    }

                    Text(currentPrayer.shortDisplayName.localizedDisplay)
                        .font(.headline)

                    Text("\(nextPrayer.time, style: .timer)")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundColor(secondaryColor)
                }
                .foregroundColor(accent(for: currentPrayer))
                .widgetAccentable()

                Text("Next: \(nextPrayer.shortDisplayName.localizedDisplay) at \(Text(ClockFormat.string(nextPrayer.time)))")
                    .font(.subheadline)

                HStack {
                    Image(systemName: "location.fill")
                        .font(.caption2)
                        .foregroundColor(skyStyle ? .white : entry.accentColor.color)
                        .padding(.trailing, -4)

                    Text(entry.currentCity)
                        .foregroundColor(secondaryColor)
                }
                .font(.caption)
            }
        }
        .multilineTextAlignment(.leading)
        .lineLimit(1)
        .minimumScaleFactor(0.5)
    }
}

struct Complication: Widget {
    let kind: String = "Complication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            PrayersEntryView(entry: entry)
                .complicationContainer(entry: entry)
        }
        .configurationDisplayName("Current Prayer")
        .description("The current prayer and when the next one begins.")
        .supportedFamilies([
            .accessoryInline,
            .accessoryCircular,
            .accessoryCorner,
            .accessoryRectangular
        ])
    }
}

// MARK: - Countdown complication

/// A complication focused purely on the live countdown through the CURRENT prayer's window. Uses WidgetKit's
/// self-updating `Text(_, style: .timer)` / `ProgressView(timerInterval:)`, so it ticks down on its own between
/// timeline refreshes (the shared `PrayersProvider` refreshes at the next prayer time, when the window rolls).
struct CountdownComplicationView: View {
    var entry: PrayersProvider.Entry
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    private var skyStyle: Bool { complicationSkyStyle(renderingMode) }

    private func accent(for prayer: Prayer) -> Color {
        if skyStyle { return .white }
        return prayer.nameTransliteration == "Shurooq" ? .primary : entry.accentColor.color
    }

    /// `currentPrayer.time ... nextPrayer.time` is always valid (current is the last prayer <= now, next is
    /// the first > now), but fall back to the entry date and clamp defensively so the gauge can never get an
    /// inverted range.
    private func interval(to next: Prayer) -> ClosedRange<Date> {
        let start = entry.currentPrayer?.time ?? entry.date
        return min(start, next.time)...next.time
    }

    var body: some View {
        if let current = entry.currentPrayer, let next = entry.nextPrayer {
            switch family {
            case .accessoryInline:
                Label {
                    Text("\(current.shortDisplayName.localizedDisplay) \(next.time, style: .timer)")
                } icon: {
                    Image(systemName: current.image)
                }
            case .accessoryCorner:
                Image(systemName: current.image)
                    .font(.title3)
                    .foregroundColor(accent(for: current))
                    .widgetAccentable()
                    .widgetLabel {
                        // A curved capacity Gauge (battery-style) that fills as the current prayer's window
                        // elapses, with the live countdown as its label.
                        Gauge(value: entry.dayProgress) {
                            Text(next.time, style: .timer)
                        }
                        .tint(accent(for: current))
                    }
            case .accessoryRectangular:
                rectangular(current: current, next: next)
            default:
                circular(current: current, next: next)
            }
        } else {
            switch family {
            case .accessoryCorner:
                Image(systemName: "moon.stars.fill")
                    .widgetLabel { Text("Open app") }
            case .accessoryInline:
                Label("Open app", systemImage: "moon.stars.fill")
            default:
                Text("Open app")
                    .font(.caption2)
                    .minimumScaleFactor(0.6)
            }
        }
    }

    private func circular(current: Prayer, next: Prayer) -> some View {
        // The ring itself is the live, second-by-second countdown. Inside it we show the current prayer's
        // logo and a `.relative` label (e.g. "3 hr") instead of a ticking `.timer` H:MM:SS, which was too
        // wide and overflowed the small circular face.
        ProgressView(timerInterval: interval(to: next), countsDown: true) {
            EmptyView()
        } currentValueLabel: {
            VStack(spacing: 0) {
                Image(systemName: current.image)
                    .font(.system(size: 12, weight: .medium))
                    .widgetAccentable()
                Text(next.time, style: .relative)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
            }
        }
        .progressViewStyle(.circular)
        .tint(accent(for: current))
    }

    /// Whether the current prayer's window is nearly over at this entry's date - the Pray-Watch cue
    /// the bar answers ("eventually turns red when there isn't much time left to pray"). 30 minutes,
    /// or half the window when the window itself is short (Maghrib→Isha), so short intervals aren't
    /// born mostly red. The provider pre-builds a timeline entry exactly at each warning instant
    /// (`PrayersProvider.lowTimeWarningWindow`), so the re-render that turns the bar red happens on
    /// time without a reload.
    private func isLowTime(current: Prayer, next: Prayer) -> Bool {
        var start = current.time
        if start > entry.date { start.addTimeInterval(-86_400) }
        let total = next.time.timeIntervalSince(start)
        guard total > 0 else { return false }
        return next.time.timeIntervalSince(entry.date) <= PrayersProvider.lowTimeWarningWindow(total)
    }

    private func rectangular(current: Prayer, next: Prayer) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Image(systemName: current.image)
                    .font(.subheadline)
                Text(current.shortDisplayName.localizedDisplay)
                    .font(.headline)
            }
            .foregroundColor(accent(for: current))
            .widgetAccentable()

            // Countdown and what it lands on share one baseline-aligned row so the three lines no longer
            // have the loose vertical gaps they used to.
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(next.time, style: .timer)
                    .font(.system(.title3, design: .rounded).bold())
                    .monospacedDigit()
                    .foregroundColor(accent(for: current))

                Text("\(next.shortDisplayName.localizedDisplay) \(Text(ClockFormat.string(next.time)))")
                    .font(.caption2)
                    .foregroundColor(skyStyle ? .white.opacity(0.75) : .secondary)
            }

            // The live bar under the countdown, emptying toward the adhan (a self-updating
            // `timerInterval` progress, like the ring on the circular family). Red once the window
            // is nearly over; the labels are suppressed - the countdown line above IS the label.
            ProgressView(timerInterval: interval(to: next), countsDown: true) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(.linear)
            .tint(isLowTime(current: current, next: next) ? .red : accent(for: current))
            .padding(.top, 3)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct CountdownComplication: Widget {
    let kind: String = "CountdownComplication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            CountdownComplicationView(entry: entry)
                .complicationContainer(entry: entry)
        }
        .configurationDisplayName("Prayer Countdown")
        .description("The current prayer with a live countdown through its window.")
        .supportedFamilies([
            .accessoryInline,
            .accessoryCircular,
            .accessoryCorner,
            .accessoryRectangular
        ])
    }
}

@main
struct AlIslamComplications: WidgetBundle {
    /// See `Widgets.init` on the phone.
    init() { AppLanguage.applyMarksChoice() }

    var body: some Widget {
        Complication()
        CountdownComplication()
    }
}
