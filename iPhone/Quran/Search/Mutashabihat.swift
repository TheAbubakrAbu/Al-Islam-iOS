#if os(iOS)
import SwiftUI

// Mutashabihat: the phrases the Quran repeats, from `Resources/Data/Quran/Mutashabihat.json.xz`
// (Scripts/build_qul_packs.py, the Quranic Universal Library's "Mutashabihat ul Quran" phrase set):
// 814 phrases, each with every ayah it occurs in and the exact words carrying it there. The Similar
// Ayahs sheet shows an ayah's phrases as its second tab; a phrase opens the full list of its
// occurrences with the shared words tinted - the memoriser's view, where two nearly identical
// ayahs are read side by side and the one word that differs stands out.
//
// Spans are 0-based inclusive token ranges of THIS APP's raw Hafs text (mapped at build time, gated
// by Scripts/verify_qul_packs.py), so the sheet never matches text.

final class MutashabihatStore: @unchecked Sendable {
    static let shared = MutashabihatStore()
    private init() {}

    struct Phrase: Identifiable, Hashable {
        let id: Int
        /// The ayah the phrase is defined from, and the tokens of that ayah that spell it.
        let sourceKey: String
        let sourceSpan: ClosedRange<Int>
        /// Total occurrences, ayahs carrying it, surahs carrying it.
        let count: Int
        let ayahCount: Int
        let surahCount: Int
        /// ayah key → the token spans carrying the phrase in that ayah.
        let occurrences: [String: [ClosedRange<Int>]]

        static func == (lhs: Phrase, rhs: Phrase) -> Bool { lhs.id == rhs.id }
        func hash(into hasher: inout Hasher) { hasher.combine(id) }

        /// The occurrences in mushaf order.
        var orderedKeys: [String] {
            occurrences.keys.sorted { a, b in
                let pa = a.split(separator: ":").compactMap { Int($0) }
                let pb = b.split(separator: ":").compactMap { Int($0) }
                guard pa.count == 2, pb.count == 2 else { return a < b }
                return pa[0] != pb[0] ? pa[0] < pb[0] : pa[1] < pb[1]
            }
        }

        /// How long the phrase is, in words.
        var wordCount: Int { sourceSpan.count }
    }

    private struct Table {
        let phrases: [Int: Phrase]
        let index: [String: [Int]]
    }

    private let lock = NSLock()
    private var table: Table?
    private var loadFailed = false

    static let isBundled: Bool = ThemesPack.url("Mutashabihat") != nil

    /// The phrases this ayah shares with others, longest first (the pack's order), or [] for none.
    func phrases(surah: Int, ayah: Int) -> [Phrase] {
        guard let table = loadedTable() else { return [] }
        return (table.index["\(surah):\(ayah)"] ?? []).compactMap { table.phrases[$0] }
    }

    func phrase(id: Int) -> Phrase? {
        loadedTable()?.phrases[id]
    }

    /// A dictionary hit once loaded - the sheet's tab decides whether to show itself on this.
    func hasPhrases(surah: Int, ayah: Int) -> Bool {
        !(loadedTable()?.index["\(surah):\(ayah)"] ?? []).isEmpty
    }

    func unload() {
        lock.lock(); defer { lock.unlock() }
        table = nil
        loadFailed = false
    }

    private func loadedTable() -> Table? {
        lock.lock()
        if let table { lock.unlock(); return table }
        if loadFailed { lock.unlock(); return nil }
        lock.unlock()

        guard let parsed = Self.load() else {
            lock.lock(); loadFailed = true; lock.unlock()
            return nil
        }
        lock.lock(); defer { lock.unlock() }
        if let table { return table }
        table = parsed
        return parsed
    }

