#if os(iOS)
import SwiftUI

// The learning cards of a word's Grammar page, for the word and its neighbors (Abu, 2027-01-01: "if I click on بلغت and
// before it is قد ... it can also be a fatha cause of these other things and here are some other examples boom And then
// just a bunch of cards"):
//   - The Word Before It: what the small word in front means, and whether it changes the ending (`SmallWord`).
//   - The Ending Says Who: بَلَغۡتُ, بَلَغۡتَ, بَلَغۡتِ, built from the word itself (`WordDoer`).
//   - Other Reasons for a Fatḥah: what else ends a word that way, each with a word of the Quran (`EndingCause`).
//   - The Same Word, Other Endings: بَعۡدُ, بَعۡدِ, بَعۡدَ and بَعۡدِهِمۡ, each with its reason (`WordOtherEndings`; the same day:
//     "like من بعدُ and بعدِ and بعدِهم etc just all sorts of stuff").
//   - More Like It: other ayahs of the same rule (`EndingMoreLikeIt`).
// قَدۡ never gives a verb its fatḥah, and the card says so: only the words of `SmallWord` marked `changes` do anything
// to an ending. No Arabic of the Quran is typed here: an example is a place, and its words are read off the ayah.

/// A few words of an ayah, one of them the word it is about.
struct EndingExample: Hashable, Identifiable {
    let location: WordLocation
    /// How many words before and after it are shown.
    var before = 0
    var after = 0

    var id: String { "\(location.surah):\(location.ayah):\(location.token)" }

    /// "110:1:2", and the words shown around it.
    init(_ place: String, before: Int = 0, after: Int = 0) {
        let n = place.split(separator: ":").compactMap { Int($0) }
        location = WordLocation(surah: n.first ?? 0, ayah: n.count > 1 ? n[1] : 0, token: n.count > 2 ? n[2] : 0)
        self.before = before
        self.after = after
    }

    init(location: WordLocation, before: Int) {
        self.location = location
        self.before = before
    }

    /// The ayah's words, without the stop signs; empty for a ۞.
    static func tokens(surah: Int, ayah: Int) -> [String] {
        guard let ayah = QuranData.shared.ayah(surah: surah, ayah: ayah) else { return [] }
        return ayah.textHafs.split(whereSeparator: \.isWhitespace).map { GrammarWordFacts.withoutStops(String($0)) }
    }

    /// The words before it, it, and the words after it; nil when the ayah is not there.
    var phrase: (before: String, word: String, after: String)? {
        let tokens = Self.tokens(surah: location.surah, ayah: location.ayah)
        guard tokens.indices.contains(location.token), location.token >= before, location.token + after < tokens.count else { return nil }
        let first = tokens[(location.token - before)..<location.token].filter { !$0.isEmpty }.joined(separator: " ")
        let last = tokens[(location.token + 1)..<(location.token + 1 + after)].filter { !$0.isEmpty }.joined(separator: " ")
        return (first, tokens[location.token], last)
    }
}

/// What the grammar of a word turns on, for the cards about it.
enum WordTense {
    case past, present, command, noun, other

    init(_ ending: WordEnding) {
        if ending.job.hasPrefix("past_") { self = .past }
        else if ending.job.hasPrefix("cmd_") { self = .command }
        else if ending.isVerb { self = .present }
        else if ending.state != .fixed || ["la_kind", "cutoff", "voc_one"].contains(ending.job) { self = .noun }
        else { self = .other }
    }

    var isVerb: Bool { self == .past || self == .present }
}

// MARK: - The word before it

/// A small word right before the word, where the two belong together.
struct SmallWord {
    /// One of the things this small word can do, with an example.
    struct Use: Identifiable {
        let title: String
        let caption: String
        let example: EndingExample
        var id: String { example.id }
    }

    /// The word and what it does, so that ayahs of the same kind can be found: "qad", "ma-not".
    let id: String
    /// As it stands in the ayah, without a وَ or a فَ attached in front: قَدۡ of وَلَقَدۡ.
    let text: String
    /// Whether it decides the ending of the word after it.
    let changes: Bool
    let sentence: String
    let uses: [Use]
    let lesson: ArabicGrammarTopic

    private var isCutOff: Bool { id == "prep-cutoff" }

    var heading: String {
        isCutOff ? String(localized: "Before and After") : changes ? String(localized: "It Changes the Ending") : String(localized: "It Changes Nothing")
    }

    /// The first words of its popover.
    var more: String {
        if isCutOff { return String(localized: "“Before” and “after” need a word to complete them. When it is said, they change like any noun. When it is left out, they stay on a ḍammah.") }
        return changes ? String(localized: "Some small words decide how the next word ends. This is one of them, so look for it first.")
            : String(localized: "Many small words only add a meaning. The next word keeps the ending it has for its own reason.")
    }

