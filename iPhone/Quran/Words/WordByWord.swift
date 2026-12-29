#if os(iOS)
import SwiftUI
import UIKit
import Compression

// Word-by-word meanings: tap any word of an ayah and see what that word means, and how it is said.
//
// Three pieces live here:
//   * `WordByWordStore`   - the bundled gloss pack and the lookup that lines it up with the text
//                           actually on screen;
//   * `WordByWordText`    - the reader's Arabic, rendered so a single word can be tapped and lit;
//   * `WordMeaningSheet`  - the card that names the tapped word.
//
// Everything is additive: with the setting off (the default) the reader renders exactly as it always
// has, and nothing in this file is even loaded.

// MARK: - Store

/// Per-word English glosses AND Latin transliteration for all 6236 ayahs, from `WordByWord.json.xz`.
///
/// The two layers are aligned by the same build-time walk against the same tokens, so index *n* names
/// the same word in both: a caller that has the glosses can ask for the transliteration with no second
/// reconciliation.
///
/// THE INVARIANT THIS RESTS ON: the pack stores one entry per whitespace-separated token of THIS APP's
/// Hafs text, in the app's own token order - the alignment against the upstream corpus (whose tokenizing
/// differs on ~200 ayahs) is done at build time by `Scripts/build_wordbyword.py` and gated by
/// `Scripts/verify_wordbyword.py`. So the reader never matches, normalizes, or guesses: it splits the
/// ayah on whitespace and indexes straight in. Tokens with no gloss of their own (the ۞ mark; the tail
/// of a word the corpus writes as two) hold "" and are simply not tappable.
///
/// Thread-safe by lock rather than actor isolation, exactly like `BetaQiraatStore`: glosses are read
/// from the main thread while rendering, and the load itself is a megabyte of JSON that must not be
/// parsed on it.
final class WordByWordStore: @unchecked Sendable {
    static let shared = WordByWordStore()
    private init() {}

    /// The two aligned layers, each surah id → ayahs in id order → one entry per token.
    struct Table {
        let english: [Int: [[String]]]
        let latin: [Int: [[String]]]
    }

    /// Which layer a lookup wants. Both are indexed identically.
    enum Layer {
        case english
        case transliteration
    }

    private let lock = NSLock()
    /// Held for the whole of the one parse. Two launch tasks ask for the pack within a few milliseconds
    /// of each other, and until 2026-12-15 both parsed it: twice the work and the memory, and once a
    /// crash inside Foundation's JSON reader with the two of them running side by side.
    private let parseLock = NSLock()
    private var table: Table?
    private var loadFailed = false

    /// Whether the pack is in the bundle at all - a cheap URL lookup, so callers can gate UI (the
    /// settings toggle) without paying for the parse.
    static let isBundled: Bool = packURL() != nil

    /// The pack file itself, for the cross-language lexicon's cache signature (its size and date
    /// stamp the lexicon that was derived from it).
    static var bundledPackURL: URL? { packURL() }

    /// Raw entries for one ayah, in the app's Hafs token order. Prefer `entries(_:surah:ayah:rawText:displayText:)`,
    /// which reconciles this with what the reader is actually showing.
    func entries(_ layer: Layer, surah: Int, ayah: Int) -> [String]? {
        guard let table = loadedTable() else { return nil }
        let source = layer == .english ? table.english : table.latin
        guard let rows = source[surah], ayah >= 1, ayah <= rows.count else { return nil }
        return rows[ayah - 1]
    }

    /// Raw English glosses for one ayah, in the app's Hafs token order.
    func glosses(surah: Int, ayah: Int) -> [String]? {
        entries(.english, surah: surah, ayah: ayah)
    }

    /// Raw per-word transliteration for one ayah, in the app's Hafs token order.
    func transliterations(surah: Int, ayah: Int) -> [String]? {
        entries(.transliteration, surah: surah, ayah: ayah)
    }

    /// Entries lined up with the tokens of `displayText`, or nil when they cannot be lined up.
    ///
    /// The reader does not always show the raw text: "Hide Tashkeel and Signs" strips U+06D6…U+06ED,
    /// which DELETES the standalone ۞ token from the 199 ayahs that carry one, so the displayed text has
    /// one token fewer than the pack has glosses. Dropping the glosses whose token vanished restores the
    /// alignment. Any other disagreement (a riwayah with different wording, beginner letter-spacing) is
    /// not reconcilable and returns nil, which switches the feature off for that ayah rather than
    /// showing a neighbouring word's meaning.
    func entries(_ layer: Layer, surah: Int, ayah: Int, rawText: String, displayText: String) -> [String]? {
        guard let raw = entries(layer, surah: surah, ayah: ayah) else { return nil }

        let displayCount = WordTokens.count(in: displayText)
        if raw.count == displayCount { return raw }

        let rawTokens = WordTokens.tokens(in: rawText)
        guard rawTokens.count == raw.count else { return nil }

        // Keep only the entries whose token still has content once the sign-stripping is applied.
        var kept: [String] = []
        kept.reserveCapacity(displayCount)
        for (token, entry) in zip(rawTokens, raw) where !token.removingArabicDiacriticsAndSigns
            .trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            kept.append(entry)
        }
        return kept.count == displayCount ? kept : nil
    }

    /// English glosses lined up with the tokens of `displayText`, or nil when they cannot be lined up.
    func glosses(surah: Int, ayah: Int, rawText: String, displayText: String) -> [String]? {
        entries(.english, surah: surah, ayah: ayah, rawText: rawText, displayText: displayText)
    }

    /// Per-word transliteration lined up with the tokens of `displayText`, or nil when they cannot be.
    func transliterations(surah: Int, ayah: Int, rawText: String, displayText: String) -> [String]? {
        entries(.transliteration, surah: surah, ayah: ayah, rawText: rawText, displayText: displayText)
    }

    /// Parses the pack off-main ahead of the first glossed row (Phase 10.5). `loadedTable()` runs on the
    /// CALLER's thread, and the first caller used to be an `AyahRow` body: ~2 MB of JSON inflated and
    /// bridged on the main thread, in the launch window for a reader opened at launch. The Quran load
    /// kicks this when a word switch is on, and the switches kick it when they turn on.
    func prewarm() {
        lock.lock()
        let needed = table == nil && !loadFailed
        lock.unlock()
        guard needed, Self.isBundled else { return }
        Task.detached(priority: .utility) { [self] in _ = self.loadedTable() }
    }

    /// Drops the parsed table (the setting was switched off). The pack reloads on next use.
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

        // One parse at a time (~2 MB of JSON), outside `lock`: a caller that arrives during it waits
        // here and takes the result, which is sooner than starting a parse of its own.
        parseLock.lock(); defer { parseLock.unlock() }
        lock.lock()
        if let table { lock.unlock(); return table }
        if loadFailed { lock.unlock(); return nil }
        lock.unlock()

        let parsed = Self.load()
        lock.lock(); defer { lock.unlock() }
        table = parsed
        loadFailed = parsed == nil
        return parsed
    }

    private static func packURL() -> URL? {
        Bundle.main.url(forResource: "WordByWord", withExtension: "json.xz", subdirectory: "Data/Quran")
            ?? Bundle.main.url(forResource: "WordByWord", withExtension: "json.xz", subdirectory: "Quran")
            ?? Bundle.main.url(forResource: "WordByWord", withExtension: "json.xz")
    }

    private static func load() -> Table? {
        guard let url = packURL(),
              let blob = try? Data(contentsOf: url),
              let json = inflate(blob),
              let root = try? JSONSerialization.jsonObject(with: json) as? [String: Any] else { return nil }

        // Version 2 carries both layers under "en"/"tr". Version 1 was the English layer alone, with
        // surah ids at the top level; it is still read so an older pack degrades to no transliteration
        // rather than to no word-by-word at all.
        if let english = root["en"] as? [String: [[String]]] {
            let latin = root["tr"] as? [String: [[String]]] ?? [:]
            let table = Table(english: keyedBySurah(english), latin: keyedBySurah(latin))
            return table.english.isEmpty ? nil : table
        }

        guard let legacy = root as? [String: [[String]]] else { return nil }
        let english = keyedBySurah(legacy)
        return english.isEmpty ? nil : Table(english: english, latin: [:])
    }

    private static func keyedBySurah(_ raw: [String: [[String]]]) -> [Int: [[String]]] {
        var out: [Int: [[String]]] = [:]
        out.reserveCapacity(raw.count)
        for (surahKey, rows) in raw {
            guard let sid = Int(surahKey) else { continue }
            out[sid] = rows
        }
        return out
    }

    /// The payload is an xz stream (what `Scripts/build_wordbyword.py` writes); `COMPRESSION_LZMA` reads that container directly.
    private static func inflate(_ data: Data) -> Data? {
        SolidPack.xzDecompress(data)
    }
}

// MARK: - Tokenizing

/// The one definition of "a word" in an ayah: a run of non-whitespace. It has to match, exactly, the
/// tokenizing `Scripts/build_wordbyword.py` does - the gloss at index *n* belongs to the *n*th token and
/// nothing reconciles them at runtime.
enum WordTokens {
    /// UTF-16 ranges of each token, for indexing into an `NSAttributedString`.
    static func ranges(in text: String) -> [NSRange] {
        let ns = text as NSString
        var ranges: [NSRange] = []
        var index = 0
        while index < ns.length {
            // Skip whitespace.
            while index < ns.length, isWhitespace(ns.character(at: index)) { index += 1 }
            guard index < ns.length else { break }
            let start = index
            while index < ns.length, !isWhitespace(ns.character(at: index)) { index += 1 }
            ranges.append(NSRange(location: start, length: index - start))
        }
        return ranges
    }

    /// Cut from `ranges(in:)`, so a token index means the same thing on both sides. They were a
    /// `split` on `Character.isWhitespace`, which reads a grapheme's FIRST scalar: a space carrying
    /// a combining mark (" ۚ" in ad-Duri's and as-Susi's 4:44) was one whitespace Character there and
    /// a token of its own here, and every tap after it opened the next word's card (2026-10-04).
    static func tokens(in text: String) -> [String] {
        let ns = text as NSString
        return ranges(in: text).map { ns.substring(with: $0) }
    }

    static func count(in text: String) -> Int {
        ranges(in: text).count
    }

    /// The word holding the token at `token` of a letter-spaced text (`String.beginnerSpaced`), whose plain tokens
    /// are its letters.
    static func wordIndex(ofSpacedToken token: Int, in spaced: String) -> Int? {
        let letters = ranges(in: spaced)
        guard letters.indices.contains(token) else { return nil }
        let at = letters[token].location
        return ranges(in: spaced, beginnerSpaced: true).firstIndex { NSLocationInRange(at, $0) }
    }

    /// The WORDS of a text, where `beginnerSpaced` says it is Beginner Mode's letter-spaced copy
    /// (`String.beginnerSpaced`): there one space parts two letters of a word, and a word gap comes out
    /// as a run of three (the gap itself with a letter gap either side), so a word is the letters held
    /// together by single spaces. A word index then means what it means in the unspaced text, which is
    /// what lets Word by Word, a tapped word and the recited word work under Beginner Mode (Abu,
    /// 2026-12-13: "Word by word and beginner mode are mutually exclusive"). Plain `ranges(in:)`
    /// otherwise.
    static func ranges(in text: String, beginnerSpaced: Bool) -> [NSRange] {
        guard beginnerSpaced else { return ranges(in: text) }
        let ns = text as NSString
        var ranges: [NSRange] = []
        var index = 0
        while index < ns.length {
            while index < ns.length, isWhitespace(ns.character(at: index)) { index += 1 }
            guard index < ns.length else { break }
            let start = index
            var end = index
            while index < ns.length {
                if !isWhitespace(ns.character(at: index)) {
                    index += 1
                    end = index
                    continue
                }
                // One space with a letter after it is inside the word; a longer run ends it.
                let next = index + 1
                if next < ns.length, !isWhitespace(ns.character(at: next)) {
                    index = next
                } else {
                    break
                }
            }
            ranges.append(NSRange(location: start, length: end - start))
        }
        return ranges
    }

    /// `tokens(in:)` cut from `ranges(in:beginnerSpaced:)`.
    static func tokens(in text: String, beginnerSpaced: Bool) -> [String] {
        let ns = text as NSString
        return ranges(in: text, beginnerSpaced: beginnerSpaced).map { ns.substring(with: $0) }
    }

    /// Which token contains `utf16Offset`, or nil when the offset is in whitespace / past the tokens.
    static func index(of utf16Offset: Int, in ranges: [NSRange]) -> Int? {
        ranges.firstIndex { NSLocationInRange(utf16Offset, $0) }
    }

    /// One word of a PAINTED copy of the ayah, found by its place among the painted text's own
    /// tokens. Never by the raw text's offsets: the painter writes the reader's hamzat al-wasl
    /// notation, and under Dot each ٱ is three characters where the raw text has one, so a raw range
    /// sat two characters early for every wasl before the word. The word card's big word came out as
    /// the tail of the word before it (58:5's مُّهِينٌ read "ذَابٌ مّ", Abu, 2026-11-16). A notation
    /// never adds or removes a word, so the index holds; nil when the painted text counts its words
    /// differently from `count` (the caller then shows the plain word).
    static func styledToken(_ index: Int, in styled: AttributedString, expecting count: Int) -> AttributedString? {
        let ns = NSAttributedString(styled)
        let ranges = ranges(in: ns.string)
        guard ranges.count == count, ranges.indices.contains(index) else { return nil }
        return AttributedString(ns.attributedSubstring(from: ranges[index]))
    }

    private static func isWhitespace(_ unit: unichar) -> Bool {
        // The separators that actually occur between Quranic words: space, tab, newline, NBSP, and the
        // narrow/thin spaces some sources use.
        unit == 0x20 || unit == 0x09 || unit == 0x0A || unit == 0x0D
            || unit == 0xA0 || unit == 0x2009 || unit == 0x200A || unit == 0x202F
    }
}

// MARK: - A word's printed signs

/// The printed signs a word of the Quran carries, for the word card (Abu, 2026-12-06: "if there's a
/// stop sign then explain what the stop sign is or any other sign"): the Legend's catalogue
/// (`StopSignInfo.all`), so the card says what the Signs page says.
enum WordSigns {
    private static let hizb: UInt32 = 0x06DE
    private static let smallSeen: UInt32 = 0x06DC

    /// The signs on token `index`: a stop or pause mark on its last letter (ۖ ۗ ۚ ۛ ۜ), a sajdah ۩; a
    /// stop mark standing alone right after it, as some riwayah texts set one (" ۚ "); and a hizb ۞
    /// standing alone right before it, which the Hafs text sets apart with a no-break space and which
    /// opens the word's quarter. Never the ayah's end ring: every last word would carry it, and the
    /// ring is drawn from the number, not printed on the word.
    ///
    /// The small seen is the short pause only where the word ends on it (عِوَجَاۜ). Over a saad inside
    /// a word (وَيَبۡصُۜطُ 2:245, بَصۜۡطَةٗ 7:69, ٱلۡمُصَۜيۡطِرُونَ 52:37) it says how the saad is read, and the
    /// card told the reader to pause in the middle of those three words until 2026-12-08.
    static func signs(tokens: [String], index: Int) -> [StopSignInfo] {
        guard tokens.indices.contains(index) else { return [] }
        var scalars = Set(tokens[index].unicodeScalars.map(\.value))
        if !endsOnSmallSeen(tokens[index]) { scalars.remove(smallSeen) }
        if tokens.indices.contains(index - 1), isMarkOnly(tokens[index - 1]),
           tokens[index - 1].unicodeScalars.contains(where: { $0.value == hizb }) {
            scalars.insert(hizb)
        }
        if tokens.indices.contains(index + 1), isMarkOnly(tokens[index + 1]) {
            scalars.formUnion(tokens[index + 1].unicodeScalars.map(\.value).filter { $0 != hizb })
        }
        return StopSignInfo.all.filter { $0.key != "ayahEnd" && !$0.marks.isDisjoint(with: scalars) }
    }

    /// No letter follows the token's small seen: it closes the word, where it is a pause.
    private static func endsOnSmallSeen(_ token: String) -> Bool {
        let scalars = Array(token.unicodeScalars)
        guard let seen = scalars.lastIndex(where: { $0.value == smallSeen }) else { return false }
        return !scalars[(seen + 1)...].contains { (0x0621...0x064A).contains($0.value) || (0x066E...0x06D3).contains($0.value) }
    }

    /// A token with no letters: a sign set apart from the words.
    private static func isMarkOnly(_ token: String) -> Bool {
        token.removingArabicDiacriticsAndSigns.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

// MARK: - Cross-language search highlight

/// Maps a search hit in one language to the aligned word(s) in the other, through the gloss pack:
/// an ARABIC query's matched tokens name their English glosses, whose content words are then lit in
/// the translation lines; an ENGLISH query lights the Arabic tokens whose gloss carries the query.
/// Alignment holds only where the pack's contract holds (Hafs display, no beginner spacing) - the
/// callers gate on that, and `glosses(surah:ayah:rawText:displayText:)` returns nil otherwise anyway.
///
/// Everything here is approximate ON PURPOSE: glosses are a literal word-for-word rendering, not an
/// excerpt of the flowing translation, so the English side matches word-by-word (whole words, prefix
/// and shared-stem tolerant) rather than as phrases - a wrong-word highlight is worse than none.
enum CrossLanguageWordHighlight {
    /// Glue words a gloss carries around its content word ("(of) Allah", "the Most Gracious") and
    /// that an English query shouldn't align through - too common to identify a word pair.
    private static let stopwords: Set<String> = [
        "the", "and", "for", "with", "that", "this", "those", "these", "not", "nor",
        "who", "whom", "what", "which", "will", "shall", "was", "were", "are", "has",
        "have", "had", "his", "her", "him", "its", "their", "them", "they", "you",
        "your", "then", "than", "but", "from", "into", "unto", "upon", "when", "there",
        "indeed", "surely", "verily", "any", "all", "one"
    ]

    /// Every word that is glue at MATCH time: `stopwords` plus the possessives and auxiliaries a gloss
    /// carries beside its content word ("under Our eyes", "the Most Merciful", "you used to"). A glue
    /// word never names a word pair and is never lit on its own (two lit words still join across it,
    /// `bridgingGlueWords`). Kept apart from `stopwords` because that list is also a rule of the
    /// SHIPPED lexicon's build (`makeLexicon`): these are applied where the table is read instead,
    /// so the bundled file stays the one the build yields.
    private static let glueWords: Set<String> = stopwords.union([
        "our", "she", "may", "can", "been", "being", "would", "should", "could", "might",
        "did", "does", "ones", "most"
    ])

    /// The endings one word may carry past another and still be the same word ("used" for "use").
    private static let inflectionTails: Set<String> = ["s", "es", "d", "ed", "ing", "ings", "er", "ers", "ly", "est"]

    /// The words the mushaf writes with a waw where every other Arabic text writes an alif
    /// (ٱلصَّلَوٰة, ٱلزَّكَوٰة, ٱلۡحَيَوٰة ...), and the Rahman whose alif it writes small: folded modern
    /// spelling to folded mushaf spelling. The lexicon's keys are the mushaf's letters, so a hadith's
    /// الصلاة and a typed الزكاة are looked up under these too. A closed set (every waw-with-dagger-alif
    /// stem of the Hafs text, checked 2026-11-14), which is why it is a table and not a rule.
    private static let mushafSpellings: [String: String] = [
        "صلاه": "صلواه", "زكاه": "زكواه", "حياه": "حيواه", "نجاه": "نجواه", "غداه": "غدواه",
        "مشكاه": "مشكواه", "مناه": "منواه", "ربا": "ربواا", "رحمن": "رحمان",
    ]

    /// The folded forms that ARE the Name, once `lookupKeys` has peeled a و ف ب ل ك off the front.
    private static let allahForms: Set<String> = ["الله", "لله", "اللهم", "تالله"]

    /// Whether a folded Arabic word is the Name of Allah (وَٱللَّهُ, بِٱللَّهِ, لِلَّهِ, ٱللَّهُمَّ).
    private static func namesAllah(_ folded: String) -> Bool {
        lookupKeys(for: folded).contains { allahForms.contains($0) }
    }

    /// What one word's gloss names. The gloss pack repeats a phrase gloss on each of its words (يَتُوبُ
    /// and ٱللَّهُ both read "Allah accepts repentance"), so "Allah" is kept for the word that is the
    /// Name, which then names nothing else, and taken off every other word.
    private static func namedWords(_ words: [String], foldedToken: @autoclosure () -> String) -> [String] {
        let content = words.filter { !glueWords.contains($0) }
        guard content.contains("allah") else { return content }
        return namesAllah(foldedToken()) ? ["allah"] : content.filter { $0 != "allah" }
    }

    /// `normalizeForSearchText` for ONE word about to be compared or looked up, minus the invisible
    /// direction and joiner marks. The hadith texts carry right-to-left marks glued to the word before
    /// a punctuation sign (13% of Riyad as-Salihin's words, 2.7% of Bukhari's), the search fold keeps
    /// them (they are format characters, not punctuation), and a word with one never met its key.
    private static func lookupFold(_ text: String) -> String {
        let folded = HighlightedSnippet.normalizeForSearchText(ArabicWriting.dottingYaas(text), trimWhitespace: true)
        guard folded.unicodeScalars.contains(where: isFormatMark) else { return folded }
        return String(String.UnicodeScalarView(folded.unicodeScalars.filter { !isFormatMark($0) }))
    }

    private static func isFormatMark(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x200B...0x200F, 0x202A...0x202E, 0x2060, 0x2066...0x2069, 0x061C, 0xFEFF: return true
        default: return false
        }
    }

    /// Every lexicon key a folded word is looked up under: its match variants, plus the mushaf's
    /// spelling of any of them (`mushafSpellings`).
    private static func lexiconKeys(of folded: String) -> [String] {
        var keys = arabicMatchVariants(of: folded)
        for key in keys {
            if let mushaf = mushafSpellings[key], !keys.contains(mushaf) { keys.append(mushaf) }
        }
        return keys
    }

    private final class SpansEntry: NSObject {
        let spans: [NSRange]
        init(_ spans: [NSRange]) { self.spans = spans }
    }

    private final class TermsEntry: NSObject {
        let terms: [String]
        init(_ terms: [String]) { self.terms = terms }
    }

    /// NSRange spans are UTF-16 offsets - instance-free, so entries keyed by string CONTENT can serve
    /// any equal-content instance (the `HighlightedSnippet` caches' exact reasoning).
    nonisolated(unsafe) private static let spansCache: NSCache<NSString, SpansEntry> = {
        let c = NSCache<NSString, SpansEntry>()
        c.countLimit = 4_000
        return c
    }()

    nonisolated(unsafe) private static let termsCache: NSCache<NSString, TermsEntry> = {
        let c = NSCache<NSString, TermsEntry>()
        c.countLimit = 2_000
        return c
    }()

    /// What one Quran row lights beyond the base highlighter's own match, a list of UTF-16 spans per line.
    typealias QuranSpans = (arabic: [NSRange], saheeh: [NSRange], mustafa: [NSRange], transliteration: [NSRange])

    private final class QuranSpansEntry: NSObject {
        let spans: QuranSpans
        init(_ spans: QuranSpans) { self.spans = spans }
    }

    /// One row's whole answer, by content (the query, the rule and the three strings): a row asks
    /// again on every body pass, and the answer is three lanes deep.
    nonisolated(unsafe) private static let quranSpansCache: NSCache<NSString, QuranSpansEntry> = {
        let c = NSCache<NSString, QuranSpansEntry>()
        c.countLimit = 2_000
        return c
    }()

    /// What a Quran row lights for `query` beyond the base highlighter's own match: for an ARABIC
    /// query, the same-family Arabic tokens the substring match misses plus the words of each
    /// translation line that render the matched ones; for an ENGLISH query, the Arabic words under
    /// what was matched. The one entry point of the search rows (`AyahSearchRow`) and the reader's
    /// rows (`AyahRow`), which keep only their own guards (Hafs display, no beginner spacing, pack
    /// bundled), so a hit and the row it opens light the same words.
    ///
    /// Three sources, each asked only when the one before it had nothing for that line:
    ///
    /// 1. the ALIGNMENT PACK (`WordAlignmentStore`), built offline against these very translations:
    ///    the answer is a lookup, in the translation's own wording ("Acquainted" for خَبِير, where the
    ///    gloss says "All-Aware");
    /// 2. the matched words' own GLOSSES, searched for in the line (what the pack has no pair for:
    ///    the translator's bracketed insertions, a pack that does not line up with these strings);
    /// 3. the corpus LEXICON, the word family's glosses from every ayah. For an Arabic query it is
    ///    asked only about a line the pack cannot follow (a row found by meaning, with no word of
    ///    the ayah typed, or a pack that does not line up): where the pack knows the line and has
    ///    no word for the typed one, the translation paraphrased it away, and the lexicon's guess
    ///    there read right 11 times in 40. An English query still falls through to it: what is
    ///    left for it there is function words the pack never aligns ("perhaps" on لَعَلَّكُمۡ).
    ///
    /// Never the three together: read by hand on 2026-11-15 the pack's pairs that are not the
    /// gloss's own were right 98 times in 100 for Saheeh and 95 for Khattab, and adding a looser
    /// source to a line a surer one had already lit only added its mistakes.
    ///
    /// `transliteration` is the row's own transliteration LINE ("Marfoo'atim mutah-hara"), both ways
    /// (2026-11-16). A Latin query the base highlighter found there lights the Arabic word it spells,
    /// and that word's English, the way an Arabic query does ("mutah" lit "mutah" and nothing else):
    /// see `transliterationTokens`. And the Arabic words a query names, typed in Arabic or reached
    /// through a translation line, light the words of the line that spell them: see
    /// `transliterationSpans`. A row that does not show the line passes "" and pays for neither.
    static func quranSpans(query: String, surah: Int, ayah: Int, rawText: String, displayText: String,
                           saheeh: String, mustafa: String, transliteration: String = "",
                           wordRule: SearchWordRule = .anywhere) -> QuranSpans {
        let key = "q\(wordRule.rawValue)\u{0000}\(query)\u{0000}\(surah):\(ayah)\u{0000}\(displayText.hashValue)\u{0000}\(saheeh.hashValue)\u{0000}\(mustafa.hashValue)\u{0000}\(transliteration.hashValue)" as NSString
        if let cached = quranSpansCache.object(forKey: key) { return cached.spans }
        let spans = computeQuranSpans(query: query, surah: surah, ayah: ayah, rawText: rawText,
                                      displayText: displayText, saheeh: saheeh, mustafa: mustafa,
                                      transliteration: transliteration, wordRule: wordRule)
        // The lexicon answers empty until it has loaded, and a row asked in that window must ask again.
        if lexiconIsLoaded {
            quranSpansCache.setObject(QuranSpansEntry(spans), forKey: key)
        }
        return spans
    }

    /// What a Quran row lights when its words are known by their PLACE in the ayah, not by a query.
    /// Match: Root lists an ayah for its words of a root, and their spelling is no guide to them:
    /// مَنَّ ("He bestowed") is spelled like every مِن beside it, and the text with its marks hidden
    /// spells مَوَٰزِينُهُۥ another way than the text with them. `places` count the words of
    /// `rawText` (the ayah with its marks, in the order `MorphologyStore` numbers them).
    ///
    /// Nil when `displayText` cannot be lined up with those words (a riwayah worded another way):
    /// the row then paints by spelling. The translation and transliteration lines light what
    /// renders the words, by the pack and then the words' own glosses (sources 1 and 2 above, never
    /// the lexicon's guess); pass "" for a line the row does not light.
    ///
    /// `lightsSmallWords`: a word whose English is "in", "from" or "those who" lights it too
    /// (`smallWordSpans`), for a row about one tapped word. A search leaves them out.
    static func quranSpans(litWords places: [Int], surah: Int, ayah: Int, rawText: String, displayText: String,
                           beginnerSpaced: Bool = false, saheeh: String, mustafa: String,
                           transliteration: String = "", lightsSmallWords: Bool = false) -> QuranSpans? {
        let key = "w\(lightsSmallWords ? "s" : "")\(places)\u{0000}\(surah):\(ayah)\u{0000}\(displayText.hashValue)\u{0000}\(saheeh.hashValue)\u{0000}\(mustafa.hashValue)\u{0000}\(transliteration.hashValue)" as NSString
        if let cached = quranSpansCache.object(forKey: key) { return cached.spans }
        let ranges = WordTokens.ranges(in: displayText, beginnerSpaced: beginnerSpaced)
        guard let shown = displayTokens(ofRawPlaces: places, rawText: rawText, displayCount: ranges.count),
              !shown.isEmpty else { return nil }
        let tokens = Set(shown)

        var glossTerms: [String]?
        func ownTerms() -> [String] {
            if let glossTerms { return glossTerms }
            var terms: [String] = []
            if let glosses = WordByWordStore.shared.glosses(surah: surah, ayah: ayah, rawText: rawText, displayText: displayText),
               glosses.count == ranges.count {
                let ns = displayText as NSString
                var seen = Set<String>()
                for index in shown {
                    let named = namedWords(contentWords(of: glosses[index]),
                                           foldedToken: lookupFold(ns.substring(with: ranges[index])))
                    for word in named where seen.insert(word).inserted { terms.append(word) }
                }
            }
            glossTerms = terms
            return terms
        }
        func line(_ text: String, _ translation: WordAlignmentStore.Translation) -> [NSRange] {
            guard !text.isEmpty else { return [] }
            if let alignment = WordAlignmentStore.shared.arabicTokens(
                surah: surah, ayah: ayah, translation: translation, english: text,
                rawArabic: rawText, displayArabic: displayText) {
                var spans = englishSpans(rendering: tokens, alignment: alignment, in: text)
                if lightsSmallWords,
                   let glosses = WordByWordStore.shared.glosses(surah: surah, ayah: ayah, rawText: rawText, displayText: displayText),
                   glosses.count == ranges.count {
                    let known = Set(alignment.compactMap { $0 })
                    for word in shown where !known.contains(word) {
                        spans += smallWordSpans(rendering: word, glosses: glosses, alignment: alignment, in: text)
                    }
                    spans.sort { $0.location < $1.location }
                    // A marked phrase reads as one run across the small words between its own.
                    if shown.count > 1 { spans = bridgingGlueWords(spans, in: text as NSString) }
                }
                if !spans.isEmpty { return spans }
            }
            return wordSpans(of: ownTerms(), in: text)
        }
        let spans: QuranSpans = (
            shown.map { ranges[$0] }, line(saheeh, .saheeh), line(mustafa, .mustafa),
            transliterationSpans(of: tokens, transliteration: transliteration, surah: surah, ayah: ayah,
                                 rawText: rawText, displayText: displayText))
        quranSpansCache.setObject(QuranSpansEntry(spans), forKey: key)
        return spans
    }

    /// What renders the words at `places` of an ayah, wherever they are lit in its Arabic: recited, tapped, marked
    /// by a list, read differently in another riwayah (Abu, 2026-12-22: "highlight for words for English when the
    /// Arabic is highlighted and anywhere else it applies"). The places count every token of the raw Hafs text,
    /// so what the reader hides or spaces out on screen changes nothing here.
    static func rendering(places: [Int], surah: Int, ayah: Ayah, transliteration: Bool) -> QuranSpans? {
        guard !places.isEmpty, WordByWordStore.isBundled else { return nil }
        let raw = ayah.rawArabicText(surahId: surah, qiraahOverride: "")
        return quranSpans(litWords: places, surah: surah, ayah: ayah.id, rawText: raw, displayText: raw,
                          saheeh: ayah.textEnglishSaheeh, mustafa: ayah.textEnglishMustafa,
                          transliteration: transliteration ? ayah.textTransliteration : "", lightsSmallWords: true)
    }

    /// The same for one word, counted as `QuranWords` counts them; nil when the ayah has another number of words.
    static func rendering(word: Int, of count: Int, surah: Int, ayah: Ayah, transliteration: Bool) -> QuranSpans? {
        let raw = ayah.rawArabicText(surahId: surah, qiraahOverride: "")
        guard let place = QuranWords.tokenIndex(ofWord: word, in: raw, expecting: count) else { return nil }
        return rendering(places: [place], surah: surah, ayah: ayah, transliteration: transliteration)
    }

    /// The same for the word on screen at `token` of `shown`.
    static func rendering(token: Int, of shown: String, surah: Int, ayah: Ayah, transliteration: Bool) -> QuranSpans? {
        guard let word = QuranWords.wordIndex(ofToken: token, in: shown) else { return nil }
        return rendering(word: word, of: QuranWords.count(in: shown), surah: surah, ayah: ayah, transliteration: transliteration)
    }

    /// Where the words at `places` of the raw text stand among the DISPLAYED text's words: the same
    /// place, unless hiding the signs deleted a standalone ۞ before them (`WordByWordStore.entries`'
    /// rule). In order, each once. Nil when the two texts are not the same words.
    private static func displayTokens(ofRawPlaces places: [Int], rawText: String, displayCount: Int) -> [Int]? {
        let raw = WordTokens.tokens(in: rawText)
        let wanted = Set(places)
        if raw.count == displayCount { return wanted.filter { $0 >= 0 && $0 < displayCount }.sorted() }
        var shown: [Int] = []
        var next = 0
        for (place, token) in raw.enumerated()
        where !token.removingArabicDiacriticsAndSigns.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if wanted.contains(place) { shown.append(next) }
            next += 1
        }
        return next == displayCount ? shown : nil
    }

