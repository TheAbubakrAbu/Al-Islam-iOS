#if os(iOS)
import SwiftUI

// About pages, one per tab (Abu, 2026-12-01: "Add an about button for adhan quran Hadith Islam rather
// than having the what is about stuff at the bottom and it opens a page showing it all"). The Hadith
// tab carried its five "What is the Sunnah?" doors as a section at its foot; the other tabs had none.
// Now every tab has an About capsule beside its Tutorial capsule (`TabHelpCapsules`), and the capsule
// pushes this page: a hero card saying what the tab's subject is, then the Islam tab's articles that
// answer it, grouped. Nothing here is new prose: every row opens an article that already exists
// (`IslamArticles.destination(for:)`), titled as the article titles itself.
//
// The tab is named by `TutorialTab`, the app's one list of its tabs (each app lists only the tabs it
// has). No em dashes and no spaced hyphens in any of this text (house rule).

/// One article an About page opens: its view's type name (the `IslamArticles` id), its title as the
/// article prints it, and a symbol for its row.
struct TabAboutArticle: Identifiable {
    let id: String
    let title: String
    let systemImage: String
}

/// A group of an About page: a header and its articles.
struct TabAboutGroup: Identifiable {
    let header: String
    let articles: [TabAboutArticle]
    var id: String { header }
}

extension TutorialTab {
    /// The About page's title, on its navigation bar.
    var aboutTitle: String {
        switch self {
        #if HAS_ADHAN
        case .adhan: return String(localized: "About Prayer")
        #endif
        #if HAS_QURAN
        case .quran: return String(localized: "About the Quran")
        #endif
        #if HAS_HADITH
        case .hadith: return String(localized: "About Hadith")
        #endif
        case .islam: return String(localized: "About Islam")
        }
    }

    /// The page's opening card.
    var aboutHero: (eyebrow: String, systemImage: String, headline: String, message: String) {
        switch self {
        #if HAS_ADHAN
        case .adhan:
            return (String(localized: "ABOUT PRAYER"), NewerSymbol.named("sun.horizon.fill"),
                    String(localized: "Why these times, and how to pray in them"),
                    String(localized: "Salaah is the second pillar of Islam, five prayers at times set by the sun. These pages explain the prayer, the adhan, praying away from home and the Islamic calendar."))
        #endif
        #if HAS_QURAN
        case .quran:
            return (String(localized: "ABOUT THE QURAN"), "book.closed.fill",
                    String(localized: "The words of Allah, revealed and preserved"),
                    String(localized: "What the Quran is, how it was revealed and compiled, and how it is recited. Each page is an article from the Islam tab."))
        #endif
        #if HAS_HADITH
        case .hadith:
            return (String(localized: "ABOUT HADITH & THE SUNNAH"), "text.book.closed.fill",
                    String(localized: "The Sunnah, and how it reached us"),
                    String(localized: "What the Sunnah and the hadiths are, the sciences that judge them, how they were preserved and an answer to those who reject them."))
        #endif
        case .islam:
            return (String(localized: "ABOUT ISLAM"), "moon.stars.fill",
                    String(localized: "What Islam is, from the beginning"),
                    String(localized: "What Islam and a Muslim are, who Allah and His Messenger are, and the pillars the religion stands on."))
        }
    }

