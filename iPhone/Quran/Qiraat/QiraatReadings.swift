#if os(iOS)
import SwiftUI

// The words of an ayah read more than one way, drawn once for every door (Abu, 2026-12-29: "that cool thing
// where the word is shown and then there's lines representing different qiraat I want that in all places so
// no matter how I open it I still see the same thing").
//
// The Explorer, the comparison sheet, All Readings and Notes, a held ayah and a double-tapped word each drew
// a word's readings in a way of its own, from two sources: the printed texts, and the Quran.com reference.
// They now draw one thing from one place (`QiraatPlace`): the threads that part at the word and meet again
// (`QiraatThreadsBlock`), then a card for each word (`QiraatReadingCard`) with everyone who reads it each
// way, what it means, its letters one by one and its word qiraah by qiraah.

// MARK: - How it is set

/// What a page hands the pieces: its accent, its Arabic size, and who is on it.
struct QiraatReadingsLook {
    let accent: Color
    var fontSize: Double = 26
    /// Every riwayah compared, Hafs included: an imam stands for both his narrators when both agree.
    let compared: Set<String>
    var marksBeta = true

    var customFace: Bool { Settings.shared.quranDisplayUsesCustomArabicFace }
    func face(_ tag: String) -> String { Settings.shared.quranArabicFontName(for: tag) }

    /// One of Compare Two's sides: the narrator's short name, and that his text is beta where it is.
    func sideName(_ tag: String, marksBeta: Bool = true) -> String {
        let name = QiraatReaderNames.narratorName(tag, compared: compared, display: true)
        return marksBeta && Settings.Riwayah.isBeta(tag) ? String(localized: "\(name) (Beta)") : name
    }

    /// Everyone whose text is shown.
    @MainActor static func everyone(accent: Color, fontSize: Double = 26) -> QiraatReadingsLook {
        QiraatReadingsLook(accent: accent, fontSize: fontSize,
                           compared: Set(QiraatPlacesStore.shared.enabledTags + [Settings.Riwayah.hafsTag]))
    }
}

// MARK: - Compare Two's pair

/// The two riwayat Compare Two sets side by side: one pair, kept once, whichever page it was picked on. The
/// comparison sheet and the Explorer each remembered a pair of their own until 2026-12-30.
enum QiraatPair {
    /// Nothing picked yet: Hafs beside the riwayah being read, and Warsh for a reader of Hafs.
    static let unset = "__unset__"

    /// `enabled`: every riwayah whose text may be shown, Hafs aside.
    static func a(_ raw: String, enabled: [String]) -> String {
        guard raw != unset else { return Settings.Riwayah.hafsTag }
        let tag = Settings.Riwayah.canonicalTag(raw)
        return tag.isEmpty || enabled.contains(tag) ? tag : Settings.Riwayah.hafsTag
    }

    /// The riwayah kept while its text may be shown and it is not side A, else the first other one.
    static func b(_ raw: String, a: String, enabled: [String]) -> String {
        let read = Settings.Riwayah.canonicalTag(Settings.shared.displayQiraah)
        let wanted = raw == unset ? [read, Settings.Riwayah.warsh].filter { !$0.isEmpty } + [Settings.Riwayah.hafsTag]
            : [Settings.Riwayah.canonicalTag(raw)]
        return wanted.first { $0 != a && ($0.isEmpty || enabled.contains($0)) } ?? enabled.first { $0 != a } ?? Settings.Riwayah.hafsTag
    }
}

// MARK: - Real | Every

/// Which differences count, the one choice every door shares, and what each means.
struct QiraatTierPicker: View {
    @AppStorage("qiraatExplorerEveryDifference") private var everyDifference = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Picker(String(localized: "Differences"), selection: $everyDifference) {
                Text("Real Differences").tag(false)
                Text("Every Difference").tag(true)
            }
            .pickerStyle(.segmented)
            Text(everyDifference
                 ? String(localized: "Also what is only tajweed, where the text is the same: a joined meem, a hamzah that gives its vowel away, a letter merged into the next.")
                 : String(localized: "A word counts when you would hear it differently said on its own, as \("muʾminūn") and \("mūminūn") are. How a print writes a joining alif does not count."))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
        }
    }
}

