#if os(iOS)
import SwiftUI

// Qiraat Stats (Abu, 2026-12-15: "artwork and graphics and diagrams and charts for everything
// regarding qiraat"): the ten readings as pictures in four parts, the ten themselves, the words they read
// differently, the sounds that run through each, and how each counts the ayahs. The page is Hadith in
// Numbers' twin: chips in the hero, one part at a time, a door to the next at its foot, and every picture
// read under the finger and opening what it shows.
//
// Opened from the study doors (`QiraatStudyDoors`: The 10 Qiraat, the Explorer's foot, Preservation of the
// Quran) and from the foot of Quran Stats. The data is `QiraatNumbers.swift`; the pictures are in
// QiraatTenPictures, QiraatWordPictures and QiraatSoundPictures.

/// What a picture on the page opens.
enum QiraatNumbersDoor: Hashable {
    case imam(String)
    case narrator(String)
    /// The Explorer, every riwayah, at a place.
    case place(surah: Int, ayah: Int)
    /// The Explorer's Compare Two, at a place.
    case pair(String, String, surah: Int, ayah: Int)
    /// The places a figure counts, as a list (`QiraatPlaceListView`).
    case places(QiraatPlaceSet)
    /// How each text counts the surahs they count differently, opened on one of them.
    case surahCounts(Int?)

    init(_ spot: QiraatFlower.Spot) {
        switch spot {
        case let .imam(index): self = .imam(QiraatRoster.imams[index].id)
        case let .voice(index): self = .narrator(QiraatRoster.voices[index].tag)
        }
    }

    static func pair(_ a: String, _ b: String, at place: QiraatWordNumbers.Place?) -> QiraatNumbersDoor {
        .pair(a, b, surah: place?.surah ?? 1, ayah: place?.ayah ?? 4)
    }
}

/// Where each door leads, for this page and the narrators' own.
struct QiraatNumbersDestination: View {
    let door: QiraatNumbersDoor

    var body: some View {
        switch door {
        case let .imam(id):
            if let profile = QiraatProfiles.master(id: id) { QiraahMasterDetailView(profile: profile) }
        case let .narrator(tag):
            if let profile = QiraatProfiles.narrator(tag: tag) { RiwayahNarratorDetailView(profile: profile) }
        case let .place(surah, ayah):
            QiraatExplorerView(surah: surah, ayah: ayah)
        case let .pair(a, b, surah, ayah):
            // Compare Two offers the riwayat whose text may render: with a beta text still locked the
            // place opens with every riwayah the table names instead.
            let shown = Set(Settings.Riwayah.textOptions.map(\.tag))
            if shown.contains(a), shown.contains(b) {
                QiraatExplorerView(surah: surah, ayah: ayah, originTag: nil, duelA: a, duelB: b)
            } else {
                QiraatExplorerView(surah: surah, ayah: ayah)
            }
        case let .places(set):
            QiraatPlaceListView(set)
        case let .surahCounts(focus):
            QiraatSurahCountsView(focus: focus)
        }
    }
}

/// The page's four parts.
enum QiraatNumbersTopic: String, CaseIterable, Identifiable {
    case ten, words, sounds, counts

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ten: return String(localized: "The Ten")
        case .words: return String(localized: "Words")
        // Keys of their own: "Sounds" and "Counts" are the alert tones and a dhikr's tally elsewhere, and
        // other languages have other words for these.
        case .sounds: return String(localized: "qiraat.sounds", defaultValue: "Sounds")
        case .counts: return String(localized: "qiraat.counts", defaultValue: "Counts")
        }
    }

    var systemImage: String {
        switch self {
        case .ten: return "person.2.fill"
        case .words: return "character.textbox"
        case .sounds: return "waveform"
        case .counts: return "number"
        }
    }

    /// What its pictures show, under the next part's door.
    var summary: String {
        switch self {
        case .ten: return String(localized: "Who the ten were, when and where they taught, and who they learned from")
        case .words: return String(localized: "Every place the ten part, what changes there, and who reads with whom")
        case .sounds: return String(localized: "The tilt, the long vowel, the step between surahs, and each print's colors")
        case .counts: return String(localized: "Where each text ends its ayahs, and why none is longer than another")
        }
    }

    var next: QiraatNumbersTopic? {
        Self.allCases.firstIndex(of: self).flatMap { $0 + 1 < Self.allCases.count ? Self.allCases[$0 + 1] : nil }
    }
}

/// The door to the page, first among the Qiraat study doors.
struct QiraatNumbersDoorRow: View {
    var body: some View {
        OpenScreenLink(screen: .qiraatNumbers) {
            StatsHost(.qiraat)
        } label: {
            QiraatDoorRow(systemImage: "chart.bar.xaxis", title: String(localized: "Qiraat Stats"),
                          subtitle: String(localized: "Pictures of the ten: who they were, where they part, how they sound and count"))
        }
    }
}

