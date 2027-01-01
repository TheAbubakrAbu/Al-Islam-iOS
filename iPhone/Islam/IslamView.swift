import SwiftUI

/// The card at the top of three index screens (`ResourceHero`): Pillars & Beliefs, the How-To Guides and
/// Tajweed Foundations. Kept here, once, because the Islam tab's search reads them as the resource's own
/// words (`IslamDestination.searchKeywords`): an index screen is no article, so its card was the one
/// visible text no search reached (Abu, 2026-11-29, quoting what search still skipped: "the headers at
/// the top of the index screens").
struct IslamIndexHero {
    let eyebrow: String
    let headline: String
    let source: String
    let message: String

    var words: [String] { [eyebrow, headline, source, message] }

    /// English, as the page is (Pillars & Beliefs reads English in every language).
    static let pillars = IslamIndexHero(
        eyebrow: "THE FOUNDATIONS",
        headline: "Indeed, the religion in the sight of Allah is Islam.",
        source: "Quran 3:19",
        // No figures: the building under it already counts the five and the six.
        // The hadith sciences and the answers to other paths left for their own resources on 2026-11-30.
        message: "The five pillars of Islam, the six of īmān and the three of tawḥīd, then the Quran, history, the scholars and the way of the Salaf. Tap a pillar to open it."
    )

    /// English, as the guides are.
    static let guides = IslamIndexHero(
        eyebrow: "THE ESSENTIALS, IN ORDER",
        headline: "And I did not create the jinn and mankind except to worship Me.",
        source: "Quran 51:56",
        message: "Purify, pray, fast, give and make the pilgrimage: tap a step for its guide, each with the Quran and the Sunnah behind it."
    )

    /// In the interface language, as the Grammar Foundations pages are.
    static var grammar: IslamIndexHero {
        IslamIndexHero(
            eyebrow: String(localized: "EVERY IDEA, ONE PAGE EACH"),
            headline: String(localized: "Indeed, We have sent it down as an Arabic Quran that you might understand."),
            source: String(localized: "Quran 12:2"),
            message: String(localized: "The grammar of the Quran\u{2019}s Arabic, one idea to a page: the idea in a sentence, one picture, and a few ayahs. Read one before a lesson, or show it as slides to someone you are teaching. Tap a color to open the page on the job it marks.")
        )
    }

    /// In the interface language, as the Tajweed Foundations pages are.
    static var tajweed: IslamIndexHero {
        IslamIndexHero(
            eyebrow: String(localized: "EVERY RULE, ONE PAGE EACH"),
            headline: String(localized: "Those to whom We have given the Book recite it with its true recital."),
            source: String(localized: "Quran 2:121"),
            message: String(localized: "The rules of Hafs an Aasim, one topic to a page: where each letter is made and how it sounds, the rules that change it, and how to read them straight off the mushaf. Tap a color to open the rule it marks.")
        )
    }
}

struct IslamView: View {
    private let settings = Settings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// Show Riwayah / Qiraah (Settings > Quran), which lists the Qiraat Explorer row (`available`). Its
    /// own key, not the QuranDisplay slice, so no other Quran setting redraws the tab.
    @AppStorage("showOtherQiraatReciters") private var showsQiraat = false
    // No NamesViewModel observation: this body renders nothing from it, and observing it re-ran the
    // whole tab root when the 99 Names JSON finished its background load. NamesView observes it itself.
    #if os(iOS)
    // Split-view multitasking (Slide Over, 1/3 Split View, narrow Stage Manager windows) makes an iPad
    // window compact - the sidebar/detail layout must collapse to the iPhone shape there (see
    // `usesColumnNavigation`), or the split collapses onto a pre-selected detail with no way back.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// Two resource tiles across at the accessibility text sizes, where three cut the titles to
    /// "Tajweed Foundati..." and "Prophecies of..." (2026-09-27).
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// iPad: the split view's sidebar selection. Seeded from `-islamDestination` too, so the DEBUG
    /// hook lands on the resource in the detail column as it does on the iPhone stack (2026-09-06).
    @State private var selectedResource: IslamDestination? = Self.launchDestination ?? .arabicAlphabet
    /// Bumped when the SAME sidebar row is re-tapped: the detail stack is keyed on it, so the tap
    /// always lands (pops that section back to its root) instead of dying against unchanged state.
    @State private var islamDetailRefreshToken = 0
    /// The wide column on iPad and Mac, as the doors and the search rows of the sidebar open pages in it.
    @State private var detailColumn = DetailColumn()
    /// Programmatic pushes for the grid tiles (a `NavigationLink` inside a List row drags the row chevron
    /// into each tile; a path append does not).
    @State private var islamPath: [IslamDestination] = Self.launchDestination.map { [$0] } ?? []

    /// The tab's search: resources by name, and every Pillars & Beliefs / How-to article by title and
    /// by the prose inside it (IslamSearch.swift). Results replace the list while a query is typed.
    @State private var searchText = ""
    /// Apple Music-style bar minimization: true while scrolling down.
    @State private var barsCollapsed = false
    /// The TODAY section's doors (the Today screen, the day's dua, the Word of the Day), pushed from the
    /// List that hosts the section (`islamTodayDestination`).
    @State private var todayDoor: IslamTodayDoor?
    /// The resource row a result asked to scroll to ("Scroll To ..."), consumed once the search clears.
    @State private var scrollTarget: String?
    /// Where `scrollTarget` lands on screen: the top, unless a DEBUG scroll asked for the bottom.
    @State private var scrollAnchor: UnitPoint = .top
    @StateObject private var articleSearch = IslamArticleSearchModel()
    /// The filter row over the search results (`IslamSearchFilterBar`, 2026-11-24): Search In, Topics,
    /// Match, Words, Without, Best Match and which kinds of result show.
    @State private var searchFilters = IslamSearchFilters.remembered()
    /// A shared link's page (an article, a sunnah, a prophecy), pushed on the tab: the iPhone stack
    /// pushes it over the list, the iPad over the resource it belongs to (`openLinkedPage`).
    @State private var linkedPage: IslamLinkedPage?

    #if DEBUG
    /// `-islamOpenArticle <catalog id>` (with `-articleSection <HEADING>` alongside): what tapping an
    /// article result on this screen does, headlessly - the article's index pushed as a destination and
    /// the article on top of it - so the two-hop landing can be screenshot.
    @State private var debugOpenArticle = false

