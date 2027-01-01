import XCTest
@testable import iPhone

/// The Rakah Counter's link to the Prayer Tracker (2026-12-22): which prayer a count of rakahs at a
/// time of day was, and the watch's answers on their way to the phone. Plain Swift on a made-up day,
/// so nothing here needs a location, a clock or a tracker.
final class RakahTrackerLinkTests: XCTestCase {
    private typealias Slot = RakahTrackerLink.Slot

    /// A day's times as hours after midnight: Fajr 5, sunrise 6:30, Dhuhr 12, Asr 15:30, Maghrib 18,
    /// Isha 19:30, the middle of the night 23:30.
    private func at(_ hours: Double) -> Date { Date(timeIntervalSince1970: 1_800_000_000 + hours * 3600) }

    private func day(marked: Set<String> = []) -> [Slot] {
        [
            Slot(name: "Fajr", begins: at(5), ends: at(6.5), rakahs: [2], isMarked: marked.contains("Fajr")),
            Slot(name: "Dhuhr", begins: at(12), ends: at(15.5), rakahs: [4], isMarked: marked.contains("Dhuhr")),
            Slot(name: "Asr", begins: at(15.5), ends: at(18), rakahs: [4], isMarked: marked.contains("Asr")),
            Slot(name: "Maghrib", begins: at(18), ends: at(19.5), rakahs: [3], isMarked: marked.contains("Maghrib")),
            Slot(name: "Isha", begins: at(19.5), ends: at(23.5), rakahs: [4], isMarked: marked.contains("Isha")),
        ]
    }

    private var travelingDay: [Slot] {
        [
            Slot(name: "Fajr", begins: at(5), ends: at(6.5), rakahs: [2], isMarked: false),
            Slot(name: "Dhuhr/Asr", begins: at(12), ends: at(18), rakahs: [2, 2], isMarked: false),
            Slot(name: "Maghrib/Isha", begins: at(18), ends: at(23.5), rakahs: [3, 2], isMarked: false),
        ]
    }

    private func match(_ counted: Int, _ hours: Double, in slots: [Slot]? = nil, shortens: Bool = false) -> RakahTrackerLink.Match? {
        RakahTrackerLink.match(counted: counted, at: at(hours), slots: slots ?? day(), shortens: shortens)
    }

    // MARK: The count and the time name the prayer

    func testTheCountAndTheTimeNameEachOfTheFive() {
        XCTAssertEqual(match(2, 5.5)?.slot.name, "Fajr")
        XCTAssertEqual(match(4, 13)?.slot.name, "Dhuhr")
        XCTAssertEqual(match(4, 16)?.slot.name, "Asr")
        XCTAssertEqual(match(3, 18.2)?.slot.name, "Maghrib")
        XCTAssertEqual(match(4, 21)?.slot.name, "Isha")
    }

    func testAPrayerInItsTimeIsNotAskedAboutLateness() throws {
        let dhuhr = try XCTUnwrap(match(4, 13))
        XCTAssertFalse(dhuhr.offersLate)
        XCTAssertTrue(dhuhr.asks)
    }

    func testACountThatIsNotThePrayersRakahsNamesNothing() {
        XCTAssertNil(match(2, 13), "two at Dhuhr is a sunnah, or a prayer stopped early")
        XCTAssertNil(match(3, 13))
        XCTAssertNil(match(4, 18.2), "four at Maghrib")
        XCTAssertNil(match(3, 5.5), "three at Fajr")
        XCTAssertNil(match(1, 13))
        XCTAssertNil(match(0, 13))
        XCTAssertNil(match(5, 13), "the plus button went past the prayer")
    }

    func testBeforeTheFirstPrayerOfTheDayNamesNothing() {
        XCTAssertNil(match(2, 4.5))
    }

    func testTwoRakahsAfterSunriseAreNotFajr() {
        XCTAssertNil(match(2, 7), "Duhaa, not a late Fajr")
        XCTAssertNil(match(2, 11.9))
    }

