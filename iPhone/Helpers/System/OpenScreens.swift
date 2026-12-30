import SwiftUI

// The app is full of cross-links: the Hijri Converter offers the Hijri Calendar, the Calendar offers
// the Converter, a Qiraah imam's page lists its two riwayat and each riwayah's page links back to the
// imam it narrates. Each link is right on its own, and together they make a corridor you can walk
// forever: Converter -> Calendar -> Converter -> Calendar (Abu, 2026-09-19: "I don't want an infinite
// chain anywhere in the app").
//
// The fix is NOT to delete the links. Abu was explicit: "well it does have it just disable it". A row
// that vanishes when you arrive by one route and appears by another is worse than a dead one, because
// the screen's shape stops being predictable. So the row stays exactly where it is, greyed and
// unfocusable, saying you are already there.
//
// How it works: every screen that can be cross-linked TO announces itself with
// `.openScreen(.hijriCalendar)`. The announcement accumulates down the environment, so a screen sees
// every screen between it and the navigation root. `OpenScreenLink` then renders a plain disabled row
// instead of a NavigationLink when its destination is already on the stack. One mechanism, and adding
// a screen to it is one case plus one modifier.
//
// It is deliberately about the CURRENT STACK, not about history: going Calendar -> Converter -> back
// -> Converter is not a chain, and popping must re-enable what it re-opens. The environment does that
// for free, since a popped view's value goes with it.

/// A screen that other screens link to, and that must not be re-entered from inside itself.
///
/// Only screens that are BOTH a link target and a link source belong here: a leaf nobody links out of
/// cannot start a corridor.
enum OpenScreen: String, Hashable, CaseIterable {
    // The Hijri trio, all three of which offer each other.
    case hijriCalendar
    case hijriConverter
    case hijriArticle

    /// The Fasting Tracker: it opens How to Fast, whose page opens it back.
    case fastingTracker

    // The qiraat guide: the imam lists its riwayat, and each riwayah names the imam it narrates.
    case qiraatArticle
    case qiraahMaster
    case riwayahNarrator
    case qiraatExplorer
    case qiraatIsnadIndex
    /// Qiraat Stats: its pictures open the Explorer and the narrators' pages, and the Explorer's foot
    /// offers it back.
    case qiraatNumbers
    /// Who Differs Most: its rows open lists of places, whose places open the Explorer, which offers it back.
    case qiraatFurthest
    /// The Bare Letters: its places open the Explorer, whose foot offers it back.
    case qiraatBareLetters
    /// The Madds of the Ten: its words open the Explorer, which lists an ayah's madds with a door back.
    case qiraatMadds
    /// The Rules of the Ten: its words open the Explorer, which lists an ayah's rules with a door back.
    case qiraatRules

    // The tajweed pages: the "What is Tajweed?" article, Tajweed Foundations, the Tajweed Course and
    // Tajweed Practice each offer the others, so any two of them make a corridor.
    case tajweedArticle
    case tajweedFoundations
    case tajweedCourse
    case tajweedPractice

    // The grammar's three, the same way. `arabicGrammar` below is one lesson of the course, by its id.
    case grammarFoundations
    case grammarCourse
    case grammarPractice

    // HadeethEnc: a topic lists its hadiths, and a hadith lists its topics - including, almost
    // always, the topic you arrived from.
    case hadeethEncCategory
    case hadeethEncHadith

    // Miracles of the Quran: a category lists its articles, and an article's prose can carry a link
    // back to a category.
    case miracleCategory

