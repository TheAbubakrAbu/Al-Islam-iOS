#if os(iOS)
import SwiftUI

// The Qiraat Explorer's data: where the riwayat differ from Hafs, found rather than hunted for.
//
// The comparison sheet answers "how do the riwayat read THIS ayah". The explorer answers the question
// before it: WHERE do they differ at all. Only a fraction of the Quran's ayahs are read differently
// by any riwayah, so the explorer steps from one such place to the next (across surahs). This file
// holds the word diff, what one riwayah changes, the tint and the place index, plus the explorer's
// two sheets; QiraatPlace.swift works a place out word by word and QiraatExplorerView.swift is the
// screen (both since the 2026-10-09 redesign).
//
// The differences come from two sources that see different things: the folded-word diff of the two
// texts (dropped, added or re-dotted words) and each riwayah's printed mushaf, whose khilaf wash
// (the tajweed pack) flags words read with other vowels over the same skeleton, which a folded diff
// is blind to (مَٰلِكِ / مَلِكِ in al-Fatiha). The per-riwayah place index is precomputed in the app itself
// ("-exportQiraatPlaces", DEBUG) into Resources/Data/Quran/QiraatPlaces.json.xz; without the pack
// the same computation runs per surah on demand.

// MARK: - Word diff with a mapping

/// The folded-word LCS between a Hafs text and a riwayah's, keeping the MAPPING (which Hafs word a
/// riwayah word answers to) rather than only the leftovers, so a word the print flags as read
/// differently while its skeleton matches can be paired with its Hafs form.
enum QiraatWordDiff {
    struct Token {
        let range: Range<String.Index>
        let text: String
        let folded: String
    }

    struct Result {
        let hafs: [Token]
        let riwayah: [Token]
        /// Hafs token index -> riwayah token index, for the words both read alike (folded).
        let pairs: [Int: Int]
        /// Hafs tokens with no counterpart (dropped or replaced words), ascending.
        let hafsOnly: [Int]
        /// Riwayah tokens with no counterpart (added or replaced words), ascending.
        let riwayahOnly: [Int]
    }

    /// Whitespace-split tokens (space, NBSP, newline), the same units the tajweed packs and the
    /// comparison sheet's diff count words in.
    static func tokens(of text: String) -> [Token] {
        var result: [Token] = []
        var cursor = text.startIndex
        while cursor < text.endIndex {
            while cursor < text.endIndex, text[cursor].isWhitespace { cursor = text.index(after: cursor) }
            guard cursor < text.endIndex else { break }
            let start = cursor
            while cursor < text.endIndex, !text[cursor].isWhitespace { cursor = text.index(after: cursor) }
            let word = String(text[start..<cursor])
            result.append(Token(range: start..<cursor, text: word,
                                folded: HighlightedSnippet.normalizeForSearchText(word, trimWhitespace: true)))
        }
        return result
    }

    static func compare(hafs: String, riwayah: String) -> Result {
        let a = tokens(of: hafs)
        let b = tokens(of: riwayah)
        let af = a.map(\.folded)
        let bf = b.map(\.folded)
        var table = Array(repeating: Array(repeating: 0, count: bf.count + 1), count: af.count + 1)
        if !af.isEmpty, !bf.isEmpty {
            for i in stride(from: af.count - 1, through: 0, by: -1) {
                for j in stride(from: bf.count - 1, through: 0, by: -1) {
                    // Standalone signs fold to nothing and never pair - they are not words.
                    table[i][j] = (!af[i].isEmpty && af[i] == bf[j])
                        ? table[i + 1][j + 1] + 1
                        : max(table[i + 1][j], table[i][j + 1])
                }
            }
        }
        var pairs: [Int: Int] = [:]
        var i = 0
        var j = 0
        while i < af.count, j < bf.count {
            if !af[i].isEmpty, af[i] == bf[j] {
                pairs[i] = j
                i += 1
                j += 1
            } else if table[i + 1][j] >= table[i][j + 1] {
                i += 1
            } else {
                j += 1
            }
        }
        let matched = Set(pairs.values)
        let hafsOnly = a.indices.filter { pairs[$0] == nil && !af[$0].isEmpty }
        let riwayahOnly = b.indices.filter { !matched.contains($0) && !bf[$0].isEmpty }
        return Result(hafs: a, riwayah: b, pairs: pairs, hafsOnly: hafsOnly, riwayahOnly: riwayahOnly)
    }
}

// MARK: - Ayahs that end inside one another

extension QiraahComparison {
    /// The Hafs ayahs and the riwayah's own that hold the same words, whole on both sides. The alignment gives each
    /// of its ayahs the Hafs ayahs it stands for, which is all there is to say while one side's ends are among the
    /// other's. At 16 places they are not: the riwayah's ayah ends inside a Hafs ayah and the next runs on past its
    /// end (71:23, where all but the Kufans stop at سُوَاعٗا and at كَثِيرٗا). Set beside its Hafs ayah alone, ten
    /// riwayat then seemed to lack وَلَا يَغُوثَ وَيَعُوقَ وَنَسۡرٗا (2026-12-29).
    static func whole(hafs: ClosedRange<Int>, owns: ClosedRange<Int>, surahID: Int, tag: String,
                      quranData: QuranData) -> (hafs: ClosedRange<Int>, owns: ClosedRange<Int>) {
        func text(_ number: Int, _ override: String) -> String? {
            guard number > 0, let ayah = quranData.ayah(surah: surahID, ayah: number),
                  override.isEmpty || ayah.existsInQiraah(override, surahID: surahID) else { return nil }
            return ayah.rawArabicText(surahId: surahID, qiraahOverride: override)
        }
        func words(_ range: ClosedRange<Int>, _ override: String) -> [String] {
            range.flatMap { number -> [String] in
                // A leaned ending has its yaa dotted in some prints (مُوس۪يٰ): the same word, and where 20:88 ends for
                // Abu Amr, who then seemed to lack فَنَسِيَ (2027-01-01).
                let text = (text(number, override) ?? "").replacingOccurrences(of: "\u{064A}\u{0670}", with: "\u{0649}\u{0670}", options: .literal)
                return QiraatWordDiff.tokens(of: text).map(\.folded).filter { !$0.isEmpty }
            }
        }
        /// Whether `two` stands somewhere in `words` short of the end it is looked for at.
        func holds(_ words: [String], _ two: ArraySlice<String>, atStart: Bool) -> Bool {
            guard !two.isEmpty, words.count > two.count else { return false }
            let last = words.count - two.count
            return (atStart ? 1...last : 0...(last - 1)).contains { words[$0..<($0 + two.count)] == two }
        }

        var hafs = hafs, owns = owns
        for _ in 0..<8 {
            let h = words(hafs, ""), r = words(owns, tag)
            guard !h.isEmpty, !r.isEmpty else { break }
            // The two words a side opens with, found further in on the other: that other side opens earlier, so this
            // one takes the ayah before. The same at the end.
            if h.prefix(2) != r.prefix(2) {
                if holds(r, h.prefix(2), atStart: true), text(hafs.lowerBound - 1, "") != nil { hafs = (hafs.lowerBound - 1)...hafs.upperBound; continue }
                if holds(h, r.prefix(2), atStart: true), text(owns.lowerBound - 1, tag) != nil { owns = (owns.lowerBound - 1)...owns.upperBound; continue }
            }
            if h.suffix(2) != r.suffix(2) {
                if holds(r, h.suffix(2), atStart: false), text(hafs.upperBound + 1, "") != nil { hafs = hafs.lowerBound...(hafs.upperBound + 1); continue }
                if holds(h, r.suffix(2), atStart: false), text(owns.upperBound + 1, tag) != nil { owns = owns.lowerBound...(owns.upperBound + 1); continue }
            }
            // The two hold one word alone in common, the last of one and the first of the other (11:82's مَّنضُودٖ).
            if h.prefix(2) != r.prefix(2), h.suffix(2) != r.suffix(2) {
                if h.last == r.first, text(owns.lowerBound - 1, tag) != nil { owns = (owns.lowerBound - 1)...owns.upperBound; continue }
                if h.first == r.last, text(owns.upperBound + 1, tag) != nil { owns = owns.lowerBound...(owns.upperBound + 1); continue }
            }
            break
        }
        return (hafs, owns)
    }
}

// MARK: - Which differences count

/// How closely two readings are set against each other, the one choice every qiraat page shares (Abu, 2027-01-01: "add a
/// third tab: so every difference which is a difference in comparison in strings even one letter ... then every difference
/// that isn't based off of different styling ... then real differences which stays as it is"). Each holds the one before.
enum QiraatTier: Int, CaseIterable, Identifiable {
    /// Another word, or a word heard differently said on its own.
    case real = 0
    /// And what is only tajweed: a vowel that leans, a meem joined, a letter merged.
    case sounds = 1
    /// And what only the prints write differently: a joining alif with a small saad in one and a dot in another.
    case marks = 2

    /// The key held a switch of two until 2027-01-01, whose "on" reads as `sounds`.
    static let key = "qiraatExplorerEveryDifference"
    static var stored: QiraatTier { QiraatTier(rawValue: UserDefaults.standard.integer(forKey: key)) ?? .real }