// MARK: - The threads

/// The riwayat as threads, together where the words are the same and a lane for each reading where they part.
struct QiraatThreadsBlock: View {
    let model: QiraatThreadsModel
    /// One word's own picture rather than the ayah's.
    var ofWord = false
    /// Brings a tapped word's card up (`QiraatSite.id`).
    var open: ((Int) -> Void)? = nil

    var body: some View {
        DataChartBlock(title: model.knots.isEmpty ? String(localized: "All Together") : String(localized: "Where They Part and Meet"),
                       note: note) {
            VStack(alignment: .leading, spacing: 10) {
                QiraatThreads(model: model, open: open)
                QiraatCityLegend(voices: model.voices)
            }
        }
    }

    private var note: String {
        guard !model.knots.isEmpty else {
            return String(localized: "Each thread is a riwayah, in the color of its city. Here they run together from the first word to the last.")
        }
        var note = ofWord
            ? String(localized: "Each thread is a riwayah, in the color of its city. They part where the word is read another way.")
            : String(localized: "Each thread is a riwayah, in the color of its city. They run together where the words are the same and part where a word is read another way.")
        let bare = model.knots.filter { $0.skeleton != nil }
        if bare.contains(where: { !Settings.isHijaziFontName($0.lanes.first?.face ?? Settings.hijaziFontName) }) {
            note += " " + String(localized: "They part from the word with no dots or vowels: as the first copies wrote it, and under it the same letters in today's script.")
        } else if !bare.isEmpty {
            // Read in the Hijazi face, the readings are in the first copies' hand already: one line.
            note += " " + String(localized: "They part from the word as the first copies wrote it, with no dots or vowels.")
        }
        return open == nil ? note : note + " " + String(localized: "Tap a word for its card.")
    }
}

extension QiraatThreadsModel {
    /// The words of one site alone, as a picture of their own.
    init(word site: QiraatSite, tags: [String], face: (String) -> String) {
        self.init(sites: [site], words: [], tags: tags, face: face)
    }
}

extension QiraatSite {
    /// A row of the readings table as a site of its own, for an article, which shows no riwayah's text: Hafs's
    /// reading first, everyone the table names on the reading it gives him.
    init(_ juncture: QiraatVariantsStore.Juncture) {
        let store = QiraatVariantsStore.shared
        var groups: [Int: [String]] = [:]
        for voice in QiraatRoster.voices {
            if let reading = store.reading(in: juncture, followedBy: voice.tag) { groups[reading.id, default: []].append(voice.tag) }
        }
        let rows = juncture.readings.sorted { a, b in
            let hafs = (groups[a.id]?.contains(Settings.Riwayah.hafsTag) ?? false, groups[b.id]?.contains(Settings.Riwayah.hafsTag) ?? false)
            return hafs.0 == hafs.1 ? a.id < b.id : hafs.0
        }
        self.init(range: 0...0, readings: rows.enumerated().map { index, row in
            var reading = QiraatSiteReading(id: index, text: row.text.decomposingAlefMadda, fontTag: Settings.Riwayah.hafsTag, tags: groups[row.id] ?? [])
            reading.english = row.english
            reading.transliteration = row.transliteration
            reading.explanation = QiraatVariantsStore.cleanedExplanation(row.explanation)
            reading.form = [row.grammaticalForm, row.rootLetters].filter { !$0.isEmpty }.joined(separator: " · ")
            return reading
        }, changedHafs: [:], changedRiwayah: [:], aligned: [:])
        let marks = readings.dropFirst().map { QiraatTint.marks(readings[0].text, $0.text, tag: $0.tags.first ?? "") }
        for (index, marks) in marks.enumerated() { readings[index + 1].wear([marks.other]) }
        readings[0].wear(marks.map(\.one))
        caption = juncture.categoryCaption
        category = juncture.category
        note = juncture.note
    }
}

