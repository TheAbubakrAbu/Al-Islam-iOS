#if HAS_HADITH
import Foundation

// MARK: - The hadith widgets' shared data
//
// Abu, 2026-12-13 (Round 4 of the Quran and Hadith consistency work: "Hadith gets Quran-only
// features"): the Quran has Ayah of the Day, Last Read Ayah and Chosen Ayah widgets, and the hadith
// gets the same three. The app writes every card here fully rendered (the narration without its
// chain, tashkeel as the reader shows it, the face the Hadith tab reads in), so the widget extension
// never opens a hadith pack: it only picks a card and draws it with the Quran widgets' own view.
//
// Compiled into the app (which writes it, `HadithWidgetFeed`) and the widget extension (which reads
// it, HadithWidgets.swift). Its own App Group key, beside the Quran's, so a reading session in one
// never re-encodes the other.
struct HadithWidgetSnapshot: Codable, Equatable {
    /// Days of Hadith of the Day the app writes past today, and the widget's timeline carries.
    static let daysAhead = 6

    struct Card: Codable, Equatable {
        let slug: String
        let idInBook: Int
        /// The reference as the reader prints it ("Sahih al-Bukhari 1").
        let reference: String
        /// The narration's own words: the chain is cut off when the chain index knows where it ends.
        let arabic: String
        /// The English text, without its "Narrated ..." line (the reference already says whose it is).
        let english: String
        /// The bookmark's note, for the Chosen Hadith widget.
        var note: String?
        /// The app's own link to the hadith (`AppLink.schemeURL`), so a tap opens it.
        let link: String

        /// "bukhari:1": what the Chosen Hadith picker stores.
        var id: String { "\(slug):\(idInBook)" }
    }

    /// One day's Hadith of the Day, under the app's daily index (`DailyRollover`).
    struct DayCard: Codable, Equatable {
        let day: Int
        let card: Card
    }

    /// Hadith of the Day for today and the days after it, so the widget turns over at Fajr on a day
    /// the app is not opened.
    var daily: [DayCard] = []
    /// The hadith last read, across every book.
    var lastRead: Card?
    /// The bookmarks, newest first (`HadithWidgetFeed.bookmarkLimit` of them), for Chosen Hadith.
    var bookmarks: [Card] = []
    /// Fajr for the coming days keyed by calendar day, so the daily card turns when the app's does.
    var fajrByDay: [String: TimeInterval]?
    /// The face the Hadith tab reads Arabic in, when it is a custom one; nil for the system face.
    var arabicFontName: String?
    /// The reader's styling the cards were rendered in (`HadithWidgetFeed.style`): when it moves,
    /// every card is rendered again.
    var style: String?

    /// The day's card: the app's own pick for that day, else one of the cards it left, taking turns
    /// by day, so a widget not refreshed for a week still changes every day.
    func dailyCard(for day: Int) -> Card? {
        if let exact = daily.first(where: { $0.day == day }) { return exact.card }
        guard !daily.isEmpty else { return nil }
        return daily[((day % daily.count) + daily.count) % daily.count].card
    }

    /// One bookmark's card by its id ("bukhari:1").
    func bookmark(_ id: String) -> Card? {
        bookmarks.first { $0.id == id }
    }
}

enum HadithWidgetStore {
    private static let key = "hadithWidgetSnapshot"
    static let defaults: UserDefaults? = UserDefaults(suiteName: AppIdentifiers.appGroupSuiteName)

    /// Decoded once per distinct blob: the three hadith widgets ask together after every reload.
    private static let decoder = JSONDecoder()
    private static let memoLock = NSLock()
    nonisolated(unsafe) private static var memo: (data: Data, snapshot: HadithWidgetSnapshot?)?

    static func load() -> HadithWidgetSnapshot? {
        guard let data = defaults?.data(forKey: key) else { return nil }
        memoLock.lock()
        if let memo, memo.data == data { memoLock.unlock(); return memo.snapshot }
        memoLock.unlock()
        let snapshot = try? decoder.decode(HadithWidgetSnapshot.self, from: data)
        memoLock.lock(); memo = (data, snapshot); memoLock.unlock()
        return snapshot
    }

    static func save(_ snapshot: HadithWidgetSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults?.set(data, forKey: key)
    }
}

/// The hadith widgets' kinds, named once for the app's reloads and the extension's registrations.
enum HadithWidgetKind {
    static let daily = "HadithOfTheDayWidget"
    static let lastRead = "LastReadHadithWidget"
    static let chosen = "ChosenHadithWidget"
}
#endif
