import XCTest
import SwiftUI
@testable import iPhone

/// The grammar course's lesson model (Grammar Course Plan, Task 1): one colour per job, the
/// `{role|words}` translation markup, and how a part is painted (a job's colour outranks the red name
/// of Allah inside its block; an ending takes the full colour and the rest of its word a softer one).
final class GrammarLessonModelTests: XCTestCase {

    func testSpecColours() {
        XCTAssertEqual(GrammarRole.subject.tone, .blue); XCTAssertEqual(GrammarRole.predicate.tone, .orange)
        XCTAssertEqual(GrammarRole.verb.tone, .purple); XCTAssertEqual(GrammarRole.doer.tone, .teal)
        XCTAssertEqual(GrammarRole.object.tone, .pink); XCTAssertEqual(GrammarRole.harf.tone, .gray)
        XCTAssertEqual(GrammarRole.majroor.tone, .indigo); XCTAssertEqual(GrammarRole.muDaafIlayhi.tone, .indigo)
        XCTAssertEqual(GrammarRole.muDaaf.tone, .brown); XCTAssertEqual(GrammarRole.adjective.tone, .mint)
        XCTAssertEqual(GrammarRole.haal.tone, .cyan); XCTAssertEqual(GrammarRole.innaNoun.tone, .blue)
    }

    func testEveryRoleHasItsNames() {
        for r in GrammarRole.allCases {
            XCTAssertFalse(r.english.isEmpty || r.arabic.isEmpty || r.reading.isEmpty, "\(r)")
        }
    }

    /// Search and Ask AI read a lesson as plain words: no `{role|words}` mark survives in any passage,
    /// including the check explains, Why lines and Remember lines, which carry marks too.
    func testLessonTextForSearchHasNoMarks() {
        for topic in ArabicGrammarTopic.lessons {
            guard let lesson = topic.lesson else { continue }
            for section in lesson.aiArticle.sections {
                XCTAssertFalse(section.text.contains("{") || section.text.contains("}"),
                               "\(topic) \(section.heading): \(section.text.prefix(120))")
            }
        }
    }

    func testMarkupRuns() {
        let runs = GrammarMarkup.runs("{subject|Allah} is {predicate|the Eternal Refuge}.")
        XCTAssertEqual(runs.map(\.text), ["Allah", " is ", "the Eternal Refuge", "."])
        XCTAssertEqual(runs.map(\.role), [.subject, nil, .predicate, nil])
        XCTAssertEqual(GrammarMarkup.plain("{subject|Allah} is {predicate|the Eternal Refuge}."), "Allah is the Eternal Refuge.")
    }

    /// A translator who drops or breaks the marks still gets a readable line: no braces, nothing lost.
    func testBrokenMarkupReadsAsPlainText() {
        XCTAssertEqual(GrammarMarkup.runs("{nobody|Allah} is One").map(\.text).joined(), "Allah is One")
        XCTAssertEqual(GrammarMarkup.plain("{subject|Allah is One"), "Allah is One")
        XCTAssertFalse(GrammarMarkup.plain("{subject|Allah is One").contains("{"))
    }

    func testJobColourOutranksAllahRed() {
        let inBlock = GrammarPaint.part(.job("ٱللَّهُ", .subject), highlightAllah: true)
        XCTAssertTrue(inBlock.runs.allSatisfy { $0.foregroundColor == GrammarRole.subject.color })
        // The plain part keeps Highlight Allah's own colour (whatever `Text.islamHighlighted` paints).
        let plain = GrammarPaint.part(.plain("وَٱللَّهُ"), highlightAllah: true)
        let expected = Text.islamHighlighted("وَٱللَّهُ", highlightAllah: true)
        XCTAssertEqual(plain.runs.map(\.foregroundColor), expected?.runs.map(\.foregroundColor))
        XCTAssertTrue(plain.runs.contains { $0.foregroundColor != nil })
    }

    func testEndingIsAWholeLetterSuffix() {
        let painted = GrammarPaint.part(.job("ٱلصَّمَدُ", .predicate, ending: "دُ"), highlightAllah: false)
        XCTAssertEqual(painted.runs.count, 2)
        XCTAssertEqual(painted.runs.last?.foregroundColor, GrammarRole.predicate.color)
    }

    /// A word whose point is its shape (a sign, a root, a pattern) and not a job: a block in the accent,
    /// its ending full colour like a job's, and the name of Allah inside it in the accent too.
    func testFocusPartTakesTheAccentWithNoJob() {
        let part = GrammarPart.focus("أَحَدٌ", ending: "دٌ")
        XCTAssertNil(part.role)
        XCTAssertTrue(part.focus)
        let painted = GrammarPaint.part(part, highlightAllah: false, focus: .green)
        XCTAssertEqual(painted.runs.count, 2)
        XCTAssertEqual(painted.runs.last?.foregroundColor, .green)
        let allah = GrammarPaint.part(.focus("ٱللَّهُ"), highlightAllah: true, focus: .green)
        XCTAssertTrue(allah.runs.allSatisfy { $0.foregroundColor == .green })
        XCTAssertFalse(GrammarPart.plain("فِي").focus)
    }

    func testExampleReadsItsReference() {
        let e = GrammarExample.quran(arabic: "ٱللَّهُ ٱلصَّمَدُ", reference: "112:2",
            parts: [.job("ٱللَّهُ", .subject), .job("ٱلصَّمَدُ", .predicate)], translation: "x", reading: "x")
        XCTAssertEqual(e.surah, 112); XCTAssertEqual(e.ayah, 2)
    }

    /// A step's row is keyed by its search anchor: `scrollTo` reaches a row inside a ForEach only by
    /// the ForEach's own id, so a search hit in step 5 lands there instead of leaving the page at the top.
    func testStepRowIsKeyedByItsSearchAnchor() {
        XCTAssertEqual(GrammarLessonView.stepRowID(.verbForms, 5),
                       ArticleHeader.anchorID(GrammarLesson.anchor(.verbForms, "step5")))
        XCTAssertNotEqual(GrammarLessonView.stepRowID(.verbForms, 5), GrammarLessonView.stepRowID(.weakVerbs, 5))
    }

    /// A word block wider than the card wraps onto more lines and the run grows to hold them, instead
    /// of keeping one line's height and cutting the Quran words off (large Arabic text, Dynamic Type).
    @MainActor
    func testABlockWiderThanTheLineWrapsInsteadOfClipping() {
        let long = String(repeating: "word ", count: 40)
        let run = WrappingHStack(spacing: 8, lineSpacing: 12, alignment: .center) {
            Text(marked: long).font(.body)
        }
        let oneLine = UIHostingController(rootView: Text("word").font(.body))
            .sizeThatFits(in: CGSize(width: 120, height: CGFloat.greatestFiniteMagnitude)).height
        let wrapped = UIHostingController(rootView: run)
            .sizeThatFits(in: CGSize(width: 120, height: CGFloat.greatestFiniteMagnitude)).height
        XCTAssertGreaterThan(wrapped, oneLine * 5, "40 words at 120 points need many lines")
    }
}
