// Only where a tab has a foldable section (the Adhan, Quran and Hadith tabs): an app with none of
// them would compile an enum with no cases, which made each function here "will never be executed".
#if os(iOS) && (HAS_ADHAN || HAS_QURAN || HAS_HADITH)
import SwiftUI

// Sections a tab can fold or put away (Abu, 2026-10-28, from a reader's 4.6.5 feedback: a way to hide
// the prayer tracker, to collapse At a Glance, and to see At a Glance in Simple Mode; "not just for
// adhan but lets start with al adhan right now").
//
// - A `TabSection` is one optional section of a tab's root List. Its header is a `TabSectionHeader`:
//   the arrow folds the rows away (folded, they are not in the List at all, as NEED A HAND? does it),
//   and a folded section's trash takes it off the tab after a confirmation.
// - Each tab's settings page carries a switch per section (`TabSectionsSettingsSection`), in Simple
//   Mode too: that switch is how a section Simple Mode leaves out comes back.
// - Two keys hold it all (Settings.swift): the reader's choice per section and the folded set. A
//   section nobody chose follows its default: shown, or waiting for its first use (`waitsForUse`), or
//   Simple Mode's rule where the section has one (`simpleModeHides`). A choice wins in both modes, so At a Glance turned on stays on in Simple Mode
//   and the tracker turned off stays off in Full.
// - Hiding never changes behaviour (Simple Mode's rule 1): with the tracker off, a prayer is still
//   marked from its detail and from its notification, and History & Insights stays in Prayer Settings.
//
// NEED A HAND? keeps its own pair of keys and its own switch (HelpDoors.swift), since it shipped first.
// A new section on any tab: a case here (key, area, header, name, icon, caption), a `TabSectionHeader`
// on its Section with its rows behind `tabSectionExpanded`, `showsTabSection` around the Section, and
// a `TabSectionsSettingsSection(area:)` on that tab's settings page if it has none yet.
// No em dashes and no spaced hyphens in any of this text (house rule).

/// One optional section of a tab's root, which the reader can fold or put away.
/// Each app lists only the sections of the tabs it has (HAS_ADHAN, HAS_HADITH): the sibling apps
/// share this file.
/// No raw type, so an app with none of these tabs still compiles the empty enum.
enum TabSection: CaseIterable, Identifiable {
    #if HAS_ADHAN
    /// The Traveling Mode and Flight Mode cards under the countdown, on or asking (Abu, 2026-12-24: "u can
    /// turn off show me in adhan"). Off, the two modes work as before and only the cards are gone. In the
    /// air the flight's board stays: it stands where the prayer times would be.
    case adhanTraveling
    case adhanFlight
    /// PRAYER TRACKER, under the prayer times.
    case adhanTracker
    /// AT A GLANCE, at the foot of the Adhan tab.
    case adhanGlance
    #endif
    #if HAS_QURAN
    /// YOUR SUMMARY at the top of the Quran tab: the Ayah of the Day and where you left off reading
    /// and listening (Abu, 2026-12-13: the Hadith tab's summary folds and goes away, so the Quran's does).
    case quranSummary
    #endif
    #if HAS_HADITH
    /// YOUR SUMMARY, the Hadith of the Day and Last Read tiles at the top of the Hadith tab.
    case hadithSummary
    /// GRADES, how each book's hadiths are graded, under the books (Abu, 2026-12-20: "that is so sick that
    /// should be on the main page").
    case hadithGrades
    /// THE SHELF, every book as a spine as thick as its hadiths, at the foot of the tab (Abu, 2026-12-23:
    /// "every book on the shelf maybe should also be at the bottom of Hadith would be cool").
    case hadithShelf
    #endif

    /// The stored name, "tab.section". Never shown, never translated.
    var key: String {
        switch self {
        #if HAS_ADHAN
        case .adhanTraveling: return "adhan.traveling"
        case .adhanFlight: return "adhan.flight"
        case .adhanTracker: return "adhan.tracker"
        case .adhanGlance: return "adhan.glance"
        #endif
        #if HAS_QURAN
        case .quranSummary: return "quran.summary"
        #endif
        #if HAS_HADITH
        case .hadithSummary: return "hadith.summary"
        case .hadithGrades: return "hadith.grades"
        case .hadithShelf: return "hadith.shelf"
        #endif
        }
    }

    var id: String { key }

