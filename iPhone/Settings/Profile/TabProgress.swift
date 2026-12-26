#if os(iOS)
import SwiftUI

// A tab's own progress and achievements, on its Stats page (Abu, 2026-12-16: "maybe we should include some
// progress and achievements stuff there just for that tab (and have a button or some to say view all)").
//
// The numbers are `ProfileStats` and the badges `AlIslamBadge`, the same two Your Progress draws, so the two
// screens can never disagree. Here they are held to the tab: three figures, and three badges, the last one
// earned and the two nearest to it. View All opens Your Progress, at its top or at its achievements.

/// What the progress on a Stats page opens.
enum TabProgressDoor: Hashable {
    /// Your Progress, from its top.
    case progress
    /// Your Progress, at its achievements.
    case achievements
    case badge(AlIslamBadge)
}

/// Which badges stand for a tab, and which few of them its Stats page shows.
enum TabProgress {
    static func families(of tab: TutorialTab) -> [AlIslamBadge.Family] {
        switch tab {
        #if HAS_ADHAN
        case .adhan: return [.prayer]
        #endif
        #if HAS_QURAN
        case .quran: return [.quran, .listening, .library]
        #endif
        #if HAS_HADITH
        case .hadith: return [.hadith]
        #endif
        case .islam: return [.dhikr]
        }
    }

    static func badges(of tab: TutorialTab) -> [AlIslamBadge] {
        let families = families(of: tab)
        return AlIslamBadge.allCases.filter { families.contains($0.family) }
    }

    /// The badge earned last, then the ones nearest to being earned, `count` in all. Where nothing is left
    /// to earn the rest are the ones earned before it. Equals keep the catalog's order, easiest first.
    static func highlights(_ badges: [AlIslamBadge], count: Int, isUnlocked: (AlIslamBadge) -> Bool,
                           unlockedAt: (AlIslamBadge) -> Double, fraction: (AlIslamBadge) -> Double) -> [AlIslamBadge] {
        let order = Array(badges.enumerated())
        let earned = order.filter { isUnlocked($0.element) }
            .map { (offset: $0.offset, badge: $0.element, stamp: unlockedAt($0.element)) }
            // Those banked before the ledger kept dates all say 0: the hardest of them leads.
            .sorted { ($0.stamp, $0.offset) > ($1.stamp, $1.offset) }
            .map(\.badge)
        let next = order.filter { !isUnlocked($0.element) }
            .map { (offset: $0.offset, badge: $0.element, fraction: fraction($0.element)) }
            .sorted { ($1.fraction, $0.offset) < ($0.fraction, $1.offset) }
            .map(\.badge)
        let shown = Array(earned.prefix(1) + next)
        return Array((shown + earned.dropFirst()).prefix(count))
    }
}

/// YOUR PROGRESS and ACHIEVEMENTS, the two sections under the heading of a tab's Stats page. The page holds
/// `door` and wears `.tabProgressDoors`, since a push and a sheet belong to its List, not to a section.
struct TabProgressSections: View {
    let tab: TutorialTab
    @Binding var door: TabProgressDoor?

    private let settings = Settings.shared
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var typeSize
    @ObservedObject private var achievements = AchievementsStore.shared
    // The stores the numbers come from: a prayer marked on the Watch while the page is open counts at once.
    @ObservedObject private var prayerTracker = PrayerTracker.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranCounts = QuranCounts.shared
    #if HAS_QURAN
    @ObservedObject private var quranData = QuranData.shared
    #endif
    #if HAS_HADITH
    @ObservedObject private var hadithUserData = HadithUserData.shared
    @ObservedObject private var hadithStore = HadithStore.shared
    #endif

    private var stats: ProfileStats {
        #if HAS_QURAN
        ProfileStats.current(settings: settings, quranData: quranData)
        #else
        ProfileStats.current(settings: settings)
        #endif
    }

    var body: some View {
        let stats = stats
        progressSection(stats)
        achievementsSection(stats)
    }

    // MARK: Progress

    private struct Figure: Identifiable {
        let label: String
        let value: String
        let systemImage: String
        /// What VoiceOver says, where the label alone leaves out what it counts.
        var spokenLabel: String? = nil
        var spokenValue: String? = nil
        var id: String { label }
    }

