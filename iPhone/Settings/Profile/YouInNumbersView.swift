#if os(iOS)
import SwiftUI

// Your Stats (Abu, 2026-12-15: "I want you to record and save stats and a bunch of things like that
// and record all sorts of stuff and then have a bunch of pretty diagrams and charts"): the person's own
// days in the app, drawn. Six parts, one shown at a time, as Hadith Stats has: the days, the time, the
// prayers, the Quran, the hadith, and the Islam tab.
//
// The time, the reading and listening by the minute, and what was opened come from `UsageLog`, which began
// with 4.6.9. The rest was kept long before it (the prayer tracker, `ActivityLog`, the surah counters, the
// ayahs marked read, the hadiths viewed), so the page has a past to show on its first day. It took the
// place of the Analytics screen behind Your Progress, whose figures are the Days part's.

// MARK: - A day

/// Everything the app knows of one day.
struct YouDay {
    /// Seconds by tab and hour, 5 x 24; empty where the clock has nothing for the day.
    var time: [Int] = []
    var listenHours: [Int] = []
    var reading: [Int: Int] = [:]
    var listened: [Int: Int] = [:]
    var reciters: [String: Int] = [:]
    var opens = 0
    var longest = 0
    var searches = 0
    var tafsir = 0
    var asked = 0
    var shared = 0
    var qibla = 0
    var books: [String: Int] = [:]
    var phrases: [Int: Int] = [:]
    var articles: [String: Int] = [:]
    var resources: [String: Int] = [:]
    /// Seconds of reading, hadiths opened and dhikr counted by the hour; empty where there were none.
    var readHours: [Int] = []
    var hadithHours: [Int] = []
    var dhikrHours: [Int] = []
    /// Seconds of reading as mushaf pages and as a list, and by the riwayah's tag.
    var asPages = 0
    var asList = 0
    var riwayat: [String: Int] = [:]
    /// Ayahs opened, by surah x 1000 + ayah.
    var ayahs: [Int: Int] = [:]
    /// Stays by length (`UsageStay`), and goes between tabs, 5 x 5 from row to column; empty where none.
    var stays: [Int] = []
    var moves: [Int] = []
    var byNotification = 0
    var byLink = 0
    /// How long after its time each prayer was marked: prayer x 100 + five-minute steps.
    var marked: [Int: Int] = [:]
    /// Ayahs read, surahs finished, dhikr and hadiths (`ActivityLog`).
    var activity: [ActivityKind: Int] = [:]
    #if HAS_ADHAN
    /// The five prayers' answers, by their own names.
    var marks: [String: PrayerMark] = [:]
    var exempt = false
    /// A pause ended on it: a prayer left unanswered may have fallen inside the pause.
    var resumed = false
    #endif

    func seconds(_ area: UsageArea) -> Int {
        guard !time.isEmpty, let index = UsageArea.allCases.firstIndex(of: area) else { return 0 }
        return time[(index * 24)..<(index * 24 + 24)].reduce(0, +)
    }

    var total: Int { time.reduce(0, +) }
    var readingTotal: Int { reading.values.reduce(0, +) }
    var listeningTotal: Int { listenHours.reduce(0, +) }
    var actions: Int { activity.values.reduce(0, +) }

    init() {}

    init(_ counts: [String: Int]) {
        for (key, amount) in counts {
            switch UsageCounter(key: key) {
            case let .time(area, hour):
                if time.isEmpty { time = Array(repeating: 0, count: UsageArea.allCases.count * 24) }
                time[(UsageArea.allCases.firstIndex(of: area) ?? 0) * 24 + hour] = amount
            case let .reading(surah): reading[surah] = amount
            case let .listening(hour):
                if listenHours.isEmpty { listenHours = Array(repeating: 0, count: 24) }
                listenHours[hour] = amount
            case let .listenedSurah(surah): listened[surah] = amount
            case let .listenedReciter(reciter): reciters[reciter] = amount
            case .opens: opens = amount
            case .longestSitting: longest = amount
            case .searches: searches = amount
            case let .hadithBook(slug): books[slug] = amount
            case let .dhikr(phrase): phrases[phrase] = amount
            case let .article(id): articles[id] = amount
            case let .resource(id): resources[id] = amount
            case .tafsir: tafsir = amount
            case .askedAI: asked = amount
            case .shared: shared = amount
            case .qibla: qibla = amount
            case let .readingHour(hour): Self.set(&readHours, hour, amount, of: 24)
            case let .hadithHour(hour): Self.set(&hadithHours, hour, amount, of: 24)
            case let .dhikrHour(hour): Self.set(&dhikrHours, hour, amount, of: 24)
            case let .readingAs(pages): if pages { asPages = amount } else { asList = amount }
            case let .readingRiwayah(tag): riwayat[tag] = amount
            case let .ayah(surah, ayah): ayahs[surah * 1_000 + ayah] = amount
            case let .stay(step): Self.set(&stays, step, amount, of: UsageStay.count)
            case let .move(from, to):
                let areas = UsageArea.allCases
                Self.set(&moves, (areas.firstIndex(of: from) ?? 0) * areas.count + (areas.firstIndex(of: to) ?? 0), amount, of: areas.count * areas.count)
            case .arrived(.notification): byNotification = amount
            case .arrived(.link): byLink = amount
            case let .marked(prayer, step): marked[prayer * 100 + step] = amount
            case nil: break
            }
        }
    }

    private static func set(_ list: inout [Int], _ index: Int, _ amount: Int, of count: Int) {
        if list.isEmpty { list = Array(repeating: 0, count: count) }
        list[index] = amount
    }
}

/// What the year's squares can be shaded by.
enum YouMetric: String, CaseIterable, Identifiable {
    case time, prayers, ayahs, listening, hadiths, dhikr

    var id: String { rawValue }

    static var available: [YouMetric] {
        allCases.filter { metric in
            switch metric {
            case .prayers:
                #if HAS_ADHAN
                return true
                #else
                return false
                #endif
            case .ayahs, .listening:
                #if HAS_QURAN
                return true
                #else
                return false
                #endif
            case .hadiths:
                #if HAS_HADITH
                return true
                #else
                return false
                #endif
            case .time, .dhikr: return true
            }
        }
    }

    var title: String {
        switch self {
        case .time: return YouText.timeName
        case .prayers: return String(localized: "Prayers")
        case .ayahs: return String(localized: "Ayahs")
        case .listening: return String(localized: "Listening")
        case .hadiths: return String(localized: "Hadiths")
        case .dhikr: return String(localized: "Dhikr")
        }
    }

    var systemImage: String {
        switch self {
        case .time: return "clock.fill"
        case .prayers: return "checkmark.circle.fill"
        case .ayahs: return "book.fill"
        case .listening: return "headphones"
        case .hadiths: return "text.book.closed.fill"
        case .dhikr: return "circle.hexagongrid.fill"
        }
    }

    /// The colour of the tab it happens on, the accent for the whole app's.
    func color(_ accent: Color) -> Color {
        switch self {
        case .time: return accent
        case .prayers: return UsageArea.adhan.color
        case .ayahs, .listening: return UsageArea.quran.color
        case .hadiths: return UsageArea.hadith.color
        case .dhikr: return UsageArea.islam.color
        }
    }

    func amount(_ day: YouDay) -> Int {
        switch self {
        case .time: return day.total
        case .prayers:
            #if HAS_ADHAN
            return day.marks.values.filter(\.isPrayed).count
            #else
            return 0
            #endif
        case .ayahs: return day.activity[.read] ?? 0
        case .listening: return day.listeningTotal
        case .hadiths: return day.activity[.hadith] ?? 0
        case .dhikr: return day.activity[.dhikr] ?? 0
        }
    }

    func text(_ amount: Int) -> String {
        switch self {
        case .time, .listening: return YouText.time(amount)
        case .prayers: return amount == 1 ? String(localized: "1 prayer") : String(localized: "\(amount) prayers")
        case .ayahs: return ActivityKind.read.amount(amount)
        case .hadiths: return ActivityKind.hadith.amount(amount)
        case .dhikr: return ActivityKind.dhikr.amount(amount)
        }
    }
}

// MARK: - Everything known

/// Every day on record, and what is not kept by the day: the pages read, the surahs' counters, the hadiths
/// lately opened. Gathered on the main actor, put together off it.
struct YouRecord {
    var days: [String: YouDay] = [:]
    var today = ""
    /// The prayer tracker's open day: yesterday until today's Fajr.
    var prayerDay = ""
    /// The first day with anything but a prayer on it, and the first with a prayer.
    var first: String?
    var firstPrayer: String?
    /// The first day the clock ran, and the first with an ayah, a hadith or dhikr on it.
    var recordedSince: String?
    var firstActivity: String?
    /// Fajr, sunrise, Maghrib and Isha in hours since midnight, today and every `skyStep` days back.
    var sky: [[Double]] = []
    static let skyStep = 10

    #if HAS_QURAN
    var atlas = MushafAtlas()
    /// Each page's read ayahs out of its ayahs, and all of them together.
    var readPages: [Int: Double] = [:]
    var readAyahs = 0, readWords = 0, readLetters = 0
    var towers: [SurahReflection.Tower] = []
    var wordsKnown = 0, words = 0, tajweedDone = 0, tajweed = 0, grammarDone = 0, grammar = 0
    #endif
    #if HAS_HADITH
    var trail: [(book: HadithCatalogBook, steps: [HadithTrailLane.Step])] = []
    #endif

    /// The page as it last stood this launch: the record, the range's sums and the squares' measure.
    /// Your Stats opens on it and refreshes underneath, so only the first visit of a launch waits for
    /// `gather` (Abu, 2026-12-20: "little lag or delay for things to load"). Main thread only: written
    /// by the page's `load`, read by its init.
    struct PageCache {
        var record: YouRecord
        var range: YouRange
        var span: YouSpan
        var metric: YouMetric
    }
    static var page: PageCache?
    /// A gather already under way (`prewarm`), which the page's first load joins instead of repeating,
    /// and what it found once done, until the page takes it.
    @MainActor private static var warming: Task<YouRecord, Never>?
    private static var prewarmed: YouRecord?

    /// Starts gathering before the page opens (the Settings tab's Your Stats card appearing), so the
    /// first visit finds its record ready or nearly. Nothing when one is cached or under way.
    @MainActor
    static func prewarm() {
        guard page == nil, warming == nil, prewarmed == nil else { return }
        warming = Task { @MainActor in
            let record = await gatherFresh()
            prewarmed = record
            warming = nil
            return record
        }
    }

    /// The page's state to open on: the last one, or one made from a finished prewarm (kept as the
    /// last one, so the next init finds it).
    static func openingPage(range: YouRange) -> PageCache? {
        if let page { return page }
        guard let ready = prewarmed else { return nil }
        prewarmed = nil
        let made = PageCache(record: ready, range: range, span: YouSpan.make(ready, range), metric: openingMetric(ready))
        page = made
        return made
    }

