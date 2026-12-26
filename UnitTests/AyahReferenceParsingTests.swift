import UIKit
import XCTest
@testable import iPhone

/// The widget deep link (`QuranDeepLink.parseAyah`) and the Chosen Ayah picker's typed references
/// (`ChosenAyahReference.parse`).
final class AyahReferenceParsingTests: XCTestCase {

    private func parse(_ text: String) -> String? {
        ChosenAyahReference.parse(text).map { "\($0.surah):\($0.ayah)" }
    }

    // MARK: QuranDeepLink

    /// U18: an ayah link round-trips through the builder and the parser.
    func testDeepLinkRoundTrip() throws {
        for (surah, ayah) in [(1, 1), (2, 255), (36, 9), (114, 6)] {
            let url = try XCTUnwrap(QuranDeepLink.ayah(surah: surah, ayah: ayah))
            let parsed = try XCTUnwrap(QuranDeepLink.parseAyah(url), url.absoluteString)
            XCTAssertEqual(parsed.surah, surah)
            XCTAssertEqual(parsed.ayah, ayah)
        }
    }

    /// U18: the surah is the first path number and the ayah the second, never the other way.
    func testDeepLinkOrder() throws {
        let parsed = try XCTUnwrap(QuranDeepLink.parseAyah(URL(string: "alislam://ayah/2/255")!))
        XCTAssertEqual(parsed.surah, 2)
        XCTAssertEqual(parsed.ayah, 255)
    }

    /// U18: scheme and host compare case-insensitively.
    func testDeepLinkIsCaseInsensitive() throws {
        let parsed = try XCTUnwrap(QuranDeepLink.parseAyah(URL(string: "ALISLAM://AYAH/36/9")!))
        XCTAssertEqual(parsed.surah, 36)
        XCTAssertEqual(parsed.ayah, 9)
    }

    /// U18: any other shape of link is not an ayah.
    func testDeepLinkRejectsOtherURLs() {
        for text in ["alislam://surah/2/255", "https://ayah/2/255", "alislam://ayah/2", "alislam://ayah/2/255/1",
                     "alislam://ayah/two/255", "alislam://ayah/2/x"] {
            XCTAssertNil(QuranDeepLink.parseAyah(URL(string: text)!), text)
        }
    }

    // MARK: ChosenAyahReference

    /// U18: the guide's probe cases: a name then "S:A" takes the LAST number as the ayah.
    func testNameThenSurahColonAyah() {
        XCTAssertEqual(parse("Baqarah 2:255"), "2:255")
        XCTAssertEqual(parse("Al-Baqarah 2:255"), "2:255")
        XCTAssertEqual(parse("Yaseen 36:9"), "36:9")
        XCTAssertEqual(parse("An-Nas 114:1"), "114:1")
    }

    /// U18: every surah's widget title ("Al-Baqarah 2:255") parses back to itself, first and last ayah.
    func testWidgetTitleFormatRoundTripsForEverySurah() {
        for entry in ChosenAyahCatalog.surahs {
            for ayah in Set([1, entry.ayahCount]) {
                let title = ChosenAyahCatalog.reference(surah: entry.id, ayah: ayah)
                XCTAssertEqual(parse(title), "\(entry.id):\(ayah)", title)
            }
        }
    }

    /// U18: the plain number shapes the picker documents.
    func testNumericShapes() {
        XCTAssertEqual(parse("2:255"), "2:255")
        XCTAssertEqual(parse("2 255"), "2:255")
        XCTAssertEqual(parse("2.255"), "2:255")
        XCTAssertEqual(parse("36"), "36:1")
        XCTAssertEqual(parse("\u{0663}\u{0666}:\u{0669}"), "36:9")   // Arabic-Indic "36:9"
    }

    /// U18: a surah name with one number names the ayah in that surah.
    func testNameThenAyah() {
        XCTAssertEqual(parse("Baqarah 255"), "2:255")
        XCTAssertEqual(parse("surah al-baqarah ayah 255"), "2:255")
        XCTAssertEqual(parse("kursi 255"), "2:255")
        XCTAssertEqual(parse("Yaseen 9"), "36:9")
    }

