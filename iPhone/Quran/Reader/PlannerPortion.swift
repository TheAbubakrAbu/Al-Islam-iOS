#if os(iOS)
import SwiftUI

// What the planner hands out for one day (Abu, 2026-12-29: "I want it to remind me every day read these surahs or
// read these surahs (x-y pages) and show em everything I need to read and I can click on it and mark each surah as
// done or each page as done or each juz as done ... be smart about it").
//
// A day's portion is a list of ayahs chosen once, in the morning, and kept with the plan until the next one: what is
// marked off it stays on it, ticked. It is measured in pages, not in ayahs: a hundred ayahs of Al-Baqarah are fourteen
// pages and a hundred of Juz 30 are four, so days of equal ayahs were days of very unequal reading. And it stops
// where a reader would: at the end of a surah when one is near, else at the foot of a page.

// MARK: - The Quran, with each ayah's length

/// Hafs's ayahs in mushaf order, each with its juz and its length as a share of its page (the letters it holds of the
/// page's). All of them come to 604.
enum PlannerBook {
    typealias Ref = QuranRevisionMath.AyahRef

    static let pages = 604

    private struct Kept {
        let key: String
        let all: [Ref]
        let place: [Int: Int]
        /// How many ayahs each surah has.
        let counts: [Int: Int]
    }
    private static var kept: Kept?

    private static func book(_ quran: [Surah]) -> Kept {
        let key = "\(quran.count)|\(quran.first?.displayName ?? "")"
        if let kept, kept.key == key { return kept }
        var letters: [Int: Int] = [:], found: [(surah: Surah, ayah: Ayah)] = []
        // Hafs ayahs only: `Surah.ayahs` also carries 50 slots that exist in another riwayah's numbering alone
        // (2:287, 112:5...), with no Hafs text (2026-10-12).
        for surah in quran {
            for ayah in surah.ayahs where ayah.existsInQiraah(nil, surahID: surah.id) {
                found.append((surah, ayah))
                letters[ayah.page ?? 0, default: 0] += max(ayah.letterCount, 1)
            }
        }
        let all = found.map { surah, ayah in
            Ref(surahID: surah.id, surahName: surah.nameTransliteration, ayahID: ayah.id, page: ayah.page, juz: ayah.juz ?? 0,
                length: Double(max(ayah.letterCount, 1)) / Double(max(letters[ayah.page ?? 0] ?? 1, 1)))
        }
        let made = Kept(key: key, all: all, place: Dictionary(uniqueKeysWithValues: all.enumerated().map { ($1.key, $0) }),
                        counts: Dictionary(grouping: all, by: \.surahID).mapValues(\.count))
        if quran.count == 114 { kept = made }
        return made
    }

    static func all(_ quran: [Surah]) -> [Ref] { book(quran).all }

    /// The ayahs of these keys, in mushaf order, or in the order of a plan that begins at `start`.
    static func refs(_ keys: some Sequence<Int>, from start: Int? = nil, quran: [Surah]) -> [Ref] {
        let book = book(quran)
        return turned(keys.compactMap { book.place[$0] }.sorted().map { book.all[$0] }, to: start, quran: quran)
    }

    /// Ayahs in mushaf order as a plan that begins at `start` reads them: from there to An-Nas, then from the first of
    /// them up to where it began. An ayah that is not among them begins at the next one that is.
    static func turned(_ refs: [Ref], to start: Int?, quran: [Surah]) -> [Ref] {
        let book = book(quran)
        guard let start, let first = book.place[start],
              let index = refs.firstIndex(where: { (book.place[$0.key] ?? 0) >= first }), index > 0 else { return refs }
        return Array(refs[index...] + refs[..<index])
    }

    /// Where a plan told to begin on this page of a surah begins: that surah's first ayah on the page.
    static func start(surah: Int, page: Int? = nil, quran: [Surah]) -> Int? {
        all(quran).first { $0.surahID == surah && (page == nil || $0.page == page) }?.key
    }