    private func progressSection(_ stats: ProfileStats) -> some View {
        let figures = figures(stats)
        return Section {
            ShrinkTogether {
                SummaryTileGrid(columns: 3, spacing: 8) { tiles(figures) }
            } fallback: {
                SummaryTileGrid(columns: 1, spacing: 8) { tiles(figures) }
            }
            .padding(.vertical, 4)
        } header: {
            SectionHeaderLine(String(localized: "YOUR PROGRESS"), accentTitle: true) {
                SectionHeaderPill(String(localized: "View All")) { open(.progress) }
                    .accessibilityLabel(String(localized: "View All Progress"))
            }
        } footer: {
            if let invitation = invitation(stats) {
                Text(invitation)
            }
        }
    }

    private func tiles(_ figures: [Figure]) -> some View {
        ForEach(figures) { figure in
            VStack(spacing: 3) {
                Image(systemName: figure.systemImage)
                    .font(.caption)
                    .foregroundStyle(appearance.accent)
                Text(figure.value)
                    .font(.title3.weight(.bold).monospacedDigit())
                    .foregroundColor(.primary)
                Text(figure.label)
                    .font(.caption2)
                    .foregroundColor(.secondaryOnGlass)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            // The row's height, the contents from the top: one label may wrap where its neighbours don't.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.vertical, 10)
            .padding(.horizontal, 6)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(appearance.accent.opacity(0.08)))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(figure.spokenLabel ?? figure.label)
            .accessibilityValue(figure.spokenValue ?? figure.value)
        }
    }

    private func count(_ value: Int) -> String { value.formatted(.number) }

    private func share(_ label: String, _ done: Int, of total: Int, systemImage: String) -> Figure {
        Figure(label: label, value: "\(count(done))/\(count(total))", systemImage: systemImage,
               spokenValue: String(localized: "\(count(done)) of \(count(total))"))
    }

    private func figures(_ stats: ProfileStats) -> [Figure] {
        switch tab {
        #if HAS_ADHAN
        case .adhan:
            return [
                share(String(localized: "Today"), stats.todayCovered, of: stats.todayTrackable, systemImage: "checkmark.circle.fill"),
                Figure(label: String(localized: "Day streak"), value: count(stats.prayer.currentStreak), systemImage: "flame.fill",
                       spokenLabel: String(localized: "Current prayer streak")),
                Figure(label: String(localized: "Perfect days"), value: count(stats.prayer.perfectDays), systemImage: "checkmark.seal.fill"),
            ]
        #endif
        #if HAS_QURAN
        case .quran:
            var figures = [
                Figure(label: String(localized: "Ayahs read"), value: count(stats.khatmCompleted), systemImage: "book.fill",
                       spokenValue: String(localized: "\(count(stats.khatmCompleted)) of \(count(stats.khatmTotal))")),
                Figure(label: String(localized: "Surahs finished"), value: count(stats.surahsCompleted), systemImage: "checkmark.seal.fill",
                       spokenValue: String(localized: "\(count(stats.surahsCompleted)) of \(count(114))")),
            ]
            // The reading plan's streak while one is running, what has been opened otherwise.
            if let streak = stats.planStreak {
                figures.append(Figure(label: String(localized: "Plan streak"), value: count(streak), systemImage: "flame.fill"))
            } else {
                figures.append(Figure(label: String(localized: "Surahs opened"), value: count(stats.surahsOpened),
                                      systemImage: "rectangle.stack.fill"))
            }
            return figures
        #endif
        #if HAS_HADITH
        case .hadith:
            return [
                share(String(localized: "Books started"), stats.hadithBooksStarted, of: HadithCatalogBook.all.count,
                      systemImage: "books.vertical.fill"),
                Figure(label: String(localized: "Bookmarks"), value: count(stats.hadithBookmarks), systemImage: "bookmark.fill"),
                Figure(label: String(localized: "Favorite books"), value: count(stats.hadithFavoriteBooks), systemImage: "star.fill"),
            ]
        #endif
        case .islam:
            return [
                // One word: a third of a row has no room for the whole of it, and all three would stack.
                Figure(label: String(localized: "Dhikr"), value: count(stats.dhikrTotal), systemImage: "circle.hexagonpath.fill",
                       spokenLabel: String(localized: "Counted on the tasbih")),
                Figure(label: String(localized: "Day streak"), value: count(stats.dhikrStreak), systemImage: "flame.fill"),
                Figure(label: String(localized: "Days with dhikr"), value: count(stats.dhikrActiveDays), systemImage: "calendar"),
            ]
        }
    }

