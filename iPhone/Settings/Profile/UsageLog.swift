import SwiftUI

// What is done in the app, hour by hour (Abu, 2026-12-15: "I want you to record and save stats and a
// bunch of things like that and record all sorts of stuff and then have a bunch of pretty diagrams and
// charts"): the time on each tab, the surahs read and listened to and for how long, the books of hadith
// and the articles opened, the dhikr said phrase by phrase. `YouInNumbersView` draws it.
//
// It is the person's own record and nobody else's: one file on the device, in their own iCloud backup if
// they keep one, never sent anywhere, and off at a switch (Settings > Your Progress > Your Stats >
// What Is Recorded). It counts and never quotes: that a search was made, not its words; that Ask AI was
// asked, not the question.
//
// `ActivityLog` stays the record of what was DONE (ayahs read, surahs finished, dhikr, hadiths) and owns
// the streak, on days that turn at Fajr. This one is the clock beside it, so its days are the calendar's:
// two in the morning on Tuesday belongs to Tuesday.

/// A tab, as the record names it.
enum UsageArea: String, CaseIterable, Identifiable {
    case adhan, quran, hadith, islam, settings

    var id: String { rawValue }

    fileprivate var letter: String { String(rawValue.prefix(1)) }

    fileprivate init?(letter: Substring) {
        guard let found = Self.allCases.first(where: { $0.letter == letter }) else { return nil }
        self = found
    }
}

/// What brought the app to the front, where it was not its own icon.
enum UsageDoor: String, CaseIterable {
    case notification, link

    fileprivate var letter: String { String(rawValue.prefix(1)) }

    fileprivate init?(letter: Substring) {
        guard let found = Self.allCases.first(where: { $0.letter == letter }) else { return nil }
        self = found
    }
}

/// How long a stay in the app was, in six steps: under a minute, five, fifteen, half an hour, an hour, more.
enum UsageStay {
    static let limits = [60, 300, 900, 1_800, 3_600]
    static var count: Int { limits.count + 1 }
    static func step(_ seconds: Int) -> Int { limits.firstIndex { seconds < $0 } ?? limits.count }
}

/// One thing the record keeps a number for, and the short name the file knows it by.
enum UsageCounter: Hashable {
    /// Seconds on a tab, in an hour of the day.
    case time(UsageArea, hour: Int)
    /// Seconds with a surah open in the reader, by the surah, by the hour, as mushaf pages or as a list,
    /// and by the riwayah (its tag, empty for Hafs).
    case reading(surah: Int)
    case readingHour(Int)
    case readingAs(pages: Bool)
    case readingRiwayah(String)
    /// Times an ayah's own sheet was opened.
    case ayah(surah: Int, ayah: Int)
    /// Seconds of recitation, by the hour, by the surah and by the reciter.
    case listening(hour: Int)
    case listenedSurah(Int)
    case listenedReciter(String)
    /// Times the app was opened: a return after a minute or more away.
    case opens
    /// The longest the app stayed open that day, in seconds.
    case longestSitting
    /// Stays in the app, by how long they were (`UsageStay`).
    case stay(Int)
    /// Times it was opened from somewhere other than its icon.
    case arrived(UsageDoor)
    /// Goes from one tab straight to another.
    case move(from: UsageArea, to: UsageArea)
    case searches
    /// Hadiths opened, by book and by the hour.
    case hadithBook(String)
    case hadithHour(Int)
    /// Dhikr said, by the tasbih's own phrase number and by the hour.
    case dhikr(phrase: Int)
    case dhikrHour(Int)
    /// A prayer marked on its own day, by how many five-minute steps after its time came in.
    case marked(prayer: Int, step: Int)
    case article(String)
    case resource(String)
    case tafsir
    case askedAI
    case shared
    case qibla