    /// The letters alone, every alif plain.
    static func bare(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.compactMap { scalar -> Unicode.Scalar? in
            switch scalar.value {
            case 0x0671, 0x0623, 0x0625, 0x0622: return "\u{0627}"
            case 0x0621...0x063A, 0x0641...0x064A: return scalar
            default: return nil
            }
        }))
    }

    /// The word before `index`, past a ۞, and its place.
    static func place(before index: Int, in tokens: [String]) -> Int? {
        guard index > 0, let place = tokens[..<index].lastIndex(where: { !$0.isEmpty }) else { return nil }
        return place
    }

    /// `tokens` are the ayah's words as `EndingExample.tokens` gives them.
    init?(before location: WordLocation, ending: WordEnding, tokens: [String]) {
        guard tokens.indices.contains(location.token), let place = Self.place(before: location.token, in: tokens),
              let grammar = WordGrammarStore.shared.grammar(surah: location.surah, ayah: location.ayah, token: place, tokenText: tokens[place]),
              let stem = grammar.stem, let own = Self.stemText(stem.form),
              // With a pronoun attached, its work is done: إِنَّهُمۡ.
              !grammar.segments.contains(where: { $0.kind == .suffix && $0.tag == "PRON" }) else { return nil }
        let tense = WordTense(ending)
        let word = tokens[location.token]
        let before = WordEndingStore.shared.ending(at: WordLocation(surah: location.surah, ayah: location.ayah, token: place))?.job ?? ""
        text = own

        /// A word that adds its meaning and leaves the ending alone.
        func plain(_ id: String, _ meaning: String, _ lesson: ArabicGrammarTopic, _ uses: [Use] = []) -> Found {
            (id, false, meaning + " " + String(localized: "It does not change the ending: \(word) ends the same way without it."), lesson, uses)
        }
        func governs(_ id: String, _ sentence: String, _ lesson: ArabicGrammarTopic, _ uses: [Use] = []) -> Found {
            (id, true, sentence, lesson, uses)
        }
        guard let found = Self.find(tag: stem.tag, letters: Self.bare(own), own: own, before: before, tense: tense, ending: ending,
                                    hasKaaf: grammar.segments.first?.kind == .prefix && Self.bare(grammar.segments[0].form) == "ك",
                                    plain: plain, governs: governs) else { return nil }
        (id, changes, sentence, lesson, uses) = found
    }

    private typealias Found = (id: String, changes: Bool, sentence: String, lesson: ArabicGrammarTopic, uses: [Use])
    private typealias Make = (String, String, ArabicGrammarTopic, [Use]) -> Found

    /// The stem's own letters: the shaddah a word takes from the one before it (لَّمۡ) is not its own.
    private static func stemText(_ form: String) -> String? {
        var letters = Array(GrammarWordFacts.withoutStops(form).unicodeScalars)
        if letters.count > 2, letters[1] == "\u{0651}" { letters.remove(at: 1) }
        return letters.isEmpty ? nil : String(String.UnicodeScalarView(letters))
    }

    private static func find(tag: String, letters: String, own: String, before: String, tense: WordTense, ending: WordEnding, hasKaaf: Bool,
                             plain: Make, governs: Make) -> Found? {
        let job = ending.job
        switch (tag, letters) {
        // Certainty and time
        case ("CERT", "قد") where tense == .past:
            return plain("qad-past", String(localized: "Before a past verb, \(own) means “already” or “certainly”: it has truly happened."), .harf, qad)
        case ("CERT", "قد") where tense == .present:
            return plain("qad-present", String(localized: "Before a present verb, \(own) means “sometimes”, or “surely”."), .harf, qad)
        case ("FUT", "سوف") where tense == .present:
            return plain("sawfa", String(localized: "The word \(own) means “will”. It moves the verb to the future."), .present,
                         [Use(title: String(localized: "“Will”"), caption: String(localized: "Before a present verb"), example: EndingExample("102:3:2", before: 1))])

        // Not
        case ("NEG", "لم") where ending.state == .majzum:
            return governs("lam", String(localized: "The word \(own) means “did not”. It moves the verb to the past, and makes it majzūm."), .negation, not)
        case ("NEG", "لما") where ending.state == .majzum:
            return governs("lamma-not", String(localized: "Here \(own) means “not yet”. It makes the verb majzūm."), .negation, lamma)
        case ("NEG", "لن") where ending.state == .mansub:
            return governs("lan", String(localized: "The word \(own) means “will not”, or “never”. It makes the verb manṣūb."), .negation, not)
        case ("PRO", "لا") where ending.state == .majzum, ("NEG", "لا") where job == "forbid":
            return governs("la-dont", String(localized: "Here \(own) tells someone not to do it. It makes the verb majzūm."), .negation, la)
        case ("NEG", "لا") where job == "la_kind":
            return governs("la-none", String(localized: "Here \(own) means “no … at all”. It gives the noun a fatḥah without tanwīn."), .negation, la)
        case ("NEG", "لا") where tense == .present && ending.state == .marfu:
            return plain("la-not", String(localized: "Here \(own) means “not”. It only denies."), .negation, la)
        case ("NEG", "ما") where tense.isVerb && ending.state != .mansub:
            return plain("ma-not", String(localized: "Here \(own) means “not”."), .negation, ma)
        case ("NEG", "ان") where tense.isVerb:
            return plain("in-not", String(localized: "Here \(own) means “not”."), .negation, inIf)

        // If, when, who
        case ("COND", "ان") where job == "cond":
            return governs("in-if", String(localized: "The word \(own) means “if”. It makes the verb majzūm."), .conditional, inIf)
        case ("COND", "ان") where tense == .past:
            return plain("in-if-past", String(localized: "The word \(own) means “if”. It makes a present verb majzūm, but a past verb never changes."), .conditional, inIf)
        case ("COND", "من") where job == "cond", ("REL", "من") where job == "cond":
            return governs("man-whoever", String(localized: "Here \(own) means “whoever”. It makes the verb majzūm."), .conditional, man)
        case ("COND", "من") where tense == .past:
            return plain("man-whoever-past", String(localized: "Here \(own) means “whoever”. It makes a present verb majzūm, but a past verb never changes."), .conditional, man)
        case (_, "ما") where job == "cond":
            return governs("ma-whatever", String(localized: "Here \(own) means “whatever”. It makes the verb majzūm."), .conditional, ma)
        case ("REL", "من") where tense == .past || ending.state == .marfu && tense == .present:
            return plain("man-who", String(localized: "Here \(own) means “who”, or “the one who”."), .pointing, man)
        case ("REL", "ما") where before == "rel" && (tense == .past || ending.state == .marfu && tense == .present):
            return plain("ma-what", String(localized: "Here \(own) means “what”, or “that which”."), .pointing, ma)
        case ("REL", "الذي"), ("REL", "التي"), ("REL", "الذين"):
            guard tense == .past || ending.state == .marfu && tense == .present else { return nil }
            return plain("alladhi", String(localized: "The word \(own) means “who” or “which”. The sentence after it says who or what is meant."), .pointing,
                         [Use(title: String(localized: "“Those who”"), caption: String(localized: "Before a verb"), example: EndingExample("1:7:2", before: 1)),
                          Use(title: String(localized: "“The one who”"), caption: String(localized: "Before a verb"), example: EndingExample("2:255:22", before: 1))])
        case ("COND", "لو") where tense.isVerb:
            return plain("law", String(localized: "The word \(own) means “if”, for something that is only supposed."), .conditional,
                         [Use(title: String(localized: "“If” it were so"), caption: String(localized: "It did not happen"), example: EndingExample("59:21:1", before: 1))])
        case ("T", "اذا") where tense.isVerb:
            return plain("idha", String(localized: "The word \(own) means “when”, for something still to come."), .conditional, when)
        case ("T", "اذ") where tense.isVerb:
            return plain("idh", String(localized: "The word \(own) means “when”, for something that has happened."), .harf, when)
        case ("T", "لما") where tense == .past:
            return plain("lamma-when", String(localized: "Before a past verb, \(own) means “when”."), .harf, lamma)
        case ("INTG", "هل") where tense.isVerb:
            return plain("hal", String(localized: "The word \(own) asks a question of “yes” or “no”."), .harf,
                         [Use(title: String(localized: "A question"), caption: String(localized: "“Has it come?”"), example: EndingExample("88:1:1", before: 1))])
        case ("INTG", "كيف") where tense.isVerb:
            return plain("kayfa", String(localized: "The word \(own) asks “how”."), .harf,
                         [Use(title: String(localized: "“How”"), caption: String(localized: "Before a past verb"), example: EndingExample("105:1:3", before: 1)),
                          Use(title: String(localized: "“How”"), caption: String(localized: "Before a present verb"), example: EndingExample("2:28:1", before: 1))])

        // To, so that, until
        case (_, _) where job == "an_la" && ["ان", "ا", "لا", "الا"].contains(letters):
            return governs("alla", String(localized: "Two words stand here as one: أَن, “to”, and لَا, “not”. The أَن makes the verb manṣūb."), .moods, an)
        case ("SUB", "ان") where job == "an":
            return governs("an", String(localized: "The word \(own) means “to” or “that”. It makes the present verb manṣūb."), .moods, an)
        case ("SUB", "ان") where tense == .past:
            return plain("an-past", String(localized: "The word \(own) means “that”. It makes a present verb manṣūb, but a past verb never changes."), .moods, an)
        case (_, "كي") where job == "kay":
            return governs("kay", String(localized: "The word \(own) means “so that”. It makes the present verb manṣūb."), .moods,
                           [Use(title: String(localized: "“So that”"), caption: String(localized: "Before a present verb"), example: EndingExample("20:40:13", before: 1))])
        case (_, "حتى") where job == "hatta":
            return governs("hatta-verb", String(localized: "Before a present verb, \(own) means “until” or “so that”. The verb after it is manṣūb."), .moods, hatta)
        case ("P", "حتى") where tense == .past:
            return plain("hatta-past", String(localized: "Before a past verb, \(own) means “until”."), .harf, hatta)
        case ("SUB", "ما") where hasKaaf && tense.isVerb:
            return plain("kama", String(localized: "With a كَ in front, \(own) means “just as”."), .harf, [])

        // إِنَّ and its sisters
        case ("ACC", _) where job == "inna_s":
            guard let meaning = sisters[letters]?(own) else { return nil }
            return governs("inna-" + letters, String(localized: "The word \(own) means “\(meaning)”. It makes the noun after it manṣūb."), .inna, inna)
        case ("ACC", "ان") where before == "innama" && own.unicodeScalars.first == "\u{0625}":
            return ("innama", false, String(localized: "The word before it means “only”. The مَا in it stops \(own) from changing what follows."), .inna, inna)

        // Prepositions and words of place
        case ("P", _) where job == "cutoff":
            return ("prep-cutoff", false, String(localized: "The word \(own) makes most nouns majrūr. Here the word after it is fixed on a ḍammah, because what completes it is left out."), .idaafah, cutOff)
        case ("P", _) where ending.state == .majrur && job == "gen":
            guard let meaning = prepositions[letters] else { return nil }
            return governs("prep-" + letters, String(localized: "The word \(own) means \(meaning()). Every preposition makes the noun after it majrūr."), .harf, hatta(letters))
        case ("LOC", _) where job == "poss_z", ("T", _) where job == "poss_z":
            guard let meaning = places[letters] else { return nil }
            // قِبَلَ ٱلۡمَشۡرِقِ: the letters of قَبۡلَ, another word.
            let means = own.hasPrefix("قِ") ? String(localized: "“toward”") : meaning()
            return governs("place-" + letters, String(localized: "The word \(own) means \(means). The noun after it completes it, and so is majrūr."), .idaafah, [])

        // Joining, turning, leaving out
        case ("CONJ", "ثم"), ("CONJ", "او"), ("CONJ", "ام"):
            let meaning = letters == "ثم" ? String(localized: "The word \(own) means “then”, some time later.")
                : letters == "او" ? String(localized: "The word \(own) means “or”.") : String(localized: "The word \(own) means “or”, in a question.")
            if job == "conj" || job == "joined" {
                return governs("join-" + letters, meaning + " " + String(localized: "It joins two words, so they share one state."), .andThenNot, join)
            }
            return tense.isVerb && (ending.state == .marfu || ending.state == .fixed) ? plain("then-" + letters, meaning, .andThenNot, join) : nil
        case ("RET", "بل") where tense.isVerb:
            return plain("bal", String(localized: "The word \(own) means “rather”. It turns from what was said before."), .andThenNot, [])
        case ("AMD", "لكن") where tense.isVerb && (ending.state == .marfu || ending.state == .fixed):
            return plain("lakin", String(localized: "The word \(own) means “but”."), .andThenNot, [])
        case ("EXP", "الا") where job == "exc", ("RES", "الا") where job == "exc":
            return governs("illa-except", String(localized: "The word \(own) means “except”. What it sets apart is manṣūb here."), .exception, illa)
        case ("RES", "الا") where tense == .noun:
            return governs("illa-only", String(localized: "After a “not” or a question, \(own) means “only”. The word after it takes the state it would have without them."), .exception, illa)
        default: return nil
        }
    }

    // MARK: What each can do

    private static var qad: [Use] {
        [Use(title: String(localized: "Before a past verb"), caption: String(localized: "“already”, “certainly”"), example: EndingExample("23:1:1", before: 1, after: 1)),
         Use(title: String(localized: "Before a present verb"), caption: String(localized: "“sometimes”, “surely”"), example: EndingExample("2:144:1", before: 1, after: 1))]
    }
    private static var not: [Use] {
        [Use(title: String(localized: "“Did not”"), caption: String(localized: "The verb is majzūm"), example: EndingExample("112:3:1", before: 1)),
         Use(title: String(localized: "“Will not”"), caption: String(localized: "The verb is manṣūb"), example: EndingExample("2:61:4", before: 1)),
         Use(title: String(localized: "“Not yet”"), caption: String(localized: "The verb is majzūm"), example: EndingExample("49:14:11", before: 1)),
         Use(title: String(localized: "“Does not”"), caption: String(localized: "The verb stays marfūʿ"), example: EndingExample("109:2:1", before: 1))]
    }
    private static var la: [Use] {
        [Use(title: String(localized: "“Does not”"), caption: String(localized: "The verb stays marfūʿ"), example: EndingExample("109:2:1", before: 1)),
         Use(title: String(localized: "“Do not!”"), caption: String(localized: "The verb is majzūm"), example: EndingExample("9:40:19", before: 1)),
         Use(title: String(localized: "“No … at all”"), caption: String(localized: "A noun with a fatḥah, no tanwīn"), example: EndingExample("2:2:3", before: 1))]
    }
    private static var ma: [Use] {
        [Use(title: String(localized: "“Not”"), caption: String(localized: "It denies"), example: EndingExample("93:3:1", before: 1)),
         Use(title: String(localized: "“What”, “that which”"), caption: String(localized: "It points to something"), example: EndingExample("109:2:3", before: 1)),
         Use(title: String(localized: "“Whatever”"), caption: String(localized: "The verb is majzūm"), example: EndingExample("2:110:5", before: 1)),
         Use(title: String(localized: "“What?”"), caption: String(localized: "It asks"), example: EndingExample("101:2:1", before: 1)),
         Use(title: String(localized: "“Only”, after إِنَّ"), caption: String(localized: "It stops إِنَّ"), example: EndingExample("49:10:1", before: 1))]
    }
    private static var inIf: [Use] {
        [Use(title: String(localized: "“If”"), caption: String(localized: "A present verb is majzūm"), example: EndingExample("4:133:1", before: 1)),
         Use(title: String(localized: "“If”"), caption: String(localized: "A past verb never changes"), example: EndingExample("2:23:1", before: 1)),
         Use(title: String(localized: "“Not”"), caption: String(localized: "Often with إِلَّا after it"), example: EndingExample("35:23:1", before: 1, after: 2))]
    }
    private static var man: [Use] {
        [Use(title: String(localized: "“Whoever”"), caption: String(localized: "The verb is majzūm"), example: EndingExample("99:7:1", before: 1)),
         Use(title: String(localized: "“The one who”"), caption: String(localized: "It changes nothing"), example: EndingExample("67:14:3", before: 1))]
    }
    private static var when: [Use] {
        [Use(title: String(localized: "“When” it comes"), caption: String(localized: "Still ahead"), example: EndingExample("110:1:1", before: 1)),
         Use(title: String(localized: "“When” he said"), caption: String(localized: "Already past"), example: EndingExample("12:4:1", before: 1, after: 1))]
    }
    private static var lamma: [Use] {
        [Use(title: String(localized: "“When”"), caption: String(localized: "Before a past verb"), example: EndingExample("28:14:1", before: 1)),
         Use(title: String(localized: "“Not yet”"), caption: String(localized: "Before a present verb, majzūm"), example: EndingExample("49:14:11", before: 1))]
    }
    private static var an: [Use] {
        [Use(title: String(localized: "“To”, “that”"), caption: String(localized: "A present verb is manṣūb"), example: EndingExample("4:27:3", before: 1)),
         Use(title: String(localized: "“Not to”, with لَا"), caption: String(localized: "The same أَن"), example: EndingExample("2:246:34", before: 1)),
         Use(title: String(localized: "“That”"), caption: String(localized: "A past verb never changes"), example: EndingExample("12:96:2", before: 1))]
    }
    private static var hatta: [Use] {
        [Use(title: String(localized: "“Until”, before a verb"), caption: String(localized: "The verb is manṣūb"), example: EndingExample("2:187:33", before: 1)),
         Use(title: String(localized: "“Until”, before a noun"), caption: String(localized: "The noun is majrūr"), example: EndingExample("97:5:3", before: 1, after: 1))]
    }
    private static func hatta(_ letters: String) -> [Use] { letters == "حتى" ? hatta : [] }
    private static var cutOff: [Use] {
        [Use(title: String(localized: "“After that”"), caption: String(localized: "What completes it is left out"), example: EndingExample("30:4:8", before: 1)),
         Use(title: String(localized: "“After” something"), caption: String(localized: "The next word completes it"), example: EndingExample("2:27:5", before: 1, after: 1)),
         Use(title: String(localized: "“After him”"), caption: String(localized: "A pronoun completes it"), example: EndingExample("2:87:6", before: 1))]
    }
    private static var inna: [Use] {
        [Use(title: String(localized: "“Indeed”"), caption: String(localized: "The noun is manṣūb"), example: EndingExample("2:173:22", before: 1, after: 1)),
         Use(title: String(localized: "“That”"), caption: String(localized: "The noun is manṣūb"), example: EndingExample("2:106:15", before: 1)),
         Use(title: String(localized: "“But”"), caption: String(localized: "The noun is manṣūb"), example: EndingExample("2:251:22", before: 1)),
         Use(title: String(localized: "“Perhaps”"), caption: String(localized: "The noun is manṣūb"), example: EndingExample("42:17:9", before: 1)),
         Use(title: String(localized: "“Only”"), caption: String(localized: "It changes nothing"), example: EndingExample("49:10:1", before: 1))]
    }
    private static var join: [Use] {
        [Use(title: String(localized: "“Then”"), caption: String(localized: "Some time later"), example: EndingExample("2:28:7", before: 1))]
    }
    private static var illa: [Use] {
        [Use(title: String(localized: "“Except”"), caption: String(localized: "What it sets apart is manṣūb"), example: EndingExample("2:34:7", before: 1)),
         Use(title: String(localized: "“Only”"), caption: String(localized: "After a “not” or a question"), example: EndingExample("3:144:3", before: 3))]
    }

    private static let sisters: [String: (String) -> String] = [
        "ان": { $0.unicodeScalars.first == "\u{0625}" ? String(localized: "indeed") : String(localized: "that") },
        "كان": { _ in String(localized: "as if") }, "لكن": { _ in String(localized: "but") },
        "لعل": { _ in String(localized: "perhaps") }, "ليت": { _ in String(localized: "if only") },
    ]
    private static let prepositions: [String: () -> String] = [
        "من": { String(localized: "“from” or “of”") }, "في": { String(localized: "“in”") }, "على": { String(localized: "“on” or “over”") },
        "الى": { String(localized: "“to”") }, "عن": { String(localized: "“from” or “about”") }, "حتى": { String(localized: "“until”") },
    ]
    private static let places: [String: () -> String] = [
        "عند": { String(localized: "“with” or “at”") }, "بعد": { String(localized: "“after”") }, "قبل": { String(localized: "“before”") },
        "بين": { String(localized: "“between”") }, "مع": { String(localized: "“with”") }, "فوق": { String(localized: "“above”") },
        "تحت": { String(localized: "“under”") }, "دون": { String(localized: "“besides” or “short of”") }, "خلف": { String(localized: "“behind”") },
        "حول": { String(localized: "“around”") }, "وراء": { String(localized: "“behind” or “beyond”") }, "يوم": { String(localized: "“the day of”") },
    ]
}

