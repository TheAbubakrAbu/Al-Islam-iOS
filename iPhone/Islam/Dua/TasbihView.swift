import SwiftUI

/// Every tasbih count, held OUTSIDE the view tree. TasbihView deliberately does NOT observe this
/// object: only the views that actually render a count (the active card and each row's controls)
/// subscribe, so a count tap - the highest-frequency interaction on the screen - re-renders those
/// small views instead of re-running the whole TasbihView List (which is what happened when the
/// counts lived in TasbihView's own @State/@AppStorage).
@MainActor
final class TasbihCounters: ObservableObject {
    static let shared = TasbihCounters()

    /// Sentinel for "the free counter" rather than a row of `commonDhikrItems`.
    static let freeIndex = -1

    /// Counts for the preset dhikr rows, keyed by row index. Persisted like the free counter: these
    /// used to be session-only "scratch" state, which meant a background jetsam mid-count silently
    /// zeroed a dhikr the user was 80 taps into - the one loss a tally counter must never have.
    ///
    /// Plain stored values, not `@Published`: a tap moves a count, the lifetime total and today's
    /// tally, and three `didSet` publishes plus three `UserDefaults` writes per tap was the
    /// counter's own overhead (Performance Guide, Phase 6 step 7). `mutate` publishes ONCE per tap
    /// and `persist` writes on a short debounce (and at once when the app resigns active).
    private var presetCounts: [Int: Int] { didSet { dirty.insert(.presets) } }

    /// The free count persists (same key the old `@AppStorage("tasbihFreeCount")` used), because it's
    /// meant to be carried across sittings and run up as high as the user likes.
    private var freeCount: Int { didSet { dirty.insert(.free) } }

    // MARK: Lifetime and streak

    /// Every count ever tapped, across every counter. Only ever grows: a minus or a reset corrects a
    /// tally, it does not un-remember the dhikr that was said. Seeded from the live counts the first
    /// time this build runs, so nobody's history starts at zero.
    private(set) var lifetimeCount: Int { didSet { dirty.insert(.lifetime) } }

    /// Counts tapped per day, keyed "yyyy-MM-dd". The keys ARE the days the tasbih was used, which is
    /// what the streak walks; the values give today's count. A day turns over where the app's day does
    /// (`today`): at Fajr, or at midnight for whoever chose that.
    private(set) var countsByDay: [String: Int] { didSet { dirty.insert(.days) } }

    private struct Dirty: OptionSet {
        let rawValue: Int
        static let presets = Dirty(rawValue: 1), free = Dirty(rawValue: 2), lifetime = Dirty(rawValue: 4), days = Dirty(rawValue: 8)
    }
    private var dirty: Dirty = []
    private var persistTask: Task<Void, Never>?
    private var resignObserver: NSObjectProtocol?
    private var storageObserver: StoredContentObserver?

    /// One publish per user action, then a debounced write of whatever changed.
    private func mutate(_ change: () -> Void) {
        objectWillChange.send()
        change()
        schedulePersist()
    }