    private static func computeQuranSpans(query: String, surah: Int, ayah: Int, rawText: String, displayText: String,
                                          saheeh: String, mustafa: String, transliteration: String,
                                          wordRule: SearchWordRule) -> QuranSpans {
        // The words of the transliteration line that spell these Arabic words.
        func spelled(_ tokens: Set<Int>) -> [NSRange] {
            transliterationSpans(of: tokens, transliteration: transliteration, surah: surah, ayah: ayah,
                                 rawText: rawText, displayText: displayText)
        }
        func alignment(_ translation: WordAlignmentStore.Translation, _ english: String) -> [Int?]? {
            guard !english.isEmpty else { return nil }
            return WordAlignmentStore.shared.arabicTokens(
                surah: surah, ayah: ayah, translation: translation, english: english,
                rawArabic: rawText, displayArabic: displayText)
        }

        if query.containsArabicLetters {
            let matched = Set(matchedArabicTokens(query: query, displayText: displayText, wordRule: wordRule))
            var glossTerms: [String]?
            func line(_ text: String, _ translation: WordAlignmentStore.Translation) -> [NSRange] {
                guard !text.isEmpty else { return [] }
                var packKnowsTheLine = false
                if !matched.isEmpty, let alignment = alignment(translation, text) {
                    packKnowsTheLine = true
                    let spans = englishSpans(rendering: matched, alignment: alignment, in: text)
                    if !spans.isEmpty { return spans }
                }
                let own = glossTerms ?? englishTermsForArabicMatch(
                    query: query, surah: surah, ayah: ayah, rawText: rawText, displayText: displayText,
                    wordRule: wordRule)
                glossTerms = own
                let spans = wordSpans(of: own, in: text)
                if !spans.isEmpty { return spans }
                // A typed word of this ayah that the pack's line has no English word for, and whose
                // own gloss finds none, was paraphrased away: "far superior in might and in
                // punishment" has no word for بَأۡسٗا the pack may light ("might" is glue). The
                // Quran-wide lexicon would still guess one (there, "punishment", which is تَنكِيلٗا),
                // and on such lines its guess read right 11 times in 40. It keeps the rows the pack
                // cannot follow: one found by meaning (no word of the ayah typed), and any line the
                // pack does not line up with.
                if packKnowsTheLine { return [] }
                return wordSpans(of: englishTermsForUnalignedArabicQuery(query), in: text)
            }
            // The morphological Arabic spans are ADDITIVE: tokens of the same word family the plain
            // highlighter misses (صلاتهم for a صلاة query) light up in the Arabic line too.
            let arabicExtra = arabicSpansForArabicQuery(query: query, in: displayText, wordRule: wordRule)
            return (arabicExtra, line(saheeh, .saheeh), line(mustafa, .mustafa), spelled(matched))
        } else {
            // The Arabic follows what the base highlighter painted in EITHER translation line, so a
            // phrase and a half-typed word work ("straight pa" is ٱلصِّرَٰط and ٱلۡمُسۡتَقِيم), where the
            // gloss lane below can only compare whole typed words with gloss words.
            var words = Set<Int>()
            let saheehAlignment = alignment(.saheeh, saheeh)
            let mustafaAlignment = alignment(.mustafa, mustafa)
            for (text, lineAlignment) in [(saheeh, saheehAlignment), (mustafa, mustafaAlignment)] {
                guard let lineAlignment else { continue }
                words.formUnion(arabicTokens(under: query, in: text, alignment: lineAlignment, wordRule: wordRule))
            }
            // What the query found in the TRANSLITERATION line is the Arabic word it spells: lit in the
            // Arabic, and its English lit by the pack, as for an Arabic query. The English line's own
            // match is the base highlighter's to paint, so only these words add English spans.
            let spoken = transliterationTokens(query: query, transliteration: transliteration, surah: surah,
                                               ayah: ayah, rawText: rawText, displayText: displayText,
                                               wordRule: wordRule)
            // The other way round, a word a TRANSLATION line named lights the line's word for it. A
            // word found in the line itself is left alone there: the base highlighter has painted the
            // typed letters, and a match is never grown to its word.
            let meant = words.subtracting(spoken)
            words.formUnion(spoken)
            let ranges = WordTokens.ranges(in: displayText)
            if !words.isEmpty {
                func english(_ text: String, _ lineAlignment: [Int?]?) -> [NSRange] {
                    guard !spoken.isEmpty, let lineAlignment else { return [] }
                    return englishSpans(rendering: spoken, alignment: lineAlignment, in: text)
                }
                return (words.sorted().filter { $0 < ranges.count }.map { ranges[$0] },
                        english(saheeh, saheehAlignment), english(mustafa, mustafaAlignment), spelled(meant))
            }
            let own = arabicSpansForEnglishMatch(
                query: query, surah: surah, ayah: ayah, rawText: rawText, displayText: displayText
            )
            let arabic = own.isEmpty ? arabicSpansForEnglishQuery(query, arabicText: displayText) : own
            // These two lanes answer in spans: the words they lit are the tokens the spans touch.
            let lit = Set(ranges.indices.filter { index in
                arabic.contains { NSIntersectionRange($0, ranges[index]).length > 0 }
            })
            return (arabic, [], [], spelled(lit))
        }
    }

    // MARK: Transliteration line → Arabic words

    /// The Arabic tokens (indices into `WordTokens.ranges(in: displayText)`) under what a Latin `query`
    /// matched in the row's transliteration LINE.
    ///
    /// The line ("Laa yamassuhooo illal mutahharoon") is a reading transliteration whose words do not
    /// follow the Arabic's: "illal" is إِلَّا plus the next word's article, "mutah-hara" one word written
    /// in two pieces. The gloss pack's per-word transliteration (`lā yamassuhu illā l-muṭaharūna`) does
    /// follow it, token for token. So both are folded to bare letters and lined up letter by letter
    /// (an edit-distance walk where a vowel for a vowel is cheap: "oo" against "ū"), and each matched
    /// letter votes for the token its partner belongs to. A token needs two votes and a third of the
    /// match's letters, so the article "l" that "illal" carries does not light ٱلۡمُطَهَّرُونَ.
    ///
    /// Any overlap counts, not only a match at a word's start as on the English lines: a
    /// transliteration word glues its particles on ("bissabri" is بِٱلصَّبۡرِ), and "sabr" typed inside
    /// it is that word. Under three letters nothing is lit (a two-letter query matches half the line).
    static func transliterationTokens(query: String, transliteration: String, surah: Int, ayah: Int,
                                      rawText: String, displayText: String,
                                      wordRule: SearchWordRule = .anywhere) -> Set<Int> {
        guard !transliteration.isEmpty, !query.containsArabicLetters,
              foldedTransliterationLetters(query).count >= 3 else { return [] }
        let matches = HighlightedSnippet.matchRanges(of: query, in: transliteration, wordRule: wordRule)
            .map { NSRange($0, in: transliteration) }
        guard !matches.isEmpty,
              let map = transliterationAlignment(surah: surah, ayah: ayah, transliteration: transliteration,
                                                 rawText: rawText, displayText: displayText) else { return [] }
        var tokens = Set<Int>()
        for match in matches {
            var votes: [Int: Int] = [:]
            var letters = 0
            for (index, offset) in map.lineOffsets.enumerated()
            where offset >= match.location && offset < match.location + match.length {
                letters += 1
                if let token = map.tokenForLetter[index] { votes[token, default: 0] += 1 }
            }
            let needed = max(2, (letters + 2) / 3)
            for (token, count) in votes where count >= needed { tokens.insert(token) }
        }
        return tokens
    }

    // MARK: Arabic words → transliteration line

    /// The words of the transliteration LINE that spell the Arabic `tokens` (indices into
    /// `WordTokens.ranges(in: displayText)`): `transliterationTokens` the other way round, over the
    /// same letter-by-letter walk.
    ///
    /// The line is read in PIECES, cut at spaces and hyphens ("Ihdinas-Siraatal-Mustaqeem" is three),
    /// and a piece is lit WHOLE when all its letters but one are the words asked for. That one is
    /// the next word's article, which the line writes onto the word before it: إِلَّا lights "illal"
    /// whole, and ٱلۡمُطَهَّرُونَ, with a single letter there, lights only "mutahharoon".
    ///
    /// A piece the line wrote two Arabic words into ("fiddunyaa", "'alaakulli": some 150 in the
    /// Quran) is lit by its letters instead, each word its own run of two letters or more: فِي is
    /// "fi" and ٱلدُّنۡيَا "ddunyaa". Lit neighbours join into one span, so "mutah-hara", one word in
    /// two pieces, is painted through its hyphen.
    ///
    /// Measured over the whole Quran on 2026-11-16, one word asked at a time: of 77,430 words, 7
    /// light nothing (the gloss pack has no spelling of their own for them: the مَا of "baʿdamā"),
    /// 430 light part of a written word, and 3 of the line's 91,048 pieces are lit by no word.
    static func transliterationSpans(of tokens: Set<Int>, transliteration: String, surah: Int, ayah: Int,
                                     rawText: String, displayText: String) -> [NSRange] {
        guard !tokens.isEmpty, !transliteration.isEmpty,
              let map = transliterationAlignment(surah: surah, ayah: ayah, transliteration: transliteration,
                                                 rawText: rawText, displayText: displayText) else { return [] }
        var spans: [NSRange] = []
        // Whether the piece before this one was lit through its last letter: this one, lit from its
        // first, is then the same span.
        var joins = false
        func light(from start: Int, to end: Int, joining: Bool) {
            if joining, let last = spans.last {
                spans[spans.count - 1] = NSRange(location: last.location, length: end - last.location)
            } else {
                spans.append(NSRange(location: start, length: end - start))
            }
        }

        // The piece being read: its ink, and each letter's ink and whether it is one of the words'.
        var inkStart = -1, inkEnd = 0, openBrackets = 0, markStart = -1
        var starts: [Int] = [], ends: [Int] = [], mine: [Bool] = []

        func closePiece() {
            defer {
                inkStart = -1; openBrackets = 0; markStart = -1
                starts.removeAll(keepingCapacity: true)
                ends.removeAll(keepingCapacity: true)
                mine.removeAll(keepingCapacity: true)
            }
            let owned = mine.lazy.filter { $0 }.count
            guard owned > 0 else { joins = false; return }
            if mine.count - owned <= 1 {
                light(from: inkStart, to: inkEnd, joining: joins)
                joins = true
                return
            }
            var reachedTheEnd = false
            var index = 0
            while index < mine.count {
                guard mine[index] else { index += 1; continue }
                var stop = index
                while stop + 1 < mine.count, mine[stop + 1] { stop += 1 }
                if stop > index {
                    let isLast = stop == mine.count - 1
                    light(from: index == 0 ? inkStart : starts[index], to: isLast ? inkEnd : ends[stop],
                          joining: index == 0 && joins)
                    reachedTheEnd = isLast
                }
                index = stop + 1
            }
            joins = reachedTheEnd
        }

        var letter = 0
        var offset = 0
        for character in transliteration {
            let length = character.utf16.count
            defer { offset += length }
            if isTransliterationSeparator(character) {
                closePiece()
                continue
            }
            var isLetter = false
            while letter < map.lineOffsets.count, map.lineOffsets[letter] == offset {
                isLetter = true
                // A mark before a letter is that letter's: the ' of "maa'aqaloohu" opens the second word.
                starts.append(markStart >= 0 ? markStart : offset)
                ends.append(offset + length)
                mine.append(map.tokenForLetter[letter].map { tokens.contains($0) } ?? false)
                letter += 1
            }
            // The ink is the letters and the marks that stand for one (the ' of 'aalameen). A comma
            // or a caret at a piece's edge is left out, and a bracket the piece opened is closed:
            // "barq(unwi)" is the word with its ending, bracket and all.
            if isLetter || transliterationLetterMarks.contains(character) {
                if inkStart < 0 { inkStart = offset }
                inkEnd = offset + length
                markStart = isLetter ? -1 : (markStart >= 0 ? markStart : offset)
            } else {
                markStart = -1
                if character == "(", inkStart >= 0 {
                    openBrackets += 1
                } else if character == ")", openBrackets > 0 {
                    openBrackets -= 1
                    inkEnd = offset + length
                }
            }
        }
        closePiece()
        return spans
    }

    /// The marks a transliteration writes a letter with: the hamza and the ʿayn.
    private static let transliterationLetterMarks: Set<Character> = ["'", "\u{2019}", "\u{2018}", "`", "\u{02BF}", "\u{02BE}", "\u{02BC}", "\u{02BB}"]

    /// What cuts the line into pieces: a space, or the hyphen of "Ihdinas-Siraatal-Mustaqeem".
    private static func isTransliterationSeparator(_ character: Character) -> Bool {
        character == "-" || character.isWhitespace
    }

    /// The transliteration line lined up with the pack's per-word transliteration, letter by letter.
    final class TransliterationAlignment: NSObject {
        /// UTF-16 offset in the line of each folded letter.
        let lineOffsets: [Int]
        /// The display token each folded letter belongs to, nil in a piece of the line no word reached.
        let tokenForLetter: [Int?]
        init(lineOffsets: [Int], tokenForLetter: [Int?]) {
            self.lineOffsets = lineOffsets
            self.tokenForLetter = tokenForLetter
        }
    }

    nonisolated(unsafe) private static let transliterationAlignmentCache: NSCache<NSString, TransliterationAlignment> = {
        let c = NSCache<NSString, TransliterationAlignment>()
        c.countLimit = 500
        return c
    }()

    static func transliterationAlignment(surah: Int, ayah: Int, transliteration: String,
                                         rawText: String, displayText: String) -> TransliterationAlignment? {
        let key = "\(surah):\(ayah)\u{0000}\(transliteration.hashValue)\u{0000}\(displayText.hashValue)" as NSString
        if let cached = transliterationAlignmentCache.object(forKey: key) { return cached }
        guard let words = WordByWordStore.shared.transliterations(surah: surah, ayah: ayah, rawText: rawText,
                                                                 displayText: displayText) else { return nil }

        func isVowel(_ c: UInt8) -> Bool { c == 97 || c == 101 || c == 105 || c == 111 || c == 117 || c == 121 }

        // The line's letters with where each came from, the piece of the line it is in, whether it
        // only LENGTHENS the letter before it (a vowel written again straight after itself, the
        // second and third "a" of "maaa"), and whether it OPENS a word of the line (the first letter
        // after a space).
        var lineLetters: [UInt8] = []
        var lineOffsets: [Int] = []
        var linePieces: [Int] = []
        var lengthens: [Bool] = []
        var opensWord: [Bool] = []
        var offset = 0, piece = 0, previousEnd = -1, afterSpace = true
        for character in transliteration {
            let length = character.utf16.count
            if isTransliterationSeparator(character) { piece += 1 }
            if character.isWhitespace { afterSpace = true }
            for letter in foldedTransliterationLetters(String(character)) {
                lengthens.append(offset == previousEnd && lineLetters.last == letter && letter != 121
                                 && isVowel(letter))
                opensWord.append(afterSpace)
                afterSpace = false
                lineLetters.append(letter)
                lineOffsets.append(offset)
                linePieces.append(piece)
                previousEnd = offset + length
            }
            offset += length
        }
        // The pack's letters with the token each belongs to, and what each costs to leave without a
        // partner: a consonant 8 and a vowel 4, but a vowel that OPENS its word 2 and one that ENDS
        // it 3. Those two are what reading drops. The opening one goes in connected reading ("inna
        // alladhīna" is read, and written here, "Innal lazeena"), so of two like vowels meeting at a
        // word boundary the line's one letter is the first word's: "Innal" stays إِنَّ with one
        // letter of the next, not "Inn" and two. The ending one goes at a pause ("'alaih;" for
        // "ʿalayhi").
        //
        // `packLate` marks a letter in the second half of a word of four letters or more. A letter
        // that opens a word of the LINE is not one of those (see the walk): after "'alaih; innal"
        // the "i" is إِنَّ's, not the ending the pause took from the word before. Shorter words are
        // left out: "qeelad 'oo" is قِيلَ ٱدۡعُواْ, and the "oo" that opens a word there is the last
        // letter of a three-letter one.
        var packLetters: [UInt8] = []
        var packTokens: [Int] = []
        var packAlone: [Int32] = []
        var packLate: [Bool] = []
        for (token, word) in words.enumerated() {
            // The pack writes ذ and ث with two letters, the line with one ("dhālika" is "zaalika",
            // "thumma" is "summa"). Where a d or a t only meets an h the pack parts them ("d'h").
            let spelled = word.lowercased().replacingOccurrences(of: "dh", with: "z")
                .replacingOccurrences(of: "th", with: "s")
            let letters = foldedTransliterationLetters(spelled)
            for (index, letter) in letters.enumerated() {
                packLetters.append(letter)
                packTokens.append(token)
                packAlone.append(!isVowel(letter) ? 8 : (index == 0 ? 2 : (index == letters.count - 1 ? 3 : 4)))
                packLate.append(letters.count >= 4 && index * 2 >= letters.count)
            }
        }
        let n = lineLetters.count, m = packLetters.count
        // 2:282, the longest ayah, is about 700 by 700; past a few million cells something is off.
        guard n > 0, m > 0, n * m <= 4_000_000 else { return nil }

        // A lengthening letter is the cheapest to leave without a partner. That is what keeps a
        // word's letters in the word: "maaa aatainaakum" against "mā ātaynākum" has five a's for two,
        // and the two must be the FIRST of each word, not the last two of the run (which left "maaa"
        // with its m alone and no Arabic word to light it).
        func gap(_ c: UInt8) -> Int32 { isVowel(c) ? 4 : 8 }
        // One vowel for another of its own kind is a spelling ("ee" for "ī", "oo" for "ū", "au" for
        // "aw"). Of another kind it is dearer than leaving both alone, so an ending the line drops at
        // a pause ("bih;" for "bihi") does not take the first vowel of the word after it.
        func kind(_ c: UInt8) -> UInt8 {
            switch c {
            case 97: return 1                   // a
            case 101, 105, 121: return 2        // e i y
            case 111, 117, 119: return 3        // o u w
            default: return 0
            }
        }
        func substitution(_ a: UInt8, _ b: UInt8) -> Int32 {
            if a == b { return 0 }
            let first = kind(a), second = kind(b)
            guard first != 0, second != 0 else { return 12 }
            return first == second ? 4 : 10
        }

        // Edit distance with a move per cell: 0 diagonal, 1 up (a line letter with no partner), 2 left.
        let width = m + 1
        var cost = [Int32](repeating: 0, count: (n + 1) * width)
        var move = [UInt8](repeating: 0, count: (n + 1) * width)
        for j in 1...m { cost[j] = cost[j - 1] + packAlone[j - 1]; move[j] = 2 }
        for i in 1...n {
            let row = i * width, above = (i - 1) * width
            let a = lineLetters[i - 1]
            let alone: Int32 = lengthens[i - 1] ? 2 : gap(a)
            let opens = opensWord[i - 1]
            // A lengthening letter is rarely anyone's partner. Left free to be, the third "a" of
            // "abnaaa'al lazeena" took the ending of أَبۡنَآءَ and pushed the fourth onto ٱلَّذِينَ.
            let lengthening: Int32 = lengthens[i - 1] ? 5 : 0
            cost[row] = cost[above] + alone
            move[row] = 1
            for j in 1...m {
                let b = packLetters[j - 1]
                var best = cost[above + j - 1] + substitution(a, b) + lengthening
                    + (opens && packLate[j - 1] ? 4 : 0)
                var step: UInt8 = 0
                let up = cost[above + j] + alone
                if up < best { best = up; step = 1 }
                let left = cost[row + j - 1] + packAlone[j - 1]
                if left < best { best = left; step = 2 }
                cost[row + j] = best
                move[row + j] = step
            }
        }
        var tokenForLetter = [Int?](repeating: nil, count: n)
        var i = n, j = m
        while i > 0 || j > 0 {
            let step = i == 0 ? 2 : (j == 0 ? 1 : move[i * width + j])
            switch step {
            case 0:
                tokenForLetter[i - 1] = packTokens[j - 1]
                i -= 1; j -= 1
            case 1:
                i -= 1
            default:
                j -= 1
            }
        }
        // A letter left without a partner is its neighbour's: the lengthening of the letter before
        // it ("Laa", "yamassuhooo"), or, at the head of its piece, the wasl of the word that follows
        // (the "A" of "Ar-Rahmaan"). Within the piece only, and a piece no word reached stays nobody's.
        var head = 0
        while head < n {
            var tail = head
            while tail + 1 < n, linePieces[tail + 1] == linePieces[head] { tail += 1 }
            if var owner = (head...tail).lazy.compactMap({ tokenForLetter[$0] }).first {
                for index in head...tail {
                    if let own = tokenForLetter[index] { owner = own } else { tokenForLetter[index] = owner }
                }
            }
            head = tail + 1
        }
        let result = TransliterationAlignment(lineOffsets: lineOffsets, tokenForLetter: tokenForLetter)
        transliterationAlignmentCache.setObject(result, forKey: key)
        return result
    }

    /// Lowercase a to z only: marks and macrons dropped (ṭ is t, ū is u), the ʿ and ' and - gone.
    static func foldedTransliterationLetters(_ text: String) -> [UInt8] {
        var letters: [UInt8] = []
        for scalar in text.decomposedStringWithCanonicalMapping.unicodeScalars where scalar.isASCII {
            var value = UInt8(scalar.value)
            if value >= 65, value <= 90 { value += 32 }
            if value >= 97, value <= 122 { letters.append(value) }
        }
        return letters
    }

    /// The English words of `english` that render one of the Arabic words in `arabic`, by the pack:
    /// each trimmed of its punctuation, and joined across glue like every lit word ("the Day of
    /// Resurrection" is one span).
    private static func englishSpans(rendering arabic: Set<Int>, alignment: [Int?], in english: String) -> [NSRange] {
        let ranges = WordAlignmentStore.englishTokenRanges(in: english)
        guard ranges.count == alignment.count else { return [] }
        let ns = english as NSString
        var spans: [NSRange] = []
        for (index, range) in ranges.enumerated() {
            guard let word = alignment[index], arabic.contains(word) else { continue }
            let span = trimmedWordSpan(range, in: ns)
            if span.length > 0 { spans.append(span) }
        }
        return bridgingGlueWords(spans, in: ns)
    }

    // MARK: Small words

    /// The English small words that stand for each other between a gloss and a translation ("on" and "upon",
    /// "indeed" and "surely").
    private static let smallWordTwins: [String: Set<String>] = {
        let groups: [Set<String>] = [
            ["in", "into", "within", "on", "at", "upon", "among"], ["on", "upon", "over", "to", "against"],
            ["to", "unto", "toward", "towards", "for"], ["from", "of", "among", "than"], ["with", "by"], ["for", "to"],
            ["not", "no", "never", "nor", "neither", "none", "nothing", "without"],
            ["indeed", "surely", "truly", "verily", "certainly"],
            ["that", "which", "what", "whatever", "who", "whoever", "whom", "whose"], ["then", "so", "and"],
            ["is", "was", "were", "are", "be", "been", "had"], ["he", "him", "his"], ["they", "them", "their"],
            ["you", "your"], ["we", "us", "our"], ["i", "me", "my"], ["it", "its"], ["this", "these"],
            ["except", "but", "only", "other"], ["if", "when"], ["all", "every", "each"]
        ]
        var twins: [String: Set<String>] = [:]
        for group in groups { for word in group { twins[word, default: []].formUnion(group) } }
        for word in ["who", "whoever", "whom", "what", "which"] { twins[word]?.insert("those") }
        twins["those"] = ["these", "they", "such"]
        return twins
    }()

    private static let joiningWords: Set<String> = ["and", "so", "then", "but", "or"]
    /// How far from its neighbours' English a small word may stand, in words.
    private static let smallWordReach = 4.0

    /// The English of a word the pack leaves without any: فِي is "in" and ٱلَّذِينَ "those who", which the pack
    /// never places, since a search for them should light nothing. A tapped word is another matter (Abu,
    /// 2026-12-22). What it says comes from its own gloss, and which "in" it is from where the words beside it
    /// are in the line: the nearest one before the next word's English or after the last one's, inside the same
    /// sentence and outside a translator's insertion. Read by hand on 280 words of the two translations,
    /// about 95 in 100 are right; nothing is lit when nothing is near.
    private static func smallWordSpans(rendering word: Int, glosses: [String], alignment: [Int?], in english: String) -> [NSRange] {
        let ranges = WordAlignmentStore.englishTokenRanges(in: english)
        guard ranges.count == alignment.count, glosses.indices.contains(word) else { return [] }
        let ns = english as NSString
        func plain(_ text: String) -> String {
            String(text.lowercased().replacingOccurrences(of: "\u{2019}", with: "'")
                .filter { ("a"..."z").contains($0) || $0 == "'" })
        }
        let gloss = glosses[word].replacingOccurrences(of: "\\([^)]*\\)", with: " ", options: .regularExpression)
            .split(separator: " ").map { plain(String($0)) }
            .filter { !$0.isEmpty && !["the", "a", "an", "allah"].contains($0) }
        guard !gloss.isEmpty else { return [] }

        // A phrase glossed whole on each of its words (مِن قَبۡلِكَ, "before you") is lit by the word that has it.
        if gloss.count > 1 {
            for beside in [word + 1, word - 1] where glosses.indices.contains(beside) && glosses[beside] == glosses[word] {
                let shared = englishSpans(rendering: [beside], alignment: alignment, in: english)
                if !shared.isEmpty { return shared }
            }
        }

        var first: [Int: Int] = [:], last: [Int: Int] = [:]
        for (index, owner) in alignment.enumerated() {
            guard let owner else { continue }
            if first[owner] == nil { first[owner] = index }
            last[owner] = index
        }
        let next = ((word + 1)...(word + 3)).first { first[$0] != nil }.map { (at: first[$0]!, away: $0 - word) }
        let previous = (1...3).first { last[word - $0] != nil }.map { (at: last[word - $0]!, away: $0) }

        var tokens: [String] = [], closes: [Bool] = [], isFree: [Bool] = []
        var depth = 0
        for (index, range) in ranges.enumerated() {
            let raw = ns.substring(with: range)
            let opened = raw.filter { $0 == "[" || $0 == "\u{02F9}" }.count, closed = raw.filter { $0 == "]" || $0 == "\u{02FA}" }.count
            tokens.append(plain(raw))
            closes.append(raw.contains { ".;:?!".contains($0) })
            isFree.append(alignment[index] == nil && depth == 0 && opened == 0)
            depth = max(0, depth + opened - closed)
        }
        func says(_ index: Int, _ wanted: String) -> Bool {
            isFree[index] && (tokens[index] == wanted || smallWordTwins[wanted]?.contains(tokens[index]) == true)
        }

        // "and not" is looked for by its "not", "some of them" never by its "of".
        let heads = gloss.enumerated().filter { !joiningWords.contains($0.element) && !($0.element == "of" && gloss.count > 1) }
        var best: (cost: Double, token: Int, place: Int)?
        for index in tokens.indices {
            for (place, wanted) in heads.isEmpty ? Array(gloss.enumerated()) : heads where says(index, wanted) {
                var far = Double.infinity
                if let next, index < next.at, !closes[index..<next.at].contains(true) {
                    far = Double(next.at - index) + Double(next.away - 1) * 0.5
                }
                if let previous, index > previous.at, !closes[previous.at..<index].contains(true) {
                    far = min(far, Double(index - previous.at) + Double(previous.away - 1) * 0.5 + 0.25)
                }
                if tokens[index] != wanted { far += 1 }
                guard far <= smallWordReach else { continue }
                let cost = far + Double(place) * 0.1
                if best.map({ cost < $0.cost }) ?? true { best = (cost, index, place) }
            }
        }
        guard let best else { return [] }

        // The rest of the gloss beside it: "those" and "who", "for" and "them".
        var lit: Set<Int> = [best.token]
        var at = best.token
        for wanted in gloss[(best.place + 1)...] {
            if let found = ((at + 1)..<(at + 3)).first(where: { tokens.indices.contains($0) && says($0, wanted) }) { lit.insert(found); at = found }
        }
        at = best.token
        for wanted in gloss[..<best.place].reversed() {
            if let found = [at - 1, at - 2].first(where: { tokens.indices.contains($0) && says($0, wanted) }) { lit.insert(found); at = found }
        }
        var spans: [NSRange] = [], previousToken: Int?
        for index in lit.sorted() {
            let span = trimmedWordSpan(ranges[index], in: ns)
            guard span.length > 0 else { continue }
            if let before = previousToken, before == index - 1, let open = spans.last {
                spans[spans.count - 1] = NSUnionRange(open, span)
            } else {
                spans.append(span)
            }
            previousToken = index
        }
        return spans
    }

    /// The Arabic words under what an ENGLISH query matched in `english`, by the pack. A word counts
    /// as matched when the match begins at or before its first letter: letters found only INSIDE a
    /// word ("aight" in "straight") are painted where they are and are not that word. Under a word
    /// rule the match is already a whole word, a word's start or its end, so any overlap counts.
    private static func arabicTokens(under query: String, in english: String, alignment: [Int?],
                                     wordRule: SearchWordRule) -> Set<Int> {
        let matches = HighlightedSnippet.matchRanges(of: query, in: english, wordRule: wordRule)
            .map { NSRange($0, in: english) }
        guard !matches.isEmpty else { return [] }
        let ranges = WordAlignmentStore.englishTokenRanges(in: english)
        guard ranges.count == alignment.count else { return [] }
        let ns = english as NSString
        var words = Set<Int>()
        for (index, range) in ranges.enumerated() {
            guard let word = alignment[index] else { continue }
            let letters = trimmedWordSpan(range, in: ns)
            let asked = matches.contains { match in
                NSIntersectionRange(match, letters).length > 0
                    && (wordRule != .anywhere || match.location <= letters.location)
            }
            if asked { words.insert(word) }
        }
        return words
    }

    /// The tokens of `displayText` an ARABIC query names. Two lanes, unioned. Lane 1 is the
    /// display-text match (exact substrings, phrases, the loose Arabic skeleton) → the tokens those
    /// spans touch. Lane 2 is the MORPHOLOGICAL sweep: every token any query word matches through
    /// `arabicWordsMatch`: proclitics (و ف ب ل ك + ال), enclitic pronouns (صلاتهم ↔ صلاة), the plural
    /// واو (قالوا ↔ قال), and the vowel-letter skeleton (قلب ↔ قلوب). Lane 2 is SAFE in a way the
    /// corpus lexicon can't be: whatever is lit for it comes from the exact token that matched, so
    /// looser matching can never import a neighbouring word's meaning.
    static func matchedArabicTokens(query: String, displayText: String,
                                    wordRule: SearchWordRule = .anywhere) -> [Int] {
        guard query.containsArabicLetters else { return [] }
        let tokenRanges = WordTokens.ranges(in: displayText)
        var tokenIndices: [Int] = []
        var seenTokens = Set<Int>()

        // Lane 1: the matched spans → the tokens they touch (a phrase query or a loose Arabic match
        // can cover several), in order, deduped.
        for match in HighlightedSnippet.matchRanges(of: query, in: displayText, wordRule: wordRule) {
            let span = NSRange(match, in: displayText)
            for (index, token) in tokenRanges.enumerated()
            where NSIntersectionRange(span, token).length > 0 && seenTokens.insert(index).inserted {
                tokenIndices.append(index)
            }
        }

        // Lane 2: the morphological sweep over the ayah's own tokens.
        let queryWords = HighlightedSnippet.normalizeForSearchText(query, trimWhitespace: true)
            .split(separator: " ").map(String.init)
            .filter { $0.count >= 3 }
        if !queryWords.isEmpty {
            let ns = displayText as NSString
            for (index, tokenRange) in tokenRanges.enumerated() where !seenTokens.contains(index) {
                let folded = HighlightedSnippet.normalizeForSearchText(
                    ns.substring(with: tokenRange), trimWhitespace: true)
                guard folded.count >= 3 else { continue }
                if queryWords.contains(where: { arabicWordsMatch($0, folded) }),
                   seenTokens.insert(index).inserted {
                    tokenIndices.append(index)
                }
            }
        }
        return tokenIndices.sorted()
    }

    /// ARABIC query → the English gloss content-words of the Arabic tokens the query names
    /// (`matchedArabicTokens`). The caller runs these through `wordSpans(of:in:)` against a
    /// translation line the alignment pack had nothing for.
    static func englishTermsForArabicMatch(query: String, surah: Int, ayah: Int,
                                           rawText: String, displayText: String,
                                           wordRule: SearchWordRule = .anywhere) -> [String] {
        let key = "a→e\(wordRule.rawValue)\u{0000}\(query)\u{0000}\(surah):\(ayah)\u{0000}\(displayText.hashValue)" as NSString
        if let cached = termsCache.object(forKey: key) { return cached.terms }

        var terms: [String] = []
        defer { termsCache.setObject(TermsEntry(terms), forKey: key) }

        guard query.containsArabicLetters,
              let glosses = WordByWordStore.shared.glosses(surah: surah, ayah: ayah,
                                                           rawText: rawText, displayText: displayText)
        else { return terms }

        let tokenRanges = WordTokens.ranges(in: displayText)
        guard tokenRanges.count == glosses.count else { return terms }

        let ns = displayText as NSString
        var seenTerms = Set<String>()
        for index in matchedArabicTokens(query: query, displayText: displayText, wordRule: wordRule) {
            let named = namedWords(contentWords(of: glosses[index]),
                                   foldedToken: lookupFold(ns.substring(with: tokenRanges[index])))
            for word in named where seenTerms.insert(word).inserted {
                terms.append(word)
            }
        }
        return terms
    }

    /// The Arabic spans an ARABIC query lights in the ayah itself, through the SAME morphology lane 2
    /// uses - so the reader can also tint صلاتهم when the query was صلاة, beyond what the plain
    /// substring highlighter finds. Returns only tokens the base highlighter would MISS.
    static func arabicSpansForArabicQuery(query: String, in displayText: String,
                                          wordRule: SearchWordRule = .anywhere) -> [NSRange] {
        // A word FAMILY is the opposite of what Whole Word, Starts With and Ends With ask for.
        guard wordRule == .anywhere else { return [] }
        let key = "a→a\u{0000}\(query)\u{0000}\(displayText.hashValue)" as NSString
        if let cached = spansCache.object(forKey: key) { return cached.spans }

        var spans: [NSRange] = []
        defer { spansCache.setObject(SpansEntry(spans), forKey: key) }

        guard query.containsArabicLetters else { return spans }
        let queryWords = HighlightedSnippet.normalizeForSearchText(query, trimWhitespace: true)
            .split(separator: " ").map(String.init)
            .filter { $0.count >= 3 }
        guard !queryWords.isEmpty else { return spans }

        // Tokens the base highlighter already colors are excluded - these spans are ADDITIVE.
        var covered = Set<Int>()
        let tokenRanges = WordTokens.ranges(in: displayText)
        for match in HighlightedSnippet.matchRanges(of: query, in: displayText) {
            let span = NSRange(match, in: displayText)
            for (index, token) in tokenRanges.enumerated()
            where NSIntersectionRange(span, token).length > 0 {
                covered.insert(index)
            }
        }

        let ns = displayText as NSString
        for (index, tokenRange) in tokenRanges.enumerated() where !covered.contains(index) {
            let folded = HighlightedSnippet.normalizeForSearchText(
                ns.substring(with: tokenRange), trimWhitespace: true)
            guard folded.count >= 3 else { continue }
            if queryWords.contains(where: { arabicWordsMatch($0, folded) }) {
                spans.append(tokenRange)
            }
        }
        return spans
    }

