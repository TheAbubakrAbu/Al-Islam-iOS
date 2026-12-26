#if os(iOS)
import SwiftUI

// What Your Stats works out from the days on record, beyond adding them up: the Islamic year they fell
// in, one span beside the one before it, what goes with a Fajr on time, the stops reached along the way, and
// the Companions behind the hadiths lately opened. No clock and no store in here, so the rules are testable
// (UnitTests/UsageLogTests.swift); `YouRecord.gather` brings what they need.

/// What has been worked out from the record in hand, kept until the record changes: the page is drawn again
/// for every push, part and range, and most of what it shows is the same.
final class YouMemo {
    private var held: [String: Any] = [:]

    func clear() { held = [:] }

    func callAsFunction<Value>(_ name: String, _ make: () -> Value) -> Value {
        if let value = held[name] as? Value { return value }
        let value = make()
        held[name] = value
        return value
    }
}

// MARK: - The Islamic year

extension YouRecord {
    /// Every day of the Islamic year `today` is in. A day still to come stands for the same date last year,
    /// so the ring is whole. `offset` is the reader's own Hijri adjustment in days.
    func hijriYear(_ metric: YouMetric, offset: Int) -> [HijriRing.Day] {
        var hijri = Calendar(identifier: .islamicUmmAlQura)
        hijri.timeZone = .autoupdatingCurrent
        let calendar = Calendar.current
        guard let now = ActivityLog.date(fromKey: today),
              let moved = calendar.date(byAdding: .day, value: offset, to: now) else { return [] }
        let year = hijri.component(.year, from: moved)

        func start(_ year: Int, _ month: Int) -> (first: Date, length: Int)? {
            guard let first = hijri.date(from: DateComponents(year: year, month: month, day: 1)),
                  let length = hijri.range(of: .day, in: .month, for: first)?.count else { return nil }
            return (first, length)
        }

        return (1...12).flatMap { month -> [HijriRing.Day] in
            guard let this = start(year, month) else { return [] }
            let last = start(year - 1, month)
            return (1...this.length).compactMap { number in
                guard var date = calendar.date(byAdding: .day, value: number - 1 - offset, to: this.first) else { return nil }
                if date > now, let last { date = calendar.date(byAdding: .day, value: min(number, last.length) - 1 - offset, to: last.first) ?? date }
                let day = Settings.dayKey(date)
                return HijriRing.Day(key: day, month: month, number: number, amount: days[day].map(metric.amount) ?? 0)
            }
        }
    }
}

// MARK: - Side by side

extension YouRecord {
    /// The days a range covers, and as many before them.
    private func spans(_ range: YouRange) -> (now: [String], before: [String]) {
        let keys = Self.keys(from: "", to: today, atMost: range.days * 2)
        return (Array(keys.suffix(range.days)), Array(keys.prefix(range.days)))
    }

    /// The first day a number was being kept.
    private func since(_ metric: YouMetric) -> String? {
        switch metric {
        case .time, .listening: return recordedSince
        case .prayers:
            #if HAS_ADHAN
            return firstPrayer
            #else
            return nil
            #endif
        case .ayahs, .hadiths, .dhikr: return firstActivity
        }
    }

    /// A range beside the one before it, a row for each number that was kept through both.
    func besideTheLast(_ range: YouRange) -> [TwinBars.Row] {
        guard range != .all else { return [] }
        let (now, before) = spans(range)
        guard let first = before.first else { return [] }
        return YouMetric.available.compactMap { metric in
            guard let since = since(metric), since <= first else { return nil }
            let one = now.reduce(0) { $0 + (days[$1].map(metric.amount) ?? 0) }, other = before.reduce(0) { $0 + (days[$1].map(metric.amount) ?? 0) }
            guard one + other > 0 else { return nil }
            return TwinBars.Row(id: metric.rawValue, title: metric.title, systemImage: metric.systemImage, now: Double(one), before: Double(other),
                                nowText: metric.text(one), beforeText: metric.text(other))
        }
    }

    /// How a day of one kind compares with the rest, a row for each number that is different enough to say:
    /// a tenth or more apart, over at least `least` days of each kind.
    private func compare(_ metrics: [(id: String, title: String, systemImage: String, since: String?, amount: (YouDay) -> Int, text: (Double) -> String)],
                         least: Int, _ kind: (_ key: String, _ day: YouDay) -> Bool?) -> [TwinBars.Row] {
        // Today is not over, so it is neither.
        let sorted = days.filter { $0.key < today }.compactMap { key, day in kind(key, day).map { (key: key, day: day, isIt: $0) } }
        return metrics.compactMap { metric in
            guard let since = metric.since else { return nil }
            let counted = sorted.filter { $0.key >= since }
            let with = counted.filter(\.isIt).map { metric.amount($0.day) }, without = counted.filter { !$0.isIt }.map { metric.amount($0.day) }
            guard with.count >= least, without.count >= least else { return nil }
            let one = Double(with.reduce(0, +)) / Double(with.count), other = Double(without.reduce(0, +)) / Double(without.count)
            guard max(one, other) > 0, abs(one - other) >= max(one, other) * 0.1 else { return nil }
            return TwinBars.Row(id: metric.id, title: metric.title, systemImage: metric.systemImage, now: one, before: other,
                                nowText: metric.text(one), beforeText: metric.text(other))
        }
    }

