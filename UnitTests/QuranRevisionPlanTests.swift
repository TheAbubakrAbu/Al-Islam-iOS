import XCTest
@testable import iPhone

/// The Quran Planner's Revision plan (2026-10-12): the set, the daily portion and the cycle.
@MainActor
final class QuranRevisionPlanTests: XCTestCase {
    private var savedPlanData = Data()
    private var savedRevisedData = Data()
    private var savedRiwayah = ""

    override func setUp() async throws {
        try await super.setUp()
        await QuranData.shared.waitUntilLoaded()
        let settings = Settings.shared
        savedPlanData = settings.quranRevisionPlanData
        savedRevisedData = settings.quranRevisionRevisedData
        // The plan only counts Hafs ayahs, and a simulator another test left in Warsh marks none of them.
        savedRiwayah = settings.displayQiraah
        if !settings.isHafsDisplay { settings.displayQiraah = "" }
        settings.quranRevisionPlan = nil
        settings.resetRevisionProgress()
    }

    override func tearDown() async throws {
        let settings = Settings.shared
        settings.quranRevisionPlan = nil
        settings.resetRevisionProgress()
        settings.quranRevisionPlanData = savedPlanData
        settings.quranRevisionRevisedData = savedRevisedData
        settings.revisionCacheLoaded = false
        if settings.displayQiraah != savedRiwayah { settings.displayQiraah = savedRiwayah }
        try await super.tearDown()
    }

    private func plan(scope: QuranRevisionPlan.Scope, cycleDays: Int, startedDaysAgo: Int = 0) -> QuranRevisionPlan {
        let start = Calendar.current.date(byAdding: .day, value: -startedDaysAgo, to: Calendar.current.startOfDay(for: Date()))!
        return QuranRevisionPlan(scope: scope, cycleDays: cycleDays, startDate: start, cycleStartDate: start,
                                 cyclesCompleted: 0, dayKey: QuranPlan.dayKey(for: Date()), dayStartRevised: 0,
                                 carriedToday: 0, history: [:])
    }

    /// Juz 30 is 564 ayahs over 23 pages; juz 29 adds 431; chosen surahs take whole surahs in mushaf order.
    /// `Surah.ayahs` carries 50 riwayah-only slots with no Hafs text (112:5, 114:7), which no set counts.
    func testScopeEnumeratesTheSet() {
        let quran = QuranData.shared.quran
        XCTAssertEqual(QuranPlannerMath.totalAyahs(quran: quran), 6236, "the khatm total is the Hafs count")
        let juz30 = QuranRevisionMath.ayahs(in: .juzRange(from: 30, to: 30), quran: quran)
        XCTAssertEqual(juz30.count, 564)
        XCTAssertEqual(QuranRevisionMath.pageCount(of: juz30), 23)
        XCTAssertEqual(juz30.first.map { "\($0.surahID):\($0.ayahID)" }, "78:1")
        XCTAssertEqual(juz30.last.map { "\($0.surahID):\($0.ayahID)" }, "114:6")

        XCTAssertEqual(QuranRevisionMath.ayahs(in: .juzRange(from: 29, to: 30), quran: quran).count, 564 + 431)

        let picked = QuranRevisionMath.ayahs(in: .surahs([114, 1, 112]), quran: quran)
        XCTAssertEqual(picked.count, 7 + 4 + 6)
        XCTAssertEqual(picked.map(\.surahID).first, 1)
        XCTAssertEqual(picked.map(\.surahID).last, 114)

        XCTAssertTrue(QuranRevisionMath.scope(.juzRange(from: 30, to: 30), contains: 78, ayah: 1))
        XCTAssertFalse(QuranRevisionMath.scope(.juzRange(from: 30, to: 30), contains: 77, ayah: 50))
        XCTAssertTrue(QuranRevisionMath.scope(.surahs([1, 112]), contains: 112, ayah: 4))
        XCTAssertFalse(QuranRevisionMath.scope(.surahs([1, 112]), contains: 113, ayah: 1))
    }

    func testTheDaysLeftInACycle() {
        XCTAssertEqual(plan(scope: .juzRange(from: 30, to: 30), cycleDays: 7).daysLeftInCycle(), 7)
        XCTAssertEqual(plan(scope: .juzRange(from: 30, to: 30), cycleDays: 7, startedDaysAgo: 5).daysLeftInCycle(), 2)
        let overdue = plan(scope: .juzRange(from: 30, to: 30), cycleDays: 7, startedDaysAgo: 9)
        XCTAssertEqual(overdue.daysLeftInCycle(), 1)
        XCTAssertEqual(overdue.daysOverdue(), 3)
    }

