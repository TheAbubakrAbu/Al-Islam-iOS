import SwiftUI

#if os(iOS)

// MARK: - Statistics engine

/// Everything the profile reports, derived in one pass from stores the app ALREADY keeps. Nothing here
/// is newly tracked and nothing is stored: every number is a function of the prayer tracker, the khatm
/// set, the bookmark list, the surah counters, the hadith store, and the tasbih counters. That is the
/// whole design rule for this screen - if the app doesn't already know it, the profile doesn't claim it.
///
/// Badges (`AlIslamBadge`, in Achievements.swift) are thresholds ON these numbers, so the cabinet can
/// never claim something the data doesn't support. The one thing that IS stored is the fact that a
/// threshold was crossed - see `AchievementsStore` for why that has to be remembered rather than
/// re-derived.
struct ProfileStats: Equatable {
    // Each group ships with its domain (HAS_ADHAN, HAS_QURAN, HAS_HADITH): Al-Adhan's profile is
    // prayer and dhikr, Al-Quran's reading, library and dhikr, and this file compiles as it is in both.
    #if HAS_ADHAN
    // Prayer - all from the tracker's own engine, so the profile and the tracker can never disagree.
    var prayer = PrayerTrackerStats()
    var todayCovered = 0
    var todayTrackable = 0
    #endif

    #if HAS_QURAN
    // Quran
    var khatmCompleted = 0
    var khatmTotal = 0
    /// nil when no reading plan is running - the plan ring is then simply absent rather than zeroed.
    var planStreak: Int?
    var planDoneToday = 0
    var planTarget = 0
    var surahsOpened = 0
    /// Surahs whose every ayah is marked in the khatm set - "finished", not merely visited.
    var surahsCompleted = 0
    var totalOpens = 0
    var totalPlays = 0
    var mostReadSurah: (id: Int, count: Int)?
    var mostPlayedSurah: (id: Int, count: Int)?

    // Library
    var bookmarks = 0
    var notes = 0
    var highlights = 0
    var highlightsByColor: [AyahHighlightColor: Int] = [:]
    var favoriteSurahs = 0
    var favoriteReciters = 0
    #endif

    #if HAS_HADITH
    // Hadith
    var hadithBooksStarted = 0
    var hadithBookmarks = 0
    var hadithFavoriteBooks = 0
    #endif

    // Dhikr
    /// Lifetime count (never lowered by a reset), today's count, and the day streaks.
    var dhikrTotal = 0
    var dhikrToday = 0
    var dhikrStreak = 0
    var dhikrBestStreak = 0
    var dhikrActiveDays = 0

    #if HAS_QURAN
    /// Distinct highlight colors the reader has actually reached for.
    var highlightColorsUsed: Int {
        highlightsByColor.reduce(0) { $0 + ($1.value > 0 ? 1 : 0) }
    }

    var khatmFraction: Double {
        khatmTotal > 0 ? min(1, Double(khatmCompleted) / Double(khatmTotal)) : 0
    }

    var planFraction: Double {
        planTarget > 0 ? min(1, Double(planDoneToday) / Double(planTarget)) : 0
    }
    #endif

    #if HAS_ADHAN
    var todayPrayerFraction: Double {
        todayTrackable > 0 ? min(1, Double(todayCovered) / Double(todayTrackable)) : 0
    }

    /// Prayer coverage across every countable day - the honest denominator (exempt days are excluded by
    /// the tracker engine, so a paused stretch neither helps nor hurts this).
    var prayerCoverageFraction: Double {
        let possible = prayer.trackedDays * Settings.canonicalObligatoryPrayers.count
        return possible > 0 ? min(1, Double(prayer.totalPrayed) / Double(possible)) : 0
    }
    #endif

    static func == (l: ProfileStats, r: ProfileStats) -> Bool {
        var same = l.dhikrTotal == r.dhikrTotal && l.dhikrToday == r.dhikrToday && l.dhikrStreak == r.dhikrStreak &&
            l.dhikrBestStreak == r.dhikrBestStreak && l.dhikrActiveDays == r.dhikrActiveDays
        #if HAS_ADHAN
        same = same && l.prayer == r.prayer &&
            l.todayCovered == r.todayCovered && l.todayTrackable == r.todayTrackable
        #endif
        #if HAS_QURAN
        same = same &&
            l.khatmCompleted == r.khatmCompleted && l.khatmTotal == r.khatmTotal &&
            l.planStreak == r.planStreak && l.planDoneToday == r.planDoneToday && l.planTarget == r.planTarget &&
            l.surahsOpened == r.surahsOpened && l.surahsCompleted == r.surahsCompleted &&
            l.totalOpens == r.totalOpens && l.totalPlays == r.totalPlays &&
            l.mostReadSurah?.id == r.mostReadSurah?.id && l.mostReadSurah?.count == r.mostReadSurah?.count &&
            l.mostPlayedSurah?.id == r.mostPlayedSurah?.id && l.mostPlayedSurah?.count == r.mostPlayedSurah?.count &&
            l.bookmarks == r.bookmarks && l.notes == r.notes && l.highlights == r.highlights &&
            l.highlightsByColor == r.highlightsByColor &&
            l.favoriteSurahs == r.favoriteSurahs && l.favoriteReciters == r.favoriteReciters
        #endif
        #if HAS_HADITH
        same = same &&
            l.hadithBooksStarted == r.hadithBooksStarted && l.hadithBookmarks == r.hadithBookmarks &&
            l.hadithFavoriteBooks == r.hadithFavoriteBooks
        #endif
        return same
    }

