import SwiftUI
import Combine

/// A search a reader asked the Quran tab to run on its behalf.
///
/// Both readers (the ayah list and the mushaf) are pushed ON TOP of the Quran tab, and the tab is where the
/// whole-Quran search already lives - the verse index, the page/juz queries, the history chips, all of it.
/// Rather than grow a second search engine inside the readers, a reader just hands its query up here; the tab
/// pops back to the surah list, fills its search bar and focuses it. One search, reachable from everywhere.
#if os(iOS)
/// The Quran tab's trailing toolbar buttons (grid toggle, khatm edit, settings gear), declared twice: on
/// iOS 26 with `ToolbarSpacer`s so each button gets its OWN Liquid Glass capsule instead of all merging
/// into one pill, and plain on earlier OSes (which never merged them).
private struct QuranTrailingToolbar: ViewModifier {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// The Choose Surah sheet (`QuranView.picker`): no grid/list toggle and no gear (Abu, 2026-09-21:
    /// "if grid then show grid if list show list. keep it simple"). It shows what the tab shows.
    var isPicker: Bool = false
    @Binding var khatmEditMode: Bool
    @Binding var showingSettingsSheet: Bool
    let usesColumnNavigation: Bool

    func body(content: Content) -> some View {
        if isPicker {
            content.toolbar {
                ToolbarItem(placement: .navigationBarTrailing) { khatmButton }
            }
        } else if #available(iOS 26.0, *) {
            // The grid switch lives in the leading More menu (`QuranView.moreMenuItems`) in both modes
            // (Abu, 2026-10-11); the khatm edit button (khatm sort only) and the gear keep their places.
            content.toolbar {
                ToolbarItem(placement: .navigationBarTrailing) { khatmButton }
                ToolbarSpacer(.fixed, placement: .navigationBarTrailing)
                ToolbarItem(placement: .navigationBarTrailing) { gearButton }
            }
        } else {
            content.toolbar {
                ToolbarItem(placement: .navigationBarTrailing) { khatmButton }
                ToolbarItem(placement: .navigationBarTrailing) { gearButton }
            }
        }
    }

    @ViewBuilder
    private var khatmButton: some View {
        if settings.quranSortMode == .khatm {
            Button {
                settings.hapticFeedback()
                withAnimation {
                    khatmEditMode.toggle()
                }
            } label: {
                Image(systemName: khatmEditMode ? "checkmark" : "square.and.pencil")
            }
            .accessibilityLabel(khatmEditMode ? "Done" : "Edit")
            .tint(settings.accentColor.accent2)
        }
    }

    @ViewBuilder
    private var gearButton: some View {
        // On iPad/Mac the open-surah (detail) pane provides the settings gear; avoid a duplicate gear in the
        // sidebar list when using side-by-side column navigation. (The condition lives inside the
        // ToolbarItem so the toolbar content stays non-optional, keeping pre-iOS 16 support.)
        if !usesColumnNavigation {
            Button {
                settings.hapticFeedback()
                showingSettingsSheet = true
            } label: {
                Image(systemName: "gear")
            }
            // VoiceOver names the page, as the Hadith tab's gear says "Hadith settings" (2026-12-13).
            .accessibilityLabel("Quran settings")
            .tint(settings.adhanInk(.words))
        }
    }
}

extension Settings.QuranSortMode {
    /// The sort menu's groups: how the Quran is divided, the other ways through its surahs, how long they are,
    /// and the ayahs people look for. "Broken Letters" is in a group of two, where its name fits on one line.
    static var menuGroups: [(title: String, modes: [Settings.QuranSortMode])] {
        [
            (String(localized: "Browse By", comment: "Caption in the Quran sort menu, over Surah, Juz and Pages"), [.surah, .juz, .pages]),
            (String(localized: "Other Orders", comment: "Caption in the Quran sort menu, over Revelation, Simple Juz and Khatm"), [.revelation, .simpleJuz, .khatm]),
            (String(localized: "Surah Length", comment: "Caption in the Quran sort menu, over Page Count, Ayah Count, Words and Letters"), [.page, .ayahs, .words, .letters]),
            (String(localized: "Special Ayahs", comment: "Caption in the Quran sort menu, over Sajdahs and Broken Letters"), [.sajdah, .muqattaat]),
        ]
    }
}

/// The leading slot: the one ⋯ More menu (`TabMoreMenu`), in both modes (Abu, 2026-10-11: "always have
/// the top left button just be a more button that contains grid and everything else"). Until then Full
/// Mode showed the reading-mode toggle and the Quran Planner here as two buttons, and the grid switch
/// at the trailing edge. The reading mode and the grid are items of the menu; the planner and the other
/// summary doors are capsules under the summary since 2026-11-24 (`QuranView.summaryDoorCapsules`).
///
/// The grid switch is the menu's HOLD shortcut, never a double tap (2026-10-26). A double-tap shortcut
/// makes every single tap wait out the double-tap interval before the menu opens (`ShortcutMenu`), and
/// that wait is what Abu felt as lag on this tab and the Hadith tab beside the Adhan tab's shortcut-free
/// ⋯ ("why so laggy?"). The planner gave the hold up to it.
private struct QuranLeadingToolbar: ViewModifier {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// The Choose Surah sheet (`QuranView.picker`): the standard sheet X, inline title, nothing else.
    var isPicker: Bool = false
    @Binding var showReadingModeConfirm: Bool
    let pendingReadingLayout: ReadingLayout
    let isPreparingPageMode: Bool
    let performReadingModeToggle: () -> Void
    let push: (Int, Int?) -> Void
    /// The More menu's items (`QuranView.moreMenuItems`).
    let moreMenuItems: AnyView
    let gridShortcut: MenuShortcut
    /// The summary's Quran Planner capsule, for the planner that stays mounted without its button.
    @Binding var plannerRequest: Bool

    func body(content: Content) -> some View {
        if isPicker {
            content
                .navigationBarTitleDisplayMode(.inline)
                .sheetDismissToolbar()
        } else {
            content.toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    TabMoreMenu(isBusy: isPreparingPageMode, tint: settings.adhanInk(.words),
                                hold: gridShortcut) { moreMenuItems }
                        // The planner without its button: its settle hooks keep stamping a finished
                        // plan, and its sheet opens from the summary's capsule (`plannerRequest`).
                        .background {
                            if settings.isHafsDisplay {
                                QuranPlannerToolbarButton(openReader: { surahID, ayahID in
                                    push(surahID, ayahID)
                                }, hidesButton: true, presentRequest: $plannerRequest)
                            }
                        }
                        // Hung on the menu, so the dialog anchors to it (iPad popover arrows point at
                        // the button instead of floating mid-screen).
                        .modifier(readingModeConfirmation)
                }
            }
        }
    }

    /// The reading-mode switch's confirmation: a big context change (the whole surah list becomes a
    /// mushaf and vice-versa), so it asks first rather than flipping on an accidental tap.
    private var readingModeConfirmation: ReadingModeConfirmation {
        ReadingModeConfirmation(isPresented: $showReadingModeConfirm, layout: pendingReadingLayout,
                                perform: performReadingModeToggle)
    }
}

/// "Switch to the Text List?" / "Switch to Mushaf Pages?" / "Switch to the Printed PDF?": a big context
/// change, so it confirms first.
private struct ReadingModeConfirmation: ViewModifier {
    @Binding var isPresented: Bool
    let layout: ReadingLayout
    let perform: () -> Void

    private var title: LocalizedStringKey {
        switch layout {
        case .list: return "Switch to the Text List?"
        case .pages: return "Switch to Mushaf Pages?"
        case .printed: return "Switch to the Printed PDF?"
        }
    }

    private var action: LocalizedStringKey {
        switch layout {
        case .list: return "Read as Text List"
        case .pages: return "Read as Mushaf Pages"
        case .printed: return "Read as Printed PDF"
        }
    }

    private var message: LocalizedStringKey {
        switch layout {
        case .list: return "Surahs will open as a scrolling list of ayahs, with their translation."
        case .pages: return "Surahs will open as the mushaf, one page at a time."
        case .printed: return "Surahs will open as the printed mushaf, one page at a time."
        }
    }

    func body(content: Content) -> some View {
        content.confirmationDialog(title, isPresented: $isPresented, titleVisibility: .visible) {
            Button(action) { perform() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(message)
        }
    }
}
#endif

@MainActor
final class QuranSearchHandoff: ObservableObject {
    static let shared = QuranSearchHandoff()
    private init() {
        #if DEBUG
        // Headless search verification: "-quranSearch <term>" runs the Quran tab's global search as if
        // a reader had handed the term off (taps and typing aren't scriptable in the simulator). Fired
        // on a delay so the tab - and its onChange observer - are mounted before the value lands.
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "-quranSearch"), idx + 1 < args.count {
            let query = args[idx + 1]
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
                self?.request(query)
            }
        }
        #endif
    }

    /// Non-nil means "a reader asked for the Quran search". Empty string is a legitimate request - it means
    /// "open the search with nothing typed yet".
    @Published var pendingQuery: String?

    func request(_ query: String = "") {
        pendingQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func clear() { pendingQuery = nil }
}

#if os(iOS)
/// The reader a surah row pushes on the stack, as a value SwiftUI can compare.
///
/// `SurahView` holds state whose first values are objects, so two of it built from the same surah
/// never compare equal, and every pass of `QuranView.body` under an open reader re-ran the reader's
/// whole body (and in page mode the pager and its three pages after it). The Quran tab runs its body
/// for things the reader does not draw: the reading history and the surah's open count written as
/// the reader appears, the last-read position saved at every page turn and scroll stop, the tab bar.
/// Measured 2026-12-14: one surah open ran the reader's body three times (four in page mode).
///
/// Equal when the surah (its text included, so a riwayah switch still reaches the reader), the ayah
/// and the link scope are; the reader observes everything else it draws by itself.
private struct StackReader: View, Equatable {
    let surah: Surah
    let ayah: Int?
    let linkScope: UUID?

    var body: some View {
        SurahView(surah: surah, ayah: ayah, linkScope: linkScope)
    }
}
#endif

/// What re-runs the Quran tab's body for the two things a READER changes while the tab's page is out
/// of sight: the last-read position (`ReadingState`, saved each time a page turn or a scroll
/// settles) and the history lists (`PlaybackHistory`). Observed directly, every one of those saves
/// re-ran the whole body, its 114 surah rows with it, for a page nobody could see: 0.8 s after each
/// page turn, at the moment the next swipe tends to start (measured 2026-12-14: a turn was 19%
/// cheaper on the main thread with the publish switched off).
///
/// The body observes this instead. It passes the same publishes on, except while UIKit says the
/// tab's page is not on screen (`QuranRootPageVisibility`: from the page's `viewDidDisappear` to its
/// next `viewWillAppear`), and a change held meanwhile is published the moment the page is about to
/// show again. That moment is the START of a pop, the first frame of a back swipe included, so the
/// page is never seen stale. A rule keyed on the stack's path would be: the path still names the
/// reader for the whole of a back swipe. Two columns, the Choose Surah sheet and the watch install
/// no probe, so nothing is ever held there.
final class QuranRootHistoryGate: ObservableObject {
    private var subscriptions: [AnyCancellable] = []
    private var pageHidden = false
    private var missed = false
    /// Whether this layout has a probe at all (the stack). The body says so on every pass; without
    /// one nothing may be held, whatever a probe that is on its way out reports.
    private var canBeHidden = false

    init() {
        let forward: () -> Void = { [weak self] in
            guard let self else { return }
            if self.pageHidden && self.canBeHidden { self.missed = true } else { self.objectWillChange.send() }
        }
        subscriptions = [
            ReadingState.shared.objectWillChange.sink { _ in forward() },
            QuranPlayer.shared.history.objectWillChange.sink { _ in forward() },
        ]
    }

    /// The body ran, and drew from the current values: nothing is owed for what was held. In a
    /// layout with no probe (`canBeHidden` false: two columns, the Choose Surah sheet) nothing is
    /// held from here on either, whatever a probe that is gone last said (an iPad window widened
    /// from one column to two, or iOS flipping a backgrounded iPad window compact and back).
    func bodyRan(canBeHidden: Bool) {
        missed = false
        self.canBeHidden = canBeHidden
        if !canBeHidden { pageHidden = false }
    }

    /// UIKit: the page has left the screen (a reader covers it, or another tab is in front).
    /// Ignored in a layout with no probe: there it can only be the old stack's probe being taken
    /// off the window, and nobody would be left to say the page is back.
    func pageDidDisappear() {
        if canBeHidden { pageHidden = true }
    }

    /// UIKit: the page is about to be on screen again. A change held meanwhile is published now.
    func pageWillAppear() {
        pageHidden = false
        guard missed else { return }
        missed = false
        objectWillChange.send()
    }

    /// The probe was taken out of the hierarchy (the stack swapped for two columns, the tab torn
    /// down): the page counts as on screen. This is called inside a SwiftUI update, so a held
    /// change is published on the next turn of the run loop, not from within the update.
    func probeRemoved() {
        pageHidden = false
        guard missed else { return }
        missed = false
        DispatchQueue.main.async { [weak self] in self?.objectWillChange.send() }
    }
}

#if os(iOS)
/// Tells `QuranRootHistoryGate` when UIKit takes the Quran tab's page off the screen and when it is
/// about to bring it back. A view controller, because that is who is told: `viewWillAppear` arrives
/// as a pop STARTS (a back swipe's first frame), where SwiftUI's own signals (the stack's path, the
/// reader's `onDisappear`) arrive when it ends. Zero-size, in the page's background.
private struct QuranRootPageVisibility: UIViewControllerRepresentable {
    let gate: QuranRootHistoryGate

    func makeUIViewController(context: Context) -> Controller {
        let controller = Controller()
        controller.gate = gate
        return controller
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.gate = gate
    }

    /// The probe is leaving the hierarchy (the stack was swapped for two columns): no one is left
    /// to say the page is back, so it counts as on screen, and this controller says nothing more
    /// (UIKit may still send it `viewDidDisappear` as the old stack's views come off the window).
    static func dismantleUIViewController(_ controller: Controller, coordinator: ()) {
        controller.gate?.probeRemoved()
        controller.gate = nil
    }

    final class Controller: UIViewController {
        weak var gate: QuranRootHistoryGate?

        override func loadView() {
            let view = UIView()
            view.isUserInteractionEnabled = false
            view.isAccessibilityElement = false
            self.view = view
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            gate?.pageWillAppear()
        }

        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            gate?.pageDidDisappear()
        }
    }
}
#endif

struct QuranView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranContent = QuranContent.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// The last-read position lives in `ReadingState`, not `Settings` (see its comment). Read here,
    /// observed through `historyGate`.
    private var reading: ReadingState { ReadingState.shared }
    @ObservedObject var quranData = QuranData.shared
    /// Actions only: not observed. The root used to re-evaluate on every ayah advance for the three
    /// slices it draws, which now publish on their own objects (see `NowPlayingState`).
    let quranPlayer = QuranPlayer.shared
    @ObservedObject private var playbackPhase = QuranPlayer.shared.phase
    @ObservedObject private var playbackAlerts = QuranPlayer.shared.alerts
    /// What re-runs this body for `reading` and for a new last listened surah or ayah (see
    /// `QuranRootHistoryGate`).
    @StateObject private var historyGate = QuranRootHistoryGate()
    @ObservedObject private var searchHandoff = QuranSearchHandoff.shared
    #if os(iOS)
    /// The Ayah of the Day is worked out in the body: it turns with the day.
    @ObservedObject private var day = DailyTurn.shared
    #endif
    /// The sheet's `dismiss`, for Choose Surah's one use of it, held without reading the environment
    /// here (`DismissHandle`): the Quran tab's whole body is not the place to depend on it.
    @State private var dismiss = DismissHandle()
    #if os(iOS)
    // Split-view multitasking (Slide Over, 1/3 Split View, narrow Stage Manager windows) makes an iPad
    // window compact - the column layout must collapse to the iPhone shape there, so the layout is keyed
    // on the size class, not just the idiom (see `usesColumnNavigation`).
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// A phone held in landscape. The browse list is built for a tall, narrow band: two wide tiles per
    /// row, a 6-wide juz grid, and two stacked control rows. Turned sideways that band is 874pt across
    /// and ~400pt tall, so the tiles stretch to absurd widths while the list itself is left a sliver of
    /// height. Every landscape adjustment on this tab keys off this one value.
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    #endif

    /// `verticalSizeClass == .compact` on iOS, always false on the watch (the symbol is iOS-only, and
    /// this view's body is shared).
    private var isCompactHeight: Bool {
        #if os(iOS)
        return verticalSizeClass == .compact
        #else
        return false
        #endif
    }

    /// Whether the Quran tab is the one on screen. Page mode means "the Quran tab IS the mushaf", so every time
    /// the tab is entered it should land in the mushaf again - not just the first time. Keying this on the tab
    /// (rather than on `onAppear`) is deliberate: `onAppear` also fires when the reader pops BACK to the surah
    /// list, and re-opening the mushaf there would trap the user in it.
    var isActiveTab: Bool = true

    /// Choose Surah mode (Abu, 2026-09-21: the reader's Choose Surah sheet "should have the same
    /// search, context menu, swipe actions and everything that QuranView has... only difference is
    /// no bookmarks, favorites or any of that stuff and it's in a sheet"). So the sheet IS this view
    /// rather than a copy of it, which is the only way the two can never drift apart again.
    ///
    /// With a picker set: every row that would open the reader (surah rows, juz and page rows, every
    /// search hit) reports its `(surah, ayah)` to `onSelect` and closes the sheet instead
    /// (`selectQuranRoute` is the one funnel); the summary, bookmark and favorite sections are not
    /// built; the leading toolbar is the sheet's X; and everything that belongs to the TAB stays
    /// off: the page-mode auto-open, pending deep links, the search handoff, the split view, the
    /// mini player (the reader behind the sheet is showing it).
    struct PickerMode {
        /// The surah on screen in the reader: tinted, and scrolled to as the sheet opens.
        let currentSurahID: Int
        /// The pick. The host acts on it in the sheet's `onDismiss`, never here.
        let onSelect: (Surah, Int?) -> Void
    }
    var picker: PickerMode? = nil
    private var isPicker: Bool { picker != nil }

    /// Tiles or rows, and the Choose Surah sheet follows the tab (Abu, 2026-12-16: "support grid mode for
    /// that too and have it follow what we have"). The sheet was always rows from 2026-09-25 until then: it
    /// opens scrolled to the surah being read, the grid was lazy, and a lazy grid cannot scroll to a tile it
    /// has not built, so it opened at Al-Fatihah. Every grid here is List rows of a few tiles now, each with
    /// an id, and the sheet lands on the row that holds the surah (`surahRowID`). It reads the stored choice
    /// and never writes it.
    private var usesGrid: Bool { settings.gridMode && !listForJump }

    /// Scroll To Surah from the tab's grid shows the LIST for that one visit (never in Choose Surah, which has
    /// no button to bring the grid back and lands on the surah's row of tiles instead). Until 2026-10-10 the jump wrote the stored switch off instead,
    /// which turned the tab into a list for good and, through the old fallback, the Islam tab, the
    /// Alphabet, the 99 Names and Settings with it. The grid comes back the next time the tab appears,
    /// or with one tap on the grid button.
    @State private var listForJump = false

    @State private var searchText = ""
    @State private var isQuranSearchFocused = false
    /// The filter row was touched (Abu, 2026-12-02: "allow me to filter even when I don't want to
    /// search anything"). A touch there drops the keyboard on purpose (`endsEditingOnTouch`), which
    /// took the row away with an empty field before a chip could be picked. Held until the field is
    /// focused again, so its ✕ or a tap elsewhere then puts the row away as before.
    @State private var searchFilterRowHeld = false
    @State private var scrollToSurahID: Int = -1
    /// Choose Surah's open-time scroll target (see the `onChange` on the list).
    @State private var scrollPickerToCurrent: Int = -1
    @State private var showingSettingsSheet = false
    /// The Quran Planner capsule asking the (buttonless) planner to open; see `QuranPlannerToolbarButton`.
    @State private var plannerRequest = false
    /// Which summary door was tapped. One piece of state driving one destination: two hidden links in
    /// the same List row both fired on any tap (Abu, 2026-09-19).
    enum SummaryDoor: String, Identifiable, Hashable {
        /// `daily` is the Today screen, which Full Mode opens from the summary header's pill and Simple
        /// Mode from the More menu (a toolbar menu cannot hold a NavigationLink).
        /// `about` is the About the Quran page (TabAbout.swift), from the summary's About capsule.
        /// `numbers` is Quran Stats, from its Stats capsule.
        case themes, history, qiraat, daily, about, numbers
        var id: String { rawValue }
    }

    /// Which summary door (Browse by Theme / History) was tapped - see `SummaryDoor`.
    @State private var openSummaryDoor: SummaryDoor?
    #if os(iOS)
    /// The Islam-tab resource a capsule at the end of the summary's row opened (TabAbout.swift).
    @State private var openResource: TabResource?
    /// The wide column on iPad and Mac, as the doors and the search rows of this sidebar open pages in it.
    @State private var detailColumn = DetailColumn()
    #endif

    #if DEBUG
    /// Drives the hidden "-openThemes" link, which only exists when the argument was passed.
    /// DEBUG builds only.
    @State private var debugOpenThemes = false
    private static let debugWantsThemes = ProcessInfo.processInfo.arguments.contains("-openThemes")

    /// "-openQuranHistory" pushes the History screen on launch, the third headless door under the
    /// summary (the reader's auto-open is suppressed for it, exactly as for the other two).
    private static let debugWantsHistory = ProcessInfo.processInfo.arguments.contains("-openQuranHistory")
    @State private var debugOpenHistory = false
    /// "-openDailyHub" pushes the Today screen (the summary header's pill) the same way.
    private static let debugWantsDailyHub = ProcessInfo.processInfo.arguments.contains("-openDailyHub")
    @State private var debugOpenDailyHub = false
    /// "-openQuranNumbers" pushes Quran Stats (the Stats capsule) the same way.
    private static let debugWantsNumbers = ProcessInfo.processInfo.arguments.contains("-openQuranNumbers")
    @State private var debugOpenNumbers = false
    #endif
    @State private var showReciterPickerSheet = false
    @State private var showReadingHistory = false

    /// Every grid on this tab (the summary tiles, bookmarks, favorites, the special ayahs, the surahs):
    /// two across, or one at the accessibility text sizes, where two cut the surah tiles' Arabic names
    /// to "...الفَ" and the summary tiles' titles to "Ayah of th..." (2026-09-27). The watch keeps two.
    private var quranGridColumns: [GridItem] {
        #if os(iOS)
        // Landscape doubles the columns rather than doubling each tile's width: on the 874pt band two
        // columns gave ~420pt tiles, a surah name adrift in a field of empty green. Four keeps a tile
        // roughly its portrait width, which is the width the row was designed at. The accessibility
        // sizes still step down, to two across instead of one.
        let count = tabGridColumnCount(accessibilitySize: dynamicTypeSize.isAccessibilitySize, compactHeight: isCompactHeight)
        #else
        let count = 2
        #endif
        return Array(repeating: GridItem(.flexible(), spacing: 10), count: count)
    }

    #if os(iOS)
    /// Delete Forever on the Ayah of the Day's hold menu asks first (the Hadith of the Day's twin).
    @State private var confirmDeleteAyahOfTheDayForever = false
    /// The tab's grids go to one column, and the summary's header stacks, at the accessibility text sizes.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize


    /// The items YOUR SUMMARY can hold (`summaryEntries`).
    enum SummaryLineKind: String {
        case reading, listenedSurah, listenedAyah, ayahOfTheDay
    }
    #endif
    @State private var searchTextAtFocusStart = ""
    @State private var lastSavedSearchQuery = ""
    @State private var isListMoving = false
    @State private var listMotionIdleTask: Task<Void, Never>?
    @State private var ayahSearchTask: Task<Void, Never>?
    /// "Load more" and "Load all" run here, not in `ayahSearchTask`: that task also carries the ranked
    /// fetch for the query, and a page asked for before it returned cancelled it, so Top Ayah Results
    /// never came for that query (2026-10-04). A new query cancels both.
    @State private var ayahLoadMoreTask: Task<Void, Never>?
    @State private var showAyahSearchLearnMore = false
    /// The help card folded to its title + recent chips (persists; the -/+ on the card).
    @AppStorage("quranSearchHelpCollapsed") private var quranSearchHelpCollapsed = false
    /// The folded help put away for good by its trash (Abu, 2026-10-10: "when a tips tab is collapsed
    /// have a button to trash remove it"); the recent searches stay. Quran Settings brings it back.
    @AppStorage("quranSearchHelpRemoved") private var quranSearchHelpRemoved = false
    /// The trash's confirmation, hung on the list rather than on the card: the card exists only while
    /// the field is focused, and a dialog must not vanish with it.
    @State private var confirmingSearchHelpRemoval = false
    /// A juz to jump to from outside the juz rail (DEBUG `-juzJump <n>`), with a fresh token so the
    /// same juz twice still jumps (the reader's `onChange` sees every request).
    @State private var juzJump: JuzJumpRequest?

    struct JuzJumpRequest: Equatable {
        let juz: Int
        let token = UUID()
    }
    #if os(iOS)
    /// The List's collection view, found by a probe in each JUZ n header (see `revealSectionHeader`).
    @State private var juzListScroll = ListScrollHolder()
    #endif
    @State private var khatmEditMode = false
    @State private var confirmingKhatmReset = false
    @State private var showKhatmExtraDetails = false
    @State private var khatmExtraTotals: (words: Int, letters: Int, totalWords: Int, totalLetters: Int)? = nil
    @State private var khatmExtraLoading = false
    @State private var khatmPageStats: [Int: (completed: Int, total: Int)] = [:]
    @State private var khatmJuzStats: [Int: (completed: Int, total: Int)] = [:]
    @State private var khatmLastTotalSignature: Int = 0

    @State private var verseHits: [VerseIndexEntry] = []
    @State private var hasMoreHits = true
    /// The button row's filters (QuranSearchFilters.swift): what the search was told without typing.
    @State private var searchFilters = QuranSearchFilters.restored()
    @State private var showSearchFilterSheet = false
    /// How many ranked ayahs are asked for: the top section's handful, or a page of Best Match.
    @State private var rankedLimit = QuranView.rankedHitLimit

    /// The typed text as each engine reads it, with the shaping filters folded in.
    private var compiledSearch: QuranSearchFilters.Compiled { searchFilters.compile(searchText) }
    /// Where the ayah lanes may look (chosen surahs / juz, Makki / Madani, one Latin lane, the
    /// Bookmarks / Favorites chips), or nil.
    private var searchScope: QuranSearchScope? {
        let libraries = searchFilters.libraries
        return searchFilters.scope(
            surahs: quranData.quran,
            bookmarkKeys: libraries.contains(.bookmarks)
                ? Set(settings.bookmarkedAyahs.map { QuranSearchScope.key(surah: $0.surah, ayah: $0.ayah) })
                : [],
            favoriteSurahs: libraries.contains(.favorites) ? Set(settings.favoriteSurahs) : [],
            letters: searchFilters.letters(for: searchText)
        )
    }
    /// The bookmarks and favorites the Library chips scope the search to, empty while neither chip
    /// is on. Watched so an edit to either list re-runs the search: un-bookmarking a result left it
    /// listed until the next keystroke (2026-10-04).
    private var librarySearchKey: [String] {
        let libraries = searchFilters.libraries
        guard !libraries.isEmpty else { return [] }
        var key: [String] = []
        if libraries.contains(.bookmarks) { key += settings.bookmarkedAyahsInMushafOrder.map { "b\($0.surah):\($0.ayah)" } }
        if libraries.contains(.favorites) { key += settings.favoriteSurahs.map { "f\($0)" }.sorted() }
        return key
    }
    /// Best Match is the ranked lane's list; a query it cannot read (operators, digits) keeps mushaf order.
    private var showsRankedAsMain: Bool {
        searchFilters.sort == .relevance && compiledSearch.ranked != nil
    }
    /// The ranked lane (`QuranRankedSearch`): the same query matched word by word with stems, spelling
    /// correction and transliteration, scored and ordered by fit. Nil until the debounced search lands.
    @State private var rankedOutcome: QuranRankedSearch.Outcome?
    /// Match: Root in the mushaf's order: `verseHits` are then the root search's own page
    /// (`QuranRankedSearch.rootSearch`), and this is the rest of its answer: what each row paints,
    /// and how many ayahs there are in all. Nil in every other search.
    @State private var rootRows: QuranRankedSearch.Outcome?
    /// What the corpus knows of the typed words' roots (`Outcome.roots`, `words`, `asked`), from
    /// whichever engine answered last: it decides whether the Word | Root switch is offered.
    @State private var typedRoots: QuranRankedSearch.Outcome?
    /// The ayah lanes have answered this search at least once, so an empty list means "no ayahs" and
    /// not "not yet". False from the first letter until the first answer.
    @State private var ayahSearchReturned = false
    /// The search page has taken the browsing page's place (see `holdsBrowsePage`).
    @State private var searchPageShown = false
    /// When the last search ended, for the jump a search row can ask for on its way out.
    @State private var searchClearedAt = Date.distantPast
    /// Ends the hold when an answer is slow in coming.
    @State private var searchHoldTask: Task<Void, Never>?
    private let hitPageSize = 5
    /// Which list fills the page when BOTH the AI and the keyword lanes answered (one segmented switch,
    /// never both stacked). Opens on the keyword lists unless the reader chose AI first
    /// (`SearchFilterBar.opensOnKeywordResults`); reset per query. Declared in SHARED scope: the
    /// branch is shared code (the watch has no AI lane, so there the switch never shows).
    @State private var showKeywordResults = SearchFilterBar.opensOnKeywordResults
    /// The TOPICS and PASSAGES a search names are doors, not the answer: each opens on its best few
    /// rows and a "Show more" row, so twenty of them never stand between the query and its ayahs.
    /// Reset per typed query.
    @State private var showsAllSearchTopics = false
    @State private var showsAllSearchPassages = false
    /// The filter row's own preference (`SearchFilterBar`), read here for the rows it also governs.
    @AppStorage(SearchFilterBar.everyButtonKey) private var showsEveryFilterButton = false

    #if os(iOS)
    // AI (semantic) ayah search: on-device meaning-based results, shown automatically ABOVE the keyword
    // sections - no mode to enter. "Patience in hardship" finds ayahs about sabr whether or not either
    // word appears; the keyword sections below stay exhaustive.
    @ObservedObject private var semanticEngine = SemanticSearchEngine.shared
    @State private var aiHits: [AISearchHit] = []
    @State private var aiSearchTask: Task<Void, Never>?

    struct AISearchHit: Identifiable {
        let surah: Int
        let ayah: Int
        let score: Float
        var id: String { "\(surah)-\(ayah)" }
    }

    private var quranSemanticCorpusID: String { QuranSemanticCorpus.id }

    private func prepareQuranSemanticCorpus() {
        QuranSemanticCorpus.prepare(quranData: quranData, engine: semanticEngine)
    }

    /// True when the live query is one the semantic engine can answer (English text, not a reference).
    private var aiQueryEligible: Bool {
        aiQueryEligible(compiledSearch)
    }

    /// Meaning search reads the WORDS (never the operators), and sits out a search the filters aimed
    /// elsewhere: a Go To, the AI section switched off, or transliteration only.
    private func aiQueryEligible(_ compiled: QuranSearchFilters.Compiled) -> Bool {
        let words = compiled.semantic
        return SemanticSearchEngine.isSupported
            && searchFilters.shows(.ai)
            && searchFilters.lane != .transliteration
            && words.count >= 3
            && !words.containsArabicLetters
            && getSurahAndAyah(from: compiled.navigation).surah == nil
    }

    // Ask AI: the on-device chat (`AskAIChatView`), opened from the ASK AI row above the results with
    // the typed query as its first question. The chat runs its OWN retrieval over the Quran and the
    // hadith library and keeps a conversation, so its answer never depends on what this screen's
    // search happened to retrieve. Exists only on Apple Intelligence devices (`OnDeviceAsk.isAvailable`).
    @State private var showAskAI = false

    /// "ASK AI" with the sparkles glyph, in the header gray: a search section, not one of yours
    /// (`SectionIconHeader.accentTitle`'s rule).
    private var askAIHeader: some View {
        SectionIconHeader(String(localized: "ASK AI"), icon: "sparkles")
    }

    /// The Ask AI entry as ONE section pinned ABOVE the surah results, present while searching, results
    /// or none: the ask is an invitation, not a result. One rule with the Hadith search (2026-12-13):
    /// from three letters, and never for a bare reference ("5:6", "50", "page 5", "baqarah 255"),
    /// which names its place and asks nothing. It showed from the first letter, references too, until then.
    @ViewBuilder
    private func askAISection(context: SearchDisplayContext) -> some View {
        let words = QuranSearchFilters.plainWords(searchText)
        let bareReference = context.isExactAyahReference || context.explicitPageOrJuzMode
            || words.allSatisfy { $0.isNumber || $0.isWhitespace || ":.,-\u{060C}".contains($0) }
        // Not in Choose Surah: the sheet searches surahs only (Abu, 2026-10-20).
        if !isPicker, context.isSearching, OnDeviceAsk.isAvailable, searchFilters.shows(.ai), searchFilters.goTo == nil,
           words.count >= 3, !bareReference {
            Section(header: askAIHeader) {
                askPromptRow
            }
        }
    }

    /// Debounced semantic query - runs alongside (never instead of) the keyword pipeline, so AI results
    /// sit at the top while the exhaustive keyword sections stay below them.
    private func runAISearch(query: String) {
        aiSearchTask?.cancel()
        // Choose Surah searches surahs only: no semantic lane, no corpus build.
        guard !isPicker else { return }
        let compiled = searchFilters.compile(query)
        let trimmed = compiled.semantic
        guard aiQueryEligible(compiled) else {
            if !aiHits.isEmpty { aiHits = [] }
            return
        }
        prepareQuranSemanticCorpus()
        let corpusID = quranSemanticCorpusID
        // The engine ranks the whole Quran; a scope is applied to what comes back, so ask for more.
        let scope = searchScope
        let shown = 12

        aiSearchTask = Task {
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard !Task.isCancelled else { return }
            let results = await semanticEngine.search(corpusID: corpusID, query: trimmed, limit: scope == nil ? shown : 96)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard trimmed == compiledSearch.semantic, scope == searchScope else { return }
                // Not animated - see the SearchBar binding note (collection-view assertion).
                let hits: [AISearchHit] = results.compactMap { result in
                    guard QuranSemanticCorpus.ayahMap.indices.contains(result.index) else { return nil }
                    let ref = QuranSemanticCorpus.ayahMap[result.index]
                    // The corpus numbers by Hafs, the row by the displayed riwayah, and so does the
                    // scope (a bookmark is kept under the number it is shown by): the Bookmarks chip
                    // under another riwayah let in the wrong ayahs and kept the right ones out (2026-12-25).
                    let shown = QiraahComparison.readerNumber(forHafs: ref.ayah, surahID: ref.surah)
                    if let scope, !scope.contains(surah: ref.surah, ayah: shown) { return nil }
                    return AISearchHit(surah: ref.surah, ayah: shown, score: result.score)
                }
                aiHits = Array(hits.prefix(shown))
            }
        }
    }
    #endif

    private static let arFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "ar")
        return f
    }()

    func arabicToEnglishNumber(_ arabicNumber: String) -> Int? {
        QuranView.arFormatter.number(from: arabicNumber)?.intValue
    }

    var lastReadSurah: Surah? {
        quranData.surah(reading.lastReadSurah)
    }

    var lastReadAyah: Ayah? {
        lastReadSurah?.ayahs.first(where: { $0.id == reading.lastReadAyah })
    }

    /// The (surah, ayah) for the last individually-listened ayah, resolved against loaded Quran data.
    var lastListenedAyahPair: (surah: Surah, ayah: Ayah)? {
        // The player numbers as Hafs does; the row is the reader's that carries those words (2026-12-25).
        guard let saved = settings.lastListenedAyah,
              let surah = quranData.surah(saved.surahNumber),
              let ayah = quranData.ayah(surah: saved.surahNumber,
                                        ayah: QiraahComparison.readerNumber(forHafs: saved.ayahNumber, surahID: saved.surahNumber))
        else { return nil }
        return (surah, ayah)
    }

    /// The deterministic (surah, ayah) for today's Ayah of the Day, resolved against loaded Quran data.
    var ayahOfTheDayPair: (surah: Surah, ayah: Ayah)? {
        guard let ref = settings.ayahOfTheDayReference(),
              let surah = quranData.surah(ref.surahID),
              let ayah = quranData.ayah(surah: ref.surahID, ayah: QiraahComparison.readerNumber(forHafs: ref.ayahID, surahID: ref.surahID))
        else { return nil }
        return (surah, ayah)
    }

    func getSurahAndAyah(from searchText: String) -> (surah: Surah?, ayah: Ayah?) {
        // An ayah asked for by its name ("ayatul kursi") is a reference like any other.
        if let named = NamedAyah.resolve(searchText), let surah = quranData.surah(named.surah) {
            // The table is Hafs-numbered and the row shows the displayed riwayah's text, so the number
            // is mapped the way `morphologyRow` maps a root's locations (under Warsh, whose al-Baqarah
            // merges Hafs 2:1 and 2:2, Ayat al-Kursi is 2:253 and 2:254). Unmapped, Warsh's 2:255 is another verse.
            let tag = Settings.Riwayah.canonicalTag(settings.displayQiraahForArabic ?? "")
            let number = tag.isEmpty
                ? named.ayah
                : QiraahComparison.alignment(surahID: named.surah, tag: tag, quranData: quranData)?
                    .riwayahNumberForHafs[named.ayah] ?? named.ayah
            if let ayah = quranData.ayah(surah: named.surah, ayah: number),
               ayah.existsInQiraah(settings.displayQiraahForArabic, surahID: named.surah) {
                return (surah, ayah)
            }
        }
        // Written out in words too: "surah 2 ayah 255".
        let trimmed = QuranData.referenceText(searchText)
        // Each side trimmed: "2: 255" read " 255" as no number.
        var surahAyahPair = trimmed.split(separator: ":").map { $0.trimmingCharacters(in: .whitespaces) }
        // No colon: the last word is the ayah when it is a number. "baqarah 255" and "2 255", which
        // the page find bar and the Chosen Ayah picker take, gave an empty screen here (2026-10-04).
        // The rest must be a surah number or PLAINLY name a surah (`plainlyNames`): the colon form's
        // resolver matches a run of letters inside any alias, which suits "baq:255" but would turn
        // "the 5" into a reference.
        if surahAyahPair.count == 1, let space = trimmed.lastIndex(where: { $0.isWhitespace }) {
            let last = String(trimmed[trimmed.index(after: space)...])
            let rest = trimmed[..<space].trimmingCharacters(in: .whitespaces)
            let restIsNumber = Int(rest) != nil || arabicToEnglishNumber(rest) != nil
            if !rest.isEmpty, Int(last) != nil || arabicToEnglishNumber(last) != nil,
               restIsNumber || quranData.resolveSurahIdentifier(rest).map({ quranData.plainlyNames(rest, surah: $0) }) == true {
                surahAyahPair = [rest, last]
            }
        }
        var surahNumber: Int? = nil
        var ayahNumber: Int? = nil

        if surahAyahPair.count == 2 {
            if let resolvedByName = quranData.resolveSurahIdentifier(surahAyahPair[0]) {
                surahNumber = resolvedByName.id
            } else if let s = Int(surahAyahPair[0]), (1...114).contains(s) {
                surahNumber = s
            } else if let s = arabicToEnglishNumber(surahAyahPair[0]), (1...114).contains(s) {
                surahNumber = s
            }

            ayahNumber = Int(surahAyahPair[1]) ?? arabicToEnglishNumber(surahAyahPair[1])
        }

        // An ayah the displayed riwayah numbers (Warsh has no 2:286; the row is Hafs's text).
        if let sNum = surahNumber,
           let aNum = ayahNumber,
           let surah = quranData.surah(sNum),
           let ayah = quranData.ayah(surah: sNum, ayah: aNum),
           ayah.existsInQiraah(settings.displayQiraahForArabic, surahID: sNum) {
            return (surah, ayah)
        }
        return (nil, nil)
    }

    /// Verse hits by surah, then ayah, in the order the scan returned them: al-Fatihah first, or an-Nas
    /// first under Desc (`searchListsDescending`). Search results are always grouped by surah.
    /// Deduped by entry id as the last line of defense: a duplicate id inside a `ForEach` is undefined
    /// behavior, and during an ANIMATED List update (results apply with `withAnimation`) it hard-crashes
    /// the diff - the ayah-search crash that survived the off-main-read fix.
    private var verseHitsGroupedBySurah: [(surahId: Int, hits: [VerseIndexEntry])] {
        var grouped = [Int: [VerseIndexEntry]]()
        var orderedSurahIDs: [Int] = []
        var seenIDs = Set<String>()

        for hit in verseHits {
            guard seenIDs.insert(hit.id).inserted else { continue }
            if grouped[hit.surah] == nil {
                grouped[hit.surah] = []
                orderedSurahIDs.append(hit.surah)
            }
            grouped[hit.surah, default: []].append(hit)
        }

        return orderedSurahIDs.compactMap { sid in
            guard let hits = grouped[sid] else { return nil }
            return (sid, hits)
        }
    }

    /// Removes duplicate entries (same id) while keeping order. Duplicates arise when offset-paginated
    /// pages are fetched against an index that was rebuilt in between (qiraah/translation/settings
    /// change), so page N+1 can re-contain entries already shown - and duplicate ForEach ids crash
    /// animated List diffs. Applied at every point that writes `verseHits`.
    private func dedupedHits(_ hits: [VerseIndexEntry]) -> [VerseIndexEntry] {
        var seen = Set<String>()
        return hits.filter { seen.insert($0.id).inserted }
    }

    private struct PageJuzQuery {
        let page: Int?
        let juz: Int?
        let isExplicitPage: Bool
        let isExplicitJuz: Bool
    }

    private struct SearchDisplayContext {
        let isSearching: Bool
        let favoriteSurahs: Set<Int>
        let bookmarkedAyahs: Set<String>
        let pageJuzQuery: PageJuzQuery
        let juzSurahs: [Surah]
        let explicitPageOrJuzMode: Bool
        let pageSearchResult: (surah: Surah, ayah: Ayah)?
        let juzSearchResult: (surah: Surah, ayah: Ayah)?
        let exactMatch: (surah: Surah?, ayah: Ayah?)
        let isExactAyahReference: Bool
        let surahCountQuery: QuranData.SurahCountQuery?
        let filteredSurahs: [Surah]
        let canShowMoreAyahHits: Bool
        let ayahCountDisplayText: String
        /// What the iPad/Mac detail column is reading, so the sidebar's grid tiles can ring the one that
        /// is open (`gridSelectionRing`). In the Choose Surah sheet it is the surah the reader behind it
        /// is on, which its rows tint (`pickerWash`); nil in the iPhone stack. The SELECTION, not the page: a mushaf page can hold three surahs, and the
        /// page reader names only its top one (tapping An-Nas would ring Al-Ikhlas).
        let columnDetailRoute: QuranRoute?
        /// The juz that route lands in, for the juz grouping, where one surah is a tile in every juz it
        /// runs through and only the juz being read should ring.
        let columnDetailJuz: Int?
    }

    /// The surah-list query grammar (size filters, "surah -1", "2:255", Arabic-Indic digits, ...) lives on
    /// `QuranData` so the Choose Surah picker searches exactly as this tab does; these forward to it.
    private var totalMushafPages: Int { quranData.totalMushafPages }

    private func resolvePositional(_ valueText: String, count: Int) -> Int? {
        quranData.resolvePositional(valueText, count: count)
    }

    private func parsePageJuzQuery(from raw: String) -> PageJuzQuery {
        // Accents folded before the keywords are read: "Juzʾ 30" is "juz 30".
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).foldingLatinDiacritics
        guard !trimmed.isEmpty else {
            return PageJuzQuery(page: nil, juz: nil, isExplicitPage: false, isExplicitJuz: false)
        }

        let lowered = trimmed.lowercased()

        // "page X" / "page -X": -X counts from the end of the mushaf ("page -1" → the last page).
        if lowered.hasPrefix("page ") {
            let valueText = String(trimmed.dropFirst(5))
            let validPage = resolvePositional(valueText, count: totalMushafPages)
            return PageJuzQuery(page: validPage, juz: nil, isExplicitPage: true, isExplicitJuz: false)
        }

        // "juz X" / "juz -X": a juz name, a number, or "-X" counting from the end ("juz -1" → juz 30).
        if lowered.hasPrefix("juz ") {
            let valueText = String(trimmed.dropFirst(4)).trimmingCharacters(in: .whitespacesAndNewlines)
            // A number first (so "-1" counts from the end: the name resolver read it as juz 1,
            // 2026-12-25), and a name only when it is not a number at all.
            let validJuz = resolvePositional(valueText, count: 30)
                ?? (Int(valueText) == nil ? quranData.resolveJuzIdentifier(valueText) : nil)
            return PageJuzQuery(page: nil, juz: validJuz, isExplicitPage: false, isExplicitJuz: true)
        }

        // "surah X" / "surah -X" is resolved in the surah list (filteredSurahs), not as a page/juz.
        if lowered.hasPrefix("surah ") {
            return PageJuzQuery(page: nil, juz: nil, isExplicitPage: false, isExplicitJuz: false)
        }

        // A bare leading "-" counts from the end of the Quran and, like a plain number, offers surah +
        // page + juz candidates (non-explicit): "-1" → surah 114, page \(totalMushafPages), juz 30.
        if trimmed.hasPrefix("-") {
            let page = resolvePositional(trimmed, count: totalMushafPages)
            let juz = resolvePositional(trimmed, count: 30)
            return PageJuzQuery(page: page, juz: juz, isExplicitPage: false, isExplicitJuz: false)
        }

        // Plain number (no "page"/"juz"/"surah" prefix): offer it as both a page and a juz candidate so a
        // bare number like "50" surfaces page 50 (and juz, when in range) alongside surah 50. Kept
        // non-explicit so the surah results still show too.
        if let n = Int(trimmed) ?? arabicToEnglishNumber(trimmed) {
            let validPage = (1...totalMushafPages).contains(n) ? n : nil
            let validJuz = (1...30).contains(n) ? n : nil
            return PageJuzQuery(page: validPage, juz: validJuz, isExplicitPage: false, isExplicitJuz: false)
        }

        return PageJuzQuery(page: nil, juz: nil, isExplicitPage: false, isExplicitJuz: false)
    }

    private func firstAyahResult(page: Int? = nil, juz: Int? = nil) -> (surah: Surah, ayah: Ayah)? {
        quranData.firstAyahResult(page: page, juz: juz)
    }

    private var sajdahAyahs: [(surah: Surah, ayah: Ayah)] {
        quranData.sajdahAyahResults()
    }

    private var muqattaatAyahs: [(surah: Surah, ayah: Ayah)] {
        quranData.muqattaatAyahResults()
    }

    private func persistQuranSearchHistoryIfNeeded(_ rawQuery: String, requireMinLength: Bool = false) {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if requireMinLength && trimmed.count < 3 { return }

        // Avoid repeatedly writing the same query while user is editing.
        if lastSavedSearchQuery.caseInsensitiveCompare(trimmed) == .orderedSame { return }

        settings.addQuranSearchHistory(trimmed)
        lastSavedSearchQuery = trimmed
    }

    enum QuranRoute: Hashable {
        case ayahs(surahID: Int, ayah: Int?)

        var surahID: Int {
            switch self {
            case .ayahs(let surahID, _):
                return surahID
            }
        }
    }

    @State private var path: [QuranRoute] = []
    /// This tab's id on the links it sends its open reader (`ReaderLinkLanding`).
    @State private var linkScope = UUID()
    /// Guards the once-per-appearance auto-open of the mushaf when page mode is already on.
    @State private var didAutoOpenMushaf = false
    /// A page-mode re-open asked for before the Quran text had loaded is waiting on it
    /// (`openMushafWhereLeftOff`); one waiter at a time.
    @State private var mushafOpenAwaitsLoad = false
    @State private var selectedRoute: QuranRoute?
    /// Bumped when a tap re-selects the route ALREADY shown in the detail column: the detail is keyed
    /// on it, so every tap lands (re-scrolls to the ayah / reopens the surah at its top) - re-tapping
    /// a bookmark after scrolling away must never read as a dead button.
    @State private var detailRefreshToken = 0

    /// What re-identifies the iPad detail: the route, or a same-route re-tap (the token).
    struct QuranDetailIdentity: Hashable {
        let route: QuranRoute
        let token: Int
    }

    /// Route every user-initiated column selection through here (row taps, search hits, bookmark
    /// tiles, in-reader surah moves): same-route re-taps refresh the detail instead of no-oping.
    private func selectQuranRoute(_ route: QuranRoute) {
        if let picker {
            // Choose Surah: report and close. `dismiss()` is the sheet's one closing path (the host
            // records the pick here and performs it in `onDismiss`, once the sheet is fully gone).
            guard case let .ayahs(surahID, ayahID) = route, let surah = quranData.surah(surahID) else { return }
            #if os(iOS)
            stashArrivalTerm(for: route)
            #endif
            picker.onSelect(surah, ayahID)
            dismiss()
            return
        }
        #if os(iOS)
        // The reader is what was asked for now, whatever page a door had opened over it, and no keyboard.
        endEditing()
        detailColumn.close()
        #endif
        if selectedRoute == route {
            detailRefreshToken &+= 1
        } else {
            selectedRoute = route
        }
    }
    /// Bumped to move the keyboard into the search bar - see `QuranSearchHandoff`.
    @State private var searchFocusRequestID = 0
    #if os(iOS)
    /// A search a reader handed over, waiting for that reader to leave (`runHandedOffSearch`).
    @State private var handedOffSearch: Task<Void, Never>?
    #endif
    /// True while the page-mode toggle is paginating in the background (the button shows a spinner).
    @State private var isPreparingPageMode = false
    /// Drives the "Switch to Page/List View?" confirmation before the reading mode actually flips.
    @State private var showReadingModeConfirm = false
    #if os(iOS)
    /// The layout the dialog is asking about.
    @State private var pendingReadingLayout: ReadingLayout = .pages
    #endif
    /// Apple Music-style bar minimization: true while the user scrolls down (see `collapseBarsOnScroll`).
    @State private var barsCollapsed = false

    /// Flip between the list reader and the mushaf. Opening the mushaf cold paginates all ~6,236 ayahs, so
    /// that runs off-main with the toolbar button showing a spinner; the mode flips the moment the pages
    /// exist. Confirmed via `showReadingModeConfirm` before this runs.
    private func performReadingModeToggle() {
        #if os(iOS)
        let openingMushaf = !settings.quranPageMode
        pendingReadingLayout.setPageText(settings)
        if openingMushaf, !MushafPagination.isBuilt(quran: quranData.quran, qiraah: settings.displayQiraahForArabic) {
            guard !isPreparingPageMode else { return }
            isPreparingPageMode = true
            Task {
                await MushafPagination.buildInBackground(quran: quranData.quran, qiraah: settings.displayQiraahForArabic)
                isPreparingPageMode = false
                withAnimation { settings.quranPageMode = true }
                // Not over a summary door opened during the build (two pushes in one instant).
                if !anyDoorOpen { openMushafWhereLeftOff() }
            }
        } else {
            withAnimation { settings.quranPageMode.toggle() }
            if openingMushaf { openMushafWhereLeftOff() }
        }
        #else
        withAnimation { settings.quranPageMode.toggle() }
        #endif
    }

    /// A reader asked for the Quran search: come back out to the surah list, carry its query into the search
    /// bar and open the keyboard on it. From there the hit rows navigate straight back into whichever reader
    /// the user has on (list or mushaf), so this is a round trip, not a dead end.
    #if os(iOS)
    /// When a push targets a specific ayah while a text query is typed, hand the query to the arriving
    /// reader (AyahArrivalTerm ignores reference queries like "5:5" itself).
    private func stashArrivalTerm(for route: QuranRoute?) {
        guard case let .ayahs(surahID, ayahID?) = route else { return }
        // A Match: Root row is about the ayah's own words of that root, which the typed word may
        // not be among (ٱلۡوَزۡنُ under "الميزان"): the reader lights the words the row did, by
        // their place in the ayah where the row knew it, and by their spelling otherwise.
        let row = compiledSearch.root == nil ? nil : (rootRows ?? rankedOutcome)
        let id = "\(surahID):\(ayahID)"
        AyahArrivalTerm.shared.set(term: row?.rowHighlights[id] ?? searchText, surahID: surahID, ayahID: ayahID,
                                   words: row?.rowWords[id] ?? [])
    }
    #endif

    /// The reader leaves first and the search starts once it has gone (Abu, 2026-12-21: "lot of lag as it
    /// dismisses and goes to Quran view"). Both used to happen in one pass: the pop's slide, the list
    /// changing from 114 surahs to results, the ayah search and the keyboard coming up, all over the
    /// same few frames. With a query in hand the keyboard stays down: the reader typed it already, and
    /// what they asked for is the results it would cover.
    private func runHandedOffSearch(_ query: String) {
        #if os(iOS)
        // A door of this tab's own (a summary tile's page, a resource) is closed like the reader is: left
        // open, the search ran on the list underneath it and the reader saw the door they were on, with
        // nothing to show that anything had happened (2026-12-25).
        let leavesReader = (!path.isEmpty || anyDoorOpen) && !usesColumnNavigation
        path.removeAll()
        if !usesColumnNavigation {
            openSummaryDoor = nil
            openResource = nil
        }
        // Column mode keeps the detail where it is: the search lands in the SIDEBAR, which is already
        // on screen - nilling the route would just re-point the detail at the default (and un-latch
        // the stable `.id` the task above established).
        if !usesColumnNavigation {
            selectedRoute = nil
        }
        searchHandoff.clear()
        handedOffSearch?.cancel()
        handedOffSearch = Task { @MainActor in
            if leavesReader { try? await Task.sleep(nanoseconds: 450_000_000) }
            guard !Task.isCancelled else { return }
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { searchText = query }
            if query.isEmpty { searchFocusRequestID += 1 }
        }
        #else
        searchText = query
        searchFocusRequestID += 1
        searchHandoff.clear()
        #endif
    }

    func push(surahID: Int, ayahID: Int? = nil) {
        #if os(iOS)
        if usesColumnNavigation || isPicker {
            selectQuranRoute(QuranRoute.ayahs(surahID: surahID, ayah: ayahID))
            return
        }

        if #available(iOS 16.0, *) {
            path.append(QuranRoute.ayahs(surahID: surahID, ayah: ayahID))
        }
        #else
        // Did nothing until 2026-12-15: the bookmark and favorite tiles were dead on the wrist.
        path.append(QuranRoute.ayahs(surahID: surahID, ayah: ayahID))
        #endif
    }

    /// Cross-platform mirror of `usesColumnNavigation`, so the shared `body` can observe layout flips
    /// without an `#if` in the middle of its modifier chain (the watch build reads a constant false).
    private var columnLayoutActive: Bool {
        #if os(iOS)
        return usesColumnNavigation
        #else
        return false
        #endif
    }

    /// The window crossed the compact/regular boundary (iPad Split View drag, Slide Over, Stage Manager,
    /// a resized Designed-for-iPad Mac window) and the container swapped between the split view and the
    /// stack. Carry the open reader across the swap - the system's own collapse keeps the detail on
    /// screen, so ours should too - instead of dumping the user back on the surah list.
    private func handleColumnLayoutChange(toColumns: Bool) {
        #if os(iOS)
        guard #available(iOS 16.0, *) else { return }
        if toColumns {
            // A door the stack had pushed opens in the wide column. Not with a reader pushed over it
            // (a surah tapped inside Stats or History): the reader is what is being read, and the door's
            // page opened over it, so the surah went behind Stats until Back was tapped (2026-12-26).
            if !path.isEmpty {
                openSummaryDoor = nil
                openResource = nil
            } else if let door = openSummaryDoor {
                openSummaryDoor = nil
                detailColumn.open { summaryDoorDestination(door) }
            } else if let resource = openResource {
                openResource = nil
                detailColumn.open { TabResourceScreen(resource: resource) }
            }
            if let top = path.last {
                // Whatever was pushed in the stack becomes the detail selection.
                selectedRoute = whereReading(top)
                path.removeAll()
            } else if selectedRoute == nil || reading.lastReadSurah > 0, !quranData.quran.isEmpty {
                // Back on the list, or nothing ever selected: the last place read, so the detail `.id`
                // stays stable (same rule as the `.task` latch). Never the selection from before the
                // window was narrow: that surah opened again and became the last read.
                selectedRoute = defaultDetailRoute
            }
        } else if detailColumn.page != nil {
            // Columns → stack with a page open over the reader (About, Today, a topic): the page stays,
            // pushed by the stack's own `detailPages`, and the reader waits for the columns.
            path.removeAll()
        } else if let route = selectedRoute {
            // Columns → stack: the detail column's surah stays on screen, pushed onto the stack.
            path = [whereReading(route)]
        }
        #endif
    }

    #if os(iOS)
    /// An open reader's route with the place it has reached: the reader moves on inside itself (it
    /// scrolls, and in the stack it turns to the next surah without touching the path).
    private func whereReading(_ route: QuranRoute) -> QuranRoute {
        if !settings.quranPageMode, let place = AyahVisibilityModel.tabReader?.readingPlace {
            return .ayahs(surahID: place.surahID, ayah: place.ayahID)
        }
        // Page mode notes its place a moment after each turn.
        settings.flushPendingLastRead()
        guard settings.saveLastReadAyah, reading.lastReadSurah > 0, reading.lastReadAyah > 0,
              quranData.surah(reading.lastReadSurah) != nil else { return route }
        return .ayahs(surahID: reading.lastReadSurah, ayah: reading.lastReadAyah)
    }
    #endif

    /// Turning reading mode on opens the mushaf where you stopped: the reader resolves the page from the
    /// last-read ayah, so the page and the ayah can't drift apart. Nothing read yet means Al-Fatiha.
    /// A Sunnah reminder's tap (or its "Open" row in Settings): the Quran once it is loaded, the
    /// page index built first in page mode (its synchronous fallback inside the reader's first body
    /// is the stall `openMushafWhereLeftOff` also avoids), the reader REPLACING whatever was open
    /// rather than stacking on it, and the settings sheet gone if it was up.
    private func openPendingQuranTarget(_ target: QuranOpenTarget) {
        #if os(iOS)
        Task { @MainActor in
            await quranData.waitUntilCoreLoaded()
            if settings.quranPageMode {
                await MushafPagination.buildInBackground(quran: quranData.quran, qiraah: settings.displayQiraahForArabic)
            }
            guard AppNavigation.shared.pendingQuran == target else { return }
            AppNavigation.shared.pendingQuran = nil
            showingSettingsSheet = false
            switch target {
            case .tab:
                if !usesColumnNavigation, #available(iOS 16.0, *) {
                    path = []
                    // The tab itself was asked for: a door left open over it is closed too (2026-12-25).
                    openSummaryDoor = nil
                    openResource = nil
                }
            case .surah(let surahID):
                openFromOutside(surahID: surahID, ayahID: nil)
            case .ayah(let surahID, let ayahID):
                openFromOutside(surahID: surahID, ayahID: ayahID)
            case .hafsAyah(let surahID, let ayahID, let last):
                let first = QiraahComparison.readerNumber(forHafs: ayahID, surahID: surahID)
                if let last {
                    AyahArrivalRange.shared.set(surahID: surahID, from: first,
                                                to: QiraahComparison.readerSpan(forHafs: last, surahID: surahID).upperBound)
                }
                openFromOutside(surahID: surahID, ayahID: first)
            }
        }
        #endif
    }

    private func openFromOutside(surahID: Int, ayahID: Int?) {
        #if os(iOS)
        guard let surah = quranData.surah(surahID) else { return }
        // An explicit first ayah for a whole-surah target: with nil the page reader resumes at the
        // last-read page, which for another surah is the wrong page under the right header.
        // A deep link carries any Int (alislam://ayah/2/-9): clamped into the surah as this riwayah counts it.
        let ayah = min(max(ayahID ?? 1, 1), max(1, surah.numberOfAyahs(for: settings.displayQiraahForArabic)))
        let route = QuranRoute.ayahs(surahID: surahID, ayah: ayah)
        if usesColumnNavigation {
            selectQuranRoute(route)
            return
        }
        guard #available(iOS 16.0, *) else { return }
        if path.isEmpty {
            path = [route]
        } else if path.count == 1 {
            // One reader is open: it turns to the ayah itself (the page in page mode), the way a Choose
            // Surah pick lands, rather than being popped to the surah list and pushed again
            // (`ReaderLinkLanding`). Combine delivers on the spot, so by the next turn of the run loop
            // the reader has taken it; if it did not (it was mid-pop), the old pop and push.
            let token = ReaderLinkLanding.shared.send(scope: linkScope, surahID: surahID, ayahID: ayah)
            DispatchQueue.main.async {
                guard !ReaderLinkLanding.shared.wasTaken(token) else { return }
                path = []
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { path = [route] }
            }
        } else {
            // Swapping the route in place keeps the reader's own state (the page pager stayed on its
            // page under the new surah's header): pop everything, then push once the pop has landed.
            path = []
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { path = [route] }
        }
        #endif
    }

    /// `openMushafWhereLeftOff` with the animation off, and only when the tab is sitting on the surah
    /// list with no reader open - going back to the list and STAYING there is deliberate, and it
    /// survives until the tab (or the app) is left. `openMushafWhereLeftOff` cannot make that call
    /// itself: on iPad it deliberately re-points the detail column whatever is in it, which would
    /// throw an iPad user off whatever they had open.
    private func openMushafUnanimated() {
        #if os(iOS)
        guard settings.quranPageMode, usesColumnNavigation ? selectedRoute == nil : path.isEmpty else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { openMushafWhereLeftOff() }
        #endif
    }

    private func openMushafWhereLeftOff() {
        // The tab's own move (leaving the tab, backgrounding the app); never the picker sheet's.
        guard !isPicker else { return }
        #if os(iOS)
        guard usesColumnNavigation || path.isEmpty else { return }

        // Never on an empty store. The tab-exit and background re-opens can fire during the launch's
        // under-cover tab walk, before the Quran text has decoded (Al-Quran mounts this tab on the
        // cover's first frame). `mushafResumePosition` looks the stored surah up, an empty store
        // holds none, and none means al-Fatiha, whose reader then records 1:1 over the position
        // that was stored (the "it just stays at Fatiha" of 2026-10-22). Wait for the text and the
        // pages, then decide, with the callers' guards re-checked: the user may have opened
        // something, or another re-open may have landed first. A text that failed to load opens
        // nothing; the tab shows its loading state instead.
        if quranData.quran.isEmpty {
            guard !mushafOpenAwaitsLoad else { return }
            mushafOpenAwaitsLoad = true
            Task { @MainActor in
                await quranData.waitUntilCoreLoaded()
                await MushafPagination.buildInBackground(quran: quranData.quran, qiraah: settings.displayQiraahForArabic)
                mushafOpenAwaitsLoad = false
                guard !quranData.quran.isEmpty, settings.quranPageMode, !anyDoorOpen,
                      usesColumnNavigation ? selectedRoute == nil : path.isEmpty else { return }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { openMushafWhereLeftOff() }
            }
            return
        }

        // A page turned in the last 0.8 s still has its last-read write on the debounce timer: the
        // tab-exit re-open (0.35 s after leaving) read the position BEFORE it.
        settings.flushPendingLastRead()
        #if DEBUG
        NSLog("MUSHAF REOPEN lastRead=%d:%d resume=%@", reading.lastReadSurah, reading.lastReadAyah,
              String(describing: MushafResumePosition.load()))
        #endif
        if let resume = mushafResumePosition {
            push(surahID: resume.surah, ayahID: resume.ayah)
        } else {
            push(surahID: 1)
        }
        #endif
    }

    #if os(iOS)
    /// Where page mode re-opens: the last-read ayah while it is being kept, else where the page reader
    /// itself last stood (`MushafResumePosition`, kept even with "Show Last Read Ayah" off or the Last
    /// Read row removed), else a stale last-read left from before it was turned off. Nil means al-Fatiha.
    private var mushafResumePosition: (surah: Int, ayah: Int)? {
        let lastRead: (surah: Int, ayah: Int)? = reading.lastReadSurah > 0
            && reading.lastReadAyah > 0
            && quranData.surah(reading.lastReadSurah) != nil
            ? (reading.lastReadSurah, reading.lastReadAyah) : nil
        if settings.saveLastReadAyah, let lastRead { return lastRead }
        if let resume = MushafResumePosition.load(), quranData.surah(resume.surah) != nil { return resume }
        return lastRead
    }
    #endif

    // Both fetchers split the work by thread-safety, not by cost: the snapshot HANDOFF happens on the main
    // actor (it reads live index arrays whose writers publish on main - reading them from this Task's
    // background thread was the search crash), and the actual scan runs detached on the snapshot's immutable
    // copies, so typing never blocks on it.
    private func fetchHitsOffMain(query: String, scope: QuranSearchScope?, limit: Int, offset: Int,
                                  descending: Bool) async -> ([VerseIndexEntry], Bool) {
        let quranData = self.quranData
        guard let snapshot = await MainActor.run(body: { quranData.verseSearchSnapshot() }) else {
            return ([], false)
        }

        // Bridge cancellation into the DETACHED scan: detached tasks don't inherit it, so the scan's
        // own `Task.isCancelled` early-out never fired - cancelling `ayahSearchTask` on the next
        // keystroke left every abandoned full-corpus scan running to completion (and fast typing piled
        // them up concurrently, the exact Low-Power-Mode burn the guard was written to prevent).
        let scan = Task.detached(priority: .userInitiated) {
            let page = snapshot.search(term: query, limit: limit + 1, offset: offset, scope: scope, descending: descending)
            let more = page.count > limit
            return (Array(page.prefix(limit)), more)
        }
        return await withTaskCancellationHandler {
            await scan.value
        } onCancel: {
            scan.cancel()
        }
    }

    private func fetchAllHitsOffMain(query: String, scope: QuranSearchScope?, descending: Bool) async -> [VerseIndexEntry] {
        let quranData = self.quranData
        guard let snapshot = await MainActor.run(body: { quranData.verseSearchSnapshot() }) else {
            return []
        }

        let scan = Task.detached(priority: .userInitiated) {
            snapshot.search(term: query, limit: .max, offset: 0, scope: scope, descending: descending)
        }
        return await withTaskCancellationHandler {
            await scan.value
        } onCancel: {
            scan.cancel()
        }
    }

    /// The ranked lane, on the same immutable snapshot and off main like the exact scan.
    private func fetchRankedOffMain(query: String, scope: QuranSearchScope?, limit: Int,
                                    descending: Bool) async -> QuranRankedSearch.Outcome? {
        let quranData = self.quranData
        guard let snapshot = await MainActor.run(body: { quranData.verseSearchSnapshot() }) else {
            return nil
        }
        let scan = Task.detached(priority: AppPerformance.shouldAvoidBroadPrewarm ? .utility : .userInitiated) {
            QuranRankedSearch.search(query, snapshot: snapshot, limit: limit, scope: scope, descending: descending)
        }
        return await withTaskCancellationHandler {
            await scan.value
        } onCancel: {
            scan.cancel()
        }
    }

    #if os(iOS)
    /// Match: Root (`QuranRankedSearch.rootSearch`), on the same immutable snapshot and off main. One
    /// engine for both orders, a page of it at a time. With `rootsOnly`, only what the corpus knows
    /// of the typed words' roots (`typedRoots`), for the Word | Root switch.
    private func fetchRootOffMain(words: String, scope: QuranSearchScope?, ranked: Bool, descending: Bool,
                                  limit: Int, offset: Int, rootsOnly: Bool = false) async -> QuranRankedSearch.Outcome? {
        let quranData = self.quranData
        guard let snapshot = await MainActor.run(body: { quranData.verseSearchSnapshot() }) else {
            return nil
        }
        let anyWord = searchFilters.combine == .anyWord
        let without = searchFilters.excludedWords
        let cleanText = settings.cleanArabicText
        let scan = Task.detached(priority: .userInitiated) {
            rootsOnly
                ? QuranRankedSearch.typedRoots(words, snapshot: snapshot)
                : QuranRankedSearch.rootSearch(words, snapshot: snapshot, anyWord: anyWord, without: without, scope: scope,
                                               ranked: ranked, descending: descending, cleanText: cleanText,
                                               limit: limit, offset: offset)
        }
        return await withTaskCancellationHandler {
            await scan.value
        } onCancel: {
            scan.cancel()
        }
    }

    /// Match: Root, asked from the top. Best Match is the ranked list (`rankedOutcome`), a page of
    /// 30; the mushaf's order fills the surah-grouped list (`verseHits`) a few at a time, as the
    /// scan does, with `rootRows` holding what its rows paint and how many there are in all.
    private func runRootSearch(_ words: String, compiled: QuranSearchFilters.Compiled, scope: QuranSearchScope?, debounce: Bool) {
        let ranked = searchFilters.sort == .relevance
        let limit = ranked ? rankedLimit : hitPageSize
        let descending = searchListsDescending
        ayahSearchTask = Task {
            if debounce { try? await Task.sleep(nanoseconds: 150_000_000) }
            guard !Task.isCancelled else { return }
            let answer = await fetchRootOffMain(words: words, scope: scope, ranked: ranked, descending: descending,
                                                limit: limit, offset: 0)
            guard !Task.isCancelled, let answer else { return }
            await MainActor.run {
                guard compiled == compiledSearch, scope == searchScope, descending == searchListsDescending,
                      ranked == (searchFilters.sort == .relevance) else { return }
                // Not animated, like every other search-driven List mutation (see `handleAyahSearchChange`).
                prewarmHighlightCaches(for: answer.hits)
                typedRoots = answer
                if ranked {
                    verseHits = []
                    hasMoreHits = false
                    rootRows = nil
                    rankedOutcome = answer
                } else {
                    verseHits = dedupedHits(answer.hits)
                    hasMoreHits = answer.total > answer.hits.count
                    rootRows = answer
                    rankedOutcome = nil
                }
                showSearchPage()
            }
        }
    }

    /// The next rows of Match: Root in the mushaf's order (`amount` nil = all that are left).
    private func loadMoreRootMatches(_ words: String, amount: Int?) {
        let compiled = compiledSearch
        let scope = searchScope
        let descending = searchListsDescending
        let offset = verseHits.count
        ayahLoadMoreTask = Task {
            let answer = await fetchRootOffMain(words: words, scope: scope, ranked: false, descending: descending,
                                                limit: amount ?? .max, offset: offset)
            guard !Task.isCancelled, let answer else { return }
            await MainActor.run {
                guard compiled == compiledSearch, scope == searchScope, descending == searchListsDescending,
                      searchFilters.sort != .relevance, offset == verseHits.count else { return }
                let existing = Set(verseHits.map(\.id))
                let fresh = answer.hits.filter { !existing.contains($0.id) }
                verseHits.append(contentsOf: fresh)
                hasMoreHits = answer.total > verseHits.count
                var merged = rootRows ?? answer
                merged.total = answer.total
                merged.rowHighlights.merge(answer.rowHighlights) { _, new in new }
                merged.rowWords.merge(answer.rowWords) { _, new in new }
                merged.wholeWordRows.formUnion(answer.wholeWordRows)
                rootRows = merged
                prewarmHighlightCaches(for: fresh)
            }
        }
    }

    /// The typed Arabic words' roots, for the Word | Root switch, when the ranked lane (which names
    /// them on its way) sat the search out. Not on the reduced tier, which spends nothing it was not
    /// asked for: Match still offers Root there.
    private func landTypedRoots(for compiled: QuranSearchFilters.Compiled, scope: QuranSearchScope?) async {
        guard MorphologyStore.isBundled, !AppPerformance.shouldAvoidBroadPrewarm, compiled.root == nil,
              compiled.semantic.containsArabicLetters, !Task.isCancelled else { return }
        let answer = await fetchRootOffMain(words: compiled.semantic, scope: scope, ranked: false, descending: false,
                                            limit: 0, offset: 0, rootsOnly: true)
        guard !Task.isCancelled, let answer else { return }
        await MainActor.run {
            guard compiled == compiledSearch else { return }
            typedRoots = answer
        }
    }
    #endif

    /// The ranked lane's corpus lanes, built off-main once the verse index is there (a no-op once
    /// cached): the full tier does this in the post-reveal schedule; the reduced tier here, on the
    /// search field's focus, the earliest sign a search is coming.
    private func prewarmRankedLanes() {
        let quranData = self.quranData
        Task {
            for await ready in quranData.$isVerseSearchReady.values where ready { break }
            guard let snapshot = await MainActor.run(body: { quranData.verseSearchSnapshot() }) else { return }
            Task.detached(priority: .utility) { QuranRankedSearch.prewarmLanes(snapshot: snapshot) }
        }
    }

    /// Folds the exact strings the result rows are about to render, off the main thread, so each row's first
    /// body evaluation hits the highlight cache instead of paying the fold during scrolling. The strings are
    /// resolved HERE (on main - they come from published Quran data); only the folding leaves the main thread.
    private func prewarmHighlightCaches(for hits: [VerseIndexEntry]) {
        var sources: [String] = []
        sources.reserveCapacity(hits.count * 4)
        for hit in hits {
            guard quranData.surah(hit.surah) != nil,
                  let ayah = quranData.ayah(surah: hit.surah, ayah: hit.ayah) else { continue }
            sources.append(ayah.displayArabicText(surahId: hit.surah, clean: settings.cleanArabicText))
            sources.append(ayah.textTransliteration)
            sources.append(ayah.textEnglishSaheeh)
            sources.append(ayah.textEnglishMustafa)
        }
        guard !sources.isEmpty else { return }
        let list = sources
        Task.detached(priority: .userInitiated) {
            HighlightedSnippet.prewarmNormalization(of: list)
        }
    }

    /// Whether the ayah lanes will be asked about this query: `handleAyahSearchChange`'s own guards.
    private func asksForAyahs(_ compiled: QuranSearchFilters.Compiled) -> Bool {
        quranData.isVerseSearchReady && ayahLanesAsked(compiled)
    }

    /// The same guards without the index: whether this query is one the ayah lanes answer at all.
    ///
    /// The "Preparing ayah search…" row waits for the lanes, so it may only show for a query they
    /// will answer. It waited on `ayahSearchReturned` alone, which nothing sets for a query the lanes
    /// are never asked: with the Ayahs section switched off and AI on, or a chip chosen and nothing
    /// typed, the row spun for as long as the search stood, and the AI's matches never showed
    /// under it (2026-12-25).
    private func ayahLanesAsked(_ compiled: QuranSearchFilters.Compiled) -> Bool {
        !isPicker && !compiled.exact.isEmpty && searchFilters.shows(.ayahs)
            && quranData.parseSurahCountQuery(from: compiled.navigation) == nil
            && getSurahAndAyah(from: compiled.navigation).surah == nil
    }

    /// Whether the ayah block has anything to say about this query: a reference, the ayah lanes,
    /// a count of surahs (whose block says no ayah matched), or the meaning search.
    private func drawsAyahBlock(context: SearchDisplayContext) -> Bool {
        if context.isExactAyahReference || context.surahCountQuery != nil || ayahLanesAsked(compiledSearch) { return true }
        #if os(iOS)
        return aiQueryEligible
        #else
        return false
        #endif
    }

    /// The browsing page stays up from the first letter until its ayahs are in, a tenth of a second or
    /// so, and then the answers take its place in one step.
    ///
    /// The page used to turn into a search page at the letter itself, with nothing to put on it yet:
    /// "No ayahs match your search." over a black screen, and the results a moment later (Abu,
    /// 2026-12-21: "when I search something it turns black for a second"). Only on the way in from
    /// browsing: once a search is on the page, each letter's answer replaces the last one's.
    private var holdsBrowsePage: Bool {
        !searchPageShown && !searchText.isEmpty && !searchFilters.narrowsSurahList && asksForAyahs(compiledSearch)
    }

    /// Nothing typed, or typed and not answered yet: the page on screen is the one being browsed.
    private var isBrowsing: Bool { searchText.isEmpty || holdsBrowsePage }

    /// An answer is in: the search page has something to say.
    private func showSearchPage() {
        searchHoldTask?.cancel()
        searchHoldTask = nil
        ayahSearchReturned = true
        searchPageShown = true
    }

    private func clearAyahSearchState(typed: String) {
        searchHoldTask?.cancel()
        searchHoldTask = nil
        ayahSearchReturned = false
        searchPageShown = !typed.isEmpty
        // Not animated: search-driven List mutations stay transactionless (see the SearchBar binding
        // note) - an animated clear racing an in-flight result apply is the collection-view assertion.
        verseHits = []
        hasMoreHits = false
        rankedOutcome = nil
        rootRows = nil
        typedRoots = nil
    }

    private var shouldShowSearchHelpOverlay: Bool {
        // Choose Surah is for picking a surah: the card's ayah syntax only covered the list there.
        !isPicker
            && isQuranSearchFocused
            && !isListMoving
            && (searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || holdsBrowsePage)
            // Makki, a juz or a surah pick lists results with nothing typed: the card would cover them.
            && !searchFilters.narrowsSurahList
            // With the help removed the card is only the recent searches, so with none there is no card.
            // In Simple the card is only the chips (the stored fold and removal flags are not read).
            && (settings.hides(.quickSearchHelp)
                ? !settings.quranSearchHistory.isEmpty
                : (!quranSearchHelpRemoved || !settings.quranSearchHistory.isEmpty))
    }

    private func markListMoving() {
        listMotionIdleTask?.cancel()
        if !isListMoving {
            isListMoving = true
        }
    }

    private func markListStaticSoon() {
        listMotionIdleTask?.cancel()
        listMotionIdleTask = Task {
            try? await Task.sleep(nanoseconds: 220_000_000)
            if Task.isCancelled { return }
            await MainActor.run {
                isListMoving = false
            }
        }
    }

    @ViewBuilder
    private var searchHelpOverlay: some View {
        if shouldShowSearchHelpOverlay {
            searchHelpOverlayCard
                .transition(.move(edge: .top).combined(with: .opacity))
                .animation(.easeInOut, value: shouldShowSearchHelpOverlay)
        }
    }

    private var searchHelpOverlayCard: some View {
        // Simple Mode draws only the recent-search chips: no title row, no fold or trash, no examples.
        let examplesHidden = settings.hides(.quickSearchHelp)
        return VStack(alignment: .leading, spacing: 10) {
            // The help folds away behind a -/+ (a reader who knows the syntax keeps only the recent
            // chips); the chips stay, at the BOTTOM, nearest the field and the thumb. Folded, a trash
            // removes the help for good. The TRY row of example queries under it is gone (Abu,
            // 2026-10-25: "get rid of try menu for quran and hadith"; hadith never had one).
            if !examplesHidden, !quranSearchHelpRemoved {
            HStack(spacing: 8) {
                Text("Quick Search Help")
                    .font(.subheadline.bold())
                    .foregroundStyle(settings.accentColor.color)

                Spacer(minLength: 0)

                if quranSearchHelpCollapsed {
                    Button {
                        settings.hapticFeedback()
                        confirmingSearchHelpRemoval = true
                    } label: {
                        Image(systemName: "trash")
                            .font(.subheadline)
                            .foregroundStyle(settings.accentColor.color)
                            .contentShape(Rectangle().inset(by: -8))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove search help")
                }

                Button {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) { quranSearchHelpCollapsed.toggle() }
                } label: {
                    Image(systemName: quranSearchHelpCollapsed ? "plus.circle" : "minus.circle")
                        .font(.subheadline)
                        .foregroundStyle(settings.accentColor.color)
                        .contentShape(Rectangle().inset(by: -8))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(quranSearchHelpCollapsed ? "Show search help" : "Hide search help")
            }

            if !quranSearchHelpCollapsed {
            VStack(alignment: .leading, spacing: 4) {
                Text("• The buttons above do all of this without typing")
                Text(String(localized: "• Surah or ayah: a name, a number, 2:255, or any text").localizedDigits)
                Text(String(localized: "• Go to: page 5, juz 30, hizb 5, ruku 12, or -1 for the last").localizedDigits)
                Text("• Surah filters: makki, madani, 286 ayahs, >20 pages")
                Text("• Commas between terms find the ayahs with all of them: 'prayer, zakah'")
            }
            .font(.caption)
            .foregroundStyle(.primary)

            Button {
                settings.hapticFeedback()
                withAnimation {
                    showAyahSearchLearnMore.toggle()
                }
            } label: {
                Label(showAyahSearchLearnMore ? "Hide Ayah Search Guide" : "Ayah Search Guide", systemImage: "text.magnifyingglass")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(settings.accentColor.color)
            }
            .buttonStyle(.plain)

            if showAyahSearchLearnMore {
                // Scrollable and capped: the full guide is taller than what's left of the screen under
                // the search bar, so the expanded part scrolls within the card instead of clipping.
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        QuotedArabicText(String(localized: "Arabic, English or transliteration, spelled any way: sabr, tawbah, رب"), .caption2)
                        Text("A named ayah opens by its name: Ayatul Kursi")
                        QuotedArabicText(String(localized: "\u{201C}Quotes\u{201D} keep a phrase together; a bare root (رحم) lists every word built on it"), .caption2)
                        Text("More, in the buttons above, adds Match (whole word and more), Several Words and Without")
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 180)
            }
            }
            }

            quranRecentSearches
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .conditionalGlassEffect(rectangle: true)
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var loadingFallbackView: some View {
        LoadingStateView("Loading Quran...", symbol: "book", size: .page)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    var body: some View {
        #if DEBUG
        let _ = LaunchClock.markOnce("quran root: first body")
        #endif
        RenderCounter.hit("QuranView")
        ChangePrinter.hit(Self.self)
        historyGate.bodyRan(canBeHidden: !columnLayoutActive && !isPicker)
        return navigationContainer
        .capturingDismiss(into: dismiss)
        .quranLanguageQuestion(isActive: !isPicker)
        .confirmationDialog(
            playbackAlerts.playbackAlertTitle,
            isPresented: $playbackAlerts.showInternetAlert,
            titleVisibility: .visible
        ) {
            if let offer = playbackAlerts.offlineReciterSwitch {
                Button("Play \(offer.suggested.displayName)") { quranPlayer.acceptOfflineReciterSwitch() }
            }
            Button("OK") { playbackAlerts.offlineReciterSwitch = nil }
        } message: {
            Text(playbackAlerts.playbackAlertMessage)
        }
        // No Minshawi-substitution dialog here any more: that heads-up moved to the moment the reciter
        // is chosen (`QuranPlayer.needsMinshawiFallbackNotice(for:)`), so playing an ayah never asks.
        .onReceive(AppNavigation.shared.$pendingQuran) { target in
            // The TAB's copy opens deep links; a Choose Surah sheet never does.
            if let target, !isPicker { openPendingQuranTarget(target) }
        }
        .task {
            // Everything below warms or drives the TAB (the launch prewarm, the page-mode auto-open,
            // the column detail latch). The Choose Surah sheet opens over all of it already done.
            guard !isPicker else { return }
            prewarmQuranDestinations()
            #if os(iOS)
            // The topic and morphology packs parse off-main after the reveal (full tier), so a root
            // typed into the search or a chip under an ayah never waits on a first parse, and the
            // launch no longer pays for them (Quality Guide F5). (The Word of the Day corpus is
            // prewarmed at app init, ahead of the under-cover walk this task runs in.)
            QuranLaunchWarmup.scheduleStudyPacksAfterReveal()
            #endif
            // (The cross-language lexicon used to be kicked from here too; it is the app root's
            // post-reveal work now, because this task also runs during the under-cover tab walk.)
            #if DEBUG
            // Headless visual verification (no tap access on the dev machine): `-quranSearch <term>`
            // pushes the term through the real search pipeline once the verse index is ready.
            if let flagIndex = ProcessInfo.processInfo.arguments.firstIndex(of: "-quranSearch"),
               ProcessInfo.processInfo.arguments.indices.contains(flagIndex + 1) {
                let term = ProcessInfo.processInfo.arguments[flagIndex + 1]
                Task {
                    await quranData.waitUntilCoreLoaded()
                    quranData.ensureVerseSearchIndex()
                    while !quranData.isVerseSearchReady, !Task.isCancelled {
                        try? await Task.sleep(nanoseconds: 200_000_000)
                    }
                    runHandedOffSearch(term)
                }
            }
            #endif
            // (The AI search index used to be built or disk-loaded here 3 s after the reveal for every
            // user. It is on demand now, Phase 5 step 2: the search field's FOCUS kicks it, and a
            // "Preparing" row covers the few seconds a first search on a fresh install has to wait.)
            #if os(iOS)
            // If the reader is already in page mode when the Quran tab is first built, resume in the mushaf at
            // the last-read ayah's page. Guarded so backing out to the list doesn't immediately re-open it.
            // The pagination is awaited OFF-main first: this task races the launch prewarm, and whichever
            // loses used to pay the full 6,236-ayah build synchronously inside the reader's first body -
            // main-thread work that landed exactly on the first switch into this tab.
            // `-quranListMode` (DEBUG only) opens the reader the same way with page mode OFF - it is the only
            // headless route to the LIST reader, which otherwise needs a tap the simulator can't be given.
            var shouldAutoOpen = settings.quranPageMode
            #if DEBUG
            shouldAutoOpen = shouldAutoOpen || ProcessInfo.processInfo.arguments.contains("-quranListMode")
            // "-openThemes" pushes its own screen the moment the tab appears; a second push from the
            // mushaf auto-open in the same instant was a reproducible crash (see `DebugPushDestination`).
            if Self.debugWantsThemes || Self.debugWantsHistory || Self.debugWantsDailyHub || Self.debugWantsNumbers { shouldAutoOpen = false }
            // "-noAutoOpenMushaf": page mode ON but the reader NOT auto-opened, so the tab sits on the
            // surah list with an empty path. That is the state a user reaches by tapping Back out of the
            // mushaf, and the only way to reach it headlessly - it is what the tab-exit re-open below is
            // for, and re-verifying that fix means being able to get here (pair it with
            // "-settingsProbe tab=adhan@14,tab=quran@22" to leave the tab and come back).
            if ProcessInfo.processInfo.arguments.contains("-noAutoOpenMushaf") { shouldAutoOpen = false }
            #endif
            // A Sunnah reminder's target is about to open the reader itself (`openPendingQuranTarget`);
            // a second push from the auto-open in the same instant is the crash `-openThemes` hit.
            if AppNavigation.shared.pendingQuran != nil { shouldAutoOpen = false }
            if shouldAutoOpen, !didAutoOpenMushaf {
                didAutoOpenMushaf = true
                // The text first. This task starts the moment the tab mounts, which in Al-Quran is
                // the launch cover's first frame, while the Quran is still decoding off-main. Run
                // against the empty store it paginated nothing (a 0-surah entry in the page cache)
                // and `openMushafWhereLeftOff` found no surah to resume on, so it opened al-Fatiha,
                // whose reader then recorded 1:1 over the real position: a cold launch of Al-Quran
                // that lost the race came back on al-Fatiha and STAYED there (Abu, 2026-10-22). The
                // simulator's text lands in ~300 ms and never lost it; Al-Islam never lost it because
                // its under-cover walk mounts this tab after the core load.
                await quranData.waitUntilCoreLoaded()
                await MushafPagination.buildInBackground(quran: quranData.quran, qiraah: settings.displayQiraahForArabic)
                // Unanimated, like every other page-mode open below. Animated, this push IS the
                // "it goes to the Quran view and THEN opens the page" two-step: the surah list is
                // already on screen by the time the pagination await returns, so the reader slid in
                // over it. With the animation off the tab is simply found standing on the mushaf.
                var transaction = Transaction()
                transaction.disablesAnimations = true
                // A summary door tapped during the await is already pushing: a path push on top of it
                // in the same instant is the crash `-openThemes` hit.
                if !anyDoorOpen { withTransaction(transaction) { openMushafWhereLeftOff() } }
            }
            #endif
            #if os(iOS)
            // Column mode: latch the detail route once the data is there. While `selectedRoute` is nil
            // the detail is keyed on `defaultDetailRoute`, which tracks the last-read ayah - and
            // backgrounding the app SAVES the last read, so every app switch changed the `.id` and tore
            // down/rebuilt the entire reader (the heaviest view in the app) for nothing.
            if usesColumnNavigation, selectedRoute == nil {
                await quranData.waitUntilCoreLoaded()
                if usesColumnNavigation, selectedRoute == nil {
                    selectedRoute = defaultDetailRoute
                }
            }
            #endif
        }
        // Page mode re-opens the mushaf when the tab is LEFT, not when it is returned to. The pager wraps
        // ~604 page identities and is the heaviest view realization in the app; built on the way IN, the
        // return paid all of it at once (measured: the reader appeared 484 ms after the tab came back and
        // the main thread was not free again for 864 ms) and then slid it in on a push animation - "it
        // lags a little to open the page" (Abu, 2026-09-09). Built on the way OUT, the same work happens
        // while the user is on another tab, where nothing is waiting on the main thread, and the tab is
        // found with the mushaf already standing on it.
        //
        // Both directions run the same open. The way out is where it normally happens; the way in is the
        // backstop for a tab that goes active without ever having been left. Whichever fires first fills
        // `path`, and the other one's `path.isEmpty` guard then finds nothing to do.
        //
        // Either way only when the tab is sitting on the surah list with no reader open - going back to
        // the list and STAYING there is a deliberate act, and it survives until the tab is left.
        // `openMushafWhereLeftOff` can't make that call itself: on iPad it deliberately re-points the
        // detail column whatever is in it, which would throw an iPad user off whatever they had open.
        // The page reader hides the SHARED root tab bar, so it has to know whether this tab is the one
        // on screen - see `MushafRootTabBarHidden`. Published here because `isActiveTab` is what
        // `MainTabView` already hands this view.
        .environment(\.isQuranTabActive, isActiveTab)
        .onChange(of: isActiveTab) { active in
            #if os(iOS)
            guard settings.quranPageMode, usesColumnNavigation ? selectedRoute == nil : path.isEmpty else { return }
            // The way in (the backstop) opens at once - there is a user waiting on it - and
            // unanimated, because an animated push here is the user WATCHING the surah list be
            // replaced, which is the exact two-step page mode is supposed to skip.
            guard !active else { openMushafUnanimated(); return }
            // The way out waits a beat first: the pager's build is half a second of main thread, and
            // the tab being switched TO has its own first frame to paint (Adhan's countdown and sky
            // animate). Let that land, then build behind it. Re-checked on arrival - the user may have
            // come straight back, or opened something themselves in between.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                guard settings.quranPageMode, usesColumnNavigation ? selectedRoute == nil : path.isEmpty else { return }
                // Unanimated: off screen there is nothing to animate, and a half-finished push
                // transition is exactly what the returning tab must not walk into.
                openMushafUnanimated()
            }
            #endif
        }
        // Leaving the APP is deliberately NOT the same as leaving the tab (Abu, 2026-11-08: "I don't
        // want it to do that by me just doing on change of scene phase ... we should still do it if I
        // go to adhan then back to Quran"). From 2026-09-14 to 2026-11-08 a `didEnterBackground`
        // observer here re-opened the mushaf under a surah list the user had deliberately backed out
        // to, so a notification, a quick trip to another app or the app switcher came back to a
        // different screen than the one left. Backing out to the list now survives until the TAB is
        // left (the `isActiveTab` handler above) or the app is relaunched (the auto-open in `.task`).
        .onChange(of: searchHandoff.pendingQuery) { query in
            guard let query, !isPicker else { return }
            runHandedOffSearch(query)
        }
        // Only for a boundary crossing the USER made: backgrounding the app makes iOS flip the window
        // compact and back for its app-switcher snapshots, which ran this migration twice with nobody
        // looking - and here that also re-keys the detail column's `.id`, rebuilding the ~604-page
        // mushaf pager for nothing. See `ColumnLayoutMigration`.
        .columnLayoutMigration(columns: columnLayoutActive) { columns in
            handleColumnLayoutChange(toColumns: columns)
        }
        .onDisappear {
            ayahSearchTask?.cancel()
            ayahLoadMoreTask?.cancel()
            listMotionIdleTask?.cancel()
        }
    }

    private func prewarmQuranDestinations() {
        let priorityRoutes = [
            defaultDetailRoute,
            QuranRoute.ayahs(
                surahID: reading.lastReadSurah,
                ayah: reading.lastReadAyah > 0 ? reading.lastReadAyah : nil
            ),
            settings.bookmarkedAyahs.first.map { QuranRoute.ayahs(surahID: $0.surah, ayah: $0.ayah) },
            settings.favoriteSurahs.first.map { QuranRoute.ayahs(surahID: $0, ayah: nil) }
        ].compactMap { $0 }

        // Prewarm off the initial render entirely (with yields between each) so opening the Quran tab isn't
        // blocked by building surah caches. Priority routes (default/last-read/first bookmark/favorite) warm
        // first so the most likely next tap is ready, then the rest fill in slowly in the background.
        Task(priority: .utility) { @MainActor in
            // This whole prewarm runs on the main actor (it reads `settings`/builds caches), so doing it the
            // instant the tab appears stalls the FIRST render - the main cause of "opening Quran feels slow".
            // Wait for the first render to settle before warming anything, so the list paints immediately and
            // caches fill in afterward. (Cancelled automatically if the user leaves the tab.)
            try? await Task.sleep(nanoseconds: 450_000_000)
            if Task.isCancelled { return }

            var seen = Set<Int>()
            for route in priorityRoutes {
                if case let .ayahs(surahID, _) = route,
                   seen.insert(surahID).inserted,
                   let surah = quranData.surah(surahID) {
                    SurahView.prewarm(surah: surah, settings: settings)
                    await Task.yield()
                }
            }

            // The broad all-surah sweep lives in `QuranLaunchWarmup.prewarmAll` (MushafReader.swift), in
            // the root's post-reveal schedule and off the main actor. This task used to run its own
            // copy at the same moment; the two raced and, since each set the shared flag only at the
            // end, both ran the full 114 surahs on the main actor.
        }
    }

    private var navigationContainer: some View {
        Group {
            #if os(iOS)
            if isPicker {
                // A plain stack with no route path: rows are buttons here. It still hosts the few
                // real pushes the search results keep (a topic, a root's occurrences).
                if #available(iOS 16.0, *) {
                    NavigationStack { content }
                } else {
                    NavigationView { content }
                        .navigationViewStyle(.stack)
                }
            } else if #available(iOS 16.0, *), usesColumnNavigation {
                NavigationSplitView {
                    content
                        .environment(\.detailColumn, detailColumn)
                        .splitSidebarColumn()
                } detail: {
                    // The reader is built when the tab is first opened, not behind the launch cover
                    // (`DetailColumnGate`).
                    DeferredDetailColumn(gate: .quran) {
                        // Detail needs its own NavigationStack so NavigationLinks inside a surah push within
                        // the detail column instead of hijacking the split. `.id` resets it when the selected
                        // surah changes.
                        NavigationStack {
                            quranSelectedDetail
                                .detailPages(detailColumn)
                        }
                        // Keyed on the surah AND the re-tap token: a same-route re-tap must also pop
                        // whatever the detail stack has pushed and land back on the reader.
                        .id(QuranDetailIdentity(
                            route: .ayahs(surahID: (selectedRoute ?? defaultDetailRoute).surahID, ayah: nil),
                            token: detailRefreshToken
                        ))
                    }
                }
                .splitViewFillsWindow()
            } else if #available(iOS 16.0, *) {
                pathNavigation
            } else {
                // iOS 15 has no split view here, and on an iPad the default NavigationView style is
                // two columns with a permanently empty detail pane - force the stack.
                NavigationView { content }
                    .navigationViewStyle(.stack)
            }
            #else
            // `WatchTabNavigation` with a path, which `push` writes.
            pathNavigation
            #endif
        }
    }

    #if os(iOS)
    /// Two side-by-side columns only when the window is actually wide enough: an iPad in Slide Over /
    /// 1/3 Split View / a narrow Stage Manager window is `.compact`, where `NavigationSplitView` would
    /// collapse onto its sidebar - leaving the surah rows pointing at a detail column that isn't on
    /// screen (every tap dead) and the settings gear suppressed. Compact falls back to the iPhone stack.
    private var usesColumnNavigation: Bool {
        guard #available(iOS 16.0, *) else { return false }
        // The Choose Surah sheet is one column whatever the window is.
        guard !isPicker else { return false }
        guard horizontalSizeClass == .regular else { return false }
        return UIDevice.current.userInterfaceIdiom == .pad || UIDevice.current.userInterfaceIdiom == .mac
    }
    #endif

    @available(iOS 16.0, *)
    private var pathNavigation: some View {
        NavigationStack(path: $path) {
            content
                #if os(watchOS)
                .watchTabRoot()
                #endif
                #if os(iOS)
                // A window made narrow over an open page pushes that page here.
                .detailPagesInStack(detailColumn)
                // The stack is where a pushed reader hides this page (`QuranRootHistoryGate`).
                .background(
                    QuranRootPageVisibility(gate: historyGate)
                        .frame(width: 0, height: 0)
                        .accessibilityHidden(true)
                )
                #endif
                .navigationDestination(for: QuranRoute.self) { route in
                    routeDestination(route)
                }
                #if DEBUG && os(iOS)
                // "-openThemes" (DEBUG): the Browse by Theme screen pushed on launch, for headless
                // verification of the theme rows. Through the stack's own destination, never a hidden
                // `NavigationLink(isActive:)` row in the summary list - that row raced the page-mode
                // auto-open and crashed inside SwiftUI (3 of 6 launches on iOS 26.5).
                .debugPushDestination(isPresented: $debugOpenThemes) { themesBrowseDestination }
                .debugPushDestination(isPresented: $debugOpenHistory) { quranHistoryDestination }
                .debugPushDestination(isPresented: $debugOpenDailyHub) { dailyHubDestination }
                .debugPushDestination(isPresented: $debugOpenNumbers) { quranNumbersDestination }
                #endif
        }
    }

    #if os(iOS)
    @ViewBuilder
    func summaryDoorDestination(_ door: SummaryDoor?) -> some View {
        switch door {
        case .themes:  themesBrowseDestination
        case .history: quranHistoryDestination
        case .qiraat:  LazyDestination { QiraatExplorerView() }
        case .daily:   dailyHubDestination
        case .about:   TabAboutView(tab: .quran)
        case .numbers: quranNumbersDestination
        case .none:    EmptyView()
        }
    }

    /// Quran Stats, where a tap on a surah or an ayah opens it in the reader, and its title switches to
    /// any other Stats page.
    private var quranNumbersDestination: some View {
        LazyDestination {
            StatsHost(.quran) { surahID, ayahID in
                push(surahID: surahID, ayahID: ayahID)
            }
        }
    }

    /// The Browse by Theme screen, built lazily (the topic corpus isn't touched until it's opened): the
    /// summary row's destination and the "-openThemes" hook's.
    private var themesBrowseDestination: some View {
        LazyDestination {
            ThemesBrowseView { surahID, ayahID in
                push(surahID: surahID, ayahID: ayahID)
            }
        }
    }

    /// The History screen: everything this tab remembers, built lazily like the themes door.
    private var quranHistoryDestination: some View {
        LazyDestination {
            QuranHistoryView { surahID, ayahID in
                push(surahID: surahID, ayahID: ayahID)
            }
        }
    }

    #endif

    @ViewBuilder
    private var quranSelectedDetail: some View {
        let route = selectedRoute ?? defaultDetailRoute
        // Key by the full route (surah + ayah) so picking a different ayah in the same surah recreates the
        // detail and scrolls to that ayah - and by the re-tap token, so re-selecting the SAME route
        // (bookmark tapped again after scrolling away) also recreates it instead of dying silently.
        routeDestination(route)
            .id(QuranDetailIdentity(route: route, token: detailRefreshToken))
    }

    private var defaultDetailRoute: QuranRoute {
        if reading.lastReadSurah > 0,
           reading.lastReadAyah > 0,
           quranData.surah(reading.lastReadSurah) != nil {
            return .ayahs(surahID: reading.lastReadSurah, ayah: reading.lastReadAyah)
        }

        if let bookmark = settings.bookmarkedAyahs.first,
           quranData.surah(bookmark.surah) != nil {
            return .ayahs(surahID: bookmark.surah, ayah: bookmark.ayah)
        }

        if let favoriteSurahID = settings.favoriteSurahs.first,
           quranData.surah(favoriteSurahID) != nil {
            return .ayahs(surahID: favoriteSurahID, ayah: nil)
        }

        return .ayahs(surahID: 1, ayah: nil)
    }

    /// UNIVERSAL now, not column-only: on iPhone this pushes through the same `push` every other row
    /// uses. It used to return nil there, which dropped rows into their internal legacy
    /// `NavigationLink(destination:)` fallback - dead inside this NavigationStack container, which is
    /// exactly why the one-verse exact match "wouldn't open".
    private var columnAyahSelectionHandler: ((Int, Int) -> Void)? {
        #if os(iOS)
        if usesColumnNavigation || isPicker {
            return { surahID, ayahID in
                selectQuranRoute(.ayahs(surahID: surahID, ayah: ayahID))
            }
        }
        return { surahID, ayahID in
            push(surahID: surahID, ayahID: ayahID)
        }
        #else
        return nil
        #endif
    }

    /// The surah and the ayah a row is about, for `paired(with:)`: looked up BEFORE the ForEach, so
    /// the row itself is never an `if let` (a row that may be nothing is one the List has to build
    /// to count: see `OneRow`).
    private func surahAndAyah(_ surah: Int, _ ayah: Int) -> (surah: Surah, ayah: Ayah)? {
        quranData.surah(surah).flatMap { found in
            quranData.ayah(surah: surah, ayah: ayah).map { (surah: found, ayah: $0) }
        }
    }

    /// Opening a route, in whichever navigation this screen is running: a push on iPhone, a swap of
    /// the detail column on iPad/Mac, a pick that closes the sheet in Choose Surah.
    ///
    /// The branch sits inside `OneRow` and the cell's mark outside it: every row of the tab goes
    /// through here, and a bare branch made each of them a row the List builds to count (114 row
    /// builders per run of the tab's body in list mode). See `OneRow`.
    ///
    /// `pickerWash` is Choose Surah's tint for the surah being read, which only the surah rows pass.
    @ViewBuilder
    private func quranNavigationLink<Label: View>(
        route: QuranRoute,
        pickerWash: RowCellWash = .none,
        @ViewBuilder label: () -> Label
    ) -> some View {
        #if os(iOS)
        // The row the detail column is showing stays marked (Abu, 2026-10-05: "when i tap on a
        // column it stays highlighted ... sometimes it doesnt highlight at all"). These rows are
        // plain Buttons - a Button so that re-tapping the OPEN row still answers - and
        // `.buttonStyle(.plain)` draws no selection, so without this a tap opened the detail with
        // nothing to say which row it came from. The grid tiles beside these rows already ringed
        // (`gridSelectionRing`); this is the same promise for list mode.
        //
        // Not in the picker sheet: it has one column, dismisses on a pick, and tints the surah
        // being read instead (`pickerWash`).
        let isOpenInDetail = !isPicker && usesColumnNavigation
            && (selectedRoute ?? defaultDetailRoute) == route

        OneRow {
            if usesColumnNavigation || isPicker {
                Button {
                    settings.hapticFeedback()
                    selectQuranRoute(route)
                } label: {
                    HStack(spacing: 8) {
                        label()
                            .frame(maxWidth: .infinity, alignment: .leading)

                        // A pick closes the sheet; nothing is pushed, so nothing is promised.
                        if !isPicker {
                            Image(systemName: "chevron.forward")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .contentShape(Rectangle())
            } else if #available(iOS 16.0, *) {
                NavigationLink(value: route) {
                    label()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .contentShape(Rectangle())
            } else {
                NavigationLink(destination: LazyDestination { routeDestination(route) }) {
                    label()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .contentShape(Rectangle())
            }
        }
        // The row's whole cell, so only one of the two marks may claim it: the open row in column
        // mode, the surah being read in the picker. On the `OneRow`, not in it: from inside a
        // container a cell background never reaches the cell.
        .rowSelectionHighlight(isOpenInDetail, isActive: usesColumnNavigation && !isPicker,
                               wash: isPicker ? pickerWash : .none)
        #else
        NavigationLink(destination: LazyDestination { routeDestination(route) }) {
            label()
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .contentShape(Rectangle())
        #endif
    }

    @ViewBuilder
    private func routeDestination(_ route: QuranRoute) -> some View {
        switch route {
        case let .ayahs(surahID, ayah):
            if let surah = quranData.surah(surahID) {
                ayahsDestination(surah: surah, ayah: ayah)
            } else {
                loadingFallbackView
            }
        }
    }

    @ViewBuilder
    private func ayahsDestination(surah: Surah, ayah: Int? = nil) -> some View {
        #if os(iOS)
        if usesColumnNavigation {
            // Column mode: the parent owns the detail, so in-reader surah moves (Previous/Next, the surah
            // picker) re-point `selectedRoute` instead of swapping state privately inside SurahView. Without
            // this the sidebar's selection drifts from what's on screen, and re-tapping the sidebar row for
            // the surah the detail was ORIGINALLY opened with becomes a dead tap (`.id` never changes).
            SurahView(
                surah: surah,
                ayah: ayah,
                onSelectSurah: { surahID in selectQuranRoute(.ayahs(surahID: surahID, ayah: nil)) },
                // Same rule, carrying an ayah: "go to what's playing" can target an ayah of a surah the
                // detail isn't showing, and in column mode that has to move the ROUTE, not SurahView's
                // private state.
                onSelectAyah: { surahID, ayahID in selectQuranRoute(.ayahs(surahID: surahID, ayah: ayahID)) }
                // No link scope: in column mode a link re-points the route (`openFromOutside`).
            )
        } else {
            // The stack: the reader is handed nothing but these three values, so it is built as a
            // value SwiftUI can compare (`StackReader`) and this view's own passes stop at it. Only
            // the stack's reader turns to a linked ayah in place (`openFromOutside`); never the picker's.
            StackReader(surah: surah, ayah: ayah, linkScope: isPicker ? nil : linkScope)
                .equatable()
        }
        #else
        SurahView(
            surah: surah,
            ayah: ayah
        )
        #endif
    }

    /// Heap-box a section subtree. `content` is ONE expression: without boxing, every section's ENTIRE
    /// generic view value materializes together on `content.getter`'s single stack frame - which
    /// overflowed the device main thread's 1MB stack (EXC_BAD_ACCESS code=2 at a guard-page address)
    /// the moment the tab built under the launch cover. The simulator's 8MB main stack hid it entirely.
    /// AnyView stores the subtree on the heap, so the frame holds pointers instead of megabyte values;
    /// each wrapped position keeps a stable underlying type, so List diffing is unaffected.
    private func boxed<V: View>(_ view: V) -> AnyView { AnyView(view) }

    var content: some View {
        ScrollViewReader { scrollProxy in
            let context = searchDisplayContext
            #if os(iOS)
            let railItems = showsJuzRail ? juzRailItems : []
            #endif

            List {
                Group {
                    #if os(iOS)
                    // Word or Root, first on the page and straight under the filter buttons (Abu,
                    // 2026-12-21: "shouldnt word and root also be at the top?"). It sat over the ayah
                    // lists, under Ask AI, the roots and the topics: off the screen with the keyboard up.
                    if !isPicker, context.isSearching, searchFilters.shows(.ayahs), rootSwitchShows {
                        boxed(rootSwitchSection)
                    }
                    #endif
                    // Choose Surah: no summary, bookmarks or favorites; the list and its search only.
                    if !isPicker {
                        boxed(primaryHistorySections(context: context))
                        #if os(iOS)
                        // Simple Mode's one-time tutorial nudge, a card of its own (TabTutorials.swift),
                        // gone while a search is typed. Need a Hand? sat under it until 2026-12-01; it is
                        // a capsule in the summary's row now (HelpDoors.swift).
                        if !context.isSearching {
                            boxed(TutorialNudgeSection(tab: .quran))
                        }
                        #endif
                        boxed(bookmarkSection(context: context))
                        boxed(favoriteSection(context: context))
                    }
                    // Only hoist page/juz above the surah list for EXPLICIT "page X" / "juz Y" queries
                    // (where surahContentSections is empty anyway). For a bare number, the surah match
                    // comes first and the compact page/juz results follow below (in searchResultSections).
                    if !isPicker, context.explicitPageOrJuzMode && context.isSearching && searchFilters.shows(.jumps) {
                        boxed(pageSearchSection(context: context))
                        boxed(juzSearchSection(context: context))
                        boxed(divisionSearchSection(context: context))
                        // "page 700", "juz 31": a place the mushaf does not have. Every section above
                        // is empty for it, and the surah list stands aside for a page or juz, so the
                        // whole screen was blank (2026-12-25).
                        if (context.pageJuzQuery.isExplicitPage && context.pageJuzQuery.page == nil)
                            || (context.pageJuzQuery.isExplicitJuz && context.pageJuzQuery.juz == nil) {
                            Section {
                                EmptyStateView("Reference not found", symbol: "book", size: .page)
                            }
                        }
                    }
                    // Ask AI sits ABOVE the surah results: the question (and its answer + cited ayahs)
                    // is the most deliberate thing on the page when it's there at all.
                    #if os(iOS)
                    // Terms between commas, above everything they decided (`SearchTags`).
                    if !isPicker, context.isSearching { boxed(SearchTermsSection(searchText: $searchText)) }
                    boxed(askAISection(context: context))
                    #endif
                    // Surah matches first, ayah results below - always the same order, so the eye
                    // never has to re-learn the page.
                    boxed(surahContentSections(context: context))
                    boxed(searchResultSections(context: context))
                }
                .themedListRowBackground()
            }
            #if os(iOS)
            .jumpIndexRailRoom(railItems, following: .juz)
            #endif
            .applyConditionalListStyle(disableNowPlayingInset: true)
            // Landscape on a phone: the sensor housing insets this list 62pt on BOTH sides, so the
            // browse tiles were being laid out into 750pt of an 874pt band. Reclaim the container
            // inset and re-apply the real per-side clearance, exactly as both readers do. The juz
            // rail's side keeps its inset, so the rail sits beside the rows rather than on them.
            #if os(iOS)
            .readerLandscapeWidth(isCompactHeight, keepsTrailing: showsJuzRail)
            #else
            .readerLandscapeWidth(isCompactHeight)
            #endif
            #if os(iOS)
            // The ONE destination the summary doors share, on the List itself - not on a
            // lazy row (its destination never fires), and not on `pathNavigation`'s stack, which is
            // built only when `usesColumnNavigation` is false. Parked there, an iPad/Mac tap set
            // `openSummaryDoor` and nothing read it: no door opened, and because the binding's setter
            // only runs when a destination pops, the flag never cleared, so every later tap was
            // swallowed too (Abu, 2026-10-06: "i go to quran in ipad and mac on grid then click on one
            // nothing happens and it lwokey just partialyl crashes"). The doors are not grid-only - they
            // were dead in the sidebar's list mode as well.
            .pushDestination(isPresented: Binding(
                get: { openSummaryDoor != nil },
                set: { if !$0 { openSummaryDoor = nil } }
            )) {
                summaryDoorDestination(openSummaryDoor)
            }
            // The row's Quran Resources capsule (its page lists the related resources), on the same List
            // and through the same one-door-at-a-time guard.
            .pushDestination(item: $openResource) { TabResourceScreen(resource: $0) }
            #endif
            .compactListSectionSpacing()
            #if os(iOS)
            // The phone, iPad and Mac draw their own juz rail below instead of the system index.
            .listSectionIndexVisibilityWhenAvailable(visible: false)
            .overlay(alignment: .trailing) {
                if !railItems.isEmpty {
                    juzRail(railItems, proxy: scrollProxy)
                }
            }
            // With the rail, how far down the list is: the bar under the navigation bar.
            .scrollProgressBar(!railItems.isEmpty, following: .juz)
            // The juz of the row at the top, floating over the list in every sort (Abu, 2026-12-10:
            // "the juz being at the top of surahs no matter what"). Rows carry their juz
            // (`floatingJuzMark`); the summary above them carries none, so it shows once the
            // surahs reach the top. Not while a search is typed: the answers are not a place in
            // the Quran.
            .floatingJuzPill(isBrowsing)
            #else
            .listSectionIndexVisibilityWhenAvailable(visible: isJuzSort && searchText.isEmpty)
            #endif
            // Apple Music-style: the bottom bar minimizes while scrolling down, restores on scroll-up.
            .collapseBarsOnScroll($barsCollapsed)
            // No list-level `.animation(...)` here - it makes lazily-loaded rows stutter while scrolling
            // (SurahView has none). The sort-change transition is already animated at the toggle sites via
            // `withAnimation` in `chooseSortMode` / the sort-direction picker.
            #if os(watchOS)
            .searchable(text: $searchText.animation(.easeInOut), prompt: Text("Search"))
            #endif
            .onChange(of: searchText) { txt in
                if txt.isEmpty { searchClearedAt = Date() }
                // A new query starts Best Match at its first page again.
                rankedLimit = searchFilters.sort == .relevance ? Self.rankedPageSize : Self.rankedHitLimit
                handleAyahSearchChange(txt)
                #if os(iOS)
                runAISearch(query: txt)
                #endif
            }
            #if os(iOS)
            // A filter is a new question about the same words: ask again at once, no typing debounce.
            .onChange(of: searchFilters) { filters in
                filters.persistPreferences()
                rankedLimit = filters.sort == .relevance ? Self.rankedPageSize : Self.rankedHitLimit
                handleAyahSearchChange(searchText, debounce: false)
                runAISearch(query: searchText)
            }
            // A restore or a reset replaced the stored choices under a search that is open: take the
            // new ones, or the next button tapped here wrote the old ones back over them (2026-12-25).
            .onReceive(NotificationCenter.default.publisher(for: Settings.storedContentReplacedNotification)) { _ in
                let stored = QuranSearchFilters.restored()
                if searchFilters.hiddenKinds != stored.hiddenKinds { searchFilters.hiddenKinds = stored.hiddenKinds }
                if searchFilters.sort != stored.sort { searchFilters.sort = stored.sort }
            }
            #endif
            #if os(iOS)
            // Focusing the search field starts the one-time AI vector build (or its disk load) EARLY, so
            // by the time a query is typed the semantic results usually appear with the keyword ones.
            .onChange(of: isQuranSearchFocused) { focused in
                if focused { searchFilterRowHeld = false }
                // Choose Surah searches surahs only: nothing to warm.
                guard focused, !isPicker else { return }
                // The ayah index is built on demand (or ahead of time on the full tier, see Al-IslamApp);
                // focusing the field is the earliest signal a search is coming.
                quranData.ensureVerseSearchIndex()
                prepareQuranSemanticCorpus()
                prewarmRankedLanes()
                // Roots and topics answer in the same list; on the reduced tier nothing warmed them.
                QuranTopicsStore.prewarm()
                MorphologyStore.prewarm()
                // The themes and passages too (2026-12-26): the first answer opens their packs and folds
                // every name, and it did that on the main thread under the second letter typed. A search
                // for nothing in particular does both here, off it, while the keyboard comes up.
                Task.detached(priority: .utility) {
                    _ = ThematicTopicsStore.shared.search("all", limit: 6)
                    _ = QuranTopicsStore.shared.search("all", limit: 8)
                    _ = AyahThemesStore.shared.search("all", limit: 6)
                }
            }
            // The one-time vector build finishing mid-query: re-run the pending AI search so the results
            // appear the moment the corpus is ready, without another keystroke.
            .onChange(of: semanticEngine.readyCorpora) { ready in
                guard ready.contains(quranSemanticCorpusID) else { return }
                runAISearch(query: searchText)
            }
            #endif
            #if os(iOS)
            // The moment an ayah push happens while a TEXT search is live, the query travels with it so
            // the destination colors the matched snippet. Route-level, not gesture-level: a tap gesture
            // on the row (even simultaneous) blocked the NavigationLink from firing at all.
            .onChange(of: path) { newPath in
                stashArrivalTerm(for: newPath.last)
            }
            .onChange(of: selectedRoute) { newRoute in
                stashArrivalTerm(for: newRoute)
            }
            #endif
            .onChange(of: quranData.isVerseSearchReady) { isReady in
                guard isReady else { return }
                handleAyahSearchChange(searchText, debounce: false)
            }
            .onChange(of: librarySearchKey) { _ in
                guard !searchFilters.libraries.isEmpty, !searchText.isEmpty else { return }
                handleAyahSearchChange(searchText, debounce: false)
                // Both lanes, as the handlers around this one: an ayah just un-bookmarked stayed under the AI
                // matches (2026-12-26).
                #if os(iOS)
                runAISearch(query: searchText)
                #endif
            }
            // The riwayah changed under a search that is on the page (from the reader pushed over it,
            // or the iPad's other column): its rows are the old riwayah's numbers, and a riwayah
            // switch reloads nothing, so they stood over the new text until the next letter typed.
            // Ask again; the index notices it was built for the other riwayah and rebuilds (2026-12-25).
            .onChange(of: settings.displayQiraahForArabic) { _ in
                guard !searchText.isEmpty else { return }
                handleAyahSearchChange(searchText, debounce: false)
                #if os(iOS)
                runAISearch(query: searchText)
                #endif
            }
            .onChange(of: settings.quranSortMode) { mode in
                guard !supportsSurahSortDirection(mode),
                      settings.quranSortDirection == .surahOrder else { return }
                settings.quranSortDirection = .ascending
            }
            // Asc / Desc orders a search's ayahs too: the list is asked for again, from the other end.
            .onChange(of: searchListsDescending) { _ in
                guard !searchText.isEmpty else { return }
                handleAyahSearchChange(searchText, debounce: false)
            }
            #if os(iOS)
            // The picker's open-time landing on the current surah. Its own channel, not
            // `scrollToSurahID`: that one is a user's "show me this surah", animated and to the top.
            // Unanimated, and repeated, because the sheet's presentation swallows a scroll issued
            // mid-transition.
            .onChange(of: scrollPickerToCurrent) { id in
                landPicker(on: id, proxy: scrollProxy)
            }
            // Turned on its side the grid doubles its columns, so every row of tiles is another one and the
            // list kept only how far down it was: Al-Mulk became Al-Qadr. The delivered count, because this
            // closure belongs to the view from before the turn.
            .onChange(of: quranGridColumns.count) { columns in
                guard let picker, usesGrid else { return }
                landPicker(on: picker.currentSurahID, columns: columns, proxy: scrollProxy)
            }
            #endif
            // A juz jump from outside the rail lands exactly as a tap on the rail does.
            .onChange(of: juzJump) { request in
                guard let request else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    #if os(iOS)
                    jumpToJuz(request.juz, proxy: scrollProxy)
                    settleJuzJump(request.juz)
                    #else
                    scrollProxy.scrollTo(Self.juzRowAnchor(request.juz), anchor: .top)
                    #endif
                }
            }
            .onChange(of: scrollToSurahID) { id in
                guard id > 0 else { return }
                // From the tab's grid the jump shows the list for this visit (`listForJump`) without
                // touching the stored choice. Otherwise this is exactly the Version 4.4.4 scroll, which
                // felt right: one delayed, animated scrollTo, no retry loop, no settle attempts.
                if usesGrid, !isPicker { listForJump = true }
                #if os(iOS)
                let row = isPicker ? surahRowID(id) ?? "surah_\(id)" : "surah_\(id)"
                #else
                let row = "surah_\(id)"
                #endif
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    // Asked from a search, the list has only just come back whole and nothing in it is
                    // measured: a slide across it shows empty screens and stops short, so it lands.
                    let leavingSearch = Date().timeIntervalSince(searchClearedAt) < 0.5
                    withAnimation(leavingSearch ? nil : .default) {
                        scrollProxy.scrollTo(row, anchor: .top)
                    }
                }
            }
            #if DEBUG
            // "-quranRootScroll <n>": 2 s after the root appears, scrolls its List to the view with that
            // Int identity, centred - a grid tile's surah number - or to the surah grid's chunk row
            // starting at tile n (a multiple of `tileGridChunk(columns:)`, `surahGridChunkID`). The
            // only headless way to put a chunk seam on screen: a simulated swipe that starts on a tile
            // is taken by its hold layer, and one at the edge by the back-swipe zone.
            .onAppear {
                let args = ProcessInfo.processInfo.arguments
                guard let i = args.firstIndex(of: "-quranRootScroll"), args.indices.contains(i + 1),
                      let id = Int(args[i + 1]) else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                    scrollProxy.scrollTo(id, anchor: .center)
                    scrollProxy.scrollTo(Self.surahGridChunkID(prefix: Self.browseGridPrefix, start: id), anchor: .center)
                }
            }
            #endif

        }
        .tabRootTitle(isPicker ? "Choose Surah" : "Al-Quran")
        #if os(iOS)
        // The leading ⋯ More menu (the sort, the reading mode, the grid), in both modes. Choose Surah
        // wears the sheet's X there instead: flipping the reading mode or opening the planner from a
        // sheet over the reader is the tab's business.
        .modifier(QuranLeadingToolbar(
            isPicker: isPicker,
            showReadingModeConfirm: $showReadingModeConfirm,
            pendingReadingLayout: pendingReadingLayout,
            isPreparingPageMode: isPreparingPageMode,
            performReadingModeToggle: performReadingModeToggle,
            push: { surahID, ayahID in push(surahID: surahID, ayahID: ayahID) },
            moreMenuItems: AnyView(moreMenuItems),
            gridShortcut: MenuShortcut(settings.gridMode && !listForJump ? String(localized: "Show as List") : String(localized: "Show as Grid")) {
                settings.hapticFeedback()
                withAnimation {
                    if listForJump { listForJump = false } else { settings.gridMode.toggle() }
                }
            },
            plannerRequest: $plannerRequest
        ))
        // The trailing buttons live in their own modifier so iOS 26 can interleave ToolbarSpacers between
        // them - without spacers, Liquid Glass merges adjacent trailing items into ONE capsule. (A separate
        // view-level branch because ToolbarContentBuilder can't branch on availability while the app deploys
        // to iOS 15.)
        .modifier(QuranTrailingToolbar(
            isPicker: isPicker,
            khatmEditMode: $khatmEditMode,
            showingSettingsSheet: $showingSettingsSheet,
            usesColumnNavigation: usesColumnNavigation
        ))
        .onAppear {
            // Back from the surah the jump opened (or from another tab): the grid again.
            if listForJump { listForJump = false }
            #if os(iOS)
            if let picker {
                // Open ALREADY standing on the surah the reader is showing, the way the old picker
                // did, in tiles as in rows and wherever the sort puts it (`surahRowID`).
                scrollPickerToCurrent = picker.currentSurahID
                #if DEBUG
                // "-pickerSearch <text>" types into this search field a beat after the sheet opens, so
                // its results can be screenshotted headlessly (idb types ASCII only: no keycode for ٥).
                let args = ProcessInfo.processInfo.arguments
                if let i = args.firstIndex(of: "-pickerSearch"), i + 1 < args.count {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { searchText = args[i + 1] }
                }
                #endif
                return
            }
            // List mode's launch readiness: the under-cover warm waits for this body to have been
            // evaluated once (plus a turn of the run loop for it to commit) instead of a fixed settle.
            // Page mode reports from the pushed reader instead (`SurahPageReader.onAppear`), except in
            // the iPad's and Mac's columns while the reader's column is still held back
            // (`DetailColumnGate`): a reader that is not built cannot report, and the walk would wait
            // out its whole cap for it.
            if !settings.quranPageMode || (usesColumnNavigation && !DetailColumnGate.quran.isOpen) {
                LaunchClock.mark("quran view appeared")
                Task { @MainActor in
                    await Task.yield()
                    LaunchWarmup.shared.markQuranTabLaidOut()
                }
            }
            #endif
            #if os(watchOS)
            // The watch defers the Quran parse past the launch reveal (`AlIslamApp.warmUnderCover`);
            // this is the backstop for a visit before that hand-off has run. Not during the under-cover
            // tab walk, which also lands here - that would put the parse back on the launch path.
            if LaunchWarmup.shared.isWarm { quranData.ensureLoading() }
            #endif
            #if DEBUG
            // Headless visual verification, the Hadith tab's pattern: `-launchQuranSettings`
            // presents this sheet directly. DEBUG builds only.
            if ProcessInfo.processInfo.arguments.contains("-launchQuranSettings") {
                showingSettingsSheet = true
            }
            // `-juzJump <n>`: a JUMP TO JUZ tap on juz n, 2.5 s after the root appears (juz mode).
            if let i = ProcessInfo.processInfo.arguments.firstIndex(of: "-juzJump"),
               ProcessInfo.processInfo.arguments.indices.contains(i + 1),
               let juz = Int(ProcessInfo.processInfo.arguments[i + 1]) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                    juzJump = JuzJumpRequest(juz: juz)
                }
            }
            if ProcessInfo.processInfo.arguments.contains("-openThemes") {
                if columnLayoutActive { raiseSummaryDoor(.themes) } else { debugOpenThemes = true }
            }
            if Self.debugWantsHistory {
                if columnLayoutActive { raiseSummaryDoor(.history) } else { debugOpenHistory = true }
            }
            if Self.debugWantsDailyHub {
                if columnLayoutActive { raiseSummaryDoor(.daily) } else { debugOpenDailyHub = true }
            }
            if Self.debugWantsNumbers {
                if columnLayoutActive { raiseSummaryDoor(.numbers) } else { debugOpenNumbers = true }
            }
            #endif
        }
        .sheet(isPresented: $showingSettingsSheet) {
            // A `NavigationStack` from iOS 16, so the page's `navigationDestination` pushes land in the
            // sheet; see `SettingsSheetStack`.
            SettingsSheetStack { SettingsQuranView(presentedAsSheet: true) }
                .smallMediumSheetPresentation()
        }
        .sheet(isPresented: $showAskAI) {
            if #available(iOS 16.0, *) {
                // The words alone: the operator symbols mean nothing any more, to the search or the chat.
                AskAIChatSheet(initialQuestion: QuranSearchFilters.plainWords(searchText))
            }
        }
        .sheet(isPresented: $showReciterPickerSheet) {
            SheetNavigationContainer {
                ReciterListView(dismissAfterSelectingReciter: true)
                    .environmentObject(settings)
                    .toolbar {
                        ToolbarItem(placement: .navigationBarLeading) {
                            Button {
                                settings.hapticFeedback()
                                showReciterPickerSheet = false
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.body.weight(.semibold))
                            }
                            .tint(settings.accentColor.color)
                        }
                    }
            }
            // Full height, where the current reciter's name stands under the title and the list has the
            // room to show it checked (Abu, 2026-12-13: "for choose reciter tell me who the current reciter
            // is so maybe make it full screen").
            .smallMediumSheetPresentation(startLarge: true)
        }
        .onDisappear {
            withAnimation {
                // Three letters, as everywhere else a search is saved (here and on the Hadith tab):
                // leaving the tab mid-word saved "a" or "ba" into Recent Searches (2026-12-13).
                persistQuranSearchHistoryIfNeeded(searchText, requireMinLength: true)
            }
        }
        .onChange(of: settings.showOtherQiraatReciters) { enabled in
            // Qiraat overlays are skipped at launch when off; load them in the background once enabled.
            if enabled { quranData.reloadForQiraahAvailabilityChange() }
        }
        .overlay(alignment: .top) {
            searchHelpOverlay
        }
        .confirmationDialog("Remove Quick Search Help?", isPresented: $confirmingSearchHelpRemoval,
                            titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                settings.hapticFeedback()
                withAnimation(.easeInOut) { quranSearchHelpRemoved = true }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your recent searches stay. You can bring the help back in Quran Settings.")
        }
        // The filter buttons ride above the results for as long as a search (or a filter) is live.
        // Applied after the help card, so the card sits under the row instead of behind it.
        // `adaptiveSafeArea`: the system's scroll-edge treatment under the row on iOS 26, so results
        // dissolve as they pass beneath the buttons instead of showing through them.
        .adaptiveSafeArea(edge: .top, spacing: 0) {
            searchFilterBar
        }
        .sheet(isPresented: $showSearchFilterSheet) {
            QuranSearchFilterSheet(filters: $searchFilters, surahs: quranData.quran)
                .smallMediumSheetPresentation()
        }
        // The result rows paint by the Match button's rule, not only filter by it.
        .environment(\.searchWordRule, searchFilters.highlightWordRule(for: searchText))
        .safeAreaInset(edge: .bottom) {
            nowPlayingInset
        }
        // `spacing: 0`: the mini player above carries its own 8pt cushion; pre-26 `safeAreaInset`'s
        // default 8pt on top of it made the gap 16pt where iOS 26 draws 8.
        .adaptiveSafeArea(edge: .bottom, spacing: 0) {
            bottomControls
        }
        #endif
    }

    #if os(iOS)
    /// The row of filter buttons. Mounted only while it has something to act on: the field focused, a
    /// query typed, or a filter still set (so a narrowed list never hides the control that narrowed it).
    @ViewBuilder
    private var searchFilterBar: some View {
        // Not in Choose Surah: every chip shapes an ayah-text search, and the sheet runs none.
        if !isPicker, isQuranSearchFocused || !searchText.isEmpty || searchFilters.hasSessionFilters || searchFilterRowHeld {
            QuranSearchFilterBar(filters: $searchFilters, surahs: quranData.quran,
                                 rootInForce: compiledSearch.root != nil) {
                showSearchFilterSheet = true
            }
            .holdsSearchFilterRow($searchFilterRowHeld)
            // Before iOS 26 nothing dissolves the rows passing under the buttons, so the row carries
            // the bar material the navigation bar above it has.
            .background {
                if #unavailable(iOS 26.0) {
                    Rectangle().fill(.bar).ignoresSafeArea(edges: .top)
                }
            }
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }
    #endif

    @ViewBuilder
    private var nowPlayingInset: some View {
        #if os(iOS)
        // On iPad/Mac the open-surah (detail) pane shows its own Now Playing bar; don't duplicate it in
        // the sidebar list when using side-by-side column navigation.
        // Nor in the Choose Surah sheet: the reader right behind it is showing the same bar.
        if !usesColumnNavigation, !isPicker {
            let active = playbackPhase.isPlaying || playbackPhase.isPaused
            // Insert/remove the bar on isPlaying||isPaused with `.animation` so SwiftUI animates BOTH the fade
            // (the bar's `.transition`) and the height collapse natively. The bar keeps its content while
            // fading out via `retainedContext`, and "Stop Playing" defers `stop()`, so closing still works.
            VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                if active {
                    if #available(iOS 16.0, *) {
                        NowPlayingView(quranView: true, scrollDown: $scrollToSurahID, searchText: $searchText) { context in
                            push(surahID: context.surah.id, ayahID: playbackPhase.isPlayingSurah ? nil : context.ayahNumber)
                        }
                    } else {
                        NowPlayingView(quranView: true, scrollDown: $scrollToSurahID, searchText: $searchText)
                    }
                }
            }
            // The mini player minimizes with the rest of the bars.
            .minimizedBarStyle(barsCollapsed && !isQuranSearchFocused)
            .padding(.horizontal, 24)
            .padding(.bottom, active ? BottomBarCushion.standard : 0)
            .background(Color.white.opacity(0.00001))
            .animation(.easeInOut, value: active)
        }
        #endif
    }

    @ViewBuilder
    private var bottomControls: some View {
        #if os(iOS)
        // Apple Music-style: while scrolling down, the secondary rows fold away and the search row shrinks;
        // scrolling up (or typing) brings everything back. Never minimized mid-search. The rows STAY MOUNTED
        // and collapse via height+opacity - `if` insertion/removal snapshots their glass as hard black boxes.
        // Scroll-collapse is OFF: the sort row stays put while scrolling.
        // (Was: `!barsCollapsed || isQuranSearchFocused` - restore to fold it away again.)
        // It folds while the search field is FOCUSED: it orders browsing, and over the keyboard its
        // height is the help card's and the first result's.
        // It also stands down while a query is on the page: it orders BROWSING, a search leads with
        // the surah named for the query, and over results it is one more row to read past. With
        // "Every Filter as a Button" on it stays, as it did.
        // While browsing, the tab's sort is the pill beside SURAHS (`sortsInHeader`), so this row is only
        // Choose Surah's.

        let secondaryVisible = !isQuranSearchFocused
            && (searchText.isEmpty ? !sortsInHeader : showsEveryFilterButton)

        // Landscape lays the two rows SIDE BY SIDE instead of stacking them. Stacked, this inset took
        // 162pt of a 402pt band and the browse list was left 162pt - less than one juz card, so JUMP TO
        // JUZ never came on screen. The band is 874pt wide and both rows are happy at half of it, so
        // turning the stack on its side gives the list back ~52pt without hiding a single control.
        // `AnyLayout` (iOS 16+) rather than branching the view tree: branching rebuilds the rows on every
        // rotation, which drops the search field's focus and its text. Pre-16 keeps the stack.
        Group {
            if #available(iOS 16.0, *) {
                let layout = isCompactHeight
                    ? AnyLayout(HStackLayout(alignment: .center, spacing: secondaryVisible ? 10 : 0))
                    : AnyLayout(VStackLayout(spacing: SafeAreaInsetVStackSpacing.standard))
                layout { bottomControlRows(secondaryVisible: secondaryVisible) }
            } else {
                VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                    bottomControlRows(secondaryVisible: secondaryVisible)
                }
            }
        }
        // Value-gated spring, INSIDE the keyboard transaction-strip below (inner modifiers win): without it
        // the strip also swallowed the collapse animation and the sort row popped in and out as a hard box.
        // Being value-gated, it never touches the keyboard-driven position changes the strip exists for.
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
        .padding(.horizontal, 24)
        .padding(.bottom, BottomBarCushion.standard)
        .background(Color.white.opacity(0.00001))
        // Strip the inherited animation transaction so this bottom bar SNAPS to its keyboard-driven position
        // instead of easing on its own curve. Dismissing the keyboard on scroll fires onFocusChanged →
        // `withAnimation { isQuranSearchFocused = … }`, whose easeInOut then collides with the keyboard's own
        // frame animation on the same bar - the "weird" lurch. Same `.transaction { $0.animation = nil }` fix
        // as NowPlayingView's progress bar; the keyboard supplies the motion, so the bar tracks it cleanly.
        .transaction { $0.animation = nil }
        #else
        EmptyView()
        #endif
    }

    /// The two rows inside `bottomControls`, built once and placed by whichever layout that chooses.
    @ViewBuilder
    private func bottomControlRows(secondaryVisible: Bool) -> some View {
        #if os(iOS)
        // (Recent-search chips used to stack above the sort row while the field was focused;
        // they live in the search-help card over the list now - see `searchHelpOverlayCard`.)
        // Not in the tab at all while its sort is the pill beside SURAHS: hidden, it was still there for
        // VoiceOver to land on. "Every Filter as a Button" alone brings it back, over a search.
        if !sortsInHeader || showsEveryFilterButton {
            sortControls
                // Side by side the sort row takes a share of the WIDTH rather than a row of height, so the
                // height clamp would squash it to nothing; only the stacked layout collapses it vertically.
                .frame(height: (secondaryVisible || isCompactHeight) ? nil : 0)
                // Side by side, the sort row is capped so the search field keeps the larger share. 440pt
                // holds the Asc/Desc segments and the sort menu at their natural widths; below about 400
                // the segmented control starts clipping its own labels.
                // Leading, not centred: inside the capped frame a centred row floated inward and left a
                // gap against the gutter while crowding the search field beside it.
                // Side by side, a hidden row gives its WIDTH back as well: transparent but still 440pt wide,
                // it pushed the search field into the right half beside a blank gap whenever the sort was
                // put away (a query typed, the field focused, Simple Mode's default sort).
                .frame(maxWidth: isCompactHeight ? (secondaryVisible ? 440 : 0) : nil, alignment: .leading)
                // The clip exists ONLY to hide the row while it collapses (its height stacked, its width side
                // by side). Open side by side, clipping shaved the segmented control's leading edge.
                .modifier(ClipWhenStacked(stacked: !isCompactHeight || !secondaryVisible))
                .opacity(secondaryVisible ? 1 : 0)
                .allowsHitTesting(secondaryVisible)
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: secondaryVisible)
                .accessibilityHidden(!secondaryVisible)
        }
        searchAndPlaybackRow
            .minimizedBarStyle(barsCollapsed && !isQuranSearchFocused)
        #endif
    }

    /// Recent searches, inside the search-help card (the Safari / App Store placement).
    @ViewBuilder
    private var quranRecentSearches: some View {
        #if os(iOS)
        RecentSearchChips(
            queries: settings.quranSearchHistory,
            onPick: { query in
                searchText = query
                settings.addQuranSearchHistory(query)
                endEditing()
            },
            onRemove: { settings.removeQuranSearchHistory($0) }
        )
        #endif
    }

    private var sortControls: some View {
        #if os(iOS)
        HStack(spacing: 8) {
            sortDirectionPicker
            sortModeMenu
                .frame(minWidth: 150, maxWidth: 180)
        }
        // Stacked (portrait) the row owns the full width and centres in it. Beside the search field in
        // landscape it must sit flush against the gutter instead, or it floats into the field's space.
        .frame(maxWidth: .infinity, alignment: isCompactHeight ? .leading : .center)
        #else
        EmptyView()
        #endif
    }

    @ViewBuilder
    private var sortDirectionPicker: some View {
        #if os(iOS)
        // Khatm mode reuses this slot for a Surah/Juz grouping toggle instead of Asc/Desc.
        if settings.quranSortMode == .khatm {
            khatmGroupingPicker
        } else {
            // Bind to the stored @AppStorage raw via its projected binding (like SettingsView's color-theme
            // picker). A hand-rolled Binding(get:set:) closure over `settings` does NOT drive a segmented
            // Picker's selection here - the segment never commits - which is why this used to refuse to switch.
            Picker("Sort Direction", selection: $quranDisplay.quranSortDirectionRaw) {
                ForEach(sortDirectionOptions) { direction in
                    Text(direction.title)
                        .accessibilityLabel(direction.accessibilityTitle)
                        .tag(direction.rawValue)
                }
            }
            .pickerStyle(SegmentedPickerStyle())
            // Non-interactive glass: interactive Liquid Glass steals per-segment taps on real iOS 26
            // hardware (works in the simulator, freezes on device), so keep it decorative only.
            .conditionalGlassEffect(interactive: false)
            .frame(maxWidth: .infinity)
            .onChange(of: settings.quranSortDirectionRaw) { _ in settings.hapticFeedback() }
        }
        #else
        EmptyView()
        #endif
    }

    private var khatmGroupingPicker: some View {
        #if os(iOS)
        // Projected @AppStorage binding (like ArabicView's font picker). A custom Binding(get:set:) closure
        // wouldn't commit the segment here - that was the "can't switch to Juz" bug.
        Picker("Khatm Grouping", selection: $quranDisplay.khatmGroupByJuz) {
            Text("Surah")
                .accessibilityLabel("Group by Surah")
                .tag(false)
            Text("Juz")
                .accessibilityLabel("Group by Juz")
                .tag(true)
        }
        .pickerStyle(SegmentedPickerStyle())
        // Non-interactive glass: interactive Liquid Glass steals per-segment taps on real iOS 26 hardware
        // (works in the simulator, freezes on device), so keep it decorative only.
        .conditionalGlassEffect(interactive: false)
        .frame(maxWidth: .infinity)
        .onChange(of: settings.khatmGroupByJuz) { _ in settings.hapticFeedback() }
        #else
        EmptyView()
        #endif
    }

    private var sortDirectionOptions: [Settings.QuranSortDirection] {
        if supportsSurahSortDirection(settings.quranSortMode) {
            return [.surahOrder, .ascending, .descending]
        }
        return [.ascending, .descending]
    }

    private func supportsSurahSortDirection(_ mode: Settings.QuranSortMode) -> Bool {
        switch mode {
        case .revelation, .page, .ayahs, .words, .letters:
            return true
        case .surah, .juz, .simpleJuz, .khatm, .sajdah, .muqattaat, .pages:
            return false
        }
    }

    private var sortModeMenu: some View {
        #if os(iOS)
        Menu {
            // Twelve ways, all on screen at once, in four named groups (Abu, 2026-12-22, on four rows with a
            // line under each: "organize it better make the lines better if not maybe we should revert").
            ForEach(Settings.QuranSortMode.menuGroups, id: \.title) { group in
                MenuChoiceRows(group.title, choices: group.modes.map { MenuChoice($0, $0.title, systemImage: $0.systemImage) },
                               selection: settings.quranSortMode, choose: chooseSortMode)
            }
        } label: {
            HStack(spacing: 8) {
                // No icon in the iPad sidebar: its 150 pt menu beside the Asc / Desc picker has room
                // for the name or the icon, and "Broken Letters" lost its end with both (2026-10-12).
                if !usesColumnNavigation {
                    Image(systemName: settings.quranSortMode.systemImage)
                        .imageScale(.medium)
                }
                Text(settings.quranSortMode.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    // 0.7 for the iPad sidebar, where 0.8 still cut "Broken Letters" to "Broken Let..."
                    // (2026-10-12); the phone's row never needs to shrink.
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 32)
            .padding(.horizontal, 12)
            .contentShape(Rectangle())
        }
        // Opened upward from the bottom of the list, the rows would come out last first.
        .fixedMenuOrder()
        .conditionalGlassEffect()
        #else
        EmptyView()
        #endif
    }

    /// The sort stands beside the title of the list it orders since 2026-12-22, so the bottom of the tab is
    /// search and play alone. Choose Surah keeps its row at the bottom: its page is that list and no more.
    private var sortsInHeader: Bool { !isPicker }

    /// The sort as a pill beside the list's title: its order and the twelve ways in one menu. The arrow lit
    /// on it is the order the list is in now (Abu, 2026-12-22: "is there still asc and desc?").
    private var sortHeaderControl: AnyView? {
        #if os(iOS)
        guard sortsInHeader else { return nil }
        return AnyView(Menu {
            if settings.quranSortMode == .khatm {
                MenuChoiceRows(String(localized: "Group By"),
                               choices: [MenuChoice(false, String(localized: "Surah"), systemImage: "book"),
                                         MenuChoice(true, String(localized: "Juz"), systemImage: "square.stack.3d.up")],
                               selection: settings.khatmGroupByJuz) { byJuz in
                    withAnimation(.easeInOut(duration: 0.22)) { settings.khatmGroupByJuz = byJuz }
                }
            } else {
                MenuChoiceRows(String(localized: "Order"),
                               choices: sortDirectionOptions.map { MenuChoice($0, $0.accessibilityTitle, systemImage: Self.orderSymbol($0)) },
                               selection: settings.quranSortDirection) { direction in
                    withAnimation(.easeInOut(duration: 0.22)) { settings.quranSortDirection = direction }
                }
            }
            ForEach(Settings.QuranSortMode.menuGroups, id: \.title) { group in
                MenuChoiceRows(group.title, choices: group.modes.map { MenuChoice($0, $0.title, systemImage: $0.systemImage) },
                               selection: settings.quranSortMode, choose: chooseSortMode)
            }
            // What each row says beside its Makkah or Madinah sign. The Revelation sort leads with the number itself.
            Toggle(isOn: Binding(get: { settings.showRevelationNumber },
                                 set: { settings.hapticFeedback(); settings.showRevelationNumber = $0 })) {
                Label("Show Revelation Number", systemImage: "number")
            }
            .disabled(settings.quranSortMode == .revelation)
        } label: {
            SectionHeaderPillLabel(settings.quranSortMode.title) { sortPillSymbol }
        }
        .fixedMenuOrder()
        .accessibilityLabel(Text("Sort"))
        .accessibilityValue(Text(sortPillValue)))
        #else
        return nil
        #endif
    }

    /// Khatm has a grouping where the others have an order.
    @ViewBuilder
    private var sortPillSymbol: some View {
        if settings.quranSortMode == .khatm {
            Image(systemName: "arrow.up.arrow.down")
        } else if settings.quranSortDirection == .surahOrder {
            Image(systemName: Self.orderSymbol(.surahOrder))
        } else {
            SortOrderSymbol(descending: settings.quranSortDirection == .descending)
        }
    }

    private var sortPillValue: String {
        let mode = settings.quranSortMode
        return mode == .khatm ? mode.title : "\(mode.title), \(settings.quranSortDirection.accessibilityTitle)"
    }

    private static func orderSymbol(_ direction: Settings.QuranSortDirection) -> String {
        switch direction {
        case .surahOrder: return "list.number"
        case .ascending: return "arrow.up"
        case .descending: return "arrow.down"
        }
    }

    /// The sorts whose list opens with its own SURAHS title; the others get one for the sort to stand by.
    private var sortHasNoHeader: Bool {
        switch settings.quranSortMode {
        case .surah, .revelation, .page, .ayahs, .words, .letters: return false
        case .juz, .simpleJuz, .khatm, .pages, .sajdah, .muqattaat: return true
        }
    }

    private func chooseSortMode(_ mode: Settings.QuranSortMode) {
        withAnimation(.easeInOut(duration: 0.22)) {
            settings.quranSortMode = mode
            if !supportsSurahSortDirection(mode), settings.quranSortDirection == .surahOrder {
                settings.quranSortDirection = .ascending
            }
        }
    }

    private var searchAndPlaybackRow: some View {
        #if os(iOS)
        // (The old UIKit search bar carried ~8pt of internal inset that this row cancelled with negative
        // leading/top padding; the compact SwiftUI bar has none, so the row needs no compensation - just
        // an ordinary gap between the field and the play button.)
        HStack(spacing: 8) {
            quranSearchBar

            // While the search field is focused, the playback menu slides away so the field takes the whole
            // width - you're searching, not reaching for playback.
            if !isQuranSearchFocused {
                playbackMenuButton
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        #else
        EmptyView()
        #endif
    }

    private var quranSearchBar: some View {
        #if os(iOS)
        SearchBar(
            // PLAIN binding, permanently. The animated binding came back once the duplicate-id crash was
            // closed - and the search still crashed: UICollectionView's update assertion fires when an
            // animated structural diff (sections appearing/disappearing per keystroke) interleaves with
            // the in-flight diffs of the async result pipelines (keyword at 150ms, AI at 250ms, Ask at
            // 900ms - each landing in its own transaction). See the crash log's recursive
            // `_updateVisibleCellsNow` → `_invalidateLayoutWithContext` → assertion. Every searchText-
            // driven List mutation is now transactionless; the type/delete/type crash dies with it.
            text: $searchText,
            focusRequestID: searchFocusRequestID,
            // A Go To button says what the field now reads: a page number, a juz, ...
            placeholder: searchFilters.goTo?.placeholder.localizedDigits ?? String(localized: "Search the whole Quran"),
            answeredText: holdsBrowsePage ? "" : searchText,
            onSearchButtonClicked: {
                self.endEditing()
            },
            onFocusChanged: { focused in
                withAnimation {
                    isQuranSearchFocused = focused
                }
                if focused {
                    searchTextAtFocusStart = searchText
                }
                if !focused {
                    if searchTextAtFocusStart.caseInsensitiveCompare(searchText) != .orderedSame {
                        persistQuranSearchHistoryIfNeeded(searchText, requireMinLength: true)
                    }
                }
            }
        )
        #else
        EmptyView()
        #endif
    }

    private var playbackMenuButton: some View {
        #if os(iOS)
        VStack {
            if playbackPhase.isLoading || playbackPhase.isPlaying || playbackPhase.isPaused {
                Button {
                    settings.hapticFeedback()
                    // Fully stop whether loading or playing - a loading tap used to only pause the in-flight
                    // load, which could then resume on its own.
                    quranPlayer.stop()
                } label: {
                    playbackMenuControlLabel {
                        if playbackPhase.isLoading {
                            RotatingGearView().transition(.opacity)
                        } else {
                            Image(systemName: "xmark.circle.fill")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .foregroundColor(settings.accentColor.color)
                                .transition(.opacity)
                        }
                    }
                }
                // A bare picture: VoiceOver read the symbol's name (2026-12-25).
                .accessibilityLabel(Text("Stop Playing"))
            } else {
                // Hold only, no double tap (2026-11-01): a double-tap shortcut made every plain tap wait
                // before the menu opened (`ShortcutMenu`). Play Last Listened is a row of the menu.
                ShortcutMenu(
                    hold: MenuShortcut(String(localized: "Choose Reciter")) {
                        settings.hapticFeedback()
                        showReciterPickerSheet = true
                    }
                ) {
                    Text("Quran Playback")
                        .foregroundColor(.secondary)

                    playbackMenuContent
                } label: {
                    playbackMenuControlLabel {
                        Image(systemName: "play.fill")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .foregroundColor(settings.accentColor.color)
                            .transition(.opacity)
                    }
                }
                // Without this, a menu popping UPWARD from this bottom-anchored button renders reversed,
                // dumping Choose Reciter (declared first, wanted on top) to the bottom.
                .fixedMenuOrder()
            }
        }
        #else
        EmptyView()
        #endif
    }

    private func playbackMenuControlLabel<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .frame(width: 26, height: 26)
            .frame(width: 50, height: 50)
            .contentShape(Rectangle())
            .conditionalGlassEffect()
    }

    #if os(iOS)
    /// A Hafs ayah: the audio is Hafs-numbered, and a surah can carry textless ids minted for the beta
    /// riwayat (A5).
    private func playRandomAyah() {
        guard let randomSurah = quranData.quran.randomElement(),
              let randomAyah = randomSurah.ayahs.filter({ !$0.textHafs.isEmpty }).randomElement() else { return }
        quranPlayer.playAyah(surahNumber: randomSurah.id, ayahNumber: randomAyah.id, continueRecitation: true)
    }

    /// A surah the chosen reciter recorded (R3, `randomRecordedSurah`).
    private func playRandomSurah() {
        if let randomSurah = quranPlayer.randomRecordedSurah() {
            quranPlayer.playSurah(surahNumber: randomSurah.id, surahName: randomSurah.nameTransliteration)
        } else {
            let randomID = Int.random(in: 1...114)
            let surahName = quranData.surah(randomID)?.nameTransliteration ?? "Random Surah"
            quranPlayer.playSurah(surahNumber: randomID, surahName: surahName)
        }
    }
    #endif

    @ViewBuilder
    private var playbackMenuContent: some View {
        #if os(iOS)
        // Reciter picker pinned to the very top, with a divider under it - the placement wanted for the
        // page-mode play menu, mirrored here so the reciter is the first thing every play menu offers.
        Button {
            settings.hapticFeedback()
            showReciterPickerSheet = true
        } label: {
            ChooseReciterMenuLabel()
        }

        Divider()

        // Bottom-up by importance (user-picked order): Play Last Listened sits at the visual BOTTOM -
        // nearest the thumb - with Random Surah above it and Random Ayah above that. The menus use
        // `fixedMenuOrder`, so declared order IS the visual top-to-bottom order.
        if settings.hides(.playRandomAyah) {
            Button {
                settings.hapticFeedback()
                playRandomSurah()
            } label: {
                Label("Play Random Surah", systemImage: "shuffle")
            }
        } else {
            MenuRow {
                MenuRowButton(String(localized: "Play Random Ayah"), systemImage: "shuffle.circle", columns: 2) {
                    playRandomAyah()
                }
                MenuRowButton(String(localized: "Play Random Surah"), systemImage: "shuffle", columns: 2) {
                    playRandomSurah()
                }
            }
        }

        if let last = settings.lastListenedSurah,
              let surah = quranData.surah(last.surahNumber) {
            Button {
                settings.hapticFeedback()
                quranPlayer.playSurah(
                    surahNumber: last.surahNumber,
                    surahName: last.surahName,
                    certainReciter: true
                )
            } label: {
                Label("Play Last Listened Surah (\(surah.displayName))", systemImage: "play.fill")
            }
        }
        #endif
    }

    @ViewBuilder
    private func primaryHistorySections(context: SearchDisplayContext) -> some View {
        #if os(iOS)
        // Summary mode is always on: the compact "Your Summary" lines are the one history presentation.
        if context.isSearching == false {
            boxed(summarySection(context: context))
        }
        #else
        NowPlayingView(quranView: true)

        if context.isSearching == false,
           settings.saveLastReadAyah,
           let lastReadSurah,
           let lastReadAyah {
            LastReadAyahRow(
                surah: lastReadSurah,
                ayah: lastReadAyah,
                favoriteSurahs: context.favoriteSurahs,
                bookmarkedAyahs: context.bookmarkedAyahs,
                searchText: $searchText,
                scrollToSurahID: $scrollToSurahID,
                showReadingHistory: $showReadingHistory,
                onSelectAyah: columnAyahSelectionHandler
            )
        }
        #endif
    }

    #if os(iOS)
    /// The Ayah of the Day's own items, the Hadith of the Day's `dailyMenuItems` twin (2026-12-13):
    /// Bookmark and Copy in the row every ayah menu opens on, then Hide for Today and Delete Forever, then
    /// the shuffle. On the summary line's hold and on today's row of its history.
    @ViewBuilder
    private func ayahOfTheDayMenuItems(surah: Surah, ayah: Ayah) -> some View {
        summaryAyahRow(surah: surah, ayah: ayah)

        summaryHistoryButton

        Button(role: .destructive) {
            settings.hapticFeedback()
            // The DAILY day (Fajr rollover by default), the key the line compares against.
            withAnimation { settings.ayahOfTheDayHiddenDate = settings.dailyDayKey() }
        } label: { Label("Hide for Today", systemImage: "eye.slash") }

        Button(role: .destructive) {
            settings.hapticFeedback()
            confirmDeleteAyahOfTheDayForever = true
        } label: { Label("Delete Forever", systemImage: "trash") }

        Divider()

        Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut) { settings.shuffleAyahOfTheDay() }
        } label: { Label("Shuffle the Ayah of the Day", systemImage: "shuffle") }
    }

    /// YOUR SUMMARY: Continue Reading with its verse, the last surah and the last ayah listened to, today's
    /// ayah with its verse, one row each (`SummaryRow`), and the tab's doors under them. Where the reader left
    /// off leads since 2026-12-22: it is what the tab is opened for most.
    @ViewBuilder
    private func summarySection(context: SearchDisplayContext) -> some View {
        let showAyah = settings.showAyahOfTheDay && settings.isAyahOfTheDayHiddenToday == false
        // Simple Mode keeps the two lines a reader comes back for, Continue Reading and the Ayah of the
        // Day; the listening lines step aside (the play menu resumes listening). Docs/Product/Simple
        // Mode Guide.md.
        let listenedHidden = settings.hides(.lastListenedTiles)
        let lastListened = settings.saveLastListenedSurah && !listenedHidden ? settings.lastListenedSurah : nil
        let entries = summaryEntries(
            lastRead: settings.saveLastReadAyah ? lastReadSurah.flatMap { surah in lastReadAyah.map { (surah: surah, ayah: $0) } } : nil,
            ayahOfTheDay: showAyah ? ayahOfTheDayPair : nil,
            lastListenedAyah: settings.saveLastListenedAyah && !listenedHidden ? lastListenedAyahPair : nil,
            lastListenedSurah: lastListened.flatMap { last in quranData.surah(last.surahNumber).map { (surah: $0, last: last) } }
        )
        // The tab's doors, as capsules at the foot of the section (`summaryDoorCapsules`), after its
        // Tutorial and About (`TabCapsuleRow`).
        let doors = summaryDoorCapsules()
        // The Hadith tab's summary, to the letter (2026-12-13): its arrow folds it, doors and all, and
        // a folded summary's trash puts it away until Quran Settings brings it back
        // (TabSections.swift). Put away, the capsules keep the top of the tab on their own.
        let expanded = settings.tabSectionExpanded(.quranSummary)
        // The whole section's hide follows the listening lines' trim alone, since Simple Mode's trims flip together.
        if !(listenedHidden && entries.isEmpty), settings.showsTabSection(.quranSummary) {
            Section(header: summaryHeader) {
                // Rows of the List like any other, with the List's own hairlines, menus and spacing between them.
                ForEach(expanded ? entries : []) { entry in
                    summaryRow(entry, isLead: entry.id == entries.first?.id)
                }

                // The doors under everything else in the section, in both modes (Abu, 2026-11-24: "put
                // it in summary underneath the bottom as a bunch of capsule buttons"). They were chips
                // here until 2026-10-11, then items of the ⋯ menu until this. (The "-openThemes" launch
                // hook pushes the theme screen from `pathNavigation`, never from a hidden link row here:
                // a zero-height row is still a List row that draws its band, and an isActive link inside
                // the path stack crashed against the mushaf auto-open.)
                // The tab's Tutorial and About lead the line (Abu, 2026-12-01: "Put tutorial in summary",
                // then "all one row horizotnal scroll tutorial and about come first").
                if expanded {
                    TabCapsuleRow(tab: .quran, doors: doors, underTiles: true, openResource: raiseResource) { raiseSummaryDoor(.about) }
                }
            }
        } else {
            // Simple Mode with no line to show, or the summary put away: the doors keep the top of
            // the tab, without the summary's header.
            Section {
                TabCapsuleRow(tab: .quran, doors: doors, openResource: raiseResource) { raiseSummaryDoor(.about) }
            }
        }
    }

    /// One item of the summary (`SummaryRow`).
    private func summaryRow(_ entry: SummaryEntry, isLead: Bool) -> some View {
        SummaryRow(
            id: entry.kind.rawValue,
            name: entry.ayah.map { "\(entry.surah.displayName) \(entry.surah.id):\($0.id)" } ?? entry.surah.displayName,
            kind: entry.kind == .reading ? [entry.title, entry.ayah.flatMap(summaryPlace)].compactMap { $0 }.joined(separator: " • ") : entry.title,
            icon: entry.icon,
            chip: settings.adhanChip(entry.ink),
            isLead: isLead,
            open: { push(surahID: entry.surah.id, ayahID: entry.ayah?.id) },
            playButton: {
                // One ayah's audio is Hafs-numbered; a whole surah's is not (`SurahPlaybackMenuItems`).
                if entry.ayah == nil || settings.isHafsDisplay {
                    SummaryQuranPlayButton(item: entry.kind.rawValue, surah: entry.surah.id) { playSummary(entry) }
                }
            },
            menu: { summaryMenuItems(entry) },
            detail: {
                // The two that are there to be read have their verse. What was only listened to is a place to go back
                // to, and says how far it got.
                if let ayah = entry.ayah {
                    if entry.kind != .listenedAyah {
                        SummaryVerseLines(surah: entry.surah, ayah: ayah)
                    }
                    if entry.kind == .reading {
                        let count = max(entry.surah.numberOfAyahs(for: settings.displayQiraahForArabic), ayah.id)
                        SummaryProgress(share: Double(ayah.id) / Double(count), spoken: String(localized: "\(ayah.id) of \(count)"))
                    }
                } else if let last = entry.lastListened, last.fullDuration > 0 {
                    Text(verbatim: "\(last.reciter.displayNameWithEnglishQiraah) • \(formatMMSS(last.currentDuration)) / \(formatMMSS(last.fullDuration))".localizedDigits)
                        .font(.footnote.monospacedDigit())
                        .foregroundColor(.secondaryOnGlass)
                        .multilineTextAlignment(.leading)
                        .padding(.top, 8)
                    SummaryProgress(share: last.currentDuration / last.fullDuration, spoken: "")
                }
            }
        )
        .modifier(DeleteAyahOfTheDayDialog(isPresented: entry.kind == .ayahOfTheDay ? $confirmDeleteAyahOfTheDayForever : .constant(false)))
        // What the row names changing (a new last read, a shuffled Ayah of the Day) cross-fades.
        .animation(.easeInOut, value: entry.surah.id * 1000 + (entry.ayah?.id ?? 0))
    }

    /// "Page 6", the Hafs mushaf's; none in a riwayah whose pages fall elsewhere.
    private func summaryPlace(of ayah: Ayah) -> String? {
        guard settings.isHafsDisplay, let page = ayah.page else { return nil }
        return String(localized: "Page \(page)")
    }

    /// Play: the surah from where the listening stopped, the day's ayah alone, and from any other ayah on to the
    /// surah's end.
    private func playSummary(_ entry: SummaryEntry) {
        if let last = entry.lastListened {
            quranPlayer.playSurah(surahNumber: last.surahNumber, surahName: last.surahName, certainReciter: true)
        } else if let ayah = entry.ayah {
            quranPlayer.playAyah(surahNumber: entry.surah.id, ayahNumber: ayah.id,
                                 continueRecitation: entry.kind != .ayahOfTheDay)
        }
    }

    /// The hold on a row: what can be done with it, the rest of its kind in History, and the way to take it off the
    /// summary.
    @ViewBuilder
    private func summaryMenuItems(_ entry: SummaryEntry) -> some View {
        if entry.kind == .ayahOfTheDay, let ayah = entry.ayah {
            ayahOfTheDayMenuItems(surah: entry.surah, ayah: ayah)
        } else {
            if let ayah = entry.ayah {
                summaryAyahRow(surah: entry.surah, ayah: ayah)

                if settings.isHafsDisplay {
                    Menu {
                        ayahPlayFromMenuItems(surah: entry.surah.id, ayah: ayah.id, settings: settings, quranPlayer: quranPlayer)
                    } label: {
                        Label("Play From Ayah", systemImage: "play.circle.fill")
                    }
                }
            } else {
                MenuRow(entry.surah.displayName) {
                    MenuRowButton(String(localized: "Open"), systemImage: "arrow.up.forward", columns: 2) {
                        push(surahID: entry.surah.id, ayahID: nil)
                    }
                    MenuRowButton(String(localized: "Play from Beginning"), systemImage: "memories", columns: 2) {
                        quranPlayer.playSurah(surahNumber: entry.surah.id, surahName: entry.surah.nameTransliteration)
                    }
                }
            }

            summaryHistoryButton

            Divider()

            Button(role: .destructive) {
                settings.hapticFeedback()
                withAnimation(.easeInOut) {
                    switch entry.kind {
                    case .listenedSurah: settings.lastListenedSurah = nil
                    case .listenedAyah: settings.lastListenedAyah = nil
                    default:
                        settings.lastReadSurah = 0
                        settings.lastReadAyah = 0
                    }
                }
            } label: {
                Label("Remove", systemImage: "minus.circle")
            }
        }
    }

    private var summaryHistoryButton: some View {
        Button {
            settings.hapticFeedback()
            raiseSummaryDoor(.history)
        } label: {
            Label("History", systemImage: "clock.arrow.circlepath")
        }
    }

    /// Open, Bookmark and Copy.
    private func summaryAyahRow(surah: Surah, ayah: Ayah) -> some View {
        let isBookmarked = settings.isBookmarked(surah: surah.id, ayah: ayah.id)
        return MenuRow("\(surah.displayName) \(surah.id):\(ayah.id)") {
            MenuRowButton(String(localized: "Open"), systemImage: "arrow.up.forward") {
                push(surahID: surah.id, ayahID: ayah.id)
            }
            MenuRowToggle(String(localized: "Bookmark"), systemImage: isBookmarked ? "bookmark.fill" : "bookmark",
                          isOn: isBookmarked) {
                settings.toggleBookmarkOrConfirm(surah: surah.id, ayah: ayah.id)
            }
            MenuRowButton(String(localized: "Copy"), systemImage: "doc.on.doc") {
                ShareAyahSheet.copyAyahToPasteboard(surahNumber: surah.id, ayahNumber: ayah.id, settings: settings, quranData: quranData)
            }
        }
    }

    /// "Delete Forever" on the Ayah of the Day asks first.
    private struct DeleteAyahOfTheDayDialog: ViewModifier {
        @ObservedObject private var quranDisplay = QuranDisplay.shared

        @Binding var isPresented: Bool

        func body(content: Content) -> some View {
            content.confirmationDialog("Are you sure?", isPresented: $isPresented, titleVisibility: .visible) {
                Button("Remove Permanently", role: .destructive) {
                    Settings.shared.hapticFeedback()
                    withAnimation { Settings.shared.showAyahOfTheDay = false }
                }
                Button("Cancel") {}
            } message: {
                Text("You can re-enable Ayah of the Day later in Quran Settings.")
            }
        }
    }

    /// One item of YOUR SUMMARY, resolved for its row (`summaryRow`).
    private struct SummaryEntry: Identifiable {
        let kind: SummaryLineKind
        let title: String
        let icon: String
        let surah: Surah
        var ayah: Ayah? = nil
        var lastListened: LastListenedSurah? = nil
        var id: String { kind.rawValue }

        /// Under Multicolor: reading in the tab's own green, listening in the periwinkle of the History
        /// door that keeps the rest of it, the day's ayah in gold.
        var ink: AdhanInk {
            switch kind {
            case .reading: return .reading
            case .listenedSurah, .listenedAyah: return .night
            case .ayahOfTheDay: return .stats
            }
        }
    }

    /// The summary's items in their order. No plus at the end of a line since 2026-12-22: what it unfolded
    /// (the ayahs read, what was listened to, the earlier Ayahs of the Day) is the History door's page.
    private func summaryEntries(
        lastRead: (surah: Surah, ayah: Ayah)?,
        ayahOfTheDay: (surah: Surah, ayah: Ayah)?,
        lastListenedAyah: (surah: Surah, ayah: Ayah)?,
        lastListenedSurah: (surah: Surah, last: LastListenedSurah)?
    ) -> [SummaryEntry] {
        var entries: [SummaryEntry] = []
        if let pair = lastRead {
            entries.append(SummaryEntry(kind: .reading, title: String(localized: "Continue Reading"), icon: "book.fill",
                                        surah: pair.surah, ayah: pair.ayah))
        }
        if let pair = lastListenedSurah {
            entries.append(SummaryEntry(kind: .listenedSurah, title: String(localized: "Last Listened Surah"), icon: "headphones",
                                        surah: pair.surah, lastListened: pair.last))
        }
        if let pair = lastListenedAyah {
            entries.append(SummaryEntry(kind: .listenedAyah, title: String(localized: "Last Listened Ayah"), icon: "headphones.circle",
                                        surah: pair.surah, ayah: pair.ayah))
        }
        if let pair = ayahOfTheDay {
            entries.append(SummaryEntry(kind: .ayahOfTheDay, title: String(localized: "Ayah of the Day"), icon: "sparkles",
                                        surah: pair.surah, ayah: pair.ayah))
        }
        return entries
    }

    /// The summary's doors in their order: History, Topics (Browse by Theme), the Planner, then the
    /// Qiraat Explorer while "Show Riwayah / Qiraah" is on. Each goes through the doors' one guard
    /// (`anyDoorOpen`).
    ///
    /// No Random Surah (Abu, 2026-11-29: "Remove random Surah in summary"). It stood here wherever
    /// the SURAHS header's shuffle was off screen (the Juz, Pages, Sajdah and Broken Letters sorts,
    /// Simple Mode), a fifth capsule on a line no phone holds five of: the line scrolled sideways
    /// then, with "Random Surah" cut off at the card's edge. A random surah is the SURAHS header's
    /// shuffle, a JUZ header's, and the play button's Play Random Surah.
    ///
    /// Abu, 2026-11-27: "Remove word of the day from Quran keep it in Islam" (its capsule here is gone;
    /// the Islam tab's TODAY section and the Today screen carry it) and "Call qiraat explorer button just
    /// qiraat and be at the end" (the screen it opens keeps its title).
    ///
    /// Stats leads (Abu, 2026-12-14: "diagrams galore for Quran", after "make it easy to view the new
    /// screen u made maybe also make it as a top button with about and whatnot" for the Adhan tab's Day
    /// and Night): Quran Stats, which until then sat at the foot of About the Quran.
    private func summaryDoorCapsules() -> [TabDoorCapsule] {
        var doors: [TabDoorCapsule] = []
        // Under Multicolor a color for each kind of door, the ones the Adhan tab's doors wear.
        func ink(_ ink: AdhanInk) -> Color { settings.adhanInk(ink) }
        #if os(iOS)
        doors.append(TabDoorCapsule(String(localized: "Stats"), systemImage: "chart.bar.xaxis", tint: ink(.stats)) { raiseSummaryDoor(.numbers) })
        #endif
        doors.append(TabDoorCapsule(String(localized: "History"), systemImage: "clock.arrow.circlepath", tint: ink(.night)) { raiseSummaryDoor(.history) })
        if ThematicTopicsStore.isBundled {
            // "Topics", the Hadith tab's word for its own door (Abu, 2026-11-24: "browse by theme can be
            // topics like for Hadith for consistency"); the screen it opens keeps its title.
            doors.append(TabDoorCapsule(String(localized: "Topics"), systemImage: "tag.fill", tint: ink(.place)) { raiseSummaryDoor(.themes) })
        }
        if settings.isHafsDisplay {
            // "Planner" on the capsule (Abu: "call Quran planner just planner"); the sheet keeps its title.
            doors.append(TabDoorCapsule(String(localized: "Planner"), systemImage: "calendar.badge.clock", tint: ink(.calendar)) {
                plannerRequest = true
            })
        }
        if settings.showQiraahDetails {
            doors.append(TabDoorCapsule(String(localized: "Qiraat"), systemImage: "arrow.left.and.right.text.vertical") {
                // The place the Explorer opens on starts building with the tap, under the push.
                QiraatExplorerView.prewarm()
                raiseSummaryDoor(.qiraat)
            })
        }
        return doors
    }

    /// "YOUR SUMMARY", then the fold arrow and, folded, the trash (`TabSectionHeader`, the Hadith tab's
    /// header since 2026-12-13). One heading for VoiceOver: the sparkle used to be announced as its own
    /// heading, "Sparkle". The Today pill beside the title went on 2026-12-22 for the More menu's Today.
    private var summaryHeader: some View {
        TabSectionHeader(.quranSummary)
    }

    /// The tab's ⋯ More menu (Docs/Product/Simple Mode Guide.md): how the tab is shown (the reading
    /// mode, the grid) and the tutorial. The sort is the row at the bottom alone, in both modes (Abu,
    /// 2026-12-13: "get rid of sort top left of Quran just keep it at the bottom and have simple mode
    /// always have it"), and since 2026-12-22 the pill beside SURAHS. The doors left it on 2026-11-24 for the capsules under
    /// the summary (`summaryDoorCapsules`; Abu: "so the top left ellipses has as little options as
    /// possible"). Today and Random Surah are here and nowhere else on the page. Items, not NavigationLinks: a link
    /// activates with every OTHER link in the same List row (Abu, 2026-09-19), so one `@State` + one
    /// destination on the List pushes the door; see `summaryDoorDestination`.
    @ViewBuilder
    var moreMenuItems: some View {
        TabMoreMenuItem(String(localized: "Today"), systemImage: NewerSymbol.named("sun.horizon.fill")) { openMenuDoor(.daily) }
        TabMoreMenuItem(String(localized: "Random Surah"), systemImage: "shuffle") {
            settings.hapticFeedback()
            if let surah = quranData.quran.randomElement() { push(surahID: surah.id, ayahID: nil) }
        }
        TutorialMenuItem(tab: .quran)

        Divider()

        MenuGridSwitch(showsGrid: settings.gridMode && !listForJump) {
            withAnimation {
                if listForJump { listForJump = false } else { settings.gridMode.toggle() }
            }
        }

        // The reader's own three (its book button), under a caption that says it is the surahs that change,
        // not this list (Abu, 2026-11-27: "read and show as list are confusing make it clear the list/page
        // one is the text and the mushaf").
        MenuChoiceRows(String(localized: "Read Surahs As", comment: "Caption over List, Pages and Printed PDF in the Quran tab's More menu"),
                       choices: tabReadingLayouts.map(\.choice), selection: ReadingLayout.current(settings),
                       choose: chooseReadingLayout)
    }

    /// The reader asks before it draws a riwayah's beta text; the tab does not ask, it leaves the choice to
    /// the reader and offers the print.
    private var tabReadingLayouts: [ReadingLayout] {
        ReadingLayout.offered(settings).filter { $0 != .pages || !settings.displayBetaTextConsentNeeded }
    }

    /// Between Pages and Printed PDF only the next surah's pages change. Between the list and either of them
    /// the tab asks first (`ReadingModeConfirmation`): the mushaf opens where it was left.
    private func chooseReadingLayout(_ layout: ReadingLayout) {
        if (layout == .list) != settings.quranPageMode {
            layout.setPageText(settings)
        } else {
            pendingReadingLayout = layout
            showReadingModeConfirm = true
        }
    }

    /// One of the summary doors, raised from the More menu: the tap's haptic, then the capsules' guard.
    private func openMenuDoor(_ door: SummaryDoor) {
        settings.hapticFeedback()
        raiseSummaryDoor(door)
    }

    /// One of the summary doors, and only if no other is in flight (a capsule gives its own haptic).
    private func raiseSummaryDoor(_ door: SummaryDoor) {
        #if os(iOS)
        // Beside the sidebar, one page simply takes another's place.
        if usesColumnNavigation {
            detailColumn.open { summaryDoorDestination(door) }
            return
        }
        #endif
        guard !anyDoorOpen, path.isEmpty else { return }
        openSummaryDoor = door
    }

    /// At most one summary door in flight at a time.
    ///
    /// The summary doors and the other pushes on this List are `navigationDestination(isPresented:)`s
    /// on one stack, which is the hazard `SettingsView.anyDoorOpen` already documents: tapping a second door
    /// before the first push has settled leaves two true at once and asks the stack to push two
    /// destinations in one frame, the presentation stack does not recover, the screen goes blank, and
    /// the next push can crash inside SwiftUI (Abu, 2026-10-05: "i go to settings and tap on a bunch
    /// and keep switching then it turns blank for some reason then it just crashes"). The second tap is
    /// dropped rather than queued, for the reason given there: the user is already travelling to the
    /// screen they asked for first. (A non-empty `path` is a tile's reader push still in flight: the
    /// root is only tappable at [].)
    private var anyDoorOpen: Bool {
        #if os(iOS)
        openSummaryDoor != nil || openResource != nil
        #else
        openSummaryDoor != nil
        #endif
    }

    #if os(iOS)
    /// A related resource's capsule, through the same guard as the summary doors.
    private func raiseResource(_ resource: TabResource) {
        if usesColumnNavigation {
            detailColumn.open { TabResourceScreen(resource: resource) }
            return
        }
        guard !anyDoorOpen, path.isEmpty else { return }
        openResource = resource
    }
    #endif

    /// The Today screen, built lazily like the other doors: the header pill's destination and the
    /// "-openDailyHub" hook's.
    private var dailyHubDestination: some View {
        LazyDestination {
            DailyHubView { surahID, ayahID in
                push(surahID: surahID, ayahID: ayahID)
            }
        }
    }
    #endif

    @ViewBuilder
    private func bookmarkSection(context: SearchDisplayContext) -> some View {
        if !settings.bookmarkedAyahs.isEmpty && !context.isSearching {
            // Memoized on the bookmark blob - this body re-runs on every player tick while a surah
            // plays, and it was re-sorting the whole list each time.
            let sortedBookmarks = settings.bookmarkedAyahsInMushafOrder
            Section(header: bookmarkHeader(count: sortedBookmarks.count)) {
                if settings.showBookmarks {
                    if usesGrid {
                        // List rows of at most `tileGridChunk` tiles, each a non-lazy grid: a lazy grid
                        // in a List row answered a different height on each self-sizing pass (the iPad
                        // sidebar trapped on this one when rotated, 2026-10-09), and one non-lazy row of
                        // every bookmark would build them all at once. The List still virtualizes rows.
                        let chunk = tileGridChunk(columns: quranGridColumns.count)
                        ForEach(Array(stride(from: 0, to: sortedBookmarks.count, by: chunk)), id: \.self) { start in
                            SummaryTileGrid(columns: quranGridColumns.count) {
                                ForEach(sortedBookmarks[start..<min(start + chunk, sortedBookmarks.count)], id: \.id) { bookmarkedAyah in
                                    bookmarkGridTile(bookmarkedAyah, context: context)
                                }
                            }
                            .tileGridChunkRow(start: start, count: sortedBookmarks.count, chunk: chunk)
                        }
                    } else {
                        ForEach(sortedBookmarks.paired { surahAndAyah($0.surah, $0.ayah) }, id: \.item.id) { pair in
                            bookmarkRow(pair.item, surah: pair.found.surah, ayah: pair.found.ayah, context: context)
                        }
                    }
                }
            }
        }
    }

    /// The SHARED pill header (the Hadith tab's exact control), so bookmarks read identically across
    /// the app, with the shuffle the hadith headers carry (open a random bookmarked ayah). The
    /// magnifier starts a search held to the bookmarks.
    private func bookmarkHeader(count: Int) -> some View {
        SectionPillHeader(
            title: String(localized: "BOOKMARKS"),
            count: count,
            icon: "bookmark.fill",
            accentTitle: true,
            isExpanded: $quranDisplay.showBookmarks,
            onShuffle: {
                if let random = settings.bookmarkedAyahs.randomElement() {
                    push(surahID: random.surah, ayahID: random.ayah)
                }
            },
            onSearch: { startCollectionSearch(.bookmarks) }
        )
    }

    /// The BOOKMARKS / FAVORITES header's magnifier: that collection's chip on, the field focused.
    private func startCollectionSearch(_ library: QuranSearchFilters.Library) {
        searchFilters.libraries = [library]
        searchFocusRequestID += 1
    }

    /// The bookmarks a search held to them lists: every one with nothing typed, else those whose
    /// note, surah name or reference matches what was typed.
    private var bookmarkSearchMatches: [BookmarkedAyah] {
        // The other filters hold here too: Bookmarks with Makki is the Makki bookmarks, and it listed and
        // counted every one (2026-12-26).
        let scope = searchScope
        let all = settings.bookmarkedAyahsInMushafOrder.filter { scope?.contains(surah: $0.surah, ayah: $0.ayah) ?? true }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return all }
        // A surah answers once, however many of its ayahs are saved: asked per bookmark, each folded the
        // query and up to three names again, twice a pass (2026-12-26).
        var named: [Int: Bool] = [:]
        return all.filter { bookmark in
            if let note = bookmark.note, note.localizedStandardContains(query) { return true }
            if "\(bookmark.surah):\(bookmark.ayah)" == query { return true }
            if let known = named[bookmark.surah] { return known }
            let answer = quranData.surah(bookmark.surah)?.isNamed(query) ?? false
            named[bookmark.surah] = answer
            return answer
        }
    }

    @ViewBuilder
    private func bookmarkSearchSection(context: SearchDisplayContext) -> some View {
        let matches = bookmarkSearchMatches
        let typed = !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        // Typed with no name or note match: the ayah lanes below carry the text matches alone.
        if !matches.isEmpty || !typed {
            Section(header: SectionPillHeader(
                title: typed ? String(localized: "BOOKMARKS BY NAME OR NOTE") : String(localized: "BOOKMARKS"),
                count: matches.count,
                icon: "bookmark.fill",
                accentTitle: true
            )) {
                if matches.isEmpty {
                    EmptyStateView(settings.bookmarkedAyahs.isEmpty
                                   ? String(localized: "No bookmarks yet. Hold an ayah and choose Bookmark to save it here.")
                                   : String(localized: "No ayahs match your search."), symbol: "bookmark")
                } else {
                    ForEach(matches.paired { surahAndAyah($0.surah, $0.ayah) }, id: \.item.id) { pair in
                        bookmarkRow(pair.item, surah: pair.found.surah, ayah: pair.found.ayah, context: context)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func bookmarkGridTile(_ bookmarkedAyah: BookmarkedAyah, context: SearchDisplayContext) -> some View {
        if let surah = quranData.surah(bookmarkedAyah.surah),
           let ayah = quranData.ayah(surah: bookmarkedAyah.surah, ayah: bookmarkedAyah.ayah) {
            #if os(iOS)
            let noteText = bookmarkedAyah.note?.trimmingCharacters(in: .whitespacesAndNewlines)
            let noteToShow = (noteText?.isEmpty == false) ? noteText : nil
            // The same per-ayah actions the bookmark LIST rows carry - Highlight included, so a saved
            // ayah can be colored from the grid too, not only from the row layout. `gridTileAction`
            // makes it a press-and-hold `GridTileMenu` rather than a `contextMenu`, which used to
            // lift every tile in the section at once as its preview.
            SurahAyahRow(surah: surah, ayah: ayah, note: noteToShow, grid: true)
                .equatable()
                // This ayah is where the detail column was opened. Applied after `.equatable()`, and
                // before the modifier that makes this the menu's label.
                .gridSelectionRing(context.columnDetailRoute == .ayahs(surahID: surah.id, ayah: ayah.id))
                .ayahContextMenuModifier(
                    surah: surah.id,
                    ayah: ayah.id,
                    favoriteSurahs: context.favoriteSurahs,
                    bookmarkedAyahs: context.bookmarkedAyahs,
                    searchText: $searchText,
                    scrollToSurahID: $scrollToSurahID,
                    gridTileAction: {
                        settings.hapticFeedback()
                        push(surahID: surah.id, ayahID: ayah.id)
                    }
                )
            #else
            Button {
                settings.hapticFeedback()
                push(surahID: surah.id, ayahID: ayah.id)
            } label: {
                WatchTile(title: surah.displayName, detail: "\(surah.id):\(ayah.id)",
                          tint: settings.bookmarkHighlight(surah: surah.id, ayah: ayah.id)?.color ?? settings.accentColor.color)
            }
            .buttonStyle(.plain)
            #endif
        }
    }

    @ViewBuilder
    private func bookmarkRow(_ bookmarkedAyah: BookmarkedAyah, surah: Surah, ayah: Ayah, context: SearchDisplayContext) -> some View {
        let noteText = bookmarkedAyah.note?.trimmingCharacters(in: .whitespacesAndNewlines)
        let noteToShow = (noteText?.isEmpty == false) ? noteText : nil

        quranNavigationLink(route: .ayahs(surahID: surah.id, ayah: ayah.id)) {
            SurahAyahRow(surah: surah, ayah: ayah, note: noteToShow)
                .equatable()
        }
        .tag(surah.id)
        .rightSwipeActions(
            surahID: surah.id,
            surahName: surah.nameTransliteration,
            ayahID: ayah.id,
            searchText: $searchText,
            scrollToSurahID: $scrollToSurahID
        )
        .leftSwipeActions(
            surah: surah.id,
            favoriteSurahs: context.favoriteSurahs,
            bookmarkedAyahs: context.bookmarkedAyahs,
            bookmarkedSurah: bookmarkedAyah.surah,
            bookmarkedAyah: bookmarkedAyah.ayah
        )
        .ayahContextMenuModifier(
            surah: surah.id,
            ayah: ayah.id,
            favoriteSurahs: context.favoriteSurahs,
            bookmarkedAyahs: context.bookmarkedAyahs,
            searchText: $searchText,
            scrollToSurahID: $scrollToSurahID
        )
    }

    @ViewBuilder
    private func favoriteSection(context: SearchDisplayContext) -> some View {
        if !settings.favoriteSurahs.isEmpty && !context.isSearching {
            let sortedFavorites = settings.favoriteSurahs.sorted()
            Section(header: favoriteHeader(count: sortedFavorites.count)) {
                if settings.showFavorites {
                    if usesGrid {
                        // Chunked non-lazy rows, as the bookmarks above (`tileGridChunk`).
                        let chunk = tileGridChunk(columns: quranGridColumns.count)
                        ForEach(Array(stride(from: 0, to: sortedFavorites.count, by: chunk)), id: \.self) { start in
                            SummaryTileGrid(columns: quranGridColumns.count) {
                                ForEach(sortedFavorites[start..<min(start + chunk, sortedFavorites.count)], id: \.self) { surahID in
                                    favoriteGridTile(surahID: surahID, context: context)
                                }
                            }
                            .tileGridChunkRow(start: start, count: sortedFavorites.count, chunk: chunk)
                        }
                    } else {
                        ForEach(sortedFavorites.compactMap { quranData.surah($0) }, id: \.id) { surah in
                            favoriteRow(surah: surah, context: context)
                        }
                    }
                }
            }
        }
    }

    /// The shared pill header, for favorites - with the shuffle: open a random favorite surah.
    private func favoriteHeader(count: Int) -> some View {
        SectionPillHeader(
            title: String(localized: "FAVORITES"),
            count: count,
            icon: "star.fill",
            accentTitle: true,
            isExpanded: $quranDisplay.showFavorites,
            onShuffle: {
                if let random = settings.favoriteSurahs.randomElement() {
                    push(surahID: random, ayahID: nil)
                }
            },
            onSearch: { startCollectionSearch(.favorites) }
        )
    }

    @ViewBuilder
    private func favoriteGridTile(surahID: Int, context: SearchDisplayContext) -> some View {
        if let surah = quranData.surah(surahID) {
            #if os(iOS)
            GridTileMenu {
                settings.hapticFeedback()
                push(surahID: surah.id, ayahID: nil)
            } menu: {
                #if os(iOS)
                SurahContextMenu(
                    surahID: surah.id,
                    surahName: surah.nameTransliteration,
                    favoriteSurahs: context.favoriteSurahs,
                    searchText: $searchText,
                    scrollToSurahID: $scrollToSurahID
                )
                #endif
            } label: {
                SurahRow(surah: surah, isFavorite: context.favoriteSurahs.contains(surah.id), grid: true)
                    .gridSelectionRing(context.columnDetailRoute?.surahID == surah.id)
            }
            // The single tappable corner star, matching the main surah grid (SurahRow no longer draws its
            // own inline star).
            .gridFavoriteStar(
                isFavorite: context.favoriteSurahs.contains(surah.id),
                accent: settings.accentColor.color,
                accessibilityName: surah.displayName,
                showsOutline: false
            ) {
                settings.toggleSurahFavoriteOrConfirm(surah: surah.id)
            }
            #else
            Button {
                settings.hapticFeedback()
                push(surahID: surah.id, ayahID: nil)
            } label: {
                WatchTile(title: surah.displayName, detail: "\(surah.id)", tint: settings.accentColor.color,
                          trailing: AppLanguage.isArabicScript ? nil : settings.cleanedQuranArabic(surah.nameArabic))
            }
            .buttonStyle(.plain)
            #endif
        }
    }

    @ViewBuilder
    private func favoriteRow(surah: Surah, context: SearchDisplayContext) -> some View {
        quranNavigationLink(route: .ayahs(surahID: surah.id, ayah: nil)) {
            SurahRow(surah: surah, isFavorite: context.favoriteSurahs.contains(surah.id)).equatable()
        }
        .rightSwipeActions(
            surahID: surah.id,
            surahName: surah.nameTransliteration,
            searchText: $searchText,
            scrollToSurahID: $scrollToSurahID
        )
        .leftSwipeActions(surah: surah.id, favoriteSurahs: context.favoriteSurahs)
        #if os(iOS)
        .contextMenu {
            SurahContextMenu(
                surahID: surah.id,
                surahName: surah.nameTransliteration,
                favoriteSurahs: context.favoriteSurahs,
                searchText: $searchText,
                scrollToSurahID: $scrollToSurahID
            )
        } /*preview: {
            SurahRow(surah: surah, isFavorite: context.favoriteSurahs.contains(surah.id), hideInfo: false)
        }*/
        #endif
    }

    private var usesDescendingQuranSort: Bool {
        settings.quranSortDirection == .descending
    }

    /// A search's lists run the way the Quran tab's Asc / Desc says (Abu, 2026-11-30: "Asc and desc
    /// should work for ayah search"): the surahs found, and the ayahs in their surah order from an-Nas
    /// back to al-Fatihah. Best Match keeps its ranking and only breaks ties this way.
    private var searchListsDescending: Bool { usesDescendingQuranSort }

    /// Cache slot for `orderedQuranSurahs`, keyed by everything the order depends on. The browse list's
    /// body re-runs on every player tick while a surah plays, and each pass was re-sorting all 114
    /// surahs and allocating a fresh array - for an order that only changes when the user picks a
    /// different sort.
    private static var orderedSurahsCache: (key: String, value: [Surah])?

    private func orderedQuranSurahs(showsRevelationOrder: Bool) -> [Surah] {
        // Khatm's Surah grouping is always natural surah order - it reuses the Asc/Desc slot for the
        // Surah/Juz toggle, so `quranSortDirection` (left over from another mode) must not reorder it.
        if settings.quranSortMode == .khatm {
            return quranData.quran
        }

        if settings.quranSortDirection == .surahOrder {
            return quranData.quran
        }

        // The surah count is in the key so the pre-load empty list can't be cached as the real answer.
        let cacheKey = [
            settings.quranSortMode.rawValue,
            settings.quranSortDirection.rawValue,
            showsRevelationOrder ? "1" : "0",
            String(quranData.quran.count)
        ].joined(separator: "|")

        if let cached = Self.orderedSurahsCache, cached.key == cacheKey {
            return cached.value
        }

        let surahs: [Surah]

        if showsRevelationOrder {
            surahs = quranData.quran.sorted {
                let left = $0.revelationOrder ?? Int.max
                let right = $1.revelationOrder ?? Int.max
                if left == right { return $0.id < $1.id }
                return left < right
            }
        } else if settings.quranSortMode == .ayahs {
            surahs = quranData.quran.sorted {
                if $0.numberOfAyahs == $1.numberOfAyahs { return $0.id < $1.id }
                return $0.numberOfAyahs < $1.numberOfAyahs
            }
        } else if settings.quranSortMode == .page {
            surahs = quranData.quran.sorted {
                let l = $0.pageLengthTwelfths
                let r = $1.pageLengthTwelfths
                if l == r { return $0.id < $1.id }
                return l < r
            }
        } else if settings.quranSortMode == .words {
            surahs = quranData.quran.sorted {
                if $0.wordCount == $1.wordCount { return $0.id < $1.id }
                return $0.wordCount < $1.wordCount
            }
        } else if settings.quranSortMode == .letters {
            surahs = quranData.quran.sorted {
                if $0.letterCount == $1.letterCount { return $0.id < $1.id }
                return $0.letterCount < $1.letterCount
            }
        } else {
            surahs = quranData.quran
        }

        let ordered = usesDescendingQuranSort ? Array(surahs.reversed()) : surahs
        Self.orderedSurahsCache = (cacheKey, ordered)
        return ordered
    }

    private func orderedSearchSurahs(_ surahs: [Surah]) -> [Surah] {
        searchListsDescending ? Array(surahs.reversed()) : surahs
    }

    /// True once any ayah lane (exact scan, Best Match, AI) has rows for the current search.
    private var ayahsAnswered: Bool {
        #if os(iOS)
        if !aiHits.isEmpty { return true }
        #endif
        return !verseHits.isEmpty || !(rankedOutcome?.isEmpty ?? true)
    }

    @ViewBuilder
    private func surahContentSections(context: SearchDisplayContext) -> some View {
        // Full browse list only when browsing. Never stack it under explicit page/juz queries.
        if quranData.quran.isEmpty {
            Section {
                LoadingStateView("Loading…", symbol: "book")
            }
        } else if context.explicitPageOrJuzMode && context.isSearching && !isPicker {
            EmptyView()
        } else if context.isSearching {
            // An empty surah card over a list of ayahs that DID answer is noise ("رب" under Whole Word names
            // no surah and fills the page with ayahs). It stays when nothing else answered, where it is
            // the only thing saying the search came up empty.
            // The same for the Bookmarks chip: bookmarks that answered make an empty surah card noise.
            //
            // Choose Surah searches SURAHS ONLY (Abu, 2026-10-20: "make it where you can only search for
            // surah not ayahs"): the surah card is the whole answer there, whatever the tab's lanes are
            // set to, and nothing else is on the page to make an empty card noise.
            // With nothing typed the bookmarks are the whole page, and say so themselves when there are none.
            let bookmarksAnswered = searchFilters.libraries.contains(.bookmarks)
                && (searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !bookmarkSearchMatches.isEmpty)
            // Nor before the ayahs have had their say: the card came up and went away again on the way in.
            let awaitsAyahs = context.filteredSurahs.isEmpty && !ayahSearchReturned && asksForAyahs(compiledSearch)
            if isPicker
                || (settings.searchForSurahs && searchFilters.shows(.surahs)
                    && !(context.filteredSurahs.isEmpty && (ayahsAnswered || awaitsAyahs || bookmarksAnswered || context.isExactAyahReference))) {
                boxed(surahSearchSection(context: context))
            }
        } else {
            if sortsInHeader, sortHasNoHeader {
                Section(header: SurahsHeader(sortControl: sortHeaderControl)) { }
                    .padding(.bottom, -12)
            }
            // Every branch boxed for the same stack-size reason as `content` - see `boxed`.
            switch settings.quranSortMode {
            case .surah:
                boxed(surahBrowseSection(context: context, showsRevelationOrder: false))
            case .ayahs:
                boxed(surahBrowseSection(context: context, showsRevelationOrder: false))
            case .juz:
                boxed(juzSections(context: context))
            case .simpleJuz:
                boxed(openingJuzSections(context: context))
            case .page:
                boxed(surahBrowseSection(context: context, showsRevelationOrder: false))
            case .revelation:
                boxed(surahBrowseSection(context: context, showsRevelationOrder: true))
            case .khatm:
                boxed(khatmProgressSection())
                boxed(khatmExtraDetailsSection())
                if settings.khatmGroupByJuz {
                    boxed(openingJuzSections(context: context))
                } else {
                    boxed(surahBrowseSection(context: context, showsRevelationOrder: false))
                }
            case .pages:
                boxed(pagesBrowseSection(context: context))
            case .sajdah:
                boxed(sajdahBrowseSection(context: context))
            case .muqattaat:
                boxed(muqattaatBrowseSection(context: context))
            case .words, .letters:
                boxed(surahBrowseSection(context: context, showsRevelationOrder: false))
            }
        }
    }

    @ViewBuilder
    private func pagesBrowseSection(context: SearchDisplayContext) -> some View {
        let all = quranData.pageAyahResults()
        let rows = usesDescendingQuranSort ? Array(all.reversed()) : all
        if !rows.isEmpty {
            Section(header: pagesHeader(count: rows.count)) {
                specialAyahCollection(rows.map { (surah: $0.surah, ayah: $0.ayah) }, context: context,
                                      rowPrefix: Self.pagesRowPrefix)
            }
        }
    }

    private func pagesHeader(count: Int) -> some View {
        HStack {
            SectionIconHeader(String(localized: "QURAN PAGES"), icon: "doc.on.doc.fill")

            Spacer()

            #if os(watchOS)
            CountPill(count: count)
            #else
            Text("\(count)")
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(settings.accentColor.color)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .contentSurface()
                .padding(.vertical, -16)
            #endif
        }
    }

    @ViewBuilder
    private func sajdahBrowseSection(context: SearchDisplayContext) -> some View {
        let rows = usesDescendingQuranSort ? Array(sajdahAyahs.reversed()) : sajdahAyahs
        if !rows.isEmpty {
            Section(header: sajdahHeader(count: rows.count)) {
                specialAyahCollection(rows, context: context, rowPrefix: "special_")
            }
        }
    }

    private func sajdahHeader(count: Int) -> some View {
        HStack {
            SectionIconHeader(String(localized: "SAJDAH AYAHS"), icon: "figure.mind.and.body")

            Spacer()

            #if os(watchOS)
            CountPill(count: count)
            #else
            HStack(spacing: 4) {
                Text(verbatim: "\(count)".localizedDigits)
                Text(verbatim: "۩").arabicName(.caption, face: .quran)
            }
                .lineLimit(1)
                .fixedSize()
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(settings.accentColor.color)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .contentSurface()
                .padding(.vertical, -16)
            #endif
        }
    }

    @ViewBuilder
    private func muqattaatBrowseSection(context: SearchDisplayContext) -> some View {
        let rows = usesDescendingQuranSort ? Array(muqattaatAyahs.reversed()) : muqattaatAyahs
        if !rows.isEmpty {
            Section(header: muqattaatHeader(count: rows.count)) {
                specialAyahCollection(rows, context: context, rowPrefix: "special_")
            }
        }
    }

    /// Renders an ayah list (pages / sajdah / muqatta'at) as a 2-column grid or a list, matching the
    /// Bookmarked Ayahs section so grid mode is supported everywhere ayahs are listed. Each List row
    /// is `rowPrefix` + the index of its first ayah, which the juz rail scrolls to in the Pages sort.
    @ViewBuilder
    private func specialAyahCollection(_ rows: [(surah: Surah, ayah: Ayah)], context: SearchDisplayContext,
                                       rowPrefix: String) -> some View {
        #if os(iOS)
        if usesGrid {
            // Chunked non-lazy rows (`tileGridChunk`): a lazy grid in a List row can answer a different
            // height on each self-sizing pass, which iOS 26 traps on.
            let chunk = tileGridChunk(columns: quranGridColumns.count)
            ForEach(Array(stride(from: 0, to: rows.count, by: chunk)), id: \.self) { start in
                SummaryTileGrid(columns: quranGridColumns.count) {
                    ForEach(start..<min(start + chunk, rows.count), id: \.self) { index in
                        specialAyahGridTile(item: rows[index], context: context)
                            .floatingJuzMark(Self.juzMark(for: rows[index]))
                    }
                }
                .tileGridChunkRow(start: start, count: rows.count, chunk: chunk)
                .id("\(rowPrefix)\(start)")
            }
        } else {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, item in
                specialAyahRow(item: item, context: context)
                    .floatingJuzMark(Self.juzMark(for: item))
                    .id("\(rowPrefix)\(index)")
            }
        }
        #else
        ForEach(Array(rows.enumerated()), id: \.offset) { _, item in
            specialAyahRow(item: item, context: context)
        }
        #endif
    }

    /// A pages / sajdah / muqatta'at tile. It carried NO menu at all before 2026-09-19 - the row form
    /// has the full per-ayah menu, and the grid had nothing; `gridTileAction` gives the tile the same
    /// list as a press-and-hold.
    private func specialAyahGridTile(item: (surah: Surah, ayah: Ayah), context: SearchDisplayContext) -> some View {
        SurahAyahRow(surah: item.surah, ayah: item.ayah, grid: true)
            .equatable()
            .gridSelectionRing(context.columnDetailRoute == .ayahs(surahID: item.surah.id, ayah: item.ayah.id))
            .ayahContextMenuModifier(
                surah: item.surah.id,
                ayah: item.ayah.id,
                favoriteSurahs: context.favoriteSurahs,
                bookmarkedAyahs: context.bookmarkedAyahs,
                searchText: $searchText,
                scrollToSurahID: $scrollToSurahID,
                gridTileAction: {
                    settings.hapticFeedback()
                    push(surahID: item.surah.id, ayahID: item.ayah.id)
                }
            )
    }

    private func specialAyahRow(item: (surah: Surah, ayah: Ayah), context: SearchDisplayContext) -> some View {
        AyahSearchResultRow(
            surah: item.surah,
            ayah: item.ayah,
            favoriteSurahs: context.favoriteSurahs,
            bookmarkedAyahs: context.bookmarkedAyahs,
            searchText: $searchText,
            scrollToSurahID: $scrollToSurahID,
            compactArabic: true,
            onSelectAyah: columnAyahSelectionHandler
        )
        // 604 rows in the Pages sort: without this the row has no `==` to consult and every Settings
        // publish re-diffed all of them (Abu, 2026-10-08).
        .equatable()
    }

    private func muqattaatHeader(count: Int) -> some View {
        HStack {
            SectionIconHeader(String(localized: "MUQATTA'AT AYAHS"), icon: "character.book.closed.fill.ar")

            Spacer()

            #if os(watchOS)
            CountPill(count: count)
            #else
            HStack(spacing: 4) {
                Text(verbatim: "\(count)".localizedDigits)
                // The rows are ayahs (30: ash-Shura gives two); it read "30 letters", and the letters are 14.
                Text(verbatim: "ءَايَة").arabicName(.caption, face: .quran)
            }
                .lineLimit(1)
                .fixedSize()
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(settings.accentColor.color)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .contentSurface()
                .padding(.vertical, -16)
            #endif
        }
    }

    private var khatmTotalAyahs: Int {
        quranData.quran.reduce(0) { $0 + $1.numberOfAyahs }
    }

    private var khatmCompletedAyahs: Int {
        settings.khatmTotalCompleted(in: quranData.quran)
    }

    private var khatmPercent: Int {
        guard khatmTotalAyahs > 0 else { return 0 }
        return QuranData.wholePercent(khatmCompletedAyahs, of: khatmTotalAyahs)
    }

    @ViewBuilder
    private func khatmProgressSection() -> some View {
        Section {
            Text("Khatm mode tracks your progress through a complete reading of the Quran. As you read, ayahs are marked as completed so you can see how much of the Quran you have finished by ayah, page, and juz.")
                .font(.caption)
                .foregroundColor(.secondary)

            if !settings.isHafsDisplay {
                // Khatm progress is Hafs-only (marking/completion are guarded by `isHafsDisplay`), so the
                // stats below sit at 0 on any other riwayah. Say why rather than leave it unexplained.
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: "info.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(settings.accentColor.color)

                    Text("Khatm progress is only tracked on Hafs an Asim. Switch back to the default riwayah in Quran settings to track your reading.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 2)
            }

            SettingsToggle(String(localized: "Automatically Mark Ayahs"),
                           caption: String(localized: "When on, ayahs are marked as completed as soon as they appear while you read. Turn this off to mark ayahs only when you tap them."),
                           isOn: $quranDisplay.automaticKhatmCompletion)

            VStack {
                HStack(alignment: .firstTextBaseline) {
                    Text("\(khatmPercent)% completed")
                        .font(.headline)
                        .foregroundStyle(settings.accentColor.color)

                    Spacer()

                    Text("\(khatmCompletedAyahs)/\(khatmTotalAyahs) ayahs")
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                ProgressView(value: Double(khatmCompletedAyahs), total: Double(max(khatmTotalAyahs, 1)))
                    .tint(settings.accentColor.color)
            }

            // Juz / Pages / Ayahs metrics using cached stats
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    let totalJuz = quranData.juzSections.count
                    let completedJuz = khatmJuzStats.values.reduce(0) { $0 + ($1.completed == $1.total ? 1 : 0) }
                    let juzPercent = QuranData.wholePercent(completedJuz, of: totalJuz)

                    // The actual mushaf page range: the last surah's end page IS the max page in
                    // mushaf order (canonical 604 fallback) - O(1), where this used to flatMap all
                    // 6,236 ayahs on every render of the khatm section.
                    let totalPages = totalMushafPages
                    let completedPages = khatmPageStats.keys.filter { page in
                        if let stats = khatmPageStats[page] { return stats.completed == stats.total }
                        return false
                    }.count
                    let pagePercent = QuranData.wholePercent(completedPages, of: totalPages)

                    Text("Juz: \(completedJuz)/\(totalJuz) (\(juzPercent)%)")
                        .font(.subheadline.monospacedDigit())
                    Text("Pages: \(completedPages)/\(totalPages) (\(pagePercent)%)")
                        .font(.subheadline.monospacedDigit())
                }

                Spacer()

                Button("Extra") {
                    settings.hapticFeedback()
                    withAnimation {
                        showKhatmExtraDetails.toggle()
                    }
                    if showKhatmExtraDetails && khatmExtraTotals == nil {
                        loadKhatmExtraTotalsIfNeeded()
                    }
                }
                .font(.subheadline)

                if khatmEditMode {
                    Divider()

                    Button(role: .destructive) {
                        settings.hapticFeedback()
                        confirmingKhatmReset = true
                    } label: {
                        Label("Reset Khatm Progress", systemImage: "arrow.counterclockwise")
                    }
                    // One tap erased the whole khatm, with no question (until 2026-12-16).
                    .holdToConfirm(String(localized: "Reset Khatm Progress?"), isPresented: $confirmingKhatmReset,
                                   action: String(localized: "Reset Progress"), systemImage: "arrow.counterclockwise",
                                   message: String(localized: "Every ayah you marked as read goes back to unread. This cannot be undone.")) {
                        withAnimation {
                            settings.resetAllKhatmProgress()
                            // Extra counted the old progress once and kept it, so it has to go back to
                            // nothing read along with everything else.
                            if let totals = khatmExtraTotals {
                                khatmExtraTotals = (0, 0, totals.totalWords, totals.totalLetters)
                            }
                        }
                    }
                }
            }
            // Two buttons in one List row: with the default style a tap on either ran both, so Extra,
            // tapped while editing, reset the khatm as well (until 2026-12-16).
            .buttonStyle(.borderless)
        } header: {
            SectionIconHeader(String(localized: "KHATM PROGRESS"), icon: "flag.checkered", accentTitle: true)
        }
        .onChange(of: settings.automaticKhatmCompletion) { _ in
            settings.hapticFeedback()
        }
        .onReceive(settings.objectWillChange) { _ in
            computeKhatmStatsIfNeeded(force: false)
        }
        .onAppear {
            computeKhatmStatsIfNeeded(force: false)
        }
    }

    @ViewBuilder
    private func khatmExtraDetailsSection() -> some View {
        if showKhatmExtraDetails {
            let totals = khatmExtraTotals
            let isLoading = khatmExtraLoading

            Section {
                VStack {
                    if isLoading {
                        LoadingStateView("Calculating…", symbol: "flag.checkered")
                    } else if let totals {
                        HStack {
                            Text("Words: \(totals.words)/\(totals.totalWords)")

                            Spacer()

                            Text(Int((Double(totals.words)/Double(max(totals.totalWords,1))*100)).formatted(.percent))
                                .monospacedDigit()
                        }

                        HStack {
                            Text("Letters: \(totals.letters)/\(totals.totalLetters)")

                            Spacer()

                            Text(Int((Double(totals.letters)/Double(max(totals.totalLetters,1))*100)).formatted(.percent))
                                .monospacedDigit()
                        }
                    } else {
                        EmptyStateView("No data", symbol: "flag.checkered")
                    }
                }
                .font(.caption)
            }
        }
    }

    /// `again`: the khatm moved since they were counted. The old numbers stay up until the new ones land.
    private func loadKhatmExtraTotalsIfNeeded(again: Bool = false) {
        guard again || khatmExtraTotals == nil, !khatmExtraLoading else { return }
        khatmExtraLoading = khatmExtraTotals == nil
        let counted = settings.khatmTotalCompleted(in: quranData.quran)

        // Capture snapshot and completed set on main actor to avoid threading issues.
        let quranSnapshot = quranData.quran
        var completedSet = Set<String>()
        for surah in quranSnapshot {
            for ayah in surah.ayahs {
                if settings.isKhatmAyahComplete(surah: surah.id, ayah: ayah.id) {
                    completedSet.insert("\(surah.id)-\(ayah.id)")
                }
            }
        }

        Task.detached(priority: .utility) { [quranSnapshot, completedSet] in
            var wordsCompleted = 0
            var lettersCompleted = 0
            var totalWords = 0
            var totalLetters = 0

            for surah in quranSnapshot {
                for ayah in surah.ayahs {
                    // The app's one count of each (`Ayah.counts`), as a surah's facts and Quran Stats print them.
                    let wordCount = ayah.wordCount
                    let letterCount = ayah.letterCount

                    totalWords += wordCount
                    totalLetters += letterCount

                    if completedSet.contains("\(surah.id)-\(ayah.id)") {
                        wordsCompleted += wordCount
                        lettersCompleted += letterCount
                    }
                }
            }

            let totals = (wordsCompleted: wordsCompleted, lettersCompleted: lettersCompleted, totalWords: totalWords, totalLetters: totalLetters)
            await MainActor.run {
                khatmExtraTotals = (totals.wordsCompleted, totals.lettersCompleted, totals.totalWords, totals.totalLetters)
                khatmExtraLoading = false
                // Read on while this was counted: count again.
                if counted != khatmLastTotalSignature, showKhatmExtraDetails { loadKhatmExtraTotalsIfNeeded(again: true) }
            }
        }
    }

    private func computeKhatmStatsIfNeeded(force: Bool = false) {
        let totalCompleted = settings.khatmTotalCompleted(in: quranData.quran)
        guard force || totalCompleted != khatmLastTotalSignature else { return }
        khatmLastTotalSignature = totalCompleted

        var pageMap: [Int: (completed: Int, total: Int)] = [:]
        var juzMap: [Int: (completed: Int, total: Int)] = [:]

        for surah in quranData.quran {
            for ayah in surah.ayahs {
                guard let page = ayah.page else { continue }
                let juz = ayah.juz ?? -1

                pageMap[page, default: (0,0)].total += 1
                juzMap[juz, default: (0,0)].total += 1

                if settings.isKhatmAyahComplete(surah: surah.id, ayah: ayah.id) {
                    pageMap[page, default: (0,0)].completed += 1
                    juzMap[juz, default: (0,0)].completed += 1
                }
            }
        }

        khatmPageStats = pageMap
        khatmJuzStats = juzMap

        // Extra was counted once and kept: its words and letters stood still while everything beside them moved.
        if khatmExtraTotals != nil {
            if showKhatmExtraDetails { loadKhatmExtraTotalsIfNeeded(again: true) } else { khatmExtraTotals = nil }
        }
    }


    @ViewBuilder
    private func surahBrowseSection(context: SearchDisplayContext, showsRevelationOrder: Bool) -> some View {
        let browsedSurahs = orderedQuranSurahs(showsRevelationOrder: showsRevelationOrder)

        #if os(iOS)
        Section(header: surahBrowseHeader(showsRevelationOrder: showsRevelationOrder)) { }
            .padding(.bottom, -12)

        if usesGrid {
            Section {
                surahGrid(browsedSurahs, context: context)
            }
        } else {
            ForEach(browsedSurahs, id: \.id) { surah in
                Section {
                    surahRow(surah: surah, context: context, showsRevelationOrder: showsRevelationOrder)
                        .floatingJuzMark(Self.juzMark(for: surah))
                }
            }
        }
        #else
        // watchOS: keep the rows inside the header's own section. An empty `Section(header:) {}` followed
        // by loose rows (the iOS pattern) leaves a large blank gap under the "SURAHS" title on watchOS.
        Section(header: surahBrowseHeader(showsRevelationOrder: showsRevelationOrder)) {
            ForEach(browsedSurahs, id: \.id) { surah in
                surahRow(surah: surah, context: context, showsRevelationOrder: showsRevelationOrder)
            }
        }
        #endif
    }

    #if os(iOS)
    private var surahGridColumns: [GridItem] { quranGridColumns }


    /// `chunkPrefix` names the grid's rows for the juz rail (`surahGridChunkID`): the browse grid and
    /// the surah search results take the default (they are never on screen together), each juz of
    /// Khatm's juz grouping its own.
    @ViewBuilder
    private func surahGrid(_ surahs: [Surah], context: SearchDisplayContext,
                           chunkPrefix: String = QuranView.browseGridPrefix) -> some View {
        // Chunked non-lazy rows (`tileGridChunk`): a lazy grid in a List row can answer a different
        // height on each self-sizing pass, which iOS 26 traps on (landscape and the iPad sidebar).
        let chunk = tileGridChunk(columns: surahGridColumns.count)
        ForEach(Array(stride(from: 0, to: surahs.count, by: chunk)), id: \.self) { start in
            SummaryTileGrid(columns: surahGridColumns.count) {
                ForEach(surahs[start..<min(start + chunk, surahs.count)], id: \.id) { surah in
                    surahGridTile(surah: surah, context: context)
                        .floatingJuzMark(Self.juzMark(for: surah))
                }
            }
            .tileGridChunkRow(start: start, count: surahs.count, chunk: chunk)
            .id(Self.surahGridChunkID(prefix: chunkPrefix, start: start))
        }
    }

    private func surahGridTile(surah: Surah, context: SearchDisplayContext) -> some View {
        GridTileMenu {
            settings.hapticFeedback()
            push(surahID: surah.id, ayahID: nil)
        } menu: {
            #if os(iOS)
            SurahContextMenu(
                surahID: surah.id,
                surahName: surah.nameTransliteration,
                favoriteSurahs: context.favoriteSurahs,
                searchText: $searchText,
                scrollToSurahID: $scrollToSurahID
            )
            #endif
        } label: {
            SurahRow(
                surah: surah,
                isFavorite: context.favoriteSurahs.contains(surah.id),
                khatmCompletedAyahs: settings.quranSortMode == .khatm ? settings.khatmCompletedCount(for: surah) : nil,
                khatmTotalAyahs: settings.quranSortMode == .khatm ? surah.numberOfAyahs : nil,
                searchQuery: searchText,
                grid: true
            )
            // The surah filling the iPad/Mac detail column. Outside the Equatable SurahRow, so the ring
            // moves with the selection whatever the row's `==` says.
            .gridSelectionRing(context.columnDetailRoute?.surahID == surah.id)
        }
        // The same corner star every grid tile carries, OUTSIDE the menu so its tap target does not
        // fight the long press (see `GridTileMenu`).
        .gridFavoriteStar(
            isFavorite: context.favoriteSurahs.contains(surah.id),
            accent: settings.accentColor.color,
            accessibilityName: surah.displayName,
            showsOutline: false
        ) {
            settings.toggleSurahFavoriteOrConfirm(surah: surah.id)
        }
        .id("surah_\(surah.id)")
        .onAppear {
            if surah.id == scrollToSurahID {
                scrollToSurahID = -1
            }
        }
    }
    #endif

    @ViewBuilder
    private func surahBrowseHeader(showsRevelationOrder: Bool) -> some View {
        if showsRevelationOrder {
            SurahsHeader(text: String(localized: "REVELATION ORDER"), icon: "list.number", sortControl: sortHeaderControl)
        } else {
            SurahsHeader(sortControl: settings.quranSortMode == .khatm ? nil : sortHeaderControl)
        }
    }

    @ViewBuilder
    private func surahSearchSection(context: SearchDisplayContext) -> some View {
        // The surah NAMED for the query leads: "ya" used to list nine surahs before Ya-Sin, in mushaf
        // order, because their names contain it. Ties (and a query that names nothing: a number, a
        // page, Makki) keep the order the sort setting gives.
        let filteredSurahs = SearchRank.sorted(orderedSearchSurahs(context.filteredSurahs), by: compiledSearch.navigation) {
            [$0.nameTransliteration, $0.nameEnglish, $0.nameArabic]
        }

        Group {
            Section(header: surahSectionHeader(context: context)) { }
                .padding(.bottom, -12)

            // Surah-NAME results honor grid mode, the same as browsing. Ayah-TEXT results (searchResultSections)
            // always stay a list - grid tiles can't show the matched ayah text.
            #if os(iOS)
            if usesGrid {
                if !filteredSurahs.isEmpty {
                    Section {
                        surahGrid(filteredSurahs, context: context)
                    }
                }
            } else {
                surahSearchListRows(filteredSurahs, context: context)
            }
            #else
            surahSearchListRows(filteredSurahs, context: context)
            #endif

            // A bare "0" pill reads as broken; say it outright.
            if filteredSurahs.isEmpty, context.isSearching {
                Section {
                    EmptyStateView("No surahs match your search.", symbol: "magnifyingglass")
                }
            }
        }
    }

    @ViewBuilder
    private func surahSearchListRows(_ filteredSurahs: [Surah], context: SearchDisplayContext) -> some View {
        ForEach(filteredSurahs, id: \.id) { surah in
            Section {
                quranNavigationLink(route: .ayahs(surahID: surah.id, ayah: nil)) {
                    surahSearchRow(surah: surah, context: context)
                }
                .id("surah_\(surah.id)")
                .onAppear {
                    if surah.id == scrollToSurahID {
                        scrollToSurahID = -1
                    }
                }
                .rightSwipeActions(
                    surahID: surah.id,
                    surahName: surah.nameTransliteration,
                    searchText: $searchText,
                    scrollToSurahID: $scrollToSurahID
                )
                .leftSwipeActions(surah: surah.id, favoriteSurahs: context.favoriteSurahs, scrollDown: {
                    // As the menu's Scroll To Surah: no slide, the whole list has yet to come back.
                    searchText = ""
                    scrollToSurahID = surah.id
                    endEditing()
                })
                #if os(iOS)
                .contextMenu {
                    SurahContextMenu(
                        surahID: surah.id,
                        surahName: surah.nameTransliteration,
                        favoriteSurahs: context.favoriteSurahs,
                        searchText: $searchText,
                        scrollToSurahID: $scrollToSurahID
                    )
                }
                #endif
                // No `.animation(value: searchText)` here: it opened an animation transaction on every
                // visible result row on every KEYSTROKE. Row insertion/reordering already animates where
                // the results are APPLIED (handleAyahSearchChange wraps its updates in withAnimation);
                // the row's own content has nothing to animate while typing.
            }
        }
    }

    @ViewBuilder
    private func surahSearchRow(surah: Surah, context: SearchDisplayContext) -> some View {
        if settings.quranSortMode == .revelation {
            HStack(spacing: 10) {
                revelationOrderBadge(surah.revelationOrder ?? 0)

                SurahRow(surah: surah, isFavorite: context.favoriteSurahs.contains(surah.id), searchQuery: searchText).equatable()
            }
        } else {
            SurahRow(surah: surah, isFavorite: context.favoriteSurahs.contains(surah.id), searchQuery: searchText).equatable()
        }
    }

    private var revelationBadgeWidth: CGFloat {
        BadgeWidthCache.width(template: "#114", style: .caption1)
    }

    private func revelationOrderBadge(_ order: Int) -> some View {
        Text("#\(order)")
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(settings.accentColor.color)
            .frame(width: revelationBadgeWidth, alignment: .center)
            .accessibilityLabel("Revelation order \(order)")
    }

    @ViewBuilder
    private func surahSectionHeader(context: SearchDisplayContext) -> some View {
        if context.isSearching {
            SectionPillHeader(title: String(localized: "MATCHING SURAHS"), count: context.filteredSurahs.count, icon: "magnifyingglass",
                              countText: SearchResultCount.text(context.filteredSurahs.count, .surah))
        } else {
            SurahsHeader()
        }
    }

    /// The Juz sort's sections. Descending must reverse both the juz order *and* the surah rows within each
    /// juz, so the list reads as a true reverse of ascending (e.g. juz 30 first, and inside it An-Nas before
    /// An-Naba').
    private var orderedJuzSections: [QuranData.JuzSectionData] {
        guard usesDescendingQuranSort else { return quranData.juzSections }
        return quranData.juzSections.reversed().map { section in
            QuranData.JuzSectionData(
                juz: section.juz,
                surahIDs: Array(section.surahIDs.reversed()),
                rows: Array(section.rows.reversed())
            )
        }
    }

    @ViewBuilder
    private func juzSections(context: SearchDisplayContext) -> some View {
        ForEach(orderedJuzSections) { sectionData in
            let juz = sectionData.juz
            Section(header: juzSectionHeader(juz)) {
                #if os(iOS)
                if usesGrid {
                    let openRowID = openJuzRowID(in: sectionData, context: context)
                    // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different
                    // height on each self-sizing pass, which iOS 26 traps on (the system section index
                    // juz sort wore until 2026-10-27 narrowed every row). A juz holds 37 tiles at most
                    // (juz 30).
                    // Chunked like every long grid (`tileGridChunk`): juz 30 holds 37 tiles. The jump
                    // anchor rides the first chunk.
                    let rows = sectionData.rows
                    let chunk = tileGridChunk(columns: surahGridColumns.count)
                    ForEach(Array(stride(from: 0, to: rows.count, by: chunk)), id: \.self) { start in
                        SummaryTileGrid(columns: surahGridColumns.count) {
                            ForEach(rows[start..<min(start + chunk, rows.count)]) { row in
                                juzGridTile(row: row, isOpen: row.id == openRowID, context: context)
                                    .floatingJuzMark(juzMark(juz: juz.id, surahID: row.surahID))
                            }
                        }
                        .tileGridChunkRow(start: start, count: rows.count, chunk: chunk)
                        .id(Self.juzGridChunkID(juz.id, start: start))
                    }
                } else {
                    // No `.id` of their own: scrollTo finds a row through its ForEach's ids, and one put on
                    // a row whose ForEach is already keyed by a String is passed over. The juz rail's
                    // anchor sat here, and the rail did nothing in this list (2026-12-16).
                    ForEach(sectionData.rows.paired { quranData.surah($0.surahID) }, id: \.item.id) { pair in
                        preprocessedJuzRow(row: pair.item, surah: pair.found, context: context)
                            .floatingJuzMark(FloatingJuzMark(juz: juz.id, surahName: pair.found.displayName))
                    }
                }
                #else
                ForEach(sectionData.rows.paired { quranData.surah($0.surahID) }, id: \.item.id) { pair in
                    preprocessedJuzRow(row: pair.item, surah: pair.found, context: context)
                }
                #endif
            }
            .sectionIndexLabelWhenAvailable("\(juz.id)")
        }
    }

    /// The scroll id the juz rail lands on in juz sort as a grid: the juz's first row of tiles (as a list it
    /// is the first row's own id). A row, not the section header: a List reaches a far ROW reliably, while a header
    /// id landed juz 28 to 30 under the toolbar or in the middle of the juz (measured on the 17 Pro).
    static func juzRowAnchor(_ juz: Int) -> String { "juzrow_\(juz)" }
    /// Juz sort's rows of tiles: the anchor on a juz's first.
    static func juzGridChunkID(_ juz: Int, start: Int) -> String {
        start == 0 ? juzRowAnchor(juz) : "\(juzRowAnchor(juz))_\(start)"
    }

    /// A "JUZ n" header, carrying on iOS the probe that hands the rail the List's collection view
    /// (`ListScrollHolder.revealSectionHeader`). Every header carries one, so whichever is on screen
    /// first finds the list.
    @ViewBuilder
    private func juzSectionHeader(_ juz: Juz) -> some View {
        #if os(iOS)
        JuzHeader(juz: juz)
            .background(ListScrollProbe(holder: juzListScroll))
        #else
        JuzHeader(juz: juz)
        #endif
    }

    // MARK: - Juz rail

    /// The row ids the juz rail scrolls to outside juz sort (`juzRailLanding`).
    static let browseGridPrefix = "surahchunk_"
    static let pagesRowPrefix = "pagesrow_"
    static func openingJuzGridPrefix(_ juz: Int) -> String { "openingjuz\(juz)_" }
    static func surahGridChunkID(prefix: String, start: Int) -> String { "\(prefix)\(start)" }

    /// The two Juz sorts, whose list is juz by juz: the watch shows its system index on them, and
    /// Simple Mode keeps the juz rail for them alone.
    private var isJuzSort: Bool {
        settings.quranSortMode == .juz || settings.quranSortMode == .simpleJuz
    }

    /// Whether the list reads juz 30 first. Khatm keeps mushaf order whatever the direction slot says.
    private var juzListDescending: Bool {
        settings.quranSortMode != .khatm && usesDescendingQuranSort
    }

    /// The juz a surah opens in, the one Simple Juz and Khatm's Juz grouping list it under.
    private static func openingJuz(of surah: Surah) -> Int? {
        surah.firstJuz ?? surah.ayahs.first?.juz
    }

    #if os(iOS)
    /// The 1 to 30 down the right edge (Abu, 2026-10-27: "Remove the 1-30 buttons for juz and lowkey
    /// should we have the 1-30 thing on the right side number stuff always there even when not
    /// sorting by juz? Might have to hide it for certain things though like revelation order"). It
    /// replaced both the JUMP TO JUZ card and juz sort's iOS 26 section index, so it works on every
    /// iOS and in grid mode too. Shown wherever the list reads in mushaf order, so juz n is one place
    /// in it; hidden while a search is typed, as the system index was. Simple Mode keeps it to the two
    /// Juz sorts (Abu, 2026-10-27: "Hide the 1-30 in simple mode unless in juz mode"). And only
    /// while its switch is on (`Settings.showJuzRail`, on unless switched off: the one rail that is,
    /// Abu, 2026-11-30: "turn it off by default for everything except juz").
    private var showsJuzRail: Bool {
        guard settings.showJuzRail, isBrowsing, !settings.hides(.juzRail, unless: isJuzSort) else { return false }
        switch settings.quranSortMode {
        case .surah, .juz, .simpleJuz, .khatm, .pages:
            return true
        case .revelation, .page, .ayahs, .words, .letters:
            // Mushaf order only under the Surah direction: ranked by revelation or by length, the
            // surahs of one juz are scattered over the whole list.
            return settings.quranSortDirection == .surahOrder
        case .sajdah, .muqattaat:
            // Fifteen and twenty-nine rows: nothing to jump through.
            return false
        }
    }

    private var juzRailItems: [JumpIndexItem] {
        let items = QuranData.juzList.map { juz in
            JumpIndexItem(id: juz.id, label: "\(juz.id)".localizedDigits,
                          title: String(localized: "Juz \(juz.id)"), subtitle: juz.displayName)
        }
        return juzListDescending ? items.reversed() : items
    }

    private func juzRail(_ items: [JumpIndexItem], proxy: ScrollViewProxy) -> some View {
        JumpIndexRail(
            items: items,
            accent: settings.wearsMulticolor ? .secondary : settings.accentColor.color,
            accessibilityName: String(localized: "Juz index"),
            onSelect: { item in
                settings.hapticSelection()
                jumpToJuz(item.id, proxy: proxy)
            },
            onSettle: { item in settleJuzJump(item.id) }
        )
    }

    /// Where a stop on the juz rail lands in the current sort.
    private struct JuzRailLanding {
        let id: String
        /// The "JUZ n" headers to bring down under the bar after the row reaches the top: none in a
        /// list without them, one for the juz's own, two for a juz no surah opens in Simple Juz or
        /// Khatm's Juz grouping.
        let headers: Int
    }

    private func juzRailLanding(_ juz: Int) -> JuzRailLanding? {
        guard let info = QuranData.juzList.first(where: { $0.id == juz }) else { return nil }
        let chunk = tileGridChunk(columns: surahGridColumns.count)
        switch settings.quranSortMode {
        case .juz:
            guard !usesGrid else { return JuzRailLanding(id: Self.juzRowAnchor(juz), headers: 1) }
            guard let first = orderedJuzSections.first(where: { $0.juz.id == juz })?.rows.first else { return nil }
            return JuzRailLanding(id: first.id, headers: 1)
        // Simple Juz always; Khatm only when it groups by juz (the `where` is the second pattern's alone).
        case .simpleJuz,
             .khatm where settings.khatmGroupByJuz:
            // A surah sits under the juz it opens in, so juz 2 and 5 are a bare header: those land on
            // the first surah of the next juz down the list (3 and 6, or 1 and 4 reading backwards)
            // and bring both headers down.
            let ids = QuranData.juzList.map(\.id)
            let onward = juzListDescending ? ids.reversed().filter { $0 <= juz } : ids.filter { $0 >= juz }
            guard let opening = onward.first(where: { !surahsOpening($0).isEmpty }),
                  let surah = surahsOpening(opening).first else { return nil }
            let id = usesGrid
                ? Self.surahGridChunkID(prefix: Self.openingJuzGridPrefix(opening), start: 0)
                : "surah_\(surah.id)"
            return JuzRailLanding(id: id, headers: abs(opening - juz) + 1)
        case .pages:
            // The juz's first page in reading order, its last when the list runs backwards.
            let rows = quranData.pageAyahResults()
            let found = juzListDescending
                ? rows.lastIndex { $0.ayah.juz == juz }.map { rows.count - 1 - $0 }
                : rows.firstIndex { $0.ayah.juz == juz }
            guard let index = found else { return nil }
            return JuzRailLanding(id: "\(Self.pagesRowPrefix)\(usesGrid ? index - index % chunk : index)", headers: 0)
        default:
            // The first surah in the list's order that the juz runs through: its opening surah reading
            // forwards, its closing one backwards.
            let surahs = orderedQuranSurahs(showsRevelationOrder: settings.quranSortMode == .revelation)
            guard let index = surahs.firstIndex(where: { (info.startSurah...info.endSurah).contains($0.id) })
            else { return nil }
            let id = usesGrid
                ? Self.surahGridChunkID(prefix: Self.browseGridPrefix, start: index - index % chunk)
                : "surah_\(surahs[index].id)"
            return JuzRailLanding(id: id, headers: 0)
        }
    }

    /// The List row that holds surah `id` in the current sort: its own row in list mode, the row of tiles
    /// it sits in as a grid. The juz it opens in and the page it opens on, where the list goes by those; nil
    /// in the two sorts that list a few ayahs rather than the surahs.
    private func surahRowID(_ id: Int, columns: Int? = nil) -> String? {
        guard let surah = quranData.surah(id) else { return nil }
        let chunk = tileGridChunk(columns: columns ?? surahGridColumns.count)
        let listID = "surah_\(id)"
        switch settings.quranSortMode {
        case .sajdah, .muqattaat:
            return nil
        case .juz:
            guard let juz = Self.openingJuz(of: surah),
                  let rows = orderedJuzSections.first(where: { $0.juz.id == juz })?.rows,
                  let index = rows.firstIndex(where: { $0.surahID == id }) else { return nil }
            return usesGrid
                ? Self.juzGridChunkID(juz, start: index - index % chunk)
                : rows[index].id
        case .simpleJuz,
             .khatm where settings.khatmGroupByJuz:
            guard usesGrid else { return listID }
            guard let juz = Self.openingJuz(of: surah),
                  let index = surahsOpening(juz).firstIndex(where: { $0.id == id }) else { return nil }
            return Self.surahGridChunkID(prefix: Self.openingJuzGridPrefix(juz), start: index - index % chunk)
        case .pages:
            let rows = quranData.pageAyahResults()
            guard let page = surah.ayahs.first?.page,
                  let found = rows.firstIndex(where: { $0.page == page }) else { return nil }
            let index = usesDescendingQuranSort ? rows.count - 1 - found : found
            return "\(Self.pagesRowPrefix)\(usesGrid ? index - index % chunk : index)"
        default:
            guard usesGrid else { return listID }
            let surahs = orderedQuranSurahs(showsRevelationOrder: settings.quranSortMode == .revelation)
            guard let index = surahs.firstIndex(where: { $0.id == id }) else { return nil }
            return Self.surahGridChunkID(prefix: Self.browseGridPrefix, start: index - index % chunk)
        }
    }

    /// Choose Surah standing on surah `id`, in the middle of what shows of the sheet.
    private func landPicker(on id: Int, columns: Int? = nil, proxy: ScrollViewProxy) {
        guard id > 0, searchText.isEmpty, let row = surahRowID(id, columns: columns) else { return }
        for delay in [0.0, 0.15, 0.45] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                proxy.scrollTo(row, anchor: .center)
            }
        }
    }

    /// One stop: the landing row to the top at once (no animation, so a drag along the rail keeps up),
    /// then its header down under the bar.
    private func jumpToJuz(_ juz: Int, proxy: ScrollViewProxy) {
        guard let landing = juzRailLanding(juz) else { return }
        proxy.scrollTo(landing.id, anchor: .top)
        guard landing.headers > 0 else { return }
        DispatchQueue.main.async {
            juzListScroll.revealSectionHeader(headers: landing.headers, animated: false)
        }
    }

    /// The finger lifted: one more header pass once the rows a far jump passed over have measured
    /// themselves. A no-op when the header already shows.
    private func settleJuzJump(_ juz: Int) {
        guard let landing = juzRailLanding(juz), landing.headers > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            juzListScroll.revealSectionHeader(headers: landing.headers, animated: true)
        }
    }
    #endif

    #if os(iOS)
    /// What the floating juz pill says over a surah's row: every juz the surah runs through.
    static func juzMark(for surah: Surah) -> FloatingJuzMark? {
        guard let first = openingJuz(of: surah) else { return nil }
        return FloatingJuzMark(juz: first, through: surah.lastJuz ?? surah.ayahs.last?.juz, surahName: surah.displayName)
    }

    /// Over a page, sajdah or muqatta'at row: the juz its ayah is in.
    static func juzMark(for item: (surah: Surah, ayah: Ayah)) -> FloatingJuzMark? {
        guard let juz = item.ayah.juz else { return nil }
        return FloatingJuzMark(juz: juz, surahName: item.surah.displayName)
    }

    /// Over a row of the Juz sort: the juz whose section it is in.
    private func juzMark(juz: Int, surahID: Int) -> FloatingJuzMark? {
        guard let surah = quranData.surah(surahID) else { return nil }
        return FloatingJuzMark(juz: juz, surahName: surah.displayName)
    }
    #endif

    /// The surahs juz `juz` opens, in the list's order (`openingJuzSections`).
    private func surahsOpening(_ juz: Int) -> [Surah] {
        let opened = quranData.quran.filter { Self.openingJuz(of: $0) == juz }
        return juzListDescending ? opened.reversed() : opened
    }

    /// Simple Juz and Khatm's Juz grouping: each surah is listed once, under the juz it *starts* in (via
    /// `firstJuz`), so a surah that merely continues into later juz isn't repeated. Every juz header is
    /// still shown, so juz that no surah opens (2 and 5) render empty, as Tarteel draws its list (Abu,
    /// 2026-10-27: "add a simple juz mode thats similar to tarteel's version"). Simple Juz reads
    /// backwards too, juz 30 first and each juz's last surah first; Khatm keeps mushaf order. Khatm's
    /// rows carry its progress because `surahRow`/`surahGridTile` read `quranSortMode == .khatm`.
    @ViewBuilder
    private func openingJuzSections(context: SearchDisplayContext) -> some View {
        let opened = Dictionary(grouping: quranData.quran) { Self.openingJuz(of: $0) ?? 0 }
        let juzList = juzListDescending ? Array(QuranData.juzList.reversed()) : QuranData.juzList
        ForEach(juzList, id: \.id) { juz in
            let surahs = juzListDescending ? Array((opened[juz.id] ?? []).reversed()) : opened[juz.id] ?? []
            Section(header: juzSectionHeader(juz)) {
                #if os(iOS)
                if usesGrid {
                    // Its own chunk ids: every juz's grid starts again at 0.
                    surahGrid(surahs, context: context, chunkPrefix: Self.openingJuzGridPrefix(juz.id))
                } else {
                    ForEach(surahs, id: \.id) { surah in
                        surahRow(surah: surah, context: context)
                            .floatingJuzMark(Self.juzMark(for: surah))
                    }
                }
                #else
                ForEach(surahs, id: \.id) { surah in
                    surahRow(surah: surah, context: context)
                }
                #endif
            }
            .sectionIndexLabelWhenAvailable("\(juz.id)")
        }
    }

    #if os(iOS)
    @ViewBuilder
    private func juzGridTile(row: QuranData.JuzSectionData.Row, isOpen: Bool, context: SearchDisplayContext) -> some View {
        if let surah = quranData.surah(row.surahID) {
            let route = preprocessedJuzRoute(row: row, surah: surah)
            let ayahID: Int? = { if case let .ayahs(_, ayah) = route { return ayah } else { return nil } }()
            GridTileMenu {
                settings.hapticFeedback()
                push(surahID: surah.id, ayahID: ayahID)
            } menu: {
                #if os(iOS)
                SurahContextMenu(
                    surahID: surah.id,
                    surahName: surah.nameTransliteration,
                    favoriteSurahs: context.favoriteSurahs,
                    searchText: $searchText,
                    scrollToSurahID: $scrollToSurahID
                )
                #endif
            } label: {
                juzGridLabel(row: row, surah: surah, isFavorite: context.favoriteSurahs.contains(surah.id))
                    .gridSelectionRing(isOpen)
            }
            // The single tappable corner star, matching the main surah grid.
            .gridFavoriteStar(
                isFavorite: context.favoriteSurahs.contains(surah.id),
                accent: settings.accentColor.color,
                accessibilityName: surah.displayName,
                showsOutline: false
            ) {
                settings.toggleSurahFavoriteOrConfirm(surah: surah.id)
            }
        }
    }

    /// The juz grouping's one tile to ring in a juz (`gridSelectionRing`). A surah is a tile in every juz
    /// it runs through, and twice in a juz it spans (juz 2 is Al-Baqarah 2:142 to 2:252), so "the
    /// detail's surah" alone would light several: it is the tile whose own route the detail opened,
    /// else the detail's surah in the juz its ayah lies in, by its start rather than its end.
    private func openJuzRowID(in section: QuranData.JuzSectionData, context: SearchDisplayContext) -> String? {
        guard let detail = context.columnDetailRoute, let surah = quranData.surah(detail.surahID) else { return nil }
        let rows = section.rows.filter { $0.surahID == surah.id }
        if let exact = rows.first(where: { preprocessedJuzRoute(row: $0, surah: surah) == detail }) {
            return exact.id
        }
        guard context.columnDetailJuz == section.juz.id else { return nil }
        let start = rows.first { row in
            if case .end = row.kind { return false }
            return true
        }
        return (start ?? rows.first)?.id
    }

    @ViewBuilder
    private func juzGridLabel(row: QuranData.JuzSectionData.Row, surah: Surah, isFavorite: Bool) -> some View {
        switch row.kind {
        case .plain:
            SurahRow(surah: surah, isFavorite: isFavorite, grid: true)
        case .start(let ayah):
            SurahRow(surah: surah, ayah: ayah, isFavorite: isFavorite, grid: true)
        case .end(let ayah):
            SurahRow(surah: surah, ayah: ayah, end: true, isFavorite: isFavorite, grid: true)
        }
    }
    #endif

    @ViewBuilder
    private func preprocessedJuzRow(row: QuranData.JuzSectionData.Row, surah: Surah, context: SearchDisplayContext) -> some View {
        quranNavigationLink(route: preprocessedJuzRoute(row: row, surah: surah)) {
            preprocessedJuzLabel(row: row, surah: surah, favoriteSurahs: context.favoriteSurahs)
        }
        #if os(iOS)
        .rightSwipeActions(
            surahID: surah.id,
            surahName: surah.nameTransliteration,
            searchText: $searchText,
            scrollToSurahID: $scrollToSurahID
        )
        .leftSwipeActions(surah: surah.id, favoriteSurahs: context.favoriteSurahs)
        .contextMenu {
            SurahContextMenu(
                surahID: surah.id,
                surahName: surah.nameTransliteration,
                favoriteSurahs: context.favoriteSurahs,
                searchText: $searchText,
                scrollToSurahID: $scrollToSurahID
            )
        }
        #endif
    }

    @ViewBuilder
    private func pageSections(context: SearchDisplayContext) -> some View {
        let sections = usesDescendingQuranSort ? Array(quranData.pageSections.reversed()) : quranData.pageSections

        ForEach(sections) { pageGroup in
            Section(header: PageHeader(page: pageGroup.page)) {
                ForEach(pageGroup.surahIDs, id: \.self) { surahID in
                    if let surah = quranData.surah(surahID) {
                        surahRow(surah: surah, context: context)
                    }
                }
            }
            .sectionIndexLabelWhenAvailable("\(pageGroup.surahIDs.first ?? pageGroup.page)")
        }
    }

    @ViewBuilder
    private func preprocessedJuzDestination(row: QuranData.JuzSectionData.Row, surah: Surah) -> some View {
        routeDestination(preprocessedJuzRoute(row: row, surah: surah))
    }

    private func preprocessedJuzRoute(row: QuranData.JuzSectionData.Row, surah: Surah) -> QuranRoute {
        let ayah: Int?

        switch row.kind {
        case .plain:
            ayah = nil
        case .start(let startAyah):
            ayah = startAyah > 1 ? startAyah : nil
        case .end(let endAyah):
            ayah = endAyah < surah.numberOfAyahs ? endAyah : nil
        }

        return .ayahs(surahID: surah.id, ayah: ayah)
    }

    @ViewBuilder
    private func preprocessedJuzLabel(
        row: QuranData.JuzSectionData.Row,
        surah: Surah,
        favoriteSurahs: Set<Int>
    ) -> some View {
        switch row.kind {
        case .plain:
            SurahRow(surah: surah, isFavorite: favoriteSurahs.contains(surah.id)).equatable()
        case .start(let ayah):
            SurahRow(surah: surah, ayah: ayah, isFavorite: favoriteSurahs.contains(surah.id)).equatable()
        case .end(let ayah):
            SurahRow(surah: surah, ayah: ayah, end: true, isFavorite: favoriteSurahs.contains(surah.id)).equatable()
        }
    }

    @ViewBuilder
    private func revelationSections(context: SearchDisplayContext) -> some View {
        Section(header: SurahsHeader(text: String(localized: "REVELATION ORDER"), icon: "list.number")) {
            ForEach(quranData.revelationOrderSurahIDs, id: \.self) { surahID in
                if let surah = quranData.surah(surahID) {
                    Group {
                        quranNavigationLink(route: .ayahs(surahID: surah.id, ayah: nil)) {
                            HStack(spacing: 10) {
                                revelationOrderBadge(surah.revelationOrder ?? 0)

                                SurahRow(surah: surah, isFavorite: context.favoriteSurahs.contains(surah.id)).equatable()
                            }
                        }
                    }
                    .id("surah_\(surah.id)")
                    #if os(iOS)
                    .rightSwipeActions(
                        surahID: surah.id,
                        surahName: surah.nameTransliteration,
                        searchText: $searchText,
                        scrollToSurahID: $scrollToSurahID
                    )
                    .leftSwipeActions(surah: surah.id, favoriteSurahs: context.favoriteSurahs)
                    .contextMenu {
                        SurahContextMenu(
                            surahID: surah.id,
                            surahName: surah.nameTransliteration,
                            favoriteSurahs: context.favoriteSurahs,
                            searchText: $searchText,
                            scrollToSurahID: $scrollToSurahID
                        )
                    }
                    #endif
                }
            }
        }
    }

    @ViewBuilder
    private func surahRow(surah: Surah, context: SearchDisplayContext, showsRevelationOrder: Bool = false) -> some View {
        let _ = RenderCounter.hit("built.surahRow")
        let khatmCompleted = settings.quranSortMode == .khatm ? settings.khatmCompletedCount(for: surah) : nil
        let khatmTotal = settings.quranSortMode == .khatm ? surah.numberOfAyahs : nil

        // Choose Surah tints the surah the reader is on, the way the old picker sheet did: the whole
        // row (`rowWash`). Only in the picker (`quranNavigationLink` drops it elsewhere); the tab's
        // own surah list keeps the system's cells.
        quranNavigationLink(route: .ayahs(surahID: surah.id, ayah: nil),
                            pickerWash: .tint(picker?.currentSurahID == surah.id ? settings.accentColor.color.opacity(0.15) : nil)) {
            if showsRevelationOrder {
                HStack(spacing: 10) {
                    revelationOrderBadge(surah.revelationOrder ?? 0)

                    khatmSurahRowLabel(surah: surah, context: context, completed: khatmCompleted, total: khatmTotal)
                }
            } else {
                khatmSurahRowLabel(surah: surah, context: context, completed: khatmCompleted, total: khatmTotal)
            }
        }
        .id("surah_\(surah.id)")
        #if os(iOS)
        .rightSwipeActions(
            surahID: surah.id,
            surahName: surah.nameTransliteration,
            searchText: $searchText,
            scrollToSurahID: $scrollToSurahID
        )
        .leftSwipeActions(surah: surah.id, favoriteSurahs: context.favoriteSurahs)
        .contextMenu {
            SurahContextMenu(
                surahID: surah.id,
                surahName: surah.nameTransliteration,
                favoriteSurahs: context.favoriteSurahs,
                searchText: $searchText,
                scrollToSurahID: $scrollToSurahID
            )
        }
        #endif
    }

    private func khatmSurahRowLabel(
        surah: Surah,
        context: SearchDisplayContext,
        completed: Int?,
        total: Int?
    ) -> some View {
        HStack(spacing: 8) {
            SurahRow(
                surah: surah,
                isFavorite: context.favoriteSurahs.contains(surah.id),
                khatmCompletedAyahs: completed,
                khatmTotalAyahs: total,
                searchQuery: context.isSearching ? searchText : ""
            )
            .equatable()
            .frame(maxWidth: .infinity, alignment: .leading)

            if khatmEditMode, settings.quranSortMode == .khatm, (completed ?? 0) > 0 {
                Button(role: .destructive) {
                    settings.hapticFeedback()
                    // Asked first: a whole surah's marks went on one tap of an arrow inside a row (2026-12-26).
                    #if os(iOS)
                    RemovalConfirmation.present(
                        title: String(localized: "Reset Khatm Progress?"),
                        message: surah.displayName,
                        confirmTitle: String(localized: "Reset Progress")
                    ) {
                        settings.resetKhatmProgress(for: surah)
                    }
                    #else
                    withAnimation {
                        settings.resetKhatmProgress(for: surah)
                    }
                    #endif
                } label: {
                    Image(systemName: "arrow.counterclockwise.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.red)
                }
                .buttonStyle(.plain)
                // A bare picture: VoiceOver read the symbol's name (2026-12-25).
                .accessibilityLabel(Text("Reset Khatm Progress"))
                .accessibilityValue(Text(surah.displayName))
            }
        }
    }

    @ViewBuilder
    private func searchResultSections(context: SearchDisplayContext) -> some View {
        // None of these in Choose Surah, which lists surahs and nothing else.
        if context.isSearching, !isPicker {
            // The Bookmarks chip: the bookmarks themselves, matched by name or note (the ayah text
            // matches come below, from the ayah lanes held to the same bookmarks).
            if searchFilters.libraries.contains(.bookmarks) {
                boxed(bookmarkSearchSection(context: context))
            }

            // Page/juz rows for explicit queries are inserted above surahContentSections. For a bare number
            // they go here, BELOW the surah match (juz before page). Each shows the range's Start/End ayah.
            // Boxed for the same stack-size reason as `content` - see `boxed`.
            if !context.explicitPageOrJuzMode, searchFilters.shows(.jumps) {
                boxed(juzSearchSection(context: context))
                boxed(pageSearchSection(context: context))
            }

            if !context.explicitPageOrJuzMode, searchFilters.goTo == nil {
                // Roots, topics and passages ABOVE the ayah hits: each is one row that stands for
                // many ayahs, and a reader who typed a root or a theme wants that row first.
                if searchFilters.shows(.topics) {
                    boxed(insightSearchSections(context: context))
                }
                // "sajdah" and "muqattaat" name a SET of ayahs the text search cannot find (the word
                // is in none of them): list the set, the way the browse modes of the same name do.
                if searchFilters.shows(.ayahs), let collection = Self.namedAyahCollection(for: compiledSearch.navigation) {
                    switch collection {
                    case .sajdah: boxed(sajdahBrowseSection(context: context))
                    case .muqattaat: boxed(muqattaatBrowseSection(context: context))
                    }
                }
                if searchFilters.shows(.ayahs) || searchFilters.shows(.ai), drawsAyahBlock(context: context) {
                    boxed(ayahSearchSection(context: context))
                }
            }
        }
    }

    private enum NamedAyahCollection { case sajdah, muqattaat }

    /// The typed names of the two ayah sets, in the spellings people use. Whole-query matches only:
    /// "sajdah" lists the prostration ayahs, "sajdah of gratitude" is an ordinary text search.
    private static func namedAyahCollection(for query: String) -> NamedAyahCollection? {
        let folded = query.lowercased()
            .folding(options: .diacriticInsensitive, locale: nil)
            .filter { $0.isLetter || $0 == " " }
            .trimmingCharacters(in: .whitespaces)
        switch folded {
        case "sajdah", "sajda", "sajdahs", "sajdas", "sajdah ayahs", "sajda ayahs", "sujud", "sujood",
             "prostration", "prostrations", "سجدة", "سجده", "السجدة", "سجدات", "سجود", "السجود", "ايات السجدة":
            return .sajdah
        case "muqattaat", "muqataat", "muqattat", "muqattaa", "huruf muqattaat", "huroof muqattaat",
             "disjointed letters", "disconnected letters", "opening letters", "mysterious letters",
             "مقطعات", "المقطعات", "حروف مقطعة", "الحروف المقطعة", "حروف مقطعه":
            return .muqattaat
        default:
            return nil
        }
    }

    #if os(iOS)
    // MARK: Hizb, ruku, manzil queries

    /// "hizb 5", "ruku 12", "manzil 3" (and "-1" style counting from the end), or nil.
    private func parseDivisionQuery(_ raw: String) -> (division: QuranMetadata.Division, number: Int)? {
        guard QuranMetadata.isBundled else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let lowered = trimmed.lowercased()
        for division in QuranMetadata.Division.allCases {
            let prefix = division.rawValue + " "
            guard lowered.hasPrefix(prefix) else { continue }
            let valueText = String(trimmed.dropFirst(prefix.count))
            guard let number = resolvePositional(valueText, count: QuranMetadata.count(of: division)) else { return nil }
            return (division, number)
        }
        return nil
    }

    /// The ayahs of one hizb / ruku / manzil: its first and last, and how many it holds.
    private func divisionAyahs(_ division: QuranMetadata.Division, number: Int) -> (first: (surah: Surah, ayah: Ayah), last: (surah: Surah, ayah: Ayah)?, count: Int)? {
        // The divisions are written in Hafs numbers, the rows in the displayed riwayah's.
        guard let range = QuranMetadata.range(of: division, number: number),
              let firstSurah = quranData.surah(range.start.surah) else { return nil }
        let startAyah = QiraahComparison.readerNumber(forHafs: range.start.ayah, surahID: range.start.surah)
        let nextAyah = range.next.map { QiraahComparison.readerNumber(forHafs: $0.ayah, surahID: $0.surah) } ?? 0
        guard let firstAyah = quranData.ayah(surah: range.start.surah, ayah: startAyah) else { return nil }
        var count = 0
        var last: (surah: Surah, ayah: Ayah)? = nil
        for surah in quranData.quran where surah.id >= range.start.surah {
            if let next = range.next, surah.id > next.surah { break }
            // Only the ayahs the displayed riwayah has: the data also carries the numbers other riwayat
            // reach (an-Nas has a 114:7 in some), which "hizb 60" counted and ended on, a blank row.
            for ayah in surah.ayahs where ayah.existsInQiraah(settings.displayQiraahForArabic, surahID: surah.id) {
                if surah.id == range.start.surah, ayah.id < startAyah { continue }
                if let next = range.next, surah.id == next.surah, ayah.id >= nextAyah { break }
                count += 1
                last = (surah, ayah)
            }
        }
        if count <= 1 { last = nil }
        return ((firstSurah, firstAyah), last, count)
    }

    @ViewBuilder
    private func divisionSearchSection(context: SearchDisplayContext) -> some View {
        if let query = parseDivisionQuery(compiledSearch.navigation),
           let ayahs = divisionAyahs(query.division, number: query.number) {
            let title = query.division.title
            Section(header: pageSearchHeader(title: String(localized: "\(title.localizedUppercase) SEARCH RESULT"),
                                             valueText: String(localized: "\(title) \(query.number) of \(QuranMetadata.count(of: query.division)) • \(ayahs.count) Ayahs"))) {
                pageJuzRangeRows(first: ayahs.first, last: ayahs.last, count: ayahs.count)
            }
        }
    }

    // MARK: Roots, topics and passages

    /// One row per root / dictionary form, topic and passage the query names. Skipped for
    /// reference-shaped queries (digits) and one-letter ones.
    @ViewBuilder
    private func insightSearchSections(context: SearchDisplayContext) -> some View {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !context.isExactAyahReference, query.count >= 2,
           query.rangeOfCharacter(from: .decimalDigits) == nil,
           query.rangeOfCharacter(from: CharacterSet(charactersIn: "&|!#^%$=")) == nil {
            let named = MorphologyStore.isBundled ? MorphologyStore.shared.roots(matching: query) : []
            // ...and the root of a typed WORD: "الميزان" spells no root and no dictionary form, and
            // the ranked lane has asked the corpus which root that word is filed under (و ز ن).
            let roots = named + typedWordRoots(besides: named)
            let lemmas = MorphologyStore.isBundled ? MorphologyStore.shared.lemmas(matching: query) : []
            if !roots.isEmpty || !lemmas.isEmpty {
                Section(header: pageSearchHeader(title: String(localized: "ROOTS AND WORDS"), valueText: "\(roots.count + lemmas.count)")) {
                    ForEach(roots, id: \.id) { entry in
                        let locations = MorphologyStore.shared.occurrences(ofRoot: entry.id)
                        morphologyRow(arabic: entry.root.letters, kind: String(localized: "Root"), locations: locations,
                                      title: String(localized: "Root \(entry.root.letters)"))
                    }
                    ForEach(lemmas, id: \.id) { entry in
                        let locations = MorphologyStore.shared.occurrences(ofLemma: entry.id)
                        morphologyRow(arabic: entry.lemma.text, kind: String(localized: "Dictionary form"), locations: locations,
                                      title: entry.lemma.text)
                    }
                }
            }

            let qsacTopics = ThematicTopicsStore.isBundled ? ThematicTopicsStore.shared.search(query, limit: 6) : []
            let qulTopics = QuranTopicsStore.isBundled ? QuranTopicsStore.shared.search(query, limit: 8) : []
            // Two libraries, one list: the topic named for the query leads whichever library holds it.
            let ranked: [ThemeTopic] = SearchRank.sorted(
                qsacTopics + qulTopics.map { $0.asThemeTopic(parentName: QuranTopicsStore.shared.parent(of: $0)?.name) },
                by: query) { [$0.name] }
            let topics = Self.onePerShownName(ranked)
            if !topics.isEmpty {
                let shownTopics = showsAllSearchTopics || topics.count <= Self.insightRowLimit + 1
                    ? topics : Array(topics.prefix(Self.insightRowLimit))
                Section(header: pageSearchHeader(title: String(localized: "TOPICS"), valueText: "\(topics.count)")) {
                    ForEach(shownTopics) { topic in
                        ColumnLink {
                            ThemeTopicDetailView(topic: topic) { surahID, ayahID in
                                push(surahID: surahID, ayahID: ayahID)
                            }
                        } label: {
                            HStack(spacing: 10) {
                                AccentIconChip(systemImage: "square.grid.2x2.fill", size: 26)
                                VStack(alignment: .leading, spacing: 2) {
                                    HighlightedSnippet(source: topic.displayName, term: query, font: .subheadline.weight(.semibold),
                                                       accent: settings.accentColor.color, fg: .primary)
                                        // An English topic name keeps the left edge in the Arabic interface; an
                                        // Arabic one (the QUL pack names about 1,000 topics) reads right to left.
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .leftToRightContent(topic.displaysEnglish)
                                    // The category is English pack data: in Arabic the line is the translated
                                    // domain alone, on the English title's edge, not "الموضوعات › Allah".
                                    Text(AppLanguage.isArabicScript
                                         ? topic.domain.localizedDisplay
                                         : [topic.domain, topic.category].filter { !$0.isEmpty }.map(\.localizedDisplay).joined(separator: " › "))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .leftToRightContent(topic.displaysEnglish)
                                }
                                Spacer(minLength: 8)
                                Text("\(topic.ayahs.count)")
                                    .font(.caption.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(settings.accentColor.color)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(settings.accentColor.color.opacity(0.12)))
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    if shownTopics.count < topics.count {
                        insightShowMoreRow(count: topics.count - shownTopics.count, noun: String(localized: "topics")) {
                            showsAllSearchTopics = true
                        }
                    }
                }
            }

            let passages = AyahThemesStore.isBundled ? AyahThemesStore.shared.search(query, limit: 6) : []
            if !passages.isEmpty {
                let shownPassages = showsAllSearchPassages || passages.count <= Self.insightRowLimit + 1
                    ? passages : Array(passages.prefix(Self.insightRowLimit))
                Section(header: pageSearchHeader(title: String(localized: "PASSAGES"), valueText: "\(passages.count)")) {
                    ForEach(shownPassages) { passage in
                        // The passages are numbered by Hafs; the reader opens by the displayed riwayah's
                        // number, and the caption names the same ayahs the page will show (2026-12-25).
                        let firstShown = QiraahComparison.readerNumber(forHafs: passage.start, surahID: passage.surah)
                        let lastShown = max(firstShown, QiraahComparison.readerSpan(forHafs: passage.end, surahID: passage.surah).upperBound)
                        let shownRange = firstShown == lastShown ? "\(passage.surah):\(firstShown)" : "\(passage.surah):\(firstShown)-\(lastShown)"
                        let shownCount = lastShown - firstShown + 1
                        quranNavigationLink(route: .ayahs(surahID: passage.surah, ayah: firstShown)) {
                            VStack(alignment: .leading, spacing: 3) {
                                HighlightedSnippet(source: passage.title, term: query, font: .subheadline,
                                                   accent: settings.accentColor.color, fg: .primary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    // An English passage title keeps the left edge in the Arabic interface.
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .leftToRightContent()
                                Text("\(quranData.surah(passage.surah)?.displayName ?? String(localized: "Surah \(passage.surah)")) \(shownRange.localizedDigits) · \(shownCount == 1 ? String(localized: "1 ayah") : String(localized: "\(shownCount) ayahs"))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    if shownPassages.count < passages.count {
                        insightShowMoreRow(count: passages.count - shownPassages.count, noun: String(localized: "passages")) {
                            showsAllSearchPassages = true
                        }
                    }
                }
            }
        }
    }

    /// How many topics or passages a search lists before its "Show more" row (one over the limit is
    /// simply shown: a row saying "Show 1 more" costs the same line as the row itself).
    private static let insightRowLimit = 3

    private func insightShowMoreRow(count: Int, noun: String, action: @escaping () -> Void) -> some View {
        Button {
            settings.hapticFeedback()
            action()
        } label: {
            Text("Show \(count) more \(noun)")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 4)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(settings.accentColor.color)
    }

    /// The roots the corpus files the one word typed under (`typedRoots`), once the answer for THIS
    /// text is in, less the ones the text names by its own letters.
    private func typedWordRoots(besides named: [(id: Int, root: MorphologyStore.Root)]) -> [(id: Int, root: MorphologyStore.Root)] {
        guard MorphologyStore.isBundled, let outcome = typedRoots, outcome.words == 1, !outcome.roots.isEmpty,
              outcome.asked == compiledSearch.semantic else { return [] }
        return outcome.roots.compactMap { id in
            guard !named.contains(where: { $0.id == id }), let root = MorphologyStore.shared.root(id: id) else { return nil }
            return (id, root)
        }
    }

    private func morphologyRow(arabic: String, kind: String, locations: [WordLocation], title: String) -> some View {
        let ayahs = Set(locations.map(\.ayahKey)).count
        return ColumnLink {
            // `ListedAyahRow` hands over the reader's own number for the ayah.
            RootOccurrencesView(title: title, locations: locations) { surahID, ayahID in
                push(surahID: surahID, ayahID: ayahID)
            }
        } label: {
            // The label leads and the Arabic ends the row, flush with the trailing edge the way the
            // Names list and the word grammar rows set theirs. It used to lead inside a 70 pt box
            // aligned to the box's far side, so a short word (عَنِيد) floated in from the edge with
            // a gap the row never explained (Abu, 2026-11-16: "weird padding or alignment").
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(kind)
                        .font(.subheadline.weight(.semibold))
                    Text(verbatim: [String(localized: "\(locations.count) words"), String(localized: "\(ayahs) ayahs")].joined(separator: JoinSeparator.dot))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Text(arabic)
                    .font(.custom(settings.quranArabicFontName(for: nil), size: 22))
                    .arabicFontDesign(custom: true)
                    .foregroundColor(settings.accentColor.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .layoutPriority(1)
            }
            .padding(.vertical, 2)
        }
    }
    #else
    // The watch has neither the packs nor the screens; the search context just never sees a division query.
    private func parseDivisionQuery(_ raw: String) -> (division: Int, number: Int)? { nil }

    @ViewBuilder
    private func divisionSearchSection(context: SearchDisplayContext) -> some View { EmptyView() }

    @ViewBuilder
    private func insightSearchSections(context: SearchDisplayContext) -> some View { EmptyView() }
    #endif

    @ViewBuilder
    private func pageSearchSection(context: SearchDisplayContext) -> some View {
        if let page = context.pageJuzQuery.page {
            let ayahs = quranData.ayahs(onPage: page)
            if let first = ayahs.first {
                Section(header: pageSearchHeader(title: String(localized: "GO TO PAGE"), valueText: String(localized: "Page \(page) • \(ayahs.count) Ayahs"))) {
                    pageJuzRangeRows(first: first, last: ayahs.last, count: ayahs.count)
                }
            }
        }
    }

    @ViewBuilder
    private func juzSearchSection(context: SearchDisplayContext) -> some View {
        if let juz = context.pageJuzQuery.juz {
            let ayahs = quranData.ayahs(inJuz: juz)
            if let first = ayahs.first {
                Section(header: pageSearchHeader(title: String(localized: "GO TO JUZ"), valueText: String(localized: "Juz \(juz) • \(ayahs.count) Ayahs"))) {
                    pageJuzRangeRows(first: first, last: ayahs.last, count: ayahs.count)
                }
            }
        }
    }

    /// A page/juz search result shows the range's FIRST and LAST ayah (labeled Start / End) rather than
    /// every ayah - like Juz View marks where a section begins and ends. The header's count pill conveys
    /// the total. A single-ayah range shows just the one row (unlabeled).
    @ViewBuilder
    private func pageJuzRangeRows(first: (surah: Surah, ayah: Ayah), last: (surah: Surah, ayah: Ayah)?, count: Int) -> some View {
        if count > 1, let last {
            pageJuzAyahRow(item: first, leadingLabel: String(localized: "Start"))
            pageJuzAyahRow(item: last, leadingLabel: String(localized: "End"))
        } else {
            pageJuzAyahRow(item: first)
        }
    }

    @ViewBuilder
    private func pageJuzAyahRow(item: (surah: Surah, ayah: Ayah), leadingLabel: String? = nil) -> some View {
        quranNavigationLink(route: .ayahs(surahID: item.surah.id, ayah: item.ayah.id)) {
            VStack(alignment: .leading, spacing: 4) {
                if let leadingLabel {
                    Text(leadingLabel)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                // Full ayah row (same font/tajweed/beginner mode/highlight as the reading view); already
                // single-line internally.
                SurahAyahRow(surah: item.surah, ayah: item.ayah)
                    .equatable()
            }
        }
        // The standard ayah treatment - these rows back the AI answer's citations and the page/juz
        // range results, and an ayah row acts the same everywhere (bookmark/favorite swipes, play
        // swipes, full context menu), exactly like the search result rows.
        .rightSwipeActions(
            surahID: item.surah.id,
            surahName: item.surah.nameTransliteration,
            ayahID: item.ayah.id,
            searchText: $searchText,
            scrollToSurahID: $scrollToSurahID
        )
        .leftSwipeActions(
            surah: item.surah.id,
            favoriteSurahs: Set(settings.favoriteSurahs),
            bookmarkedAyahs: settings.bookmarkedAyahIDs,
            bookmarkedSurah: item.surah.id,
            bookmarkedAyah: item.ayah.id
        )
        .ayahContextMenuModifier(
            surah: item.surah.id,
            ayah: item.ayah.id,
            favoriteSurahs: Set(settings.favoriteSurahs),
            bookmarkedAyahs: settings.bookmarkedAyahIDs,
            searchText: $searchText,
            scrollToSurahID: $scrollToSurahID
        )
    }

    /// In Arabic two English topics can share one Arabic name ("Prayer" and "Salat" are both الصلاة): the
    /// better-ranked one stands for both, or the list shows the same name twice. English is untouched.
    #if os(iOS)
    private static func onePerShownName(_ topics: [ThemeTopic]) -> [ThemeTopic] {
        guard AppLanguage.isArabicScript else { return topics }
        var seen = Set<String>()
        return topics.filter { seen.insert($0.displayName).inserted }
    }
    #endif

    /// A search result header with its count (or a read-out such as "Page 2 • 7 Ayahs") as the pill:
    /// the Hadith tab's result headers, to the pixel, since 2026-10-26.
    private func pageSearchHeader(title: String, valueText: String) -> some View {
        SectionPillHeader(title: title, count: Int(valueText) ?? 0, icon: "magnifyingglass",
                          countText: Int(valueText) == nil ? valueText : nil)
    }

    @ViewBuilder
    private func ayahSearchSection(context: SearchDisplayContext) -> some View {
        if context.isExactAyahReference {
            Section(header: ayahSearchHeader(context: context)) {
                ayahExactMatchRows(context: context)
            }
        } else if ayahLanesAsked(compiledSearch), !quranData.isVerseSearchReady || !ayahSearchReturned {
            // Only for a query the lanes answer (`ayahLanesAsked`): any other never returns.
            // Never on the watch: it searches surahs, references, pages and juz, and builds no ayah index
            // (`QuranData.ensureVerseSearchIndex`), so this row spun there for as long as a query stood.
            #if os(iOS)
            Section {
                LoadingStateView("Preparing ayah search…", symbol: "text.magnifyingglass")
            }
            #endif
        } else {
            #if os(iOS)
            // (The Ask AI row renders in `askAISection`, hoisted ABOVE the surah results in `content`;
            // the answer itself lives in the chat sheet it opens.)

            // Both result kinds landed: ONE segmented switch decides which list fills the page - the
            // AI's ranked meaning matches or the exhaustive keyword lists - never both stacked. With
            // only one kind present there is nothing to choose, so no picker: it just shows.
            let showResultsPicker = !aiHits.isEmpty && !verseHits.isEmpty
            if showResultsPicker {
                Section {
                    // Plain binding: flipping this swaps whole section groups, and animating that swap
                    // is the same collection-view assertion risk as the typing path.
                    Picker("Results", selection: $showKeywordResults) {
                        Text("AI Results").tag(false)
                        Text("Keyword Results").tag(true)
                    }
                    .pickerStyle(.segmented)
                }
            }

            if !showResultsPicker || !showKeywordResults {
                // AI results appear AUTOMATICALLY at the top - no mode to enter. The section shows the
                // one-time build progress the first time, then the ranked semantic matches.
                boxed(aiResultsSection)
            }

            // (Word or Root heads the whole page now: `rootSwitchSection`, first in `content`.)
            let keywordVisible = searchFilters.shows(.ayahs) && (!showResultsPicker || showKeywordResults)
            #else
            let keywordVisible = true
            #endif

            if keywordVisible, showsRankedAsMain, let outcome = rankedOutcome, !outcome.hits.isEmpty {
                boxed(rankedMainSections(outcome: outcome, context: context))
            } else if keywordVisible {
                // Computed HERE, not at the top of the section: the filter+sort over every verse hit
                // is dead weight on the exact-reference path and while the AI list is on screen.
                // "Top" picks only matter when the AI list isn't the one on screen, which is the
                // PICKER's call. Testing `aiHits` here hid the closest matches for good whenever the
                // exact scan came up empty beside one AI hit: no exact hits means no picker, so nothing
                // could ever flip `showKeywordResults`, and the reader got a bare "0". With no picker
                // the AI list sits right above, so an ayah it already shows is not repeated here.
                #if os(iOS)
                let aiOnScreen = showResultsPicker ? Set<String>() : Set(aiHits.map(\.id))
                let bestHits = bestAyahHitsForCurrentQuery().filter { !aiOnScreen.contains("\($0.surah)-\($0.ayah)") }
                let showBest = !bestHits.isEmpty && (!showResultsPicker || showKeywordResults)
                #else
                let bestHits = bestAyahHitsForCurrentQuery()
                let showBest = !bestHits.isEmpty
                #endif
                if showBest {
                    Section(header: bestAyahHeader(count: bestHits.count, surahs: Set(bestHits.map(\.surah)).count)) {
                        rankedSearchNotice
                        ForEach(bestHits.paired { surahAndAyah($0.surah, $0.ayah) }, id: \.item.id) { pair in
                            ayahHitRow(hit: pair.item, surah: pair.found.surah, ayah: pair.found.ayah, context: context,
                                       section: "best", highlight: rankedOutcome?.highlight(for: pair.item))
                        }
                    }
                }

                // Grouped once per pass (Phase 10.8): the emptiness test below and the ForEach after it
                // each re-grouped every hit, thousands after "Load all".
                let grouped = verseHitsGroupedBySurah
                Section(header: ayahSearchHeader(context: context)) {
                    ayahExactMatchRows(context: context)

                    // Nothing exact and nothing from the keyword sweep: say so instead of a bare header.
                    // Scoped to KEYWORD when AI found matches (iOS only - the watch has no AI search):
                    // "No ayahs match" directly under a populated AI RESULTS section read as a contradiction.
                    // Keyed on what is SHOWN (`showBest`), not on what exists: hidden best hits used
                    // to switch this line off too, leaving the header and its 0 alone on the page.
                    if context.exactMatch.surah == nil || context.exactMatch.ayah == nil,
                       grouped.isEmpty, !showBest {
                        #if os(iOS)
                        let severalWordsAsPhrase = searchFilters.combine == .phrase
                            && compiledSearch.semantic.split(separator: " ").count > 1
                        if severalWordsAsPhrase {
                            // The words were searched side by side. Finding them apart used to be a
                            // typed symbol; now it is this button (and the Words button above).
                            EmptyStateView("No ayah has these words side by side.", symbol: "text.magnifyingglass")
                            Button {
                                settings.hapticFeedback()
                                searchFilters.combine = .allWords
                                // Land on what this button found: once both lists have hits the
                                // picker appears, and it would otherwise open on the AI tab.
                                showKeywordResults = true
                            } label: {
                                Label("Search for All Words", systemImage: "text.word.spacing")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(settings.accentColor.color)
                            }
                            .buttonStyle(.plain)
                        } else {
                            EmptyStateView(aiHits.isEmpty ? "No ayahs match your search." : "No keyword matches. See the AI results above.",
                                           symbol: "text.magnifyingglass", size: aiHits.isEmpty ? .page : .row)
                        }
                        ExactLettersOffRow(isOn: $searchFilters.exactLetters, searchesQuran: true)
                        #else
                        EmptyStateView("No ayahs match your search.", symbol: "text.magnifyingglass", size: .page)
                        #endif
                    }
                }

                ForEach(grouped, id: \.surahId) { group in
                    Section {
                        ForEach(group.hits.paired { surahAndAyah($0.surah, $0.ayah) }, id: \.item.id) { pair in
                            ayahHitRow(hit: pair.item, surah: pair.found.surah, ayah: pair.found.ayah, context: context,
                                       section: "grouped", highlight: rootRows?.rowHighlights[pair.item.id],
                                       wholeWords: rootRows?.wholeWordRows.contains(pair.item.id) ?? false,
                                       litWords: rootRows?.rowWords[pair.item.id])
                        }
                    } header: {
                        surahSearchSectionHeader(surahId: group.surahId, matchCount: group.hits.count)
                    }
                }

                Section {
                    ayahLoadMoreControls(context: context)
                }
            }
        }
    }

    #if os(iOS)
    /// AI hits bucketed by surah in first-appearance (relevance) order, deduped by id - the keyword
    /// results' `verseHitsGroupedBySurah`, for the semantic list, so both lists read as the same
    /// per-surah sections. The most relevant surah surfaces first; within a surah, engine order holds.
    private var aiHitsGroupedBySurah: [(surahId: Int, hits: [AISearchHit])] {
        var grouped = [Int: [AISearchHit]]()
        var orderedSurahIDs: [Int] = []
        var seenIDs = Set<String>()

        for hit in aiHits {
            guard seenIDs.insert(hit.id).inserted else { continue }
            if grouped[hit.surah] == nil {
                grouped[hit.surah] = []
                orderedSurahIDs.append(hit.surah)
            }
            grouped[hit.surah, default: []].append(hit)
        }

        return orderedSurahIDs.compactMap { sid in
            guard let hits = grouped[sid] else { return nil }
            return (sid, hits)
        }
    }

    /// The semantic results block, shown automatically for any eligible (English text) query: the
    /// one-time build progress first, then the ranked matches - each the standard ayah search row.
    /// Deliberately SILENT otherwise (Arabic query, build failed, no semantic matches): an automatic
    /// section must never nag - the keyword results below always carry the search.
    @ViewBuilder
    private var aiResultsSection: some View {
        if aiQueryEligible {
            if semanticEngine.isReady(quranSemanticCorpusID) {
                if !aiHits.isEmpty {
                    // The keyword results' grammar: the sparkles TOTAL pill up top, then one section
                    // per surah with its own count - AI results from different surahs never read as
                    // one undifferentiated list.
                    Section(header: aiResultsHeader(count: aiHits.count)) {
                        EmptyView()
                    }
                    .padding(.bottom, -12)

                    // Made once for all the rows, as the other lanes' are: each row built both sets again, a
                    // string made and hashed per bookmark per row (2026-12-26).
                    let favorites = Set(settings.favoriteSurahs)
                    let bookmarks = settings.bookmarkedAyahIDs
                    ForEach(aiHitsGroupedBySurah, id: \.surahId) { group in
                        Section {
                            ForEach(group.hits.paired { surahAndAyah($0.surah, $0.ayah) }, id: \.item.id) { pair in
                                aiHitRow(pair.item, surah: pair.found.surah, ayah: pair.found.ayah,
                                         favorites: favorites, bookmarks: bookmarks)
                            }
                        } header: {
                            surahSearchSectionHeader(surahId: group.surahId, matchCount: group.hits.count)
                        }
                    }
                }
            } else if !semanticEngine.failedCorpora.contains(quranSemanticCorpusID) {
                Section { AISearchStatusRow(corpusID: quranSemanticCorpusID, failed: false) }
            }
        }
    }

    /// The one-tap Ask entry: press to open the Ask AI chat with exactly what's typed as its first
    /// question (or to continue the conversation, if that question was already asked).
    private var askPromptRow: some View {
        Button {
            settings.hapticFeedback()
            showAskAI = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.caption)

                Text("Ask AI about \u{201C}\(QuranSearchFilters.plainWords(searchText))\u{201D}")
                    .font(.caption.weight(.semibold))

                Spacer()

                Image(systemName: "chevron.forward")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .foregroundColor(settings.accentColor.color)
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .contentSurface(clear: true, rectangle: true)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func aiResultsHeader(count: Int) -> some View {
        SectionPillHeader(title: String(localized: "AI MATCHES"), count: count, icon: "sparkles",
                          countText: SearchResultCount.grouped(count, .ayah, groups: Set(aiHits.map(\.surah)).count, .surah))
    }

    /// One semantic match - the standard compact ayah search row (same fonts, tajweed-off rule, arrival
    /// term travel) so AI results read exactly like every other ayah result.
    @ViewBuilder
    private func aiHitRow(_ hit: AISearchHit, surah: Surah, ayah: Ayah,
                          favorites: Set<Int>, bookmarks: Set<String>) -> some View {
        quranNavigationLink(route: .ayahs(surahID: surah.id, ayah: ayah.id)) {
            AyahSearchRow(
                surahName: surah.nameTransliteration,
                surah: hit.surah,
                ayah: hit.ayah,
                query: searchText,
                arabic: ayah.displayArabicText(surahId: hit.surah, clean: settings.cleanArabicText),
                transliteration: ayah.textTransliteration,
                englishSaheeh: ayah.textEnglishSaheeh,
                englishMustafa: ayah.textEnglishMustafa,
                page: ayah.page,
                juz: ayah.juz,
                favoriteSurahs: favorites,
                bookmarkedAyahs: bookmarks,
                searchText: $searchText,
                scrollToSurahID: $scrollToSurahID,
                qiraahRefreshKey: settings.displayQiraah,
                compact: true,
                disableTajweedColors: true
            )
            .id("ayah-results-ai-\(surah.id)-\(ayah.id)")
        }
    }
    #endif

    private func bestAyahHeader(count: Int, surahs: Int) -> some View {
        SectionPillHeader(title: String(localized: "TOP AYAH RESULTS"), count: count, icon: "magnifyingglass",
                          countText: SearchResultCount.grouped(count, .ayah, groups: surahs, .surah))
    }

    /// How many ranked ayahs the top section shows: the best five, then every match in surah order
    /// below (Abu, 2026-11-29: "Top 5 then the rest"), no Show More of its own. Best Match is where the
    /// ranked list goes on.
    private static let rankedHitLimit = 5
    /// One page of the Best Match order (the filter bar's sort), and the step its Show More adds.
    private static let rankedPageSize = 30

    /// Best Match: the ranked lane IS the list, closest first, in place of the mushaf-ordered sections.
    /// One flat section, because grouping by surah would undo the very order that was asked for.
    @ViewBuilder
    private func rankedMainSections(outcome: QuranRankedSearch.Outcome, context: SearchDisplayContext) -> some View {
        Section(header: rankedMainHeader(shown: outcome.hits.count, total: outcome.total, surahs: Set(outcome.hits.map(\.surah)).count)) {
            rankedSearchNotice
            ForEach(outcome.hits.paired { surahAndAyah($0.surah, $0.ayah) }, id: \.item.id) { pair in
                ayahHitRow(hit: pair.item, surah: pair.found.surah, ayah: pair.found.ayah, context: context,
                           section: "ranked", highlight: outcome.highlight(for: pair.item),
                           wholeWords: outcome.wholeWordRows.contains(pair.item.id),
                           litWords: outcome.rowWords[pair.item.id])
            }
        }

        if outcome.total > outcome.hits.count {
            Section {
                Button {
                    settings.hapticFeedback()
                    rankedLimit += Self.rankedPageSize
                    handleAyahSearchChange(searchText, debounce: false)
                } label: {
                    Text("Show \(min(Self.rankedPageSize, outcome.total - outcome.hits.count)) more")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(settings.accentColor.color)
                .conditionalGlassEffect(rectangle: true)
                #if os(iOS)
                .listRowSeparator(.hidden)
                #endif
            }
        }
    }

    private func rankedMainHeader(shown: Int, total: Int, surahs: Int) -> some View {
        // The list's name stays put whichever order it is in; the order is the capsule's to say.
        SectionPillHeader(title: String(localized: "MATCHING AYAHS"), count: total, icon: "magnifyingglass",
                          countText: SearchResultCount.grouped(shown, .ayah, groups: surahs, .surah, total: total),
                          sortMenu: ayahSortMenu())
    }

    /// The ayah list's order beside its count (`ResultsSortMenu`): by surah, or Best Match. Offered only
    /// where the ranked lane can answer the query (no operators, Match left on Contains), the rule
    /// `showsRankedAsMain` keeps: otherwise Best Match would show the very same list.
    private func ayahSortMenu(verticalPadding: CGFloat = 4) -> ResultsSortMenu? {
        guard compiledSearch.ranked != nil else { return nil }
        return ResultsSortMenu(orderTitle: String(localized: "By Surah"), bestMatch: Binding(
            get: { searchFilters.sort == .relevance },
            set: { searchFilters.sort = $0 ? .relevance : .mushaf }
        ), descending: Binding(
            // The Quran tab's own Asc / Desc, which the sort row (folded away while a query is on the
            // page) and the More menu set too: one direction for browsing and searching.
            get: { searchListsDescending },
            set: { settings.quranSortDirection = $0 ? .descending : .ascending }
        ), verticalPadding: verticalPadding)
    }

    /// The TOP AYAH RESULTS: the ranked lane's best, shown only when it adds something over the
    /// mushaf-ordered list beneath - a correction, a partial match, matches the exact scan could not
    /// reach at all, or ayahs that match BETTER than others in that list (`Outcome.lead`: the word
    /// standing alone over the word with a prefix, the phrase over its words apart, the typed marks).
    /// An order alone is no reason (Abu, 2026-11-30: ميزان typed bare listed five ٱلۡمِيزَانَ that were
    /// no better than the rest, "It provides nothing of value"), and neither is a copy of the list's
    /// own first rows.
    private func bestAyahHitsForCurrentQuery() -> [VerseIndexEntry] {
        guard let outcome = rankedOutcome, !outcome.hits.isEmpty else { return [] }
        if verseHits.isEmpty || outcome.relaxed || !outcome.corrections.isEmpty { return outcome.hits }
        let better = Array(outcome.hits.prefix(outcome.lead))
        guard !better.isEmpty else { return [] }
        let shown = Set(verseHits.prefix(better.count).map(\.id))
        return Set(better.map(\.id)) == shown ? [] : better
    }

    /// One line above the ranked results saying what was searched for when it was not what was typed:
    /// a silent correction leaves the reader staring at a word they did not enter.
    @ViewBuilder
    private var rankedSearchNotice: some View {
        if let outcome = rankedOutcome {
            if !outcome.corrections.isEmpty {
                let to = outcome.corrections.map { "\u{201C}\($0.to)\u{201D}" }.joined(separator: ", ")
                let from = outcome.corrections.map { "\u{201C}\($0.from)\u{201D}" }.joined(separator: ", ")
                Text("Showing results for \(to) instead of \(from).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if outcome.relaxed {
                Text("No ayah carries every word. These carry the most of them.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    #if os(iOS)
    /// Whether the search in hand can be asked by root: Match is Root already, or Arabic words are
    /// typed. Never waiting on `typedRoots`: the row is the first of the results, and one that
    /// arrives late moves every row under it (`QuranWordRootSwitch.offered`).
    private var rootSwitchShows: Bool {
        if compiledSearch.root != nil { return true }
        return searchFilters.goTo == nil && QuranWordRootSwitch.offered(for: compiledSearch.semantic)
    }

    /// Word or Root (Abu, 2026-12-20: "allow me to only search just for what I searched or all
    /// roots"), the first row of the results since 2026-12-21. The switch and its caption are the
    /// shared ones (`QuranWordRootSwitch`, `QuranWordRootCaption`), the same in the reader's search,
    /// page mode's find and the Search Filters sheet. A bare row, like every segmented switch that
    /// heads a list here (`IslamLibraryView`, `ArabicView`). Root answers in the keyword lists, so
    /// a tap also brings those forward when the AI's list was the one showing.
    private var rootSwitchSection: some View {
        let known = typedRoots?.asked == compiledSearch.semantic ? typedRoots : nil
        let typedWords = QuranWordRootSwitch.wordCount(compiledSearch.semantic)
        return Section {
            QuranWordRootSwitch(filters: $searchFilters, known: known, typedWords: typedWords) { _ in
                if !showKeywordResults { showKeywordResults = true }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        } footer: {
            QuranWordRootCaption(byRoot: compiledSearch.root != nil, known: known, typedWords: typedWords)
        }
    }
    #endif

    @ViewBuilder
    private func surahSearchSectionHeader(surahId: Int, matchCount: Int? = nil) -> some View {
        Group {
            if let s = quranData.surah(surahId), AppLanguage.isArabicScript {
                // The Arabic name once: no transliteration and no English meaning beside it.
                HStack(spacing: 6) {
                    Text("\(s.id). \(s.displayName)")

                    if let matchCount {
                        Spacer()

                        CountPill(count: matchCount, countText: SearchResultCount.text(matchCount, .ayah))
                    }
                }
            } else if let s = quranData.surah(surahId) {
                // The locale's capitals: Turkish writes İ for i.
                let latinHeader1 = "\(s.id). \(s.nameTransliteration)".localizedUppercase

                let latinHeader2 = "(\(s.localizedMeaning)) - ".localizedUppercase

                HStack(spacing: 6) {
                    Text(latinHeader1)

                    Text(latinHeader2)
                        .font(.caption)

                    Text(settings.cleanedQuranArabic(s.nameArabic))
                        .arabicName(.caption, face: .quran)

                    // How many of the ayah matches live in THIS surah - the total pill sits up top.
                    if let matchCount {
                        Spacer()

                        CountPill(count: matchCount, countText: SearchResultCount.text(matchCount, .ayah))
                    }
                }
            } else {
                Text("SURAH \(surahId)")
            }
        }
    }

    @ViewBuilder
    private func ayahExactMatchRows(context: SearchDisplayContext) -> some View {
        if let surah = context.exactMatch.surah,
           let ayah = context.exactMatch.ayah {
            AyahSearchResultRow(
                surah: surah,
                ayah: ayah,
                favoriteSurahs: context.favoriteSurahs,
                bookmarkedAyahs: context.bookmarkedAyahs,
                searchText: $searchText,
                scrollToSurahID: $scrollToSurahID,
                // Exact "S:A" match is a single row with no search-term highlight to conflict, so show
                // tajweed colors here (text-search hits keep them off for the term highlight + perf).
                disableTajweedColors: false,
                onSelectAyah: columnAyahSelectionHandler
            )
        }
    }

    private func ayahSearchHeader(context: SearchDisplayContext) -> some View {
        SectionPillHeader(
            title: context.isExactAyahReference
                ? (NamedAyah.resolve(compiledSearch.navigation)?.title.localizedUppercase ?? String(localized: "AYAH SEARCH RESULTS"))
                : String(localized: "MATCHING AYAHS"),
            count: 0,
            countText: context.ayahCountDisplayText,
            sortMenu: context.isExactAyahReference ? nil : ayahSortMenu())
    }

    @ViewBuilder
    private func ayahHitRow(hit: VerseIndexEntry, surah: Surah, ayah: Ayah, context: SearchDisplayContext, section: String,
                            highlight: String? = nil, wholeWords: Bool = false, litWords: [Int]? = nil) -> some View {
        let row = AyahSearchRow(
            surahName: surah.nameTransliteration,
            surah: hit.surah,
            ayah: hit.ayah,
            // The ranked rows paint the words the engine matched (a corrected spelling, say) rather
            // than the typed ones, or a corrected hit would show no highlight at all.
            query: highlight ?? searchText,
            arabic: ayah.displayArabicText(surahId: hit.surah, clean: settings.cleanArabicText),
            transliteration: ayah.textTransliteration,
            englishSaheeh: ayah.textEnglishSaheeh,
            englishMustafa: ayah.textEnglishMustafa,
            page: ayah.page,
            juz: ayah.juz,
            favoriteSurahs: context.favoriteSurahs,
            bookmarkedAyahs: context.bookmarkedAyahs,
            searchText: $searchText,
            scrollToSurahID: $scrollToSurahID,
            qiraahRefreshKey: settings.displayQiraah,
            compact: true,
            disableTajweedColors: true,
            litWords: litWords
        )
        // Section-scoped id: the same ayah can appear in both "best" and "grouped" sections, and
        // duplicate List identities cause scroll jank. No per-row .animation here - that previously
        // re-animated every visible row whenever verseHits.count changed (e.g. while loading more
        // results during scroll), which is what made scrolling feel laggy versus SurahView.
        .id("ayah-results-\(section)-\(surah.id)-\(ayah.id)")
        // A root's row lights the ayah's own words by place (`litWords`). Where the text cannot be
        // lined up with them it paints their spelling, whole (`Outcome.wholeWordRows`): قُلۡ is two
        // letters, and as a run it is also inside قَلِيلٗا.
        .environment(\.searchWordRule, wholeWords ? .wholeWord : searchFilters.highlightWordRule(for: searchText))

        quranNavigationLink(route: .ayahs(surahID: surah.id, ayah: ayah.id)) {
            row
        }
        // The search term rides along via the route-change hooks on the navigation state (see
        // `stashArrivalTerm`) - a gesture here, even a simultaneous one, swallowed the
        // NavigationLink's own tap and made the hit rows dead.
    }

    @ViewBuilder
    private func ayahLoadMoreControls(context: SearchDisplayContext) -> some View {
        if context.canShowMoreAyahHits && quranData.isVerseSearchReady {
            #if os(iOS)
            LoadMoreControls(
                label: String(localized: "ayah matches"),
                onLoad: { loadMoreAyahMatches($0) },
                onLoadAll: { loadAllAyahMatches() }
            )
            #else
            Button("Load \(hitPageSize) ayah matches") {
                loadMoreAyahMatches(hitPageSize)
            }
            .foregroundColor(settings.accentColor.color)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(8)
            .conditionalGlassEffect()
            .lineLimit(1)
            .minimumScaleFactor(0.5)

            Button {
                settings.hapticFeedback()
                loadAllAyahMatches()
            } label: {
                Text("Load all ayah matches")
            }
            .foregroundColor(settings.accentColor.color)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(8)
            .conditionalGlassEffect()
            .multilineTextAlignment(.center)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            #endif
        }
    }

    private func loadAllAyahMatches() {
        ayahLoadMoreTask?.cancel()
        #if os(iOS)
        if let words = compiledSearch.root {
            loadMoreRootMatches(words, amount: nil)
            return
        }
        #endif
        let query = compiledSearch.exact
        let scope = searchScope
        let descending = searchListsDescending
        ayahLoadMoreTask = Task {
            let allHits = await fetchAllHitsOffMain(query: query, scope: scope, descending: descending)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard query == compiledSearch.exact, compiledSearch.root == nil, scope == searchScope,
                      descending == searchListsDescending else { return }
                verseHits = dedupedHits(allHits)
                hasMoreHits = false
            }
        }
    }

    private func handleAyahSearchChange(_ txt: String) {
        #if os(iOS)
        // Newly TYPED text starts on the list the reader's preference opens on again.
        // Here and not in the shared path below: a filter change, a "Show more" page and the index
        // landing all re-run the SAME search, and resetting there threw the reader off the tab they
        // had chosen every time they flipped a chip or asked for the next page.
        showKeywordResults = SearchFilterBar.opensOnKeywordResults
        showsAllSearchTopics = false
        showsAllSearchPassages = false
        #endif
        handleAyahSearchChange(txt, debounce: true)
    }

    private func loadMoreAyahMatches(_ amount: Int) {
        ayahLoadMoreTask?.cancel()
        #if os(iOS)
        if let words = compiledSearch.root {
            loadMoreRootMatches(words, amount: amount)
            return
        }
        #endif
        let query = compiledSearch.exact
        let scope = searchScope
        let descending = searchListsDescending
        let offset = verseHits.count

        ayahLoadMoreTask = Task {
            let (moreHits, moreAvail) = await fetchHitsOffMain(query: query, scope: scope, limit: amount, offset: offset,
                                                               descending: descending)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard query == compiledSearch.exact, compiledSearch.root == nil, scope == searchScope,
                      descending == searchListsDescending else { return }
                // Append only entries not already shown - the index can be rebuilt between pages, which
                // shifts offsets and lets a page overlap the last one (duplicate ids crash the List diff).
                let existing = Set(verseHits.map(\.id))
                let fresh = moreHits.filter { !existing.contains($0.id) }
                verseHits.append(contentsOf: fresh)
                hasMoreHits = moreAvail
                // Only the FIRST page prewarmed its highlight folds; later pages paid the fold during
                // scrolling, on first render of each new row.
                prewarmHighlightCaches(for: fresh)
            }
        }
    }

    private func handleAyahSearchChange(_ txt: String, debounce: Bool) {
        ayahSearchTask?.cancel()
        ayahLoadMoreTask?.cancel()
        // Choose Surah searches surahs only: the ayah index is never built or scanned for it.
        guard !isPicker else { return }

        // The shaping filters are folded into `query` (the exact scan's grammar); the ranked lane
        // gets the plain words, when it can answer them at all; the scope rides beside both.
        let compiled = searchFilters.compile(txt)
        let query = compiled.exact
        let rankedQuery = compiled.ranked
        let scope = searchScope
        let rankedAsked = rankedLimit
        let descending = searchListsDescending

        if quranData.parseSurahCountQuery(from: compiled.navigation) != nil {
            clearAyahSearchState(typed: txt)
            // Its answer is the surah list; there are no ayahs to wait for.
            ayahSearchReturned = true
            return
        }

        // Empty text, a Go To (a place, not text), or the Ayahs section switched off.
        guard !query.isEmpty, searchFilters.shows(.ayahs) else {
            clearAyahSearchState(typed: txt)
            return
        }

        if getSurahAndAyah(from: compiled.navigation).surah != nil {
            clearAyahSearchState(typed: txt)
            return
        }

        // A query that arrived without the field ever gaining focus (a handed-off search, a debug arg)
        // still needs the index; `.onChange(of: isVerseSearchReady)` re-runs this once it lands.
        quranData.ensureVerseSearchIndex()
        guard quranData.isVerseSearchReady else {
            clearAyahSearchState(typed: txt)
            return
        }

        // Letters typed over the browsing page wait for nothing: there is no list on screen to spare, and
        // the page is only held until this answers (`holdsBrowsePage`), half a second at the most.
        let debounce = debounce && searchPageShown
        if !searchPageShown, searchHoldTask == nil {
            searchHoldTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 500_000_000)
                guard !Task.isCancelled else { return }
                searchHoldTask = nil
                searchPageShown = true
            }
        }

        #if os(iOS)
        // Match: Root has one engine for both orders, in place of the scan and the ranked lane.
        if let words = compiled.root {
            runRootSearch(words, compiled: compiled, scope: scope, debounce: debounce)
            return
        }
        #endif

        ayahSearchTask = Task {
            if debounce {
                #if os(watchOS)
                try? await Task.sleep(nanoseconds: 400_000_000)
                #else
                try? await Task.sleep(nanoseconds: 150_000_000)
                #endif
            }
            guard !Task.isCancelled else { return }
            let shouldContinue = await MainActor.run {
                query == compiledSearch.exact && scope == searchScope && descending == searchListsDescending
            }
            guard shouldContinue else { return }

            // The ranked lane is asked beside the exact scan, not after it, so the two answers can land in
            // one update. Landing one and then the other took TOP AYAH RESULTS off the page and put it back
            // on every letter, and the whole list jumped up and down with it (Abu, 2026-12-21).
            let lane = AppPerformance.shouldAvoidBroadPrewarm ? nil : rankedQuery.map { words in
                Task { await fetchRankedOffMain(query: words, scope: scope, limit: rankedAsked, descending: descending) }
            }
            await withTaskCancellationHandler {
                let (first, more) = await fetchHitsOffMain(query: query, scope: scope, limit: hitPageSize, offset: 0,
                                                           descending: descending)
                guard !Task.isCancelled else { return }
                // A cold index still builds the lane's own word lists, which takes far longer than the scan:
                // the exact page does not wait for that (Tilawa Guide, Phase 4), and the lane lands by itself.
                let early = await lane?.value(within: 0.3)
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    guard query == compiledSearch.exact, compiledSearch.root == nil, scope == searchScope else { return }
                    // NOT animated - like every other searchText-driven List mutation (see the SearchBar
                    // binding note): the keyword and AI pipelines land in separate passes, and an animated
                    // apply racing another in-flight animated diff is the collection-view assertion crash.
                    prewarmHighlightCaches(for: first)
                    if let ranked = early ?? nil { prewarmHighlightCaches(for: ranked.hits) }
                    verseHits = dedupedHits(first)
                    hasMoreHits = more
                    rankedOutcome = early ?? nil
                    if let early { typedRoots = early }
                    rootRows = nil
                    showSearchPage()
                }
                guard early == nil else { return }
                // The reduced tier runs the lane only where the exact list cannot answer alone: two or
                // more words, or a single word the exact scan found nothing for (a likely typo).
                // Best Match asked for the ranked list by name, so that tier's economy does not apply to it.
                guard let rankedQuery else {
                    #if os(iOS)
                    // A Match rule or a Without the lane cannot read: the switch still wants the roots.
                    await landTypedRoots(for: compiled, scope: scope)
                    #endif
                    return
                }
                // Typed tashkeel is the ranked lane's to answer (`TashkeelRank`), so that tier runs it too.
                if AppPerformance.shouldAvoidBroadPrewarm, !first.isEmpty, rankedAsked == Self.rankedHitLimit,
                   rankedQuery.split(whereSeparator: { $0.isWhitespace }).count < 2,
                   !TashkeelRank.carriesMarks(rankedQuery) { return }
                guard !Task.isCancelled else { return }
                let ranked: QuranRankedSearch.Outcome?
                if let lane {
                    ranked = await lane.value
                } else {
                    ranked = await fetchRankedOffMain(query: rankedQuery, scope: scope, limit: rankedAsked, descending: descending)
                }
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    guard query == compiledSearch.exact, compiledSearch.root == nil, scope == searchScope else { return }
                    if let ranked { prewarmHighlightCaches(for: ranked.hits) }
                    rankedOutcome = ranked
                    typedRoots = ranked
                }
            } onCancel: {
                lane?.cancel()
            }
        }
    }

    private var searchDisplayContext: SearchDisplayContext {
        // The Go To keyword rides in front of the typed text here; operator shaping never does (a
        // surah NAME is not split on `&`). Nothing at all while the browsing page is held.
        let held = holdsBrowsePage
        let navigation = held ? "" : compiledSearch.navigation
        let pageJuzQuery = parsePageJuzQuery(from: navigation)
        let exactMatch = getSurahAndAyah(from: navigation)
        let surahCountQuery = quranData.parseSurahCountQuery(from: navigation)
        var filteredSurahs = quranData.filteredSurahs(for: navigation, countQuery: surahCountQuery)
        // The Match button governs the surah NAMES too, not only the ayahs.
        if surahCountQuery == nil {
            filteredSurahs = quranData.surahs(filteredSurahs, namedBy: navigation, rule: searchFilters.highlightWordRule(for: navigation))
        }
        if let scope = searchScope {
            filteredSurahs = filteredSurahs.filter { scope.contains(surah: $0.id, ayahCount: $0.numberOfAyahs) }
        }
        // The Bookmarks chip alone with nothing typed lists the bookmarks themselves (see
        // `bookmarkSearchSection`): the surahs that happen to hold one are noise above them.
        if searchFilters.libraries == [.bookmarks],
           searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            filteredSurahs = []
        }
        // The route the detail column is keyed on (`quranSelectedDetail`), so a ring can never point at
        // anything but what is on the right.
        let columnDetailRoute = picker.map { QuranRoute.ayahs(surahID: $0.currentSurahID, ayah: nil) }
            ?? (columnLayoutActive ? (selectedRoute ?? defaultDetailRoute) : nil)
        let columnDetailJuz = columnDetailRoute.flatMap { route -> Int? in
            switch route {
            case let .ayahs(surahID, ayah): return quranData.ayah(surah: surahID, ayah: ayah ?? 1)?.juz
            }
        }

        return SearchDisplayContext(
            // Makki, a juz or a surah pick lists its surahs with nothing typed.
            isSearching: (!searchText.isEmpty && !held) || searchFilters.narrowsSurahList,
            favoriteSurahs: Set(settings.favoriteSurahs),
            bookmarkedAyahs: settings.bookmarkedAyahIDs,
            pageJuzQuery: pageJuzQuery,
            juzSurahs: quranData.surahs(inJuz: pageJuzQuery.juz),
            explicitPageOrJuzMode: pageJuzQuery.isExplicitPage || pageJuzQuery.isExplicitJuz || parseDivisionQuery(navigation) != nil,
            pageSearchResult: firstAyahResult(page: pageJuzQuery.page),
            juzSearchResult: firstAyahResult(juz: pageJuzQuery.juz),
            exactMatch: exactMatch,
            isExactAyahReference: exactMatch.surah != nil && exactMatch.ayah != nil,
            surahCountQuery: surahCountQuery,
            filteredSurahs: filteredSurahs,
            canShowMoreAyahHits: hasMoreHits && !verseHits.isEmpty,
            ayahCountDisplayText: {
                if exactMatch.surah != nil && exactMatch.ayah != nil {
                    return SearchResultCount.grouped(1, .ayah, groups: 1, .surah)
                }
                // Match: Root knows how many ayahs there are before they are all loaded.
                if let total = rootRows?.total, compiledSearch.root != nil, !verseHits.isEmpty {
                    return SearchResultCount.grouped(verseHits.count, .ayah,
                        groups: Set(verseHits.map(\.surah)).count, .surah, total: total)
                }
                return SearchResultCount.grouped(verseHits.count, .ayah,
                    groups: Set(verseHits.map(\.surah)).count, .surah,
                    overflow: hasMoreHits && !verseHits.isEmpty)
            }(),
            columnDetailRoute: columnDetailRoute,
            columnDetailJuz: columnDetailJuz
        )
    }
}

private extension Task where Failure == Never {
    /// The value when it is ready inside `seconds`, nil when it is not. The task itself carries on.
    func value(within seconds: Double) async -> Success? {
        await withCheckedContinuation { continuation in
            let first = FirstAnswer(continuation)
            Task<Void, Never> { first.give(await self.value) }
            Task<Void, Never> {
                try? await Task<Never, Never>.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                first.give(nil)
            }
        }
    }
}

/// The value and the clock race; whichever is first answers, and the other is dropped.
private final class FirstAnswer<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Value?, Never>?

    init(_ continuation: CheckedContinuation<Value?, Never>) { self.continuation = continuation }

    func give(_ value: Value?) {
        lock.lock()
        let waiting = continuation
        continuation = nil
        lock.unlock()
        waiting?.resume(returning: value)
    }
}

// MARK: - iOS 26+ Section index for Juz fast-scroll
private extension View {
    @ViewBuilder
    func sectionIndexLabelWhenAvailable(_ label: String) -> some View {
        if #available(iOS 26.0, watchOS 26.0, *) {
            sectionIndexLabel(label.localizedDigits)
        } else {
            self
        }
    }

    @ViewBuilder
    func listSectionIndexVisibilityWhenAvailable(visible: Bool) -> some View {
        if #available(iOS 26.0, watchOS 26.0, *) {
            listSectionIndexVisibility(visible ? .visible : .hidden)
        } else {
            self
        }
    }
}

// `SummaryTileGrid` (the YOUR SUMMARY tiles' grid) lives in Helpers/ViewExtensions.swift, so every
// app that shares the List-row grids it now backs (Al-Adhan has no Quran folder) compiles it.

#Preview {
    AlIslamPreviewContainer(embedInNavigation: false) {
        QuranView()
    }
}
#if os(iOS)
/// The Quran semantic corpus ("quran-en"), shared by the Quran tab's search AND the in-surah reader
/// search - one corpus, one on-disk vector cache, two surfaces.
enum QuranSemanticCorpus {
    static let id = "quran-en"

    /// Positional (surah, ayah) map matching the corpus's build order - mushaf order over the
    /// full Hafs ayah set, independent of the display qiraah so the corpus never rebuilds on a
    /// riwayah switch. Rebuilt cheaply each launch (the vectors themselves load from disk).
    ///
    /// Hafs's 6,236 and no more: with another reading loaded, `Surah.ayahs` has 50 slots of that reading's numbering, empty
    /// here. Counted, they made the shipped vectors fit only the readers who show other readings, and everyone else's phone
    /// built its own on the first question (2026-12-26).
    @MainActor static var ayahMap: [(surah: Int, ayah: Int)] = []

    /// Fingerprint of the bundled Quran source (size + mtime), folded into the corpus version. The
    /// version used to be effectively constant ("en2-6236"), so a translation text CORRECTION shipped
    /// in an app update never invalidated the on-disk vectors - the corrected verse kept its stale
    /// embedding forever. The bundle's file stamp changes exactly when the source does. Stamps
    /// quran.qpk (the only bundled Quran source since the JSON was retired).
    static let sourceStamp: String = {
        guard let url = QuranPackLoader.url("quran"),
              let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? UInt64 else { return "0" }
        let mtime = (attrs[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        return "\(size).\(Int(mtime))"
    }()

    /// Resolve the corpus texts (both bundled translations per ayah, so either's phrasing matches) and
    /// hand them to the engine. No-ops once ready; cheap when the vectors are already on disk.
    /// The corpus version already handed to the engine. `engine.isReady` stays false for the whole
    /// build, and `runAISearch` calls `prepare` on every keystroke, so without this every keystroke
    /// typed during the build re-resolved 6,236 texts on the main actor just to be told "in flight".
    private static var handedOffVersion: String?

    @MainActor
    static func prepare(quranData: QuranData, engine: SemanticSearchEngine) {
        guard !quranData.quran.isEmpty else { return }
        // The capability probe loads a disk-backed NLEmbedding model on first touch. On the full tier
        // the post-reveal schedule has already paid it off-main; on the reduced tier nothing has, so
        // pay it on a background task and come back here rather than loading a model inside a body.
        guard let supported = SemanticSearchEngine.isSupportedIfResolved else {
            Task.detached(priority: .userInitiated) {
                SemanticSearchEngine.prewarmOffMain()
                await MainActor.run { prepare(quranData: quranData, engine: engine) }
            }
            return
        }
        guard supported else { return }
        if ayahMap.isEmpty {
            var map: [(Int, Int)] = []
            map.reserveCapacity(6236)
            for surah in quranData.quran {
                for ayah in surah.ayahs where ayah.existsInQiraah(nil) {
                    map.append((surah.id, ayah.id))
                }
            }
            ayahMap = map
        }
        guard !engine.isReady(id) else { return }
        let version = "en2-\(ayahMap.count)-\(sourceStamp)"
        // A failed build may be retried (the engine drops the id from `failedCorpora` when it does).
        if handedOffVersion == version, !engine.failedCorpora.contains(id) { return }
        let texts = Self.texts(quranData: quranData)
        handedOffVersion = version
        engine.prepare(corpusID: id, version: version, fingerprint: { Self.fingerprint(texts: texts) }, texts: texts)
    }

    /// The corpus texts in `ayahMap` order: both bundled translations per ayah, so either's phrasing
    /// matches a question.
    @MainActor
    static func texts(quranData: QuranData) -> [String] {
        var texts: [String] = []
        texts.reserveCapacity(6236)
        for surah in quranData.quran {
            for ayah in surah.ayahs where ayah.existsInQiraah(nil) {
                texts.append("\(ayah.textEnglishSaheeh) \(ayah.textEnglishMustafa)")
            }
        }
        return texts
    }

    /// What a shipped pack was built from, named without trusting file dates: FNV-1a 64 over every
    /// text in order (about 2 MB, a few milliseconds off the main actor). A translation correction
    /// changes it; a rebuilt bundle with the same texts does not (unlike `sourceStamp`, which is
    /// right for the Caches file and wrong for a pack that ships inside the app).
    static func fingerprint(texts: [String]) -> String {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for text in texts {
            for byte in text.utf8 {
                hash ^= UInt64(byte)
                hash = hash &* 0x0000_0100_0000_01b3
            }
            hash ^= 0x0A
            hash = hash &* 0x0000_0100_0000_01b3
        }
        return "quran-en:\(texts.count):\(String(hash, radix: 16))"
    }
}
#endif

// MARK: - Surah list queries

/// The query grammar behind the Quran tab's surah list, shared with the Choose Surah picker (Abu,
/// 2026-09-07: typing ٥٦ in the picker found nothing; "make sure it has the same searching stuff as
/// Quran view"). One place, so the two never drift again.
extension QuranData {
    /// "> 100 ayahs" / "<= 3 pages": a surah-list filter by size, parsed from the search text.
    struct SurahCountQuery {
        let ayahs: CountFilter?
        let pages: CountFilter?

        var hasAny: Bool { ayahs != nil || pages != nil }
    }

    /// The last page number of the bundled mushaf (≈604), used as the upper bound and the anchor for
    /// "page from the end" (`page -1` → the last page).
    var totalMushafPages: Int {
        surah(114)?.pageEnd ?? 604
    }

    /// Resolve a 1-based positional value that may be written *from the end* with a leading "-".
    /// "5" → 5; "-1" → `count` (the last item); "-2" → `count - 1` … Returns nil outside 1...count.
    /// Accepts Arabic-Indic digits too. Shared by surah / juz / page resolution.
    func resolvePositional(_ valueText: String, count: Int) -> Int? {
        let t = valueText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }

        if t.hasPrefix("-") {
            let v = String(t.dropFirst()).trimmingCharacters(in: .whitespacesAndNewlines)
            guard let n = Int(v) ?? arabicToEnglishNumber(v), (1...count).contains(n) else { return nil }
            return count + 1 - n
        }

        guard let n = Int(t) ?? arabicToEnglishNumber(t), (1...count).contains(n) else { return nil }
        return n
    }

    /// Everything the tab's surah list understands, for one query: a size filter, "surah X" and
    /// "surah -X", a bare "-X" counted from the end, an "X:Y" reference (both surah readings), Arabic-Indic
    /// digits, Makkan / Madinan, and the name search with its transliteration folds.
    func surahListResults(for query: String) -> [Surah] {
        filteredSurahs(for: query, countQuery: parseSurahCountQuery(from: query))
    }

    private func parseCountOperator(_ symbol: String?) -> CountOperator {
        switch symbol {
        case "<": return .lessThan
        case "<=": return .lessThanOrEqual
        case ">": return .greaterThan
        case ">=": return .greaterThanOrEqual
        case "==": return .equal
        default: return .equal
        }
    }

    /// Compiled once: this is reached from a computed property evaluated on every body pass, and
    /// `NSRegularExpression` construction is not cheap enough to redo per render.
    private static let surahCountQueryRegex = try? NSRegularExpression(
        // Not with a number after the unit: "surah 2 ayah 255" names an ayah, it does not ask for the surahs
        // of two ayahs.
        pattern: #"(?:^|\s)(<=|>=|==|<|>)?\s*([0-9٠-٩]+)\s*(ayah|ayahs|aayah|aayahs|ay|page|pages|pg|pgs)\b(?!\s*[0-9٠-٩۰-۹])"#,
        options: [.caseInsensitive]
    )

    func parseSurahCountQuery(from raw: String) -> SurahCountQuery? {
        guard let regex = Self.surahCountQueryRegex else { return nil }

        let nsRange = NSRange(raw.startIndex..<raw.endIndex, in: raw)
        let matches = regex.matches(in: raw, options: [], range: nsRange)
        guard !matches.isEmpty else { return nil }

        var ayahs: QuranData.CountFilter? = nil
        var pages: QuranData.CountFilter? = nil

        for match in matches {
            guard let numberRange = Range(match.range(at: 2), in: raw),
                  let unitRange = Range(match.range(at: 3), in: raw) else { continue }

            let numberToken = String(raw[numberRange])
            let unit = String(raw[unitRange]).lowercased()
            guard let value = Int(numberToken) ?? arabicToEnglishNumber(numberToken), value >= 1 else { continue }

            let opToken: String? = {
                guard let r = Range(match.range(at: 1), in: raw) else { return nil }
                return String(raw[r])
            }()

            let filter = CountFilter(op: parseCountOperator(opToken), value: value)
            if ["ayah", "ayahs", "aayah", "aayahs", "ay"].contains(unit) {
                ayahs = filter
            } else {
                pages = filter
            }
        }

        let query = SurahCountQuery(ayahs: ayahs, pages: pages)
        return query.hasAny ? query : nil
    }

    func filteredSurahs(for query: String, countQuery: SurahCountQuery?) -> [Surah] {
        if let countQuery {
            return surahsMatchingCount(ayahFilter: countQuery.ayahs, pageFilter: countQuery.pages)
        }

        // Accents folded first, so "Sūrah al-Baqarah" takes the "surah X" path below.
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).foldingLatinDiacritics

        // "surah X" / "surah -X": jump straight to one surah (negative counts from the end: "surah -1" →
        // An-Nas). Fall back to a name search on the remainder so "surah baqarah" still works.
        if trimmed.lowercased().hasPrefix("surah ") {
            let valueText = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespacesAndNewlines)
            if let n = resolvePositional(valueText, count: 114), let surah = surah(n) {
                return [surah]
            }
            // "surah 2 ayah 255" is the surah of its reference.
            let reference = Self.referenceText(trimmed)
            return filteredSurahs(query: reference == trimmed ? valueText : reference)
        }

        // A bare leading "-" counts surahs from the end: "-1" → An-Nas (114), "-2" → Al-Falaq … alongside
        // the page/juz candidates from parsePageJuzQuery.
        if trimmed.hasPrefix("-"), let n = resolvePositional(trimmed, count: 114), let surah = surah(n) {
            return [surah]
        }

        // An "X:Y" reference offers BOTH surah readings: "2:50" shows Surah 2 and Surah 50 (Y only when
        // it is itself a valid surah number - "2:280" shows just Surah 2). The exact-ayah 2:50 row still
        // renders separately above.
        let referenceParts = trimmed.split(separator: ":").map { $0.trimmingCharacters(in: .whitespaces) }
        if referenceParts.count == 2,
           let first = Int(referenceParts[0]) ?? arabicToEnglishNumber(referenceParts[0]),
           let second = Int(referenceParts[1]) ?? arabicToEnglishNumber(referenceParts[1]) {
            var results: [Surah] = []
            if (1...114).contains(first), let surah = surah(first) { results.append(surah) }
            if (1...114).contains(second), second != first, let surah = surah(second) { results.append(surah) }
            if !results.isEmpty { return results }
        }

        return filteredSurahs(query: query)
    }
}

#if os(iOS)
/// The `UICollectionView` a SwiftUI List renders into, found by `ListScrollProbe` from inside one of
/// its rows. `ScrollViewReader` scrolls to rows only; this does the one thing it cannot, nudging the
/// list by an exact number of points.
final class ListScrollHolder {
    weak var collectionView: UICollectionView?

    /// The air the list keeps under its bar (`topContentMargin`, iOS 17 and up), which is part of its
    /// top inset. A heading brings its own air, so one that is brought down stops at the bar's edge,
    /// not at the air's.
    private let topMargin: CGFloat

    init(topMargin: CGFloat = 0) {
        if #available(iOS 17.0, *) { self.topMargin = topMargin } else { self.topMargin = 0 }
    }

    /// After a row was scrolled to the top: down by the height of that row's section header, so the
    /// header ("JUZ 30") shows under the bar instead of just above the visible area. `headers` above 1
    /// also brings down the headers of that many empty sections right above it (Khatm's juz grouping,
    /// where juz 2 and 5 hold no surah). A no-op when the list was not found, the row is not the first
    /// of its section, the header already shows, or the reader is scrolling. `reach`: the tallest header
    /// it brings down (a hadith chapter heading with al-Bukhari's long titles runs far past a juz header).
    func revealSectionHeader(headers: Int = 1, animated: Bool = true, reach: CGFloat = 120) {
        // Never while a finger is on the list or it is still coasting: the reader has moved on.
        guard let collectionView, headers > 0,
              !collectionView.isTracking, !collectionView.isDragging, !collectionView.isDecelerating
        else { return }
        let top = collectionView.contentOffset.y + collectionView.adjustedContentInset.top
        // The row AT the top edge below the bar: rows scrolled under the glass bar count as visible,
        // so the first visible index path can be the previous section's last row.
        guard let first = collectionView.indexPathForItem(at: CGPoint(x: collectionView.bounds.midX, y: top + 2)),
              first.item == 0
        else { return }
        var section = first.section
        while section > first.section - (headers - 1), section > 0,
              collectionView.numberOfItems(inSection: section - 1) == 0 {
            section -= 1
        }
        guard let header = collectionView.layoutAttributesForSupplementaryElement(
            ofKind: UICollectionView.elementKindSectionHeader, at: IndexPath(item: 0, section: section))
        else { return }
        // Only when the header sits just above the top edge (the jump's landing), never further.
        guard header.frame.maxY <= top + 2, top - header.frame.minY < reach * CGFloat(headers) else { return }
        let target = max(-collectionView.adjustedContentInset.top,
                         header.frame.minY + topMargin - collectionView.adjustedContentInset.top - 4)
        collectionView.setContentOffset(CGPoint(x: collectionView.contentOffset.x, y: target), animated: animated)
    }

    /// Set by a list whose headings are ROWS, not section headers (a hadith chapter's card rows,
    /// `HadithChapterCards`): `revealHeadingAfterLanding` then looks for the heading in the row above.
    var headingsAreRows = false

    /// `revealSectionHeader` for a list whose headings are rows: after a row was scrolled to the top,
    /// down until the heading in the row just above it shows under the bar. The heading is found by
    /// the probe behind it (`ListScrollProbe(marksHeading:)`), so a row that only holds the gap
    /// between two cards, or another card, is never brought down. `inset`: how far above the heading
    /// its header's own top edge would be, so the landing matches a section header's. A no-op when the
    /// row above holds no heading, the heading already shows, or the reader is scrolling.
    ///
    /// False when the list could not answer yet: it is in no window, or the row above has not built
    /// its probe (a page that is still arriving; `revealHeadingAfterLanding` asks again). True once
    /// there is nothing to wait for, whether or not anything moved.
    @discardableResult
    func revealHeadingRow(animated: Bool = true, reach: CGFloat = 120, inset: CGFloat = 0) -> Bool {
        guard let collectionView, collectionView.window != nil else { return false }
        // Never while a finger is on the list or it is still coasting: the reader has moved on.
        guard !collectionView.isTracking, !collectionView.isDragging, !collectionView.isDecelerating
        else { return true }
        let top = collectionView.contentOffset.y + collectionView.adjustedContentInset.top
        guard let first = collectionView.indexPathForItem(at: CGPoint(x: collectionView.bounds.midX, y: top + 2))
        else { return false }
        guard first.item > 0 else { return true }
        guard let cell = collectionView.cellForItem(at: IndexPath(item: first.item - 1, section: first.section)),
              let probe = Self.headingProbe(in: cell)
        else { return false }
        let heading = probe.convert(probe.bounds, to: collectionView)
        // Only when the heading sits just above the top edge (the jump's landing), never further.
        guard cell.frame.maxY <= top + 2, top - heading.minY < reach else { return true }
        let target = max(-collectionView.adjustedContentInset.top,
                         heading.minY - inset + topMargin - collectionView.adjustedContentInset.top - 4)
        collectionView.setContentOffset(CGPoint(x: collectionView.contentOffset.x, y: target), animated: animated)
        return true
    }

    /// A landing's jump and its heading in the same frame. `scrollTo` on a List is applied in the
    /// List's next update, not where it is called, and the heading used to come down a tenth of a
    /// second after the last jump: the reader saw the row land at the top, then the whole list slide
    /// down under the heading (Abu, 2026-12-14: a searched hadith "opens then scrolls down a little
    /// after the chapter heading spawns in"). So, straight after a jump: lay the window out now,
    /// which applies the jump and builds the rows it brings on screen, then bring the heading down,
    /// all before anything is drawn. False when the list could not answer yet (in no window, or the
    /// row above not built), which leaves it to `revealHeadingAfterLanding`.
    @discardableResult
    func landNow(reach: CGFloat, rowInset: CGFloat) -> Bool {
        guard let collectionView, let window = collectionView.window else { return false }
        // Measured 2026-12-14 (al-Bukhari 4581 from the tab's search): the offset moves from the top
        // of the chapter to the hadith inside this call, and the heading comes down on the next line.
        window.layoutIfNeeded()
        guard headingsAreRows else {
            revealSectionHeader(animated: false, reach: reach)
            return true
        }
        return revealHeadingRow(animated: false, reach: reach, inset: rowInset)
    }

    /// A landing's reveal: a row was just jumped to the top, and its heading is brought down
    /// (not animated). `stillWanted`: false once the landing is off (a search began).
    ///
    /// Section headers are asked twice, as they always were: on a cold start the List can still be
    /// measuring the header at the first try, and the second is a no-op once the header shows.
    ///
    /// Headings that are rows are asked until the list can answer. `revealHeadingRow` finds the
    /// heading by a view inside its row, and a list that is in no window has built none. That is
    /// where a chapter opened by the launch itself lands: the tab walk behind the launch screen has
    /// its tab out of the window for about a second (measured 2026-12-14: both timed tries ran in
    /// that second, found nothing, and the landing came to rest with the heading under the bar, every
    /// time; with the walk off, never). So: a tenth of a second apart, for ten seconds at most, and
    /// for one second once the list is in a window, after which a row with no heading has none (the
    /// landing itself missed). Then once more a beat later, the second try a section header gets.
    func revealHeadingAfterLanding(reach: CGFloat, rowInset: CGFloat, stillWanted: @escaping () -> Bool) {
        guard headingsAreRows else {
            for delay in [0.1, 0.45] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                    guard stillWanted() else { return }
                    self?.revealSectionHeader(animated: false, reach: reach)
                }
            }
            return
        }
        askForHeadingRow(left: 100, shown: 0, reach: reach, inset: rowInset, stillWanted: stillWanted)
    }

    private func askForHeadingRow(left: Int, shown: Int, reach: CGFloat, inset: CGFloat,
                                  stillWanted: @escaping () -> Bool) {
        guard left > 0, shown < 10 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            guard let self, stillWanted() else { return }
            if self.revealHeadingRow(animated: false, reach: reach, inset: inset) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                    guard stillWanted() else { return }
                    self?.revealHeadingRow(animated: false, reach: reach, inset: inset)
                }
            } else {
                let inWindow = self.collectionView?.window != nil
                self.askForHeadingRow(left: left - 1, shown: shown + (inWindow ? 1 : 0), reach: reach,
                                      inset: inset, stillWanted: stillWanted)
            }
        }
    }

    private static func headingProbe(in view: UIView) -> ListScrollProbe.ProbeView? {
        if let probe = view as? ListScrollProbe.ProbeView, probe.marksHeading { return probe }
        for subview in view.subviews {
            if let found = headingProbe(in: subview) { return found }
        }
        return nil
    }
}

/// A zero-size view that hands its enclosing List's collection view to `holder` once it is in a window.
/// `marksHeading`: it stands behind a heading that is a row of the list (`revealHeadingRow`).
struct ListScrollProbe: UIViewRepresentable {
    let holder: ListScrollHolder
    var marksHeading = false

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.holder = holder
        view.marksHeading = marksHeading
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ uiView: ProbeView, context: Context) {
        uiView.holder = holder
        uiView.marksHeading = marksHeading
    }

    final class ProbeView: UIView {
        weak var holder: ListScrollHolder?
        var marksHeading = false

        override func didMoveToWindow() {
            super.didMoveToWindow()
            var ancestor = superview
            while let view = ancestor {
                if let collectionView = view as? UICollectionView {
                    holder?.collectionView = collectionView
                    return
                }
                ancestor = view.superview
            }
        }
    }
}
#endif


#if os(iOS)
/// `.clipped()` applied only in the stacked layout - see `bottomControlRows`.
private struct ClipWhenStacked: ViewModifier {
    let stacked: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if stacked { content.clipped() } else { content }
    }
}
#endif

// MARK: - Dismiss without the dependency

/// The environment's `dismiss`, kept where calling it costs nothing. A view that declares
/// `@Environment(\.dismiss)` depends on the presentation state around it, and SwiftUI runs its body
/// again whenever a sheet is presented or dismissed anywhere over the same root: with that on
/// `QuranView`, opening Islam Settings from the Islam tab ran the whole Quran tab's body, and closing
/// it ran it twice (`-renderCounter`, 2026-11-25). The Quran tab calls `dismiss` in one place, the
/// Choose Surah sheet's pick, so the dependency sits on `DismissCapture`, a view with nothing to draw,
/// and the tab holds this handle to it.
final class DismissHandle {
    fileprivate var action: () -> Void = {}

    func callAsFunction() { action() }
}

private struct DismissCapture: View {
    @Environment(\.dismiss) private var dismiss
    let handle: DismissHandle

    var body: some View {
        // Kept current on every evaluation: the action belongs to the presentation this view is in.
        handle.action = { dismiss() }
        return Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Keeps `handle` pointed at this view's `dismiss`, from a background that draws nothing.
    func capturingDismiss(into handle: DismissHandle) -> some View {
        background(DismissCapture(handle: handle))
    }
}
