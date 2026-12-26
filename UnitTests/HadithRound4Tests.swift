import XCTest
@testable import iPhone

/// Round 4 of the Quran and Hadith consistency work (2026-12-13, "Hadith gets Quran-only features"):
/// the hadith widgets' snapshot, the hadith reminder targets, and the reminder config's decoding.
final class HadithWidgetSnapshotTests: XCTestCase {

    private func card(_ id: Int, note: String? = nil) -> HadithWidgetSnapshot.Card {
        HadithWidgetSnapshot.Card(slug: "bukhari", idInBook: id, reference: "Sahih al-Bukhari \(id)",
                                  arabic: "نص \(id)", english: "Text \(id)", note: note,
                                  link: "alislam://open?hadith=bukhari:id-\(id)")
    }

    /// The day's own card when the app wrote one for it.
    func testTheDailyCardIsTheDaysOwn() {
        var snapshot = HadithWidgetSnapshot()
        snapshot.daily = (0...6).map { HadithWidgetSnapshot.DayCard(day: 100 + $0, card: card($0 + 1)) }
        XCTAssertEqual(snapshot.dailyCard(for: 100)?.idInBook, 1)
        XCTAssertEqual(snapshot.dailyCard(for: 106)?.idInBook, 7)
    }

    /// A day past the cards the app left still gets one, and a different one each day, so a widget the
    /// app has not refreshed for a week keeps changing.
    func testADayPastTheWrittenOnesStillChanges() {
        var snapshot = HadithWidgetSnapshot()
        snapshot.daily = (0...6).map { HadithWidgetSnapshot.DayCard(day: 100 + $0, card: card($0 + 1)) }
        let later = (107...113).compactMap { snapshot.dailyCard(for: $0)?.idInBook }
        XCTAssertEqual(later.count, 7)
        XCTAssertEqual(Set(later).count, 7)
        XCTAssertNil(HadithWidgetSnapshot().dailyCard(for: 100))
    }

    /// The Chosen Hadith picker finds a bookmark by its "slug:id" id.
    func testABookmarkIsFoundByItsID() {
        var snapshot = HadithWidgetSnapshot()
        snapshot.bookmarks = [card(1), card(2, note: "Intentions")]
        XCTAssertEqual(snapshot.bookmark("bukhari:2")?.note, "Intentions")
        XCTAssertNil(snapshot.bookmark("muslim:2"))
        XCTAssertEqual(card(5).id, "bukhari:5")
    }

    /// What the app writes is what the widget reads.
    func testTheSnapshotRoundTrips() throws {
        var snapshot = HadithWidgetSnapshot()
        snapshot.daily = [HadithWidgetSnapshot.DayCard(day: 9, card: card(1))]
        snapshot.lastRead = card(3)
        snapshot.bookmarks = [card(4, note: "n")]
        snapshot.fajrByDay = ["2026-12-13": 1_765_600_000]
        snapshot.arabicFontName = "Amiri"
        snapshot.style = "Amiri|false"
        let decoded = try JSONDecoder().decode(HadithWidgetSnapshot.self, from: JSONEncoder().encode(snapshot))
        XCTAssertEqual(decoded, snapshot)
    }

    /// The days the app writes ahead are the days the widget's timeline walks.
    func testTheAppWritesAWeek() {
        XCTAssertEqual(HadithWidgetSnapshot.daysAhead, 6)
    }
}

final class HadithReminderTargetTests: XCTestCase {

    /// Every target survives the notification's userInfo and the saved reminder.
    func testEveryTargetRoundTrips() {
        let targets: [HadithReminderTarget] = [
            .tab, .daily, .lastRead, .book("muslim"),
            .hadith(slug: "muslim", reference: "8a"),
            // A row with no citation is "chapter:position": the colon is part of the reference.
            .hadith(slug: "malik", reference: "3:12"),
            .hadith(slug: "bukhari", reference: "id-3033"),
        ]
        for target in targets {
            XCTAssertEqual(HadithReminderTarget(encoded: target.encoded), target, target.encoded)
        }
    }

    func testGarbageIsNoTarget() {
        for text in ["", "book", "hadith:bukhari", "surah:2", "open"] {
            XCTAssertNil(HadithReminderTarget(encoded: text), text)
        }
    }

    /// A reminder opens the hadith only when it carries a target.
    func testAReminderOpensTheHadithOnlyWithATarget() {
        var reminder = CustomReminder()
        XCTAssertNil(reminder.hadithTarget)
        reminder.hadith = HadithReminderTarget.book("abudawud").encoded
        XCTAssertEqual(reminder.hadithTarget, .book("abudawud"))
        XCTAssertEqual(reminder.hadithTarget?.slug, "abudawud")
        XCTAssertNil(HadithReminderTarget.daily.slug)
    }

