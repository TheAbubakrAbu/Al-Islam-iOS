#if os(iOS)
import SwiftUI

// MARK: - Letter combinations

// Abu, 2026-12-12, sharing a reel of an Indonesian primer's HURUF KOMBINASI page (rows such as
// أَعَّعُعِعُعُعُعًا and كِكَكَّكَتۡكُتَتّ, read letter by letter): "add those". Rows of look-alike letters
// joined the way a word joins them, a mark on each. They are not words, so meaning cannot help: only
// the letters' shapes, their dots and their marks can be read.
//
// Abu shared the same page again on 2026-12-19: its rows go by SOUND (hamza with ayn, the five qalqalah
// letters, kaaf with taa, the whistling letters, haa with Haa), where this page went by shape. So there are
// two sets now, Look Alike and Sound Alike; the throat letters, always an ear's drill, moved to the second.
//
// The rows are made here, never typed, by a seeded generator that keeps every row sayable:
//   - The first letter always carries a vowel. A hamza opens a row on an alif (أَ أُ إِ); inside one it
//     is written only where it is the drill (hamza with ayn), on the seat its word would give it: the
//     stronger of its own vowel and the one before it, kasrah (ئ), then dammah (ؤ), then fathah (أ), and by
//     the vowel before it alone at the end (on the line after a sukoon). Never doubled, never two together.
//   - A sukoon or a shaddah only follows a letter with a vowel: never two sukoons in a row, never a
//     shaddah after a sukoon. A letter with a sukoon is never followed by itself (that is a shaddah).
//   - Waaw and yaa never carry a sukoon: after a matching vowel they read long, also a lesson of its
//     own. A yaa never ends a row, because the mushaf face draws a final yaa without its dots.
//   - No sukoon that tajweed would read otherwise: none on noon or meem (their own rules: idghaam,
//     ikhfaa, iqlaab), and none before a letter it merges into (دۡت, تۡط, بۡم, لۡر, قۡك...) or one said
//     from the same place (دۡط, سۡز), so the
//     plain reading under a row is always how it is recited.
//   - Never the same letter three times running.
//   - Tanween only on the last letter, a fathatan with its alif.
// Readings use the Reading Test's scheme (`ReadingScheme`), a piece per vowel the way its answers are
// sounded out (إِ=i نَّ=nna): a letter with its vowel, plus the sukoon letter that closes it.

/// One row: the Arabic (the mushaf sukoon, U+06E1, swapped for the plain one on display as every letter
/// page does) and the row sounded out a piece at a time.
struct LetterCombinationRow: Identifiable, Hashable {
    struct Piece: Hashable {
        let arabic: String
        let reading: String
    }

    let id: String
    let arabic: String
    let pieces: [Piece]
}

/// A set of letters that look alike, drilled together.
struct LetterCombinationFamily: Identifiable {
    let id: String
    let letters: [String]
    let header: String
    /// The letters named under the header, as chips (none for Every Letter).
    var chips: [String] = []
    let note: String
    /// A row may open on a hamza (أَ أُ إِ).
    var hamzaOpens = false
    /// The letters go together by their sound, not their shape.
    var bySound = false
    /// Mixed into the seed so two families never make the same rows.
    let salt: UInt64
}

enum LetterCombinations {
    /// How many kinds of mark the rows carry: the picker at the top of the page.
    enum Level: String, CaseIterable, Identifiable {
        case vowels, sukoon, everyMark

        var id: String { rawValue }

        var title: String {
            switch self {
            case .vowels: return String(localized: "Vowels")
            case .sukoon: return String(localized: "Sukoon")
            case .everyMark: return String(localized: "Every Mark")
            }
        }

        var caption: String {
            switch self {
            case .vowels: return String(localized: "Fathah, kasrah and dammah only.")
            case .sukoon: return String(localized: "Adds the sukoon: a letter with no vowel of its own closes the syllable before it.")
            case .everyMark: return String(localized: "Adds the shaddah, a doubled letter, and tanween on the last letter.")
            }
        }
    }