    static func ref(_ key: Int, quran: [Surah]) -> Ref? {
        let book = book(quran)
        return book.place[key].map { book.all[$0] }
    }

    static func ayahCount(of surah: Int, quran: [Surah]) -> Int { book(quran).counts[surah] ?? 0 }

    static func length(_ refs: some Sequence<Ref>) -> Double { refs.reduce(0) { $0 + $1.length } }
}

// MARK: - A day's portion

struct PlannerPortion: Codable, Equatable {
    /// The day it is for (`QuranPlan.dayKey`).
    var day: String
    /// Its ayahs, as `AyahRuns`.
    var runs: [Int]
    /// The revision cycle that finishing it closed, and the day that cycle began. The cycle's marks are emptied then,
    /// and these ayahs are still done.
    var closed: Int?
    var closedStart: Date?

    var keys: [Int] { AyahRuns.keys(in: runs) }
}

/// A day to come, and what it will ask for if every day before it is kept.
struct PlannerDay: Identifiable, Equatable {
    let date: Date
    let refs: [PlannerBook.Ref]
    var id: Date { date }
}

enum PlannerPortions {
    typealias Ref = PlannerBook.Ref

    /// How many of `left` make a portion of about `share` pages: up to the end of a surah when one is within about a
    /// quarter of it (Abu, 2027-01-01: "make it by surah and page"), else to the foot of a page. It stops inside a page
    /// only in a plan of less than a page a day; `day` is that plan's whole day, where the share is the rest of one.
    static func cut(_ left: some Collection<Ref>, share: Double, day: Double? = nil) -> Int {
        guard share > 0 else { return 0 }
        let inside = (day ?? share) < 1 ? 0.5 : 100
        var sum = 0.0, count = 0, best = (cost: Double.infinity, count: 0)
        var iterator = left.makeIterator(), current = iterator.next()
        while let ref = current {
            let next = iterator.next()
            sum += ref.length
            count += 1
            let stop = next.map { $0.surahID != ref.surahID ? 0 : $0.page != ref.page ? 0.2 : inside } ?? 0
            // A little short of the share is better than as much over it.
            let miss = abs(sum - share) / share * (sum > share ? 1.2 : 1)
            if miss + stop < best.cost - 0.000_001 { best = (miss + stop, count) }
            if sum > share * 2, best.count > 0 { break }
            current = next
        }
        return best.count
    }

    /// The revision's share of a day: what is left over the days left. Never more than two days' worth: after a missed
    /// week the last day of the cycle asked for the whole set, and nobody reads that.
    static func share(of plan: QuranRevisionPlan, left: Double, whole: Double, on date: Date) -> Double {
        let usual = whole / Double(max(plan.cycleDays, 1))
        return min(left / Double(plan.daysLeftInCycle(on: date)), max(usual * 2, 0.05))
    }

    /// The khatm's: the pages a day the reader chose, or what is left over the days to the finish date. That date is a
    /// promise, so nothing caps it; once it has passed, the pace the plan began with goes on.
    static func share(of plan: QuranPlan, left: Double, on date: Date) -> Double {
        guard let end = plan.endDate else { return plan.dailyPages }
        let day = Calendar.current.startOfDay(for: date), last = Calendar.current.startOfDay(for: end)
        guard day <= last else {
            let days = QuranPlannerMath.daysElapsed(since: plan.startDate, to: end) + 1
            return (Double(PlannerBook.pages) - (plan.startPages ?? 0)) / Double(max(days, 1))
        }
        return left / Double(QuranPlannerMath.daysElapsed(since: day, to: last) + 1)
    }