    var key: String {
        switch self {
        case .time(let area, let hour): return "t.\(hour).\(area.letter)"
        case .reading(let surah): return "q.\(surah)"
        case .readingHour(let hour): return "qh.\(hour)"
        case .readingAs(let pages): return pages ? "qp" : "ql"
        case .readingRiwayah(let tag): return "qr.\(tag)"
        case .ayah(let surah, let ayah): return "y.\(surah).\(ayah)"
        case .listening(let hour): return "l.\(hour)"
        case .listenedSurah(let surah): return "ls.\(surah)"
        case .listenedReciter(let reciter): return "lr.\(reciter)"
        case .opens: return "o"
        case .longestSitting: return "x"
        case .stay(let step): return "w.\(step)"
        case .arrived(let door): return "v.\(door.letter)"
        case .move(let from, let to): return "m.\(from.letter)\(to.letter)"
        case .searches: return "s"
        case .hadithBook(let slug): return "b.\(slug)"
        case .hadithHour(let hour): return "bh.\(hour)"
        case .dhikr(let phrase): return "d.\(phrase)"
        case .dhikrHour(let hour): return "dh.\(hour)"
        case .marked(let prayer, let step): return "p.\(prayer).\(step)"
        case .article(let id): return "a.\(id)"
        case .resource(let id): return "r.\(id)"
        case .tafsir: return "f"
        case .askedAI: return "i"
        case .shared: return "h"
        case .qibla: return "k"
        }
    }

    /// Nil for a name this build does not know (a later build's record, restored here).
    init?(key: String) {
        let parts = key.split(separator: ".", maxSplits: 1)
        guard let kind = parts.first else { return nil }
        let rest = parts.count > 1 ? parts[1] : ""
        var hour: Int? { Int(rest).flatMap { (0..<24).contains($0) ? $0 : nil } }
        var pair: (Int, Int)? {
            let numbers = rest.split(separator: ".").map { Int($0) }
            guard numbers.count == 2, let first = numbers[0], let second = numbers[1], first >= 0, second >= 0 else { return nil }
            return (first, second)
        }
        switch kind {
        case "t":
            let pair = rest.split(separator: ".")
            guard pair.count == 2, let hour = Int(pair[0]), (0..<24).contains(hour),
                  let area = UsageArea(letter: pair[1]) else { return nil }
            self = .time(area, hour: hour)
        case "q":
            guard let surah = Int(rest) else { return nil }
            self = .reading(surah: surah)
        case "qh":
            guard let hour else { return nil }
            self = .readingHour(hour)
        case "qp": self = .readingAs(pages: true)
        case "ql": self = .readingAs(pages: false)
        case "qr": self = .readingRiwayah(String(rest))
        case "y":
            guard let pair else { return nil }
            self = .ayah(surah: pair.0, ayah: pair.1)
        case "l":
            guard let hour else { return nil }
            self = .listening(hour: hour)
        case "ls":
            guard let surah = Int(rest) else { return nil }
            self = .listenedSurah(surah)
        case "lr": self = .listenedReciter(String(rest))
        case "o": self = .opens
        case "x": self = .longestSitting
        case "w":
            guard let step = Int(rest), (0..<UsageStay.count).contains(step) else { return nil }
            self = .stay(step)
        case "v":
            guard let door = UsageDoor(letter: rest) else { return nil }
            self = .arrived(door)
        case "m":
            guard rest.count == 2, let from = UsageArea(letter: rest.prefix(1)), let to = UsageArea(letter: rest.suffix(1)) else { return nil }
            self = .move(from: from, to: to)
        case "s": self = .searches
        case "b": self = .hadithBook(String(rest))
        case "bh":
            guard let hour else { return nil }
            self = .hadithHour(hour)
        case "dh":
            guard let hour else { return nil }
            self = .dhikrHour(hour)
        case "p":
            guard let pair, pair.0 < 5 else { return nil }
            self = .marked(prayer: pair.0, step: pair.1)
        case "d":
            guard let phrase = Int(rest) else { return nil }
            self = .dhikr(phrase: phrase)
        case "a": self = .article(String(rest))
        case "r": self = .resource(String(rest))
        case "f": self = .tafsir
        case "i": self = .askedAI
        case "h": self = .shared
        case "k": self = .qibla
        default: return nil
        }
    }
}

/// Something that goes on for a while. One of each channel at a time: a tab, a surah open in the reader,
/// a recitation playing (which carries on while the app is in the pocket).
enum UsageActivity: Hashable {
    case tab(UsageArea)
    case reading(surah: Int, asPages: Bool, riwayah: String)
    case listening(surah: Int, reciter: String)

    enum Channel: CaseIterable { case tab, reading, listening }

