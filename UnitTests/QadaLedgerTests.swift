import XCTest
@testable import iPhone

/// The Qada ledger (QadaLedger.swift): what is left, undo, the history and the pace, the date math
/// for "From a Date", a Merge restore of two devices' logs, and the settling of tracker misses the
/// count took in.
final class QadaLedgerTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private func event(_ date: Date, _ prayer: String, _ delta: Int, _ kind: QadaEvent.Kind = .madeUp,
                       undoes: String? = nil, clears: [String]? = nil) -> QadaEvent {
        QadaEvent(date: date.timeIntervalSince1970, prayer: prayer, delta: delta, kind: kind, undoes: undoes, clears: clears)
    }

    private func baseline(_ owed: [String: Int], at date: Date, importing: [String] = []) -> QadaBaseline {
        QadaBaseline(id: "b", setAt: date.timeIntervalSince1970, owed: owed, importedMisses: importing)
    }

    // MARK: Counts

    func testRemainingCountsOnlyEventsAfterTheBaseline() {
        let ledger = QadaLedger(
            baseline: baseline(["Fajr": 10, "Dhuhr": 10, "Asr": 10, "Maghrib": 10, "Isha": 10], at: date(2026, 3, 1)),
            events: [
                "before": event(date(2026, 2, 28), "Fajr", 4),
                "a": event(date(2026, 3, 1), "Fajr", 2),
                "b": event(date(2026, 3, 2), "Fajr", 1),
                "c": event(date(2026, 3, 2), "Isha", 3, .correction),
            ])
        XCTAssertEqual(ledger.remaining("Fajr"), 7)
        XCTAssertEqual(ledger.remaining("Isha"), 7)
        XCTAssertEqual(ledger.remaining("Dhuhr"), 10)
        XCTAssertEqual(ledger.totalOwed, 50)
        XCTAssertEqual(ledger.totalRemaining, 44)
        XCTAssertEqual(ledger.progress, 6.0 / 50.0, accuracy: 1e-9)
        XCTAssertFalse(ledger.isFinished)
    }

    func testRemainingNeverGoesBelowZero() {
        let ledger = QadaLedger(baseline: baseline(["Fajr": 1, "Dhuhr": 0, "Asr": 0, "Maghrib": 0, "Isha": 0], at: date(2026, 3, 1)),
                                events: ["a": event(date(2026, 3, 2), "Fajr", 5)])
        XCTAssertEqual(ledger.remaining("Fajr"), 0)
        XCTAssertTrue(ledger.isFinished)
        XCTAssertEqual(ledger.progress, 1)
    }

    func testWitrIsARowOnlyWhenIncluded() {
        let without = QadaLedger(baseline: baseline(QadaLedger.owedFromDays(3, includeWitr: false), at: date(2026, 1, 1)))
        XCTAssertEqual(without.prayers, QadaLedger.obligatory)
        XCTAssertEqual(without.totalOwed, 15)

        let with = QadaLedger(baseline: baseline(QadaLedger.owedFromDays(3, includeWitr: true), at: date(2026, 1, 1)))
        XCTAssertEqual(with.prayers, QadaLedger.obligatory + ["Witr"])
        XCTAssertEqual(with.totalOwed, 18)
    }

    func testNotSetUp() {
        let ledger = QadaLedger()
        XCTAssertFalse(ledger.isSetUp)
        XCTAssertEqual(ledger.totalRemaining, 0)
        XCTAssertFalse(ledger.isFinished)
        XCTAssertNil(ledger.lastUndoable)
    }

    // MARK: Undo

    func testUndoCancelsTheNewestMadeUpEntryOneAtATime() {
        var events: [String: QadaEvent] = [
            "a": event(date(2026, 3, 2, 8), "Fajr", 2),
            "b": event(date(2026, 3, 2, 9), "Dhuhr", 1),
            "fix": event(date(2026, 3, 2, 10), "Asr", 1, .correction),
        ]
        var ledger = QadaLedger(baseline: baseline(QadaLedger.owedFromDays(10, includeWitr: false), at: date(2026, 3, 1)), events: events)
        XCTAssertEqual(ledger.lastUndoable?.id, "b", "a correction is not undone from the menu")

        events["u1"] = event(date(2026, 3, 2, 11), "Dhuhr", -1, .undo, undoes: "b")
        ledger.events = events
        XCTAssertEqual(ledger.remaining("Dhuhr"), 10)
        XCTAssertEqual(ledger.lastUndoable?.id, "a")

        events["u2"] = event(date(2026, 3, 2, 12), "Fajr", -2, .undo, undoes: "a")
        ledger.events = events
        XCTAssertEqual(ledger.remaining("Fajr"), 10)
        XCTAssertNil(ledger.lastUndoable)
        XCTAssertEqual(ledger.madeUp(on: date(2026, 3, 2), calendar: calendar), 0)
        XCTAssertTrue(ledger.history(calendar: calendar).isEmpty, "a day whose undos cancelled everything is left out")
    }

    // MARK: Days

    /// A mistake taken back on a later day leaves the day it was made on, and costs the later day nothing.
    func testAnUndoOnALaterDayCountsOnTheDayOfItsEntry() {
        let ledger = QadaLedger(
            baseline: baseline(QadaLedger.owedFromDays(200, includeWitr: false), at: date(2026, 3, 1)),
            events: [
                "mistake": event(date(2026, 3, 10, 21), "Fajr", 100),
                "undo": event(date(2026, 3, 11, 7), "Fajr", -100, .undo, undoes: "mistake"),
                "real": event(date(2026, 3, 11, 8), "Fajr", 5),
            ])
        XCTAssertEqual(ledger.madeUp(on: date(2026, 3, 11), calendar: calendar), 5)
        XCTAssertEqual(ledger.madeUp(on: date(2026, 3, 10), calendar: calendar), 0)
        XCTAssertEqual(ledger.history(calendar: calendar).map(\.counts), [["Fajr": 5]])
        XCTAssertEqual(ledger.remaining("Fajr"), 195)
        // Three weeks on, the entry has left the 14 days and its undo must not stay behind in them.
        let late = QadaLedger(baseline: ledger.baseline, events: [
            "mistake": event(date(2026, 3, 10, 21), "Fajr", 100),
            "undo": event(date(2026, 3, 30, 7), "Fajr", -100, .undo, undoes: "mistake"),
            "real": event(date(2026, 3, 30, 8), "Fajr", 28),
        ])
        XCTAssertEqual(late.pace(now: date(2026, 3, 31), calendar: calendar), 2, accuracy: 1e-9)
    }

    /// An undo whose entry this device never had counts on its own day, as before.
    func testAnUndoWithoutItsEntryKeepsItsOwnDay() {
        let ledger = QadaLedger(events: ["undo": event(date(2026, 3, 11), "Fajr", -2, .undo, undoes: "gone"),
                                         "real": event(date(2026, 3, 11), "Fajr", 5)])
        XCTAssertEqual(ledger.madeUp(on: date(2026, 3, 11), calendar: calendar), 3)
    }

    func testHistoryAndTodayIgnoreCorrectionsButKeepEarlierBaselines() {
        let ledger = QadaLedger(
            baseline: baseline(QadaLedger.owedFromDays(10, includeWitr: false), at: date(2026, 3, 5)),
            events: [
                "old": event(date(2026, 3, 1), "Fajr", 2),
                "a": event(date(2026, 3, 6, 7), "Fajr", 1),
                "b": event(date(2026, 3, 6, 21), "Isha", 2),
                "fix": event(date(2026, 3, 6, 22), "Asr", 4, .correction),
            ])
        XCTAssertEqual(ledger.madeUp(on: date(2026, 3, 6), calendar: calendar), 3)
        let history = ledger.history(calendar: calendar)
        XCTAssertEqual(history.map(\.total), [3, 2])
        XCTAssertEqual(history.first?.counts, ["Fajr": 1, "Isha": 2])
        XCTAssertEqual(history.last?.start, calendar.startOfDay(for: date(2026, 3, 1)),
                       "made up before a recalculation still happened")
    }

    func testPaceUsesTheDaysSinceTheFirstEntryWhenThatIsFewer() {
        let now = date(2026, 3, 10, 20)
        let young = QadaLedger(baseline: baseline(QadaLedger.owedFromDays(100, includeWitr: false), at: date(2026, 3, 9)),
                               events: ["a": event(date(2026, 3, 9, 9), "Fajr", 3), "b": event(date(2026, 3, 10, 9), "Asr", 3)])
        XCTAssertEqual(young.pace(now: now, calendar: calendar), 3, accuracy: 1e-9)

        // Two a day on each of the last 14 days, and a big January day outside the window.
        var events: [String: QadaEvent] = ["first": event(date(2026, 1, 1), "Fajr", 50)]
        for back in 0..<14 {
            events["d\(back)"] = event(calendar.date(byAdding: .day, value: -back, to: date(2026, 3, 10, 9))!, "Dhuhr", 2)
        }
        let old = QadaLedger(baseline: baseline(QadaLedger.owedFromDays(100, includeWitr: false), at: date(2026, 1, 1)), events: events)
        XCTAssertEqual(old.pace(now: now, calendar: calendar), 2, accuracy: 1e-9)
    }

    func testEstimatedFinish() {
        let ledger = QadaLedger(baseline: baseline(["Fajr": 10, "Dhuhr": 0, "Asr": 0, "Maghrib": 0, "Isha": 0], at: date(2026, 3, 1)))
        let now = date(2026, 3, 1, 15)
        XCTAssertEqual(ledger.estimatedFinish(perDay: 3, now: now, calendar: calendar), calendar.startOfDay(for: date(2026, 3, 5)))
        XCTAssertNil(ledger.estimatedFinish(perDay: 0, now: now, calendar: calendar))
    }

    func testDaysFromADate() {
        // Up to, not including, the day regular prayer began.
        XCTAssertEqual(QadaLedger.days(from: date(2026, 1, 1), to: date(2026, 1, 10), subtracting: 0, calendar: calendar), 9)
        // A leap year's February, and a clock change (8 March 2026 in New York) are whole days.
        XCTAssertEqual(QadaLedger.days(from: date(2024, 2, 1, 23), to: date(2024, 3, 1, 1), subtracting: 0, calendar: calendar), 29)
        XCTAssertEqual(QadaLedger.days(from: date(2026, 3, 7, 23), to: date(2026, 3, 9, 0), subtracting: 0, calendar: calendar), 2)
        XCTAssertEqual(QadaLedger.days(from: date(2026, 1, 1), to: date(2026, 1, 10), subtracting: 4, calendar: calendar), 5)
        XCTAssertEqual(QadaLedger.days(from: date(2026, 1, 1), to: date(2026, 1, 10), subtracting: 40, calendar: calendar), 0)
        XCTAssertEqual(QadaLedger.days(from: date(2026, 1, 10), to: date(2026, 1, 1), subtracting: 0, calendar: calendar), 0)
    }

    // MARK: Tracker misses

    /// A count made from a range of days owes those days whole: a miss marked on one of them is not
    /// owed a second time, and one outside the range still is (2026-12-25).
    func testAMissInsideTheCountedDaysIsNotOwedTwice() {
        let misses = ["2025-01-09|Fajr", "2025-01-10|Fajr", "2025-01-19|Isha", "2025-01-20|Isha"]
        let outside = QadaLedger.misses(misses, outsideDaysFrom: "2025-01-10", to: "2025-01-20")
        XCTAssertEqual(outside, ["2025-01-09|Fajr", "2025-01-20|Isha"])
        let owed = QadaLedger.adding(misses: outside, to: QadaLedger.owedFromDays(10, includeWitr: false))
        XCTAssertEqual(owed["Fajr"], 11)
        XCTAssertEqual(owed["Isha"], 11)
        XCTAssertEqual(owed["Asr"], 10)
    }

    func testImportedMissesSettleOneByOneAndComeBackOnUndo() {
        let misses = ["2025-01-02|Fajr", "2025-01-01|Fajr", "2025-01-01|Isha"]
        let owed = QadaLedger.adding(misses: misses, to: QadaLedger.owedFromDays(0, includeWitr: false))
        XCTAssertEqual(owed["Fajr"], 2)
        XCTAssertEqual(owed["Isha"], 1)
        XCTAssertEqual(QadaLedger.misses(misses, for: "Fajr"), ["2025-01-01|Fajr", "2025-01-02|Fajr"])

        var ledger = QadaLedger(baseline: baseline(owed, at: date(2026, 3, 1), importing: misses))
        XCTAssertEqual(ledger.openImportedMisses, misses.sorted())

        ledger.events["a"] = event(date(2026, 3, 2), "Fajr", 1, clears: ["2025-01-01|Fajr"])
        XCTAssertEqual(ledger.openImportedMisses, ["2025-01-01|Isha", "2025-01-02|Fajr"])

        ledger.events["u"] = event(date(2026, 3, 2, 13), "Fajr", -1, .undo, undoes: "a")
        XCTAssertEqual(ledger.openImportedMisses, misses.sorted())
    }

    // MARK: Storage and Merge

    func testUnknownKindReadsAsACorrection() throws {
        let json = #"{"x":{"date":1,"prayer":"Fajr","delta":2,"kind":"somethingNew"},"y":{"date":2,"prayer":"Asr","delta":1}}"#
        let events = try JSONDecoder().decode([String: QadaEvent].self, from: Data(json.utf8))
        XCTAssertEqual(events["x"]?.kind, .correction)
        XCTAssertEqual(events["y"]?.kind, .madeUp)
    }

    #if HAS_ICLOUD_BACKUP
    func testAMergeRestoreKeepsBothDevicesLogsAndTheNewerSetup() throws {
        let encoder = JSONEncoder()
        let older = baseline(["Fajr": 5, "Dhuhr": 5, "Asr": 5, "Maghrib": 5, "Isha": 5], at: date(2026, 3, 1))
        var newer = baseline(["Fajr": 9, "Dhuhr": 9, "Asr": 9, "Maghrib": 9, "Isha": 9], at: date(2026, 3, 3))
        newer.id = "newer"
        let ours = ["a": event(date(2026, 3, 4), "Fajr", 1), "same": event(date(2026, 3, 4, 9), "Asr", 1)]
        let theirs = ["b": event(date(2026, 3, 4), "Fajr", 2), "same": event(date(2026, 3, 4, 9), "Asr", 1)]

        let merged = CloudMergeRules.merged(
            local: ["qadaBaselineData": try encoder.encode(older), "qadaLogData": try encoder.encode(ours)],
            incoming: ["qadaBaselineData": try encoder.encode(newer), "qadaLogData": try encoder.encode(theirs)])

        let mergedBaseline = try JSONDecoder().decode(QadaBaseline.self, from: try XCTUnwrap(merged["qadaBaselineData"] as? Data))
        XCTAssertEqual(mergedBaseline.id, "newer")
        let mergedLog = try JSONDecoder().decode([String: QadaEvent].self, from: try XCTUnwrap(merged["qadaLogData"] as? Data))
        XCTAssertEqual(Set(mergedLog.keys), ["a", "b", "same"])
        XCTAssertEqual(QadaLedger(baseline: mergedBaseline, events: mergedLog).remaining("Fajr"), 6)
    }
    #endif
}

