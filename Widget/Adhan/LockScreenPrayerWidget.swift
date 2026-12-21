import SwiftUI
import WidgetKit

/// Current & Next Prayer (lock screen, rectangular): the prayer it is now and the one that comes next as
/// two rows of the day's list (the First 3 and Last 3 widgets' rows), the current one bright and the next
/// one dimmed, each with its clock time, then the bar across the current prayer's window with the time
/// left at its end.
///
/// Abu chose this shape on 2026-12-09 ("do what u think is best", option D of five shown side by side)
/// over the older four lines (name and count-up timer, "Next: X at T", the bar, the city). Every row holds
/// ONE size: a set of rows that cannot hold its words at the first size drops to the next as a whole
/// (`ViewThatFits`), so no word is set smaller than its neighbour (lock-widget-sizes, 2026-12-08). The
/// city went to the Prayer Ring, which keeps it; here it was the fifth line squeezing the other four.
struct LockScreen2EntryView: View {
    var entry: PrayersProvider.Entry

    var body: some View {
        if entry.prayers.isEmpty {
            Text("Open app to get prayer times")
                .font(.caption)
        } else if let current = entry.currentPrayer, let next = entry.nextPrayer {
            VStack(alignment: .leading, spacing: 3) {
                // AM and PM go before the size drops below 13: a traveler's "Maghrib/Isha" in a long
                // language is the widest pair, and the last step lets its name truncate rather than
                // run off the widget's edge.
                ViewThatFits(in: .horizontal) {
                    rows(current, next, size: 15, clock: Self.clock)
                    rows(current, next, size: 13, clock: Self.clock)
                    rows(current, next, size: 13, clock: Self.bareClock)
                    rows(current, next, size: 12, clock: Self.bareClock, truncates: true)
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

    private static let clock = Date.FormatStyle(date: .omitted, time: .shortened)
    private static let bareClock = Date.FormatStyle.dateTime.hour(.defaultDigits(amPM: .omitted)).minute()

    private func rows(_ current: Prayer, _ next: Prayer, size: CGFloat, clock: Date.FormatStyle,
                      truncates: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            row(current, size: size, weight: .bold, clock: clock, truncates: truncates)
            row(next, size: size, weight: .medium, clock: clock, truncates: truncates)
                .opacity(0.65)
        }
    }

    private func row(_ prayer: Prayer, size: CGFloat, weight: Font.Weight, clock: Date.FormatStyle,
                     truncates: Bool) -> some View {
        HStack(spacing: 5) {
            // A traveler's combined row ("Dhuhr/Asr") has no one symbol, as on every lock widget.
            if !prayer.nameTransliteration.contains("/") {
                Image(systemName: prayer.image)
                    .font(.system(size: size - 2, weight: .semibold))
                    .frame(width: size + 2)
                    .accessibilityHidden(true)
            }
            Text(prayer.displayName.localizedDisplay)
                .fixedSize(horizontal: !truncates, vertical: false)
            Spacer(minLength: 6)
            Text(prayer.time, format: clock)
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
            .description("The current prayer and the next one, with their times and the time left")
        } else {
            return StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
                LockScreen2EntryView(entry: entry)
            }
            .supportedFamilies([.systemSmall])
            .configurationDisplayName("Current & Next Prayer")
            .description("The current prayer and the next one, with their times and the time left")
        }
        #endif
    }
}