    var channel: Channel {
        switch self {
        case .tab: return .tab
        case .reading: return .reading
        case .listening: return .listening
        }
    }

    /// The longest one stretch is believed. A phone left open on a stand all night was not used all night.
    var longest: TimeInterval { channel == .listening ? 5 * 3600 : 2 * 3600 }

    func counters(hour: Int) -> [UsageCounter] {
        switch self {
        case .tab(let area): return [.time(area, hour: hour)]
        case .reading(let surah, let asPages, let riwayah):
            return [.reading(surah: surah), .readingHour(hour), .readingAs(pages: asPages), .readingRiwayah(riwayah)]
        case .listening(let surah, let reciter):
            return [.listening(hour: hour), .listenedSurah(surah)] + (reciter.isEmpty ? [] : [.listenedReciter(reciter)])
        }
    }
}

// MARK: - The record itself

/// The numbers, a day at a time: "2026-12-15" -> a counter's short name -> how many (or how many seconds).
/// Plain values and no clock, so the rules are testable (UnitTests/UsageLogTests.swift).
struct UsageBook: Equatable {
    typealias Days = [String: [String: Int]]

    private(set) var days: Days = [:]

    init(days: Days = [:]) { self.days = days }

    /// About three years. A well-used day is some thirty numbers, so this stays a few hundred kilobytes.
    static let keptDays = 1_100

    mutating func add(_ counter: UsageCounter, _ amount: Int = 1, on day: String) {
        guard amount > 0 else { return }
        days[day, default: [:]][counter.key, default: 0] += amount
    }

    /// Takes one back: a stay counted when the app went away and taken up again within the minute.
    mutating func takeBack(_ counter: UsageCounter, on day: String) {
        guard let held = days[day]?[counter.key] else { return }
        days[day]?[counter.key] = held > 1 ? held - 1 : nil
    }

    /// Keeps the larger: a day's longest sitting is the longest of its sittings, not their sum.
    mutating func raise(_ counter: UsageCounter, to amount: Int, on day: String) {
        guard amount > days[day]?[counter.key] ?? 0 else { return }
        days[day, default: [:]][counter.key] = amount
    }

    /// The stretch from `start` to `end`, each second in the day and the hour it fell in.
    @discardableResult
    mutating func record(_ activity: UsageActivity, from start: Date, to end: Date, calendar: Calendar = .current) -> Int {
        var counted = 0
        for piece in Self.hours(from: start, to: end, calendar: calendar) {
            for counter in activity.counters(hour: piece.hour) { add(counter, piece.seconds, on: piece.day) }
            counted += piece.seconds
        }
        return counted
    }

    /// Whole seconds, cut where the clock strikes: 9:58 to 10:03 is 120 seconds at 9 and 180 at 10.
    static func hours(from start: Date, to end: Date, calendar: Calendar = .current) -> [(day: String, hour: Int, seconds: Int)] {
        var cursor = start.timeIntervalSinceReferenceDate.rounded(.down)
        let last = end.timeIntervalSinceReferenceDate.rounded(.down)
        var pieces: [(day: String, hour: Int, seconds: Int)] = []
        while cursor < last, pieces.count < 48 {
            let date = Date(timeIntervalSinceReferenceDate: cursor)
            let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
            let untilNext = 3600 - (parts.minute ?? 0) * 60 - (parts.second ?? 0)
            let seconds = min(Int(last - cursor), max(untilNext, 1))
            pieces.append((Settings.dayKey(date), parts.hour ?? 0, seconds))
            cursor += Double(seconds)
        }
        return pieces
    }

    /// What was counted before the file was read joins what the file held.
    mutating func join(_ earlier: Days) {
        for (day, counts) in earlier {
            for (key, amount) in counts {
                if key == UsageCounter.longestSitting.key {
                    days[day, default: [:]][key] = max(amount, days[day]?[key] ?? 0)
                } else {
                    days[day, default: [:]][key, default: 0] += amount
                }
            }
        }
    }

    /// The last `keptDays` days it holds.
    func trimmed(to kept: Int = keptDays) -> Days {
        guard days.count > kept else { return days }
        let dropped = Set(days.keys.sorted().prefix(days.count - kept))
        return days.filter { !dropped.contains($0.key) }
    }
}

#if os(iOS)
// MARK: - The recorder