    /// The page's articles, grouped.
    var aboutGroups: [TabAboutGroup] {
        switch self {
        #if HAS_ADHAN
        case .adhan:
            return [
                TabAboutGroup(header: String(localized: "THE PRAYER"), articles: [
                    TabAboutArticle(id: "SalahView", title: String(localized: "Salaah"), systemImage: "sun.max.fill"),
                    TabAboutArticle(id: "HowToPrayView", title: String(localized: "How to Pray"), systemImage: "figure.stand"),
                    TabAboutArticle(id: "WudhuView", title: String(localized: "How to Make WuDu"), systemImage: "drop.fill"),
                    TabAboutArticle(id: "AdhanOtherView", title: String(localized: "Adhan"), systemImage: "speaker.wave.2.fill"),
                    TabAboutArticle(id: "IqamahView", title: String(localized: "Iqaamah"), systemImage: "person.3.fill"),
                    TabAboutArticle(id: "JumuahView", title: String(localized: "Jumuah"), systemImage: "building.columns.fill"),
                    TabAboutArticle(id: "RawatibView", title: String(localized: "How to Pray the Sunnah Prayers"), systemImage: "plus.circle.fill"),
                ]),
                TabAboutGroup(header: String(localized: "AWAY FROM HOME"), articles: [
                    TabAboutArticle(id: "TravelPrayerView", title: String(localized: "How to Pray While Traveling"), systemImage: "suitcase.fill"),
                    TabAboutArticle(id: "CombinePrayersView", title: String(localized: "How to Combine Prayers While Traveling"), systemImage: "arrow.triangle.merge"),
                    TabAboutArticle(id: "PlanePrayerView", title: String(localized: "How to Pray on a Plane"), systemImage: "airplane.circle.fill"),
                    TabAboutArticle(id: "SickPrayerView", title: String(localized: "How to Pray When Sick"), systemImage: "bed.double.fill"),
                    TabAboutArticle(id: "MissedPrayerView", title: String(localized: "How to Make Up Missed Prayers"), systemImage: "clock.arrow.circlepath"),
                ]),
                TabAboutGroup(header: String(localized: "THE CALENDAR"), articles: [
                    TabAboutArticle(id: "HijriCalendarView", title: String(localized: "Hijri Calendar"), systemImage: "calendar"),
                    TabAboutArticle(id: "MoonSightingView", title: String(localized: "Sighting the New Month"), systemImage: "moon.fill"),
                    TabAboutArticle(id: "SacredMonthsView", title: String(localized: "The Sacred Months"), systemImage: "star.fill"),
                ]),
            ]
        #endif
        #if HAS_QURAN
        case .quran:
            return [
                TabAboutGroup(header: String(localized: "THE QURAN"), articles: [
                    TabAboutArticle(id: "QuranPillarView", title: String(localized: "What is the Quran?"), systemImage: "book.closed.fill"),
                    TabAboutArticle(id: "QuranRevealedPillarView", title: String(localized: "Revealed by Allah"), systemImage: "sparkles"),
                    TabAboutArticle(id: "QuranWordsPillarView", title: String(localized: "The Words of the Quran"), systemImage: "textformat.abc"),
                    TabAboutArticle(id: "MuqattaatPillarView", title: String(localized: "MuqaTTa‘aat Letters"), systemImage: "character.ar"),
                    TabAboutArticle(id: "JuzView", title: String(localized: "Thirty Juz"), systemImage: "square.grid.3x3.fill"),
                    TabAboutArticle(id: "TafsirView", title: String(localized: "Tafsir"), systemImage: "text.magnifyingglass"),
                ]),
                TabAboutGroup(header: String(localized: "PRESERVATION"), articles: [
                    TabAboutArticle(id: "CompileView", title: String(localized: "Compilation of the Quran"), systemImage: "books.vertical.fill"),
                    TabAboutArticle(id: "PreservationMemoryView", title: String(localized: "Preserved in the Hearts"), systemImage: "heart.fill"),
                    TabAboutArticle(id: "PreservationWritingView", title: String(localized: "Written in His Lifetime"), systemImage: NewerSymbol.named("pencil.and.scribble")),
                    TabAboutArticle(id: "PreservationManuscriptsView", title: String(localized: "The Oldest Manuscripts"), systemImage: "scroll.fill"),
                    TabAboutArticle(id: "PreservationClaimsView", title: String(localized: "Answering the Claims of Corruption"), systemImage: "checkmark.shield.fill"),
                ]),
                TabAboutGroup(header: String(localized: "RECITATION"), articles: [
                    TabAboutArticle(id: "TajweedView", title: String(localized: "Tajweed"), systemImage: "waveform"),
                    TabAboutArticle(id: "AhrufView", title: String(localized: "7 AHruf (Modes)"), systemImage: "7.circle.fill"),
                    TabAboutArticle(id: "QiraatView", title: String(localized: "10 Qiraat (Recitations)"), systemImage: "arrow.left.and.right.text.vertical"),
                    TabAboutArticle(id: "QiraatContradictView", title: String(localized: "Do the Qiraat Contradict?"), systemImage: "questionmark.circle.fill"),
                ]),
            ]
        #endif
        #if HAS_HADITH
        // The five pages the tab's foot carried until 2026-12-01, in the same order.
        case .hadith:
            return [
                TabAboutGroup(header: String(localized: "THE SUNNAH AND ITS SCIENCES"), articles: [
                    TabAboutArticle(id: "SunnahPillarView", title: String(localized: "What is the Sunnah?"), systemImage: "sun.max.fill"),
                    TabAboutArticle(id: "HadithPillarView", title: String(localized: "What are Hadiths?"), systemImage: "text.quote"),
                    TabAboutArticle(id: "HadithSciencesView", title: String(localized: "The Sciences of Hadith"), systemImage: "graduationcap.fill"),
                    TabAboutArticle(id: "HadithPreservationView", title: String(localized: "How the Hadith Were Preserved"), systemImage: "archivebox.fill"),
                    TabAboutArticle(id: "HadithRejectorsView", title: String(localized: "Answering the Hadith Rejectors"), systemImage: "checkmark.shield.fill"),
                ]),
            ]
        #endif
        case .islam:
            return [
                TabAboutGroup(header: String(localized: "THE BASICS"), articles: [
                    TabAboutArticle(id: "IslamPillarView", title: String(localized: "What is Islam?"), systemImage: "moon.stars.fill"),
                    TabAboutArticle(id: "MuslimPillarView", title: String(localized: "What is a Muslim?"), systemImage: "person.fill"),
                    TabAboutArticle(id: "AllahPillarView", title: String(localized: "Who is Allah?"), systemImage: "sparkles"),
                    TabAboutArticle(id: "ProphetPillarView", title: String(localized: "Who is the Prophet?"), systemImage: "person.crop.circle.fill"),
                    TabAboutArticle(id: "GodPillarView", title: String(localized: "Does God Exist?"), systemImage: "questionmark.circle.fill"),
                ]),
                TabAboutGroup(header: String(localized: "THE PILLARS"), articles: [
                    TabAboutArticle(id: "FivePillarsOverviewView", title: String(localized: "The 5 Pillars of Islam"), systemImage: "building.columns.fill"),
                    TabAboutArticle(id: "SixPillarsOverviewView", title: String(localized: "The 6 Pillars of Iman"), systemImage: "heart.fill"),
                    TabAboutArticle(id: "ThreePillarsOverviewView", title: String(localized: "The 3 Pillars of TawHeed"), systemImage: "1.circle.fill"),
                ]),
                TabAboutGroup(header: String(localized: "BECOMING MUSLIM"), articles: [
                    TabAboutArticle(id: "BecomeMuslimView", title: String(localized: "How to Become a Muslim"), systemImage: "hand.raised.fill"),
                ]),
            ]
        }
    }
}

