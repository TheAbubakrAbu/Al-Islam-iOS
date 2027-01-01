import SwiftUI

/// Which part of a word a search term has to cover before it is painted. The Quran search's Match
/// button decides which ayahs come back; this keeps the PAINT honest to the same rule, so Whole Word
/// for رب lights the word رب and leaves أربعة and ربهم alone in the same ayah.
///
/// With Exact Letters on it carries the typed letters as well (`letters`), and then the letters alone
/// decide what is lit, word edges included.
struct SearchWordRule: Equatable, Sendable {
    enum Edge: String, Sendable {
        case anywhere, wholeWord, startsWith, endsWith
    }

    var edge: Edge
    var letters: SearchLetters?

    init(_ edge: Edge, letters: SearchLetters? = nil) {
        self.edge = edge
        self.letters = letters
    }

    static let anywhere = SearchWordRule(.anywhere)
    static let wholeWord = SearchWordRule(.wholeWord)
    static let startsWith = SearchWordRule(.startsWith)
    static let endsWith = SearchWordRule(.endsWith)

    /// For the cache keys.
    var rawValue: String { letters.map { edge.rawValue + "\u{0001}" + $0.key } ?? edge.rawValue }

    /// True when `match` sits in `text` the way this rule asks: a word edge at its start, its end, or both.
    func accepts(_ match: Range<String.Index>, in text: String) -> Bool {
        let startsWord = match.lowerBound == text.startIndex
            || !Self.isWordCharacter(text[text.index(before: match.lowerBound)])
        let endsWord = match.upperBound == text.endIndex || !Self.isWordCharacter(text[match.upperBound])
        switch edge {
        case .anywhere: return true
        case .wholeWord: return startsWord && endsWord
        case .startsWith: return startsWord
        case .endsWith: return endsWord
        }
    }

    private static func isWordCharacter(_ character: Character) -> Bool {
        character.isLetter || character.isNumber
    }
}

/// Arabic spelled another way than the text spells it: a hamza is a hamza on any seat or on none, and a last ي is a ى.
/// The mushaf writes the hamza of يَسۡـَٔلُونَكَ over a stretch of the line, where a reader types يسألونك, يسئلونك or
/// يسءلونك; the search's fold gives each of those a different letter and drops the mushaf's. Here every one of them is
/// the same ء (Abu, 2027-01-01, with both pictures: one spelling lit the word, the next did not, and the page and the
/// surah counted none).
///
/// Asked only where the letters as typed are found nowhere, so a word that does stand keeps exactly its own rows.
struct SpelledOtherwise {
    private struct Needle: Equatable {
        let text: String
        /// The text's ى is kept as itself, for a last ي typed in its place: as an alif, علي would be every علا.
        let keepsMaqsurah: Bool
    }

    private static let hamza = UnicodeScalar(0x0621)!
    private static let alif = UnicodeScalar(0x0627)!
    private static let maqsurah = UnicodeScalar(0x0649)!
    private static let yaa = UnicodeScalar(0x064A)!
    private static let space = UnicodeScalar(0x0020)!

    private let needles: [Needle]

    /// Nil where there is no other spelling: no hamza and no last ي, or under three letters (في would be every فى).
    init?(_ term: String) {
        let typed = term.removingAyahSearchOperators
        guard typed.containsArabicLetters else { return nil }
        var built: [Needle] = []
        func add(_ text: String, keepsMaqsurah: Bool) {
            let folded = Self.fold(text, keepsMaqsurah: keepsMaqsurah).trimmingCharacters(in: .whitespacesAndNewlines)
            guard folded.unicodeScalars.filter({ $0 != Self.space }).count >= 3 else { return }
            for needle in [folded, folded.joiningVocativeYaForSearch].map({ Needle(text: $0, keepsMaqsurah: keepsMaqsurah) })
            where !built.contains(needle) { built.append(needle) }
        }
        if typed.unicodeScalars.contains(where: { Self.isHamza($0.value) }) { add(typed, keepsMaqsurah: false) }
        let swapped = typed.split(whereSeparator: \.isWhitespace).map { word -> String in
            var scalars = Array(word.unicodeScalars)
            let letters = scalars.indices.filter { (0x0621...0x064A).contains(scalars[$0].value) && scalars[$0].value != 0x0640 }
                .filter { !(0x064B...0x0652).contains(scalars[$0].value) }
            guard letters.count >= 3, let last = letters.last, scalars[last] == Self.yaa else { return String(word) }
            scalars[last] = Self.maqsurah
            return String(String.UnicodeScalarView(scalars))
        }.joined(separator: " ")
        if swapped.unicodeScalars.contains(Self.maqsurah) { add(swapped, keepsMaqsurah: true) }
        guard !built.isEmpty else { return nil }
        needles = built
    }

    private static func isHamza(_ value: UInt32) -> Bool {
        value == 0x0621 || (0x0623...0x0626).contains(value) || value == 0x0622 || value == 0x0654 || value == 0x0655
            || (0x0672...0x0678).contains(value)
    }

    /// The search's own fold with every hamza as ء, its seat gone with it.
    static func fold(_ text: String, keepsMaqsurah: Bool, keepsDagger: Bool = true) -> String {
        var out = String.UnicodeScalarView()
        /// The last scalar that was no mark, a stretch included: what a floating hamza sits on.
        var carrier: UInt32 = 0
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x0622:
                out.append(hamza)
                out.append(alif)
                carrier = alif.value
            case 0x0654, 0x0655:
                if carrier == 0x0627 || carrier == 0x0648 || carrier == 0x0649 || carrier == 0x064A, !out.isEmpty { out.removeLast() }
                out.append(hamza)
                carrier = hamza.value
            case let value where isHamza(value):
                out.append(hamza)
                carrier = value
            case 0x0640:
                carrier = scalar.value
            case 0x0670:
                if keepsDagger, !(keepsMaqsurah && carrier == maqsurah.value) { out.append(alif) }
            case 0x0649 where keepsMaqsurah:
                out.append(maqsurah)
                carrier = scalar.value
            default:
                guard let folded = SearchFoldTables.letter(scalar), let letter = UnicodeScalar(folded) else { continue }
                if letter == space {
                    if out.last != space { out.append(space) }
                    carrier = 0
                } else {
                    out.append(letter)
                    carrier = scalar.value
                }
            }
        }
        return String(out)
    }

    func isIn(_ text: String, rule: SearchWordRule = .anywhere) -> Bool {
        needles.contains { needle in
            [true, false].contains { dagger in
                let line = Self.fold(text, keepsMaqsurah: needle.keepsMaqsurah, keepsDagger: dagger)
                return !Self.places(of: needle.text, in: line, rule: rule, first: true).isEmpty
            }
        }
    }

    /// Where it stands in `source`; or, `apart`, where each of its words does, when every one is here.
    func ranges(in source: String, rule: SearchWordRule, apart: Bool = false) -> [Range<String.Index>] {
        for needle in needles {
            for dagger in [true, false] {
                let built = HighlightedSnippet.normalizedSourceAndMap(for: source) {
                    Self.fold($0, keepsMaqsurah: needle.keepsMaqsurah, keepsDagger: dagger)
                }
                let words = apart ? needle.text.split(separator: " ").map(String.init).filter { $0.count >= 2 } : [needle.text]
                let found = words.map { Self.places(of: $0, in: built.normalized, rule: rule) }
                guard !words.isEmpty, !found.contains(where: \.isEmpty) else { continue }
                return HighlightedSnippet.ranges(of: found.flatMap { $0 }, in: source, normalized: built)
            }
        }
        return []
    }

    private static func places(of run: String, in line: String, rule: SearchWordRule, first: Bool = false) -> [Range<String.Index>] {
        var found: [Range<String.Index>] = []
        var from = line.startIndex
        while from < line.endIndex, let match = line.range(of: run, range: from..<line.endIndex) {
            guard rule.accepts(match, in: line) else {
                from = line.index(after: match.lowerBound)
                continue
            }
            found.append(match)
            if first { break }
            from = match.upperBound
        }
        return found
    }
}

/// Arabic typed the way it is heard. Reading joins the words, and some of their letters are not said then: the
/// connecting alif (نَبَأَ ٱبۡنَيۡ is heard "نبأ بني"), the laam of the article before a sun letter, a letter under the
/// mushaf's silent sign. A small alif is said and often not written. Here each of those may be missing from what was
/// typed (Abu, 2026-12-29: "I forgot the hamzatul wasl cause it's not pronounced").
///
/// Asked only where the letters as typed are found nowhere, so it never adds to a search that works: with the alif of
/// وَٱلدَّار free to go, ولد would find it. For the same reason one word typed alone has to be a whole word.
struct HeardSearch {
    private static let space: UInt32 = 0x20
    private static let laam: UInt32 = 0x0644
    private static let sunLetters = Set("تثدذرزسشصضطظلن".unicodeScalars.map(\.value))

    /// The typed words, folded.
    private let typed: [UInt32]
    private let isOneWord: Bool

    /// Nil for a text the question does not suit: no Arabic, under three letters, or a ء of its own, which is a
    /// letter asked for by name (`Settings.HamzaPrecisionFilter`).
    init?(_ term: String) {
        guard term.containsArabicLetters, !term.containsBareHamza else { return nil }
        self.init(folded: Settings.shared.cleanSearch(term, whitespace: true))
    }

    init?(folded: String) {
        typed = folded.unicodeScalars.map(\.value)
        guard typed.filter({ $0 != Self.space }).count >= 3, folded.containsArabicLetters else { return nil }
        isOneWord = !typed.contains(Self.space)
    }

    /// A text's letters as the search folds them, each with whether it may be missing and where it stands.
    struct Line {
        let text: String
        fileprivate var letters: [UInt32] = []
        fileprivate var maySkip: [Bool] = []
        /// UTF-16 offsets into the text.
        fileprivate var places: [Int] = []

        init(_ text: String) {
            self.text = text
            var connecting: [Int] = []
            var marked = Set<Int>()
            var pendingSpace = false
            var offset = 0
            let count = text.utf16.count
            letters.reserveCapacity(count)
            maySkip.reserveCapacity(count)
            places.reserveCapacity(count)
            for scalar in text.unicodeScalars {
                let place = offset
                offset += scalar.value > 0xFFFF ? 2 : 1
                switch scalar.value {
                case 0x06DF, 0x06E0:
                    if !letters.isEmpty, !pendingSpace { maySkip[letters.count - 1] = true }
                    continue
                case 0x064B...0x0652, 0x06E1:
                    marked.insert(letters.count - 1)
                    continue
                default:
                    break
                }
                guard let folded = SearchFoldTables.letter(scalar) else { continue }
                if folded == HeardSearch.space {
                    pendingSpace = !letters.isEmpty
                    continue
                }
                if pendingSpace {
                    letters.append(HeardSearch.space)
                    maySkip.append(false)
                    places.append(place)
                    pendingSpace = false
                }
                if scalar.value == 0x0671 { connecting.append(letters.count) }
                letters.append(folded)
                maySkip.append(scalar.value == 0x0671 || scalar.value == 0x0670)
                places.append(place)
            }
            for alif in connecting where alif + 2 < letters.count && letters[alif + 1] == HeardSearch.laam
                && !marked.contains(alif + 1) && HeardSearch.sunLetters.contains(letters[alif + 2]) {
                maySkip[alif + 1] = true
            }
        }
    }

    func isIn(_ line: Line, rule: SearchWordRule = .anywhere) -> Bool {
        line.letters.indices.contains { end(from: $0, in: line, rule: rule) != nil }
    }

    func isIn(_ text: String, rule: SearchWordRule = .anywhere) -> Bool { isIn(Line(text), rule: rule) }

    /// Where it stands in `text`, as UTF-16 offsets of the first and the last letter.
    func places(in text: String, rule: SearchWordRule = .anywhere) -> [ClosedRange<Int>] {
        let line = Line(text)
        var found: [ClosedRange<Int>] = []
        var start = 0
        while start < line.letters.count {
            guard let end = end(from: start, in: line, rule: rule) else {
                start += 1
                continue
            }
            found.append(line.places[start]...line.places[end - 1])
            start = end
        }
        return found
    }