/// Keeps the book while the app runs: closes a stretch when what is on screen changes, reads and writes
/// the file away from the main thread, and stops at the switch. Main thread only; the static calls come
/// in from anywhere.
final class UsageLog {
    static let shared = UsageLog()

    /// The switch, on until someone turns it off (`UsageRecordingView`).
    static let recordingKey = "usageRecording"
    static var isRecording: Bool { UserDefaults.standard.object(forKey: recordingKey) as? Bool ?? true }

    static let fileName = "usage-log.json"

    private(set) var book = UsageBook()

    /// The file has been read. Until then the book holds only what this launch has counted, and nothing
    /// is written, so a slow read can never be saved over.
    private var isLoaded = false
    private var whenLoaded: [() -> Void] = []

    /// What is going on now: since when its seconds are still to be counted, and when it began (the
    /// longest a stretch is believed is measured from there).
    private struct Stretch {
        let activity: UsageActivity
        var began: Date
        var counted: Date
    }
    private var open: [UsageActivity.Channel: Stretch] = [:]
    /// What was on screen when the app went out of sight, to pick up again on the way back.
    private var suspended: [UsageActivity.Channel: UsageActivity] = [:]
    /// The launch cover has lifted and the app is in front: only then is a tab on screen. Until then a
    /// tab or a surah that opens (the walk that warms the tabs, a reader reopened at launch) waits.
    private var isRevealed = false
    private var isFront = false
    private var leftAt: Date?
    private var openedAt = Date.distantPast
    private var arrivedAt = Date.distantPast
    private var doorWaiting: UsageDoor?
    private var markedOnce: Set<String> = []
    /// Seconds since the app was opened, over every tab.
    private var sitting = 0
    /// This stay as it was counted when the app last went away: taken back if it turns out not to be over.
    private var countedStay: (step: Int, day: String)?

    private var saveWork: DispatchWorkItem?
    private var storageObserver: StoredContentObserver?
    private static let ioQueue = DispatchQueue(label: "UsageLog.io", qos: .utility)

