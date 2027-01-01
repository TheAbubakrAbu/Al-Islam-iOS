#if os(iOS)
import SwiftUI

// Tips & Tricks (Abu, 2026-09-20: "for each settings page like for Quran Hadith adhan add a section that
// shows like tips and tricks especially those that are hard to discover and just list them all and
// maybe have a tutorial with them", and "make each obscure cool unique setting easy to find and front
// and center").
//
// The app had grown a great many gestures and settings that nothing on screen announces: holding the
// reader's title, tapping a word twice, dragging the sun, the number badges that are really buttons.
// This file is where they are written down, once, and four surfaces read from it:
//
//   - `TipsSection`, the first row of every settings page, opens that page's list (`TipsView`);
//   - `TipsTourView`, the tutorial: the same tips one card at a time, for the ones marked `tour`;
//   - `SettingsSpotlightSection`, on the Settings tab itself: the tips that are SETTINGS rather than
//     gestures (`spotlight`), as cards that open the setting they describe;
//   - each tab's Need a Hand? sheet (HelpDoors.swift, 2026-12-01): its Unique Features and Beginner
//     Features sections are hand-picked tips of that tab, by id (`HelpDoorFeatures`).
//
// EVERY TIP HERE WAS CHECKED AGAINST THE CODE THAT IMPLEMENTS IT (three catalogues with file and line,
// 2026-09-20; re-audited line by line on 2026-10-19, when Test Mode, the Revision plan, the Control
// Center controls, the menu shortcuts, History and the locators got their tips). A tip that describes
// something the app does not do is worse than no tip, so: when a feature's labels or gestures change,
// change its tip in the same commit, and never add one from memory. Things the app does NOT have, which
// a tip must therefore never promise: a sleep timer, a hadith page mode, a
// narrator search, favorites or counters on individual duas, Hadith or Islam widgets and Siri
// shortcuts, and an .ics export of prayer times.
//
// No em dashes and no spaced hyphens in any of this text (house rule); quoted labels are the app's own.
//
// The companion apps (Al-Adhan, Al-Quran) compile this file too (HAS_TIPS in both sync manifests,
// 2026-10-11), each with only its own domains. An area whose tab an app does not have is compiled out
// with its flag (HAS_ADHAN, HAS_QURAN, HAS_HADITH), and the hub lists the areas that are left
// (`TipArea.offered`). A tip in an area every app has (Islam, the app) that names another domain
// either words itself by the same flags or hides (`shipsQuran`, `shipsPrayerTimes`): write new tips
// the same way, since a tip about a tab the reader does not have is exactly the wrong tip.

// MARK: - Model

/// The settings page a tip belongs to, which is also the list it appears in.
enum TipArea: String, CaseIterable, Identifiable {
    case adhan, notifications, quran, hadith, islam, app

    var id: String { rawValue }

    var title: String { String(localized: titleValue) }

    /// `title` in English in every interface language, for Ask AI's provenance line.
    var englishTitle: String { InterfaceText.english(titleValue) }

    private var titleValue: String.LocalizationValue {
        switch self {
        case .adhan: return "Prayer Times"
        case .notifications: return "Notifications"
        case .quran: return "Quran"
        case .hadith: return "Hadith"
        case .islam: return "Islam"
        case .app: return "The App"
        }
    }

    /// The list's and the tour's navigation titles ("The App Tips" is not English).
    var listTitle: String {
        switch self {
        case .adhan: return String(localized: "Prayer Times Tips")
        case .notifications: return String(localized: "Notification Tips")
        case .quran: return String(localized: "Quran Tips")
        case .hadith: return String(localized: "Hadith Tips")
        case .islam: return String(localized: "Islam Tips")
        case .app: return String(localized: "App Tips")
        }
    }

    var tourTitle: String {
        switch self {
        case .adhan: return String(localized: "Prayer Times Tour")
        case .notifications: return String(localized: "Notifications Tour")
        case .quran: return String(localized: "Quran Tour")
        case .hadith: return String(localized: "Hadith Tour")
        case .islam: return String(localized: "Islam Tour")
        case .app: return String(localized: "App Tour")
        }
    }

    var systemImage: String {
        switch self {
        case .adhan: return "safari.fill"
        case .notifications: return "bell.badge.fill"
        case .quran: return "character.book.closed.ar"
        case .hadith: return "text.book.closed.fill"
        case .islam: return "moon.stars.fill"
        case .app: return "gearshape.fill"
        }
    }

    /// The Settings hub's colour for the same area, so a tip's chip says where it lives at a glance.
    var tint: Color {
        switch self {
        case .adhan: return SettingsTint.prayer
        case .notifications: return SettingsTint.notifications
        case .quran: return SettingsTint.quran
        case .hadith: return SettingsTint.hadith
        case .islam: return SettingsTint.islam
        case .app: return SettingsTint.appearance
        }
    }

    /// The areas this app has tips for, in the hub's order. In Al-Adhan and Al-Quran a domain they do
    /// not ship compiles its areas out of `TipCatalog`, so the hub and its search entries list these.
    static let offered: [TipArea] = allCases.filter { area in TipCatalog.all.contains { $0.area == area } }
}

/// The two settings lists every settings page opens beside its Tips & Tricks (Abu, 2026-10-26: "add for
/// each settings page unique features where it's just a settings list of all of them and another one
/// called beginner features"). Each is a plain list of settings rows, never cards: a row is a tip with
/// a `destination`, and opens that setting's own screen (`FeatureListView`).
enum FeatureList: String, CaseIterable, Identifiable {
    /// What only this app has: the Settings tab's ONLY IN AL-ISLAM cards, as rows (`TipCatalog.spotlight`),
    /// so the two never drift apart.
    case unique
    /// What helps a new Muslim or an Arabic learner (`AppTip.beginner`).
    case beginner

    var id: String { rawValue }

    var title: String {
        switch self {
        case .unique: return String(localized: "Unique Features")
        case .beginner: return String(localized: "Beginner Features")
        }
    }

    var systemImage: String {
        switch self {
        case .unique: return "checkmark.seal.fill"
        case .beginner: return "leaf.fill"
        }
    }

    var tips: [AppTip] {
        switch self {
        case .unique: return TipCatalog.spotlight
        case .beginner: return TipCatalog.beginner
        }
    }

    /// The door row's caption on a settings page: how many, and for whom.
    var caption: String {
        let count = tips.count
        switch self {
        case .unique: return String(localized: "\(count) settings only \(AppIdentifiers.displayName) has")
        case .beginner: return String(localized: "\(count) settings for new Muslims and Arabic learners")
        }
    }
}

struct AppTip: Identifiable {
    let id: String
    let area: TipArea
    /// The list's section header ("THE SKY", "SEARCH").
    let group: String
    let systemImage: String
    let title: String
    let detail: String
    /// Where it is done, in the app's own words: "Adhan tab", "Quran reader, page mode".
    let place: String
    /// The setting the tip is about, when it is about one: the row then opens it.
    var destination: SettingsSearchEntry.Destination? = nil
    /// The setting is one its screen shows only with Advanced Settings on: the row says so, and
    /// opening it turns the switch on (`revealsAdvancedSettings`).
    var advanced = false
    /// One of the cards of the area's tour.
    var tour = false
    /// A setting worth a card on the Settings tab itself: the card's own short title and pitch (the
    /// tip's full title and detail are written for a list row, and truncate on a 168 pt card).
    var card: (title: String, pitch: String)? = nil
    var spotlight: Bool { card != nil }
    /// A setting made for a new Muslim or an Arabic learner: one row of the Beginner Features list
    /// (`FeatureList.beginner`, 2026-10-26). Only a tip with a `destination` belongs there, since that
    /// list is a settings list and every row opens its setting.
    var beginner = false
    /// One short line for a tile, for a tip with no card to take its pitch from.
    var short: String? = nil
    /// The feature drawn, where it has a picture (FeaturePictures.swift).
    var art: FeatureArt? { FeatureArt.byTip[id] }
    /// Its words on a tile (`FeatureTile`).
    var tile: (title: String, text: String) { (card?.title ?? title, card?.pitch ?? short ?? parts.lead) }
    /// False where the device cannot do it (Apple Intelligence, an OS version), so nobody is told
    /// about a control they do not have.
    var isAvailable: () -> Bool = { true }
    /// The group, title, detail and place in English in every interface language (`InterfaceText`):
    /// what Ask AI matches a question against and hands the model. The fields above are the screens'.
    let english: (group: String, title: String, detail: String, place: String)

    /// Each text is written as the literal `String(localized:)` would take (`InterfaceText("...")`), so
    /// its catalog key is unchanged, and resolved for the screens and in English.
    init(id: String, area: TipArea, group: InterfaceText, systemImage: String, title: InterfaceText,
         detail: InterfaceText, place: InterfaceText, destination: SettingsSearchEntry.Destination? = nil,
         advanced: Bool = false, tour: Bool = false, card: (title: InterfaceText, pitch: InterfaceText)? = nil,
         beginner: Bool = false, short: InterfaceText? = nil, isAvailable: @escaping () -> Bool = { true }) {
        self.id = id
        self.area = area
        self.group = group.display
        self.systemImage = systemImage
        self.title = title.display
        // A watch pairs with an iPhone only, so a line about one keeps the iPhone's name.
        self.detail = detail.english.contains("Apple Watch") ? detail.display : detail.display.namingThisDevice
        self.place = place.display.namingThisDevice
        self.destination = destination
        self.advanced = advanced
        self.tour = tour
        self.card = card.map { (title: $0.title.display, pitch: $0.pitch.display) }
        self.beginner = beginner
        self.short = short?.display
        self.isAvailable = isAvailable
        english = (group: group.english, title: title.english, detail: detail.english, place: place.english)
    }

    /// The first sentence, which says what the tip is, and the rest, which says how (2026-12-30: two hundred
    /// tips stood in full, 73 of them over forty words). Split where the reader's own language ends its
    /// sentence, so no text had to be written twice.
    var parts: (lead: String, rest: String) { Self.parts(of: detail) }

    static func parts(of text: String) -> (lead: String, rest: String) {
        var end = text.endIndex
        text.enumerateSubstrings(in: text.startIndex..., options: [.bySentences, .substringNotRequired]) { _, range, _, stop in
            end = range.upperBound
            // A question does not end it: a tip never opens with one of its own, so it is one the app asks,
            // quoted in the middle of a sentence, or a name ("Need a Hand? is among the buttons...").
            let last = text[..<end].last { !$0.isWhitespace } ?? "."
            stop = !"\u{201D}\u{201C}\u{00BB}\u{2019}\"?\u{061F}".contains(last)
        }
        return (text[..<end].trimmingCharacters(in: .whitespacesAndNewlines),
                text[end...].trimmingCharacters(in: .whitespacesAndNewlines))
    }

    fileprivate var searchBlob: String { Self.searchBlobs[id] ?? "\(title) \(detail) \(place) \(group)".foldedForLatinSearch }

    /// Every tip's words folded once, on the first search (2026-12-26): each letter typed folded every tip's
    /// whole text again, once for each word of the query.
    private static let searchBlobs: [String: String] = Dictionary(TipCatalog.all.map {
        ($0.id, "\($0.title) \($0.detail) \($0.place) \($0.group)".foldedForLatinSearch)
    }, uniquingKeysWith: { first, _ in first })
}

// MARK: - The catalogue

enum TipCatalog {
    static func tips(in area: TipArea) -> [AppTip] {
        all.filter { $0.area == area && $0.isAvailable() }
    }

    /// The area's tips grouped under their headers, in the order written below.
    static func groups(in area: TipArea, matching query: String = "") -> [(title: String, tips: [AppTip])] {
        let terms = LatinSpelling.terms(of: query)
        var order: [String] = []
        var byGroup: [String: [AppTip]] = [:]
        for tip in tips(in: area) where terms.allSatisfy({ tip.searchBlob.containsAny(of: $0) }) {
            if byGroup[tip.group] == nil { order.append(tip.group) }
            byGroup[tip.group, default: []].append(tip)
        }
        guard !terms.isEmpty else { return order.map { ($0, byGroup[$0] ?? []) } }
        // Searching: within a group, the tip titled for the query leads the ones that mention it.
        return order.map { group in (group, SearchRank.sorted(byGroup[group] ?? [], by: query) { [$0.title] }) }
    }

    /// Every area's matching tips, grouped BY AREA, for the hub's own search bar. The hub lists the
    /// six areas as doors; searching it looks inside all six at once, so a half-remembered tip is
    /// found without first guessing which settings page owns it. Empty query = no sections, and the
    /// hub shows its ordinary six rows instead.
    static func areaMatches(matching query: String) -> [(area: TipArea, tips: [AppTip])] {
        let terms = LatinSpelling.terms(of: query)
        guard !terms.isEmpty else { return [] }
        return TipArea.allCases.compactMap { area in
            let hits = tips(in: area).filter { tip in terms.allSatisfy { tip.searchBlob.containsAny(of: $0) } }
            guard !hits.isEmpty else { return nil }
            // Same rule as a single area's list: the tip TITLED for the query leads the ones that
            // only mention it.
            return (area, SearchRank.sorted(hits, by: query) { [$0.title] })
        }
    }

    /// Three words worth trying when the hub's search finds nothing, each from an area this app has
    /// ("adhan" finds nothing in Al-Quran).
    static var searchHint: String {
        #if HAS_ADHAN && HAS_QURAN
        return String(localized: "\"adhan\", \"tajweed\" or \"widget\"")
        #elseif HAS_ADHAN
        return String(localized: "\"adhan\", \"qiblah\" or \"widget\"")
        #elseif HAS_QURAN
        return String(localized: "\"tajweed\", \"reciter\" or \"widget\"")
        #else
        return String(localized: "\"tasbih\", \"dua\" or \"zakah\"")
        #endif
    }

    static func tour(in area: TipArea) -> [AppTip] {
        tips(in: area).filter(\.tour)
    }

    /// The Beginner Features rows (`FeatureList.beginner`): every tip marked `beginner` that opens a
    /// setting, in the catalogue's order, so the list reads area by area as the hub does.
    static var beginner: [AppTip] {
        all.filter { $0.beginner && $0.destination != nil && $0.isAvailable() }
    }

    /// A feature list's tips grouped by area, in area order, for its sections.
    static func areaGroups(_ tips: [AppTip]) -> [(area: TipArea, tips: [AppTip])] {
        TipArea.allCases.compactMap { area in
            let hits = tips.filter { $0.area == area }
            return hits.isEmpty ? nil : (area, hits)
        }
    }

    /// The Settings tab's cards, in the order they are worth meeting: the mode nobody else has first.
    private static let spotlightOrder = [
        "notif.nagging", "adhan.travel", "quran.wordtap", "quran.testmode", "adhan.menses", "quran.tajweedcolors",
        "quran.themes", "notif.sunnah", "quran.compare", "adhan.names", "adhan.skycolors",
        "islam.fajr", "app.themes",
    ]

    static var spotlight: [AppTip] {
        let cards = Dictionary(uniqueKeysWithValues: all.filter { $0.spotlight && $0.isAvailable() }.map { ($0.id, $0) })
        return spotlightOrder.compactMap { cards[$0] }
    }

    /// The app's name in a tip: الإسلام on an Arabic screen, Al-Islam to Ask AI.
    private static let app = InterfaceText(display: AppIdentifiers.displayName, english: AppIdentifiers.appName)
    /// The app's name inside a phrase said to Siri. Siri has no Urdu, Indonesian or Bangla: those screens quote the
    /// phrases in English, the language Siri runs in there, so the name is the one Siri hears, Al-Islam.
    private static let siriApp = InterfaceText(display: AppLanguage.siriSpeaksInterfaceLanguage ? AppIdentifiers.displayName : AppIdentifiers.appName,
                                               english: AppIdentifiers.appName)
    private static var hasAppleIntelligence: Bool { OnDeviceAsk.isAvailable }
    private static var hasLiquidGlass: Bool {
        if #available(iOS 26.0, *) { return true }
        return false
    }
    private static var hasSiriShortcuts: Bool {
        if #available(iOS 16.0, *) { return true }
        return false
    }
    /// The Chosen Ayah widget is configured through App Intents, which widgets gained in iOS 17.
    private static var hasChosenAyahWidget: Bool {
        if #available(iOS 17.0, *) { return true }
        return false
    }
    private static var hasLiveActivities: Bool {
        if #available(iOS 16.2, *) { return true }
        return false
    }
    /// Control Center controls (Widget/ControlWidgets.swift) arrived with iOS 18.
    private static var hasControls: Bool {
        if #available(iOS 18.0, *) { return true }
        return false
    }
    /// The double tap and hold on a menu button (`ShortcutMenu`) need iOS 17.4.
    private static var hasMenuShortcuts: Bool {
        if #available(iOS 17.4, *) { return true }
        return false
    }

    /// The Quran domain (the readers, the reciters, the tajweed lessons): Al-Adhan has none of it.
    private static var shipsQuran: Bool {
        #if HAS_QURAN
        return true
        #else
        return false
        #endif
    }
    /// The prayer times and their calculation: Al-Quran has neither.
    private static var shipsPrayerTimes: Bool {
        #if HAS_ADHAN
        return true
        #else
        return false
        #endif
    }

    static let all: [AppTip] = adhan + adhanWeather + notifications + quran + hadith + islam + general

    /// Builds `all` off the main thread, at launch. The catalogue is about 170 tips, each four to six
    /// strings looked up twice (the interface's language and English, `InterfaceText`), and until
    /// 2026-11-29 the first thing to read it was the Settings tab's card strip, in its body: half of
    /// the main thread's time on that tab's first build was this list (455 of 936 busy samples in a
    /// Debug run; Performance Guide section 22). Nothing here reads a store or the screen, only string
    /// tables, so any thread may build it; a reader that arrives while it is being built waits for
    /// the one build instead of starting a second (a `static let` is made once).
    static func prewarm() {
        DispatchQueue.global(qos: AppPerformance.isLowPowerMode ? .utility : .userInitiated).async {
            #if DEBUG
            let start = Date()
            #endif
            _ = all
            #if DEBUG
            // "-launchTiming": what the build cost, on the thread it now costs it on.
            LaunchClock.mark("tips catalogue: \(all.count) tips built off main in \(Int(Date().timeIntervalSince(start) * 1000)) ms,")
            #endif
        }
    }

