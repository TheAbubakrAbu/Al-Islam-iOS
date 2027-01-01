#if os(iOS)
import SwiftUI

// The Grammar Test: a ladder of the Grammar Course's eight chapters, one tier each, in the shape of the
// Tajweed Test (Docs/Product/Foundations Course Practice Design.md, 2026-12-24). Nothing here is typed:
// every question is built from the lessons themselves, their check questions, the parts of their ayahs,
// their word lists and their terms.
//
// This file is the model: the tiers, the skills, the question factory and the progress. The screens are
// in GrammarTestViews.swift and GrammarPracticeView.swift; the pieces shared with the Reading Test and
// the Tajweed Test are in StudyKit.swift.

// MARK: - Tiers

/// One chapter of the course as a tier of the ladder.
struct GrammarTestTier: Identifiable, Hashable {
    let chapter: GrammarChapter

    /// The chapter's number: what the progress and the review list keep.
    var id: String { "\(chapter.rawValue)" }
    var number: Int { chapter.rawValue }
    var title: String { chapter.title }
    var topics: [ArabicGrammarTopic] { chapter.topics }

    /// The word in the chapter's tile, one the chapter teaches: the Quran Words and Reading Test ladders show
    /// a word of each step too.
    var specimen: String {
        switch chapter {
        case .firstSteps: return "كَلِمَة"
        case .noun: return "ٱسۡم"
        case .pronouns: return "هُوَ"
        case .littleWords: return "فِي"
        case .verb: return "فَعَلَ"
        case .sentence: return "جُمۡلَة"
        case .sayingMore: return "إِلَّا"
        case .quran: return "ءَايَة"
        }
    }

    static let all: [GrammarTestTier] = GrammarChapter.allCases.map(GrammarTestTier.init)

    static func tier(id: String) -> GrammarTestTier? { all.first { $0.id == id } }
}

// MARK: - Skills

/// What a question asks the learner to do.
enum GrammarTestSkill: String, CaseIterable, Identifiable {
    /// The lesson's own check questions.
    case recall
    /// See an ayah with one part coloured, name its job.
    case job
    /// See an ayah, tap the word that does a job.
    case spot
    /// See a word from a lesson's lists, choose what it says.
    case word
    /// The Arabic term: its English name.
    case term
    // The word drills (GrammarWordDrills.swift): one word of an ayah, and what it is.
    /// Noun, verb or harf.
    case kind
    /// Masculine or feminine.
    case gender
    /// One, two, or three or more.
    case number
    /// The u-case, the a-case or the i-case.
    case caseName = "case"
    /// What gave the word its ending: inna, kaana, a harf, its job.
    case cause
    // Guess the Ending (GrammarEndingDrills.swift): an ayah of the whole Quran with one ending hidden.
    case nounEnding = "noun-ending"
    case verbEnding = "verb-ending"

    var id: String { rawValue }

    /// A drill about one word, read from the grammar of every Quran word. Grammar Practice asks these; a
    /// chapter's test never does, because a chapter's ayahs are full of words from later chapters.
    var isWordDrill: Bool {
        switch self {
        case .kind, .gender, .number, .caseName, .cause: return true
        case .recall, .job, .spot, .word, .term, .nounEnding, .verbEnding: return false
        }
    }

    /// A drill whose words come from the whole Quran and not from the lessons: no chapter's test asks it either.
    var isEndingDrill: Bool { self == .nounEnding || self == .verbEnding }

    static let lessonDrills = allCases.filter { !$0.isWordDrill && !$0.isEndingDrill }
    static let endingDrills = allCases.filter(\.isEndingDrill)
    static let wordDrills = allCases.filter(\.isWordDrill)

    var title: String {
        switch self {
        case .recall: return String(localized: "Check Yourself")
        case .job: return String(localized: "Name the Job")
        case .spot: return String(localized: "Find the Word")
        case .word: return String(localized: "Read the Word")
        case .term: return String(localized: "Grammar Terms")
        case .kind: return String(localized: "Noun, Verb or Harf")
        case .gender: return String(localized: "Masculine or Feminine")
        case .number: return String(localized: "One, Two or Many")
        case .caseName: return String(localized: "Name the Case")
        case .cause: return String(localized: "What Changed the Ending")
        case .nounEnding: return String(localized: "Noun Endings")
        case .verbEnding: return String(localized: "Verb Endings")
        }
    }