    /// Marks the next ayahs of the set, as a tick does.
    private func mark(_ refs: [QuranRevisionMath.AyahRef], count: Int) {
        Settings.shared.markRevisionByHand(refs.map(\.key).filter { !PlannerKind.revision.isDone($0) }.prefix(count).map { $0 })
    }

    /// Reading an ayah of the set marks it; one outside the set does nothing; settling after the
    /// whole set is revised closes the cycle (count +1, set emptied, today's count carried).
    func testReadingMarksAndAFullSetClosesTheCycle() {
        let settings = Settings.shared
        let quran = QuranData.shared.quran
        settings.quranRevisionPlan = plan(scope: .surahs([112, 113]), cycleDays: 3)

        settings.noteRevisionAyahRead(surah: 112, ayah: 1)
        settings.noteRevisionAyahRead(surah: 2, ayah: 1)
        XCTAssertTrue(settings.isRevisionAyahRevised(surah: 112, ayah: 1))
        XCTAssertFalse(settings.isRevisionAyahRevised(surah: 2, ayah: 1))
        XCTAssertEqual(settings.revisionRevisedCount, 1)

        let refs = QuranRevisionMath.ayahs(in: .surahs([112, 113]), quran: quran)
        XCTAssertEqual(refs.count, 9)
        XCTAssertEqual(PlannerKind.revision.left(quran).first?.ayahID, 2, "the day starts at the first unrevised ayah")

        settings.settleQuranRevisionPlan(quran: quran)
        XCTAssertEqual(settings.quranRevisionPlan?.cyclesCompleted, 0, "a part-revised set keeps the cycle open")

        mark(refs, count: 8)
        XCTAssertEqual(settings.revisionRevisedCount, 9)
        settings.settleQuranRevisionPlan(quran: quran)
        let closed = settings.quranRevisionPlan
        XCTAssertEqual(closed?.cyclesCompleted, 1)
        XCTAssertEqual(settings.revisionRevisedCount, 0, "the next cycle starts from the top")
        XCTAssertEqual(closed.map { QuranRevisionMath.doneToday(plan: $0, revisedCount: 0) }, 9, "today's count survives the reset")
        XCTAssertEqual(closed?.dayStartRevised, 0)
    }

    /// Adjusting the set mid-cycle keeps the marks still inside it and drops the rest.
    func testAdjustingTheScopePrunesMarks() {
        let settings = Settings.shared
        settings.quranRevisionPlan = plan(scope: .surahs([112, 113, 114]), cycleDays: 7)
        settings.markRevisionAyahRevised(surah: 112, ayah: 1, immediate: true)
        settings.markRevisionAyahRevised(surah: 114, ayah: 1, immediate: true)
        XCTAssertEqual(settings.revisionRevisedCount, 2)

        settings.pruneRevisionProgress(to: .surahs([112, 113]))
        XCTAssertEqual(settings.revisionRevisedCount, 1)
        XCTAssertTrue(settings.isRevisionAyahRevised(surah: 112, ayah: 1))
        XCTAssertFalse(settings.isRevisionAyahRevised(surah: 114, ayah: 1))
    }

    /// The plan round-trips through its stored blob, the scope enum included.
    func testPlanPersistsAsAWhole() throws {
        let settings = Settings.shared
        let original = plan(scope: .juzRange(from: 28, to: 30), cycleDays: 14)
        settings.quranRevisionPlan = original
        let data = settings.quranRevisionPlanData
        XCTAssertFalse(data.isEmpty)
        let decoded = try Settings.decoder.decode(QuranRevisionPlan.self, from: data)
        XCTAssertEqual(decoded, original)
        XCTAssertEqual(QuranRevisionMath.scopeLabel(decoded.scope, quran: QuranData.shared.quran), "Juzʾ 28 to 30")
    }

