import XCTest
@testable import iPhone

/// The back button's one rule (2026-10-23, "be consistent with going back and forward"): a lone tap
/// restarts what is playing, a second tap within 1.5 s goes back one, in every playback mode and from
/// Control Center. `QuranPlayer.consumeBackTap(at:)` is the counter every mode asks; each test ends on
/// a consumed pair so the shared player's counter is clean for the next.
final class QuranPlayerBackTapTests: XCTestCase {
    func testSecondTapWithinWindowGoesBackAndResets() {
        let player = QuranPlayer.shared
        let t0 = Date(timeIntervalSinceReferenceDate: 1_000_000)
        XCTAssertFalse(player.consumeBackTap(at: t0), "a lone tap restarts")
        XCTAssertTrue(player.consumeBackTap(at: t0.addingTimeInterval(1.0)), "a second tap within 1.5 s goes back")
        // The pair is consumed: the next tap is a first tap again, however soon it lands.
        XCTAssertFalse(player.consumeBackTap(at: t0.addingTimeInterval(1.1)), "after going back, the next tap restarts")
        XCTAssertTrue(player.consumeBackTap(at: t0.addingTimeInterval(1.2)))
    }

    func testTapOutsideWindowIsAFirstTapAgain() {
        let player = QuranPlayer.shared
        let t0 = Date(timeIntervalSinceReferenceDate: 2_000_000)
        XCTAssertFalse(player.consumeBackTap(at: t0))
        XCTAssertFalse(player.consumeBackTap(at: t0.addingTimeInterval(1.6)), "1.6 s later is a fresh first tap")
        XCTAssertTrue(player.consumeBackTap(at: t0.addingTimeInterval(1.6 + 1.4)), "and its own second tap goes back")
    }

    func testQuickDoubleTapGoesBack() {
        let player = QuranPlayer.shared
        let t0 = Date(timeIntervalSinceReferenceDate: 3_000_000)
        XCTAssertFalse(player.consumeBackTap(at: t0))
        // 0.15 s apart: the old ayah path ignored a second tap this soon, so a quick double tap only
        // restarted; the shared rule honours it, as the surah mode always did.
        XCTAssertTrue(player.consumeBackTap(at: t0.addingTimeInterval(0.15)))
    }

    // MARK: What plays next (2026-12-25)

    /// A reciter who recorded only some surahs: playing on goes to the next one they have.
    func testPlayingOnSkipsTheSurahsAReciterNeverRecorded() {
        let recorded: Set<Int> = [1, 2, 5, 114]
        XCTAssertEqual(QuranPlayer.recordedSurah(from: 1, step: 1, carries: recorded.contains), 2)
        XCTAssertEqual(QuranPlayer.recordedSurah(from: 2, step: 1, carries: recorded.contains), 5)
        XCTAssertEqual(QuranPlayer.recordedSurah(from: 5, step: 1, carries: recorded.contains), 114)
        XCTAssertEqual(QuranPlayer.recordedSurah(from: 5, step: -1, carries: recorded.contains), 2)
        XCTAssertNil(QuranPlayer.recordedSurah(from: 114, step: 1, carries: recorded.contains))
        XCTAssertNil(QuranPlayer.recordedSurah(from: 1, step: -1, carries: recorded.contains))
        XCTAssertNil(QuranPlayer.recordedSurah(from: 3, step: 1) { _ in false }, "no surah left to go to")
    }

    /// One recitation is one row of the listening history, however many ayahs it runs over.
    func testOneRecitationDoesNotFillTheHistory() throws {
        let one = try XCTUnwrap(reciters.first)
        let two = try XCTUnwrap(reciters.first { $0.name != one.name })
        func heard(_ surah: Int, _ ayah: Int, _ reciter: Reciter) -> LastListenedAyah {
            LastListenedAyah(surahNumber: surah, surahName: "", ayahNumber: ayah, reciter: reciter)
        }
        XCTAssertTrue(QuranPlayer.runsOn(from: heard(2, 10, one), to: heard(2, 11, one), recitingOn: true))
        XCTAssertTrue(QuranPlayer.runsOn(from: heard(2, 286, one), to: heard(3, 1, one), recitingOn: true))
        XCTAssertFalse(QuranPlayer.runsOn(from: heard(2, 10, one), to: heard(2, 11, one), recitingOn: false), "tapped, not played on")
        XCTAssertFalse(QuranPlayer.runsOn(from: heard(2, 10, one), to: heard(2, 200, one), recitingOn: true))
        XCTAssertFalse(QuranPlayer.runsOn(from: heard(2, 10, one), to: heard(2, 11, two), recitingOn: true))
        XCTAssertFalse(QuranPlayer.runsOn(from: heard(2, 10, one), to: heard(18, 1, one), recitingOn: true))
    }
}