struct QiraatInNumbersView: View {
    @Environment(\.appearance) private var appearance
    /// Handed on to the Explorer and the readers' pages its pictures open, whose doors back to this page
    /// are greyed then: without it, Qiraat Stats, a place, the Explorer's Qiraat Stats door, a place...
    /// went on forever (a pushed page takes the stack's environment, not the link's).
    @Environment(\.openScreens) private var openScreens
    @Environment(\.openScreenInstances) private var openScreenInstances
    private let settings = Settings.shared

    @State private var topic: QiraatNumbersTopic
    @State private var door: QiraatNumbersDoor?
    #if DEBUG
    /// Set once by `-scrollToQiraatPlaces`: the list scrolls to the door under the ways chart.
    @State private var shotScroll = false
    #endif
    @State private var land: [WorldLand.DegreeRing] = []
    @State private var words: QiraatWordNumbers?
    @State private var strips: [QiraatPrintNumbers.Strip] = []
    @State private var sounds: QiraatSoundNumbers?
    @State private var counts: QiraatCountNumbers?

    private static let top = "top"

    /// What each part has counted, kept for the session (`StatsCount`), so the page and its parts open on
    /// their pictures: they were counted again on every visit, and came in a moment after the page did.
    private static let keptLand = StatsCount<Int, [WorldLand.DegreeRing]>()
    private static let keptStrips = StatsCount<Int, [QiraatPrintNumbers.Strip]>()
    private static let keptSounds = StatsCount<Int, QiraatSoundNumbers>()
    private static let keptCounts = StatsCount<Int, QiraatCountNumbers>()

    /// For `StatsWarmup`: every part counted ahead of the page, quietly.
    static func warm() async {
        _ = await keptLand.counted(0, priority: .utility) { WorldLand.degreeRings() }
        _ = await Task.detached(priority: .utility) { QiraatWordNumbers.make().places.count }.value
        _ = await keptStrips.counted(0, priority: .utility) { QiraatPrintNumbers.strips() }
        _ = await keptSounds.counted(0, priority: .utility) { QiraatSoundNumbers.make() }
        _ = await keptCounts.counted(0, priority: .utility) { QiraatCountNumbers.make() }
    }

    init() {
        _land = State(initialValue: Self.keptLand.ifMade(0) ?? [])
        _words = State(initialValue: StatsWarmup.isOff ? nil : QiraatWordNumbers.ifMade)
        _strips = State(initialValue: Self.keptStrips.ifMade(0) ?? [])
        _sounds = State(initialValue: Self.keptSounds.ifMade(0))
        _counts = State(initialValue: Self.keptCounts.ifMade(0))
        var topic = QiraatNumbersTopic.ten
        #if DEBUG
        // `-openQiraatNumbers words`: the part it opens on. Headless verification only.
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-openQiraatNumbers"), arguments.indices.contains(index + 1),
           let named = QiraatNumbersTopic(rawValue: arguments[index + 1]) {
            topic = named
        }
        #endif
        _topic = State(initialValue: topic)
    }

    var body: some View {
        ScrollViewReader { proxy in
            List {
                Group {
                    hero

                    switch topic {
                    case .ten:
                        flowerSection
                        yearsSection
                        companionsSection
                        if !land.isEmpty {
                            citiesSection
                            todaySection
                        }
                        booksSection
                        roadsSection
                        nextSection(proxy)
                    case .words:
                        if let words {
                            waysSection(words)
                            meaningSection(words)
                            placesSection(words)
                            skySection(words)
                            quiltSection(words)
                            divisionsSection(words)
                            aloneSection(words)
                            if !strips.isEmpty { stripsSection }
                            nextSection(proxy)
                        }
                    case .sounds:
                        if let sounds {
                            meadowSection(sounds)
                            maddSection
                            bridgesSection
                            windowsSection(sounds)
                            nextSection(proxy)
                        }
                    case .counts:
                        if let counts {
                            pillarsSection(counts)
                            driftSection(counts)
                            tilesSection(counts)
                        }
                    }
                }
                .themedListRowBackground()
            }
            .applyConditionalListStyle()
            #if DEBUG
            .onChange(of: shotScroll) { _ in proxy.scrollTo(Self.placeDoor, anchor: .bottom) }
            #endif
        }
        .navigationTitle("Qiraat Stats")
        .navigationBarTitleDisplayMode(.inline)
        .openScreen(.qiraatNumbers)
        .pushDestination(item: $door) {
            QiraatNumbersDestination(door: $0)
                .carryingOpenScreens(openScreens.union([.qiraatNumbers]), openScreenInstances)
        }
        .task(id: topic) {
            await load()
            #if DEBUG
            await openForAShot()
            #endif
        }
    }