    // The alphabet's tajweed pages: a letter lists the families it belongs to, and a family lists its
    // letters. Both repeat with different data, so they are matched by id (`OpenScreenInstance`): the
    // letter or the family you came through is greyed, every other one is still a fair place to go.
    // The two indexes are plain screens, reachable from a letter page and leading back to letters.
    case arabicLetter
    case letterFamily
    case letterFamilies
    case soundAlikes
    /// A grammar course lesson (or Grammar Terms), by `ArabicGrammarTopic` id; old page ids still
    /// resolve through `ArabicGrammarTopic.named` ("basics" opens The Last Mark).
    case arabicGrammar
    /// A lesson of the tajweed course (by lesson id: "qalqalah", "mudood-chart"...). A lesson shows its
    /// letters as tiles and its letter families as rows, and a letter's or a family's page links back
    /// to the lesson that explains its rule.
    case tajweedLesson
    /// Any article of the Islam tab's catalog, by its catalog id (always used with `id:`): the
    /// `door` rows at the foot of one article open another, and eighteen pairs point at each other.
    case islamArticle
    /// A resource of the Islam tab, keyed by its raw value there: the Zakah Calculator leads to the article on
    /// zakah, and the article leads to the calculator.
    case islamResource
    case miraclesLibrary
    case propheciesLibrary
    case prophetMiraclesLibrary
    /// The Sunnahs of the Prophet index (2026-10-26): the Sunnah pillar article doors into it.
    case sunnahLibrary
    /// Proving Islam's index: its chapters door into the pillar articles, and those articles door
    /// back into the index.
    case provingIslamLibrary
    /// One of the six reading libraries of 2026-11-24 (`IslamLibraryView`), by its home's raw value
    /// (always used with `id:`): their chapters door into each other and into Pillars & Beliefs pages
    /// that the libraries list too.
    case articleLibrary
    /// A tab's tutorial, by tab (TabTutorials.swift): a card's "Show me" opens that tab's settings page,
    /// whose Tips & Tricks section starts with the door back into the same tutorial.
    case tabTutorial
    /// Quran Words (Arabic Alphabet): its article and the tajweed rule counts door into it, and it
    /// doors back into both.
    case quranWords
    /// How often each tajweed rule comes (Tajweed Foundations), the pair of Quran Words.
    case tajweedRuleFrequency
    /// One page of the Arabic Alphabet's Special Rules, by its rule (`SpecialRule.rawValue`): Sakt and
    /// Saad or Seen point at each other (the one small seen does both jobs), as do Tas-heel and the
    /// Hamzatul WaSl exceptions.
    case specialRule
    /// A narrator of the hadith chains, by his number: his page draws whom he narrated from and whom he
    /// passed it on to, and each of them has a page that draws him back (always used with `id:`).
    case hadithNarrator
    /// A subject's page (`AskAIThemePage`), by its theme's id: each lists the subjects beside it, and
    /// those list it back (always used with `id:`).
    case theme
    /// The tabs' Stats pages (`StatsHost`), whose title menu opens any of the others, and whose View All
    /// opens Your Progress, which offers Your Stats. Qiraat Stats is `qiraatNumbers` above.
    case adhanStats
    case quranStats
    case hadithStats
    case islamStats
    case yourStats