    private static func load() -> Table? {
        guard let root = ThemesPack.json("Mutashabihat") as? [String: Any],
              let rawPhrases = root["phrases"] as? [String: [Any]],
              let rawIndex = root["index"] as? [String: [Int]] else { return nil }
        var phrases: [Int: Phrase] = [:]
        phrases.reserveCapacity(rawPhrases.count)
        for (key, row) in rawPhrases {
            // row = [sourceKey, start, end, count, ayahs, surahs, {ayah: [[s, e], ...]}]
            guard let id = Int(key), row.count >= 7,
                  let sourceKey = row[0] as? String,
                  let start = row[1] as? Int, let end = row[2] as? Int, end >= start,
                  let count = row[3] as? Int, let ayahCount = row[4] as? Int, let surahCount = row[5] as? Int,
                  let rawOccurrences = row[6] as? [String: [[Int]]] else { continue }
            var occurrences: [String: [ClosedRange<Int>]] = [:]
            for (ayahKey, spans) in rawOccurrences {
                let ranges = spans.compactMap { span -> ClosedRange<Int>? in
                    guard span.count == 2, span[1] >= span[0] else { return nil }
                    return span[0]...span[1]
                }
                if !ranges.isEmpty { occurrences[ayahKey] = ranges }
            }
            phrases[id] = Phrase(id: id, sourceKey: sourceKey, sourceSpan: start...end, count: count,
                                 ayahCount: ayahCount, surahCount: surahCount, occurrences: occurrences)
        }
        return phrases.isEmpty ? nil : Table(phrases: phrases, index: rawIndex)
    }
}

/// The phrase's wording, read off the source ayah's raw Hafs tokens.
func mutashabihPhraseText(_ phrase: MutashabihatStore.Phrase, quranData: QuranData) -> String {
    let parts = phrase.sourceKey.split(separator: ":").compactMap { Int($0) }
    guard parts.count == 2, let ayah = quranData.ayah(surah: parts[0], ayah: parts[1]) else { return "" }
    let tokens = WordTokens.tokens(in: ayah.rawArabicText(surahId: parts[0], qiraahOverride: ""))
    guard phrase.sourceSpan.lowerBound >= 0, phrase.sourceSpan.upperBound < tokens.count else { return "" }
    return tokens[phrase.sourceSpan].joined(separator: " ")
}

// MARK: - Where the ayahs part

/// The spot where the ayahs of a repeated phrase part: the words every one of them says, and the ways they
/// go on from there. The place a memoriser slips is where one wording has several ways out.
///
/// The ayahs of one phrase are alike, not identical (two in three differ somewhere inside the phrase), so
/// the junction is not the phrase itself: it is the longest run of words they all share.
struct PhraseJunction: Equatable {
    /// The words every ayah says up to the junction, as the ayah you came from writes them.
    let shared: [String]
    let ways: [PhraseWay]

    /// How many words of each way are read.
    static let depth = 3

