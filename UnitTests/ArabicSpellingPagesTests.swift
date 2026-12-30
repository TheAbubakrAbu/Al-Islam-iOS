import XCTest
@testable import iPhone

/// The two spelling pages of the Arabic Alphabet (Seats of the Hamzah, When a Wāw Changes), what the letter pages say
/// a mark is called, and the letters Arabic does not have (2026-12-29).
@MainActor
final class ArabicSpellingPagesTests: XCTestCase {
    override func setUp() async throws { await QuranData.shared.waitUntilLoaded() }

    private var ayahs: [String] { QuranData.shared.quran.flatMap(\.ayahs).map(\.textHafs) }

    // MARK: Counts

    /// Every count on Seats of the Hamzah, made again from the text the app ships.
    func testTheHamzaIsCountedByItsSeat() {
        var seats: [String: Int] = [:]
        for ayah in ayahs {
            var base: Unicode.Scalar = " "
            for scalar in ayah.unicodeScalars {
                switch scalar.value {
                case 0x0621: seats["alone", default: 0] += 1
                case 0x0623: seats["onAlif", default: 0] += 1
                case 0x0624: seats["onWaaw", default: 0] += 1
                case 0x0625: seats["underAlif", default: 0] += 1
                case 0x0626: seats["onYaa", default: 0] += 1
                case 0x0654, 0x0655:
                    let seat = base == "ي" || base == "ى" ? "onYaa" : base == "و" ? "onWaaw" : "onLine"
                    seats[seat, default: 0] += 1
                default: break
                }
                if scalar.properties.generalCategory == .otherLetter || scalar == "\u{0640}" { base = scalar }
            }
        }
        XCTAssertEqual(seats, ["alone": HamzaCount.alone, "onAlif": HamzaCount.onAlif, "onWaaw": HamzaCount.onWaaw,
                               "underAlif": HamzaCount.underAlif, "onYaa": HamzaCount.onYaa, "onLine": HamzaCount.onLine])
        XCTAssertEqual(HamzaCount.total, seats.values.reduce(0, +))
    }

    /// The special shapes' counts on their letter pages.
    func testTheSpecialLettersAreCounted() {
        let text = ayahs.joined(separator: " ")
        for letter in ["ٱ", "أ", "إ", "ة"] {
            let scalar = letter.unicodeScalars.first
            XCTAssertEqual(QuranLetterCounts.special[letter], text.unicodeScalars.filter { $0 == scalar }.count, letter)
        }
        XCTAssertEqual(QuranLetterCounts.special["ؤ"], HamzaCount.onWaaw)
        XCTAssertEqual(QuranLetterCounts.special["ئ"], HamzaCount.onYaa)
    }

    /// The eight words the mushaf writes with a waaw read as a long "aa", each as often as the page says and no ninth.
    func testTheEightWordsWrittenWithAWaaw() {
        func letters(_ word: String) -> String {
            String(String.UnicodeScalarView(word.unicodeScalars.filter { (0x0621...0x064A).contains($0.value) && $0 != "\u{0640}" || $0 == "\u{0671}" }))
        }
        // The waaw bare under the small alif: one with a vowel of its own is a waaw that is said (ٱلصَّلَوَٰتِ).
        var words: [String] = []
        for ayah in ayahs {
            let whole = ayah as NSString
            words += QuranWords.ranges(in: ayah).map { whole.substring(with: $0) }
                // Letter by letter: Swift takes a waaw with a small alif and a madd sign for another character.
                .filter { ($0 as NSString).range(of: "\u{0648}\u{0670}", options: .literal).location != NSNotFound }
        }
        let stems = ["حيو", "صلو", "زكو", "ربو", "غدو", "مشكو", "نجو", "منو"]
        XCTAssertEqual(WaawChangesView.spelledWithWaaw.count, stems.count)
        var left = words
        for (word, stem) in zip(WaawChangesView.spelledWithWaaw, stems) {
            XCTAssertTrue(letters(word.arabic).contains(stem), word.arabic)
            let found = left.filter { letters($0).contains(stem) }
            XCTAssertEqual(found.count, word.count, "\(word.arabic): \(Set(found))")
            left.removeAll { letters($0).contains(stem) }
            XCTAssertNotNil(RecitedPlace(surah: word.surah, ayah: word.ayah, words: word.arabic).positions(), word.arabic)
        }
        XCTAssertEqual(left, [], "a word with a silent waaw the page does not have")
    }

    // MARK: Quotes

    /// Every Quran word the two pages quote is in the ayah they name, letter and mark.
    func testEveryQuotedWordIsWhereItSays() throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("iPhone/Islam/Arabic")
        let row = try NSRegularExpression(pattern: #"quranRow\("([^"]+)", reading: "([^"]+)"[\s\S]*?surah: (\d+), ayah: (\d+)\)"#)
        for (page, least) in [("HamzaSeatsView.swift", 24), ("WaawChangesView.swift", 9)] {
            let source = try String(contentsOf: folder.appendingPathComponent(page), encoding: .utf8)
            let rows = row.matches(in: source, range: NSRange(source.startIndex..., in: source)).map { match in
                (1...4).map { (source as NSString).substring(with: match.range(at: $0)) }
            }
            XCTAssertGreaterThanOrEqual(rows.count, least, page)
            for fields in rows {
                let decoded = Self.decoded(fields[0])
                let place = RecitedPlace(surah: Int(fields[2]) ?? 0, ayah: Int(fields[3]) ?? 0, words: decoded)
                XCTAssertNotNil(place.positions(), "\(decoded) (\(fields[1])) is not in \(fields[2]):\(fields[3])")
            }
        }
    }