    private init() {
        storageObserver = StoredContentObserver(
            flush: { UsageLog.shared.flush(waiting: true) },
            reload: { UsageLog.shared.reload() }
        )
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-usageSeed") {
            book = UsageBook(days: UsageSeed.days())
            isLoaded = true
            isSeeded = true
            return
        }
        #endif
        load()
    }

    #if DEBUG
    /// "-usageSeed": half a year of made-up days for screenshots. In memory only; nothing is written.
    private var isSeeded = false
    #endif

    // MARK: Counting

    private static func onMain(_ work: @escaping () -> Void) {
        guard Settings.isAppProcess else { return }
        if Thread.isMainThread { work() } else { DispatchQueue.main.async(execute: work) }
    }

    static func count(_ counter: UsageCounter, by amount: Int = 1) {
        onMain {
            guard amount > 0, isRecording else { return }
            let day = Settings.dayKey()
            shared.book.add(counter, amount, on: day)
            let hour = Calendar.current.component(.hour, from: Date())
            switch counter {
            case .hadithBook: shared.book.add(.hadithHour(hour), amount, on: day)
            case .dhikr: shared.book.add(.dhikrHour(hour), amount, on: day)
            default: break
            }
            shared.scheduleSave()
        }
    }

    /// A notification or a link is bringing the app to the front, not its icon. It counts with the opening it
    /// makes, so a tap while the app is in front, or within the minute that is still the same sitting, is no
    /// arrival. Two doors can report one link: the second finds it told.
    static func arrived(by door: UsageDoor) {
        onMain {
            let now = Date()
            guard now.timeIntervalSince(shared.arrivedAt) > 2 else { return }
            shared.arrivedAt = now
            // The system may say the app is in front a moment before it says what brought it.
            if !shared.isFront { shared.doorWaiting = door } else if now.timeIntervalSince(shared.openedAt) < 1 { count(.arrived(door)) }
        }
    }

    #if HAS_ADHAN
    /// The steps a mark is counted in, and the last of them: five minutes, and three hours or later.
    static let markStep = 300, lastMarkStep = 36

    /// A prayer is about to be marked prayed: how long after its time came in, if that was today (or tonight's
    /// Isha, past midnight) and it had no mark yet. Told before the mark is written.
    static func prayerMarked(_ name: String, on date: Date) {
        onMain {
            let settings = Settings.shared
            guard isRecording, settings.prayerMark(for: name, on: date) == nil else { return }
            let now = Date(), covered = Settings.canonicalCoverage(of: name)
            for time in settings.getPrayerTimes(for: date, fullPrayers: true) ?? [] {
                let names = Settings.canonicalCoverage(of: time.nameTransliteration)
                guard names.count == 1, let prayer = names.first, covered.contains(prayer),
                      let index = Settings.canonicalObligatoryPrayers.firstIndex(of: prayer) else { continue }
                let after = now.timeIntervalSince(time.time)
                // Taken back and marked again, it was still marked the first time.
                guard after >= 0, after < 12 * 3600, shared.markedOnce.insert("\(Settings.dayKey(date)).\(prayer)").inserted else { continue }
                count(.marked(prayer: index, step: min(Int(after) / markStep, lastMarkStep)))
            }
        }
    }
    #endif

    /// `activity` is what its channel shows from now on. The same one again only counts what is owed.
    static func begin(_ activity: UsageActivity) {
        onMain { shared.start(activity) }
    }

    static func end(_ channel: UsageActivity.Channel) {
        onMain {
            let wasOpen = shared.open[channel] != nil
            shared.suspended[channel] = nil
            shared.close(channel)
            if wasOpen, !shared.isFront { shared.saveSoonIfNothingIsOpen() }
        }
    }

    /// A recitation ended with the app out of sight: the system may suspend the app before the next save
    /// is due, so what is unsaved is written in a moment. Not when another ayah has begun by then.
    private func saveSoonIfNothingIsOpen() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, !self.isFront, self.open.isEmpty, self.saveWork != nil else { return }
            self.flush()
        }
    }

    private func start(_ activity: UsageActivity) {
        let channel = activity.channel
        if channel != .listening, !isFront {
            suspended[channel] = activity
            return
        }
        if open[channel]?.activity == activity {
            count(channel)
            return
        }
        let before = open[channel]?.activity
        close(channel)
        guard Self.isRecording else {
            // Kept, so turning the switch back on picks up at what is on screen.
            suspended[channel] = activity
            return
        }
        let now = Date()
        open[channel] = Stretch(activity: activity, began: now, counted: now)
        if case .tab(let from) = before, case .tab(let to) = activity { Self.count(.move(from: from, to: to)) }
    }

    /// Counts a stretch up to now and leaves it open.
    private func count(_ channel: UsageActivity.Channel) {
        guard var stretch = open[channel] else { return }
        let end = min(Date(), stretch.began.addingTimeInterval(stretch.activity.longest))
        // A clock set back while it was open: nothing to count.
        if end > stretch.counted {
            let seconds = book.record(stretch.activity, from: stretch.counted, to: end)
            if channel == .tab { sitting += seconds }
            if seconds > 0 { scheduleSave() }
        }
        stretch.counted = max(Date(), stretch.counted)
        open[channel] = stretch
    }

    private func close(_ channel: UsageActivity.Channel) {
        count(channel)
        open[channel] = nil
    }

    // MARK: In front and away

    /// The launch cover lifted on `tab`.
    func reveal(on area: UsageArea) {
        guard !isRevealed else { return }
        isRevealed = true
        suspended[.tab] = .tab(area)
        cameToFront()
    }

    func scenePhaseChanged(to phase: ScenePhase) {
        if phase == .active {
            cameToFront()
        } else {
            wentAway()
            if phase == .background {
                count(.listening)
                flush()
            }
        }
    }

    /// A glance at Control Center or a reply to a message is the same sitting.
    private func isSameSitting(_ now: Date) -> Bool { leftAt.map { now.timeIntervalSince($0) < 60 } ?? false }

    private func cameToFront() {
        guard isRevealed, !isFront else { return }
        isFront = true
        if !isSameSitting(Date()) {
            sitting = 0
            countedStay = nil
            Self.count(.opens)
            openedAt = Date()
            if let doorWaiting { Self.count(.arrived(doorWaiting)) }
        }
        doorWaiting = nil
        let waiting = suspended
        suspended = [:]
        for activity in waiting.values { start(activity) }
    }

    private func wentAway() {
        guard isFront else { return }
        for channel in [UsageActivity.Channel.tab, .reading] {
            let activity = open[channel]?.activity
            close(channel)
            if let activity { suspended[channel] = activity }
        }
        isFront = false
        leftAt = Date()
        guard sitting > 0, Self.isRecording else { return }
        let day = Settings.dayKey()
        book.raise(.longestSitting, to: sitting, on: day)
        if let countedStay { book.takeBack(.stay(countedStay.step), on: countedStay.day) }
        let step = UsageStay.step(sitting)
        book.add(.stay(step), on: day)
        countedStay = (step, day)
    }

    // MARK: Reading it back

    /// The book up to this second, once the file is in. The page draws from this copy off the main thread.
    @MainActor
    func snapshot() async -> UsageBook {
        if !isLoaded {
            await withCheckedContinuation { done in whenLoaded.append { done.resume() } }
        }
        for channel in UsageActivity.Channel.allCases { count(channel) }
        if sitting > 0, Self.isRecording { book.raise(.longestSitting, to: sitting, on: Settings.dayKey()) }
        return book
    }

    // MARK: The switch

    func setRecording(_ on: Bool) {
        guard on != Self.isRecording else { return }
        if on {
            UserDefaults.standard.set(true, forKey: Self.recordingKey)
            let waiting = suspended
            suspended = [:]
            for activity in waiting.values { start(activity) }
        } else {
            for channel in UsageActivity.Channel.allCases {
                let activity = open[channel]?.activity
                close(channel)
                if let activity { suspended[channel] = activity }
            }
            UserDefaults.standard.set(false, forKey: Self.recordingKey)
            flush()
        }
    }

    /// Every number gone, on the device and from the next backup.
    func erase() {
        saveWork?.cancel()
        saveWork = nil
        book = UsageBook()
        sitting = 0
        countedStay = nil
        let now = Date()
        for (channel, stretch) in open { open[channel] = Stretch(activity: stretch.activity, began: now, counted: now) }
        #if DEBUG
        if isSeeded { return }
        #endif
        guard let url = Self.fileURL else { return }
        Self.ioQueue.async { try? FileManager.default.removeItem(at: url) }
    }

    // MARK: The file

    private static var fileURL: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent(fileName, isDirectory: false)
    }

    /// Off the main thread: three years of days is a file worth not decoding while the app opens. One that
    /// cannot be read is moved aside, never saved over (`UserDataRescue`).
    private func load() {
        let url = Self.fileURL
        Self.ioQueue.async {
            let days = Self.read(url)
            DispatchQueue.main.async { self.loaded(days) }
        }
    }

    private static func read(_ url: URL?) -> UsageBook.Days {
        guard let url, let data = try? Data(contentsOf: url) else { return [:] }
        do {
            return try JSONDecoder().decode(UsageBook.Days.self, from: data)
        } catch {
            UserDataRescue.quarantine(file: url, error: error)
            return [:]
        }
    }

    private func loaded(_ days: UsageBook.Days) {
        guard !isLoaded else { return }
        book.join(days)
        isLoaded = true
        let waiting = whenLoaded
        whenLoaded = []
        for resume in waiting { resume() }
    }

    /// Not at once: a recitation ayah by ayah counts every few seconds, and leaving the app saves anyway.
    /// Two minutes, not twenty seconds (2026-12-26): each save writes the whole history again, and with
    /// a recitation playing that was about 180 files an hour, the phone locked in a pocket included. A
    /// recitation that ends out of sight saves by itself (`saveSoonIfNothingIsOpen`).
    private func scheduleSave() {
        guard saveWork == nil else { return }
        let work = DispatchWorkItem { [weak self] in self?.flush() }
        saveWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 120, execute: work)
    }

    /// Writes now. `waiting` returns with the file on disk: a backup or an erase is about to read it. The
    /// queue it waits for writes files and nothing else (`StoredContentObserver`'s rule).
    private func flush(waiting: Bool = false) {
        // What is still open is counted up to now, so a crash costs seconds and not the sitting. Counting asks
        // for a save itself: it comes before this one is crossed off, or the app would write for ever.
        for channel in UsageActivity.Channel.allCases { count(channel) }
        saveWork?.cancel()
        saveWork = nil
        #if DEBUG
        if isSeeded { return }
        #endif
        guard isLoaded, !book.days.isEmpty, let url = Self.fileURL else { return }
        let days = book.trimmed()
        let write = {
            guard let data = try? JSONEncoder().encode(days) else { return }
            try? data.write(to: url, options: .atomic)
        }
        if waiting { Self.ioQueue.sync(execute: write) } else { Self.ioQueue.async(execute: write) }
    }

    /// The file changed underneath this object: a restored backup, or everything erased.
    private func reload() {
        saveWork?.cancel()
        saveWork = nil
        sitting = 0
        countedStay = nil
        let now = Date()
        for (channel, stretch) in open { open[channel] = Stretch(activity: stretch.activity, began: now, counted: now) }
        book = UsageBook(days: Self.ioQueue.sync { Self.read(Self.fileURL) })
        isLoaded = true
    }
}

