#if os(iOS)
import UIKit

// The share card as every share sheet draws it: the ayah's (ShareAyah.swift), the hadith's
// (ShareHadith.swift) and a Name of Allah's (ShareName.swift). Each sheet builds its own column of
// pieces; this file measures them, paints the chosen backdrop (ShareBackdrop.swift) under them and
// signs the card with the app's line. One composer, so the three cards cannot drift apart: they were
// three copies of one drawing routine until 2026-11-30, and only the ayah's had the designs.

/// One drawn piece of a share card, in its column, top to bottom.
struct ShareCardPiece {
    enum Kind {
        /// Words, wrapped to the column.
        case text(NSAttributedString)
        /// A reference: one centered line between two flanks.
        case heading(NSAttributedString)
        /// The diamond rule between what is recited and what explains it.
        case rule
        /// Small capsules in centered rows (a hadith's tags).
        case chips([ShareCardChip])
        /// A drawing laid out ahead of time (a chain of narrators).
        case diagram(ShareCardDiagram)
    }
    let kind: Kind
    /// The space above it; none above the first piece.
    let gapAbove: CGFloat
}

/// One capsule of a `.chips` piece: its words, already in their inks, on a tint of the card's own.
struct ShareCardChip {
    let text: NSAttributedString
    let fill: UIColor
    var stroke: UIColor? = nil
}

/// A drawing with a size of its own. Wider than the card's column, it is drawn smaller; where that
/// would take it below `minimumScale` the card itself grows wider to hold it (a tree of narrators).
struct ShareCardDiagram {
    let size: CGSize
    var minimumScale: CGFloat = 0.62
    /// Draws into (0, 0, size).
    let draw: (CGContext) -> Void
}

/// The inks a card is drawn in: its backdrop's palette, and the accent made readable on its ground.
/// The classic card keeps the reader's accent, the designs carry their own. The accent is dynamic
/// (4.5:1 in each appearance), so it is resolved for the card's ground, not the phone's.
struct ShareCardInks {
    let palette: ShareBackdrop.Palette
    let accent: UIColor

    init(palette: ShareBackdrop.Palette, accent: UIColor) {
        self.palette = palette
        self.accent = accent
    }

    init(backdrop: ShareBackdrop, readerAccent: UIColor) {
        let palette = backdrop.palette
        self.palette = palette
        accent = ShareInk.readable(palette.accent ?? readerAccent, on: palette.ground, dark: palette.isDark, minimum: 4.5)
    }

    /// `text` with every run made readable on the card's ground (3:1): a tajweed colour, a grade's
    /// colour, anything made for the reader's own page.
    func inked(_ text: NSAttributedString) -> NSAttributedString {
        let copy = NSMutableAttributedString(attributedString: text.shownMarks)
        ShareInk.enforce(copy, palette: palette, minimum: 3)
        return copy
    }
}

enum ShareCardComposer {
    /// The widest a card's layout measure gets from the screen (every iPhone is under it).
    static let widthCap: CGFloat = 500
    /// The widest a card grows to hold a drawing wider than its column.
    static let widestCard: CGFloat = 1600
    /// The measure words keep on a card that grew wider than a phone.
    static let widestMeasure: CGFloat = 520
    /// The tallest run of words a card draws before it stops and points to the app.
    static let tallestText: CGFloat = 12_000
    /// The largest bitmap a card may take, in pixels (4 bytes each): about 96 MB.
    static let mostPixels: CGFloat = 24_000_000

    /// The card's width for a screen: the screen's, less the sheet's margins, never past `widthCap`.
    static func width(screenWidth: CGFloat) -> CGFloat { min(screenWidth - 50, widthCap) }

    /// The width of the column words are set in on a card of `width` (before any drawing widens it).
    static func column(width: CGFloat, backdrop: ShareBackdrop) -> CGFloat {
        width - 2 * backdrop.padding(forWidth: width)
    }