    /// A restore or a merge writes the revised set's bytes behind the cache (`storedContentWasReplaced`):
    /// the cache reloads from them, and a debounced save that was still pending is dropped rather than
    /// landed over the restored bytes (the khatm set behaves the same on that path).
    func testReplacedStoredBytesReloadTheRevisedSet() async throws {
        let settings = Settings.shared
        settings.quranRevisionPlan = plan(scope: .surahs([112, 113, 114]), cycleDays: 7)
        settings.markRevisionAyahRevised(surah: 112, ayah: 1)   // debounced: a save is pending
        settings.markRevisionAyahRevised(surah: 112, ayah: 2)
        XCTAssertEqual(settings.revisionRevisedCount, 2)
        XCTAssertNotNil(settings.revisionSaveTask, "the automatic marks ride the debounce")

        let restored = [Settings.revisionKey(surah: 114, ayah: 1), Settings.revisionKey(surah: 114, ayah: 2),
                        Settings.revisionKey(surah: 114, ayah: 3)]
        settings.quranRevisionRevisedData = try Settings.encoder.encode(restored)
        settings.reloadRevisionProgressCacheFromStorage()

        XCTAssertEqual(settings.revisionRevisedCount, 3)
        XCTAssertTrue(settings.isRevisionAyahRevised(surah: 114, ayah: 3))
        XCTAssertFalse(settings.isRevisionAyahRevised(surah: 112, ayah: 1), "the stale in-memory set is gone")
        XCTAssertNil(settings.revisionSaveTask, "the pending save was dropped")

        try await Task.sleep(nanoseconds: 1_400_000_000)   // past the debounce on either tier
        let stored = try Settings.decoder.decode([Int].self, from: settings.quranRevisionRevisedData)
        XCTAssertEqual(Set(stored), Set(restored), "nothing wrote the stale set back over the restored bytes")
    }

    /// "Mark as Revised" with fewer ayahs left than the day asks for: the batch still publishes at
    /// once (the LAST mark of the batch is the immediate one, not the count-th).
    func testBatchMarkWithFewerLeftThanAskedPublishesAtOnce() {
        let settings = Settings.shared
        let quran = QuranData.shared.quran
        settings.quranRevisionPlan = plan(scope: .surahs([112]), cycleDays: 7)
        let refs = QuranRevisionMath.ayahs(in: .surahs([112]), quran: quran)
        XCTAssertEqual(refs.count, 4)
        settings.markRevisionAyahRevised(surah: 112, ayah: 1, immediate: true)
        settings.markRevisionAyahRevised(surah: 112, ayah: 2, immediate: true)

        var publishes = 0
        let sink = settings.objectWillChange.sink { _ in publishes += 1 }
        mark(refs, count: 10)
        sink.cancel()

        XCTAssertEqual(settings.revisionRevisedCount, 4)
        XCTAssertEqual(publishes, 1, "the last of the two marks that were left published immediately")

        publishes = 0
        let again = settings.objectWillChange.sink { _ in publishes += 1 }
        mark(refs, count: 10)
        again.cancel()
        XCTAssertEqual(publishes, 0, "nothing left to mark, nothing published")
    }

    /// Marks taken away with a plan running: the day counts from what is left, not from the old total.
    func testTakingMarksAwayDoesNotHoldTheDayAtZero() {
        let settings = Settings.shared
        let quran = QuranData.shared.quran
        settings.quranRevisionPlan = plan(scope: .surahs([112, 113, 114]), cycleDays: 7)
        for ayah in 1 ... 4 { settings.markRevisionAyahRevised(surah: 112, ayah: ayah, immediate: true) }
        settings.quranRevisionPlan?.dayStartRevised = 4
        settings.resetRevisionProgress()
        settings.settleQuranRevisionPlan(quran: quran)
        XCTAssertEqual(settings.quranRevisionPlan?.dayStartRevised, 0)
        settings.markRevisionAyahRevised(surah: 113, ayah: 1, immediate: true)
        XCTAssertEqual(settings.quranRevisionPlan.map { QuranRevisionMath.doneToday(plan: $0, revisedCount: 1) }, 1)
    }

