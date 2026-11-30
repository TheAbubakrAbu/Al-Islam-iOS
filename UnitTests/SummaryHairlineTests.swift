import SwiftUI
import XCTest
@testable import iPhone

/// The hairline under the day's text at the top of the Quran and Hadith tabs.
///
/// It is one pixel tall, drawn between the two pixel rows its edges round to. The text above it is as
/// tall as its fonts make it, usually a fraction of a point, and when that left the hairline starting
/// exactly half a pixel down, both edges rounded to the same row and nothing was drawn. On Abu's
/// phone (2026-11-29) the line under the Ayah of the Day was missing while the Hadith of the Day's,
/// the same code, was there; on the iPhone 17 Pro it vanished at the Extra Small text size, and the
/// hairline after it came out two pixels thick. `WholePointHeight` ends the block on a whole point,
/// so every hairline under it starts on a pixel.
final class SummaryHairlineTests: XCTestCase {

    /// A stack of text the way the day's block is one: sizes whose line heights are not whole points.
    private struct Block: View {
        let sizes: [CGFloat]
        var body: some View {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(sizes, id: \.self) { size in
                    Text("Vision perceives Him not, but He perceives all vision.")
                        .font(.system(size: size))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 10)
        }
    }

    @MainActor
    private func height<V: View>(of view: V) -> CGFloat {
        let host = UIHostingController(rootView: view)
        return host.sizeThatFits(in: CGSize(width: 338, height: CGFloat.greatestFiniteMagnitude)).height
    }

    private func isWhole(_ value: CGFloat) -> Bool {
        abs(value - value.rounded()) < 0.01
    }

    /// The block alone is a fraction of a point tall for some of these sizes (the test would prove
    /// nothing otherwise); rounded, it is a whole point tall for all of them, and never shorter.
    @MainActor
    func testTheBlockEndsOnAWholePoint() {
        let cases: [[CGFloat]] = [[13.5, 12.3], [15.7], [20.2, 14.1, 11.9], [17, 13], [11.1, 19.4]]
        var fractional = 0
        for sizes in cases {
            let plain = height(of: Block(sizes: sizes))
            let rounded = height(of: Block(sizes: sizes).modifier(WholePointHeight()))
            if !isWhole(plain) { fractional += 1 }
            XCTAssertTrue(isWhole(rounded), "sizes \(sizes): \(rounded) pt is not a whole point (was \(plain))")
            XCTAssertGreaterThanOrEqual(rounded, plain - 0.01, "sizes \(sizes): the block lost height")
            XCTAssertLessThan(rounded - plain, 1.01, "sizes \(sizes): the block grew by a point or more")
        }
        XCTAssertGreaterThan(fractional, 0, "none of the sample blocks was a fraction of a point tall: pick other sizes")
    }

    /// A line that is already a whole number of points (the 44 pt lines under the day's text) is left alone.
    @MainActor
    func testAWholePointLineKeepsItsHeight() {
        let line = Color.clear.frame(height: 44)
        XCTAssertEqual(height(of: line.modifier(WholePointHeight())), 44, accuracy: 0.01)
    }
}