    /// A Swift literal's `\u{0641}` as the letter it stands for.
    private static func decoded(_ literal: String) -> String {
        var out = "", rest = Substring(literal)
        while let open = rest.range(of: "\\u{"), let close = rest.range(of: "}", range: open.upperBound..<rest.endIndex) {
            out += rest[..<open.lowerBound]
            if let value = UInt32(rest[open.upperBound..<close.lowerBound], radix: 16), let scalar = Unicode.Scalar(value) {
                out.unicodeScalars.append(scalar)
            }
            rest = rest[close.upperBound...]
        }
        return out + rest
    }

    // MARK: Marks

    /// The views find a mark by its name in the table. A name written with its accents there instead ("Sukūn 1") found
    /// nothing, so the Tashkeel page lost its sukoon and put half the marks under Other.
    func testEveryMarkTheViewsAskForIsInTheTable() {
        let names = Set(tashkeels.map(\.english))
        XCTAssertEqual(names.count, tashkeels.count)
        let families = TashkeelLettersView.markFamilies.flatMap(\.names)
        XCTAssertEqual(Set(families).subtracting(names), [])
        XCTAssertEqual(names.subtracting(families), [TashkeelLettersView.quranicSukoonName], "a mark with no family falls into Other; the second sukoon is the first one's other script")
        XCTAssertEqual(families.count, Set(families).count, "a mark in two families")
        XCTAssertEqual(TashkeelDetailSheet.maqsurahMarks.subtracting(names), [])
    }

    /// The "an" tanween has two spellings on every letter that takes it: with an alif, and on a word that ends in ى.
    func testTheTanweenHasItsSecondSpelling() throws {
        let mark = try XCTUnwrap(tashkeels.first { $0.tashkeelMark == "\u{064B}\u{0627}" })
        for letter in standardArabicLetters where letter.showTashkeel || letter.letter == "ب" {
            XCTAssertEqual(tanweenOnMaqsurah(letter: letter.letter, tanweenName: mark.english), letter.letter + "\u{064B}\u{0649}")
        }
        XCTAssertNil(tanweenOnMaqsurah(letter: "ب", tanweenName: "Kasratayn"))
        XCTAssertNil(tanweenOnMaqsurah(letter: "\u{0621}", tanweenName: mark.english), "a hamza there has a seat of its own")
    }

    // MARK: Letters Arabic does not have

    /// Each has its name, its vowels and a word to hear, spelled for a voice that has the sound.
    func testEveryNonArabicLetterHasItsSounds() throws {
        XCTAssertEqual(Set(nonArabicLetterSounds.keys), Set(nonArabicArabicScriptLetters.map(\.letter)))
        for letter in nonArabicArabicScriptLetters {
            let sound = try XCTUnwrap(nonArabicLetterSounds[letter.letter])
            XCTAssertEqual(sound.name.shown, letter.name)
            XCTAssertTrue(sound.word.sound.shown.contains(letter.letter), "\(sound.word.sound.shown) has no \(letter.letter)")
            XCTAssertFalse(sound.word.transliteration.isEmpty)
            if ["ں", "ھ", "ے"].contains(letter.letter) {
                XCTAssertTrue(sound.vowels.isEmpty)
            } else {
                XCTAssertEqual(sound.vowels.map(\.shown), ["\u{064E}", "\u{0650}", "\u{064F}"].map { letter.letter + $0 })
            }
            for one in [sound.name, sound.word.sound] + sound.vowels {
                XCTAssertFalse(one.spellings.isEmpty, one.shown)
                XCTAssertTrue(one.spellings.allSatisfy { $0.language == "en" || ForeignSound.languages.contains($0.language) }, one.shown)
                XCTAssertFalse(one.spellings.contains { $0.text.unicodeScalars.contains { (0x0600...0x06FF).contains($0.value) } }, one.shown)
            }
        }
    }

    /// Their letters are in none of the Arabic faces, so a word with one is drawn by the system's.
    func testTheirWordsAreDrawnByTheSystemsFace() {
        for letter in nonArabicArabicScriptLetters {
            XCTAssertTrue(QuranicInline.isForeign(letter.letter), letter.letter)
        }
        let prose = NSMutableAttributedString(string: "Moroccan Arabic writes أڭادير, Urdu ماں, Arabic كِتَاب",
                                              attributes: [.font: UIFont.systemFont(ofSize: 17)])
        ArabicInline.apply(to: prose)
        func face(_ word: String) -> String {
            let range = (prose.string as NSString).range(of: word)
            return (prose.attribute(.font, at: range.location, effectiveRange: nil) as? UIFont)?.fontName ?? ""
        }
        XCTAssertTrue(face("أڭادير").hasPrefix("."), face("أڭادير"))
        XCTAssertTrue(face("ماں").hasPrefix("."), face("ماں"))
        // The dotless noon Hide Dots writes is the same character, and that text is the Quran's.
        XCTAssertFalse(QuranicInline.isUrduLetter(0x06BA))
        for scalar in "ابتثجحخدذرزسشصضطظعغفقكلمنهويىةءأإؤئٱ".unicodeScalars {
            XCTAssertFalse(QuranicInline.isUrduLetter(scalar.value), String(scalar))
        }
    }
}