    /// ENGLISH query → the UTF-16 spans of the Arabic tokens whose gloss carries a query word.
    /// Feed the result to `HighlightedSnippet.extraHighlightRanges` on the Arabic line.
    static func arabicSpansForEnglishMatch(query: String, surah: Int, ayah: Int,
                                           rawText: String, displayText: String) -> [NSRange] {
        let key = "e→a\u{0000}\(query)\u{0000}\(surah):\(ayah)\u{0000}\(displayText.hashValue)" as NSString
        if let cached = spansCache.object(forKey: key) { return cached.spans }

        var spans: [NSRange] = []
        defer { spansCache.setObject(SpansEntry(spans), forKey: key) }

        guard !query.containsArabicLetters,
              let glosses = WordByWordStore.shared.glosses(surah: surah, ayah: ayah,
                                                           rawText: rawText, displayText: displayText)
        else { return spans }

        let queryTokens = HighlightedSnippet.normalizeForSearchText(query, trimWhitespace: true)
            .split(separator: " ").map(String.init)
            .filter { $0.count >= 3 && !glueWords.contains($0) }
        guard !queryTokens.isEmpty else { return spans }

        let tokenRanges = WordTokens.ranges(in: displayText)
        guard tokenRanges.count == glosses.count else { return spans }

        let ns = displayText as NSString
        for (index, gloss) in glosses.enumerated() {
            let glossWords = namedWords(
                gloss.foldingLatinDiacritics.lowercased()
                    .components(separatedBy: CharacterSet.alphanumerics.inverted)
                    .filter { $0.count >= 3 },
                foldedToken: lookupFold(ns.substring(with: tokenRanges[index])))
            guard !glossWords.isEmpty else { continue }
            if queryTokens.contains(where: { q in glossWords.contains { wordMatches(query: q, word: $0) } }) {
                spans.append(tokenRanges[index])
            }
        }
        return spans
    }

    /// Whole-word spans of `terms` in `text` (a translation line): each whitespace token is folded
    /// and compared word-to-word, so "ease" can never light the middle of "increase" the way a
    /// substring pass would. A hyphenated/compound token ("All-Knowing", "so-called") also matches
    /// through its alphanumeric PARTS, which the whole-token fold would otherwise glue into one
    /// unmatchable word. Spans are trimmed of the token's surrounding punctuation.
    static func wordSpans(of terms: [String], in text: String) -> [NSRange] {
        guard !terms.isEmpty, !text.isEmpty else { return [] }
        let key = "spans\u{0000}\(terms.joined(separator: "\u{0001}"))\u{0000}\(text.hashValue)" as NSString
        if let cached = spansCache.object(forKey: key) { return cached.spans }

        var spans: [NSRange] = []
        let ns = text as NSString
        // Glue is never a term (the shipped lexicon still lists "our" and "most" under some keys) and
        // never lit on its own: "your" is not "yourselves", however many letters they share.
        let contentTerms = terms.filter { !glueWords.contains($0) }
        for tokenRange in WordTokens.ranges(in: text) {
            let raw = ns.substring(with: tokenRange)
            let word = HighlightedSnippet.normalizeForSearchText(raw, trimWhitespace: true)
            guard word.count >= 3, !glueWords.contains(word) else { continue }
            var matched = contentTerms.contains { wordMatches(query: $0, word: word) }
            if !matched, raw.contains(where: { !$0.isLetter && !$0.isNumber }) {
                let parts = raw.lowercased()
                    .components(separatedBy: CharacterSet.alphanumerics.inverted)
                    .filter { $0.count >= 3 && !glueWords.contains($0) }
                matched = parts.contains { part in contentTerms.contains { wordMatches(query: $0, word: part) } }
            }
            if matched {
                spans.append(trimmedWordSpan(tokenRange, in: ns))
            }
        }
        spans = bridgingGlueWords(spans, in: ns)
        spansCache.setObject(SpansEntry(spans), forKey: key)
        return spans
    }

    /// Two lit words with nothing but glue between them become ONE span: "establish [the] prayer",
    /// "mercy [of his] Lord". The glosses name content words, so a phrase query landed as scattered
    /// single words with unlit articles and prepositions punched through it - a highlight that read
    /// as chopped. A gap of at most two tokens, every one a stopword or a one-to-two-letter word, is
    /// bridged (the span then runs from the first word's start to the last word's end); a gap
    /// carrying any real word ("prayer and give zakah") stays two spans, because that middle word
    /// was never matched.
    private static func bridgingGlueWords(_ spans: [NSRange], in ns: NSString) -> [NSRange] {
        guard spans.count >= 2 else { return spans }
        var bridged: [NSRange] = [spans[0]]
        for span in spans.dropFirst() {
            let previous = bridged[bridged.count - 1]
            let gapStart = previous.location + previous.length
            let gapLength = span.location - gapStart
            guard gapLength > 0 else {
                bridged[bridged.count - 1] = NSUnionRange(previous, span)
                continue
            }
            let gap = ns.substring(with: NSRange(location: gapStart, length: gapLength))
            let gapWords = gap.lowercased()
                .components(separatedBy: CharacterSet.alphanumerics.inverted)
                .filter { !$0.isEmpty }
            // A sentence boundary in the gap is never glue: "prayer. And patience" stays two spans.
            let crossesClause = gap.contains { ".!?;:".contains($0) }
            let isGlue = !crossesClause && gapWords.count <= 2
                && gapWords.allSatisfy { $0.count <= 2 || stopwords.contains($0) }
            if isGlue {
                bridged[bridged.count - 1] = NSUnionRange(previous, span)
            } else {
                bridged.append(span)
            }
        }
        return bridged
    }

    // MARK: Quran-derived lexicon (texts with NO alignment data - hadith)

    /// folded-Arabic-skeleton → every gloss content word that token carries anywhere in the Quran.
    /// Hadith has no word-alignment pack, so its cross-language highlight matches through this
    /// dictionary instead: classical Arabic vocabulary overlaps heavily, and a word the Quran never
    /// uses simply highlights nothing (no guessing). Built ONCE off-main from the gloss pack zipped
    /// against the app's own Hafs text; until it's ready the lookups return empty WITHOUT caching,
    /// so no empty result can stick from the pre-build window.
    nonisolated(unsafe) private static var lexicon: [String: Set<String>]?
    private static let lexiconLock = NSLock()
    nonisolated(unsafe) private static var lexiconBuildStarted = false

    /// Whether the lexicon is in memory. Its lookups answer empty, uncached, until it is.
    private static var lexiconIsLoaded: Bool {
        lexiconLock.lock()
        defer { lexiconLock.unlock() }
        return lexicon != nil
    }

    /// The lexicon if built; otherwise kicks the build off (once) and returns nil. Callable from any
    /// thread; the build itself runs at utility QoS off-main (~77k token folds).
    private static func lexiconIfReady(quranSnapshot: @autoclosure () -> [Surah]) -> [String: Set<String>]? {
        lexiconLock.lock()
        let ready = lexicon
        let alreadyStarted = lexiconBuildStarted
        if ready == nil, !alreadyStarted { lexiconBuildStarted = true }
        lexiconLock.unlock()

        if let ready { return ready }
        if !alreadyStarted {
            if Thread.isMainThread {
                // Snapshot the (value-type) surah array here; the fold work moves off main.
                let surahs = quranSnapshot()
                DispatchQueue.global(qos: .utility).async { loadOrBuildLexicon(surahs: surahs) }
            } else {
                // Asked first from a background task (a hadith search row's detached highlight):
                // `QuranData.quran` belongs to the main thread, which reassigns it at load and on a
                // qiraah change, and copying it here raced that write (the suspected source of the
                // 2026-09-21 heap corruption, Quality Guide C5). The snapshot is taken on main.
                DispatchQueue.main.async {
                    let surahs = QuranData.shared.quran
                    DispatchQueue.global(qos: .utility).async { loadOrBuildLexicon(surahs: surahs) }
                }
            }
        }
        return nil
    }

    /// The lexicon from disk when one applies: the file this build of the app wrote to Caches, else
    /// the one shipped in the bundle (Phase 10.17, built by the UnitTests export from these same texts
    /// and stamped with them), else a fresh build, which is then written to Caches for the next launch.
    /// Off-main.
    private static func loadOrBuildLexicon(surahs: [Surah]) {
        if let ready = LexiconCache.load() ?? LexiconCache.loadBundled() {
            lexiconLock.lock()
            if lexicon == nil { lexicon = ready }
            lexiconLock.unlock()
            // The build parsed the gloss pack as a side effect, and the per-ayah alignment the
            // search rows read (`englishTermsForArabicMatch`) parses it on the CALLER's thread when
            // nothing has: keep that table warm here too, off-main, so the first result row after a
            // cache hit finds it ready exactly as it did after a build.
            WordByWordStore.shared.prewarm()
            return
        }
        buildLexicon(surahs: surahs)
    }

    /// Start the lexicon build now (off-main, once), so the first hadith rows a query produces find it
    /// ready. Left to its lazy trigger, the build began on the FIRST ROW'S render and finished after
    /// that row was already on screen: the row's English line stayed unlit (the row never re-renders
    /// for the same query), which read as the cross-language highlight silently missing. The tabs call
    /// this once the Quran text is loaded; an early call before that is harmless (the build discards
    /// itself under `minimumLexiconEntries` and re-arms).
    static func prewarmLexicon() {
        let surahs = QuranData.shared.quran
        guard !surahs.isEmpty else { return }
        _ = lexiconIfReady(quranSnapshot: surahs)
    }

    /// The floor a real build clears by a wide margin (the shipping corpus yields ~17.8k keys).
    /// Anything under it means the inputs weren't there - Quran data still loading at launch, or the
    /// gloss pack unloaded mid-build by the word-by-word setting - so the result is DISCARDED and the
    /// build is re-armed rather than caching a crippled lexicon for the rest of the session.
    private static let minimumLexiconEntries = 1_000

    /// A key carrying more than this many distinct glosses is a grammatical particle (or a word as
    /// ubiquitous as الله), not a content word: highlighting it would paint noise across every row.
    /// Measured against the shipping data this drops ~24 keys and nothing else. (Allah's names have
    /// their own dedicated highlight setting, so losing that key here costs nothing.)
    private static let glossNoiseCap = 12

    private static func buildLexicon(surahs: [Surah]) {
        #if DEBUG
        let started = DispatchTime.now().uptimeNanoseconds
        #endif
        let table = makeLexicon(surahs: surahs)

        lexiconLock.lock()
        let accepted = table.count >= minimumLexiconEntries
        if accepted {
            lexicon = table
        } else {
            lexiconBuildStarted = false
        }
        lexiconLock.unlock()
        #if DEBUG
        if RenderCounter.enabled {
            let ms = Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000
            NSLog("LEXICON built %d keys %.1f ms %@", table.count, ms, accepted ? "accepted" : "discarded")
        }
        #endif
        if accepted { LexiconCache.save(table) }
    }

    /// The lexicon as a pure function of the texts and the gloss pack: what the export writes and what
    /// `buildLexicon` installs.
    private static func makeLexicon(surahs: [Surah]) -> [String: Set<String>] {
        var table: [String: Set<String>] = [:]
        table.reserveCapacity(24_000)
        // The three per-token steps are pure functions of their string, and the 77k tokens repeat
        // heavily (about one distinct spelled form in four, fewer glosses), so each distinct input is
        // folded once. The table that comes out is the same one the unmemoized loop produced.
        var keysByToken: [String: [String]] = [:]
        keysByToken.reserveCapacity(20_000)
        var wordsByGloss: [String: [String]] = [:]
        wordsByGloss.reserveCapacity(20_000)
        for surah in surahs {
            for ayah in surah.ayahs {
                guard let glosses = WordByWordStore.shared.glosses(surah: surah.id, ayah: ayah.id) else { continue }
                let tokens = WordTokens.tokens(in: ayah.textHafs.trimmingCharacters(in: .whitespacesAndNewlines))
                guard tokens.count == glosses.count else { continue }
                for (token, gloss) in zip(tokens, glosses) {
                    let words: [String]
                    if let memo = wordsByGloss[gloss] {
                        words = memo
                    } else {
                        words = contentWords(of: gloss)
                        wordsByGloss[gloss] = words
                    }
                    guard !words.isEmpty else { continue }
                    // Indexed under EVERY variant, exactly the set the lookups ask for, so a hadith's
                    // والصبر and the Quran's ٱلصَّبْر meet at the same key.
                    let keys: [String]
                    if let memo = keysByToken[token] {
                        keys = memo
                    } else {
                        keys = lookupKeys(for: HighlightedSnippet.normalizeForSearchText(token, trimWhitespace: true))
                        keysByToken[token] = keys
                    }
                    for key in keys {
                        table[key, default: []].formUnion(words)
                    }
                }
            }
        }
        return table.filter { $0.value.count <= glossNoiseCap }
    }

    #if DEBUG
    /// Test hooks (`LexiconCacheTests`): the cache file's encoder and decoder, round-tripped on a
    /// synthetic table so a format slip cannot ship a lexicon that differs from the built one.
    static func encodeLexiconForTests(_ table: [String: Set<String>]) -> Data {
        LexiconCache.encode(table, stamps: LexiconCache.currentStamps ?? LexiconCache.Stamps(quranFingerprint: 0, glossSize: 0, glossFingerprint: 0))
    }
    static func decodeLexiconForTests(_ data: Data) -> [String: Set<String>]? { LexiconCache.decode(data) }
    /// `PrecomputedPackTests`: a live build of the table, the shipped file's table (nil when it is
    /// missing or stamped with other texts), and the shipped file's bytes for a fresh export.
    static func buildLexiconTableForTests(surahs: [Surah]) -> [String: Set<String>] { makeLexicon(surahs: surahs) }
    static func bundledLexiconForTests() -> [String: Set<String>]? { LexiconCache.loadBundled() }
    static func exportLexiconForTests(_ table: [String: Set<String>]) -> Data? {
        LexiconCache.currentStamps.map { LexiconCache.encode(table, stamps: $0) }
    }
    #endif

    /// The built lexicon, kept in Caches between launches (Phase 10.11). Building it meant parsing the
    /// 2 MB gloss pack and folding 77k tokens, about 2 s of CPU after every reveal on the full tier;
    /// its inputs are two bundled files and this binary's code, none of which changes between
    /// launches of one build, so the result is written once and read back in a few milliseconds.
    /// The file name carries the signature of those inputs (the app executable's and both packs'
    /// size and date), so a new build, a rebuilt pack or a reinstalled app misses and rebuilds; a
    /// file that fails to decode, or decodes to fewer keys than a real build yields, is a miss too.
    private enum LexiconCache {
        private static let magic: UInt32 = 0x4C455831   // "LEX1"
        /// Bumped by hand when `makeLexicon`'s rules change: the Caches file of a hot-reloaded dev loop
        /// (a release build always changes the executable's date) and the SHIPPED file, which only its
        /// stamps and the equivalence test otherwise guard, are then refused.
        private static let format = 2

        /// What the shipped file was built from (Phase 10.17): quran.qpk's own fingerprint, and the
        /// size and content hash of the gloss pack. A file stamped with other texts is not used.
        struct Stamps: Equatable {
            let quranFingerprint: UInt64
            let glossSize: UInt32
            let glossFingerprint: UInt64
        }

        static let currentStamps: Stamps? = {
            guard let quran = VerseSearchPack.quranFingerprint, let glossURL = WordByWordStore.bundledPackURL,
                  let gloss = try? Data(contentsOf: glossURL, options: .mappedIfSafe) else { return nil }
            return Stamps(quranFingerprint: quran, glossSize: UInt32(truncatingIfNeeded: gloss.count),
                          glossFingerprint: VerseSearchPack.fnv1a(gloss))
        }()

        /// Ships as CrossLanguageLexicon.bin.lzfse since 2026-11-23 (0.47 MB -> 0.16 MB), unpacked in memory (under 1 ms).
        private static func bundledURL() -> URL? {
            ShippedFile.url("CrossLanguageLexicon", "bin", subdirectories: ["Quran", "Data/Quran", nil])
        }

        /// The lexicon shipped in the bundle, when its stamps are this bundle's texts.
        static func loadBundled() -> [String: Set<String>]? {
            guard let url = bundledURL(), let data = ShippedFile.data(at: url),
                  let expected = currentStamps, stamps(in: data) == expected else { return nil }
            #if DEBUG
            let started = DispatchTime.now().uptimeNanoseconds
            #endif
            guard let table = decode(data), table.count >= minimumLexiconEntries else { return nil }
            #if DEBUG
            if RenderCounter.enabled {
                let ms = Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000
                NSLog("LEXICON bundled %d keys %d KB %.1f ms", table.count, data.count / 1024, ms)
            }
            #endif
            return table
        }

        private static func stamp(_ url: URL?) -> String? {
            guard let url, let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
                  let size = attributes[.size] as? NSNumber,
                  let date = attributes[.modificationDate] as? Date else { return nil }
            return "\(size.int64Value)-\(Int64(date.timeIntervalSince1970))"
        }

        private static func fileURL() -> URL? {
            guard let app = stamp(Bundle.main.executableURL),
                  let gloss = stamp(WordByWordStore.bundledPackURL),
                  let quran = stamp(QuranPackLoader.url("quran")),
                  let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            else { return nil }
            let directory = caches.appendingPathComponent("CrossLanguageLexicon", isDirectory: true)
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            return directory.appendingPathComponent("lexicon-v\(format)-\(app)-\(gloss)-\(quran).bin")
        }

        static func load() -> [String: Set<String>]? {
            guard let url = fileURL(), let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
            #if DEBUG
            let started = DispatchTime.now().uptimeNanoseconds
            #endif
            guard let table = decode(data), table.count >= minimumLexiconEntries else {
                try? FileManager.default.removeItem(at: url)
                return nil
            }
            #if DEBUG
            if RenderCounter.enabled {
                let ms = Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000
                NSLog("LEXICON cache hit %d keys %d KB %.1f ms", table.count, data.count / 1024, ms)
            }
            #endif
            return table
        }

        static func save(_ table: [String: Set<String>]) {
            guard let url = fileURL(), let stamps = currentStamps else { return }
            // Older builds' files are dead weight: the signature in the name never matches again.
            let directory = url.deletingLastPathComponent()
            if let siblings = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) {
                for sibling in siblings where sibling.lastPathComponent != url.lastPathComponent {
                    try? FileManager.default.removeItem(at: sibling)
                }
            }
            try? encode(table, stamps: stamps).write(to: url, options: .atomic)
        }

        // [magic][format][quran fingerprint u64][gloss size u32][gloss fingerprint u64][key count] then
        // per key: [u16 key bytes][key][u8 word count] per word: [u8 word bytes][word]. Keys are folded
        // Arabic (a few dozen bytes), words are gloss content words (ASCII); anything that does not fit
        // the width is a build change and fails the write.
        static func encode(_ table: [String: Set<String>], stamps: Stamps) -> Data {
            var data = Data()
            data.reserveCapacity(table.count * 48)
            func appendU32(_ value: UInt32) {
                withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
            }
            func appendU64(_ value: UInt64) {
                withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
            }
            appendU32(magic)
            appendU32(UInt32(format))
            appendU64(stamps.quranFingerprint)
            appendU32(stamps.glossSize)
            appendU64(stamps.glossFingerprint)
            appendU32(UInt32(table.count))
            // Sorted so the file is byte-stable for one table (Set iteration order is not).
            for key in table.keys.sorted() {
                let words = table[key]!.sorted()
                let keyBytes = Array(key.utf8)
                guard keyBytes.count <= Int(UInt16.max), words.count <= Int(UInt8.max) else { return Data() }
                data.append(UInt8(keyBytes.count & 0xFF))
                data.append(UInt8(keyBytes.count >> 8))
                data.append(contentsOf: keyBytes)
                data.append(UInt8(words.count))
                for word in words {
                    let wordBytes = Array(word.utf8)
                    guard wordBytes.count <= Int(UInt8.max) else { return Data() }
                    data.append(UInt8(wordBytes.count))
                    data.append(contentsOf: wordBytes)
                }
            }
            return data
        }

        /// The stamps a file carries, or nil when it is not a lexicon file of this format.
        static func stamps(in data: Data) -> Stamps? {
            guard data.count >= 32 else { return nil }
            var reader = QuranPackReader(data: data, cursor: 0)
            guard reader.u32() == Int(magic), reader.u32() == format else { return nil }
            let quran = reader.u64()
            let size = UInt32(truncatingIfNeeded: reader.u32())
            let gloss = reader.u64()
            return Stamps(quranFingerprint: quran, glossSize: size, glossFingerprint: gloss)
        }

        static func decode(_ data: Data) -> [String: Set<String>]? {
            return data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> [String: Set<String>]? in
                guard let base = raw.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return nil }
                let count = raw.count
                var cursor = 0
                func u32() -> UInt32? {
                    guard cursor + 4 <= count else { return nil }
                    defer { cursor += 4 }
                    return UInt32(base[cursor]) | UInt32(base[cursor + 1]) << 8
                        | UInt32(base[cursor + 2]) << 16 | UInt32(base[cursor + 3]) << 24
                }
                func string(_ length: Int) -> String? {
                    guard cursor + length <= count else { return nil }
                    defer { cursor += length }
                    return String(decoding: UnsafeBufferPointer(start: base + cursor, count: length), as: UTF8.self)
                }
                guard u32() == magic, u32() == UInt32(format) else { return nil }
                // The stamps (quran u64, gloss size u32, gloss u64): the callers that care read them
                // through `stamps(in:)`; the Caches file is validated by its name.
                guard u32() != nil, u32() != nil, u32() != nil, u32() != nil, u32() != nil, let keyCount = u32() else { return nil }
                var table: [String: Set<String>] = [:]
                // The count is read from the file: bounded by what the bytes can hold (a record is at
                // least 3 bytes), so a corrupt or truncated cache cannot reserve gigabytes first.
                table.reserveCapacity(min(Int(keyCount), count / 3))
                for _ in 0..<keyCount {
                    guard cursor + 2 <= count else { return nil }
                    let keyLength = Int(base[cursor]) | Int(base[cursor + 1]) << 8
                    cursor += 2
                    guard let key = string(keyLength), cursor < count else { return nil }
                    let wordCount = Int(base[cursor])
                    cursor += 1
                    var words = Set<String>()
                    words.reserveCapacity(wordCount)
                    for _ in 0..<wordCount {
                        guard cursor < count else { return nil }
                        let wordLength = Int(base[cursor])
                        cursor += 1
                        guard let word = string(wordLength) else { return nil }
                        words.insert(word)
                    }
                    table[key] = words
                }
                return cursor == count ? table : nil
            }
        }
    }

    /// Every key one folded Arabic word should be findable under: itself, plus the forms left after
    /// peeling PROCLITICS - the connectives و/ف, the prepositions ب/ل/ك, and the article ال (alone or
    /// after one of those). So a hadith's وَالصَّبْر and the Quran's ٱلصَّبْر meet at the same key.
    ///
    /// Deliberately NOT stripping enclitic pronouns (رحمته → رحمة): measured against the shipping
    /// corpus that conflation drags a possessor's gloss words in with the noun's, turning a clean
    /// رحمة → "mercy" into "mercy, Allah, Lord, bestowed". Precision wins - a word this misses simply
    /// highlights nothing, which is the correct failure for a feature that points at meaning.
    private static let minimumStemLength = 3

    private static func lookupKeys(for folded: String) -> [String] {
        var keys: [String] = []
        var seen = Set<String>()
        func add(_ candidate: String) {
            guard candidate.count >= 2, seen.insert(candidate).inserted else { return }
            keys.append(candidate)
        }

        add(folded)
        var stem = folded
        while let first = stem.first, "وفبلك".contains(first), stem.count - 1 >= minimumStemLength {
            stem.removeFirst()
            add(stem)
            if stem.hasPrefix("ال"), stem.count - 2 >= minimumStemLength {
                add(String(stem.dropFirst(2)))
            }
        }
        if folded.hasPrefix("ال"), folded.count - 2 >= minimumStemLength {
            add(String(folded.dropFirst(2)))
        }
        return keys
    }

    /// ARABIC query against a text with NO alignment data (hadith): the query words' Quran-lexicon
    /// gloss words. Run the result through `wordSpans(of:in:)` against the English text.
    static func englishTermsForUnalignedArabicQuery(_ query: String) -> [String] {
        guard query.containsArabicLetters else { return [] }
        let key = "lex-a→e\u{0000}\(query)" as NSString
        if let cached = termsCache.object(forKey: key) { return cached.terms }
        guard let lexicon = lexiconIfReady(quranSnapshot: QuranData.shared.quran) else { return [] }

        var terms: [String] = []
        var seen = Set<String>()
        let queryWords = lookupFold(query).split(separator: " ").map(String.init).filter { $0.count >= 2 }
        for word in queryWords {
            // The Name is its own pair: its lexicon key is a particle by the noise cap's count (the
            // pack's phrase glosses give it a hundred neighbours' words), and the glosses of بالله and
            // والله carry their particle's ("while").
            if namesAllah(word) {
                if seen.insert("allah").inserted { terms.append("allah") }
                continue
            }
            // The enclitic-aware variants, not just the proclitic keys: a query typed as صلاتهم or
            // رحمته still reaches the noun's lexicon entry. Peeling happens on the QUERY side only -
            // the build stays unpeeled, so the possessor-noise problem this peel causes there can't occur.
            for lookupKey in lexiconKeys(of: word) {
                // Sorted: a Set's order changes from launch to launch, and the terms are a cache key.
                for gloss in (lexicon[lookupKey] ?? []).sorted()
                where gloss != "allah" && !glueWords.contains(gloss) && seen.insert(gloss).inserted {
                    terms.append(gloss)
                }
            }
        }
        termsCache.setObject(TermsEntry(terms), forKey: key)
        return terms
    }

    /// ENGLISH query against Arabic with NO alignment data (hadith): spans of the Arabic tokens whose
    /// Quran-lexicon gloss carries a query word. Feed to `extraHighlightRanges` on the Arabic line.
    static func arabicSpansForEnglishQuery(_ query: String, arabicText: String) -> [NSRange] {
        guard !query.containsArabicLetters, !arabicText.isEmpty else { return [] }
        let key = "lex-e→a\u{0000}\(query)\u{0000}\(arabicText.hashValue)" as NSString
        if let cached = spansCache.object(forKey: key) { return cached.spans }
        guard let lexicon = lexiconIfReady(quranSnapshot: QuranData.shared.quran) else { return [] }

        let queryTokens = HighlightedSnippet.normalizeForSearchText(query, trimWhitespace: true)
            .split(separator: " ").map(String.init)
            .filter { $0.count >= 3 && !glueWords.contains($0) }
        guard !queryTokens.isEmpty else {
            spansCache.setObject(SpansEntry([]), forKey: key)
            return []
        }
        // "Allah" lights the words that ARE the Name, and no other: the lexicon lists it under every
        // word whose gloss the pack merged with His (شاء "Allah wills", رحمة "mercy of Allah").
        let asksForAllah = queryTokens.contains { wordMatches(query: $0, word: "allah") }

        var spans: [NSRange] = []
        let ns = arabicText as NSString
        for tokenRange in WordTokens.ranges(in: arabicText) {
            let folded = lookupFold(ns.substring(with: tokenRange))
            guard folded.count >= 2 else { continue }
            if namesAllah(folded) {
                if asksForAllah { spans.append(trimmedWordSpan(tokenRange, in: ns)) }
                continue
            }
            if lexiconNames(queryTokens, for: folded, in: lexicon) {
                // A hadith's word carries its punctuation and its direction marks ("بِالصَّلاَةِ،"):
                // the word is lit, the comma is not.
                spans.append(trimmedWordSpan(tokenRange, in: ns))
            }
        }
        spansCache.setObject(SpansEntry(spans), forKey: key)
        return spans
    }

    /// Whether the Quran-derived lexicon gives `folded` a gloss word one of `queryTokens` matches.
    /// "Allah" and glue words are no word's gloss here (`namedWords` has why).
    private static func lexiconNames(_ queryTokens: [String], for folded: String,
                                     in lexicon: [String: Set<String>]) -> Bool {
        var glossWords = Set<String>()
        // Enclitic-aware on the TEXT side too, so رحمته in a hadith reaches رحمة's entry.
        for lookupKey in lexiconKeys(of: folded) {
            glossWords.formUnion(lexicon[lookupKey] ?? [])
        }
        glossWords.remove("allah")
        glossWords.subtract(glueWords)
        return queryTokens.contains { asked in glossWords.contains { wordMatches(query: asked, word: $0) } }
    }

    // MARK: The hadith dictionary (learned from the hadith shelf's own two languages)

    private final class HadithSpansEntry: NSObject {
        let arabic: [NSRange]
        let narrator: [NSRange]
        let text: [NSRange]
        init(_ spans: (arabic: [NSRange], narrator: [NSRange], text: [NSRange])) {
            arabic = spans.arabic
            narrator = spans.narrator
            text = spans.text
        }
    }

    nonisolated(unsafe) private static let hadithSpansCache: NSCache<NSString, HadithSpansEntry> = {
        let c = NSCache<NSString, HadithSpansEntry>()
        c.countLimit = 2_000
        return c
    }()

    /// What a hadith row lights for `query` beyond the base highlighter's own match: its English
    /// words for an ARABIC query, its Arabic words for an ENGLISH one. The one entry point of
    /// `HadithRow`, as `quranSpans` is the ayah rows'.
    ///
    /// A hadith has no word-by-word gloss. Each word is looked up in the HADITH DICTIONARY
    /// (`HadithLexicon.bin`, built by `Scripts/build_hadith_lexicon.py` from the shelf's own Arabic
    /// and English: الوضوء is "ablution, wudu", عائشة "aisha"), and a word it has no entry for in the
    /// Quran-derived lexicon, which was the only source before and holds the Quran's vocabulary in
    /// the Quran's spelling. Per word, never both: the dictionary's pairs read right 63 times in 70
    /// by hand (2026-11-14), and the lexicon's words would only add their neighbours to them.
    static func hadithSpans(query: String, arabic: String, narrator: String, text: String)
    -> (arabic: [NSRange], narrator: [NSRange], text: [NSRange]) {
        let key = "h\u{0000}\(query)\u{0000}\(arabic.hashValue)\u{0000}\(narrator.hashValue)\u{0000}\(text.hashValue)" as NSString
        if let cached = hadithSpansCache.object(forKey: key) {
            return (cached.arabic, cached.narrator, cached.text)
        }
        let spans: (arabic: [NSRange], narrator: [NSRange], text: [NSRange])
        let askedLexicon: Bool
        if query.containsArabicLetters {
            let found = hadithTerms(forArabicQuery: query)
            askedLexicon = found.askedLexicon
            spans = found.terms.isEmpty
                ? ([], [], [])
                : ([], wordSpans(of: found.terms, in: narrator), wordSpans(of: found.terms, in: text))
        } else {
            let found = hadithArabicSpans(forEnglishQuery: query, in: arabic)
            askedLexicon = found.askedLexicon
            spans = (found.spans, [], [])
        }
        // The lexicon answers empty until it has loaded, and a row asked in that window must ask again.
        if !askedLexicon || lexiconIsLoaded {
            hadithSpansCache.setObject(HadithSpansEntry(spans), forKey: key)
        }
        return spans
    }

    /// The English words an ARABIC query names in a hadith, per typed word: the dictionary's entry,
    /// else the Quran-derived lexicon's.
    private static func hadithTerms(forArabicQuery query: String) -> (terms: [String], askedLexicon: Bool) {
        var terms: [String] = []
        var seen = Set<String>()
        var askedLexicon = false
        for word in lookupFold(query).split(separator: " ").map(String.init) where word.count >= 2 {
            let found: [String]
            if namesAllah(word) {
                found = ["allah"]
            } else if let entry = hadithWords(for: word) {
                found = entry
            } else {
                askedLexicon = true
                found = englishTermsForUnalignedArabicQuery(word)
            }
            for term in found where !glueWords.contains(term) && seen.insert(term).inserted {
                terms.append(term)
            }
        }
        return (terms, askedLexicon)
    }

    /// The Arabic words of a hadith an ENGLISH query names, per word of the text: by the dictionary's
    /// entry for it, else by the Quran-derived lexicon's. "Allah" lights the words that are the Name.
    private static func hadithArabicSpans(forEnglishQuery query: String, in arabic: String)
    -> (spans: [NSRange], askedLexicon: Bool) {
        guard !arabic.isEmpty else { return ([], false) }
        // A name in the books' spelling as well as the typed one: "huraira" names أبي هريرة like "hurayrah".
        let queryTokens = LatinSpelling.alternatives(of: HighlightedSnippet.normalizeForSearchText(query, trimWhitespace: true),
                                                     hyphensDropped: true)
            .flatMap { $0.split(separator: " ").map(String.init) }
            .filter { $0.count >= 3 && !glueWords.contains($0) }
        guard !queryTokens.isEmpty else { return ([], false) }
        let asksForAllah = queryTokens.contains { wordMatches(query: $0, word: "allah") }

        var spans: [NSRange] = []
        var askedLexicon = false
        var quranLexicon: [String: Set<String>]?
        let ns = arabic as NSString
        for tokenRange in WordTokens.ranges(in: arabic) {
            let folded = lookupFold(ns.substring(with: tokenRange))
            guard folded.count >= 2 else { continue }
            let named: Bool
            if namesAllah(folded) {
                named = asksForAllah
            } else if let words = hadithWords(for: folded) {
                named = queryTokens.contains { asked in
                    words.contains { $0 != "allah" && !glueWords.contains($0) && wordMatches(query: asked, word: $0) }
                }
            } else {
                if !askedLexicon {
                    askedLexicon = true
                    quranLexicon = lexiconIfReady(quranSnapshot: QuranData.shared.quran)
                }
                named = quranLexicon.map { lexiconNames(queryTokens, for: folded, in: $0) } ?? false
            }
            // A hadith's word carries its punctuation and its direction marks ("بِالصَّلاَةِ،"):
            // the word is lit, the comma is not.
            if named { spans.append(trimmedWordSpan(tokenRange, in: ns)) }
        }
        return (spans, askedLexicon)
    }

    /// The dictionary's English words for a folded hadith word, most likely first, or nil when it
    /// has no entry. The word is tried as written and then in each form `arabicMatchVariants` peels
    /// (a و or ف off the front, a pronoun off the end), every one with its article off, and the
    /// FIRST that is a key answers: كتاب is a key, so it is never read on as ك + تاب ("repented").
    private static func hadithWords(for folded: String) -> [String]? {
        guard let dictionary = hadithDictionary else { return nil }
        var tried = Set<String>()
        for variant in arabicMatchVariants(of: folded) {
            let key = hadithKey(variant)
            guard tried.insert(key).inserted else { continue }
            if let words = dictionary[key] { return words }
        }
        return nil
    }

    /// A folded word minus the article and what is written onto it, three letters left at least:
    /// the dictionary's key. `key_of` in `Scripts/build_hadith_lexicon.py` is this same rule.
    static func hadithKey(_ folded: String) -> String {
        for prefix in hadithArticlePrefixes where folded.hasPrefix(prefix) && folded.count - prefix.count >= 3 {
            return String(folded.dropFirst(prefix.count))
        }
        return folded
    }

    private static let hadithArticlePrefixes = [
        "وبال", "فبال", "وكال", "فكال", "وال", "فال", "بال", "كال", "ولل", "فلل", "لل", "ال",
    ]

    private static let hadithDictionaryMagic = 0x3158_4C48          // "HLX1"
    /// A set, not an equality: a builder that bumps the format is answered here on purpose, and
    /// until then the file is refused whole (`testTheHadithDictionaryIsInTheBundle` fails on that).
    private static let hadithDictionaryFormats: Set<Int> = [1]

    /// Decoded once, on first use, from whichever thread asks (a `static let` initialises once).
    private static let hadithDictionary: [String: [String]]? = {
        // Ships as HadithLexicon.bin.lzfse since 2026-11-23, unpacked in memory (under 1 ms).
        guard let url = ShippedFile.url("HadithLexicon", "bin", subdirectories: ["Data/Hadith", "Hadith", nil]),
              let data = ShippedFile.data(at: url) else { return nil }
        return decodeHadithDictionary(data)
    }()

    static var hasHadithDictionary: Bool { hadithDictionary != nil }

    /// [magic u32][format u32][key count u32], then per key [u16 key bytes][key][u8 word count] and
    /// per word [u8 word bytes][word]. Nil for anything else, a truncated file included.
    static func decodeHadithDictionary(_ data: Data) -> [String: [String]]? {
        data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> [String: [String]]? in
            guard let base = raw.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return nil }
            let count = raw.count
            var cursor = 0
            func u32() -> Int? {
                guard cursor + 4 <= count else { return nil }
                defer { cursor += 4 }
                return Int(base[cursor]) | Int(base[cursor + 1]) << 8
                    | Int(base[cursor + 2]) << 16 | Int(base[cursor + 3]) << 24
            }
            func string(_ length: Int) -> String? {
                guard cursor + length <= count else { return nil }
                defer { cursor += length }
                return String(decoding: UnsafeBufferPointer(start: base + cursor, count: length), as: UTF8.self)
            }
            guard u32() == hadithDictionaryMagic, let format = u32(), hadithDictionaryFormats.contains(format),
                  let keyCount = u32() else { return nil }
            var table: [String: [String]] = [:]
            // The count comes from the file: bounded by what the bytes can hold (a record is at
            // least 4 bytes), so a damaged file cannot reserve gigabytes first.
            table.reserveCapacity(min(keyCount, count / 4))
            for _ in 0..<keyCount {
                guard cursor + 2 <= count else { return nil }
                let keyLength = Int(base[cursor]) | Int(base[cursor + 1]) << 8
                cursor += 2
                guard let key = string(keyLength), cursor < count else { return nil }
                let wordCount = Int(base[cursor])
                cursor += 1
                var words: [String] = []
                words.reserveCapacity(wordCount)
                for _ in 0..<wordCount {
                    guard cursor < count else { return nil }
                    let wordLength = Int(base[cursor])
                    cursor += 1
                    guard let word = string(wordLength) else { return nil }
                    words.append(word)
                }
                table[key] = words
            }
            return cursor == count ? table : nil
        }
    }

    /// The gloss minus its "(...)" glue inserts, split to content words. "(is) the book" → ["book"].
    private static func contentWords(of gloss: String) -> [String] {
        var text = gloss
        while let open = text.firstIndex(of: "("), let close = text[open...].firstIndex(of: ")") {
            text.removeSubrange(open...close)
        }
        return text.foldingLatinDiacritics.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count >= 3 && !stopwords.contains($0) }
    }

    // MARK: Arabic morphology (per-ayah matching)

    /// One layer of enclitic pronoun / plural / verbal endings, longest first. Peeled only for MATCHING
    /// a query word against a token whose own gloss is then used - never on the lexicon build, where the
    /// same peel measurably drags a possessor's gloss in with the noun's. The plural morphemes (ون ين ات)
    /// and the verbal تم are what let الصبر meet ٱلصَّٰبِرِينَ and أخذ meet أَخَذتُم; every peel leaves ≥3 letters.
    private static let encliticSuffixes = [
        "كموها", "كموه", "هما", "كما", "كم", "كن", "هم", "هن", "ها", "نا",
        "ون", "ين", "ات", "تم", "وا", "ه", "ك", "ي",
    ]

    /// Every folded form a word should be comparable under: itself, its proclitic-peeled forms
    /// (و ف ب ل ك + ال - `lookupKeys`), and each of those with ONE enclitic layer peeled
    /// (صلاتهم → صلاته? no - صلاتهم → صلات; قالوا → قال). Minimum 3 letters survive any peel.
    static func arabicMatchVariants(of folded: String) -> [String] {
        var out: [String] = []
        var seen = Set<String>()
        func add(_ candidate: String) {
            guard candidate.count >= 2, seen.insert(candidate).inserted else { return }
            out.append(candidate)
        }
        func addWithTaTwins(_ candidate: String) {
            add(candidate)
            // The taa marbuta reappears as a plain taa before a suffix (صلاتهم = صلاة + هم), and the
            // feminine past verb ends in a plain taa (ضاقت = ضاق + ت) - keep the stripped form and
            // the ة-restored twin so any of the three spellings meets the query. The twin is spelled
            // the way the search fold spells a taa marbuta, with a ه: every word here is folded, and
            // a twin ending in a real ة could never equal one.
            if candidate.hasSuffix("ت"), candidate.count - 1 >= 3 {
                let stripped = String(candidate.dropLast())
                add(stripped)
                add(stripped + "ه")
            }
        }
        for base in lookupKeys(for: folded) {
            addWithTaTwins(base)
            for suffix in encliticSuffixes
            where base.hasSuffix(suffix) && base.count - suffix.count >= 3 {
                addWithTaTwins(String(base.dropLast(suffix.count)))
                break   // longest suffix only - one layer
            }
        }
        return out
    }

    /// The word minus its long vowel letters (ا و ي) - the loosest comparable form, only trusted at
    /// ≥3 letters so short roots can't collide (قوم/قيم both skeleton to قم and are correctly refused).
    private static func vowelSkeleton(_ word: String) -> String {
        word.filter { $0 != "ا" && $0 != "و" && $0 != "ي" && $0 != "ى" }
    }

    /// Whether two folded Arabic words are the same word for highlighting purposes: any variant pair
    /// equal, a ≥4-letter prefix of the other, equal once alef-stripped (الرحمن/الرحمان), or equal on
    /// the ≥3-letter vowel skeleton (قلب/قلوب, يعلمون/تعلمون stays apart on its lead letter).
    static func arabicWordsMatch(_ a: String, _ b: String) -> Bool {
        let variantsA = arabicMatchVariants(of: a)
        let variantsB = arabicMatchVariants(of: b)
        for va in variantsA {
            for vb in variantsB {
                if va == vb { return true }
                if va.count >= 4, vb.hasPrefix(va) { return true }
                if vb.count >= 4, va.hasPrefix(vb) { return true }
                let alefA = va.filter { $0 != "ا" }
                let alefB = vb.filter { $0 != "ا" }
                if alefA.count >= 3, alefA == alefB { return true }
                let skeletonA = vowelSkeleton(va)
                let skeletonB = vowelSkeleton(vb)
                if skeletonA.count >= 3, skeletonA == skeletonB { return true }
            }
        }
        return false
    }

    // MARK: English morphology

    /// One layer of English inflection, longest first, with a ≥3-letter stem guard - enough for the
    /// gloss↔translation drift that actually occurs (believe/believers, mercy/mercies, pray/prayers).
    private static func englishStem(_ word: String) -> String {
        for suffix in ["ingly", "fully", "ings", "ers", "ies", "ing", "est", "ed", "er", "ly", "es", "s"]
        where word.hasSuffix(suffix) && word.count - suffix.count >= 3 {
            var stem = String(word.dropLast(suffix.count))
            // "mercies" → "merc" + trailing i-restore → "mercy"; "carried" → "carri" → "carry".
            if stem.hasSuffix("i") { stem = String(stem.dropLast()) + "y" }
            return stem
        }
        return word
    }

    /// Word-to-word tolerance: equal, the word running on past the query (≥3), the same after one
    /// inflection layer, or a shared stem long enough to be the same word family ("mercy" →
    /// "merciful"). `query` is what is looked for (a typed word, a gloss word), `word` what the text
    /// or the gloss holds.
    private static func wordMatches(query: String, word: String) -> Bool {
        if pairMatches(query, word) { return true }
        let stemmedQuery = englishStem(query)
        let stemmedWord = englishStem(word)
        if (stemmedQuery != query || stemmedWord != word), pairMatches(stemmedQuery, stemmedWord) {
            return true
        }
        return false
    }

    /// NOT symmetric. The word may run on past the term: a query typed halfway ("merc" in "mercy"),
    /// a base under its derived form ("pray" in "prayer"). The other way round, a short word that
    /// merely begins the term, counts only across an inflectional ending ("use" for "used"): read
    /// both ways, as it was, "themselves" lit every "the" of a translation, "Allah" every "all" and
    /// "forgiving" every "for" (5.4% of the lit Quran rows, 2026-11-14).
    private static func pairMatches(_ term: String, _ word: String) -> Bool {
        if term == word { return true }
        if term.count >= 3, word.hasPrefix(term) { return true }
        if word.count >= 3, term.hasPrefix(word),
           inflectionTails.contains(String(term.dropFirst(word.count))) { return true }
        guard term.count >= 4, word.count >= 4 else { return false }
        let common = zip(term, word).prefix(while: { $0.0 == $0.1 }).count
        return common >= max(4, min(term.count, word.count) - 2)
    }

    /// The token span minus leading/trailing punctuation, so a highlight on "ease," stops at the "e".
    private static func trimmedWordSpan(_ span: NSRange, in ns: NSString) -> NSRange {
        var start = span.location
        var end = span.location + span.length
        let alnum = CharacterSet.alphanumerics
        while start < end {
            guard let scalar = Unicode.Scalar(ns.character(at: start)), !alnum.contains(scalar) else { break }
            start += 1
        }
        while end > start {
            guard let scalar = Unicode.Scalar(ns.character(at: end - 1)), !alnum.contains(scalar) else { break }
            end -= 1
        }
        return NSRange(location: start, length: end - start)
    }
}

