#if os(iOS)
import Foundation

// Qada (make-up) prayers (Docs/Product/Qada Tracker Plan.md): a count owed per prayer that does not
// depend on tracked days, and a log of what was made up against it. The Prayer Tracker's Missed
// Prayers list only knows the days someone tracked; this holds the years before that.
//
// Nothing here stores "remaining = 412". A Merge restore from iCloud Backup has to combine two
// devices' logs without losing either, even when both logged on the same day, so the store is a
// baseline (the newest setup wins) and a dictionary of events keyed by id (the union of both sides).
// What is left per prayer is computed from the two, never saved.

/// What the setup sheet saved: how many of each prayer were owed when it was set.
struct QadaBaseline: Codable, Equatable {
    var id: String
    /// Seconds since 1970. Only events logged at or after it count against `owed`; a recalculation
    /// is a new baseline, so everything logged before it stops counting (it stays in the history).
    var setAt: Double
    /// Canonical prayer name to the count owed. Witr is a key only when it is included.
    var owed: [String: Int]
    /// Tracker misses ("yyyy-MM-dd|Fajr", `Settings.MissedPrayer.id`) that the count took in at
    /// setup. Making one of them up, here or on the Missed Prayers list, settles it in both places.
    var importedMisses: [String]

    init(id: String = UUID().uuidString, setAt: Double, owed: [String: Int], importedMisses: [String] = []) {
        self.id = id
        self.setAt = setAt
        self.owed = owed
        self.importedMisses = importedMisses
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        setAt = try container.decodeIfPresent(Double.self, forKey: .setAt) ?? 0
        owed = try container.decodeIfPresent([String: Int].self, forKey: .owed) ?? [:]
        importedMisses = try container.decodeIfPresent([String].self, forKey: .importedMisses) ?? []
    }
}

/// One entry in the log. Events are never edited or deleted (a Merge would bring a deleted one
/// back); an undo is an event of its own that cancels another.
struct QadaEvent: Codable, Equatable {
    /// `madeUp`: prayers made up (positive). `undo`: cancels the event named in `undoes` (its delta
    /// negated). `correction`: changes what is owed without anything being prayed, such as a tracker
    /// miss that turned out not to be one. A kind this build does not know reads as a correction, so
    /// it still counts against the total but never as a prayer made up.
    enum Kind: String, Codable {
        case madeUp, undo, correction
    }

    /// Seconds since 1970: when it was logged. The merge's stamp, and the day it is shown under.
    var date: Double
    var prayer: String
    var delta: Int
    var kind: Kind
    var undoes: String?
    /// The imported tracker misses this event settled ("yyyy-MM-dd|Fajr").
    var clears: [String]?

    init(date: Double, prayer: String, delta: Int, kind: Kind, undoes: String? = nil, clears: [String]? = nil) {
        self.date = date
        self.prayer = prayer
        self.delta = delta
        self.kind = kind
        self.undoes = undoes
        self.clears = clears
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        date = try container.decodeIfPresent(Double.self, forKey: .date) ?? 0
        prayer = try container.decodeIfPresent(String.self, forKey: .prayer) ?? ""
        delta = try container.decodeIfPresent(Int.self, forKey: .delta) ?? 0
        let raw = try container.decodeIfPresent(String.self, forKey: .kind) ?? Kind.madeUp.rawValue
        kind = Kind(rawValue: raw) ?? .correction
        undoes = try container.decodeIfPresent(String.self, forKey: .undoes)
        clears = try container.decodeIfPresent([String].self, forKey: .clears)
    }

    /// Whether the event is part of what was prayed (made up, or an undo of that), as opposed to a
    /// correction of the count.
    var isPrayer: Bool { kind != .correction }
}

/// The baseline and the log together, and everything read from them. A pure value: every date
/// question takes the calendar and "now" from its caller, so the tests can pin both.
struct QadaLedger: Equatable {
    static let obligatory = ["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"]
    static let witr = "Witr"

    var baseline: QadaBaseline?
    var events: [String: QadaEvent]

