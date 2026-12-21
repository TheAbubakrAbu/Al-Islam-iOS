import SwiftUI

#if os(iOS)
// The second book of scenes: the later prophets, the holy places, and the things worship and learning are
// made of. Painted with `ScenePainter`, by the rules at the top of SceneKit2D.swift.

extension ArticleScenes {
    static let places: [String: Paint] = [
        // Musa: the chest on the river (20:39).
        "nile": { s in
            s.sky([0x6fa3bd, 0xd6e4cf, 0xffe2a8], to: 96); s.sun(246, 50, 10)
            s.shape([(34, 92), (72, 48), (110, 92)], s.across([0xb58d5c, 0xe6c48a], 34, 110)); s.shape([(72, 48), (110, 92), (84, 92)], .color(.paint(0x9c7446, 0.8)))
            s.shape([(96, 92), (122, 62), (148, 92)], s.across([0xb58d5c, 0xe6c48a], 96, 148)); s.shape([(122, 62), (148, 92), (130, 92)], .color(.paint(0x9c7446, 0.8)))
            s.ridge(seed: 4, base: 96, height: 9, rough: 0.1, [0xc9a56a, 0x8f9a4e]); s.palm(190, 98, 40, lean: 4, seed: 3); s.palm(206, 98, 32, lean: 7, seed: 5); s.palm(18, 98, 44, lean: -5, seed: 7)
            s.water(96, [0x9fc7b8, 0x4a8a8c, 0x235a66], light: 0xffeec2, under: 246, seed: 3, count: 130)
            s.c.fill(Path(ellipseIn: CGRect(x: 120, y: 140, width: 74, height: 10)), with: .color(.paint(0x0f3a44, 0.4)))
            s.shape([(126, 126), (188, 126), (182, 146), (132, 146)], s.down([0xa5713f, 0x5e3a1e], 126, 146)); s.shape([(124, 126), (134, 117), (180, 117), (190, 126)], s.down([0xc48d55, 0x94643a], 117, 126))
            for x in [142.0, 157, 172] { s.line(x, 118, x, 146, 0x3a2212, 1.2, 0.6) }; s.line(124, 126, 190, 126, 0x3a2212, 1.2)
            s.reeds(-4, 96, 180, 62, 0x47702f, seed: 6, every: 3.4); s.reeds(226, 324, 180, 70, 0x3f6a2c, seed: 8, every: 3.2); s.reeds(96, 226, 184, 22, 0x568238, seed: 2, every: 5)
        },
        // Musa: the fire seen on the side of the mountain (28:29).
        "mountainFire": { s in
            s.sky([0x060a1c, 0x16204a, 0x42406e], to: 130); s.stars(210, seed: 61, to: 124)
            s.ridge(seed: 34, base: 128, height: 34, rough: 0.8, [0x232850, 0x1b1e3e], light: 0x6f78b0, strength: 0.25)
            let peak: [(Double, Double)] = [(40, 156), (70, 128), (92, 118), (112, 88), (130, 74), (146, 46), (160, 34), (172, 42), (186, 62), (206, 78), (220, 102), (246, 122), (276, 156)]
            s.shape(peak, s.across([0x161935, 0x3a3560], 40, 276)); s.shape([(160, 34), (172, 42), (186, 62), (206, 78), (220, 102), (246, 122), (276, 156), (204, 156), (180, 112), (168, 74)], .color(.paint(0x5a4a74, 0.65)))
            for f in [[146.0, 46, 128, 104], [112, 88, 104, 140], [186, 62, 194, 120], [220, 102, 226, 146]] { s.line(f[0], f[1], f[2], f[3], 0x0c0e22, 1.4, 0.6) }
            s.glow(196, 104, 62, 0xffa347, 0.85); s.glow(196, 104, 20, 0xffe6a8, 0.95); s.star(196, 104, 2.4, 0xffe2a0)
            s.rect(0, 152, 320, 28, s.down([0x2a2444, 0x0e0d1c], 152, 180)); s.stones(50, seed: 24, from: 156, 0x0c0b18, light: 0x7a6a94)
            s.tent(26, 168, 34, 0x14111f, side: 0x0a0812)
        },
        // Musa: the sea parted, each side like a great mountain (26:63).
        "seaParted": { s in
            s.sky([0x24334f, 0x7c8ba0, 0xf0cf9c], to: 120); for (x, y, w, seed) in [(-20.0, 26.0, 150.0, 3), (190, 24, 170, 6)] { s.cloud(x, y, w, 0x3b4a63, 0.7, seed: seed, tall: 0.15) }
            s.glow(160, 84, 90, 0xffe6b0, 0.85); s.ridge(seed: 8, base: 92, height: 9, rough: 0.4, [0xc9a27a, 0xb98f63])
            s.shape([(140, 90), (180, 90), (262, 180), (58, 180)], s.down([0xf0d3a0, 0xc79a62, 0x9a6f42], 90, 180))
            var dice = SceneDice(4); for _ in 0 ..< 70 { let t = dice.next(), y = 94 + 84 * t * t, half = 18 + 84 * t * t, x = 160 + dice.next(-1...1) * half; s.line(x, y, x + 2 + 8 * t, y, 0x7d5a36, 0.5 + t, 0.45) }
            for side in [-1.0, 1.0] {
                let wall: [(Double, Double)] = [(160 + side * 20, 90.0), (160 + side * 22, 72), (160 + side * 60, 48), (160 + side * 110, 26), (160 + side * 170, 10), (160 + side * 170, 180), (160 + side * 102, 180)]
                s.shape(wall, .linearGradient(Gradient(colors: [.paint(0xbfe0de), .paint(0x3f8fa0), .paint(0x16506a), .paint(0x0c3550)]), startPoint: s.p(160 + side * 18, 90), endPoint: s.p(160 + side * 165, 120)))
                var water = s; water.c.clip(to: s.outline(wall))
                for index in 0 ..< 26 {
                    let t = Double(index) / 25; var fall = Path(); fall.move(to: s.p(160 + side * (24 + 150 * t), 66 - 62 * t)); fall.addQuadCurve(to: s.p(160 + side * (21 + 84 * t), 92 + 90 * t), control: s.p(160 + side * (15 + 98 * t), 70 + 18 * t))
                    water.c.stroke(fall, with: .color(.paint(index.isMultiple(of: 3) ? 0xffffff : 0x8fd0d6, 0.32)), lineWidth: 0.8 + t * 1.8)
                }
                var crest = Path(); crest.move(to: s.p(160 + side * 22, 72)); for (x, y) in [(60.0, 48.0), (110, 26), (170, 10)] { crest.addLine(to: s.p(160 + side * x, y)) }
                s.c.stroke(crest, with: .color(.paint(0xf2fbfa, 0.9)), style: StrokeStyle(lineWidth: 3.4, lineCap: .round, lineJoin: .round))
                for _ in 0 ..< 60 { let t = dice.next(), r = dice.next(0.6...2.2); s.c.fill(Path(ellipseIn: CGRect(x: 160 + side * (22 + 148 * t) - r, y: 72 - 62 * t - dice.next(-3...9), width: r * 2, height: r * 2)), with: .color(.paint(0xffffff, dice.next(0.3...0.85)))) }
                var foot = Path(); foot.move(to: s.p(160 + side * 20, 91)); foot.addLine(to: s.p(160 + side * 102, 181)); s.c.stroke(foot, with: .color(.paint(0xf2fbfa, 0.8)), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
            }
        },
        // The wilderness: twelve springs from one rock, a spring for each tribe, under the shade of cloud (2:57, 2:60).
        "twelveSprings": { s in
            s.sky([0x6f94b4, 0xcfd8cd, 0xf7dfb0], to: 120); for (x, y, w, seed) in [(20.0, 30.0, 130.0, 2), (120, 22, 160, 5), (226, 34, 110, 9)] { s.cloud(x, y, w, 0xffffff, 0.75, seed: seed, tall: 0.16) }
            s.ridge(seed: 20, base: 110, height: 40, rough: 0.8, [0xa88b74, 0xc19f78], light: 0xfff0cd); s.rect(0, 108, 320, 72, s.down([0xd9b179, 0xa67c49], 108, 180))
            for index in 0 ..< 12 {
                let t = (Double(index) + 0.5) / 12, a = t * .pi, x = 160 - cos(a) * 60, end = 160 - cos(a) * 190, low = 128 + sin(a) * 8
                var run = Path(); run.move(to: s.p(x - 2, low)); run.addQuadCurve(to: s.p(end - 7, 182), control: s.p((x + end) / 2 - 3, low + 14)); run.addLine(to: s.p(end + 7, 182)); run.addQuadCurve(to: s.p(x + 2, low), control: s.p((x + end) / 2 + 3, low + 14)); run.closeSubpath()
                s.c.fill(run, with: s.down([0xd9f0ee, 0x4a97a8], 126, 182))
            }
            s.shape([(92, 134), (100, 96), (122, 72), (152, 60), (188, 66), (214, 90), (228, 134), (194, 142), (128, 142)], s.across([0x6b5142, 0xb08a66, 0xe0bd8f], 92, 228)); s.shape([(152, 60), (188, 66), (214, 90), (228, 134), (194, 142), (176, 100)], .color(.paint(0xf0d2a4, 0.4)))
            for index in 0 ..< 12 { let t = (Double(index) + 0.5) / 12, a = t * .pi, x = 160 - cos(a) * 60, low = 128 + sin(a) * 8; s.line(x, low - 24, x, low + 1, 0xe9f8f6, 2.4, 0.95); s.glow(x, low, 6, 0xffffff, 0.7) }
        },
        // Al-Khidr: the poor men's ship with its plank gone, and the wall made straight (18:71-82).
        "shipAndWall": { s in
            s.sky([0x4c7d9c, 0xbcd8d2, 0xffe6b4], to: 104); s.sun(52, 44, 9)
            s.ridge(seed: 23, base: 100, height: 15, rough: 0.3, [0x93a6a6, 0xa9ad94]); s.water(98, [0x8fc4c6, 0x3f8697, 0x1f5a70], light: 0xffffff, under: 52, seed: 7, count: 110)
            s.ship(26, 128, 118, wood: [0x9a683c, 0x532f18]); s.shape([(100, 118), (118, 116), (116, 126), (102, 127)], .color(.paint(0x160d08))); s.line(104, 119, 113, 125, 0xb98a5a, 1); s.line(112, 118, 105, 126, 0xb98a5a, 1)
            s.shape([(184, 180), (196, 132), (232, 116), (320, 110), (320, 180)], s.down([0xd6b27c, 0x9b7343], 110, 180))
            s.masonry(214, 78, 82, 58, course: 7.2, [0xc9a67e, 0xb38f69, 0xd8ba92, 0xa27f5b], joint: 0x4a3320); s.shape([(214, 78), (222, 73), (304, 73), (296, 78)], .color(.paint(0xe8d1ad))); s.shape([(296, 78), (304, 73), (304, 130), (296, 136)], .color(.paint(0x7d5f42)))
            s.shape([(236, 158), (266, 158), (264, 170), (238, 170)], s.down([0x7a4a24, 0x3f2411], 158, 170)); s.shape([(238, 156), (264, 156), (260, 150), (242, 150)], s.down([0xf7dc8f, 0xc08a2e], 150, 157)); s.glow(251, 154, 18, 0xffe39a, 0.8)
            for x in [204.0, 306] { s.palm(x, 142, 52, lean: x < 250 ? -6 : 5, seed: Int(x)) }
        },
        // Dawud: the coat of mail, its rings measured (34:10-11).
        "mail": { s in
            s.sky([0x1c1a24, 0x3a2f34, 0x6b4a3a]); s.glow(70, 96, 170, 0xff9a3c, 0.4)
            s.ridge(seed: 30, base: 96, height: 46, rough: 0.8, [0x3a3038, 0x2a232a], light: 0xc98a5a, from: false, strength: 0.25)
            s.rect(0, 118, 320, 62, s.down([0x4a3428, 0x1f1512], 118, 180))
            s.line(160, 18, 160, 172, 0x5a3a22, 5); s.line(92, 50, 228, 50, 0x6b4628, 5); s.line(132, 174, 188, 174, 0x4a2e1a, 5)
            var coat = Path(); coat.move(to: s.p(142, 38)); coat.addQuadCurve(to: s.p(178, 38), control: s.p(160, 58)); coat.addQuadCurve(to: s.p(236, 54), control: s.p(206, 40)); coat.addLine(to: s.p(240, 104)); coat.addQuadCurve(to: s.p(216, 106), control: s.p(228, 110)); coat.addLine(to: s.p(204, 78)); coat.addLine(to: s.p(222, 164)); coat.addQuadCurve(to: s.p(166, 168), control: s.p(194, 172)); coat.addLine(to: s.p(160, 128)); coat.addLine(to: s.p(154, 168)); coat.addQuadCurve(to: s.p(98, 164), control: s.p(126, 172)); coat.addLine(to: s.p(116, 78)); coat.addLine(to: s.p(104, 106)); coat.addQuadCurve(to: s.p(80, 104), control: s.p(92, 110)); coat.addLine(to: s.p(84, 54)); coat.addQuadCurve(to: s.p(142, 38), control: s.p(114, 40)); coat.closeSubpath()
            s.c.fill(coat, with: s.across([0x24272c, 0x4a4f56, 0x2b2e34], 80, 240)); var inside = s; inside.c.clip(to: coat)
            for row in 0 ..< 34 { for column in 0 ..< 42 {
                let x = 76 + Double(column) * 4.2 + (row.isMultiple(of: 2) ? 0 : 2.1), y = 34 + Double(row) * 4.2, shine = pow(max(0, 1 - abs(x - 134) / 90), 1.4)
                inside.c.stroke(Path(ellipseIn: CGRect(x: x, y: y, width: 4.7, height: 4.7)), with: .color(.paint(0xd6d2cc, 0.3 + 0.6 * shine)), lineWidth: 0.95)
            } }
            for x in [104.0, 128, 192, 212] { var fold = Path(); fold.move(to: s.p(x, 76)); fold.addQuadCurve(to: s.p(x + (x < 160 ? -6 : 6), 168), control: s.p(x + 3, 120)); inside.c.stroke(fold, with: .color(.paint(0x0c0d10, 0.32)), lineWidth: 6) }
            // The anvil: a waist between a broad face and a broad foot, its horn to the left.
            s.shape([(10, 142), (30, 138), (72, 138), (72, 148), (56, 151), (52, 160), (62, 170), (62, 174), (22, 174), (22, 170), (32, 160), (28, 150)], s.down([0x9aa1a8, 0x3a3f46], 138, 174)); s.line(28, 139, 72, 139, 0xe6e8ea, 1, 0.8)
            var dice = SceneDice(8); for _ in 0 ..< 34 { let x = 50 + dice.next(-1...1) * 30, y = 134 - dice.next(0...52); s.c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.4, height: 1.4)), with: .color(.paint(0xffc56a, dice.next(0.4...1)))) }
        },
        // Sulayman: the palace floored with clear glass, with water under it (27:44).
        "glassHall": { s in
            s.rect(0, 0, 320, 180, s.down([0x2d2447, 0x6b4c74, 0xd99a7a], 0, 120)); s.glow(160, 78, 120, 0xffe0a8, 0.75)
            s.c.fill(s.arch(124, 112, 72, 84), with: s.down([0x5f86ad, 0xf6d9a4], 28, 112)); var view = s; view.c.clip(to: s.arch(124, 112, 72, 84)); view.sun(160, 84, 8); view.ridge(seed: 5, base: 108, height: 16, rough: 0.6, [0x7f6f86, 0x9a7f7a])
            for (depth, spread) in [(0.55, 44.0), (0.78, 78.0), (1.1, 126.0)] {
                for side in [-1.0, 1.0] {
                    let x = 160 + side * spread, w = 9 * depth, foot = 98 + 30 * depth, top = 40 - 30 * depth
                    s.rect(x - w / 2, top, w, foot - top, s.across([0x7a5a4c, 0xf3d7ae, 0x8d6650], x - w / 2, x + w / 2)); s.rect(x - w * 0.85, top - 2, w * 1.7, 5 * depth, .color(.paint(0xf0c987))); s.rect(x - w * 0.85, foot - 4 * depth, w * 1.7, 5 * depth, .color(.paint(0xe0b676)))
                    var bow = Path(); bow.move(to: s.p(x, top)); bow.addQuadCurve(to: s.p(160 + side * spread * 0.56, top + 14 * depth), control: s.p(160 + side * spread * 0.8, top - 26 * depth)); s.c.stroke(bow, with: .color(.paint(0xf0c987, 0.8)), lineWidth: 3 * depth)
                }
            }
            s.shape([(104, 112), (216, 112), (330, 180), (-10, 180)], s.down([0xf0d9b8, 0x7fb6be, 0x2f7488], 112, 180))
            var floor = s; floor.c.clip(to: s.outline([(104, 112), (216, 112), (330, 180), (-10, 180)]))
            for index in -7 ... 7 { let k = Double(index); floor.line(160 + k * 8, 112, 160 + k * 24, 180, 0xf5fbfa, 0.7, 0.55) }
            for y in [117.0, 124, 134, 147, 163] { floor.line(0, y, 320, y, 0xf5fbfa, 0.7, 0.5) }
            var dice = SceneDice(9); for _ in 0 ..< 60 { let y = dice.next(116...178), x = dice.next(10...310), l = (y - 100) * 0.18; var ripple = Path(); ripple.move(to: s.p(x, y)); ripple.addQuadCurve(to: s.p(x + l, y), control: s.p(x + l / 2, y - 2)); floor.c.stroke(ripple, with: .color(.paint(0xffffff, dice.next(0.2...0.6))), lineWidth: 0.7) }
        },
        // Ilyas: a ruined temple; the idol was called Ba'l (37:125).
        "ruinedColumns": { s in
            s.sky([0x34406a, 0xa07f94, 0xf4b98a], to: 126); s.sun(82, 92, 11, 0xffe3b0, glow: 0xff9c5a); s.ridge(seed: 16, base: 122, height: 40, rough: 0.6, [0x6f6484, 0x8f7280], light: 0xffd0a0, from: false)
            s.rect(0, 120, 320, 60, s.down([0xb98a62, 0x6d4a34], 120, 180))
            s.rect(108, 140, 190, 9, s.down([0xf0cfa0, 0xa67c56], 140, 149)); s.rect(100, 149, 206, 9, s.down([0xe3bd8c, 0x8f6746], 149, 158))
            for (x, h) in [(118.0, 98.0), (148, 98), (178, 98), (212, 44), (244, 70), (276, 28)] {
                s.rect(x, 140 - h, 13, h, s.across([0xffe0b4, 0xcf9f70, 0x7f5a40], x, x + 13)); for line in 1 ..< 5 { s.line(x + Double(line) * 2.6, 140 - h + 2, x + Double(line) * 2.6, 139, 0x6b4a34, 0.4, 0.5) }
                if h > 90 { s.rect(x - 3, 140 - h - 5, 19, 5, .color(.paint(0xf3d3a4))) } else { s.shape([(x, 140 - h + 0.5), (x + 4, 140 - h - 5), (x + 8, 140 - h - 1), (x + 13, 140 - h + 0.5)], .color(.paint(0xe3bd8c))) }
            }
            s.rect(112, 28, 86, 9, s.down([0xf6d9ae, 0xb58a62], 28, 37)); s.shape([(198, 28), (206, 31), (203, 37), (198, 37)], .color(.paint(0xb58a62)))
            for (x, y, w) in [(62.0, 160.0, 28.0), (30, 166, 20), (228, 164, 34)] { s.rect(x, y, w, 11, s.down([0xe3bd8c, 0x8f6746], y, y + 11), corner: 5) }; s.stones(60, seed: 13, from: 160, 0x5b3c2a, light: 0xffdcae)
        },
        // The river between the green banks: Yahya, al-Yasa, and the people of the book's Jordan.
        "riverValley": { s in
            s.sky([0x6b9ab8, 0xd4e2d0, 0xffe5b0], to: 104); s.cloud(40, 34, 90, 0xffffff, 0.6, seed: 4); s.cloud(206, 26, 80, 0xffffff, 0.55, seed: 9)
            s.ridge(seed: 11, base: 98, height: 42, rough: 0.55, [0xa9a5a0, 0xc2b392], light: 0xfff3d3); s.ridge(seed: 24, base: 112, height: 18, rough: 0.2, [0xa9b27a, 0x7f9455]); s.rect(0, 108, 320, 72, s.down([0x8aa05c, 0x5a7238], 108, 180))
            var river = Path(); river.move(to: s.p(150, 106)); river.addCurve(to: s.p(118, 134), control1: s.p(212, 114), control2: s.p(84, 118)); river.addCurve(to: s.p(96, 182), control1: s.p(156, 152), control2: s.p(120, 160)); river.addLine(to: s.p(262, 182)); river.addCurve(to: s.p(176, 134), control1: s.p(256, 160), control2: s.p(214, 152)); river.addCurve(to: s.p(158, 106), control1: s.p(140, 120), control2: s.p(236, 116)); river.closeSubpath()
            s.c.fill(river, with: s.down([0xdcefe6, 0x6fb0b8, 0x2f7488], 106, 180)); var clip = s; clip.c.clip(to: river); var dice = SceneDice(3); for _ in 0 ..< 80 { let y = dice.next(112...179), x = dice.next(90...260); clip.line(x, y, x + 3 + (y - 108) * 0.2, y, 0xffffff, 0.7, dice.next(0.2...0.7)) }
            for (x, y, h, seed) in [(24.0, 134.0, 38.0, 2), (62, 142, 46, 3), (272, 136, 42, 4), (304, 148, 52, 5), (232, 126, 26, 6), (92, 126, 24, 7)] { s.tree(x, y, h, leaf: 0x4c6b35, light: 0x93ad5d, seed: seed) }
            s.reeds(86, 118, 172, 26, 0x4f7a34, seed: 4); s.reeds(250, 300, 174, 30, 0x4f7a34, seed: 5)
        },
        // Dhul-Kifl: the palms of the Euphrates.
        "palmBank": { s in
            s.sky([0x3a4c78, 0xc58a86, 0xffcf92], to: 112); s.sun(210, 88, 12, 0xffe9bd, glow: 0xff9c5a); s.ridge(seed: 12, base: 108, height: 9, rough: 0.1, [0x7a6070, 0x5f4f4a])
            s.water(106, [0xffd29a, 0xb77a72, 0x4a4468], light: 0xfff0cc, under: 210, seed: 11, count: 150)
            s.shape([(0, 112), (90, 108), (150, 118), (108, 142), (0, 160)], s.down([0x6f5a3e, 0x3c2f28], 108, 160)); for (x, y, h, l) in [(18.0, 134.0, 82.0, -6.0), (46, 128, 96, 6), (78, 122, 70, 10), (108, 120, 52, 8)] { s.palm(x, y, h, lean: l, trunk: 0x2f2320, leaf: 0x2c3a2b, light: 0x4f5e38, seed: Int(x)) }
            s.shape([(320, 116), (268, 112), (246, 122), (288, 134), (320, 138)], s.down([0x6f5a3e, 0x3c2f28], 112, 138)); s.palm(286, 124, 58, lean: -6, trunk: 0x2f2320, leaf: 0x2c3a2b, light: 0x4f5e38, seed: 8)
        },
        // Zakariyya and Maryam: provision found in the prayer chamber (3:37).
        "mihrab": { s in
            s.rect(0, 0, 320, 180, s.across([0x2a1c22, 0x5a3d34, 0x2a1c22], 0, 320)); s.masonry(0, 0, 320, 138, course: 13, [0x5a4138, 0x523a32, 0x64493d, 0x4a342e], joint: 0x1a1012, seed: 4)
            s.c.fill(s.arch(100, 140, 120, 122, point: 0.1), with: s.down([0xd8a868, 0x7a4f32], 18, 140)); s.c.fill(s.arch(109, 140, 102, 112, point: 0.1), with: s.down([0x33202a, 0x6b4432, 0xb57c4a], 28, 140)); s.glow(160, 78, 84, 0xffcb7a, 0.85)
            for index in 0 ..< 9 { let a = .pi * (1.08 + 0.84 * Double(index) / 8); s.line(160 + cos(a) * 52, 80 + sin(a) * 50, 160 + cos(a) * 59, 80 + sin(a) * 58, 0x6b4430, 1.2) }
            s.line(160, 28, 160, 62, 0xe0b466, 0.8); s.shape([(152, 62), (168, 62), (172, 74), (165, 84), (155, 84), (148, 74)], s.down([0xffe9b0, 0xe39a3c], 62, 84)); s.glow(160, 73, 30, 0xfff0c0, 0.95)
            s.rect(0, 138, 320, 42, s.down([0x8a5c3c, 0x3a241c], 138, 180)); s.shape([(118, 142), (202, 142), (222, 174), (98, 174)], s.down([0x8f2f2a, 0x5a1c20], 142, 174)); s.shape([(124, 146), (196, 146), (211, 170), (109, 170)], s.down([0xb8543c, 0x7a2c28], 146, 170)); s.c.stroke(s.outline([(130, 149), (190, 149), (202, 167), (118, 167)]), with: .color(.paint(0xf0c987, 0.8)), lineWidth: 0.8)
            for x in [52.0, 268.0] {
                var bowl = Path(); bowl.move(to: s.p(x - 26, 146)); bowl.addQuadCurve(to: s.p(x + 26, 146), control: s.p(x, 176)); bowl.closeSubpath(); s.c.fill(Path(ellipseIn: CGRect(x: x - 24, y: 157, width: 48, height: 8)), with: .color(.paint(0x140b0a, 0.4)))
                var dice = SceneDice(Int(x)); for _ in 0 ..< 30 { let r = dice.next(3.4...5.2), a = dice.next(-1...1); s.c.fill(Path(ellipseIn: CGRect(x: x + a * 17 - r, y: 145 - (1 - a * a) * dice.next(0...13) - r, width: r * 2, height: r * 2)), with: .color(.paint([0xb3382c, 0xd98a2c, 0x7a8f3a, 0x6b2440][Int(dice.next() * 4) % 4]))) }
                s.c.fill(bowl, with: s.across([0xd3a05e, 0x7f5330], x - 26, x + 26))
            }
        },
        // Maryam: the palm trunk, and the stream beneath her (19:24-25).
        "palmStream": { s in
            s.sky([0x55749c, 0xd1bfb0, 0xffdca6], to: 118); s.sun(72, 70, 9); s.ridge(seed: 29, base: 112, height: 28, rough: 0.45, [0x9b8a8e, 0xbd9f88], light: 0xffecc8, from: false); s.ridge(seed: 13, base: 126, height: 14, rough: 0.15, [0xc9a274, 0xa98153]); s.rect(0, 122, 320, 58, s.down([0xc79c69, 0x8a6239], 122, 180))
            var stream = Path(); stream.move(to: s.p(320, 132)); stream.addCurve(to: s.p(40, 182), control1: s.p(222, 134), control2: s.p(150, 150)); stream.addLine(to: s.p(162, 182)); stream.addCurve(to: s.p(320, 142), control1: s.p(206, 160), control2: s.p(262, 146)); stream.closeSubpath()
            s.c.fill(stream, with: s.down([0xd6eeea, 0x5aa4b0, 0x2b7286], 130, 182)); var clip = s; clip.c.clip(to: stream); var dice = SceneDice(6); for _ in 0 ..< 70 { let y = dice.next(132...180), x = dice.next(40...320); clip.line(x, y, x + dice.next(3...14), y, 0xffffff, 0.7, dice.next(0.25...0.75)) }
            s.c.fill(Path(ellipseIn: CGRect(x: 92, y: 138, width: 84, height: 9)), with: .color(.paint(0x3f2a18, 0.35))); s.palm(126, 143, 112, lean: 12, dates: true, seed: 4)
            for (x, y) in [(100.0, 143.0), (108, 146), (116, 144), (136, 146), (144, 143), (152, 145), (160, 141)] { s.c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 3.4, height: 2.4)), with: .color(.paint(0x8f4419))) }; s.reeds(60, 104, 170, 18, 0x6f8f45, seed: 3); s.reeds(262, 312, 134, 18, 0x6f8f45, seed: 7)
        },
        // Isa: the white minaret in the east of Damascus, where he will descend (Muslim 2937).
        "whiteMinaret": { s in
            s.sky([0x2a3f6b, 0x8f8fae, 0xf7c79a, 0xffe6b6], to: 142); s.stars(40, seed: 9, to: 50, bright: 0.6); s.glow(206, 128, 130, 0xffe0a0, 0.8); s.ridge(seed: 33, base: 128, height: 30, rough: 0.4, [0x7f7a94, 0xa98f8e])
            var dice = SceneDice(15); var x = -6.0; while x < 320 { let w = dice.next(14...30), h = dice.next(16...34); s.rect(x, 150 - h, w, h + 6, s.across([0xe6cda6, 0xa98568], x, x + w)); for _ in 0 ..< 2 { s.rect(x + dice.next(2...(w - 5)), 150 - h + dice.next(5...12), 2.4, 4, .color(.paint(0x4a3436, 0.7))) }; x += w - 1 }
            for (cx, r) in [(60.0, 12.0), (262, 14)] { var dome = Path(); dome.addArc(center: s.p(cx, 122), radius: r, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false); dome.closeSubpath(); s.c.fill(dome, with: s.across([0xf2dcb8, 0x9f7c66], cx - r, cx + r)); s.rect(cx - r, 122, r * 2, 8, .color(.paint(0xd0b08c))) }
            s.glow(164, 70, 60, 0xffffff, 0.5); s.minaret(164, 156, 136, [0xffffff, 0xf0ebe2, 0xb3a9a6], w: 18); s.rect(0, 154, 320, 26, s.down([0xb8936c, 0x6b4c3c], 154, 180)); for t in [24.0, 100, 226, 300] { s.tree(t, 164, 24, leaf: 0x4c5a3a, light: 0x8b9a5f, seed: Int(t)) }
        },
        // The cave of Hira on the Mountain of Light, over Makkah, on the first night.
        "hira": { s in
            s.sky([0x050a1e, 0x14214c, 0x3f4a7a, 0x8f7a8a], to: 150); s.stars(240, seed: 71, to: 136); s.ridge(seed: 36, base: 146, height: 30, rough: 0.7, [0x2f3560, 0x262a4c]); s.glow(56, 150, 60, 0xffb86b, 0.35)
            var dice = SceneDice(10); for _ in 0 ..< 46 { let x = dice.next(8...116), y = 146 + dice.next(0...12), w = dice.next(4...9); s.rect(x, y - w * 0.7, w, w * 0.7 + 3, .color(.paint(0x4a4058))); if dice.next() > 0.5 { s.rect(x + w * 0.4, y - w * 0.4, 1.3, 1.6, .color(.paint(0xffc56a))) } }
            let rock: [(Double, Double)] = [(96, 180), (120, 150), (138, 128), (150, 100), (168, 78), (182, 50), (200, 34), (222, 28), (244, 38), (258, 60), (278, 82), (298, 116), (326, 140), (326, 180)]
            s.shape(rock, s.across([0x20223e, 0x4a4566, 0x2a2844], 96, 326)); for f in [[200.0, 34, 182, 90, 168, 146], [244, 38, 250, 96, 272, 150], [168, 78, 160, 120, 142, 162], [222, 28, 222, 70, 214, 100]] { s.c.stroke(s.outline([(f[0], f[1]), (f[2], f[3]), (f[4], f[5])], closed: false), with: .color(.paint(0x131528, 0.8)), lineWidth: 1.6) }; s.c.stroke(s.outline(rock, closed: false), with: .color(.paint(0xa9b0dc, 0.45)), lineWidth: 1)
            for (px, py, w) in [(188.0, 66.0, 22.0), (172, 96, 26), (238, 74, 24), (262, 104, 28), (196, 126, 34), (150, 140, 24)] { s.shape([(px, py + w * 0.5), (px + w * 0.2, py), (px + w * 0.8, py + w * 0.08), (px + w, py + w * 0.5)], .color(.paint(0x6a6288, 0.4))) }
            s.shape([(206, 74), (210, 58), (220, 50), (230, 60), (232, 74)], s.down([0x05060f, 0x15162c], 50, 74)); s.shape([(200, 76), (206, 56), (219, 46), (233, 56), (238, 76), (232, 74), (230, 60), (220, 50), (210, 58), (206, 74)], .color(.paint(0x8d8ab8, 0.75)))
        },
        // The cave of Thawr and the road north: the Hijrah.
        "road": { s in
            s.sky([0x24375f, 0xa97f8c, 0xffc98a, 0xffe4b0], to: 118); s.stars(40, seed: 5, to: 44); s.sun(232, 104, 12, 0xfff0c8, glow: 0xffa35a); s.ridge(seed: 21, base: 116, height: 40, rough: 0.75, [0x7b6680, 0x9d7a78], light: 0xffdcae); s.ridge(seed: 38, base: 128, height: 26, rough: 0.7, [0x5c4654, 0x7a5a54], light: 0xffb87a)
            s.rect(0, 122, 320, 58, s.down([0xd9a56c, 0x8f6240], 122, 180)); var way = Path(); way.move(to: s.p(228, 124)); way.addCurve(to: s.p(20, 182), control1: s.p(150, 134), control2: s.p(196, 158)); way.addLine(to: s.p(116, 182)); way.addCurve(to: s.p(232, 124), control1: s.p(236, 158), control2: s.p(168, 134)); way.closeSubpath(); s.c.fill(way, with: s.down([0xffe9c0, 0xe3b981], 124, 182))
            s.stones(110, seed: 17, from: 126, 0x5f4230, light: 0xffdcae); for (x, y, h) in [(28.0, 146.0, 40.0), (286, 150, 46)] { s.tree(x, y, h, leaf: 0x5d6236, light: 0x9a9a58, seed: Int(x)) }
        },
        // The Prophet's masjid as it was built: mud brick, palm trunks for pillars, palm branches for a roof (Bukhari 446).
        "firstMasjid": { s in
            s.sky([0x5d8db4, 0xcfe0d6, 0xffe8bb], to: 118); s.sun(56, 42, 9); s.ridge(seed: 25, base: 108, height: 30, rough: 0.6, [0x8f8088, 0xb3988a], light: 0xffeccb, from: false); for (x, h) in [(20.0, 62.0), (48, 50), (282, 66), (306, 54), (262, 46)] { s.palm(x, 128, h, lean: x < 160 ? -5 : 6, seed: Int(x)) }
            s.rect(0, 124, 320, 56, s.down([0xd6b07b, 0x9a7145], 124, 180)); s.rect(66, 84, 190, 58, s.down([0x4a3323, 0x6e4e36], 84, 142))
            s.masonry(58, 96, 26, 50, course: 6, [0xc79a6b, 0xb5875a, 0xd3a97a], joint: 0x5a3a22, seed: 2); s.masonry(238, 96, 26, 50, course: 6, [0xc79a6b, 0xb5875a, 0xd3a97a], joint: 0x5a3a22, seed: 3); s.masonry(84, 122, 40, 24, course: 6, [0xc79a6b, 0xb5875a, 0xd3a97a], joint: 0x5a3a22, seed: 4); s.masonry(198, 122, 40, 24, course: 6, [0xc79a6b, 0xb5875a, 0xd3a97a], joint: 0x5a3a22, seed: 5)
            for x in [92.0, 116, 140, 178, 202, 226] { s.rect(x, 84, 6, 60, s.across([0x8f6a45, 0x4d3421], x, x + 6)); for k in 0 ..< 9 { s.line(x, 90 + Double(k) * 6, x + 6, 88.6 + Double(k) * 6, 0x2a1a10, 0.6, 0.6) } }
            s.rect(52, 80, 218, 5, s.down([0x7a5635, 0x4a3020], 80, 85)); var dice = SceneDice(14); for _ in 0 ..< 190 { let x = dice.next(48...272), y = dice.next(71...81), l = dice.next(8...20), up = dice.next(-3...3); s.line(x, y, x + l, y + up, dice.next() > 0.5 ? 0x7f8f4a : 0x5b6b34, 1.1, 0.9) }
            s.shape([(138, 146), (184, 146), (206, 180), (112, 180)], .color(.paint(0xf0d3a0, 0.55)))
        },
        // The Kaaba in its valley by night.
        "kaabahNight": { s in
            s.sky([0x070d22, 0x18264f, 0x4a4a78], to: 130); s.stars(200, seed: 27, to: 110); s.moon(258, 34, 8, lit: 0.14); s.ridge(seed: 32, base: 122, height: 54, rough: 0.78, [0x262b50, 0x343358], light: 0x8d8fbe, strength: 0.25); s.glow(160, 128, 150, 0xffd9a0, 0.5)
            s.rect(0, 118, 320, 12, s.down([0xe3cfae, 0xa88f78], 118, 130)); for index in 0 ..< 23 { let x = -4 + Double(index) * 14.4; s.c.fill(s.arch(x, 130, 9, 10), with: .color(.paint(0x3a2f3f, 0.85))) }
            s.rect(0, 130, 320, 50, s.down([0xf0e6d6, 0xb9a99c, 0x857a80], 130, 180)); for (rx, ry) in [(84.0, 15.0), (112, 21), (142, 27)] { s.c.stroke(Path(ellipseIn: CGRect(x: 160 - rx, y: 150 - ry, width: rx * 2, height: ry * 2)), with: .color(.paint(0xffffff, 0.35)), lineWidth: 1) }
            s.kaabah(120, 156, 78); for x in [22.0, 298.0] { s.minaret(x, 130, 104, [0xfff3dc, 0xcdb79a, 0x8d7d86], w: 10); s.glow(x, 58, 24, 0xffe6b0, 0.6) }
        },
        // The plain of Arafah, the day of the standing.
        "arafah": { s in
            s.sky([0x3d76a6, 0xa9cbd0, 0xffe5b0], to: 116); s.sun(160, 34, 10); s.ridge(seed: 37, base: 112, height: 24, rough: 0.6, [0x9a8a84, 0xb99c80], light: 0xffeccb); s.rect(0, 108, 320, 72, s.down([0xdcb884, 0xab8252], 108, 180))
            s.shape([(104, 122), (120, 100), (136, 90), (150, 74), (166, 68), (184, 76), (198, 92), (214, 102), (232, 122)], s.across([0x7d6656, 0xb5977a, 0xd6b994], 104, 232)); for (x, y, w) in [(126.0, 104.0, 20.0), (148, 86, 22), (176, 88, 20), (190, 106, 24), (150, 108, 24)] { s.shape([(x, y + w * 0.5), (x + w * 0.2, y), (x + w * 0.8, y + 2), (x + w, y + w * 0.5)], .color(.paint(0x5f4c40, 0.35))) }; s.rect(163.5, 54, 5, 16, s.across([0xffffff, 0xb9b2aa], 163, 169))
            for row in 0 ..< 6 { let y = 128 + Double(row * row) * 1.55 + Double(row) * 2.6, w = 10 + Double(row) * 6; var x = -w + Double(row % 2) * w * 0.6; while x < 326 { if !(row < 4 && abs(x + w / 2 - 160) < 14 + Double(row) * 8) { s.shape([(x, y), (x + w * 0.5, y - w * 0.52), (x + w, y)], s.across([0xffffff, 0xf2ece0, 0xb9b0a4], x, x + w)); s.shape([(x + w * 0.4, y), (x + w * 0.5, y - w * 0.3), (x + w * 0.6, y)], .color(.paint(0x5b4a40, 0.7))) }; x += w * 1.28 } }
        },
        // Al-Masjid al-Aqsa: the whole blessed enclosure on its hill.
        "aqsa": { s in
            s.sky([0x35517f, 0xb79fae, 0xffd3a0], to: 124); s.sun(262, 86, 10, 0xfff0c8, glow: 0xffae6a); s.ridge(seed: 40, base: 118, height: 26, rough: 0.25, [0x8c7f98, 0xa98f8f]); for (x, h) in [(18.0, 30.0), (44, 36), (292, 34), (312, 26)] { s.tree(x, 136, h, leaf: 0x4c5f3d, light: 0x8b9d62, seed: Int(x)) }
            s.masonry(26, 118, 268, 38, course: 7.6, [0xe3c79c, 0xd3b384, 0xefd7b0, 0xc6a577], joint: 0x6b5238, seed: 8); for index in 0 ..< 22 { s.rect(29 + Double(index) * 12.1, 113, 7, 6, .color(.paint(0xe3c79c))) }
            s.rect(64, 100, 78, 16, s.down([0xf3e0bd, 0xc9a97c], 100, 116)); for index in 0 ..< 6 { s.c.fill(s.arch(69 + Double(index) * 12, 116, 7, 12), with: .color(.paint(0x5b4536, 0.85))) }; var lead = Path(); lead.addArc(center: s.p(84, 99), radius: 12, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false); lead.closeSubpath(); s.c.fill(lead, with: s.across([0xc9d0d6, 0x6b757f], 72, 96)); s.line(84, 87, 84, 82, 0x6b757f, 1)
            s.shape([(174, 116), (174, 98), (184, 94), (232, 94), (242, 98), (242, 116)], s.across([0x4f8fa8, 0x9fd0d2, 0x3f7690], 174, 242)); for index in 0 ..< 5 { s.c.fill(s.arch(179 + Double(index) * 12, 116, 7, 13), with: .color(.paint(0x1f3f55, 0.75))) }; s.rect(190, 82, 36, 13, s.across([0x3f7f9a, 0x8fc4ca, 0x32677f], 190, 226)); s.glow(208, 70, 40, 0xffd976, 0.55)
            var dome = Path(); dome.move(to: s.p(190, 82)); dome.addCurve(to: s.p(208, 52), control1: s.p(187, 66), control2: s.p(196, 55)); dome.addCurve(to: s.p(226, 82), control1: s.p(220, 55), control2: s.p(229, 66)); dome.closeSubpath(); s.c.fill(dome, with: s.across([0xb5842a, 0xffe9a0, 0xe0ac3e, 0x9a6a1c], 188, 228)); s.line(208, 52, 208, 45, 0xe0ac3e, 1.2)
            s.minaret(150, 118, 52, [0xf3e0bd, 0xa98a66], w: 7); s.rect(0, 154, 320, 26, s.down([0x9a9560, 0x5f6238], 154, 180)); for x in [60.0, 110, 172, 226, 268] { s.tree(x, 172, 22, leaf: 0x52653b, light: 0x93a566, seed: Int(x) + 2) }
        },
        // The mushaf, open on its stand.
        "openMushaf": { s in
            s.rect(0, 0, 320, 180, s.down([0x15241f, 0x24423a, 0x3a5a48], 0, 180)); s.glow(160, 70, 150, 0xffe3a6, 0.65); var star = s; star.c.opacity = 0.1; for row in 0 ..< 4 { for column in 0 ..< 7 { star.c.stroke(PointedStar(points: 8, inner: 0.765).path(in: CGRect(x: -10 + Double(column) * 50, y: -8 + Double(row) * 50, width: 44, height: 44)), with: .color(.paint(0xf5dfae)), lineWidth: 1.2) } }
            s.rect(0, 148, 320, 32, s.down([0x6b4428, 0x32200f], 148, 180)); for side in [-1.0, 1.0] { s.shape([(160 - side * 34, 160), (160 - side * 22, 160), (160 + side * 74, 88), (160 + side * 64, 82)], s.across([0xa86f3c, 0x5a3418], 90, 230)) }
            for side in [-1.0, 1.0] {
                for leaf in 0 ..< 5 { let k = Double(leaf) * 1.5; var page = Path(); page.move(to: s.p(160, 100 + k)); page.addCurve(to: s.p(160 + side * 92, 72 + k), control1: s.p(160 + side * 22, 78 + k), control2: s.p(160 + side * 62, 74 + k)); page.addLine(to: s.p(160 + side * 86, 26 + k)); page.addCurve(to: s.p(160, 52 + k), control1: s.p(160 + side * 58, 26 + k), control2: s.p(160 + side * 22, 32 + k)); page.closeSubpath(); s.c.fill(page, with: leaf == 4 ? s.across(side < 0 ? [0xfff8e6, 0xfdf0d2, 0xd9c39a] : [0xd9c39a, 0xfdf0d2, 0xfff8e6], side < 0 ? 68 : 160, side < 0 ? 160 : 252) : .color(.paint(0xc9ae7c))) }
                for row in 0 ..< 9 { let t = Double(row) / 9; var words = Path(); words.move(to: s.p(160 + side * 9, 62 + t * 40)); words.addCurve(to: s.p(160 + side * 82, 38 + t * 40), control1: s.p(160 + side * 26, 44 + t * 40), control2: s.p(160 + side * 56, 39 + t * 40)); s.c.stroke(words, with: .color(.paint(0x3a2a1c, 0.72)), style: StrokeStyle(lineWidth: 1.7, lineCap: .round, dash: [5, 1.6, 9, 2, 3, 1.5], dashPhase: Double(row) * 4)) }
            }
            s.line(160, 58, 160, 106, 0xa88a5c, 1.2)
        },
        // What the revelation was written on: parchment, a flat bone, a palm stalk, a slab of stone; reed and ink.
        "writing": { s in
            s.rect(0, 0, 320, 180, s.down([0x3a2a22, 0x6b4c36], 0, 80)); s.glow(250, 30, 170, 0xffce8a, 0.55); s.shape([(0, 62), (320, 52), (320, 180), (0, 180)], s.down([0xa87449, 0x6d4527], 52, 180)); for index in 0 ..< 8 { s.line(0, 72 + Double(index) * 15, 320, 63 + Double(index) * 15, 0x3f2614, 0.7, 0.4) }
            func words(_ x: Double, _ y: Double, _ w: Double, _ rows: Int, _ gap: Double, _ slope: Double, _ hex: UInt32 = 0x2f1d10) { for row in 0 ..< rows { let top = y + Double(row) * gap; s.c.stroke(s.outline([(x, top), (x + w, top + slope)], closed: false), with: .color(.paint(hex, 0.85)), style: StrokeStyle(lineWidth: 1.7, lineCap: .round, dash: [6, 2, 3, 2, 10, 2.4], dashPhase: Double(row) * 5)) } }
            s.shape([(26, 78), (52, 72), (92, 76), (118, 70), (122, 108), (117, 142), (84, 138), (50, 144), (22, 138), (28, 108)], s.across([0xf4e2bb, 0xe6cb98, 0xcfa96e], 22, 122)); words(36, 88, 74, 7, 7.4, -3)
            s.shape([(142, 82), (178, 74), (196, 80), (188, 104), (176, 134), (164, 142), (156, 130), (146, 104)], s.across([0xfbf3e0, 0xd8c6a4], 142, 196)); s.line(172, 80, 165, 136, 0xb39c76, 1.2, 0.8); words(152, 92, 26, 4, 7, -2)
            s.shape([(204, 112), (296, 84), (302, 94), (210, 126)], s.down([0xc9b06a, 0x8a7238], 84, 126)); for t in 0 ..< 6 { s.line(206, 114 + Double(t) * 2, 298, 86 + Double(t) * 1.6, 0x6b5628, 0.4, 0.6) }; words(222, 114, 62, 1, 6, -19)
            s.shape([(202, 146), (216, 134), (256, 132), (268, 142), (262, 160), (222, 164)], s.down([0xd5d0c8, 0x8f8a84], 132, 164)); words(218, 142, 36, 3, 6, -1)
            s.c.fill(Path(ellipseIn: CGRect(x: 276, y: 134, width: 30, height: 9)), with: .color(.paint(0x12100f))); s.shape([(276, 138), (306, 138), (302, 160), (280, 160)], s.across([0x6b7f8a, 0x2f3d46], 276, 306)); s.c.fill(Path(ellipseIn: CGRect(x: 278, y: 135.5, width: 26, height: 6)), with: .color(.paint(0x050505)))
            s.line(290, 138, 262, 66, 0x8a6a34, 3.4); s.line(289, 137, 261, 65, 0xd9b870, 1.2); s.shape([(288, 133), (292, 132), (291, 141)], .color(.paint(0x1a120a)))
        },
        // Shelves of the books of hadith, a lamp, and an open page.
        "library": { s in
            s.rect(0, 0, 320, 180, s.down([0x2a1b16, 0x4a3024], 0, 180)); var dice = SceneDice(31); let spines: [UInt32] = [0x7a2f2a, 0x2f4a3c, 0x33425f, 0x8a6a34, 0x5a3a2c, 0x3f2f4a, 0x9a7a4a]
            for shelf in 0 ..< 3 { let foot = 44 + Double(shelf) * 44; s.rect(0, foot, 320, 5, s.down([0x8f6240, 0x4a2f1c], foot, foot + 5)); var x = 4.0; while x < 316 { let w = dice.next(5...12), h = dice.next(27...37); if dice.next() > 0.07 { let hue = spines[Int(dice.next() * 7) % 7]; s.rect(x, foot - h, w, h, s.across([hue, hue], x, x + w)); s.rect(x, foot - h, w * 0.25, h, .color(.paint(0xffffff, 0.12))); s.rect(x, foot - h * 0.82, w, 1.6, .color(.paint(0xe6c678, 0.85))); s.rect(x, foot - h * 0.24, w, 1.6, .color(.paint(0xe6c678, 0.85))) }; x += w + 0.7 } }
            s.rect(0, 0, 320, 180, .color(.paint(0x120a08, 0.32))); s.glow(66, 116, 140, 0xffb45a, 0.7); s.rect(0, 150, 320, 30, s.down([0x8a5a36, 0x3a2414], 150, 180))
            s.shape([(52, 156), (80, 156), (76, 146), (56, 146)], s.across([0xe0b466, 0x7a5520], 52, 80)); var lamp = Path(); lamp.move(to: s.p(58, 146)); lamp.addCurve(to: s.p(74, 146), control1: s.p(46, 122), control2: s.p(86, 122)); lamp.closeSubpath(); s.c.fill(lamp, with: .color(.paint(0xffdf9a, 0.9))); s.glow(66, 134, 24, 0xfff3cf, 1)
            for side in [-1.0, 1.0] { var page = Path(); page.move(to: s.p(196, 168)); page.addCurve(to: s.p(196 + side * 72, 160), control1: s.p(196 + side * 18, 152), control2: s.p(196 + side * 50, 154)); page.addLine(to: s.p(196 + side * 58, 132)); page.addCurve(to: s.p(196, 140), control1: s.p(196 + side * 40, 128), control2: s.p(196 + side * 14, 128)); page.closeSubpath(); s.c.fill(page, with: s.across(side < 0 ? [0xfff3d6, 0xdcc294] : [0xdcc294, 0xfff3d6], side < 0 ? 124 : 196, side < 0 ? 196 : 268)); for row in 0 ..< 5 { let k = Double(row) * 5.2; s.c.stroke(s.outline([(196 + side * 10, 142 + k), (196 + side * (52 + Double(row) * 2.4), 136 + k)], closed: false), with: .color(.paint(0x3a2a1c, 0.75)), style: StrokeStyle(lineWidth: 1.3, lineCap: .round, dash: [5, 1.6, 9, 2], dashPhase: Double(row) * 3)) } }
        },
        // The new moon over the horizon: the month begins with it.
        "crescent": { s in
            s.sky([0x141d44, 0x4a4a86, 0xc27c86, 0xffc08a], to: 146); s.stars(90, seed: 12, to: 90, bright: 0.7); s.star(214, 40, 2.4); s.moon(160, 74, 20, lit: 0.07); s.ridge(seed: 19, base: 148, height: 18, rough: 0.3, [0x54406a, 0x3a2d4c]); s.dune(90, 134, 300, 176, lit: [0x6a4a62, 0x3f2d44], shade: [0x33243c, 0x231a2c]); s.dune(262, 140, 260, 182, lit: [0x5c4058, 0x35263c], shade: [0x2a1f34, 0x1a1422]); s.rect(0, 172, 320, 8, .color(.paint(0x231a2c)))
        },
        // Clean water: a ewer and its basin.
        "ablution": { s in
            s.rect(0, 0, 320, 180, s.down([0x1f4a58, 0x3f7f88, 0x9fc9bf], 0, 180)); s.glow(130, 60, 140, 0xffffff, 0.4); var tile = s; tile.c.opacity = 0.17; for row in 0 ..< 5 { for column in 0 ..< 9 { tile.c.stroke(PointedStar(points: 8, inner: 0.765).path(in: CGRect(x: Double(column) * 40 - 14, y: Double(row) * 40 - 26, width: 36, height: 36)), with: .color(.paint(0xffffff)), lineWidth: 1.1) } }
            s.rect(0, 146, 320, 34, s.down([0xe6e2d2, 0x9aa39a], 146, 180)); s.c.fill(Path(ellipseIn: CGRect(x: 104, y: 158, width: 152, height: 14)), with: .color(.paint(0x1f3a40, 0.35)))
            var basin = Path(); basin.move(to: s.p(110, 126)); basin.addCurve(to: s.p(250, 126), control1: s.p(118, 176), control2: s.p(242, 176)); basin.closeSubpath(); s.c.fill(basin, with: s.across([0xb5763a, 0xf3cf8f, 0x8a5426], 110, 250)); s.c.fill(Path(ellipseIn: CGRect(x: 110, y: 117, width: 140, height: 18)), with: s.down([0x8a5426, 0xe0b070], 117, 135)); s.c.fill(Path(ellipseIn: CGRect(x: 117, y: 120, width: 126, height: 13)), with: s.across([0x5aa9b5, 0xd6f0ee, 0x3f8f9e], 117, 243))
            var stream = Path(); stream.move(to: s.p(117, 58)); stream.addQuadCurve(to: s.p(172, 126), control: s.p(168, 62)); s.c.stroke(stream, with: s.down([0xffffff, 0xa9dfe3], 58, 126), style: StrokeStyle(lineWidth: 6, lineCap: .round)); s.c.stroke(stream, with: .color(.paint(0xffffff, 0.8)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round)); for (rx, a) in [(12.0, 0.9), (24, 0.6), (38, 0.35)] { s.c.stroke(Path(ellipseIn: CGRect(x: 172 - rx, y: 126 - rx * 0.13, width: rx * 2, height: rx * 0.26)), with: .color(.paint(0xffffff, a)), lineWidth: 1) }
            var ewer = s; ewer.c.translateBy(x: 74, y: 66); ewer.c.rotate(by: .degrees(28)); var body = Path(); body.move(to: s.p(-9, -30)); body.addCurve(to: s.p(-20, 34), control1: s.p(-9, -8), control2: s.p(-36, 2)); body.addLine(to: s.p(20, 34)); body.addCurve(to: s.p(9, -30), control1: s.p(36, 2), control2: s.p(9, -8)); body.closeSubpath()
            var spout = Path(); spout.move(to: s.p(22, 12)); spout.addCurve(to: s.p(40, -26), control1: s.p(40, 6), control2: s.p(30, -16)); ewer.c.stroke(spout, with: s.down([0xf3cf8f, 0x9a6230], -26, 14), style: StrokeStyle(lineWidth: 6, lineCap: .round)); var handle = Path(); handle.move(to: s.p(-9, -24)); handle.addCurve(to: s.p(-22, 16), control1: s.p(-44, -26), control2: s.p(-42, 12)); ewer.c.stroke(handle, with: .color(.paint(0xb5763a)), lineWidth: 4)
            ewer.c.fill(body, with: s.across([0x9a6230, 0xf7dcA6, 0x7d4a20], -28, 28)); ewer.rect(-12, -34, 24, 5, .color(.paint(0xe0b070)), corner: 2); ewer.rect(-15, 32, 30, 5, .color(.paint(0xb5763a)), corner: 2); for y in [2.0, 9, 22] { ewer.line(-24 + abs(y - 9) * 0.4, y, 24 - abs(y - 9) * 0.4, y, 0x7d4a20, 0.9, 0.7) }
        },
        // The prayer mat before a window at dawn.
        "prayerMat": { s in
            s.rect(0, 0, 320, 180, s.across([0x3a2f3f, 0x6a5564, 0x3a2f3f], 0, 320)); s.c.fill(s.arch(96, 122, 128, 112), with: .color(.paint(0xd6b184))); let window = s.arch(103, 122, 114, 104); var out = s; out.c.clip(to: window); out.rect(100, 10, 120, 112, s.down([0x2f4a80, 0xb58ea6, 0xffcf98], 18, 116)); out.stars(60, seed: 6, to: 60); out.moon(188, 42, 5, lit: 0.12); out.glow(160, 112, 64, 0xffe3ae, 0.9); out.ridge(seed: 8, base: 112, height: 14, rough: 0.3, [0x5b4a6b, 0x4a3b56]); out.minaret(132, 116, 52, [0x6a5474, 0x3a2f4a], w: 6)
            var dome = Path(); dome.addArc(center: s.p(154, 108), radius: 11, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false); dome.closeSubpath(); out.c.fill(dome, with: .color(.paint(0x4a3b56)))
            s.c.stroke(window, with: .color(.paint(0x8a6a4a)), lineWidth: 1.6); s.line(160, 20, 160, 122, 0x8a6a4a, 1.6); s.line(103, 76, 217, 76, 0x8a6a4a, 1.6)
            s.rect(0, 122, 320, 58, s.down([0x8a6048, 0x4a3128], 122, 180)); s.shape([(108, 122), (212, 122), (262, 180), (58, 180)], .color(.paint(0xffe0a8, 0.2)))
            s.shape([(124, 128), (196, 128), (226, 176), (94, 176)], s.down([0x23614f, 0x174237], 128, 176)); s.shape([(130, 131), (190, 131), (214, 172), (106, 172)], s.down([0x8a2f33, 0x651f28], 131, 172)); var niche = Path(); niche.move(to: s.p(120, 169)); niche.addLine(to: s.p(134, 146)); niche.addQuadCurve(to: s.p(160, 134), control: s.p(140, 137)); niche.addQuadCurve(to: s.p(186, 146), control: s.p(180, 137)); niche.addLine(to: s.p(200, 169)); niche.closeSubpath(); s.c.fill(niche, with: s.down([0xe9c98f, 0xb98a4a], 134, 169)); s.c.fill(PointedStar(points: 8, inner: 0.765).path(in: CGRect(x: 149, y: 148, width: 22, height: 14)), with: .color(.paint(0x8a2f33)))
        },
        // A dhow in fair weather: Abyssinia, and the companions who crossed the sea.
        "seaRoad": { s in
            s.sky([0x3f83b3, 0xb3d8dc, 0xffeec6], to: 108); s.sun(262, 40, 9); s.cloud(30, 40, 90, 0xffffff, 0.7, seed: 4); s.cloud(120, 26, 70, 0xffffff, 0.6, seed: 7); s.ridge(seed: 27, base: 104, height: 20, rough: 0.45, [0xa3b3b8, 0xb9b8a4]); s.water(102, [0x8fcad0, 0x3a8fa6, 0x175a7a], light: 0xffffff, under: 262, seed: 15, count: 140)
            s.ship(182, 122, 56, tilt: -1); s.ship(56, 144, 122, tilt: 1); s.waves(158, 7, 60, [0x2f7f98, 0x124a66], foamed: 0.5, seed: 9); s.waves(172, 6, 48, [0x1f6480, 0x0d3a54], foamed: 0.6, shift: 14, seed: 2)
        },
        // Rows of stones under a wide sky: the grave, and the funeral prayer.
        "graves": { s in
            s.sky([0x54708f, 0xb9bfc2, 0xf0d9bb], to: 116); s.cloud(20, 34, 130, 0xffffff, 0.4, seed: 5); s.cloud(170, 30, 140, 0xf3ece2, 0.5, seed: 3); s.ridge(seed: 39, base: 108, height: 28, rough: 0.5, [0x9a9296, 0xb3a392]); s.rect(0, 106, 320, 74, s.down([0xd0b48c, 0x94754e], 106, 180))
            for row in 0 ..< 5 { let y = 116 + Double(row * row) * 2.6 + Double(row) * 3, w = 9 + Double(row) * 5; var x = Double(row % 2) * w - 4; while x < 322 { s.c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: w * 1.7, height: w * 0.36)), with: s.down([0xc9a87a, 0x8f6f48], y, y + w * 0.36)); s.shape([(x + w * 0.05, y + w * 0.12), (x + w * 0.1, y - w * 0.34), (x + w * 0.28, y - w * 0.38), (x + w * 0.34, y + w * 0.12)], s.across([0xece2d0, 0xa3968a], x, x + w * 0.34)); x += w * 2.7 } }
        },
    ]
}
#endif
