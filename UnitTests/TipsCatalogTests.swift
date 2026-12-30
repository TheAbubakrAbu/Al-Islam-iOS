import XCTest
@testable import iPhone

/// Tips & Tricks across the family (2026-10-11): Al-Adhan and Al-Quran compile TipsAndTricks.swift too,
/// each with only its own domains (HAS_ADHAN, HAS_QURAN, HAS_HADITH). This target builds Al-Islam,
/// which ships them all, so what these pin is that sharing the file changed nothing here: every area
/// is offered, the tips that now word themselves per app read as they always did, and the tips that
/// lean on a second domain are still shown. The companions' side is checked by building with their
/// flags (sibling-sync-toolchain: the companion test build).
final class TipsCatalogTests: XCTestCase {
    private func tip(_ id: String, file: StaticString = #filePath, line: UInt = #line) -> AppTip? {
        let found = TipCatalog.all.first { $0.id == id }
        XCTAssertNotNil(found, "no tip \(id)", file: file, line: line)
        return found
    }

    func testEveryAreaIsOffered() {
        XCTAssertEqual(TipArea.offered, TipArea.allCases)
        XCTAssertEqual(SettingsSearchEntry.tipsEntries.count, 6, "the hub and one entry per area page")
    }

    func testTipIDsAreUnique() {
        let ids = TipCatalog.all.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count, "Ask AI's citations and the spotlight look tips up by id")
    }

    /// A tip stands as its first sentence, with the rest behind Show More: nothing of the text is lost
    /// between the two, and a question quoted in the middle of a sentence does not end it.
    func testATipStandsAsItsFirstSentence() {
        for tip in TipCatalog.all {
            let parts = tip.parts
            XCTAssertFalse(parts.lead.isEmpty, tip.id)
            XCTAssertEqual((parts.lead + parts.rest).filter { !$0.isWhitespace }, tip.detail.filter { !$0.isWhitespace }, tip.id)
            XCTAssertFalse(parts.rest.first?.isLowercase ?? false, "\(tip.id): cut in the middle of a sentence")
        }
        XCTAssertGreaterThan(TipCatalog.all.filter { !$0.parts.rest.isEmpty }.count, 100)
        let asked = AppTip.parts(of: "Asks \u{201C}Did you pray it?\u{201D} as each time runs out. Then it stops.")
        XCTAssertEqual(AppTip.parts(of: "Need a Hand? is among the buttons. Hold it.").rest, "Hold it.")
        XCTAssertEqual(asked.lead, "Asks \u{201C}Did you pray it?\u{201D} as each time runs out.")
        XCTAssertEqual(AppTip.parts(of: "\u{064A}\u{0633}\u{0623}\u{0644} \u{00AB}\u{0647}\u{0644} \u{0635}\u{0644}\u{064A}\u{062A}\u{061F}\u{00BB} \u{0643}\u{0644} \u{064A}\u{0648}\u{0645}. \u{062B}\u{0645} \u{064A}\u{0642}\u{0641}.").rest, "\u{062B}\u{0645} \u{064A}\u{0642}\u{0641}.")
    }

    func testTipsThatLeanOnASecondDomainAreShown() {
        // Sunnah Reminders and the Tajweed Course need the Quran, Turn Over at Fajr the prayer times,
        // and Open the App On is Al-Islam's own control.
        for id in ["notif.sunnah", "islam.course", "islam.fajr", "app.launchtab"] {
            XCTAssertEqual(tip(id)?.isAvailable(), true, id)
        }
        let spotlight = TipCatalog.spotlight.map(\.id)
        XCTAssertTrue(spotlight.contains("notif.sunnah"))
        XCTAssertTrue(spotlight.contains("islam.fajr"))
    }

    func testPerAppWordingReadsAsBeforeInAlIslam() {
        XCTAssertEqual(tip("islam.askai")?.detail, "Ask AI answers from the Quran, the hadith collections, and the app's articles, on your device. Every citation opens its source, and wording it could not verify is marked as such.")
        XCTAssertEqual(tip("islam.font")?.detail, "The duʿāʾs, the dhikr, the 99 Names, and the alphabet share one Arabic font, chosen here. The hadith books use this font too.")
        XCTAssertEqual(tip("islam.journal")?.title, "A journal that gathers your notes")
        XCTAssertEqual(tip("islam.journal")?.detail, "The Islamic Journal collects the notes you leave on āyahs and hadiths beside your own entries. Swipe an entry to favorite or delete it, and export everything as text from its menu.")
        XCTAssertEqual(tip("app.advanced")?.detail, "Prayer Calculation keeps its fine-tuning (custom angles, the high latitude rule) behind Show Advanced Settings, at its foot. Every other screen shows everything it has, with the rarely needed parts one door down. A search result or a tip marked Advanced turns the switch on for you.")
        XCTAssertEqual(tip("app.simple")?.detail, "Simple Mode keeps each tab to its essentials. Shortcuts move into a ⋯ menu at the top of the tab or into Settings, and extras like Need a Hand? and At a Glance step aside. Nothing is turned off, and turning it back off brings everything back. The Simple Mode page in Settings lists every shortcut and where it went.")
        XCTAssertEqual(tip("app.helpdoors")?.detail, "Need a Hand? is among the buttons at the top of each tab until you first open it, then in the tab's ⋯ menu: questions with the settings that answer them, then the tab's unique and beginner features. Need Help Praying? on the prayer times opens Nagging Mode, Need Help Reading? on the Quran answers with Arabic Beginner Mode, and Reading in One Language? on the hadith picks the Arabic, the English or both. Hold a question for a quick switch.")
        XCTAssertEqual(tip("app.helpdoors")?.place, "Adhan, Quran, Hadith and Islam tabs")
        XCTAssertEqual(TipCatalog.searchHint, "\"adhān\", \"tajwīd\" or \"widget\"")
    }

    /// The two feature lists on every settings page (2026-10-26) are settings lists: every row opens a
    /// setting, Unique Features is exactly the Settings tab's cards, and Beginner Features is the tips
    /// written for a new Muslim or an Arabic learner, in the catalogue's area order.
    func testFeatureListsAreSettingsLists() {
        XCTAssertEqual(FeatureList.unique.tips.map(\.id), TipCatalog.spotlight.map(\.id))
        XCTAssertEqual(FeatureList.beginner.tips.map(\.id),
                       ["notif.nagging", "notif.meanings", "quran.beginnermode", "quran.transliteration", "quran.wordtap",
                        "hadith.onelanguage", "islam.letters", "app.simple", "app.aboutyou", "app.helpdoors"])
        for tip in FeatureList.unique.tips + FeatureList.beginner.tips {
            XCTAssertNotNil(tip.destination, "\(tip.id) has no setting to open")
        }
        for list in FeatureList.allCases {
            XCTAssertFalse(list.caption.isEmpty, list.rawValue)
        }
        XCTAssertEqual(SettingsSearchEntry.featureListEntries.count, 2)
        if case .featureList(let list)? = SettingsSearchEntry.featureListEntries.first?.destination {
            XCTAssertEqual(list, .unique)
        } else {
            XCTFail("the Unique Features entry opens the Unique Features list")
        }
    }

    /// The Settings hub, the tips and the tutorials show the Islam area in its tab's own color.
    func testIslamWearsItsTabsColour() {
        XCTAssertEqual(TipArea.islam.tint, SettingsTint.islam)
        XCTAssertEqual(SettingsTint.islam, AccentColor.placeSwatches.last)
    }

    /// The 2026-10-19 audit: the features that had shipped without a tip have one, Test Mode's opens the
    /// screen that owns it and joins the Settings-tab cards, and the reworded tips say what changed.
    /// The count is pinned on purpose: a new tip is a conscious addition (the App Store copy quotes it).
    func testOctoberFeaturesHaveTips() {
        for id in ["quran.testmode", "quran.history", "quran.awake", "quran.controls", "adhan.controls",
                   "app.menushortcuts", "islam.locators"] {
            XCTAssertNotNil(tip(id), id)
        }
        // 163 until 2026-11-18, when the rebuilt Prayer Tracker brought five: the week on the card, the
        // whole-day fill, the make-up list, congregation and Sunnah prayers, and the tracker widget.
        // 169 since 2026-11-19: the recitation speed (a reader's request).
        // 170 since 2026-12-15: tapping the sky opens it full screen; 171 the same day: Your Stats;
        // 172 the same day: Qiraat Stats; 173 the same day: the madds of the ten; 174 on 12-16: the explorer's threads;
        // 178 the same day: the pictures pages, the family tree, the locators' radar and the wallpaper maker;
        // 179 since 2026-12-20: whose grades to go by.
        // 178 since 2026-12-24: folding the page's controls away is gone, and its tip with it.
        // 180 the same day: the grammar's three resources, and a Foundations page shown as slides.
        // 183 since 2026-12-25: the Qiblah and the sky in AR, and the Kaaba in 3D.
        // 184 since 2026-12-26: the shadow stick in the sky's AR view.
        // 185 the same day: the stars by their Arabic names.
        // 186 the same day: the AR button that lists every AR view.
        // 185 the same day: the bars no longer shrink on a scroll, so their tip is gone.
        // 188 since 2026-12-27: where to look for the new crescent, the longest and shortest day, the Hajj map.
        // 189 since 2026-12-29: The Rules of the Ten.
        XCTAssertNotNil(tip("quran.speed"))
        XCTAssertNotNil(tip("adhan.skyday"))
        XCTAssertNotNil(tip("app.numbers"))
        XCTAssertNotNil(tip("quran.qiraatnumbers"))
        XCTAssertNotNil(tip("quran.madds")); XCTAssertNotNil(tip("quran.rulesoften"))
        for id in ["islam.pictures", "islam.familytree", "islam.radar", "islam.wallpapermaker"] { XCTAssertNotNil(tip(id), id) }
        XCTAssertNotNil(tip("hadith.grader"))
        for id in ["islam.grammar", "islam.slides"] { XCTAssertNotNil(tip(id), id) }
        for id in ["adhan.arqibla", "adhan.arsky", "islam.kaaba3d"] { XCTAssertNotNil(tip(id), id) }
        for id in ["adhan.arshadow", "adhan.arstars", "adhan.arhub"] { XCTAssertNotNil(tip(id), id) }
        for id in ["adhan.arcrescent", "adhan.aryear", "islam.hajj3d"] { XCTAssertNotNil(tip(id), id) }
        XCTAssertEqual(TipCatalog.all.count, 189)
        for id in ["adhan.trackerweek", "adhan.trackerwholeday", "adhan.trackermakeup", "adhan.trackerextras",
                   "adhan.trackerwidget"] {
            XCTAssertNotNil(tip(id), id)
        }

        if case .quranPage(let page)? = tip("quran.testmode")?.destination {
            XCTAssertEqual(page, .testMode)
        } else {
            XCTFail("Test Mode's tip opens Quran Settings, Test Mode")
        }
        XCTAssertEqual(tip("quran.testmode")?.tour, true)
        let spotlight = TipCatalog.spotlight.map(\.id)
        XCTAssertEqual(spotlight.count, 13)
        XCTAssertEqual(spotlight.prefix(3), ["notif.nagging", "adhan.travel", "quran.wordtap"],
                       "the welcome's discover page names the first three cards")
        XCTAssertTrue(spotlight.contains("quran.testmode"))

        XCTAssertEqual(tip("quran.planner")?.title, "Plan a khatm, or a revision")
        XCTAssertEqual(tip("quran.sort")?.title, "Many ways to sort")
        XCTAssertTrue(tip("quran.range")?.detail.contains("Play Range") == true)
        XCTAssertTrue(tip("quran.nowplaying")?.detail.contains("Range Āyahs") == true)
        XCTAssertTrue(tip("adhan.stopadhan")?.detail.contains("Play Automatically") == true)
        XCTAssertTrue(tip("adhan.weather")?.detail.contains("Try Another Sky") == true)
        XCTAssertEqual(tip("app.menushortcuts")?.detail, "Touch and hold the ⋯ menu at the top of the Quran, Hadith, Islam, and Settings tabs to switch between the grid and the list without opening it. A single tap opens the whole menu at once.")
    }
}

