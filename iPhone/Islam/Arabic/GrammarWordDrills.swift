#if os(iOS)
import SwiftUI

// The word drills of Grammar Practice (Abu, 2026-12-25: "testing whether a word is feminine or masculine ...
// Testing if a word is a noun verb particl Testing if plural or singular testing what case it is (mansub
// majrur and marfu) ... Inaa kaana and stuff like that how it affects"). Five drills, each about ONE word of an
// ayah the course already quotes: its kind, its gender, its number, its case, and what gave it its ending.
//
// Nothing is typed here either. The first four read the word from the grammar of every Quran word
// (`WordGrammarStore`, the Quranic Arabic Corpus) and ask only where the word itself shows the same answer, so
// two sources agree before a learner can be marked wrong:
//   - kind: a word standing alone (the article aside), or a verb that carries nothing but its own doer.
//   - gender: feminine with a round taa or on the short list of nouns feminine by usage; masculine with
//     neither. Never a word the Quran uses both ways, a collective or a number.
//   - number: a noun the corpus gives a number. Never a collective or a number word.
//   - case: a noun whose last mark is the regular sign of its case (no diptote in jarr, no sound plural).
// The fifth, what gave the word its ending, reads the jobs the lessons mark themselves: the noun of inna, the
// predicate of kaana, the noun after a harf.
//
// They are drills only. A chapter's own test never asks them: its ayahs are full of words that belong to
// later chapters. The rules were checked by eye against every word they let through (2026-12-25, 1,465 words).

// MARK: - The answers

enum GrammarWordGender: String, CaseIterable {
    case masculine, feminine

    var name: String {
        switch self {
        case .masculine: return String(localized: "Masculine", comment: "Grammar drill answer")
        case .feminine: return String(localized: "Feminine", comment: "Grammar drill answer")
        }
    }
}

enum GrammarWordCount: String, CaseIterable {
    case one, two, many

    var name: String {
        switch self {
        case .one: return String(localized: "One", comment: "Grammar drill answer: a singular noun")
        case .two: return String(localized: "Two", comment: "Grammar drill answer: a dual noun")
        case .many: return String(localized: "Three or more", comment: "Grammar drill answer: a plural noun")
        }
    }

    var why: String {
        switch self {
        case .one: return String(localized: "One: the plain form of the word, with no ending for two or for many.")
        case .two: return String(localized: "Two: the ending ـَانِ or ـَيۡنِ makes it exactly two.")
        case .many: return String(localized: "Three or more: a plural, made by an ending (ـُونَ, ـِينَ, ـَات) or by a change inside the word.")
        }
    }
}

enum GrammarWordCase: String, CaseIterable {
    case raf, nasb, jarr

    /// The short vowel that shows it: u, a or i.
    var vowel: Character {
        switch self {
        case .raf: return "u"
        case .nasb: return "a"
        case .jarr: return "i"
        }
    }

    var name: String {
        switch self {
        case .raf: return String(localized: "U-case (marfūʿ)", comment: "Grammar drill answer")
        case .nasb: return String(localized: "A-case (manṣūb)", comment: "Grammar drill answer")
        case .jarr: return String(localized: "I-case (majrūr)", comment: "Grammar drill answer")
        }
    }

    var why: String {
        switch self {
        case .raf: return String(localized: "Its last mark is a ḍammah, or -un: the u-case (marfūʿ).")
        case .nasb: return String(localized: "Its last mark is a fatḥah, or -an: the a-case (manṣūb).")
        case .jarr: return String(localized: "Its last mark is a kasrah, or -in: the i-case (majrūr).")
        }
    }
}

/// What gave a noun its ending, in the words of Grammar Foundations.
enum GrammarEndingCause: String, CaseIterable {
    case inna, innaPredicate, kaanaNoun, kaana, harf, secondNoun, object, doer

    init?(_ role: GrammarRole) {
        switch role {
        case .innaNoun: self = .inna
        case .innaPredicate: self = .innaPredicate
        case .kaanaNoun: self = .kaanaNoun
        case .kaanaPredicate: self = .kaana
        case .majroor: self = .harf
        case .muDaafIlayhi: self = .secondNoun
        case .object: self = .object
        case .doer: self = .doer
        default: return nil
        }
    }

