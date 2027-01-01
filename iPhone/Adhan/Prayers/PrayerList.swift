import SwiftUI

/// The prayer-times section. It reads as one block of color, so every tint in here is the accent's *second*
/// color (`accent2`) - the date/location/sky section above it stays on the first. For a one-color accent the
/// two are the same color and this looks exactly as it always did.
struct PrayerList: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var prayerTracker = PrayerTracker.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Prayer times and the location publish from `LiveState`, not `Settings` (see its comment).
    @ObservedObject private var live = LiveState.shared
    @Environment(\.scenePhase) private var scenePhase
    // The HIGHLIGHT slice of the scrubber, not the scrubber itself: `ScrubHighlight` publishes only when
    // the prayer under the thumb changes (a handful of times per drag). Observing `DayScrubber` here made
    // every touch-move of the sun rebuild this whole section - list, sorts and all - ~60×/second.
    @ObservedObject private var scrubHighlight = ScrubHighlight.shared
    @Environment(\.appearance) private var appearance
    /// Light or dark as resolved for this screen (Sepia and pale custom backgrounds are light), for
    /// `tileTextAccent`.
    @Environment(\.colorScheme) private var colorScheme
    /// At the accessibility text sizes the footer's side-by-side controls stack instead of truncating
    /// ("Optiona...", and a "Showing prayers for" squeezed to one letter per line).
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    // The calendar day this view last considered "today". Used to detect a rollover that happened while the
    // app was suspended so a stale `selectedDate` doesn't spuriously trigger the TODAY comparison on reopen.
    @State private var lastActiveDay = Calendar.current.startOfDay(for: Date())

    @State private var expandedPrayerKey: String?
    /// Presents Adhan settings landed on the Traveling Mode screen - the footer's exit from Qasr mode.
    @State private var showTravelingModeSettings = false
    /// Presents How Traveling Mode Works - the footer's Learn More.
    @State private var showTravelingExplainer = false
    @State private var animatingBellPrayerName: String?
    @State private var bellAnimationActive = false
    @State private var selectedDate = Date()
    // Off by default: the TODAY comparison doubles the section's height, so it is opt-in per viewing
    // via the footer button rather than something every date change re-imposes.
    @State private var compareToday = false
    #if os(iOS)
    @State private var choosesDay = false
    #endif
    @State private var showOptionalPrayerToggles = false
    @State private var showRakaahGuide = false

    #if os(iOS)
    /// The moment the clock-change notice is judged at: now, or the day `-adhanToday` names (DEBUG).
    private var clockNow: Date {
        #if DEBUG
        if let today = AdhanDebugClock.today { return today }
        #endif
        return Date()
    }
    #endif

    // New storage key (V2) so every existing user is reset to the new Tiles default, regardless of what
    // they had saved under the old "prayerDisplayMode" key.
    @AppStorage("prayerDisplayModeV2") private var prayerDisplayModeRawValue: String = PrayerDisplayMode.standard.rawValue

    /// Two tile boards since 2026-10-28 (Abu: "add a second tiles option. First tiles option is the old
    /// tiles option we have. Second is the one that we have now"): Tiles is the glass board 4.6.5
    /// shipped, so everyone on the default keeps what they had; Centered Tiles is the welled board
    /// Tiles wore from 2026-10-26.
    enum PrayerDisplayMode: String, CaseIterable, Identifiable {
        case tiles = "Prayer Tiles"
        case centeredTiles = "Prayer Centered Tiles"
        case grid = "Prayer Grid"
        case list = "Prayer List"
        case split = "Prayer Split"
        /// Name over icon over time: up to six on one line, more on two even lines (`rowContent`).
        case row = "Prayer Row"

        var id: String { rawValue }

        /// The layout before anyone picks one: Compact Rows, every prayer on one line (Abu,
        /// 2026-12-14: "Make the new prayer list thing the default so by default it's one row"). It
        /// was Glass Cards. Since 2026-12-19 everyone was moved to it once, whatever they had chosen
        /// (`Settings.adoptSkyAndCompactRowsOnce`); a layout chosen after that is kept.
        static let standard: PrayerDisplayMode = .row

        /// One short word each, so the lit one in the ⋯ More menu holds its whole name
        /// (`MenuRowTitle.choiceRows`): they were "Glass Cards", "Two Columns", "Compact Rows".
        var displayName: String {
            switch self {
            case .tiles: return String(localized: "prayerLayout.glass", defaultValue: "Glass", comment: "A prayer times layout: cards of glass. One short word.")
            case .centeredTiles: return String(localized: "prayerLayout.filled", defaultValue: "Filled", comment: "A prayer times layout: cards with a filled ground. One short word.")
            case .grid: return String(localized: "prayerLayout.grid", defaultValue: "Grid", comment: "A prayer times layout: a plain grid. One short word.")
            case .list: return String(localized: "List")
            case .split: return String(localized: "prayerLayout.columns", defaultValue: "Columns", comment: "A prayer times layout: two columns. One short word.")
            case .row: return String(localized: "Compact")
            }
        }

        /// The glyph beside each layout in the Adhan tab's ⋯ More menu (`AdhanView.adhanMoreItems`).
        /// Not `square.grid.2x2.fill`: that symbol's name stood in for a menu item's title under
        /// VoiceOver once.
        var menuSymbol: String {
            switch self {
            case .tiles: return "square.grid.2x2"
            case .centeredTiles: return "rectangle.grid.2x2"
            case .grid: return "tablecells"
            case .list: return "list.bullet"
            case .split: return "rectangle.split.2x1"
            case .row: return "rectangle.split.3x1"
            }
        }

        /// The layouts whose rows or tiles carry the notification bell, so an opened prayer's detail
        /// does not draw a second one.
        var drawsCellBells: Bool {
            switch self {
            case .tiles, .centeredTiles, .list: return true
            case .grid, .split, .row: return false
            }
        }
    }

    private var prayerDisplayMode: PrayerDisplayMode {
        #if os(watchOS)
        // The watch only has room for the compact tile grid, and its display-mode picker is hidden, so
        // always render tiles regardless of the stored (iPhone-set) preference.
        return .tiles
        #else
        return PrayerDisplayMode(rawValue: prayerDisplayModeRawValue) ?? .standard
        #endif
    }

    private static let selectedDateHeaderFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()

    private func expansionKey(for prayer: Prayer) -> String {
        prayer.stableDisplayID
    }

    private func listDisplayName(for prayer: Prayer) -> String {
        prayer.displayName
    }

    /// The tracker's answer for a prayer on the day the list is showing, for the dot beside its name
    /// (Abu, 2026-09-25). Nil for anything the tracker does not record (Shurooq, the optional
    /// prayers), and on the watch, whose tiles have no room for it.
    private func trackerMark(for prayer: Prayer) -> PrayerMark? {
        #if os(iOS)
        guard Settings.trackablePrayerNames.contains(prayer.nameTransliteration) else { return nil }
        // The day the list is showing, not the civil day of the prayer's time: a summer Isha past
        // midnight belongs to the list it is on, which is where the tracker's Day view files it.
        return settings.prayerMark(for: prayer.nameTransliteration, on: selectedDate)
        #else
        return nil
        #endif
    }

    /// Whether this platform's rows and tiles draw the notification bell.
    private static var drawsBells: Bool {
        #if os(iOS)
        return true
        #else
        return false
        #endif
    }

    /// The VoiceOver element for one prayer row or tile (see `PrayerAccessibility`). `name` is what the
    /// layout prints (the tiles use the short name, the list the full one).
    private func prayerAccessibility(for prayer: Prayer, name: String, isCurrent: Bool,
                                     mark: PrayerMark?, showsBell: Bool) -> PrayerAccessibility {
        let bell: Settings.PrayerNotificationMode? = showsBell ? settings.notificationMode(for: prayer) : nil
        let isExpanded = expandedPrayerKey == expansionKey(for: prayer)
        var states: [String] = []
        if isCurrent { states.append(String(localized: "current prayer")) }
        if let mark { states.append(Self.spokenMark(mark)) }
        if let bell { states.append(bell.spokenState) }
        if isExpanded { states.append(String(localized: "expanded")) }
        return PrayerAccessibility(
            label: "\(name), \(ClockFormat.spoken(prayer.time))",
            value: states.joined(separator: ", "),
            isExpanded: isExpanded,
            bellMode: bell,
            toggle: { togglePrayerExpansion(for: prayer) },
            setBell: { mode in
                settings.hapticFeedback()
                settings.setNotificationMode(mode, for: prayer)
            }
        )
    }

    /// The tracker's mark in words (the dot beside the name is colour only).
    private static func spokenMark(_ mark: PrayerMark) -> String {
        switch mark {
        case .onTime: return String(localized: "prayed on time")
        case .late: return String(localized: "prayed late")
        case .missed: return String(localized: "missed")
        }
    }

    private func togglePrayerExpansion(for prayer: Prayer, animated: Bool = true) {
        let prayerKey = expansionKey(for: prayer)
        settings.hapticFeedback()
        let update = {
            expandedPrayerKey = expandedPrayerKey == prayerKey ? nil : prayerKey
        }
        if animated {
            withAnimation {
                update()
            }
        } else {
            update()
        }
    }

    private func mergedWithOptional(_ base: [Prayer], for date: Date) -> [Prayer] {
        settings.prayersIncludingOptional(base, for: date)
    }

    /// "View Full Prayers" while traveling. Settings-backed (not view `@State`) so the COUNTDOWN and the
    /// sky card's current/next columns follow the same choice - `prayerBoundaryTimeline` reads it. Only
    /// meaningful while traveling; the guards below reset it whenever traveling mode flips.
    private var fullPrayers: Bool { settings.travelingMode && settings.travelingShowFullPrayers }

    /// True when the user has picked a day other than today. Derived from `selectedDate` so the
    /// comparison UI stays in sync without any imperative state to keep updated.
    private var isShowingDifferentDay: Bool {
        !Calendar.current.isDate(selectedDate, inSameDayAs: Date())
    }

    /// Prayer times for an arbitrary day, computed on demand. Today reuses the already-fetched
    /// `live.prayers`; any other day is generated directly (the generator is cached and fast).
    /// Computing this purely from `date` - instead of relying on `onChange` to populate published
    /// state - is what makes selecting a different day reliably refresh every display mode.
    private func prayers(for date: Date) -> [Prayer] {
        if Calendar.current.isDate(date, inSameDayAs: Date()), let prayers = live.prayers {
            let base = fullPrayers ? prayers.fullPrayers : prayers.prayers
            return mergedWithOptional(base, for: prayers.day)
        }

        let base = settings.getPrayerTimes(for: date, fullPrayers: fullPrayers) ?? []
        return mergedWithOptional(base, for: date)
    }

    private var displayedPrayers: [Prayer] {
        prayers(for: selectedDate)
    }

    private var todayPrayers: [Prayer] {
        prayers(for: Date())
    }

    var body: some View {
        let _ = RenderCounter.hit("PrayerList")
        let _ = ChangePrinter.hit(Self.self)
        if live.prayers != nil {
            prayerListSection
                #if DEBUG
                // `-expandPrayer <name>`: that prayer opened on today's list, for screenshots of the
                // expanded detail (there is no tap tooling for the simulator).
                .onAppear {
                    let args = ProcessInfo.processInfo.arguments
                    guard let i = args.firstIndex(of: "-expandPrayer"), args.indices.contains(i + 1),
                          let prayer = displayedPrayers.first(where: { $0.nameTransliteration == args[i + 1] })
                    else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                        expandedPrayerKey = expansionKey(for: prayer)
                    }
                }
                #endif
        }
    }

    private var prayerListSection: some View {
        #if os(watchOS)
        // No header on the watch: six prayer names with their times say what they are, and the title
        // line was a tile row's worth of the first screen.
        prayerListSection(header: EmptyView())
        #else
        prayerListSection(header: sectionHeader)
        #endif
    }

    private func prayerListSection<Header: View>(header: Header) -> some View {
        Section(header: header) {
            prayerContentStack
        }
        // On the section, not on the date footer it used to sit on: that footer went
        // the moment the list is back on today, in the same update, so a Back to Today could leave the
        // sky's moon previewing the other night (2026-10-10).
        .onChange(of: selectedDate) { newDate in
            settings.hapticFeedback()
            // Let the sky card's moon preview the picked night's phase (nil = back to the live moon).
            let isToday = Calendar.current.isDate(newDate, inSameDayAs: Date())
            SelectedDayPreview.shared.update(isToday ? nil : newDate)
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active { resetToTodayIfDayChanged() }
        }
        // Foundation can post the day change off main; the handler writes @State inside withAnimation.
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: DispatchQueue.main)) { _ in
            resetToTodayIfDayChanged()
        }
    }

    /// Snaps `selectedDate` back to today when the calendar day has actually rolled over since we last saw
    /// it - e.g. the app was suspended overnight and reopened. Without this, the stale `selectedDate` (still
    /// on the previous day) makes `isShowingDifferentDay` true and the "TODAY vs that day" comparison block
    /// renders on reopen. Guarded on an actual day change, so a day the user deliberately picked earlier the
    /// same session (background → foreground within one day) is left untouched.
    private func resetToTodayIfDayChanged() {
        let currentDay = Calendar.current.startOfDay(for: Date())
        guard currentDay != lastActiveDay else { return }
        lastActiveDay = currentDay
        if isShowingDifferentDay {
            withAnimation {
                selectedDate = Date()
                compareToday = false
            }
        }
        // The stored `prayers` object still carries YESTERDAY's date (and times). `currentPrayer` heals
        // itself via the countdown's boundary timeline, but the displayed list served `live.prayers`
        // as "today" until the app was next backgrounded and reopened - an app left foregrounded past
        // midnight showed yesterday's times all night. The fetch's own `staleDate` check makes this a
        // no-op whenever the stored day is somehow already correct.
        settings.fetchPrayerTimes()
    }

    @ViewBuilder
    private var prayerContentStack: some View {
        #if os(iOS)
        if showsDayStepper {
            dateSelectionFooter
        }
        #endif

        if isShowingDifferentDay && compareToday {
            prayerGroupHeader(String(localized: "TODAY"))
            prayerModeContent(prayers: todayPrayers, isComparisonBaseline: true)
                .opacity(0.45)

            prayerGroupHeader(selectedDateHeaderText)
        }

        // The selected day only highlights a "current" prayer when it is actually today; on any other
        // day the concept doesn't apply, so render its prayers in the neutral primary color.
        prayerModeContent(prayers: displayedPrayers, highlightsCurrent: !isShowingDifferentDay)
        #if os(iOS)
        // A clock change within the week (daylight saving), right under the times it moves: today's
        // list only, since "today" and "tomorrow" are said from the live day (see ClockChangeNotice.swift).
        if !isShowingDifferentDay, let change = ClockChange.next(after: clockNow) {
            ClockChangeFooter(change: change, now: clockNow)
        }
        // What "Pause for Today" has quieted, and Resume (`NotificationPauseFooter`).
        if !isShowingDifferentDay {
            NotificationPauseFooter()
        }
        #endif
        #if os(iOS)
        travelModeFooter
        #endif
        optionalPrayersFooter
    }

    /// Lets the optional/extra prayers (Duha, Islamic Midnight, Last Third) be shown or hidden right from
    /// the prayer page, so toggling them no longer means a trip into Settings. These bind to the same
    /// persisted settings used elsewhere - this is just a more discoverable entry point.
    @ViewBuilder
    private var optionalPrayersFooter: some View {
        #if os(iOS)
        // Everything lives in one VStack so it's a single list row - no internal separators to fight with.
        // The row's own bottom separator is hidden so the button reads as a clean standalone pill.
        VStack(spacing: 18) {
            // Hand-drawn dividers top and bottom (the real list separators are hidden) so both ends match.
            // The VStack spacing gives them breathing room from the button/content, while the negative
            // outer padding pulls them close to the neighboring rows above and below.
            Divider()

            // Both disclosures share one line - two half-width pills instead of two stacked full-width ones.
            CardButtonRow {
                footerActionButton(String(localized: "Optional Times"), isExpanded: showOptionalPrayerToggles) {
                    showOptionalPrayerToggles.toggle()
                }

                footerActionButton(String(localized: "Rakaah Guide"), isExpanded: showRakaahGuide) {
                    showRakaahGuide.toggle()
                }
            }

            if showOptionalPrayerToggles {
                VStack(spacing: 10) {
                    optionalPrayerToggle("Duhaa".prayerDisplay, isOn: $adhanSettings.showDuha)
                    optionalPrayerToggle(String(localized: "Islamic Midnight"), isOn: $adhanSettings.showIslamicMidnight)
                    optionalPrayerToggle(String(localized: "Last Third of the Night"), isOn: $adhanSettings.showLastThird)
                }

                // The widgets count down to the ones switched on, unless Include Optional Prayers in
                // Widgets is off (Settings.nextIncludesOptionalPrayers); they never list them.
                Text(adhanSettings.nextIncludesOptionalPrayers
                     ? String(localized: "Widgets and Apple Watch count down to the ones you turn on.")
                     : String(localized: "Widgets and Apple Watch skip these while Include Optional Prayers in Widgets is off."))
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if showRakaahGuide {
                RakaahGuideTable()
            }

            Divider()
        }
        .padding(.vertical, -12)
        .listRowSeparator(.hidden)
        #endif
    }

    private func optionalPrayerToggle(_ label: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn.animation(.easeInOut)) {
            Text(label)
        }
        .tint(settings.adhanInk(.now))
        .padding(.vertical, 4)
        .onChange(of: isOn.wrappedValue) { _ in settings.hapticFeedback() }
    }

    #if os(iOS)
    /// The day stepper, once asked for from the header's calendar, and for as long as another day is on
    /// screen, so the list is never left unexplained. It stood under the times on every visit until
    /// 2026-12-22, for something done now and then.
    private var showsDayStepper: Bool { choosesDay || isShowingDifferentDay }

    /// The header's calendar: brings the day stepper in over the times, and puts it away again.
    private var dayButton: some View {
        Image(systemName: "calendar")
            .font(.caption2.weight(.semibold))
            .foregroundColor(showsDayStepper ? settings.adhanInk(.now) : settings.adhanInk(.words))
            .frame(width: SectionPillHeader.pillHeight, height: SectionPillHeader.pillHeight)
            .contentSurface(circle: true)
            .onTapGesture {
                settings.hapticFeedback()
                withAnimation(.easeInOut) {
                    if showsDayStepper {
                        choosesDay = false
                        compareToday = false
                        if isShowingDifferentDay { selectedDate = Date() }
                    } else {
                        choosesDay = true
                    }
                }
            }
            .accessibilityLabel(Text("Another Day", comment: "Button that shows a day picker over the prayer times"))
            .accessibilityValue(showsDayStepper ? String(localized: "Expanded") : String(localized: "Collapsed"))
            .accessibilityRemoveTraits(.isImage)
            .accessibilityAddTraits(.isButton)
    }

    /// The color of what is on now: the prayer lit in the list, which follows a sun being dragged.
    private var nowInk: Color { settings.adhanInk(currentPrayerName.map { .prayer($0) } ?? .now) }
    #else
    private var nowInk: Color { settings.accentColor.color }
    #endif

    private var selectedDateHeaderText: String {
        Self.selectedDateHeaderFormatter.string(from: selectedDate).localizedUppercase
    }

    private func prayerGroupHeader(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The header is the title and, while traveling, the qasr badge. The layout picker (TILES / GRID /
    /// LIST / SPLIT) that sat at its trailing edge moved into the tab's ⋯ More menu on 2026-10-11, in
    /// both modes (`AdhanView.adhanMoreItems`; Abu: "remove it from where it was originally"), and
    /// Settings > Prayer Settings keeps its Prayer Times Layout row.
    private var sectionHeader: some View {
        HStack {
            SectionIconHeader(String(localized: "PRAYER TIMES"), icon: "clock.fill")

            #if os(iOS)
            // The combined list labels itself, so a reader who scrolled past the banner still knows why.
            if settings.travelingMode {
                QasrHeaderBadge()
            }

            Spacer(minLength: 0)

            dayButton
            #endif
        }
    }

    @ViewBuilder
    private func prayerModeContent(prayers: [Prayer], isComparisonBaseline: Bool = false, highlightsCurrent: Bool = true) -> some View {
        switch prayerDisplayMode {
        case .list:
            listContent(prayers: prayers, isComparisonBaseline: isComparisonBaseline, highlightsCurrent: highlightsCurrent)
        case .grid:
            gridContent(prayers: prayers, isComparisonBaseline: isComparisonBaseline, highlightsCurrent: highlightsCurrent)
        case .split:
            splitContent(prayers: prayers, isComparisonBaseline: isComparisonBaseline, highlightsCurrent: highlightsCurrent)
        case .tiles:
            tilesContent(prayers: prayers, isComparisonBaseline: isComparisonBaseline, highlightsCurrent: highlightsCurrent)
        case .centeredTiles:
            tilesContent(prayers: prayers, centered: true, isComparisonBaseline: isComparisonBaseline,
                         highlightsCurrent: highlightsCurrent)
        case .row:
            rowContent(prayers: prayers, isComparisonBaseline: isComparisonBaseline, highlightsCurrent: highlightsCurrent)
        }
    }

    /// One row of the prayer list: a prayer, or the detail open under the prayer that was tapped.
    private struct ListEntry: Identifiable {
        let prayer: Prayer
        let isDetail: Bool

        var id: String { isDetail ? "detail:" + prayer.stableDisplayID : prayer.stableDisplayID }
    }

    @ViewBuilder
    private func listContent(prayers: [Prayer], isComparisonBaseline: Bool = false, highlightsCurrent: Bool = true) -> some View {
        // The open prayer's detail is a row of the DATA, after its prayer. It used to be an `if`
        // beside the prayer's row inside one ForEach element, so an element was one row or two and
        // the List could only count the rows by building them (see `OneRow`). Opening a prayer now
        // inserts an entry, which the List animates as it did the second row.
        let entries = prayers.flatMap { prayer -> [ListEntry] in
            let row = ListEntry(prayer: prayer, isDetail: false)
            return expandedPrayerKey == expansionKey(for: prayer) ? [row, ListEntry(prayer: prayer, isDetail: true)] : [row]
        }
        ForEach(entries) { entry in
            listRow(for: entry, in: prayers, isComparisonBaseline: isComparisonBaseline, highlightsCurrent: highlightsCurrent)
        }
        .onChange(of: settings.travelingMode) { _ in
            withAnimation {
                settings.travelingShowFullPrayers = false
            }
        }
    }

    private func listRow(for entry: ListEntry, in prayers: [Prayer], isComparisonBaseline: Bool = false, highlightsCurrent: Bool = true) -> some View {
        let prayer = entry.prayer
        let isCurrent = highlightsCurrent && !isComparisonBaseline && isCurrentPrayer(prayer)
        let listIconColor = settings.prayerSymbolInk(prayer)
            ?? (prayer.nameTransliteration == "Shurooq" ? Color.primary : settings.adhanInk(.prayer(prayer.nameTransliteration)))
        let highlight = nowInk.opacity(0.25)

        return OneRow {
            if entry.isDetail {
                expandedPrayerDetailContent(for: prayer, in: prayers)
                    .contentShape(Rectangle())
            } else {
                PrayerListRowCard(
                    prayer: prayer,
                    displayName: listDisplayName(for: prayer),
                    isCurrent: isCurrent,
                    iconColor: listIconColor,
                    highlight: highlight,
                    trackerMark: isComparisonBaseline ? nil : trackerMark(for: prayer),
                    trailingContent: {
                        #if os(iOS)
                        prayerBell(for: prayer, rowColor: .primary)
                        #endif
                    }
                )
                .modifier(prayerAccessibility(
                    for: prayer,
                    name: listDisplayName(for: prayer),
                    isCurrent: isCurrent,
                    mark: isComparisonBaseline ? nil : trackerMark(for: prayer),
                    showsBell: Self.drawsBells
                ))
            }
        }
        // The current prayer fills its whole row. Restated here, on the row the List holds: from
        // inside `OneRow` the card's own `rowWash` never reaches the cell. The detail's row is never
        // washed, and comes out as the plain cell.
        .rowWash(!entry.isDetail && isCurrent ? highlight : nil)
        .onTapGesture {
            togglePrayerExpansion(for: prayer)
        }
    }

    @ViewBuilder
    private func gridContent(prayers: [Prayer], isComparisonBaseline: Bool = false, highlightsCurrent: Bool = true) -> some View {
        // A plain table: the time large under each name, hairlines between, nothing drawn behind a cell but
        // the current one's well, as in Compact Rows and Two Columns (Abu, 2026-12-21: "make simple grid
        // adhan look better"). Filled Cards is the board where every cell has a well.
        let columnCount = prayers.count == 4 ? 2 : 3

        // The board at the reader's text size, or a size or two smaller, all at once; past that a
        // column fewer. Each name used to shrink on its own: at the accessibility sizes "Shurooq" came
        // out half the size of "Fajr" beside it and "Dhuhr" ran off the edge (Abu, 2026-12-10: "it's
        // chopped").
        ShrinkTogether {
            gridBoard(prayers: prayers, columns: columnCount, isComparisonBaseline: isComparisonBaseline,
                      highlightsCurrent: highlightsCurrent)
        } fallback: {
            gridBoard(prayers: prayers, columns: max(columnCount - 1, 1), isComparisonBaseline: isComparisonBaseline,
                      highlightsCurrent: highlightsCurrent)
                // The last resort, drawn whatever its width: a trim rather than a cut word.
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, -12)
        .lineLimit(1)

        expandedPrayerDetail(for: prayers)
    }

    /// The Grid's cells in `columns` equal columns (`SummaryTileGrid`: asked its ideal width, it asks for
    /// the widest cell once per column, which is what `ShrinkTogether` measures).
    private func gridBoard(prayers: [Prayer], columns: Int, isComparisonBaseline: Bool, highlightsCurrent: Bool) -> some View {
        let currentName = currentPrayerName
        let currentIndex = prayers.firstIndex { $0.nameTransliteration == live.currentPrayer?.nameTransliteration }
        let accent = nowInk
        // The current cell's TEXT; its well keeps the plain accent, as on the tiles.
        let textAccent = tileTextAccent(accent)
        // Empty places after the last prayer, so the line over the last row runs the board's whole width.
        let places = (prayers.count + columns - 1) / columns * columns

        // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different height on
        // each self-sizing pass, which iOS 26 traps on.
        return SummaryTileGrid(columns: columns, spacing: 0) {
            ForEach(Array(prayers.enumerated()), id: \.element.stableDisplayID) { index, prayer in
                let color: Color = isComparisonBaseline
                    ? .secondary
                    : (highlightsCurrent ? prayerColor(at: index, currentIndex: currentIndex, accent: textAccent) : .primary)
                let isCurrent = highlightsCurrent && !isComparisonBaseline
                    && (currentName?.contains(prayer.nameTransliteration) ?? false)

                PrayerGridCell(
                    prayer: prayer,
                    color: color,
                    isCurrent: isCurrent,
                    accent: accent,
                    trackerMark: isComparisonBaseline ? nil : trackerMark(for: prayer)
                )
                .modifier(PrayerGridRules(index: index, columns: columns))
                .contentShape(Rectangle())
                .onTapGesture {
                    togglePrayerExpansion(for: prayer)
                }
                .modifier(prayerAccessibility(
                    for: prayer,
                    name: prayer.shortDisplayName,
                    isCurrent: isCurrent,
                    mark: isComparisonBaseline ? nil : trackerMark(for: prayer),
                    showsBell: false
                ))
            }

            ForEach(prayers.count..<max(places, prayers.count), id: \.self) { index in
                Color.clear
                    .frame(maxWidth: .infinity)
                    .frame(height: 1)
                    .frame(maxHeight: .infinity)
                    .modifier(PrayerGridRules(index: index, columns: columns))
                    .accessibilityHidden(true)
            }
        }
    }

    @ViewBuilder
    private func splitContent(prayers: [Prayer], isComparisonBaseline: Bool = false, highlightsCurrent: Bool = true) -> some View {
        // The left column first: an odd day (a traveler's four with midnight) leaves its gap at the foot of
        // the right one, where a list ends. Rounded down, the gap was under the left column.
        let midpoint = (prayers.count + 1) / 2
        let indexed = Array(prayers.enumerated())
        let currentIndex = prayers.firstIndex { $0.nameTransliteration == live.currentPrayer?.nameTransliteration }
        let textAccent = tileTextAccent(nowInk)
        // Traveling's combined names ("Maghrib/Isha") do not fit beside a time in half a row: every
        // row then stacks its time under its name, so the two columns stay even.
        let stacked = prayers.contains { $0.nameTransliteration.contains("/") }

        // The halves side by side at the reader's text size, or a size or two smaller, both at once;
        // past that every row stacks its time under its name. Each name used to shrink on its own and
        // then cut: "Shu... 6:45 AM" beside a full-size "Isha" at the largest standard text size
        // (Abu, 2026-12-10: "it's chopped").
        ShrinkTogether {
            splitBoard(indexed: indexed, midpoint: midpoint, currentIndex: currentIndex, textAccent: textAccent,
                       stacked: stacked, isComparisonBaseline: isComparisonBaseline, highlightsCurrent: highlightsCurrent)
        } fallback: {
            splitBoard(indexed: indexed, midpoint: midpoint, currentIndex: currentIndex, textAccent: textAccent,
                       stacked: true, isComparisonBaseline: isComparisonBaseline, highlightsCurrent: highlightsCurrent)
                // The last resort, drawn whatever its width: a trim rather than a cut word.
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, -8)
        .lineLimit(1)

        expandedPrayerDetail(for: prayers)
    }

    /// The two halves in equal columns (`SummaryTileGrid`: asked its ideal width, it asks for twice the
    /// wider half, which is what `ShrinkTogether` measures), with a neutral hairline between them, not
    /// the accent: the current row's fill is the only color.
    private func splitBoard(indexed: [(offset: Int, element: Prayer)], midpoint: Int, currentIndex: Int?, textAccent: Color,
                            stacked: Bool, isComparisonBaseline: Bool, highlightsCurrent: Bool) -> some View {
        SummaryTileGrid(columns: 2, spacing: 0, columnSpacing: 12.5, alignment: .top) {
            splitColumn(Array(indexed.prefix(midpoint)), currentIndex: currentIndex, textAccent: textAccent,
                        stacked: stacked, isComparisonBaseline: isComparisonBaseline, highlightsCurrent: highlightsCurrent)
            splitColumn(Array(indexed.suffix(indexed.count - midpoint)), currentIndex: currentIndex, textAccent: textAccent,
                        stacked: stacked, isComparisonBaseline: isComparisonBaseline, highlightsCurrent: highlightsCurrent)
        }
        .overlay(
            Rectangle()
                .fill(Color.primary.opacity(0.15))
                .frame(width: 0.5)
                .padding(.vertical, 6)
        )
    }

    /// One half of the Split layout. `column` keeps each prayer's index in the FULL list, so past /
    /// current / upcoming colors match the other layouts.
    private func splitColumn(_ column: [(offset: Int, element: Prayer)], currentIndex: Int?, textAccent: Color,
                             stacked: Bool, isComparisonBaseline: Bool, highlightsCurrent: Bool) -> some View {
        let currentName = currentPrayerName
        let accent = nowInk

        return VStack(spacing: 2) {
            ForEach(column, id: \.element.stableDisplayID) { index, prayer in
                let color: Color = isComparisonBaseline
                    ? .secondary
                    : (highlightsCurrent ? prayerColor(at: index, currentIndex: currentIndex, accent: textAccent) : .primary)
                let isCurrent = highlightsCurrent && !isComparisonBaseline
                    && (currentName?.contains(prayer.nameTransliteration) ?? false)

                SplitPrayerRow(
                    prayer: prayer,
                    color: color,
                    isCurrent: isCurrent,
                    accent: accent,
                    stacked: stacked,
                    trackerMark: isComparisonBaseline ? nil : trackerMark(for: prayer)
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    togglePrayerExpansion(for: prayer)
                }
                .modifier(prayerAccessibility(
                    for: prayer,
                    name: prayer.shortDisplayName,
                    isCurrent: isCurrent,
                    mark: isComparisonBaseline ? nil : trackerMark(for: prayer),
                    showsBell: false
                ))
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }

    /// Compact Rows: every prayer at once, never a scroller (Abu, 2026-12-12: "by default I want it to
    /// show all the prayer times so maybe make it like 6 per row? But then what do we do if 9? How to make
    /// that pretty? 5 and 4?"). Up to six share one line. Seven to twelve (the optional times on) split
    /// into two lines as even as they go, the longer first: 7 = 4 + 3, 8 = 4 + 4, 9 = 5 + 4, so the day
    /// (Fajr to Asr) sits over the evening and the night. Until then the board took as many columns as
    /// fitted, four, and nine came out 4 + 4 + 1 with the last third alone on a third line.
    ///
    /// Each arrangement is tried at the reader's text size, then one and two sizes smaller for the whole
    /// board (`ShrinkTogether`), before a line is added; the last resort is two to a line.
    @ViewBuilder
    private func rowContent(prayers: [Prayer], isComparisonBaseline: Bool = false, highlightsCurrent: Bool = true) -> some View {
        let lines = Self.rowLines(for: prayers.count)
        ShrinkTogether {
            rowBoard(prayers: prayers, lines: lines, isComparisonBaseline: isComparisonBaseline,
                     highlightsCurrent: highlightsCurrent)
        } fallback: {
            ShrinkTogether {
                rowBoard(prayers: prayers, lines: lines + 1, isComparisonBaseline: isComparisonBaseline,
                         highlightsCurrent: highlightsCurrent)
            } fallback: {
                rowBoard(prayers: prayers, lines: (prayers.count + 1) / 2, isComparisonBaseline: isComparisonBaseline,
                         highlightsCurrent: highlightsCurrent)
            }
        }
        // Most of the card's width: six names side by side need it more than the row needs its inset.
        .padding(.horizontal, -12)

        expandedPrayerDetail(for: prayers)
    }

    /// The fewest lines that keep a line to six prayers: one for the five prayers and Shurooq, two once
    /// optional times join them.
    static func rowLines(for count: Int) -> Int {
        max(1, (count + 5) / 6)
    }

    private static let rowCellSpacing: CGFloat = 3

    /// The cells on `lines` even lines, a shorter one centred (`BalancedLinesLayout`). Asked its ideal the
    /// board asks for what its columns need, which is what `ShrinkTogether` measures.
    private func rowBoard(prayers: [Prayer], lines: Int, isComparisonBaseline: Bool,
                          highlightsCurrent: Bool) -> some View {
        OneRow {
            if #available(iOS 16.0, watchOS 9.0, *) {
                BalancedLinesLayout(lines: lines, spacing: Self.rowCellSpacing, lineSpacing: 6) {
                    rowCells(prayers: prayers, isComparisonBaseline: isComparisonBaseline,
                             highlightsCurrent: highlightsCurrent)
                }
            } else {
                SummaryTileGrid(columns: BalancedLinesLayout.counts(prayers.count, lines: lines).max() ?? 1,
                                spacing: 6, columnSpacing: Self.rowCellSpacing) {
                    rowCells(prayers: prayers, isComparisonBaseline: isComparisonBaseline,
                             highlightsCurrent: highlightsCurrent)
                }
            }
        }
    }

    private func rowCells(prayers: [Prayer], isComparisonBaseline: Bool,
                          highlightsCurrent: Bool) -> some View {
        let currentName = currentPrayerName
        let currentIndex = prayers.firstIndex { $0.nameTransliteration == live.currentPrayer?.nameTransliteration }
        let accent = nowInk
        // The current cell's TEXT; its well keeps the plain accent, as on the tiles.
        let textAccent = tileTextAccent(accent)

        return ForEach(Array(prayers.enumerated()), id: \.element.stableDisplayID) { index, prayer in
            let color: Color = isComparisonBaseline
                ? .secondary
                : (highlightsCurrent ? prayerColor(at: index, currentIndex: currentIndex, accent: textAccent) : .primary)
            let isCurrent = highlightsCurrent && !isComparisonBaseline
                && (currentName?.contains(prayer.nameTransliteration) ?? false)

            PrayerRowCell(
                prayer: prayer,
                color: isCurrent ? currentWords(color) : color,
                isCurrent: isCurrent,
                accent: accent,
                trackerMark: isComparisonBaseline ? nil : trackerMark(for: prayer),
                symbolInk: isComparisonBaseline || !highlightsCurrent ? nil
                    : settings.prayerSymbolInk(prayer, dimmed: !isCurrent && (currentIndex.map { index < $0 } ?? true))
            )
            .contentShape(Rectangle())
            .onTapGesture {
                togglePrayerExpansion(for: prayer)
            }
            .modifier(prayerAccessibility(
                for: prayer,
                name: prayer.shortDisplayName,
                isCurrent: isCurrent,
                mark: isComparisonBaseline ? nil : trackerMark(for: prayer),
                showsBell: false
            ))
        }
    }

    /// Both tile boards: `centered` picks the welled cell (Centered Tiles) over the glass one (Tiles).
    /// The grid around them, the colours and the gestures are the same; the watch draws its own tile
    /// either way.
    @ViewBuilder
    private func tilesContent(prayers: [Prayer], centered: Bool = false, isComparisonBaseline: Bool = false,
                              highlightsCurrent: Bool = true) -> some View {
        // Keyed on what is actually RENDERED: the combined Qasr set (4 rows) reads best two-up, but
        // "View Full Prayers" restores the six - which want the normal three columns, not two rows of
        // three stretched tiles with a hole (user rule: full prayers = grid of 3). The watch takes the
        // same three since 2026-12-15 (it was two), which puts the whole day under the countdown on one
        // screen, on every face wide enough for them (`fittedTilesBoard`).
        let columnCount = (settings.travelingMode && !fullPrayers) ? 2 : 3

        fittedTilesBoard(prayers: prayers, centered: centered, columns: columnCount,
                         isComparisonBaseline: isComparisonBaseline, highlightsCurrent: highlightsCurrent)
        #if os(watchOS)
        // The tiles draw their own glass; the List's default row card behind them (plus its side
        // insets) squeezed the grid and read as one chopped slab. Clear it and give the tiles the
        // full row width.
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
        #endif
        .onChange(of: settings.travelingMode) { _ in
            withAnimation { settings.travelingShowFullPrayers = false }
        }
        #if os(watchOS)
        // A sheet on the watch: the sky card and the tiles fill the face, so a detail opened under them
        // opened out of sight.
        .sheet(isPresented: Binding(
            get: { prayers.contains { expansionKey(for: $0) == expandedPrayerKey } },
            set: { shown in if !shown { expandedPrayerKey = nil } }
        )) {
            watchPrayerSheet(for: prayers)
        }
        #endif

        #if os(iOS)
        expandedPrayerDetail(for: prayers)
        #endif
    }

    #if os(watchOS)
    /// The tapped prayer's detail on a page of its own: its name and time, the window it has, its
    /// rakahs, and the hadith its time comes from.
    private func watchPrayerSheet(for prayers: [Prayer]) -> some View {
        ScrollView {
            if let prayer = prayers.first(where: { expansionKey(for: $0) == expandedPrayerKey }) {
                PrayerDetailBlock(
                    prayer: prayer,
                    timeWindowText: timeWindowText(for: prayer, in: prayers),
                    referenceText: prayerReferenceText(for: prayer),
                    headerAccessory: AnyView(
                        Text(ClockFormat.string(prayer.time))
                            .font(.caption2.monospacedDigit().weight(.medium))
                            .fixedSize()
                    )
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }
        }
        .accentWashedBackground()
    }
    #endif

    /// The tile board at a size that fits. On the phone the board takes the reader's text size, or a
    /// size or two smaller, all at once, and past that a column fewer: each name used to shrink on
    /// its own, so at the accessibility sizes "Shurooq" and "Maghrib" came out smaller than "Fajr"
    /// beside them (Abu, 2026-12-10: "it's chopped"). The watch does the same with its own tiles.
    @ViewBuilder
    private func fittedTilesBoard(prayers: [Prayer], centered: Bool, columns: Int, isComparisonBaseline: Bool,
                                  highlightsCurrent: Bool) -> some View {
        ShrinkTogether {
            tilesBoard(prayers: prayers, centered: centered, columns: columns, isComparisonBaseline: isComparisonBaseline,
                       highlightsCurrent: highlightsCurrent)
        } fallback: {
            tilesBoard(prayers: prayers, centered: centered, columns: max(columns - 1, 1),
                       isComparisonBaseline: isComparisonBaseline, highlightsCurrent: highlightsCurrent)
                // The last resort, drawn whatever its width: a trim rather than a cut word.
                .minimumScaleFactor(0.8)
        }
        .lineLimit(1)
    }

    /// Both tile boards in `columns` equal columns (`SummaryTileGrid`: asked its ideal width, it asks
    /// for the widest tile once per column, which is what `ShrinkTogether` measures).
    private func tilesBoard(prayers: [Prayer], centered: Bool, columns: Int, isComparisonBaseline: Bool,
                            highlightsCurrent: Bool) -> some View {
        #if os(watchOS)
        let tileSpacing: CGFloat = WatchScreen.isNarrow ? 3 : 4
        #else
        let tileSpacing: CGFloat = 8
        #endif
        // Once per grid, not per tile: the highlighted prayer, its index in this list and the accent.
        let currentName = currentPrayerName
        let currentIndex = prayers.firstIndex { $0.nameTransliteration == live.currentPrayer?.nameTransliteration }
        let accent = nowInk
        // The current tile's TEXT; its tint and glow keep the plain accent.
        let textAccent = tileTextAccent(accent)

        // Not wrapped in an iOS 26 `GlassEffectContainer`: tried, and it re-rendered the glass tiles
        // flatter and dropped the current tile's glow. The flat pre-26 fill is the win that matters
        // (the A11-A13 devices that stutter never run iOS 26).
        // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different height on
        // each self-sizing pass, which iOS 26 traps on.
        return PrayerTileGrid(columns: columns, spacing: tileSpacing) {
            ForEach(Array(prayers.enumerated()), id: \.element.stableDisplayID) { index, prayer in
                let color: Color = isComparisonBaseline
                    ? .secondary
                    : (highlightsCurrent ? prayerColor(at: index, currentIndex: currentIndex, accent: textAccent) : .primary)
                let isCurrent = highlightsCurrent && !isComparisonBaseline
                    && (currentName?.contains(prayer.nameTransliteration) ?? false)

                tileCell(for: prayer, centered: centered, color: color, isCurrent: isCurrent, accent: accent,
                         isComparisonBaseline: isComparisonBaseline)
                .contentShape(Rectangle())
                .onTapGesture {
                    togglePrayerExpansion(for: prayer)
                }
                .modifier(prayerAccessibility(
                    for: prayer,
                    name: prayer.shortDisplayName,
                    isCurrent: isCurrent,
                    mark: isComparisonBaseline ? nil : trackerMark(for: prayer),
                    showsBell: Self.drawsBells && !isComparisonBaseline
                ))
            }
        }
    }

    /// One tile of either tile board. iOS: `PrayerGlassTile` (Tiles) or `PrayerCenteredTile` (Centered
    /// Tiles), both with the bell. The watch keeps its own tighter stack, the name over the time, which is
    /// what lets six prayers fit a face at a readable size.
    @ViewBuilder
    private func tileCell(for prayer: Prayer, centered: Bool, color: Color, isCurrent: Bool, accent: Color,
                          isComparisonBaseline: Bool) -> some View {
        #if os(watchOS)
        VStack(spacing: 0) {
            Text(prayer.shortDisplayName)
                .font(.footnote.weight(.semibold))

            // AM or PM small after the digits, where the reader's clock has one.
            ClockText(prayer.time, period: .small)
                .font(.caption2.monospacedDigit().weight(.medium))
        }
        .foregroundColor(color)
        // The words keep clear of the tile's edge and its corners (Abu, 2026-12-22: "too squished and
        // chopped"). This is the least it can be: `EvenMarginColumns` shares out the rest.
        .padding(.horizontal, 4)
        .padding(.vertical, WatchScreen.isNarrow ? 2 : 3)
        // As tall as its row: a name that shrinks to fit is shorter than the one beside it.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Only the CURRENT prayer's tile is tinted. The rest are clear, so the one that matters reads
        // at a glance instead of competing with five other filled boxes.
        .contentSurface(
            clear: !isCurrent,
            rectangle: true,
            useColor: isCurrent ? 0.25 : nil,
            customTint: isCurrent ? accent : nil,
            flat: true,
            cornerRadius: 10
        )
        // The soft accent glow lifts the current prayer's tile off the board - the tint said
        // "different", the glow says "now".
        .softShadow(color: isCurrent ? accent.opacity(0.35) : .clear,
                    radius: isCurrent ? 8 : 0, x: 0, y: 2)
        #else
        let mark = isComparisonBaseline ? nil : trackerMark(for: prayer)
        if centered {
            PrayerCenteredTile(prayer: prayer, color: color, isCurrent: isCurrent, accent: accent,
                               trackerMark: mark) {
                if !isComparisonBaseline {
                    prayerBell(for: prayer, rowColor: color)
                }
            }
        } else {
            PrayerGlassTile(prayer: prayer, color: color, isCurrent: isCurrent, accent: accent,
                            trackerMark: mark) {
                if !isComparisonBaseline {
                    prayerBell(for: prayer, rowColor: color)
                }
            }
        }
        #endif
    }

    @ViewBuilder
    private func expandedPrayerDetail(for prayers: [Prayer]) -> some View {
        if let prayer = prayers.first(where: { expansionKey(for: $0) == expandedPrayerKey }) {
            expandedPrayerDetailContent(for: prayer, in: prayers)
            .id(prayer.stableDisplayID)
            .contentShape(Rectangle())
        }
    }

    /// The bell for an opened prayer in the layouts whose rows and tiles draw none of their own.
    private func detailBell(for prayer: Prayer) -> AnyView? {
        #if os(iOS)
        if !prayerDisplayMode.drawsCellBells {
            return AnyView(prayerBell(for: prayer, rowColor: .primary))
        }
        #endif
        return nil
    }

    private func expandedPrayerDetailContent(for prayer: Prayer, in prayers: [Prayer]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // The bell rides in the card's title line, not a column of its own beside the whole card:
            // as a column it narrowed every line under the title, and the rakah counts stopped short
            // of the card's right edge.
            PrayerDetailBlock(
                prayer: prayer,
                timeWindowText: timeWindowText(for: prayer, in: prayers),
                referenceText: prayerReferenceText(for: prayer),
                headerAccessory: detailBell(for: prayer),
                day: prayers,
                windowEnd: nextAfter(prayer, in: prayers)?.time
            )
            .frame(maxWidth: .infinity, alignment: .leading)

            // Mark it from where you opened it (Abu, 2026-09-25): the same three answers the
            // tracker's Day view gives, for this prayer on the day the list is showing.
            #if os(iOS)
            if Settings.trackablePrayerNames.contains(prayer.nameTransliteration) {
                PrayerMarkChooser(prayer: prayer, day: selectedDate)
            }
            #endif
        }
    }

    @ViewBuilder
    private var travelModeFooter: some View {
        if settings.travelingMode {
            VStack {
                #if os(iOS)
                if settings.showsTabSection(.adhanTraveling) {
                    // The card over the list (`TravelingModeBanner`) says what changed, opens the
                    // Traveling Mode page and has Learn More: under the list it is only the list's switch.
                    fullPrayersButton
                } else {
                    Self.travelingModeDescription

                    CardButtonRow {
                        fullPrayersButton

                        // The footer explains Qasr but gave no way OUT of it: turning traveling mode off meant
                        // finding the setting by hand. This lands directly on the Traveling Mode screen.
                        footerActionButton(String(localized: "Travel Settings")) {
                            showTravelingModeSettings = true
                        }
                    }

                    // How Traveling Mode Works, from where the mode shows itself (Abu, 2026-12-09:
                    // "should be a button or something that says learn more and it opens the thing
                    // about it").
                    LearnMoreButton { showTravelingExplainer = true }
                        .sheet(isPresented: $showTravelingExplainer) {
                            SheetNavigationContainer {
                                TravelingModeExplainer(asSheet: true)
                            }
                            .smallMediumSheetPresentation(startLarge: true)
                        }
                }
                #endif

            }
            #if os(iOS)
            .sheet(isPresented: $showTravelingModeSettings) {
                // Traveling Mode IS the sheet's page, there as it slides up (never pushed onto the
                // settings root mid-slide; see AdhanView's settings sheet).
                SheetNavigationContainer {
                    SettingsAdhanView(showNotifications: false, presentedAsSheet: true, standalonePage: .travelingMode)
                }
                .smallMediumSheetPresentation()
            }
            #endif
        }
    }

    #if os(iOS)
    private var fullPrayersButton: some View {
        footerActionButton(fullPrayers ? String(localized: "View Qasr Prayers") : String(localized: "View Full Prayers")) {
            withAnimation { settings.travelingShowFullPrayers.toggle() }
        }
    }
    #endif

    @ViewBuilder
    private var dateSelectionFooter: some View {
        #if os(iOS)
        VStack {
            // At the accessibility sizes the stepper alone is about a row wide, and the label beside it
            // was squeezed to one letter per line: it gets its own line above the stepper there.
            // In Arabic too: a long date in the picker (a Hijri date) left the label beside it a column one
            // word wide. Elsewhere the label sits beside the stepper while it fits there in two lines,
            // and goes above it when it doesn't: at the largest standard size it was squeezed until it
            // broke inside words ("Show- / ing / prayer / s for", 2026-12-10).
            if dynamicTypeSize.isAccessibilitySize || AppLanguage.isArabicScript {
                dateSelectionStacked
            } else if #available(iOS 16.0, *) {
                ViewThatFits(in: .horizontal) {
                    LabelBesideLayout {
                        Text("Showing prayers for")
                        dayStepper
                    }
                    .padding(4)

                    dateSelectionStacked
                }
            } else {
                dateSelectionLine
            }

            if isShowingDifferentDay {
                CardButtonRow {
                    footerActionButton(compareToday ? String(localized: "Hide Comparison") : String(localized: "Compare Today")) {
                        compareToday.toggle()
                    }

                    footerActionButton(String(localized: "Back to Today")) {
                        selectedDate = Date()
                    }
                }
            }
        }
        #endif
    }

    #if os(iOS)
    /// The label above the day stepper, each on its own line.
    private var dateSelectionStacked: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Showing prayers for")
                .fixedSize(horizontal: false, vertical: true)

            dayStepper
                .frame(maxWidth: .infinity)
        }
        .padding(4)
    }

    /// The label beside the day stepper as it was before iOS 16 (Al-Quran and Al-Adhan still ship this
    /// file on iOS 15).
    private var dateSelectionLine: some View {
        HStack(spacing: 8) {
            Text("Showing prayers for")

            Spacer(minLength: 4)

            dayStepper
        }
        .padding(4)
    }
    #endif

    /// The phone's footer under the combined prayers; on the watch the sheet behind the traveling row
    /// (`AdhanView.watchTravelingSheet`).
    static var travelingModeDescription: some View {
        #if os(watchOS)
        // The watch has no home city and never decides traveling mode for itself, so it names
        // neither: mentioning a city it does not measure from, and cannot change, only misleads.
        // Traveling mode is set on the phone (or by hand here on a standalone watch).
        let homeSentence = Settings.shared.shouldScheduleNotificationsLocally
            ? "" : String(localized: "Traveling mode is set in the iPhone app.")
        #else
        // Names the HOME CITY the 48-mile rule measures from, and points at the exact control that
        // changes it - "customize in settings" alone left the reader hunting (user rule).
        let homeCity = Settings.shared.homeLocation?.displayCity.trimmingCharacters(in: .whitespacesAndNewlines)
        let homeSentence = (homeCity?.isEmpty == false)
            ? String(localized: "Your home city is \(homeCity!). You can change it by tapping Travel Settings below.")
            : String(localized: "You can set your home city by tapping Travel Settings below.")
        #endif
        return Text(String(localized: "Traveling mode is on. If you are traveling more than 48 mi from home, you can pray Qasr, where you shorten and combine prayers. \(homeSentence)").localizedDigits)
            .font(.caption)
            .foregroundColor(.secondary)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    #if os(iOS)
    /// The back chevron, the date picker and the forward chevron.
    private var dayStepper: some View {
        HStack(spacing: 8) {
            dayStepButton(systemName: "chevron.backward", byDays: -1)

            DatePicker("Showing prayers for", selection: $selectedDate.animation(.easeInOut), displayedComponents: .date)
                .datePickerStyle(DefaultDatePickerStyle())
                .labelsHidden()

            dayStepButton(systemName: "chevron.forward", byDays: 1)
        }
    }

    /// One of the two chevrons flanking the date picker: steps the shown day backward or forward.
    private func dayStepButton(systemName: String, byDays days: Int) -> some View {
        Button {
            if let stepped = Calendar.current.date(byAdding: .day, value: days, to: selectedDate) {
                withAnimation(.easeInOut) {
                    selectedDate = stepped
                }
            }
        } label: {
            Image(systemName: systemName)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(settings.adhanInk(.words))
                .frame(width: 32, height: 32)
                .conditionalGlassEffect()
        }
        .buttonStyle(.plain)
        // The chevron's own name ("Back", "Forward") says nothing about days.
        .accessibilityLabel(days < 0 ? "Previous Day" : "Next Day")
    }
    #endif

    /// Pass `isExpanded` for buttons that disclose content below: they get a rotating chevron, so the
    /// title can stay short ("Rakaah Guide") instead of carrying a Show/Hide prefix.
    ///
    /// A real `Button`, in the look every button in a card has: VoiceOver hears a button, and a disclosure one
    /// also says whether it is open.
    private func footerActionButton(_ title: String, isExpanded: Bool? = nil, action: @escaping () -> Void) -> some View {
        Button {
            settings.hapticFeedback()
            withAnimation {
                action()
            }
        } label: {
            HStack(spacing: 5) {
                Text(title)

                if let isExpanded {
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(.cardButton(tint: settings.adhanInk(.words)))
        .accessibilityValue(isExpanded.map { $0 ? String(localized: "Expanded") : String(localized: "Collapsed") } ?? "")
    }

    /// While the sun is being dragged along `SkyView`'s arc, the highlight follows the dragged moment rather
    /// than the live one, so scrubbing the day walks it down the rows.
    private var currentPrayerName: String? {
        (scrubHighlight.previewPrayer ?? live.currentPrayer)?.nameTransliteration
    }

    /// The current prayer's words: the accent, but plain under Multicolor, whose symbol and outline
    /// already say it.
    private func currentWords(_ accent: Color) -> Color { settings.wearsMulticolor ? .primary : accent }

    private func isCurrentPrayer(_ prayer: Prayer) -> Bool {
        currentPrayerName?.contains(prayer.nameTransliteration) ?? false
    }

    /// A prayer already past today: dimmed, but still text people read ("when was Fajr?"). The
    /// system's `.secondary` turns vibrant on the glass tiles and measured 3.1:1 (dark) and 2.9:1
    /// (light) there; a plain primary at 60% stays clearly dimmer than the prayers to come and reads
    /// at about 5:1 on either ground.
    private static let pastPrayerColor = Color.primary.opacity(0.6)

    /// The accent as the CURRENT tile's text. The tile is tinted with that same accent (25%), so even
    /// an accent that reads on a plain row can fall short on it: the plain light green measured 2.1:1
    /// there. The shade is moved only as far as 4.5:1 against the tint it actually sits on (the
    /// `AccentContrast` arithmetic the app's accent uses): deeper on a light ground, paler on a dark
    /// one. The default green in dark mode already reads (5.7:1) and is left as it is.
    private func tileTextAccent(_ accent: Color) -> Color {
        #if os(iOS)
        let dark = colorScheme == .dark
        let shade = AccentContrast.resolved(UIColor(accent), dark: dark)
        // What the glass tile shows under its tint: white on a light ground, the measured #3B3B3D dark.
        let base = dark ? AccentContrast.RGB(r: 59 / 255, g: 59 / 255, b: 61 / 255) : AccentContrast.RGB(r: 1, g: 1, b: 1)
        let tint = AccentContrast.blend(shade, over: base, opacity: 0.25)
        // 4.6, not 4.5: the glass renders its tint a shade darker than this model (190/222/202 against
        // 191/223/203 measured), which left an exact 4.5 target reading 4.44 on screen.
        let text = AccentContrast.legible(shade, against: tint, target: AccentContrast.textRatio + 0.1)
        return text == shade ? accent : Color(AccentContrast.uiColor(text))
        #else
        return accent
        #endif
    }

    /// Past prayers dimmed, the current one in the accent, the rest primary; `currentIndex` is looked
    /// up once per layout, not per cell. `accent` is already the text shade (`tileTextAccent`).
    private func prayerColor(at index: Int, currentIndex: Int?, accent: Color) -> Color {
        guard let currentIndex else { return Self.pastPrayerColor }
        if index < currentIndex { return Self.pastPrayerColor }
        if index == currentIndex { return accent }
        return .primary
    }

    /// "Until Asr at 4:52 PM (3h 38m)" - the span from THIS prayer's time to the next one in the displayed
    /// timeline, not from now. The last entry of the day rolls over to the next day's Fajr.
    private func timeWindowText(for prayer: Prayer, in prayers: [Prayer]) -> String? {
        guard let next = nextAfter(prayer, in: prayers) else { return nil }

        let minutes = Int(next.time.timeIntervalSince(prayer.time) / 60)
        let duration: String
        switch (minutes / 60, minutes % 60) {
        case (0, let m):        duration = String(localized: "\(m)m")
        case (let h, 0):        duration = String(localized: "\(h)h")
        case (let h, let m):    duration = String(localized: "\(h)h \(m)m")
        }

        return String(localized: "Until \(next.displayName) at \(settings.formatDate(next.time)) (\(duration))")
    }

    private func nextAfter(_ prayer: Prayer, in prayers: [Prayer]) -> Prayer? {
        let sorted = prayers.sorted { $0.time < $1.time }

        var next: Prayer?
        if let index = sorted.firstIndex(where: { $0.stableDisplayID == prayer.stableDisplayID }),
           index + 1 < sorted.count {
            next = sorted[index + 1]
        } else {
            // The last entry rolls to the NEXT Fajr after this time. For post-midnight optional times
            // (Last Third ~3 AM, a late Islamic Midnight) that is the Fajr of this very civil day, an
            // hour or two later - "+1 day" unconditionally fetched the day after's Fajr and reported a
            // ~25-hour window.
            let sameDayFajr = settings.getPrayerTimes(for: prayer.time)?.first { $0.nameTransliteration == "Fajr" }
            if let sameDayFajr, sameDayFajr.time > prayer.time {
                next = sameDayFajr
            } else if let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: prayer.time) {
                next = settings.getPrayerTimes(for: tomorrow)?.first { $0.nameTransliteration == "Fajr" }
            }
        }

        guard let next, next.time > prayer.time else { return nil }
        return next
    }

    private func prayerReferenceText(for prayer: Prayer) -> String? {
        if prayer.nameTransliteration == "Fajr" {
            return String(localized: "Prophet Muhammad (peace be upon him) said: \"The time for Fajr prayer is from the appearance of dawn until the sun begins to rise\" (Sahih Muslim 612).")
        }

        // The two combined (qasr) rows MUST be matched before the `contains("Dhuhr")` / `contains("Maghrib")`
        // checks below, which would otherwise swallow them and show the plain Dhuhr / Maghrib hadith - never
        // once naming Asr or Isha, even though those are exactly the prayers being joined into this row.
        if prayer.nameTransliteration == "Dhuhr/Asr" {
            return String(localized: """
            While traveling, Dhuhr and Asr are joined and each is shortened to 2 rak'ah (qasr). Pray Dhuhr first, then Asr immediately after it, in this one time slot.

            Anas (may Allah be pleased with him) said: "When the Prophet (peace be upon him) set out on a journey before the sun passed its zenith, he would delay Dhuhr until the time of Asr, then he would stop and join them" (Sahih al-Bukhari 1112).

            "And when you travel throughout the land, there is no blame upon you for shortening the prayer" (Quran 4:101).
            """)
        }
        if prayer.nameTransliteration == "Maghrib/Isha" {
            return String(localized: """
            While traveling, Maghrib and Isha are joined. Maghrib stays 3 rak'ah (it is never shortened) and Isha is shortened to 2 rak'ah. Pray Maghrib first, then Isha immediately after it, in this one time slot.

            Ibn Abbas (may Allah be pleased with him) said: "The Prophet (peace be upon him) used to join Maghrib and Isha when he was traveling" (Sahih al-Bukhari 1108).

            "And when you travel throughout the land, there is no blame upon you for shortening the prayer" (Quran 4:101).
            """)
        }

        if prayer.nameTransliteration.contains("Dhuhr") {
            return String(localized: "Prophet Muhammad (peace be upon him) said: \"The time for Dhuhr is when the sun has passed its zenith and a person’s shadow is equal in length to his height, until the time for Asr begins\" (Muslim 612).")
        }
        if prayer.nameTransliteration == "Jumuah" {
            return String(localized: "Prophet Muhammad (peace be upon him) said: \"The Friday prayer is obligatory upon every Muslim in the time of Dhuhr, except for a child, a woman, or an ill person\" (Abu Dawood 1067).")
        }
        if prayer.nameTransliteration == "Asr" {
            return String(localized: "Prophet Muhammad (peace be upon him) said: \"The time for Asr prayer lasts until the sun turns yellow\" (Muslim 612).")
        }
        if prayer.nameTransliteration.contains("Maghrib") {
            return String(localized: "Prophet Muhammad (peace be upon him) said: \"The time for Maghrib lasts until the twilight has faded\" (Muslim 612).")
        }
        if prayer.nameTransliteration == "Isha" {
            return String(localized: """
            Prophet Muhammad (peace be upon him) said: "The time for Isha lasts until the middle of the night" (Muslim 612).

            WITR: the night prayer is sealed with Witr, prayed any time after Isha until Fajr. The Prophet (peace and blessings be upon him) said: "Make Witr the last of your prayer at night" (Sahih al-Bukhari 998).

            It is an odd number of rak'ah: one, three, five, seven, or nine. The simplest and most common are a single rak'ah, or three. How the three are prayed differs between the madhahib (three joined with one tashahhud, or two then one), and all of these are established. If you fear you will not wake, pray it before you sleep; if you expect to wake, the last third of the night is better.
            """)
        }
        if prayer.nameTransliteration == "Islamic Midnight" {
            return String(localized: """
            Islamic Midnight is halfway between Maghrib and the next Fajr. It marks the end of Isha and is used for calculating parts of the night.

            Formula: Islamic Midnight = Maghrib + ((Fajr - Maghrib) / 2)

            "When you pray Isha, its time is until half of the night has passed" (Muslim 612a).
            """)
        }
        // Duhaa and the last third are explained in parts, by `OptionalPrayerGuide`.
        return nil
    }

    private func triggerBellAnimation(for prayer: Prayer) {
        // A wobble is decoration on a control people tap often; Reduce Motion (and Low Power Mode)
        // gets the new glyph alone, which already says what changed.
        guard !appearance.reduceAnimations else { return }
        animatingBellPrayerName = prayer.nameTransliteration

        withAnimation(.spring(response: 0.22, dampingFraction: 0.45)) {
            bellAnimationActive = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            withAnimation(.easeOut(duration: 0.18)) {
                bellAnimationActive = false
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) {
            if animatingBellPrayerName == prayer.nameTransliteration {
                animatingBellPrayerName = nil
            }
        }
    }

    private func bellScale(for prayer: Prayer) -> CGFloat {
        animatingBellPrayerName == prayer.nameTransliteration && bellAnimationActive ? 1.2 : 1.0
    }

    private func bellRotation(for prayer: Prayer) -> Angle {
        animatingBellPrayerName == prayer.nameTransliteration && bellAnimationActive ? .degrees(18) : .degrees(0)
    }

    @ViewBuilder
    private func prayerBell(for prayer: Prayer, rowColor: Color) -> some View {
        let mode = settings.notificationMode(for: prayer)

        Image(systemName: mode.symbolName)
            .font(.subheadline)
            .frame(width: 18, height: 18)
            .foregroundColor(mode == .off ? rowColor : settings.adhanInk(.words))
            .scaleEffect(bellScale(for: prayer))
            .rotationEffect(bellRotation(for: prayer))
            .contentShape(Rectangle())
            .padding(4)
            .conditionalGlassEffect(flat: true)
            // The glass circle is 26 pt, under the 28 pt floor and far from the 44 pt the platform asks
            // for. The TOUCH area grows to 44 without moving anything: an interaction-only shape, so the
            // hold's context-menu preview still lifts just the circle.
            .contentShape(.interaction, Rectangle().inset(by: -9))
            .onTapGesture {
                settings.hapticFeedback()
                triggerBellAnimation(for: prayer)
                settings.cycleNotificationMode(for: prayer)
            }
            // Where the bell stands alone (the grid and split details) it is its own control; inside a
            // tile or row VoiceOver reaches it through that element's actions instead.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(prayer.displayName) notifications")
            .accessibilityValue(mode.spokenState)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction {
                settings.hapticFeedback()
                settings.cycleNotificationMode(for: prayer)
            }
            #if os(iOS)
            // Tapping cycles the three modes; long-pressing jumps straight to one. Without this the only way
            // to reach "prenotification" from off was two taps through a mode you didn't want.
            .contextMenu {
                // The prayer's three, the one that is on lit, in the order the tap goes through them. A
                // prenotification comes before the prayer AND on time, so it is "Also Before" here, where
                // its own name does not fit under a bell ("Prenotifica-tion").
                MenuChoiceRows(
                    String(localized: "Notifications"),
                    choices: [
                        MenuChoice(Settings.PrayerNotificationMode.off, String(localized: "Off"),
                                   systemImage: Settings.PrayerNotificationMode.off.symbolName),
                        MenuChoice(.atTime, String(localized: "On Time", comment: "A prayer's notification: when its time starts"),
                                   systemImage: Settings.PrayerNotificationMode.atTime.symbolName),
                        MenuChoice(.preNotification, String(localized: "Also Before", comment: "A prayer's notification: on time and some minutes before it too"),
                                   systemImage: Settings.PrayerNotificationMode.preNotification.symbolName),
                    ],
                    selection: mode
                ) { settings.setNotificationMode($0, for: prayer) }

                // Pausing them all for the day and the whole Notification Settings page, from the same
                // hold (Abu, 2026-12-14).
                Divider()

                NotificationPauseMenu()

                Button {
                    settings.hapticFeedback()
                    AppNavigation.shared.openAdhan(.notificationSettings)
                } label: {
                    Label("Notification Settings", systemImage: "bell.badge")
                }
            }
            #endif
            .padding(.leading, 6)
    }
}

/// The Rakaah Guide: every obligatory prayer's rakahs drawn as blocks, each run with its count under
/// it, the sunnah before it, the fard and the sunnah after it (Abu, 2026-12-14: "Make rakah guide look
/// prettier"; it was a table of "2 before" and "None"), then the notes on emphasis, Jumuah and travel. A filled block is a fard
/// rakah, a tinted one a primary sunnah (mu'akkadah) and a dashed one a secondary sunnah (ghayr
/// mu'akkadah): told apart by fill and outline, never by colour alone. Drawn under the prayer list's
/// "Rakaah Guide" pill and in the sheet the At a Glance Rakahs tile opens (`RakaahGuideSheet`).
struct RakaahGuideTable: View {
    private let settings = Settings.shared
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// One block's side, growing with the text.
    @ScaledMetric(relativeTo: .caption) private var block: CGFloat = 12

    enum Kind { case fard, primary, secondary }

    /// One row: a mandatory prayer, its fard, and its sunnah on either side. Every sunnah after a
    /// fard is primary; the one before may be either.
    private struct Row: Identifiable {
        let name: String
        let arabic: String
        let fard: Int
        let before: Int
        let beforeKind: Kind
        let after: Int

        var id: String { name }
    }

    private static let rows: [Row] = [
        .init(name: "Fajr",    arabic: "الفَجر",   fard: 2, before: 2, beforeKind: .primary,   after: 0),
        .init(name: "Dhuhr",   arabic: "الظُّهر",   fard: 4, before: 4, beforeKind: .primary,   after: 2),
        .init(name: "Jumuah",  arabic: "الجُمُعَة",  fard: 2, before: 0, beforeKind: .primary,   after: 2),
        .init(name: "Asr",     arabic: "العَصر",   fard: 4, before: 4, beforeKind: .secondary, after: 0),
        .init(name: "Maghrib", arabic: "المَغرِب",  fard: 3, before: 2, beforeKind: .secondary, after: 2),
        .init(name: "Isha",    arabic: "العِشَاء",  fard: 4, before: 2, beforeKind: .secondary, after: 2),
    ]

    private let columnSpacing: CGFloat = 12
    private var gap: CGFloat { max(3, (block / 4).rounded()) }

    /// A run of `count` blocks, end to end.
    private func runWidth(_ count: Int) -> CGFloat {
        CGFloat(count) * block + CGFloat(max(count - 1, 0)) * gap
    }

    var body: some View {
        let accent = settings.accentColor.accent2
        VStack(alignment: .leading, spacing: 16) {
            legend(accent)

            VStack(spacing: 0) {
                header
                ForEach(Self.rows) { row in
                    Divider()
                    rowView(row, accent: accent)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                note("info.circle", accent: accent,
                     Text("Primary (Sunnah Mu'akkadah): prayed consistently by the Prophet ﷺ. Secondary (Ghayr Mu'akkadah): prayed at times; rewarded, with lesser emphasis."))
                note("building.columns", accent: accent,
                     Text("Jumuah replaces Dhuhr on Fridays; pray its 2 sunnah after as 4 (2 then 2) at the masjid, or 2 at home."))
                note("suitcase.fill", accent: accent,
                     Text("While traveling, the sunnah prayers are left except the 2 before Fajr.")
                         + Text(verbatim: " " + String(localized: "Witr is still prayed (Bukhari 1000).").localizedDigits))
            }
        }
    }

    // MARK: Parts

    /// What the three kinds of block mean: on one line, stacked at the accessibility sizes.
    @ViewBuilder
    private func legend(_ accent: Color) -> some View {
        let keys: [(kind: Kind, title: String)] = [
            (.fard, String(localized: "Fard")),
            (.primary, String(localized: "Primary")),
            (.secondary, String(localized: "Secondary")),
        ]
        let items = ForEach(keys, id: \.title) { key in
            HStack(spacing: 6) {
                RakahBlock(kind: key.kind, accent: accent, side: block)
                Text(key.title)
            }
        }
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 6) { items }
            } else {
                HStack(spacing: 16) { items }
            }
        }
        .font(.caption)
        .foregroundColor(.secondary)
        .accessibilityElement(children: .combine)
    }

    /// The three columns' names, over the blocks.
    private var header: some View {
        HStack(spacing: columnSpacing) {
            if !dynamicTypeSize.isAccessibilitySize {
                Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
            }
            Text("Before")
                .frame(width: runWidth(4), alignment: .trailing)
            Text("Fard")
                .frame(width: runWidth(4))
            Text("After")
                .fixedSize()
                .frame(width: runWidth(2), alignment: .leading)
            if dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: 0)
            }
        }
        .font(.caption2.weight(.semibold))
        .foregroundColor(.secondary)
        .lineLimit(1)
        .padding(.bottom, 6)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func rowView(_ row: Row, accent: Color) -> some View {
        let name = VStack(alignment: .leading, spacing: 1) {
            Text(row.name.prayerDisplay)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.primary)
            Text(appearance.tashkeel(row.arabic))
                .font(.caption)
                .foregroundColor(.secondary)
        }
        // The sunnah before ends where the fard starts, the fard is centred, and the sunnah after
        // starts where it ends, so every fard lines up down the guide.
        let blocks = HStack(spacing: columnSpacing) {
            run(row.before, kind: row.beforeKind, accent: accent)
                .frame(width: runWidth(4), alignment: .trailing)
            run(row.fard, kind: .fard, accent: accent)
                .frame(width: runWidth(4))
            run(row.after, kind: .primary, accent: accent)
                .frame(width: runWidth(2), alignment: .leading)
        }
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    name
                    blocks
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: columnSpacing) {
                    name
                        .frame(maxWidth: .infinity, alignment: .leading)
                    blocks
                }
            }
        }
        .padding(.vertical, 9)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.name.prayerDisplay)
        .accessibilityValue(spoken(row))
    }

    /// A run of blocks with its count under it (Abu, 2026-12-14: "Rakah guide is nice but make sure
    /// to still have numbers there"): the fard's in ink, a sunnah's in grey, centred on its own blocks
    /// rather than on the column. A prayer with no sunnah on a side draws nothing there, but the run's
    /// stack stays: an absent view would give up the column's width and push the fard off its line.
    private func run(_ count: Int, kind: Kind, accent: Color) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: gap) {
                ForEach(0..<count, id: \.self) { _ in
                    RakahBlock(kind: kind, accent: accent, side: block)
                }
            }
            if count > 0 {
                Text(verbatim: String(count).localizedDigits)
                    .font(.caption.weight(kind == .fard ? .bold : .semibold))
                    .monospacedDigit()
                    .foregroundColor(kind == .fard ? .primary : .secondary)
            }
        }
    }

    private func note(_ symbol: String, accent: Color, _ text: Text) -> some View {
        Label {
            text.fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol)
                .foregroundColor(accent)
        }
        .font(.caption)
        .foregroundColor(.secondary)
    }

    /// For VoiceOver: "Sunnah Before: 4, Primary; Fard: 4; Sunnah After: 2, Primary".
    private func spoken(_ row: Row) -> String {
        var parts: [String] = []
        if row.before > 0 {
            let kind = row.beforeKind == .primary ? String(localized: "Primary") : String(localized: "Secondary")
            parts.append("\(String(localized: "Sunnah Before")): \(row.before.formatted()), \(kind)")
        }
        parts.append("\(String(localized: "Fard")): \(row.fard.formatted())")
        if row.after > 0 {
            parts.append("\(String(localized: "Sunnah After")): \(row.after.formatted()), \(String(localized: "Primary"))")
        }
        return parts.joined(separator: "; ")
    }
}