extension TutorialTab {
    /// The painting its About page opens on.
    var aboutScene: String {
        switch self {
        case .adhan: return "adhan"
        case .quran: return "openMushaf"
        case .hadith: return "library"
        default: return "masjidGate"
        }
    }
}

/// A tab's About page, pushed from its About capsule.
struct TabAboutView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    let tab: TutorialTab

    var body: some View {
        let hero = tab.aboutHero
        List {
            ResourceHeroSection(ResourceHero(eyebrow: hero.eyebrow, systemImage: hero.systemImage,
                                             headline: hero.headline, message: hero.message).scene(tab.aboutScene).folding(.message))

            ForEach(tab.aboutGroups) { group in
                Section {
                    ForEach(group.articles) { article in
                        // One link per row: each article is a row of its own (`one-link-per-list-row`).
                        NavigationLink(destination: LazyDestination {
                            IslamArticles.destination(for: article.id) ?? AnyView(EmptyView())
                        }) {
                            SettingsRowLabel(title: article.title, systemImage: article.systemImage,
                                             tint: tab.tint, titleLineLimit: 2)
                        }
                        .tint(settings.accentColor.color)
                    }
                } header: {
                    Text(group.header)
                }
            }

            numbersSection

            Section {
                EmptyView()
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    // The pages are Islam-tab articles, English in every language (`EnglishOnly`).
                    if EnglishOnly.isShown {
                        Label("These pages are available in English only.", systemImage: "globe")
                    }
                    Text("“Pillars & Beliefs” holds the Five Pillars of Islam and the Six Pillars of Iman. “How-To Guides” walks you through wudu, salah, Jumuah and more.")
                }
            }
        }
        .applyConditionalListStyle()
        .navigationTitle(tab.aboutTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The tab's figures as charts (Abu, 2026-12-06: "add diagrams and whatnot to other places too
    /// everywhere"): the Quran's surahs, the hadith shelf's chains and narrators. Their own pages, not
    /// articles, so they sit under the articles in a section of their own.
    @ViewBuilder
    private var numbersSection: some View {
        switch tab {
        #if HAS_QURAN
        case .quran:
            numbersDoor(String(localized: "Quran Stats"),
                        subtitle: String(localized: "The mushaf as a wheel, surah and ayah lengths, the order of revelation, the broken letters")) {
                StatsHost(.quran)
            }
        #endif
        #if HAS_HADITH
        case .hadith:
            numbersDoor(String(localized: "Hadith Stats"),
                        subtitle: String(localized: "Chain lengths, kinds and narrators as charts")) {
                StatsHost(.hadith)
            }
        #endif
        case .islam:
            numbersDoor(String(localized: "Islam Stats"),
                        subtitle: String(localized: "The articles, the duas and every resource\u{2019}s pictures")) {
                StatsHost(.islam)
            }
        default:
            EmptyView()
        }
    }

    private func numbersDoor<Destination: View>(_ title: String, subtitle: String,
                                                @ViewBuilder destination: @escaping () -> Destination) -> some View {
        Section {
            NavigationLink(destination: LazyDestination { destination() }) {
                SettingsRowLabel(title: title, systemImage: "chart.bar.xaxis", subtitle: subtitle,
                                 tint: tab.tint, titleLineLimit: 2)
            }
            .tint(settings.accentColor.color)
        } header: {
            Text("STATS")
        }
    }
}