    /// The squares' first measure: the time once it has a month of days, else whichever has the most.
    static func openingMetric(_ record: YouRecord) -> YouMetric {
        guard record.days.values.filter({ $0.total > 0 }).count < 30 else { return .time }
        return YouMetric.available.max { one, other in
            record.days.values.filter { one.amount($0) > 0 }.count < record.days.values.filter { other.amount($0) > 0 }.count
        } ?? .time
    }

    /// The record: the prewarmed one while a prewarm is still running, a fresh one otherwise.
    @MainActor
    static func gather() async -> YouRecord {
        if let warming { return await warming.value }
        return await gatherFresh()
    }

    @MainActor
    private static func gatherFresh() async -> YouRecord {
        #if DEBUG
        let started = CFAbsoluteTimeGetCurrent()
        defer { NSLog("YOU GATHER total %.0f ms", (CFAbsoluteTimeGetCurrent() - started) * 1000) }
        #endif
        let usage = await UsageLog.shared.snapshot().days
        let activity = ActivityLog.shared.everyDay()
        let today = Settings.dayKey()
        #if HAS_ADHAN
        let prayerDay = Settings.dayKey(Settings.shared.currentTrackerDay())
        #endif
        #if HAS_ADHAN
        let tracker = Settings.shared.trackerSnapshot()
        let sky = skies()
        #endif
        #if HAS_QURAN
        QuranData.shared.ensureLoading()
        await QuranData.shared.waitUntilCoreLoaded()
        let settings = Settings.shared
        let quran = QuranData.shared.quran
        let read = Dictionary(uniqueKeysWithValues: quran.map { surah in
            (surah.id, settings.khatmCompletedCount(for: surah) == 0 ? Set<Int>()
                : Set(surah.ayahs.map(\.id).filter { settings.isKhatmAyahComplete(surah: surah.id, ayah: $0) }))
        })
        let opened = settings.allSurahOpenCounts, played = settings.allSurahPlayCounts
        let known = QuranWordsKnown.shared.known.count, tajweed = TajweedLessonProgress.shared.done.count
        let grammar = GrammarLessonProgress.shared.done.count
        #endif
        #if HAS_HADITH
        let store = HadithStore.shared
        let viewed = store.viewed
        // Each book is opened off the main thread, one await apiece (2026-12-26). They used to be opened
        // here, on it, in one stretch: seven books were 91 ms with no frame between them, a few seconds
        // after every launch (the Settings tab's Your Stats card starts this gather from the tab walk).
        var openBooks: [(HadithCatalogBook, HadithBookData)] = []
        for slug in Set(viewed.map(\.slug)) {
            guard let book = HadithCatalogBook.bySlug[slug], let data = await store.openOffMain(book) else { continue }
            openBooks.append((book, data))
        }
        let books = openBooks
        #endif
        #if DEBUG
        NSLog("YOU GATHER up to the hadith books being open %.0f ms by the clock (they open off the main thread)", (CFAbsoluteTimeGetCurrent() - started) * 1000)
        #endif

        return await Task.detached(priority: .userInitiated) {
            var record = YouRecord()
            record.today = today
            #if HAS_ADHAN
            record.prayerDay = prayerDay
            #endif
            for (key, counts) in usage { record.days[key] = YouDay(counts) }
            for (key, counts) in activity { record.days[key, default: YouDay()].activity = counts }
            record.recordedSince = usage.keys.min()
            record.firstActivity = activity.keys.min()
            record.first = [usage.keys.min(), activity.keys.min()].compactMap { $0 }.min()
            #if HAS_ADHAN
            record.sky = sky
            for (key, marks) in tracker.marks where Settings.isWellFormedTrackerDayKey(key) {
                record.days[key, default: YouDay()].marks = Settings.canonicalMarks(of: marks)
            }
            for key in tracker.exemptDays where Settings.isWellFormedTrackerDayKey(key) { record.days[key, default: YouDay()].exempt = true }
            if let paused = tracker.activePauseStartKey {
                for key in keys(from: paused, to: today) { record.days[key, default: YouDay()].exempt = true }
            }
            for key in tracker.resumeDays where Settings.isWellFormedTrackerDayKey(key) { record.days[key, default: YouDay()].resumed = true }
            record.firstPrayer = tracker.marks.keys.filter(Settings.isWellFormedTrackerDayKey).min()
            #endif
            #if HAS_QURAN
            record.atlas = MushafAtlas.make(quran, lastRead: nil)
            var ayahs: [Int: (read: Int, all: Int)] = [:]
            for surah in quran {
                let done = read[surah.id] ?? []
                for ayah in surah.ayahs where ayah.existsInQiraah(nil) {
                    if done.contains(ayah.id) {
                        record.readAyahs += 1
                        record.readWords += ayah.wordCount
                        record.readLetters += ayah.letterCount
                    }
                    guard let page = ayah.page else { continue }
                    ayahs[page, default: (0, 0)].all += 1
                    if done.contains(ayah.id) { ayahs[page, default: (0, 0)].read += 1 }
                }
            }
            record.readPages = ayahs.mapValues { Double($0.read) / Double(max($0.all, 1)) }.filter { $0.value > 0 }
            record.towers = quran.sorted { $0.id < $1.id }.map { surah in
                SurahReflection.Tower(surah: surah.id, name: surah.displayName, opened: opened[surah.id] ?? 0, played: played[surah.id] ?? 0)
            }
            record.wordsKnown = known
            record.words = QuranVocabularyStore.shared.load()?.words.count ?? 0
            record.tajweedDone = tajweed
            record.tajweed = TajweedLessonsStore.shared.allLessons().count
            record.grammarDone = grammar
            record.grammar = ArabicGrammarTopic.lessons.count
            #endif
            #if HAS_HADITH
            record.trail = books.map { book, data in
                let rows = data.hadiths
                let steps = viewed.enumerated().compactMap { order, entry -> HadithTrailLane.Step? in
                    guard entry.slug == book.slug, !rows.isEmpty else { return nil }
                    let guess = entry.idInBook - 1
                    let row = rows.indices.contains(guess) && rows[guess].idInBook == entry.idInBook
                        ? guess : rows.firstIndex { $0.idInBook == entry.idInBook }
                    guard let row else { return nil }
                    return HadithTrailLane.Step(row: row, rows: rows.count, at: Double(row) / Double(max(rows.count - 1, 1)), reference: entry.reference, idInBook: entry.idInBook,
                                                chapter: entry.chapterId, seen: entry.viewedAt,
                                                freshness: 1 - Double(order) / Double(max(viewed.count - 1, 1)))
                }
                return (book, steps)
            }
            .filter { !$0.1.isEmpty }
            .sorted { $0.1.count > $1.1.count }
            #endif
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-usageSeed") { record.fillForScreenshots() }
            #endif
            return record
        }.value
    }

    #if HAS_ADHAN
    /// The day's turning points where the reader is, today and back through the two months `SkyDays` shows.
    @MainActor
    private static func skies() -> [[Double]] {
        let calendar = Calendar.current
        return stride(from: 0, through: 60, by: skyStep).map { back in
            guard let date = calendar.date(byAdding: .day, value: -back, to: Date()),
                  let prayers = Settings.shared.getPrayerTimes(for: date, fullPrayers: true) else { return [] }
            let times = ["Fajr", "Shurooq", "Maghrib", "Isha"].compactMap { name -> Double? in
                prayers.first { $0.nameTransliteration == name }.map { prayer in
                    let parts = calendar.dateComponents([.hour, .minute], from: prayer.time)
                    return Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60
                }
            }
            // An Isha past midnight is the end of the column.
            return times.count == 4 ? [times[0], times[1], times[2], times[3] < times[2] ? 24 : times[3]] : []
        }
    }

    /// Whether a prayer counts against a day, as the Prayer Tracker has it (`PrayerTrackerInsights`): from
    /// the first day tracked, outside a pause, and once answered on a day not over.
    func isDue(_ prayer: String, on key: String) -> Bool {
        guard let firstPrayer, key >= firstPrayer, key <= today else { return false }
        let day = days[key] ?? YouDay()
        let open = prayerDay.isEmpty ? today : prayerDay
        return !day.exempt && (day.marks[prayer] != nil || !(key >= open || day.resumed))
    }
    #endif

    #if DEBUG
    /// The rest of `-usageSeed`'s half year, in this copy only: what the tracker, the khatm and the surahs'
    /// counters would hold. Nothing is written.
    private mutating func fillForScreenshots() {
        for (back, key) in Self.keys(from: "", to: today, atMost: 320).reversed().enumerated() {
            if back >= 45, back % 11 != 5, (back * 7) % 23 != 3 {
                days[key, default: YouDay()].activity = [.read: 4 + (back * 13) % 34, .listen: back % 3, .dhikr: [0, 33, 99, 100, 33][back % 5], .hadith: (back * 5) % 6]
            }
            #if HAS_ADHAN
            if back >= 1, back < 210 {
                for (index, name) in Settings.canonicalObligatoryPrayers.enumerated() {
                    let roll = (back * 7 + index * 13 + back / 9) % 20
                    let late = [7, 2, 4, 1, 3][index] + back / 40, missed = [2, 0, 1, 0, 0][index] * (back % 3 == 0 ? 1 : 0)
                    days[key, default: YouDay()].marks[name] = roll < missed ? .missed : roll < late ? .late : .onTime
                }
                firstPrayer = key
            }
            #endif
        }
        first = days.keys.min()
        firstActivity = first
        #if HAS_QURAN
        for sheet in atlas.sheets {
            let full = sheet.juz <= 11 || sheet.juz >= 29 || (sheet.juz == 15 && sheet.id.isMultiple(of: 2))
            readPages[sheet.id] = full ? 1 : sheet.juz == 12 ? 0.5 : sheet.juz == 18 && sheet.id % 5 < 2 ? 0.3 : nil
        }
        (readAyahs, readWords, readLetters) = (2_842, 35_190, 147_420)
        towers = towers.map { tower in
            let loved = [1: 60, 2: 44, 18: 52, 36: 48, 55: 30, 56: 26, 67: 41, 112: 35, 19: 18, 12: 22][tower.surah] ?? (tower.surah * 7) % 11
            return SurahReflection.Tower(surah: tower.surah, name: tower.name, opened: loved, played: (loved * 5) / 8 + (tower.surah * 3) % 5)
        }
        (tajweedDone, grammarDone, wordsKnown) = (tajweed * 2 / 3, grammar / 3, words / 4)
        #endif
    }
    #endif

    /// Every day from one key to another, oldest first.
    static func keys(from start: String, to end: String, atMost limit: Int = 3_660) -> [String] {
        guard let last = ActivityLog.date(fromKey: end), start <= end else { return [end] }
        var keys: [String] = []
        var day = last
        while keys.count < limit {
            let key = Settings.dayKey(day)
            keys.append(key)
            if key <= start { break }
            guard let before = Calendar.current.date(byAdding: .day, value: -1, to: day) else { break }
            day = before
        }
        return keys.reversed()
    }

