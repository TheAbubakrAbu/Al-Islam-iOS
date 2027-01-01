import XCTest
@testable import iPhone

/// What the planner hands out each day (Abu, 2026-12-29): a day's reading by name, equal by pages, ticked off by
/// surah, page or juz, and the daily reminder that names it.
@MainActor
final class PlannerPortionTests: XCTestCase {
    private var quran: [Surah] { QuranData.shared.quran }
    private var settings: Settings { .shared }
    private var saved: (khatm: Data, revision: Data, read: Data, revised: Data, riwayah: String) = (Data(), Data(), Data(), Data(), "")

    override func setUp() async throws {
        try await super.setUp()
        await QuranData.shared.waitUntilLoaded()
        saved = (settings.quranPlanData, settings.quranRevisionPlanData, settings.khatmCompletedAyahsData, settings.quranRevisionRevisedData,
                 settings.displayQiraah)
        if !settings.isHafsDisplay { settings.displayQiraah = "" }
        settings.quranPlan = nil
        settings.quranRevisionPlan = nil
        settings.resetRevisionProgress()
        settings.resetAllKhatmProgress()
    }

    override func tearDown() async throws {
        settings.resetRevisionProgress()
        settings.resetAllKhatmProgress()
        settings.quranPlanData = saved.khatm
        settings.quranRevisionPlanData = saved.revision
        settings.khatmCompletedAyahsData = saved.read
        settings.quranRevisionRevisedData = saved.revised
        settings.loadKhatmProgressCacheFromStorage()
        settings.reloadRevisionProgressCacheFromStorage()
        if settings.displayQiraah != saved.riwayah { settings.displayQiraah = saved.riwayah }
        try await super.tearDown()
    }

    // MARK: Plans to test with

