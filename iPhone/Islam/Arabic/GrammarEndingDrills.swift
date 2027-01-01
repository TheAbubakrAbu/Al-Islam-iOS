#if os(iOS)
import SwiftUI

// Guess the Ending: two drills of Grammar Practice over the whole Quran (Abu, 2027-01-01: "a test to check i'raab for
// verbs and nouns for nouns ask whether would be fatha kasra damma or the tanween or sukoon like gives Quran ayahs and
// hides the last letter tashkeel and you have to guess and then something similar with verbs but then you'd have to be
// careful with the nuun and the alif").
//
// An ayah is shown with one word's ending taken off, and the learner puts it back. Nothing is typed: the ending and the
// reason for it are the ones the word's own card gives (`WordEndingStore`, Why It Ends This Way). What is asked:
//   - a noun whose mark shows: the three vowels, each plain and with tanwīn. Six choices, so none stands out.
//   - a present verb whose mark shows: the three vowels and the sukūn. The kasrah is there because it is never right.
//   - a plural of men or a dual, and the five verbs: the word in its two forms, since a letter shows their state.
// Left out, so a right answer is never marked wrong: a word that never changes, one scholars explain in two ways, one
// with a pronoun attached, a tanwīn written as a small meem, a hidden mark, and a word ending in a hamzah whose seat
// would give the vowel away.

/// One word of the Quran with its ending hidden, and the endings on offer.
struct GrammarEndingItem {
    struct Form: Equatable {
        /// The whole word with this ending.
        let word: String
        /// The ending in words: "ḍammah with tanwīn", "the nūn drops".
        let name: String
    }

    let location: WordLocation
    let ending: WordEnding
    /// The ayah's words, without the stop signs.
    let words: [String]
    let place: Int
    /// The asked word with its ending taken off.
    let shown: String
    let forms: [Form]
    let answer: Int
    /// Why it has its tanwīn or does not, where the word or the next one shows it.
    let tanweenNote: String?
    let translation: String
    let reading: String
}

enum GrammarEndingDrill {
    /// What kind of ending is asked, so a round mixes them and no answer is a safe guess.
    enum Kind: String, CaseIterable {
        case u, un, a, an, i, `in`
        /// A plural of men with its wāw, and with its yāʾ.
        case pluralU, pluralY
        case dual
        /// A mark standing in for another: a plural in -āt with a kasrah, a noun without tanwīn with a fatḥah.
        case swapped
        case verbU, verbA, verbSukoon
        /// The five verbs: the nūn kept, and dropped after lan or after lam.
        case noonStays, noonDropsA, noonDropsSukoon

        var skill: GrammarTestSkill {
            switch self {
            case .verbU, .verbA, .verbSukoon, .noonStays, .noonDropsA, .noonDropsSukoon: return .verbEnding
            default: return .nounEnding
            }
        }
    }

    /// The kinds of one round of ten, shuffled before they are asked.
    static func deck(_ skill: GrammarTestSkill) -> [Kind] {
        skill == .verbEnding
            ? [.verbU, .verbU, .verbA, .verbA, .verbSukoon, .verbSukoon, .noonStays, .noonStays, .noonDropsA, .noonDropsSukoon]
            : [.u, .un, .a, .an, .i, .in, .pluralU, .pluralY, .dual, .swapped]
    }

    /// Long enough to read the word in its sentence, short enough for one card.
    static let ayahLength = 3...14

    static var isBundled: Bool { ThemesPack.url("WordEndings") != nil }

    /// Whether the Quran's text is in, which both drills read.
    static var isReady: Bool { isBundled && GrammarWordFacts.isReady }

    // MARK: Which words

    static func kind(_ ending: WordEnding) -> Kind? {
        guard ending.state != .fixed, ending.attached.isEmpty, !ending.hasSmallMeem, !ending.hasTwoReadings,
              !["?", "unsure", "women", "emph"].contains(ending.job) else { return nil }
        if ending.isVerb {
            switch ending.sign {
            case "u": return .verbU
            case "a": return .verbA
            case "0": return .verbSukoon
            case "nun_w2", "nun_w3", "nun_a2", "nun_a3", "nun_y": return .noonStays
            case "cut_w2", "cut_w3", "cut_a2", "cut_a3", "cut_y": return ending.state == .mansub ? .noonDropsA : .noonDropsSukoon
            default: return nil
            }
        }
        switch ending.sign {
        case "smp": return ending.state == .marfu ? .pluralU : .pluralY
        case "dual": return .dual
        case "aat", "dip": return .swapped
        default: return Kind(rawValue: ending.sign).flatMap { [.u, .un, .a, .an, .i, .in].contains($0) ? $0 : nil }
        }
    }

