#if os(iOS) && HAS_QURAN
import SwiftUI

// The drawings inside the Tajweed Foundations pages (2026-12-22): each rule's page carries the picture that
// shows it. The madd ruler, the rule wheel and the two letters side by side are the ones Tajweed in
// Pictures draws; the rest are here. Every number is counted from the Hafs text of this app when
// the page opens, and the count is kept for the next page.

// MARK: - What is counted

/// The marks of the Hafs text the pages' charts are made of.
struct TajweedMarkBook: Sendable, Equatable {
    static let bouncing: [Character] = ["ق", "ط", "ب", "ج", "د"]

    /// A bouncing letter with a sukoon on it, in the middle of a word or at its end. Where it merges into the next letter the text writes none.
    var inside: [Character: Int] = [:]
    /// A bouncing letter an ayah ends on, so a reader who stops there bounces it.
    var ending: [Character: Int] = [:]

    var sukoon = 0, circle = 0, stopOnly = 0
    /// A noon or a meem with no mark at all.
    var bare = 0

    /// The two strokes stacked, staggered, or one stroke with a small meem: by the vowel, a, u, i.
    var stacked = [0, 0, 0], staggered = [0, 0, 0], meem = [0, 0, 0]

    /// What a word that opens on a connecting hamza is started with: a, i, u.
    var starts = [0, 0, 0]

    static func make(_ quran: [Surah]) -> TajweedMarkBook { make(texts: quran.flatMap { $0.ayahs.map(\.textHafs) }) }

    static func make(texts: [String]) -> TajweedMarkBook {
        var book = TajweedMarkBook()
        for text in texts { book.read(text) }
        return book
    }

    private static func isLetter(_ value: UInt32) -> Bool { (0x0621 ... 0x064A).contains(value) && value != 0x0640 || value == 0x0671 }

    private mutating func read(_ text: String) {
        let scalars = Array(text.unicodeScalars.map(\.value))
        var last: UInt32 = 0, vowel: UInt32 = 0, lastIsHeld = false, connected = false
        for (index, value) in scalars.enumerated() {
            let next = scalars.indices.contains(index + 1) ? scalars[index + 1] : 0x20
            if value == 0x20 || value == 0xA0 { connected = false }
            if Self.isLetter(value) {
                last = value; vowel = 0; lastIsHeld = false
                if value == 0x0646 || value == 0x0645, next == 0x20 || next == 0xA0 || Self.isLetter(next) { bare += 1 }
                // The second of ٱلِٱسۡمُ (49:11) is inside its word: nothing starts on it.
                if value == 0x0671, !connected { connected = true; start(scalars, index) }
                continue
            }
            switch value {
            case 0x064E, 0x064F, 0x0650: vowel = value
            case 0x06E1:
                sukoon += 1
                if let letter = Unicode.Scalar(last).map(Character.init), Self.bouncing.contains(letter) { inside[letter, default: 0] += 1 }
            case 0x0652: circle += 1
            // A letter said by its name (the qaf of 42:2) ends on the name's last letter, not on its own.
            case 0x0653: lastIsHeld = true
            case 0x06E0: stopOnly += 1
            case 0x064B: stacked[0] += 1
            case 0x064C: stacked[1] += 1
            case 0x064D: stacked[2] += 1
            case 0x0657: staggered[0] += 1
            case 0x065E: staggered[1] += 1
            case 0x0656: staggered[2] += 1
            // Over a noon that has no vowel the small meem is the noon's own; beside a vowel it is a tanween.
            case 0x06E2, 0x06ED:
                if let at = [0x064E: 0, 0x064F: 1, 0x0650: 2][vowel] { meem[at] += 1 }
            default: break
            }
        }
        if !lastIsHeld, let letter = Unicode.Scalar(last).map(Character.init), Self.bouncing.contains(letter) { ending[letter, default: 0] += 1 }
    }