    /// The weather's tip, in Al-Islam alone (`HAS_WEATHER`, like iCloud Backup).
    private static var adhanWeather: [AppTip] {
        #if HAS_WEATHER
        return [
            AppTip(id: "adhan.weather", area: .adhan, group: InterfaceText("THE SKY"), systemImage: "cloud.sun.fill",
                   title: InterfaceText("Put the weather on the sky"),
                   detail: InterfaceText("Turn on Weather and the sky clouds over, rains and fogs with the real weather outside. The temperature sits at the top of the card (tap it for the UV index, humidity, wind and more, and for Try Another Sky, which dresses the sky in any condition while you look), At a Glance gains a Weather group, and the sky widgets show the temperature beside the city. It uses Apple Weather, so your location is sent to Apple while it is on."),
                   place: InterfaceText("Prayer Settings, Sky"), destination: .prayerPage(.sky)),
        ]
        #else
        return []
        #endif
    }

    private static var skyFillDetail: InterfaceText {
        #if HAS_WEATHER
        return InterfaceText("Sky Fills the Screen paints the Adhan tab's whole background with the sky: its colors, its stars at night and its weather, behind the prayer times and everything under them.")
        #else
        return InterfaceText("Sky Fills the Screen paints the Adhan tab's whole background with the sky: its colors and its stars at night, behind the prayer times and everything under them.")
        #endif
    }

    // MARK: Prayer times

    // The prayer times and their notifications are one domain: Al-Quran compiles both lists out.
    #if HAS_ADHAN
    private static let adhan: [AppTip] = [
        AppTip(id: "adhan.scrub", area: .adhan, group: InterfaceText("THE SKY"), systemImage: "sun.max.fill",
               title: InterfaceText("Drag the sun through the day"),
               detail: InterfaceText("On the sky card, drag the sun along its arc (at night, the moon). The sky recolors, a readout names the prayer and the time at that moment, and the prayer list follows along. Let go and it returns to now."),
               place: InterfaceText("Adhan tab, with Show Sky on"), destination: .prayerPage(.sky), tour: true),
        AppTip(id: "adhan.skyday", area: .adhan, group: InterfaceText("THE SKY"), systemImage: "arrow.up.left.and.arrow.down.right",
               title: InterfaceText("Tap the sky to fill the screen"),
               detail: InterfaceText("Tap anywhere on the sky card and it opens full screen. Drag anywhere on it, in any direction, to move through the day and the night. Tap the eye for only the sky, the chart button for the charts, and the sky itself to close it."),
               place: InterfaceText("Adhan tab, with Show Sky on")),
        AppTip(id: "adhan.arsky", area: .adhan, group: InterfaceText("THE SKY"), systemImage: "arkit",
               title: InterfaceText("Find the sun and the moon"),
               detail: InterfaceText("Open the sky full screen and tap AR. Hold the phone up and the sun and the moon sit where they really are, with the sun's path through the day drawn across the sky. Find the Sun and Find the Moon point you to each, the slider moves the sky to any hour, and the play button runs the whole day through."),
               place: InterfaceText("Adhan tab, the full-screen sky"), isAvailable: { ARExperienceKind.sky.isOffered }),
        AppTip(id: "adhan.arshadow", area: .adhan, group: InterfaceText("THE SKY"), systemImage: "shadow",
               title: InterfaceText("Watch a shadow reach Asr"),
               detail: InterfaceText("In the sky's AR view, open the menu and choose Stand a Shadow Stick. Its shadow lies the way a real one does, and the line on the floor is the path its tip takes today, with a ring where it stands at Dhuhr and at Asr. Play the day to watch it shrink until noon and grow out to Asr. The green arrow is the Qiblah, ringed at the time the shadow lines up with it."),
               place: InterfaceText("Adhan tab, the full-screen sky"), isAvailable: { ARExperienceKind.sky.isOffered }),
        AppTip(id: "adhan.arstars", area: .adhan, group: InterfaceText("THE SKY"), systemImage: "sparkles",
               title: InterfaceText("Know the stars by their Arabic names"),
               detail: InterfaceText("In the sky's AR view after dark, or with the slider moved into the night, the bright stars come out where they really are. Most of their names are Arabic, so each is shown with the Arabic it came from: Aldebaran is the Follower, Altair the Flying Eagle, and Sirius is the one star the Quran names (53:49). The menu hides them."),
               place: InterfaceText("Adhan tab, the full-screen sky"), isAvailable: { ARExperienceKind.sky.isOffered }),
        AppTip(id: "adhan.aryear", area: .adhan, group: InterfaceText("THE SKY"), systemImage: "calendar",
               title: InterfaceText("See how far the sun moves in a year"),
               detail: InterfaceText("In the sky's AR view, open the menu and choose Show the Longest and Shortest Day. The sun's paths on those two days are drawn beside today's, with their dates and how long the sun is up. Every other day of the year falls between them."),
               place: InterfaceText("Adhan tab, the full-screen sky"), isAvailable: { ARExperienceKind.sky.isOffered }),
        AppTip(id: "adhan.arcrescent", area: .adhan, group: InterfaceText("THE SKY"), systemImage: "moon.fill",
               title: InterfaceText("Know where to look for the new crescent"),
               detail: InterfaceText("Touch the moon to open it full screen, then tap AR. New Crescent in AR points to where the next new moon will stand after sunset, tells you when it goes down and whether it can be seen from where you are, and plays the evening through. The arrows go to the evening before and the one after."),
               place: InterfaceText("Adhan tab, the full-screen moon"), isAvailable: { ARExperienceKind.crescent.isOffered }),
        AppTip(id: "adhan.moon", area: .adhan, group: InterfaceText("THE SKY"), systemImage: "moonphase.waxing.gibbous",
               title: InterfaceText("The moon is tonight's moon"),
               detail: InterfaceText("The moon at the foot of the sky card shows the true phase and how much of it is lit. Pick another day over the prayer times and it shows that night's moon instead."),
               place: InterfaceText("Adhan tab")),
        AppTip(id: "adhan.moon3d", area: .adhan, group: InterfaceText("THE SKY"), systemImage: "moon.circle.fill",
               title: InterfaceText("Tap the moon to hold it"),
               detail: InterfaceText("Tap the moon at the foot of the sky card (or, with the skyline on, the one riding the arc at night) and it fills the screen as a globe, lit the way it is that night. Drag to turn it, pinch to zoom, double-tap to face Earth, and slide through the month to watch the phases move. Full Light shows the whole face at once."),
               place: InterfaceText("Adhan tab, with Show Sky on")),
        AppTip(id: "adhan.skyline", area: .adhan, group: InterfaceText("THE SKY"), systemImage: "building.columns.fill",
               title: InterfaceText("Give the horizon a skyline"),
               detail: InterfaceText("Skyline draws pyramids and a mosque along the horizon, in the app and on the Solar Arc and Day & Night widgets. Choose the pair, only pyramids, or only mosques."),
               place: InterfaceText("Prayer Settings, Sky"), destination: .prayerPage(.sky)),
        AppTip(id: "adhan.skycolors", area: .adhan, group: InterfaceText("THE SKY"), systemImage: "paintpalette.fill",
               title: InterfaceText("Paint your own sky"),
               detail: InterfaceText("Sky Colors gives every prayer two colors of its own. Tap a prayer's row to preview it, and Restore Default Colors brings the originals back."),
               place: InterfaceText("Prayer Settings, Sky, Sky Colors"), destination: .prayerPage(.skyColors), card: (InterfaceText("Sky Colors"), InterfaceText("Two colors of your own for every prayer's sky."))),
        AppTip(id: "adhan.skyfill", area: .adhan, group: InterfaceText("THE SKY"), systemImage: "rectangle.inset.filled",
               title: InterfaceText("Let the sky fill the whole tab"),
               detail: skyFillDetail,
               place: InterfaceText("Prayer Settings, Sky"), destination: .prayerPage(.sky)),
        AppTip(id: "adhan.stopadhan", area: .adhan, group: InterfaceText("THE SKY"), systemImage: "stop.circle.fill",
               title: InterfaceText("Stop an adhan, or play the one waiting"),
               detail: InterfaceText("While the adhan sounds inside the app, a capsule that reads \u{201C}Tap to stop\u{201D} sits at the foot of the sky card, and a banner with a Stop button shows on every tab. When an adhan is waiting instead (a silenced phone, or Play Automatically off), the same capsule and banner offer Play."),
               place: InterfaceText("Adhan tab")),

        AppTip(id: "adhan.rowdetail", area: .adhan, group: InterfaceText("THE PRAYER LIST"), systemImage: "list.bullet.rectangle",
               title: InterfaceText("Tap a prayer for its details"),
               detail: InterfaceText("Tap any prayer to unfold its rakah counts, the sunnah prayers around it, and its exact window. Tap again to fold it."),
               place: InterfaceText("Adhan tab"), tour: true),
        AppTip(id: "adhan.bell", area: .adhan, group: InterfaceText("THE PRAYER LIST"), systemImage: "bell.fill",
               title: InterfaceText("The bell is a three-way switch"),
               detail: InterfaceText.joined([
                   InterfaceText("Tap the small bell on a prayer to step through prenotification, notification, and off. Touch and hold it to jump straight to the one you want."),
                   InterfaceText("In the Compact, Grid and Columns layouts, open the prayer first."),
               ], separator: " "),
               place: InterfaceText("Adhan tab"), tour: true),
        AppTip(id: "adhan.layouts", area: .adhan, group: InterfaceText("THE PRAYER LIST"), systemImage: "square.grid.2x2",
               title: InterfaceText("Prayer Times Layout"),
               detail: InterfaceText("The ⋯ menu at the top of the Adhan tab switches between Glass, Filled, Grid, List, Columns, and Compact, every prayer side by side on one line. Prayer Settings offers the same choice."),
               place: InterfaceText("Adhan tab")),
        AppTip(id: "adhan.optionalpill", area: .adhan, group: InterfaceText("THE PRAYER LIST"), systemImage: "moon.stars",
               title: InterfaceText("Optional times without leaving the tab"),
               detail: InterfaceText("The Optional Times pill under the prayer list turns on Duhaa, Islamic Midnight, and the Last Third of the Night right there. Widgets and Apple Watch count down to the ones you turn on."),
               place: InterfaceText("Adhan tab"), destination: .prayerPage(.optionalPrayers)),
        AppTip(id: "adhan.rakaah", area: .adhan, group: InterfaceText("THE PRAYER LIST"), systemImage: "tablecells",
               title: InterfaceText("A rakah table at hand"),
               detail: InterfaceText("The Rakaah Guide pill unfolds the fard and sunnah rakahs of every prayer, with what changes on Friday and while traveling."),
               place: InterfaceText("Adhan tab")),
        AppTip(id: "adhan.otherday", area: .adhan, group: InterfaceText("THE PRAYER LIST"), systemImage: "calendar",
               title: InterfaceText("Look at any other day"),
               detail: InterfaceText("Tap the calendar beside PRAYER TIMES to pick any day, or step a day at a time with the arrows. Compare Today sets that day beside today's, and Back to Today returns."),
               place: InterfaceText("Adhan tab")),
        AppTip(id: "adhan.pull", area: .adhan, group: InterfaceText("THE PRAYER LIST"), systemImage: "arrow.down.circle",
               title: InterfaceText("Pull down for a fresh location"),
               detail: InterfaceText("Pulling down on the Adhan tab takes a new GPS fix, which is what corrects the city after a flight."),
               place: InterfaceText("Adhan tab")),
        AppTip(id: "adhan.countdown", area: .adhan, group: InterfaceText("THE PRAYER LIST"), systemImage: "timer",
               title: InterfaceText("More on the countdown"),
               detail: InterfaceText("Tap the countdown card to show or hide the extra prayer details beneath it."),
               place: InterfaceText("Adhan tab"), isAvailable: { !Settings.shared.showSkyView }),

        AppTip(id: "adhan.compass", area: .adhan, group: InterfaceText("QIBLAH AND PLACE"), systemImage: "location.north.line.fill",
               title: InterfaceText("Enlarge the compass"),
               detail: InterfaceText("Tap the small compass beside your city to enlarge it. It then shows your coordinates and elevation, and you can feel it: light taps while you are off, firmer ones as you close in, and a distinct one within five degrees. Touch and hold the compass to see it full screen."),
               place: InterfaceText("Adhan tab"), tour: true),
        AppTip(id: "adhan.arhub", area: .adhan, group: InterfaceText("QIBLAH AND PLACE"), systemImage: "arkit",
               title: InterfaceText("Every AR view in one place"),
               detail: InterfaceText("The AR button under your city, beside About, lists every AR view: the Qiblah on your floor, the sky around you, where to look for the new crescent, the three mosques in 3D, and a map of the Hajj. The Islam tab has the same button under Today."),
               place: InterfaceText("Adhan tab, the buttons under your city"), isAvailable: { ARExperienceKind.kaaba.isOffered }),
        AppTip(id: "adhan.arqibla", area: .adhan, group: InterfaceText("QIBLAH AND PLACE"), systemImage: "arkit",
               title: InterfaceText("See the Qiblah in the room"),
               detail: InterfaceText("Open the compass full screen and tap AR. A line on the floor runs toward the Qiblah and an arrow turns you to it. Lay Prayer Mat puts a mat down facing it, and Set North by the Sun steadies the direction by pointing the phone at the sun or the moon."),
               place: InterfaceText("Adhan tab, the full-screen compass"), isAvailable: { ARExperienceKind.qibla.isOffered }),
        AppTip(id: "adhan.copy", area: .adhan, group: InterfaceText("QIBLAH AND PLACE"), systemImage: "doc.on.doc",
               title: InterfaceText("Copy where and when you are"),
               detail: InterfaceText("Touch and hold your city to copy its name, your coordinates or the Hijri date."),
               place: InterfaceText("Adhan tab")),
        AppTip(id: "adhan.citytimes", area: .adhan, group: InterfaceText("QIBLAH AND PLACE"), systemImage: "globe.europe.africa.fill",
               title: InterfaceText("Another city's prayer times"),
               detail: InterfaceText("Tap your city for City Prayer Times. Star the cities you check often, compare one with your own location, and read its times in its clock or yours. It never changes your own times."),
               place: InterfaceText("Adhan tab")),
        AppTip(id: "adhan.glance", area: .adhan, group: InterfaceText("QIBLAH AND PLACE"), systemImage: "rectangle.grid.2x2.fill",
               title: InterfaceText("Every tile is a button"),
               detail: InterfaceText("Open At a Glance under the prayer times: its tiles all open something. Qiblah opens a large compass, Daylight and Fasting Window open the Prayer Calendar, Moon opens the Hijri Calendar, and Prayer Calculation and Distance From Home open their settings."),
               place: InterfaceText("Adhan tab"), tour: true),

        AppTip(id: "adhan.trackerhold", area: .adhan, group: InterfaceText("THE PRAYER TRACKER"), systemImage: "checkmark.circle.fill",
               title: InterfaceText("Tap for on time, hold for more"),
               detail: InterfaceText("Tap a prayer's circle to mark it prayed on time, and tap again to clear it. Touch and hold for Late and Missed. Once a prayer's time has ended, a tap asks whether it was on time or late."),
               place: InterfaceText("Adhan tab, Prayer Tracker"), tour: true),
        AppTip(id: "adhan.trackerweek", area: .adhan, group: InterfaceText("THE PRAYER TRACKER"), systemImage: "calendar",
               title: InterfaceText("The past week, on the card"),
               detail: InterfaceText("The ring is a day: five arcs from Fajr round to Isha, green for on time, orange for late, red for missed. The seven rings under the card are the past week, and tapping one puts that day on the card to answer there."),
               place: InterfaceText("Adhan tab, Prayer Tracker")),
        AppTip(id: "adhan.history", area: .adhan, group: InterfaceText("THE PRAYER TRACKER"), systemImage: "chart.bar.fill",
               title: InterfaceText("The full prayer tracker"),
               detail: InterfaceText("Under the tracker, \u{201C}View Full Prayer Tracker\u{201D} shows how often each of the five is prayed on time, how the last 7 days, 30 days or year compare with the span before, and your days, weeks, months, and years. Tap a day in the month, or a month in the year, to open it."),
               place: InterfaceText("Adhan tab, Prayer Tracker"), destination: .prayerTracker),
        AppTip(id: "adhan.trackerwholeday", area: .adhan, group: InterfaceText("THE PRAYER TRACKER"), systemImage: "checklist",
               title: InterfaceText("Fill in a whole day"),
               detail: InterfaceText("In the Day view, Mark the Whole Day answers every prayer still open at once and leaves the answers already given. Touch and hold a day of the month for the same choices."),
               place: InterfaceText("Adhan tab, Prayer Tracker"), destination: .prayerTracker),
        AppTip(id: "adhan.trackermakeup", area: .adhan, group: InterfaceText("THE PRAYER TRACKER"), systemImage: "clock.arrow.circlepath",
               title: InterfaceText("A list of what to make up"),
               detail: InterfaceText("Prayers marked missed are gathered under To Make Up. Prayed It Later records one as prayed late and takes it off the list."),
               place: InterfaceText("Adhan tab, Prayer Tracker"), destination: .prayerTracker),
        AppTip(id: "adhan.trackerextras", area: .adhan, group: InterfaceText("THE PRAYER TRACKER"), systemImage: "sparkles",
               title: InterfaceText("Congregation and Sunnah prayers"),
               detail: InterfaceText("Also Track adds an In Congregation choice to a prayed prayer, and a row for the twelve regular rak'at, Witr, Duha and the night prayer. Both are off until you turn them on, and a Sunnah prayer left is never counted as missed."),
               place: InterfaceText("Adhan tab, Prayer Tracker"), destination: .prayerTracker),
        AppTip(id: "adhan.trackerwidget", area: .adhan, group: InterfaceText("THE PRAYER TRACKER"), systemImage: "apps.iphone",
               title: InterfaceText("The tracker as a widget"),
               detail: InterfaceText("The Prayer Tracker widget shows the day's ring on the Home Screen or the Lock Screen. On iOS 17 and later, tapping a prayer on the Home Screen widget marks it prayed, and a second tap marks it late."),
               place: InterfaceText("Home Screen and Lock Screen widgets")),
        AppTip(id: "adhan.menses", area: .adhan, group: InterfaceText("THE PRAYER TRACKER"), systemImage: "pause.circle.fill",
               title: InterfaceText("Pause for menstruation and postpartum"),
               detail: InterfaceText("Pause tracking, on the history page, exempts those days. They never break your streak, they stay out of every statistic, and the \u{201C}Did you pray?\u{201D} reminders stay silent while prayer-time notifications continue. Any single past day can be marked exempt too."),
               place: InterfaceText("Adhan tab, Prayer Tracker"), destination: .prayerTracker, card: (InterfaceText("Tracker Pause"), InterfaceText("Menstruation and postpartum days that never break a streak."))),
        AppTip(id: "adhan.markgate", area: .adhan, group: InterfaceText("THE PRAYER TRACKER"), systemImage: "lock.fill",
               title: InterfaceText("Marks wait for the adhan"),
               detail: InterfaceText("A prayer can be marked only once its time has come in, so today's row shows what is still left to pray. Past days can always be filled in, from the seven days under the card or from the full prayer tracker."),
               place: InterfaceText("Adhan tab, Prayer Tracker"), destination: .prayerTracker),
        AppTip(id: "adhan.jumuah", area: .adhan, group: InterfaceText("THE PRAYER TRACKER"), systemImage: "person.3.fill",
               title: InterfaceText("Jumuah counts as Dhuhr"),
               detail: InterfaceText("Marking either one covers Friday's noon prayer."),
               place: InterfaceText("Prayer Tracker")),

        AppTip(id: "adhan.export", area: .adhan, group: InterfaceText("CALENDARS"), systemImage: "square.and.arrow.up",
               title: InterfaceText("Export a year of prayer times"),
               detail: InterfaceText("The Prayer Calendar covers this month and the year ahead. Its share button exports them as a PDF or a CSV, under your own prayer names."),
               place: InterfaceText("Adhan tab, Prayer Calendar")),
        AppTip(id: "adhan.hijri", area: .adhan, group: InterfaceText("CALENDARS"), systemImage: "calendar.badge.clock",
               title: InterfaceText("Two Hijri calendars in one"),
               detail: InterfaceText("The Hijri Calendar's toolbar button switches between a month grid and the list of Islamic dates. Tap a day for its details, and touch and hold an Islamic date to copy it."),
               place: InterfaceText("Adhan tab, Hijri Calendar")),

        AppTip(id: "adhan.travel", area: .adhan, group: InterfaceText("TRAVEL AND CALCULATION"), systemImage: "suitcase.fill",
               title: InterfaceText("Traveling mode turns itself on"),
               detail: InterfaceText("Set a home city and the app notices when you are more than 48 miles (about 77 km) from it, offers to shorten and combine your prayers, and offers to switch back when you return."),
               place: InterfaceText("Prayer Settings, Traveling Mode"), destination: .prayerPage(.travelingMode), tour: true, card: (InterfaceText("Auto Traveling Mode"), InterfaceText("Notices when you are 48 miles from home and offers to shorten your prayers."))),
        AppTip(id: "adhan.autocalc", area: .adhan, group: InterfaceText("TRAVEL AND CALCULATION"), systemImage: "function",
               title: InterfaceText("The method follows the country"),
               detail: InterfaceText("With Choose Automatically on, the calculation method changes to the one customary where you are, then tells you, so you can keep the one you had. The list of methods is searchable."),
               place: InterfaceText("Prayer Settings, Prayer Calculation"), destination: .prayerPage(.prayerCalculation)),
        AppTip(id: "adhan.angles", area: .adhan, group: InterfaceText("TRAVEL AND CALCULATION"), systemImage: "angle",
               title: InterfaceText("Match your mosque's angles"),
               detail: InterfaceText("Under the Custom method, the Fajr and Isha angles can each be set from 8 to 25 degrees, for a mosque that publishes its own."),
               place: InterfaceText("Prayer Settings, Prayer Calculation"), destination: .prayerPage(.prayerCalculation), advanced: true),
        AppTip(id: "adhan.names", area: .adhan, group: InterfaceText("TRAVEL AND CALCULATION"), systemImage: "character.cursor.ibeam",
               title: InterfaceText("Call the prayers what you call them"),
               detail: InterfaceText("Custom Prayer Names renames any prayer everywhere at once: the app, its notifications, the widgets, and the Apple Watch."),
               place: InterfaceText("Prayer Settings, Custom Prayer Names"), destination: .prayerPage(.customPrayerNames), card: (InterfaceText("Custom Prayer Names"), InterfaceText("Call the prayers what you call them, everywhere at once."))),
        AppTip(id: "adhan.offsets", area: .adhan, group: InterfaceText("TRAVEL AND CALCULATION"), systemImage: "slider.horizontal.3",
               title: InterfaceText("Follow your mosque's clock"),
               detail: InterfaceText("Manual Offsets move any prayer by up to 190 minutes either way, and the Hijri date by up to three days."),
               place: InterfaceText("Prayer Settings, Manual Offsets"), destination: .prayerPage(.manualOffsets)),
        AppTip(id: "adhan.maghribdate", area: .adhan, group: InterfaceText("TRAVEL AND CALCULATION"), systemImage: "sunset.fill",
               title: InterfaceText("A day that begins at sunset"),
               detail: InterfaceText("Switch Hijri Date at Maghrib turns the Hijri date over at Maghrib instead of midnight, the way the Islamic day runs."),
               place: InterfaceText("Prayer Settings, Manual Offsets"), destination: .prayerPage(.manualOffsets)),

        AppTip(id: "adhan.siri", area: .adhan, group: InterfaceText("BEYOND THE APP"), systemImage: "mic.fill",
               title: InterfaceText("Ask Siri"),
               detail: InterfaceText { "\u{201C}When is Asr in \(siriApp[$0])\u{201D}, \u{201C}Current prayer in \(siriApp[$0])\u{201D}, and \u{201C}Next prayer in \(siriApp[$0])\u{201D} are answered aloud without opening the app." },
               place: InterfaceText("Siri and Shortcuts"), isAvailable: { hasSiriShortcuts }),
        AppTip(id: "adhan.widgets", area: .adhan, group: InterfaceText("BEYOND THE APP"), systemImage: "rectangle.3.group.fill",
               title: InterfaceText("Widgets with a sky"),
               detail: InterfaceText("Most prayer widgets come in a Sky version painted with your sky colors. The Lock Screen has prayer-time and Hijri date widgets, including one that sits above the clock."),
               place: InterfaceText("Home Screen and Lock Screen")),
        AppTip(id: "adhan.controls", area: .adhan, group: InterfaceText("BEYOND THE APP"), systemImage: "switch.2",
               title: InterfaceText("The next prayer in Control Center"),
               detail: InterfaceText("Two controls for Control Center, the Lock Screen, and the Action button: Prayer Times shows the next prayer and its time on the control itself and opens today's times, and Qiblah opens the compass."),
               place: InterfaceText("Control Center, Add a Control"), isAvailable: { hasControls }),
        AppTip(id: "adhan.liveactivity", area: .adhan, group: InterfaceText("BEYOND THE APP"), systemImage: "fork.knife",
               title: InterfaceText("Ramadan on the Lock Screen"),
               detail: InterfaceText("In Ramadan, open the app in the hour before suhoor ends or before iftar, and a Live Activity counts down to it."),
               place: InterfaceText("Lock Screen and Dynamic Island"), isAvailable: { hasLiveActivities }),
        AppTip(id: "adhan.watch", area: .adhan, group: InterfaceText("BEYOND THE APP"), systemImage: "applewatch",
               title: InterfaceText("On your wrist"),
               detail: InterfaceText("The Apple Watch app has a sky strip of its own that you can drag through the day, complications with the current prayer and a live countdown, and settings that stay in step with the iPhone."),
               place: InterfaceText("Apple Watch")),
    ]

