import SwiftUI

#if os(iOS)
/// Interface text that is DATA as well: a tip, a settings search title. It is written once, as the
/// `String.LocalizationValue` literal `String(localized:)` takes (the same catalog key, extracted by the
/// compiler the same way), and resolved twice. A screen shows `display`, in the interface language, as it
/// always has; Ask AI (what a question is matched against, what the model reads, the settings corpus) and
/// anything saved (`SettingsSearchEntry.id`, which Ask AI transcripts keep) read `english`, which no
/// language changes. A String.LocalizationValue rather than a LocalizedStringResource: the companion apps
/// compile these files on iOS 15.
struct InterfaceText {
    /// Which of the two strings a piece of composed text stands for (`init(_ compose:)`).
    enum Language { case display, english }

    let display: String
    let english: String

    init(_ value: String.LocalizationValue) {
        display = String(localized: value)
        english = Self.english(value)
    }

    /// Text resolved elsewhere, one string per language: the app's name is الإسلام on an Arabic screen
    /// and Al-Islam to the model.
    init(display: String, english: String) {
        self.display = display
        self.english = english
    }

    /// A sentence that interpolates other interface text, `InterfaceText { "\(lead[$0]) A single tap
    /// still opens the whole menu." }`: written once and called once per language, with the pieces in that
    /// language, so its catalog key is the one `String(localized:)` gave it (a %@ for each piece).
    init(_ compose: (Language) -> String.LocalizationValue) {
        display = String(localized: compose(.display))
        english = Self.english(compose(.english))
    }

    subscript(language: Language) -> String {
        language == .english ? english : display
    }

    /// The parts joined with `separator` in each language, an empty part left out.
    static func joined(_ parts: [InterfaceText], separator: String) -> InterfaceText {
        InterfaceText(display: parts.map(\.display).filter { !$0.isEmpty }.joined(separator: separator),
                      english: parts.map(\.english).filter { !$0.isEmpty }.joined(separator: separator))
    }

    /// `value` in English in every interface language. It is looked up in the English table alone, which
    /// holds only the keys whose English differs from the key ("weather.clear"), so every other key comes
    /// back as itself: the English it was written in. Arguments are formatted the POSIX way, as a Swift
    /// interpolation writes them ("1000", never "1,000" or "١٬٠٠٠").
    static func english(_ value: String.LocalizationValue) -> String {
        String(localized: value, table: englishLookup.table, bundle: englishLookup.bundle, locale: englishLocale)
    }

    /// Reads the English table whole, once, on the caller's thread (`StringsTablePrewarm`, at launch):
    /// the first `english(_:)` would otherwise do that read inside a view's body.
    static func prewarmEnglishTable() {
        _ = englishLookup.bundle.localizedString(forKey: "Adhan", value: nil, table: englishLookup.table)
    }

    private static let englishLocale = Locale(identifier: "en_US_POSIX")

    /// en.lproj as a bundle of its own, so no other language can answer. A build without an English
    /// table (a companion app before its catalog) asks the main bundle for a table no language carries,
    /// which also returns every key as itself, never a translation.
    private static let englishLookup: (bundle: Bundle, table: String?) = {
        if let path = Bundle.main.path(forResource: "en", ofType: "lproj"), let bundle = Bundle(path: path) {
            return (bundle, nil)
        }
        return (.main, "EnglishSourceOnly")
    }()
}

/// One row of the Settings tab's search index. Each entry deep-links to the SCREEN that owns the
/// setting; the path caption shows where the row will land, so "highlight allah" finds both the Quran
/// and the Hadith toggles.
///
/// The index is COMPOSED from per-screen entry lists declared as extensions of this type AT THE BOTTOM
/// OF THE FILE THAT OWNS EACH SCREEN (`quranEntries` in SettingsQuranView.swift, `hadithEntries` in
/// SettingsHadithView.swift, `adhanEntries`/`notificationEntries`/`prayerCalculationEntries` in
/// SettingsAdhanView.swift). Adding or removing a setting means editing the list in the SAME file as
/// the control - there is no central registry to remember.
struct SettingsSearchEntry: Identifiable {
    /// The title the screens show and search, in the interface language.
    let title: String
    /// The same title in English in every language (`InterfaceText`): what Ask AI matches and quotes,
    /// the semantic corpus, and `id`.
    let englishTitle: String
    let path: String
    let keywords: String
    let destination: Destination
    /// A control its screen shows only with Advanced Settings on. The result row says so, and
    /// opening it turns the switch on (`revealsAdvancedSettings`), so a search never lands on a
    /// screen that hides the very thing that was searched for.
    var advanced: Bool = false
    /// Whether the entry can be offered right now, as `AppTip.isAvailable` does for tips. The four
    /// "Need a Hand?" entries land on a section Simple Mode hides, so in Simple they would be dead ends.
    /// `rank` drops an unavailable entry from every result list.
    var isAvailable: () -> Bool = { true }

    /// The same in every interface language: Ask AI's saved transcripts keep it (`.setting(id:)`), and
    /// every one saved before the Arabic interface holds an English title.
    var id: String { path + englishTitle }

    /// The entry the per-screen lists write: `title` is the literal `String(localized:)` would take.
    init(title: String.LocalizationValue, path: String, keywords: String, destination: Destination,
         advanced: Bool = false, isAvailable: @escaping () -> Bool = { true }) {
        let text = InterfaceText(title)
        self.init(display: text.display, english: text.english, path: path, keywords: keywords,
                  destination: destination, advanced: advanced, isAvailable: isAvailable)
    }

    /// A title already resolved elsewhere (a credit's `CreditItem.title`), which serves as its own
    /// English. Disfavored, as SwiftUI's `Text` does it, so a bare literal always takes the localized
    /// init above rather than this one.
    @_disfavoredOverload
    init<Title: StringProtocol>(title: Title, path: String, keywords: String, destination: Destination,
                                advanced: Bool = false, isAvailable: @escaping () -> Bool = { true }) {
        self.init(display: String(title), english: String(title), path: path, keywords: keywords,
                  destination: destination, advanced: advanced, isAvailable: isAvailable)
    }

    private init(display: String, english: String, path: String, keywords: String, destination: Destination,
                 advanced: Bool, isAvailable: @escaping () -> Bool) {
        self.title = display
        self.englishTitle = english
        self.path = path
        self.keywords = keywords
        self.destination = destination
        self.advanced = advanced
        self.isAvailable = isAvailable
    }

    /// Each app's own areas: Al-Adhan and Al-Quran share this file.
    enum Destination {
        #if HAS_ADHAN
        case notifications
        case notificationReminders
        case prayerSettings
        /// The Prayer Tracker screen itself (Al-Adhan tab), which owns its own settings since
        /// 2026-09-18 - not a Settings page at all, but the search must still reach the toggle.
        case prayerTracker
        /// The Fasting Tracker screen, the tracker's neighbour (FastingViews.swift).
        case fastingTracker
        case travelingMode
        case prayerCalculation
        case skyColors
        #endif
        #if HAS_QURAN
        case quranSettings
        case reciters
        #endif
        #if HAS_HADITH
        case hadithSettings
        #endif
        /// Islam Settings: the fourth area, for everything outside the Quran, the prayer times and
        /// the hadith books (the Arabic face, the alphabet controls, the Al-Islam tab itself).
        case islamSettings
        case appearance
        /// About You: who the reader says they are, and the Start Here guide it switches on.
        case aboutYou
        /// Your Stats: the person's own days in the app, drawn; and the page that says what is recorded.
        case youInNumbers
        case usageRecording
        /// Simple Mode's page (`SimpleModeSettingsView`), its switch over the catalog of what it hides:
        /// where its search entry, its tip and the Islam tab's "Too Much on Screen?" door land.
        case simpleMode
        #if HAS_ICLOUD_BACKUP
        /// iCloud Backup: this device's profile, the others in the account, restore. Al-Islam's
        /// alone: the companion apps define no `HAS_ICLOUD_BACKUP` (sync-manifests, FLAG_SKIP).
        case cloudBackup
        /// Its More Options: what a backup holds, the other backups, earlier copies, backup files.
        case cloudBackupMore
        #endif
        /// Tips & Tricks: one area's list, or all six behind one door when nil.
        case tips(TipArea?)
        /// A settings page's Help & Tips page (2026-12-13): its tutorial, its tips and the feature lists,
        /// then its tab's Need a Hand? questions with their switch.
        case helpAndTips(TipArea)
        /// Unique Features or Beginner Features: the two settings lists every settings page opens beside
        /// its Tips & Tricks (`FeatureList`, 2026-10-26).
        case featureList(FeatureList)
        /// A tab's tutorial (TabTutorials.swift, 2026-10-31): its cards pushed as a page.
        case tutorial(TutorialTab)
        /// Settings › Tutorials (2026-12-01): every tab's tutorial, the welcome and the launch screen.
        case tutorials
        /// Settings › Widgets (2026-12-06): how to place one, what changes them, and every widget.
        case widgets
        /// Settings › Storage: what the app takes on the phone, and what can be given back.
        case storage
        /// Settings › Tashkeel and Marks: the vowel marks on Arabic, and the marks on its transliteration.
        case tashkeelAndMarks
        /// Settings › Reset All Settings (2026-12-20): the two resets, each with what it keeps.
        case reset
        case credits
        /// What's New (WhatsNew.swift): every release's notes, as a page.
        case whatsNew
        /// One credited source on the Credits page (`CreditItem.id`): the page opens scrolled to it.
        case credit(String)
        /// A page's own sub-screen, pushed directly (the page enums live in SettingsSearch.swift).
        #if HAS_ADHAN
        case notificationsPage(SettingsNotificationsPage)
        case prayerPage(SettingsAdhanPage)
        #endif
        #if HAS_QURAN
        case quranPage(SettingsQuranPage)
        #endif
        #if HAS_HADITH
        case hadithPage(SettingsHadithPage)
        #endif
        case islamPage(SettingsIslamPage)
        case appearancePage(SettingsAppearancePage)

        /// The chip icon a search result renders with - derived here so entries never repeat it.
        var icon: String {
            switch self {
            #if HAS_ADHAN
            case .notifications: return "bell.badge.fill"
            case .notificationReminders: return "bell.and.waves.left.and.right.fill"
            case .prayerSettings: return "safari.fill"
            case .prayerTracker: return "checklist"
            case .fastingTracker: return "moon.stars.fill"
            case .travelingMode: return "suitcase.fill"
            case .prayerCalculation: return "globe.europe.africa.fill"
            case .skyColors: return "sunset.fill"
            #endif
            #if HAS_QURAN
            case .quranSettings: return "character.book.closed.ar"
            case .reciters: return "headphones"
            #endif
            #if HAS_HADITH
            case .hadithSettings: return "text.book.closed.fill"
            #endif
            case .islamSettings: return "moon.stars.fill"
            case .appearance: return "paintpalette.fill"
            case .aboutYou: return "person.crop.circle.fill"
            case .youInNumbers: return "chart.bar.xaxis"
            case .usageRecording: return "lock.fill"
            case .simpleMode: return "rectangle.compress.vertical"
            #if HAS_ICLOUD_BACKUP
            case .cloudBackup, .cloudBackupMore: return "icloud.fill"
            #endif
            case .tips: return "lightbulb.fill"
            case .helpAndTips: return "questionmark.circle.fill"
            case .featureList(let list): return list.systemImage
            case .tutorial, .tutorials: return TutorialTab.doorSymbol
            case .widgets: return WidgetsSettingsDoor.systemImage
            case .storage: return StorageDoor.systemImage
            case .tashkeelAndMarks: return TashkeelAndMarksDoor.systemImage
            case .reset: return ResetSettingsView.systemImage
            case .credits: return "scroll.fill"
            case .whatsNew: return "sparkles"
            case .credit: return "link"
            #if HAS_ADHAN
            case .notificationsPage(let page): return page.systemImage
            case .prayerPage(let page): return page.systemImage
            #endif
            #if HAS_QURAN
            case .quranPage(let page): return page.systemImage
            #endif
            #if HAS_HADITH
            case .hadithPage(let page): return page.systemImage
            #endif
            case .islamPage(let page): return page.systemImage
            case .appearancePage(let page): return page.systemImage
            }
        }
    }
}
#endif