    func testThePrayerChangesTheMomentTheNextOneBegins() {
        XCTAssertEqual(match(4, 15.49)?.slot.name, "Dhuhr")
        XCTAssertEqual(match(4, 15.5)?.slot.name, "Asr")
        XCTAssertEqual(match(2, 5)?.slot.name, "Fajr", "at the very minute it begins")
        XCTAssertNil(match(4, 18), "Asr's time ended as Maghrib began, and four is not Maghrib")
    }

    func testIshaIsStillAskedAboutAfterTheMiddleOfTheNightWithLateOffered() throws {
        let before = try XCTUnwrap(match(4, 23.4))
        XCTAssertFalse(before.offersLate)
        // One in the morning of the next civil day: still the evening's Isha.
        let after = try XCTUnwrap(match(4, 25))
        XCTAssertEqual(after.slot.name, "Isha")
        XCTAssertTrue(after.offersLate)
        XCTAssertNil(match(3, 25), "three after midnight is Witr, not Isha")
    }

    func testAnAnsweredPrayerIsFoundButNotAsked() throws {
        let dhuhr = try XCTUnwrap(RakahTrackerLink.match(counted: 4, at: at(13), slots: day(marked: ["Dhuhr"]), shortens: false))
        XCTAssertEqual(dhuhr.slot.name, "Dhuhr")
        XCTAssertFalse(dhuhr.asks)
    }

    func testAnEndThatIsNotKnownCountsAsStillRunning() throws {
        let slots = [Slot(name: "Dhuhr", begins: at(12), ends: nil, rakahs: [4], isMarked: false)]
        let dhuhr = try XCTUnwrap(match(4, 17, in: slots))
        XCTAssertFalse(dhuhr.offersLate)
    }

    func testTheOrderOfTheSlotsDoesNotMatter() {
        XCTAssertEqual(match(4, 16, in: day().reversed())?.slot.name, "Asr")
    }

    // MARK: Traveling and Friday

    func testATravelerPraysAFourAsTwo() {
        XCTAssertEqual(match(2, 13, shortens: true)?.slot.name, "Dhuhr")
        XCTAssertEqual(match(2, 21, shortens: true)?.slot.name, "Isha")
        XCTAssertEqual(match(4, 13, shortens: true)?.slot.name, "Dhuhr", "behind a resident imam it is four")
        XCTAssertNil(match(2, 18.2, shortens: true), "Maghrib is never shortened")
        XCTAssertEqual(match(2, 5.5, shortens: true)?.slot.name, "Fajr")
    }

    func testACombinedRowTakesEitherOfItsPrayers() throws {
        XCTAssertEqual(match(2, 13, in: travelingDay, shortens: true)?.slot.name, "Dhuhr/Asr")
        XCTAssertEqual(match(3, 19, in: travelingDay, shortens: true)?.slot.name, "Maghrib/Isha")
        XCTAssertEqual(match(2, 19, in: travelingDay, shortens: true)?.slot.name, "Maghrib/Isha")
        XCTAssertNil(match(3, 13, in: travelingDay, shortens: true))
        let late = try XCTUnwrap(match(2, 25, in: travelingDay, shortens: true))
        XCTAssertTrue(late.offersLate, "the combined evening row ends where Isha does")
    }

    func testFridayNoonIsTwoAtTheMasjidOrFourAtHome() {
        XCTAssertEqual(RakahTrackerLink.rakahs(of: "Jumuah", listed: "2"), [2, 4])
        let friday = [Slot(name: "Jumuah", begins: at(12), ends: at(15.5),
                           rakahs: RakahTrackerLink.rakahs(of: "Jumuah", listed: "2"), isMarked: false)]
        XCTAssertEqual(match(2, 13, in: friday)?.slot.name, "Jumuah")
        XCTAssertEqual(match(4, 13, in: friday)?.slot.name, "Jumuah")
        XCTAssertNil(match(3, 13, in: friday))
    }