    /// Cache slot for `current(settings:quranData:)`, keyed by a stamp of everything the stats derive
    /// from - the same shape `Settings.trackerStats` uses, and for the same reason: `ProfileSettingsRow`
    /// sits in the Settings list and would otherwise re-derive all of this on every body pass of that
    /// tab, walking the surah maps and the bookmark list each time.
    @MainActor
    private static var cache: (stamp: Int, surahCount: Int, hadith: Int, dhikr: Int, stats: ProfileStats)?

    /// The memoized entry point. Call this, not `compute`, from view code.
    #if HAS_QURAN
    @MainActor
    static func current(settings: Settings, quranData: QuranData) -> ProfileStats {
        current(settings: settings, surahCount: quranData.quran.count) { compute(settings: settings, quranData: quranData) }
    }
    #else
    /// No Quran in this app: the surah count in the key stays 0.
    @MainActor
    static func current(settings: Settings) -> ProfileStats {
        current(settings: settings, surahCount: 0) { compute(settings: settings) }
    }
    #endif

    /// The memo itself. `surahCount` is part of the key because the Quran packs load after the first pass.
    @MainActor
    private static func current(settings: Settings, surahCount: Int, compute: () -> ProfileStats) -> ProfileStats {
        #if HAS_HADITH
        // The last-read table loads lazily and only the Hadith tab used to trigger it - without this,
        // a profile opened before the Hadith tab counted zero "books started" (and the Hadith Reader
        // badge read unearned) until the user happened to visit that tab. Deferred a runloop because
        // `current` runs inside a body pass and `loadLastRead()` publishes on a store the Hadith tab
        // observes - loading inline would be a mid-update publish. The stamp below sees the loaded
        // count on the very next pass, so at worst the first frame ever shows the pre-load zeros.
        if HadithStore.shared.lastReadByBook.isEmpty {
            DispatchQueue.main.async { HadithStore.shared.loadLastRead() }
        }

        // The hadith and tasbih stores are separate objects with their own storage, so they get their
        // own cheap component in the key rather than being folded into `profileStatsStamp`.
        let hadithStamp = HadithUserData.shared.bookmarks.count
            &+ (HadithUserData.shared.favoriteSlugs.count &* 1_000)
            &+ (HadithStore.shared.lastReadByBook.count &* 1_000_000)
        #else
        let hadithStamp = 0
        #endif
        let dhikrStamp = TasbihCounters.shared.lifetimeCount &+ TasbihCounters.shared.currentStreak &* 1_000_003
        let stamp = settings.profileStatsStamp

        if let cached = cache,
           cached.stamp == stamp,
           cached.surahCount == surahCount,
           cached.hadith == hadithStamp,
           cached.dhikr == dhikrStamp {
            return cached.stats
        }

        let stats = compute()
        cache = (stamp, surahCount, hadithStamp, dhikrStamp, stats)
        return stats
    }

    /// Every number but the Quran's: the prayer tracker, the hadith stores and the tasbih counters.
    @MainActor
    static func compute(settings: Settings) -> ProfileStats {
        var stats = ProfileStats()

        #if HAS_ADHAN
        // Prayer
        stats.prayer = settings.trackerStats
        let slots = settings.trackableSlots(for: Date())
        stats.todayTrackable = slots.isEmpty
            ? Settings.canonicalObligatoryPrayers.count
            : Set(slots.flatMap { Settings.canonicalCoverage(of: $0.nameTransliteration) }).count
        stats.todayCovered = settings.coveredCanonicalPrayers(on: Date()).count

        #endif

        #if HAS_HADITH
        // Hadith
        let hadith = HadithUserData.shared
        stats.hadithBookmarks = hadith.bookmarks.count
        stats.hadithFavoriteBooks = hadith.favoriteSlugs.count
        stats.hadithBooksStarted = HadithStore.shared.lastReadByBook.count

        #endif

        // Dhikr
        let tasbih = TasbihCounters.shared
        stats.dhikrTotal = tasbih.lifetimeCount
        stats.dhikrToday = tasbih.todayCount
        stats.dhikrStreak = tasbih.currentStreak
        stats.dhikrBestStreak = tasbih.bestStreak
        stats.dhikrActiveDays = tasbih.activeDayCount

        return stats
    }

