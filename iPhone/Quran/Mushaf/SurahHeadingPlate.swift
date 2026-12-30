#if os(iOS)
import UIKit
import CoreText

/// What stands around a surah's name where the surah begins on a mushaf page: the printed mushaf's own frame, with
/// the surah's number in the medallion it starts from and its ayah count in the other, and joined under it a soft
/// panel that holds the basmalah. The name and the basmalah are ordinary text on the page, so a tap, the player's
/// tint and the page's fit all still find them; the rest is drawn behind that text by `MushafPageLayoutManager`.
///
/// Abu, 2026-12-29, of three looks: "I want a mix of 1 and 3, 1 for the surah name but less vertical and 3 for the
/// basmalah but also fix the padding".
final class SurahHeadingPlate: NSObject {
    let number: String
    let ayahs: String
    let accent: UIColor
    /// The page's reading direction: the number stands where the line starts.
    let leftToRight: Bool
    /// The page's letter size, which every measure below follows.
    let size: CGFloat
    /// The height of the name's line, which is the frame's. Less than a line of the page's text: every point of it is
    /// paid for by the page's letters (page 604 opens three surahs).
    let height: CGFloat
    /// The column's width.
    let width: CGFloat

    init(number: String, ayahs: String, accent: UIColor, leftToRight: Bool, size: CGFloat, width: CGFloat) {
        self.number = number
        self.ayahs = ayahs
        self.accent = accent
        self.leftToRight = leftToRight
        self.size = size
        self.width = width > 1 ? width : 360
        // Never past a tenth of the width: on a page of few, large words (1 and 2) it stood 48 points tall, which is all
        // the frame can grow to between the margins, and a line taller than the frame leaves a gap under it.
        height = min((size * 1.4).rounded(), (self.width * 0.104).rounded())
    }

    // A page is composed again and again; two equal headings must compare equal, or every pass would lay the page out anew.
    override func isEqual(_ object: Any?) -> Bool {
        guard let other = object as? SurahHeadingPlate else { return false }
        return number == other.number && ayahs == other.ayahs && accent == other.accent
            && leftToRight == other.leftToRight && size == other.size && width == other.width
    }

    override var hash: Int { number.hashValue ^ Int(height) }

    // MARK: The words

    /// How wide the name may run before it is set smaller.
    var nameWidth: CGFloat { (Frame.panel * frameScale + frameStretch) * 0.96 }
    /// How tall its ink may stand: clear of the frame's inner lines.
    var nameHeight: CGFloat { height * 0.62 }

    /// The name's size, before it is shrunk to its room.
    var arabicNameSize: CGFloat { size * 0.84 }
    var latinNameSize: CGFloat { size * 0.58 }

    /// The height of the basmalah's line: its ink with the same room over and under it.
    func panelHeight(ink: CGFloat) -> CGFloat { (ink + size * 0.44).rounded() }

    /// Between the panel and the page's text, on both sides.
    var gap: CGFloat { max((size * 0.2).rounded(), 3) }

    private var frameScale: CGFloat { min(height, width / Frame.aspect) / Frame.bounds.height }
    /// What the frame's plain middle is drawn out by to reach both margins.
    private var frameStretch: CGFloat { max(width - Frame.bounds.width * frameScale, 0) }

    // MARK: Drawing

    /// `block` is the name's line and the basmalah's, `line` the name's alone.
    func draw(in context: CGContext, block: CGRect, line: CGRect) {
        drawPanel(in: context, block: block, line: line)
        drawFrame(in: context, line: line)
    }

    private func drawFrame(in context: CGContext, line: CGRect) {
        guard let path = Frame.path(stretchedBy: frameStretch / frameScale) else { return }
        let scale = frameScale
        let center = CGPoint(x: line.midX, y: line.midY)
        context.saveGState()
        context.translateBy(x: center.x, y: center.y)
        context.scaleBy(x: scale, y: -scale)
        context.translateBy(x: -Frame.bounds.midX, y: -Frame.bounds.midY)
        context.addPath(path)
        context.setFillColor(accent.withAlphaComponent(0.85).cgColor)
        context.fillPath()
        context.restoreGState()

        let reach = Frame.medallionReach * scale + frameStretch / 2, radius = Frame.medallionRadius * scale
        let start = CGPoint(x: center.x + (leftToRight ? -reach : reach), y: center.y)
        let end = CGPoint(x: center.x + (leftToRight ? reach : -reach), y: center.y)
        draw(number, at: start, radius: radius, weight: .semibold)
        draw(ayahs, at: end, radius: radius, weight: .medium)
    }