    var id: Int { rawValue }
    /// Whether tajweed counts: what a place is built by. The prints' own writing is no reading, and is listed apart.
    var everyDifference: Bool { self != .real }

    var title: String {
        switch self {
        case .real: return String(localized: "qiraat.tier.real", defaultValue: "Real")
        case .sounds: return String(localized: "qiraat.tier.sounds", defaultValue: "Every Sound")
        case .marks: return String(localized: "qiraat.tier.marks", defaultValue: "Every Mark")
        }
    }
}

// MARK: - What one riwayah changes

/// What one riwayah changes in one Hafs ayah (or in the joined span it reads as one ayah): the
/// words on each side, and where the Hafs words sit ayah by ayah.
struct QiraatChange {
    let hafsText: String
    let riwayahText: String
    let diff: QiraatWordDiff.Result
    /// Every differing Hafs token index over `hafsText`, ascending.
    let hafsWords: [Int]
    /// Every differing riwayah token index over `riwayahText`, ascending.
    let riwayahWords: [Int]
    /// The WORD-LEVEL subset, what the app calls a real difference: another word or form, or a word
    /// heard differently said on its own (`QiraatLetters.isHeardApart`: a hamzah inside it, عَلَيۡهُمۡ). The
    /// rest are what joining it to its neighbours makes.
    let hafsWordLevel: Set<Int>
    let riwayahWordLevel: Set<Int>
    /// Hafs ayah -> its own differing token indices (local to that ayah's text), SIGNED: a
    /// word-level index as itself, a letter-level one as -(index + 1), and `spelledOnly` where a word of it
    /// is only written another way. The place index stores exactly this, so the explorer can step by
    /// notable changes or by every change.
    var hafsWordsByAyah: [Int: [Int]]
    /// The words said otherwise where they stand that the prints do not colour as read differently: a vowel that
    /// leans, a letter merged into the next word (`QiraatLetters.isSaidOtherwise`). Kept apart from `hafsWords`:
    /// Real Differences shows a word's card as it always did, and every wider tier counts these too.
    var saidHafs: Set<Int> = []
    var saidRiwayah: Set<Int> = []
    static let spelledOnly = -1_000
    /// Hafs ayah -> the index of its first token in `hafsText` (a joined span's earlier ayahs first).
    var hafsStartByAyah: [Int: Int] = [:]
    /// The print's "differs from Hafs" letters, for a riwayah whose tint is drawn letter by letter
    /// (`QiraatLetterDiff.hasLetterPack`): riwayah token index -> the pack's INCLUSIVE base-letter
    /// cluster extents of that word (lo -1 = the whole word). Words the print leaves black are absent.
    var riwayahLetters: [Int: [(lo: Int, hi: Int)]] = [:]
    /// Whether `riwayahLetters` speaks for this riwayah (its pack is bundled and listed). Without it
    /// every changed word is tinted whole, as before 2026-11-02.
    var hasPrintLetters = false
    /// Hafs token -> riwayah token for the letter tints: the folded-word pairs plus the leftovers
    /// paired off positionally where a gap holds as many words on each side (a replaced word with
    /// its replacement), as `QiraatLetterDiff.pairWords` does for the reader and the sheet.
    var letterPairs: [Int: Int] = [:]
    /// Riwayah token -> the print's other rules on it, as legend keys in the print's order ("silah_meem",
    /// "imalah", ...; the khilaf wash left out), plus a silah the text spells with a full letter.
    var riwayahRuleKeys: [Int: [String]] = [:]
    /// Riwayah token -> rule -> where in the word the print colours it, as cluster extents (`riwayahLetters`).
    var riwayahRuleLetters: [Int: [String: [(lo: Int, hi: Int)]]] = [:]
    /// The Hafs word after `hafsText`, where the surah goes on: what an ayah's last tanween meets.
    var following: String? = nil

    /// The rule of tajweed that is all there is between the riwayah's word `token` and Hafs's: the same letters and
    /// vowels, said another way or joined to the next word (Abu, 2026-12-30: "make it clear that this isn't a difference
    /// in text and only difference in tajweed"). Nil where the text itself differs. The legend's key for it, or the
    /// print's own "differs from Hafs" for a rule no legend names.
    func tajweedRule(_ token: Int) -> String? {
        guard diff.riwayah.indices.contains(token) else { return nil }
        let word = diff.riwayah[token].text
        let hafs = letterPairs.first { $0.value == token }?.key ?? diff.pairs.first { $0.value == token }?.key
        let isWordLevel = riwayahWordLevel.contains(token)
        if let hafs, diff.hafs.indices.contains(hafs) {
            let theirs = diff.hafs[hafs].text
            if let rule = QiraatTint.rule(between: theirs, and: word, printed: rulesThatChange(token, from: theirs)) { return rule }
            if unwritten(word, at: hafs) != nil { return QiraatTint.unnamedRule }
            return isWordLevel ? nil : rulesThatChange(token, from: theirs).first { !QiraatTint.leans.contains($0) } ?? QiraatTint.unnamedRule
        }
        return isWordLevel ? nil : rulesThatChange(token, from: nil).first { !QiraatTint.leans.contains($0) } ?? QiraatTint.unnamedRule
    }

    /// The rules its print colours on the letters where the riwayah's word `token` parts from `hafs`: a joined meem, and
    /// not the long hamzah earlier in the word, which Hafs has too.
    private func rulesThatChange(_ token: Int, from hafs: String?) -> [String] {
        let keys = QiraahTajweedStore.sortedByRule(riwayahRuleKeys[token] ?? [], key: { $0 })
        guard !keys.isEmpty else { return [] }
        let word = diff.riwayah[token].text
        let changed = riwayahLetters[token].map { QiraatLetterDiff.ownLetterRanges(word: word, extents: $0) }
            ?? hafs.map { QiraatLetterDiff.wordDiffRanges(hafsWord: $0, riwayahWord: word).riwayah } ?? []
        guard !changed.isEmpty else { return keys }
        return keys.filter { key in
            guard let extents = riwayahRuleLetters[token]?[key] else { return true }
            return QiraatLetterDiff.ownLetterRanges(word: word, extents: extents).contains { own in
                changed.contains { NSIntersectionRange($0, own).length > 0 }
            }
        }
    }

    /// What the print says by colouring a word it spells as Hafs does, where the rules settle it. `at` is the
    /// word's place in the Hafs text.
    func unwritten(_ word: String, at hafs: Int) -> QiraatLetters.Unwritten? {
        Self.unwritten(word, at: hafs, in: diff.hafs, following: following)
    }

    private static func unwritten(_ word: String, at index: Int, in hafs: [QiraatWordDiff.Token], following: String?) -> QiraatLetters.Unwritten? {
        guard hafs.indices.contains(index), QiraahSpelling.key(word) == QiraahSpelling.key(hafs[index].text) else { return nil }
        let ends = index + 1 == hafs.count
        return QiraatLetters.Unwritten(word: word, next: ends ? following : hafs[index + 1].text, opensAyah: ends)
    }

    /// The first word of the Hafs ayah after `ayah`, nil at the end of a surah.
    static func word(after ayah: Int, surah: Int, quranData: QuranData) -> String? {
        quranData.ayah(surah: surah, ayah: ayah + 1).flatMap { next in
            QiraatWordDiff.tokens(of: next.rawArabicText(surahId: surah, qiraahOverride: "")).first?.text
        }
    }

    /// The last word of the Hafs ayah before `ayah`, nil at the head of a surah.
    static func word(before ayah: Int, surah: Int, quranData: QuranData) -> String? {
        guard ayah > 1 else { return nil }
        return quranData.ayah(surah: surah, ayah: ayah - 1).flatMap { last in
            QiraatWordDiff.tokens(of: last.rawArabicText(surahId: surah, qiraahOverride: "")).last?.text
        }
    }

    var differs: Bool { !hafsWords.isEmpty || !riwayahWords.isEmpty }
    /// Whether any word of it is said another way, tajweed and all.
    var isSaidOtherwise: Bool { differs || !saidHafs.isEmpty }
    var differsAtWordLevel: Bool { !hafsWordLevel.isEmpty || !riwayahWordLevel.isEmpty }