    /// What a set's letters have in common: the eye's mistakes, or the ear's.
    enum Grouping: String, CaseIterable, Identifiable {
        case shape, sound

        var id: String { rawValue }

        var title: String {
            switch self {
            case .shape: return String(localized: "Look Alike")
            case .sound: return String(localized: "Sound Alike")
            }
        }

        var caption: String {
            switch self {
            case .shape: return String(localized: "Letters that share a shape: only the dots and strokes tell them apart.")
            case .sound: return String(localized: "Letters that sound close to each other: say each row aloud and keep them apart.")
            }
        }
    }

    static func families(_ grouping: Grouping) -> [LetterCombinationFamily] {
        families.filter { $0.bySound == (grouping == .sound) }
    }

    static let rowsPerFamily = 3

    static let families: [LetterCombinationFamily] = [
        LetterCombinationFamily(
            id: "dots", letters: ["ب", "ت", "ث", "ن", "ي"],
            header: String(localized: "ONE SHAPE, FIVE LETTERS"), chips: ["ب", "ت", "ث", "ن", "ي"],
            note: String(localized: "In the middle of a word these five share one shape, and only the dots tell them apart: one below for baa, two above for taa, three above for thaa, one above for noon, two below for yaa."),
            salt: 0x11),
        LetterCombinationFamily(
            id: "bowl", letters: ["ج", "ح", "خ"],
            header: String(localized: "A DOT BELOW, NONE OR ABOVE"), chips: ["ج", "ح", "خ"],
            note: String(localized: "ج has a dot below, ح has none, and خ has one above."),
            salt: 0x22),
        LetterCombinationFamily(
            id: "apart", letters: ["د", "ذ", "ر", "ز", "و"],
            header: String(localized: "LETTERS THAT NEVER JOIN ON"), chips: ["د", "ذ", "ر", "ز", "و"],
            note: String(localized: "These never join the letter after them, so a row of them comes apart in pieces. د and ذ sit on the line; ر and ز dip below it."),
            salt: 0x33),
        LetterCombinationFamily(
            id: "teeth", letters: ["س", "ش", "ص", "ض"],
            header: String(localized: "TEETH AND LOOPS"), chips: ["س", "ش", "ص", "ض"],
            note: String(localized: "س and ش are three small teeth, ص and ض a loop. The dots make the second of each pair: three over ش, one over ض."),
            salt: 0x44),
        LetterCombinationFamily(
            id: "oneDot", letters: ["ط", "ظ", "ع", "غ"],
            header: String(localized: "ONE DOT ABOVE"), chips: ["ط", "ظ", "ع", "غ"],
            note: String(localized: "One dot above turns ط into ظ and ع into غ. ع and غ also change shape at the start, middle and end of a word."),
            salt: 0x55),
        LetterCombinationFamily(
            id: "tall", letters: ["ف", "ق", "ك", "ل"],
            header: String(localized: "LOOPS AND TALL LETTERS"), chips: ["ف", "ق", "ك", "ل"],
            note: String(localized: "ف has one dot over its loop and ق has two. ك and ل are the tall pair: ك has a stroke across its top, ل goes straight up."),
            salt: 0x66),
        LetterCombinationFamily(
            id: "every", letters: ["ب", "ت", "ث", "ج", "ح", "خ", "د", "ذ", "ر", "ز", "س", "ش", "ص", "ض",
                                   "ط", "ظ", "ع", "غ", "ف", "ق", "ك", "ل", "م", "ن", "ه", "و", "ي"],
            header: String(localized: "EVERY LETTER"),
            note: String(localized: "Any letter, any mark: read it the way you would read a word you have never seen."),
            hamzaOpens: true, salt: 0x88),
        LetterCombinationFamily(
            id: "hamzaAyn", letters: ["ء", "ع"],
            header: String(localized: "A CATCH OR A SQUEEZE"), chips: ["ء", "ع"],
            note: String(localized: "ء is a clean catch at the bottom of the throat; ع is squeezed from its middle. The hamza sits on the letter of the stronger vowel beside it: ئ for a kasrah, ؤ for a dammah, أ for a fathah."),
            bySound: true, salt: 0x99),
        LetterCombinationFamily(
            id: "haaHaa", letters: ["ه", "ح"],
            header: String(localized: "TWO KINDS OF H"), chips: ["ه", "ح"],
            note: String(localized: "ه is a light breath from the bottom of the throat; ح is a stronger one, pressed from its middle."),
            bySound: true, salt: 0xAA),
        LetterCombinationFamily(
            id: "throat", letters: ["ه", "ع", "ح", "غ", "خ"],
            header: String(localized: "FROM THE THROAT"), chips: ["ء", "ه", "ع", "ح", "غ", "خ"],
            note: String(localized: "All six come from the throat, so the ear mixes them up as easily as the eye mixes up dots. ه also takes four different shapes. A hamza only opens a row here."),
            hamzaOpens: true, bySound: true, salt: 0x77),
        LetterCombinationFamily(
            id: "qalqalah", letters: ["ق", "ط", "ب", "ج", "د"],
            header: String(localized: "THE FIVE THAT BOUNCE"), chips: ["ق", "ط", "ب", "ج", "د"],
            note: String(localized: "With a sukoon each of these five lets go with a small bounce, called qalqalah. Set Marks to Sukoon to hear it in every row."),
            bySound: true, salt: 0xBB),
        LetterCombinationFamily(
            id: "kaafTaa", letters: ["ك", "ت"],
            header: String(localized: "A STOP, THEN A BREATH"), chips: ["ك", "ت"],
            note: String(localized: "ك and ت close the sound off and let a little breath out after it. With a sukoon, let the breath be heard, and never bounce it."),
            bySound: true, salt: 0xCC),
        LetterCombinationFamily(
            id: "whistles", letters: ["ث", "س", "ز", "ش", "ص"],
            header: String(localized: "WHISTLES AND HUSHES"), chips: ["ز", "س", "ص", "ش", "ث"],
            note: String(localized: "ز and س whistle, and so does ص, the heavy one. ش spreads through the mouth, and ث puts the tip of the tongue to the edge of the teeth."),
            bySound: true, salt: 0xDD),
        LetterCombinationFamily(
            id: "twins", letters: ["ت", "ط", "د", "ض", "س", "ص", "ذ", "ظ"],
            header: String(localized: "LIGHT AND HEAVY TWINS"), chips: ["ت", "ط", "د", "ض", "س", "ص", "ذ", "ظ"],
            note: String(localized: "Four pairs, the light letter first. The heavy one fills the mouth: the back of the tongue rises, and the vowel after it sounds deeper."),
            bySound: true, salt: 0xEE),
    ]