/// A tab's capsule row, its Tutorial and About first (Abu, 2026-12-01: "Put tutorial in summary for
/// Quran Hadith and adhan and Islam and for adhan add something similar underneath location", then "make
/// it where everywhere its all one row horizotnal scroll tutorial and about come first but after clicking
/// tutorial it disappears as i mentioned"). The Quran and Hadith rows close their summaries, the Adhan
/// row sits under the location, the Islam row closes TODAY.
///
/// The Tutorial capsule goes once the tab's tutorial has been opened, from it or from anywhere else that
/// answers the tab's first-visit nudge (the ⋯ menu, the welcome; `tutorialNudgeSeen`). The tutorial's last card says where it lives after that: the ⋯
/// menu and Settings › Tutorials. About stays.
///
/// Need a Hand? follows About (2026-12-01): the tab's questions moved off the tab into the sheet this
/// capsule opens (HelpDoors.swift). Its first open takes the capsule away, as the Tutorial's does
/// (2026-12-12), by turning off its settings page's switch, which brings it back. The ⋯ menu always has it.
struct TabCapsuleRow: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    /// The slice that publishes `tutorialNudgesSeen` and `helpDoorsHidden`, so the
    /// Tutorial capsule leaves as the tutorial opens over it and Need a Hand? follows its switch.
    @ObservedObject private var systemSettings = SystemSettings.shared

    let tab: TutorialTab
    /// The tab's own doors, after the Tutorial and About.
    let doors: [TabDoorCapsule]
    var underTiles: Bool = false
    /// Opens one of the Islam tab's resources on this tab's stack. The tab owns the push (on its
    /// List: a lazy row's destination never fires); nil leaves the resources off the row.
    var openResource: ((TabResource) -> Void)? = nil
    let openAbout: () -> Void

    var body: some View {
        TabDoorCapsules(doors: allDoors, underTiles: underTiles)
    }

    private var allDoors: [TabDoorCapsule] {
        let help = TabHelpCapsules.doors(for: tab, openAbout: openAbout)
        // Multicolor leaves these in the quiet ink, so the tab's own doors are what stands out.
        guard Settings.shared.wearsMulticolor else { return help + doors + resourceDoors }
        return help.map(quieted) + doors + resourceDoors.map(quieted)
    }

    private func quieted(_ door: TabDoorCapsule) -> TabDoorCapsule {
        TabDoorCapsule(door.title, systemImage: door.systemImage, tint: Settings.shared.quietInk, action: door.action)
    }

    /// The tab's related resources, after its own doors: ONE capsule that opens them all on a page of
    /// their own (Abu, 2026-12-08: "instead of having all of those reosucres as tab buttons in adhan
    /// like dhikr after prayer tasbih counter etc and the sam thing for quran and hadith lets instead
    /// have them all be in one for each tab ... Just so its less messy adn cleaner"). Until then each
    /// resource was a capsule of its own at the row's end, four on the Adhan tab.
    private var resourceDoors: [TabDoorCapsule] {
        guard let openResource, !tab.resourceRows.isEmpty else { return [] }
        let page = TabResource.page(tab)
        guard let symbol = page.systemImage else { return [] }
        return [TabDoorCapsule(page.capsuleTitle, systemImage: symbol) { openResource(page) }]
    }
}