    /// Nil where there is nothing to show: fewer than two words are shared by all, or every ayah goes on
    /// the same way. `text` gives an ayah's raw Hafs text for its key.
    static func of(_ phrase: MutashabihatStore.Phrase, originKey: String, text: (String) -> String?) -> PhraseJunction? {
        typealias Word = (shown: String, compared: String, token: Int)
        var places: [(key: String, words: [Word], phraseCount: Int)] = []
        for key in phrase.orderedKeys {
            guard let raw = text(key) else { continue }
            let tokens = WordTokens.tokens(in: raw)
            for span in (phrase.occurrences[key] ?? []).sorted(by: { $0.lowerBound < $1.lowerBound }) {
                guard span.upperBound < tokens.count else { continue }
                // A sajdah or quarter sign standing alone is not a word.
                func words(_ range: ArraySlice<String>) -> [Word] {
                    range.indices.compactMap { index in
                        let word = PhraseWay.plainWord(range[index])
                        return word.isEmpty ? nil : (word, PhraseWay.compared(word), index)
                    }
                }
                let inside = words(tokens[span])
                places.append((key, inside + words(tokens[(span.upperBound + 1)...]), inside.count))
            }
        }
        guard places.count > 1 else { return nil }

        let run = longestSharedRun(places.map { place in place.words.prefix(place.phraseCount).map(\.compared) })
        guard !run.isEmpty else { return nil }
        var ends = places.map { place in (start(of: run, in: place.words.map(\.compared)) ?? 0) + run.count }
        // Past the phrase too, for as long as every ayah still says the same word.
        var length = run.count
        while let next = places[0].words.dropFirst(ends[0]).first?.compared,
              zip(places, ends).allSatisfy({ $0.words.dropFirst($1).first?.compared == next }) {
            ends = ends.map { $0 + 1 }
            length += 1
        }
        guard length >= 2 else { return nil }

        var order: [[String]] = []
        var found: [[String]: PhraseWay] = [:]
        for (place, end) in zip(places, ends) {
            let next = Array(place.words.dropFirst(end).prefix(depth))
            let stops = place.words.count - end <= depth
            let way = next.map(\.compared)
            var places = found[way]?.places ?? [:]
            places[place.key, default: []] += next.map(\.token)
            if let known = found[way] {
                found[way] = PhraseWay(id: 0, words: place.key == originKey ? next.map(\.shown) : known.words,
                                       keys: known.keys.last == place.key ? known.keys : known.keys + [place.key],
                                       places: places,
                                       ends: known.ends && stops, isOrigin: known.isOrigin || place.key == originKey)
            } else {
                order.append(way)
                found[way] = PhraseWay(id: 0, words: next.map(\.shown), keys: [place.key], places: places, ends: stops,
                                       isOrigin: place.key == originKey)
            }
        }
        guard order.count > 1 else { return nil }
        // The way you came by first, then the most travelled, then mushaf order.
        let ways = order.compactMap { found[$0] }.enumerated().sorted { a, b in
            if a.element.isOrigin != b.element.isOrigin { return a.element.isOrigin }
            if a.element.keys.count != b.element.keys.count { return a.element.keys.count > b.element.keys.count }
            return a.offset < b.offset
        }
        let from = places.firstIndex { $0.key == originKey } ?? 0
        return PhraseJunction(
            shared: places[from].words[(ends[from] - length)..<ends[from]].map(\.shown),
            ways: ways.enumerated().map { place, way in
                PhraseWay(id: place, words: way.element.words, keys: way.element.keys, places: way.element.places,
                          ends: way.element.ends, isOrigin: way.element.isOrigin)
            }
        )
    }

    /// The bundled Hafs text of an ayah for its key ("2:34"). Safe from any thread.
    static func hafsText(_ key: String) -> String? {
        let parts = key.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2, let ayah = QuranData.shared.ayah(surah: parts[0], ayah: parts[1]) else { return nil }
        return ayah.rawArabicText(surahId: parts[0], qiraahOverride: "")
    }

    /// The first of an ayah's phrases (the pack's order, longest first) whose ayahs part, and where.
    static func first(in phrases: [MutashabihatStore.Phrase], originKey: String) -> (phrase: MutashabihatStore.Phrase, junction: PhraseJunction)? {
        for phrase in phrases {
            if let junction = of(phrase, originKey: originKey, text: hafsText) { return (phrase, junction) }
        }
        return nil
    }

    /// The longest run of words found in every list, the later one where two are as long; empty when none is.
    private static func longestSharedRun(_ lists: [[String]]) -> [String] {
        guard let shortest = lists.min(by: { $0.count < $1.count }) else { return [] }
        for length in stride(from: shortest.count, to: 0, by: -1) {
            for first in stride(from: shortest.count - length, through: 0, by: -1) {
                let run = Array(shortest[first..<(first + length)])
                if lists.allSatisfy({ start(of: run, in: $0) != nil }) { return run }
            }
        }
        return []
    }

    private static func start(of run: [String], in words: [String]) -> Int? {
        guard words.count >= run.count else { return nil }
        return (0...(words.count - run.count)).first { words[$0..<($0 + run.count)].elementsEqual(run) }
    }
}