#if DEBUG
/// A plausible half year, the same on every run.
private enum UsageSeed {
    static func days() -> UsageBook.Days {
        var book = UsageBook()
        var state: UInt64 = 0x9E37_79B9_7F4A_7C15
        func roll(_ range: ClosedRange<Int>) -> Int {
            state ^= state << 13
            state ^= state >> 7
            state ^= state << 17
            return range.lowerBound + Int(state % UInt64(range.upperBound - range.lowerBound + 1))
        }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let books = ["bukhari", "bukhari", "muslim", "muslim", "abudawud", "tirmidhi", "nawawi40", "riyad_assalihin"]
        let surahs = [18, 18, 36, 67, 2, 2, 55, 56, 1, 112, 19, 12]
        let reciters = ["Mishary Rashid Alafasy", "Mishary Rashid Alafasy", "Mahmoud Khalil Al-Husary", "Abdul Basit Abdul Samad", "Yasser Al-Dosari"]
        let articles = ["GodView", "HajjView", "ProphetIsaView", "AngelsView"]
        let resources = ["commonDuas", "commonAdhkar", "namesOfAllah", "tajweedCourse", "quranWords", "tasbihCounter"]
        // When the app is usually open: the five prayers, and the evening.
        let hours = [5, 5, 6, 6, 12, 13, 13, 15, 16, 17, 18, 19, 20, 20, 21, 21, 22, 23]
        for back in 0..<190 where back % 13 != 6 {
            guard let day = calendar.date(byAdding: .day, value: -back, to: today) else { continue }
            let key = Settings.dayKey(day)
            let friday = calendar.component(.weekday, from: day) == 6
            let latest = back == 0 ? calendar.component(.hour, from: Date()) : 23
            for _ in 0..<roll(4...9) {
                let hour = hours[roll(0...(hours.count - 1))]
                guard hour <= latest else { continue }
                let area: UsageArea = [.quran, .quran, .quran, .adhan, .adhan, .hadith, .hadith, .islam, .islam, .settings][roll(0...9)]
                let seconds = roll(40...(area == .quran ? 1400 : area == .settings ? 160 : 620))
                book.add(.time(area, hour: hour), seconds, on: key)
                if area == .quran {
                    let surah = friday && hour < 18 ? 18 : surahs[roll(0...(surahs.count - 1))]
                    let read = seconds * 8 / 10
                    book.add(.reading(surah: surah), read, on: key)
                    book.add(.readingHour(hour), read, on: key)
                    book.add(.readingAs(pages: roll(0...9) < 7), read, on: key)
                    book.add(.readingRiwayah(roll(0...9) < 8 ? "" : roll(0...1) == 0 ? "Warsh an Nafi" : "Qalun an Nafi"), read, on: key)
                }
            }
            if roll(0...9) > 3 {
                let hour = [5, 7, 8, 17, 21, 22][roll(0...5)]
                let seconds = roll(300...2400)
                if hour <= latest {
                    book.add(.listening(hour: hour), seconds, on: key)
                    book.add(.listenedSurah(surahs[roll(0...(surahs.count - 1))]), seconds, on: key)
                    book.add(.listenedReciter(reciters[roll(0...(reciters.count - 1))]), seconds, on: key)
                }
            }
            let opens = roll(2...9)
            book.add(.opens, opens, on: key)
            for _ in 0..<opens {
                book.add(.stay([0, 1, 1, 1, 2, 2, 2, 3, 3, 4, 5][roll(0...10)]), on: key)
                if roll(0...9) > 5 { book.add(.arrived(roll(0...4) == 0 ? .link : .notification), on: key) }
                let from = [UsageArea.adhan, .adhan, .quran, .quran, .hadith, .islam, .settings][roll(0...6)]
                let to = [UsageArea.quran, .quran, .adhan, .hadith, .islam, .islam, .settings][roll(0...6)]
                if from != to { book.add(.move(from: from, to: to), roll(1...2), on: key) }
            }
            book.raise(.longestSitting, to: roll(300...2600), on: key)
            book.add(.searches, roll(0...4), on: key)
            let hadiths = roll(0...9)
            book.add(.hadithBook(books[roll(0...(books.count - 1))]), hadiths, on: key)
            book.add(.hadithHour([6, 13, 20, 21, 21, 22][roll(0...5)]), hadiths, on: key)
            let dhikr = [0, 33, 33, 99, 100, 133][roll(0...5)]
            book.add(.dhikr(phrase: roll(0...4)), dhikr, on: key)
            book.add(.dhikrHour([5, 6, 6, 7, 13, 16, 17, 18, 18, 22][roll(0...9)]), dhikr, on: key)
            for prayer in 0..<5 where roll(0...5) > 0 {
                // Fajr soon after it comes in, Dhuhr and Asr in a spread, Maghrib at once.
                let spread = [(3, 5), (5, 14), (4, 10), (2, 4), (4, 20)][prayer]
                book.add(.marked(prayer: prayer, step: max(min(roll(0...spread.1), roll(0...spread.1) + spread.0), 0)), on: key)
            }
            for _ in 0..<roll(0...4) {
                let ayah = [(2, 255), (2, 255), (2, 255), (2, 286), (2, 286), (18, 10), (94, 5), (94, 5), (13, 28), (3, 139), (39, 53), (2, 152)][roll(0...11)]
                book.add(.ayah(surah: ayah.0, ayah: ayah.1), on: key)
            }
            if roll(0...3) == 0 { book.add(.article(articles[roll(0...3)]), on: key) }
            if roll(0...1) == 0 { book.add(.resource(resources[roll(0...5)]), on: key) }
            if roll(0...3) == 0 { book.add(.tafsir, roll(1...3), on: key) }
            if roll(0...5) == 0 { book.add(.askedAI, roll(1...3), on: key) }
            if roll(0...6) == 0 { book.add(.shared, on: key) }
            if roll(0...8) == 0 { book.add(.qibla, on: key) }
        }
        return book.days
    }
}
#endif