    /// A word as its print writes it, without the signs of pausing and the stretching between letters.
    static func written(_ word: String) -> String {
        String(String.UnicodeScalarView(word.unicodeScalars.filter { !TajweedRules.stopSignScalars.contains($0.value) && $0.value != 0x0640 }))
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The Hafs words that change, as one phrase (stop signs dropped).
    var hafsPhrase: String { Self.phrase(diff.hafs, hafsWords) }
    /// The riwayah's words in their place, as one phrase.
    var riwayahPhrase: String { Self.phrase(diff.riwayah, riwayahWords) }

    private static func phrase(_ tokens: [QiraatWordDiff.Token], _ indices: [Int]) -> String {
        indices.compactMap { tokens.indices.contains($0) ? QiraatTint.withoutStopSigns(tokens[$0].text) : nil }
            .joined(separator: " ")
    }

    /// Two folded words that differ only by a lengthening waw or ya on the riwayah's side (or on
    /// Hafs's, for a riwayah that shortens what Hafs lengthens): a silah, not another word.
    static func isSilahPair(hafs: String, riwayah: String) -> Bool {
        func stripped(_ word: String) -> String? {
            guard word.count >= 3, let last = word.last, last == "و" || last == "ي" else { return nil }
            return String(word.dropLast())
        }
        if let short = stripped(riwayah), short == hafs { return true }
        if let short = stripped(hafs), short == riwayah { return true }
        return false
    }

    /// Whether two spellings of one word read differently: their letters and vowels, but for the shaddah
    /// the word before puts on the first letter, which every print writes or leaves out its own way. On a taa
    /// it stays: that is al-Bazzi's own reading (لَا تَّكَلَّمُ for لَا تَتَكَلَّمُ).
    private static func reads(_ word: String, otherwiseThan hafs: String) -> Bool {
        func key(_ text: String) -> [Unicode.Scalar] {
            var scalars = Array(QiraahSpelling.key(text).unicodeScalars)
            if scalars.first != "ت", let shaddah = scalars.prefix(3).firstIndex(where: { $0.value == 0x0651 }) { scalars.remove(at: shaddah) }
            return scalars
        }
        return key(word) != key(hafs)
    }

    /// What `tag` changes at one Hafs ayah. The Hafs side is the ayah itself or the whole span the
    /// riwayah joins; the riwayah side is its own ayah or every piece a split divides this ayah into.
    /// Both sides are the RAW texts (`rawArabicText`, as the resolver hands them back): a comparison
    /// made on the reader's Hide Dots text cannot see a difference that is only a letter's dots.
    /// Safe off the main thread, like everything it reads.
    static func at(tag: String, surah: Int, hafsAyah: Int, resolved: ResolvedQiraahText, quranData: QuranData) -> QiraatChange {
        let span = resolved.mergedSpan ?? (hafsAyah...hafsAyah)
        let hafsPieces: [(ayah: Int, text: String)] = span.compactMap { number in
            quranData.ayah(surah: surah, ayah: number).map { (number, $0.rawArabicText(surahId: surah, qiraahOverride: "")) }
        }
        let own = resolved.ownNumber ?? hafsAyah
        let owns = resolved.splitSpan.map { Array($0) } ?? [own]
        let riwayahPieces: [(own: Int, text: String)] = owns.compactMap { number in
            quranData.ayah(surah: surah, ayah: number).map { (number, $0.rawArabicText(surahId: surah, qiraahOverride: tag)) }
        }
        return analyze(hafsPieces: hafsPieces, riwayahPieces: riwayahPieces, tag: tag, surah: surah,
                       preceding: word(before: span.lowerBound, surah: surah, quranData: quranData),
                       following: word(after: span.upperBound, surah: surah, quranData: quranData))
    }

    /// `hafsPieces` are the Hafs ayahs of the span in order; `riwayahPieces` the riwayah's own ayahs
    /// (one, or every piece a split divides the Hafs ayah into), in its own numbering, for the
    /// print's word flags. Not bound to the main actor: the tajweed store it reads is lock-guarded,
    /// and the explorer builds its places off the main thread.
    static func analyze(hafsPieces: [(ayah: Int, text: String)],
                        riwayahPieces: [(own: Int, text: String)],
                        tag: String, surah: Int, preceding: String? = nil, following: String? = nil) -> QiraatChange {
        let hafsText = hafsPieces.map(\.text).joined(separator: " ")
        let riwayahText = riwayahPieces.map(\.text).joined(separator: " ")
        let diff = QiraatWordDiff.compare(hafs: hafsText, riwayah: riwayahText)

        // The print's khilaf wash, word by word: the tajweed pack indexes words per own ayah, so a
        // piece's indices shift by the words of the pieces before it. Whole-word khilaf is a
        // word-level change; letter khilaf (dots, hamzah, a vowel) is the finer tier.
        var khilafWord = Set<Int>()
        var khilafLetter = Set<Int>()
        let hasPrintLetters = QiraatLetterDiff.hasLetterPack(tag: tag)
        var riwayahLetters: [Int: [(lo: Int, hi: Int)]] = [:]
        let store = QiraahTajweedStore.shared
        let legend = store.legend(for: tag)
        let wordLetters = Set(legend.filter { $0.key == "khilaf_word" }.map(\.letter))
        let harfLetters = Set(legend.filter { $0.key == "khilaf_harf" }.map(\.letter))
        // Every other rule the print colours on a word (a joined mim, a pronoun ha, an imalah), by its
        // legend key: what a site's reading says it changes, word by word (2026-12-09).
        var keyOfLetter: [Character: String] = [:]
        for entry in legend where entry.key != "khilaf_word" && entry.key != "khilaf_harf" {
            keyOfLetter[entry.letter] = entry.key
        }
        var riwayahRuleKeys: [Int: [String]] = [:]
        var riwayahRuleLetters: [Int: [String: [(lo: Int, hi: Int)]]] = [:]
        var offset = 0
        for piece in riwayahPieces {
            let tokens = QiraatWordDiff.tokens(of: piece.text)
            if !legend.isEmpty,
               let rules = store.wordRules(tag: tag, surah: surah, ayah: piece.own) {
                // The pack counts words over UTF-16 spaces (`WordTokens`), where a lone stop sign between
                // two spaces is a word of its own; the diff's tokens are graphemes, where that sign rides
                // on the space before it. So each pack word is mapped to the diff token holding its first
                // character rather than trusting the two counts to agree (ad-Duri's and as-Susi's 4:44
                // differ by one after the sign, which put every later flag one word off).
                let packRanges = WordTokens.ranges(in: piece.text)
                func diffIndex(ofPackWord word: Int) -> Int? {
                    guard packRanges.indices.contains(word),
                          let start = Range(NSRange(location: packRanges[word].location, length: 0), in: piece.text)?.lowerBound
                    else { return nil }
                    return tokens.firstIndex { $0.range.contains(start) }
                }
                for (word, list) in rules {
                    guard let index = diffIndex(ofPackWord: word) else { continue }
                    if list.contains(where: { wordLetters.contains($0.letter) }) {
                        khilafWord.insert(offset + index)
                    } else if list.contains(where: { harfLetters.contains($0.letter) }) {
                        khilafLetter.insert(offset + index)
                    }
                    let khilaf = list.filter { wordLetters.contains($0.letter) || harfLetters.contains($0.letter) }
                    if hasPrintLetters, !khilaf.isEmpty {
                        riwayahLetters[offset + index] = khilaf.map { (lo: $0.baseLo, hi: $0.baseHi) }
                    }
                    var keys = riwayahRuleKeys[offset + index] ?? []
                    for rule in list {
                        guard let key = keyOfLetter[rule.letter] else { continue }
                        if !keys.contains(key) { keys.append(key) }
                        riwayahRuleLetters[offset + index, default: [:]][key, default: []].append((lo: rule.baseLo, hi: rule.baseHi))
                    }
                    if !keys.isEmpty { riwayahRuleKeys[offset + index] = keys }
                }
            }
            offset += tokens.count
        }
        func isWord(_ index: Int) -> Bool {
            diff.riwayah.indices.contains(index) && !diff.riwayah[index].folded.isEmpty
        }

        // Silah written as a letter: the Makki and Madani prints spell the lengthened pronoun with a
        // full waw or ya (أَنفُسَهُمُو for Hafs's أَنفُسَهُمْ), so the folded diff sees another word where the
        // recitation differs only in the vowel's length. Pair those leftovers off as letter-level.
        var silahHafs = Set<Int>()
        var silahRiwayah = Set<Int>()
        var silahPairs: [Int: Int] = [:]
        var hafsLeft = diff.hafsOnly
        var riwayahLeft = diff.riwayahOnly
        var hi = 0
        var ri = 0
        while hi < hafsLeft.count, ri < riwayahLeft.count {
            let h = hafsLeft[hi], r = riwayahLeft[ri]
            let hf = diff.hafs[h].folded, rf = diff.riwayah[r].folded
            if Self.isSilahPair(hafs: hf, riwayah: rf) {
                silahHafs.insert(h); silahRiwayah.insert(r)
                silahPairs[h] = r
                hi += 1; ri += 1
            } else if h < r {
                hi += 1
            } else {
                ri += 1
            }
        }
        hafsLeft.removeAll { silahHafs.contains($0) }
        riwayahLeft.removeAll { silahRiwayah.contains($0) }

        var riwayahWordLevel = Set(riwayahLeft)
        for index in khilafWord where isWord(index) { riwayahWordLevel.insert(index) }
        var riwayahAll = riwayahWordLevel.union(silahRiwayah)
        for index in khilafLetter where isWord(index) { riwayahAll.insert(index) }

        var hafsWordLevel = Set(hafsLeft)
        var hafsAll = hafsWordLevel.union(silahHafs)
        for (h, r) in diff.pairs {
            if khilafWord.contains(r) { hafsWordLevel.insert(h); hafsAll.insert(h) }
            else if khilafLetter.contains(r) { hafsAll.insert(h) }
        }

        // The prints mark nearly every changed word by its letters now, so the mark alone no longer tells
        // another word (2:10's يُكَذِّبُونَ) from another sound (2:20's عَلَيۡهُمۡ). The readings table does: a word
        // it lists this riwayah as reading otherwise than Hafs is another word however the print marks it.
        // Without this 659 of the table's 1,409 ayahs were said to be read alike (2026-12-15). Where the
        // print marks nothing, the two texts have to say it themselves (4:32's وَسَلُواْ).
        var counterpart = diff.pairs
        for (h, r) in silahPairs { counterpart[h] = r }
        var listedFrom = 0
        var listedLeans = Set<Int>()
        var listed = Set<Int>()
        for piece in hafsPieces {
            let words = QiraatWordDiff.tokens(of: piece.text)
            listedLeans.formUnion(QiraatVariantsStore.shared.listedWords(surah: surah, ayah: piece.ayah, tag: tag, hafs: words, writtenAlike: true)
                .map { listedFrom + $0 })
            for word in QiraatVariantsStore.shared.listedWords(surah: surah, ayah: piece.ayah, tag: tag, hafs: words) {
                listed.insert(listedFrom + word)
                guard !hafsWordLevel.contains(listedFrom + word) else { continue }
                let own = counterpart[listedFrom + word]
                guard hafsAll.contains(listedFrom + word)
                        || own.map({ Self.reads(diff.riwayah[$0].text, otherwiseThan: words[word].text) }) ?? false else { continue }
                hafsWordLevel.insert(listedFrom + word)
                hafsAll.insert(listedFrom + word)
                guard let own else { continue }
                riwayahWordLevel.insert(own)
                riwayahAll.insert(own)
            }
            listedFrom += words.count
        }

        // A word the print writes another way may still come out as Hafs says it (أَوَ لَا for أَوَلَا, a dotted ya
        // under a long alef): that is the print's spelling, and no difference. 76 of the cards under Real
        // Differences had nothing on them but that (2026-12-15). A word it COLOURS and writes the same is
        // another matter: the colour is then all it has to say the sound is another one (Hisham's قِيلَ). Where
        // no rule says what the colour means there is nothing to show, and the index called 57 such ayahs places.
        // Nor does a lean make one: Abu Amr's copies give ٱلۡمَوۡت۪يٰ a dotted ya, which had put his lean among the
        // Real Differences where everyone else's stayed out. Only where the table itself lists the lean is it one.
        func spelledOtherwise(_ hafs: Range<Int>, _ own: Range<Int>) {
            guard !hafs.isEmpty, !own.isEmpty, hafs.contains(where: hafsAll.contains) || own.contains(where: riwayahAll.contains) else { return }
            let hafsWords = hafs.map { diff.hafs[$0].text }.joined(separator: " "), words = own.map { diff.riwayah[$0].text }.joined(separator: " ")
            let alike = QiraatLetters.sound(hafsWords) == QiraatLetters.sound(words)
            guard alike || (listedLeans.isDisjoint(with: hafs) && QiraatLetters.sameButForALean(hafsWords, words)),
                  hafs.count != 1 || unwritten(words, at: hafs.lowerBound, in: diff.hafs, following: following) == nil else { return }
            hafsWordLevel.subtract(hafs); hafsAll.subtract(hafs)
            riwayahWordLevel.subtract(own); riwayahAll.subtract(own)
        }
        var h = 0, r = 0
        for (hafs, own) in diff.pairs.sorted(by: { $0.key < $1.key }) {
            spelledOtherwise(h..<hafs, r..<own)
            spelledOtherwise(hafs..<(hafs + 1), own..<(own + 1))
            h = hafs + 1
            r = own + 1
        }
        spelledOtherwise(h..<diff.hafs.count, r..<diff.riwayah.count)

        // A word said differently on its own is really different, whichever way the print marks it.
        for (hafs, own) in counterpart where !hafsWordLevel.contains(hafs) {
            let word = diff.hafs[hafs].text, theirs = diff.riwayah[own].text
            guard word != theirs || hafsAll.contains(hafs) else { continue }
            let coloured = unwritten(theirs, at: hafs, in: diff.hafs, following: following)
            guard coloured == .ishmam || coloured == .softened || QiraatLetters.isHeardApart(theirs, from: word) else { continue }
            hafsWordLevel.insert(hafs); hafsAll.insert(hafs)
            riwayahWordLevel.insert(own); riwayahAll.insert(own)
        }

        // And one whose letters only look otherwise is not: the print's own spelling (وَجِيٓءَ for وَجِاْيٓءَ, لَإِاْلَى), or
        // what the word before makes of it (Warsh's وَهَلَ اَت۪يٰكَ, where the hamzah has given its vowel away). What the
        // table lists stays, and so does a word that ends on another vowel, which is heard by who reads on.
        let paired = QiraatLetterDiff.pairWords(hafs: diff.hafs.map(\.text), riwayah: diff.riwayah.map(\.text)).pairs
        for hafs in hafsWordLevel.subtracting(listed) {
            guard let own = paired[hafs], riwayahWordLevel.contains(own) else { continue }
            let word = diff.hafs[hafs].text, theirs = diff.riwayah[own].text
            let coloured = unwritten(theirs, at: hafs, in: diff.hafs, following: following)
            guard coloured != .ishmam, coloured != .softened, !QiraatLetters.isHeardApart(theirs, from: word),
                  !QiraatLetters.endsOtherwise(theirs, than: word) else { continue }
            hafsWordLevel.remove(hafs)
            riwayahWordLevel.remove(own)
        }

        // What is left is tajweed the prints write without colouring it, or write in another rule's colour.
        var said = (hafs: Set<Int>(), riwayah: Set<Int>())
        for (hafs, own) in counterpart.merging(paired, uniquingKeysWith: { one, _ in one }) where !hafsAll.contains(hafs) {
            let before = own > 0 ? Self.written(diff.riwayah[own - 1].text) : ""
            let drawn = before.unicodeScalars.last.map { $0.value == QiraatLetters.Sign.smallWaw || $0.value == QiraatLetters.Sign.smallYaa } ?? false
            guard QiraatLetters.isSaidOtherwise(Self.written(diff.riwayah[own].text), from: Self.written(diff.hafs[hafs].text),
                                                before: (hafs > 0 ? diff.hafs[hafs - 1].text : preceding).map(Self.written),
                                                after: (hafs + 1 < diff.hafs.count ? diff.hafs[hafs + 1].text : following).map(Self.written),
                                                drawn: drawn || before.hasSuffix("مُو"), plain: tag == Settings.Riwayah.khalaf) else { continue }
            said.hafs.insert(hafs)
            said.riwayah.insert(own)
        }

        var byAyah: [Int: [Int]] = [:]
        var starts: [Int: Int] = [:]
        var start = 0
        for piece in hafsPieces {
            let count = QiraatWordDiff.tokens(of: piece.text).count
            let local = hafsAll.union(said.hafs).filter { $0 >= start && $0 < start + count }.sorted()
                .map { hafsWordLevel.contains($0) ? $0 - start : -($0 - start) - 1 }
            if !local.isEmpty { byAyah[piece.ayah] = local }
            starts[piece.ayah] = start
            start += count
        }
        var change = QiraatChange(hafsText: hafsText, riwayahText: riwayahText, diff: diff,
                                  hafsWords: hafsAll.sorted(), riwayahWords: riwayahAll.sorted(),
                                  hafsWordLevel: hafsWordLevel, riwayahWordLevel: riwayahWordLevel,
                                  hafsWordsByAyah: byAyah, hafsStartByAyah: starts)
        change.following = following
        change.saidHafs = said.hafs
        change.saidRiwayah = said.riwayah
        change.hasPrintLetters = hasPrintLetters
        change.riwayahLetters = riwayahLetters
        // A silah spelled as a full letter (the Makki and Madani prints) is a joined mim or a lengthened
        // pronoun ha whether or not the print colours it.
        for index in silahRiwayah {
            let folded = diff.riwayah[index].folded
            // Only where the riwayah has the long form: a riwayah that shortens what Hafs lengthens
            // pairs off too, and its word ends in the mim or ha itself.
            guard folded.hasSuffix("و") || folded.hasSuffix("ي") else { continue }
            let key = folded.dropLast().hasSuffix("م") ? "silah_meem" : folded.dropLast().hasSuffix("ه") ? "ha_dhamir" : nil
            guard let key else { continue }
            var keys = riwayahRuleKeys[index] ?? []
            if !keys.contains(key) { keys.append(key) }
            riwayahRuleKeys[index] = keys
        }
        change.riwayahRuleKeys = riwayahRuleKeys
        change.riwayahRuleLetters = riwayahRuleLetters
        if hasPrintLetters {
            change.letterPairs = paired
        }
        for hafs in Set(QiraatAlignment.spelledOnly(change).flatMap { Array($0.hafs) }) {
            guard let ayah = starts.filter({ $0.value <= hafs }).max(by: { $0.value < $1.value })?.key,
                  change.hafsWordsByAyah[ayah]?.last != spelledOnly else { continue }
            change.hafsWordsByAyah[ayah, default: []].append(spelledOnly)
        }
        return change
    }
}

/// Tints chosen words of an ayah text, or chosen letters inside them, leaving the waqf stop signs
/// riding their last letters in the base color (user rule: stop signs are never highlighted).
enum QiraatTint {
    /// What to tint in one text: whole words by token index, and letters by UTF-16 range over the
    /// text (a letter-level riwayah's marked letters, from `QiraatPlaceBuilder.tints`).
    struct Spec: Equatable {
        var words: Set<Int> = []
        var letters: [NSRange] = []
        /// Where the text is the same and only the tajweed differs.
        var rules: [Rule] = []
        /// Letters said alike that this print writes another way: gray, under every other mark.
        var spelled: [NSRange] = []