    /// The two that inna and kāna leave as they were. A lesson points at the ending that changed, never at
    /// these, so the drill reads them off the word itself (`GrammarWordReader.showsANounInTheUCase`).
    var leavesTheWordAlone: Bool { self == .innaPredicate || self == .kaanaNoun }

    var nounCase: GrammarWordCase {
        switch self {
        case .innaPredicate, .kaanaNoun, .doer: return .raf
        case .inna, .kaana, .object: return .nasb
        case .harf, .secondNoun: return .jarr
        }
    }

    var name: String {
        switch self {
        case .inna: return String(localized: "Inna or one of its sisters came before it: a-case", comment: "Grammar drill answer")
        case .innaPredicate: return String(localized: "It is the predicate after inna, left in the u-case", comment: "Grammar drill answer")
        case .kaanaNoun: return String(localized: "It is the subject after kāna, left in the u-case", comment: "Grammar drill answer")
        case .kaana: return String(localized: "Kāna or one of its sisters turned it: a-case", comment: "Grammar drill answer")
        case .harf: return String(localized: "A ḥarf of jarr came before it: i-case", comment: "Grammar drill answer")
        case .secondNoun: return String(localized: "It is the second noun of X of Y: i-case", comment: "Grammar drill answer")
        case .object: return String(localized: "The action falls on it: a-case", comment: "Grammar drill answer")
        case .doer: return String(localized: "It is the one who acts: u-case", comment: "Grammar drill answer")
        }
    }

    var why: String {
        switch self {
        case .inna: return String(localized: "Inna and its sisters turn the subject after them to the a-case, and leave the predicate alone.")
        case .innaPredicate: return String(localized: "Inna changes only the first part. Its predicate stays in the u-case.")
        case .kaanaNoun: return String(localized: "Kāna leaves its subject in the u-case. It is the predicate that it turns.")
        case .kaana: return String(localized: "Kāna and its sisters turn the predicate to the a-case, and leave the subject alone.")
        case .harf: return String(localized: "The noun after a ḥarf of jarr is always in the i-case.")
        case .secondNoun: return String(localized: "The second noun of X of Y is always in the i-case.")
        case .object: return String(localized: "The one the action falls on is in the a-case.")
        case .doer: return String(localized: "The one who acts is in the u-case.")
        }
    }
}

extension WordKind {
    /// The kind as a drill's answer.
    var drillName: String {
        switch self {
        case .ism: return String(localized: "Noun (ism)", comment: "Grammar drill answer")
        case .fil: return String(localized: "Verb (fiʿl)", comment: "Grammar drill answer")
        case .harf: return String(localized: "Harf", comment: "Grammar drill answer")
        }
    }

    var drillWhy: String {
        switch self {
        case .ism: return String(localized: "A noun (ism): it names someone or something. Names, pronouns and words like this and that are nouns too.")
        case .fil: return String(localized: "A verb (fiʿl): it tells of an action and when it happens.")
        case .harf: return String(localized: "A ḥarf: a small word that only means something beside another word.")
        }
    }
}

// MARK: - Reading a word

/// What the corpus says of a word, kept only where the word's own letters and marks say the same.
enum GrammarWordReader {
    struct Reading {
        var kind: WordKind?
        var gender: GrammarWordGender?
        /// Whether a feminine word shows it with a round taa (else it is feminine by usage).
        var roundTaa = false
        var number: GrammarWordCount?
        var nounCase: GrammarWordCase?
    }

    /// Nouns that are feminine with no sign of it, all of them plain in the Quran.
    static let feminineByUsage: Set<String> = [
        "ارض", "شمس", "نار", "نفس", "دار", "عين", "اذن", "ام", "اخت", "امرات", "يد", "ريح", "حرب", "كاس", "جهنم", "دنيا",
    ]

