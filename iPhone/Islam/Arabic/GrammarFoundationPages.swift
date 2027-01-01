import SwiftUI

// The twenty-seven pages of Grammar Foundations as data, and the one page view that draws them (phone and watch).
// A page is meant to be read alone before a lesson and glanced at during one, so every page is the same
// seven parts in the same order: the idea in one sentence, one picture, the idea in two or three short
// paragraphs, a few ayahs, the mistake to watch for, what to remember, and the lessons that teach it in
// full. The ayahs are never typed here: `ayahs` names a lesson's example by its reference, and the page
// draws that example, its colors, its translation and its Why included (GrammarFoundationTests holds every
// pick to an example that exists).

/// One page's content.
struct GrammarFoundationPage {
    let topic: GrammarFoundation
    /// The whole idea in one sentence: the card at the top, and the first slide.
    let short: String
    let picture: GrammarFigure
    /// How to read the picture, in a line.
    let pictureNote: String
    /// Two to four short paragraphs, with `{role|words}` marks as the lessons write them.
    let idea: [String]
    /// The ayahs, each an example of a course lesson, named by its reference there.
    let ayahs: [(lesson: ArabicGrammarTopic, reference: String)]
    /// The mistake learners make here, and what to do instead.
    let watchFor: (wrong: String, right: String)
    let remember: [String]
    /// The lessons that teach the idea in full.
    let lessons: [ArabicGrammarTopic]

    /// The ayahs as their lessons carry them.
    var examples: [GrammarExample] {
        ayahs.compactMap { pick in pick.lesson.lesson?.example(at: pick.reference) }
    }

    /// The key the page puts on a part's row, and its search passage lands on.
    static func anchor(_ topic: GrammarFoundation, _ part: String) -> String { "grammar-foundation:\(topic.rawValue):\(part)" }

    /// The page's passages in order, each with the heading the page shows and the anchor of its row.
    func passages(_ examples: [GrammarExample]) -> [(heading: String, anchor: String, text: String)] {
        func at(_ part: String) -> String { Self.anchor(topic, part) }
        let quran = examples.map { example in
            [example.arabic, GrammarMarkup.plain(example.translation), example.reading, example.why.map(GrammarMarkup.plain) ?? ""]
                .filter { !$0.isEmpty }.joined(separator: "\n")
        }
        return [
            ("", at("hero"), [topic.title, topic.arabic, topic.reading, short].joined(separator: "\n")),
            (String(localized: "In One Picture"), at("picture"), pictureNote),
            (String(localized: "The Idea", comment: "Grammar lesson section"), at("idea"), idea.map(GrammarMarkup.plain).joined(separator: "\n")),
            (String(localized: "In the Quran"), at("quran"), quran.joined(separator: "\n")),
            (String(localized: "Watch For"), at("watch"), "\(watchFor.wrong)\n\(watchFor.right)"),
            (String(localized: "Remember", comment: "Grammar lesson section"), at("remember"), remember.map(GrammarMarkup.plain).joined(separator: "\n")),
        ]
    }
}

extension GrammarLesson {
    /// The first example of the lesson that quotes `reference`.
    func example(at reference: String) -> GrammarExample? {
        for step in steps {
            for case .example(let example) in step.items where example.reference == reference { return example }
        }
        return nil
    }
}

// MARK: - The pages

extension GrammarFoundation {
    /// The page with its ayahs looked up, built once: the lookup walks whole lessons.
    @MainActor var content: (page: GrammarFoundationPage, examples: [GrammarExample]) {
        if let kept = Self.kept[self] { return kept }
        let page = self.page
        let made = (page: page, examples: page.examples)
        Self.kept[self] = made
        return made
    }

    @MainActor private static var kept: [GrammarFoundation: (page: GrammarFoundationPage, examples: [GrammarExample])] = [:]