    // MARK: Making a row

    private enum Vowel: CaseIterable {
        case a, i, u

        var mark: String {
            switch self {
            case .a: return "\u{064E}"
            case .i: return "\u{0650}"
            case .u: return "\u{064F}"
            }
        }

        var tanween: String {
            switch self {
            case .a: return "\u{064B}\u{0627}"
            case .i: return "\u{064D}"
            case .u: return "\u{064C}"
            }
        }

        var latin: String {
            switch self {
            case .a: return "a"
            case .i: return "i"
            case .u: return "u"
            }
        }
    }

    private enum Kind {
        case vowel(Vowel), sukoon, shaddah(Vowel), tanween(Vowel)

        var hasVowel: Bool {
            if case .sukoon = self { return false }
            return true
        }
    }

    private static let shaddah = "\u{0651}"
    private static let sukoon = "\u{06E1}"
    /// Letters that never carry a sukoon in these rows: waaw and yaa (after their own vowel they read
    /// long), noon and meem (a noon or meem with sukoon follows rules of its own).
    private static let noSukoon: Set<String> = ["و", "ي", "ن", "م"]

    /// A letter with sukoon merges into these (idghaam of letters alike in their place or close to it),
    /// so none of them follows it: "قَد تَّبَيَّنَ" is read qat-tabayyana, not qad-tabayyana.
    /// Nor does a letter said from the same place (د and ط; ص, س and ز), which no word of the Quran sets
    /// after it plainly.
    private static let mergesInto: [String: Set<String>] = [
        "ت": ["ط", "د"], "ط": ["ت", "د"], "د": ["ت", "ط"], "ث": ["ذ", "ظ"], "ذ": ["ظ", "ث"], "ظ": ["ذ", "ث"],
        "ص": ["س", "ز"], "س": ["ص", "ز"], "ز": ["ص", "س"],
        "ب": ["م"], "ل": ["ر"], "ق": ["ك"], "ك": ["ق"],
    ]