    #if HAS_QURAN
    /// The Quran's numbers on top of `compute(settings:)`: the khatm, the plan, the surah counters and
    /// the library.
    @MainActor
    static func compute(settings: Settings, quranData: QuranData) -> ProfileStats {
        var stats = compute(settings: settings)

        // Quran. The khatm set is Hafs-only (its keys are Hafs ayah numbers), so a reader on another
        // riwayah gets a khatm card that honestly reads zero rather than a number computed against
        // the wrong ayah count.
        let surahs = quranData.quran
        // The planner already memoizes this on the surah count - reuse it rather than re-summing 114
        // surahs here, so the two screens also can never disagree about what "the whole Quran" is.
        stats.khatmTotal = QuranPlannerMath.totalAyahs(quran: surahs)
        stats.khatmCompleted = settings.khatmTotalCompleted(in: surahs)

        if var plan = settings.quranPlan {
            // Read-only mirror of `settleQuranPlan`'s day rollover, applied to a LOCAL copy. The real
            // settle runs from the Quran tab - if the profile is opened first on a new day, the stored
            // plan's "today" is still yesterday, and reading it raw counted yesterday's ayahs as
            // today's and measured the target against a stale morning total. Mutating the stored plan
            // from here instead would mean writing (and publishing) mid-body-pass, so the copy rolls
            // and the store stays untouched.
            let todayKey = QuranPlan.dayKey(for: Date())
            if plan.dayKey != todayKey {
                var history = plan.history ?? [:]
                history[plan.dayKey] = max(0, stats.khatmCompleted - plan.dayStartCompleted)
                plan.history = history
                plan.dayKey = todayKey
                plan.dayStartCompleted = stats.khatmCompleted
            }

            let doneToday = max(0, stats.khatmCompleted - plan.dayStartCompleted)
            stats.planDoneToday = doneToday
            stats.planTarget = QuranPlannerMath.todayTarget(
                plan: plan,
                totalAyahs: stats.khatmTotal,
                dayStartCompleted: plan.dayStartCompleted
            )
            stats.planStreak = QuranPlannerMath.streak(plan: plan, doneToday: doneToday)
        }

        // Both maps decoded ONCE - `surahOpenCount(_:)` decodes its JSON per call, so asking it per
        // surah would be 228 decodes for one pass of this screen.
        let openCounts = settings.allSurahOpenCounts
        let playCounts = settings.allSurahPlayCounts

        for surah in surahs {
            let opens = openCounts[surah.id] ?? 0
            let plays = playCounts[surah.id] ?? 0
            if opens > 0 {
                stats.surahsOpened += 1
                stats.totalOpens += opens
                if opens > (stats.mostReadSurah?.count ?? 0) {
                    stats.mostReadSurah = (surah.id, opens)
                }
            }
            // Reads the same per-surah cache the khatm UI does, so "finished" here means exactly what
            // a filled surah row means over in the reader.
            if settings.khatmCompletedCount(for: surah) >= surah.numberOfAyahs {
                stats.surahsCompleted += 1
            }
            if plays > 0 {
                stats.totalPlays += plays
                if plays > (stats.mostPlayedSurah?.count ?? 0) {
                    stats.mostPlayedSurah = (surah.id, plays)
                }
            }
        }

        // Library
        let bookmarks = settings.bookmarkedAyahs
        stats.bookmarks = bookmarks.count
        stats.notes = bookmarks.filter { $0.hasNote }.count
        for bookmark in bookmarks {
            guard let color = bookmark.highlight else { continue }
            stats.highlights += 1
            stats.highlightsByColor[color, default: 0] += 1
        }
        stats.favoriteSurahs = settings.favoriteSurahs.count
        stats.favoriteReciters = settings.favoriteReciterIDs.count

        return stats
    }
    #endif
}

// MARK: - Entry point

/// The Settings row that opens the profile. Carries live numbers in its caption so the row itself is
/// worth looking at - a streak and a khatm percentage answer "how am I doing" without a tap.
struct ProfileSettingsRow: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    #if HAS_QURAN
    @ObservedObject private var quranData = QuranData.shared
    #endif
    #if HAS_HADITH
    /// Observed so the deferred `loadLastRead()` (see `ProfileStats.current`) re-renders this row when
    /// the count lands - without a subscription the caption's badge tally would stay stale until some
    /// unrelated settings publish happened by.
    @ObservedObject private var hadithStore = HadithStore.shared
    #endif
    /// Observed so a badge unlocked elsewhere in the app bumps the caption's tally immediately.
    @ObservedObject private var achievements = AchievementsStore.shared

    private var stats: ProfileStats {
        #if HAS_QURAN
        ProfileStats.current(settings: settings, quranData: quranData)
        #else
        ProfileStats.current(settings: settings)
        #endif
    }

    private func caption(_ stats: ProfileStats) -> String {
        var parts: [String] = []
        #if HAS_ADHAN
        if stats.prayer.currentStreak > 0 {
            parts.append(String(localized: "\(stats.prayer.currentStreak)-day streak"))
        }
        #elseif HAS_QURAN
        // No prayer tracker: the reading plan's streak is the one streak this app keeps.
        if let streak = stats.planStreak, streak > 0 {
            parts.append(String(localized: "\(streak)-day streak"))
        }
        #endif
        #if HAS_QURAN
        if stats.khatmCompleted > 0 {
            parts.append(String(localized: "\(Int((stats.khatmFraction * 100).rounded()))% of the Quran"))
        }
        #elseif HAS_ADHAN
        if stats.prayer.totalPrayed > 0 {
            parts.append(String(localized: "\(stats.prayer.totalPrayed) prayers marked"))
        }
        #endif
        let earned = achievements.unlockedCount(stats)
        if earned > 0 {
            parts.append(earned == 1 ? String(localized: "1 badge") : String(localized: "\(earned) badges"))
        }
        // Nothing recorded yet: say what the screen is FOR rather than showing three zeros.
        // Joined through the catalog: a middle dot beside Arabic-Indic digits reads as a zero ("٠").
        #if HAS_ADHAN && HAS_QURAN
        let empty = String(localized: "Your prayers, reading, and badges")
        #elseif HAS_QURAN
        let empty = String(localized: "Your reading and badges")
        #else
        let empty = String(localized: "Your prayers and badges")
        #endif
        return parts.isEmpty ? empty
            : parts.dropFirst().reduce(parts[0]) { String(localized: "\($0) · \($1)") }
    }

    var body: some View {
        let stats = stats

        NavigationLink(destination: LazyDestination { ProfileView() }) {
            HStack(spacing: 12) {
                AccentIconChip(systemImage: "person.crop.circle.fill", size: 38)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Your Progress")
                        .font(.headline)
                        .foregroundColor(.primary)

                    // Wraps rather than shrinking, then cutting (Abu, 2026-12-10: "it's chopped").
                    Text(caption(stats))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 4)
        }
        .tint(settings.accentColor.color)
    }
}

