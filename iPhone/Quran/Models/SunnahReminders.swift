import SwiftUI
@preconcurrency import UserNotifications

// MARK: - Where a reminder opens

/// Where a tap on a reminder (or its "Open" row) lands in the Quran tab. Encoded into the
/// notification's userInfo as "open", "planner", "surah:67", "ayah:2:285" or "hafs:2:285".
enum QuranOpenTarget: Equatable {
    case tab
    /// The Quran Planner, from its own daily reminder.
    case planner
    case surah(Int)
    /// By the reader's own count: a place the reader left.
    case ayah(Int, Int)
    /// By the Hafs count, as links, themes, articles and the Sunnah's reminders name an ayah, with the last ayah of
    /// a run when it is one. Turned into the reader's number only as it opens (`QuranView.openPendingQuranTarget`): a
    /// link that launches the app comes before the Quran has loaded, when no other count is known yet, and under
    /// Warsh it opened 2:255 for Ayat al-Kursi, two ayahs late (2026-12-25).
    case hafsAyah(Int, Int, through: Int? = nil)

    var encoded: String {
        switch self {
        case .tab: return "open"
        case .planner: return "planner"
        case .surah(let surah): return "surah:\(surah)"
        case .ayah(let surah, let ayah): return "ayah:\(surah):\(ayah)"
        case .hafsAyah(let surah, let ayah, let last): return "hafs:\(surah):\(ayah)" + (last.map { ":\($0)" } ?? "")
        }
    }

    init?(encoded: String) {
        let parts = encoded.split(separator: ":").map(String.init)
        switch parts.first {
        case "open": self = .tab
        case "planner": self = .planner
        case "surah" where parts.count == 2:
            guard let surah = Int(parts[1]) else { return nil }
            self = .surah(surah)
        case "ayah" where parts.count == 3:
            guard let surah = Int(parts[1]), let ayah = Int(parts[2]) else { return nil }
            self = .ayah(surah, ayah)
        case "hafs" where parts.count == 3 || parts.count == 4:
            let numbers = parts.dropFirst().compactMap { Int($0) }
            guard numbers.count == parts.count - 1 else { return nil }
            self = .hafsAyah(numbers[0], numbers[1], through: numbers.count > 2 ? numbers[2] : nil)
        default: return nil
        }
    }
}

/// Where a Reminder of the Day card opens on the Islam (or Hadith) tab.
/// Where a Control Center control lands on the Adhan tab. `tab` is the tab itself (today's prayer
/// times, which is what the tab already opens on); `qibla` raises the compass sheet.
enum AdhanOpenTarget: Equatable {
    case tab
    case qibla
    /// "Pause for Today" on a prayer notification: the tab asks which notifications to pause.
    case pauseNotifications
    /// "Notification Settings" on a prayer notification.
    case notificationSettings
}

/// A narration to open in its book on the Hadith tab: a study sheet's "Open in Book".
struct HadithOpenTarget: Equatable {
    let slug: String
    let idInBook: Int
}

enum IslamOpenTarget: Equatable {
    case hadithTab
    /// The Islam tab itself, nothing pushed: where About You lands someone who is there to learn,
    /// on the Start Here guide.
    case tab
    case duas
    case adhkar
    case names(Int?)
    /// A resource by its `IslamDestination` raw value ("zakahCalculator"): a shared link's landing.
    case resource(String)
    /// One page pushed on the tab: an article, a sunnah, a prophecy (a shared link's landing).
    case page(IslamLinkedPage)
}

/// A page a shared link opens on the Islam tab (AppLink.swift). The tab builds the screen from it.
enum IslamLinkedPage: Hashable {
    /// A Pillars & Beliefs, How-To or Proving Islam article, by its catalog id ("ShahadahView").
    case article(String)
    case sunnah(String)
    case prophecy(String)
    case prophetMiracle(String)
    /// A Miracles of the Quran article, by its slug.
    case miracle(String)
    /// A page of Tajweed Foundations, by its `TajweedTopic` raw value.
    case tajweed(String)
    /// A lesson of the Tajweed Course, by its id.
    case lesson(String)
    /// A lesson of the Grammar Course, by its `ArabicGrammarTopic` raw value.
    case grammar(String)
    /// A page of Grammar Foundations, by its `GrammarFoundation` raw value.
    case foundation(String)
    /// A letter's page in the Arabic Alphabet, by `LetterData.id`.
    case letter(Int)
    /// A page of the Arabic Alphabet or Arabic Practice, by its `ArabicTopic.id`.
    case arabicTopic(String)
}