    private func schedulePersist() {
        #if os(watchOS)
        persist()
        #else
        guard persistTask == nil else { return }
        persistTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard let self, !Task.isCancelled else { return }
            self.persistTask = nil
            self.persist()
        }
        #endif
    }

    /// Writes every dirty key now. Also the resign-active flush, so a jetsam right after a tap
    /// cannot lose it.
    func persist() {
        persistTask?.cancel()
        persistTask = nil
        let defaults = UserDefaults.standard
        if dirty.contains(.presets) {
            let stored = Dictionary(uniqueKeysWithValues: presetCounts.map { (String($0.key), $0.value) })
            defaults.set(stored, forKey: "tasbihPresetCounts")
        }
        if dirty.contains(.free) { defaults.set(freeCount, forKey: "tasbihFreeCount") }
        if dirty.contains(.lifetime) { defaults.set(lifetimeCount, forKey: "tasbihLifetimeCount") }
        if dirty.contains(.days) { defaults.set(countsByDay, forKey: "tasbihCountsByDay") }
        dirty = []
    }

    private init() {
        freeCount = UserDefaults.standard.integer(forKey: "tasbihFreeCount")
        let stored = UserDefaults.standard.dictionary(forKey: "tasbihPresetCounts") as? [String: Int] ?? [:]
        let presets = Dictionary(uniqueKeysWithValues: stored.compactMap { key, value in
            Int(key).map { ($0, value) }
        })
        presetCounts = presets
        let loadedDays = UserDefaults.standard.dictionary(forKey: "tasbihCountsByDay") as? [String: Int] ?? [:]
        let migratedDays = Self.gregorianDayKeys(loadedDays)
        countsByDay = migratedDays ?? loadedDays
        if let saved = UserDefaults.standard.object(forKey: "tasbihLifetimeCount") as? Int {
            lifetimeCount = saved
        } else {
            // First run with a lifetime total: what is on the counters right now is the least the
            // user has ever counted, so history begins there rather than at zero.
            lifetimeCount = UserDefaults.standard.integer(forKey: "tasbihFreeCount") + presets.values.reduce(0, +)
            dirty.insert(.lifetime)
            persist()
        }
        if migratedDays != nil {
            dirty.insert(.days)
            persist()
        }
        ObjectPublishCounter.attach(self, label: "TasbihCounters")
        #if os(iOS)
        resignObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willResignActiveNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { TasbihCounters.shared.persist() }
        }
        #endif
        storageObserver = StoredContentObserver(
            flush: { TasbihCounters.shared.persist() },
            reload: { TasbihCounters.shared.reloadFromStorage() }
        )
    }

    /// The counts on disk changed underneath this object (a restore, an erase): take them. Without
    /// this the next tap added one to the OLD count and wrote that over the new one, and so did
    /// merely backgrounding the app (the resign-active flush above) whenever a key was dirty.
    private func reloadFromStorage() {
        persistTask?.cancel()
        persistTask = nil
        let defaults = UserDefaults.standard
        let stored = defaults.dictionary(forKey: "tasbihPresetCounts") as? [String: Int] ?? [:]
        let presets = Dictionary(uniqueKeysWithValues: stored.compactMap { key, value in
            Int(key).map { ($0, value) }
        })
        objectWillChange.send()
        presetCounts = presets
        freeCount = defaults.integer(forKey: "tasbihFreeCount")
        let loadedDays = defaults.dictionary(forKey: "tasbihCountsByDay") as? [String: Int] ?? [:]
        let migratedDays = Self.gregorianDayKeys(loadedDays)
        countsByDay = migratedDays ?? loadedDays
        streakCache = nil
        // An erase leaves no total at all: what is on the counters is then the history, as on a
        // first run, and that one key IS written.
        let savedLifetime = defaults.object(forKey: "tasbihLifetimeCount") as? Int
        lifetimeCount = savedLifetime ?? (freeCount + presets.values.reduce(0, +))
        // The assignments above marked every key dirty; nothing here differs from the disk.
        dirty = savedLifetime == nil ? [.lifetime] : []
        if migratedDays != nil { dirty.insert(.days) }
        if !dirty.isEmpty { persist() }
    }

    /// Everything currently ON the counters - the free counter plus every preset row. The badges and
    /// the profile read `lifetimeCount` instead, which a reset can no longer take away.
    var totalCount: Int {
        freeCount + presetCounts.values.reduce(0, +)
    }

    /// The calendar the day keys are written in: Gregorian, in the device's time zone (a dhikr said
    /// at 11 pm belongs to the day the user was living in, not to UTC's). It was the device's own
    /// calendar until 2026-10-05, so a phone set to the Hijri calendar wrote "1448-04-23", and
    /// changing the calendar, or restoring the backup on another phone, broke the streak.
    private static let keyCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }()

    static func dayKey(_ date: Date) -> String {
        let parts = keyCalendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// The day a count belongs to now, as the activity log and every daily card have it (`DailyRollover`).
    /// It was the calendar's until 2026-12-28: after midnight Today went back to 0 here, while the Dhikr
    /// ring on Your Progress went on with the evening's count until Fajr.
    static var today: Date { Settings.shared.dailyAnchor() }

    private static func date(fromDayKey key: String) -> Date? {
        let bits = key.split(separator: "-").compactMap { Int($0) }
        guard bits.count == 3 else { return nil }
        return keyCalendar.date(from: DateComponents(year: bits[0], month: bits[1], day: bits[2]))
    }

    /// Keys an older build wrote in a non-Gregorian device calendar, rewritten in Gregorian (counts
    /// on one day summed). They are read in the device's calendar, the one that wrote them; a key
    /// whose year a Gregorian key could have (2015 to 2100) is left as it is. Nil when nothing moves.
    private static func gregorianDayKeys(_ counts: [String: Int]) -> [String: Int]? {
        // The calendars a key may have been written in: the device's current one first (the phone still
        // shows Hijri), then the others, because the case this exists for is a phone that has gone BACK
        // to Gregorian, or a backup restored on one, where the current calendar says nothing about who
        // wrote "1448-04-23" (and the old guard on it skipped the migration outright). A candidate is
        // right when its reading lands on a day the counter could have been used: 2015 to tomorrow.
        let current = Calendar.current
        var candidates: [Calendar] = current.identifier == .gregorian ? [] : [current]
        for identifier in [Calendar.Identifier.islamicUmmAlQura, .islamic, .islamicCivil, .islamicTabular, .hebrew,
                           .persian, .buddhist, .coptic, .ethiopicAmeteMihret, .indian, .japanese, .republicOfChina]
        where identifier != current.identifier {
            var calendar = Calendar(identifier: identifier)
            calendar.timeZone = keyCalendar.timeZone
            candidates.append(calendar)
        }
        let earliest = keyCalendar.date(from: DateComponents(year: 2015, month: 1, day: 1)) ?? .distantPast
        let latest = keyCalendar.date(byAdding: .day, value: 1, to: Date()) ?? .distantFuture
        var out: [String: Int] = [:]
        var moved = false
        for (key, value) in counts {
            let bits = key.split(separator: "-").compactMap { Int($0) }
            // A year a Gregorian key could have is left as it is: nothing says it is anything else.
            guard bits.count == 3, !(2015...2100).contains(bits[0]) else {
                out[key, default: 0] += value
                continue
            }
            let components = DateComponents(year: bits[0], month: bits[1], day: bits[2])
            if let date = candidates.lazy.compactMap({ $0.date(from: components) })
                .first(where: { $0 >= earliest && $0 <= latest }) {
                out[dayKey(date), default: 0] += value
                moved = true
            } else {
                out[key, default: 0] += value
            }
        }
        return moved ? out : nil
    }

    // MARK: With the watch's

    /// The dhikr the paired watch counted, by day, as the activity log keeps it: apart from this device's own, so a
    /// resend replaces and nothing is counted twice. Until 2027-01-01 only "today" had it in, and the total, the
    /// streaks and the days with dhikr were the phone's alone.
    private var watchCounts: (revision: Int, days: [String: Int], total: Int) {
        let log = ActivityLog.shared
        if let kept = watchCache, kept.revision == log.watchRevision { return kept }
        let days = log.watchCounts(.dhikr), fresh = (log.watchRevision, days, days.values.reduce(0, +))
        watchCache = fresh
        return fresh
    }
    private var watchCache: (revision: Int, days: [String: Int], total: Int)?

    /// Every dhikr counted, on this device and on the paired watch.
    var everCounted: Int { lifetimeCount + watchCounts.total }

    /// Every day's count, the watch's added in.
    var everyDay: [String: Int] { countsByDay.merging(watchCounts.days, uniquingKeysWith: +) }

    /// Counts tapped today, on either.
    var todayCount: Int {
        let today = Self.dayKey(Self.today)
        return (countsByDay[today] ?? 0) + (watchCounts.days[today] ?? 0)
    }

    /// Days on which the tasbih was used at all.
    var activeDayCount: Int { streaks().days }

    /// `currentStreak` and `bestStreak` walk the day keys with Calendar arithmetic (~1,000 calls for
    /// a year of use); the stats strip read both on every tap. Cached per (today, number of day
    /// keys, the watch's own days): a tap on a day already counted changes none, a first tap on a new day does.
    private var streakCache: (day: String, dayCount: Int, watch: Int, found: Streaks)?
    typealias Streaks = (current: Int, best: Int, days: Int)

    private func streaks() -> Streaks {
        let today = Self.dayKey(Self.today), watch = watchCounts
        if let cached = streakCache, cached.day == today, cached.dayCount == countsByDay.count, cached.watch == watch.revision {
            return cached.found
        }
        let found = Self.streaks(of: Set(countsByDay.keys).union(watch.days.keys), today: Self.today)
        streakCache = (today, countsByDay.count, watch.revision, found)
        return found
    }

    /// The run of days that is on, the longest there was, and how many there are.
    static func streaks(of days: Set<String>, today: Date) -> Streaks {
        let current = currentStreak(of: days, today: today)
        return (current, bestStreak(of: days, current: current), days.count)
    }

    /// Consecutive days of use ending today - or ending yesterday, so a streak is not shown as broken
    /// before the user has had today's chance to keep it.
    var currentStreak: Int { streaks().current }

    /// The longest run of consecutive days ever.
    var bestStreak: Int { streaks().best }

    private static func currentStreak(of days: Set<String>, today: Date) -> Int {
        let calendar = keyCalendar
        var day = calendar.startOfDay(for: today)
        if !days.contains(dayKey(day)) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day),
                  days.contains(dayKey(yesterday)) else { return 0 }
            day = yesterday
        }
        var streak = 0
        while days.contains(dayKey(day)) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }

    private static func bestStreak(of keys: Set<String>, current: Int) -> Int {
        let calendar = keyCalendar
        let days = keys.compactMap(date(fromDayKey:)).map { calendar.startOfDay(for: $0) }.sorted()
        var best = 0, run = 0
        var previous: Date?
        for day in days {
            if let previous, let next = calendar.date(byAdding: .day, value: 1, to: previous), calendar.isDate(next, inSameDayAs: day) {
                run += 1
            } else {
                run = 1
            }
            best = max(best, run)
            previous = day
        }
        return max(best, current)
    }

    /// A count of the phrase at `index` went UP by `amount`: remember it for life and for today.
    private func record(increment amount: Int, of index: Int) {
        guard amount > 0 else { return }
        UsageLog.count(.dhikr(phrase: index), by: amount)
        lifetimeCount += amount
        countsByDay[Self.dayKey(Self.today), default: 0] += amount
        ActivityLog.shared.record(.dhikr, count: amount)
    }

    func binding(for index: Int) -> Binding<Int> {
        if index == Self.freeIndex {
            return Binding(
                get: { self.freeCount },
                set: { newValue in
                    let clamped = max(0, newValue)
                    guard clamped != self.freeCount else { return }
                    self.mutate {
                        self.record(increment: clamped - self.freeCount, of: Self.freeIndex)
                        self.freeCount = clamped
                    }
                }
            )
        }
        return Binding(
            get: { self.presetCounts[index, default: 0] },
            set: { newValue in
                let current = self.presetCounts[index, default: 0]
                guard newValue != current else { return }
                self.mutate {
                    self.record(increment: newValue - current, of: index)
                    self.presetCounts[index] = newValue
                }
            }
        )
    }
}