// MARK: - One word's card

/// One word read more than one way: what kind of difference it is, a row for each reading, and behind two
/// folds its letters one by one and its word in each qiraah.
struct QiraatReadingCard: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Shared by every card, so what one page shows the next one shows too.
    @AppStorage("qiraatExplorerLetters") private var showLetters = true
    @AppStorage("qiraatReadingsByQiraah") private var showQiraat = false

    let site: QiraatSite
    var index = 0
    var count = 1
    /// Names each reading by its side (Compare Two) instead of by everyone who reads it.
    var label: ((QiraatSiteReading) -> String)? = nil
    let look: QiraatReadingsLook
    /// The readings and what they mean alone: a held ayah's sheet, whose next page has the rest.
    var brief = false

    private static let edge: CGFloat = 14

    var body: some View {
        let stacked = QiraatSiteCopy.isStacked(site, at: dynamicTypeSize)
        let mine = label == nil ? Settings.Riwayah.canonicalTag(Settings.shared.displayQiraah) : nil
        let letters = brief ? nil : QiraatLetterTables.table(site, label: label, look: look)
        VStack(alignment: .leading, spacing: 0) {
            QiraatSiteHeader(site: site, index: index, count: count, accent: look.accent)
                .font(.caption.weight(.bold))
                .tracking(AppLanguage.letterSpacing(0.6))
                .foregroundStyle(.secondary)
                .padding(.horizontal, Self.edge)
                .padding(.top, 12)
                .padding(.bottom, 4)

            ForEach(Array(site.readings.enumerated()), id: \.element.id) { position, reading in
                if position > 0 { line }
                let isMine = mine.map(reading.tags.contains) ?? false
                QiraatSiteReadingRow(reading: reading, site: site, label: label?(reading),
                                     emphasized: QiraatSiteCopy.isEmphasized(reading, in: site, labeled: label != nil),
                                     stacked: stacked, compared: look.compared, marksBeta: look.marksBeta, accent: look.accent,
                                     fontName: look.face(reading.fontTag), fontSize: look.fontSize, customFace: look.customFace)
                    .padding(.horizontal, Self.edge)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // The reading of the text on the page behind.
                    .background(look.accent.opacity(isMine ? 0.10 : 0))
                    .accessibilityValue(isMine ? Text("Your riwayah") : Text(""))
            }

            if let letters {
                line
                fold(String(localized: "Letter by Letter"), systemImage: "squareshape.split.2x2", isOpen: $showLetters) {
                    // The columns that change wear what the card's own words do: the accent, or the rule's color.
                    QiraatLetterGrid(table: letters, accent: look.accent,
                                     mark: site.isOnlyTajweed ? site.readings.last?.tint?.ruleColors(beside: look.accent).first : nil).equatable()
                }
            }
            if !brief, label == nil {
                line
                fold(String(localized: "Qiraah by Qiraah"), systemImage: "square.grid.2x2", isOpen: $showQiraat) {
                    QiraahWordGrid(site: site, look: look)
                }
            }

            // Why his recordings can sound like the other reading, where he is one of those read here.
            let notes = [QiraatSiteCopy.footer(site), label == nil ? QiraatHamzah.cardNote(site.readings) : nil].compactMap { $0 }
            if !notes.isEmpty {
                line
                Text(notes.joined(separator: "\n\n"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .leftToRightContent()
                    .padding(.horizontal, Self.edge)
                    .padding(.vertical, 10)
            }
        }
    }

    private var line: some View { Divider().padding(.leading, Self.edge) }

    private func fold<Content: View>(_ title: String, systemImage: String, isOpen: Binding<Bool>,
                                     @ViewBuilder content: @escaping () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                Settings.shared.hapticFeedback()
                RowGrowth.toggle { isOpen.wrappedValue.toggle() }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: systemImage)
                        .foregroundColor(look.accent)
                        .frame(width: 24)
                        .accessibilityHidden(true)
                    Text(title)
                        .foregroundColor(.primary)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(isOpen.wrappedValue ? 180 : 0))
                }
                .padding(.horizontal, Self.edge)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            GrowsInPlace(isOpen: isOpen.wrappedValue) {
                content()
                    .padding(.horizontal, Self.edge)
                    .padding(.bottom, 12)
            }
        }
    }
}