    /// How to begin, while every figure above is a zero.
    private func invitation(_ stats: ProfileStats) -> String? {
        switch tab {
        #if HAS_ADHAN
        case .adhan: return stats.prayer.totalPrayed == 0 ? String(localized: "Mark a prayer as prayed and it counts here.") : nil
        #endif
        #if HAS_QURAN
        case .quran:
            return stats.khatmCompleted == 0 && stats.surahsOpened == 0 ? String(localized: "Open a surah and it counts here.") : nil
        #endif
        #if HAS_HADITH
        case .hadith:
            return stats.hadithBooksStarted == 0 && stats.hadithBookmarks == 0 && stats.hadithFavoriteBooks == 0
                ? String(localized: "Start reading a hadith book and it counts here.") : nil
        #endif
        case .islam: return nil
        }
    }

    // MARK: Achievements

    private func achievementsSection(_ stats: ProfileStats) -> some View {
        let badges = TabProgress.badges(of: tab)
        let earned = badges.reduce(0) { $0 + (achievements.isUnlocked($1, stats) ? 1 : 0) }
        let large = typeSize.isAccessibilitySize
        let shown = TabProgress.highlights(badges, count: large ? 4 : 3,
                                           isUnlocked: { achievements.isUnlocked($0, stats) },
                                           unlockedAt: { achievements.unlockedAt[$0.id] ?? 0 },
                                           fraction: { $0.fraction(stats) })
        return Section {
            VStack(alignment: .leading, spacing: 10) {
                Text("\(earned) of \(badges.count) earned")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                ProgressView(value: Double(earned), total: Double(max(badges.count, 1)))
                    .progressViewStyle(.linear)
                    .tint(appearance.accent)
                    // The line above says it.
                    .accessibilityHidden(true)
                SummaryTileGrid(columns: large ? 2 : 3, spacing: 8) {
                    ForEach(shown) { badge in
                        BadgeButton(badge: badge, stats: stats) { door = .badge(badge) }
                    }
                }
            }
            .padding(.vertical, 4)
        } header: {
            SectionHeaderLine(String(localized: "ACHIEVEMENTS"), accentTitle: true) {
                SectionHeaderPill(String(localized: "View All")) { open(.achievements) }
                    .accessibilityLabel(String(localized: "View All Achievements"))
            }
        }
    }

    private func open(_ target: TabProgressDoor) {
        if door == nil { door = target }
    }
}

extension View {
    /// Opens what a `TabProgressSections` on this List asks for: Your Progress as a push, a badge as its sheet.
    func tabProgressDoors(_ door: Binding<TabProgressDoor?>) -> some View {
        modifier(TabProgressDoors(door: door))
    }
}

private struct TabProgressDoors: ViewModifier {
    @Binding var door: TabProgressDoor?
    /// Handed on to Your Progress, whose Your Stats door is greyed while Your Stats is open behind it.
    @Environment(\.openScreens) private var openScreens
    @Environment(\.openScreenInstances) private var openScreenInstances

    /// The page behind a badge's sheet is read once, as the sheet opens.
    private var stats: ProfileStats {
        #if HAS_QURAN
        ProfileStats.current(settings: .shared, quranData: .shared)
        #else
        ProfileStats.current(settings: .shared)
        #endif
    }

    private var badge: Binding<AlIslamBadge?> {
        Binding {
            if case let .badge(badge) = door { return badge }
            return nil
        } set: { next in
            if next == nil, case .badge = door { door = nil }
        }
    }

    private func pushed(_ target: TabProgressDoor) -> Binding<Bool> {
        Binding(get: { door == target }, set: { if !$0, door == target { door = nil } })
    }

    func body(content: Content) -> some View {
        content
            .pushDestination(isPresented: pushed(.progress)) {
                LazyDestination { ProfileView() }.carryingOpenScreens(openScreens, openScreenInstances)
            }
            .pushDestination(isPresented: pushed(.achievements)) {
                LazyDestination { ProfileView(landsOnAchievements: true) }.carryingOpenScreens(openScreens, openScreenInstances)
            }
            .sheet(item: badge) { badge in
                BadgeDetailSheet(badge: badge, stats: stats)
            }
    }
}

