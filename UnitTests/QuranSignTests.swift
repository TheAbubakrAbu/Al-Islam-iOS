import CoreText
import SwiftUI
import XCTest
@testable import iPhone

/// The Quran's own signs come out as the sign they are: in every bundled face, in the system's, and in the other apps an
/// ayah is sent to. The texts are typed the King Fahd Complex's way, where U+0657, U+065E and U+0656 are the open
/// tanweens; four faces drew Unicode's meaning of them until 2026-12-24 (`QuranSigns`, `Scripts/patch_quran_signs.py`).
final class QuranSignTests: XCTestCase {
    private static let faces = [
        Settings.hafsUthmaniFontName, Settings.hafsUthmaniProseFontName,
        Settings.hafsUthmaniApartFontName, Settings.hafsUthmaniProseApartFontName, Settings.warshUthmaniFontName,
        Settings.indopakFontName, Settings.kufiFontName,
        "AlIslamHijazi-Regular", "AlIslamHijazi3-Regular", "AlIslamHijazi4-Regular",
    ]
    private static let typed: [UInt16] = [0x0657, 0x065E, 0x0656]
    private static let standard: [UInt16] = [0x08F0, 0x08F1, 0x08F2]

    private func glyph(_ unit: UInt16, in font: CTFont) -> CGGlyph {
        var character = unit
        var glyph = CGGlyph(0)
        CTFontGetGlyphsForCharacters(font, &character, &glyph, 1)
        return glyph
    }

    private func strokes(_ glyph: CGGlyph, in font: CTFont) -> Int {
        var count = 0
        CTFontCreatePathForGlyph(font, glyph, nil)?.applyWithBlock { if $0.pointee.type == .moveToPoint { count += 1 } }
        return count
    }

    /// An open tanween is its vowel twice and not the plain tanween (Indopak drew the two alike until 2026-12-30), and both
    /// ways of typing it are the same glyph.
    func testEveryFaceDrawsTheOpenTanweens() throws {
        let vowels: [UInt16] = [0x064E, 0x064F, 0x0650]
        let stacked: [UInt16] = [0x064B, 0x064C, 0x064D]
        for name in Self.faces {
            let font = try XCTUnwrap(UIFont(name: name, size: 100), name) as CTFont
            for index in 0..<3 {
                let open = glyph(Self.typed[index], in: font)
                let sign = "\(name) U+0\(String(Self.typed[index], radix: 16, uppercase: true))"
                XCTAssertNotEqual(open, 0, sign)
                XCTAssertEqual(open, glyph(Self.standard[index], in: font), "\(sign): not what Unicode's character draws")
                let vowel = strokes(glyph(vowels[index], in: font), in: font)
                XCTAssertNotEqual(open, glyph(stacked[index], in: font), "\(sign): drawn as the plain tanween")
                XCTAssertEqual(strokes(open, in: font), 2 * vowel, "\(sign) is not two of its vowel")
            }
            XCTAssertEqual(Set(Self.typed.map { glyph($0, in: font) }).count, 3, "\(name): two tanweens look the same")
        }
    }

    /// The dot beside an alif that starts with a damma stands on the line; over the alif it would say fatha.
    func testTheDotBesideTheAlifTakesAPlaceOfItsOwn() throws {
        for name in Self.faces {
            let font = try XCTUnwrap(UIFont(name: name, size: 100), name) as CTFont
            var beside = glyph(0x06DF, in: font)
            XCTAssertNotEqual(beside, glyph(0x06EC, in: font), name)
            XCTAssertNotEqual(beside, 0, name)
            let isUthmani = Settings.isHafsUthmaniFontName(name)
            guard !isUthmani, name != Settings.warshUthmaniFontName else { continue }  // drawn beside by the face itself
            var advance = CGSize.zero
            CTFontGetAdvancesForGlyphs(font, .horizontal, &beside, &advance, 1)
            XCTAssertGreaterThan(advance.width, 0, "\(name): the dot is over the alif")
        }
    }

