#if os(iOS)
import XCTest
import CoreVideo
@testable import iPhone

/// The camera's frames turned into numbers (`FloorCameraFeed`), on frames made by hand. A simulator has
/// no camera, and these two functions are the part of the camera side that can run without one: a
/// wrong row length or a hole read as a distance here is a counter that never counts on a real phone.
final class RakahCameraReadingTests: XCTestCase {
    private func buffer(_ format: OSType, width: Int, height: Int) throws -> CVPixelBuffer {
        var made: CVPixelBuffer?
        let attributes = [kCVPixelBufferIOSurfacePropertiesKey as String: [String: Any]()] as CFDictionary
        CVPixelBufferCreate(nil, width, height, format, attributes, &made)
        return try XCTUnwrap(made, "the simulator could not make a frame of this kind")
    }

    /// A distance map, each point from `metres(x, y)`.
    private func depthMap(width: Int = 96, height: Int = 72, _ metres: (Int, Int) -> Float32) throws -> CVPixelBuffer {
        let map = try buffer(kCVPixelFormatType_DepthFloat32, width: width, height: height)
        CVPixelBufferLockBaseAddress(map, [])
        defer { CVPixelBufferUnlockBaseAddress(map, []) }
        let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(map))
        let rowBytes = CVPixelBufferGetBytesPerRow(map)
        for y in 0..<height {
            let row = (base + y * rowBytes).assumingMemoryBound(to: Float32.self)
            for x in 0..<width { row[x] = metres(x, y) }
        }
        return map
    }

    /// A picture whose brightness plane is `luma(x, y)` everywhere.
    private func picture(_ format: OSType, width: Int = 80, height: Int = 60, luma: (Int, Int) -> UInt8) throws -> CVPixelBuffer {
        let picture = try buffer(format, width: width, height: height)
        CVPixelBufferLockBaseAddress(picture, [])
        defer { CVPixelBufferUnlockBaseAddress(picture, []) }
        if format == kCVPixelFormatType_32BGRA {
            let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(picture))
            let rowBytes = CVPixelBufferGetBytesPerRow(picture)
            for y in 0..<height {
                let row = (base + y * rowBytes).assumingMemoryBound(to: UInt8.self)
                for x in 0..<width {
                    // Blue and red are the opposite of green, so reading the wrong one shows.
                    row[x * 4] = 255 - luma(x, y)
                    row[x * 4 + 1] = luma(x, y)
                    row[x * 4 + 2] = 255 - luma(x, y)
                    row[x * 4 + 3] = 255
                }
            }
        } else {
            let base = try XCTUnwrap(CVPixelBufferGetBaseAddressOfPlane(picture, 0))
            let rowBytes = CVPixelBufferGetBytesPerRowOfPlane(picture, 0)
            for y in 0..<height {
                let row = (base + y * rowBytes).assumingMemoryBound(to: UInt8.self)
                for x in 0..<width { row[x] = luma(x, y) }
            }
        }
        return picture
    }

    // MARK: Distance

    func testAnEmptyRoomIsAllFar() throws {
        let reading = try XCTUnwrap(FloorCameraFeed.depthReading(of: depthMap { _, _ in 2.5 }))
        XCTAssertEqual(reading.near, 0, accuracy: 0.001)
        XCTAssertEqual(reading.far, 1, accuracy: 0.001)
        XCTAssertEqual(reading.nearMetres, 0)
    }

    func testAChestOverThePhoneIsAllNear() throws {
        let reading = try XCTUnwrap(FloorCameraFeed.depthReading(of: depthMap { _, _ in 0.25 }))
        XCTAssertEqual(reading.near, 1, accuracy: 0.001)
        XCTAssertEqual(reading.far, 0, accuracy: 0.001)
        XCTAssertEqual(reading.nearMetres, 0.25, accuracy: 0.001)
    }

    /// The line between near and far is `FloorCover.nearDistance`, and a point on it is far.
    func testTheNearLine() throws {
        let line = Float32(FloorCover.nearDistance)
        let just = try XCTUnwrap(FloorCameraFeed.depthReading(of: depthMap { _, _ in line - 0.01 }))
        XCTAssertEqual(just.near, 1, accuracy: 0.001)
        let on = try XCTUnwrap(FloorCameraFeed.depthReading(of: depthMap { _, _ in line }))
        XCTAssertEqual(on.far, 1, accuracy: 0.001)
    }

    /// What the camera cannot measure (too close, black cloth, too far) comes as "not a number", and
    /// sometimes as zero or infinity. None of it is near, and none of it is far: the first version
    /// read it as far, which made a sujood look like an empty room.
    func testAPointWithNoDistanceIsNeitherNearNorFar() throws {
        for hole in [Float32.nan, 0, -1, .infinity, 0.01] {
            let reading = try XCTUnwrap(FloorCameraFeed.depthReading(of: depthMap { _, _ in hole }))
            XCTAssertEqual(reading.near, 0, "\(hole)")
            XCTAssertEqual(reading.far, 0, "\(hole)")
        }
    }

    func testHalfTheViewCoveredReadsHalf() throws {
        // Left half a chest, right half the ceiling.
        let sideways = try XCTUnwrap(FloorCameraFeed.depthReading(of: depthMap { x, _ in x < 48 ? 0.3 : 3 }))
        XCTAssertEqual(sideways.near, 0.5, accuracy: 0.03)
        XCTAssertEqual(sideways.far, 0.5, accuracy: 0.03)
        // Top half a chest: this one is wrong if the rows are read at the wrong length.
        let upright = try XCTUnwrap(FloorCameraFeed.depthReading(of: depthMap { _, y in y < 36 ? 0.3 : 3 }))
        XCTAssertEqual(upright.near, 0.5, accuracy: 0.03)
        XCTAssertEqual(upright.far, 0.5, accuracy: 0.03)
        XCTAssertEqual(upright.nearMetres, 0.3, accuracy: 0.001)
    }

    /// A third near, a third far, a third with no distance: the shares do not have to add up to one.
    func testTheSharesLeaveRoomForWhatCannotBeMeasured() throws {
        let reading = try XCTUnwrap(FloorCameraFeed.depthReading(of: depthMap(width: 90, height: 60) { x, _ in
            x < 30 ? 0.2 : (x < 60 ? 2 : .nan)
        }))
        XCTAssertEqual(reading.near, 1.0 / 3, accuracy: 0.04)
        XCTAssertEqual(reading.far, 1.0 / 3, accuracy: 0.04)
    }

    /// Maps whose rows are padded (a width the memory does not line up on), and the sizes a TrueDepth
    /// camera really sends.
    func testEverySizeOfMap() throws {
        for (width, height) in [(50, 38), (160, 90), (320, 180), (320, 240), (640, 480), (7, 5)] {
            let reading = try XCTUnwrap(FloorCameraFeed.depthReading(of: depthMap(width: width, height: height) { _, y in
                y < height / 2 ? 0.3 : 3
            }), "\(width) x \(height)")
            XCTAssertEqual(reading.near + reading.far, 1, accuracy: 0.001, "\(width) x \(height)")
            XCTAssertEqual(reading.near, 0.5, accuracy: 0.2, "\(width) x \(height)")
        }
    }

    func testAPictureIsNotADistanceMap() throws {
        let picture = try picture(kCVPixelFormatType_32BGRA) { _, _ in 100 }
        XCTAssertNil(FloorCameraFeed.depthReading(of: picture))
    }

    // MARK: Brightness

    func testBrightnessOfAFullRangePicture() throws {
        let format = kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
        XCTAssertEqual(try XCTUnwrap(FloorCameraFeed.meanLuma(of: picture(format) { _, _ in 200 })), 200, accuracy: 0.5)
        XCTAssertEqual(try XCTUnwrap(FloorCameraFeed.meanLuma(of: picture(format) { _, _ in 0 })), 0, accuracy: 0.5)
        // Half dark, half bright, split across the rows.
        XCTAssertEqual(try XCTUnwrap(FloorCameraFeed.meanLuma(of: picture(format) { _, y in y < 30 ? 40 : 240 })), 140, accuracy: 8)
    }

    /// The other common kind runs from 16 (black) to 235 (white), and is stretched to 0 to 255.
    func testBrightnessOfAVideoRangePicture() throws {
        let format = kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        XCTAssertEqual(try XCTUnwrap(FloorCameraFeed.meanLuma(of: picture(format) { _, _ in 16 })), 0, accuracy: 0.5)
        XCTAssertEqual(try XCTUnwrap(FloorCameraFeed.meanLuma(of: picture(format) { _, _ in 235 })), 255, accuracy: 0.5)
        XCTAssertEqual(try XCTUnwrap(FloorCameraFeed.meanLuma(of: picture(format) { _, _ in 5 })), 0, accuracy: 0.5)
    }

    func testBrightnessOfAColourPictureIsItsGreen() throws {
        let luma = try XCTUnwrap(FloorCameraFeed.meanLuma(of: picture(kCVPixelFormatType_32BGRA) { _, _ in 100 }))
        XCTAssertEqual(luma, 100, accuracy: 0.5)
    }

    func testBrightnessOfOddSizes() throws {
        for (width, height) in [(50, 38), (640, 480), (1920, 1080), (6, 4)] {
            let luma = try XCTUnwrap(FloorCameraFeed.meanLuma(of: picture(kCVPixelFormatType_420YpCbCr8BiPlanarFullRange,
                                                                          width: width, height: height) { _, _ in 77 }))
            XCTAssertEqual(luma, 77, accuracy: 0.5, "\(width) x \(height)")
        }
    }

    // MARK: The readings kept for sharing

    func testTheReadingsAreNumbersInColumns() {
        var log = RakahCounterLog()
        var counter = RakahFloorCounter(target: 4)
        let reading = FloorReading(time: 3, depth: .init(near: 0.1, far: 0.8, nearMetres: 0.31), light: .init(stops: -2.5, isAtLimit: false))
        counter.add(reading, flat: true)
        log.note("camera: test", at: 0.5)
        log.sample(at: 3, reading: reading, flat: true, counter: counter, force: true)
        XCTAssertEqual(log.lines.count, 3)
        let columns = log.lines[0].split(separator: ",")
        XCTAssertEqual(columns.count, 13)
        XCTAssertTrue(log.lines[1].hasPrefix("# 0.5 camera: test"))
        // One value under every heading, even when a reading has none.
        XCTAssertEqual(log.lines[2].split(separator: ",", omittingEmptySubsequences: false).count, columns.count)
        log.sample(at: 4, reading: FloorReading(time: 4, depth: nil, light: nil), flat: true, counter: counter, force: true)
        XCTAssertEqual(log.lines[3].split(separator: ",", omittingEmptySubsequences: false).count, columns.count)
    }

    /// Five lines a second at most, however fast the camera sends.
    func testTheReadingsAreThinned() {
        var log = RakahCounterLog()
        let counter = RakahFloorCounter(target: 4)
        for step in 0..<300 {
            let time = Double(step) / 30
            log.sample(at: time, reading: FloorReading(time: time, depth: nil, light: nil), flat: true, counter: counter, force: false)
        }
        // Ten seconds of thirty a second.
        XCTAssertLessThanOrEqual(log.lines.count, 1 + 52)
        XCTAssertGreaterThanOrEqual(log.lines.count, 1 + 40)
    }
}
#endif