    var caption: String {
        switch self {
        case .recall: return String(localized: "The lessons' own questions, answered from the lesson")
        case .job: return String(localized: "See an ayah with one word highlighted, and name the job it does")
        case .spot: return String(localized: "See an ayah, tap the word that does the job")
        case .word: return String(localized: "See a word from a lesson, choose what it means")
        case .term: return String(localized: "The Arabic term, and what it means")
        case .kind: return String(localized: "See a word in its ayah, and say which of the three kinds it is")
        case .gender: return String(localized: "See a noun in its ayah, and say whether it is masculine or feminine")
        case .number: return String(localized: "See a noun in its ayah, and say whether it is one, two, or three or more")
        case .caseName: return String(localized: "See a noun in its ayah, and name its case from its last mark")
        case .cause: return String(localized: "Inna, kaana, a harf or the word\u{2019}s own job: say what gave it its ending")
        case .nounEnding: return String(localized: "Ḍammah, fatḥah or kasrah, with tanwīn or without")
        case .verbEnding: return String(localized: "Ḍammah, fatḥah or sukūn, and the nūn that stays or drops")
        }
    }

    var systemImage: String {
        switch self {
        case .recall: return "target"
        case .job: return "tag"
        case .spot: return "text.magnifyingglass"
        case .word: return "text.quote"
        case .term: return "character.textbox.ar"
        case .kind: return "square.stack.3d.up"
        case .gender: return "person.2"
        case .number: return "number"
        case .caseName: return "textformat.size"
        case .cause: return "bolt"
        case .nounEnding: return "tag"
        case .verbEnding: return "arrow.triangle.branch"
        }
    }

    /// The word on the drill's plate in Grammar Practice.
    var specimen: String {
        switch self {
        case .recall: return "سُؤَال"
        case .job: return "فَاعِل"
        case .spot: return "ءَايَة"
        case .word: return "كِتَاب"
        case .term: return "إِعۡرَاب"
        case .kind: return "حَرۡف"
        case .gender: return "مُؤَنَّث"
        case .number: return "جَمۡع"
        case .caseName: return "مَرۡفُوع"
        case .cause: return "إِنَّ"
        case .nounEnding: return "ٱسۡمٌ"
        case .verbEnding: return "يَفۡعَلُ"
        }
    }

    /// What the hint chip offers: the lesson in a line, the meaning, or how the word is read.
    var hintTitle: String {
        switch self {
        case .recall: return String(localized: "Hint: Show the Lesson in a Line")
        case .job, .spot, .term, .kind, .gender, .number, .caseName, .cause, .nounEnding, .verbEnding: return String(localized: "Hint: Show the Meaning")
        case .word: return String(localized: "Hint: Show the Reading")
        }
    }
}

// MARK: - Jobs

extension GrammarRole {
    /// The job as a question names it: the subject of kaana and of inna are subjects, their predicates
    /// predicates, as the cards call them.
    var testJob: GrammarRole {
        switch self {
        case .kaanaNoun, .innaNoun: return .subject
        case .kaanaPredicate, .innaPredicate: return .predicate
        default: return self
        }
    }

    /// The job's name on an answer. The cards' own, but where the card leans on the block beside it
    /// ("Second noun") the name says of what.
    var testName: String {
        switch self {
        case .majroor: return String(localized: "Noun after a harf of jarr", comment: "Grammar Test answer")
        case .muDaaf: return String(localized: "First noun of an iDaafah", comment: "Grammar Test answer")
        case .muDaafIlayhi: return String(localized: "Second noun of an iDaafah", comment: "Grammar Test answer")
        default: return english
        }
    }