    private static let lock = NSLock()
    private static var kept: [Kind: [WordLocation]]?

    /// Every word that can be asked, by kind: read once, off the main thread, when a round is first built.
    static var words: [Kind: [WordLocation]] {
        lock.lock(); defer { lock.unlock() }
        if let kept { return kept }
        let read = WordEndingStore.shared.words(inAyahsOf: ayahLength, by: kind)
        if !read.isEmpty { kept = read }
        return read
    }

    // MARK: One word

    static func item(at location: WordLocation) -> GrammarEndingItem? {
        guard let ending = WordEndingStore.shared.ending(at: location), let kind = kind(ending),
              let ayah = QuranData.shared.surah(location.surah)?.ayahs.first(where: { $0.id == location.ayah }) else { return nil }
        let tokens = ayah.textHafs.split(whereSeparator: \.isWhitespace).map { GrammarWordFacts.withoutStops(String($0)) }
        guard ayahLength.contains(tokens.count), tokens.indices.contains(location.token), !tokens[location.token].isEmpty,
              let cut = cut(tokens[location.token], kind: kind, ending: ending) else { return nil }
        // The same word again in the ayah, its ending on show, would answer for it.
        let answers = [tokens[location.token], cut.forms[cut.answer].word]
        guard !tokens.enumerated().contains(where: { other in
            other.offset != location.token && answers.contains { other.element.contains($0) }
        }) else { return nil }
        return GrammarEndingItem(
            location: location, ending: ending, words: tokens.filter { !$0.isEmpty },
            place: tokens[..<location.token].filter { !$0.isEmpty }.count,
            shown: cut.shown, forms: cut.forms, answer: cut.answer,
            tanweenNote: tanweenNote(tokens[location.token], kind: kind, at: location),
            translation: ayah.textEnglishSaheeh, reading: ayah.textTransliteration)
    }

    private typealias Cut = (shown: String, forms: [GrammarEndingItem.Form], answer: Int)

    private static func cut(_ word: String, kind: Kind, ending: WordEnding) -> Cut? {
        switch kind {
        case .pluralU, .pluralY:
            return twoForms(word, [("\u{064F}ونَ", "\u{0650}ينَ")],
                            names: (String(localized: "with a wāw"), String(localized: "with a yāʾ")))
        case .dual:
            return twoForms(word, [("\u{064E}انِ", "\u{064E}ي\u{06E1}نِ"), ("\u{064E}\u{0670}نِ", "\u{064E}ي\u{06E1}نِ")],
                            names: (String(localized: "with an alif"), String(localized: "with a yāʾ")))
        case .noonStays, .noonDropsA, .noonDropsSukoon:
            // A long vowel before a hamzah wears a maddah on the page; the two forms are shown without it.
            let plain = word.unicodeScalars.last?.value == 0x0653 ? String(word.unicodeScalars.dropLast())
                : word.replacingOccurrences(of: "و\u{0653}ا\u{06E1}", with: "وا\u{06E1}").replacingOccurrences(of: "و\u{0653}ا\u{0652}", with: "وا\u{0652}")
            return twoForms(plain, [("\u{064F}ونَ", "\u{064F}وا\u{0652}"), ("\u{064E}و\u{06E1}نَ", "\u{064E}و\u{06E1}ا\u{0652}"),
                                    ("\u{064E}انِ", "\u{064E}ا"), ("\u{0650}ينَ", "\u{0650}ي")],
                            names: (String(localized: "the nūn stays"), String(localized: "the nūn drops")))
        default:
            return marked(word, kind: kind, sign: ending.sign)
        }
    }

    /// A word whose state a letter shows, in its two forms. The first pair whose ending the word has is the one.
    private static func twoForms(_ word: String, _ pairs: [(String, String)], names: (String, String)) -> Cut? {
        let scalars = Array(word.unicodeScalars)
        func stem(_ ending: String) -> String? {
            let tail = Array(ending.unicodeScalars)
            guard scalars.count > tail.count + 1, Array(scalars.suffix(tail.count)) == tail else { return nil }
            var view = String.UnicodeScalarView()
            view.append(contentsOf: scalars.dropLast(tail.count))
            return String(view)
        }
        // A short ending (-ā, -ī) ends many words, so the long ones are tried first.
        let long = pairs.compactMap { pair in stem(pair.0).map { (stem: $0, pair: pair, answer: 0) } }.first
        let other = pairs.compactMap { pair in stem(pair.1).map { (stem: $0, pair: pair, answer: 1) } }.first
        guard let found = long ?? other else { return nil }
        return (found.stem + "\u{0640}\u{0640}\u{0640}",
                [.init(word: found.stem + found.pair.0, name: names.0), .init(word: found.stem + found.pair.1, name: names.1)],
                found.answer)
    }

