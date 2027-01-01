#if HAS_HADITH
import SwiftUI
import UIKit
import WidgetKit
import AppIntents

// The hadith widgets (Abu, 2026-12-13, Round 4 of the Quran and Hadith consistency work: "Hadith gets
// Quran-only features"): Hadith of the Day, Last Read Hadith and Chosen Hadith, the Quran's Ayah of
// the Day, Last Read Ayah and Chosen Ayah for the Hadith tab. Same sizes, same look (the shared
// `QuranWidgetEntryView`), same configuration for the chosen one.
//
// The extension never opens a hadith pack: the app writes every card fully rendered
// (`HadithWidgetSnapshot`, by `HadithWidgetFeed`), and these only choose which card to draw.
//
// The entries borrow the ayah widgets' kinds: in the entry view a kind decides only how the lines
// read (the third line is a translation; a card with no Arabic keeps English left to right), and a
// hadith card reads exactly like an ayah card.

enum HadithWidgetEntries {
    /// The accent, from the App Group mirror (the Quran widgets' read).
    static var accent: AccentColor {
        let store = UserDefaults(suiteName: AppIdentifiers.appGroupSuiteName)
        return AccentColor(rawValue: store?.string(forKey: "accentColor") ?? AppIdentifiers.mainColorString) ?? AppIdentifiers.mainColor
    }

    /// The gallery preview and the loading placeholder: the first hadith of Sahih al-Bukhari, in the
    /// system face so it draws even before the app has written a snapshot. Typed as the feed writes a card
    /// (`HadithTashkeel.pictured`), with the mushaf's sukoon.
    static let sample = HadithWidgetSnapshot.Card(
        slug: "bukhari",
        idInBook: 1,
        reference: "Ṣaḥīḥ al-Bukhārī 1",
        arabic: "إِنَّمَا الأَعۡمَالُ بِالنِّيَّاتِ، وَإِنَّمَا لِكُلِّ امۡرِئٍ مَا نَوَى",
        english: "The reward of deeds depends upon the intentions, and every person will get the reward according to what he has intended.",
        note: nil,
        link: ""
    )

    /// One card as an entry. `title` and `icon` head the widget; `reference` (the card's own, unless
    /// the title already names the hadith) and `note` sit under the Arabic.
    static func entry(_ card: HadithWidgetSnapshot.Card, kind: QuranWidgetKind, title: String, icon: String,
                      date: Date, fontName: String?, referenceLine: Bool = true,
                      note: String? = nil, showTranslation: Bool = true) -> QuranWidgetEntry {
        let arabic = card.arabic.trimmingCharacters(in: .whitespacesAndNewlines)
        let english = card.english.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasArabic = !arabic.isEmpty
        let secondary: String? = {
            if let note, !note.isEmpty { return note }
            return referenceLine ? card.reference.localizedDigits : nil
        }()
        return QuranWidgetEntry(
            date: date,
            kind: kind,
            title: title,
            icon: icon,
            primaryText: hasArabic ? arabic : english,
            secondaryText: secondary,
            tertiaryText: hasArabic && showTranslation && !english.isEmpty ? snippet(english) : nil,
            accentColor: accent,
            arabicFontName: hasArabic ? drawableFace(fontName) : nil,
            deepLink: card.link.isEmpty ? nil : URL(string: card.link)
        )
    }

    /// The Hadith tab's face when the reader picked one this process can draw, else the system's. Not
    /// `Settings.drawableArabicFontName`: its fallback is the mushaf's Uthmani hand, which is the
    /// Quran's and never a hadith's.
    private static func drawableFace(_ name: String?) -> String {
        guard let name, !name.isEmpty, UIFont(name: name, size: 12) != nil else { return Settings.systemArabicFontName }
        return name
    }

    /// Nothing to show yet: what to do about it, opening the Hadith tab.
    static func notice(_ text: String, kind: QuranWidgetKind, title: String, icon: String) -> QuranWidgetEntry {
        QuranWidgetEntry(
            date: Date(),
            kind: kind,
            title: title,
            icon: icon,
            primaryText: text,
            secondaryText: nil,
            tertiaryText: nil,
            accentColor: accent,
            deepLink: URL(string: "\(AppIdentifiers.linkScheme)://open?tab=hadith")
        )
    }