/// The letter tables of the words shown lately: laying two readings letter against letter is the dear part of
/// a card, and a card is drawn again with every change of its page.
@MainActor
private enum QiraatLetterTables {
    private static var kept: [String: QiraatLetterTable?] = [:]

    static func table(_ site: QiraatSite, label: ((QiraatSiteReading) -> String)?, look: QiraatReadingsLook) -> QiraatLetterTable? {
        func names(_ reading: QiraatSiteReading) -> String { label?(reading) ?? QiraatRoster.readers(reading.tags) }
        let key = site.readings.map { "\($0.text)|\(names($0))|\(look.face($0.fontTag))|\($0.notes.map(\.key).joined(separator: "+"))" }.joined(separator: "\n")
        if let table = kept[key] { return table }
        let table = QiraatLetterTable(site.readings, names: names, face: { look.face($0.fontTag) })
        if kept.count > 64 { kept.removeAll() }
        kept[key] = .some(table)
        return table
    }
}

/// What two riwayat's whole texts wear against each other, kept: a page draws its rows again with every change of it.
@MainActor
enum QiraatPairMarks {
    private static var kept: [String: (a: QiraatTint.Spec, b: QiraatTint.Spec)] = [:]

    static func marks(_ a: String, _ b: String, in place: QiraatPlace) -> (a: QiraatTint.Spec, b: QiraatTint.Spec) {
        guard a != b, !place.hafsTokens.isEmpty else { return (.none, .none) }
        let key = "\(place.key)|\(a)|\(b)"
        if let marks = kept[key] { return marks }
        let found = QiraatPlaceBuilder.pairMarks(a, b, over: 0...(place.hafsTokens.count - 1), in: place, everyDifference: true)
        let marks = (a: QiraatPlaceBuilder.normalized(found.a), b: QiraatPlaceBuilder.normalized(found.b))
        if kept.count > 200 { kept.removeAll() }
        kept[key] = marks
        return marks
    }

    /// Every letter of `tag`'s text that one of `others` reads another way.
    static func all(_ tag: String, against others: [String], in place: QiraatPlace) -> QiraatTint.Spec {
        QiraatPlaceBuilder.normalized(others.reduce(into: QiraatTint.Spec()) { total, other in
            let marks = marks(tag, other, in: place).a
            total.words.formUnion(marks.words)
            total.letters += marks.letters
            total.rules += marks.rules
        })
    }
}

/// The word in each qiraah, in the classical order of the ten: his pill, and what his two narrators read.
private struct QiraahWordGrid: View {
    let site: QiraatSite
    let look: QiraatReadingsLook

    private struct Cell: Identifiable {
        let id: String
        let tags: [String]
        let readings: [(reading: QiraatSiteReading, narrators: String)]
    }

    private var cells: [Cell] {
        QiraatRoster.imams.compactMap { imam in
            let voices = imam.voices
            let readings = site.readings.compactMap { reading -> (reading: QiraatSiteReading, narrators: String)? in
                let here = voices.filter { reading.tags.contains($0.tag) }
                return here.isEmpty ? nil : (reading, here.map(\.name).joined(separator: " · "))
            }
            guard !readings.isEmpty else { return nil }
            return Cell(id: imam.id, tags: voices.map(\.tag).filter { tag in site.reading(of: tag) != nil }, readings: readings)
        }
    }