/// Cross-tab navigation requests. A notification tap arrives in the AppDelegate with no view in
/// hand; it drops the target here, the tab view switches to the Quran tab on the publish, and the
/// Quran tab opens the reader (see `QuranView.openPendingQuranTarget`). `@Published` replays its
/// value to a late subscriber, so a cold launch from a notification still lands.
@MainActor
final class AppNavigation: ObservableObject {
    static let shared = AppNavigation()
    private init() {}

    @Published var pendingQuran: QuranOpenTarget?

    /// The Adhan tab's pending destination. Only the Control Center controls set it today (Abu,
    /// 2026-10-07): `MainTabView` switches to the tab on the publish, and the tab's glance card - which
    /// already computes the Qibla bearing and the distance to Makkah for its own tiles - opens the
    /// matching sheet and clears it, so a control reaches the SAME sheet a tile does rather than a
    /// second copy of it.
    @Published var pendingAdhan: AdhanOpenTarget?

    func openAdhan(_ target: AdhanOpenTarget) {
        pendingAdhan = target
    }

    /// The Islam tab's pending destination: MainTabView switches tabs, IslamView pushes and clears it.
    @Published var pendingIslam: IslamOpenTarget?

    func openIslam(_ target: IslamOpenTarget) {
        pendingIslam = target
    }

    /// The Hadith tab's pending narration (a study sheet's "Open in Book", HadithResolvedList.swift):
    /// MainTabView switches tabs, HadithView opens the book at it and clears it.
    @Published var pendingHadith: HadithOpenTarget?

    func openHadith(slug: String, idInBook: Int) {
        pendingHadith = HadithOpenTarget(slug: slug, idInBook: idInBook)
    }

    /// A hadith book to open at its chapter list, by slug (a shared link to the book itself):
    /// MainTabView switches tabs, HadithView pushes the book and clears it.
    @Published var pendingHadithBook: String?

    /// A tab to switch to, by `AppTab` raw value ("settings"), with nothing pushed: a shared link
    /// to the tab itself. MainTabView selects it and clears it.
    @Published var pendingTab: String?

    /// Opens an ayah known by its Hafs number (a link, an article, a theme, a corpus) at the reader's own
    /// number for it, once the Quran is there to say which that is (`QuranOpenTarget.hafsAyah`).
    func openHafsAyah(_ surah: Int, _ ayah: Int, through last: Int? = nil) {
        open(.hafsAyah(surah, ayah, through: last))
    }

    func open(_ target: QuranOpenTarget) {
        pendingQuran = target
    }
}

#if os(iOS)
// MARK: - The presets

/// A recitation the Prophet ﷺ kept, as a scheduled reminder. Every preset cites a hadith graded
/// sahih or hasan (the app's content standard); the citation opens the hadith itself when the book
/// is one of the nine bundled ones. Ported from Tilawa's reminder presets (Jamil Hammoudeh, with
/// permission), re-cited against this app's hadith packs.
struct SunnahReminderPreset: Identifiable {
    struct HadithLink: Identifiable {
        let slug: String
        /// The standard (sunnah.com) number, resolved through `HadithBookData.hadith(referenced:suffix:)`.
        let number: Int
        var suffix: String? = nil
        var id: String { "\(slug):\(number)\(suffix ?? "")" }
    }

