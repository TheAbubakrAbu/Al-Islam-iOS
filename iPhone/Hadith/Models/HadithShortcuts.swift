#if HAS_HADITH && os(iOS)
import AppIntents
import Foundation

// The hadith's Siri and Shortcuts actions (Abu, 2026-12-13, Round 4 of the Quran and Hadith
// consistency work: "Hadith gets Quran-only features"). The Quran has Open Surah, Random Surah and
// the like; the hadith gets their twins. Hadith of the Day has a spoken phrase (the tenth and last
// App Shortcut a provider may list, `AppShortcutsRoot`); the other three are actions in the
// Shortcuts app, where a person can still give them a phrase of their own.
//
// Every one opens the app at the hadith through `AppNavigation`, the road a shared link takes.

/// One collection, as the Open Hadith action asks for it.
@available(iOS 16.0, *)
struct HadithBookEntity: AppEntity, Identifiable {
    let id: String
    let title: String

    static var typeDisplayRepresentation: TypeDisplayRepresentation { "Collection" }
    static var defaultQuery = HadithBookQuery()

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(title)") }

    init(_ book: HadithCatalogBook) {
        id = book.slug
        title = book.displayTitle
    }
}

@available(iOS 16.0, *)
struct HadithBookQuery: EntityQuery, EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [HadithBookEntity] {
        identifiers.compactMap { HadithCatalogBook.bySlug[$0].map(HadithBookEntity.init) }
    }

    /// The shelf, in its order.
    func suggestedEntities() async throws -> [HadithBookEntity] {
        HadithCatalogBook.all.map(HadithBookEntity.init)
    }

    /// A collection by any of its names: the English and Arabic titles, the shown title, the slug and
    /// the catalog's aliases ("Bukhari", "Abu Dawood"), ignoring case and accents.
    func entities(matching string: String) async throws -> [HadithBookEntity] {
        let folded = Self.fold(string)
        guard !folded.isEmpty else { return try await suggestedEntities() }
        return HadithCatalogBook.all.filter { book in
            ([book.englishTitle, book.arabicTitle, book.displayTitle, book.slug] + book.aliases)
                .contains { Self.fold($0).contains(folded) }
        }
        .map(HadithBookEntity.init)
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// Opens today's Hadith of the Day: the one the Hadith tab's card shows.
@available(iOS 16.0, *)
struct HadithOfTheDayAppIntent: AppIntent {
    static var title: LocalizedStringResource = "Hadith of the Day"
    static var description = IntentDescription("Opens today's hadith in the Hadith tab.")
    static var openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AppLinkRouter.closeWhatIsOpen()
        let store = HadithStore.shared
        if !store.isDailyResolved { await store.prepareDailyHadith()?.value }
        if let daily = store.daily {
            AppNavigation.shared.openHadith(slug: daily.book.slug, idInBook: daily.hadith.idInBook)
        } else {
            AppNavigation.shared.pendingTab = "hadith"
        }
        return .result()
    }
}

/// Opens one hadith by its collection and the number readers cite ("1", "8a").
@available(iOS 16.0, *)
struct OpenHadithAppIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Hadith"
    static var description = IntentDescription("Opens a hadith by its collection and number, such as Sahih al-Bukhari 1.")
    static var openAppWhenRun = true
    static var parameterSummary: some ParameterSummary { Summary("Open \(\.$book) \(\.$number)") }

    @Parameter(title: "Collection", requestValueDialog: IntentDialog("Which collection?"))
    var book: HadithBookEntity

    @Parameter(title: "Number", requestValueDialog: IntentDialog("Which hadith number?"))
    var number: String

    @MainActor
    func perform() async throws -> some IntentResult {
        // The shared link's road: a number the book does not have opens the book itself.
        AppLinkRouter.open(.hadith(slug: book.id, reference: number.normalizingArabicIndicDigitsToWestern.trimmingCharacters(in: .whitespacesAndNewlines)))
        return .result()
    }
}

/// Opens a random short hadith, from the pool Hadith of the Day picks from.
@available(iOS 16.0, *)
struct RandomHadithAppIntent: AppIntent {
    static var title: LocalizedStringResource = "Random Hadith"
    static var description = IntentDescription("Opens a random short hadith from any collection.")
    static var openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AppLinkRouter.closeWhatIsOpen()
        if let pick = await HadithStore.shared.randomHadith() {
            AppNavigation.shared.openHadith(slug: pick.book.slug, idInBook: pick.hadith.idInBook)
        } else {
            AppNavigation.shared.pendingTab = "hadith"
        }
        return .result()
    }
}

/// Opens the hadith last read, across every collection: the Hadith tab's Last Read.
@available(iOS 16.0, *)
struct ContinueReadingHadithAppIntent: AppIntent {
    static var title: LocalizedStringResource = "Continue Reading Hadith"
    static var description = IntentDescription("Opens the hadith you last read.")
    static var openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AppLinkRouter.closeWhatIsOpen()
        let store = HadithStore.shared
        store.loadLastRead()
        if let last = store.lastRead {
            AppNavigation.shared.openHadith(slug: last.slug, idInBook: last.idInBook)
        } else {
            AppNavigation.shared.pendingTab = "hadith"
        }
        return .result()
    }
}
#endif