    /// The word from its connecting hamza on: "a" before the laam of al-, "u" where a verb's third letter has
    /// a dammah of its own, "i" for the rest, the six nouns and the verbs whose dammah is a plural's among them.
    private mutating func start(_ scalars: [UInt32], _ from: Int) {
        var letters: [(letter: UInt32, marks: [UInt32])] = []
        for value in scalars[from...] {
            if value == 0x20 || value == 0xA0 { break }
            if Self.isLetter(value) { letters.append((value, [])) } else if !letters.isEmpty { letters[letters.count - 1].marks.append(value) }
        }
        guard letters.count > 2 else { return }
        let word = String(String.UnicodeScalarView(letters.compactMap { Unicode.Scalar($0.letter) }))
        // Al-, unless the laam is a verb's own: iltaqa and its sisters (before a taa the laam of al- is silent,
        // and theirs is not), and il'an and ilghaw, the two commands that open the same way.
        let ownLaam = letters[2].letter == 0x062A && letters[1].marks.contains(0x06E1) || word == "ٱلعنهم" || word == "ٱلغوا"
        if letters[1].letter == 0x0644, !ownLaam { starts[0] += 1; return }
        let kasrah = ["ٱسم", "ٱمر", "ٱبن", "ٱثن", "ٱمشوا", "ٱقضوا", "ٱئتوا", "ٱئتون", "ٱمضوا", "ٱهدوهم"].contains { word.hasPrefix($0) }
        let third = letters[1].marks.contains(0x0651) ? letters[1] : letters[2]
        starts[!kasrah && third.marks.contains(0x064F) ? 2 : 1] += 1
    }
}

/// The counts the pages share, made once while the app runs.
@MainActor
enum TajweedArtCounts {
    struct Counts: Equatable {
        static func == (a: Self, b: Self) -> Bool { a.marks == b.marks }
        let marks: TajweedMarkBook
        let wheel: RuleWheelBook
    }

    private(set) static var kept: Counts?

    static func counted() async -> Counts {
        if let kept { return kept }
        QuranData.shared.ensureLoading()
        await QuranData.shared.waitUntilCoreLoaded()
        let quran = QuranData.shared.quran
        let made = await Task.detached(priority: .userInitiated) {
            Counts(marks: .make(quran), wheel: .make(quran))
        }.value
        kept = made
        return made
    }
}

// MARK: - The card

/// One drawing of a rule's page, on the ground every figure of an article stands on.
struct TajweedArt: View {
    enum Kind: Equatable {
        case wheel(RuleWheelBook.Wheel)
        /// The wheel with one rule's arc lit, for the lesson of that rule.
        case arc(RuleWheelBook.Wheel, RuleWheelBook.Rule)
        /// Some of the six madds, by `MaddRuler`'s ids.
        case someMadds([String])
        case madds, laazim, compare, echo, bounces, lips, tanween, sukoon, starts, stops
    }

    @Environment(\.appearance) private var appearance
    @State private var counts = TajweedArtCounts.kept
    let kind: Kind