    static func snippet(_ text: String, maxLength: Int = 120) -> String {
        guard text.count > maxLength else { return text }
        return String(text.prefix(maxLength)).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }
}

// MARK: - Hadith of the Day and Last Read Hadith

struct HadithWidgetProvider: TimelineProvider {
    enum Feed { case daily, lastRead }
    let feed: Feed

    private var kind: QuranWidgetKind { feed == .daily ? .ayahOfTheDay : .lastReadAyah }
    private var title: String {
        feed == .daily ? String(localized: "Hadith of the Day") : String(localized: "Last Read Hadith")
    }
    private var icon: String { feed == .daily ? "sparkles" : "book.closed" }

    func placeholder(in context: Context) -> QuranWidgetEntry { entries(from: Date()).first ?? sampleEntry() }

    func getSnapshot(in context: Context, completion: @escaping (QuranWidgetEntry) -> Void) {
        completion(context.isPreview ? sampleEntry() : entries(from: Date()).first ?? sampleEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<QuranWidgetEntry>) -> Void) {
        let now = Date()
        let entries = entries(from: now)
        switch feed {
        case .daily:
            // A week of days the app rendered ahead, each from the moment its day begins (Fajr, or
            // midnight when the day turns at midnight), so the widget changes on a day the app is not
            // opened. WidgetKit asks again after the last.
            completion(Timeline(entries: entries, policy: .atEnd))
        case .lastRead:
            // Changes only when the reader moves, and the app reloads it then.
            completion(Timeline(entries: entries, policy: .never))
        }
    }

    private func sampleEntry() -> QuranWidgetEntry {
        HadithWidgetEntries.entry(HadithWidgetEntries.sample, kind: kind, title: title, icon: icon,
                                  date: Date(), fontName: nil)
    }

    private func entries(from now: Date) -> [QuranWidgetEntry] {
        let snapshot = HadithWidgetStore.load()
        switch feed {
        case .lastRead:
            guard let card = snapshot?.lastRead else {
                return [HadithWidgetEntries.notice(String(localized: "Read a hadith to see it here."),
                                                   kind: kind, title: title, icon: icon)]
            }
            return [HadithWidgetEntries.entry(card, kind: kind, title: title, icon: icon,
                                              date: now, fontName: snapshot?.arabicFontName)]
        case .daily:
            guard let snapshot, !snapshot.daily.isEmpty else { return [sampleEntry()] }
            var result: [QuranWidgetEntry] = []
            var start = now
            let today = DailyRollover.dayIndex(for: now, fajrByDay: snapshot.fajrByDay)
            for offset in 0...HadithWidgetSnapshot.daysAhead {
                guard let card = snapshot.dailyCard(for: today + offset) else { break }
                result.append(HadithWidgetEntries.entry(card, kind: kind, title: title, icon: icon,
                                                        date: start, fontName: snapshot.arabicFontName))
                start = DailyRollover.nextRollover(after: start, fajrByDay: snapshot.fajrByDay)
            }
            return result.isEmpty ? [sampleEntry()] : result
        }
    }
}

struct HadithOfTheDayWidget: Widget {
    let kind: String = HadithWidgetKind.daily

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HadithWidgetProvider(feed: .daily)) { entry in
            QuranWidgetEntryView(entry: entry)
        }
        .supportedFamilies(quranWidgetFamilies())
        .configurationDisplayName("Hadith of the Day")
        .description("Shows a different short hadith each day")
        .disfavoredInCarPlay()
    }
}

struct LastReadHadithWidget: Widget {
    let kind: String = HadithWidgetKind.lastRead

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HadithWidgetProvider(feed: .lastRead)) { entry in
            QuranWidgetEntryView(entry: entry)
        }
        .supportedFamilies(quranWidgetFamilies())
        .configurationDisplayName("Last Read Hadith")
        .description("Shows the hadith you last read")
        .disfavoredInCarPlay()
    }
}

// MARK: - Chosen Hadith

