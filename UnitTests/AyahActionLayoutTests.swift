import XCTest
@testable import iPhone

/// The panel of actions under the strips in the ayah and hadith hold sheets.
///
/// Which actions exist depends on the riwayah, the hadith, the bundled packs and Apple Intelligence, so
/// their number moves, and a plain grid left the last one alone (Abu, 2026-11-18: "long hold ayah has copy
/// ayah on its own row which is ugly"). `AyahActionLayout` picks the columns so that never happens.
final class AyahActionLayoutTests: XCTestCase {
    /// The strip's four columns once there is more than one row, and never an action alone on one: what every riwayah, pack
    /// and hadith can leave the panel with.
    func testThePanelsColumns() {
        XCTAssertEqual((1...10).map(AyahActionLayout.panelColumns), [1, 2, 3, 4, 5, 4, 4, 4, 3, 4])
        for count in 2...12 {
            let columns = AyahActionLayout.panelColumns(count: count)
            XCTAssertLessThanOrEqual(columns, 5, "\(count)")
            XCTAssertNotEqual(count % columns, 1, "\(count) actions leave one alone")
        }
        XCTAssertEqual(AyahActionLayout.panelColumns(count: 0), 1)
        // What an ayah and a hadith usually have stands in the strip's own columns, on both sheets.
        for count in 6...8 { XCTAssertEqual(AyahActionLayout.panelColumns(count: count), AyahActionLayout.columns) }
    }

    // MARK: One size for a row's titles

    /// The default phone's row: 402 pt less the sheet's inset and padding.
    private let phoneRow: CGFloat = 362

    /// Side by side, labels shrink as one or not at all: the English titles keep the caption's size, and a
    /// word too long for its fifth of the row (German's "Wiederholen") takes the whole strip down with it.
    func testAStripsTitlesShareOneSizeThatFits() {
        let english = ActionStripLabel.titleSize(for: ["Play This", "Play From", "Repeat Ayah", "Custom Range", "Word by Word"], rowWidth: phoneRow)
        XCTAssertEqual(english, AyahSheetMetrics.titleBase(.caption1), "the English strip shrank")

        let longest = "Wiederholungsmodus"
        let long = ActionStripLabel.titleSize(for: ["Ab hier", longest, "Bereich", "Stoppen", "Notiz"], rowWidth: phoneRow)
        XCTAssertLessThan(long, english)
        XCTAssertGreaterThanOrEqual(long, 8.5)
        // Two words break onto two lines, so together they ask for no more than the longer one.
        XCTAssertEqual(ActionStripLabel.titleSize(for: ["Repeat Repeat"], rowWidth: 60),
                       ActionStripLabel.titleSize(for: ["Repeat"], rowWidth: 60))
    }

    /// A strip's title of two words or more is drawn on two lines, broken where the longer line is
    /// shortest; one word stays on one line.
    func testAStripsTitlesBreakOntoTwoLines() {
        XCTAssertEqual(ActionStripLabel.lines("Play This"), ["Play", "This"])
        XCTAssertEqual(ActionStripLabel.lines("Repeat Ayah"), ["Repeat", "Ayah"])
        XCTAssertEqual(ActionStripLabel.lines("Custom Range"), ["Custom", "Range"])
        XCTAssertEqual(ActionStripLabel.lines("Word by Word").count, 2)
        XCTAssertEqual(ActionStripLabel.lines("Repeat"), ["Repeat"])
        // Three words: the break that leaves the longer line shortest, not always after the first word.
        XCTAssertEqual(ActionStripLabel.lines("A B Wiederholung"), ["A B", "Wiederholung"])
        XCTAssertEqual(ActionStripLabel.lines("Lire à partir"), ["Lire à", "partir"])
    }

    /// A panel's titles share one size across its rows, measured by its columns: eight in four columns
    /// have the room of four side by side, not of eight.
    func testAPanelsTitlesShareOneSizeThatFits() {
        let ayah = ["See Tafsīr", "Sūrah Info", "Similar Āyahs", "Mutashābihāt", "Compare Āyah", "Summarize with AI",
                    "Select Text", "Select Āyahs"]
        let hadith = ["See Explanation", "Chain of Narrators", "Tree of Narrators", "Similar Hadiths", "Open on Sunnah.com",
                      "Summarize with AI", "Select Text", "Select Hadiths"]
        for titles in [ayah, hadith] {
            XCTAssertEqual(ActionStripLabel.titleSize(for: titles, columns: 4, rowWidth: phoneRow), AyahSheetMetrics.titleBase(.caption1))
            XCTAssertLessThan(ActionStripLabel.titleSize(for: titles, rowWidth: phoneRow), AyahSheetMetrics.titleBase(.caption1))
        }
    }

    // MARK: How tall a sheet opens, and what it folds

    /// A sheet you came to read opens at full height; one you came to act in opens as tall as it needs.
    func testReadingSheetsOpenAtFullHeight() {
        for sheet in [AyahSecondarySheet.tafsir, .similarAyahs, .mutashabihat, .qiraah, .translations, .selectText, .surahInfo, .reciter] {
            XCTAssertTrue(sheet.opensLarge, sheet.rawValue)
        }
        for sheet in [AyahSecondarySheet.customRange, .note, .summarize] { XCTAssertFalse(sheet.opensLarge, sheet.rawValue) }
    }

    /// Ayat al-Kursi filled its own sheet and left Play, Bookmark, Note, Copy and Share off the screen: a long ayah starts
    /// with its English folded, a short one never does, and folding makes the card shorter.
    @MainActor
    func testALongAyahFoldsItsTranslationsAndAShortOneDoesNot() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .phone, "phones only")
        func ayah(_ surah: Int, _ number: Int) throws -> (Surah, Ayah) {
            let found = try XCTUnwrap(QuranData.shared.quran.first { $0.id == surah })
            return (found, try XCTUnwrap(found.ayahs.first { $0.id == number }))
        }
        for (surah, number) in [(2, 255), (2, 282)] {
            let (s, a) = try ayah(surah, number)
            XCTAssertTrue(AyahActionsSheet.foldsTranslations(surah: s, ayah: a), "\(surah):\(number)")
            let request = AyahRowSheetRequest(surah: s, ayah: a, kind: .actions)
            XCTAssertTrue(request.foldsTranslations && request.opensLarge, "\(surah):\(number)")
            XCTAssertFalse(AyahRowSheetRequest(surah: s, ayah: a, kind: .secondary(.note)).foldsTranslations)
            let whole = AyahPreviewCard(surah: s, ayahs: [a]).estimatedHeight(width: phoneRow)
            let folded = AyahPreviewCard(surah: s, ayahs: [a], foldsTranslations: true).estimatedHeight(width: phoneRow)
            XCTAssertLessThan(folded, whole, "\(surah):\(number)")
        }
        for (surah, number) in [(1, 2), (112, 1), (108, 1), (2, 20)] {
            let (s, a) = try ayah(surah, number)
            XCTAssertFalse(AyahActionsSheet.foldsTranslations(surah: s, ayah: a), "\(surah):\(number)")
        }
    }
}