/// The ledger against the host app's real stores: a tracker miss taken into the count settles in
/// both places, whichever side it is made up on. Every store is put back byte for byte afterwards.
@MainActor
final class QadaTrackerSyncTests: XCTestCase {
    private var saved: (baseline: Data, log: Data, marks: Data)?
    private let settings = Settings.shared

    /// A day more than a year back, far from anything live.
    private var day: Date {
        var components = DateComponents(year: 2025, month: 2, day: 4, hour: 12)
        components.timeZone = .current
        return Calendar(identifier: .gregorian).date(from: components)!
    }

    override func setUp() async throws {
        saved = (settings.qadaBaselineData, settings.qadaLogData, settings.prayerTrackerData)
        settings.resetQada()
    }

    override func tearDown() async throws {
        if let saved {
            settings.qadaBaselineData = saved.baseline
            settings.qadaLogData = saved.log
            settings.prayerTrackerData = saved.marks
            Settings.invalidateTrackerCaches()
        }
    }

    func testMakingUpAnImportedMissMarksItLateAndUndoPutsItBack() throws {
        settings.setPrayerMark("Fajr", on: day, mark: .missed)
        let key = settings.trackerDayKey(for: day) + "|Fajr"
        settings.saveQadaBaseline(owed: QadaLedger.adding(misses: [key], to: QadaLedger.owedFromDays(0, includeWitr: false)),
                                  importing: [key])
        XCTAssertEqual(settings.qadaLedger.remaining("Fajr"), 1)

        settings.logQadaMadeUp("Fajr")
        XCTAssertEqual(settings.prayerMark(for: "Fajr", on: day), .late)
        XCTAssertEqual(settings.qadaLedger.remaining("Fajr"), 0)
        XCTAssertTrue(settings.qadaLedger.openImportedMisses.isEmpty)

        settings.undoLastQada()
        XCTAssertEqual(settings.prayerMark(for: "Fajr", on: day), .missed)
        XCTAssertEqual(settings.qadaLedger.remaining("Fajr"), 1)
        XCTAssertEqual(settings.qadaLedger.openImportedMisses, [key])
    }