// MARK: - Every Stats page from any of them

// Abu, 2026-12-20: "Allow me to switch to all different stats no matter where I am". Every Stats page wears
// its title as a menu of the others, and a pick swaps the page in place: moving between them never stacks
// one page on another, and Back still leads to where the first one opened from.

/// The Stats pages the title menu lists, in the tabs' order. Grammar Stats is a lesson of the grammar
/// course, with the course's own Previous and Next, so it stays there; Islam Stats has a door to it.
enum StatsPage: String, CaseIterable, Identifiable {
    #if HAS_ADHAN
    case adhan
    #endif
    #if HAS_QURAN
    case quran
    case qiraat
    #endif
    #if HAS_HADITH
    case hadith
    #endif
    case islam
    case you

    var id: String { rawValue }

    /// The page's own title, the words its navigation bar shows.
    var title: String {
        switch self {
        #if HAS_ADHAN
        case .adhan: return String(localized: "Adhan Stats")
        #endif
        #if HAS_QURAN
        case .quran: return String(localized: "Quran Stats")
        case .qiraat: return String(localized: "Qiraat Stats")
        #endif
        #if HAS_HADITH
        case .hadith: return String(localized: "Hadith Stats")
        #endif
        case .islam: return String(localized: "Islam Stats")
        case .you: return String(localized: "Your Stats")
        }
    }

    /// The page's name in the menu that lists them all under "Stats": one word, so the lit one holds it.
    var menuTitle: String {
        switch self {
        #if HAS_ADHAN
        case .adhan: return AppLanguage.adhanTab
        #endif
        #if HAS_QURAN
        case .quran: return String(localized: "Quran")
        case .qiraat: return String(localized: "Qiraat")
        #endif
        #if HAS_HADITH
        case .hadith: return String(localized: "Hadith")
        #endif
        case .islam: return String(localized: "Islam")
        case .you: return String(localized: "stats.you", defaultValue: "You", comment: "The reader's own stats, beside Adhan, Quran, Hadith and Islam under Stats. One short word.")
        }
    }

    /// The tab bar's symbol for a tab's page, the Quran tab's Qiraat door's for Qiraat Stats, and Your
    /// Progress's for Your Stats.
    var systemImage: String {
        switch self {
        #if HAS_ADHAN
        case .adhan:
            if #available(iOS 26.0, *) { return "mecca" }
            return "safari"
        #endif
        #if HAS_QURAN
        case .quran: return "character.book.closed.ar"
        case .qiraat: return "arrow.left.and.right.text.vertical"
        #endif
        #if HAS_HADITH
        case .hadith: return "books.vertical"
        #endif
        case .islam: return "moon.stars"
        case .you: return "person.crop.circle"
        }
    }

    /// What says the page is open, for the doors to it further along (`OpenScreenLink`).
    var screen: OpenScreen {
        switch self {
        #if HAS_ADHAN
        case .adhan: return .adhanStats
        #endif
        #if HAS_QURAN
        case .quran: return .quranStats
        case .qiraat: return .qiraatNumbers
        #endif
        #if HAS_HADITH
        case .hadith: return .hadithStats
        #endif
        case .islam: return .islamStats
        case .you: return .yourStats
        }
    }
}

/// A Stats page's figures, counted once a session and shared by everyone who asks while they are being
/// counted (Abu, 2026-12-22: "lag when switching between stats"). The title menu swaps one page for
/// another in place, and a swapped-in page is a new view: Quran Stats and Hadith Stats counted
/// everything again on every visit, so each swap landed on a page with a hero and nothing under it, and
/// the charts arrived a moment later. A page now opens on what is kept (`ifMade`), and `StatsWarmup`
/// counts the pages not yet seen while the first one is being read.
final class StatsCount<Key: Equatable, Value>: @unchecked Sendable {
    private final class Box: @unchecked Sendable {
        let value: Value
        init(_ value: Value) { self.value = value }
    }

    private let lock = NSLock()
    private var kept: (key: Key, value: Value)?
    private var making: (key: Key, task: Task<Box, Never>)?

    /// What was counted for `key`, if it has been: never waits on a count in progress.
    func ifMade(_ key: Key) -> Value? {
        guard !StatsWarmup.isOff else { return nil }
        lock.lock()
        defer { lock.unlock() }
        return kept?.key == key ? kept?.value : nil
    }