    /// Never asked about: nouns the Quran uses as both genders, collectives (one word for many), number words,
    /// and the words of amount and place, where a learner's answer and the grammarian's can both be argued.
    static let leftAlone: Set<String> = [
        "سبيل", "سماء", "طريق", "حال", "سلم", "سوق", "لسان", "روح", "خير", "شر", "لمزة", "همزة",
        "نخل", "قوم", "ناس", "بقر", "نمل", "جراد", "طير", "بشر", "ذرية", "اهل", "جن", "انس", "شجر", "ثمر", "نفر", "رهط",
        "فريق", "طائفة", "امة", "حزب", "جمع", "جند", "ملا", "نسوة", "ءال",
        "كل", "بعض", "غير", "سواء", "جميع", "مثل", "ذو", "ذا", "ذي",
        "احد", "احدى", "اثنان", "اثنين", "ثلاث", "ثلاثة", "اربع", "اربعة", "خمس", "خمسة", "ست", "ستة", "سبع", "سبعة",
        "ثماني", "ثمانية", "تسع", "تسعة", "عشر", "عشرة", "مائة", "الف", "مثنى",
        "عشرون", "عشرين", "ثلاثون", "ثلاثين", "اربعون", "اربعين", "خمسون", "خمسين", "ستون", "ستين", "سبعون", "سبعين",
        "ثمانون", "ثمانين", "تسعون", "تسعين",
    ]

    /// Nouns of place and time that a learner takes for a harf: right to call a noun, unfair to ask.
    static let placeWords: Set<String> = ["فوق", "تحت", "دون", "قبل", "بعد", "عند", "بين", "مع", "حول", "خلف", "امام", "وراء"]

    static func read(_ grammar: WordGrammar, word: String) -> Reading {
        var out = Reading()
        guard let stem = grammar.stem else { return out }
        // What is joined to the word, the article aside.
        let extras = grammar.segments.filter { $0.kind != .stem && !($0.kind == .prefix && $0.tag == "DET") }
        let letters = skeleton(stem.form)
        out.kind = kind(stem, extras, letters: letters)

        guard ["N", "ADJ", "PN"].contains(stem.tag), !leftAlone.contains(letters) else { return out }
        let code = stem.features.first { ["M", "F", "MS", "FS", "MD", "FD", "MP", "FP"].contains($0) }

        if stem.tag != "PN", let code {
            // Gender: asked of one, never of a plural (a broken plural of things is treated as feminine).
            if extras.isEmpty, !code.hasSuffix("D"), !code.hasSuffix("P") {
                let roundTaa = letters.hasSuffix("ة")
                if code.hasPrefix("F") {
                    if roundTaa || feminineByUsage.contains(letters) {
                        out.gender = .feminine
                        out.roundTaa = roundTaa
                    }
                } else if !roundTaa, !feminineByUsage.contains(letters), letters.count >= 3,
                          !letters.hasSuffix("ى"), !letters.hasSuffix("اء") {
                    out.gender = .masculine
                }
            }
            if code.count == 2 {
                out.number = code.hasSuffix("S") ? .one : code.hasSuffix("D") ? .two : .many
            }
        }

        // Case: only where the last mark is the regular sign. A sound plural or a dual shows it by a letter.
        let lettered = (code?.hasSuffix("D") == true || code?.hasSuffix("P") == true)
            && (letters.hasSuffix("ين") || letters.hasSuffix("ون") || letters.hasSuffix("ان"))
        if extras.isEmpty, letters.count >= 3, !lettered, let mark = lastVowel(word) {
            let tagged: GrammarWordCase? = stem.features.contains("NOM") ? .raf
                : stem.features.contains("ACC") ? .nasb : stem.features.contains("GEN") ? .jarr : nil
            if let tagged, tagged.vowel == mark { out.nounCase = tagged }
        }
        return out
    }

    private static func kind(_ stem: WordSegment, _ extras: [WordSegment], letters: String) -> WordKind? {
        switch stem.tag {
        case "V":
            if extras.isEmpty { return .fil }
            guard extras.count == 1, extras[0].kind == .suffix, extras[0].tag == "PRON" else { return nil }
            return carriesOnlyItsDoer(stem, extras[0]) ? .fil : nil
        case "N", "ADJ", "PN", "PRON", "DEM":
            return extras.isEmpty && !placeWords.contains(letters) ? .ism : nil
        // A question or condition word is a noun or a harf by the word; the rest are nouns a learner takes for harfs.
        case "INTG", "COND", "T", "LOC", "REL", "IMPN", "INL":
            return nil
        default:
            return extras.isEmpty ? .harf : nil
        }
    }