struct SettingsView: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    #if os(iOS)
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    #endif

    @State private var showingWhatsNew = false
    /// The About sheet behind the ⓘ in the toolbar's trailing slot (`aboutButton`).
    @State private var showingAbout = false
    @State private var selectedDestination: SettingsDestination? = SettingsView.defaultDestination
    /// Bumped when the SAME sidebar row is re-tapped: the detail stack is keyed on it, so the tap
    /// always lands (pops the section back to its root) instead of dying against unchanged state.
    @State private var settingsDetailRefreshToken = 0
    @State private var settingsSearchText = ""

    #if os(iOS)
    /// The tile tapped on the three-up Your Progress / About You / iCloud Backup row, and its push:
    /// non-nil while that page is pushing or pushed.
    @State private var profileDoor: ProfileTilesSection.Door?

    /// The grid-mode tile that was tapped, and its push (see `SettingsGridTile`): non-nil while its
    /// page is pushing or pushed.
    @State private var gridDoor: SettingsGridDoor?

    /// True while EITHER programmatic door above is pushing or pushed (there were three until the
    /// spotlight cards moved onto the Tips & Tricks page, 2026-12-13).
    ///
    /// The `pushDestination(item:)`s are `navigationDestination(isPresented:)`s on ONE
    /// stack. Each tap handler used to set only its own door, so tapping a second tile before the first
    /// push had settled left TWO of them raised at once and asked the stack to push two destinations in
    /// one frame. That is the hazard this file's neighbours already document: the presentation stack
    /// does not recover, the screen goes blank, and the next push can crash inside SwiftUI's navigation
    /// rules (Abu, 2026-10-05: "i go to settings and tap on a bunch and keep switching then it turns
    /// blank for some reason then it just crashes"; same class as the `NavigationLink(isActive:)`
    /// EXC_BAD_ACCESS noted on `PushDestination` in Globals.swift, and the "from then on NOTHING
    /// would present" report on SurahView's picker).
    ///
    /// `openDoor` below is the only way these doors are raised, and it refuses while this is true, so
    /// at most one door is ever open. The second tap is dropped rather than queued: the user is
    /// already travelling to the screen they asked for first, and a queued push would arrive on top
    /// of it as an unexplained extra screen.
    ///
    /// Each door is ONE optional (the target IS the flag), never a Bool beside a target: with the two
    /// apart, the push built its destination before the target's write was readable and the
    /// `EmptyDoor` fallback closed it, four taps in five on 2026-10-11 (Abu: "Look and feel opened a
    /// couple times as a blank tab then after a couple loaded properly"). `PushItemDestination` in
    /// Globals.swift has the account.
    private var anyDoorOpen: Bool {
        profileDoor != nil || gridDoor != nil
    }

    /// Raises one door, and only if no other is in flight - see `anyDoorOpen`.
    private func openDoor(_ raise: () -> Void) {
        guard !anyDoorOpen else { return }
        raise()
    }

    /// `pushDestination` is `navigationDestination(isPresented:)`, which needs iOS 16.
    private static var canPushProgrammatically: Bool {
        if #available(iOS 16.0, *) { return true }
        return false
    }

    /// What a grid-mode tile opens: the pages the list's rows push, by name.
    private enum SettingsGridDoor: Hashable {
        #if HAS_ADHAN
        case prayer
        #endif
        #if HAS_QURAN
        case quran
        #endif
        #if HAS_HADITH
        case hadith
        #endif
        case islam
    }

    @ViewBuilder
    private func gridDestination(_ door: SettingsGridDoor) -> some View {
        switch door {
        #if HAS_ADHAN
        case .prayer: SettingsAdhanView(showNotifications: false)
        #endif
        #if HAS_QURAN
        case .quran: SettingsQuranView()
        #endif
        #if HAS_HADITH
        case .hadith: SettingsHadithView(presentedAsSheet: false)
        #endif
        case .islam: SettingsIslamView()
        }
    }

    private func openGrid(_ door: SettingsGridDoor) {
        openDoor { gridDoor = door }
    }

    /// Grid mode as a shape draws it: the iPhone stack on iOS 16 and later (the Islam tab's rule). The
    /// iPad/Mac sidebar is a list by nature, and iOS 15 has no programmatic push for the tiles' door.
    private func usesGrid(split: Bool) -> Bool {
        settings.settingsGridMode && !split && Self.canPushProgrammatically
    }

    /// The ⋯ More menu every tab leads with (Abu, 2026-10-11: "for settings and hadith too put it on
    /// the left as a menu"), holding the grid or list switch the trailing edge carried until then: the
    /// same symbols, haptic and wording as the other tabs' items, and hidden while a search is showing
    /// results (the Islam tab's rule).
    @ViewBuilder
    private var settingsMoreMenu: some View {
        if Self.canPushProgrammatically, settingsSearchText.isEmpty {
            TabMoreMenu(tint: settings.adhanInk(.words), hold: MenuShortcut(settings.settingsGridMode ? String(localized: "Show as List") : String(localized: "Show as Grid")) {
                settings.hapticFeedback()
                withAnimation { settings.settingsGridMode.toggle() }
            }) {
                MenuGridSwitch(showsGrid: settings.settingsGridMode) {
                    withAnimation { settings.settingsGridMode.toggle() }
                }
            }
        }
    }

    /// The ⓘ in the trailing slot (Abu, 2026-10-25: "top right of settings add an info button that
    /// shows something about Al-Islam"): opens the About sheet. Both of the bar's buttons are in the neutral
    /// ink, as on the four other tabs (2026-12-28): the color is for the settings, not for the bar.
    private var aboutButton: some View {
        Button {
            settings.hapticFeedback()
            showingAbout = true
        } label: {
            Image(systemName: "info.circle")
        }
        .tint(settings.adhanInk(.words))
        // Its own key: the catalog's "About %@" is the letter families' (حول %@), and a bare الإسلام
        // after it would name the religion, not the app ("تطبيق %@", the Localization Guide's rule).
        .accessibilityLabel(String(localized: "about.app", defaultValue: "About \(AppIdentifiers.displayName)"))
        .accessibilityIdentifier("settingsAboutButton")
    }
    #endif

    #if os(iOS)
    // Split-view multitasking (Slide Over, 1/3 Split View, narrow Stage Manager windows) makes an iPad
    // window compact - the sidebar/detail layout must collapse to the iPhone shape there, or the split
    // collapses onto the pre-selected detail with no way back to the list.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// Two side-by-side columns only when the window is actually wide enough - the Hadith tab's rule.
    private var usesColumnNavigation: Bool {
        guard #available(iOS 16.0, *) else { return false }
        guard horizontalSizeClass == .regular else { return false }
        return UIDevice.current.userInterfaceIdiom == .pad || UIDevice.current.userInterfaceIdiom == .mac
    }
    #endif

    #if os(iOS)
    // Semantic settings search: "make text bigger" finds the font-size controls even though no
    // entry contains those words. Tiny corpus (the hand-authored index), same engine + UX grammar
    // as every other AI search surface.
    @ObservedObject private var semanticEngine = SemanticSearchEngine.shared
    @State private var settingsAIHits: [SettingsSearchEntry] = []
    @State private var settingsAISearchTask: Task<Void, Never>?

    private static let settingsSemanticCorpusID = "settings-en"

    private func prepareSettingsSemanticCorpus() {
        guard SemanticSearchEngine.isSupported, !semanticEngine.isReady(Self.settingsSemanticCorpusID) else { return }
        // English in every interface language (`englishTitle`, and the `id` built from it): the corpus is
        // one English index whatever the interface shows, so it keeps the version it always had.
        let texts = SettingsSearchEntry.all.map { "\($0.englishTitle) \($0.path) \($0.keywords)" }
        let keys = SettingsSearchEntry.all.map(\.id)
        // The count alone kept a saved index whose entries had changed page (2026-12-13: Need a Hand?
        // moved under Help & Tips, same count): their new ids were never in it. FNV-1a over the texts,
        // not `Hasher`, which is seeded per launch.
        var digest: UInt64 = 0xcbf29ce484222325
        for byte in texts.joined(separator: "\n").utf8 {
            digest = (digest ^ UInt64(byte)) &* 0x100000001b3
        }
        semanticEngine.prepare(corpusID: Self.settingsSemanticCorpusID,
                               version: "v1-\(texts.count)-\(String(digest, radix: 36))", texts: texts, keys: keys)
    }

    private func runSettingsAISearch(query: String) {
        settingsAISearchTask?.cancel()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard SemanticSearchEngine.isSupported, trimmed.count >= 3, !trimmed.containsArabicScript else {
            if !settingsAIHits.isEmpty { settingsAIHits = [] }
            return
        }
        prepareSettingsSemanticCorpus()

        settingsAISearchTask = Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            let results = await semanticEngine.search(corpusID: Self.settingsSemanticCorpusID, query: trimmed, limit: 8)
            guard !Task.isCancelled else { return }
            let keys = await MainActor.run { semanticEngine.corpus(Self.settingsSemanticCorpusID)?.itemKeys }
            await MainActor.run {
                guard trimmed == settingsSearchText.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
                // Built from paths and titles: two entries sharing one must not trap.
                let byID = Dictionary(SettingsSearchEntry.all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
                settingsAIHits = results.compactMap { result -> SettingsSearchEntry? in
                    if let keys, keys.indices.contains(result.index) { return byID[keys[result.index]] }
                    guard SettingsSearchEntry.all.indices.contains(result.index) else { return nil }
                    return SettingsSearchEntry.all[result.index]
                }
                .filter { $0.isAvailable() }
            }
        }
    }
    #endif
    /// Apple Music-style: true while scrolling down, minimizing the floating search bar.
    @State private var barsCollapsed = false

    /// The destination shown when nothing is explicitly selected (single source of truth). Only the
    /// iPad/Mac split view opens on a pre-selected section, and it opens on Islam Settings, the one
    /// area that covers the whole app rather than one tab (Abu, 2026-09-25).
    private static let defaultDestination: SettingsDestination = .islamSettings

    private enum SettingsDestination: Hashable {
        #if HAS_ADHAN
        case notification
        case prayerSettings
        #endif
        #if HAS_QURAN
        case quranSettings
        #endif
        #if HAS_HADITH
        case hadithSettings
        #endif
        case islamSettings
        /// The home's doors under the areas (2026-12-13): each a selection like the hub rows, so its
        /// page fills the detail column rather than pushing inside the sidebar.
        case appearance
        case simpleMode
        case widgets
        /// Settings › Storage: what the app takes on the phone, and what can be given back.
        case storage
        case tashkeelAndMarks
        case tips
        case tutorials
        case about
        case reset
    }

    /// What re-identifies the iPad detail stack: the selected destination, or a re-tap of the same
    /// row (the token). One value drives both `.id` and the swap animation.
    private struct SettingsDetailIdentity: Hashable {
        let destination: SettingsDestination
        let token: Int
    }

    private var settingsDetailIdentity: SettingsDetailIdentity {
        SettingsDetailIdentity(
            destination: selectedDestination ?? Self.defaultDestination,
            token: settingsDetailRefreshToken
        )
    }

    /// Selecting a split destination, shared by the hub rows and the spotlight cards: re-tapping what
    /// is already selected bumps the token instead of doing nothing.
    private func selectSplitDestination(_ value: SettingsDestination) {
        withAnimation(.easeInOut) {
            if selectedDestination == value {
                settingsDetailRefreshToken &+= 1
            } else {
                selectedDestination = value
            }
        }
    }

    var body: some View {
        #if DEBUG
        let _ = LaunchClock.markOnce("settings root: first body")
        #endif
        let _ = RenderCounter.hit("SettingsView")
        let _ = ChangePrinter.hit(Self.self)
        navigationContainer
    }

    private var navigationContainer: some View {
        Group {
            #if os(iOS)
            if #available(iOS 16.0, *) {
                if usesColumnNavigation {
                    ListFirstSplitView {
                        settingsSplitList
                            .splitSidebarColumn()
                    } detail: {
                        // Detail gets its own NavigationStack so the sub-screen NavigationLinks
                        // (e.g. Quran settings → Recitation) push within the detail column instead of
                        // replacing the whole split. `.id` rebuilds it when the sidebar selection changes.
                        // Built when the tab is first opened, not behind the launch cover (`DetailColumnGate`).
                        DeferredDetailColumn(gate: .settings) {
                            NavigationStack {
                                settingsSplitDetail
                            }
                            .id(settingsDetailIdentity)
                            .animation(.easeInOut(duration: 0.25), value: settingsDetailIdentity)
                        }
                    }
                } else {
                    NavigationStack {
                        settingsList
                    }
                }
            } else {
                NavigationView {
                    settingsList
                }
                .navigationViewStyle(.stack)
            }
            #else
            WatchTabNavigation {
                settingsList
            }
            #endif
        }
    }

    // ONE list body + ONE chrome for both shapes (iPhone stack and iPad sidebar). The `List`
    // wrappers must differ (the sidebar needs `List(selection:)` for its highlight), but everything
    // inside and around them is shared - so an edit here can never fork between iPhone and iPad.

    private var settingsList: some View {
        #if os(iOS)
        // (The Classic Look switch used to be scrolled to here by "-scrollToClassicLook". It lives on
        // Appearance's Look and Feel page now: "-settingsOpen appearanceLook" lands on it.)
        settingsListChrome(
            ScrollViewReader { proxy in
                List { settingsListContent(split: false) }
                    #if DEBUG
                    // `-scrollToCredits`: the CREDITS section (What's New, the version) sits at the
                    // foot of the list, out of a headless screenshot's reach without this.
                    // The tab is built under the launch cover, so it waits for the reveal first.
                    .task {
                        guard ProcessInfo.processInfo.arguments.contains("-scrollToCredits") else { return }
                        await AppReveal.waitUntilRevealed()
                        try? await Task.sleep(nanoseconds: 1_200_000_000)
                        proxy.scrollTo(Self.creditsAnchor, anchor: .top)
                    }
                    #endif
            },
            disableNowPlayingInset: false
        )
        // The iPhone stack only: the iPad/Mac sidebar stays a list (see `usesGrid`).
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) { settingsMoreMenu }
        }
        #else
        List { settingsListContent(split: false) }
            .tabRootTitle("Settings")
            .applyConditionalListStyle()
        #endif
    }

    #if os(iOS)
    @available(iOS 16.0, *)
    private var settingsSplitList: some View {
        settingsListChrome(
            // The detail column's screens show the Now Playing bar; suppress the sidebar's copy or
            // recitation puts one identical bar in EACH column (the Quran tab's rule).
            List(selection: $selectedDestination) { settingsListContent(split: true) },
            disableNowPlayingInset: true
        )
    }

    /// The floating search bar, scroll-minimize, title, and wash - applied identically to both shapes.
    private func settingsListChrome<L: View>(_ list: L, disableNowPlayingInset: Bool) -> some View {
        list
            .collapseBarsOnScroll($barsCollapsed)
            .navigationTitle("Settings")
            // The ⓘ keeps the trailing slot on both shapes (the ⋯ More menu leads the iPhone stack only:
            // its grid switch means nothing to the iPad sidebar). One presenter for its sheet, on the
            // list, which the `-showAbout` launch argument raises too.
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) { aboutButton }
            }
            .sheet(isPresented: $showingAbout) {
                AboutAppView()
                    .smallMediumSheetPresentation()
            }
            // The Now Playing bar's inset (inside `applyConditionalListStyle`) must be applied BEFORE
            // the search bar's, because bottom safe-area insets stack outward: the one applied first
            // ends up nearest the content, and the one applied last sits below it. With the search bar
            // first, the player landed UNDER it (Abu, 2026-10-07: "ProgressView goes below the search
            // bar in settings"), which is the opposite of the Quran tab, where one inset stacks the
            // player above the search row (`QuranView.nowPlayingInset` then `bottomControls`).
            .applyConditionalListStyle(disableNowPlayingInset: disableNowPlayingInset)
            // As every page behind this one (2026-12-28).
            .compactListSectionSpacing()
            .adaptiveSafeArea(edge: .bottom) {
                settingsSearchBarInset
            }
            // Each door is pushed from the value that raised it (`pushDestination(item:)`): the target
            // and the flag are one state, so the page can never build without its target. (A flag
            // beside a target did exactly that, see `anyDoorOpen`.)
            .pushDestination(item: $profileDoor) { door in
                door.destination
            }
            .pushDestination(item: $gridDoor) { door in
                gridDestination(door)
            }
            #if DEBUG
            // `-openCredit <CreditItem.id>`: what a credit row in the search results does, headlessly.
            .debugPushDestination(isPresented: $debugOpenProfile) { ProfileView() }
            .debugPushDestination(isPresented: $debugOpenCredit) {
                if let id = Self.debugCreditID { CreditsView(presentedAsSheet: false, scrollTo: id) }
            }
            // `-settingsOpen prayer|notifications|quran|hadith|appearance`: that settings page pushed on
            // launch, so a page's own search bar ("-settingsPageSearch <q>") and rows can be screenshotted.
            .debugPushDestination(isPresented: $debugOpenSettingsPage) {
                if let destination = Self.debugSettingsPage(named: debugPushedPage) ?? Self.debugSettingsPage {
                    searchDestinationView(destination)
                }
            }
            // The walker's `settings:<page>` step: the same push mid-walk, so a page's opening can be
            // timed (`Scripts/qa/transition-screens.txt`, the settings-pages walk).
            .onReceive(NotificationCenter.default.publisher(for: Notification.Name("AlIslamDebugSettingsOpen"))) { note in
                debugPushedPage = note.object as? String
                debugOpenSettingsPage = true
            }
            // `-showCredits`: the Credits sheet, presented from the root. The tap's own sheet hangs off
            // the CREDITS row, which the lazy list has not built at launch, so setting its flag showed
            // nothing.
            .sheet(isPresented: $debugShowCredits) {
                CreditsView()
                    .smallMediumSheetPresentation()
            }
            .onAppear {
                // `-settingsSearch <query>` seeds the search a moment after the tab appears; `-showCredits`
                // presents the Credits sheet. Typing and tapping are not scriptable in the simulator.
                if let seeded = Self.launchValue("-settingsSearch"), settingsSearchText.isEmpty {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { settingsSearchText = seeded }
                }
                if ProcessInfo.processInfo.arguments.contains("-showCredits") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { debugShowCredits = true }
                }
                // `-showAbout`: the About sheet (the toolbar's ⓘ), presented from the root.
                if ProcessInfo.processInfo.arguments.contains("-showAbout") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { showingAbout = true }
                }
                if Self.debugCreditID != nil {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { debugOpenCredit = true }
                }
                if ProcessInfo.processInfo.arguments.contains("-openProfile") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { debugOpenProfile = true }
                }
                if Self.debugSettingsPage != nil {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { debugOpenSettingsPage = true }
                }
            }
            #endif
    }

    #if DEBUG
    @State private var debugOpenCredit = false
    @State private var debugShowCredits = false
    @State private var debugOpenProfile = false
    @State private var debugOpenSettingsPage = false
    /// The page the walker's `settings:<page>` step asked for; nil for the launch flag's page.
    @State private var debugPushedPage: String?

    private static var debugCreditID: String? { launchValue("-openCredit") }

    private static var debugSettingsPage: SettingsSearchEntry.Destination? {
        debugSettingsPage(named: launchValue("-settingsOpen"))
    }

    private static func debugSettingsPage(named name: String?) -> SettingsSearchEntry.Destination? {
        switch name {
        #if HAS_ADHAN
        case "prayer": return .prayerSettings
        case "prayerSky": return .prayerPage(.sky)
        case "prayerCalculation": return .prayerPage(.prayerCalculation)
        case "prayerOffsets": return .prayerPage(.manualOffsets)
        case "prayerNames": return .prayerPage(.customPrayerNames)
        case "timeFormat": return .prayerPage(.timeFormat)
        case "skyColors": return .skyColors
        case "travelingMode": return .prayerPage(.travelingMode)
        case "flightMode": return .prayerPage(.flightMode)
        case "notifications": return .notifications
        case "prayerReminders": return .notificationsPage(.prayerReminders)
        case "prayerRemindersMore": return .notificationsPage(.prayerRemindersMore)
        case "nagging": return .notificationsPage(.naggingMode)
        case "naggingOptions": return .notificationsPage(.naggingOptions)
        case "fastingReminders": return .notificationsPage(.fastingReminders)
        case "iqamah": return .notificationsPage(.iqamah)
        case "fastingTracker": return .fastingTracker
        #endif
        #if HAS_QURAN
        case "quran": return .quranSettings
        // The Quran sub-pages, so each can be screenshotted without a tap.
        case "quranRecitation": return .quranPage(.recitation)
        case "quranReading": return .quranPage(.readingView)
        case "quranArabic": return .quranPage(.arabicText)
        // The More Options pages behind Reading View and Arabic Text (2026-12-13).
        case "quranReadingMore": return .quranPage(.readingViewMore)
        case "quranArabicMore": return .quranPage(.arabicTextMore)
        case "quranEnglish": return .quranPage(.englishText)
        case "quranEnglishMore": return .quranPage(.englishTranslations)
        case "quranLanguages": return .quranPage(.otherLanguages)
        case "quranTestMode": return .quranPage(.testMode)
        case "quranFavorites": return .quranPage(.favorites)
        case "islamReminders": return .islamPage(.sunnahReminders)
        #endif
        #if HAS_HADITH
        case "hadith": return .hadithSettings
        case "hadithArabic": return .hadithPage(.arabicText)
        #endif
        case "islam": return .islamSettings
        // The Islam sub-pages, so each can be screenshotted without a tap.
        case "islamArabic": return .islamPage(.arabicText)
        case "islamAlphabet": return .islamPage(.alphabet)
        case "islamLibraries": return .islamPage(.libraries)
        case "aboutYou": return .aboutYou
        case "credits": return .credits
        case "youInNumbers": return .youInNumbers
        case "usageRecording": return .usageRecording
        case "simpleMode": return .simpleMode
        case "widgets": return .widgets
        case "storage": return .storage
        case "tashkeelAndMarks": return .tashkeelAndMarks
        case "reset": return .reset
        #if HAS_ICLOUD_BACKUP
        case "cloudBackup": return .cloudBackup
        case "cloudBackupMore": return .cloudBackupMore
        #endif
        case "tips": return .tips(nil)
        // An area's Help & Tips page (2026-12-13): `helpquran`, `helpadhan`, `helpnotifications` and so on.
        case let key? where key.hasPrefix("help"):
            return TipArea(rawValue: String(key.dropFirst(4))).map { .helpAndTips($0) }
        case "tipsAdhan": return .tips(.adhan)
        case "tipsNotifications": return .tips(.notifications)
        case "tipsQuran": return .tips(.quran)
        case "tipsHadith": return .tips(.hadith)
        case "tipsIslam": return .tips(.islam)
        case "tipsApp": return .tips(.app)
        // The two feature lists every settings page opens (2026-10-26), each screenshotted on its own.
        case "uniqueFeatures": return .featureList(.unique)
        case "beginnerFeatures": return .featureList(.beginner)
        case "appearance": return .appearance
        case "appearanceColors": return .appearancePage(.customColors)
        case "appearanceLook": return .appearancePage(.lookAndFeel)
        case "appearanceLookMore": return .appearancePage(.lookAndFeelMore)
        default: return nil
        }
    }

    private static func launchValue(_ argument: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let idx = arguments.firstIndex(of: argument), arguments.indices.contains(idx + 1) else { return nil }
        return arguments[idx + 1]
    }
    #endif

    /// The floating bottom search bar, shared by the iPhone list and the iPad sidebar so settings
    /// search works identically in both shapes.
    private var settingsSearchBarInset: some View {
        VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
            SearchBar(text: $settingsSearchText.animation(.easeInOut), placeholder: String(localized: "Search settings"))
                .onChange(of: settingsSearchText) { text in
                    runSettingsAISearch(query: text)
                }
                .onChange(of: semanticEngine.readyCorpora) { ready in
                    guard ready.contains(Self.settingsSemanticCorpusID), !settingsSearchText.isEmpty else { return }
                    runSettingsAISearch(query: settingsSearchText)
                }
                .minimizedBarStyle(barsCollapsed)
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
        .padding(.horizontal, 24)
        .padding(.bottom, BottomBarCushion.standard)
        .background(Color.white.opacity(0.00001))
    }
    #endif

    /// The list body both shapes share. On iOS, search results replace the sections while a query is
    /// typed - in the iPad sidebar each hit's legacy `NavigationLink(destination:)` opens in the
    /// DETAIL column (that is where a split view routes destination links from its first column).
    @ViewBuilder
    private func settingsListContent(split: Bool) -> some View {
        Group {
            #if os(iOS)
            if !settingsSearchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                settingsSearchResultsSection
            } else {
                settingsSections(split: split)
            }
            #else
            settingsSections(split: split)
            #endif
        }
        .themedListRowBackground()
    }

    /// Every Settings section, once. Only the hub and the doors under it swap their link grammar per
    /// shape (a push on iPhone, a selection in the iPad/Mac split); the watch keeps its own short list.
    ///
    /// The home since 2026-12-13 (Docs/Product/Settings Redesign Design.md, option A): the profile,
    /// the five areas, then three short cards of doors, GENERAL, HELP and THE APP, where Appearance,
    /// Simple Mode, Widgets, the spotlight cards and the credits had been drawn in full (about eight
    /// screens). Each of those is one door now; nothing was taken away.
    @ViewBuilder
    private func settingsSections(split: Bool) -> some View {
        // Above the settings themselves, because it is not a setting: it is the one place the app tells
        // you what you have done rather than asking what you want. iPhone/iPad only - the watch has
        // neither the room for the rings nor the stores (hadith, tasbih) the profile reads.
        #if os(iOS)
        // Three tiles across one row (Abu, 2026-09-22: "about you and icloud backup should be on the
        // same row as your progress as 3 grids"). Three NavigationLinks in one List row would all
        // fire on any tap (see `one-link-per-list-row`), so the tiles are Buttons writing ONE door
        // and the list owns the push; the iPad sidebar and iOS 15 fall back to three rows.
        ProfileTilesSection(rows: split || !Self.canPushProgrammatically) { door in
            openDoor { profileDoor = door }
        }
        #endif

        Group {
            #if os(iOS)
            if split, #available(iOS 16.0, *) {
                settingsHubSectionSplit
            } else if usesGrid(split: split) {
                settingsHubGridSection
            } else {
                settingsHubSection
            }
            #else
            settingsHubSection
            #endif
        }

        // No ADVANCED section here (Abu, 2026-09-22: "dont do one general advanced settings there,
        // do that for each one"): the hub hides nothing of its own, and each page below owns the
        // switch for its own second half.

        #if os(iOS)
        generalSection(split: split)
        helpSection(split: split)
        aboutSection(split: split)
        // The other apps close the home here; on the watch they close the About page instead, and the
        // Islam tab has them too.
        AlIslamAppsSection()
        #else
        appearanceSection
        aboutSection
        #endif
    }

    #if os(iOS)
    /// One door on the home: a push on iPhone, a selection filling the detail column in the iPad/Mac
    /// split, where a push would land inside the narrow sidebar.
    @ViewBuilder
    private func homeDoor<Destination: View>(
        _ title: String,
        systemImage: String,
        subtitle: String,
        tint: Color? = SettingsTint.appearance,
        value: String? = nil,
        split: Bool,
        selection: SettingsDestination,
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        if split, #available(iOS 16.0, *) {
            splitResourceLink(title: title, systemImage: systemImage, subtitle: subtitle, tint: tint, value: selection)
        } else {
            NavigationLink(destination: LazyDestination(build: destination)) {
                SettingsRowLabel(title: title, systemImage: systemImage, subtitle: subtitle, tint: tint, value: value)
            }
            .tint(settings.accentColor.color)
        }
    }

    /// How the whole app looks and reads. What is about the app itself (its storage, its permissions, the
    /// reset) is on the last card since 2026-12-28: this one had grown to seven rows.
    private func generalSection(split: Bool) -> some View {
        Section(header: SectionIconHeader(String(localized: "GENERAL"), icon: "gearshape.2.fill")) {
            homeDoor(String(localized: "Appearance"), systemImage: "paintpalette.fill",
                     subtitle: String(localized: "Theme, accent color, look and feel"),
                     split: split, selection: .appearance) {
                AppearanceSettingsScreen()
            }

            LanguageSettingsRow()

            homeDoor(TashkeelAndMarksDoor.title, systemImage: TashkeelAndMarksDoor.systemImage,
                     subtitle: TashkeelAndMarksDoor.subtitle, split: split, selection: .tashkeelAndMarks) {
                TashkeelAndMarksView()
            }

            homeDoor(WidgetsSettingsDoor.title, systemImage: WidgetsSettingsDoor.systemImage,
                     subtitle: WidgetsSettingsDoor.subtitle, split: split, selection: .widgets) {
                WidgetsSettingsView()
            }

            // The switch lives on its page now, above the list of what it moves and where.
            homeDoor(String(localized: "Simple Mode"), systemImage: "rectangle.compress.vertical",
                     subtitle: String(localized: "Keep each tab to its essentials"),
                     value: systemSettings.simpleMode ? String(localized: "On") : String(localized: "Off"),
                     split: split, selection: .simpleMode) {
                SimpleModeSettingsView()
            }
        }
    }

    /// Everything that teaches the app: the tips (with the ONLY IN AL-ISLAM cards at their head),
    /// the tutorials, and what changed in this version.
    private func helpSection(split: Bool) -> some View {
        Section(header: SectionIconHeader(String(localized: "HELP"), icon: "lightbulb.fill")) {
            homeDoor(String(localized: "All Tips & Tricks"), systemImage: "lightbulb.fill",
                     subtitle: String(localized: "\(TipCatalog.all.filter { $0.isAvailable() }.count) things that are easy to miss"),
                     split: split, selection: .tips) {
                TipsHubView()
            }

            homeDoor(String(localized: "Tutorials"), systemImage: TutorialTab.doorSymbol,
                     subtitle: String(localized: "Each tab from the basics, and the welcome"),
                     split: split, selection: .tutorials) {
                TutorialsSettingsView()
            }

            whatsNewButton
        }
    }

    /// The app itself: who made it and how to reach him (the ⓘ's page, pushed), a review, what it takes on
    /// this device, its permissions, and the door to the reset page last.
    private func aboutSection(split: Bool) -> some View {
        Section(header: SectionIconHeader(String(localized: "THE APP"), icon: "info.circle.fill")) {
            homeDoor(String(localized: "about.app", defaultValue: "About \(AppIdentifiers.displayName)"),
                     systemImage: "scroll.fill",
                     subtitle: String(localized: "Credits, website, contact"),
                     tint: SettingsTint.credits, split: split, selection: .about) {
                AboutAppView(presentedAsSheet: false)
            }
            // `-scrollToCredits` (DEBUG) lands here: the foot of the list, out of a headless shot's reach.
            .id(Self.creditsAnchor)

            leaveReviewButton

            homeDoor(StorageDoor.title, systemImage: StorageDoor.systemImage,
                     subtitle: StorageDoor.subtitle, split: split, selection: .storage) {
                StorageView()
            }

            openAppSettingsButton

            homeDoor(String(localized: "Reset All Settings"), systemImage: ResetSettingsView.systemImage,
                     subtitle: String(localized: "Keep what you made, or erase everything"),
                     tint: .red, split: split, selection: .reset) {
                ResetSettingsView()
            }
        }
    }
    #endif

    #if os(iOS)
    @ViewBuilder
    private var settingsSplitDetail: some View {
        Group {
            switch selectedDestination ?? Self.defaultDestination {
            #if HAS_ADHAN
            case .notification:
                NotificationView()
            case .prayerSettings:
                SettingsAdhanView(showNotifications: false)
            #endif
            #if HAS_QURAN
            case .quranSettings:
                SettingsQuranView()
            #endif
            #if HAS_HADITH
            case .hadithSettings:
                SettingsHadithView(presentedAsSheet: false)
            #endif
            case .islamSettings:
                SettingsIslamView()
            case .appearance:
                AppearanceSettingsScreen()
            case .simpleMode:
                SimpleModeSettingsView()
            case .widgets:
                WidgetsSettingsView()
            case .storage:
                StorageView()
            case .tashkeelAndMarks:
                TashkeelAndMarksView()
            case .tips:
                TipsHubView()
            case .tutorials:
                TutorialsSettingsView()
            case .about:
                AboutAppView(presentedAsSheet: false)
            case .reset:
                ResetSettingsView()
            }
        }
    }
    #endif

    #if os(iOS)
    // MARK: - Settings search
    //
    // The index is COMPOSED from per-screen entry lists that live NEXT TO the screens they describe
    // (see `SettingsSearchEntry`) - this file only concatenates them. To add/remove a setting's entry,
    // edit the `SettingsSearchEntry` extension at the bottom of the file that owns the control.

    // The whole index is `SettingsSearchEntry.all`, the ranking `SettingsSearchEntry.rank`, and the
    // destination mapping `SettingsSearchDestinationView` (SettingsSearch.swift): the per-page search
    // bars share all three with this root search.

    @ViewBuilder
    private func searchDestinationView(_ destination: SettingsSearchEntry.Destination) -> some View {
        SettingsSearchDestinationView.view(for: destination)
    }

    private var settingsSearchResults: [SettingsSearchEntry] {
        SettingsSearchEntry.rank(SettingsSearchEntry.all, query: settingsSearchText)
    }

    @ViewBuilder
    private var settingsSearchResultsSection: some View {
        let results = settingsSearchResults
        // AI hits the keyword pass also found would render twice - keep them keyword-side (they
        // carry the match highlight there) and let the AI section surface only the extras.
        let keywordIDs = Set(results.map(\.id))
        let aiOnly = settingsAIHits.filter { !keywordIDs.contains($0.id) }

        if !aiOnly.isEmpty {
            Section(header: SectionPillHeader(title: String(localized: "AI MATCHES"), count: aiOnly.count, icon: "sparkles")) {
                ForEach(aiOnly) { entry in
                    settingsSearchResultRow(entry)
                }
            }
        }

        Section(header: SectionPillHeader(title: String(localized: "SETTING RESULTS"), count: results.count, icon: "magnifyingglass")) {
            if results.isEmpty {
                EmptyStateView(message: Text(aiOnly.isEmpty ? String(localized: "No settings match your search.") : String(localized: "No keyword matches. See the AI results above.")),
                               symbol: "magnifyingglass", size: aiOnly.isEmpty ? .page : .row)
            }

            ForEach(results) { entry in
                settingsSearchResultRow(entry)
            }
        }
    }

    private func settingsSearchResultRow(_ entry: SettingsSearchEntry) -> some View {
        NavigationLink(destination: LazyDestination {
            searchDestinationView(entry.destination)
                .revealsAdvancedSettings(entry.advanced)
        }) {
            SettingsSearchResultRow(entry: entry, query: settingsSearchText)
        }
    }


    #endif

    private func resourceLink<Destination: View>(
        title: String,
        systemImage: String,
        subtitle: String? = nil,
        tint: Color? = nil,
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        // LazyDestination, same as IslamView: building the destination eagerly meant every body pass of this
        // tab constructed the full Adhan/Quran/Notification settings trees - on the watch, where TabView
        // re-evaluates neighbouring tabs on every swipe, that WAS the tab-switch lag into Settings.
        NavigationLink(destination: LazyDestination(build: destination)) {
            toolLabel(title, systemImage: systemImage, subtitle: subtitle, chipTint: tint)
        }
        .tint(settings.accentColor.color)
    }

    /// A settings row in the iOS Settings app's visual grammar, tinted the app's way: the icon on a
    /// small accent-gradient chip, an optional caption under the title. `chipTint` overrides the
    /// accent (the reset row goes red).
    private func toolLabel(_ title: String, systemImage: String, subtitle: String? = nil, chipTint: Color? = nil) -> some View {
        #if os(watchOS)
        // The door row every other watch page draws; its caption is an iPhone luxury.
        return SettingsRowLabel(title: title, systemImage: systemImage, tint: chipTint)
        #else
        return HStack(spacing: 12) {
            AccentIconChip(systemImage: systemImage, tint: chipTint)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .foregroundColor(.primary)

                // Two lines where one won't hold it, rather than shrinking and then cutting ("How to add
                // them, every widget, and wh..." at the largest standard text size, 2026-12-10), and
                // as many as it needs at the accessibility sizes (see `SettingsRowLabel.stacks`).
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                }
            }
        }
        .padding(.vertical, 3)
        #endif
    }

    @available(iOS 16.0, *)
    private func splitResourceLink(
        title: String,
        systemImage: String,
        subtitle: String? = nil,
        tint: Color? = nil,
        value: SettingsDestination
    ) -> some View {
        // A Button (not `NavigationLink(value:)`) so a re-tap of the ALREADY-selected row still
        // responds - it pops that section back to its root via the refresh token. The `.tag` keeps
        // the row addressable by the selection (keyboard and pointer), the Islam sidebar's pattern.
        //
        // The HIGHLIGHT is drawn here, not left to `List(selection:)` (Abu, 2026-10-05: "sometimes
        // it gets highlighted then it stops sometimes it doesnt highlight at all"). Three separate
        // things were destroying the native selection bed, which is why it looked intermittent:
        //   1. `.buttonStyle(.plain)` consumes the tap, so the List never routes a selection gesture
        //      and never draws a bed - the `.tag` makes the row addressable, not highlighted.
        //   2. `themedListRowBackground()` (applied to this whole list) sets `.listRowBackground`,
        //      which REPLACES the cell background - including the bed - on Sepia, Gray and Custom.
        //   3. "Default List View" off makes every list `.listStyle(.plain)`, which draws no bed at
        //      all, and the style is latched at first appear, so it changes only after a relaunch.
        // The row's own cell background (`rowSelectionHighlight`) survives all three.
        Button {
            settings.hapticFeedback()
            selectSplitDestination(value)
        } label: {
            toolLabel(title, systemImage: systemImage, subtitle: subtitle, chipTint: tint)
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
        .tag(value)
        .tint(settings.accentColor.color)
        .rowSelectionHighlight(selectedDestination == value)
    }

    /// The four settings destinations as ONE card - the old one-row-per-section layout spent most
    /// of the screen on headers. Notifications shown on watchOS too (it supports local notifications).
    /// Each area wears its own fixed colour (`SettingsTint`: prayer yellow, Quran green, hadith blue),
    /// the iOS Settings app's grammar. Every page behind these rows carries its own search bar.
    ///
    /// No header, in any of its three shapes (2026-12-28; the watch never had one): SETTINGS under a page
    /// titled Settings named nothing.
    @ViewBuilder
    private var settingsHubSection: some View {
        #if HAS_ADHAN && os(iOS)
        notificationsSection
        #endif

        Section {
            #if HAS_ADHAN
            #if !os(iOS)
            notificationsRow
            #endif
            resourceLink(title: String(localized: "Prayer Settings"), systemImage: "safari.fill",
                         subtitle: String(localized: "Calculation, offsets, travel, sky"), tint: SettingsTint.prayer) {
                SettingsAdhanView(showNotifications: false)
            }
            #endif
            #if HAS_QURAN
            resourceLink(title: String(localized: "Quran Settings"), systemImage: "character.book.closed.ar",
                         subtitle: String(localized: "Fonts, tajweed, reciters, themes"), tint: SettingsTint.quran) {
                SettingsQuranView()
            }
            #endif
            #if os(iOS)
            #if HAS_HADITH
            resourceLink(title: String(localized: "Hadith Settings"), systemImage: "text.book.closed.fill",
                         subtitle: String(localized: "Arabic and English, reading view"), tint: SettingsTint.hadith) {
                SettingsHadithView(presentedAsSheet: false)
            }
            #endif
            // The fourth area, in its tab's own red (see `SettingsTint.islam`).
            resourceLink(title: String(localized: "Islam Settings"), systemImage: "moon.stars.fill",
                         subtitle: String(localized: "Arabic font, libraries, reminders"),
                         tint: SettingsTint.islam) {
                SettingsIslamView()
            }
            #endif
        }
    }

    #if HAS_ADHAN
    private var notificationsRow: some View {
        resourceLink(title: String(localized: "Notifications"), systemImage: "bell.badge.fill",
                     subtitle: NotificationView.doorSubtitle, tint: SettingsTint.notifications) {
            NotificationView()
        }
    }
    #endif

    #if HAS_ADHAN && os(iOS)
    /// Notifications on a card of its own over the four areas, the same row as a list and as a grid (Abu,
    /// 2026-12-28: "Make notifications distinct"): it is about every tab, and among them it read as a fifth.
    private var notificationsSection: some View {
        Section { notificationsRow }
    }
    #endif

    #if os(iOS)
    /// The hub in grid mode: the four areas two by two in the tab bar's order (Prayer, Quran / Hadith,
    /// Islam), under Notifications' own card. The same
    /// pages as the rows, by name alone: the lines that said what each page holds are the list's
    /// (Abu, 2026-11-25: "Get rid of grid mode descriptions for settings like calculation, offsets,
    /// etc"). A tile is a name under its symbol, as on the Islam tab.
    @ViewBuilder
    private var settingsHubGridSection: some View {
        #if HAS_ADHAN
        notificationsSection
        #endif

        Section {
            VStack(spacing: 8) {
                #if HAS_ADHAN && HAS_QURAN && HAS_HADITH
                SettingsGridTileRow {
                    prayerGridTile
                    quranGridTile
                }

                SettingsGridTileRow {
                    SettingsGridTile(title: String(localized: "Hadith Settings"), systemImage: "text.book.closed.fill",
                                     tint: SettingsTint.hadith, prominent: true) { openGrid(.hadith) }
                    islamGridTile
                }
                #else
                // A companion app's one area beside Islam Settings, on one row.
                SettingsGridTileRow {
                    #if HAS_ADHAN
                    prayerGridTile
                    #endif
                    #if HAS_QURAN
                    quranGridTile
                    #endif
                    islamGridTile
                }
                #endif
            }
            .padding(.vertical, 1)
        }
    }

    #if HAS_ADHAN
    private var prayerGridTile: some View {
        SettingsGridTile(title: String(localized: "Prayer Settings"), systemImage: "safari.fill",
                         tint: SettingsTint.prayer, prominent: true) { openGrid(.prayer) }
    }
    #endif

    #if HAS_QURAN
    private var quranGridTile: some View {
        SettingsGridTile(title: String(localized: "Quran Settings"), systemImage: "character.book.closed.ar",
                         tint: SettingsTint.quran, prominent: true) { openGrid(.quran) }
    }
    #endif

    private var islamGridTile: some View {
        SettingsGridTile(title: String(localized: "Islam Settings"), systemImage: "moon.stars.fill",
                         tint: SettingsTint.islam,
                         prominent: true) { openGrid(.islam) }
    }
    #endif

    @available(iOS 16.0, *)
    @ViewBuilder
    private var settingsHubSectionSplit: some View {
        #if HAS_ADHAN
        Section {
            splitResourceLink(title: String(localized: "Notifications"), systemImage: "bell.badge.fill",
                              subtitle: NotificationView.doorSubtitle, tint: SettingsTint.notifications, value: .notification)
        }
        #endif

        Section {
            #if HAS_ADHAN
            splitResourceLink(title: String(localized: "Prayer Settings"), systemImage: "safari.fill",
                              subtitle: String(localized: "Calculation, offsets, travel, sky"), tint: SettingsTint.prayer, value: .prayerSettings)
            #endif
            #if HAS_QURAN
            splitResourceLink(title: String(localized: "Quran Settings"), systemImage: "character.book.closed.ar",
                              subtitle: String(localized: "Fonts, tajweed, reciters, themes"), tint: SettingsTint.quran, value: .quranSettings)
            #endif
            #if HAS_HADITH
            splitResourceLink(title: String(localized: "Hadith Settings"), systemImage: "text.book.closed.fill",
                              subtitle: String(localized: "Arabic and English, reading view"), tint: SettingsTint.hadith, value: .hadithSettings)
            #endif
            splitResourceLink(title: String(localized: "Islam Settings"), systemImage: "moon.stars.fill",
                              subtitle: String(localized: "Arabic font, libraries, reminders"),
                              tint: SettingsTint.islam, value: .islamSettings)
        }
    }

    #if !os(iOS)
    /// The watch's theme and accent, on its one list: the phone's are behind GENERAL's Appearance door.
    private var appearanceSection: some View {
        Section(header: SectionIconHeader(String(localized: "APPEARANCE"), icon: "paintpalette.fill")) {
            SettingsAppearanceView()
        }
    }
    #endif

    #if os(iOS)
    /// The row `-scrollToCredits` (DEBUG) scrolls to: About Al-Islam on THE APP card.
    static let creditsAnchor = "settings-credits"
    #else
    /// The watch's ABOUT: one door, as on the phone. The credits, the two addresses, the version and the
    /// other apps were drawn in full here until 2026-12-15, two screens of reading under three doors.
    private var aboutSection: some View {
        Section {
            resourceLink(title: String(localized: "about.app", defaultValue: "About \(AppIdentifiers.displayName)"),
                         systemImage: "scroll.fill", tint: SettingsTint.credits) {
                WatchAboutView()
            }
        }
    }
    #endif

    #if os(iOS)
    private var whatsNewButton: some View {
        Button {
            settings.hapticFeedback()
            showingWhatsNew = true
        } label: {
            toolLabel(String(localized: "What's New"), systemImage: "sparkles",
                      subtitle: String(localized: "What changed in version \(WhatsNewCenter.installedVersion)").localizedDigits)
        }
        .sheet(isPresented: $showingWhatsNew) {
            WhatsNewView(releases: WhatsNewCatalog.releases)
                .smallMediumSheetPresentation(startLarge: true)
        }
    }
    #endif

    @ViewBuilder
    private var leaveReviewButton: some View {
        #if os(iOS)
        Button {
            leaveReview()
        } label: {
            toolLabel(String(localized: "Leave a Review"), systemImage: "star.bubble.fill",
                      subtitle: String(localized: "On the App Store"))
        }
        .contextMenu {
            Text("Review")
                .foregroundStyle(.secondary)

            Button {
                settings.hapticFeedback()
                AppClipboard.copy("itms-apps://itunes.apple.com/app/id\(AppIdentifiers.appStoreID)?action=write-review")
            } label: {
                HStack {
                    Image(systemName: "doc.on.doc")
                    Text("Copy Website")
                }
            }
        }
        #endif
    }

    @ViewBuilder
    private var openAppSettingsButton: some View {
        #if os(iOS)
        Button {
            settings.hapticFeedback()
            openAppSettings()
        } label: {
            // "App Settings" on a page called Settings says nothing about where it goes: the caption does.
            toolLabel(String(localized: "Open App Settings"), systemImage: "gearshape.fill",
                      subtitle: String(localized: "Permissions, in the Settings app"), chipTint: SettingsTint.credits)
        }
        #endif
    }

    #if os(iOS)
    private func leaveReview() {
        settings.hapticFeedback()

        // No withAnimation: opening a URL animates nothing, and the empty transaction leaked a
        // .smooth() curve onto any incidental state change on the same runloop tick.
        do {
            if let url = URL(string: "itms-apps://itunes.apple.com/app/id\(AppIdentifiers.appStoreID)?action=write-review") {
                UIApplication.shared.open(url)
            }
        }
    }

    private func openAppSettings() {
        settings.hapticFeedback()

        do {
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            }
        }
    }
    #endif

}

