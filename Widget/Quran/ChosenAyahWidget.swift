import SwiftUI
import WidgetKit
import AppIntents

// The configurable Quran widget (Abu, 2026-09-28): one ayah the person picks, from the bookmarks or
// by typing a reference, on the home screen (small, medium) and the lock screen (rectangular, and
// the inline line above the clock). Since 2026-11-17 it can also take turns: through a list the
// person picks, a random bookmark, or a random short ayah, every 15 minutes, hour or day
// (`ChosenAyahPlan`). The configuration lives in ChosenAyahIntent.swift, shared with the app; the
// look is the shared `QuranWidgetEntryView`, so it matches the other ayah widgets.
//
// Where the text comes from, in order:
//   1. the card the APP pre-rendered for this ayah (`QuranWidgetSnapshot.chosenAyahs`): the reader's
//      font, tajweed colors and clean-text setting, written whenever the app runs
//      (`Settings.refreshChosenAyahWidgets`);
//   2. quran.qpk, read from the containing app bundle (`QuranPackLoader.url`): the plain vocalized
//      Hafs text in the reader's face, for an ayah chosen while the app was not running;
//   3. the bookmark's translation snippet alone, if even the pack is out of reach.

@available(iOS 17.0, *)
struct ChosenAyahProvider: AppIntentTimelineProvider {
    typealias Entry = QuranWidgetEntry
    typealias Intent = ChosenAyahConfigurationIntent

    /// The accent, from the App Group mirror (the same read as `QuranWidgetProvider`). Read per
    /// timeline, not once per process: a reused extension kept painting the previous accent.
    private static var accent: AccentColor {
        let store = UserDefaults(suiteName: AppIdentifiers.appGroupSuiteName)
        return AccentColor(rawValue: store?.string(forKey: "accentColor") ?? AppIdentifiers.mainColorString) ?? AppIdentifiers.mainColor
    }

    func placeholder(in context: Context) -> QuranWidgetEntry { Self.sample }

    func snapshot(for configuration: Intent, in context: Context) async -> QuranWidgetEntry {
        guard !context.isPreview else { return Self.sample }
        let snapshot = QuranWidgetStore.load()
        let first = configuration.plan.schedule(from: Date(), count: 1, snapshot: snapshot).first
        return Self.entry(for: configuration, ref: first?.ref, date: Date(), snapshot: snapshot, pack: nil)
    }

    func timeline(for configuration: Intent, in context: Context) async -> Timeline<QuranWidgetEntry> {
        let snapshot = QuranWidgetStore.load()
        let plan = configuration.plan
        // One Ayah changes only when the app moves it (a re-rendered card, a changed bookmark) or the
        // configuration changes, and both reload the timeline. The rest take turns on the clock: one
        // entry per slot, and WidgetKit asks again after the last.
        let picks = plan.schedule(from: Date(), count: plan.rotates ? plan.step.timelineLength : 1, snapshot: snapshot)
        // One pack open for the whole timeline, and only if some pick has no card from the app.
        var pack: QuranPack?
        var packOpened = false
        // Read in the mushaf's order, then put back in the clock's (2026-12-26): the pack keeps one parsed
        // block in hand, and picks in shuffled order parsed the same blocks again and again.
        let inMushafOrder = picks.sorted { ($0.ref.surah, $0.ref.ayah) < ($1.ref.surah, $1.ref.ayah) }
        let entries = inMushafOrder.map { pick -> QuranWidgetEntry in
            if !packOpened, snapshot?.chosenCard(surah: pick.ref.surah, ayah: pick.ref.ayah) == nil {
                pack = ChosenAyahText.openPack()
                packOpened = true
            }
            return Self.entry(for: configuration, ref: pick.ref, date: pick.date, snapshot: snapshot, pack: pack)
        }
        .sorted { $0.date < $1.date }
        return Timeline(entries: entries, policy: plan.rotates ? .atEnd : .never)
    }

    /// The gallery preview and the loading placeholder: representative, never blank.
    static var sample: QuranWidgetEntry {
        QuranWidgetEntry(
            date: Date(),
            kind: .chosenAyah,
            title: ChosenAyahCatalog.displayReference(surah: 1, ayah: 1),
            icon: QuranWidgetKind.chosenAyah.icon,
            primaryText: "بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ",
            secondaryText: nil,
            tertiaryText: "In the name of Allah, the Entirely Merciful, the Especially Merciful.",
            accentColor: accent
        )
    }