    let id: String
    let title: String
    let subtitle: String
    /// The vocalized Arabic name, shown beside the title on the lock screen.
    let arabicTitle: String?
    let transliteration: String?
    /// The notification's body.
    let body: String
    /// "Tirmidhi 2891" and what its grader said.
    let source: String
    let grading: String
    let link: HadithLink?
    /// Default time as minutes past midnight, and the day for a weekly one (Calendar's weekday,
    /// 1 = Sunday ... 7 = Saturday); nil = every day.
    let defaultMinutes: Int
    let defaultWeekday: Int?
    let target: QuranOpenTarget
    let symbol: String

    var isWeekly: Bool { defaultWeekday != nil }

    var openLabel: String {
        switch target {
        case .tab, .planner: return String(localized: "Open the Quran")
        case .surah, .ayah, .hafsAyah: return OpenInTab.quranTitle
        }
    }

    static let all: [SunnahReminderPreset] = [
        SunnahReminderPreset(
            id: "wird",
            title: String(localized: "Daily Wird"),
            subtitle: String(localized: "Your daily portion of the Quran"),
            arabicTitle: "الوِردُ اليَومِيّ",
            transliteration: nil,
            body: String(localized: "Time for your daily portion of the Quran."),
            source: String(localized: "The practice of the Prophet ﷺ and his Companions"),
            grading: String(localized: "Established practice"),
            link: nil,
            defaultMinutes: 6 * 60, defaultWeekday: nil,
            target: .tab,
            symbol: "book.closed"
        ),
        SunnahReminderPreset(
            id: "mulk",
            title: String(localized: "Surat al-Mulk"),
            subtitle: String(localized: "Each night before sleep"),
            arabicTitle: "سُورَةُ المُلك",
            transliteration: "Sūrat al-Mulk",
            body: String(localized: "Thirty ayahs that intercede for their reader until he is forgiven: Tabarak alladhi biyadihil-mulk."),
            source: "Tirmidhī 2891",
            grading: "Ḥasan (al-Albānī)",
            link: HadithLink(slug: "tirmidhi", number: 2891),
            defaultMinutes: 21 * 60 + 30, defaultWeekday: nil,
            target: .surah(67),
            symbol: "moon.stars"
        ),
        SunnahReminderPreset(
            id: "kahf",
            title: String(localized: "Surat al-Kahf"),
            subtitle: String(localized: "Every Friday"),
            arabicTitle: "سُورَةُ الكَهف",
            transliteration: "Sūrat al-Kahf",
            body: String(localized: "It is Friday: Surat al-Kahf is a light between the two Fridays."),
            source: "Al-Ḥākim, al-Mustadrak 2/368",
            grading: "Ṣaḥīḥ (al-Albānī, Ṣaḥīḥ al-Jāmiʿ 6470)",
            link: nil,
            defaultMinutes: 8 * 60, defaultWeekday: 6,
            target: .surah(18),
            symbol: "sun.max"
        ),
        SunnahReminderPreset(
            id: "baqarah-last-two",
            title: String(localized: "Last Two Ayahs of al-Baqarah"),
            subtitle: String(localized: "At night"),
            arabicTitle: "خَوَاتِيمُ سُورَةِ البَقَرَة",
            transliteration: "Khawātīm Sūrat al-Baqarah",
            body: String(localized: "Whoever recites the last two ayahs of Surat al-Baqarah at night, they suffice him."),
            source: "Bukhārī 5009, Muslim 808",
            grading: "Ṣaḥīḥ",
            link: HadithLink(slug: "bukhari", number: 5009),
            defaultMinutes: 22 * 60, defaultWeekday: nil,
            target: .hafsAyah(2, 285),
            symbol: "moon"
        ),
        SunnahReminderPreset(
            id: "muawwidhat-morning",
            title: String(localized: "Al-Mu'awwidhat in the Morning"),
            subtitle: String(localized: "Al-Ikhlas, al-Falaq and an-Nas, three times each"),
            arabicTitle: "المُعَوِّذَات",
            transliteration: "Al-Muʿawwidhāt",
            body: String(localized: "Recite al-Ikhlas, al-Falaq and an-Nas three times each: they suffice you against everything."),
            source: "Abū Dāwūd 5082, Tirmidhī 3575",
            grading: "Ṣaḥīḥ (al-Albānī)",
            link: HadithLink(slug: "abudawud", number: 5082),
            defaultMinutes: 6 * 60 + 30, defaultWeekday: nil,
            target: .surah(112),
            symbol: "sunrise"
        ),
        SunnahReminderPreset(
            id: "muawwidhat-evening",
            title: String(localized: "Al-Mu'awwidhat in the Evening"),
            subtitle: String(localized: "Al-Ikhlas, al-Falaq and an-Nas, three times each"),
            arabicTitle: "المُعَوِّذَات",
            transliteration: "Al-Muʿawwidhāt",
            body: String(localized: "Recite al-Ikhlas, al-Falaq and an-Nas three times each: they suffice you against everything."),
            source: "Abū Dāwūd 5082, Tirmidhī 3575",
            grading: "Ṣaḥīḥ (al-Albānī)",
            link: HadithLink(slug: "abudawud", number: 5082),
            defaultMinutes: 18 * 60 + 30, defaultWeekday: nil,
            target: .surah(112),
            symbol: "sunset"
        ),
        SunnahReminderPreset(
            id: "friday-fajr",
            title: String(localized: "Friday Fajr Surahs"),
            subtitle: String(localized: "As-Sajdah and al-Insan"),
            arabicTitle: "السَّجدَة وَالإِنسَان",
            transliteration: "As-Sajdah wa-l-Insān",
            body: String(localized: "The Prophet ﷺ recited as-Sajdah and al-Insan in the Fajr prayer of Friday."),
            source: "Bukhārī 891, Muslim 879",
            grading: "Ṣaḥīḥ",
            link: HadithLink(slug: "bukhari", number: 891),
            defaultMinutes: 5 * 60 + 30, defaultWeekday: 6,
            target: .surah(32),
            symbol: NewerSymbol.named("sun.horizon")
        ),
        SunnahReminderPreset(
            id: "al-imran-night",
            title: String(localized: "Last Ten Ayahs of Ali 'Imran"),
            subtitle: String(localized: "When you wake at night"),
            arabicTitle: "خَوَاتِيمُ ءَالِ عِمرَان",
            transliteration: "Khawātīm Āl ʿImrān",
            body: String(localized: "The Prophet ﷺ recited the last ten ayahs of Ali 'Imran when he woke at night."),
            source: "Bukhārī 4569, Muslim 256",
            grading: "Ṣaḥīḥ",
            link: HadithLink(slug: "bukhari", number: 4569),
            defaultMinutes: 3 * 60 + 30, defaultWeekday: nil,
            target: .hafsAyah(3, 190),
            symbol: "moon.zzz"
        ),
    ]