    func testAResetKhatmCountsTheDayFromWhatIsLeft() {
        let settings = Settings.shared
        let saved = settings.quranPlan
        defer { settings.quranPlan = saved }
        settings.quranPlan = QuranPlan(startDate: Date(), endDate: nil, ayahsPerDay: 20, dayKey: QuranPlan.dayKey(for: Date()),
                                       dayStartCompleted: 500, startCompleted: 400, completedDate: nil, history: nil)
        settings.settleQuranPlan(totalCompleted: 30, totalAyahs: 6236)
        XCTAssertEqual(settings.quranPlan?.dayStartCompleted, 30)
        XCTAssertEqual(settings.quranPlan?.startCompleted, 30)
        settings.settleQuranPlan(totalCompleted: 45, totalAyahs: 6236)
        XCTAssertEqual(settings.quranPlan?.dayStartCompleted, 30, "reading on moves nothing")
    }

    // MARK: Taking a mark back (2026-12-29)

    private func name(_ surah: Int) -> String { QuranData.shared.quran.first { $0.id == surah }?.displayName ?? "?" }

    private func key(_ surah: Int, _ ayah: Int) -> Int { Settings.revisionKey(surah: surah, ayah: ayah) }

    private func revised() -> Set<Int> {
        Settings.shared.ensureRevisionCacheLoaded()
        return Settings.shared.revisionRevisedCache
    }

    private func today() -> Int {
        Settings.shared.quranRevisionPlan.map { QuranRevisionMath.doneToday(plan: $0, revisedCount: Settings.shared.revisionRevisedCount) } ?? -1
    }

    func testRunsHoldTheAyahsTheyWereMadeOf() {
        let keys = [78_003, 78_001, 78_002, 79_001, 79_002, 80_010, 78_002]
        let runs = AyahRuns.runs(of: keys)
        XCTAssertEqual(runs, [78_001, 78_003, 79_001, 79_002, 80_010, 80_010])
        XCTAssertEqual(AyahRuns.keys(in: runs), Set(keys).sorted())
        XCTAssertEqual(AyahRuns.runs(of: [Int]()), [])
        XCTAssertEqual(AyahRuns.keys(in: []), [])
    }

    /// The tap is remembered, and taking it back leaves the plan as it was before it.
    func testMarkAsRevisedIsTakenBack() {
        let settings = Settings.shared, quran = QuranData.shared.quran
        let scope = QuranRevisionPlan.Scope.juzRange(from: 30, to: 30)
        settings.quranRevisionPlan = plan(scope: scope, cycleDays: 7)
        settings.noteRevisionAyahRead(surah: 78, ayah: 1)
        let refs = QuranRevisionMath.ayahs(in: scope, quran: quran)
        mark(refs, count: 80)

        XCTAssertEqual(today(), 81)
        let marks = settings.quranRevisionPlan?.marks ?? []
        XCTAssertEqual(marks.count, 1)
        XCTAssertEqual(marks.first?.keys.count, 80)
        XCTAssertEqual(marks.first?.keys.first, key(78, 2), "the ayah read before it is not the tap's")
        XCTAssertEqual(marks.first?.label(quran: quran), "\(name(78)) 2 to \(name(79)) 41")

        settings.takeBackRevisionMark(marks[0].id, quran: quran)
        XCTAssertEqual(revised(), [key(78, 1)], "what was read stays")
        XCTAssertEqual(today(), 1)
        XCTAssertEqual(settings.quranRevisionPlan?.marks, [])
    }

    /// An ayah read in the app after the tap is really revised: it stays when the tap is taken back.
    func testAnAyahReadAfterTheTapStaysRevised() {
        let settings = Settings.shared, quran = QuranData.shared.quran
        settings.quranRevisionPlan = plan(scope: .surahs([112, 113, 114]), cycleDays: 1)
        settings.markRevisionByHand([key(112, 1), key(112, 2), key(112, 3)])
        settings.noteRevisionAyahRead(surah: 112, ayah: 2)
        settings.takeBackRevisionMark(settings.quranRevisionPlan!.marks![0].id, quran: quran)
        XCTAssertEqual(revised(), [key(112, 2)])
        XCTAssertEqual(today(), 1)
    }