    #if DEBUG
    private static var shotOpened = false

    /// `-scrollToQiraatPlaces`: the list door under the ways chart. `-openQiraatPlaces all | ways:3 | split:3 |
    /// counts | place:78:23`: the list a count opens, or one place. Headless verification only, once a launch.
    private func openForAShot() async {
        guard !Self.shotOpened else { return }
        Self.shotOpened = true
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-scrollToQiraatPlaces") {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            shotScroll = true
        }
        guard let index = arguments.firstIndex(of: "-openQiraatPlaces"), arguments.indices.contains(index + 1) else { return }
        try? await Task.sleep(nanoseconds: 1_500_000_000)
        let parts = arguments[index + 1].split(separator: ":")
        let number = parts.count > 1 ? Int(parts[1]) : nil
        switch parts.first.map(String.init) {
        case "counts": door = .surahCounts(number)
        case "split": door = .places(.split(number ?? 2))
        case "ways": door = .places(.browse(ways: number, kind: nil))
        case "place": door = .place(surah: number ?? 1, ayah: parts.count > 2 ? Int(parts[2]) ?? 1 : 1)
        default: door = .places(.all)
        }
    }
    #endif

    static let placeDoor = "placeDoor"

    /// Each part's figures are counted the first time it is shown, off the main thread.
    private func load() async {
        switch topic {
        case .ten:
            guard land.isEmpty else { return }
            land = await Self.keptLand.counted(0) { WorldLand.degreeRings() }
        case .words:
            if words == nil {
                words = await Task.detached(priority: .userInitiated) { QiraatWordNumbers.make() }.value
            }
            if strips.isEmpty {
                strips = await Self.keptStrips.counted(0) { QiraatPrintNumbers.strips() }
            }
        case .sounds:
            guard sounds == nil else { return }
            sounds = await Self.keptSounds.counted(0) { QiraatSoundNumbers.make() }
        case .counts:
            guard counts == nil else { return }
            counts = await Self.keptCounts.counted(0) { QiraatCountNumbers.make() }
        }
    }

    // MARK: The frame

    private var hero: some View {
        ResourceHeroSection(ResourceHero(
            eyebrow: String(localized: "QIRAAT STATS"),
            systemImage: "chart.bar.xaxis",
            headline: String(localized: "Ten readings of one Quran"),
            message: String(localized: "Each was taught by the Prophet ﷺ and passed down by chain. Slide a finger across any picture to read it, and tap to open what it shows.")
        ) {
            FlowLayout(spacing: 6) {
                ForEach(QiraatNumbersTopic.allCases) { entry in
                    Button {
                        settings.hapticFeedback()
                        topic = entry
                    } label: {
                        Text(entry.title)
                    }
                    .buttonStyle(.accentChip(filled: topic == entry))
                    .accessibilityAddTraits(topic == entry ? .isSelected : [])
                }
            }
            .padding(.top, 4)
        })
        .id(Self.top)
    }

    /// The foot of a part: the door to the next, which opens at its top.
    @ViewBuilder
    private func nextSection(_ proxy: ScrollViewProxy) -> some View {
        if let next = topic.next {
            Section {
                Button {
                    settings.hapticFeedback()
                    topic = next
                    // The next part's rows are in the List before it is asked to scroll among them.
                    DispatchQueue.main.async { proxy.scrollTo(Self.top, anchor: .top) }
                } label: {
                    SettingsRowLabel(title: next.title, systemImage: next.systemImage, subtitle: next.summary, subtitleLineLimit: 5, showsChevron: true)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } header: {
                Text("NEXT")
            }
        }
    }

    private func open(_ door: QiraatNumbersDoor) { self.door = door }

    // MARK: The ten

    private var flowerSection: some View {
        Section {
            DataChartBlock(title: String(localized: "The ten imams and their twenty narrators"),
                           note: String(localized: "An imam in each petal, and at its tip the two who carried his reading on. They stand in their classical order, clockwise from Nafi at the top, each in the color of his city. Tap a name to open its page.")) {
                VStack(spacing: 10) {
                    QiraatFlower(accent: appearance.accent, open: open)
                    QiraatCityLegend()
                }
            }
        } header: {
            Text("THE TEN READINGS")
        }
    }

    private var yearsSection: some View {
        let linked = QiraatRoster.voices.filter { !QiraatIsnad.readsDirectly(narrator: $0.tag) }.count
        return Section {
            DataChartBlock(title: String(localized: "The years they lived"),
                           note: String(localized: "A line from birth to death: an imam's thick, his two narrators' under it, those who died first at the top. A line fades in where no year of birth is recorded. A ring before a narrator is a teacher between him and his imam, for \(linked) of the twenty did not read on the imam himself.")) {
                QiraatLifelines(open: open)
            }
        } header: {
            Text("THREE CENTURIES")
        }
    }

    private var companionsSection: some View {
        let first = QiraatCompanionRibbons.companions.first
        let behind = QiraatCompanionRibbons.flows.filter { $0.companion == 0 }.count
        var note = String(localized: "Every reading goes back to the Prophet ﷺ through Companions who learned it from him. A ribbon joins each of these \(QiraatCompanionRibbons.companions.count) to every imam whose chain reaches him.")
        if let first {
            note += " " + String(localized: "\(QiraatCompanionRibbons.name(first)) stands behind \(behind) of the ten.")
        }
        return Section {
            DataChartBlock(title: String(localized: "The Companions behind the ten"), note: note) {
                QiraatCompanionRibbons()
            }
        } header: {
            Text("FROM THE COMPANIONS")
        }
    }

    private var citiesSection: some View {
        Section {
            DataChartBlock(title: String(localized: "Where they taught"),
                           note: String(localized: "Large dots are imams and small ones narrators, each in the color of the city his reading came from. A dashed line is a reading carried to another city, as Warsh carried Nafi's to Egypt. Kufah and Baghdad are drawn a little apart, so both can be read.")) {
                QiraatCitiesMap(land: land)
            }
        } header: {
            Text("SIX CITIES")
        }
    }

    private var todaySection: some View {
        Section {
            DataChartBlock(title: String(localized: "Where they are recited today"),
                           note: String(localized: "Hafs is what most of the Muslim world recites. The countries lit here recite another narration in their prayers. The other sixteen are kept by teachers with an ijazah, in recordings and in print.")) {
                QiraatTodayMap(land: land, open: open)
            }
        } header: {
            Text("IN OUR TIME")
        }
    }

    private var booksSection: some View {
        Section {
            DataChartBlock(title: String(localized: "How many readers each early book kept"),
                           note: String(localized: "A petal for each reader. The first books gathered many more than seven, and Ibn Mujahid was the first to keep to the seven. From Ibn al-Jazari's own list in an-Nashr (1/34 to 35), with his ten at the end.")) {
                QiraatBookFlowers(accent: appearance.accent)
            }
        } header: {
            Text("THE BOOKS")
        }
    }

    private var roadsSection: some View {
        let sum = QiraatNashr.routes.values.reduce(0, +)
        return Section {
            DataChartBlock(title: String(localized: "The routes by which they reached us"),
                           note: String(localized: "A line for each route Ibn al-Jazari (d. 833 AH) gathered in an-Nashr: one chain of teachers from a narrator down to him. The totals he writes under the twenty narrators come to \(sum); his own sum at the end is \(QiraatNashr.total) (1/190).")) {
                QiraatRoadsFan(accent: appearance.accent, open: open)
            }
        } header: {
            Text("NEARLY A THOUSAND ROADS")
        }
    }

    // MARK: The words

    private func waysSection(_ words: QiraatWordNumbers) -> some View {
        let share = (Double(words.ayahs) / Double(QiraatPrintNumbers.quranAyahs)).formatted(.percent.precision(.fractionLength(0)))
        return Section {
            DataChartBlock(title: String(localized: "How many ways a word is read"),
                           note: String(localized: "The ten read a word in more than one way at \(words.places.count.formatted()) places, in \(words.ayahs.formatted()) ayahs, \(share) of the Quran's. Nearly all of them have two readings. What runs through a whole reading, such as a tilted vowel, is not counted here: it is under Sounds. Riwaayah Statistics counts the printed pages instead, so its figures differ.")) {
                QiraatWays(numbers: words, accent: appearance.accent, open: open)
            }
            QiraatPlaceListDoorRow(count: words.places.count) { open(.places(.all)) }
                .id(Self.placeDoor)
        } header: {
            Text("WHERE THE TEN PART")
        }
    }

    /// How many of the places change the meaning, and who parts from whom the most.
    private func meaningSection(_ words: QiraatWordNumbers) -> some View {
        Section {
            QiraatSenseBlock(places: words.places, note: String(localized: "As the Quran.com reference marks each place. Every way of a word is the Quran, and where the meanings differ they stand together: neither cancels the other."), open: open)
            QiraatFurthestDoorRow()
        } header: {
            Text("THE MEANING")
        }
    }

    private func placesSection(_ words: QiraatWordNumbers) -> some View {
        let alike = words.places.filter { $0.kind != .letter }.count
        let share = (Double(alike) / Double(max(words.places.count, 1))).formatted(.percent.precision(.fractionLength(0)))
        return Section {
            DataChartBlock(title: String(localized: "What changes, place by place"),
                           note: String(localized: "A dot for every place, in the order of the mushaf, under the biggest change there. In \(share) of them the letters keep their shapes, and the first copies, written without dots or vowels, could carry the readings together in nearly all of those. Tap a dot to open the place.")) {
                QiraatPlacesField(numbers: words, accent: appearance.accent, open: open)
            }
        } header: {
            Text(String(localized: "qiraat.whatChanges", defaultValue: "WHAT CHANGES"))
        }
    }

    private func skySection(_ words: QiraatWordNumbers) -> some View {
        Section {
            DataChartBlock(title: String(localized: "Who reads with whom"),
                           note: String(localized: "Those who read alike more often stand closer; a line joins the closest. Nothing here was told where each man taught, yet each city's readings gather together, and only Kufah's are in two groups, with Asim on his own. Hold a star to measure it against the others.")) {
                VStack(spacing: 10) {
                    QiraatSky(numbers: words, open: open)
                    QiraatCityLegend()
                }
            }
        } header: {
            Text("A SKY OF READINGS")
        }
    }

    private func quiltSection(_ words: QiraatWordNumbers) -> some View {
        Section {
            DataChartBlock(title: String(localized: "Any two, side by side"),
                           note: String(localized: "Each square is two of the twenty, stronger the more of those places they read alike. Slide to a pair for its figure, and tap to walk through the places where the two part.")) {
                QiraatQuilt(numbers: words, accent: appearance.accent, open: open)
            }
        } header: {
            Text("TWO BY TWO")
        }
    }

    private func divisionsSection(_ words: QiraatWordNumbers) -> some View {
        let one = words.splits.first ?? 0, pairs = words.splits.dropFirst().first ?? 0
        return Section {
            DataChartBlock(title: String(localized: "How the twenty divide"),
                           note: String(localized: "Where a word has two readings, how many of the twenty read each. Most often it is one imam against the rest, with both his narrators: \(pairs.formatted()) places. In \(one.formatted()) a single narrator stands alone.")) {
                QiraatDivisions(splits: words.splits, accent: appearance.accent, open: open)
            }
        } header: {
            Text("TWENTY BEADS")
        }
    }

    private func aloneSection(_ words: QiraatWordNumbers) -> some View {
        Section {
            DataChartBlock(title: String(localized: "Readings that one alone transmits"),
                           note: String(localized: "Each petal holds the readings no other of the ten shares, as large as their number. The strongest color is the imam's, from both his narrators; the lighter two are what one narrator alone transmits. Khalaf al-Ashir has next to none: what he read, another of the ten reads too. To be alone is no weakness: each is mass-transmitted and recited as the Quran.")) {
                QiraatAloneRose(numbers: words, open: open)
            }
        } header: {
            Text(String(localized: "qiraat.alone", defaultValue: "ALONE"))
        }
    }

    private var stripsSection: some View {
        Section {
            DataChartBlock(title: String(localized: "The Quran from end to end"),
                           note: String(localized: "A line for each text from al-Fatihah to an-Nas, with a stroke at every ayah where it has another word than Hafs, or another form of one. The numbers below are surahs. Tap a stroke to see the two side by side.")) {
                QiraatStrips(strips: strips, open: open)
            }
        } header: {
            Text("BESIDE HAFS")
        }
    }

    // MARK: The sounds

    private func meadowSection(_ sounds: QiraatSoundNumbers) -> some View {
        Section {
            DataChartBlock(title: String(localized: "How often each tilts a vowel"),
                           note: String(localized: "To tilt is to lean an “a” toward an “e”. Each tuft has twenty blades, and one bends for every hundred words that tilt: far over for the full tilt (imalah), a little for the slight one (taqlil). Hafs tilts a single word, in 11:41. Counted from the marks in each text.")) {
                QiraatMeadow(leans: sounds.leans, open: open)
            }
        } header: {
            Text("THE TILT")
        }
    }

    private var maddSection: some View {
        Section {
            DataChartBlock(title: String(localized: "How long they hold a long vowel"),
                           note: String(localized: "The separated madd: a long vowel at the end of a word, before a hamzah that opens the next. A bead is one count. Open beads are the longer of two lengths, both transmitted. By ash-Shatibiyyah and ad-Durrah.")) {
                QiraatMaddWaves(accent: appearance.accent)
            }
            QiraatRulesDoorRow()
            QiraatMaddsDoorRow()
        } header: {
            Text("THE LONG VOWEL")
        }
    }

    private var bridgesSection: some View {
        Section {
            DataChartBlock(title: String(localized: "From one surah to the next"),
                           note: String(localized: "The star is the basmalah, the gap a pause without a breath, the plain strand reading straight on. Between al-Anfal and at-Tawbah no one reads the basmalah.")) {
                QiraatSurahBridges(accent: appearance.accent)
            }
        } header: {
            Text("BETWEEN TWO SURAHS")
        }
    }

    private func windowsSection(_ sounds: QiraatSoundNumbers) -> some View {
        Section {
            QiraatWindowsBlock(windows: sounds.windows, open: open)
        } header: {
            Text("COLORED GLASS")
        }
    }

    // MARK: The counts

    private func pillarsSection(_ counts: QiraatCountNumbers) -> some View {
        Section {
            QiraatPillarsBlock(texts: counts.texts, open: open)
        } header: {
            Text("ONE QURAN")
        }
    }

    private func driftSection(_ counts: QiraatCountNumbers) -> some View {
        Section {
            QiraatCountDriftBlock(lines: counts.lines)
        } header: {
            Text("WHERE AN AYAH ENDS")
        }
    }

    private func tilesSection(_ counts: QiraatCountNumbers) -> some View {
        Section {
            DataChartBlock(title: String(localized: "The surahs everyone counts alike"),
                           note: String(localized: "The 114 surahs in order. \(counts.surahsAlike) of them, the quiet tiles, have the same number of ayahs in every text; the stronger a tile, the further apart the counts.")) {
                QiraatCountTiles(range: counts.range, accent: appearance.accent, open: open)
            }
        } header: {
            Text("SURAH BY SURAH")
        }
    }
}