    /// The tab the section sits on.
    var area: HelpDoorArea {
        switch self {
        #if HAS_ADHAN
        case .adhanTraveling, .adhanFlight, .adhanTracker, .adhanGlance: return .adhan
        #endif
        #if HAS_QURAN
        case .quranSummary: return .quran
        #endif
        #if HAS_HADITH
        case .hadithSummary, .hadithGrades, .hadithShelf: return .hadith
        #endif
        }
    }

    /// The header on the tab, in capitals like every section header there.
    var header: String {
        switch self {
        #if HAS_ADHAN
        case .adhanTraveling: return String(localized: "TRAVELING MODE")
        case .adhanFlight: return String(localized: "FLIGHT MODE")
        case .adhanTracker: return String(localized: "PRAYER TRACKER")
        case .adhanGlance: return String(localized: "AT A GLANCE")
        #endif
        #if HAS_QURAN
        case .quranSummary: return String(localized: "YOUR SUMMARY")
        #endif
        #if HAS_HADITH
        case .hadithSummary: return String(localized: "YOUR SUMMARY")
        case .hadithGrades: return String(localized: "GRADES")
        case .hadithShelf: return String(localized: "THE SHELF")
        #endif
        }
    }

    /// The name on its switch and in a sentence.
    var name: String {
        switch self {
        #if HAS_ADHAN
        case .adhanTraveling: return String(localized: "Traveling Mode")
        case .adhanFlight: return String(localized: "Flight Mode")
        case .adhanTracker: return String(localized: "Prayer Tracker")
        case .adhanGlance: return String(localized: "At a Glance")
        #endif
        #if HAS_QURAN
        case .quranSummary: return String(localized: "Your Summary")
        #endif
        #if HAS_HADITH
        case .hadithSummary: return String(localized: "Your Summary")
        case .hadithGrades: return String(localized: "Grades Chart")
        case .hadithShelf: return String(localized: "The Shelf")
        #endif
        }
    }

    var systemImage: String {
        switch self {
        #if HAS_ADHAN
        case .adhanTraveling: return "suitcase.fill"
        case .adhanFlight: return "airplane.departure"
        case .adhanTracker: return "checkmark.circle.fill"
        case .adhanGlance: return "rectangle.grid.2x2.fill"
        #endif
        #if HAS_QURAN
        case .quranSummary: return "sparkles"
        #endif
        #if HAS_HADITH
        case .hadithSummary: return "sparkles"
        case .hadithGrades: return "checkmark.seal.fill"
        case .hadithShelf: return "books.vertical.fill"
        #endif
        }
    }

    /// An accent title for a section that is yours (`SectionIconHeader.accentTitle`'s rule): the summary
    /// holds your own reading. The Adhan tab's are all gray (Abu, 2026-12-19: "why is prayer tracker
    /// accent color while all the other section headers arent"): the tracker was the one accent there.
    var accentTitle: Bool {
        switch self {
        #if HAS_ADHAN
        case .adhanTraveling, .adhanFlight, .adhanTracker, .adhanGlance: return false
        #endif
        #if HAS_QURAN
        case .quranSummary: return true
        #endif
        #if HAS_HADITH
        case .hadithSummary: return true
        case .hadithGrades, .hadithShelf: return false
        #endif
        }
    }

    /// The tab with the section and without it, under its switch.
    var picture: SettingsPicture {
        switch self {
        #if HAS_ADHAN
        case .adhanTraveling: return .travelCard
        case .adhanFlight: return .flightCard
        case .adhanTracker: return .prayerTracker
        case .adhanGlance: return .glance
        #endif
        #if HAS_QURAN
        case .quranSummary: return .summary
        #endif
        #if HAS_HADITH
        case .hadithSummary: return .summary
        case .hadithGrades: return .grades
        case .hadithShelf: return .shelf
        #endif
        }
    }