    /// Yesterday's tap: its ayahs come off yesterday, and today's count holds still.
    func testATapFromYesterdayIsTakenBackOffYesterday() {
        let settings = Settings.shared, quran = QuranData.shared.quran
        let yesterday = QuranPlan.dayKey(daysAgo: 1)
        var saved = plan(scope: .juzRange(from: 30, to: 30), cycleDays: 7, startedDaysAgo: 1)
        saved.dayKey = yesterday
        settings.quranRevisionPlan = saved
        settings.markRevisionByHand((1...40).map { key(78, $0) })
        settings.noteRevisionAyahRead(surah: 79, ayah: 1)
        settings.settleQuranRevisionPlan(quran: quran)
        XCTAssertEqual(settings.quranRevisionPlan?.history?[yesterday], 41)
        XCTAssertEqual(settings.quranRevisionPlan?.dayStartRevised, 41)
        XCTAssertEqual(today(), 0)
        for ayah in 2...6 { settings.noteRevisionAyahRead(surah: 79, ayah: ayah) }
        XCTAssertEqual(today(), 5)

        settings.takeBackRevisionMark(settings.quranRevisionPlan!.marks![0].id, quran: quran)
        XCTAssertEqual(revised(), Set((1...6).map { key(79, $0) }))
        XCTAssertEqual(settings.quranRevisionPlan?.history?[yesterday], 1)
        XCTAssertEqual(today(), 5)
        XCTAssertEqual(settings.quranRevisionPlan?.dayStartRevised, 1)
    }

    /// The tap that finished the set closed its cycle. Taking it back opens that cycle again, with what was really
    /// revised in it, and what was revised since.
    func testATapThatClosedTheCycleOpensItAgain() {
        let settings = Settings.shared, quran = QuranData.shared.quran
        let scope = QuranRevisionPlan.Scope.surahs([112, 113, 114])
        settings.quranRevisionPlan = plan(scope: scope, cycleDays: 7, startedDaysAgo: 3)
        let began = settings.quranRevisionPlan!.cycleStartDate
        for ayah in 1...4 { settings.noteRevisionAyahRead(surah: 112, ayah: ayah) }
        mark(QuranRevisionMath.ayahs(in: scope, quran: quran), count: 99)
        settings.settleQuranRevisionPlan(quran: quran)
        XCTAssertEqual(settings.quranRevisionPlan?.cyclesCompleted, 1)
        XCTAssertEqual(settings.revisionRevisedCount, 0)
        XCTAssertEqual(today(), 15)
        settings.noteRevisionAyahRead(surah: 113, ayah: 1)   // in the new cycle, and one of the tap's
        XCTAssertEqual(today(), 16)

        settings.takeBackRevisionMark(settings.quranRevisionPlan!.marks![0].id, quran: quran)
        XCTAssertEqual(settings.quranRevisionPlan?.cyclesCompleted, 0)
        XCTAssertEqual(settings.quranRevisionPlan?.cycleStartDate, began)
        XCTAssertEqual(revised(), Set((1...4).map { key(112, $0) } + [key(113, 1)]))
        XCTAssertEqual(today(), 5)
        settings.settleQuranRevisionPlan(quran: quran)
        XCTAssertEqual(settings.quranRevisionPlan?.cyclesCompleted, 0, "it stays open")
    }

    /// Only the last cycle's taps are kept: an older one has nothing left to open.
    func testTapsAreKeptForOneCycleMore() {
        let settings = Settings.shared, quran = QuranData.shared.quran
        settings.quranRevisionPlan = plan(scope: .surahs([112]), cycleDays: 7)
        for cycle in 0..<3 {
            settings.markRevisionByHand((1...4).map { key(112, $0) })
            settings.settleQuranRevisionPlan(quran: quran)
            XCTAssertEqual(settings.quranRevisionPlan?.cyclesCompleted, cycle + 1)
            XCTAssertEqual(settings.quranRevisionPlan?.marks?.map(\.cycle), [cycle])
        }
    }

    /// A surah taken back by hand, and put back by its notice, with the day right both times.
    func testASurahIsTakenBackAndPutBack() {
        let settings = Settings.shared, quran = QuranData.shared.quran
        var saved = plan(scope: .juzRange(from: 30, to: 30), cycleDays: 7, startedDaysAgo: 1)
        saved.dayKey = QuranPlan.dayKey(daysAgo: 1)
        settings.quranRevisionPlan = saved
        for ayah in 1...40 { settings.noteRevisionAyahRead(surah: 78, ayah: ayah) }
        settings.settleQuranRevisionPlan(quran: quran)
        for ayah in 1...5 { settings.noteRevisionAyahRead(surah: 79, ayah: ayah) }
        XCTAssertEqual(today(), 5)

        let undo = settings.unmarkRevision(Set((1...40).map { key(78, $0) }))
        XCTAssertEqual(settings.revisionRevisedCount, 5)
        XCTAssertEqual(today(), 5, "An-Naba was yesterday's")
        undo?()
        XCTAssertEqual(settings.revisionRevisedCount, 45)
        XCTAssertEqual(today(), 5)

        _ = settings.unmarkRevision([key(79, 1), key(79, 2)])
        XCTAssertEqual(today(), 3, "those two were today's")
        XCTAssertNil(settings.unmarkRevision([key(114, 1)]), "nothing to take back")
    }