// MARK: - Ink bleed

/// A box around an Arabic `UITextView` that lets its ink overhang the text column.
///
/// The Quranic faces draw ink past a glyph's advance box: in KFGQPC HAFS the small ṣād of a hamzat
/// wasl (ٱ) reaches about 1pt per 40pt of size to the RIGHT of the alif, and a line-final kasra or
/// tanween up to 2.7pt to the LEFT (measured with CoreText, 2026-10-21). A line's first glyph sits
/// flush at the container's right edge and a justified page line's last glyph at its left, so that
/// ink falls outside the container - and a `UITextView` rasterises its text in a surface exactly its
/// own size. `clipsToBounds = false` frees SUBVIEWS, never the view's own drawing, which is why the
/// list rows, the ayah sheets and the mushaf page all sliced the wasla's mark off (Abu, 2026-10-21:
/// "some letters get cut off in list and page and menu ... look at hamzatul wasl its broken").
///
/// So the text view is made `bleed` wider than its column on each side, with container insets of the
/// same size: every line fragment keeps exactly the geometry it had (the fitter's line breaks, the
/// justification, the tap hit-testing, which already subtracts `textContainerInset`), and the overhang
/// lands inside the view's own surface. This host is the column: the frame SwiftUI or the page's
/// scroll view lays out, and the box a touch has to be inside, since a point outside a view's bounds
/// never hit-tests into its subviews. The text view hangs out of it by `bleed` on both sides (and by
/// `verticalBleed` above and below), as drawing only.
final class ArabicInkBleedHost: UIView {
    /// The faces' largest measured overhang is about 7% of the point size (the left side), and the
    /// reader's largest Arabic is 75pt (the sheet card tops out near 80): 12pt covers every size with
    /// room to spare, and matches the page's horizontal `textPadding` and the list rows' wash outset,
    /// so the ink never reaches past the paint those already reserve.
    static let bleed: CGFloat = 12

    /// How far the text view also hangs above and below the column. The list rows and the sheets keep
    /// the face's whole line box, whose air already holds the tallest mark stack, and need none. The
    /// fitted mushaf page squeezes its line box to 0.90 of that (`MushafPageComposer.lineBoxScale`), so
    /// its first line's tallest marks rise above the column: the ۖ over ٱلصِّدِّيقُونَ reaches 1.7pt past
    /// the box at 60pt, and at the top of its page (57:19) it lost the top of its ṣād (Abu, 2026-10-27:
    /// "the sillee is cut off"). The page asks for `bleed` here, which covers its last line's
    /// descenders the same way.
    let verticalBleed: CGFloat

    let textView: UITextView

    /// Keep the text container's height unbounded through frame changes (see `layoutSubviews`). The
    /// word-tappable runs ask for it; the mushaf page sizes its container to the page on purpose.
    /// Those runs' own container (`OwnedTextContainer`) refuses the resync in the first place, so for
    /// them this is the guard that would catch a text view handed in on a plain container.
    let keepsContainerOpen: Bool

    init(textView: UITextView, verticalBleed: CGFloat = 0, keepsContainerOpen: Bool = false) {
        self.textView = textView
        self.verticalBleed = verticalBleed
        self.keepsContainerOpen = keepsContainerOpen
        super.init(frame: .zero)
        clipsToBounds = false
        backgroundColor = .clear
        textView.textContainerInset = UIEdgeInsets(top: verticalBleed, left: Self.bleed,
                                                   bottom: verticalBleed, right: Self.bleed)
        addSubview(textView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// The text view's frame for a host box: the box, plus the bleed on each side.
    func textFrame(in bounds: CGRect) -> CGRect { bounds.insetBy(dx: -Self.bleed, dy: -verticalBleed) }

    override func layoutSubviews() {
        super.layoutSubviews()
        let target = textFrame(in: bounds)
        // Same box, left alone. A non-scrolling text view resyncs its container to any frame change,
        // and a container resize throws the whole typesetting away (see `MushafPageTextView`), so
        // SwiftUI's pixel rounding of the same box must not count as a change.
        let current = textView.frame
        if abs(current.minX - target.minX) > 0.5 || abs(current.minY - target.minY) > 0.5
            || abs(current.width - target.width) > 0.5 || abs(current.height - target.height) > 0.5 {
            textView.frame = target
        }
        // That resync also sets the container's HEIGHT to the frame's. The run measures itself with an
        // open container, so only the width is the layout's business: a frame that GROWS (the ayah
        // card's size stepper animates its height up through every in-between value) was typeset into
        // the shorter container, and its last line, dropped there, never came back once the container
        // caught up. 58:2 at 115% lost "لَعَفُوٌّ غَفُورٌ" under an empty band of the right height (Abu,
        // 2026-10-28; logged: container 217pt, used rect still 163pt). Reopened, nothing is dropped.
        if keepsContainerOpen, textView.textContainer.size.height < .greatestFiniteMagnitude {
            textView.textContainer.size.height = .greatestFiniteMagnitude
        }
    }
}

// MARK: - The reader's word-tappable Arabic

/// A text container whose size only its owner sets.
///
/// A non-scrolling `UITextView` writes its own geometry into its container: its frame's height on
/// every frame change, and whatever size it is being measured at. Each write that moves the size
/// throws the whole typesetting away and runs it again on the spot, so a reader row typeset its ayah
/// THREE times while it was being built: when the text was set, when SwiftUI measured the view (the
/// container was sized to a view that had no frame yet), and when the frame landed and
/// `ArabicInkBleedHost` reopened the height the resync had just closed. Measured 2026-11-13 over a
/// scroll of al-Baqarah: 213 of the main thread's 1,948 busy profiler samples were that typesetting,
/// 151 of them the two repeats, and all three ran in the one frame that built the row, which is the
/// frame a long ayah dropped.
///
/// The run's column is `ownedSize`: the width the row measured, and no height limit. Nothing else
/// moves it, so the text is typeset once and every later question (its height, a tap's word, the
/// drawing) reads that one layout.
final class OwnedTextContainer: NSTextContainer {
    var ownedSize: CGSize {
        didSet {
            guard ownedSize != oldValue else { return }
            isOwnerWrite = true
            size = ownedSize
            isOwnerWrite = false
        }
    }
    private var isOwnerWrite = false

    init(ownedSize: CGSize) {
        self.ownedSize = ownedSize
        super.init(size: ownedSize)
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var size: CGSize {
        get { super.size }
        set { if isOwnerWrite { super.size = newValue } }
    }
}

/// The preferred half of the ayah number rule for a run TextKit breaks by itself (the tappable list
/// text, the ayah preview cards): "try ur best to always squeeze it to one line" (Abu, 2026-11-30).
///
/// The glue (`AyahNumberGlue`) already keeps a number from opening a line: the ayah's last word goes
/// down with it. Where that pair would open a line, and the gaps of the line above can give enough
/// (each keeps `AyahNumberGlue.squeezeFloor` of its font's space), the line above is tightened and
/// the pair stays on it: an ayah that fits one line bar its number stays ONE line. Where the gaps
/// cannot give that much the pair stays below, which is the rule's other half.
///
/// The widths are measured, the result is checked against the real layout, and a line that still
/// will not hold the pair gets its natural gaps back.
enum AyahNumberSqueeze {
    static func apply(to storage: NSTextStorage, manager: NSLayoutManager, container: NSTextContainer) {
        let width = container.size.width - 2 * container.lineFragmentPadding
        guard width > 1, storage.length > 0 else { return }
        let string = storage.string as NSString
        // Nothing to hold together without a glued number in the run.
        guard string.range(of: AyahNumberGlue.tracked).location != NSNotFound else { return }

        var spaceAdvances: [UIFont: CGFloat] = [:]
        func spaceAdvance(at index: Int) -> CGFloat {
            let font = (storage.attribute(.font, at: index, effectiveRange: nil) as? UIFont)
                ?? UIFont.systemFont(ofSize: UIFont.systemFontSize)
            if let cached = spaceAdvances[font] { return cached }
            let advance = (" " as NSString).size(withAttributes: [.font: font]).width
            spaceAdvances[font] = advance
            return advance
        }
        /// The character range of each laid-out line.
        func lines() -> [NSRange] {
            manager.ensureLayout(for: container)
            var out: [NSRange] = []
            var glyph = 0
            while glyph < manager.numberOfGlyphs {
                var lineGlyphs = NSRange()
                manager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: &lineGlyphs)
                out.append(manager.characterRange(forGlyphRange: lineGlyphs, actualGlyphRange: nil))
                glyph = NSMaxRange(lineGlyphs)
            }
            return out
        }

        // Lines already settled (tightened, or found unable to give enough) are not looked at again.
        var settledUpTo = 0
        // A run carries a number per ayah; a preview card rarely holds more than a handful.
        for _ in 0..<12 {
            let laidOut = lines()
            var acted = false
            for index in laidOut.indices.dropFirst() {
                let line = laidOut[index]
                let above = laidOut[index - 1]
                guard above.location >= settledUpTo, line.location > 0,
                      string.character(at: line.location - 1) == 0x20 else { continue }
                // The token opening this line, up to the next space a line could break at: an
                // ayah's last word glued to its number?
                var tokenEnd = line.location
                var glued = false
                while tokenEnd < string.length {
                    let unit = string.character(at: tokenEnd)
                    if unit == 0x0A || unit == 0x2028 || AyahNumberGlue.isBreakableSpace(string, at: tokenEnd) { break }
                    if unit == AyahNumberGlue.joiner { glued = true }
                    tokenEnd += 1
                }
                guard glued else { continue }
                settledUpTo = line.location

                // The line as it would be with the pair on it: the line above (its break space
                // becomes an inner gap) plus the pair, the glue's own space included.
                let joined = NSRange(location: above.location, length: tokenEnd - above.location)
                let gaps = (joined.location..<NSMaxRange(joined)).filter { string.character(at: $0) == 0x20 }
                guard !gaps.isEmpty else { continue }
                let natural = storage.attributedSubstring(from: joined).size().width
                let budget = gaps.reduce(CGFloat(0)) { $0 + spaceAdvance(at: $1) * (1 - AyahNumberGlue.squeezeFloor) }
                let before = gaps.map { (storage.attribute(.tracking, at: $0, effectiveRange: nil) as? CGFloat) ?? 0 }
                func write(_ perGap: CGFloat?) {
                    storage.beginEditing()
                    for (offset, gap) in gaps.enumerated() {
                        let range = NSRange(location: gap, length: 1)
                        let value = before[offset] - (perGap ?? 0)
                        if value == 0 { storage.removeAttribute(.tracking, range: range) }
                        else { storage.addAttribute(.tracking, value: value, range: range) }
                    }
                    storage.endEditing()
                }
                // What the line has to lose, with a little to spare; a run lays out a touch wider in
                // context than it measures alone, so a refusal earns a firmer try.
                var need = max(natural - width, 0) + 1.5
                var held = false
                for _ in 0..<3 where need <= budget {
                    write(need / CGFloat(gaps.count))
                    held = lines().contains { $0.location == above.location && NSMaxRange($0) >= tokenEnd }
                    if held { break }
                    need += 2.5
                }
                if !held { write(nil) }
                acted = true
                break   // the layout changed (or was restored): read the lines afresh
            }
            if !acted { return }
        }
    }
}

/// The ayah's Arabic, rendered through TextKit so one word can be hit-tested and lit.
///
/// A SwiftUI `Text` cannot do this: it has no way to ask "which word is under this point". The mushaf
/// page reader already solved the same problem the same way (`MushafPageTextView`), and this is the
/// per-row twin of it - including the explicit container width, without which a non-scrolling
/// `UITextView` lays the whole ayah out on one infinitely-wide line.
struct WordByWordTextView: UIViewRepresentable {
    let attributed: NSAttributedString
    let wordRanges: [NSRange]
    let width: CGFloat
    /// The word whose meaning is showing, lit in the accent.
    var selectedWord: Int?
    /// The word being recited (WordHighlight.swift), lit a shade stronger. Moves a few times a second
    /// while an ayah plays: re-lit in place on the text storage, never through a relayout.
    var playingWord: Int? = nil
    var highlightColor: Color
    /// Taps that open a word - two in the reader rows, one on the ayah preview cards (see `WordByWordText`).
    var tapsRequired: Int = 2
    /// Press-and-drag selection of the run (UIKit's own: the loupe, the handles, Copy / Look Up on
    /// exactly that range), the way the word card's hero word selects. The ayah preview cards ask
    /// for it (Abu, 2026-10-22); the reader rows keep it off, their rows own the long press.
    var selectable: Bool = false
    let onTapWord: (Int) -> Void

    func makeUIView(context: Context) -> ArabicInkBleedHost {
        // The run's own TextKit 1 stack, for the container nothing but this view resizes
        // (`OwnedTextContainer`). The text view takes its storage and layout manager from the
        // container it is given, as the mushaf page's does.
        let storage = NSTextStorage()
        let manager = NSLayoutManager()
        let container = OwnedTextContainer(ownedSize: CGSize(width: width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        // NSLayoutManager does not retain its NSTextStorage; the coordinator lives as long as the view.
        context.coordinator.textStorage = storage
        let view = UITextView(frame: .zero, textContainer: container)
        view.isEditable = false
        view.isSelectable = selectable
        view.isScrollEnabled = false
        // `clipsToBounds` frees SUBVIEWS only; the text is the view's own drawing, rasterised within its
        // bounds whatever this says. The ink that overhangs a glyph's advance (a line-initial alif
        // wasla's ṣād, a line-final mark) therefore needs the view to be WIDER than its column, which is
        // what `ArabicInkBleedHost` does - with the container insets that keep every line in place.
        view.clipsToBounds = false
        view.backgroundColor = .clear
        view.adjustsFontForContentSizeCategory = false
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        // TWO taps open a word, in list mode as in page mode (Abu, 2026-09-04: a single tap kept
        // opening cards by accident). The row's own single tap is not made to wait for this one,
        // so marking an ayah stays instant; a double tap marks it twice (a visual no-op) and then
        // opens the card, the same trade page mode makes (see `onDoubleTapWord`). The ayah preview
        // cards ask for ONE tap instead (Abu, 2026-09-05): there is no row tap to collide with.
        tap.numberOfTapsRequired = max(1, tapsRequired)
        // The coordinator needs the view before the recognizer can hit-test against it.
        context.coordinator.textView = view
        tap.delegate = context.coordinator
        view.addGestureRecognizer(tap)
        return ArabicInkBleedHost(textView: view, keepsContainerOpen: true)
    }

    func updateUIView(_ host: ArabicInkBleedHost, context: Context) {
        let view = host.textView
        context.coordinator.wordRanges = wordRanges
        context.coordinator.onTapWord = onTapWord

        // Reassigning `attributedText` is a full TextKit relayout, and this view's parent re-renders on
        // every settings/playback change - so only when something visible actually changed. The comparison
        // must be FULL attributed equality (attributes included), not a characters-only key: a font-size,
        // font-face, or tajweed/accent recolor keeps the exact same characters, and the old string-hash key
        // swallowed those - every VISIBLE ayah stayed on its old font until it scrolled off screen and was
        // rebuilt through `makeUIView` ("only the rows I can't see change" - user report). `isEqual(to:)`
        // still skips the relayout when a playback tick re-renders the parent with identical content.
        let litUnchanged = context.coordinator.lastSelectedWord == (selectedWord ?? -1)
            && context.coordinator.lastPlayingWord == (playingWord ?? -1)
        let textUnchanged: Bool = {
            guard context.coordinator.lastWidth == width, let last = context.coordinator.lastAttributed else { return false }
            return last === attributed || last.isEqual(to: attributed)
        }()
        if textUnchanged, litUnchanged { return }
        context.coordinator.lastSelectedWord = selectedWord ?? -1
        context.coordinator.lastPlayingWord = playingWord ?? -1
        if textUnchanged {
            // Only the lit words moved (a recitation tick, a word card opening): repaint the washes on
            // the storage in place. A background attribute invalidates display, not layout, so the
            // run keeps its lines and the tick costs no typesetting.
            relight(view.textStorage)
            return
        }
        context.coordinator.lastAttributed = attributed
        context.coordinator.lastWidth = width

        (view.textContainer as? OwnedTextContainer)?.ownedSize = CGSize(width: width, height: .greatestFiniteMagnitude)
        view.attributedText = lit(attributed)
        // An ayah whose number would take its last word down to a line of their own is tightened
        // onto the line above when its gaps can give that much. Costs nothing on the rows it does
        // not apply to: the layout it reads is the one `sizeThatFits` asks for a moment later.
        AyahNumberSqueeze.apply(to: view.textStorage, manager: view.layoutManager, container: view.textContainer)
        view.invalidateIntrinsicContentSize()
    }

    /// SwiftUI sizes a representable from `sizeThatFits`, and a `UITextView`'s own answer is its
    /// CURRENT bounds' fitting size - one line, before it has ever been given the real width. Answer
    /// with the text's laid-out height at the row width instead, or every ayah rendered through this
    /// view clips to its first line.
    ///
    /// Never wider than the room offered, though. `WordByWordText` learns `width` by measuring THIS
    /// view, so answering with `width` whatever the proposal made that measurement circular: once
    /// `width` was wider than its container, the view still claimed it, measured wide, and kept the
    /// stale value alive. Rotating the ayah actions sheet back to portrait left the whole sheet laid
    /// out at the landscape width (2026-10-09), because the claimed 768pt forced every stack around it
    /// that wide. Taking the offer breaks the loop: the view measures narrow, `width` follows, and
    /// TextKit relays out on the next pass. Growth never needed this (the flexible frame around the
    /// view takes a wider offer by itself); see `WordByWordWidthTests`.
    @available(iOS 16.0, *)
    func sizeThatFits(_ proposal: ProposedViewSize, uiView host: ArabicInkBleedHost, context: Context) -> CGSize? {
        guard width > 0 else { return nil }
        let offered = proposal.width.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        let fitWidth = min(width, offered ?? width)
        let view = host.textView
        guard let container = view.textContainer as? OwnedTextContainer else {
            // The text view is the column plus its bleed on each side, and its answer subtracts the
            // insets that make up that bleed - so it is asked the width it will actually have.
            let fitting = view.sizeThatFits(
                CGSize(width: fitWidth + 2 * ArabicInkBleedHost.bleed, height: .greatestFiniteMagnitude)
            )
            return CGSize(width: fitWidth, height: ceil(fitting.height))
        }
        // The height of the layout the run already has, which is what the text view's own
        // `sizeThatFits` answers (used rect plus insets) without resizing the container to ask. A
        // narrower offer than the run's column (the rotation above) is measured in a column of that
        // width and put back: `width` follows a pass later and typesets it for good.
        let column = container.ownedSize
        let narrowed = abs(column.width - fitWidth) > 0.01
        if narrowed { container.ownedSize = CGSize(width: fitWidth, height: .greatestFiniteMagnitude) }
        view.layoutManager.ensureLayout(for: container)
        let used = view.layoutManager.usedRect(for: container)
        if narrowed { container.ownedSize = column }
        let insets = view.textContainerInset
        return CGSize(width: fitWidth, height: ceil(used.maxY + insets.top + insets.bottom))
    }

    /// The selected word's accent wash, painted on top rather than composed in: a background attribute
    /// changes no layout, so lighting a word re-measures nothing.
    private func lit(_ text: NSAttributedString) -> NSAttributedString {
        let washes = washes(length: text.length)
        guard !washes.isEmpty else { return text }
        let mutable = NSMutableAttributedString(attributedString: text)
        for (range, color) in washes {
            mutable.addAttribute(.backgroundColor, value: color, range: range)
        }
        return mutable
    }

    /// The selected word's wash and the recited word's (stronger, and on top when they coincide).
    private func washes(length: Int) -> [(NSRange, UIColor)] {
        var out: [(NSRange, UIColor)] = []
        if let selectedWord, wordRanges.indices.contains(selectedWord),
           NSMaxRange(wordRanges[selectedWord]) <= length {
            out.append((wordRanges[selectedWord], UIColor(highlightColor).withAlphaComponent(0.22)))
        }
        if let playingWord, wordRanges.indices.contains(playingWord),
           NSMaxRange(wordRanges[playingWord]) <= length {
            out.append((wordRanges[playingWord], UIColor(highlightColor).withAlphaComponent(0.34)))
        }
        return out
    }

    /// Repaints the washes on the live storage: every background cleared, then the current ones set.
    /// The run's own attributes carry no background (search and the name of Allah are foreground
    /// colors), so clearing them all is exactly undoing the last `lit`.
    private func relight(_ storage: NSTextStorage) {
        let whole = NSRange(location: 0, length: storage.length)
        storage.beginEditing()
        storage.removeAttribute(.backgroundColor, range: whole)
        for (range, color) in washes(length: storage.length) {
            storage.addAttribute(.backgroundColor, value: color, range: range)
        }
        storage.endEditing()
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        weak var textView: UITextView?
        /// The run's storage, kept alive here (see `makeUIView`).
        var textStorage: NSTextStorage?
        var wordRanges: [NSRange] = []
        var onTapWord: ((Int) -> Void)?
        /// The last content actually assigned to the view, for the update guard above. The un-lit
        /// original (not the `lit(_:)` copy), so selection changes compare against the right base.
        var lastAttributed: NSAttributedString?
        var lastSelectedWord = -1
        var lastPlayingWord = -1
        var lastWidth: CGFloat = 0

        @objc func handleTap(_ gesture: UITapGestureRecognizer) {
            guard let word = word(at: gesture.location(in: textView)) else { return }
            onTapWord?(word)
        }

        /// Which word is under `point`, or nil when the point isn't on one.
        private func word(at point: CGPoint) -> Int? {
            guard let textView, !wordRanges.isEmpty else { return nil }
            var location = point
            location.x -= textView.textContainerInset.left
            location.y -= textView.textContainerInset.top

            let layoutManager = textView.layoutManager
            let container = textView.textContainer
            let glyphIndex = layoutManager.glyphIndex(for: location, in: container)
            // `glyphIndex(for:)` returns the NEAREST glyph, so a tap in the empty run at the end of a
            // line would otherwise "hit" the last word on it. And the glyph's bounding rect spans the
            // whole LINE FRAGMENT, whose generous Arabic leading meant taps in the air between lines
            // still opened the word card ("a little too easy to tap" - user report). Accept only the
            // word's actual text band: the glyph's font line height, centered in its fragment.
            let bounds = layoutManager.boundingRect(
                forGlyphRange: NSRange(location: glyphIndex, length: 1),
                in: container
            )
            let charIndex = layoutManager.characterIndexForGlyph(at: glyphIndex)
            let glyphFont = (charIndex < textView.textStorage.length
                ? textView.textStorage.attribute(.font, at: charIndex, effectiveRange: nil) as? UIFont
                : nil) ?? textView.font
            let bandHeight = min(bounds.height, (glyphFont?.lineHeight ?? bounds.height) * 1.15)
            let band = CGRect(
                x: bounds.minX - 2,
                y: bounds.midY - bandHeight / 2,
                width: bounds.width + 4,
                height: bandHeight
            )
            guard band.contains(location) else { return nil }

            return WordTokens.index(of: charIndex, in: wordRanges)
        }

        /// Only claim taps that land ON a word. A tap anywhere else in the text block - the gaps at the
        /// end of a line, the margins - never begins, so it falls through to the row's own tap and still
        /// toggles the ayah highlight the way it does with this mode off.
        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            word(at: gestureRecognizer.location(in: textView)) != nil
        }

        /// The row's single tap is NOT made to wait for this double tap: with the recognizer at two
        /// taps, forcing the ancestor's tap to wait for it would delay every ayah mark by the
        /// double-tap timeout. So a double tap on a word marks the ayah twice (no visible change)
        /// and then opens the card, exactly as page mode's double tap does.
        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            false
        }
    }
}

/// One ayah's share of a `WordByWordText` run: its display text, its tajweed paint, its glosses and its
/// trailing number ornament. A reader row passes one; the ayah preview cards (page actions sheet, tafsir
/// sheet) pass one per ayah of a group, laid out as ONE continuous run with inline markers - the mushaf's
/// shape - and every word of every segment stays tappable.
struct WordByWordSegment {
    /// What the reader is showing - already clean-mode / dots-mode processed.
    let displayText: String
    /// Tajweed-colored version of `displayText`, when tajweed colors are on.
    let preStyled: AttributedString?
    let ayahNumberArabic: String
    let glosses: [String]
    /// Non-Hafs riwayat have no gloss pack, but their words still open the riwayah word card -
    /// every LETTERED token is tappable regardless of `glosses` (ornament-only tokens stay silent).
    var alwaysTappable: Bool = false
    /// "Highlight Allah" for this ayah: the app setting, or the ayah's own pin
    /// (`AyahDisplayOverride`) - and always OFF while a sheet's preview card is in plain text.
    ///
    /// NO DEFAULT, deliberately: it used to default to `true`, so any future segment built without
    /// passing the flag would have painted the name red even in plain text, which is exactly the
    /// bug plain text exists to prevent. Making it required means the compiler asks the question.
    var highlightAllahNames: Bool
    /// The active search term's matches (UTF-16 ranges into `displayText`), painted in the accent.
    /// Non-empty puts the run into its search look: the plain text under the accent spans, tajweed
    /// standing down exactly as it does in `HighlightedSnippet` - so a searched row keeps THIS
    /// renderer (and its geometry) instead of swapping to the one-Text snippet and back.
    var highlightRanges: [NSRange] = []
    /// `displayText` is Beginner Mode's letter-spaced copy: its words are found by
    /// `WordTokens.ranges(in:beginnerSpaced:)`, so word N is still the gloss's word N.
    var beginnerSpacing: Bool = false
}

/// A word of a `WordByWordText` run: which segment (ayah) and which token of it.
struct WordByWordRef: Hashable {
    let segment: Int
    let index: Int
}

/// Builds the attributed ayah run (tajweed colors, the name الله, the trailing ayah ornaments) and hands it
/// to the text view above. Kept separate so the representable stays a dumb renderer.
struct WordByWordText: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let segments: [WordByWordSegment]
    let fontName: String?
    let fontSize: CGFloat
    /// Taps that open a word: TWO in the reader rows (Abu, 2026-09-04: single taps opened cards by
    /// accident), ONE on the ayah preview cards (Abu, 2026-09-05: the card is there to be touched).
    var tapsRequired: Int = 2
    /// Press-and-drag selection of the run (see `WordByWordTextView.selectable`).
    var selectable: Bool = false
    /// The word currently showing its card, lit in the accent.
    let selectedWord: WordByWordRef?
    /// The word being recited (WordHighlight.swift), lit a shade stronger.
    var playingWord: WordByWordRef? = nil
    let onSelectWord: (WordByWordRef) -> Void

    /// The single-ayah form the reader rows use.
    init(displayText: String, preStyled: AttributedString?, fontName: String?, fontSize: CGFloat,
         ayahNumberArabic: String, glosses: [String], alwaysTappable: Bool = false,
         highlightAllahNames: Bool, highlightRanges: [NSRange] = [], beginnerSpacing: Bool = false,
         tapsRequired: Int = 2,
         selectedWord: Int?, playingWord: Int? = nil, onSelectWord: @escaping (Int) -> Void) {
        self.segments = [WordByWordSegment(
            displayText: displayText, preStyled: preStyled, ayahNumberArabic: ayahNumberArabic,
            glosses: glosses, alwaysTappable: alwaysTappable, highlightAllahNames: highlightAllahNames,
            highlightRanges: highlightRanges, beginnerSpacing: beginnerSpacing
        )]
        self.fontName = fontName
        self.fontSize = fontSize
        self.tapsRequired = tapsRequired
        self.selectedWord = selectedWord.map { WordByWordRef(segment: 0, index: $0) }
        self.playingWord = playingWord.map { WordByWordRef(segment: 0, index: $0) }
        self.onSelectWord = { onSelectWord($0.index) }
    }

    /// The multi-ayah form the preview cards use.
    init(segments: [WordByWordSegment], fontName: String?, fontSize: CGFloat, tapsRequired: Int = 2,
         selectable: Bool = false,
         selectedWord: WordByWordRef?, playingWord: WordByWordRef? = nil,
         onSelectWord: @escaping (WordByWordRef) -> Void) {
        self.segments = segments
        self.fontName = fontName
        self.fontSize = fontSize
        self.tapsRequired = tapsRequired
        self.selectable = selectable
        self.selectedWord = selectedWord
        self.playingWord = playingWord
        self.onSelectWord = onSelectWord
    }

    /// The reader's content width. Seeded from the last measurement so only the very first row of a
    /// session has to wait for a layout pass to know it.
    ///
    /// The seed is keyed to the INTERFACE WIDTH it was measured at (Abu, 2026-10-07: "going from
    /// horizontal to vertical or vice versa ruins list"). `@State` is initialised once per row, so a
    /// plain static seed handed every row rebuilt after a rotation the width from the PREVIOUS
    /// orientation - 695pt of landscape text laid out inside a ~362pt portrait card. TextKit duly
    /// typeset to 695, and because nothing above this view clips (its own drawing fills its bounds
    /// whatever `clipsToBounds` says) the overflow PAINTED outside the card: both the Arabic and the English
    /// ran off each side of the row, and the List could be scrolled sideways. The preference below
    /// does correct the width a pass later, but a row that was reused rather than re-measured never
    /// got that pass and stayed wrong until it was scrolled off screen and rebuilt.
    ///
    /// Keying the seed means a rotation simply misses the cache and the row waits one layout pass for
    /// its real width, which is what the un-seeded path already does and is invisible in practice.
    @State private var width: CGFloat = WordByWordText.seedWidth()

    /// The last measured content width, together with the interface width it was measured at. Only
    /// reused while the interface is still that wide - see `width`.
    private static var lastMeasured: (interface: CGFloat, content: CGFloat) = (0, 0)

    /// The current interface width, which changes on every rotation. Read on the main actor only.
    /// The WINDOW's width. NOT `screen.bounds.width`: the screen's bounds are the physical panel and
    /// stay 402pt through a rotation on a phone, so anything keyed to them is a silent no-op.
    private static var interfaceWidth: CGFloat {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }?
            .bounds.width ?? 0
    }