/// One way the ayahs go on from the junction, and every ayah that takes it.
struct PhraseWay: Identifiable, Equatable {
    /// The way's place in the list, the ayah you came from first.
    let id: Int
    /// The next words, up to `PhraseJunction.depth`; empty where the ayah ends at the junction.
    let words: [String]
    /// The ayahs that take it, in mushaf order, each once.
    let keys: [String]
    /// Where the way's words stand in each of those ayahs (tokens of its Hafs text), for its row in the list.
    let places: [String: [Int]]
    /// The ayah is over by the last of these words.
    let ends: Bool
    /// The ayah the page was opened from takes this way.
    let isOrigin: Bool

    /// The ayahs of this way beside the page's own, which the map names "This ayah": it was listed by its number
    /// as well (2026-12-31).
    func others(than originKey: String) -> [String] { keys.filter { $0 != originKey } }

    /// The way's colour, on the map and on its words in the ayahs under it. Text colours, 4.5:1 and over on their
    /// card in light and dark: the system's own teal, mint and orange are too faint for words on white.
    var color: Color { Self.colors[id % Self.colors.count] }

    private static let colors: [Color] = [
        (0x0B5CC4, 0x6CB2FF), (0xB04A00, 0xFFA24D), (0x8232B8, 0xCF9BFF), (0x00737F, 0x4FD2DC),
        (0xBF1D5C, 0xFF85B0), (0x4442C2, 0xA5A3FF), (0x7A5532, 0xD3AE85), (0x08754F, 0x5FDDAE),
    ].map { light, dark in
        Color(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }

    /// A word without its waqf signs, or "" for a sign that stands alone.
    static func plainWord(_ word: String) -> String {
        var kept = String.UnicodeScalarView()
        var hasLetter = false
        for scalar in word.unicodeScalars where !waqf.contains(scalar.value) {
            if scalar.properties.isAlphabetic, !scalar.properties.isDiacritic, scalar.value < 0x064B || scalar.value > 0x065F {
                hasLetter = true
            }
            kept.append(scalar)
        }
        return hasLetter ? String(kept) : ""
    }

    /// The word as two ayahs are compared: its letters and vowels, without what only the word after it
    /// changes (the open tanween, the sukoon, the small meem, the madd sign).
    static func compared(_ word: String) -> String {
        var kept = String.UnicodeScalarView()
        for scalar in word.decomposedStringWithCanonicalMapping.unicodeScalars where !dropped.contains(scalar.value) {
            kept.append(openTanween[scalar.value].flatMap(Unicode.Scalar.init) ?? scalar)
        }
        return String(kept).decomposedStringWithCanonicalMapping
    }

    /// The waqf signs, the end of a quarter and the sajdah.
    private static let waqf = Set<UInt32>(0x06D6...0x06DE).union([0x06E9])
    private static let dropped = waqf.union([0x0640, 0x0652, 0x0653, 0x06E1, 0x06E2, 0x06ED])
    private static let openTanween: [UInt32: UInt32] = [0x0657: 0x064B, 0x065E: 0x064C, 0x0656: 0x064D]
}

/// The phrase as one road and the ways that leave it, drawn as a line map: the words all the ayahs
/// share at the junction, then a coloured line to each way they go on. A tap on a way finds it in the list.
struct PhraseWaysMap: View {
    private let settings = Settings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @Environment(\.appearance) private var appearance
    /// The interface's own direction, for the references: the map itself keeps the Arabic's right edge.
    @Environment(\.layoutDirection) private var interfaceDirection

    let junction: PhraseJunction
    /// The ayah the page is about, which its way names "This ayah" and never by its number as well.
    let originKey: String
    /// An ayah's name in the list ("Al-Baqarah 2:275").
    let name: (String) -> String
    /// How many ways show before "Show All".
    var shortCount = 5
    /// What a tap on a way does, for VoiceOver.
    var hint = Text("Finds it in the list below")
    let open: (PhraseWay) -> Void