        static let none = Spec()

        var isEmpty: Bool { words.isEmpty && letters.isEmpty && rules.isEmpty && spelled.isEmpty }
        /// Some of its words are another text, not only another tajweed.
        var marksText: Bool { !words.isEmpty || !letters.isEmpty }
        /// The colors of the rules it marks, in the legend's order. Two a reader could not tell apart are one: a print
        /// gives several of its rules the same red.
        func ruleColors(beside accent: Color) -> [Color] {
            QiraahTajweedStore.sortedByRule(rules, key: \.key)
                .reduce(into: [Rule]()) { if $0.last?.key != $1.key { $0.append($1) } }
                .reduce(into: [Color]()) { kept, rule in
                    let color = rule.color(beside: accent)
                    if !kept.contains(where: { Self.look(alike: $0, color) }) { kept.append(color) }
                }
        }

        private static func look(alike a: Color, _ b: Color) -> Bool {
            func parts(_ color: Color) -> [CGFloat] {
                var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
                UIColor(color).getRed(&r, green: &g, blue: &b, alpha: nil)
                return [r, g, b]
            }
            return zip(parts(a), parts(b)).allSatisfy { abs($0 - $1) < 0.07 }
        }

        /// Marks `ranges` of a word that starts at `base`: as letters that differ, or as a rule's where that is all it is.
        mutating func mark(_ ranges: [NSRange], at base: Int, rule: String?, tag: String) {
            let placed = ranges.map { NSRange(location: base + $0.location, length: $0.length) }
            if let rule {
                rules += placed.map { Rule(range: $0, key: rule, tag: tag) }
            } else {
                letters += placed
            }
        }
    }