    /// The outline of each character of a word, by its place in the word, as CoreText sets it.
    private func outlines(_ word: String, in name: String) throws -> [Int: CGPath] {
        let font = try XCTUnwrap(UIFont(name: name, size: 100), name)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: word, attributes: [.font: font]))
        var outlines: [Int: CGMutablePath] = [:]
        for run in try XCTUnwrap(CTLineGetGlyphRuns(line) as? [CTRun]) {
            let all = CFRange(location: 0, length: CTRunGetGlyphCount(run))
            var glyphs = [CGGlyph](repeating: 0, count: all.length)
            var places = [CFIndex](repeating: 0, count: all.length)
            var points = [CGPoint](repeating: .zero, count: all.length)
            CTRunGetGlyphs(run, all, &glyphs)
            CTRunGetStringIndices(run, all, &places)
            CTRunGetPositions(run, all, &points)
            for index in 0..<all.length {
                guard let path = CTFontCreatePathForGlyph(font as CTFont, glyphs[index], nil) else { continue }
                let outline = outlines[places[index]] ?? CGMutablePath()
                outline.addPath(path, transform: CGAffineTransform(translationX: points[index].x, y: points[index].y))
                outlines[places[index]] = outline
            }
        }
        return outlines
    }

    private func ink(_ word: String, in name: String) throws -> [Int: CGRect] {
        try outlines(word, in: name).mapValues(\.boundingBoxOfPath)
    }

    /// Hide Dots with the vowels shown: the dotless qaf, feh and noon had no place for a mark, so in two faces the damma
    /// of \u{0642}\u{064F}\u{0644}\u{06E1} lay inside its letter (2026-12-24, `seat_marks` in `Scripts/patch_dotless_glyphs.py`).
    func testDotlessLettersCarryTheirVowels() throws {
        for name in Self.faces {
            for letter in ["\u{066F}", "\u{06A1}"] {
                for (word, at) in [(letter + "\u{064F}\u{0644}", 0), ("\u{0644}" + letter + "\u{064F}\u{0644}", 1), ("\u{0644}" + letter + "\u{064F}", 1)] {
                    let boxes = try ink(word, in: name)
                    let (seat, vowel) = (try XCTUnwrap(boxes[at]), try XCTUnwrap(boxes[at + 1]))
                    XCTAssertGreaterThan(vowel.minY, seat.maxY - 1, "\(name): the damma of \(word) is in its letter")
                }
            }
            let noon = try ink("\u{0648}\u{06BA}\u{064E}", in: name)
            XCTAssertGreaterThan(try XCTUnwrap(noon[2]).minY, try XCTUnwrap(noon[1]).midY, "\(name): the fatha of a last noon is in its bowl")
        }
    }

    /// Words the faces were not made for, each with a sign that fell on another sign or beside another letter
    /// (`Scripts/patch_crowded_marks.py`).
    func testSignsStandOverTheirOwnLetter() throws {
        // A sign may stand lower than the tallest tooth of its letter, never in the lower half of it.
        func check(_ word: String, _ sign: Int, over seat: Int, clearOf other: Int? = nil, in names: [String]) throws {
            for name in names {
                let outlines = try self.outlines(word, in: name)
                let boxes = outlines.mapValues(\.boundingBoxOfPath)
                let (mark, letter) = (try XCTUnwrap(boxes[sign]), try XCTUnwrap(boxes[seat]))
                XCTAssertTrue((letter.minX - 1...letter.maxX + 1).contains(mark.midX), "\(name), \(word): beside its letter")
                XCTAssertGreaterThan(mark.minY, letter.midY, "\(name), \(word): in its letter")
                guard let other else { continue }
                // By their tops: the small meem's head is over the shaddah, and its tail hangs beside it.
                XCTAssertGreaterThan(mark.maxY, try XCTUnwrap(boxes[other]).maxY, "\(name), \(word): under what it stands over")
                guard #available(iOS 16.0, *), let sign = outlines[sign], let under = outlines[other] else { continue }
                XCTAssertFalse(sign.intersects(under), "\(name), \(word): on what is under it")
            }
        }
        let uthmani = Self.faces.filter(Settings.isHafsUthmaniFontName)
        let warsh = [Settings.warshUthmaniFontName]
        // 11:76, the dot over the seen; 20:59, the tanween over the haa; 58:2, the madd over the laam, whose shape holds the
        // shaddah and the fatha.
        try check("\u{0633}\u{06EC}\u{064A}\u{0653}\u{0621}\u{064E}", 1, over: 0, in: warsh)
        try check("\u{0636}\u{064F}\u{062D}\u{0657}\u{0649}", 3, over: 2, in: warsh)
        try check("\u{0627}\u{064E}\u{06EC}\u{0644}\u{0651}\u{064E}\u{0670}\u{0653}\u{064A}\u{0650}\u{0655}", 7, over: 3, clearOf: 3, in: warsh)
        // 68:13, the small meem over the shaddah.
        try check("\u{0639}\u{064F}\u{062A}\u{064F}\u{0644}\u{0651}\u{0650}\u{06E2}", 7, over: 4, clearOf: 5, in: uthmani)
        // 40:42, a shaddah with a small alif: it took a place on the line and broke the word in two.
        try check("\u{063A}\u{064E}\u{0641}\u{0651}\u{0670}\u{0631}\u{0650}", 3, over: 2, in: [Settings.kufiFontName])
    }

    /// The face with dots under a last yaa: a kasra there is written under the dots, not on them (Abu, 2026-12-24, on
    /// أَيِّ of 82:8: "yaa with two dots with kasra looks chopped").
    func testAKasraHangsUnderTheDotsOfALastYaa() throws {
        guard #available(iOS 16.0, *) else { throw XCTSkip("CGPath.intersects") }
        // أَيِّ, النَّبِيِّ, عَلِيٍّ, مَهْدِيٍّ
        for word in ["\u{0623}\u{064E}\u{064A}\u{0651}\u{0650}",
                     "\u{0627}\u{0644}\u{0646}\u{0651}\u{064E}\u{0628}\u{0650}\u{064A}\u{0651}\u{0650}",
                     "\u{0639}\u{064E}\u{0644}\u{0650}\u{064A}\u{0651}\u{064D}",
                     "\u{0645}\u{064E}\u{0647}\u{0652}\u{062F}\u{0650}\u{064A}\u{0651}\u{064D}"] {
            for face in [Settings.hafsUthmaniProseFontName, Settings.hafsUthmaniProseApartFontName] {
                let outlines = try outlines(word, in: face)
                let places = Array(word.utf16)
                let yaa = try XCTUnwrap(places.lastIndex(of: 0x064A)), kasra = places.count - 1
                let (dotted, mark) = (try XCTUnwrap(outlines[yaa]), try XCTUnwrap(outlines[kasra]))
                XCTAssertFalse(mark.intersects(dotted), "\(word): on the dots")
                XCTAssertLessThan(mark.boundingBoxOfPath.maxY, dotted.boundingBoxOfPath.minY, "\(word): not under them")
                XCTAssertTrue((dotted.boundingBoxOfPath.minX...dotted.boundingBoxOfPath.maxX).contains(mark.boundingBoxOfPath.midX), word)
            }
        }
    }

    /// Letters Side by Side: ٱلۡجِنِّ, نَحۡنُ, بِحَمۡدِ and مُخۡلِصِينَ stand a letter on top of the next in the mushaf's own face, and
    /// رَحۡمَةٗ lifts its haa over the meem. The twins set every one of them on the line, and draw any other word the same.
    func testTheTwinsStandNoLetterOnAnother() throws {
        let pairs = [("\u{0671}\u{0644}\u{06E1}\u{062C}\u{0650}\u{0646}\u{0651}\u{0650}", 1, 3), ("\u{0646}\u{064E}\u{062D}\u{06E1}\u{0646}\u{064F}", 0, 2),
                     ("\u{0628}\u{0650}\u{062D}\u{064E}\u{0645}\u{06E1}\u{062F}\u{0650}", 0, 2),
                     ("\u{0645}\u{064F}\u{062E}\u{06E1}\u{0644}\u{0650}\u{0635}\u{0650}\u{064A}\u{0646}\u{064E}", 0, 2)]
        let mercy = "\u{0631}\u{064E}\u{062D}\u{06E1}\u{0645}\u{064E}\u{0629}\u{0657}"
        for dots in [false, true] {
            let stacked = Settings.hafsUthmaniFontName(dots: dots, apart: false), apart = Settings.hafsUthmaniFontName(dots: dots, apart: true)
            for (word, first, second) in pairs {
                for (face, onTop) in [(stacked, true), (apart, false)] {
                    let boxes = try ink(word, in: face)
                    XCTAssertEqual(try XCTUnwrap(boxes[first]).minX < (try XCTUnwrap(boxes[second])).midX, onTop, "\(face), \(word)")
                }
            }
            XCTAssertGreaterThan(try XCTUnwrap(ink(mercy, in: stacked)[2]).minY, 10)
            XCTAssertLessThan(try XCTUnwrap(ink(mercy, in: apart)[2]).minY, 1)
            // لَآ إِلَٰهَ and ٱلۡأَرۡضِ: a laam with its alif stays one shape.
            for word in ["\u{0644}\u{064E}\u{0627}\u{0653} \u{0625}\u{0650}\u{0644}\u{064E}\u{0670}\u{0647}\u{064E}", "\u{0671}\u{0644}\u{06E1}\u{0623}\u{064E}\u{0631}\u{06E1}\u{0636}\u{0650}"] {
                XCTAssertEqual(try ink(word, in: stacked), try ink(word, in: apart), word)
            }
        }
    }

    /// The two refinements of Uthmani are one name: turning one on keeps the other, every picker still says Uthmani, an
    /// ayah inside prose loses the dots and nothing else, and the duas and hadiths follow the Quran's letters.
    @MainActor func testTheRefinementsOfUthmaniKeepEachOther() throws {
        let settings = Settings.shared, chosen = settings.fontArabic
        defer { settings.fontArabic = chosen }
        for dots in [false, true] {
            for apart in [false, true] {
                let name = Settings.hafsUthmaniFontName(dots: dots, apart: apart)
                XCTAssertEqual(UIFont(name: name, size: 20)?.fontName, name, "not in the app")
                XCTAssertEqual(Settings.hasLastYaaDots(name), dots)
                XCTAssertEqual(Settings.hasLettersApart(name), apart)
                XCTAssertEqual(Settings.pickerFaceName(for: name), Settings.hafsUthmaniFontName)
                XCTAssertEqual(Settings.arabicFace(forQuranFontName: name), .uthmani)
                XCTAssertEqual(Settings.quranArabicFontName(selectedFontName: name, qiraah: nil, style: .madani), name)
                XCTAssertEqual(Settings.quranArabicFontName(selectedFontName: name, qiraah: nil, style: .maghribi), Settings.warshUthmaniFontName)
                XCTAssertEqual(Settings.dottedUthmaniFontName(for: name), Settings.hafsUthmaniFontName(dots: true, apart: apart))
                XCTAssertEqual(Settings.bareUthmaniFontName(for: name), Settings.hafsUthmaniFontName(dots: false, apart: apart))
                XCTAssertEqual(arabicFaceDrawsEveryDot(name), dots)
                settings.fontArabic = name
                XCTAssertEqual(Settings.IslamArabicFace.uthmani.fontName, Settings.hafsUthmaniFontName(dots: true, apart: apart))
            }
        }
        settings.fontArabic = Settings.kufiFontName
        XCTAssertEqual(Settings.IslamArabicFace.uthmani.fontName, Settings.hafsUthmaniProseFontName)
        XCTAssertEqual(Settings.dottedUthmaniFontName(for: Settings.kufiFontName), Settings.kufiFontName)
    }

    /// مَآ is as wide as مَا, as the King Fahd Complex draws it, and a typed آ is drawn as an alif and its madd. Between
    /// August and December 2026 the two came out as one ready-made letter, wider and with the madd closer
    /// (`part_alef_madda` in `Scripts/patch_quran_font_coverage.py`).
    func testAMaddDoesNotWidenItsAlif() throws {
        for name in Self.faces.filter(Settings.isHafsUthmaniFontName) {
            let font = try XCTUnwrap(UIFont(name: name, size: 100), name)
            func width(_ text: String) -> CGFloat { NSAttributedString(string: text, attributes: [.font: font]).size().width }
            XCTAssertEqual(width("\u{0645}\u{064E}\u{0627}\u{0653}"), width("\u{0645}\u{064E}\u{0627}"), accuracy: 0.01, name)
            XCTAssertEqual(width("\u{0645}\u{064E}\u{0622}"), width("\u{0645}\u{064E}\u{0627}"), accuracy: 0.01, name)
        }
    }

    /// 81:24 with Hide Dots: the small zaa stays a small one over its letter, without its dot.
    func testTheSmallZaaStaysSmallWithoutDots() throws {
        let word = "\u{0628}\u{0650}\u{0636}\u{0638}\u{064E}\u{0646}\u{0650}\u{064A}\u{0646}\u{0656}"
        let dotless = word.removingArabicDots
        XCTAssertEqual(dotless, "\u{066E}\u{0650}\u{0635}\u{0638}\u{064E}\u{06BA}\u{0650}\u{0649}\u{06BA}\u{0656}")
        XCTAssertEqual("\u{0638}\u{0636}\u{064E}\u{0638}".removingArabicDots, "\u{0637}\u{0635}\u{064E}\u{0637}")
        for name in Self.faces {
            let boxes = try ink(dotless, in: name)
            let (saad, tah) = (try XCTUnwrap(boxes[2]), try XCTUnwrap(boxes[3]))
            XCTAssertGreaterThan(tah.minY, saad.maxY - 1, name)
            XCTAssertLessThan(tah.height, 0.6 * (try XCTUnwrap(ink("\u{0628}\u{0637}\u{0628}", in: name)[1])).height, name)
        }
        // No bundled face, no small letter: the word that is read, without its dots.
        XCTAssertEqual(QuranSigns.standard(dotless, asRead: true), "\u{066E}\u{0650}\u{200D}\u{0637}\u{064E}\u{06BA}\u{0650}\u{0649}\u{06BA}\u{08F2}")
        // As the readers' texts are laid side by side, the two words are one skeleton.
        XCTAssertNotNil(QiraatThreadsModel.skeleton([word, "\u{0628}\u{0650}\u{0636}\u{064E}\u{0646}\u{0650}\u{064A}\u{0646}\u{0656}"]))
    }

    /// Indopak's U+06E5 was the stopping sign وقفة before it was the small waaw, and kept the wide space of one: a hole
    /// after every لَهُۥ (`no_stop` in `Scripts/patch_quran_signs.py`).
    func testNoWiderSpaceAfterASmallWaaw() throws {
        func width(_ text: String) throws -> CGFloat {
            let font = try XCTUnwrap(UIFont(name: Settings.indopakFontName, size: 100))
            return NSAttributedString(string: text, attributes: [.font: font]).size().width
        }
        let word = "\u{0644}\u{064E}\u{0647}\u{064F}", next = " \u{0645}\u{064E}\u{0627}"
        XCTAssertEqual(try width(word + "\u{06E5}" + next), try width(word + next), accuracy: 0.5)
    }

    /// The picture of an ayah in Basic is the picture of the same ayah typed with Unicode's own tanweens. The card painted
    /// for itself and left the signs as they were, so ظُلُمَٰتٞ was sent with a fatha and two dots (2026-12-30).
    @MainActor func testTheShareCardDrawsTheOpenTanweens() async throws {
        await QuranData.shared.waitUntilLoaded()
        let surah = try XCTUnwrap(QuranData.shared.quran.first { $0.id == 2 })
        let ayah = try XCTUnwrap(surah.ayahs.first { $0.id == 19 })
        var fields = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(ayah)) as? [String: Any])
        let typed = try XCTUnwrap(fields["textArabic"] as? String)
        XCTAssertNotEqual(typed, QuranSigns.standard(typed))
        fields["textArabic"] = QuranSigns.standard(typed)
        let standard = try JSONDecoder().decode(Ayah.self, from: JSONSerialization.data(withJSONObject: fields))
        func card(_ ayah: Ayah) -> Data? {
            var parts = ShareSettings()
            parts.arabic = true
            parts.shareArabicFont = Settings.systemArabicFontName
            return ShareAyahSheet.composeCard(surah: surah, ayah: ayah, hafsAyah: ayah, shareSettings: parts, settings: .shared,
                                              qiraah: "", includeNote: false, noteText: nil, screenWidth: 402, backdrop: .classic).pngData()
        }
        XCTAssertEqual(try XCTUnwrap(card(ayah)), try XCTUnwrap(card(standard)))
    }

    /// The system's Arabic face has the open tanweens where Unicode put them, which is what `QuranSigns` relies on.
    func testTheSystemFaceHasTheOpenTanweens() {
        let base = UIFont.roundedSystemFont(ofSize: 40) as CTFont
        for unit in Self.standard {
            let text = "\u{0628}" + String(utf16CodeUnits: [unit], count: 1)
            let font = CTFontCreateForString(base, text as CFString, CFRange(location: 0, length: 2))
            XCTAssertNotEqual(glyph(unit, in: font), 0, text)
            XCTAssertNotEqual(glyph(unit, in: font), glyph(0x064B, in: font), text)
        }
    }

    func testTheOpenTanweensGoOverToUnicodesOwn() {
        let ayah = "\u{0647}\u{064F}\u{062F}\u{0657}\u{0649} \u{063A}\u{064E}\u{0641}\u{064F}\u{0648}\u{0631}\u{065E} \u{0639}\u{064E}\u{0638}\u{0650}\u{064A}\u{0645}\u{0656}"
        let wanted = "\u{0647}\u{064F}\u{062F}\u{08F0}\u{0649} \u{063A}\u{064E}\u{0641}\u{064F}\u{0648}\u{0631}\u{08F1} \u{0639}\u{064E}\u{0638}\u{0650}\u{064A}\u{0645}\u{08F2}"
        XCTAssertEqual(QuranSigns.standard(ayah), wanted)
        XCTAssertEqual(ayah.sentText, wanted)
        XCTAssertEqual(QuranSigns.standard("no signs, \u{0643}\u{0650}\u{062A}\u{064E}\u{0627}\u{0628}\u{064C}"), "no signs, \u{0643}\u{0650}\u{062A}\u{064E}\u{0627}\u{0628}\u{064C}")

        // Every colour stays on its letter.
        var styled = AttributedString(ayah)
        let sign = styled.unicodeScalars.firstIndex(of: "\u{065E}")!
        styled[sign..<styled.unicodeScalars.index(after: sign)].foregroundColor = .red
        let shown = QuranSigns.standard(styled)
        XCTAssertEqual(String(shown.characters), wanted)
        let red = shown.runs.filter { $0.foregroundColor == .red }
        XCTAssertEqual(red.map { String(shown[$0.range].unicodeScalars.map(Character.init)) }, ["\u{08F1}"])

        let page = NSMutableAttributedString(string: ayah)
        page.addAttribute(.foregroundColor, value: UIColor.red, range: NSRange(location: 3, length: 1))
        let drawn = QuranSigns.standard(page)
        XCTAssertEqual(drawn.string, wanted)
        XCTAssertEqual(drawn.attribute(.foregroundColor, at: 3, effectiveRange: nil) as? UIColor, .red)
        XCTAssertNil(drawn.attribute(.foregroundColor, at: 4, effectiveRange: nil))
    }

    /// Urdu has U+0656 and U+0657 as signs of its own.
    func testUrduKeepsItsOwnSigns() {
        let urdu = "\u{0628}\u{0639}\u{06CC}\u{0646}\u{06C1}\u{0656}"
        XCTAssertEqual(QuranSigns.standard(urdu), urdu)
        XCTAssertEqual(QuranSigns.standard(urdu + " \u{0647}\u{064F}\u{062F}\u{0657}\u{0649}"), urdu + " \u{0647}\u{064F}\u{062F}\u{08F0}\u{0649}")
    }

    /// 81:24 with its small zaa: two letters in the texts, drawn one over the other by the bundled faces and by nobody
    /// else, so it leaves as the word that is read.
    func testTheSmallZaaLeavesAsTheWordThatIsRead() {
        let word = "\u{0628}\u{0650}\u{0636}\u{0638}\u{064E}\u{0646}\u{0650}\u{064A}\u{0646}\u{0656}"
        XCTAssertEqual(word.sentText, "\u{0628}\u{0650}\u{200D}\u{0638}\u{064E}\u{0646}\u{0650}\u{064A}\u{0646}\u{08F2}")
        XCTAssertEqual(QuranSigns.standard(word), "\u{0628}\u{0650}\u{0636}\u{0638}\u{064E}\u{0646}\u{0650}\u{064A}\u{0646}\u{08F2}")
    }

    /// An ayah copied out of the app and pasted into its search is the ayah that was copied, with its marks ranked as
    /// they were.
    func testACopiedAyahIsFoundAgain() async throws {
        await QuranData.shared.waitUntilLoaded()
        let settings = Settings.shared
        var open = 0
        for surah in QuranData.shared.quran {
            for ayah in surah.ayahs {
                let text = ayah.textHafs
                let sent = text.sentText
                XCTAssertEqual(sent.utf16.count, text.utf16.count, "\(surah.id):\(ayah.id)")
                guard sent != text else { continue }
                open += 1
                XCTAssertFalse(sent.utf16.contains { Self.typed.contains($0) }, "\(surah.id):\(ayah.id)")
                XCTAssertEqual(settings.cleanSearch(sent), settings.cleanSearch(text), "\(surah.id):\(ayah.id)")
                XCTAssertEqual(sent.removingArabicDiacriticsAndSigns, text.removingArabicDiacriticsAndSigns, "\(surah.id):\(ayah.id)")
                XCTAssertEqual(TashkeelRank.Query(sent)?.markCount, TashkeelRank.Query(text)?.markCount, "\(surah.id):\(ayah.id)")
            }
        }
        XCTAssertGreaterThan(open, 3000)
    }

    /// A tanween typed on a keyboard agrees with the open one of the texts.
    func testATypedTanweenAgreesWithTheOpenOne() throws {
        let query = try XCTUnwrap(TashkeelRank.Query("\u{0647}\u{064F}\u{062F}\u{064B}\u{0649}"))
        XCTAssertEqual(TashkeelRank.score(query, text: "\u{0647}\u{064F}\u{062F}\u{0657}\u{0649}"), 2)
        XCTAssertEqual(TashkeelRank.score(query, text: "\u{0647}\u{064F}\u{062F}\u{08F0}\u{0649}"), 2)
    }
}