/// One rakah in the Rakaah Guide: filled for the fard, tinted and outlined for a primary sunnah,
/// a dashed outline for a secondary one.
private struct RakahBlock: View {
    let kind: RakaahGuideTable.Kind
    let accent: Color
    let side: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: side * 0.28, style: .continuous)
        Group {
            switch kind {
            case .fard:
                shape.fill(accent)
            case .primary:
                shape.fill(accent.opacity(0.28))
                    .overlay(shape.strokeBorder(accent.opacity(0.8), lineWidth: 1.2))
            case .secondary:
                shape.strokeBorder(accent.opacity(0.8), style: StrokeStyle(lineWidth: 1.2, dash: [2.4, 1.8]))
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

/// A leaf that observes nothing: the highlight colour comes in as a value from the list, which
/// already observes `Settings`.
#if os(iOS)
#endif

private struct PrayerListRowCard<TrailingContent: View>: View {
    let prayer: Prayer
    let displayName: String
    let isCurrent: Bool
    let iconColor: Color
    let highlight: Color
    /// The tracker's answer, drawn as a dot beside the name (nil = unmarked or untracked).
    var trackerMark: PrayerMark? = nil
    @ViewBuilder let trailingContent: () -> TrailingContent

    var body: some View {
        ZStack {
            #if os(watchOS)
            RoundedRectangle(cornerRadius: 20)
                .fill(isCurrent ? highlight : .clear)
                .padding(.horizontal, -10)
            #endif

            // Spacings are explicit. Nested stacks each contributed their own ~8pt default, which stacked into a
            // wide gap between the icon and the name, while the row itself had no vertical padding at all.
            HStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: prayer.image)
                        .font(.title3)
                        .foregroundColor(iconColor)
                        .frame(width: 28, alignment: .center)

                    Text(displayName)
                        .font(.headline)
                        .foregroundColor(.primary)

                    #if os(iOS)
                    PrayerMarkDot(mark: trackerMark)
                    #endif

                    Spacer(minLength: 8)

                    ClockText(prayer.time)
                        #if os(iOS)
                        .font(.subheadline)
                        #else
                        .font(.caption)
                        #endif
                        .foregroundColor(.primary)
                }
                .contentShape(Rectangle())
                .lineLimit(1)
                .minimumScaleFactor(0.5)

                trailingContent()
            }
            .padding(.vertical, 4)
        }
        // The current prayer fills its whole row (see `rowWash`); the watch keeps the band above.
        .rowWash(isCurrent ? highlight : nil)
    }
}

