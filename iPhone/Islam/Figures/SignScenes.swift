import SwiftUI

#if os(iOS)
// The third book of scenes: the places and things of Proofs & Dawah, by the rules at the top of
// SceneKit2D.swift. A sign of the Hour that has not come is never painted: its page opens on a sky.

extension ArticleScenes {
    static let signs: [String: Paint] = [
        // The Domino Process: seven stones in a line, the first already falling on the second.
        "dominoes": { s in
            s.sky([0x1a2546, 0x4c5486, 0xb9808a, 0xffc890], to: 128); s.stars(60, seed: 44, to: 60, bright: 0.7); s.glow(286, 122, 130, 0xffd49a, 0.7)
            s.ridge(seed: 14, base: 126, height: 16, rough: 0.4, [0x5d4a68, 0x4a3a56]); s.rect(0, 124, 320, 56, s.down([0xb98d74, 0x5f4350], 124, 180))
            let tilts = [38.0, 22, 0, 0, 0, 0, 0]
            for index in 0 ..< 7 {
                let t = Double(index), x = 34 + t * 41, tall = 58 + t * 4, foot = 158 - t * 1.6, wide = 13.0
                var stone = s; stone.c.translateBy(x: x + wide, y: foot); stone.c.rotate(by: .degrees(tilts[index]))
                s.shape([(x + 2, foot), (x + wide + 6, foot - 2), (x - 26, foot + 14), (x - 42, foot + 15)], .color(.paint(0x2a1626, 0.32)))
                stone.shape([(0, 0), (7, -4), (7, -tall - 4), (0, -tall)], stone.down([0xfff0d0, 0xd9a878], -tall, 0))
                stone.shape([(-wide, -tall), (0, -tall), (7, -tall - 4), (-wide + 7, -tall - 4)], .color(.paint(0xfff6e2)))
                stone.shape([(-wide, 0), (0, 0), (0, -tall), (-wide, -tall)], stone.down(index == 6 ? [0x2f9a8c, 0x135a54] : [0x6a5470, 0x362a44], -tall, 0))
                for dot in 0 ... index {
                    let row = Double(dot / 2), left = dot % 2 == 0
                    stone.c.fill(Path(ellipseIn: CGRect(x: -wide + (index == dot && left ? 5 : left ? 2.6 : 7.4), y: -tall + 7 + row * 6.6, width: 3, height: 3)), with: .color(.paint(0xfff0d0, 0.95)))
                }
            }
        },
        // The heavens, as far as anyone has seen: threads of galaxies.
        "galaxies": { s in
            s.sky([0x03050f, 0x0a1030, 0x150f33]); var dice = SceneDice(9), soft = s.c; soft.addFilter(.blur(radius: 5))
            let knots = (0 ..< 26).map { _ in (dice.next(-10...330), dice.next(-8...188)) }
            for (index, a) in knots.enumerated() {
                for b in knots.sorted(by: { hypot($0.0 - a.0, $0.1 - a.1) < hypot($1.0 - a.0, $1.1 - a.1) }).dropFirst().prefix(3) {
                    var thread = Path(); thread.move(to: s.p(a.0, a.1)); thread.addQuadCurve(to: s.p(b.0, b.1), control: s.p((a.0 + b.0) / 2 + dice.next(-14...14), (a.1 + b.1) / 2 + dice.next(-14...14)))
                    soft.stroke(thread, with: .color(.paint(index.isMultiple(of: 3) ? 0xb06bd0 : 0x5a7fe0, 0.4)), lineWidth: 3.4)
                    for _ in 0 ..< 16 { let t = dice.next(), x = a.0 + (b.0 - a.0) * t + dice.next(-5...5), y = a.1 + (b.1 - a.1) * t + dice.next(-5...5), r = dice.next(0.3...0.9); s.c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(.paint(0xfff0d8, dice.next(0.3...0.95)))) }
                }
                s.glow(a.0, a.1, dice.next(5...13), 0xffe2b8, 0.75)
            }
            var near = s; near.c.translateBy(x: 214, y: 82); near.c.rotate(by: .degrees(-24)); near.c.scaleBy(x: 1, y: 0.42)
            near.glow(0, 0, 66, 0x9fb4ff, 0.5); near.glow(0, 0, 26, 0xffe9c4, 0.95)
            for arm in 0 ..< 2 { for step in 0 ..< 420 { let t = Double(step) / 420, a = t * 7.4 + Double(arm) * .pi, r = 5 + t * 56, x = cos(a) * r + dice.next(-4...4) * (0.4 + t), y = sin(a) * r + dice.next(-4...4) * (0.4 + t), d = dice.next(0.4...1.2); near.c.fill(Path(ellipseIn: CGRect(x: x - d, y: y - d, width: d * 2, height: d * 2)), with: .color(.paint(step.isMultiple(of: 7) ? 0xffb0c0 : step.isMultiple(of: 3) ? 0xfff3d8 : 0xaec4ff, 0.8 * (1 - t * 0.55)))) } }
        },
        // The deep sea: light dying as it goes down, and waves on the layers beneath (24:40).
        "deepSea": { s in
            s.sky([0xb9cfd6, 0x7d98a6], to: 30); s.cloud(-10, 12, 160, 0x5f7480, 0.85, seed: 4, tall: 0.12); s.cloud(130, 9, 210, 0x53666f, 0.85, seed: 7, tall: 0.1)
            s.waves(34, 7, 34, [0x4fa6b4, 0x2f86a0, 0x1b5f86], foam: 0xf2fbfa, foamed: 0.9, seed: 3); s.rect(0, 38, 320, 142, s.down([0x3f9bb0, 0x1f6f98, 0x124a78, 0x07254c, 0x020a1c, 0x01040c], 38, 180))
            for index in 0 ..< 9 { let x = 14 + Double(index) * 37; s.shape([(x, 44), (x + 9, 44), (x + 30, 112), (x + 6, 112)], .linearGradient(Gradient(colors: [.paint(0xd6f4f2, 0.34), .paint(0xd6f4f2, 0)]), startPoint: s.p(0, 44), endPoint: s.p(0, 112))) }
            for (y, height, hue, alpha) in [(92.0, 9.0, 0x0f4f7c as UInt32, 0.55), (120, 11, 0x0a3158, 0.7), (150, 8, 0x04152e, 0.85)] {
                var line = Path(); line.move(to: s.p(-4, 184)); var x = -4.0; line.addLine(to: s.p(x, y)); while x < 326 { line.addQuadCurve(to: s.p(x + 34, y), control: s.p(x + 17, y - height * 2)); line.addQuadCurve(to: s.p(x + 64, y), control: s.p(x + 49, y + height)); x += 64 }; line.addLine(to: s.p(330, 184)); line.closeSubpath()
                s.c.fill(line, with: .color(.paint(hue, alpha))); s.c.stroke(line, with: .color(.paint(0x7fc4d6, 0.3)), lineWidth: 0.9)
            }
            var dice = SceneDice(12); for _ in 0 ..< 60 { let y = dice.next(60...176), r = dice.next(0.3...0.9); s.c.fill(Path(ellipseIn: CGRect(x: dice.next(0...320), y: y, width: r * 2, height: r * 2)), with: .color(.paint(0xcfeaf0, 0.5 * (1 - y / 230)))) }
        },
        // Two waters side by side, one fresh and one salt, and the line between them (25:53).
        "twoSeas": { s in
            s.sky([0x5f9cc0, 0xcfe6e2, 0xffeac0], to: 72); s.sun(236, 36, 8); s.ridge(seed: 23, base: 70, height: 14, rough: 0.4, [0x86a09a, 0x9aa98a])
            s.rect(0, 68, 320, 112, s.down([0x3f9bb0, 0x176a96, 0x0b3f6c], 68, 180))
            var fresh = Path(); fresh.move(to: s.p(0, 68)); fresh.addLine(to: s.p(196, 68)); var y = 68.0, x = 196.0, dice = SceneDice(6), edge: [CGPoint] = [s.p(196, 68)]
            while y < 180 { let ny = y + 8 + (y - 68) * 0.1, nx = 196 - (ny - 68) * 0.5 + dice.next(-1...1) * (3 + (ny - 68) * 0.1); fresh.addQuadCurve(to: s.p(nx, ny), control: s.p((x + nx) / 2 + 7, (y + ny) / 2)); edge.append(s.p(nx, ny)); x = nx; y = ny }
            fresh.addLine(to: s.p(0, 184)); fresh.closeSubpath(); s.c.fill(fresh, with: s.down([0xd9d3a4, 0x9fae84, 0x6d8a6a], 68, 180))
            var foam = Path(); foam.move(to: edge[0]); for index in 1 ..< edge.count { foam.addQuadCurve(to: edge[index], control: CGPoint(x: (edge[index - 1].x + edge[index].x) / 2 + 7, y: (edge[index - 1].y + edge[index].y) / 2)) }
            s.c.stroke(foam, with: .color(.paint(0xffffff, 0.35)), lineWidth: 6); s.c.stroke(foam, with: .color(.paint(0xffffff, 0.9)), lineWidth: 1.8)
            for _ in 0 ..< 130 { let near = dice.next(), at = 70 + 108 * near * near, wide = 3 + near * 18, px = dice.next(0...320); s.line(px, at, px + wide, at, 0xffffff, 0.4 + near * 0.7, dice.next(0.1...0.4)) }
        },
        // A range cut open: what stands above the ground, and the root under it (78:7).
        "mountainRoots": { s in
            s.sky([0x5d93bd, 0xc3dbdc, 0xffeecb], to: 84); s.cloud(18, 30, 90, 0xffffff, 0.8, seed: 3, tall: 0.13); s.cloud(226, 22, 80, 0xffffff, 0.8, seed: 8, tall: 0.13)
            s.rect(0, 84, 320, 96, s.down([0xd9643a, 0xf08a3c, 0xffb75a], 84, 180))
            for index in 0 ..< 9 { let y = 118 + Double(index) * 8; var flow = Path(); flow.move(to: s.p(-4, y)); flow.addCurve(to: s.p(324, y), control1: s.p(100, y + 22 - Double(index) * 2), control2: s.p(220, y + 22 - Double(index) * 2)); s.c.stroke(flow, with: .color(.paint(0xfff0c0, 0.22)), lineWidth: 1.4) }
            let peaks: [(Double, Double)] = [(0, 82), (44, 80), (66, 72), (88, 52), (104, 58), (126, 28), (142, 40), (160, 14), (180, 40), (196, 32), (216, 58), (234, 54), (254, 72), (280, 80), (320, 82)]
            let root: [(Double, Double)] = [(320, 100), (276, 104), (248, 118), (218, 146), (186, 166), (160, 172), (132, 166), (102, 146), (74, 118), (44, 104), (0, 100)]
            s.shape(peaks + root, s.down([0x8d8a94, 0x7b6a60, 0x6a4a38, 0x4a2a22], 14, 172))
            for index in 1 ..< peaks.count where peaks[index].1 > peaks[index - 1].1 { let a = peaks[index - 1], b = peaks[index]; s.shape([a, b, (b.0 - 5, b.1 + 18), (a.0 - 3, a.1 + 24)], .linearGradient(Gradient(colors: [.paint(0xffeccb, 0.4), .paint(0xffeccb, 0)]), startPoint: s.p(a.0, a.1), endPoint: s.p(a.0, a.1 + 34))) }
            for (x, y, w) in [(160.0, 14.0, 13.0), (126, 28, 9), (196, 32, 8), (88, 52, 6)] { s.shape([(x, y), (x + w, y + w * 1.35), (x + w * 0.35, y + w * 1.02), (x - w * 0.1, y + w * 1.45), (x - w * 0.5, y + w), (x - w * 0.9, y + w * 1.25)], .color(.paint(0xffffff, 0.95))) }
            for (index, dip) in [(0, 22.0), (1, 40), (2, 56), (3, 70)] { let y = 92 + Double(index) * 3; var seam = Path(); seam.move(to: s.p(30 + Double(index) * 22, y)); seam.addQuadCurve(to: s.p(290 - Double(index) * 22, y), control: s.p(160, y + dip * 1.7)); s.c.stroke(seam, with: .color(.paint(0xe6b890, 0.28)), lineWidth: 1.6) }
            s.line(0, 83, 44, 81, 0x4f7a3a, 3); s.line(278, 81, 320, 83, 0x4f7a3a, 3)
        },
        // Clouds driven, joined and heaped, and rain coming out from within them (24:43).
        "rainClouds": { s in
            s.sky([0x4c6076, 0x8296a2, 0xd6cba8], to: 136); s.ridge(seed: 26, base: 140, height: 22, rough: 0.5, [0x5a6a58, 0x4a5a44]); s.rect(0, 138, 320, 42, s.down([0x7a8a4a, 0x47602f], 138, 180))
            for (x, y, w, hue, seed) in [(-30.0, 62.0, 240.0, 0x3d4c5e as UInt32, 2), (110, 58, 250, 0x445366, 5), (30, 40, 230, 0x66788a, 8), (120, 28, 150, 0x9fb0bb, 4), (150, 18, 90, 0xd6dee0, 11)] { s.cloud(x, y, w, hue, 0.92, seed: seed, tall: 0.15) }
            var dice = SceneDice(21); for _ in 0 ..< 190 { let x = dice.next(20...300), y = dice.next(76...134), l = dice.next(6...15); s.line(x, y, x - l * 0.22, y + l, 0xdfeaf0, 0.6, dice.next(0.2...0.6)) }
            let bolt: [(Double, Double)] = [(236, 66), (226, 88), (235, 89), (221, 114), (229, 115), (216, 140)]
            s.glow(228, 96, 54, 0xfff3c0, 0.7); s.c.stroke(s.outline(bolt, closed: false), with: .color(.paint(0xfff6d2)), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
            s.reeds(0, 322, 182, 17, 0x6f8f3f, seed: 5, every: 4); s.tree(48, 152, 34, seed: 3)
        },
        // The columns of Karnak, raised in the New Kingdom.
        "temple": { s in
            s.sky([0x5f8fae, 0xe6d6a8, 0xffd692], to: 130); s.sun(162, 84, 11, 0xfff4d2); s.rect(0, 136, 320, 44, s.down([0xe0bb80, 0x9c7344], 136, 180))
            s.shape([(156, 138), (168, 138), (214, 180), (106, 180)], .color(.paint(0xffeac0, 0.6)))
            for (x, w, top) in [(136.0, 9.0, 62.0), (179, 9, 62), (112, 15, 44), (197, 15, 44), (74, 23, 20), (227, 23, 20), (18, 36, -14), (268, 36, -14)] {
                let foot = 138 + (w - 9) * 1.45
                s.shape([(x + w, foot), (x + w * 1.05, foot + 3), (x + w * 2.4, foot + 11), (x + w * 1.6, foot + 11), (x, foot + 1)], .color(.paint(0x4a2f1c, 0.3)))
                s.rect(x, top, w, foot - top, s.across(x < 160 ? [0x7d5a3a, 0xd9ac72, 0xf6d9a2] : [0xf6d9a2, 0xd9ac72, 0x7d5a3a], x, x + w))
                s.shape([(x - w * 0.3, top), (x + w * 1.3, top), (x + w, top + w * 0.75), (x, top + w * 0.75)], s.across(x < 160 ? [0x8a6440, 0xf0cc90] : [0xf0cc90, 0x8a6440], x, x + w))
                s.rect(x - w * 0.3, top - w * 0.3, w * 1.6, w * 0.32, .color(.paint(0xe9c68c)))
                var level = top + w * 1.4; while level < foot - 4 { s.line(x, level, x + w, level, 0x5a3c22, 0.6, 0.45); for k in 0 ..< 3 { s.rect(x + w * (0.18 + Double(k) * 0.24), level + w * 0.16, w * 0.12, w * 0.3, .color(.paint(0x5a3c22, 0.32))) }; level += w * 0.75 }
                s.rect(x - w * 0.12, foot - w * 0.16, w * 1.24, w * 0.2, .color(.paint(0xc79a62)))
            }
            for (x, w) in [(-10.0, 72.0), (258, 72)] { s.rect(x, -4, w, 12, s.down([0xf0d09a, 0xb98c56], -4, 8)) }
        },
        // A garden in flower: the earth, dead, then alive.
        "meadow": { s in
            s.sky([0x6fb0d0, 0xd3ead8, 0xfff0c4], to: 104); s.sun(74, 38, 9); s.cloud(170, 26, 110, 0xffffff, 0.8, seed: 6, tall: 0.12); s.ridge(seed: 17, base: 104, height: 24, rough: 0.35, [0x7fa27a, 0x8fb26a]); s.ridge(seed: 31, base: 122, height: 16, rough: 0.2, [0x7aa24f, 0x5a8a3c])
            s.rect(0, 118, 320, 62, s.down([0x86b04c, 0x3f7030], 118, 180)); for (x, y, h) in [(38.0, 128.0, 40.0), (276, 132, 48), (246, 124, 30)] { s.tree(x, y, h, leaf: 0x3f6f2f, light: 0x93bb55, seed: Int(x)) }
            var dice = SceneDice(33); for _ in 0 ..< 240 { let near = dice.next(), y = 124 + 54 * near * near, x = dice.next(0...320), r = 0.7 + near * 2.4, tall = 3 + near * 9; s.line(x, y + tall, x, y, 0x3a6b2a, 0.5 + near * 0.5, 0.8); let hue: UInt32 = [0xe2574c, 0xf4c542, 0xffffff, 0xb06bd0, 0xf28cb1][Int(dice.next() * 5) % 5]; for k in 0 ..< 5 { let a = Double(k) * 1.2566; s.c.fill(Path(ellipseIn: CGRect(x: x + cos(a) * r * 0.8 - r * 0.6, y: y + sin(a) * r * 0.8 - r * 0.6, width: r * 1.2, height: r * 1.2)), with: .color(.paint(hue, 0.95))) }; s.c.fill(Path(ellipseIn: CGRect(x: x - r * 0.4, y: y - r * 0.4, width: r * 0.8, height: r * 0.8)), with: .color(.paint(0xf7d774))) }
        },
        // The moon in two halves, Hira between them (Sahih al-Bukhari 3868).
        "moonSplit": { s in
            s.sky([0x050a1e, 0x14224c, 0x3c3f70], to: 150); s.stars(230, seed: 52, to: 130); s.glow(160, 74, 130, 0xdfe9ff, 0.4)
            for side in [-1.0, 1.0] {
                var half = s; half.c.translateBy(x: 160 + side * 46, y: 62); half.c.rotate(by: .degrees(side * 11)); half.glow(0, 0, 58, 0xdfe9ff, 0.4)
                var path = Path(); path.addArc(center: s.p(0, 0), radius: 25, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: side < 0); path.closeSubpath()
                half.c.fill(path, with: half.across([0xfffaf0, 0xe6dfcb], -25, 25)); half.c.clip(to: path)
                for (x, y, r) in [(12.0, -9.0, 5.0), (8, 9, 6.5), (17, 4, 3), (5, -17, 3), (14, 17, 3)] { half.c.fill(Path(ellipseIn: CGRect(x: side * x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(.paint(0xb9b4a6, 0.5))) }
            }
            s.ridge(seed: 32, base: 158, height: 40, rough: 0.7, [0x232b56, 0x1a1e3e], light: 0xa6b4e6, strength: 0.3)
            let hill: [(Double, Double)] = [(86, 182), (106, 156), (126, 140), (138, 116), (148, 100), (160, 90), (172, 96), (182, 112), (196, 134), (216, 152), (240, 182)]
            s.shape(hill, s.across([0x151a38, 0x39406e], 86, 240)); s.shape([(160, 90), (172, 96), (182, 112), (196, 134), (216, 152), (240, 182), (196, 182), (172, 132)], .color(.paint(0x8c9ad0, 0.32)))
            s.rect(0, 172, 320, 8, .color(.paint(0x0e1128)))
        },
        // Ctesiphon by the Tigris: the great arch of the Persian kings.
        "ctesiphon": { s in
            s.sky([0x3f5f8c, 0xd99a86, 0xffd39a], to: 122); s.sun(58, 86, 11, 0xfff0c8, glow: 0xff9f5a); s.rect(0, 120, 320, 60, s.down([0xcf9f68, 0xa8794a], 120, 150))
            s.rect(64, 48, 206, 80, s.across([0xf2dcb8, 0xd3ab7c, 0xa67c54], 64, 270))
            for level in 0 ..< 4 { let y = 66 + Double(level) * 20; for x in [70.0, 84, 98, 112, 210, 224, 238, 252] { s.c.fill(s.arch(x, y, 9, 15), with: .color(.paint(0x6a4630, 0.6))) }; s.rect(64, y + 1.6, 60, 1.6, .color(.paint(0xfff0d0, 0.6))); s.rect(208, y + 1.6, 62, 1.6, .color(.paint(0xe6c79a, 0.6))) }
            let hall = s.arch(126, 128, 82, 84, point: 0.24); s.c.fill(hall, with: s.down([0x2c1a1c, 0x5a3626, 0x9c6a44], 44, 128)); s.c.stroke(hall, with: .color(.paint(0xfff0d0)), lineWidth: 2.4)
            s.rect(60, 44, 214, 5, .color(.paint(0xfbe8c8))); for x in stride(from: 62.0, to: 272, by: 8) { s.rect(x, 39.5, 4.6, 5, .color(.paint(0xf2dcb8))) }
            s.water(140, [0xf0b98a, 0x9a6a72, 0x3f3f66], light: 0xffe6b8, under: 58, seed: 9, count: 130); for (x, h) in [(18.0, 54.0), (34, 42), (292, 58), (306, 44)] { s.palm(x, 142, h, lean: x < 160 ? -4 : 5, seed: Int(x)) }
        },
        // The fire that came out of the ground beside Madinah in 654 AH.
        "lavaField": { s in
            s.sky([0x0a0a1a, 0x2a1a30, 0x7a2f2a, 0xe0682f], to: 118); s.stars(90, seed: 71, to: 60); s.cloud(94, 34, 170, 0x2a1a24, 0.85, seed: 5, tall: 0.18); s.glow(172, 92, 110, 0xff8a3c, 0.85)
            s.shape([(74, 126), (120, 104), (148, 86), (158, 82), (186, 82), (198, 88), (222, 104), (268, 126)], s.across([0x1a0f14, 0x3f201c], 74, 268))
            var dice = SceneDice(8); for _ in 0 ..< 70 { let a = dice.next(-2.5 ... -0.64), r = dice.next(8...54); s.line(172 + cos(a) * r * 0.8, 82 + sin(a) * r, 172 + cos(a) * r * 0.86, 82 + sin(a) * (r + 5), 0xffd27a, dice.next(0.6...1.6), 0.9) }
            s.rect(0, 124, 320, 56, s.down([0x2c1718, 0x120a0e], 124, 180))
            for (points, wide) in [([(172.0, 84.0), (164, 104), (178, 122), (148, 142), (120, 182)], 7.0), ([(178, 122), (214, 138), (226, 158), (268, 182)], 5), ([(148, 142), (92, 152), (52, 182)], 4)] { for (extra, hue, alpha) in [(6.0, 0xd9421a as UInt32, 0.5), (2, 0xff8a2c, 0.9), (-1.5, 0xffe08a, 1)] { s.c.stroke(s.outline(points, closed: false), with: .color(.paint(hue, alpha)), style: StrokeStyle(lineWidth: wide + extra, lineCap: .round, lineJoin: .round)) } }
            s.stones(90, seed: 13, from: 128, 0x0c0709, light: 0xb0502c)
        },
        // Towers risen out of the desert.
        "skyline": { s in
            s.sky([0x24305c, 0x8a6a94, 0xf0a07a, 0xffd49a], to: 138); s.sun(96, 116, 12, 0xfff0c8, glow: 0xff9f5a); var dice = SceneDice(18)
            for (index, tower) in [(8.0, 18.0, 56.0), (30, 14, 72), (48, 20, 48), (118, 16, 78), (138, 12, 60), (206, 18, 84), (228, 22, 64), (254, 14, 96), (272, 20, 58), (296, 18, 74)].enumerated() {
                let (x, w, h) = tower; s.rect(x, 140 - h, w, h, s.across([0x4a4470, index.isMultiple(of: 2) ? 0x8f6a88 : 0x6c5a84], x + w, x)); for _ in 0 ..< Int(h / 5) { s.rect(x + 2 + dice.next() * (w - 5), 142 - h + dice.next() * (h - 8), 1.6, 2.2, .color(.paint(0xffe2a0, 0.85))) }
            }
            let mid = 176.0; for (level, half) in [(0.0, 13.0), (26, 10.5), (50, 8), (72, 5.6), (92, 3.4)] { s.rect(mid - half, 140 - level - 28, half * 2, 28, s.across([0xe6b0a0, 0x5a4a7a], mid - half, mid + half)) }; s.shape([(mid - 2, 22), (mid + 2, 22), (mid + 0.4, 2), (mid - 0.4, 2)], .color(.paint(0xd9a8a4)))
            for level in 0 ..< 22 { s.line(mid - 12 + Double(level) * 0.44, 136 - Double(level) * 5, mid + 12 - Double(level) * 0.44, 136 - Double(level) * 5, 0xfff0d0, 0.5, 0.35) }
            s.dune(70, 132, 260, 182, lit: [0xe6ab78, 0xa86f4e], shade: [0x8a5a48, 0x5a3a3a]); s.dune(262, 136, 260, 182, lit: [0xdca070, 0x9a6448], shade: [0x7a4e44, 0x4e3236]); s.tent(120, 170, 26, 0x2a1c22, side: 0x140d12)
        },
        // The walls of Constantinople over the sea.
        "walls": { s in
            s.sky([0x3a6f9a, 0xb9d3d2, 0xffe2b0], to: 118); s.sun(272, 44, 9); s.ridge(seed: 41, base: 104, height: 16, rough: 0.4, [0x7f9490, 0x93a088])
            var dome = Path(); dome.move(to: s.p(120, 74)); dome.addCurve(to: s.p(180, 74), control1: s.p(122, 44), control2: s.p(178, 44)); dome.closeSubpath(); s.c.fill(dome, with: s.across([0xd9c7a4, 0x8a8a90], 120, 180)); s.rect(110, 72, 80, 26, s.across([0xe0c69c, 0xa88a68], 110, 190)); for x in stride(from: 116.0, to: 184, by: 11) { s.c.fill(s.arch(x, 92, 6, 13), with: .color(.paint(0x5a4434, 0.7))) }
            s.masonry(-2, 96, 326, 36, course: 6, [0xd3b48a, 0xc2a077, 0xe0c69c, 0xb39068], joint: 0x4a3626, seed: 7); for index in 0 ..< 27 { s.rect(Double(index) * 12.2 - 2, 91, 7, 6, .color(.paint(0xd3b48a))) }
            for x in [18.0, 92, 166, 240, 302] { s.masonry(x - 12, 74, 25, 62, course: 6, [0xe0c69c, 0xc9a87e, 0xb8946c], joint: 0x4a3626, seed: Int(x)); for k in 0 ..< 3 { s.rect(x - 12 + Double(k) * 9.4, 69, 6, 6, .color(.paint(0xe0c69c))) }; s.c.fill(s.arch(x - 2, 104, 5, 10), with: .color(.paint(0x3a281c, 0.75))); s.shape([(x + 5, 74), (x + 13, 74), (x + 13, 136), (x + 5, 136)], .color(.paint(0x5a4030, 0.28))) }
            s.water(134, [0x5fa3ac, 0x2a6f86, 0x164a66], light: 0xfff0cd, under: 262, seed: 6, count: 120); s.ship(38, 164, 64); s.ship(196, 156, 40)
        },
        // The trench dug before Madinah.
        "trench": { s in
            s.sky([0x2f3f66, 0x9a8696, 0xf0c496], to: 112); s.cloud(20, 24, 170, 0x4a5272, 0.7, seed: 3, tall: 0.12); s.ridge(seed: 28, base: 106, height: 36, rough: 0.8, [0x6d5a6a, 0x8a6f68], light: 0xffd9a8); s.rect(0, 104, 320, 76, s.down([0xd3a572, 0x9a6d44], 104, 180))
            for x in [10.0, 28, 46, 270, 288, 306] { s.palm(x, 114, 34 + x.truncatingRemainder(dividingBy: 14), lean: x < 160 ? -3 : 4, seed: Int(x)) }; for (x, w) in [(70.0, 24.0), (98, 18), (214, 20), (240, 24)] { s.rect(x, 98, w, 14, s.across([0xe0b684, 0xa87c54], x, x + w)); s.rect(x + w * 0.4, 103, w * 0.2, 9, .color(.paint(0x4a2f20))) }
            s.shape([(-4, 134), (110, 124), (214, 126), (324, 138), (324, 162), (214, 144), (110, 142), (-4, 156)], s.down([0x3a2218, 0x6a4630], 124, 160)); s.shape([(-4, 156), (110, 142), (214, 144), (324, 162), (324, 170), (214, 149), (110, 147), (-4, 164)], s.down([0xe6bf8c, 0xb98a5a], 142, 170)); s.shape([(-4, 134), (110, 124), (214, 126), (324, 138), (324, 133), (214, 121), (110, 119), (-4, 128)], .color(.paint(0xe0b684)))
            for (x, y, r) in [(46.0, 126.0, 11.0), (86, 121, 9), (150, 119, 10), (188, 119, 8), (236, 123, 10), (288, 129, 12)] { s.shape([(x - r * 1.5, y + 3), (x - r * 0.5, y - r * 0.5), (x, y - r * 0.8), (x + r * 0.6, y - r * 0.4), (x + r * 1.5, y + 4)], s.down([0xf0cd98, 0xb98a5a], y - r, y + 4)) }
            s.shape([(158, 150), (170, 142), (186, 143), (192, 153), (178, 160), (162, 158)], s.across([0x6a6470, 0xb5aeb0], 158, 192)); s.glow(174, 148, 22, 0xffe6a8, 0.7); s.stones(60, seed: 5, from: 160, 0x6a4a34, light: 0xffe0b4)
        },
        // One straight road, and the paths that leave it on either side.
        "forkRoads": { s in
            s.sky([0x4c7ea6, 0xc7dcd4, 0xffe9bd], to: 92); s.sun(160, 66, 11, 0xfff4d6); s.ridge(seed: 15, base: 92, height: 20, rough: 0.5, [0x8fa09a, 0xa9ad8f]); s.rect(0, 90, 320, 90, s.down([0xb9b078, 0x7a8a4a, 0x55702f], 90, 180))
            for side in [-1.0, 1.0] { for (start, reach, dip) in [(168.0, 190.0, 150.0), (140, 178, 122), (118, 164, 106), (104, 150, 97)] { let w = (start - 88) * 0.16; var path = Path(); path.move(to: s.p(160 + side * (start - 90) * 0.4, start + w)); path.addQuadCurve(to: s.p(160 + side * reach, dip), control: s.p(160 + side * (reach * 0.55), start)); s.c.stroke(path, with: .color(.paint(0xcfae7c, 0.85)), style: StrokeStyle(lineWidth: max(1.4, w * 0.75), lineCap: .round)) } }
            s.shape([(156, 90), (164, 90), (216, 182), (104, 182)], s.down([0xfff3d2, 0xf0d09a], 90, 180)); s.line(156, 90, 104, 182, 0xa88452, 0.8, 0.7); s.line(164, 90, 216, 182, 0xa88452, 0.8, 0.7)
            for (x, y, h) in [(34.0, 122.0, 26.0), (284, 126, 30), (72, 104, 16), (250, 106, 15)] { s.tree(x, y, h, seed: Int(x)) }
        },
        // The barrier of iron and copper between two mountains (18:93-97).
        "barrier": { s in
            s.sky([0x5a4a5a, 0xb98a72, 0xf0c08a], to: 100); s.ridge(seed: 36, base: 104, height: 40, rough: 0.85, [0x8a7070, 0xa88878], light: 0xffd9a8); s.rect(0, 140, 320, 40, s.down([0xa87e58, 0x5f4434], 140, 180))
            for side in [-1.0, 1.0] { let x = { 160 + side * $0 }; s.shape([(x(170), 182), (x(170), 6), (x(140), 2), (x(116), 22), (x(94), 30), (x(78), 56), (x(64), 74), (x(58), 118), (x(66), 150), (x(74), 182)], s.across(side < 0 ? [0x4a3a3e, 0x8a6a5c] : [0x5a4444, 0x2f2430], x(side < 0 ? 170 : 58), x(side < 0 ? 58 : 170))); for f in [(140.0, 8.0, 126.0, 96.0), (110, 30, 92, 120), (84, 58, 78, 140)] { s.line(x(f.0), f.1, x(f.2), f.3, 0x1c1418, 1.4, 0.45) } }
            s.rect(94, 58, 132, 94, s.down([0x8a5a3a, 0x5a4a48, 0x3a3438], 58, 152)); for row in 0 ..< 8 { for col in 0 ..< 9 { let x = 94 + Double(col) * 15 - (row.isMultiple(of: 2) ? 0 : 7.5), y = 58 + Double(row) * 11.8, l = max(x, 94), r = min(x + 14.2, 226); if r > l { s.rect(l, y, r - l, 11, s.down([(row * 3 + col) % 4 == 0 ? 0xb57a4c : 0x7d7074, 0x453c42], y, y + 11), corner: 0.8) } } }
            for x in [108.0, 134, 152, 183, 204] { var run = Path(); run.move(to: s.p(x, 56)); run.addCurve(to: s.p(x + 3, 56 + x.truncatingRemainder(dividingBy: 40) + 44), control1: s.p(x - 4, 80), control2: s.p(x + 6, 90)); s.c.stroke(run, with: .color(.paint(0xe08a4a, 0.9)), style: StrokeStyle(lineWidth: 3, lineCap: .round)) }; s.rect(90, 52, 140, 7, s.down([0xf6b06a, 0xa85f34], 52, 59), corner: 2); s.stones(60, seed: 9, from: 152, 0x4a342a, light: 0xe6b88c)
        },
        // A glass for what is too small to see, on a table by the window.
        "microscope": { s in
            s.rect(0, 0, 320, 180, s.across([0x243548, 0x3a5468], 0, 320)); s.rect(186, 14, 108, 104, s.down([0x9fd0e6, 0xe6f0d8], 14, 118)); s.cloud(196, 46, 60, 0xffffff, 0.8, seed: 3, tall: 0.14); s.tree(270, 122, 48, leaf: 0x4f8038, light: 0x9ec25a, seed: 6); for x in [184.0, 238, 292] { s.rect(x, 12, 4, 108, .color(.paint(0xe9dcc4))) }; for y in [10.0, 64, 117] { s.rect(182, y, 116, 4, .color(.paint(0xe9dcc4))) }
            s.shape([(186, 118), (294, 118), (250, 180), (90, 180)], .color(.paint(0xfff0cd, 0.12))); s.rect(0, 140, 320, 40, s.down([0xa8714a, 0x5a3622], 140, 180))
            s.c.fill(Path(ellipseIn: CGRect(x: 66, y: 146, width: 96, height: 14)), with: .color(.paint(0x1c0f0a, 0.4))); s.rect(74, 140, 72, 11, s.across([0xe6bf6a, 0x8a6024], 74, 146), corner: 4); s.rect(86, 108, 52, 6, s.across([0x3a4450, 0x1c242c], 86, 138), corner: 1.5); s.c.fill(Path(ellipseIn: CGRect(x: 100, y: 121, width: 20, height: 9)), with: s.across([0xeef6f8, 0x8fb0c0], 100, 120)); s.rect(104, 105, 14, 3, .color(.paint(0xbfe6ea)))
            var arm = Path(); arm.move(to: s.p(136, 142)); arm.addCurve(to: s.p(118, 42), control1: s.p(168, 108), control2: s.p(156, 58)); s.c.stroke(arm, with: s.across([0xe6bf6a, 0x9a6c2a], 118, 160), style: StrokeStyle(lineWidth: 9, lineCap: .round))
            var tube = s; tube.c.translateBy(x: 112, y: 64); tube.c.rotate(by: .degrees(-9)); tube.rect(-8, -42, 16, 66, tube.across([0xfff0c0, 0xd9a848, 0x7d5520], -8, 8), corner: 2); tube.rect(-10, -50, 20, 9, tube.across([0x4a5560, 0x1c242c], -10, 10), corner: 2); tube.rect(-5, 24, 10, 14, tube.across([0xe6ecee, 0x7d8a92], -5, 5), corner: 1); s.c.fill(Path(ellipseIn: CGRect(x: 140, y: 100, width: 16, height: 16)), with: s.across([0xfff0c0, 0x9a6c2a], 140, 156))
            s.glow(111, 104, 15, 0xe6fbff, 0.75); for (x, hue) in [(204.0, 0x7fc4b8 as UInt32), (228, 0xd98a7a), (252, 0xe0bd6a)] { s.rect(x, 126, 14, 24, s.across([0xf2fafa, hue], x, x + 14), corner: 2); s.rect(x + 3, 120, 8, 7, .color(.paint(0x8a6a4a)), corner: 1.5) }
        },
        // A glass for what is too far, on a hill at night.
        "telescope": { s in
            s.sky([0x050a20, 0x14245a, 0x4a4a86, 0xb07a8a], to: 160); s.stars(260, seed: 83, to: 150); var dice = SceneDice(5), soft = s.c; soft.addFilter(.blur(radius: 7)); for index in 0 ..< 30 { let t = Double(index) / 29; soft.fill(Path(ellipseIn: CGRect(x: 40 + t * 260 - 18, y: 104 - t * 110 - 13, width: 36, height: 26)), with: .color(.paint(0xaeb8f0, 0.17))) }; for _ in 0 ..< 260 { let t = dice.next(), x = 40 + t * 270 + dice.next(-16...16), y = 104 - t * 112 + dice.next(-13...13); s.c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 0.8, height: 0.8)), with: .color(.paint(0xfff8e8, 0.8))) }
            s.star(232, 34, 2); s.star(62, 40, 1.5); s.ridge(seed: 22, base: 160, height: 28, rough: 0.5, [0x2a2a54, 0x1c1c3a]); s.shape([(0, 180), (0, 160), (70, 146), (130, 142), (200, 150), (320, 172), (320, 180)], s.down([0x1a1c34, 0x0c0d1c], 142, 180))
            for x in [96.0, 118, 140] { s.line(118, 110, x, 146, 0xb98a4c, 3); s.line(118.8, 110, x + 0.8, 146, 0x5a3c1c, 1) }; var tube = s; tube.c.translateBy(x: 118, y: 106); tube.c.rotate(by: .degrees(-34)); tube.rect(-34, -5, 40, 10, tube.down([0xffe6a8, 0xc08a3a, 0x6a4416], -5, 5), corner: 1.5); tube.rect(4, -7, 42, 14, tube.down([0xfff0c0, 0xd09a44, 0x7a4e1a], -7, 7), corner: 1.5); tube.rect(44, -8.4, 5, 16.8, tube.down([0xfff6da, 0x9a6a2a], -8, 8), corner: 1); tube.rect(-40, -3, 7, 6, tube.down([0x8a94a0, 0x2a323a], -3, 3), corner: 1); s.c.fill(Path(ellipseIn: CGRect(x: 113, y: 103, width: 10, height: 10)), with: .color(.paint(0xe6bf6a)))
        },
        // A last light on the horizon: for what he told of and has not come.
        "lastLight": { s in
            s.sky([0x10142e, 0x3a2a56, 0x8a4058, 0xe0703c, 0xffb45a], to: 138); s.stars(110, seed: 91, to: 70, bright: 0.8); s.glow(160, 140, 150, 0xffc06a, 0.7); s.sun(160, 138, 17, 0xfff0c4, glow: 0xff8a3c)
            for (x, y, w, seed) in [(-20.0, 66.0, 170.0, 3), (150, 54, 200, 6), (60, 90, 190, 9)] { s.cloud(x, y, w, 0x4a2a4a, 0.55, seed: seed, tall: 0.06) }
            s.rect(0, 136, 320, 44, s.down([0x3a2036, 0x140c1c], 136, 180)); s.ridge(seed: 29, base: 141, height: 9, rough: 0.5, [0x2c1a30, 0x20142a]); s.dune(66, 146, 260, 184, lit: [0x7a3f44, 0x2f1c2c], shade: [0x24162a, 0x120b18]); s.dune(270, 148, 260, 184, lit: [0x6a363e, 0x281828], shade: [0x1e1224, 0x100a16])
        },
        // The clear sky after rain, over dry ground: a prayer answered.
        "rainMercy": { s in
            s.sky([0x5a86a6, 0xb9d6d8, 0xf6eac4], to: 120); s.cloud(-20, 34, 190, 0x7d92a2, 0.9, seed: 4, tall: 0.16); s.cloud(30, 22, 150, 0xdfe8ea, 0.9, seed: 9, tall: 0.14)
            for (index, hue) in [0xd9604a as UInt32, 0xf0a04a, 0xf6dc6a, 0x7fb86a, 0x5a9ac0, 0x7a6ab0].enumerated() { var bow = Path(); bow.addArc(center: s.p(196, 134), radius: 88 - Double(index) * 2.8, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false); s.c.stroke(bow, with: .color(.paint(hue, 0.42)), lineWidth: 2.9) }
            var dice = SceneDice(3); for _ in 0 ..< 120 { let x = dice.next(0...170), y = dice.next(62...124), l = dice.next(6...13); s.line(x, y, x - 2, y + l, 0xeaf4f6, 0.6, 0.45) }
            s.ridge(seed: 18, base: 126, height: 26, rough: 0.55, [0x93887a, 0xa79a74], light: 0xfff0cd); s.rect(0, 122, 320, 58, s.down([0xc9a874, 0x7d8a4a], 122, 180)); for (x, y, w) in [(60.0, 150.0, 90.0), (190, 162, 110), (150, 138, 50)] { s.c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: w, height: w * 0.14)), with: s.down([0xdff0f2, 0x7fb0c0], y, y + w * 0.14)) }; for (x, h) in [(24.0, 50.0), (298, 56)] { s.palm(x, 146, h, seed: Int(x)) }; s.reeds(0, 322, 182, 13, 0x6f8f3f, seed: 7, every: 5)
        },
        // Food for one, and it fed them all: loaves, dates and a pot on a mat.
        "spread": { s in
            s.rect(0, 0, 320, 180, s.down([0x3a2a22, 0x6a4a34], 0, 90)); s.glow(250, 30, 130, 0xffc873, 0.55); s.masonry(0, 0, 320, 78, course: 13, [0xa67c56, 0x97704c, 0xb58a62], joint: 0x3a2416, seed: 4); s.rect(0, 0, 320, 78, .color(.paint(0x1c100a, 0.35))); s.glow(250, 34, 110, 0xffd08a, 0.7); s.rect(0, 78, 320, 102, s.down([0x8a6242, 0xb58a5c], 78, 180))
            s.shape([(56, 96), (264, 96), (306, 176), (14, 176)], s.down([0xd9b87a, 0xb98f54], 96, 176)); for index in 0 ..< 12 { let t = Double(index) / 11, y = 96 + 80 * t; s.line(56 - 42 * t, y, 264 + 42 * t, y, 0x7d5a30, 0.8, 0.5) }; for index in 0 ..< 15 { let t = Double(index) / 14; s.line(56 + 208 * t, 96, 14 + 292 * t, 176, 0x7d5a30, 0.6, 0.35) }
            for (x, y, r) in [(74.0, 124.0, 21.0), (100, 130, 21), (80, 118, 19), (112, 121, 18)] { s.c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r * 0.32, width: r * 2, height: r * 0.86)), with: .color(.paint(0x4a2c18, 0.4))); s.c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r * 0.42, width: r * 2, height: r * 0.8)), with: s.down([0xf0c98a, 0xb57a3c], y - r * 0.4, y + r * 0.4)); for k in 0 ..< 5 { s.c.fill(Path(ellipseIn: CGRect(x: x - r * 0.6 + Double(k) * r * 0.26, y: y - r * (k % 2 == 0 ? 0.14 : 0), width: 2.6, height: 1.6)), with: .color(.paint(0x7a4a20, 0.6))) } }
            s.c.fill(Path(ellipseIn: CGRect(x: 142, y: 146, width: 70, height: 13)), with: .color(.paint(0x3a2010, 0.4))); var pot = Path(); pot.move(to: s.p(154, 104)); pot.addCurve(to: s.p(158, 152), control1: s.p(130, 118), control2: s.p(138, 148)); pot.addLine(to: s.p(196, 152)); pot.addCurve(to: s.p(200, 104), control1: s.p(216, 148), control2: s.p(224, 118)); pot.closeSubpath(); s.c.fill(pot, with: s.across([0x4a3630, 0x8a6452, 0x2c1e1c], 138, 216)); s.c.fill(Path(ellipseIn: CGRect(x: 151, y: 98, width: 52, height: 12)), with: .color(.paint(0x2a1814))); s.c.fill(Path(ellipseIn: CGRect(x: 155, y: 100, width: 44, height: 9)), with: s.down([0xd99a54, 0x9a5a2a], 100, 109))
            for (x, sway) in [(166.0, 6.0), (178, -6), (190, 5)] { var steam = Path(); steam.move(to: s.p(x, 98)); steam.addCurve(to: s.p(x + sway, 52), control1: s.p(x + sway * 2, 84), control2: s.p(x - sway * 2, 68)); s.c.stroke(steam, with: .color(.paint(0xfff0dc, 0.28)), style: StrokeStyle(lineWidth: 3.4, lineCap: .round)) }
            s.shape([(226, 142), (284, 142), (274, 158), (238, 158)], s.across([0xc78a50, 0x7a4a28], 226, 284)); var dice = SceneDice(6); for _ in 0 ..< 46 { let a = dice.next(-1...1), x = 255 + a * 24, y = 142 - dice.next() * 12 * (1 - a * a); s.c.fill(Path(ellipseIn: CGRect(x: x - 3.4, y: y - 2, width: 6.8, height: 4.4)), with: .color(.paint(dice.next() > 0.5 ? 0x6a2c14 : 0x9a4a20))); s.line(x - 1.6, y - 0.8, x + 1, y - 1, 0xf0c090, 0.6, 0.6) }
        },
        // The desert by night, and the whole sky over it.
        "nightSky": { s in
            s.sky([0x040818, 0x0c1a44, 0x26386e, 0x5a5488], to: 146); s.stars(320, seed: 61, to: 144); var dice = SceneDice(15), soft = s.c; soft.addFilter(.blur(radius: 8)); for index in 0 ..< 34 { let t = Double(index) / 33; soft.fill(Path(ellipseIn: CGRect(x: -10 + t * 300 - 20, y: 20 + t * 74 - 13, width: 40, height: 26)), with: .color(.paint(0xaab6f0, 0.15))) }; for _ in 0 ..< 320 { let t = dice.next(), x = -10 + t * 310 + dice.next(-14...14), y = 20 + t * 76 + dice.next(-15...15); s.c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 0.8, height: 0.8)), with: .color(.paint(0xfff8e8, 0.75))) }
            s.star(236, 30, 2); s.star(70, 92, 1.6, 0xffd9b0); s.star(292, 74, 1.4); s.ridge(seed: 27, base: 146, height: 22, rough: 0.5, [0x2a2c56, 0x20213f], light: 0x8f9ad0, strength: 0.2); s.dune(84, 138, 300, 184, lit: [0x3f4270, 0x1e2042], shade: [0x1a1b38, 0x0e0f22]); s.dune(262, 146, 280, 184, lit: [0x383a66, 0x1a1c3a], shade: [0x161730, 0x0c0d1e]); for (x, h) in [(288.0, 46.0), (304, 36)] { s.palm(x, 162, h, lean: 5, trunk: 0x14142a, leaf: 0x181c34, light: 0x2a3258, seed: Int(x)) }
        },
        // A well in the open, by starlight.
        "nightWell": { s in
            s.sky([0x050a1e, 0x122250, 0x34406e, 0x6a5a7e], to: 136); s.stars(260, seed: 38, to: 130); s.star(96, 40, 1.8); s.star(250, 58, 1.5); s.ridge(seed: 21, base: 136, height: 28, rough: 0.6, [0x2c3058, 0x26284a], light: 0x9aa4d6, strength: 0.2); s.rect(0, 132, 320, 48, s.down([0x4a4262, 0x211c34], 132, 180)); s.stones(70, seed: 16, from: 138, 0x1a1730, light: 0x8f86b0); for (x, h) in [(34.0, 52.0), (54, 42), (282, 56)] { s.palm(x, 142, h, lean: x < 160 ? -5 : 5, trunk: 0x1a1628, leaf: 0x1c2a34, light: 0x34504e, seed: Int(x)) }
            s.c.fill(Path(ellipseIn: CGRect(x: 118, y: 158, width: 84, height: 15)), with: .color(.paint(0x0c0a18, 0.45))); s.masonry(126, 138, 68, 27, course: 6.6, [0x6f647e, 0x5c526c, 0x7f7490, 0x4d455e], joint: 0x17142a); s.c.fill(Path(ellipseIn: CGRect(x: 124, y: 130, width: 72, height: 16)), with: .color(.paint(0x8f84a2))); s.c.fill(Path(ellipseIn: CGRect(x: 131, y: 132.5, width: 58, height: 11)), with: s.down([0x05060f, 0x1c2444], 132, 144)); s.line(134, 140, 138, 104, 0x2a2030, 2.4); s.line(186, 140, 182, 104, 0x2a2030, 2.4); s.line(133, 106, 187, 106, 0x3a2c3c, 2.8); s.line(160, 106, 160, 138, 0xb0a4b8, 0.9)
        },
        // Makkah as it was: the House among low stone houses, and the hills close round it.
        "oldMakkah": { s in
            s.sky([0x243a66, 0x8a7a98, 0xf0b48c, 0xffdcae], to: 120); s.sun(262, 92, 9, 0xfff0c8, glow: 0xffa35a); s.ridge(seed: 32, base: 116, height: 62, rough: 0.85, [0x6a5262, 0x8f6e66], light: 0xffd0a0); s.ridge(seed: 9, base: 124, height: 34, rough: 0.8, [0x5c4550, 0x7d5e56], light: 0xffc08a); s.rect(0, 118, 320, 62, s.down([0xd6a878, 0x936844], 118, 180))
            var dice = SceneDice(26); for (row, y, w) in [(0, 118.0, 20.0), (1, 128, 26)] { var x = -6.0 + Double(row) * 9; while x < 326 { let wide = w * dice.next(0.8...1.25), tall = wide * dice.next(0.5...0.8); if !(x + wide > 96 && x < 224) { s.rect(x, y - tall, wide, tall, s.across([0xb58a68, 0x7d5a48], x + wide, x)); s.rect(x, y - tall, wide, 1.4, .color(.paint(0xe0b890, 0.8))); s.rect(x + wide * 0.4, y - tall * 0.5, wide * 0.18, tall * 0.5, .color(.paint(0x3a2620))) }; x += wide + dice.next(1...5) } }
            s.c.fill(Path(ellipseIn: CGRect(x: 108, y: 146, width: 108, height: 15)), with: .color(.paint(0x3a2418, 0.35))); let left = 122.0, mid = 170.0, right = 202.0
            // Under its cloth, on a footing of stone, its door raised as Quraysh had raised it (Sahih al-Bukhari 1584).
            s.shape([(left, 150), (mid, 155), (mid, 102), (left, 99)], s.across([0x17130f, 0x2f2822], left, mid)); s.shape([(mid, 155), (right, 149), (right, 98), (mid, 102)], s.across([0x453a30, 0x2a231d], mid, right)); s.shape([(left, 99), (mid, 102), (right, 98), (154, 95.6)], .color(.paint(0x5a4c3f)))
            for fold in 1 ..< 9 { let t = Double(fold) / 9; s.line(left + 48 * t, 100 + 3 * t, left + 48 * t + 0.8, 145 + 5 * t, 0x5a4c40, 0.7, 0.3) }; for fold in 1 ..< 6 { let t = Double(fold) / 6; s.line(mid + 32 * t, 102 - 4 * t, mid + 32 * t, 150 - 6 * t, 0x15110d, 0.7, 0.35) }
            s.shape([(left - 1, 151), (mid, 156.4), (mid, 150), (left - 1, 145)], s.across([0x7d6450, 0xa88a6c], left, mid)); s.shape([(mid, 156.4), (right + 1, 150), (right + 1, 144), (mid, 150)], s.across([0xd0ac86, 0x9a7c60], mid, right)); s.shape([(179, 140), (190, 138), (190, 117), (179, 118.6)], s.down([0xa8784a, 0x6a4426], 117, 140))
            s.stones(80, seed: 14, from: 150, 0x6a4a34, light: 0xffdcae)
        },
        // A bare red mountain, and the palms of the valley below it.
        "bareMountain": { s in
            s.sky([0x4f86ae, 0xbfd8d4, 0xffe9c4], to: 116); s.sun(48, 36, 9); s.cloud(206, 26, 90, 0xffffff, 0.7, seed: 7, tall: 0.12); s.ridge(seed: 41, base: 118, height: 26, rough: 0.6, [0x9a8a8c, 0xb59c8c]); s.ridge(seed: 7, base: 142, height: 98, rough: 0.8, [0xa85f48, 0x8a4a3a, 0x7a4636], light: 0xf0b088, from: false, strength: 0.42); s.rect(0, 138, 320, 42, s.down([0xd9b184, 0xa07848], 138, 180)); for (x, h) in [(18.0, 34.0), (32, 28), (46, 36), (252, 34), (268, 42), (284, 32), (302, 40)] { s.palm(x, 150 + x.truncatingRemainder(dividingBy: 7), h, lean: x < 160 ? -3 : 3, seed: Int(x)) }; s.stones(110, seed: 31, from: 142, 0x7d5238, light: 0xffdcb4)
        },
        // A valley of thorn trees at midday, a sword hung on a branch.
        "acaciaValley": { s in
            s.sky([0x4f90b8, 0xc9e0d6, 0xffedc4], to: 104); s.sun(74, 28, 9); s.ridge(seed: 20, base: 106, height: 46, rough: 0.8, [0xa07c66, 0xc79f78], light: 0xfff0cd); s.rect(0, 104, 320, 76, s.down([0xe0bd86, 0xa67c4c], 104, 180)); for (x, y, h) in [(36.0, 118.0, 26.0), (92, 114, 20), (284, 120, 30)] { s.tree(x, y, h, leaf: 0x6a7a3a, light: 0xa9b060, seed: Int(x)) }
            s.c.fill(Path(ellipseIn: CGRect(x: 118, y: 150, width: 150, height: 18)), with: .color(.paint(0x4a3420, 0.4))); var trunk = Path(); trunk.move(to: s.p(184, 160)); trunk.addCurve(to: s.p(192, 82), control1: s.p(194, 132), control2: s.p(178, 108)); s.c.stroke(trunk, with: s.across([0x8a6040, 0x4a3020], 182, 198), style: StrokeStyle(lineWidth: 10, lineCap: .round)); for (x, y) in [(132.0, 58.0), (166, 46), (222, 46), (252, 60)] { var limb = Path(); limb.move(to: s.p(190, 96)); limb.addQuadCurve(to: s.p(x, y), control: s.p(190 + (x - 190) * 0.3, y + 14)); s.c.stroke(limb, with: .color(.paint(0x5a3c26)), style: StrokeStyle(lineWidth: 3.6, lineCap: .round)) }
            var dice = SceneDice(7); for index in 0 ..< 230 { let a = dice.next(-1...1), x = 192 + a * 78, y = 52 - (1 - a * a) * 16 + dice.next(-8...10), r = dice.next(3...7); s.c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r * 0.5, width: r * 2, height: r)), with: .color(.paint(index % 3 == 0 ? 0xa9b85a : index % 3 == 1 ? 0x75893f : 0x55692f, 0.9))) }
            s.line(152, 66, 152, 80, 0x4a2c18, 1.2); var sword = s; sword.c.translateBy(x: 152, y: 80); sword.c.rotate(by: .degrees(7)); sword.rect(-2.4, 8, 4.8, 48, sword.across([0x8a4a2c, 0x3f2014], -2.4, 2.4), corner: 2); sword.rect(-8, 6, 16, 3, .color(.paint(0xe6bf62)), corner: 1); sword.rect(-1.6, -3, 3.2, 9, .color(.paint(0x2c1a14)), corner: 1); sword.c.fill(Path(ellipseIn: CGRect(x: -2.6, y: -6.4, width: 5.2, height: 5)), with: .color(.paint(0xe6bf62))); sword.rect(-3, 50, 6, 6, .color(.paint(0xe6bf62)), corner: 2); s.stones(80, seed: 23, from: 124, 0x7d5c3c, light: 0xfff0cd)
        },
    ]
}
#endif
