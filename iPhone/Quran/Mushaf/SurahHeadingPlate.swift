#if os(iOS)
import UIKit
import CoreText

/// What stands around a surah's name and the basmalah where the surah begins on a mushaf page: one round box with the
/// printed mushaf's carved ends, and on the one line between them the surah's number in its medallion, its name, and the
/// basmalah. The name and the basmalah are ordinary text on the page, so a tap, the player's tint and the page's fit all
/// still find them; the rest is drawn behind that text by `MushafPageLayoutManager`.
///
/// Abu, 2027-01-01, of a box with the name in a frame and the basmalah in a panel under it: "I was wondering why the text
/// for Surah header seemed so [small], it's because it used to be horizontal. Could we do that a fancier version but
/// horizontal and get rid of ayah number that's why it was so small". So both are on one row, as in Al-Quran and as
/// large as they are there, and the surah's ayah count is in the page's title instead. The row is lower than the two were.
///
/// What was settled before that and still holds: not too green (the name and the number are in the page's own ink, what
/// is drawn around them is soft), the basmalah in the accent color on every page, round all the way around, and one size
/// on every page (`unit`), whatever its letters came to.
final class SurahHeadingPlate: NSObject {
    let number: String
    /// What the name means, under it on an English page.
    let meaning: String?
    let accent: UIColor
    /// The page's reading direction: the number stands where the line starts.
    let leftToRight: Bool
    /// What every measure below follows (`unit(width:height:letters:)`).
    private let unit: CGFloat
    /// The height of the row. Every point of it is paid for by the page's letters (page 604 opens three surahs).
    let height: CGFloat
    /// The column's width.
    let width: CGFloat

    /// What a heading is sized by: the letters a full page of fifteen lines has in this room, so a surah's title is the
    /// same on a page of large letters (1 and 2), a page of short surahs and a page that is nearly all text. By the width
    /// of a phone held upright, so folding the bars away changes nothing either; by the height of a page lying down.
    /// - Parameter height: The page's room; 0 for a page that is not fitted to one, where `letters` is the same on every page.
    static func unit(width: CGFloat, height: CGFloat, letters: CGFloat) -> CGFloat {
        let wide = (width > 1 ? width : 360) / 16.5
        return min(wide, height > 1 ? height / 19 : max(letters, 20))
    }
    static func height(unit: CGFloat) -> CGFloat { (unit * 1.96).rounded() }

    init(number: String, meaning: String?, accent: UIColor, leftToRight: Bool, unit: CGFloat, width: CGFloat) {
        self.number = number
        self.meaning = meaning
        self.accent = accent
        self.leftToRight = leftToRight
        self.unit = unit
        self.width = width > 1 ? width : 360
        height = Self.height(unit: unit)
    }

    // A page is composed again and again; two equal headings must compare equal, or every pass would lay the page out anew.
    override func isEqual(_ object: Any?) -> Bool {
        guard let other = object as? SurahHeadingPlate else { return false }
        return number == other.number && meaning == other.meaning && accent == other.accent
            && leftToRight == other.leftToRight && unit == other.unit && width == other.width
    }

    override var hash: Int { number.hashValue ^ Int(height) }

    // MARK: The words

    /// From the edge the line starts at to the name, past the carved end and the medallion.
    var nameInset: CGFloat { unit * 2.7 }
    /// From the other edge to the basmalah.
    var basmalahInset: CGFloat { unit * 1.58 }
    /// How long the basmalah is. One length on every page, and so is the isti'adhah that stands for it.
    var basmalahWidth: CGFloat { unit * 7.1 }
    /// How tall the words' ink may stand, clear of the box's edge.
    var wordHeight: CGFloat { height * 0.8 }
    /// How wide the name may run before it is set smaller.
    var nameWidth: CGFloat { max(width - nameInset - basmalahInset - basmalahWidth - unit * 0.55, unit * 2) }

    /// The name's size, before it is shrunk to its room.
    var arabicNameSize: CGFloat { unit * 1.155 }
    var latinNameSize: CGFloat { unit * 0.74 }
    /// Where a name's baseline goes, from the top of the row, when its meaning stands under it.
    var latinBaseline: CGFloat { height * 0.475 }

    /// Between the title and the page's text over it and under it. A line of the text brings air of its own.
    var gap: CGFloat { max((unit * 0.08).rounded(), 2) }