    /// The letter after the match that starts at `start`, or nil when none does.
    private func end(from start: Int, in line: Line, rule: SearchWordRule) -> Int? {
        guard line.letters[start] == typed[0], let end = walk(start + 1, 1, line) else { return nil }
        let edge: SearchWordRule.Edge = isOneWord ? .wholeWord : rule.edge
        if edge == .wholeWord || edge == .startsWith {
            var before = start - 1
            while before >= 0, line.maySkip[before] { before -= 1 }
            guard before < 0 || line.letters[before] == Self.space else { return nil }
        }
        if edge == .wholeWord || edge == .endsWith {
            var after = end
            while after < line.letters.count, line.maySkip[after] { after += 1 }
            guard after == line.letters.count || line.letters[after] == Self.space else { return nil }
        }
        return end
    }

    private func walk(_ from: Int, _ typedFrom: Int, _ line: Line) -> Int? {
        var place = from, next = typedFrom
        while next < typed.count {
            guard place < line.letters.count else { return nil }
            if line.letters[place] == typed[next] {
                guard line.maySkip[place] else {
                    place += 1
                    next += 1
                    continue
                }
                if let end = walk(place + 1, next + 1, line) { return end }
            }
            guard line.maySkip[place] else { return nil }
            place += 1
        }
        return place
    }
}

private struct SearchWordRuleKey: EnvironmentKey {
    static let defaultValue: SearchWordRule = .anywhere
}

extension EnvironmentValues {
    /// Set by a search screen whose Match filter is on; read by every highlighter under it.
    var searchWordRule: SearchWordRule {
        get { self[SearchWordRuleKey.self] }
        set { self[SearchWordRuleKey.self] = newValue }
    }
}

/// Words of an ayah painted in one colour, by their places in the Hafs text (`AyahRow.contrastWords`).
struct PaintedWords: Equatable {
    let words: [Int]
    let color: Color
}

/// A stretch of a line (UTF-16 offsets into its text) in a colour of its own.
struct PaintedSpan {
    let range: NSRange
    let color: Color
}

struct HighlightedSnippet: View {
    @Environment(\.searchWordRule) private var wordRule

    // Deliberately NOT observing Settings: every snippet on screen re-rendered on every Settings
    // publish for a helper (`normalizeForAllahHighlight`) nothing called. Every input is a value the
    // parent passes (Phase 5, section 13 of the performance plan).

    let source: String
    let term: String
    let font: Font
    let accent: Color
    let fg: Color
    var preStyledSource: AttributedString? = nil
    var beginnerMode: Bool = false
    var trailingSuffix: String = ""
    var trailingSuffixFont: Font? = nil
    var trailingSuffixColor: Color? = nil
    /// Set after the suffix in the same run, styled and glued however the caller built it (the hadith
    /// chain's glyph, held to the chain's last word: `HadithRow.chainGlyph`).
    var trailingText: Text? = nil
    /// Text set BEFORE the source in the same run ("14: " before a book's title), so a title that wraps
    /// carries its number along the first line instead of parking it beside a centred block.
    var leadingPrefix: String = ""
    var leadingPrefixFont: Font? = nil
    var leadingPrefixColor: Color? = nil
    var lineLimit: Int? = nil
    /// With `lineLimit`, also RESERVE the clamped height (iOS 16+/watchOS 9+; plain clamp below): a
    /// one-line snippet occupies the same box as a full one, so preview cards line up. NOTE: an outer
    /// `.lineLimit` can never do this job - the unconditional `.lineLimit(lineLimit)` below sets the
    /// innermost value (nil = unlimited), which silently overrides whatever a caller wraps around this.
    var reservesSpace: Bool = false
    var highlightAllahNames: Bool = false
    /// When `true`, this field is guaranteed to show at least one highlight: if no confident match is found
    /// the fuzzy last-resorts (Arabic partial-prefix, closest/longest word) kick in so the user always sees
    /// *something*. Meant for ayah search, and only for the field(s) that actually matched the query.
    ///
    /// When `false` (the default, used by Surah rows and anywhere a single query is shown against several
    /// fields side-by-side), only high-confidence matches are colored - exact substring, a full
    /// alef-insensitive Arabic match, or a phrase-prefix. A field that doesn't really contain the term is
    /// left un-highlighted, so a query that matched only the transliteration doesn't also paint the English
    /// name and the Arabic name.
    var guaranteeMatch: Bool = false
    /// Extra spans (UTF-16 offsets into `source`) colored with the accent IN ADDITION to `term`'s own
    /// matches. This is the cross-language word highlight's delivery path: the search row computes,
    /// through the word-by-word gloss pack, which English words align with an Arabic query hit (and
    /// vice versa) and hands the spans in here - the snippet itself stays language-agnostic.
    var extraHighlightRanges: [NSRange] = []
    /// Spans in a colour of their own over the rest: where a repeated phrase's ayah goes its own way, in the
    /// translation as in the Arabic (`AyahRow.contrastWords`).
    var contrastRanges: [PaintedSpan] = []
    /// Spans (UTF-16 offsets into `source`) washed with `washColor` BEHIND the text - the recited
    /// word (WordHighlight.swift) on a row drawn through this one-Text renderer. A background, so
    /// tajweed and the rest of the paint stay as they are.
    var washRanges: [NSRange] = []
    var washColor: Color? = nil
    /// The translator's footnote numbers, raised, at these places in `source` (`FootnoteStyle.marked`).
    var noteMarks: [FootnoteMark] = []
    /// Numbers that are in `source` already and lead to a note (`FootnoteStyle.linking`).
    var noteNumbers: [FootnoteNumber] = []
    var body: some View {
        let resolvedSearchTerm = searchTerm
        let needsSearchHighlight = !resolvedSearchTerm.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !extraHighlightRanges.isEmpty || !contrastRanges.isEmpty
        let needsAttributedWork = needsSearchHighlight || highlightAllahNames || preStyledSource != nil
            || !washRanges.isEmpty || !noteMarks.isEmpty || !noteNumbers.isEmpty
        let plainSuffix = Text(trailingSuffix)
            .font(trailingSuffixFont ?? font)
            .foregroundColor(trailingSuffixColor ?? fg)
        // The three-piece shape the body already interpolates, so the string catalog gains no key.
        let suffixText = trailingText.map { Text("\(plainSuffix)\($0)\(Text(verbatim: ""))") } ?? plainSuffix
        let prefixText = Text(leadingPrefix)
            .font(leadingPrefixFont ?? font)
            .foregroundColor(leadingPrefixColor ?? fg)

        if needsAttributedWork {
            let highlightedText = memoizedHighlightedText(term: resolvedSearchTerm,
                                                          needsSearchHighlight: needsSearchHighlight)

            limited(Text("\(prefixText)\(Text(highlightedText))\(suffixText)"))
        } else {
            limited(Text("\(prefixText)\(Text(source).foregroundColor(fg))\(suffixText)"))
        }
    }

    /// The final string, memoized per (every input) - Phase 5 step 11. The highlight and the
    /// Allah-name scan re-ran per body pass for every visible row, on every publish.
    private func memoizedHighlightedText(term: String, needsSearchHighlight: Bool) -> AttributedString {
        let memoKey = Self.memoKey(
            source: source, term: term, font: font, accent: accent, fg: fg,
            preStyled: preStyledSource, beginner: beginnerMode, allah: highlightAllahNames,
            guarantee: guaranteeMatch, extra: extraHighlightRanges, contrast: contrastRanges, wordRule: wordRule,
            wash: washRanges, washColor: washColor, marks: noteMarks, numbers: noteNumbers
        )
        if let hit = Self.memo.object(forKey: memoKey) { return hit.value }
        // When highlighting a search term, base the attributed text on the PLAIN `source` - never a
        // `preStyledSource` (e.g. tajweed-colored Arabic). The matched ranges are `String.Index` ranges
        // into `source`; a preStyledSource can have a different character layout (clean text / removed
        // dots / beginner spacing), so converting those indices into it silently fails (`Index(_, within:)`
        // returns nil) and a real - even exact - match never gets colored. On a matched row the search
        // highlight takes priority over tajweed, matching how text-search results are shown elsewhere.
        let base = needsSearchHighlight ? plainSourceAttributed() : baseAttributedText()
        let painted = applyWashRanges(to: applyExtraRanges(
            to: highlightAllahIfNeeded(
                source: source,
                baseAttributed: highlight(source: source, baseAttributed: base, term: term)
            )
        ))
        let built = FootnoteStyle.marked(FootnoteStyle.linking(painted, source: source, numbers: noteNumbers, accent: accent),
                                         source: source, marks: noteMarks, accent: accent, opensNotes: true, ink: fg)
        Self.memo.setObject(SnippetBox(built), forKey: memoKey)
        return built
    }

    private final class SnippetBox {
        let value: AttributedString
        init(_ value: AttributedString) { self.value = value }
    }

    private static let memo: NSCache<NSString, SnippetBox> = {
        let cache = NSCache<NSString, SnippetBox>()
        cache.countLimit = 400
        return cache
    }()

    /// Every input the attributed build reads. `font`, `accent` and `fg` fold through their
    /// descriptions (stable for a given configuration); a pre-styled source folds through its
    /// render digest (characters plus the colour runs), so a tajweed recolour is a different key.
    private static func memoKey(source: String, term: String, font: Font, accent: Color, fg: Color,
                                preStyled: AttributedString?, beginner: Bool, allah: Bool,
                                guarantee: Bool, extra: [NSRange], contrast: [PaintedSpan], wordRule: SearchWordRule,
                                wash: [NSRange] = [], washColor: Color? = nil,
                                marks: [FootnoteMark] = [], numbers: [FootnoteNumber] = []) -> NSString {
        var parts: [String] = [
            source, term, DescriptionMemo.describe(font), DescriptionMemo.describe(accent), DescriptionMemo.describe(fg),
            beginner ? "b" : "-", allah ? "a" : "-", guarantee ? "g" : "-", wordRule.rawValue,
            extra.map { "\($0.location):\($0.length)" }.joined(separator: ","),
            contrast.map { "\($0.range.location):\($0.range.length):\(DescriptionMemo.describe($0.color))" }.joined(separator: ","),
            wash.map { "\($0.location):\($0.length)" }.joined(separator: ",") + (washColor.map { DescriptionMemo.describe($0) } ?? ""),
            marks.map { "\($0.offset):\($0.number)" }.joined(separator: ","),
            numbers.map { "\($0.range.location):\($0.number)" }.joined(separator: ","),
        ]
        parts.append(preStyled.map { "\($0.renderDigest)" } ?? "plain")
        return parts.joined(separator: "\u{1F}") as NSString
    }

    /// Colors `extraHighlightRanges` with the accent. UTF-16 spans (instance-free, like the caches)
    /// are materialized against THIS `source` instance; a span that doesn't land on character
    /// boundaries is skipped rather than trusted.
    private func applyExtraRanges(to attributed: AttributedString) -> AttributedString {
        guard !extraHighlightRanges.isEmpty || !contrastRanges.isEmpty else { return attributed }
        var result = attributed
        for span in extraHighlightRanges.map({ PaintedSpan(range: $0, color: accent) }) + contrastRanges {
            guard let range = Range(span.range, in: source),
                  let start = AttributedString.Index(range.lowerBound, within: result),
                  let end = AttributedString.Index(range.upperBound, within: result) else { continue }
            result[start..<end].foregroundColor = span.color
        }
        return result
    }

    /// Washes `washRanges` behind the text (the recited word), the same span rule as `applyExtraRanges`.
    private func applyWashRanges(to attributed: AttributedString) -> AttributedString {
        guard !washRanges.isEmpty else { return attributed }
        var result = attributed
        let color = (washColor ?? accent).opacity(0.3)
        for span in washRanges {
            guard let range = Range(span, in: source),
                  let start = AttributedString.Index(range.lowerBound, within: result),
                  let end = AttributedString.Index(range.upperBound, within: result) else { continue }
            result[start..<end].backgroundColor = color
        }
        return result
    }