    /// The wrong answers for a word doing this job: only jobs the word cannot also be said to do. A word
    /// can carry two at once (the first noun of an idaafah is also the doer or the object, a predicate can
    /// be a whole verb), and scholars parse some words two ways, so a job that could be argued for is never
    /// offered. Written by hand against every part the lessons mark; GrammarTestTests holds each list to at
    /// least three. Empty: the job is never asked by name (a verb gives itself away).
    var testRivals: [GrammarRole] {
        switch self {
        case .subject, .kaanaNoun, .innaNoun: return [.doer, .object, .predicate, .majroor]
        case .predicate, .kaanaPredicate, .innaPredicate: return [.subject, .doer, .object, .standInDoer]
        case .verb: return []
        case .doer: return [.object, .predicate, .subject, .standInDoer, .majroor, .harf, .verb]
        case .standInDoer: return [.object, .subject, .predicate, .doer]
        case .object: return [.doer, .subject, .predicate, .standInDoer, .majroor]
        case .harf: return [.verb, .subject, .doer, .object, .predicate]
        case .majroor: return [.subject, .doer, .object, .predicate]
        case .muDaaf: return [.muDaafIlayhi, .verb, .standInDoer]
        case .muDaafIlayhi: return [.subject, .doer, .object, .predicate, .majroor]
        case .adjective: return [.subject, .doer, .object, .muDaafIlayhi]
        case .haal: return [.tamyeez, .doer, .object, .subject]
        case .tamyeez: return [.predicate, .adjective, .subject, .majroor]
        case .absoluteObject: return [.reasonObject, .timePlaceObject, .haal, .doer]
        case .reasonObject: return [.timePlaceObject, .adjective, .doer, .subject]
        case .timePlaceObject: return [.reasonObject, .tamyeez, .adjective, .doer]
        case .withObject: return [.adjective, .doer, .subject, .predicate]
        case .excepted: return [.object, .majroor, .verb, .muDaafIlayhi]
        case .exceptedFrom: return [.excepted, .harf, .predicate, .majroor]
        case .condition: return [.answer, .object, .harf, .subject]
        case .answer: return [.condition, .object, .harf, .subject]
        }
    }

    /// The chapter from which a rival may be offered, where the course names it late: doer against subject,
    /// and the stand-in doer, are told apart in The Sentence.
    static func testRivalIsFair(_ rival: GrammarRole, for job: GrammarRole, chapter: GrammarChapter) -> Bool {
        let sentence = GrammarChapter.sentence.rawValue
        if rival == .standInDoer { return chapter.rawValue >= sentence }
        if rival == .subject, job == .doer { return chapter.rawValue >= sentence }
        return true
    }

    /// Whether one word could be said to do both jobs, so neither can be marked wrong when the other is
    /// asked for (Find the Word).
    static func testOverlap(_ a: GrammarRole, _ b: GrammarRole) -> Bool {
        let a = a.testJob, b = b.testJob
        func either(_ one: GrammarRole, _ others: Set<GrammarRole>) -> Bool {
            (a == one && others.contains(b)) || (b == one && others.contains(a))
        }
        return either(.verb, [.condition, .answer, .exceptedFrom, .predicate, .haal, .adjective])
            || either(.harf, [.predicate, .majroor, .standInDoer, .adjective, .answer])
            || either(.excepted, [.subject, .predicate, .doer, .object])
            || either(.exceptedFrom, [.doer, .subject, .object])
            || either(.adjective, [.predicate])
            || either(.standInDoer, [.majroor])
            || either(.muDaaf, Set(allCases).subtracting([.muDaaf, .muDaafIlayhi, .verb, .harf]))
    }
}

// MARK: - Questions

struct GrammarTestChoice: Identifiable, Hashable {
    let id: Int
    let text: String
    let isArabic: Bool
    /// What an Arabic answer is called, small under it: "ḍammah with tanwīn".
    var note: String? = nil
}

struct GrammarTestQuestion: Identifiable {
    let id = UUID()
    let tier: GrammarTestTier
    let skill: GrammarTestSkill
    let topic: ArabicGrammarTopic
    /// What the review list keeps, and what rebuilds the question: "<topic>|<skill>|<n>".
    let sourceKey: String
    /// What is asked, in words.
    let ask: String
    /// The Arabic over the question, in pieces so `job` can colour one. Empty when the words are the
    /// whole question.
    let prompt: [GrammarPart]
    /// Whether the Arabic is the Quran's, set in its own face.
    let isQuran: Bool
    /// Multiple choice. Empty for `spot`.
    let choices: [GrammarTestChoice]
    let answer: Int
    /// `spot`: the words on offer, in reading order, and the ones that are right.
    var words: [String] = []
    var rightWords: Set<Int> = []
    /// Why, said after the answer; a lesson's job marks are drawn in their colours.
    let explain: String
    /// The lesson's own card of the ayah, shown with the answer: every part named.
    let example: GrammarExample?
    let hint: String?