    var page: GrammarFoundationPage {
        switch self {
        case .overview:
            return GrammarFoundationPage(
                topic: self,
                short: String(localized: "Grammar tells you who does what in a sentence, and Arabic shows it in the last mark of each word."),
                picture: .pair(
                    GrammarPairSide(label: String(localized: "Zayd is the one who helps"), example: .made(
                        arabic: "نَصَرَ زَيۡدٌ خَالِدًا",
                        parts: [.job("نَصَرَ", .verb), .job("زَيۡدٌ", .doer, ending: "دٌ"), .job("خَالِدًا", .object, ending: "دًا")],
                        translation: String(localized: "{doer|Zayd} {verb|helped} {object|Khalid}."), reading: "naṣara zaydun khālidan")),
                    GrammarPairSide(label: String(localized: "Khalid is the one who helps"), example: .made(
                        arabic: "نَصَرَ زَيۡدًا خَالِدٌ",
                        parts: [.job("نَصَرَ", .verb), .job("زَيۡدًا", .object, ending: "دًا"), .job("خَالِدٌ", .doer, ending: "دٌ")],
                        translation: String(localized: "{doer|Khalid} {verb|helped} {object|Zayd}."), reading: "naṣara zaydan khālidun"))),
                pictureNote: String(localized: "The same three words in the same order. Only two last marks trade places, and the meaning turns around."),
                idea: [
                    String(localized: "English shows who does what by the order of the words. Arabic shows it on the word itself, in its last mark, so the order is free to move."),
                    String(localized: "Grammar has two halves. Sentence grammar (نَحۡو, naHw) is the job each word does and the mark that shows it. Word building (صَرۡف, Sarf) is how a word is shaped from its root."),
                    String(localized: "This is why it matters for the Quran: one wrong mark at the end of a word can turn the meaning of an ayah around."),
                ],
                ayahs: [(.overview, "35:28"), (.overview, "2:124"), (.overview, "12:2")],
                watchFor: (wrong: String(localized: "Taking the first name after the verb as the one who acts"),
                           right: String(localized: "Look at its last mark: u is the one who acts, a is the one acted on")),
                remember: [
                    String(localized: "The last mark of a word shows its job."),
                    String(localized: "NaHw is the sentence. Sarf is the word."),
                    String(localized: "Ask three things of a word: which kind it is, what root it grew from, and what its last mark says."),
                ],
                lessons: [.overview, .endings])

        case .wordKinds:
            return GrammarFoundationPage(
                topic: self,
                short: String(localized: "Every Arabic word is one of three kinds: a noun, a verb or a harf."),
                picture: .wordKinds(current: .wordKinds),
                pictureNote: String(localized: "From the right: the noun, the verb and the harf. There is no fourth kind."),
                idea: [
                    String(localized: "A noun (ٱسۡم, ism) names a person, a thing, a place or an idea. A verb (فِعۡل, fi\u{2018}l) is an action in a time. A harf (حَرۡف) is a small link like in, from or and, and it means something only beside another word."),
                    String(localized: "A noun gives itself away by al (ٱلۡ) in front, by tanween at the end, or by a harf like fee (in) before it. A verb gives itself away by qad, sa- or sawfa in front, or by the quiet taa (تۡ) at its end. Any one sign is enough."),
                    String(localized: "A harf takes none of these signs, and that is how you know it."),
                ],
                ayahs: [(.wordKinds, "4:26"), (.wordKinds, "23:1"), (.wordKinds, "114:6")],
                watchFor: (wrong: String(localized: "Counting adjectives and pronouns as kinds of their own"),
                           right: String(localized: "Both are nouns: kareem (generous) takes tanween, and huwa (he) stands where a name would")),
                remember: [
                    String(localized: "Noun, verb, harf: every word in the Quran is one of the three."),
                    String(localized: "One sign is enough to know a noun or a verb."),
                    String(localized: "A harf is known by having no sign at all."),
                ],
                lessons: [.wordKinds, .harf])

        case .roots:
            return GrammarFoundationPage(
                topic: self,
                short: String(localized: "Most words grow from three root letters, and the pattern around them says what kind of word it is."),
                picture: .rootFamily,
                pictureNote: String(localized: "The three letters that stay are the root. Everything around them is the pattern."),
                idea: [
                    String(localized: "A root (جَذۡر, jidhr) is usually three letters with one core meaning. ك ت ب is writing, and the words that grow from it are about writing."),
                    String(localized: "A pattern (وَزۡن, wazn) is the vowels and added letters laid over the root. On the pattern faa\u{2018}il it is the one who does it: kaatib, a writer. On the pattern maf\u{2018}ool it is the thing it is done to: maktoob, written."),
                    String(localized: "So a new word is rarely all new. Find its root and you have half its meaning."),
                ],
                ayahs: [(.roots, "96:4"), (.roots, "2:30"), (.roots, "1:4"), (.roots, "7:157")],
                watchFor: (wrong: String(localized: "Looking up istighfaar (asking forgiveness) under its first letter, alif"),
                           right: String(localized: "Take off the added letters and look up the root: غ ف ر")),
                remember: [
                    String(localized: "The root is the meaning. The pattern is the kind of word."),
                    String(localized: "Faa\u{2018}il does it, and maf\u{2018}ool has it done to it."),
                    String(localized: "Arabic dictionaries are ordered by root."),
                ],
                lessons: [.roots, .derived])

        case .cases:
            return GrammarFoundationPage(
                topic: self,
                short: String(localized: "A noun\u{2019}s last vowel moves with its job in the sentence: u, a or i."),
                picture: .endingTrio(fixed: false),
                pictureNote: String(localized: "The same word three times. The word does not change, only its last mark."),
                idea: [
                    String(localized: "The u-case (مَرۡفُوع, marfoo\u{2018}) is for the noun a sentence rests on: the {subject|one it is about}, or the {doer|one who acts}."),
                    String(localized: "The a-case (مَنۡصُوب, manSoob) is mostly for the {object|one the action falls on}, and for the noun after inna (indeed)."),
                    String(localized: "The i-case (مَجۡرُور, majroor) comes {majroor|after a harf} like fee (in), and on the {muDaafIlayhi|second noun} of X of Y: the Book of Allah."),
                    String(localized: "On a noun with no ٱلۡ the mark is usually doubled into tanween: -un, -an, -in."),
                ],
                ayahs: [(.endings, "33:4"), (.endings, "2:153"), (.endings, "3:122"), (.endings, "2:20")],
                watchFor: (wrong: String(localized: "Losing the case because you stop on the word and its last vowel goes quiet"),
                           right: String(localized: "Stopping hides the mark; it does not change the case. Say the word in full when you study it")),
                remember: [
                    String(localized: "u: the one it is about, or the one who acts."),
                    String(localized: "a: the one acted on."),
                    String(localized: "i: after a harf, and the second noun of X of Y."),
                    String(localized: "Name the job first, and the mark follows."),
                ],
                lessons: [.endings, .noun])

        case .genderNumber:
            return GrammarFoundationPage(
                topic: self,
                short: String(localized: "Every noun is masculine or feminine, and it is one, two or many."),
                picture: .pluralCountLadder,
                pictureNote: String(localized: "Read each row from the right: one, two, three or more. The ending is what to learn."),
                idea: [
                    String(localized: "Every noun is masculine (مُذَكَّر) or feminine (مُؤَنَّث), things as well as people: Arabic has no it. Masculine is the plain form, and the feminine usually ends in the round taa (ة)."),
                    // Abu, 2026-12-25: "explain what that really means. A noun can be both if referring to a creature
                    // but to an inanimate object its fixed?" A paragraph of its own, so the others keep their translations.
                    String(localized: "For people and animals the gender is real, so a word often comes in both forms: muslim for a man, muslimah for a woman. For a thing it is only a fact about the word, fixed and learned with it: the sun (shams) is always feminine and the moon (qamar) always masculine. Either way it does one job: it decides whether the words around the noun say he or she."),
                    String(localized: "Arabic counts one, two, and three or more. Two has a form of its own, so jannataan is two gardens with no word for two."),
                    String(localized: "Many plurals change the word inside instead of adding an ending: kitaab, a book, becomes kutub, books. Those are learned with the word."),
                ],
                ayahs: [(.gender, "69:22"), (.gender, "36:38"), (.plurals, "9:71"), (.plurals, "55:46")],
                watchFor: (wrong: String(localized: "Taking a noun as masculine because it has no ة"),
                           right: String(localized: "Look at the words around it: the sun, ash-shams, has no ة, and its verb is she runs, tajree")),
                remember: [
                    String(localized: "The round taa (ة) is the usual sign of the feminine."),
                    String(localized: "Two: ـَانِ. Many men: ـُونَ. Many women: ـَات."),
                    String(localized: "The words around a noun change to match it."),
                ],
                lessons: [.gender, .plurals, .brokenPlurals])

        // Abu, 2026-12-25: "add Arabic numbers ... in grammar foundations". The rule the course teaches inside Haal
        // and Tamyeez, on a page of its own, with the alphabet's Arabic Numbers page for the numerals themselves.
        case .numbers:
            return GrammarFoundationPage(
                topic: self,
                short: String(localized: "A number decides the form of the word it counts: many or one, and which case."),
                picture: .table(GrammarTable(
                    columns: [String(localized: "The Counted Word"), String(localized: "In the Quran")],
                    rows: [
                        GrammarTable.Row(String(localized: "3 to 10"), [
                            .text(String(localized: "Many, in the i-case")),
                            .arabic("\u{0633}\u{064E}\u{0628}\u{06E1}\u{0639}\u{064E} \u{0633}\u{064E}\u{0645}\u{064E}\u{0670}\u{0648}\u{064E}\u{0670}\u{062A}\u{0656}", reading: "sabʿa samāwātin", ending: "\u{062A}\u{0656}")]),
                        GrammarTable.Row(String(localized: "11 to 99"), [
                            .text(String(localized: "One, in the a-case")),
                            .arabic("\u{0623}\u{064E}\u{062D}\u{064E}\u{062F}\u{064E} \u{0639}\u{064E}\u{0634}\u{064E}\u{0631}\u{064E} \u{0643}\u{064E}\u{0648}\u{06E1}\u{0643}\u{064E}\u{0628}\u{0657}\u{0627}", reading: "aḥada ʿashara kawkaban", ending: "\u{0628}\u{0657}\u{0627}")]),
                        GrammarTable.Row(String(localized: "100 and 1000"), [
                            .text(String(localized: "One, in the i-case")),
                            .arabic("\u{0623}\u{064E}\u{0644}\u{06E1}\u{0641}\u{064E} \u{0633}\u{064E}\u{0646}\u{064E}\u{0629}\u{064D}", reading: "alfa sanatin", ending: "\u{0629}\u{064D}")]),
                    ])),
                pictureNote: String(localized: "Read each phrase from the right: the number first, then the word it counts. The lit ending is the case."),
                idea: [
                    String(localized: "A number (عَدَد) and the word it counts (مَعۡدُود) are two nouns side by side, and the number decides the form of the second. One and two need no number at all: the noun says it alone, kitāb, kitābān."),
                    String(localized: "From three to ten the counted word is many and in the i-case, and the number takes the opposite gender: it wears a ة before a masculine word and drops it before a feminine one. So seven days is sabʿatu ayyām, and seven heavens is sabʿu samāwāt."),
                    String(localized: "From eleven to ninety-nine the counted word goes back to one, in the a-case: aḥada ʿashara kawkaban, eleven stars. After a hundred and a thousand it is one again, in the i-case: alfu sanatin, a thousand years."),
                    String(localized: "The tens borrow the endings of the plural for men: ʿishrūn in the u-case, ʿishrīn in the a-case and the i-case. Both are the word twenty, and its job in the sentence decides which one it is."),
                ],
                ayahs: [(.haalTamyeez, "69:7"), (.haalTamyeez, "12:4"), (.counting, "8:65"), (.haalTamyeez, "29:14")],
                watchFor: (wrong: String(localized: "Matching a number from three to ten to its noun: sabʿu ayyām"),
                           right: String(localized: "Give it the opposite gender: yawm, a day, is masculine, so sabʿatu ayyām")),
                remember: [
                    String(localized: "3 to 10: many, in the i-case, and the number takes the opposite gender."),
                    String(localized: "11 to 99: one, in the a-case."),
                    String(localized: "100 and 1000: one, in the i-case."),
                ],
                lessons: [.counting, .haalTamyeez, .plurals])

        case .theAndA:
            return GrammarFoundationPage(
                topic: self,
                short: String(localized: "Al in front means the. Tanween at the end usually means a. A noun never wears both."),
                picture: .pair(
                    GrammarPairSide(label: String(localized: "Tanween at the end, no al"), example: .made(
                        arabic: "كِتَابٌ", parts: [.focus("كِتَابٌ", ending: "بٌ")],
                        translation: String(localized: "A book."), reading: "kitābun")),
                    GrammarPairSide(label: String(localized: "Al in front, no tanween"), example: .made(
                        arabic: "ٱلۡكِتَابُ", parts: [.focus("ٱلۡكِتَابُ")],
                        translation: String(localized: "The book."), reading: "al-kitābu"))),
                pictureNote: String(localized: "One or the other. When al comes in at the front, the tanween goes from the end."),
                idea: [
                    String(localized: "An indefinite noun (نَكِرَة) is any one of its kind, and it usually carries tanween: kitaabun, a book."),
                    String(localized: "A definite noun (مَعۡرِفَة) is one you can point to. Al (ٱلۡ) is the plainest way to make it so: al-kitaabu, the book."),
                    String(localized: "Al is not the only way. A name, a pronoun, and a noun joined to a definite one, like the Book of Allah, are definite with no al."),
                ],
                ayahs: [(.definite, "73:15"), (.definite, "73:16"), (.definite, "103:2")],
                watchFor: (wrong: String(localized: "Saying al-kitaabun, with al and tanween together"),
                           right: String(localized: "Say al-kitaabu: when al comes, the tanween goes")),
                remember: [
                    String(localized: "Tanween and no al: a book."),
                    String(localized: "Al and no tanween: the book."),
                    String(localized: "A name is definite even with tanween: MuHammadun."),
                ],
                lessons: [.definite])

        case .pronouns:
            return GrammarFoundationPage(
                topic: self,
                short: String(localized: "Every pronoun has two shapes: a word of its own, and an ending joined to another word."),
                picture: .pronounTable,
                pictureNote: String(localized: "Read each row from the right: the pronoun alone, then as an ending on rabb, Lord."),
                idea: [
                    String(localized: "A pronoun (ضَمِير) stands in for a name. On its own it is a word: huwa, he. Joined, it is an ending: rabbuhu, his Lord."),
                    String(localized: "What the ending means comes from what it joins. On a noun it says whose: rabbuhu, his Lord. On a verb it says whom: khalaqahu, He created him. After a harf it is what the harf points to: lahu, to him."),
                    String(localized: "Arabic also tells a man from a woman, and two from many, so it has more words for you and they than English has."),
                ],
                ayahs: [(.pronouns, "112:1"), (.pronouns, "15:9"), (.attachedPronouns, "1:7"), (.attachedPronouns, "26:78")],
                watchFor: (wrong: String(localized: "Counting more than one when Allah says We"),
                           right: String(localized: "It is the plural of majesty. He is One")),
                remember: [
                    String(localized: "The same ending, three meanings: whose on a noun, whom on a verb, and what a harf points to."),
                    String(localized: "Learn the endings first: they are among the most common words in the Quran."),
                ],
                lessons: [.pronouns, .attachedPronouns])

        case .tenses:
            return GrammarFoundationPage(
                topic: self,
                short: String(localized: "Arabic has three kinds of verb: the past, the present and the command."),
                picture: .verbTimeline,
                pictureNote: String(localized: "Each circle is as large as its share of the Quran\u{2019}s verbs, with the number under it."),
                idea: [
                    String(localized: "The past says who did it at its end: khalaqa, he created; khalaqnaa, We created."),
                    String(localized: "The present says who does it at its front: ya\u{2018}lamu, he knows; na\u{2018}budu, we worship. It covers now and later, and sa- or sawfa in front makes it later only."),
                    String(localized: "The command is the present with its front letter taken off: from taqra\u{2019}u, you read, comes iqra\u{2019}, read!"),
                ],
                ayahs: [(.verb, "95:4"), (.present, "1:5"), (.present, "2:216"), (.present, "96:1")],
                watchFor: (wrong: String(localized: "Reading the present as only right now"),
                           right: String(localized: "Ya\u{2018}lamu can be he knows, or he will know. The ayah around it tells you which")),
                remember: [
                    String(localized: "Past: look at the end to see who."),
                    String(localized: "Present: look at the front to see who."),
                    String(localized: "Command: the present without its front letter."),
                ],
                lessons: [.verb, .present])

        case .verbForms:
            return GrammarFoundationPage(
                topic: self,
                short: String(localized: "Letters added to a root in set places pull its meaning in a set direction."),
                picture: .rootForms,
                pictureNote: String(localized: "One root, ع ل م, knowing. The lit letters are the ones each form adds."),
                idea: [
                    String(localized: "The bare root is Form I: \u{2018}alima, he knew. Added letters make nine more forms, and each turns the meaning its own way."),
                    String(localized: "Doubling the middle letter (Form II) often makes someone do it: to know becomes to teach. Sta- in front (Form X) often asks for it: to forgive becomes to ask forgiveness."),
                    String(localized: "A form gives the likely direction, not the dictionary meaning. Each verb is still learned as itself."),
                ],
                ayahs: [(.verbForms, "96:5"), (.verbForms, "97:1"), (.verbForms, "5:2"), (.verbForms, "71:10")],
                watchFor: (wrong: String(localized: "Learning all ten forms at once"),
                           right: String(localized: "Start with II, IV and VIII. With the bare root they are more than nine in ten of the Quran\u{2019}s verbs")),
                remember: [
                    String(localized: "Same root, new letters, new direction."),
                    String(localized: "Western books number the forms I to X. Arabic books name them by their pattern."),
                ],
                lessons: [.verbForms, .derived])

        case .sentences:
            return GrammarFoundationPage(
                topic: self,
                short: String(localized: "An Arabic sentence opens on a noun or on a verb, and each kind has its own parts."),
                picture: .pair(
                    GrammarPairSide(label: String(localized: "Opens on a noun"), example: .made(
                        arabic: "ٱلۡبَيۡتُ كَبِيرٌ",
                        parts: [.job("ٱلۡبَيۡتُ", .subject), .job("كَبِيرٌ", .predicate, ending: "رٌ")],
                        translation: String(localized: "{subject|The house} is {predicate|big}."), reading: "al-baytu kabīr")),
                    GrammarPairSide(label: String(localized: "Opens on a verb"), example: .made(
                        arabic: "قَرَأَ ٱلرَّجُلُ ٱلۡكِتَابَ",
                        parts: [.job("قَرَأَ", .verb), .job("ٱلرَّجُلُ", .doer, ending: "لُ"), .job("ٱلۡكِتَابَ", .object, ending: "بَ")],
                        translation: String(localized: "{doer|The man} {verb|read} {object|the book}."), reading: "qaraʾa r-rajulu l-kitāba"))),
                pictureNote: String(localized: "Look at the first word. A noun first is a nominal sentence, and a verb first is a verbal one."),
                idea: [
                    String(localized: "The nominal sentence (جُمۡلَة ٱسۡمِيَّة) has a {subject|subject}, what you talk about, and a {predicate|predicate}, what you say about it. There is no word for is: the two side by side are the whole sentence."),
                    String(localized: "The verbal sentence (جُمۡلَة فِعۡلِيَّة) has a {verb|verb}, then its {doer|doer}, then its {object|object} if it has one."),
                    String(localized: "The subject, the predicate and the doer are in the u-case. The object is in the a-case."),
                ],
                ayahs: [(.nominal, "112:2"), (.nominal, "1:2"), (.verbal, "20:121"), (.verbal, "2:251")],
                watchFor: (wrong: String(localized: "Looking for a word that means is"),
                           right: String(localized: "Put it in yourself when you translate: al-baytu kabeer, the house is big")),
                remember: [
                    String(localized: "Noun first: {subject|subject} and {predicate|predicate}."),
                    String(localized: "Verb first: {verb|verb}, {doer|doer}, {object|object}."),
                    String(localized: "The doer may come after the object. Its u-ending gives it away."),
                ],
                lessons: [.nominal, .verbal])

        case .joining:
            return GrammarFoundationPage(
                topic: self,
                short: String(localized: "Two nouns side by side are often X of Y, or a noun and the word that describes it."),
                picture: .pair(
                    GrammarPairSide(label: String(localized: "X of Y: the first noun has no al"), example: .made(
                        arabic: "بَيۡتُ ٱلرَّجُلِ",
                        parts: [.job("بَيۡتُ", .muDaaf), .job("ٱلرَّجُلِ", .muDaafIlayhi, ending: "لِ")],
                        translation: String(localized: "{muDaaf|The house} of {muDaafIlayhi|the man}."), reading: "baytu r-rajuli")),
                    GrammarPairSide(label: String(localized: "Describing: both match"), example: .made(
                        arabic: "ٱلۡبَيۡتُ ٱلۡكَبِيرُ",
                        parts: [.plain("ٱلۡبَيۡتُ"), .job("ٱلۡكَبِيرُ", .adjective)],
                        translation: String(localized: "The {adjective|big} house."), reading: "al-baytu l-kabīr"))),
                pictureNote: String(localized: "Look for al on the first noun, then at whether the two endings match."),
                idea: [
                    String(localized: "An iDaafah (إِضَافَة) joins two nouns: X of Y. The {muDaaf|first noun} takes no al and no tanween. The {muDaafIlayhi|second noun} is always in the i-case."),
                    String(localized: "An {adjective|adjective} (نَعۡت) comes after its noun and copies it: the same ending, the same al or tanween, the same gender and number. One exception: a plural of things takes a feminine singular adjective."),
                    String(localized: "So al on both words is usually a noun and its adjective, and al on the second word alone is X of Y."),
                ],
                ayahs: [(.idaafah, "1:4"), (.idaafah, "23:116"), (.adjectives, "1:6"), (.adjectives, "69:22")],
                watchFor: (wrong: String(localized: "Saying al-baytu r-rajuli for the man\u{2019}s house"),
                           right: String(localized: "Say baytu r-rajuli: the first noun of X of Y takes no al")),
                remember: [
                    String(localized: "X of Y: no al on the first, the i-case on the second."),
                    String(localized: "An adjective follows its noun and copies it."),
                    String(localized: "Al on the first word only is a whole sentence: al-baytu kabeer, the house is big."),
                ],
                lessons: [.idaafah, .adjectives])

        case .littleWords:
            return GrammarFoundationPage(
                topic: self,
                short: String(localized: "A few small words change the ending of a word after them. Know the word, and you know the ending."),
                picture: .wordPowers,
                pictureNote: String(localized: "Each card is a family of small words, what they do, and the ending they leave behind."),
                idea: [
                    String(localized: "The harfs of jarr, like fee (in) and min (from), put the next noun in the i-case."),
                    String(localized: "Inna (indeed) and kaana (was) both stand before a nominal sentence. Inna turns the subject to the a-case and leaves the predicate. Kaana leaves the subject and turns the predicate."),
                    String(localized: "Two more work on the present verb: lan (never) puts it in the a-case, and lam (did not) stops it on a sukoon."),
                ],
                ayahs: [(.harf, "110:2"), (.inna, "2:20"), (.kaana, "4:17"), (.moods, "112:3")],
                watchFor: (wrong: String(localized: "Mixing up what inna and kaana do"),
                           right: String(localized: "Inna changes the first part, kaana the second")),
                remember: [
                    String(localized: "In, from, to: the i-case."),
                    String(localized: "Inna: the first part in the a-case. Kaana: the second."),
                    String(localized: "After lam a present verb means the past: he did not."),
                ],
                lessons: [.harf, .inna, .kaana, .moods])

        case .whatChanges: return whatChangesPage
        case .two: return twoPage
        case .soundPlurals: return soundPluralsPage
        case .brokenPlurals: return brokenPluralsPage
        case .allEndings: return allEndingsPage
        case .noTanween: return noTanweenPage
        case .fiveNouns: return fiveNounsPage
        case .hiddenEndings: return hiddenEndingsPage
        case .whoDoesIt: return whoDoesItPage
        case .passive: return passivePage
        case .weakVerbs: return weakVerbsPage
        case .verbEndings: return verbEndingsPage
        case .fiveVerbs: return fiveVerbsPage
        case .verbKasrah: return verbKasrahPage
        }
    }
}