    /// The one place the line clamp lands, so `reservesSpace` and the plain clamp can't drift apart.
    @ViewBuilder
    private func limited(_ text: Text) -> some View {
        if reservesSpace, let lineLimit, #available(iOS 16.0, watchOS 9.0, *) {
            text.font(font).lineLimit(lineLimit, reservesSpace: true)
        } else {
            text.font(font).lineLimit(lineLimit)
        }
    }

    private var searchTerm: String {
        beginnerMode ? term.map(String.init).joined(separator: " ") : term
    }

    // nonisolated: statics on a View struct inherit @MainActor, but the prewarm path (a detached task)
    // reads these - the fold tables are immutable and NSCache is thread-safe, so cross-thread access is
    // the design, not an accident. This is what silences the "main actor-isolated ... can not be
    // referenced from a nonisolated context" warnings on every target that compiles this file.
    nonisolated private static let englishHighlightStripSet: CharacterSet = {
        CharacterSet.punctuationCharacters.union(.symbols).union(.nonBaseCharacters)
    }()

    // MARK: - Caches

    private final class SourceNormEntry: NSObject {
        let normalizedSource: String
        /// UTF-16 offsets, NOT `String.Index`: cache entries are keyed by string CONTENT, so a hit can
        /// serve an equal-content instance different from the one the entry was built on - and indices
        /// are only defined for their own instance. Offsets are instance-free; `indices(atUTF16Offsets:in:)`
        /// rebuilds real indices for the exact string being rendered.
        let mapUTF16: [Int]
        init(_ n: String, _ m: [Int]) { normalizedSource = n; mapUTF16 = m }
    }

    private final class RangeEntry: NSObject {
        /// (lower, upper) UTF-16 offset pairs - instance-free, same reason as `SourceNormEntry.mapUTF16`.
        let spans: [(Int, Int)]
        init(_ s: [(Int, Int)]) { spans = s }
    }

    /// Rebuilds `String.Index` values for THIS `source` instance from stored UTF-16 offsets
    /// (non-decreasing; duplicates allowed - a collapsed space maps to the same character as the letter
    /// after it). One O(n) walk. Returns nil if any offset fails to land on a character boundary of this
    /// instance - impossible for equal content, but callers treat nil as a cache miss and recompute
    /// rather than trust the entry.
    nonisolated private static func indices(atUTF16Offsets offsets: [Int], in source: String) -> [String.Index]? {
        var result: [String.Index] = []
        result.reserveCapacity(offsets.count)
        var i = 0
        var utf16Pos = 0
        var idx = source.startIndex
        while i < offsets.count {
            if offsets[i] == utf16Pos {
                result.append(idx)
                i += 1
                continue
            }
            guard offsets[i] > utf16Pos, idx < source.endIndex else { return nil }
            let next = source.index(after: idx)
            utf16Pos += source.utf16.distance(from: idx, to: next)
            idx = next
        }
        return result
    }

    /// The stored-span twin: materializes `Range<String.Index>` values for THIS instance. Nil means an
    /// offset didn't line up (callers recompute fresh).
    nonisolated private static func ranges(fromUTF16Spans spans: [(Int, Int)], in source: String) -> [Range<String.Index>]? {
        guard !spans.isEmpty else { return [] }
        let wanted = Set(spans.flatMap { [$0.0, $0.1] }).sorted()
        guard let landed = indices(atUTF16Offsets: wanted, in: source) else { return nil }
        let lookup = Dictionary(uniqueKeysWithValues: zip(wanted, landed))
        var out: [Range<String.Index>] = []
        out.reserveCapacity(spans.count)
        for (lo, hi) in spans {
            guard let l = lookup[lo], let h = lookup[hi], l < h else { return nil }
            out.append(l..<h)
        }
        return out
    }

    /// Converts a range on THIS instance into instance-free UTF-16 offsets for storage.
    nonisolated private static func utf16Span(of range: Range<String.Index>, in source: String) -> (Int, Int) {
        (source.utf16.distance(from: source.startIndex, to: range.lowerBound),
         source.utf16.distance(from: source.startIndex, to: range.upperBound))
    }

    /// source → (normalizedSource, mapUTF16): amortises the O(n×k) per-character normalization.
    /// nonisolated(unsafe): NSCache is thread-safe by contract; the prewarm fills it off-main.
    nonisolated(unsafe) private static let sourceNormCache: NSCache<NSString, SourceNormEntry> = {
        let c = NSCache<NSString, SourceNormEntry>()
        c.countLimit = 7_000
        return c
    }()

    /// "source\0normalizedTerm" → matched ranges in original source: amortises the range search.
    private static let matchRangeCache: NSCache<NSString, RangeEntry> = {
        let c = NSCache<NSString, RangeEntry>()
        c.countLimit = 10_000
        return c
    }()

    /// source → Allah highlight ranges: amortises the O(n) per-render Allah scan.
    /// nonisolated(unsafe): NSCache is thread-safe by contract; `arabicAllahRanges` is nonisolated
    /// because the word-by-word reader and the prewarm call it off the main actor.
    nonisolated(unsafe) private static let allahRangeCache: NSCache<NSString, RangeEntry> = {
        let c = NSCache<NSString, RangeEntry>()
        c.countLimit = 7_000
        return c
    }()

    private func normalizeEnglishForHighlight(_ text: String, trimWhitespace: Bool) -> String {
        Self.normalizeEnglishForHighlightText(text, trimWhitespace: trimWhitespace)
    }

    /// The SEARCH-side twin of the highlight normalization: same punctuation/symbol strip + lowercase.
    /// Hadith search folds BOTH its index and its queries through this, so "aishah" matches "'A'ishah"
    /// exactly where the highlighter would color it - the matcher used to be stricter than the
    /// highlighter (plain `lowercased()`), silently missing apostrophe/diacritic narrator names.
    nonisolated static func foldedEnglishForSearch(_ text: String) -> String {
        normalizeEnglishForHighlightText(text, trimWhitespace: false)
    }

    nonisolated static func normalizeEnglishForHighlightText(_ text: String, trimWhitespace: Bool) -> String {
        // Accents fold like every search fold does, so a typed "sahih" paints "Ṣaḥīḥ" in a narration.
        // An en or em dash is a word break here as in the search fold (`SearchFoldTables.fold`):
        // stripped like other punctuation it glued "forefathers\u{2014}Abraham" into one word, and
        // "sabr" was painted across the join.
        var cleaned = String(String.UnicodeScalarView(text.foldingLatinDiacritics.unicodeScalars.compactMap { scalar -> Unicode.Scalar? in
            if scalar.value == 0x2013 || scalar.value == 0x2014 { return " " }
            return Self.englishHighlightStripSet.contains(scalar) ? nil : scalar
        })).lowercased()

        if trimWhitespace {
            cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        return cleaned
    }

    /// Populates the fold cache for `sources` - safe to call from ANY thread (NSCache is thread-safe, and the
    /// fold reads only immutable static tables). The search pipeline calls this from its background task with
    /// the exact strings the result rows are about to render, so each row's first body evaluation is a cache
    /// hit instead of paying the O(source × fold) cost on the main thread.
    // nonisolated: pure string work over thread-safe NSCache, called from a detached task off-main -
    // View statics otherwise inherit @MainActor and Swift 6 makes that call an error.
    nonisolated static func prewarmNormalization(of sources: [String]) {
        for source in sources where !source.isEmpty {
            let key = source as NSString
            guard sourceNormCache.object(forKey: key) == nil else { continue }
            let built = normalizedSourceAndMap(for: source)
            sourceNormCache.setObject(SourceNormEntry(built.normalized, built.mapUTF16), forKey: key)
        }
    }

    /// The fold the highlighter itself matches against, served from (and filling) the same
    /// content-keyed cache `highlight()` uses - so a "does this field contain the query?" check made
    /// with it always agrees with the ranges the snippet will actually color.
    nonisolated static func cachedNormalizedSource(for source: String) -> String {
        guard !source.isEmpty else { return "" }
        let key = source as NSString
        if let cached = sourceNormCache.object(forKey: key) { return cached.normalizedSource }
        let built = normalizedSourceAndMap(for: source)
        sourceNormCache.setObject(SourceNormEntry(built.normalized, built.mapUTF16), forKey: key)
        return built.normalized
    }

    /// Whether the ladder's confident rungs would color this folded source for this folded term: an
    /// exact substring, or the phrase-prefix rule (leading words equal, last word a prefix). The
    /// per-field match test the hadith rows use to decide which field carries the term - the ayah
    /// rows' `sourceMatchesQuery`, shared. A `false` on every field means the row should force one
    /// field with `guaranteeMatch` so the user still sees at least one highlight.
    nonisolated static func foldedSourceMatches(_ normalizedSource: String, normalizedTerm: String) -> Bool {
        guard !normalizedSource.isEmpty, !normalizedTerm.isEmpty else { return false }
        if normalizedSource.contains(normalizedTerm) { return true }
        if !normalizedTerm.containsArabicLetters {
            let spellings = LatinSpelling.alternatives(of: normalizedTerm, hyphensDropped: true)
            if spellings.dropFirst().contains(where: { normalizedSource.contains($0) }) { return true }
        }

        let queryTokens = normalizedTerm
            .split(separator: " ")
            .map(String.init)
            .filter { !$0.isEmpty }
        guard !queryTokens.isEmpty else { return false }

        let sourceTokens = normalizedTokenRanges(in: normalizedSource)
        guard sourceTokens.count >= queryTokens.count else { return false }

        for start in 0...(sourceTokens.count - queryTokens.count) {
            var matched = true
            for offset in queryTokens.indices {
                let sourceToken = String(normalizedSource[sourceTokens[start + offset]])
                let queryToken = queryTokens[offset]
                if offset == queryTokens.count - 1 {
                    if !sourceToken.hasPrefix(queryToken) {
                        matched = false
                        break
                    }
                } else if sourceToken != queryToken {
                    matched = false
                    break
                }
            }
            if matched { return true }
        }
        return false
    }

    private func normalizeForSearch(_ text: String, trimWhitespace: Bool) -> String {
        Self.normalizeForSearchText(text, trimWhitespace: trimWhitespace)
    }

    /// Static so the search pipeline can run it off the main thread (see `prewarmNormalization`). Reads only
    /// `Settings.shared.cleanSearch`, which is a pure scalar-map fold - thread-safe.
    nonisolated static func normalizeForSearchText(_ text: String, trimWhitespace: Bool) -> String {
        // Strip search operators (`# ^ % $ …`) first so a query like `#الله` or `^Allah%` highlights the
        // residual word instead of failing to match (the source text never contains these characters).
        let base = text.removingAyahSearchOperators
        if !base.containsArabicLetters {
            return Self.normalizeEnglishForHighlightText(base, trimWhitespace: trimWhitespace)
        }
        return Settings.shared.cleanSearch(base, whitespace: trimWhitespace)
            .removingArabicDiacriticsAndSigns
    }

    /// The typed term as this source is matched against it. A ى that may be a yaa without its dots (رضى) is read as the
    /// source has it: رضا where that stands, else رضي.
    nonisolated static func normalizedTerm(_ term: String, in source: String) -> String {
        let typed = normalizeForSearchText(ArabicWriting.dottingYaas(term), trimWhitespace: true)
        let others = ArabicWriting.yaaSpellings(of: term)
        guard !others.isEmpty else { return typed }
        let folded = cachedNormalizedSource(for: source)
        return folded.contains(typed) ? typed
            : others.lazy.map { normalizeForSearchText($0, trimWhitespace: true) }.first(where: folded.contains) ?? typed
    }

    private func baseAttributedText() -> AttributedString {
        if let preStyledSource {
            return preStyledSource
        }

        return plainSourceAttributed()
    }

    /// A plain attributed copy of `source` with the base foreground color - indices always align with
    /// `source`, so highlight ranges computed against `source` map cleanly onto it.
    private func plainSourceAttributed() -> AttributedString {
        var attributed = AttributedString(source)
        attributed.foregroundColor = fg
        return attributed
    }

    private func highlight(source: String, baseAttributed: AttributedString, term: String) -> AttributedString {
        var attributed = baseAttributed

        let normalizedTerm = Self.normalizedTerm(term, in: source)
        guard !normalizedTerm.isEmpty else { return attributed }

        // --- Steps 1 and 2: the fold and the matched ranges, each through its cache ---
        let matchedRanges = Self.hamzaRanges(of: term, in: source, wordRule: wordRule) {
            Self.matchedRanges(in: source, normalizedTerm: normalizedTerm, guaranteeMatch: guaranteeMatch, wordRule: wordRule)
        }

        // --- Step 3: apply accent colour to each matched range ---
        for range in matchedRanges {
            if let start = AttributedString.Index(range.lowerBound, within: attributed),
               let end = AttributedString.Index(range.upperBound, within: attributed) {
                attributed[start..<end].foregroundColor = accent
            }
        }

        return attributed
    }

    /// The ranges `highlight` paints for an already-folded term, in the original source: the ladder
    /// below, behind the two content-keyed caches.
    private static func matchedRanges(in source: String, normalizedTerm: String, guaranteeMatch: Bool,
                                      wordRule: SearchWordRule = .anywhere) -> [Range<String.Index>] {
        // Exact Letters lights the typed letters and nothing the fold would have taken for them, a row
        // it kept for its other lane included.
        if let letters = wordRule.letters { return letters.ranges(in: source) }
        // --- Step 1: normalizedSource + UTF-16 map, cached per source CONTENT ---
        let sourceKey = source as NSString
        let normEntry: SourceNormEntry
        if let cached = sourceNormCache.object(forKey: sourceKey) {
            normEntry = cached
        } else {
            let built = normalizedSourceAndMap(for: source)
            normEntry = SourceNormEntry(built.normalized, built.mapUTF16)
            sourceNormCache.setObject(normEntry, forKey: sourceKey)
        }

        // --- Step 2: matched ranges in original source, cached per (source, normalizedTerm, guarantee) ---
        // `guaranteeMatch` changes which fallbacks run, so it must be part of the key - otherwise the same
        // source+term shown once as a matched ayah field and once as a non-matching sibling would collide.
        // Cached as UTF-16 spans and materialized for THIS instance; a nil materialization (offsets that
        // don't land on this instance's character boundaries - impossible for equal content) falls through
        // to a fresh compute instead of being trusted.
        let matchKey = "\(guaranteeMatch ? "1" : "0")\(wordRule.rawValue)\u{0000}\(source)\u{0000}\(normalizedTerm)" as NSString
        var matchedRanges: [Range<String.Index>]? = nil
        if let cached = matchRangeCache.object(forKey: matchKey) {
            matchedRanges = ranges(fromUTF16Spans: cached.spans, in: source)
        }
        if matchedRanges == nil {
            // Instance-true indices for the cached fold; if the entry somehow doesn't fit this instance,
            // rebuild the fold fresh - the fresh offsets fit by construction.
            let normalizedSource: String
            let indexMap: [String.Index]
            if let materialized = indices(atUTF16Offsets: normEntry.mapUTF16, in: source) {
                normalizedSource = normEntry.normalizedSource
                indexMap = materialized
            } else {
                let built = normalizedSourceAndMap(for: source)
                normalizedSource = built.normalized
                indexMap = indices(atUTF16Offsets: built.mapUTF16, in: source) ?? []
            }

            let computed = matchRanges(
                in: source,
                normalizedSource: normalizedSource,
                indexMap: indexMap,
                normalizedTerm: normalizedTerm,
                guaranteeMatch: guaranteeMatch,
                wordRule: wordRule
            )
            matchRangeCache.setObject(
                RangeEntry(computed.map { utf16Span(of: $0, in: source) }),
                forKey: matchKey
            )
            matchedRanges = computed
        }
        return matchedRanges ?? []
    }

    /// Where a RAW term lands in `source`, as UTF-16 spans: exactly what a snippet of the whole source
    /// would paint. For a row that shows only a WINDOW of a long text (the hadith search results) and
    /// has to know where the match sits before it can choose the window; it hands the spans that
    /// fall inside back as `extraHighlightRanges`.
    /// `wordRule`: the Match button's rule, so the window opens on a hit the paint will accept.
    static func matchSpans(in source: String, term: String, guaranteeMatch: Bool,
                           wordRule: SearchWordRule = .anywhere) -> [NSRange] {
        let normalizedTerm = normalizedTerm(term, in: source)
        guard !source.isEmpty, !normalizedTerm.isEmpty else { return [] }
        return hamzaRanges(of: term, in: source, wordRule: wordRule) {
            matchedRanges(in: source, normalizedTerm: normalizedTerm, guaranteeMatch: guaranteeMatch, wordRule: wordRule)
        }.map { NSRange($0, in: source) }
    }

    // MARK: A typed hamza

    /// The ranges to paint, a typed ء counting as it does in the search (`Settings.HamzaPrecisionFilter`). The fold
    /// below drops it, so ءالله found the one ayah that has it and then lit every ٱللَّه in it (Abu, 2026-12-29:
    /// "Allah with a hamza at the beginning but it highlights all Allah"), and ماء lit every ما. With a ء typed, the
    /// term is looked for in the text with its hamzas kept; `without` is what is painted otherwise.
    ///
    /// Where the text holds the letters another way (a spelling the fold's later rungs know), `without` stands, cut to
    /// the words that have a hamza when any of them does: something is always lit, and never more than matched.
    ///
    /// Of several places, the ones with another vowel than the one typed are left unlit (`TashkeelRank.kept`).
    nonisolated static func hamzaRanges(of term: String, in source: String, wordRule: SearchWordRule = .anywhere,
                                        without: () -> [Range<String.Index>]) -> [Range<String.Index>] {
        TashkeelRank.kept(lettersRanges(of: term, in: source, wordRule: wordRule, without: without), in: source, term: term)
    }

    nonisolated private static func lettersRanges(of term: String, in source: String, wordRule: SearchWordRule,
                                                  without: () -> [Range<String.Index>]) -> [Range<String.Index>] {
        guard wordRule.letters == nil, source.containsArabicLetters, term.containsArabicLetters else { return without() }
        guard term.containsBareHamza else {
            // The letters as typed first; where they are not here, the word as this text spells it. The rungs of
            // `without` know it only by its alifs, so يسئلونك lit nothing in the ayah it had found.
            guard let spelled = SpelledOtherwise(term) else { return without() }
            let folded = cachedNormalizedSource(for: source), typed = normalizedTerm(term, in: source)
            if folded.contains(typed) || SearchFoldTables.mushafReading(ofFolded: typed).map(folded.contains) ?? false { return without() }
            let together = spelled.ranges(in: source, rule: wordRule)
            if !together.isEmpty { return mergedMatchRanges(together, in: source) }
            // Typed from the ear, or its words all here as typed: the rungs of `without` have those.
            let words = typed.split(separator: " ")
            guard words.count > 1, !words.allSatisfy({ folded.contains($0) }),
                  HeardSearch(term)?.isIn(source, rule: wordRule) != true else { return without() }
            let apart = spelled.ranges(in: source, rule: wordRule, apart: true)
            return apart.isEmpty ? without() : mergedMatchRanges(apart, in: source)
        }
        let typed = hamzaFold(ArabicWriting.dottingYaas(term.removingAyahSearchOperators))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard typed.contains(where: { $0 != "\u{0621}" && !$0.isWhitespace }) else { return without() }
        let built = normalizedSourceAndMap(for: source, fold: hamzaFold)
        guard let indexMap = indices(atUTF16Offsets: built.mapUTF16, in: source) else { return without() }

        func places(of run: String) -> [Range<String.Index>] {
            var found: [Range<String.Index>] = []
            var from = built.normalized.startIndex
            while from < built.normalized.endIndex,
                  let match = built.normalized.range(of: run, range: from..<built.normalized.endIndex) {
                guard wordRule.accepts(match, in: built.normalized) else {
                    from = built.normalized.index(after: match.lowerBound)
                    continue
                }
                if let range = originalRange(in: source, normalizedSource: built.normalized, matchRange: match, indexMap: indexMap) {
                    found.append(range)
                }
                from = match.upperBound
            }
            return found
        }

        // As typed, with the calling يا joined to its word, and as the mushaf spells its waw nouns: the filter's lanes.
        for run in [typed, typed.joiningVocativeYaForSearch, SearchFoldTables.mushafReading(ofFolded: typed) ?? typed] {
            let found = places(of: run)
            if !found.isEmpty { return mergedMatchRanges(found, in: source) }
        }
        // Its words apart, when every one of them is here.
        let words = typed.split(separator: " ").map(String.init).filter { $0.count >= 2 }
        if words.count > 1 {
            let apart = words.map(places)
            if !apart.contains(where: \.isEmpty) { return mergedMatchRanges(apart.flatMap { $0 }, in: source) }
        }
        for apart in [false, true] {
            if let spelled = SpelledOtherwise(term)?.ranges(in: source, rule: wordRule, apart: apart), !spelled.isEmpty {
                return mergedMatchRanges(spelled, in: source)
            }
        }
        let loose = without()
        guard words.count <= 1 else { return loose }
        let withHamza = loose.filter { hasHamza(source[wordRange(around: $0, in: source)]) }
        return withHamza.isEmpty ? loose : withHamza
    }

    /// Places in a folded text back in the text it was folded from.
    nonisolated static func ranges(of places: [Range<String.Index>], in source: String,
                                   normalized built: (normalized: String, mapUTF16: [Int])) -> [Range<String.Index>] {
        guard let indexMap = indices(atUTF16Offsets: built.mapUTF16, in: source) else { return [] }
        return places.compactMap {
            originalRange(in: source, normalizedSource: built.normalized, matchRange: $0, indexMap: indexMap)
        }
    }

    /// The search's fold with every ء kept, the ones on a waw or a yaa seat too.
    nonisolated static func hamzaFold(_ text: String) -> String {
        Settings.shared.cleanSearchKeepingHamza(text).removingArabicDiacriticsAndSigns
    }

    /// A hamza of its own, on a waw or a yaa, or over the line.
    nonisolated static func hasHamza(_ text: Substring) -> Bool {
        text.unicodeScalars.contains { [0x0621, 0x0624, 0x0626, 0x0654].contains($0.value) }
    }

    nonisolated private static func wordRange(around range: Range<String.Index>, in source: String) -> Range<String.Index> {
        var start = range.lowerBound, end = range.upperBound
        while start > source.startIndex, !source[source.index(before: start)].isWhitespace { start = source.index(before: start) }
        while end < source.endIndex, !source[end].isWhitespace { end = source.index(after: end) }
        return start..<end
    }

    /// The canonical match-range ladder, shared by the list snippet (`highlight`, via its caches) and the
    /// mushaf page reader so BOTH surfaces color the same substrings for the same query: exact normalized
    /// substring → Arabic alef-insensitive skeleton → phrase-prefix → (only with `guaranteeMatch`) the
    /// closest-word safety net. The caller supplies the already-folded source + index map so a cached fold
    /// is reused rather than recomputed.
    nonisolated static func matchRanges(
        in source: String,
        normalizedSource: String,
        indexMap: [String.Index],
        normalizedTerm: String,
        guaranteeMatch: Bool,
        wordRule: SearchWordRule = .anywhere
    ) -> [Range<String.Index>] {
        var ranges: [Range<String.Index>] = []
        var searchStart = normalizedSource.startIndex
        while searchStart < normalizedSource.endIndex,
              let matchRange = normalizedSource.range(of: normalizedTerm, range: searchStart..<normalizedSource.endIndex) {
            // A hit the Match rule turns down (رب inside أربعة under Whole Word) is stepped over by one
            // character, not by its length, so a real hit overlapping it is still found.
            guard wordRule.accepts(matchRange, in: normalizedSource) else {
                searchStart = normalizedSource.index(after: matchRange.lowerBound)
                continue
            }
            if let orig = originalRange(
                in: source,
                normalizedSource: normalizedSource,
                matchRange: matchRange,
                indexMap: indexMap
            ) {
                ranges.append(orig)
            }
            searchStart = matchRange.upperBound
        }
        // The typed letters are not here, but the word may be, as the mushaf spells it (الزكاة is
        // ٱلزَّكَوٰةَ, الليل is ٱلَّيۡلِ; `SearchFoldTables.mushafReading`). That spelling is painted
        // where it stands, by this same ladder short of its guesses: without it the rungs below lit
        // a fragment of the typed word, or the "closest" word of the ayah.
        if ranges.isEmpty, let mushaf = SearchFoldTables.mushafReading(ofFolded: normalizedTerm) {
            let spelled = matchRanges(in: source, normalizedSource: normalizedSource, indexMap: indexMap,
                                      normalizedTerm: mushaf, guaranteeMatch: false, wordRule: wordRule)
            if !spelled.isEmpty { return spelled }
        }
        // Typed as it is heard, the letters joining drops left out (نبأ بني in نَبَأَ ٱبۡنَيۡ): the words lit whole.
        if ranges.isEmpty, wordRule.letters == nil, let heard = HeardSearch(folded: normalizedTerm) {
            let spoken = heard.places(in: source, rule: wordRule).compactMap { place -> Range<String.Index>? in
                guard place.upperBound < source.utf16.count else { return nil }
                let first = String.Index(utf16Offset: place.lowerBound, in: source)
                let last = String.Index(utf16Offset: place.upperBound, in: source)
                return source.rangeOfComposedCharacterSequence(at: first).lowerBound
                    ..< endTakingMarks(source.rangeOfComposedCharacterSequence(at: last).upperBound, in: source)
            }
            if !spoken.isEmpty { return mergedMatchRanges(spoken, in: source) }
        }
        // The same for a word this app writes with marks and the reader typed another way ("saheeh" is
        // ṣaḥīḥ, "zuhr" is Dhuhr, "abdur rahman bin auf" is ʿAbd ar-Raḥmān ibn ʿAwf; `LatinSpelling`), and for a recited line typed the way it is said
        // ("bismillahir rahmanir raheem" is bismi llāhi r-raḥmāni r-raḥīm).
        if ranges.isEmpty, !normalizedTerm.containsArabicLetters {
            for spelling in LatinSpelling.alternatives(of: normalizedTerm, hyphensDropped: true).dropFirst()
            where normalizedSource.contains(spelling) {
                let spelled = matchRanges(in: source, normalizedSource: normalizedSource, indexMap: indexMap,
                                          normalizedTerm: spelling, guaranteeMatch: false, wordRule: wordRule)
                if !spelled.isEmpty { return spelled }
            }
            if wordRule == .anywhere || guaranteeMatch,
               let run = LatinSpelling.recitedRange(of: normalizedTerm, inFolded: normalizedSource, of: source),
               let found = originalRange(in: source, normalizedSource: normalizedSource, matchRange: run, indexMap: indexMap) {
                return mergedMatchRanges([found], in: source)
            }
        }
        // Words apart: a query whose words are all here but not side by side ("anger control" under All
        // Words, `mercy & patience`, a ranked hit) painted at most a fallback's guess, because every
        // other rung looks for the words as ONE run. When EVERY word is present, each is painted where
        // it stands; short Latin words are skipped so "in" and "of" do not light up half the line.
        // Ahead of the loose fallbacks on purpose: an English narration carrying ﷺ counts as Arabic
        // there, and the partial-prefix matcher then painted one word and stopped.
        if ranges.isEmpty {
            let words = normalizedTerm.split(separator: " ").map(String.init)
                .filter { $0.count >= ($0.containsArabicLetters ? 2 : 3) }
            if words.count > 1 {
                var apart: [Range<String.Index>] = []
                var missing = false
                for typed in words {
                    var from = normalizedSource.startIndex
                    var foundWord = false
                    // A name typed another way is painted as it stands here ("bin" among other words is ibn).
                    let word = normalizedSource.contains(typed) || typed.containsArabicLetters ? typed
                        : typed == "bin" ? "ibn"
                        : LatinSpelling.alternatives(of: typed, hyphensDropped: true).dropFirst().first ?? typed
                    while from < normalizedSource.endIndex,
                          let found = normalizedSource.range(of: word, range: from..<normalizedSource.endIndex) {
                        guard wordRule.accepts(found, in: normalizedSource) else {
                            from = normalizedSource.index(after: found.lowerBound)
                            continue
                        }
                        if let orig = originalRange(in: source, normalizedSource: normalizedSource,
                                                    matchRange: found, indexMap: indexMap) {
                            apart.append(orig)
                            foundWord = true
                        }
                        from = found.upperBound
                    }
                    if !foundWord { missing = true; break }
                }
                if !missing {
                    ranges = apart.sorted { $0.lowerBound < $1.lowerBound }
                }
            }
        }
        // Arabic fallback: an alef-insensitive match (so الرحمن / الرحمان / الرحمٰن all match), with a
        // longest-prefix partial match so something is always highlighted even when the exact phrase
        // isn't present. This is why exact substring matching alone was missing most Arabic terms.
        // The loose rungs below know nothing of word edges, so under a Match rule they run only for a
        // field known to hold the hit (`guaranteeMatch`): a matched row is never left unpainted, and a
        // sibling field is never painted with a look-alike.
        let allowsLooseRungs = wordRule == .anywhere || guaranteeMatch
        if ranges.isEmpty, allowsLooseRungs, source.containsArabicLetters {
            ranges = arabicLooseRanges(
                source: source,
                normalizedSource: normalizedSource,
                indexMap: indexMap,
                normalizedTerm: normalizedTerm,
                guaranteeMatch: guaranteeMatch
            )
        }
        // Phrase-prefix fallback for BOTH scripts: highlights consecutive words where the leading words
        // match and the final word is a prefix (e.g. "those who believ" → "those who believe"). This is
        // the same "close match" rule the verse search itself uses, so English close matches - which
        // previously highlighted nothing - now get colored like the Arabic ones.
        if ranges.isEmpty, allowsLooseRungs {
            ranges = phrasePrefixRanges(
                in: source,
                normalizedSource: normalizedSource,
                normalizedTerm: normalizedTerm,
                indexMap: indexMap
            )
        }
        // Final safety net - ONLY when this field is expected to contain the match (`guaranteeMatch`, i.e.
        // ayah search on the field that actually matched). If nothing matched yet, highlight the closest
        // word(s) in THIS field so the user always sees at least one thing for their query. It works on the
        // original words normalized individually, so it doesn't depend on the whole-string index alignment
        // the paths above need - which can silently fail on heavily-marked Arabic and leave a real match
        // un-highlighted. Skipped by default so a query that matched a sibling field doesn't force a
        // spurious highlight here.
        // Never across scripts: a Latin query has no "closest word" in an Arabic line (or the other way
        // round), and asking for one painted an arbitrary word, usually the longest in the ayah,
        // beside the words the cross-language lookup had correctly lit ("mercy patience" lit
        // وَيَسْتَخْرِجَا in 18:82). The cross-language spans are that line's highlight.
        if ranges.isEmpty, guaranteeMatch,
           normalizedTerm.containsArabicLetters == source.containsArabicLetters {
            ranges = closestMatchRanges(in: source, normalizedTerm: normalizedTerm)
        }
        // Exactly the letters that matched, never the word around them: "na" lights the "Na" of
        // An-Najm and nothing more, "believ" lights those letters of "believers". The rungs above
        // already make sure SOMETHING is lit for every matched row; what that something covers is
        // what matched (Abu, 2026-10-20: "I want SOMETHING highlighted, doesn't mean I want the
        // whole thing"). Touching ranges merge so a phrase still reads as one span.
        return mergedMatchRanges(ranges, in: source)
    }

    /// The ladder's ranges trimmed and merged, with NO growth to word edges: each range keeps exactly
    /// the letters it matched. A range that ends on whitespace ("patience " as the longest prefix of
    /// "patience hardship") sheds it, and overlapping or touching ranges merge so a phrase is one span.
    /// Whole-word snapping lived here from 2026-08-29 to 2026-10-20 and was withdrawn: "na" filling all
    /// of "Najm" read as a wrong highlight. The matched letters are what the reader wants to see.
    nonisolated private static func mergedMatchRanges(
        _ ranges: [Range<String.Index>],
        in source: String
    ) -> [Range<String.Index>] {
        guard !ranges.isEmpty else { return ranges }
        var merged: [Range<String.Index>] = []
        for range in ranges.sorted(by: { $0.lowerBound < $1.lowerBound }) {
            var start = range.lowerBound
            var end = range.upperBound
            while start < end, source[start].isWhitespace { start = source.index(after: start) }
            while end > start, source[source.index(before: end)].isWhitespace { end = source.index(before: end) }
            guard start < end else { continue }
            if let last = merged.last, last.upperBound >= start {
                merged[merged.count - 1] = last.lowerBound..<max(last.upperBound, end)
            } else {
                merged.append(start..<end)
            }
        }
        return merged
    }

    /// Convenience for callers without a cached fold (the mushaf page reader): folds `source` fresh, then
    /// runs the shared ladder. Returns ranges into `source`, empty when the term genuinely isn't present
    /// (so an English query on an Arabic page highlights nothing rather than washing the whole ayah).
    nonisolated static func matchRanges(
        of term: String,
        in source: String,
        guaranteeMatch: Bool = false,
        wordRule: SearchWordRule = .anywhere
    ) -> [Range<String.Index>] {
        if let letters = wordRule.letters { return letters.ranges(in: source) }
        let normalizedTerm = normalizedTerm(term, in: source)
        guard !normalizedTerm.isEmpty else { return [] }
        let built = normalizedSourceAndMap(for: source)
        guard let indexMap = indices(atUTF16Offsets: built.mapUTF16, in: source) else { return [] }
        return hamzaRanges(of: term, in: source, wordRule: wordRule) {
            matchRanges(
                in: source,
                normalizedSource: built.normalized,
                indexMap: indexMap,
                normalizedTerm: normalizedTerm,
                guaranteeMatch: guaranteeMatch,
                wordRule: wordRule
            )
        }
    }

    nonisolated private static func phrasePrefixRanges(
        in source: String,
        normalizedSource: String,
        normalizedTerm: String,
        indexMap: [String.Index]
    ) -> [Range<String.Index>] {
        let queryTokens = normalizedTerm
            .split(separator: " ")
            .map(String.init)
            .filter { !$0.isEmpty }
        guard !queryTokens.isEmpty else { return [] }

        let sourceTokens = normalizedTokenRanges(in: normalizedSource)
        guard sourceTokens.count >= queryTokens.count else { return [] }

        var ranges: [Range<String.Index>] = []
        for start in 0...(sourceTokens.count - queryTokens.count) {
            var matched = true

            for offset in queryTokens.indices {
                let tokenRange = sourceTokens[start + offset]
                let sourceToken = String(normalizedSource[tokenRange])
                let queryToken = queryTokens[offset]

                if offset == queryTokens.count - 1 {
                    if !sourceToken.hasPrefix(queryToken) {
                        matched = false
                        break
                    }
                } else if sourceToken != queryToken {
                    matched = false
                    break
                }
            }

            guard matched else { continue }

            let lower = sourceTokens[start].lowerBound
            let lastTokenRange = sourceTokens[start + queryTokens.count - 1]
            let lastToken = String(normalizedSource[lastTokenRange])
            let upper: String.Index
            if lastToken == queryTokens.last {
                upper = lastTokenRange.upperBound
            } else {
                upper = normalizedSource.index(lastTokenRange.lowerBound, offsetBy: queryTokens.last?.count ?? 0)
            }

            if let orig = originalRange(
                in: source,
                normalizedSource: normalizedSource,
                matchRange: lower..<upper,
                indexMap: indexMap
            ) {
                ranges.append(orig)
            }
        }

        return ranges
    }

    /// Alef-insensitive matching with a longest-prefix partial fallback.
    ///
    /// `normalizeForSearch` already folds the dagger alef (ٰ) to a plain alef, so dropping every "ا" from
    /// both the source and the term produces a skeleton where الرحمن, الرحمان and الرحمٰن all compare equal.
    /// The kept-character → source-index map lets a skeleton match map back to a contiguous original range.
    /// If the whole term skeleton isn't found, the longest leading chunk (≥ 2 letters) is highlighted - but
    /// only when `guaranteeMatch` is set, so this "always sees *something*" fuzziness is limited to fields
    /// that are meant to contain the match (ayah search) and doesn't leak onto side-by-side sibling fields.
    nonisolated private static func arabicLooseRanges(
        source: String,
        normalizedSource: String,
        indexMap: [String.Index],
        normalizedTerm: String,
        guaranteeMatch: Bool
    ) -> [Range<String.Index>] {
        guard indexMap.count == normalizedSource.count else { return [] }

        var skeleton = ""
        var skeletonMap: [String.Index] = []
        skeleton.reserveCapacity(normalizedSource.count)
        skeletonMap.reserveCapacity(normalizedSource.count)
        var k = 0
        for ch in normalizedSource {
            if ch != "ا" {
                skeleton.append(ch)
                skeletonMap.append(indexMap[k])
            }
            k += 1
        }

        var termSkeleton = ""
        for ch in normalizedTerm where ch != "ا" { termSkeleton.append(ch) }
        guard termSkeleton.count >= 2, !skeleton.isEmpty else { return [] }

        func mapRange(_ r: Range<String.Index>) -> Range<String.Index>? {
            let lo = skeleton.distance(from: skeleton.startIndex, to: r.lowerBound)
            let hi = skeleton.distance(from: skeleton.startIndex, to: r.upperBound)
            guard lo >= 0, hi > lo, hi - 1 < skeletonMap.count else { return nil }
            var start = skeletonMap[lo]
            var end = source.index(after: skeletonMap[hi - 1])
            // Pull a directly-preceding alef (e.g. the ا of الـ) into the highlight so it reads naturally.
            if start > source.startIndex {
                let prev = source.index(before: start)
                if Self.normalizeForSearchText(String(source[prev]), trimWhitespace: false) == "ا" { start = prev }
            }
            // Trailing counterpart of that pull, and for the same reason. This skeleton dropped every alef,
            // and the fold drops hamza and the marks outright - so a match ending on a letter stops dead
            // there and leaves the rest of the SAME WORD in the base color: searching نساء lit "يَٰنِسَ"
            // and left "آءَ" dark, which reads as "the hamza isn't highlighted". Absorb that tail.
            //
            // The whitespace guard is load-bearing and must stay FIRST: a space folds to the empty string
            // (the fold trims whitespace), so an `isEmpty` test alone swallows the space AND the next
            // word's opening alef - "يَٰنِسَآءَ ٱ".
            while end < source.endIndex {
                let next = source.index(after: end)
                let cluster = source[end..<next]
                guard cluster.first?.isWhitespace != true else { break }
                let folded = Self.normalizeForSearchText(String(cluster), trimWhitespace: false)
                guard folded.isEmpty || folded == "ا" else { break }
                end = next
            }
            return start..<end
        }

        // Full alef-insensitive substring matches.
        var ranges: [Range<String.Index>] = []
        var searchStart = skeleton.startIndex
        while searchStart < skeleton.endIndex,
              let m = skeleton.range(of: termSkeleton, range: searchStart..<skeleton.endIndex) {
            if let mapped = mapRange(m) { ranges.append(mapped) }
            searchStart = m.upperBound
        }
        if !ranges.isEmpty { return ranges }

        // Longest-prefix partial: highlight the longest leading chunk of the term we can find. This is a
        // fuzzy guess (it colors a fragment even when the full term isn't present), so it's reserved for
        // fields that are supposed to contain the match - otherwise a two-letter overlap on an unrelated
        // sibling field would light up.
        guard guaranteeMatch else { return [] }
        var prefixLen = termSkeleton.count - 1
        while prefixLen >= 2 {
            let prefix = String(termSkeleton.prefix(prefixLen))
            // A prefix ending on the space between two query words says nothing more than the word
            // before it, and the fold maps that space onto the NEXT word's first letter: "patience "
            // of "patience hardship" came back as "patience a" and painted "patience and".
            if prefix.last?.isWhitespace == true {
                prefixLen -= 1
                continue
            }
            if let m = skeleton.range(of: prefix), let mapped = mapRange(m) {
                return [mapped]
            }
            prefixLen -= 1
        }
        return []
    }

    /// Guarantees at least one highlight: scans the original words (each normalized on its own, so there's
    /// no fragile whole-string alignment), scores them against the query, and returns every word that
    /// contains the query - or, if none do, the single closest word. This is the "something is always
    /// highlighted, the closest match" behavior.
    nonisolated private static func closestMatchRanges(in source: String, normalizedTerm: String) -> [Range<String.Index>] {
        // Match against the most specific (longest) query word.
        guard let primaryQuery = normalizedTerm
            .split(separator: " ")
            .map(String.init)
            .filter({ !$0.isEmpty })
            .max(by: { $0.count < $1.count })
        else { return [] }

        var scored: [(range: Range<String.Index>, score: Int)] = []
        var cursor = source.startIndex
        while cursor < source.endIndex {
            while cursor < source.endIndex, source[cursor].isWhitespace { cursor = source.index(after: cursor) }
            guard cursor < source.endIndex else { break }
            let start = cursor
            while cursor < source.endIndex, !source[cursor].isWhitespace { cursor = source.index(after: cursor) }
            let tokenRange = start..<cursor

            let normToken = Self.normalizeForSearchText(String(source[tokenRange]), trimWhitespace: true)
            guard !normToken.isEmpty else { continue }
            let score = wordMatchScore(word: normToken, query: primaryQuery)
            if score > 0 { scored.append((tokenRange, score)) }
        }

        guard let best = scored.max(by: { $0.score < $1.score }) else {
            // Absolute last resort. The row only passes `term` when its field matched the query, so we should
            // always show *something* - even a 1% match. If no word scored at all (a normalization mismatch
            // between the verse-search index and this highlighter), highlight the longest word so the user
            // never sees a "matched but nothing colored" row.
            return longestWordRange(in: source).map { [$0] } ?? []
        }
        // Words that actually contain the query (or equal it) are all highlighted; otherwise fall back to
        // the single closest word so there's always exactly something.
        let strong = scored.filter { $0.score >= 70 }.map(\.range)
        return strong.isEmpty ? [best.range] : strong
    }

    /// The range of the longest whitespace-delimited word in `source` (the guaranteed-something fallback).
    nonisolated private static func longestWordRange(in source: String) -> Range<String.Index>? {
        var best: Range<String.Index>? = nil
        var bestLen = 0
        var cursor = source.startIndex
        while cursor < source.endIndex {
            while cursor < source.endIndex, source[cursor].isWhitespace { cursor = source.index(after: cursor) }
            guard cursor < source.endIndex else { break }
            let start = cursor
            while cursor < source.endIndex, !source[cursor].isWhitespace { cursor = source.index(after: cursor) }
            let len = source.distance(from: start, to: cursor)
            if len > bestLen { bestLen = len; best = start..<cursor }
        }
        return best
    }

    nonisolated private static func wordMatchScore(word: String, query: String) -> Int {
        if word == query { return 100 }
        if word.contains(query) { return 70 }
        if query.contains(word) { return 60 }
        let lcp = commonPrefixLength(word, query)
        return lcp >= 2 ? lcp : 0
    }

    nonisolated private static func commonPrefixLength(_ a: String, _ b: String) -> Int {
        var count = 0
        var i = a.startIndex
        var j = b.startIndex
        while i < a.endIndex, j < b.endIndex, a[i] == b[j] {
            count += 1
            i = a.index(after: i)
            j = b.index(after: j)
        }
        return count
    }

    nonisolated private static func normalizedTokenRanges(in text: String) -> [Range<String.Index>] {
        var ranges: [Range<String.Index>] = []
        var cursor = text.startIndex

        while cursor < text.endIndex {
            while cursor < text.endIndex, text[cursor].isWhitespace {
                cursor = text.index(after: cursor)
            }
            guard cursor < text.endIndex else { break }

            let start = cursor
            while cursor < text.endIndex, !text[cursor].isWhitespace {
                cursor = text.index(after: cursor)
            }
            ranges.append(start..<cursor)
        }

        return ranges
    }

    private func highlightAllahIfNeeded(source: String, baseAttributed: AttributedString) -> AttributedString {
        guard highlightAllahNames else { return baseAttributed }

        var attributed = baseAttributed

        if !source.containsArabicLetters {
            highlightEnglishAllah(source: source, attributed: &attributed)
            return attributed
        }

        highlightArabicAllah(source: source, attributed: &attributed)
        // English with a phrase of Arabic in it ("(O Muhammad صلى الله عليه وسلم): He is Allah"), as the
        // Hilali & Khan translation writes it. An ayah or a line of Arabic has no name in Latin letters.
        if !source.readsRightToLeft { highlightEnglishAllah(source: source, attributed: &attributed) }

        return attributed
    }

    private func highlightEnglishAllah(source: String, attributed: inout AttributedString) {
        for name in Self.latinAllahRanges(in: source) {
            if let start = AttributedString.Index(name.lowerBound, within: attributed),
               let end = AttributedString.Index(name.upperBound, within: attributed) {
                attributed[start..<end].foregroundColor = .red
            }
        }
    }

    /// Every "Allah" in Latin letters that is the name: a translation's, a narrator's Abdallah, the
    /// transliteration's Allāhu and Allāhumma. The one scanner for them all, as `arabicAllahRanges` is for the
    /// Arabic. The letters alone are not enough: "fa-azallahumā" (2:36, "made them both slip") and "aḍallahu"
    /// ("led him astray") were painted red in the middle of the word (2026-12-25).
    nonisolated static func latinAllahRanges(in source: String) -> [Range<String.Index>] {
        var found: [Range<String.Index>] = []
        var searchStart = source.startIndex
        while searchStart < source.endIndex,
              let match = source.range(of: "Allah", options: [.caseInsensitive, .diacriticInsensitive],
                                       range: searchStart..<source.endIndex) {
            if nameStartsTheWord(atLatinAlif: match.lowerBound, in: source) { found.append(match) }
            searchStart = match.upperBound
        }
        return found
    }

    /// At the start of its word, or with a capital of its own (RasulAllah), or behind what is written onto the
    /// name: the servant of (Abdallah), and an oath's wa and ta (wallahi, tallahi).
    nonisolated private static func nameStartsTheWord(atLatinAlif alif: String.Index, in source: String) -> Bool {
        var start = alif
        while start > source.startIndex, source[source.index(before: start)].isLetter { start = source.index(before: start) }
        guard start < alif, !source[alif].isUppercase else { return true }
        let before = source[start..<alif].folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .filter { $0.isASCII }
        if before == "w" || before == "t" {
            // An oath ends as the name does; "wallāhum" (2:142) is "turned them".
            var end = source.index(alif, offsetBy: 5, limitedBy: source.endIndex) ?? source.endIndex
            let ending = end
            while end < source.endIndex, source[end].isLetter { end = source.index(after: end) }
            return source[ending..<end].folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) != "um"
        }
        return before.isEmpty || before == "abd"
    }

    private func highlightArabicAllah(source: String, attributed: inout AttributedString) {
        for range in Self.arabicAllahRanges(in: source) {
            let name = attributed.scalarRange(range, of: source)
            #if os(iOS)
            // Over tajweed, a letter of the name a rule colored (the heavy laam of اللَّه after a fatha
            // or damma) keeps its rule color; only the plain letters turn red. The painters color
            // through NSAttributedString, so their colors are in the UIKit scope (see `renderDigest`).
            if preStyledSource != nil {
                let plainRuns = attributed[name].runs
                    .filter { !AllahNameInk.isRuleColor($0.uiKit.foregroundColor) }
                    .map(\.range)
                for run in plainRuns { attributed[run].foregroundColor = .red }
                continue
            }
            #endif
            attributed[name].foregroundColor = .red
        }
    }

    /// Every occurrence of the name الله in `source`, cached. Static and shared because the word-by-word
    /// reader paints the same red name onto an `NSAttributedString` it builds itself (see
    /// `WordByWordText`) - it renders through a text view rather than a `Text`, so it cannot go through
    /// `HighlightedSnippet`, and a second copy of this scan would be a second thing to keep in sync.
    nonisolated static func arabicAllahRanges(in source: String) -> [Range<String.Index>] {
        let cacheKey = source as NSString
        // Cached as instance-free UTF-16 spans, which are the same places in any string of equal content.
        // Through the utf16 view, not `ranges(fromUTF16Spans:)`: a name under a pause sign ends inside
        // its haa's character, which that character walk cannot land on.
        if let cached = allahRangeCache.object(forKey: cacheKey) {
            let units = source.utf16
            return cached.spans.map { low, high in
                let start = units.index(units.startIndex, offsetBy: low)
                return start..<units.index(start, offsetBy: high - low)
            }
        }

        var found: [Range<String.Index>] = []
        for start in source.indices {
            if let range = arabicAllahRange(startingAt: start, in: source) {
                found.append(range)
            }
        }
        allahRangeCache.setObject(
            RangeEntry(found.map { utf16Span(of: $0, in: source) }),
            forKey: cacheKey
        )
        return found
    }

    nonisolated private static func arabicAllahRange(startingAt start: String.Index, in source: String) -> Range<String.Index>? {
        if source[start].allahBase?.isAllahAlif == true,
           let afterAlif = nextNonMarkIndex(after: start, in: source),
           source[afterAlif].allahBase == "ل",
           let secondLam = nextNonMarkIndex(after: afterAlif, in: source),
           source[secondLam].allahBase == "ل",
           let heh = nextNonMarkIndex(after: secondLam, in: source),
           source[heh].allahBase == "ه",
           nameEndsTheWord(atHeh: heh, in: source) {
            return start..<rangeUpperBound(afterBaseAt: heh, in: source)
        }

        if source[start].allahBase == "ل",
           nameStartsTheWord(atFirstLam: start, in: source),
           let secondLam = nextNonMarkIndex(after: start, in: source),
           source[secondLam].allahBase == "ل",
           let heh = nextNonMarkIndex(after: secondLam, in: source),
           source[heh].allahBase == "ه",
           nameEndsTheWord(atHeh: heh, in: source) {
            return start..<rangeUpperBound(afterBaseAt: heh, in: source)
        }

        return nil
    }

    /// The name must END its word - `ٱللَّهِ`, `لِلَّهِ` - with the one exception of the vocative `ٱللَّهُمَّ` (Allahumma).
    /// Without this every word whose letters happen to run ل + ل + ه was painted red: `لَلۡهُدَىٰ` (92:12,
    /// "the guidance" - Abu's report), `ٱللَّهۡوِ` (62:11, the amusement) and `ٱللَّهَبِ` (77:31, the flame).
    /// A digit, a punctuation mark, an ayah medallion or a tatweel all count as the end of the word.
    nonisolated private static func nameEndsTheWord(atHeh heh: String.Index, in source: String) -> Bool {
        guard let next = nextNonMarkIndex(after: heh, in: source) else { return true }
        guard let letter = source[next].arabicWordLetter else { return true }
        guard letter == "م" else { return false }
        guard let afterMeem = nextNonMarkIndex(after: next, in: source) else { return true }
        return source[afterMeem].arabicWordLetter == nil
    }

    /// Alif-less `لله` is the name only where `لِ` is the word's own opening - `لِلَّهِ`, or that behind the
    /// conjunctions و and ف (`وَلِلَّهِ`, `فَلِلَّهِ`). Every other preceding letter makes it an ordinary
    /// doubled-lam word that the shadda-less spelling only looks like: `يُضۡلِلۡهُ`, `ظَلَّلَهُ`,
    /// `خِلَٰلَهَا`. (Every preposition other than لِ keeps the alif - `بِٱللَّهِ` - so it lands in the alif branch.)
    nonisolated private static func nameStartsTheWord(atFirstLam lam: String.Index, in source: String) -> Bool {
        guard let previous = previousNonMarkIndex(before: lam, in: source) else { return true }
        guard let letter = source[previous].arabicWordLetter else { return true }
        return letter == "و" || letter == "ف"
    }

    nonisolated private static func nextNonMarkIndex(after index: String.Index, in source: String) -> String.Index? {
        var cursor = source.index(after: index)
        while cursor < source.endIndex {
            // Stop at a word boundary: the letters of "Allah" (ل + ل + ه) must all be in the same word.
            // Skipping whitespace here wrongly matched sequences like سَوَّلَ لَهُمۡ (لـ + لـه across a space).
            if source[cursor].isWhitespace {
                return nil
            }
            if !source[cursor].isArabicMark {
                return cursor
            }
            cursor = source.index(after: cursor)
        }
        return nil
    }

    nonisolated private static func previousNonMarkIndex(before index: String.Index, in source: String) -> String.Index? {
        var cursor = index
        while cursor > source.startIndex {
            cursor = source.index(before: cursor)
            // Same word boundary the forward walk keeps: what sits behind a space is a different word.
            if source[cursor].isWhitespace {
                return nil
            }
            if !source[cursor].isArabicMark {
                return cursor
            }
        }
        return nil
    }

    nonisolated private static func rangeUpperBound(afterBaseAt index: String.Index, in source: String) -> String.Index {
        guard var scalarCursor = index.samePosition(in: source.unicodeScalars) else {
            return source.index(after: index)
        }

        var foundBase = false
        while scalarCursor < source.unicodeScalars.endIndex {
            let scalar = source.unicodeScalars[scalarCursor]
            if !foundBase {
                foundBase = scalar.value == 0x0647
                scalarCursor = source.unicodeScalars.index(after: scalarCursor)
                continue
            }
            guard scalar.isArabicAllahHighlightMarkScalar else { break }
            scalarCursor = source.unicodeScalars.index(after: scalarCursor)
        }

        // Kept as the scalar's own place, even where that is inside the haa's character: a pause sign
        // (ٱللَّهِۚ) is one character with the letter under it, so rounding up to the character's end
        // painted the sign red with the name (Abu, 2026-12-21).
        return scalarCursor
    }

    /// Builds the folded source and its index map TOGETHER, in one pass, with the same whitespace collapsing
    /// the query's fold applies.
    ///
    /// They used to be built by two different code paths: the folded string by folding the whole source at
    /// once (which collapses whitespace runs and drops leading/trailing whitespace), and the map by folding
    /// one character at a time (which counts every whitespace character). Any source with a doubled space, a
    /// leading space, or beginner-mode letter spacing made the two lengths disagree - and the mapper treats a
    /// length mismatch as corruption and refuses to map, so EVERY highlight on that row silently vanished.
    /// That was the "Arabic highlighting just doesn't work sometimes" bug. Built together, the lengths agree
    /// by construction.
    nonisolated static func normalizedSourceAndMap(
        for source: String,
        fold: (String) -> String = { normalizeForSearchText($0, trimWhitespace: false) }
    ) -> (normalized: String, mapUTF16: [Int]) {
        // A yaa typed without its dots is a yaa here as in the searches; no position moves.
        let source = ArabicWriting.dottingYaas(source)
        var normalized = ""
        var map: [Int] = []
        map.reserveCapacity(source.count)
        var pendingSpace = false
        var utf16Pos = 0

        for idx in source.indices {
            let next = source.index(after: idx)
            let piece = fold(String(source[idx..<next]))
            for ch in piece {
                if ch.isWhitespace {
                    // Collapse runs, and drop leading whitespace outright - exactly what the query's fold does.
                    pendingSpace = !normalized.isEmpty
                } else {
                    if pendingSpace {
                        normalized.append(" ")
                        map.append(utf16Pos)
                        pendingSpace = false
                    }
                    normalized.append(ch)
                    map.append(utf16Pos)
                }
            }
            utf16Pos += source.utf16.distance(from: idx, to: next)
        }
        // Trailing whitespace was never emitted, matching the query's trim.
        return (normalized, map)
    }

    nonisolated private static func originalRange(
        in source: String,
        normalizedSource: String,
        matchRange: Range<String.Index>,
        indexMap: [String.Index]
    ) -> Range<String.Index>? {
        guard indexMap.count == normalizedSource.count else { return nil }

        let lowerOffset = normalizedSource.distance(from: normalizedSource.startIndex, to: matchRange.lowerBound)
        let upperOffset = normalizedSource.distance(from: normalizedSource.startIndex, to: matchRange.upperBound)

        guard lowerOffset >= 0,
              upperOffset > lowerOffset,
              lowerOffset < indexMap.count,
              upperOffset - 1 < indexMap.count else {
            return nil
        }

        let start = indexMap[lowerOffset]
        let lastMatched = indexMap[upperOffset - 1]
        return start..<endTakingMarks(source.index(after: lastMatched), in: source)
    }

    /// `end` moved past the marks written there as clusters of their own.
    nonisolated private static func endTakingMarks(_ from: String.Index, in source: String) -> String.Index {
        var end = from
        // A cluster that folds to nothing (a standalone tashkeel or Quranic sign written as its own grapheme)
        // belongs to the word it follows. Left outside the range, the word tints in the accent while its final
        // mark stays in the base color (the "highlight stops one mark short" artifact on Arabic). Absorb them,
        // and only marks and modifier letters: punctuation folds to nothing too, and "aishah" lit the colon of
        // "ʿĀʾishah:".
        while end < source.endIndex {
            let next = source.index(after: end)
            let cluster = source[end..<next]
            guard cluster.first?.isWhitespace != true,
                  cluster.unicodeScalars.allSatisfy(\.isStandaloneMark),
                  Self.normalizeForSearchText(String(cluster), trimWhitespace: false).isEmpty else { break }
            end = next
        }
        return end
    }

}