// MARK: - On the imams' and narrators' own pages

/// The others round one of them: the nearer a name stands to the middle, the more of the places where the
/// ten part the two read alike.
struct QiraatOrbit: View {
    struct Neighbor: Equatable {
        let index: Int
        let name: String
        let color: Color
        let share: Double
    }

    let name: String
    let color: Color
    let bodies: [Neighbor]
    var open: ((Int) -> Void)? = nil

    /// The shares the rings stand at.
    static let rings = [0.9, 0.75, 0.6, 0.45]

    fileprivate static func reach(_ share: Double, _ size: CGSize) -> CGFloat {
        let most = min(size.width / 2 - 26, size.height / 2 - 16), least: CGFloat = 30
        return least + (most - least) * CGFloat(min(max((1 - share) / 0.55, 0), 1))
    }

    fileprivate static func point(_ index: Int, _ bodies: [Neighbor], _ size: CGSize) -> CGPoint {
        let turn = Double(index) * 360 / Double(max(bodies.count, 1)) * (AppLanguage.isRightToLeft ? -1 : 1)
        return YouRound.point(CGPoint(x: size.width / 2, y: size.height / 2), reach(bodies[index].share, size), turn)
    }

    var body: some View {
        ScrubPicture(
            ink: { size in QiraatOrbitInk(name: name, color: color, bodies: bodies, size: size).equatable() },
            find: { point, size -> Int? in
                bodies.indices.min {
                    let a = Self.point($0, bodies, size), b = Self.point($1, bodies, size)
                    return hypot(a.x - point.x, a.y - point.y) < hypot(b.x - point.x, b.y - point.y)
                }
            },
            mark: { spot, size in
                if let spot {
                    let at = Self.point(spot, bodies, size)
                    ZStack {
                        Path { path in
                            path.move(to: CGPoint(x: size.width / 2, y: size.height / 2))
                            path.addLine(to: at)
                        }
                        .stroke(bodies[spot].color, lineWidth: 2)
                        Circle().strokeBorder(Color.primary, lineWidth: 1.6).frame(width: 18, height: 18).position(at)
                    }
                    .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in
                let at = Self.point(spot, bodies, size)
                return CGPoint(x: at.x, y: at.y - 9)
            },
            callout: { spot in
                DataCallout(bodies[spot].name, value: bodies[spot].share.formatted(.percent.precision(.fractionLength(0))), color: bodies[spot].color)
            },
            tap: open.map { open in { open(bodies[$0].index) } }
        )
        .aspectRatio(1.12, contentMode: .fit)
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(bodies.sorted { $0.share > $1.share }.map { "\($0.name): \($0.share.formatted(.percent.precision(.fractionLength(0))))" }.joined(separator: ", "))
    }
}

private struct QiraatOrbitInk: View, Equatable {
    let name: String
    let color: Color
    let bodies: [QiraatOrbit.Neighbor]
    let size: CGSize