    init(baseline: QadaBaseline? = nil, events: [String: QadaEvent] = [:]) {
        self.baseline = baseline
        self.events = events
    }

    var isSetUp: Bool { baseline != nil }
    var includesWitr: Bool { baseline?.owed[Self.witr] != nil }

    /// The rows, in day order, Witr last when it is included.
    var prayers: [String] { Self.obligatory + (includesWitr ? [Self.witr] : []) }

    /// Every event oldest first (ties by id, so the order never depends on dictionary order).
    var orderedEvents: [(id: String, event: QadaEvent)] {
        events.map { (id: $0.key, event: $0.value) }
            .sorted { $0.event.date != $1.event.date ? $0.event.date < $1.event.date : $0.id < $1.id }
    }

    /// The events that count against the baseline: logged at or after it.
    var countedEvents: [(id: String, event: QadaEvent)] {
        guard let setAt = baseline?.setAt else { return [] }
        return orderedEvents.filter { $0.event.date >= setAt }
    }

    /// Ids of the events an undo has cancelled, or a correction has taken back (`settleQadaMisses`).
    var undoneIDs: Set<String> {
        Set(events.values.compactMap(\.undoes))
    }

    // MARK: Counts

    func owed(_ prayer: String) -> Int { max(0, baseline?.owed[prayer] ?? 0) }

    /// What has been settled against the baseline for one prayer: made up, undone and corrected.
    func settled(_ prayer: String) -> Int {
        // A sum needs no order: `countedEvents` sorts the whole log, and one pass of the Qada page asked for
        // about fifty of these, so every "+1" sorted the log fifty times (2026-12-26).
        guard let setAt = baseline?.setAt else { return 0 }
        return events.values.reduce(0) { $1.prayer == prayer && $1.date >= setAt ? $0 + $1.delta : $0 }
    }

    func remaining(_ prayer: String) -> Int { max(0, owed(prayer) - settled(prayer)) }

    var totalOwed: Int { prayers.reduce(0) { $0 + owed($1) } }
    var totalRemaining: Int { prayers.reduce(0) { $0 + remaining($1) } }

    /// 0 to 1: how much of what was owed at setup is done.
    var progress: Double {
        let owed = totalOwed
        guard owed > 0 else { return isSetUp ? 1 : 0 }
        return Double(owed - totalRemaining) / Double(owed)
    }

    var isFinished: Bool { isSetUp && totalRemaining == 0 }

    // MARK: Days

    /// The moment an event counts on. An undo counts on the day of the entry it takes back: on its own day, a
    /// mistake undone the next morning stayed in the history and made that morning's count negative.
    private func countedDate(of event: QadaEvent) -> Date {
        let undone = event.kind == .undo ? event.undoes.flatMap { events[$0] } : nil
        return Self.date(of: undone ?? event)
    }

    /// Prayers made up on `day`, net of undos (corrections are not prayers). Every event counts here,
    /// before or after the baseline: a recalculation changes what is owed, not what was prayed.
    func madeUp(on day: Date, calendar: Calendar) -> Int {
        events.values.reduce(0) { total, event in
            event.isPrayer && calendar.isDate(countedDate(of: event), inSameDayAs: day) ? total + event.delta : total
        }
    }

    /// One day of the history: what was made up, per prayer, net of undos.
    struct Day: Equatable, Identifiable {
        let start: Date
        let counts: [String: Int]
        var id: Date { start }
        var total: Int { counts.values.reduce(0, +) }
    }

    /// The days anything was made up, newest first. A day whose undos cancelled everything is left out.
    func history(calendar: Calendar) -> [Day] {
        var byDay: [Date: [String: Int]] = [:]
        for event in events.values where event.isPrayer {
            let start = calendar.startOfDay(for: countedDate(of: event))
            byDay[start, default: [:]][event.prayer, default: 0] += event.delta
        }
        return byDay.compactMap { start, counts in
            let kept = counts.filter { $0.value > 0 }
            return kept.isEmpty ? nil : Day(start: start, counts: kept)
        }
        .sorted { $0.start > $1.start }
    }