/// Today, the streak, the best streak and the lifetime total, in one glass strip at the top of the
/// tasbih screen. Its own view so it alone observes `TasbihCounters` - the rest of the screen still
/// skips every count tap.
struct TasbihStatsStrip: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var counts = TasbihCounters.shared
    #if os(iOS)
    /// Today and the streak are read against the clock: this redraws a strip left open as the day turns.
    @ObservedObject private var day = DailyTurn.shared
    /// The watch's counts are in these numbers and arrive through the log.
    @ObservedObject private var log = ActivityLog.shared
    #endif

    var body: some View {
        #if os(iOS)
        content
        #else
        // The watch has no `DailyTurn`: drawn now, and again at the moment the day turns. A schedule's last time
        // never draws (measured 2026-12-28), so one that never comes stands after it.
        TimelineView(.explicit([.distantPast, Settings.shared.nextDailyRollover(), .distantFuture])) { _ in content }
        #endif
    }

    @ViewBuilder
    private var content: some View {
        #if os(iOS)
        // The four are equals: they shrink together, then go two by two, rather than each shrinking
        // on its own (Abu, 2026-12-10: "it's chopped").
        ShrinkTogether {
            SummaryTileGrid(columns: 4, spacing: 8) { stats }
        } fallback: {
            SummaryTileGrid(columns: 2, spacing: 8) { stats }
        }
        .padding(.vertical, 2)
        #else
        // Two by two, each on one line: four across cut "Day streak" to "Day str...".
        SummaryTileGrid(columns: 2, spacing: 4) { stats }
            .watchBareRow()
        #endif
    }

    @ViewBuilder
    private var stats: some View {
        let streak = counts.currentStreak
        stat(value: counts.todayCount, label: String(localized: "Today"), systemImage: "sun.max.fill")
        stat(value: streak, label: streak == 1 ? String(localized: "Day streak") : String(localized: "Day streak"), systemImage: "flame.fill", emphasized: streak > 0)
        stat(value: counts.bestStreak, label: String(localized: "Best"), systemImage: "trophy.fill")
        stat(value: counts.everCounted, label: String(localized: "Lifetime"), systemImage: "infinity")
    }

    #if os(watchOS)
    private func stat(value: Int, label: String, systemImage: String, emphasized: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(emphasized ? Color.orange : settings.accentColor.color)
                Text(value.formatted(.number.notation(.compactName)))
                    .font(.caption.weight(.bold).monospacedDigit())
                    .numericContentTransition()
                    .animation(.easeOut(duration: 0.2), value: value)
            }
            Text(label)
                .font(.footnote)
                .foregroundColor(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(.vertical, 5)
        .padding(.horizontal, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(settings.accentColor.color.opacity(0.12)))
        .accessibilityElement(children: .combine)
    }
    #else
    private func stat(value: Int, label: String, systemImage: String, emphasized: Bool = false) -> some View {
        VStack(spacing: 3) {
            // Each symbol in the height of the tallest, so the figures under them share one line: the
            // infinity sign is half the others' height, and its tile sat higher than its neighbours.
            ZStack {
                Image(systemName: "flame.fill").hidden()
                Image(systemName: systemImage)
                    .foregroundStyle(emphasized ? Color.orange : settings.accentColor.color)
            }
            .font(.caption)

            Text(value.formatted(.number.notation(.compactName)))
                .font(.headline.weight(.bold).monospacedDigit())
                .foregroundColor(.primary)
                // The strip shrinks as a group (`body`).
                .lineLimit(1)
                .numericContentTransition()
                .animation(.easeOut(duration: 0.2), value: value)

            Text(label)
                .font(.caption2)
                // The system secondary read 4.2:1 on this glass (see `secondaryOnGlass`).
                .foregroundColor(.secondaryOnGlass)
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
        // Every tile of a grid row its row's height, the contents from the top.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, 8)
        .contentSurface(rectangle: true, interactive: false)
    }
    #endif
}