// MARK: - The endings, and the pages that were only in the course (2027-01-01)

// Abu: "grammar foundations is a little short ... double male double female in different forms plural male plural females
// different forms different i'raab also talk about i'raab for verbs and plurals ... broken versus sound plurals ... when
// do verbs have kasrah". Each of these is the idea alone, on one page; the course teaches it in full.
extension GrammarFoundation {
    fileprivate var whatChangesPage: GrammarFoundationPage {
        GrammarFoundationPage(
            topic: self,
            short: String(localized: "Some words change their ending with their job in the sentence. The rest never do."),
            picture: .table(GrammarTable(
                columns: [String(localized: "Changes"), String(localized: "Never Changes")],
                rows: [
                    GrammarTable.Row(String(localized: "Nouns"), [
                        .arabic("ٱلۡكِتَابُ", reading: "al-kitābu", ending: "بُ"), .arabic("هَٰذَا", reading: "hādhā")]),
                    GrammarTable.Row(String(localized: "Verbs"), [
                        .arabic("يَكۡتُبُ", reading: "yaktubu", ending: "بُ"), .arabic("كَتَبَ", reading: "kataba")]),
                    GrammarTable.Row(String(localized: "Ḥarfs"), [
                        .text(String(localized: "None")), .arabic("فِي", reading: "fī")]),
                ])),
            pictureNote: String(localized: "Most nouns change, and so does the present verb. Everything else keeps one ending for good."),
            idea: [
                String(localized: "A word whose ending changes is called muʿrab (مُعۡرَب). Most nouns are, and so is the verb of now and later: yaktubu, he writes."),
                String(localized: "A word whose ending never changes is called mabnī (مَبۡنِيّ), “built”. Every ḥarf is, and every past verb and command. So are the pronouns, and words like this, that and who."),
                String(localized: "So before you ask why a word ends as it does, ask whether it can change at all. If it cannot, its ending tells you nothing about its job."),
            ],
            ayahs: [(.noun, "2:2"), (.present, "2:216"), (.verb, "95:4")],
            watchFor: (wrong: String(localized: "Looking for a ḍammah on hādhā because it is the subject"),
                       right: String(localized: "Hādhā never changes. It stands where a marfūʿ noun would, with no mark to show it")),
            remember: [
                String(localized: "Changes: most nouns, and the present verb."),
                String(localized: "Never changes: every ḥarf, the past verb, the command, pronouns, and words like this and who."),
            ],
            lessons: [.endings, .pointing, .verb])
    }

