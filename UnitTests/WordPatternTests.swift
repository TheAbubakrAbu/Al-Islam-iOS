import XCTest
@testable import iPhone

/// The word card's pattern (wazn): `WordPattern.derive` on words cut as the grammar pack cuts them,
/// checked by hand against the classical rules (2026-12-13).
final class WordPatternTests: XCTestCase {

    private func pattern(_ stem: String, _ suffix: String, _ root: String, _ tag: String, _ features: [String], _ lemma: String) -> String? {
        WordPattern.derive(stem: stem, suffix: suffix, root: root, tag: tag, features: features, lemma: lemma)?.patternText
    }

    func testClassicalPatterns() {
        // آخِرَة on فَاعِلَة, its ءَا a root hamza and an added alif
        XCTAssertEqual(pattern("أٓخِرَةِ", "", "ء خ ر", "N", ["FS", "GEN"], "آخِر"), "فَاعِلَةِ")
        // قَالَ: the و written as ا keeps its place
        XCTAssertEqual(pattern("قَالَ", "", "ق و ل", "V", ["PERF", "3MS"], "قَالَ"), "فَعَلَ")
        // يَقُولُ: the vowel moved onto ق goes back
        XCTAssertEqual(pattern("يَقُولُ", "", "ق و ل", "V", ["IMPF", "3MS"], "قَالَ"), "يَفۡعُلُ")
        // قُلۡنَا: the و dropped, so ع drops
        XCTAssertEqual(pattern("قُلۡ", "نَا", "ق و ل", "V", ["PERF", "1P"], "قَالَ"), "فُلۡنَا")
        // يَعِدُ: a dropped first root letter
        XCTAssertEqual(pattern("يَعِدُ", "كُمُ", "و ع د", "V", ["IMPF", "3MS"], "وَعَدَ"), "يَعِلُكُمُ")
        // رَبّ: the two ب weighed as two
        XCTAssertEqual(pattern("رَبِّ", "", "ر ب ب", "N", ["M", "GEN"], "رَبّ"), "فَعۡلِ")
        // ٱتَّخَذَ: the root's hamza merged into Form VIII's ت
        XCTAssertEqual(pattern("ٱتَّخَذَ", "", "ء خ ذ", "V", ["PERF", "(VIII)", "3MS"], "اتَّخَذَ"), "ٱفۡتَعَلَ")
        // مِيزَان: و written as ي
        XCTAssertEqual(pattern("مِيزَانَ", "", "و ز ن", "N", ["M", "ACC"], "مِيزَان"), "مِفۡعَالَ")
        // يُقِيمُونَ: Form IV, the moved vowel back
        XCTAssertEqual(pattern("يُقِيمُ", "ونَ", "ق و م", "V", ["IMPF", "(IV)", "3MP"], "أَقَامَ"), "يُفۡعِلُونَ")
        // ٱصۡطَبِرۡ: Form VIII's ت written ط
        XCTAssertEqual(pattern("ٱصۡطَبِرۡ", "", "ص ب ر", "V", ["IMPV", "(VIII)", "2MS"], "اصْطَبِرْ"), "ٱفۡتَعِلۡ")
        // مَرۡجُوّ: مَفۡعُول with its و merged
        XCTAssertEqual(pattern("مَرۡجُوّٗا", "", "ر ج و", "N", ["PASS", "PCPL", "M", "INDEF", "ACC"], "مَرْجُوّ"), "مَفۡعُولًا")
        // زِلۡزَال: a four-letter root
        XCTAssertEqual(pattern("زِلۡزَالٗا", "", "ز ل ز ل", "N", ["M", "INDEF", "ACC"], "زِلْزَال"), "فِعۡلَالًا")
        // وَلِيّ: فَعِيل with the root ي merged
        XCTAssertEqual(pattern("وَلِيّٞ", "", "و ل ي", "N", ["M", "INDEF", "NOM"], ""), "فَعِيلٌ")
        // مَأۡوَىٰهُ: a final alif takes the case vowel before the pronoun
        XCTAssertEqual(pattern("مَأۡوَىٰ", "هُ", "ء و ي", "N", ["M", "NOM"], "مَأْوَىٰ"), "مَفۡعَلُهُ")
    }

    func testUncertainWordsGetNoPattern() {
        // ٱللَّه: never weighed
        XCTAssertNil(pattern("ٱللَّهِ", "", "ء ل ه", "PN", ["GEN"], "اللَّه"))
        // قِيلَ: a hollow passive hides its vowel
        XCTAssertNil(pattern("قِيلَ", "", "ق و ل", "V", ["PERF", "PASS", "3MS"], "قَالَ"))
        // يَوۡمَئِذٍ: two words written as one
        XCTAssertNil(pattern("يَوۡمَئِذٍ", "", "ي و م", "T", [], "يَوْمَئِذ"))
    }

    func testRootLettersAreMarkedInBoth() {
        let p = WordPattern.derive(stem: "أٓخِرَةِ", suffix: "", root: "ء خ ر", tag: "N", features: ["FS", "GEN"], lemma: "آخِر")
        XCTAssertEqual(p?.word.compactMap(\.root), [0, 1, 2])
        XCTAssertEqual(p?.pattern.compactMap(\.root), [0, 1, 2])
        // The added alif and taa marbuutah are nobody's root letter.
        XCTAssertEqual(p?.word.filter { $0.root == nil }.count, 2)
    }

    func testNotesSayWhatChanged() {
        let said = WordPattern.derive(stem: "قَالَ", suffix: "", root: "ق و ل", tag: "V", features: ["PERF", "3MS"], lemma: "قَالَ")
        XCTAssertEqual(said?.notes, [.changed(radical: "و", written: "ا")])
        let say = WordPattern.derive(stem: "قُلۡ", suffix: "", root: "ق و ل", tag: "V", features: ["IMPV", "2MS"], lemma: "قَالَ")
        XCTAssertEqual(say?.notes, [.dropped(radical: "و", patternLetter: "ع")])
    }
}
