import XCTest
@testable import iPhone

/// The Arabic Alphabet screen's search finds its SECTIONS, not only its letters (Abu, 2026-11-08: "I'll
/// say hamzatul wasl and only the letter will show up not the section").
final class ArabicTopicSearchTests: XCTestCase {

    private func ids(_ query: String) -> [String] {
        ArabicTopicCatalog.matching(query).map(\.id)
    }

    func testEveryRowOfTheScreenIsATopic() {
        let all = ArabicTopicCatalog.all.map(\.id)
        for expected in ["families", "soundAlikes", "readingTest", "tashkeel", "defaultTashkeel", "endings",
                         "baaHaa", "laamAlif", "maqsurahYaa", "vowelLetters", "vowelPractice",
                         "wasl", "waslStart", "waslTanween", "waslReadOn",
                         "pronouns", "noun", "verb", "harf", "numbers", "signs", "nonArabicLetters", "quiz"] {
            XCTAssertTrue(all.contains(expected), expected)
        }
        for tier in ReadingTier.all {
            XCTAssertTrue(all.contains("tier:" + tier.id), tier.id)
        }
        XCTAssertEqual(Set(all).count, all.count, "topic ids are unique")
    }

    func testHamzatulWaslFindsThePageAndItsDrillsPageFirst() {
        for query in ["hamzatul wasl", "Hamzatul WaSl", "hamzat al-wasl", "hamzat al wasl", "wasl", "همزة الوصل", "connecting hamza"] {
            let found = ids(query)
            XCTAssertEqual(found.first, "wasl", query)
            for drill in ["waslStart", "waslTanween", "waslReadOn"] {
                XCTAssertTrue(found.contains(drill), "\(query) should find \(drill): \(found)")
            }
        }
        // The Reading Test's own tier for it answers too.
        XCTAssertTrue(ids("hamzat al-wasl").contains("tier:wasl"))
    }

    func testTanweenFindsTheDrillTheTierAndTheTashkeelTable() {
        let found = ids("tanween")
        XCTAssertTrue(found.contains("waslTanween"), "\(found)")
        XCTAssertTrue(found.contains("tier:tanween"), "\(found)")
        XCTAssertTrue(found.contains("tashkeel"), "\(found)")
        // The one NAMED Tanween leads the ones that mention it.
        XCTAssertTrue(found.prefix(2).contains("tier:tanween"), "\(found)")
    }

    func testEveryTypedWordMustHit() {
        XCTAssertEqual(ids("tanween wasl").first, "waslTanween")
        XCTAssertFalse(ids("tanween wasl").contains("tier:tanween"), "the tier says nothing about wasl")
        XCTAssertTrue(ids("laam alif").contains("laamAlif"))
        XCTAssertFalse(ids("laam alif").contains("baaHaa"))
    }

    func testNumbersAndSignsAreFound() {
        XCTAssertTrue(ids("numbers").contains("numbers"))
        XCTAssertTrue(ids("digits").contains("numbers"))
        XCTAssertTrue(ids("waqf").contains("signs"))
        XCTAssertTrue(ids("mandatory stop").contains("signs"), "a sign's own name finds the page")
    }

    /// The alphabet's shelves (2026-11-30): every page the screen opens is a tile on exactly one shelf,
    /// except the practice, the grammar and Quran Words, which are Islam resources of their own now.
    func testEveryScreenTopicIsOnOneShelf() {
        let shelved = ArabicTopicCatalog.shelves.flatMap(\.topics).map(\.id)
        XCTAssertEqual(Set(shelved).count, shelved.count, "no tile on two shelves")
        for expected in ["families", "soundAlikes", "vowelLetters", "tashkeel", "defaultTashkeel", "wasl",
                         "baaHaa", "laamAlif", "maqsurahYaa", "numbers", "signs", "nonArabicLetters"] {
            XCTAssertTrue(shelved.contains(expected), expected)
        }
        for moved in ["basics", "pronouns", "noun", "verb", "harf", "quranWords",
                      "readingTest", "vowelPractice", "waslStart", "waslTanween", "waslReadOn", "tongueTwisters"] {
            XCTAssertFalse(shelved.contains(moved), "\(moved) is its own resource now")
        }
        // The course (2026-12-12): its lessons in order, What Grammar Is first, every lesson once.
        XCTAssertEqual(ArabicTopicCatalog.grammarShelf.map(\.id), ArabicGrammarTopic.allCases.map(\.rawValue))
        XCTAssertEqual(ArabicTopicCatalog.grammarShelf.prefix(2).map(\.id), ["overview", "wordKinds"])
    }