private extension Unicode.Scalar {
    /// A mark that can stand as its own grapheme after a word: an Arabic sign, any combining mark, or a
    /// modifier letter (the ʿ and ʾ of a transliteration, "Rabīʿ").
    var isStandaloneMark: Bool {
        if isArabicMarkScalar { return true }
        switch properties.generalCategory {
        case .nonspacingMark, .spacingMark, .enclosingMark, .modifierLetter: return true
        default: return false
        }
    }
}

private extension Character {
    var allahBase: Character? {
        for scalar in unicodeScalars where !scalar.isArabicMarkScalar {
            switch scalar.value {
            // Every alif spelling, hamza-carrying ones included: the hadith books write the questioning
            // `آلله` and `ألله`, which have to reach the alif branch or the alif-less rule below rejects them.
            case 0x0622, 0x0623, 0x0625, 0x0627, 0x0671...0x0673, 0x0675:
                return "ا"
            case 0x0644:
                return "ل"
            case 0x0647:
                return "ه"
            default:
                continue
            }
        }

        return nil
    }

    var isAllahAlif: Bool {
        self == "ا"
    }

    /// The Arabic letter this cluster is built on, marks ignored - nil when the cluster is not a letter
    /// at all (a space, a digit, punctuation, an ayah medallion, a tatweel), which is what makes a word
    /// end for the name scan.
    var arabicWordLetter: Character? {
        for scalar in unicodeScalars where !scalar.isArabicMarkScalar {
            switch scalar.value {
            case 0x0621...0x063F, 0x0641...0x064A, 0x066E, 0x066F, 0x0671...0x06D3,
                 0x06EE, 0x06EF, 0x06FA...0x06FF, 0x0750...0x077F:
                return Character(scalar)
            default:
                continue
            }
        }

        return nil
    }

