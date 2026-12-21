import SwiftUI

#if os(iOS)
// The drawings that are no chart: the Ka'bah from above with the seven circuits, the walk between Safa and
// Marwah, one hadith spreading through its narrators, and the parts of a chain.

enum FigureSpecial: Equatable {
    case tawaf, sai, spread, chain, zakah
}

struct FigureSpecialView: View {
    let special: FigureSpecial

    var body: some View {
        Canvas { context, size in
            let unit = size.width / 320
            switch special {
            case .tawaf: tawaf(context, size, unit)
            case .sai: sai(context, size, unit)
            case .spread: spread(context, size, unit)
            case .chain: chain(context, size, unit)
            case .zakah: zakah(context, size, unit)
            }
        }
        .aspectRatio(aspect, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement().accessibilityLabel(Text(verbatim: words))
    }

    private var aspect: CGFloat {
        switch special { case .tawaf: return 1.08; case .sai: return 1.5; case .spread: return 1.12; case .chain: return 0.92; case .zakah: return 1.6 }
    }

    private var words: String {
        switch special {
        case .tawaf: return "The Ka\u{2018}bah from above: each circuit begins and ends at the Black Stone, with the House on the pilgrim\u{2019}s left, and goes round the Hijr."
        case .sai: return "Seven walks between Safa and Marwah: the first starts at Safa and the seventh ends at Marwah."
        case .spread: return "One Companion told a hadith to several students, each told several more, and the compilers wrote it down from many roads."
        case .chain: return "A hadith has two parts: the chain of those who passed it on, and the text at its end."
        case .zakah: return "Of forty equal parts of the wealth, one is given."
        }
    }

    private func say(_ context: GraphicsContext, _ text: String, _ at: CGPoint, _ size: CGFloat, _ color: Color, _ weight: Font.Weight = .bold, anchor: UnitPoint = .center) {
        context.draw(Text(verbatim: text).font(.system(size: size, weight: weight)).foregroundColor(color), at: at, anchor: anchor)
    }

    // MARK: The Ka'bah from above

    private func tawaf(_ context: GraphicsContext, _ size: CGSize, _ unit: CGFloat) {
        let marble = CGRect(origin: .zero, size: size), middle = CGPoint(x: size.width / 2, y: size.height * 0.5)
        context.fill(Path(marble), with: .linearGradient(Gradient(colors: [.paint(0xf3efe6), .paint(0xdcd4c3)]), startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)))
        for ring in 1 ... 11 {
            let r = CGFloat(ring) * 16 * unit
            context.stroke(Path(ellipseIn: CGRect(x: middle.x - r, y: middle.y - r, width: r * 2, height: r * 2)), with: .color(.paint(0xb9ae97, 0.35)), lineWidth: 0.7 * unit)
        }
        // The House, its corners to the compass points as they are, north up.
        var turned = context
        turned.translateBy(x: middle.x, y: middle.y); turned.rotate(by: .degrees(-35))
        let half = 25 * unit
        // The door is in the north-east wall; the Hijr stands off the north-west one.
        var hijr = Path(); hijr.addArc(center: CGPoint(x: 0, y: -half - 5 * unit), radius: 19 * unit, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        turned.stroke(hijr, with: .color(.paint(0x9d927c)), style: StrokeStyle(lineWidth: 5 * unit, lineCap: .round))
        turned.fill(Path(CGRect(x: -half, y: -half, width: half * 2, height: half * 2)), with: .color(.paint(0x17130f)))
        turned.stroke(Path(CGRect(x: -half + 4 * unit, y: -half + 4 * unit, width: (half - 4 * unit) * 2, height: (half - 4 * unit) * 2)), with: .color(.paint(0xe5bf62)), lineWidth: 2 * unit)
        turned.fill(Path(CGRect(x: half - 2 * unit, y: half * 0.25, width: 4 * unit, height: 13 * unit)), with: .color(.paint(0xe5bf62)))
        // The Station stands before the door.
        turned.fill(Path(ellipseIn: CGRect(x: half + 13 * unit, y: half * 0.1, width: 7 * unit, height: 7 * unit)), with: .color(.paint(0xb8862d)))
        // The Black Stone, in the eastern corner.
        let corner = CGPoint(x: half, y: half)
        turned.fill(Path(ellipseIn: CGRect(x: corner.x - 5 * unit, y: corner.y - 5 * unit, width: 10 * unit, height: 10 * unit)), with: .color(.paint(0xd0643f)))
        turned.stroke(Path(ellipseIn: CGRect(x: corner.x - 5 * unit, y: corner.y - 5 * unit, width: 10 * unit, height: 10 * unit)), with: .color(.white), lineWidth: 1.4 * unit)
        // The seven circuits, one spiral: from the line of the Stone, counter-clockwise.
        let start = CGFloat(10) * .pi / 180
        var spiral = Path()
        for step in 0 ... 700 {
            let turn = Double(step) / 100, r = (62 + CGFloat(turn) * 12) * unit, a = Double(start) - turn * 2 * .pi
            let point = CGPoint(x: middle.x + CGFloat(cos(a)) * r, y: middle.y + CGFloat(sin(a)) * r)
            if step == 0 { spiral.move(to: point) } else { spiral.addLine(to: point) }
        }
        context.stroke(spiral, with: .color(.paint(0x2a8f86)), style: StrokeStyle(lineWidth: 3 * unit, lineCap: .round))
        for turn in 0 ..< 7 {
            let t = Double(turn) + 0.32, r = (62 + CGFloat(t) * 12) * unit, a = Double(start) - t * 2 * .pi
            let at = CGPoint(x: middle.x + CGFloat(cos(a)) * r, y: middle.y + CGFloat(sin(a)) * r), way = a - .pi / 2, s = 5 * unit
            var head = Path(); head.move(to: CGPoint(x: at.x + CGFloat(cos(way)) * s, y: at.y + CGFloat(sin(way)) * s))
            for side in [2.4, -2.4] { head.addLine(to: CGPoint(x: at.x + CGFloat(cos(way + side)) * s, y: at.y + CGFloat(sin(way + side)) * s)) }
            head.closeSubpath(); context.fill(head, with: .color(.paint(0x1c645d)))
        }
        // The line of the Stone, where each circuit is counted.
        var line = Path(); line.move(to: CGPoint(x: middle.x + CGFloat(cos(Double(start))) * 40 * unit, y: middle.y + CGFloat(sin(Double(start))) * 40 * unit)); line.addLine(to: CGPoint(x: middle.x + CGFloat(cos(Double(start))) * 150 * unit, y: middle.y + CGFloat(sin(Double(start))) * 150 * unit))
        context.stroke(line, with: .color(.paint(0xd0643f)), style: StrokeStyle(lineWidth: 1.6 * unit, dash: [4 * unit, 3 * unit]))
        for turn in 0 ..< 7 {
            let r = (68 + CGFloat(turn) * 12) * unit, at = CGPoint(x: middle.x + CGFloat(cos(Double(start))) * r, y: middle.y + CGFloat(sin(Double(start))) * r)
            context.fill(Path(ellipseIn: CGRect(x: at.x - 5.4 * unit, y: at.y - 5.4 * unit, width: 10.8 * unit, height: 10.8 * unit)), with: .color(.paint(0xf6f1e6)))
            say(context, "\(turn + 1)", at, 8 * unit, .paint(0x33180c))
        }
        let pill = CGRect(x: size.width - 104 * unit, y: size.height - 24 * unit, width: 98 * unit, height: 17 * unit)
        context.fill(Path(roundedRect: pill, cornerRadius: 8.5 * unit), with: .color(.paint(0xd0643f))); say(context, "Black Stone: start", CGPoint(x: pill.midX, y: pill.midY), 9.5 * unit, .white)
        var lead = Path(); lead.move(to: CGPoint(x: pill.maxX - 14 * unit, y: pill.minY)); lead.addLine(to: CGPoint(x: middle.x + CGFloat(cos(Double(start))) * 150 * unit, y: middle.y + CGFloat(sin(Double(start))) * 150 * unit + 3 * unit)); context.stroke(lead, with: .color(.paint(0xd0643f)), lineWidth: 1.2 * unit)
        say(context, "Hijr", CGPoint(x: middle.x - 34 * unit, y: middle.y - 46 * unit), 9 * unit, .paint(0x5a4d35))
        say(context, "Door", CGPoint(x: middle.x + 33 * unit, y: middle.y - 30 * unit), 8 * unit, .paint(0x5a4d35), .semibold)
        say(context, "N", CGPoint(x: 14 * unit, y: 20 * unit), 10 * unit, .paint(0x5a4d35)); say(context, "\u{2191}", CGPoint(x: 14 * unit, y: 9 * unit), 11 * unit, .paint(0x5a4d35))
    }

    // MARK: The walk between the hills

    private func sai(_ context: GraphicsContext, _ size: CGSize, _ unit: CGFloat) {
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [.paint(0xf5e7c4), .paint(0xe2c994)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        let left = 58 * unit, right = size.width - 58 * unit
        // The stretch between the green lights, where men hurry.
        context.fill(Path(CGRect(x: left + (right - left) * 0.22, y: 18 * unit, width: (right - left) * 0.3, height: size.height - 40 * unit)), with: .color(.paint(0x5a9a48, 0.2)))
        for (x, name) in [(24 * unit, "Safa"), (size.width - 24 * unit, "Marwah")] {
            var hill = Path(); hill.move(to: CGPoint(x: x - 34 * unit, y: size.height)); hill.addCurve(to: CGPoint(x: x + 34 * unit, y: size.height), control1: CGPoint(x: x - 20 * unit, y: 10 * unit), control2: CGPoint(x: x + 20 * unit, y: 10 * unit)); hill.closeSubpath()
            context.fill(hill, with: .linearGradient(Gradient(colors: [.paint(0xa27a4d), .paint(0x7d5a36)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            say(context, name, CGPoint(x: x, y: size.height - 14 * unit), 10.5 * unit, .white)
        }
        for walk in 0 ..< 7 {
            let y = (34 + CGFloat(walk) * 21) * unit, out = walk % 2 == 0, from = out ? left : right, to = out ? right : left, hue = out ? Color.paint(0x2a8f86) : .paint(0xd0643f)
            var line = Path(); line.move(to: CGPoint(x: from, y: y)); line.addLine(to: CGPoint(x: to, y: y))
            if walk < 6 { line.addQuadCurve(to: CGPoint(x: to, y: y + 21 * unit), control: CGPoint(x: to + (out ? 12 : -12) * unit, y: y + 10.5 * unit)) }
            context.stroke(line, with: .color(hue), style: StrokeStyle(lineWidth: 3 * unit, lineCap: .round))
            let tip = CGPoint(x: from + (to - from) * 0.72, y: y), s: CGFloat = out ? 6 : -6
            var head = Path(); head.move(to: CGPoint(x: tip.x + s * unit, y: y)); head.addLine(to: CGPoint(x: tip.x - s * 0.5 * unit, y: y - 5 * unit)); head.addLine(to: CGPoint(x: tip.x - s * 0.5 * unit, y: y + 5 * unit)); head.closeSubpath(); context.fill(head, with: .color(hue))
            let at = CGPoint(x: (left + right) / 2, y: y)
            context.fill(Path(ellipseIn: CGRect(x: at.x - 8 * unit, y: at.y - 8 * unit, width: 16 * unit, height: 16 * unit)), with: .color(hue)); say(context, "\(walk + 1)", at, 10 * unit, .white)
        }
        say(context, "between the green lights", CGPoint(x: left + (right - left) * 0.37, y: 10 * unit), 7.5 * unit, .paint(0x3c6b2f), .semibold)
    }

    // MARK: One hadith, many roads

    private func spread(_ context: GraphicsContext, _ size: CGSize, _ unit: CGFloat) {
        let rows: [(name: String, count: Int, hex: UInt32)] = [("The Prophet \u{FDFA}", 1, 0xd9962e), ("Companions", 3, 0xd0643f), ("Successors", 7, 0x2a8f86), ("Their students", 13, 0x3f78c9), ("The books", 6, 0x9a5fb5)]
        let gap = size.height / CGFloat(rows.count)
        func spot(_ row: Int, _ index: Int) -> CGPoint {
            let count = rows[row].count, wide = size.width - 40 * unit
            let span = count == 1 ? 0 : wide * min(1, 0.42 + 0.075 * CGFloat(count))
            return CGPoint(x: size.width / 2 + (count == 1 ? 0 : (CGFloat(index) / CGFloat(count - 1) - 0.5) * span), y: gap * (CGFloat(row) + 0.4))
        }
        for row in 1 ..< rows.count {
            for index in 0 ..< rows[row].count {
                let share = Double(index) / Double(max(rows[row].count - 1, 1)) * Double(rows[row - 1].count - 1)
                var from = [Int(share.rounded())]
                if row == rows.count - 1 { from = [max(0, from[0] - 2), from[0], min(rows[row - 1].count - 1, from[0] + 2)] }
                for parent in Set(from) {
                    let a = spot(row - 1, parent), b = spot(row, index)
                    var path = Path(); path.move(to: a); path.addCurve(to: b, control1: CGPoint(x: a.x, y: (a.y + b.y) / 2), control2: CGPoint(x: b.x, y: (a.y + b.y) / 2))
                    context.stroke(path, with: .color(.paint(rows[row].hex, 0.55)), lineWidth: 1.5 * unit)
                }
            }
        }
        for row in rows.indices {
            for index in 0 ..< rows[row].count {
                let at = spot(row, index), r = (row == 0 ? 9 : row == 4 ? 7 : 5.4) * unit
                let box = CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)
                context.fill(row == 4 ? Path(roundedRect: box.insetBy(dx: 1.4 * unit, dy: 0), cornerRadius: 2 * unit) : Path(ellipseIn: box), with: .color(.paint(rows[row].hex)))
            }
            let y = gap * (CGFloat(row) + 0.4) + (row == 0 ? 17 : 15) * unit
            let words = Text(verbatim: rows[row].name).font(.system(size: 10.5 * unit, weight: .bold)).foregroundColor(.primary)
            let wide = context.resolve(words).measure(in: CGSize(width: 300, height: 40)).width
            context.fill(Path(roundedRect: CGRect(x: size.width / 2 - wide / 2 - 5 * unit, y: y - 7 * unit, width: wide + 10 * unit, height: 14 * unit), cornerRadius: 7 * unit), with: .color(Color(uiColorSafe: true).opacity(0.86)))
            context.draw(words, at: CGPoint(x: size.width / 2, y: y))
        }
    }

    // MARK: The chain and the text

    private func chain(_ context: GraphicsContext, _ size: CGSize, _ unit: CGFloat) {
        let links: [(String, String, UInt32)] = [("Al-Bukhari", "wrote it in his book, d. 256 AH", 0x9a5fb5), ("Al-Humaydi", "his teacher, d. 219 AH", 0x3f78c9), ("Sufyan ibn Uyaynah", "d. 198 AH", 0x3f78c9), ("Yahya ibn Sa\u{2018}id", "d. 143 AH", 0x2a8f86), ("Muhammad ibn Ibrahim", "d. 120 AH", 0x2a8f86), ("Alqamah ibn Waqqas", "heard Umar on the pulpit", 0x2a8f86), ("Umar ibn al-Khattab", "heard the Prophet \u{FDFA}", 0xd0643f)]
        let step = (size.height - 74 * unit) / CGFloat(links.count), x = 24 * unit
        var line = Path(); line.move(to: CGPoint(x: x, y: 20 * unit)); line.addLine(to: CGPoint(x: x, y: size.height - 62 * unit)); context.stroke(line, with: .color(.primary.opacity(0.22)), lineWidth: 2.5 * unit)
        for (index, link) in links.enumerated() {
            let y = (CGFloat(index) + 0.5) * step + 4 * unit
            context.fill(Path(ellipseIn: CGRect(x: x - 9 * unit, y: y - 9 * unit, width: 18 * unit, height: 18 * unit)), with: .color(.paint(link.2))); say(context, "\(index + 1)", CGPoint(x: x, y: y), 9.5 * unit, .white)
            say(context, link.0, CGPoint(x: x + 18 * unit, y: y - 6 * unit), 12 * unit, .primary, anchor: .leading)
            say(context, link.1, CGPoint(x: x + 18 * unit, y: y + 8 * unit), 9.5 * unit, .secondary, .medium, anchor: .leading)
        }
        let edge = size.width - 62 * unit, end = size.height - 74 * unit
        var brace = Path(); brace.move(to: CGPoint(x: edge, y: 12 * unit)); brace.addLine(to: CGPoint(x: edge + 7 * unit, y: 12 * unit)); brace.addLine(to: CGPoint(x: edge + 7 * unit, y: end)); brace.addLine(to: CGPoint(x: edge, y: end))
        context.stroke(brace, with: .color(.primary.opacity(0.4)), style: StrokeStyle(lineWidth: 1.5 * unit, lineJoin: .round))
        say(context, "Isnad", CGPoint(x: edge + 14 * unit, y: end / 2 - 4 * unit), 11 * unit, .primary, anchor: .leading); say(context, "the chain", CGPoint(x: edge + 14 * unit, y: end / 2 + 9 * unit), 8.5 * unit, .secondary, .medium, anchor: .leading)
        let box = CGRect(x: 8 * unit, y: size.height - 58 * unit, width: size.width - 16 * unit, height: 50 * unit)
        context.fill(Path(roundedRect: box, cornerRadius: 12 * unit), with: .color(.paint(0xd9962e, 0.2)))
        say(context, "Matn: the text", CGPoint(x: box.minX + 12 * unit, y: box.minY + 15 * unit), 10.5 * unit, .primary, anchor: .leading)
        say(context, "\u{201C}Deeds are only by intentions \u{2026}\u{201D}", CGPoint(x: box.minX + 12 * unit, y: box.minY + 34 * unit), 12 * unit, .primary, .medium, anchor: .leading)
    }

    // MARK: One part in forty

    private func zakah(_ context: GraphicsContext, _ size: CGSize, _ unit: CGFloat) {
        let wide = size.width / 8, high = size.height / 5
        for index in 0 ..< 40 {
            let at = CGPoint(x: (CGFloat(index % 8) + 0.5) * wide, y: (CGFloat(index / 8) + 0.5) * high), r = min(wide, high) * 0.4, given = index == 39
            let box = CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)
            context.fill(Path(ellipseIn: box), with: .linearGradient(Gradient(colors: given ? [.paint(0x57b7ac), .paint(0x2a8f86)] : [.paint(0xf0c768), .paint(0xc98a2b)]), startPoint: box.origin, endPoint: CGPoint(x: box.maxX, y: box.maxY)))
            context.stroke(Path(ellipseIn: box.insetBy(dx: 4 * unit, dy: 4 * unit)), with: .color(.white.opacity(0.45)), lineWidth: 1.2 * unit)
            if given { context.draw(Text(Image(systemName: "gift.fill")).font(.system(size: 14 * unit, weight: .bold)).foregroundColor(.white), at: at) }
        }
    }
}
#endif
