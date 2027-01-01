import SwiftUI
import WidgetKit

// Two daily widgets fed by the shared snapshot the app writes once a day: the Reminder of the Day
// (a verse, a hadith, a Sunnah practice, a dua, a dhikr or a Name of Allah, in a six-day rotation)
// and the Name of Allah (one of the ninety-nine, with what believing it asks of a person). Both pick
// the day's entry themselves from the whole corpus by the shared day index, so they keep telling the
// truth on a day the app was never opened, and both turn over at the same boundary as the app's own
// daily cards: Fajr, from the table the app writes, or midnight without it.

// MARK: - Entries

struct DailyReminderEntry: TimelineEntry {
    let date: Date
    let kindLabel: String
    let arabic: String
    let english: String
    let short: String
    let source: String
    let fontName: String?
    let accentColor: AccentColor
}

struct NameOfAllahEntry: TimelineEntry {
    let date: Date
    let number: Int
    let arabic: String
    let transliteration: String
    let meaning: String
    let living: String
    /// The Islam tab's Arabic face, so the name is drawn the way the app draws it; nil for the system face.
    let fontName: String?
    let accentColor: AccentColor
}

private enum DailyWidgetShared {
    static let store = UserDefaults(suiteName: AppIdentifiers.appGroupSuiteName)
    /// Read on each timeline build: a reused extension process kept the previous accent (P11).
    static var accent: AccentColor {
        AccentColor(rawValue: store?.string(forKey: "accentColor") ?? AppIdentifiers.mainColorString) ?? AppIdentifiers.mainColor
    }

    static func reload(for snapshot: DailyWidgetSnapshot?) -> Date {
        DailyRollover.nextRollover(after: Date(), fajrByDay: snapshot?.fajrByDay)
    }

    /// Today's index under the boundary the app wrote (Fajr by default), or plain local days.
    static func dayIndex(for snapshot: DailyWidgetSnapshot?) -> Int {
        DailyRollover.dayIndex(for: Date(), fajrByDay: snapshot?.fajrByDay)
    }
}

// MARK: - Reminder of the Day

struct DailyReminderProvider: TimelineProvider {
    func placeholder(in context: Context) -> DailyReminderEntry { entry() }

    func getSnapshot(in context: Context, completion: @escaping (DailyReminderEntry) -> Void) {
        completion(context.isPreview ? sample() : entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DailyReminderEntry>) -> Void) {
        let snapshot = DailyWidgetStore.load()
        completion(Timeline(entries: [entry(snapshot: snapshot)], policy: .after(DailyWidgetShared.reload(for: snapshot))))
    }

    private func sample() -> DailyReminderEntry {
        DailyReminderEntry(date: Date(), kindLabel: String(localized: "Verse of the day"),
                           arabic: "فَٱذۡكُرُونِيٓ أَذۡكُرۡكُمۡ وَٱشۡكُرُواْ لِي وَلَا تَكۡفُرُونِ",
                           english: "So remember Me; I will remember you. And be grateful to Me and do not deny Me.",
                           short: "Remember Me; I will remember you.", source: String(localized: "Quran 2:152"),
                           fontName: nil, accentColor: DailyWidgetShared.accent)
    }

    private func entry(snapshot: DailyWidgetSnapshot? = DailyWidgetStore.load()) -> DailyReminderEntry {
        let index = DailyWidgetShared.dayIndex(for: snapshot)
        // The app's own pick when it wrote one for today (the Ayah / Hadith / Dua / Name of the Day
        // the in-app card shows, 2026-09-16); the corpus walk otherwise, and on every other day.
        let card: DailyWidgetSnapshot.ReminderCard?
        if let resolved = snapshot?.resolved, snapshot?.resolvedDayIndex == index {
            card = resolved
        } else if let cards = snapshot?.reminders, !cards.isEmpty {
            card = cards[((index % cards.count) + cards.count) % cards.count]
        } else {
            card = nil
        }
        guard let card else { return sample() }
        return DailyReminderEntry(date: Date(), kindLabel: card.kindLabel, arabic: card.arabic,
                                  english: card.english, short: card.short, source: card.source,
                                  fontName: card.fontName, accentColor: DailyWidgetShared.accent)
    }
}

struct DailyReminderWidgetView: View {
    @Environment(\.widgetFamily) private var systemWidgetFamily
    @Environment(\.previewWidgetFamily) private var previewWidgetFamily
    /// The gallery's override first (see `previewWidgetFamily`), else WidgetKit's.
    private var family: WidgetFamily { previewWidgetFamily ?? systemWidgetFamily }
    let entry: DailyReminderEntry