    // MARK: Notifications

    private static let notifications: [AppTip] = [
        AppTip(id: "notif.nagging", area: .notifications, group: InterfaceText("PRAYING ON TIME"), systemImage: "exclamationmark.bubble.fill",
               title: InterfaceText("Nagging Mode"),
               detail: InterfaceText("Asks \u{201C}Did you pray it?\u{201D} as each prayer's time runs out and keeps asking until you answer. You choose when it starts, how often it repeats, which prayers, a check-in after the adhan, the tone, and a pause."),
               place: InterfaceText("Notifications, Prayer Notifications"), destination: .notificationsPage(.naggingMode), tour: true, card: (InterfaceText("Nagging Mode"), InterfaceText("Asks \u{201C}Did you pray?\u{201D} until you answer. Set it beside each prayer\u{2019}s own notification.")), beginner: true),
        AppTip(id: "notif.lockscreen", area: .notifications, group: InterfaceText("PRAYING ON TIME"), systemImage: "hand.tap.fill",
               title: InterfaceText("Answer from the Lock Screen"),
               detail: InterfaceText("Touch and hold a reminder on the Lock Screen to say you prayed. Your answer marks the prayer tracker and cancels the rest of that prayer's reminders."),
               place: InterfaceText("Lock Screen"), tour: true),
        AppTip(id: "notif.tapasks", area: .notifications, group: InterfaceText("PRAYING ON TIME"), systemImage: "questionmark.bubble.fill",
               title: InterfaceText("Tapping a notification logs the prayer"),
               detail: InterfaceText("Open the app from any prayer notification and it asks \u{201C}Did you pray it?\u{201D} about the prayer that notification was for, even days later, and records your answer in the tracker."),
               place: InterfaceText("Any prayer notification")),

        AppTip(id: "notif.fulladhan", area: .notifications, group: InterfaceText("THE ADHAN"), systemImage: "speaker.wave.3.fill",
               title: InterfaceText("Open the app, hear the whole adhan"),
               detail: InterfaceText("iOS lets a notification play 30 seconds at most. With the app open at prayer time, or opened within five minutes of it, the adhan plays in full. On a silenced phone, or with Play Automatically off, a Play button appears instead, on the prayer card and in a banner on every tab."),
               place: InterfaceText("Adhan tab"), tour: true),
        AppTip(id: "notif.silent", area: .notifications, group: InterfaceText("THE ADHAN"), systemImage: "bell.slash.fill",
               title: InterfaceText("Through Silent Mode"),
               detail: InterfaceText("The app reads Silent Mode before it starts an adhan: silenced, it offers a Play button rather than playing to no one. Play in Silent Mode lets the in-app adhan sound anyway. Notifications outside the app always follow the iPhone's own sound settings."),
               place: InterfaceText("Notifications"), destination: .notifications),
        AppTip(id: "notif.preview", area: .notifications, group: InterfaceText("THE ADHAN"), systemImage: "play.circle.fill",
               title: InterfaceText("Preview plays the full recording"),
               detail: InterfaceText("Preview Sound plays the chosen adhan from beginning to end, not the 30 seconds a notification carries."),
               place: InterfaceText("Notifications"), destination: .notifications),
        AppTip(id: "notif.perprayer", area: .notifications, group: InterfaceText("THE ADHAN"), systemImage: "slider.horizontal.below.rectangle",
               title: InterfaceText("A different sound for each prayer"),
               detail: InterfaceText("Tap a prayer under Prayer Notifications to choose between the adhan, a short excerpt of it, and an ordinary tone: a full adhan at Maghrib and a quiet tone at Fajr, if that suits your house."),
               place: InterfaceText("Notifications, Prayer Notifications"), destination: .notificationsPage(.prayerReminders)),
        AppTip(id: "notif.alerttone", area: .notifications, group: InterfaceText("THE ADHAN"), systemImage: "waveform",
               title: InterfaceText("A tone for being told, not called"),
               detail: InterfaceText("The Alert Tone plays for everything that is not a call to prayer: prenotifications, Shurooq, the optional times, and prayers whose adhan is off. Echo and Takbir are soft; Chime, Ring, and Alarm are made to carry through noise."),
               place: InterfaceText("Notifications"), destination: .notifications),

        AppTip(id: "notif.meanings", area: .notifications, group: InterfaceText("WORDING AND DATES"), systemImage: "textformat",
               title: InterfaceText("Say what the names mean"),
               detail: InterfaceText("Show English Meanings words a notification as \u{201C}Time for Maghrib (sunset)\u{201D}."),
               place: InterfaceText("Notifications, Prayer Notifications"), destination: .notificationsPage(.prayerRemindersMore), beginner: true, short: InterfaceText("Each prayer's name in your notifications, with what it means.")),
        AppTip(id: "notif.daybefore", area: .notifications, group: InterfaceText("WORDING AND DATES"), systemImage: "calendar.badge.exclamationmark",
               title: InterfaceText("Never surprised by Ramadan"),
               detail: InterfaceText("Remind a Day Before sends a heads-up the evening before each Islamic date, so Ramadan, Eid, and the days of fasting do not arrive unannounced."),
               place: InterfaceText("Notifications"), destination: .notifications),
    ] + sunnahReminderTips + [
        AppTip(id: "notif.focus", area: .notifications, group: InterfaceText("WORDING AND DATES"), systemImage: "moon.zzz.fill",
               title: InterfaceText("Through a Focus, if you allow it"),
               detail: InterfaceText { "Prayer notifications are marked Time Sensitive. Allow Time Sensitive notifications for \(app[$0]) in a Focus such as Sleep or Do Not Disturb and they still come through." },
               place: InterfaceText("iPhone Settings, Focus")),
    ]

    // Its screen lives in the Quran domain (iPhone/Quran/Models/SunnahReminders.swift), which
    // Al-Adhan never receives, and a reminder's tap opens the surah in the reader. Its own list, so the
    // page it names (`SettingsNotificationsPage.sunnahReminders`) compiles out with it.
    #if HAS_QURAN
    private static let sunnahReminderTips: [AppTip] = [
        AppTip(id: "notif.sunnah", area: .notifications, group: InterfaceText("WORDING AND DATES"), systemImage: "bell.badge",
               title: InterfaceText("Sunnah Reminders"),
               detail: InterfaceText("Al-Kahf on Friday, al-Mulk before sleep, and more, each at a time you choose and each with the hadith it comes from. Tapping one opens the surah."),
               place: InterfaceText("Notifications, Sunnah Reminders"), destination: .notificationsPage(.sunnahReminders), card: (InterfaceText("Sunnah Reminders"), InterfaceText("Al-Kahf on Friday, al-Mulk before sleep, each with its hadith.")), isAvailable: { shipsQuran }),
    ]
    #else
    private static let sunnahReminderTips: [AppTip] = []
    #endif
    #else
    private static let adhan: [AppTip] = []
    private static let notifications: [AppTip] = []
    #endif

    // MARK: Quran