    fileprivate var twoPage: GrammarFoundationPage {
        GrammarFoundationPage(
            topic: self,
            short: String(localized: "For exactly two, a noun adds -āni or -ayni, the same for men and for women."),
            picture: .table(GrammarTable(
                columns: [String(localized: "The U-Case"), String(localized: "The A-Case and the I-Case")],
                rows: [
                    GrammarTable.Row(String(localized: "Two men"), [
                        .arabic("مُسۡلِمَانِ", reading: "muslimāni", ending: "انِ"), .arabic("مُسۡلِمَيۡنِ", reading: "muslimayni", ending: "يۡنِ")]),
                    GrammarTable.Row(String(localized: "Two women"), [
                        .arabic("مُسۡلِمَتَانِ", reading: "muslimatāni", ending: "انِ"), .arabic("مُسۡلِمَتَيۡنِ", reading: "muslimatayni", ending: "يۡنِ")]),
                    GrammarTable.Row(String(localized: "Two gardens"), [
                        .arabic("جَنَّتَانِ", reading: "jannatāni", ending: "انِ"), .arabic("جَنَّتَيۡنِ", reading: "jannatayni", ending: "يۡنِ")]),
                ])),
            pictureNote: String(localized: "Look at the letter before the nūn: an alif for the u-case, a yāʾ for the other two."),
            idea: [
                String(localized: "Arabic has a form for exactly two (مُثَنَّى, muthannā). You do not need the word two: jannatān is already two gardens."),
                String(localized: "It shows its case with a letter and not with a vowel. An alif means the u-case. A yāʾ means the a-case or the i-case, and the word before it tells you which."),
                String(localized: "For a feminine noun the round tāʾ (ة) opens into a plain ت first: muslimah, muslimatān. When the noun is the first of X of Y, its nūn drops: abawayhi, his two parents."),
            ],
            ayahs: [(.plurals, "55:46"), (.plurals, "28:23"), (.fiveNouns, "12:100")],
            watchFor: (wrong: String(localized: "Reading the kasrah at the end of -āni as the i-case"),
                       right: String(localized: "That nūn always has a kasrah. The letter before it shows the case")),
            remember: [
                String(localized: "Two: -āni in the u-case, -ayni in the other two."),
                String(localized: "Men and women take the same ending. The woman’s word keeps its ت."),
                String(localized: "The nūn drops in X of Y."),
            ],
            lessons: [.plurals, .idaafah])
    }

    fileprivate var soundPluralsPage: GrammarFoundationPage {
        GrammarFoundationPage(
            topic: self,
            short: String(localized: "A sound plural leaves the word whole and adds an ending: -ūna for men, -āt for women."),
            picture: .table(GrammarTable(
                columns: [String(localized: "The U-Case"), String(localized: "The A-Case and the I-Case")],
                rows: [
                    GrammarTable.Row(String(localized: "Many men"), [
                        .arabic("مُسۡلِمُونَ", reading: "muslimūna", ending: "ونَ"), .arabic("مُسۡلِمِينَ", reading: "muslimīna", ending: "ينَ")]),
                    GrammarTable.Row(String(localized: "Many women"), [
                        .arabic("مُسۡلِمَاتٌ", reading: "muslimātun", ending: "اتٌ"), .arabic("مُسۡلِمَاتٍ", reading: "muslimātin", ending: "اتٍ")]),
                ])),
            pictureNote: String(localized: "Two endings each, not three. The a-case and the i-case look the same."),
            idea: [
                String(localized: "It is called sound (سَالِم, sālim) because nothing inside the word breaks: muslim, muslimūn. Only the ending is new."),
                String(localized: "The men’s plural shows its case with a letter: a wāw for the u-case, a yāʾ for the a-case and the i-case. A group of men and women together takes this form too."),
                String(localized: "The women’s plural shows it with a vowel, but it never takes a fatḥah. In the a-case it takes a kasrah instead: khalaqa s-samāwāti, He created the heavens."),
                String(localized: "The nūn of the men’s plural drops in X of Y, as it does for two: mursilū n-nāqah, the senders of the she-camel."),
            ],
            ayahs: [(.plurals, "23:1"), (.plurals, "9:4"), (.plurals, "33:35"), (.plurals, "6:1")],
            watchFor: (wrong: String(localized: "Reading the kasrah of as-samāwāti in 6:1 as the i-case"),
                       right: String(localized: "It is what Allah created, so it is in the a-case. A plural in -āt shows that with a kasrah")),
            remember: [
                String(localized: "Many men: -ūna, then -īna for the other two cases."),
                String(localized: "Many women: -ātun, then -ātin for the other two cases."),
                String(localized: "A plural in -āt never takes a fatḥah."),
            ],
            lessons: [.plurals, .noun])
    }