    /// Prayers made up per day over the last `lastDays` days (today included), or over the days
    /// since the first event when that is fewer, so a ledger set up yesterday is not read as slow.
    func pace(lastDays: Int = 14, now: Date, calendar: Calendar) -> Double {
        let today = calendar.startOfDay(for: now)
        guard lastDays > 0,
              let windowStart = calendar.date(byAdding: .day, value: -(lastDays - 1), to: today) else { return 0 }
        let prayers = events.values.filter(\.isPrayer)
        guard let first = prayers.map(Self.date(of:)).min() else { return 0 }
        let start = max(windowStart, calendar.startOfDay(for: first))
        let days = (calendar.dateComponents([.day], from: start, to: today).day ?? 0) + 1
        let total = prayers.reduce(0) { total, event in
            let date = countedDate(of: event)
            return date >= start && calendar.startOfDay(for: date) <= today ? total + event.delta : total
        }
        return days > 0 ? max(0, Double(total) / Double(days)) : 0
    }

    /// When the count reaches zero at `perDay` prayers a day, or nil when there is no pace or nothing left.
    func estimatedFinish(perDay: Double, now: Date, calendar: Calendar) -> Date? {
        let left = totalRemaining
        guard perDay > 0, left > 0 else { return nil }
        let days = Int((Double(left) / perDay).rounded(.up))
        return calendar.date(byAdding: .day, value: days, to: calendar.startOfDay(for: now))
    }

    /// The days from `start` up to (not including) `end`: someone who began praying regularly on the
    /// tenth owes the days before it. Minus `subtracting` days on which nothing was owed. Never negative.
    static func days(from start: Date, to end: Date, subtracting: Int, calendar: Calendar) -> Int {
        let from = calendar.startOfDay(for: start), to = calendar.startOfDay(for: end)
        let count = calendar.dateComponents([.day], from: from, to: to).day ?? 0
        return max(0, count - max(0, subtracting))
    }

    // MARK: Undo and the tracker's misses

    /// The newest made-up event that counts and has not been undone.
    var lastUndoable: (id: String, event: QadaEvent)? {
        let undone = undoneIDs
        // The newest by the same order as `orderedEvents` (date, then id), found without sorting the log.
        guard let setAt = baseline?.setAt else { return nil }
        return events
            .filter { $0.value.date >= setAt && $0.value.kind == .madeUp && $0.value.delta != 0 && !undone.contains($0.key) }
            .max { $0.value.date != $1.value.date ? $0.value.date < $1.value.date : $0.key < $1.key }
            .map { (id: $0.key, event: $0.value) }
    }

    /// The imported misses an event that still stands has settled.
    var clearedMisses: Set<String> {
        let undone = undoneIDs
        var cleared = Set<String>()
        for (id, event) in countedEvents where !undone.contains(id) && event.kind != .undo {
            cleared.formUnion(event.clears ?? [])
        }
        return cleared
    }

    /// The imported misses not settled yet, oldest day first.
    var openImportedMisses: [String] {
        guard let baseline else { return [] }
        let cleared = clearedMisses
        return baseline.importedMisses.filter { !cleared.contains($0) }.sorted()
    }

    /// The standing event that settled this one imported miss and nothing else.
    func settlement(of miss: String) -> (id: String, event: QadaEvent)? {
        let undone = undoneIDs
        return countedEvents.last {
            $0.event.kind != .undo && $0.event.delta == 1 && $0.event.clears == [miss] && !undone.contains($0.id)
        }
    }

    // MARK: Building

    /// A new event id. Unique across devices, since a Merge joins two logs by id.
    static func newEventID() -> String { UUID().uuidString }

    static func date(of event: QadaEvent) -> Date { Date(timeIntervalSince1970: event.date) }