    func testStartingTheCycleOverEmptiesIt() {
        let settings = Settings.shared
        settings.quranRevisionPlan = plan(scope: .surahs([112, 113]), cycleDays: 7, startedDaysAgo: 4)
        settings.markRevisionByHand([key(112, 1), key(112, 2)])
        settings.restartRevisionCycle()
        XCTAssertEqual(settings.revisionRevisedCount, 0)
        XCTAssertEqual(today(), 0)
        XCTAssertEqual(settings.quranRevisionPlan?.cycleDay(), 1)
        XCTAssertEqual(settings.quranRevisionPlan?.cyclesCompleted, 0)
    }

    /// A plan saved before the taps were kept opens as it was, with nothing to undo.
    func testAPlanSavedBeforeStillOpens() throws {
        let old = #"{"scope":{"surahs":{"_0":[67,78]}},"cycleDays":7,"startDate":0,"cycleStartDate":0,"cyclesCompleted":2,"dayKey":"2026-12-20","dayStartRevised":3,"carriedToday":0,"history":{"2026-12-19":12}}"#
        let decoded = try Settings.decoder.decode(QuranRevisionPlan.self, from: Data(old.utf8))
        XCTAssertEqual(decoded.scope, .surahs([67, 78]))
        XCTAssertNil(decoded.marks)
        XCTAssertNil(decoded.revisedBeforeToday)
        XCTAssertEqual(RevisionPart.ids(in: decoded.scope, quran: QuranData.shared.quran), [29_067, 30_078])
    }

    /// The khatm's own button: the ayahs, the count for the day, and the day it was made on.
    func testMarkAsReadIsTakenBack() {
        let settings = Settings.shared, quran = QuranData.shared.quran
        let savedPlan = settings.quranPlan, savedKeys = settings.khatmCompletedAyahsData
        defer {
            settings.quranPlan = savedPlan
            settings.khatmCompletedAyahsData = savedKeys
            settings.loadKhatmProgressCacheFromStorage()
        }
        settings.resetAllKhatmProgress()
        let yesterday = QuranPlan.dayKey(daysAgo: 1)
        settings.quranPlan = QuranPlan(startDate: Date(), endDate: nil, ayahsPerDay: 20, dayKey: yesterday,
                                       dayStartCompleted: 0, startCompleted: 0, completedDate: nil, history: nil)
        settings.markKhatmAyahComplete(surah: 1, ayah: 1, immediate: true)
        PlannerKind.khatm.mark(PlannerKind.khatm.left(quran).prefix(20).map(\.key))
        settings.settleQuranPlan(totalCompleted: settings.khatmCompletedAyahCount, totalAyahs: 6236)
        XCTAssertEqual(settings.quranPlan?.history?[yesterday], 21)
        settings.noteKhatmAyahRead(surah: 1, ayah: 2)
        settings.markKhatmAyahComplete(surah: 2, ayah: 100, immediate: true)

        settings.takeBackKhatmMark(settings.quranPlan!.marks![0].id)
        XCTAssertTrue(settings.isKhatmAyahComplete(surah: 1, ayah: 1), "read before it")
        XCTAssertTrue(settings.isKhatmAyahComplete(surah: 1, ayah: 2), "read since")
        XCTAssertFalse(settings.isKhatmAyahComplete(surah: 1, ayah: 3))
        XCTAssertEqual(settings.khatmCompletedAyahCount, 3)
        XCTAssertEqual(settings.quranPlan?.history?[yesterday], 2)
        XCTAssertEqual(settings.quranPlan.map { settings.khatmCompletedAyahCount - $0.dayStartCompleted }, 1, "today's one")
    }

    // MARK: Choosing by juz (2026-12-29)

