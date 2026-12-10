import XCTest
import UIKit
@testable import iPhone

/// The two Makhaarij pictures (the Tajweed Makhaarij page, and every letter page's "On the Makhaarij
/// charts"). A 4.6.7 transliteration sweep respelled their asset names "Makhaarij1"/"Makhaarij2", the
/// catalog kept "Makharij1"/"Makharij2", and both pictures drew as empty cards under their teal rings
/// (Abu's screenshot, 2026-12-09). An image that does not load fails no build, so this pins it.
final class MakhrajChartAssetTests: XCTestCase {
    func testEveryChartsAssetLoads() {
        for chart in MakhrajChart.allCases {
            XCTAssertNotNil(UIImage(named: chart.assetName), "no asset named \(chart.assetName)")
        }
    }

    /// The Tajweed page names the same two assets as literals (it builds for the watch, where
    /// `MakhrajChart` does not exist).
    func testTheTajweedPagesNamesLoad() {
        XCTAssertNotNil(UIImage(named: "Makharij1"))
        XCTAssertNotNil(UIImage(named: "Makharij2"))
        XCTAssertEqual(MakhrajChart.allCases.map(\.assetName), ["Makharij1", "Makharij2"])
    }
}
