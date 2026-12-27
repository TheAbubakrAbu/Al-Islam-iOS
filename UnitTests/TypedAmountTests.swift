import XCTest
@testable import iPhone

/// `TypedAmount.parse`, behind the zakah, zakat al-fitr and inheritance calculators.
final class TypedAmountTests: XCTestCase {

    private func assertParses(_ text: String, _ expected: Double, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(TypedAmount.parse(text), expected, accuracy: 0.000_001, text, file: file, line: line)
    }

    /// A11: Arabic-Indic and Persian digits read as numbers, not as zero.
    func testEasternDigits() {
        assertParses("\u{0661}\u{0662}\u{0663}\u{0664}\u{0665}", 12345)   // ١٢٣٤٥
        assertParses("\u{06F1}\u{06F0}\u{06F0}\u{06F0}", 1000)              // ۱۰۰۰
        assertParses("\u{0660}", 0)
    }

    /// The digits the app's other keyboards type (Bangla, Hindi, Tamil, Malayalam): they counted as 0.
    func testTheOtherLanguagesDigits() {
        for zero: UInt32 in [0x09E6, 0x0966, 0x0BE6, 0x0D66] {
            let typed = [5, 0, 7, 9].map { String(UnicodeScalar(zero + $0)!) }.joined()
            assertParses(typed, 5079)
            XCTAssertEqual("2:\(typed)a".normalizingArabicIndicDigitsToWestern, "2:5079a")
        }
        // A fraction, a circled number and ordinary letters are not digits to fold.
        XCTAssertEqual("½ ③ ثلاثة 7".normalizingArabicIndicDigitsToWestern, "½ ③ ثلاثة 7")
    }

    /// A11: the Arabic decimal and thousands marks (U+066B, U+066C) and the Arabic comma.
    func testArabicSeparators() {
        assertParses("\u{0663}\u{066B}\u{0665}", 3.5)                                                  // ٣٫٥
        assertParses("\u{0661}\u{066C}\u{0662}\u{0663}\u{0664}\u{066B}\u{0665}\u{0666}", 1234.56)     // ١٬٢٣٤٫٥٦
        assertParses("1\u{066C}234\u{066B}56", 1234.56)
    }

    /// A11: both separators present: the last one is the decimal point, in either convention.
    func testBothConventions() {
        assertParses("1.234,56", 1234.56)
        assertParses("1,234.56", 1234.56)
        assertParses("12.345.678,9", 12_345_678.9)
        assertParses("12,345,678.9", 12_345_678.9)
    }

    /// A11: a repeated lone separator is grouping.
    func testRepeatedSeparatorIsGrouping() {
        assertParses("1.000.000", 1_000_000)
        assertParses("12,345,678", 12_345_678)
    }

    /// A11: currency symbols, codes and spaces are ignored.
    func testSymbolsAndSpaces() {
        assertParses("$ 2,500.00", 2500)
        assertParses("2,500.00 SAR", 2500)
        assertParses("  750  ", 750)
    }

    /// A11: nothing numeric is zero, never a crash or NaN.
    func testNonNumericIsZero() {
        assertParses("", 0)
        assertParses("abc", 0)
        assertParses(".", 0)
        assertParses(",,", 0)
    }

    /// A11: the guide's probe cases as the simulator's en_US locale reads them ("2,500" is grouping there).
    func testGuideProbeCasesInAPointDecimalLocale() throws {
        let locale = Locale.autoupdatingCurrent
        guard locale.decimalSeparator == ".", locale.groupingSeparator == "," else {
            throw XCTSkip("locale \(locale.identifier) does not use a point decimal and comma grouping")
        }
        assertParses("\u{0661}\u{0662}\u{0663}\u{0664}\u{0665}", 12345)
        assertParses("1.234,56", 1234.56)
        assertParses("1,234.56", 1234.56)
        assertParses("\u{0663}\u{066B}\u{0665}", 3.5)
        assertParses("$ 2,500", 2500)
        assertParses("\u{06F1}\u{06F0}\u{06F0}\u{06F0}", 1000)
        assertParses("1.5", 1.5)
        assertParses("1,234", 1234)
    }

    /// "12,000" was 12 on a phone set to Saudi Arabia, Egypt or Iran; the Arabic marks say which they are.
    func testArabicMarksAreNeverGuessed() {
        assertParses("\u{0661}\u{0662}\u{066C}\u{0660}\u{0660}\u{0660}", 12_000)   // ١٢٬٠٠٠
        assertParses("12,000", 12_000)
        assertParses("1,234\u{066B}5", 1234.5)
    }

    /// What 4.6.2 saved under names nothing reads any more reaches today's fields, once, and never over a
    /// figure typed since (2026-12-26).
    func testOldZakahFiguresAreCarriedOver() throws {
        let name = "zakah-carry-over-tests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.removePersistentDomain(forName: name)

        defaults.set("4500", forKey: "zakahGoldSilver")
        defaults.set("3000", forKey: "zakahInvestments")
        defaults.set("560", forKey: "zakahNisab")
        XCTAssertTrue(ZakahCalculatorView.carryOverOldFigures(in: defaults))
        XCTAssertEqual(defaults.string(forKey: "zakahGold"), "4500")
        XCTAssertEqual(defaults.string(forKey: "zakahTradeShares"), "3000")
        XCTAssertEqual(defaults.string(forKey: "zakahNisabBasis"), "custom")
        XCTAssertNil(defaults.object(forKey: "zakahGoldSilver"))
        XCTAssertNil(defaults.object(forKey: "zakahInvestments"))

        defaults.set("1", forKey: "zakahGoldSilver")
        defaults.set("2", forKey: "zakahInvestments")
        defaults.set("silver", forKey: "zakahNisabBasis")
        XCTAssertFalse(ZakahCalculatorView.carryOverOldFigures(in: defaults))
        XCTAssertEqual(defaults.string(forKey: "zakahGold"), "4500")
        XCTAssertEqual(defaults.string(forKey: "zakahTradeShares"), "3000")
        XCTAssertEqual(defaults.string(forKey: "zakahNisabBasis"), "silver")

        // A silver price typed since the update, with the picker never touched: the old threshold stays out of it.
        defaults.removeObject(forKey: "zakahNisabBasis")
        defaults.set("1.1", forKey: "zakahSilverPrice")
        ZakahCalculatorView.carryOverOldFigures(in: defaults)
        XCTAssertNil(defaults.object(forKey: "zakahNisabBasis"))
        XCTAssertEqual(defaults.string(forKey: "zakahSilverPrice"), "1.1")
    }

    /// A run of digits no sum of money has (an account number pasted into a field) is held at the largest
    /// amount: totals made of it must still fit a whole number, which the charts' labels are (2026-12-25).
    func testAHugeNumberIsHeld() {
        XCTAssertEqual(TypedAmount.parse("12345678901234567890"), TypedAmount.largest)
        XCTAssertEqual(TypedAmount.parse(String(repeating: "9", count: 400)), TypedAmount.largest)
        XCTAssertEqual(TypedAmount.parse(String(repeating: "9", count: 400) + "\u{066B}5"), TypedAmount.largest)
        assertParses("999999999999999", 999_999_999_999_999)
        XCTAssertEqual(DataChartFormat.whole(.infinity), 0)
        XCTAssertEqual(DataChartFormat.whole(.nan), 0)
        XCTAssertEqual(DataChartFormat.whole(1.2e19), 9_000_000_000_000_000_000)
        XCTAssertEqual(DataChartFormat.whole(1053.4), 1053)
        XCTAssertFalse(DataChartFormat.short(1.2e19).isEmpty)
    }
}