private struct PrayerDetailBlock: View {
    @Environment(\.appearance) private var appearance
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let prayer: Prayer
    let timeWindowText: String?
    let referenceText: String?
    /// Drawn at the end of the title line: the bell, where the layout's rows draw none.
    var headerAccessory: AnyView? = nil
    /// The day's times and where this one's window ends, for the strip under the words. The Watch passes neither.
    var day: [Prayer] = []
    var windowEnd: Date? = nil

    private var isOptionalPrayer: Bool {
        Settings.optionalPrayerNames.contains(prayer.nameTransliteration)
    }

    /// The two prayers a combined (traveling) row actually stands for, with the time each one would have had
    /// on its own. The combined row carries only the FIRST prayer's time - Asr and Isha are dropped when the
    /// list is filtered for qasr - so their times are recovered from the uncombined list for the same day.
    private var combinedComponents: [(name: String, arabic: String, time: Date)] {
        let members: [String]
        switch prayer.nameTransliteration {
        case "Dhuhr/Asr": members = ["Dhuhr", "Asr"]
        case "Maghrib/Isha": members = ["Maghrib", "Isha"]
        default: return []
        }

        let full = settings.getPrayerTimes(for: prayer.time, fullPrayers: true) ?? []
        return members.compactMap { name in
            if let match = full.first(where: { $0.nameTransliteration == name }) {
                return (name: match.displayName, arabic: match.nameArabic, time: match.time)
            }
            // A Friday's full list has Jumuah where Dhuhr stands, at Dhuhr's time, and the pair keeps its
            // name: the opened row listed Asr alone, over "starting at the first prayer's time", with
            // the first prayer's time missing (2026-12-26). The time is Jumuah's; the name and the
            // Arabic are Dhuhr's own, from the day before.
            guard name == "Dhuhr", let friday = full.first(where: { $0.nameTransliteration == "Jumuah" }) else { return nil }
            let dayBefore = Calendar.current.date(byAdding: .day, value: -1, to: prayer.time) ?? prayer.time
            let dhuhr = settings.getPrayerTimes(for: dayBefore, fullPrayers: true)?.first { $0.nameTransliteration == "Dhuhr" }
            return (name: dhuhr?.displayName ?? friday.displayName, arabic: dhuhr?.nameArabic ?? friday.nameArabic, time: friday.time)
        }
    }

