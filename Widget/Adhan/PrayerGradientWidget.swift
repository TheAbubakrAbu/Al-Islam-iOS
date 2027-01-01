import SwiftUI
import WidgetKit

// Home-screen widgets wearing the sky card's prayer gradient: the current prayer and the live
// countdown over the SAME two-stop gradient the in-app solar countdown paints for that prayer -
// user-customized palettes included, since both read the shared SkyPalette overrides.
//
// Three widgets wear the sky (this one plus sky twins of Prayer Countdown and Prayer Times, below),
// and the layout here is also offered on the standard widget background as "Prayer Glance".

struct PrayerGradientEntryView: View {
    @Environment(\.widgetFamily) private var systemWidgetFamily
    @Environment(\.previewWidgetFamily) private var previewWidgetFamily
    /// The gallery's override first (see `previewWidgetFamily`), else WidgetKit's.
    private var widgetFamily: WidgetFamily { previewWidgetFamily ?? systemWidgetFamily }

    var entry: PrayersProvider.Entry
    /// false = the identical layout on the standard widget background with accent coloring ("Prayer Glance").
    var showsSky: Bool = true

    private var hijriDate: String {
        AdhanWidgetDateFormatting.hijriDate(for: entry, style: .medium)
    }

    /// The header color for the current prayer's icon and name. Over the sky everything stays white;
    /// on the standard background it takes the accent, matching the other prayer widgets (Shurooq keeps
    /// primary there, exactly as they do).
    private func headerColor(_ prayer: Prayer) -> Color {
        if showsSky { return .white }
        return prayer.nameTransliteration == "Shurooq" ? .primary : entry.accentColor.color
    }

    var body: some View {
        Group {
            if let current = entry.currentPrayer, let next = entry.nextPrayer {
                if widgetFamily == .systemMedium {
                    mediumBody(current: current, next: next)
                } else {
                    smallBody(current: current, next: next)
                }
            } else {
                PrayerWidgetEmptyState(tint: entry.accentColor.color, skyStyle: showsSky)
            }
        }
        .modifier(PrayerSkyChrome(entry: entry, showsSky: showsSky))
    }

