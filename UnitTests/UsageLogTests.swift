import XCTest
@testable import iPhone

/// The rules of the usage record (UsageLog.swift): a stretch of time lands in the hours and the days it
/// fell in, names survive the file, and joining or trimming never loses or doubles a number.
final class UsageLogTests: XCTestCase {
    private let calendar = Calendar.current

    private func date(_ day: Int, _ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour, minute: minute, second: second))!
    }

    func testAStretchIsCutWhereTheClockStrikes() {
        let pieces = UsageBook.hours(from: date(10, 9, 58), to: date(10, 10, 3), calendar: calendar)
        XCTAssertEqual(pieces.map(\.hour), [9, 10])
        XCTAssertEqual(pieces.map(\.seconds), [120, 180])
        XCTAssertEqual(Set(pieces.map(\.day)), ["2026-03-10"])
    }

    func testAStretchAcrossMidnightIsTwoDays() {
        let pieces = UsageBook.hours(from: date(10, 23, 30), to: date(11, 1, 15), calendar: calendar)
        XCTAssertEqual(pieces.map(\.day), ["2026-03-10", "2026-03-11", "2026-03-11"])
        XCTAssertEqual(pieces.map(\.hour), [23, 0, 1])
        XCTAssertEqual(pieces.map(\.seconds), [1800, 3600, 900])
    }

    func testNothingIsCountedBackwards() {
        XCTAssertTrue(UsageBook.hours(from: date(10, 9, 0), to: date(10, 8, 0), calendar: calendar).isEmpty)
        XCTAssertTrue(UsageBook.hours(from: date(10, 9, 0), to: date(10, 9, 0), calendar: calendar).isEmpty)
    }

    /// Counted a little at a time, as a recitation is, the seconds are those of one stretch.
    func testPiecesAddUpToTheWhole() {
        var whole = UsageBook(), pieces = UsageBook()
        let start = date(10, 20, 59, 13), end = date(10, 22, 4, 41)
        whole.record(.tab(.quran), from: start, to: end, calendar: calendar)
        var cursor = start
        while cursor < end {
            let next = min(cursor.addingTimeInterval(6.4), end)
            pieces.record(.tab(.quran), from: cursor, to: next, calendar: calendar)
            cursor = next
        }
        XCTAssertEqual(whole, pieces)
        XCTAssertEqual(whole.days["2026-03-10"]?.values.reduce(0, +), 3928)
    }

    func testListeningCountsByHourSurahAndReciter() {
        var book = UsageBook()
        let counted = book.record(.listening(surah: 18, reciter: "Mishary Rashid Alafasy"), from: date(10, 6, 50), to: date(10, 7, 10), calendar: calendar)
        XCTAssertEqual(counted, 1200)
        let day = book.days["2026-03-10"]
        XCTAssertEqual(day?[UsageCounter.listening(hour: 6).key], 600)
        XCTAssertEqual(day?[UsageCounter.listening(hour: 7).key], 600)
        XCTAssertEqual(day?[UsageCounter.listenedSurah(18).key], 1200)
        XCTAssertEqual(day?[UsageCounter.listenedReciter("Mishary Rashid Alafasy").key], 1200)
    }

    func testEveryNameComesBackFromTheFile() {
        var counters: [UsageCounter] = [
            .reading(surah: 2), .listenedSurah(114), .listenedReciter("Abdul Basit (Mujawwad) No. 2"), .opens, .longestSitting, .searches,
            .hadithBook("riyad_assalihin"), .dhikr(phrase: 3), .dhikr(phrase: -1), .article("GodView"), .resource("commonDuas"),
            .tafsir, .askedAI, .shared, .qibla,
            .readingAs(pages: true), .readingAs(pages: false), .readingRiwayah(""), .readingRiwayah("warsh"), .ayah(surah: 2, ayah: 255),
            .marked(prayer: 0, step: 0), .marked(prayer: 4, step: 36),
        ]
        counters += (0..<UsageStay.count).map { .stay($0) }
        counters += UsageDoor.allCases.map { .arrived($0) }
        for from in UsageArea.allCases { counters += UsageArea.allCases.filter { $0 != from }.map { .move(from: from, to: $0) } }
        for hour in 0..<24 {
            counters += [.listening(hour: hour), .readingHour(hour), .hadithHour(hour), .dhikrHour(hour)]
            counters += UsageArea.allCases.map { .time($0, hour: hour) }
        }
        for counter in counters { XCTAssertEqual(UsageCounter(key: counter.key), counter, counter.key) }
        XCTAssertEqual(Set(counters.map(\.key)).count, counters.count, "two counters share a name")
        // A later build's names, and a damaged one, are passed over.
        for unknown in ["", "z", "t.24.q", "t.3.z", "t.q", "q.x", "l.-1", "qh.24", "bh.x", "y.2", "y.2.x", "w.6", "w.-1", "v.z", "m.a", "m.az", "p.5.1", "p.1"] { XCTAssertNil(UsageCounter(key: unknown), unknown) }
    }

    /// Reading counts the same seconds four ways, and each adds up to the whole.
    func testReadingCountsBySurahHourLayoutAndRiwayah() {
        var book = UsageBook()
        book.record(.reading(surah: 18, asPages: true, riwayah: ""), from: date(10, 6, 50), to: date(10, 7, 10), calendar: calendar)
        book.record(.reading(surah: 18, asPages: false, riwayah: "warsh"), from: date(10, 7, 10), to: date(10, 7, 15), calendar: calendar)
        let day = YouDay(book.days["2026-03-10"] ?? [:])
        XCTAssertEqual(day.reading, [18: 1500])
        XCTAssertEqual(day.readHours[6], 600)
        XCTAssertEqual(day.readHours[7], 900)
        XCTAssertEqual([day.asPages, day.asList], [1200, 300])
        XCTAssertEqual(day.riwayat, ["": 1200, "warsh": 300])
    }

    func testAStayFallsInOneStep() {
        XCTAssertEqual([0, 59, 60, 299, 300, 900, 1_799, 1_800, 3_599, 3_600, 40_000].map(UsageStay.step), [0, 0, 1, 1, 2, 3, 3, 4, 4, 5, 5])
    }

    /// A stay taken up again within the minute is counted once, at its whole length.
    func testACountIsTakenBack() {
        var book = UsageBook()
        book.add(.stay(1), 2, on: "2026-03-10")
        book.takeBack(.stay(1), on: "2026-03-10")
        XCTAssertEqual(book.days["2026-03-10"], [UsageCounter.stay(1).key: 1])
        book.takeBack(.stay(1), on: "2026-03-10")
        book.takeBack(.stay(1), on: "2026-03-10")
        book.takeBack(.stay(4), on: "2026-03-09")
        XCTAssertNil(book.days["2026-03-10"]?[UsageCounter.stay(1).key])
        XCTAssertNil(book.days["2026-03-09"])
    }

    /// What the file holds reaches the page's day whole.
    func testADayReadsItsCounters() {
        let areas = UsageArea.allCases
        let day = YouDay([
            UsageCounter.ayah(surah: 2, ayah: 255).key: 4, UsageCounter.ayah(surah: 114, ayah: 6).key: 1,
            UsageCounter.stay(5).key: 2, UsageCounter.move(from: .quran, to: .hadith).key: 7,
            UsageCounter.arrived(.notification).key: 3, UsageCounter.arrived(.link).key: 1,
            UsageCounter.marked(prayer: 3, step: 12).key: 1, UsageCounter.dhikrHour(5).key: 33, UsageCounter.hadithHour(23).key: 2,
        ])
        XCTAssertEqual(day.ayahs, [2_255: 4, 114_006: 1])
        XCTAssertEqual(day.stays, [0, 0, 0, 0, 0, 2])
        XCTAssertEqual(day.moves[areas.firstIndex(of: .quran)! * areas.count + areas.firstIndex(of: .hadith)!], 7)
        XCTAssertEqual(day.moves.reduce(0, +), 7)
        XCTAssertEqual([day.byNotification, day.byLink], [3, 1])
        XCTAssertEqual(day.marked, [312: 1])
        XCTAssertEqual([day.dhikrHours[5], day.hadithHours[23]], [33, 2])
    }

    func testJoiningAddsAndKeepsTheLongestSitting() {
        var now = UsageBook()
        now.add(.opens, 2, on: "2026-03-10")
        now.raise(.longestSitting, to: 300, on: "2026-03-10")
        now.join(["2026-03-10": [UsageCounter.opens.key: 5, UsageCounter.longestSitting.key: 900], "2026-03-09": [UsageCounter.searches.key: 1]])
        XCTAssertEqual(now.days["2026-03-10"], [UsageCounter.opens.key: 7, UsageCounter.longestSitting.key: 900])
        XCTAssertEqual(now.days["2026-03-09"], [UsageCounter.searches.key: 1])
        now.raise(.longestSitting, to: 600, on: "2026-03-10")
        XCTAssertEqual(now.days["2026-03-10"]?[UsageCounter.longestSitting.key], 900)
    }

    func testTheOldestDaysGoFirst() {
        var book = UsageBook()
        for day in 10...19 { book.add(.opens, on: "2026-03-\(day)") }
        XCTAssertEqual(book.trimmed(to: 3).keys.sorted(), ["2026-03-17", "2026-03-18", "2026-03-19"])
        XCTAssertEqual(book.trimmed(to: 30).count, 10)
    }

    // MARK: The page

    func testTheLastDaysEndOnTheDayAsked() {
        XCTAssertEqual(YouRecord.keys(from: "", to: "2026-03-02", atMost: 3), ["2026-02-28", "2026-03-01", "2026-03-02"])
        XCTAssertEqual(YouRecord.keys(from: "2026-02-28", to: "2026-03-02"), ["2026-02-28", "2026-03-01", "2026-03-02"])
        XCTAssertEqual(YouRecord.keys(from: "2026-03-02", to: "2026-03-02"), ["2026-03-02"])
    }

    /// A run bridges the one day forgiven in a month and not the second, as the app's streak does.
    func testRunsForgiveOneDayAMonth() {
        var record = YouRecord()
        record.today = "2026-03-12"
        for day in 1...12 where day != 4 && day != 9 {
            let key = "2026-03-" + (day < 10 ? "0\(day)" : "\(day)")
            record.days[key, default: YouDay()].activity = [.dhikr: 33]
        }
        let runs = record.runs(from: "2026-03-01", done: { $0.actions > 0 }, forgives: true)
        XCTAssertEqual(runs.map(\.start), [0, 9])
        XCTAssertEqual(runs.map(\.span), [8, 3])
        XCTAssertEqual(runs.map(\.days), [7, 3])
        XCTAssertEqual(record.runs(from: "2026-03-01", done: { $0.actions > 0 }, forgives: false).map(\.days), [3, 4, 3])
    }

    /// Every range's columns hold the range's whole time: nothing dropped between a day, a week and a month.
    func testEveryRangeAddsUp() {
        var record = YouRecord()
        record.today = "2026-03-12"
        for key in YouRecord.keys(from: "", to: "2026-03-12", atMost: 500) {
            record.days[key] = YouDay([UsageCounter.time(.quran, hour: 5).key: 60, UsageCounter.time(.adhan, hour: 21).key: 30])
        }
        record.first = record.days.keys.min()
        for (range, days) in [(YouRange.week, 7), (.month, 30), (.year, 365), (.all, 500)] {
            let span = YouSpan.make(record, range)
            XCTAssertEqual(span.length, days, range.rawValue)
            XCTAssertEqual(span.total, days * 90, range.rawValue)
            XCTAssertEqual(span.columns { day in UsageArea.allCases.map(day.seconds) }.reduce(0) { $0 + $1.total }, days * 90, range.rawValue)
            XCTAssertEqual(span.week.reduce(0, +), days * 90, range.rawValue)
        }
    }

    // MARK: What it works out

    private func record(_ today: String, days count: Int, _ day: (_ back: Int, _ key: String) -> YouDay) -> YouRecord {
        var record = YouRecord()
        record.today = today
        for (back, key) in YouRecord.keys(from: "", to: today, atMost: count).reversed().enumerated() { record.days[key] = day(back, key) }
        let first = record.days.keys.min()
        (record.first, record.firstPrayer, record.recordedSince, record.firstActivity) = (first, first, first, first)
        return record
    }

    /// The Islamic year is twelve whole months in order, each day of it once, the days to come last year's.
    func testTheIslamicYearIsWhole() {
        var record = YouRecord()
        for today in ["2026-03-12", "2026-12-15", "2025-06-26", "2027-06-05"] {
            record.today = today
            let lately = YouRecord.keys(from: "", to: today, atMost: 330)[0]
            for offset in [-1, 0, 1] {
                let ring = record.hijriYear(.time, offset: offset)
                XCTAssertTrue((354...355).contains(ring.count), "\(today) \(offset): \(ring.count)")
                XCTAssertEqual(Set(ring.map(\.month)).count, 12)
                XCTAssertEqual(ring.map(\.month), ring.map(\.month).sorted())
                let past = ring.prefix { $0.key <= today && $0.key > lately }
                XCTAssertEqual(past.map(\.key), past.map(\.key).sorted())
                XCTAssertEqual(ring.filter { $0.key == today }.count, 1, today)
                XCTAssertTrue(ring.allSatisfy { $0.key <= today }, "a day still to come is last year's")
            }
        }
    }

    /// Two spans side by side only once the number was kept through both.
    func testSideBySideNeedsBothSpans() {
        let day = { (back: Int, _: String) -> YouDay in
            var day = YouDay([UsageCounter.time(.quran, hour: 5).key: back < 30 ? 120 : 60])
            day.activity = [.dhikr: 33]
            return day
        }
        let full = record("2026-03-12", days: 60, day).besideTheLast(.month)
        XCTAssertEqual(full.first { $0.id == YouMetric.time.rawValue }?.now, 3_600)
        XCTAssertEqual(full.first { $0.id == YouMetric.time.rawValue }?.before, 1_800)
        XCTAssertEqual(full.first { $0.id == YouMetric.dhikr.rawValue }?.now, 990)
        XCTAssertTrue(record("2026-03-12", days: 59, day).besideTheLast(.month).isEmpty)
        XCTAssertTrue(record("2026-03-12", days: 60, day).besideTheLast(.all).isEmpty)
    }

    /// Fridays are told from the rest only when there are enough, and only where they differ.
    func testFridaysNeedFourAndADifference() {
        let isFriday = { (key: String) in Calendar.current.component(.weekday, from: ActivityLog.date(fromKey: key)!) == 6 }
        let kahf = { (_: Int, key: String) -> YouDay in
            var day = YouDay(isFriday(key) ? [UsageCounter.reading(surah: 18).key: 900] : [:])
            day.activity = [.dhikr: 100]
            return day
        }
        let rows = record("2026-03-12", days: 60, kahf).onFridays()
        XCTAssertEqual(rows.map(\.id), ["kahf"], "dhikr is the same on every day, so it says nothing")
        XCTAssertEqual(rows.first?.now, 900)
        XCTAssertEqual(rows.first?.before, 0)
        XCTAssertTrue(record("2026-03-12", days: 20, kahf).onFridays().isEmpty)
    }

    /// Each stop stands on the day its number was passed, and the next one is the nearest ahead.
    func testMilestonesStandOnTheirDays() {
        let stops = record("2026-03-12", days: 12) { _, _ in
            var day = YouDay()
            day.activity = [.dhikr: 100, .hadith: 5]
            return day
        }.milestones()
        XCTAssertEqual(stops.map(\.id), ["dhikr.100", "hadiths.40", "dhikr.1000", "ahead"])
        XCTAssertEqual(stops.map(\.day), ["2026-03-01", "2026-03-08", "2026-03-10", nil])
        XCTAssertTrue(stops.last?.title.contains("100") == true, "60 of 100 hadiths is nearer than 1,200 of 5,000")
        XCTAssertTrue(YouRecord().milestones().isEmpty)
    }

    #if HAS_ADHAN
    /// A moon counts what was due: today's unanswered prayer is not, yesterday's is.
    func testMoonsCountWhatWasDue() {
        let record = record("2026-03-12", days: 20) { back, _ in
            var day = YouDay()
            if back > 1 { for prayer in Settings.canonicalObligatoryPrayers { day.marks[prayer] = back.isMultiple(of: 2) ? .onTime : .late } }
            return day
        }
        let (months, moons) = record.moons()
        XCTAssertEqual(months.count, 2)
        XCTAssertEqual(moons.count, 5)
        XCTAssertEqual(moons[0].map(\.due), [8, 11])
        XCTAssertEqual(moons[0].map(\.prayed), [8, 10])
        XCTAssertEqual(moons[0].map(\.onTime), [4, 5])
    }

    /// A day the app was never opened on is not left out: three prayers kept in a month are not a full moon.
    func testMoonsCountTheDaysWithNothingOnThem() {
        var record = record("2026-03-12", days: 20) { back, _ in
            var day = YouDay()
            if [12, 13, 14].contains(back) { for prayer in Settings.canonicalObligatoryPrayers { day.marks[prayer] = .onTime } }
            return day
        }
        record.days = record.days.filter { !$0.value.marks.isEmpty }
        record.firstPrayer = record.days.keys.min()
        let (_, moons) = record.moons()
        XCTAssertEqual(moons[0].map(\.onTime), [3, 0])
        XCTAssertEqual(moons[0].map(\.due), [3, 11])
    }

    func testFajrOnTimeBesideTheOtherDays() {
        let rows = record("2026-03-12", days: 41) { back, _ in
            var day = YouDay()
            let early = back.isMultiple(of: 2)
            for prayer in Settings.canonicalObligatoryPrayers { day.marks[prayer] = early || prayer == "Isha" ? .onTime : .late }
            day.activity = [.read: early ? 20 : 10]
            return day
        }.withFajrOnTime()
        XCTAssertEqual(rows.map(\.id), ["others", YouMetric.ayahs.rawValue])
        XCTAssertEqual(rows.map(\.now), [4, 20])
        XCTAssertEqual(rows.map(\.before), [1, 10])
    }
    #endif
}
