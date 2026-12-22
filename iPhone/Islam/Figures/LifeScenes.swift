import SwiftUI

#if os(iOS)
// The scenes of a day: the hours, the house, the masjid, the table, the road and the sickbed, for the duas
// and the dhikr that are said there. The same brush and the same rule as every other scene: a place and its
// things, and no one in it.

private extension ScenePainter {
    /// A room: its wall down to `floor`, and the floor.
    func room(_ wall: [UInt32], floor y: Double, _ boards: [UInt32], skirting: UInt32? = nil) {
        rect(0, 0, 320, y, down(wall, 0, y)); rect(0, y, 320, 180 - y, down(boards, y, 180))
        if let skirting { rect(0, y - 4, 320, 4, .color(.paint(skirting))) }
    }

    /// A pointed window with what is outside painted by `view`, its frame and its bars.
    func window(_ x: Double, _ y: Double, _ w: Double, _ h: Double, frame: UInt32, bars: Bool = true, view: (ScenePainter) -> Void) {
        let hole = arch(x, y, w, h)
        var out = self
        out.c.clip(to: hole); view(out)
        if bars { line(x + w / 2, y, x + w / 2, y - h, frame, 1.4); line(x, y - h * 0.42, x + w, y - h * 0.42, frame, 1.4) }
        c.stroke(hole, with: .color(.paint(frame)), lineWidth: 4)
        rect(x - 5, y - 1, w + 10, 4.5, .color(.paint(frame)), corner: 1)
    }

    /// A lamp of coloured glass on its chain, lit.
    func lantern(_ x: Double, _ y: Double, _ h: Double, _ glass: UInt32, metal: UInt32 = 0xc79a4b, from top: Double = 0) {
        line(x, top, x, y, 0x7a6238, 0.6)
        glow(x, y + h * 0.55, h * 1.6, glass, 0.5)
        shape([(x - h * 0.18, y + h * 0.18), (x, y), (x + h * 0.18, y + h * 0.18)], .color(.paint(metal)))
        shape([(x - h * 0.2, y + h * 0.2), (x + h * 0.2, y + h * 0.2), (x + h * 0.32, y + h * 0.5), (x + h * 0.2, y + h * 0.82), (x - h * 0.2, y + h * 0.82), (x - h * 0.32, y + h * 0.5)],
              .radialGradient(Gradient(colors: [.paint(0xfff6d8), .paint(glass)]), center: p(x, y + h * 0.5), startRadius: 0, endRadius: h * 0.42))
        for part in [-0.2, 0.0, 0.2] { line(x + part * h, y + h * 0.2, x + part * h * (part == 0 ? 1 : 1), y + h * 0.82, metal, 0.7) }
        rect(x - h * 0.24, y + h * 0.8, h * 0.48, h * 0.07, .color(.paint(metal)), corner: 0.6)
        shape([(x - h * 0.1, y + h * 0.87), (x + h * 0.1, y + h * 0.87), (x, y + h)], .color(.paint(metal)))
    }

    /// A bed seen from its side, its head at the left.
    func bed(_ x: Double, _ y: Double, _ w: Double, cover: [UInt32], fold: UInt32, wood: UInt32, sheet: UInt32 = 0xf3efe6) {
        rect(x - 5, y - w * 0.36, 7, w * 0.36 + 8, .color(.paint(wood)), corner: 2); rect(x + w - 2, y - w * 0.16, 6, w * 0.16 + 8, .color(.paint(wood)), corner: 2)
        rect(x, y - w * 0.07, w, w * 0.07, .color(.paint(wood)))
        rect(x, y - w * 0.17, w, w * 0.11, .color(.paint(sheet)), corner: 3)
        var pillow = Path(); pillow.addRoundedRect(in: CGRect(x: x + 4, y: y - w * 0.26, width: w * 0.24, height: w * 0.11), cornerSize: CGSize(width: 7, height: 7))
        c.fill(pillow, with: down([0xffffff, 0xd9d6d2], y - w * 0.26, y - w * 0.15))
        var quilt = Path(); quilt.move(to: p(x + w * 0.27, y - w * 0.19)); quilt.addCurve(to: p(x + w, y - w * 0.18), control1: p(x + w * 0.5, y - w * 0.25), control2: p(x + w * 0.78, y - w * 0.2))
        quilt.addLine(to: p(x + w, y - w * 0.02)); quilt.addQuadCurve(to: p(x + w * 0.27, y - w * 0.03), control: p(x + w * 0.62, y + 3)); quilt.closeSubpath()
        c.fill(quilt, with: down(cover, y - w * 0.24, y))
        shape([(x + w * 0.27, y - w * 0.19), (x + w * 0.36, y - w * 0.212), (x + w * 0.36, y - w * 0.022), (x + w * 0.27, y - w * 0.03)], .color(.paint(fold)))
        for part in 1 ... 4 { let at = x + w * (0.4 + Double(part) * 0.12); line(at, y - w * 0.18, at - 2, y - w * 0.03, 0x000000, 0.5, 0.12) }
    }

    func table(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ hex: UInt32) {
        rect(x, y, w, 4, .color(.paint(hex)), corner: 1)
        rect(x + 3, y + 4, 3, h, .color(.paint(hex))); rect(x + w - 6, y + 4, 3, h, .color(.paint(hex)))
    }

    /// A tumbler of water.
    func glass(_ x: Double, _ y: Double, _ w: Double, _ h: Double) {
        shape([(x + w * 0.12, y), (x, y - h), (x + w, y - h), (x + w * 0.88, y)], .color(.paint(0xdff1f6, 0.35)))
        shape([(x + w * 0.12, y - 0.8), (x + w * 0.04, y - h * 0.72), (x + w * 0.96, y - h * 0.72), (x + w * 0.88, y - 0.8)], down([0xbfe6f2, 0x7fc0d8], y - h * 0.72, y))
        c.stroke(outline([(x, y - h), (x + w * 0.12, y), (x + w * 0.88, y), (x + w, y - h)], closed: false), with: .color(.paint(0xffffff, 0.75)), lineWidth: 0.8)
        line(x + w * 0.22, y - h * 0.62, x + w * 0.27, y - h * 0.18, 0xffffff, 1, 0.7)
    }

    /// Houses of a town in a row, flat-roofed, some windows lit.
    func houses(_ y: Double, seed: Int, _ walls: [UInt32], lit: Double, window light: UInt32 = 0xffd27a, dark: UInt32 = 0x3a3040, tall: ClosedRange<Double> = 14...34) {
        var dice = SceneDice(seed), x = -6.0, index = 0
        while x < 322 {
            let w = dice.next(16...30), h = dice.next(tall)
            rect(x, y - h, w, h + 2, .color(.paint(walls[index % walls.count]))); rect(x - 0.6, y - h - 1.6, w + 1.2, 2.4, .color(.paint(walls[(index + 1) % walls.count])))
            for row in 0 ..< Int(h / 10) { for column in 0 ..< Int(w / 8) where dice.next() > 0.25 {
                let on = dice.next() < lit
                c.fill(arch(x + 3 + Double(column) * 8, y - h + 10 + Double(row) * 10, 3.4, 5.4), with: .color(.paint(on ? light : dark, on ? 1 : 0.55)))
            } }
            x += w; index += 1
        }
    }