    // Al-Adhan has no Quran reader.
    #if HAS_QURAN
    private static let quran: [AppTip] = [
        AppTip(id: "quran.testmode", area: .quran, group: InterfaceText("READING"), systemImage: "eye.slash",
               title: InterfaceText("Test Mode: recite from memory"),
               detail: InterfaceText("Test Mode, under the surah's name at the top of the reader, hides the Quran's text in both readers until you tap an ayah, so you can recite from memory and check yourself. Its settings choose whether the Arabic alone or everything hides, whether a tap shows one ayah or everything before it too, and whether Reveal as It's Recited uncovers each ayah as the reciter reaches it. Hide All Again, in the same menu, starts over."),
               place: InterfaceText("Quran reader, surah's name at the top"), destination: .quranPage(.testMode), tour: true, card: (InterfaceText("Test Mode"), InterfaceText("Hide the text, recite from memory, tap an ayah to check."))),
        AppTip(id: "quran.menushortcuts", area: .quran, group: InterfaceText("READING"), systemImage: "hand.tap.fill",
               title: InterfaceText("Hold a button for a shortcut"),
               detail: InterfaceText("Double tap an ayah's text, anywhere off a word, to play just that ayah. The play button beside it opens every way to play it, like Play From Ayah and Repeat Ayah; hold it for a custom range. Its ellipsis is for everything else: the highlight colors, a note, tafsir, and More Actions for the rest. Hold the ellipsis to share. The reader's own play button at the bottom opens its menu on a tap; hold it for a custom range (Choose Reciter, in a riwayah other than Hafs). Hadith ellipsis buttons share on a hold too. Every menu opens the moment you tap it. With VoiceOver, use the named actions or the menu."),
               place: InterfaceText("Ayah and hadith controls"), isAvailable: { hasMenuShortcuts }),
        AppTip(id: "quran.pinchzoom", area: .quran, group: InterfaceText("READING"), systemImage: "plus.magnifyingglass",
               title: InterfaceText("Pinch an ayah to zoom in"),
               detail: pinchZoomDetail,
               place: InterfaceText("Quran list reader")),
        // Checked against `QiraahPickerCard` and `Settings.Riwayah.PickerSort` (2026-12-29).
        AppTip(id: "quran.riwayahsort", area: .quran, group: InterfaceText("READING"), systemImage: "arrow.up.arrow.down",
               title: InterfaceText("Sort the riwayah picker"),
               detail: InterfaceText("Every riwayah picker is one card: each reader in his city’s color, with the years he lived and his two narrators. Tap a narrator, or slide a finger over the names and lift it on the one you want. Hafs, the default, has a ring around him, and Beta Riwayat adds the twelve whose text is still beta. The two arrows at the top change the order. Default lists the readers alphabetically. Alphabetical and Most Common list the narrators alone, by name or by how widely each is recited. Date goes by the year each reader died, and 7 + 3 does the same with the Seven before the Three."),
               place: InterfaceText("Riwayah picker"), isAvailable: { Settings.shared.showQiraahDetails }),
        // Checked against `TajweedLegendExamples` (2026-11-01).
        AppTip(id: "quran.legendexamples", area: .quran, group: InterfaceText("READING"), systemImage: "text.magnifyingglass",
               title: InterfaceText("See each tajweed rule in an ayah"),
               detail: InterfaceText("Open a rule in the Legend, in the basic list or on its full card, and an example ayah follows its note: one ayah in the Quran face with only that rule's letters colored. A riwayah's rules show the earliest short ayah its printed mushaf colors with them, and how many words of its text the rule colors; the comparison of all riwayat carries the same counts."),
               place: InterfaceText("Tajweed Legend")),
        // The two settings the app was first known for, written down so the Beginner Features list can
        // open them (2026-10-26). Checked against SettingsQuranView (Enable Arabic Beginner Mode on Arabic
        // Text, Show Transliteration on English Text) and `AyahDisplayOption.beginner`.
        AppTip(id: "quran.beginnermode", area: .quran, group: InterfaceText("READING"), systemImage: "text.word.spacing",
               title: InterfaceText("Arabic Beginner Mode"),
               detail: InterfaceText("Enable Arabic Beginner Mode, on Arabic Text, puts a space between each Arabic letter, so a learner can tell the letters apart while reading the Quran. Apply Settings on an ayah, or on several selected at once, turns Beginner Mode on for just those."),
               place: InterfaceText("Quran Settings, Arabic Text"), destination: .quranPage(.arabicText), beginner: true, short: InterfaceText("Puts a space between every Arabic letter.")),
        AppTip(id: "quran.transliteration", area: .quran, group: InterfaceText("READING"), systemImage: "character.textbox",
               title: InterfaceText("Read the Arabic in Latin letters"),
               detail: InterfaceText("Show Transliteration, on English Text, writes each ayah in Latin letters beneath the Arabic, so it can be read aloud before the script is familiar. Hafs only, with Include English on."),
               place: InterfaceText("Quran Settings, English Text"), destination: .quranPage(.englishText), beginner: true, short: InterfaceText("Latin letters beneath the Arabic.")),
        AppTip(id: "quran.holdtitle", area: .quran, group: InterfaceText("MOVING AROUND"), systemImage: "hand.tap.fill",
               title: InterfaceText("Hold the title to choose a surah"),
               detail: InterfaceText("In the reader, touch and hold the title at the top to go straight to Choose Surah. In page mode, holding the pill at the foot of the page does the same. A plain tap on the title opens its whole menu, with buttons to the surah and juz before and after, and in the list the page too."),
               place: InterfaceText("Quran reader"), tour: true),
        AppTip(id: "quran.modes", area: .quran, group: InterfaceText("MOVING AROUND"), systemImage: "book",
               title: InterfaceText("Pages or a list, same place"),
               detail: InterfaceText("Reading Options, the book beside Settings at the top of the reader, switches between List, Pages and Printed PDF and stays on the same ayah; hold it to go from the list to the pages and back. In the list, turn the Arabic, Saheeh International, the Clear Quran and the transliteration on or off there, and make the text smaller or larger; the menu stays open while you try. The Arabic font and the background are there too."),
               place: InterfaceText("Quran reader, Reading Options")),
        AppTip(id: "quran.wheel", area: .quran, group: InterfaceText("MOVING AROUND"), systemImage: "number",
               title: InterfaceText("Jump to a page or a juz"),
               detail: InterfaceText("In either reader, tap the page or the juz at the bottom. Turn the wheel, or drag the slider under it, to any page: the surah and ayah it opens on are written above. Juz shows all thirty: tap one, or slide over them to see where each begins and lift your finger on the one you want. The keyboard icon types the number instead."),
               place: InterfaceText("Quran reader")),
        AppTip(id: "quran.pdf", area: .quran, group: InterfaceText("MOVING AROUND"), systemImage: "doc.richtext",
               title: InterfaceText("Read the printed mushaf"),
               detail: InterfaceText("Open Reading Options, the book beside Settings at the top of the reader, and choose Printed PDF, wherever that riwayah's mushaf is included. Appearance, in the same menu, sets its lighting: Automatic, Light, or Dark."),
               place: InterfaceText("Quran reader, Reading Options")),
        AppTip(id: "quran.pinch", area: .quran, group: InterfaceText("MOVING AROUND"), systemImage: "plus.magnifyingglass",
               title: InterfaceText("Pinch a page to magnify it"),
               detail: InterfaceText("Pinch a mushaf page to zoom into it, up to five times its size."),
               place: InterfaceText("Quran reader, page mode")),
        AppTip(id: "quran.fitpage", area: .quran, group: InterfaceText("MOVING AROUND"), systemImage: "rectangle.portrait.arrowtriangle.2.inward",
               title: InterfaceText("Pages set like the printed mushaf"),
               detail: InterfaceText("Fit Page to Screen sets each page the way the printed mushaf sets it, the same lines broken at the same words, at the largest size that fits your screen, in your own font and colors."),
               place: InterfaceText("Quran Settings, Arabic Text"), destination: .quranPage(.arabicTextMore)),

        AppTip(id: "quran.holdayah", area: .quran, group: InterfaceText("AYAHS AND WORDS"), systemImage: "ellipsis.circle.fill",
               title: InterfaceText("Touch and hold an ayah"),
               detail: InterfaceText("In either reader, touch and hold an ayah for everything you can do with it: tafsir, notes, highlights, playback, comparison, sharing. In list mode the row's ellipsis opens the same actions."),
               place: InterfaceText("Quran reader"), tour: true),
        AppTip(id: "quran.wordtap", area: .quran, group: InterfaceText("AYAHS AND WORDS"), systemImage: NewerSymbol.named("character.magnify"),
               title: InterfaceText("Tap a word twice"),
               detail: InterfaceText("Two taps on a word open Word Study: its meaning, its grammar with each part of the word lit in turn (prefix, stem, suffix), its root with every word built on it, the ayah's themes, and its tajweed. Switch to any other word of the ayah from the strip, or tap a word of the same root to study it there. A single tap still marks the ayah. It works offline, on Hafs."),
               place: InterfaceText("Quran reader"), destination: .quranPage(.arabicText), tour: true, card: (InterfaceText("Word Study"), InterfaceText("Tap a word twice for its meaning, grammar, root, and themes.")), beginner: true),
        AppTip(id: "quran.pins", area: .quran, group: InterfaceText("AYAHS AND WORDS"), systemImage: NewerSymbol.named("slider.horizontal.2.square"),
               title: InterfaceText("Settings for one ayah"),
               detail: InterfaceText("Apply Settings, in an ayah's actions, changes how that one ayah is shown: beginner spacing, tajweed, tashkeel, dots, word by word. Reset to App Settings puts it back."),
               place: InterfaceText("Quran reader, ayah actions")),
        AppTip(id: "quran.select", area: .quran, group: InterfaceText("AYAHS AND WORDS"), systemImage: "checklist",
               title: InterfaceText("Select several ayahs"),
               detail: InterfaceText("Select Ayahs, in the title's menu or an ayah's actions, lets you tap as many ayahs as you like and then copy, share, bookmark, highlight, or annotate them together. Hold an ayah to add every ayah from the last one you picked through it."),
               place: InterfaceText("Quran reader, title menu")),
        AppTip(id: "quran.notes", area: .quran, group: InterfaceText("AYAHS AND WORDS"), systemImage: "note.text",
               title: InterfaceText("Notes and colors"),
               detail: InterfaceText("Give any ayah a note or a highlight color. Either one bookmarks it, and your notes also gather in the Islamic Journal."),
               place: InterfaceText("Quran reader, ayah actions")),
        AppTip(id: "quran.keepopen", area: .quran, group: InterfaceText("AYAHS AND WORDS"), systemImage: "rectangle.stack",
               title: InterfaceText("Keep the actions open"),
               detail: InterfaceText("With Keep Sheet Open on, tafsir and the other tools open on top of an ayah's actions instead of replacing them, so you come back to where you were. Keep Sheet Open While Playing, in the actions themselves, leaves them up while Play This Ayah or Repeat Ayah recites (Play From Ayah still closes them), and Keep Screen On stops the screen from sleeping while they are open."),
               place: InterfaceText("Quran Settings, Reading View"), destination: .quranPage(.readingViewMore)),
        AppTip(id: "quran.similar", area: .quran, group: InterfaceText("AYAHS AND WORDS"), systemImage: "arrow.triangle.branch",
               title: InterfaceText("Ayahs that resemble each other"),
               detail: InterfaceText("Similar Ayahs and Mutashabihat, in an ayah's actions, list the ayahs that resemble it and the phrases it shares with others: a help in memorizing."),
               place: InterfaceText("Quran reader, ayah actions")),
        AppTip(id: "quran.surahinfo", area: .quran, group: InterfaceText("AYAHS AND WORDS"), systemImage: "info.circle.fill",
               title: InterfaceText("About this Surah"),
               detail: InterfaceText("Tap a surah's heading on a page, or Surah Info in the title's menu, for its background from several sources."),
               place: InterfaceText("Quran reader")),
        AppTip(id: "quran.previewsize", area: .quran, group: InterfaceText("AYAHS AND WORDS"), systemImage: "textformat.size",
               title: InterfaceText("Resize the ayah card"),
               detail: InterfaceText("The minus and plus on the card at the top of an ayah's actions resize its Arabic, and tapping the percentage between them resets it."),
               place: InterfaceText("Quran reader, ayah actions")),

        AppTip(id: "quran.legend", area: .quran, group: InterfaceText("TAJWEED AND QIRAAT"), systemImage: "circle.hexagongrid.fill",
               title: InterfaceText("The Legend button does two things"),
               detail: InterfaceText("Tap the ring of colored dots at the top of the reader for the full tajweed guide. Touch and hold it for a quick reminder of what the colors mean. With tajweed colors and theme highlights both off, the dots turn grey and a tap opens the switches that bring them back."),
               place: InterfaceText("Quran reader"), tour: true),
        AppTip(id: "quran.tajweedcolors", area: .quran, group: InterfaceText("TAJWEED AND QIRAAT"), systemImage: "eyedropper.halffull",
               title: InterfaceText("Choose your own tajweed colors"),
               detail: InterfaceText("Open the tajweed guide from the reader's Legend button, or from Customize Tajweed Colors in Quran Settings. Under More Detail, tap a rule's card to show or hide that rule, and use the color well on the card to recolor it."),
               place: InterfaceText("Quran Settings, Arabic Text"), destination: .quranPage(.arabicText), card: (InterfaceText("Your Tajweed Colors"), InterfaceText("Show, hide, and recolor every tajweed rule."))),
        AppTip(id: "quran.compare", area: .quran, group: InterfaceText("TAJWEED AND QIRAAT"), systemImage: "character.book.closed.fill.ar",
               title: InterfaceText("Compare the riwayat"),
               detail: InterfaceText("With Show Riwayah / Qiraah on, the riwayah stands beside the page and the juz in the reader, a tap away from another one, and an ayah's Qiraah Comparison sets the readings side by side. The Qiraat Explorer steps through every place the riwayat differ."),
               place: InterfaceText("Quran Settings, Arabic Text"), destination: .quranPage(.arabicTextMore), card: (InterfaceText("Compare Riwayat"), InterfaceText("Read the riwayat side by side and step through where they differ."))),
        AppTip(id: "quran.qiraatnumbers", area: .quran, group: InterfaceText("TAJWEED AND QIRAAT"), systemImage: "chart.bar.xaxis",
               title: InterfaceText("The ten readings, drawn"),
               detail: InterfaceText("Qiraat Stats shows who the ten imams and their narrators were, every place they part, who reads with whom, how they sound, and where each ends its ayahs. Slide a finger across a picture to read it, and tap to open the place, the person, or any two readings side by side."),
               place: InterfaceText("Quran Stats, at the end")),
        AppTip(id: "quran.explorerthreads", area: .quran, group: InterfaceText("TAJWEED AND QIRAAT"), systemImage: NewerSymbol.named("point.topleft.down.to.point.bottomright.curvepath"),
               title: InterfaceText("Slide along the threads"),
               detail: InterfaceText("In the Qiraat Explorer, slide a finger along the threads to see who reads each word and how. Letter by Letter, under them, sets the readings of a word side by side. The squares further down jump to any ayah or surah, or to the next change of one kind."),
               place: InterfaceText("Islam tab, The 10 Qiraat")),
        AppTip(id: "quran.madds", area: .quran, group: InterfaceText("TAJWEED AND QIRAAT"), systemImage: "waveform.path",
               title: InterfaceText("How long each reader holds a madd"),
               detail: InterfaceText("The Madds of the Ten gives every reader's counts for each madd, and when Warsh stretches a long vowel after a hamzah. The Qiraat Explorer lists the madds of any ayah, word by word. Tap the heading there to fold them away."),
               place: InterfaceText("Islam tab, The 10 Qiraat")),
        AppTip(id: "quran.rulesoften", area: .quran, group: InterfaceText("TAJWEED AND QIRAAT"), systemImage: "slider.horizontal.3",
               title: InterfaceText("What each reader does with a letter"),
               detail: InterfaceText("The Rules of the Ten goes through what the readers do all through the Quran, from easing a hamzah to a heavy laam, with words to open and how often each does it. The Qiraat Explorer lists the rules of any ayah, over its madds."),
               place: InterfaceText("Islam tab, The 10 Qiraat")),
        AppTip(id: "quran.bare", area: .quran, group: InterfaceText("TAJWEED AND QIRAAT"), systemImage: "textformat.abc.dottedunderline",
               title: InterfaceText("The text without its marks"),
               detail: InterfaceText("Hide Arabic Tashkeel and Hide Arabic Dots show the words the way the earliest mushafs were written, across every riwayah."),
               place: InterfaceText("Quran Settings, Arabic Text"), destination: .quranPage(.arabicTextMore)),

        AppTip(id: "quran.refs", area: .quran, group: InterfaceText("SEARCH"), systemImage: "magnifyingglass",
               title: InterfaceText("Search understands references"),
               detail: InterfaceText("Type 2:255, \u{201C}page 50\u{201D}, \u{201C}juz 30\u{201D}, or a surah's number or name. Negative numbers count from the end: \u{201C}-1\u{201D} is the last surah, page, and juz. An ayah known by a name opens by it: \u{201C}Ayatul Kursi\u{201D} is 2:255."),
               place: InterfaceText("Quran tab, search"), tour: true),
        AppTip(id: "quran.filters", area: .quran, group: InterfaceText("SEARCH"), systemImage: "slider.horizontal.3",
               title: InterfaceText("Search filter buttons"),
               detail: InterfaceText("A short row of buttons appears above the results while you search: your Bookmarks and Favorites, Makki or Madani, and Best Match. Tap More for the rest, several at once: Whole Word, All Words or Any Word, chosen juz or surahs, translation or transliteration only, Go To a page or hizb, and which kinds of result to show. The first button opens every filter on one page, including words to leave out."),
               place: InterfaceText("Quran tab, search"), tour: true),
        AppTip(id: "quran.operators", area: .quran, group: InterfaceText("SEARCH"), systemImage: "character.cursor.ibeam",
               title: InterfaceText("Whole words, every word, without a word"),
               detail: InterfaceText("Tap More in the filter row for Match, Several Words and Without. Match finds whole words only, or words that start or end with what you typed. Several Words asks for every word anywhere in the ayah, or any one of them, and Without leaves words out. The search inside a surah and page mode's find bar have them too."),
               place: InterfaceText("Quran tab, search")),
        AppTip(id: "quran.spelling", area: .quran, group: InterfaceText("SEARCH"), systemImage: "textformat.abc",
               title: InterfaceText("Spell it your way"),
               detail: InterfaceText("Yaseen, Yasin, Bakara, Rehman: romanized spellings find the right surah. Romanized words find their ayahs too, however you spell them: sabr, tawbah, dhikr, shaytan, alhamdulillah. \u{201C}makki\u{201D} and \u{201C}madani\u{201D} list the surahs by where they were revealed."),
               place: InterfaceText("Quran tab, search")),
        AppTip(id: "quran.semantic", area: .quran, group: InterfaceText("SEARCH"), systemImage: "sparkles",
               title: InterfaceText("Search by meaning"),
               detail: InterfaceText("Ayah search also matches by meaning, on your device, so a phrase like \u{201C}being patient in hardship\u{201D} finds ayahs that never use those words. When both kinds of result exist, a switch chooses between Keyword Results and AI Results, and the search filters choose which one opens first."),
               place: InterfaceText("Quran tab, search")),
        AppTip(id: "quran.findbar", area: .quran, group: InterfaceText("SEARCH"), systemImage: "doc.text.magnifyingglass",
               title: InterfaceText("Find on this page"),
               detail: InterfaceText("In page mode, Search opens a find bar for the page, the surah or the whole Quran, with arrows to step through the matches. Type a reference there, such as 2:255, to jump to it."),
               place: InterfaceText("Quran reader, page mode")),

        AppTip(id: "quran.playmenu", area: .quran, group: InterfaceText("LISTENING"), systemImage: "play.circle.fill",
               title: InterfaceText("The play button is a menu"),
               detail: InterfaceText("Tap play for Choose Reciter, a custom range, Repeat Surah up to 20 times, and a random ayah or reciter. Play Ayah by Ayah follows along on the page; Play Surah is one full recording."),
               place: InterfaceText("Quran reader"), tour: true),
        AppTip(id: "quran.range", area: .quran, group: InterfaceText("LISTENING"), systemImage: "repeat",
               title: InterfaceText("A range built for memorizing"),
               detail: InterfaceText("Play Custom Range takes a range of ayahs or of pages, with Whole Page and Whole Surah a tap away, repeats Each Ayah and the Whole Range as many times as you set (or forever), and lists every ayah of the range before you press Play Range. While it plays, the range line under the reciter on the Now Playing bar opens the same list, with the ayah being recited marked and kept in view. Tap any ayah there to jump to it."),
               place: InterfaceText("Quran reader, play menu")),
        AppTip(id: "quran.nowplaying", area: .quran, group: InterfaceText("LISTENING"), systemImage: "waveform.circle.fill",
               title: InterfaceText("Hold the Now Playing bar"),
               detail: InterfaceText("Touch and hold the player for Play from Beginning, the queue, and favoriting the surah or bookmarking the ayah. The arrow at its corner folds it to one line and opens it again, and the X stops the recitation. While a custom range plays it adds Range Ayahs. Inside the reader, tapping the open player jumps to the ayah being recited."),
               place: InterfaceText("Now Playing bar")),
        AppTip(id: "quran.speed", area: .quran, group: InterfaceText("LISTENING"), systemImage: "speedometer",
               title: InterfaceText("Slow the recitation down, or speed it up"),
               detail: InterfaceText("Tap the speed on the Now Playing bar, such as 1x, for anything from half speed to double. The reciter's voice keeps its pitch. The speed stays as you set it until you change it again."),
               place: InterfaceText("Now Playing bar")),
        AppTip(id: "quran.dots", area: .quran, group: InterfaceText("LISTENING"), systemImage: "circle.fill",
               title: InterfaceText("What a line under a reciter means"),
               detail: InterfaceText("Most reciters in the list play full surahs and single ayahs in their own voice. Where one does not, a short line says so under the name: Surahs only, Ayahs play in Murattal, or how many of the 114 surahs were recorded. Hold the name to read more, and to see which surahs exist."),
               place: InterfaceText("Quran Settings, Recitation"), destination: .reciters),
        AppTip(id: "quran.download", area: .quran, group: InterfaceText("LISTENING"), systemImage: "icloud.and.arrow.down",
               title: InterfaceText("Take a reciter offline"),
               detail: InterfaceText("The cloud button on a reciter downloads every surah for listening without a connection, and Reciter Filter shows only the ones you have downloaded."),
               place: InterfaceText("Quran Settings, Recitation"), destination: .reciters),
        AppTip(id: "quran.afterend", area: .quran, group: InterfaceText("LISTENING"), systemImage: "forward.end.fill",
               title: InterfaceText("When a surah ends"),
               detail: InterfaceText("After Surah Recitation Ends chooses between going on to the next surah, going back to the previous one, and stopping."),
               place: InterfaceText("Quran Settings, Recitation"), destination: .quranPage(.recitation)),
        AppTip(id: "quran.awake", area: .quran, group: InterfaceText("LISTENING"), systemImage: "light.max",
               title: InterfaceText("The screen stays on while you follow along"),
               detail: InterfaceText("While the recitation is highlighting the ayah being read in either reader, the screen does not go to sleep. Pause, stop, or leave the reader and it sleeps as usual, so listening with the phone put away costs the screen nothing."),
               place: InterfaceText("Quran reader, during playback")),

        AppTip(id: "quran.swipe", area: .quran, group: InterfaceText("THE QURAN TAB"), systemImage: "hand.draw.fill",
               title: InterfaceText("Swipe a surah"),
               detail: InterfaceText("Swipe a surah right to favorite it and left to play it. Touch and hold for Full Screen, Share Surah, Play Random Ayah, and Add to Queue."),
               place: InterfaceText("Quran tab"), tour: true),
        AppTip(id: "quran.tiles", area: .quran, group: InterfaceText("THE QURAN TAB"), systemImage: "square.grid.3x3.fill",
               title: InterfaceText("Hold a tile for its menu"),
               detail: InterfaceText("In any grid, a tap opens the tile and a touch and hold opens its menu. In a surah's menu, Favorite keeps it under Favorites and puts a star in the tile's corner."),
               place: InterfaceText("Quran tab, grid view")),
        AppTip(id: "quran.selectSaved", area: .quran, group: InterfaceText("THE QURAN TAB"), systemImage: "checklist",
               title: InterfaceText("Remove several at once"),
               detail: InterfaceText("The checklist beside Bookmarks or Favorites lets you tap as many as you like and take them all off together. Every list of them in the app has it, from ayahs to reciters."),
               place: InterfaceText("Everywhere")),
        AppTip(id: "quran.sort", area: .quran, group: InterfaceText("THE QURAN TAB"), systemImage: "arrow.up.arrow.down",
               title: InterfaceText("Many ways to sort"),
               detail: InterfaceText("The button beside Surahs orders them by revelation, by juz, by page, by their length in ayahs, pages, words, or letters, and by the sajdahs and the broken letters they carry. The arrow lit on it, up or down, is the order, and its menu switches between Ascending and Descending. Its Khatm mode tracks a full reading and marks ayahs as you read them."),
               place: InterfaceText("Quran tab, beside Surahs")),
        AppTip(id: "quran.planner", area: .quran, group: InterfaceText("THE QURAN TAB"), systemImage: "calendar.badge.clock",
               title: InterfaceText("Plan a khatm, or a revision"),
               detail: InterfaceText("The Quran Planner, a button under YOUR SUMMARY at the top of the Quran tab, holds two plans: a khatm, finished by a date or by so many pages a day, and a revision of the surahs you know, gone through every week or as often as you like. Each day lists the surahs and pages to read. Tap a circle to check off a surah, a page or a juz, and the rest of the row to read it. After a missed day, the rest makes room. One Daily Reminder names what to read from both."),
               place: InterfaceText("Quran tab, Your Summary")),
        AppTip(id: "quran.history", area: .quran, group: InterfaceText("THE QURAN TAB"), systemImage: "clock.arrow.circlepath",
               title: InterfaceText("What you read, heard, and searched"),
               detail: InterfaceText("History, a button under YOUR SUMMARY at the top of the Quran tab, keeps what you read, the ayahs and surahs you listened to, earlier Ayahs of the Day, and your recent searches. Tap a past search to run it again."),
               place: InterfaceText("Quran tab, Your Summary")),
        AppTip(id: "quran.themes", area: .quran, group: InterfaceText("THE QURAN TAB"), systemImage: "paintbrush.pointed.fill",
               title: InterfaceText("Highlight Themes"),
               detail: InterfaceText("Wash passages in the color of what they speak about, in both readers, or light one subject across the whole Quran with Topics, a button under YOUR SUMMARY."),
               place: InterfaceText("Quran Settings, Highlight Themes"), destination: .quranPage(.highlightThemes), card: (InterfaceText("Highlight Themes"), InterfaceText("Passages washed in the color of what they speak about."))),
        AppTip(id: "quran.shuffleaotd", area: .quran, group: InterfaceText("THE QURAN TAB"), systemImage: "shuffle",
               title: InterfaceText("Another Ayah of the Day"),
               detail: InterfaceText("Touch and hold the Ayah of the Day to shuffle it for a different one or hide it for today. Today, in the ⋯ menu, gathers the ayah, word, hadith, dua, and reminder of the day on one screen."),
               place: InterfaceText("Quran tab, Your Summary")),
        AppTip(id: "quran.share", area: .quran, group: InterfaceText("THE QURAN TAB"), systemImage: "photo.fill",
               title: InterfaceText("Share an ayah as an image"),
               detail: InterfaceText("Share Ayah makes an image or plain text, with your choice of font and backdrop, tajweed colors, your note, and the ayah's details."),
               place: InterfaceText("Quran reader, ayah actions")),
        AppTip(id: "quran.siri", area: .quran, group: InterfaceText("THE QURAN TAB"), systemImage: "mic.fill",
               title: InterfaceText("Ask Siri to recite"),
               detail: InterfaceText { "\u{201C}Play surah Yaseen in \(siriApp[$0])\u{201D}, \u{201C}Play random surah in \(siriApp[$0])\u{201D}, and \u{201C}Play last listened surah in \(siriApp[$0])\u{201D}. Siri understands names, numbers, and common spellings." },
               place: InterfaceText("Siri and Shortcuts"), isAvailable: { hasSiriShortcuts }),
        AppTip(id: "quran.widgets", area: .quran, group: InterfaceText("THE QURAN TAB"), systemImage: "rectangle.3.group.fill",
               title: InterfaceText("The Quran on your Home Screen"),
               detail: InterfaceText("Widgets for the Ayah of the Day, the Reminder of the Day, a Name of Allah, your Last Read Ayah, your Last Listened Surah, and a Chosen Ayah you pick yourself. Tapping an ayah widget opens that ayah."),
               place: InterfaceText("Home Screen and Lock Screen")),
        AppTip(id: "quran.chosenWidget", area: .quran, group: InterfaceText("THE QURAN TAB"), systemImage: "bookmark.fill",
               title: InterfaceText("Choose the ayah on your widget"),
               detail: InterfaceText("Add the Chosen Ayah widget to your Home Screen or Lock Screen, then hold it and choose Edit Widget. Show one ayah, a list of ayahs that take turns, a random bookmark or a random ayah, changing every 15 minutes, every hour or every day. Pick from your bookmarks, or type a reference such as 2:255 or Yaseen 9."),
               place: InterfaceText("Home Screen and Lock Screen, Edit Widget"), isAvailable: { hasChosenAyahWidget }),
        AppTip(id: "quran.controls", area: .quran, group: InterfaceText("THE QURAN TAB"), systemImage: "switch.2",
               title: InterfaceText("Resume from Control Center"),
               detail: InterfaceText("Add the Resume Recitation control to Control Center, the Lock Screen, or the Action button, and it plays the last surah you were listening to, from where you left off, without opening the app."),
               place: InterfaceText("Control Center, Add a Control"), isAvailable: { hasControls }),
    ]
    #else
    private static let quran: [AppTip] = []
    #endif