// MARK: - Profile screen

struct ProfileView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    #if HAS_QURAN
    @ObservedObject private var quranData = QuranData.shared
    #endif
    /// Observed so a count tapped on the tasbih screen is reflected the next time this one appears.
    @ObservedObject private var tasbih = TasbihCounters.shared
    #if HAS_HADITH
    @ObservedObject private var hadithUserData = HadithUserData.shared
    /// See `ProfileSettingsRow` - the deferred last-read load must be able to re-render this screen.
    @ObservedObject private var hadithStore = HadithStore.shared
    #endif
    @ObservedObject private var achievements = AchievementsStore.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Opens at the achievements, the last card: what a Stats page's View All beside its badges asks for.
    var landsOnAchievements = false

    @State private var selectedBadge: AlIslamBadge?
    @State private var badgeFilter: BadgeFilter = .all

    /// Once a visit: coming back from a page it opened must not throw the reader down again.
    @State private var landed = false

    private static let achievementsCard = "achievements"

    /// The cabinet is large enough now that "what am I close to?" is a different question from "what
    /// have I done?", and one wall of tiles answers neither well.
    private enum BadgeFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case unlocked = "Earned"
        case locked = "In Progress"

        var id: String { rawValue }

        var title: String {
            switch self {
            case .all: return String(localized: "All")
            case .unlocked: return String(localized: "Earned")
            case .locked: return String(localized: "In Progress")
            }
        }
    }

    private var stats: ProfileStats {
        #if HAS_QURAN
        ProfileStats.current(settings: settings, quranData: quranData)
        #else
        ProfileStats.current(settings: settings)
        #endif
    }

    var body: some View {
        let stats = stats

        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: 16) {
                RingHero(stats: stats)
                #if HAS_ADHAN
                streakStrip(stats)
                #endif
                ActivityDashboardCard()
                #if HAS_ADHAN
                prayerCard(stats)
                #endif
                #if HAS_QURAN
                quranCard(stats)
                libraryCard(stats)
                #endif
                #if HAS_HADITH
                hadithCard(stats)
                #endif
                dhikrCard(stats)
                badgesSection(stats)
                    .id(Self.achievementsCard)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .heldToReadingColumn()
        }
        .onAppear {
            guard landsOnAchievements, !landed else { return }
            landed = true
            // The cards are laid out a turn after they appear.
            DispatchQueue.main.async { proxy.scrollTo(Self.achievementsCard, anchor: .top) }
        }
        }
        .sheetNowPlayingBar()
        .navigationTitle("Your Progress")
        .navigationBarTitleDisplayMode(.inline)
        .accentWashedBackground()
        .sheet(item: $selectedBadge) { badge in
            BadgeDetailSheet(badge: badge, stats: stats)
        }
    }

    // MARK: Cards

    #if HAS_ADHAN
    /// The three are equals: they shrink together, then stand one under another, never one label
    /// smaller than the rest (Abu, 2026-12-10: "it's chopped").
    private func streakStrip(_ stats: ProfileStats) -> some View {
        ShrinkTogether {
            SummaryTileGrid(columns: 3, spacing: 10) { streakStats(stats) }
        } fallback: {
            SummaryTileGrid(columns: 1, spacing: 10) { streakStats(stats) }
        }
    }

    @ViewBuilder
    private func streakStats(_ stats: ProfileStats) -> some View {
        miniStat("\(stats.prayer.currentStreak)".localizedDigits, String(localized: "Current"), systemImage: "flame.fill",
                 spoken: String(localized: "Current prayer streak"))
        miniStat("\(stats.prayer.bestStreak)".localizedDigits, String(localized: "Best"), systemImage: "trophy.fill",
                 spoken: String(localized: "Best prayer streak"))
        miniStat("\(stats.prayer.perfectDays)".localizedDigits, String(localized: "Perfect days"), systemImage: "checkmark.seal.fill",
                 spoken: String(localized: "Perfect days"))
    }

    private func prayerCard(_ stats: ProfileStats) -> some View {
        ProfileCard(title: String(localized: "Prayer"), systemImage: "safari.fill") {
            statRow(String(localized: "Prayers marked"), value: formatted(stats.prayer.totalPrayed))
            if stats.prayer.totalPrayed > 0 {
                // The share of marked prayers recorded as on time (a late prayer is still prayed, so
                // it stays in "marked" and only moves this percentage).
                statRow(String(localized: "Prayed on time"), value: Int((stats.prayer.onTimeFraction * 100).rounded()).formatted(.percent))
            }
            statRow(String(localized: "Days tracked"), value: formatted(stats.prayer.trackedDays))
            statRow(String(localized: "Coverage"), value: Int((stats.prayerCoverageFraction * 100).rounded()).formatted(.percent))
            if stats.prayer.exemptDayCount > 0 {
                // Named, not hidden: an exempt day is a deliberate pause, and the screen should show
                // that those days were excluded rather than leaving the user to wonder why the
                // denominator looks short.
                statRow(String(localized: "Exempt days"), value: formatted(stats.prayer.exemptDayCount))
            }
            if let since = stats.prayer.trackingSince {
                statRow(String(localized: "Tracking since"), value: since.formatted(date: .abbreviated, time: .omitted))
            }
        }
    }
    #endif

    #if HAS_QURAN
    private func quranCard(_ stats: ProfileStats) -> some View {
        ProfileCard(title: String(localized: "Quran"), systemImage: "character.book.closed.ar") {
            statRow(String(localized: "Ayahs read"), value: String(localized: "\(formatted(stats.khatmCompleted)) of \(formatted(stats.khatmTotal))"))
            if let streak = stats.planStreak {
                statRow(String(localized: "Plan streak"), value: streak == 1 ? String(localized: "1 day") : String(localized: "\(formatted(streak)) days"))
                statRow(String(localized: "Today's target"), value: String(localized: "\(formatted(stats.planDoneToday)) of \(formatted(stats.planTarget))"))
            }
            statRow(String(localized: "Surahs opened"), value: formatted(stats.surahsOpened))
            if let most = stats.mostReadSurah, let surah = quranData.surah(most.id) {
                statRow(String(localized: "Most read"), value: mostLine(surah, count: most.count))
            }
            statRow(String(localized: "Surahs played"), value: formatted(stats.totalPlays))
            if let most = stats.mostPlayedSurah, let surah = quranData.surah(most.id) {
                statRow(String(localized: "Most played"), value: mostLine(surah, count: most.count))
            }
        }
    }

    private func libraryCard(_ stats: ProfileStats) -> some View {
        ProfileCard(title: String(localized: "Library"), systemImage: "bookmark.fill") {
            statRow(String(localized: "Bookmarks"), value: formatted(stats.bookmarks))
            statRow(String(localized: "Notes"), value: formatted(stats.notes))
            statRow(String(localized: "Highlights"), value: formatted(stats.highlights))

            // The highlighter's own breakdown: one dot per color with its count, so the palette the
            // user actually reaches for is visible at a glance.
            if !stats.highlightsByColor.isEmpty {
                HStack(spacing: 10) {
                    ForEach(AyahHighlightColor.allCases) { color in
                        if let count = stats.highlightsByColor[color], count > 0 {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(color.color)
                                    .frame(width: 9, height: 9)
                                Text(formatted(count))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundColor(.secondaryOnGlass)
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(color.title) highlights")
                            .accessibilityValue(formatted(count))
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.top, 2)
            }

            statRow(String(localized: "Favorite surahs"), value: formatted(stats.favoriteSurahs))
            statRow(String(localized: "Favorite reciters"), value: formatted(stats.favoriteReciters))
            if !SavedReflectionsStore.shared.items.isEmpty {
                NavigationLink(destination: LazyDestination { SavedReflectionsView() }) {
                    HStack {
                        Text("Saved reflections")
                            .font(.subheadline)
                        Spacer()
                        Text(formatted(SavedReflectionsStore.shared.items.count))
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundColor(.secondaryOnGlass)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }
    #endif

    #if HAS_HADITH
    private func hadithCard(_ stats: ProfileStats) -> some View {
        ProfileCard(title: String(localized: "Hadith"), systemImage: "text.book.closed.fill") {
            statRow(String(localized: "Books started"), value: formatted(stats.hadithBooksStarted))
            statRow(String(localized: "Bookmarks"), value: formatted(stats.hadithBookmarks))
            statRow(String(localized: "Favorite books"), value: formatted(stats.hadithFavoriteBooks))
        }
    }
    #endif

    private func dhikrCard(_ stats: ProfileStats) -> some View {
        ProfileCard(title: String(localized: "Dhikr"), systemImage: "circle.hexagonpath.fill") {
            statRow(String(localized: "Counted on the tasbih"), value: formatted(stats.dhikrTotal))
            statRow(String(localized: "Counted today"), value: formatted(stats.dhikrToday))
            statRow(String(localized: "Day streak"), value: stats.dhikrStreak == 1 ? String(localized: "1 day") : String(localized: "\(formatted(stats.dhikrStreak)) days"))
            statRow(String(localized: "Best streak"), value: stats.dhikrBestStreak == 1 ? String(localized: "1 day") : String(localized: "\(formatted(stats.dhikrBestStreak)) days"))
            statRow(String(localized: "Days with dhikr"), value: formatted(stats.dhikrActiveDays))
        }
    }

    private func badgesSection(_ stats: ProfileStats) -> some View {
        let unlockedCount = achievements.unlockedCount(stats)

        return ProfileCard(title: String(localized: "Achievements"), systemImage: "rosette",
                           trailing: String(localized: "\(unlockedCount) of \(AlIslamBadge.allCases.count)")) {
            // The whole cabinet at a glance: one thin accent bar under the header, so "how far along
            // am I overall" is answered before any scrolling through the families.
            ProgressView(value: Double(unlockedCount), total: Double(AlIslamBadge.allCases.count))
                .progressViewStyle(.linear)
                .tint(settings.accentColor.color)
                .padding(.bottom, 2)
                // The header already says "1 of 83"; spoken, the bar was a bare "1%".
                .accessibilityHidden(true)

            Picker("Show", selection: $badgeFilter) {
                ForEach(BadgeFilter.allCases) { filter in
                    Text(filter.title).tag(filter)
                }
            }
            .pickerStyle(.segmented)
            .padding(.bottom, 2)

            ForEach(AlIslamBadge.Family.allCases) { family in
                let badges = AlIslamBadge.allCases.filter { $0.family == family }
                let familyUnlocked = achievements.unlockedCount(in: family, stats)
                let shown = badges.filter { badge in
                    switch badgeFilter {
                    case .all:      return true
                    case .unlocked: return achievements.isUnlocked(badge, stats)
                    case .locked:   return !achievements.isUnlocked(badge, stats)
                    }
                }

                // A family with nothing matching the filter drops out entirely rather than leaving a
                // header over an empty grid.
                if !shown.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(family.title.localizedUppercase)
                                .font(.caption2.weight(.semibold))
                                .foregroundColor(.secondaryOnGlass)

                            Spacer()

                            Text("\(familyUnlocked)/\(badges.count)")
                                .font(.caption2.weight(.semibold).monospacedDigit())
                                .foregroundStyle(familyUnlocked == badges.count ? AnyShapeStyle(settings.accentColor.color) : AnyShapeStyle(Color.secondaryOnGlass))
                        }
                        .padding(.top, 4)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(family.title)
                        .accessibilityValue("\(familyUnlocked) of \(badges.count) earned")
                        .accessibilityAddTraits(.isHeader)

                        // Two across at the accessibility sizes, where a third of the card left a
                        // name a few letters a line.
                        SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 2 : 3,
                                        wide: dynamicTypeSize.isAccessibilitySize ? nil : WideColumns(6, tile: 110), spacing: 8) {
                            ForEach(shown) { badge in
                                BadgeButton(badge: badge, stats: stats) { selectedBadge = badge }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: Row primitives

    /// The value beside its name while both fit whole, under it when they don't: it used to shrink and
    /// then cut (Abu, 2026-12-10: "it's chopped").
    private func statRow(_ title: String, value: String) -> some View {
        BesideOrBelow {
            Text(title)
                .font(.subheadline)
                .foregroundColor(.secondaryOnGlass)
        } value: {
            Text(value)
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundColor(.primary)
        }
        .accessibilityElement(children: .combine)
    }

    /// `spoken` names the stat for VoiceOver, which read the icon ("Trophy Cup, Filled") and then every
    /// value in the strip before any of the labels.
    private func miniStat(_ value: String, _ label: String, systemImage: String, spoken: String) -> some View {
        VStack(spacing: 3) {
            Image(systemName: systemImage)
                .font(.caption)
                .foregroundStyle(settings.accentColor.color)

            Text(value)
                .font(.title3.weight(.bold).monospacedDigit())
                .foregroundColor(.primary)

            // Its own size, never shrunk: the strip shrinks or reflows as a whole (`streakStrip`).
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondaryOnGlass)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        // Every tile of a grid row its row's height, the contents from the top.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, 10)
        .contentSurface(rectangle: true, interactive: false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityValue(value)
    }

    private func formatted(_ value: Int) -> String {
        value.formatted(.number)
    }

    #if HAS_QURAN
    /// "Al-Baqarah · 12×": one whole phrase from the catalog, so Arabic can name the count its own way
    /// (a "·" beside Arabic-Indic digits reads as a zero), with the surah's Arabic name there.
    private func mostLine(_ surah: Surah, count: Int) -> String {
        String(localized: "\(surah.displayName) · \(count)×")
    }
    #endif
}

// MARK: - Hero

/// Concentric rings: today's prayers, the khatm, and - when a reading plan is running - today's quota.
/// The plan ring is drawn only when a plan exists; an always-present ring stuck at zero would read as
/// failure rather than as "you haven't set one up".
///
/// The app deliberately ships ONE accent (accent1/accent2 both resolve to it today - see `AccentColor`),
/// so the rings are separated by weight rather than by hue: outermost is full accent, and each ring
/// inward steps down in opacity. That keeps the hero on-palette under any accent the user picks,
/// including a custom one, instead of inventing colors the rest of the app never uses.
private struct RingHero: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let stats: ProfileStats

    /// Rings sweep in from zero each time the screen appears - the fill IS the story here, and the
    /// half-second sweep is what makes it read as progress rather than as static decoration.
    @State private var appeared = false

    private var rings: [(fraction: Double, color: Color, label: String, value: String)] {
        let accent = settings.accentColor.color
        // Numbers in the interface's digits and its percent sign ("٣/٥", "٥٢٪" in Arabic): a plain
        // interpolation drew Western digits beside the Arabic-Indic ones around them.
        func count(_ value: Int) -> String { value.formatted(.number.grouping(.never)) }
        var list: [(Double, Color, String, String)] = []
        #if HAS_ADHAN
        list.append((stats.todayPrayerFraction, accent, String(localized: "Today"),
                     "\(count(stats.todayCovered))/\(count(stats.todayTrackable))"))
        #endif
        #if HAS_QURAN
        // The outermost ring is the full accent: the khatm takes it where there is no prayer ring (Al-Quran).
        list.append((stats.khatmFraction, list.isEmpty ? accent : settings.accentColor.accent2.opacity(0.75),
                     String(localized: "Quran"), Int((stats.khatmFraction * 100).rounded()).formatted(.percent)))
        if stats.planTarget > 0 {
            list.append((stats.planFraction, accent.opacity(0.5), String(localized: "Plan"),
                         "\(count(stats.planDoneToday))/\(count(stats.planTarget))"))
        }
        #elseif HAS_ADHAN
        // No Quran (Al-Adhan): lifetime prayer coverage takes the khatm's ring.
        list.append((stats.prayerCoverageFraction, settings.accentColor.accent2.opacity(0.75), String(localized: "Coverage"),
                     Int((stats.prayerCoverageFraction * 100).rounded()).formatted(.percent)))
        #endif
        return list.map { (fraction: $0.0, color: $0.1, label: $0.2, value: $0.3) }
    }

    var body: some View {
        let rings = rings

        VStack(spacing: 12) {
            ZStack {
                ForEach(Array(rings.enumerated()), id: \.offset) { index, ring in
                    let inset = CGFloat(index) * 22
                    Ring(fraction: appeared ? ring.fraction : 0, color: ring.color, delay: Double(index) * 0.1)
                        .padding(inset)
                }

                // The hole the rings leave is real estate - a quiet on-palette centerpiece keeps the
                // hero from reading as an unfinished donut chart, without inventing another number.
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(settings.accentColor.color.opacity(0.85))
                    .accessibilityHidden(true)
            }
            .frame(width: 150, height: 150)
            .placedAsOnePiece()
            .padding(.top, 4)
            .fillOnceSettled($appeared)

            HStack(spacing: 16) {
                ForEach(Array(rings.enumerated()), id: \.offset) { _, ring in
                    VStack(spacing: 2) {
                        Text(ring.value)
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(ring.color)
                        Text(ring.label)
                            .font(.caption2)
                            .foregroundColor(.secondaryOnGlass)
                    }
                    // "Today, 3 of 5", where the columns read every value before any label.
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(ring.label)
                    .accessibilityValue(ring.value.replacingOccurrences(of: "/", with: String(localized: " of ")))
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .contentSurface(rectangle: true, interactive: false)
    }

    private struct Ring: View {
        let fraction: Double
        let color: Color
        var delay: Double = 0

        var body: some View {
            ZStack {
                Circle()
                    .stroke(color.opacity(0.18), lineWidth: 9)

                // Nothing drawn at zero: a round line cap on an empty trim is a stray dot at the top of
                // the track, which on a fresh install reads as a rendering glitch. Hidden rather than
                // left out, so the ring is there to sweep when its fraction arrives.
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(
                        LinearGradient(colors: [color.opacity(0.75), color],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        style: StrokeStyle(lineWidth: 9, lineCap: .round)
                    )
                    .ringFromTop()
                    // The stagger makes the three rings land as a cascade rather than one blob.
                    .animation(.easeOut(duration: 0.55).delay(delay), value: fraction)
                    .opacity(fraction > 0 ? 1 : 0)
            }
        }
    }
}

// MARK: - Card chrome

private struct ProfileCard<Content: View>: View {
    private let settings = Settings.shared
    let title: String
    let systemImage: String
    var trailing: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                AccentIconChip(systemImage: systemImage, size: 24)

                Text(title)
                    .font(.headline)

                Spacer()

                if let trailing {
                    Text(trailing)
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundColor(.secondaryOnGlass)
                }
            }
            .padding(.bottom, 2)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .contentSurface(rectangle: true, interactive: false)
    }
}

// MARK: - Badge tiles

/// A badge's tile as a button, the same on Your Progress and on a tab's Stats page (TabProgress.swift).
struct BadgeButton: View {
    @ObservedObject private var achievements = AchievementsStore.shared
    let badge: AlIslamBadge
    let stats: ProfileStats
    let action: () -> Void

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            BadgeTile(badge: badge, stats: stats)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(badge.title)
        .accessibilityValue(spokenValue)
    }

    /// "Earned", or the receipt in the badge's own unit ("3 of 7") for one still in progress.
    private var spokenValue: String {
        if achievements.isUnlocked(badge, stats) { return String(localized: "Earned") }
        let (value, goal) = badge.progress(stats)
        return String(localized: "\(value.formatted(.number)) of \(goal.formatted(.number))")
    }
}

private struct BadgeTile: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var achievements = AchievementsStore.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Three lines of the title at the reader's text size, so every tile's bar sits on one line. Two
    /// fixed 26 pt lines shrank the longest names ("A Hundred Thousand Remembrances") to about 8 pt,
    /// and cut the second line off from xxxLarge up.
    @ScaledMetric(relativeTo: .caption2) private var titleHeight: CGFloat = 40
    let badge: AlIslamBadge
    let stats: ProfileStats

    var body: some View {
        let earned = achievements.isUnlocked(badge, stats)
        let tint = earned ? settings.accentColor.color : Color.secondary

        VStack(spacing: 5) {
            Image(systemName: badge.systemImage)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(earned ? .white : Color.secondary)
                .frame(width: 38, height: 38)
                .background(
                    Circle().fill(
                        earned
                        ? AnyShapeStyle(LinearGradient(
                            colors: [tint.opacity(0.95), tint.opacity(0.6)],
                            startPoint: .topLeading, endPoint: .bottomTrailing))
                        : AnyShapeStyle(Color.secondary.opacity(0.14))
                    )
                )
                // The soft accent glow is what separates "earned" from "colored in" at a glance.
                .shadow(color: earned ? tint.opacity(0.35) : .clear, radius: 5, y: 2)
                // A locked tile dims its icon and bar, never its name: fading the whole tile took
                // the grey title to 2.4:1 on the glass.
                .opacity(earned ? 1 : 0.75)
                // The button speaks the badge (`badgeSpokenValue`); its parts only lent it stray
                // traits: the seal's "selected", the bar's "updates frequently".
                .accessibilityHidden(true)

            Text(badge.title)
                .font(.caption2.weight(.medium))
                .foregroundColor(earned ? .primary : .secondaryOnGlass)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 0.7 : 0.9)
                .frame(height: titleHeight, alignment: .top)

            // A locked tile earns its place by showing the distance left; an earned one has nothing
            // left to say, so the bar is dropped rather than pinned full.
            if !earned {
                ProgressView(value: badge.fraction(stats))
                    .progressViewStyle(.linear)
                    .tint(settings.accentColor.color.opacity(0.7))
                    .frame(height: 3)
                    .opacity(0.75)
                    .accessibilityHidden(true)
            } else {
                // The bar's room kept, empty, so an earned tile stands as tall as a locked one beside
                // it (Abu, 2026-12-07: tiles in one row the same height).
                Color.clear
                    .frame(height: 3)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, 10)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.primary.opacity(earned ? 0.06 : 0.03))
        )
        // A hairline of accent frames the earned tiles - locked ones stay borderless so the cabinet
        // reads as a field of quiet grey with the earned work lit up.
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(settings.accentColor.color.opacity(earned ? 0.28 : 0), lineWidth: 1)
        )
        .overlay(alignment: .topTrailing) {
            if earned {
                Image(systemName: "checkmark.seal.fill")
                    .font(.caption2)
                    .foregroundStyle(settings.accentColor.color)
                    .padding(5)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct BadgeDetailSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var achievements = AchievementsStore.shared
    @Environment(\.dismiss) private var dismiss

    let badge: AlIslamBadge
    let stats: ProfileStats

    /// Same appear-sweep as the profile hero: the ring around the badge fills from zero when the
    /// sheet opens, so the distance (or the completed lap) is watched rather than merely stated.
    @State private var appeared = false

    var body: some View {
        let earned = achievements.isUnlocked(badge, stats)
        let (value, goal) = badge.progress(stats)
        let tint = earned ? settings.accentColor.color : Color.secondary

        SheetNavigationContainer {
            VStack(spacing: 16) {
                ZStack {
                    Circle()
                        .stroke(settings.accentColor.color.opacity(0.15), lineWidth: 6)
                        .frame(width: 118, height: 118)

                    // Full lap when earned, partial when not - one shape tells both stories. An
                    // earned badge is pinned full even if the underlying number has since dropped,
                    // so the ring agrees with the seal beneath it.
                    Circle()
                        .trim(from: 0, to: appeared ? (earned ? 1 : badge.fraction(stats)) : 0)
                        .stroke(
                            settings.accentColor.color,
                            style: StrokeStyle(lineWidth: 6, lineCap: .round)
                        )
                        .ringFromTop()
                        .frame(width: 118, height: 118)
                        .animation(.easeOut(duration: 0.6), value: appeared)
                        // An empty trim's round cap is a stray dot, so nothing is drawn at zero.
                        .opacity(appeared && (earned || badge.fraction(stats) > 0) ? 1 : 0)

                    Image(systemName: badge.systemImage)
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundStyle(earned ? .white : Color.secondary)
                        .frame(width: 92, height: 92)
                        .accessibilityHidden(true)
                        .background(
                            Circle().fill(
                                earned
                                ? AnyShapeStyle(LinearGradient(
                                    colors: [tint.opacity(0.95), tint.opacity(0.6)],
                                    startPoint: .topLeading, endPoint: .bottomTrailing))
                                : AnyShapeStyle(Color.secondary.opacity(0.14))
                            )
                        )
                        .shadow(color: earned ? tint.opacity(0.35) : .clear, radius: 8, y: 3)
                }
                .placedAsOnePiece()
                .padding(.top, 20)
                .fillOnceSettled($appeared)

                VStack(spacing: 6) {
                    Text(badge.family.title.localizedUppercase)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(settings.accentColor.color)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(settings.accentColor.color.opacity(0.12)))

                    Text(badge.title)
                        .font(.title3.weight(.bold))

                    Text(badge.detail.localizedDigits)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: 6) {
                    if earned {
                        // The date is shown only when the ledger actually recorded one. Badges
                        // adopted at the seed (earned before the ledger existed) carry no date, and
                        // the sheet stays silent rather than dating them to the upgrade.
                        if let date = achievements.unlockDate(badge) {
                            Label("Earned \(date.formatted(date: .abbreviated, time: .omitted))",
                                  systemImage: "checkmark.seal.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(settings.accentColor.color)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel("Earned \(date.formatted(date: .abbreviated, time: .omitted))")
                        } else {
                            Label("Earned", systemImage: "checkmark.seal.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(settings.accentColor.color)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel("Earned")
                        }
                    }

                    // The receipt in the badge's own unit, earned or not - "12,405 of 10,000" is
                    // worth seeing even after the seal.
                    Text("\(value.formatted(.number)) of \(goal.formatted(.number))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)

                    // An unlocked badge whose number has since fallen back below the line (a prayer
                    // unmarked, a bookmark deleted) says so instead of letting the two lines
                    // silently contradict each other.
                    if earned, !badge.isEarned(stats) {
                        Text("Kept: once earned, a badge stays earned.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.horizontal, 40)

                Spacer()
            }
            .frame(maxWidth: .infinity)
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
            .accentWashedBackground()
        }
        // Half-height where the API exists; iOS 15 gets the full sheet, which the layout already fits.
        .mediumDetentIfAvailable()
    }
}

private extension View {
    @ViewBuilder
    func mediumDetentIfAvailable() -> some View {
        if #available(iOS 16.0, *) {
            self.presentationDetents([.medium])
        } else {
            self
        }
    }
}

#endif