    private static func seedWidth() -> CGFloat {
        let current = interfaceWidth
        guard current > 0, lastMeasured.interface == current else { return 0 }
        return lastMeasured.content
    }

    /// Where every segment's tokens sit in the concatenated run: `wordRanges` are UTF-16 ranges into the
    /// string `buildAttributedText` assembles (each segment's text, then " marker", then a joining space
    /// before the next), and `segmentStarts[i]` is the index of segment i's first token in it.
    private struct RunLayout {
        var wordRanges: [NSRange] = []
        var segmentStarts: [Int] = []
    }

    private var runLayout: RunLayout {
        var layout = RunLayout()
        var offset = 0
        for (i, segment) in segments.enumerated() {
            layout.segmentStarts.append(layout.wordRanges.count)
            for range in WordTokens.ranges(in: segment.displayText, beginnerSpaced: segment.beginnerSpacing) {
                layout.wordRanges.append(NSRange(location: range.location + offset, length: range.length))
            }
            offset += (segment.displayText as NSString).length
                + (AyahNumberGlue.trackedSuffix(segment.ayahNumberArabic) as NSString).length
            if i < segments.count - 1 { offset += 1 }
        }
        return layout
    }

    private func globalIndex(of ref: WordByWordRef, in layout: RunLayout) -> Int? {
        guard layout.segmentStarts.indices.contains(ref.segment) else { return nil }
        return layout.segmentStarts[ref.segment] + ref.index
    }

    private func ref(ofGlobal index: Int, in layout: RunLayout) -> WordByWordRef? {
        guard let segment = layout.segmentStarts.lastIndex(where: { $0 <= index }) else { return nil }
        return WordByWordRef(segment: segment, index: index - layout.segmentStarts[segment])
    }

    var body: some View {
        // Until the width is known the text view would lay out on one endless line; the plain snippet
        // renders identically (it just isn't tappable), so the row never flashes an empty or wrong-height
        // block while measuring.
        Group {
            if width > 0 {
                let layout = runLayout
                WordByWordTextView(
                    attributed: attributedText(),
                    wordRanges: layout.wordRanges,
                    width: width,
                    selectedWord: selectedWord.flatMap { globalIndex(of: $0, in: layout) },
                    playingWord: playingWord.flatMap { globalIndex(of: $0, in: layout) },
                    highlightColor: settings.accentColor.color,
                    tapsRequired: tapsRequired,
                    selectable: selectable,
                    onTapWord: { index in
                        guard let ref = ref(ofGlobal: index, in: layout),
                              segments.indices.contains(ref.segment) else { return }
                        let segment = segments[ref.segment]
                        // A token with no gloss of its own (the ۞ mark, the tail of a merged word) has
                        // nothing to show - stay silent rather than open an empty card. In riwayah mode
                        // (no glosses exist at all) any token that carries letters opens the word card.
                        if segment.alwaysTappable {
                            let tokens = WordTokens.tokens(in: segment.displayText, beginnerSpaced: segment.beginnerSpacing)
                            guard tokens.indices.contains(ref.index),
                                  !tokens[ref.index].removingArabicDiacriticsAndSigns
                                      .trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                        } else {
                            guard segment.glosses.indices.contains(ref.index),
                                  !segment.glosses[ref.index].isEmpty else { return }
                        }
                        settings.hapticFeedback()
                        onSelectWord(ref)
                    }
                )
                .frame(maxWidth: .infinity, alignment: .trailing)
            } else {
                VStack(alignment: .trailing, spacing: 4) {
                    ForEach(segments.indices, id: \.self) { i in
                        HighlightedSnippet(
                            source: segments[i].displayText,
                            term: "",
                            font: swiftUIFont,
                            accent: settings.accentColor.color,
                            fg: .primary,
                            preStyledSource: segments[i].preStyled,
                            trailingSuffix: AyahNumberGlue.suffix(segments[i].ayahNumberArabic),
                            trailingSuffixFont: .custom(Settings.hafsUthmaniFontName, size: fontSize),
                            trailingSuffixColor: settings.accentColor.color,
                            highlightAllahNames: segments[i].highlightAllahNames
                        )
                        .arabicFontDesign(custom: true)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                        .environment(\.layoutDirection, .leftToRight)
                    }
                }
            }
        }
        // The row's content width, measured straight off the layout.
        //
        // This was a `.background(GeometryReader { ... preference })` plus `onPreferenceChange`, and on
        // the way BACK from landscape the preference simply stopped firing (traced 2026-10-07: the last
        // callback a row ever saw was `measured=794` in landscape; nothing arrived when the interface
        // returned to 402pt). The row kept 794pt of TextKit layout inside a ~338pt card, and since
        // nothing above `WordByWordTextView` clips (a view's own drawing fills its bounds whatever its
        // `clipsToBounds` says), the overflow PAINTED outside the row: Arabic and English both ran off each side and the List
        // could be dragged sideways (Abu, 2026-10-07: "going from horizontal to vertical or vice versa
        // ruins list"). `onGeometryChange` reports a SHRINK as reliably as a growth, which is exactly
        // the direction the old path dropped.
        .modifier(WordByWordWidthReader { measured in
            guard measured > 0, abs(measured - width) > 0.5 else { return }
            width = measured
            Self.lastMeasured = (Self.interfaceWidth, measured)
        })
    }

    private var swiftUIFont: Font {
        if let fontName {
            return .custom(fontName, size: fontSize)
        }
        return .system(size: fontSize, design: .rounded)
    }

    private var uiFont: UIFont {
        if let fontName, let font = QuranFontCache.font(name: fontName, size: fontSize) {
            return font
        }
        return .roundedSystemFont(ofSize: fontSize)
    }

    /// The ayah as TextKit needs it: the same colors the list renders today, plus the ayah-number
    /// ornament, which always comes from the Uthmani face (the system font would print bare digits).
    private static let attributedMemo: NSCache<NSString, NSAttributedString> = {
        let cache = NSCache<NSString, NSAttributedString>()
        cache.countLimit = 200
        return cache
    }()

    /// Memoized per (texts, faces, colours, tajweed digests): the build ran on every body pass of every
    /// visible row, and the representable then compared the result attribute by attribute just to
    /// find nothing had changed (Phase 5 step 1).
    private func attributedText() -> NSAttributedString {
        var parts: [String] = [fontName ?? "", "\(fontSize)", "\(settings.accentColor.color)"]
        for segment in segments {
            parts.append(segment.displayText)
            parts.append(segment.ayahNumberArabic)
            parts.append(segment.highlightAllahNames ? "a" : "-")
            parts.append(segment.preStyled.map { "\($0.renderDigest)" } ?? "plain")
            parts.append(segment.highlightRanges.map { "\($0.location):\($0.length)" }.joined(separator: ","))
        }
        let key = parts.joined(separator: "\u{1F}") as NSString
        if let hit = Self.attributedMemo.object(forKey: key) { return hit }
        let built = buildAttributedText()
        Self.attributedMemo.setObject(built, forKey: key)
        return built
    }

    /// The run's laid-out height at `width`, answered the way `WordByWordTextView.sizeThatFits` answers
    /// it (the same TextKit configuration, the same bleed insets), with no view in any hierarchy: the
    /// ayah actions sheet decides its opening detent from this before it is presented
    /// (`AyahPreviewCard.estimatedHeight`). Main thread: the fonts and the attributed memo.
    func measuredHeight(width: CGFloat) -> CGFloat {
        guard width > 0 else { return 0 }
        let view = Self.measuringTextView
        view.textContainer.size = CGSize(width: width, height: .greatestFiniteMagnitude)
        view.attributedText = attributedText()
        let fitting = view.sizeThatFits(
            CGSize(width: width + 2 * ArabicInkBleedHost.bleed, height: .greatestFiniteMagnitude)
        )
        return ceil(fitting.height)
    }

    /// One text view, configured as `WordByWordTextView.makeUIView` configures the live ones, kept for
    /// measuring.
    private static let measuringTextView: UITextView = {
        let view = UITextView()
        view.isEditable = false
        view.isScrollEnabled = false
        view.textContainer.lineFragmentPadding = 0
        view.adjustsFontForContentSizeCategory = false
        view.textContainer.widthTracksTextView = false
        view.textContainerInset = UIEdgeInsets(top: 0, left: ArabicInkBleedHost.bleed,
                                               bottom: 0, right: ArabicInkBleedHost.bleed)
        _ = view.layoutManager
        return view
    }()

    /// Assembles the run exactly as `runLayout` measures it: every segment's text, its " marker", and one
    /// joining space before the next segment.
    private func buildAttributedText() -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = fontName == nil ? .natural : .right
        paragraph.baseWritingDirection = .rightToLeft
        let markerFont = QuranFontCache.font(name: Settings.hafsUthmaniFontName, size: fontSize) ?? uiFont

        let run = NSMutableAttributedString()
        for (i, segment) in segments.enumerated() {
            let displayText = segment.displayText
            let body: NSMutableAttributedString
            // A pre-styled string whose characters don't match the display text (a mode the tajweed store
            // couldn't map) would shift every word range - fall back to the plain text rather than paint the
            // wrong word. A search match also takes the plain base: on a matched row the accent spans
            // win over tajweed, the priority `HighlightedSnippet` gives them.
            if segment.highlightRanges.isEmpty,
               let preStyled = segment.preStyled, String(preStyled.characters) == displayText {
                body = NSMutableAttributedString(attributedString: NSAttributedString(preStyled))
                // Tajweed colors are already UIColors on the string; only the font and paragraph go on top.
                body.addAttributes(
                    [.font: uiFont, .paragraphStyle: paragraph],
                    range: NSRange(location: 0, length: body.length)
                )
            } else {
                body = NSMutableAttributedString(
                    string: displayText,
                    attributes: [.font: uiFont, .foregroundColor: UIColor.label, .paragraphStyle: paragraph]
                )
            }

            if segment.highlightAllahNames {
                let ns = displayText as NSString
                for range in HighlightedSnippet.arabicAllahRanges(in: displayText) {
                    let utf16 = NSRange(range, in: displayText)
                    guard utf16.location + utf16.length <= ns.length else { continue }
                    // A tajweed-colored letter of the name keeps its rule color (`AllahNameInk`).
                    AllahNameInk.paint(body, range: utf16, color: .systemRed)
                }
            }

            // The search term's words in the accent - the one-Text snippet's paint, on this renderer.
            let textLength = (displayText as NSString).length
            let accent = UIColor(settings.accentColor.color)
            for range in segment.highlightRanges
            where range.location >= 0 && range.length > 0 && range.location + range.length <= textLength {
                body.addAttribute(.foregroundColor, value: accent, range: range)
            }

            // Glued to the ayah's last word, so no line opens with the number: the form TextKit
            // honours and whose space still takes tracking (`AyahNumberGlue.tracked`).
            body.append(NSAttributedString(
                string: AyahNumberGlue.trackedSuffix(segment.ayahNumberArabic),
                attributes: [
                    .font: markerFont,
                    .foregroundColor: UIColor(settings.accentColor.color),
                    .paragraphStyle: paragraph,
                ]
            ))
            if i < segments.count - 1 {
                body.append(NSAttributedString(
                    string: " ",
                    attributes: [.font: uiFont, .paragraphStyle: paragraph]
                ))
            }
            run.append(body)
        }
        // Basic is the system's face, whose open tanweens are other characters (same length, so the ranges stand).
        return fontName == nil ? QuranSigns.standard(run, asRead: true) : run
    }
}

/// Reports the row's content width, growths AND shrinks alike. `onGeometryChange` (iOS 18) is used
/// where it exists; below it the `GeometryReader` + preference pair stays, with the preference keyed
/// per row so a shrink still propagates.
private struct WordByWordWidthReader: ViewModifier {
    let onChange: (CGFloat) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onGeometryChange(for: CGFloat.self) { $0.size.width } action: { onChange($0) }
        } else {
            content
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(key: WordByWordWidthKey.self, value: proxy.size.width)
                    }
                )
                .onPreferenceChange(WordByWordWidthKey.self) { onChange($0) }
        }
    }
}

private struct WordByWordWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

// MARK: - The inline study layout (meaning under every word)

/// "Show Meanings Under Words": the ayah laid out word by word, right to left, wrapping like text -
/// each word a small column with its English gloss directly beneath it, the way word-by-word study
/// mushafs print it. Same data, same colors, and the same tap (the word card) as `WordByWordText`;
/// only the geometry differs, so the two stay interchangeable behind the one setting.
/// The active search term as the study layout paints it: which Arabic tokens the term matched
/// (UTF-16 ranges into the display text, from the same ladder the one-Text snippet uses, plus the
/// cross-language spans), and the folded term itself, so a gloss or a transliteration that carries
/// it lights as well. While this is set the layout wears its search look: every line primary (the
/// transliteration's accent and the glosses' grey both stand down) and only the matched words - their
/// Arabic, their transliteration and their meaning - in the accent (Abu, 2026-09-05).
struct WordByWordSearchPaint: Equatable {
    var arabicRanges: [NSRange]
    var normalizedQuery: String
}

struct WordByWordInlineText: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// What the reader is showing - already clean-mode / dots-mode processed.
    let displayText: String
    /// Tajweed-colored version of `displayText`, when tajweed colors are on.
    let preStyled: AttributedString?
    let fontName: String?
    let fontSize: CGFloat
    let ayahNumberArabic: String
    let glosses: [String]
    /// "Highlight Allah" for this ayah: the app setting, or the ayah's own pin (`AyahDisplayOverride`).
    let highlightAllahNames: Bool
    /// Whether the gloss LINE is drawn. The glosses themselves always arrive: a word still opens its
    /// card on tap, and a word with no gloss still isn't tappable, whichever lines are showing.
    let showsGlosses: Bool
    /// Per-word transliteration, aligned with `glosses`. Empty when the pack could not line up, or
    /// when the reader has the study layout's transliteration line switched off.
    let transliterations: [String]
    /// The word currently showing its card, washed in the accent.
    let selectedWord: Int?
    /// Nil when "Tap a Word for Its Meaning" is off: the study layout still draws, its words just
    /// do not open a card (the two switches are independent).
    let onSelectWord: ((Int) -> Void)?
    /// The active search term's paint, nil when nothing is being searched (see the type).
    var searchPaint: WordByWordSearchPaint? = nil
    /// The word being recited (WordHighlight.swift), washed a shade stronger than the selected one.
    var playingWord: Int? = nil
    /// `displayText` is Beginner Mode's letter-spaced copy: each cell holds one word's spaced letters
    /// (`WordTokens.ranges(in:beginnerSpaced:)`), and the words stand a wider gap apart, as the
    /// spaced text parts them.
    var beginnerSpacing: Bool = false

    @State private var width: CGFloat = 0

    private struct WordCell: Identifiable {
        let id: Int
        let arabic: AttributedString
        let gloss: String
        let transliteration: String
        /// The search term landed on this word (its Arabic, its transliteration or its meaning).
        var isHit: Bool = false
        var isOrnament: Bool { id == -1 }
    }

    var body: some View {
        Group {
            if width > 0 {
                flow(containerWidth: width)
                    // Rows are pre-partitioned with measured widths; RTL layout makes each HStack
                    // lay its first word at the RIGHT edge, the mushaf's reading order.
                    .environment(\.layoutDirection, .rightToLeft)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    // The frame's `.trailing` is the right edge only in a left-to-right layout (the
                    // Arabic interface would push the block to the left).
                    .environment(\.layoutDirection, .leftToRight)
            } else {
                // Until the width is known, the plain one-Text rendering (identical content, not
                // tappable) keeps the row from flashing an empty block while measuring.
                HighlightedSnippet(
                    source: displayText,
                    term: "",
                    font: arabicSwiftUIFont,
                    accent: settings.accentColor.color,
                    fg: .primary,
                    preStyledSource: preStyled,
                    trailingSuffix: AyahNumberGlue.suffix(ayahNumberArabic),
                    trailingSuffixFont: .custom(Settings.hafsUthmaniFontName, size: fontSize),
                    trailingSuffixColor: settings.accentColor.color,
                    highlightAllahNames: highlightAllahNames
                )
                .arabicFontDesign(custom: true)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
                // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                .environment(\.layoutDirection, .leftToRight)
            }
        }
        .background(
            GeometryReader { proxy in
                Color.clear.preference(key: WordByWordWidthKey.self, value: proxy.size.width)
            }
        )
        .onPreferenceChange(WordByWordWidthKey.self) { measured in
            guard measured > 0, abs(measured - width) > 0.5 else { return }
            width = measured
        }
    }

    // MARK: Content

    private var arabicSwiftUIFont: Font {
        if let fontName { return .custom(fontName, size: fontSize) }
        return .system(size: fontSize, design: .rounded)
    }

    private var arabicUIFont: UIFont {
        if let fontName, let font = QuranFontCache.font(name: fontName, size: fontSize) { return font }
        return .roundedSystemFont(ofSize: fontSize)
    }

    /// One styled slice per token (plus the trailing ornament cell), colors carried per word. Sliced
    /// from ONE styled pass over the whole ayah so tajweed runs, the red الله, and any future paint
    /// stay identical to the flowing rendering.
    private var cells: [WordCell] {
        let base: NSMutableAttributedString
        // A pre-styled string whose characters don't match the display text (a mode the tajweed
        // store couldn't map) would shift every word range - fall back to plain rather than paint
        // the wrong word (same rule as `WordByWordText`). A search takes the plain base too: on a
        // matched row the accent wins over tajweed, as it does in the one-Text snippet.
        if searchPaint == nil, let preStyled, String(preStyled.characters) == displayText {
            base = NSMutableAttributedString(attributedString: NSAttributedString(preStyled))
        } else {
            base = NSMutableAttributedString(
                string: displayText,
                attributes: [.foregroundColor: UIColor.label]
            )
        }
        if highlightAllahNames {
            let ns = displayText as NSString
            for range in HighlightedSnippet.arabicAllahRanges(in: displayText) {
                let utf16 = NSRange(range, in: displayText)
                guard utf16.location + utf16.length <= ns.length else { continue }
                AllahNameInk.paint(base, range: utf16, color: .systemRed)
            }
        }

        var out: [WordCell] = []
        let ranges = WordTokens.ranges(in: displayText, beginnerSpaced: beginnerSpacing)
        let accent = UIColor(settings.accentColor.color)
        out.reserveCapacity(ranges.count + 1)
        for (index, range) in ranges.enumerated() {
            guard range.location + range.length <= base.length else { continue }
            let gloss = glosses.indices.contains(index) ? glosses[index] : ""
            let transliteration = transliterations.indices.contains(index) ? transliterations[index] : ""
            let hit = isHit(tokenRange: range, gloss: gloss, transliteration: transliteration)
            // A matched word is painted whole (the ladder snaps its spans to whole words anyway).
            if hit { base.addAttribute(.foregroundColor, value: accent, range: range) }
            out.append(WordCell(
                id: index,
                arabic: AttributedString(base.attributedSubstring(from: range)),
                gloss: gloss,
                transliteration: transliteration,
                isHit: hit
            ))
        }
        out.append(WordCell(id: -1, arabic: AttributedString(ayahNumberArabic),
                            gloss: "", transliteration: ""))
        return out
    }

    /// Whether the search term landed on this word: its Arabic intersects a matched span, or - for a
    /// Latin query - its transliteration or its meaning carries the folded term (the same fold the
    /// snippet matches with, so "lawful" lights أُحِلَّ through its gloss "are made lawful").
    private func isHit(tokenRange: NSRange, gloss: String, transliteration: String) -> Bool {
        guard let paint = searchPaint else { return false }
        if paint.arabicRanges.contains(where: { NSIntersectionRange($0, tokenRange).length > 0 }) { return true }
        let query = paint.normalizedQuery
        guard !query.isEmpty, !query.containsArabicLetters else { return false }
        if !gloss.isEmpty,
           HighlightedSnippet.normalizeForSearchText(gloss, trimWhitespace: true).contains(query) { return true }
        if !transliteration.isEmpty,
           HighlightedSnippet.normalizeForSearchText(transliteration, trimWhitespace: true).contains(query) { return true }
        return false
    }

    // MARK: Geometry

    private var glossFontSize: CGFloat { max(11, min(14, fontSize * 0.32)) }
    /// The transliteration sits between the Arabic and its meaning, a shade smaller than the gloss:
    /// it is how to SAY the word, so it reads as a pronunciation note rather than as a second gloss.
    private var transliterationFontSize: CGFloat { max(10, glossFontSize - 1) }
    /// Widest a gloss may render; longer ones wrap to a second line, then truncate.
    private let glossMaxWidth: CGFloat = 110
    /// No padding inside a cell: the Arabic sits as close to its neighbours as the plain one-Text
    /// rendering puts it (the spacing the reader preferred, Abu 2026-09-05). The selected word's wash
    /// grows outward on its own instead (see `cellView`).
    private let cellHorizontalPadding: CGFloat = 0
    /// The gap between words is the face's own space glyph, the width a space takes in the plain
    /// rendering - so a run of words with short meanings under them reads exactly like flowing text.
    private var cellSpacing: CGFloat {
        let space = max(3, ceil((" " as NSString).size(withAttributes: [.font: arabicUIFont]).width))
        // Beginner Mode parts its words with three spaces (`String.beginnerSpaced`).
        return beginnerSpacing ? space * 3 : space
    }
    /// Rows of bare Arabic stack at the face's own line pitch, like the lines of a paragraph; rows
    /// carrying a transliteration or meaning line keep a small gap so one row's Latin never crowds
    /// the next row's marks.
    private var rowSpacing: CGFloat {
        let hasLatinLines = (showsGlosses && glosses.contains { !$0.isEmpty })
            || transliterations.contains { !$0.isEmpty }
        return hasLatinLines ? 6 : 0
    }

    private func cellView(_ cell: WordCell) -> some View {
        let selected = !cell.isOrnament && selectedWord == cell.id
        let playing = !cell.isOrnament && playingWord == cell.id
        let accent = settings.accentColor.color
        // The search look: everything primary, the matched words alone in the accent - the
        // transliteration's accent and the glosses' grey are the READING look, not a highlight, and
        // they would drown the one word the search is pointing at.
        let searching = searchPaint != nil
        let transliterationColor: Color = searching ? (cell.isHit ? accent : .primary) : accent
        let glossColor: Color = searching ? (cell.isHit ? accent : .primary) : .secondary
        return VStack(spacing: 2) {
            Text(cell.arabic)
                .font(cell.isOrnament ? .custom(Settings.hafsUthmaniFontName, size: fontSize) : arabicSwiftUIFont)
                .foregroundColor(cell.isOrnament ? accent : nil)
                .arabicFontDesign(custom: true)
                .lineLimit(1)
                .fixedSize()
            if !cell.transliteration.isEmpty {
                Text(cell.transliteration)
                    .font(.system(size: transliterationFontSize).italic())
                    .foregroundColor(transliterationColor)
                    .multilineTextAlignment(.center)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: glossMaxWidth)
                    .environment(\.layoutDirection, .leftToRight)
            }
            if showsGlosses, !cell.gloss.isEmpty {
                Text(cell.gloss)
                    .font(.system(size: glossFontSize))
                    .foregroundColor(glossColor)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(maxWidth: glossMaxWidth)
                    .fixedSize(horizontal: false, vertical: true)
                    .environment(\.layoutDirection, .leftToRight)
            }
        }
        .padding(.horizontal, cellHorizontalPadding)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(playing ? accent.opacity(0.3) : (selected ? accent.opacity(0.18) : Color.clear))
                // The wash reaches 3pt past the glyphs on each side, the room the cell padding used
                // to give it, without spreading the words themselves.
                .padding(.horizontal, -3)
        )
        .contentShape(Rectangle())
        // Two taps, like every word in the app (Abu, 2026-09-04).
        .onTapGesture(count: 2) {
            // A token with no gloss of its own (the ۞ mark, the tail of a merged word) has nothing
            // to show - stay silent rather than open an empty card.
            guard let onSelectWord, !cell.isOrnament, !cell.gloss.isEmpty else { return }
            settings.hapticFeedback()
            onSelectWord(cell.id)
        }
    }

    /// A cell's rendered width, measured with the SAME fonts the cell view uses - so rows can be
    /// partitioned deterministically in plain code (no alignment-guide layout tricks, which proved
    /// unreliable under RTL inside a List).
    private func cellWidth(_ cell: WordCell) -> CGFloat {
        let font = cell.isOrnament
            ? (QuranFontCache.font(name: Settings.hafsUthmaniFontName, size: fontSize) ?? arabicUIFont)
            : arabicUIFont
        let arabicWidth = ceil((String(cell.arabic.characters) as NSString)
            .size(withAttributes: [.font: font]).width)
        var glossWidth: CGFloat = 0
        if showsGlosses, !cell.gloss.isEmpty {
            glossWidth = min(glossMaxWidth, ceil((cell.gloss as NSString)
                .size(withAttributes: [.font: UIFont.systemFont(ofSize: glossFontSize)]).width))
        }
        // The transliteration renders on ONE line with a minimum scale, so it never widens the cell
        // past the gloss cap - but a short gloss under a long transliteration still needs the room.
        var latinWidth: CGFloat = 0
        if !cell.transliteration.isEmpty {
            latinWidth = min(glossMaxWidth, ceil((cell.transliteration.shownMarks as NSString)
                .size(withAttributes: [.font: UIFont.italicSystemFont(ofSize: transliterationFontSize)]).width))
        }
        return max(arabicWidth, max(glossWidth, latinWidth)) + cellHorizontalPadding * 2
    }

    /// One row of the flow: its cells and the spacing between them (closed up on a row that keeps
    /// the ayah's number beside its last word).
    private struct FlowRow {
        var cells: [WordCell]
        var spacing: CGFloat
    }

    /// Rows of cells, greedily filled in reading order against the measured widths.
    ///
    /// The ayah's number never opens a row (Abu, 2026-11-30: "Never let an ayah number be the first
    /// thing on the next line... try ur best to always squeeze it to one line"). When it does not
    /// fit, the row closes its spacing up to hold it, down to `AyahNumberGlue.squeezeFloor` of the
    /// usual spacing; past that the ayah's last word goes down with it.
    private func partitionedRows(containerWidth: CGFloat) -> [FlowRow] {
        var rows: [FlowRow] = []
        var row: [WordCell] = []
        var used: CGFloat = 0
        let room = containerWidth - 2
        for cell in cells {
            let width = cellWidth(cell)
            if !row.isEmpty, used + cellSpacing + width > room {
                if cell.isOrnament {
                    let over = used + cellSpacing + width - room
                    let gaps = CGFloat(row.count)
                    if over <= gaps * cellSpacing * (1 - AyahNumberGlue.squeezeFloor) {
                        // Tightened: the number stays on the row with its word.
                        row.append(cell)
                        rows.append(FlowRow(cells: row, spacing: cellSpacing - over / gaps))
                        row = []
                        used = 0
                        continue
                    }
                    if row.count > 1, let last = row.popLast() {
                        // The last word goes down with its number.
                        rows.append(FlowRow(cells: row, spacing: cellSpacing))
                        row = [last]
                        used = cellWidth(last)
                    }
                    // (A lone word as wide as the row keeps its number below: nothing else fits.)
                    else {
                        rows.append(FlowRow(cells: row, spacing: cellSpacing))
                        row = []
                        used = 0
                    }
                } else {
                    rows.append(FlowRow(cells: row, spacing: cellSpacing))
                    row = []
                    used = 0
                }
            }
            used += (row.isEmpty ? 0 : cellSpacing) + width
            row.append(cell)
        }
        if !row.isEmpty { rows.append(FlowRow(cells: row, spacing: cellSpacing)) }
        return rows
    }

    private func flow(containerWidth: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: rowSpacing) {
            ForEach(Array(partitionedRows(containerWidth: containerWidth).enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: row.spacing) {
                    ForEach(row.cells) { cell in
                        cellView(cell)
                    }
                }
            }
        }
        // `.leading` under the RTL environment = the right edge, where the first word belongs.
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - The card

