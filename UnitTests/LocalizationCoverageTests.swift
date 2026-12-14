import XCTest
@testable import iPhone

/// The interface languages (Docs/Engineering/Localization Guide.md): each one ships its compiled strings,
/// the surah meanings the left-to-right languages show under a surah's name resolve in each of them, and
/// Siri phrases exist only where Siri speaks the language (Malay, Turkish, French, Russian, German, Spanish,
/// Dutch; not Urdu, Indonesian, Bangla, Hindi, Malayalam or Tamil).
final class LocalizationCoverageTests: XCTestCase {
    private static let languages = ["ar", "ur", "id", "ms", "tr", "fr", "bn", "ru", "hi", "de", "es", "ml", "ta", "nl"]

    private func bundle(_ language: String) -> Bundle? {
        Bundle.main.path(forResource: language, ofType: "lproj").flatMap(Bundle.init(path:))
    }

    func testEveryLanguageShipsItsStrings() throws {
        for language in Self.languages {
            let strings = try XCTUnwrap(bundle(language), "\(language).lproj is missing")
            XCTAssertNotNil(strings.path(forResource: "Localizable", ofType: "strings"),
                            "\(language) has no Localizable.strings")
            XCTAssertNotEqual(strings.localizedString(forKey: "Settings", value: nil, table: nil), "Settings",
                              "\(language) does not translate Settings")
        }
    }

    /// The app's strings tables must not be binary property lists. Foundation reads a binary table one
    /// key at a time, walking the whole file for each string it has not seen (0.6 ms a string in
    /// English, 1 to 2 ms in a translated language, measured 2026-12-12), and reads any other format
    /// whole, once. The iPhone target sets `STRINGS_FILE_OUTPUT_ENCODING = "UTF-8"` for that; if this
    /// fails, the setting was lost and every screen's first open is paying for its labels again
    /// (`StringsTablePrewarm` in Al-IslamApp.swift has the numbers).
    func testStringsTablesAreNotBinaryPropertyLists() throws {
        for language in ["en"] + Self.languages {
            let strings = try XCTUnwrap(bundle(language), "\(language).lproj is missing")
            let path = try XCTUnwrap(strings.path(forResource: "Localizable", ofType: "strings"),
                                     "\(language) has no Localizable.strings")
            let handle = try XCTUnwrap(FileHandle(forReadingAtPath: path))
            defer { try? handle.close() }
            let magic = handle.readData(ofLength: 6)
            XCTAssertNotEqual(String(data: magic, encoding: .ascii), "bplist",
                              "\(language).lproj/Localizable.strings is a binary property list")
        }
    }

    /// `Surah.localizedMeaning` reads `surah.meaning.<id>`; a missing one would fall back to the English.
    func testSurahMeaningsResolveInTheLeftToRightLanguages() throws {
        for language in ["id", "ms", "tr", "fr", "bn", "ru", "hi", "de", "es", "ml", "ta", "nl"] {
            let strings = try XCTUnwrap(bundle(language), "\(language).lproj is missing")
            for id in 1...114 {
                let key = "surah.meaning.\(id)"
                let value = strings.localizedString(forKey: key, value: nil, table: nil)
                XCTAssertNotEqual(value, key, "\(language) has no \(key)")
            }
        }
    }

    /// The Islam tab's resource pages share these words (2026-12-13): the ALSO IN THE APP header took the
    /// place of headers that were translated ("About Dhikr", "LEARN MORE"), so leaving it English would
    /// put an English header on every translated resource page.
    func testIslamResourcePageWordsAreTranslated() throws {
        let keys = ["ALSO IN THE APP", "Search Tajweed Foundations",
                    "Tier %lld: learn its %lld words, then test yourself"]
        for language in Self.languages {
            let strings = try XCTUnwrap(bundle(language), "\(language).lproj is missing")
            for key in keys {
                XCTAssertNotEqual(strings.localizedString(forKey: key, value: nil, table: nil), key,
                                  "\(language) does not translate \(key)")
            }
        }
    }

    func testSiriPhrasesExistOnlyWhereSiriSpeaksTheLanguage() throws {
        func phrases(_ language: String) -> [String: String]? {
            guard let path = bundle(language)?.path(forResource: "AppShortcuts", ofType: "strings") else { return nil }
            return NSDictionary(contentsOfFile: path) as? [String: String]
        }
        let arabic = try XCTUnwrap(phrases("ar"), "ar has no AppShortcuts.strings")
        for language in ["ms", "tr", "fr", "ru", "de", "es", "nl"] {
            let found = try XCTUnwrap(phrases(language), "\(language) has no AppShortcuts.strings")
            XCTAssertEqual(Set(found.keys), Set(arabic.keys), "\(language) phrases differ from the Arabic set")
            XCTAssertEqual(Set(found.values).count, found.count, "\(language) gives two phrases the same words")
        }
        XCTAssertNil(phrases("id"), "Siri has no Indonesian: an Indonesian phrase could never be heard")
        XCTAssertNil(phrases("ur"), "Siri has no Urdu: an Urdu phrase could never be heard")
        XCTAssertNil(phrases("bn"), "Siri has no Bangla: a Bangla phrase could never be heard")
        XCTAssertNil(phrases("hi"), "Siri has no Hindi: a Hindi phrase could never be heard")
        XCTAssertNil(phrases("ml"), "Siri has no Malayalam: a Malayalam phrase could never be heard")
        XCTAssertNil(phrases("ta"), "Siri has no Tamil: a Tamil phrase could never be heard")
    }
}