    private func smallBody(current: Prayer, next: Prayer) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: current.image)
                    .font(.subheadline)

                Text(current.shortDisplayName.localizedDisplay)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .foregroundColor(headerColor(current))

            Spacer(minLength: 0)

            Text(next.time, style: .timer)
                .font(.title2.weight(.semibold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.5)

            // The current prayer's window filling live beneath the countdown. White over the sky
            // (accent-on-gradient is unreadable there), accent on the standard background.
            PrayerIntervalProgressBar(
                current: current,
                next: next,
                entryDate: entry.date,
                tint: showsSky ? .white : entry.accentColor.color
            )
            .padding(.vertical, 1)

            // Led right to left in Arabic (`SymbolNumber.rightToLeftLine`): two arguments and a space set
            // no direction of their own, and the time drew before the prayer's name.
            Text(SymbolNumber.rightToLeftLine(String(localized: "\(next.shortDisplayName.localizedDisplay) \(shortTime(next.time))")))
                .font(.caption)
                .opacity(0.9)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            HStack(spacing: 6) {
                Text(hijriDate)
                Spacer(minLength: 0)
                WidgetWeatherChip(weather: entry.weather)
            }
            .font(.caption2)
            .opacity(0.75)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func mediumBody(current: Prayer, next: Prayer) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Image(systemName: current.image)
                        .font(.headline)

                    Text(current.shortDisplayName.localizedDisplay)
                        .font(.title3.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .foregroundColor(headerColor(current))

                Text(next.time, style: .timer)
                    .font(.title.weight(.semibold).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)

                PrayerIntervalProgressBar(
                    current: current,
                    next: next,
                    entryDate: entry.date,
                    tint: showsSky ? .white : entry.accentColor.color
                )

                Spacer(minLength: 0)

                // The city (and the weather to its right) at the foot of this column, level with the
                // Hijri date at the foot of the right one: together they are the layout's date-and-place
                // line. The city truncates before the temperature gives way.
                WidgetCityWeatherLine(city: entry.currentCity, weather: entry.weather)
                    .font(.caption2)
                    .opacity(0.75)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

            // Both columns declare full height and top-align, so the "Next:" block starts level
            // with the prayer name rather than floating at the vertical centre of a much taller
            // left column. It also gets a width, which it never had - three unconstrained trailing
            // labels were free to squeeze the countdown beside them.
            VStack(alignment: .trailing, spacing: 4) {
                Text("Next: \(next.shortDisplayName.localizedDisplay)")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                Text(shortTime(next.time))
                    .font(.subheadline)
                    .opacity(0.9)

                Spacer(minLength: 0)

                Text(hijriDate)
                    .font(.caption2)
                    .opacity(0.75)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(maxHeight: .infinity, alignment: .topTrailing)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func shortTime(_ date: Date) -> String {
        ClockFormat.string(date)
    }
}

// MARK: - Shared sky treatment

/// One switch for both looks: the sky gradient with white content, or the standard widget background.
/// Kept as a modifier so every sky widget resolves its gradient the same way (from the entry's current
/// prayer, through the user's SkyPalette overrides).
struct PrayerSkyChrome: ViewModifier {
    let entry: PrayersProvider.Entry
    var showsSky: Bool = true

    func body(content: Content) -> some View {
        if showsSky {
            content.modifier(PrayerSkyBackground(
                colors: entry.skyColors,
                starOpacity: SkyStars.opacity(forPeriod: entry.skyPeriod) * (entry.weather?.look.starFactor ?? 1),
                twinkleTime: entry.date.timeIntervalSinceReferenceDate,
                weather: entry.weather
            ))
            // The sky twins never pass through `widgetContainerBackground`, which gives the others this link.
            .widgetURL(URL(string: "\(AppIdentifiers.linkScheme)://open?tab=adhan"))
        } else {
            content.widgetContainerBackground(legacyPadding: true)
        }
    }
}

/// The gradient as the widget's container background (iOS 17's requirement), with white content and a
/// legibility treatment: a soft bottom-weighted scrim under the content plus a slightly stronger text
/// shadow - the sky keeps its colors, but white text no longer washes out against the bright daytime stops.
struct PrayerSkyBackground: ViewModifier {
    let colors: [Color]
    /// How strongly the stars show, from the entry's TRUE sky period (`SkyStars.opacity(forPeriod:)`) -
    /// zero by day. The app's card has always had them; a widget wearing the same night gradient with a
    /// bare sky was the visible half of the two skies having drifted apart.
    var starOpacity: Double = 0
    /// Which frame of the twinkle this entry shows (seconds; the app passes its live clock). Entries
    /// minutes apart land on different frames, so the field is not frozen in the same pose all night.
    var twinkleTime: TimeInterval = 0
    /// The sky's weather, drawn over the gradient the same way the app's card draws it (SkyWeather.swift).
    var weather: SkyWeather? = nil

    /// The gradient with its stars and scrim, on its own: also what the app's widget gallery paints
    /// behind a sky layout, where `containerBackground` is a no-op.
    static func fill(colors: [Color], starOpacity: Double = 0, twinkleTime: TimeInterval = 0,
                     weather: SkyWeather? = nil) -> some View {
        LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
            // Between the gradient and the scrim, the order the app's card stacks them in. A widget
            // cannot animate, so this is one still frame of the shared field rather than a twinkle;
            // the entry's own moment picks the frame, so consecutive entries differ slightly, exactly
            // as two glances at the app a few minutes apart would.
            .overlay {
                Canvas { context, size in
                    SkyStars.draw(in: &context,
                                  size: size,
                                  time: twinkleTime,
                                  opacity: starOpacity)
                    if let weather, !weather.look.isClear {
                        SkyWeatherOverlay.draw(in: &context, size: size, look: weather.look,
                                               night: starOpacity > 0.4 || !weather.isDaylight, time: twinkleTime)
                    }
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

    private var background: some View {
        Self.fill(colors: colors, starOpacity: starOpacity, twinkleTime: twinkleTime, weather: weather)
    }

    func body(content: Content) -> some View {
        Group {
            if #available(iOS 17.0, *) {
                content
                    .containerBackground(for: .widget) { background }
            } else {
                ZStack {
                    background
                    content.padding()
                }
            }
        }
        .foregroundColor(.white)
        .shadow(color: .black.opacity(0.35), radius: 1.5, x: 0, y: 1)
        .appFontDesign()
        // Never the system's gray shapes while the widget loads, and words that stop growing where the card is
        // full (see `widgetContainerBackground`).
        .unredacted()
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

// MARK: - The three sky widgets + the normal-background twin

struct PrayerGradientWidget: Widget {
    let kind: String = AdhanWidgetKind.PrayerGradientWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            PrayerGradientEntryView(entry: entry)
        }
        .configurationDisplayName("Prayer Glance Sky")
        .description("The current prayer and time remaining, over that prayer's sky gradient, the same colors as the app's solar countdown.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// The Prayer Glance Sky layout on the standard widget background - for anyone who loves the layout
/// but wants it to match the rest of their home screen.
struct PrayerGlanceWidget: Widget {
    let kind: String = AdhanWidgetKind.PrayerGlanceWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            PrayerGradientEntryView(entry: entry, showsSky: false)
        }
        .configurationDisplayName("Prayer Glance")
        .description("The current prayer and time remaining, on the standard widget background.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// The Prayer Countdown widget, unchanged, over the current prayer's sky gradient.
struct CountdownSkyWidget: Widget {
    let kind: String = AdhanWidgetKind.CountdownSkyWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            CountdownEntryView(entry: entry, skyStyle: true)
                .modifier(PrayerSkyChrome(entry: entry))
        }
        .configurationDisplayName("Prayer Countdown Sky")
        .description("The current prayer with its live countdown, over that prayer's sky gradient.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

/// The Prayer Grid widget, unchanged, over the current prayer's sky gradient.
struct PrayersSkyWidget: Widget {
    let kind: String = AdhanWidgetKind.PrayersSkyWidget.rawValue

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayersProvider()) { entry in
            PrayersEntryView(entry: entry, skyStyle: true)
                .modifier(PrayerSkyChrome(entry: entry))
        }
        .configurationDisplayName("Prayer Grid Sky")
        .description("All of today's prayer times, over the current prayer's sky gradient.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}