/// The word a reader tapped, resolved: which token it was, its text, its meaning, and how many words the
/// ayah has. Identified by index so tapping a second word while the first card is up re-presents the
/// sheet with the new word instead of leaving the old one on screen.
/// The word itself, drag-selectable.
///
/// `Text(...).textSelection(.enabled)` gives at best a long-press that copies the WHOLE block, and the
/// reason a reader opens this card is usually to pick out ONE letter - the hamzah, the shaddah'd
/// consonant, the letter this riwayah spells differently. So the word and the letter-by-letter line
/// both draw through the same read-only `UITextView` the app's prose surfaces use, where a drag
/// highlights any run of it and the standard Copy/Look Up/Share menu applies to exactly that run.
/// Tajweed colors survive: the styled string's own attributes are kept and only the font and
/// paragraph style are layered on top.
private struct SelectableWordText: View {
    let styled: AttributedString?
    let plain: String
    let font: UIFont
    var lineSpacing: CGFloat = 2

    private var attributed: NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.baseWritingDirection = .rightToLeft
        paragraph.lineSpacing = lineSpacing
        let ns = styled.map { NSMutableAttributedString(attributedString: NSAttributedString($0)) }
            ?? NSMutableAttributedString(string: plain)
        let all = NSRange(location: 0, length: ns.length)
        ns.addAttributes([.font: font, .paragraphStyle: paragraph], range: all)
        // Only where the styling left it unset - a tajweed color must win over the default label color.
        ns.enumerateAttribute(.foregroundColor, in: all) { value, range, _ in
            if value == nil { ns.addAttribute(.foregroundColor, value: UIColor.label, range: range) }
        }
        return ns
    }

    var body: some View {
        SelectableTextView(attributed: attributed)
            .frame(maxWidth: .infinity)
    }
}

struct TappedWord: Identifiable, Equatable {
    let index: Int
    let word: String
    let meaning: String
    let total: Int

    var id: Int { index }
}

/// `String.beginnerSpaced`, for a STYLED word: every grapheme cluster re-joined with a plain space,
/// each keeping the exact attributes painted on it - so the letter-by-letter line below shows the
/// same tajweed colors the word above carries.
private func beginnerSpacedStyled(_ styled: AttributedString) -> AttributedString {
    let ns = NSAttributedString(styled)
    let full = ns.string as NSString
    var clusters: [NSRange] = []
    var index = 0
    while index < full.length {
        let cluster = full.rangeOfComposedCharacterSequence(at: index)
        clusters.append(cluster)
        index = NSMaxRange(cluster)
    }
    func isMaddSeat(_ cluster: NSRange) -> Bool {
        full.substring(with: cluster) == String(String.beginnerMaddSeat)
    }
    func colour(at location: Int) -> UIColor? {
        ns.attribute(.foregroundColor, at: location, effectiveRange: nil) as? UIColor
    }

    let out = NSMutableAttributedString()
    for (position, cluster) in clusters.enumerated() {
        var attrs = ns.attributes(at: cluster.location, effectiveRange: nil)
        if out.length > 0 {
            // The space inherits the cluster's attributes (minus any wash) so the gap scales with
            // the letter it follows.
            var gap = attrs
            gap.removeValue(forKey: .backgroundColor)
            out.append(NSAttributedString(string: " ", attributes: gap))
        }
        if isMaddSeat(cluster) {
            // أٓ written out as ءَ ا, as `String.beginnerSpaced` does (user rule 2026-12-12): the
            // hamza plain, the madd's colour on the alif (the seat's, or the madd sign's own).
            var plain = attrs
            plain[.foregroundColor] = UIColor.label
            plain.removeValue(forKey: .backgroundColor)
            let written = String.beginnerMaddWrittenOut
            out.append(NSAttributedString(string: String(written.dropLast()), attributes: plain))
            let signColour = colour(at: NSMaxRange(cluster) - 1)
            if let signColour, signColour != .label, signColour != colour(at: cluster.location) {
                attrs[.foregroundColor] = signColour
            }
            out.append(NSAttributedString(string: String(written.last!), attributes: attrs))
            continue
        }
        // A laam joined to that seat drew as one glyph, so it wore the alif's colour; spaced apart
        // it is its own letter again and keeps only a colour that differs from the alif's.
        if position + 1 < clusters.count, isMaddSeat(clusters[position + 1]),
           full.character(at: cluster.location) == 0x0644,
           let laam = colour(at: cluster.location), laam != .label,
           laam == colour(at: clusters[position + 1].location) {
            let piece = NSMutableAttributedString(attributedString: ns.attributedSubstring(from: cluster))
            piece.addAttribute(.foregroundColor, value: UIColor.label, range: NSRange(location: 0, length: piece.length))
            out.append(piece)
            continue
        }
        out.append(ns.attributedSubstring(from: cluster))
    }
    return AttributedString(out)
}

/// The beginner block at the BOTTOM of both word cards (user rule: "add a beginner arabic mode option
/// at the bottom showing each letter"): the exact same word - same tajweed colors, same face - just
/// with a space between every letter, so a beginner can read it letter by letter.
private struct BeginnerLettersSection: View {
    let styled: AttributedString?
    let word: String
    let fontName: String
    let fontSize: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()
                .padding(.bottom, 4)
            Text("BEGINNER MODE: LETTER BY LETTER")
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(.secondary)
            SelectableWordText(
                styled: styled.map(beginnerSpacedStyled),
                plain: word.beginnerSpaced,
                font: UIFont(name: fontName, size: fontSize) ?? .roundedSystemFont(ofSize: fontSize),
                lineSpacing: 6
            )
        }
        .padding(.top, 4)
    }
}

// MARK: - The same word across the riwayat

/// One spelling of a tapped word, and every riwayah that prints it that way. Riwayat are GROUPED
/// by identical spelling on purpose: most words read the same in most riwayat, and twenty identical
/// rows would bury the one or two that actually differ.
private struct WordRiwayahReading: Identifiable {
    let word: String
    let options: [Settings.Riwayah.Option]
    /// True for the reading the card was opened in - its row (and its qiraah's cell) gets the
    /// accent-tinted background.
    let includesCurrent: Bool
    /// True when this spelling is not what Hafs prints for the same word - the word itself wears
    /// the accent wherever it is shown (Abu, 2026-09-07: "every time you show the word color
    /// different from hafs no matter where"). The Hafs baseline, not the reader's riwayah: that is
    /// the reference every reader knows, and the one the khilaf coloring in the prints uses too.
    let differsFromHafs: Bool

    var id: String { (options.first?.tag ?? "") + "|" + word }

    /// "Asim (Hafs and Shu'bah), Nafi (Warsh and Qalun) and Ibn Dhakwan an Ibn Amir (Beta)": every
    /// riwayah sharing this spelling, as the Explorer names them (`QiraatReaderNames.grouped`: a qiraah
    /// whose two riwayat both read it first, then the lone riwayat).
    var names: String {
        QiraatReaderNames.list(QiraatReaderNames.grouped(options.map(\.tag), marksBeta: true))
    }

    /// "4 riwayat": how many riwayat print this spelling.
    var countLabel: String {
        QiraatReaderNames.count(options.map(\.tag))
    }

    /// "Warsh · Qalun" - the rawis' own names without the "an <imam>" tail, for the by-qiraah grid
    /// whose cell header already says which imam these are.
    var rawiNames: String {
        options.map { option in
            let label = (option.tag.isEmpty ? "Hafs an Asim" : option.label).markedName
            guard let cut = label.range(of: " \u{02BF}an ") ?? label.range(of: " an ") else { return label }
            return String(label[..<cut.lowerBound])
        }
        .joined(separator: " · ")
    }
}

/// One qiraah's cell in the by-qiraah grid: the imam, and what his two rawis print. A qiraah is
/// wholly beta or wholly not (the twelve beta riwayat are the two rawis each of six qiraat), so the
/// "(Beta)" marker belongs on the cell rather than on every name inside it.
private struct WordQiraahCell: Identifiable {
    let teacher: String
    let teacherArabic: String
    let isBeta: Bool
    let readings: [WordRiwayahReading]

    var id: String { teacher }

    /// True when the card was opened in one of this qiraah's riwayat - the cell gets the accent tint.
    var isCurrent: Bool { readings.contains(where: \.includesCurrent) }
}

/// Maps ONE tapped word onto its counterpart in every other riwayah, pivoting through Hafs: the
/// tapped ayah is aligned to the Hafs ayah(s) it spans (`QiraahComparison`), the word is located in
/// those Hafs words by a token-level LCS over letter skeletons, and each riwayah's own text for the
/// same Hafs span is then walked back the other way. Going through Hafs (rather than riwayah to
/// riwayah directly) means one alignment per riwayah instead of one per pair.
// Not main-actor bound: the word card runs it detached. What it reads is thread-safe: QuranData's
// lookups are published under a lock, the comparison's caches sit behind its own (Quality Guide C5).
private enum WordAcrossRiwayat {
    /// The shared rasm skeleton (`QiraahComparison.wordSkeleton`): marks off, hamza seats and
    /// dotless letters folded, so spelling differences never break the word matching.
    static func skeleton(_ token: String) -> String { QiraahComparison.wordSkeleton(token) }

    /// Every (source, target) token pair that lines up, by LCS over the skeletons. Ayahs are small
    /// (at most a few dozen words), so the full table is cheap.
    private static func matches(_ source: [String], _ target: [String]) -> [(source: Int, target: Int)] {
        let a = source.map(skeleton)
        let b = target.map(skeleton)
        guard !a.isEmpty, !b.isEmpty else { return [] }

        var lcs = [[Int]](repeating: [Int](repeating: 0, count: b.count + 1), count: a.count + 1)
        for i in stride(from: a.count - 1, through: 0, by: -1) {
            for j in stride(from: b.count - 1, through: 0, by: -1) {
                lcs[i][j] = a[i] == b[j] ? lcs[i + 1][j + 1] + 1 : max(lcs[i + 1][j], lcs[i][j + 1])
            }
        }
        var out: [(source: Int, target: Int)] = []
        var i = 0, j = 0
        while i < a.count, j < b.count {
            if a[i] == b[j], lcs[i][j] == lcs[i + 1][j + 1] + 1 {
                out.append((i, j)); i += 1; j += 1
            } else if lcs[i + 1][j] >= lcs[i][j + 1] {
                i += 1
            } else {
                j += 1
            }
        }
        return out
    }

    /// The `target` tokens that `range` of `source` corresponds to. A matched word maps straight
    /// across; an unmatched one (spelled differently, merged, or dropped in this reading) maps to
    /// whatever sits BETWEEN its nearest matched neighbours - possibly several words, possibly none.
    private static func counterpart(of range: Range<Int>, source: [String], target: [String]) -> Range<Int>? {
        guard !target.isEmpty else { return nil }
        let pairs = matches(source, target)
        // Two texts of the same ayah always share most of their words. Sharing NONE means these
        // are different ayahs, and the between-the-neighbours fallback below would hand back the
        // whole verse as if it were one word's counterpart - say nothing instead.
        guard !pairs.isEmpty else { return nil }
        let inside = pairs.filter { range.contains($0.source) }
        if let first = inside.first, let last = inside.last {
            return first.target..<(last.target + 1)
        }
        let lo = pairs.last(where: { $0.source < range.lowerBound }).map { $0.target + 1 } ?? 0
        let hi = pairs.first(where: { $0.source >= range.upperBound }).map(\.target) ?? target.count
        return lo < hi ? lo..<hi : nil
    }

    private static func hafsTokens(surah: Int, span: ClosedRange<Int>) -> [String] {
        var out: [String] = []
        for n in span {
            guard let hafsAyah = QuranData.shared.ayah(surah: surah, ayah: n) else { continue }
            out.append(contentsOf: WordTokens.tokens(
                in: hafsAyah.rawArabicText(surahId: surah, qiraahOverride: "")
            ))
        }
        return out
    }

    /// Everything both word cards ask about a tapped word, resolved once: the Hafs ayah(s) the
    /// tapped ayah spans, their words, and where the tapped word sits among them.
    struct Context {
        let surah: Int
        /// The tapped ayah's number in the READER's riwayah (not necessarily its Hafs number).
        let ayahNumber: Int
        /// Canonical riwayah tag the word was tapped in ("" = Hafs).
        let tag: String
        let hafsSpan: ClosedRange<Int>
        let hafsTokens: [String]
        /// Nil when the word has no counterpart in Hafs at all.
        let hafsRange: Range<Int>?
    }

    static func context(surah: Int, ayahNumber: Int, tag: String,
                        tokenIndex: Int, sourceTokens: [String]) -> Context? {
        let canonical = Settings.Riwayah.canonicalTag(tag)
        let quranData = QuranData.shared
        // The same ayah alignment the qiraah comparison sheet rows use - one truth for both.
        let span: ClosedRange<Int> = canonical.isEmpty
            ? ayahNumber...ayahNumber
            : (QiraahComparison.alignment(surahID: surah, tag: canonical, quranData: quranData)?
                .hafsRangeForRiwayah[ayahNumber] ?? ayahNumber...ayahNumber)
        let hafsTokens = self.hafsTokens(surah: surah, span: span)
        guard !hafsTokens.isEmpty else { return nil }

        // Tapped in Hafs itself: the source words ARE the Hafs words, so no matching is needed.
        let hafsRange: Range<Int>? = canonical.isEmpty
            ? (tokenIndex < hafsTokens.count ? tokenIndex..<(tokenIndex + 1) : nil)
            : counterpart(of: tokenIndex..<(tokenIndex + 1), source: sourceTokens, target: hafsTokens)

        return Context(surah: surah, ayahNumber: ayahNumber, tag: canonical,
                       hafsSpan: span, hafsTokens: hafsTokens, hafsRange: hafsRange)
    }

    /// The Hafs word(s) the tapped word corresponds to - possibly several (a word Hafs splits),
    /// nil when this reading's word has no counterpart there at all.
    static func hafsCounterpart(_ context: Context) -> String? {
        guard let range = context.hafsRange else { return nil }
        let joined = context.hafsTokens[range].joined(separator: " ")
        return joined.isEmpty ? nil : joined
    }

    /// The tapped word as every riwayah prints it, one entry per riwayah, in the qiraat's own order.
    ///
    /// Only riwayat whose TEXT may render: the beta twelve stay out until their text is unlocked,
    /// so nothing here is a silent Hafs stand-in.
    static func spellings(_ context: Context, word: String)
        -> [(option: Settings.Riwayah.Option, spelling: String)] {
        guard let hafsRange = context.hafsRange else { return [] }

        var options = Settings.Riwayah.textOptions
        if !options.contains(where: { Settings.Riwayah.canonicalTag($0.tag) == context.tag }) {
            // The one being read is always included - but never a BETA riwayah while beta text is
            // locked. Its text cannot be on screen in that state, so this would be the one place
            // a locked riwayah leaked into the card.
            let current = Settings.Riwayah.option(for: context.tag)
            if !current.beta || Settings.shared.betaQiraatEnabled { options.append(current) }
        }
        options.sort { $0.order < $1.order }

        var out: [(option: Settings.Riwayah.Option, spelling: String)] = []
        for option in options {
            let canonical = Settings.Riwayah.canonicalTag(option.tag)
            let spelling: String?
            if canonical == context.tag {
                // The word already on screen - no round trip through the alignment for it.
                spelling = word.trimmingCharacters(in: .whitespacesAndNewlines)
            } else if canonical.isEmpty {
                spelling = context.hafsTokens[hafsRange].joined(separator: " ")
            } else {
                let target = tokens(context: context, optionTag: canonical)
                spelling = counterpart(of: hafsRange, source: context.hafsTokens, target: target)
                    .map { target[$0].joined(separator: " ") }
            }
            guard let spelling, !spelling.isEmpty else { continue }
            out.append((option, spelling))
        }
        return out
    }

    /// The Hafs ayah a word stands in, its words there, and how many words that ayah has.
    struct HafsPlace: Hashable {
        let surah: Int
        let ayah: Int
        let words: Range<Int>
        let count: Int
    }

    static func hafsPlace(_ context: Context) -> HafsPlace? {
        guard let range = context.hafsRange else { return nil }
        var start = 0
        for ayah in context.hafsSpan {
            let count = hafsTokens(surah: context.surah, span: ayah...ayah).count
            if range.lowerBound < start + count {
                return HafsPlace(surah: context.surah, ayah: ayah,
                                 words: (range.lowerBound - start)..<min(range.upperBound - start, count), count: count)
            }
            start += count
        }
        return nil
    }

    /// One word's answer for the Qiraat tab, under both of the Qiraat Explorer's tiers, so its
    /// Every Difference switch changes the block at once.
    struct Found {
        struct Grouping {
            let readings: [WordRiwayahReading]
            let cells: [WordQiraahCell]
        }
        /// The real differences only: a spelling that is not one reads as Hafs's word.
        let real: Grouping
        /// Every spelling apart.
        let every: Grouping
        /// Where Hafs has the word, for its madds.
        let hafsPlace: HafsPlace?

        func grouping(everyDifference: Bool) -> Grouping { everyDifference ? every : real }

        /// Spellings the real tier folds into another reading (a madd sign, a hamzah's seat, a vowel).
        var hidesSpellings: Bool { every.readings.count > real.readings.count }
    }

    struct Key: Hashable {
        let surah: Int
        let ayah: Int
        let tag: String
        let tokenIndex: Int
        let word: String
    }

    /// Answers kept for the session (Abu, 2026-12-12: "progress view loading why?"). The first word of a
    /// surah pays for lining every riwayah up against it, about half a second for Al-Baqarah; the card now
    /// starts that as it opens (`prewarm`), so the tab finds the answer waiting instead of a spinner.
    private final class Store: @unchecked Sendable {
        private let lock = NSLock()
        private var found: [Key: Found] = [:]

        func get(_ key: Key) -> Found? {
            lock.lock(); defer { lock.unlock() }
            return found[key]
        }

        func put(_ value: Found, for key: Key) {
            lock.lock(); defer { lock.unlock() }
            if found.count > 256 { found.removeAll() }
            found[key] = value
        }
    }

    private static let store = Store()

    static func cached(_ key: Key) -> Found? { store.get(key) }

    /// The answer for one word, from the store or worked out (slow the first time in a surah: call it off
    /// the main thread). Nil when the word has no counterpart to compare. `places` is the Qiraat
    /// Explorer's place index (`QiraatPlacesStore.shared`, handed over by the main-actor caller), which
    /// says where a print counts a change at word level.
    static func found(_ key: Key, sourceTokens: [String], places: QiraatPlacesStore?) -> Found? {
        if let hit = store.get(key) { return hit }
        let context = WordCardTrace.measure("riwayat.context") {
            Self.context(surah: key.surah, ayahNumber: key.ayah, tag: key.tag,
                         tokenIndex: key.tokenIndex, sourceTokens: sourceTokens)
        }
        guard let context else { return nil }
        // Every riwayah's word once (it was worked out twice, for the list and again for the grid).
        let pairs = WordCardTrace.measure("riwayat.spellings") { spellings(context, word: key.word) }
        let hafs = hafsCounterpart(context)
        let realKey = WordCardTrace.measure("riwayat.realTier") {
            readingKey(pairs: pairs, context: context, hafsSpelling: hafs, places: places)
        }
        func grouping(_ keyOf: @escaping (String) -> String) -> Found.Grouping {
            Found.Grouping(
                readings: group(pairs, currentTag: context.tag, hafsSpelling: hafs, keyOf: keyOf, showsHafsSpelling: true),
                cells: byQiraah(pairs, currentTag: context.tag, hafsSpelling: hafs, keyOf: keyOf)
            )
        }
        let value = Found(real: grouping(realKey), every: grouping(spellingKey), hafsPlace: hafsPlace(context))
        store.put(value, for: key)
        return value
    }

    /// Works the answer out in the background so the Qiraat tab has it before it is opened.
    static func prewarm(_ key: Key, sourceTokens: [String], places: QiraatPlacesStore?) {
        guard store.get(key) == nil else { return }
        Task.detached(priority: .utility) { _ = found(key, sourceTokens: sourceTokens, places: places) }
    }

    /// One cell per QIRAAH, in the classical order of the Ten, each carrying what its two rawis
    /// print. Grouped inside the cell as well, so the usual case - both rawis agreeing - is one
    /// word with both names under it rather than the same word twice. A cell shows its own print's
    /// spelling even where the real tier counts it as Hafs's word: it says what each print has.
    private static func byQiraah(_ pairs: [(option: Settings.Riwayah.Option, spelling: String)],
                                 currentTag: String, hafsSpelling: String?,
                                 keyOf: @escaping (String) -> String) -> [WordQiraahCell] {
        Settings.Riwayah.teacherOrder.compactMap { teacher in
            let mine = pairs.filter { $0.option.teacher == teacher }
            guard let first = mine.first else { return nil }
            return WordQiraahCell(teacher: teacher,
                                  teacherArabic: first.option.teacherArabic,
                                  isBeta: mine.allSatisfy { $0.option.beta },
                                  readings: group(mine, currentTag: currentTag, hafsSpelling: hafsSpelling,
                                                  keyOf: keyOf, showsHafsSpelling: false))
        }
    }

    /// The Qiraat Explorer's default tier for one word (Abu, 2026-12-12: "same thing as qiraat
    /// explorer show every difference or real difference like إلا versus إلآ"). A spelling stands
    /// apart from Hafs's only when it is a real difference: another word form or other letters (its
    /// folded letters differ, where a silah spelled out with a full waw or ya is not one), or a change
    /// the place index counts at word level for any riwayah that prints it (the print's whole-word
    /// khilaf: 2:10's يُكَذِّبُونَ, whose letters fold the same as Hafs's). Every other spelling, a madd sign,
    /// a hamzah's seat or one vowel, reads as Hafs's word, which is what the explorer leaves out
    /// until Every Difference is on.
    private static func readingKey(pairs: [(option: Settings.Riwayah.Option, spelling: String)],
                                   context: Context, hafsSpelling: String?,
                                   places: QiraatPlacesStore?) -> (String) -> String {
        guard let hafsSpelling else { return spellingKey }
        let hafsKey = spellingKey(hafsSpelling)
        let hafsFolded = folded(hafsSpelling)
        var real = Set<String>()
        var checkedTags = Set<String>()
        for (option, spelling) in pairs {
            let key = spellingKey(spelling)
            guard key != hafsKey, !real.contains(key) else { continue }
            let letters = folded(spelling)
            // A word only leaned is left to the index, as in the explorer: Abu Amr's copies give his ٱلۡمَوۡت۪يٰ a
            // dotted ya, which folds as another letter.
            if letters != hafsFolded, !QiraatChange.isSilahPair(hafs: hafsFolded, riwayah: letters),
               !QiraatLetters.sameButForALean(hafsSpelling, spelling) {
                real.insert(key)
                continue
            }
            let tag = Settings.Riwayah.canonicalTag(option.tag)
            guard !tag.isEmpty, let places, checkedTags.insert(tag).inserted else { continue }
            if countsAtWordLevel(tag: tag, context: context, places: places) { real.insert(key) }
        }
        return { spelling in
            let key = spellingKey(spelling)
            return key == hafsKey || real.contains(key) ? key : hafsKey
        }
    }

    /// A spelling's letters as the explorer's word diff folds them (marks off, hamzah seats folded).
    private static func folded(_ spelling: String) -> String {
        QiraatWordDiff.tokens(of: spelling).map(\.folded).joined(separator: " ")
    }

    /// Whether the place index counts `tag`'s change at the tapped Hafs word(s) at word level: its
    /// lists hold, per Hafs ayah, the word-diff token indices that differ (a word-level one as itself, a
    /// letter-level one negative). The card counts words by `WordTokens`, where a lone stop sign is a
    /// word of its own, so each word is mapped to the diff token holding its first character, as the
    /// explorer maps the print's words.
    private static func countsAtWordLevel(tag: String, context: Context, places: QiraatPlacesStore) -> Bool {
        guard let range = context.hafsRange else { return false }
        let table = places.placesOffMain(surah: context.surah, tag: tag)
        var offset = 0
        for number in context.hafsSpan {
            guard let ayah = QuranData.shared.ayah(surah: context.surah, ayah: number) else { continue }
            let text = ayah.rawArabicText(surahId: context.surah, qiraahOverride: "")
            let words = WordTokens.ranges(in: text)
            defer { offset += words.count }
            guard let list = table[number], list.contains(where: { $0 >= 0 }) else { continue }
            let local = range.filter { $0 >= offset && $0 < offset + words.count }.map { $0 - offset }
            guard !local.isEmpty else { continue }
            let tokens = QiraatWordDiff.tokens(of: text)
            for word in local {
                guard let start = Range(NSRange(location: words[word].location, length: 0), in: text)?.lowerBound,
                      let index = tokens.firstIndex(where: { $0.range.contains(start) }) else { continue }
                if list.contains(index) { return true }
            }
        }
        return false
    }

    /// Collapse per-riwayah spellings into one entry per distinct spelling, first-seen order kept.
    /// `hafsSpelling` is the Hafs word(s) for the same span (nil when Hafs has no counterpart, in
    /// which case nothing is marked as differing - there is nothing to differ from).
    /// `keyOf` decides which spellings are one reading (`spellingKey` for every difference, the real
    /// tier's key otherwise); `showsHafsSpelling` shows the reading Hafs is in by Hafs's own spelling.
    private static func group(_ pairs: [(option: Settings.Riwayah.Option, spelling: String)],
                              currentTag: String, hafsSpelling: String?,
                              keyOf: (String) -> String, showsHafsSpelling: Bool) -> [WordRiwayahReading] {
        // Grouped by the spelling KEY, the same one the Hafs comparison below uses. The groups
        // were keyed on the printed bytes, so Hafs's كَفَرُواْ and every other riwayah's كَفَرُوا (the
        // same word, its silent letter ring stripped from all texts but Hafs's) made two rows
        // and "2 spellings". A group shows the first spelling seen for it.
        var order: [String] = []
        var shown: [String: String] = [:]
        var byKey: [String: [Settings.Riwayah.Option]] = [:]
        var currentKey: String?
        for (option, spelling) in pairs {
            let key = keyOf(spelling)
            if byKey[key] == nil {
                order.append(key)
                shown[key] = spelling
            }
            byKey[key, default: []].append(option)
            if Settings.Riwayah.canonicalTag(option.tag) == currentTag { currentKey = key }
        }
        let hafsKey = hafsSpelling.map(keyOf)
        if showsHafsSpelling, let hafsSpelling, let hafsKey, shown[hafsKey] != nil {
            shown[hafsKey] = hafsSpelling
        }
        return order.map { key in
            WordRiwayahReading(word: shown[key] ?? "", options: byKey[key] ?? [],
                               includesCurrent: key == currentKey,
                               differsFromHafs: hafsKey.map { key != $0 } ?? false)
        }
    }

    /// Two spellings are the same reading when their shared keys match (`QiraahSpelling.key`, the
    /// one the explorer and the comparison sheet compare under): marks are kept, a vowel being a
    /// reading, while the silent letter ring, the stop signs, the tatweel and the byte order of
    /// the marks are not.
    static func spellingKey(_ word: String) -> String {
        QiraahSpelling.key(word)
    }

    /// One riwayah's own words for the Hafs span, resolved ayah by ayah through
    /// `QiraahAyahResolver` - the comparison sheet's own resolver, so a reading that merges or
    /// splits verses yields exactly the words its comparison row shows, never a wrongly-numbered
    /// ayah (a split's pieces come joined, a merge's one ayah comes once).
    private static func tokens(context: Context, optionTag: String) -> [String] {
        var texts: [String] = []
        for hafsNumber in context.hafsSpan {
            guard let resolved = QiraahAyahResolver.resolve(
                surahNumber: context.surah,
                ayahNumber: context.ayahNumber,
                anchorHafsAyah: hafsNumber,
                optionTag: optionTag,
                clean: false
            ) else { continue }
            // A merged ayah resolves identically for every Hafs number it spans - keep it once.
            if texts.last != resolved.text { texts.append(resolved.text) }
        }
        return WordTokens.tokens(in: texts.joined(separator: " "))
    }
}