    // MARK: Drawing

    /// The page's ink. The surah's name and its number are in it, as the ayahs are; the basmalah is in the accent.
    static let ink = UIColor.label

    /// `row` is the line the name and the basmalah stand on.
    func draw(in context: CGContext, row: CGRect) {
        let form = Form(row: row)
        let box = UIBezierPath(roundedRect: row, cornerRadius: form.corner).cgPath
        context.saveGState()
        context.addPath(box)
        context.clip()
        context.setFillColor(accent.withAlphaComponent(0.06).cgColor)
        context.fill(row)
        // The carving, everywhere in the box but on the field the words stand on.
        context.saveGState()
        context.addRect(row)
        context.addPath(form.field)
        context.clip(using: .evenOdd)
        context.setFillColor(accent.withAlphaComponent(0.5).cgColor)
        for isLeft in [true, false] {
            guard let end = Frame.end(in: row, isLeft: isLeft) else { continue }
            let reach = form.end + form.cusp
            context.saveGState()
            context.clip(to: CGRect(x: isLeft ? row.minX : row.maxX - reach, y: row.minY, width: reach, height: row.height))
            context.addPath(end)
            context.fillPath()
            context.restoreGState()
        }
        context.restoreGState()
        context.restoreGState()
        context.setStrokeColor(accent.withAlphaComponent(0.55).cgColor)
        context.setLineWidth(1)
        context.addPath(form.ends)
        context.strokePath()
        // Over the carving's own edge, which the corners cut.
        context.addPath(UIBezierPath(roundedRect: row.insetBy(dx: 0.5, dy: 0.5), cornerRadius: max(form.corner - 0.5, 0)).cgPath)
        context.strokePath()
        drawMedallion(in: context, row: row)
        drawMeaning(row: row)
    }

    private func drawMedallion(in context: CGContext, row: CGRect) {
        let reach = unit * 1.84, radius = unit * 0.6
        let center = CGPoint(x: leftToRight ? row.minX + reach : row.maxX - reach, y: row.midY)
        for (inset, line, strength) in [(0, 1, 0.65), (unit * 0.1, 0.6, 0.35)] as [(CGFloat, CGFloat, CGFloat)] {
            let ring = radius - inset
            context.setStrokeColor(accent.withAlphaComponent(strength).cgColor)
            context.setLineWidth(line)
            context.strokeEllipse(in: CGRect(x: center.x - ring, y: center.y - ring, width: ring * 2, height: ring * 2))
        }
        func font(_ points: CGFloat) -> UIFont { .roundedSystemFont(ofSize: points, weight: .semibold) }
        // As large as the inner ring holds it.
        let natural = Self.ink(of: number, font(radius))
        let points = radius * min(1.05, radius * 0.66 / max(hypot(natural.width, natural.height) / 2, 1))
        let text = NSAttributedString(string: number, attributes: [.font: font(points), .foregroundColor: Self.ink])
        // On its ink, not its line: digits have no descenders, so a centered line sits them high.
        text.draw(at: CGPoint(x: center.x - text.size().width / 2,
                              y: center.y + Self.ink(of: number, font(points)).midY - font(points).ascender))
    }

    private func drawMeaning(row: CGRect) {
        guard let meaning, !meaning.isEmpty else { return }
        func text(_ points: CGFloat) -> NSAttributedString {
            NSAttributedString(string: meaning, attributes: [.font: UIFont.roundedSystemFont(ofSize: points, weight: .medium),
                                                             .foregroundColor: UIColor.secondaryLabel])
        }
        let points = unit * 0.47, size = points * min(1, nameWidth / max(text(points).size().width, 1))
        let font = UIFont.roundedSystemFont(ofSize: size, weight: .medium)
        text(size).draw(at: CGPoint(x: row.minX + nameInset, y: row.minY + height * 0.8 - font.ascender))
    }