    private func day(_ days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: days, to: Calendar.current.startOfDay(for: Date()))!
    }

    private func revise(_ scope: QuranRevisionPlan.Scope, every days: Int, startedDaysAgo ago: Int = 0) {
        settings.quranRevisionPlan = QuranRevisionPlan(scope: scope, cycleDays: days, startDate: day(-ago), cycleStartDate: day(-ago), cyclesCompleted: 0,
                                                       dayKey: QuranPlan.dayKey(for: Date()), dayStartRevised: 0, carriedToday: 0, history: [:],
                                                       revisedBeforeToday: [])
        settings.settleQuranRevisionPlan(quran: quran)
    }

    private func khatm(in days: Int? = nil, pages: Int? = nil, startedDaysAgo ago: Int = 0) {
        let read = settings.khatmCompletedAyahCount
        settings.quranPlan = QuranPlan(startDate: day(-ago), endDate: days.map { day($0 - ago - 1) }, ayahsPerDay: nil,
                                       dayKey: QuranPlan.dayKey(for: Date()), dayStartCompleted: read, startCompleted: read, history: [:],
                                       pagesPerDay: pages, startPages: KhatmLength.now(quran))
        settle()
    }

    private func settle() { settings.settlePlanner() }
    private func today(_ kind: PlannerKind) -> PlannerToday { PlannerToday(kind, quran: quran)! }
    private func names(_ refs: [PlannerBook.Ref]) -> String { PlannerWords.names(refs, quran: quran) }
    private func name(_ surah: Int) -> String { quran.first { $0.id == surah }!.displayName }
    private func pages(_ refs: [PlannerBook.Ref]) -> Double { PlannerBook.length(refs) }

    private func whole(_ surahs: Int...) -> [PlannerBook.Ref] { PlannerBook.all(quran).filter { surahs.contains($0.surahID) } }

    /// The last ayah of a surah or of a page.
    private func isAtAnEnd(_ ref: PlannerBook.Ref) -> Bool {
        let all = PlannerBook.all(quran), index = all.firstIndex { $0.key == ref.key }!
        guard index + 1 < all.count else { return true }
        return all[index + 1].surahID != ref.surahID || all[index + 1].page != ref.page
    }

    // MARK: The lengths

    func testTheAyahsAddUpToTheMushaf() {
        let all = PlannerBook.all(quran)
        XCTAssertEqual(all.count, 6236)
        XCTAssertEqual(pages(all), 604, accuracy: 0.001)
        for (page, refs) in Dictionary(grouping: all, by: \.page) { XCTAssertEqual(pages(refs), 1, accuracy: 0.0001, "page \(page ?? 0)") }
        XCTAssertEqual(PlannerBook.ayahCount(of: 2, quran: quran), 286)
        XCTAssertEqual(PlannerBook.refs([78_002, 78_001, 999_999], quran: quran).map(\.key), [78_001, 78_002])
        // A hundred ayahs are not a hundred ayahs: the reason a day is measured in pages.
        XCTAssertGreaterThan(pages(Array(all.prefix(107).dropFirst(7))), pages(Array(all.filter { $0.juz == 30 }.prefix(100))) * 3)
    }

    // MARK: The days

    /// A khatm in 30 and in 60 days, and revisions of a juz and of five: every ayah once, each day near its share, and
    /// a day ends where a surah or a page does.
    func testDaysAreEqualAndEndWhereAReaderStops() {
        for days in [7, 30, 60, 120] {
            khatm(in: days)
            let all = [PlannerDay(date: Date(), refs: today(.khatm).refs)] + PlannerKind.khatm.comingDays(quran)
            XCTAssertEqual(all.count, days, "a khatm in \(days) days")
            XCTAssertEqual(all.flatMap(\.refs).map(\.key), PlannerBook.all(quran).map(\.key), "every ayah once, in order")
            let share = 604 / Double(days)
            for (index, day) in all.enumerated() {
                XCTAssertEqual(pages(day.refs) / share, 1, accuracy: 0.4, "day \(index + 1) of \(days): \(names(day.refs))")
                XCTAssertTrue(isAtAnEnd(day.refs.last!), "day \(index + 1) of \(days) stops inside a page: \(names(day.refs))")
            }
        }
        for (scope, days) in [(QuranRevisionPlan.Scope.juzRange(from: 30, to: 30), 7), (.juzRange(from: 26, to: 30), 10), (.surahs([2]), 14)] {
            settings.resetRevisionProgress()
            revise(scope, every: days)
            let all = [PlannerDay(date: Date(), refs: today(.revision).refs)] + PlannerKind.revision.comingDays(quran)
            XCTAssertEqual(all.count, days)
            XCTAssertEqual(all.flatMap(\.refs).map(\.key), QuranRevisionMath.ayahs(in: scope, quran: quran).map(\.key))
            for day in all { XCTAssertTrue(isAtAnEnd(day.refs.last!), names(day.refs)) }
        }
    }

    /// Juz 30 in a week, as its reader sees it.
    func testJuzThirtyInAWeek() {
        revise(.juzRange(from: 30, to: 30), every: 7)
        let all = [today(.revision).refs] + PlannerKind.revision.comingDays(quran).map(\.refs)
        XCTAssertTrue(all.allSatisfy { (2.7...3.8).contains(pages($0)) }, "about three pages each")
        XCTAssertEqual(names(all[0]), "\(name(78)) and \(name(79))")
        XCTAssertEqual(PlannerWords.pages(all[0]), "pages 582 to 584")
    }

    func testAPageADayIsAPageADay() {
        khatm(pages: 1)
        for day in PlannerKind.khatm.comingDays(quran, limit: 40) {
            XCTAssertEqual(pages(day.refs), 1, accuracy: 0.3, names(day.refs))
        }
        // Less than a page a day still moves.
        XCTAssertGreaterThan(PlannerPortions.cut(PlannerBook.all(quran).dropFirst(200), share: 0.2), 0)
        XCTAssertEqual(PlannerPortions.cut([], share: 3), 0)
        XCTAssertEqual(PlannerPortions.cut(PlannerBook.all(quran).suffix(20), share: 30), 20, "more than there is takes what there is")
    }

    /// Reading today's part of a fixed pace does not move the last day, and neither does half of it.
    func testReadingTodaysPartDoesNotMoveTheFinish() {
        khatm(pages: 10)
        let finish = PlannerKind.khatm.comingDays(quran).last!.date, part = today(.khatm).refs.map(\.key)
        PlannerKind.khatm.mark(Array(part.prefix(20)))
        settle()
        XCTAssertEqual(PlannerKind.khatm.comingDays(quran).last!.date, finish)
        PlannerKind.khatm.mark(part)
        settle()
        XCTAssertEqual(PlannerKind.khatm.comingDays(quran).last!.date, finish)
    }

    /// A week away: the revision asks for two days' worth at most, where it asked for the whole set.
    func testAMissedWeekIsNotAskedForAtOnce() {
        revise(.juzRange(from: 26, to: 30), every: 10, startedDaysAgo: 30)
        XCTAssertGreaterThan(settings.quranRevisionPlan!.daysOverdue(), 0)
        let usual = pages(QuranRevisionMath.ayahs(in: .juzRange(from: 26, to: 30), quran: quran)) / 10
        XCTAssertEqual(pages(today(.revision).refs), usual * 2, accuracy: usual * 0.5)
        XCTAssertFalse(PlannerKind.revision.comingDays(quran).isEmpty)

        // A khatm's date is a promise until it passes, and then its own pace goes on.
        khatm(in: 30, startedDaysAgo: 28)
        XCTAssertEqual(pages(today(.khatm).refs), 302, accuracy: 30, "two days left for all of it")
        settings.quranPlan = nil
        khatm(in: 30, startedDaysAgo: 45)
        XCTAssertEqual(pages(today(.khatm).refs), 604.0 / 30, accuracy: 6)
    }

    /// A plan from an older version, or from a phone on one: its ayahs a day are read as pages.
    func testAnOldPlanKeepsItsPace() throws {
        let old = #"{"startDate":0,"ayahsPerDay":104,"dayKey":"2026-12-20","dayStartCompleted":3,"startCompleted":0}"#
        let decoded = try Settings.decoder.decode(QuranPlan.self, from: Data(old.utf8))
        XCTAssertEqual(decoded.dailyPages, 10.07, accuracy: 0.01)
        XCTAssertNil(decoded.portion)
        settings.quranPlan = decoded
        settle()
        XCTAssertEqual(settings.quranPlan?.portion?.day, QuranPlan.dayKey(for: Date()))
        XCTAssertEqual(settings.quranPlan?.startPages ?? -1, 0, accuracy: 0.001)
        XCTAssertEqual(pages(today(.khatm).refs), 10, accuracy: 3)
    }

    // MARK: The day itself

    /// The list is made once: what is done stays on it, ticked, and what is read elsewhere does not change it.
    func testTheDaysListHoldsStill() {
        revise(.juzRange(from: 30, to: 30), every: 7)
        let list = today(.revision).refs
        PlannerKind.revision.mark(whole(78).map(\.key))
        settings.noteRevisionAyahRead(surah: 100, ayah: 1)
        settle()
        XCTAssertEqual(today(.revision).refs, list)
        XCTAssertEqual(today(.revision).done.count, 40)
        XCTAssertFalse(today(.revision).isDone)
        XCTAssertEqual(today(.revision).left.first?.key, 79_001)

        var publishes = 0
        let sink = settings.objectWillChange.sink { publishes += 1 }
        settle()
        sink.cancel()
        XCTAssertEqual(publishes, 0, "a plan that is up to date is not written again")
    }

    func testTicksBySurahByPageAndByJuz() {
        revise(.juzRange(from: 29, to: 30), every: 4)
        // From al-Mursalat to an-Naba: two juz in one list.
        PlannerKind.revision.mark(QuranRevisionMath.ayahs(in: .juzRange(from: 29, to: 29), quran: quran).filter { $0.surahID < 77 }.map(\.key))
        settings.quranRevisionPlan?.portion = nil
        settings.settleQuranRevisionPlan(quran: quran)
        let refs = PlannerBook.refs(whole(77, 78).map(\.key), quran: quran)
        settings.quranRevisionPlan?.portion = PlannerPortion(day: QuranPlan.dayKey(for: Date()), runs: AyahRuns.runs(of: refs.map(\.key)))

        let surahs = PlannerItem.items(refs, by: .surah, quran: quran)
        XCTAssertEqual(surahs.map(\.name), ["77. \(name(77))", "78. \(name(78))"])
        // English shows "āyahs".
        XCTAssertEqual(surahs.map { $0.holds.folding(options: .diacriticInsensitive, locale: nil).replacingOccurrences(of: "\u{00A0}", with: " ") },
                       ["Pages 580 to 581", "Pages 582 to 583"])
        let pages = PlannerItem.items(refs, by: .page, quran: quran)
        XCTAssertEqual(pages.map(\.number), [580, 581, 582, 583])
        XCTAssertEqual(pages.flatMap(\.keys), refs.map(\.key))
        let juz = PlannerItem.items(refs, by: .juz, quran: quran)
        XCTAssertEqual(juz.map(\.number), [29, 30])
        XCTAssertEqual(juz.map(\.keys), surahs.map(\.keys))

        // A page, then the surah it is part of, then the juz: each finishes what the one before left.
        PlannerKind.revision.mark(pages[2].keys)
        XCTAssertEqual(today(.revision).done, Set(pages[2].keys))
        PlannerKind.revision.mark(surahs[1].keys)
        XCTAssertEqual(today(.revision).done, Set(surahs[1].keys))
        PlannerKind.revision.mark(juz[0].keys)
        XCTAssertTrue(today(.revision).isDone)
        // And back.
        XCTAssertNotNil(PlannerKind.revision.unmark(pages[0].keys))
        XCTAssertEqual(today(.revision).left.map(\.key), pages[0].keys)
    }

    /// Reading the last of the set: today stays done, the next cycle is tomorrow's, and an untick opens the old one again.
    func testFinishingTheSetLeavesTodayDone() {
        let scope = QuranRevisionPlan.Scope.surahs([112, 113, 114])
        revise(scope, every: 1)
        let list = today(.revision).refs
        XCTAssertEqual(list.count, 15)
        PlannerKind.revision.mark(list.map(\.key))
        settle()
        XCTAssertEqual(settings.quranRevisionPlan?.cyclesCompleted, 1)
        XCTAssertTrue(today(.revision).isDone)
        XCTAssertEqual(today(.revision).refs, list)
        XCTAssertEqual(settings.quranRevisionPlan?.daysOverdue(on: day(1)), 0, "tomorrow is its first day, not a day late")
        XCTAssertEqual(PlannerKind.revision.comingDays(quran).map(\.refs), [list], "all of it again tomorrow")
        settle()
        XCTAssertEqual(settings.quranRevisionPlan?.cyclesCompleted, 1)

        let undo = PlannerKind.revision.unmark(whole(113).map(\.key))
        settle()
        XCTAssertEqual(settings.quranRevisionPlan?.cyclesCompleted, 0)
        XCTAssertEqual(today(.revision).left.map(\.key), whole(113).map(\.key))
        XCTAssertEqual(settings.quranRevisionPlan?.cycleStartDate, day(0))
        undo?()
        settle()
        XCTAssertEqual(settings.quranRevisionPlan?.cyclesCompleted, 1)
        XCTAssertTrue(today(.revision).isDone)
    }

    func testTomorrowsCanBeReadToday() {
        khatm(in: 30)
        let first = today(.khatm).refs, second = PlannerKind.khatm.comingDays(quran, limit: 1)[0].refs
        PlannerKind.khatm.mark(first.map(\.key))
        settle()
        XCTAssertEqual(PlannerKind.khatm.comingDays(quran, limit: 1)[0].refs, second)
        PlannerKind.khatm.addTomorrow(quran)
        XCTAssertEqual(today(.khatm).refs, first + second)
        XCTAssertEqual(today(.khatm).left, second)

        // The next cycle's first day, on the evening the last one was finished.
        revise(.surahs([112, 113, 114]), every: 1)
        PlannerKind.revision.mark(today(.revision).refs.map(\.key))
        settle()
        PlannerKind.revision.addTomorrow(quran)
        XCTAssertEqual(today(.revision).done, [])
        XCTAssertEqual(today(.revision).refs.count, 15)
    }

    /// Changing the goal in the middle of the day keeps what is done of it and asks for the rest of the new share.
    func testChangingTheGoalKeepsWhatIsDone() {
        khatm(pages: 5)
        let read = Array(today(.khatm).refs.map(\.key).prefix(15))
        PlannerKind.khatm.mark(read)
        settings.quranPlan?.pagesPerDay = 20
        PlannerKind.khatm.remakePortion(quran)
        XCTAssertEqual(today(.khatm).done, Set(read))
        XCTAssertEqual(pages(today(.khatm).refs), 20, accuracy: 4)
        settings.quranPlan?.pagesPerDay = 1
        PlannerKind.khatm.remakePortion(quran)
        XCTAssertTrue(today(.khatm).isDone, "more than a page is read already")
    }

    /// The khatm started over with its plan running: today begins at al-Fatihah, not where it was.
    func testAResetBeginsAtTheBeginning() {
        PlannerKind.khatm.mark(PlannerBook.all(quran).prefix(3000).map(\.key))
        khatm(in: 30)
        XCTAssertGreaterThan(today(.khatm).refs[0].surahID, 20)
        settings.resetAllKhatmProgress()
        settle()
        XCTAssertEqual(today(.khatm).refs[0].key, 1_001)
        XCTAssertEqual(settings.quranPlan?.startPages ?? -1, 0, accuracy: 0.001)
    }

    // MARK: In words

    func testTheWords() {
        let all = PlannerBook.all(quran)
        XCTAssertEqual(names(whole(78)), name(78))
        XCTAssertEqual(names(whole(78, 79)), "\(name(78)) and \(name(79))")
        XCTAssertEqual(names(whole(78, 79, 80)), "\(name(78)), \(name(79)) and \(name(80))")
        XCTAssertEqual(names(whole(81, 82, 83, 84)), "\(name(81)) to \(name(84))")
        XCTAssertEqual(names(whole(36, 55, 67, 112)), "\(name(36)), \(name(55)) and 2 more")
        // A part of a surah is named by its surah (2027-01-01); from which ayah is the small line's.
        func edges(_ keys: ClosedRange<Int>) -> String? { PlannerWords.edges(all.filter { keys.contains($0.key) }, quran: quran) }
        XCTAssertEqual(names(all.filter { $0.surahID == 2 && (142...202).contains($0.ayahID) }), name(2))
        XCTAssertEqual(edges(2_142...2_202), "From ayah 142 to ayah 202")
        XCTAssertEqual(edges(2_282...2_282)?.folding(options: .diacriticInsensitive, locale: nil), "Ayah 282")
        XCTAssertEqual(edges(11_006...11_123), "From ayah 6")
        XCTAssertEqual(edges(2_001...2_141), "Up to ayah 141")
        XCTAssertEqual(edges(11_006...12_004), "From \(name(11)) 11:6 to \(name(12)) 12:4")
        XCTAssertNil(edges(78_001...79_046))
        XCTAssertEqual(PlannerWords.line(whole(78)).replacingOccurrences(of: "\u{00A0}", with: " "), "Pages 582 to 583 · 2 pages")
        XCTAssertEqual(PlannerWords.line(whole(112)).replacingOccurrences(of: "\u{00A0}", with: " "), "Page 604")
        // Round the end: An-Nas, then Al-Fatihah, in the order they are read.
        XCTAssertEqual(names(whole(112, 113, 114) + whole(1, 2)), "\(name(112)) to \(name(2))")
        XCTAssertEqual(PlannerWords.pages(whole(114) + whole(1)), "pages 604 and 1")
        XCTAssertEqual(PlannerWords.pages(whole(78)), "pages 582 to 583")
        XCTAssertEqual(PlannerWords.pages(whole(112)), "page 604")
        // Surahs that are apart: which pages, not how many (2026-12-31).
        XCTAssertEqual(PlannerWords.pages(whole(1, 112)), "pages 1 and 604")
        XCTAssertEqual(PlannerWords.pages(whole(36, 55, 56, 67)), "pages 440 to 445, 531 to 537 and 562 to 564")
        XCTAssertEqual(PlannerWords.pages(whole(36, 55, 67, 112)), "pages 440 to 445, 531 to 534, 562 to 564 and 604")
        XCTAssertEqual(PlannerWords.pages(whole(36, 55, 67, 112), most: 3), "pages 440 to 445, 531 to 534 and 4 more")
        XCTAssertEqual(PlannerWords.wholePages(whole(36, 67)), "pages\u{00A0}440\u{00A0}to\u{00A0}445 and 562\u{00A0}to\u{00A0}564", "a stretch never breaks")
        XCTAssertEqual(PlannerWords.day(day(1)), "Tomorrow")
    }

    // MARK: The reminder

    private func upcoming(at hour: Int) -> [QuranPlannerReminder.Next] {
        QuranPlannerReminder.upcoming(minutes: 18 * 60, quran: quran, now: Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: Date())!)
    }

    func testTheReminderNamesTheReading() {
        revise(.juzRange(from: 30, to: 30), every: 7)
        let morning = upcoming(at: 9)
        XCTAssertEqual(Set(morning.map(\.message.weekday)), Set(1...7), "one for each weekday")
        XCTAssertEqual(morning[0].message.title, "Today's Revision")
        XCTAssertEqual(morning[0].message.body, "\(name(78)) and \(name(79)), pages 582 to 584.")
        XCTAssertEqual(morning[0].message.revision, [78_001, 78_040, 79_001, 79_046])
        // Not opened tomorrow: it still begins where today does, with a little more a day to catch up.
        XCTAssertTrue(morning[1].message.body.hasPrefix(name(78)), morning[1].message.body)

        PlannerKind.revision.mark(whole(78).map(\.key))
        XCTAssertEqual(upcoming(at: 9)[0].message.body, "Still to revise: \(name(79)), pages 583 to 584.")

        PlannerKind.revision.mark(whole(79).map(\.key))
        settle()
        let done = upcoming(at: 9)
        XCTAssertEqual(done.count, 6, "nothing more today")
        XCTAssertTrue(Calendar.current.isDateInTomorrow(done[0].date))
        let tomorrow = PlannerKind.revision.comingDays(quran, limit: 1)[0].refs
        XCTAssertEqual(done[0].message.body, "\(names(tomorrow)), \(PlannerWords.pages(tomorrow)).", "tomorrow's, as Coming Up says it")
        // Past its time, today's weekday is next week's.
        XCTAssertEqual(upcoming(at: 20).count, 7)
        XCTAssertEqual(Calendar.current.dateComponents([.day], from: Date(), to: upcoming(at: 20).last!.date).day.map { $0 >= 6 }, true)
    }

    func testTheReminderSpeaksForBothPlans() {
        XCTAssertEqual(upcoming(at: 9), [], "no plan, nothing to say")
        khatm(in: 30)
        XCTAssertEqual(upcoming(at: 9)[0].message.title, "Today's Reading")
        revise(.surahs([112, 113, 114]), every: 7)
        let both = upcoming(at: 9)[0].message
        XCTAssertEqual(both.title, "Today's Reading and Revision")
        let lines = both.body.split(separator: "\n")
        XCTAssertEqual(lines.count, 2)
        XCTAssertTrue(lines[0].hasPrefix("Read \(name(1)) and \(name(2)), pages 1 to "), both.body)
        XCTAssertTrue(lines[1].hasPrefix("Revise "), both.body)
        PlannerKind.khatm.mark(today(.khatm).refs.map(\.key))
        settle()
        XCTAssertEqual(upcoming(at: 9)[0].message.khatm, [], "only what is left")
    }

    /// "Mark as Done" on the notification marks what it named.
    func testMarkAsDoneOnTheNotification() async {
        revise(.juzRange(from: 30, to: 30), every: 7)
        let message = upcoming(at: 9)[0].message
        await QuranPlannerReminder.markDone(["khatm": message.khatm, "revision": message.revision])
        XCTAssertTrue(today(.revision).isDone)
        XCTAssertEqual(settings.khatmCompletedAyahCount, 0)
    }

    func testATapOnItOpensThePlanner() {
        XCTAssertEqual(QuranOpenTarget(encoded: QuranOpenTarget.planner.encoded), .planner)
        XCTAssertTrue(QuranPlannerReminder.owns("quran-planner-daily"), "the single one of older versions")
        XCTAssertTrue(QuranPlannerReminder.owns("quran-planner-daily-3"))
    }

    func testItsSevenAreCountedInTheRoom() throws {
        let suite = "planner-reminder-tests", defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertEqual(Settings.SunnahReminderBudget.enabledCount(in: defaults), 0)
        defaults.set(true, forKey: QuranPlannerReminder.enabledKey)
        XCTAssertEqual(Settings.SunnahReminderBudget.enabledCount(in: defaults), 7)
    }
}