    func testThePrayerTablesTextBecomesNumbers() {
        XCTAssertEqual(RakahTrackerLink.rakahs(of: "Dhuhr", listed: "4"), [4])
        XCTAssertEqual(RakahTrackerLink.rakahs(of: "Dhuhr/Asr", listed: "2 and 2"), [2, 2])
        XCTAssertEqual(RakahTrackerLink.rakahs(of: "Maghrib/Isha", listed: "3 and 2"), [3, 2])
        XCTAssertEqual(RakahTrackerLink.rakahs(of: "Night Prayer", listed: "2+"), [])
        XCTAssertEqual(RakahTrackerLink.rakahs(of: "Shurooq", listed: "0"), [])
        XCTAssertEqual(RakahTrackerLink.rakahs(of: "Fajr", listed: ""), [])
    }

    // MARK: The watch's answers

    private func answer(_ name: String = "Dhuhr", given seconds: Double) -> RakahWatchAnswer {
        RakahWatchAnswer(prayerName: name, begins: at(12), day: at(12), mark: "onTime",
                         answeredAt: Date(timeIntervalSince1970: 1_800_050_000 + seconds))
    }

    func testAnAnswerSurvivesTheTripAsAPropertyList() throws {
        let sent = answer(given: 0.25)
        let data = try PropertyListSerialization.data(fromPropertyList: [sent.plist], format: .binary, options: 0)
        let received = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        XCTAssertEqual(RakahWatchAnswers.decode(received), [sent])
    }

    func testAnAnswerCarriesTheDayItIsFiledUnder() throws {
        // An Isha that begins after midnight belongs to the evening before.
        let sent = RakahWatchAnswer(prayerName: "Isha", begins: at(24.5), day: at(12), mark: "late",
                                    answeredAt: Date(timeIntervalSince1970: 1_800_100_000))
        XCTAssertEqual(RakahWatchAnswers.decode([sent.plist]).first?.day, at(12))
        // One that says no day is filed under the day its prayer began on.
        var bare = sent.plist
        bare["d"] = nil
        XCTAssertEqual(RakahWatchAnswers.decode([bare]).first?.day, at(24.5))
    }

    func testABrokenEntryIsLeftOutAndTheRestKept() {
        let good = answer(given: 1)
        let payload: [Any] = [
            ["n": "", "b": 1.0, "m": "onTime", "a": 2.0],
            ["b": 1.0, "m": "onTime", "a": 2.0],
            ["n": "Asr", "b": Double.nan, "m": "onTime", "a": 2.0],
            "not a dictionary",
            good.plist,
        ]
        XCTAssertEqual(RakahWatchAnswers.decode(payload), [good])
        XCTAssertEqual(RakahWatchAnswers.decode(nil), [])
        XCTAssertEqual(RakahWatchAnswers.decode("text"), [])
    }

    func testTheWatchKeepsOnlyItsLastFewAnswers() {
        var answers: [RakahWatchAnswer] = []
        for index in 0..<12 { answers = RakahWatchAnswers.appending(answer(given: Double(index)), to: answers) }
        XCTAssertEqual(answers.count, RakahWatchAnswers.kept)
        XCTAssertEqual(answers.first, answer(given: 4))
        XCTAssertEqual(answers.last, answer(given: 11))
    }

    func testThePhoneTakesEachAnswerOnceOldestFirst() {
        let payload: [Any] = [answer(given: 30).plist, answer("Asr", given: 10).plist, answer("Isha", given: 20).plist]
        XCTAssertEqual(RakahWatchAnswers.unseen(in: payload, seen: []).map(\.prayerName), ["Asr", "Isha", "Dhuhr"])
        let taken = [answer(given: 10).answeredAt.timeIntervalSince1970, answer(given: 30).answeredAt.timeIntervalSince1970]
        XCTAssertEqual(RakahWatchAnswers.unseen(in: payload, seen: taken).map(\.prayerName), ["Isha"])
        // The same payload again, as the channel sends it after every other change on the watch.
        let all = taken + [answer(given: 20).answeredAt.timeIntervalSince1970]
        XCTAssertEqual(RakahWatchAnswers.unseen(in: payload, seen: all), [])
    }

