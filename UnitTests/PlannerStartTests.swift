import XCTest
@testable import iPhone

/// A plan that begins where the reader says (Abu, 2027-01-01: "I can choose where to start"): from there to An-Nas, then
/// from Al-Fatihah up to there. And what stood before it, a day that ends with its surah, and the reminder's noon.
@MainActor
final class PlannerStartTests: XCTestCase {
    private var quran: [Surah] { QuranData.shared.quran }
    private var settings: Settings { .shared }
    private var saved: (khatm: Data, revision: Data, read: Data, revised: Data, riwayah: String) = (Data(), Data(), Data(), Data(), "")

    override func setUp() async throws {
        try await super.setUp()
        await QuranData.shared.waitUntilLoaded()
        saved = (settings.quranPlanData, settings.quranRevisionPlanData, settings.khatmCompletedAyahsData, settings.quranRevisionRevisedData,
                 settings.displayQiraah)
        if !settings.isHafsDisplay { settings.displayQiraah = "" }
        clear()
    }

    override func tearDown() async throws {
        clear()
        settings.quranPlanData = saved.khatm
        settings.quranRevisionPlanData = saved.revision
        settings.khatmCompletedAyahsData = saved.read
        settings.quranRevisionRevisedData = saved.revised
        settings.loadKhatmProgressCacheFromStorage()
        settings.reloadRevisionProgressCacheFromStorage()
        if settings.displayQiraah != saved.riwayah { settings.displayQiraah = saved.riwayah }
        try await super.tearDown()
    }

    private func clear() {
        settings.quranPlan = nil
        settings.quranRevisionPlan = nil
        settings.resetRevisionProgress()
        settings.resetAllKhatmProgress()
    }

    private func day(_ days: Int) -> Date { Calendar.current.date(byAdding: .day, value: days, to: Calendar.current.startOfDay(for: Date()))! }
    private func today(_ kind: PlannerKind = .khatm) -> PlannerToday { PlannerToday(kind, quran: quran)! }
    private func pages(_ refs: [PlannerBook.Ref]) -> Double { PlannerBook.length(refs) }
    private func whole(_ surahs: Int...) -> [Int] { PlannerBook.all(quran).filter { surahs.contains($0.surahID) }.map(\.key) }
    private func names(_ refs: [PlannerBook.Ref]) -> String { PlannerWords.names(refs, quran: quran) }

    private func plan(from start: Int?, in days: Int) -> QuranPlan {
        let read = settings.khatmCompletedAyahCount
        return QuranPlan(startDate: day(0), endDate: day(days - 1), ayahsPerDay: nil, dayKey: QuranPlan.dayKey(for: Date()), dayStartCompleted: read,
                         startCompleted: read, history: [:], startPages: KhatmLength.now(quran), start: start)
    }

    private func khatm(from start: Int?, in days: Int) {
        settings.quranPlan = plan(from: start, in: days)
        settings.settlePlanner()
    }

    private func days(_ kind: PlannerKind = .khatm) -> [[PlannerBook.Ref]] { [today(kind).refs] + kind.comingDays(quran).map(\.refs) }

    // MARK: Round the end

    /// From Ya-Sin to An-Nas, then Al-Fatihah to Fatir: every ayah once, in that order, on time.
    func testItReadsToTheEndAndThenFromTheBeginning() {
        let keys = PlannerBook.all(quran).map(\.key), first = keys.firstIndex(of: 36_001)!
        khatm(from: 36_001, in: 60)
        let all = days()
        XCTAssertEqual(all.count, 60)
        XCTAssertEqual(all.flatMap { $0 }.map(\.key), Array(keys[first...] + keys[..<first]))
        // The day that goes past An-Nas keeps its parts in the order they are read.
        let turn = PlannerBook.refs([1_001, 1_002, 113_001, 114_006, 2_005], from: 36_001, quran: quran)
        XCTAssertEqual(turn.map(\.key), [113_001, 114_006, 1_001, 1_002, 2_005])
        XCTAssertEqual(QuranPlannerMath.todaySpan(quran: quran, settings: settings, count: 1)?.startSurahID, 36, "the khatm card's Read Next")

        // Its list for the day, kept as runs, still opens at the surahs at the end.
        settings.quranPlan?.portion = PlannerPortion(day: QuranPlan.dayKey(for: Date()), runs: AyahRuns.runs(of: whole(112, 113, 114, 1)))
        XCTAssertEqual(today().refs.first?.surahID, 112)
        XCTAssertEqual(today().refs.last?.surahID, 1)
        XCTAssertEqual(today().pages.map(\.id), [604, 1])
        XCTAssertEqual(PlannerItem.items(today().refs, by: .surah, quran: quran).map(\.number), [112, 113, 114, 1])
    }