    private static var debugArticleRequest: (home: IslamArticleHome, request: IslamArticleOpenRequest)? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let idx = arguments.firstIndex(of: "-islamOpenArticle"), arguments.indices.contains(idx + 1),
              let entry = IslamArticleCatalog.byID[arguments[idx + 1]] else { return nil }
        var section: String?
        if let sectionIdx = arguments.firstIndex(of: "-articleSection"), arguments.indices.contains(sectionIdx + 1) {
            section = arguments[sectionIdx + 1]
        }
        return (entry.home, IslamArticleOpenRequest(id: entry.id, section: section))
    }
    #endif

    /// DEBUG launch argument `-islamDestination <rawValue>` (e.g. `namesOfAllah`): the resource is
    /// pushed as the tab appears, the only headless route into a resource page (see Settings.init).
    private static var launchDestination: IslamDestination? {
        #if DEBUG
        if let idx = ProcessInfo.processInfo.arguments.firstIndex(of: "-islamDestination"),
           ProcessInfo.processInfo.arguments.indices.contains(idx + 1) {
            return IslamDestination(rawValue: ProcessInfo.processInfo.arguments[idx + 1])
        }
        #endif
        return nil
    }

    /// Two side-by-side columns only when the window is actually wide enough - the Hadith tab's rule.
    private var usesColumnNavigation: Bool {
        guard #available(iOS 16.0, *) else { return false }
        guard horizontalSizeClass == .regular else { return false }
        return UIDevice.current.userInterfaceIdiom == .pad || UIDevice.current.userInterfaceIdiom == .mac
    }

    /// What re-identifies the iPad detail stack: the selected resource, or a re-tap of the same row.
    private struct IslamDetailIdentity: Hashable {
        let resource: IslamDestination
        let token: Int
    }

    private var islamDetailIdentity: IslamDetailIdentity {
        IslamDetailIdentity(resource: selectedResource ?? .arabicAlphabet, token: islamDetailRefreshToken)
    }

    /// String-backed so favorites persist by raw value, CaseIterable so the resource list, the grid, and the
    /// favorites section all draw from one source of truth instead of three hand-maintained row lists.
    private enum IslamDestination: String, Hashable, CaseIterable {
        // The cases are listed in the order the tab draws them: a section shows its resources in CASE
        // ORDER (`ResourceGroup`), so moving a tile is moving its case. The sections were redrawn on
        // 2026-11-25 (Abu: "Learn faith and proofs dawah and knowledge. Let's reorganize all Islamic
        // resources in its own sections and make them look nice and make sense change it however u want
        // just make it consistent"): five subjects, each a grid of whole rows of three, and Ask AI.

        // ARABIC & TAJWEED (QURAN & ARABIC until 2026-12-16): learning to read the Quran. Three rows of
        // three since 2026-12-24, one subject a row (letters, grammar, tajweed), and each row the same
        // three doors: the page that explains it, the one that teaches it in order, the one that tests it
        // (Abu: "now we have Arabic grammar should we do Arabic foundations too and then Arabic course? And
        // then ... a separate Arabic practice/test and separate tajweed practice/test?";
        // Docs/Product/Foundations Course Practice Design.md).
        // The grammar and Quran Words were sections of the Arabic Alphabet until 2026-11-30 (Abu: "some
        // stuff should be taken out and be its own islamic resource like arabic grammar, learn common
        // words of the quran"), the practice its last shelf until 2026-12-01 (Abu: "Arabic alphabet
        // practice should be its own Islamic resource"), beside the alphabet it practises.
        case arabicAlphabet
        case quranWords
        case arabicPractice
        case grammarFoundations
        /// The Grammar Course ("Arabic Grammar" until 2026-12-24). The raw value stays: favorites, links and
        /// synced data carry it.
        case arabicGrammar
        case grammarPractice
        case tajweedFoundations
        case tajweedCourse
        case tajweedPractice
        // Abu, 2026-11-30: "if show qiraat is true we should have a qiraat tab full row": the Qiraat Explorer,
        // where every qiraat page and tool has a door (`QiraatToolDoors`), as ARABIC & TAJWEED's last full
        // row, listed only while Show Riwayah / Qiraah is on and the Quran ships (`available`).
        case qiraatExplorer

        // WORSHIP & REMEMBRANCE: two rows of three. A row of remembrance (the duas, the dhikr and the
        // counter for it), then the 99 Names, the journal and the Rakah Counter (Abu, 2026-12-01:
        // "99 names of Allah, Islamic journal, then rakaah counter all together 3"; the Names and the
        // journal were full rows of their own until then). Dua leads so the dhikr sits beside the
        // Tasbih counter it is counted on (Abu, 2026-11-27: "Dua should come before dhikr so dhikr
        // lines up with tasbih").
        case commonDuas
        case commonAdhkar
        case tasbihCounter
        case namesOfAllah
        case journal
        case rakahCounter

        // TOOLS: the calculators and the calendar, then the two location tools and the wallpapers.
        case zakahCalculator
        case inheritanceCalculator
        case hijriCalendarConverter
        // The two location tools come with the prayer times' location (not in Al-Quran); every switch
        // below gates their arms the same way.
        #if HAS_ADHAN
        case masjidLocator
        case halalFoodLocator
        #endif
        case islamicWallpapers
        /// The Kaaba, the Prophet's Mosque and al-Masjid al-Aqsa as models to turn over, and to stand in the
        /// room through the camera (iPhone/AR; the Kaaba 2026-12-25, the other two the day after). Three of
        /// them, so they are TOOLS' third whole row of tiles.
        case kaaba3D
        case nabawi3D
        case aqsa3D
        /// The land of the Hajj as a map in relief, with the days to go through: a full row under the tiles.
        case hajj3D

        // FAITH & KNOWLEDGE, the section of articles: what a Muslim believes and does, and how it
        // reached us. The pillars and beliefs with the two practice libraries beside them (Abu,
        // 2026-11-30: "Move how to guides and sunnah of the prophet to the articles section"), then
        // the prophets and the generations after them, and how the Quran and the Sunnah were kept: a
        // row of three, then two rows of two (`pairedResources`; Abu, 2026-12-01: "Make stories of
        // prophets and sahabah 2 per row. Then make preservation and science of Hadith 2 per row").
        // The libraries are `IslamLibraryView`s over their catalog homes (2026-11-24).
        case pillarsAndBasics
        case howToGuides
        case sunnahsOfProphet
        case prophetStories
        case sahabahAndSalaf
        case quranPreservation
        case hadithScience

        // PROOFS & DAWAH: why Islam is true, and how to say so. The whole case, the argument in seven
        // steps, the other paths answered, then the three kinds of sign the case rests on.
        case provingIslam
        case dominoProcess
        case refutingReligions
        case miraclesOfQuran
        case miraclesOfProphets
        case propheciesOfProphet

        /// The on-device chat. Listed only where Apple Intelligence can run it (`available`).
        case askAI
        /// The resource's name, in plain spelling (Abu, 2026-12-01: "For Islamic resources don't make them
        /// weird names TasbeeH and SaHaaba u can do this inside but don't make the resource this"): Tasbih,
        /// Zakah, Halal, Sahabah here and in `displayTitle`, `gridTitle` and the subtitles. The screens behind
        /// the rows keep the app's transliteration (TasbeeH Counter, Zakaah Calculator).
        var title: String {
            switch self {
            case .askAI: return "Ask AI"
            case .arabicAlphabet: return "Arabic Alphabet"
            case .arabicPractice: return "Arabic Practice"
            case .grammarFoundations: return "Grammar Foundations"
            case .arabicGrammar: return "Grammar Course"
            case .grammarPractice: return "Grammar Practice"
            case .quranWords: return "Quran Words"
            case .tajweedFoundations: return "Tajweed Foundations"
            case .tajweedCourse: return "Tajweed Course"
            case .tajweedPractice: return "Tajweed Practice"
            case .commonAdhkar: return "Dhikr & Remembrances"
            case .commonDuas: return "Dua & Supplications"
            case .tasbihCounter: return "Tasbih Counter"
            case .zakahCalculator: return "Zakah Calculator"
            case .inheritanceCalculator: return "Inheritance Calculator"
            case .namesOfAllah: return "99 Names of Allah"
            case .hijriCalendarConverter: return "Hijri Date Converter"
            #if HAS_ADHAN
            case .masjidLocator: return "Masjid Locator"
            case .halalFoodLocator: return "Halal Food Locator"
            #endif
            case .islamicWallpapers: return "Islamic Wallpapers"
            case .kaaba3D: return "Kaaba in 3D"
            case .nabawi3D: return "Prophet's Mosque in 3D"
            case .aqsa3D: return "Al-Aqsa in 3D"
            case .hajj3D: return "Hajj Map in 3D"
            case .pillarsAndBasics: return "Pillars & Beliefs"
            case .howToGuides: return "How-To Guides"
            case .miraclesOfQuran: return "Miracles of the Quran"
            case .propheciesOfProphet: return "Prophecies of the Prophet"
            case .miraclesOfProphets: return "Miracles of the Prophets"
            case .sunnahsOfProphet: return "Sunnahs of the Prophet"
            case .provingIslam: return "Proving Islam"
            case .prophetStories: return "Stories of the Prophets"
            case .sahabahAndSalaf: return "Sahabah, Ahlul Bayt & Salaf"
            case .quranPreservation: return "Preservation of the Quran"
            case .hadithScience: return "Science of Hadith"
            case .refutingReligions: return "Refuting Religions"
            case .dominoProcess: return "The Domino Process"
            case .journal: return "Islamic Journal"
            case .rakahCounter: return "Rakah Counter"
            case .qiraatExplorer: return "Qiraat Explorer"
            }
        }

        /// `title` as the reader sees it. `title` itself stays English: the search matches and ranks on it.
        var displayTitle: String {
            switch self {
            case .askAI: return String(localized: "Ask AI")
            case .arabicAlphabet: return String(localized: "Arabic Alphabet")
            case .arabicPractice: return String(localized: "Arabic Practice")
            case .grammarFoundations: return String(localized: "Grammar Foundations")
            case .arabicGrammar: return String(localized: "Grammar Course")
            case .grammarPractice: return String(localized: "Grammar Practice")
            case .quranWords: return String(localized: "Quran Words")
            case .tajweedFoundations: return String(localized: "Tajweed Foundations")
            case .tajweedCourse: return String(localized: "Tajweed Course")
            case .tajweedPractice: return String(localized: "Tajweed Practice")
            case .commonAdhkar: return String(localized: "Dhikr & Remembrances")
            case .commonDuas: return String(localized: "Dua & Supplications")
            case .tasbihCounter: return String(localized: "Tasbih Counter")
            case .zakahCalculator: return String(localized: "Zakah Calculator")
            case .inheritanceCalculator: return String(localized: "Inheritance Calculator")
            case .namesOfAllah: return String(localized: "99 Names of Allah")
            case .hijriCalendarConverter: return String(localized: "Hijri Date Converter")
            #if HAS_ADHAN
            case .masjidLocator: return String(localized: "Masjid Locator")
            case .halalFoodLocator: return String(localized: "Halal Food Locator")
            #endif
            case .islamicWallpapers: return String(localized: "Islamic Wallpapers")
            case .kaaba3D: return String(localized: "Kaaba in 3D")
            case .nabawi3D: return String(localized: "Prophet's Mosque in 3D")
            case .aqsa3D: return String(localized: "Al-Aqsa in 3D")
            case .hajj3D: return String(localized: "Hajj Map in 3D")
            case .pillarsAndBasics: return String(localized: "Pillars & Beliefs")
            case .howToGuides: return String(localized: "How-To Guides")
            case .miraclesOfQuran: return String(localized: "Miracles of the Quran")
            case .propheciesOfProphet: return String(localized: "Prophecies of the Prophet")
            case .miraclesOfProphets: return String(localized: "Miracles of the Prophets")
            case .sunnahsOfProphet: return String(localized: "Sunnahs of the Prophet")
            case .provingIslam: return String(localized: "Proving Islam")
            case .prophetStories: return String(localized: "Stories of the Prophets")
            case .sahabahAndSalaf: return String(localized: "Sahabah, Ahlul Bayt & Salaf")
            case .quranPreservation: return String(localized: "Preservation of the Quran")
            case .hadithScience: return String(localized: "Science of Hadith")
            case .refutingReligions: return String(localized: "Refuting Religions")
            case .dominoProcess: return String(localized: "The Domino Process")
            case .journal: return String(localized: "Islamic Journal")
            case .rakahCounter: return String(localized: "Rakah Counter")
            case .qiraatExplorer: return String(localized: "Qiraat Explorer")
            }
        }

        var systemImage: String {
            switch self {
            case .askAI: return "sparkles"
            case .arabicAlphabet: return "textformat.size.ar"
            case .arabicPractice: return "checklist"
            case .grammarFoundations: return "lightbulb"
            case .arabicGrammar: return "character.textbox.ar"
            case .grammarPractice: return "text.badge.checkmark"
            case .quranWords: return "character.book.closed"
            case .tajweedFoundations: return "waveform"
            case .tajweedCourse: return "graduationcap"
            case .tajweedPractice: return "checkmark.seal"
            case .commonAdhkar: return "book.closed"
            case .commonDuas: return "text.book.closed"
            case .tasbihCounter: return "circles.hexagonpath.fill"
            case .zakahCalculator: return "percent"
            case .inheritanceCalculator: return "divide.circle"
            case .namesOfAllah: return "signature"
            case .hijriCalendarConverter: return "calendar"
            #if HAS_ADHAN
            case .masjidLocator: return "mappin.and.ellipse"
            case .halalFoodLocator: return "fork.knife"
            #endif
            case .islamicWallpapers: return "photo.on.rectangle"
            case .kaaba3D: return "cube"
            case .nabawi3D: return "building.columns"
            case .aqsa3D: return "octagon"
            case .hajj3D: return "map"
            case .pillarsAndBasics: return "moon.stars"
            case .howToGuides: return "list.bullet.rectangle"
            case .miraclesOfQuran: return "sparkle.magnifyingglass"
            case .propheciesOfProphet: return "checkmark.seal"
            case .miraclesOfProphets: return "staroflife"
            case .sunnahsOfProphet: return NewerSymbol.named("sun.horizon")
            case .provingIslam: return "checkmark.shield"
            case .prophetStories, .sahabahAndSalaf, .quranPreservation, .hadithScience, .refutingReligions,
                 .dominoProcess:
                return libraryHome?.systemImage ?? "book"
            case .journal: return "square.and.pencil"
            case .rakahCounter: return "figure.mind.and.body"
            case .qiraatExplorer: return "arrow.left.and.right.text.vertical"
            }
        }

        /// One line of what lives behind the row - the Settings hub's caption column, here. It must fit
        /// ONE line of a full row (`resourceBanner`), unshrunk: about 34 characters of English, so the
        /// translations fit too (Abu, 2026-11-30: "keep it short").
        var subtitle: String {
            switch self {
            case .askAI: return "Ask anything about Islam, on device"
            case .arabicAlphabet: return "Letters, forms, diacritics, and signs"
            case .arabicPractice: return "Reading test, drills, tongue twisters"
            case .grammarFoundations: return "The big ideas, one page each"
            case .arabicGrammar: return "Nouns, verbs, and their endings"
            case .grammarPractice: return "A test and drills for the course"
            case .quranWords: return "The 500 most common words"
            case .tajweedFoundations: return "Every rule of tajweed, one page each"
            case .tajweedCourse: return "Lesson by lesson, with quizzes"
            case .tajweedPractice: return "The test, drills, tongue twisters"
            case .commonAdhkar: return "Morning, evening, and daily dhikr"
            case .commonDuas: return "Authentic duas with sources"
            case .tasbihCounter: return "Count dhikr with a tap"
            case .zakahCalculator: return "Work out what you owe"
            case .inheritanceCalculator: return "Divide an estate by the Quranic shares"
            case .namesOfAllah: return "Asma ul-Husna with meanings"
            case .hijriCalendarConverter: return "Convert Hijri and Gregorian dates"
            #if HAS_ADHAN
            case .masjidLocator: return "Find mosques near you"
            case .halalFoodLocator: return "Find halal food near you"
            #endif
            case .islamicWallpapers: return "Beautiful wallpapers to save"
            case .kaaba3D, .nabawi3D, .aqsa3D: return "Turn it over, or stand it in your room"
            case .hajj3D: return "From Makkah to Arafah, day by day"
            case .pillarsAndBasics: return "The Five Pillars and Six Beliefs"
            case .howToGuides: return "Wudu, Salah, Jumuah, and more"
            case .miraclesOfQuran: return "Signs in creation, science, and history"
            case .propheciesOfProphet: return "What he foretold, and what history did"
            case .miraclesOfProphets: return "The signs given to the prophets"
            case .sunnahsOfProphet: return "His day, from waking to sleeping"
            case .provingIslam: return "The case that Islam is true"
            case .prophetStories: return "Adam to Isa, from Quran and hadith"
            case .sahabahAndSalaf: return "The first generations of Islam"
            case .quranPreservation: return "How the Quran was kept unchanged"
            case .hadithScience: return "How hadith are checked and graded"
            case .refutingReligions: return "Other faiths, answered fairly"
            case .dominoProcess: return "From reality to a Creator to Islam"
            case .journal: return "Notes from khutbahs and classes"
            case .rakahCounter: return "Counts your rakahs as you pray"
            case .qiraatExplorer: return "Every place the riwayat differ"
            }
        }

        /// `subtitle` as the reader sees it; the English one is what the search matches.
        var displaySubtitle: String {
            switch self {
            case .askAI: return String(localized: "Ask anything about Islam, on device")
            case .arabicAlphabet: return String(localized: "Letters, forms, diacritics, and signs")
            case .arabicPractice: return String(localized: "Reading test, drills, tongue twisters")
            case .grammarFoundations: return String(localized: "The big ideas, one page each")
            case .arabicGrammar: return String(localized: "Nouns, verbs, and their endings")
            case .grammarPractice: return String(localized: "A test and drills for the course")
            case .quranWords: return String(localized: "The 500 most common words")
            case .tajweedFoundations: return String(localized: "Every rule of tajweed, one page each")
            case .tajweedCourse: return String(localized: "Lesson by lesson, with quizzes")
            case .tajweedPractice: return String(localized: "The test, drills, tongue twisters")
            case .commonAdhkar: return String(localized: "Morning, evening, and daily dhikr")
            case .commonDuas: return String(localized: "Authentic duas with sources")
            case .tasbihCounter: return String(localized: "Count dhikr with a tap")
            case .zakahCalculator: return String(localized: "Work out what you owe")
            case .inheritanceCalculator: return String(localized: "Divide an estate by the Quranic shares")
            case .namesOfAllah: return String(localized: "Asma ul-Husna with meanings")
            case .hijriCalendarConverter: return String(localized: "Convert Hijri and Gregorian dates")
            #if HAS_ADHAN
            case .masjidLocator: return String(localized: "Find mosques near you")
            case .halalFoodLocator: return String(localized: "Find halal food near you")
            #endif
            case .islamicWallpapers: return String(localized: "Beautiful wallpapers to save")
            case .kaaba3D, .nabawi3D, .aqsa3D: return String(localized: "Turn it over, or stand it in your room")
            case .hajj3D: return String(localized: "From Makkah to Arafah, day by day")
            case .pillarsAndBasics: return String(localized: "The Five Pillars and Six Beliefs")
            case .howToGuides: return String(localized: "Wudu, Salah, Jumuah, and more")
            case .miraclesOfQuran: return String(localized: "Signs in creation, science, and history")
            case .propheciesOfProphet: return String(localized: "What he foretold, and what history did")
            case .miraclesOfProphets: return String(localized: "The signs given to the prophets")
            case .sunnahsOfProphet: return String(localized: "His day, from waking to sleeping")
            case .provingIslam: return String(localized: "The case that Islam is true")
            case .prophetStories: return String(localized: "Adam to Isa, from Quran and hadith")
            case .sahabahAndSalaf: return String(localized: "The first generations of Islam")
            case .quranPreservation: return String(localized: "How the Quran was kept unchanged")
            case .hadithScience: return String(localized: "How hadith are checked and graded")
            case .refutingReligions: return String(localized: "Other faiths, answered fairly")
            case .dominoProcess: return String(localized: "From reality to a Creator to Islam")
            case .journal: return String(localized: "Notes from khutbahs and classes")
            case .rakahCounter: return String(localized: "Counts your rakahs as you pray")
            case .qiraatExplorer: return String(localized: "Every place the riwayat differ")
            }
        }

        /// The display title and subtitle where they differ from the English (the Arabic interface), so an
        /// Arabic query finds the screen too. Empty in English, which leaves the English matching as it was.
        var localizedSearchNames: [String] {
            [displayTitle, displaySubtitle].filter { $0 != title && $0 != subtitle }
        }

        /// The tile title with its line break CHOSEN, not wherever truncation lands: every grid tile is
        /// exactly two lines, broken at the natural point, so a whole grid of tiles shares one height and
        /// one rhythm.
        var gridTitle: String {
            switch self {
            case .askAI: return String(localized: "Ask\nAI")
            case .arabicAlphabet: return String(localized: "Arabic\nAlphabet")
            case .arabicPractice: return String(localized: "Arabic\nPractice")
            case .grammarFoundations: return String(localized: "Grammar\nFoundations")
            case .arabicGrammar: return String(localized: "Grammar\nCourse")
            case .grammarPractice: return String(localized: "Grammar\nPractice")
            case .quranWords: return String(localized: "Quran\nWords")
            case .tajweedFoundations: return String(localized: "Tajweed\nFoundations")
            case .tajweedCourse: return String(localized: "Tajweed\nCourse")
            case .tajweedPractice: return String(localized: "Tajweed\nPractice")
            case .commonAdhkar: return String(localized: "Dhikr &\nRemembrances")
            case .commonDuas: return String(localized: "Dua &\nSupplications")
            case .tasbihCounter: return String(localized: "Tasbih\nCounter")
            case .zakahCalculator: return String(localized: "Zakah\nCalculator")
            case .inheritanceCalculator: return String(localized: "Inheritance\nCalculator")
            case .namesOfAllah: return String(localized: "99 Names\nof Allah")
            case .hijriCalendarConverter: return String(localized: "Hijri Date\nConverter")
            #if HAS_ADHAN
            case .masjidLocator: return String(localized: "Masjid\nLocator")
            case .halalFoodLocator: return String(localized: "Halal Food\nLocator")
            #endif
            case .islamicWallpapers: return String(localized: "Islamic\nWallpapers")
            case .kaaba3D: return String(localized: "Kaaba\nin 3D")
            case .nabawi3D: return String(localized: "Prophet's Mosque\nin 3D")
            case .aqsa3D: return String(localized: "Al-Aqsa\nin 3D")
            case .hajj3D: return String(localized: "Hajj Map\nin 3D")
            case .pillarsAndBasics: return String(localized: "Pillars &\nBeliefs")
            case .howToGuides: return String(localized: "How-To\nGuides")
            case .miraclesOfQuran: return String(localized: "Miracles of\nthe Quran")
            case .propheciesOfProphet: return String(localized: "Prophecies of\nthe Prophet")
            case .miraclesOfProphets: return String(localized: "Miracles of\nthe Prophets")
            case .sunnahsOfProphet: return String(localized: "Sunnahs of\nthe Prophet")
            case .provingIslam: return String(localized: "Proving\nIslam")
            case .prophetStories: return String(localized: "Stories of\nthe Prophets")
            case .sahabahAndSalaf: return String(localized: "Sahabah, Ahlul\nBayt & Salaf")
            case .quranPreservation: return String(localized: "Preservation\nof the Quran")
            case .hadithScience: return String(localized: "Science of\nHadith")
            case .refutingReligions: return String(localized: "Refuting\nReligions")
            case .dominoProcess: return String(localized: "The Domino\nProcess")
            case .journal: return String(localized: "Islamic\nJournal")
            case .rakahCounter: return String(localized: "Rakah\nCounter")
            case .qiraatExplorer: return String(localized: "Qiraat\nExplorer")
            }
        }

        /// Words a searcher types that the title and subtitle do not carry.
        var searchKeywords: [String] {
            switch self {
            case .askAI: return ["chat", "question", "assistant", "apple intelligence"]
            case .arabicAlphabet: return ["letters", "harakat", "huruf", "alphabet", "tashkeel", "numbers",
                                          "sifaat", "sifat", "makharij", "whistling", "safeer", "hams", "families",
                                          "sound-alike", "sun letters", "moon letters", "spelling", "pronunciation",
                                          "hamzatul wasl", "hamzat al-wasl", "wasl", "tanween", "connecting hamza",
                                          // The screen's other tiles, so a search here lands on the
                                          // screen whose own search then finds the tile (2026-11-08).
                                          "vowel letters", "laam alif", "baa on haa", "maqsurah", "shapes",
                                          "arabic numbers", "digits", "quran signs", "waqf", "stop signs",
                                          "default tashkeel", "non-arabic letters", "persian letters", "urdu letters",
                                          "letter frequency", "how often", "most used letter", "mouth"]
            // The test and the drills left the alphabet for this screen (2026-12-01); their words came too.
            case .arabicPractice: return ["practice", "quiz", "letter quiz", "reading test", "test", "tiers", "qaida",
                                          "qaidah", "noorani", "placement", "find my level", "speed round", "drills",
                                          "drill", "exercise", "vowel or consonant", "start on it", "tanween then wasl",
                                          "read it on", "tongue twisters", "say it fast"]
            case .grammarFoundations: return ["arabic grammar", "arabic foundations", "grammar", "nahw", "sarf", "basics", "beginner",
                                              "explained", "teach", "teacher", "students", "slides", "reference", "ism", "fi'l", "harf",
                                              "noun", "verb", "roots", "patterns", "cases", "endings", "i'raab", "gender", "plural",
                                              "pronouns", "idaafah", "adjectives", "verb forms", "inna", "kaana"] + IslamIndexHero.grammar.words
            case .grammarPractice: return ["arabic grammar", "grammar", "practice", "test", "quiz", "drills", "drill", "exercise",
                                           "find my level", "placement", "nahw", "sarf", "terms", "i'raab"]
            // "Arabic Grammar" was this screen's name until 2026-12-24.
            case .arabicGrammar: return ["arabic grammar", "arabic course", "lessons", "course", "learn", "grammar", "nahw", "sarf", "i'raab", "iraab", "irab", "case endings",
                                         "pronouns", "endings", "noun", "ism", "verb", "fi'l", "harf", "particles",
                                         "plurals", "dual", "gender", "masculine", "feminine", "past", "present", "command",
                                         // The full reference's pages (2026-12-06).
                                         "foundations", "roots", "patterns", "verb forms", "weak verbs", "mubtada", "khabar",
                                         "faa'il", "kaana", "inna", "idaafah", "adjectives", "haal", "tamyeez", "illaa",
                                         "conditional", "demonstratives", "relative pronouns", "definite", "diptotes",
                                         "participle", "masdar", "parsing", "glossary", "pictures"]
            case .quranWords: return ["vocabulary", "words", "common words", "most common", "frequency", "meanings",
                                      "understand", "learn words", "flashcards", "lemma", "root", "roots",
                                      "tajweed rules", "rule counts", "how often", "word cloud", "said only once", "once"]
            case .tajweedFoundations: return ["recitation", "rules", "makharij", "sifaat", "ghunnah", "qalqalah", "madd",
                                              "noon sakinah", "meem sakinah", "waqf", "hamzatul wasl", "sukoon", "reference", "tajwid",
                                              // The course's own words too, so "tajweed course" still lands here where
                                              // the lesson pack is not bundled (`available` drops the course then).
                                              "lessons", "course", "learn", "practice", "beginner", "step by step"]
                + IslamIndexHero.tajweed.words
            case .tajweedCourse: return ["lessons", "course", "learn", "practice", "beginner", "step by step", "quiz",
                                         "recitation", "tajwid", "tilawa", "ayahs"]
            case .tajweedPractice: return ["tajweed test", "practice", "test", "quiz", "drills", "drill", "exercise", "find my level",
                                           "placement", "tongue twisters", "say it fast", "tajwid", "recitation"]
            case .commonAdhkar: return ["dhikr", "adhkar", "azkar", "remembrance", "tasbih", "subhanallah", "after prayer", "bedtime", "reward"]
            case .commonDuas: return ["dua", "duas", "supplication", "supplications", "authenticated", "prayer", "invocation",
                                        "answered", "when to make dua", "last third", "rabbana", "hisn"]
            case .tasbihCounter: return ["counter", "beads", "misbaha", "count", "tasbeeh", "streak", "statistics"]
            case .zakahCalculator: return ["zakat", "zakaah", "charity", "nisab", "gold", "silver", "2.5", "fitr", "zakat al-fitr", "sadaqah", "hawl", "sa'",
                                           "livestock", "camels", "cattle", "sheep", "eight", "recipients", "who gets zakah"]
            case .inheritanceCalculator: return ["faraid", "mirath", "estate", "heirs", "shares", "will", "wasiyyah", "bequest", "awl", "radd", "asabah", "family tree", "one third", "one eighth"]
            case .namesOfAllah: return ["asma", "husna", "asmaul husna", "attributes", "ar-rahman", "pairs"]
            case .hijriCalendarConverter: return ["calendar", "date", "islamic date", "gregorian", "converter", "moon", "white days",
                                                   "sacred months", "age", "lunar age", "hijrah", "ramadan"]
            #if HAS_ADHAN
            case .masjidLocator: return ["mosque", "masjid", "near me", "map", "prayer place", "walk", "steps", "direction"]
            case .halalFoodLocator: return ["restaurant", "halal", "halaal", "food", "eat", "map", "walk", "direction"]
            #endif
            case .islamicWallpapers: return ["wallpaper", "background", "lock screen", "calligraphy", "pattern", "geometric", "make", "create", "maker"]
            case .kaaba3D: return ["kabah", "ka'bah", "kaba", "cube", "ar", "augmented reality", "camera", "room", "model", "three dimensions",
                                   "black stone", "hajar al-aswad", "hijr", "hateem", "hatim", "maqam ibrahim", "station of ibrahim", "kiswah",
                                   "multazam", "mizab", "yemeni corner", "rukn", "tawaf", "door", "makkah", "mecca", "house of allah", "haram"]
            case .nabawi3D: return ["nabawi", "nabawee", "masjid an-nabawi", "prophets mosque", "mosque of the prophet", "madinah", "medina",
                                    "green dome", "rawdah", "rawda", "riyad al-jannah", "minaret", "umbrella", "bab as-salam", "sliding dome",
                                    "ar", "augmented reality", "camera", "room", "model", "three dimensions", "haram"]
            case .aqsa3D: return ["aqsa", "al-aqsa", "masjid al-aqsa", "jerusalem", "al-quds", "quds", "bayt al-maqdis", "dome of the rock",
                                  "qubbat as-sakhrah", "qibli", "first qiblah", "isra", "miraj", "night journey", "buraq", "palestine",
                                  "ar", "augmented reality", "camera", "room", "model", "three dimensions", "haram"]
            case .hajj3D: return ["hajj", "pilgrimage", "map", "makkah", "mecca", "mina", "muna", "arafah", "arafat", "muzdalifah", "jamarat", "jamrah",
                                  "stoning", "jabal ar-rahmah", "mount of mercy", "namirah", "khayf", "mashar al-haram", "tents", "mountains",
                                  "day of arafah", "tarwiyah", "tashreeq", "ar", "augmented reality", "camera", "room", "model", "three dimensions"]
            case .pillarsAndBasics: return ["beliefs", "aqeedah", "articles", "basics", "iman", "faith"] + IslamIndexHero.pillars.words
            case .howToGuides: return ["how to", "guide", "steps", "wudu", "salah", "ghusl"] + IslamIndexHero.guides.words
            case .miraclesOfQuran: return ["miracles", "miracle", "science", "scientific", "signs", "creation", "embryology", "astronomy", "cosmology", "universe", "ijaz"]
            case .propheciesOfProphet: return ["prophecy", "prophecies", "foretold", "predicted", "prediction", "future", "signs of the hour", "end times", "fulfilled"]
            case .provingIslam: return ["proof", "proofs", "prove", "proving", "evidence", "is islam true", "truth of islam", "apologetics", "dawah", "case for islam", "complete case", "provingislam", "fingerprint", "stylometry", "ijaz"]
            case .miraclesOfProphets: return ["miracles", "prophets", "moses", "musa", "jesus", "isa", "abraham", "ibrahim", "salih", "moon", "splitting", "staff", "sea", "proof", "prophethood",
                                              "david", "dawud", "solomon", "sulayman", "jonah", "yunus", "whale", "iron", "jinn", "ants", "birds",
                                              "night journey", "isra", "miraj", "ascension", "aqsa", "cradle", "she-camel", "fire"]
            case .sunnahsOfProphet: return ["sunnah", "sunnahs", "sunan", "common sunnahs", "daily sunnahs", "habits", "practices",
                                            "siwak", "miswak", "rawatib", "witr", "duha", "right hand", "bismillah", "waking", "sleep",
                                            "eating", "drinking", "fasting", "monday", "thursday", "friday", "salam", "wudu", "adhkar"]
            case .journal: return ["journal", "notes", "note", "diary", "khutbah", "lecture", "class", "study", "reflection", "write", "reading"]
            case .rakahCounter: return ["rakat", "rakaat", "rakaah", "raka'ah", "rakats", "sujood", "sujud", "prostration",
                                        "salah", "salat", "prayer", "count", "doubt", "sahw", "tashahhud", "camera",
                                        "forgot", "seven bones", "takbeer"]
            case .qiraatExplorer: return ["qiraat", "qiraah", "qiraa", "riwayah", "riwayat", "riwaayaat", "readings", "recitations", "hafs", "warsh", "qalun", "duri", "compare", "compare two", "differences", "variants", "ten qiraat", "imams", "narrators", "chains", "isnad", "statistics"]
            case .prophetStories: return ["stories", "story", "qisas", "qasas", "qisas al-anbiya", "prophets", "anbiya", "messengers",
                                          "adam", "nuh", "noah", "ibrahim", "abraham", "yusuf", "joseph", "musa", "moses", "isa", "jesus",
                                          "maryam", "mary", "sulayman", "solomon", "dawud", "david", "yunus", "jonah", "khidr", "pharaoh"]
            case .sahabahAndSalaf: return ["sahabah", "sahaba", "sahaabah", "companions", "ahlul bayt", "ahl al-bayt", "family of the prophet",
                                           "salaf", "tabiun", "tabi'in", "abu bakr", "umar", "uthman", "ali", "khadijah", "aishah",
                                           "fatimah", "hasan", "husayn", "abu hurayrah", "four imams", "caliphs", "khulafa",
                                           "household", "early generations"]
            case .quranPreservation: return ["preservation", "preserved", "compilation", "compiled", "mushaf", "uthman", "abu bakr",
                                             "memorisation", "memorization", "hafiz", "huffaz", "scribes", "manuscripts", "birmingham",
                                             "sanaa", "naskh", "abrogation", "corruption", "tahrif", "rasm", "dots", "harakat",
                                             "revealed", "memorised", "memorized", "written"]
            case .hadithScience: return ["mustalah", "ulum al-hadith", "hadith science", "isnad", "chain", "narrators", "rijal",
                                         "jarh", "tadil", "sahih", "hasan", "daif", "weak", "fabricated", "mawdu", "grading",
                                         "mutawatir", "ahad", "qudsi", "orientalists", "goldziher", "schacht",
                                         "narration", "narrations", "graded", "preserved"]
            case .refutingReligions: return ["religions", "comparative religion", "other religions", "answering", "refutation",
                                             "christianity", "judaism", "hinduism", "buddhism", "sikhism", "zoroastrianism",
                                             "atheism", "secularism", "liberalism", "ahmadiyya", "qadiani", "bahai", "nation of islam",
                                             "shia", "sufism", "pluralism", "dawah", "worldviews"]
            case .dominoProcess: return ["domino", "dominoes", "domino effect", "dawah", "does god exist", "existence of god",
                                         "which religion", "why islam", "proof", "contingency", "necessary being", "creator",
                                         "revelation", "reality", "workshop"]
            }
        }

        /// The row title, subtitle and keywords, folded ONCE per launch for matching (this was
        /// re-folded for every resource on every keystroke; Performance Guide, Phase 6 step 10).
        var searchBlob: String { Self.searchBlobs[self] ?? "" }

        private static let searchBlobs: [IslamDestination: String] = Dictionary(uniqueKeysWithValues: allCases.map {
            ($0, IslamArticles.fold(([$0.title, $0.subtitle] + $0.searchKeywords + $0.localizedSearchNames).joined(separator: " ")))
        })

        /// The resource is one of the article pages that read English in every interface language
        /// (`EnglishOnly`): the pillars and beliefs, the how-to guides, the Sunnahs, the proofs and the
        /// reading libraries. Its tile and row carry the "English only" tag, and so does the header of a
        /// section that holds nothing else.
        var readsEnglishOnly: Bool {
            switch self {
            case .pillarsAndBasics, .howToGuides, .sunnahsOfProphet, .provingIslam, .miraclesOfQuran,
                 .miraclesOfProphets, .propheciesOfProphet, .prophetStories, .sahabahAndSalaf,
                 .quranPreservation, .hadithScience, .refutingReligions, .dominoProcess:
                return true
            default:
                return false
            }
        }

        /// The catalog home a library resource draws (`IslamLibraryView`); nil for every other resource.
        var libraryHome: IslamArticleHome? {
            switch self {
            case .prophetStories: return .stories
            case .sahabahAndSalaf: return .companions
            case .quranPreservation: return .preservation
            case .hadithScience: return .hadithScience
            case .refutingReligions: return .religions
            case .dominoProcess: return .domino
            default: return nil
            }
        }

        /// The resource that shows a catalog home's index.
        static func resource(for home: IslamArticleHome) -> IslamDestination {
            switch home {
            case .pillars: return .pillarsAndBasics
            case .guides: return .howToGuides
            case .proving: return .provingIslam
            case .stories: return .prophetStories
            case .companions: return .sahabahAndSalaf
            case .religions: return .refutingReligions
            case .preservation: return .quranPreservation
            case .hadithScience: return .hadithScience
            case .domino: return .dominoProcess
            }
        }

        /// The section the resource is listed under (`ResourceGroup`).
        var group: ResourceGroup {
            switch self {
            case .arabicAlphabet, .quranWords, .arabicPractice, .grammarFoundations, .arabicGrammar, .grammarPractice,
                 .tajweedFoundations, .tajweedCourse, .tajweedPractice, .qiraatExplorer:
                return .quran
            // The journal is in WORSHIP & REMEMBRANCE in every app (Abu, 2026-12-01). With
            // the two practices of 2026-12-24 Al-Islam's ARABIC & TAJWEED is three whole rows of three. Al-Adhan
            // has neither Quran Words nor the tajweed course and its practice, so its six are two whole rows
            // (`resourceRows`; Docs/Engineering/Sibling Sync Guide.md).
            case .commonAdhkar, .commonDuas, .tasbihCounter, .namesOfAllah, .journal, .rakahCounter: return .worship
            case .zakahCalculator, .inheritanceCalculator, .hijriCalendarConverter, .islamicWallpapers: return .tools
            case .kaaba3D, .nabawi3D, .aqsa3D, .hajj3D: return .tools
            // The two location tools come with the prayer times' location (not in Al-Quran).
            #if HAS_ADHAN
            case .masjidLocator, .halalFoodLocator: return .tools
            #endif
            case .pillarsAndBasics, .howToGuides, .sunnahsOfProphet, .prophetStories, .sahabahAndSalaf,
                 .quranPreservation, .hadithScience:
                return .faith
            case .provingIslam, .dominoProcess, .refutingReligions, .miraclesOfQuran, .miraclesOfProphets,
                 .propheciesOfProphet: return .proofs
            // Ask AI is last, alone (Abu, 2026-10-04): it is a conversation, not a reference page,
            // so it closes the resources as the one full row.
            case .askAI: return .assistant
            }
        }

        /// The resources a subject section draws as a full row under its tiles, in grid mode (Abu,
        /// 2026-11-30, bringing back the rows of 2026-10-04 and 2026-10-24): the Qiraat Explorer under
        /// the tajweed, and the map of the Hajj under the tools. The full row carries the caption a tile has no room for. Favorites and the one
        /// ISLAMIC RESOURCES section keep it a tile: there it would break up whole rows. The 99 Names
        /// and the journal were full rows too until 2026-12-01, when they became a row of three with
        /// the Rakah Counter (Abu: "99 names of Allah, Islamic journal, then rakaah counter all
        /// together 3").
        static let fullRowResources: [IslamDestination] = [.qiraatExplorer, .hajj3D]

        /// Resources a subject section draws side by side, two to a row, each tile as tall as a tile in
        /// a row of three and only wider (Abu, 2026-12-01: "Make stories of prophets and sahabah 2 per
        /// row. Then make preservation and science of Hadith 2 per row. Don't change height only
        /// width"). In this order, after the section's rows of three (`resourceRows`).
        static let pairedResources: [[IslamDestination]] = [
            [.prophetStories, .sahabahAndSalaf],
            [.quranPreservation, .hadithScience],
        ]

        /// Every title, so the iPad sidebar's grid can fit them all to one size (`SidebarResourceGrid`).
        static let tileTitles: [String] = allCases.map(\.gridTitle)

        /// The Qiraat Explorer row: with the Quran (it reads every riwayah's text), while Show Riwayah /
        /// Qiraah is on.
        static var showsQiraatExplorer: Bool {
            #if HAS_QURAN && os(iOS)
            return Settings.shared.showQiraahDetails
            #else
            return false
            #endif
        }

        /// The three mosques and the map of the Hajj in 3D (iPhone/AR): everywhere but the Watch, which has no SceneKit page for them.
        static var showsKaaba3D: Bool {
            #if os(iOS)
            return true
            #else
            return false
            #endif
        }

        /// Quran Words: a phone screen, and only where the Quran ships (its rows open the Word Study card).
        static var showsQuranWords: Bool {
            #if HAS_QURAN && os(iOS)
            return true
            #else
            return false
            #endif
        }

        /// Every resource this device can show: all of them, minus Ask AI where Apple Intelligence
        /// can't run it (a row that opens onto "not available here" is worse than no row), and minus the
        /// course when its lesson pack is not in the bundle.
        static var available: [IslamDestination] {
            allCases.filter {
                if $0 == .askAI { return OnDeviceAsk.isAvailable }
                if $0 == .tajweedCourse || $0 == .tajweedPractice { return TajweedLessonsStore.isBundled }
                if $0 == .qiraatExplorer { return showsQiraatExplorer }
                if $0 == .quranWords { return showsQuranWords }
                // A model drawn with SceneKit: a phone, a tablet or a Mac, not the Watch.
                if $0 == .kaaba3D || $0 == .nabawi3D || $0 == .aqsa3D || $0 == .hajj3D { return showsKaaba3D }
                // A phone on the prayer mat; a Mac running the iPad app has neither the floor nor the camera.
                if $0 == .rakahCounter { return !ProcessInfo.processInfo.isiOSAppOnMac }
                // Phone screens, every one of them (`ArabicTopicCatalog.practiceTopics`).
                if $0 == .arabicPractice { return !ArabicTopicCatalog.practiceTopics.isEmpty }
                return true
            }
        }
    }

    /// The subjects the resources are listed under, one section each, in this order (Abu, 2026-10-02:
    /// "divide islamic resources into section that it relates to"; redrawn 2026-11-25, "make them look
    /// nice and make sense ... just make it consistent"). Every section is the same thing: a header and
    /// a grid of whole rows of three, with FAITH & KNOWLEDGE's two rows of two (`pairedResources`,
    /// 2026-12-01), closed by a full row where it has one: the Qiraat Explorer (`fullRowResources`),
    /// and Ask AI, a conversation and not a page, which closes the list.
    ///
    /// What each holds is its subject: learning to read the Quran; daily worship and remembrance; the
    /// tools; what a Muslim believes and how it reached us; and the case for Islam. LEARN and KNOWLEDGE
    /// & DAWAH used to split the reading between them, and FAITH & PROOFS held Proving Islam while the
    /// Domino Process and Refuting Religions sat in the other.
    ///
    /// The ORDER is the section order on screen: what is used daily first, the tools, then the reading
    /// (Abu's order of 2026-10-05: study, remembrance, tools, then the library you sit down with).
    private enum ResourceGroup: CaseIterable {
        case quran, worship, tools, faith, proofs, assistant

        var title: String {
            switch self {
            case .quran: return "ARABIC & TAJWEED"
            case .worship: return "WORSHIP & REMEMBRANCE"
            case .tools: return "TOOLS"
            case .faith: return "FAITH & KNOWLEDGE"
            case .proofs: return "PROOFS & DAWAH"
            case .assistant: return "ASK AI"
            }
        }

        /// The header as the reader sees it; `title` stays English as the section's id.
        var displayTitle: String {
            switch self {
            case .quran: return String(localized: "ARABIC & TAJWEED")
            case .worship: return String(localized: "WORSHIP & REMEMBRANCE")
            case .tools: return String(localized: "TOOLS")
            case .faith: return String(localized: "FAITH & KNOWLEDGE")
            case .proofs: return String(localized: "PROOFS & DAWAH")
            case .assistant: return String(localized: "ASK AI")
            }
        }

        var systemImage: String {
            switch self {
            case .quran: return "character.book.closed.ar"
            case .worship: return "hands.sparkles"
            case .tools: return "wrench.and.screwdriver"
            case .faith: return "moon.stars"
            case .proofs: return "signpost.right"
            case .assistant: return "sparkles"
            }
        }

        /// This group's resources on this device, in case order.
        var resources: [IslamDestination] {
            IslamDestination.available.filter { $0.group == self }
        }

        /// Every page in the section reads English in every interface language (`EnglishOnly`), so the
        /// header says so once. A section that mixes the two leaves it to its tiles.
        var readsEnglishOnly: Bool {
            let resources = resources
            return !resources.isEmpty && resources.allSatisfy(\.readsEnglishOnly)
        }
    }

    /// One section of resources as drawn: a subject group, or the single ISLAMIC RESOURCES section.
    private struct ResourceSection: Identifiable {
        let id: String
        /// The header as shown (`id` is the English one).
        let title: String
        let systemImage: String
        let items: [IslamDestination]
        /// FAITH & PROOFS, whose pages read English in every language: the header says so.
        var englishOnly = false
        /// A subject section, which draws `fullRowResources` as full rows (`resourceRows`).
        var fullRows = false
    }

    /// The resource sections, in order. One per subject by default (`islamGroupResources`, on since
    /// 2026-10-26, Abu: "by default for al islam tab group by subject"); off, one ISLAMIC RESOURCES section
    /// with every resource in the groups' order (so switching the grouping never reshuffles them) and
    /// Ask AI last, the full row under the grid.
    private func resourceSections() -> [ResourceSection] {
        // Read here, so turning Show Riwayah / Qiraah on or off redraws the sections (`showsQiraatExplorer`).
        _ = showsQiraat
        let groups = ResourceGroup.allCases
        guard !settings.islamGroupResources else {
            return groups.map { ResourceSection(id: $0.title, title: $0.displayTitle, systemImage: $0.systemImage, items: $0.resources,
                                                englishOnly: $0.readsEnglishOnly, fullRows: true) }
                .filter { !$0.items.isEmpty }
        }
        let all = groups.flatMap(\.resources)
        return all.isEmpty ? [] : [ResourceSection(id: "ISLAMIC RESOURCES", title: String(localized: "ISLAMIC RESOURCES"),
                                                   systemImage: "square.grid.2x2.fill", items: all)]
    }

    /// How a run of resources fills its rows in grid mode: whole rows of tiles, and never a row left
    /// part empty. The app's own sections are whole rows already (three or six tiles). What is left
    /// over elsewhere (Favorites, a companion app that ships fewer resources, two across at the
    /// accessibility sizes) closes the grid as a row of its own: two tiles side by side at half width,
    /// or one resource as a full row with the caption a tile has no room for. Ask AI is always a full
    /// row, under everything: a conversation, not a page, and "Ask AI" alone on a tile says too little.
    private struct ResourceRows {
        var tiles: [IslamDestination] = []
        /// Rows of two: what is left over from rows of three, then a subject section's own pairs
        /// (`pairedResources`).
        var pairs: [[IslamDestination]] = []
        /// Full rows: one left over, then a subject section's own (`fullRowResources`), then Ask AI.
        var banners: [IslamDestination] = []
    }

    /// `fullRows`: a subject section, whose `pairedResources` follow its rows of three as rows of two,
    /// and whose `fullRowResources` close it as full rows, after any leftover and before Ask AI. Two
    /// across (the accessibility sizes) every row is a pair already, so the pairs are plain tiles there.
    private func resourceRows(_ items: [IslamDestination], columns: Int, fullRows: Bool = false) -> ResourceRows {
        let ownRows = fullRows ? IslamDestination.fullRowResources.filter(items.contains) : []
        let ownPairs = fullRows && columns > 2
            ? IslamDestination.pairedResources.filter { $0.allSatisfy(items.contains) }
            : []
        let paired = ownPairs.flatMap { $0 }
        let pages = items.filter { $0 != .askAI && !ownRows.contains($0) && !paired.contains($0) }
        var rows = ResourceRows()
        let spare = columns > 1 ? pages.count % columns : 0
        rows.tiles = Array(pages.dropLast(spare))
        if spare == 1 {
            rows.banners = Array(pages.suffix(1))
        } else if spare > 1 {
            rows.pairs = [Array(pages.suffix(spare))]
        }
        rows.pairs += ownPairs
        rows.banners += ownRows
        rows.banners += items.filter { $0 == .askAI }
        return rows
    }

    /// Collapse state for the favorites section, same as the Quran tab's Favorite Surahs.
    @AppStorage("showIslamFavorites") private var showIslamFavorites = true

    private var favoriteResources: [IslamDestination] {
        IslamDestination.available.filter { settings.isIslamResourceFavorite($0.rawValue) }
    }

    @ViewBuilder
    private func favoriteToggleButton(_ item: IslamDestination) -> some View {
        let isFavorite = settings.isIslamResourceFavorite(item.rawValue)
        let favorite = MenuRowToggle(String(localized: "Favorite"), systemImage: isFavorite ? "star.fill" : "star",
                                     isOn: isFavorite, columns: 2) {
            withAnimation(.easeInOut) {
                settings.toggleIslamResourceFavorite(item.rawValue)
            }
        }
        // Share is a link that opens this resource in the app (AppLink.swift). Not the journal: its pages
        // are the reader's own, and a link to them would open someone else's empty one.
        if item == .journal {
            favorite
        } else {
            MenuRow {
                favorite
                MenuRowButton(String(localized: "Share"), systemImage: "square.and.arrow.up", columns: 2) {
                    AppLinkShare.share(.resource(item.rawValue))
                }
            }
        }
    }
    #endif

    /// Cross-platform mirror of `usesColumnNavigation`, so the shared `body` can observe layout flips
    /// (the watch build reads a constant false).
    private var columnLayoutActive: Bool {
        #if os(iOS)
        return usesColumnNavigation
        #else
        return false
        #endif
    }

    var body: some View {
        #if DEBUG
        let _ = LaunchClock.markOnce("islam root: first body")
        #endif
        let _ = RenderCounter.hit("IslamView")
        let _ = ChangePrinter.hit(Self.self)
        navigationContainer
            // Arabic interface (2026-10-24): this tab is translated, all but its articles, which read English
            // (`AppLanguage.pinsArticlesEnglish`). Nothing is pinned left to right here on purpose: a whole-tab
            // left-to-right pin (by environment or by the tab controller's trait) drew some Lists mirrored,
            // letters backwards, and an English locale pin leaked into the translated sheets this tab opens
            // (Settings, Learn More). English content pins its own text (`leftToRightContent()`).
            #if os(iOS)
            // A Reminder of the Day card's "Open": the resource pushed onto this tab's stack (or
            // selected in the iPad sidebar), then the request cleared so it never replays.
            .onReceive(AppNavigation.shared.$pendingIslam) { target in
                guard let target else { return }
                let destination: IslamDestination?
                switch target {
                case .duas: destination = .commonDuas
                case .adhkar: destination = .commonAdhkar
                case .names(let number):
                    NamesViewModel.shared.pendingNameNumber = number
                    destination = .namesOfAllah
                case .resource(let raw):
                    // A shared link's resource, if this build lists it; the tab itself if not.
                    destination = IslamDestination.available.first { $0.rawValue.caseInsensitiveCompare(raw) == .orderedSame }
                    if destination == nil { AppNavigation.shared.pendingIslam = nil }
                case .page(let page):
                    openLinkedPage(page)
                    destination = nil
                #if HAS_QURAN || HAS_HADITH
                case .hadithTab: destination = nil
                #endif
                case .tab: destination = nil
                }
                guard let destination else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + LinkLanding.settle) {
                    if columnLayoutActive {
                        if linkedPage != nil { linkedPage = nil }
                        selectedResource = destination
                        islamDetailRefreshToken += 1
                    } else if #available(iOS 16.0, *) {
                        islamPath = [destination]
                    }
                    AppNavigation.shared.pendingIslam = nil
                }
            }
            #endif
            // The window crossed the compact/regular boundary (iPad Split View drag, Slide Over, Stage
            // Manager): carry the open resource across the sidebar/stack swap so the user stays where
            // they were instead of being dumped back on the list. Only for a crossing the USER made -
            // backgrounding the app makes iOS flip the window compact and back for its app-switcher
            // snapshots, and this migration cannot survive that round trip (see `ColumnLayoutMigration`).
            //
            // `islamPath.isEmpty` on the way out: the path is the thing being rebuilt, so it must not
            // overwrite a stack that already has something in it.
            #if os(iOS)
            .columnLayoutMigration(columns: columnLayoutActive) { columns in
                guard #available(iOS 16.0, *) else { return }
                if columns {
                    // A door the stack had pushed opens in the wide column.
                    if let door = todayDoor {
                        todayDoor = nil
                        detailColumn.open { IslamTodayPage(door: door) }
                    }
                    if let top = islamPath.last {
                        selectedResource = top
                    }
                    if !islamPath.isEmpty { islamPath.removeAll() }
                } else if detailColumn.page != nil {
                    // A page open over the resource stays, pushed by the stack's own `detailPages`.
                    islamPath.removeAll()
                } else if let selected = selectedResource, islamPath.isEmpty {
                    islamPath = [selected]
                }
            }
            #endif
    }

    private var navigationContainer: some View {
        Group {
            #if os(iOS)
            if #available(iOS 16.0, *), usesColumnNavigation {
                ListFirstSplitView {
                    islamSidebar
                        .environment(\.detailColumn, detailColumn)
                        .splitSidebarColumn()
                } detail: {
                    // The detail needs its own NavigationStack so NavigationLinks inside a destination
                    // (e.g. tapping a letter in ArabicView) push within the detail column instead of
                    // hijacking the whole split. `.id` rebuilds the stack when the sidebar selection
                    // changes - or when the same row is re-tapped (the token) - so switching sections
                    // always resets to that section's root.
                    // Built when the tab is first opened, not behind the launch cover (`DetailColumnGate`).
                    DeferredDetailColumn(gate: .islam) {
                        NavigationStack {
                            islamDetail
                        }
                        .id(islamDetailIdentity)
                    }
                }
                // A resource chosen is what the column shows, whatever page stood over the last one.
                .onChange(of: islamDetailIdentity) { _ in detailColumn.close() }
            } else if #available(iOS 16.0, *) {
                NavigationStack(path: $islamPath) {
                    islamList
                        .navigationDestination(for: IslamDestination.self) { ResourcePage(destination: $0) }
                        // A window made narrow over an open page pushes that page here.
                        .detailPagesInStack(detailColumn)
                }
            } else {
                NavigationView {
                    islamList
                }
                .navigationViewStyle(.stack)
            }
            #else
            WatchTabNavigation {
                islamList
            }
            #endif
        }
    }

    /// The list body both shapes share: only the resource rows swap their link grammar (stack links
    /// on iPhone, selection rows in the iPad sidebar) - the quote and the apps card are literally the
    /// same views everywhere, so an edit to them can never fork between iPhone and iPad.
    @ViewBuilder
    private func islamListEntries(split: Bool) -> some View {
        Group {
            #if os(iOS)
            // TODAY: the day's dua, the Name of Allah and the Word of the Day, and the Today screen's
            // door, at the TOP of the tab (Abu, 2026-11-27: "Islam tab should have at the top name of the
            // day, word of the day, and dua of the day"). It replaces the Reminder of the Day that sat at
            // the foot from 2026-10-04 ("Then remove the bottom reminder of the day"); the reminder lives
            // on the Today screen. A tap while a resource's push is still in flight is dropped.
            IslamTodaySection(
                openDoor: Binding(
                    get: { todayDoor },
                    set: { new in if let new { raiseTodayDoor(new) } else { todayDoor = nil } }
                ),
                canOpen: { islamPath.isEmpty }
            )
            #endif

            Group {
                #if os(iOS)
                if split, #available(iOS 16.0, *) {
                    resourcesSectionSplit
                } else if #available(iOS 16.0, *) {
                    modernResourceSections
                } else {
                    resourcesSection
                }
                #else
                resourcesSection
                #endif
            }

            // Everything past the resources is reading, not doing: the quote, the help doors, the other
            // apps. They all sit at the FOOT of the tab, after Ask AI closes the resources (Abu,
            // 2026-10-04) - the tab opens on what it is for, and the informational cards are what you
            // scroll down to. (The Reminder of the Day sat here too until 2026-11-27; the TODAY section
            // at the top took its place on this tab.)

            // (Need a Hand? sat here, above the other apps, until 2026-12-01: it is a capsule in the
            // TODAY row now, HelpDoors.swift.)

            ProphetQuote()
                .id("quote")

            // On the watch the other apps are on the About page alone: the App Store does not open there.
            #if os(iOS)
            AlIslamAppsSection()
                .id("apps")
            #endif
        }
        .themedListRowBackground()
    }

    private var islamList: some View {
        #if os(iOS)
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return islamListChrome(query: query) {
            List {
                if query.isEmpty {
                    islamListEntries(split: false)
                } else {
                    searchResultSections(query: query)
                }
            }
            .applyConditionalListStyle()
            // The same tight section rhythm the Quran tab and every Islam resource screen use: the
            // tab is a stack of short sections (five resource groups, then the cards), and the
            // default spacing put a full gap of empty list between each one.
            .compactListSectionSpacing()
            .islamTodayDestination($todayDoor)
            .pushDestination(item: $linkedPage) { page in
                linkedPageView(page, overItsResource: false)
            }
            #if DEBUG
            .debugPushDestination(isPresented: $debugOpenArticle) {
                if let debug = Self.debugArticleRequest {
                    IslamArticleCatalog.homeDestination(debug.home, opening: debug.request)
                }
            }
            #endif
        }
        #else
        return ScrollViewReader { proxy in
            List {
                islamListEntries(split: false)
            }
            .applyConditionalListStyle()
            .compactListSectionSpacing()
            .tabRootTitle("Al-Islam")
            #if DEBUG
            // `-islamScrollToRow <id>`: lands the watch list on a resource row (the `.id` on its link),
            // for screenshots on a simulator that nothing else can scroll.
            .onAppear {
                let arguments = ProcessInfo.processInfo.arguments
                guard let index = arguments.firstIndex(of: "-islamScrollToRow"), arguments.indices.contains(index + 1) else { return }
                let row = arguments[index + 1]
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { proxy.scrollTo(row, anchor: .top) }
            }
            #endif
        }
        #endif
    }

    #if os(iOS)
    /// What the tab's list wears in both its shapes, the phone's stack and the iPad's and Mac's sidebar:
    /// the title, the gear, the More menu, the search field with its filters, and the scroll to a result's
    /// row. One copy, so the two cannot come apart: until 2026-12-16 the sidebar had none of the search,
    /// and a person on an iPad or a Mac could not look anything up on this tab.
    private func islamListChrome<L: View>(query: String, @ViewBuilder list: @escaping () -> L) -> some View {
        ScrollViewReader { proxy in
            list()
            .navigationTitle("Al-Islam")
            // The Islam Settings gear at the far right (`IslamSettingsGear`), and the ⋯ More menu at
            // the left, as on every tab (Abu, 2026-10-11). The grid toggle was a trailing button
            // beside the gear until then; it is the menu's item now, hidden while a search is showing
            // results as the button was.
            .islamSettingsToolbar()
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if #available(iOS 16.0, *), query.isEmpty {
                        TabMoreMenu(tint: settings.adhanInk(.words),
                                    hold: MenuShortcut(settings.islamGridMode ? String(localized: "Show as List") : String(localized: "Show as Grid")) {
                            settings.hapticFeedback()
                            withAnimation { settings.islamGridMode.toggle() }
                        }) { islamMoreMenuItems }
                    }
                }
            }
            .islamSearchFilterChrome($searchFilters, isSearching: !query.isEmpty, homes: Self.searchedHomes,
                                     kinds: IslamSearchFilters.Kind.allCases, translated: true)
            // Apple Music-style: the bottom bar minimizes while scrolling down, restores on scroll-up.
            .collapseBarsOnScroll($barsCollapsed)
            .adaptiveSafeArea(edge: .bottom) {
                // Plain beside the wide column, as on the Quran and Hadith tabs, whose bars say why.
                SearchBar(text: (AppPerformance.shouldReduceAnimations || usesColumnNavigation ? $searchText : $searchText.animation(.easeInOut)), placeholder: String(localized: "Search articles, duas and more"))
                    .givesWayToSavedSelection(.resources)
                    .minimizedBarStyle(barsCollapsed)
                    .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
                    .padding(.horizontal, 24)
                    .padding(.bottom, BottomBarCushion.standard)
                    .background(Color.white.opacity(0.00001))
            }
            .onChange(of: scrollTarget) { target in
                guard let target else { return }
                // The search rows are still animating out; scroll once the resource rows are back.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    withAnimation { proxy.scrollTo(target, anchor: scrollAnchor) }
                }
            }
        }
        .onAppear {
            // A real visit inflates the corpus ahead of the first keystroke; the under-cover tab walk
            // also lands here, and that inflate belongs to the root's post-reveal schedule instead.
            if AppReveal.revealed { IslamArticleSearchModel.prewarm() }
            // Back on this tab's own list (a resource closed) is a natural break for the review
            // prompt (AppReview.swift): the tasbih, the duas, the lesson or the article is over. Not
            // under the launch cover's tab walk, and not when a reminder card's "Open" is about to
            // push a resource here. The sidebar is never come back to: it stands beside the resource.
            if AppReveal.revealed, !usesColumnNavigation, AppNavigation.shared.pendingIslam == nil {
                AppReviewManager.shared.notePause()
            }
            #if DEBUG
            // `-islamScrollToApps`: bring the app tiles at the foot of the list into a screenshot.
            if ProcessInfo.processInfo.arguments.contains("-islamScrollToApps") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { scrollTarget = "apps" }
            }
            // `-islamScrollToQuote`: the Prophet's quote card, whole, at the top of the screen.
            if ProcessInfo.processInfo.arguments.contains("-islamScrollToQuote") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { scrollTarget = "quote" }
            }
            // `-islamScrollToSection <section id>` (the English header, "FAITH & PROOFS" or "ISLAMIC
            // RESOURCES"): bring that section's grid row into a screenshot, its BOTTOM at the screen's
            // bottom with `-islamScrollAnchorBottom` (2026-10-26, for the last section and the
            // one-section grid's closing rows; a tile's own id is not scrollable until its row exists).
            if let idx = ProcessInfo.processInfo.arguments.firstIndex(of: "-islamScrollToSection"),
               ProcessInfo.processInfo.arguments.indices.contains(idx + 1) {
                let section = ProcessInfo.processInfo.arguments[idx + 1]
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    scrollAnchor = ProcessInfo.processInfo.arguments.contains("-islamScrollAnchorBottom") ? .bottom : .top
                    scrollTarget = Self.sectionRowID(section)
                }
            }
            if let seeded = IslamSearchDebug.launchQuery("-islamSearch"), searchText.isEmpty {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { searchText = seeded }
            }
            if Self.debugArticleRequest != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    if usesColumnNavigation, let debug = Self.debugArticleRequest {
                        detailColumn.open { IslamArticleCatalog.homeDestination(debug.home, opening: debug.request) }
                    } else {
                        debugOpenArticle = true
                    }
                }
            }
            #endif
        }
        .onChange(of: searchText) { text in
            articleSearch.update(query: text, homes: searchFilters.searchedHomes(Set(Self.searchedHomes)), filters: searchFilters,
                                 findsDuas: true)
            if !text.isEmpty { scrollTarget = nil }
        }
        .onChange(of: searchFilters) { filters in
            articleSearch.update(query: searchText, homes: filters.searchedHomes(Set(Self.searchedHomes)), filters: filters,
                                 findsDuas: true)
        }
        // A reset or a restore replaced the remembered order and shown kinds while this tab held
        // its own copy from launch: take the new ones, or the next filter changed here saved the
        // old ones back over them (2026-12-25).
        .onReceive(NotificationCenter.default.publisher(for: Settings.storedContentReplacedNotification)) { _ in
            let stored = IslamSearchFilters.remembered()
            if searchFilters.sort != stored.sort { searchFilters.sort = stored.sort }
            if searchFilters.hiddenKinds != stored.hiddenKinds { searchFilters.hiddenKinds = stored.hiddenKinds }
        }
    }
    #endif

    #if os(iOS)
    /// The article libraries the root searches.
    private static let searchedHomes: [IslamArticleHome] = IslamArticleHome.allCases

    /// The resources whose title, subtitle or keywords carry the query, under the filters' Match,
    /// Words and Without.
    private func matchingResources(_ query: String) -> [IslamDestination] {
        let compiled = IslamSearchQuery(query, filters: searchFilters)
        guard !compiled.words.isEmpty else { return [] }
        let matched = IslamDestination.available.filter { item in
            // Exact Letters is about Arabic letters here: the keywords are English, already folded.
            guard compiled.matches(item.searchBlob) else { return false }
            guard let letters = compiled.letters, letters.isArabic else { return true }
            return letters.hold(in: ([item.title, item.subtitle] + item.localizedSearchNames).joined(separator: " \u{2013} "))
        }
        // A resource NAMED for the query leads the ones that carry it as a keyword. The translated names
        // come after the English ones, so an English query ranks exactly as it always did.
        return SearchRank.sorted(matched, by: query) { [$0.title, $0.subtitle] + $0.localizedSearchNames }
    }

    /// The search's list: the Ask AI row, matching RESOURCES, then the article matches from both
    /// Pillars & Beliefs and the How-to guides, each labelled with where it lives.
    @ViewBuilder
    private func searchResultSections(query: String) -> some View {
        let resources = searchFilters.shows(.resources) ? matchingResources(query) : []
        Group {
            SearchTermsSection(searchText: $searchText)

            if searchFilters.shows(.askAI) {
                AskAISearchSection(query: query, translated: true)
            }

            if !resources.isEmpty {
                Section(header: SectionPillHeader(title: String(localized: "RESOURCES"), count: resources.count, icon: "magnifyingglass", countText: SearchResultCount.text(resources.count, .resource))) {
                    ForEach(resources, id: \.self) { item in
                        resourceSearchRow(item, query: query)
                    }
                }
            }

            IslamArticleSearchSections(
                query: query,
                homes: Set(Self.searchedHomes),
                contentHits: articleSearch.contentHits,
                isSearching: articleSearch.isSearching,
                showHome: true,
                openViaHome: true,
                // The headers and menus are this screen's; the rows under them are the English articles.
                articlesTitle: String(localized: "ARTICLES"),
                passagesTitle: String(localized: "IN THE ARTICLES"),
                hasOtherResults: !resources.isEmpty,
                scrollLabel: { entry in
                    switch entry.home {
                    case .pillars: return String(localized: "Scroll To Pillars & Beliefs")
                    case .guides: return String(localized: "Scroll To How-To Guides")
                    case .proving: return String(localized: "Scroll To Proving Islam")
                    default: return String(localized: "Scroll To \(IslamDestination.resource(for: entry.home).displayTitle)")
                    }
                },
                onScrollTo: { entry in
                    // The article's own row is inside its resource; the nearest thing on THIS screen is
                    // the resource row, so that is where the list scrolls.
                    scrollToResource(IslamDestination.resource(for: entry.home))
                },
                filters: searchFilters,
                exactLetters: $searchFilters.exactLetters,
                reference: articleSearch.reference,
                duas: DuaSearchSection(query: query, hits: articleSearch.duaHits, wordRule: searchFilters.wordRule(for: query),
                                       onScrollTo: { scrollToResource(.commonDuas) })
            )
        }
        .themedListRowBackground()
    }

    private func scrollToResource(_ item: IslamDestination) {
        withAnimation { searchText = "" }
        // In the grid a whole section is ONE row of the list, and a tile's own id is unknown to the list until
        // that row is built: land on the section's row, or Scroll To did nothing below the first screen
        // (2026-12-26).
        if settings.islamGridMode {
            scrollTarget = Self.sectionRowID(settings.islamGroupResources ? item.group.title : "ISLAMIC RESOURCES")
        } else {
            scrollTarget = Self.rowID(item)
        }
    }

    private static func rowID(_ item: IslamDestination) -> String { "resource_\(item.rawValue)" }
    private static func sectionRowID(_ section: String) -> String { "section_\(section)" }

    /// A resource as a search result: the list row with the match coloured, whatever the grid toggle
    /// says (a grid tile cannot carry a context menu). Its menu and leading swipe scroll the list back
    /// to the resource's own row, the Quran list's grammar.
    @ViewBuilder
    private func resourceSearchRow(_ item: IslamDestination, query: String) -> some View {
        let label = HStack(spacing: 12) {
            AccentIconChip(systemImage: item.systemImage)

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 6) {
                    HighlightedSnippet(source: item.displayTitle, term: query, font: .body,
                                       accent: settings.accentColor.color, fg: .primary)
                    if item.readsEnglishOnly && EnglishOnly.isShown {
                        EnglishOnlyTag()
                    }
                }

                HighlightedSnippet(source: item.displaySubtitle, term: query, font: .caption,
                                   accent: settings.accentColor.color, fg: .secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 3)

        let link = Group {
            if #available(iOS 16.0, *), usesColumnNavigation {
                Button { selectSplitResource(item) } label: {
                    label
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .tag(item)
                .rowSelectionHighlight(selectedResource == item)
            } else if #available(iOS 16.0, *) {
                NavigationLink(value: item) { label }
            } else {
                NavigationLink(destination: LazyDestination { Self.destinationView(for: item) }) { label }
            }
        }

        link
            .contextMenu {
                favoriteToggleButton(item)

                Divider()

                Button {
                    settings.hapticFeedback()
                    scrollToResource(item)
                } label: {
                    Label("Scroll To Resource", systemImage: "arrow.down.circle")
                }
            }
            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                ScrollDownButton { scrollToResource(item) }
                resourceSwipeFavoriteButton(item)
            }
    }
    #endif

    #if os(iOS)
    /// The favorites section plus the full resource list, honoring the app-wide grid toggle. Value-based
    /// navigation (iOS 16+): the enum IS the row, so favorites, grid tiles, and list rows all push through
    /// the same `navigationDestination`.
    @available(iOS 16.0, *)
    @ViewBuilder
    private var modernResourceSections: some View {
        startHereSection(split: false)

        let favorites = favoriteResources
        if !favorites.isEmpty {
            Section(header: SectionPillHeader(
                title: String(localized: "FAVORITES"),
                count: favorites.count,
                icon: "star.fill",
                accentTitle: true,
                isExpanded: $showIslamFavorites,
                selectButton: SavedSelectButton(.resources, ids: favorites.map(\.rawValue))
            )) {
                if showIslamFavorites {
                    resourceItems(favorites, saved: .resources)
                }
            }
        }

        ForEach(resourceSections()) { section in
            Section(header: resourceSectionHeader(title: section.title, icon: section.systemImage,
                                                  englishOnly: section.englishOnly)) {
                if settings.islamGridMode {
                    resourceItems(section.items, fullRows: section.fullRows)
                        // The section's one grid row, so a scroll can land on a section that the lazy
                        // List has not built yet (a tile's own id is unknown until its row exists).
                        .id(Self.sectionRowID(section.id))
                } else {
                    // Not on the list's rows: on a ForEach it lands on EVERY row as its outer id, over
                    // the `resource_` id that Scroll To lands on.
                    resourceItems(section.items)
                }
            }
        }
    }

    /// A section's header on the tab: its symbol and title. No count since 2026-12-26: it only ever said how
    /// many tiles stand under it, and the Quran and Hadith tabs' catalogs count nothing either.
    @ViewBuilder
    private func resourceSectionHeader(title: String, icon: String, englishOnly: Bool) -> some View {
        if englishOnly && EnglishOnly.isShown {
            SectionHeaderLine(title, icon: icon) { EnglishOnlyTag() }
        } else {
            SectionIconHeader(title, icon: icon)
        }
    }

    @available(iOS 16.0, *)
    @ViewBuilder
    private func resourceItems(_ items: [IslamDestination], fullRows: Bool = false, saved: SavedKind? = nil) -> some View {
        if settings.islamGridMode {
            // Whole rows of tiles, then whatever closes the run (`resourceRows`): a row of two, or a
            // full row, which is always how Ask AI is drawn (Abu, 2026-09-19: the references are what
            // the tab is for; the assistant is the thing you reach for when they have not answered
            // you). The app's own sections are whole rows of three, so in them this is one grid.
            let columns = dynamicTypeSize.isAccessibilitySize ? 2 : 3
            let rows = resourceRows(items, columns: columns, fullRows: fullRows)

            // Press-and-hold offers the row's menu through `GridTileMenu` - a plain `contextMenu`
            // here would lift the WHOLE row (every tile at once) as its preview, since the grid is
            // one grid inside a single List row.
            //
            // The grids and the full rows share ONE List row, 8 pt apart like the tiles themselves.
            // As separate rows each carried its own ~16 pt inset, so a banner sat 33 pt under the
            // tiles, and a section holding only Ask AI (Favorites, with it as the one favorite) still
            // drew the grid's row with nothing in it: an empty block above the banner (Abu,
            // 2026-09-20, "weird top padding for ask ai").
            resourceGrid(rows, columns: columns) { item in
                resourceTileButton(item)
                    .picksSaved(saved, id: item.rawValue, name: item.displayTitle, isTile: true)
            } banner: { banner in
                resourceGridStar(banner, on: GridTileMenu {
                    settings.hapticFeedback()
                    islamPath.append(banner)
                } menu: {
                    favoriteToggleButton(banner)
                } label: {
                    resourceBanner(banner)
                })
                .id(Self.rowID(banner))
                .picksSaved(saved, id: banner.rawValue, name: banner.displayTitle, isTile: true)
            }
            // Every title at one size, the largest at which the longest fits a tile `columns` across
            // (`PhoneResourceTitleSize`).
            .modifier(PhoneResourceTitleSize(titles: IslamDestination.tileTitles, columns: columns))
            // 1, not 4: the section row already carries ~16pt of its own vertical inset, so 4
            // put the tiles 20pt from the container's top and bottom edges against 17pt at the
            // sides. Measured on the iPhone 17 Pro; 1 lands all four insets on 17pt.
            .padding(.vertical, 1)
            // One cell, so it draws no separator of its own; hidden anyway so a rule can never
            // appear under the section's last row.
            .listRowSeparator(.hidden)
        } else {
            ForEach(items, id: \.self) { item in
                NavigationLink(value: item) {
                    toolLabel(item.displayTitle, systemImage: item.systemImage, subtitle: item.displaySubtitle,
                              englishOnly: item.readsEnglishOnly)
                }
                .picksSaved(saved, id: item.rawValue, name: item.displayTitle)
                .id(Self.rowID(item))
                .contextMenu { favoriteToggleButton(item) }
                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                    resourceSwipeFavoriteButton(item)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    resourceSwipeFavoriteButton(item)
                }
            }
        }
    }

    /// A section's resources as tiles, the phone's list and the sidebar alike: the whole rows, then the
    /// rows of two, then the full rows (`resourceRows`).
    @available(iOS 16.0, *)
    private func resourceGrid<Tile: View, Banner: View>(
        _ rows: ResourceRows, columns: Int,
        @ViewBuilder tile: @escaping (IslamDestination) -> Tile,
        @ViewBuilder banner: @escaping (IslamDestination) -> Banner
    ) -> some View {
        VStack(spacing: 8) {
            if !rows.tiles.isEmpty {
                // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different
                // height on each self-sizing pass, which iOS 26 traps on.
                SummaryTileGrid(columns: columns, spacing: 8) {
                    ForEach(rows.tiles, id: \.self) { tile($0) }
                }
            }

            // The rows of two: the same tiles, only wider (the title keeps its two reserved lines,
            // so a pair stands exactly as tall as a row of three).
            if !rows.pairs.isEmpty {
                SummaryTileGrid(columns: 2, spacing: 8) {
                    ForEach(rows.pairs.flatMap { $0 }, id: \.self) { tile($0) }
                }
            }

            ForEach(rows.banners, id: \.self) { banner($0) }
        }
    }

    /// One tile of the grid: a tap opens the resource, a hold offers its menu, Favorite in it. A star
    /// marks the favorites alone, as on the Quran and Hadith tabs.
    @available(iOS 16.0, *)
    private func resourceTileButton(_ item: IslamDestination) -> some View {
        resourceGridStar(item, on: GridTileMenu {
            settings.hapticFeedback()
            islamPath.append(item)
        } menu: {
            favoriteToggleButton(item)
        } label: {
            resourceGridTile(item)
        })
        .id(Self.rowID(item))
    }

    private func resourceSwipeFavoriteButton(_ item: IslamDestination) -> some View {
        Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut) {
                settings.toggleIslamResourceFavorite(item.rawValue)
            }
        } label: {
            Label(settings.isIslamResourceFavorite(item.rawValue) ? "Unfavorite" : "Favorite",
                  systemImage: settings.isIslamResourceFavorite(item.rawValue) ? "star.fill" : "star")
        }
        .tint(settings.accentColor.color)
    }

    /// A full row in grid mode (`resourceRows`): the chip, the title, and the caption the one-third
    /// tile had no room for. Deliberately the same glass and favorite tinting as a tile,
    /// so it reads as the same family of control at a different size.
    @available(iOS 16.0, *)
    private func resourceBanner(_ item: IslamDestination) -> some View {
        HStack(spacing: 12) {
            AccentIconChip(systemImage: item.systemImage, size: 32)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.displayTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        // Two lines at most, like a tile's title.
                        .lineLimit(2)
                    if item.readsEnglishOnly && EnglishOnly.isShown {
                        EnglishOnlyTag()
                    }
                }

                // One line, never shrunk: every subtitle is written to fit it (Abu, 2026-11-30: "Make
                // each one line limit 2 and the description of it has one line limit 1 keep it short").
                // Two lines made the full row a third taller than the title needs.
                Text(item.displaySubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .contentShape(Rectangle())
        .contentSurface(
            clear: !settings.isIslamResourceFavorite(item.rawValue),
            rectangle: true,
            useColor: settings.isIslamResourceFavorite(item.rawValue) ? 0.25 : nil,
            customTint: settings.isIslamResourceFavorite(item.rawValue) ? settings.accentColor.color : nil,
            inRow: true
        )
        // The Qiraat Explorer's row builds the place the Explorer opens on as it comes on screen.
        .onAppear {
            #if HAS_QURAN
            if item == .qiraatExplorer { QiraatExplorerView.prewarm() }
            #endif
        }
    }

    @available(iOS 16.0, *)
    private func resourceGridTile(_ item: IslamDestination) -> some View {
        VStack(spacing: 6) {
            AccentIconChip(systemImage: item.systemImage, size: 32)

            Text(item.gridTitle)
                // The caption size, or the one size the sidebar grid fits every title to.
                .modifier(ResourceTileTitleFont())
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)
                // A third line at the accessibility sizes, where even half a row wraps the longer names.
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 2, reservesSpace: true)
                .minimumScaleFactor(0.8)
        }
        // As tall as its row: a title that shrinks to fit is shorter than its neighbours'.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        // The leading corner, across from the favorite star: "EN" where the page reads English only.
        .overlay(alignment: .topLeading) {
            if item.readsEnglishOnly && EnglishOnly.isShown {
                EnglishOnlyTag(compact: true)
                    .padding(7)
            }
        }
        .contentShape(Rectangle())
        // Favorites are accent-tinted, everything else is clear - the same pattern as the surah, 99 Names,
        // and Arabic letter grids, so a favorite reads the same way everywhere.
        .contentSurface(
            clear: !settings.isIslamResourceFavorite(item.rawValue),
            rectangle: true,
            useColor: settings.isIslamResourceFavorite(item.rawValue) ? 0.25 : nil,
            customTint: settings.isIslamResourceFavorite(item.rawValue) ? settings.accentColor.color : nil,
            inRow: true
        )
    }

    /// The tile's corner star, applied OUTSIDE `GridTileMenu` (its 30 pt tap target would otherwise
    /// fight the long press that opens the menu).
    @available(iOS 16.0, *)
    private func resourceGridStar<V: View>(_ item: IslamDestination, on view: V) -> some View {
        view.gridFavoriteStar(
            isFavorite: settings.isIslamResourceFavorite(item.rawValue),
            accent: settings.accentColor.color,
            accessibilityName: item.displayTitle,
            showsOutline: false
        ) {
            settings.toggleIslamResourceFavorite(item.rawValue)
        }
    }
    #endif

    #if os(iOS)
    /// Start Here: the guided path About You switches on for anyone who is not simply at home in all
    /// of this already (a revert, someone just getting started, someone learning about Islam). It
    /// leads the tab, above Favorites, because for that reader it IS what the tab is for; each step
    /// ticks itself off when its resource is opened (`destinationView(for:)`), and Hide puts the
    /// whole thing away (About You, in Settings, brings it back).
    ///
    /// Always rows, in grid mode too: a path is read top to bottom, and tiles have no order. And drawn as
    /// a path: one line runs down through the steps, the ones behind you are checked and quiet, and only
    /// the next one carries its icon and its caption. Every step had both until 2026-12-19 ("looks so
    /// chopped and ugly"): five captions broken over two lines, and a section a screen tall.
    @available(iOS 16.0, *)
    @ViewBuilder
    private func startHereSection(split: Bool) -> some View {
        if StartHere.isShown(settings), let background = settings.userBackground {
            let steps = StartHere.steps(for: background)
            let visited = StartHere.visited(settings)
            Section(header: startHereHeader(done: steps.filter { visited.contains($0.id) }.count, of: steps.count)) {
                if split {
                    // The sidebar's rows carry a tag and the selection's cell, which must sit on
                    // the row itself, and the one step that leaves the tab carries neither. So
                    // that each row is still one view by its type (see `OneRow`), the steps go in
                    // as three runs: the resource steps before that step, the step, the ones after.
                    let cut = steps.firstIndex { destination(of: $0) == nil } ?? steps.endIndex
                    startHereSidebarRows(steps[..<cut], in: steps, visited: visited)
                    if cut < steps.endIndex {
                        startHereLeavingRow(steps[cut], place: startHerePlace(of: steps[cut], in: steps, visited: visited, joined: false))
                        startHereSidebarRows(steps[(cut + 1)...], in: steps, visited: visited)
                    }
                } else {
                    // The iPhone's stack: a link or a button with nothing for the cell, so the
                    // branch can sit in one view, as a List row should be (see `OneRow`).
                    ForEach(steps) { step in
                        OneRow { startHereRow(step, place: startHerePlace(of: step, in: steps, visited: visited, joined: Self.joinsStartHereRows)) }
                            .startHerePathRow()
                    }
                }
            }
        }
    }

    private func startHereHeader(done: Int, of total: Int) -> some View {
        SectionHeaderLine(String(localized: "START HERE"), icon: "flag.fill", accentTitle: true) {
            CountPill(count: done, countText: String(localized: "\(done) of \(total)"))
            SectionHeaderAction(String(localized: "Hide")) {
                withAnimation(.easeInOut) { settings.startHereHidden = true }
            }
            .accessibilityLabel("Hide Start Here")
        }
    }

    /// Where a step stands on the path.
    private struct StartHerePlace {
        enum Mark { case done, next, later }

        let mark: Mark
        let number: Int
        let isFirst: Bool
        let isLast: Bool
        /// The step above it is done, so the line down to it is the accent's.
        let reached: Bool
        /// The line runs on from row to row. Not in the sidebar, whose rows are spaced apart and wear the
        /// selection, nor before iOS 26, where a row keeps its own air above and below.
        let joined: Bool
    }

    private static var joinsStartHereRows: Bool {
        if #available(iOS 26.0, *) { return true }
        return false
    }

    private func startHerePlace(of step: StartHereStep, in steps: [StartHereStep], visited: Set<String>, joined: Bool) -> StartHerePlace {
        let index = steps.firstIndex { $0.id == step.id } ?? 0
        let next = steps.first { !visited.contains($0.id) }?.id
        return StartHerePlace(mark: visited.contains(step.id) ? .done : (step.id == next ? .next : .later),
                              number: index + 1, isFirst: index == 0, isLast: index == steps.count - 1,
                              reached: index > 0 && visited.contains(steps[index - 1].id), joined: joined)
    }

    /// The resource a step opens, or nil for the one step that leaves the tab.
    private func destination(of step: StartHereStep) -> IslamDestination? {
        step.resource.flatMap(IslamDestination.init(rawValue:))
    }

    /// The sidebar's rows for a run of resource steps. Tagged AND highlighted (2026-10-05):
    /// untagged, a row cleared the sidebar's selection on every tap, so opening a Start Here step
    /// wiped the highlight off the resource row it had just selected further down the list.
    @available(iOS 16.0, *)
    private func startHereSidebarRows(_ run: ArraySlice<StartHereStep>, in steps: [StartHereStep], visited: Set<String>) -> some View {
        ForEach(run.paired { destination(of: $0) }, id: \.item.id) { entry in
            Button {
                selectSplitResource(entry.found)
            } label: {
                startHereLabel(entry.item, place: startHerePlace(of: entry.item, in: steps, visited: visited, joined: false))
            }
            .buttonStyle(.plain)
            .contentShape(Rectangle())
            .tag(entry.found)
            .rowSelectionHighlight(selectedResource == entry.found)
        }
    }

    /// The iPhone's row for a step: a link to its resource, or the step that leaves the tab.
    @available(iOS 16.0, *)
    @ViewBuilder
    private func startHereRow(_ step: StartHereStep, place: StartHerePlace) -> some View {
        if let resource = destination(of: step) {
            NavigationLink(value: resource) { startHereLabel(step, place: place) }
        } else {
            startHereLeavingRow(step, place: place)
        }
    }

    /// The one step that leaves the tab: the Quran. `AppNavigation` switches tabs. (Only an app
    /// with the Quran lists that step: `StartHere.steps` drops it elsewhere.)
    @ViewBuilder
    private func startHereLeavingRow(_ step: StartHereStep, place: StartHerePlace) -> some View {
        #if HAS_QURAN
        Button {
            settings.hapticFeedback()
            StartHere.markVisited(resource: nil)
            AppNavigation.shared.open(.tab)
        } label: {
            HStack {
                startHereLabel(step, place: place)
                Spacer(minLength: 8)
                Image(systemName: "arrow.up.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        #endif
    }

    private func startHereLabel(_ step: StartHereStep, place: StartHerePlace) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(step.title)
                .fontWeight(place.mark == .next ? .semibold : .regular)
                .foregroundColor(place.mark == .done ? .secondary : .primary)

            if place.mark == .next {
                Text(step.subtitle.localizedDigits)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, place.joined ? 13 : 3)
        .padding(.leading, Self.startHereMarkWidth + 12)
        // The whole row, not just the words: the List's row floor (about 52 pt on iOS 26) is taller
        // than a one-line step, and a label that stopped at its words left the line a few points
        // short of each row's edge, so the path read as a dashed one (2026-12-20).
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .overlay(alignment: .leading) { startHereMark(step, place: place) }
        .accessibilityLabel(place.mark == .done ? String(localized: "\(step.title). \(step.subtitle). Opened")
                                                : String(localized: "\(step.title). \(step.subtitle)"))
    }

    /// The chips' width in the rows below, so the path's titles start where theirs do.
    private static let startHereMarkWidth: CGFloat = 29

    /// A step's mark and its part of the line: a check behind you, the step's own icon where you are, a
    /// number ahead.
    private func startHereMark(_ step: StartHereStep, place: StartHerePlace) -> some View {
        let accent = settings.accentColor.color

        // Square ends: two rows' halves meet at the rows' edge, where rounded ends pinched the line.
        func line(shown: Bool, reached: Bool) -> some View {
            Rectangle()
                .fill(reached ? accent.opacity(0.55) : Color.secondary.opacity(0.25))
                .frame(width: 2)
                .frame(maxHeight: .infinity)
                .opacity(shown && place.joined ? 1 : 0)
        }

        return VStack(spacing: 3) {
            line(shown: !place.isFirst, reached: place.reached)

            switch place.mark {
            case .done:
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(accent)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(accent.opacity(0.18)))
            case .next:
                AccentIconChip(systemImage: step.systemImage)
            case .later:
                Text(verbatim: place.number.formatted())
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.secondary)
                    .frame(width: 24, height: 24)
                    .background(Circle().strokeBorder(Color.secondary.opacity(0.35), lineWidth: 1.5))
            }

            line(shown: !place.isLast, reached: place.mark == .done)
        }
        .frame(width: Self.startHereMarkWidth)
        .accessibilityHidden(true)
    }
    #endif

    #if os(iOS)
    @available(iOS 16.0, *)
    private var islamSidebar: some View {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return islamListChrome(query: query) {
            List(selection: $selectedResource) {
                if query.isEmpty {
                    islamListEntries(split: true)
                } else {
                    searchResultSections(query: query)
                }
            }
            // The detail column's screens show the Now Playing bar; suppress the sidebar's copy or
            // recitation puts one identical bar in EACH column (the Quran tab's rule).
            .applyConditionalListStyle(disableNowPlayingInset: true)
            .compactListSectionSpacing()
        }
    }

    /// One of the TODAY section's doors: pushed on the phone (not while a resource's push is still in
    /// flight), opened in the wide column beside the sidebar.
    private func raiseTodayDoor(_ door: IslamTodayDoor) {
        if usesColumnNavigation {
            detailColumn.open { IslamTodayPage(door: door) }
        } else if islamPath.isEmpty {
            todayDoor = door
        }
    }

    /// The More menu's items: the tutorial, the grid or list switch, worded and drawn as the other tabs'
    /// are, and the resources in one section or one per subject (`islamGroupResources`). Kept as short
    /// as the tab allows (Abu, 2026-11-24: "so the top left ellipses has as little options as possible").
    @ViewBuilder
    private var islamMoreMenuItems: some View {
        TutorialMenuItem(tab: .islam)
        Divider()
        MenuGridSwitch(showsGrid: settings.islamGridMode) {
            withAnimation { settings.islamGridMode.toggle() }
        }
        MenuChoiceRows(
            String(localized: "Resources"),
            choices: [
                MenuChoice(false, String(localized: "One Section", comment: "The Islam tab's resources in one list, beside By Subject"),
                           systemImage: "rectangle.stack"),
                MenuChoice(true, String(localized: "By Subject", comment: "The Islam tab's resources grouped, beside One Section"),
                           systemImage: "rectangle.3.group"),
            ],
            selection: settings.islamGroupResources
        ) { grouped in
            withAnimation { settings.islamGroupResources = grouped }
        }
    }

    @available(iOS 16.0, *)
    private var islamDetail: some View {
        // Re-identify the detail by the current selection so the split-view detail always rebuilds when the
        // sidebar selection changes. Without this the detail could get "stuck" on a previous item after the
        // view disappeared and came back on iPad/Mac.
        Self.destinationView(for: selectedResource ?? .arabicAlphabet)
            .pushDestination(item: $linkedPage) { page in
                linkedPageView(page, overItsResource: true)
            }
            .detailPages(detailColumn)
            .id(islamDetailIdentity)
    }

    /// A shared link's page lands (AppLink.swift). On the iPhone the stack goes back to the tab and
    /// the page is pushed over it; in the iPad's columns the sidebar selects the resource the page
    /// belongs to and the page is pushed over that resource in the detail column. Either push
    /// waits for the stack under it to settle, like every programmatic push on this tab.
    private func openLinkedPage(_ page: IslamLinkedPage) {
        DispatchQueue.main.asyncAfter(deadline: .now() + LinkLanding.settle) {
            AppNavigation.shared.pendingIslam = nil
            guard #available(iOS 16.0, *) else { return }
            // A linked page already open has to leave before the next one is pushed. Cleared and set
            // again in the same breath, the push kept the page it had: a second link into the same
            // library (another article, another lesson) showed the first link's page (2026-12-25).
            let hadPage = linkedPage != nil
            linkedPage = nil
            var settles = hadPage
            if columnLayoutActive {
                selectedResource = Self.resource(owning: page)
                islamDetailRefreshToken += 1
                settles = true
            } else if !islamPath.isEmpty {
                islamPath.removeAll()
                settles = true
            }
            Task { @MainActor in
                // The Miracles library parses on first use; off the main thread and BEFORE the push,
                // so the page opens on its text and never on a spinner.
                if case .miracle = page {
                    _ = await Task.detached(priority: .userInitiated) { MiraclesStore.shared.library() }.value
                }
                // The course pack likewise, so a lesson opens on its page.
                if case .lesson = page {
                    _ = await Task.detached(priority: .userInitiated) { TajweedLessonsStore.shared.course() }.value
                }
                if settles { try? await Task.sleep(nanoseconds: 450_000_000) }
                linkedPage = page
            }
        }
    }

    private static func resource(owning page: IslamLinkedPage) -> IslamDestination {
        switch page {
        case .article(let id):
            return IslamArticleCatalog.byID[id].map { IslamDestination.resource(for: $0.home) } ?? .pillarsAndBasics
        case .sunnah: return .sunnahsOfProphet
        case .prophecy: return .propheciesOfProphet
        case .prophetMiracle: return .miraclesOfProphets
        case .miracle: return .miraclesOfQuran
        case .tajweed: return .tajweedFoundations
        case .lesson: return .tajweedCourse
        case .grammar: return .arabicGrammar
        case .foundation: return .grammarFoundations
        case .letter: return .arabicAlphabet
        case .arabicTopic(let id):
            switch ArabicTopicCatalog.topic(id: id)?.section {
            case .practice, .readingTest: return .arabicPractice
            case .grammar: return .arabicGrammar
            case .quranWords: return .quranWords
            default: return .arabicAlphabet
            }
        }
    }

    /// The screen a linked page is. `overItsResource`: the iPad's detail column already shows the
    /// page's index under the push, so a catalog article opens alone there; on the iPhone it stacks
    /// on its index (Islam, Pillars & Beliefs, Shahadah), the way a search result opens it.
    ///
    /// An article page carries no Islam Settings gear of its own, as when it is opened from its
    /// index; the gear goes on the screens that are a resource's root (the index under an article,
    /// and the fallbacks below).
    ///
    /// A page this build does not carry (a later version's article) opens the library it would have
    /// been in: the link still lands somewhere that makes sense. The router already sends such a
    /// link to the library, so these are the fallbacks of a fallback.
    @ViewBuilder
    private func linkedPageView(_ page: IslamLinkedPage, overItsResource: Bool) -> some View {
        switch page {
        case .article(let id):
            if let entry = IslamArticleCatalog.byID[id] {
                if overItsResource {
                    IslamArticleCatalog.destination(entry)
                } else {
                    IslamArticleCatalog.homeDestination(entry.home, opening: IslamArticleOpenRequest(id: entry.id))
                }
            } else {
                PillarsView()
            }
        case .sunnah(let id):
            if let entry = SunnahView.entries.first(where: { $0.id == id }) {
                SunnahArticleView(entry: entry)
            } else {
                SunnahView().openScreen(.sunnahLibrary)
            }
        case .prophecy(let id):
            if let entry = PropheciesView.entries.first(where: { $0.id == id }) {
                ProphecyArticleView(entry: entry)
            } else {
                PropheciesView().openScreen(.propheciesLibrary)
            }
        case .prophetMiracle(let id):
            if let entry = ProphetMiraclesView.entries.first(where: { $0.id == id }) {
                ProphetMiracleArticleView(entry: entry)
            } else {
                ProphetMiraclesView().openScreen(.prophetMiraclesLibrary)
            }
        case .miracle(let slug):
            // Parsed before the push (`openLinkedPage`), so this lookup is a dictionary read.
            if let article = MiraclesStore.shared.article(slug: slug) {
                MiracleArticleView(article: article)
            } else {
                MiraclesView().openScreen(.miraclesLibrary)
            }
        case .tajweed(let raw):
            if let topic = TajweedTopic(rawValue: raw) {
                topic.destination
            } else {
                TajweedFoundationsView()
            }
        case .lesson(let id):
            // A lesson this build does not carry says so over the course (`TajweedLessonScreen`).
            TajweedLessonScreen(lessonID: id)
        case .grammar(let raw):
            // With Previous | Next at its foot, as the index opens it.
            if let topic = ArabicGrammarTopic.named(raw) {
                topic.pagedDestination
            } else {
                ArabicGrammarView()
            }
        case .foundation(let raw):
            if let topic = GrammarFoundation(rawValue: raw) {
                GrammarFoundationPageView(topic: topic)
            } else {
                GrammarFoundationsView()
            }
        case .letter(let id):
            // Stepped through its run with the bar's arrows, as the alphabet opens it.
            if let letter = LetterData.linked(id) {
                ArabicLetterView(letterData: letter)
            } else {
                ArabicView()
            }
        case .arabicTopic(let id):
            if ArabicTopicCatalog.topic(id: id) != nil {
                ArabicTopicDestination(id: id)
            } else {
                ArabicView()
            }
        }
    }

    /// A resource as the stack opens it: by its name alone, so the same one is known for the same. The stack asks for its
    /// pages again whenever one of them says where it can lead, and a page made new each time says it again: with a slow
    /// page coming up over the Qiraat Explorer the two went round for minutes, and the app with them (2027-01-01).
    private struct ResourcePage: View {
        let destination: IslamDestination

        var body: some View { LazyDestination { IslamView.destinationView(for: destination) } }
    }

    /// The one door every resource is opened through (the stack, the search rows, the iPad detail). The Islam
    /// Settings row is in each page's own ⋯ (`PageBar`).
    @ViewBuilder
    private static func destinationView(for destination: IslamDestination) -> some View {
        resourceScreen(for: destination)
        // Start Here ticks a step off when its resource is opened, by whichever route.
        .onAppear { StartHere.markVisited(resource: destination.rawValue) }
        .countsOpening(.resource(destination.rawValue))
        // An article's door back to this page greys (`ArticleDoor.resource`).
        .openScreen(.islamResource, id: destination.rawValue)
        #if os(iOS)
        .environment(\.skeletonShape, .resource)
        #endif
    }

    /// A resource's own screen. Static, so another tab can push the very screen this tab opens
    /// (`openedElsewhere(_:)`).
    @ViewBuilder
    private static func resourceScreen(for destination: IslamDestination) -> some View {
        switch destination {
        case .askAI:
            if #available(iOS 16.0, *) {
                AskAIChatView()
            }
        case .arabicAlphabet:
            ArabicView()
        case .arabicPractice:
            ArabicPracticeView()
        case .grammarFoundations:
            GrammarFoundationsView()
        case .arabicGrammar:
            ArabicGrammarView()
        case .grammarPractice:
            GrammarPracticeView()
        case .quranWords:
            // Listed only with the Quran on the phone (`available`).
            #if HAS_QURAN && os(iOS)
            QuranWordsView()
            #endif
        case .tajweedFoundations:
            // `-showQiraatAnalysis` opens the buried textual-comparison page directly: it normally
            // takes seven taps at the bottom of the Qiraat guide, and taps aren't scriptable in the
            // simulator, so headless verification needs a way in.
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-showQiraatAnalysis") {
                QiraatTextAnalysisView()
            } else {
                TajweedFoundationsView()
            }
            #else
            TajweedFoundationsView()
            #endif
        case .tajweedCourse:
            // Listed only where the course's pack ships (`available`), which is with the Quran.
            #if HAS_QURAN
            TajweedCourseView()
            #endif
        case .tajweedPractice:
            // With the course it tests.
            #if HAS_QURAN
            TajweedPracticeView()
            #endif
        case .commonAdhkar:
            AdhkarView()
        case .commonDuas:
            DuaView()
        case .tasbihCounter:
            TasbihView()
        case .zakahCalculator:
            ZakahCalculatorView()
        case .inheritanceCalculator:
            InheritanceCalculatorView()
        case .namesOfAllah:
            NamesView()
        case .hijriCalendarConverter:
            DateView()
        #if HAS_ADHAN
        case .masjidLocator:
            PlaceLocatorView(profile: .masjid)
        case .halalFoodLocator:
            PlaceLocatorView(profile: .halalFood)
        #endif
        case .islamicWallpapers:
            WallpaperView()
        case .kaaba3D:
            #if os(iOS)
            HolySitePage(site: .kaaba)
            #else
            EmptyView()
            #endif
        case .nabawi3D:
            #if os(iOS)
            HolySitePage(site: .nabawi)
            #else
            EmptyView()
            #endif
        case .aqsa3D:
            #if os(iOS)
            HolySitePage(site: .aqsa)
            #else
            EmptyView()
            #endif
        case .hajj3D:
            #if os(iOS)
            HolySitePage(site: .hajj)
            #else
            EmptyView()
            #endif
        case .pillarsAndBasics:
            PillarsView()
        case .howToGuides:
            GuidesView()
        // Each library declares itself open, as Proving Islam does, so a door back to it further down
        // this stack (the What is the Sunnah? page's RESOURCES row, Proving Islam's library rows) greys
        // instead of pushing a second copy of the library.
        case .miraclesOfQuran:
            MiraclesView().openScreen(.miraclesLibrary)
        case .propheciesOfProphet:
            PropheciesView().openScreen(.propheciesLibrary)
        case .miraclesOfProphets:
            ProphetMiraclesView().openScreen(.prophetMiraclesLibrary)
        case .sunnahsOfProphet:
            SunnahView().openScreen(.sunnahLibrary)
        case .provingIslam:
            ProvingIslamView().openScreen(.provingIslamLibrary)
        case .prophetStories, .sahabahAndSalaf, .quranPreservation, .hadithScience, .refutingReligions, .dominoProcess:
            if let home = destination.libraryHome {
                IslamLibraryView(home: home).openScreen(.articleLibrary, id: home.rawValue)
            }
        case .journal:
            JournalView()
        case .rakahCounter:
            RakahCounterPhoneView()
        case .qiraatExplorer:
            // Listed only with the Quran (`available`). Opens where it was left (`QiraatExplorerMemory`).
            #if HAS_QURAN
            QiraatExplorerView()
            #endif
        }
    }

    /// The symbol of a resource another tab links to (`TabResource`, TabAbout.swift), by its raw value;
    /// nil when this build does not list it (a sibling app without it, the Rakah Counter on a Mac), and
    /// the door is then left off.
    static func resourceSymbol(_ raw: String) -> String? {
        guard let destination = IslamDestination(rawValue: raw),
              IslamDestination.available.contains(destination) else { return nil }
        return destination.systemImage
    }

    /// How many resources the tab lists, Ask AI aside: a conversation, not a page (Islam Stats).
    static var resourceCount: Int { IslamDestination.available.filter { $0 != .askAI }.count }

    /// What another tab's Resources page shows for a resource (`TabResourcesView`, TabAbout.swift): the
    /// name and caption the Islam tab's full row shows, and the Islam-tab section it lives in, so that
    /// page groups its rows under the same headers in the same order. Nil when this build does not list
    /// it, and the row is then left off.
    static func resourceInfo(_ raw: String) -> IslamResourceInfo? {
        guard let destination = IslamDestination(rawValue: raw),
              IslamDestination.available.contains(destination) else { return nil }
        let group = destination.group
        return IslamResourceInfo(title: destination.displayTitle, subtitle: destination.displaySubtitle,
                                 systemImage: destination.systemImage, section: group.displayTitle,
                                 sectionSymbol: group.systemImage,
                                 sectionOrder: ResourceGroup.allCases.firstIndex(of: group) ?? 0,
                                 readsEnglishOnly: destination.readsEnglishOnly)
    }

    /// A resource pushed on ANOTHER tab's stack, dressed as this tab dresses it (`destinationView`):
    /// Start Here's tick, and the tab's text size, which this tab sets once
    /// on its own container and a pushed copy elsewhere would not inherit.
    @ViewBuilder
    static func openedElsewhere(_ raw: String) -> some View {
        if let destination = IslamDestination(rawValue: raw) {
            resourceScreen(for: destination)
            .onAppear { StartHere.markVisited(resource: raw) }
            .countsOpening(.resource(raw))
            .openScreen(.islamResource, id: raw)
            #if os(iOS)
            .environment(\.skeletonShape, .resource)
            #endif
        }
    }

    /// A resource as an article's door names it (`ArticleDoor.resource`): in the articles' language, and nil
    /// when this build does not list it, so the door is left off.
    static func articleResource(_ raw: String) -> (title: String, subtitle: String, systemImage: String)? {
        guard let destination = IslamDestination(rawValue: raw),
              IslamDestination.available.contains(destination) else { return nil }
        return (AppLanguage.article(destination.title), AppLanguage.article(destination.subtitle), destination.systemImage)
    }
    #endif

    private var resourcesSection: some View {
        Section(header: SectionIconHeader(String(localized: "ISLAMIC RESOURCES"), icon: "square.grid.2x2.fill")) {
            resourceLink(title: String(localized: "Arabic Alphabet"), systemImage: "textformat.size.ar") {
                ArabicView()
            }

            #if os(iOS)
            resourceLink(title: String(localized: "Arabic Practice"), systemImage: "checklist") {
                ArabicPracticeView()
            }
            #endif

            resourceLink(title: String(localized: "Grammar Foundations"), systemImage: "lightbulb") {
                GrammarFoundationsView()
            }

            resourceLink(title: String(localized: "Grammar Course"), systemImage: "character.textbox.ar") {
                ArabicGrammarView()
            }

            #if os(iOS)
            resourceLink(title: String(localized: "Grammar Practice"), systemImage: "text.badge.checkmark") {
                GrammarPracticeView()
            }
            #endif

            resourceLink(title: String(localized: "Tajweed Foundations"), systemImage: "waveform") {
                TajweedFoundationsView()
            }

            #if HAS_QURAN
            if TajweedLessonsStore.isBundled {
                resourceLink(title: String(localized: "Tajweed Course"), systemImage: "graduationcap") {
                    TajweedCourseView()
                }

                #if os(iOS)
                resourceLink(title: String(localized: "Tajweed Practice"), systemImage: "checkmark.seal") {
                    TajweedPracticeView()
                }
                #endif
            }
            #endif

            resourceLink(title: String(localized: "Dhikr & Remembrances"), systemImage: "book.closed") {
                AdhkarView()
            }

            resourceLink(title: String(localized: "Dua & Supplications"), systemImage: "text.book.closed") {
                DuaView()
            }

            resourceLink(title: String(localized: "Tasbih Counter"), systemImage: "circles.hexagonpath.fill") {
                TasbihView()
            }
            .id("tasbihCounter")

            // The watch alone: it counts from the wrist's motion (Apple Watch/RakahCounterView.swift).
            #if os(watchOS)
            resourceLink(title: String(localized: "Rakah Counter"), systemImage: "figure.mind.and.body") {
                RakahCounterView()
            }
            .id("rakahCounter")
            #endif

            #if os(iOS)
            resourceLink(title: String(localized: "Zakah Calculator"), systemImage: "percent") {
                ZakahCalculatorView()
            }

            resourceLink(title: String(localized: "Inheritance Calculator"), systemImage: "divide.circle") {
                InheritanceCalculatorView()
            }
            #endif

            resourceLink(title: String(localized: "99 Names of Allah"), systemImage: "signature") {
                NamesView()
            }

            #if os(iOS)
            resourceLink(title: String(localized: "Hijri Date Converter"), systemImage: "calendar") {
                DateView()
            }

            #if HAS_ADHAN
            resourceLink(title: String(localized: "Masjid Locator"), systemImage: "mappin.and.ellipse") {
                PlaceLocatorView(profile: .masjid)
            }

            resourceLink(title: String(localized: "Halal Food Locator"), systemImage: "fork.knife") {
                PlaceLocatorView(profile: .halalFood)
            }
            #endif
            #endif

            resourceLink(title: String(localized: "Pillars & Beliefs"), systemImage: "moon.stars") {
                PillarsView()
            }

            resourceLink(title: String(localized: "How-To Guides"), systemImage: "list.bullet.rectangle") {
                GuidesView()
            }

            #if os(iOS)
            resourceLink(title: String(localized: "Proving Islam"), systemImage: "checkmark.shield") {
                ProvingIslamView()
            }

            ForEach(IslamArticleHome.allCases.filter(\.isLibrary), id: \.self) { home in
                resourceLink(title: IslamDestination.resource(for: home).displayTitle, systemImage: home.systemImage) {
                    IslamLibraryView(home: home)
                }
            }
            #endif

            resourceLink(title: String(localized: "Islamic Wallpapers"), systemImage: "photo.on.rectangle") {
                WallpaperView()
            }
        }
    }

    #if os(iOS)
    @available(iOS 16.0, *)
    @ViewBuilder
    private var resourcesSectionSplit: some View {
        // The sidebar answers to the SAME grid toggle the iPhone list does (Abu, 2026-09-14: "Islam
        // view doesn't have grid mode top right on iPad"). It was list-only on the reasoning that a
        // grid crammed into a sidebar column reads worse than rows, and then two columns on the
        // reasoning that three read worse still - but the sidebar on an iPad is WIDER than a whole
        // iPhone, so two columns made each tile oversized and the section twice as long to scroll.
        // Three, like the iPhone (Abu, 2026-10-05: "on ipad make it 3 per grid instead of 2 like how
        // it is on iphone").
        startHereSection(split: true)

        let favorites = favoriteResources
        if !favorites.isEmpty {
            Section(header: SectionPillHeader(title: String(localized: "FAVORITES"), count: favorites.count, icon: "star.fill",
                                              accentTitle: true,
                                              selectButton: SavedSelectButton(.resources, ids: favorites.map(\.rawValue)))) {
                splitResourceItems(favorites, saved: .resources)
            }
        }

        ForEach(resourceSections()) { section in
            Section(header: HStack(spacing: 8) {
                SectionIconHeader(section.title, icon: section.systemImage)
                if section.englishOnly && EnglishOnly.isShown {
                    Spacer(minLength: 4)
                    EnglishOnlyTag()
                }
            }) {
                if settings.islamGridMode {
                    // The section's one grid row carries the section's id, as the iPhone's does, so Scroll To
                    // can land on a section the lazy list has not built yet (2026-12-26).
                    splitResourceItems(section.items, fullRows: section.fullRows)
                        .id(Self.sectionRowID(section.id))
                } else {
                    splitResourceItems(section.items, fullRows: section.fullRows)
                }
            }
        }
    }

    /// The sidebar's rows or tiles for one section. Rows keep `List(selection:)`'s own highlight;
    /// tiles are inside a single list row, so the selection is drawn on the tile itself, with the
    /// ring every sidebar grid shares (`gridSelectionRing`).
    @available(iOS 16.0, *)
    @ViewBuilder
    private func splitResourceItems(_ items: [IslamDestination], fullRows: Bool = false, saved: SavedKind? = nil) -> some View {
        if settings.islamGridMode {
            // The iPhone's rows exactly (`resourceRows`, `resourceGrid`): whole rows of tiles, what is
            // left over closing them as a pair or a full row, Ask AI always a full row under everything
            // (Abu, 2026-09-23: "it should be the full row similar to how it is on iphone"). The sidebar
            // used to lay every tile three across, so a section of seven ended on one tile alone.
            // Three across, like the iPhone (Abu, 2026-10-24), with every title at one size: two across,
            // the 2026-10-12 answer to one title shrinking alone, made each tile oversized and the
            // sidebar twice as long to scroll (`SidebarResourceGrid`).
            SidebarResourceGrid(titles: IslamDestination.tileTitles) { columns in
                resourceGrid(resourceRows(items, columns: columns, fullRows: fullRows), columns: columns) { item in
                    resourceGridStar(item, on: GridTileMenu {
                        selectSplitResource(item)
                    } menu: {
                        favoriteToggleButton(item)
                    } label: {
                        resourceGridTile(item)
                            .gridSelectionRing(selectedResource == item)
                    })
                    .id(Self.rowID(item))
                    .picksSaved(saved, id: item.rawValue, name: item.displayTitle, isTile: true)
                } banner: { banner in
                    resourceGridStar(banner, on: GridTileMenu {
                        selectSplitResource(banner)
                    } menu: {
                        favoriteToggleButton(banner)
                    } label: {
                        resourceBanner(banner)
                            .gridSelectionRing(selectedResource == banner)
                    })
                    .id(Self.rowID(banner))
                    .picksSaved(saved, id: banner.rawValue, name: banner.displayTitle, isTile: true)
                }
            }
            // Same reasoning as the iPhone grid's inset: the section row carries ~16pt of its own.
            .padding(.vertical, 1)
        } else {
            ForEach(items, id: \.self) { item in
                splitResourceLink(item)
                    .picksSaved(saved, id: item.rawValue, name: item.displayTitle)
            }
        }
    }

    /// Selecting a sidebar resource, shared by the rows and the tiles: re-tapping the row that is
    /// already selected pops its section back to the root instead of doing nothing.
    @available(iOS 16.0, *)
    private func selectSplitResource(_ value: IslamDestination) {
        settings.hapticFeedback()
        endEditing()
        // A page a shared link opened belongs to the tab, not to the detail stack: left set, the stack
        // built for the resource chosen here pushed that page over it again, and again over the next one,
        // until Back was tapped (2026-12-26).
        if linkedPage != nil { linkedPage = nil }
        withAnimation(.easeInOut) {
            if selectedResource == value {
                islamDetailRefreshToken &+= 1
            } else {
                selectedResource = value
            }
        }
    }

    @available(iOS 16.0, *)
    private func splitResourceLink(_ value: IslamDestination) -> some View {
        Button {
            // Re-tapping the selected row must still LAND - see `selectSplitResource`.
            selectSplitResource(value)
        } label: {
            toolLabel(value.displayTitle, systemImage: value.systemImage, englishOnly: value.readsEnglishOnly)
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
        .tag(value)
        // The highlight is DRAWN by the row rather than left to `List(selection:)`. The Settings
        // sidebar (`SettingsView.splitResourceLink`) has the same fix and says why the native bed
        // was unreliable: a plain-styled Button never drives it, `themedListRowBackground()` paints
        // over it on Sepia/Gray/Custom, and `.listStyle(.plain)` draws none. The grid tiles
        // beside these rows already ringed (`gridSelectionRing`), which is why grid mode looked
        // right and list mode did not.
        .rowSelectionHighlight(selectedResource == value)
        .id(Self.rowID(value))
        .contextMenu { favoriteToggleButton(value) }
    }
    #endif

    private func resourceLink<Destination: View>(
        title: String,
        systemImage: String,
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        // The destination is wrapped so it is built only when the row is actually pushed. The plain
        // `NavigationLink(destination:)` initializer evaluates its destination immediately, which meant every
        // body pass of this list constructed all nine destination views - the watch's swipe-into-this-tab
        // hitch (iOS 16+ uses the lazy `navigationDestination(for:)` path instead and never hit this).
        NavigationLink(destination: LazyDestination(build: destination)) {
            toolLabel(title, systemImage: systemImage)
        }
    }

    private func toolLabel(_ title: String, systemImage: String, subtitle: String? = nil, englishOnly: Bool = false) -> some View {
        #if os(watchOS)
        // One line a row, so the whole list is two or three turns of the crown. At the body size and a
        // 29 pt chip, "Dhikr & Remembrances" and its neighbours took two lines and 62 pt each.
        let chipSize = WatchScreen.chipSize
        let chipSpacing = WatchScreen.chipGap
        #else
        let chipSize: CGFloat = 29
        let chipSpacing: CGFloat = 12
        #endif
        return HStack(spacing: chipSpacing) {
            AccentIconChip(systemImage: systemImage, size: chipSize)

            VStack(alignment: .leading, spacing: 1) {
                #if os(iOS)
                HStack(spacing: 6) {
                    Text(title)
                        .foregroundColor(.primary)
                    if englishOnly && EnglishOnly.isShown {
                        EnglishOnlyTag()
                    }
                }
                #else
                Text(title)
                    .font(.caption2)
                    .foregroundColor(.primary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                #endif

                // The caption column is an iPhone luxury - the 40mm screen has no room for it.
                #if os(iOS)
                if let subtitle {
                    // Two lines, at full size. It used to be one line shrunk to 80%, so the longer
                    // subtitles ("Divide an estate by the Quranic shares") rendered smaller than
                    // their neighbours AND still clipped - the rows read as ragged (Abu, 2026-09-19).
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                #endif
            }
        }
        .padding(.vertical, WatchMetric.pick(3, watch: 0))
    }
}

#if os(iOS)
/// The iPad and Mac sidebar's resource tiles: three across, like the iPhone (Abu, 2026-10-24: "for
/// Islamic resources on ipad/mac make it 3 per row instead of 2 like for mobile").
///
/// The sidebar is narrower than a phone, about 86 pt a tile, and at the caption size the longest line
/// of any tile ("Remembrances", 81 pt in SF Rounded) does not fit one. `minimumScaleFactor` then shrank
/// that ONE title below its neighbours, which is why the grid went to two across on 2026-10-12. Here
/// every title takes the same size instead: the largest at which the longest line of every tile fits a
/// third of the width actually there. If that would cut the caption by more than a quarter (the
/// largest text sizes), the grid goes two across instead, as the iPhone does at the accessibility sizes.
///
/// The width is the grid's own frame, which the List row sets. The titles only change the grid's
/// HEIGHT, so the measurement cannot feed itself (the GeometryReader loop that froze the letter page,
/// 2026-09-27, measured a view whose width it then set).
@available(iOS 16.0, *)
private struct SidebarResourceGrid<Content: View>: View {
    /// Every tile title the sidebar can show, lines split at "\n".
    let titles: [String]
    /// The tiles, given how many stand across.
    @ViewBuilder let content: (Int) -> Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// `.caption2` at the sidebar's own text size (it keeps the reader's size, `splitSidebarColumn`).
    @ScaledMetric(relativeTo: .caption2) private var captionSize: CGFloat = 11
    @State private var width: CGFloat = 0

    private typealias Metrics = SidebarResourceGridMetrics

    /// The text room in one tile, `columns` across.
    private func room(columns: Int) -> CGFloat {
        let column = (width - Metrics.spacing * CGFloat(columns - 1)) / CGFloat(columns)
        return column - Metrics.tilePadding * 2
    }

    /// The scale every title needs to fit `columns` across: 1 when they already fit.
    private func scale(columns: Int) -> CGFloat {
        guard width > 0 else { return 1 }
        let widest = Metrics.widestLine(of: titles, size: captionSize)
        guard widest > 0 else { return 1 }
        return min(1, room(columns: columns) / widest)
    }

    private var columns: Int {
        if dynamicTypeSize.isAccessibilitySize { return 2 }
        return scale(columns: 3) >= Metrics.smallestScale ? 3 : 2
    }

    var body: some View {
        let columns = columns
        content(columns)
            .environment(\.resourceTileTitleSize, captionSize * scale(columns: columns))
            .modifier(SidebarGridWidthReader { if abs($0 - width) > 0.5 { width = $0 } })
    }
}

/// The iPhone grid's titles at ONE size. With a `.minimumScaleFactor` on each, the one title too long
/// for its third of a row shrank below its neighbours: "Remembrances" beside a full-size "Tasbih
/// Counter" at the largest standard text size (Abu, 2026-12-10: "it's chopped"). As in
/// `SidebarResourceGrid`, every title takes the largest size at which the longest line of every tile
/// fits a tile `columns` across, the rows of two included, so a section reads at one size. Where they
/// all fit (the usual sizes) the caption style is left exactly as it was.
@available(iOS 16.0, *)
private struct PhoneResourceTitleSize: ViewModifier {
    /// Every tile title the grid can show, lines split at "\n".
    let titles: [String]
    let columns: Int

    /// `.caption2` at the reader's text size, the tile title's own style.
    @ScaledMetric(relativeTo: .caption2) private var captionSize: CGFloat = 11
    @State private var width: CGFloat = 0

    private typealias Metrics = SidebarResourceGridMetrics

    /// The shared size, or nil while every title fits at the caption size.
    private var sharedSize: CGFloat? {
        guard width > 0, columns > 0 else { return nil }
        let widest = Metrics.widestLine(of: titles, size: captionSize)
        guard widest > 0 else { return nil }
        let column = (width - Metrics.spacing * CGFloat(columns - 1)) / CGFloat(columns)
        let scale = (column - Metrics.tilePadding * 2) / widest
        return scale < 1 ? captionSize * max(scale, 0.5) : nil
    }

    func body(content: Content) -> some View {
        content
            .environment(\.resourceTileTitleSize, sharedSize)
            .modifier(SidebarGridWidthReader { if abs($0 - width) > 0.5 { width = $0 } })
    }
}

/// `SidebarResourceGrid`'s constants and its one measurement (a generic type cannot hold them).
private enum SidebarResourceGridMetrics {
    static let spacing: CGFloat = 8
    /// `resourceGridTile`'s horizontal padding, each side.
    static let tilePadding: CGFloat = 4
    /// The most the shared size may give up before two columns read better than three.
    static let smallestScale: CGFloat = 0.75

    /// The widest line of `titles` in the tile's face (`ResourceTileTitleFont.face`) at `size`, with a
    /// point to spare for the rounding of the glyph advances.
    static func widestLine(of titles: [String], size: CGFloat) -> CGFloat {
        let key = WidthKey(size: size, count: titles.count)
        if let cached = widthCache[key] { return cached }
        let font = ResourceTileTitleFont.face(size: size)
        let widest = titles
            .flatMap { $0.split(separator: "\n") }
            .map { (String($0) as NSString).size(withAttributes: [.font: font]).width }
            .max() ?? 0
        let out = widest > 0 ? widest + 1 : 0
        widthCache[key] = out
        return out
    }

    private struct WidthKey: Hashable {
        let size: CGFloat
        let count: Int
    }

    /// Measured once per text size; the titles are constants. Read and written on the main thread
    /// (view bodies) only.
    nonisolated(unsafe) private static var widthCache: [WidthKey: CGFloat] = [:]
}

/// Reports the grid's width, growths and shrinks alike: `onGeometryChange` where it exists (iOS 18),
/// a `GeometryReader` preference below it.
@available(iOS 16.0, *)
private struct SidebarGridWidthReader: ViewModifier {
    let onChange: (CGFloat) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onGeometryChange(for: CGFloat.self) { $0.size.width } action: { onChange($0) }
        } else {
            content
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(key: SidebarGridWidthKey.self, value: proxy.size.width)
                    }
                )
                .onPreferenceChange(SidebarGridWidthKey.self) { onChange($0) }
        }
    }
}