    /// What a disabled row says in place of its caption, when the row itself does not supply one.
    var alreadyHereCaption: String {
        switch self {
        case .hijriCalendar:    return String(localized: "You are in the Hijri Calendar")
        case .hijriConverter:   return String(localized: "You are in the Hijri Converter")
        case .hijriArticle:     return String(localized: "You are reading this article")
        case .fastingTracker:   return String(localized: "You came from the Fasting Tracker")
        case .qiraatArticle:    return String(localized: "You are reading this article")
        case .qiraahMaster:     return String(localized: "You are on this reading's page")
        case .riwayahNarrator:  return String(localized: "You are on this riwayah's page")
        case .qiraatExplorer:   return String(localized: "You are in the Qiraat Explorer")
        case .qiraatIsnadIndex: return String(localized: "You are in the chains index")
        case .qiraatNumbers:    return String(localized: "You are in Qiraat Stats")
        case .qiraatFurthest:   return String(localized: "You are in Who Differs Most")
        case .qiraatBareLetters: return String(localized: "You are in The Bare Letters")
        case .qiraatMadds:      return String(localized: "You are in The Madds of the Ten")
        case .qiraatRules:      return String(localized: "You are in The Rules of the Ten")
        case .tajweedArticle:      return String(localized: "You are reading this article")
        case .tajweedFoundations:  return String(localized: "You are in Tajweed Foundations")
        case .tajweedCourse:       return String(localized: "You are in the Tajweed Course")
        case .tajweedPractice:     return String(localized: "You are in Tajweed Practice")
        case .grammarFoundations:  return String(localized: "You are in Grammar Foundations")
        case .grammarCourse:       return String(localized: "You are in the Grammar Course")
        case .grammarPractice:     return String(localized: "You are in Grammar Practice")
        case .hadeethEncCategory:  return String(localized: "You are in this topic")
        case .hadeethEncHadith:    return String(localized: "You are reading this hadith")
        case .miracleCategory:     return String(localized: "You are in this category")
        case .arabicLetter:        return String(localized: "You are on this letter's page")
        case .letterFamily:        return String(localized: "You are on this family's page")
        case .letterFamilies:      return String(localized: "You are in Letter Families")
        case .soundAlikes:         return String(localized: "You are in Sound-Alike Letters")
        case .arabicGrammar:       return String(localized: "You came here from this page")
        case .tajweedLesson:       return String(localized: "You came here from this lesson")
        case .islamArticle:           return String(localized: "You came here from this article")
        case .islamResource:          return String(localized: "You came here from this page")
        case .miraclesLibrary:        return String(localized: "You came here from Miracles of the Quran")
        case .propheciesLibrary:      return String(localized: "You came here from Prophecies of the Prophet")
        case .prophetMiraclesLibrary: return String(localized: "You came here from Miracles of the Prophets")
        case .sunnahLibrary:          return String(localized: "You came here from Sunnahs of the Prophet")
        case .provingIslamLibrary:    return String(localized: "You came here from Proving Islam")
        case .articleLibrary:         return String(localized: "You came here from this library")
        case .tabTutorial:            return String(localized: "You came here from this tutorial")
        case .quranWords:             return String(localized: "You came here from Quran Words")
        case .tajweedRuleFrequency:   return String(localized: "You came here from the rule counts")
        case .specialRule:            return String(localized: "You came here from this page")
        case .hadithNarrator:         return String(localized: "You came here from this narrator")
        case .theme:                  return String(localized: "You came here from this page")
        case .adhanStats, .quranStats, .hadithStats, .islamStats, .yourStats:
            return String(localized: "You came here from this page")
        }
    }
}

private struct OpenScreensKey: EnvironmentKey {
    static let defaultValue: Set<OpenScreen> = []
}

extension EnvironmentValues {
    /// Every cross-linkable screen between here and the navigation root, innermost included.
    var openScreens: Set<OpenScreen> {
        get { self[OpenScreensKey.self] }
        set { self[OpenScreensKey.self] = newValue }
    }
}

/// One open screen plus WHICH one it is showing, for screens that repeat with different data.
///
/// A HadeethEnc topic lists its hadiths and each hadith lists its topics, which is a corridor - but
/// only back to the SAME topic. Another topic on that hadith is a perfectly good place to go, and
/// disabling it because "a topic is open" would gut the feature. So these carry an id and a row is
/// disabled only when its id matches one already on the stack.
struct OpenScreenInstance: Hashable {
    let screen: OpenScreen
    let id: String
}

private struct OpenScreenInstancesKey: EnvironmentKey {
    static let defaultValue: Set<OpenScreenInstance> = []
}

extension EnvironmentValues {
    var openScreenInstances: Set<OpenScreenInstance> {
        get { self[OpenScreenInstancesKey.self] }
        set { self[OpenScreenInstancesKey.self] = newValue }
    }
}

extension View {
    /// Declares that this view IS the given screen, for everything inside it.
    ///
    /// `transformEnvironment`, not a plain `.environment`: the set must ACCUMULATE, so a riwayah page
    /// pushed from an imam's page still sees the imam. Writing the value outright would erase it and
    /// the second lap of the corridor would look like the first.
    func openScreen(_ screen: OpenScreen) -> some View {
        transformEnvironment(\.openScreens) { $0.insert(screen) }
    }

    /// Declares that this view is the given screen SHOWING a particular thing. Use on a screen that
    /// repeats with different data, and link to it with `OpenScreenLink(screen:id:)`.
    func openScreen(_ screen: OpenScreen, id: String) -> some View {
        transformEnvironment(\.openScreenInstances) { $0.insert(OpenScreenInstance(screen: screen, id: id)) }
    }