// MARK: - The ending says who

/// A past verb that ends in the one who did it, with the same verb for the others: بَلَغۡتُ, بَلَغۡتَ, بَلَغۡتِ. What comes
/// before such an ending is the same for all of them, so the others are built from the word itself. Left out where the
/// last letter runs into the ending (أَرَدتُّ) or is written without its sukūn.
struct WordDoer {
    struct Row: Identifiable {
        let id: String
        let word: String
        let meaning: String
    }

    let rows: [Row]
    /// The person of the word itself: "2MS".
    let own: String
    let isPassive: Bool

    private static let endings: [(id: String, letters: String)] = [
        ("1S", "تُ"), ("2MS", "تَ"), ("2FS", "تِ"), ("1P", "نَا"), ("2MP", "تُمۡ"), ("3FP", "نَ"),
    ]

    init?(ending: WordEnding, word: String, grammar: WordGrammar?) {
        guard ending.job.hasPrefix("past_"), ending.attached.isEmpty,
              let person = ending.job.components(separatedBy: "_").last, Self.endings.contains(where: { $0.id == person }) else { return nil }
        var letters = Array(word.unicodeScalars)
        // A وَ or فَ in front is another word.
        let prefix = (grammar?.segments ?? []).prefix { $0.kind == .prefix }.map(\.form).joined()
        if !prefix.isEmpty, word.hasPrefix(prefix) { letters.removeFirst(prefix.unicodeScalars.count) }
        if letters.count > 2, letters[1] == "\u{0651}" { letters.remove(at: 1) }
        // The ending is its last ت or ن with whatever stands after it.
        let first: Unicode.Scalar = person == "1P" || person == "3FP" ? "\u{0646}" : "\u{062A}"
        guard let cut = letters.lastIndex(of: first), cut > 2, letters[cut - 1] == "\u{06E1}",
              !["\u{062F}", "\u{0637}", "\u{062A}", "\u{0646}"].contains(letters[cut - 2]) else { return nil }
        let stem = String(String.UnicodeScalarView(letters[..<cut]))
        own = person
        isPassive = ending.job.hasPrefix("past_pass_")
        rows = Self.endings.map { Row(id: $0.id, word: stem + $0.letters, meaning: WordEnding.doers[$0.id]?.meaning ?? "") }
    }

