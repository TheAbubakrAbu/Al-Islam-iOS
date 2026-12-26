import XCTest
@testable import iPhone

/// Arabic with Quranic marks inside English prose (`QuranicInline`, Globals.swift): only the runs that
/// carry a mark the system face cannot draw are found, a phrase stays one run, and plain Arabic is left
/// to the system face.
final class QuranicInlineTests: XCTestCase {
    private func found(_ text: String) -> [String] {
        let string = text as NSString
        return QuranicInline.ranges(in: text).map { string.substring(with: $0) }
    }

    func testFindsTheMarkedWordInsideEnglish() {
        XCTAssertEqual(found("like the “al-” of ٱلۡحَمۡدُ. The mushafs"), ["ٱلۡحَمۡدُ"])
    }

    func testAPhraseIsOneRun() {
        XCTAssertEqual(found("the dot after a fatha: صِرَٰطَ اَ۬لذِينَ, over the alef"), ["صِرَٰطَ اَ۬لذِينَ"])
    }

    func testPlainArabicIsLeftAlone() {
        XCTAssertEqual(found("the rasm (رَسم), carries every reading"), [])
        XCTAssertEqual(found("Jumuah (جُمُعَة) comes from the root"), [])
    }

    func testEachMarkedRunSeparately() {
        XCTAssertEqual(found("يُؤۡمِنُونَ is read yūminūn, not رَسم, and مَجۡر۪ىٰهَا once"), ["يُؤۡمِنُونَ", "مَجۡر۪ىٰهَا"])
    }

    /// Arabic and Urdu prose: the Quran's words take the mushaf's face and the sentence round them does not
    /// (2026-12-24: one ٱلۡ took every word up to the full stop with it).
    func testProseInArabicScriptKeepsItsOwnFace() {
        func found(_ text: String) -> [String] {
            QuranicInline.ranges(in: text, prose: true).map { (text as NSString).substring(with: $0) }
        }
        XCTAssertEqual(found("في الكلمات التي أولها ٱلۡحَمۡدُ، ثم غيرها"), ["ٱلۡحَمۡدُ"])
        XCTAssertEqual(found("قال تعالى هُدٗى مِّن رَّبِّهِمۡ في صفحة ١٤"), ["هُدٗى مِّن رَّبِّهِمۡ"])
        XCTAssertEqual(found("خَبِيثَةٍ ٱجۡتُثَّتۡ کو پڑھا جاتا ہے"), ["خَبِيثَةٍ ٱجۡتُثَّتۡ"])
        XCTAssertEqual(found("یہ بعینہٖ وہی لفظ ہے"), [], "an Urdu word with a sign of its own")
        XCTAssertEqual(found("الكلمة جُمُعَة من الجمع"), [])
    }

    func testAnOpenTanweenUnderTheLetterIsAMark() {
        XCTAssertEqual(found("the ending of عَظِيمٖ is open"), ["عَظِيمٖ"])
    }

    func testRangesAreUTF16() {
        // an emoji (two UTF-16 units) before the run must not shift it
        let text = "🙂 then ٱلۡحَمۡدُ"
        let range = QuranicInline.ranges(in: text).first
        XCTAssertEqual(range.map { (text as NSString).substring(with: $0) }, "ٱلۡحَمۡدُ")
    }
}