    private static func average(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(value < 10 ? 1 : 0))) }

    private func daily(_ metric: YouMetric) -> (id: String, title: String, systemImage: String, since: String?, amount: (YouDay) -> Int, text: (Double) -> String) {
        (metric.rawValue, metric.title, metric.systemImage, since(metric), metric.amount,
         metric == .time || metric == .listening ? { YouText.time(Int($0)) } : Self.average)
    }

    #if HAS_ADHAN
    /// A day Fajr was prayed on time beside one it was not.
    func withFajrOnTime() -> [TwinBars.Row] {
        let others = (id: "others", title: String(localized: "The other four on time"), systemImage: "checkmark.circle.fill", since: firstPrayer,
                      amount: { (day: YouDay) in day.marks.filter { $0.key != "Fajr" && $0.value == .onTime }.count }, text: Self.average)
        return compare([others] + [YouMetric.ayahs, .time, .listening, .dhikr, .hadiths].filter(YouMetric.available.contains).map(daily), least: 7) { key, day in
            isDue("Fajr", on: key) ? day.marks["Fajr"] == .onTime : nil
        }
    }
    #endif

    /// A Friday beside another day.
    func onFridays() -> [TwinBars.Row] {
        var metrics = [YouMetric.ayahs, .time, .dhikr].filter(YouMetric.available.contains).map(daily)
        #if HAS_QURAN
        metrics.insert((id: "kahf", title: String(localized: "Time with al-Kahf"), systemImage: "book.fill", since: recordedSince,
                        amount: { ($0.reading[18] ?? 0) + ($0.listened[18] ?? 0) }, text: { YouText.time(Int($0)) }), at: 0)
        #endif
        let calendar = Calendar.current
        let start = [recordedSince, firstActivity].compactMap { $0 }.min() ?? today
        return compare(metrics, least: 4) { key, _ in
            key < start ? nil : ActivityLog.date(fromKey: key).map { calendar.component(.weekday, from: $0) == 6 }
        }
    }
}

// MARK: - What has been reached