    func testAnsweringTheMissInTheTrackerSettlesTheCount() throws {
        settings.setPrayerMark("Isha", on: day, mark: .missed)
        settings.setPrayerMark("Asr", on: day, mark: .missed)
        let dayKey = settings.trackerDayKey(for: day)
        let misses = [dayKey + "|Isha", dayKey + "|Asr"]
        settings.saveQadaBaseline(owed: QadaLedger.adding(misses: misses, to: QadaLedger.owedFromDays(0, includeWitr: false)),
                                  importing: misses)

        // Prayed It Later: a prayer made up.
        settings.recordTrackerMark(.late, for: "Isha", on: day)
        // Not Missed: the count was wrong, a correction.
        settings.recordTrackerMark(nil, for: "Asr", on: day)

        let ledger = settings.qadaLedger
        XCTAssertEqual(ledger.totalRemaining, 0)
        XCTAssertTrue(ledger.openImportedMisses.isEmpty)
        XCTAssertEqual(ledger.madeUp(on: Date(), calendar: QadaCalendar.gregorian), 1, "only the prayer made up is in today's count")

        // A second answer for the same day settles nothing twice.
        settings.recordTrackerMark(.onTime, for: "Isha", on: day)
        XCTAssertEqual(settings.qadaLedger.events.count, 2)
    }