    var isArabicMark: Bool {
        unicodeScalars.allSatisfy(\.isArabicMarkScalar)
    }

    var isArabicAllahHighlightMark: Bool {
        unicodeScalars.allSatisfy(\.isArabicAllahHighlightMarkScalar)
    }
}

private extension UnicodeScalar {
    var isArabicMarkScalar: Bool {
        switch value {
        case 0x0610...0x061A,
             0x064B...0x065F,
             0x0670,
             0x06D6...0x06ED,
             0x08F0...0x08F2:
            return true
        default:
            return false
        }
    }

    var isArabicAllahHighlightMarkScalar: Bool {
        switch value {
        case 0x0610...0x061A,
             0x064B...0x065F,
             0x0670:
            return true
        default:
            return false
        }
    }
}

extension AttributedString {
    /// Where `range` of `text`, the string this one was made from, falls here. Through the scalars when a
    /// bound is inside a character (a name of Allah that ends under a pause sign), where
    /// `AttributedString.Index(_:within:)` has no answer.
    func scalarRange(_ range: Range<String.Index>, of text: String) -> Range<AttributedString.Index> {
        if let low = AttributedString.Index(range.lowerBound, within: self),
           let high = AttributedString.Index(range.upperBound, within: self) {
            return low..<high
        }
        let all = text.unicodeScalars
        let low = unicodeScalars.index(startIndex, offsetBy: all.distance(from: all.startIndex, to: range.lowerBound))
        return low..<unicodeScalars.index(low, offsetBy: all.distance(from: range.lowerBound, to: range.upperBound))
    }
}