    /// What the section is, under its switch on the settings page.
    var caption: String {
        switch self {
        #if HAS_ADHAN
        case .adhanTraveling:
            return String(localized: "A card under the countdown while you travel, or to ask if you are. Turned off, the mode itself does not change.")
        case .adhanFlight:
            return String(localized: "A card under the countdown for your flight, or to ask if you are flying. Turned off, the mode itself does not change.")
        case .adhanTracker:
            return String(localized: "Today's prayers to mark and your streak, under the prayer times. Turned off, a prayer can still be marked from its detail or its notification.")
        case .adhanGlance:
            return String(localized: "Tiles at the foot of the tab: where you are, the Qiblah, daylight, the fast, the moon and the next Islamic date.")
        #endif
        #if HAS_QURAN
        case .quranSummary:
            return String(localized: "The Ayah of the Day and where you left off reading and listening, at the top of the tab. Turned off, the History button at the top of the tab still lists what you read and heard.")
        #endif
        #if HAS_HADITH
        case .hadithSummary:
            return String(localized: "The Hadith of the Day and the hadith you last read, at the top of the tab. Turned off, the History button at the top of the tab still lists what you read.")
        case .hadithGrades:
            return String(localized: "How each book's hadiths are graded, under the books. Turned off, the chart is still on the Stats page.")
        case .hadithShelf:
            return String(localized: "Every book on one shelf, each as thick as its hadiths, at the foot of the tab. Turned off, the shelf is still on the Stats page.")
        #endif
        }
    }

    /// Whether Simple Mode leaves the section off its tab while the reader has not chosen.
    func simpleModeHides(_ settings: Settings) -> Bool {
        switch self {
        #if HAS_ADHAN
        // Neither card is there until there is something to say, in either mode.
        case .adhanTraveling, .adhanFlight:
            return false
        // Simple shows the tracker to someone who tracks: any prayer marked in the last
        // `SimpleMode.trackerWindowDays` (Docs/Product/Simple Mode Guide.md). At most fourteen lookups
        // into the cached tracker, so the countdown tick that re-renders the tab can ask.
        case .adhanTracker:
            return settings.hides(.prayerTracker, unless: settings.trackerMarkedRecently())
        // Each glance tile is a shortcut to a door the tab already has (the calendar, the compass, the
        // city pill, the sky's moon), so Simple leaves the wall out until it is turned on.
        case .adhanGlance:
            return settings.hides(.atAGlance)
        #endif
        #if HAS_QURAN
        // Simple keeps the summary (its own trims drop the listening lines): the lines a reader
        // comes back for, as on the Hadith tab.
        case .quranSummary:
            return false
        #endif
        #if HAS_HADITH
        // Simple keeps the summary: the two tiles a reader comes back for. (NARRATORS and ABOUT
        // HADITH & THE SUNNAH were sections here until 2026-12-01; they are the summary's Narrators
        // and About capsules now, TabAbout.swift.)
        case .hadithSummary:
            return false
        // Simple keeps to the books; the chart and the shelf are on the Stats page in both modes.
        case .hadithGrades, .hadithShelf:
            return settings.hides(.hadithGrades)
        #endif
        }
    }

    /// A section that has nothing to say until it is used, so its tab leaves it out until then (Abu,
    /// 2026-12-22: "I don't want overwhelming"): the tracker, before any prayer has been marked. A prayer
    /// is marked from its own detail or its notification, and the tracker is under the times from then on.
    func waitsForUse(_ settings: Settings) -> Bool {
        switch self {
        #if HAS_ADHAN
        case .adhanTracker: return !settings.hasUsedPrayerTracker
        #endif
        default: return false
        }
    }

    /// The sections on one tab, in the order the tab shows them.
    static func sections(on area: HelpDoorArea) -> [TabSection] {
        allCases.filter { $0.area == area }
    }
}

extension HelpDoorArea {
    /// The header over this tab's section switches on its settings page.
    var tabSectionsHeader: String {
        switch self {
        #if HAS_ADHAN
        case .adhan: return String(localized: "ON THE ADHAN TAB")
        #endif
        #if HAS_QURAN
        case .quran: return String(localized: "ON THE QURAN TAB")
        #endif
        #if HAS_HADITH
        case .hadith: return String(localized: "ON THE HADITH TAB")
        #endif
        case .islam: return String(localized: "ON THE ISLAM TAB")
        }
    }
}

// MARK: - The two stored lists

/// The rules on plain strings, so they are tested on their own (SimpleModeTests).
enum TabSectionStore {
    /// "adhan.glance:1,adhan.tracker:0" as [key: shown]. An entry this build does not know is kept, so
    /// a section a later version adds survives a write from this one.
    static func choices(_ raw: String) -> [String: Bool] {
        var choices: [String: Bool] = [:]
        for item in raw.split(separator: ",") {
            let parts = item.split(separator: ":", maxSplits: 1)
            guard parts.count == 2, parts[1] == "0" || parts[1] == "1" else { continue }
            choices[String(parts[0])] = parts[1] == "1"
        }
        return choices
    }