    /// The whole day, as its menu does it: cleared by mistake and marked missed again, every miss is owed again.
    func testAWholeDayClearedAndMarkedMissedAgainIsOwedAgain() throws {
        settings.setWholeDay(.missed, on: day)
        let dayKey = settings.trackerDayKey(for: day)
        // The five names the ledger keeps, whatever the day's rows are called: a traveler's read "Dhuhr/Asr".
        let marks = settings.canonicalMarks(forDayKey: dayKey)
        let misses = Settings.canonicalObligatoryPrayers.filter { marks[$0] == .missed }.map { dayKey + "|" + $0 }
        XCTAssertEqual(misses.count, 5)
        settings.saveQadaBaseline(owed: QadaLedger.adding(misses: misses, to: QadaLedger.owedFromDays(0, includeWitr: false)),
                                  importing: misses)
        let owed = settings.qadaLedger.totalRemaining
        settings.setWholeDay(nil, on: day)
        settings.settleQadaMisses(on: day)
        XCTAssertEqual(settings.qadaLedger.totalRemaining, owed - misses.count)
        settings.setWholeDay(.missed, on: day)
        settings.settleQadaMisses(on: day)
        XCTAssertEqual(settings.qadaLedger.totalRemaining, owed)
    }

    func testAMissClearedByAccidentAndSetAgainIsOwedAgain() throws {
        let key = settings.trackerDayKey(for: day) + "|Fajr"
        settings.setPrayerMark("Fajr", on: day, mark: .missed)
        settings.saveQadaBaseline(owed: QadaLedger.adding(misses: [key], to: QadaLedger.owedFromDays(9, includeWitr: false)),
                                  importing: [key])
        let gregorian = QadaCalendar.gregorian
        for answer in [nil, PrayerMark.late, .onTime] {
            settings.recordTrackerMark(answer, for: "Fajr", on: day)
            XCTAssertEqual(settings.qadaLedger.remaining("Fajr"), 9)
            settings.recordTrackerMark(.missed, for: "Fajr", on: day)
            XCTAssertEqual(settings.qadaLedger.remaining("Fajr"), 10, "marked missed again after \(String(describing: answer))")
            XCTAssertEqual(settings.qadaLedger.openImportedMisses, [key])
        }
        XCTAssertEqual(settings.qadaLedger.madeUp(on: Date(), calendar: gregorian), 0, "none of it was a prayer made up")
        XCTAssertTrue(settings.qadaLedger.history(calendar: gregorian).isEmpty)
        XCTAssertNil(settings.qadaLedger.lastUndoable)

        // Marked missed when it already was: nothing to take back.
        let events = settings.qadaLedger.events.count
        settings.recordTrackerMark(.missed, for: "Fajr", on: day)
        XCTAssertEqual(settings.qadaLedger.events.count, events)
    }
}