// MARK: - Related resources

/// One of the Islam tab's resources, linked from the tab it belongs with (Abu, 2026-12-06: "Maybe
/// include some things in each tab from Islamic resources that relates. Like for Quran put preservation
/// of Quran for Hadith science of Hadith for adhan dhikr after prayer, rakah counter etc"). They are
/// listed on the tab's Resources page (`TabResourcesView`), which one capsule at the end of the tab's
/// row opens; each row pushes the resource on the tab's own stack, the same screen the Islam tab opens
/// (`IslamView.openedElsewhere`), so Back returns to the tab and not to the Islam tab.
enum TabResource: Hashable, Identifiable {
    /// A resource of the Islam tab's grid, by its `IslamDestination` raw value.
    case islam(String)
    /// The Fortress of the Muslim's "After Salaah" collection, the dhikr said after the prayer: one
    /// collection inside the Duas resource, opened straight.
    case afterSalahAdhkar
    /// The tab's Resources page itself, every resource above it lists (2026-12-08).
    case page(TutorialTab)
    /// Every AR view on one page (ARHubPage.swift), behind a tab's AR capsule (2026-12-26).
    case arViews

    var id: String {
        switch self {
        case .islam(let raw): return raw
        case .afterSalahAdhkar: return "afterSalahAdhkar"
        case .page(let tab): return "resources.\(tab.rawValue)"
        case .arViews: return "arViews"
        }
    }

    /// The Resources capsule's name. Since 2026-12-08 the page's capsule is the only one a tab draws.
    var capsuleTitle: String {
        switch self {
        case .page(let tab): return tab.resourcesTitle
        case .arViews: return ARAvailability.doorTitle
        case .afterSalahAdhkar: return String(localized: "Dhikr After Prayer")
        case .islam(let raw): return IslamView.resourceInfo(raw)?.title ?? raw
        }
    }

    /// Nil when this build does not carry it, and it is then left off.
    var systemImage: String? {
        switch self {
        case .islam(let raw): return IslamView.resourceSymbol(raw)
        case .afterSalahAdhkar: return HisnDuasStore.isBundled ? "hands.sparkles.fill" : nil
        case .page: return "square.grid.2x2"
        case .arViews: return ARAvailability.doorSymbol
        }
    }
}

/// What the Islam tab tells about a resource, for another tab's Resources page
/// (`IslamView.resourceInfo`): its row's name and caption, and the Islam-tab section it sits in.
struct IslamResourceInfo {
    let title: String
    let subtitle: String
    let systemImage: String
    /// The Islam tab's section header ("WORSHIP & REMEMBRANCE"), as the reader sees it.
    let section: String
    let sectionSymbol: String
    /// Where that section stands on the Islam tab, so the page lists its sections in the same order.
    let sectionOrder: Int
    let readsEnglishOnly: Bool
}