    /// The days from `first` on, each taking its share of what the day before it leaves.
    static func days(_ left: [Ref], from first: Date, limit: Int, share: (Double, Date) -> Double) -> [PlannerDay] {
        var days: [PlannerDay] = [], rest = left[...], date = Calendar.current.startOfDay(for: first)
        var length = PlannerBook.length(rest)
        while !rest.isEmpty, days.count < limit {
            let count = max(cut(rest, share: share(length, date)), 1)
            let taken = Array(rest.prefix(count))
            days.append(PlannerDay(date: date, refs: taken))
            rest = rest.dropFirst(count)
            length -= PlannerBook.length(taken)
            date = Calendar.current.date(byAdding: .day, value: 1, to: date) ?? date.addingTimeInterval(86_400)
        }
        return days
    }

    /// The days of a goal not begun yet, each with its share of what is left.
    static func days(_ left: [Ref], over count: Int) -> [PlannerDay] {
        let today = Date()
        let last = Calendar.current.date(byAdding: .day, value: max(count, 1) - 1, to: Calendar.current.startOfDay(for: today)) ?? today
        return days(left, from: today, limit: .max) { rest, date in
            rest / Double(QuranPlannerMath.daysElapsed(since: date, to: last) + 1)
        }
    }
}

// MARK: - The two plans, asked the same questions

/// Which of the planner's plans: the khatm, or the revision.
enum PlannerKind: String, CaseIterable, Identifiable {
    case khatm, revision

    var id: String { rawValue }

    private var settings: Settings { .shared }

    var isRunning: Bool {
        self == .khatm ? settings.quranPlan.map { $0.completedDate == nil } ?? false : settings.quranRevisionPlan != nil
    }

    func isDone(_ key: Int) -> Bool {
        self == .khatm ? settings.isKhatmAyahComplete(surah: key / 1000, ayah: key % 1000)
            : settings.isRevisionAyahRevised(surah: key / 1000, ayah: key % 1000)
    }

    func mark(_ keys: [Int]) {
        if self == .khatm { settings.markKhatmByHand(keys) } else { settings.markRevisionByHand(keys) }
    }

    /// Takes ayahs back, and answers with what puts them back.
    @MainActor
    func unmark(_ keys: [Int]) -> (() -> Void)? {
        self == .khatm ? settings.unmarkKhatm(Set(keys)) : settings.unmarkRevision(Set(keys))
    }

    var marks: [PlannerMark] { (self == .khatm ? settings.quranPlan?.marks : settings.quranRevisionPlan?.marks) ?? [] }

    /// The ayahs of a tap that would be taken back: some may have been taken back one surah at a time since.
    func standing(of mark: PlannerMark) -> [Int] {
        // The last cycle's are all there: it closed because every ayah was revised.
        if self == .revision, mark.cycle != settings.quranRevisionPlan?.cyclesCompleted { return mark.keys }
        return mark.keys.filter(isDone)
    }

    @MainActor
    func takeBack(_ mark: PlannerMark) {
        switch self {
        case .khatm: settings.takeBackKhatmMark(mark.id)
        case .revision: settings.takeBackRevisionMark(mark.id, quran: QuranData.shared.quran)
        }
    }

    // MARK: What is left, and the days

    /// The ayah the plan begins at; nil for the first of them, which is also every plan saved before 2027.
    var start: Int? { self == .khatm ? settings.quranPlan?.start : settings.quranRevisionPlan?.start }

    /// Every ayah the plan goes through, in mushaf order.
    func set(_ quran: [Surah]) -> [PlannerBook.Ref] {
        self == .khatm ? PlannerBook.all(quran) : settings.quranRevisionPlan.map { QuranRevisionMath.ayahs(in: $0.scope, quran: quran) } ?? []
    }

    private static var leftKept: [PlannerKind: (revision: Int, scope: QuranRevisionPlan.Scope?, start: Int?, refs: [PlannerBook.Ref])] = [:]