    var isAnswerable: Bool { skill == .spot ? !rightWords.isEmpty : choices.indices.contains(answer) }

    /// The right answer in words, for the list of misses.
    var answerText: String {
        skill == .spot ? rightWords.sorted().map { words[$0] }.joined(separator: " ")
            : choices.indices.contains(answer) ? choices[answer].text + (choices[answer].note.map { " (\($0))" } ?? "") : ""
    }

    var promptText: String { prompt.map(\.text).joined(separator: " ") }
}

// MARK: - Sources

/// What one lesson offers each skill, indexed so a question's source can be named and found again.
struct GrammarTestSources {
    let topic: ArabicGrammarTopic
    let summary: String
    let checks: [GrammarCheck]
    let examples: [GrammarExample]
    /// Example and part: a part with a job that can be asked by name.
    let jobs: [(example: Int, part: Int)]
    /// Example and job: an example with a word to find and at least two that are not it.
    let spots: [(example: Int, job: GrammarRole)]
    /// The lesson's word lists, as pairs of a word and what it says, and each word that can be asked.
    let lists: [[(word: GrammarWord, says: String)]]
    let words: [(list: Int, row: Int)]
    let terms: [GrammarTerm]

    func count(_ skill: GrammarTestSkill) -> Int {
        switch skill {
        case .recall: return checks.count
        case .job: return jobs.count
        case .spot: return spots.count
        case .word: return words.count
        case .term: return terms.count
        case .kind, .gender, .number, .caseName, .cause: return GrammarWordFacts.facts(topic, skill).count
        // Not a lesson's: their words are any of the Quran's (`GrammarEndingDrill.words`).
        case .nounEnding, .verbEnding: return 0
        }
    }

    init(topic: ArabicGrammarTopic, lesson: GrammarLesson) {
        self.topic = topic
        summary = GrammarMarkup.plain(lesson.summary)
        checks = lesson.steps.map(\.check).filter { $0.choices.indices.contains($0.answer) }
        terms = lesson.terms

        var examples: [GrammarExample] = []
        var lists: [[(word: GrammarWord, says: String)]] = []
        for step in lesson.steps {
            for item in step.items {
                switch item {
                case .example(let example): examples.append(example)
                case .words(let list): lists.append(list.map { ($0, Self.says($0.english)) })
                case .figure(.pair(let first, let second)): examples += [first.example, second.example]
                case .text, .figure: break
                }
            }
        }
        self.examples = examples
        self.lists = lists

        jobs = examples.enumerated().flatMap { index, example in
            example.parts.enumerated().compactMap { part, piece in
                (piece.role?.testRivals.count ?? 0) >= 3 ? (index, part) : nil
            }
        }
        spots = examples.enumerated().flatMap { index, example in
            Self.findable(in: example).map { (index, $0) }
        }
        words = lists.enumerated().flatMap { index, list in
            list.indices.compactMap { row in Self.rivals(of: row, in: list).count >= 2 ? (index, row) : nil }
        }
    }

    /// What a word's row says, without the ayahs it points to ("Who? (2:255)").
    static func says(_ english: String) -> String {
        GrammarMarkup.plain(english)
            .replacingOccurrences(of: "\\s*\\([0-9:, ]+\\)$", with: "", options: .regularExpression)
    }

    /// The other rows of a list that cannot be right for this one: one saying the same thing, or the same
    /// thing with more ("When?" beside "When? Asked of something great"), is left out.
    static func rivals(of row: Int, in list: [(word: GrammarWord, says: String)]) -> [String] {
        func core(_ text: String) -> String { text.lowercased().trimmingCharacters(in: .punctuationCharacters) }
        let mine = list[row], right = core(mine.says)
        var seen: Set<String> = []
        return list.compactMap { other in
            let text = core(other.says)
            guard other.word.arabic != mine.word.arabic, !text.isEmpty,
                  !text.hasPrefix(right), !right.hasPrefix(text), seen.insert(text).inserted else { return nil }
            return other.says
        }
    }