#if os(iOS)
/// "Highlight Allah" over tajweed colors (Abu, 2026-10-14: "if highlight Allah and a tajweed color
/// appears in Allah's name then put the tajweed color on it"). The tajweed and riwayah painters lay
/// `UIColor.label` under the whole ayah and a rule's color over the letters it covers, so any other
/// color on a letter of the name is a rule's, and the red goes on the remaining letters only.
enum AllahNameInk {
    /// Resolved under a FIXED trait: only "same color as label or not" matters, and the share
    /// renderers call this off the main thread, where `UITraitCollection.current` is unspecified.
    private static let traits = UITraitCollection(userInterfaceStyle: .light)

    /// Whether `color` is a rule's paint rather than the plain text color (`plain`, label by default).
    static func isRuleColor(_ color: UIColor?, plain: UIColor = .label) -> Bool {
        guard let color else { return false }
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        guard color.resolvedColor(with: traits).getRed(&r1, green: &g1, blue: &b1, alpha: &a1),
              plain.resolvedColor(with: traits).getRed(&r2, green: &g2, blue: &b2, alpha: &a2) else {
            return false
        }
        return abs(r1 - r2) >= 0.01 || abs(g1 - g2) >= 0.01 || abs(b1 - b2) >= 0.01 || abs(a1 - a2) >= 0.01
    }