    func testWhatIsReadAlreadyIsSkippedOnBothSides() {
        settings.markKhatmByHand(whole(2, 37, 114))
        khatm(from: 36_001, in: 60)
        let order = days().flatMap { $0 }.map(\.surahID)
        XCTAssertEqual(Set([2, 37, 114]).intersection(order), [])
        XCTAssertEqual(order.first, 36)
        XCTAssertEqual(order.last, 35)
        // The place itself is read: it begins at the next one that is not.
        settings.markKhatmByHand(whole(36))
        settings.quranPlan = nil
        khatm(from: 36_001, in: 60)
        XCTAssertEqual(today().refs.first?.surahID, 38)
    }

    /// On a page that holds two surahs, the plan begins at the one that was chosen.
    func testAPlaceIsASurahAndItsPage() {
        XCTAssertEqual(PlannerBook.start(surah: 36, quran: quran), 36_001)
        XCTAssertEqual(PlannerBook.start(surah: 2, page: 2, quran: quran), 2_001)
        let onPage = PlannerBook.start(surah: 18, page: 300, quran: quran)
        XCTAssertEqual(onPage.flatMap { PlannerBook.ref($0, quran: quran) }?.page, 300)
        XCTAssertEqual(onPage.map { $0 / 1000 }, 18)
        XCTAssertNil(PlannerBook.start(surah: 18, page: 1, quran: quran))
    }

    /// A plan from before this has no start, and goes on at the first ayah not read yet.
    func testAnOlderPlanIsUnchanged() throws {
        let old = #"{"startDate":0,"pagesPerDay":10,"dayKey":"2026-12-20","dayStartCompleted":7,"startCompleted":0}"#
        settings.markKhatmByHand(whole(1, 50))
        let decoded = try Settings.decoder.decode(QuranPlan.self, from: Data(old.utf8))
        XCTAssertNil(decoded.start)
        settings.quranPlan = decoded
        settings.settlePlanner()
        XCTAssertEqual(today().refs.first?.key, 2_001)
        let order = days().flatMap { $0 }.map(\.key)
        XCTAssertEqual(order, order.sorted())
        XCTAssertNil(settings.quranPlan?.start)
        // And one with a start is the same after it was saved.
        settings.quranPlan?.start = 36_001
        XCTAssertEqual(try Settings.decoder.decode(QuranPlan.self, from: settings.quranPlanData).start, 36_001)
    }

    // MARK: What comes before

    func testAlreadyReadIsOneMarkThatCanBeTakenBack() throws {
        let before = PlannerBook.all(quran).map(\.key).prefix { $0 < 36_001 }
        settings.markKhatmByHand([1_001, 1_002])
        var new = plan(from: 36_001, in: 30)
        settings.markKhatmBefore(Array(before), in: &new)
        settings.quranPlan = new
        settings.settlePlanner()

        XCTAssertEqual(today().refs.first?.key, 36_001)
        XCTAssertEqual(days().flatMap { $0 }.last?.key, 114_006, "it ends at An-Nas")
        XCTAssertEqual(days().count, 30)
        XCTAssertEqual(settings.khatmCompletedAyahCount, before.count)
        XCTAssertEqual(settings.quranPlan?.dayStartCompleted, before.count, "nobody read them today")
        XCTAssertEqual(settings.quranPlan?.startPages ?? 0, KhatmLength.now(quran), accuracy: 0.001)
        XCTAssertEqual(today().done, [])

        let mark = try XCTUnwrap(settings.quranPlan?.marks?.first)
        XCTAssertEqual(settings.quranPlan?.marks?.count, 1)
        XCTAssertTrue(mark.isBefore)
        XCTAssertEqual(mark.keys.count, before.count - 2, "what was read before the tap is not the tap's")

        PlannerKind.khatm.mark(today().refs.map(\.key))
        let done = today().refs.count
        PlannerKind.khatm.takeBack(mark)
        settings.settlePlanner()
        XCTAssertEqual(settings.khatmCompletedAyahCount, done + 2)
        XCTAssertEqual(settings.quranPlan?.startCompleted, 2)
        XCTAssertEqual(settings.quranPlan?.dayStartCompleted, 2)
        XCTAssertTrue(today().isDone, "today's own reading stays")
        XCTAssertEqual(days().flatMap { $0 }.last?.surahID, 35, "and now it reads round to where it began")
    }

    /// Thousands of pages marked at one tap are nobody's reading today: not in the activity, nor the streak it keeps.
    func testAlreadyReadIsNotTodaysReading() {
        let log = ActivityLog.shared
        // What is recorded lands a turn of the main queue later.
        func counted() -> Int {
            let settled = expectation(description: "the log has it")
            DispatchQueue.main.async { settled.fulfill() }
            wait(for: [settled], timeout: 5)
            return log.count(.read, on: log.todayKey)
        }
        let was = counted()
        var new = plan(from: 36_001, in: 30)
        settings.markKhatmBefore(whole(1), in: &new)
        XCTAssertEqual(settings.khatmCompletedAyahCount, 7)
        XCTAssertEqual(counted(), was)
        settings.markKhatmByHand(whole(112))
        XCTAssertEqual(counted(), was + 4, "a tap on a day's own reading is read today")
    }