    /// The jobs Find the Word can ask of an example. Only its labelled parts are on offer (a word the step
    /// is not about may do the same job unlabelled), so it needs three of them, one right and two wrong, and
    /// none of the wrong ones may be arguable.
    static func findable(in example: GrammarExample) -> [GrammarRole] {
        let labelled = example.parts.filter { $0.role != nil }
        guard labelled.count >= 3 else { return [] }
        var out: [GrammarRole] = []
        for part in labelled {
            guard let job = part.role?.testJob, !out.contains(job) else { continue }
            let others = labelled.filter { $0.role?.testJob != job }
            guard others.count >= 2,
                  !others.contains(where: { GrammarRole.testOverlap($0.role ?? job, job) }) else { continue }
            // A phrase or a clause can hold a verb or a harf of its own.
            if job == .verb || job == .harf, others.contains(where: { $0.text.contains(" ") }) { continue }
            out.append(job)
        }
        return out
    }

    /// Every lesson's sources, read once: the course is code, and it does not change while the app runs.
    static let all: [ArabicGrammarTopic: GrammarTestSources] = {
        var out: [ArabicGrammarTopic: GrammarTestSources] = [:]
        for topic in ArabicGrammarTopic.lessons {
            if let lesson = topic.lesson { out[topic] = GrammarTestSources(topic: topic, lesson: lesson) }
        }
        return out
    }()

    /// The jobs a piece of an ayah is given anywhere in the course, by its reference and its letters: a
    /// lesson can take the same words from another side (rabbi, an adjective and a first noun).
    static let jobsByPlace: [String: Set<GrammarRole>] = {
        var out: [String: Set<GrammarRole>] = [:]
        for sources in all.values {
            for example in sources.examples {
                for part in example.parts {
                    guard let job = part.role?.testJob else { continue }
                    out[place(example, part), default: []].insert(job)
                }
            }
        }
        return out
    }()

    static func place(_ example: GrammarExample, _ part: GrammarPart) -> String {
        "\(example.reference ?? "made")|\(part.text)"
    }
}

// MARK: - Factory

/// Builds rounds. Everything random goes through `generator`, so a test can replay a round.
struct GrammarTestFactory {
    var generator: RandomNumberGenerator = SystemRandomNumberGenerator()
    let tiers: [GrammarTestTier]

    init(tiers: [GrammarTestTier] = GrammarTestTier.all) {
        self.tiers = tiers
    }

    private func supports(_ topic: ArabicGrammarTopic, _ skill: GrammarTestSkill) -> Bool {
        (GrammarTestSources.all[topic]?.count(skill) ?? 0) > 0
    }

    /// The skills a tier can ask: what any of its lessons offers.
    func skills(for tier: GrammarTestTier) -> [GrammarTestSkill] {
        GrammarTestSkill.lessonDrills.filter { skill in tier.topics.contains { supports($0, skill) } }
    }

    /// Whether a drill has anything to ask from a chapter: a word drill takes its words from any chapter's ayahs.
    private func drills(_ skill: GrammarTestSkill, from tier: GrammarTestTier) -> Bool {
        skill.isWordDrill ? tier.topics.contains { supports($0, skill) } : skills(for: tier).contains(skill)
    }

    // MARK: Rounds

    /// A scored round: the tier's skills in turn, no source asked twice, the lessons spread out.
    mutating func round(for tier: GrammarTestTier, length: Int = 10, only skill: GrammarTestSkill? = nil) -> [GrammarTestQuestion] {
        var skills = self.skills(for: tier)
        if let skill { skills = skills.contains(skill) ? [skill] : [] }
        var out: [GrammarTestQuestion] = []
        var used: Set<String> = []
        var asked: [ArabicGrammarTopic: Int] = [:]
        var turn = Int.random(in: 0..<max(skills.count, 1), using: &generator)
        while out.count < length, !skills.isEmpty {
            let chosen = skills[turn % skills.count]
            // The lessons that can ask this, least asked first, ties broken at random.
            let able = shuffled(tier.topics.filter { supports($0, chosen) }).sorted { asked[$0, default: 0] < asked[$1, default: 0] }
            if let question = firstQuestion(from: able, in: tier, skill: chosen, avoiding: used) {
                used.insert(question.sourceKey)
                asked[question.topic, default: 0] += 1
                out.append(question)
                turn += 1
            } else {
                // Every source of this skill is spent: the turn goes on without it.
                skills.removeAll { $0 == chosen }
            }
        }
        return out
    }