/// One row of a tab's Resources page.
struct TabResourceRow: Identifiable {
    let resource: TabResource
    let title: String
    let subtitle: String
    let systemImage: String
    let section: String
    let sectionSymbol: String
    let sectionOrder: Int
    let readsEnglishOnly: Bool
    var id: String { resource.id }
}

extension TutorialTab {
    /// The Resources page's title, and its capsule's name (Abu, 2026-12-08: "called like Quran
    /// reosurces hadith resoruces adhan resources").
    var resourcesTitle: String {
        switch self {
        #if HAS_ADHAN
        case .adhan: return String(localized: "Adhan Resources")
        #endif
        #if HAS_QURAN
        case .quran: return String(localized: "Quran Resources")
        #endif
        #if HAS_HADITH
        case .hadith: return String(localized: "Hadith Resources")
        #endif
        case .islam: return String(localized: "Resources")
        }
    }

    /// The Islam tab's resources this tab's Resources page lists. The Islam tab is their home and
    /// lists none. Until 2026-12-08 these were capsules on the tab's row, so there was room for three
    /// or four; the page has room for every resource that belongs with the tab: the Adhan tab's
    /// remembrance, counters, guides and mosques, the Quran tab's whole ARABIC & TAJWEED shelf and the
    /// two pages about the Quran, the Hadith tab's duas, sciences, Sunnahs, Sahabah and prophecies.
    var relatedResources: [TabResource] {
        switch self {
        #if HAS_ADHAN
        case .adhan:
            return [.afterSalahAdhkar, .islam("commonAdhkar"), .islam("tasbihCounter"), .islam("rakahCounter"),
                    .islam("masjidLocator"), .islam("howToGuides")]
        #endif
        #if HAS_QURAN
        case .quran:
            return [.islam("arabicAlphabet"), .islam("quranWords"), .islam("grammarFoundations"), .islam("arabicGrammar"),
                    .islam("tajweedFoundations"), .islam("tajweedCourse"), .islam("quranPreservation"),
                    .islam("miraclesOfQuran")]
        #endif
        #if HAS_HADITH
        case .hadith:
            return [.islam("commonDuas"), .islam("hadithScience"), .islam("sunnahsOfProphet"),
                    .islam("sahabahAndSalaf"), .islam("propheciesOfProphet")]
        #endif
        case .islam:
            return []
        }
    }

    /// `relatedResources` as the page draws them, each with the Islam tab's name, caption and section;
    /// those this build does not carry are left off. The dhikr after the prayer sits with the Islam
    /// tab's Dhikr, whose section it shares.
    var resourceRows: [TabResourceRow] {
        relatedResources.compactMap { resource in
            switch resource {
            case .islam(let raw):
                guard let info = IslamView.resourceInfo(raw) else { return nil }
                return TabResourceRow(resource: resource, title: info.title, subtitle: info.subtitle,
                                      systemImage: info.systemImage, section: info.section,
                                      sectionSymbol: info.sectionSymbol, sectionOrder: info.sectionOrder,
                                      readsEnglishOnly: info.readsEnglishOnly)
            case .afterSalahAdhkar:
                guard let symbol = resource.systemImage, let home = IslamView.resourceInfo("commonAdhkar") else { return nil }
                return TabResourceRow(resource: resource, title: resource.capsuleTitle,
                                      subtitle: String(localized: "The adhkar said after each prayer"),
                                      systemImage: symbol, section: home.section, sectionSymbol: home.sectionSymbol,
                                      sectionOrder: home.sectionOrder, readsEnglishOnly: false)
            case .page, .arViews:
                return nil
            }
        }
    }
}