    /// Letters said by another rule of tajweed, and the rule: they wear its color, lightened.
    struct Rule: Equatable {
        let range: NSRange
        /// The legend's key for it, and whose print's legend.
        let key: String
        let tag: String

        func color(beside accent: Color) -> Color { QiraatTint.color(ofRule: key, tag: tag, beside: accent) }
    }

    /// A rule the legends have no line for (a hamzah softened, a vowel given to the letter before): the prints give it
    /// the color of what differs from Hafs.
    static let unnamedRule = "khilaf_harf"
    static let leans: Set<String> = ["imalah", "imalah_taqlil", "taqlil"]

    /// The rule's own color, in the reader's pick for it, lightened: what differs is the tajweed and not the text, which
    /// takes the accent (Abu, 2026-12-30: "for difference in tajweed rules use that tajweed color but lightened").
    /// Lighter still beside an accent of its own hue, as a joined meem's red is on the red Islam tab.
    static func color(ofRule key: String, tag: String, beside accent: Color) -> Color {
        let store = QiraahTajweedStore.shared
        let entry = store.legend(for: tag).first { $0.key == key }
            ?? Settings.Riwayah.allOptions.lazy.compactMap { option in store.legend(for: option.tag).first { $0.key == key } }.first
        return Color(ReadingRuleTone.light(entry?.uiColor ?? QiraahTajweedStore.uiColor(forRule: unnamedRule, letter: "m"), beside: UIColor(accent)))
    }

    /// The rule that is all there is between two spellings of a word, or nil where the text differs, or nothing does.
    /// `printed`: what its print colours on it.
    static func rule(between hafs: String, and word: String, printed: [String] = []) -> String? {
        guard QiraatLetters.sameButForTajweed(hafs, word) else { return nil }
        guard let lean = QiraatAlignment.lean(word) ?? QiraatAlignment.lean(hafs), QiraatAlignment.lean(word) != QiraatAlignment.lean(hafs) else {
            return printed.first { !leans.contains($0) } ?? unnamedRule
        }
        return printed.first(where: leans.contains) ?? (lean == QiraatLetters.Sign.lean ? "imalah" : "taqlil")
    }

    /// Two readings of a place set against each other from their words alone, where no print says which letters differ:
    /// the letters of each that part, and whether it is their text or only their tajweed that does. `tag` is whose
    /// legend a rule's color is from.
    static func marks(_ one: String, _ other: String, tag: String) -> (one: Spec, other: Spec) {
        let texts = [one, other], ranges = texts.map(WordTokens.ranges(in:))
        let words = zip(texts, ranges).map { text, ranges in ranges.map { (text as NSString).substring(with: $0) } }
        let pairing = QiraatLetterDiff.pairWords(hafs: words[0], riwayah: words[1])
        var specs = [Spec(), Spec()]
        for (a, b) in pairing.pairs.sorted(by: { $0.key < $1.key }) {
            let word = words[0][a], theirs = words[1][b]
            guard QiraatLetters.sound(word) != QiraatLetters.sound(theirs) else { continue }
            let marks = marks(of: word, and: theirs)
            specs[0].mark(marks.one, at: ranges[0][a].location, rule: marks.rule, tag: tag)
            specs[1].mark(marks.other, at: ranges[1][b].location, rule: marks.rule, tag: tag)
        }
        specs[0].letters += pairing.hafsOnly.map { ranges[0][$0] }
        specs[1].letters += pairing.riwayahOnly.map { ranges[1][$0] }
        return (specs[0], specs[1])
    }

    /// The same for two words: the letters of each that part (the whole word where none can be told), and the rule that is
    /// all there is between them, where it is one.
    static func marks(of word: String, and theirs: String) -> (one: [NSRange], other: [NSRange], rule: String?) {
        let parting = QiraatLetters.parting(word, theirs)
        let rule = rule(between: word, and: theirs)
            ?? (QiraatLetters.isHeardApart(theirs, from: word) || QiraatLetters.endsOtherwise(theirs, than: word) ? nil : joining(word, theirs))
        return (parting.one.isEmpty ? [NSRange(location: 0, length: word.utf16.count)] : parting.one,
                parting.other.isEmpty ? [NSRange(location: 0, length: theirs.utf16.count)] : parting.other, rule)
    }

    /// What joining a word to the next does to it: the meem or the haa of a pronoun drawn out, or a rule with no line.
    private static func joining(_ one: String, _ other: String) -> String {
        let drawn = [one, other].compactMap { word in
            QiraatLetters.sound(word).last { !$0.marks.isDisjoint(with: [QiraatLetters.Sign.smallWaw, QiraatLetters.Sign.smallYaa]) }?.base
        }.first
        return drawn == "م" ? "silah_meem" : drawn == "ه" ? "ha_dhamir" : unnamedRule
    }

    /// Only the print's way of writing it: fainter than the text, and no color of its own.
    static let spelledColor = Color.secondary

    static func attributed(_ text: String, tokens: [QiraatWordDiff.Token], spec: Spec,
                           base: Color, tint: Color) -> AttributedString {
        var ranges: [Range<String.Index>] = []
        for index in spec.words where tokens.indices.contains(index) { ranges.append(tokens[index].range) }
        for range in spec.letters {
            if let swiftRange = Range(range, in: text) { ranges.append(swiftRange) }
        }
        var attributed = AttributedString(text)
        attributed.foregroundColor = base
        for range in spec.spelled {
            guard let range = Range(range, in: text) else { continue }
            for run in stopSignFreeRuns(of: range, in: text) { attributed.paint(run, of: text, spelledColor) }
        }
        // The first of two rules on a letter, and the text over any rule.
        for rule in spec.rules.reversed() {
            guard let range = Range(rule.range, in: text) else { continue }
            let color = rule.color(beside: tint)
            for run in stopSignFreeRuns(of: range, in: text) { attributed.paint(run, of: text, color) }
        }
        for range in ranges {
            for run in stopSignFreeRuns(of: range, in: text) { attributed.paint(run, of: text, tint) }
        }
        return attributed
    }

    static func withoutStopSigns(_ word: String) -> String {
        String(String.UnicodeScalarView(word.unicodeScalars.filter { !TajweedRules.stopSignScalars.contains($0.value) }))
    }

    private static func stopSignFreeRuns(of range: Range<String.Index>, in text: String) -> [Range<String.Index>] {
        let scalars = text.unicodeScalars
        var runs: [Range<String.Index>] = []
        var runStart = range.lowerBound
        var cursor = range.lowerBound
        while cursor < range.upperBound {
            let next = scalars.index(after: cursor)
            if TajweedRules.stopSignScalars.contains(scalars[cursor].value) {
                if runStart < cursor { runs.append(runStart..<cursor) }
                runStart = next
            }
            cursor = next
        }
        if runStart < range.upperBound { runs.append(runStart..<range.upperBound) }
        return runs
    }
}

// MARK: - The place index

/// Where each riwayah differs from Hafs: per riwayah, per surah, the Hafs ayahs that differ and
/// the Hafs words involved (empty = the riwayah adds words, nothing of Hafs to point at). Read from
/// the bundled pack; computed per surah on demand when the pack is missing or lacks a riwayah.
@MainActor
final class QiraatPlacesStore {
    static let shared = QiraatPlacesStore()
    private init() {}

