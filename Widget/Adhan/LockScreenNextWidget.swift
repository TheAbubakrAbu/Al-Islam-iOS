import SwiftUI
import WidgetKit

/// The prayer's symbol, its name, the time it came in, one over the other. The name has the middle of the
/// circle, its widest line, to itself: beside the symbol it was cut to "Shuro…" (Abu, 2026-12-23).
struct LockScreen1EntryView: View {
    var entry: PrayersProvider.Entry

    var body: some View {
        Group {
            if entry.prayers.isEmpty {
                Text("Open app to get prayer times")
                    .font(.caption)
            } else if let currentPrayer = entry.currentPrayer {
                // A traveler's two prayers take a line each, and the symbol's place with it.
                let isPair = currentPrayer.nameTransliteration.contains("/")
                VStack(spacing: 1) {
                    if !isPair {
                        Image(systemName: currentPrayer.image)
                            .font(.system(size: 13, weight: .medium))
                            .accessibilityHidden(true)
                    }

                    Text(isPair ? currentPrayer.shortDisplayName.replacingOccurrences(of: "/", with: "\n")
                                : currentPrayer.shortDisplayName)
                        .font(.system(size: isPair ? 14 : 16, weight: .semibold))
                        .lineLimit(isPair ? 2 : 1)
                        .padding(.horizontal, 3)

                    Text(ClockFormat.string(currentPrayer.time))
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(1)
                        .padding(.horizontal, 8)
                }
            }
        }
        .minimumScaleFactor(0.5)
        .multilineTextAlignment(.center)
    }
}

struct LockScreen1Widget: Widget {
    let kind: String = AdhanWidgetKind.LockScreen1Widget.rawValue

    var body: some WidgetConfiguration {
        #if os(iOS)
        if #available(iOS 16, *) {
            return StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
                LockScreen1EntryView(entry: entry)
                    .widgetContainerBackground(accessory: true)
            }
            .supportedFamilies([.accessoryCircular])
            .configurationDisplayName("Current Prayer Time")
            .description("Shows the current prayer and when it started")
        } else {
            return StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
                LockScreen1EntryView(entry: entry)
            }
            .supportedFamilies([.systemSmall])
            .configurationDisplayName("Current Prayer Time")
            .description("Shows the current prayer and when it started")
        }
        #endif
    }
}