extension YouRecord {
    /// The round numbers reached, each on the day it was, and the next one ahead: the one nearest to being
    /// reached. Counted from the first day on record.
    func milestones(atMost limit: Int = 11) -> [MilestoneRoad.Stop] {
        struct Climb {
            let id: String
            let systemImage: String
            let color: Color
            let steps: [Int]
            let amount: (YouDay) -> Int
            let title: (Int) -> String
            var sum = 0
            var next = 0
        }
        var climbs: [Climb] = []
        #if HAS_ADHAN
        climbs.append(Climb(id: "prayers", systemImage: "checkmark", color: PrayerMark.onTime.tint, steps: [1, 100, 500, 1_000, 2_500, 5_000, 10_000],
                            amount: { $0.marks.values.filter(\.isPrayed).count },
                            title: { $0 == 1 ? String(localized: "First prayer marked") : String(localized: "\($0.formatted()) prayers marked") }))
        climbs.append(Climb(id: "five", systemImage: "star.fill", color: UsageArea.adhan.color, steps: [1, 30, 100, 365],
                            amount: { $0.marks.count == 5 && $0.marks.values.allSatisfy(\.isPrayed) ? 1 : 0 },
                            title: { $0 == 1 ? String(localized: "First day with all five") : String(localized: "\($0.formatted()) days with all five") }))
        #endif
        #if HAS_QURAN
        climbs.append(Climb(id: "ayahs", systemImage: "book.fill", color: UsageArea.quran.color, steps: [100, 500, 1_000, 2_500, 5_000, 10_000],
                            amount: { $0.activity[.read] ?? 0 }, title: { String(localized: "\($0.formatted()) ayahs read") }))
        climbs.append(Climb(id: "listening", systemImage: "headphones", color: UsageArea.quran.color, steps: [1, 10, 25, 50, 100, 250].map { $0 * 3600 },
                            amount: { $0.listeningTotal },
                            title: { $0 == 3600 ? String(localized: "First hour of recitation") : String(localized: "\(($0 / 3600).formatted()) hours of recitation") }))
        #endif
        #if HAS_HADITH
        climbs.append(Climb(id: "hadiths", systemImage: "text.book.closed.fill", color: UsageArea.hadith.color, steps: [40, 100, 250, 500, 1_000, 2_500],
                            amount: { $0.activity[.hadith] ?? 0 }, title: { String(localized: "\($0.formatted()) hadiths opened") }))
        #endif
        climbs.append(Climb(id: "dhikr", systemImage: "circle.hexagongrid.fill", color: UsageArea.islam.color, steps: [100, 1_000, 5_000, 10_000, 25_000, 50_000, 100_000],
                            amount: { $0.activity[.dhikr] ?? 0 }, title: { String(localized: "\($0.formatted()) dhikr counted") }))

        var stops: [(key: String, order: Int, stop: MilestoneRoad.Stop)] = []
        for key in days.keys.sorted() where key <= today {
            guard let day = days[key] else { continue }
            for index in climbs.indices {
                climbs[index].sum += climbs[index].amount(day)
                // A day that passes two of them has reached the further one.
                var passed: Int?
                while climbs[index].next < climbs[index].steps.count, climbs[index].sum >= climbs[index].steps[climbs[index].next] {
                    passed = climbs[index].steps[climbs[index].next]
                    climbs[index].next += 1
                }
                if let passed {
                    let climb = climbs[index]
                    stops.append((key, index, MilestoneRoad.Stop(
                        id: "\(climb.id).\(passed)", title: climb.title(passed), systemImage: climb.systemImage, color: climb.color, day: key,
                        detail: ActivityLog.date(fromKey: key).map { $0.formatted(.dateTime.day().month(.abbreviated).year()).localizedDigits } ?? "")))
                }
            }
        }
        let reached = stops.sorted { ($0.key, $0.order) < ($1.key, $1.order) }.suffix(limit).map(\.stop)
        guard !reached.isEmpty else { return [] }
        let ahead = climbs.filter { $0.next < $0.steps.count && $0.sum > 0 }
            .max { Double($0.sum) / Double($0.steps[$0.next]) < Double($1.sum) / Double($1.steps[$1.next]) }
        guard let ahead else { return reached }
        let goal = ahead.steps[ahead.next], left = goal - ahead.sum
        return reached + [MilestoneRoad.Stop(id: "ahead", title: ahead.title(goal), systemImage: ahead.systemImage, color: ahead.color, day: nil,
                                             detail: String(localized: "\(ahead.id == "listening" ? YouText.time(left) : left.formatted()) to go"))]
    }
}

// MARK: - The pictures' days

extension YouRecord {
    /// How many days a picture with a column a day shows for a range.
    static func columns(_ range: YouRange, most: Int) -> Int { min(range.days, most) }

    func skyDays(_ count: Int) -> [SkyDays.Day] {
        let keys = Self.keys(from: "", to: today, atMost: count)
        return keys.enumerated().map { index, key in
            let day = days[key] ?? YouDay()
            var hours = Array(repeating: 0, count: 24), tabs = Array(repeating: 0, count: 24)
            if !day.time.isEmpty {
                for hour in 0..<24 {
                    let each = UsageArea.allCases.indices.map { day.time[$0 * 24 + hour] }
                    hours[hour] = each.reduce(0, +)
                    tabs[hour] = each.indices.max { each[$0] < each[$1] } ?? 0
                }
            }
            return SkyDays.Day(key: key, hours: hours, tabs: tabs, sky: skyTimes(daysAgo: keys.count - 1 - index))
        }
    }

    /// Fajr, sunrise, Maghrib and Isha so many days ago, between the ones worked out every `skyStep` days.
    private func skyTimes(daysAgo: Int) -> [Double] {
        let at = daysAgo / Self.skyStep
        guard sky.indices.contains(at), sky[at].count == 4 else { return [] }
        guard sky.indices.contains(at + 1), sky[at + 1].count == 4 else { return sky[at] }
        let share = Double(daysAgo % Self.skyStep) / Double(Self.skyStep)
        return (0..<4).map { sky[at][$0] + (sky[at + 1][$0] - sky[at][$0]) * share }
    }