    /// One tint behind the frame and the basmalah, with a thin line down the sides and under the basmalah: the frame
    /// closes it at the top.
    private func drawPanel(in context: CGContext, block: CGRect, line: CGRect) {
        let corner = min(size * 0.5, 14)
        context.setFillColor(accent.withAlphaComponent(0.1).cgColor)
        context.addPath(UIBezierPath(roundedRect: block, byRoundingCorners: [.bottomLeft, .bottomRight],
                                     cornerRadii: CGSize(width: corner, height: corner)).cgPath)
        context.fillPath()

        guard block.maxY > line.maxY + 1 else { return }
        let edge = block.insetBy(dx: 0.5, dy: 0.5), round = corner - 0.5
        let outline = CGMutablePath()
        outline.move(to: CGPoint(x: edge.minX, y: line.maxY))
        outline.addArc(tangent1End: CGPoint(x: edge.minX, y: edge.maxY), tangent2End: CGPoint(x: edge.midX, y: edge.maxY), radius: round)
        outline.addArc(tangent1End: CGPoint(x: edge.maxX, y: edge.maxY), tangent2End: CGPoint(x: edge.maxX, y: line.maxY), radius: round)
        outline.addLine(to: CGPoint(x: edge.maxX, y: line.maxY))
        context.setStrokeColor(accent.withAlphaComponent(0.4).cgColor)
        context.setLineWidth(1)
        context.addPath(outline)
        context.strokePath()
    }

    private func draw(_ digits: String, at center: CGPoint, radius: CGFloat, weight: UIFont.Weight) {
        let points = radius * (digits.count > 2 ? 0.96 : 1.12)
        let text = NSAttributedString(string: digits, attributes: [
            .font: UIFont.roundedSystemFont(ofSize: points, weight: weight), .foregroundColor: accent,
        ])
        // On its ink, not its line: digits have no descenders, so a centered line sits them high.
        let line = CTLineCreateWithAttributedString(text)
        let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        let lineBox = text.size()
        let ascent = (text.attribute(.font, at: 0, effectiveRange: nil) as? UIFont)?.ascender ?? points
        text.draw(at: CGPoint(x: center.x - lineBox.width / 2, y: center.y + ink.midY - ascent))
    }

    /// The frame's glyph (U+E000 of `quran-common`), and where its openings are, in the font's own units.
    enum Frame {
        static let bounds = CGRect(x: 0, y: -188, width: 8240, height: 1016)
        static let aspect = bounds.width / bounds.height
        /// The width of the panel between the medallions.
        static let panel: CGFloat = 4040
        static let medallionReach: CGFloat = 2421
        static let medallionRadius: CGFloat = 292

        private static let drawn: CGPath? = {
            guard let font = QuranFontCache.font(name: QuranGlyphFont.commonName, size: 1024) else { return nil }
            var character: UniChar = 0xE000
            var glyph = CGGlyph()
            guard CTFontGetGlyphsForCharacters(font as CTFont, &character, &glyph, 1) else { return nil }
            return CTFontCreatePathForGlyph(font as CTFont, glyph, nil)
        }()

        /// The frame with its two ends moved apart: between them it is only straight lines, so nothing bends.
        static func path(stretchedBy more: CGFloat) -> CGPath? {
            guard let drawn else { return nil }
            guard more > 1 else { return drawn }
            func moved(_ point: CGPoint) -> CGPoint { CGPoint(x: point.x + (point.x < bounds.midX ? -more : more) / 2, y: point.y) }
            let out = CGMutablePath()
            drawn.applyWithBlock { element in
                let points = element.pointee.points
                switch element.pointee.type {
                case .moveToPoint: out.move(to: moved(points[0]))
                case .addLineToPoint: out.addLine(to: moved(points[0]))
                case .addQuadCurveToPoint: out.addQuadCurve(to: moved(points[1]), control: moved(points[0]))
                case .addCurveToPoint: out.addCurve(to: moved(points[2]), control1: moved(points[0]), control2: moved(points[1]))
                case .closeSubpath: out.closeSubpath()
                @unknown default: break
                }
            }
            return out
        }
    }
}
#endif