    @State private var showsAll = false

    /// How many of the shared words lead to the junction.
    private static let leadCount = 4

    private var ways: [PhraseWay] { junction.ways }
    private var shown: [PhraseWay] { showsAll || ways.count <= shortCount + 1 ? ways : Array(ways.prefix(shortCount)) }

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            HStack(spacing: 10) {
                arabic((junction.shared.count > Self.leadCount ? ["…"] : []) + junction.shared.suffix(Self.leadCount),
                       color: appearance.accent)
                PhraseWayRail(color: appearance.accent, trunk: appearance.accent, part: .junction)
                    .frame(width: PhraseWayRail.width)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(junction.shared.joined(separator: " "))

            ForEach(shown) { way in
                Button {
                    settings.hapticFeedback()
                    open(way)
                } label: {
                    row(way, isLast: way.id == shown.last?.id)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(spoken(way))
                .accessibilityHint(hint)
            }

            if shown.count < ways.count {
                Button {
                    settings.hapticFeedback()
                    withAnimation(appearance.reduceAnimations ? nil : .easeInOut(duration: 0.25)) { showsAll = true }
                } label: {
                    Text("Show All \(ways.count) Ways")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(appearance.accent)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
        .environment(\.layoutDirection, .leftToRight)
        .padding(.vertical, 4)
    }

    private func row(_ way: PhraseWay, isLast: Bool) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .trailing, spacing: 2) {
                if way.words.isEmpty {
                    Text("The ayah ends here")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    arabic(way.words, color: way.color)
                }
                Text(places(way))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                    .environment(\.layoutDirection, interfaceDirection)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.vertical, 8)

            PhraseWayRail(color: way.color, trunk: appearance.accent,
                          part: .way(ends: way.ends, isLast: isLast))
                .frame(width: PhraseWayRail.width)
        }
        .frame(minHeight: 44)
        .fixedSize(horizontal: false, vertical: true)
        .contentShape(Rectangle())
    }

    private func arabic(_ words: [String], color: Color) -> some View {
        Text(words.joined(separator: " "))
            .font(.custom(settings.quranArabicFontName(for: nil), size: max(18, CGFloat(settings.fontArabicSize) - 6)))
            .arabicFontDesign(custom: true)
            .foregroundColor(color)
            .multilineTextAlignment(.trailing)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .trailing)
    }

    /// The first two places by name, then how many more.
    private func places(_ way: PhraseWay) -> String {
        let others = way.others(than: originKey)
        var parts = others.prefix(2).map(name)
        if others.count > 2 { parts.append(String(localized: "\(others.count - 2) more")) }
        if way.isOrigin { parts.insert(String(localized: "This ayah"), at: 0) }
        return parts.joined(separator: " · ")
    }

    private func spoken(_ way: PhraseWay) -> String {
        var parts = way.words.isEmpty ? [] : [way.words.joined(separator: " ")]
        if way.ends { parts.append(String(localized: "The ayah ends here")) }
        return (parts + [places(way)]).joined(separator: ", ")
    }
}

/// The map's line beside one row: the road runs down the right edge, and a way curves off it to its stop.
private struct PhraseWayRail: View {
    enum Part: Equatable {
        case junction
        /// `ends` draws a buffer in place of the stop: the ayah is over. The road stops at the last way.
        case way(ends: Bool, isLast: Bool)
    }

    static let width: CGFloat = 34