#if os(watchOS)
/// The watch's About page: the app's picture and version, who made it, how to reach him, and the other
/// apps. What the phone keeps behind the same door, without its lists of sources and licenses.
private struct WatchAboutView: View {
    @Environment(\.appearance) private var appearance

    private var version: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0").localizedDigits
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 10) {
                    Image("\(AppIdentifiers.appName) Tile")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 42, height: 42)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 0) {
                        Text(AppIdentifiers.displayName)
                            .font(.headline)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text("Version \(version)")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 6)
                .accessibilityElement(children: .combine)
                .watchBareRow(vertical: 2)
            }

            Section {
                Text(String(localized: "Made by Abubakr Elmallah, who was a 17-year-old high school student when this app was made.\n\nSpecial thanks to my parents and to Mr. Joe Silvey, my English teacher and Muslim Student Association Advisor.").localizedDigits)
                    .font(.footnote)
                    .foregroundColor(.primary)
            }

            // No "Website:" or "Contact:" labels: the two addresses name themselves. One line each,
            // a little smaller on the narrow faces, where the second broke in the middle of its name.
            Section {
                address("abubakrelmallah.com")
                address("contact@abubakrelmallah.com")
            }

            AlIslamAppsSection()
        }
        .navigationTitle(String(localized: "about.app", defaultValue: "About \(AppIdentifiers.displayName)"))
        .applyConditionalListStyle()
    }

    private func address(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.footnote)
            .foregroundColor(appearance.accent)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