    /// The last twelve months of one metric.
    func year(_ metric: YouMetric) -> [YearSquares.Month] {
        YearSquares.lastYear(days.mapValues(metric.amount), today: today)
    }

    /// The days that stand out, newest wins a tie.
    struct Best: Identifiable {
        let id: String
        let title: String
        let systemImage: String
        let value: String
        let day: String
    }

    func bests() -> [Best] {
        func best(_ id: String, _ title: String, _ symbol: String, _ amount: (YouDay) -> Int, _ text: (Int) -> String) -> Best? {
            guard let found = days.max(by: { (amount($0.value), $0.key) < (amount($1.value), $1.key) }), amount(found.value) > 0 else { return nil }
            return Best(id: id, title: title, systemImage: symbol, value: text(amount(found.value)), day: found.key)
        }
        return [
            best("time", String(localized: "Most time in the app"), "clock.fill", \.total, YouText.time),
            best("sitting", String(localized: "Longest sitting"), "hourglass", \.longest, YouText.time),
            best("ayahs", String(localized: "Most ayahs read"), "book.fill", { $0.activity[.read] ?? 0 }, ActivityKind.read.amount),
            best("listening", String(localized: "Most recitation"), "headphones", \.listeningTotal, YouText.time),
            best("dhikr", String(localized: "Most dhikr"), "circle.hexagongrid.fill", { $0.activity[.dhikr] ?? 0 }, ActivityKind.dhikr.amount),
            best("hadith", String(localized: "Most hadiths opened"), "text.book.closed.fill", { $0.activity[.hadith] ?? 0 }, ActivityKind.hadith.amount),
        ].compactMap { $0 }
    }

    /// Runs of days something was done on, as `ActivityLog` counts a streak: one missed day in a month is
    /// forgiven, and today is not missed until it is over.
    func runs(from start: String, done: (YouDay) -> Bool, forgives: Bool, bridges: (YouDay) -> Bool = { _ in false }) -> [StreakArcs.Run] {
        let keys = Self.keys(from: start, to: today)
        var runs: [StreakArcs.Run] = []
        var began: Int?, last = 0, length = 0
        var forgiven = Set<Substring>()
        func close() {
            if let began, length > 0 { runs.append(StreakArcs.Run(start: began, span: last - began + 1, days: length)) }
            began = nil
            length = 0
            forgiven = []
        }
        for (index, key) in keys.enumerated() {
            let day = days[key] ?? YouDay()
            if done(day) {
                if began == nil { began = index }
                last = index
                length += 1
            } else if bridges(day) {
                continue
            } else if forgives, length > 0, !forgiven.contains(key.prefix(7)) {
                forgiven.insert(key.prefix(7))
            } else {
                close()
            }
        }
        close()
        return runs
    }
}

// MARK: - A span of days

enum YouRange: String, CaseIterable, Identifiable {
    case week, month, year, all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .week: return String(localized: "Week")
        case .month: return String(localized: "Month")
        case .year: return String(localized: "Year")
        case .all: return String(localized: "All")
        }
    }

    /// Today included.
    var days: Int {
        switch self {
        case .week: return 7
        case .month: return 30
        case .year: return 365
        case .all: return 3_660
        }
    }

    /// The range last chosen, which Your Stats opens on.
    private static let rememberedKey = "youInNumbersRange"

    static func remembered(in defaults: UserDefaults = .standard) -> YouRange {
        defaults.string(forKey: rememberedKey).flatMap(YouRange.init(rawValue:)) ?? .month
    }

    func remember(in defaults: UserDefaults = .standard) {
        defaults.set(rawValue, forKey: Self.rememberedKey)
    }
}

/// What a range adds up to, worked out once when the range or the record changes.
struct YouSpan {
    struct Bin {
        let title: String
        let axis: String
        let days: [YouDay]
    }

    var bins: [Bin] = []
    /// Days in it, and those the app was opened on.
    var length = 0
    var used = 0
    var total = 0
    /// Seconds by tab, then by hour.
    var hours: [[Int]] = Array(repeating: Array(repeating: 0, count: 24), count: UsageArea.allCases.count)
    var week = Array(repeating: 0, count: 7 * 24)
    var listenHours = Array(repeating: 0, count: 24)
    var surahs: [(id: Int, seconds: Int)] = []
    var reciters: [(name: String, seconds: Int)] = []
    var books: [(slug: String, count: Int)] = []
    var phrases: [(index: Int, count: Int)] = []
    var articles: [(id: String, count: Int)] = []
    var resources: [(id: String, count: Int)] = []
    var activity: [ActivityKind: Int] = [:]
    var activeDays = 0
    var bestActions = 0
    var opens = 0, searches = 0, tafsir = 0, asked = 0, shared = 0, qibla = 0, longest = 0
    /// By the hour: reading in seconds, hadiths and dhikr in counts.
    var readHours = Array(repeating: 0, count: 24)
    var hadithHours = Array(repeating: 0, count: 24)
    var dhikrHours = Array(repeating: 0, count: 24)
    var asPages = 0, asList = 0
    var riwayat: [(tag: String, seconds: Int)] = []
    var ayahs: [(surah: Int, ayah: Int, count: Int)] = []
    var stays = Array(repeating: 0, count: UsageStay.count)
    var moves = Array(repeating: Array(repeating: 0, count: UsageArea.allCases.count), count: UsageArea.allCases.count)
    var byNotification = 0, byLink = 0
    #if HAS_ADHAN
    var corners: [(prayer: String, onTime: Int, prayed: Int, due: Int)] = []
    /// How many marks each prayer had in each five minutes after its time, the last step everything later.
    var marked = Array(repeating: Array(repeating: 0, count: UsageLog.lastMarkStep + 1), count: 5)
    #endif

    var actions: Int { activity.values.reduce(0, +) }
    var reading: Int { bins.reduce(0) { $0 + $1.days.reduce(0) { $0 + $1.readingTotal } } }
    var listening: Int { listenHours.reduce(0, +) }

    static func make(_ record: YouRecord, _ range: YouRange) -> YouSpan {
        var span = YouSpan()
        let keys = YouRecord.keys(from: record.first ?? record.today, to: record.today, atMost: range.days)
        span.length = keys.count
        // A week at least on the axis, or a first day would be one column as wide as the page.
        span.bins = bins(YouRecord.keys(from: "", to: record.today, atMost: max(keys.count, 7)), record)

        var surahs: [Int: Int] = [:], reciters: [String: Int] = [:], books: [String: Int] = [:], phrases: [Int: Int] = [:]
        var articles: [String: Int] = [:], resources: [String: Int] = [:], riwayat: [String: Int] = [:], ayahs: [Int: Int] = [:]
        let areas = UsageArea.allCases.count
        let calendar = Calendar.current
        for key in keys {
            guard let day = record.days[key] else { continue }
            let weekday = ActivityLog.date(fromKey: key).map { calendar.component(.weekday, from: $0) - 1 } ?? 0
            if !day.time.isEmpty {
                span.used += 1
                for index in day.time.indices where day.time[index] > 0 {
                    span.hours[index / 24][index % 24] += day.time[index]
                    span.week[weekday * 24 + index % 24] += day.time[index]
                    span.total += day.time[index]
                }
            }
            for hour in day.listenHours.indices { span.listenHours[hour] += day.listenHours[hour] }
            for hour in day.readHours.indices { span.readHours[hour] += day.readHours[hour] }
            for hour in day.hadithHours.indices { span.hadithHours[hour] += day.hadithHours[hour] }
            for hour in day.dhikrHours.indices { span.dhikrHours[hour] += day.dhikrHours[hour] }
            for step in day.stays.indices { span.stays[step] += day.stays[step] }
            for place in day.moves.indices { span.moves[place / areas][place % areas] += day.moves[place] }
            span.asPages += day.asPages
            span.asList += day.asList
            span.byNotification += day.byNotification
            span.byLink += day.byLink
            riwayat.merge(day.riwayat, uniquingKeysWith: +)
            ayahs.merge(day.ayahs, uniquingKeysWith: +)
            #if HAS_ADHAN
            for (place, count) in day.marked where place / 100 < 5 { span.marked[place / 100][min(place % 100, UsageLog.lastMarkStep)] += count }
            #endif
            surahs.merge(day.reading, uniquingKeysWith: +)
            reciters.merge(day.reciters, uniquingKeysWith: +)
            books.merge(day.books, uniquingKeysWith: +)
            phrases.merge(day.phrases, uniquingKeysWith: +)
            articles.merge(day.articles, uniquingKeysWith: +)
            resources.merge(day.resources, uniquingKeysWith: +)
            span.activity.merge(day.activity, uniquingKeysWith: +)
            if day.actions > 0 { span.activeDays += 1 }
            span.bestActions = max(span.bestActions, day.actions)
            span.opens += day.opens
            span.searches += day.searches
            span.tafsir += day.tafsir
            span.asked += day.asked
            span.shared += day.shared
            span.qibla += day.qibla
            span.longest = max(span.longest, day.longest)
        }
        span.surahs = surahs.filter { $0.value >= 60 }.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map { ($0.key, $0.value) }
        span.reciters = reciters.filter { $0.value >= 60 }.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map { ($0.key, $0.value) }
        span.riwayat = riwayat.filter { $0.value >= 60 }.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map { ($0.key, $0.value) }
        span.ayahs = ayahs.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map { ($0.key / 1_000, $0.key % 1_000, $0.value) }
        span.books = books.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map { ($0.key, $0.value) }
        span.phrases = phrases.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map { ($0.key, $0.value) }
        span.articles = articles.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map { ($0.key, $0.value) }
        span.resources = resources.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map { ($0.key, $0.value) }

        #if HAS_ADHAN
        // From the first prayer marked, a day paused left out, and today's counted once answered.
        let prayerKeys = record.firstPrayer.map { YouRecord.keys(from: $0, to: record.today, atMost: range.days) } ?? []
        span.corners = Settings.canonicalObligatoryPrayers.map { prayer in
            var corner = (prayer: prayer, onTime: 0, prayed: 0, due: 0)
            for key in prayerKeys {
                guard record.isDue(prayer, on: key) else { continue }
                let mark = record.days[key]?.marks[prayer]
                corner.due += 1
                if mark == .onTime { corner.onTime += 1 }
                if mark?.isPrayed == true { corner.prayed += 1 }
            }
            return corner
        }
        #endif
        return span
    }