/// The Credits page (2026-12-29): a first page of doors, one page per part. A row puts the two halves of a
/// credit's title on two lines ("What it is: Whose it is"), and Settings search opens a credit on its part's page.
final class CreditsTests: XCTestCase {
    func testEveryCreditHasAPageAndIsOnItOnce() {
        let ids = CreditItem.all.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count, "search finds a credit by its id")
        XCTAssertEqual(CreditItem.partsPresent.flatMap { CreditItem.inPart($0) }.map(\.id).sorted(), ids.sorted())
        XCTAssertEqual(CreditItem.partsPresent, CreditItem.Part.allCases, "Al-Islam ships every part")
        XCTAssertGreaterThanOrEqual(ids.count, 66, "a credit was dropped")
    }

    /// Short pages: a part that grows past eight wants splitting, and one of a single credit is not a page.
    func testPartsStayShort() {
        for part in CreditItem.partsPresent {
            XCTAssertTrue((2...8).contains(CreditItem.inPart(part).count), part.rawValue)
        }
    }

    func testEveryRowSaysWhatItIsAndWhoseItIs() {
        for item in CreditItem.all {
            XCTAssertFalse(item.work.isEmpty, item.id)
            XCTAssertFalse(item.people?.isEmpty ?? true, "\(item.id): its title needs a colon, or a `who`")
            XCTAssertFalse(item.detail.isEmpty, item.id)
            XCTAssertNotNil(URL(string: item.url)?.host, item.id)
            XCTAssertFalse(item.site.isEmpty, item.id)
        }
    }

    func testSettingsSearchReachesEveryCredit() {
        let entries = SettingsSearchEntry.creditEntries.map(\.title)
        for item in CreditItem.all { XCTAssertTrue(entries.contains(item.title), item.id) }
    }
}

/// English is written left to right. 55 of its counted lines began with an invisible right-to-left mark meant for
/// Arabic, so "25 matches found" read "matches found 25" (2026-12-29; `drop_stray_direction_marks` in
/// Scripts/localize_catalog.py takes it off).
final class EnglishDirectionTests: XCTestCase {
    func testNoEnglishLineStartsRightToLeft() throws {
        let folder = try XCTUnwrap(Bundle.main.url(forResource: "en", withExtension: "lproj"))
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { ["strings", "stringsdict"].contains($0.pathExtension) }
        XCTAssertFalse(files.isEmpty)
        func check(_ value: Any, _ key: String) {
            if let text = value as? String { XCTAssertFalse(text.hasPrefix("\u{200F}"), key) }
            if let nested = value as? [String: Any] { nested.forEach { check($0.value, "\(key) \($0.key)") } }
        }
        for file in files {
            let table = try XCTUnwrap(NSDictionary(contentsOf: file) as? [String: Any], file.lastPathComponent)
            table.forEach { check($0.value, $0.key) }
        }
    }
}