    func testTheWatchDoesNotAskTwiceAboutAPrayerItAnswered() {
        let sent = [answer(given: 0)]
        XCTAssertTrue(RakahWatchAnswers.holds("Dhuhr", begins: at(12), in: sent))
        XCTAssertTrue(RakahWatchAnswers.holds("Dhuhr", begins: at(12).addingTimeInterval(20), in: sent), "a minute's drift in the times")
        XCTAssertFalse(RakahWatchAnswers.holds("Asr", begins: at(12), in: sent))
        XCTAssertFalse(RakahWatchAnswers.holds("Dhuhr", begins: at(36), in: sent), "tomorrow's Dhuhr")
    }

    // MARK: Who is asked

    /// Found 2026-12-22 on the first real screen: the question was tied to the tracker SHOWING on
    /// the Adhan tab, and it waits off that tab for anyone who has not marked a prayer
    /// yet, so a new reader was never asked. Only a tracker put away by hand silences it.
    func testOnlyATrackerPutAwayByHandSilencesTheQuestion() {
        XCTAssertTrue(RakahTrackerLink.raisesQuestion(asks: true, trackerChoice: nil), "never chosen: asked")
        XCTAssertTrue(RakahTrackerLink.raisesQuestion(asks: true, trackerChoice: true))
        XCTAssertFalse(RakahTrackerLink.raisesQuestion(asks: true, trackerChoice: false), "put away by hand")
        // An answered prayer is never asked about, whatever the choice.
        XCTAssertFalse(RakahTrackerLink.raisesQuestion(asks: false, trackerChoice: nil))
        XCTAssertFalse(RakahTrackerLink.raisesQuestion(asks: false, trackerChoice: true))
    }
}

// MARK: - Against the real tracker

/// The link's app side, on the host app's real stores: a day more than a year back, in Mecca, with
/// every store put back byte for byte afterwards (the pattern of PrayerTrackerExtrasTests). Asr is
/// the prayer used: four rakahs on every day of the week, and in the same calendar day as its noon
/// in nearly every time zone a test can run in.
@MainActor
final class RakahTrackerLinkStoreTests: XCTestCase {
    private let mecca = Location(city: "Mecca", latitude: 21.4225, longitude: 39.8262)
    private static let seenKey = "rakahWatchAnswersSeen"

    private struct Saved {
        var marks = Data(), exempt = Data()
        var location: Location?
        var travelAutomatic = false, travelingMode = false
        var seen: Any?
        var sectionChoices = ""
    }
    private static var saved: Saved?

    private var day: Date {
        let calendar = Calendar.current
        let back = calendar.date(byAdding: .day, value: -400, to: calendar.startOfDay(for: Date()))!
        return calendar.date(bySettingHour: 12, minute: 0, second: 0, of: back)!
    }

    override func setUp() async throws {
        try await super.setUp()
        let settings = Settings.shared
        if Self.saved == nil {
            Self.saved = Saved(
                marks: settings.prayerTrackerData, exempt: settings.trackerExemptDaysData,
                location: settings.currentLocation,
                travelAutomatic: settings.travelAutomatic, travelingMode: settings.travelingMode,
                seen: UserDefaults.standard.object(forKey: Self.seenKey),
                sectionChoices: settings.tabSectionChoicesRaw)
        }
        settings.currentLocation = mecca
        settings.travelAutomatic = false
        settings.travelingMode = false
        settings.setTrackerExempt(false, on: day)
        settings.setWholeDay(nil, on: day)
        UserDefaults.standard.clearForTest(Self.seenKey)
    }

    override func tearDown() async throws {
        let settings = Settings.shared
        if let saved = Self.saved {
            settings.prayerTrackerData = saved.marks
            settings.trackerExemptDaysData = saved.exempt
            Settings.invalidateTrackerCaches()
            settings.travelingMode = saved.travelingMode
            settings.travelAutomatic = saved.travelAutomatic
            settings.currentLocation = saved.location
            UserDefaults.standard.set(saved.seen, forKey: Self.seenKey)
            if settings.tabSectionChoicesRaw != saved.sectionChoices { settings.tabSectionChoicesRaw = saved.sectionChoices }
        }
        try await super.tearDown()
    }

    /// Five minutes into Asr on the test day.
    private func inAsr() throws -> Date {
        let asr = try XCTUnwrap(Settings.shared.trackableSlots(for: day).first { $0.nameTransliteration == "Asr" })
        return asr.time.addingTimeInterval(300)
    }

