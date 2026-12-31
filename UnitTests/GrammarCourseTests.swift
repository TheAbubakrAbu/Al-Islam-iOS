import XCTest
@testable import iPhone

/// Every example in every lesson that has data, for the content-wide checks below.
enum GrammarCourseFixtures {
    static var allExamples: [GrammarExample] {
        ArabicGrammarTopic.lessons.compactMap(\.lesson).flatMap { lesson in
            lesson.steps.flatMap { step in
                step.items.flatMap { item -> [GrammarExample] in
                    if case .example(let example) = item { return [example] }
                    if case .figure(.pair(let first, let second)) = item { return [first.example, second.example] }
                    return []
                }
            } + lesson.idea.flatMap { block -> [GrammarExample] in
                if case .figure(.pair(let first, let second)) = block { return [first.example, second.example] }
                return []
            }
        }
    }
}

/// The grammar course (Docs/Product/Grammar Course Design.md): 8 chapters, 37 lessons in teaching
/// order, every old page id still opening its lesson, progress saved, and every lesson's content held
/// to the rules a reader relies on (its parts rebuild its quote, splits never break a joined word,
/// each term taught once).
final class GrammarCourseTests: XCTestCase {

    func testCourseShape() {
        XCTAssertEqual(GrammarChapter.allCases.count, 8)
        XCTAssertEqual(ArabicGrammarTopic.lessons.count, 37)
        XCTAssertEqual(GrammarChapter.allCases.map { $0.topics.count }, [4, 7, 3, 2, 7, 6, 6, 2])
        XCTAssertEqual(ArabicGrammarTopic.lessons.first, .overview); XCTAssertEqual(ArabicGrammarTopic.lessons.last, .inNumbers)
        XCTAssertNil(ArabicGrammarTopic.terms.chapter)
        XCTAssertEqual(ArabicGrammarTopic.nominal.number, 24)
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

    /// The old pages are gone, so a lesson with no data would open to nothing.
    func testEveryLessonHasData() {
        for topic in ArabicGrammarTopic.lessons { XCTAssertNotNil(topic.lesson, "\(topic) has no lesson") }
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

    /// Every term the old Grammar Terms page listed (copied here 2026-12-13, before the page was rebuilt
    /// from the lessons) is taught by a lesson: by the same Arabic, by a fuller name that holds it
    /// (فِعۡلٌ مَاضٍ for مَاضٍ), or, for the four cases, by the word for a noun in that case (مَرۡفُوع for
    /// رَفۡع), which is how the lessons name them. Marks, tanween and al are not compared.
    func testEveryGlossaryTermIsTaught() {
        let old = ["كَلِمَةٌ", "كَلَامٌ", "ٱسۡمٌ", "فِعۡلٌ", "حَرۡفٌ", "جَذۡرٌ",
                   "وَزۡنٌ", "ضَمِيرٌ", "ٱسۡمُ إِشَارَةٍ", "ٱسۡمٌ مَوۡصُولٌ", "صِلَةٌ", "مَعۡرِفَةٌ",
                   "نَكِرَةٌ", "مُذَكَّرٌ", "مُؤَنَّثٌ", "مُفۡرَدٌ", "ٱلۡمُثَنَّىٰ", "جَمۡعٌ",
                   "جَمۡعُ تَكۡسِيرٍ", "ٱلۡمَمۡنُوعُ مِنَ ٱلصَّرۡفِ", "ٱلۡأَسۡمَاءُ ٱلۡخَمۡسَةُ", "مَصۡدَرٌ", "ٱسۡمُ فَاعِلٍ", "ٱسۡمُ مَفۡعُولٍ",
                   "مَاضٍ", "مُضَارِعٌ", "أَمۡرٌ", "مُجَرَّدٌ", "مَزِيدٌ", "صَحِيحٌ",
                   "مُعۡتَلٌّ", "ٱلۡأَفۡعَالُ ٱلۡخَمۡسَةُ", "جُمۡلَةٌ ٱسۡمِيَّةٌ", "جُمۡلَةٌ فِعۡلِيَّةٌ", "شِبۡهُ جُمۡلَةٍ", "مُبۡتَدَأٌ",
                   "خَبَرٌ", "فَاعِلٌ", "نَائِبُ ٱلۡفَاعِلِ", "مَفۡعُولٌ بِهِ", "مَفۡعُولٌ مُطۡلَقٌ", "مَفۡعُولٌ لِأَجۡلِهِ",
                   "مَفۡعُولٌ فِيهِ", "مَفۡعُولٌ مَعَهُ", "حَالٌ", "تَمۡيِيزٌ", "ٱلۡمُسۡتَثۡنَىٰ", "إِضَافَةٌ",
                   "مُضَافٌ", "مُضَافٌ إِلَيۡهِ", "نَعۡتٌ", "مَنۡعُوتٌ", "بَدَلٌ", "عَطۡفٌ",
                   "تَوۡكِيدٌ", "شَرۡطٌ", "جَوَابُ ٱلشَّرۡطِ", "إِعۡرَابٌ", "مُعۡرَبٌ", "مَبۡنِيٌّ",
                   "رَفۡعٌ", "نَصۡبٌ", "جَرٌّ", "جَزۡمٌ", "تَنۡوِينٌ"]
        XCTAssertEqual(old.count, 65)
        let caseNames = ["رفع": "مرفوع", "نصب": "منصوب", "جر": "مجرور", "جزم": "مجزوم"]
        func bare(_ s: String) -> [String] {
            var plain = String.UnicodeScalarView()
            for u in s.unicodeScalars where !((0x064B...0x065F).contains(u.value) || u.value == 0x0670 || (0x06D6...0x06ED).contains(u.value)) {
                plain.append(u.value == 0x0671 ? "\u{0627}" : u)
            }
            return String(plain).split(separator: " ").map { $0.hasPrefix("ال") && $0.count > 3 ? String($0.dropFirst(2)) : String($0) }
        }
        let taught = ArabicGrammarTopic.allTerms.map { bare($0.term.arabic) }
        let missing = old.filter { term in
            let words = bare(term)
            let key = caseNames[words.joined(separator: " ")].map { [$0] } ?? words
            return !taught.contains { $0 == key || Set(key).isSubset(of: Set($0)) }
        }
        XCTAssertEqual(missing, [], "taught by no lesson")
    }

    /// A lesson's table: a cell under every column, and an ending that is really the end of its word (a
    /// wrong one would tint nothing).
    func testTablesAreWhole() {
        var tables: [(ArabicGrammarTopic, GrammarTable)] = []
        for topic in ArabicGrammarTopic.lessons {
            guard let lesson = topic.lesson else { continue }
            for case .figure(.table(let table)) in lesson.idea { tables.append((topic, table)) }
            for step in lesson.steps { for case .figure(.table(let table)) in step.items { tables.append((topic, table)) } }
        }
        XCTAssertGreaterThanOrEqual(tables.count, 9)
        for (topic, table) in tables {
            XCTAssertFalse(table.rows.isEmpty, "\(topic)")
            for row in table.rows {
                XCTAssertEqual(row.cells.count, table.columns.count, "\(topic): \(row.label)")
                for case .arabic(let word, _, let ending?) in row.cells {
                    XCTAssertTrue(Array(word).suffix(Array(ending).count).elementsEqual(Array(ending)), "\(topic): \(word)")
                }
            }
        }
    }

    /// The letters lit in a row of forms: what is not ف ع ل, a root letter that is doubled, never the yaa a
    /// present verb opens on.
    func testLitLetters() {
        func lit(_ text: String, _ lights: GrammarLights) -> [String] {
            lights.ranges(in: text).map { String(String(text[$0]).unicodeScalars.prefix(1)) }
        }
        XCTAssertEqual(lit("فَعَلَ  يَفۡعَلُ", .added), [])
        XCTAssertEqual(lit("فَعَّلَ", .added), ["ع"])
        XCTAssertEqual(lit("ٱسۡتَفۡعَلَ", .added), ["ٱ", "س", "ت"])
        XCTAssertEqual(lit("ذِكۡر", .added), [], "a word that is no pattern on ف ع ل")
        XCTAssertEqual(lit("أَبُو  أَبَا  أَبِي", .last), ["و", "ا", "ي"])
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
}
