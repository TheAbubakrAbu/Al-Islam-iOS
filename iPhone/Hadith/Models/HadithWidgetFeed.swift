#if HAS_HADITH && os(iOS)
import Foundation

/// Writes the hadith widgets' snapshot (`HadithWidgetSnapshot`) and reloads the placed hadith widgets
/// whose card moved. The app's half of Hadith of the Day, Last Read Hadith and Chosen Hadith
/// (Abu, 2026-12-13, Round 4: "Hadith gets Quran-only features").
///
/// Callers name what moved (`refresh(_:)`): the day's pick, the last read, the bookmarks. Asks are
/// gathered for a moment and written together, one write at a time, and the text is read off the main
/// thread. A write renders only the part asked for, unless the reader's styling moved since the cards
/// were made (a new face, Hide Tashkeel), when it renders every card again.
@MainActor
enum HadithWidgetFeed {
    enum Part: Hashable {
        case daily, lastRead, bookmarks, all
        /// Nothing new: renders again only if the reader's styling moved (asked as the app leaves).
        case styling
    }

    /// How many bookmarks the Chosen Hadith widget can pick from, newest first. A card is a few hundred
    /// characters, so this many keeps the App Group write small.
    static let bookmarkLimit = 150
    private static let daysAhead = HadithWidgetSnapshot.daysAhead
    /// The longest Arabic and English a card keeps; the widgets show a few lines of either.
    private static let arabicLimit = 360
    private static let englishLimit = 320

    private static var pending: Set<Part> = []
    private static var debounce: Task<Void, Never>?
    private static var lastWrite: Task<Void, Never>?