#else
/// The watch keeps its own short day (`ActivityLog`, mirrored to the phone), not this one.
enum UsageLog {
    static func count(_ counter: UsageCounter, by amount: Int = 1) {}
    static func begin(_ activity: UsageActivity) {}
    static func end(_ channel: UsageActivity.Channel) {}
}
#endif

// MARK: - Where screens report in

extension View {
    /// Counts this screen as opened, once for each time it is pushed or presented: coming back to it from a
    /// screen above does not count again.
    func countsOpening(_ counter: @escaping @autoclosure () -> UsageCounter) -> some View {
        modifier(UsageOpening(counter: counter))
    }
}

private struct UsageOpening: ViewModifier {
    /// Asked for once, as it is counted: naming an ayah of another riwayah by its Hafs number is not free.
    let counter: () -> UsageCounter
    @State private var counted = false

    func body(content: Content) -> some View {
        content.onAppear {
            guard !counted else { return }
            counted = true
            UsageLog.count(counter())
        }
    }
}

/// The reader's surah while it is on screen: the time spent with it is read from here. A tab switch takes
/// the reader off screen and brings it back, so both report.
struct ReadingTimeRecord: ViewModifier {
    let surah: Int
    let asPages: Bool
    /// The riwayah's tag, nil or empty for Hafs.
    let riwayah: String?

    func body(content: Content) -> some View {
        let reading = UsageActivity.reading(surah: surah, asPages: asPages, riwayah: riwayah ?? "")
        content
            .onAppear { UsageLog.begin(reading) }
            .onChange(of: reading) { next in UsageLog.begin(next) }
            .onDisappear { UsageLog.end(.reading) }
    }
}
