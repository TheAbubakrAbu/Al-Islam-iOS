import SwiftUI
import WidgetKit
import UIKit

enum QuranWidgetKind {
    case lastReadAyah
    case lastListenedSurah
    case lastListenedAyah
    case ayahOfTheDay
    /// The configurable one (ChosenAyahWidget.swift): its own provider, this shared look.
    case chosenAyah

    var title: String {
        switch self {
        case .lastReadAyah: return String(localized: "Last Read Ayah")
        case .lastListenedSurah: return String(localized: "Last Listened Surah")
        case .lastListenedAyah: return String(localized: "Last Listened Ayah")
        case .ayahOfTheDay: return String(localized: "Ayah of the Day")
        case .chosenAyah: return String(localized: "Chosen Ayah")
        }
    }

    var icon: String {
        switch self {
        case .lastReadAyah: return "book.closed"
        case .lastListenedSurah: return "play.fill"
        case .lastListenedAyah: return "play.circle"
        case .ayahOfTheDay: return "sparkles"
        case .chosenAyah: return "bookmark.fill"
        }
    }
}

struct QuranWidgetEntry: TimelineEntry {
    let date: Date
    let kind: QuranWidgetKind
    let title: String
    let icon: String
    let primaryText: String
    let secondaryText: String?
    let tertiaryText: String?
    let accentColor: AccentColor
    /// When set, `primaryText` is Arabic and should render with this font (e.g. the Uthmani font).
    var arabicFontName: String? = nil
    /// Tajweed color spans over `primaryText` (Arabic only).
    var arabicColorRuns: [QuranWidgetSnapshot.ColorRun]? = nil
    /// Where a tap lands (`QuranDeepLink.ayah`); nil opens the app where it last was.
    var deepLink: URL? = nil
    /// Last Listened Surah: how far in and how long, for its progress bar, and whether its play button
    /// has something to play (not on the sample shown before anything was listened to).
    var listenedSeconds: Double = 0
    var surahSeconds: Double = 0
    var canResume = false
}

struct QuranWidgetProvider: TimelineProvider {
    let kind: QuranWidgetKind

    /// The accent, read from the App Group mirror the app writes on every accent change. Reading it
    /// through `Settings.shared` cost this process the whole `Settings.init` (three location decodes,
    /// ~240 stored properties) to learn one string; `.custom` resolves through the mirrored hex the
    /// same way. Read on each build (a defaults read, served from memory): cached for the process,
    /// a reused extension kept painting the previous accent (P11).
    private static let store = UserDefaults(suiteName: AppIdentifiers.appGroupSuiteName)
    private static var accent: AccentColor {
        AccentColor(rawValue: store?.string(forKey: "accentColor") ?? AppIdentifiers.mainColorString) ?? AppIdentifiers.mainColor
    }

    // The widget-gallery preview always shows representative content, so it can never render blank: the app may
    // not have written a snapshot yet (fresh install, Quran data still loading). The placeholder, which stands on
    // the Home Screen until the timeline is ready, is the reader's own card, or that sample where there is none
    // (`makeEntry` falls back to it).
    func placeholder(in context: Context) -> QuranWidgetEntry { makeEntry() }

    func getSnapshot(in context: Context, completion: @escaping (QuranWidgetEntry) -> Void) {
        completion(context.isPreview ? sampleEntry() : makeEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<QuranWidgetEntry>) -> Void) {
        let entry = makeEntry()
        // Refresh policy by what actually changes the content. The last-read/listened kinds only change
        // on user actions, and every such action already fires a targeted `reloadTimelines(ofKind:)` from
        // the app - a 30-minute self-refresh recomputed identical output ~48×/day against WidgetKit's
        // budget. Ayah of the Day changes exactly at midnight, so ask for exactly that.
        let policy: TimelineReloadPolicy
        switch kind {
        case .ayahOfTheDay:
            // The day turns over when the app's daily cards do: Fajr from the table the app wrote,
            // else local midnight (via the calendar, not +86,400s: DST days are 23 or 25 hours).
            policy = .after(DailyRollover.nextRollover(after: Date(), fajrByDay: QuranWidgetStore.load()?.fajrByDay))
        case .lastReadAyah, .lastListenedSurah, .lastListenedAyah, .chosenAyah:
            policy = .never
        }
        completion(Timeline(entries: [entry], policy: policy))
    }