#endif

#if os(iOS)
/// The appearance section as its own pushable screen - search results need a destination, and the
/// section otherwise lives inline on the Settings tab with nothing to navigate to.
#if os(iOS)
/// The interface language (Arabic, 2026-10-24). The row names the language on screen and opens the
/// app's own picker (`AppLanguagePickerView`, 2026-11-29). Until then it opened the Settings app's
/// page for Al-Islam, where iOS keeps the per-app choice, and that page has no Language row at all
/// on a phone with a single preferred language: for those readers this row led nowhere. The picker
/// still has the door to that page. On the Settings home's GENERAL card and on Appearance, where
/// the search's Language result lands (2026-12-13).
struct LanguageSettingsRow: View {
    private let settings = Settings.shared
    @State private var showingLanguagePicker = false

    var body: some View {
        Button {
            settings.hapticFeedback()
            showingLanguagePicker = true
        } label: {
            SettingsRowLabel(
                title: String(localized: "Language"),
                systemImage: "globe",
                subtitle: String(localized: "Read the app in another language"),
                value: Locale(identifier: AppLanguage.code).localizedString(forLanguageCode: AppLanguage.code)?
                    .localizedCapitalized,
                showsChevron: true
            )
        }
        .foregroundStyle(.primary)
        .sheet(isPresented: $showingLanguagePicker) {
            AppLanguagePickerView()
                .smallMediumSheetPresentation()
        }
    }
}
#endif