    /// The plan's ayahs not read (or revised) yet, in the order it reads them: from its start to the end, then from the
    /// beginning up to its start.
    func left(_ quran: [Surah]) -> [PlannerBook.Ref] {
        let scope = self == .revision ? settings.quranRevisionPlan?.scope : nil, start = start
        if self == .khatm { settings.ensureKhatmCacheLoaded() } else { settings.ensureRevisionCacheLoaded() }
        let revision = self == .khatm ? settings.khatmRevision : settings.revisionProgressRevision
        if let kept = Self.leftKept[self], kept.revision == revision, kept.scope == scope, kept.start == start { return kept.refs }
        let refs = PlannerBook.turned(set(quran).filter { !isDone($0.key) }, to: start, quran: quran)
        if quran.count == 114 { Self.leftKept[self] = (revision, scope, start, refs) }
        return refs
    }

    private func share(left: Double, on date: Date, quran: [Surah]) -> Double {
        switch self {
        case .khatm: return settings.quranPlan.map { PlannerPortions.share(of: $0, left: left, on: date) } ?? 0
        case .revision:
            guard let plan = settings.quranRevisionPlan else { return 0 }
            return PlannerPortions.share(of: plan, left: left, whole: PlannerBook.length(set(quran)), on: date)
        }
    }

    /// Today's portion made anew, keeping what is already done of `old`.
    func freshPortion(_ quran: [Surah], keeping old: PlannerPortion? = nil) -> PlannerPortion {
        let left = left(quran)
        let done = PlannerBook.refs((old?.keys ?? []).filter(isDone), quran: quran)
        let begun = PlannerBook.length(done)
        let share = share(left: PlannerBook.length(left) + begun, on: Date(), quran: quran)
        // What is done already counts towards the day, and a crumb more of it is not asked for.
        let next = done.isEmpty || share - begun > share * 0.15 ? left.prefix(PlannerPortions.cut(left, share: share - begun, day: share)) : []
        return PlannerPortion(day: QuranPlan.dayKey(for: Date()), runs: AyahRuns.runs(of: (done + next).map(\.key)))
    }

    /// Today's portion: the plan's own, or, until the day has been settled, what settling it will make.
    func portion(_ quran: [Surah]) -> PlannerPortion? {
        guard isRunning, quran.count == 114 else { return nil }
        let kept = self == .khatm ? settings.quranPlan?.portion : settings.quranRevisionPlan?.portion
        if let kept, kept.day == QuranPlan.dayKey(for: Date()) { return kept }
        return freshPortion(quran)
    }

    /// The days after today, today's portion taken as done. The revision goes to the end of its cycle, and always says
    /// at least one day more.
    func comingDays(_ quran: [Surah], limit: Int = .max) -> [PlannerDay] {
        guard isRunning, quran.count == 114, let portion = portion(quran) else { return [] }
        // The next cycle asks for a closed one's ayahs again.
        let today = Set(portion.closed == nil ? portion.keys : [])
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        let rest = left(quran).filter { !today.contains($0.key) }
        let days = PlannerPortions.days(rest, from: tomorrow, limit: limit) { share(left: $0, on: $1, quran: quran) }
        guard days.isEmpty, self == .revision, let plan = settings.quranRevisionPlan else { return days }
        let set = PlannerBook.turned(set(quran), to: plan.start, quran: quran), usual = PlannerBook.length(set) / Double(max(plan.cycleDays, 1))
        return PlannerPortions.days(set, from: tomorrow, limit: 1) { _, _ in usual }
    }

    /// What a day asks for when the app is not opened before it: nothing more is marked, so it begins where today does.
    func forecast(on date: Date, quran: [Surah]) -> [PlannerBook.Ref] {
        guard isRunning, quran.count == 114 else { return [] }
        let left = left(quran)
        return Array(left.prefix(PlannerPortions.cut(left, share: share(left: PlannerBook.length(left), on: date, quran: quran))))
    }