    let color: Color
    let trunk: Color
    let part: Part

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let road = size.width - 9
            let middle = size.height / 2
            switch part {
            case .junction:
                line { $0.move(to: CGPoint(x: road, y: middle)); $0.addLine(to: CGPoint(x: road, y: size.height)) }
                    .stroke(trunk, style: Self.stroke)
                Circle()
                    .fill(Color(.secondarySystemGroupedBackground))
                    .overlay(Circle().strokeBorder(trunk, lineWidth: 4))
                    .frame(width: 18, height: 18)
                    .position(x: road, y: middle)
            case .way(let ends, let isLast):
                if !isLast {
                    line { $0.move(to: CGPoint(x: road, y: 0)); $0.addLine(to: CGPoint(x: road, y: size.height)) }
                        .stroke(trunk, style: Self.stroke)
                }
                let bend = min(14, middle)
                line {
                    $0.move(to: CGPoint(x: road, y: isLast ? 0 : middle - bend))
                    $0.addLine(to: CGPoint(x: road, y: middle - bend))
                    $0.addQuadCurve(to: CGPoint(x: road - bend, y: middle), control: CGPoint(x: road, y: middle))
                    $0.addLine(to: CGPoint(x: 6, y: middle))
                }
                .stroke(color, style: Self.stroke)
                if ends {
                    Capsule().fill(color).frame(width: 5, height: 18).position(x: 5, y: middle)
                } else {
                    Circle().fill(color).frame(width: 12, height: 12).position(x: 6, y: middle)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private static let stroke = StrokeStyle(lineWidth: 4, lineCap: .butt, lineJoin: .round)

    private func line(_ draw: (inout Path) -> Void) -> Path {
        var path = Path()
        draw(&path)
        return path
    }
}

// MARK: - The phrases of one ayah

/// The surahs a phrase is in, as marks along the 114, al-Fatihah at the right. One small drawing, for a row of
/// a long list; the phrase's own page gives it a finger.
struct PhraseSurahStrip: View {
    let phrase: MutashabihatStore.Phrase
    var tap: ((Int) -> Void)? = nil
    var isRead = false

    @Environment(\.appearance) private var appearance

    private var height: CGFloat { isRead ? 22 : 12 }

    var body: some View {
        let counts = phrase.occurrences.reduce(into: [Int: Int]()) { counts, place in
            if let surah = place.key.split(separator: ":").first.flatMap({ Int($0) }) { counts[surah, default: 0] += place.value.count }
        }
        HeightFromWidth(height: { _ in height }) {
            GeometryReader { geometry in
                let size = geometry.size, step = size.width / 114, wide = max(step, 3.5)
                let left = { (surah: Int) in min(max(size.width - step * (CGFloat(surah) - 0.5) - wide / 2, 0), size.width - wide) }
                ZStack(alignment: .topLeading) {
                    Canvas { context, _ in
                        context.fill(Path(roundedRect: CGRect(x: 0, y: size.height / 2 - 1.5, width: size.width, height: 3), cornerRadius: 1.5),
                                     with: .color(Color.primary.opacity(0.1)))
                        for surah in counts.keys {
                            context.fill(Path(roundedRect: CGRect(x: left(surah), y: 0, width: wide, height: size.height), cornerRadius: 1.5),
                                         with: .color(appearance.accent.opacity(0.85)))
                        }
                    }
                    if isRead {
                        PictureScrub<Int>(find: { point in
                            let spots = counts.keys.map { PictureSpot(id: $0, frame: CGRect(x: left($0), y: 0, width: wide, height: size.height), corner: 1.5) }
                            return spots.min { abs($0.frame.midX - point.x) < abs($1.frame.midX - point.x) }
                        }, callout: { surah in
                            let count = counts[surah] ?? 0
                            return DataCallout("\(surah). \(QuranData.shared.surah(surah)?.displayName ?? "")",
                                               value: count == 1 ? String(localized: "\(count) time") : String(localized: "\(count) times"))
                        }, tap: tap)
                    }
                }
            }
        }
        // The line under it says how many surahs.
        .accessibilityHidden(true)
    }
}

/// The rows of the Similar Ayahs sheet's "Repeated Phrases" tab: each phrase this ayah shares, with
/// how widely it repeats, opening the full list of its occurrences.
struct MutashabihatRows: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var quranData = QuranData.shared

    let surahNumber: Int
    let ayahNumber: Int
    let phrases: [MutashabihatStore.Phrase]

    private var originKey: String { "\(surahNumber):\(ayahNumber)" }

    var body: some View {
        ForEach(phrases) { phrase in
            NavigationLink {
                LazyDestination {
                    PhraseOccurrencesView(phrase: phrase, originKey: originKey)
                }
            } label: {
                VStack(alignment: .trailing, spacing: 6) {
                    Text(mutashabihPhraseText(phrase, quranData: quranData))
                        .font(.custom(settings.quranArabicFontName(for: nil), size: CGFloat(settings.fontArabicSize) - 4))
                        .arabicFontDesign(custom: true)
                        .foregroundColor(settings.accentColor.color)
                        .multilineTextAlignment(.trailing)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                        .environment(\.layoutDirection, .leftToRight)

                    if phrase.surahCount > 1 { PhraseSurahStrip(phrase: phrase) }

                    Text(Self.summary(phrase))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 4)
            }
        }
    }

    static func summary(_ phrase: MutashabihatStore.Phrase) -> String {
        let times = phrase.count == 1 ? String(localized: "once") : String(localized: "\(phrase.count) times")
        let ayahs = phrase.ayahCount == 1 ? String(localized: "1 ayah") : String(localized: "\(phrase.ayahCount) ayahs")
        let surahs = phrase.surahCount == 1 ? String(localized: "1 surah") : String(localized: "\(phrase.surahCount) surahs")
        return String(localized: "Repeated \(times) in \(ayahs) across \(surahs)")
    }
}

// MARK: - Every occurrence of one phrase

/// All the places one phrase occurs, in mushaf order, the phrase tinted in each ayah so the words
/// around it - what changes from one occurrence to the next - can be read against each other.
struct PhraseOccurrencesView: View {
    private let settings = Settings.shared
    @Environment(\.appearance) private var appearance
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var quranData = QuranData.shared