struct TasbihView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Only for "Show Tasbih Stats" (Islam Settings, Libraries). The slice publishes on a settings
    /// change, never on a count, so the counter's taps still re-render nothing here.
    @ObservedObject private var islamSettings = IslamSettings.shared
    #if os(iOS)
    /// Whether the counter is the slim bar. Held, not observed: only the card reads it (`BarShrink`).
    @State private var cardSize = TasbihCardSize()
    #endif
    @State private var selectedDhikrIndex: Int = TasbihCounters.freeIndex

    @AppStorage("tasbihFreeLabel") private var freeLabel = ""
    /// How many counts complete one turn of the ring. Purely cosmetic; the count itself never wraps.
    @AppStorage("tasbihFreeCycle") private var freeCycle = 33

    private static let cycleChoices = [33, 99, 100, 500, 1000]

    /// Computed, not stored: a stored `let` would force `commonDhikrItems` (and its per-item
    /// diacritic-folded search blobs) to initialize the moment the STRUCT was built - and on watchOS
    /// the Islam tab builds this struct eagerly for its NavigationLink on every body pass.
    private var tasbihData: [CommonDhikr] { commonDhikrItems }

    private var isFreeDhikrSelected: Bool { selectedDhikrIndex == TasbihCounters.freeIndex }

    #if os(watchOS)
    private static let counterID = "tasbih-counter"

    /// The watch's page opens ON the counter, a screen of its own: raise the wrist, tap, count. The
    /// dhikr to count are under it, then the free counter's own name and ring, then the totals. Until
    /// 2026-12-15 the counter was the last row, under all twenty-six of them.
    var body: some View {
        ScrollViewReader { proxy in
            List {
                Section {
                    WatchTasbihCounter(
                        selectedDhikr: tasbihData.indices.contains(selectedDhikrIndex) ? tasbihData[selectedDhikrIndex] : nil,
                        counterIndex: selectedDhikrIndex,
                        freeLabel: freeLabel,
                        freeCycle: freeCycle
                    )
                    .watchBareRow()
                    .id(Self.counterID)
                }

                Section(header: ResourceSectionHeader(String(localized: "DHIKR"), count: tasbihData.count,
                                                      icon: "circles.hexagonpath")) {
                    ForEach(tasbihData.indices, id: \.self) { index in
                        WatchTasbihRow(arabic: tasbihData[index].arabicText, title: tasbihData[index].transliteration,
                                       counterIndex: index, isSelected: selectedDhikrIndex == index) {
                            select(index, proxy: proxy)
                        }
                    }
                }

                Section(header: ResourceSectionHeader(String(localized: "OTHER DHIKR"), icon: "plus.circle")) {
                    WatchTasbihRow(arabic: nil, title: freeLabel.isEmpty ? String(localized: "Other Dhikr") : freeLabel,
                                   counterIndex: TasbihCounters.freeIndex, isSelected: isFreeDhikrSelected) {
                        select(TasbihCounters.freeIndex, proxy: proxy)
                    }

                    if isFreeDhikrSelected {
                        TextField("Other dhikr", text: $freeLabel)
                            .font(.caption2)
                        cyclePicker
                    }
                }

                if islamSettings.showTasbihStats {
                    Section(header: ResourceSectionHeader(String(localized: "YOUR DHIKR"), icon: "chart.bar", accentTitle: true)) {
                        TasbihStatsStrip()
                    }
                }
            }
            .applyConditionalListStyle()
        }
        .islamPageBar(resource: "tasbihCounter")
        .navigationTitle("TasbeeH Counter")
    }

    /// Takes the dhikr to the counter and brings the counter back on screen.
    private func select(_ index: Int, proxy: ScrollViewProxy) {
        settings.hapticFeedback()
        selectedDhikrIndex = index
        // The row's own update first: scrolling in the same pass as a row swap can land on the old rows.
        DispatchQueue.main.async {
            withAnimation { proxy.scrollTo(Self.counterID, anchor: .top) }
        }
    }
    #else
    var body: some View {
        List {
            Group {
                ResourceHeroSection(ResourceHero(
                    eyebrow: String(localized: "COUNT YOUR DHIKR"),
                    systemImage: "circles.hexagonpath.fill",
                    headline: String(localized: "O you who have believed, remember Allah with much remembrance."),
                    source: String(localized: "Quran 33:41"),
                    message: String(localized: "Choose a remembrance below and count each one you say on the card at the bottom of the screen, or name any other dhikr of your own. Your lifetime total and your day streak are kept for you.")
                ) {
                    TasbihBeadsArt()
                }.folding(.message))
                // A reader can hide the numbers here and keep them in Your Progress.
                if islamSettings.showTasbihStats {
                    statsSection
                    InPicturesSection(warm: { await TasbihPicturesView.warm() }) {
                        NavigationLink(destination: LazyDestination { TasbihPicturesView() }) {
                            PictureDoorLabel(title: String(localized: "Your Dhikr in Pictures"),
                                             caption: String(localized: "Your string of beads, your year day by day, and what you say most")) { NecklacePlate() }
                        }
                    }
                }
                freeDhikrSection
                dhikrSelectionSection

                // A counter counts; this says what is being counted and why (Abu, 2026-09-19).
                AlsoInTheAppSection(doors: [.article("AllahPillarView"), .article("TawhidView"), .article("MakeDuaView")])
            }
            .themedListRowBackground()
        }
        // A plain adaptive inset (safeAreaBar on iOS 26): just the card, no wrapping stack and no solid
        // backdrop, so it floats like every other bottom bar. It covers a third of the page, so it is a slim
        // bar once the list is scrolled (`TasbihCardSize`).
        // Applied BEFORE the bottom bar below it: bottom safe-area insets stack outward, so the inset
        // added first sits nearest the content and later ones go underneath it. With the bar first, the
        // Now Playing player landed UNDER it (Abu, 2026-10-07). The Quran tab's order is the same.
        .applyConditionalListStyle()
        .slimsTasbihCard(cardSize)
        // `groundsBar: false`: the counter is a third of the screen, and the hard scroll-edge ground the
        // other bottom bars take (2026-11-22) would close the list at the card's top edge. Here the
        // card keeps floating over the list, as the line above says.
        .adaptiveSafeArea(edge: .bottom, groundsBar: false) {
            activeTasbihCard
                // A counter, not a bar: across a whole iPad column its ring stood in a field of glass.
                .frame(maxWidth: 520)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
        }
        .compactListSectionSpacing()
        .islamPageBar(resource: "tasbihCounter")
        .navigationTitle("TasbeeH Counter")
        #if DEBUG
        // `-tasbihTaps N`: N counts on the free counter, one every 100 ms, so the publish counter
        // (`-renderCounter`) can show one TasbihCounters publish per tap and the debounced persist.
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            guard let index = arguments.firstIndex(of: "-tasbihTaps"), arguments.indices.contains(index + 1),
                  let taps = Int(arguments[index + 1]) else { return }
            let binding = TasbihCounters.shared.binding(for: TasbihCounters.freeIndex)
            for tap in 0..<taps {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1 + Double(tap) * 0.1) { binding.wrappedValue += 1 }
            }
        }
        #endif
    }

    /// Today's count, the day streak, the best streak and the lifetime total. Every count on this screen
    /// feeds them; a reset or a minus corrects a tally without touching them.
    private var statsSection: some View {
        Section(header: ResourceSectionHeader(String(localized: "YOUR DHIKR"), icon: "chart.bar", accentTitle: true), footer: Text("Count on any day to keep the streak. Resets and corrections never lower the lifetime total.")) {
            TasbihStatsStrip()
                .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
        }
    }

    /// A counter with no dhikr attached: name it whatever you're reciting, or nothing at all, and count.
    private var freeDhikrSection: some View {
        Section(header: ResourceSectionHeader(String(localized: "OTHER DHIKR"), icon: "plus.circle"), footer: Text("For any other authentic dhikr you are reciting. The count is kept between visits and has no limit.")) {
            ZStack {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        TextField("Other dhikr", text: $freeLabel)
                            .font(.headline)
                            .foregroundColor(settings.accentColor.color)
                            .textInputAutocapitalization(.words)
                            .submitLabel(.done)

                        cyclePicker
                    }

                    Spacer()

                    TasbihCounterControls(counterIndex: TasbihCounters.freeIndex)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture {
                guard !isFreeDhikrSelected else { return }
                select(TasbihCounters.freeIndex)
            }
            // The dhikr being counted fills its whole row (see `rowWash`).
            .rowWash(isFreeDhikrSelected ? settings.accentColor.color.opacity(0.15) : nil)
        }
    }
    #endif

    /// The ring is the only thing a cycle length changes - a full turn every N counts, as a visual marker.
    /// watchOS has no `Menu`, so there the label advances through the choices on tap.
    @ViewBuilder
    private var cyclePicker: some View {
        #if os(iOS)
        Menu {
            ForEach(Self.cycleChoices, id: \.self) { choice in
                Button {
                    settings.hapticFeedback()
                    freeCycle = choice
                } label: {
                    if choice == freeCycle {
                        Label("Ring every \(choice)", systemImage: "checkmark")
                    } else {
                        Text("Ring every \(choice)")
                    }
                }
            }
        } label: {
            cycleLabel
        }
        #else
        Button {
            settings.hapticFeedback()
            let next = Self.cycleChoices.firstIndex(of: freeCycle).map { ($0 + 1) % Self.cycleChoices.count } ?? 0
            freeCycle = Self.cycleChoices[next]
        } label: {
            cycleLabel
        }
        .buttonStyle(.plain)
        #endif
    }

    private var cycleLabel: some View {
        Text("Ring every \(freeCycle)")
            .font(WatchMetric.pick(Font.subheadline, watch: Font.caption2))
            .foregroundColor(.secondary)
    }

    #if os(iOS)
    private var dhikrSelectionSection: some View {
        Section(header: ResourceSectionHeader(String(localized: "DHIKR & REMEMBRANCES"), count: tasbihData.count,
                                              icon: "circles.hexagonpath")) {
            ForEach(tasbihData.indices, id: \.self) { index in
                tasbihSelectionButton(for: index)
            }
        }
    }

    private func tasbihSelectionButton(for index: Int) -> some View {
        ZStack {
            TasbihRow(tasbih: tasbihData[index], counterIndex: index)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture {
            if index != selectedDhikrIndex {
                select(index)
            }
        }
        // The dhikr being counted fills its whole row (see `rowWash`).
        .rowWash(selectedDhikrIndex == index ? settings.accentColor.color.opacity(0.15) : nil)
    }

    /// The dhikr to count, on the whole card again: choosing one is about to count it.
    private func select(_ index: Int) {
        settings.hapticFeedback()
        withAnimation {
            selectedDhikrIndex = index
            cardSize.isSlim = false
        }
    }

    /// Thin constructor only - the card itself is a standalone View (see `ActiveTasbihCard`) because its
    /// input (the live count) changes on every tap, far more often than anything else on this screen.
    private var activeTasbihCard: ActiveTasbihCard {
        // `selectedDhikrIndex` is the free-count sentinel or a real row; never an out-of-range index.
        ActiveTasbihCard(
            selectedDhikr: tasbihData.indices.contains(selectedDhikrIndex) ? tasbihData[selectedDhikrIndex] : nil,
            counterIndex: selectedDhikrIndex,
            freeLabel: freeLabel,
            freeCycle: freeCycle,
            size: cardSize
        )
    }
    #endif
}