    /// Tomorrow's portion, read today.
    @MainActor
    func addTomorrow(_ quran: [Surah]) {
        guard var portion = portion(quran), let next = comingDays(quran, limit: 1).first else { return }
        // A closed cycle's ayahs are done and gone from the marks: the next cycle's portion stands on its own.
        let kept = portion.closed == nil ? portion.keys : []
        portion.runs = AyahRuns.runs(of: kept + next.refs.map(\.key))
        portion.closed = nil
        portion.closedStart = nil
        keep(portion)
    }

    /// Today worked out again, after the plan was changed: what is done of it stays.
    func remakePortion(_ quran: [Surah]) {
        let old = self == .khatm ? settings.quranPlan?.portion : settings.quranRevisionPlan?.portion
        guard isRunning, quran.count == 114, old?.closed == nil else { return }
        keep(freshPortion(quran, keeping: old?.day == QuranPlan.dayKey(for: Date()) ? old : nil))
    }

    /// The first time a day is asked for. Ayahs already marked by hand today are part of it.
    func beginPortion(_ quran: [Surah]) {
        let day = QuranPlan.dayKey(for: Date())
        let marked = marks.filter { $0.day == day }.flatMap(\.keys)
        keep(freshPortion(quran, keeping: PlannerPortion(day: day, runs: AyahRuns.runs(of: marked))))
    }

    private func keep(_ portion: PlannerPortion) {
        switch self {
        case .khatm: settings.quranPlan?.portion = portion
        case .revision: settings.quranRevisionPlan?.portion = portion
        }
    }
}

// MARK: - Today, as the screens show it

/// Today's portion and how much of it is done.
struct PlannerToday {
    let kind: PlannerKind
    let refs: [PlannerBook.Ref]
    let done: Set<Int>
    /// Reading it finished the revision's cycle.
    let closed: Int?

    /// Nil when the plan is not running, or the Quran is not loaded.
    init?(_ kind: PlannerKind, quran: [Surah] = QuranData.shared.quran) {
        guard let portion = kind.portion(quran) else { return nil }
        self.kind = kind
        refs = PlannerBook.refs(portion.keys, from: kind.start, quran: quran)
        closed = portion.closed
        done = Set(portion.closed != nil ? portion.keys : portion.keys.filter(kind.isDone))
    }

    var isDone: Bool { done.count >= refs.count }
    var left: [PlannerBook.Ref] { refs.filter { !done.contains($0.key) } }
    /// By length, so half the reading is half of it.
    var share: Double {
        let all = PlannerBook.length(refs)
        return all > 0 ? min(1, PlannerBook.length(refs.filter { done.contains($0.key) }) / all) : 1
    }

    /// One page of the day: how much of what it asks for there is done.
    struct Page: Identifiable, Equatable {
        let id: Int
        var refs: [PlannerBook.Ref]
        var share: Double
        var isDone: Bool { share >= 0.999 }
    }

    /// The day's pages, in the order they are read.
    var pages: [Page] { Self.pages(refs, done: done) }

    static func pages(_ refs: [PlannerBook.Ref], done: Set<Int> = []) -> [Page] {
        var pages: [Page] = []
        for ref in refs {
            let page = ref.page ?? 0
            if pages.last?.id == page { pages[pages.count - 1].refs.append(ref) } else { pages.append(Page(id: page, refs: [ref], share: 0)) }
        }
        return pages.map { page in
            var page = page
            let all = PlannerBook.length(page.refs)
            page.share = all > 0 ? PlannerBook.length(page.refs.filter { done.contains($0.key) }) / all : 1
            return page
        }
    }
}

/// What a day's list is divided into, each piece with a tick of its own.
enum PlannerGroup: String, CaseIterable, Identifiable {
    case surah = "Surahs", page = "Pages", juz = "Juz"
    var id: String { rawValue }
}

struct PlannerItem: Identifiable, Equatable {
    /// The surah's, the page's or the juz's.
    let number: Int
    let name: String
    /// A surah's name in Arabic.
    let arabic: String?
    /// Its pages, and from which ayah when it is not all there; a page's or a juz's surahs.
    let holds: String
    let refs: [PlannerBook.Ref]