    /// Declares this view a navigation ROOT: the stack starts empty here.
    ///
    /// A sheet, or a tab, is a fresh stack even though its SwiftUI environment descends from whatever
    /// presented it. Without this, opening the Converter in a sheet from inside the Calendar would
    /// find the Calendar "open" and disable a link that leads somewhere perfectly reachable.
    func openScreenRoot() -> some View {
        environment(\.openScreens, []).environment(\.openScreenInstances, [])
    }
}

#if os(iOS)
/// A cross-link row: a `NavigationLink` when the destination is elsewhere, and the same row greyed out
/// and inert when you are already inside it.
///
/// The disabled form keeps the row's exact layout - only the chevron goes, since a chevron that leads
/// nowhere is a lie - and swaps the caption for "You are already here", so the screen answers the
/// question the row was going to raise.
struct OpenScreenLink<Destination: View, Label: View>: View {
    @Environment(\.openScreens) private var openScreens
    @Environment(\.openScreenInstances) private var openScreenInstances
    @Environment(\.appearance) private var appearance

    /// The screen this row leads to. The row disables itself when this is already on the stack.
    let screen: OpenScreen
    /// WHICH instance of that screen this row leads to, for screens that repeat with different data.
    /// Given, the row disables only when that exact one is open; omitted, any instance disables it.
    var id: String? = nil
    /// Overrides `screen.alreadyHereCaption` where a row can say something more exact (the imam's
    /// name rather than "this reading").
    var alreadyHereCaption: String? = nil
    /// Drops the caption entirely, leaving just the greyed label. For places with no room for a line
    /// of explanation: a toolbar glyph, a chip.
    var captionless: Bool = false
    @ViewBuilder let destination: () -> Destination
    @ViewBuilder let label: () -> Label

    private var isHere: Bool {
        if let id { return openScreenInstances.contains(OpenScreenInstance(screen: screen, id: id)) }
        return openScreens.contains(screen)
    }

    var body: some View {
        // One view by its type: this is a List row nearly everywhere it is used (see `OneRow`).
        OneRow {
            if isHere {
                VStack(alignment: .leading, spacing: 4) {
                    label()

                    if !captionless {
                        Text(alreadyHereCaption ?? screen.alreadyHereCaption)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                }
                // Greyed, unfocusable, and announced as unavailable rather than silently inert.
                .foregroundStyle(.secondary)
                .opacity(0.55)
                .allowsHitTesting(false)
                .accessibilityElement(children: .combine)
                .accessibilityHint(alreadyHereCaption ?? screen.alreadyHereCaption)
            } else {
                NavigationLink(destination: LazyDestination(build: destination).carryingOpenScreens(openScreens, openScreenInstances)) {
                    label()
                }
            }
        }
    }
}

/// A plain push that hands the open screens on, for a door to a screen with no `OpenScreen` case of its
/// own (a list of pages) that leads on to screens that have one.
struct OpenScreensCarryingLink<Destination: View, Label: View>: View {
    @Environment(\.openScreens) private var openScreens
    @Environment(\.openScreenInstances) private var openScreenInstances

    @ViewBuilder let destination: () -> Destination
    @ViewBuilder let label: () -> Label

    var body: some View {
        NavigationLink(destination: LazyDestination(build: destination).carryingOpenScreens(openScreens, openScreenInstances)) {
            label()
        }
    }
}

extension View {
    /// The open screens handed to a pushed screen BY HAND. A screen pushed onto a navigation stack takes
    /// its environment from the stack, not from the link that pushed it, so the set never reached the
    /// next screen and every corridor stayed walkable (found 2026-11-30 on iOS 27: Warsh's page, then
    /// Nafi's, showed Warsh's row live; the Qiraat Explorer's doors back to itself were live too).
    func carryingOpenScreens(_ screens: Set<OpenScreen>, _ instances: Set<OpenScreenInstance>) -> some View {
        environment(\.openScreens, screens).environment(\.openScreenInstances, instances)
    }
}
#endif