    /// Whether a verb's one joined pronoun is its own doer (they said) and not an object (he created him):
    /// then the word is still one verb.
    private static func carriesOnlyItsDoer(_ verb: WordSegment, _ ending: WordSegment) -> Bool {
        guard let person = verb.features.first(where: { $0.count >= 2 && WordGrammarText.personCode($0) != nil }),
              ending.features == ["PRON:\(person)"] else { return false }
        // The past: he and she have no ending of their own.
        if verb.features.contains("PERF") { return person != "3MS" && person != "3FS" }
        // The present and the command: only two, many, and you (a woman) end in a pronoun.
        return person != "1P" && (person.hasSuffix("P") || person.hasSuffix("D") || person == "2FS")
    }

    /// The word's letters with no marks, every alif plain. The alif that only seats an -an tanween is left out.
    static func skeleton(_ text: String) -> String {
        var letters = String.UnicodeScalarView()
        var marks: [UInt32] = []
        for scalar in text.unicodeScalars {
            guard WordGrammarStore.isBaseLetter(scalar) else {
                marks.append(scalar.value)
                continue
            }
            let seat = scalar.value == 0x0627 && (marks.contains(0x064B) || marks.contains(0x0657))
            marks = []
            if seat { continue }
            switch scalar.value {
            case 0x0671, 0x0623, 0x0625, 0x0622: letters.append("\u{0627}")
            default: letters.append(scalar)
            }
        }
        return String(letters)
    }

    /// Whether a word is a noun in the u-case by sight alone: it ends in -un, or it wears the article and
    /// ends in a ḍammah. A verb does neither.
    static func showsANounInTheUCase(_ word: String) -> Bool {
        guard lastVowel(word) == "u" else { return false }
        let scalars = Array(word.unicodeScalars)
        let last = scalars.last { WordGrammarStore.isBaseLetter($0) || $0.value == 0x064C || $0.value == 0x065E }
        if let last, !WordGrammarStore.isBaseLetter(last) { return true }
        return scalars.count > 2 && scalars[0].value == 0x0671 && scalars[1].value == 0x0644
    }

    /// The short vowel a word ends on, a tanween counted as its vowel: u, a or i. Nil when the word ends on
    /// a letter with no vowel of its own (a long vowel, a sukoon), where the case is hidden.
    static func lastVowel(_ word: String) -> Character? {
        var scalars = Array(word.unicodeScalars)
        // The alif that seats an -an tanween is not the word's last letter.
        if scalars.last?.value == 0x0627,
           let before = scalars.dropLast().last(where: { $0.value != 0x06E2 && $0.value != 0x06ED }),
           before.value == 0x064B || before.value == 0x0657 {
            scalars.removeLast()
        }
        for scalar in scalars.reversed() {
            switch scalar.value {
            case 0x064E, 0x064B, 0x0657: return "a"
            case 0x064F, 0x064C, 0x065E: return "u"
            case 0x0650, 0x064D, 0x0656: return "i"
            default:
                if WordGrammarStore.isBaseLetter(scalar) { return nil }
            }
        }
        return nil
    }
}

// MARK: - The facts

/// One word a drill can ask about.
struct GrammarWordFact {
    /// Which of the lesson's examples it is in.
    let example: Int
    /// Which word of the example's Arabic (kind, gender, number, case), or which of its parts (cause).
    let place: Int
    /// The right answer, by its raw value.
    let answer: String
    /// A feminine word that shows it with a round taa.
    var roundTaa = false
}

enum GrammarWordFacts {
    typealias Book = [ArabicGrammarTopic: [GrammarTestSkill: [GrammarWordFact]]]

    static func facts(_ topic: ArabicGrammarTopic, _ skill: GrammarTestSkill) -> [GrammarWordFact] {
        skill == .cause ? causes[topic] ?? [] : words[topic]?[skill] ?? []
    }

    /// What gave a word its ending: the lessons' own job marks, on one word whose ending the lesson points
    /// at and whose last mark is that case's. Words another lesson marks another way are left alone.
    /// The subject after kāna and the predicate after inna are the two no lesson points at, since nothing
    /// changed them: they are asked where the word is plainly a noun in the u-case, so a verb standing as
    /// the predicate (inna Allāha yuḥibbu) is never called "left in the u-case".
    static let causes: [ArabicGrammarTopic: [GrammarWordFact]] = {
        var out: [ArabicGrammarTopic: [GrammarWordFact]] = [:]
        var seen: Set<String> = []
        for topic in ArabicGrammarTopic.lessons {
            guard let sources = GrammarTestSources.all[topic] else { continue }
            var mine: [GrammarWordFact] = []
            for (index, example) in sources.examples.enumerated() {
                for (part, piece) in example.parts.enumerated() {
                    let place = GrammarTestSources.place(example, piece)
                    guard let role = piece.role, let cause = GrammarEndingCause(role),
                          piece.ending != nil || (cause.leavesTheWordAlone && GrammarWordReader.showsANounInTheUCase(piece.text)),
                          !piece.text.contains(" "), GrammarWordReader.lastVowel(piece.text) == cause.nounCase.vowel,
                          (GrammarTestSources.jobsByPlace[place] ?? []).count <= 1,
                          seen.insert(place).inserted else { continue }
                    mine.append(GrammarWordFact(example: index, place: part, answer: cause.rawValue))
                }
            }
            out[topic] = mine
        }
        return out
    }()