    private struct Mark {
        let code: String
        /// The mark in its plain shape, whichever way the mushaf turns it for the letter that follows.
        let written: String
        /// Every way the mushaf writes it.
        let onThePage: Set<UInt32>
        let name: String
    }

    private static let marks: [Mark] = [
        Mark(code: "u", written: "\u{064F}", onThePage: [0x064F], name: String(localized: "ḍammah", comment: "Grammar drill answer")),
        Mark(code: "un", written: "\u{064C}", onThePage: [0x064C, 0x065E], name: String(localized: "ḍammah with tanwīn", comment: "Grammar drill answer")),
        Mark(code: "a", written: "\u{064E}", onThePage: [0x064E], name: String(localized: "fatḥah", comment: "Grammar drill answer")),
        Mark(code: "an", written: "\u{064B}", onThePage: [0x064B, 0x0657], name: String(localized: "fatḥah with tanwīn", comment: "Grammar drill answer")),
        Mark(code: "i", written: "\u{0650}", onThePage: [0x0650], name: String(localized: "kasrah", comment: "Grammar drill answer")),
        Mark(code: "in", written: "\u{064D}", onThePage: [0x064D, 0x0656], name: String(localized: "kasrah with tanwīn", comment: "Grammar drill answer")),
        Mark(code: "0", written: "\u{06E1}", onThePage: [0x06E1, 0x0652], name: String(localized: "sukūn", comment: "Grammar drill answer")),
    ]

    /// A word whose state its last mark shows. Nil where the page does not show that one mark and nothing else.
    private static func marked(_ word: String, kind: Kind, sign: String) -> Cut? {
        var scalars = Array(word.unicodeScalars)
        // The alif that only seats -an.
        let tanweenA: Set<UInt32> = [0x064B, 0x0657]
        if scalars.count > 2, scalars[scalars.count - 1].value == 0x0627, tanweenA.contains(scalars[scalars.count - 2].value) {
            scalars.removeLast()
        }
        guard let last = scalars.lastIndex(where: WordGrammarStore.isBaseLetter), last > 0 else { return nil }
        let tail = scalars[(last + 1)...].filter { $0.value != 0x0651 }
        guard tail.count == 1, let mark = marks.first(where: { $0.onThePage.contains(tail[0].value) }) else { return nil }
        // A mark that stands in for another: the page is right, and the card says why.
        guard kind == .swapped ? ["i", "in", "a"].contains(mark.code) : mark.code == sign else { return nil }
        // Any hamzah but the one alone after a long ā sits on a seat its vowel chose.
        let letter = scalars[last].value
        let hamzahs: Set<UInt32> = [0x0621, 0x0623, 0x0624, 0x0625, 0x0626]
        let afterAlif = letter == 0x0621 && scalars[..<last].last(where: WordGrammarStore.isBaseLetter)?.value == 0x0627
        guard !hamzahs.contains(letter) || afterAlif else { return nil }

        // A shaddah is the letter's own and stays.
        var bare = String.UnicodeScalarView()
        bare.append(contentsOf: scalars[...last] + scalars[(last + 1)...].filter { $0.value == 0x0651 })
        let stem = String(bare)
        let seatsAlif = !afterAlif && letter != 0x0629
        let offered = marks.filter { kind.skill == .verbEnding ? ["u", "a", "i", "0"].contains($0.code) : $0.code != "0" }
        let forms = offered.map { GrammarEndingItem.Form(word: stem + $0.written + ($0.code == "an" && seatsAlif ? "ا" : ""), name: $0.name) }
        guard let answer = offered.firstIndex(where: { $0.code == mark.code }) else { return nil }
        return (stem, forms, answer)
    }

    /// The other half of a noun's ending: a vowel for its job, and a tanwīn when nothing takes it away.
    private static func tanweenNote(_ word: String, kind: Kind, at location: WordLocation) -> String? {
        guard kind.skill == .nounEnding, ![.pluralU, .pluralY, .dual].contains(kind) else { return nil }
        let letters = word.unicodeScalars
        if letters.contains(where: { [0x064C, 0x065E, 0x064B, 0x0657, 0x064D, 0x0656].contains($0.value) }) {
            return String(localized: "It has tanwīn because it has no ٱلۡ, and no word after it completes it.")
        }
        let grammar = WordGrammarStore.shared.grammar(surah: location.surah, ayah: location.ayah, token: location.token, tokenText: word)
        if grammar?.segments.contains(where: { $0.tag == "DET" }) == true {
            return String(localized: "It has no tanwīn because of its ٱلۡ.")
        }
        let next = WordEndingStore.shared.ending(at: WordLocation(surah: location.surah, ayah: location.ayah, token: location.token + 1))
        if next?.job == "poss" || next?.job == "poss_z" {
            return String(localized: "It has no tanwīn because the word after it completes it.")
        }
        return nil
    }