    /// Find My Level: two questions a tier, up the ladder. The caller stops at the first miss.
    mutating func placementPair(for tier: GrammarTestTier) -> [GrammarTestQuestion] {
        var out: [GrammarTestQuestion] = []
        var used: Set<String> = []
        for skill in [GrammarTestSkill.recall, .job, .term, .word].filter(skills(for: tier).contains) where out.count < 2 {
            guard let question = firstQuestion(from: shuffled(tier.topics), in: tier, skill: skill, avoiding: used) else { continue }
            used.insert(question.sourceKey)
            out.append(question)
        }
        return out
    }

    /// A mixed review across every tier in `tiers`.
    mutating func review(of tiers: [GrammarTestTier], length: Int = 20) -> [GrammarTestQuestion] {
        var out: [GrammarTestQuestion] = []
        var used: Set<String> = []
        var guardrail = 0
        while out.count < length, !tiers.isEmpty, guardrail < length * 6 {
            guardrail += 1
            let tier = tiers[Int.random(in: tiers.indices, using: &generator)]
            guard let skill = shuffled(skills(for: tier)).first,
                  let question = firstQuestion(from: shuffled(tier.topics), in: tier, skill: skill, avoiding: used) else { continue }
            used.insert(question.sourceKey)
            out.append(question)
        }
        return out
    }

    /// One skill over the whole course (Grammar Practice): each question from the chapter asked least so
    /// far, so ten questions are not one chapter ten times.
    mutating func drill(_ skill: GrammarTestSkill, length: Int = 10) -> [GrammarTestQuestion] {
        if skill.isEndingDrill { return endingDrill(skill, length: length) }
        var out: [GrammarTestQuestion] = []
        var used: Set<String> = []
        var asked: [GrammarTestTier: Int] = [:]
        var able = tiers.filter { drills(skill, from: $0) }
        while out.count < length, !able.isEmpty {
            guard let tier = shuffled(able).min(by: { asked[$0, default: 0] < asked[$1, default: 0] }) else { break }
            if let question = firstQuestion(from: shuffled(tier.topics), in: tier, skill: skill, avoiding: used) {
                used.insert(question.sourceKey)
                asked[tier, default: 0] += 1
                out.append(question)
            } else {
                // The chapter has nothing new left to ask.
                able.removeAll { $0 == tier }
            }
        }
        return out
    }

    /// The missed questions asked again, each once, their wrong answers dealt afresh.
    mutating func review(ofMissed keys: [(key: String, tier: String)], length: Int = 15) -> [GrammarTestQuestion] {
        var out: [GrammarTestQuestion] = []
        for (key, tierID) in shuffled(keys) where out.count < length {
            guard let tier = tiers.first(where: { $0.id == tierID }), let source = Self.source(key, in: tier),
                  let question = build(source.topic, in: tier, skill: source.skill, index: source.index) else { continue }
            out.append(question)
        }
        return out
    }

    // MARK: One question

    /// The first of `topics` with something new to ask by `skill`, from a source picked at random.
    private mutating func firstQuestion(from topics: [ArabicGrammarTopic], in tier: GrammarTestTier, skill: GrammarTestSkill,
                                        avoiding used: Set<String>) -> GrammarTestQuestion? {
        for topic in topics {
            let count = GrammarTestSources.all[topic]?.count(skill) ?? 0
            for index in shuffled(Array(0..<count)) where !used.contains(Self.sourceKey(topic, skill, index)) {
                if let question = build(topic, in: tier, skill: skill, index: index) { return question }
            }
        }
        return nil
    }

    static func sourceKey(_ topic: ArabicGrammarTopic, _ skill: GrammarTestSkill, _ index: Int) -> String {
        "\(topic.rawValue)|\(skill.rawValue)|\(index)"
    }

    /// The source a key names, nil when the course has no such lesson or question any more.
    static func source(_ key: String, in tier: GrammarTestTier) -> (topic: ArabicGrammarTopic, skill: GrammarTestSkill, index: Int)? {
        let parts = key.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 3, let topic = ArabicGrammarTopic(rawValue: parts[0]), tier.topics.contains(topic),
              let skill = GrammarTestSkill(rawValue: parts[1]), let index = Int(parts[2]), index >= 0 else { return nil }
        if skill.isEndingDrill {
            guard let item = GrammarEndingDrill.location(packed: index).flatMap(GrammarEndingDrill.item(at:)), item.ending.lesson == topic,
                  GrammarEndingDrill.kind(item.ending)?.skill == skill else { return nil }
            return (topic, skill, index)
        }
        guard index < GrammarTestSources.all[topic]?.count(skill) ?? 0 else { return nil }
        return (topic, skill, index)
    }

