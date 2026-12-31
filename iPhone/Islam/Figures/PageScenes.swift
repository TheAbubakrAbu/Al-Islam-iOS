import SwiftUI

#if os(iOS)
// The scenes that open the pages of numbers and drawings (Abu, 2026-12-30: "for each graphics and artwork
// maybe put an actual graphic or artwork too at the top similar to duas"): the Stats pages, the In Pictures
// pages and the pages that explain a thing. The same brush and the same rule as every other scene: a place
// and its things, no one in it and nothing unseen. Each shows its page's own subject, and what stands in it
// stands above the words, which lie along the foot.

private extension ScenePainter {
    /// A disc of the sun on its road, with a small light round it.
    func bead(_ x: Double, _ y: Double, _ r: Double, _ hex: UInt32, glow light: UInt32) {
        glow(x, y, r * 4.2, light, 0.55)
        c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(.paint(hex)))
    }

    /// The moon's lit part, `age` of the month from 0 to 1, the dark part faint.
    func phase(_ x: Double, _ y: Double, _ r: Double, age: Double) {
        c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(.paint(0x3a4170, 0.75)))
        let lit = (1 - cos(age * 2 * .pi)) / 2, waxing = age <= 0.5
        if lit > 0.6 { glow(x, y, r * 3, 0xdfe9ff, 0.3 * lit) }
        guard lit > 0.02 else { return }
        var path = Path()
        path.addArc(center: p(x, y), radius: r, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: !waxing)
        let bend = r * (1 - 2 * lit) * (waxing ? 1 : -1) * 1.33
        path.addCurve(to: p(x, y - r), control1: p(x + bend, y + r * 0.72), control2: p(x + bend, y - r * 0.72))
        c.fill(path, with: .color(.paint(0xfdf7e6)))
    }

    /// A round wooden bead, lit from the left.
    func woodBead(_ x: Double, _ y: Double, _ r: Double, _ colors: [UInt32]) {
        c.fill(Path(ellipseIn: CGRect(x: x - r * 0.9, y: y + r * 0.55, width: r * 2.1, height: r * 0.9)), with: .color(.paint(0x000000, 0.25)))
        c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
               with: .radialGradient(Gradient(colors: colors.map { .paint($0) }), center: p(x - r * 0.35, y - r * 0.4), startRadius: 0, endRadius: r * 1.5))
        c.fill(Path(ellipseIn: CGRect(x: x - r * 0.55, y: y - r * 0.62, width: r * 0.55, height: r * 0.38)), with: .color(.paint(0xffffff, 0.55)))
    }

    /// An open book lying on a table, its foot at `y`, `w` wide, with lines of writing.
    func openBook(_ x: Double, _ y: Double, _ w: Double, cover: UInt32 = 0x6b2f2a) {
        shape([(x - w * 0.52, y - w * 0.02), (x - w * 0.42, y - w * 0.26), (x + w * 0.42, y - w * 0.26), (x + w * 0.52, y - w * 0.02), (x, y + w * 0.05)], .color(.paint(cover)))
        for side in [-1.0, 1.0] {
            var page = Path()
            page.move(to: p(x, y + w * 0.02))
            page.addCurve(to: p(x + side * w * 0.49, y - w * 0.04), control1: p(x + side * w * 0.14, y - w * 0.08), control2: p(x + side * w * 0.34, y - w * 0.07))
            page.addLine(to: p(x + side * w * 0.4, y - w * 0.27))
            page.addCurve(to: p(x, y - w * 0.22), control1: p(x + side * w * 0.28, y - w * 0.3), control2: p(x + side * w * 0.1, y - w * 0.3))
            page.closeSubpath()
            c.fill(page, with: across(side < 0 ? [0xfff6de, 0xe2cba0] : [0xe2cba0, 0xfff6de], side < 0 ? x - w * 0.5 : x, side < 0 ? x : x + w * 0.5))
            for row in 0 ..< 5 {
                let k = Double(row) * w * 0.042
                c.stroke(outline([(x + side * w * 0.07, y - w * 0.21 + k), (x + side * w * (0.36 + Double(row) * 0.016), y - w * 0.235 + k)], closed: false),
                         with: .color(.paint(0x3a2a1c, 0.72)), style: StrokeStyle(lineWidth: max(0.8, w * 0.011), lineCap: .round, dash: [w * 0.05, w * 0.016, w * 0.08, w * 0.02], dashPhase: Double(row) * 3))
            }
        }
    }

    /// A clay oil lamp with its flame.
    func oilLamp(_ x: Double, _ y: Double, _ w: Double, lit: Bool = true) {
        if lit { glow(x + w * 0.55, y - w * 0.52, w * 2.1, 0xffb14e, 0.75) }
        var bowl = Path()
        bowl.move(to: p(x - w * 0.42, y - w * 0.16)); bowl.addCurve(to: p(x + w * 0.62, y - w * 0.3), control1: p(x - w * 0.36, y - w * 0.46), control2: p(x + w * 0.3, y - w * 0.36))
        bowl.addCurve(to: p(x - w * 0.02, y), control1: p(x + w * 0.5, y - w * 0.12), control2: p(x + w * 0.24, y)); bowl.addCurve(to: p(x - w * 0.42, y - w * 0.16), control1: p(x - w * 0.24, y), control2: p(x - w * 0.42, y - w * 0.04))
        c.fill(bowl, with: across([0xf0a86c, 0xa85a34], x - w * 0.4, x + w * 0.6))
        c.stroke(Path(ellipseIn: CGRect(x: x - w * 0.66, y: y - w * 0.32, width: w * 0.3, height: w * 0.24)), with: .color(.paint(0xa85f38)), lineWidth: w * 0.07)
        guard lit else { return }
        var flame = Path()
        flame.move(to: p(x + w * 0.57, y - w * 0.3)); flame.addCurve(to: p(x + w * 0.57, y - w * 0.78), control1: p(x + w * 0.4, y - w * 0.44), control2: p(x + w * 0.54, y - w * 0.56))
        flame.addCurve(to: p(x + w * 0.57, y - w * 0.3), control1: p(x + w * 0.62, y - w * 0.56), control2: p(x + w * 0.74, y - w * 0.44))
        c.fill(flame, with: down([0xffe48a, 0xff9a3c], y - w * 0.78, y - w * 0.3))
        c.fill(Path(ellipseIn: CGRect(x: x + w * 0.52, y: y - w * 0.46, width: w * 0.1, height: w * 0.15)), with: .color(.paint(0xffffff, 0.9)))
    }

    /// A reed pen, from its handle at (x, y) down to its nib.
    func reedPen(from x: Double, _ y: Double, to nibX: Double, _ nibY: Double, _ width: Double = 5) {
        let dx = nibX - x, dy = nibY - y, long = hypot(dx, dy), nx = -dy / long * width / 2, ny = dx / long * width / 2
        let neckX = x + dx * 0.86, neckY = y + dy * 0.86
        shape([(x - nx, y - ny), (x + nx, y + ny), (neckX + nx, neckY + ny), (neckX - nx, neckY - ny)], .linearGradient(Gradient(colors: [.paint(0xe9c17e), .paint(0x9a6430)]), startPoint: p(x - nx, y - ny), endPoint: p(x + nx, y + ny)))
        shape([(neckX - nx, neckY - ny), (neckX + nx, neckY + ny), (nibX + nx * 0.25, nibY + ny * 0.25), (nibX - nx * 0.25, nibY - ny * 0.25)], .color(.paint(0x3a2616)))
        for t in [0.3, 0.58] { line(x + dx * t - nx, y + dy * t - ny, x + dx * t + nx, y + dy * t + ny, 0x7a4a22, 0.8, 0.8) }
    }
}

