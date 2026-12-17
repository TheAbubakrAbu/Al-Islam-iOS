import XCTest
@testable import iPhone

/// The pure parts of the sky's moments (SkyMoments.swift and SkyDaytime.swift, 2026-12-15): how the stars
/// move with the hour, which of them twinkle, when the sun has rays and its ring, which way the shadows
/// fall, when the clouds show, and where the adhan's rings and the glints start from.
final class SkyMomentsTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }()

    private func at(_ hour: Int, _ minute: Int = 0, day: Int = 15) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    // MARK: The stars

    func testStarsMoveOneWayThroughTheNightWithNoJumpAtMidnight() {
        let night = [at(18), at(21), at(23, 59), at(0, 1, day: 16), at(3, day: 16), at(6, day: 16)]
            .map { SkyStars.drift(at: $0, calendar: calendar) }
        for (before, after) in zip(night, night.dropFirst()) {
            XCTAssertLessThan(before, after)
            XCTAssertLessThan(after - before, 0.1, "a jump between two moments of one night")
        }
        XCTAssertEqual(SkyStars.drift(at: at(0), calendar: calendar), 0, accuracy: 0.0001)
    }

    func testTheFieldIsWideEnoughForEveryHour() {
        let margin = (SkyStars.tileWidth - 1) / 2
        for hour in 0..<24 {
            XCTAssertLessThanOrEqual(abs(SkyStars.drift(at: at(hour), calendar: calendar)), margin, "bare sky at \(hour):00")
        }
    }

    func testOnlyAFewStarsTwinkle() {
        XCTAssertEqual(SkyStars.still.count + SkyStars.twinkling.count, SkyStars.all.count)
        XCTAssertGreaterThan(SkyStars.twinkling.count, 8)
        // Each is a layer the system keeps redrawing: the rest of the field is one still picture.
        XCTAssertLessThan(SkyStars.twinkling.count, 24)
        XCTAssertTrue(SkyStars.all.allSatisfy { $0.y < SkyStars.tileHeight })
    }

    // MARK: The sun's rays

    private func light(height: Double, day: Double, clarity: Double = 1) -> SkyLight {
        SkyLight(marker: .zero, sunriseX: 0, sunsetX: 100, height: height, horizon: 0, beforeNoon: false, day: day, clarity: clarity)
    }

    func testRaysBelongToALowSun() {
        XCTAssertGreaterThan(light(height: 0.1, day: 1).rays, 0.8)
        XCTAssertEqual(light(height: 1, day: 1).rays, 0, accuracy: 0.0001, "noon")
        XCTAssertEqual(light(height: -0.3, day: 0).rays, 0, accuracy: 0.0001, "night")
        XCTAssertEqual(light(height: 0.1, day: 1, clarity: 0).rays, 0, accuracy: 0.0001, "overcast")
    }

    // MARK: The minaret

    func testTheAdhanComesFromAMinaretAndOnlyFromAMosque() throws {
        let rect = CGRect(x: 0, y: 0, width: 370, height: 200)
        let spans = SkylineSpans(west: 16...120, east: 250...354)
        XCTAssertNil(SkyScene.callingMinaret(rect: rect, horizonY: 123, style: .pyramids, spans: spans))
        for style in [SkySceneStyle.pyramidsMosque, .mosques] {
            let top = try XCTUnwrap(SkyScene.callingMinaret(rect: rect, horizonY: 123, style: style, spans: spans))
            XCTAssertTrue((250...262).contains(top.x), "the inner minaret, at \(top.x)")
            XCTAssertTrue((85..<123).contains(top.y), "above the ground, at \(top.y)")
        }
    }

    // MARK: The day (SkyDaytime.swift)

    private func shadow(_ fraction: Double, clarity: Double = 1) -> SkyShadow {
        SkyShadow(fraction: fraction, sunrise: 0.3, sunset: 0.7, clarity: clarity)
    }

    func testShadowsLeanAwayFromTheSunAndAreShortestAtNoon() {
        XCTAssertEqual(shadow(0.5).lean, 0, accuracy: 0.0001, "noon")
        XCTAssertGreaterThan(shadow(0.35).lean, 0, "a morning sun is on the left, so its shadows fall right")
        XCTAssertLessThan(shadow(0.65).lean, 0)
        XCTAssertEqual(shadow(0.35).lean, -shadow(0.65).lean, accuracy: 0.0001)
        let morning = stride(from: 0.31, through: 0.5, by: 0.01).map { abs(shadow($0).lean) }
        for (earlier, later) in zip(morning, morning.dropFirst()) { XCTAssertGreaterThanOrEqual(earlier, later) }
    }

    func testThereIsNoShadowWithoutASun() {
        for fraction in [0.0, 0.3, 0.7, 0.95] { XCTAssertEqual(shadow(fraction).strength, 0, accuracy: 0.0001, "at \(fraction)") }
        XCTAssertEqual(shadow(0.5, clarity: 0).strength, 0, "overcast")
        XCTAssertEqual(shadow(0.5).strength, 1)
    }

    func testTheRingIsThereAtNoonAndGoneByAsr() {
        XCTAssertGreaterThan(light(height: 1, day: 1).ring, 0.9)
        XCTAssertEqual(light(height: 0.7, day: 1).ring, 0, accuracy: 0.0001)
        XCTAssertEqual(light(height: 1, day: 1, clarity: 0).ring, 0, accuracy: 0.0001, "overcast")
    }

    func testCloudsComeWithTheSunAndGoTheSameWayAllDay() {
        XCTAssertEqual(SkyClouds.opacity(elevation: 0), 0)
        XCTAssertEqual(SkyClouds.opacity(elevation: 1), 1)
        for near in [true, false] {
            XCTAssertGreaterThan(SkyClouds.travelled(at: at(13), near: near, calendar: calendar),
                                 SkyClouds.travelled(at: at(9), near: near, calendar: calendar))
        }
        // A lap has to be longer than the sky by more than the widest cloud, or one pops in at the edge.
        let widest = SkyClouds.all.map(\.width).max() ?? 0
        XCTAssertGreaterThan(320 * (SkyClouds.lap - 1), widest)
        XCTAssertTrue(SkyClouds.all.allSatisfy { (0..<1).contains($0.x) && (0...1).contains($0.y) && $0.shape < SkyClouds.shapes })
    }

    func testTheGlintsSitOnThePyramidAndTheCrescent() {
        let rect = CGRect(x: 0, y: 0, width: 370, height: 200)
        let spans = SkylineSpans(west: 16...120, east: 250...354)
        let points = SkyScene.glintPoints(rect: rect, horizonY: 123, style: .pyramidsMosque, spans: spans)
        XCTAssertEqual(points.map(\.x), [68, 302])
        XCTAssertTrue(points.allSatisfy { (88..<96).contains($0.y) }, "at \(points)")
    }

    // MARK: How often a picture is made again (SkyPanorama.swift)

    func testTheLightOnTheBuildingsIsMadeAFewDozenTimesADayAndNoMore() {
        // Every minute of a day dragged through, which is finer than a finger can do.
        let sources = Set((0...1440).map { SkylineLight.halfHour(Double($0) / 1440) })
        XCTAssertEqual(sources.count, 49)
        let days = Set((0...1000).map { SkylineLight(source: .zero, day: Double($0) / 1000).settled.day })
        XCTAssertEqual(days.count, 9)
        XCTAssertTrue(days.isSuperset(of: [0, 1]), "full day and full night are drawn as they are")
    }

    func testTheMoonIsDrawnAgainOnlyWhenItLooksDifferent() {
        func moon(_ date: Date, full: Bool = false) -> SkyMoonPicture { SkyMoonPicture(date: date, diameter: 18, alwaysFull: full) }
        let hours = (0..<48).map { at(0).addingTimeInterval(Double($0) * 3600) }
        let changes = zip(hours, hours.dropFirst()).filter { moon($0) != moon($1) }.count
        XCTAssertGreaterThan(changes, 4, "two days change the moon")
        XCTAssertLessThan(changes, 30)
        XCTAssertEqual(moon(hours[0], full: true), moon(hours[40], full: true), "the night's marker is always a full disc")
        XCTAssertNotEqual(moon(at(0, day: 5)), moon(at(0, day: 25)))
    }
}