    private func answer(_ name: String = "Asr", begins: Date, day: Date? = nil, mark: String = "onTime",
                        stamp: Double = 0.5) -> [Any] {
        [RakahWatchAnswer(prayerName: name, begins: begins, day: day ?? self.day, mark: mark,
                          answeredAt: Date(timeIntervalSince1970: 1_700_000_000 + stamp)).plist]
    }

    // MARK: The question

    func testFourRakahsInAsrsTimeAreAsr() throws {
        let settings = Settings.shared
        let moment = try inAsr()
        let question = try XCTUnwrap(settings.rakahTrackerQuestion(counted: 4, at: moment))
        XCTAssertEqual(question.prayerName, "Asr")
        XCTAssertTrue(question.asks)
        XCTAssertFalse(question.offersLate)
        XCTAssertTrue(Calendar.current.isDate(question.day, inSameDayAs: day))
        XCTAssertNil(settings.rakahTrackerQuestion(counted: 3, at: moment))
        XCTAssertNil(settings.rakahTrackerQuestion(counted: 2, at: moment), "two for a four only while traveling")
    }

    func testAnAnsweredPrayerIsNamedButNotAskedAbout() throws {
        let settings = Settings.shared
        let moment = try inAsr()
        settings.setPrayerMark("Asr", on: day, mark: .late)
        let question = try XCTUnwrap(settings.rakahTrackerQuestion(counted: 4, at: moment))
        XCTAssertFalse(question.asks)
    }

    func testAPausedDayAsksNothing() throws {
        let settings = Settings.shared
        let moment = try inAsr()
        settings.setTrackerExempt(true, on: day)
        XCTAssertNil(settings.rakahTrackerQuestion(counted: 4, at: moment))
    }