    init(_ kind: Kind) { self.kind = kind }

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 11) {
            ArticleCardTitle(text: title, systemImage: symbol, accent: accent)
            drawing
            Text(note.localizedDigits).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 13).padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.5))
        .sharesArticleCard(title)
        .articleCardMargin()
        .task {
            guard counts == nil, needsCounts else { return }
            counts = await TajweedArtCounts.counted()
        }
    }

    private var needsCounts: Bool {
        switch kind {
        case .madds, .someMadds, .laazim, .compare, .echo, .lips, .stops: return false
        default: return true
        }
    }

    private var title: String {
        switch kind {
        case .wheel, .arc: return String(localized: "What the next letter does")
        case .madds: return String(localized: "How long each madd is held")
        case .someMadds: return String(localized: "How long it is held")
        case .laazim: return String(localized: "After the six counts")
        case .compare: return String(localized: "What tells two letters apart")
        case .echo: return String(localized: "What the bounce sounds like")
        case .bounces: return String(localized: "How often each one bounces")
        case .lips: return String(localized: "What the lips do")
        case .tanween: return String(localized: "How the Quran writes its tanweens")
        case .sukoon: return String(localized: "Four marks, four instructions")
        case .starts: return String(localized: "What each one starts with")
        case .stops: return String(localized: "What each stop leaves behind")
        }
    }

    private var symbol: String {
        switch kind {
        case .wheel, .arc: return "circle.dotted"
        case .madds, .someMadds: return "metronome"
        case .laazim: return "timer"
        case .compare: return "arrow.left.arrow.right"
        case .echo: return "waveform"
        case .bounces: return "chart.bar"
        case .lips: return "mouth"
        case .tanween: return "chart.bar.xaxis"
        case .sukoon: return "square.grid.2x2"
        case .starts: return "circle.grid.3x3"
        case .stops: return "link"
        }
    }

    private var note: String {
        switch kind {
        case .wheel, .arc: return String(localized: "Touch a letter. The bar behind it is how often the two meet in the Quran.")
        case .madds, .someMadds: return String(localized: "Tap a madd to count it out. Solid is its shortest, pale as far as it may go. Keep one length through a whole recitation.")
        case .laazim: return String(localized: "Tap a line to count it out. A numbered box is one count. A pale box is a letter that is only said, not held.")
        case .compare: return String(localized: "Where the two dots part, the letters differ. Pick any two, or shuffle the pairs people mix up.")
        case .echo: return String(localized: "A drawing of the sound of ahad, not a recording. The bounce is short and has no vowel in it.")
        case .bounces: return String(localized: "Counted from the Hafs text: the letter with a sukoon on it, and the letter an ayah ends on, where stopping makes the bounce stronger.")
        case .lips: return String(localized: "Up and down, never pulled to the sides. Only the dammah and the waaw push them forward.")
        case .tanween: return String(localized: "Stacked strokes are said clearly. Staggered ones merge into the next letter or hide before it. A small meem turns the noon into a meem.")
        case .sukoon: return String(localized: "How many times the Hafs text writes each one.")
        case .starts: return String(localized: "Each dot is about 50 of the places the Quran writes Hamzatul-WaSl.")
        case .stops: return String(localized: "The colored block is what you have read, the pale one is what comes next.")
        }
    }

    @ViewBuilder
    private var drawing: some View {
        switch kind {
        case .madds: MaddRuler()
        case .someMadds(let ids): MaddRuler(only: ids)
        case .laazim: MaddLaazimCounts()
        case .compare: LetterCompare()
        case .echo: BounceWaves()
        case .lips: LipShapes()
        case .stops: StopKinds()
        default:
            if let counts {
                switch kind {
                case .wheel(let wheel): RuleWheelView(book: counts.wheel, only: wheel)
                case .arc(let wheel, let rule): RuleWheelView(book: counts.wheel, only: wheel, lit: rule)
                case .bounces: BounceCounts(marks: counts.marks)
                case .tanween: TanweenBars(marks: counts.marks)
                case .sukoon: SukoonMarks(marks: counts.marks)
                case .starts: StartDots(starts: counts.marks.starts)
                default: EmptyView()
                }
            } else {
                // The room the drawing takes, so nothing under it moves when the count lands.
                Color.clear.frame(height: 220)
            }
        }
    }
}

/// A letter or a word of the mushaf inside a drawing.
private struct MushafInk: View {
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let text: String
    let size: CGFloat
    var color: Color = .primary

    var body: some View {
        Text(verbatim: text)
            .font(.custom(Settings.shared.quranArabicFontName(for: nil), size: size, relativeTo: .title3))
            .arabicFontDesign(custom: true)
            .foregroundStyle(color)
            .lineLimit(1).minimumScaleFactor(0.6)
    }
}

/// A colour and what it stands for.
private struct ArtKey: View {
    let items: [(Color, String)]

