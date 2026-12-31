#if os(iOS)
import UIKit
import CoreText

/// What stands around a surah's name where the surah begins on a mushaf page: the printed mushaf's own frame, with
/// the surah's number in the medallion it starts from and its ayah count in the other, each beside the word that says
/// which it is, and joined under it a soft panel that holds the basmalah. The name and the basmalah are ordinary text on the page, so a tap, the player's
/// tint and the page's fit all still find them; the rest is drawn behind that text by `MushafPageLayoutManager`.
///
/// Abu, 2026-12-29, of three looks: "I want a mix of 1 and 3, 1 for the surah name but less vertical and 3 for the
/// basmalah but also fix the padding". And the next day: "make sure new Surah header and basmallah don't take up more
/// vertical space also make it clear the left thing is the ayahs". Together they are no taller than the one line between
/// two rules that was here before them, at every size a page is set in.
final class SurahHeadingPlate: NSObject {
    let number: String
    let ayahs: String
    let accent: UIColor
    /// The page's reading direction: the number stands where the line starts.
    let leftToRight: Bool
    /// The page's letter size, which every measure below follows.
    let size: CGFloat
    /// What the title is measured by. An English page is set in much smaller letters than an Arabic one, and a frame that
    /// followed them all the way down could not be read.
    private let unit: CGFloat
    /// The height of the name's line, which is the frame's. Much less than a line of the page's text: every point of it
    /// is paid for by the page's letters (page 604 opens three surahs).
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
        unit = leftToRight ? size * 1.12 : size
        // Never past a tenth of the width: on a page of few, large words (1 and 2) the frame could grow no taller than
        // that between the margins, and a line taller than the frame leaves a gap under it.
        height = min((unit * 1.1).rounded(), (self.width * 0.104).rounded())
    }

    // A page is composed again and again; two equal headings must compare equal, or every pass would lay the page out anew.
    override func isEqual(_ object: Any?) -> Bool {
        guard let other = object as? SurahHeadingPlate else { return false }
        return number == other.number && ayahs == other.ayahs && accent == other.accent
            && leftToRight == other.leftToRight && size == other.size && width == other.width
    }

    override var hash: Int { number.hashValue ^ Int(height) }

    // MARK: The words

    /// How wide the name may run before it is set smaller: the frame's middle, less the word at each end of it.
    var nameWidth: CGFloat {
        let reach = (Frame.medallionReach - Frame.wordInset) * frameScale + frameStretch / 2
        return (reach - max(wordSize(of: numberWord).width, wordSize(of: ayahsWord).width) - height * 0.35) * 2
    }
    /// How tall its ink may stand: clear of the frame's inner lines.
    var nameHeight: CGFloat { height * 0.66 }

    /// The name's size, before it is shrunk to its room.
    var arabicNameSize: CGFloat { size * 0.84 }
    var latinNameSize: CGFloat { size * 0.66 }
    /// The basmalah's.
    var basmalahSize: CGFloat { unit * (leftToRight ? 0.82 : 0.78) }

    /// The height of the basmalah's line: its ink with the same room over and under it.
    func panelHeight(ink: CGFloat) -> CGFloat { (ink + unit * 0.16).rounded() }

    /// Between the title and the page's text over it and under it. A line of the text brings air of its own.
    var gap: CGFloat { max((unit * 0.08).rounded(), 2) }

    /// What the number and the count are, as a printed mushaf writes beside them: "سورة ٢" and "آياتها ٢٨٦".
    private var numberWord: String { leftToRight ? "Sūrah" : "سورة" }
    private var ayahsWord: String { leftToRight ? "Āyahs" : "آياتها" }
    private var wordFont: UIFont { .systemFont(ofSize: height * (leftToRight ? 0.38 : 0.4), weight: .medium) }
    private func wordSize(of word: String) -> CGSize { (word as NSString).size(withAttributes: [.font: wordFont]) }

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
        draw(ayahs, at: end, radius: radius, weight: .semibold)
        let inset = Frame.wordInset * scale
        draw(numberWord, from: start, inset: inset)
        draw(ayahsWord, from: end, inset: inset)
    }

    /// A medallion's word, on the name's side of it.
    private func draw(_ word: String, from medallion: CGPoint, inset: CGFloat) {
        let font = wordFont, text = NSAttributedString(string: word, attributes: [.font: font, .foregroundColor: accent])
        // By the ink of a word with neither marks over it nor letters under the line, so the two words share a baseline.
        let ink = Self.ink(of: leftToRight ? "x" : "سا", font)
        let isLeft = medallion.x < width / 2
        text.draw(at: CGPoint(x: isLeft ? medallion.x + inset : medallion.x - inset - text.size().width,
                              y: medallion.y + ink.midY - font.ascender))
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

    /// A number as large as its medallion holds it.
    private func draw(_ digits: String, at center: CGPoint, radius: CGFloat, weight: UIFont.Weight) {
        func font(_ points: CGFloat) -> UIFont { .roundedSystemFont(ofSize: points, weight: weight) }
        let natural = Self.ink(of: digits, font(radius))
        let points = radius * min(1.3, radius * 0.84 / max(hypot(natural.width, natural.height) / 2, 1))
        let text = NSAttributedString(string: digits, attributes: [.font: font(points), .foregroundColor: accent])
        // On its ink, not its line: digits have no descenders, so a centered line sits them high.
        text.draw(at: CGPoint(x: center.x - text.size().width / 2,
                              y: center.y + Self.ink(of: digits, font(points)).midY - font(points).ascender))
    }

    private static func ink(of text: String, _ font: UIFont) -> CGRect {
        CTLineGetBoundsWithOptions(CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font])),
                                   .useGlyphPathBounds)
    }

    /// The frame's glyph (U+E000 of `quran-common`), and where its openings are, in the font's own units.
    enum Frame {
        static let bounds = CGRect(x: 0, y: -188, width: 8240, height: 1016)
        static let aspect = bounds.width / bounds.height
        static let medallionReach: CGFloat = 2421
        static let medallionRadius: CGFloat = 292
        /// From a medallion's center to where its word begins, inside the frame's middle.
        static let wordInset: CGFloat = 520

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

/// A page of the mushaf in outline, for as long as the page itself is not there (Abu, 2026-12-31: "any time it does
/// need progress view instead show the skeleton lines and make them pretty"): the page's own words, each as long as the
/// word is, a disc where an ayah ends, and the surah's frame where a surah begins. It has about as many lines as the page
/// will have, broken evenly, so a word may stand a little away from where the page puts it.
@MainActor
enum MushafOutline {
    /// The page itself, in the room it has.
    static func page(_ page: MushafPage) -> SkeletonShape {
        let look = Look.current
        return .drawn(SkeletonDrawing(id: "page \(page.paginationKey) \(page.contentSpan) \(look)", leftToRight: look == .english) { size in
            draw(rows(of: page, look), look, in: CGRect(origin: .zero, size: size))
        })
    }

    /// The page a reader is opening on, which is looked up only when there is an outline to draw.
    static func opening(surah: Int, ayah: Int?) -> SkeletonShape {
        let look = Look.current
        return .drawn(SkeletonDrawing(id: "at \(surah):\(ayah ?? 0) \(look)", leftToRight: look == .english) { size in
            let quran = QuranData.shared.quran, qiraah = Settings.shared.displayQiraahForArabic
            var page: MushafPage?
            // Never divided into pages for an outline's sake.
            if MushafPagination.isBuilt(quran: quran, qiraah: qiraah) {
                let pages = MushafPagination.pages(quran: quran, qiraah: qiraah)
                page = MushafPagination.pageIndex(surahID: surah, ayahID: ayah, in: pages).map { pages[$0] }
            }
            return draw(page.map { rows(of: $0, look) } ?? anyPage, look, in: MushafPageRenderCache.room(in: size))
        })
    }

    private enum Look {
        /// The app's own page.
        case composed
        /// The same in Latin letters.
        case english
        /// The printed mushaf, a picture of a page: the app's own edition stands in a border.
        case printed, bordered

        @MainActor static var current: Look {
            let settings = Settings.shared, language = settings.resolvedMushafPageLanguage
            guard language.isPDF else { return language.isEnglish ? .english : .composed }
            let hafs = (settings.displayQiraahForArabic ?? "").isEmpty
            return hafs && settings.resolvedMushafHafsPDFEdition == .alIslam ? .bordered : .printed
        }

        var isPrinted: Bool { self == .printed || self == .bordered }
    }

    private enum Row {
        case frame, basmalah
        case words([SkeletonLine.Part])
    }

    private static func rows(of page: MushafPage, _ look: Look) -> [Row] {
        let qiraah = Settings.shared.displayQiraahForArabic
        return page.segments.flatMap { segment -> [Row] in
            let id = segment.surah.id
            let heading: [Row] = segment.ayahs.first?.id != 1 ? [] : id == 1 || id == 9 ? [.frame] : [.frame, .basmalah]
            return heading + [.words(segment.ayahs.flatMap { ayah -> [SkeletonLine.Part] in
                let text = look == .english ? ayah.textEnglishSaheeh : ayah.textArabic(for: qiraah, surahID: id)
                return text.split(separator: " ").compactMap { word -> SkeletonLine.Part? in
                    let letters = word.unicodeScalars.reduce(0) {
                        let kind = $1.properties.generalCategory
                        return $0 + (kind == .otherLetter || kind == .lowercaseLetter || kind == .uppercaseLetter ? 1 : 0)
                    }
                    return letters == 0 ? nil : .word(CGFloat(letters))
                } + [.mark]
            })]
        }
    }

    /// A page like any other, before the Quran is divided into pages.
    private static let anyPage: [Row] = [.words((0..<130).flatMap { word -> [SkeletonLine.Part] in
        let letters = CGFloat([4, 2, 6, 3, 5, 7, 3, 4, 6, 2, 5][word % 11])
        return word % 13 == 12 ? [.word(letters), .mark] : [.word(letters)]
    })]

    /// How long words are, in letters, with the gaps between them.
    private static func length(_ parts: [SkeletonLine.Part]) -> CGFloat {
        parts.reduce(0) { sum, part in if case .word(let letters) = part { return sum + letters + 2.4 } else { return sum + 4 } }
    }

    /// Lines of about a length. An ayah's mark stays with its last word.
    private static func broken(_ parts: [SkeletonLine.Part], into count: Int) -> [[SkeletonLine.Part]] {
        let share = length(parts) / CGFloat(count)
        var out: [[SkeletonLine.Part]] = [[]], sum: CGFloat = 0
        for part in parts {
            let own = length([part])
            if part != .mark, out.last?.isEmpty == false, out.count < count, sum + own / 2 > share * CGFloat(out.count) { out.append([]) }
            out[out.count - 1].append(part)
            sum += own
        }
        return out
    }

    /// A surah's frame and the basmalah under it, in lines of the page's text, measured on the pages themselves.
    private static let frameHeight: CGFloat = 0.7, basmalahHeight: CGFloat = 0.54

    private static func draw(_ rows: [Row], _ look: Look, in room: CGRect) -> (bars: CGPath, tints: CGPath) {
        let bars = CGMutablePath(), tints = CGMutablePath()
        var box = room.insetBy(dx: 9, dy: 2)
        guard box.width > 1, box.height > 1 else { return (bars, tints) }
        if look.isPrinted {
            let shape: CGFloat = look == .bordered ? 390 / 648 : 456 / 640
            let page = CGSize(width: min(room.width - 16, room.height * shape), height: min(room.height, (room.width - 16) / shape))
            box = CGRect(x: room.midX - page.width / 2, y: room.midY - page.height / 2, width: page.width, height: page.height)
            if look == .bordered {
                for inset in [1, page.width * 0.045] {
                    let edge = box.insetBy(dx: inset, dy: inset), line: CGFloat = 1.5
                    // The space between two rectangles that turn opposite ways.
                    tints.addRect(edge)
                    let hole = edge.insetBy(dx: line, dy: line)
                    tints.addLines(between: [CGPoint(x: hole.minX, y: hole.minY), CGPoint(x: hole.minX, y: hole.maxY),
                                             CGPoint(x: hole.maxX, y: hole.maxY), CGPoint(x: hole.maxX, y: hole.minY)])
                    tints.closeSubpath()
                }
                box = box.insetBy(dx: page.width * 0.09, dy: page.height * 0.08)
            }
        }
        let texts = rows.map { row -> CGFloat in if case .words(let parts) = row { return length(parts) } else { return 0 } }
        let headings = rows.reduce(0) { sum, row -> CGFloat in
            switch row {
            case .frame: return sum + frameHeight
            case .basmalah: return sum + basmalahHeight
            case .words: return sum
            }
        }
        // The page is set as large as its room allows. At a line's height `h` its words fill `wide * h` lines, and
        // those and the headings, all `h` high, fill the room. A printed page has its fifteen.
        let wide = texts.reduce(0, +) * (look == .english ? 0.15 : 0.186) / box.width
        let fitted = wide > 0 ? (sqrt(headings * headings + 4 * wide * box.height) - headings) / (2 * wide) : box.height
        let step = look.isPrinted ? box.height / 15 : min(fitted, box.width * 0.17, box.height)
        let count = look.isPrinted ? max(15 - headings / (frameHeight + basmalahHeight) * 2, 1) : max(box.height / step - headings, 1)

        let lines = zip(rows, texts).flatMap { row, text -> [Row] in
            guard case .words(let parts) = row else { return [row] }
            return broken(parts, into: max(1, Int((count * text / max(texts.reduce(0, +), 1)).rounded()))).map { .words($0) }
        }
        let heights = lines.map { line -> CGFloat in
            switch line {
            case .frame: return look.isPrinted ? 1 : frameHeight
            case .basmalah: return look.isPrinted ? 1 : basmalahHeight
            case .words: return 1
            }
        }
        let height = min(box.height / max(heights.reduce(0, +), 1), box.width * 0.17)
        var y = box.minY + (box.height - height * heights.reduce(0, +)) / 2
        for (row, share) in zip(lines, heights) {
            let line = CGRect(x: box.minX, y: y, width: box.width, height: height * share)
            switch row {
            case .frame:
                if let frame = SurahHeadingPlate.outline(in: line.insetBy(dx: 0, dy: line.height * 0.05)) { tints.addPath(frame) }
                SkeletonLine(parts: [.word(6)]).draw(in: line.insetBy(dx: line.width * 0.41, dy: 0), words: bars, marks: tints)
            case .basmalah:
                SkeletonLine(parts: [.word(3), .word(4), .word(5), .word(5)], leftToRight: look == .english)
                    .draw(in: line.insetBy(dx: line.width * 0.3, dy: 0), words: bars, marks: tints)
            case .words(let parts):
                SkeletonLine(parts: parts, leftToRight: look == .english).draw(in: line, words: bars, marks: tints)
            }
            y += line.height
        }
        return (bars, tints)
    }
}

extension SurahHeadingPlate {
    /// The frame alone, as wide as `line`.
    static func outline(in line: CGRect) -> CGPath? {
        let scale = min(line.height, line.width / Frame.aspect) / Frame.bounds.height
        guard scale > 0, let path = Frame.path(stretchedBy: max(line.width - Frame.bounds.width * scale, 0) / scale) else { return nil }
        var place = CGAffineTransform(translationX: line.midX, y: line.midY).scaledBy(x: scale, y: -scale)
            .translatedBy(x: -Frame.bounds.midX, y: -Frame.bounds.midY)
        return path.copy(using: &place)
    }
}
#endif
