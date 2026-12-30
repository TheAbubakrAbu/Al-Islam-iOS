import XCTest
@testable import iPhone

/// The tab tutorials (TabTutorials.swift, 2026-10-31): one per tab, six to ten cards whatever Simple Mode
/// hides, every "Show me" a setting the search already reaches, the house copy rules, and the nudge's
/// seen set, which is written only when it changes.
@MainActor
final class TabTutorialsTests: XCTestCase {
    private var savedSimpleMode: Any?
    private var savedNudges: Any?
    private var savedHelpHidden: Any?
    private var savedHandOpened: Any?

    override func setUp() {
        super.setUp()
        savedSimpleMode = UserDefaults.standard.object(forKey: "simpleMode")
        savedNudges = UserDefaults.standard.object(forKey: "tutorialNudgesSeen")
        savedHelpHidden = UserDefaults.standard.object(forKey: "helpDoorsHidden")
        savedHandOpened = UserDefaults.standard.object(forKey: "needAHandOpened")
    }

    /// Raw writes on purpose, as SimpleModeTests does: going through `Settings.simpleMode` would run
    /// rule 9's fold again on an off-to-on restore.
    override func tearDown() {
        for (key, value) in [("simpleMode", savedSimpleMode), ("tutorialNudgesSeen", savedNudges), ("helpDoorsHidden", savedHelpHidden),
                             ("needAHandOpened", savedHandOpened)] {
            if let value {
                UserDefaults.standard.set(value, forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
        super.tearDown()
    }

    func testEveryTabHasATutorial() {
        XCTAssertEqual(TutorialTab.allCases.map(\.rawValue), ["adhan", "quran", "hadith", "islam"])
        for tab in TutorialTab.allCases {
            XCTAssertEqual(TutorialTab(tipsArea: tab.tipsArea), tab)
            XCTAssertEqual(TutorialTab(helpDoorArea: tab.helpDoorArea), tab)
            XCTAssertFalse(tab.title.isEmpty)
            XCTAssertFalse(tab.summary.isEmpty)
        }
        XCTAssertNil(TutorialTab(tipsArea: .notifications), "Notifications is no tab")
        XCTAssertNil(TutorialTab(tipsArea: .app))
    }

    func testStepIDsAreUniqueAndNamedForTheirTab() {
        let ids = TutorialCatalog.all.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
        for step in TutorialCatalog.all {
            XCTAssertTrue(step.id.hasPrefix(step.tab.rawValue + "."), step.id)
        }
    }

    /// Six to ten cards of the tab, and the closing card that says where it opens again (2026-12-01).
    func testSixToTenCardsInFullAndSimpleMode() {
        for simple in [false, true] {
            UserDefaults.standard.set(simple, forKey: "simpleMode")
            for tab in TutorialTab.allCases {
                let count = TutorialCatalog.steps(for: tab).count
                XCTAssertTrue((7...11).contains(count), "\(tab) has \(count) cards with Simple Mode \(simple)")
            }
        }
    }

    func testCopyKeepsTheHouseRules() {
        for step in TutorialCatalog.all {
            let texts = [step.title.english, step.detail.english, step.place.english] + step.actions.map(\.label)
            for text in texts {
                XCTAssertFalse(text.contains("\u{2014}"), "an em dash in \(step.id): \(text)")
                XCTAssertFalse(text.contains(" - "), "a spaced hyphen in \(step.id): \(text)")
                XCTAssertFalse(text.isEmpty, step.id)
            }
            XCTAssertLessThanOrEqual(step.actions.count, 2, step.id)
            // At most three sentences of detail (rule 4).
            let sentences = step.detail.english.split(whereSeparator: { ".?!".contains($0) })
                .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            XCTAssertLessThanOrEqual(sentences.count, 3, "\(step.id): \(step.detail.english)")
        }
    }

    /// A card's setting is one the search or a tip already opens (the Prayer Tracker screen is a tip's
    /// destination, not a search entry's), so a renamed or retired page shows up here.
    func testEverySettingIsOneTheAppAlreadyOpens() {
        let opened = Set(SettingsSearchEntry.all.map { "\($0.destination)" }
                         + TipCatalog.all.compactMap(\.destination).map { "\($0)" })
        for step in TutorialCatalog.all {
            for action in step.actions {
                guard case .setting(let destination, _) = action else { continue }
                XCTAssertTrue(opened.contains("\(destination)"), "\(step.id) opens \(destination), which no search entry or tip opens")
            }
        }
    }

    func testTheHomeCityCardOpensThePickerFirst() {
        guard let step = TutorialCatalog.all.first(where: { $0.id == "adhan.homecity" }) else {
            return XCTFail("no home city card")
        }
        XCTAssertTrue(step.showsHomeCity)
        guard case .homeCity? = step.actions.first else { return XCTFail("Change Home City leads") }
        guard case .setting(.prayerPage(.travelingMode), _)? = step.actions.last else {
            return XCTFail("Traveling Mode Settings follows")
        }
        XCTAssertEqual(step.actions.first?.label, "Change Home City")
    }

    /// The card before the last opens the tab's Tips & Tricks; the last says where the tutorial opens
    /// again and opens Settings › Tutorials (Abu, 2026-12-01: "say at the end you can always reopen
    /// tutorial at the top left more button or go to settings and go to tutorials").
    func testEveryTabEndsOnItsTipsThenWhereItReopens() {
        for tab in TutorialTab.allCases {
            let steps = TutorialCatalog.steps(for: tab)
            XCTAssertEqual(steps.last?.id, "\(tab.rawValue).reopen", "\(tab)'s last card is where it reopens")
            guard case .setting(.tutorials, _)? = steps.last?.actions.first else {
                return XCTFail("\(tab)'s last card opens Settings › Tutorials")
            }
            let actions = steps.dropLast().last?.actions ?? []
            XCTAssertTrue(actions.contains { if case .tips(let area) = $0 { return area == tab.tipsArea } else { return false } },
                          "\(tab)'s card before the last opens its Tips & Tricks")
        }
    }

    func testTheNudgeIsAnsweredOnceAndRemembered() {
        let settings = Settings.shared
        settings.tutorialNudgesSeenRaw = ""
        XCTAssertFalse(settings.tutorialNudgeSeen(.adhan))
        settings.markTutorialNudgeSeen(.islam)
        settings.markTutorialNudgeSeen(.adhan)
        XCTAssertTrue(settings.tutorialNudgeSeen(.adhan))
        XCTAssertTrue(settings.tutorialNudgeSeen(.islam))
        XCTAssertFalse(settings.tutorialNudgeSeen(.quran))
        XCTAssertEqual(settings.tutorialNudgesSeenRaw, "adhan,islam", "stored in the tabs' own order")
        settings.markTutorialNudgeSeen(.adhan)
        XCTAssertEqual(settings.tutorialNudgesSeenRaw, "adhan,islam")
        XCTAssertTrue(Settings.deviceOnlyStorageKeys.contains("tutorialNudgesSeen"), "a device's onboarding, never backed up")
    }

    /// No Need a Hand? run carries the tutorial since 2026-12-01: the Tutorial capsule leads the same row
    /// and is the tab's nudge, so "New to This Tab?" (2026-10-31) would ask the same question twice.
    func testNoRunCarriesTheTutorialAndEveryTutorialIsListed() {
        let settings = Settings.shared
        for area in HelpDoorArea.allCases {
            let doors = HelpDoorCatalog.doors(for: area, settings: settings)
            XCTAssertFalse(doors.isEmpty, "\(area) keeps its questions")
            XCTAssertFalse(doors.contains { $0.id.hasSuffix(".tutorial") }, "\(area): the tutorial is the row's capsule now")
        }
        // One per tab, and Settings › Tutorials (2026-12-01).
        XCTAssertEqual(SettingsSearchEntry.tutorialEntries.count, TutorialTab.allCases.count + 1)
        XCTAssertEqual(SettingsSearchEntry.tutorialEntries.filter { if case .tutorials = $0.destination { return true } else { return false } }.count, 1)
        XCTAssertEqual(SettingsSearchEntry.Destination.tutorial(.adhan).scope, .prayer)
        XCTAssertEqual(SettingsSearchEntry.Destination.tutorial(.quran).scope, .quran)
        XCTAssertEqual(SettingsSearchEntry.Destination.tutorial(.hadith).scope, .hadith)
        XCTAssertEqual(SettingsSearchEntry.Destination.tutorial(.islam).scope, .islam)
    }

    /// Every tab's capsule row leads with Tutorial, About and Need a Hand?, and the Tutorial capsule goes
    /// once the tutorial has been opened (Abu, 2026-12-01: "tutorial and about come first but after
    /// clicking tutorial it disappears"). Opened from anywhere counts, since all of them answer the nudge.
    func testTheTutorialCapsuleLeadsTheRowUntilTheTutorialIsOpened() {
        let settings = Settings.shared
        UserDefaults.standard.set(false, forKey: "simpleMode")
        settings.helpDoorsHiddenRaw = ""
        settings.tutorialNudgesSeenRaw = ""
        let tutorial = String(localized: "Tutorial"), about = String(localized: "About"), hand = String(localized: "Need a Hand?")
        for tab in TutorialTab.allCases {
            let fresh = TabHelpCapsules.doors(for: tab) {}.map(\.title)
            XCTAssertEqual(fresh, [tutorial, about, hand], "\(tab): Tutorial, About, then Need a Hand?")
            settings.markTutorialNudgeSeen(tab)
            let opened = TabHelpCapsules.doors(for: tab) {}.map(\.title)
            XCTAssertEqual(opened, [about, hand], "\(tab): the Tutorial capsule is gone, the others stay")
        }
        // One tab's tutorial takes only its own capsule.
        settings.tutorialNudgesSeenRaw = "adhan"
        XCTAssertEqual(TabHelpCapsules.doors(for: .quran) {}.count, 3)
    }

    /// The sheet's Unique Features and Beginner Features (Abu, 2026-12-01: "Have more things on it too
    /// as well as unique features and beginner features and whatnot have that be a section"): every id
    /// is a tip of the tab, none is in both, and none repeats a question above it.
    func testTheSheetsFeaturesAreTheTabsOwnTipsAndNeverAQuestionAgain() {
        let settings = Settings.shared
        let tips = Dictionary(TipCatalog.all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for area in HelpDoorArea.allCases {
            let doors = HelpDoorCatalog.doors(for: area, settings: settings)
            for door in doors {
                if let tipID = door.tipID { XCTAssertNotNil(tips[tipID], "\(door.id) names a tip that is not there: \(tipID)") }
            }
            let unique = HelpDoorFeatures.ids(.unique, for: area), beginner = HelpDoorFeatures.ids(.beginner, for: area)
            XCTAssertTrue(Set(unique).isDisjoint(with: beginner), "\(area): a tip in both sections")
            XCTAssertEqual(Set(unique + beginner).count, unique.count + beginner.count, "\(area): a tip twice")
            for id in unique + beginner {
                guard let tip = tips[id] else { XCTFail("\(area) lists \(id), which is no tip"); continue }
                XCTAssertTrue(HelpDoorFeatures.tipAreas(for: area).contains(tip.area), "\(id) is not a \(area) tip")
            }
            let answered = Set(doors.compactMap(\.tipID))
            for kind in HelpDoorFeatures.Kind.allCases {
                let shown = HelpDoorFeatures.tips(kind, for: area, answeredBy: doors).map(\.id)
                XCTAssertTrue(answered.isDisjoint(with: shown), "\(area) \(kind) repeats a question")
                XCTAssertGreaterThanOrEqual(shown.count, 4, "\(area) \(kind) has \(shown.count)")
            }
        }
        // Test Mode is the Quran's "Memorizing?" now, so Unique Features leaves it to the question.
        let quranDoors = HelpDoorCatalog.doors(for: .quran, settings: settings)
        XCTAssertFalse(HelpDoorFeatures.tips(.unique, for: .quran, answeredBy: quranDoors).contains { $0.id == "quran.testmode" })
        XCTAssertTrue(HelpDoorFeatures.ids(.unique, for: .quran).contains("quran.testmode"))
    }

    /// A tip the app already calls a beginner feature, or gives a Settings tab card, has a place in some
    /// tab's sheet: a question, or one of its two sections. The App tips belong to no tab.
    func testEveryBeginnerAndCardTipHasAPlaceInSomeSheet() {
        let settings = Settings.shared
        var placed = Set<String>()
        for area in HelpDoorArea.allCases {
            placed.formUnion(HelpDoorCatalog.doors(for: area, settings: settings).compactMap(\.tipID))
            for kind in HelpDoorFeatures.Kind.allCases { placed.formUnion(HelpDoorFeatures.ids(kind, for: area)) }
        }
        // The sky decides between two Adhan questions; both are placed either way.
        placed.formUnion(["adhan.skycolors", "adhan.weather", "adhan.names"])
        for tip in TipCatalog.all where tip.area != .app && (tip.beginner || tip.spotlight) {
            XCTAssertTrue(placed.contains(tip.id), "\(tip.id) is a beginner or card tip with no place in any Need a Hand? sheet")
        }
    }

    /// Need a Hand? follows its tab's switch (each settings page, or Look and Feel for all four), and
    /// Simple Mode leaves it out as it left the section out (2026-12-01).
    func testTheNeedAHandCapsuleFollowsItsSwitchAndSimpleMode() {
        let settings = Settings.shared
        let hand = String(localized: "Need a Hand?")
        UserDefaults.standard.set(false, forKey: "simpleMode")
        settings.helpDoorsHiddenRaw = ""
        settings.setShowsHelpDoors(.quran, false)
        XCTAssertFalse(TabHelpCapsules.doors(for: .quran) {}.map(\.title).contains(hand), "the Quran switch is off")
        XCTAssertTrue(TabHelpCapsules.doors(for: .hadith) {}.map(\.title).contains(hand), "one tab's switch takes only its own")
        settings.setShowsHelpDoors(.quran, true)
        XCTAssertTrue(TabHelpCapsules.doors(for: .quran) {}.map(\.title).contains(hand))
        UserDefaults.standard.set(true, forKey: "simpleMode")
        for tab in TutorialTab.allCases {
            XCTAssertFalse(TabHelpCapsules.doors(for: tab) {}.map(\.title).contains(hand), "\(tab): Simple Mode leaves it out")
        }
    }

    /// The first open of a tab's Need a Hand? puts its capsule away, as the Tutorial's goes (Abu,
    /// 2026-12-12: "Need a hand should also disappear after I open it the first time"), by turning off
    /// that tab's switch; switched back on, it stays, since a later open changes nothing.
    func testTheFirstNeedAHandOpenPutsTheCapsuleAwayAndTheSwitchBringsItBack() {
        let settings = Settings.shared
        let hand = String(localized: "Need a Hand?")
        UserDefaults.standard.set(false, forKey: "simpleMode")
        settings.helpDoorsHiddenRaw = ""
        settings.needAHandOpenedRaw = ""
        settings.noteNeedAHandOpened(.adhan)
        XCTAssertFalse(TabHelpCapsules.doors(for: .adhan) {}.map(\.title).contains(hand), "the first open takes it away")
        XCTAssertFalse(settings.showsHelpDoors(.adhan), "through the tab's own switch, which says so")
        XCTAssertTrue(TabHelpCapsules.doors(for: .quran) {}.map(\.title).contains(hand), "one tab's open takes only its own")
        settings.setShowsHelpDoors(.adhan, true)
        settings.noteNeedAHandOpened(.adhan)
        XCTAssertTrue(TabHelpCapsules.doors(for: .adhan) {}.map(\.title).contains(hand), "switched back on, it stays")
        XCTAssertEqual(settings.needAHandOpenedRaw, "adhan")
        settings.noteNeedAHandOpened(.islam)
        XCTAssertEqual(settings.needAHandOpenedRaw, "adhan,islam", "stored in the tabs' own order")
        XCTAssertTrue(Settings.deviceOnlyStorageKeys.contains("needAHandOpened"), "a device's onboarding, never backed up")
    }

    // MARK: Help & Tips (Docs/Product/Settings Redesign Design.md, 2026-12-13)

    /// The four tabs' areas carry their Need a Hand? questions onto their Help & Tips page; the two
    /// areas with no tab of their own (Notifications, the app) have none.
    func testHelpDoorAreaMapping() {
        XCTAssertEqual(TipArea.adhan.helpDoorArea, .adhan)
        XCTAssertEqual(TipArea.quran.helpDoorArea, .quran)
        XCTAssertEqual(TipArea.hadith.helpDoorArea, .hadith)
        XCTAssertEqual(TipArea.islam.helpDoorArea, .islam)
        XCTAssertNil(TipArea.notifications.helpDoorArea)
        XCTAssertNil(TipArea.app.helpDoorArea)
    }

    /// The Need a Hand? switches moved off each settings page onto its Help & Tips page, so their
    /// search entries land there and say so.
    func testNeedAHandEntriesOpenHelpAndTips() {
        let entries = SettingsSearchEntry.all.filter { $0.englishTitle.hasPrefix("Need a Hand? on the ") }
        XCTAssertEqual(entries.count, HelpDoorArea.allCases.count)
        for entry in entries {
            guard case .helpAndTips(let area) = entry.destination else {
                return XCTFail("\(entry.englishTitle) does not open Help & Tips")
            }
            XCTAssertNotNil(area.helpDoorArea, "\(entry.englishTitle) opens an area with no Need a Hand?")
            XCTAssertTrue(entry.path.hasSuffix("\u{2192} Help & Tips"), "\(entry.englishTitle): \(entry.path)")
        }
    }

    /// An Ask AI transcript saved before the Need a Hand? entries moved under Help & Tips cites them by
    /// their old id (the area's page plus the title); it must still open the entry, not an empty page.
    /// A title on its own, or an old path that is not the start of the new one, finds nothing.
    func testOldNeedAHandIDsStillResolve() {
        let entries = SettingsSearchEntry.all.filter { $0.englishTitle.hasPrefix("Need a Hand? on the ") }
        XCTAssertFalse(entries.isEmpty)
        for entry in entries {
            let oldPath = entry.path.replacingOccurrences(of: " \u{2192} Help & Tips", with: "")
            XCTAssertEqual(SettingsSearchEntry.entry(withID: oldPath + entry.englishTitle)?.id, entry.id,
                           "the old id of \(entry.englishTitle) no longer resolves")
            XCTAssertNil(SettingsSearchEntry.entry(withID: "Other Settings" + entry.englishTitle))
        }
        XCTAssertNil(SettingsSearchEntry.entry(withID: "Need a Hand? on the Quran Tab"))
    }

    /// Phase 2 of the Settings redesign (2026-12-13) moved the rarer switches of Reading View, Arabic
    /// Text, Prayer Notifications and Look and Feel behind a More Options door. Each entry's path grew
    /// by " → More Options" and nothing else, so an id saved before the move still opens it.
    func testMoreOptionsEntriesResolveFromTheirOldIDs() {
        let moved = SettingsSearchEntry.all.filter { $0.path.hasSuffix(" \u{2192} More Options") }
        let titles = Set(moved.map(\.englishTitle))
        for title in ["Keep Sheet Open", "Hide Tashkīl & Dots", "Show English Meanings", "Default List View", "Play the Launch Screen"] {
            XCTAssertTrue(titles.contains(title), "\(title) is not behind a More Options door")
        }
        for entry in moved {
            let oldPath = String(entry.path.dropLast(" \u{2192} More Options".count))
            XCTAssertEqual(SettingsSearchEntry.entry(withID: oldPath + entry.englishTitle)?.id, entry.id,
                           "the old id of \(entry.englishTitle) no longer resolves")
            switch entry.destination {
            case .quranPage(.readingViewMore), .quranPage(.arabicTextMore),
                 .notificationsPage(.prayerRemindersMore), .appearancePage(.lookAndFeelMore), .cloudBackupMore:
                break
            default:
                XCTFail("\(entry.englishTitle) is under More Options but opens \(entry.destination)")
            }
        }
    }
}