    var body: some View {
        FlowLayout(spacing: 12) {
            ForEach(items.indices, id: \.self) { index in
                HStack(spacing: 5) {
                    Circle().fill(items[index].0).frame(width: 8, height: 8)
                    Text(items[index].1).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }
}

// MARK: - The bounce

/// أَحَدۡ said three ways: cut off, bounced, and with a vowel put on the end of it.
private struct BounceWaves: View {
    private enum Way: Int, CaseIterable { case cut, bounce, vowel
        var name: String {
            switch self {
            case .cut: return String(localized: "Cut off")
            case .bounce: return String(localized: "Qalqalah")
            case .vowel: return String(localized: "A vowel added")
            }
        }
    }

    var body: some View {
        let right = TajweedLegendCategory.qalqalah.color
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Way.allCases, id: \.rawValue) { way in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Image(systemName: way == .bounce ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.caption).foregroundStyle(way == .bounce ? right : Color.secondary)
                        Text(way.name).font(.subheadline.weight(.semibold))
                    }
                    Canvas { context, size in Self.draw(context, size, way, right) }
                        .frame(height: 46)
                        .environment(\.layoutDirection, .leftToRight)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// Two short vowels with the haa's breath between them, the dal closing, then what each way leaves.
    private static func draw(_ context: GraphicsContext, _ size: CGSize, _ way: Way, _ lit: Color) {
        let middle = size.height / 2, bars = Int(size.width / 4)
        var ground = Path(); ground.move(to: CGPoint(x: 0, y: middle)); ground.addLine(to: CGPoint(x: size.width, y: middle))
        context.stroke(ground, with: .color(.primary.opacity(0.12)), lineWidth: 1)
        func hill(_ t: Double, _ from: Double, _ to: Double) -> Double { t <= from || t >= to ? 0 : sin((t - from) / (to - from) * .pi) }
        for index in 0 ..< bars {
            let t = (Double(index) + 0.5) / Double(bars), ripple = 0.72 + 0.28 * abs(sin(Double(index) * 1.9))
            var high = max(hill(t, 0.02, 0.24), hill(t, 0.32, 0.56)) * 0.95 * ripple
            high = max(high, hill(t, 0.22, 0.36) * 0.26 * ripple)
            var tail = 0.0
            switch way {
            case .cut: break
            case .bounce: tail = hill(t, 0.62, 0.72) * 0.5 * ripple
            case .vowel: tail = hill(t, 0.62, 0.90) * 0.92 * ripple
            }
            let share = max(high, tail)
            guard share > 0.02 else { continue }
            let half = CGFloat(share) * size.height * 0.48, x = CGFloat(t) * size.width
            context.fill(Path(roundedRect: CGRect(x: x - 1.2, y: middle - half, width: 2.4, height: half * 2), cornerRadius: 1.2),
                         with: .color(tail > high ? (way == .bounce ? lit : Color(.systemGray)) : .primary.opacity(0.42)))
        }
        if way != .vowel {
            // Where the letter has closed and nothing is said.
            let from = way == .bounce ? 0.74 : 0.60
            var quiet = Path(); quiet.move(to: CGPoint(x: size.width * from, y: middle)); quiet.addLine(to: CGPoint(x: size.width * 0.97, y: middle))
            context.stroke(quiet, with: .color(.primary.opacity(0.3)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [2, 4]))
        }
    }
}

/// The five letters, each with how often it bounces inside a word and at the end of an ayah.
private struct BounceCounts: View {
    let marks: TajweedMarkBook

    var body: some View {
        let color = TajweedLegendCategory.qalqalah.color
        let top = Double(marks.inside.values.max() ?? 1)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(TajweedMarkBook.bouncing, id: \.self) { letter in
                    let inside = marks.inside[letter] ?? 0, ending = marks.ending[letter] ?? 0
                    VStack(spacing: 5) {
                        HStack(alignment: .bottom, spacing: 3) {
                            column(inside, top, color.opacity(0.45))
                            column(ending, top, color)
                        }
                        MushafInk(text: "\(letter)\u{06E1}", size: 26)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(verbatim: String(letter)))
                    .accessibilityValue("\(String(localized: "With a sukoon")) \(inside.formatted()), \(String(localized: "Ending an ayah")) \(ending.formatted())")
                }
            }
            ArtKey(items: [(color.opacity(0.45), String(localized: "With a sukoon")), (color, String(localized: "Ending an ayah"))])
        }
    }

    private func column(_ count: Int, _ top: Double, _ color: Color) -> some View {
        VStack(spacing: 3) {
            Text(count.formatted()).font(.system(size: 10, weight: .semibold)).monospacedDigit().foregroundStyle(.secondary).fixedSize()
            RoundedRectangle(cornerRadius: 4, style: .continuous).fill(color).frame(width: 20, height: max(3, 110 * CGFloat(Double(count) / top)))
        }
        .frame(minWidth: 26)
    }
}

// MARK: - The lips

/// The mouth from the front for the three vowels and the meem.
private struct LipShapes: View {
    @Environment(\.dynamicTypeSize) private var typeSize

