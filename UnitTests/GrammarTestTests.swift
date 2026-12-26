import XCTest
@testable import iPhone

/// The Grammar Test's question factory over the course (`GrammarTestFactory`), and Grammar Foundations'
/// pages. A question must never mark a right answer wrong, so every question every lesson can build is
/// built here and held to that: one right answer, no wrong one that says the same or could be argued for.
@MainActor
final class GrammarTestTests: XCTestCase {

    private struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return state
        }
    }

    private func factory(seed: UInt64) -> GrammarTestFactory {
        var factory = GrammarTestFactory()
        factory.generator = Seeded(state: seed)
        return factory
    }

    private func check(_ question: GrammarTestQuestion, line: UInt = #line) {
        let context = question.sourceKey
        XCTAssertTrue(question.isAnswerable, context, line: line)
        XCTAssertFalse(question.ask.isEmpty, context, line: line)
        XCTAssertFalse(question.answerText.isEmpty, context, line: line)
        if question.skill == .spot {
            XCTAssertGreaterThanOrEqual(question.words.count - question.rightWords.count, 2, "nothing wrong to tap: \(context)", line: line)
            return
        }
        XCTAssertEqual(Set(question.choices.map { $0.text.lowercased() }).count, question.choices.count, "choices repeat: \(context)", line: line)
        // Masculine or feminine has two answers.
        if question.skill != .recall, question.skill != .gender { XCTAssertGreaterThanOrEqual(question.choices.count, 3, context, line: line) }
        for choice in question.choices { XCTAssertFalse(choice.text.contains("{") || choice.text.isEmpty, context, line: line) }
    }

    /// The word drills read the Quran's text.
    override func setUp() async throws {
        await QuranData.shared.waitUntilLoaded()
    }

    /// The word drills ask only where the word shows the answer itself (GrammarWordDrills.swift).
    func testWordDrillsAgreeWithTheWord() {
        XCTAssertTrue(GrammarWordFacts.isReady)
        // The reader, on words whose answer is plain.
        XCTAssertEqual(GrammarWordReader.lastVowel("كِتَابًا"), "a", "the alif only seats the tanween")
        XCTAssertEqual(GrammarWordReader.lastVowel("رَسُولٞ"), "u")
        XCTAssertEqual(GrammarWordReader.lastVowel("ٱلۡبَيۡتِ"), "i")
        XCTAssertNil(GrammarWordReader.lastVowel("ٱلدُّنۡيَا"), "a long vowel hides the case")
        XCTAssertNil(GrammarWordReader.lastVowel("مُوسَىٰ"))
        XCTAssertEqual(GrammarWordReader.skeleton("ٱلۡأَرۡضَ"), "الارض")
        XCTAssertEqual(GrammarWordReader.skeleton("سَبِيلٗا"), "سبيل", "the tanween's seat is not a letter of the word")
        XCTAssertTrue(GrammarWordReader.showsANounInTheUCase("غَفُورٞ"))
        XCTAssertTrue(GrammarWordReader.showsANounInTheUCase("ٱلۡبَيۡتُ"))
        XCTAssertFalse(GrammarWordReader.showsANounInTheUCase("يُحِبُّ"), "a verb is not left in the u-case by inna")
        XCTAssertFalse(GrammarWordReader.showsANounInTheUCase("ٱلۡبَيۡتَ"))

        var counts: [String: Int] = [:]
        for tier in GrammarTestTier.all {
            for topic in tier.topics {
                guard let sources = GrammarTestSources.all[topic] else { continue }
                for skill in GrammarTestSkill.wordDrills {
                    for fact in GrammarWordFacts.facts(topic, skill) {
                        counts["\(skill.rawValue).\(fact.answer)", default: 0] += 1
                        let example = sources.examples[fact.example]
                        if skill == .cause {
                            let part = example.parts[fact.place]
                            let cause = part.role.flatMap(GrammarEndingCause.init)
                            XCTAssertEqual(cause?.rawValue, fact.answer, part.text)
                            // A lesson points at the ending that changed; the two left alone are read off the word.
                            if cause?.leavesTheWordAlone == true {
                                XCTAssertTrue(GrammarWordReader.showsANounInTheUCase(part.text), part.text)
                            } else {
                                XCTAssertNotNil(part.ending, part.text)
                            }
                            continue
                        }
                        let word = example.arabic.split(separator: " ").map(String.init)[fact.place]
                        let letters = GrammarWordReader.skeleton(word)
                        switch skill {
                        case .caseName:
                            XCTAssertEqual(GrammarWordCase(rawValue: fact.answer)?.vowel, GrammarWordReader.lastVowel(word), word)
                        case .gender where fact.answer == GrammarWordGender.masculine.rawValue:
                            XCTAssertFalse(letters.hasSuffix("ة"), word)
                        case .gender where fact.roundTaa:
                            XCTAssertTrue(letters.hasSuffix("ة"), word)
                        default: break
                        }
                    }
                }
            }
        }
        print("GRAMMAR WORD DRILLS", counts.map { "\($0.key) \($0.value)" }.sorted().joined(separator: ", "))
        // No answer is the safe guess: every answer of a drill has words of its own (the dual is rare in the lessons).
        for key in ["kind.ism", "kind.fil", "kind.harf", "gender.masculine", "gender.feminine", "number.one", "number.many",
                    "case.raf", "case.nasb", "case.jarr"] {
            XCTAssertGreaterThanOrEqual(counts[key] ?? 0, 30, key)
        }
        XCTAssertGreaterThanOrEqual(counts["number.two"] ?? 0, 5)
        for cause in GrammarEndingCause.allCases { XCTAssertGreaterThanOrEqual(counts["cause.\(cause.rawValue)"] ?? 0, 2, cause.rawValue) }
        // A chapter's own test never asks a word drill.
        let factory = GrammarTestFactory()
        for tier in GrammarTestTier.all { XCTAssertFalse(factory.skills(for: tier).contains(where: \.isWordDrill)) }
    }

    /// Every source of every lesson builds a sound question.
    func testEverySourceBuildsAQuestion() {
        var built: [GrammarTestSkill: Int] = [:]
        for tier in GrammarTestTier.all {
            for topic in tier.topics {
                let sources = GrammarTestSources.all[topic]
                XCTAssertNotNil(sources, topic.rawValue)
                for skill in GrammarTestSkill.allCases {
                    for index in 0..<(sources?.count(skill) ?? 0) {
                        var factory = factory(seed: 7)
                        guard let question = factory.build(topic, in: tier, skill: skill, index: index) else {
                            XCTFail("\(GrammarTestFactory.sourceKey(topic, skill, index)) builds nothing")
                            continue
                        }
                        check(question)
                        built[skill, default: 0] += 1
                        let source = GrammarTestFactory.source(question.sourceKey, in: tier)
                        XCTAssertEqual(source?.topic, topic)
                        XCTAssertEqual(source?.index, index)
                    }
                }
            }
        }
        print("GRAMMAR TEST SOURCES", built.map { "\($0.key.rawValue) \($0.value)" }.sorted().joined(separator: ", "))
        for skill in GrammarTestSkill.allCases { XCTAssertGreaterThanOrEqual(built[skill] ?? 0, 30, skill.rawValue) }
    }

    func testTheCourseChecksKeepTheirAnswers() {
        for tier in GrammarTestTier.all {
            for topic in tier.topics {
                for (index, check) in (GrammarTestSources.all[topic]?.checks ?? []).enumerated() {
                    var factory = factory(seed: UInt64(index + 3))
                    let question = factory.build(topic, in: tier, skill: .recall, index: index)
                    XCTAssertEqual(question?.answerText, GrammarMarkup.plain(check.choices[check.answer]), "\(topic.rawValue) \(index)")
                }
            }
        }
    }

    /// The rivals of a job are other jobs by name, enough of them in every chapter, and never one the same
    /// ayah gives the word somewhere else in the course.
    func testAJobsRivalsAreAlwaysWrong() {
        for role in GrammarRole.allCases where !role.testRivals.isEmpty {
            XCTAssertGreaterThanOrEqual(role.testRivals.count, 3, role.rawValue)
            XCTAssertEqual(Set(role.testRivals.map(\.testName)).count, role.testRivals.count, role.rawValue)
            XCTAssertFalse(role.testRivals.map(\.testName).contains(role.testJob.testName), role.rawValue)
        }
        for tier in GrammarTestTier.all {
            for topic in tier.topics {
                guard let sources = GrammarTestSources.all[topic] else { continue }
                for (index, source) in sources.jobs.enumerated() {
                    let example = sources.examples[source.example], part = example.parts[source.part]
                    let given = GrammarTestSources.jobsByPlace[GrammarTestSources.place(example, part)] ?? []
                    for seed in UInt64(1)...5 {
                        var factory = factory(seed: seed)
                        guard let question = factory.build(topic, in: tier, skill: .job, index: index) else { continue }
                        XCTAssertEqual(question.answerText, part.role?.testJob.testName, question.sourceKey)
                        let others = Set(question.choices.map(\.text)).subtracting([question.answerText])
                        XCTAssertTrue(others.isDisjoint(with: given.map(\.testName)), "\(part.text) \(question.sourceKey)")
                    }
                }
            }
        }
    }

    /// The right words of Find the Word are the parts the lesson gives that job, and nothing else on offer
    /// could be argued to do it.
    func testFindTheWordMarksEveryRightWord() {
        for tier in GrammarTestTier.all {
            for topic in tier.topics {
                guard let sources = GrammarTestSources.all[topic] else { continue }
                for (index, source) in sources.spots.enumerated() {
                    var factory = factory(seed: 1)
                    guard let question = factory.build(topic, in: tier, skill: .spot, index: index) else { continue }
                    let labelled = sources.examples[source.example].parts.filter { $0.role != nil }
                    XCTAssertEqual(question.words, labelled.map(\.text))
                    for (place, part) in labelled.enumerated() {
                        XCTAssertEqual(question.rightWords.contains(place), part.role?.testJob == source.job, question.sourceKey)
                        if part.role?.testJob != source.job, let role = part.role {
                            XCTAssertFalse(GrammarRole.testOverlap(role, source.job), "\(part.text) \(question.sourceKey)")
                        }
                    }
                }
            }
        }
    }

    func testRoundsAndDrillsAndPlacement() {
        XCTAssertEqual(GrammarTestTier.all.count, 8)
        for tier in GrammarTestTier.all {
            var factory = factory(seed: 11)
            let round = factory.round(for: tier)
            XCTAssertEqual(round.count, 10, "chapter \(tier.id)")
            XCTAssertEqual(Set(round.map(\.sourceKey)).count, 10, "chapter \(tier.id) asks a source twice")
            XCTAssertGreaterThanOrEqual(Set(round.map(\.skill)).count, 3, "chapter \(tier.id)")
            XCTAssertEqual(factory.placementPair(for: tier).count, 2, "chapter \(tier.id)")
        }
        for skill in GrammarTestSkill.allCases {
            var factory = factory(seed: 5)
            let drill = factory.drill(skill)
            XCTAssertEqual(drill.count, 10, skill.rawValue)
            XCTAssertTrue(drill.allSatisfy { $0.skill == skill })
            XCTAssertEqual(Set(drill.map(\.sourceKey)).count, 10, skill.rawValue)
            XCTAssertGreaterThanOrEqual(Set(drill.map(\.tier.id)).count, 4, "\(skill.rawValue) stays in one chapter")
        }
        var factory = factory(seed: 9)
        XCTAssertEqual(factory.review(of: GrammarTestTier.all).count, 20)
    }

    func testAMissedQuestionComesBack() throws {
        var factory = factory(seed: 2)
        let missed = factory.round(for: GrammarTestTier.all[5]).prefix(4).map { (key: $0.sourceKey, tier: $0.tier.id) }
        let again = factory.review(ofMissed: missed)
        XCTAssertEqual(Set(again.map(\.sourceKey)), Set(missed.map(\.key)))
        XCTAssertNil(GrammarTestFactory.source("nominal|recall|999", in: GrammarTestTier.all[5]))
        XCTAssertNil(GrammarTestFactory.source("gone|recall|0", in: GrammarTestTier.all[5]))
    }

    // MARK: Grammar Foundations

    /// Every page names ayahs its lessons really quote, sends the reader to lessons, and keeps to the shape
    /// that lets it be shown: one sentence, one picture, a few ayahs.
    func testEveryFoundationPageIsWhole() {
        XCTAssertEqual(GrammarFoundation.allCases.count, 13)
        for topic in GrammarFoundation.allCases {
            let page = topic.content.page
            XCTAssertEqual(page.examples.count, page.ayahs.count, "\(topic.rawValue) names an ayah its lesson does not quote")
            XCTAssertTrue((2...4).contains(page.examples.count), topic.rawValue)
            XCTAssertTrue((2...4).contains(page.idea.count), topic.rawValue)
            XCTAssertFalse(page.lessons.isEmpty, topic.rawValue)
            for text in page.idea + page.remember {
                XCTAssertFalse(GrammarMarkup.plain(text).contains("{"), topic.rawValue)
                XCTAssertFalse(GrammarMarkup.plain(text).contains("|"), topic.rawValue)
            }
            if case .pair(let first, let second) = page.picture {
                for example in [first.example, second.example] {
                    let joined = example.parts.map(\.text).joined().filter { !$0.isWhitespace }
                    XCTAssertEqual(joined, example.arabic.filter { !$0.isWhitespace }, topic.rawValue)
                }
            }
        }
    }
}
