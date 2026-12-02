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
            return (String(localized: "ABOUT PRAYER"), "sun.horizon.fill",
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
                    TabAboutArticle(id: "TravelPrayerView", title: String(localized: "How to Pray While Traveling"), systemImage: "airplane"),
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
                    TabAboutArticle(id: "PreservationWritingView", title: String(localized: "Written in His Lifetime"), systemImage: "pencil.and.scribble"),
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

/// A tab's About page, pushed from its About capsule.
struct TabAboutView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    let tab: TutorialTab

    var body: some View {
        let hero = tab.aboutHero
        List {
            ResourceHeroSection(ResourceHero(eyebrow: hero.eyebrow, systemImage: hero.systemImage,
                                             headline: hero.headline, message: hero.message))

            ForEach(tab.aboutGroups) { group in
                Section {
                    ForEach(group.articles) { article in
                        // One link per row: each article is a row of its own (`one-link-per-list-row`).
                        NavigationLink(destination: LazyDestination {
                            IslamArticles.destination(for: article.id) ?? AnyView(EmptyView())
                        }) {
                            SettingsRowLabel(title: article.title, systemImage: article.systemImage,
                                             tint: tab.tint, secondaryTint: tab.secondaryTint, titleLineLimit: 2)
                        }
                        .tint(settings.accentColor.color)
                    }
                } header: {
                    Text(group.header)
                }
            }

            Section {
                EmptyView()
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    // The pages are Islam-tab articles, English in every language (`EnglishOnly`).
                    if EnglishOnly.isShown {
                        Label("These pages are available in English only.", systemImage: "globe")
                    }
                    Text("Learn more under Al-Islam → Pillars and Beliefs.")
                }
            }
        }
        .applyConditionalListStyle()
        .navigationTitle(tab.aboutTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A tab's capsule row, its Tutorial and About first (Abu, 2026-12-01: "Put tutorial in summary for
/// Quran Hadith and adhan and Islam and for adhan add something similar underneath location", then "make
/// it where everywhere its all one row horizotnal scroll tutorial and about come first but after clicking
/// tutorial it disappears as i mentioned"). The Quran and Hadith rows close their summaries, the Adhan
/// row sits under the location, the Islam row closes TODAY.
///
/// The Tutorial capsule goes once the tab's tutorial has been opened, from it or from anywhere else that
/// answers the tab's first-visit nudge (the ⋯ menu, the welcome; `tutorialNudgeSeen`), or once the
/// Simple Mode nudge card was closed. The tutorial's last card says where it lives after that: the ⋯
/// menu and Settings › Tutorials. About stays.
///
/// Need a Hand? follows About (2026-12-01): the tab's questions moved off the tab into the sheet this
/// capsule opens (HelpDoors.swift). Its settings page's switch takes the capsule away, and Simple Mode
/// leaves it out, as it left the section out.
struct TabCapsuleRow: View {
    /// The slice that publishes `tutorialNudgesSeen`, `helpDoorsHidden` and `simpleMode`, so the
    /// Tutorial capsule leaves as the tutorial opens over it and Need a Hand? follows its switch.
    @ObservedObject private var systemSettings = SystemSettings.shared

    let tab: TutorialTab
    /// The tab's own doors, after the Tutorial and About.
    let doors: [TabDoorCapsule]
    var underTiles: Bool = false
    let openAbout: () -> Void

    var body: some View {
        TabDoorCapsules(doors: TabHelpCapsules.doors(for: tab, openAbout: openAbout) + doors, underTiles: underTiles)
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
        if settings.showsHelpDoors(area), !settings.hides(.needAHand) {
            doors.append(TabDoorCapsule(String(localized: "Need a Hand?"), systemImage: "questionmark.circle.fill") {
                HelpDoorsPresenter.shared.open(area)
            })
        }
        return doors
    }
}
#endif