    func testSixtyDaysOfTapsDoNotPushItOut() {
        var marks: [PlannerMark]? = [.before(whole(1))]
        for index in 0..<80 { marks = PlannerMark.adding([2_001 + index], to: marks, day: "2027-01-\(index)") }
        XCTAssertEqual(marks?.count, 61)
        XCTAssertEqual(marks?.filter(\.isBefore).count, 1)
    }

    // MARK: Where a day ends

    /// Every day stops at the foot of a page or the end of a surah, near its share, and far more often at a surah than
    /// the pages alone would.
    func testADayEndsWithItsSurahWhenOneIsNear() {
        for start in [1_001, 36_001] {
            for count in [30, 60, 90] {
                clear()
                khatm(from: start, in: count)
                let all = days(), share = 604 / Double(count)
                XCTAssertEqual(all.count, count)
                var atSurah = 0, near = 0
                for refs in all {
                    let last = refs.last!, ends = last.ayahID == PlannerBook.ayahCount(of: last.surahID, quran: quran)
                    if ends { atSurah += 1 }
                    let length = pages(refs), book = PlannerBook.all(quran), index = book.firstIndex { $0.key == last.key }!
                    XCTAssertTrue(ends || index + 1 == book.count || book[index + 1].page != last.page, "\(count) days from \(start): inside a page, \(names(refs))")
                    XCTAssertTrue((0.6...1.37).contains(length / share), "\(count) days from \(start): \(length) pages of \(share), \(names(refs))")
                    // A surah's end within a seventh of a day was there to take.
                    let close = book.contains { ref in
                        ref.ayahID == PlannerBook.ayahCount(of: ref.surahID, quran: quran) && ref.key != last.key
                            && abs(book[index].page! - ref.page!) <= Int(share / 7) && ref.surahID >= refs[0].surahID && !ends
                    }
                    if close { near += 1 }
                }
                print("PLANNERDAYS from \(start) in \(count): \(atSurah) end with a surah, \(near) near one that did not, longest",
                      String(format: "%.2f of %.2f", all.map(pages).max()!, share), String(format: "shortest %.2f", all.map(pages).min()!))
            }
        }
    }

    // MARK: A revision

    func testARevisionBeginsInsideItsSetAndComesRoundToIt() {
        let set = QuranRevisionMath.ayahs(in: .juzRange(from: 30, to: 30), quran: quran).map(\.key)
        settings.quranRevisionPlan = QuranRevisionPlan(scope: .juzRange(from: 30, to: 30), cycleDays: 7, startDate: day(0), cycleStartDate: day(0), cyclesCompleted: 0,
                                                       dayKey: QuranPlan.dayKey(for: Date()), dayStartRevised: 0, carriedToday: 0, history: [:], revisedBeforeToday: [],
                                                       start: 90_001)
        settings.settlePlanner()
        XCTAssertEqual(today(.revision).refs.first?.key, 90_001)
        XCTAssertEqual(days(.revision).count, 7)
        XCTAssertEqual(days(.revision).flatMap { $0 }.map(\.key), set.filter { $0 >= 90_001 } + set.filter { $0 < 90_001 })

        // All of it done: tomorrow begins there again.
        PlannerKind.revision.mark(set)
        settings.settlePlanner()
        XCTAssertEqual(settings.quranRevisionPlan?.cyclesCompleted, 1)
        XCTAssertEqual(settings.quranRevisionPlan?.start, 90_001)
        XCTAssertEqual(PlannerKind.revision.comingDays(quran, limit: 1)[0].refs.first?.key, 90_001)

        // A set without that surah begins at the next one it has.
        settings.resetRevisionProgress()
        settings.quranRevisionPlan?.scope = .surahs([67, 89, 91])
        settings.quranRevisionPlan?.portion = nil
        settings.settlePlanner()
        XCTAssertEqual(PlannerKind.revision.left(quran).first?.surahID, 91)
    }

    // MARK: The reminder's time

    func testAReminderThatIsOnKeepsItsSix() throws {
        let suite = "planner-noon-tests", defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertEqual(QuranPlannerReminder.defaultMinutes, 12 * 60)
        QuranPlannerReminder.keepOldTime(in: defaults)
        XCTAssertNil(defaults.object(forKey: QuranPlannerReminder.minutesKey), "off: it starts at noon when it is turned on")
        defaults.set(true, forKey: QuranPlannerReminder.enabledKey)
        QuranPlannerReminder.keepOldTime(in: defaults)
        XCTAssertEqual(defaults.integer(forKey: QuranPlannerReminder.minutesKey), 18 * 60)
        defaults.set(7 * 60, forKey: QuranPlannerReminder.minutesKey)
        QuranPlannerReminder.keepOldTime(in: defaults)
        XCTAssertEqual(defaults.integer(forKey: QuranPlannerReminder.minutesKey), 7 * 60, "a chosen time stays")
    }
}