struct AppearanceSettingsScreen: View {
    var body: some View {
        SettingsScopedSearch(scope: .appearance, resolve: { destination in
            if case .appearancePage(let page) = destination { return AnyView(AppearancePageView(page: page)) }
            return nil
        }) {
            SettingsAppearanceView()
        }
        .navigationTitle("Appearance")
    }
}

extension SettingsSearchEntry {
    static let appearanceEntries: [SettingsSearchEntry] = appearanceControlEntries.filter { entry in
        LaunchTab.isOffered || entry.englishTitle != "Open the App On"
    }

    private static let appearanceControlEntries: [SettingsSearchEntry] = [
        .init(title: "Accent Color", path: "Appearance", keywords: "green color swatch tint theme multicolor each tab", destination: .appearance),
        .init(title: "Language", path: "Appearance", keywords: "language arabic english interface translate عربي العربية", destination: .appearance),
        .init(title: "App Theme (Light / Dark / Sepia / Gray)", path: "Appearance", keywords: "dark mode light mode night reading sepia gray paper background", destination: .appearance),
        .init(title: "Custom Background Color", path: "Appearance → Custom Colors", keywords: "custom color background hex picker theme", destination: .appearancePage(.customColors)),
        .init(title: "Custom Accent Color", path: "Appearance → Custom Colors", keywords: "custom color accent hex picker tint own", destination: .appearancePage(.customColors)),
        .init(title: "Top Accent Glow", path: "Appearance → Custom Colors", keywords: "glow wash gradient accent top background flat hide al islam green yellow brand", destination: .appearancePage(.customColors)),
        .init(title: "Open the App On", path: "Appearance → Look and Feel", keywords: "launch start first tab open adhan quran hadith islam default home landing", destination: .appearancePage(.lookAndFeel)),
        .init(title: "Default List View", path: "Appearance → Look and Feel → More Options", keywords: "list style plain grouped inset layout", destination: .appearancePage(.lookAndFeelMore)),
        .init(title: "Classic Look (No Liquid Glass)", path: "Appearance → Look and Feel", keywords: "liquid glass classic look performance faster battery low power mode ios 26 old design", destination: .appearancePage(.lookAndFeel), isAvailable: {
            if #available(iOS 26.0, *) { return true }
            return false
        }),
        .init(title: "Liquid Glass Everywhere", path: "Appearance → Look and Feel → More Options", keywords: "liquid glass everywhere more glass glassy shiny tiles cards buttons pills old look before clear tinted transparency slider", destination: .appearancePage(.lookAndFeelMore), isAvailable: {
            if #available(iOS 26.0, *) { return true }
            return false
        }),
        .init(title: "Show Juz Numbers", path: "Appearance → Look and Feel", keywords: "juz numbers 1 30 side right edge index rail jump scrub scrubber quran tab surah list overwhelming busy hide", destination: .appearancePage(.lookAndFeel)),
        .init(title: "Show Side Numbers", path: "Appearance → Look and Feel → More Options", keywords: "side numbers right edge index rail jump scrub scrubber ayah hadith chapter names hisn list overwhelming busy hide", destination: .appearancePage(.lookAndFeelMore)),
        .init(title: "Haptic Feedback", path: "Appearance → Look and Feel", keywords: "vibration taptic buzz feedback toggle", destination: .appearancePage(.lookAndFeel)),
        .init(title: "Keep Screen On", path: "Appearance → Look and Feel", keywords: "screen display awake on sleep dim lock auto-lock autolock idle timer turn off stay always quran reading battery", destination: .appearancePage(.lookAndFeel)),
        .init(title: "Arabic Tashkeel", path: "Settings → Tashkeel and Marks", keywords: "tashkeel tashkil harakat vowels vowel marks diacritics signs fatha kasra damma arabic hide show off on bare letters", destination: .tashkeelAndMarks),
        .init(title: "Quranic Sukoon", path: "Settings → Tashkeel and Marks", keywords: "sukoon sukun jazm mark no vowel uthmani mushaf script spelling hadith dua islam arabic quranic writing", destination: .tashkeelAndMarks),
        .init(title: "Quranic Madd", path: "Settings → Tashkeel and Marks", keywords: "madd madda maddah alif hamza long uthmani mushaf script spelling hadith dua islam arabic quranic writing", destination: .tashkeelAndMarks),
        .init(title: "Transliteration Marks", path: "Settings → Tashkeel and Marks", keywords: "transliteration marks diacritics dots lines macron letters under accents plain english spelling hide show off on", destination: .tashkeelAndMarks, isAvailable: { AppLanguage.offersMarksChoice }),
        .init(title: "Simple Mode", path: "Settings", keywords: "simple simpler busy clutter cluttered overwhelming overwhelmed essentials less minimal declutter calm fewer buttons", destination: .simpleMode),
        .init(title: "Need a Hand? on Every Tab", path: "Appearance → Look and Feel", keywords: "help shortcuts need a hand need help praying reading questions rows doors tabs hide show all nagging beginner transliteration", destination: .appearancePage(.lookAndFeel)),
        .init(title: "Play the Launch Screen", path: "Appearance → Look and Feel → More Options", keywords: "launch screen opening animation splash intro logo replay again see", destination: .appearancePage(.lookAndFeelMore)),
        .init(title: "Show the Welcome Again", path: "Appearance → Look and Feel → More Options", keywords: "welcome splash onboarding intro first launch pages tutorial walkthrough replay again reopen start over", destination: .appearancePage(.lookAndFeelMore)),
    ]
}

// MARK: - The tab the app opens on

/// The four tabs the app can open on (`Settings.launchTabRaw`). Settings itself is not offered:
/// nobody opens an app to change it.
enum LaunchTab: String, CaseIterable, Identifiable {
    case adhan, quran, hadith, islam

    var id: String { rawValue }

    /// See `SettingsAppearancePage.offersLaunchTab`: Al-Islam only.
    static var isOffered: Bool { SettingsAppearancePage.offersLaunchTab }

    var title: String {
        switch self {
        case .adhan: return AppLanguage.adhanTab
        case .quran: return String(localized: "Quran")
        case .hadith: return String(localized: "Hadith")
        case .islam: return String(localized: "Islam")
        }
    }
}

extension Settings {
    var launchTab: LaunchTab {
        get { LaunchTab(rawValue: launchTabRaw) ?? .adhan }
        set { launchTabRaw = newValue.rawValue }
    }
}

/// "Open the App On": one control, on Appearance's Look and Feel page only. About You carried a
/// second copy (where Abu first went looking for it, under a toggle whose name read as if it did
/// this) until he asked for it to live on Look and Feel alone (2026-09-25).
struct LaunchTabPicker: View {
    private let settings = Settings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Plain, never animated: an animated selection binding makes the segmented indicator slide,
    /// snap back and slide again.
    private var selection: Binding<LaunchTab> {
        Binding(
            get: { settings.launchTab },
            set: { newValue in
                settings.launchTab = newValue
                settings.launchTabChosen = true
            }
        )
    }

    var body: some View {
        VStack(alignment: .leading) {
            Text("Open the App On")

            Picker("Open the App On", selection: selection) {
                ForEach(LaunchTab.allCases) { tab in
                    Text(tab.title).tag(tab)
                }
            }
            .pickerStyle(SegmentedPickerStyle())
            .onChange(of: settings.launchTabRaw) { _ in settings.hapticFeedback() }
        }
    }

    /// The note under the picker, as its section's footer on Look and Feel.
    static let footer = String(localized: "The tab you land on when the app opens. A notification or a reminder you tap still opens where it points.")
}

/// "Keep Screen On": Never (the default), In the Quran, Always (Abu, 2026-10-27). Look and Feel
/// only. See `ScreenWakeLock` for what each holds and the narrow holds it never turns off.
struct KeepScreenOnPicker: View {
    private let settings = Settings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Plain, never animated (see `LaunchTabPicker`). The new choice is applied at once: "Always"
    /// should hold the screen from the moment it is picked, not from the next launch.
    private var selection: Binding<Settings.KeepScreenOn> {
        Binding(
            get: { settings.keepScreenOn },
            set: { newValue in
                settings.keepScreenOn = newValue
                ScreenWakeLock.shared.reassert()
            }
        )
    }

    var body: some View {
        VStack(alignment: .leading) {
            Text("Keep Screen On")

            Picker("Keep Screen On", selection: selection) {
                ForEach(Settings.KeepScreenOn.offered) { choice in
                    Text(choice.title).tag(choice)
                }
            }
            .pickerStyle(SegmentedPickerStyle())
            .onChange(of: systemSettings.keepScreenOnRaw) { _ in settings.hapticFeedback() }
        }
    }

    /// The note under the picker, as its section's footer on Look and Feel: one line for the
    /// chosen setting, as every segmented picker in Settings reads.
    static func footer(for choice: Settings.KeepScreenOn) -> String {
        switch choice {
        case .never:
            #if HAS_QURAN
            return String(localized: "Dims as usual, except while a recitation highlights")
            #else
            return String(localized: "The screen dims and locks as usual")
            #endif
        case .quran: return String(localized: "While a surah is open, in the list or on the page")
        case .always: return String(localized: "Whenever the app is open; uses more battery")
        }
    }
}

// MARK: - Appearance sub-screens