private struct SidebarGridWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// The size `SidebarResourceGrid` fits its titles to; nil (the iPhone grid) keeps the caption style.
private struct ResourceTileTitleSizeKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

private extension EnvironmentValues {
    var resourceTileTitleSize: CGFloat? {
        get { self[ResourceTileTitleSizeKey.self] }
        set { self[ResourceTileTitleSizeKey.self] = newValue }
    }
}

/// A resource tile's title font: the caption style, or the sidebar grid's one shared size. A modifier
/// so it reads the environment of the tile it is in, not of `IslamView`, which sits above the sidebar.
private struct ResourceTileTitleFont: ViewModifier {
    @Environment(\.resourceTileTitleSize) private var size

    /// The face the sidebar grid both measures and draws in: SF Rounded medium, the face every
    /// system font in the app resolves to. Built as a UIFont so the two can never disagree.
    static func face(size: CGFloat) -> UIFont {
        let plain = UIFont.systemFont(ofSize: size, weight: .medium)
        return plain.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: size) } ?? plain
    }

    func body(content: Content) -> some View {
        content.font(size.map { Font(Self.face(size: $0) as CTFont) } ?? .caption2.weight(.medium))
    }
}
#endif

/// The quote card sits between two first-accent sections (resources above, apps below), so it is the screen's
/// second-accent section - every tint in here reads from `accent2`.
///
/// Its motion is a single LIGHT SWEEP: when the card appears, a soft band of light crosses it once from the
/// leading edge to the trailing edge, and the badge's ring keeps a slow shimmer turning. Nothing scales,
/// nothing moves up or down, nothing pulses - the earlier scale/offset/opacity entrance replayed on every
/// scroll past the card and read as the whole card breathing.
struct ProphetQuote: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @Environment(\.appearance) private var appearance
    /// The sweep runs leading to trailing: right to left in Arabic, where `offset(x:)` mirrors by itself.
    /// Where it is: -1 parked just off the leading edge, 1 just past the trailing edge. A fraction
    /// of the card's own width, so the whole pass is spent crossing it (`lightSweep`).
    @State private var sweepProgress: CGFloat = -1
    @State private var rotateRing = false

    // "White", not the literal "red": the Arabic's ahmar is the classical word for the fair-skinned, and
    // every standard English rendering of this sermon says white (Abu, 2026-11-09).
    // "God\u{2011}consciousness": a non-breaking hyphen, so the word never splits as "God-" at the end of
    // one line and "consciousness)." alone on the next (Abu, 2026-11-27: the quote "looks chopped").
    private let quoteText = "“O people, your Lord is one and your father is one. There is no superiority of an Arab over a non-Arab, nor of a non-Arab over an Arab, nor of a white man over a black man, nor of a black man over a white man, except by taqwā (piety, righteousness, and God\u{2011}consciousness).”"
    // 23489 is the ar-Risalah edition's number, the numbering the app's Musnad Ahmad follows since it
    // carries the whole book (2026-11-10), so "ahmad 23489" in the Hadith tab opens this narration.
    private let attributionText1 = String(localized: "Farewell Pilgrimage\nMusnad Ahmad 23489 (Sahih, al-Albani)")
    private let attributionText2 = String(localized: "Mina, the middle day of Tashreeq\n12 Dhul-Hijjah 10 AH, March 632 CE")

    var body: some View {
        Section(header: SectionIconHeader(String(localized: "PROPHET MUHAMMAD ﷺ QUOTE"), icon: "quote.opening")) {
            ZStack {
                if appearance.liquidGlass {
                    quoteCardBackground
                }

                VStack(alignment: .center, spacing: WatchMetric.pick(12, watch: 5)) {
                    quoteBadge
                    quoteBody
                    ornamentDivider
                    attribution
                }
                .padding(.horizontal, WatchMetric.pick(18, watch: 10))
                .padding(.vertical, WatchMetric.pick(20, watch: 10))
                .conditionalGlassEffect(rectangle: true, useColor: 0.16)
                .overlay(lightSweep)
                .clipShape(RoundedRectangle(cornerRadius: WatchMetric.pick(24, watch: 18), style: .continuous))
            }
            .frame(maxWidth: .infinity, alignment: .center)
            // The card IS the row. On the row's own ground it was a card inside a card, its edges
            // 16 pt in from the row's on every side, which read as a cut-out (Abu, 2026-11-27: "looks
            // chopped"); the Adhan tab's banners sit in their rows the same way.
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .onAppear(perform: startMotion)
            .onDisappear {
                sweepProgress = -1
                rotateRing = false
            }
            // On the card, not the Section: a Section's context menu lifts its header with the card
            // (Quality Guide G12).
            #if os(iOS)
            .contextMenu {
                Button {
                    settings.hapticFeedback()
                    AppClipboard.copy("O people, your Lord is one and your father is one. There is no superiority of an Arab over a non-Arab, nor of a non-Arab over an Arab, nor of a white man over a black man, nor of a black man over a white man, except by taqwā (piety, righteousness, and God-consciousness).\n\n– Farewell Pilgrimage\nMusnad Aḥmad 23489 (Ṣaḥīḥ, al-Albānī)\n\nMinā, the middle day of Tashrīq\n12 Dhul-Ḥijjah 10 AH, March 632 CE")
                } label: {
                    Label("Copy Text", systemImage: "doc.on.doc")
                }
            }
            #endif
        }
    }

    /// One pass of light across the card - a narrow diagonal band, brighter at its centre, that never
    /// lingers: it enters from the leading edge and leaves past the trailing edge in about 1.4 s.
    ///
    /// The band is twice the card's height before it is tilted. Cut to the card's height, its square
    /// ends turned 18 degrees and stood inside the card as hard bright wedges at the bottom corners
    /// (Abu, 2026-11-27: "the animation for prophet quote itself is chopped"). Its travel is the
    /// card's width, not a fixed 600 pt either side, which spent most of the pass off the card and
    /// crossed it in a flash.
    private var lightSweep: some View {
        GeometryReader { geo in
            let band: CGFloat = 140
            // Past the edge by half the band and by the lean of a band as tall as the card.
            let travel = geo.size.width / 2 + band / 2 + geo.size.height / 2 * tan(18 * .pi / 180) + 8
            let x = sweepProgress * travel
            LinearGradient(
                colors: [
                    .clear,
                    settings.accentColor.accent2.opacity(0.10),
                    Color.white.opacity(0.22),
                    settings.accentColor.accent2.opacity(0.10),
                    .clear,
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: band, height: geo.size.height * 2)
            .rotationEffect(.degrees(18))
            .offset(x: x)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .blendMode(.plusLighter)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func startMotion() {
        // Purely decorative; in Low Power Mode a forever-animation is exactly the CPU the system is asking
        // apps not to spend, and the watch's paging TabView re-fires onAppear on every swipe (a restarted
        // forever-animation per swipe was the Quran → Islam swipe lag). The card renders identically, still.
        #if os(watchOS)
        return
        #else
        guard !AppPerformance.shouldReduceAnimations else { return }
        sweepProgress = -1
        withAnimation(.easeInOut(duration: 1.4).delay(0.35)) {
            sweepProgress = 1
        }
        withAnimation(.linear(duration: 8).repeatForever(autoreverses: false)) {
            rotateRing = true
        }
        #endif
    }

    private var quoteCardBackground: some View {
        RoundedRectangle(cornerRadius: 24, style: .continuous)
            .fill(
                LinearGradient(
                    gradient: Gradient(colors: [
                        settings.accentColor.accent2.opacity(0.18),
                        Color.secondary.opacity(0.08),
                        settings.accentColor.accent2.opacity(0.08)
                    ]),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(settings.accentColor.accent2.opacity(0.2), lineWidth: 1)
            )
            // No shadow: the card fills its row now, and a shadow past the row's edge is cut flat.
    }

    /// The shimmer ring round the emblem. On the watch the emblem is a seal over the words, not a
    /// screen of its own.
    private var ringSize: CGFloat { WatchMetric.pick(66, watch: 40) }

    private var quoteBadge: some View {
        ZStack {
            // A slowly rotating shimmer ring behind the badge: the card's one continuous motion.
            Circle()
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [
                            settings.accentColor.accent2.opacity(0.0),
                            settings.accentColor.accent2.opacity(0.55),
                            settings.accentColor.accent2.opacity(0.0)
                        ]),
                        center: .center
                    ),
                    lineWidth: 2.5
                )
                .frame(width: ringSize, height: ringSize)
                .rotationEffect(.degrees(rotateRing ? 360 : 0))

            Circle()
                .strokeBorder(settings.accentColor.accent2, lineWidth: 1)
                .frame(width: ringSize - 6, height: ringSize - 6)

            Text("ﷺ")
                .font(WatchMetric.pick(Font.largeTitle, watch: Font.title3))
                .fontWeight(.bold)
                .foregroundColor(settings.accentColor.accent2)
                .padding(WatchMetric.pick(16, watch: 6))
                .clipShape(Circle())
        }
        .conditionalGlassEffect(circle: true)
        // A steady, quiet glow - deliberately NOT animated.
        .shadow(color: settings.accentColor.accent2.opacity(0.28), radius: WatchMetric.pick(8, watch: 4))
        .padding(WatchMetric.pick(4, watch: 0))
    }

    private var quoteBody: some View {
        // Editorial typography for the one quotation in the app: serif italic on the primary color,
        // with opened-up leading - the accent stays on the badge, ring and ornament, so the words
        // themselves read as ink rather than tint.
        Text(quoteText)
            .font(.system(WatchMetric.pick(Font.TextStyle.subheadline, watch: Font.TextStyle.footnote), design: .serif))
            .italic()
            .lineSpacing(WatchMetric.pick(4, watch: 1))
            .multilineTextAlignment(.center)
            .foregroundColor(.primary)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.horizontal, WatchMetric.pick(6, watch: 0))
            // The hadith's English: its closing quote and parenthesis stay at the end of the line in Arabic.
            .leftToRightContent()
    }

    /// A thin rule fading in from both edges to a small diamond - the classical divider between a
    /// quotation and its attribution.
    private var ornamentDivider: some View {
        HStack(spacing: 10) {
            LinearGradient(
                colors: [settings.accentColor.accent2.opacity(0), settings.accentColor.accent2.opacity(0.45)],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(height: 1)

            Image(systemName: "diamond.fill")
                .font(.system(size: 6))
                .foregroundColor(settings.accentColor.accent2.opacity(0.7))

            LinearGradient(
                colors: [settings.accentColor.accent2.opacity(0.45), settings.accentColor.accent2.opacity(0)],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(height: 1)
        }
        .frame(maxWidth: 220)
        .padding(.top, 2)
    }

    private var attribution: some View {
        VStack(spacing: WatchMetric.pick(10, watch: 3)) {
            Text(attributionText1.localizedDigits)
                .foregroundColor(.primary)
                .font(WatchMetric.pick(Font.caption, watch: Font.footnote))

            Text(attributionText2.localizedDigits)
                .foregroundColor(.secondary)
                .font(WatchMetric.pick(Font.caption2, watch: Font.footnote))
        }
        .multilineTextAlignment(.center)
        .lineLimit(nil)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .center)
    }
}