    nonisolated static let isBundled: Bool = ThemesPack.url("QiraatPlaces") != nil

    // The bundled index is parsed off the main actor (the explorer's task); these three are guarded
    // by `indexLock` rather than by the actor.
    nonisolated(unsafe) private var bundled: [String: [Int: [Int: [Int]]]]?
    nonisolated(unsafe) private var bundledLoaded = false
    nonisolated private let indexLock = NSLock()
    private var computed: [String: [Int: [Int: [Int]]]] = [:]
    /// `variantAyahs` per (surah, tags, tier): `step` walks up to 114 surahs and the explorer's bar
    /// asked three times per body; cleared when the beta gate changes the tag set.
    private var variantCache: [String: [Int]] = [:]

    /// Whether the bundled index is parsed (or found missing).
    nonisolated var isIndexLoaded: Bool {
        indexLock.lock(); defer { indexLock.unlock() }
        return bundledLoaded
    }

    /// Parses the bundled index off the calling thread (the explorer's task, detached), once.
    nonisolated func prewarmIndex() {
        _ = loadBundled()
    }

    func invalidateVariantCache() {
        variantCache.removeAll()
        QiraatDuelPlacesCache.shared.purge()
    }

    /// The per-surah tables computed for riwayat the pack lacks, and the counts cache: rebuilt on demand.
    func purgeComputed() {
        computed.removeAll()
        variantCache.removeAll()
        QiraatDuelPlacesCache.shared.purge()
    }

    /// The riwayat the explorer compares: every riwayah whose text may render (the beta gate),
    /// Hafs excluded since it is the reference.
    var enabledTags: [String] {
        Settings.Riwayah.textOptions.map(\.tag).filter { !$0.isEmpty }
    }

    /// Hafs ayah -> differing Hafs word indices, for one riwayah in one surah.
    func places(surah: Int, tag: String) -> [Int: [Int]] {
        let tag = Settings.Riwayah.canonicalTag(tag)
        if let table = loadBundled()?[tag] { return table[surah] ?? [:] }
        if let cached = computed[tag]?[surah] { return cached }
        let fresh = Self.compute(surah: surah, tag: tag, quranData: QuranData.shared)
        computed[tag, default: [:]][surah] = fresh
        return fresh
    }

    /// `places(surah:tag:)` for the explorer's build task, off the main thread: the bundled index, or
    /// for a riwayah the pack lacks the same computation uncached (the main actor owns that cache).
    nonisolated func placesOffMain(surah: Int, tag: String) -> [Int: [Int]] {
        let tag = Settings.Riwayah.canonicalTag(tag)
        if let table = loadBundled()?[tag] { return table[surah] ?? [:] }
        return Self.compute(surah: surah, tag: tag, quranData: QuranData.shared)
    }

    /// Whether a place's signed word list counts under the chosen tier: every place does when the prints'
    /// own writing is in; otherwise it needs a word said otherwise, or for Real Differences a word-level
    /// index (or none at all: added words).
    nonisolated static func counts(_ words: [Int], tier: QiraatTier) -> Bool {
        words.isEmpty || words.contains { tier == .marks || $0 >= 0 || (tier == .sounds && $0 != QiraatChange.spelledOnly) }
    }

    nonisolated static func counts(_ words: [Int], everyDifference: Bool) -> Bool {
        counts(words, tier: everyDifference ? .sounds : .real)
    }

    /// The Hafs word indices a signed list names under the chosen tier.
    nonisolated static func wordIndices(_ words: [Int], everyDifference: Bool) -> [Int] {
        words.compactMap { $0 >= 0 ? $0 : everyDifference && $0 != QiraatChange.spelledOnly ? -$0 - 1 : nil }
    }

    /// Every riwayah in `tags` that differs at this Hafs ayah under the tier, in the order given.
    func differing(surah: Int, ayah: Int, tags: [String], tier: QiraatTier) -> [(tag: String, words: [Int])] {
        tags.compactMap { tag in
            guard let words = places(surah: surah, tag: tag)[ayah], Self.counts(words, tier: tier) else { return nil }
            return (tag, Self.wordIndices(words, everyDifference: tier.everyDifference))
        }
    }

    /// The Hafs ayahs of a surah where any riwayah in `tags` differs under the tier, ascending.
    func variantAyahs(surah: Int, tags: [String], tier: QiraatTier) -> [Int] {
        let key = "\(surah)|\(tier.rawValue)|\(tags.joined(separator: ","))"
        if let cached = variantCache[key] { return cached }
        var union = Set<Int>()
        for tag in tags {
            for (ayah, words) in places(surah: surah, tag: tag) where Self.counts(words, tier: tier) {
                union.insert(ayah)
            }
        }
        let sorted = union.sorted()
        variantCache[key] = sorted
        return sorted
    }

    func count(surah: Int, tags: [String], tier: QiraatTier) -> Int {
        variantAyahs(surah: surah, tags: tags, tier: tier).count
    }

    /// Counts across the Quran only come from the bundled pack: computing 114 surahs on demand
    /// would stall the screen.
    var hasWholeQuranCounts: Bool { loadBundled() != nil }

    /// The next (or previous) place from an ayah, across surah boundaries; nil at either end.
    func step(from surah: Int, ayah: Int, forward: Bool, tags: [String], tier: QiraatTier) -> (surah: Int, ayah: Int)? {
        var current = surah
        var floor = ayah
        while (1...114).contains(current) {
            let list = variantAyahs(surah: current, tags: tags, tier: tier)
            if forward, let next = list.first(where: { $0 > floor }) { return (current, next) }
            if !forward, let previous = list.last(where: { $0 < floor }) { return (current, previous) }
            current += forward ? 1 : -1
            floor = forward ? 0 : Int.max
        }
        return nil
    }

    func firstPlace(tags: [String], tier: QiraatTier) -> (surah: Int, ayah: Int)? {
        step(from: 1, ayah: 0, forward: true, tags: tags, tier: tier)
    }

    nonisolated private func loadBundled() -> [String: [Int: [Int: [Int]]]]? {
        indexLock.lock()
        if bundledLoaded { indexLock.unlock(); return bundled }
        indexLock.unlock()
        let table = PackTrace.measure("QiraatPlaces") { () -> (result: [String: [Int: [Int: [Int]]]]?, bytes: Int) in
            guard Self.isBundled, let json = ThemesPack.data("QiraatPlaces"),
                  let root = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any],
                  let riwayat = root["riwayat"] as? [String: [String: [[Int]]]] else { return (nil, 0) }
            var table: [String: [Int: [Int: [Int]]]] = [:]
            for (tag, surahs) in riwayat {
                var perSurah: [Int: [Int: [Int]]] = [:]
                for (key, rows) in surahs {
                    guard let surah = Int(key) else { continue }
                    var byAyah: [Int: [Int]] = [:]
                    for row in rows where !row.isEmpty { byAyah[row[0]] = Array(row.dropFirst()) }
                    perSurah[surah] = byAyah
                }
                table[Settings.Riwayah.canonicalTag(tag)] = perSurah
            }
            return (table, json.count)
        }
        indexLock.lock(); defer { indexLock.unlock() }
        if bundledLoaded { return bundled }
        bundled = table
        bundledLoaded = true
        return table
    }

    /// One riwayah through one surah: every Hafs span the riwayah's own ayahs map to, diffed as a
    /// unit (a merged ayah against the Hafs ayahs it joins, a split ayah's pieces against the one
    /// Hafs ayah), the differing Hafs words handed back to the ayahs they belong to.
    nonisolated static func compute(surah: Int, tag: String, quranData: QuranData) -> [Int: [Int]] {
        guard let alignment = QiraahComparison.alignment(surahID: surah, tag: tag, quranData: quranData) else { return [:] }
        var spans: [ClosedRange<Int>: [Int]] = [:]
        for (own, span) in alignment.hafsRangeForRiwayah { spans[span, default: []].append(own) }
        // Two stretches that share an ayah are one: at 20:88 Abu Amr's ayah ends inside the Hafs one, and which of the
        // two then answered for it was left to chance, one of them without its last two words (2027-01-01).
        var wholes: [(hafs: ClosedRange<Int>, owns: ClosedRange<Int>)] = []
        for (span, owns) in spans.sorted(by: { ($0.key.lowerBound, $0.key.upperBound) < ($1.key.lowerBound, $1.key.upperBound) }) {
            guard let first = owns.min(), let last = owns.max() else { continue }
            var whole = QiraahComparison.whole(hafs: span, owns: first...last, surahID: surah, tag: tag, quranData: quranData)
            while let shared = wholes.firstIndex(where: { $0.hafs.overlaps(whole.hafs) || $0.owns.overlaps(whole.owns) }) {
                let other = wholes.remove(at: shared)
                whole = (min(other.hafs.lowerBound, whole.hafs.lowerBound)...max(other.hafs.upperBound, whole.hafs.upperBound),
                         min(other.owns.lowerBound, whole.owns.lowerBound)...max(other.owns.upperBound, whole.owns.upperBound))
            }
            wholes.append(whole)
        }

        var out: [Int: [Int]] = [:]
        for (span, owns) in wholes {
            var riwayahPieces: [(own: Int, text: String)] = []
            for own in owns {
                guard let ayah = quranData.ayah(surah: surah, ayah: own),
                      ayah.existsInQiraah(tag, surahID: surah) else { continue }
                riwayahPieces.append((own, ayah.rawArabicText(surahId: surah, qiraahOverride: tag)))
            }
            guard !riwayahPieces.isEmpty else { continue }
            var hafsPieces: [(ayah: Int, text: String)] = []
            for number in span {
                guard let ayah = quranData.ayah(surah: surah, ayah: number) else { continue }
                hafsPieces.append((number, ayah.rawArabicText(surahId: surah, qiraahOverride: "")))
            }
            guard !hafsPieces.isEmpty else { continue }
            let change = QiraatChange.analyze(hafsPieces: hafsPieces, riwayahPieces: riwayahPieces, tag: tag, surah: surah,
                                              preceding: QiraatChange.word(before: span.lowerBound, surah: surah, quranData: quranData),
                                              following: QiraatChange.word(after: span.upperBound, surah: surah, quranData: quranData))
            for (ayah, words) in change.hafsWordsByAyah { out[ayah] = words }
            // Words the riwayah adds leave nothing of Hafs to point at: the span's first ayah is
            // the place, word-level (an empty list reads as such throughout).
            if change.differsAtWordLevel, change.hafsWordsByAyah.values.allSatisfy({ $0 == [QiraatChange.spelledOnly] }) { out[span.lowerBound] = [] }
        }
        return out
    }
}