    static func ink(of text: String, _ font: UIFont) -> CGRect {
        CTLineGetBoundsWithOptions(CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font])),
                                   .useGlyphPathBounds)
    }

    /// The box's lines, by its height alone.
    struct Form {
        let corner: CGFloat, end: CGFloat, cusp: CGFloat
        /// What the words stand on: the box between its carved ends, each of which it bulges into.
        let field: CGPath
        /// The two curves it ends in.
        let ends: CGPath

        init(row: CGRect) {
            let corner = row.height * 0.3, end = row.height * 0.65, cusp = row.height * 0.22
            let inner = row.insetBy(dx: end, dy: 0), ends = CGMutablePath(), field = CGMutablePath()
            func curve(_ path: CGMutablePath, x: CGFloat, outward: CGFloat, from: CGFloat, to: CGFloat, joins: Bool) {
                let down: CGFloat = to > from ? 1 : -1, near = x - cusp * outward
                let start = CGPoint(x: near, y: from)
                if joins { path.addLine(to: start) } else { path.move(to: start) }
                path.addQuadCurve(to: CGPoint(x: x, y: from + cusp * down), control: CGPoint(x: near, y: from + cusp * down))
                path.addQuadCurve(to: CGPoint(x: x, y: to - cusp * down), control: CGPoint(x: x + cusp * 1.1 * outward, y: row.midY))
                path.addQuadCurve(to: CGPoint(x: near, y: to), control: CGPoint(x: near, y: to - cusp * down))
            }
            curve(ends, x: inner.maxX, outward: 1, from: row.minY, to: row.maxY, joins: false)
            curve(ends, x: inner.minX, outward: -1, from: row.maxY, to: row.minY, joins: false)
            curve(field, x: inner.maxX, outward: 1, from: row.minY, to: row.maxY, joins: false)
            curve(field, x: inner.minX, outward: -1, from: row.maxY, to: row.minY, joins: true)
            field.closeSubpath()
            (self.corner, self.end, self.cusp, self.field, self.ends) = (corner, end, cusp, field, ends)
        }
    }

    /// The printed mushaf's frame (U+E000 of `quran-common`), in the font's own units.
    enum Frame {
        static let bounds = CGRect(x: 0, y: -188, width: 8240, height: 1016)
        static let aspect = bounds.width / bounds.height

        private static let drawn: CGPath? = {
            guard let font = QuranFontCache.font(name: QuranGlyphFont.commonName, size: 1024) else { return nil }
            var character: UniChar = 0xE000
            var glyph = CGGlyph()
            guard CTFontGetGlyphsForCharacters(font as CTFont, &character, &glyph, 1) else { return nil }
            return CTFontCreatePathForGlyph(font as CTFont, glyph, nil)
        }()

        /// The frame as tall as `row`, with that end of it at that edge of the row.
        static func end(in row: CGRect, isLeft: Bool) -> CGPath? {
            guard let drawn else { return nil }
            let scale = row.height / bounds.height
            var place = CGAffineTransform(translationX: isLeft ? row.minX : row.maxX, y: row.midY).scaledBy(x: scale, y: -scale)
                .translatedBy(x: isLeft ? -bounds.minX : -bounds.maxX, y: -bounds.midY)
            return drawn.copy(using: &place)
        }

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
/// word is, a ring where an ayah ends, and the surah's frame where a surah begins. It has about as many lines as the page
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
            let room = MushafPageRenderCache.room(in: size)
            // The open book, by the reader's own rule: turned sideways, two pages, the first on the right.
            let isOpen = Settings.shared.mushafTwoPageSpread && size.width > size.height && room.width > room.height
            var shown: [MushafPage] = []
            // Never divided into pages for an outline's sake.
            if MushafPagination.isBuilt(quran: quran, qiraah: qiraah) {
                let pages = MushafPagination.pages(quran: quran, qiraah: qiraah)
                if let index = MushafPagination.pageIndex(surahID: surah, ayahID: ayah, in: pages) {
                    let first = isOpen && pages[index].page % 2 == 0 ? index - 1 : index
                    shown = (first...(isOpen ? first + 1 : first)).filter(pages.indices.contains).map { pages[$0] }
                }
            }
            let bars = CGMutablePath(), tints = CGMutablePath(), width = isOpen ? room.width / 2 : room.width
            for side in 0..<(isOpen ? 2 : 1) {
                let place = CGRect(x: room.maxX - width * CGFloat(side + 1), y: room.minY, width: width, height: room.height)
                let page = draw(shown.indices.contains(side) ? rows(of: shown[side], look) : anyPage, look, in: place)
                bars.addPath(page.bars)
                tints.addPath(page.tints)
            }
            return (bars, tints)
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
            let hafs = Settings.Riwayah.canonicalTag(settings.displayQiraahForArabic ?? "") == Settings.Riwayah.hafsTag
            return hafs && settings.resolvedMushafHafsPDFEdition == .alIslam ? .bordered : .printed
        }

        var isPrinted: Bool { self == .printed || self == .bordered }
    }

    private enum Row {
        /// The app's own heading, on one row, and a printed page's on two.
        case title, frame, basmalah
        case words([SkeletonLine.Part])
    }

    private static func rows(of page: MushafPage, _ look: Look) -> [Row] {
        let qiraah = Settings.shared.displayQiraahForArabic
        return page.segments.flatMap { segment -> [Row] in
            let id = segment.surah.id
            let heading: [Row] = segment.ayahs.first?.id != 1 ? [] : !look.isPrinted ? [.title] : id == 1 || id == 9 ? [.frame] : [.frame, .basmalah]
            return heading + [.words(segment.ayahs.flatMap { ayah -> [SkeletonLine.Part] in
                let text = look == .english ? ayah.textEnglishSaheeh : ayah.textArabic(for: qiraah, surahID: id)
                let words = text.split(separator: " ").compactMap { word -> SkeletonLine.Part? in
                    let letters = word.unicodeScalars.reduce(0) {
                        let kind = $1.properties.generalCategory
                        return $0 + (kind == .otherLetter || kind == .lowercaseLetter || kind == .uppercaseLetter ? 1 : 0)
                    }
                    return letters == 0 ? nil : .word(CGFloat(letters))
                }
                // A row that only another riwayah counts has no words here, and no number.
                return words.isEmpty ? [] : words + [.mark]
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

    /// A surah's frame and the basmalah under it on a printed page, in lines of its text.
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
                // Measured on the page itself: a border between two rules, the band the surah and the juz are named in,
                // and the page's number at the foot.
                func part(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CGRect {
                    CGRect(x: box.minX + page.width * x, y: box.minY + page.height * y, width: page.width * width, height: page.height * height)
                }
                for edge in [part(0.024, 0.029, 0.952, 0.942), part(0.075, 0.06, 0.85, 0.88)] {
                    tints.addRect(edge)
                    // The space between two rectangles that turn opposite ways.
                    let hole = edge.insetBy(dx: 1.5, dy: 1.5)
                    tints.addLines(between: [CGPoint(x: hole.minX, y: hole.minY), CGPoint(x: hole.minX, y: hole.maxY),
                                             CGPoint(x: hole.maxX, y: hole.maxY), CGPoint(x: hole.maxX, y: hole.minY)])
                    tints.closeSubpath()
                }
                let band = part(0.092, 0.074, 0.816, 0.032)
                tints.addRoundedRect(in: band, cornerWidth: band.height / 2, cornerHeight: band.height / 2)
                SkeletonLine.ring(in: part(0.4, 0.904, 0.2, 0.026), tints)
                box = part(0.107, 0.114, 0.786, 0.786)
            }
        }
        let texts = rows.map { row -> CGFloat in if case .words(let parts) = row { return length(parts) } else { return 0 } }
        // The app's own headings are one height on every page (`SurahHeadingPlate.unit`), a printed page's a share of its lines.
        let unit = SurahHeadingPlate.unit(width: box.width, height: box.height, letters: 0)
        let title = SurahHeadingPlate.height(unit: unit) + 3
        let frame = frameHeight * box.height / 15, basmalah = basmalahHeight * box.height / 15
        let headings = rows.reduce(0) { sum, row -> CGFloat in
            switch row {
            case .title: return sum + title
            case .frame: return sum + frame
            case .basmalah: return sum + basmalah
            case .words: return sum
            }
        }
        // The page is set as large as its room allows. At a line's height `h` its words fill `wide * h` lines, and
        // those, all `h` high, fill what the headings leave of the room. A printed page has its fifteen.
        let wide = texts.reduce(0, +) * (look == .english ? 0.15 : 0.186) / box.width
        let fitted = wide > 0 ? sqrt(max(box.height - headings, 1) / wide) : box.height
        let step = look.isPrinted ? box.height / 15 : min(fitted, box.width * 0.17, box.height)
        let count = look.isPrinted ? max(15 - headings / (frame + basmalah) * 2, 1) : max((box.height - headings) / step, 1)

        let lines = zip(rows, texts).flatMap { row, text -> [Row] in
            guard case .words(let parts) = row else { return [row] }
            return broken(parts, into: max(1, Int((count * text / max(texts.reduce(0, +), 1)).rounded()))).map { .words($0) }
        }
        let heights = lines.map { line -> CGFloat in
            switch line {
            case .title: return title / step
            case .frame, .basmalah, .words: return 1
            }
        }
        let height = min(box.height / max(heights.reduce(0, +), 1), box.width * 0.17)
        var y = box.minY + (box.height - height * heights.reduce(0, +)) / 2
        for (row, share) in zip(lines, heights) {
            let line = CGRect(x: box.minX, y: y, width: box.width, height: height * share)
            switch row {
            case .title:
                let plate = CGRect(x: line.minX, y: line.midY - (title - 3) / 2, width: line.width, height: title - 3)
                let heading = SurahHeadingPlate.outline(row: plate, unit: unit, leftToRight: look == .english)
                tints.addPath(heading.box)
                SkeletonLine(parts: [.word(5)]).draw(in: heading.name, words: bars, marks: tints)
                SkeletonLine(parts: [.word(3), .word(4), .word(5), .word(5)], leftToRight: look == .english)
                    .draw(in: heading.basmalah, words: tints, marks: tints)
            case .frame:
                if let frame = SurahHeadingPlate.outline(in: line.insetBy(dx: 0, dy: line.height * 0.05)) { tints.addPath(frame) }
                SkeletonLine(parts: [.word(6)]).draw(in: line.insetBy(dx: line.width * 0.41, dy: 0), words: bars, marks: tints)
            case .basmalah:
                SkeletonLine(parts: [.word(3), .word(4), .word(5), .word(5)], leftToRight: look == .english)
                    .draw(in: line.insetBy(dx: line.width * 0.3, dy: 0), words: tints, marks: tints)
            case .words(let parts):
                SkeletonLine(parts: parts, leftToRight: look == .english).draw(in: line, words: bars, marks: tints)
            }
            y += line.height
        }
        return (bars, tints)
    }
}

extension SurahHeadingPlate {
    /// The one-row heading in outline: its box and medallion, and where its name and its basmalah stand.
    static func outline(row: CGRect, unit: CGFloat, leftToRight: Bool) -> (box: CGPath, name: CGRect, basmalah: CGRect) {
        let plate = SurahHeadingPlate(number: "", meaning: nil, accent: .label, leftToRight: leftToRight, unit: unit, width: row.width)
        let form = Form(row: row), lines = CGMutablePath(), reach = unit * 1.84, radius = unit * 0.6
        lines.addPath(CGPath(roundedRect: row.insetBy(dx: 0.5, dy: 0.5), cornerWidth: form.corner, cornerHeight: form.corner, transform: nil))
        lines.addPath(form.ends)
        lines.addEllipse(in: CGRect(x: (leftToRight ? row.minX + reach : row.maxX - reach) - radius, y: row.midY - radius,
                                    width: radius * 2, height: radius * 2))
        let band = row.insetBy(dx: 0, dy: row.height * 0.22), nameWidth = unit * 2.8
        let name = CGRect(x: leftToRight ? row.minX + plate.nameInset : row.maxX - plate.nameInset - nameWidth, y: band.minY,
                          width: nameWidth, height: band.height)
        let basmalah = CGRect(x: leftToRight ? row.maxX - plate.basmalahInset - plate.basmalahWidth : row.minX + plate.basmalahInset,
                              y: band.minY, width: plate.basmalahWidth, height: band.height)
        return (lines.copy(strokingWithWidth: 1, lineCap: .round, lineJoin: .round, miterLimit: 1), name, basmalah)
    }

    /// The printed frame alone, as wide as `line`.
    static func outline(in line: CGRect) -> CGPath? {
        let scale = min(line.height, line.width / Frame.aspect) / Frame.bounds.height
        guard scale > 0, let path = Frame.path(stretchedBy: max(line.width - Frame.bounds.width * scale, 0) / scale) else { return nil }
        var place = CGAffineTransform(translationX: line.midX, y: line.midY).scaledBy(x: scale, y: -scale)
            .translatedBy(x: -Frame.bounds.midX, y: -Frame.bounds.midY)
        return path.copy(using: &place)
    }
}
#endif