    /// The letter a hamza sits on: an alif at the start of a row, else the stronger vowel beside it, or at the
    /// end of a row the vowel before it alone. The base letter only, without its mark.
    private static func hamzaSeat(_ own: Vowel?, after previous: Kind?, isLast: Bool) -> String {
        guard let previous else { return own == .i ? "\u{0625}" : "\u{0623}" }
        let before: Vowel?
        switch previous {
        case .vowel(let vowel), .shaddah(let vowel), .tanween(let vowel): before = vowel
        case .sukoon: before = nil
        }
        if isLast, before == nil { return "\u{0621}" }
        let beside = isLast ? [before] : [own, before]
        if beside.contains(.i) { return "\u{0626}" }
        if beside.contains(.u) { return "\u{0624}" }
        return "\u{0623}"
    }

    /// The family's rows for a level and a seed: the same three for the same seed, every time.
    static func rows(for family: LetterCombinationFamily, level: Level, seed: UInt64) -> [LetterCombinationRow] {
        var generator = SeededGenerator(seed: seed ^ (family.salt &* 0x9E37_79B9_7F4A_7C15))
        return (0..<rowsPerFamily).map { index in
            row(for: family, level: level, using: &generator, id: "\(family.id)-\(seed)-\(level.rawValue)-\(index)")
        }
    }