    /// A hadith reminder's notification carries the hadith target, never the Quran's.
    func testAHadithReminderNotificationCarriesItsTarget() {
        var reminder = CustomReminder()
        reminder.hadith = HadithReminderTarget.daily.encoded
        let content = ExtraRemindersStore.content(for: reminder, surah: nil)
        XCTAssertEqual(content.userInfo[ExtraRemindersStore.hadithTargetUserInfoKey] as? String, "daily")
        XCTAssertNil(content.userInfo[SunnahReminderStore.targetUserInfoKey])
        XCTAssertFalse(content.title.isEmpty)

        let quran = ExtraRemindersStore.content(for: CustomReminder(), surah: nil)
        XCTAssertNil(quran.userInfo[ExtraRemindersStore.hadithTargetUserInfoKey])
        XCTAssertEqual(quran.userInfo[SunnahReminderStore.targetUserInfoKey] as? String, "open")
    }
}

final class ReminderConfigDecodingTests: XCTestCase {

    /// A config saved before the hadith nudge existed decodes whole, with the nudge off. The
    /// synthesized decoder would have thrown on the missing keys and lost every setting with them.
    func testAnOlderConfigKeepsItsSettings() throws {
        let json = #"{"duaEnabled":true,"duaPerDay":3,"lastReadEnabled":true,"lastReadMinutes":1230,"streakEnabled":false,"streakMinutes":1260}"#
        let config = try JSONDecoder().decode(ExtraReminderConfig.self, from: Data(json.utf8))
        XCTAssertTrue(config.duaEnabled)
        XCTAssertEqual(config.duaPerDay, 3)
        XCTAssertTrue(config.lastReadEnabled)
        XCTAssertEqual(config.lastReadMinutes, 1230)
        XCTAssertFalse(config.hadithLastReadEnabled)
        XCTAssertEqual(config.hadithLastReadMinutes, 21 * 60)
    }

    func testTheHadithNudgeRoundTrips() throws {
        var config = ExtraReminderConfig()
        config.hadithLastReadEnabled = true
        config.hadithLastReadMinutes = 7 * 60
        let decoded = try JSONDecoder().decode(ExtraReminderConfig.self, from: JSONEncoder().encode(config))
        XCTAssertEqual(decoded, config)
    }

    /// A reminder saved before it could open the hadith decodes as a Quran reminder.
    func testAnOlderReminderOpensTheQuran() throws {
        let json = #"{"id":"a","label":"","minutes":1200,"surah":36,"enabled":true}"#
        let reminder = try JSONDecoder().decode(CustomReminder.self, from: Data(json.utf8))
        XCTAssertNil(reminder.hadith)
        XCTAssertEqual(reminder.target, .surah(36))
    }

    /// The hadith nudge takes three pending slots, like the Quran's.
    func testTheHadithNudgeIsCounted() throws {
        let suite = "UnitTests.HadithNudge.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        typealias Budget = Settings.SunnahReminderBudget
        defaults.set(try JSONSerialization.data(withJSONObject: ["lastReadEnabled": true, "hadithLastReadEnabled": true]),
                     forKey: Budget.extraKey)
        XCTAssertEqual(Budget.extraCount(in: defaults), 3 + 3)
    }

    /// Eight in the morning is eight on the clock, on the two days a year it moves as well.
    func testAReminderKeepsItsTimeWhenTheClocksChange() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        for (month, day) in [(3, 14), (11, 7), (6, 1)] {
            let eve = try XCTUnwrap(calendar.date(from: DateComponents(year: 2027, month: month, day: day, hour: 12)))
            let before = try XCTUnwrap(calendar.date(byAdding: .day, value: -1, to: eve))
            let fire = try XCTUnwrap(ExtraRemindersStore.fireDate(dayOffset: 1, minutes: 480, now: before, calendar: calendar))
            let parts = calendar.dateComponents([.month, .day, .hour, .minute], from: fire)
            XCTAssertEqual([parts.month, parts.day, parts.hour, parts.minute], [month, day, 8, 0])
        }
    }

    /// Many hadiths marked at once: one write, the newest first, notes and colors where they were asked for.
    @MainActor
    func testMarkingManyHadithsAtOnce() throws {
        let store = HadithUserData.shared
        let book = try XCTUnwrap(HadithCatalogBook.bySlug["nawawi40"])
        // Numbers no book has, so nothing the reader kept is touched.
        let numbers = [999_991, 999_992, 999_993]
        let hadiths = numbers.map {
            HadithBookData.Hadith(id: $0, idInBook: $0, chapterId: 1, arabic: "", english: .init(narrator: "", text: "T"))
        }
        defer { store.removeBookmarks(Set(numbers.map { "\(book.slug)|\($0)" })) }
        let kept = store.bookmarks.count

        store.setHighlight(nil, on: hadiths, in: book)
        XCTAssertEqual(store.bookmarks.count, kept, "taking a color away saves nothing")
        store.mark([hadiths[0]], in: book)
        store.setNote("  Together ", on: hadiths, in: book)
        XCTAssertEqual(store.bookmarks.count, kept + 3)
        XCTAssertEqual(store.bookmarks.prefix(3).map(\.idInBook), [999_993, 999_992, 999_991])
        XCTAssertTrue(numbers.allSatisfy { store.note(slug: book.slug, idInBook: $0) == "Together" })
        store.mark(hadiths, in: book)
        XCTAssertEqual(store.bookmarks.count, kept + 3, "already saved, not twice")
        XCTAssertEqual(store.note(slug: book.slug, idInBook: 999_992), "Together")
    }
}
