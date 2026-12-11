#if os(iOS)
import SwiftUI

// Small diagrams for the Arabic and tajweed pages (Abu, 2026-12-06: "i love those diagrams bro add more and
// more in arabic all over the place", a day after the library strips in ResourceArtwork.swift). Each one draws
// a rule its page otherwise only says in a sentence: how the raa decides its weight, when the Name's laam is
// heavy, how heavy a heavy letter sounds under each mark, which letters do what, how a vowel letter stretches
// a vowel, and the family a root grows.
//
// House rules, the strips' own:
// - one idea a diagram, and the Arabic is its subject: the letter the rule is about is lit, the rest of the
//   word sits in plain ink;
// - the weight diagrams light in the Quran reader's own heavy color (`TajweedLegendCategory.tafkhim`) and
//   grey for light, as the letter page's examples and scale do, so every surface teaches the same colors;
// - English only as labels, a line or two each, able to shrink;
// - a height that never depends on a measured width (each is one List row): no GeometryReader, no lazy
//   grid; lines are Shapes handed their row's rect;
// - one VoiceOver element a diagram, saying the rule in words.

// MARK: - Kit

/// Arabic with some letters lit: "قِ[رۡ]طَاسٖ" lights the raa. The brackets only mark; they are not drawn.
enum DiagramPaint {
    static func marked(_ text: String, lit: Color, base: Color = .primary) -> AttributedString {
        var result = AttributedString()
        var buffer = ""
        var isLit = false
        func flush() {
            guard !buffer.isEmpty else { return }
            var piece = AttributedString(buffer)
            piece.foregroundColor = isLit ? lit : base
            result += piece
            buffer = ""
        }
        for character in text {
            switch character {
            case "[": flush(); isLit = true
            case "]": flush(); isLit = false
            default: buffer.append(character)
            }
        }
        flush()
        return result
    }

    /// The words without their marks, for VoiceOver.
    static func plain(_ text: String) -> String { text.filter { $0 != "[" && $0 != "]" } }
}

/// Arabic in a diagram: the Quran face for the mushaf's words (its marks), or the Islam tab's face for
/// letters on their own, as the alphabet's tiles draw them.
struct DiagramArabic: View {
    @Environment(\.appearance) private var appearance

    let text: String
    let size: CGFloat
    var lit: Color
    var base: Color = .primary
    var quran = true

    init(_ text: String, size: CGFloat, lit: Color, base: Color = .primary, quran: Bool = true) {
        self.text = text
        self.size = size
        self.lit = lit
        self.base = base
        self.quran = quran
    }

    var body: some View {
        Text(DiagramPaint.marked(text, lit: lit, base: base))
            .font(quran
                  ? Font.arabic(appearance.quranDisplayFace, size: size * QuranicInline.scale)
                  : appearance.islamArabicFont(base: size, relativeTo: .title3))
            .arabicFontDesign(custom: quran || appearance.islamUsesCustomArabicFace)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }
}

/// The reader's heavy-letter color, and grey for light: the letter page's example rows and scale use the same.
private func weightTint(_ kind: TajweedLetterWeight.Kind?) -> Color {
    guard let kind else { return .secondary }
    return kind.isHeavy ? TajweedLegendCategory.tafkhim.color : .secondary
}

/// "Heavy" or "Light", in the example rows' capsule.
private struct DiagramVerdict: View {
    let kind: TajweedLetterWeight.Kind

    var body: some View {
        let tint = weightTint(kind)
        Text(kind.title)
            .font(.caption2.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundColor(tint)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule().fill(tint.opacity(0.14)))
    }
}

// MARK: - Weight rule tree (raa, the Name's laam, alif)

/// A letter's weight as a decision tree: each question a ring, each answer a dot in its verdict's color, the
/// word that shows it beside it with the letter lit, and the verdict in a column of its own so heavy and light
/// read straight down the right edge.
struct WeightRuleTree: View {
    @Environment(\.appearance) private var appearance

    struct Node {
        /// 0 for a first answer; an answer under a question sits one deeper.
        let level: Int
        let caption: String
        /// The word, its letter in brackets (`DiagramPaint`).
        let arabic: String
        /// nil for a question: its answers follow, one level deeper.
        var verdict: TajweedLetterWeight.Kind? = nil
    }