    private static func row(for family: LetterCombinationFamily, level: Level,
                            using generator: inout SeededGenerator, id: String) -> LetterCombinationRow {
        let length = Int.random(in: 6...8, using: &generator)
        let opensWithHamza = family.hamzaOpens && Int.random(in: 0..<3, using: &generator) == 0
        var letters: [String] = []
        var kinds: [Kind] = []

        for position in 0..<length {
            let isFirst = position == 0
            let isLast = position == length - 1
            let previousLetter = letters.last
            let previousKind = kinds.last

            var letter = "ء"
            if !(isFirst && opensWithHamza) {
                var pool = family.letters
                if isLast { pool.removeAll { $0 == "ي" } }
                // Two hamzas together read as one long vowel (أَأۡ is آ), so there are never two.
                if previousLetter == "ء" { pool.removeAll { $0 == "ء" } }
                if let previousLetter, let previousKind, !previousKind.hasVowel {
                    let merging = mergesInto[previousLetter] ?? []
                    pool.removeAll { $0 == previousLetter || merging.contains($0) }
                }
                if letters.count >= 2, letters[letters.count - 1] == letters[letters.count - 2] {
                    pool.removeAll { $0 == letters[letters.count - 1] }
                }
                letter = pool.randomElement(using: &generator) ?? family.letters[0]
            }

            let vowel = Vowel.allCases.randomElement(using: &generator) ?? .a
            let afterVowel = previousKind?.hasVowel ?? false
            let roll = Int.random(in: 0..<100, using: &generator)
            let kind: Kind
            if isLast, level == .everyMark, roll < 45, letter != "ء" {
                kind = .tanween(vowel)
            } else if !isFirst, afterVowel, level == .everyMark, roll >= 45, roll < 63, letter != "ء" {
                kind = .shaddah(vowel)
            } else if !isFirst, afterVowel, level != .vowels, !noSukoon.contains(letter), roll >= 70 {
                kind = .sukoon
            } else {
                kind = .vowel(vowel)
            }
            letters.append(letter)
            kinds.append(kind)
        }

        var arabic = ""
        var pieces: [LetterCombinationRow.Piece] = []
        for (index, letter) in letters.enumerated() {
            let isHamza = letter == "ء"
            // A hamza that opens a row is not written in the reading, as the Reading Key says.
            let sound = isHamza && index == 0 ? nil : ReadingScheme.consonants[letter]
            let previous = index > 0 ? kinds[index - 1] : nil
            let isLast = index == letters.count - 1
            let glyph: String
            switch kinds[index] {
            case .vowel(let vowel):
                let base = isHamza ? hamzaSeat(vowel, after: previous, isLast: isLast) : letter
                glyph = base + vowel.mark
                pieces.append(.init(arabic: glyph, reading: ReadingScheme.join((sound.map { [$0] } ?? []) + [vowel.latin])))
            case .shaddah(let vowel):
                glyph = letter + shaddah + vowel.mark
                let doubled = sound.map { [$0, $0] } ?? []
                pieces.append(.init(arabic: glyph, reading: ReadingScheme.join(doubled + [vowel.latin])))
            case .tanween(let vowel):
                glyph = letter + vowel.tanween
                pieces.append(.init(arabic: glyph, reading: ReadingScheme.join((sound.map { [$0] } ?? []) + [vowel.latin, "n"])))
            case .sukoon:
                glyph = (isHamza ? hamzaSeat(nil, after: previous, isLast: isLast) : letter) + sukoon
                // A sukoon closes the piece before it (never the first letter, so there is one).
                if let last = pieces.popLast() {
                    let tokens = ReadingScheme.tokens(last.reading) + (sound.map { [$0] } ?? [])
                    pieces.append(.init(arabic: last.arabic + glyph, reading: ReadingScheme.join(tokens)))
                }
            }
            arabic += glyph
        }
        return LetterCombinationRow(id: id, arabic: arabic, pieces: pieces)
    }

    /// SplitMix64: the same rows for the same seed (a row must not change while it is read).
    struct SeededGenerator: RandomNumberGenerator {
        private var state: UInt64

        init(seed: UInt64) { state = seed }

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }
}

// MARK: - The page