    mutating func build(_ topic: ArabicGrammarTopic, in tier: GrammarTestTier, skill: GrammarTestSkill, index: Int) -> GrammarTestQuestion? {
        if skill.isEndingDrill { return GrammarEndingDrill.location(packed: index).flatMap { buildEnding(skill, at: $0) } }
        guard let sources = GrammarTestSources.all[topic], index < sources.count(skill) else { return nil }
        let key = Self.sourceKey(topic, skill, index)
        switch skill {
        case .recall:
            let check = sources.checks[index]
            let order = shuffled(Array(check.choices.indices))
            let choices = order.enumerated().map { slot, original in
                GrammarTestChoice(id: slot, text: GrammarMarkup.plain(check.choices[original]), isArabic: Self.isArabicOnly(check.choices[original]))
            }
            return GrammarTestQuestion(
                tier: tier, skill: skill, topic: topic, sourceKey: key, ask: GrammarMarkup.plain(check.prompt),
                prompt: check.arabic.map { [.plain($0)] } ?? [], isQuran: check.reference != nil,
                choices: choices, answer: order.firstIndex(of: check.answer) ?? 0, explain: check.explain,
                example: check.arabic.flatMap { arabic in sources.examples.first { $0.arabic == arabic && $0.reference == check.reference } },
                hint: sources.summary)

        case .job:
            let source = sources.jobs[index]
            let example = sources.examples[source.example]
            guard let job = example.parts[source.part].role?.testJob else { return nil }
            let elsewhere = GrammarTestSources.jobsByPlace[GrammarTestSources.place(example, example.parts[source.part])] ?? []
            let rivals = job.testRivals.filter {
                !elsewhere.contains($0) && GrammarRole.testRivalIsFair($0, for: job, chapter: tier.chapter)
            }
            // The jobs the ayah's other words do are the ones worth telling apart: they come first.
            let near = Set(example.parts.compactMap { $0.role?.testJob })
            let wrong = Array((shuffled(rivals.filter(near.contains)) + shuffled(rivals.filter { !near.contains($0) })).prefix(3))
            guard wrong.count == 3 else { return nil }
            let (choices, answer) = arrange(right: job.testName, wrong: wrong.map(\.testName))
            // One part coloured, the rest plain: the jobs' own colours would answer it.
            let prompt = example.parts.enumerated().map { $0.offset == source.part ? GrammarPart.focus($0.element.text) : .plain($0.element.text) }
            return GrammarTestQuestion(
                tier: tier, skill: skill, topic: topic, sourceKey: key,
                ask: example.parts[source.part].text.contains(" ") ? String(localized: "What is the job of the highlighted words?")
                    : String(localized: "What is the job of the highlighted word?"),
                prompt: prompt, isQuran: example.reference != nil, choices: choices, answer: answer, explain: "",
                example: example, hint: GrammarMarkup.plain(example.translation))

        case .spot:
            let source = sources.spots[index]
            let example = sources.examples[source.example]
            let labelled = example.parts.filter { $0.role != nil }
            return GrammarTestQuestion(
                tier: tier, skill: skill, topic: topic, sourceKey: key,
                ask: String(localized: "Tap the word with this job: \(source.job.testName)"),
                prompt: example.parts.map { .plain($0.text) }, isQuran: example.reference != nil, choices: [], answer: 0,
                words: labelled.map(\.text),
                rightWords: Set(labelled.indices.filter { labelled[$0].role?.testJob == source.job }), explain: "",
                example: example, hint: GrammarMarkup.plain(example.translation))

        case .word:
            let source = sources.words[index]
            let list = sources.lists[source.list], row = list[source.row]
            let wrong = Array(shuffled(GrammarTestSources.rivals(of: source.row, in: list)).prefix(3))
            guard wrong.count >= 2 else { return nil }
            let (choices, answer) = arrange(right: row.says, wrong: wrong)
            return GrammarTestQuestion(
                tier: tier, skill: skill, topic: topic, sourceKey: key, ask: String(localized: "What does this mean?"),
                prompt: [.plain(row.word.arabic)], isQuran: false, choices: choices, answer: answer, explain: row.says,
                example: nil, hint: row.word.reading)

        case .term:
            let term = sources.terms[index]
            var seen: Set<String> = [term.english]
            // The lesson's own terms, then the chapter's, then the course's.
            let lesson = shuffled(sources.terms)
            let chapter = shuffled(tier.topics.flatMap { GrammarTestSources.all[$0]?.terms ?? [] })
            let course = shuffled(tiers.flatMap(\.topics).flatMap { GrammarTestSources.all[$0]?.terms ?? [] })
            let wrong = Array((lesson + chapter + course).map(\.english).filter { seen.insert($0).inserted }.prefix(3))
            guard wrong.count == 3 else { return nil }
            let (choices, answer) = arrange(right: term.english, wrong: wrong)
            return GrammarTestQuestion(
                tier: tier, skill: skill, topic: topic, sourceKey: key, ask: String(localized: "What does this term mean?"),
                prompt: [.plain(term.arabic)], isQuran: false, choices: choices, answer: answer,
                explain: "\(term.english) (\(term.reading)): \(term.gloss)", example: nil, hint: term.gloss)

        case .kind, .gender, .number, .caseName, .cause:
            return buildWord(topic, in: tier, skill: skill, index: index, sources: sources, key: key)

        case .nounEnding, .verbEnding:
            return nil
        }
    }