    /// The figures for `key`: the kept ones, or the count already under way, or a new count off the
    /// main thread. A page waiting on a count the warm-up started lends it its own priority.
    func counted(_ key: Key, priority: TaskPriority = .userInitiated, _ make: @escaping () -> Value) async -> Value {
        if let known = ifMade(key) { return known }
        let value = await task(key, priority, make).value.value
        keep(key, value)
        return value
    }

    private func task(_ key: Key, _ priority: TaskPriority, _ make: @escaping () -> Value) -> Task<Box, Never> {
        lock.lock()
        defer { lock.unlock() }
        if !StatsWarmup.isOff, let making, making.key == key { return making.task }
        let task = Task.detached(priority: priority) { Box(make()) }
        making = (key, task)
        return task
    }

    private func keep(_ key: Key, _ value: Value) {
        lock.lock()
        defer { lock.unlock() }
        kept = (key, value)
        if making?.key == key { making = nil }
    }
}

/// Counts the Stats pages before they are asked for, one after another, at a low priority, each kept by its
/// own type for the session. A tab's own page is counted once that tab has been opened (`warmTabs`), so its
/// Stats button opens a finished page; it used to be counted only once it was on the screen. The others are
/// counted while the reader looks at the first one (`run`), so a swap from the title menu finds them ready.
enum StatsWarmup {
    #if DEBUG
    /// `-statsNoCache`: every page counts again on every visit, as they did until 2026-12-22, so one
    /// build times the swap both ways.
    static let isOff = ProcessInfo.processInfo.arguments.contains("-statsNoCache")
    #else
    static let isOff = false
    #endif

    @MainActor private static var started = false

    @MainActor static func run() async {
        guard !isOff, !started else { return }
        started = true
        // The page that opened builds first, and its slide is over.
        try? await Task.sleep(nanoseconds: 500_000_000)
        // The quickest first, so whichever page is picked next is the likelier to be ready. Your Stats and
        // Hadith Stats have nothing on their first screen without their figures; the others open on the
        // reader's progress.
        #if HAS_HADITH
        await HadithNumbers.warm()
        if Task.isCancelled { started = false; return }
        #endif
        YouRecord.prewarm()
        #if HAS_QURAN
        await warmQuran()
        if Task.isCancelled { started = false; return }
        #endif
        await IslamStatsView.warm()
    }

    /// Each tab's own page, once its tab has been opened. Called once, after the launch.
    @MainActor static func warmTabs() async {
        guard !isOff else { return }
        await withTaskGroup(of: Void.self) { group in
            #if HAS_QURAN
            group.addTask { await TabVisits.waitForVisit(to: [.quran]); await warmQuran() }
            #endif
            #if HAS_HADITH
            group.addTask { await TabVisits.waitForVisit(to: [.hadith]); await HadithNumbers.warm() }
            #endif
            group.addTask { await TabVisits.waitForVisit(to: [.islam]); await IslamStatsView.warm() }
        }
    }

    #if HAS_QURAN
    @MainActor private static func warmQuran() async {
        await QuranNumbers.warm()
        if Settings.shared.showQiraahDetails, !Task.isCancelled { await QiraatInNumbersView.warm() }
    }
    #endif
}

/// One part of a Stats page that is shown a part at a time (Abu, 2026-12-23: "for stats since for qiraat
/// and Hadith there's like different sections can we add the same for adhan and Quran").
protocol StatsTopic: CaseIterable, Identifiable, Hashable where AllCases: RandomAccessCollection {
    /// Its chip, and its row at the foot of the part before it.
    var title: String { get }
    var systemImage: String { get }
    /// What its pictures show, under that row.
    var summary: String { get }
}

extension StatsTopic {
    var next: Self? {
        let all = Array(Self.allCases)
        return all.firstIndex(of: self).flatMap { $0 + 1 < all.count ? all[$0 + 1] : nil }
    }
}

/// A Stats page's parts as chips in its hero, the one shown filled.
struct StatsTopicChips<Topic: StatsTopic>: View {
    @Binding var topic: Topic

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(Topic.allCases) { entry in
                Button {
                    Settings.shared.hapticFeedback()
                    topic = entry
                } label: {
                    Text(entry.title)
                }
                .buttonStyle(.accentChip(filled: topic == entry))
                .accessibilityAddTraits(topic == entry ? .isSelected : [])
            }
        }
        .padding(.top, 4)
    }
}