    var body: some View {
        let mine = Settings.Riwayah.canonicalTag(Settings.shared.displayQiraah)
        SummaryTileGrid(adaptiveMinimum: 140, spacing: 8, alignment: .top) {
            ForEach(cells) { cell in
                VStack(spacing: 6) {
                    QiraatReadersFlow(tags: cell.tags, accent: look.accent, compact: true)
                        // Its own width, so the tile centres it.
                        .fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 0)
                    HStack(alignment: .top, spacing: 8) {
                        ForEach(cell.readings, id: \.reading.id) { reading, narrators in
                            VStack(spacing: 0) {
                                reading.arabic(emphasized: !reading.isHafs, accent: look.accent)
                                    .font(.custom(look.face(reading.fontTag), size: 20))
                                    .arabicFontDesign(custom: look.customFace)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.5)
                                Text(narrators.markedName)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 7)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill((cell.tags.contains(mine) ? look.accent : Color.secondary).opacity(0.10))
                )
            }
        }
    }
}

/// A card for each word of the place, each in a section of its own.
struct QiraatSiteCards: View {
    /// The ayah's key (`QiraatPlace.key`): a page may hold two.
    let place: String
    let sites: [QiraatSite]
    /// Compare Two: a reading is named by its side instead of by everyone who reads it.
    var bySide = false
    let look: QiraatReadingsLook

    private struct Row: Identifiable {
        let id: String
        let site: QiraatSite
    }

    /// The id the threads send the list to when a word is tapped.
    static func row(_ site: Int, of place: String) -> String { "\(place)|\(site)" }

    var body: some View {
        let label: ((QiraatSiteReading) -> String)? = bySide ? { look.sideName($0.tags.first ?? "") } : nil
        ForEach(Array(sites.enumerated()), id: \.element.id) { index, site in
            Section {
                ForEach([Row(id: Self.row(site.id, of: place), site: site)]) { row in
                    QiraatReadingCard(site: row.site, index: index, count: sites.count, label: label, look: look)
                        .listRowInsets(EdgeInsets())
                }
            }
        }
    }
}

// MARK: - No word read another way

extension QiraatPlace {
    /// Hafs, then everyone else compared.
    var comparedTags: [String] { [Settings.Riwayah.hafsTag] + sides.map(\.tag) }

    /// The riwayat still behind the beta switch that the readings table lists as reading a word of this ayah
    /// otherwise than Hafs. A third of the places Qiraat Stats lists are theirs alone (528 of 1,636), and with
    /// the switch off the page said nobody differs at each of them, straight after the list named who does
    /// (2026-12-22).
    @MainActor var lockedReaders: [String] {
        let shown = Set(QiraatPlacesStore.shared.enabledTags + [Settings.Riwayah.hafsTag])
        return Settings.Riwayah.allOptions.map(\.tag).filter { tag in
            !shown.contains(tag) && !QiraatVariantsStore.shared.listedWords(surah: surah, ayah: hafsAyah, tag: tag, hafs: hafsTokens).isEmpty
        }
    }

    /// How many riwayat join or write a word of this ayah another way, where Real Differences shows only what
    /// is heard in the word itself.
    var soundsOnly: Int {
        guard !everyDifference else { return 0 }
        return sides.filter { side in side.change.map { !$0.hafsWords.isEmpty || !$0.riwayahWords.isEmpty } ?? false }.count
    }