    /// The baseline for "From a Date": the same count of each prayer.
    static func owedFromDays(_ days: Int, includeWitr: Bool) -> [String: Int] {
        var owed = Dictionary(uniqueKeysWithValues: obligatory.map { ($0, max(0, days)) })
        if includeWitr { owed[witr] = max(0, days) }
        return owed
    }

    /// Adds the tracker misses (`Settings.MissedPrayer.id`, "yyyy-MM-dd|Fajr") to `owed`, one per miss.
    static func adding(misses: [String], to owed: [String: Int]) -> [String: Int] {
        var result = owed
        for key in misses {
            guard let name = key.split(separator: "|").last.map(String.init), obligatory.contains(name) else { continue }
            result[name, default: 0] += 1
        }
        return result
    }

    /// The misses in `keys` whose day is not one of `fromDay ..< toDay` (tracker day keys, "yyyy-MM-dd").
    /// A count made from a range of days already owes every prayer of those days, so a miss marked in
    /// the tracker on one of them, added on top, was the same prayer owed twice (2026-12-25).
    static func misses(_ keys: [String], outsideDaysFrom fromDay: String, to toDay: String) -> [String] {
        keys.filter { key in
            let day = String(key.prefix(10))
            return !(day >= fromDay && day < toDay)
        }
    }

    /// The misses in `keys` that are for `prayer`, oldest first.
    static func misses(_ keys: [String], for prayer: String) -> [String] {
        keys.filter { $0.hasSuffix("|" + prayer) }.sorted()
    }
}

// MARK: - Storage and actions