/// The bottom block of both word cards when the reader has qiraat on: the same word in every
/// riwayah, each spelling shown once with the riwayat that print it. Computed on appear, not in
/// `body` - it touches every riwayah's text and alignment.
private struct WordAcrossRiwayatSection: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let surah: Surah
    let ayah: Ayah
    /// Riwayah the word was tapped in ("" = Hafs).
    let tag: String
    let word: String
    let tokenIndex: Int
    let sourceTokens: [String]

    /// The Qiraat Explorer's own switch, shared with it: every spelling apart, or only the real
    /// differences (Abu, 2026-12-12: "same thing as qiraat explorer show every difference or real
    /// difference").
    @AppStorage("qiraatExplorerEveryDifference") private var everyDifference = false
    @State private var found: WordAcrossRiwayat.Found?
    /// The comparison runs OFF the main thread (2026-09-16: a cold Al-Baqarah cost 550 ms on it, paid
    /// inside the sheet's own appearance, so "double tapping a word takes a while to open the sheet").
    /// The card opens at once; this block fills in when the comparison lands.
    @State private var comparing = false
    @State private var compareTask: Task<Void, Never>?
    /// The madds in this word, with who has them and how long each holds them, and everyone asked.
    @State private var madds: [QiraatMaddEntry] = []
    @State private var maddReaders: [String] = []

    private var readings: [WordRiwayahReading] { found?.grouping(everyDifference: everyDifference).readings ?? [] }
    private var cells: [WordQiraahCell] { found?.grouping(everyDifference: everyDifference).cells ?? [] }

    private var riwayahCount: Int { readings.reduce(0) { $0 + $1.options.count } }

    private var accent: Color { settings.accentColor.color }

    private var summary: String {
        if everyDifference {
            return readings.count == 1
                ? String(localized: "All \(riwayahCount) riwayat print this word the same way.")
                : String(localized: "\(readings.count) spellings across \(riwayahCount) riwayat. A word in the accent color differs from Hafs an Asim.")
        }
        return readings.count == 1
            ? String(localized: "All \(riwayahCount) riwayat read this word the same way.")
            : String(localized: "\(readings.count) readings across \(riwayahCount) riwayat. A word in the accent color differs from Hafs an Asim.")
    }

    /// The words at the reader's Arabic size, held between a size that still reads and one that leaves
    /// the readers' chips their room (they were the reader's size plus four, centred over a paragraph
    /// of names: Abu, 2026-12-12: "a huge hard mess").
    private var wordFontSize: CGFloat {
        min(max(CGFloat(settings.fontArabicSize), 22), 32)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !readings.isEmpty {
                Divider()
                    .padding(.bottom, 4)
                VStack(alignment: .leading, spacing: 4) {
                    Text("ACROSS THE RIWAYAT")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.secondary)
                    Text(summary)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    // A beta riwayah is among the spellings: its chip below says Beta in orange, and
                    // this says what that means (2026-12-05: "make it clear when its beta").
                    if readings.contains(where: { $0.options.contains(where: \.beta) }) {
                        BetaTextNote()
                            .padding(.top, 2)
                    }
                }

                Picker(String(localized: "Differences"), selection: $everyDifference) {
                    Text("Real Differences").tag(false)
                    Text("Every Difference").tag(true)
                }
                .pickerStyle(.segmented)
                .onChange(of: everyDifference) { _ in settings.hapticFeedback() }

                // One card, a row per reading: who reads it as the explorer names them (a chip per
                // qiraah, which opens to its riwayat and its imam), and the word beside them.
                VStack(spacing: 0) {
                    ForEach(Array(readings.enumerated()), id: \.element.id) { index, reading in
                        if index > 0 {
                            Divider()
                                .padding(.leading, 14)
                        }
                        readingRow(reading)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                )

                if !everyDifference, found?.hidesSpellings == true {
                    Text("Every Difference also lists the spellings that differ only in a vowel, a hamzah or a sign.")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                // Keyed on the cells so the uniform height starts over for every word (a height
                // measured for one word must not carry to the next).
                WordByQiraahGrid(cells: cells)
                    .id(cells.map(\.id).joined(separator: "|") + (everyDifference ? "|every" : "|real"))

                maddLengths
            } else if comparing {
                Divider()
                    .padding(.bottom, 4)
                LoadingStateView("Comparing the riwayat…", symbol: "arrow.left.and.right.text.vertical")
            }
        }
        .padding(.top, 4)
        .onAppear(perform: compare)
        .onDisappear {
            compareTask?.cancel()
            compareTask = nil
        }
        .task(id: found?.hafsPlace) { await findMadds() }
    }

    /// A word with a madd says how long each riwayah holds it (Abu, 2026-12-20: "Mention madd lengths in
    /// tajweed legend and in comparing"), as the Explorer says it for a whole ayah. Last, so nothing on the
    /// card moves when it lands; a word with only natural vowels has nothing to compare and shows nothing.
    @ViewBuilder
    private var maddLengths: some View {
        if !madds.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("HOW LONG THE MADDS ARE HELD")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
                ForEach(madds) { entry in
                    QiraatMaddsInAyah(entry: entry, compared: maddReaders, accent: accent,
                                      face: { settings.quranArabicFontName(for: $0) },
                                      customFace: settings.quranUsesCustomArabicFace, fontSize: Double(wordFontSize))
                }
            }
            .padding(.top, 4)
        }
    }

    /// The madds that begin in this word, out of the ayah's as the Explorer finds them, each in its own
    /// riwayah's text. The place is built off the main thread and shared with the Explorer.
    @MainActor
    private func findMadds() async {
        guard let at = found?.hafsPlace else { return }
        let tags = QiraatPlacesStore.shared.enabledTags, every = everyDifference, data = QuranData.shared
        let key = QiraatPlaceCache.key(surah: at.surah, ayah: at.ayah, tags: tags, everyDifference: every)
        let place = await QiraatPlaceCache.shared.place(key) {
            await QiraatPlaceBuilder.build(surah: at.surah, hafsAyah: at.ayah, tags: tags, everyDifference: every, quranData: data)
        }
        guard !Task.isCancelled, place.hafsTokens.count == at.count else { return }
        let here = place.madds.mapValues { spots in spots.filter { at.words.contains($0.word) } }
        let compared = ([Settings.Riwayah.hafsTag] + place.sides.map(\.tag)).filter { here[$0] != nil }
        maddReaders = compared
        madds = QiraatMaddEntry.entries(here, tags: compared)
    }

    /// One reading: its readers as qiraah chips and how many riwayat that is, the word across from
    /// them (above them when it is several words, or at the accessibility sizes). The word wears the
    /// accent when it is not Hafs's reading; the reading the card was opened in is tinted.
    private func readingRow(_ reading: WordRiwayahReading) -> some View {
        let readers = VStack(alignment: .leading, spacing: 5) {
            QiraatReadersFlow(tags: reading.options.map(\.tag), accent: accent)
            Text(reading.countLabel)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        let word = Text(reading.word)
            .font(Font.arabic(settings.quranArabicFontName(for: reading.options.first?.tag), size: wordFontSize))
            .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
            .foregroundColor(reading.differsFromHafs ? accent : .primary)
            .multilineTextAlignment(.trailing)
        let stacked = reading.word.contains(" ") || dynamicTypeSize.isAccessibilitySize
        return OneRow {
            if stacked {
                VStack(alignment: .leading, spacing: 8) {
                    word
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
                        .environment(\.layoutDirection, .leftToRight)
                    readers
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                HStack(alignment: .center, spacing: 14) {
                    readers
                        .frame(maxWidth: .infinity, alignment: .leading)
                    word
                        .fixedSize()
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(accent.opacity(reading.includesCurrent ? 0.10 : 0))
        .accessibilityElement(children: .contain)
    }

    /// The comparison, detached: the alignment of this surah for every riwayah (the cold cost, cached
    /// for the session behind `QiraahComparison`'s lock), then the word's counterpart in each. Usually
    /// already in `WordAcrossRiwayat`'s store, started when the card opened.
    private func compare() {
        guard found == nil, compareTask == nil else { return }
        let key = WordAcrossRiwayat.Key(surah: surah.id, ayah: ayah.id, tag: tag, tokenIndex: tokenIndex, word: word)
        // Already worked out (the card starts it as it opens): shown at once, no spinner.
        if let hit = WordAcrossRiwayat.cached(key) {
            WordCardTrace.stamp("riwayat.cached")
            found = hit
            return
        }
        comparing = true
        let sourceTokens = sourceTokens
        let places = QiraatPlacesStore.shared
        compareTask = Task.detached(priority: .userInitiated) {
            let result = WordAcrossRiwayat.found(key, sourceTokens: sourceTokens, places: places)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.2)) {
                    comparing = false
                    found = result
                }
                #if DEBUG
                // Headless verification: the block sits below the fold of the Hafs card, so its data
                // goes to the console too.
                print("WORD CARD \(key.surah):\(key.ayah) [\(key.tag.isEmpty ? "Hafs" : key.tag)] \(key.word): \(summary)")
                for reading in readings { print("  \(reading.word) <- \(reading.names)") }
                for cell in cells {
                    let says = cell.readings.map { "\($0.rawiNames): \($0.word)" }.joined(separator: " | ")
                    print("  [\(cell.teacher)\(cell.isBeta ? " beta" : "")] \(says)")
                }
                fflush(stdout)
                #endif
            }
        }
    }
}

/// The same word laid out by QIRAAH rather than by spelling. The block above answers "who reads it
/// this way"; this one answers "what does each qiraah say", which is where a reader comparing the
/// Ten actually starts. Classical order of the Ten here rather than the menus' alphabetical order:
/// this is a comparison table, not a picker, and the order is part of what it teaches.
private struct WordByQiraahGrid: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    let cells: [WordQiraahCell]

    /// Every cell the height of the tallest (Abu, 2026-09-07: "make sure each grid is the same
    /// height"): each cell reports its natural height through a preference, the maximum goes back
    /// to all of them as a minimum height, and the words center in whatever room that leaves. Stable
    /// by construction: a cell only ever reports the larger of its own content and the height it was
    /// already given, so the maximum settles after one pass. A qiraah whose two rawis disagree used
    /// to stack its two words, which made EVERY cell two words tall (Abu, 2026-09-16: "sometimes each
    /// grid is too big"); the two now sit side by side, so a cell is always one word tall.
    @State private var uniformHeight: CGFloat = 0

    private let columns = [GridItem(.adaptive(minimum: 140), spacing: 8, alignment: .top)]

    /// Deliberately smaller than the reader's Arabic size and clamped at both ends: ten cells of a
    /// title-sized word is a screen and a half of scrolling, and the grid is for comparing spellings
    /// at a glance, not for reading from.
    private var cellFontSize: CGFloat {
        min(max(CGFloat(settings.fontArabicSize) - 10, 15), 24)
    }

    private var anyDiffersFromHafs: Bool {
        cells.contains { $0.readings.contains(where: \.differsFromHafs) }
    }

    private var caption: String {
        let count = cells.count == 1
            ? String(localized: "The one qiraah with its riwayat.")
            : String(localized: "Each of the \(cells.count) qiraat with its two riwayat.")
        return anyDiffersFromHafs ? String(localized: "\(count) A word in the accent color differs from Hafs an Asim.") : count
    }

    var body: some View {
        if !cells.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Divider()
                    .padding(.top, 6)
                    .padding(.bottom, 4)
                VStack(alignment: .leading, spacing: 4) {
                    Text("BY QIRAAH")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.secondary)
                    Text(caption)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                // Not lazy (`SummaryTileGrid`, as `columns` above): a lazy grid in a List row can
                // answer a different height on each self-sizing pass, which iOS 26 traps on.
                SummaryTileGrid(adaptiveMinimum: 140, spacing: 8, alignment: .top) {
                    ForEach(cells) { cell in
                        cellView(cell)
                    }
                }
                .onPreferenceChange(WordQiraahCellHeightKey.self) { tallest in
                    if tallest > uniformHeight { uniformHeight = tallest }
                }
            }
        }
    }

    private func cellView(_ cell: WordQiraahCell) -> some View {
        VStack(alignment: .center, spacing: 6) {
            // The qiraah as the Qiraat Explorer names it: its pill, tinted, with the BETA badge, that
            // opens to its riwayat and its imam (Abu, 2026-12-12: "use the pills though like in
            // qiraat explorer"). It was the imam's name and his Arabic name in plain text.
            QiraatReadersFlow(tags: cell.readings.flatMap { $0.options.map(\.tag) },
                              accent: settings.accentColor.color, compact: true)
                // Its own width, so the tile centres it (the flow takes the width offered and sets
                // its chips at the leading edge).
                .fixedSize(horizontal: true, vertical: false)
            Spacer(minLength: 0)
            HStack(alignment: .top, spacing: 8) {
                ForEach(cell.readings) { reading in
                    VStack(alignment: .center, spacing: 0) {
                        // Accent = not Hafs's spelling, in every cell alike; the reader's own qiraah is
                        // told by the cell's tinted background and name, never by the word's color.
                        Text(reading.word)
                            .font(Font.arabic(
                                settings.quranArabicFontName(for: reading.options.first?.tag),
                                size: cellFontSize
                            ))
                            .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                            .foregroundColor(reading.differsFromHafs ? settings.accentColor.color : .primary)
                            .multilineTextAlignment(.center)
                            .minimumScaleFactor(0.5)
                            .lineLimit(1)
                        Text(reading.rawiNames)
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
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
        .frame(maxWidth: .infinity)
        .background(
            GeometryReader { geometry in
                Color.clear.preference(key: WordQiraahCellHeightKey.self, value: geometry.size.height)
            }
        )
        .frame(minHeight: uniformHeight > 0 ? uniformHeight : nil)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill((cell.isCurrent ? settings.accentColor.color : Color.secondary).opacity(0.10))
        )
    }
}

/// The tallest by-qiraah cell, for `WordByQiraahGrid`'s uniform cell height.
private struct WordQiraahCellHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// Bottom-of-card anchor for headless verification. The across-the-riwayat and by-qiraah blocks
/// sit well below the fold of both word cards, and the simulator cannot be scrolled from a script,
/// so `-scrollWordCardToEnd` parks the card at its end once it has laid out. DEBUG only; in
/// release both the anchor and the modifier compile away to the view itself.
private let wordCardEndAnchorID = "wordCardEnd"
/// The top of the Tajweed page's LETTER BY LETTER card and of the Simple page, for `-scrollWordCardToPage`.
private let wordPageAnchorID = "wordPageTop"
/// The top of the LETTERS IN THIS WORD card, for `-scrollWordCardToLetters`.
private let wordLettersAnchorID = "wordLettersTop"
/// The tab bar and the page under it, for `-scrollWordCardToTabs` (any page: the anchors above sit
/// inside pages the lazy stack has not built while they are off screen).
private let wordTabsAnchorID = "wordTabsTop"

private extension View {
    func scrollsToWordCardEnd(_ proxy: ScrollViewProxy) -> some View {
        #if DEBUG
        return onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            if arguments.contains("-scrollWordCardToPage") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    proxy.scrollTo(wordPageAnchorID, anchor: .top)
                }
            }
            if arguments.contains("-scrollWordCardToTabs") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    proxy.scrollTo(wordTabsAnchorID, anchor: .top)
                }
            }
            if arguments.contains("-scrollWordCardToLetters") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    proxy.scrollTo(wordLettersAnchorID, anchor: .top)
                }
            }
            guard arguments.contains("-scrollWordCardToEnd") else { return }
            // Again once the riwayat comparison has landed and grown the card: one scroll at 1.5 s
            // left a slow comparison's blocks below the fold.
            for delay in [1.5, 4, 8] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    proxy.scrollTo(wordCardEndAnchorID, anchor: .bottom)
                }
            }
        }
        #else
        return self
        #endif
    }
}

/// "-wordCardTrace": stamps and per-piece timings for a word card on the console - the request, the
/// first body's pieces, the appear, the across-the-riwayat block - so a "double tap takes a while to
/// open the sheet" report (Abu, 2026-09-16) is measured, not guessed. Off (a bool check) in release.
enum WordCardTrace {
    static let enabled: Bool = {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-wordCardTrace")
        #else
        return false
        #endif
    }()

    static func stamp(_ what: String) {
        guard enabled else { return }
        print(String(format: "WORDCARD %@ t=%.3f", what, CFAbsoluteTimeGetCurrent()))
        fflush(stdout)
    }

    static func measure<T>(_ what: String, _ work: () -> T) -> T {
        guard enabled else { return work() }
        let start = CFAbsoluteTimeGetCurrent()
        let result = work()
        print(String(format: "WORDCARD %@ %.1f ms", what, (CFAbsoluteTimeGetCurrent() - start) * 1000))
        fflush(stdout)
        return result
    }
}