struct LetterCombinationsView: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var layoutDirection
    @ObservedObject private var islamSettings = IslamSettings.shared
    @AppStorage("letterCombinationsLevel") private var levelRaw = LetterCombinations.Level.vowels.rawValue
    @AppStorage("letterCombinationsGrouping") private var groupingRaw = LetterCombinations.Grouping.shape.rawValue
    @State private var seed: UInt64 = Self.firstSeed
    /// Rows showing their reading, and rows written letter by letter.
    @State private var revealed: Set<String> = []
    @State private var apart: Set<String> = []
    @State private var barsCollapsed = false

    /// The link tile's specimen.
    static let specimen = "بَتِنُ"

    private var level: LetterCombinations.Level {
        LetterCombinations.Level(rawValue: levelRaw) ?? .vowels
    }

    private var grouping: LetterCombinations.Grouping {
        LetterCombinations.Grouping(rawValue: groupingRaw) ?? .shape
    }

    var body: some View {
        List {
            Group {
                Section {
                    ArticleLead(String(localized: "Rows of letters joined the way a word joins them, each with its own mark. They are not words, so meaning cannot help you guess: every letter has to be read from its shape and dots, and every vowel from its mark."),
                                eyebrow: String(localized: "IN SHORT"))
                } footer: {
                    Text("Read a row aloud, then tap Reading to check yourself. Apart writes the letters one by one, as Beginner Mode does.")
                }

                Section {
                    Picker(String(localized: "Letters"), selection: $groupingRaw) {
                        ForEach(LetterCombinations.Grouping.allCases) { grouping in
                            Text(grouping.title).tag(grouping.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 2, trailing: 0))
                    .listRowBackground(Color.clear)
                } footer: {
                    Text(grouping.caption)
                }

                Section {
                    Picker(String(localized: "Marks"), selection: $levelRaw) {
                        ForEach(LetterCombinations.Level.allCases) { level in
                            Text(level.title).tag(level.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 2, trailing: 0))
                    .listRowBackground(Color.clear)
                } footer: {
                    Text(level.caption)
                }

                ForEach(LetterCombinations.families(grouping)) { family in
                    Section {
                        ForEach(LetterCombinations.rows(for: family, level: level, seed: seed)) { row in
                            LetterCombinationRowView(
                                row: row,
                                revealed: revealed.contains(row.id) || Self.debugRevealsAll,
                                apart: apart.contains(row.id),
                                quranicSukoon: islamSettings.quranicSukoonInLetterPractice,
                                letterSizeSteps: islamSettings.arabicLetterSizeIndex,
                                onReveal: { toggle(row.id, in: &revealed) },
                                onApart: { toggle(row.id, in: &apart) })
                        }
                    } header: {
                        FamilyHeader(family: family)
                    } footer: {
                        // A note that opens with an Arabic letter would run the whole line right to left.
                        Text(verbatim: (layoutDirection == .leftToRight ? "\u{200E}" : "") + family.note)
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar()
        .navigationTitle("Letter Combinations")
        // The Arabic follows the alphabet's size slider, like every page of the Arabic Alphabet.
        .collapseBarsOnScroll($barsCollapsed)
        .adaptiveSafeArea(edge: .bottom) {
            VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
                ArabicSizeBar(topicID: "letterCombinations")
            }
            .minimizedBarStyle(barsCollapsed)
            .padding(.horizontal, 24)
            .padding(.bottom, BottomBarCushion.standard)
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    Settings.shared.hapticFeedback()
                    revealed = []
                    apart = []
                    seed = UInt64.random(in: 1...UInt64.max)
                } label: {
                    Image(systemName: "shuffle")
                }
                .accessibilityLabel(Text("New Rows"))
            }
        }
        .onChange(of: levelRaw) { _ in startOver() }
        .onChange(of: groupingRaw) { _ in startOver() }
    }

    private func startOver() {
        Settings.shared.hapticFeedback()
        revealed = []
        apart = []
    }

    private func toggle(_ id: String, in set: inout Set<String>) {
        Settings.shared.hapticFeedback()
        if set.contains(id) { set.remove(id) } else { set.insert(id) }
    }

    /// A fresh set of rows on every visit. DEBUG: "-letterCombinationsSeed <n>" fixes them, for
    /// screenshots that line up.
    private static var firstSeed: UInt64 {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "-letterCombinationsSeed"), index + 1 < args.count,
           let seed = UInt64(args[index + 1]) {
            return seed
        }
        #endif
        return UInt64.random(in: 1...UInt64.max)
    }

    /// DEBUG: "-letterCombinationsReveal" shows every row's reading (taps cannot be made headlessly).
    private static var debugRevealsAll: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-letterCombinationsReveal")
        #else
        return false
        #endif
    }
}

/// A family's header: its title, and its letters as chips in the order the footer names them. Not
/// written into the sentence: a run of Arabic letters inside English prints backwards (bidi).
private struct FamilyHeader: View {
    @Environment(\.appearance) private var appearance
    let family: LetterCombinationFamily

    @ScaledMetric(relativeTo: .body) private var chipHeight: CGFloat = 28