    /// The three whose endings differ by one vowel, with the word's own among them.
    var short: [Row] {
        let three = ["1S", "2MS", "2FS"]
        return rows.filter { three.contains(own) ? three.contains($0.id) : [own, "1S", "2MS"].contains($0.id) }
    }

    var sentence: String {
        isPassive ? String(localized: "The end of the word is a pronoun: it says who it was done to. One vowel can change the person.")
            : String(localized: "The end of the word is a pronoun: it says who did it. One vowel can change the person.")
    }
}

// MARK: - Other reasons for the same ending

/// One reason a word can end in a mark, with a word of the Quran that does.
struct EndingCause: Identifiable {
    enum Mark: String, CaseIterable { case dammah, fathah, kasrah, sukun }

    let title: String
    let caption: String
    let example: EndingExample
    let jobs: Set<String>
    /// The codes of `WordEnding.sign` it covers; empty for every one.
    var signs: Set<String> = []

    var id: String { example.id + title }

    func covers(_ ending: WordEnding) -> Bool {
        jobs.contains(ending.job) && (signs.isEmpty || signs.contains(ending.sign))
    }

    /// The mark the eye sees where the word's own ending stands, and whether the word is a verb. Nil where a letter
    /// shows the ending, or nothing does.
    static func mark(of ending: WordEnding) -> (mark: Mark, isVerb: Bool)? {
        let tense = WordTense(ending)
        switch tense {
        case .past:
            guard ending.attached.isEmpty || ending.sign == "a" else { return nil }
            switch ending.job {
            case "past_he": return ending.sign == "a" ? (.fathah, true) : nil
            case "past_she": return ending.sign == "0" ? (.sukun, true) : nil
            case "past_1S", "past_pass_1S": return (.dammah, true)
            case "past_2MS", "past_pass_2MS", "past_3FP", "past_pass_3FP": return (.fathah, true)
            case "past_2FS": return (.kasrah, true)
            case "past_2MP", "past_pass_2MP": return (.sukun, true)
            default: return nil
            }
        case .command: return ending.job == "cmd_one" && ending.sign == "0" ? (.sukun, true) : nil
        case .present:
            if ending.job == "women" || ending.sign == "emph" { return (.fathah, true) }
            switch ending.sign {
            case "u": return (.dammah, true)
            case "a", "nun_w2", "nun_w3", "nun_y": return (.fathah, true)
            case "nun_a2", "nun_a3": return (.kasrah, true)
            case "0": return (.sukun, true)
            default: return nil
            }
        case .noun:
            switch ending.sign {
            case "u", "un", "un_m": return (.dammah, false)
            case "a", "an", "an_m", "dip": return (.fathah, false)
            case "i", "in", "in_m", "aat": return (.kasrah, false)
            default: return nil
            }
        case .other: return nil
        }
    }

