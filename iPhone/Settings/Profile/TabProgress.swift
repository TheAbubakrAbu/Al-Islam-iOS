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
                SectionHeaderAction(String(localized: "View All")) { open(.progress) }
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
                Figure(label: String(localized: "Counted on the tasbih"), value: count(stats.dhikrTotal), systemImage: "circle.hexagonpath.fill"),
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
                SectionHeaderAction(String(localized: "View All")) { open(.achievements) }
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
            .pushDestination(isPresented: pushed(.progress)) { LazyDestination { ProfileView() } }
            .pushDestination(isPresented: pushed(.achievements)) { LazyDestination { ProfileView(landsOnAchievements: true) } }
            .sheet(item: badge) { badge in
                BadgeDetailSheet(badge: badge, stats: stats)
            }
    }
}
#endif