    /// "Dhuhr (الظُّهر): ". In an Arabic interface the name already IS the Arabic one ("الظهر (الظُّهر)" said it
    /// twice), so it stands alone there; a custom Latin name keeps its Arabic beside it.
    private func componentLabel(_ component: (name: String, arabic: String, time: Date)) -> Text {
        if AppLanguage.isArabicScript, component.name.isMostlyArabicScript {
            return Text(verbatim: "\(component.name): ")
        }
        return Text("\(component.name) (\(appearance.tashkeel(component.arabic))): ")
    }

    /// What the name means and how it is written in Arabic, under the name: "Afternoon · العَصر".
    /// The name itself leads (Abu, 2026-12-14: "mention what the prayer is in transliteration"): the
    /// detail used to be titled with the English word alone, "Afternoon - العَصر", and never said Asr.
    private var meaningLine: String? {
        let title = prayer.displayName
        var parts: [String] = []
        let english = prayer.nameEnglish.localizedDisplay
        if english != title { parts.append(english) }
        let arabicTitle = AppLanguage.isArabicScript && title.isMostlyArabicScript
        if !isOptionalPrayer, !prayer.nameArabic.isEmpty, !arabicTitle, prayer.nameArabic != title {
            parts.append(appearance.tashkeel(prayer.nameArabic))
        }
        return parts.isEmpty ? nil : parts.joined(separator: JoinSeparator.dot)
    }