    let phrase: MutashabihatStore.Phrase
    /// The ayah the list was opened from, marked in the list.
    var originKey: String? = nil
    /// An ayah of it to open on: a way tapped on the Similar Ayahs sheet's map.
    var landing: String? = nil
    /// The ayah rows' sheet host (`ListedAyahRow`): the ⋯ menu's and the hold's sheets.
    @State private var rowSheet: AyahRowSheetRequest?
    /// The reader's Compact switch (`SurahView.compactRows`, the same key), at the top of the ayahs.
    @AppStorage("quranSurahSearchCompact") private var compactRows = false
    /// What each ayah says differently, and the map, worked out once: every tap on the page compared all the ayahs
    /// again, word by word (up to 70 of them; 2026-12-28).
    @State private var memo = YouMemo()

    private struct Row: Identifiable {
        let key: String
        let surah: Surah
        let ayah: Ayah
        let tokens: [Int]
        /// The words it goes its own way with, in its way's colour on the map.
        var contrast: [PaintedWords] = []
        var id: String { key }
    }

    /// Every ayah's words where it goes its own way, in the colour its way has on the map: the ayah you came from
    /// too, and every other, so the same words are the same colour in both places. It used to be orange on what an
    /// ayah says that yours does not, and only where at most half its words differed, so one ayah of a list was
    /// coloured and the ones beside it were not (Abu, 2026-12-29: "why is only one of them colored but not the
    /// others").
    private func rows(_ junction: PhraseJunction?) -> [Row] {
        phrase.orderedKeys.compactMap { key in
            let parts = key.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2, let surah = quranData.surah(parts[0]),
                  let ayah = quranData.ayah(surah: parts[0], ayah: parts[1]) else { return nil }
            let contrast = (junction?.ways ?? []).compactMap { way in
                way.places[key].flatMap { $0.isEmpty ? nil : PaintedWords(words: $0, color: way.color) }
            }
            return Row(key: key, surah: surah, ayah: ayah, tokens: (phrase.occurrences[key] ?? []).flatMap { Array($0) },
                       contrast: contrast)
        }
    }