    /// Paints `color` over `range` of `attributed`, leaving every code unit a rule already colored.
    static func paint(_ attributed: NSMutableAttributedString, range: NSRange, color: UIColor,
                      plain: UIColor = .label) {
        guard range.location >= 0, range.location + range.length <= attributed.length else { return }
        var plainRuns: [NSRange] = []
        attributed.enumerateAttribute(.foregroundColor, in: range) { value, run, _ in
            if !isRuleColor(value as? UIColor, plain: plain) { plainRuns.append(run) }
        }
        for run in plainRuns { attributed.addAttribute(.foregroundColor, value: color, range: run) }
    }
}
#endif

extension Text {
    /// Text on the Islam tab (a dua, a dhikr, a name's description, an article's quote) with the name
    /// of Allah in red when the reader has Islam Settings' "Highlight Allah" on: the Arabic name by
    /// `HighlightedSnippet`'s own scan, so a word counts as the name here exactly when it does in the
    /// Quran and hadith readers, and the English word "Allah" the way those readers paint it. Every
    /// other run keeps whatever color the call site gives the `Text`.
    static func islamText(_ source: String, highlightAllah: Bool) -> Text {
        if let attributed = islamHighlighted(source, highlightAllah: highlightAllah) { return Text(attributed) }
        return Text(source)
    }