    static func all(_ mark: Mark, isVerb: Bool) -> [EndingCause] {
        switch (mark, isVerb) {
        case (.fathah, true): return [
            EndingCause(title: String(localized: "“He”, in the past"), caption: String(localized: "No word before it changes it"), example: EndingExample("96:2:0", after: 1), jobs: ["past_he"]),
            EndingCause(title: String(localized: "“You”, in the past"), caption: String(localized: "The تَ is “you”, one man"), example: EndingExample("1:7:2"), jobs: ["past_2MS", "past_pass_2MS"]),
            EndingCause(title: String(localized: "After أَن or لَن"), caption: String(localized: "A present verb made manṣūb"), example: EndingExample("2:61:4", before: 1), jobs: manasib, signs: ["a"]),
            EndingCause(title: String(localized: "The نَ of “they” and “you”"), caption: String(localized: "It stays when nothing governs the verb"), example: EndingExample("2:3:1"), jobs: free, signs: ["nun_w2", "nun_w3", "nun_y"]),
            EndingCause(title: String(localized: "The نَ of the women"), caption: String(localized: "It never drops"), example: EndingExample("2:228:1"), jobs: ["women", "past_3FP", "past_pass_3FP"]),
            EndingCause(title: String(localized: "A nūn for force"), caption: String(localized: "“Surely”"), example: EndingExample("104:4:1"), jobs: ["emph"]),
        ]
        case (.dammah, true): return [
            EndingCause(title: String(localized: "A present verb"), caption: String(localized: "Nothing before it governs it"), example: EndingExample("1:5:1", before: 1), jobs: free, signs: ["u"]),
            EndingCause(title: String(localized: "“I”, in the past"), caption: String(localized: "The تُ is “I”"), example: EndingExample("2:40:5"), jobs: ["past_1S", "past_pass_1S"]),
        ]
        case (.kasrah, true): return [
            EndingCause(title: String(localized: "“You”, to a woman"), caption: String(localized: "The تِ is “you”, one woman"), example: EndingExample("19:27:7", before: 1), jobs: ["past_2FS"]),
            EndingCause(title: String(localized: "The نِ of two"), caption: String(localized: "“The two of them”"), example: EndingExample("55:50:2"), jobs: free, signs: ["nun_a2", "nun_a3"]),
            EndingCause(title: String(localized: "Before hamzat al-waṣl"), caption: String(localized: "A sukūn that borrowed a vowel"), example: EndingExample("98:1:1", before: 1, after: 1), jobs: []),
        ]
        case (.sukun, true): return [
            EndingCause(title: String(localized: "After لَمۡ"), caption: String(localized: "“Did not”"), example: EndingExample("112:3:1", before: 1), jobs: ["lam", "lamma"]),
            EndingCause(title: String(localized: "After a لَا that forbids"), caption: String(localized: "“Do not!”"), example: EndingExample("9:40:19", before: 1), jobs: ["forbid"]),
            EndingCause(title: String(localized: "After “if”"), caption: String(localized: "And in the answer to it"), example: EndingExample("4:133:1", before: 1), jobs: ["cond", "answer", "answer_cmd"]),
            EndingCause(title: String(localized: "After the لِ of “let him”"), caption: String(localized: "It asks for something"), example: EndingExample("65:7:0"), jobs: ["let"]),
            EndingCause(title: String(localized: "A command"), caption: String(localized: "To one man"), example: EndingExample("112:1:0", after: 1), jobs: ["cmd_one"]),
            EndingCause(title: String(localized: "“She”, in the past"), caption: String(localized: "A quiet تۡ"), example: EndingExample("27:44:17"), jobs: ["past_she"]),
            EndingCause(title: String(localized: "“All of you”, in the past"), caption: String(localized: "The تُمۡ is “all of you”"), example: EndingExample("2:23:1"), jobs: ["past_2MP", "past_pass_2MP"]),
        ]
        case (.dammah, false): return [
            EndingCause(title: String(localized: "The doer"), caption: String(localized: "The one who does the verb"), example: EndingExample("110:1:2", before: 1), jobs: ["subj"]),
            EndingCause(title: String(localized: "What the sentence is about"), caption: String(localized: "The first half of a noun sentence"), example: EndingExample("1:2:0", after: 1), jobs: ["mubtada", "mubtada_late", "half", "ma_s"]),
            EndingCause(title: String(localized: "What the sentence tells"), caption: String(localized: "The second half"), example: EndingExample("112:1:3", before: 1), jobs: ["khabar", "khabar_first"]),
            EndingCause(title: String(localized: "The one it is done to"), caption: String(localized: "The doer is not named"), example: EndingExample("4:28:6", before: 1), jobs: ["pass"]),
            EndingCause(title: String(localized: "After كَانَ"), caption: String(localized: "The first half stays as it was"), example: EndingExample("4:96:5", before: 1, after: 1), jobs: ["kana_s"]),
            EndingCause(title: String(localized: "The second half after إِنَّ"), caption: String(localized: "It changes only the first"), example: EndingExample("2:173:23", before: 2), jobs: ["inna_k"]),
            EndingCause(title: String(localized: "Called with “O”"), caption: String(localized: "A name by itself"), example: EndingExample("11:46:1"), jobs: ["voc_one"]),
            EndingCause(title: String(localized: "“Before that”, “after that”"), caption: String(localized: "What completes it is left out"), example: EndingExample("30:4:8", before: 1), jobs: ["cutoff"]),
            follower("56:77:2"),
        ]
        case (.fathah, false): return [
            EndingCause(title: String(localized: "The object"), caption: String(localized: "What the verb is done to"), example: EndingExample("96:2:1", before: 1), jobs: ["obj", "obj_hid"]),
            EndingCause(title: String(localized: "After إِنَّ"), caption: String(localized: "The first half of the sentence"), example: EndingExample("2:173:22", before: 1), jobs: ["inna_s"]),
            EndingCause(title: String(localized: "After كَانَ"), caption: String(localized: "The second half of the sentence"), example: EndingExample("4:96:6", before: 2), jobs: ["kana_k", "ma_k"]),
            EndingCause(title: String(localized: "When or where"), caption: String(localized: "A word of time or place"), example: EndingExample("5:3:39", after: 1), jobs: ["zarf"]),
            EndingCause(title: String(localized: "How"), caption: String(localized: "The state it is in"), example: EndingExample("4:28:7", before: 2), jobs: ["hal"]),
            EndingCause(title: String(localized: "To strengthen the verb"), caption: String(localized: "The verb’s own noun"), example: EndingExample("4:164:13", before: 3), jobs: ["mutlaq"]),
            EndingCause(title: String(localized: "After a لَا that denies all"), caption: String(localized: "No tanwīn"), example: EndingExample("2:2:3", before: 1), jobs: ["la_kind"]),
            EndingCause(title: String(localized: "Called with “O”"), caption: String(localized: "And another word completes it"), example: EndingExample("3:64:1", after: 1), jobs: ["voc_poss"], signs: ["a", "an"]),
            EndingCause(title: String(localized: "In place of a kasrah"), caption: String(localized: "A noun that takes no tanwīn"), example: EndingExample("4:163:13", before: 1), jobs: ["gen", "poss", "poss_z"], signs: ["dip"]),
        ]
        case (.kasrah, false): return [
            EndingCause(title: String(localized: "After a preposition"), caption: String(localized: "Such as فِي, مِن or بِ"), example: EndingExample("2:11:6", before: 1), jobs: ["gen"]),
            EndingCause(title: String(localized: "The owner, “of”"), caption: String(localized: "It completes the noun before it"), example: EndingExample("1:4:2", before: 1), jobs: ["poss", "poss_z"]),
            EndingCause(title: String(localized: "An oath, “by”"), caption: String(localized: "After a وَ that swears"), example: EndingExample("103:1:0"), jobs: ["oath"]),
            EndingCause(title: String(localized: "In place of a fatḥah"), caption: String(localized: "A plural in -āt"), example: EndingExample("29:44:2", before: 2), jobs: ["obj", "inna_s", "hal", "kana_k"], signs: ["aat"]),
            follower("1:1:2"),
        ]
        case (.sukun, false): return []
        }
    }

