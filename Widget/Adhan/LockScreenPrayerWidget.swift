import SwiftUI
import WidgetKit

/// Current & Next Prayer (lock screen, rectangular): the prayer it is now with the time left beside it, what
/// comes next, the bar across the current prayer's window, and the city.
///
/// The layout people had before 2026-12-10, back on its own kind on 2026-12-22 so a widget already on a Lock
/// Screen is this one again (Abu: "bring back the old one"). The two-row layout that stood in for it since is
/// a widget of its own, `CurrentNextTimesWidget`.
struct LockScreen2EntryView: View {
    var entry: PrayersProvider.Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            if entry.prayers.isEmpty {
                Text("Open app to get prayer times")
                    .font(.caption)
            } else if let currentPrayer = entry.currentPrayer, let nextPrayer = entry.nextPrayer {
                HStack {
                    if !currentPrayer.nameTransliteration.contains("/") {
                        Image(systemName: currentPrayer.image)
                            .font(.caption)
                            .padding(.trailing, -4)
                            .accessibilityHidden(true)
                    }

                    Text(currentPrayer.shortDisplayName.localizedDisplay)
                        .font(.headline)

                    // Free to shrink and never `fixedSize`: a live countdown whose width is fixed kills the
                    // system's widget renderer (see `PrayerRingTimerSlot`).
                    Text("\(nextPrayer.time, style: .timer)")
                        .foregroundColor(.secondary)
                        .font(.footnote.monospacedDigit())
                }

                Text("Next: \(nextPrayer.shortDisplayName.localizedDisplay) at \(ClockFormat.string(nextPrayer.time))")
                    .font(.caption)

                // How far through the current prayer's window we are, filling live from its start to
                // the next prayer's time.
                PrayerIntervalProgressBar(current: currentPrayer, next: nextPrayer, entryDate: entry.date, tint: .primary)

                // The city is context, not the message: a size under caption2 and dimmed, so the
                // lines above get the height (Abu, 2026-10-18: "make the city a little smaller so
                // that everything else can be bigger").
                HStack {
                    Image(systemName: "location.fill")
                        .padding(.trailing, -4)
                        .accessibilityHidden(true)

                    WidgetCityText(city: entry.currentCity)
                }
                .font(.system(size: 10))
                .foregroundColor(.secondary)
            }
        }
        .multilineTextAlignment(.leading)
        .lineLimit(1)
        .minimumScaleFactor(0.5)
    }
}

/// Current & Next Times (lock screen, rectangular): the prayer it is now and the one that comes next as
/// two rows of the day's list (the First 3 and Last 3 widgets' rows), the current one bright and the next
/// one dimmed, each with its clock time, then the bar across the current prayer's window with the time
/// left at its end.
/// A widget of its own since 2026-12-22 (Abu: "keep it but make it a new widget").
///
/// Abu chose this shape on 2026-12-09 ("do what u think is best", option D of five shown side by side)
/// beside the four lines of Current & Next Prayer above. Every row holds
/// ONE size: a set of rows that cannot hold its words at the first size drops to the next as a whole
/// (`ViewThatFits`), so no word is set smaller than its neighbour (lock-widget-sizes, 2026-12-08). The
/// city went to the Prayer Ring, which keeps it; here it was the fifth line squeezing the other four.
struct CurrentNextTimesEntryView: View {
    var entry: PrayersProvider.Entry

    var body: some View {
        if entry.prayers.isEmpty {
            Text("Open app to get prayer times")
                .font(.caption)
        } else if let current = entry.currentPrayer, let next = entry.nextPrayer {
            let whole = { (time: Date) in ClockFormat.string(time) }, bare = { (time: Date) in ClockFormat.parts(time).digits }
            VStack(alignment: .leading, spacing: 3) {
                // AM and PM go before the size drops below 13: a traveler's "Maghrib/Isha" in a long
                // language is the widest pair, and the last step lets its name truncate rather than
                // run off the widget's edge.
                ViewThatFits(in: .horizontal) {
                    rows(current, next, size: 15, clock: whole)
                    rows(current, next, size: 13, clock: whole)
                    rows(current, next, size: 13, clock: bare)
                    rows(current, next, size: 12, clock: bare, truncates: true)
                }

                HStack(spacing: 6) {
                    // How far through the current prayer's window we are, filling live from its start
                    // to the next prayer's time, and the time left counting down to zero.
                    PrayerIntervalProgressBar(current: current, next: next, entryDate: entry.date, tint: .primary)
                    // In a slot measured from still text: a live countdown must never have its own
                    // width fixed in a widget (see `PrayerRingTimerSlot`).
                    PrayerRingTimerSlot(entry: entry, next: next)
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                }
                .padding(.top, 1)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    private func rows(_ current: Prayer, _ next: Prayer, size: CGFloat, clock: (Date) -> String,
                      truncates: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            row(current, size: size, weight: .bold, clock: clock, truncates: truncates)
            row(next, size: size, weight: .medium, clock: clock, truncates: truncates)
                .opacity(0.65)
        }
    }

    private func row(_ prayer: Prayer, size: CGFloat, weight: Font.Weight, clock: (Date) -> String,
                     truncates: Bool) -> some View {
        HStack(spacing: 5) {
            // A traveler's combined row ("Dhuhr/Asr") has no one symbol, as on every lock widget.
            if !prayer.nameTransliteration.contains("/") {
                Image(systemName: prayer.image)
                    .font(.system(size: size - 2, weight: .semibold))
                    .frame(width: size + 2)
                    .accessibilityHidden(true)
            }
            Text(prayer.shortDisplayName.localizedDisplay)
                .fixedSize(horizontal: !truncates, vertical: false)
            Spacer(minLength: 6)
            Text(clock(prayer.time))
                .monospacedDigit()
                .fixedSize()
        }
        .font(.system(size: size, weight: weight))
    }
}

struct LockScreen2Widget: Widget {
    let kind: String = AdhanWidgetKind.LockScreen2Widget.rawValue

    var body: some WidgetConfiguration {
        #if os(iOS)
        if #available(iOS 16, *) {
            return StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
                LockScreen2EntryView(entry: entry)
                    .widgetContainerBackground(accessory: true)
            }
            .supportedFamilies([.accessoryRectangular])
            .configurationDisplayName("Current & Next Prayer")
            .description("The current prayer with its progress, what comes next, and your city")
        } else {
            return StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
                LockScreen2EntryView(entry: entry)
            }
            .supportedFamilies([.systemSmall])
            .configurationDisplayName("Current & Next Prayer")
            .description("The current prayer with its progress, what comes next, and your city")
        }
        #endif
    }
}

struct CurrentNextTimesWidget: Widget {
    let kind: String = AdhanWidgetKind.CurrentNextTimesWidget.rawValue

    var body: some WidgetConfiguration {
        #if os(iOS)
        if #available(iOS 16, *) {
            return StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
                CurrentNextTimesEntryView(entry: entry)
                    .widgetContainerBackground(accessory: true)
            }
            .supportedFamilies([.accessoryRectangular])
            .configurationDisplayName("Current & Next Times")
            .description("The current prayer and the next one, with their times and the time left")
        } else {
            return StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
                CurrentNextTimesEntryView(entry: entry)
            }
            .supportedFamilies([.systemSmall])
            .configurationDisplayName("Current & Next Times")
            .description("The current prayer and the next one, with their times and the time left")
        }
        #endif
    }
}
