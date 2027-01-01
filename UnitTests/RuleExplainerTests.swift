import XCTest
@testable import iPhone

/// The tap that explains a rule or a sign (RuleExplainer.swift), Adhan Stats for another city
/// (AdhanStatsPlace.swift), and the one Arabic font (Settings.setOneArabicFont), all 2026-12-21.
@MainActor
final class RuleExplainerTests: XCTestCase {

    // MARK: Rules and signs

    /// Every rule a word card can list opens a card: an id the Legend does not have would leave the row
    /// opening its lesson, or doing nothing, with no other sign that a name had changed.
    func testEveryRuleOnAWordHasACard() async throws {
        await QuranData.shared.waitUntilLoaded()
        let store = TajweedStore.legendExamples
        var seen = Set<String>()
        for number in [1, 2, 19, 36, 50, 55, 75, 96, 97, 112, 113, 114] {
            let surah = try XCTUnwrap(QuranData.shared.quran.first { $0.id == number })
            for ayah in surah.ayahs.prefix(60) {
                let text = ayah.rawArabicText(surahId: number, qiraahOverride: "")
                for (token, range) in WordTokens.ranges(in: text).enumerated() {
                    let place = "\(number):\(ayah.id) word \(token + 1)"
                    let causes = store.ruleCauses(surah: number, ayah: ayah.id, text: text, wordRange: range)
                    for rule in store.wordRules(surah: number, ayah: ayah.id, text: text, wordRange: range) {
                        let id = try XCTUnwrap(rule.legendRuleID(cause: causes[rule]), "\(place): \(rule)")
                        XCTAssertTrue(ExplainedTerm.rule(id).isListed, "\(place): \(id)")
                        seen.insert(id)
                    }
                    for weight in store.letterWeights(text: text, wordRange: range) {
                        XCTAssertTrue(ExplainedTerm.rule(weight.legendRuleID).isListed, "\(place): \(weight.legendRuleID)")
                        seen.insert(weight.legendRuleID)
                    }
                    for note in store.readingNotes(surah: number, ayah: ayah.id, text: text, wordRange: range) {
                        guard let id = note.legendRuleID else { continue }
                        XCTAssertTrue(ExplainedTerm.rule(id).isListed, "\(place): \(id)")
                        seen.insert(id)
                    }
                }
            }
        }
        XCTAssertGreaterThan(seen.count, 30, "the sample is too narrow to mean anything: \(seen.sorted())")
        XCTAssertFalse(ExplainedTerm.rule("noSuchRule").isListed)
        for sign in StopSignInfo.all { XCTAssertTrue(ExplainedTerm.sign(sign.key).isListed) }
    }

    // MARK: Another city

    /// Makkah and Tokyo each read on their own clock: Dhuhr near the middle of the day in both, though
    /// their clocks stand six hours apart, and the sun's height at that Dhuhr is the day's highest.
    func testAnotherCityKeepsItsOwnClock() throws {
        let tokyo = Location(city: "Tokyo", latitude: 35.6762, longitude: 139.6503)
        for location in [StatsPlace.sacred[0], tokyo] {
            let place = StatsPlace.at(location)
            let day = try XCTUnwrap(SunDay.make(settings: Settings.shared, location: location, place: place))
            let dhuhr = try XCTUnwrap(day.marker("Dhuhr")).date
            let hours = dhuhr.timeIntervalSince(day.anchor) / 3600
            XCTAssertEqual(hours, 12, accuracy: 1, location.city)
            XCTAssertEqual(day.sun(at: dhuhr).altitude, day.samples.map(\.altitude).max() ?? 0, accuracy: 0.5, location.city)
            XCTAssertEqual(day.markers.map(\.key), ["Fajr", "Shurooq", "Dhuhr", "Asr", "Maghrib", "Isha"], location.city)
        }
        XCTAssertEqual(StatsPlace.at(tokyo).zone.identifier, "Asia/Tokyo")
        XCTAssertEqual(StatsPlace.at(StatsPlace.sacred[0]).zone.identifier, "Asia/Riyadh")
    }

    /// The reader's own place is untouched by all of this: no city given, no clock moved.
    func testTheReadersOwnDayIsNotMoved() throws {
        let day = try XCTUnwrap(SunDay.make(settings: Settings.shared, location: StatsPlace.sacred[0]))
        XCTAssertEqual(day.shift, 0)
    }

    /// The ring of the day's five prayers has a colour for each, and a finger on a prayer's arc reads that prayer.
    @MainActor
    func testTheRingOfTheFivePrayersReadsEachOne() throws {
        let day = try XCTUnwrap(SunDay.make(settings: Settings.shared, location: StatsPlace.sacred[0]))
        XCTAssertEqual(day.windows.count, 5)
        for window in day.windows {
            XCTAssertNotNil(FivePrayersRing.paints[window.id], window.id)
            let middle = window.start.addingTimeInterval(window.end.timeIntervalSince(window.start) / 2)
            XCTAssertEqual(day.windows.first { $0.contains(day.date(atClockAngle: day.clockAngle(middle))) }?.id, window.id)
        }
    }

    // MARK: One Arabic font

    /// On, the Hadith and Islam tabs follow the Quran's font as it changes; off, the reader's own font
    /// for them comes back.
    func testOneFontFollowsTheQuranAndGivesTheOldOneBack() {
        let settings = Settings.shared
        let (one, quran, islam) = (settings.oneArabicFont, settings.fontArabic, settings.islamArabicFace)
        defer {
            settings.setOneArabicFont(false)
            settings.fontArabic = quran
            settings.islamArabicFace = islam
            settings.oneArabicFont = one
        }
        settings.setOneArabicFont(false)
        settings.fontArabic = Settings.hafsUthmaniFontName
        settings.islamArabicFace = .basic
        settings.setOneArabicFont(true)
        XCTAssertEqual(settings.islamArabicFace, .uthmani, "turned on, it takes the Quran's font")
        settings.fontArabic = Settings.indopakFontName
        XCTAssertEqual(settings.islamArabicFace, .indopak, "and follows it when it changes")
        settings.setOneArabicFont(false)
        XCTAssertEqual(settings.islamArabicFace, .basic, "turned off, the reader's own font is back")
        settings.setOneArabicFont(true)
        settings.islamArabicFace = .kufi
        XCTAssertFalse(settings.oneArabicFont, "a font picked for this side alone stops the sharing")
        XCTAssertEqual(settings.islamArabicFace, .kufi)
    }
}
