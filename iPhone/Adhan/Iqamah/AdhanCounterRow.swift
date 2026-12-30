#if os(iOS)
import SwiftUI

/// Publishes when a count runs out: the prayer has not changed, so nothing else would tell the section.
private final class AdhanCounterClock: ObservableObject {
    static let shared = AdhanCounterClock()
}

/// The counter after the adhan (App Store suggestion, 2026-12-29), a row of its own under the countdown: the time
/// left until the mosque's iqamah, or how long ago the adhan was. Nothing to count, no row.
struct AdhanCounterSection: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var live = LiveState.shared
    @ObservedObject private var clock = AdhanCounterClock.shared

    /// Opens the Iqamah page.
    let open: () -> Void

    var body: some View {
        if let counter = Self.current(live: live, settings: settings) {
            Section {
                AdhanCounterRow(counter: counter, open: open)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
        }
    }

    static func current(live: LiveState, settings: Settings) -> AdhanCounter? {
        #if DEBUG
        // "-adhanCounterDemo iqamah|adhan": the row as it stands four minutes after an Asr adhan, for pictures.
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-adhanCounterDemo"), args.indices.contains(i + 1),
           let style = AdhanCounterStyle(rawValue: args[i + 1]) {
            let adhan = AdhanCounterRow.demoStart
            return AdhanCounter(prayer: "Asr", displayName: "Asr".prayerDisplay, adhan: adhan,
                                iqamah: adhan.addingTimeInterval(15 * 60), style: style)
        }
        #endif
        return AdhanCounter.at(Date(), current: live.currentPrayer, next: live.nextPrayer,
                               times: settings.iqamahTimesInForce, style: settings.adhanCounterStyle)
    }
}

/// The event row's shape (`IslamicEventBanner`), with the running time where that one has its day.
struct AdhanCounterRow: View {
    #if DEBUG
    static let demoStart = Date().addingTimeInterval(-4 * 60)
    #endif
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let counter: AdhanCounter
    let open: () -> Void

    private static let secondaryInk = Color.primary.opacity(0.7)

    private var countsDown: Bool { counter.style == .iqamah }

    private var title: String {
        countsDown ? String(localized: "\(counter.displayName) Iqamah") : String(localized: "Since the \(counter.displayName) Adhan")
    }

    private var subtitle: String {
        let time = settings.formatDate(countsDown ? counter.ends : counter.adhan)
        guard !countsDown, let iqamah = counter.iqamah else { return String(localized: "At \(time)") }
        return String(localized: "At \(time), iqamah \(settings.formatDate(iqamah))")
    }

    var body: some View {
        let accent = settings.accentColor.color
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)

        Button {
            settings.hapticFeedback()
            open()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: countsDown ? "person.3.fill" : "timer")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(accent.opacity(0.16)))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(Self.secondaryInk)
                    // At the accessibility sizes the time stands under the words, whole.
                    if dynamicTypeSize.isAccessibilitySize { time }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 8)

                if !dynamicTypeSize.isAccessibilitySize { time }

                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(Self.secondaryInk)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(shape)
            .contentSurface(rectangle: true, useColor: 0.15, flat: true)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the iqamah settings")
        .task(id: counter) {
            let left = counter.ends.timeIntervalSinceNow
            if left > 0 { try? await Task.sleep(nanoseconds: UInt64((left + 0.2) * 1_000_000_000)) }
            guard !Task.isCancelled else { return }
            AdhanCounterClock.shared.objectWillChange.send()
        }
    }

    /// Down to the iqamah or up from the adhan: one range each, which stops at its end instead of turning round.
    private var time: some View {
        Group {
            if countsDown {
                Text(timerInterval: min(counter.adhan, counter.ends)...counter.ends, countsDown: true)
            } else {
                Text(timerInterval: counter.adhan...counter.ends, countsDown: false)
            }
        }
        .font(.title3.weight(.bold).monospacedDigit())
        .foregroundColor(.primary)
        .lineLimit(1)
        .fixedSize()
    }
}
#endif
