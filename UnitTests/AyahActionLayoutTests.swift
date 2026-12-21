import XCTest
@testable import iPhone

/// The ayah actions sheet's tile rows.
///
/// The tiles sit three across in the menus' own groups (mark, study, play, text). Which tiles exist
/// depends on the riwayah, the bundled packs and Apple Intelligence, so a group's count moves, and a
/// plain three-column grid left the last tile alone beside two empty cells (Abu, 2026-11-18: "long
/// hold ayah has copy ayah on its own row which is ugly"). `AyahActionLayout` decides the rows so
/// that never happens: every row is full width, and no tile stands alone while it has neighbours.
final class AyahActionLayoutTests: XCTestCase {

    func testFullRowsStayThreeAcross() {
        XCTAssertEqual(AyahActionLayout.rowSizes(count: 3), [3])
        XCTAssertEqual(AyahActionLayout.rowSizes(count: 6), [3, 3])
        XCTAssertEqual(AyahActionLayout.rowSizes(count: 9), [3, 3, 3])
    }

    /// Two left over share the last row as halves.
    func testTwoLeftOverShareTheLastRow() {
        XCTAssertEqual(AyahActionLayout.rowSizes(count: 2), [2])
        XCTAssertEqual(AyahActionLayout.rowSizes(count: 5), [3, 2])
        XCTAssertEqual(AyahActionLayout.rowSizes(count: 8), [3, 3, 2])
    }

    /// One left over takes a tile from the row above: two rows of two, never three and one.
    func testOneLeftOverBorrowsFromTheRowAbove() {
        XCTAssertEqual(AyahActionLayout.rowSizes(count: 4), [2, 2])
        XCTAssertEqual(AyahActionLayout.rowSizes(count: 7), [3, 2, 2])
        XCTAssertEqual(AyahActionLayout.rowSizes(count: 10), [3, 3, 2, 2])
    }

    /// The pills (2026-12-09) go two across: pairs, and a group's odd one out across the whole row.
    func testPillsGoTwoAcrossWithTheOddOneWide() {
        XCTAssertEqual(AyahActionLayout.rowSizes(count: 1, columns: 2), [1])
        XCTAssertEqual(AyahActionLayout.rowSizes(count: 2, columns: 2), [2])
        XCTAssertEqual(AyahActionLayout.rowSizes(count: 5, columns: 2), [2, 2, 1])
        XCTAssertEqual(AyahActionLayout.rowSizes(count: 6, columns: 2), [2, 2, 2])
        XCTAssertEqual(AyahActionLayout.rows(of: ["a", "b", "c"], columns: 2), [["a", "b"], ["c"]])
    }

    func testNothingAndOne() {
        XCTAssertEqual(AyahActionLayout.rowSizes(count: 0), [])
        XCTAssertEqual(AyahActionLayout.rowSizes(count: 1), [1])
    }

    /// The rule as a whole: every tile is placed, no row is wider than three, and from two tiles up
    /// no row holds a single tile.
    func testNoCountLeavesATileAlone() {
        for count in 2...40 {
            let rows = AyahActionLayout.rowSizes(count: count)
            XCTAssertEqual(rows.reduce(0, +), count, "\(count) tiles: some were dropped or repeated")
            XCTAssertFalse(rows.contains(1), "\(count) tiles: a tile sits alone in \(rows)")
            XCTAssertTrue(rows.allSatisfy { (2...3).contains($0) }, "\(count) tiles: a row is too wide in \(rows)")
        }
    }

    /// A group that comes out with one tile (another riwayah on display leaves the study group with
    /// Apply Settings only) joins the group before it, so its tile has neighbours.
    func testAGroupOfOneJoinsTheGroupBeforeIt() {
        let groups = AyahActionLayout.merged([["bookmark", "highlight", "note"], ["settings"], ["select", "copy"]])
        XCTAssertEqual(groups, [["bookmark", "highlight", "note", "settings"], ["select", "copy"]])
    }

    /// With no group before it, it joins the one after.
    func testALeadingGroupOfOneJoinsTheNext() {
        let groups = AyahActionLayout.merged([["only"], ["a", "b", "c"]])
        XCTAssertEqual(groups, [["only", "a", "b", "c"]])
    }

    func testEmptyGroupsAreDropped() {
        let groups = AyahActionLayout.merged([["a", "b", "c"], [], ["d", "e"]])
        XCTAssertEqual(groups, [["a", "b", "c"], ["d", "e"]])
    }

    /// A single group of one has nowhere to go and stays.
    func testALoneGroupOfOneStays() {
        XCTAssertEqual(AyahActionLayout.merged([["only"]]), [["only"]])
        XCTAssertEqual(AyahActionLayout.merged([[String]]()), [])
    }

    /// Splitting a group's tiles into its rows keeps their order.
    func testRowsKeepTheTilesInOrder() {
        XCTAssertEqual(AyahActionLayout.rows(of: ["a", "b", "c", "d", "e"]), [["a", "b", "c"], ["d", "e"]])
        XCTAssertEqual(AyahActionLayout.rows(of: ["a", "b", "c", "d"]), [["a", "b"], ["c", "d"]])
        XCTAssertEqual(AyahActionLayout.rows(of: [String]()), [])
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

    /// The pills in a pair take one size too, and a count beside a title counts against its line.
    func testPairedPillsShareOneSizeThatFits() {
        let base = AyahSheetMetrics.titleBase(.subheadline)
        XCTAssertEqual(AyahSheetPillLabel.pairedTitleSize(for: [("See Tafsir", false), ("Surah Info", false)], rowWidth: phoneRow), base)
        let long = AyahSheetPillLabel.pairedTitleSize(for: [("See Tafsir", false), ("Vergleiche diesen Vers genau", false)], rowWidth: phoneRow)
        XCTAssertLessThan(long, base)
        XCTAssertGreaterThanOrEqual(long, 10.5)
        let plain = AyahSheetPillLabel.pairedTitleSize(for: [("Summarize with AI", false)], rowWidth: phoneRow)
        let counted = AyahSheetPillLabel.pairedTitleSize(for: [("Summarize with AI", true)], rowWidth: phoneRow)
        XCTAssertLessThan(counted, plain)
    }
}