    /// Its first ayah: a surah the plan began inside of can come first and last in one day.
    var id: Int { refs.first?.key ?? number }
    var keys: [Int] { refs.map(\.key) }

    static func items(_ refs: [PlannerBook.Ref], by group: PlannerGroup, quran: [Surah]) -> [PlannerItem] {
        var pieces: [(number: Int, refs: [PlannerBook.Ref])] = []
        for ref in refs {
            let number = group == .surah ? ref.surahID : group == .page ? ref.page ?? 0 : ref.juz
            if pieces.last?.number == number { pieces[pieces.count - 1].refs.append(ref) } else { pieces.append((number, [ref])) }
        }
        return pieces.map { number, refs in
            switch group {
            case .surah:
                let surah = quran.first { $0.id == number }
                let edges = PlannerWords.edges(refs, quran: quran).map { " · " + $0 } ?? ""
                return PlannerItem(number: number, name: surah?.numberedName ?? "", arabic: surah?.nameArabic,
                                   holds: PlannerWords.pagesTitle(refs) + edges, refs: refs)
            case .page:
                return PlannerItem(number: number, name: String(localized: "Page \(number)"), arabic: nil, holds: PlannerWords.names(refs, quran: quran), refs: refs)
            case .juz:
                return PlannerItem(number: number, name: String(localized: "Juz \(number)"), arabic: nil,
                                   holds: PlannerWords.names(refs, quran: quran) + " · " + PlannerWords.wholePages(refs), refs: refs)
            }
        }
    }
}

// MARK: - In words

/// How a day of reading is said, wherever it is said: the planner, the Quran tab, the reminder and the You page.
/// Abu, 2027-01-01: "make it by surah and page takes more precedence than ayahs". The surahs lead, then the pages, and
/// an ayah is named only where a day begins or ends inside a surah (`edges`). Ayahs are never counted here.
enum PlannerWords {
    private static func name(_ ref: PlannerBook.Ref, _ quran: [Surah]) -> String {
        quran.first { $0.id == ref.surahID }?.displayName ?? Surah.displayName(id: ref.surahID, stored: ref.surahName)
    }

    /// "An-Naba and An-Nazi'at", "Al-Baqarah", "At-Takwir to Al-Buruj", "Ya-Sin, Al-Mulk and 3 more".
    static func names(_ refs: [PlannerBook.Ref], quran: [Surah]) -> String {
        var firsts: [PlannerBook.Ref] = []
        for ref in refs where firsts.last?.surahID != ref.surahID { firsts.append(ref) }
        let names = firsts.map { name($0, quran) }
        switch names.count {
        case 0: return ""
        case 1: return names[0]
        case 2: return String(localized: "\(names[0]) and \(names[1])")
        case 3: return String(localized: "\(names[0]), \(names[1]) and \(names[2])")
        default: break
        }
        // One after another, and Al-Fatihah comes after An-Nas in a plan that began in the middle.
        let isInARow = zip(firsts, firsts.dropFirst()).allSatisfy { $1.surahID == $0.surahID % 114 + 1 }
        return isInARow ? String(localized: "\(names[0]) to \(names[names.count - 1])")
            : String(localized: "\(names[0]), \(names[1]) and \(names.count - 2) more")
    }