    /// The entry for one ayah (`ref`; nil = the configuration's own single ayah).
    static func entry(for configuration: Intent, ref: ChosenAyahRef?, date: Date,
                      snapshot: QuranWidgetSnapshot?, pack: QuranPack?) -> QuranWidgetEntry {
        let target = ref.map { (surah: $0.surah, ayah: $0.ayah) } ?? configuration.resolvedAyah(bookmarks: snapshot?.bookmarks)
        let bookmark = snapshot?.bookmarks?.first { $0.surah == target.surah && $0.ayah == target.ayah }
        let reference = ChosenAyahCatalog.displayReference(surah: target.surah, ayah: target.ayah)

        // The app's card carries the reader's own number for the ayah it drew; one made here from the pack is
        // Hafs, by its Hafs number.
        let appCard = snapshot?.chosenCard(surah: target.surah, ayah: target.ayah)
        let card = appCard
            ?? ChosenAyahText.card(surah: target.surah, ayah: target.ayah, fontName: snapshot?.arabicFontName, pack: pack)
        let arabic = (card?.arabic ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let english = (card?.english ?? bookmark?.english ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let note = bookmark?.note?.trimmingCharacters(in: .whitespacesAndNewlines)

        // No text from any source (no pack, no card, no bookmark): say what the app will do rather
        // than draw an empty tile. The next app launch pre-renders the card and reloads this.
        let hasArabic = !arabic.isEmpty
        let primary = hasArabic ? arabic : (english.isEmpty ? String(localized: "Open \(AppIdentifiers.displayName) once to load this ayah.") : english)
        let translation: String? = {
            guard configuration.showTranslation, hasArabic, !english.isEmpty else { return nil }
            return snippet(english)
        }()

        // The header's symbol says where the ayah came from: a bookmark, the shuffle, or a quote.
        let icon: String
        switch configuration.source {
        case .anyAyah: icon = "shuffle"
        case .bookmarks: icon = "bookmark.fill"
        case .oneAyah, .myAyahs: icon = bookmark != nil ? "bookmark.fill" : "text.quote"
        }

        return QuranWidgetEntry(
            date: date,
            kind: .chosenAyah,
            title: reference,
            icon: icon,
            primaryText: primary,
            secondaryText: (note?.isEmpty == false) ? note : nil,
            tertiaryText: translation,
            accentColor: accent,
            arabicFontName: hasArabic ? card?.fontName : nil,
            arabicColorRuns: hasArabic ? card?.colorRuns : nil,
            // `ayah/` links are in the reader's count and `quran=` links in Hafs's (AppLink.swift): in Warsh the
            // tap opened the ayah after the one drawn (2026-12-26).
            deepLink: appCard != nil || bookmark != nil
                ? QuranDeepLink.ayah(surah: target.surah, ayah: appCard?.ayah ?? target.ayah)
                : URL(string: "\(QuranDeepLink.scheme)://open?quran=\(target.surah):\(target.ayah)")
        )
    }

    private static func snippet(_ text: String, maxLength: Int = 120) -> String {
        guard text.count > maxLength else { return text }
        return String(text.prefix(maxLength)).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }
}

/// The pack fallback: the ayah's text straight out of quran.qpk. The pack is memory-mapped and only
/// the block holding this ayah is inflated, so a widget refresh costs one LZMA block, not the Quran;
/// it is opened per read and released after it (a pack kept for the process held ~3 MB of the
/// widget's ~30 MB for good).
enum ChosenAyahText {
    static func openPack() -> QuranPack? {
        QuranPackLoader.url("quran", allowContainingApp: true).flatMap { QuranPack(url: $0) }
    }

    /// `pack`: one the caller opened for several reads (a rotating widget's timeline); nil opens one.
    static func card(surah: Int, ayah: Int, fontName: String?, pack: QuranPack? = nil) -> QuranWidgetSnapshot.AyahCard? {
        guard let pack = pack ?? openPack(),
              let meta = pack.surahs.first(where: { $0.id == surah }),
              (1...meta.numberOfAyahs).contains(ayah),
              let text = pack.text(row: meta.firstRow + ayah - 1) else { return nil }
        return QuranWidgetSnapshot.AyahCard(
            arabic: text.arabic,
            reference: String(localized: "Surah \(surah):\(ayah) • \(AppLanguage.isArabicScript ? meta.nameArabic : meta.nameTransliteration)"),
            english: text.englishSaheeh,
            // The reader's face when the app has written one; the Uthmani face (bundled with the
            // widget) until then. A face the widget does not bundle falls back to the system font.
            fontName: fontName ?? Settings.hafsUthmaniFontName,
            colorRuns: nil,
            surah: surah,
            ayah: ayah
        )
    }
}

@available(iOS 17.0, *)
struct ChosenAyahWidget: Widget {
    let kind: String = "ChosenAyahWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: ChosenAyahConfigurationIntent.self, provider: ChosenAyahProvider()) { entry in
            QuranWidgetEntryView(entry: entry)
        }
        .supportedFamilies(chosenAyahWidgetFamilies())
        .configurationDisplayName("Chosen Ayah")
        .description("An ayah you choose, a list that takes turns, a random bookmark or a random ayah. Hold the widget and choose Edit Widget.")
        .disfavoredInCarPlay()
    }
}

/// The reading widgets' families plus the inline line above the lock screen clock.
func chosenAyahWidgetFamilies() -> [WidgetFamily] {
    if #available(iOS 16.0, *) {
        return [.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline]
    }
    return [.systemSmall, .systemMedium]
}