#if os(iOS)
/// Whether the counter at the foot of the page is the whole card or a slim bar. A model of its own that only
/// the card observes: as `@State` of the page it ran the whole list again in the middle of a scroll.
final class TasbihCardSize: ObservableObject {
    @Published var isSlim = false
}

private extension View {
    /// Slim once the list is scrolled down, whole again at the top. NOT whole again on every scroll up:
    /// the card's height is the list's bottom inset, so at the foot of the page a change of size moves the
    /// list by itself, and reading that as a scroll would send it back and forth.
    @ViewBuilder
    func slimsTasbihCard(_ size: TasbihCardSize) -> some View {
        if #available(iOS 18.0, *) {
            onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { old, new in
                let slim: Bool
                if new <= 24 { slim = false } else if new > 60, new - old > 2 { slim = true } else { return }
                // Never in `withAnimation`: see `ActiveTasbihCard.sizeChange`.
                if slim != size.isSlim { size.isSlim = slim }
            }
        } else {
            self
        }
    }
}
#endif

#if os(watchOS)
/// The counter on the wrist: the dhikr over a ring that fills as it is counted, the whole middle of the
/// screen the button. Double Tap counts too (watchOS 11), so the other hand can stay where it is. Minus
/// and reset sit in the corners under it, small, for correcting. A full turn gives a stronger tap, so a
/// hundred can be said without looking. Its own view so it alone (with each row's figure) observes
/// `TasbihCounters`.
private struct WatchTasbihCounter: View {
    private let settings = Settings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var counts = TasbihCounters.shared

    let selectedDhikr: CommonDhikr?
    let counterIndex: Int
    let freeLabel: String
    let freeCycle: Int

    /// A little under half the face, so the dhikr, the ring and its corners are one screen on every size.
    private static let ringSize = max(82, min(118, WKInterfaceDevice.current().screenBounds.height * 0.46))