/// A tab's Resources page: the Islam tab's resources that belong with the tab, under the Islam tab's
/// own section headers and in its order, each row the name and one-line caption its full row there
/// shows. Pushed from the Resources capsule on the tab's stack; each row pushes its resource on.
struct TabResourcesView: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    private let settings = Settings.shared

    let tab: TutorialTab

    private struct ResourceSection: Identifiable {
        let header: String
        let symbol: String
        let order: Int
        var rows: [TabResourceRow]
        var id: String { header }
    }

    /// The rows by section, the sections in the Islam tab's order, the rows in `relatedResources`'s.
    private var groups: [ResourceSection] {
        var groups: [ResourceSection] = []
        for row in tab.resourceRows {
            if let index = groups.firstIndex(where: { $0.header == row.section }) {
                groups[index].rows.append(row)
            } else {
                groups.append(ResourceSection(header: row.section, symbol: row.sectionSymbol, order: row.sectionOrder, rows: [row]))
            }
        }
        return groups.sorted { $0.order < $1.order }
    }

    var body: some View {
        List {
            ForEach(groups) { group in
                Section(header: SectionIconHeader(group.header, icon: group.symbol)) {
                    ForEach(group.rows) { row in
                        // One link per row (`one-link-per-list-row`).
                        NavigationLink(destination: LazyDestination { TabResourceScreen(resource: row.resource) }) {
                            SettingsRowLabel(title: row.title, systemImage: row.systemImage, subtitle: row.subtitle,
                                             tint: tab.tint,
                                             accessory: row.readsEnglishOnly && EnglishOnly.isShown ? AnyView(EnglishOnlyTag()) : nil)
                        }
                        .tint(settings.accentColor.color)
                    }
                }
            }
        }
        .applyConditionalListStyle()
        .navigationTitle(tab.resourcesTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The screen a Resources capsule or row pushes.
struct TabResourceScreen: View {
    let resource: TabResource

    var body: some View {
        switch resource {
        case .islam(let raw):
            IslamView.openedElsewhere(raw)
        case .afterSalahAdhkar:
            AfterSalahAdhkarScreen()
        case .page(let tab):
            TabResourcesView(tab: tab)
        case .arViews:
            ARHubPage()
        }
    }
}

/// The dhikr after the prayer: Hisn al-Muslim's "After Salaah" collection, on the page every dua
/// collection opens on (rows, search, listen-all, the walkthrough). The pack parses off the main
/// thread the first time; until it lands the page is the plain background, no spinner (a parse of a
/// fraction of a second).
private struct AfterSalahAdhkarScreen: View {
    @State private var library = HisnDuasStore.shared.libraryIfLoaded
    /// The parse has answered, with a library or without one.
    @State private var settled = HisnDuasStore.shared.libraryIfLoaded != nil

    var body: some View {
        Group {
            if let library, let shelf = library.collections.first(where: { $0.id == "after-prayer" }) {
                DuaCollectionView(collection: HisnDuaLibraryView.collection(for: shelf, library: library))
            } else if settled {
                // No pack, or no such collection in it: the Dhikr resource, which holds the same
                // remembrances among the rest.
                IslamView.openedElsewhere("commonAdhkar")
            } else {
                Color.clear
            }
        }
        .task {
            guard !settled else { return }
            library = await Task.detached(priority: .userInitiated) { HisnDuasStore.shared.loaded() }.value
            settled = true
        }
    }
}

/// The tab's Tutorial (until it has been opened), About and Need a Hand? as capsules. The tutorial goes
/// through its one presenter, which also answers the tab's first-visit nudge and so takes this capsule
/// away; Need a Hand? goes through its own (`HelpDoorsPresenter`), on the same root.
@MainActor
enum TabHelpCapsules {
    static func doors(for tab: TutorialTab, openAbout: @escaping () -> Void) -> [TabDoorCapsule] {
        let settings = Settings.shared
        var doors: [TabDoorCapsule] = []
        if !settings.tutorialNudgeSeen(tab) {
            doors.append(TabDoorCapsule(String(localized: "Tutorial"), systemImage: TutorialTab.doorSymbol) {
                TabTutorialPresenter.shared.open(tab)
            })
        }
        doors.append(TabDoorCapsule(String(localized: "About"), systemImage: "info.circle.fill", action: openAbout))
        let area = tab.helpDoorArea
        if settings.showsHelpDoors(area) {
            doors.append(TabDoorCapsule(String(localized: "Need a Hand?"), systemImage: "questionmark.circle.fill") {
                HelpDoorsPresenter.shared.open(area)
            })
        }
        return doors
    }
}
#endif