    /// Sorted by key, so the same choices always store as the same string.
    static func choicesRaw(_ choices: [String: Bool]) -> String {
        choices.keys.sorted().map { "\($0):\(choices[$0] == true ? 1 : 0)" }.joined(separator: ",")
    }

    static func keys(_ raw: String) -> Set<String> {
        Set(raw.split(separator: ",").map(String.init))
    }

    static func keysRaw(_ keys: Set<String>) -> String {
        keys.sorted().joined(separator: ",")
    }

    /// The reader's choice where there is one; otherwise shown unless its default leaves it out.
    static func shows(choice: Bool?, simpleModeHides: () -> Bool) -> Bool {
        choice ?? !simpleModeHides()
    }
}

extension Settings {
    /// The reader's own choice for a section: true shown, false put away, nil never chosen.
    func tabSectionChoice(_ section: TabSection) -> Bool? {
        TabSectionStore.choices(tabSectionChoicesRaw)[section.key]
    }

    /// Records a choice (nil forgets it, back to the default). A section brought back comes back open:
    /// the reader turning it on wants to see it, not its folded header.
    func setTabSectionChoice(_ section: TabSection, _ shown: Bool?) {
        var choices = TabSectionStore.choices(tabSectionChoicesRaw)
        choices[section.key] = shown
        let raw = TabSectionStore.choicesRaw(choices)
        if raw != tabSectionChoicesRaw { tabSectionChoicesRaw = raw }
        guard shown == true else { return }
        if !tabSectionExpanded(section) { setTabSectionExpanded(section, true) }
        if !tabSectionDoorOpen(section) { setTabSectionDoorOpen(section, true) }
    }

    #if HAS_ADHAN
    /// Whether the tracker has anything in it: a prayer marked, ever, a Qada count set up, or a fast. What the
    /// Adhan tab waits for before it shows the PRAYER TRACKER (`TabSection.waitsForUse`).
    var hasUsedPrayerTracker: Bool {
        hasTrackedPrayers || hasQadaLedger || hasFastingRecord
    }

    #endif

    /// Whether the section is on its tab at all.
    func showsTabSection(_ section: TabSection) -> Bool {
        TabSectionStore.shows(choice: tabSectionChoice(section)) {
            section.waitsForUse(self) || section.simpleModeHides(self)
        }
    }

    /// `showsTabSection` as a switch's binding: what it reads is what the tab shows, and moving it is a choice.
    func tabSectionShown(_ section: TabSection) -> Binding<Bool> {
        Binding(get: { self.showsTabSection(section) }, set: { self.setTabSectionChoice(section, $0) })
    }

    /// Whether the section's rows are showing under its header, or folded away (the header's arrow).
    func tabSectionExpanded(_ section: TabSection) -> Bool {
        !TabSectionStore.keys(tabSectionsCollapsedRaw).contains(section.key)
    }

    func setTabSectionExpanded(_ section: TabSection, _ expanded: Bool) {
        var collapsed = TabSectionStore.keys(tabSectionsCollapsedRaw)
        if expanded { collapsed.remove(section.key) } else { collapsed.insert(section.key) }
        let raw = TabSectionStore.keysRaw(collapsed)
        if raw != tabSectionsCollapsedRaw { tabSectionsCollapsedRaw = raw }
    }

    /// Whether a section that waits behind one row has been opened from it (At a Glance on a phone).
    /// Closed until it is, and then as it was left. In the folded list under a name of its own, so the
    /// wide window's folding header and the phone's row each keep their own answer.
    func tabSectionDoorOpen(_ section: TabSection) -> Bool {
        TabSectionStore.keys(tabSectionsCollapsedRaw).contains(section.key + ".open")
    }

    func setTabSectionDoorOpen(_ section: TabSection, _ open: Bool) {
        var keys = TabSectionStore.keys(tabSectionsCollapsedRaw)
        if open { keys.insert(section.key + ".open") } else { keys.remove(section.key + ".open") }
        let raw = TabSectionStore.keysRaw(keys)
        if raw != tabSectionsCollapsedRaw { tabSectionsCollapsedRaw = raw }
    }
}