    private var isAccessory: Bool {
        if #available(iOSApplicationExtension 16.0, *) { return family == .accessoryRectangular }
        return false
    }

    private var padding: CGFloat {
        if isAccessory { return 0 }
        if #available(iOSApplicationExtension 17.0, *) { return 0 }
        return 14
    }

    var body: some View {
        VStack(alignment: .leading, spacing: isAccessory ? 2 : 5) {
            QuranWidgetTitle(icon: "sparkles", title: entry.kindLabel, tint: entry.accentColor.color, isAccessory: isAccessory)

            if isAccessory {
                // The reminder's English keeps the left edge in the Arabic interface (both sizes).
                Text(entry.short)
                    .font(.caption)
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentDirection(of: entry.short)
            } else {
                WidgetArabicThatFits(sizes: family == .systemSmall ? [17, 15] : [21, 19, 17, 15]) { size in
                    lines(arabicSize: size, whole: true)
                        .fixedSize(horizontal: false, vertical: true)
                } fallback: {
                    lines(arabicSize: family == .systemSmall ? 17 : 21, whole: false)
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(padding)
        .widgetContainerBackground(accessory: isAccessory, opensAdhan: false)
    }

    /// The reminder under its title. `whole`: nothing cut, for a size that has to hold it all (`WidgetArabicThatFits`).
    private func lines(arabicSize: CGFloat, whole: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            if !entry.arabic.isEmpty {
                // First to its room: a mushaf face stands taller than the system's, and the meaning's spare lines
                // left it one.
                arabicText(size: arabicSize)
                    .lineLimit(whole ? nil : (family == .systemSmall ? 2 : 3))
                    .minimumScaleFactor(0.6)
                    .layoutPriority(1)
            }
            Text(family == .systemSmall ? entry.short : entry.english)
                .font(.caption2)
                .foregroundColor(.primary)
                .lineLimit(whole ? nil : (family == .systemSmall ? 3 : 4))
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentDirection(of: family == .systemSmall ? entry.short : entry.english)
            Text(entry.source.isMostlyArabicScript ? entry.source.localizedDigits : entry.source)
                .font(.caption2)
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private func arabicText(size: CGFloat) -> some View {
        // A face this process cannot draw falls back to the mushaf's own, as in the Quran widgets:
        // asked for by name alone, a missing face came out in the system font with its marks adrift.
        if let fontName = entry.fontName.map(Settings.drawableArabicFontName), !fontName.isEmpty {
            Text(QuranSigns.standard(entry.arabic, in: fontName))
                .font(.custom(fontName, size: size))
                .arabicFontDesign(custom: fontName != Settings.systemArabicFontName)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
                // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                .environment(\.layoutDirection, .leftToRight)
        } else {
            Text(QuranSigns.standard(entry.arabic, in: nil))
                .font(.system(size: size))
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
                // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                .environment(\.layoutDirection, .leftToRight)
        }
    }
}

struct DailyReminderWidget: Widget {
    let kind: String = "DailyReminderWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DailyReminderProvider()) { entry in
            DailyReminderWidgetView(entry: entry)
                .widgetURL(URL(string: "\(AppIdentifiers.linkScheme)://open?tab=islam"))
        }
        .supportedFamilies(quranWidgetFamilies())
        .configurationDisplayName("Reminder of the Day")
        .description("A verse, a hadith, a Sunnah, a dua, a dhikr or a Name of Allah, one each day")
        .disfavoredInCarPlay()
    }
}

// MARK: - Name of Allah

struct NameOfAllahProvider: TimelineProvider {
    func placeholder(in context: Context) -> NameOfAllahEntry { entry() }

    func getSnapshot(in context: Context, completion: @escaping (NameOfAllahEntry) -> Void) {
        completion(context.isPreview ? sample() : entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NameOfAllahEntry>) -> Void) {
        let snapshot = DailyWidgetStore.load()
        completion(Timeline(entries: [entry(snapshot: snapshot)], policy: .after(DailyWidgetShared.reload(for: snapshot))))
    }

    private func sample() -> NameOfAllahEntry {
        NameOfAllahEntry(date: Date(), number: 1, arabic: "الرَّحمَٰن", transliteration: "Ar-Raḥmān",
                         meaning: "The Entirely Merciful",
                         living: "Meet people with more mercy than they have earned from you, because that is exactly how you are being dealt with.",
                         fontName: nil, accentColor: DailyWidgetShared.accent)
    }

    private func entry(snapshot: DailyWidgetSnapshot? = DailyWidgetStore.load()) -> NameOfAllahEntry {
        guard let names = snapshot?.names, !names.isEmpty else { return sample() }
        let index = DailyWidgetShared.dayIndex(for: snapshot)
        let card = names[((index % names.count) + names.count) % names.count]
        return NameOfAllahEntry(date: Date(), number: card.number, arabic: card.arabic,
                                transliteration: card.transliteration, meaning: card.meaning,
                                living: card.living, fontName: card.fontName, accentColor: DailyWidgetShared.accent)
    }
}

struct NameOfAllahWidgetView: View {
    @Environment(\.widgetFamily) private var systemWidgetFamily
    @Environment(\.previewWidgetFamily) private var previewWidgetFamily
    /// The gallery's override first (see `previewWidgetFamily`), else WidgetKit's.
    private var family: WidgetFamily { previewWidgetFamily ?? systemWidgetFamily }
    let entry: NameOfAllahEntry

    private var isAccessory: Bool {
        if #available(iOSApplicationExtension 16.0, *) { return family == .accessoryRectangular }
        return false
    }

    private var padding: CGFloat {
        if isAccessory { return 0 }
        if #available(iOSApplicationExtension 17.0, *) { return 0 }
        return 14
    }

    var body: some View {
        Group {
            if isAccessory {
                VStack(alignment: .leading, spacing: 1) {
                    arabicText(size: 18)
                        .lineLimit(1)
                    // The name's transliteration and English meaning are English content: the left
                    // edge in the Arabic interface too (and in the larger sizes below).
                    Text(entry.transliteration)
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .leftToRightContent()
                    Text(entry.meaning)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .leftToRightContent()
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    QuranWidgetTitle(icon: "signature", title: String(localized: "Name of Allah"), tint: entry.accentColor.color,
                                     trailing: family == .systemSmall ? nil : String(localized: "\(entry.number) of 99").localizedDigits)

                    if family == .systemSmall {
                        arabicText(size: 30)
                            .foregroundColor(entry.accentColor.color)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            // The same edge in the Arabic interface, beside the left-to-right transliteration.
                            .environment(\.layoutDirection, .leftToRight)
                        nameAndMeaning
                    } else {
                        // The name beside its Arabic, not under it: the sentence on living by it had one line left of
                        // the three it can need, and was cut in the middle every day.
                        HStack(alignment: .center, spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) { nameAndMeaning }
                            arabicText(size: 32)
                                .foregroundColor(entry.accentColor.color)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                        }
                        .environment(\.layoutDirection, .leftToRight)
                        .fixedSize(horizontal: false, vertical: true)

                        if !entry.living.isEmpty {
                            Text(entry.living)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                                .lineLimit(3)
                                .minimumScaleFactor(0.85)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .leftToRightContent()
                                .padding(.top, 2)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(padding)
        .widgetContainerBackground(accessory: isAccessory, opensAdhan: false)
    }

    /// The transliteration over the English meaning, both left to right in the Arabic interface too.
    @ViewBuilder
    private var nameAndMeaning: some View {
        Text(entry.transliteration)
            .font(.subheadline.weight(.bold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .leftToRightContent()
        Text(entry.meaning)
            .font(.caption)
            .foregroundColor(.secondary)
            .lineLimit(2)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .leftToRightContent()
    }

    /// The name in the Islam tab's face when the app wrote one (the reminder widget does the same for
    /// a verse), else the system face, semibold as before.
    @ViewBuilder
    private func arabicText(size: CGFloat) -> some View {
        if let fontName = entry.fontName, !fontName.isEmpty, fontName != Settings.systemArabicFontName {
            Text(entry.arabic)
                .font(.custom(Settings.drawableArabicFontName(fontName), size: size))
                .arabicFontDesign(custom: true)
        } else {
            Text(entry.arabic)
                .font(.system(size: size, weight: .semibold))
        }
    }
}

struct NameOfAllahWidget: Widget {
    let kind: String = "NameOfAllahWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: NameOfAllahProvider()) { entry in
            NameOfAllahWidgetView(entry: entry)
                // The name it shows, not wherever the app was left (2026-12-26).
                .widgetURL(URL(string: "\(AppIdentifiers.linkScheme)://open?name=\(entry.number)"))
        }
        .supportedFamilies(quranWidgetFamilies())
        .configurationDisplayName("Name of Allah")
        .description("One of the ninety-nine names each day, and what living by it asks")
    }
}