/// One of Appearance's two sub-screens (`SettingsAppearancePage`): the controls that used to run
/// down the Settings tab under the swatches, unchanged, one push away.
struct AppearancePageView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let page: SettingsAppearancePage

    var body: some View {
        List {
            Group {
                switch page {
                case .customColors: customColorsSections
                case .lookAndFeel: lookAndFeelSections
                case .lookAndFeelMore: lookAndFeelMoreSections
                }
            }
            .themedListRowBackground()
        }
        // More Options holds the "Default List View" switch, so it restyles live (G3); Look and Feel,
        // one back, follows along so the two never show different list looks side by side.
        .applyConditionalListStyle(followsListViewLive: page != .customColors)
        .navigationTitle(page.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Custom Colors

    /// Reads/writes the stored custom hex; picking a color also switches the active accent to `.custom`.
    private var customAccentColorBinding: Binding<Color> {
        Binding(
            get: { Color(hex: settings.customAccentColorHex) ?? .green },
            set: { newColor in
                settings.customAccentColorHex = newColor.hexString
                settings.accentColor = .custom
            }
        )
    }

    /// On = custom accent is active (color picker enabled). Off = revert to the app's default accent
    /// (Multicolor where it is offered).
    private var customColorEnabledBinding: Binding<Bool> {
        Binding(
            get: { settings.accentColor == .custom },
            set: { isOn in
                settings.accentColor = isOn ? .custom : AppIdentifiers.defaultAccent
            }
        )
    }

    /// Reads/writes the stored custom background hex; picking a color also switches the active theme to `custom`.
    private var customBackgroundColorBinding: Binding<Color> {
        Binding(
            get: { Color(hex: settings.customBackgroundColorHex) ?? .gray },
            set: { newColor in
                settings.customBackgroundColorHex = newColor.hexString
                settings.colorSchemeString = "custom"
            }
        )
    }

    /// On = custom background theme is active. Off = revert to the System theme.
    private var customBackgroundEnabledBinding: Binding<Bool> {
        Binding(
            get: { settings.colorSchemeString == "custom" },
            set: { isOn in
                settings.colorSchemeString = isOn ? "custom" : "system"
            }
        )
    }

    /// One line: color well, label, then a toggle tinted with the custom color itself (not the accent).
    private func colorRow(_ title: String, caption: String, color: Binding<Color>, enabled: Binding<Bool>, tint: Color) -> some View {
        HStack(spacing: 12) {
            ColorPicker("", selection: color, supportsOpacity: false)
                .labelsHidden()
                .accessibilityLabel(title)

            Toggle(isOn: enabled) { SettingsControlLabel(title: title, caption: caption) }
                .tint(tint)
        }
        .rowSeparatorAtTitle(inset: 40)
    }

    @ViewBuilder
    private var customColorsSections: some View {
        Section {
            colorRow(String(localized: "Custom Background"), caption: String(localized: "Any color, with text that stays readable"),
                     color: customBackgroundColorBinding, enabled: customBackgroundEnabledBinding,
                     tint: Color(hex: settings.customBackgroundColorHex) ?? .gray)
                .onChange(of: settings.colorSchemeString) { _ in settings.hapticFeedback() }

            colorRow(String(localized: "Custom Color"), caption: String(localized: "Your own accent instead of the swatches"),
                     color: customAccentColorBinding, enabled: customColorEnabledBinding,
                     tint: Color(hex: settings.customAccentColorHex) ?? .green)
                .onChange(of: settings.accentColor) { _ in settings.hapticFeedback() }
        } header: {
            Text("YOUR OWN COLORS")
        }

        // A row each (2026-11-25, Design Grammar section 3): a switch and the switch that hangs
        // under it shared one row here and under Show Liquid Glass, so no line ran between them.
        Section {
            SettingsPictureToggle(String(localized: "Top Accent Glow"), caption: String(localized: "A soft wash of your accent atop each screen"), isOn: $appearanceSettings.showAccentGlow, picture: .accentGlow)

            // Only with one color for the whole app. Under Multicolor each tab glows in its own, and this painted
            // over all of them (Abu, 2026-12-29: "hide Al-Islam glow when multicolor").
            if settings.showAccentGlow, !settings.wearsMulticolor {
                SettingsPictureToggle(String(localized: "Al-Islam Glow"), caption: String(localized: "Al-Islam's yellow and green instead"),
                                      isOn: $appearanceSettings.alIslamGlow, picture: .alIslamGlow)
                .settingsDependent()
            }
        } header: {
            Text("THE GLOW")
        }
    }

    // MARK: Look and Feel

    /// The everyday choices (Settings redesign phase 2): the opening tab, the glass, the juz numbers,
    /// haptics, the screen and the help questions. The rest is behind More Options.
    @ViewBuilder
    private var lookAndFeelSections: some View {
        if LaunchTab.isOffered {
            Section {
                LaunchTabPicker()
            } header: {
                Text("WHEN THE APP OPENS")
            } footer: {
                Text(LaunchTabPicker.footer)
            }
        }

        Section {
            if #available(iOS 26.0, *) {
                SettingsPictureToggle(String(localized: "Show Liquid Glass"), caption: String(localized: "Off: the faster Classic Look. The bars and sheets iOS draws keep their glass."), isOn: $appearanceSettings.showLiquidGlass, picture: .liquidGlass)

                if settings.showLiquidGlass {
                    SettingsToggle(String(localized: "Turn Off in Low Power Mode"), caption: String(localized: "Saves battery, and the glass comes back after"), isOn: $appearanceSettings.classicLookInLowPower)
                    .settingsDependent()
                }
            }

            // The right-edge indexes (`JumpIndexRail`), each with the progress bar its list draws
            // under the navigation bar, in two switches (Abu, 2026-11-30: "for right hand rail maybe
            // lets turn it off by default for everything except juz"): the Quran tab's 1 to 30, on
            // by default, here; every other list's, off by default, under More Options.
            SettingsPictureToggle(String(localized: "Show Juz Numbers"), caption: String(localized: "Jump to a juz from the Quran tab's edge"), isOn: $systemSettings.showJuzRail, picture: .juzNumbers)
        } header: {
            Text("HOW IT LOOKS")
        }

        Section {
            SettingsToggle(String(localized: "Haptic Feedback"), isOn: $systemSettings.hapticOn)
        } header: {
            Text("HOW IT FEELS")
        }

        Section {
            KeepScreenOnPicker()
        } header: {
            Text("SCREEN")
        } footer: {
            Text(KeepScreenOnPicker.footer(for: settings.keepScreenOn))
        }

        // The Need a Hand? questions on every tab (HelpDoors.swift), all four at once. Each tab's own
        // switch is on its settings page, beside the list of that tab's questions.
        Section {
            SettingsToggle(String(localized: "Show on Every Tab"), caption: helpShortcutsCaption, isOn: helpShortcutsBinding)
        } header: {
            Text("NEED A HAND?")
        }

        MoreOptionsSection(caption: SettingsAppearancePage.lookAndFeelMore.caption, tint: SettingsTint.appearance) {
            AppearancePageView(page: .lookAndFeelMore)
        }
    }

    /// Look and Feel's More Options: the list look, the side numbers, glass on the content too, and
    /// the two replays of the first launch.
    @ViewBuilder
    private var lookAndFeelMoreSections: some View {
        Section {
            SettingsPictureToggle(String(localized: "Default List View"), caption: String(localized: "Shows lists as rows in rounded cards, Apple's standard look, instead of rows that run edge to edge."), isOn: $appearanceSettings.defaultView, picture: .roundedLists)

            SettingsPictureToggle(String(localized: "Show Side Numbers"), caption: String(localized: "Numbers down the right edge of long lists, like ayahs, hadiths and chapters, to jump through them."), isOn: $systemSettings.showJumpRail, picture: .sideNumbers)
        } header: {
            Text("LISTS")
        }

        // The look before 2026-11-22: glass on the content too, not only on what floats
        // (`Settings.liquidGlassEverywhere`, `contentSurface`). Off by default; only while the glass
        // itself is on, as when it hung under Show Liquid Glass.
        if #available(iOS 26.0, *) {
            if settings.showLiquidGlass {
                Section {
                    SettingsPictureToggle(String(localized: "Liquid Glass Everywhere"), caption: String(localized: "Puts the glass on the tiles, cards and small buttons too, not only on the bars that float."), isOn: $appearanceSettings.liquidGlassEverywhere, picture: .glassEverywhere)
                } header: {
                    Text("LIQUID GLASS")
                } footer: {
                    // The system's own slider (iOS 27; a choice of two from 26.1), which no app can read or
                    // set. Measured 2026-12-24: iOS's bars, round buttons and search field follow it; clear
                    // glass over the Adhan tab's sky and `contentSurface` do not.
                    if #available(iOS 27.0, *) {
                        Text("How clear or tinted the bars look is set in the Settings app, under Appearance, Liquid Glass.")
                    } else if #available(iOS 26.1, *) {
                        Text("How clear or tinted the bars look is set in the Settings app, under Display & Brightness, Liquid Glass.")
                    }
                }
            }
        }

        // Abu, 2026-11-29: "Option to reopen splash and launch screen". The launch screen plays
        // over the running app and lifts back onto this page; the welcome's pages follow it with
        // the second row, opening on the reader's own settings (`RootAppearance.replayLaunch`).
        Section {
            ReplayLaunchRows()
        } header: {
            Text("REPLAY")
        }
    }

    /// On while any tab shows its questions. The haptic rides the binding, not an `onChange`: hiding
    /// the last tab's section from its own menu must not tick here too.
    private var helpShortcutsBinding: Binding<Bool> {
        Binding(
            get: { settings.showHelpShortcuts },
            set: { newValue in
                settings.hapticFeedback()
                settings.showHelpShortcuts = newValue
            }
        )
    }

    /// One line, then which tabs have hidden theirs, if any (but not all) have.
    private var helpShortcutsCaption: String {
        let intro = String(localized: "A few questions on each tab, with their answers")
        let hidden = settings.hiddenHelpDoorTabs
        guard !hidden.isEmpty, hidden.count < HelpDoorArea.allCases.count else { return intro }
        let names = hidden.count == 1 ? hidden[0] : hidden.sentenceList { String(localized: "\($0.dropLast().joined(separator: ", ")) and \($0.last!)") }
        return hidden.count == 1 ? String(localized: "\(intro) Hidden now on the \(names) tab.") : String(localized: "\(intro) Hidden now on the \(names) tabs.")
    }
}
#endif