    /// Representative fake data (Al-Fātiḥah 1:1) used wherever there is nothing real to show: the gallery
    /// preview, the loading placeholder, and a device with no snapshot written yet. Showing a real-looking
    /// ayah beats both a blank card and an "open the app" prompt. Rendered with the system font (no
    /// `arabicFontName`) so it displays even where the custom Uthmani font isn't available.
    private func sampleEntry() -> QuranWidgetEntry {
        let accent = Self.accent
        switch kind {
        case .lastListenedSurah:
            return QuranWidgetEntry(
                date: Date(),
                kind: kind,
                title: kind.title,
                icon: kind.icon,
                primaryText: AppLanguage.isArabicScript ? "الفَاتِحَة" : "Al-Fātiḥah",
                secondaryText: "Mishārī al-ʿAfāsī",
                tertiaryText: "00:42 / 01:30".localizedDigits,
                accentColor: accent,
                listenedSeconds: 42,
                surahSeconds: 90,
                canResume: true
            )
        case .lastReadAyah, .lastListenedAyah, .ayahOfTheDay, .chosenAyah:
            return QuranWidgetEntry(
                date: Date(),
                kind: kind,
                title: kind.title,
                icon: kind.icon,
                primaryText: "بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ",
                secondaryText: ChosenAyahCatalog.displayReference(surah: 1, ayah: 1).localizedDigits,
                tertiaryText: "In the name of Allah, the Entirely Merciful, the Especially Merciful.",
                accentColor: accent
            )
        }
    }

    private func makeEntry() -> QuranWidgetEntry {
        let accent = Self.accent
        let snapshot = QuranWidgetStore.load()

        switch kind {
        case .lastReadAyah:
            return makeAyahEntry(accent: accent, card: snapshot?.lastRead)
        case .lastListenedSurah:
            return makeLastListenedEntry(accent: accent, card: snapshot?.lastListened)
        case .lastListenedAyah:
            return makeAyahEntry(accent: accent, card: snapshot?.lastListenedAyah)
        case .ayahOfTheDay:
            // The app's card for today, written today or in the week before. Past that (the app not opened
            // for longer) rotate through the pool ourselves so the "Ayah of the Day" still changes daily.
            let appCard = snapshot.flatMap {
                $0.ayahOfTheDayCard(on: QuranWidgetSnapshot.dailyDayIndex(fajrByDay: $0.fajrByDay))
            }
            return makeAyahEntry(accent: accent, card: appCard ?? ayahOfTheDayCard(from: snapshot))
        case .chosenAyah:
            // Never built here: the Chosen Ayah widget has its own configurable provider.
            return sampleEntry()
        }
    }

    private func makeAyahEntry(accent: AccentColor, card: QuranWidgetSnapshot.AyahCard?) -> QuranWidgetEntry {
        // Treat a card whose text is empty as missing, so a partially-written/blank card falls back to the
        // sample ayah rather than rendering an empty widget body.
        guard let card,
              !card.arabic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || !card.english.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return sampleEntry()
        }
        return QuranWidgetEntry(
            date: Date(),
            kind: kind,
            title: kind.title,
            icon: kind.icon,
            primaryText: card.arabic,
            secondaryText: card.reference,
            tertiaryText: snippet(card.english),
            accentColor: accent,
            arabicFontName: card.fontName,
            arabicColorRuns: card.colorRuns,
            // A tap opens the ayah itself (2026-09-28), for every card that knows where it is from.
            deepLink: card.surah.flatMap { s in card.ayah.flatMap { a in QuranDeepLink.ayah(surah: s, ayah: a) } }
        )
    }

    private func makeLastListenedEntry(accent: AccentColor, card: QuranWidgetSnapshot.ListenCard?) -> QuranWidgetEntry {
        guard let card, !card.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            // Nothing listened to yet: the sample shows the look, and its button would have nothing to play.
            var sample = sampleEntry()
            sample.canResume = false
            return sample
        }
        return QuranWidgetEntry(
            date: Date(),
            kind: .lastListenedSurah,
            title: kind.title,
            icon: kind.icon,
            primaryText: card.name,
            secondaryText: card.reciter,
            // Display only (the entry is never stored or compared): the hand-built clock in the locale's digits.
            tertiaryText: "\(formatDurationMMSS(card.current)) / \(formatDurationMMSS(card.full))".localizedDigits,
            accentColor: accent,
            listenedSeconds: card.current,
            surahSeconds: card.full,
            canResume: true
        )
    }

    /// Fallback when the app hasn't written today's `ayahOfTheDay` card yet: pick deterministically from the
    /// app-provided pool by day, so the widget still shows one stable ayah per day.
    private func ayahOfTheDayCard(from snapshot: QuranWidgetSnapshot?) -> QuranWidgetSnapshot.AyahCard? {
        guard let pool = snapshot?.randomPool, !pool.isEmpty else { return nil }
        let bucket = QuranWidgetSnapshot.dailyDayIndex(fajrByDay: snapshot?.fajrByDay)
        return pool[((bucket % pool.count) + pool.count) % pool.count]
    }

    private func snippet(_ text: String, maxLength: Int = 90) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > maxLength else { return trimmed }
        let idx = trimmed.index(trimmed.startIndex, offsetBy: maxLength)
        return String(trimmed[..<idx]).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }

    private func formatDurationMMSS(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        let mins = total / 60
        let secs = total % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}