    func testTheJuzHoldTheWholeQuranInPieces() {
        let quran = QuranData.shared.quran, juz = RevisionJuz.all(quran)
        XCTAssertEqual(juz.map(\.id), Array(1...30))
        XCTAssertEqual(juz.flatMap(\.parts).reduce(0) { $0 + $1.count }, 6236)
        XCTAssertEqual(Set(juz.flatMap(\.parts).map(\.surah)).count, 114)
        XCTAssertEqual(juz[29].ids, RevisionPart.lastJuz)
        let cow = juz.flatMap(\.parts).filter { $0.surah == 2 }
        XCTAssertEqual(cow.map { [$0.juz, $0.first, $0.last] }, [[1, 1, 141], [2, 142, 252], [3, 253, 286]])
        XCTAssertFalse(cow[0].isWhole)
        XCTAssertTrue(juz[29].parts.allSatisfy(\.isWhole))
    }

    /// What is chosen is saved the shortest way, reads back as it was chosen, and holds exactly those ayahs.
    func testChosenPiecesMakeTheScope() {
        let quran = QuranData.shared.quran, juz = RevisionJuz.all(quran)
        let withoutNaba = RevisionPart.lastJuz.subtracting([30_078])
        let cases: [(Set<Int>, QuranRevisionPlan.Scope, Int, String)] = [
            (RevisionPart.lastJuz, .juzRange(from: 30, to: 30), 564, "Juzʾ 30"),
            (withoutNaba, .surahs(Array(79...114)), 524, "Juzʾ 30 except \(name(78))"),
            (withoutNaba.subtracting([30_080]), .surahs([79] + Array(81...114)), 482, "Juzʾ 30 except \(name(78)) and \(name(80))"),
            (juz[0].ids, .juzRange(from: 1, to: 1), 148, "Juzʾ 1"),
            ([1_002], .parts([1_002]), 141, name(2)),
            ([1_001, 30_112, 30_113, 30_114], .surahs([1, 112, 113, 114]), 22, String(localized: "\(4) surahs")),
            (Set(juz.flatMap(\.ids)), .juzRange(from: 1, to: 30), 6236, "the Whole Quran"),
            ([], .surahs([]), 0, String(localized: "No surahs")),
        ]
        for (ids, scope, count, label) in cases {
            XCTAssertEqual(RevisionPart.scope(of: ids, quran: quran), scope)
            XCTAssertEqual(RevisionPart.ids(in: scope, quran: quran), ids)
            let refs = QuranRevisionMath.ayahs(in: scope, quran: quran)
            XCTAssertEqual(refs.count, count, label)
            XCTAssertEqual(QuranRevisionMath.scopeLabel(scope, quran: quran), label)
            XCTAssertTrue(refs.allSatisfy { QuranRevisionMath.scope(scope, contains: $0.surahID, ayah: $0.ayahID) }, label)
        }
        XCTAssertFalse(QuranRevisionMath.scope(.parts([1_002]), contains: 2, ayah: 142))
        XCTAssertTrue(QuranRevisionPlan.Scope.parts([1_002]).holds(surah: 2, juz: 1))
        XCTAssertFalse(QuranRevisionPlan.Scope.parts([1_002]).holds(surah: 2, juz: 2))
    }

    func testPiecesSurviveBeingSaved() throws {
        let settings = Settings.shared
        settings.quranRevisionPlan = plan(scope: .parts([1_002, 30_112]), cycleDays: 7)
        let decoded = try Settings.decoder.decode(QuranRevisionPlan.self, from: settings.quranRevisionPlanData)
        XCTAssertEqual(decoded.scope, .parts([1_002, 30_112]))
    }

    /// The set changed mid-cycle: a tap keeps only what is still in the set, and the day counts from what is left.
    func testAdjustingTheSetTrimsTheTaps() {
        let settings = Settings.shared
        settings.quranRevisionPlan = plan(scope: .surahs([112, 113]), cycleDays: 7)
        settings.quranRevisionPlan?.revisedBeforeToday = []
        settings.markRevisionByHand([key(112, 1), key(113, 1)])
        settings.pruneRevisionProgress(to: .surahs([113]))
        settings.quranRevisionPlan?.narrow(to: .surahs([113]), revised: revised())
        XCTAssertEqual(settings.quranRevisionPlan?.scope, .surahs([113]))
        XCTAssertEqual(settings.quranRevisionPlan?.marks?.first?.keys, [key(113, 1)])
        XCTAssertEqual(today(), 1)
    }
}