    func pot(_ x: Double, _ y: Double, _ w: Double, _ hex: UInt32, seed: Int, flowers: [UInt32] = []) {
        var dice = SceneDice(seed)
        for _ in 0 ..< 34 { let a = dice.next(0...(2 * .pi)), r = dice.next().squareRoot() * w * 0.75; let s = dice.next(2...4.2)
            c.fill(Path(ellipseIn: CGRect(x: x + cos(a) * r - s / 2, y: y - w * 1.45 + sin(a) * r * 0.85 - s / 2, width: s, height: s * 0.8)), with: .color(.paint(dice.next() > 0.5 ? 0x3f6b3c : 0x6f9a55))) }
        for index in 0 ..< (flowers.isEmpty ? 0 : 12) { let a = dice.next(0...(2 * .pi)), r = dice.next().squareRoot() * w * 0.7
            c.fill(Path(ellipseIn: CGRect(x: x + cos(a) * r - 1.4, y: y - w * 1.5 + sin(a) * r * 0.85 - 1.4, width: 2.8, height: 2.8)), with: .color(.paint(flowers[index % flowers.count]))) }
        shape([(x - w * 0.5, y - w * 0.85), (x + w * 0.5, y - w * 0.85), (x + w * 0.36, y), (x - w * 0.36, y)], across([hex, 0x6e3f28], x - w * 0.5, x + w * 0.5))
        rect(x - w * 0.56, y - w * 0.95, w * 1.12, w * 0.16, .color(.paint(hex)), corner: 1)
    }
}