    static func preset(id: String) -> SunnahReminderPreset? {
        all.first { $0.id == id }
    }
}

// MARK: - The store and scheduler

/// Which presets are on, at what time, on which day; and the pending requests that carry them.
///
/// One repeating calendar request per enabled preset (identifier "SunnahReminder-<id>"), so a
/// reminder never expires and costs one slot of iOS's 64-request budget however long it runs. The
/// prayer scheduler lowers its own cap by `enabledCount()` (see `Settings.scheduleNotifications`)
/// so the two never push the queue over the limit, and its stale-prune only touches its own
/// prefixes, so these survive every prayer reschedule.
@MainActor
final class SunnahReminderStore: ObservableObject {
    static let shared = SunnahReminderStore()

    /// Shared with the prayer scheduler's budget math (`Settings.SunnahReminderBudget`).
    nonisolated static let defaultsKey = Settings.SunnahReminderBudget.defaultsKey
    nonisolated static let identifierPrefix = "SunnahReminder-"
    nonisolated static let previewIdentifier = "SunnahReminderPreview"
    nonisolated static let targetUserInfoKey = "sunnahTarget"
    nonisolated static let presetUserInfoKey = "sunnahPreset"
    nonisolated static let threadIdentifier = "sunnah-reminders"

    struct Config: Codable, Equatable {
        var enabled = false
        var minutes: Int? = nil
        var weekday: Int? = nil
    }

