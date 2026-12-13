import XCTest
@testable import iPhone

/// Every example in every lesson that has data, for the content-wide checks below.
enum GrammarCourseFixtures {
    static var allExamples: [GrammarExample] {
        ArabicGrammarTopic.lessons.compactMap(\.lesson).flatMap { lesson in
            lesson.steps.flatMap { step in
                step.items.compactMap { item -> GrammarExample? in
                    if case .example(let example) = item { return example }
                    return nil
                }
            }
        }
    }
}

/// The grammar course (Docs/Product/Grammar Course Design.md): 8 chapters, 35 lessons in teaching
/// order, every old page id still opening its lesson, progress saved, and every lesson's content held
/// to the rules a reader relies on (its parts rebuild its quote, splits never break a joined word,
/// each term taught once).
final class GrammarCourseTests: XCTestCase {

    func testCourseShape() {
        XCTAssertEqual(GrammarChapter.allCases.count, 8)
        XCTAssertEqual(ArabicGrammarTopic.lessons.count, 35)
        XCTAssertEqual(GrammarChapter.allCases.map { $0.topics.count }, [4, 7, 3, 2, 6, 6, 5, 2])
        XCTAssertEqual(ArabicGrammarTopic.lessons.first, .overview); XCTAssertEqual(ArabicGrammarTopic.lessons.last, .inNumbers)
        XCTAssertNil(ArabicGrammarTopic.terms.chapter)
        XCTAssertEqual(ArabicGrammarTopic.nominal.number, 23)
    }

    /// A shared `grammar=basics` link, a saved reminder or favorite holding an old id, a page id.
    func testEveryOldIDOpensALesson() {
        let old = ["overview","basics","wordKinds","roots","pronouns","harf","noun","gender","plurals","definite","fiveNouns",
                   "diptotes","pointing","derived","verb","verbForms","weakVerbs","moods","nominal","verbal","kaana","inna",
                   "idaafah","adjectives","objects","haalTamyeez","exception","negation","conditional","faatiha","inNumbers","terms"]
        for id in old { XCTAssertNotNil(ArabicGrammarTopic.named(id), id) }
        XCTAssertEqual(ArabicGrammarTopic.named("basics"), .endings)
        XCTAssertEqual(ArabicGrammarTopic(linkKey: "BASICS"), .endings)
        XCTAssertEqual(ArabicGrammarTopic.topic(pageID: "Grammar-basics"), .endings)
        XCTAssertEqual(ArabicGrammarTopic.named("verb-forms"), .verbForms)
    }

    func testNeighboursAndContinue() {
        XCTAssertNil(ArabicGrammarTopic.overview.neighbors.previous)
        XCTAssertEqual(ArabicGrammarTopic.endings.neighbors.next, .gender)
        XCTAssertNil(ArabicGrammarTopic.inNumbers.neighbors.next)
        XCTAssertEqual(ArabicGrammarTopic.continueLesson(done: []), .overview)
        XCTAssertEqual(ArabicGrammarTopic.continueLesson(done: ["overview", "wordKinds"]), .roots)
        XCTAssertNil(ArabicGrammarTopic.continueLesson(done: Set(ArabicGrammarTopic.lessons.map(\.rawValue))))
    }

    func testProgressIsSaved() {
        let p = GrammarLessonProgress.shared; let was = p.isDone("roots")
        p.toggle("roots"); XCTAssertNotEqual(p.isDone("roots"), was)
        XCTAssertEqual(UserDefaults.standard.stringArray(forKey: "grammarLessonsDone")?.contains("roots"), !was)
        p.toggle("roots")
    }

    func testLessonsThatExistAreWellFormed() {
        let order = ArabicGrammarTopic.lessons
        var taught = Set<String>()
        for topic in order {
            guard let l = topic.lesson else { continue }
            XCTAssertEqual(l.topic, topic)
            for b in l.buildsOn { XCTAssertLessThan(order.firstIndex(of: b)!, order.firstIndex(of: topic)!, "\(topic) builds on later \(b)") }
            for t in l.alsoUsed { XCTAssertTrue(taught.contains(t), "\(topic) uses \(t) before it is taught") }
            XCTAssertFalse(l.steps.isEmpty, "\(topic)"); XCTAssertTrue((3...4).contains(l.remember.count), "\(topic)")
            for s in l.steps {
                XCTAssertGreaterThanOrEqual(s.check.choices.count, 2)
                XCTAssertTrue(s.check.choices.indices.contains(s.check.answer), s.title)
                XCTAssertEqual(Set(s.check.choices).count, s.check.choices.count, s.title)
            }
            for t in l.terms { XCTAssertTrue(taught.insert(t.id).inserted, "term \(t.id) taught twice") }
        }
    }

    // Every example in every lesson that has data. They pass with no lessons and then guard every chapter.
    func testPartsRebuildTheQuote() {
        for e in GrammarCourseFixtures.allExamples {
            XCTAssertFalse(e.parts.contains { $0.text.isEmpty }, e.arabic)
            XCTAssertEqual(e.parts.map(\.text).joined().filter { $0 != " " }, e.arabic.filter { $0 != " " }, e.arabic)
            for p in e.parts { if let end = p.ending { XCTAssertTrue(Array(p.text).suffix(Array(end).count).elementsEqual(Array(end)), p.text) } }
        }
    }

    /// Separate blocks break the letter shapes of a joined word (لِ + لَّهِ): a part may end inside a
    /// word only after a letter that never joins forward.
    func testSplitsFallBetweenLetterShapes() {
        let nonJoining: Set<Unicode.Scalar> = ["\u{0621}","\u{0622}","\u{0623}","\u{0624}","\u{0625}","\u{0627}","\u{0629}","\u{062F}","\u{0630}","\u{0631}","\u{0632}","\u{0648}","\u{0671}"]
        let isMark: (Unicode.Scalar) -> Bool = { (0x064B...0x065F).contains($0.value) || $0.value == 0x0670 || (0x06D6...0x06ED).contains($0.value) }
        for e in GrammarCourseFixtures.allExamples {
            var rest = Substring(e.arabic)
            var previous: GrammarPart?
            for part in e.parts {
                let afterSpace = rest.first == " "
                rest = rest.drop(while: { $0 == " " })
                if let previous, !afterSpace, let last = previous.text.unicodeScalars.last(where: { !isMark($0) }) {
                    XCTAssertTrue(nonJoining.contains(last), "\(e.arabic): split after \(previous.text) breaks the letter shapes")
                }
                rest = rest.dropFirst(part.text.count)
                previous = part
            }
        }
    }

    /// The course page's Ask AI reads the whole course: every lesson's title and caption in its chapter,
    /// and the text of every lesson that is written.
    func testCourseAIArticleReadsTheWholeCourse() {
        let article = ArabicGrammarTopic.courseAIArticle()
        XCTAssertEqual(article.id, "Grammar-course")
        let text = article.sections.map { $0.heading + "\n" + $0.text }.joined(separator: "\n")
        for topic in ArabicGrammarTopic.lessons { XCTAssertTrue(text.contains(topic.title), topic.title) }
        for chapter in GrammarChapter.allCases { XCTAssertTrue(text.contains(chapter.title), chapter.title) }
        for lesson in ArabicGrammarTopic.lessons.compactMap(\.lesson) {
            XCTAssertTrue(text.contains(lesson.steps[0].title), "\(lesson.topic): its steps")
        }
    }
}