    /// The Watch has no pause switch: the phone's reaches it in the sync payload, and until 2027-01-01 it did not, so
    /// the Watch went on asking about a prayer nobody owed.
    func testThePhonesPauseSilencesTheWatchAndItsEndBringsTheQuestionBack() throws {
        let settings = Settings.shared
        let moment = try inAsr()
        let before = (active: settings.mensesPauseActive, stamp: settings.mensesPauseStartStamp)
        defer { (settings.mensesPauseStartStamp, settings.mensesPauseActive) = (before.stamp, before.active) }

        (settings.mensesPauseStartStamp, settings.mensesPauseActive) = (Settings.pauseStamp(for: day), true)
        let paused = try XCTUnwrap(settings.watchSyncSnapshot()[Settings.trackerPauseKey], "the phone says when it began")
        (settings.mensesPauseStartStamp, settings.mensesPauseActive) = (0, false)
        let over = try XCTUnwrap(settings.watchSyncSnapshot()[Settings.trackerPauseKey], "and that it is over")

        // What the Watch does with each.
        settings.applyTrackerPause(paused)
        XCTAssertTrue(settings.isTrackerExempt(on: day))
        XCTAssertNil(settings.rakahTrackerQuestion(counted: 4, at: moment))
        let eve = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: -1, to: day))
        XCTAssertFalse(settings.isTrackerExempt(on: eve), "the day before it is tracked as ever")

        settings.applyTrackerPause(nil)
        settings.applyTrackerPause("soon")
        XCTAssertNil(settings.rakahTrackerQuestion(counted: 4, at: moment), "a payload that says nothing changes nothing")

        settings.applyTrackerPause(over)
        XCTAssertFalse(settings.isTrackerExempt(on: day))
        XCTAssertTrue(try XCTUnwrap(settings.rakahTrackerQuestion(counted: 4, at: moment)).asks)
    }

    func testTravelingTwoRakahsInAsrsTimeAreAsr() throws {
        let settings = Settings.shared
        let moment = try inAsr()
        settings.travelingMode = true
        let question = try XCTUnwrap(settings.rakahTrackerQuestion(counted: 2, at: moment))
        // Asr by itself, or the combined row that holds it.
        XCTAssertTrue(Settings.canonicalCoverage(of: question.prayerName).contains("Asr"))
    }

    // MARK: Who is asked

    func testATrackerNobodyChoseStillAsks() throws {
        let settings = Settings.shared
        settings.setTabSectionChoice(.adhanTracker, nil)
        let question = try XCTUnwrap(settings.rakahTrackerQuestion(counted: 4, at: try inAsr()))
        // Whether or not the section is on the tab right now.
        XCTAssertTrue(settings.raisesRakahTrackerQuestion(question))
    }

    func testATrackerPutAwayByHandIsNamedButNotAskedAbout() throws {
        let settings = Settings.shared
        settings.setTabSectionChoice(.adhanTracker, false)
        let question = try XCTUnwrap(settings.rakahTrackerQuestion(counted: 4, at: try inAsr()))
        XCTAssertTrue(question.asks, "LAST PRAYER still names it, with the tracker's answers")
        XCTAssertFalse(settings.raisesRakahTrackerQuestion(question))
    }

    func testAnAnswerGivenSinceTheMatchIsNotAskedAgain() throws {
        let settings = Settings.shared
        settings.setTabSectionChoice(.adhanTracker, nil)
        let question = try XCTUnwrap(settings.rakahTrackerQuestion(counted: 4, at: try inAsr()))
        settings.setPrayerMark("Asr", on: day, mark: .onTime)
        XCTAssertFalse(settings.raisesRakahTrackerQuestion(question))
    }

    // MARK: The watch's yes

    func testAWatchYesMarksAnUnmarkedPrayerAndOnlyOnce() throws {
        let settings = Settings.shared
        let payload = answer(begins: try inAsr())
        settings.applyWatchRakahAnswers(payload)
        XCTAssertEqual(settings.prayerMark(for: "Asr", on: day), .onTime)
        // Cleared on the phone afterwards: the same payload, which the watch keeps sending with
        // every other change, does not bring it back.
        settings.setPrayerMark("Asr", on: day, mark: nil)
        settings.applyWatchRakahAnswers(payload)
        XCTAssertNil(settings.prayerMark(for: "Asr", on: day))
    }

    func testAWatchYesNeverReplacesThePhonesAnswer() throws {
        let settings = Settings.shared
        settings.setPrayerMark("Asr", on: day, mark: .missed)
        settings.applyWatchRakahAnswers(answer(begins: try inAsr()))
        XCTAssertEqual(settings.prayerMark(for: "Asr", on: day), .missed)
    }

    func testAWatchAnswerThatMakesNoSenseChangesNothing() throws {
        let settings = Settings.shared
        let moment = try inAsr()
        let before = settings.prayerTrackerData
        // Not a prayer the tracker holds; not a yes; a prayer that has not begun yet.
        settings.applyWatchRakahAnswers(answer("Duhaa", begins: moment, stamp: 1))
        settings.applyWatchRakahAnswers(answer(begins: moment, mark: "missed", stamp: 2))
        settings.applyWatchRakahAnswers(answer(begins: moment, mark: "nonsense", stamp: 3))
        let tomorrow = Date().addingTimeInterval(86_400)
        settings.applyWatchRakahAnswers(answer(begins: tomorrow, day: tomorrow, stamp: 4))
        XCTAssertEqual(settings.prayerTrackerData, before)
        // A paused day.
        settings.setTrackerExempt(true, on: day)
        settings.applyWatchRakahAnswers(answer(begins: moment, stamp: 5))
        XCTAssertNil(settings.prayerMark(for: "Asr", on: day))
    }

    func testAnIshaThatBeganAfterMidnightIsFiledUnderItsEvening() {
        let settings = Settings.shared
        let nextDay = day.addingTimeInterval(86_400)
        settings.setPrayerMark("Isha", on: nextDay, mark: nil)
        // It began half an hour into the next calendar day, and belongs to this one.
        settings.applyWatchRakahAnswers(answer("Isha", begins: day.addingTimeInterval(12.5 * 3600), mark: "late"))
        XCTAssertEqual(settings.prayerMark(for: "Isha", on: day), .late)
        XCTAssertNil(settings.prayerMark(for: "Isha", on: nextDay))
    }
}