/// One of the three apps, as the section and its sheet draw it: always in this order, Al-Islam in the middle.
private struct FamilyApp: Identifiable {
    /// The app's name, which is also its picture's ("<name> Tile").
    let id: String
    let title: String
    /// What it is for, in a word or two (under its icon in the section).
    let purpose: String
    let summary: String
    let storeLabel: String
    let color: Color
    let url: URL?

    var isThisApp: Bool { id == AppIdentifiers.appName }

    static var all: [FamilyApp] {
        [
            FamilyApp(id: "Al-Adhan", title: String(localized: "Al-Adhan"), purpose: String(localized: "Prayer Times"),
                      summary: String(localized: "Prayer times and the Qiblah"),
                      storeLabel: String(localized: "Al-Adhan on the App Store"),
                      color: Color(red: 0.98, green: 0.75, blue: 0.18),
                      url: URL(string: "https://apps.apple.com/us/app/al-adhan-prayer-times/id6475015493?platform=iphone")),
            FamilyApp(id: "Al-Islam", title: String(localized: "Al-Islam"), purpose: String(localized: "Everything"),
                      summary: String(localized: "Everything in one app"),
                      storeLabel: String(localized: "Al-Islam on the App Store"),
                      color: Color(red: 0.62, green: 0.76, blue: 0.24),
                      url: URL(string: "https://apps.apple.com/us/app/al-islam-islamic-pillars/id6449729655?platform=iphone")),
            FamilyApp(id: "Al-Quran", title: String(localized: "Al-Quran"), purpose: String(localized: "Quran"),
                      summary: String(localized: "Read and listen to the Quran"),
                      storeLabel: String(localized: "Al-Quran on the App Store"),
                      color: .green,
                      url: URL(string: "https://apps.apple.com/us/app/al-quran-beginner-quran/id6474894373?platform=iphone")),
        ]
    }