    /// U18: references past the Quran's end resolve to nothing.
    func testOutOfRangeIsNil() {
        XCTAssertNil(parse("2:287"))
        XCTAssertNil(parse("115"))
        XCTAssertNil(parse("0:1"))
        XCTAssertNil(parse("An-Nas 114:7"))
        XCTAssertNil(parse(""))
        XCTAssertNil(parse("   "))
    }
}

/// The share card's reference for several ayahs (`ShareAyahSheet.referenceLabel`): runs fold to a
/// range, gaps stay listed, and the Arabic header takes Arabic-Indic digits with the Arabic comma.
final class ShareAyahReferenceLabelTests: XCTestCase {
    func testOneAyahIsItsNumber() {
        XCTAssertEqual(ShareAyahSheet.referenceLabel(ayahIDs: [7]), "7")
    }

    func testARunFoldsToARange() {
        XCTAssertEqual(ShareAyahSheet.referenceLabel(ayahIDs: [1, 2, 3, 4, 5]), "1-5")
    }

    func testGapsStayListedAndOrderIsNumeric() {
        XCTAssertEqual(ShareAyahSheet.referenceLabel(ayahIDs: [9, 1, 3, 7, 8, 10]), "1, 3, 7-10")
    }

    func testDuplicatesFold() {
        XCTAssertEqual(ShareAyahSheet.referenceLabel(ayahIDs: [2, 2, 3]), "2-3")
    }

    func testArabicDigitsAndComma() {
        XCTAssertEqual(ShareAyahSheet.referenceLabel(ayahIDs: [1, 2, 5], arabicDigits: true), "١-٢، ٥")
    }
}

/// The share card's inks and sizes (`ShareBackdrop`, `ShareAyahSheet.arabicCardScale`).
final class ShareAyahCardTests: XCTestCase {
    /// Every design's own inks clear its ground, the classic card's lit top included (its ground
    /// stopped being pure black on 2026-11-30): the words, the Arabic, the captions and the design's
    /// accent at 4.5:1, the Allah ink at 3:1, the floor `ShareInk.enforce` holds every other run to.
    func testEveryDesignsInksClearItsGround() {
        for backdrop in ShareBackdrop.allCases {
            let palette = backdrop.palette
            var inks: [(String, UIColor)] = [("text", palette.text), ("arabic", palette.arabic), ("caption", palette.caption)]
            if let accent = palette.accent { inks.append(("accent", accent)) }
            for (name, ink) in inks {
                XCTAssertGreaterThanOrEqual(ShareInk.contrast(ink, on: palette.ground), 4.5, "\(backdrop.rawValue) \(name)")
            }
            XCTAssertGreaterThanOrEqual(ShareInk.contrast(palette.allah, on: palette.ground), 3, "\(backdrop.rawValue) allah")
        }
    }

    /// The Arabic is the card's headline for a short ayah and settles toward reading size as the
    /// passage grows: never larger for more words, and never back at the old card's 1.15.
    func testArabicShrinksAsThePassageGrows() {
        var last = CGFloat.greatestFiniteMagnitude
        for words in [0, 1, 4, 9, 10, 21, 22, 45, 46, 130, 600] {
            let scale = ShareAyahSheet.arabicCardScale(words: words)
            XCTAssertLessThanOrEqual(scale, last, "\(words) words")
            XCTAssertGreaterThan(scale, 1.15, "\(words) words")
            last = scale
        }
    }

    /// A selection long enough to scroll opens the sheet tall whatever was shared last.
    func testALongSelectionOpensTall() {
        XCTAssertTrue(ShareAyahSheet.opensLarge(ayahCount: 4))
        XCTAssertTrue(ShareAyahSheet.opensLarge(ayahCount: ShareAyahSheet.imageAyahLimit + 1))
    }

    // MARK: References written out in words