    var body: some View {
        Canvas { context, _ in
            let middle = CGPoint(x: size.width / 2, y: size.height / 2)
            for ring in QiraatOrbit.rings {
                let reach = QiraatOrbit.reach(ring, size)
                context.stroke(Path(ellipseIn: CGRect(x: middle.x - reach, y: middle.y - reach, width: reach * 2, height: reach * 2)),
                               with: .color(.primary.opacity(0.12)), style: StrokeStyle(lineWidth: 0.7, dash: [2, 3]))
            }
            let glow: CGFloat = 46
            context.fill(Path(ellipseIn: CGRect(x: middle.x - glow, y: middle.y - glow, width: glow * 2, height: glow * 2)),
                         with: .radialGradient(Gradient(colors: [color.opacity(0.4), color.opacity(0)]), center: middle, startRadius: 0, endRadius: glow))
            let points = bodies.indices.map { QiraatOrbit.point($0, bodies, size) }
            for (index, point) in points.enumerated() {
                context.fill(Path(ellipseIn: CGRect(x: point.x - 5, y: point.y - 5, width: 10, height: 10)), with: .color(bodies[index].color))
            }
            context.fill(Path(ellipseIn: CGRect(x: middle.x - 12, y: middle.y - 12, width: 24, height: 24)), with: .color(color))
            var taken = points.map { CGRect(x: $0.x - 6, y: $0.y - 6, width: 12, height: 12) }
            taken.append(CGRect(x: middle.x - 14, y: middle.y - 14, width: 28, height: 28))
            context.place([(name, middle, 14, .bold)], avoiding: &taken, in: size, size: 11)
            context.place(bodies.indices.map { (bodies[$0].name, points[$0], 8, .medium) }, avoiding: &taken, in: size, size: 9.5)
            // What the rings stand for, where the fewest names are.
            for ring in QiraatOrbit.rings {
                let figure = ring.formatted(.percent.precision(.fractionLength(0)))
                context.place([(figure, CGPoint(x: middle.x, y: middle.y + QiraatOrbit.reach(ring, size)), 0, .regular)], avoiding: &taken, in: size, size: 8, color: .secondary)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A narrator's page: the other nineteen round him, and what he reads alone.
struct QiraatClosenessSection: View {
    enum Subject { case narrator(String), imam(String) }

    let subject: Subject

    @State private var numbers: QiraatWordNumbers?
    @State private var door: QiraatNumbersDoor?

    var body: some View {
        Section {
            if let numbers {
                DataChartBlock(title: String(localized: "Who reads closest"), note: note(numbers)) {
                    picture(numbers)
                }
                .pushDestination(item: $door) { QiraatNumbersDestination(door: $0) }
                if case let .narrator(tag) = subject {
                    QiraatFurthestBlock(tag: tag, places: numbers.places, brief: true)
                    QiraatFurthestDoorRow(tag: tag)
                }
            } else {
                // The table is parsed off the main thread; the row keeps its place.
                Color.clear.frame(height: 320)
            }
        } header: {
            Text("AMONG THE OTHERS")
        }
        .task {
            guard numbers == nil else { return }
            numbers = await Task.detached(priority: .userInitiated) { QiraatWordNumbers.make() }.value
        }
    }

    @ViewBuilder
    private func picture(_ numbers: QiraatWordNumbers) -> some View {
        switch subject {
        case let .narrator(tag):
            if let voice = QiraatRoster.voice(tag) {
                QiraatOrbit(name: voice.name, color: voice.color, bodies: QiraatRoster.voices.filter { $0.index != voice.index }.map {
                    QiraatOrbit.Neighbor(index: $0.index, name: $0.fullName, color: $0.color, share: numbers.share(voice.index, $0.index))
                }, open: { other in
                    door = .places(.part(voice.index, other))
                })
            }
        case let .imam(id):
            if let imam = QiraatRoster.imams.first(where: { $0.id == id }) {
                QiraatOrbit(name: imam.name, color: imam.color, bodies: QiraatRoster.imams.filter { $0.index != imam.index }.map {
                    QiraatOrbit.Neighbor(index: $0.index, name: $0.name, color: $0.color, share: numbers.imamShare(imam.index, $0.index))
                })
            }
        }
    }

    private func note(_ numbers: QiraatWordNumbers) -> String {
        var note = String(localized: "The nearer a name stands, the more often the two read alike at the \(numbers.places.count.formatted()) places where the ten part.")
        switch subject {
        case let .narrator(tag):
            if let voice = QiraatRoster.voice(tag) {
                let alone = numbers.aloneVoice[voice.index]
                if alone > 0 { note += " " + String(localized: "At \(alone.formatted()) of them \(voice.name) reads alone among the twenty.") }
                note += " " + String(localized: "Tap a name to compare the two.")
            }
        case let .imam(id):
            if let imam = QiraatRoster.imams.first(where: { $0.id == id }) {
                let alone = numbers.aloneImam[imam.index]
                if alone > 0 { note += " " + String(localized: "At \(alone.formatted()) of them \(imam.name) reads alone among the ten.") }
            }
        }
        return note
    }
}

// MARK: - The same pictures on the articles' own pages

/// A picture whose numbers are read off the main thread the first time it is shown; its place in the
/// article is kept meanwhile.
private struct QiraatLoaded<Value, Content: View>: View {
    let given: Value?
    let height: CGFloat
    let make: @Sendable () -> Value
    @ViewBuilder let content: (Value) -> Content

    @State private var value: Value?

    var body: some View {
        Group {
            if let value = given ?? value {
                content(value)
            } else {
                Color.clear.frame(height: height)
            }
        }
        .task {
            guard given == nil, value == nil else { return }
            value = await Task.detached(priority: .userInitiated) { [make] in make() }.value
        }
    }
}

/// The color code of every print as a window. `windows` nil reads them itself (The Riwayat on the Page).
struct QiraatWindowsBlock: View {
    var windows: [QiraatWindow]? = nil
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    var body: some View {
        QiraatLoaded(given: windows, height: 520, make: { QiraatSoundNumbers.make().windows }) { windows in
            DataChartBlock(title: String(localized: "Each print's colors as a window"),
                           note: String(localized: "The printed mushaf of each narration colors what a reader of Hafs would say differently. Here every color is a pane, larger the more words it marks, in the colors you read them in. Hafs has no window: the others are marked against him.")) {
                QiraatWindows(windows: windows, open: open)
            }
        }
    }
}

/// The twenty texts as pillars of one height.
struct QiraatPillarsBlock: View {
    var texts: [(voice: QiraatRoster.Voice, words: Int, ayahs: Int)]? = nil
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    @Environment(\.appearance) private var appearance

    var body: some View {
        QiraatLoaded(given: texts, height: 270, make: { QiraatCountNumbers.make().texts }) { texts in
            let words = texts.map(\.words)
            let least = words.min() ?? 0, most = words.max() ?? 0
            DataChartBlock(title: String(localized: "Twenty texts, one length"),
                           note: String(localized: "Each pillar is as tall as its text has words, drawn to scale. They run from \(least.formatted()) to \(most.formatted()): a difference of \(most - least) words in the whole Quran, nearly all of it whether two words are written apart or joined.")) {
                QiraatPillars(texts: texts, accent: appearance.accent, open: open)
            }
        }
    }
}

/// How the ayah counts drift apart from surah to surah.
struct QiraatCountDriftBlock: View {
    var lines: [QiraatCountNumbers.Line]? = nil

    var body: some View {
        QiraatLoaded(given: lines, height: 420, make: { QiraatCountNumbers.make().lines }) { lines in
            DataChartBlock(title: String(localized: "How the counts drift apart"),
                           note: String(localized: "The same words, with the ayahs ended at different places. The flat line is the count of Kufah, \(QiraatPrintNumbers.quranAyahs.formatted()), which Hafs is printed with; each other line falls where a text has counted fewer by that surah. The numbers below are surahs.")) {
                VStack(alignment: .leading, spacing: 12) {
                    QiraatCountDrift(lines: lines)
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(lines) { line in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Circle().fill(line.color).frame(width: 8, height: 8)
                                Text(line.names)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 8)
                                Text(line.total.formatted())
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .font(.caption)
                    .accessibilityHidden(true)
                }
            }
        }
    }
}

// MARK: - In the Explorer

/// Who reads a reading, at a glance: the twenty as ten pairs of beads in the colours of their cities,
/// the ones who read it so filled.
struct QiraatReaderBeads: View, Equatable {
    let tags: [String]

    private static let bead: CGFloat = 5.5

    var body: some View {
        let reading = Set(tags.map(Settings.Riwayah.canonicalTag))
        Canvas { context, size in
            let rightToLeft = AppLanguage.isRightToLeft
            for voice in QiraatRoster.voices {
                let along = CGFloat(voice.index) * (Self.bead + 1) + CGFloat(voice.imam) * 2.5
                let box = CGRect(x: rightToLeft ? size.width - along - Self.bead : along, y: (size.height - Self.bead) / 2, width: Self.bead, height: Self.bead)
                if reading.contains(voice.tag) {
                    context.fill(Path(ellipseIn: box), with: .color(voice.color))
                } else {
                    context.fill(Path(ellipseIn: box.insetBy(dx: 1.4, dy: 1.4)), with: .color(.primary.opacity(0.2)))
                }
            }
        }
        .frame(width: 20 * (Self.bead + 1) + 9 * 2.5, height: 16)
        .accessibilityHidden(true)
    }
}
#endif