    let nodes: [Node]
    let summary: String

    private init(nodes: [Node], summary: String) {
        self.nodes = nodes
        self.summary = summary
    }

    /// The tree for ر, ل or ا (any other letter gets alif's). Spelled as a call with a literal, so the article
    /// builder can copy the row into a page's Diagrams version (Scripts/build_islam_corpus.py, LINK_VIEW_RE).
    init(letter: String) {
        let tree = letter == "ر" ? Self.raa : letter == "ل" ? Self.laam : Self.alif
        self.init(nodes: tree.nodes, summary: tree.summary)
    }

    private static let indent: CGFloat = 16
    private static let dot: CGFloat = 7

    var body: some View {
        VStack(spacing: 0) {
            ForEach(nodes.indices, id: \.self) { index in
                row(index)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary)
    }

    /// Whether another node at `level` follows `index` before the tree climbs above it.
    private func hasLaterSibling(_ index: Int, level: Int) -> Bool {
        for next in nodes.indices where next > index {
            if nodes[next].level < level { return false }
            if nodes[next].level == level { return true }
        }
        return false
    }

    private func row(_ index: Int) -> some View {
        let node = nodes[index]
        let isQuestion = node.verdict == nil
        let tint = isQuestion ? appearance.accent : weightTint(node.verdict)
        // The letter in its verdict's color, the rest of the word receding: a light letter is lit in full
        // ink, since grey on grey would hide the very letter the row is about.
        let letterInk = node.verdict == .light ? Color.primary : tint
        let lines = TreeLines(
            level: node.level,
            indent: Self.indent,
            dot: Self.dot,
            passing: (0..<max(node.level - 1, 0)).filter { hasLaterSibling(index, level: $0 + 1) },
            hasNextSibling: hasLaterSibling(index, level: node.level),
            hasChildren: nodes.indices.contains(index + 1) && nodes[index + 1].level == node.level + 1
        )

        return HStack(spacing: 8) {
            HStack(spacing: 7) {
                Group {
                    if isQuestion {
                        Circle().strokeBorder(tint, lineWidth: 1.5)
                    } else {
                        Circle().fill(tint)
                    }
                }
                .frame(width: Self.dot, height: Self.dot)

                Text(node.caption)
                    .font(isQuestion ? .caption.weight(.semibold) : .caption)
                    .foregroundColor(isQuestion ? .primary : .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.leading, CGFloat(node.level) * Self.indent)
            .frame(maxWidth: .infinity, alignment: .leading)

            DiagramArabic(node.arabic, size: 20, lit: letterInk, base: .secondary.opacity(0.75))
                .frame(width: 92, alignment: .trailing)

            Group {
                if let verdict = node.verdict {
                    DiagramVerdict(kind: verdict)
                } else {
                    Color.clear.frame(height: 1)
                }
            }
            .frame(width: 54)
        }
        .padding(.vertical, 3)
        .background(
            lines
                .stroke(Color.secondary.opacity(0.4), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                .flipsForRightToLeftLayoutDirection(true)
        )
    }
}

/// A tree row's lines: the elbow up to its question, the line down to its own answers, and the lines of
/// questions higher up that pass beside it on their way to a later answer.
private struct TreeLines: Shape {
    let level: Int
    let indent: CGFloat
    let dot: CGFloat
    /// Levels whose line runs the row's whole height.
    let passing: [Int]
    let hasNextSibling: Bool
    let hasChildren: Bool

    private func x(_ level: Int) -> CGFloat { CGFloat(level) * indent + dot / 2 }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let mid = rect.midY
        for level in passing {
            path.move(to: CGPoint(x: x(level), y: rect.minY))
            path.addLine(to: CGPoint(x: x(level), y: rect.maxY))
        }
        if level > 0 {
            let column = x(level - 1)
            path.move(to: CGPoint(x: column, y: rect.minY))
            path.addLine(to: CGPoint(x: column, y: hasNextSibling ? rect.maxY : mid))
            path.move(to: CGPoint(x: column, y: mid))
            path.addLine(to: CGPoint(x: x(level) - dot / 2 - 2, y: mid))
        }
        if hasChildren {
            path.move(to: CGPoint(x: x(level), y: mid + dot / 2 + 2))
            path.addLine(to: CGPoint(x: x(level), y: rect.maxY))
        }
        return path
    }
}

extension WeightRuleTree {
    /// The raa (Al-Jazariyyah: light under a kasrah, or a sukoon after a kasrah, "unless a letter of
    /// elevation follows, or the kasrah is not original"). A stop gives the raa a sukoon, so the stop falls
    /// under the sukoon branch, with the one case of its own: a yaa with sukoon right before it (خَيۡر, قَدِير).
    /// The hamzatul waSl row stays HEAVY: the kasrah you start ٱرۡجِعِيٓ with is not original (the third
    /// letter only picks which vowel to start on), and joined to the word before it disappears. It was read
    /// as light twice in review (2026-12-06), so the caption says why instead of only what.
    private static var raa: WeightRuleTree {
        WeightRuleTree(nodes: [
            Node(level: 0, caption: String(localized: "Fathah or dammah on it"), arabic: "[رَ]بِّ", verdict: .heavy),
            Node(level: 0, caption: String(localized: "Kasrah on it"), arabic: "[رِ]جَالٞ", verdict: .light),
            Node(level: 0, caption: String(localized: "Sukoon on it, or you stop on it: look back"), arabic: "[رۡ]"),
            Node(level: 1, caption: String(localized: "Hamzatul waSl before it: its kasrah does not count"), arabic: "ٱ[رۡ]جِعِيٓ", verdict: .heavy),
            Node(level: 1, caption: String(localized: "Fathah or dammah before it"), arabic: "ٱلۡقُ[رۡ]ءَانُ", verdict: .heavy),
            Node(level: 1, caption: String(localized: "A yaa with sukoon, when you stop"), arabic: "خَيۡ[رۡ]", verdict: .light),
            Node(level: 1, caption: String(localized: "Kasrah before it: look ahead"), arabic: "ـِ[رۡ]"),
            Node(level: 2, caption: String(localized: "A heavy letter next, in the same word"), arabic: "قِ[رۡ]طَاسٖ", verdict: .heavy),
            Node(level: 2, caption: String(localized: "Any other letter"), arabic: "فِ[رۡ]عَوۡنَ", verdict: .light),
        ], summary: String(localized: "How to tell a heavy raa from a light one. A fathah or dammah on it: heavy. A kasrah on it: light. A sukoon, or a stop: look back. After hamzatul waSl (its kasrah is only there to start the word, so it does not count), or after a fathah or dammah: heavy. After a yaa with sukoon, when stopping: light. After a kasrah: heavy if a heavy letter follows in the same word, as in qirTaas, otherwise light, as in fir'awn."))
    }

    /// The laam: light everywhere but the Name of Allah, whose laam the vowel before it decides.
    private static var laam: WeightRuleTree {
        WeightRuleTree(nodes: [
            Node(level: 0, caption: String(localized: "Any laam outside the Name of Allah"), arabic: "قُ[لۡ]", verdict: .light),
            Node(level: 0, caption: String(localized: "The laam of the Name: look back"), arabic: "ٱل[لَّ]ه"),
            Node(level: 1, caption: String(localized: "Fathah or dammah before it"), arabic: "قَالَ ٱل[لَّ]هُ", verdict: .heavy),
            Node(level: 1, caption: String(localized: "Starting on the Name"), arabic: "ٱل[لَّ]هُ", verdict: .heavy),
            Node(level: 1, caption: String(localized: "Kasrah before it"), arabic: "بِسۡمِ ٱل[لَّ]هِ", verdict: .light),
        ], summary: String(localized: "How heavy a laam is. Every laam is light, except the laam of the Name of Allah: heavy after a fathah or dammah and when you start on the Name, light after a kasrah, as in bismillaah."))
    }

    /// Alif has no weight of its own: it copies the letter before it.
    private static var alif: WeightRuleTree {
        WeightRuleTree(nodes: [
            Node(level: 0, caption: String(localized: "Alif: look at the letter before it"), arabic: "[ا]"),
            Node(level: 1, caption: String(localized: "A heavy letter"), arabic: "قَ[ا]لَ", verdict: .heavy),
            Node(level: 1, caption: String(localized: "A light letter"), arabic: "ٱلنَّ[ا]سِ", verdict: .light),
        ], summary: String(localized: "Alif copies the letter before it: heavy after a heavy letter, as in qaala, light after a light one, as in an-naas."))
    }
}

// MARK: - How heavy (the five ranks)

/// A heavy letter under each mark, fullest to lightest: a fathah with an alif after it, a fathah, a dammah, a
/// sukoon, a kasrah (the five ranks of tafkheem). The four that clamp the tongue (ص ض ط ظ) stay high under a
/// kasrah; ق غ خ sink lowest, lighter but never light.
struct TafkheemRanksDiagram: View {
    let letter: String

    private static let barHeight: CGFloat = 34

    private var clamps: Bool { LetterWeightExamples.clampedLetters.contains(letter) }

    private var ranks: [(syllable: String, label: String, level: CGFloat)] {
        let floor: CGFloat = clamps ? 0.52 : 0.26
        let step = (1 - floor) / 4
        return [
            ("[" + letter + "\u{064E}\u{0627}]", String(localized: "Fathah and alif"), 1),
            ("[" + letter + "\u{064E}]", String(localized: "Fathah"), 1 - step),
            ("[" + letter + "\u{064F}]", String(localized: "Dammah"), 1 - 2 * step),
            ("[" + letter + "\u{06E1}]", String(localized: "Sukoon"), 1 - 3 * step),
            ("[" + letter + "\u{0650}]", String(localized: "Kasrah"), floor),
        ]
    }

    var body: some View {
        let heavy = TajweedLegendCategory.tafkhim.color
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(ranks.indices, id: \.self) { index in
                let rank = ranks[index]
                VStack(spacing: 3) {
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(heavy.opacity(0.1))
                            .frame(height: Self.barHeight)
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(heavy.opacity(0.3 + 0.65 * rank.level))
                            .frame(height: Self.barHeight * rank.level)
                    }

                    DiagramArabic(rank.syllable, size: 27, lit: heavy)
                        .frame(height: 44)

                    Text(rank.label)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(height: 28, alignment: .top)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(clamps
            ? String(localized: "How heavy it sounds under each mark: fullest with a fathah and an alif, then a fathah, a dammah, a sukoon, and lightest under a kasrah, where it still stays clearly heavy.")
            : String(localized: "How heavy it sounds under each mark: fullest with a fathah and an alif, then a fathah, a dammah, a sukoon, and lightest under a kasrah: lighter, never light."))
    }
}

// MARK: - Letter map

/// The alphabet in two rows of fourteen, right to left, each letter in its group's color: which letters
/// are heavy, or which rule each letter brings after a noon or meem with sukoon. The page's own letter is
/// ringed.
struct LetterMapDiagram: View {
    @Environment(\.appearance) private var appearance

    struct Bucket {
        let letters: [String]
        /// nil draws the letter in plain ink: the reader leaves its rule uncolored.
        let color: Color?
        let title: String
    }

    /// What a map sorts the letters by.
    enum Kind {
        case weights, noon, meem
    }

    /// The 28, in alphabet order.
    let order: [String]
    let groups: [Bucket]
    var current: String? = nil
    let summary: String

    private init(order: [String], groups: [Bucket], current: String?, summary: String) {
        self.order = order
        self.groups = groups
        self.current = current
        self.summary = summary
    }

    /// Spelled as a call, like `WeightRuleTree(letter:)`, for the article builder.
    init(_ kind: Kind, current: String? = nil) {
        let map: LetterMapDiagram
        switch kind {
        case .weights: map = Self.weights(current: current)
        case .noon: map = Self.noon(current: current)
        case .meem: map = Self.meem(current: current)
        }
        self.init(order: map.order, groups: map.groups, current: map.current, summary: map.summary)
    }

    private func group(of letter: String) -> Bucket? { groups.first { $0.letters.contains(letter) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(spacing: 3) {
                ForEach(0 ..< (order.count + 13) / 14, id: \.self) { row in
                    HStack(spacing: 3) {
                        ForEach(order[(row * 14) ..< min(row * 14 + 14, order.count)], id: \.self) { glyph in
                            cell(glyph)
                        }
                    }
                }
            }
            // Right to left, like the script: alif on the right.
            .environment(\.layoutDirection, .rightToLeft)

            FlowLayoutView(spacing: 6) {
                ForEach(groups.indices, id: \.self) { index in
                    legend(groups[index])
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary)
    }

    private func cell(_ glyph: String) -> some View {
        let color = group(of: glyph)?.color
        let isCurrent = glyph == current
        return Text(glyph)
            .font(appearance.islamArabicFont(base: 17, relativeTo: .body))
            .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
            .foregroundColor(color ?? .primary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity)
            .frame(height: 30)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill((color ?? Color.secondary).opacity(color == nil ? 0.08 : 0.16))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(appearance.accent, lineWidth: isCurrent ? 2 : 0)
            )
    }

    private func legend(_ group: Bucket) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill((group.color ?? Color.secondary).opacity(group.color == nil ? 0.25 : 0.8))
                .frame(width: 10, height: 10)

            Text(group.title)
                .font(.caption2.weight(.semibold))
                .foregroundColor(.secondary)
                .lineLimit(1)

            Text(verbatim: "\(order.filter { group.letters.contains($0) }.count)".localizedDigits)
                .font(.caption2.monospacedDigit())
                .foregroundColor(.secondary.opacity(0.8))
        }
        .fixedSize()
    }
}

extension LetterMapDiagram {
    private static var alphabet: [String] { standardArabicLetters.map(\.letter) }
    /// The noon and meem rules never meet an alif after the sukoon: the hamza takes its place.
    private static var alphabetWithHamza: [String] { alphabet.map { $0 == "ا" ? "ء" : $0 } }

    /// The weights: seven heavy, raa and laam sometimes, alif copying the letter before, the rest light.
    private static func weights(current: String?) -> LetterMapDiagram {
        let heavy = TajweedLegendCategory.tafkhim.color
        return LetterMapDiagram(
            order: alphabet,
            groups: [
                Bucket(letters: LetterTraits.heavy.letters, color: heavy, title: LetterTraits.heavy.displayMeaning),
                Bucket(letters: LetterTraits.conditionalWeight.letters, color: heavy.opacity(0.5), title: LetterTraits.conditionalWeight.displayMeaning),
                Bucket(letters: LetterTraits.followsPrevious.letters, color: .orange, title: LetterTraits.followsPrevious.displayMeaning),
                Bucket(letters: LetterTraits.light.letters, color: nil, title: LetterTraits.light.displayMeaning),
            ],
            current: current,
            summary: String(localized: "The alphabet by weight: seven letters always heavy, خ ص ض غ ط ق ظ; raa and laam sometimes heavy; alif follows the letter before it; every other letter always light.")
        )
    }

    /// One hue a rule, the same on both maps. Not the reader's colors: the reader colors by SOUND (every
    /// ghunnah green, an unsaid letter grey), so ikhfaa, idghaam with ghunnah and iqlaab come out nearly
    /// the same green there, and the map exists to tell the rules apart. Clear (idhaar) stays plain ink,
    /// as the reader leaves it.
    private static let idghaamHue = Color.teal
    private static let iqlaabHue = Color.orange
    private static let ikhfaaHue = Color.purple

    /// The letter after a noon with sukoon or a tanween, and the rule it brings: the four rules, idghaam
    /// with and without its ghunnah together (the page's strips below split them).
    private static func noon(current: String?) -> LetterMapDiagram {
        LetterMapDiagram(
            order: alphabetWithHamza,
            groups: [
                Bucket(letters: LetterTraits.idhaar.letters, color: nil, title: LetterTraits.idhaar.displayName),
                Bucket(letters: LetterTraits.idghamGhunnah.letters + LetterTraits.idghamBilaGhunnah.letters, color: idghaamHue,
                       title: String(localized: "Idghaam")),
                Bucket(letters: LetterTraits.iqlaab.letters, color: iqlaabHue, title: LetterTraits.iqlaab.displayName),
                Bucket(letters: LetterTraits.ikhfaa.letters, color: ikhfaaHue, title: LetterTraits.ikhfaa.displayName),
            ],
            current: current,
            summary: String(localized: "The letter after a noon with sukoon or a tanween decides its rule: six throat letters keep it clear, the six of يرملون merge it, baa turns it into a meem, and the other fifteen hide it.")
        )
    }

    /// The letter after a meem with sukoon: baa hides it, meem merges, every other letter keeps it clear.
    private static func meem(current: String?) -> LetterMapDiagram {
        let clear = LetterTraits.idhaarShafawi.letters
        return LetterMapDiagram(
            order: alphabetWithHamza,
            groups: [
                Bucket(letters: clear.contains("ء") ? clear : clear + ["ء"], color: nil, title: LetterTraits.idhaarShafawi.displayName),
                Bucket(letters: LetterTraits.idghamShafawi.letters, color: idghaamHue, title: LetterTraits.idghamShafawi.displayName),
                Bucket(letters: LetterTraits.ikhfaaShafawi.letters, color: ikhfaaHue, title: LetterTraits.ikhfaaShafawi.displayName),
            ],
            current: current,
            summary: String(localized: "The letter after a meem with sukoon decides its rule: baa hides it at the lips, a second meem merges into it, and every other letter keeps it clear.")
        )
    }
}

// MARK: - Long vowels

/// A short vowel and its vowel letter make one long vowel: بَ and ا make بَا, three times over.
struct LongVowelDiagram: View {
    @Environment(\.appearance) private var appearance

    private static let rows: [(short: String, letter: String, long: String, reading: String)] = [
        ("بَ", "ا", "بَ[ا]", "baa"),
        ("بُ", "و", "بُ[و]", "boo"),
        ("بِ", "ي", "بِ[ي]", "bee"),
    ]

    var body: some View {
        let accent = appearance.accent
        HStack(spacing: 8) {
            ForEach(Self.rows, id: \.long) { row in
                VStack(spacing: 2) {
                    DiagramArabic(row.long, size: 30, lit: accent, quran: false)
                        .frame(height: 46)

                    HStack(spacing: 4) {
                        DiagramArabic(row.short, size: 16, lit: .secondary, base: .secondary, quran: false)
                        Text(verbatim: "+")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)
                        DiagramArabic("[" + row.letter + "]", size: 16, lit: accent, quran: false)
                    }
                    .frame(height: 24)

                    Text(verbatim: row.reading)
                        .font(.caption.weight(.semibold))
                        .leftToRightContent(true)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(accent.opacity(0.06))
                )
            }
        }
        // Right to left, like the script: alif's column on the right.
        .environment(\.layoutDirection, .rightToLeft)
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "A short vowel and its vowel letter make a long vowel: a fathah and alif make baa, a dammah and waaw make boo, a kasrah and yaa make bee."))
    }
}