    #if HAS_ADHAN
    /// Each of the five, month by month, for the last twelve months that have any.
    func moons() -> (months: [Date], moons: [[PrayerMoons.Moon]]) {
        guard let firstPrayer, let now = ActivityLog.date(fromKey: today) else { return ([], []) }
        // The day keys' own calendar: a phone set to the Umm al-Qura or Persian one cuts its months elsewhere.
        let calendar = Calendar(identifier: .gregorian)
        guard let thisMonth = calendar.dateInterval(of: .month, for: now)?.start else { return ([], []) }
        let months = (0..<12).reversed().compactMap { calendar.date(byAdding: .month, value: -$0, to: thisMonth) }
            .filter { Settings.dayKey($0).prefix(7) >= firstPrayer.prefix(7) }
        let prayers = Settings.canonicalObligatoryPrayers
        var moons = prayers.map { _ in months.map { _ in PrayerMoons.Moon() } }
        for (month, first) in months.enumerated() {
            let prefix = Settings.dayKey(first).prefix(8)
            for number in 1...(calendar.range(of: .day, in: .month, for: first)?.count ?? 30) {
                let key = String(prefix + (number < 10 ? "0\(number)" : "\(number)"))
                guard key <= today else { break }
                // A day with nothing on it at all still had its prayers due, as the star has it.
                let day = days[key] ?? YouDay()
                for (index, prayer) in prayers.enumerated() where isDue(prayer, on: key) {
                    moons[index][month].due += 1
                    if day.marks[prayer]?.isPrayed == true { moons[index][month].prayed += 1 }
                    if day.marks[prayer] == .onTime { moons[index][month].onTime += 1 }
                }
            }
        }
        return (months, moons)
    }
    #endif

    #if HAS_QURAN
    func journey(_ count: Int) -> [MushafJourney.Day] {
        let pages = Double(max(atlas.sheets.count, 1))
        return Self.keys(from: "", to: today, atMost: count).map { key in
            let reading = (days[key]?.reading ?? [:]).filter { $0.value >= 60 }.sorted { ($1.value, $0.key) < ($0.value, $1.key) }
            return MushafJourney.Day(key: key, stops: reading.prefix(8).compactMap { surah, seconds in
                atlas.span(surah).map {
                    MushafJourney.Stop(surah: surah, name: $0.name, from: $0.start / pages, to: $0.end / pages, seconds: seconds)
                }
            })
        }
    }

    /// Every tenth juz, where it begins.
    var juzMarks: [(name: String, at: Double)] {
        let pages = Double(max(atlas.sheets.count, 1))
        return [1, 10, 20, 30].compactMap { juz in
            atlas.sheets.firstIndex { $0.juz == juz }.map { (String(localized: "Juz \(juz)"), Double($0) / pages) }
        }
    }
    #endif
}

// MARK: - Behind the hadiths opened

#if HAS_HADITH
/// The Companions and the grades of the hadiths lately opened. Worked out when the Hadith part is first
/// shown: it reads the narrators of every book on the path.
struct YouHadithFindings {
    var companions: [HadithNumbers.Bubble] = []
    var aspect: CGFloat = 0.7
    var grades: [(category: HadithGradeCategory, count: Int)] = []

    var graded: Int { grades.reduce(0) { $0 + $1.count } }

    static func make(_ trail: [(book: HadithCatalogBook, steps: [HadithTrailLane.Step])]) -> YouHadithFindings {
        var found = YouHadithFindings()
        var tallies: [Int: (narrations: Int, fromProphet: Int)] = [:]
        var grades: [Int: Int] = [:]
        for (book, steps) in trail {
            // A hadith opened twice is one hadith here.
            let rows = Array(Set(steps.map(\.row)))
            if let data = steps.first.flatMap({ HadithPictureData.shared.book(book.slug, rows: $0.rows) }) {
                for row in rows where data.grades.indices.contains(row) { grades[Int(data.grades[row]), default: 0] += 1 }
            }
            for (id, tally) in HadithNarratorStore.shared.bookIndex(slug: book.slug)?.narrators(rows: rows) ?? [:] where tally.fromProphet > 0 {
                tallies[id, default: (0, 0)].narrations += tally.narrations
                tallies[id, default: (0, 0)].fromProphet += tally.fromProphet
            }
        }
        found.grades = HadithGradeCategory.allCases.compactMap { category in grades[category.rawValue].map { (category, $0) } }
        let profiles = Dictionary(HadithNarratorStore.shared.allProfiles().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let people = tallies.compactMap { id, tally -> HadithNumbers.NarratorDot? in
            guard let profile = profiles[id], profile.generation == 1 else { return nil }
            return HadithNumbers.NarratorDot(id: id, arabic: profile.name, english: profile.english, generation: 1,
                                             narrations: tally.narrations, fromProphet: tally.fromProphet)
        }
        .sorted { ($1.narrations, $0.id) < ($0.narrations, $1.id) }
        // Bubbles say nothing until there are a few to set side by side.
        if people.count >= 5 { (found.companions, found.aspect) = HadithNumbers.pack(Array(people.prefix(20))) }
        return found
    }
}
#endif
#endif
