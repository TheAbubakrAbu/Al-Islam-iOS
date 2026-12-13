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

    /// Counts tapped per local calendar day, keyed "yyyy-MM-dd". The keys ARE the days the tasbih was
    /// used, which is what the streak walks; the values give today's count.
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

    static func dayKey(_ date: Date = Date()) -> String {
        let parts = keyCalendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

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

    /// Counts tapped today.
    var todayCount: Int { countsByDay[Self.dayKey()] ?? 0 }

    /// Days on which the tasbih was used at all.
    var activeDayCount: Int { countsByDay.count }

    /// `currentStreak` and `bestStreak` walk the day keys with Calendar arithmetic (~1,000 calls for
    /// a year of use); the stats strip read both on every tap. Cached per (today, number of day
    /// keys): a tap on a day already counted changes neither, a first tap on a new day does.
    private var streakCache: (day: String, dayCount: Int, current: Int, best: Int)?

    private func streaks() -> (current: Int, best: Int) {
        let today = Self.dayKey()
        if let cached = streakCache, cached.day == today, cached.dayCount == countsByDay.count {
            return (cached.current, cached.best)
        }
        let current = computeCurrentStreak()
        let best = computeBestStreak(current: current)
        streakCache = (today, countsByDay.count, current, best)
        return (current, best)
    }

    /// Consecutive days of use ending today - or ending yesterday, so a streak is not shown as broken
    /// before the user has had today's chance to keep it.
    var currentStreak: Int { streaks().current }

    /// The longest run of consecutive days ever.
    var bestStreak: Int { streaks().best }

    private func computeCurrentStreak() -> Int {
        let calendar = Self.keyCalendar
        let today = calendar.startOfDay(for: Date())
        var day = today
        if countsByDay[Self.dayKey(day)] == nil {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day),
                  countsByDay[Self.dayKey(yesterday)] != nil else { return 0 }
            day = yesterday
        }
        var streak = 0
        while countsByDay[Self.dayKey(day)] != nil {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }

    private func computeBestStreak(current: Int) -> Int {
        let calendar = Self.keyCalendar
        let days = countsByDay.keys.compactMap(Self.date(fromDayKey:)).map { calendar.startOfDay(for: $0) }.sorted()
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

    /// A count went UP by `amount`: remember it for life and for today.
    private func record(increment amount: Int) {
        guard amount > 0 else { return }
        lifetimeCount += amount
        countsByDay[Self.dayKey(), default: 0] += amount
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
                        self.record(increment: clamped - self.freeCount)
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
                    self.record(increment: newValue - current)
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

    var body: some View {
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
        HStack(spacing: 8) { stats }
            .padding(.vertical, 2)
        #endif
    }

    @ViewBuilder
    private var stats: some View {
        let streak = counts.currentStreak
        stat(value: counts.todayCount, label: String(localized: "Today"), systemImage: "sun.max.fill")
        stat(value: streak, label: streak == 1 ? String(localized: "Day streak") : String(localized: "Day streak"), systemImage: "flame.fill", emphasized: streak > 0)
        stat(value: counts.bestStreak, label: String(localized: "Best"), systemImage: "trophy.fill")
        stat(value: counts.lifetimeCount, label: String(localized: "Lifetime"), systemImage: "infinity")
    }

    private func stat(value: Int, label: String, systemImage: String, emphasized: Bool = false) -> some View {
        VStack(spacing: 3) {
            Image(systemName: systemImage)
                .font(.caption)
                .foregroundStyle(emphasized ? Color.orange : settings.accentColor.color)

            Text(value.formatted(.number.notation(.compactName)))
                .font(.headline.weight(.bold).monospacedDigit())
                .foregroundColor(.primary)
                .lineLimit(1)
                // The watch's strip is one fixed line; the phone's shrinks as a group (`body`).
                #if os(watchOS)
                .minimumScaleFactor(0.6)
                #endif
                .numericContentTransition()
                .animation(.easeOut(duration: 0.2), value: value)

            Text(label)
                .font(.caption2)
                // The system secondary read 4.2:1 on this glass (see `secondaryOnGlass`).
                .foregroundColor(.secondaryOnGlass)
                #if os(watchOS)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                #else
                .lineLimit(2)
                .multilineTextAlignment(.center)
                #endif
        }
        #if os(iOS)
        // Every tile of a grid row its row's height, the contents from the top.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        #else
        .frame(maxWidth: .infinity)
        #endif
        .padding(.vertical, 8)
        .contentSurface(rectangle: true, interactive: false)
    }
}

struct TasbihView: View {
    #if os(iOS)
    @State private var aboutDoor: SignsAboutDoor?
    #endif

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Only for "Show Tasbih Stats" (Islam Settings, Libraries). The slice publishes on a settings
    /// change, never on a count, so the counter's taps still re-render nothing here.
    @ObservedObject private var islamSettings = IslamSettings.shared
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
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

    var body: some View {
        List {
            Group {
                #if os(iOS)
                ResourceHeroSection(ResourceHero(
                    eyebrow: String(localized: "COUNT YOUR DHIKR"),
                    systemImage: "circles.hexagonpath.fill",
                    headline: String(localized: "O you who have believed, remember Allah with much remembrance."),
                    source: String(localized: "Quran 33:41"),
                    message: String(localized: "Choose a remembrance below and count each one you say on the card at the bottom of the screen, or name any other dhikr of your own. Your lifetime total and your day streak are kept for you.")
                ) {
                    TasbihBeadsArt()
                }.folding(.message))
                #endif
                // A reader can hide the numbers here and keep them in Your Progress.
                if islamSettings.showTasbihStats {
                    statsSection
                }
                freeDhikrSection
                dhikrSelectionSection
                #if os(watchOS)
                activeTasbihSection
                #endif

                // A counter counts; this says what is being counted and why (Abu, 2026-09-19).
                #if os(iOS)
                AboutSignsSection(heading: String(localized: "About Dhikr"),
                                  systemImage: "circles.hexagonpath",
                                  doors: [.dhikrVirtue, .tawhid, .makeDua],
                                  openDoor: $aboutDoor)
                #endif
            }
            .themedListRowBackground()
        }
        #if os(iOS)
        .aboutSignsDestination($aboutDoor)
        #endif
        #if os(iOS)
        // A plain adaptive inset (safeAreaBar on iOS 26): just the card, no wrapping stack and no solid
        // backdrop, so it floats like every other bottom bar and never shrinks on scroll.
        // Applied BEFORE the bottom bar below it: bottom safe-area insets stack outward, so the inset
        // added first sits nearest the content and later ones go underneath it. With the bar first, the
        // Now Playing player landed UNDER it (Abu, 2026-10-07). The Quran tab's order is the same.
        .applyConditionalListStyle()
        // `groundsBar: false`: the counter is a third of the screen, and the hard scroll-edge ground the
        // other bottom bars take (2026-11-22) would close the list at the card's top edge. Here the
        // card keeps floating over the list, as the line above says.
        .adaptiveSafeArea(edge: .bottom, groundsBar: false) {
            activeTasbihCard
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
        }
        #endif
        #if os(watchOS)
        // The watch has no floating bottom bar to order against, so it is styled here (the iOS branch
        // styles before its bottom bar; the 2026-10-07 reorder had dropped the watch's call).
        .applyConditionalListStyle()
        #endif
        .compactListSectionSpacing()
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
        Section(header: Text("YOUR DHIKR"), footer: Text("Count on any day to keep the streak. Resets and corrections never lower the lifetime total.")) {
            TasbihStatsStrip()
                #if os(iOS)
                .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                #endif
        }
    }

    /// A counter with no dhikr attached: name it whatever you're reciting, or nothing at all, and count.
    private var freeDhikrSection: some View {
        Section(header: Text("OTHER DHIKR"), footer: Text("For any other authentic dhikr you are reciting. The count is kept between visits and has no limit.")) {
            ZStack {
                #if os(watchOS)
                RoundedRectangle(cornerRadius: 24)
                    .fill(isFreeDhikrSelected ? settings.accentColor.color.opacity(0.15) : .clear)
                    .padding(-7)
                #endif

                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        TextField("Other dhikr", text: $freeLabel)
                            .font(.headline)
                            .foregroundColor(settings.accentColor.color)
                            #if os(iOS)
                            .textInputAutocapitalization(.words)
                            .submitLabel(.done)
                            #endif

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
                withAnimation {
                    settings.hapticFeedback()
                    selectedDhikrIndex = TasbihCounters.freeIndex
                }
            }
            // The dhikr being counted fills its whole row (see `rowWash`).
            .rowWash(isFreeDhikrSelected ? settings.accentColor.color.opacity(0.15) : nil)
        }
    }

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
            .font(.subheadline)
            .foregroundColor(.secondary)
    }

    private var dhikrSelectionSection: some View {
        Section(header: Text("DHIKR & REMEMBRANCES")) {
            ForEach(tasbihData.indices, id: \.self) { index in
                tasbihSelectionButton(for: index)
            }
        }
    }

    private func tasbihSelectionButton(for index: Int) -> some View {
        ZStack {
            #if os(watchOS)
            RoundedRectangle(cornerRadius: 24)
                .fill(selectedDhikrIndex == index ? settings.accentColor.color.opacity(0.15) : .clear)
                .padding(-7)
            #endif

            TasbihRow(tasbih: tasbihData[index], counterIndex: index)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture {
            if index != selectedDhikrIndex {
                withAnimation {
                    settings.hapticFeedback()
                    selectedDhikrIndex = index
                }
            }
        }
        #if os(watchOS)
        .padding(.vertical, 12)
        #endif
        // The dhikr being counted fills its whole row (see `rowWash`).
        .rowWash(selectedDhikrIndex == index ? settings.accentColor.color.opacity(0.15) : nil)
    }

    private var activeTasbihSection: some View {
        return Section {
            activeTasbihCard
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
            freeCycle: freeCycle
        )
    }
}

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

    private var usesCustomArabicFace: Bool { settings.islamUsesCustomArabicFace }

    var body: some View {
        let counterBinding = counts.binding(for: counterIndex)
        let cycle = selectedDhikr == nil ? freeCycle : 33
        let count = counterBinding.wrappedValue
        // Which turn of the ring you're on, and how far round it. The count itself never wraps.
        let laps = cycle > 0 ? count / max(cycle, 1) : 0
        let withinLap = cycle > 0 ? count % max(cycle, 1) : count

        return VStack(spacing: 12) {
            // The dhikr sits ABOVE the ring rather than crammed inside it - the Arabic needed room, and the
            // count is what belongs at the centre of a counter.
            VStack(spacing: 2) {
                // The Islam tab's Arabic face, like every other screen that shows this same dhikr text - the
                // one `IslamArabicFontPicker` setting, not the Quran's own font. Only the Arabic gets it: a
                // free-count LABEL the user typed is their own text, not Arabic, so it stays in the UI face.
                // `usesCustomArabicFace` is false when the reader picked the Basic font, in which case the
                // rounded system face is correct and the design opt-out must not fire.
                Text.islamArabic(selectedDhikr?.arabicText ?? (freeLabel.isEmpty ? String(localized: "Other Dhikr") : freeLabel),
                                 highlightAllah: settings.highlightAllahNamesIslam)
                    .font(
                        selectedDhikr != nil && usesCustomArabicFace
                            ? Font.arabic(settings.nonQuranArabicFontName, size: 26, relativeTo: .title3)
                            : .title3.weight(.bold)
                    )
                    .arabicFontDesign(custom: selectedDhikr != nil && usesCustomArabicFace)
                    .foregroundColor(settings.accentColor.color)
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
                ProgressCircleView(progress: count, cycle: cycle, lineWidth: 10)
                    .scaledToFit()
                    .frame(maxWidth: 116, maxHeight: 116)

                VStack(spacing: 0) {
                    Text("\(count)")
                        .font(.system(size: 30, weight: .semibold))
                        .monospacedDigit()
                        .foregroundColor(.primary)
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
                counterButton(systemImage: "minus", disabled: count == 0) {
                    counterBinding.wrappedValue = max(0, count - 1)
                }

                counterButton(systemImage: "arrow.counterclockwise", disabled: count == 0) {
                    counterBinding.wrappedValue = 0
                }

                counterButton(systemImage: "plus", prominent: true) {
                    counterBinding.wrappedValue = count + 1
                    #if os(iOS)
                    noteCountForReview(count + 1, cycle: cycle)
                    #endif
                }
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        // iOS-only: on the watch this card is a LIST ROW, and the system row platter already gives it
        // chrome - glass on top would double-card it. On iOS it floats in a safe-area inset, so the
        // glass IS its only background.
        #if os(iOS)
        .conditionalGlassEffect(rectangle: true, useColor: 0.12)
        #endif
        // The whole card is still the counter - the buttons are for correcting, not for the counting itself.
        .onTapGesture {
            settings.hapticFeedback()
            // No per-tap transaction: the ring animates via its own scoped .animation(value:), and a
            // withAnimation per tap queued overlapping transactions under rapid dhikr tapping.
            counterBinding.wrappedValue += 1
            #if os(iOS)
            noteCountForReview(count + 1, cycle: cycle)
            #endif
        }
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
        .disabled(disabled)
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
                .rotationEffect(Angle(degrees: -90))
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

            Divider()

            Text("Copy")
                .foregroundStyle(.secondary)

            Button {
                settings.hapticFeedback()
                UIPasteboard.general.string = tasbih.arabicText
            } label: {
                Label("Copy Arabic", systemImage: "doc.on.doc")
            }

            Button {
                settings.hapticFeedback()
                UIPasteboard.general.string = tasbih.transliteration
            } label: {
                Label("Copy Transliteration", systemImage: "doc.on.doc")
            }

            Button {
                settings.hapticFeedback()
                UIPasteboard.general.string = tasbih.translation
            } label: {
                Label("Copy Translation", systemImage: "doc.on.doc")
            }
        }
        .sheet(item: $sharing) { content in
            DuaShareSheet(content: content)
                .smallMediumSheetPresentation(startLarge: true)
        }
        #endif
    }

    private var textColumn: some View {
        VStack(alignment: .leading) {
            Text.islamArabic(tasbih.arabicText, highlightAllah: settings.highlightAllahNamesIslam)
                // The ISLAM-tab Arabic face, not the Quran glyph font: the Quran faces carry a huge
                // line box (phantom padding above and below) and shape into runs that truncate
                // instead of wrapping in a narrow column.
                .font(
                    settings.islamUsesCustomArabicFace
                        ? Font.arabic(settings.nonQuranArabicFontName, size: 20, relativeTo: .headline)
                        : .headline
                )
                .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                .foregroundColor(settings.accentColor.color)
                // Wrapped Arabic rags on the left like Arabic prose should - never one clipped line.
                // Right to left, that edge is the leading one.
                .multilineTextAlignment(layoutDirection == .rightToLeft ? .leading : .trailing)
                .fixedSize(horizontal: false, vertical: true)

            Text(tasbih.transliteration)
                .font(.subheadline)
                .foregroundColor(.primary)
                .leftToRightContent()

            Text(tasbih.translation)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .leftToRightContent()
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

                Text("\(count)")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .frame(minWidth: 34)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                Button {
                    settings.hapticFeedback()
                    counter.wrappedValue = count + 1
                } label: {
                    Image(systemName: "plus")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(settings.accentColor.color)
                        .frame(width: 32, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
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