    private static func follower(_ place: String) -> EndingCause {
        EndingCause(title: String(localized: "It follows another word"), caption: String(localized: "And takes the state of that word"),
                    example: EndingExample(place, before: 1), jobs: ["adj", "conj", "app", "stress", "named", "adj_place"])
    }

    /// Jobs of a present verb left as it is, and of one made manṣūb.
    private static let free: Set<String> = ["free", "qad", "ask", "sa", "sawfa", "ma", "in_neg", "la"]
    private static let manasib: Set<String> = ["an", "an_la", "lan", "kay", "li", "hatta", "fa", "joined"]
}

// MARK: - The same word, other endings

/// The same word elsewhere in the Quran, once for each way it ends: a noun in its states, with tanwīn and before a
/// pronoun, and a present verb in its three.
enum WordOtherEndings {
    struct Row: Identifiable {
        let title: String
        let reason: String
        let example: EndingExample
        let isOwn: Bool
        var id: String { example.id }
    }

    /// What tells one ending from another, and the order they are listed in.
    private struct Kind: Hashable {
        let order: Int
        let title: String
    }

    static func rows(for location: WordLocation, ending: WordEnding) -> [Row] {
        let tense = WordTense(ending)
        guard tense == .noun || tense == .present, let lemma = MorphologyStore.shared.lemma(surah: location.surah, ayah: location.ayah, token: location.token)?.id,
              let own = form(at: location, ending: ending), let ownKind = kind(ending) else { return [] }
        var found: [Kind: Row] = [ownKind: row(location, ending, ownKind, isOwn: true)]
        for place in MorphologyStore.shared.occurrences(ofLemma: lemma) where place != location {
            guard let other = WordEndingStore.shared.ending(at: place), WordTense(other) == tense, let kind = kind(other), found[kind] == nil,
                  !other.hasTwoReadings, form(at: place, ending: other) == own else { continue }
            found[kind] = row(place, other, kind, isOwn: false)
        }
        return found.count < 2 ? [] : found.sorted { $0.key.order < $1.key.order }.map(\.value)
    }

    private static func row(_ place: WordLocation, _ ending: WordEnding, _ kind: Kind, isOwn: Bool) -> Row {
        let tokens = EndingExample.tokens(surah: place.surah, ayah: place.ayah)
        let small = SmallWord(before: place, ending: ending, tokens: tokens)
        let before = small.flatMap { $0.changes || $0.id == "prep-cutoff" ? SmallWord.place(before: place.token, in: tokens) : nil }
        return Row(title: kind.title, reason: EndingCause.reason(of: ending), example: EndingExample(location: place, before: before.map { place.token - $0 } ?? 0), isOwn: isOwn)
    }

    /// The word without what stands around it or changes with its ending, so that only the same word is compared.
    private static func form(at place: WordLocation, ending: WordEnding) -> String? {
        let tokens = EndingExample.tokens(surah: place.surah, ayah: place.ayah)
        guard tokens.indices.contains(place.token),
              let stem = WordGrammarStore.shared.grammar(surah: place.surah, ayah: place.ayah, token: place.token, tokenText: tokens[place.token])?.stem else { return nil }
        // A hamzah changes its seat and a ة opens before a pronoun: جَزَآءٗ and جَزَآؤُهُمۡ, رَحۡمَةٞ and رَحۡمَتُهُۥ.
        // The small alif counts, so that كِتَٰب is not كُتُب.
        var letters = String(SmallWord.bare(stem.form.replacingOccurrences(of: "\u{0670}", with: "\u{0627}")).map { "ءؤئ".contains($0) ? "ا" : $0 == "ة" ? "ت" : $0 })
        func drop(_ endings: [String]) { if let end = endings.first(where: letters.hasSuffix) { letters.removeLast(end.count) } }
        switch ending.sign {
        case "an": if letters.count > 2 { drop(["ا"]) }
        case "smp": drop(["ون", "ين"])
        case "smp_cut": drop(["و", "ي"])
        case "dual": drop(["ان", "ين"])
        case "dual_cut": drop(["ا", "ي"])
        case "five": drop(["و", "ا", "ي"])
        default: break
        }
        // يَعۡلَمُونَ goes with يَعۡلَمُواْ and not with يَعۡلَمُ.
        let doer = ending.sign.hasPrefix("nun_") || ending.sign.hasPrefix("cut_") ? String(ending.sign.suffix(2)) : ""
        return letters + "|" + (["smp", "smp_cut"].contains(ending.sign) ? "smp" : ["dual", "dual_cut"].contains(ending.sign) ? "dual" : doer)
    }

    private static func kind(_ ending: WordEnding) -> Kind? {
        switch ending.sign {
        case "smp", "smp_cut": return ending.state == .marfu ? Kind(order: 0, title: String(localized: "A wāw")) : Kind(order: 1, title: String(localized: "A yāʾ"))
        case "dual", "dual_cut": return ending.state == .marfu ? Kind(order: 0, title: String(localized: "An alif")) : Kind(order: 1, title: String(localized: "A yāʾ"))
        case "five":
            return ending.state == .marfu ? Kind(order: 0, title: String(localized: "A wāw"))
                : ending.state == .mansub ? Kind(order: 1, title: String(localized: "An alif")) : Kind(order: 2, title: String(localized: "A yāʾ"))
        case let sign where sign.hasPrefix("nun_"): return Kind(order: 0, title: String(localized: "The nūn stays"))
        case let sign where sign.hasPrefix("cut_"):
            return ending.state == .mansub ? Kind(order: 1, title: String(localized: "The nūn drops, manṣūb")) : Kind(order: 2, title: String(localized: "The nūn drops, majzūm"))
        default: break
        }
        guard let mark = EndingCause.mark(of: ending)?.mark, ending.job != "women", ending.sign != "emph" else { return nil }
        let hasPronoun = !ending.attached.isEmpty && !ending.isVerb, hasTanween = ["un", "an", "in"].contains(ending.sign)
        let place = (hasPronoun ? 20 : hasTanween ? 10 : 0)
        switch mark {
        case .dammah: return Kind(order: place, title: hasPronoun ? String(localized: "A ḍammah before a pronoun") : hasTanween ? String(localized: "A ḍammah with tanwīn") : String(localized: "A ḍammah"))
        case .fathah: return Kind(order: place + 1, title: hasPronoun ? String(localized: "A fatḥah before a pronoun") : hasTanween ? String(localized: "A fatḥah with tanwīn") : String(localized: "A fatḥah"))
        case .kasrah: return Kind(order: place + 2, title: hasPronoun ? String(localized: "A kasrah before a pronoun") : hasTanween ? String(localized: "A kasrah with tanwīn") : String(localized: "A kasrah"))
        case .sukun: return Kind(order: place + 3, title: String(localized: "A sukūn"))
        }
    }
}