    /// The words of this ayah a riwayah leans a vowel of where Hafs does not. A lean earns a word no card
    /// (it runs through a whole reading), so an ayah with nothing else on it says it here.
    func leaned(_ side: QiraatPlaceSide) -> [Int: UInt32] {
        guard let change = side.change else { return [:] }
        let words = side.hafsBase..<(side.hafsBase + hafsTokens.count)
        return change.diff.pairs.reduce(into: [:]) { leaned, pair in
            let own = change.diff.riwayah[pair.value].text
            guard words.contains(pair.key), QiraatAlignment.leans(own, unlike: change.diff.hafs[pair.key].text) else { return }
            leaned[pair.key - side.hafsBase] = QiraatAlignment.lean(own)
        }
    }
}

/// What an ayah says when no word of it has a card, and what the other choice, or the beta text, would show:
/// an ayah whose words are all the same may still be said with another vowel or a hamzah dropped. One answer
/// for every door: the comparison sheet had its own words for it until 2026-12-30.
struct QiraatAlikeNote: View {
    let place: QiraatPlace
    /// Compare Two's sides; nil is everyone.
    var pair: (a: String, b: String)? = nil
    let look: QiraatReadingsLook
    /// The way to the nearest place that is read another way.
    var next: String? = nil
    /// Real | Every stands above, on this page.
    var offersTier = true
    @State private var unlocking = false

    private struct Said {
        var title: String
        var detail: String?
        var symbol = "checkmark.circle"
        var readers: [String] = []
    }