    /// Where a day begins or ends inside a surah, for the small line under its pages: "From ayah 121", "Up to ayah 141",
    /// "From ayah 121 to ayah 141". Nil when it begins and ends with a surah.
    static func edges(_ refs: [PlannerBook.Ref], quran: [Surah]) -> String? {
        guard let first = refs.first, let last = refs.last else { return nil }
        let begins = first.ayahID > 1, ends = last.ayahID < PlannerBook.ayahCount(of: last.surahID, quran: quran)
        switch (begins, ends) {
        case (false, false): return nil
        case (true, false): return String(localized: "From ayah \(first.ayahID)")
        case (false, true): return String(localized: "Up to ayah \(last.ayahID)")
        case (true, true):
            if first == last { return String(localized: "Ayah \(first.ayahID)") }
            if first.surahID == last.surahID { return String(localized: "From ayah \(first.ayahID) to ayah \(last.ayahID)") }
            func place(_ ref: PlannerBook.Ref) -> String { "\(name(ref, quran)) \(ref.surahID):\(ref.ayahID)".localizedDigits }
            return String(localized: "From \(place(first)) to \(place(last))", comment: "Where a day's reading begins and ends, two places in the Quran")
        }
    }

    /// The pages in the order they are read: one that went past An-Nas says its last pages first.
    private static func stretches(_ refs: [PlannerBook.Ref]) -> [ClosedRange<Int>] {
        var runs: [ClosedRange<Int>] = []
        for page in refs.compactMap(\.page) where !runs.contains(where: { $0.contains(page) }) {
            if let last = runs.last, page == last.upperBound + 1 { runs[runs.count - 1] = last.lowerBound...page } else { runs.append(page...page) }
        }
        return runs
    }

    static func pageCount(_ refs: [PlannerBook.Ref]) -> Int { stretches(refs).reduce(0) { $0 + $1.count } }

    /// "10 pages a day, done on February 26": a pace, and the day it ends. "About" where the days are not whole pages.
    static func pace(_ share: Double, until last: Date? = nil) -> String {
        let whole = share.rounded(), isWhole = abs(share - whole) < 0.05, shown = isWhole || share >= 10 ? whole : (share * 10).rounded() / 10
        let count = shown.formatted(.number.precision(.fractionLength(0...1)))
        let pace = shown == 1 ? String(localized: "\(count) page a day") : String(localized: "\(count) pages a day")
        let words = isWhole ? pace : String(localized: "About \(pace)", comment: "About 3.3 pages a day")
        return last.map { String(localized: "\(words), done on \(date($0))") } ?? words
    }

    /// "February 26", with the year when it is another one.
    static func date(_ date: Date) -> String {
        let isThisYear = Calendar.current.isDate(date, equalTo: Date(), toGranularity: .year)
        return date.formatted(isThisYear ? .dateTime.month(.wide).day() : .dateTime.month(.wide).day().year())
    }

    /// "10 pages".
    static func pageTotal(_ count: Int) -> String {
        count == 1 ? String(localized: "\(count) page") : String(localized: "\(count) pages")
    }

    /// "Pages 65 to 74 · 10 pages", and "Page 604" alone.
    static func line(_ refs: [PlannerBook.Ref]) -> String {
        let count = pageCount(refs)
        return count > 1 ? pagesTitle(refs) + " · " + pageTotal(count) : pagesTitle(refs)
    }

    /// The pages themselves, however far apart the surahs are: "page 582", "pages 582 to 585", "pages 440 to 445 and
    /// 562 to 564" (Abu, 2026-12-31: "I want you to tell me what pages to read too"). Past `most` stretches the rest are
    /// counted, as `names` does.
    static func pages(_ refs: [PlannerBook.Ref], most: Int = 6) -> String { pages(refs, most: most, space: " ", opens: false) }

    /// The same in a line that may wrap: a stretch moves down whole, never "pages 65" over "to 74".
    static func wholePages(_ refs: [PlannerBook.Ref], most: Int = 6) -> String { pages(refs, most: most, space: "\u{00A0}", opens: false) }

    /// The same at the head of its own line: "Pages 65 to 74".
    static func pagesTitle(_ refs: [PlannerBook.Ref], most: Int = 6) -> String { pages(refs, most: most, space: "\u{00A0}", opens: true) }