/// The title line of every Quran, hadith and daily widget: one look, one line, in the accent. The daily widgets set
/// theirs smaller and in capitals until 2027-01-01, and "NAME OF ALLAH · 86 OF 99" was cut in the small size.
struct QuranWidgetTitle: View {
    let icon: String
    let title: String
    let tint: Color
    /// A gray line at the far end ("86 of 99"), where there is room for one.
    var trailing: String? = nil
    var isAccessory = false

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(isAccessory ? .caption2.weight(.semibold) : .caption.weight(.semibold))
            Text(title)
                .font(isAccessory ? .caption2.weight(.semibold) : .caption.weight(.semibold))
                .minimumScaleFactor(0.7)
                .layoutPriority(1)
            Spacer(minLength: 0)
            if let trailing {
                Text(trailing)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .lineLimit(1)
        .foregroundColor(tint)
        // Its own height: a line that may shrink is the one a full stack squeezes.
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Arabic with its meaning under it, in a widget that cannot scroll: the largest size of the Arabic at which the
/// WHOLE meaning still shows. Only where no size manages it (a long ayah) does `fallback` draw it the older way, the
/// Arabic first and as much of the meaning as is left.
struct WidgetArabicThatFits<Whole: View, Fallback: View>: View {
    let sizes: [CGFloat]
    @ViewBuilder let whole: (CGFloat) -> Whole
    @ViewBuilder let fallback: () -> Fallback

    var body: some View {
        if #available(iOS 16.0, *) {
            ViewThatFits(in: .vertical) {
                ForEach(sizes, id: \.self) { whole($0) }
                fallback()
            }
        } else {
            fallback()
        }
    }
}

struct QuranWidgetEntryView: View {
    @Environment(\.widgetFamily) private var systemWidgetFamily
    @Environment(\.previewWidgetFamily) private var previewWidgetFamily
    /// The gallery's override first (see `previewWidgetFamily`), else WidgetKit's.
    private var widgetFamily: WidgetFamily { previewWidgetFamily ?? systemWidgetFamily }

    let entry: QuranWidgetEntry

    private var isAccessoryRectangularFamily: Bool {
        #if os(iOS)
        if #available(iOSApplicationExtension 16.0, *) {
            return widgetFamily == .accessoryRectangular
        }
        #endif
        return false
    }