    private static let drawing: NSStringDrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]

    /// The card: the backdrop, the pieces in a column, and the app's line under them. `watermark` is
    /// the editorial design's large faint Arabic. `overflowNote` closes a run of words cut at
    /// `tallestText` (the longest narrations run to 31,700 characters: a card 20,000 points tall was
    /// about 250 MB a bitmap, and a jetsam kill as the sheet opened). Safe off the main thread.
    static func render(pieces: [ShareCardPiece], backdrop: ShareBackdrop, inks: ShareCardInks, width: CGFloat,
                       watermark: NSAttributedString? = nil, overflowNote: NSAttributedString? = nil) -> UIImage {
        let palette = inks.palette
        let accent = inks.accent

        // --- The card's width: its own, or as much wider as its widest drawing needs to stay readable.
        var cardWidth = width
        var padding = backdrop.padding(forWidth: cardWidth)
        var column = cardWidth - 2 * padding
        let needed = pieces.reduce(CGFloat(0)) { widest, piece in
            if case .diagram(let diagram) = piece.kind { return max(widest, diagram.size.width * diagram.minimumScale) }
            return widest
        }
        while column < needed, cardWidth < widestCard {
            cardWidth = min(widestCard, cardWidth + 20)
            padding = backdrop.padding(forWidth: cardWidth)
            column = cardWidth - 2 * padding
        }
        let headroom = backdrop.headroom(forWidth: cardWidth)
        // Words keep a reading measure on a card a drawing made wide.
        let measure = cardWidth > width ? min(column, widestMeasure) : column

        // --- Measure
        func height(of string: NSAttributedString) -> CGFloat {
            ceil(string.boundingRect(with: CGSize(width: measure, height: .greatestFiniteMagnitude), options: drawing, context: nil).height)
        }
        var laid: [(piece: ShareCardPiece, height: CGFloat, rows: [[(chip: ShareCardChip, size: CGSize)]])] = []
        for piece in pieces {
            switch piece.kind {
            case .text(let string):
                var tall = height(of: string)
                if tall > tallestText, let overflowNote, let cut = truncated(string, measure: measure, note: overflowNote) {
                    tall = height(of: cut)
                    laid.append((ShareCardPiece(kind: .text(cut), gapAbove: piece.gapAbove), tall, []))
                } else {
                    laid.append((piece, tall, []))
                }
            case .heading(let string):
                laid.append((piece, height(of: string), []))
            case .rule:
                laid.append((piece, 9, []))
            case .chips(let chips):
                let rows = chipRows(chips, measure: measure)
                let tall = rows.reduce(CGFloat(0)) { $0 + ($1.map(\.size.height).max() ?? 0) } + CGFloat(max(0, rows.count - 1)) * chipGap
                laid.append((piece, ceil(tall), rows))
            case .diagram(let diagram):
                let scale = min(1, column / max(1, diagram.size.width))
                laid.append((piece, ceil(diagram.size.height * scale), []))
            }
        }
        let contentHeight = laid.reduce(CGFloat(0)) { $0 + $1.piece.gapAbove + $1.height }

        // --- The app's line, quiet under everything: it signs the card, the words are the subject.
        let brandFont = UIFont.roundedSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .footnote).pointSize, weight: .semibold)
        let brand = NSAttributedString(string: AppIdentifiers.appFullName, attributes: [.font: brandFont, .foregroundColor: palette.caption])
        let brandGap: CGFloat = 7
        let logo = UIImage(named: AppIdentifiers.appName)
        let logoSide = logo == nil ? 0 : max(16, ceil(brand.size().height) + 2)
        let brandTextWidth = min(ceil(brand.size().width), column - logoSide - brandGap)
        let brandHeight = max(logoSide, ceil(brand.size().height))

        let frameHeight = contentHeight + (laid.isEmpty ? 0 : 26) + brandHeight
        let canvas = CGRect(x: 0, y: 0, width: cardWidth, height: headroom.top + padding + frameHeight + padding + headroom.bottom)
        let textFrame = CGRect(x: padding, y: headroom.top + padding, width: column, height: frameHeight)
        let measureX = (canvas.midX - measure / 2).rounded()

        // A long passage makes a tall card: past ~1,800 pt it is drawn at 2x rather than the screen's
        // 3x, and never past `mostPixels` whatever its size (a tree of sixty roads).
        let format = UIGraphicsImageRendererFormat.default()
        if canvas.height > 1800 { format.scale = 2 }
        format.scale = max(1, min(format.scale, (mostPixels / max(1, canvas.width * canvas.height)).squareRoot()))
        let card = UIGraphicsImageRenderer(size: canvas.size, format: format).image { context in
            let cg = context.cgContext
            backdrop.paint(canvas: canvas, textFrame: textFrame, watermark: watermark, accent: accent, in: cg)

            var y = textFrame.minY
            for item in laid {
                y += item.piece.gapAbove
                switch item.piece.kind {
                case .text(let string):
                    string.draw(with: CGRect(x: measureX, y: y, width: measure, height: canvas.height), options: drawing, context: nil)
                case .heading(let string):
                    string.draw(with: CGRect(x: measureX, y: y, width: measure, height: canvas.height), options: drawing, context: nil)
                    let half = min(measure, ceil(string.size().width)) / 2
                    let reach = min(44, measure / 2 - half - 20)
                    if reach >= 12 {
                        ShareBackdrop.drawFlanks(center: CGPoint(x: canvas.midX, y: (y + item.height * 0.56).rounded()),
                                                 halfWidth: half, reach: reach, color: accent, in: cg)
                    }
                case .rule:
                    ShareBackdrop.drawDivider(center: CGPoint(x: canvas.midX, y: (y + item.height / 2).rounded()), reach: 34, color: accent, in: cg)
                case .chips:
                    var rowY = y
                    for row in item.rows {
                        let rowHeight = row.map(\.size.height).max() ?? 0
                        let rowWidth = row.reduce(CGFloat(0)) { $0 + $1.size.width } + CGFloat(max(0, row.count - 1)) * chipGap
                        var x = (canvas.midX - rowWidth / 2).rounded()
                        for entry in row {
                            let rect = CGRect(x: x, y: rowY + (rowHeight - entry.size.height) / 2, width: entry.size.width, height: entry.size.height)
                            let capsule = UIBezierPath(roundedRect: rect, cornerRadius: rect.height / 2)
                            cg.setFillColor(entry.chip.fill.cgColor)
                            cg.addPath(capsule.cgPath)
                            cg.fillPath()
                            if let stroke = entry.chip.stroke {
                                cg.setStrokeColor(stroke.cgColor)
                                cg.setLineWidth(1)
                                cg.addPath(UIBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), cornerRadius: rect.height / 2).cgPath)
                                cg.strokePath()
                            }
                            let words = entry.chip.text.size()
                            entry.chip.text.draw(at: CGPoint(x: rect.midX - ceil(words.width) / 2, y: rect.midY - ceil(words.height) / 2))
                            x += entry.size.width + chipGap
                        }
                        rowY += rowHeight + chipGap
                    }
                case .diagram(let diagram):
                    let scale = min(1, column / max(1, diagram.size.width))
                    cg.saveGState()
                    cg.translateBy(x: (canvas.midX - diagram.size.width * scale / 2).rounded(), y: y)
                    cg.scaleBy(x: scale, y: scale)
                    diagram.draw(cg)
                    cg.restoreGState()
                }
                y += item.height
            }

            let brandWidth = logoSide + (logo == nil ? 0 : brandGap) + brandTextWidth
            let brandX = canvas.midX - brandWidth / 2
            let brandY = textFrame.maxY - brandHeight
            if let logo {
                let rect = CGRect(x: brandX, y: brandY + (brandHeight - logoSide) / 2, width: logoSide, height: logoSide)
                cg.saveGState()
                cg.addPath(UIBezierPath(roundedRect: rect, cornerRadius: logoSide * 0.25).cgPath)
                cg.clip()
                logo.draw(in: rect)
                cg.restoreGState()
            }
            brand.draw(with: CGRect(x: brandX + logoSide + (logo == nil ? 0 : brandGap), y: brandY + (brandHeight - ceil(brand.size().height)) / 2,
                                    width: brandTextWidth, height: brandHeight),
                       options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], context: nil)
        }
        return UIGraphicsImageRenderer(size: canvas.size, format: format).image { _ in
            UIBezierPath(roundedRect: canvas, cornerRadius: backdrop.cornerRadius).addClip()
            card.draw(at: .zero)
        }
    }

    // MARK: Chips

    private static let chipGap: CGFloat = 6

    /// The chips in rows no wider than the measure, each chip whole. One with more to say than a row holds
    /// (a long rule's name at a large text size) is set smaller, as the words were cut off at both ends.
    private static func chipRows(_ chips: [ShareCardChip], measure: CGFloat) -> [[(chip: ShareCardChip, size: CGSize)]] {
        var rows: [[(chip: ShareCardChip, size: CGSize)]] = []
        var row: [(chip: ShareCardChip, size: CGSize)] = []
        var used: CGFloat = 0
        for whole in chips {
            let chip = fitted(whole, in: measure - 20)
            let words = chip.text.size()
            let size = CGSize(width: min(measure, ceil(words.width) + 20), height: ceil(words.height) + 10)
            if !row.isEmpty, used + chipGap + size.width > measure {
                rows.append(row)
                row = []
                used = 0
            }
            used += (row.isEmpty ? 0 : chipGap) + size.width
            row.append((chip, size))
        }
        if !row.isEmpty { rows.append(row) }
        return rows
    }

    /// `chip` in the largest type that keeps its words inside `room`.
    private static func fitted(_ chip: ShareCardChip, in room: CGFloat) -> ShareCardChip {
        let width = ceil(chip.text.size().width)
        guard width > room, room > 0 else { return chip }
        let text = NSMutableAttributedString(attributedString: chip.text)
        text.enumerateAttribute(.font, in: NSRange(location: 0, length: text.length)) { value, range, _ in
            guard let font = value as? UIFont else { return }
            // A hair under, because glyph widths do not shrink in exact step with the size.
            text.addAttribute(.font, value: font.withSize(font.pointSize * room / width * 0.98), range: range)
        }
        return ShareCardChip(text: text, fill: chip.fill, stroke: chip.stroke)
    }

    // MARK: Overflow

    /// `string` cut at the last line that fits `tallestText`, closed with `note`; nil when it fits.
    private static func truncated(_ string: NSAttributedString, measure: CGFloat, note: NSAttributedString) -> NSAttributedString? {
        let storage = NSTextStorage(attributedString: string)
        let layout = NSLayoutManager()
        storage.addLayoutManager(layout)
        let container = NSTextContainer(size: CGSize(width: measure, height: tallestText))
        container.lineFragmentPadding = 0
        layout.addTextContainer(container)
        let shown = layout.characterRange(forGlyphRange: layout.glyphRange(for: container), actualGlyphRange: nil)
        guard shown.length > 0, shown.length < string.length else { return nil }
        let cut = NSMutableAttributedString(attributedString: string.attributedSubstring(from: NSRange(location: 0, length: shown.length)))
        cut.append(NSAttributedString(string: "\n\n", attributes: note.attributes(at: 0, effectiveRange: nil)))
        cut.append(note)
        return cut
    }

    // MARK: Words

    /// A paragraph style for a card's words. Latin lines name their direction: the natural one
    /// resolves to the right edge when the interface is Arabic.
    static func paragraph(_ alignment: NSTextAlignment, _ direction: NSWritingDirection = .natural,
                          lineSpacing: CGFloat = 0, paragraphSpacing: CGFloat = 0) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.alignment = alignment
        style.baseWritingDirection = direction
        style.lineSpacing = lineSpacing
        style.paragraphSpacing = paragraphSpacing
        return style
    }

    /// A small label over what it names (a translator, the note, the chain). Spaced capitals in the
    /// Latin script only: tracking pulls joined Arabic letters apart.
    static func kicker(_ string: String, color: UIColor, paragraph: NSParagraphStyle) -> NSAttributedString {
        let font = UIFont.roundedSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .caption2).pointSize, weight: .semibold)
        // The honorific ﷺ is one sign, not joined letters: "CHAIN TO THE PROPHET ﷺ" still takes capitals.
        let latin = string.unicodeScalars.allSatisfy { $0.value < 0x250 || $0.value == 0xFDFA }
        var attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: paragraph]
        if latin { attributes[.kern] = 0.9 }
        return NSAttributedString(string: latin ? string.uppercased() : string, attributes: attributes)
    }
}
#endif