    /// A column a day up to a month, a week up to four months, then a month.
    private static func bins(_ keys: [String], _ record: YouRecord) -> [Bin] {
        func day(_ key: String) -> YouDay { record.days[key] ?? YouDay() }
        let dates = keys.map { ActivityLog.date(fromKey: $0) ?? Date() }
        if keys.count <= 31 {
            return keys.indices.map { index in
                let fromLast = keys.count - 1 - index
                let axis = keys.count <= 8 ? dates[index].formatted(.dateTime.weekday(.abbreviated))
                    : fromLast.isMultiple(of: 7) ? dates[index].formatted(.dateTime.day().month(.abbreviated)) : ""
                return Bin(title: YouText.day(dates[index]), axis: axis.localizedDigits, days: [day(keys[index])])
            }
        }
        if keys.count <= 124 {
            let count = (keys.count + 6) / 7
            return (0..<count).map { week in
                // Whole weeks back from today, the first one short.
                let end = keys.count - (count - 1 - week) * 7, start = max(end - 7, 0)
                let axis = (count - 1 - week).isMultiple(of: max(count / 4, 1)) ? dates[start].formatted(.dateTime.day().month(.abbreviated)) : ""
                return Bin(title: "\(YouText.day(dates[start])) – \(YouText.day(dates[end - 1]))", axis: axis.localizedDigits, days: keys[start..<end].map(day))
            }
        }
        var months: [(key: Substring, at: Int, days: [YouDay])] = []
        for (index, key) in keys.enumerated() {
            if months.last?.key != key.prefix(7) { months.append((key.prefix(7), index, [])) }
            months[months.count - 1].days.append(day(key))
        }
        let every = max((months.count + 12) / 13, 1)
        return months.enumerated().map { index, month in
            Bin(title: dates[month.at].formatted(.civilMonths.month(.wide).year()).localizedDigits,
                axis: (months.count - 1 - index).isMultiple(of: every) ? dates[month.at].formatted(.civilMonths.month(every > 1 ? .abbreviated : .narrow)) : "",
                days: month.days)
        }
    }

    func columns(_ values: (YouDay) -> [Int]) -> [YouColumn] {
        bins.enumerated().map { index, bin in
            let each = bin.days.map(values)
            let sums = each.first.map { first in first.indices.map { part in each.reduce(0) { $0 + $1[part] } } } ?? []
            return YouColumn(id: "\(index)", title: bin.title, axis: bin.axis, values: sums)
        }
    }
}

// MARK: - The page

enum YouTopic: String, CaseIterable, Identifiable {
    case days, time, prayer, quran, hadith, islam

    /// The painting over each part's card.
    var scene: String {
        switch self {
        case .days: return "summit"
        case .time: return "sunRoad"
        case .prayer: return "prayerHall"
        case .quran: return "openMushaf"
        case .hadith: return "library"
        case .islam: return "masjidGate"
        }
    }

    var id: String { rawValue }

    static var available: [YouTopic] {
        allCases.filter { topic in
            switch topic {
            case .prayer:
                #if HAS_ADHAN
                return true
                #else
                return false
                #endif
            case .quran:
                #if HAS_QURAN
                return true
                #else
                return false
                #endif
            case .hadith:
                #if HAS_HADITH
                return true
                #else
                return false
                #endif
            case .days, .time, .islam: return true
            }
        }
    }

    var title: String {
        switch self {
        case .days: return String(localized: "Days")
        case .time: return YouText.timeName
        case .prayer: return String(localized: "Prayer")
        case .quran: return String(localized: "Quran")
        case .hadith: return String(localized: "Hadith")
        case .islam: return String(localized: "Islam")
        }
    }

    var systemImage: String {
        switch self {
        case .days: return "calendar"
        case .time: return "clock.fill"
        case .prayer: return "checkmark.circle.fill"
        case .quran: return UsageArea.quran.systemImage
        case .hadith: return UsageArea.hadith.systemImage
        case .islam: return UsageArea.islam.systemImage
        }
    }

    /// What its pictures show, under the door to it.
    var summary: String {
        switch self {
        case .days: return String(localized: "Your year in squares and by the moon, your streaks and your milestones")
        case .time: return String(localized: "When you open the app, where the time goes and how you move")
        case .prayer: return String(localized: "Your five prayers as a star, a wheel and moons")
        case .quran: return String(localized: "Your way through the mushaf, and what you read and hear most")
        case .hadith: return String(localized: "Your path through the books, and the Companions behind it")
        case .islam: return String(localized: "Your dhikr as beads and a river, and what you open most")
        }
    }

    var next: YouTopic? {
        let all = Self.available
        return all.firstIndex(of: self).flatMap { $0 + 1 < all.count ? all[$0 + 1] : nil }
    }
}

/// What the page pushes.
enum YouDoor: Hashable {
    case day(String)
    case recording
    case tracker
    case narrator(Int)
}

struct YouInNumbersView: View {
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var prayerTracker = PrayerTracker.shared
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var typeSize
    private let settings = Settings.shared

    @State private var record: YouRecord?
    @State private var span = YouSpan()
    @State private var streak = ActivityLog.Streak()
    @State private var topic: YouTopic
    @State private var range: YouRange
    @State private var metric = YouMetric.time
    @State private var lit: Int?
    @State private var door: YouDoor?
    @State private var memo = YouMemo()
    #if HAS_QURAN
    @State private var ayahSheet: AyahRowSheetRequest?
    #endif
    #if HAS_HADITH
    @State private var findings: YouHadithFindings?
    #endif

    private static let top = "top"

    init() {
        var topic = YouTopic.days
        var range = YouRange.remembered()
        #if DEBUG
        // `-youTopic quran`, `-youRange year` (with `-settingsOpen youInNumbers`): the part and the range it opens on.
        // Headless verification only.
        let arguments = ProcessInfo.processInfo.arguments
        func named(_ flag: String) -> String? {
            arguments.firstIndex(of: flag).flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
        }
        topic = named("-youTopic").flatMap(YouTopic.init(rawValue:)) ?? topic
        range = named("-youRange").flatMap(YouRange.init(rawValue:)) ?? range
        #endif
        _topic = State(initialValue: topic)
        _range = State(initialValue: range)
        // The page as it last stood this launch (or as a prewarm found it), so it opens whole; `load`
        // refreshes it.
        if let cached = YouRecord.openingPage(range: range) {
            _record = State(initialValue: cached.record)
            _metric = State(initialValue: cached.metric)
            if cached.range == range { _span = State(initialValue: cached.span) }
            _streak = State(initialValue: ActivityLog.shared.summary.streak)
        }
    }

    private var accent: Color { appearance.accent }