    /// Arabic Practice (2026-12-01, "Arabic alphabet practice should be its own Islamic resource"): the
    /// test, the drills, then the tongue twisters, and the non-Arabic letters a tile beside the numbers
    /// and signs ("For numbers and signs also put non Arabic letters").
    func testPracticeIsItsOwnResourceAndNonArabicLettersSitWithNumbers() {
        XCTAssertEqual(ArabicTopicCatalog.practiceTopics.map(\.id),
                       ["readingTest", "tracing", "vowelPractice", "waslStart", "waslTanween", "waslReadOn", "tongueTwisters"])
        XCTAssertEqual(ArabicTopicCatalog.drills.map(\.id), ["vowelPractice", "waslStart", "waslTanween", "waslReadOn"])
        let numbersShelf = ArabicTopicCatalog.shelves.first { $0.section == .numbers }
        XCTAssertEqual(numbersShelf?.topics.map(\.id), ["numbers", "signs", "nonArabicLetters"])
        XCTAssertNil(ArabicTopicCatalog.shelves.first { $0.section == .practice }, "no practice shelf left on the alphabet")
        // A search on the alphabet still finds the practice it gave away, and the new tile.
        XCTAssertEqual(ids("reading test").first, "readingTest")
        XCTAssertEqual(ids("handwriting").first, "tracing")
        XCTAssertEqual(ids("stroke order").first, "tracing")
        XCTAssertTrue(ids("persian").contains("nonArabicLetters"))
        XCTAssertTrue(ids("non-arabic letters").contains("nonArabicLetters"))
    }

    /// Letter Combinations lives inside Tongue Twisters (2026-12-13): no drill tile, still found by name.
    func testLetterCombinationsIsFoundButHasNoTile() {
        XCTAssertFalse(ArabicTopicCatalog.drills.contains { $0.id == "letterCombinations" })
        XCTAssertFalse(ArabicTopicCatalog.practiceTopics.contains { $0.id == "letterCombinations" })
        XCTAssertEqual(ids("letter combinations").first, "letterCombinations")
        XCTAssertEqual(ids("huruf kombinasi").first, "letterCombinations")
    }

    func testShortQueriesAnswerNothingUntilThreeLetters() {
        XCTAssertEqual(ids("b"), [])
        XCTAssertEqual(ids("ba"), [])
        XCTAssertEqual(ids("  "), [])
        XCTAssertFalse(ids("baa").isEmpty)
        // Two Arabic letters are already a word.
        XCTAssertTrue(ids("لا").contains("laamAlif"))
    }

    func testLatinAccentsAreFolded() {
        XCTAssertEqual(ids("hamzatul waṣl").first, "wasl")
        XCTAssertEqual(ids("tashkīl").first, "tashkeel")
    }

    func testGrammarAndVowelLetters() {
        XCTAssertEqual(ids("pronouns").first, "pronouns")
        XCTAssertTrue(ids("iraab").contains("noun"))
        XCTAssertTrue(ids("i'raab").contains("endings"))
        XCTAssertEqual(ids("vowel letters").first, "vowelLetters")
        XCTAssertTrue(ids("vowel or consonant").contains("vowelPractice"))
        XCTAssertEqual(ids("maqsurah").first, "maqsurahYaa")
    }

    func testTheOrderOfTiesIsTheScreensOrder() {
        // "drill" is a keyword of exactly these six, none of which is named for it, so they tie and
        // come back in the order the screen shows them: the vowel practice, the three wasl drills,
        // the tongue twisters (2026-11-17), then Letter Combinations inside them (2026-12-13).
        XCTAssertEqual(ids("drill"), ["vowelPractice", "waslStart", "waslTanween", "waslReadOn", "tongueTwisters",
                                      "letterCombinations"])
    }

    // MARK: - Header icons

    /// Symbols that ARE a letter, a digit or a sign of type with nothing round them. Fine in a chip or a
    /// menu, where the chip or the column says it is an icon; never beside a header's title.
    private static let bareGlyphs: Set<String> = [
        "character", "character.ar", "character.cursor.ibeam", "character.phonetic", "characters.uppercase",
        "characters.lowercase", "abc", "number", "percent", "textformat", "textformat.ar", "textformat.abc",
        "textformat.alt", "textformat.123", "textformat.12", "textformat.size", "textformat.size.ar",
        "textformat.size.larger", "textformat.size.smaller", "textformat.superscript", "textformat.subscript",
        "textformat.abc.dottedunderline", "textformat.characters", "textformat.numbers", "pencil.tip",
    ]