    // MARK: Plumbing

    static func isArabicOnly(_ text: String) -> Bool {
        text.containsArabicScript && !text.contains { $0.isASCII && $0.isLetter }
    }

    mutating func arrange(right: String, wrong: [String]) -> ([GrammarTestChoice], Int) {
        let order = shuffled([right] + wrong)
        return (order.enumerated().map { GrammarTestChoice(id: $0.offset, text: $0.element, isArabic: false) }, order.firstIndex(of: right) ?? 0)
    }

    mutating func shuffled<T>(_ values: [T]) -> [T] {
        values.shuffled(using: &generator)
    }
}

// MARK: - Progress

/// What the learner has done on each chapter: the kit's ladder store with the Grammar Test's keys.
final class GrammarTestProgress: StudyLadderProgress {
    static let shared = GrammarTestProgress(key: "grammarTestProgress", placementKey: "grammarTestPlacement",
                                            missedKey: "grammarTestMissed", speedKey: "grammarTestSpeedBest")

    /// Where a whole-course drill keeps its best round, under an id no chapter has.
    static let drillID = "every-chapter"

    private static let ids = GrammarTestTier.all.map(\.id)

    func record(for tier: GrammarTestTier) -> StudyRecord { record(id: tier.id) }

    var passedCount: Int { passedCount(in: Self.ids) }
    var masteredCount: Int { masteredCount(in: Self.ids) }
    var nextTier: GrammarTestTier? { nextID(in: Self.ids).flatMap(GrammarTestTier.tier(id:)) }

    /// The best round of a drill, out of a hundred; nil before the first.
    func drillBest(_ skill: GrammarTestSkill) -> Int? { record(id: Self.drillID).skillBest[skill.rawValue] }

    /// The missed questions the course can still ask, newest first.
    var reviewable: [StudyMissedItem] { missed.filter(Self.canAsk) }

    /// Forgets the missed questions an update took away: nothing could answer them right.
    func forgetUnreachable() {
        if !missed.isEmpty { forgetMissed { !Self.canAsk($0) } }
    }

    private static func canAsk(_ item: StudyMissedItem) -> Bool {
        // A word drill reads the Quran's text: until that is in, its missed questions are kept, not judged.
        let skill = item.id.split(separator: "|").dropFirst().first.flatMap { GrammarTestSkill(rawValue: String($0)) }
        if skill?.isWordDrill == true, skill != .cause, !GrammarWordFacts.isReady { return true }
        if skill?.isEndingDrill == true, !GrammarEndingDrill.isReady { return true }
        return GrammarTestTier.tier(id: item.tier).flatMap { GrammarTestFactory.source(item.id, in: $0) } != nil
    }

    #if DEBUG
    func debugSeed(passed count: Int) { debugSeed(passed: count, in: Self.ids) }
    #endif
}
#endif