/// The word card a double tap opens: Tilawa's word study, brought over (Abu, 2026-10-01: "double
/// tapping a word and then being able to switch words and click on the root ... showing the whole
/// word and highlighting that one part, allowing me to switch to grammar ... roots and theme").
///
/// The card MOVES: the strip of the ayah's words, the Root page's occurrences and its other forms
/// all re-point it (`current`, a raw-token location) without closing, and the tab stays put. Under
/// the word: its transliteration and meaning, chips for its part of speech, root and verb form (each
/// opens its page), then pinned tabs: Meaning (the ayah with the word lit), Grammar (the word cut
/// into prefix / stem / suffix, the chosen part lit in the word above, and the analysis), Root
/// (every word of the root, a page at a time, and its other dictionary forms), Themes (the passage
/// and the ayah's topics), Tajweed, and Qiraat when the reader has qiraat on.
struct WordMeaningSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var speech = ArabicSpeech.shared
    @ObservedObject private var wordClips = WordClipPlayer.shared
    @Environment(\.presentationMode) private var presentationMode

    let surah: Surah
    let ayah: Ayah
    let word: String
    let meaning: String
    let position: Int
    let total: Int
    /// The page a door always opens the card on: Quran Words opens a word on its Root page, every ayah
    /// it is in. Nil in the readers, whose card opens on the page last open (`openingTab`).
    let startTab: WordStudyTab?
    /// How many times Quran Words says the word is used, when it opened the card: its lists group a word's
    /// forms otherwise than the Root page does, so the page gives that count beside its own.
    let countedUses: Int?

    /// Where the card is now; nil = the word that was tapped.
    @State private var current: WordLocation?
    @State private var tab: WordStudyTab
    /// The Grammar page's lit part (nil = the stem).
    @State private var selectedSegment: Int?
    /// The IN THIS AYAH row's sheet host (`ListedAyahRow`): the ⋯ menu's and the hold's sheets.
    @State private var rowSheet: AyahRowSheetRequest?
    /// The word Share was tapped on, as Share Word sends it.
    @State private var shared: SharedWord?
    /// The Tajweed tab's LETTER BY LETTER card, folded until Start or a letter opens it; held here so it
    /// stays open from word to word in this card.
    @State private var lettersOpen = false

    enum WordStudyTab: String, CaseIterable, Identifiable {
        // Simple right after Meaning: the word as it is read, before the grammar of it.
        case meaning, simple, grammar, root, themes, tajweed, qiraat
        var id: String { rawValue }

        var title: String {
            switch self {
            case .meaning: return String(localized: "Meaning")
            case .simple: return String(localized: "Simple")
            case .grammar: return String(localized: "Grammar")
            case .root: return String(localized: "Root")
            case .themes: return String(localized: "Themes")
            case .tajweed: return String(localized: "Tajweed")
            case .qiraat: return String(localized: "Qiraat")
            }
        }

    }

    /// The page last open in a reader's card, kept between cards and launches (Abu, 2026-12-21: "remember
    /// what the last tab we chose for double tap word"). The last one and never the most used one, so the
    /// card always comes back where it was left. The word and its meaning stand above the pages, so no
    /// page hides them.
    static let lastTabKey = "wordStudyLastTab"

    init(surah: Surah, ayah: Ayah, word: String, meaning: String, position: Int, total: Int,
         startTab: WordStudyTab? = nil, countedUses: Int? = nil) {
        self.surah = surah
        self.ayah = ayah
        self.word = word
        self.meaning = meaning
        self.position = position
        self.total = total
        self.startTab = startTab
        self.countedUses = countedUses
        _tab = State(initialValue: Self.openingTab(
            start: startTab,
            remembered: UserDefaults.standard.string(forKey: Self.lastTabKey),
            offersQiraat: Settings.shared.showQiraahDetails
        ))
    }

    /// The door's own page, else the remembered one while the card still has it: Qiraat goes with its
    /// switch, and Meaning stands in.
    static func openingTab(start: WordStudyTab?, remembered: String?, offersQiraat: Bool) -> WordStudyTab {
        let tab = start ?? remembered.flatMap(WordStudyTab.init(rawValue:)) ?? .meaning
        return tab == .qiraat && !offersQiraat ? .meaning : tab
    }

    /// The word located in the RAW (uncleaned) ayah text: the raw text is what the tajweed engine
    /// annotates and every word pack is aligned to.
    private typealias LocatedWord = (text: String, tokenIndex: Int, range: NSRange)

    /// The tapped word's raw token. `position` counts DISPLAY tokens, and clean mode deletes
    /// ornament-only tokens (the ۞ mark) outright, so the display index is walked over the raw
    /// tokens, skipping any token that vanishes under cleaning (the rule `WordByWordStore` aligns by).
    private var tappedLocation: WordLocation? {
        let rawText = ayah.rawArabicText(surahId: surah.id, qiraahOverride: "")
        let tokens = WordTokens.tokens(in: rawText)
        // Whether the text the tap landed on had lost its ornaments is read off the tap itself
        // (`total` counts the DISPLAY tokens), not off the app's Hide Tashkeel: an ayah's own pin
        // and a preview card's plain text both draw the ayah against that setting, and the walk
        // then landed one word off in every ayah that opens with ۞.
        let ornamentsDropped = total < tokens.count
        var displayIndex = 0
        for (index, token) in tokens.enumerated() {
            if ornamentsDropped && Self.isOrnament(token) { continue }
            displayIndex += 1
            if displayIndex == position {
                return WordLocation(surah: surah.id, ayah: ayah.id, token: index)
            }
        }
        return nil
    }

    private static func isOrnament(_ token: String) -> Bool {
        token.removingArabicDiacriticsAndSigns.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Everything the body shows about the word the card is on, resolved once per body.
    private struct Focus {
        let location: WordLocation
        let surah: Surah
        let ayah: Ayah
        let rawText: String
        let rawTokens: [String]
        let range: NSRange
        /// The word as the reader shows it (cleaned / dotless when the reader is).
        let shown: String
        let meaning: String
        let isTapped: Bool

        var located: LocatedWord { (rawText, location.token, range) }
        var rawToken: String { rawTokens[location.token] }
    }

    private func focus(at location: WordLocation, tapped: Bool) -> Focus? {
        let hereSurah = location.surah == surah.id ? surah : QuranData.shared.surah(location.surah)
        let hereAyah = (location.surah == surah.id && location.ayah == ayah.id)
            ? ayah : QuranData.shared.ayah(surah: location.surah, ayah: location.ayah)
        guard let hereSurah, let hereAyah else { return nil }
        let rawText = hereAyah.rawArabicText(surahId: hereSurah.id, qiraahOverride: "")
        let ranges = WordTokens.ranges(in: rawText)
        let tokens = WordTokens.tokens(in: rawText)
        guard ranges.count == tokens.count, tokens.indices.contains(location.token) else { return nil }
        let glosses = WordByWordStore.shared.glosses(surah: hereSurah.id, ayah: hereAyah.id)
        let gloss = (glosses?.indices.contains(location.token) ?? false) ? glosses![location.token] : ""
        return Focus(
            location: location, surah: hereSurah, ayah: hereAyah, rawText: rawText, rawTokens: tokens,
            range: ranges[location.token],
            shown: tapped ? word : displayForm(of: tokens[location.token]),
            meaning: tapped && !meaning.isEmpty ? meaning : gloss,
            isTapped: tapped
        )
    }

    /// A raw token as the reader draws it: without tashkeel in clean mode, without dots when dotless.
    private func displayForm(of token: String) -> String {
        settings.cleanedQuranArabic(token)
    }

    /// The word painted with its tajweed colors, when tajweed is on and paints anything here.
    private func tajweedStyledWord(_ focus: Focus) -> AttributedString? {
        guard settings.showTajweedColors, settings.isHafsDisplay,
              let styled = TajweedStore.shared.attributedText(
                  surah: focus.surah.id, ayah: focus.ayah.id, text: focus.rawText
              ) else { return nil }
        // By token, not by `focus.range`: that range is the RAW text's, and the painted text is the
        // reader's (see `WordTokens.styledToken`).
        return WordTokens.styledToken(focus.location.token, in: styled, expecting: focus.rawTokens.count)
    }

    /// The word with ONE part in the accent (the Grammar page's choice), the rest in the label color.
    private func segmentStyledWord(_ grammar: WordGrammar?, selected: Int?) -> AttributedString? {
        guard let grammar, grammar.isCutFromToken, grammar.segments.count > 1 else { return nil }
        let lit = selected ?? grammar.stem?.index
        let accent = UIColor(settings.accentColor.color)
        let out = NSMutableAttributedString()
        for segment in grammar.segments where !segment.form.isEmpty {
            out.append(NSAttributedString(string: segment.form, attributes: [
                .foregroundColor: segment.index == lit ? accent : UIColor.label.withAlphaComponent(0.55)
            ]))
        }
        return out.length > 0 ? AttributedString(out) : nil
    }

    /// The reader's own Quran face for Hafs, so the card matches the page it was opened from.
    private var hafsFontName: String { settings.quranArabicFontName(for: nil) }

    private func transliteration(_ focus: Focus) -> String {
        guard let latin = WordByWordStore.shared.transliterations(surah: focus.surah.id, ayah: focus.ayah.id),
              latin.indices.contains(focus.location.token) else { return "" }
        return latin[focus.location.token]
    }

    /// The rules on the word, tajweed colors on or off (Abu, 2026-12-13: "For seeing tajweed rules on each
    /// word you don't need to have tajweed colors on"): the card is where a reader asks, and the switch
    /// only says whether the page is painted. Each rule still shows its color here, as a legend does.
    private func wordRules(_ focus: Focus) -> [TajweedWordRule] {
        guard settings.isHafsDisplay else { return [] }
        return TajweedStore.shared.wordRules(
            surah: focus.surah.id, ayah: focus.ayah.id, text: focus.rawText, wordRange: focus.range
        )
    }

    private var tabs: [WordStudyTab] {
        WordStudyTab.allCases.filter { $0 != .qiraat || settings.showQiraahDetails }
    }

    var body: some View {
        let tapped = WordCardTrace.measure("body.rawWord") { tappedLocation }
        let here = current ?? tapped
        let focus = here.flatMap { self.focus(at: $0, tapped: $0 == tapped) }

        return SheetNavigationContainer {
            Group {
                if let focus {
                    studyBody(focus)
                } else {
                    // The tap could not be placed in the raw text (it never should): the word and its
                    // meaning, as the card always showed them.
                    VStack(spacing: 16) {
                        Text(word)
                            .font(.custom(hafsFontName, size: CGFloat(settings.fontArabicSize) + 16))
                        Text(meaning.isEmpty ? String(localized: "No meaning recorded for this word.") : meaning)
                            .font(.title3)
                            .leftToRightContent(!meaning.isEmpty)
                    }
                    .padding()
                }
            }
            .navigationTitle("Word Study")
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
            .listedAyahSheets($rowSheet)
        }
        .sheet(item: $shared) { word in
            ShareWordSheet(word: word)
                .smallMediumSheetPresentation(startLarge: true)
        }
        // Opens halfway like every other viewer (Abu, 2026-10-04: a double tap should not take over
        // the screen). The strip and the tabs sit below a medium fold, so drag up for the full card.
        .smallMediumSheetPresentation()
        .onAppear {
            WordCardTrace.stamp("appear")
            prewarmRiwayat(current ?? tappedLocation)
            #if DEBUG
            // "-wordStudyTab simple|grammar|root|themes|tajweed|qiraat": the card opens on that page.
            // "-wordStudyTabDelay <seconds>" switches to it that long after opening instead, as a reader's
            // tap would (the simulator cannot be tapped from a script).
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-wordStudyTab"), args.indices.contains(i + 1),
               let target = WordStudyTab(rawValue: args[i + 1]) {
                if let d = args.firstIndex(of: "-wordStudyTabDelay"), args.indices.contains(d + 1),
                   let seconds = Double(args[d + 1]) {
                    DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
                        WordCardTrace.stamp("tab.\(target.rawValue)")
                        tab = target
                    }
                } else {
                    tab = target
                }
            }
            #endif
        }
        .onDisappear {
            ArabicSpeech.shared.stop()
            // The card's own single word stops with it; an ayah's Play Word by Word run is not the card's.
            if WordClipPlayer.shared.current?.position != nil { WordClipPlayer.shared.stop() }
        }
        .onChange(of: current) { location in
            selectedSegment = nil
            prewarmRiwayat(location)
        }
        // However the page was reached, a pill or a chip under the word. A door with a page of its own
        // leaves the readers' alone.
        .onChange(of: tab) { page in
            if startTab == nil { UserDefaults.standard.set(page.rawValue, forKey: Self.lastTabKey) }
        }
    }

    /// Starts the Qiraat tab's comparison for the word on the card in the background, so the tab has it
    /// when it is opened instead of showing a spinner (Abu, 2026-12-12).
    private func prewarmRiwayat(_ location: WordLocation?) {
        guard settings.showQiraahDetails, let location,
              let focus = focus(at: location, tapped: location == tappedLocation) else { return }
        WordAcrossRiwayat.prewarm(
            WordAcrossRiwayat.Key(surah: focus.surah.id, ayah: focus.ayah.id, tag: Settings.Riwayah.hafsTag,
                                  tokenIndex: focus.location.token, word: focus.rawToken),
            sourceTokens: focus.rawTokens,
            places: QiraatPlacesStore.shared
        )
    }

    @ViewBuilder
    private func studyBody(_ focus: Focus) -> some View {
        let grammar = WordCardTrace.measure("body.grammar") {
            WordGrammarStore.shared.grammar(surah: focus.surah.id, ayah: focus.ayah.id,
                                            token: focus.location.token, tokenText: focus.rawToken)
        }
        let rootInfo = MorphologyStore.shared.root(surah: focus.surah.id, ayah: focus.ayah.id, token: focus.location.token)
        let lemmaInfo = MorphologyStore.shared.lemma(surah: focus.surah.id, ayah: focus.ayah.id, token: focus.location.token)
        let rules = WordCardTrace.measure("body.wordRules") { wordRules(focus) }
        let tajweedStyled = WordCardTrace.measure("body.tajweedStyledWord") { tajweedStyledWord(focus) }
        let heroStyled = tab == .grammar ? (segmentStyledWord(grammar, selected: selectedSegment) ?? tajweedStyled) : tajweedStyled
        let heroPlain = tab == .grammar && grammar?.isCutFromToken == true ? focus.rawToken : focus.shown
        let latin = transliteration(focus)
        let strip = stripWords(focus)
        let place = strip.firstIndex { $0.token == focus.location.token }.map { $0 + 1 } ?? position

        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14, pinnedViews: [.sectionHeaders]) {
                    VStack(spacing: 12) {
                        heading(focus, place: place, total: strip.count)

                        // The word, how it is SAID, then what it means (the order a reader works in),
                        // on one lit card (Abu, 2026-12-09: "make it look prettier and more pills and
                        // capsules").
                        VStack(spacing: 10) {
                            SelectableWordText(
                                styled: heroStyled,
                                plain: heroPlain,
                                font: UIFont(name: hafsFontName, size: CGFloat(settings.fontArabicSize) + 18)
                                    ?? .roundedSystemFont(ofSize: CGFloat(settings.fontArabicSize) + 18),
                                lineSpacing: 6
                            )
                            .id("hero-\(focus.location.id)-\(tab == .grammar ? (selectedSegment ?? -1) : -2)")

                            if !latin.isEmpty {
                                Text(latin)
                                    .font(.subheadline.italic().weight(.semibold))
                                    .foregroundColor(settings.accentColor.color)
                                    .multilineTextAlignment(.center)
                                    .textSelection(.enabled)
                                    .padding(.horizontal, 14)
                                    .frame(minHeight: 30)
                                    .background(ChipShape(.subheadline).fill(settings.accentColor.color.opacity(0.15)))
                                    .leftToRightContent()
                            }
                            // The English gloss keeps its own direction in the Arabic interface (its
                            // parentheses, "(of) Allah", would mirror otherwise); the empty notice follows
                            // the interface.
                            Text(focus.meaning.isEmpty ? String(localized: "No meaning recorded for this word.") : focus.meaning)
                                .font(.title3.weight(.semibold))
                                .foregroundColor(focus.meaning.isEmpty ? .secondary : .primary)
                                .multilineTextAlignment(.center)
                                .leftToRightContent(!focus.meaning.isEmpty)
                        }
                        .padding(.horizontal, 14)
                        .padding(.top, 10)
                        .padding(.bottom, 16)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 26, style: .continuous)
                                .fill(LinearGradient(colors: [settings.accentColor.color.opacity(0.17),
                                                              settings.accentColor.color.opacity(0.04)],
                                                     startPoint: .top, endPoint: .bottom))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 26, style: .continuous)
                                .strokeBorder(settings.accentColor.color.opacity(0.22), lineWidth: 1)
                        )

                        factChips(grammar: grammar, root: rootInfo?.root)
                        actionRow(focus)

                        signsCard(focus)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal)

                    wordStrip(strip, focus: focus)

                    Section(header: tabBar) {
                        page(focus, grammar: grammar, rules: rules, styled: tajweedStyled,
                             root: rootInfo?.root.letters, lemma: lemmaInfo?.lemma.text)
                            .padding(.horizontal)
                    }
                    #if DEBUG
                    // A direct child of the lazy stack, so a scroll reaches it before it is built.
                    .id(wordTabsAnchorID)
                    #endif

                    Color.clear.frame(height: 1).id(wordCardEndAnchorID)
                }
                .padding(.vertical, 8)
                .scrollsToWordCardEnd(proxy)
            }
        }
    }

    // MARK: Pieces

    /// What the word's sign asks of the reciter, under its meaning on every page of the card (Abu,
    /// 2026-12-06: "if there's a stop sign then explain what the stop sign is or any other sign").
    @ViewBuilder
    private func signsCard(_ focus: Focus) -> some View {
        let signs = WordSigns.signs(tokens: focus.rawTokens, index: focus.location.token)
        if !signs.isEmpty {
            StudyCard(title: signs.count == 1 ? String(localized: "SIGN ON THIS WORD") : String(localized: "SIGNS ON THIS WORD")) {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(signs) { sign in
                        // What it asks, here; how often and where it comes, the sign in an ayah and the
                        // door to every other one, on a tap.
                        ExplainButton(term: .sign(sign.key)) {
                            ExplainMark(alignment: .top) { signRow(sign) }
                        }
                    }
                }
            }
            .padding(.top, 2)
        }
    }

    private func signRow(_ sign: StopSignInfo) -> some View {
        let accent = settings.accentColor.color
        return VStack(alignment: .leading, spacing: 10) {
            // In Arabic and Urdu the title already is the Arabic term.
            LegendCardHeader(title: sign.title,
                             arabic: AppLanguage.isArabicScript ? nil : sign.arabicName,
                             subtitle: AppLanguage.isArabicScript ? nil : sign.transliteration) {
                StopSignGlyph(sign: sign, size: 40, fallback: .title.weight(.semibold), accent: accent)
            }
            QuotedArabicText(sign.meaning, .subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func heading(_ focus: Focus, place: Int, total: Int) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Text("\(focus.surah.displayName) \(focus.surah.id):\(focus.ayah.id)")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(settings.accentColor.color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 12)
                .frame(minHeight: 30)
                .background(Capsule().fill(settings.accentColor.color.opacity(0.15)))
            Spacer(minLength: 6)
            Text("Word \(place) of \(total)")
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(minHeight: 26)
                .background(Capsule().fill(Color.primary.opacity(0.08)))
        }
    }

    /// Part of speech, root and verb form under the word: the answers a reader looks for first,
    /// each a door into the page that explains it.
    @ViewBuilder
    private func factChips(grammar: WordGrammar?, root: MorphologyStore.Root?) -> some View {
        let chips: (pos: String?, form: String?) = grammar.map(WordGrammarText.chips) ?? (pos: nil, form: nil)
        // The rest of the analysis as lighter pills (tense, voice, person, case, ...): the Grammar
        // page's own facts, so a pill says nothing that page does not. Part of speech, root and verb
        // form are the chips already; the dictionary form is the Grammar page's to show.
        let skipped: Set<String> = [String(localized: "Part of speech"), String(localized: "Root"),
                                    String(localized: "Dictionary form"), String(localized: "Verb form")]
        let more = grammar.map { WordGrammarText.facts($0, root: nil, lemma: nil) }?
            .filter { !skipped.contains($0.label) && !$0.arabic } ?? []
        if chips.pos != nil || root != nil || chips.form != nil || !more.isEmpty {
            CenteredPillFlow(spacing: 7) {
                if let pos = chips.pos {
                    factChip(title: pos, arabic: nil, target: .grammar)
                }
                if let form = chips.form {
                    factChip(title: form, arabic: nil, target: .grammar)
                }
                ForEach(more) { fact in
                    detailPill(fact.value)
                }
                if let root {
                    factChip(title: String(localized: "Root"), arabic: root.letters, target: .root)
                }
            }
            .lineLimit(1)
        }
    }

    /// One more fact about the word, quieter than the chips that open a page: it opens the Grammar page,
    /// where it is explained.
    private func detailPill(_ value: String) -> some View {
        Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.2)) { tab = .grammar }
        } label: {
            Text(value.capitalizingFirstLetter)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary.opacity(0.85))
                .padding(.horizontal, 11)
                .frame(minHeight: 30)
                .background(ChipShape(.caption).fill(Color.primary.opacity(0.08)))
                .overlay(ChipShape(.caption).strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Opens the \(WordStudyTab.grammar.title) page"))
    }

    private func factChip(title: String, arabic: String?, target: WordStudyTab) -> some View {
        Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.2)) { tab = target }
        } label: {
            HStack(spacing: 6) {
                Text(title)
                    .font(.caption.weight(.semibold))
                if let arabic {
                    Text(arabic)
                        .font(.custom(hafsFontName, size: 16))
                        .arabicFontDesign(custom: true)
                }
            }
            .foregroundColor(tab == target ? .white : settings.accentColor.color)
            .padding(.horizontal, 12)
            .frame(minHeight: 30)
            .background(
                ChipShape(.headline).fill(tab == target ? settings.accentColor.color : settings.accentColor.color.opacity(0.15))
            )
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the \(target.title) page")
    }

    /// The word's quran.com position (1-based) in the Hafs text: the per-word clip's number. Nil for
    /// a token the source never counts (an ornament), which has no clip.
    private static func clipPosition(of focus: Focus) -> Int? {
        let index = QuranWords.ranges(in: focus.rawText).firstIndex { NSEqualRanges($0, focus.range) }
        return index.map { $0 + 1 }
    }

    /// Listen plays quran.com's recording of this one word (the same voice as Play Word by Word), lit
    /// in the reader behind the card; the system voice reads it only when the clip cannot play (no
    /// network, nothing cached) or the word has no clip.
    private func actionRow(_ focus: Focus) -> some View {
        let clipPosition = Self.clipPosition(of: focus)
        let speechAvailable = ArabicSpeech.shared.isAvailable
        let speaking = speech.currentText == focus.rawToken || speech.currentText == focus.shown
        let clipPlaying = clipPosition.map { wordClips.isPlaying(surah: focus.surah.id, ayah: focus.ayah.id, position: $0) } ?? false
        let listening = speaking || clipPlaying
        // Three to a row; at the large text sizes they wrap rather than lose their words.
        return CenteredPillFlow(spacing: 10) {
            if clipPosition != nil || speechAvailable {
                actionButton(listening ? String(localized: "Stop") : String(localized: "Listen"), system: listening ? "stop.fill" : "speaker.wave.2.fill") {
                    settings.hapticFeedback()
                    if listening {
                        if speaking { ArabicSpeech.shared.stop() }
                        if clipPlaying { WordClipPlayer.shared.stop() }
                    } else if let clipPosition {
                        ArabicSpeech.shared.stop()
                        let spoken = focus.shown
                        WordClipPlayer.shared.playWord(surah: focus.surah.id, ayah: focus.ayah.id, position: clipPosition) {
                            if ArabicSpeech.shared.isAvailable { ArabicSpeech.shared.speak(spoken) }
                        }
                    } else {
                        ArabicSpeech.shared.speak(focus.shown)
                    }
                }
            }
            actionButton(String(localized: "Copy"), system: "doc.on.doc") {
                settings.hapticFeedback()
                AppClipboard.copy(focus.meaning.isEmpty
                    ? focus.shown
                    : "\(focus.shown): \(focus.meaning)\n\(focus.surah.displayName) \(focus.surah.id):\(focus.ayah.id)")
            }
            actionButton(String(localized: "Share"), system: "square.and.arrow.up") {
                settings.hapticFeedback()
                shared = SharedWord.make(surah: focus.surah, ayah: focus.ayah, token: focus.location.token,
                                         text: focus.shown, meaning: focus.meaning)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    /// One chip per word of the ayah (ornaments like ۞ skipped), word 1 on the RIGHT as the line
    /// reads; the card's word is filled and kept centred.
    private struct StripWord: Identifiable {
        let token: Int
        let text: String
        var id: Int { token }
    }

    private func stripWords(_ focus: Focus) -> [StripWord] {
        focus.rawTokens.enumerated().compactMap { index, token in
            Self.isOrnament(token) ? nil : StripWord(token: index, text: displayForm(of: token))
        }
    }

    private func wordStrip(_ words: [StripWord], focus: Focus) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("WORDS IN THIS AYAH")
                .font(.caption2.weight(.semibold))
                .tracking(AppLanguage.letterSpacing(0.8))
                .foregroundStyle(.secondary)
                .padding(.horizontal)

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(words) { word in
                            let isOn = word.token == focus.location.token
                            Button {
                                settings.hapticFeedback()
                                current = WordLocation(surah: focus.surah.id, ayah: focus.ayah.id, token: word.token)
                            } label: {
                                Text(word.text)
                                    .font(.custom(hafsFontName, size: 22))
                                    .arabicFontDesign(custom: true)
                                    .foregroundColor(isOn ? .white : .primary)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 2)
                                    .frame(minHeight: 46)
                                    .background(
                                        Capsule()
                                            .fill(isOn ? settings.accentColor.color : Color.primary.opacity(0.07))
                                    )
                                    .overlay(Capsule().strokeBorder(Color.primary.opacity(isOn ? 0 : 0.08), lineWidth: 0.5))
                            }
                            .buttonStyle(.plain)
                            .id(word.token)
                            .accessibilityLabel(word.text)
                            .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
                        }
                    }
                    .padding(.horizontal)
                }
                .environment(\.layoutDirection, .rightToLeft)
                .onAppear { proxy.scrollTo(focus.location.token, anchor: .center) }
                .onChange(of: focus.location) { location in
                    withAnimation(.easeInOut(duration: 0.25)) { proxy.scrollTo(location.token, anchor: .center) }
                }
            }
        }
    }

    /// The pinned tab pills, on the bar material so the pages scroll cleanly under them. Titles only
    /// (icons pushed the fifth tab off the edge), and the chosen one is scrolled into view.
    private var tabBar: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(tabs) { item in
                        let isOn = item == tab
                        Button {
                            settings.hapticFeedback()
                            withAnimation(.easeInOut(duration: 0.2)) { tab = item }
                        } label: {
                            Text(item.title)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .foregroundColor(isOn ? .white : settings.accentColor.color)
                                .padding(.horizontal, 13)
                                .frame(minHeight: 36)
                                .background(
                                    Capsule().fill(isOn ? settings.accentColor.color : settings.accentColor.color.opacity(0.12))
                                )
                        }
                        .buttonStyle(.plain)
                        .id(item)
                        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
            .onAppear { proxy.scrollTo(tab, anchor: .center) }
            .onChange(of: tab) { item in
                withAnimation(.easeInOut(duration: 0.2)) { proxy.scrollTo(item, anchor: .center) }
            }
        }
        .background(.bar)
    }

    // MARK: Pages

    /// A page's identity: the page AND the word. The word alone was the same id on Simple, Tajweed and
    /// Qiraat, and the lazy stack they sit in keeps the view it already has for an id it knows, so
    /// tapping Simple from Qiraat left the readings on screen (Abu, 2026-12-23: "When I click on simple
    /// for double tap word it shows qiraat").
    private struct PageID: Hashable {
        let tab: WordStudyTab
        let word: WordLocation
    }

    private func pageID(_ focus: Focus) -> PageID { PageID(tab: tab, word: focus.location) }

    @ViewBuilder
    private func page(_ focus: Focus, grammar: WordGrammar?, rules: [TajweedWordRule],
                      styled: AttributedString?, root: String?, lemma: String?) -> some View {
        switch tab {
        case .meaning:
            meaningPage(focus, styled: styled)
        case .simple:
            WordSimplePage(
                word: focus.rawToken,
                transliteration: WordByWordStore.shared.transliterations(surah: focus.surah.id, ayah: focus.ayah.id)
                    .flatMap { $0.indices.contains(focus.location.token) ? $0[focus.location.token] : nil },
                fontName: hafsFontName,
                startVowel: startVowel(focus),
                passage: WordSimplePage.Passage(surah: focus.surah.id, ayah: focus.ayah.id,
                                                text: focus.rawText, range: focus.range)
            )
            .id(pageID(focus))
            .background(Color.clear.id(wordPageAnchorID))
        case .grammar:
            WordGrammarPage(grammar: grammar, root: root, lemma: lemma, fontName: hafsFontName,
                            selected: $selectedSegment)
        case .root:
            if MorphologyStore.isBundled {
                WordRootPage(location: focus.location, fontName: hafsFontName, grammar: grammar,
                             countedUses: current == nil ? countedUses : nil) { location in
                    withAnimation(.easeInOut(duration: 0.2)) { current = location }
                }
            }
        case .themes:
            themesPage(focus)
        case .tajweed:
            tajweedPage(rules, focus: focus)
        case .qiraat:
            if settings.showQiraahDetails {
                WordAcrossRiwayatSection(
                    surah: focus.surah,
                    ayah: focus.ayah,
                    tag: Settings.Riwayah.hafsTag,
                    // The RAW token, like every other riwayah's spelling in the block: the
                    // displayed form loses its tashkeel under Hide Tashkeel, and Hafs's own row
                    // then stood apart from the riwayat that print the word identically, tinted
                    // as "differs from Hafs".
                    word: focus.rawToken,
                    tokenIndex: focus.location.token,
                    sourceTokens: focus.rawTokens
                )
                // One identity per word. The block compares on appear and keeps the result in its
                // own state, so when the strip moved the card to another word it went on showing
                // the first word's readings.
                .id(pageID(focus))
            }
        }
    }

    private func meaningPage(_ focus: Focus, styled: AttributedString?) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // The whole ayah, the word lit inside it, so the word is never read out of its sentence.
            // The reader's own row (`ListedAyahRow`): the ⋯ and the hold carry Share, Copy, Tafsir
            // and the rest, as everywhere else an ayah is shown.
            StudyCard(title: String(localized: "IN THIS AYAH")) {
                ListedAyahRow(surah: focus.surah, ayah: focus.ayah, markedWords: [focus.location.token], sheet: $rowSheet)
            }

            // Word-by-word glosses are their own scholarly work (a literal rendering of each word in
            // place), not an excerpt of the flowing translation, so they carry their own attribution.
            Text("Word-by-word meanings from the Quranic Arabic Corpus, via Quran.com. They render each word literally and in place, so they read differently from the flowing translation.")
                .font(.caption2)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            BeginnerLettersSection(
                styled: styled,
                word: focus.shown,
                fontName: hafsFontName,
                fontSize: CGFloat(settings.fontArabicSize) + 8
            )
        }
    }

    @ViewBuilder
    private func themesPage(_ focus: Focus) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // The ayah sheet's Themes and Topics, drawn the same (Abu, 2026-12-13: "Themes looks ugly for
            // double tap word and hold down ayah").
            AyahInsightsCard(surah: focus.surah, ayah: focus.ayah)

            // A door on the pill the ayah sheet's doors wear (All Readings and Notes).
            NavigationLink {
                LazyDestination {
                    ThemesBrowseView(onOpenAyah: { _, _ in })
                }
            } label: {
                AyahSheetPillLabel(title: String(localized: "Browse Every Theme of the Quran"), systemImage: "square.grid.2x2")
            }
            .buttonStyle(.plain)
            .ayahSheetPillGlass()

            Text("Themes belong to the ayah and its passage: every word of this ayah shares them.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func tajweedPage(_ rules: [TajweedWordRule], focus: Focus) -> some View {
        // What the colors do not say about this word: the rules with no color of their own, and how
        // the word starts and stops (Abu, 2026-12-07). Read off the Hafs text, colors on or off.
        let notes = settings.isHafsDisplay
            ? TajweedStore.shared.readingNotes(surah: focus.surah.id, ayah: focus.ayah.id, text: focus.rawText, wordRange: focus.range)
            : []
        // What sets each rule off, and the letter groups behind it (Abu, 2026-12-09: "mention what makes the
        // rule happen like if yarmaloon and whatnot and if I tap on it it explains it").
        let causes = settings.isHafsDisplay
            ? TajweedStore.shared.ruleCauses(surah: focus.surah.id, ayah: focus.ayah.id, text: focus.rawText, wordRange: focus.range)
            : [:]
        let weights = settings.isHafsDisplay
            ? TajweedStore.shared.letterWeights(text: focus.rawText, wordRange: focus.range)
            : []
        // The word a letter (or a rule) at a time, the rest greyed (Abu, 2026-12-09: "allow me to go letter
        // by letter graying out eveyrnting but the letter and showing what all the rules are there"). First,
        // and folded until Start or a letter opens it (2026-12-12): folded it is a line, the letters and two
        // buttons, so the rules still show right under it.
        if settings.isHafsDisplay {
            WordLetterWalkthrough(
                steps: TajweedStore.shared.wordSteps(surah: focus.surah.id, ayah: focus.ayah.id, text: focus.rawText,
                                                     wordRange: focus.range, painted: true),
                causes: causes,
                notes: notes,
                weights: weights,
                endsAyah: focus.location.token == focus.rawTokens.count - 1,
                fontName: hafsFontName,
                isOpen: $lettersOpen
            )
            .id(pageID(focus))
            .background(Color.clear.id(wordPageAnchorID))
        }
        if !settings.isHafsDisplay {
            StudyCard(title: String(localized: "TAJWEED IN THIS WORD")) {
                Text("The rules on each word are given for Hafs an Asim. Switch the Quran tab back to it to see them.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } else if rules.isEmpty {
            // A word with no color can still carry a rule (the clear noon and meem of أَنۡعَمۡتَ): the
            // notes below say so, and "no rule" over them would contradict them.
            if notes.isEmpty {
                StudyCard(title: String(localized: "TAJWEED IN THIS WORD")) {
                    EmptyStateView("No tajweed rule falls on this word.", symbol: "paintpalette")
                }
            }
        } else {
            // The rules this word carries, matching the colors painted on it: a per-word legend, each
            // rule with the letters it is painted on (Abu, 2026-11-29: "say which letter has the tajweed
            // rule").
            let letters = TajweedStore.shared.wordRuleLetters(
                surah: focus.surah.id, ayah: focus.ayah.id, text: focus.rawText, wordRange: focus.range
            )
            StudyCard(title: String(localized: "TAJWEED IN THIS WORD")) {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(rules) { rule in
                        VStack(alignment: .leading, spacing: 8) {
                            ExplainedRuleRow(ruleID: rule.legendRuleID(cause: causes[rule]), focus: causes[rule]?.legendFocus, lessonID: rule.lessonID) {
                                HStack(alignment: .top, spacing: 10) {
                                    Circle()
                                        .fill(rule.color)
                                        .frame(width: 12, height: 12)
                                        .padding(.top, 5)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(rule.englishTitle)
                                            .font(.subheadline.weight(.medium))
                                        Text(causes[rule]?.named?.name ?? rule.transliteration)
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                        // How long it is held (2026-12-13), the legend's own count.
                                        if let count = rule.countLabel {
                                            Label(count, systemImage: "timer")
                                                .font(.caption.weight(.medium))
                                                .foregroundColor(.primary)
                                                .padding(.top, 3)
                                        }
                                        if let on = letters[rule], !on.isEmpty {
                                            letterChips(on, color: rule.color)
                                                .padding(.top, 5)
                                        }
                                    }
                                    Spacer()
                                    Text(causes[rule]?.named?.arabic ?? rule.arabicTitle)
                                        .arabicName(.subheadline)
                                        .foregroundColor(rule.color)
                                }
                            }
                            if let cause = causes[rule] {
                                causeView(cause, color: rule.color)
                                    // Under the rule's name, past its color dot.
                                    .padding(.leading, 22)
                            }
                        }
                    }
                    // What a count is, once, under the rules that have one.
                    if rules.contains(where: { $0.countLabel != nil }) {
                        Text("One count is about as long as a short vowel, or the time it takes to fold or unfold a finger at an even pace.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        // The rules that paint nothing stand right under the ones that do (2026-12-29). They were three cards
        // down, so on Allah's name the note that its first laam is not read was off the screen (Abu: "at least
        // say the first laam is silent").
        notesCard(String(localized: "READING NOTES"), notes.filter { $0.group == .reading })
        // Each letter in the shape it takes here, and the ones worth a word: the taa marbuuTah, a yaa
        // or an alif maqSoorah, a letter stacked over a haa.
        if settings.isHafsDisplay {
            WordLettersCard(word: focus.rawToken,
                            endsAyah: focus.location.token == focus.rawTokens.count - 1,
                            fontName: hafsFontName,
                            steps: TajweedStore.shared.wordSteps(surah: focus.surah.id, ayah: focus.ayah.id, text: focus.rawText,
                                                                 wordRange: focus.range, painted: true))
                .background(Color.clear.id(wordLettersAnchorID))
        }
        // Every raa, heavy letter and laam of Allah's name in the word, heavy or light and why, colors
        // on or off: the Hafs reading the colors are painted from.
        if settings.isHafsDisplay {
            if !weights.isEmpty {
                StudyCard(title: String(localized: "HEAVY AND LIGHT")) {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(weights) { weight in
                            ExplainedRuleRow(ruleID: weight.legendRuleID, focus: weight.legendFocus, lessonID: weight.lessonID) {
                                weightRow(weight)
                            }
                        }
                    }
                }
            }
        }
        notesCard(String(localized: "IF YOU START ON THIS WORD"), notes.filter { $0.group == .starting })
        notesCard(String(localized: "IF YOU STOP ON THIS WORD"), notes.filter { $0.group == .stopping })
    }

    /// The vowel the word's opening connecting alif is started with, from the engine's precomputed dot
    /// notation (`WaslSignStore`): the Simple page writes that alif as a hamza with it.
    private func startVowel(_ focus: Focus) -> UInt32? {
        let before = (focus.rawText as NSString).substring(to: focus.range.location)
        let wordIndex = before.unicodeScalars.filter { $0.value == 0x20 }.count
        return WaslSignStore.shared.hafsStartVowel(surah: focus.surah.id, ayah: focus.ayah.id, wordIndex: wordIndex)
    }

    @ViewBuilder
    private func notesCard(_ title: String, _ notes: [TajweedReadingNote]) -> some View {
        if !notes.isEmpty {
            StudyCard(title: title) {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(notes) { note in
                        ExplainedRuleRow(ruleID: note.legendRuleID, focus: note.legendFocus, lessonID: note.lessonID) {
                            noteRow(note)
                        }
                    }
                }
            }
        }
    }

    /// One reading note: the letter on a plain tile (a note has no color of its own), the rule in
    /// English with its Arabic name beside it, then what to do.
    private func noteRow(_ note: TajweedReadingNote) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(note.letter)
                .font(Font.arabic(hafsFontName, size: 24))
                .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                .foregroundColor(.primary)
                .frame(minWidth: 44)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.secondary.opacity(0.12))
                )
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(note.title)
                        .font(.subheadline.weight(.medium))
                    Spacer(minLength: 0)
                    if !note.arabicTerm.isEmpty {
                        Text(note.arabicTerm)
                            .arabicName(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
                // The Arabic interface names a rule once, by its Arabic name.
                if !note.term.isEmpty, !AppLanguage.isArabicScript {
                    Text(note.term)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                QuotedArabicText(note.detail, .caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 1)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Why a rule is on the word: the letter it is painted on and the letter that sets it off, in reading
    /// order (right to left, an arrow from one to the next), the reason in a sentence, and the letter
    /// groups behind it as pills that explain themselves when tapped.
    private func causeView(_ cause: TajweedRuleCause, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if cause.letters.count > 1 {
                HStack(spacing: 6) {
                    // Laid out left to right from the LAST letter, so the first sits on the right.
                    ForEach(Array(cause.letters.enumerated().reversed()), id: \.offset) { index, letter in
                        Text(letter)
                            .font(Font.arabic(hafsFontName, size: 20))
                            .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                            .foregroundColor(index == cause.paintedIndex ? color : .primary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 1)
                            .background(Capsule().fill((index == cause.paintedIndex ? color : Color.secondary).opacity(0.13)))
                        if index > 0 {
                            Image(systemName: "arrow.left")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    if cause.crossesWords {
                        Text("across two words")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .environment(\.layoutDirection, .leftToRight)
                .accessibilityHidden(true)
            }
            Text(cause.reason)
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            LetterFamilyPills(ids: cause.familyIDs, tint: color)
        }
    }

    /// "Falls on" and the word's letters a rule is painted on, each in its own chip so no bidi pass can
    /// reorder Arabic letters run together with Latin punctuation. Only what the rule paints wears its
    /// color: the dagger alif of رَٰ for a tiny madd, not the raa it sits on.
    private func letterChips(_ letters: [TajweedRuleLetter], color: Color) -> some View {
        HStack(spacing: 6) {
            // Not "On": that key is the switch state ("مفعّل") in every language.
            Text("Falls on")
                .font(.caption)
                .foregroundColor(.secondary)
            ForEach(Array(letters.enumerated()), id: \.offset) { _, letter in
                Text(paintedLetter(letter, color: color))
                    .font(Font.arabic(hafsFontName, size: 20))
                    .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(color.opacity(0.14)))
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func paintedLetter(_ letter: TajweedRuleLetter, color: Color) -> AttributedString {
        var out = AttributedString()
        for (index, scalar) in letter.text.unicodeScalars.enumerated() {
            var piece = AttributedString(String(scalar))
            piece.foregroundColor = letter.painted.contains(index) ? color : .primary
            out += piece
        }
        return out
    }

    /// One letter's weight: the letter in the tafkheem color when heavy (paler at its lightest), plain
    /// when light, then what it is and why.
    private func weightRow(_ weight: TajweedLetterWeight) -> some View {
        let heavyColor = TajweedLegendCategory.tafkhim.color
        let color: Color = switch weight.kind {
        case .heavy: heavyColor
        case .heavyLighter: heavyColor.opacity(0.8)
        case .heavyLightest: heavyColor.opacity(0.6)
        case .light: .primary
        }
        return HStack(alignment: .top, spacing: 12) {
            Text(weight.letter)
                .font(Font.arabic(hafsFontName, size: 24))
                .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                .foregroundColor(color)
                .frame(minWidth: 44)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill((weight.kind == .light ? Color.secondary : heavyColor).opacity(0.12))
                )
            VStack(alignment: .leading, spacing: 2) {
                Text(weight.title)
                    .font(.subheadline.weight(.medium))
                Text(weight.reason)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private func actionButton(_ title: String, system: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: system)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 18)
                .frame(minHeight: 40, maxHeight: .infinity)
                .background(
                    ChipShape(.subheadline).fill(settings.accentColor.color.opacity(0.15))
                )
                .overlay(ChipShape(.subheadline).strokeBorder(settings.accentColor.color.opacity(0.25), lineWidth: 1))
                .foregroundColor(settings.accentColor.color)
        }
        .buttonStyle(.plain)
    }
}

/// Pills in rows, each row centred and one height: the word card's facts under its hero, and its buttons.
private struct CenteredPillFlow: Layout {
    var spacing: CGFloat = 6

    private func rows(_ subviews: Subviews, width: CGFloat) -> [[(index: Int, size: CGSize)]] {
        var rows: [[(index: Int, size: CGSize)]] = [[]]
        var x: CGFloat = 0
        for index in subviews.indices {
            var size = subviews[index].sizeThatFits(.unspecified)
            size.width = min(size.width, width)
            if !rows[rows.count - 1].isEmpty, x + size.width > width {
                rows.append([])
                x = 0
            }
            rows[rows.count - 1].append((index, size))
            x += size.width + spacing
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var height: CGFloat = 0
        var widest: CGFloat = 0
        let all = rows(subviews, width: width)
        for (index, row) in all.enumerated() {
            var rowWidth: CGFloat = 0
            var rowHeight: CGFloat = 0
            for item in row {
                rowWidth += item.size.width
                rowHeight = max(rowHeight, item.size.height)
            }
            rowWidth += spacing * CGFloat(max(row.count - 1, 0))
            widest = max(widest, rowWidth)
            height += rowHeight + (index > 0 ? spacing : 0)
        }
        return CGSize(width: proposal.width ?? widest, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(subviews, width: bounds.width) {
            var rowWidth: CGFloat = 0
            var rowHeight: CGFloat = 0
            for item in row {
                rowWidth += item.size.width
                rowHeight = max(rowHeight, item.size.height)
            }
            rowWidth += spacing * CGFloat(max(row.count - 1, 0))
            var x = bounds.minX + (bounds.width - rowWidth) / 2
            for item in row {
                subviews[item.index].place(at: CGPoint(x: x, y: y + rowHeight / 2), anchor: .leading,
                                           proposal: ProposedViewSize(width: item.size.width, height: rowHeight))
                x += item.size.width + spacing
            }
            y += rowHeight + spacing
        }
    }
}

// MARK: - The riwayah word card

/// The word a reader tapped in a NON-Hafs riwayah. There is no gloss pack for these texts (the
/// meanings are Hafs-token-aligned), so the card's job is different: name the riwayah's own rules
/// on this word - what the colors mean and how the word is recited - and show the Hafs counterpart
/// underneath, aligned word-by-word through the ayah alignment.
struct RiwayahTappedWord: Identifiable, Equatable {
    let index: Int
    let word: String
    let total: Int
    let tag: String

    var id: Int { index }
}

struct RiwayahWordSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var speech = ArabicSpeech.shared

    let surah: Surah
    let ayah: Ayah
    let tag: String
    let word: String
    /// Zero-based DISPLAY token index of the tapped word.
    let index: Int
    let total: Int

    private var isSpeakingThis: Bool { speech.currentText == word }

    /// The tapped word located in the RAW (uncleaned) riwayah text - the text the pack's word
    /// indices and letter extents address. Same display-index-over-raw-tokens walk as the Hafs
    /// card: clean mode deletes ornament-only tokens, so the display index skips them.
    private var rawWord: (text: String, tokenIndex: Int, range: NSRange)? {
        let rawText = ayah.rawArabicText(surahId: surah.id, qiraahOverride: tag)
        let ranges = WordTokens.ranges(in: rawText)
        let tokens = WordTokens.tokens(in: rawText)
        guard ranges.count == tokens.count else { return nil }

        // Same rule as the Hafs card: `total` counts the DISPLAY tokens, so it says whether the
        // tapped text had dropped its ornaments; the app's Hide Tashkeel does not (an ayah's own
        // pin, or a preview card's plain text, draws against it).
        let ornamentsDropped = total < tokens.count
        var displayIndex = -1
        for (rawIndex, token) in tokens.enumerated() {
            let visible = !token.removingArabicDiacriticsAndSigns
                .trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            if !visible && ornamentsDropped { continue }
            displayIndex += 1
            if displayIndex == index {
                return (rawText, rawIndex, ranges[rawIndex])
            }
        }
        return nil
    }

    /// The word painted the way THIS riwayah's print colors it. Painted unconditionally (the card
    /// doubles as the word's legend), honouring only the reader's hidden-rule choices.
    private var styledWord: AttributedString? {
        guard let located = rawWord,
              let styled = QiraahTajweedStore.shared.attributedText(
                  tag: tag, surah: surah.id, ayah: ayah.id, displayText: located.text,
                  hiddenRules: settings.riwayahTajweedHiddenRuleSet,
                  reading: settings.riwayahReadingRules
              ) else { return nil }
        let ns = NSAttributedString(styled)
        guard located.range.location + located.range.length <= ns.length else { return nil }
        return AttributedString(ns.attributedSubstring(from: located.range))
    }

    /// The riwayah rules this word carries, resolved through the pack's own legend - the names,
    /// the colors, and the how-to-recite descriptions, in legend order.
    private var wordRuleEntries: [QiraahTajweedStore.LegendEntry] {
        guard let located = rawWord,
              let rules = QiraahTajweedStore.shared.wordRules(tag: tag, surah: surah.id, ayah: ayah.id),
              let wordRules = rules[located.tokenIndex], !wordRules.isEmpty else { return [] }
        let legend = QiraahTajweedStore.shared.legend(for: tag)
        let hidden = settings.riwayahTajweedHiddenRuleSet
        var seen = Set<String>()
        var out: [QiraahTajweedStore.LegendEntry] = []
        for entry in legend where !hidden.contains(entry.key) {
            guard wordRules.contains(where: { $0.letter == entry.letter }), seen.insert(entry.key).inserted else { continue }
            out.append(entry)
        }
        return out
    }

    /// One titled list of rules on the word's card.
    private func wordRuleList(_ title: String, beta: Bool = false, @ViewBuilder rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()
                .padding(.bottom, 4)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(title)
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
                // The reading rules are worked out, not a print's: beta, as their switch in the Legend says.
                if beta { BetaBadge() }
            }
            rows()
        }
        .padding(.top, 4)
    }

    /// One rule on the word's card: its color, its two names, and how it is recited.
    /// `hafs`: what Hafs does where another riwayah's rule stands, under it as on the Legend's cards.
    private func wordRuleRow(color: Color, english: String, arabic: String, description: String, hafs: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 10) {
                Circle()
                    .fill(color)
                    .frame(width: 12, height: 12)
                Text(english)
                    .font(.subheadline)
                    .fontWeight(.medium)
                Spacer()
                Text(arabic)
                    .arabicName(.subheadline)
                    .foregroundColor(color)
            }
            if !description.isEmpty {
                Text(description)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let hafs { QiraahHafsLine(text: hafs).padding(.top, 3) }
        }
    }

    /// The reading rules that show on this word, in the Legend's order: none while Reading Rules are
    /// off, and never a rule whose letter the print's own color covers.
    private var wordReadingRules: [TajweedLegendCategory] {
        guard let showing = settings.riwayahReadingRules, let located = rawWord else { return [] }
        let shown = QiraahTajweedStore.shared.shownReadingRules(
            tag: tag, surah: surah.id, ayah: ayah.id, text: located.text,
            hiddenRules: settings.riwayahTajweedHiddenRuleSet, reading: showing.rules)
        let end = min(located.range.location + located.range.length, shown.count)
        guard located.range.location < end else { return [] }
        let found = Set(shown[located.range.location..<end].compactMap { $0?.rawValue })
        return TajweedLegendCategory.allCases.filter { found.contains($0.rawValue) }
    }

    // MARK: Hafs counterpart

    /// The tapped word placed in the Hafs text: which Hafs ayah(s) this ayah spans, and which of
    /// their words this one answers to. Also what the across-the-riwayat block is built from.
    private var wordContext: WordAcrossRiwayat.Context? {
        guard let located = rawWord else { return nil }
        return WordAcrossRiwayat.context(
            surah: surah.id, ayahNumber: ayah.id, tag: tag,
            tokenIndex: located.tokenIndex,
            sourceTokens: WordTokens.tokens(in: located.text)
        )
    }

    /// The Hafs word(s) this riwayah word corresponds to. A word absent from Hafs (or unmappable)
    /// returns nil - the card says so instead of guessing.
    private var hafsCounterpart: String? {
        wordContext.flatMap(WordAcrossRiwayat.hafsCounterpart)
    }

    private var riwayahFontName: String { settings.quranArabicFontName(for: tag) }

    var body: some View {
        SheetNavigationContainer {
            ScrollView {
                ScrollViewReader { proxy in
                VStack(spacing: 20) {
                    SelectableWordText(
                        styled: styledWord,
                        plain: word,
                        font: UIFont(name: riwayahFontName, size: CGFloat(settings.fontArabicSize) + 16)
                            ?? .roundedSystemFont(ofSize: CGFloat(settings.fontArabicSize) + 16),
                        lineSpacing: 6
                    )
                    .padding(.top, 8)

                    Text("Word \(index + 1) of \(total) · \(surah.displayName) \(surah.id):\(ayah.id)")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    HStack(spacing: 12) {
                        if ArabicSpeech.shared.isAvailable {
                            actionButton(
                                isSpeakingThis ? String(localized: "Stop") : String(localized: "Listen"),
                                system: isSpeakingThis ? "stop.fill" : "speaker.wave.2.fill"
                            ) {
                                settings.hapticFeedback()
                                if isSpeakingThis {
                                    ArabicSpeech.shared.stop()
                                } else {
                                    ArabicSpeech.shared.speak(word)
                                }
                            }
                        }

                        actionButton(String(localized: "Copy"), system: "doc.on.doc") {
                            settings.hapticFeedback()
                            AppClipboard.copy("\(word)\n\(surah.displayName) \(surah.id):\(ayah.id)")
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)

                    // The riwayah's own rules on this word - the card doubles as a per-word legend,
                    // with each rule's how-it-is-recited note from the print's legend descriptions.
                    if !wordRuleEntries.isEmpty {
                        wordRuleList(String(localized: "IN THIS RIWAYAH")) {
                            ForEach(wordRuleEntries) { entry in
                                wordRuleRow(color: entry.color, english: entry.english.localizedDisplay, arabic: entry.arabic,
                                            description: entry.longDescription.isEmpty ? entry.shortDescription : entry.longDescription,
                                            hafs: QiraahTajweedStore.hafsBeside[entry.key])
                            }
                        }
                    }
                    // And the reading rules on it, when those are showing: the same rows, in the
                    // names and colors Hafs's Legend gives them.
                    if !wordReadingRules.isEmpty {
                        wordRuleList(String(localized: "READING RULES"), beta: true) {
                            ForEach(wordReadingRules) { category in
                                // The color it has in the word above: softened unless Full Color is on.
                                wordRuleRow(color: settings.riwayahReadingRulesFullColor ? category.color : ReadingRuleTone.soft(category.color),
                                            english: category.englishTitle, arabic: category.arabicTitle,
                                            description: category.shortDescription)
                            }
                        }
                    }

                    BeginnerLettersSection(
                        styled: styledWord,
                        word: word,
                        fontName: riwayahFontName,
                        fontSize: CGFloat(settings.fontArabicSize) + 8
                    )

                    // The Hafs counterpart, so the difference is visible side by side. Aligned
                    // word-by-word; a merged or dropped word shows its whole Hafs span. It sits
                    // BELOW beginner mode (user rule, 2026-08): the letter-by-letter line belongs
                    // to the word at the top of the card, and the comparisons follow it.
                    VStack(alignment: .leading, spacing: 8) {
                        Divider()
                            .padding(.bottom, 4)
                        Text("IN HAFS AN 'ASIM")
                            .font(.caption)
                            .fontWeight(.semibold)
                            .foregroundColor(.secondary)
                        if let hafs = hafsCounterpart {
                            Text(hafs)
                                .font(Font.arabic(settings.quranArabicFontName(for: nil), size: CGFloat(settings.fontArabicSize) + 6))
                                .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity)
                            if WordAcrossRiwayat.skeleton(hafs) == WordAcrossRiwayat.skeleton(word) {
                                Text("Written the same; the coloring above marks how this riwayah recites it.")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        } else {
                            EmptyStateView("This word has no separate counterpart in the Hafs text.", symbol: "book")
                        }
                    }
                    .padding(.top, 4)

                    // And the same word in every OTHER riwayah, under the Hafs one.
                    if settings.showQiraahDetails, let located = rawWord {
                        // The RAW token, not the tapped display form: under Hide Tashkeel the
                        // reader's own riwayah was compared stripped against every other text's
                        // full spelling, and always came out as differing from Hafs.
                        let rawTokens = WordTokens.tokens(in: located.text)
                        WordAcrossRiwayatSection(
                            surah: surah,
                            ayah: ayah,
                            tag: tag,
                            word: rawTokens.indices.contains(located.tokenIndex) ? rawTokens[located.tokenIndex] : word,
                            tokenIndex: located.tokenIndex,
                            sourceTokens: rawTokens
                        )
                    }
                    Color.clear.frame(height: 1).id(wordCardEndAnchorID)
                }
                .padding()
                .scrollsToWordCardEnd(proxy)
                }
            }
            .navigationTitle("Word")
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
        }
        .smallMediumSheetPresentation()
        .onDisappear { ArabicSpeech.shared.stop() }
    }

    private func actionButton(_ title: String, system: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: system)
                .font(.subheadline)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(settings.accentColor.color.opacity(0.15))
                )
                .foregroundColor(settings.accentColor.color)
        }
        .buttonStyle(.plain)
    }
}
#endif