    var body: some View {
        let counter = counts.binding(for: counterIndex)
        let count = counter.wrappedValue
        let cycle = max(selectedDhikr == nil ? freeCycle : 33, 1)
        let laps = count / cycle

        VStack(spacing: 3) {
            Text.islamArabic(selectedDhikr?.arabicText ?? (freeLabel.isEmpty ? String(localized: "Other Dhikr") : freeLabel),
                             highlightAllah: settings.highlightAllahNamesIslam)
                .font(selectedDhikr != nil && settings.islamUsesCustomArabicFace
                      ? Font.arabic(settings.nonQuranArabicFontName, size: 18, relativeTo: .caption)
                      : .caption.weight(.semibold))
                .arabicFontDesign(custom: selectedDhikr != nil && settings.islamUsesCustomArabicFace)
                .foregroundColor(selectedDhikr != nil ? .primary : settings.accentColor.color)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.6)

            Button {
                counter.wrappedValue += 1
                if (count + 1) % cycle == 0, settings.hapticOn {
                    WKInterfaceDevice.current().play(.success)
                } else {
                    settings.hapticFeedback()
                }
            } label: {
                ZStack {
                    ProgressCircleView(progress: count, cycle: cycle, lineWidth: 8)
                        .padding(4)

                    VStack(spacing: -2) {
                        Text("\(count)")
                            .font(.system(size: 32, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                            .numericContentTransition()
                            .animation(.easeOut(duration: 0.18), value: count)

                        Text("\(count % cycle) / \(cycle)")
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(.secondary)

                        if laps > 0 {
                            Text(laps == 1 ? String(localized: "1 round") : String(localized: "\(laps) rounds"))
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(settings.accentColor.color)
                                .padding(.top, 2)
                        }
                    }
                    .padding(.horizontal, 14)
                }
                .frame(width: Self.ringSize, height: Self.ringSize)
                // The corners' two buttons keep the ring's sides; the rest of the width counts.
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(WatchCounterPressStyle())
            .modifier(CountsOnDoubleTap())
            .accessibilityLabel(selectedDhikr?.transliteration ?? (freeLabel.isEmpty ? String(localized: "Other Dhikr") : freeLabel))
            .accessibilityValue("\(count)")
            .accessibilityHint("Tap anywhere to count")
            .overlay(alignment: .bottomLeading) {
                corner("minus", disabled: count == 0) { counter.wrappedValue = max(0, count - 1) }
                    .accessibilityLabel("Undo")
            }
            .overlay(alignment: .bottomTrailing) {
                corner("arrow.counterclockwise", disabled: count == 0) { counter.wrappedValue = 0 }
                    .accessibilityLabel("Reset count")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func corner(_ systemImage: String, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            settings.hapticFeedback()
            withAnimation(.easeOut(duration: 0.15)) { action() }
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(settings.accentColor.color)
                .frame(width: 32, height: 32)
                .background(Circle().fill(settings.accentColor.color.opacity(0.18)))
                .opacity(disabled ? 0.4 : 1)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }
}

/// The ring gives a little under the finger. The plain style dims the whole counter on every tap.
private struct WatchCounterPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Double Tap presses the counter (Series 9 and later on watchOS 11; nothing anywhere else).
private struct CountsOnDoubleTap: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(watchOS 11.0, *) {
            content.handGestureShortcut(.primaryAction)
        } else {
            content
        }
    }
}

/// One dhikr to count: its Arabic over its reading, and its tally once it has one. A tap takes it to the
/// counter. The plus and minus of the phone's row are the counter's here.
private struct WatchTasbihRow: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var counts = TasbihCounters.shared

    /// Nil for the free counter, whose name is the reader's own.
    let arabic: String?
    let title: String
    let counterIndex: Int
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        let count = counts.binding(for: counterIndex).wrappedValue
        Button(action: action) {
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 0) {
                    if let arabic {
                        Text.islamArabic(arabic, highlightAllah: settings.highlightAllahNamesIslam)
                            .font(settings.islamUsesCustomArabicFace
                                  ? Font.arabic(settings.nonQuranArabicFontName, size: 17, relativeTo: .caption)
                                  : .caption)
                            .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                            .foregroundColor(.primary)
                            // The whole of it, on the right edge, as the Dhikr page writes it.
                            .multilineTextAlignment(.trailing)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    Text(title)
                        .font(arabic == nil ? .caption2 : .footnote)
                        .foregroundColor(arabic == nil ? .primary : .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .leftToRightContent()
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if count > 0 {
                    Text("\(count)")
                        .font(.footnote.weight(.bold))
                        .monospacedDigit()
                        .foregroundColor(settings.accentColor.color)
                }
            }
            .contentShape(Rectangle())
        }
        .listRowBackground(
            isSelected
                ? RoundedRectangle(cornerRadius: 18, style: .continuous).fill(settings.accentColor.color.opacity(0.28))
                : nil
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
#endif

/// The active-counter card, extracted into its own View as a real invalidation boundary: it is (with
/// the row controls) the only view observing `TasbihCounters`, so each count tap re-renders just this
/// card - TasbihView itself no longer owns the count and its List is skipped entirely.
struct ActiveTasbihCard: View {
    private let settings = Settings.shared
    @Environment(\.layoutDirection) private var layoutDirection
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var counts = TasbihCounters.shared

    /// nil means the free counter is active.
    let selectedDhikr: CommonDhikr?
    let counterIndex: Int
    let freeLabel: String
    let freeCycle: Int
    #if os(iOS)
    @ObservedObject var size: TasbihCardSize
    #endif

    private var usesCustomArabicFace: Bool { settings.islamUsesCustomArabicFace }

    #if os(iOS)
    /// The card's own animation, on the card alone. A change made in `withAnimation` animates the list's bottom
    /// inset too, and until that ends a List draws nothing below the card's top edge: the counter shrank and
    /// opened in front of a black box as wide as the screen (Abu, 2026-12-30; Design Grammar section 24).
    private static let sizeChange = Animation.spring(response: 0.35, dampingFraction: 0.85)
    /// The old size is gone before the new one is read, so the dhikr is never drawn twice, one over the other.
    private static let sizeSwap = AnyTransition.asymmetric(
        insertion: .opacity.animation(.easeOut(duration: 0.2).delay(0.1)),
        removal: .opacity.animation(.easeOut(duration: 0.1))
    )
    #endif

    var body: some View {
        let counterBinding = counts.binding(for: counterIndex)
        let cycle = selectedDhikr == nil ? freeCycle : 33
        let count = counterBinding.wrappedValue
        // Which turn of the ring you're on, and how far round it. The count itself never wraps.
        let laps = cycle > 0 ? count / max(cycle, 1) : 0
        let withinLap = cycle > 0 ? count % max(cycle, 1) : count

        #if os(iOS)
        return ZStack {
            if size.isSlim {
                slimBar(counterBinding, cycle: cycle, withinLap: withinLap)
                    .transition(Self.sizeSwap)
            } else {
                wholeCard(counterBinding, cycle: cycle, laps: laps, withinLap: withinLap)
                    .transition(Self.sizeSwap)
            }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        // The size that is leaving stays inside the card's edge while the card closes over it.
        .clipShape(RoundedRectangle(cornerRadius: GlassCorner.rectangle, style: .continuous))
        // It floats in a safe-area inset, so the glass IS its only background.
        .conditionalGlassEffect(rectangle: true, useColor: 0.12)
        .animation(Self.sizeChange, value: size.isSlim)
        // The whole card is still the counter - the buttons are for correcting, not for the counting itself.
        .onTapGesture {
            settings.hapticFeedback()
            // No per-tap transaction: the ring animates via its own scoped .animation(value:), and a
            // withAnimation per tap queued overlapping transactions under rapid dhikr tapping.
            counterBinding.wrappedValue += 1
            noteCountForReview(count + 1, cycle: cycle)
        }
        #else
        return wholeCard(counterBinding, cycle: cycle, laps: laps, withinLap: withinLap)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .onTapGesture {
                settings.hapticFeedback()
                counterBinding.wrappedValue += 1
            }
        #endif
    }

    /// The dhikr's own words, on the whole card and on the slim bar.
    private func name(size: CGFloat) -> some View {
        // The Islam tab's Arabic face, like every other screen that shows this same dhikr text - the
        // one `IslamArabicFontPicker` setting, not the Quran's own font. Only the Arabic gets it: a
        // free-count LABEL the user typed is their own text, not Arabic, so it stays in the UI face.
        // `usesCustomArabicFace` is false when the reader picked the Basic font, in which case the
        // rounded system face is correct and the design opt-out must not fire.
        Text.islamArabic(selectedDhikr?.arabicText ?? (freeLabel.isEmpty ? String(localized: "Other Dhikr") : freeLabel),
                         highlightAllah: settings.highlightAllahNamesIslam)
            .font(
                selectedDhikr != nil && usesCustomArabicFace
                    ? Font.arabic(settings.nonQuranArabicFontName, size: settings.islamArabicSize(size), relativeTo: .title3)
                    : Font.arabicStyle(size < 24 ? .headline : .title3, scale: selectedDhikr != nil ? settings.islamArabicScale : 1, weight: .bold)
            )
            .arabicFontDesign(custom: selectedDhikr != nil && usesCustomArabicFace)
            // A dhikr in ink, as on its row; the accent is for the free counter's own name.
            .foregroundColor(selectedDhikr != nil ? .primary : settings.accentColor.color)
    }

    #if os(iOS)
    /// The counter while the list is being read: the ring, what is being said, and Count. A tap anywhere on it
    /// counts, as on the whole card, and the chevron brings that back.
    private func slimBar(_ counter: Binding<Int>, cycle: Int, withinLap: Int) -> some View {
        let count = counter.wrappedValue
        return HStack(spacing: 12) {
            ProgressCircleView(progress: count, cycle: cycle, lineWidth: 4)
                .overlay {
                    Text("\(count)")
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)
                        .padding(7)
                }
                .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 1) {
                name(size: 19)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("\(withinLap) / \(cycle)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            counterButton(systemImage: "chevron.up") {
                size.isSlim = false
            }
            .accessibilityLabel(Text("Show More"))

            counterButton(systemImage: "plus", prominent: true) {
                counter.wrappedValue += 1
                noteCountForReview(count + 1, cycle: cycle)
            }
            .accessibilityLabel(Text("Count"))
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 14)
    }
    #endif

    private func wholeCard(_ counterBinding: Binding<Int>, cycle: Int, laps: Int, withinLap: Int) -> some View {
        let count = counterBinding.wrappedValue
        return VStack(spacing: 12) {
            // The dhikr sits ABOVE the ring rather than crammed inside it - the Arabic needed room, and the
            // count is what belongs at the centre of a counter.
            VStack(spacing: 2) {
                name(size: 26)
                    // Trailing, not centered: a wrapped Arabic line must rag on the left like Arabic
                    // prose (a single line still sits visually centered - the text hugs its own width).
                    // Right to left, that edge is the leading one.
                    .multilineTextAlignment(layoutDirection == .rightToLeft ? .leading : .trailing)
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)

                Text(selectedDhikr?.transliteration ?? String(localized: "Tap anywhere to count"))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    // A long transliteration takes a second line before it shrinks, and then only a little.
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)
            }

            ZStack {
                Group {
                    #if os(iOS)
                    if BeadRing.suits(cycle) {
                        BeadRing(count: count, cycle: cycle, color: settings.accentColor.color)
                            .frame(width: 128, height: 128)
                    } else {
                        ProgressCircleView(progress: count, cycle: cycle, lineWidth: 10)
                            .scaledToFit()
                            .frame(maxWidth: 116, maxHeight: 116)
                    }
                    #else
                    ProgressCircleView(progress: count, cycle: cycle, lineWidth: 10)
                        .scaledToFit()
                        .frame(maxWidth: 116, maxHeight: 116)
                    #endif
                }

                VStack(spacing: 0) {
                    Text("\(count)")
                        .font(.system(size: 30, weight: .semibold))
                        .monospacedDigit()
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(maxWidth: 88)
                        .numericContentTransition()
                        .animation(.easeOut(duration: 0.18), value: count)

                    // Position within the current turn, so a long session still tells you where you are.
                    Text("\(withinLap) / \(cycle)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)

                    if laps > 0 {
                        Text(laps == 1 ? String(localized: "1 round") : String(localized: "\(laps) rounds"))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(settings.accentColor.color)
                            .padding(.top, 2)
                    }
                }
            }

            // Explicit controls, so undoing a miscount doesn't mean starting the dhikr over.
            HStack(spacing: 10) {
                // Named for VoiceOver, which read the three as "minus", "arrow counterclockwise"
                // and "plus" (2026-12-25).
                counterButton(systemImage: "minus", disabled: count == 0) {
                    counterBinding.wrappedValue = max(0, count - 1)
                }
                .accessibilityLabel(Text("Undo"))

                counterButton(systemImage: "arrow.counterclockwise", disabled: count == 0) {
                    counterBinding.wrappedValue = 0
                }
                .accessibilityLabel(Text("Reset count"))

                counterButton(systemImage: "plus", prominent: true) {
                    counterBinding.wrappedValue += 1
                    #if os(iOS)
                    noteCountForReview(count + 1, cycle: cycle)
                    #endif
                }
                .accessibilityLabel(Text("Count"))
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 16)
    }

    #if os(iOS)
    /// A full turn of the ring (33, or the free counter's own cycle) is a small win for the review
    /// prompt (AppReview.swift). Only remembered, never asked about here: whoever is counting is in
    /// the middle of their dhikr.
    private func noteCountForReview(_ newCount: Int, cycle: Int) {
        if cycle > 0, newCount > 0, newCount % cycle == 0 { AppReviewManager.shared.bank(.small) }
    }
    #endif

    private func counterButton(systemImage: String, prominent: Bool = false, disabled: Bool = false,
                               action: @escaping () -> Void) -> some View {
        Button {
            // Faded, not `.disabled`: the card behind counts a tap, and a disabled button lets its taps
            // through to it, so a second tap on Reset counted one.
            guard !disabled else { return }
            settings.hapticFeedback()
            withAnimation(.easeOut(duration: 0.15)) { action() }
        } label: {
            Image(systemName: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(prominent ? Color.white : settings.accentColor.color)
                .frame(width: prominent ? 64 : 44, height: 36)
                .background(
                    Capsule().fill(
                        prominent
                            ? settings.accentColor.color.opacity(disabled ? 0.4 : 1)
                            : settings.accentColor.color.opacity(0.15)
                    )
                )
                .opacity(disabled && !prominent ? 0.4 : 1)
        }
        .buttonStyle(.plain)
    }
}

struct ProgressCircleView: View {
    var progress: Int
    /// Counts per full turn of the ring. The count itself is never capped by this.
    var cycle: Int = 33
    var lineWidth: CGFloat = 15
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    var body: some View {
        let turn = max(cycle, 1)
        let progressFraction = CGFloat(progress % turn) / CGFloat(turn)
        return ZStack {
            Circle()
                .stroke(lineWidth: lineWidth)
                .opacity(0.3)
                .foregroundColor(settings.accentColor.color)

            Circle()
                .trim(from: 0.0, to: progressFraction)
                .stroke(settings.accentColor.angularGradient,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
                // From the top in every language: a plain quarter turn is mirrored right to left,
                // and the ring began at its foot in Arabic (`ringFromTop`, 2026-12-25).
                .ringFromTop()
                .animation(.linear, value: progressFraction)
        }
    }
}

struct CounterView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @Binding var counter: Int

    var body: some View {
        VStack(alignment: .center) {
            Text("\(counter)")
                .font(.title)
                .monospacedDigit()
                .fontWeight(.semibold)
                .foregroundColor(.primary)
                .padding(.horizontal, 2)

            Image(systemName: "plus.circle")
                .font(.title3)
                .foregroundColor(settings.accentColor.color)
        }
    }
}

struct TasbihRow: View {
    private let settings = Settings.shared
    @Environment(\.layoutDirection) private var layoutDirection
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let tasbih: CommonDhikr
    /// An index into `TasbihCounters`, not a Binding: a Binding made fresh each parent pass holds new
    /// closures, which SwiftUI can never prove unchanged - an Int compares, so the row can be skipped.
    let counterIndex: Int
    #if os(iOS)
    /// Share Dhikr (`DuaShareSheet`), raised by the row's own menu.
    @State private var sharing: DuaShareContent? = nil
    #endif

    var body: some View {
        HStack {
            textColumn
            
            Spacer()
            
            counterControls
        }
        .contentShape(Rectangle())
        #if os(iOS)
        .contextMenu {
            Button {
                settings.hapticFeedback()
                sharing = DuaShareContent(kind: .dhikr, arabic: tasbih.arabicText, transliteration: tasbih.transliteration,
                                          translation: tasbih.translation, source: tasbih.source.map(QuranSurahNames.naming),
                                          link: tasbih.linkNumber.map { .dhikr($0) })
            } label: {
                Label("Share Dhikr", systemImage: "square.and.arrow.up")
            }

            CopyPartsMenuRow(arabic: tasbih.arabicText, transliteration: tasbih.transliteration,
                             translation: tasbih.translation)
        }
        .sheet(item: $sharing) { content in
            DuaShareSheet(content: content)
                .smallMediumSheetPresentation(startLarge: true)
        }
        #endif
    }

    private var textColumn: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text.islamArabic(tasbih.arabicText, highlightAllah: settings.highlightAllahNamesIslam)
                // The ISLAM-tab Arabic face, not the Quran glyph font: the Quran faces carry a huge
                // line box (phantom padding above and below) and shape into runs that truncate
                // instead of wrapping in a narrow column.
                .font(
                    settings.islamUsesCustomArabicFace
                        ? Font.arabic(settings.nonQuranArabicFontName, size: settings.islamArabicSize(22), relativeTo: .headline)
                        : Font.arabicStyle(.headline, scale: settings.islamArabicScale)
                )
                .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                // Ink, as on a dua's card (`AdhkarRow`): the accent beside the red Name read as two
                // colours fighting over one phrase.
                .foregroundColor(.primary)
                // Wrapped Arabic rags on the left like Arabic prose should - never one clipped line.
                // Right to left, that edge is the leading one.
                .multilineTextAlignment(layoutDirection == .rightToLeft ? .leading : .trailing)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 2) {
                Text(tasbih.transliteration)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .leftToRightContent()

                Text(tasbih.translation)
                    .font(.subheadline)
                    .foregroundColor(.primary)
                    .leftToRightContent()
            }
        }
    }

    private var counterControls: some View {
        TasbihCounterControls(counterIndex: counterIndex)
    }
}

/// The minus / count / plus / reset stack. Shared by the preset dhikr rows and the free-count row so the two
/// can't drift apart on what a tap does. Observes `TasbihCounters` itself (rather than taking a Binding) so
/// a count tap re-renders only this small stack and the active card - never the enclosing List.
struct TasbihCounterControls: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var counts = TasbihCounters.shared

    let counterIndex: Int

    var body: some View {
        let counter = counts.binding(for: counterIndex)
        let count = counter.wrappedValue

        // The minus | count | plus capsule with a SMALL reset chip centered underneath - never
        // stretched to the capsule's width, never beside it stealing the text column's room.
        return VStack(spacing: 5) {
            HStack(spacing: 0) {
                Button {
                    guard count > 0 else { return }
                    settings.hapticFeedback()
                    counter.wrappedValue = count - 1
                } label: {
                    Image(systemName: "minus")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(count == 0 ? .secondary : settings.accentColor.color)
                        .frame(width: 32, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(count <= 0)
                .accessibilityLabel(Text("Undo"))

                Text("\(count)")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .frame(minWidth: 34)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                Button {
                    settings.hapticFeedback()
                    counter.wrappedValue += 1
                } label: {
                    Image(systemName: "plus")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(settings.accentColor.color)
                        .frame(width: 32, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Count"))
            }
            .conditionalGlassEffect()

            Button {
                guard count > 0 else { return }
                settings.hapticFeedback()
                withAnimation { counter.wrappedValue = 0 }
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(count == 0 ? .secondary : settings.accentColor.color)
                    .frame(width: 40, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .conditionalGlassEffect()
            .disabled(count <= 0)
            .opacity(count == 0 ? 0.5 : 1)
            .accessibilityLabel("Reset count")
        }
    }
}

#Preview {
    AlIslamPreviewContainer {
        TasbihView()
    }
}

/// `.contentTransition(.numericText())` where the OS has it (iOS 16 / watchOS 9); a plain redraw below.
private struct NumericContentTransition: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 16.0, watchOS 9.0, *) {
            content.contentTransition(.numericText())
        } else {
            content
        }
    }
}

extension View {
    func numericContentTransition() -> some View { modifier(NumericContentTransition()) }
}