extension View {
    /// The question before a section leaves its tab, wherever it is asked from.
    func confirmsTabSectionRemoval(_ section: TabSection, isPresented: Binding<Bool>) -> some View {
        confirmationDialog(String(localized: "Remove \(section.name)?"), isPresented: isPresented, titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                Settings.shared.hapticFeedback()
                withAnimation(.easeInOut) { Settings.shared.setTabSectionChoice(section, false) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It leaves the \(section.area.tabName) tab. You can bring it back in \(section.area.settingsPageName).")
        }
    }
}

// MARK: - The header on the tab

/// A foldable section's header: its title, the section's own read-out (the tracker's streak, the
/// summary's Today pill), then the trash while folded and the fold arrow (`SectionFoldControls`). The
/// trash asks first; the tab's settings page brings the section back. The dialog hangs off the
/// header, the one view of the section that is on screen while it is folded.
struct TabSectionHeader<Readout: View>: View {
    private let settings = Settings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared

    let section: TabSection
    /// `SectionHeaderLine.forceStacked`: a read-out as wide as the Today pill drops under the title at
    /// the accessibility text sizes.
    private let forceStacked: Bool
    private let readout: () -> Readout

    @State private var confirmingRemove = false

    init(_ section: TabSection, forceStacked: Bool = false, @ViewBuilder readout: @escaping () -> Readout) {
        self.section = section
        self.forceStacked = forceStacked
        self.readout = readout
    }

    private var expanded: Binding<Bool> {
        Binding(
            get: { settings.tabSectionExpanded(section) },
            set: { settings.setTabSectionExpanded(section, $0) }
        )
    }

    var body: some View {
        SectionHeaderLine(section.header, icon: section.systemImage, accentTitle: section.accentTitle,
                          forceStacked: forceStacked) {
            readout()
            SectionFoldControls(title: section.header, isExpanded: expanded, onRemove: { confirmingRemove = true })
        }
        .confirmsTabSectionRemoval(section, isPresented: $confirmingRemove)
    }
}

extension TabSectionHeader where Readout == EmptyView {
    init(_ section: TabSection) {
        self.init(section) { EmptyView() }
    }
}

// MARK: - The switches on the settings page

/// One section's switch on the page of what it shows ("Show on the Adhan Tab", on the Traveling Mode and
/// Flight Mode pages): the same choice as its switch in the tab's own settings.
struct TabSectionToggle: View {
    private let settings = Settings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared

    let section: TabSection

    var body: some View {
        SettingsPictureToggle(String(localized: "Show on the \(section.area.tabName) Tab"), caption: section.caption,
                              isOn: settings.tabSectionShown(section), picture: section.picture)
    }
}

/// A tab's foldable sections on that tab's own settings page, a switch each. Shown in Simple Mode too:
/// the switch is how a section Simple Mode leaves out comes back. Each switch reads what the tab shows
/// right now, so in Simple Mode At a Glance reads off until it is turned on.
struct TabSectionsSettingsSection: View {
    private let settings = Settings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared

    let area: HelpDoorArea

    var body: some View {
        let sections = TabSection.sections(on: area)
        if !sections.isEmpty {
            Section(header: Text(area.tabSectionsHeader), footer: Text(footer(sections))) {
                ForEach(sections) { section in
                    SettingsPictureToggle(section.name, caption: section.caption, isOn: shown(section), picture: section.picture)
                }
            }
        }
    }

    private func shown(_ section: TabSection) -> Binding<Bool> {
        settings.tabSectionShown(section)
    }

    /// How the tab's own controls work, what is waiting for its first use, and, while Simple Mode is
    /// leaving any of these out, which.
    private func footer(_ sections: [TabSection]) -> String {
        var howTo = String(localized: "On the tab, the arrow beside a section's title folds it. A folded section's trash removes it until it is turned on here.")
        let waiting = sections.filter { settings.tabSectionChoice($0) == nil && $0.waitsForUse(settings) }
        if let first = waiting.first {
            howTo += " " + String(localized: "\(first.name) joins the tab once you mark a prayer, or when it is turned on here.",
                                  comment: "Under the switches for the Adhan tab's sections; the name is Prayer Tracker")
        }
        let leftOut = sections
            .filter { settings.tabSectionChoice($0) == nil && !$0.waitsForUse(settings) && $0.simpleModeHides(settings) }
            .map(\.name)
        guard let first = leftOut.first else { return howTo }
        if leftOut.count == 1 {
            return howTo + " " + String(localized: "Simple Mode leaves out \(first) until it is turned on here.")
        }
        let names = leftOut.sentenceList { String(localized: "\($0.dropLast().joined(separator: ", ")) and \($0.last!)") }
        return howTo + " " + String(localized: "Simple Mode leaves out \(names) until they are turned on here.")
    }
}
#endif
