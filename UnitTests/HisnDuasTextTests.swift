import XCTest
@testable import iPhone

/// The Fortress of the Muslim's Arabic as the app's face draws it (Scripts/build_hisn_duas.py,
/// `clean_arabic`). The import stretched letters with tatweel, and the KFGQPC face drew a final ya
/// after one broken, its dots out of place (Abu, 2026-12-20, the Dua of the Day's قِنـي); it also set
/// a space before its punctuation, which left the mark alone at the edge of a line.
final class HisnDuasTextTests: XCTestCase {
    private var library: HisnDuasStore.Library!

    override func setUpWithError() throws {
        library = try XCTUnwrap(HisnDuasStore.shared.loaded(), "Fortress pack missing")
    }

    func testNoEntryStretchesItsLetters() {
        for entry in library.entries {
            XCTAssertFalse(entry.arabic.contains("\u{0640}"), "hisn \(entry.id) arabic has a tatweel")
            if let dua = entry.duaArabic {
                XCTAssertFalse(dua.contains("\u{0640}"), "hisn \(entry.id) dua words have a tatweel")
            }
        }
    }

    func testNoSpaceBeforeArabicPunctuation() throws {
        let loose = try NSRegularExpression(pattern: "[\\u0600-\\u06FF] +[.،؛:!؟]")
        for entry in library.entries {
            let text = entry.arabic
            let hit = loose.firstMatch(in: text, range: NSRange(text.startIndex..., in: text))
            XCTAssertNil(hit, "hisn \(entry.id): a space before its punctuation")
        }
    }

    /// The entry the report was about, as it now reads.
    func testBeforeSleepingDuaReadsWhole() throws {
        let entry = try XCTUnwrap(library.entries.first { $0.id == "hisn-104" })
        XCTAssertEqual(entry.arabic, "اللّهُمَّ قِني عَذابَكَ يَوْمَ تَبْعَثُ عِبادَك.")
    }
}