    /// Whether the four word drills can be read: the Quran's text is in, and the word grammar is bundled.
    static var isReady: Bool {
        WordGrammarStore.isBundled && QuranData.shared.surah(1) != nil && QuranData.shared.surah(114) != nil
    }

    private static let lock = NSLock()
    private static var keptWords: Book?

    /// Kind, gender, number and case, read once. Empty, and read again later, while the Quran is still loading.
    static var words: Book {
        lock.lock(); defer { lock.unlock() }
        if let keptWords { return keptWords }
        guard isReady else { return [:] }
        let read = readWords()
        keptWords = read
        return read
    }

    private static func readWords() -> Book {
        var out: Book = [:]
        // A word of the Quran is asked by the first lesson that quotes it.
        var seen: Set<String> = []
        // Nouns and masculines outnumber the rest three to one: every third is kept, so no answer is the safe guess.
        var met: [String: Int] = [:]
        for topic in ArabicGrammarTopic.lessons {
            guard let sources = GrammarTestSources.all[topic] else { continue }
            var mine: [GrammarTestSkill: [GrammarWordFact]] = [:]
            func keep(_ skill: GrammarTestSkill, _ answer: String, every: Int = 1, example: Int, word: Int, roundTaa: Bool = false) {
                let key = "\(skill.rawValue).\(answer)"
                met[key, default: 0] += 1
                guard (met[key, default: 0] - 1) % every == 0 else { return }
                mine[skill, default: []].append(GrammarWordFact(example: example, place: word, answer: answer, roundTaa: roundTaa))
            }
            for (index, example) in sources.examples.enumerated() {
                guard let surah = example.surah, let ayah = example.ayah,
                      let tokens = tokens(of: example, surah: surah, ayah: ayah) else { continue }
                for (word, token) in tokens.enumerated() {
                    guard seen.insert("\(surah):\(ayah):\(token.index)").inserted,
                          let grammar = WordGrammarStore.shared.grammar(surah: surah, ayah: ayah, token: token.index, tokenText: token.text),
                          grammar.isCutFromToken else { continue }
                    let read = GrammarWordReader.read(grammar, word: token.clean)
                    if let kind = read.kind { keep(.kind, kind.rawValue, every: kind == .ism ? 3 : 1, example: index, word: word) }
                    if let gender = read.gender {
                        keep(.gender, gender.rawValue, every: gender == .masculine ? 3 : 1, example: index, word: word, roundTaa: read.roundTaa)
                    }
                    if let number = read.number { keep(.number, number.rawValue, example: index, word: word) }
                    if let nounCase = read.nounCase { keep(.caseName, nounCase.rawValue, example: index, word: word) }
                }
            }
            out[topic] = mine
        }
        return out
    }

    /// The example's words as tokens of its ayah's own text: where each sits in the ayah, its raw letters
    /// (what the word grammar cuts), and the letters without a stop sign.
    private static func tokens(of example: GrammarExample, surah: Int, ayah: Int) -> [(index: Int, text: String, clean: String)]? {
        guard let raw = QuranData.shared.surah(surah)?.ayahs.first(where: { $0.id == ayah })?.textHafs else { return nil }
        let all = raw.split(whereSeparator: \.isWhitespace).enumerated()
            .map { (index: $0.offset, text: String($0.element), clean: withoutStops(String($0.element))) }
            .filter { !$0.clean.isEmpty }
        let want = example.arabic.split(separator: " ").map(String.init)
        guard !want.isEmpty, all.count >= want.count else { return nil }
        for start in 0...(all.count - want.count) where zip(all[start...], want).allSatisfy({ $0.clean == $1 }) {
            return Array(all[start..<(start + want.count)])
        }
        return nil
    }

