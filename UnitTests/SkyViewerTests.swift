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

    // MARK: Dragging

    private let arch = SkyArch(left: 30, right: 370, foot: 560, peak: 260, share: 10.0 / 24)

    /// Where a marker that stood at `t` ends up after a finger has made these moves, the way
    /// `SkyViewerPage.drag` adds them up.
    private func dragged(from t: Double, _ moves: [CGVector]) -> Double {
        var t = t, way = CGVector.zero
        for move in moves {
            way = CGVector(dx: way.dx * 0.8 + move.dx, dy: way.dy * 0.8 + move.dy)
            t += arch.travel(from: t, by: move, way: way)
        }
        return t
    }

    func testSidewaysTheMarkerKeepsUpWithTheFinger() {
        XCTAssertEqual(dragged(from: 0.2, Array(repeating: CGVector(dx: 2, dy: 0), count: 85)), 0.7, accuracy: 0.0001)
        XCTAssertEqual(dragged(from: 0.2, Array(repeating: CGVector(dx: -2, dy: 0), count: 68)), -0.2, accuracy: 0.0001,
                       "and on past the ground, into the other half of the day")
    }

    /// Up lifts it and down lowers it, on both sides of the sky: no drag does nothing.
    func testUpAndDownLiftAndLowerTheMarker() {
        for t in [0.1, 0.3, 0.48, 0.52, 0.7, 0.9] {
            let up = dragged(from: t, Array(repeating: CGVector(dx: 0, dy: -2), count: 20))
            let down = dragged(from: t, Array(repeating: CGVector(dx: 0, dy: 2), count: 20))
            XCTAssertGreaterThan(arch.rise(up), arch.rise(t), "up from \(t)")
            XCTAssertLessThan(arch.rise(down), arch.rise(t), "down from \(t)")
            XCTAssertGreaterThan(abs(down - t) * 340, 8, "down from \(t) is a movement to be seen")
        }
        XCTAssertGreaterThan(dragged(from: 0.5, [CGVector(dx: 0, dy: 20)]), 0.5, "from the very top, down the evening's side")
    }

    /// However far it is pulled, it neither goes over the top nor under the ground and up the other side.
    func testUpAndDownStopAtTheTopAndAtTheGround() {
        for t in [0.02, 0.3, 0.7, 0.98] {
            let up = dragged(from: t, Array(repeating: CGVector(dx: 0, dy: -5), count: 400))
            let down = dragged(from: t, Array(repeating: CGVector(dx: 0, dy: 5), count: 400))
            XCTAssertEqual(up, 0.5, accuracy: 0.0001)
            XCTAssertEqual(down, t < 0.5 ? 0.001 : 0.999, accuracy: 0.0001)
        }
    }

    /// A finger that takes the sun and follows its path has it underneath all the way.
    func testAFingerFollowingThePathKeepsTheMarker() {
        let from = 0.08, to = 0.92, steps = 220
        let points = (0...steps).map { arch.point(from + (to - from) * Double($0) / Double(steps)) }
        let moves = zip(points, points.dropFirst()).map { CGVector(dx: $1.x - $0.x, dy: $1.y - $0.y) }
        var t = from, way = CGVector.zero
        for (index, move) in moves.enumerated() {
            way = CGVector(dx: way.dx * 0.8 + move.dx, dy: way.dy * 0.8 + move.dy)
            t += arch.travel(from: t, by: move, way: way)
            XCTAssertEqual(arch.point(t).x, points[index + 1].x, accuracy: 12, "step \(index)")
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

    /// How high the sun gets is said inside its arc: never on the arc, on a prayer's name or on the land, wherever
    /// the season puts Asr.
    func testTheSunsHeightHasRoomInsideItsArc() {
        let words = [CGSize(width: 210, height: 32), CGSize(width: 170, height: 48), CGSize(width: 140, height: 48)]
        for (size, safeTop) in [(CGSize(width: 402, height: 874), 62.0), (CGSize(width: 440, height: 956), 62), (CGSize(width: 874, height: 402), 0),
                                (CGSize(width: 1032, height: 1376), 24)] {
            let layout = SkyViewerLayout(size: size, safeTop: safeTop), land = layout.groundY - 74 * layout.scale
            for hours in stride(from: 8.0, through: 16, by: 1) {
                let arch = layout.arch(lasting: hours * 3600), top = arch.point(0.5)
                for asr in stride(from: 0.7, through: 0.9, by: 0.02) {
                    let dot = arch.point(asr)
                    let names = [CGRect(x: top.x - 30, y: top.y + 21, width: 60, height: 34), CGRect(x: dot.x - 76, y: dot.y - 15, width: 56, height: 34)]
                    guard let place = arch.room(for: words, over: land, clearOf: names) else {
                        XCTFail("no room on \(size), a day of \(hours) hours, Asr at \(asr)"); continue
                    }
                    XCTAssertFalse(names.contains(where: place.intersects), "\(size), \(hours) hours, Asr at \(asr)")
                    XCTAssertLessThanOrEqual(place.maxY, land)
                    XCTAssertGreaterThan(arch.halfWidth(at: place.minY), place.width / 2)
                }
            }
            let arch = layout.arch(lasting: 10 * 3600)
            for t in [0.1, 0.3, 0.45] { XCTAssertEqual(arch.halfWidth(at: arch.point(t).y), arch.point(0.5).x - arch.point(t).x, accuracy: 0.01) }
        }
    }
}

/// Turning the Earth full screen (`EarthGlobeController`): the moon's way, each direction on its own.
@MainActor
final class EarthTurnTests: XCTestCase {

    private let radius = 180.0

    /// Abu, 2026-12-19: "ill scroll horizontal and it adds a weird vertical glitch". It held the place under
    /// the finger, which on a tilted globe takes a tip of up to 34 degrees for a level drag.
    func testALevelDragNeverTipsTheEarth() {
        for latitude in [-60.0, 0, 33.7, 51, 70] {
            var place = FlightCoordinate(latitude: latitude, longitude: 0)
            for _ in 0..<100 { place = EarthGlobeController.turned(place, by: SIMD2(2, 0), radius: radius) }
            XCTAssertEqual(place.latitude, latitude, "resting at \(latitude)")
            XCTAssertLessThan(place.longitude, -60, "and it does turn")
        }
    }

    func testAnUprightDragOnlyTips() {
        let place = EarthGlobeController.turned(FlightCoordinate(latitude: 20, longitude: 40), by: SIMD2(0, 60), radius: radius)
        XCTAssertEqual(place.longitude, 40)
        XCTAssertEqual(place.latitude, 20 + 60 * 180 / .pi / radius, accuracy: 0.0001, "the middle keeps up with the finger")
        let over = EarthGlobeController.turned(place, by: SIMD2(0, 4000), radius: radius)
        XCTAssertEqual(over.latitude, EarthGlobeController.maxLatitude, "and it stops short of the pole")
    }

    /// There and back is where it started, whatever the zoom.
    func testADragBackUndoesADrag() {
        let start = FlightCoordinate(latitude: 33.7, longitude: -117.8)
        let there = EarthGlobeController.turned(start, by: SIMD2(80, 0), radius: radius * 3)
        let back = EarthGlobeController.turned(there, by: SIMD2(-80, 0), radius: radius * 3)
        XCTAssertEqual(back.longitude, start.longitude, accuracy: 0.0001)
    }

    func testAPinchInTheMiddleOnlyZoomsAndOneAtTheSideBringsItIn() {
        let start = FlightCoordinate(latitude: 20, longitude: 40)
        let middle = EarthGlobeController.zoomed(start, around: SIMD2(0, 0), radius: radius, to: radius * 2)
        XCTAssertEqual(middle.latitude, 20, accuracy: 0.0001)
        XCTAssertEqual(middle.longitude, 40, accuracy: 0.0001)
        // Fingers up and to the right: the view goes north and east, toward what is between them.
        let aside = EarthGlobeController.zoomed(start, around: SIMD2(90, -60), radius: radius, to: radius * 2)
        XCTAssertGreaterThan(aside.latitude, 25)
        XCTAssertGreaterThan(aside.longitude, 45)
        let level = EarthGlobeController.zoomed(start, around: SIMD2(90, 0), radius: radius, to: radius * 2)
        XCTAssertEqual(level.latitude, 20, accuracy: 0.0001)
    }
}