    @Published private(set) var configs: [String: Config]

    private init() {
        var loaded = Self.loadConfigs(from: .standard)
        #if DEBUG
        // "-sunnahSeed": three presets on, for headless screenshots of the rows and the schedule.
        // Persisted like a real change, so the prayer scheduler's budget sees them too.
        if ProcessInfo.processInfo.arguments.contains("-sunnahSeed") {
            for id in ["mulk", "kahf", "baqarah-last-two"] {
                loaded[id, default: Config()].enabled = true
            }
            if let data = try? JSONEncoder().encode(loaded) {
                UserDefaults.standard.set(data, forKey: Self.defaultsKey)
            }
        }
        #endif
        configs = loaded
        ObjectPublishCounter.attach(self, label: "SunnahReminderStore")
        storageObserver = StoredContentObserver(reload: { SunnahReminderStore.shared.reloadFromStorage() })
        #if DEBUG
        // "-sunnahScrub": thirty time-wheel ticks on Surat al-Mulk over 1.5 s, after the reveal, to
        // prove the debounce below (one "REMINDER PASS sunnah ... (change)" line, not thirty).
        if ProcessInfo.processInfo.arguments.contains("-sunnahScrub"), let mulk = SunnahReminderPreset.preset(id: "mulk") {
            Task { @MainActor in
                await AppReveal.waitUntilRevealed()
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                for tick in 0..<30 {
                    self.setMinutes(mulk, 21 * 60 + tick)
                    try? await Task.sleep(nanoseconds: 50_000_000)
                }
            }
        }
        #endif
    }

    // MARK: Reading

    func isEnabled(_ preset: SunnahReminderPreset) -> Bool {
        configs[preset.id]?.enabled ?? false
    }

    func minutes(for preset: SunnahReminderPreset) -> Int {
        configs[preset.id]?.minutes ?? preset.defaultMinutes
    }

    func weekday(for preset: SunnahReminderPreset) -> Int? {
        guard preset.isWeekly else { return nil }
        return configs[preset.id]?.weekday ?? preset.defaultWeekday
    }

    var enabledPresets: [SunnahReminderPreset] {
        SunnahReminderPreset.all.filter { isEnabled($0) }
    }

    var enabledCount: Int { enabledPresets.count }

    // MARK: Writing

    func setEnabled(_ preset: SunnahReminderPreset, _ enabled: Bool) {
        update(preset) { $0.enabled = enabled }
    }

    func setMinutes(_ preset: SunnahReminderPreset, _ minutes: Int) {
        update(preset) { $0.minutes = max(0, min(24 * 60 - 1, minutes)) }
    }

    func setWeekday(_ preset: SunnahReminderPreset, _ weekday: Int) {
        guard (1...7).contains(weekday) else { return }
        update(preset) { $0.weekday = weekday }
    }

    private func update(_ preset: SunnahReminderPreset, _ change: (inout Config) -> Void) {
        var config = configs[preset.id] ?? Config()
        change(&config)
        configs[preset.id] = config
        save()
        scheduleReschedule()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(configs) {
            UserDefaults.standard.set(data, forKey: Self.defaultsKey)
        }
        Settings.SunnahReminderBudget.invalidateLiveCount()
    }

    private nonisolated static func loadConfigs(from defaults: UserDefaults) -> [String: Config] {
        guard let data = defaults.data(forKey: defaultsKey),
              let decoded = UserDataRescue.decode([String: Config].self, from: data, key: defaultsKey, defaults: defaults) else { return [:] }
        return decoded
    }

    private var storageObserver: StoredContentObserver?

    /// The switches on disk changed underneath this object (a restore, a reset): take them, and
    /// re-fit the pending queue to them. A reset used to wipe the key while this object kept every
    /// reminder on, scheduled, and ready to write itself back with the next change.
    private func reloadFromStorage() {
        let stored = Self.loadConfigs(from: .standard)
        guard stored != configs else { return }
        configs = stored
        Settings.SunnahReminderBudget.invalidateLiveCount()
        scheduleReschedule()
    }

    // MARK: Scheduling