extension ArticleScenes {
    /// How far down a wide cut is taken, 0 the top and 1 the foot, for the paintings whose subject stands higher
    /// than the ground most are cut to.
    static let cut: [String: CGFloat] = ["openMushaf": 0.2, "morningWindow": 0.35, "moonRow": 0.25, "mapTable": 0.35, "masjidGate": 0.4, "hira": 0.45, "moonSplit": 0.35, "skyline": 0.55, "temple": 0.5]

    static let pages: [String: Paint] = [
        // The day in one sky: the sun from its rising to its setting, over a town with its masjid.
        "sunRoad": { s in
            s.sky([0x2f6fb4, 0x86bfdc, 0xd9e6e0], to: 138)
            for (x, deep) in [(0.0, UInt32(0x25275a)), (320, 0x2b2350)] {
                s.c.fill(Path(ellipseIn: CGRect(x: x - 124, y: -20, width: 248, height: 250)), with: .radialGradient(Gradient(stops: [.init(color: .paint(deep, 0.95), location: 0.1), .init(color: .paint(deep, 0.55), location: 0.5), .init(color: .paint(deep, 0), location: 1)]), center: s.p(x, 100), startRadius: 0, endRadius: 124))
                s.glow(x == 0 ? 20 : 300, 134, 86, 0xff8a55, 0.95)
            }
            var road = Path(); road.move(to: s.p(18, 132)); road.addQuadCurve(to: s.p(302, 132), control: s.p(160, 6))
            s.c.stroke(road, with: .color(.paint(0xffffff, 0.75)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [2, 5]))
            for (t, r, hex, light) in [(0.06, 7.0, UInt32(0xffc48a), UInt32(0xff8a5a)), (0.27, 7.5, 0xffe7a6, 0xffc46b), (0.5, 9.5, 0xfff6d8, 0xffe08a), (0.73, 7.5, 0xffe0a0, 0xffb45a), (0.94, 7, 0xffb07a, 0xff7a4a)] {
                let u = 1 - t; s.bead(u * u * 18 + 2 * u * t * 160 + t * t * 302, u * u * 132 + 2 * u * t * 6 + t * t * 132, r, hex, glow: light)
            }
            s.ridge(seed: 23, base: 134, height: 20, rough: 0.45, [0x56628a, 0x6f6f8c], light: 0xffe0b0)
            s.rect(0, 130, 320, 50, s.down([0x4a4a70, 0x2a2a4a], 130, 180))
            var dice = SceneDice(6); var x = -4.0
            while x < 322 { let w = dice.next(13...24), h = dice.next(8...22); if abs(x + w / 2 - 236) > 42 { s.rect(x, 140 - h, w, h + 4, .color(.paint(dice.next() > 0.5 ? 0x3f4068 : 0x4a4874))) }; x += w }
            for m in [198.0, 274] { s.minaret(m, 142, 56, [0x3a3a60, 0x6a688e], w: 7) }
            s.rect(208, 116, 56, 26, s.across([0x45456e, 0x5c5a84], 208, 264)); var dome = Path(); dome.addArc(center: s.p(236, 117), radius: 20, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false); dome.closeSubpath(); s.c.fill(dome, with: s.across([0x4a4a76, 0x8583a8], 216, 256)); s.line(236, 97, 236, 91, 0x8583a8, 1.2)
            for index in 0 ..< 3 { s.c.fill(s.arch(215 + Double(index) * 15, 142, 10, 17), with: .color(.paint(0xffd08a, 0.9))) }
        },
        // A stick in the sand and the rings its shadow crosses: how Dhuhr and Asr were told before clocks.
        "sundial": { s in
            s.sky([0x3f79ae, 0xa9d0dc, 0xf7e2b2], to: 96); s.sun(262, 34, 10); s.cloud(20, 30, 90, 0xffffff, 0.7, seed: 5, tall: 0.12)
            s.ridge(seed: 34, base: 92, height: 26, rough: 0.5, [0x9f94a0, 0xcbb296], light: 0xffecc4)
            s.rect(0, 88, 320, 92, s.down([0xe9c48c, 0xc9945a, 0xa6713e], 88, 180))
            for (r, a) in [(44.0, 0.5), (78, 0.42), (112, 0.34)] { s.c.stroke(Path(ellipseIn: CGRect(x: 176 - r, y: 122 - r * 0.36, width: r * 2, height: r * 0.72)), with: .color(.paint(0x7a4a22, a)), lineWidth: 1.3); s.c.stroke(Path(ellipseIn: CGRect(x: 176 - r, y: 123 - r * 0.36, width: r * 2, height: r * 0.72)), with: .color(.paint(0xffeecb, a * 0.8)), lineWidth: 0.7) }
            for index in 0 ..< 12 { let a = Double(index) / 12 * 2 * .pi, x = 176 + cos(a) * 112, y = 122 + sin(a) * 40.3; s.c.fill(Path(ellipseIn: CGRect(x: x - 3.6, y: y - 2.4, width: 7.2, height: 4.8)), with: .color(.paint(0x8a6a4a))); s.c.fill(Path(ellipseIn: CGRect(x: x - 2.8, y: y - 2.6, width: 5, height: 2.6)), with: .color(.paint(0xf0dcb8, 0.8))) }
            s.shape([(174, 122), (178.4, 122.6), (94, 142), (90, 139.4)], .color(.paint(0x5a3418, 0.62)))
            s.rect(173.6, 60, 5, 63, s.across([0xf2cf94, 0x7a4a22], 173.6, 178.6), corner: 1.6); s.c.fill(Path(ellipseIn: CGRect(x: 168, y: 119.6, width: 16, height: 6)), with: .color(.paint(0xa87444)))
            s.stones(46, seed: 9, from: 130, 0x7a5232, light: 0xffe6bd)
            s.palm(30, 126, 62, lean: 7, dates: true, seed: 6)
        },
        // The month as one row of moons over the dunes, thin to full to thin.
        "moonRow": { s in
            s.sky([0x090f2e, 0x1b2557, 0x45406f, 0x8c5f7c], to: 150); s.stars(150, seed: 44, to: 120, bright: 0.8)
            for index in 0 ..< 9 {
                let t = Double(index) / 8, x = 26 + t * 268, y = 104 - sin(t * .pi) * 62
                s.phase(x, y, 8 + 6.5 * sin(t * .pi), age: 0.07 + t * 0.86)
            }
            s.dune(80, 128, 300, 182, lit: [0x5f4a70, 0x3c2e50], shade: [0x33284a, 0x221a36]); s.dune(262, 134, 280, 186, lit: [0x54416a, 0x33274a], shade: [0x2a2040, 0x1a142c]); s.rect(0, 172, 320, 8, .color(.paint(0x1c1530)))
        },
        // The two solstices in one sky: the high road of the longest day, the low road of the shortest.
        "solstice": { s in
            s.sky([0x24508f, 0x7fb4d2, 0xf3dcae], to: 140); s.glow(160, 140, 190, 0xffd48a, 0.35)
            for (reach, top, hex, dots) in [(150.0, -8.0, UInt32(0xfff0c0), false), (122, 48, 0xffffff, true), (88, 92, 0xffd0a0, false)] {
                var road = Path(); road.move(to: s.p(160 - reach, 132)); road.addQuadCurve(to: s.p(160 + reach, 132), control: s.p(160, top))
                s.c.stroke(road, with: .color(.paint(hex, dots ? 0.55 : 0.95)), style: StrokeStyle(lineWidth: dots ? 1 : 1.8, lineCap: .round, dash: dots ? [2, 5] : []))
            }
            s.bead(160, 62, 10, 0xfff8df, glow: 0xffe08a); s.bead(160, 112, 8, 0xffdca4, glow: 0xff9e5a)
            s.ridge(seed: 41, base: 142, height: 26, rough: 0.6, [0x6f8495, 0x93968e], light: 0xffecc0)
            s.rect(0, 134, 320, 46, s.down([0x8fa863, 0x5f7f45, 0x3f5f36], 134, 180))
            s.tree(44, 146, 40, leaf: 0x4a6f3a, light: 0x93b060, seed: 3); for (a, b) in [(286.0, 146.0), (272, 148), (299, 148)] { s.rect(a - 1, b - 20, 2, 20, .color(.paint(0x5a4636))); for k in 0 ..< 3 { s.line(a, b - 10 - Double(k) * 4, a - 7 + Double(k) * 2, b - 18 - Double(k) * 4, 0x5a4636, 0.9); s.line(a, b - 10 - Double(k) * 4, a + 7 - Double(k) * 2, b - 18 - Double(k) * 4, 0x5a4636, 0.9) } }
        },
        // One orchard through the four seasons: blossom, leaf, gold and snow.
        "seasons": { s in
            let skies: [[UInt32]] = [[0x9fc6e2, 0xf6d9dc], [0x4f9bd2, 0xc9e6ea], [0xd98a52, 0xf6d59a], [0x8fa2bb, 0xe2e9f0]]
            let grounds: [[UInt32]] = [[0x9cc27a, 0x6f9a55], [0x6fa84e, 0x457a38], [0xc99046, 0x8f5a2a], [0xf4f8fb, 0xc3d0dc]]
            let leaves: [(UInt32, UInt32)] = [(0xe79ab0, 0xffd9e2), (0x3f7a3a, 0x86b85a), (0xc45a24, 0xf2b04a), (0, 0)]
            for index in 0 ..< 4 {
                let x = Double(index) * 80; var part = s; part.c.clip(to: Path(CGRect(x: x, y: 0, width: 80.4, height: 180)))
                part.rect(x, 0, 81, 140, part.down(skies[index], 0, 140)); part.land(part.ridgeLine(seed: 15, base: 134, height: 24, rough: 0.35), index == 3 ? [0xdbe4ec, 0xb4c2d0] : [grounds[index][0], grounds[index][1]])
                part.rect(x, 130, 81, 50, part.down(grounds[index], 130, 180))
                if index < 3 { part.tree(x + 40, 142, 84, leaf: leaves[index].0, light: leaves[index].1, trunk: 0x5a4030, seed: 7) } else {
                    var stem = Path(); stem.move(to: part.p(x + 35, 142)); stem.addQuadCurve(to: part.p(x + 38, 92), control: part.p(x + 42, 116)); stem.addLine(to: part.p(x + 43, 92)); stem.addQuadCurve(to: part.p(x + 46, 142), control: part.p(x + 47, 116)); stem.closeSubpath(); part.c.fill(stem, with: .color(.paint(0x54443c)))
                    for (dx, dy, bx, by) in [(-26.0, 60.0, -6.0, 100.0), (-12, 48, -2, 92), (8, 46, 2, 92), (24, 58, 6, 100), (-32, 78, -4, 108), (31, 76, 6, 108)] { part.line(x + 40 + bx, by, x + 40 + dx, dy, 0x54443c, 2); part.line(x + 40 + dx * 0.6 + bx * 0.4, dy + (by - dy) * 0.4, x + 40 + dx * 0.6 + (dx > 0 ? 10 : -10), dy + 4, 0x54443c, 1); part.line(x + 40 + bx, by - 1.4, x + 40 + dx, dy - 1.4, 0xffffff, 1.1, 0.95) }
                    var dice = SceneDice(8); for _ in 0 ..< 60 { let r = dice.next(0.6...1.5); part.c.fill(Path(ellipseIn: CGRect(x: x + dice.next(0...80), y: dice.next(0...170), width: r * 2, height: r * 2)), with: .color(.paint(0xffffff, 0.85))) }
                }
                var dice = SceneDice(20 + index); if index < 3 { for _ in 0 ..< 26 { let r = dice.next(0.8...1.7); part.c.fill(Path(ellipseIn: CGRect(x: x + dice.next(4...76), y: dice.next(136...174), width: r * 2, height: r * 1.4)), with: .color(.paint(index == 1 ? 0xfff3b0 : leaves[index].1, 0.85))) } }
            }
            s.sun(120, 30, 9); for x in [80.0, 160, 240] { s.line(x, 0, x, 180, 0xffffff, 1.4, 0.85) }
        },
        // A string of beads on a table, beside a lamp.
        "beads": { s in
            s.rect(0, 0, 320, 180, s.down([0x1f2b3f, 0x33303f], 0, 100)); s.window(20, 86, 54, 70, frame: 0x6a5140) { o in o.sky([0x101a42, 0x3f3a70, 0xb56f7c], to: 86); o.stars(30, seed: 4, to: 60); o.moon(56, 36, 5, lit: 0.16); o.houses(86, seed: 3, [0x2a2548], lit: 0.5, tall: 5...13) }
            s.rect(0, 96, 320, 84, s.down([0x9a6238, 0x5a3319], 96, 180)); for index in 0 ..< 9 { s.line(0, 101 + Double(index) * 9.6, 320, 100 + Double(index) * 9.8, 0x3a1f0e, 0.7, 0.28) }; s.line(0, 96, 320, 96, 0xd49a62, 1.4)
            s.glow(268, 70, 130, 0xffb45a, 0.6); s.oilLamp(258, 104, 34)
            let count = 33; for index in 0 ..< count { let a = Double(index) / Double(count) * 2 * .pi - 1.2, x = 160 + cos(a) * 74 * (1 + 0.1 * sin(a * 2)), y = 119 + sin(a) * 25; s.woodBead(x, y, 5.1 + sin(a) * 0.7, index % 11 == 0 ? [0xfff0c0, 0xd9a02e, 0x7a5218] : [0x7fd6c2, 0x2f8f7c, 0x14463c]) }
            s.line(188, 141, 214, 156, 0xd9a02e, 1.4); s.woodBead(200, 148, 6, [0xfff0c0, 0xd9a02e, 0x7a5218]); for k in 0 ..< 9 { s.line(213, 155, 220 + Double(k) * 2.6, 170 - Double(k) * 1.1, 0x2f8f7c, 1.1) }
        },
        // A desk at night: a lamp, an open book, a pen and its ink.
        "studyDesk": { s in
            s.rect(0, 0, 320, 180, s.down([0x1d2740, 0x2f3350], 0, 112)); s.window(196, 92, 74, 78, frame: 0x54483f) { o in o.sky([0x0c1434, 0x24305e, 0x4a4a78], to: 92); o.stars(46, seed: 14, to: 80); o.star(222, 40, 1.8); o.moon(250, 38, 6, lit: 0.2) }
            s.rect(0, 112, 320, 68, s.down([0x8a5a36, 0x4d2d18], 112, 180)); s.line(0, 112, 320, 112, 0xc98f5a, 1.4)
            s.glow(58, 66, 130, 0xffc06a, 0.7); s.rect(54.6, 60, 3.4, 58, s.across([0xf0c879, 0x8a5a22], 54, 58)); s.shape([(38, 122), (75, 122), (68, 115), (45, 115)], s.across([0xf0c879, 0x8a5a22], 38, 75)); s.shape([(30, 66), (82, 66), (70, 34), (42, 34)], s.down([0xfff1c8, 0xf2a94a], 34, 66)); s.c.fill(Path(ellipseIn: CGRect(x: 30, y: 62, width: 52, height: 8)), with: .color(.paint(0xfff8e0)))
            for (index, tone) in [UInt32(0x7a2f2a), 0x2f5a4c, 0x33425f].enumerated() { let y = 114 - Double(index) * 9; s.rect(262 + Double(index % 2) * 4, y - 8, 50 - Double(index) * 5, 8.4, .color(.paint(tone)), corner: 1.4); s.rect(266 + Double(index % 2) * 4, y - 6, 42 - Double(index) * 5, 1.2, .color(.paint(0xe6c678, 0.9))) }
            s.openBook(160, 146, 118); s.c.fill(Path(ellipseIn: CGRect(x: 243, y: 130, width: 20, height: 7)), with: .color(.paint(0x1a2030))); s.shape([(243, 133), (263, 133), (260, 146), (246, 146)], s.across([0x54648a, 0x232c46], 243, 263)); s.reedPen(from: 280, 98, to: 253, 134, 4)
        },
        // The way up: a path that turns back on itself to a summit, a lamp at every turn.
        "summit": { s in
            s.sky([0x1f3566, 0x6f7fae, 0xf0a988, 0xffdca4], to: 150); s.stars(40, seed: 18, to: 46); s.sun(236, 62, 9, 0xfff0cc, glow: 0xffb06a)
            s.ridge(seed: 27, base: 118, height: 44, rough: 0.65, [0x7f86a6, 0xa6a0ae], light: 0xffe3bd)
            let peak = [(24.0, 180.0), (66, 134), (96, 116), (124, 74), (148, 44), (160, 34), (172, 46), (198, 82), (226, 112), (262, 140), (304, 180)]
            s.shape(peak, s.down([0x8a7f92, 0x5f5a78, 0x3f4058], 34, 180)); s.shape([(160, 34), (172, 46), (198, 82), (226, 112), (262, 140), (304, 180), (196, 180), (176, 120), (166, 74)], .color(.paint(0xffd9ae, 0.24))); s.shape([(160, 34), (148, 44), (140, 57), (150, 55), (156, 62), (164, 54), (178, 57), (172, 46)], .color(.paint(0xffffff, 0.92)))
            let turns = [(118.0, 178.0), (218, 160), (112, 142), (196, 124), (128, 108), (182, 92), (140, 77), (166, 64), (158, 48)]
            var way = Path(); way.move(to: s.p(turns[0].0, turns[0].1)); for index in 1 ..< turns.count { let a = turns[index - 1], b = turns[index]; way.addCurve(to: s.p(b.0, b.1), control1: s.p(a.0 + (b.0 - a.0) * 0.5, a.1 + 1), control2: s.p(a.0 + (b.0 - a.0) * 0.6, b.1 + 2)) }
            s.c.stroke(way, with: .color(.paint(0x3a3040, 0.5)), style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round)); s.c.stroke(way, with: .color(.paint(0xffe9c4)), style: StrokeStyle(lineWidth: 3.2, lineCap: .round, lineJoin: .round))
            for (index, turn) in turns.enumerated() where index > 0 { let r = 3.4 - Double(index) * 0.18; s.glow(turn.0, turn.1 - 4, 13, 0xffc46b, 0.8); s.c.fill(Path(ellipseIn: CGRect(x: turn.0 - r / 2, y: turn.1 - 5.4, width: r, height: r)), with: .color(.paint(0xfff6da))) }
            for (x, h, seed) in [(20.0, 34.0, 2), (44, 26, 5), (282, 30, 6), (306, 38, 8)] { s.tree(x, 178, h, leaf: 0x2f4a42, light: 0x55765a, seed: seed) }
        },
        // A map unrolled on a table, a compass and a lamp on it.
        "mapTable": { s in
            s.rect(0, 0, 320, 180, s.down([0x3a2417, 0x5f3a22, 0x3a2215], 0, 180)); for index in 0 ..< 12 { s.line(0, 8 + Double(index) * 15, 320, 10 + Double(index) * 15, 0x24140b, 0.8, 0.35) }; s.glow(70, 40, 170, 0xffc67a, 0.55)
            s.shape([(38, 30), (286, 22), (300, 160), (24, 166)], .color(.paint(0x000000, 0.3))); s.shape([(36, 26), (284, 18), (296, 156), (24, 162)], s.down([0xf6e3b8, 0xdfbf86], 18, 162))
            var sea = Path(); sea.move(to: s.p(36, 40)); sea.addCurve(to: s.p(128, 78), control1: s.p(66, 38), control2: s.p(92, 52)); sea.addCurve(to: s.p(150, 156), control1: s.p(150, 96), control2: s.p(126, 128)); sea.addLine(to: s.p(26, 160)); sea.closeSubpath(); s.c.fill(sea, with: s.down([0x9fc4bd, 0x6f9f9f], 40, 160)); s.c.stroke(sea, with: .color(.paint(0x4a6a6a, 0.7)), lineWidth: 1)
            for (x, y) in [(56.0, 96.0), (84, 120), (62, 138), (100, 144)] { var wave = Path(); wave.move(to: s.p(x - 8, y)); wave.addQuadCurve(to: s.p(x, y), control: s.p(x - 4, y - 4)); wave.addQuadCurve(to: s.p(x + 8, y), control: s.p(x + 4, y - 4)); s.c.stroke(wave, with: .color(.paint(0xf6fbf6, 0.8)), lineWidth: 1) }
            for (x, y) in [(176.0, 60.0), (190, 56), (204, 62), (246, 118), (260, 114)] { s.shape([(x - 9, y + 8), (x, y - 7), (x + 9, y + 8)], .color(.paint(0xb58a52))); s.shape([(x, y - 7), (x + 9, y + 8), (x + 2, y + 8)], .color(.paint(0x7a5630))) }
            var route = Path(); route.move(to: s.p(140, 60)); route.addCurve(to: s.p(236, 88), control1: s.p(160, 96), control2: s.p(204, 74)); route.addCurve(to: s.p(196, 138), control1: s.p(262, 100), control2: s.p(214, 124)); s.c.stroke(route, with: .color(.paint(0xa83a2a)), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 4])); for (x, y) in [(140.0, 60.0), (236, 88), (196, 138)] { s.c.fill(Path(ellipseIn: CGRect(x: x - 3.6, y: y - 3.6, width: 7.2, height: 7.2)), with: .color(.paint(0xa83a2a))); s.c.fill(Path(ellipseIn: CGRect(x: x - 1.4, y: y - 1.4, width: 2.8, height: 2.8)), with: .color(.paint(0xfff3d6))) }
            s.c.fill(Path(ellipseIn: CGRect(x: 252, y: 34, width: 54, height: 54)), with: .color(.paint(0x000000, 0.3))); s.c.fill(Path(ellipseIn: CGRect(x: 248, y: 30, width: 54, height: 54)), with: s.across([0xffe8a8, 0xb07a2a, 0x6f4818], 248, 302)); s.c.fill(Path(ellipseIn: CGRect(x: 253, y: 35, width: 44, height: 44)), with: s.down([0xfdf8ea, 0xdcd0b4], 35, 79)); for index in 0 ..< 12 { let a = Double(index) / 12 * 2 * .pi, near = index.isMultiple(of: 3) ? 16.5 : 18.5; s.line(275 + cos(a) * near, 57 + sin(a) * near, 275 + cos(a) * 20.5, 57 + sin(a) * 20.5, 0x5a4020, 1) }
            s.shape([(284, 42), (278.4, 59.4), (271.6, 54.6)], .color(.paint(0xb23a2a))); s.shape([(266, 72), (278.4, 59.4), (271.6, 54.6)], .color(.paint(0x34405a))); s.c.fill(Path(ellipseIn: CGRect(x: 273, y: 55, width: 4, height: 4)), with: .color(.paint(0xe9c56b)))
        },
        // A family's house, its courtyard, its palms and its field: what is left to be divided.
        "homestead": { s in
            s.sky([0x5a8fb8, 0xc2dcda, 0xf8e2b4], to: 120); s.sun(56, 42, 9); s.cloud(190, 30, 100, 0xffffff, 0.75, seed: 8, tall: 0.13)
            s.ridge(seed: 29, base: 112, height: 30, rough: 0.5, [0x9aa0a4, 0xbdb196], light: 0xfff0c8, from: false)
            s.rect(0, 108, 320, 72, s.down([0xb9b26a, 0x8a8a46, 0x66702f], 108, 180)); for index in 0 ..< 6 { let y = 126 + Double(index * index) * 1.7 + Double(index) * 3; s.line(196 - Double(index) * 6, y, 320, y - 3, 0x5a5a24, 1 + Double(index) * 0.25, 0.7); s.reeds(204 - Double(index) * 5, 322, y, 6 + Double(index) * 1.6, 0xd6b84e, seed: 30 + index, every: 4) }
            s.rect(62, 82, 118, 48, s.across([0xe6c092, 0xc4905c], 62, 180)); s.rect(60, 79, 122, 5, .color(.paint(0xf3dab0))); s.rect(96, 56, 52, 28, s.across([0xf0cda0, 0xcf9d68], 96, 148)); s.rect(94, 53, 56, 5, .color(.paint(0xf8e4c0)))
            for x in [70.0, 88, 150, 166] { s.c.fill(s.arch(x, 108, 9, 15), with: .color(.paint(0x5a3a26))) }; for x in [104.0, 118, 132] { s.c.fill(s.arch(x, 76, 8, 13), with: .color(.paint(0x5a3a26))) }; s.c.fill(s.arch(110, 130, 24, 36), with: s.down([0x8a5a34, 0x4a2a16], 94, 130)); s.c.stroke(s.arch(110, 130, 24, 36), with: .color(.paint(0xf8e4c0)), lineWidth: 1.6); s.line(122, 98, 122, 130, 0x2a1810, 0.8)
            s.palm(40, 134, 70, lean: -8, dates: true, seed: 3); s.palm(190, 128, 56, lean: 7, dates: true, seed: 8); for (x, h, seed) in [(22.0, 26.0, 4), (212, 22, 9)] { s.tree(x, 138, h, leaf: 0x566a34, light: 0x9aaa5a, seed: seed) }
            s.pot(150, 146, 11, 0xb5623a, seed: 5, flowers: [0xffd0d8]); s.pot(94, 146, 11, 0xb5623a, seed: 7, flowers: [0xffe9a0])
        },
        // Lamps along a wall, each lit from the one before: how a report is handed on.
        "lampRow": { s in
            s.rect(0, 0, 320, 180, s.down([0x2a1c1e, 0x4a3028, 0x2f1d18], 0, 180)); s.masonry(0, 0, 320, 122, course: 12, [0x4e362c, 0x573d31, 0x45302a, 0x5e4436], joint: 0x1c100c, seed: 11)
            for index in 0 ..< 5 { let x = 18 + Double(index) * 60; s.c.fill(s.arch(x, 122, 44, 74), with: s.down([0x1d1210, 0x6a3f22], 48, 122)); s.glow(x + 30, 88, 46, 0xffb14e, 0.5 + Double(index) * 0.09); s.c.stroke(s.arch(x, 122, 44, 74), with: .color(.paint(0xb07e52)), lineWidth: 1.8); s.oilLamp(x + 17, 118, 25) }
            s.rect(0, 122, 320, 6, s.down([0xd09a66, 0x8a5a38], 122, 128)); s.rect(0, 128, 320, 52, s.down([0x6a4230, 0x331e15], 128, 180))
            for index in 0 ..< 4 { let x = 62 + Double(index) * 60; var link = Path(); link.move(to: s.p(x - 6, 134)); link.addQuadCurve(to: s.p(x + 30, 134), control: s.p(x + 12, 146)); s.c.stroke(link, with: .color(.paint(0xffd08a, 0.75)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, dash: [2, 4])) }
        },
        // A page being written with a reed pen: broad strokes, the ink still wet.
        "reedPen": { s in
            s.rect(0, 0, 320, 180, s.down([0x2f4b46, 0x1d322f], 0, 180)); s.glow(230, 30, 150, 0xffe0a0, 0.4)
            s.shape([(46, 26), (262, 16), (276, 158), (36, 166)], .color(.paint(0x000000, 0.28))); s.shape([(42, 22), (258, 12), (270, 154), (34, 162)], s.down([0xfff6de, 0xe8cf9c], 12, 162)); s.c.stroke(s.outline([(52, 31), (249, 22), (260, 145), (45, 152)]), with: .color(.paint(0xb58a3a, 0.75)), lineWidth: 1.2)
            // One letter, nūn, as the surah of the Pen opens on it (68:1): a bowl and its dot.
            let ink = GraphicsContext.Shading.color(.paint(0x21160e))
            var bowl = Path(); bowl.move(to: s.p(210, 56)); bowl.addCurve(to: s.p(152, 116), control1: s.p(220, 92), control2: s.p(194, 116)); bowl.addCurve(to: s.p(96, 66), control1: s.p(112, 116), control2: s.p(92, 94))
            bowl.addCurve(to: s.p(153, 104), control1: s.p(100, 88), control2: s.p(120, 104)); bowl.addCurve(to: s.p(202, 62), control1: s.p(184, 104), control2: s.p(206, 88)); bowl.closeSubpath(); s.c.fill(bowl, with: ink)
            s.shape([(142, 56), (152, 45), (162, 56), (152, 67)], ink)
            for row in 0 ..< 2 { s.c.stroke(s.outline([(70, 128 + Double(row) * 10), (236, 122 + Double(row) * 10)], closed: false), with: .color(.paint(0x5a4026, 0.55)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, dash: [9, 3, 14, 4])) }
            s.reedPen(from: 300, -14, to: 210, 60, 8); s.c.fill(Path(ellipseIn: CGRect(x: 274, y: 104, width: 38, height: 13)), with: .color(.paint(0x14100e))); s.shape([(273, 110), (313, 110), (307, 136), (279, 136)], s.across([0x7a94a8, 0x33465a], 273, 313)); s.c.stroke(Path(ellipseIn: CGRect(x: 274, y: 104, width: 38, height: 13)), with: .color(.paint(0xb7c8d4)), lineWidth: 1.6)
        },
        // A shelf of filled notebooks and one open on the sill, an evening outside.
        "journalSill": { s in
            s.room([0xf0dcc0, 0xd9bb95], floor: 126, [0xa87448, 0x6f4526]); s.window(92, 118, 136, 104, frame: 0x7a5236) { o in o.sky([0x3a4a86, 0xc07a8c, 0xffc490], to: 118); o.stars(20, seed: 2, to: 50); o.sun(122, 92, 7, 0xfff0cc, glow: 0xffa86a); o.ridge(seed: 13, base: 112, height: 18, rough: 0.35, [0x6a5a86, 0x8a6a7a]); o.houses(118, seed: 9, [0x4a4068, 0x55486f], lit: 0.5, tall: 5...13) }
            s.rect(78, 116, 164, 8, s.down([0xe0a870, 0x9a6438], 116, 124), corner: 1.5); s.openBook(156, 118, 70, cover: 0x2f5a4c); s.reedPen(from: 214, 92, to: 182, 108, 3); s.pot(232, 118, 15, 0x3f7f86, seed: 11, flowers: [0xffe3ea, 0xffb0c0])
            for side in [0, 1] { let x0 = side == 0 ? 8.0 : 252.0; for shelf in 0 ..< 2 { let foot = 62 + Double(shelf) * 44; s.rect(x0, foot, 62, 4, .color(.paint(0x9a6438))); var dice = SceneDice(40 + side * 3 + shelf), x = x0 + 3; let tones: [UInt32] = [0xb5523a, 0x3f6f8a, 0x4a7f5a, 0xd9a03e, 0x6a4a7a]; while x < x0 + 54 { let w = dice.next(5...8), h = dice.next(22...32); s.rect(x, foot - h, w, h, .color(.paint(tones[Int(dice.next() * 5) % 5])), corner: 0.8); s.rect(x, foot - h * 0.8, w, 1.4, .color(.paint(0xfff0cc, 0.8))); x += w + 0.8 } } }
        },
    ]
}
#endif