    // MARK: Hadith

    // The Hadith tab is Al-Islam's alone.
    #if HAS_HADITH
    private static let hadith: [AppTip] = [
        AppTip(id: "hadith.pills", area: .hadith, group: InterfaceText("SAVING"), systemImage: "number.circle.fill",
               title: InterfaceText("The number badges are buttons"),
               detail: InterfaceText("Tap the number beside a book or a chapter to favorite it. Tap a hadith's reference badge, such as Bukhari 5103, to bookmark it."),
               place: InterfaceText("Hadith tab"), tour: true),
        AppTip(id: "hadith.rowmenu", area: .hadith, group: InterfaceText("SAVING"), systemImage: "ellipsis.circle.fill",
               title: InterfaceText("Every hadith has a menu"),
               detail: InterfaceText("Touch and hold a hadith, or tap its ellipsis, for Bookmark Hadith, Add Note, Copy Hadith, and Share Hadith. Your notes show under the hadith and gather in the Islamic Journal."),
               place: InterfaceText("Hadith reader"), tour: true),
        AppTip(id: "hadith.swipe", area: .hadith, group: InterfaceText("SAVING"), systemImage: "hand.draw.fill",
               title: InterfaceText("Swipe a book or a chapter"),
               detail: InterfaceText("Swipe right to favorite it. Touch and hold for Full Screen and for sharing the book or the whole chapter."),
               place: InterfaceText("Hadith tab")),
        AppTip(id: "hadith.asks", area: .hadith, group: InterfaceText("SAVING"), systemImage: "checkmark.shield.fill",
               title: InterfaceText("It asks before removing"),
               detail: InterfaceText("Removing a bookmark or a favorite always asks first, and says so when a note would go with it."),
               place: InterfaceText("Everywhere")),

        AppTip(id: "hadith.reference", area: .hadith, group: InterfaceText("SEARCH"), systemImage: "arrow.forward.circle.fill",
               title: InterfaceText("Go straight to a hadith"),
               detail: InterfaceText("Search \u{201C}bukhari 5103\u{201D} or \u{201C}muslim 3:12\u{201D} to open that exact narration. A bare number finds that chapter and that hadith in every collection. Inside a book the name is optional: \u{201C}1:4\u{201D} is chapter 1, hadith 4."),
               place: InterfaceText("Hadith tab, search"), tour: true),
        AppTip(id: "hadith.filters", area: .hadith, group: InterfaceText("SEARCH"), systemImage: "slider.horizontal.3",
               title: InterfaceText("Search filter buttons"),
               detail: InterfaceText("A short row of buttons appears above the results while you search. Choose the collections (or tap Bukhari & Muslim), keep only Sahih, Hasan, or Da'if narrations, and order the hadiths by Best Match. Tap More for Six Books, All Words or Any Word, and which kinds of result to show. The first button opens every filter on one page. The same row, without the collections, sits over the search inside a book and inside a chapter."),
               place: InterfaceText("Hadith tab, search"), tour: true),
        AppTip(id: "hadith.semantic", area: .hadith, group: InterfaceText("SEARCH"), systemImage: "sparkles",
               title: InterfaceText("Search by meaning"),
               detail: InterfaceText("Search also matches by meaning across every collection, on your device, so \u{201C}controlling anger\u{201D} finds narrations that never say those words."),
               place: InterfaceText("Hadith tab, search"), tour: true),
        AppTip(id: "hadith.crosslanguage", area: .hadith, group: InterfaceText("SEARCH"), systemImage: "character.bubble.fill",
               title: InterfaceText("One language lights the other"),
               detail: InterfaceText("An English search highlights the matching words in the Arabic too, and an Arabic search the English."),
               place: InterfaceText("Hadith tab, search")),
        AppTip(id: "hadith.help", area: .hadith, group: InterfaceText("SEARCH"), systemImage: "questionmark.circle.fill",
               title: InterfaceText("Help appears when you need it"),
               detail: InterfaceText("Tap the search field while it is empty for Quick Search Help and your recent searches. The minus folds the help away and keeps the searches."),
               place: InterfaceText("Hadith tab, search")),

        AppTip(id: "hadith.titlemenu", area: .hadith, group: InterfaceText("READING"), systemImage: "list.bullet.indent",
               title: InterfaceText("The chapter title is a menu"),
               detail: InterfaceText("In a chapter, tap the title for Choose Chapter and for Select Hadiths, which copies, shares, or bookmarks several at once. While selecting, hold a hadith to add every hadith from the last one you picked through it."),
               place: InterfaceText("Hadith reader"), tour: true),
        AppTip(id: "hadith.grades", area: .hadith, group: InterfaceText("READING"), systemImage: "rosette",
               title: InterfaceText("Grades, with who gave them"),
               detail: InterfaceText("Where a narration has been graded, the grade shows under it with the scholar's name, and stays visible whichever language you hide."),
               place: InterfaceText("Hadith reader")),
        AppTip(id: "hadith.grader", area: .hadith, group: InterfaceText("READING"), systemImage: "checkmark.seal",
               title: InterfaceText("Choose whose grades to go by"),
               detail: InterfaceText("Scholars can grade one hadith differently. The labels, filters and charts go by al-Albani; choose another scholar, or all of them, under Hadith Grades. The grade line still names everyone who graded it."),
               place: InterfaceText("Hadith Settings"), destination: .hadithPage(.readingView)),
        AppTip(id: "hadith.onelanguage", area: .hadith, group: InterfaceText("READING"), systemImage: "textformat",
               title: InterfaceText("Read in one language"),
               detail: InterfaceText("Hide the Arabic or the English to read only the other. A search still shows the hidden language wherever it matched."),
               place: InterfaceText("Hadith Settings"), destination: .hadithPage(.arabicText), beginner: true, short: InterfaceText("Read only the Arabic, or only the English.")),
        AppTip(id: "hadith.allah", area: .hadith, group: InterfaceText("READING"), systemImage: "paintbrush.fill",
               title: InterfaceText("The name of Allah in red"),
               detail: InterfaceText("Highlight Allah colors His name in both the Arabic and the English."),
               place: InterfaceText("Hadith Settings, Reading View"), destination: .hadithPage(.readingView)),
        AppTip(id: "hadith.share", area: .hadith, group: InterfaceText("READING"), systemImage: "photo.fill",
               title: InterfaceText("Share as an image"),
               detail: InterfaceText("Share Hadith builds an image or plain text, and lets you choose which of the reference, the Arabic, and the English go in."),
               place: InterfaceText("Hadith reader")),

        AppTip(id: "hadith.daily", area: .hadith, group: InterfaceText("YOUR SUMMARY"), systemImage: "sun.max.fill",
               title: InterfaceText("Another Hadith of the Day"),
               detail: InterfaceText("Touch and hold the Hadith of the Day to shuffle it for a different one or hide it for today. The days before are in History."),
               place: InterfaceText("Hadith tab")),
        AppTip(id: "hadith.shuffle", area: .hadith, group: InterfaceText("YOUR SUMMARY"), systemImage: "shuffle",
               title: InterfaceText("Open something at random"),
               detail: InterfaceText("Random Book, Random Chapter and Random Hadith, in the ⋯ menu, open one from any of the books. The shuffle in the BOOKMARKS header opens one of your bookmarks."),
               place: InterfaceText("Hadith tab")),
        AppTip(id: "hadith.doors", area: .hadith, group: InterfaceText("YOUR SUMMARY"), systemImage: "rectangle.3.group",
               title: InterfaceText("History, Topics, Narrators"),
               detail: InterfaceText("Buttons under YOUR SUMMARY at the top of the Hadith tab: History holds everything you have opened or searched, Topics gathers hadiths by topic beside an encyclopedia of explained narrations, and Narrators opens the people in every chain. Tapping a past search in History runs it again."),
               place: InterfaceText("Hadith tab, Your Summary")),
        AppTip(id: "hadith.ai", area: .hadith, group: InterfaceText("YOUR SUMMARY"), systemImage: "sparkles",
               title: InterfaceText("Summaries, on your device"),
               detail: InterfaceText("A hadith's menu offers Summarize with AI, and search offers Ask AI about what you typed. Both run on the iPhone itself."),
               place: InterfaceText("Hadith reader"), isAvailable: { hasAppleIntelligence }),
    ]
    #else
    private static let hadith: [AppTip] = []
    #endif

    // MARK: Islam

    // Every app of the family has the Islam tab, so these always compile; the few that name the Quran
    // or the hadith say only what this app has.

    /// Ask AI's sources, which follow the same flags (`AskAIRetrieval.retrieve`).
    private static var askAISources: InterfaceText {
        #if HAS_QURAN && HAS_HADITH
        return InterfaceText("the Quran, the hadith collections, and the app's articles")
        #elseif HAS_QURAN
        return InterfaceText("the Quran and the app's articles")
        #elseif HAS_HADITH
        return InterfaceText("the hadith collections and the app's articles")
        #else
        return InterfaceText("the app's articles")
        #endif
    }

    private static var islamFontDetail: InterfaceText {
        let shared = InterfaceText("The duas, the dhikr, the 99 Names, and the alphabet share one Arabic font, chosen here.")
        #if HAS_QURAN && HAS_HADITH
        return InterfaceText.joined([shared, InterfaceText("The hadith books use this font too.")], separator: " ")
        #elseif HAS_QURAN
        return InterfaceText { "\(shared[$0]) The Quran keeps its own." }
        #elseif HAS_HADITH
        return InterfaceText.joined([shared, InterfaceText("The hadith books use this font too.")], separator: " ")
        #else
        return shared
        #endif
    }

    /// The journal gathers the notes left in the readers, so without one it holds your entries alone.
    private static var journalTitle: InterfaceText {
        #if HAS_QURAN || HAS_HADITH
        return InterfaceText("A journal that gathers your notes")
        #else
        return InterfaceText("A journal of your own")
        #endif
    }

    private static var journalDetail: InterfaceText {
        let rest = InterfaceText("Swipe an entry to favorite or delete it, and export everything as text from its menu.")
        #if HAS_QURAN && HAS_HADITH
        return InterfaceText { "The Islamic Journal collects the notes you leave on ayahs and hadiths beside your own entries. \(rest[$0])" }
        #elseif HAS_QURAN
        return InterfaceText { "The Islamic Journal collects the notes you leave on ayahs beside your own entries. \(rest[$0])" }
        #elseif HAS_HADITH
        return InterfaceText { "The Islamic Journal collects the notes you leave on hadiths beside your own entries. \(rest[$0])" }
        #else
        return InterfaceText { "The Islamic Journal keeps your own entries. \(rest[$0])" }
        #endif
    }