    /// Where the phrase's ayahs part, for the map.
    private var junction: PhraseJunction? {
        // In an array: the memo cannot hold "no map" (nil) by itself.
        memo("junction.\(quranData.quran.count)") {
            [PhraseJunction.of(phrase, originKey: originKey ?? phrase.sourceKey, text: PhraseJunction.hafsText)]
        }[0]
    }

    var body: some View {
        let junction = junction
        let list = rows(junction)
        ScrollViewReader { proxy in
        List {
            Section {
                VStack(alignment: .trailing, spacing: 6) {
                    Text(mutashabihPhraseText(phrase, quranData: quranData))
                        .font(.custom(settings.quranArabicFontName(for: nil), size: CGFloat(settings.fontArabicSize)))
                        .arabicFontDesign(custom: true)
                        .foregroundColor(settings.accentColor.color)
                        .multilineTextAlignment(.trailing)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                        .environment(\.layoutDirection, .leftToRight)

                    if phrase.surahCount > 1 {
                        PhraseSurahStrip(phrase: phrase, tap: { surah in
                            guard let row = list.first(where: { $0.surah.id == surah }) else { return }
                            withAnimation(appearance.reduceAnimations ? nil : .easeInOut(duration: 0.35)) { proxy.scrollTo(row.key, anchor: .center) }
                        }, isRead: true)
                    }

                    Text(MutashabihatRows.summary(phrase))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 4)
            }

            if let junction {
                Section(header: SectionPillHeader(title: String(localized: "WHERE THEY PART"), count: junction.ways.count),
                        footer: Text("All these ayahs share the words at the top, then each line goes its own way. When you recite from memory, slow down at this spot.")) {
                    PhraseWaysMap(junction: junction, originKey: originKey ?? phrase.sourceKey,
                                  name: { key in list.first { $0.key == key }.map { "\($0.surah.displayName) \(key)" } ?? key },
                                  open: { way in
                                      guard let key = way.keys.first(where: { $0 == originKey }) ?? way.keys.first else { return }
                                      withAnimation(appearance.reduceAnimations ? nil : .easeInOut(duration: 0.35)) {
                                          proxy.scrollTo(key, anchor: .center)
                                      }
                                  })
                }
            }

            Section(header: SectionPillHeader(title: String(localized: "OCCURRENCES"), count: list.count, compactToggle: $compactRows)) {
                // The reader's own row (`ListedAyahRow`), the phrase in the accent and the way the ayah goes on
                // in the map's colour: the ⋯ and the hold carry Share, Copy, Tafsir and the rest, as in the Quran tab.
                ForEach(list) { row in
                    ListedAyahRow(surah: row.surah, ayah: row.ayah,
                                  caption: row.key == (originKey ?? phrase.sourceKey) ? String(localized: "This ayah") : nil,
                                  markedWords: row.tokens, contrastWords: row.contrast,
                                  compact: compactRows, sheet: $rowSheet)
                        .id(row.id)
                }
            }

            Section(footer:
                Text(junction == nil
                     ? "Repeated phrases from the Quranic Universal Library's Mutashabihat ul Quran. The words in the app's color are the shared phrase."
                     : "Repeated phrases from the Quranic Universal Library's Mutashabihat ul Quran. The words in the app's color are the shared phrase. The words in another color are where each ayah goes its own way, in the color it has at the top.")
            ) { EmptyView() }
        }
        .applyConditionalListStyle()
        .navigationTitle("Repeated Phrase")
        .navigationBarTitleDisplayMode(.inline)
        .listedAyahSheets($rowSheet)
        .task {
            guard let landing else { return }
            // Once the page has slid in: a scroll during the push is thrown away.
            try? await Task.sleep(nanoseconds: 450_000_000)
            withAnimation(appearance.reduceAnimations ? nil : .easeInOut(duration: 0.35)) { proxy.scrollTo(landing, anchor: .center) }
        }
        }
    }
}
#endif