    private static let shapes: [(MakhrajLipShape, String, String, String)] = [
        (.open, "\u{0628}\u{064E}", String(localized: "Fathah"), String(localized: "The mouth opens")),
        (.lowered, "\u{0628}\u{0650}", String(localized: "Kasrah"), String(localized: "The jaw lowers")),
        (.rounded, "\u{0628}\u{064F}", String(localized: "Dammah"), String(localized: "The lips round")),
        (.closed, "\u{0645}\u{06E1}", RuleWheelBook.Wheel.meem.title, String(localized: "The lips close")),
    ]

    var body: some View {
        SummaryTileGrid(columns: typeSize.isAccessibilitySize ? 1 : 2, spacing: 8, columnSpacing: 8) {
            ForEach(Self.shapes.indices, id: \.self) { index in
                let shape = Self.shapes[index]
                VStack(spacing: 6) {
                    MakhrajDetailView(picture: .lips(shape.0)).frame(maxWidth: 118)
                    HStack(spacing: 8) {
                        Text(shape.2).font(.subheadline.weight(.semibold))
                        MushafInk(text: shape.1, size: 24)
                    }
                    Text(shape.3).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.05)))
                .accessibilityElement(children: .combine)
            }
        }
    }
}

// MARK: - The tanweens

/// Each tanween as a whole bar, split by the way the mushaf writes it.
private struct TanweenBars: View {
    let marks: TajweedMarkBook

    var body: some View {
        let inks = [RuleWheelBook.Rule.clear.color, RuleWheelBook.Rule.mergeNasal.color, RuleWheelBook.Rule.turn.color]
        VStack(alignment: .leading, spacing: 14) {
            row(0, String(localized: "Fathatayn"), ["\u{0628}\u{064B}\u{0627}", "\u{0628}\u{0657}\u{0627}", "\u{0628}\u{064E}\u{06E2}\u{0627}"], inks)
            row(1, String(localized: "Dammatayn"), ["\u{0628}\u{064C}", "\u{0628}\u{065E}", "\u{0628}\u{064F}\u{06E2}"], inks)
            row(2, String(localized: "Kasratayn"), ["\u{0628}\u{064D}", "\u{0628}\u{0656}", "\u{0628}\u{0650}\u{06ED}"], inks)
            ArtKey(items: [(inks[0], String(localized: "Stacked: said clearly")), (inks[1], String(localized: "Staggered: merged or hidden")), (inks[2], String(localized: "Small meem: turned into a meem"))])
        }
    }