    // MARK: The key a missed question is kept by

    static func packed(_ location: WordLocation) -> Int { location.surah * 1_000_000 + location.ayah * 1_000 + location.token }

    static func location(packed: Int) -> WordLocation? {
        let surah = packed / 1_000_000, ayah = packed / 1_000 % 1_000
        guard (1...114).contains(surah), ayah > 0 else { return nil }
        return WordLocation(surah: surah, ayah: ayah, token: packed % 1_000)
    }
}

extension WordEndingStore {
    /// The places of every word `kind` wants, in the ayahs of that many words. A word's kind is its rule's, so it is
    /// worked out once a rule (1,491 of them) and not once a word (77,429).
    func words<Kind: Hashable>(inAyahsOf length: ClosedRange<Int>, by kind: (WordEnding) -> Kind?) -> [Kind: [WordLocation]] {
        var out: [Kind: [WordLocation]] = [:]
        everyRow { rules in rules.map { WordEnding(rule: $0, quotes: []).flatMap(kind) } } visit: { kinds, surah, ayah, rows in
            guard length.contains(rows.count) else { return }
            for (token, row) in rows.enumerated() {
                guard let rule = row.first, kinds.indices.contains(rule), let kind = kinds[rule] else { continue }
                out[kind, default: []].append(WordLocation(surah: surah, ayah: ayah, token: token))
            }
        }
        return out
    }
}

// MARK: - The questions

extension GrammarTestFactory {
    /// A round of one of the two: a kind of ending at a time, no ayah twice.
    mutating func endingDrill(_ skill: GrammarTestSkill, length: Int = 10) -> [GrammarTestQuestion] {
        let words = GrammarEndingDrill.words
        var out: [GrammarTestQuestion] = []
        var ayahs: Set<String> = []
        var deck: [GrammarEndingDrill.Kind] = []
        var tries = 0
        while out.count < length, tries < length * 30 {
            tries += 1
            if deck.isEmpty { deck = shuffled(GrammarEndingDrill.deck(skill)) }
            guard let kind = deck.last, let pool = words[kind], !pool.isEmpty else { _ = deck.popLast(); continue }
            let location = pool[Int.random(in: pool.indices, using: &generator)]
            guard !ayahs.contains(location.ayahKey), let question = buildEnding(skill, at: location) else { continue }
            ayahs.insert(location.ayahKey)
            deck.removeLast()
            out.append(question)
        }
        return out
    }

    func buildEnding(_ skill: GrammarTestSkill, at location: WordLocation) -> GrammarTestQuestion? {
        guard let item = GrammarEndingDrill.item(at: location), GrammarEndingDrill.kind(item.ending)?.skill == skill,
              let tier = tiers.first(where: { $0.topics.contains(item.ending.lesson) }) else { return nil }
        let topic = item.ending.lesson
        let prompt = item.words.enumerated().map { $0.offset == item.place ? GrammarPart.focus(item.shown) : .plain($0.element) }
        // The answer's card is the whole ayah as the mushaf writes it, the ending back in its place.
        let answered = item.words.enumerated().map { $0.offset == item.place ? GrammarPart.focus($0.element) : .plain($0.element) }
        return GrammarTestQuestion(
            tier: tier, skill: skill, topic: topic,
            sourceKey: Self.sourceKey(topic, skill, GrammarEndingDrill.packed(location)),
            ask: item.forms.count == 2 ? String(localized: "Which form of the highlighted word belongs here?")
                : String(localized: "The highlighted word has lost its last mark. Which one is it?"),
            prompt: prompt, isQuran: true,
            choices: item.forms.enumerated().map { GrammarTestChoice(id: $0.offset, text: $0.element.word, isArabic: true, note: $0.element.name) },
            answer: item.answer,
            explain: [item.ending.sentence, item.tanweenNote ?? ""].filter { !$0.isEmpty }.joined(separator: " "),
            example: .quran(arabic: item.words.joined(separator: " "), reference: "\(location.surah):\(location.ayah)", parts: answered,
                            translation: item.translation, reading: item.reading),
            hint: item.translation)
    }
}
#endif