/// The Appearance page: the two controls people reach for, each its own section (THEME, COLORS), then one
/// card of doors to the rest. Until 2026-12-28 all of it was one card under an APPEARANCE header, its
/// controls and its doors mixed and the hadith on green, the page's last line now, in the middle of them. The watch has only the
/// swatches and the haptics switch, so it keeps both inline on its one list.
struct SettingsAppearanceView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    #if os(iOS)
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    /// The iPad sidebar gives the five-segment theme control about 54 pt a segment, and "System"
    /// showed as "Syst..." there (2026-09-06 iPad pass); iPads say "Auto". Keyed on the idiom, not
    /// the size class: a split view's sidebar column reports `.compact` even on a 13-inch iPad.
    private var systemThemeLabel: String {
        UIDevice.current.userInterfaceIdiom != .phone ? String(localized: "Auto") : String(localized: "System")
    }
    #endif

    // Accent-swatch grid metrics. The watch gets fewer, smaller swatches with tighter gutters so each circle
    // actually FITS its column (see the note on the grid below); the phone keeps the roomier original.
    #if os(watchOS)
    // Two rows of six on the wide faces, three of four on the narrow ones, where six would put a
    // finger on two colors at once.
    private static let swatchColumns = WatchScreen.isNarrow ? 4 : 6
    private static let swatchDiameter: CGFloat = 22
    private static let swatchSpacing: CGFloat = 4
    private static let swatchGridVerticalPadding: CGFloat = 2
    private static let swatchGridMaxWidth: CGFloat = .infinity
    #else
    // The twelve in two rows of six (2026-12-28), each in a 44 pt cell that takes the tap: in three rows of
    // four the dots stood 100 pt apart and only the 30 pt dot itself could be tapped.
    private static let swatchColumns = 6
    private static let swatchDiameter: CGFloat = 30
    private static let swatchSpacing: CGFloat = 4
    private static let swatchGridVerticalPadding: CGFloat = 4
    /// See the grid's `.frame(maxWidth:)`: an iPhone row's width.
    private static let swatchGridMaxWidth: CGFloat = 400
    #endif

    /// Where Multicolor is not offered (the watch, before iOS 17), a phone's Multicolor paints the main
    /// color, so that swatch is the one in use.
    private func isChosen(_ accentColor: AccentColor) -> Bool {
        settings.accentColor == accentColor
            || (settings.accentColor == .multicolor && !AccentColor.offersMulticolor && accentColor == AppIdentifiers.mainColor)
    }

    #if os(iOS)
    /// Multicolor, the default, over the one-color swatches: a row, since it needs its words.
    private var multicolorRow: some View {
        let isSelected = settings.accentColor == .multicolor
        let colors = AccentColor.placeSwatches
        let stops = colors.enumerated().flatMap { index, color -> [Gradient.Stop] in
            [Gradient.Stop(color: color, location: Double(index) / Double(colors.count)),
             Gradient.Stop(color: color, location: Double(index + 1) / Double(colors.count))]
        }
        return Button {
            guard !isSelected else { return }
            withAnimation { settings.accentColor = .multicolor }
        } label: {
            HStack(spacing: 12) {
                Circle()
                    .fill(AngularGradient(gradient: Gradient(stops: stops), center: .center, angle: .degrees(-90)))
                    .frame(width: Self.swatchDiameter, height: Self.swatchDiameter)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(AccentColor.multicolor.displayName)
                        .font(.body)
                        .foregroundStyle(Color.primary)
                    SettingsCaption(String(localized: "Each tab has its own color. Or pick one color for the whole app."))
                }

                Spacer(minLength: 8)

                Image(systemName: "checkmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(settings.accentColor.color)
                    .opacity(isSelected ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
    #endif

    /// The ring around the color in use, clear of the dot on the phone so a white or pale one still shows it.
    private func chosenRing(_ isShown: Bool) -> some View {
        Circle()
            .stroke(isShown ? Color.primary : Color.clear, lineWidth: 2)
            .padding(WatchMetric.pick(-4, watch: 0))
    }

    private func accentSwatch(_ accentColor: AccentColor) -> some View {
        // Every preset is a single colour, so a plain circle is right here.
        Circle()
            // The hue that names the choice, not the deeper shade light mode paints text with.
            .fill(accentColor.swatchColor)
            .frame(width: Self.swatchDiameter, height: Self.swatchDiameter)
            .overlay(chosenRing(isChosen(accentColor)))
            // The whole cell takes the tap, not the dot alone.
            .frame(maxWidth: .infinity, minHeight: WatchMetric.pick(44, watch: 30))
            .contentShape(Rectangle())
            .accessibilityLabel(accentColor.displayName)
            // A tap gesture, not a Button: VoiceOver heard "Green" with no word that it is a button
            // or that it is the accent in use.
            .accessibilityAddTraits(isChosen(accentColor) ? [.isButton, .isSelected] : .isButton)
            .onTapGesture {
                // The phone's tick is the grid's `onChange`, which Multicolor's row shares.
                #if os(watchOS)
                settings.hapticFeedback()
                #endif

                withAnimation {
                    settings.accentColor = accentColor
                }
            }
    }

    /// The accent colors as dots. Sized per platform: a watch list row is only about 120 pt wide, so the
    /// phone's columns gave each cell LESS room than the circle it had to hold there, the swatches overflowed
    /// their cells and the grid grew its row heights to compensate.
    private var swatchGrid: some View {
        // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different height on
        // each self-sizing pass, which iOS 26 traps on.
        SummaryTileGrid(columns: Self.swatchColumns, spacing: Self.swatchSpacing) {
            ForEach(accentColors, id: \.self) { accentColor in
                accentSwatch(accentColor)
            }
        }
        // The columns at an iPhone's spacing, whatever the row's width: an iPad detail column spread the
        // twelve dots over 1,400 pt with 350 pt between them (2026-10-12). Wider rows centre the cluster.
        .frame(maxWidth: Self.swatchGridMaxWidth)
        .frame(maxWidth: .infinity)
        .padding(.vertical, Self.swatchGridVerticalPadding)
    }

    #if os(iOS)
    var body: some View {
        Section {
            // Each theme as a page in its own colors. A background of the reader's own (Custom Colors)
            // is none of the five, so none is ringed then and the footer says why.
            // "Light" has its own key: it is also a letter's weight in the tajweed course (مرقّقة).
            SettingsChoiceTiles([.init("system", systemThemeLabel),
                                 .init("light", String(localized: "appearance.light", defaultValue: "Light")),
                                 .init("dark", String(localized: "Dark")),
                                 .init("gray", String(localized: "Gray")),
                                 .init("sepia", String(localized: "Sepia"))],
                                selected: appearanceSettings.colorSchemeString, compact: true,
                                choose: { appearanceSettings.colorSchemeString = $0 }) { theme in
                ThemePicture(theme: theme)
            }
            .rowSeparatorAtTitle(inset: 0)
        } header: {
            Text("THEME")
        } footer: {
            // One view: a footer draws the first of two and drops the other.
            VStack(alignment: .leading, spacing: 6) {
                Text(usesCustomBackground
                    ? String(localized: "Your own background is on. Change it in Custom Colors.")
                    : String(localized: "System follows your device's Light or Dark Mode"))
                // Why the Quran does not turn with the rest of the app.
                if let ground = QuranGround(rawValue: quranDisplay.quranBackground), ground != .app {
                    Text("The Quran has its own background: \(ground.name). Change it under the book at the top of the reader.")
                }
            }
        }

        Section {
            if AccentColor.offersMulticolor { multicolorRow }

            swatchGrid
                .onChange(of: settings.accentColor) { _ in settings.hapticFeedback() }
        } header: {
            Text("COLORS")
        }

        Section {
            // One List row each: a row may hold only one link.
            ForEach(SettingsAppearancePage.rootPages, id: \.self) { page in
                NavigationLink(destination: LazyDestination { AppearancePageView(page: page) }) {
                    SettingsRowLabel(title: page.title, systemImage: page.systemImage, subtitle: page.caption,
                                     tint: SettingsTint.appearance, value: value(of: page))
                }
                .tint(settings.accentColor.color)
            }

            LanguageSettingsRow()
        } footer: {
            // It closes the page: under the colors its five lines pushed every door off the first screen.
            Text(String(localized: "Anas ibn Malik (may Allah be pleased with him) said, “The most beloved of colors to the Messenger of Allah (peace be upon him) was green.” (aT-Tabaraani, al-Mu‘jam al-AwsaT 5731; graded hasan by al-Albani, as-Silsilah as-Sahihah 2054)"))
        }
    }

    private var usesCustomBackground: Bool { appearanceSettings.colorSchemeString == "custom" }

    /// Custom Colors says when one of its two is in use: nothing above it is ringed then.
    private func value(of page: SettingsAppearancePage) -> String? {
        guard page == .customColors, usesCustomBackground || settings.accentColor == .custom else { return nil }
        return String(localized: "On")
    }
    #else
    var body: some View {
        swatchGrid

        SettingsToggle(String(localized: "Haptic Feedback"), isOn: $systemSettings.hapticOn)
    }
    #endif
}

#if os(iOS)
// MARK: - Grid mode tiles

/// One tile of the Settings tab's grid mode (2026-09-26, the grid button the Quran, Hadith and Islam
/// tabs already have), drawn the way those tabs draw theirs (Abu, 2026-09-28: "grid mode in settings
/// doesn't look the same as everywhere else. make it consistent liquid glass"). It used to sit on a
/// flat accent wash with a 14 pt curve and a title a size up from every other grid; now it is the
/// Islam resource tile's surface and scale: clear Liquid Glass on the shared `GlassCorner` curve, a
/// 32 pt chip, the title under it, and the caption in the glass's own secondary (`.secondary` reads
/// at 3.1:1 on glass). Always a Button: a grid is one List row, and several NavigationLinks in one row
/// all fire on any tap (`one-link-per-list-row`), so each tile writes one door and the list owns the
/// push. A leaf: it observes nothing.
struct SettingsGridTile: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let title: String
    let systemImage: String
    var caption: String? = nil
    var tint: Color? = nil
    var secondaryTint: Color? = nil
    /// The hub's areas and the appearance pages, two across: a footnote title over a caption that
    /// says what the page holds (how people find where a setting lives). Off, the Islam tile's
    /// caption-sized title for three across.
    var prominent: Bool = false
    /// Off for an action that already taps its own haptic (App Settings, the review), so one tap is
    /// one tick.
    var haptic: Bool = true
    /// Lines the caption may take below the accessibility sizes: one on a tool tile, two on a profile
    /// tile whose caption is an answer the reader gave ("Just getting started").
    var captionLines: Int = 1
    let action: () -> Void

    var body: some View {
        Button {
            if haptic { Settings.shared.hapticFeedback() }
            action()
        } label: {
            VStack(spacing: 6) {
                AccentIconChip(systemImage: systemImage, tint: tint, secondaryTint: secondaryTint, size: 32)

                Text(title.interfaceParagraph)
                    .font(prominent ? .footnote.weight(.semibold) : .caption2.weight(.medium))
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                    // A third line rather than one title shrinking below its neighbours (2026-12-10).
                    .lineLimit(3)

                if let caption {
                    // One line (Abu, 2026-10-11: "make sure each caption line is line limit 1"), as the
                    // list rows' captions are (`toolLabel`); it scales down to 0.75 before it truncates,
                    // and the captions are written short enough never to (same day: "looks chopped so
                    // shorten the actual text"). The accessibility sizes keep wrapping: the tiles stack
                    // one per row there, and a one-line clamp cut every caption short.
                    Text(caption.interfaceParagraph)
                        .font(.caption2)
                        .foregroundColor(.secondaryOnGlass)
                        .multilineTextAlignment(.center)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : captionLines)
                        .minimumScaleFactor(0.75)
                }
            }
            // Equal heights across a row: the row fixes its own height, and each tile fills it.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.vertical, 8)
            .padding(.horizontal, 6)
            .contentShape(Rectangle())
            .contentSurface(clear: true, rectangle: true)
        }
        .buttonStyle(.plain)
        .pointerHighlight()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(caption.map { "\(title). \($0)" } ?? title)
        .accessibilityAddTraits(.isButton)
    }
}

/// Tiles side by side, or one per line at the accessibility text sizes (two or three across left each
/// caption a few letters wide). Equal heights in a row: the profile row's `fixedSize` + fill trick.
struct SettingsGridTileRow<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ViewBuilder let content: () -> Content

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 8) { content() }
                .fixedSize(horizontal: false, vertical: true)
        } else {
            HStack(alignment: .center, spacing: 8) { content() }
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Your Progress / About You / iCloud Backup

/// The three personal screens, as tiles across ONE row (Abu, 2026-09-22: "about you and icloud
/// backup should either be on the same row as your progress as 3 grids"). They were three stacked
/// settings rows before, which read as three unrelated settings rather than as one place the app
/// tells you who you are and how you are doing.
///
/// Buttons, not links: three NavigationLinks inside a single List row all fire on any tap (see
/// `one-link-per-list-row`), so each tile writes one `Door` and `SettingsView`'s list owns the push.
/// `rows: true` is the fallback where that push is unavailable (iOS 15) or wrong (the iPad sidebar,
/// where it would push inside the narrow column): the same three screens as ordinary rows.
struct ProfileTilesSection: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Observed for the same reason `ProfileSettingsRow` observes them: the deferred last-read load
    /// and a badge unlocked elsewhere must both re-render this row's caption.
    #if HAS_QURAN
    @ObservedObject private var quranData = QuranData.shared
    #endif
    #if HAS_HADITH
    @ObservedObject private var hadithStore = HadithStore.shared
    #endif
    @ObservedObject private var achievements = AchievementsStore.shared
    /// The tile's streak and its khatm percent come from these two: a prayer marked on the Adhan tab, or
    /// ayahs marked read, left the tile on the old number until something else redrew it (2026-12-26).
    @ObservedObject private var prayerTracker = PrayerTracker.shared
    @ObservedObject private var quranContent = QuranContent.shared
    #if HAS_ICLOUD_BACKUP
    @ObservedObject private var cloud = CloudBackupManager.shared
    #endif

    /// True for the fallback shape: one settings row per screen.
    let rows: Bool
    /// The iPhone stack's programmatic push (`SettingsView.profileDoor`).
    var open: (Door) -> Void = { _ in }

    enum Door: String, Identifiable {
        case progress
        case aboutYou
        #if HAS_ICLOUD_BACKUP
        case cloudBackup
        #endif
        /// The card under the tiles (2026-12-15).
        case numbers

        var id: String { rawValue }

        @ViewBuilder
        var destination: some View {
            switch self {
            case .progress: ProfileView()
            case .aboutYou: AboutYouSettingsView()
            #if HAS_ICLOUD_BACKUP
            case .cloudBackup: CloudBackupSettingsView()
            #endif
            case .numbers: StatsHost(.you)
            }
        }
    }

    private struct Tile {
        let door: Door
        let title: String
        let systemImage: String
        /// The live read-out under the title - a streak, an answer, On/Off.
        let value: String
        let tint: Color?
        var secondaryTint: Color? = nil
        /// The longer caption the fallback ROW shows beside the title; the tile has no room for it.
        let rowSubtitle: String
    }

    /// Your Progress' one live number, short enough for a third of a screen: the streak first, then
    /// the khatm, then badges, and the invitation when there is nothing recorded yet.
    private var progressValue: String {
        #if HAS_QURAN
        let stats = ProfileStats.current(settings: settings, quranData: quranData)
        #else
        let stats = ProfileStats.current(settings: settings)
        #endif
        #if HAS_ADHAN
        if stats.prayer.currentStreak > 0 {
            return String(localized: "\(stats.prayer.currentStreak)-day streak")
        }
        #endif
        #if HAS_QURAN
        if stats.khatmCompleted > 0 {
            return String(localized: "\(QuranData.wholePercent(stats.khatmCompleted, of: stats.khatmTotal))% read")
        }
        #endif
        let earned = achievements.unlockedCount(stats)
        if earned > 0 {
            return earned == 1 ? String(localized: "1 badge") : String(localized: "\(earned) badges")
        }
        return String(localized: "Nothing yet")
    }

    private var tiles: [Tile] {
        var list = [
            Tile(door: .progress, title: String(localized: "Your Progress"), systemImage: "person.crop.circle.fill",
                 value: progressValue, tint: nil,
                 rowSubtitle: String(localized: "Your prayers, reading, and badges")),
            Tile(door: .aboutYou, title: String(localized: "About You"), systemImage: "sparkles",
                 value: settings.userBackground?.title ?? String(localized: "Not set"),
                 tint: SettingsTint.brand, secondaryTint: SettingsTint.brandSecondary,
                 rowSubtitle: String(localized: "Start Here, welcome tutorial")),
        ]
        // iCloud is Al-Islam's alone: a companion app shows the first two tiles.
        #if HAS_ICLOUD_BACKUP
        list.append(Tile(door: .cloudBackup, title: String(localized: "iCloud"), systemImage: "icloud.fill",
                         value: cloud.shortLine, tint: SettingsTint.hadith,
                         rowSubtitle: String(localized: "The same on every device you use")))
        #endif
        return list
    }

    var body: some View {
        Section {
            if rows {
                ForEach(tiles, id: \.door.id) { tile in
                    NavigationLink(destination: LazyDestination { tile.door.destination }) {
                        SettingsRowLabel(title: tile.title, systemImage: tile.systemImage,
                                         subtitle: tile.rowSubtitle,
                                         tint: tile.tint, secondaryTint: tile.secondaryTint,
                                         value: tile.value)
                    }
                    .tint(settings.accentColor.color)
                }
                NavigationLink(destination: LazyDestination { Door.numbers.destination }) {
                    YouInNumbersCard(isRow: true)
                }
                .tint(settings.accentColor.color)
            } else {
                // `.center`, not `.top`, so each tile's `maxHeight: .infinity` stretches it to the
                // tallest: "Learning about Islam" wraps to two lines and "Off" does not, and three
                // cards of three different heights read as a layout bug. The grid mode's row: at the
                // accessibility sizes the three stack, where three across cut "Your Progr...".
                // The week's card under them in the same row of the list: one personal block.
                VStack(spacing: 8) {
                    SettingsGridTileRow {
                        ForEach(tiles, id: \.door.id) { tile in
                            profileTile(tile)
                        }
                    }
                    YouInNumbersCard { open(.numbers) }
                }
                .padding(.vertical, 1)
            }
        }
    }

    /// The Settings grid's own tile (`SettingsGridTile`), in list mode too: these three are tiles in
    /// both modes. Until 2026-10-26 they were a third drawing of the tile with their own type sizes;
    /// the hub's prominent form is theirs now, with a second caption line because the value is an
    /// answer the reader gave ("Just getting started"), unreadable shrunk to one.
    private func profileTile(_ tile: Tile) -> some View {
        SettingsGridTile(title: tile.title, systemImage: tile.systemImage, caption: tile.value,
                         tint: tile.tint, secondaryTint: tile.secondaryTint,
                         prominent: true, captionLines: 2) {
            open(tile.door)
        }
    }
}
#endif

// MARK: - Simple Mode

/// Simple Mode's one switch, at the top of its page. The per-screen Advanced switches trim the
/// SETTINGS screens; this trims the app's own chrome (Abu, 2026-10-07: "just make the app look less
/// overwhelming and have a toggle to show more complicated stuff").
///
/// One switch, app-wide, where Advanced is one per screen: Advanced answers "show me the rest of
/// THIS screen", which is a question about the screen in front of you. Simple Mode answers "I find
/// the app busy", which is not: hunting a dozen switches to settle it would be the clutter it is
/// meant to remove.
///
/// A master switch's section has no header, as in the iOS Settings app; the page title names it. Its
/// one caption line says what it does, and the footer the one worry it has to answer before it is
/// turned on: nothing stops working, and the list below says where each thing went.
struct SimpleModeSection: View {
    @ObservedObject private var systemSettings = SystemSettings.shared

    var body: some View {
        Section {
            SettingsToggle(String(localized: "Simple Mode"), caption: String(localized: "Keep each tab to its essentials"),
                           isOn: $systemSettings.simpleMode)
        } footer: {
            Text("Shortcuts move into the ⋯ menu at the top or into Settings, and the extras step aside. Nothing is turned off; the list below says where everything went.")
        }
    }
}