    private func row(_ index: Int, _ name: String, _ glyphs: [String], _ inks: [Color]) -> some View {
        let counts = [marks.stacked[index], marks.staggered[index], marks.meem[index]], all = max(counts.reduce(0, +), 1)
        return VStack(alignment: .leading, spacing: 6) {
            Text(name).font(.subheadline.weight(.semibold))
            GeometryReader { geometry in
                HStack(spacing: 2) {
                    ForEach(0 ..< 3, id: \.self) { part in
                        RoundedRectangle(cornerRadius: 4, style: .continuous).fill(inks[part])
                            .frame(width: max(4, (geometry.size.width - 4) * CGFloat(counts[part]) / CGFloat(all)))
                    }
                }
            }
            .frame(height: 14)
            HStack(spacing: 0) {
                ForEach(0 ..< 3, id: \.self) { part in
                    HStack(spacing: 6) {
                        Circle().fill(inks[part]).frame(width: 7, height: 7)
                        MushafInk(text: glyphs[part], size: 24)
                        Text(counts[part].formatted()).font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(.secondary)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            // Three to a line: past this a count would break in two.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The sukoons

private struct SukoonMarks: View {
    let marks: TajweedMarkBook
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let tiles: [(String, String, Int, Color)] = [
            ("\u{0628}\u{06E1}", String(localized: "Read it, with no vowel"), marks.sukoon, DataPalette.categorical(0)),
            ("\u{0627}\u{0652}", String(localized: "Skip it"), marks.circle, DataPalette.categorical(7)),
            ("\u{0627}\u{06E0}", String(localized: "Read it only if you stop"), marks.stopOnly, DataPalette.categorical(3)),
            ("\u{0646}", String(localized: "No mark on a noon or a meem: a rule is at work"), marks.bare, DataPalette.categorical(2)),
        ]
        SummaryTileGrid(columns: typeSize.isAccessibilitySize ? 1 : 2, spacing: 8, columnSpacing: 8) {
            ForEach(tiles.indices, id: \.self) { index in
                let tile = tiles[index]
                VStack(spacing: 4) {
                    MushafInk(text: tile.0, size: 40, color: tile.3).frame(height: 62)
                    Text(tile.1).font(.footnote.weight(.semibold)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Text(tile.2.formatted()).font(.title3.weight(.bold)).monospacedDigit().foregroundStyle(tile.3)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(tile.3.opacity(0.10)))
                .accessibilityElement(children: .combine)
            }
        }
    }
}

// MARK: - The connecting hamza

/// Every word that opens on it as a field of dots, coloured by the vowel it is started with.
private struct StartDots: View {
    let starts: [Int]

    private static let each = 50
    private static let inks = [DataPalette.categorical(0), DataPalette.categorical(3), DataPalette.categorical(4)]

    var body: some View {
        let dots = starts.map { Int((Double($0) / Double(Self.each)).rounded()) }, all = dots.reduce(0, +)
        VStack(alignment: .leading, spacing: 14) {
            Canvas { context, size in
                let columns = 30, cell = size.width / CGFloat(columns), dot = cell * 0.68
                for index in 0 ..< all {
                    let kind = index < dots[0] ? 0 : index < dots[0] + dots[1] ? 1 : 2
                    let box = CGRect(x: CGFloat(index % columns) * cell + (cell - dot) / 2, y: CGFloat(index / columns) * cell + (cell - dot) / 2, width: dot, height: dot)
                    context.fill(Path(ellipseIn: box), with: .color(Self.inks[kind]))
                }
            }
            .aspectRatio(30 / CGFloat(max((all + 29) / 30, 1)), contentMode: .fit)
            .accessibilityHidden(true)

            row(0, "\u{0671}\u{0644}\u{06E1}\u{0643}\u{0650}\u{062A}\u{064E}\u{0670}\u{0628}\u{064F}", "al-kitābu", String(localized: "Starts with \u{201C}a\u{201D}: the word opens with al-"))
            row(1, "\u{0671}\u{0647}\u{06E1}\u{062F}\u{0650}\u{0646}\u{064E}\u{0627}", "ihdinā", String(localized: "Starts with \u{201C}i\u{201D}: the nouns, and most verbs"))
            row(2, "\u{0671}\u{0630}\u{06E1}\u{0643}\u{064F}\u{0631}\u{064F}\u{0648}\u{0627}\u{0652}", "udhkurū", String(localized: "Starts with \u{201C}u\u{201D}: a verb whose third letter has a dammah"))
        }
    }

    private func row(_ kind: Int, _ word: String, _ latin: String, _ says: String) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Circle().fill(Self.inks[kind]).frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 1) {
                Text(says).font(.footnote).fixedSize(horizontal: false, vertical: true)
                Text(starts[kind].formatted()).font(.footnote.weight(.bold)).monospacedDigit().foregroundStyle(.secondary)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 0) {
                MushafInk(text: word, size: 24)
                Text(verbatim: latin).font(.caption2).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The kinds of stop

/// The four stops as two blocks of meaning: apart, joined by a thread, leaning on one another, and broken.
private struct StopKinds: View {
    private static let kinds: [(String, String, String, Color)] = [
        ("تَامّ", String(localized: "waqf.kind.complete", defaultValue: "Complete", comment: "A kind of stop in recitation: waqf tāmm."), String(localized: "Nothing is left hanging"), DataPalette.categorical(5)),
        ("كَافٍ", String(localized: "waqf.kind.sufficient", defaultValue: "Sufficient", comment: "A kind of stop in recitation: waqf kāfī."), String(localized: "Said in full, and the subject goes on"), DataPalette.categorical(0)),
        ("حَسَن", String(localized: "waqf.kind.good", defaultValue: "Good", comment: "A kind of stop in recitation: waqf ḥasan."), String(localized: "It makes sense, but the next part leans on it"), DataPalette.categorical(3)),
        ("قَبِيح", String(localized: "waqf.kind.bad", defaultValue: "Bad", comment: "A kind of stop in recitation: waqf qabīḥ."), String(localized: "The meaning breaks"), DataPalette.categorical(7)),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Self.kinds.indices, id: \.self) { index in
                let kind = Self.kinds[index]
                HStack(alignment: .center, spacing: 12) {
                    Canvas { context, size in Self.draw(context, size, index, kind.3) }.frame(width: 118, height: 40)
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(kind.1).font(.subheadline.weight(.semibold))
                            QuotedArabicText(kind.0, .subheadline).foregroundStyle(.secondary)
                        }
                        Text(kind.2).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// Right to left, as the ayah runs: what has been read on the right, what comes next on the left.
    private static func draw(_ context: GraphicsContext, _ size: CGSize, _ kind: Int, _ color: Color) {
        let high = size.height * 0.7, top = (size.height - high) / 2, wide = size.width * 0.41
        let next = Color.primary.opacity(0.16)
        func block(_ x: CGFloat, _ w: CGFloat, _ fill: Color) { context.fill(Path(roundedRect: CGRect(x: x, y: top, width: w, height: high), cornerRadius: 7), with: .color(fill)) }
        switch kind {
        case 0:
            block(size.width - wide, wide, color); block(0, wide, next)
        case 1:
            block(size.width - wide, wide, color); block(0, wide, next)
            var thread = Path(); thread.move(to: CGPoint(x: wide, y: size.height / 2)); thread.addCurve(to: CGPoint(x: size.width - wide, y: size.height / 2), control1: CGPoint(x: wide + 7, y: size.height * 0.24), control2: CGPoint(x: size.width - wide - 7, y: size.height * 0.76))
            context.stroke(thread, with: .color(color), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
        case 2:
            block(0, wide + size.width * 0.13, next); block(size.width - wide - size.width * 0.05, wide + size.width * 0.05, color)
            // The next part's end tucked into the first.
            context.fill(Path(ellipseIn: CGRect(x: size.width - wide - size.width * 0.05 - high * 0.22, y: size.height / 2 - high * 0.22, width: high * 0.44, height: high * 0.44)), with: .color(color))
        default:
            let left = size.width * 0.30, right = size.width
            func half(_ from: CGFloat, _ to: CGFloat, _ jaggedLeft: Bool, _ fill: Color) {
                var path = Path(); let edge = jaggedLeft ? from : to, other = jaggedLeft ? to : from
                path.move(to: CGPoint(x: other, y: top)); path.addLine(to: CGPoint(x: edge, y: top))
                for step in 1 ... 4 { path.addLine(to: CGPoint(x: edge + (step.isMultiple(of: 2) ? 0 : 7), y: top + high * CGFloat(step) / 4)) }
                path.addLine(to: CGPoint(x: other, y: top + high)); path.closeSubpath()
                context.fill(path, with: .color(fill))
            }
            half(size.width * 0.66, right, true, color); half(left, size.width * 0.54, false, color.opacity(0.35)); block(0, left - 5, next)
        }
    }
}
#endif