extension Settings {
    private static var qadaMemo: (baseline: Data, log: Data, ledger: QadaLedger)?
    private static let qadaEncoder: JSONEncoder = {
        let encoder = JSONEncoder()
        // The same events always store as the same bytes, whichever device wrote them.
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    /// The ledger as stored, decoded once per change of either key: a prayer marked in the tracker leaves both alone.
    ///
    /// Decoded through `UserDataRescue` (2026-12-25): a log this build could not read came back empty, and
    /// the next prayer made up was then saved as the whole log, over every one before it. The unread bytes
    /// are kept beside it first ("<key>.corrupt"), like every other store of the reader's own. (The note
    /// lives up here: `settings_observers.py` reads the words inside a body as the settings it uses.)
    var qadaLedger: QadaLedger {
        let baselineData = qadaBaselineData, logData = qadaLogData
        if Thread.isMainThread, let memo = Self.qadaMemo, memo.baseline == baselineData, memo.log == logData { return memo.ledger }
        let decoder = JSONDecoder()
        let ledger = QadaLedger(
            baseline: UserDataRescue.decode(QadaBaseline.self, from: baselineData, key: "qadaBaselineData", decoder: decoder),
            events: UserDataRescue.decode([String: QadaEvent].self, from: logData, key: "qadaLogData", decoder: decoder) ?? [:]
        )
        if Thread.isMainThread { Self.qadaMemo = (baselineData, logData, ledger) }
        return ledger
    }

    /// Cheap: whether a count has been set up, without decoding the log.
    var hasQadaLedger: Bool { !qadaBaselineData.isEmpty }

    /// Saves a new count. `owed` is what is owed now, per prayer (Witr only when it is included);
    /// `importing` are tracker misses already counted in `owed` that settle with the tracker.
    func saveQadaBaseline(owed: [String: Int], importing: [String], now: Date = Date()) {
        let baseline = QadaBaseline(setAt: now.timeIntervalSince1970, owed: owed.filter { $0.value >= 0 },
                                    importedMisses: importing)
        qadaBaselineData = (try? Self.qadaEncoder.encode(baseline)) ?? Data()
    }

    /// Everything gone: the count and the log.
    func resetQada() {
        qadaBaselineData = Data()
        qadaLogData = Data()
    }

    private func appendQadaEvents(_ new: [(id: String, event: QadaEvent)]) {
        guard !new.isEmpty else { return }
        var events = qadaLedger.events
        for item in new { events[item.id] = item.event }
        if let data = try? Self.qadaEncoder.encode(events) { qadaLogData = data }
    }

    /// `count` of `prayer` made up. Settles the oldest imported tracker misses for that prayer, one
    /// per prayer, and marks them prayed late in the tracker so the two lists agree.
    @MainActor
    func logQadaMadeUp(_ prayer: String, count: Int = 1, now: Date = Date()) {
        let ledger = qadaLedger
        guard ledger.isSetUp, count > 0 else { return }
        let clears = Array(QadaLedger.misses(ledger.openImportedMisses, for: prayer).prefix(count))
        appendQadaEvents([(QadaLedger.newEventID(),
                           QadaEvent(date: now.timeIntervalSince1970, prayer: prayer, delta: count, kind: .madeUp,
                                     clears: clears.isEmpty ? nil : clears))])
        for key in clears { setQadaMiss(key, to: .late, onlyIf: .missed) }
    }

    /// Cancels the newest made-up entry, and puts back any tracker miss it had settled.
    @MainActor
    func undoLastQada(now: Date = Date()) {
        guard let last = qadaLedger.lastUndoable else { return }
        appendQadaEvents([(QadaLedger.newEventID(),
                           QadaEvent(date: now.timeIntervalSince1970, prayer: last.event.prayer, delta: -last.event.delta,
                                     kind: .undo, undoes: last.id))])
        for key in last.event.clears ?? [] { setQadaMiss(key, to: .missed, onlyIf: .late) }
    }

    /// After a tracker mark changes (`recordTrackerMark`): an imported miss on that day that is no
    /// longer marked missed is settled in the count. Prayed late is a prayer made up; on time or
    /// cleared means it was never missed, a correction. One marked missed again takes its settlement back:
    /// a circle tapped by accident and set right again left the count a prayer short for good (2026-12-25).
    @MainActor
    func settleQadaMisses(on date: Date, now: Date = Date()) {
        guard hasQadaLedger else { return }
        let key = trackerDayKey(for: date)
        let ledger = qadaLedger
        let imported = (ledger.baseline?.importedMisses ?? []).filter { $0.hasPrefix(key + "|") }
        guard !imported.isEmpty else { return }
        let open = ledger.openImportedMisses.filter { $0.hasPrefix(key + "|") }
        let marks = canonicalMarks(forDayKey: key)
        var new: [(id: String, event: QadaEvent)] = []
        for miss in imported where !open.contains(miss) {
            let name = String(miss.split(separator: "|").last ?? "")
            guard marks[name] == .missed, let settled = ledger.settlement(of: miss) else { continue }
            // Of its own kind: an undone prayer leaves the day's history, a correction was never in it.
            new.append((QadaLedger.newEventID(),
                        QadaEvent(date: now.timeIntervalSince1970, prayer: name, delta: -settled.event.delta,
                                  kind: settled.event.isPrayer ? .undo : .correction, undoes: settled.id)))
        }
        for miss in open {
            let name = String(miss.split(separator: "|").last ?? "")
            let mark = marks[name]
            if mark == .missed { continue }
            new.append((QadaLedger.newEventID(),
                        QadaEvent(date: now.timeIntervalSince1970, prayer: name, delta: 1,
                                  kind: mark == .late ? .madeUp : .correction, clears: [miss])))
        }
        appendQadaEvents(new)
    }

    /// Sets the tracker mark of an imported miss ("yyyy-MM-dd|Fajr"), only while it still reads
    /// `onlyIf`: a day changed by hand since then is left as it is. Written straight to the tracker,
    /// not through `recordTrackerMark`, so it does not settle the miss a second time.
    private func setQadaMiss(_ key: String, to mark: PrayerMark, onlyIf current: PrayerMark) {
        let parts = key.split(separator: "|")
        guard parts.count == 2, let day = trackerDate(forDayKey: String(parts[0])) else { return }
        let name = String(parts[1])
        guard canonicalMarks(forDayKey: String(parts[0]))[name] == current else { return }
        setPrayerMark(name, on: day, mark: mark)
    }
}
#endif