    fileprivate var brokenPluralsPage: GrammarFoundationPage {
        GrammarFoundationPage(
            topic: self,
            short: String(localized: "A broken plural adds no ending. The word changes shape inside, and the root letters stay."),
            picture: .table(GrammarTable(
                columns: [String(localized: "One"), String(localized: "Many")],
                rows: [
                    GrammarTable.Row(String(localized: "Book"), [.arabic("كِتَابٌ", reading: "kitābun"), .arabic("كُتُبٌ", reading: "kutubun")]),
                    GrammarTable.Row(String(localized: "Heart"), [.arabic("قَلۡبٌ", reading: "qalbun"), .arabic("قُلُوبٌ", reading: "qulūbun")]),
                    GrammarTable.Row(String(localized: "Man"), [.arabic("رَجُلٌ", reading: "rajulun"), .arabic("رِجَالٌ", reading: "rijālun")]),
                    GrammarTable.Row(String(localized: "River"), [.arabic("نَهَرٌ", reading: "naharun"), .arabic("أَنۡهَارٌ", reading: "anhārun")]),
                    GrammarTable.Row(String(localized: "Mosque"), [.arabic("مَسۡجِدٌ", reading: "masjidun"), .arabic("مَسَاجِدُ", reading: "masājidu")]),
                ])),
            pictureNote: String(localized: "Find the same three letters in both words. What moved is everything around them."),
            idea: [
                String(localized: "English does this now and then: foot, feet. Arabic does it all the time, and it is called a broken plural (جَمۡعُ تَكۡسِير), because the single word is broken and built again."),
                String(localized: "A sound plural you can make yourself: muslim, muslimūn. A broken one is learned with its word, though it follows a small number of shapes, so after a while you can guess."),
                String(localized: "Its endings are the easy part. It takes the same three vowels as a single noun: rijālun, rijālan, rijālin. A few shapes, like masājid, take no tanwīn."),
                String(localized: "A broken plural of things counts as one feminine word, so its verb says she: tajrī l-anhār, the rivers flow."),
            ],
            ayahs: [(.brokenPlurals, "2:7"), (.brokenPlurals, "24:37"), (.brokenPlurals, "2:25"), (.brokenPlurals, "72:18")],
            watchFor: (wrong: String(localized: "Looking for -ūna or -āt to know that a word is a plural"),
                       right: String(localized: "Most plurals of everyday things have neither. Learn each noun together with its plural")),
            remember: [
                String(localized: "Sound: the word stays whole and adds an ending. Broken: it changes inside."),
                String(localized: "A broken plural takes the ordinary endings: u, a, i."),
                String(localized: "Learn the plural with the word: kitāb, kutub."),
            ],
            lessons: [.brokenPlurals, .diptotes])
    }

    fileprivate var allEndingsPage: GrammarFoundationPage {
        func row(_ label: String, _ cells: [(String, String, String)]) -> GrammarTable.Row {
            GrammarTable.Row(label, cells.map { .arabic($0.0, reading: $0.1, ending: $0.2) })
        }
        return GrammarFoundationPage(
            topic: self,
            short: String(localized: "One man, two women, many of either: each has its own way to show the three cases."),
            picture: .table(GrammarTable(
                columns: [String(localized: "U-Case"), String(localized: "A-Case"), String(localized: "I-Case")],
                rows: [
                    row(String(localized: "One man"), [("مُسۡلِمٌ", "muslimun", "مٌ"), ("مُسۡلِمًا", "musliman", "مًا"), ("مُسۡلِمٍ", "muslimin", "مٍ")]),
                    row(String(localized: "One woman"), [("مُسۡلِمَةٌ", "muslimatun", "ةٌ"), ("مُسۡلِمَةً", "muslimatan", "ةً"), ("مُسۡلِمَةٍ", "muslimatin", "ةٍ")]),
                    row(String(localized: "Two men"), [("مُسۡلِمَانِ", "muslimāni", "انِ"), ("مُسۡلِمَيۡنِ", "muslimayni", "يۡنِ"), ("مُسۡلِمَيۡنِ", "muslimayni", "يۡنِ")]),
                    row(String(localized: "Two women"), [("مُسۡلِمَتَانِ", "muslimatāni", "انِ"), ("مُسۡلِمَتَيۡنِ", "muslimatayni", "يۡنِ"), ("مُسۡلِمَتَيۡنِ", "muslimatayni", "يۡنِ")]),
                    row(String(localized: "Many men"), [("مُسۡلِمُونَ", "muslimūna", "ونَ"), ("مُسۡلِمِينَ", "muslimīna", "ينَ"), ("مُسۡلِمِينَ", "muslimīna", "ينَ")]),
                    row(String(localized: "Many women"), [("مُسۡلِمَاتٌ", "muslimātun", "اتٌ"), ("مُسۡلِمَاتٍ", "muslimātin", "اتٍ"), ("مُسۡلِمَاتٍ", "muslimātin", "اتٍ")]),
                    row(String(localized: "Broken plural"), [("رِجَالٌ", "rijālun", "لٌ"), ("رِجَالًا", "rijālan", "لًا"), ("رِجَالٍ", "rijālin", "لٍ")]),
                ])),
            pictureNote: String(localized: "Read across a row to see one word in its three cases. Where two boxes match, the word before it tells the cases apart."),
            idea: [
                String(localized: "A single noun and a broken plural use the three vowels: -un, -an, -in. With ٱلۡ in front they lose the tanwīn and keep the vowel: -u, -a, -i."),
                String(localized: "For two, and for many men, a letter does the work: alif or wāw for the u-case, and a yāʾ for the other two."),
                String(localized: "For many women it is a vowel again, but only two of them: a ḍammah for the u-case, and a kasrah for the other two."),
            ],
            ayahs: [(.plurals, "23:1"), (.plurals, "9:4"), (.plurals, "2:2"), (.plurals, "4:34")],
            watchFor: (wrong: String(localized: "Looking for a vowel on the nūn of muslimūna or muslimāni"),
                       right: String(localized: "That vowel never changes. Look at the letter before the nūn: و, ا or ي")),
            remember: [
                String(localized: "One, and broken plurals: u, a, i."),
                String(localized: "Two: alif, then yāʾ. Many men: wāw, then yāʾ."),
                String(localized: "Many women: u, then i."),
            ],
            lessons: [.noun, .plurals, .endings])
    }

    fileprivate var noTanweenPage: GrammarFoundationPage {
        func row(_ label: String, _ cells: [(String, String, String)]) -> GrammarTable.Row {
            GrammarTable.Row(label, cells.map { .arabic($0.0, reading: $0.1, ending: $0.2) })
        }
        return GrammarFoundationPage(
            topic: self,
            short: String(localized: "Some nouns never take tanwīn, and in the i-case they take a fatḥah and not a kasrah."),
            picture: .table(GrammarTable(
                columns: [String(localized: "U-Case"), String(localized: "A-Case"), String(localized: "I-Case")],
                rows: [
                    row(String(localized: "Most names"), [("زَيۡدٌ", "zaydun", "دٌ"), ("زَيۡدًا", "zaydan", "دًا"), ("زَيۡدٍ", "zaydin", "دٍ")]),
                    row(String(localized: "Ibrāhīm"), [("إِبۡرَاهِيمُ", "ibrāhīmu", "مُ"), ("إِبۡرَاهِيمَ", "ibrāhīma", "مَ"), ("إِبۡرَاهِيمَ", "ibrāhīma", "مَ")]),
                    row(String(localized: "With ٱلۡ"), [("ٱلۡمَسَاجِدُ", "al-masājidu", "دُ"), ("ٱلۡمَسَاجِدَ", "al-masājida", "دَ"), ("ٱلۡمَسَاجِدِ", "al-masājidi", "دِ")]),
                ])),
            pictureNote: String(localized: "Compare the last box of each row. Ibrāhīm has a fatḥah where Zayd has a kasrah."),
            idea: [
                String(localized: "These words are called mamnūʿ mina ṣ-ṣarf (مَمۡنُوع مِنَ ٱلصَّرۡف). They have two endings, not three: a ḍammah for the u-case, and a fatḥah for the other two."),
                String(localized: "You will meet them most in names: foreign names like Ibrāhīm and Firʿawn, and women’s names like Maryam. Words on the pattern of akbar are the same, and so are plurals shaped like masājid."),
                String(localized: "Give one ٱلۡ, or make it the first of X of Y, and it takes its kasrah again: fī l-masājidi."),
            ],
            ayahs: [(.diptotes, "4:163"), (.diptotes, "61:6"), (.diptotes, "4:86"), (.diptotes, "2:187")],
            watchFor: (wrong: String(localized: "Reading ilā Ibrāhīma as a mistake, because ilā is followed by the i-case"),
                       right: String(localized: "It is in the i-case. This name shows it with a fatḥah")),
            remember: [
                String(localized: "No tanwīn, and no kasrah: a fatḥah stands in for it."),
                String(localized: "Foreign names, women’s names, akbar, masājid."),
                String(localized: "With ٱلۡ it behaves like any other noun."),
            ],
            lessons: [.diptotes, .noun])
    }

