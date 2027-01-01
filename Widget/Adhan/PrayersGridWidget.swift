import SwiftUI
import WidgetKit

struct Prayers2EntryView: View {
    @Environment(\.widgetFamily) var widgetFamily

    var entry: PrayersProvider.Entry
    /// true = this layout is rendered inside a sky-gradient widget: everything recolors to white tiers
    /// (accent-on-gradient was unreadable), past prayers dimmest, the current prayer brightest. Layout
    /// is untouched.
    var skyStyle: Bool = false

    private var accent: Color {
        skyStyle ? .white : entry.accentColor.color
    }


    var hijriDate: String {
        AdhanWidgetDateFormatting.hijriDate(for: entry, style: .medium)
    }

    var body: some View {
        VStack {
            if entry.prayers.isEmpty {
                PrayerWidgetEmptyState(tint: accent, skyStyle: skyStyle)
            } else {
                if let currentPrayer = entry.currentPrayer, let nextPrayer = entry.nextPrayer {
                    // Header and bar grouped at an explicit 6pt rather than left to the outer
                    // stack's default spacing plus two separate paddings.
                    VStack(spacing: 6) {
                        HStack {
                            Image(systemName: currentPrayer.image)
                                .foregroundColor(accent)

                            Text(currentPrayer.shortDisplayName.localizedDisplay)
                                .foregroundColor(accent)
                                .fontWeight(.bold)

                            Spacer()

                            HStack {
                                Spacer()

                                Text("Time left: \(nextPrayer.time, style: .timer)")
                                    .font(.subheadline.monospacedDigit())
                                    .frame(alignment: .trailing)
                                    .multilineTextAlignment(.trailing)
                                    .frame(maxWidth: .infinity, alignment: .trailing)
                            }
                        }
                        .font(.headline)

                        PrayerIntervalProgressBar(
                            current: currentPrayer,
                            next: nextPrayer,
                            entryDate: entry.date,
                            tint: accent
                        )
                    }
                    .padding(.top, 4)
                }
                
                Spacer()
                
                // The two columns' rows shrink as one (`WidgetShrinkTogether`), never "Maghrib" on its
                // own. The columns take equal halves, so each is measured with the widest row of EITHER.
                WidgetShrinkTogether { lastGuard in
                    if lastGuard {
                        splitColumns(lastGuard: true)
                    } else {
                        splitColumns(lastGuard: false)
                            .widgetMeasured(as: HStack {
                                widestRow
                                splitDivider
                                widestRow
                            })
                    }
                }
                .frame(maxHeight: .infinity)
                
                Spacer()
                
                HStack(spacing: 4) {
                    if !entry.currentCity.isEmpty {
                        Image(systemName: "location.fill")
                            .font(.caption2)
                            .foregroundColor(accent)
                        
                        WidgetCityText(city: entry.currentCity)
                            .font(.caption2)
                    }
                    
                    Spacer()

                    // The Hijri date beside the city (it was computed here and never shown).
                    Text(hijriDate)
                        .font(.caption2)
                        .foregroundColor(skyStyle ? .white.opacity(0.75) : .secondary)
                        .minimumScaleFactor(0.6)
                        .padding(.trailing, 6)

                    Image(AppIdentifiers.appName)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 15, height: 15)
                        .cornerRadius(2)
                }
                .padding(.vertical, 4)
            }
        }
        .lineLimit(1)
        // A widget cannot scroll: past this size the day's rows ran out of the card, times and all. A traveler's rows
        // are two lines each, so theirs stop a size earlier.
        .dynamicTypeSize(...(PrayerStackedRow.suits(entry.prayers) ? DynamicTypeSize.large : .xLarge))
    }

    /// One half of the split list. Flexible gaps between rows so a 3-row column and a 2-row column
    /// still span the same height either side of the divider - but ONLY for the full six-prayer list.
    /// Traveling mode's combined list is 4 rows (2+2), and spreading those across the tile read as
    /// rows adrift in empty space (user rule: don't equalize heights for traveling mode) - a short
    /// list keeps a plain fixed-spacing stack centered in the band instead.
    private func prayerColumn(_ prayers: [Prayer], lastGuard: Bool) -> some View {
        let spread = entry.prayers.count >= 5
        return VStack(alignment: .leading, spacing: spread ? 0 : 4) {
            ForEach(Array(prayers.enumerated()), id: \.element.id) { index, prayer in
                if spread, index > 0 { Spacer(minLength: 2) }
                prayerRow(prayer, lastGuard: lastGuard)
            }
        }
        // Equal halves, whatever the longest name in either.
        .frame(minWidth: 0, maxWidth: .infinity, maxHeight: spread ? .infinity : nil)
    }

    @ViewBuilder
    private func prayerRow(_ prayer: Prayer, lastGuard: Bool) -> some View {
        let tier = prayerTierColor(for: prayer, in: entry.prayers, entry: entry, skyStyle: skyStyle)
        if PrayerStackedRow.suits(entry.prayers) {
            PrayerStackedRow(prayer: prayer, color: tier, lastGuard: lastGuard)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            // The symbol keeps to its own column: it hung out of a narrower one, left of the title's.
            HStack(spacing: 6) {
                Image(systemName: prayer.image)
                    .frame(width: 15, alignment: .center)

                Text(prayer.shortDisplayName.localizedDisplay)
                    .fontWeight(.bold)
                    .lineLimit(1)
                    .minimumScaleFactor(lastGuard ? 0.5 : 1)

                Spacer(minLength: 6)

                // The time whole, always; a long name gives way to it ("Sonnenaufgang").
                Text(ClockFormat.string(prayer.time))
                    .monospacedDigit()
                    .fontWeight(.bold)
                    .fixedSize()
            }
            .foregroundColor(tier)
            .font(.caption)
        }
    }

    /// The day in two columns either side of a divider.
    private func splitColumns(lastGuard: Bool) -> some View {
        // Rounded UP, and the second column takes the remainder. The old
        // `prefix(count/2)` + `suffix(count/2)` silently DROPPED the middle prayer on an
        // odd count - which traveling mode produces (Dhuhr/Asr and Maghrib/Isha combine
        // to five slots) - and left the two columns unequal heights on top of that.
        let split = (entry.prayers.count + 1) / 2
        return HStack {
            prayerColumn(Array(entry.prayers.prefix(split)), lastGuard: lastGuard)
            splitDivider
            prayerColumn(Array(entry.prayers.dropFirst(split)), lastGuard: lastGuard)
        }
    }

    /// Stretches to the columns beside it instead of being pinned to 65pt, which was
    /// right for exactly three default-sized rows and wrong for every other case
    /// (larger Dynamic Type, or a two-row column).
    private var splitDivider: some View {
        Divider()
            .background(skyStyle ? Color.white.opacity(0.7) : entry.accentColor.color)
            .frame(maxHeight: .infinity)
            .padding(.horizontal, 4)
    }

    /// Every row on top of one another, so as wide as the widest: a column's honest width.
    private var widestRow: some View {
        ZStack {
            ForEach(entry.prayers) { prayerRow($0, lastGuard: false) }
        }
    }
}

struct Prayers2Widget: Widget {
    let kind: String = AdhanWidgetKind.Prayers2Widget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            Prayers2EntryView(entry: entry)
                .widgetContainerBackground(legacyPadding: true)
        }
        .supportedFamilies([.systemMedium])
        .configurationDisplayName("Prayer Split")
        .description("Today's prayer times in two columns, with the current prayer's live countdown")
    }
}

/// The Prayer Split widget, unchanged, over the current prayer's sky gradient.
struct Prayers2SkyWidget: Widget {
    let kind: String = AdhanWidgetKind.Prayers2SkyWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            Prayers2EntryView(entry: entry, skyStyle: true)
                .modifier(PrayerSkyChrome(entry: entry))
        }
        .supportedFamilies([.systemMedium])
        .configurationDisplayName("Prayer Split Sky")
        .description("Today's prayer times in two columns, over the current prayer's sky gradient")
    }
}
