import SwiftUI
import WidgetKit

struct LockScreen4EntryView: View {
    var entry: PrayersProvider.Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if entry.prayers.isEmpty {
                Text("Open app to get prayer times")
            } else {
                // The remainder of the split its "first" twin takes, so between them the two widgets
                // show every prayer exactly once - see the note there.
                let prayers = Array(entry.prayers.dropFirst((entry.prayers.count + 1) / 2))

                // The rows shrink as one (`WidgetShrinkTogether`), never "Maghrib" on its own.
                WidgetShrinkTogether(in: [.horizontal, .vertical]) { lastGuard in
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(prayers) { prayerRow($0, lastGuard: lastGuard) }
                    }
                }
            }
        }
        .font(.caption)
        .multilineTextAlignment(.leading)
        .lineLimit(1)
    }

    private func prayerRow(_ prayer: Prayer, lastGuard: Bool) -> some View {
        HStack {
            Image(systemName: prayer.image)
                .font(.caption)
                .frame(width: 10, alignment: .center)

            Text(prayer.shortDisplayName.localizedDisplay)
                .fontWeight(.bold)
                .lineLimit(1)
                .minimumScaleFactor(lastGuard ? 0.5 : 1)

            Spacer()

            Text(ClockFormat.string(prayer.time))
                .monospacedDigit()
                .fontWeight(.bold)
        }
        .foregroundColor((entry.currentPrayer?.nameTransliteration ?? "") == prayer.nameTransliteration ? .primary : .secondary)
    }
}

struct LockScreen4Widget: Widget {
    let kind: String = AdhanWidgetKind.LockScreen4Widget.rawValue

    var body: some WidgetConfiguration {
        #if os(iOS)
        if #available(iOS 16, *) {
            return StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
                LockScreen4EntryView(entry: entry)
                    .widgetContainerBackground(accessory: true)
            }
            .supportedFamilies([.accessoryRectangular])
            .configurationDisplayName("Last 3 Prayer Times")
            .description("Shows the last three prayer times of the day")
        } else {
            return StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
                LockScreen4EntryView(entry: entry)
            }
            .supportedFamilies([.systemSmall])
            .configurationDisplayName("Last 3 Prayer Times")
            .description("Shows the last three prayer times of the day")
        }
        #endif
    }
}