    /// The one-line family above the lock screen clock (the Chosen Ayah widget offers it): no room
    /// for Arabic, so it reads "Al-Baqarah 2:255 · <translation>".
    private var isInlineFamily: Bool {
        #if os(iOS)
        if #available(iOSApplicationExtension 16.0, *) {
            return widgetFamily == .accessoryInline
        }
        #endif
        return false
    }

    /// On iOS 17+ the system applies default content margins (like the Adhan widgets), so we add no extra
    /// padding; on older iOS we pad manually.
    private var contentPadding: CGFloat {
        if isAccessoryRectangularFamily { return 0 }
        if #available(iOSApplicationExtension 17.0, *) { return 0 }
        return 14
    }

    var body: some View {
        Group {
            if isInlineFamily {
                inlineBody
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    header

                    if isAccessoryRectangularFamily {
                        accessoryBody
                    } else {
                        regularBody
                    }

                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(contentPadding)
            }
        }
        .widgetContainerBackground(accessory: isAccessoryRectangularFamily || isInlineFamily, opensAdhan: false)
        // A tap opens the ayah in the app when the entry knows which one it shows; `widgetURL(nil)`
        // keeps the plain "open the app" tap for the ones that don't.
        .widgetURL(entry.deepLink)
    }

    private var inlineBody: some View {
        let translation = (entry.tertiaryText ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        // The title's reference ("البقرة 2:255", built by hand) in the locale's digits; the English
        // translation beside it is content and keeps its own.
        let title = entry.title.localizedDigits
        return Text(translation.isEmpty ? title : "\(title) · \(translation)")
    }

    private var header: some View {
        QuranWidgetTitle(icon: entry.icon, title: entry.title.localizedDigits, tint: entry.accentColor.color,
                         isAccessory: isAccessoryRectangularFamily)
    }

    /// Renders `primaryText`: as Arabic in the supplied font (with tajweed colors) when present, otherwise
    /// as a plain title.
    @ViewBuilder
    private func primaryText(arabicSize: CGFloat, lineLimit: Int?) -> some View {
        if let fontName = entry.arabicFontName, !fontName.isEmpty {
            Text(Self.arabicAttributed(QuranSigns.standard(entry.primaryText, in: fontName), runs: entry.arabicColorRuns))
                .font(.custom(Settings.drawableArabicFontName(fontName), size: arabicSize))
                .arabicFontDesign(custom: fontName != Settings.systemArabicFontName)
                .foregroundColor(.primary)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
                // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                .environment(\.layoutDirection, .leftToRight)
                .lineLimit(lineLimit)
                .minimumScaleFactor(0.5)
        } else {
            // With no Arabic to show, the Chosen Ayah widget falls back to the translation, which keeps
            // its own direction; its "open the app" notice is in the interface's language, so reading
            // the direction from the text gives it the interface's. A surah's name follows the interface.
            Text(entry.primaryText)
                .font(.headline)
                .foregroundColor(.primary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentDirection(of: entry.primaryText, applies: entry.kind == .chosenAyah)
        }
    }

    /// The tertiary line is the ayah's translation on every kind but Last Listened Surah,
    /// whose line is the playback time.
    private var tertiaryIsTranslation: Bool { entry.kind != .lastListenedSurah }

    /// Applies tajweed color spans to the Arabic; un-colored characters keep the view's primary color.
    private static func arabicAttributed(_ text: String, runs: [QuranWidgetSnapshot.ColorRun]?) -> AttributedString {
        guard let runs, !runs.isEmpty else { return AttributedString(text) }
        let ns = NSMutableAttributedString(string: text)
        for run in runs {
            let range = NSRange(location: run.start, length: run.length)
            // length > 0 matters: a negative length passes the NSMaxRange check (it shrinks the
            // max) but makes addAttribute throw NSRangeException and kill the widget process.
            guard run.start >= 0, run.length > 0, NSMaxRange(range) <= ns.length else { continue }
            ns.addAttribute(.foregroundColor,
                            value: UIColor(red: CGFloat(run.r), green: CGFloat(run.g), blue: CGFloat(run.b), alpha: 1),
                            range: range)
        }
        return AttributedString(ns)
    }

    private var accessoryBody: some View {
        VStack(alignment: .leading, spacing: 2) {
            primaryText(arabicSize: 16, lineLimit: 2)
            // The second line is the reference for the reading widgets; the Chosen Ayah widget
            // already names the ayah in its header and puts the note here, or the translation.
            if let secondary = entry.secondaryText ?? entry.tertiaryText {
                Text(secondary)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    // The translation (no note, no reference above it) reads in its own direction.
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentDirection(of: secondary, applies: entry.secondaryText == nil && tertiaryIsTranslation)
            }
        }
    }

    private var regularBody: some View {
        WidgetArabicThatFits(sizes: entry.arabicFontName == nil ? [22] : [22, 20, 18, 16]) { size in
            regularLines(arabicSize: size, whole: true)
                .fixedSize(horizontal: false, vertical: true)
        } fallback: {
            regularLines(arabicSize: 22, whole: false)
        }
    }

    /// The card under its title. `whole`: nothing cut, for a size that has to hold it all (`WidgetArabicThatFits`).
    private func regularLines(arabicSize: CGFloat, whole: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            // The Arabic first to its room, as in the Reminder of the Day: the lines under it keep one each.
            primaryText(arabicSize: arabicSize, lineLimit: whole ? nil : 3)
                .layoutPriority(1)

            if let secondary = entry.secondaryText {
                Text(secondary)
                    .font(.caption.weight(.medium))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            if let tertiary = entry.tertiaryText, !tertiary.isEmpty {
                // The meaning in the color of reading, as in the Reminder of the Day, and the reference above it gray.
                // It was the system's third gray, about 2 to 1 on the card, until 2027-01-01.
                Text(tertiary)
                    .font(.caption2)
                    .foregroundColor(tertiaryIsTranslation ? .primary : .secondary)
                    .lineLimit(whole ? nil : 2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentDirection(of: tertiary, applies: tertiaryIsTranslation)
            }
        }
    }
}

func quranWidgetFamilies() -> [WidgetFamily] {
    #if os(iOS)
    if #available(iOS 16.0, *) {
        return [.systemSmall, .systemMedium, .accessoryRectangular]
    }
    #endif
    return [.systemSmall, .systemMedium]
}

/// Last Listened keeps the small home-screen size plus the lock-screen rectangular accessory (no medium).
func lastListenedWidgetFamilies() -> [WidgetFamily] {
    #if os(iOS)
    if #available(iOS 16.0, *) {
        return [.systemSmall, .accessoryRectangular]
    }
    #endif
    return [.systemSmall]
}