    private static func pages(_ refs: [PlannerBook.Ref], most: Int, space: String, opens: Bool) -> String {
        let runs = stretches(refs)
        func held(_ words: String) -> String { words.replacingOccurrences(of: " ", with: space) }
        guard let first = runs.first else { return "" }
        guard runs.count > 1 else {
            let (low, high) = (first.lowerBound, first.upperBound)
            guard first.count > 1 else { return held(opens ? String(localized: "Page \(low)") : String(localized: "page \(low)")) }
            return held(opens ? String(localized: "Pages \(low) to \(high)") : String(localized: "pages \(low) to \(high)"))
        }
        let shown = runs.count > most ? most - 1 : runs.count
        var pieces = runs.prefix(shown).map { run in
            run.count == 1 ? "\(run.lowerBound)".localizedDigits
                : held(String(localized: "\(run.lowerBound) to \(run.upperBound)", comment: "Page numbers, first to last"))
        }
        let rest = runs.dropFirst(shown).reduce(0) { $0 + $1.count }
        if rest > 0 { pieces.append(held(String(localized: "\(rest) more", comment: "Pages left out of a list of pages"))) }
        let list = pieces.sentenceList { $0.dropLast().joined(separator: ", ") + " and " + ($0.last ?? "") }
        var line = opens ? String(localized: "Pages \(list)", comment: "A list of page numbers") : String(localized: "pages \(list)", comment: "A list of page numbers")
        // The word stays with the first number.
        if let start = line.range(of: " " + pieces[0]) { line.replaceSubrange(start, with: space + pieces[0]) }
        return line
    }

    /// "Tomorrow", "Thursday", or "Thu, Jan 7" past a week.
    static func day(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return String(localized: "Today") }
        if Calendar.current.isDateInTomorrow(date) { return String(localized: "Tomorrow") }
        let away = QuranPlannerMath.daysElapsed(since: Date(), to: date)
        return away < 7 ? date.formatted(.dateTime.weekday(.wide)) : date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }
}

// MARK: - The khatm in pages

/// How far a khatm has come, in pages: what its pace, its chart and its finish day are measured by.
struct KhatmLength {
    let total: Double
    /// When the plan began.
    let begun: Double
    let completed: Double
    /// The pages read when this many ayahs were, between those two.
    let at: (Int) -> Double

    private static var kept: (revision: Int, start: Int?, sums: [Double])?

    /// Running sums of what is read, in the order it was read: the pages of its first ayah, its first two...
    private static func sums(_ quran: [Surah], from start: Int? = nil) -> [Double] {
        let settings = Settings.shared
        settings.ensureKhatmCacheLoaded()
        if let kept, kept.revision == settings.khatmRevision, kept.start == start { return kept.sums }
        var sums = [0.0]
        for ref in PlannerBook.turned(PlannerBook.all(quran), to: start, quran: quran) where PlannerKind.khatm.isDone(ref.key) {
            sums.append(sums[sums.count - 1] + ref.length)
        }
        if quran.count == 114 { kept = (settings.khatmRevision, start, sums) }
        return sums
    }

    static func now(_ quran: [Surah]) -> Double { sums(quran).last ?? 0 }

    static func of(_ plan: QuranPlan, quran: [Surah]) -> KhatmLength {
        // Ayahs read before the plan began come first, and those stand before its start as a rule.
        let sums = sums(quran, from: plan.startCompleted == 0 ? plan.start : nil), last = sums.count - 1
        func first(_ count: Int) -> Double { sums[min(max(count, 0), last)] }
        // A plan saved before it kept its pages: the first ayahs it held, which is right for a khatm read in order.
        let completed = sums[last], begun = min(plan.startPages ?? first(plan.startCompleted), completed)
        let low = first(plan.startCompleted), span = completed - low
        return KhatmLength(total: Double(PlannerBook.pages), begun: begun, completed: completed) { count in
            span > 0 ? begun + (completed - begun) * min(max((first(count) - low) / span, 0), 1) : completed
        }
    }
}
#endif