    private static let islam: [AppTip] = [
        AppTip(id: "islam.tasbih", area: .islam, group: InterfaceText("DHIKR AND DUA"), systemImage: "circles.hexagonpath.fill",
               title: InterfaceText("The whole card counts"),
               detail: InterfaceText("In the Tasbih Counter, tap anywhere on the counter card to count. Tap a dhikr in the list to count that one, and set the ring to complete every 33, 99, 100, 500, or 1,000."),
               place: InterfaceText("Islam tab, Tasbih Counter"), tour: true),
        AppTip(id: "islam.tasbihstats", area: .islam, group: InterfaceText("DHIKR AND DUA"), systemImage: "flame.fill",
               title: InterfaceText("Your dhikr adds up"),
               detail: InterfaceText("The Tasbih keeps today's count, your day streak, your best streak, and a lifetime total that resets and corrections never lower."),
               place: InterfaceText("Islam tab, Tasbih Counter")),
        AppTip(id: "islam.session", area: .islam, group: InterfaceText("DHIKR AND DUA"), systemImage: "play.rectangle.fill",
               title: InterfaceText("Guided dua sessions"),
               detail: InterfaceText("Start Session, at the top of a dua collection, walks its duas one at a time, full screen, with a ring you tap to count repetitions. It moves on when you reach your target and remembers where you stopped."),
               place: InterfaceText("Islam tab, Dua & Supplications"), tour: true),
        AppTip(id: "islam.listenall", area: .islam, group: InterfaceText("DHIKR AND DUA"), systemImage: "speaker.wave.2.fill",
               title: InterfaceText("Listen All"),
               detail: InterfaceText("In the duas and the dhikr, Listen All reads a whole section aloud in Arabic and highlights the line being read. For a better voice, download an Enhanced Arabic voice under Accessibility, Spoken Content, Voices in the iPhone's Settings."),
               place: InterfaceText("Islam tab, Duas and Dhikr")),
        AppTip(id: "islam.copyrows", area: .islam, group: InterfaceText("DHIKR AND DUA"), systemImage: "doc.on.doc",
               title: InterfaceText("Copy any part of a dua"),
               detail: InterfaceText("Touch and hold a dua or a dhikr to copy its Arabic, its transliteration, or its translation."),
               place: InterfaceText("Islam tab, Duas and Dhikr")),

        AppTip(id: "islam.letters", area: .islam, group: InterfaceText("LEARNING"), systemImage: "textformat.size.ar",
               title: InterfaceText("Hear every letter"),
               detail: InterfaceText("On a letter's page, tap a syllable and press play to hear it. Hide English, in the ⋯ menu, leaves only the Arabic, so the marks can be practiced without help."),
               place: InterfaceText("Islam tab, Arabic Alphabet"), destination: .islamPage(.alphabet), tour: true, beginner: true, short: InterfaceText("Every letter to hear, say and write.")),
        AppTip(id: "islam.letterfamilies", area: .islam, group: InterfaceText("LEARNING"), systemImage: "wind",
               title: InterfaceText("Group the alphabet by tajweed"),
               detail: InterfaceText("The sort beside the letters' title regroups them by where they are made, by a quality such as whistling (safeer) or breath (hams), or by the rule they trigger after a noon sakinah. Every family is named in Arabic and English, and a chip above the letters narrows the alphabet to one family."),
               place: InterfaceText("Islam tab, Arabic Alphabet")),
        AppTip(id: "islam.letterprofile", area: .islam, group: InterfaceText("LEARNING"), systemImage: "mouth",
               title: InterfaceText("Every letter's tajweed profile"),
               detail: InterfaceText("A letter's page lists where it is made, the qualities it is said with, and the rule it triggers after a noon sakinah, a meem sakinah and the definite article, each with an example from the Quran. The arrows beside the size slider step to the next letter without going back."),
               place: InterfaceText("Islam tab, Arabic Alphabet")),
        AppTip(id: "islam.letterquiz", area: .islam, group: InterfaceText("LEARNING"), systemImage: "checkmark.circle",
               title: InterfaceText("Sound-alike letters and a quiz"),
               // The quiz moved with the Reading Test to Arabic Practice (2026-12-01); the pairs stayed.
               detail: InterfaceText("Sound-Alikes, at the top of the alphabet, sets the pairs people mix up side by side with what separates them. The Letter Quiz, first on the Reading Test's page in Arabic Practice, asks ten questions a round: name a letter, read a joined form, place a letter in its family, or pick the letter you hear."),
               place: InterfaceText("Islam tab, Arabic Alphabet")),
        AppTip(id: "islam.readingtest", area: .islam, group: InterfaceText("LEARNING"), systemImage: "text.book.closed.fill",
               title: InterfaceText("A reading test, tier by tier"),
               detail: InterfaceText("Reading Test, the first page of Arabic Practice, climbs 21 tiers in the order a qaa'idah teaches reading: single letters, short vowels, long vowels, sukoon and shaddah, the marks of the mushaf, and last of all words printed with no tashkeel. Each tier tests reading, spelling and listening. The hint spaces a word out letter by letter, and Find My Level picks the tier to start on."),
               place: InterfaceText("Islam tab, Arabic Practice")),
        // The lessons ship with the Quran domain (the tab shows the course only when
        // `TajweedLessonsStore.isBundled`) and play their ayahs in your reciter: Al-Adhan has neither.
        AppTip(id: "islam.course", area: .islam, group: InterfaceText("LEARNING"), systemImage: "graduationcap.fill",
               title: InterfaceText("A tajweed course with quizzes"),
               detail: InterfaceText("The Tajweed Course runs from reading the letters to reading the mushaf. Each lesson gives the rule, its letters (tap one for its page), words to read aloud, example ayahs played in your own reciter, and a Check Yourself quiz. Mark lessons done, step through with the arrows at the top, and Continue picks up where you left off. Tajweed Foundations, beside it, keeps every rule on a page of its own to look up, and Tajweed Practice asks you about them all."),
               place: InterfaceText("Islam tab, Tajweed Course"), isAvailable: { shipsQuran }),
        AppTip(id: "islam.grammar", area: .islam, group: InterfaceText("LEARNING"), systemImage: "lightbulb.fill",
               title: InterfaceText("Three ways into the Quran's grammar"),
               detail: InterfaceText("Grammar Foundations explains each idea on one page, with a picture and a few ayahs. The Grammar Course teaches the same ideas in order, lesson by lesson. Grammar Practice only asks: a test for every chapter, and a drill for each skill."),
               place: InterfaceText("Islam tab, Grammar Foundations")),
        AppTip(id: "islam.slides", area: .islam, group: InterfaceText("LEARNING"), systemImage: "play.rectangle",
               title: InterfaceText("Show a page as slides"),
               detail: InterfaceText("On any page of Tajweed Foundations or Grammar Foundations, Show as Slides in the ⋯ menu fills the screen with one picture or ayah at a time, in larger type. Swipe or tap the arrows to move on, which makes it easy to show a student."),
               place: InterfaceText("Islam tab, Tajweed Foundations")),
        AppTip(id: "islam.names", area: .islam, group: InterfaceText("LEARNING"), systemImage: "signature",
               title: InterfaceText("A Name, full screen"),
               detail: InterfaceText("Tap a Name of Allah in the grid, or choose Full Screen from any row's menu, to fill the screen with it. Tap a name's number badge to favorite it, and the shuffle in the header to land on one at random."),
               place: InterfaceText("Islam tab, 99 Names of Allah"), tour: true),
        AppTip(id: "islam.pictures", area: .islam, group: InterfaceText("LEARNING"), systemImage: "chart.pie.fill",
               title: InterfaceText("See it drawn"),
               detail: InterfaceText("Most resources have an In Pictures row, with charts and drawings of what the page teaches and of your own practice. Touch a picture or slide across it to read any part, and tap where it says so to open that part."),
               place: InterfaceText("Islam tab, In Pictures")),
        AppTip(id: "islam.diagrams", area: .islam, group: InterfaceText("LEARNING"), systemImage: "arrow.up.left.and.arrow.down.right",
               title: InterfaceText("Tap any diagram"),
               detail: InterfaceText("The charts and photographs in the articles open full screen with a tap. Pinch to zoom, drag to move around, and tap twice to fit."),
               place: InterfaceText("Islam tab, articles")),
        AppTip(id: "islam.articles", area: .islam, group: InterfaceText("LEARNING"), systemImage: "doc.text.magnifyingglass",
               title: InterfaceText("Find within an article"),
               detail: InterfaceText("An article's search bar searches that article and scrolls to the match. Drag across any paragraph to select and copy part of it, and a touch and hold on a quotation copies it with its citation."),
               place: InterfaceText("Islam tab, articles"), tour: true),
        AppTip(id: "islam.askai", area: .islam, group: InterfaceText("LEARNING"), systemImage: "sparkles",
               title: InterfaceText("Ask AI, with its sources"),
               detail: InterfaceText { "Ask AI answers from \(askAISources[$0]), on your device. Every citation opens its source, and wording it could not verify is marked as such." },
               place: InterfaceText("Islam tab, Ask AI"), isAvailable: { hasAppleIntelligence }),

        AppTip(id: "islam.favorites", area: .islam, group: InterfaceText("THE ISLAM TAB"), systemImage: "star.fill",
               title: InterfaceText("Favorite a resource"),
               detail: InterfaceText("Swipe a resource right, or touch and hold its tile. Favorites gather in a section of their own at the top."),
               place: InterfaceText("Islam tab")),
        AppTip(id: "islam.reminder", area: .islam, group: InterfaceText("THE ISLAM TAB"), systemImage: "bookmark.fill",
               title: InterfaceText("Keep a Reminder of the Day"),
               detail: InterfaceText("Save keeps a Reminder of the Day, with its source, in Saved Reflections. The reminder is on the Today screen, which “Show All” beside TODAY at the top of the Islam tab opens."),
               place: InterfaceText("Islam tab, Today")),
        // Fajr comes from the app's own prayer calculation: Al-Quran has none, and its day turns
        // over at midnight whatever the switch says (`Settings.dailyFajr`).
        AppTip(id: "islam.fajr", area: .islam, group: InterfaceText("THE ISLAM TAB"), systemImage: "sunrise.fill",
               title: InterfaceText("Days that begin at Fajr"),
               detail: InterfaceText("Turn Over at Fajr changes every daily feature at Fajr rather than at midnight, so the day begins with the prayer."),
               place: InterfaceText("Islam Settings, Libraries"), destination: .islamPage(.libraries), card: (InterfaceText("Days Begin at Fajr"), InterfaceText("Every daily feature turns over with the prayer, not at midnight.")), isAvailable: { shipsPrayerTimes }),
        AppTip(id: "islam.font", area: .islam, group: InterfaceText("THE ISLAM TAB"), systemImage: NewerSymbol.named("textformat.ar"),
               title: InterfaceText("One Arabic font for everything else"),
               detail: islamFontDetail,
               place: InterfaceText("Islam Settings, Arabic Text"), destination: .islamPage(.arabicText)),

        AppTip(id: "islam.zakah", area: .islam, group: InterfaceText("CALCULATORS AND TOOLS"), systemImage: "percent",
               title: InterfaceText("Zakah, on either calendar"),
               detail: InterfaceText("The Zakah Calculator works on a lunar year at 2.5% or a solar year at 2.577%. The small information buttons beside its fields open the scholarly detail behind each rule, and a touch and hold on the result copies it."),
               place: InterfaceText("Islam tab, Zakah Calculator")),
        AppTip(id: "islam.inheritance", area: .islam, group: InterfaceText("CALCULATORS AND TOOLS"), systemImage: "divide.circle.fill",
               title: InterfaceText("Inheritance, exactly"),
               detail: InterfaceText("The Inheritance Calculator works in exact fractions, applies \u{2018}awl and radd where the shares call for them, and names each relative who is present but does not inherit, with the reason."),
               place: InterfaceText("Islam tab, Inheritance Calculator")),
        AppTip(id: "islam.familytree", area: .islam, group: InterfaceText("CALCULATORS AND TOOLS"), systemImage: "person.3.fill",
               title: InterfaceText("Try a family on the tree"),
               detail: InterfaceText("Inheritance in Pictures has a family tree: tap a relative to add one, tap again for another, and the estate divides itself each time, with the reason under it."),
               place: InterfaceText("Islam tab, Inheritance Calculator")),
        AppTip(id: "islam.journal", area: .islam, group: InterfaceText("CALCULATORS AND TOOLS"), systemImage: "square.and.pencil",
               title: journalTitle,
               detail: journalDetail,
               place: InterfaceText("Islam tab, Islamic Journal")),
        AppTip(id: "islam.converter", area: .islam, group: InterfaceText("CALCULATORS AND TOOLS"), systemImage: "calendar",
               title: InterfaceText("Copy a converted date"),
               detail: InterfaceText("In the Hijri Date Converter, touch and hold either date to copy it."),
               place: InterfaceText("Islam tab, Hijri Date Converter")),
        AppTip(id: "islam.locators", area: .islam, group: InterfaceText("CALCULATORS AND TOOLS"), systemImage: "mappin.and.ellipse",
               title: InterfaceText("Mosques and halal food around you"),
               detail: InterfaceText("The Masjid Locator and the Halal Food Locator search near you, or wherever you move the map with Search This Area. Tap a result for directions in Maps, and touch and hold it to copy its name or address."),
               place: InterfaceText("Islam tab, Masjid Locator and Halal Food Locator")),
        AppTip(id: "islam.radar", area: .islam, group: InterfaceText("CALCULATORS AND TOOLS"), systemImage: "scope",
               title: InterfaceText("Which way, and how many steps"),
               detail: InterfaceText("The round button above a locator's results places each one around you by its direction and distance. Choose one to see the walk to it in steps and minutes."),
               place: InterfaceText("Islam tab, Masjid Locator and Halal Food Locator")),
        AppTip(id: "islam.kaaba3d", area: .islam, group: InterfaceText("CALCULATORS AND TOOLS"), systemImage: "cube",
               title: InterfaceText("Turn the three mosques over"),
               detail: InterfaceText("Kaaba in 3D, Prophet's Mosque in 3D and Al-Aqsa in 3D are each built to their measurements. Drag to turn one, pinch to come closer, and tap a name to read what that place is and where it is reported. See It in Your Room stands it on your table or your floor, and the Kaaba at its true size."),
               place: InterfaceText("Islam tab, Kaaba in 3D and the two beside it"), isAvailable: { ARExperienceKind.kaaba.isOffered }),
        AppTip(id: "islam.hajj3d", area: .islam, group: InterfaceText("CALCULATORS AND TOOLS"), systemImage: "map",
               title: InterfaceText("Follow the Hajj across the land"),
               detail: InterfaceText("Hajj Map in 3D is the real ground from Makkah to Arafah, mountains and all. The arrows go through the days from the 8th to the 13th, light the way walked on each, and say what is done there. Tap a name to read about a place, or lay the whole map on your table."),
               place: InterfaceText("Islam tab, Hajj Map in 3D"), isAvailable: { ARExperienceKind.kaaba.isOffered }),
        AppTip(id: "islam.wallpapermaker", area: .islam, group: InterfaceText("CALCULATORS AND TOOLS"), systemImage: "photo.on.rectangle.angled",
               title: InterfaceText("Make a wallpaper"),
               detail: InterfaceText("Make Your Own, at the top of Islamic Wallpapers, draws a pattern in the colors you pick, with words from the Quran or a dhikr on it if you like. Adjust changes its size and its lines, and Surprise Me picks for you."),
               place: InterfaceText("Islam tab, Islamic Wallpapers")),
        AppTip(id: "islam.wallpapers", area: .islam, group: InterfaceText("CALCULATORS AND TOOLS"), systemImage: "photo.on.rectangle",
               title: InterfaceText("Save a wallpaper"),
               detail: InterfaceText("Touch and hold a wallpaper for Save to Photos and Copy Image."),
               place: InterfaceText("Islam tab, Islamic Wallpapers")),
    ]

    // MARK: The app

    private static let general: [AppTip] = generalLead + backupTips + generalTrail

    // Tips about the whole app that name a tab: each app names only its own.

    /// Prayer Calculation is a prayer-times feature, so the tip ships only where it does (`shipsPrayerTimes`).
    private static var advancedDetail: InterfaceText {
        InterfaceText("Prayer Calculation keeps its fine-tuning (custom angles, the high latitude rule) behind Show Advanced Settings, at its foot. Every other screen shows everything it has, with the rarely needed parts one door down. A search result or a tip marked Advanced turns the switch on for you.")
    }

    /// The tabs with a Need a Hand? capsule (`TabHelpCapsules`, HelpDoors.swift), in tab-bar order.
    private static var helpDoorsPlace: InterfaceText {
        #if HAS_ADHAN && HAS_QURAN && HAS_HADITH
        return InterfaceText("Adhan, Quran, Hadith and Islam tabs")
        #elseif HAS_ADHAN && HAS_QURAN
        return InterfaceText("Adhan, Quran and Islam tabs")
        #elseif HAS_ADHAN
        return InterfaceText("Adhan and Islam tabs")
        #elseif HAS_QURAN
        return InterfaceText("Quran and Islam tabs")
        #else
        return InterfaceText("Islam tab")
        #endif
    }

    private static var helpDoorsDetail: InterfaceText {
        #if HAS_ADHAN && HAS_QURAN && HAS_HADITH
        let examples = InterfaceText("Need Help Praying? on the prayer times opens Nagging Mode, Need Help Reading? on the Quran answers with Arabic Beginner Mode, and Reading in One Language? on the hadith picks the Arabic, the English or both.")
        #elseif HAS_ADHAN
        let examples = InterfaceText("Need Help Praying? on the prayer times opens Nagging Mode.")
        #elseif HAS_QURAN
        let examples = InterfaceText("Need Help Reading? on the Quran answers with Arabic Beginner Mode.")
        #else
        let examples = InterfaceText(display: "", english: "")
        #endif
        return InterfaceText.joined([
            InterfaceText("Need a Hand? is among the buttons at the top of each tab until you first open it, then in the tab's ⋯ menu: questions with the settings that answer them, then the tab's unique and beginner features."),
            examples,
            InterfaceText("Hold a question for a quick switch."),
        ], separator: " ")
    }

    /// The in-place pinch (`RowZoomPinch`, 2026-11-01): on an ayah row, and on a hadith row where the app
    /// has hadith.
    private static var pinchZoomDetail: InterfaceText {
        #if HAS_HADITH
        return InterfaceText("Spread two fingers on an ayah in the list reader, or on a hadith, and that one grows in place, up to three times its size; pinch back in to return it to the reader's size. The zoom lasts while the screen is open. The page reader zooms the whole page the same way.")
        #else
        return InterfaceText("Spread two fingers on an ayah in the list reader and that one grows in place, up to three times its size; pinch back in to return it to the reader's size. The zoom lasts while the screen is open. The page reader zooms the whole page the same way.")
        #endif
    }