    var body: some View {
        let said = pair.map(ofTwo) ?? ofEveryone
        VStack(alignment: .leading, spacing: 6) {
            Label(said.title, systemImage: said.symbol)
                .font(.subheadline.weight(.semibold))
            if !said.readers.isEmpty {
                QiraatReadersFlow(tags: said.readers, accent: look.accent, compact: true)
                    .padding(.vertical, 2)
                Button {
                    Settings.shared.hapticFeedback()
                    unlocking = true
                } label: {
                    Text("Add their text to see the word as they read it.")
                        .font(.footnote.weight(.semibold))
                        .foregroundColor(look.accent)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(.plain)
            }
            if let detail = said.detail {
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(isPresented: $unlocking) { QiraatExplorerUnlockSheet() }
    }

    private var ofEveryone: Said {
        let locked = place.lockedReaders
        guard locked.isEmpty else {
            return Said(title: String(localized: "Read differently by riwayat with beta text"), symbol: NewerSymbol.named("flask"), readers: locked)
        }
        // Said first and plainly: with no other word here, what is left is tajweed (Abu, 2026-12-30: "it's not very clear
        // especially when there is no textual difference").
        let same = String(localized: "The text is the same in every riwayah")
        let sounds = place.soundsOnly
        guard sounds == 0 else {
            return Said(title: same, detail: offersTier
                        ? String(localized: "Only the tajweed differs: \(sounds) of \(place.sides.count) say a word of it by another rule. Every Difference, above, shows where.")
                        : String(localized: "Only the tajweed differs: \(sounds) of \(place.sides.count) say a word of it by another rule. Every Difference, on the next page, shows where."))
        }
        let leaning = place.sides.filter { !place.leaned($0).isEmpty }.count
        guard leaning == 0 else {
            return Said(title: same, detail: String(localized: "Only the tajweed differs: \(leaning) of \(place.sides.count) incline a vowel in it toward “eh” (imalah)."))
        }
        return Said(title: String(localized: "No riwayah reads a word of this ayah differently"), detail: next)
    }

    private func ofTwo(_ pair: (a: String, b: String)) -> Said {
        let a = look.sideName(pair.a, marksBeta: false), b = look.sideName(pair.b, marksBeta: false)
        let sides = [pair.a, pair.b].map(place.side)
        let same = sides.allSatisfy { $0?.change.map { $0.hafsWords.isEmpty && $0.riwayahWords.isEmpty } ?? true }
        guard place.everyDifference || same else {
            return Said(title: String(localized: "\(a) and \(b) read the same text here"),
                        detail: String(localized: "Where one says a word by another rule of tajweed, Every Difference, above, shows it."))
        }
        let leaned = sides.map { $0.map(place.leaned) ?? [:] }
        guard leaned[0] == leaned[1] else {
            return Said(title: String(localized: "\(a) and \(b) read the same text here"),
                        detail: leaned.contains(where: \.isEmpty)
                            ? String(localized: "One of the two inclines a vowel in it toward “eh” (imalah).")
                            : String(localized: "Both incline its vowels toward “eh” (imalah), each in his own way."))
        }
        return Said(title: String(localized: "\(a) and \(b) read this ayah alike"), detail: next)
    }
}

// MARK: - The rules and the madds

/// A row that folds what is under it open and shut, with how many there are.
struct QiraatFoldRow: View {
    let title: String
    let systemImage: String
    let count: Int?
    let accent: Color
    @Binding var isOpen: Bool

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            isOpen.toggle()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .foregroundColor(accent)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                Text(title)
                    .foregroundColor(.primary)
                Spacer(minLength: 8)
                if let count { CountPill(count: count) }
                Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The ayah's other rules, one card each, then its madds, kind by kind, and how long each reader holds them
/// (Abu, 2026-12-15: "And qiraat explorer??"; 2026-12-29: "I like the mudud stuff can we do that with other
/// things too"). Only what the readers compared do not all do, each found in the reader's own text. The same
/// two sections on every page about one ayah; folded on one, they are folded on all.
struct QiraatHabitSections: View {
    let place: QiraatPlace
    /// Those compared, Hafs being "".
    let tags: [String]
    let look: QiraatReadingsLook
    @AppStorage("qiraatExplorerMadds") private var showMadds = true
    @AppStorage("qiraatExplorerRules") private var showRules = true

    var body: some View {
        rules
        madds
    }

    private var rules: some View {
        let compared = tags.filter { place.rules[$0] != nil }
        let entries = QiraatRuleEntry.entries(place.rules, tags: compared)
        return Section {
            QiraatFoldRow(title: String(localized: "Rules in This Ayah"), systemImage: "slider.horizontal.3",
                          count: entries.reduce(0) { $0 + $1.count }, accent: look.accent, isOpen: $showRules)
            if showRules {
                ForEach(entries) { entry in
                    QiraatRulesInAyah(entry: entry, compared: compared, accent: look.accent, face: look.face,
                                      customFace: look.customFace, fontSize: look.fontSize)
                }
                if entries.isEmpty { nothing(String(localized: "No hamzah, vowel or letter here is said another way by a rule.")) }
                QiraatRulesDoorRow()
            }
        } footer: {
            if showRules, !entries.isEmpty {
                Text("These are tajweed: each letter wears the color of the rule it is said by, not the color of a word that differs.")
            }
        }
    }

    private var madds: some View {
        let compared = tags.filter { place.madds[$0] != nil }
        let entries = QiraatMaddEntry.entries(place.madds, tags: compared)
        return Section {
            QiraatFoldRow(title: String(localized: "Madds in This Ayah"), systemImage: "waveform.path",
                          count: entries.reduce(0) { $0 + $1.count }, accent: look.accent, isOpen: $showMadds)
            if showMadds {
                ForEach(entries) { entry in
                    QiraatMaddsInAyah(entry: entry, compared: compared, accent: look.accent, face: look.face,
                                      customFace: look.customFace, fontSize: look.fontSize)
                }
                if entries.isEmpty { nothing(String(localized: "No long vowel here meets a hamzah or a resting letter, so each is held for 2 counts.")) }
                QiraatMaddsDoorRow()
            }
        }
    }

    private func nothing(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The ayah recited both ways by one reciter, for each riwayah that has such a pair.
struct QiraatListenSection: View {
    let place: QiraatPlace

    var body: some View {
        // A riwayah with no clips for this ayah has no row, and is left out HERE (the row draws nothing
        // without its pair): a row that may be nothing is one the List has to build to count (see `OneRow`).
        let tags = place.audioTags.filter { QiraatVariantAudioStore.shared.pair(tag: $0, surah: place.surah, ayah: place.hafsAyah) != nil }
        if !tags.isEmpty {
            Section(header: Text("HEAR BOTH READINGS")) {
                ForEach(tags, id: \.self) { tag in
                    OneRow { QiraatClipPairRow(tag: tag, surah: place.surah, ayah: place.hafsAyah) }
                }
            }
        }
    }
}

// MARK: - One riwayah's whole ayah

/// Whose text it is, over a riwayah's whole ayah: his pill, which tells who he is, and his name in Arabic.
struct QiraatTextHeading: View {
    let tag: String
    let accent: Color
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let line = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        line {
            QiraatReadersFlow(tags: [tag], accent: accent, compact: true)
                .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: false)
            // The Arabic interface's pill is in Arabic already.
            if !AppLanguage.isArabicScript {
                Text(Surah.arabicLabel(Settings.Riwayah.option(for: tag).arabic))
                    .arabicName(.caption)
                    .foregroundColor(accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
    }
}

// MARK: - Outside a List

/// The same pieces on a sheet that is no List (a held ayah's, a word's): each in a card of its own.
struct QiraatReadingsStack: View {
    let sites: [QiraatSite]
    let place: QiraatPlace
    let look: QiraatReadingsLook
    /// One word's readings rather than the ayah's.
    var ofWord = false
    var brief = false

    var body: some View {
        VStack(spacing: 10) {
            QiraatThreadsBlock(model: ofWord && sites.count == 1
                               ? QiraatThreadsModel(word: sites[0], tags: tags, face: look.face)
                               : QiraatThreadsModel(sites: sites, words: place.hafsTokens, tags: tags, face: look.face), ofWord: ofWord)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .qiraatCard()
            ForEach(Array(sites.enumerated()), id: \.element.id) { index, site in
                QiraatReadingCard(site: site, index: index, count: sites.count, look: look, brief: brief)
                    .qiraatCard()
            }
        }
    }

    /// Everyone with a text here, and who the reference speaks for at each of these words.
    private var tags: [String] {
        place.threadTags + place.referenceTags.filter { tag in
            !place.threadTags.contains(tag) && sites.allSatisfy { $0.reading(of: tag) != nil }
        }
    }
}

extension View {
    /// The ground of one of the pieces where no List draws it.
    func qiraatCard() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.primary.opacity(0.05)))
    }
}

// MARK: - Reaching a place

/// One ayah's place, as every door asks for it: everyone whose text is shown, under the shared tier, built
/// off the main thread and kept (`QiraatPlaceCache`), so a door that opens on another's ayah finds it built.
struct QiraatPlaceRequest: Hashable {
    let surah: Int
    let hafsAyah: Int
    let tags: [String]
    let everyDifference: Bool

    @MainActor init(surah: Int, hafsAyah: Int, everyDifference: Bool) {
        self.surah = surah
        self.hafsAyah = hafsAyah
        self.everyDifference = everyDifference
        tags = QiraatPlacesStore.shared.enabledTags
    }

    private var key: String { QiraatPlaceCache.key(surah: surah, ayah: hafsAyah, tags: tags, everyDifference: everyDifference) }

    var kept: QiraatPlace? { QiraatPlaceCache.shared.cached(key) }

    func place() async -> QiraatPlace {
        await QiraatPlaceCache.shared.place(key) {
            await QiraatPlaceBuilder.build(surah: surah, hafsAyah: hafsAyah, tags: tags, everyDifference: everyDifference, quranData: .shared)
        }
    }

    func warm() {
        QiraatPlaceCache.shared.warm(key) {
            await QiraatPlaceBuilder.build(surah: surah, hafsAyah: hafsAyah, tags: tags, everyDifference: everyDifference, quranData: .shared)
        }
    }
}
#endif
