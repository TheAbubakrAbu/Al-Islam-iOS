import XCTest
@testable import iPhone

/// Places named by the Hafs count opened and shared under a riwayah that counts otherwise: a link, a theme or a
/// reminder lands on its own words, and a share carries the whole of the ayah in both of its languages.
@MainActor
final class AyahCountCrossingTests: XCTestCase {
    private let settings = Settings.shared
    private let warsh = Settings.Riwayah.warsh

    override func setUp() async throws {
        try await super.setUp()
        for _ in 0..<150 where QuranData.shared.quran.count < 114 { try await Task.sleep(nanoseconds: 200_000_000) }
        let riwayah = settings.displayQiraah
        addTeardownBlock { @MainActor in Settings.shared.displayQiraah = riwayah }
        settings.displayQiraah = ""
    }

    private func ref(_ surah: Int, _ ayah: Int) -> HighlightedAyahRef { HighlightedAyahRef(surahID: surah, ayahID: ayah) }

    private func resolver(read: String, share: String) -> ShareAyahResolver {
        ShareAyahResolver(shareQiraah: share, originQiraah: read, smartMatching: true, quranData: .shared)
    }

    func testAHafsTargetSurvivesTheTripThroughANotification() {
        for target in [QuranOpenTarget.hafsAyah(2, 285), .hafsAyah(2, 285, through: 286), .ayah(18, 10), .surah(67), .tab] {
            XCTAssertEqual(QuranOpenTarget(encoded: target.encoded), target)
        }
        XCTAssertNil(QuranOpenTarget(encoded: "hafs:2"))
        XCTAssertNil(QuranOpenTarget(encoded: "hafs:2:x"))
    }

    func testAyatAlKursiIsTwoAyahsInWarsh() {
        XCTAssertEqual(QiraahComparison.readerSpan(forHafs: 255, surahID: 2), 255...255)
        settings.displayQiraah = warsh
        XCTAssertEqual(QiraahComparison.readerSpan(forHafs: 255, surahID: 2), 253...254)
        XCTAssertEqual(QiraahComparison.readerSpan(forHafs: 256, surahID: 2), 255...255)
    }

    /// The juz table counts as Hafs does; its rows say and open the reader's own number.
    func testAJuzBeginsAndEndsAtTheReadersOwnNumber() async throws {
        for _ in 0..<150 where QuranData.shared.juzSections.count < 30 { try await Task.sleep(nanoseconds: 200_000_000) }
        func ends(_ juz: Int) throws -> [Int] {
            try XCTUnwrap(QuranData.shared.juzSections.first { $0.juz.id == juz }).rows.compactMap(\.readerAyah)
        }
        XCTAssertEqual(try ends(2), [142, 252])
        XCTAssertEqual(try ends(3), [253, 92])
        settings.displayQiraah = warsh
        XCTAssertEqual(try ends(2), [141, 250])
        XCTAssertEqual(try ends(3).first, 251)
        let opened = try XCTUnwrap(QuranData.shared.ayah(surah: 2, ayah: 251))
        let words = opened.displayArabicText(surahId: 2, clean: true)
        XCTAssertTrue(words.contains("تلك"), words)
    }

    func testAnAyahWarshReadsOutOfTwoKeepsBothTranslations() throws {
        let entry = try XCTUnwrap(resolver(read: warsh, share: warsh).entries([ref(2, 1)]).first)
        XCTAssertEqual(entry.hafsAyahs.map(\.id), [1, 2], "Alif Lam Meem, and This is the Book")
    }

    func testAnAyahWarshReadsOutOfTwoIsBothWhenSharedAsHafs() {
        let entries = resolver(read: warsh, share: "").entries([ref(2, 1)])
        XCTAssertEqual(entries.map(\.ayah.id), [1, 2])
        XCTAssertEqual(entries.map { $0.hafsAyahs.map(\.id) }, [[1], [2]])
    }

    func testTheTwoHalvesOfAyatAlKursiAreSharedOnce() {
        let entries = resolver(read: warsh, share: "").entries([ref(2, 253), ref(2, 254)])
        XCTAssertEqual(entries.map(\.ayah.id), [255])
    }

    func testAShareIsNeverWithoutWords() {
        var none = ShareSettings()
        (none.arabic, none.transliteration, none.englishSaheeh, none.englishMustafa, none.other) = (false, false, false, false, false)
        XCTAssertTrue(none.carryingWords.arabic)
        var english = none
        english.englishSaheeh = true
        XCTAssertFalse(english.carryingWords.arabic, "what was chosen stays as it was chosen")

        var options = HadithShareOptions()
        (options.arabic, options.english) = (false, true)
        let arabicOnly = options.within(arabic: true, english: false)
        XCTAssertTrue(arabicOnly.arabic)
        XCTAssertFalse(arabicOnly.english)
        XCTAssertEqual(options.within(arabic: true, english: true), options)
        options.english = false
        XCTAssertEqual(options.within(arabic: true, english: true), options, "the reference alone is a choice")
    }

    func testAnUntitledEntrySaysItsFirstLineOnce() {
        let entry = JournalEntry(text: "Read al-Mulk tonight.\nA page a day.")
        let shared = JournalEntryView.shareText(entry)
        XCTAssertEqual(shared.components(separatedBy: "Read al-Mulk tonight.").count - 1, 1, shared)
        let titled = JournalEntryView.shareText(JournalEntry(title: "Tonight", text: "Read al-Mulk."))
        XCTAssertTrue(titled.hasPrefix("Tonight\n"), titled)
    }
}