// MARK: - A root's family

/// Three root letters, and four words grown from them with the root lit in each: what stays is the root,
/// what is added is the pattern.
struct RootFamilyDiagram: View {
    @Environment(\.appearance) private var appearance

    private static let root = ["ك", "ت", "ب"]
    private static let words: [(arabic: String, reading: String, gloss: String)] = [
        ("[كَ][تَ][بَ]", "kataba", String(localized: "he wrote")),
        ("[كِ][تَ]ا[ب]", "kitaab", String(localized: "a book")),
        ("[كَ]ا[تِ][ب]", "kaatib", String(localized: "a writer")),
        ("مَ[كۡ][تُ]و[ب]", "maktoob", String(localized: "written")),
    ]

    var body: some View {
        let accent = appearance.accent
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                ForEach(Self.root, id: \.self) { letter in
                    DiagramArabic("[" + letter + "]", size: 22, lit: accent, quran: false)
                        .frame(width: 40, height: 40)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(accent.opacity(0.14))
                        )
                }
            }

            HStack(alignment: .top, spacing: 6) {
                ForEach(Self.words, id: \.reading) { word in
                    VStack(spacing: 2) {
                        DiagramArabic(word.arabic, size: 22, lit: accent)
                            .frame(height: 36)

                        // The four words' readings and meanings are equals: they wrap, never shrink
                        // one by one (Abu, 2026-12-10: "it's chopped").
                        Text(verbatim: word.reading)
                            .font(.caption.weight(.semibold))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                            .leftToRightContent(true)

                        Text(word.gloss)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        // Right to left, like the script: the root's first letter and the first word on the right.
        .environment(\.layoutDirection, .rightToLeft)
        .padding(.vertical, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "The root kaaf, taa, baa, writing, in four words: kataba, he wrote; kitaab, a book; kaatib, a writer; maktoob, written."))
    }
}
#endif