#if DEBUG
/// "-exportQiraatPlaces": the place index comes out of the app itself, so the alignment, the texts
/// and the print flags are exactly the runtime's. Run it in the simulator with beta text on
/// (`-seedBool betaQiraatEnabled=1`), wait for "QIRAAT PLACES EXPORT done" in the log, then xz the
/// container's Documents/qiraat-places.json to Resources/Data/Quran/QiraatPlaces.json.xz. Re-run
/// after any riwayah text or tajweed pack change: `QiraatPlaceTests.testTheBundledPlaceIndexMatchesTheTexts`
/// fails when the index no longer matches (Save 2's print flags left it 905 places stale until 2026-11-30).
enum QiraatPlacesExport {
    @MainActor
    static func run() async {
        let quranData = QuranData.shared
        // Without the riwayah texts every riwayah reads as Hafs and the index comes out nearly empty;
        // they load only while Show Riwayah is on, so ask for them rather than trust the setting.
        guard await quranData.qiraatTexts() else {
            NSLog("QIRAAT PLACES EXPORT FAILED: the riwayah texts did not load")
            return
        }
        var riwayat: [String: [String: [[Int]]]] = [:]
        var total = 0
        for option in Settings.Riwayah.options where !option.tag.isEmpty {
            var perSurah: [String: [[Int]]] = [:]
            var count = 0
            for surah in 1...114 {
                let places = QiraatPlacesStore.compute(surah: surah, tag: option.tag, quranData: quranData)
                if !places.isEmpty {
                    perSurah[String(surah)] = places.keys.sorted().map { [$0] + (places[$0] ?? []) }
                    count += places.count
                }
                await Task.yield()
            }
            riwayat[option.tag] = perSurah
            total += count
            NSLog("QIRAAT PLACES %@: %d ayahs", option.tag, count)
        }
        let root: [String: Any] = ["version": 1, "riwayat": riwayat]
        guard let data = try? JSONSerialization.data(withJSONObject: root, options: [.sortedKeys]),
              let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            NSLog("QIRAAT PLACES EXPORT FAILED to encode")
            return
        }
        let url = documents.appendingPathComponent("qiraat-places.json")
        do {
            try data.write(to: url)
            NSLog("QIRAAT PLACES EXPORT done: %d ayah places, %@", total, url.path)
        } catch {
            NSLog("QIRAAT PLACES EXPORT FAILED: %@", "\(error)")
        }
    }
}

/// "-qiraatBench [places]": what a Next tap in the explorer actually costs, split into the two
/// halves Phase 6 step 2 asks about: the per-surah alignment every resolve needs (cached for the
/// app's life) and the place build (every riwayah resolved and diffed, in parallel since the
/// 2026-10-09 redesign, then cut into sites). Walks the real place list with the real enabled
/// riwayat, so the numbers are the ones a user feels. Run it on an optimized build
/// (`SWIFT_OPTIMIZATION_LEVEL=-O`) before drawing any conclusion: the diff is 30x slower at -Onone.
enum QiraatExplorerBench {
    @MainActor
    static func run(places wanted: Int) async {
        let quranData = QuranData.shared
        let store = QiraatPlacesStore.shared
        let tags = store.enabledTags
        let tier = QiraatTier.stored
        guard !tags.isEmpty, var place = store.firstPlace(tags: tags, tier: tier) else {
            NSLog("QIRAAT BENCH: no places for %d tags", tags.count)
            return
        }

        var alignedSurahs = Set<Int>()
        var newSurahMillis: [Double] = []
        var sameSurahMillis: [Double] = []
        var alignmentMillis = 0.0
        var rowsMillis = 0.0
        var stepMillis = 0.0
        var firstLine = ""

        for index in 0..<max(1, wanted) {
            let started = DispatchTime.now().uptimeNanoseconds
            // The cold half: the alignment of this surah for each riwayah, which the resolve below
            // would otherwise pull in unmeasured.
            let alignStarted = DispatchTime.now().uptimeNanoseconds
            let coldSurah = !alignedSurahs.contains(place.surah)
            if coldSurah {
                alignedSurahs.insert(place.surah)
                for tag in tags { _ = QiraahComparison.alignment(surahID: place.surah, tag: tag, quranData: quranData) }
            }
            let align = Self.millis(since: alignStarted)
            alignmentMillis += align

            // The warm half: exactly what the explorer's build task makes per place.
            let rowsStarted = DispatchTime.now().uptimeNanoseconds
            _ = await QiraatPlaceBuilder.build(surah: place.surah, hafsAyah: place.ayah, tags: tags,
                                               everyDifference: tier.everyDifference, quranData: quranData)
            let rows = Self.millis(since: rowsStarted)
            rowsMillis += rows

            // The bar: both step lookups and the caption's count, per place.
            let stepStarted = DispatchTime.now().uptimeNanoseconds
            _ = store.step(from: place.surah, ayah: place.ayah, forward: false, tags: tags, tier: tier)
            let next = store.step(from: place.surah, ayah: place.ayah, forward: true, tags: tags, tier: tier)
            _ = store.variantAyahs(surah: place.surah, tags: tags, tier: tier)
            stepMillis += Self.millis(since: stepStarted)

            let total = Self.millis(since: started)
            if index == 0 {
                firstLine = String(format: "QIRAAT BENCH first place %d:%d %.1f ms (alignment %.1f, rows %.1f)",
                                   place.surah, place.ayah, total, align, rows)
            } else if coldSurah {
                newSurahMillis.append(total)
            } else {
                sameSurahMillis.append(total)
            }

            guard let onward = next else { break }
            place = onward
        }

        func report(_ label: String, _ samples: [Double]) {
            guard !samples.isEmpty else { return }
            let sorted = samples.sorted()
            NSLog("QIRAAT BENCH %@: %d places, mean %.1f ms, median %.1f ms, worst %.1f ms",
                  label, sorted.count, sorted.reduce(0, +) / Double(sorted.count),
                  sorted[sorted.count / 2], sorted[sorted.count - 1])
        }

        NSLog("QIRAAT BENCH tags %d, tier %d, %d surahs touched", tags.count, tier.rawValue, alignedSurahs.count)
        NSLog("%@", firstLine)
        report("new surah", newSurahMillis)
        report("same surah", sameSurahMillis)
        NSLog("QIRAAT BENCH totals: alignment %.0f ms, rows %.0f ms, bar %.0f ms",
              alignmentMillis, rowsMillis, stepMillis)
        NSLog("QIRAAT BENCH done")
    }

    private static func millis(since start: UInt64) -> Double {
        Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
    }
}

#endif

// MARK: - Compare all twenty

/// The way from eight riwayat to all twenty: the twelve riwayat the King Fahd Complex has not
/// published as text ship as printed mushafs, and their selectable text is a beta transcription
/// that the reader turns on knowingly (the same consent the reader's reading menu asks for).
struct QiraatExplorerUnlockSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetNavigationContainer {
            List {
                Group {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Eight riwayat now, twenty with beta text", systemImage: "arrow.left.and.right.text.vertical")
                                .font(.subheadline.weight(.semibold))
                            Text("The explorer compares the eight riwayat whose text the King Fahd Complex has published. The other twelve ship as their printed mushafs; their selectable text is a beta transcription of those prints. Turn it on to compare all twenty riwayat at once, here and in the reader's comparison sheet.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, 4)
                    }

                    Section {
                        Text(Settings.betaQiraatNotice)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } header: {
                        Text("ABOUT THE BETA TEXT")
                    }

                    Section {
                        Button {
                            settings.hapticFeedback()
                            withAnimation(.easeInOut) {
                                settings.betaQiraatEnabled = true
                                settings.acceptedBetaQiraatNotice = true
                            }
                            dismiss()
                        } label: {
                            HStack {
                                Spacer()
                                Label("Compare All 20 Riwayat", systemImage: NewerSymbol.named("flask"))
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                            }
                        }
                        .foregroundColor(settings.accentColor.color)
                    } footer: {
                        Text("Change anytime with Beta Riwayat, in the Qiraah picker.")
                    }
                }
                .themedListRowBackground()
            }
            .applyConditionalListStyle()
            .navigationTitle("All 20 Riwayat")
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
        }
        .smallMediumSheetPresentation()
    }
}