/// The foot of a part: the door to the next, which opens at the page's top (`topID`, the hero's id).
struct StatsNextSection<Topic: StatsTopic>: View {
    @Binding var topic: Topic
    let proxy: ScrollViewProxy
    let topID: String

    var body: some View {
        if let next = topic.next {
            Section {
                Button {
                    Settings.shared.hapticFeedback()
                    topic = next
                    // The next part's rows are in the List before it is asked to scroll among them.
                    DispatchQueue.main.async { proxy.scrollTo(topID, anchor: .top) }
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
}

/// A Stats page with the others a tap on its title away (`toolbarTitleMenu`). Every door to a Stats page
/// opens one of these. A page further back on the stack is greyed in the menu: with Your Progress
/// offering Your Stats, and Quran Stats offering Qiraat Stats, two hosts could otherwise walk into each
/// other forever (the no-infinite-chains rule).
struct StatsHost: View {
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @State private var page: StatsPage
    /// The page it opened on: Qiraat Stats stays in the menu after a switch away from it, even while
    /// Show Riwayah / Qiraah is off.
    private let start: StatsPage
    /// Opened from a day tile or the sky, Adhan Stats leads with the day's charts; picked from the menu,
    /// with the person's progress, like the other pages.
    @State private var dayLeads: Bool
    /// Quran Stats on the Quran tab opens a tapped surah or ayah in the reader.
    private let openInReader: ((Int, Int?) -> Void)?

    /// The screens open further back (read before this host adds its own page).
    @Environment(\.openScreens) private var openBehind

    init(_ page: StatsPage, dayLeads: Bool = false, openInReader: ((Int, Int?) -> Void)? = nil) {
        _page = State(initialValue: page)
        start = page
        _dayLeads = State(initialValue: dayLeads)
        self.openInReader = openInReader
    }

    var body: some View {
        if #available(iOS 16.0, *) {
            hosted
                .toolbarTitleMenu { menu }
        } else {
            // The siblings' iOS 15 floor has no title menu: the page opens on its own there.
            hosted
        }
    }

    private var hosted: some View {
        content
            .openScreen(page.screen)
            .task { await StatsWarmup.run() }
            #if DEBUG
            // `stats:<page>` in a `-transitionProbe` script: the swap the title menu makes, on the clock.
            .onReceive(NotificationCenter.default.publisher(for: Notification.Name("AlIslamDebugStatsPage"))) { note in
                guard let name = note.object as? String, let picked = StatsPage(rawValue: name) else { return }
                dayLeads = false
                page = picked
            }
            #endif
    }

    @ViewBuilder
    private var content: some View {
        switch page {
        #if HAS_ADHAN
        case .adhan: DayAndNightView(dayLeads: dayLeads)
        #endif
        #if HAS_QURAN
        // Away from the Quran tab's own stack (About the Quran, or a swap from another tab's Stats) a
        // tapped surah or ayah opens through the app's own route to the reader, so every picture on the
        // page is still a door (it was dead there until 2026-12-22).
        case .quran: QuranInNumbersView(open: openInReader ?? { surah, ayah in
            AppNavigation.shared.open(ayah.map { .ayah(surah, $0) } ?? .surah(surah))
        })
        case .qiraat: QiraatInNumbersView()
        #endif
        #if HAS_HADITH
        case .hadith: HadithInNumbersView()
        #endif
        case .islam: IslamStatsView()
        case .you: YouInNumbersView()
        }
    }

    /// Qiraat Stats only while the Quran tab shows the qiraat, unless this host is about them.
    private var listed: [StatsPage] {
        StatsPage.allCases.filter { candidate in
            #if HAS_QURAN
            if candidate == .qiraat {
                return Settings.shared.showQiraahDetails || start == .qiraat || page == .qiraat
            }
            #endif
            return true
        }
    }

    /// Each page under its tab's symbol, the open one lit.
    private var menu: some View {
        MenuChoiceRows(
            String(localized: "Stats"),
            choices: listed.map {
                MenuChoice($0, $0.menuTitle, systemImage: $0.systemImage,
                           isEnabled: $0 == page || !openBehind.contains($0.screen))
            },
            selection: page
        ) { picked in
            dayLeads = false
            page = picked
        }
    }
}
#endif