    /// The string `islamText` draws, as the attributed form: the name of Allah painted, or nil when the
    /// setting is off or the text names Allah nowhere (draw the plain string). The selectable article
    /// paragraphs (`ArticleParagraph`, ArticleDesign.swift) hand this to a text view, so a passage reads
    /// the same whether it is a `Text` or a drag-selectable block.
    static func islamHighlighted(_ source: String, highlightAllah: Bool) -> AttributedString? {
        guard highlightAllah else { return nil }
        // Cached per source (Phase 10.8): every verbatim article paragraph, dua line and name tile runs
        // this on each body pass, with a diacritic-insensitive `range(of:)` scan over the whole string.
        let key = source as NSString
        if let hit = IslamTextCache.cache.object(forKey: key) { return hit.value }
        let attributed = islamAttributed(source)
        IslamTextCache.cache.setObject(IslamTextCache.Box(attributed), forKey: key)
        return attributed
    }

    /// The highlighted form, or nil when the text names Allah nowhere.
    private static func islamAttributed(_ source: String) -> AttributedString? {
        let ranges = HighlightedSnippet.arabicAllahRanges(in: source) + HighlightedSnippet.latinAllahRanges(in: source)
        guard !ranges.isEmpty else { return nil }
        var attributed = AttributedString(source)
        for range in ranges {
            attributed[attributed.scalarRange(range, of: source)].foregroundColor = .red
        }
        return attributed
    }

    /// `islamText` for a line of Arabic, with its vowel marks or without them as the reader has it (`IslamTashkeel`).
    static func islamArabic(_ source: String, highlightAllah: Bool) -> Text {
        islamText(source.shownTashkeel, highlightAllah: highlightAllah)
    }
}

/// Tashkeel off for the Arabic that is neither Quran nor hadith (`hideIslamTashkeel`; Settings > Tashkeel and
/// Marks, 2026-12-24): the duas, the dhikr, the Names, the quotes and headings of the articles, the months. The
/// ayahs have `cleanArabicText` and the narrations `HadithTashkeel`.
///
/// The lessons never ask: Arabic letters, grammar, Tajweed and the readings keep every mark, because there the
/// marks are what is being taught. An article page that teaches them says so with `keepsTashkeel()`.
///
/// The same door sets the punctuation right and gives the words the mushaf's sukoon and madd (`ArabicWriting`).
enum IslamTashkeel {
    static var hidden: Bool { Settings.shared.hideIslamTashkeel }

    /// English prose with Arabic words in it: the words lose their marks, and a single letter keeps them, since a
    /// letter with its mark in a sentence is the mark being shown ("بَ").
    static func bareProse(_ text: String) -> String {
        guard text.containsArabicLetters else { return text }
        var out = String.UnicodeScalarView(), word = String.UnicodeScalarView()
        var letters = 0
        func close() {
            guard !word.isEmpty else { return }
            out.append(contentsOf: letters > 1 ? String(word).removingArabicDiacriticsAndSigns.unicodeScalars : word)
            word = .init()
            letters = 0
        }
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x0621...0x063A, 0x0641...0x064A, 0x066E...0x066F, 0x0671...0x06D3: letters += 1; word.append(scalar)
            case 0x0640, 0x064B...0x065F, 0x0670, 0x06D6...0x06ED, 0x08D3...0x08FF: word.append(scalar)
            default: close(); out.append(scalar)
            }
        }
        close()
        return String(out)
    }
}

extension String {
    /// This Arabic as the reader has its vowel marks outside the Quran and the hadiths (`IslamTashkeel`). DISPLAY only.
    var shownTashkeel: String { shownTashkeel(searched: false) }

    /// `searched`: a search paints its term on this text, and finds a word by its letters: they stay as typed.
    func shownTashkeel(searched: Bool) -> String {
        if IslamTashkeel.hidden { return ArabicWriting.written(self, .always).removingArabicDiacriticsAndSigns }
        let writing = Settings.shared.arabicWriting
        return ArabicWriting.written(self, searched ? writing.subtracting(.madd) : writing)
    }

    /// The same for what leaves the app, copied, shared or in a notification: with its marks or without them, and
    /// otherwise as it is stored, in ordinary spelling.
    var sentTashkeel: String { IslamTashkeel.hidden ? removingArabicDiacriticsAndSigns : self }

    /// The same for an English sentence with Arabic words in it: a single letter keeps its marks (`bareProse`).
    var shownProseTashkeel: String {
        IslamTashkeel.hidden ? IslamTashkeel.bareProse(self) : ArabicWriting.written(self, Settings.shared.arabicWriting.subtracting(.signs))
    }
}

extension String {
    var containsArabicLetters: Bool {
        unicodeScalars.contains { scalar in
            switch scalar.value {
            case 0x0600...0x06FF,
                 0x0750...0x077F,
                 0x08A0...0x08FF,
                 0xFB50...0xFDFF,
                 0xFE70...0xFEFF,
                 0x1EE00...0x1EEFF:
                return true
            default:
                return false
            }
        }
    }
}

extension AttributedString {
    /// A cheap fingerprint of the characters and the foreground-colour runs, for memo keys that must
    /// change when a pre-styled (tajweed) string is recoloured (Phase 5 step 11).
    var renderDigest: Int {
        var hasher = Hasher()
        hasher.combine(String(characters))
        for run in runs {
            hasher.combine(characters.distance(from: run.range.lowerBound, to: run.range.upperBound))
            if let color = run.foregroundColor { hasher.combine("\(color)") }
            #if canImport(UIKit)
            // The tajweed painters color through NSAttributedString, so their colors live in the UIKit
            // scope and the SwiftUI read above is nil for every one of them: the digest saw run LENGTHS
            // only. Hiding a rule moves the runs, which is why that was enough until a rule could be
            // recolored in place (custom tajweed colors, 2026-09-20): same runs, new colors, same
            // digest, and the memo served the old paint. Hashed by component, not by object: the riwayah
            // palette builds a fresh dynamic UIColor per call, equal only to itself.
            if let color = run.uiKit.foregroundColor { hasher.combine(ColorComponentMemo.hash(of: color)) }
            #endif
        }
        return hasher.finalize()
    }

    #if canImport(UIKit)
    /// The component hash of one colour, by object (Phase 10.8): the tajweed painters hand the same
    /// `UIColor` objects out of their caches on every pass, and resolving each run's colour against
    /// the light appearance plus `getRed` was the cost of every row body with a pre-styled source.
    /// The colour object itself is kept beside its hash, so an identifier can never be reused by a
    /// new colour while its entry is alive; a full table starts over.
    enum ColorComponentMemo {
        private static let lock = NSLock()
        nonisolated(unsafe) private static var table: [ObjectIdentifier: (color: UIColor, hash: Int)] = [:]
        static func hash(of color: UIColor) -> Int {
            let id = ObjectIdentifier(color)
            lock.lock()
            if let entry = table[id], entry.color === color { lock.unlock(); return entry.hash }
            lock.unlock()
            var hasher = Hasher()
            AttributedString.combineComponents(of: color, into: &hasher)
            let value = hasher.finalize()
            lock.lock()
            if table.count >= 4096 { table.removeAll(keepingCapacity: true) }
            table[id] = (color, value)
            lock.unlock()
            return value
        }
    }

    fileprivate static func combineComponents(of color: UIColor, into hasher: inout Hasher) {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        #if os(watchOS)
        color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        #else
        // Resolved against one fixed appearance so a dynamic color hashes the same every time; its
        // light value is enough to tell the palette's colors apart.
        color.resolvedColor(with: lightTraits).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        #endif
        hasher.combine(Int((red * 255).rounded()))
        hasher.combine(Int((green * 255).rounded()))
        hasher.combine(Int((blue * 255).rounded()))
    }

    #if !os(watchOS)
    private static let lightTraits = UITraitCollection(userInterfaceStyle: .light)
    #endif
    #endif
}

/// `Text.islamText`'s per-source memo (Phase 10.8). A nil value remembers "nothing to highlight".
enum IslamTextCache {
    final class Box {
        let value: AttributedString?
        init(_ value: AttributedString?) { self.value = value }
    }
    static let cache: NSCache<NSString, Box> = {
        let cache = NSCache<NSString, Box>()
        cache.countLimit = 800
        return cache
    }()
}

/// `String(describing:)` of a `Font` or `Color` is reflection (a `Mirror` walk) and the snippet memo key
/// needed three per body pass per snippet. The descriptions are stable for equal values, so they are
/// looked up by the Hashable value instead (Phase 10.8); the key's bytes are unchanged.
enum DescriptionMemo {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var fonts: [Font: String] = [:]
    nonisolated(unsafe) private static var colors: [Color: String] = [:]

    static func describe(_ font: Font) -> String {
        lock.lock()
        if let hit = fonts[font] { lock.unlock(); return hit }
        lock.unlock()
        let text = "\(font)"
        lock.lock()
        if fonts.count >= 256 { fonts.removeAll(keepingCapacity: true) }
        fonts[font] = text
        lock.unlock()
        return text
    }

    static func describe(_ color: Color) -> String {
        lock.lock()
        if let hit = colors[color] { lock.unlock(); return hit }
        lock.unlock()
        let text = "\(color)"
        lock.lock()
        if colors.count >= 256 { colors.removeAll(keepingCapacity: true) }
        colors[color] = text
        lock.unlock()
        return text
    }
}