    /// Ask for `part` to be written. Gathered for a moment, so a bookmark toggled twice or a reader
    /// moving through several hadiths writes once.
    static func refresh(_ part: Part) {
        guard Settings.isAppProcess else { return }
        pending.insert(part)
        debounce?.cancel()
        debounce = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            guard !Task.isCancelled else { return }
            let parts = pending
            pending = []
            let previous = lastWrite
            lastWrite = Task { @MainActor in
                await previous?.value
                await write(parts)
            }
        }
    }

    /// The reader's styling a card is rendered in, the language its reference is in, and the version whose books
    /// it was read from: cards are kept between writes, and an update can correct a hadith's text.
    private static var style: String {
        let settings = Settings.shared
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return "\(arabicFontName ?? "system")|\(settings.hideHadithTashkeel)|\(settings.arabicWriting.rawValue)|\(AppLanguage.code)|\(build)"
    }

    private static var arabicFontName: String? {
        let settings = Settings.shared
        return settings.hadithArabicWantsCustomFace ? settings.nonQuranArabicFontName : nil
    }

    private static func write(_ asked: Set<Part>) async {
        let store = HadithStore.shared
        let previous = HadithWidgetStore.load()
        var snapshot = previous ?? HadithWidgetSnapshot()
        let style = Self.style
        // A first write, or one after the styling moved, renders every card.
        let everything = asked.contains(.all) || previous == nil || previous?.style != style
        let hideTashkeel = Settings.shared.hideHadithTashkeel

        if everything || asked.contains(.daily) {
            let today = Settings.shared.dailyDayIndex()
            // Waits only on a resolve still to come; asking every time would start one, and a resolve
            // asks for this write.
            if !store.isDailyResolved { await store.prepareDailyHadith()?.value }
            let todayID = store.daily.map { "\($0.book.slug):\($0.hadith.idInBook)" }
            // The week ahead is fixed by the day, so it is rendered again only when today's card moved
            // (a new day, a shuffle) or the styling did.
            let current = snapshot.daily.first { $0.day == today }?.card.id
            if everything || current == nil || current != todayID || snapshot.daily.count < daysAhead + 1 {
                var picks: [(day: Int, book: HadithCatalogBook, hadith: HadithBookData.Hadith)] = []
                if let daily = store.daily {
                    picks.append((today, daily.book, daily.hadith))
                }
                for day in (today + 1)...(today + daysAhead) {
                    if let pick = await store.dailyPick(forDay: day) {
                        picks.append((day, pick.book, pick.hadith))
                    }
                }
                let rendered = await Task.detached(priority: .utility) {
                    picks.compactMap { pick in
                        render(book: pick.book, hadith: pick.hadith, note: nil, hideTashkeel: hideTashkeel)
                            .map { HadithWidgetSnapshot.DayCard(day: pick.day, card: $0) }
                    }
                }.value
                snapshot.daily = rendered
            }
        }

        if everything || asked.contains(.lastRead) {
            store.loadLastRead()
            var item: (book: HadithCatalogBook, hadith: HadithBookData.Hadith)?
            if let last = store.lastRead,
               let book = HadithCatalogBook.bySlug[last.slug],
               let data = store.book(book),
               let hadith = data.hadith(numbered: last.idInBook) {
                item = (book, hadith)
            }
            snapshot.lastRead = await Task.detached(priority: .utility) {
                item.flatMap { render(book: $0.book, hadith: $0.hadith, note: nil, hideTashkeel: hideTashkeel) }
            }.value
        }

        if everything || asked.contains(.bookmarks) {
            // Newest first, as `bookmarks` keeps them; the books open here are memory maps, and the
            // text of each is read off the main thread below.
            // The cards already made are kept, with the note as it is now (2026-12-26): each bookmark made, noted
            // or colored read up to 150 hadiths out of their books again.
            let wanted = Array(HadithUserData.shared.bookmarks.prefix(bookmarkLimit))
            var cards: [String: HadithWidgetSnapshot.Card] = [:]
            if !everything { for card in snapshot.bookmarks { cards[card.id] = card } }
            var missing: [(book: HadithCatalogBook, hadith: HadithBookData.Hadith)] = []
            for bookmark in wanted where cards["\(bookmark.slug):\(bookmark.idInBook)"] == nil {
                guard let book = HadithCatalogBook.bySlug[bookmark.slug],
                      let data = store.book(book),
                      let hadith = data.hadith(numbered: bookmark.idInBook) else { continue }
                missing.append((book, hadith))
            }
            let toRender = missing
            let made = await Task.detached(priority: .utility) {
                toRender.compactMap { render(book: $0.book, hadith: $0.hadith, note: nil, hideTashkeel: hideTashkeel) }
            }.value
            for card in made { cards[card.id] = card }
            snapshot.bookmarks = wanted.compactMap { bookmark in
                guard var card = cards["\(bookmark.slug):\(bookmark.idInBook)"] else { return nil }
                let note = bookmark.note?.trimmingCharacters(in: .whitespacesAndNewlines)
                card.note = note?.isEmpty == false ? note : nil
                return card
            }
            #if DEBUG
            NSLog("HADITH WIDGET CARDS made=%ld kept=%ld", made.count, snapshot.bookmarks.count - made.count)
            #endif
        }

        snapshot.fajrByDay = Settings.shared.fajrTable()
        snapshot.arabicFontName = arabicFontName
        snapshot.style = style
        guard snapshot != previous else { return }
        HadithWidgetStore.save(snapshot)

        // Only the placed kinds whose card moved; a new face or day boundary moves them all.
        let allMoved = previous == nil || previous?.arabicFontName != snapshot.arabicFontName
            || previous?.fajrByDay != snapshot.fajrByDay
        var kinds: [String] = []
        if allMoved || previous?.daily != snapshot.daily { kinds.append(HadithWidgetKind.daily) }
        if allMoved || previous?.lastRead != snapshot.lastRead { kinds.append(HadithWidgetKind.lastRead) }
        if allMoved || previous?.bookmarks != snapshot.bookmarks { kinds.append(HadithWidgetKind.chosen) }
        Settings.reloadWidgetKinds(kinds)
    }

    /// One hadith as a widget card: the narration's own words in Arabic (the chain cut off where the
    /// chain index knows it ends), tashkeel as the reader shows it, the English text without its
    /// narrator line, and the app's link to the row. Nil when the row has no text at all.
    nonisolated static func render(book: HadithCatalogBook, hadith: HadithBookData.Hadith,
                                   note: String?, hideTashkeel: Bool) -> HadithWidgetSnapshot.Card? {
        let text = hadith.allText
        var arabic = text.arabic
        if let cut = HadithChainStore.shared.matnStart(slug: book.slug, idInBook: hadith.idInBook, arabic: arabic),
           let parts = HadithChainCut.split(arabic, at: cut, spans: []),
           !parts.matn.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            arabic = parts.matn
        }
        arabic = HadithTashkeel.pictured(arabic, hideTashkeel: hideTashkeel)
        arabic = arabic.trimmingCharacters(in: .whitespacesAndNewlines)
        var english = text.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if english.isEmpty { english = text.narrator.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard !arabic.isEmpty || !english.isEmpty else { return nil }
        let trimmedNote = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        return HadithWidgetSnapshot.Card(
            slug: book.slug,
            idInBook: hadith.idInBook,
            reference: book.displayReference(hadith.displayNumber),
            arabic: clipped(arabic, to: arabicLimit),
            english: clipped(english, to: englishLimit),
            note: trimmedNote?.isEmpty == false ? trimmedNote : nil,
            link: AppLink.hadith(slug: book.slug, reference: "id-\(hadith.idInBook)").schemeURL?.absoluteString ?? ""
        )
    }

    nonisolated private static func clipped(_ text: String, to limit: Int) -> String {
        guard text.count > limit else { return text }
        return String(text.prefix(limit)).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }
}
#endif