    fileprivate var fiveNounsPage: GrammarFoundationPage {
        func row(_ label: String, _ cells: [(String, String, String)]) -> GrammarTable.Row {
            GrammarTable.Row(label, cells.map { .arabic($0.0, reading: $0.1, ending: $0.2) })
        }
        return GrammarFoundationPage(
            topic: self,
            short: String(localized: "Five small nouns show their case with a long vowel: wāw, alif or yāʾ."),
            picture: .table(GrammarTable(
                columns: [String(localized: "U-Case"), String(localized: "A-Case"), String(localized: "I-Case")],
                rows: [
                    row(String(localized: "His father"), [("أَبُوهُ", "abūhu", "و"), ("أَبَاهُ", "abāhu", "ا"), ("أَبِيهِ", "abīhi", "ي")]),
                    row(String(localized: "His brother"), [("أَخُوهُ", "akhūhu", "و"), ("أَخَاهُ", "akhāhu", "ا"), ("أَخِيهِ", "akhīhi", "ي")]),
                    row(String(localized: "Her father-in-law"), [("حَمُوهَا", "ḥamūhā", "و"), ("حَمَاهَا", "ḥamāhā", "ا"), ("حَمِيهَا", "ḥamīhā", "ي")]),
                    row(String(localized: "His mouth"), [("فُوهُ", "fūhu", "و"), ("فَاهُ", "fāhu", "ا"), ("فِيهِ", "fīhi", "ي")]),
                    row(String(localized: "One who has"), [("ذُو", "dhū", "و"), ("ذَا", "dhā", "ا"), ("ذِي", "dhī", "ي")]),
                ])),
            pictureNote: String(localized: "The lit letter is the whole ending. It is the same three vowels, u, a and i, held long."),
            idea: [
                String(localized: "The five (ٱلۡأَسۡمَاءُ ٱلۡخَمۡسَة) are father, brother, father-in-law, mouth, and dhū, one who has something."),
                String(localized: "They do this only when another word completes them: abūhu, his father; dhū l-faḍl, one who has favor. Alone they take the ordinary vowels: akhun, a brother."),
                String(localized: "With “my” no case shows at all: abī is my father in all three."),
            ],
            ayahs: [(.fiveNouns, "28:23"), (.fiveNouns, "7:65"), (.fiveNouns, "4:36"), (.fiveNouns, "28:25")],
            watchFor: (wrong: String(localized: "Taking abūhu, abāhu and abīhi for three different words"),
                       right: String(localized: "All three are his father. The long vowel in the middle is the case")),
            remember: [
                String(localized: "Wāw for the u-case, alif for the a-case, yāʾ for the i-case."),
                String(localized: "Only when another word completes them, and that word is not “my”."),
            ],
            lessons: [.fiveNouns, .noun])
    }

    fileprivate var hiddenEndingsPage: GrammarFoundationPage {
        GrammarFoundationPage(
            topic: self,
            short: String(localized: "Some words have a case you cannot hear, because their last letter cannot carry the mark."),
            picture: .table(GrammarTable(
                columns: [String(localized: "U-Case"), String(localized: "A-Case"), String(localized: "I-Case")],
                rows: [
                    GrammarTable.Row(String(localized: "Ends in an alif"), [
                        .arabic("مُوسَىٰ", reading: "mūsā"), .arabic("مُوسَىٰ", reading: "mūsā"), .arabic("مُوسَىٰ", reading: "mūsā")]),
                    GrammarTable.Row(String(localized: "Ends in a yāʾ"), [
                        .arabic("ٱلدَّاعِي", reading: "ad-dāʿī"), .arabic("ٱلدَّاعِيَ", reading: "ad-dāʿiya", ending: "يَ"), .arabic("ٱلدَّاعِي", reading: "ad-dāʿī")]),
                    GrammarTable.Row(String(localized: "With “my”"), [
                        .arabic("رَبِّي", reading: "rabbī"), .arabic("رَبِّي", reading: "rabbī"), .arabic("رَبِّي", reading: "rabbī")]),
                ])),
            pictureNote: String(localized: "Nearly every box in a row is the same. Only the fatḥah on a yāʾ is light enough to hear."),
            idea: [
                String(localized: "An alif can never carry a vowel. So Mūsā, and words like hudā, guidance, look the same in every case."),
                String(localized: "On a yāʾ at the end, a ḍammah and a kasrah are too heavy to say, so they are dropped. A fatḥah is light, and it stays."),
                String(localized: "“My” is a yāʾ that needs a kasrah before it. That kasrah takes the place of the case: rabbī, my Lord, in all three."),
                String(localized: "The case is still there. Grammarians say it is understood (مُقَدَّر, muqaddar), and you find it from the word’s job."),
            ],
            ayahs: [(.noun, "2:54"), (.diptotes, "20:86"), (.noun, "6:76"), (.fiveNouns, "28:25")],
            watchFor: (wrong: String(localized: "Calling rabbī majrūr because you see a kasrah"),
                       right: String(localized: "The kasrah belongs to “my”. In hādhā rabbī, this is my Lord, the word is marfūʿ")),
            remember: [
                String(localized: "On an alif, nothing shows."),
                String(localized: "On a yāʾ, only the fatḥah shows."),
                String(localized: "Before “my” there is always a kasrah, whatever the case."),
            ],
            lessons: [.noun, .diptotes])
    }

    fileprivate var whoDoesItPage: GrammarFoundationPage {
        func row(_ label: String, _ past: (String, String, String?), _ present: (String, String, String?)) -> GrammarTable.Row {
            GrammarTable.Row(label, [.arabic(past.0, reading: past.1, ending: past.2), .arabic(present.0, reading: present.1, ending: present.2)])
        }
        return GrammarFoundationPage(
            topic: self,
            short: String(localized: "The verb itself says who does it: a man or a woman, one, two or many."),
            picture: .table(GrammarTable(
                columns: [String(localized: "Wrote"), String(localized: "Writes")],
                rows: [
                    row(String(localized: "He"), ("كَتَبَ", "kataba", nil), ("يَكۡتُبُ", "yaktubu", "يَ")),
                    row(String(localized: "She"), ("كَتَبَتۡ", "katabat", "تۡ"), ("تَكۡتُبُ", "taktubu", "تَ")),
                    row(String(localized: "Two men"), ("كَتَبَا", "katabā", "ا"), ("يَكۡتُبَانِ", "yaktubāni", "انِ")),
                    row(String(localized: "Two women"), ("كَتَبَتَا", "katabatā", "تَا"), ("تَكۡتُبَانِ", "taktubāni", "انِ")),
                    row(String(localized: "They, men"), ("كَتَبُواْ", "katabū", "واْ"), ("يَكۡتُبُونَ", "yaktubūna", "ونَ")),
                    row(String(localized: "They, women"), ("كَتَبۡنَ", "katabna", "نَ"), ("يَكۡتُبۡنَ", "yaktubna", "نَ")),
                    row(String(localized: "You, a man"), ("كَتَبۡتَ", "katabta", "تَ"), ("تَكۡتُبُ", "taktubu", "تَ")),
                    row(String(localized: "You, a woman"), ("كَتَبۡتِ", "katabti", "تِ"), ("تَكۡتُبِينَ", "taktubīna", "ينَ")),
                    row(String(localized: "You two"), ("كَتَبۡتُمَا", "katabtumā", "تُمَا"), ("تَكۡتُبَانِ", "taktubāni", "انِ")),
                    row(String(localized: "You all, men"), ("كَتَبۡتُمۡ", "katabtum", "تُمۡ"), ("تَكۡتُبُونَ", "taktubūna", "ونَ")),
                    row(String(localized: "You all, women"), ("كَتَبۡتُنَّ", "katabtunna", "تُنَّ"), ("تَكۡتُبۡنَ", "taktubna", "نَ")),
                    row(String(localized: "I"), ("كَتَبۡتُ", "katabtu", "تُ"), ("أَكۡتُبُ", "aktubu", "أَ")),
                    row(String(localized: "We"), ("كَتَبۡنَا", "katabnā", "نَا"), ("نَكۡتُبُ", "naktubu", "نَ")),
                ])),
            pictureNote: String(localized: "The lit letters say who. In the past they come at the end. In the present they come at the front, and for some at the end too."),
            idea: [
                String(localized: "Arabic does not need a separate word for he or they. Katabū alone is a whole sentence: they wrote."),
                String(localized: "It tells men from women, and two from many, all through. Use the men’s form for a mixed group."),
                String(localized: "When the one who acts is named after the verb, the verb stays single: qāla r-rijāl, the men said, not qālū."),
            ],
            ayahs: [(.verb, "7:43"), (.verb, "1:7"), (.fiveVerbs, "55:6"), (.fiveVerbs, "11:73")],
            watchFor: (wrong: String(localized: "Reading taktubu as she only"),
                       right: String(localized: "It is she writes, or you write to one man. The sentence around it tells you which")),
            remember: [
                String(localized: "Past: who is at the end."),
                String(localized: "Present: who is at the front. Two, many, and you to a woman also add an ending."),
                String(localized: "The -na of the women is who they are, so it never drops."),
            ],
            lessons: [.verb, .present, .fiveVerbs])
    }