extension EndingCause {
    /// Why it ends so, in a few words: the title of the reason that covers it, else the name of its state.
    static func reason(of ending: WordEnding) -> String {
        let mark = mark(of: ending)?.mark ?? [.marfu: .dammah, .mansub: .fathah, .majrur: .kasrah, .majzum: .sukun][ending.state] ?? .dammah
        let causes = all(mark, isVerb: ending.isVerb)
        return (causes.first { $0.covers(ending) } ?? causes.first { $0.jobs.contains(ending.job) })?.title ?? ending.stateName
    }
}

// MARK: - More like it

/// Ayahs whose word stands as this one does: after the same small word, or for the same reason with the same ending.
enum EndingMoreLikeIt {
    static let shown = 4

    /// Jobs that lean on the word before: shown with it.
    private static let besides: Set<String> = ["adj", "app", "conj", "stress", "named", "poss", "poss_z", "subj", "pass", "obj", "khabar", "inna_k", "kana_s", "kana_k", "hal"]

    private static let lock = NSLock()
    private static var kept: [String: [WordLocation]] = [:]

    /// A few of them, never the word itself, and different words while there are any. Reads the whole Quran: off the main thread.
    static func examples(for location: WordLocation, ending: WordEnding, small: SmallWord?) -> [EndingExample] {
        let tense = WordTense(ending)
        let key = small.map { "\($0.id)|\(tense)" } ?? "\(ending.state.rawValue)|\(ending.job)|\(ending.sign)"
        lock.lock()
        var places = kept[key]
        lock.unlock()
        if places == nil {
            let read = small.map { after($0, tense: tense) } ?? same(ending)
            lock.lock(); kept[key] = read; lock.unlock()
            places = read
        }
        // Mixed by place, so each word of a rule shows others, and the same ones every time it is opened.
        let seed = location.surah &* 7_919 &+ location.ayah &* 104_729 &+ location.token &* 31
        func rank(_ place: WordLocation) -> Int { ((place.surah &* 6_151 &+ place.ayah &* 769 &+ place.token &* 97) ^ seed) % 99_991 }
        func example(_ place: WordLocation, _ tokens: [String]) -> EndingExample {
            EndingExample(location: place, before: small == nil && !besides.contains(ending.job) ? 0
                : SmallWord.place(before: place.token, in: tokens).map { place.token - $0 } ?? 0)
        }
        var seen: Set<String> = [SmallWord.bare(EndingExample(location: location, before: 0).phrase?.word ?? "")]
        var result: [EndingExample] = [], again: [EndingExample] = []
        for place in (places ?? []).sorted(by: { rank($0) < rank($1) }) where place != location {
            let tokens = EndingExample.tokens(surah: place.surah, ayah: place.ayah)
            guard tokens.indices.contains(place.token) else { continue }
            if seen.insert(SmallWord.bare(tokens[place.token])).inserted {
                result.append(example(place, tokens))
                if result.count == shown { return result }
            } else if again.count < shown {
                again.append(example(place, tokens))
            }
        }
        // A rule of a word or two, like بَعۡدُ and قَبۡلُ: the same words in other ayahs.
        return result + again.prefix(shown - result.count)
    }

    private static func same(_ ending: WordEnding) -> [WordLocation] {
        WordEndingStore.shared.words { $0.state == ending.state && $0.job == ending.job && $0.sign == ending.sign }
    }

    private static func after(_ small: SmallWord, tense: WordTense) -> [WordLocation] {
        let letters = SmallWord.bare(small.text)
        var tokens: [String] = [], ayah = (0, 0)
        return WordEndingStore.shared.words { WordTense($0) == tense }.filter { place in
            if ayah != (place.surah, place.ayah) {
                ayah = (place.surah, place.ayah)
                tokens = EndingExample.tokens(surah: place.surah, ayah: place.ayah)
            }
            guard tokens.indices.contains(place.token), let before = SmallWord.place(before: place.token, in: tokens),
                  SmallWord.bare(tokens[before]).hasSuffix(letters), let ending = WordEndingStore.shared.ending(at: place) else { return false }
            return SmallWord(before: place, ending: ending, tokens: tokens)?.id == small.id
        }
    }
}

extension WordEndingStore {
    /// Every word whose rule passes, in the Quran's order.
    func words(where passes: (WordEnding) -> Bool) -> [WordLocation] {
        var found: [WordLocation] = []
        everyRow({ rules in rules.map { WordEnding(rule: $0, quotes: []).map(passes) ?? false } }, visit: { wanted, surah, ayah, rows in
            for (token, row) in rows.enumerated() {
                if let rule = row.first, wanted.indices.contains(rule), wanted[rule] {
                    found.append(WordLocation(surah: surah, ayah: ayah, token: token))
                }
            }
        })
        return found
    }
}

// MARK: - The cards

/// The small word before it and the person in its ending: with the word's own cards, at the top of the page.
struct WordNeighborCards: View {
    @Environment(\.appearance) private var appearance

    let location: WordLocation
    let ending: WordEnding
    let grammar: WordGrammar?
    let fontName: String
    let onOpenWord: (WordLocation) -> Void

    var body: some View {
        let tokens = EndingExample.tokens(surah: location.surah, ayah: location.ayah)
        // The word that makes the ending comes before the person in it; one that changes nothing comes after.
        let small = SmallWord(before: location, ending: ending, tokens: tokens)
        if let small, small.changes { before(small, tokens) }
        who(tokens)
        if let small, !small.changes { before(small, tokens) }
    }

    private func before(_ small: SmallWord, _ tokens: [String]) -> some View {
        EndingCard(id: "before", title: String(localized: "THE WORD BEFORE IT"),
                   heading: small.heading,
                   door: .lesson(small.lesson)) { _ in
            VStack(alignment: .leading, spacing: 10) {
                pair(tokens)
                QuotedArabicText(small.sentence, .subheadline)
                    .foregroundStyle(.primary)
            }
        } more: { close in
            QuotedArabicText(small.more, .subheadline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 0) {
                ForEach(small.uses) { use in
                    EndingExampleRow(title: use.title, caption: use.caption, example: use.example, fontName: fontName) { open(use.example, close) }
                }
            }
        }
    }

    @ViewBuilder
    private func who(_ tokens: [String]) -> some View {
        if tokens.indices.contains(location.token), let doer = WordDoer(ending: ending, word: tokens[location.token], grammar: grammar) {
            EndingCard(id: "who", title: String(localized: "THE ENDING SAYS WHO"), heading: String(localized: "One Verb, Six People"),
                       door: .lesson(.verb)) { _ in
                VStack(alignment: .leading, spacing: 8) {
                    QuotedArabicText(doer.sentence, .subheadline)
                        .foregroundStyle(.primary)
                    VStack(spacing: 0) { people(doer.short, doer) }
                }
            } more: { _ in
                QuotedArabicText(String(localized: "Learn these endings once, and you know them on every past verb."), .subheadline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 0) { people(doer.rows, doer) }
            }
        }
    }