/// The Simple Mode page: the switch, then the live catalog of what Simple hides and where each thing
/// went, one section per surface in the catalog's order (`SimpleTrim.grouped`, so a new trim lists
/// itself here), then the two rules the catalog cannot show. The home's Simple Mode door, the search
/// entry, the tip and the Islam tab's "Too Much on Screen?" door land here. The same in both
/// modes: it is how someone in Full decides, and how someone in Simple finds a thing again.
struct SimpleModeSettingsView: View {
    var body: some View {
        List {
            Group {
                SimpleModeSection()

                ForEach(SimpleTrim.grouped, id: \.surface) { group in
                    Section(header: Text(group.surface.title.localizedUppercase)) {
                        ForEach(group.entries) { entry in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.title.localizedDigits)
                                    .font(.subheadline)

                                Text(entry.door.text)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                // Rules 9 and 4 of the design (what Simple does once, and what it never hides): no
                // trim row can carry either.
                Section {
                    Text("Turning Simple Mode on also turns off Show Advanced Settings on Prayer Calculation; its ADVANCED switch brings the options back. Sheets, press-and-hold menus, search, play, the gear, the prayer bells and everything you made never change.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 2)
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Simple Mode")
    }
}

// MARK: - Reset All Settings

#if os(iOS)
/// Settings › Reset All Settings (Abu, 2026-12-20: "Reset all settings should maybe be another screen
/// rather than just a confirmation dialog"). Two very different things, so two sections: the everyday
/// "put the options back", and "as if I had never installed this". Each says what goes, what stays and
/// what is on this device now, then asks: a dialog for the first, a held ring for the second. Until then
/// both sets of words were one long message in a dialog, over buttons that already asked for the answer.
struct ResetSettingsView: View {
    static let systemImage = "arrow.counterclockwise"

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @Environment(\.dismiss) private var dismiss

    @State private var confirmsReset = false
    @State private var confirmsErase = false
    #if HAS_ICLOUD_BACKUP
    /// What this device holds, counted when the page opens. Nil until then.
    @State private var inventory: ContentInventory?
    #endif
    #if HAS_QURAN
    /// The room the downloaded recitations take, measured when the page opens.
    @State private var recitationBytes: Int64 = 0
    #endif

    var body: some View {
        List {
            Group {
                resetSection
                eraseSection
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Reset All Settings")
        .navigationBarTitleDisplayMode(.inline)
        #if HAS_ICLOUD_BACKUP
        .task { if inventory == nil { inventory = ContentInventory.current(measuringSize: false) } }
        #endif
        #if HAS_QURAN
        .task { recitationBytes = await StorageUse.downloadedRecitations() }
        #endif
    }

    private var resetSection: some View {
        Section {
            fact(String(localized: "Every setting goes back to its default"), systemImage: "slider.horizontal.3",
                 detail: String(localized: "Appearance, prayer, notification, Quran, hadith and Islam options."))

            fact(String(localized: "Everything you made stays"), systemImage: "checkmark.circle.fill", tint: .green,
                 detail: keptDetail)

            Button {
                settings.hapticFeedback()
                confirmsReset = true
            } label: {
                SettingsActionLabel(title: String(localized: "Reset Settings, Keep My Content"), systemImage: Self.systemImage)
            }
            .confirmationDialog("Reset All Settings?", isPresented: $confirmsReset, titleVisibility: .visible) {
                Button("Reset Settings", role: .destructive) {
                    settings.hapticFeedback()
                    withAnimation {
                        settings.resetAllSettings(keepingContent: true)
                    }
                    AppNotice.shared.done(String(localized: "Settings reset"))
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Every option goes back to its default. Everything you made stays.")
            }
        } header: {
            Text("RESET SETTINGS")
        }
    }

    private var eraseSection: some View {
        Section {
            fact(String(localized: "Everything you made is deleted"), systemImage: "trash.fill", tint: .red,
                 detail: erasedDetail, now: heldNow)

            #if HAS_QURAN
            if recitationBytes > 0 {
                fact(String(localized: "Downloaded recitations are deleted"), systemImage: "arrow.down.circle.fill", tint: .red,
                     detail: String(localized: "You can download them again at any time."), now: StorageUse.text(recitationBytes))
            }
            #endif

            #if HAS_ICLOUD_BACKUP
            fact(String(localized: "The backup in iCloud stays"), systemImage: "icloud.fill",
                 detail: String(localized: "This \(CloudDevice.kind) stops syncing, and the backup already in iCloud, with your other devices, stays as it is."))
            #endif

            Button(role: .destructive) {
                settings.hapticFeedback()
                confirmsErase = true
            } label: {
                SettingsActionLabel(title: String(localized: "Erase Everything"), systemImage: "trash", tint: .red)
            }
            // Held, because nothing brings this back.
            .holdToConfirm(String(localized: "Erase Everything?"), isPresented: $confirmsErase,
                           action: String(localized: "Erase Everything"),
                           message: String(localized: "Every setting and everything you made on this device is deleted. This cannot be undone.")) {
                // Everything means everything: an Undo still on offer would put one thing back.
                AppNotice.shared.dismiss()
                #if HAS_QURAN
                // A recitation still playing writes Last Listened back into the erased app (2026-12-26).
                QuranPlayer.shared.stop()
                // The recitations go too, and the audio kept from streaming: a fresh install has neither. They
                // stayed until 2026-12-28, gigabytes of them, under a page that promised one.
                ReciterDownloadManager.shared.deleteAllDownloads()
                PlaybackAudioCache.shared.empty()
                #endif
                withAnimation {
                    settings.resetAllSettings(keepingContent: false)
                }
                dismiss()
            }
        } header: {
            Text("ERASE EVERYTHING")
        } footer: {
            Text("Every setting goes back to its default too, and the app is left as it was on a fresh install. This cannot be undone.")
        }
    }

    /// One thing a choice does: its symbol, the fact, and the particulars under it.
    private func fact(_ title: String, systemImage: String, tint: Color? = nil, detail: String, now: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: systemImage)
                .foregroundStyle(tint ?? settings.accentColor.color)
                .frame(width: 26)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)

                Text(detail)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if let now {
                    Text(now)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    // The sentences are generated from the table the iCloud page's What's Included reads, so a new kind
    // of content is named here without a second edit. A companion app has no iCloud Backup and no content
    // table (ContentCategories measures a backup, so it is Al-Islam's too): there they are written out.

    private var keptDetail: String {
        #if HAS_ICLOUD_BACKUP
        String(localized: "Your \(ContentCategory.listSentence). Your saved location and this \(CloudDevice.kind)'s iCloud backup stay too.")
        #else
        String(localized: "Your bookmarks, favorites, progress and counters, and your saved location.")
        #endif
    }

    private var erasedDetail: String {
        #if HAS_ICLOUD_BACKUP
        String(localized: "Your \(ContentCategory.listSentence), your search history and your saved locations.")
        #else
        String(localized: "Your bookmarks, favorites, progress and counters, your search history and your saved locations.")
        #endif
    }

    /// "On this iPhone now: 212 bookmarks, 30 prayer days", or nothing where nothing has been made yet.
    private var heldNow: String? {
        #if HAS_ICLOUD_BACKUP
        guard let inventory, inventory.rows.contains(where: { !$0.isEmpty && $0.category.summaryRank != nil }) else { return nil }
        return String(localized: "On this \(CloudDevice.kind) now: \(inventory.summaryLine)")
        #else
        return nil
        #endif
    }
}

extension SettingsSearchEntry {
    static let resetEntries: [SettingsSearchEntry] = [
        .init(title: "Reset All Settings", path: "Settings", keywords: "reset default defaults restore factory start over clear options", destination: .reset),
        .init(title: "Erase Everything", path: "Settings → Reset All Settings", keywords: "erase delete wipe clear all data fresh install start over remove everything", destination: .reset),
    ]
}
#endif

// MARK: - Advanced Settings

/// The switch a simplified settings screen ends with. ONE PER SCREEN (Abu, 2026-09-22: "dont do one
/// general advanced settings there, do that for each one - if it needs advanced mode then show it
/// there"): the toggle writes `screen`'s own key. Off, a screen keeps to its essentials and this section names
/// what it is keeping out of sight (`hides`), so nobody wonders where an option went; the hidden
/// options keep the values they hold. One screen carries it since 2026-12-22, Prayer Calculation, whose
/// second half is long and niche; every other screen shows everything it has, or keeps it one door down.
struct AdvancedSettingsSection: View {
    private let settings = Settings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Which screen's switch this is.
    let screen: Settings.AdvancedScreen

    /// What THIS screen shows only with the switch on, as a plain list ("the repeat interval, the
    /// last calls and a tone of their own").
    var hides: String? = nil

    /// False while this screen's advanced half would be empty ANYWAY, whatever the switch says
    /// (Abu, 2026-09-22: "only show advanced setting if it applies"): a switch promising hidden options
    /// that do not exist is worse than no switch at all.
    ///
    /// The stored value is untouched when the section is away: flipping the gate back on brings the
    /// switch back exactly as it was left.
    var applies: Bool = true

    var body: some View {
        if applies { section }
    }

    private var section: some View {
        // A plain header, like every other section of a pushed settings page: the icon headers
        // belong to the tab roots (Abu, 2026-10-25: "mad consistency between settings").
        Section(header: Text("ADVANCED")) {
            SettingsToggle(String(localized: "Show Advanced Settings"), caption: caption, isOn: settings.advancedBinding(screen))
        }
    }

    private var caption: String {
        // One line where there were three (Abu, 2026-10-19).
        if settings.advanced(screen) {
            return String(localized: "Everything this screen has is shown. Off keeps it to the essentials; what is set here still applies.")
        }
        let hidden = hides.map { String(localized: "Also here, with this on: \($0).") } ?? String(localized: "Shows every option this screen has.")
        // Rule 9: Simple Mode folded this switch off when it was turned on, so the caption adds one
        // sentence saying so, after the list of what the switch keeps out of sight (design 6.6).
        if settings.simpleModeFoldsAdvanced {
            return String(localized: "\(hidden) Simple Mode turned this off; turn it on to see every option here.")
        }
        return hidden
    }
}

/// Turns Advanced Settings on when a search result or a tip opens a control its screen would
/// otherwise hide. The row said "Advanced" before it was tapped, so the switch flipping is the
/// expected outcome, not a surprise; the screen's own ADVANCED section is there to turn it back off.
///
/// Every screen's switch, not one: a search entry records only THAT the control is advanced, never
/// which screen owns it, and landing on a screen still hiding the very thing that was
/// searched for is the failure this exists to prevent.
struct AdvancedSettingsReveal: ViewModifier {
    let active: Bool

    func body(content: Content) -> some View {
        content.onAppear {
            guard active else { return }
            Settings.shared.revealAllAdvancedSettings()
        }
    }
}

extension View {
    func revealsAdvancedSettings(_ active: Bool) -> some View {
        modifier(AdvancedSettingsReveal(active: active))
    }
}

struct VersionNumber: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    var width: CGFloat?

    var body: some View {
        HStack {
            if let width = width {
                Text("Version:")
                    .frame(width: width)
            } else {
                Text("Version")
            }

            Text((Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0").localizedDigits)
                .foregroundColor(settings.accentColor.color)
                .padding(.leading, -4)
        }
        .foregroundColor(.primary)
    }
}

#Preview("Settings") {
    AlIslamPreviewContainer(embedInNavigation: false) {
        SettingsView()
    }
}

#if DEBUG
/// THE regression preview for 2026-10-07: Settings with recitation live. The floating search bar and
/// the Now Playing player are both bottom safe-area insets, and insets stack OUTWARD - whichever is
/// applied first sits nearest the content. Settings used to add its search bar before
/// `applyConditionalListStyle` (which installs the player), so the player rendered UNDERNEATH the
/// search bar instead of above it.
///
/// What correct looks like here: search bar on the bottom, player directly above it, list content
/// above that. If they ever swap, the modifier order in `settingsListChrome` has been changed back.
///
/// The surah and reciter are real (`QuranData.shared`), so the card shows the shipped Arabic name and
/// a title of realistic length rather than a short placeholder that would never reveal a clipping bug.
#if HAS_QURAN
#Preview("Settings - player sits ABOVE the search bar") {
    let surah = AlIslamPreviewData.quranData.quran.first(where: { $0.id == 55 })
        ?? AlIslamPreviewData.surah
    QuranPlayer.shared.nowPlaying.previewSeed { snapshot in
        snapshot.isPlaying = true
        snapshot.isPaused = false
        snapshot.currentSurahNumber = surah.id
        snapshot.currentAyahNumber = 13
        snapshot.isPlayingSurah = true
        snapshot.nowPlayingTitle = "\(surah.nameTransliteration) \(surah.id):13"
        snapshot.nowPlayingReciter = "Mishary Rashid Alafasy"
    }
    PlaybackVisibility.shared.update(live: true)
    return AlIslamPreviewContainer(embedInNavigation: false) {
        SettingsView()
    }
}

/// The same screen with the player EXPANDED. The big card is roughly double the height, so this is
/// where the two insets would overlap first if the order regressed: the list's bottom content must
/// still clear both, and the search bar must stay fully tappable.
#Preview("Settings - expanded player + search bar") {
    let surah = AlIslamPreviewData.quranData.quran.first(where: { $0.id == 2 })
        ?? AlIslamPreviewData.surah
    AlIslamPreviewData.seedPersisted("nowPlayingExpanded", true)
    QuranPlayer.shared.nowPlaying.previewSeed { snapshot in
        snapshot.isPlaying = true
        snapshot.currentSurahNumber = surah.id
        snapshot.currentAyahNumber = 255
        snapshot.isPlayingSurah = true
        snapshot.nowPlayingTitle = "\(surah.nameTransliteration) \(surah.id):255"
        snapshot.nowPlayingReciter = "Mishary Rashid Alafasy"
    }
    PlaybackVisibility.shared.update(live: true)
    return AlIslamPreviewContainer(embedInNavigation: false) {
        SettingsView()
    }
}
#endif
#endif

#if os(iOS)
// MARK: - Language

/// The interface language, chosen inside the app (Abu, 2026-11-29: "add language picker or a button
/// to open"). Every language the app ships, each under its OWN name first, since the reader looking
/// for it may not read the language the list is in; the name in the language on screen sits beneath.
/// System Default hands the choice back to the phone.
///
/// A choice is written where iOS keeps the per-app language (`AppLanguage.choose`), so the Settings
/// app shows the same one. It takes effect when the app next starts, and the note at the top says so
/// for as long as the language on screen is not the one chosen. The last row opens the Settings
/// app's own page, where a change restarts the app by itself; it shows only on a phone with more than
/// one language, because with one iOS leaves the Language row off that page.
struct AppLanguagePickerView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    private let choices = AppLanguage.choices
    private let settingsOffersLanguage = AppLanguage.settingsOffersLanguageRow

    /// The app's own choice, nil while it follows the phone.
    @State private var chosen: String? = AppLanguage.chosenCode

    /// The language the next launch opens in, and whether that is not the one on screen.
    private var nextCode: String { chosen ?? AppLanguage.systemCode }
    private var isPending: Bool { !Self.same(nextCode, AppLanguage.code) }

    private static func same(_ a: String, _ b: String) -> Bool {
        func base(_ code: String) -> String { code.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? code }
        return base(a) == base(b)
    }

    var body: some View {
        SheetNavigationContainer {
            List {
                Group {
                    if isPending {
                        Section {
                            Label {
                                Text("The new language shows the next time the app opens. Close the app and open it again to switch now.")
                                    .font(.footnote)
                                    .foregroundStyle(.primary)
                            } icon: {
                                Image(systemName: "arrow.clockwise.circle.fill")
                                    .foregroundStyle(settings.accentColor.color)
                            }
                        }
                    }

                    Section {
                        row(title: String(localized: "System Default"),
                            subtitle: AppLanguage.Choice(code: AppLanguage.systemCode).ownName,
                            code: nil)
                    }

                    Section {
                        ForEach(choices) { choice in
                            row(title: choice.ownName,
                                subtitle: choice.ownName == choice.localName ? nil : choice.localName,
                                code: choice.code)
                        }
                    }

                    if settingsOffersLanguage {
                        Section {
                            Button {
                                settings.hapticFeedback()
                                if let url = URL(string: UIApplication.openSettingsURLString) {
                                    UIApplication.shared.open(url, options: [:], completionHandler: nil)
                                }
                            } label: {
                                SettingsRowLabel(title: String(localized: "Open Settings"), systemImage: "gear",
                                                 subtitle: String(localized: "Chosen in the Settings app"))
                            }
                            .foregroundStyle(.primary)
                        }
                    }
                }
                .themedListRowBackground()
            }
            .applyConditionalListStyle()
            .animation(.easeInOut, value: chosen)
            .navigationTitle("Language")
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
        }
    }

    /// One language: its own name, the name on screen now beneath it, and the check on the one the
    /// app is set to. The whole row is the button.
    private func row(title: String, subtitle: String?, code: String?) -> some View {
        let isSelected = chosen == code
        return Button {
            settings.hapticFeedback()
            guard chosen != code else { return }
            AppLanguage.choose(code)
            chosen = code
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: title)
                        .font(.body.weight(isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? settings.accentColor.color : Color.primary)

                    if let subtitle {
                        Text(verbatim: subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 8)

                Image(systemName: "checkmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(settings.accentColor.color)
                    .opacity(isSelected ? 1 : 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
#endif