    fileprivate var passivePage: GrammarFoundationPage {
        GrammarFoundationPage(
            topic: self,
            short: String(localized: "Change two vowels and the verb says it was done, without saying who did it."),
            picture: .pair(
                GrammarPairSide(label: String(localized: "We are told who did it"), example: .made(
                    arabic: "كَتَبَ ٱلرَّجُلُ ٱلۡكِتَابَ",
                    parts: [.job("كَتَبَ", .verb), .job("ٱلرَّجُلُ", .doer, ending: "لُ"), .job("ٱلۡكِتَابَ", .object, ending: "بَ")],
                    translation: String(localized: "{doer|The man} {verb|wrote} {object|the book}."), reading: "kataba r-rajulu l-kitāba")),
                GrammarPairSide(label: String(localized: "We are not"), example: .made(
                    arabic: "كُتِبَ ٱلۡكِتَابُ",
                    parts: [.job("كُتِبَ", .verb), .job("ٱلۡكِتَابُ", .standInDoer, ending: "بُ")],
                    translation: String(localized: "{standInDoer|The book} {verb|was written}."), reading: "kutiba l-kitābu"))),
            pictureNote: String(localized: "The book was the object, in the a-case. With no doer it steps into his place and takes his ḍammah."),
            idea: [
                String(localized: "In the past the first letter takes a ḍammah and the one before the last a kasrah: khalaqa, He created; khuliqa, was created."),
                String(localized: "In the present the first letter takes a ḍammah and the one before the last a fatḥah: yakhluqu, he creates; yukhlaqu, is created."),
                String(localized: "What the action fell on now takes the doer’s place, and the u-case with it. It is called the stand-in doer (نَائِبُ ٱلۡفَاعِل)."),
            ],
            ayahs: [(.present, "96:2"), (.present, "21:37"), (.verbal, "2:183"), (.verbal, "2:210")],
            watchFor: (wrong: String(localized: "Taking the noun after kutiba for the one who wrote"),
                       right: String(localized: "It is what was written. The ḍammah on the verb’s first letter warns you")),
            remember: [
                String(localized: "Past: u, then i. Khuliqa."),
                String(localized: "Present: u, then a. Yukhlaqu."),
                String(localized: "The thing it was done to moves to the u-case."),
            ],
            lessons: [.present, .verbal])
    }

    fileprivate var weakVerbsPage: GrammarFoundationPage {
        GrammarFoundationPage(
            topic: self,
            short: String(localized: "A wāw or a yāʾ in a root is weak: it turns into an alif, or it drops."),
            picture: .weakRoots,
            pictureNote: String(localized: "The lit letter is the weak one. Where it stands, first, middle or last, decides what happens to it."),
            idea: [
                String(localized: "Most roots have three strong letters. If one of them is a wāw or a yāʾ, the verb looks different, and a letter of the root may be missing."),
                String(localized: "First: the wāw drops in the present. Waʿada, he promised; yaʿidu, he promises. Middle: it becomes an alif, qāla, he said, from ق و ل. Last: it is a long vowel, yadʿū, he calls, from د ع و."),
                String(localized: "After lam or “do not”, the long vowel goes: lā taqul, do not say; lā tamshi, do not walk."),
            ],
            ayahs: [(.weakVerbs, "2:268"), (.weakVerbs, "17:23"), (.weakVerbs, "10:25"), (.weakVerbs, "17:37")],
            watchFor: (wrong: String(localized: "Looking up qul, say!, under ق ل"),
                       right: String(localized: "When you find only two letters, one is missing. Try a wāw or a yāʾ: ق و ل")),
            remember: [
                String(localized: "Weak letters are و and ي."),
                String(localized: "They turn into an alif, or they drop."),
                String(localized: "Two letters left? Look for a hidden wāw or yāʾ."),
            ],
            lessons: [.weakVerbs, .moods])
    }

    fileprivate var verbEndingsPage: GrammarFoundationPage {
        func row(_ label: String, _ cells: [(String, String, String?)]) -> GrammarTable.Row {
            GrammarTable.Row(label, cells.map { .arabic($0.0, reading: $0.1, ending: $0.2) })
        }
        return GrammarFoundationPage(
            topic: self,
            short: String(localized: "A present verb ends in a ḍammah, until a word before it changes that to a fatḥah or a sukūn."),
            picture: .table(GrammarTable(
                columns: [String(localized: "By Itself"), String(localized: "After Lan"), String(localized: "After Lam")],
                rows: [
                    row(String(localized: "He writes"), [("يَكۡتُبُ", "yaktubu", "بُ"), ("يَكۡتُبَ", "yaktuba", "بَ"), ("يَكۡتُبۡ", "yaktub", "بۡ")]),
                    row(String(localized: "They write"), [("يَكۡتُبُونَ", "yaktubūna", "ونَ"), ("يَكۡتُبُواْ", "yaktubū", "واْ"), ("يَكۡتُبُواْ", "yaktubū", "واْ")]),
                    row(String(localized: "He calls"), [("يَدۡعُو", "yadʿū", nil), ("يَدۡعُوَ", "yadʿuwa", "وَ"), ("يَدۡعُ", "yadʿu", nil)]),
                ])),
            pictureNote: String(localized: "Top row: the vowel changes. Middle: the nūn drops. Bottom: the last letter itself drops after lam."),
            idea: [
                String(localized: "Nouns have endings that change, and the present verb has them too. Its ending does not show a job. It answers to the word before it."),
                String(localized: "With nothing before it that changes it, it is marfūʿ: a ḍammah. After an (to), lan (never), kay and li (so that) and ḥattā (until) it is manṣūb: a fatḥah."),
                String(localized: "After lam (did not), the lā of “do not” and the li- of “let him”, and in an “if” sentence, it is majzūm: a sukūn."),
                String(localized: "It is never majrūr. Only nouns are. And the past and the command never change at all."),
            ],
            ayahs: [(.moods, "47:19"), (.moods, "4:28"), (.moods, "112:3"), (.moods, "28:7")],
            watchFor: (wrong: String(localized: "Giving every verb after lā a sukūn"),
                       right: String(localized: "Only the lā that means “do not” does that. The lā that means “not” changes nothing")),
            remember: [
                String(localized: "By itself: a ḍammah. After an and lan: a fatḥah. After lam and “do not”: a sukūn."),
                String(localized: "Look at the word before the verb."),
                String(localized: "A verb is never majrūr."),
            ],
            lessons: [.moods, .fiveVerbs, .conditional])
    }

    fileprivate var fiveVerbsPage: GrammarFoundationPage {
        func row(_ label: String, _ cells: [(String, String, String)]) -> GrammarTable.Row {
            GrammarTable.Row(label, cells.map { .arabic($0.0, reading: $0.1, ending: $0.2) })
        }
        return GrammarFoundationPage(
            topic: self,
            short: String(localized: "Five shapes of the present verb end in a nūn. It stays where others have a ḍammah, and drops everywhere else."),
            picture: .table(GrammarTable(
                columns: [String(localized: "The Nūn Stays"), String(localized: "After Lan or Lam")],
                rows: [
                    row(String(localized: "They write"), [("يَكۡتُبُونَ", "yaktubūna", "نَ"), ("يَكۡتُبُواْ", "yaktubū", "اْ")]),
                    row(String(localized: "You all write"), [("تَكۡتُبُونَ", "taktubūna", "نَ"), ("تَكۡتُبُواْ", "taktubū", "اْ")]),
                    row(String(localized: "The two write"), [("يَكۡتُبَانِ", "yaktubāni", "نِ"), ("يَكۡتُبَا", "yaktubā", "ا")]),
                    row(String(localized: "You two write"), [("تَكۡتُبَانِ", "taktubāni", "نِ"), ("تَكۡتُبَا", "taktubā", "ا")]),
                    row(String(localized: "You write, a woman"), [("تَكۡتُبِينَ", "taktubīna", "نَ"), ("تَكۡتُبِي", "taktubī", "ي")]),
                ])),
            pictureNote: String(localized: "Left without its nūn, the verb for “they” is written with a silent alif. You do not read it."),
            idea: [
                String(localized: "These verbs carry the one who acts at their end: -ū, they; -ā, the two; -ī, you to a woman. There is no room left for a ḍammah, so a nūn stands in for it."),
                String(localized: "After lan the verb is manṣūb, and after lam it is majzūm. Both show it the same way: the nūn drops."),
                String(localized: "The nūn of the women is another one. Yaktubna means they write, of women. That nūn is the doer, so it never drops."),
            ],
            ayahs: [(.fiveVerbs, "2:3"), (.fiveVerbs, "55:6"), (.moods, "2:24"), (.fiveVerbs, "49:2")],
            watchFor: (wrong: String(localized: "Reading the alif at the end of tafʿalū as a long ā"),
                       right: String(localized: "It is silent. It only marks where the nūn was, after the wāw of “they”")),
            remember: [
                String(localized: "The nūn stays: marfūʿ. The nūn drops: manṣūb or majzūm."),
                String(localized: "They, you all, the two, you two, and you to a woman."),
            ],
            lessons: [.fiveVerbs, .moods])
    }