    var body: some View {
        let accent = settings.adhanInk(.prayer(prayer.nameTransliteration))
        let chip = settings.adhanChip(.prayer(prayer.nameTransliteration))
        #if os(watchOS)
        let stackSpacing: CGFloat = 7, chipSize: CGFloat = 26, chipSpacing: CGFloat = 7
        let titleFont = Font.headline, meaningFont = Font.footnote
        #else
        let stackSpacing: CGFloat = 10, chipSize: CGFloat = 36, chipSpacing: CGFloat = 12
        let titleFont = Font.title3.weight(.bold), meaningFont = Font.subheadline
        #endif
        VStack(alignment: .leading, spacing: stackSpacing) {
            HStack(alignment: .center, spacing: chipSpacing) {
                AccentIconChip(systemImage: prayer.image, tint: chip.fill, size: chipSize, glyph: chip.glyph)

                // The detail's lines wrap rather than shrink (2026-12-10).
                VStack(alignment: .leading, spacing: 1) {
                    #if os(watchOS)
                    // The time ends the name's own line, so what the prayer means keeps the full width.
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(prayer.displayName)
                            .font(titleFont)
                            .foregroundColor(accent)
                        Spacer(minLength: 0)
                        headerAccessory
                    }
                    #else
                    Text(prayer.displayName)
                        .font(titleFont)
                        .foregroundColor(accent)
                    #endif
                    if let meaningLine {
                        Text(meaningLine)
                            .font(meaningFont)
                            .foregroundColor(.secondary)
                    }
                }
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

                #if os(iOS)
                if let headerAccessory {
                    Spacer(minLength: 8)
                    headerAccessory
                }
                #endif
            }
            #if os(watchOS)
            .padding(.top, -2)
            #endif

            // The window this time slot spans - from this prayer's own start to the next one, so it reads
            // the same whether the row is expanded before, during or after the prayer.
            if let timeWindowText {
                // In the title line's two columns, so the clock stands under the chip and the words under
                // the name, a second line too (a `Label` kept columns of its own, a little off them).
                HStack(alignment: .firstTextBaseline, spacing: chipSpacing) {
                    Image(systemName: "clock")
                        .foregroundColor(accent)
                        .frame(width: chipSize)
                        .accessibilityHidden(true)
                    Text(timeWindowText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(.footnote)
                .foregroundColor(.primary)
                .lineLimit(2)

                #if os(iOS)
                if let windowEnd {
                    PrayerWindowStrip(day: day, prayer: prayer, end: windowEnd, ink: chip.fill)
                }
                #endif
            }

            // A combined row is titled "Daytime" / "Nighttime" and never names the two prayers it stands for,
            // so tapping it left you with no idea when Asr (or Isha) actually falls. Name them, with their
            // own times.
            let components = combinedComponents
            if !components.isEmpty {
                ForEach(components, id: \.name) { component in
                    (
                        componentLabel(component)
                            + Text(ClockFormat.string(component.time))
                    )
                    // Led right to left in Arabic: the label key is all arguments and punctuation, so
                    // nothing set the line's direction and the time drew before the name.
                    .rightToLeftLine()
                    .foregroundColor(.primary)
                    .font(.footnote)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                }

                Text("Both are prayed together in this one slot, starting at the first prayer's time.")
                    .foregroundColor(.secondary)
                    .font(.caption2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 2)
            }

            if prayer.nameTransliteration == "Shurooq" {
                Text("Shurooq is not a prayer, but marks the end of Fajr.")
                    .foregroundColor(.primary)
                    .font(.footnote)
            } else if prayer.nameTransliteration == "Islamic Midnight" {
                Text("Midnight is not a prayer, but marks the end of Isha.")
                    .foregroundColor(.primary)
                    .font(.footnote)
            } else if prayer.nameTransliteration == "Last Third" {
                Text("The last third is not a prayer of its own, but the best time of the night for tahajjud, Witr and dua.")
                    .foregroundColor(.primary)
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
            } else if prayer.rakah != "0" {
                if isOptionalPrayer {
                    Text("An optional prayer: there is reward in praying it, and no sin in leaving it.")
                        .foregroundColor(.primary)
                        .font(.footnote)
                        .fixedSize(horizontal: false, vertical: true)
                }

                // The rakahs as counts side by side, rather than three sentences.
                RakahCounts(prayer, accent: accent)
            }

            // The sunnah caveat rides on the Prayer value (today only Jumuah's masjid/home split), so
            // this block needs no per-prayer name compare and new caveats need no view change.
            if let sunnahNote = prayer.sunnahNote {
                Text(sunnahNote.localizedDisplay)
                    .foregroundColor(.secondary)
                    .font(.caption2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // The "other" Asr: when the user follows the Standard (majority) opinion, show the later Hanafi
            // Asr; when they follow Hanafi, show the earlier Standard Asr - so both timings are visible from
            // the Asr detail regardless of the madhab setting.
            if prayer.nameTransliteration == "Asr",
               let otherAsr = settings.otherMadhabAsrTime(onSameDayAs: prayer.time) {
                (
                    Text(settings.hanafiMadhab ? "Standard Asr: " : "Hanafi Asr: ")
                        + Text(ClockFormat.string(otherAsr))
                )
                .foregroundColor(.primary)
                .font(.footnote)
                .padding(.top, 2)

                #if os(iOS)
                // The post and its two shadows at today's scale, which the two lines under it put in words.
                if let place = settings.currentLocation, let noon = ShadowDay.noonRatio(on: prayer.time, at: place), noon <= 8 {
                    AsrShadowPicture(noon: noon, accent: accent)
                        .padding(.vertical, 4)
                }
                #endif

                Text(settings.hanafiMadhab
                     ? "The majority (Shāfiʿī/Mālikī/Ḥanbalī) time, when an object’s shadow equals its length."
                     : "The Ḥanafī time, when an object’s shadow reaches twice its length.")
                    .foregroundColor(.secondary)
                    .font(.caption2)
                    .fixedSize(horizontal: false, vertical: true)

                // Both schools leave the noon shadow out; a winter noon's alone is longer than the post.
                Text("The shadow it already has at noon is not counted.")
                    .foregroundColor(.secondary)
                    .font(.caption2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let referenceText {
                Text(referenceText.localizedDigits)
                    .foregroundColor(.secondary)
                    .font(.caption)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }

            if isOptionalPrayer {
                OptionalPrayerGuide(prayer: prayer.nameTransliteration)
            }
        }
    }
}

#if os(iOS)
/// The day and its night from one Fajr to the next, with the opened prayer's own stretch lit and a line at now:
/// how long there is to pray it, beside how long the others have.
private struct PrayerWindowStrip: View {
    let day: [Prayer]
    let prayer: Prayer
    let end: Date
    let ink: Color

    @Environment(\.layoutDirection) private var direction

    private static let length: TimeInterval = 24 * 3600

    var body: some View {
        // From Fajr itself, so the night is not cut in two. A day without one (a list still loading) has no strip.
        if let start = day.first(where: { $0.nameTransliteration == "Fajr" })?.time {
            // An optional time after midnight carries the morning's date, before Fajr.
            let from = prayer.time < start ? prayer.time.addingTimeInterval(Self.length) : prayer.time
            let until = from.addingTimeInterval(end.timeIntervalSince(prayer.time))
            let marks = day.filter { !Settings.optionalPrayerNames.contains($0.nameTransliteration) }.sorted { $0.time < $1.time }
            Canvas { context, size in
                let place: (Date) -> CGFloat = { date in
                    let along = min(max(date.timeIntervalSince(start) / Self.length, 0), 1) * size.width
                    return direction == .rightToLeft ? size.width - along : along
                }
                let track = CGRect(x: 0, y: size.height - 8, width: size.width, height: 8)
                context.fill(Path(roundedRect: track, cornerRadius: 4), with: .color(.primary.opacity(0.1)))
                let edges = [place(from), place(until)].sorted()
                let lit = CGRect(x: edges[0], y: track.minY, width: max(edges[1] - edges[0], 4), height: 8)
                context.fill(Path(roundedRect: lit, cornerRadius: 4), with: .color(ink))
                var last = -CGFloat.infinity
                for mark in marks {
                    let x = place(mark.time), isThis = mark.nameTransliteration == prayer.nameTransliteration
                    if !lit.insetBy(dx: -2, dy: 0).contains(CGPoint(x: x, y: track.midY)) {
                        context.fill(Path(CGRect(x: x - 0.5, y: track.minY + 1.5, width: 1, height: 5)), with: .color(.primary.opacity(0.35)))
                    }
                    var symbol = context.resolve(Image(systemName: mark.image))
                    symbol.shading = .color(isThis ? ink : .secondary)
                    let glyph: CGFloat = 12, center = min(max(x, glyph / 2), size.width - glyph / 2)
                    guard isThis || abs(center - last) >= glyph + 2 else { continue }
                    last = center
                    context.draw(symbol, in: CGRect(x: center - glyph / 2, y: 0, width: glyph, height: glyph))
                }
                let now = Date()
                if now > start, now < start.addingTimeInterval(Self.length) {
                    let line = CGRect(x: place(now) - 1, y: track.minY - 3, width: 2, height: 11)
                    context.fill(Path(roundedRect: line.insetBy(dx: -1.5, dy: 0), cornerRadius: 2), with: .color(Color(.systemBackground)))
                    context.fill(Path(roundedRect: line, cornerRadius: 1), with: .color(.primary))
                }
            }
            .frame(height: 24)
            .accessibilityHidden(true)
        }
    }
}
#endif

/// An optional prayer explained in a few short parts under a name each: its time, how many rakahs, why it is
/// prayed. On Duhaa's card the other optional prayers follow, a line or two each, and on the phone each opens
/// its guide (Abu, 2026-12-20: "explain more about it and the optional prayers").
private struct OptionalPrayerGuide: View {
    /// The canonical name (`Prayer.nameTransliteration`).
    let prayer: String

    private struct Part: Identifiable {
        let title: String
        let text: String
        /// The Islam tab's guide to it, by its article id.
        var article: String? = nil
        var id: String { title }
    }

    #if os(iOS)
    private struct Guide: Identifiable { let id: String }
    @State private var guide: Guide?
    #endif

    private var parts: [Part] {
        switch prayer {
        case "Duhaa":
            return [
                Part(title: String(localized: "Its Time"),
                     text: String(localized: "From about 15 minutes after sunrise, when the sun is fully up, until shortly before Dhuhr. Prayer is forbidden while the sun is rising and while it stands at its height (Muslim 831). The best time is late in the morning, \"when your weaned camels feel the heat of the sun\" (Muslim 748).")),
                Part(title: String(localized: "How Many Rakahs"),
                     text: String(localized: "At least two. Aishah said the Prophet (peace be upon him) prayed \"four rak'ahs, but sometimes more as he pleased\" (Muslim 719), and he prayed eight on the day Makkah was opened (Bukhari 1176). Scholars differ on the most: most say eight, the Hanafi school says twelve, and others set no limit.")),
                Part(title: String(localized: "Why Pray It"),
                     text: String(localized: "Every morning charity is due for every joint of the body, and two rakahs of Duhaa are enough for all of it (Muslim 720). The Prophet (peace be upon him) advised Abu Hurayrah to pray it, along with fasting three days a month and praying Witr before sleeping (Bukhari 1981).")),
            ]
        case "Last Third":
            return [
                Part(title: String(localized: "Its Time"),
                     text: String(localized: "The night, from Maghrib to Fajr, is cut into three equal parts, and this is where the last one begins.")),
                Part(title: String(localized: "Why It Matters"),
                     text: String(localized: "\"Our Lord, the Blessed, the Superior, comes every night down on the nearest Heaven to us when the last third of the night remains, saying: Is there anyone to invoke Me, so that I may respond to invocation? Is there anyone to ask Me, so that I may grant him his request? Is there anyone seeking My forgiveness, so that I may forgive him?\" (Bukhari 1145).")),
                Part(title: String(localized: "Tahajjud"),
                     text: String(localized: "The optional prayer of the night, from after Isha until Fajr: two rakahs at a time, with Witr to close it (Bukhari 990). The Prophet (peace be upon him) called prayer at night the most excellent after the fard prayers (Muslim 1163).")),
            ]
        default:
            return []
        }
    }

    private var others: [Part] {
        guard prayer == "Duhaa" else { return [] }
        return [
            Part(title: String(localized: "Sunnah Prayers"),
                 text: String(localized: "Twelve rakahs a day beside the fard: 2 before Fajr, 4 before Dhuhr and 2 after it, 2 after Maghrib and 2 after Isha (Tirmidhi 415)."),
                 article: "RawatibView"),
            Part(title: String(localized: "Witr"),
                 text: String(localized: "An odd number, most often 1 or 3, as the last prayer of the night (Bukhari 998).")
                     + " " + String(localized: "Witr is wajib in the Hanafi school and sunnah in the others."),
                 article: "WitrView"),
            Part(title: String(localized: "Tahajjud"),
                 text: String(localized: "The night prayer, two rakahs at a time after Isha (Bukhari 990), best in the last third of the night."),
                 article: "TahajjudView"),
        ]
    }

    var body: some View {
        if !parts.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(parts) { part in
                    words(part)
                        .accessibilityElement(children: .combine)
                }

                #if os(iOS)
                LearnMoreButton { guide = Guide(id: prayer == "Duhaa" ? "DuhaView" : "TahajjudView") }
                #endif

                if !others.isEmpty {
                    Text("Other Optional Prayers")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(.primary)
                        .padding(.top, 4)
                        .accessibilityAddTraits(.isHeader)

                    ForEach(others) { other in
                        #if os(iOS)
                        Button {
                            Settings.shared.hapticFeedback()
                            guide = other.article.map(Guide.init(id:))
                        } label: {
                            HStack(spacing: 8) {
                                words(other)
                                Spacer(minLength: 0)
                                Image(systemName: "chevron.forward")
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(.secondary)
                                    .accessibilityHidden(true)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        #else
                        words(other)
                            .accessibilityElement(children: .combine)
                        #endif
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 2)
            #if os(iOS)
            .sheet(item: $guide) { guide in
                SheetNavigationContainer {
                    IslamArticleCatalog.destination(id: guide.id)
                        .sheetDismissToolbar()
                }
                .smallMediumSheetPresentation(startLarge: true)
            }
            #endif
        }
    }

    private func words(_ part: Part) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(part.title)
                .font(.caption.weight(.semibold))
                .foregroundColor(.primary)
            Text(part.text.localizedDigits)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// A prayer's rakahs at a glance, in the order they are prayed (Abu, 2026-12-22: "if sunnah prayer comes
/// before fard put it before"): the sunnah before, the fard and the sunnah after, each a number over what it
/// is, with how emphasised a sunnah is ("primary", "secondary") under it.
///
/// Duhaa is optional, so its counts are never called fard nor drawn in the fard's accent. The card read
/// "2–8 Fard" until 2026-12-20 (Abu: "Duha says 2-8 fard but its not"), in one tile across the card with its
/// number centred under lines that all lead ("I hate the misalignment looks horrible"). It now has a tile
/// for each number reported of it, as the fard prayers have: two is the least (Muslim 720), four and more as
/// he pleased (Muslim 719), eight on the day Makkah was opened (Bukhari 1176).
private struct RakahCounts: View {
    private struct Count: Identifiable {
        let number: String
        let title: String
        var isFard = false
        var id: String { title }
    }

    private let counts: [Count]
    private let accent: Color

    init(_ prayer: Prayer, accent: Color) {
        self.accent = accent
        if Settings.optionalPrayerNames.contains(prayer.nameTransliteration) {
            counts = [
                Count(number: "2", title: String(localized: "At Least")),
                Count(number: "4", title: String(localized: "The Prophet Prayed")),
                Count(number: "8", title: String(localized: "The Day Makkah Opened")),
            ]
        } else {
            counts = (prayer.sunnahBefore == "0" ? [] : [Count(number: prayer.sunnahBefore, title: String(localized: "Sunnah Before"))])
                + [Count(number: prayer.rakah, title: String(localized: "Fard"), isFard: true)]
                + (prayer.sunnahAfter == "0" ? [] : [Count(number: prayer.sunnahAfter, title: String(localized: "Sunnah After"))])
        }
    }

    var body: some View {
        #if os(watchOS)
        // One under the other: a third of a watch face broke "Sunnah" and "secondary" mid-word.
        VStack(spacing: 3) { tiles }
        #else
        HStack(alignment: .top, spacing: 8) { tiles }
            .fixedSize(horizontal: false, vertical: true)
        #endif
    }

    private var tiles: some View {
        ForEach(counts) { count($0.number, title: $0.title, highlighted: $0.isFard) }
    }

    /// "4 (secondary)" splits into "4" and "secondary", read in the interface's language.
    @ViewBuilder
    private func count(_ raw: String, title: String, highlighted: Bool = false) -> some View {
        let parts = Self.split(raw)
        #if os(watchOS)
        HStack(spacing: 8) {
            Text(parts.number)
                .font(.headline.monospacedDigit())
                .foregroundColor(highlighted ? accent : .primary)
                .frame(minWidth: 16)

            BesideOrBelow(spacing: 4) {
                Text(title)
                    .font(.footnote.weight(.semibold))
            } value: {
                // Always there: the layout places a pair.
                Text(parts.note ?? "")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(highlighted ? (Settings.shared.adhanWash(1) == nil ? Color.primary.opacity(0.16) : accent.opacity(0.18)) : Color.primary.opacity(0.09))
        )
        .accessibilityElement(children: .combine)
        #else
        VStack(spacing: 2) {
            Text(parts.number)
                .font(.title3.weight(.bold).monospacedDigit())
                .foregroundColor(highlighted ? accent : .primary)
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundColor(.primary)
            if let note = parts.note {
                Text(note)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(highlighted ? (Settings.shared.adhanWash(1) == nil ? Color.primary.opacity(0.13) : accent.opacity(0.14)) : Color.primary.opacity(0.06))
        )
        .accessibilityElement(children: .combine)
        #endif
    }

    private static func split(_ raw: String) -> (number: String, note: String?) {
        let shown = raw.localizedDisplay.localizedDigits
        guard let open = shown.firstIndex(of: "("), let close = shown.lastIndex(of: ")"), open < close else { return (shown, nil) }
        return (shown[..<open].trimmingCharacters(in: .whitespaces), String(shown[shown.index(after: open)..<close]))
    }
}

/// One VoiceOver element per prayer, in every layout. The rows and tiles are tap-gesture stacks, so
/// without this VoiceOver read the symbol, the name and the time as three unrelated items (none of them
/// a button), and the bell, an image with a tap gesture, could not be reached at all. The label is what
/// the tile says in words; the value is what it says by colour and glyph (current, the tracker's mark,
/// the bell); double tap opens the details, and the bell's three modes are actions, the same three its
/// context menu offers.
private struct PrayerAccessibility: ViewModifier {
    let label: String
    let value: String
    let isExpanded: Bool
    /// Nil where the layout draws no bell (the dimmed TODAY comparison rows, the watch).
    let bellMode: Settings.PrayerNotificationMode?
    let toggle: () -> Void
    let setBell: (Settings.PrayerNotificationMode) -> Void

    func body(content: Content) -> some View {
        let element = content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
            .accessibilityValue(value)
            .accessibilityHint(isExpanded ? "Hides the details" : "Shows the details")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { toggle() }

        if bellMode != nil {
            element
                .accessibilityAction(named: "Prenotification") { setBell(.preNotification) }
                .accessibilityAction(named: "Notification") { setBell(.atTime) }
                .accessibilityAction(named: "No Notification") { setBell(.off) }
        } else {
            element
        }
    }
}

private extension Settings.PrayerNotificationMode {
    /// The bell in words, for VoiceOver (the glyph alone was the only carrier).
    var spokenState: String {
        switch self {
        case .off: return String(localized: "notifications off")
        case .atTime: return String(localized: "notification on")
        case .preNotification: return String(localized: "prenotification on")
        }
    }
}

private extension Prayer {
    var stableDisplayID: String {
        "\(nameTransliteration)-\(Int(time.timeIntervalSince1970))"
    }
}

/// A time on the reader's clock (`ClockFormat`), which it follows itself: a cell whose prayer has not
/// changed is not drawn again, so a time it wrote once would stay on the old clock after a change of
/// Time Format.
struct ClockText: View {
    /// Where AM or PM goes.
    enum Period {
        /// In the line, as the language writes it.
        case inline
        /// In the line, small beside large digits.
        case small
        /// Small, on a line of its own.
        case under
        /// Left out, for a place too narrow for it whose order already tells morning from evening.
        case hidden
    }

    private let time: Date
    private let period: Period
    @ObservedObject private var adhanSettings = AdhanSettings.shared

    init(_ time: Date, period: Period = .inline) {
        self.time = time
        self.period = period
    }

    #if os(watchOS)
    // The wrist's `caption2` is the size of the digits themselves.
    @ScaledMetric(relativeTo: .caption2) private var smallSize: CGFloat = 9
    private var small: Font { .system(size: smallSize, weight: .semibold, design: .rounded) }
    #else
    private var small: Font { .caption2.weight(.semibold) }
    #endif

    var body: some View {
        let parts = ClockFormat.parts(time)
        switch period {
        case .inline:
            Text(ClockFormat.string(time))
        case .small:
            if let word = parts.period {
                if ClockFormat.periodLeads {
                    Text(word + "\u{2009}").font(small) + Text(parts.digits)
                } else {
                    Text(parts.digits) + Text("\u{2009}" + word).font(small)
                }
            } else {
                Text(parts.digits)
            }
        case .under:
            VStack(spacing: 0) {
                Text(parts.digits)
                if let word = parts.period {
                    Text(word).font(small).opacity(0.8)
                }
            }
        case .hidden:
            Text(parts.digits)
        }
    }
}

/// The grid a tile board stands in: equal columns (`SummaryTileGrid`), and on the watch columns with even
/// margins where equal ones would crowd the widest name.
private struct PrayerTileGrid<Content: View>: View {
    let columns: Int
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        #if os(watchOS)
        EvenMarginColumns(columns: columns, spacing: spacing) { content() }
        #else
        SummaryTileGrid(columns: columns, spacing: spacing, content: content)
        #endif
    }
}

#if os(watchOS)
/// Equal columns while every tile's words fit one. Where they do not, each column is as wide as its own
/// words and the width left over is shared out, so every tile has the same margin: on a 40 to 45 mm face three
/// equal columns gave "Fajr" room to spare and pressed "Shurooq" and "Maghrib" against their edges (Abu,
/// 2026-12-22). Rows are as tall as their tallest tile.
private struct EvenMarginColumns: Layout {
    let columns: Int
    let spacing: CGFloat

    private func widths(_ available: CGFloat?, _ subviews: Subviews) -> [CGFloat] {
        var own = [CGFloat](repeating: 0, count: columns)
        for (index, tile) in subviews.enumerated() {
            own[index % columns] = max(own[index % columns], tile.sizeThatFits(.unspecified).width)
        }
        guard let available, available.isFinite else { return own }
        let room = max(available - spacing * CGFloat(columns - 1), 0)
        let equal = room / CGFloat(columns)
        if equal >= own.max() ?? 0 { return own.map { _ in equal } }
        let share = (room - own.reduce(0, +)) / CGFloat(columns)
        return own.map { max($0 + share, 0) }
    }

    private func heights(_ widths: [CGFloat], _ subviews: Subviews) -> [CGFloat] {
        stride(from: 0, to: subviews.count, by: columns).map { start in
            (start..<min(start + columns, subviews.count))
                .map { subviews[$0].sizeThatFits(ProposedViewSize(width: widths[$0 % columns], height: nil)).height }
                .max() ?? 0
        }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let widths = widths(proposal.width, subviews), heights = heights(widths, subviews)
        return CGSize(width: widths.reduce(0, +) + spacing * CGFloat(columns - 1),
                      height: heights.reduce(0, +) + spacing * CGFloat(max(heights.count - 1, 0)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let widths = widths(bounds.width, subviews)
        var y = bounds.minY
        for (row, height) in heights(widths, subviews).enumerated() {
            var x = bounds.minX
            for column in 0..<columns where row * columns + column < subviews.count {
                subviews[row * columns + column].place(at: CGPoint(x: x, y: y), anchor: .topLeading,
                                                       proposal: ProposedViewSize(width: widths[column], height: height))
                x += widths[column] + spacing
            }
            y += height + spacing
        }
    }
}
#endif

/// One tile of the Tiles layout, the default board as 4.6.5 shipped it: the icon and the bell across
/// the top, then the name and the time, all leading, on clear glass. Only the CURRENT prayer's tile is
/// tinted, so the one that matters reads at a glance instead of competing with five other filled
/// boxes, and its soft accent glow lifts it off the board (the tint says "different", the glow says
/// "now"). Gone from 2026-10-26 to 2026-10-28, when `PrayerCenteredTile` stood in for it.
private struct PrayerGlassTile<Bell: View>: View {
    let prayer: Prayer
    let color: Color
    let isCurrent: Bool
    let accent: Color
    var trackerMark: PrayerMark? = nil
    @ViewBuilder let bell: () -> Bell

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .top) {
                Image(systemName: prayer.image)
                    .font(.subheadline)
                    .foregroundColor(color)
                    .accessibilityHidden(true)

                Spacer()

                bell()
            }

            HStack(spacing: 5) {
                Text(prayer.shortDisplayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(color)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)

                // The tracker is the phone's; the watch compiles this struct but never draws it.
                #if os(iOS)
                PrayerMarkDot(mark: trackerMark)
                #endif
            }

            ClockText(prayer.time)
                .font(.subheadline.monospacedDigit())
                .foregroundColor(color)
        }
        .padding(8)
        // As tall as its row: a name that wraps (a long translation, a large text size) grows the
        // tiles beside it with it.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .contentSurface(
            clear: !isCurrent,
            rectangle: true,
            useColor: isCurrent ? 0.25 : nil,
            customTint: isCurrent ? accent : nil,
            flat: true
        )
        .softShadow(color: isCurrent ? accent.opacity(0.35) : .clear,
                    radius: isCurrent ? 8 : 0, x: 0, y: 2)
    }
}

/// One tile of the Centered Tiles layout: icon over name over time, centred in a rounded well. The
/// current prayer's well takes the accent (fill, hairline, glow); the rest are a faint neutral well so
/// the board reads as one grid instead of floating text. This was the Grid layout's cell from
/// 2026-10-03 (the Tilawa grid) until 2026-10-26, when Abu asked for the tiles to be "inspired from
/// grid too" and the Grid to go back to its flat table (`PrayerGridCell`); it was the Tiles' cell
/// until 2026-10-28, when the glass tile (`PrayerGlassTile`) came back as Tiles and this one became a
/// layout of its own. The bell keeps its corner, as on the glass tile.
private struct PrayerCenteredTile<Bell: View>: View {
    let prayer: Prayer
    let color: Color
    let isCurrent: Bool
    let accent: Color
    var trackerMark: PrayerMark? = nil
    @ViewBuilder let bell: () -> Bell

    var body: some View {
        VStack(alignment: .center, spacing: 4) {
            Image(systemName: prayer.image)
                .font(.body.weight(.semibold))
                .foregroundColor(color)
                .accessibilityHidden(true)

            HStack(spacing: 4) {
                Text(prayer.shortDisplayName)
                    .font(.subheadline.weight(isCurrent ? .heavy : .bold))
                    .foregroundColor(color)
                    .lineLimit(nil)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                // The tracker is the phone's; the watch compiles this struct but never draws it.
                #if os(iOS)
                PrayerMarkDot(mark: trackerMark)
                #endif
            }

            ClockText(prayer.time)
                .font(.footnote.weight(.semibold).monospacedDigit())
                .foregroundColor(color)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // The bell in the tile's top-trailing corner, clear of the centred icon: the stack keeps its
        // centre whether or not a bell is drawn (the comparison baseline draws none).
        .overlay(alignment: .topTrailing) {
            bell()
                .padding(2)
        }
        .background(PrayerCellWell(isCurrent: isCurrent, accent: accent, cornerRadius: 14))
    }
}

/// One cell of the Grid layout: the prayer's symbol and name on one quiet line, its time large under them
/// with AM or PM small beside it. The current prayer sits in the accent well every layout marks it with,
/// the past ones dim, and the tracker's dot stays beside the name. No bell: those are the cards'.
///
/// Until 2026-12-21 it was the flat table of 4.6.4, a bold name over a lighter time of the same size with
/// the current prayer told only by its colour.
private struct PrayerGridCell: View {
    let prayer: Prayer
    let color: Color
    let isCurrent: Bool
    let accent: Color
    var trackerMark: PrayerMark? = nil

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: prayer.image)
                    .font(.caption.weight(.semibold))
                    .accessibilityHidden(true)

                Text(prayer.shortDisplayName)
                    .font(.footnote.weight(isCurrent ? .heavy : .semibold))
                    .lineLimit(nil)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                #if os(iOS)
                PrayerMarkDot(mark: trackerMark)
                #endif
            }

            ClockText(prayer.time, period: .small)
                .font(.system(.title3, design: .rounded).weight(.semibold).monospacedDigit())
        }
        .foregroundColor(color)
        .padding(.vertical, 10)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(PrayerCellWell(isCurrent: isCurrent, accent: accent, cornerRadius: 14, neutralOpacity: 0))
        // Clear of the lines around it.
        .padding(5)
    }
}

/// The Grid's hairlines, drawn by each cell on the sides it shares: over it from the second row on, and
/// before it from the second column on.
private struct PrayerGridRules: ViewModifier {
    let index: Int
    let columns: Int

    private var line: some View { Color.primary.opacity(0.12) }

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if index >= columns { line.frame(height: 0.5) }
            }
            .overlay(alignment: .leading) {
                if index % columns > 0 { line.frame(width: 0.5).padding(.vertical, 12) }
            }
    }
}

/// Compact Rows' board: its cells on `lines` lines as even as they go, the longer lines first (nine on
/// two = 5 + 4, seven on three = 3 + 2 + 2), a shorter line in the middle under the longer ones. (Abu chose
/// that on 2026-12-22 from a picture of both. From 2026-12-20 a shorter line started at the edge so that the
/// columns lined up, after "I hate the misalignment looks horrible" about the centred one before it.)
///
/// The columns are equal while every cell fits an equal share. When one does not, a traveler's
/// "Maghrib/Isha" beside "Fajr", each column takes what its widest cell needs and the room left over is
/// shared out evenly. Until 2026-12-21 they were always equal, so that one name sent five prayers onto a
/// second line with room to spare on the first (Abu: "why doesn't that fit in a row").
///
/// Lines are as tall as their tallest cell. Asked its ideal width it asks for the columns' own widths,
/// which is what `ViewThatFits` measures. Mirrors itself in a right-to-left interface, as every `Layout`
/// does.
@available(iOS 16.0, watchOS 9.0, *)
struct BalancedLinesLayout: Layout {
    let lines: Int
    /// Between the cells of a line.
    let spacing: CGFloat
    /// Between the lines.
    let lineSpacing: CGFloat

    /// How many cells each line holds, the longer lines first.
    static func counts(_ total: Int, lines: Int) -> [Int] {
        let lineCount = max(1, min(lines, max(total, 1)))
        let base = total / lineCount, extra = total % lineCount
        return (0..<lineCount).map { $0 < extra ? base + 1 : base }
    }

    /// The columns' widths in `available` points (the gaps already taken off), from what each needs:
    /// equal when an equal share is enough for all, else each its own need with the rest shared evenly,
    /// and in too little room the needs scaled down together.
    static func columnWidths(needs: [CGFloat], available: CGFloat) -> [CGFloat] {
        guard !needs.isEmpty else { return [] }
        let share = max(available, 0) / CGFloat(needs.count)
        if needs.allSatisfy({ $0 <= share }) { return needs.map { _ in share } }
        let total = needs.reduce(0, +)
        guard total <= available else { return needs.map { $0 * max(available, 0) / total } }
        let spare = (available - total) / CGFloat(needs.count)
        return needs.map { $0 + spare }
    }

    /// The widest cell of each column, over every line.
    private func needs(_ counts: [Int], _ subviews: Subviews) -> [CGFloat] {
        var needs = [CGFloat](repeating: 0, count: max(counts.max() ?? 1, 1))
        var start = 0
        for count in counts {
            for column in 0..<count {
                needs[column] = max(needs[column], subviews[start + column].sizeThatFits(.unspecified).width)
            }
            start += count
        }
        return needs
    }

    private func columns(_ width: CGFloat?, _ counts: [Int], _ subviews: Subviews) -> [CGFloat] {
        let needs = needs(counts, subviews)
        guard let width, width.isFinite else { return needs }
        return Self.columnWidths(needs: needs, available: width - spacing * CGFloat(needs.count - 1))
    }

    private func lineHeights(_ counts: [Int], columns: [CGFloat], _ subviews: Subviews) -> [CGFloat] {
        var start = 0
        return counts.map { count in
            defer { start += count }
            return (0..<count)
                .map { subviews[start + $0].sizeThatFits(ProposedViewSize(width: columns[$0], height: nil)).height }
                .max() ?? 0
        }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let counts = Self.counts(subviews.count, lines: lines)
        let columns = columns(proposal.width, counts, subviews)
        let heights = lineHeights(counts, columns: columns, subviews)
        return CGSize(width: columns.reduce(0, +) + spacing * CGFloat(columns.count - 1),
                      height: heights.reduce(0, +) + lineSpacing * CGFloat(max(heights.count - 1, 0)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let counts = Self.counts(subviews.count, lines: lines)
        let columns = columns(bounds.width, counts, subviews)
        let heights = lineHeights(counts, columns: columns, subviews)
        var start = 0
        var y = bounds.minY
        for (line, count) in counts.enumerated() {
            let lineWidth = columns.prefix(count).reduce(0, +) + spacing * CGFloat(max(count - 1, 0))
            var x = bounds.minX + (bounds.width - lineWidth) / 2
            for column in 0..<count {
                subviews[start + column].place(at: CGPoint(x: x + columns[column] / 2, y: y + heights[line] / 2), anchor: .center,
                                               proposal: ProposedViewSize(width: columns[column], height: heights[line]))
                x += columns[column] + spacing
            }
            start += count
            y += heights[line] + lineSpacing
        }
    }
}

/// One cell of Compact Rows: the name, the icon, then the time, centred, on nothing; the current
/// prayer's cell sits in the accent well (the Centered Tiles' `PrayerCellWell`), so the one that
/// matters reads along the line. AM or PM has a line of its own under the digits, since six whole times
/// do not fit side by side; until 2026-12-21 it was left out (Abu: "for compact rows why don't we mention
/// AM/PM?"). The tracker's dot rides the cell's top corner, out of the name's way.
private struct PrayerRowCell: View {
    let prayer: Prayer
    let color: Color
    let isCurrent: Bool
    let accent: Color
    var trackerMark: PrayerMark? = nil
    /// The symbol's own color; nil follows the words.
    var symbolInk: Color? = nil

    /// The icon's line grows with the text, so a large-type icon doesn't spill into the time.
    @ScaledMetric(relativeTo: .title3) private var iconHeight: CGFloat = 24

    var body: some View {
        VStack(spacing: 6) {
            Text(prayer.shortDisplayName)
                .font(.caption.weight(isCurrent ? .heavy : .semibold))
                .lineLimit(nil)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Image(systemName: prayer.image)
                .font(.title3)
                .foregroundColor(symbolInk ?? color)
                .frame(height: iconHeight)
                .accessibilityHidden(true)

            ClockText(prayer.time, period: .under)
                .font(.subheadline.weight(.semibold).monospacedDigit())
        }
        .foregroundColor(color)
        // Names can wrap in the final single-column fallback; the clock stays on one line.
        .lineLimit(1)
        .padding(.vertical, 10)
        .padding(.horizontal, 3)
        // As tall as its line, which the layout proposes.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        #if os(iOS)
        .overlay(alignment: .topTrailing) {
            PrayerMarkDot(mark: trackerMark)
                .padding(5)
        }
        #endif
        .background(PrayerCellWell(isCurrent: isCurrent, accent: accent, cornerRadius: 14, neutralOpacity: 0))
    }
}

/// One row of the Split layout: icon, name, time, on a rounded pill that fills with the accent
/// for the current prayer. `stacked` puts the time under the name (traveling's combined names).
private struct SplitPrayerRow: View {
    let prayer: Prayer
    let color: Color
    let isCurrent: Bool
    let accent: Color
    var stacked: Bool = false
    var trackerMark: PrayerMark? = nil

    var body: some View {
        // Footnote type, not subheadline: half a row is narrow. Nothing shrinks on its own: the
        // layout steps the whole board down together, then stacks (`splitContent`).
        HStack(spacing: 6) {
            Image(systemName: prayer.image)
                .font(.footnote.weight(.semibold))
                .frame(width: 18, alignment: .center)
                .accessibilityHidden(true)

            if stacked {
                VStack(alignment: .leading, spacing: 1) {
                    nameLine
                    time
                }
                Spacer(minLength: 0)
            } else {
                nameLine
                Spacer(minLength: 2)
                time
            }
        }
        .foregroundColor(color)
        .padding(.horizontal, 8)
        .padding(.vertical, stacked ? 8 : 10)
        .background(PrayerCellWell(isCurrent: isCurrent, accent: accent, cornerRadius: 12, neutralOpacity: 0))
    }

    private var nameLine: some View {
        HStack(spacing: 5) {
            Text(prayer.shortDisplayName)
                .font(.footnote.weight(isCurrent ? .heavy : .bold))
                .lineLimit(stacked ? nil : 1)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)

            #if os(iOS)
            PrayerMarkDot(mark: trackerMark)
            #endif
        }
    }

    private var time: some View {
        ClockText(prayer.time)
            .font(.footnote.weight(.semibold).monospacedDigit())
            .fixedSize()
    }
}

/// The rounded ground under a grid cell or split row: the accent at 20% with a hairline and a soft
/// glow for the current prayer, a faint neutral well (or nothing) for the rest.
private struct PrayerCellWell: View {
    let isCurrent: Bool
    let accent: Color
    let cornerRadius: CGFloat
    var neutralOpacity: Double = 0.05

    #if os(iOS)
    private static let lift = Color(UIColor { UIColor(white: $0.userInterfaceStyle == .dark ? 1 : 0, alpha: $0.userInterfaceStyle == .dark ? 0.12 : 0.04) })
    #else
    private static let lift = Color.primary.opacity(0.12)
    #endif

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        // Under Multicolor the ground is a lift without a hue, and the outline carries the color (`adhanWash`).
        let isWashed = Settings.shared.adhanWash(1) != nil
        shape
            .fill(isCurrent ? (isWashed ? accent.opacity(0.2) : Self.lift) : Color.primary.opacity(neutralOpacity))
            .overlay(shape.strokeBorder(isCurrent ? accent.opacity(isWashed ? 0.45 : 0.9) : .clear, lineWidth: isWashed ? 1 : 1.5))
            .softShadow(color: isCurrent ? accent.opacity(0.3) : .clear, radius: isCurrent ? 6 : 0, x: 0, y: 2)
    }
}

#Preview {
    AlIslamPreviewContainer {
        List {
            PrayerList()
        }
        .applyConditionalListStyle(disableNowPlayingInset: true)
    }
}