extension ArticleScenes {
    static let life: [String: Paint] = [
        // The first light over a valley.
        "dawn": { s in
            s.sky([0x2c3c6e, 0x6f6a9c, 0xe89a86, 0xffd59a, 0xffeec4], to: 122); s.stars(26, seed: 4, to: 40, bright: 0.5)
            s.sun(196, 112, 13, 0xfffbe6, glow: 0xffc27a)
            for (y, w, a) in [(46.0, 120.0, 0.35), (62, 90, 0.4)] { s.cloud(y == 46 ? 40 : 214, y, w, 0xffc7a8, a, seed: Int(y), tall: 0.07) }
            s.ridge(seed: 12, base: 124, height: 26, rough: 0.35, [0x8d7fa6, 0xb99aa6]); s.mist(124, 26, 0xffe6c4, 0.6)
            s.ridge(seed: 31, base: 146, height: 24, rough: 0.12, [0x6f8a66, 0x567556]); s.mist(144, 16, 0xffe9c8, 0.35)
            for (x, h) in [(40.0, 26.0), (62, 19), (268, 24), (290, 30)] { s.tree(x, 152, h, leaf: 0x3e5c40, light: 0xa9b873, seed: Int(x)) }
            s.land(s.ridgeLine(seed: 5, base: 160, height: 8, rough: 0.05), [0x7fa05c, 0x456b3c])
            var path = Path(); path.move(to: s.p(150, 180)); path.addCurve(to: s.p(190, 146), control1: s.p(150, 162), control2: s.p(200, 160)); path.addLine(to: s.p(194, 146)); path.addCurve(to: s.p(186, 180), control1: s.p(212, 160), control2: s.p(172, 164)); path.closeSubpath()
            s.c.fill(path, with: s.down([0xffe7b8, 0xd9b27c], 146, 180))
        },
        // The first star over a town lighting its lamps.
        "eveningTown": { s in
            s.sky([0x1c2450, 0x4c3f7a, 0xb0607e, 0xf59a6a], to: 128); s.stars(70, seed: 9, to: 74, bright: 0.75); s.star(92, 34, 2.4); s.glow(230, 128, 90, 0xffb070, 0.5)
            s.ridge(seed: 23, base: 130, height: 24, rough: 0.5, [0x5a4a80, 0x7a5a86])
            s.houses(142, seed: 6, [0x6a5480, 0x5c4a76, 0x74587e], lit: 0.45, tall: 12...26)
            s.minaret(226, 146, 78, [0x4a3d6c, 0x7a5f88], w: 8); var dome = Path(); dome.addArc(center: s.p(196, 128), radius: 17, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false); s.c.fill(dome, with: s.across([0x4a3d6c, 0x86688c], 179, 213)); s.rect(178, 127, 36, 20, .color(.paint(0x4f4272)))
            s.houses(164, seed: 14, [0x40345e, 0x382e54, 0x4a3b66], lit: 0.6, tall: 16...34); s.rect(0, 163, 320, 17, s.down([0x2c2546, 0x1c1834], 163, 180))
        },
        // A bed, a lamp and the moon: what is said before sleep.
        "bedNight": { s in
            s.room([0x1d2546, 0x2c3560], floor: 142, [0x3b2a2a, 0x22181c], skirting: 0x3a4470)
            s.window(204, 100, 76, 82, frame: 0x8b7350) { o in o.sky([0x060c24, 0x1c2a5c, 0x4a4a80], to: 104); o.stars(90, seed: 3, to: 90); o.moon(248, 44, 10, lit: 0.35); o.ridge(seed: 8, base: 102, height: 12, rough: 0.4, [0x151c3c, 0x101530]) }
            s.shape([(212, 142), (278, 142), (222, 180), (120, 180)], .linearGradient(Gradient(colors: [.paint(0xbcd0ff, 0.16), .paint(0xbcd0ff, 0)]), startPoint: s.p(245, 142), endPoint: s.p(160, 180)))
            s.glow(38, 92, 66, 0xffb75e, 0.55)
            s.bed(66, 152, 150, cover: [0x3f5f92, 0x243a62], fold: 0xdfe6f2, wood: 0x6b4a30)
            s.table(20, 124, 36, 26, 0x7a5636); s.shape([(29, 100), (47, 100), (52, 114), (24, 114)], s.down([0xffe9ae, 0xffc060], 100, 114)); s.rect(37, 114, 2.4, 9, .color(.paint(0xc79a4b))); s.rect(32, 122, 12, 2, .color(.paint(0xc79a4b)), corner: 1)
            s.shape([(112, 164), (222, 164), (238, 176), (96, 176)], .color(.paint(0x7a2f38))); s.c.stroke(s.outline([(116, 166), (218, 166), (230, 174), (104, 174)]), with: .color(.paint(0xd9b26a, 0.8)), lineWidth: 1)
        },
        // The curtains open on the sun: what is said on waking.
        "morningWindow": { s in
            s.room([0xf3dfc0, 0xe2c194], floor: 140, [0xb98554, 0x8a5c38], skirting: 0xfaf0dc)
            s.window(104, 112, 112, 100, frame: 0xfdf6e6) { o in o.sky([0x8fb9dc, 0xffe0ae, 0xffc98a], to: 112); o.sun(160, 84, 12); o.ridge(seed: 14, base: 100, height: 16, rough: 0.3, [0x9a8fae, 0xc4a8a4]); o.land(o.ridgeLine(seed: 3, base: 108, height: 7, rough: 0.05), [0x93ab6a, 0x6f8c50]) }
            for side in [-1.0, 1.0] {
                let edge = 160 + side * 76, inner = 160 + side * 46
                var cloth = Path(); cloth.move(to: s.p(edge, 8)); cloth.addLine(to: s.p(inner, 8)); cloth.addCurve(to: s.p(edge - side * 12, 124), control1: s.p(inner, 60), control2: s.p(edge - side * 22, 70)); cloth.addLine(to: s.p(edge + side * 4, 124)); cloth.closeSubpath()
                s.c.fill(cloth, with: s.across(side < 0 ? [0xd9705a, 0xf0a283] : [0xf0a283, 0xd9705a], min(edge, inner), max(edge, inner)))
                for part in 1 ... 3 { s.line(edge - side * Double(part) * 6, 10, edge - side * (Double(part) * 3), 122, 0x9c4436, 0.6, 0.35) }
            }
            s.rect(74, 5, 172, 3.5, .color(.paint(0x8a5c38)), corner: 1.5)
            s.shape([(112, 140), (208, 140), (262, 180), (58, 180)], .linearGradient(Gradient(colors: [.paint(0xfff3c8, 0.6), .paint(0xfff3c8, 0.05)]), startPoint: s.p(160, 140), endPoint: s.p(160, 180)))
            s.bed(222, 160, 104, cover: [0xf3f0e8, 0xcfd6dc], fold: 0x8fb4c8, wood: 0x7a4e30); s.pot(44, 158, 20, 0xc4693e, seed: 5, flowers: [0xfff2dc, 0xf6b26b])
        },
        // Clothes on their rail, folded cloth on its shelf.
        "garments": { s in
            s.room([0x4a5b62, 0x35454c], floor: 150, [0x8a6242, 0x5e4029], skirting: 0x5c6d74); s.glow(160, 20, 120, 0xffe2b0, 0.35)
            s.rect(40, 26, 176, 4, .color(.paint(0xa87a48)), corner: 2); s.rect(40, 26, 5, 128, .color(.paint(0x8a6238))); s.rect(211, 26, 5, 128, .color(.paint(0x8a6238)))
            for (index, tone) in [(0, [0xf6f2e8, 0xcfc8ba]), (1, [0xd8c4a0, 0xa88e68]), (2, [0x8fa8bc, 0x5c7690]), (3, [0xf2efe9, 0xc6c4c0])] as [(Int, [UInt32])] {
                let x = 66.0 + Double(index) * 41
                s.line(x, 28, x, 36, 0xd9d2c4, 1); s.line(x, 36, x - 12, 43, 0xb08a56, 1.4); s.line(x, 36, x + 12, 43, 0xb08a56, 1.4)
                var robe = Path(); robe.move(to: s.p(x - 4, 39)); robe.addLine(to: s.p(x - 16, 46)); robe.addLine(to: s.p(x - 21, 86)); robe.addLine(to: s.p(x - 14, 88)); robe.addLine(to: s.p(x - 12, 66)); robe.addQuadCurve(to: s.p(x - 16, 138), control: s.p(x - 13, 104))
                robe.addQuadCurve(to: s.p(x + 16, 138), control: s.p(x, 143)); robe.addQuadCurve(to: s.p(x + 12, 66), control: s.p(x + 13, 104)); robe.addLine(to: s.p(x + 14, 88)); robe.addLine(to: s.p(x + 21, 86)); robe.addLine(to: s.p(x + 16, 46)); robe.addLine(to: s.p(x + 4, 39)); robe.addQuadCurve(to: s.p(x - 4, 39), control: s.p(x, 44)); robe.closeSubpath()
                s.c.fill(robe, with: s.across(tone, x - 20, x + 20)); s.line(x, 43, x, 72, 0x5a4a3a, 0.6, 0.6); s.line(x - 6, 70, x - 8, 136, 0x000000, 0.6, 0.12); s.line(x + 6, 70, x + 8, 136, 0x000000, 0.6, 0.12)
            }
            s.rect(236, 98, 70, 4, .color(.paint(0xa87a48))); s.rect(236, 134, 70, 4, .color(.paint(0xa87a48)))
            for (index, hex) in [0xf3efe6, 0x9c3f3a, 0x3f6d62, 0xd9b26a].enumerated() as EnumeratedSequence<[UInt32]> { s.rect(244, 90 - Double(index) * 8, 54, 7.4, .color(.paint(hex)), corner: 2.5); s.rect(244, 90 - Double(index) * 8 + 3.4, 54, 0.6, .color(.paint(0x000000, 0.18))) }
            for (index, hex) in [0xe8e2d4, 0x51708c, 0xc78a52].enumerated() as EnumeratedSequence<[UInt32]> { s.rect(246, 126 - Double(index) * 8, 50, 7.4, .color(.paint(hex)), corner: 2.5) }
        },
        // The door of a house, its lamps lit: what is said going out and coming in.
        "homeDoor": { s in
            s.masonry(0, 0, 320, 152, course: 13, [0xb99a78, 0xae8d6a, 0xc3a684, 0xa5835f], joint: 0x6a4c34); s.rect(0, 0, 320, 152, .linearGradient(Gradient(colors: [.paint(0x1d1838, 0.62), .paint(0x3a2030, 0.12)]), startPoint: .zero, endPoint: s.p(0, 152)))
            s.glow(98, 74, 58, 0xffb95e, 0.6); s.glow(222, 74, 58, 0xffb95e, 0.6)
            s.c.fill(s.arch(110, 152, 100, 134), with: .color(.paint(0xe6cda4))); s.c.fill(s.arch(118, 152, 84, 124), with: s.across([0x5c3820, 0x83532e, 0x5c3820], 118, 202))
            s.c.stroke(s.arch(118, 152, 84, 124), with: .color(.paint(0x2e1a0e)), lineWidth: 1.2); s.line(160, 30, 160, 152, 0x2e1a0e, 1.4)
            for side in [0.0, 1.0] { for row in 0 ..< 3 { let x = 125 + side * 40, y = 66 + Double(row) * 29; s.rect(x, y, 30, 23, .color(.paint(0x3f2514)), corner: 1.5); s.rect(x + 2, y + 2, 26, 19, s.down([0x8a5a32, 0x6b4224], y, y + 21), corner: 1); s.shape([(x + 15, y + 4), (x + 24, y + 11.5), (x + 15, y + 19), (x + 6, y + 11.5)], .color(.paint(0xb98148, 0.8))) } }
            for x in [153.5, 166.5] { s.c.stroke(Path(ellipseIn: CGRect(x: x - 3, y: 92, width: 6, height: 7)), with: .color(.paint(0xe9c56b)), lineWidth: 1.4) }
            s.lantern(98, 58, 30, 0xffb14a, from: 46); s.lantern(222, 58, 30, 0xffb14a, from: 46); s.line(90, 46, 106, 46, 0x4a3420, 2); s.line(214, 46, 230, 46, 0x4a3420, 2)
            s.rect(0, 152, 320, 28, s.down([0x8a6a50, 0x5f4636], 152, 180)); s.rect(96, 152, 128, 9, s.down([0xe4d2b2, 0xb89a74], 152, 161)); s.rect(82, 161, 156, 19, s.down([0xcdb48e, 0x937452], 161, 180))
            s.pot(52, 170, 24, 0xb9603a, seed: 8, flowers: [0xe85d75, 0xffd1dc]); s.pot(268, 170, 24, 0xb9603a, seed: 12, flowers: [0xe85d75, 0xffd1dc])
        },
        // The open gate of a masjid.
        "masjidGate": { s in
            s.sky([0x4e86b8, 0x9fc4d6, 0xffe6bd], to: 128); s.cloud(20, 34, 80, 0xffffff, 0.75, seed: 4); s.cloud(226, 26, 70, 0xffffff, 0.65, seed: 9); s.sun(268, 74, 9)
            s.minaret(62, 140, 116, [0xf6ecd8, 0xcbb48c], w: 12); s.minaret(258, 140, 116, [0xf6ecd8, 0xcbb48c], w: 12)
            var dome = Path(); dome.move(to: s.p(118, 66)); dome.addCurve(to: s.p(160, 14), control1: s.p(110, 36), control2: s.p(148, 26)); dome.addCurve(to: s.p(202, 66), control1: s.p(172, 26), control2: s.p(210, 36)); dome.closeSubpath(); s.c.fill(dome, with: s.across([0x2f8f86, 0x8fd0c0, 0x236e68], 116, 204)); s.rect(116, 64, 88, 9, .color(.paint(0xe9dcc0)))
            s.rect(30, 84, 260, 62, s.down([0xf3e6cb, 0xd6bd94], 84, 146)); s.rect(28, 81, 264, 5, .color(.paint(0xfff6e2)))
            for index in 0 ..< 3 { for side in [0.0, 1.0] { let x = 40 + Double(index) * 24 + side * 172; s.c.fill(s.arch(x, 142, 17, 42), with: s.down([0x7d6a4c, 0x4d4030], 100, 142)); s.c.stroke(s.arch(x, 142, 17, 42), with: .color(.paint(0xfff6e2)), lineWidth: 1.2) } }
            s.rect(112, 70, 96, 76, s.down([0xfaf0da, 0xe2cda6], 70, 146)); s.rect(110, 67, 100, 5, .color(.paint(0xfff9ea)))
            s.c.fill(s.arch(124, 146, 72, 72), with: .color(.paint(0x2f8f86))); s.c.fill(s.arch(130, 146, 60, 64), with: s.down([0xffd98a, 0xb0743c], 84, 146)); s.c.fill(s.arch(144, 146, 32, 40), with: s.down([0xfff2c8, 0xf0b45e], 106, 146)); s.glow(160, 124, 40, 0xffd27a, 0.5)
            s.lantern(160, 88, 16, 0xffc35a, from: 80)
            s.rect(0, 146, 320, 34, s.down([0xe6d3ae, 0xb89a70], 146, 180)); s.shape([(130, 146), (190, 146), (232, 180), (88, 180)], s.down([0xfffaf0, 0xe4d6bc], 146, 180)); for y in [152.0, 160, 170] { s.line(160 - (y - 146) * 1.24 - 30, y, 160 + (y - 146) * 1.24 + 30, y, 0xb79f78, 0.6, 0.6) }
            for x in [16.0, 304] { s.palm(x, 156, 52, lean: x < 100 ? 4 : -4, seed: Int(x)) }
        },
        // A minaret at the hour of Fajr.
        "adhan": { s in
            s.sky([0x101a44, 0x3a4482, 0xa86f96, 0xffb886], to: 150); s.stars(110, seed: 17, to: 90, bright: 0.8); s.star(74, 40, 2.6); s.moon(254, 34, 8, lit: 0.12)
            s.ridge(seed: 41, base: 152, height: 20, rough: 0.4, [0x5a4c86, 0x8a6a94]); s.glow(160, 152, 120, 0xffc08a, 0.4)
            s.houses(164, seed: 21, [0x453a68, 0x3a3158, 0x514272], lit: 0.35, tall: 14...30)
            let stone: [UInt32] = [0x6d5a86, 0xd6a68e]
            s.rect(143, 78, 34, 92, s.across(stone, 143, 177)); s.rect(136, 70, 48, 5, s.across(stone, 136, 184)); s.shape([(143, 82), (177, 82), (184, 75), (136, 75)], s.across([0x57476e, 0xb0836f], 136, 184)); s.rect(138, 60, 44, 10, .color(.paint(0x57476e, 0.35)))
            for index in 0 ... 8 { s.line(138 + Double(index) * 5.5, 60, 138 + Double(index) * 5.5, 70, 0xe9c0a0, 0.9) }; s.line(137, 60, 183, 60, 0xf2d0ae, 1.4)
            s.rect(149, 30, 22, 40, s.across(stone, 149, 171)); s.c.fill(s.arch(155, 66, 10, 24), with: s.down([0xffdc8c, 0xe59a4a], 42, 66)); s.glow(160, 54, 26, 0xffc664, 0.6); s.rect(145, 27, 30, 4, s.across(stone, 145, 175))
            var cap = Path(); cap.move(to: s.p(148, 27)); cap.addCurve(to: s.p(160, 4), control1: s.p(145, 15), control2: s.p(156, 10)); cap.addCurve(to: s.p(172, 27), control1: s.p(164, 10), control2: s.p(175, 15)); cap.closeSubpath(); s.c.fill(cap, with: s.across([0x3f7f86, 0xa8d6c4], 148, 172))
            for y in [100.0, 128] { s.c.fill(s.arch(154, y + 12, 12, 18), with: .color(.paint(0x33294e))); s.c.stroke(s.arch(154, y + 12, 12, 18), with: .color(.paint(0xf0c8a4)), lineWidth: 1) }; for y in [90.0, 118, 146] { s.rect(143, y, 34, 1.4, .color(.paint(0xf0c8a4, 0.7))) }
            s.rect(0, 164, 320, 16, s.down([0x2b2348, 0x181430], 164, 180))
        },
        // Rows of carpet between the columns.
        "prayerHall": { s in
            s.room([0xe9d9ba, 0xcfb487], floor: 108, [0x8e2f34, 0x5e1c22])
            s.c.fill(s.arch(136, 108, 48, 72), with: .color(.paint(0x2f7f78))); s.c.fill(s.arch(141, 108, 38, 64), with: s.down([0xffe0a0, 0xb98a4e], 44, 108)); s.glow(160, 72, 46, 0xffd68a, 0.6)
            for row in 0 ..< 6 { let t = Double(row) / 6, y = 110 + 70 * t * t, next = 110 + 70 * pow((Double(row) + 1) / 6, 2); s.rect(0, y, 320, max(0.8, (next - y) * 0.16), .color(.paint(0xe9c56b, 0.85))); s.rect(0, y + (next - y) * 0.2, 320, max(0.4, (next - y) * 0.05), .color(.paint(0xf6e6c4, 0.6))) }
            for index in -6 ... 6 { s.line(160 + Double(index) * 14, 108, 160 + Double(index) * 58, 180, 0xf0d9a0, 0.6, 0.28) }
            for (x, w, y) in [(112.0, 7.0, 116.0), (208, 7, 116), (72, 12, 130), (248, 12, 130), (16, 20, 158), (304, 20, 158)] {
                s.rect(x - w / 2, 34 - w * 0.6, w, y - 34 + w * 0.6, s.across([0xfffaf0, 0xc9b490], x - w / 2, x + w / 2)); s.rect(x - w * 0.8, y - w * 0.5, w * 1.6, w * 0.5, .color(.paint(0xe2cfa8)), corner: 0.8); s.rect(x - w * 0.8, 30 - w * 0.6, w * 1.6, w * 0.45, .color(.paint(0xd9a94e)), corner: 0.8)
            }
            for (a, b, y, w) in [(112.0, 208.0, 28.0, 7.0), (72, 112, 24, 9), (208, 248, 24, 9), (16, 72, 16, 13), (248, 304, 16, 13)] { var span = Path(); span.move(to: s.p(a, y + 8)); span.addQuadCurve(to: s.p(b, y + 8), control: s.p((a + b) / 2, y - (b - a) * 0.36)); s.c.stroke(span, with: .color(.paint(0x9c4a3a)), lineWidth: w * 0.75); s.c.stroke(span, with: .color(.paint(0xf6e8cc)), style: StrokeStyle(lineWidth: w * 0.75, dash: [w * 0.7, w * 0.7])) }
            for (x, y, h) in [(160.0, 26.0, 15.0), (92, 40, 18), (228, 40, 18), (44, 52, 24), (276, 52, 24)] { s.lantern(x, y, h, 0xffcf7a) }
        },
        // Dates and water, and the sun nearly down: breaking the fast.
        "datesAndWater": { s in
            s.sky([0x3f5a92, 0xc9808c, 0xffb06a, 0xffdf9e], to: 106); s.sun(238, 92, 12, 0xfff3cf, glow: 0xff9d4d); s.ridge(seed: 27, base: 110, height: 18, rough: 0.4, [0x6e557f, 0x9a6a78]); s.houses(116, seed: 31, [0x7a5a74, 0x6c4f6a], lit: 0.3, tall: 6...14)
            s.rect(0, 116, 320, 64, s.down([0xa8703f, 0x6b4124], 116, 180)); for y in [122.0, 134, 150, 170] { s.line(0, y, 320, y, 0x4a2a16, 0.6, 0.45) }
            s.c.fill(Path(ellipseIn: CGRect(x: 58, y: 150, width: 138, height: 20)), with: .color(.paint(0x000000, 0.25))); s.c.fill(Path(ellipseIn: CGRect(x: 60, y: 128, width: 132, height: 36)), with: s.down([0xfaf3e4, 0xd6c6a4], 128, 164)); s.c.stroke(Path(ellipseIn: CGRect(x: 66, y: 131, width: 120, height: 29)), with: .color(.paint(0x2f7f78)), lineWidth: 1.6); s.c.fill(Path(ellipseIn: CGRect(x: 72, y: 133, width: 108, height: 24)), with: .color(.paint(0xefe4cc)))
            var dice = SceneDice(8); for index in 0 ..< 19 { let layer = index < 10 ? 0.0 : index < 16 ? 1.0 : 2.0, n = layer == 0 ? 10.0 : layer == 1 ? 6.0 : 3.0, i = layer == 0 ? Double(index) : layer == 1 ? Double(index - 10) : Double(index - 16)
                let x = 126 + (i - (n - 1) / 2) * (layer == 0 ? 9.4 : 11), y = 146 - layer * 7.5 + dice.next(-1.6...1.6)
                var date = s; date.c.translateBy(x: x, y: y); date.c.rotate(by: .degrees(dice.next(-34...34)))
                date.c.fill(Path(ellipseIn: CGRect(x: -7.5, y: -4, width: 15, height: 8)), with: date.down([0xa8571f, 0x55260e], -4, 4)); date.line(-3.5, -2.2, 3, -2.4, 0xf0b078, 1, 0.7) }
            s.c.fill(Path(ellipseIn: CGRect(x: 216, y: 154, width: 40, height: 9)), with: .color(.paint(0x000000, 0.22))); s.glass(222, 160, 28, 46)
        },
        // The first fruit on the trees.
        "orchard": { s in
            s.sky([0x5fa3cf, 0xbfe0e4, 0xfff0ce], to: 120); s.sun(66, 40, 10); s.cloud(190, 34, 96, 0xffffff, 0.8, seed: 7); s.ridge(seed: 16, base: 122, height: 20, rough: 0.2, [0x8fb48a, 0x7aa070]); s.land(s.ridgeLine(seed: 9, base: 134, height: 8, rough: 0.05), [0x8fb85c, 0x4f7f3a])
            for (x, y, h, fruit) in [(34.0, 146.0, 58.0, 0xf0912e), (104, 140, 50, 0xd63b3b), (288, 146, 60, 0xf0912e), (222, 139, 48, 0xd63b3b)] as [(Double, Double, Double, UInt32)] {
                s.c.fill(Path(ellipseIn: CGRect(x: x - h * 0.5, y: y - 4, width: h, height: 9)), with: .color(.paint(0x24421e, 0.35))); s.tree(x, y, h, leaf: 0x35652f, light: 0x7dac4c, seed: Int(x) + 2)
                var dice = SceneDice(Int(x) + 60); for _ in 0 ..< 17 { let a = dice.next(0...(2 * .pi)), r = dice.next().squareRoot(), size = h * 0.085; let at = s.p(x + cos(a) * r * h * 0.4, y - h * 0.64 + sin(a) * r * h * 0.27); s.c.fill(Path(ellipseIn: CGRect(x: at.x - size / 2, y: at.y - size / 2, width: size, height: size)), with: .color(.paint(fruit))); s.c.fill(Path(ellipseIn: CGRect(x: at.x - size * 0.25, y: at.y - size * 0.35, width: size * 0.3, height: size * 0.3)), with: .color(.paint(0xffffff, 0.6))) } }
            s.c.fill(Path(ellipseIn: CGRect(x: 118, y: 162, width: 84, height: 12)), with: .color(.paint(0x24421e, 0.4)))
            for (index, hex) in [0xf0912e, 0xd63b3b, 0xf4c542, 0xd63b3b, 0xf0912e, 0xf4c542, 0xf0912e].enumerated() as EnumeratedSequence<[UInt32]> { let x = 131 + Double(index % 4) * 15 + (index > 3 ? 7 : 0), y = 134 - (index > 3 ? 9.0 : 0); s.c.fill(Path(ellipseIn: CGRect(x: x - 1, y: y, width: 16, height: 16)), with: s.down([hex, 0xa84a20], y, y + 26)); s.c.fill(Path(ellipseIn: CGRect(x: x + 3, y: y + 2.5, width: 4, height: 4)), with: .color(.paint(0xffffff, 0.55))) }
            s.shape([(122, 144), (198, 144), (190, 170), (130, 170)], s.across([0xb98148, 0xe0b070, 0x9c6a38], 122, 198)); for row in 0 ..< 4 { s.line(123 + Double(row) * 2, 148 + Double(row) * 6, 197 - Double(row) * 2, 148 + Double(row) * 6, 0x7a4e26, 0.9, 0.6) }; for column in 0 ..< 9 { s.line(128 + Double(column) * 8, 145, 132 + Double(column) * 7, 169, 0x7a4e26, 0.7, 0.45) }; s.rect(119, 141, 82, 5, .color(.paint(0xd8a45e)), corner: 2.5)
        },
        // Stalls under their awnings.
        "market": { s in
            s.sky([0x7fb2cf, 0xffe9c4], to: 70); s.houses(96, seed: 17, [0xd9bd92, 0xcaa878, 0xe4cca2], lit: 0, dark: 0x6a4e34, tall: 40...68); s.rect(0, 96, 320, 84, s.down([0xd8bb8c, 0xa88254], 96, 180))
            for (index, tone) in [0xb8443a, 0x2f7f78, 0xd08a34].enumerated() as EnumeratedSequence<[UInt32]> {
                let x = 10.0 + Double(index) * 102
                s.rect(x + 4, 74, 3, 84, .color(.paint(0x6b4526))); s.rect(x + 89, 74, 3, 84, .color(.paint(0x6b4526))); s.rect(x + 7, 80, 82, 50, .color(.paint(0x3a2618, 0.55)))
                for stripe in 0 ..< 8 { let a = x + Double(stripe) * 12; var strip = Path(); strip.move(to: s.p(x + 8 + Double(stripe) * 10, 56)); strip.addLine(to: s.p(x + 18 + Double(stripe) * 10, 56)); strip.addLine(to: s.p(a + 12, 80)); strip.addQuadCurve(to: s.p(a, 80), control: s.p(a + 6, 89)); strip.closeSubpath(); s.c.fill(strip, with: .color(.paint(stripe.isMultiple(of: 2) ? tone : 0xf8efdc))) }
                s.rect(x + 1, 128, 94, 32, s.down([0x9c6a3c, 0x6b4526], 128, 160)); s.rect(x - 1, 125, 98, 5, .color(.paint(0xb98148)), corner: 1)
                if index == 1 { for (part, spice) in [0xd9942e, 0xb8402a, 0x7a8a34, 0xe2c65a].enumerated() as EnumeratedSequence<[UInt32]> { let at = x + 13 + Double(part) * 23; s.shape([(at - 10, 125), (at, 105), (at + 10, 125)], s.across([spice, 0x6b4526], at - 6, at + 22)); s.rect(at - 11, 121, 22, 6, .color(.paint(0xe6d3ae)), corner: 1.5) } }
                else { var dice = SceneDice(index + 4); for crate in 0 ..< 3 { let left = x + 6 + Double(crate) * 29, fruit: UInt32 = index == 0 ? [0xe8892a, 0xc93a3a, 0x7aa83c][crate] : [0x8a4a1c, 0xf0c244, 0x6a3f7a][crate]; for part in 0 ..< 15 { let row = part / 5; s.c.fill(Path(ellipseIn: CGRect(x: left + 1 + Double(part % 5) * 4.6 + Double(row) * 1.5 + dice.next(-0.6...0.6), y: 115 - Double(row) * 4.2, width: 6, height: 6)), with: .color(.paint(fruit))) }; s.rect(left, 118, 26, 9, .color(.paint(0xd8a868)), corner: 1); s.line(left, 122, left + 26, 122, 0x8a5a30, 0.7, 0.7) } }
            }
            s.stones(24, seed: 12, from: 164, 0x8a6a44, light: 0xf0d8b0)
        },
        // Lanterns strung over a courtyard.
        "lanterns": { s in
            s.sky([0x0d1236, 0x2a2660, 0x5a3f74], to: 130); s.stars(120, seed: 12, to: 96)
            s.rect(0, 92, 320, 56, s.down([0x6a4a5c, 0x8a5f58], 92, 148)); s.rect(0, 88, 320, 5, .color(.paint(0xa87a6a))); for index in 0 ..< 7 { let x = 10 + Double(index) * 44; s.c.fill(s.arch(x, 148, 32, 46), with: s.down([0x3a2440, 0xb06a44], 102, 148)); s.c.stroke(s.arch(x, 148, 32, 46), with: .color(.paint(0xd6a07a)), lineWidth: 1.4) }
            let tones: [UInt32] = [0xffb14a, 0xf26d6d, 0x5ec8b0, 0xffd76a, 0x8f9cff]
            for (line, y) in [(0, 20.0), (1, 44.0)] { var rope = Path(); let sag = 26.0; rope.move(to: s.p(0, y - 8)); rope.addQuadCurve(to: s.p(320, y - 12), control: s.p(160, y + sag)); s.c.stroke(rope, with: .color(.paint(0xe6cfa0, 0.7)), lineWidth: 0.9)
                for index in 0 ..< 6 { let t = (Double(index) + (line == 0 ? 0.5 : 0.95)) / 6.4, u = 1 - t, at = u * u * (y - 8) + 2 * u * t * (y + sag) + t * t * (y - 12); s.lantern(320 * t, at, line == 0 ? 20 : 26, tones[(index + line * 2) % 5], from: at) } }
            s.rect(0, 148, 320, 32, s.down([0xb98a72, 0x7a5450], 148, 180)); for index in -5 ... 5 { s.line(160 + Double(index) * 26, 148, 160 + Double(index) * 44, 180, 0x5a3a3c, 0.6, 0.5) }; for y in [156.0, 167] { s.line(0, y, 320, y, 0x5a3a3c, 0.6, 0.5) }
            s.pot(30, 172, 24, 0x3f7f86, seed: 4, flowers: [0xffe3ea, 0xff9db0]); s.pot(290, 172, 24, 0x3f7f86, seed: 9, flowers: [0xffe3ea, 0xff9db0]); s.pot(86, 164, 17, 0xc4693e, seed: 14, flowers: [0xfff2c8]); s.pot(234, 164, 17, 0xc4693e, seed: 19, flowers: [0xfff2c8])
        },
        // A wing over the clouds: the traveller's dua.
        "aboveClouds": { s in
            s.sky([0x1f4a86, 0x5b8fc4, 0xffc79a, 0xffe6b8], to: 116); s.sun(92, 92, 12, 0xfffbe8, glow: 0xffb56b)
            for (index, y) in [106.0, 118, 134, 154, 176].enumerated() { let paint: UInt32 = [0xe9c4bc, 0xf2d6cc, 0xf8e6dc, 0xfff4ec, 0xffffff][index]; var x = -40.0; var dice = SceneDice(index * 7 + 3); while x < 330 { let w = dice.next(70...120) * (0.7 + Double(index) * 0.14); s.cloud(x, y, w, paint, 0.92, seed: Int(x) + index * 31 + 500, tall: 0.13); x += w * 0.6 }; s.rect(0, y + 5, 320, 180 - y, .color(.paint(paint, 0.55))) }
            s.shape([(320, 98), (320, 142), (206, 74), (196, 66)], s.down([0xf4f6f8, 0xa9b7c6], 66, 142)); s.shape([(320, 134), (320, 142), (206, 74), (196, 66)], .color(.paint(0x8798aa)))
            s.shape([(196, 66), (206, 74), (199, 46), (192, 44)], s.down([0x2f8f86, 0x1d5f5a], 44, 74)); s.line(292, 116, 236, 82, 0x8a9aac, 0.8, 0.8); s.line(306, 104, 224, 72, 0xffffff, 0.8, 0.9)
            var pod = Path(); pod.addEllipse(in: CGRect(x: 262, y: 118, width: 46, height: 20)); s.c.fill(pod, with: s.down([0xe6ebf0, 0x8a9aac], 118, 138)); s.c.fill(Path(ellipseIn: CGRect(x: 260, y: 119, width: 12, height: 18)), with: .color(.paint(0x3a4656)))
        },
        // A bedside by a bright window: visiting the sick.
        "sickroom": { s in
            s.room([0xdfeae6, 0xbfd4cc], floor: 142, [0xc9a678, 0x9a7650], skirting: 0xf6fbf8)
            s.window(26, 104, 78, 84, frame: 0xffffff) { o in o.sky([0x86bde0, 0xe6f2ea], to: 106); o.cloud(34, 42, 50, 0xffffff, 0.9, seed: 5); o.tree(78, 108, 44, leaf: 0x4f8244, light: 0xa0c66c, seed: 3); o.land(o.ridgeLine(seed: 3, base: 104, height: 8, rough: 0.05), [0xa6c67a, 0x7ba055]) }
            s.shape([(30, 142), (104, 142), (170, 180), (60, 180)], .linearGradient(Gradient(colors: [.paint(0xfffbe0, 0.55), .paint(0xfffbe0, 0)]), startPoint: s.p(64, 142), endPoint: s.p(120, 180)))
            s.bed(166, 154, 146, cover: [0x86b8b0, 0x5a8f88], fold: 0xffffff, wood: 0xa87a4c, sheet: 0xffffff)
            s.table(112, 116, 42, 36, 0xa87a4c); s.glass(136, 116, 11, 18)
            var jug = Path(); jug.move(to: s.p(116, 116)); jug.addCurve(to: s.p(119, 88), control1: s.p(112, 106), control2: s.p(119, 98)); jug.addLine(to: s.p(129, 88)); jug.addCurve(to: s.p(132, 116), control1: s.p(129, 98), control2: s.p(136, 106)); jug.closeSubpath(); s.c.fill(jug, with: s.across([0xffffff, 0xc4d2d6], 114, 134)); s.line(117, 102, 131, 102, 0x2f7f78, 1.4)
            for (dx, dy, hex) in [(-7.0, -10.0, 0xf2a03d), (0, -16, 0xe8607a), (7, -9, 0xffd76a), (-3, -6, 0xffffff), (4, -13, 0xf2a03d)] as [(Double, Double, UInt32)] { s.line(124, 90, 124 + dx, 88 + dy, 0x4f8244, 0.9); s.c.fill(Path(ellipseIn: CGRect(x: 120.6 + dx, y: 84.6 + dy, width: 6.8, height: 6.8)), with: .color(.paint(hex))); s.c.fill(Path(ellipseIn: CGRect(x: 122.8 + dx, y: 86.8 + dy, width: 2.4, height: 2.4)), with: .color(.paint(0x9c5a1c))) }
        },
        // The House by day.
        "kaabahDay": { s in
            s.sky([0x3f86bd, 0x9fcbe0, 0xfbeccb], to: 108); s.sun(262, 34, 10); s.ridge(seed: 36, base: 104, height: 34, rough: 0.75, [0xb09a88, 0x9a8270], light: 0xffe9c8)
            for x in [30.0, 98, 222, 290] { s.minaret(x, 112, 84, [0xfffdf6, 0xc9bca2], w: 9) }
            s.rect(0, 92, 320, 28, s.down([0xfdf8ec, 0xdccdb0], 92, 120)); s.rect(0, 89, 320, 4, .color(.paint(0xffffff))); for index in 0 ..< 23 { s.c.fill(s.arch(3 + Double(index) * 14, 119, 9, 20), with: .color(.paint(0x8a7658, 0.85))) }
            s.rect(0, 119, 320, 61, s.down([0xffffff, 0xe3dccd], 119, 180)); for index in 1 ... 5 { let w = Double(index) * 66, h = Double(index) * 15; s.c.stroke(Path(ellipseIn: CGRect(x: 160 - w / 2, y: 148 - h / 2, width: w, height: h)), with: .color(.paint(0xb9aa8c, 0.55)), lineWidth: 0.8) }
            s.kaabah(124, 154, 74)
        },
        // Two hills of rock and the way between them.
        "safaMarwah": { s in
            s.sky([0x4f93c4, 0xb4d4dc, 0xffe6bd], to: 126); s.sun(160, 46, 12); s.ridge(seed: 52, base: 128, height: 26, rough: 0.6, [0xb09078, 0xc4a484], light: 0xffe0b0); s.rect(0, 126, 320, 54, s.down([0xe0bf8c, 0xb08a5a], 126, 180))
            s.shape([(142, 128), (178, 128), (236, 180), (84, 180)], s.down([0xf6dfb4, 0xd9b680], 128, 180)); for (y, w) in [(134.0, 40.0), (144, 62), (158, 94), (174, 130)] { for part in 0 ..< 5 { s.line(160 - w / 2 + Double(part) * w / 5 + 2, y, 160 - w / 2 + Double(part) * w / 5 + w / 9, y, 0x9c7646, 0.9, 0.5) } }
            for (rock, seed) in [([(-6.0, 172.0), (-6, 92), (18, 74), (40, 70), (58, 84), (78, 92), (94, 116), (112, 142), (120, 168)], 3), ([(326, 172), (326, 96), (300, 80), (280, 74), (262, 88), (244, 98), (228, 122), (212, 144), (204, 166)], 8)] as [([(Double, Double)], Int)] {
                s.shape(rock, s.down([0x9a7a62, 0x5e463a], 70, 172)); s.c.stroke(s.outline(rock, closed: false), with: .color(.paint(0xf3d6ae, 0.6)), lineWidth: 1.1); var dice = SceneDice(seed); let left = seed == 3
                for _ in 0 ..< 17 { let t = dice.next(), x = left ? dice.next(0...92) : dice.next(230...318), y = 104 + t * 58, w = dice.next(9...20); guard left ? x < 60 + t * 50 : x > 262 - t * 46 else { continue }; s.shape([(x, y + w * 0.5), (x + w * 0.2, y), (x + w * 0.75, y + w * 0.05), (x + w, y + w * 0.5)], .color(.paint(0xd6b08a, 0.35))); s.line(x, y + w * 0.5, x + w, y + w * 0.5, 0x3a2a22, 0.7, 0.5) } }
            s.stones(30, seed: 5, from: 160, 0x7a5c40, light: 0xf0d2a4)
        },
        // Small stones gathered on a plain at night: Muzdalifah.
        "pebbles": { s in
            s.sky([0x060b22, 0x18224e, 0x4a4678], to: 128); s.stars(230, seed: 28, to: 122); s.star(236, 36, 2.4); s.ridge(seed: 19, base: 130, height: 28, rough: 0.65, [0x2c3158, 0x23274a]); s.rect(0, 128, 320, 52, s.down([0x4a4260, 0x2c2640], 128, 180)); s.glow(118, 142, 70, 0xffb862, 0.45)
            s.rect(102, 128, 3, 22, .color(.paint(0x3a2a22))); s.lantern(118, 122, 26, 0xffb14a, from: 122); s.rect(108, 148, 20, 3, .color(.paint(0x3a2a22, 0.6)), corner: 1.5)
            var dice = SceneDice(21); for index in 0 ..< 49 { let row = index / 12, x = 170 + Double(index % 12) * 7.6 - Double(row % 2) * 3 + dice.next(-1.4...1.4) + Double(row) * 2, y = 150 + Double(row) * 6 + dice.next(-1...1), w = dice.next(4.6...6.6); s.c.fill(Path(ellipseIn: CGRect(x: x, y: y + 1.4, width: w, height: w * 0.7)), with: .color(.paint(0x120e20, 0.6))); s.c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: w, height: w * 0.72)), with: s.down([0xd9c4b4, 0x7a6a78], y, y + w)); }
            var bag = Path(); bag.move(to: s.p(142, 168)); bag.addCurve(to: s.p(146, 146), control1: s.p(134, 158), control2: s.p(142, 152)); bag.addLine(to: s.p(158, 146)); bag.addCurve(to: s.p(163, 168), control1: s.p(162, 152), control2: s.p(171, 158)); bag.closeSubpath(); s.c.fill(bag, with: s.across([0xc9a470, 0x7a5a3c], 138, 168)); s.line(145, 147, 159, 147, 0x5a3a20, 1.6); s.shape([(146, 146), (143, 139), (152, 142), (161, 139), (158, 146)], .color(.paint(0xd9b684)))
            s.stones(40, seed: 6, from: 134, 0x3a3450, light: 0x8a7e9c)
        },
        // Coins and the page they are written on.
        "coins": { s in
            s.rect(0, 0, 320, 180, s.down([0x24433f, 0x173029], 0, 180)); s.glow(210, 30, 150, 0xffd890, 0.35); s.rect(0, 120, 320, 60, s.down([0x8a5a34, 0x573420], 120, 180)); s.line(0, 120, 320, 120, 0xc48a54, 1.2)
            s.shape([(24, 158), (48, 104), (152, 104), (150, 158)], s.down([0xfbf1d8, 0xdcc698], 104, 158)); for row in 0 ..< 6 { let y = 113 + Double(row) * 7, x = 52 - Double(row) * 2.8; s.line(x, y, x + 58 - Double(row % 3) * 9, y, 0x4a3826, 1.2, 0.8); s.line(128, y, 143, y, 0x9c3a2a, 1.2, 0.8) }; s.line(120, 106, 116, 157, 0x9c7a4c, 0.8, 0.8)
            s.line(158, 152, 188, 92, 0xe2c07a, 2.6); s.shape([(155, 158), (156.6, 150), (160.4, 152)], .color(.paint(0x2a1c12)))
            for (x, count, gold) in [(212.0, 7, true), (238, 11, true), (264, 5, false), (290, 8, false)] { for index in 0 ..< count { let y = 160 - Double(index) * 4.6; s.c.fill(Path(ellipseIn: CGRect(x: x - 12, y: y - 1.6, width: 24, height: 8)), with: .color(.paint(gold ? 0x8a5a18 : 0x6a7278))); s.c.fill(Path(ellipseIn: CGRect(x: x - 12, y: y - 4, width: 24, height: 8)), with: s.across(gold ? [0xffe08a, 0xd9a02e] : [0xf6fafc, 0xa9b4bc], x - 12, x + 12)); s.c.stroke(Path(ellipseIn: CGRect(x: x - 9, y: y - 2.9, width: 18, height: 5.8)), with: .color(.paint(gold ? 0xa8741c : 0x7f8a92, 0.8)), lineWidth: 0.7) } }
            for (x, y, gold) in [(190.0, 166.0, true), (178, 172, false), (226, 172, true)] { s.c.fill(Path(ellipseIn: CGRect(x: x - 11, y: y - 4, width: 22, height: 8)), with: s.across(gold ? [0xffe08a, 0xd9a02e] : [0xf6fafc, 0xa9b4bc], x - 11, x + 11)); s.c.stroke(Path(ellipseIn: CGRect(x: x - 8, y: y - 2.9, width: 16, height: 5.8)), with: .color(.paint(0x6a5220, 0.6)), lineWidth: 0.7) }
        },
        // Cushions and a pot of coffee: where people sit together.
        "majlis": { s in
            s.room([0x8a4a3a, 0x6b352c], floor: 118, [0xa8743f, 0x6e4526]); s.rect(0, 28, 320, 12, .color(.paint(0xd9a94e))); for index in 0 ..< 20 { let x = 8 + Double(index) * 16; s.shape([(x, 29), (x + 6, 34), (x, 39), (x - 6, 34)], .color(.paint(0x8a2f2a))) }
            s.window(134, 92, 52, 46, frame: 0xe6c88a) { o in o.sky([0x18224e, 0x6a4a80, 0xf0996a], to: 94); o.stars(24, seed: 3, to: 70); o.houses(94, seed: 5, [0x3a2f58], lit: 0.5, tall: 6...16) }
            s.lantern(60, 48, 26, 0xffb14a); s.lantern(260, 48, 26, 0xffb14a)
            for index in 0 ..< 6 { let x = 4 + Double(index) * 53, tone: [UInt32] = index.isMultiple(of: 2) ? [0x2f7f78, 0x1f5a54] : [0xc4563a, 0x8a3626]; s.rect(x, 84, 46, 32, s.down(tone, 84, 116), corner: 7); s.shape([(x + 23, 88), (x + 35, 100), (x + 23, 112), (x + 11, 100)], .color(.paint(0xf0c879, 0.85))); s.shape([(x + 23, 94), (x + 29, 100), (x + 23, 106), (x + 17, 100)], .color(.paint(tone[1]))) }
            s.rect(0, 112, 320, 17, s.down([0xe0b25e, 0xa8702f], 112, 129), corner: 5); for index in 0 ..< 32 { s.line(5 + Double(index) * 10, 114, 5 + Double(index) * 10, 127, 0x8a2f2a, 1.3, 0.55) }
            s.c.fill(Path(ellipseIn: CGRect(x: 50, y: 134, width: 220, height: 42)), with: s.down([0x9c3a34, 0x6b1f24], 134, 176)); s.c.stroke(Path(ellipseIn: CGRect(x: 58, y: 137, width: 204, height: 36)), with: .color(.paint(0xe9c56b)), lineWidth: 1.4); s.c.fill(Path(ellipseIn: CGRect(x: 106, y: 140, width: 108, height: 24)), with: s.down([0xffe3a0, 0xb07a2a], 140, 164)); s.c.stroke(Path(ellipseIn: CGRect(x: 110, y: 142, width: 100, height: 20)), with: .color(.paint(0x8a5a1c)), lineWidth: 0.8)
            var dallah = Path(); dallah.move(to: s.p(138, 154)); dallah.addCurve(to: s.p(146, 126), control1: s.p(130, 144), control2: s.p(146, 138)); dallah.addLine(to: s.p(144, 116)); dallah.addLine(to: s.p(160, 116)); dallah.addLine(to: s.p(158, 126)); dallah.addCurve(to: s.p(166, 154), control1: s.p(158, 138), control2: s.p(174, 144)); dallah.closeSubpath(); s.c.fill(dallah, with: s.across([0xfff0c0, 0xc08a34, 0x7a4e18], 134, 170)); s.shape([(145, 116), (152, 102), (159, 116)], s.across([0xfff0c0, 0xa8741c], 145, 159)); s.shape([(145, 122), (124, 112), (127, 119), (142, 133)], .color(.paint(0xd9a94e)))
            var handle = Path(); handle.move(to: s.p(159, 120)); handle.addQuadCurve(to: s.p(167, 146), control: s.p(184, 128)); s.c.stroke(handle, with: .color(.paint(0xb07a2a)), lineWidth: 2.4)
            for x in [118.0, 184, 198] { s.shape([(x - 5, 144), (x + 5, 144), (x + 3.4, 152), (x - 3.4, 152)], .color(.paint(0xffffff))); s.c.fill(Path(ellipseIn: CGRect(x: x - 5, y: 142.4, width: 10, height: 3.2)), with: .color(.paint(0x8a5a2c))) }
        },
        // A fortress at the end of the day: Hisn al-Muslim, the fortress of the Muslim.
        "fortress": { s in
            s.sky([0x2f3f78, 0xa8658a, 0xffa468, 0xffdc9c], to: 132); s.stars(36, seed: 11, to: 46, bright: 0.6); s.sun(62, 112, 13, 0xfff3cf, glow: 0xff9d4d); s.ridge(seed: 18, base: 134, height: 24, rough: 0.5, [0x7a5580, 0xa86f78])
            let stone: [UInt32] = [0xd9a878, 0xc99466, 0xe0b488, 0xbf8a5c]
            func teeth(_ x: Double, _ y: Double, _ w: Double, _ n: Int) { for index in 0 ..< n { let step = w / Double(n); s.rect(x + Double(index) * step + step * 0.14, y - 6, step * 0.72, 7, .color(.paint(0xdcae80))) } }
            s.masonry(92, 86, 176, 66, course: 8, stone, joint: 0x6a4230, seed: 4); teeth(92, 86, 176, 15)
            for (x, y, w) in [(78.0, 62.0, 36.0), (246, 62, 36), (150, 44, 60)] { s.masonry(x, y, w, 152 - y, course: 8, stone, joint: 0x6a4230, seed: Int(x)); teeth(x - 2, y, w + 4, w > 50 ? 6 : 4); s.rect(x + w * 0.62, y, w * 0.38, 152 - y, .linearGradient(Gradient(colors: [.paint(0x5a2f3a, 0), .paint(0x5a2f3a, 0.5)]), startPoint: s.p(x + w * 0.62, 0), endPoint: s.p(x + w, 0))) }
            s.rect(92, 86, 176, 66, .linearGradient(Gradient(colors: [.paint(0xffc27a, 0.12), .paint(0x4a2840, 0.35)]), startPoint: s.p(92, 0), endPoint: s.p(268, 0)))
            for (x, y) in [(92.0, 82.0), (92, 108), (260, 82), (260, 108), (164, 62), (189, 62)] { s.c.fill(s.arch(x, y + 14, 7, 15), with: .color(.paint(0x3a2030))) }
            s.c.fill(s.arch(162, 152, 36, 52), with: .color(.paint(0xf0cda0))); s.c.fill(s.arch(166, 152, 28, 46), with: s.down([0xffdc8c, 0xc9743a], 106, 152)); s.glow(180, 134, 34, 0xffc664, 0.55); for x in [173.0, 180, 187] { s.line(x, 112, x, 152, 0x4a2a1c, 1.3, 0.75) }; for y in [120.0, 132, 144] { s.line(166, y, 194, y, 0x4a2a1c, 1.1, 0.7) }
            s.rect(0, 150, 320, 30, s.down([0xb97a58, 0x6e4048], 150, 180)); s.shape([(166, 151), (194, 151), (226, 180), (126, 180)], s.down([0xf0c590, 0xb98260], 151, 180)); for (x, h) in [(28.0, 46.0), (44, 36), (300, 48)] { s.palm(x, 162, h, lean: x > 200 ? -5 : 5, trunk: 0x3a2530, leaf: 0x3f4a44, light: 0x7a7a50, seed: Int(x)) }; s.stones(18, seed: 9, from: 160, 0x6a4248, light: 0xf0c090)
        },
        // Water so still the mountains lie in it.
        "stillLake": { s in
            s.sky([0x3a5a94, 0x8fa8cc, 0xf0c9c0, 0xffe6cc], to: 96); s.sun(160, 84, 10, 0xfffbef, glow: 0xffcf9e); s.cloud(24, 34, 100, 0xffe9e2, 0.6, seed: 3, tall: 0.09); s.cloud(206, 26, 90, 0xffe9e2, 0.5, seed: 8, tall: 0.09)
            for flip in [false, true] { var side = s; if flip { side.c.clip(to: Path(CGRect(x: 0, y: 98, width: 320, height: 82))); side.c.translateBy(x: 0, y: 196); side.c.scaleBy(x: 1, y: -1); side.c.opacity = 0.5 }; if flip { s.rect(0, 98, 320, 82, s.down([0xffe2cc, 0xa9b4d0, 0x4a689c], 98, 180)); s.glow(160, 112, 46, 0xffe2b8, 0.6) }
                side.ridge(seed: 44, base: 98, height: 52, rough: 0.7, [0x6f7ba6, 0x9aa0c0], light: 0xffe6dc); side.ridge(seed: 22, base: 98, height: 26, rough: 0.35, [0x4f6a7c, 0x5f8080]) }
            s.mist(98, 14, 0xfff2e6, 0.75); var dice = SceneDice(6); for _ in 0 ..< 26 { let y = 104 + dice.next() * 60, w = 10 + dice.next() * 40, x = dice.next(0...320); s.line(x, y, x + w, y, 0xffffff, 0.5, 0.3) }
            s.land([(0, 168), (40, 162), (90, 170), (140, 178), (200, 179), (260, 172), (320, 164)], [0x4a6048, 0x2c3f34]); s.reeds(4, 74, 172, 26, 0x4a6a44, seed: 5); s.reeds(262, 318, 174, 24, 0x4a6a44, seed: 9)
        },
    ]
}
#endif