    /// The 300 px "<name> Tile" asset, not the 1024 px icon: a 100-point tile decoded from the full icon cost
    /// 4 MB apiece on every Islam and Settings tab switch (Phase 6 step 4).
    func icon(size: CGFloat? = nil, cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return Image("\(id) Tile")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
    }
}

/// The three apps, straight and side by side, each with what it is for. Until 2026-12-31 they stood tilted, names and
/// all, on a yellow into green card under a red button (Abu: "the learn more about the 3 apps both the sheet itself
/// and the section look so chopped let's make it pretty please").
struct AlIslamAppsSection: View {
    private let settings = Settings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    #if os(iOS)
    @State private var showLearnMoreSheet = false
    /// The icons come up one after the other. The watch's paging TabView re-fires onAppear on every swipe, so there
    /// they just stand, as they do under Reduce Motion (Performance Guide, Phase 6 step 8).
    @State private var arrived = AppPerformance.shouldReduceAnimations
    #else
    private let arrived = true
    #endif

    private static let inset: CGFloat = WatchMetric.pick(16, watch: 8)

    var body: some View {
        Section(header: SectionIconHeader(String(localized: "AL-ISLAMIC APPS"), icon: "apps.iphone")) {
            VStack(spacing: 16) {
                HStack(alignment: .top, spacing: WatchMetric.pick(16, watch: 8)) {
                    ForEach(Array(FamilyApp.all.enumerated()), id: \.element.id) { index, app in
                        FamilyAppTile(app: app)
                            .scaleEffect(arrived ? 1 : 0.8)
                            .opacity(arrived ? 1 : 0)
                            .animation(.spring(response: 0.45, dampingFraction: 0.72).delay(Double(index) * 0.07), value: arrived)
                    }
                }

                #if os(iOS)
                Button {
                    settings.hapticFeedback()
                    showLearnMoreSheet = true
                } label: {
                    Text("Learn More")
                }
                .buttonStyle(.cardButton)
                #endif
            }
            .frame(maxWidth: .infinity)
            // The list's own card and nothing drawn on it (Abu, 2026-12-02: "taking up everything rather than
            // being within a card").
            .listRowInsets(EdgeInsets(top: Self.inset, leading: Self.inset, bottom: Self.inset, trailing: Self.inset))
            #if DEBUG
            .onAppear { MemoryFootprint.logLater("app tiles") }
            #endif
            #if os(iOS)
            .onAppear {
                arrived = true
                #if DEBUG
                // `-openLearnMore` (pair it with `-islamScrollToApps`, which brings this card on
                // screen): opens the Learn More sheet for screenshot runs - taps aren't scriptable.
                if ProcessInfo.processInfo.arguments.contains("-openLearnMore") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { showLearnMoreSheet = true }
                }
                #endif
            }
            .sheet(isPresented: $showLearnMoreSheet) { FamilyAppsSheet() }
            #endif
        }
    }
}