    /// A token without the stop signs the lessons' quotes leave out (`Scripts/verify_grammar_quotes.py`).
    private static func withoutStops(_ token: String) -> String {
        String(String.UnicodeScalarView(token.unicodeScalars.filter {
            !(0x06D6...0x06DB).contains($0.value) && $0.value != 0x06DE && $0.value != 0x06E9
        }))
    }
}

// MARK: - The questions

extension GrammarTestFactory {
    /// One question of a word drill, from the lesson's `index`th fact of that kind.
    mutating func buildWord(_ topic: ArabicGrammarTopic, in tier: GrammarTestTier, skill: GrammarTestSkill, index: Int,
                            sources: GrammarTestSources, key: String) -> GrammarTestQuestion? {
        let facts = GrammarWordFacts.facts(topic, skill)
        guard facts.indices.contains(index), sources.examples.indices.contains(facts[index].example) else { return nil }
        let fact = facts[index], example = sources.examples[fact.example]

        // The ayah with the one word in the accent: the lesson's own colours would give a job away.
        let pieces = skill == .cause ? example.parts.map(\.text) : example.arabic.split(separator: " ").map(String.init)
        guard pieces.indices.contains(fact.place) else { return nil }
        let prompt = pieces.enumerated().map { $0.offset == fact.place ? GrammarPart.focus($0.element) : .plain($0.element) }

        let ask: String, explain: String
        var names: [String], answer: Int
        switch skill {
        case .kind:
            guard let kind = WordKind(rawValue: fact.answer), let place = WordKind.allCases.firstIndex(of: kind) else { return nil }
            ask = String(localized: "What kind of word is the highlighted word?")
            names = WordKind.allCases.map(\.drillName)
            answer = place
            explain = kind.drillWhy
        case .gender:
            guard let gender = GrammarWordGender(rawValue: fact.answer), let place = GrammarWordGender.allCases.firstIndex(of: gender) else { return nil }
            ask = String(localized: "Is the highlighted word masculine or feminine?")
            names = GrammarWordGender.allCases.map(\.name)
            answer = place
            explain = gender == .masculine
                ? String(localized: "Masculine: it has no sign of the feminine, and it is not one of the nouns that are feminine by usage.")
                : fact.roundTaa ? String(localized: "Feminine: it ends in the round tāʾ (ة), the usual sign of the feminine.")
                : String(localized: "Feminine by usage: it has no ة, so it is learned with the word, like the sun and the earth.")
        case .number:
            guard let number = GrammarWordCount(rawValue: fact.answer), let place = GrammarWordCount.allCases.firstIndex(of: number) else { return nil }
            ask = String(localized: "Is the highlighted word one, two, or three or more?")
            names = GrammarWordCount.allCases.map(\.name)
            answer = place
            explain = number.why
        case .caseName:
            guard let nounCase = GrammarWordCase(rawValue: fact.answer), let place = GrammarWordCase.allCases.firstIndex(of: nounCase) else { return nil }
            ask = String(localized: "Which case is the highlighted word in?")
            names = GrammarWordCase.allCases.map(\.name)
            answer = place
            explain = nounCase.why
        case .cause:
            guard let cause = GrammarEndingCause(rawValue: fact.answer) else { return nil }
            ask = String(localized: "What gave the highlighted word its ending?")
            // The causes of the same case first: they are the ones worth telling apart.
            let others = GrammarEndingCause.allCases.filter { $0 != cause }
            let wrong = Array((shuffled(others.filter { $0.nounCase == cause.nounCase })
                               + shuffled(others.filter { $0.nounCase != cause.nounCase })).prefix(3))
            names = shuffled([cause] + wrong).map(\.name)
            answer = names.firstIndex(of: cause.name) ?? 0
            explain = cause.why
        default:
            return nil
        }
        let choices = names.enumerated().map { GrammarTestChoice(id: $0.offset, text: $0.element, isArabic: false) }
        return GrammarTestQuestion(
            tier: tier, skill: skill, topic: topic, sourceKey: key, ask: ask, prompt: prompt,
            isQuran: example.reference != nil, choices: choices, answer: answer, explain: explain,
            example: example, hint: GrammarMarkup.plain(example.translation))
    }
}
#endif