    fileprivate var verbKasrahPage: GrammarFoundationPage {
        GrammarFoundationPage(
            topic: self,
            short: String(localized: "A kasrah is never a verb’s own ending. When you see one on a verb, something else put it there."),
            picture: .table(GrammarTable(
                columns: [String(localized: "You See"), String(localized: "Why")],
                rows: [
                    GrammarTable.Row(String(localized: "It joins"), [
                        .arabic("يَكُنِ", reading: "yakuni", ending: "نِ"), .text(String(localized: "A sukūn, made light to reach the next word"))]),
                    GrammarTable.Row(String(localized: "A yāʾ dropped"), [
                        .arabic("تَمۡشِ", reading: "tamshi", ending: "شِ"), .text(String(localized: "From tamshī. The kasrah is what is left"))]),
                    GrammarTable.Row(String(localized: "You, a woman"), [
                        .arabic("ٱقۡنُتِي", reading: "uqnutī", ending: "تِي"), .text(String(localized: "The yāʾ means “you”, and needs a kasrah before it"))]),
                    GrammarTable.Row(String(localized: "The two"), [
                        .arabic("يَسۡجُدَانِ", reading: "yasjudāni", ending: "نِ"), .text(String(localized: "It sits on the nūn, and never changes"))]),
                    GrammarTable.Row(String(localized: "Me"), [
                        .arabic("يَهۡدِينِ", reading: "yahdīni", ending: "نِ"), .text(String(localized: "From -nī, “me”, with its yāʾ dropped"))]),
                ])),
            pictureNote: String(localized: "Five places you meet a kasrah at the end of a verb. None of them is the i-case."),
            idea: [
                String(localized: "The kasrah of iʿrāb belongs to nouns. A verb shows its state with a ḍammah, a fatḥah or a sukūn, for men and for women."),
                String(localized: "The one you meet most is a joining kasrah. Two quiet letters in a row cannot be read, so when a verb ends in a sukūn and the next word begins with one, a light kasrah comes between them. Stop on the verb and it is gone."),
                String(localized: "Speaking to one woman, the verb ends in a yāʾ that means “you”, and the letter before a yāʾ takes a kasrah. That is part of the word, not its ending."),
            ],
            ayahs: [(.moods, "98:1"), (.weakVerbs, "17:37"), (.moods, "3:43"), (.moods, "55:6")],
            watchFor: (wrong: String(localized: "Saying yakuni is majrūr because it has a kasrah"),
                       right: String(localized: "It is majzūm, because of lam. The kasrah only carries you to the next word")),
            remember: [
                String(localized: "A verb is never majrūr."),
                String(localized: "A kasrah on a verb joins, stands where a yāʾ was, comes before a yāʾ, or sits on a nūn."),
            ],
            lessons: [.moods, .weakVerbs, .fiveVerbs])
    }
}

// MARK: - The page

/// A page of Grammar Foundations: on the phone its cards, its search bar, and Show as Slides
/// in its ⋯; on the watch the same parts in order, without the picture.
struct GrammarFoundationPageView: View {
    @Environment(\.appearance) private var appearance

    let topic: GrammarFoundation

    private func painted(_ text: String) -> AttributedString {
        GrammarPaint.translation(text, highlightAllah: appearance.highlightAllahIslam)
    }

    var body: some View {
        let content = topic.content
        #if os(iOS)
        phone(content.page, content.examples)
            .openScreen(.grammarFoundations, id: topic.rawValue)
        #else
        watch(content.page, content.examples)
        #endif
    }

    #if os(iOS)
    private func phone(_ page: GrammarFoundationPage, _ examples: [GrammarExample]) -> some View {
        let accent = appearance.accent
        return List {
            Group {
                Section {
                    ResourceHero(eyebrow: topic.group == .start ? String(localized: "GRAMMAR FOUNDATIONS") : topic.group.title,
                                 systemImage: topic.systemImage, headline: topic.title, arabic: topic.arabic,
                                 source: topic.reading, message: page.short) { EmptyView() }
                        .articleAnchor(GrammarFoundationPage.anchor(topic, "hero"))
                        .articleCardRow()
                }

                Section(header: header("photo", String(localized: "In One Picture"), "picture", accent)) {
                    VStack(alignment: .leading, spacing: 8) {
                        GrammarFigureView(figure: page.picture)
                        QuotedArabicText(page.pictureNote, .caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 4)
                }

                Section(header: header("lightbulb", String(localized: "The Idea"), "idea", accent)) {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(page.idea.enumerated()), id: \.offset) { _, text in
                            QuotedArabicText(painted(text), .body)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section(header: header("book", String(localized: "In the Quran"), "quran", accent)) {
                    ForEach(Array(examples.enumerated()), id: \.offset) { _, example in
                        GrammarQuranCard(example: example, accent: accent)
                    }
                }

                Section(header: header("exclamationmark.triangle", String(localized: "Watch For"), "watch", accent)) {
                    TajweedFix(wrong: page.watchFor.wrong, right: page.watchFor.right)
                }

                Section(header: header("checkmark.circle", String(localized: "Remember"), "remember", accent)) {
                    GrammarRememberLines(lines: page.remember)
                        .padding(.vertical, 6)
                }

                Section(header: ResourceSectionHeader(String(localized: "IN THE GRAMMAR COURSE"), count: page.lessons.count, icon: "graduationcap")) {
                    ForEach(page.lessons) { lesson in
                        OpenScreenLink(screen: .arabicGrammar, id: lesson.rawValue) {
                            lesson.pagedDestination
                        } label: {
                            TajweedLinkLabel(systemImage: lesson.systemImage, title: lesson.title, caption: lesson.caption)
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        .searchablePage(id: topic.pageID,
                        share: PageShare(link: .foundation(topic.linkKey), title: topic.title, sheetTitle: String(localized: "Share Lesson"),
                                             source: String(localized: "Grammar Foundations"),
                                             text: { page.passages(examples).map { $0.heading.isEmpty ? $0.text : $0.heading + "\n" + $0.text }.joined(separator: "\n\n") }),
                        page: {
                            IslamArticle.searchable(id: topic.pageID, title: topic.title, passages: page.passages(examples).map {
                                IslamArticle.PagePassage(heading: $0.heading, anchor: $0.anchor, text: $0.text)
                            })
                        },
                        ai: { IslamArticle.built(id: topic.pageID, title: topic.title, passages: page.passages(examples).map { ($0.heading, $0.text) }) },
                        disableNowPlayingInset: true)
        .lessonSlides(title: topic.title, slides: LessonSlide.pages(of: page, examples: examples))
        .keepsTashkeel()
        .navigationTitle(topic.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func header(_ systemImage: String, _ title: String, _ part: String, _ accent: Color) -> some View {
        TajweedLessonHeader(systemImage: systemImage, title: title, accent: accent)
            .articleAnchor(GrammarFoundationPage.anchor(topic, part))
    }
    #else
    private func watch(_ page: GrammarFoundationPage, _ examples: [GrammarExample]) -> some View {
        List {
            Section {
                ArticleLead(page.short, eyebrow: topic.group.title)
            }

            Section(header: WatchLessonHeader(title: String(localized: "The Idea"), systemImage: "lightbulb")) {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(Array(page.idea.enumerated()), id: \.offset) { _, text in
                        QuotedArabicText(painted(text), .caption2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 4)
            }

            Section(header: WatchLessonHeader(title: String(localized: "In the Quran"), systemImage: "book")) {
                ForEach(Array(examples.enumerated()), id: \.offset) { _, example in
                    WatchGrammarExample(example: example)
                }
            }

            Section(header: WatchLessonHeader(title: String(localized: "Watch For"), systemImage: "exclamationmark.triangle")) {
                VStack(alignment: .leading, spacing: 5) {
                    watchLine("xmark", page.watchFor.wrong, .red)
                    watchLine("checkmark", page.watchFor.right, .green)
                }
                .padding(.vertical, 4)
            }

            Section(header: WatchLessonHeader(title: String(localized: "Remember"), systemImage: "checkmark.circle")) {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(page.remember.enumerated()), id: \.offset) { _, line in
                        QuotedArabicText(painted(line), .caption2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 4)
            }

            Section(header: WatchLessonHeader(title: String(localized: "In the Grammar Course"), systemImage: "graduationcap")) {
                ForEach(page.lessons) { lesson in
                    NavigationLink(destination: LazyDestination { lesson.pagedDestination }) {
                        WatchIndexRow(lesson.title, systemImage: lesson.systemImage)
                    }
                }
            }
        }
        .applyConditionalListStyle()
        .keepsTashkeel()
        .navigationTitle(topic.title)
    }

    private func watchLine(_ systemImage: String, _ text: String, _ color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .heavy))
                .foregroundColor(color)
                .accessibilityHidden(true)
            QuotedArabicText(text, .caption2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
    #endif
}

#if os(iOS)
/// What to remember, a dot a line: the foot of a grammar lesson, of a Foundations page, and its last slide.
struct GrammarRememberLines: View {
    @Environment(\.appearance) private var appearance

    let lines: [String]
    var style: Font.TextStyle = .subheadline
    var spacing: CGFloat = 10

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: "circle.fill")
                        .font(.system(size: 6))
                        .foregroundColor(appearance.accent)
                        .accessibilityHidden(true)
                    QuotedArabicText(GrammarPaint.translation(line, highlightAllah: appearance.highlightAllahIslam), style)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
#endif