// MARK: - The place picker

/// Where to go next: the places of this surah (each with the Hafs words that change), or any surah
/// with its count of places. The explorer hands over the lists, since All Riwayat and Compare Two
/// find their places differently.
struct QiraatPlacePickerSheet: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dismiss) private var dismiss

    let surahID: Int
    let hafsAyah: Int
    /// This surah's places, in order.
    let places: [Int]
    /// The riwayat whose changed words name each place.
    let tags: [String]
    let tier: QiraatTier
    /// A surah's number of places, or nil where none is known up front (two riwayat against each
    /// other are only counted once their texts are compared).
    let count: ((Int) -> Int)?
    /// `ayah` nil = a surah was picked, else the place.
    let onPick: (_ surah: Int, _ ayah: Int?) -> Void

    /// This Surah | All Surahs, remembered across openings (Abu, 2026-11-01: "the picker should be app
    /// storage").
    @AppStorage("qiraatPlacePickerScope") private var tab = 0
    @State private var searchText = ""

    private var quranData: QuranData { QuranData.shared }

    private static func surahRowID(_ surah: Int) -> String { "surah-\(surah)" }

    private var store: QiraatPlacesStore { QiraatPlacesStore.shared }
    private var accent: Color { appearance.accent }

    var body: some View {
        let _ = RenderCounter.hit("QiraatPlacePickerSheet")
        SheetNavigationContainer {
            ScrollViewReader { proxy in
                List {
                    Group {
                        if tab == 0 {
                            thisSurahSection
                        } else {
                            surahsSection
                        }
                    }
                    .themedListRowBackground()
                }
                .applyConditionalListStyle(disableNowPlayingInset: true)
                .compactListSectionSpacing()
                .safeAreaInset(edge: .top, spacing: 0) {
                    Picker("Scope", selection: $tab) {
                        Text("This Surah").tag(0)
                        Text("All Surahs").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    .heldToReadingColumn()
                    .background(.ultraThinMaterial)
                    .overlay(Divider(), alignment: .bottom)
                }
                .adaptiveSafeArea(edge: .bottom) {
                    if tab == 1 {
                        SearchBar(text: $searchText, placeholder: String(localized: "Search surahs"))
                            .padding(.horizontal, 24)
                            .padding(.bottom, BottomBarCushion.standard)
                            .background(Color.white.opacity(0.00001))
                    }
                }
                .navigationTitle("Go to a Place")
                .navigationBarTitleDisplayMode(.inline)
                .sheetDismissToolbar()
                .accentWashedBackground()
                .onAppear { landOnCurrentSurah(proxy) }
                .onChange(of: tab) { _ in landOnCurrentSurah(proxy) }
            }
        }
        .smallMediumSheetPresentation()
    }

    /// All Surahs opens on the surah the explorer is in (Abu, 2026-11-01: "should scroll down to what
    /// surah I'm in and should highlight it"). Two non-animated jumps: the sheet is still presenting
    /// when the list first appears, and a scope switch has just swapped the rows.
    private func landOnCurrentSurah(_ proxy: ScrollViewProxy) {
        guard tab == 1 else { return }
        let target = Self.surahRowID(surahID)
        for delay in [0.25, 0.7] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                proxy.scrollTo(target, anchor: .center)
            }
        }
    }

    private var thisSurahSection: some View {
        let name = quranData.surah(surahID)?.displayName ?? String(localized: "Surah \(surahID)")
        return Section(header: SectionHeaderLine(name.localizedUppercase) {
            CountPill(count: places.count, countText: places.count == 1 ? String(localized: "1 place") : String(localized: "\(places.count) places"))
        }) {
            if places.isEmpty {
                EmptyStateView("No place in this surah, or the places are still being found. Pick another surah under All Surahs.",
                               symbol: "arrow.left.and.right.text.vertical", size: .page)
            }
            ForEach(places, id: \.self) { ayah in
                Button {
                    Settings.shared.hapticFeedback()
                    onPick(surahID, ayah)
                    dismiss()
                } label: {
                    placeRow(ayah)
                }
                .buttonStyle(.plain)
                .rowWash(ayah == hafsAyah ? ReaderRowTint.accent(accent, defaultView: appearance.defaultView) : nil)
            }
        }
    }

    private func placeRow(_ ayah: Int) -> some View {
        let text = quranData.ayah(surah: surahID, ayah: ayah)?.rawArabicText(surahId: surahID, qiraahOverride: "") ?? ""
        let tokens = QiraatWordDiff.tokens(of: text)
        let differing = store.differing(surah: surahID, ayah: ayah, tags: tags, tier: tier)
        var words = Set<Int>()
        for entry in differing { words.formUnion(entry.words) }
        let phrase = words.sorted().compactMap { tokens.indices.contains($0) ? QiraatTint.withoutStopSigns(tokens[$0].text) : nil }
            .joined(separator: " · ")
        // What the words mean in Hafs: a word is never shown without it (Abu, 2027-01-01).
        let glosses = WordByWordStore.shared.glosses(surah: surahID, ayah: ayah)
        let meaning = words.sorted().compactMap { glosses?.indices.contains($0) == true ? glosses?[$0] : nil }.filter { !$0.isEmpty }
            .joined(separator: " · ")
        let isCurrent = ayah == hafsAyah
        let isOnlySpelled = phrase.isEmpty && !differing.contains { entry in
            store.places(surah: surahID, tag: entry.tag)[ayah].map { QiraatPlacesStore.counts($0, tier: .sounds) } ?? false
        }

        return HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text("Ayah \(ayah)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(isCurrent ? accent : .primary)
                    if isCurrent {
                        Image(systemName: "location.fill")
                            .font(.caption2)
                            .foregroundColor(accent)
                    }
                }
                CountPill(count: differing.count, countText: QiraatReaderNames.count(differing.map(\.tag)))
                if !meaning.isEmpty {
                    Text(meaning)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer()
            Text(!phrase.isEmpty ? phrase : isOnlySpelled ? String(localized: "Only the spelling") : String(localized: "added words"))
                .font(phrase.isEmpty ? .caption : .custom(appearance.quranDisplayFace, size: 20))
                .arabicFontDesign(custom: !phrase.isEmpty)
                .foregroundColor(phrase.isEmpty ? .secondary : accent)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
                // Wrapped lines keep the right edge (`.trailing` is the left in Arabic).
                .environment(\.layoutDirection, .leftToRight)
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }

    private var filteredSurahs: [Surah] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return quranData.quran }
        return quranData.surahListResults(for: query).sorted { $0.id < $1.id }
    }

    private var surahsSection: some View {
        Section(header: Text("SURAHS")) {
            ForEach(filteredSurahs) { surah in
                let isCurrent = surah.id == surahID
                Button {
                    Settings.shared.hapticFeedback()
                    onPick(surah.id, nil)
                    dismiss()
                } label: {
                    HStack(spacing: 10) {
                        Text("\(surah.id)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 30, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            // The Arabic interface names the surah once, in Arabic, where the
                            // transliteration sits (no meaning line, no trailing Arabic name).
                            HStack(spacing: 6) {
                                if AppLanguage.isArabicScript {
                                    Text(Surah.arabicLabel(surah.nameArabic))
                                        .font(.custom(appearance.quranDisplayFace, size: 18))
                                        .arabicFontDesign(custom: true)
                                        .foregroundColor(isCurrent ? accent : .primary)
                                } else {
                                    Text(surah.nameTransliteration)
                                        .font(.subheadline.weight(isCurrent ? .semibold : .regular))
                                        .foregroundColor(isCurrent ? accent : .primary)
                                }
                                // The place rows' pin: the surah the explorer is in.
                                if isCurrent {
                                    Image(systemName: "location.fill")
                                        .font(.caption2)
                                        .foregroundColor(accent)
                                }
                            }
                            if !AppLanguage.isArabicScript {
                                Text(surah.localizedMeaning)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if let countOf = self.count {
                            let count = countOf(surah.id)
                            if count == 0 {
                                Text("alike")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            } else {
                                CountPill(count: count, countText: count == 1 ? String(localized: "1 place") : String(localized: "\(count) places"))
                            }
                        }
                        if !AppLanguage.isArabicScript {
                            Text(Surah.arabicLabel(surah.nameArabic))
                                .font(.custom(appearance.quranDisplayFace, size: 18))
                                .arabicFontDesign(custom: true)
                                .foregroundColor(.primary)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .id(Self.surahRowID(surah.id))
                // The whole cell, like every "you are here" row in the app (see rowWash).
                .rowWash(isCurrent ? ReaderRowTint.accent(accent, defaultView: appearance.defaultView) : nil)
            }
        }
    }
}
#endif