    func testAReferenceInWordsBecomesAReference() {
        let cases = ["surah 2 ayah 255": "2:255", "2 ayah 255": "2:255", "al-Baqarah, verse 255": "al-Baqarah:255",
                     "Surah 2:255": "2:255", "surah baqarah 255": "baqarah:255", "سورة البقرة آية ٢٥٥": "البقرة:٢٥٥"]
        for (typed, expected) in cases { XCTAssertEqual(QuranData.referenceText(typed), expected, typed) }
        for typed in ["2:255", "ayah 5", "surah 50", "page 5", "juz 30", "mercy", "< 10 ayahs", "surah baqarah"] {
            XCTAssertEqual(QuranData.referenceText(typed), typed)
        }
    }

    /// "surah 2 ayah 255" names an ayah; "2 ayahs" asks for the surahs of two.
    @MainActor
    func testCountsAndNumbersOutOfRange() async {
        await QuranData.shared.waitUntilCoreLoaded()
        XCTAssertNil(QuranData.shared.parseSurahCountQuery(from: "surah 2 ayah 255"))
        XCTAssertNotNil(QuranData.shared.parseSurahCountQuery(from: "< 10 ayahs"))
        XCTAssertNotNil(QuranData.shared.parseSurahCountQuery(from: "7 ayahs"))
        XCTAssertNil(QuranData.shared.resolveSurahIdentifier("0"))
        XCTAssertNil(QuranData.shared.resolveSurahIdentifier("115"))
        XCTAssertEqual(QuranData.shared.resolveSurahIdentifier("10")?.id, 10)
    }

    /// 100% is the whole of it.
    func testWholePercent() {
        XCTAssertEqual(QuranData.wholePercent(6235, of: 6236), 99)
        XCTAssertEqual(QuranData.wholePercent(6236, of: 6236), 100)
        XCTAssertEqual(QuranData.wholePercent(0, of: 6236), 0)
        XCTAssertEqual(QuranData.wholePercent(1, of: 0), 0)
        XCTAssertEqual(QuranData.wholePercent(1, of: 3), 33)
    }

    /// Under Warsh the Hafs corpora, links and themes land on the same words: Ayat al-Kursi is its 2:253
    /// (up to al-Qayyum) and 2:254, and its number opens the first.
    @MainActor
    func testTheReadersNumberFollowsTheRiwayah() async throws {
        await QuranData.shared.waitUntilLoaded()
        let settings = Settings.shared
        let saved = settings.displayQiraah
        defer { settings.displayQiraah = saved }
        settings.displayQiraah = ""
        XCTAssertEqual(QiraahComparison.readerNumber(forHafs: 255, surahID: 2), 255)
        XCTAssertEqual(QiraahComparison.hafsSpan(forReader: 255, surahID: 2), 255...255)
        settings.displayQiraah = Settings.Riwayah.warsh
        try XCTSkipIf(settings.displayQiraahForArabic == nil, "Warsh is not on this device")
        let number = QiraahComparison.readerNumber(forHafs: 255, surahID: 2)
        XCTAssertEqual(number, 253)
        let opened = try XCTUnwrap(QuranData.shared.ayah(surah: 2, ayah: number)).rawArabicText(surahId: 2, qiraahOverride: settings.displayQiraah)
        XCTAssertTrue(opened.removingArabicDiacriticsAndSigns.contains("قيوم"), opened)
        for half in 253...254 { XCTAssertEqual(QiraahComparison.hafsSpan(forReader: half, surahID: 2), 255...255) }
        // Al-Fatihah's last ayah is two there: a share of both is one entry, not the same text twice.
        let resolver = ShareAyahResolver(shareQiraah: settings.displayQiraah, originQiraah: settings.displayQiraah,
                                         smartMatching: true, quranData: .shared)
        let whole = resolver.entries((1...7).map { HighlightedAyahRef(surahID: 1, ayahID: $0) })
        let texts = whole.map(\.ayah.id)
        XCTAssertEqual(Set(texts).count, texts.count)
        // Every sajdah row is a real ayah of the riwayah, once.
        let rows = QuranData.shared.sajdahAyahResults().map { "\($0.surah.id):\($0.ayah.id)" }
        XCTAssertEqual(Set(rows).count, rows.count)
        XCTAssertGreaterThanOrEqual(rows.count, 14)
    }
}