/// One bookmarked hadith, as the widget is configured with it. The id is "bukhari:1".
@available(iOS 17.0, *)
struct ChosenHadithEntity: AppEntity, Identifiable {
    let id: String
    let reference: String
    /// The picker row's second line: the bookmark's note when it has one, else the English start.
    var subtitle: String?

    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Hadith" }
    static var defaultQuery = ChosenHadithQuery()

    var displayRepresentation: DisplayRepresentation {
        let title = reference.localizedDigits
        if let subtitle, !subtitle.isEmpty {
            return DisplayRepresentation(title: "\(title)", subtitle: "\(subtitle)")
        }
        return DisplayRepresentation(title: "\(title)")
    }

    init(_ card: HadithWidgetSnapshot.Card) {
        id = card.id
        reference = card.reference
        if let note = card.note, !note.isEmpty {
            subtitle = note
        } else {
            subtitle = card.english.isEmpty ? nil : HadithWidgetEntries.snippet(card.english, maxLength: 80)
        }
    }

    /// A choice whose bookmark is gone: kept, named by its id, and drawn as the newest bookmark.
    init(id: String) {
        self.id = id
        reference = id
        subtitle = nil
    }
}

@available(iOS 17.0, *)
struct ChosenHadithQuery: EntityQuery, EntityStringQuery {
    private var bookmarks: [HadithWidgetSnapshot.Card] {
        HadithWidgetStore.load()?.bookmarks ?? []
    }

    func entities(for identifiers: [String]) async throws -> [ChosenHadithEntity] {
        let snapshot = HadithWidgetStore.load()
        return identifiers.map { id in snapshot?.bookmark(id).map(ChosenHadithEntity.init) ?? ChosenHadithEntity(id: id) }
    }

    /// Every bookmark, newest first.
    func suggestedEntities() async throws -> [ChosenHadithEntity] {
        bookmarks.map(ChosenHadithEntity.init)
    }

    /// Bookmarks whose reference, note or text contains the words, ignoring case and accents.
    func entities(matching string: String) async throws -> [ChosenHadithEntity] {
        let query = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return try await suggestedEntities() }
        let spellings = LatinSpelling.alternatives(of: query)
        return bookmarks.filter { card in
            [card.reference, card.note ?? "", card.english, card.id]
                .joined(separator: " ")
                .foldedForLatinSearch
                .containsAny(of: spellings)
        }
        .map(ChosenHadithEntity.init)
    }
}

/// What the Chosen Hadith widget shows: the Chosen Ayah widget's feeds that a bookmark list can serve.
@available(iOS 17.0, *)
enum ChosenHadithSource: String, AppEnum {
    case oneHadith
    case myHadiths
    case bookmarks

    static var typeDisplayRepresentation = TypeDisplayRepresentation(name: "Show")

    static var caseDisplayRepresentations: [ChosenHadithSource: DisplayRepresentation] = [
        .oneHadith: DisplayRepresentation(title: "One Hadith", subtitle: "The hadith you pick, or your newest bookmark"),
        .myHadiths: DisplayRepresentation(title: "Hadiths You Pick", subtitle: "Takes turns through your list"),
        .bookmarks: DisplayRepresentation(title: "Random Bookmark", subtitle: "A different bookmark each time")
    ]
}

@available(iOS 17.0, *)
struct ChosenHadithConfigurationIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Chosen Hadith"
    static var description = IntentDescription("One hadith, a list that takes turns, or a random bookmark, picked from your hadith bookmarks.")

    @Parameter(title: "Show", default: .oneHadith)
    var source: ChosenHadithSource

    @Parameter(title: "Hadith")
    var hadith: ChosenHadithEntity?

    @Parameter(title: "Hadiths")
    var hadiths: [ChosenHadithEntity]?

    @Parameter(title: "Changes", default: .hour)
    var rotation: ChosenAyahRotation

    @Parameter(title: "Show Translation", default: true)
    var showTranslation: Bool

    /// As the Chosen Ayah widget: Edit Widget lists only what the chosen feed uses.
    static var parameterSummary: some ParameterSummary {
        Switch(\.$source) {
            Case(.oneHadith) {
                Summary {
                    \.$source
                    \.$hadith
                    \.$showTranslation
                }
            }
            Case(.myHadiths) {
                Summary {
                    \.$source
                    \.$hadiths
                    \.$rotation
                    \.$showTranslation
                }
            }
            DefaultCase {
                Summary {
                    \.$source
                    \.$rotation
                    \.$showTranslation
                }
            }
        }
    }
}