    private func people(_ rows: [WordDoer.Row], _ doer: WordDoer) -> some View {
        ForEach(rows) { row in
            EndingRow(title: row.meaning, arabic: row.word, fontName: fontName, isOn: row.id == doer.own)
        }
    }

    /// The small word in the accent, and the word after it.
    private func pair(_ tokens: [String]) -> some View {
        let place = SmallWord.place(before: location.token, in: tokens) ?? 0
        return (Text(verbatim: tokens[place] + " ").foregroundColor(appearance.accent) + Text(verbatim: tokens[location.token]))
            .font(.custom(fontName, size: 28))
            .arabicFontDesign(custom: true)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .studySpecimen()
            .environment(\.layoutDirection, .rightToLeft)
            .accessibilityHidden(true)
    }

    private func open(_ example: EndingExample, _ close: () -> Void) {
        close()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { onOpenWord(example.location) }
    }
}

/// What else ends a word this way, and other words like it: under the word's own facts.
struct WordEndingExploreCards: View {
    let location: WordLocation
    let ending: WordEnding
    let fontName: String
    let onOpenWord: (WordLocation) -> Void

    @State private var examples: [EndingExample] = []
    @State private var endings: [WordOtherEndings.Row] = []

    /// Whether anything stands under the group's title.
    private var hasCards: Bool {
        guard endings.count < 2, examples.isEmpty else { return true }
        guard let found = EndingCause.mark(of: ending) else { return false }
        return EndingCause.all(found.mark, isVerb: found.isVerb).contains { !$0.covers(ending) }
    }

    var body: some View {
        if hasCards { StudyGroupTitle(String(localized: "Keep Exploring")) }

        if endings.count > 1 {
            EndingCard(id: "same", title: String(localized: "THE SAME WORD, OTHER ENDINGS"), heading: String(localized: "One Word, \(endings.count) Endings"),
                       door: .lesson(ending.isVerb ? .moods : .endings)) { _ in
                VStack(spacing: 0) { same(face) }
            } more: { close in
                QuotedArabicText(String(localized: "The word stays the same. Its place in the sentence changes how it ends."), .subheadline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 0) { same(endings, close) }
            }
        }

        if let found = EndingCause.mark(of: ending) {
            let all = EndingCause.all(found.mark, isVerb: found.isVerb)
            let others = all.filter { !$0.covers(ending) }
            if !others.isEmpty {
                EndingCard(id: "others", title: title(found.mark), heading: heading(found.mark, isVerb: found.isVerb),
                           door: .lesson(found.isVerb ? .moods : .endings)) { _ in
                    VStack(spacing: 0) {
                        ForEach(others.prefix(3)) { cause in
                            EndingExampleRow(title: cause.title, caption: cause.caption, example: cause.example, fontName: fontName)
                        }
                    }
                } more: { close in
                    VStack(spacing: 0) {
                        ForEach(all) { cause in
                            EndingExampleRow(title: cause.title, caption: cause.caption, example: cause.example, fontName: fontName, isOn: cause.covers(ending)) {
                                close()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { onOpenWord(cause.example.location) }
                            }
                        }
                    }
                }
            }
        }

        Group {
            if !examples.isEmpty {
                StudyCard(title: String(localized: "MORE LIKE IT")) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Tap one to open it.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        VStack(spacing: 0) {
                            ForEach(examples) { example in
                                EndingExampleRow(title: WordRootPage.gloss(at: example.location), caption: example.location.ayahKey,
                                                 example: example, fontName: fontName) { onOpenWord(example.location) }
                            }
                        }
                    }
                }
            } else {
                Color.clear.frame(height: 0)
            }
        }
        .task(id: location) {
            let (location, ending) = (location, ending)
            let found = await Task.detached(priority: .userInitiated) { () -> ([EndingExample], [WordOtherEndings.Row]) in
                let tokens = EndingExample.tokens(surah: location.surah, ayah: location.ayah)
                return (EndingMoreLikeIt.examples(for: location, ending: ending, small: SmallWord(before: location, ending: ending, tokens: tokens)),
                        WordOtherEndings.rows(for: location, ending: ending))
            }.value
            if !Task.isCancelled { (examples, endings) = found }
        }
    }

    /// Five at most on the card, the word's own always one of them.
    private var face: [WordOtherEndings.Row] {
        let first = endings.prefix(5)
        guard !first.contains(where: \.isOwn), let own = endings.first(where: \.isOwn) else { return Array(first) }
        return first.dropLast() + [own]
    }

    private func same(_ rows: [WordOtherEndings.Row], _ close: (() -> Void)? = nil) -> some View {
        ForEach(rows) { row in
            EndingExampleRow(title: row.title, caption: "\(row.reason) · \(row.example.location.ayahKey)", example: row.example, fontName: fontName, isOn: row.isOwn,
                             onOpen: close.map { close in {
                                 close()
                                 DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { onOpenWord(row.example.location) }
                             } })
        }
    }

    private func title(_ mark: EndingCause.Mark) -> String {
        switch mark {
        case .dammah: return String(localized: "OTHER REASONS FOR A ḌAMMAH")
        case .fathah: return String(localized: "OTHER REASONS FOR A FATḤAH")
        case .kasrah: return String(localized: "OTHER REASONS FOR A KASRAH")
        case .sukun: return String(localized: "OTHER REASONS FOR A SUKŪN")
        }
    }

    private func heading(_ mark: EndingCause.Mark, isVerb: Bool) -> String {
        switch (mark, isVerb) {
        case (.dammah, true): return String(localized: "A Verb That Ends in a Ḍammah")
        case (.fathah, true): return String(localized: "A Verb That Ends in a Fatḥah")
        case (.kasrah, true): return String(localized: "A Verb That Ends in a Kasrah")
        case (.sukun, _): return String(localized: "A Verb That Ends in a Sukūn")
        case (.dammah, false): return String(localized: "A Noun That Ends in a Ḍammah")
        case (.fathah, false): return String(localized: "A Noun That Ends in a Fatḥah")
        case (.kasrah, false): return String(localized: "A Noun That Ends in a Kasrah")
        }
    }
}

/// A reason or a place, with its words from the Quran, the one it is about in the accent. A tap opens that word.
struct EndingExampleRow: View {
    @Environment(\.appearance) private var appearance

    let title: String
    let caption: String
    let example: EndingExample
    let fontName: String
    var isOn = false
    var onOpen: (() -> Void)?

    var body: some View {
        if let onOpen {
            Button {
                Settings.shared.hapticFeedback()
                onOpen()
            } label: { row.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityHint(Text("Opens the word in the Quran"))
        } else {
            row
        }
    }

    private var row: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                QuotedArabicText(title, .subheadline, weight: .semibold)
                    .foregroundStyle(isOn ? appearance.accent : .primary)
                QuotedArabicText(caption, .caption)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 6)
            if let phrase = example.phrase {
                (Text(verbatim: phrase.before.isEmpty ? "" : phrase.before + " ").foregroundColor(.secondary)
                    + Text(verbatim: phrase.word).foregroundColor(appearance.accent)
                    + Text(verbatim: phrase.after.isEmpty ? "" : " " + phrase.after).foregroundColor(.secondary))
                    .font(.custom(fontName, size: 20))
                    .arabicFontDesign(custom: true)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .layoutPriority(1)
                    .environment(\.layoutDirection, .rightToLeft)
            }
        }
        .padding(.vertical, 7)
        .endingRowGround(isOn, appearance.accent)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
#endif