    /// The tabs whose ⋯ menu answers a hold (`TabMoreMenu(hold:)`); the Adhan tab's does not. A hold and
    /// not a double tap since 2026-10-26: the double tap made every plain tap wait (see `ShortcutMenu`).
    private static var menuShortcutDetail: InterfaceText {
        #if HAS_QURAN && HAS_HADITH
        let tabs = InterfaceText("the Quran, Hadith, Islam, and Settings tabs")
        #elseif HAS_QURAN
        let tabs = InterfaceText("the Quran, Islam, and Settings tabs")
        #else
        let tabs = InterfaceText("the Islam and Settings tabs")
        #endif
        return InterfaceText { "Touch and hold the ⋯ menu at the top of \(tabs[$0]) to switch between the grid and the list without opening it. A single tap opens the whole menu at once." }
    }

    private static let generalLead: [AppTip] = [
        AppTip(id: "app.advanced", area: .app, group: InterfaceText("FINDING THINGS"), systemImage: "slider.horizontal.3",
               title: InterfaceText("Simple until you ask for more"),
               detail: advancedDetail,
               place: InterfaceText("Prayer Calculation"), isAvailable: { shipsPrayerTimes }),

        AppTip(id: "app.search", area: .app, group: InterfaceText("FINDING THINGS"), systemImage: "magnifyingglass",
               title: InterfaceText("Search every setting"),
               detail: InterfaceText("The search bar at the foot of Settings finds any setting, and matches by meaning too: try \u{201C}make text bigger\u{201D}. Every settings page has a search bar of its own as well."),
               place: InterfaceText("Settings tab"), tour: true),
        AppTip(id: "app.headers", area: .app, group: InterfaceText("FINDING THINGS"), systemImage: "shuffle",
               title: InterfaceText("Headers that do things"),
               detail: InterfaceText("Section headers across the app carry small controls: a shuffle that opens something at random, and a chevron that folds the section away."),
               place: InterfaceText("Everywhere"), tour: true),
        AppTip(id: "app.hold", area: .app, group: InterfaceText("FINDING THINGS"), systemImage: "hand.tap.fill",
               title: InterfaceText("Touch and hold is worth trying"),
               detail: InterfaceText("Most rows, cards, tiles, and images answer a touch and hold with a menu: Copy, Share, Favorite, Full Screen, or Scroll To."),
               place: InterfaceText("Everywhere"), tour: true),
        AppTip(id: "app.menushortcuts", area: .app, group: InterfaceText("FINDING THINGS"), systemImage: "ellipsis.circle.fill",
               title: InterfaceText("Hold the ⋯ menu"),
               detail: menuShortcutDetail,
               place: InterfaceText("The ⋯ menu at the top of a tab"), isAvailable: { hasMenuShortcuts }),

        AppTip(id: "app.progress", area: .app, group: InterfaceText("YOU"), systemImage: "chart.line.uptrend.xyaxis",
               title: InterfaceText("Your Progress"),
               detail: InterfaceText("Your prayers, reading, dhikr, and badges in one place. Streaks forgive one missed day a month, and reading on your Apple Watch counts once it syncs. Tap a badge for what it took to earn."),
               place: InterfaceText("Settings tab, Your Progress"), tour: true),
        AppTip(id: "app.numbers", area: .app, group: InterfaceText("YOU"), systemImage: "chart.bar.xaxis",
               title: InterfaceText("Your Stats"),
               detail: InterfaceText("Your year in squares and by the moon, your days against the sky, your prayers as a wheel and as moons, the pages you have read and more, drawn from what you do in the app. Slide a finger across any picture to read it, and tap a day to see all of it. What Is Recorded at the bottom turns it off."),
               place: InterfaceText("Settings tab, Your Stats"), destination: .youInNumbers),
        AppTip(id: "app.aboutyou", area: .app, group: InterfaceText("YOU"), systemImage: "person.crop.circle.fill",
               title: InterfaceText("Tell the app who you are"),
               detail: InterfaceText("About You remembers whether you grew up Muslim, embraced Islam, are just getting started, or are learning about Islam, and tailors the Start Here guide on the Islam tab. Replay the Welcome Tutorial, on the same page, walks the welcome again."),
               place: InterfaceText("Settings tab, About You"), destination: .aboutYou, beginner: true, short: InterfaceText("A Start Here guide, tailored to you.")),
    ]

    // iCloud Backup's tips, Al-Islam's alone (`HAS_ICLOUD_BACKUP`; the companion apps never receive the
    // backup). Their own list, between About You and Reset, where they always stood.
    #if HAS_ICLOUD_BACKUP
    private static let backupTips: [AppTip] = [
        AppTip(id: "app.icloud", area: .app, group: InterfaceText("YOU"), systemImage: "icloud.fill",
               title: InterfaceText("The same on your iPhone, iPad, and Mac"),
               detail: InterfaceText("Turn on Sync with iCloud and your bookmarks, prayer tracker, khatm, tasbih counts, journal and settings stay in your private iCloud, the same on every device that shares the backup. Text sizes and notifications stay with each device, your location is never included, and a family on one account can each keep a backup of their own."),
               place: InterfaceText("Settings tab, iCloud"), destination: .cloudBackup),
        AppTip(id: "app.icloudIncluded", area: .app, group: InterfaceText("YOU"), systemImage: "list.bullet.rectangle.fill",
               title: InterfaceText("See exactly what a backup holds"),
               detail: InterfaceText("What's Included, under More Options on the iCloud page, lists every kind of thing a backup of this iPhone carries right now, with counts and the size, and everything a backup never includes. Every restore shows the same categories side by side, here against the backup, before you choose Replace or Merge."),
               place: InterfaceText("Settings tab, iCloud, More Options"), destination: .cloudBackupMore),
        AppTip(id: "app.backupFile", area: .app, group: InterfaceText("YOU"), systemImage: "square.and.arrow.up",
               title: InterfaceText("Keep a backup as a file"),
               detail: InterfaceText("Export a Backup File writes the same backup to a file you keep yourself: AirDrop it to a family member's iPhone or save it in Files. Restore from a File reads one back. No iCloud needed on either side."),
               place: InterfaceText("Settings tab, iCloud, More Options"), destination: .cloudBackupMore),
    ]
    #else
    private static let backupTips: [AppTip] = []
    #endif

    /// Reset's tip names the iCloud claim a keep-content reset spares only where there is one.
    private static var resetTipDetail: InterfaceText {
        #if HAS_ICLOUD_BACKUP
        return InterfaceText("Reset All Settings offers two choices: put every option back and keep your bookmarks, favorites, progress and this iPhone's iCloud backup, or erase everything. Both say exactly what they keep and what they remove.")
        #else
        return InterfaceText("Reset All Settings offers two choices: put every option back and keep your bookmarks, favorites and progress, or erase everything. Both say exactly what they keep and what they remove.")
        #endif
    }

    private static let generalTrail: [AppTip] = [
        AppTip(id: "app.reset", area: .app, group: InterfaceText("YOU"), systemImage: "arrow.counterclockwise",
               title: InterfaceText("Reset without losing anything"),
               detail: resetTipDetail,
               place: InterfaceText("Settings tab"), destination: .reset),

        AppTip(id: "app.themes", area: .app, group: InterfaceText("HOW IT LOOKS"), systemImage: "paintpalette.fill",
               title: InterfaceText("Reading themes"),
               detail: InterfaceText("Beyond light and dark there are Gray and Sepia themes, and under Custom Colors a background color of your own, with any accent color to match. Multicolor, the default, gives each tab a color of its own."),
               place: InterfaceText("Settings tab, Appearance"), destination: .appearance, card: (InterfaceText("Reading Themes"), InterfaceText("Gray, Sepia, or a background color of your own."))),
        AppTip(id: "app.classic", area: .app, group: InterfaceText("HOW IT LOOKS"), systemImage: "square.on.square",
               title: InterfaceText("Show Liquid Glass"),
               detail: InterfaceText("Turn Show Liquid Glass off for the Classic Look: a faster app that is easier on the battery, and it can turn itself off in Low Power Mode. The tab bar, navigation bars, sheets, and the search field are drawn by iOS and keep their glass either way."),
               place: InterfaceText("Settings tab, Appearance, Look and Feel"), destination: .appearancePage(.lookAndFeel), isAvailable: { hasLiquidGlass }),
        AppTip(id: "app.glow", area: .app, group: InterfaceText("HOW IT LOOKS"), systemImage: "sun.haze.fill",
               title: InterfaceText("The glow at the top"),
               detail: InterfaceText("Top Accent Glow washes the top of each screen in its color, and turning it off gives a flat background. With one color for the whole app, Al-Islam Glow makes it yellow and green instead."),
               place: InterfaceText("Settings tab, Appearance, Custom Colors"), destination: .appearancePage(.customColors)),
        AppTip(id: "app.launchtab", area: .app, group: InterfaceText("HOW IT LOOKS"), systemImage: "rectangle.portrait.and.arrow.forward",
               title: InterfaceText("Choose the tab the app opens on"),
               detail: InterfaceText("Open the App On picks where the app lands: Adhan, Quran, Hadith, or Islam. A notification or a reminder you tap still opens where it points."),
               place: InterfaceText("Settings tab, Appearance, Look and Feel"), destination: .appearancePage(.lookAndFeel), isAvailable: { LaunchTab.isOffered }),
        AppTip(id: "app.helpdoors", area: .app, group: InterfaceText("HOW IT LOOKS"), systemImage: "questionmark.circle.fill",
               title: InterfaceText("A question on every tab"),
               detail: helpDoorsDetail,
               place: helpDoorsPlace, destination: .appearancePage(.lookAndFeel), beginner: true, short: InterfaceText("Questions, and the settings that answer them")),
    ]
}

// MARK: - The door on each settings page

/// "Tips & Tricks", the door on every settings page, with Unique Features and Beginner Features under
/// it since 2026-10-26 (`FeatureList`): the page's own tips, then the two settings lists every page
/// shares. `resolve` is the page's own search resolver, so a tip or a feature that opens one of that
/// page's screens pushes it directly instead of a second page root.
struct TipsSection: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let area: TipArea
    var resolve: (SettingsSearchEntry.Destination) -> AnyView? = { _ in nil }

    var body: some View {
        Section(header: Text("DISCOVER")) {
            // The tab's tutorial leads (TabTutorials.swift): the basics before what is easy to miss.
            if let tab = TutorialTab(tipsArea: area) {
                TutorialDoorRow(tab: tab)
            }

            NavigationLink(destination: LazyDestination { TipsView(area: area, resolve: resolve) }) {
                SettingsRowLabel(title: String(localized: "Tips & Tricks"), systemImage: "lightbulb.fill",
                                 subtitle: String(localized: "\(TipCatalog.tips(in: area).count) things that are easy to miss"),
                                 tint: area.tint)
            }
            .tint(settings.accentColor.color)

            // The lists span every area, so their chips wear the Settings tab's own colour, as the
            // root's All Tips & Tricks row does.
            ForEach(FeatureList.allCases) { list in
                NavigationLink(destination: LazyDestination { FeatureListView(list: list, resolve: resolve) }) {
                    SettingsRowLabel(title: list.title, systemImage: list.systemImage, subtitle: list.caption,
                                     tint: SettingsTint.appearance)
                }
                .tint(settings.accentColor.color)
            }
        }
    }
}

// MARK: - Help & Tips

extension TipArea {
    /// The tab whose Need a Hand? questions this area's Help & Tips page carries: the four tabs map
    /// across by name; Notifications and the app as a whole have no tab of their own, so nil.
    var helpDoorArea: HelpDoorArea? {
        HelpDoorArea(rawValue: rawValue)
    }
}

/// The last row of every area's settings page (Docs/Product/Settings Redesign Design.md, 2026-12-13):
/// one door to what DISCOVER and NEED A HAND? held there, which had taken about half of each page.
struct HelpAndTipsRow: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let area: TipArea
    var resolve: (SettingsSearchEntry.Destination) -> AnyView? = { _ in nil }

    var body: some View {
        Section {
            NavigationLink(destination: LazyDestination { HelpAndTipsView(area: area, resolve: resolve) }) {
                SettingsRowLabel(title: String(localized: "Help & Tips"), systemImage: "questionmark.circle.fill",
                                 subtitle: area.helpDoorArea == nil
                                    ? String(localized: "Tips and the feature lists")
                                    : String(localized: "The tutorial, tips and quick answers"),
                                 tint: area.tint)
            }
            .tint(settings.accentColor.color)
        }
    }
}