    var body: some View {
        ScrollViewReader { proxy in
            List {
                hero

                if let record {
                    switch topic {
                    case .days: daysPart(record)
                    case .time: timePart(record)
                    case .prayer:
                        #if HAS_ADHAN
                        prayerPart(record)
                        #endif
                    case .quran:
                        #if HAS_QURAN
                        quranPart(record)
                        #endif
                    case .hadith:
                        #if HAS_HADITH
                        hadithPart(record)
                        #endif
                    case .islam: islamPart(record)
                    }
                    nextSection(proxy)
                    recordingSection(record)
                }
            }
            .applyConditionalListStyle()
            .themedListRowBackground()
            #if HAS_QURAN
            .listedAyahSheets($ayahSheet)
            #endif
        }
        .navigationTitle("Your Stats")
        .navigationBarTitleDisplayMode(.inline)
        .pushDestination(item: $door) { door in
            switch door {
            case let .day(key): YouDayView(record: record ?? YouRecord(), day: key)
            case .recording: UsageRecordingView()
            case .tracker:
                #if HAS_ADHAN
                PrayerTrackerView()
                #endif
            case let .narrator(id):
                #if HAS_HADITH
                HadithNarratorView(narratorID: id)
                #endif
            }
        }
        .task {
            // Opened whole from the warmed copy, the refresh waits out the push: its main-thread part
            // (90 to 140 ms, measured 2026-12-20) dropped frames in the slide when it ran at once.
            if record != nil {
                try? await Task.sleep(nanoseconds: 450_000_000)
                guard !Task.isCancelled else { return }
            }
            await load()
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-youRecording") { door = .recording }
            if ProcessInfo.processInfo.arguments.contains("-youDay") { door = .day(Settings.dayKey(Date().addingTimeInterval(-86_400))) }
            #endif
        }
        // Left open past midnight: the record ends on the day it was gathered (2026-12-26).
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: DispatchQueue.main)) { _ in
            Task { await load() }
        }
        // Back from the switch or a day: what was recorded or erased meanwhile.
        .onChange(of: door) { now in
            // Once the slide back is over, as the way in waits out the push (2026-12-26): the gather, and every
            // picture drawn again at its end, ran inside it.
            guard now == nil else { return }
            Task {
                try? await Task.sleep(nanoseconds: 450_000_000)
                guard door == nil else { return }
                await load()
            }
        }
    }

    private func load() async {
        let next = await YouRecord.gather()
        // Coming with an update, the clock has a day and the rest has a past: the squares open on
        // whichever has the most days to show, and on the time once it has a month of them.
        if record == nil { metric = YouRecord.openingMetric(next) }
        streak = ActivityLog.shared.summary.streak
        span = YouSpan.make(next, range)
        memo.clear()
        record = next
        YouRecord.page = YouRecord.PageCache(record: next, range: range, span: span, metric: metric)
    }

    // MARK: The top

    private var hero: some View {
        ResourceHeroSection(ResourceHero(
            eyebrow: String(localized: "YOUR STATS"),
            systemImage: "chart.bar.xaxis",
            headline: String(localized: "Your days in the app"),
            message: String(localized: "Kept on this device, for you alone. Slide a finger across any picture to read it, and tap to open what it shows.")
        ) {
            VStack(alignment: .leading, spacing: 12) {
                FlowLayout(spacing: 6) {
                    ForEach(YouTopic.available) { entry in
                        Button {
                            settings.hapticFeedback()
                            topic = entry
                        } label: {
                            Text(entry.title)
                        }
                        .buttonStyle(.accentChip(filled: topic == entry))
                        .accessibilityAddTraits(topic == entry ? .isSelected : [])
                    }
                }

                // The range and what it adds up to change together; a plain binding, never animated (the
                // segmented indicator bounced under one).
                Picker("Range", selection: Binding(
                    get: { range },
                    set: { next in
                        range = next
                        next.remember()
                        if let record {
                            span = YouSpan.make(record, next)
                            // The page reopens on this range, so its cached sums are this range's too.
                            YouRecord.page = YouRecord.PageCache(record: record, range: next, span: span, metric: metric)
                        }
                    }
                )) {
                    ForEach(YouRange.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            .padding(.top, 4)
        }.scene(topic.scene).folding(.message))
        .id(Self.top)
    }

    @ViewBuilder
    private func nextSection(_ proxy: ScrollViewProxy) -> some View {
        if let next = topic.next {
            Section {
                Button {
                    settings.hapticFeedback()
                    topic = next
                    // The next part's rows are in the List before it is asked to scroll among them.
                    DispatchQueue.main.async { proxy.scrollTo(Self.top, anchor: .top) }
                } label: {
                    SettingsRowLabel(title: next.title, systemImage: next.systemImage, subtitle: next.summary, showsChevron: true)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } header: {
                Text("NEXT")
            }
        }
    }

    private func recordingSection(_ record: YouRecord) -> some View {
        Section {
            Button {
                settings.hapticFeedback()
                door = .recording
            } label: {
                SettingsRowLabel(title: String(localized: "What Is Recorded"), systemImage: "lock.fill",
                                 subtitle: String(localized: "What is kept, where, and how to turn it off"),
                                 value: UsageLog.isRecording ? String(localized: "On") : String(localized: "Off"), showsChevron: true)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } footer: {
            if let since = record.recordedSince.flatMap(ActivityLog.date(fromKey:)) {
                Text("Time, reading and listening are counted since \(YouText.longDay(since)). Prayers, ayahs, dhikr and hadiths go back as far as you marked them.")
            }
        }
    }

    // MARK: Pieces

    /// A figure over its name, in a row of equal tiles.
    private func tile(_ value: String, _ label: String, _ color: Color? = nil) -> some View {
        YouTile(value: value, label: label, color: color ?? accent)
    }

    /// `wide`: the tiles in a row on an iPad or a Mac, where two of them would each be 400 pt of empty card.
    private func tiles<Content: View>(wide: Int? = nil, @ViewBuilder _ content: () -> Content) -> some View {
        SummaryTileGrid(columns: 2, wide: wide.map { WideColumns($0, tile: 150) }, spacing: 8, columnSpacing: 8) { content() }
            .padding(.vertical, 4)
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
    }

    private var areaParts: [YouPart] { UsageArea.allCases.map { YouPart(name: $0.title, color: $0.color) } }

    private func timeChart(_ columns: [YouColumn], _ parts: [YouPart], lit: Int? = nil) -> StackedColumns {
        StackedColumns(columns: columns, parts: parts, scale: .time(columns.map(\.total).max() ?? 0), text: YouText.time, lit: lit)
    }

    /// The name of what a column stands for: a day, a week or a month.
    private var perColumn: String {
        // The longest of them: the first is often cut short (a range that begins on the 29th).
        switch span.bins.map(\.days.count).max() ?? 1 {
        case ...1: return String(localized: "Each column is a day.")
        case ...7: return String(localized: "Each column is a week.")
        default: return String(localized: "Each column is a month.")
        }
    }

    @ViewBuilder
    private func emptyRow(_ text: String, _ symbol: String) -> some View {
        EmptyStateView(text, symbol: symbol, size: .row)
    }

    // MARK: Days

    @ViewBuilder
    private func daysPart(_ record: YouRecord) -> some View {
        Section {
            tiles(wide: 4) {
                tile(YouText.time(span.total), String(localized: "Time in the app"))
                tile(YouText.time(span.used > 0 ? span.total / span.used : 0), String(localized: "A day, on average"))
                tile(String(localized: "\(span.activeDays) of \(span.length)"), String(localized: "Active days"))
                tile(span.actions.formatted(), String(localized: "Actions"))
            }
        } header: {
            Text("AT A GLANCE")
        }

        Section {
            DataChartBlock(title: String(localized: "The last twelve months"),
                           note: String(localized: "A row for each month and a square for each day, stronger the more you did. Tap a day to see all of it.")) {
                VStack(alignment: .leading, spacing: 12) {
                    FlowLayout(spacing: 6) {
                        ForEach(YouMetric.available) { entry in
                            Button {
                                settings.hapticFeedback()
                                metric = entry
                            } label: {
                                Text(entry.title)
                            }
                            .buttonStyle(.accentChip(filled: metric == entry, tint: entry.color(accent)))
                            .accessibilityAddTraits(metric == entry ? .isSelected : [])
                        }
                    }
                    YearSquares(months: memo("year.\(metric.rawValue)") { record.year(metric) }, color: metric.color(accent), text: metric.text, today: record.today) { door = .day($0) }
                }
            }
            DataChartBlock(title: String(localized: "The same year by the moon"),
                           note: String(localized: "A ray for each day of the Islamic year, longer the more you did, with Ramadan shaded and a dot at today. The months run from Muharram at the top, numbered inside. Days still to come show last year's.")) {
                HijriRing(days: memo("moon.\(metric.rawValue).\(settings.hijriOffset)") { record.hijriYear(metric, offset: settings.hijriOffset) },
                          months: hijriMonths.map { AppLanguage.isArabicScript ? $0.arabic : $0.english.localizedDisplay },
                          color: metric.color(accent), text: metric.text, today: record.today) { door = .day($0) }
            }
        } header: {
            Text("YOUR YEAR")
        }

        let beside = memo("beside.\(range.rawValue)") { record.besideTheLast(range) }
        if !beside.isEmpty {
            Section {
                DataChartBlock(title: besideTitle) {
                    TwinBars(rows: beside, nowName: nowName, beforeName: beforeName, color: accent)
                }
            } header: {
                Text("THEN AND NOW")
            }
        }

        // Remembered like the runs beside it: each walk made a date and a key for every day back to the start,
        // twice a pass (up to 1,850 days on All), on every tap of a metric, topic or range (2026-12-26).
        let start = memo("start.\(range.rawValue)") { YouRecord.keys(from: record.first ?? record.today, to: record.today, atMost: max(range.days, 60)).first ?? record.today }
        let runs = memo("runs.\(start)") { record.runs(from: start, done: { $0.actions > 0 }, forgives: true) }
        Section {
            tiles {
                tile(streak.current.formatted(), String(localized: "Current"))
                tile(streak.longest.formatted(), String(localized: "Longest"))
            }
            if !runs.isEmpty, let first = ActivityLog.date(fromKey: start) {
                DataChartBlock(title: String(localized: "Every run of days"),
                               note: String(localized: "Each arch spans a run of active days. One missed day a month is forgiven, and a day counts once you read, listen, make dhikr or open a hadith.")) {
                    StreakArcs(runs: runs, first: first, days: memo("days.\(start)") { YouRecord.keys(from: start, to: record.today).count }, color: accent)
                }
            }
        } header: {
            Text(String(localized: "Activity streak").localizedUppercase)
        }

        if span.actions > 0 {
            let parts = [YouPart(name: ActivityKind.read.title, color: UsageArea.quran.color),
                         YouPart(name: ActivityKind.hadith.title, color: UsageArea.hadith.color),
                         YouPart(name: ActivityKind.dhikr.title, color: UsageArea.islam.color)]
            Section {
                ForEach(ActivityKind.allCases, id: \.self) { kind in
                    HStack(spacing: 10) {
                        Image(systemName: kind.systemImage)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(accent)
                            .frame(width: 20)
                        Text(kind.title)
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(kind.amount(span.activity[kind] ?? 0))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                    .accessibilityElement(children: .combine)
                }
                let columns = span.columns { [$0.activity[.read] ?? 0, $0.activity[.hadith] ?? 0, $0.activity[.dhikr] ?? 0] }
                DataChartBlock(title: String(localized: "Ayahs, hadiths and dhikr"), note: perColumn) {
                    VStack(alignment: .leading, spacing: 8) {
                        PartsLegend(parts: parts)
                        StackedColumns(columns: columns, parts: parts, scale: .count(columns.map(\.total).max() ?? 0), text: { $0.formatted() })
                    }
                }
            } header: {
                Text("WHAT YOU DID")
            } footer: {
                Text(analyticsActionFootnote)
            }
        }

        togetherSection(record)

        let stops = memo("milestones") { record.milestones() }
        if !stops.isEmpty {
            Section {
                DataChartBlock(title: String(localized: "The road so far"),
                               note: String(localized: "Each stop is the day you reached it, counted from the first day on record, and the dashed one is next. Tap a stop to see its day.")) {
                    MilestoneRoad(stops: stops) { door = .day($0) }
                }
            } header: {
                Text("MILESTONES")
            }
        }

        let bests = memo("bests") { record.bests() }
        if !bests.isEmpty {
            Section {
                ForEach(bests) { best in
                    Button {
                        settings.hapticFeedback()
                        door = .day(best.day)
                    } label: {
                        SettingsRowLabel(title: best.title, systemImage: best.systemImage,
                                         subtitle: ActivityLog.date(fromKey: best.day).map(YouText.longDay), value: best.value, showsChevron: true)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("YOUR BEST DAYS")
            }
        }
    }

    private var besideTitle: String {
        switch range {
        case .week: return String(localized: "The last 7 days and the 7 before")
        case .month: return String(localized: "The last 30 days and the 30 before")
        case .year, .all: return String(localized: "The last twelve months and the twelve before")
        }
    }

    private var nowName: String {
        switch range {
        case .week: return String(localized: "Last 7 days")
        case .month: return String(localized: "Last 30 days")
        case .year, .all: return String(localized: "Last twelve months")
        }
    }

    private var beforeName: String {
        switch range {
        case .week: return String(localized: "The 7 before")
        case .month: return String(localized: "The 30 before")
        case .year, .all: return String(localized: "The twelve before")
        }
    }

    /// What tends to come together, over every day on record: only what the days bear out is shown.
    @ViewBuilder
    private func togetherSection(_ record: YouRecord) -> some View {
        #if HAS_ADHAN
        let fajr = memo("fajr") { record.withFajrOnTime() }
        #else
        let fajr: [TwinBars.Row] = []
        #endif
        let fridays = memo("fridays") { record.onFridays() }
        if !fajr.isEmpty || !fridays.isEmpty {
            Section {
                #if HAS_ADHAN
                if !fajr.isEmpty {
                    DataChartBlock(title: String(localized: "When Fajr is on time")) {
                        TwinBars(rows: fajr, nowName: String(localized: "Fajr on time"), beforeName: String(localized: "Other days"), color: PrayerMark.onTime.tint)
                    }
                }
                #endif
                if !fridays.isEmpty {
                    DataChartBlock(title: String(localized: "On Fridays")) {
                        TwinBars(rows: fridays, nowName: String(localized: "Fridays"), beforeName: String(localized: "Other days"), color: accent)
                    }
                }
            } header: {
                Text("WHAT GOES TOGETHER")
            } footer: {
                Text("An average day of each kind, over every day on record. It shows what falls together, not what causes what.")
            }
        }
    }

    // MARK: Time

    @ViewBuilder
    private func timePart(_ record: YouRecord) -> some View {
        Section {
            DataChartBlock(title: String(localized: "Your day as a clock"),
                           note: String(localized: "Noon is at the top and midnight at the foot. Each petal is an hour, as large as the time you spent in it. The dots on the rim are today's prayers.")) {
                VStack(spacing: 12) {
                    DayRose(hours: span.hours, parts: areaParts, prayers: todaysPrayers, lit: lit)
                    PartsLegend(parts: areaParts)
                }
            }
        } header: {
            Text("ROUND THE CLOCK")
        }

        Section {
            DataSplitBar(parts: UsageArea.allCases.enumerated().compactMap { index, area in
                let seconds = span.hours[index].reduce(0, +)
                return seconds > 0 ? DataSplitBar.Part(id: area.id, value: Double(seconds), color: area.color.opacity(lit == nil || lit == index ? 1 : 0.25),
                                                       spoken: "\(area.title): \(YouText.time(seconds))") : nil
            })
            .padding(.vertical, 6)
            ForEach(Array(UsageArea.allCases.enumerated()), id: \.element) { index, area in
                let seconds = span.hours[index].reduce(0, +)
                Button {
                    settings.hapticFeedback()
                    lit = lit == index ? nil : index
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: lit == index ? "checkmark.circle.fill" : "circle.fill")
                            .font(.footnote)
                            .foregroundStyle(area.color)
                            .frame(width: 20)
                        Text(area.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.primary)
                        Spacer()
                        Text(YouText.time(seconds))
                            .font(.subheadline)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Text((span.total > 0 ? Double(seconds) / Double(span.total) : 0).formatted(.percent.precision(.fractionLength(0))))
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(Color.primary)
                            .frame(minWidth: 40, alignment: .trailing)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(lit == index ? .isSelected : [])
            }
        } header: {
            Text("WHERE THE TIME GOES")
        } footer: {
            Text("Tap a tab to pick it out on the clock and the columns.")
        }

        Section {
            DataChartBlock(title: String(localized: "Time in the app"), note: perColumn) {
                timeChart(span.columns { day in UsageArea.allCases.map(day.seconds) }, areaParts, lit: lit)
            }
            DataChartBlock(title: String(localized: "Your days against the sky"),
                           note: String(localized: "A column for each day, from midnight at the top to midnight at the foot, dark before Fajr and after Isha. An hour lights up when you opened the app in it, in the color of the tab you spent most of it on. Tap a day to see all of it.")) {
                VStack(alignment: .leading, spacing: 8) {
                    PartsLegend(parts: areaParts)
                    SkyDays(days: memo("sky.\(range.rawValue)") { record.skyDays(YouRecord.columns(range, most: 60)) }, parts: areaParts) { door = .day($0) }
                }
            }
        } header: {
            Text("DAY BY DAY")
        }

        Section {
            DataChartBlock(title: String(localized: "Your week, hour by hour"),
                           note: String(localized: "Each square is an hour of a weekday, stronger the more time you spent in it.")) {
                WeekHours(seconds: span.week, color: accent)
            }
        } header: {
            Text("YOUR WEEK")
        }

        let lanes = hourLanes
        if !lanes.isEmpty {
            Section {
                DataChartBlock(title: String(localized: "What you do when"),
                               note: String(localized: "From midnight to midnight, each hill rising at the hours you do most of it. The dashed lines are today's prayers.")) {
                    Ridges(lanes: lanes.map(\.lane), marks: [0, 6, 12, 18, 24].map { (Double($0) / 24, YouText.clock($0 % 24)) },
                           guides: todaysPrayers.map { $0.at / 24 }, wraps: true) { lane, hour in
                        DataCallout("\(lanes[lane].lane.name), \(YouText.hour(hour))", value: lanes[lane].text(lanes[lane].lane.values[hour]), color: lanes[lane].lane.color)
                    }
                }
            } header: {
                Text("HOUR BY HOUR")
            }
        }

        if span.moves.contains(where: { $0.contains { $0 > 0 } }) {
            Section {
                DataChartBlock(title: String(localized: "From tab to tab"),
                               note: String(localized: "A ribbon joins two tabs, wider the more often you went straight from one to the other. Touch a tab to see where you go from it.")) {
                    TabRibbons(moves: span.moves, parts: areaParts)
                }
            } header: {
                Text("HOW YOU MOVE")
            }
        }

        if span.stays.contains(where: { $0 > 0 }) {
            Section {
                DataChartBlock(title: String(localized: "How long you stay"), note: String(localized: "Every time you opened the app, by how long you stayed.")) {
                    let bars = span.stays.enumerated().map { step, count in
                        DataBar(id: "\(step)", label: Self.stay(step), value: Double(count), spoken: times(count))
                    }
                    // Six names side by side run into each other at the largest text sizes, and where
                    // the minutes have a longer name ("15–30min").
                    if typeSize.isAccessibilitySize || DataTextWidth.widest(bars.map(\.label), size: 11) > 48 {
                        DataRowChart(bars: bars, tint: accent)
                    } else {
                        DataColumnChart(bars: bars, height: 150)
                            .padding(.top, 4)
                    }
                }
                let byIcon = max(span.opens - span.byNotification - span.byLink, 0)
                let ways = [(String(localized: "App icon"), byIcon, accent), (String(localized: "Notification"), span.byNotification, UsageArea.adhan.color),
                            (String(localized: "Link or widget"), span.byLink, UsageArea.hadith.color)].filter { $0.1 > 0 }
                if ways.count > 1 {
                    DataChartBlock(title: String(localized: "What brings you in")) {
                        SplitList(parts: ways.map { SplitList.Part(name: $0.0, value: $0.1, color: $0.2) }, text: times)
                    }
                }
            } header: {
                Text("EACH VISIT")
            }
        }

        Section {
            // Six tiles, or eight once Ask AI has been asked: full rows either way.
            tiles(wide: span.asked > 0 ? 4 : 3) {
                tile(span.opens.formatted(), String(localized: "Times opened"))
                tile(YouText.time(span.longest), String(localized: "Longest sitting"))
                tile(span.searches.formatted(), String(localized: "Searches"))
                tile(span.shared.formatted(), YouText.sharedName)
                #if HAS_QURAN
                tile(span.tafsir.formatted(), String(localized: "Tafsir opened"))
                #endif
                #if HAS_ADHAN
                tile(span.qibla.formatted(), String(localized: "Qiblah checked"))
                #endif
                if span.asked > 0 {
                    tile(span.asked.formatted(), String(localized: "Questions to Ask AI"))
                    tile(span.articles.reduce(0) { $0 + $1.count }.formatted(), String(localized: "Articles opened"))
                }
            }
        } header: {
            Text("ALONG THE WAY")
        }
    }

    /// The hills of What You Do When, each with the words for an hour of it.
    private var hourLanes: [(lane: Ridges.Lane, text: (Int) -> String)] {
        var lanes: [(lane: Ridges.Lane, text: (Int) -> String)] = []
        func add(_ name: String, _ color: Color, _ values: [Int], _ text: @escaping (Int) -> String, _ note: (Int) -> String) {
            let total = values.reduce(0, +)
            if total > 0 { lanes.append((Ridges.Lane(name: name, color: color, values: values, note: note(total)), text)) }
        }
        let hours: (Int) -> String = { $0 >= 3600 ? YouText.time($0 / 3600 * 3600) : YouText.time($0) }
        #if HAS_QURAN
        add(YouText.readingName, UsageArea.quran.color, span.readHours, YouText.time, hours)
        add(String(localized: "Listening"), UsageArea.quran.color, span.listenHours, YouText.time, hours)
        #endif
        #if HAS_HADITH
        add(String(localized: "Hadith"), UsageArea.hadith.color, span.hadithHours, ActivityKind.hadith.amount) { $0.formatted() }
        #endif
        add(String(localized: "Dhikr"), UsageArea.islam.color, span.dhikrHours, ActivityKind.dhikr.amount) { $0.formatted() }
        return lanes
    }

    /// "<1m", "1–5m", "30m–1h", ">1h".
    private static func stay(_ step: Int) -> String {
        let limits = UsageStay.limits
        if step == 0 { return "<\(YouText.time(limits[0]))" }
        if step == limits.count { return ">\(YouText.time(limits[limits.count - 1]))" }
        let from = limits[step - 1], to = limits[step]
        return "\(to < 3600 ? (from / 60).formatted().localizedDigits : YouText.time(from))–\(YouText.time(to))"
    }

    private var todaysPrayers: [DayRose.Prayer] {
        #if HAS_ADHAN
        let names = Set(Settings.canonicalObligatoryPrayers)
        let calendar = Calendar.current
        // The five by their own times, whatever the list shows (a traveler's pairs, a Friday's Jumuah).
        return (settings.getPrayerTimes(for: Date(), fullPrayers: true) ?? []).compactMap { prayer in
            let covered = Settings.canonicalCoverage(of: prayer.nameTransliteration)
            guard covered.count == 1, let name = covered.first, names.contains(name) else { return nil }
            let parts = calendar.dateComponents([.hour, .minute], from: prayer.time)
            return DayRose.Prayer(name: trackerPrayerLabel(prayer.nameTransliteration), at: Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60)
        }
        #else
        return []
        #endif
    }

    // MARK: Prayer

    #if HAS_ADHAN
    /// The middle mark: half came sooner.
    private static func usual(_ steps: [Int]) -> String {
        let total = steps.reduce(0, +)
        guard total > 0 else { return "" }
        var passed = 0
        for (step, count) in steps.enumerated() {
            passed += count
            if passed * 2 >= total { return step == UsageLog.lastMarkStep ? "> \(YouText.time(step * UsageLog.markStep))" : YouText.time((step + 1) * UsageLog.markStep) }
        }
        return ""
    }

    private static func after(_ step: Int) -> String {
        let from = YouText.time(step * UsageLog.markStep)
        return step == UsageLog.lastMarkStep ? "> \(from)" : "\(from) – \(YouText.time((step + 1) * UsageLog.markStep))"
    }

    @ViewBuilder
    private func prayerPart(_ record: YouRecord) -> some View {
        if let firstPrayer = record.firstPrayer {
            let names = span.corners.map { trackerPrayerLabel($0.prayer) }
            Section {
                DataChartBlock(title: String(localized: "Your five prayers"),
                               note: String(localized: "Each corner is a prayer, and the shape reaches towards the ones you keep most. Green is prayed on time, orange is prayed at all, out of every day the prayer was due.")) {
                    PrayerPentagon(corners: span.corners.enumerated().map { index, corner in
                        let due = Double(max(corner.due, 1))
                        return PrayerPentagon.Corner(name: names[index], prayed: Double(corner.prayed) / due, onTime: Double(corner.onTime) / due,
                                                     prayedCount: corner.prayed, onTimeCount: corner.onTime, due: corner.due)
                    })
                }
            } header: {
                Text("THE FIVE")
            }

            let keys = YouRecord.keys(from: "", to: record.today, atMost: 30)
            Section {
                DataChartBlock(title: String(localized: "The last thirty days"),
                               note: String(localized: "Five rings, from Fajr outside to Isha inside. The oldest day starts beside the names and today ends at them. Tap a day to see all of it.")) {
                    VStack(spacing: 12) {
                        PrayerWheel(names: names, days: keys.map { key in
                            let day = record.days[key] ?? YouDay()
                            return PrayerWheel.Day(key: key, marks: Settings.canonicalObligatoryPrayers.map { day.marks[$0] }, exempt: day.exempt,
                                                   due: Settings.canonicalObligatoryPrayers.filter { record.isDue($0, on: key) }.count)
                        }) { door = .day($0) }
                        PartsLegend(parts: PrayerMark.allCases.map { YouPart(name: $0.shortTitle, color: $0.tint) })
                    }
                }
            } header: {
                Text("THE WHEEL")
            }

            let moons = memo("moons") { record.moons() }
            Section {
                DataChartBlock(title: String(localized: "Your prayers as moons"),
                               note: String(localized: "A moon for each prayer and month, lit as far as you prayed it on time. A full moon is a month with every one on time.")) {
                    PrayerMoons(names: names, months: moons.months, moons: moons.moons)
                }
            } header: {
                Text("MONTH BY MONTH")
            }

            if span.marked.contains(where: { $0.contains { $0 > 0 } }) {
                Section {
                    DataChartBlock(title: String(localized: "How soon you mark each prayer"),
                                   note: String(localized: "How long after its time came in you marked each prayer, counted on the day itself. At the end of each row is how long it usually takes you.")) {
                        Ridges(lanes: span.marked.enumerated().map { index, steps in
                            Ridges.Lane(name: names[index], color: PrayerMark.onTime.tint, values: steps, note: Self.usual(steps))
                        }, marks: (0...3).map { (Double($0 * 12) / Double(UsageLog.lastMarkStep + 1), YouText.time($0 * 3600)) }) { lane, step in
                            DataCallout("\(names[lane]), \(Self.after(step))", value: times(span.marked[lane][step]), color: PrayerMark.onTime.tint)
                        }
                    }
                } header: {
                    Text("AFTER THE ADHAN")
                }
            }

            let start = memo("fiveStart.\(range.rawValue)") { YouRecord.keys(from: firstPrayer, to: record.today, atMost: max(range.days, 60)).first ?? firstPrayer }
            let runs = memo("five.\(start)") {
                record.runs(from: start, done: { $0.marks.count == 5 && $0.marks.values.allSatisfy(\.isPrayed) }, forgives: false, bridges: { $0.exempt || $0.resumed })
            }
            Section {
                tiles {
                    tile(settings.trackerStats.currentStreak.formatted(), String(localized: "Current"), PrayerMark.onTime.tint)
                    tile(settings.trackerStats.bestStreak.formatted(), String(localized: "Longest"), PrayerMark.onTime.tint)
                }
                if !runs.isEmpty, let first = ActivityLog.date(fromKey: start) {
                    DataChartBlock(title: String(localized: "Days with all five"), note: String(localized: "Each arch spans a run of days with all five prayers prayed.")) {
                        StreakArcs(runs: runs, first: first, days: memo("days.\(start)") { YouRecord.keys(from: start, to: record.today).count }, color: PrayerMark.onTime.tint)
                    }
                }
            } header: {
                Text(String(localized: "Prayer streak").localizedUppercase)
            }
        } else {
            Section { emptyRow(String(localized: "Mark your prayers in the Prayer Tracker and they are drawn here."), "checkmark.circle") }
        }

        Section {
            Button {
                settings.hapticFeedback()
                door = .tracker
            } label: {
                SettingsRowLabel(title: String(localized: "Prayer Tracker"), systemImage: "checkmark.circle.fill",
                                 subtitle: String(localized: "Mark your prayers, and see each one in depth"), tint: SettingsTint.prayer, showsChevron: true)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
    #endif

    // MARK: Quran

    #if HAS_QURAN
    private struct OpenedAyah: Identifiable {
        let surah: Surah
        let ayah: Ayah
        let count: Int
        var id: Int { surah.id * 1_000 + ayah.id }
    }

    @ViewBuilder
    private func quranPart(_ record: YouRecord) -> some View {
        let color = UsageArea.quran.color, quiet = Color.primary.opacity(0.4)
        let reading = span.reading, listening = span.listening
        Section {
            tiles {
                tile(YouText.time(reading), YouText.readingName, color)
                tile(YouText.time(listening), String(localized: "Listening"), color)
            }
            if reading + listening > 0 {
                let parts = [YouPart(name: YouText.readingName, color: color), YouPart(name: String(localized: "Listening"), color: quiet)]
                DataChartBlock(title: String(localized: "Time with the Quran"), note: perColumn) {
                    VStack(alignment: .leading, spacing: 8) {
                        PartsLegend(parts: parts)
                        timeChart(span.columns { [$0.readingTotal, $0.listeningTotal] }, parts)
                    }
                }
            }
            if span.asPages + span.asList >= 60 {
                DataChartBlock(title: String(localized: "How you read")) {
                    SplitList(parts: [SplitList.Part(name: String(localized: "Mushaf pages"), value: span.asPages, color: color),
                                      SplitList.Part(name: String(localized: "List of ayahs"), value: span.asList, color: quiet)].filter { $0.value > 0 },
                              text: YouText.time)
                }
            }
            if span.riwayat.contains(where: { !$0.tag.isEmpty }) {
                DataChartBlock(title: String(localized: "In which riwayah")) {
                    DataRowChart(bars: span.riwayat.map { entry in
                        DataBar(id: entry.tag, label: Settings.Riwayah.option(for: entry.tag).displayLabel(omitsDefaultSuffix: true), value: Double(entry.seconds), spoken: YouText.time(entry.seconds))
                    }, figure: { YouText.time(Int($0.value)) }, tint: color)
                }
            }
        } header: {
            Text("READING AND LISTENING")
        }

        let journey = memo("journey.\(range.rawValue)") { record.journey(YouRecord.columns(range, most: 90)) }
        if journey.contains(where: { !$0.stops.isEmpty }) {
            Section {
                DataChartBlock(title: String(localized: "Your way through the mushaf"),
                               note: String(localized: "A column for each day, and the mushaf from its first page at the top to its last at the foot. Each mark is a surah you read that day, as tall as it is long, and the thread joins the ones you read longest.")) {
                    MushafJourney(days: journey, juz: record.juzMarks, color: color) { door = .day($0) }
                }
            } header: {
                Text("YOUR JOURNEY")
            }
        }

        if !record.atlas.sheets.isEmpty {
            let pages = record.readPages.values.filter { $0 >= 1 }.count
            Section {
                DataChartBlock(title: String(localized: "The pages you have read"),
                               note: (record.readPages.isEmpty
                                   ? String(localized: "Mark ayahs as read in the reader and their pages light up here.")
                                   : String(localized: "\(pages.formatted()) of \(record.atlas.sheets.count.formatted()) pages read in full."))
                                   + " " + String(localized: "A row for each juz, a square for each page. Tap a page to open it.")) {
                    ReadPages(atlas: record.atlas, read: record.readPages, color: color) { sheet in
                        AppNavigation.shared.openHafsAyah(sheet.firstSurah, sheet.firstAyah)
                    }
                }
                if record.readAyahs > 0 {
                    SummaryTileGrid(columns: 3, spacing: 8, columnSpacing: 8) {
                        tile(record.readAyahs.formatted(), String(localized: "Ayahs"), color)
                        tile(record.readWords.formatted(), String(localized: "Words"), color)
                        tile(record.readLetters.formatted(), String(localized: "Letters"), color)
                    }
                    .padding(.vertical, 4)
                    .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                    Text("The Prophet ﷺ said that whoever reads a letter of the Book of Allah has a good deed for it, and that a good deed is worth ten like it (Jami‘ at-Tirmidhi 2910, graded Sahih by al-Albani).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } header: {
                Text("YOUR KHATM")
            }
        }

        if record.towers.contains(where: { $0.opened + $0.played > 0 }) {
            let parts = [YouPart(name: String(localized: "Opened"), color: color), YouPart(name: String(localized: "Played"), color: quiet)]
            Section {
                DataChartBlock(title: String(localized: "The surahs you return to"),
                               note: String(localized: "All 114 from al-Fatihah to an-Nas, since you installed the app: how often you opened each above, and played it below. Tap one to open it.")) {
                    VStack(alignment: .leading, spacing: 8) {
                        PartsLegend(parts: parts)
                        SurahReflection(towers: record.towers, above: color, below: quiet) { AppNavigation.shared.open(.surah($0)) }
                    }
                }
            } header: {
                Text("YOUR SURAHS")
            }
        }

        if !span.surahs.isEmpty {
            Section {
                DataChartBlock(title: String(localized: "Where you read longest")) {
                    DataRowChart(bars: span.surahs.prefix(8).map { entry in
                        DataBar(id: "\(entry.id)", label: record.atlas.span(entry.id)?.name ?? "\(entry.id)", value: Double(entry.seconds), spoken: YouText.time(entry.seconds))
                    }, figure: { YouText.time(Int($0.value)) }, tint: color) { bar in
                        if let surah = Int(bar.id) { AppNavigation.shared.open(.surah(surah)) }
                    }
                }
            } header: {
                Text("TIME BY SURAH")
            }
        }

        let opened = span.ayahs.prefix(5).compactMap { entry -> OpenedAyah? in
            guard let surah = QuranData.shared.surah(entry.surah), let ayah = surah.ayahs.first(where: { $0.id == entry.ayah }) else { return nil }
            return OpenedAyah(surah: surah, ayah: ayah, count: entry.count)
        }
        if !opened.isEmpty {
            Section {
                ForEach(opened) { entry in
                    ListedAyahRow(surah: entry.surah, ayah: entry.ayah, readerNumbered: true, caption: times(entry.count), compact: true,
                                  onOpen: { AppNavigation.shared.open(.ayah($0, $1)) }, sheet: $ayahSheet)
                }
            } header: {
                Text("AYAHS YOU OPEN MOST")
            }
        }

        if listening > 0 {
            Section {
                DataChartBlock(title: String(localized: "When you listen"),
                               note: String(localized: "Noon is at the top and midnight at the foot. Listening counts while your phone is in your pocket too.")) {
                    DayRose(hours: [span.listenHours], parts: [YouPart(name: String(localized: "Listening"), color: color)], prayers: todaysPrayers)
                }
                if !span.reciters.isEmpty {
                    DataChartBlock(title: String(localized: "Who you listen to")) {
                        DataRowChart(bars: span.reciters.prefix(8).map { entry in
                            DataBar(id: entry.name, label: entry.name.localizedDisplay, value: Double(entry.seconds), spoken: YouText.time(entry.seconds))
                        }, figure: { YouText.time(Int($0.value)) }, tint: color)
                    }
                }
            } header: {
                Text("LISTENING")
            }
        }
    }
    #endif

    // MARK: Hadith

    #if HAS_HADITH
    @ViewBuilder
    private func hadithPart(_ record: YouRecord) -> some View {
        let color = UsageArea.hadith.color
        if record.trail.isEmpty {
            Section { emptyRow(String(localized: "Open a hadith and your path through the books starts here."), "text.book.closed") }
        } else {
            let opened = record.trail.reduce(0) { $0 + $1.steps.count }
            Section {
                DataChartBlock(title: String(localized: "Your path through the books"),
                               note: String(localized: "Each line is a book from its first hadith to its last, with a mark at each of the last \(opened.formatted()) you opened, the latest the strongest. Tap a mark to open its hadith.")) {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(record.trail, id: \.book.slug) { lane in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(lane.book.displayTitle).font(.caption.weight(.semibold))
                                    Spacer(minLength: 8)
                                    Text(lane.steps.count.formatted()).font(.caption2).monospacedDigit().foregroundStyle(.secondary)
                                }
                                HadithTrailLane(name: lane.book.displayTitle, steps: lane.steps, color: color) { step in
                                    AppNavigation.shared.openHadith(slug: lane.book.slug, idInBook: step.idInBook)
                                }
                            }
                        }
                    }
                }
            } header: {
                Text("YOUR PATH")
            }
            .task(id: opened) {
                let trail = record.trail
                findings = await Task.detached(priority: .userInitiated) { YouHadithFindings.make(trail) }.value
            }
        }

        if let findings, !findings.companions.isEmpty {
            Section {
                DataChartBlock(title: String(localized: "The Companions you read from"),
                               note: String(localized: "Each bubble is a Companion named in the chains of the hadiths on your path, larger the more of them are his or hers. Tap one to open the narrator's page.")) {
                    CompanionBubbles(bubbles: findings.companions, aspect: findings.aspect, accent: color) { door = .narrator($0) }
                }
            } header: {
                Text("THE COMPANIONS")
            }
        }

        if let findings, findings.graded > 0 {
            Section {
                DataChartBlock(title: String(localized: "How the hadiths you opened are graded")) {
                    SplitList(parts: findings.grades.map { SplitList.Part(name: $0.category.title, value: $0.count, color: HadithNarratorCard.color($0.category)) },
                              text: ActivityKind.hadith.amount)
                }
            } header: {
                Text("THEIR GRADES")
            }
        }

        let counted = span.columns { [$0.activity[.hadith] ?? 0] }
        if counted.contains(where: { $0.total > 0 }) {
            Section {
                DataChartBlock(title: String(localized: "Hadiths opened"), note: perColumn) {
                    StackedColumns(columns: counted, parts: [YouPart(name: String(localized: "Hadiths"), color: color)],
                                   scale: .count(counted.map(\.total).max() ?? 0), text: { $0.formatted() })
                }
                if !span.books.isEmpty {
                    DataChartBlock(title: String(localized: "By book")) {
                        DataRowChart(bars: span.books.prefix(10).map { entry in
                            DataBar(id: entry.slug, label: HadithCatalogBook.bySlug[entry.slug]?.displayTitle ?? entry.slug, value: Double(entry.count),
                                    spoken: ActivityKind.hadith.amount(entry.count))
                        }, tint: color) { bar in AppNavigation.shared.pendingHadithBook = bar.id }
                    }
                }
            } header: {
                Text("DAY BY DAY")
            }
        }
    }
    #endif

    // MARK: Islam

    @ViewBuilder
    private func islamPart(_ record: YouRecord) -> some View {
        let color = UsageArea.islam.color
        Section {
            DataChartBlock(title: String(localized: "Your dhikr as a string of beads"),
                           note: String(localized: "A bead for each of the last 33 days, as large as the dhikr you counted on it, from the long bead round to today. Tap one to see its day.")) {
                DhikrBeads(beads: YouRecord.keys(from: "", to: record.today, atMost: 33).map { key in
                    DhikrBeads.Bead(key: key, count: record.days[key]?.activity[.dhikr] ?? 0)
                }, color: color) { door = .day($0) }
            }
            if !span.phrases.isEmpty {
                let river = memo("river.\(range.rawValue)") { river(record) }
                DataChartBlock(title: String(localized: "The river of your dhikr"),
                               note: river.byWeek
                                   ? String(localized: "Each current is a phrase, as wide as the times you counted it in the week around each day, and the whole river is all of them together.")
                                   : String(localized: "Each current is a phrase, as wide as the times you counted it, and the whole river is all of them together.")) {
                    VStack(alignment: .leading, spacing: 10) {
                        PartsLegend(parts: river.parts)
                        KindRiver(columns: river.columns, parts: river.parts, text: { ActivityKind.dhikr.amount($0) })
                    }
                }
                DataChartBlock(title: String(localized: "What you said most")) {
                    DataRowChart(bars: span.phrases.prefix(8).map { entry in
                        DataBar(id: "\(entry.index)", label: phrase(entry.index), value: Double(entry.count), spoken: ActivityKind.dhikr.amount(entry.count))
                    }, tint: color)
                }
            }
        } header: {
            Text("DHIKR")
        }

        #if HAS_QURAN
        Section {
            SummaryTileGrid(columns: 3, spacing: 8, columnSpacing: 8) {
                YouGauge(done: record.tajweedDone, of: record.tajweed, title: String(localized: "Tajweed lessons"), color: color)
                YouGauge(done: record.grammarDone, of: record.grammar, title: String(localized: "Grammar lessons"), color: color)
                YouGauge(done: record.wordsKnown, of: record.words, title: String(localized: "Quran words"), color: color)
            }
            .padding(.vertical, 4)
        } header: {
            Text("LEARNING")
        }
        #endif

        let resources = span.resources.prefix(8).compactMap { entry in
            IslamView.resourceInfo(entry.id).map { (id: entry.id, title: $0.title, count: entry.count) }
        }
        let articles = span.articles.prefix(8).compactMap { entry in
            IslamArticleCatalog.byID[entry.id].map { (id: entry.id, title: $0.title.localizedDisplay, count: entry.count) }
        }
        if !resources.isEmpty || !articles.isEmpty {
            Section {
                if !resources.isEmpty {
                    DataChartBlock(title: String(localized: "Resources")) {
                        DataRowChart(bars: resources.map { DataBar(id: $0.id, label: $0.title, value: Double($0.count), spoken: times($0.count)) }, tint: color) { bar in
                            AppNavigation.shared.openIslam(.resource(bar.id))
                        }
                    }
                }
                if !articles.isEmpty {
                    DataChartBlock(title: String(localized: "Articles")) {
                        DataRowChart(bars: articles.map { DataBar(id: $0.id, label: $0.title, value: Double($0.count), spoken: times($0.count)) }, tint: color) { bar in
                            AppNavigation.shared.openIslam(.page(.article(bar.id)))
                        }
                    }
                }
            } header: {
                Text("WHAT YOU OPEN MOST")
            }
        }
    }

    /// The phrases said most over every day on record, and the rest as one: a phrase wears the same colour
    /// whichever span is open. Over a month of days each point is the week around it, or a day without dhikr
    /// would cut the river in two.
    private func river(_ record: YouRecord) -> (columns: [YouColumn], parts: [YouPart], byWeek: Bool) {
        var all: [Int: Int] = [:]
        for day in record.days.values { all.merge(day.phrases, uniquingKeysWith: +) }
        let shown = all.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.prefix(5).map(\.key)
        let colors = [UsageArea.islam.color, Color(.systemPurple), UsageArea.hadith.color, UsageArea.quran.color, UsageArea.adhan.color]
        var parts = shown.enumerated().map { YouPart(name: phrase($1), color: colors[$0]) }
        let others = all.count > shown.count
        if others { parts.append(YouPart(name: String(localized: "Other"), color: Color(.systemGray))) }
        let columns = span.columns { day in
            let counts = shown.map { day.phrases[$0] ?? 0 }
            return others ? counts + [day.phrases.values.reduce(0, +) - counts.reduce(0, +)] : counts
        }
        guard span.bins.count > 8, span.bins.allSatisfy({ $0.days.count == 1 }) else { return (columns, parts, false) }
        return (columns.indices.map { index in
            let near = columns[max(index - 3, 0)...min(index + 3, columns.count - 1)]
            return YouColumn(id: columns[index].id, title: "\(near.first?.title ?? "") – \(near.last?.title ?? "")", axis: columns[index].axis,
                             values: parts.indices.map { part in near.reduce(0) { $0 + $1.values[part] } })
        }, parts, true)
    }

    private func times(_ count: Int) -> String {
        count == 1 ? String(localized: "1 time") : String(localized: "\(count) times")
    }

    private func phrase(_ index: Int) -> String {
        guard commonDhikrItems.indices.contains(index) else { return String(localized: "Free count") }
        let item = commonDhikrItems[index]
        return AppLanguage.isArabicScript ? item.arabicText : item.transliteration
    }
}

// MARK: - Small pieces

/// A figure over its name.
struct YouTile: View {
    let value: String
    let label: String
    let color: Color

    var body: some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.title3.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(Color.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        // As tall as its row, whichever label wraps.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, 10)
        .padding(.horizontal, 6)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(color.opacity(0.12)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }
}

/// One whole in its parts: the bar, and under it each part's name, figure and share.
struct SplitList: View {
    struct Part: Identifiable {
        let name: String
        let value: Int
        let color: Color
        var id: String { name }
    }

    let parts: [Part]
    let text: (Int) -> String

    var body: some View {
        let total = max(parts.reduce(0) { $0 + $1.value }, 1)
        VStack(alignment: .leading, spacing: 10) {
            DataSplitBar(parts: parts.map { DataSplitBar.Part(id: $0.name, value: Double($0.value), color: $0.color, spoken: "\($0.name): \(text($0.value))") })
            VStack(spacing: 7) {
                ForEach(parts) { part in
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 2.5).fill(part.color).frame(width: 9, height: 9)
                        Text(part.name)
                            .foregroundStyle(Color.primary)
                        Spacer(minLength: 8)
                        Text(text(part.value))
                            .foregroundStyle(.secondary)
                        Text((Double(part.value) / Double(total)).formatted(.percent.precision(.fractionLength(0))))
                            .fontWeight(.semibold)
                            .foregroundStyle(Color.primary)
                            .frame(minWidth: 36, alignment: .trailing)
                    }
                    .font(.caption)
                    .monospacedDigit()
                }
            }
            .accessibilityHidden(true)
        }
    }
}

/// How far through something: a ring round the number done.
struct YouGauge: View {
    let done: Int
    let of: Int
    let title: String
    let color: Color

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                ActivityRing(fraction: of > 0 ? min(Double(done) / Double(of), 1) : 0, color: color, lineWidth: 7, animated: false)
                VStack(spacing: 0) {
                    Text(done.formatted())
                        .font(.headline)
                    Text("of \(of.formatted())")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(10)
            }
            .frame(width: 76, height: 76)
            Text(title)
                .font(.caption2.weight(.semibold))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, 10)
        .padding(.horizontal, 4)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(color.opacity(0.1)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue("\(done.formatted()) / \(of.formatted())")
    }
}
#endif
