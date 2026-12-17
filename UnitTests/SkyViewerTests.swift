import XCTest
@testable import iPhone

/// The sky full screen (`SkyViewer`): where the sun and the moon are at a moment, and the paths they take.
final class SkyViewerTests: XCTestCase {

    private let midnight = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private func at(_ day: Int, _ hour: Double) -> Date { midnight.addingTimeInterval(Double(day) * 86_400 + hour * 3600) }

    /// Five winter days, sunrise at 7 and sunset at 17.
    private var almanac: SkyAlmanac {
        let names: [(String, Double, Bool)] = [("Fajr", 5.5, true), ("Shurooq", 7, true), ("Dhuha", 8, false), ("Dhuhr", 12.2, true),
                                               ("Asr", 14.5, true), ("Maghrib", 17, true), ("Isha", 18.5, true)]
        return SkyAlmanac(
            days: (-2...2).map { .init(sunrise: at($0, 7), sunset: at($0, 17)) },
            stops: (-2...2).flatMap { day in
                names.map { .init(key: $0.0, name: $0.0, image: "sun.max", time: at(day, $0.1), isOnPath: $0.2) }
            }
        )
    }

    func testTheDayRunsFromSunriseToSunsetAndTheNightFromSunsetToSunrise() {
        let noon = almanac.place(of: at(0, 12))
        XCTAssertTrue(noon.isDay)
        XCTAssertEqual(noon.sun, 0.5, accuracy: 0.0001)
        let evening = almanac.place(of: at(0, 19)), early = almanac.place(of: at(1, 5))
        XCTAssertFalse(evening.isDay)
        XCTAssertEqual(evening.moon, 2 / 14, accuracy: 0.0001)
        XCTAssertEqual(early.nightStart, evening.nightStart, "midnight is the middle of one night")
        XCTAssertEqual(early.moon, 12 / 14, accuracy: 0.0001)
    }

    /// The whole point of two paths: dragged through two days, neither the light nor a marker that is in
    /// sight ever jumps.
    func testNothingInSightJumpsAnywhereInTheCycle() {
        let layout = SkyViewerLayout(size: CGSize(width: 402, height: 874), safeTop: 62)
        var last: (sun: CGPoint, moon: CGPoint, day: Double, height: Double)?
        for minute in stride(from: 0.0, through: 48 * 60, by: 2) {
            let place = almanac.place(of: at(-1, minute / 60))
            let sun = layout.arch(lasting: place.day.length).point(place.sun)
            let moon = layout.arch(lasting: place.nightLength).point(place.moon)
            let day = place.curve.daylightPresence(at: place.fraction), height = place.curve.height(at: place.fraction)
            if let last {
                XCTAssertEqual(height, last.height, accuracy: 0.02, "the sun's height at minute \(minute)")
                XCTAssertEqual(day, last.day, accuracy: 0.25, "the turn between day and night at minute \(minute)")
                if day > 0, last.day > 0 { XCTAssertLessThan(hypot(sun.x - last.sun.x, sun.y - last.sun.y), 8, "sun, minute \(minute)") }
                if day < 1, last.day < 1 { XCTAssertLessThan(hypot(moon.x - last.moon.x, moon.y - last.moon.y), 8, "moon, minute \(minute)") }
            }
            last = (sun, moon, day, height)
        }
    }

    func testAPathRisesFromTheGroundToItsTopAndBack() {
        for share in [0.02, 0.3, 0.5, 0.7, 0.98] {
            let arch = SkyArch(left: 30, right: 370, foot: 560, peak: 260, share: share)
            XCTAssertEqual(arch.point(0).y, 560, accuracy: 0.01)
            XCTAssertEqual(arch.point(1).y, 560, accuracy: 0.01)
            XCTAssertEqual(arch.point(0.5).y, 260, accuracy: 0.01)
            XCTAssertGreaterThan(arch.point(1.05).y, 560, "under the ground once it has set")
            XCTAssertEqual(arch.track(from: 200).map(\.y).min() ?? 0, 60, accuracy: 0.01)
        }
    }

    func testEachPathCarriesItsOwnPrayers() {
        let place = almanac.place(of: at(0, 12)), night = almanac.place(of: at(0, 20))
        XCTAssertEqual(almanac.stops(from: place.day.sunrise, to: place.day.sunset).map(\.key), ["Shurooq", "Dhuhr", "Asr", "Maghrib"],
                       "the optional times are named as the sun passes, not marked")
        XCTAssertEqual(almanac.stops(from: night.nightStart, to: night.nightEnd).map(\.key), ["Maghrib", "Isha", "Fajr", "Shurooq"])
        XCTAssertEqual(almanac.stop(at: at(1, 2))?.key, "Isha", "after midnight it is still last night's Isha")
    }

    /// The ground, the path and the words never run into each other, from the smallest phone to an iPad,
    /// upright and on its side.
    func testEverythingHasRoomOnEveryScreen() {
        for (size, safeTop) in [(CGSize(width: 320, height: 568), 20.0), (CGSize(width: 402, height: 874), 62), (CGSize(width: 440, height: 956), 62),
                                (CGSize(width: 874, height: 402), 0), (CGSize(width: 1032, height: 1376), 24), (CGSize(width: 1376, height: 1032), 24)] {
            let layout = SkyViewerLayout(size: size, safeTop: safeTop)
            XCTAssertGreaterThanOrEqual(layout.groundY - layout.peakY, 60, "\(size)")
            XCTAssertGreaterThan(size.height - layout.groundY, 100, "room for the countdown on \(size)")
            let spans = layout.spans
            XCTAssertGreaterThanOrEqual(spans.west.lowerBound, 0, "\(size)")
            XCTAssertLessThan(spans.west.upperBound, spans.east.lowerBound, "\(size)")
            XCTAssertLessThanOrEqual(spans.east.upperBound, size.width, "\(size)")
        }
    }
}