/// An area's Help & Tips page: its DISCOVER section (the tutorial, its tips, the two feature lists),
/// then its tab's NEED A HAND? questions with their switch, exactly as they stood on the page.
struct HelpAndTipsView: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let area: TipArea
    var resolve: (SettingsSearchEntry.Destination) -> AnyView? = { _ in nil }

    var body: some View {
        List {
            Group {
                TipsSection(area: area, resolve: resolve)
                if let doorArea = area.helpDoorArea {
                    HelpDoorsSettingsSection(area: doorArea)
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("Help & Tips")
    }
}

// MARK: - Unique Features and Beginner Features

/// One of the two feature lists (`FeatureList`): every setting a tile with its picture and one line, which
/// opens the setting, in sections by the settings page that owns it. They were plain settings rows until
/// 2026-12-30 (Abu, of the welcome's tiles: "previews would make a huge difference"), and still are where a
/// tile cannot push. `resolve` is the opening page's own resolver, as `TipsView` takes it.
struct FeatureListView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let list: FeatureList
    var resolve: (SettingsSearchEntry.Destination) -> AnyView? = { _ in nil }

    /// The tile tapped, and its push. Several links in one List row would all open on any tap.
    @State private var opened: AppTip?

    private var canPushProgrammatically: Bool {
        if #available(iOS 16.0, *) { return true }
        return false
    }

    var body: some View {
        let groups = TipCatalog.areaGroups(list.tips)
        List {
            Group {
                ForEach(groups, id: \.area.id) { group in
                    Section(header: Text(group.area.title.localizedUppercase)) {
                        // A tip with nowhere to go has no row, and is left out HERE: a row that may
                        // be nothing is one the List has to build to count (see `OneRow`).
                        if canPushProgrammatically {
                            FeatureTileGrid(group.tips.filter { $0.destination != nil }) { tile(for: $0) }
                            .padding(.vertical, 1)
                            .listRowSeparator(.hidden)
                        } else {
                            ForEach(group.tips.paired { $0.destination }, id: \.item.id) { pair in
                                row(for: pair.item, destination: pair.found)
                            }
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .compactListSectionSpacing()
        .pushDestination(item: $opened) { tip in
            if let destination = tip.destination {
                page(for: tip, destination: destination)
            } else {
                EmptyDoor { opened = nil }
            }
        }
        .navigationTitle(list.title)
    }

    private func tile(for tip: AppTip) -> some View {
        Button {
            guard opened == nil else { return }
            settings.hapticFeedback()
            opened = tip
        } label: {
            FeatureTile(art: tip.art, symbol: tip.systemImage, tint: tip.area.tint, title: tip.tile.title, text: tip.tile.text)
                .contentSurface(clear: true, rectangle: true)
        }
        .buttonStyle(.plain)
    }

    private func page(for tip: AppTip, destination: SettingsSearchEntry.Destination) -> some View {
        Group {
            if let own = resolve(destination) {
                own
            } else {
                AnyView(SettingsSearchDestinationView.view(for: destination))
            }
        }
        .revealsAdvancedSettings(tip.advanced)
    }

    /// The card's short title where the tip has one (the tip's own is written for a list row with room
    /// to wrap), the place it is done as the caption, exactly the root's fallback rows.
    @ViewBuilder
    private func row(for tip: AppTip, destination: SettingsSearchEntry.Destination) -> some View {
        NavigationLink(destination: LazyDestination { page(for: tip, destination: destination) }) {
            SettingsRowLabel(title: tip.card?.title ?? tip.title, systemImage: tip.systemImage,
                             subtitle: tip.place,
                             tint: tip.area.tint)
        }
        .tint(settings.accentColor.color)
    }
}

// MARK: - The list

struct TipsView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let area: TipArea
    var resolve: (SettingsSearchEntry.Destination) -> AnyView? = { _ in nil }

    @State private var query = ""
    @State private var barsCollapsed = false
    @State private var showTour = false

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        let groups = TipCatalog.groups(in: area, matching: trimmedQuery)
        List {
            Group {
                if trimmedQuery.isEmpty, !TipCatalog.tour(in: area).isEmpty {
                    Section {
                        tourRow
                    }
                }

                if groups.isEmpty {
                    Section {
                        EmptyStateView("No tip here matches. Each settings page keeps its own list.", symbol: "magnifyingglass", size: .page)
                    }
                }

                ForEach(groups, id: \.title) { group in
                    Section(header: Text(group.title)) {
                        ForEach(group.tips) { tip in
                            row(for: tip)
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .compactListSectionSpacing()
        .collapseBarsOnScroll($barsCollapsed)
        .dismissKeyboardOnScroll()
        .adaptiveSafeArea(edge: .bottom) {
            VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                SearchBar(text: AppPerformance.shouldReduceAnimations ? $query : $query.animation(.easeInOut),
                          placeholder: String(localized: "Search these tips"))
                    .minimizedBarStyle(barsCollapsed)
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
            .padding(.horizontal, 24)
            .padding(.bottom, BottomBarCushion.standard)
            .background(Color.white.opacity(0.00001))
        }
        .navigationTitle(area.listTitle)
        .sheet(isPresented: $showTour) {
            // Full height, as the tabs' tutorials: at half a tip showed its picture and its title, never its words.
            TipsTourView(area: area)
                .smallMediumSheetPresentation(startLarge: true)
        }
        #if DEBUG
        // "-tipsTour": open the tour a moment after the list appears (a sheet cannot be tapped open
        // from a script without idb).
        .onAppear {
            guard ProcessInfo.processInfo.arguments.contains("-tipsTour") else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { showTour = true }
        }
        #endif
    }

    private var tourRow: some View {
        Button {
            settings.hapticFeedback()
            showTour = true
        } label: {
            HStack(spacing: 12) {
                AccentIconChip(systemImage: "play.fill", tint: area.tint, size: 36)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Take the Tour")
                        .font(.headline)
                        .foregroundColor(.primary)

                    Text("The \(TipCatalog.tour(in: area).count) worth knowing first, one at a time")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// A tip about a setting opens that setting; every other tip is plain text. ONE link per row,
    /// the row itself (two links in one List row both fire on any tap).
    @ViewBuilder
    private func row(for tip: AppTip) -> some View {
        // One view by its type, as a List row must be (see `OneRow`).
        OneRow {
            if let destination = tip.destination {
                NavigationLink(destination: LazyDestination {
                    Group {
                        if let own = resolve(destination) {
                            own
                        } else {
                            AnyView(SettingsSearchDestinationView.view(for: destination))
                        }
                    }
                    .revealsAdvancedSettings(tip.advanced)
                }) {
                    TipRow(tip: tip, showsAll: !trimmedQuery.isEmpty)
                }
                .tint(settings.accentColor.color)
            } else {
                TipRow(tip: tip, showsAll: !trimmedQuery.isEmpty)
            }
        }
    }
}

/// A tip: its picture where it has one, what it is in one sentence and where it is, with the rest behind Show More.
struct TipRow: View {
    @Environment(\.appearance) private var appearance

    let tip: AppTip
    /// While searching, the whole text: the word that matched may be in the part that is put away.
    var showsAll = false

    @State private var isOpen = false

    var body: some View {
        if let art = tip.art {
            VStack(alignment: .leading, spacing: 10) {
                FeaturePicture(art: art, tint: tip.area.tint, height: 92)
                words
            }
            .padding(.vertical, 6)
        } else {
            words.padding(.vertical, 4)
        }
    }

    private var words: some View {
        let parts = tip.parts
        return HStack(alignment: .top, spacing: 12) {
            AccentIconChip(systemImage: tip.systemImage, tint: tip.area.tint)

            VStack(alignment: .leading, spacing: 3) {
                Text(tip.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                text(showsAll ? tip.detail : parts.lead)
                    .opensBelow(isOpen && !showsAll, spacing: 4) { text(parts.rest) }

                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    // HStacks, not Labels: inside a List a Label's icon takes the row's full icon column,
                    // which left a 30 pt gap between a 10 pt pin and its text.
                    caption(tip.place, systemImage: "mappin.and.ellipse", color: .secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if !showsAll, !parts.rest.isEmpty { moreButton }
                }
                .padding(.top, 1)

                if tip.destination != nil {
                    caption(tip.advanced ? String(localized: "Opens the setting (Advanced Settings)") : String(localized: "Opens the setting"),
                            systemImage: "gearshape.fill", color: appearance.accent)
                }
            }
        }
    }

    private func text(_ string: String) -> some View {
        Text(string.localizedDigits)
            .font(.footnote)
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Its own button in a row that may itself open a setting, so `.borderless`.
    private var moreButton: some View {
        Button {
            Settings.shared.hapticFeedback()
            RowGrowth.toggle { isOpen.toggle() }
        } label: {
            HStack(spacing: 4) {
                Text(isOpen ? "Show Less" : "Show More")
                Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                    .font(.caption2.weight(.bold))
                    .imageScale(.small)
            }
            .font(.caption.weight(.semibold))
            .foregroundColor(appearance.accent)
            .fixedSize()
            .padding(.leading, 16)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        // A finger's height to touch, a line's height in the row.
        .padding(.vertical, -14)
    }

    private func caption(_ text: String, systemImage: String, color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Image(systemName: systemImage)
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption2.weight(.medium))
        .foregroundColor(color)
    }
}

// MARK: - The tour

/// The tour: an area's `tour` tips as cards to swipe through, one idea to a card. The pager and the
/// card are shared with the tab tutorials (TabTutorials.swift), so the two tours look and act alike.
struct TipsTourView: View {
    @Environment(\.dismiss) private var dismiss

    let area: TipArea
    /// A hand-picked set in place of the area's own cards (the spotlight tips, for one).
    var tips: [AppTip]? = nil
    /// A title of its own, when the cards are not one area's ("Only in Al-Islam").
    var title: String? = nil

    private var cards: [AppTip] { tips ?? TipCatalog.tour(in: area) }

    var body: some View {
        let cards = cards
        SheetNavigationContainer {
            TourPager(ids: cards.map(\.id), onFinish: { dismiss() }) { index in
                let tip = cards[index]
                TourCard(systemImage: tip.systemImage, tint: tip.area.tint,
                         index: index, count: cards.count, title: tip.title, detail: tip.detail,
                         place: InterfaceText(display: tip.place, english: tip.english.place), art: tip.art)
            }
            .navigationTitle(title ?? area.tourTitle)
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
        }
    }
}

/// The page-style pager both tours swipe through: the cards, the dots under them, and Next, which
/// reads Finish on the last card. `ids` names the cards, so a card keeps its identity as the set
/// changes; `initialPage` lets a DEBUG launch open on a given card for a screenshot.
struct TourPager<Card: View>: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared

    let ids: [String]
    let onFinish: () -> Void
    @ViewBuilder let card: (Int) -> Card

    @State private var page: Int

    init(ids: [String], initialPage: Int = 0, onFinish: @escaping () -> Void, @ViewBuilder card: @escaping (Int) -> Card) {
        self.ids = ids
        self.onFinish = onFinish
        self.card = card
        _page = State(initialValue: min(max(initialPage, 0), max(ids.count - 1, 0)))
    }

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                ForEach(Array(ids.enumerated()), id: \.element) { index, _ in
                    card(index)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            // A "Show me" trip can take a card away (Show Sky turned off hides the sky's): the page
            // stays on a card that exists, or no dot would be lit and the pager would show nothing.
            .onChange(of: ids) { ids in
                page = min(page, max(ids.count - 1, 0))
            }

            footer
                .padding(.horizontal, 20)
                // Clear of the card's words, which scroll up to here at the large text sizes.
                .padding(.top, 12)
                .padding(.bottom, 20)
        }
    }

    private var footer: some View {
        VStack(spacing: 14) {
            HStack(spacing: 6) {
                ForEach(ids.indices, id: \.self) { index in
                    Capsule()
                        .fill(index == page ? settings.accentColor.color : Color.secondary.opacity(0.3))
                        .frame(width: index == page ? 18 : 6, height: 6)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: page)
            .accessibilityHidden(true)

            Button {
                settings.hapticFeedback()
                if page < ids.count - 1 {
                    withAnimation(.easeInOut) { page += 1 }
                } else {
                    onFinish()
                }
            } label: {
                Text(page < ids.count - 1 ? String(localized: "Next") : String(localized: "Finish"))
                    .font(.headline)
            }
            .buttonStyle(.glassAction)
        }
    }
}

/// One card of a tour: the icon chip, "N of M", the title, the detail, where it is done, an optional
/// line of live state (the tutorial's home city), and up to two buttons that open the real thing.
struct TourCard: View {
    struct Action: Identifiable {
        let id: String
        let title: String
        let systemImage: String
        let perform: () -> Void
    }

    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let systemImage: String
    let tint: Color
    let index: Int
    let count: Int
    let title: String
    let detail: String
    let place: InterfaceText
    /// What the card is about, drawn: it leads the card, and the phone that says where stands small beside the place.
    var art: FeatureArt? = nil
    /// The part of that page the card is about, for its picture.
    var spot: PlacePicture.Spot? = nil
    var status: AnyView? = nil
    var actions: [Action] = []

    var body: some View {
        // At the accessibility sizes a card runs past the screen, its buttons below the fold: the
        // indicator says there is more to scroll to.
        ScrollView(showsIndicators: dynamicTypeSize.isAccessibilitySize) {
            VStack(spacing: 18) {
                // Where it is, drawn, with the card's own symbol standing on its edge; the symbol alone where
                // the place is no screen of the app.
                if let art {
                    FeaturePicture(art: art, tint: tint, height: 146)
                        .padding(.top, 14)
                } else if let picture = PlacePicture(place: place, spot: spot, symbol: systemImage, tint: tint) {
                    picture
                        // Low enough that the phone's own tab bar shows whole above the symbol.
                        .padding(.bottom, 46)
                        .overlay(alignment: .bottom) { AccentIconChip(systemImage: systemImage, tint: tint, size: 56) }
                        .padding(.top, 14)
                } else {
                    AccentIconChip(systemImage: systemImage, tint: tint, size: 92)
                        .padding(.top, 28)
                }

                Text("\(index + 1) of \(count)")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.secondary)

                Text(title)
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Text(detail.localizedDigits)
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                if art != nil, let picture = PlacePicture(place: place, spot: spot, symbol: systemImage, tint: tint, scale: 0.46) {
                    whereItIs(picture)
                } else {
                    Label(place.display, systemImage: "mappin.and.ellipse")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(appearance.accent)
                        .padding(.vertical, 7)
                        .padding(.horizontal, 12)
                        .background(ChipShape(.footnote).fill(appearance.accent.opacity(0.12)))
                }

                if let status {
                    status
                }

                if !actions.isEmpty {
                    VStack(spacing: 10) {
                        ForEach(actions) { action in
                            Button {
                                Settings.shared.hapticFeedback()
                                action.perform()
                            } label: {
                                Label(action.title, systemImage: action.systemImage)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .buttonStyle(.cardButton(hugs: true))
                        }
                    }
                    .padding(.top, 2)
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 24)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
    }

    /// The page it is on as a small phone, its part ringed, and the way there in words; one over the other at the
    /// accessibility sizes.
    private func whereItIs(_ picture: PlacePicture) -> some View {
        let words = VStack(alignment: .leading, spacing: 3) {
            Text("Where to find it")
                .font(.caption.weight(.semibold))
                .foregroundColor(.secondary)
            Text(place.display)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.primary)
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 12) { picture; words }
            } else {
                HStack(spacing: 14) { picture; words }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.primary.opacity(0.05)))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Every area, from the Settings tab

/// "All Tips & Tricks": the six lists behind one door, for the Settings tab's own root.
struct TipsHubView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @State private var query = ""
    @State private var barsCollapsed = false
    /// The spotlight card tapped, and its push: non-nil while its page is pushing or pushed.
    @State private var openedTip: AppTip?

    /// `pushDestination` needs iOS 16; iOS 15 draws the cards as rows of links instead.
    private var canPushProgrammatically: Bool {
        if #available(iOS 16.0, *) { return true }
        return false
    }

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        // Searching the hub looks inside all six areas at once (`TipCatalog.areaMatches`): this screen
        // is the door everyone arrives at from the Settings tab, and a half-remembered tip should not
        // need you to guess which page owns it first. With the field empty the hub is unchanged - the
        // six area rows, as before.
        let matches = TipCatalog.areaMatches(matching: trimmedQuery)
        List {
            Group {
                if trimmedQuery.isEmpty {
                    SettingsSpotlightSection(rows: !canPushProgrammatically) { tip in
                        guard tip.destination != nil, openedTip == nil else { return }
                        openedTip = tip
                    }

                    Section(footer: Text("Each settings page has its own list too, under Help & Tips, and every list has a tour.")) {
                        ForEach(TipArea.offered) { area in
                            NavigationLink(destination: LazyDestination { TipsView(area: area) }) {
                                SettingsRowLabel(title: area.title, systemImage: area.systemImage,
                                                 subtitle: TipCatalog.tips(in: area).first?.title,
                                                 tint: area.tint,
                                                 value: "\(TipCatalog.tips(in: area).count)".localizedDigits)
                            }
                            .tint(settings.accentColor.color)
                        }
                    }
                } else if matches.isEmpty {
                    Section {
                        EmptyStateView("No tip matches. Try a word from what you are looking for, like \(TipCatalog.searchHint).", symbol: "magnifyingglass", size: .page)
                    }
                } else {
                    // A section per area, so a result always says WHICH settings page it belongs to -
                    // the header is the only thing that places it, since the rows come from all six.
                    ForEach(matches, id: \.area.id) { match in
                        Section(header: Text(match.area.title.localizedUppercase)) {
                            ForEach(match.tips) { tip in
                                TipRow(tip: tip, showsAll: true)
                            }
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .compactListSectionSpacing()
        .collapseBarsOnScroll($barsCollapsed)
        .dismissKeyboardOnScroll()
        .adaptiveSafeArea(edge: .bottom) {
            VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                SearchBar(text: AppPerformance.shouldReduceAnimations ? $query : $query.animation(.easeInOut),
                          placeholder: String(localized: "Search every tip"))
                    .minimizedBarStyle(barsCollapsed)
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
            .padding(.horizontal, 24)
            .padding(.bottom, BottomBarCushion.standard)
            .background(Color.white.opacity(0.00001))
        }
        // A card without a destination is never raised (above), so the empty branch is the floor
        // `EmptyDoor` is everywhere: it closes rather than leaving a blank page.
        .pushDestination(item: $openedTip) { tip in
            if let destination = tip.destination {
                SettingsSearchDestinationView.view(for: destination)
                    .revealsAdvancedSettings(tip.advanced)
            } else {
                EmptyDoor { openedTip = nil }
            }
        }
        .navigationTitle("Tips & Tricks")
    }
}

// MARK: - Front and center: the Settings tab's featured settings

/// The app's unusual SETTINGS, as cards at the top of the Settings tab, each opening the screen that
/// owns it. These were the hardest things in the app to find: Nagging Mode sat three pushes deep, the
/// tracker's pause lives on a history page, Highlight Themes behind a row named MORE.
///
/// The cards are Buttons feeding ONE destination, never a link apiece: several NavigationLinks inside
/// one List row all fire on any tap (see `one-link-per-list-row`). That is a `pushDestination` on the
/// Tips & Tricks page's list. Only iOS 15, which has none, takes `rows: true`: the same tips as
/// ordinary rows. They led the Settings home from 2026-09-20 until 2026-12-13, when the home became
/// three short cards of doors and they moved to the head of the page its Tips & Tricks row opens.
struct SettingsSpotlightSection: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// True for the fallback shape: one settings row per tip.
    let rows: Bool
    /// Opens a card: the page's one push.
    var open: (AppTip) -> Void = { _ in }

    var body: some View {
        let tips = TipCatalog.spotlight
        Section(header: Text("ONLY IN \(AppIdentifiers.displayName.localizedUppercase)")) {
            if rows {
                // A tip with nowhere to go is left out before the ForEach (see `OneRow`).
                ForEach(tips.paired { $0.destination }, id: \.item.id) { pair in
                    let tip = pair.item
                    let destination = pair.found
                    NavigationLink(destination: LazyDestination {
                        SettingsSearchDestinationView.view(for: destination)
                            .revealsAdvancedSettings(tip.advanced)
                    }) {
                        // The card's short title: the tip's own is written for a list row with
                        // room to wrap, and truncated in these rows when the iPad sidebar still
                        // used them ("Traveling mode turns its...").
                        SettingsRowLabel(title: tip.card?.title ?? tip.title, systemImage: tip.systemImage,
                                         subtitle: tip.place,
                                         tint: tip.area.tint)
                    }
                    .tint(settings.accentColor.color)
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 10) {
                        ForEach(tips) { tip in
                            Button {
                                settings.hapticFeedback()
                                open(tip)
                            } label: {
                                SpotlightCard(tip: tip)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    // Every card the tallest card's height.
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 2)
                }
                // Edge to edge inside the section's card, so the strip scrolls under its corners
                // instead of stopping short of them.
                .listRowInsets(EdgeInsets(top: 12, leading: 0, bottom: 12, trailing: 0))
            }
        }
    }
}

// MARK: - Settings-search entries (kept in THIS file, next to the screens they describe)
extension SettingsSearchEntry {
    private static let tipKeywords = "tips tricks hidden features gestures shortcuts tutorial tour how to help discover easy to miss did you know"

    /// The two feature lists, found by what they are for (a new Muslim, what only this app has).
    static let featureListEntries: [SettingsSearchEntry] = [
        .init(title: "Unique Features", path: "Settings", keywords: tipKeywords + " only in al-islam exclusive special unusual what makes different spotlight cards", destination: .featureList(.unique)),
        .init(title: "Beginner Features", path: "Settings", keywords: tipKeywords + " new muslim convert revert beginner learner learning arabic start here simple mode transliteration", destination: .featureList(.beginner)),
    ]

    static let tipsEntries: [SettingsSearchEntry] = [
        .init(title: "Tips & Tricks", path: "Settings", keywords: tipKeywords, destination: .tips(nil)),
        .init(title: "Prayer Times Tips & Tricks", path: "Prayer Settings", keywords: tipKeywords + " adhan sky qibla tracker control center", destination: .tips(.adhan)),
        .init(title: "Notification Tips & Tricks", path: "Notifications", keywords: tipKeywords + " adhan nagging lock screen", destination: .tips(.notifications)),
        .init(title: "Quran Tips & Tricks", path: "Quran Settings", keywords: tipKeywords + " reader mushaf tajweed word search test mode planner revision history", destination: .tips(.quran)),
        .init(title: "Hadith Tips & Tricks", path: "Hadith Settings", keywords: tipKeywords + " bookmark search reference", destination: .tips(.hadith)),
        .init(title: "Islam Tips & Tricks", path: "Islam Settings", keywords: tipKeywords + " tasbih dua dhikr names alphabet masjid halal", destination: .tips(.islam)),
    ].filter { entry in
        // An area this app compiles out has no list to open (`TipArea.offered`).
        guard case .tips(let area?) = entry.destination else { return true }
        return TipArea.offered.contains(area)
    }
}

private struct SpotlightCard: View {
    /// The card's own curve, which a selection ring drawn on it must follow.
    static let cornerRadius: CGFloat = 18

    let tip: AppTip

    /// The card widens with the text (short of the screen, so the next one still peeks in) and is as tall as its words
    /// ask: a fixed 164 x 176 cut them (Abu, 2026-12-10: "it's chopped"). The strip evens the heights out.
    @ScaledMetric(relativeTo: .subheadline) private var scaledWidth: CGFloat = 176

    var body: some View {
        let tint = tip.area.tint
        let wash = [tint.opacity(0.16), tint.opacity(0.07)]
        let edge = [tint.opacity(0.28), tint.opacity(0.28)]
        VStack(alignment: .leading, spacing: 8) {
            if let art = tip.art {
                FeaturePicture(art: art, tint: tint, height: 70)
            } else {
                AccentIconChip(systemImage: tip.systemImage, tint: tint, size: 34)
            }

            Text(tip.card?.title ?? tip.title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            Text((tip.card?.pitch ?? tip.detail).localizedDigits)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)

            HStack(spacing: 3) {
                Text(tip.area.title)
                Image(systemName: "chevron.forward")
                    .font(.caption2.weight(.bold))
            }
            .font(.caption2.weight(.semibold))
            .foregroundColor(.secondary)
        }
        .padding(12)
        .frame(width: min(scaledWidth, 280), alignment: .topLeading)
        .frame(maxHeight: .infinity, alignment: .top)
        // The area's own colour as a wash, not glass: the cards sit on a list row, where clear glass
        // has nothing behind it to bend and showed no surface at all in the light themes.
        .background(
            RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                .fill(LinearGradient(colors: wash, startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                .strokeBorder(LinearGradient(colors: edge, startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous))
    }
}
#endif