    /// As the tongue twisters' chips: the reader's face only when it dots every letter.
    private var chipUsesReaderFace: Bool {
        appearance.useFontArabic && arabicFaceDrawsEveryDot(appearance.islamArabicFontName)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(family.header)
            if !family.chips.isEmpty {
                // Eight letters run onto a second line at a large text size.
                WrappingHStack(spacing: 6, lineSpacing: 6) {
                    ForEach(family.chips, id: \.self) { letter in
                        Text(verbatim: letter)
                            .font(chipUsesReaderFace
                                  ? appearance.islamArabicFont(base: 17, relativeTo: .body)
                                  : .body.weight(.semibold))
                            .arabicFontDesign(custom: chipUsesReaderFace && appearance.islamUsesCustomArabicFace)
                            .foregroundColor(appearance.accent)
                            .frame(minWidth: 30)
                            .frame(height: chipHeight)
                            .background(Capsule().fill(appearance.accent.opacity(0.12)))
                    }
                }
                // In the interface's own direction, so they come in the order the footer names them:
                // left to right under English, right to left under Arabic or Urdu.
                .accessibilityHidden(true)
            }
        }
    }
}

/// One row: the letters, large, then Reading and Apart, then the row sounded out once Reading is on.
private struct LetterCombinationRowView: View {
    @Environment(\.appearance) private var appearance

    let row: LetterCombinationRow
    let revealed: Bool
    let apart: Bool
    let quranicSukoon: Bool
    let letterSizeSteps: Int
    let onReveal: () -> Void
    let onApart: () -> Void

    /// The reader's face only when it draws every dot (the dots are the drill); Hijazi drops them and
    /// the mushaf face drops a final yaa's, so those read in the system face here.
    private var customFace: Bool {
        appearance.useFontArabic && arabicFaceDrawsEveryDot(appearance.islamArabicFontName)
    }

    private func arabicFont(base: CGFloat, style: Font.TextStyle) -> Font {
        customFace ? appearance.islamArabicFont(base: base, relativeTo: style) : .system(style)
    }

    var body: some View {
        let shown = ReadingTestText.display(row.arabic, mushafMarks: quranicSukoon)
        VStack(alignment: .leading, spacing: 10) {
            Text(apart ? ReadingTestText.spaced(shown) : shown)
                .font(arabicFont(base: 32, style: .title))
                .arabicFontDesign(custom: customFace && appearance.islamUsesCustomArabicFace)
                .arabicLetterTypeFloor(steps: letterSizeSteps)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .trailing)
                // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                .environment(\.layoutDirection, .leftToRight)

            HStack(spacing: 6) {
                Button(action: onReveal) {
                    StudyIconText(String(localized: "Reading"), systemImage: revealed ? "eye.slash" : "eye")
                }
                .buttonStyle(.accentChip(filled: revealed))

                Button(action: onApart) {
                    StudyIconText(String(localized: "Apart"), systemImage: "arrow.left.and.right")
                }
                .buttonStyle(.accentChip(filled: apart))

                Spacer(minLength: 0)
            }

            if revealed {
                soundedOut(quranicSukoon: quranicSukoon)
                    .transition(.opacity)
            }
        }
        .padding(.vertical, 6)
        .animation(.easeInOut(duration: 0.2), value: revealed)
    }

    /// The row a piece at a time, each piece over how it is read, from the right as Arabic is read:
    /// the Reading Test's sounded-out answer.
    private func soundedOut(quranicSukoon: Bool) -> some View {
        LeadingChipFlow(spacing: 6) {
            ForEach(Array(row.pieces.enumerated()), id: \.offset) { _, piece in
                VStack(spacing: 2) {
                    Text(ReadingTestText.display(piece.arabic, mushafMarks: quranicSukoon))
                        .font(arabicFont(base: 22, style: .title3))
                        .arabicFontDesign(custom: customFace && appearance.islamUsesCustomArabicFace)
                        .foregroundColor(appearance.accent)
                        .lineLimit(1)

                    Text(marked: piece.reading)
                        .font(.caption.weight(.semibold))
                        .leftToRightContent()
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(appearance.accent.opacity(0.08))
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        // Read from the right, as the row is.
        .environment(\.layoutDirection, .rightToLeft)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Sounded out: \(row.pieces.map(\.reading).joined(separator: ", "))"))
    }
}
#endif