    /// "A STANDARD ARABIC LETTERS" (Abu, 2026-12-14: "the A just looks like its a text instead of sf
    /// symbol"): no section header, hero card or callout in the app may lead with a bare letter or digit.
    /// Reads the app's own source, so a header added anywhere is held to it.
    func testNoHeaderDrawsABareGlyph() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("iPhone")
        let files = try XCTUnwrap(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
        var read = 0
        for case let file as URL in files where file.pathExtension == "swift" {
            for symbol in try Self.headerSymbols(in: String(contentsOf: file, encoding: .utf8)) {
                read += 1
                XCTAssertFalse(Self.bareGlyphs.contains(symbol),
                               "\(file.lastPathComponent): a header leads with \"\(symbol)\", which reads as text. Use one of HeaderSymbol's.")
            }
        }
        // Guards the scan itself: a renamed header type would pass by matching nothing.
        XCTAssertGreaterThan(read, 500)
    }

    /// The scan finds a header's symbol in each of the ways the app writes one, the first being the line
    /// that drew the stray A: a helper's default, which no header call spells out.
    func testTheHeaderScanReadsEveryWayASymbolIsWritten() throws {
        for source in [#"func countedLetterSection(_ title: String, icon: String = "character","#,
                       #"ResourceSectionHeader(String(localized: "RAKAHS"), icon: "character")"#,
                       #"SectionPillHeader(title: "HADITH (\(label))", count: 2, icon: "character")"#,
                       #"ResourceHero(eyebrow: "A, B", systemImage: "character", headline: "")"#,
                       #"ResourceSectionHeader("X", icon: isOn ? "flag" : "character")"#] {
            XCTAssertTrue(try Self.headerSymbols(in: source).contains("character"), source)
        }
        // A chip or a menu row may wear one: its label is not a header's.
        XCTAssertEqual(try Self.headerSymbols(in: #"Label("Sort", systemImage: "textformat")"#), [])
    }

    /// Every symbol a source file gives a header: `icon:`, which only the app's headers and the helpers that
    /// build them are labelled with, anywhere; and `systemImage:` inside a header's, a hero card's or a
    /// callout's own call.
    private static func headerSymbols(in source: String) throws -> [String] {
        let text = source as NSString
        let whole = NSRange(location: 0, length: text.length)
        let call = try NSRegularExpression(pattern: #"\b\w*(?:Header|Hero|HeroSection|ArticleCallout)\("#)
        let icon = try NSRegularExpression(pattern: #"\bicon:[^,)\n]*"#)
        let image = try NSRegularExpression(pattern: #"\bsystemImage:[^,)\n]*"#)
        let literal = try NSRegularExpression(pattern: #""([a-z0-9.]+)""#)

        var values = icon.matches(in: source, range: whole).map(\.range)
        for match in call.matches(in: source, range: whole) {
            values += image.matches(in: source, range: arguments(of: text, from: NSMaxRange(match.range))).map(\.range)
        }
        return values.flatMap { value in
            literal.matches(in: source, range: value).map { text.substring(with: $0.range(at: 1)) }
        }
    }

    /// The headers whose symbol comes from data rather than from the call, and that each one exists.
    func testTheCataloguesHeaderIconsArePictures() {
        var icons = ArabicTopicCatalog.shelves.map(\.systemImage)
        icons += ReadingStage.allCases.map(\.systemImage)
        icons += TajweedTopic.Group.allCases.map(\.systemImage)
        icons += [HeaderSymbol.arabicLetters, HeaderSymbol.arabicNumbers, HeaderSymbol.marks]
        for icon in icons {
            XCTAssertFalse(Self.bareGlyphs.contains(icon), icon)
            XCTAssertNotNil(UIImage(systemName: icon), "\(icon) is not a symbol on this system")
        }
    }

    /// The range of a call's arguments: from just past its opening parenthesis to the one that closes it,
    /// stepping over strings.
    private static func arguments(of text: NSString, from start: Int) -> NSRange {
        var depth = 1, index = start, inString = false
        while index < text.length, depth > 0 {
            switch text.character(at: index) {
            case 0x5C: index += 1
            case 0x22: inString.toggle()
            case 0x28 where !inString: depth += 1
            case 0x29 where !inString: depth -= 1
            default: break
            }
            index += 1
        }
        return NSRange(location: start, length: min(index, text.length) - start)
    }
}