    private var rescheduleTask: Task<Void, Never>?

    /// A settled change re-fits the queue once: a time wheel scrub used to run the whole pass (the
    /// pending fetch, the removes, the adds and the prayer scheduler) on every minute tick.
    private func scheduleReschedule() {
        rescheduleTask?.cancel()
        rescheduleTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !Task.isCancelled, let self else { return }
            self.rescheduleTask = nil
            await self.rearm(reschedulePrayers: true, reason: "change")
        }
    }

    /// Replaces every pending Sunnah reminder with the current set, then lets the prayer scheduler
    /// re-fit its own requests under the lowered cap.
    func reschedule(reschedulePrayers: Bool = true) {
        Task { @MainActor in
            await self.rearm(reschedulePrayers: reschedulePrayers, reason: "change")
        }
    }

    /// The pass itself: the stale requests under this store's prefix removed, one repeating request
    /// per enabled preset added (a reinstall or an update drops pending requests and nothing else
    /// re-creates a repeating one, which is why the launch pass always runs it). `pendingIDs` spares
    /// a second fetch when the caller already has the list (`ReminderScheduler`).
    func rearm(pendingIDs: [String]? = nil, reschedulePrayers: Bool = false, reason: String) async {
        let center = UNUserNotificationCenter.current()
        let ids: [String]
        if let pendingIDs {
            ids = pendingIDs
        } else {
            ids = await center.pendingNotificationRequests().map(\.identifier)
        }
        let stale = ids.filter { $0.hasPrefix(Self.identifierPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: stale)
        // Allow Notifications off: the stale ones still go, nothing is added; the presets keep their
        // switches for when it comes back on (`Settings.notificationsEnabledDidChange` re-arms).
        let requests = Settings.shared.notificationsEnabled ? enabledPresets.map(request(for:)) : []
        for request in requests {
            try? await center.add(request)
        }
        #if DEBUG
        if Settings.debugPublishCounterEnabled {
            NSLog("REMINDER PASS sunnah %d requests (%@)", requests.count, reason)
        }
        #endif
        if reschedulePrayers {
            Settings.shared.scheduleNotifications(deferred: true)
        }
    }

    private func request(for preset: SunnahReminderPreset) -> UNNotificationRequest {
        let minutes = minutes(for: preset)
        var components = DateComponents()
        components.hour = minutes / 60
        components.minute = minutes % 60
        if let weekday = weekday(for: preset) {
            components.weekday = weekday
        }
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
        return UNNotificationRequest(identifier: Self.identifierPrefix + preset.id,
                                     content: Self.content(for: preset), trigger: trigger)
    }

    /// One copy of the reminder, five seconds from now: what it will look like on the lock screen.
    func preview(_ preset: SunnahReminderPreset) {
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        let request = UNNotificationRequest(identifier: Self.previewIdentifier,
                                            content: Self.content(for: preset), trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    /// Bilingual title ("Surat al-Mulk · سُورَةُ الْمُلْك"), the virtue in the body with the
    /// transliteration under it, and the target the tap opens.
    static func content(for preset: SunnahReminderPreset) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        // In Arabic the localized title already IS the Arabic name ("سورة الملك"): no second Arabic
        // title beside it, and no Latin transliteration under the body.
        if AppLanguage.isArabicScript {
            content.title = preset.title
            content.body = preset.body
        } else {
            content.title = preset.arabicTitle.map { "\(preset.title) · \(Surah.arabicLabel($0))" } ?? preset.title
            content.body = preset.transliteration.map { "\(preset.body)\n\($0.shownMarks)" } ?? preset.body
        }
        content.sound = .default
        content.threadIdentifier = threadIdentifier
        content.userInfo = [
            targetUserInfoKey: preset.target.encoded,
            presetUserInfoKey: preset.id,
        ]
        return content
    }

    /// "Every day at 9:30 PM", "Every Friday at 8:00 AM".
    func scheduleLine(for preset: SunnahReminderPreset) -> String {
        let minutes = minutes(for: preset)
        var components = DateComponents()
        components.hour = minutes / 60
        components.minute = minutes % 60
        let time = Calendar.current.date(from: components).map { ClockFormat.string($0) } ?? ""
        if let weekday = weekday(for: preset) {
            return String(localized: "Every \(Self.weekdayName(weekday)) at \(time)")
        }
        return String(localized: "Every day at \(time)")
    }

    static func weekdayName(_ weekday: Int) -> String {
        let symbols = Calendar.current.weekdaySymbols
        guard (1...symbols.count).contains(weekday) else { return "" }
        return symbols[weekday - 1]
    }
}

// MARK: - The screen

/// Settings › Notifications › Sunnah Reminders (also under Quran Settings): the eight presets in
/// two cadences, each with its time, its hadith, and a door to what it is about.
struct SunnahRemindersView: View {
    @ObservedObject private var store = SunnahReminderStore.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared

    @State private var permissionDenied = false
    @State private var hadithLink: SunnahReminderPreset.HadithLink?

    private var daily: [SunnahReminderPreset] { SunnahReminderPreset.all.filter { !$0.isWeekly } }
    private var weekly: [SunnahReminderPreset] { SunnahReminderPreset.all.filter { $0.isWeekly } }

    var body: some View {
        List {
            Group {
            Section {
                HStack(alignment: .top, spacing: 12) {
                    AccentIconChip(systemImage: "bell.and.waves.left.and.right", size: 34)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Recitations the Prophet ﷺ kept")
                            .font(.subheadline.weight(.semibold))
                        Text("Each reminder carries the hadith it is rooted in. Choose the time that suits you; tapping a reminder opens the surah or ayahs it is about.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 4)

                if permissionDenied {
                    Label(String(localized: "Notifications are off for \(AppIdentifiers.displayName) in iPhone Settings, so these reminders cannot arrive.").namingThisDevice, systemImage: "bell.slash")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button {
                        Settings.shared.hapticFeedback()
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    } label: {
                        SettingsActionLabel(title: String(localized: "Open Settings"), systemImage: "gearshape")
                    }
                }
                if !adhanSettings.notificationsEnabled {
                    Label("Allow Notifications is off in Notification Settings, so these reminders cannot arrive until it is on.", systemImage: "bell.slash")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Section(header: Text("EVERY DAY")) {
                ForEach(daily) { preset in
                    SunnahReminderRow(preset: preset) { hadithLink = $0 }
                }
            }

            Section(header: Text("ONCE A WEEK")) {
                ForEach(weekly) { preset in
                    SunnahReminderRow(preset: preset) { hadithLink = $0 }
                }
            }

            // The page's closing note is the last section's own footer: in a section of its own it stood
            // under a screenful of nothing.
            ExtraReminderSections()
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Sunnah Reminders")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $hadithLink) { link in
            SunnahHadithSheet(link: link)
        }
        .task { await readPermission() }
        // Answered at a switch below, or changed in the Settings app (2026-12-26): the note was read once, as
        // the page opened, so a reminder switched on after Don't Allow looked as if it would arrive.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            Task { await readPermission() }
        }
    }

    private func readPermission() async {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        permissionDenied = status == .denied
    }
}

private struct SunnahReminderRow: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var store = SunnahReminderStore.shared

    let preset: SunnahReminderPreset
    var onShowHadith: (SunnahReminderPreset.HadithLink) -> Void

    @State private var previewArmed = false

    private var enabledBinding: Binding<Bool> {
        Binding(
            get: { store.isEnabled(preset) },
            set: { enabled in
                Settings.shared.hapticFeedback()
                if enabled {
                    Task { @MainActor in
                        _ = await Settings.shared.requestNotificationAuthorization()
                        store.setEnabled(preset, true)
                    }
                } else {
                    store.setEnabled(preset, false)
                }
            }
        )
    }

    private var timeBinding: Binding<Date> {
        Binding(
            get: {
                let minutes = store.minutes(for: preset)
                var components = Calendar.current.dateComponents([.year, .month, .day], from: Date())
                components.hour = minutes / 60
                components.minute = minutes % 60
                return Calendar.current.date(from: components) ?? Date()
            },
            set: { date in
                let components = Calendar.current.dateComponents([.hour, .minute], from: date)
                store.setMinutes(preset, (components.hour ?? 0) * 60 + (components.minute ?? 0))
            }
        )
    }

    private var weekdayBinding: Binding<Int> {
        Binding(
            get: { store.weekday(for: preset) ?? preset.defaultWeekday ?? 6 },
            set: { store.setWeekday(preset, $0) }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                AccentIconChip(systemImage: preset.symbol, size: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(preset.title)
                    Text(preset.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Toggle("", isOn: enabledBinding)
                    .labelsHidden()
                    .accessibilityLabel(preset.title)
            }

            if store.isEnabled(preset) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Time")
                            .font(.subheadline)
                        Spacer()
                        DatePicker("Time", selection: timeBinding, displayedComponents: .hourAndMinute)
                            .environment(\.locale, ClockFormat.locale)
                            .labelsHidden()
                    }

                    if preset.isWeekly {
                        HStack {
                            Text("Day")
                                .font(.subheadline)
                            Spacer()
                            Picker("Day", selection: weekdayBinding) {
                                ForEach(1...7, id: \.self) { weekday in
                                    Text(SunnahReminderStore.weekdayName(weekday)).tag(weekday)
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(appearance.accent)
                        }
                    }

                    Text(store.scheduleLine(for: preset))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if let link = preset.link {
                        Button {
                            Settings.shared.hapticFeedback()
                            onShowHadith(link)
                        } label: {
                            Label("\(preset.source.shownMarks) · \(preset.grading)", systemImage: "text.book.closed")
                                .font(.caption)
                                .foregroundColor(appearance.accent)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Label("\(preset.source.shownMarks) · \(preset.grading)", systemImage: "text.book.closed")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    HStack(spacing: 18) {
                        Button {
                            Settings.shared.hapticFeedback()
                            AppNavigation.shared.open(preset.target)
                        } label: {
                            // The Quran tab's own symbol, as on every "Open in Quran" (`OpenInTab`).
                            Label(preset.openLabel, systemImage: OpenInTab.quranSymbol)
                        }
                        .buttonStyle(.plain)

                        Button {
                            Settings.shared.hapticFeedback()
                            store.preview(preset)
                            previewArmed = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 6) { previewArmed = false }
                        } label: {
                            Label(previewArmed ? String(localized: "Arriving in 5 s").localizedDigits : String(localized: "Preview"), systemImage: "bell")
                        }
                        .buttonStyle(.plain)
                        .disabled(previewArmed)
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundColor(appearance.accent)
                    .padding(.top, 2)
                }
                .settingsDependent()
            }
        }
        .padding(.vertical, 4)
    }
}

/// The cited hadith, in the hadith row the Hadith tab uses, so the reader sees the grading and can
/// bookmark or share it from here.
private struct SunnahHadithSheet: View {
    let link: SunnahReminderPreset.HadithLink

    @State private var book: HadithCatalogBook?
    @State private var hadith: HadithBookData.Hadith?
    @State private var failed = false

    var body: some View {
        SheetNavigationContainer {
            List {
                if let book, let hadith {
                    Section {
                        HadithRow(book: book, hadith: hadith)
                    }
                } else if failed {
                    EmptyStateView("This hadith could not be opened.", symbol: "book.closed", tint: .orange, size: .page)
                } else {
                    LoadingRows(symbol: "book.closed")
                }
            }
            .applyConditionalListStyle()
            .navigationTitle(book?.displayTitle ?? String(localized: "Hadith"))
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
        }
        .smallMediumSheetPresentation()
        .task {
            guard let found = HadithCatalogBook.all.first(where: { $0.slug == link.slug }) else {
                failed = true
                return
            }
            book = found
            guard let data = await HadithStore.shared.openOffMain(found),
                  let resolved = data.hadith(referenced: link.number, suffix: link.suffix) else {
                failed = true
                return
            }
            hadith = resolved
        }
    }
}
#endif