@available(iOS 17.0, *)
struct ChosenHadithProvider: AppIntentTimelineProvider {
    typealias Entry = QuranWidgetEntry
    typealias Intent = ChosenHadithConfigurationIntent

    func placeholder(in context: Context) -> QuranWidgetEntry { Self.sampleEntry }

    func snapshot(for configuration: Intent, in context: Context) async -> QuranWidgetEntry {
        guard !context.isPreview else { return Self.sampleEntry }
        return Self.entries(for: configuration, from: Date()).first ?? Self.sampleEntry
    }

    func timeline(for configuration: Intent, in context: Context) async -> Timeline<QuranWidgetEntry> {
        let entries = Self.entries(for: configuration, from: Date())
        // One Hadith changes only when the app moves its bookmarks (and reloads this); the rest take
        // turns on the clock, the Chosen Ayah widget's schedule.
        return Timeline(entries: entries, policy: configuration.source == .oneHadith ? .never : .atEnd)
    }

    static var sampleEntry: QuranWidgetEntry {
        HadithWidgetEntries.entry(HadithWidgetEntries.sample, kind: .chosenAyah,
                                  title: HadithWidgetEntries.sample.reference, icon: "bookmark.fill",
                                  date: Date(), fontName: nil, referenceLine: false)
    }

    static func entries(for configuration: Intent, from now: Date) -> [QuranWidgetEntry] {
        let snapshot = HadithWidgetStore.load()
        let bookmarks = snapshot?.bookmarks ?? []
        guard let newest = bookmarks.first else {
            return [HadithWidgetEntries.notice(String(localized: "Bookmark a hadith to show it here."),
                                               kind: .chosenAyah, title: String(localized: "Chosen Hadith"),
                                               icon: "bookmark")]
        }

        func entry(_ card: HadithWidgetSnapshot.Card, at date: Date) -> QuranWidgetEntry {
            // The header names the hadith; its symbol says where it came from.
            HadithWidgetEntries.entry(card, kind: .chosenAyah, title: card.reference,
                                      icon: configuration.source == .bookmarks ? "shuffle" : "bookmark.fill",
                                      date: date, fontName: snapshot?.arabicFontName, referenceLine: false,
                                      note: card.note, showTranslation: configuration.showTranslation)
        }

        let pool: [HadithWidgetSnapshot.Card]
        let shuffled: Bool
        switch configuration.source {
        case .oneHadith:
            let card = configuration.hadith.flatMap { snapshot?.bookmark($0.id) } ?? newest
            return [entry(card, at: now)]
        case .myHadiths:
            let picked = (configuration.hadiths ?? []).compactMap { snapshot?.bookmark($0.id) }
            pool = picked.isEmpty ? [newest] : picked
            shuffled = false
        case .bookmarks:
            pool = bookmarks
            shuffled = true
        }
        let step = configuration.rotation.step
        let slots = ChosenAyahSchedule.slots(from: now, count: step.timelineLength, step: step,
                                             fajrByDay: snapshot?.fajrByDay)
        let seed = ChosenAyahSchedule.seed("hadith|\(configuration.source.rawValue)|\(step.rawValue)")
        let picks = ChosenAyahSchedule.picks(from: pool, slots: slots.map(\.index), shuffled: shuffled, seed: seed)
        let entries = zip(slots, picks).map { entry($1, at: $0.start) }
        return entries.isEmpty ? [entry(newest, at: now)] : entries
    }
}

@available(iOS 17.0, *)
struct ChosenHadithWidget: Widget {
    let kind: String = HadithWidgetKind.chosen

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: ChosenHadithConfigurationIntent.self, provider: ChosenHadithProvider()) { entry in
            QuranWidgetEntryView(entry: entry)
        }
        .supportedFamilies(chosenAyahWidgetFamilies())
        .configurationDisplayName("Chosen Hadith")
        .description("A hadith from your bookmarks, a list that takes turns, or a random bookmark. Hold the widget and choose Edit Widget.")
        .disfavoredInCarPlay()
    }
}
#endif