private struct FamilyAppTile: View {
    private let settings = Settings.shared
    @Environment(\.openURL) private var openURL

    let app: FamilyApp

    var body: some View {
        #if os(iOS)
        // The hold menu every tile in the app has. It was a dialog of its own until 2026-12-29.
        GridTileMenu {
            settings.hapticFeedback()
            if let url = app.url { openURL(url) }
        } menu: {
            FamilyAppMenuItems(app: app)
        } label: {
            tile
        }
        .accessibilityLabel(Text(verbatim: app.storeLabel))
        #else
        tile
        #endif
    }

    private var tile: some View {
        VStack(spacing: WatchMetric.pick(3, watch: 4)) {
            app.icon(cornerRadius: WatchMetric.pick(22, watch: 11))
                .shadow(color: app.color.opacity(0.35), radius: WatchMetric.pick(10, watch: 2), x: 0, y: WatchMetric.pick(4, watch: 1))
                .frame(maxWidth: 110)
                .padding(.bottom, WatchMetric.pick(7, watch: 0))

            Text(app.title)
                .font(WatchMetric.pick(Font.subheadline, watch: .footnote).weight(.semibold))
                .foregroundColor(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)

            #if os(iOS)
            Text(app.purpose)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                // Larger than this, "Everything" is broken in two under its icon.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            #endif
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}

#if os(iOS)
/// What holding one of the apps offers, in the section and in the sheet.
private struct FamilyAppMenuItems: View {
    let app: FamilyApp

    var body: some View {
        if let url = app.url {
            Button {
                AppClipboard.copy(url.absoluteString)
            } label: {
                Label("Copy Link", systemImage: "doc.on.doc")
            }
        }
        if let icon = UIImage(named: app.id) {
            Button {
                AppClipboard.copy(icon)
            } label: {
                Label("Copy Icon", systemImage: "doc.on.doc")
            }
        }
    }
}

/// Learn More: what each of the three apps is for, and what is in it. It was the welcome's first page until
/// 2026-12-31, a greeting that said nothing about the other two.
private struct FamilyAppsSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let apps = FamilyApp.all
    /// Wide enough for a column's icon, and never so wide that the words lose their line.
    private static let column: CGFloat = 46

    /// A thing an app can have. What only one or two of them have stands first: that is what tells them apart.
    private struct Feature: Identifiable {
        let id: String
        let symbol: String
        let owners: Set<String>
    }

    private static var features: [Feature] {
        let prayer: Set = ["Al-Adhan", "Al-Islam"], quran: Set = ["Al-Islam", "Al-Quran"]
        let all = prayer.union(quran)
        return [
            Feature(id: String(localized: "Prayer Times"), symbol: "sun.max.fill", owners: prayer),
            Feature(id: String(localized: "Qiblah Compass"), symbol: "safari.fill", owners: prayer),
            Feature(id: String(localized: "Prayer Tracker"), symbol: "checkmark.square.fill", owners: prayer),
            Feature(id: String(localized: "Quran"), symbol: "book.fill", owners: quran),
            Feature(id: String(localized: "Tafsir"), symbol: "text.book.closed.fill", owners: quran),
            Feature(id: String(localized: "Reciters"), symbol: "waveform", owners: quran),
            Feature(id: String(localized: "Hadith"), symbol: "books.vertical.fill", owners: ["Al-Islam"]),
            Feature(id: String(localized: "iCloud Backup"), symbol: "icloud.fill", owners: ["Al-Islam"]),
            Feature(id: String(localized: "Duas & Dhikr"), symbol: "hands.sparkles.fill", owners: all),
            Feature(id: String(localized: "99 Names of Allah"), symbol: "sparkles", owners: all),
            Feature(id: String(localized: "Arabic Alphabet"), symbol: "character.book.closed.fill", owners: all),
            Feature(id: String(localized: "Articles"), symbol: "doc.text.fill", owners: all),
            Feature(id: String(localized: "Widgets"), symbol: "square.grid.2x2.fill", owners: all),
            Feature(id: String(localized: "Apple Watch"), symbol: "applewatch", owners: all),
        ]
    }

    var body: some View {
        SheetNavigationContainer {
            List {
                Section {
                    ForEach(apps) { row(for: $0) }
                }

                Section(header: Text("WHAT EACH ONE HAS")) {
                    comparison
                        .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 10))
                }

                Section(header: Text("ALL THREE ARE")) {
                    SettingsRowLabel(title: String(localized: "Private by design"), systemImage: "lock.shield.fill",
                                     subtitle: String(localized: "No accounts, no tracking, works offline."))
                    SettingsRowLabel(title: String(localized: "Free forever"), systemImage: "heart.fill",
                                     subtitle: String(localized: "No ads or fees. A sadaqah jariyah."))
                }
            }
            .applyConditionalListStyle()
            .navigationTitle("Al-Islamic Apps")
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
        }
        // A sheet to read opens at full height (Design Grammar 6).
        .smallMediumSheetPresentation(startLarge: true)
    }

    private func row(for app: FamilyApp) -> some View {
        Button {
            settings.hapticFeedback()
            if let url = app.url { openURL(url) }
        } label: {
            HStack(spacing: 14) {
                app.icon(size: 62, cornerRadius: 14)
                    .shadow(color: app.color.opacity(0.3), radius: 6, x: 0, y: 2)

                VStack(alignment: .leading, spacing: 3) {
                    if dynamicTypeSize.isAccessibilitySize {
                        name(of: app)
                        thisAppTag(app)
                    } else {
                        HStack(spacing: 8) {
                            name(of: app)
                            thisAppTag(app)
                        }
                    }
                    Text(app.summary)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                Image(systemName: "arrow.up.forward.app")
                    .font(.body.weight(.medium))
                    .foregroundColor(settings.accentColor.color)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu { FamilyAppMenuItems(app: app) }
        .accessibilityLabel(Text(verbatim: app.storeLabel))
        .accessibilityValue(Text(app.summary))
    }

    private func name(of app: FamilyApp) -> some View {
        Text(app.title)
            .font(.headline)
            .foregroundColor(.primary)
    }

    @ViewBuilder
    private func thisAppTag(_ app: FamilyApp) -> some View {
        if app.isThisApp {
            Text("This App")
                .font(.caption2.weight(.semibold))
                .foregroundColor(settings.accentColor.color)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(settings.accentColor.color.opacity(0.14)))
        }
    }

    /// A line a feature, a column an app, and the column of the app in the reader's hand lit from top to bottom.
    private var comparison: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                ForEach(apps) { app in
                    app.icon(size: 30, cornerRadius: 7)
                        .frame(width: Self.column)
                }
            }
            .padding(.vertical, 8)
            .accessibilityHidden(true)

            ForEach(Self.features) { feature in
                Divider()
                featureLine(feature)
            }
        }
        .background(alignment: .trailing) {
            HStack(spacing: 0) {
                ForEach(apps) { app in
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(settings.accentColor.color.opacity(app.isThisApp ? 0.12 : 0))
                        .frame(width: Self.column)
                }
            }
        }
    }

    @ViewBuilder
    private func featureLine(_ feature: Feature) -> some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 6) {
                    featureName(feature)
                    HStack(spacing: 0) {
                        Spacer(minLength: 0)
                        marks(feature)
                    }
                }
            } else {
                HStack(spacing: 0) {
                    featureName(feature)
                    Spacer(minLength: 8)
                    marks(feature)
                }
            }
        }
        .padding(.vertical, 9)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: feature.id))
        .accessibilityValue(Text(verbatim: apps.filter { feature.owners.contains($0.id) }.map(\.title).joined(separator: ", ")))
    }

    private func featureName(_ feature: Feature) -> some View {
        HStack(spacing: 10) {
            Image(systemName: feature.symbol)
                .font(.footnote)
                .foregroundColor(.secondary)
                .frame(width: 22)
            Text(verbatim: feature.id)
                .font(.subheadline)
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func marks(_ feature: Feature) -> some View {
        ForEach(apps) { app in
            Group {
                if feature.owners.contains(app.id) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(settings.accentColor.color)
                } else {
                    Image(systemName: "minus")
                        .foregroundColor(.secondary.opacity(0.5))
                }
            }
            .font(.body)
            .frame(width: Self.column)
        }
    }
}
#endif

#if os(iOS)
private extension View {
    /// A step of the Start Here path: no rule under it, and on iOS 26 no air above or below it, so the line
    /// through the steps runs on from one row to the next.
    @ViewBuilder
    func startHerePathRow() -> some View {
        if #available(iOS 26.0, *) {
            listRowInsets(.vertical, 0)
                .listRowSeparator(.hidden)
        } else {
            listRowSeparator(.hidden)
        }
    }
}
#endif

#Preview {
    AlIslamPreviewContainer(embedInNavigation: true) {
        IslamView()
    }
}
