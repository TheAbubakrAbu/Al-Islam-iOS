import SwiftUI

#if os(iOS)
// The painted scenes, by name. `ArticleFigures` names one for an article; `ScenePainter` is the brush.
// Each is the place its story happened and the object it is known by. Nobody is drawn, and nothing unseen.

enum ArticleScenes {
    typealias Paint = (ScenePainter) -> Void
    static let all: [String: Paint] = stories.merging(places) { first, _ in first }.merging(signs) { first, _ in first }.merging(life) { first, _ in first }
        .merging(pages) { first, _ in first }

    static let stories: [String: Paint] = [
        // Adam: the handful taken from the whole earth, so his children came red, white, black and between
        // (Abu Dawud 4693). The colours of the ground, bed under bed.
        "earth": { s in
            s.sky([0x3c5f86, 0x9cbccb, 0xf3dcae], to: 80)
            s.sun(238, 52, 9)
            s.ridge(seed: 12, base: 74, height: 26, rough: 0.5, [0x8d8f92, 0xb7a68b], light: 0xffe6b8)
            let beds: [([UInt32], Double, Int)] = [([0xd9b98a, 0xc79c67], 70, 3), ([0xb9673c, 0x9c4d2a], 88, 9), ([0xefe3cb, 0xd5c2a0], 104, 5), ([0x6d4630, 0x513021], 119, 7),
                                                   ([0xc98d4d, 0xac6d34], 134, 2), ([0x3a2c27, 0x261b18], 149, 11), ([0x94472f, 0x6e2f20], 164, 13)]
            for (index, bed) in beds.enumerated() {
                let line = s.ridgeLine(seed: bed.2, base: bed.1 + 6, height: 9, rough: 0.05)
                s.land(line, bed.0)
                s.c.stroke(s.outline(line, closed: false), with: .color(.paint(0xfff3dc, 0.22)), lineWidth: 0.7)
                var dice = SceneDice(40 + index)
                for _ in 0 ..< 55 {
                    let x = dice.next(0...320), y = bed.1 + dice.next(7...19), w = dice.next(0.5...3)
                    s.c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: w, height: w * 0.6)), with: .color(.paint(index.isMultiple(of: 2) ? 0x3a2114 : 0xffeccb, 0.22)))
                }
            }
        },
        // Idris: the prophet who drew lines (Muslim 537).
        "lines": { s in
            s.sky([0x20304f, 0x6b6f8c, 0xe9b98a], to: 90); s.stars(60, seed: 8, to: 60)
            s.ridge(seed: 31, base: 86, height: 20, rough: 0.35, [0x6d5a63, 0x9a7a6d], light: 0xffcf9c)
            s.rect(0, 84, 320, 96, s.down([0xd9a673, 0xb67e4c, 0x8c5a34], 84, 180))
            for index in 0 ..< 9 {
                let t = Double(index) / 8, y = 96 + 74 * t * t, w = 0.7 + t * 2.2
                var path = Path(); path.move(to: s.p(26 - t * 40, y))
                for step in 1 ... 40 { let x = 26 - t * 40 + Double(step) * (268 + t * 80) / 40; path.addLine(to: s.p(x, y + sin(Double(step) * 0.9 + t * 7) * 0.7 * (0.4 + t))) }
                s.c.stroke(path, with: .color(.paint(0x5a351d, 0.75)), lineWidth: w)
                s.c.stroke(path.offsetBy(dx: 0, dy: w * 0.8), with: .color(.paint(0xffdcae, 0.6)), lineWidth: w * 0.5)
            }
            s.line(262, 172, 300, 112, 0x3d2414, 4); s.line(261, 171, 299, 111, 0x8a5a34, 1.6)
        },
        // Nuh: the ark on waves like mountains (11:42).
        "ark": { s in
            s.sky([0x121a27, 0x2c3b4d, 0x64788a, 0xa9b4b3], to: 125)
            for (x, y, w, tone, seed) in [(-30.0, 26.0, 190.0, UInt32(0x1a2430), 4), (120, 20, 230, 0x222e3c, 9), (30, 50, 150, 0x33424f, 6), (180, 55, 170, 0x2a3845, 2)] { s.cloud(x, y, w, tone, 0.9, seed: seed, tall: 0.15) }
            var dice = SceneDice(77)
            for _ in 0 ..< 240 { let x = dice.next(-20...340), y = dice.next(0...150), l = dice.next(5...13); s.line(x, y, x - l * 0.28, y + l, 0xcfdde6, 0.45, dice.next(0.12...0.4)) }
            s.glow(212, 84, 70, 0xe7d9b2, 0.4)
            s.waves(118, 34, 105, [0x3c5a6b, 0x223a49], foamed: 0.35, seed: 4)
            s.ship(92, 116, 128, sail: false, wood: [0x9a683c, 0x452917], tilt: -5)
            var top = s; top.c.translateBy(x: 156, y: 116); top.c.rotate(by: .degrees(-5)); top.c.translateBy(x: -156, y: -116)
            top.shape([(122, 101), (128, 82), (194, 82), (200, 101)], top.down([0x8a5a32, 0x5f3a1e], 82, 101))
            top.shape([(119, 84), (130, 72), (192, 72), (203, 84)], top.down([0x5b3820, 0x7a4e2b], 72, 84))
            for index in 0 ..< 5 { top.rect(133 + Double(index) * 13, 88, 6, 7, .color(.paint(0xffc56a, 0.9)), corner: 1) }
            s.waves(140, 26, 120, [0x2c4a5b, 0x162a38], foamed: 0.6, shift: 40, seed: 12)
            s.waves(164, 20, 90, [0x1f3848, 0x0c1a25], foamed: 0.75, shift: 12, seed: 23)
        },
        // Hud: the cloud that Ad took for rain, coming over the dunes of al-Ahqaf (46:24).
        "winds": { s in
            s.sky([0x3a2f38, 0x86604b, 0xdba262, 0xf3cf90], to: 118)
            for (x, y, w, tone, seed) in [(110.0, 30.0, 260.0, UInt32(0x2b2229), 3), (150, 54, 220, 0x3d2d2d, 8), (60, 20, 190, 0x4a3633, 5), (200, 76, 170, 0x5a3f35, 11)] { s.cloud(x, y, w, tone, 0.92, seed: seed, tall: 0.17) }
            var dice = SceneDice(5)
            for _ in 0 ..< 90 {
                let y = dice.next(46...172), x = dice.next(-20...300), l = dice.next(24...88)
                var gust = Path(); gust.move(to: s.p(x, y)); gust.addQuadCurve(to: s.p(x + l, y - 3), control: s.p(x + l / 2, y - dice.next(3...9)))
                s.c.stroke(gust, with: .color(.paint(0xffe3b0, dice.next(0.08...0.3))), lineWidth: dice.next(0.4...1.3))
            }
            s.rect(0, 140, 320, 40, s.down([0xb97a45, 0x7d4b2e], 140, 180))
            s.dune(230, 96, 260, 150, lit: [0xe0a666, 0xb97a45], shade: [0x8c5839, 0x6f4230])
            s.dune(70, 104, 270, 168, lit: [0xecb574, 0xc48449], shade: [0x935d3a, 0x6f4129])
            s.dune(210, 128, 330, 184, lit: [0xf3c283, 0xcf8f52], shade: [0x9c633d, 0x71432a])
            s.dune(16, 146, 250, 190, lit: [0xe9b06d, 0xb87840], shade: [0x7f4c2e, 0x5b3521])
        },
        // Salih: the houses Thamud cut from the rock of al-Hijr (26:149).
        "rockHouses": { s in
            s.sky([0x26355c, 0x7d6f94, 0xf0a878, 0xffd9a0], to: 130); s.stars(45, seed: 2, to: 50); s.moon(48, 36, 7, lit: 0.16)
            s.ridge(seed: 6, base: 132, height: 34, rough: 0.3, [0x9a6a62, 0xc38a66], light: 0xffd6a0)
            var rock = Path(); rock.move(to: s.p(78, 160))
            for (x, y) in [(80.0, 92.0), (90, 58), (112, 38), (146, 30), (182, 26), (218, 32), (246, 48), (262, 78), (270, 160)] { rock.addLine(to: s.p(x, y)) }
            rock.closeSubpath()
            s.c.fill(rock, with: s.across([0x8a4d33, 0xc97e4c, 0xe6a869], 78, 270))
            var inside = s; inside.c.clip(to: rock)
            for index in 0 ..< 16 { let y = 32 + Double(index) * 8.5; var bed = Path(); bed.move(to: s.p(74, y + 4)); bed.addCurve(to: s.p(274, y), control1: s.p(140, y - 5), control2: s.p(200, y + 8)); inside.c.stroke(bed, with: .color(.paint(index.isMultiple(of: 2) ? 0x6b3622 : 0xffd9a4, 0.22)), lineWidth: 1.6) }
            for (x, w, h) in [(104.0, 38.0, 76.0), (156, 50, 98), (220, 34, 66)] {
                s.rect(x, 158 - h, w, h, s.down([0xf0b87d, 0xc98550], 158 - h, 158))
                for step in 0 ..< 5 { let k = Double(step), a = w / 10; s.rect(x + k * a, 158 - h - 3 - k * 2.2, a, 3 + k * 2.2, .color(.paint(0xe6a869))); s.rect(x + w - (k + 1) * a, 158 - h - 3 - k * 2.2, a, 3 + k * 2.2, .color(.paint(0xe6a869))) }
                s.rect(x - 1.5, 158 - h, w + 3, 3, .color(.paint(0xffd9a4))); s.rect(x - 1, 158 - h + 9, w + 2, 2, .color(.paint(0x9a5a35, 0.7)))
                for side in [x + 2, x + w - 6] { s.rect(side, 158 - h + 12, 4, h - 12, s.across([0xffd3a0, 0xb06c40], side, side + 4)) }
                s.shape([(x + w * 0.24, 158 - h * 0.56), (x + w * 0.5, 158 - h * 0.7), (x + w * 0.76, 158 - h * 0.56)], .color(.paint(0xffdcae)))
                s.rect(x + w * 0.32, 158 - h * 0.52, w * 0.36, h * 0.52, s.down([0x1d0f0b, 0x4a2417], 158 - h * 0.52, 158))
            }
            s.rect(0, 156, 320, 24, s.down([0xdd9d63, 0x9c6239], 156, 180)); s.stones(50, seed: 3, from: 158, 0x6b3d25, light: 0xffd9a4)
        },
        // Shuayb: the balance that must not be cut short, before the thicket of al-Aykah (26:176-183).
        "scales": { s in
            s.sky([0x40597a, 0xa9b9b2, 0xf6ddab], to: 130); s.sun(70, 58, 10)
            s.ridge(seed: 22, base: 118, height: 32, rough: 0.6, [0x7f8790, 0xa99f86], light: 0xffe9bd, from: false)
            s.rect(0, 116, 320, 64, s.down([0xb79a63, 0x8a6b3f], 116, 180))
            for (x, h, seed) in [(6.0, 46.0, 1), (32, 58, 2), (58, 44, 3), (262, 50, 4), (290, 62, 5), (316, 48, 6), (236, 40, 7), (84, 36, 8)] { s.tree(x, 134, h, leaf: 0x3c5532, light: 0x7d9654, seed: seed) }
            let gold: [UInt32] = [0xf3cf7c, 0x8d6424]
            s.glow(160, 90, 80, 0xfff0c8, 0.45)
            s.rect(157.6, 52, 4.8, 100, s.across([0x8d6424, 0xf7dd9b, 0x7a5520], 157, 163)); s.shape([(134, 158), (186, 158), (174, 150), (146, 150)], s.down(gold, 150, 158))
            s.c.fill(Path(ellipseIn: CGRect(x: 155.5, y: 44, width: 9, height: 9)), with: s.down(gold, 44, 53))
            s.rect(102, 60, 116, 3.4, s.down([0xfbe3a2, 0x8d6424], 60, 63.4), corner: 1.7)
            for x in [104.0, 216.0] {
                for dx in [-19.0, 0, 19.0] { s.line(x, 63, x + dx, 112, 0x7a5520, 0.7) }
                var pan = Path(); pan.move(to: s.p(x - 23, 112)); pan.addQuadCurve(to: s.p(x + 23, 112), control: s.p(x, 132)); pan.closeSubpath()
                s.c.fill(pan, with: s.across([0x8d6424, 0xf7dd9b, 0x7a5520], x - 23, x + 23))
                var dice = SceneDice(Int(x))
                for _ in 0 ..< 70 { let a = dice.next(-1...1); s.c.fill(Path(ellipseIn: CGRect(x: x + a * 17 - 1, y: 111 - (1 - a * a) * dice.next(0...10), width: 2.4, height: 1.7)), with: .color(.paint(dice.next() > 0.5 ? 0xd9a441 : 0xb67c2a))) }
            }
        },
        // Ibrahim: the star, the moon and the sun he saw set (6:76-79).
        "starMoonSun": { s in
            let third = 320.0 / 3
            for (index, colors) in [[UInt32(0x0a1230), 0x1d2a56, 0x4d4a78], [0x101d3f, 0x34507e, 0x8e9dba], [0x3f78ad, 0xa6cbd6, 0xffe2a6]].enumerated() {
                s.rect(Double(index) * third, 0, third + 0.5, 150, s.down(colors, 0, 140))
            }
            var night = s; night.c.clip(to: Path(CGRect(x: 0, y: 0, width: third * 2, height: 150)))
            night.stars(150, seed: 14, to: 120); s.star(52, 58, 3.6); s.moon(160, 56, 13, lit: 0.97); s.sun(268, 56, 12)
            for x in [third, third * 2] { s.rect(x - 9, 0, 18, 150, .linearGradient(Gradient(colors: [.paint(0xffffff, 0), .paint(0xffffff, 0.07), .paint(0xffffff, 0)]), startPoint: s.p(x - 9, 0), endPoint: s.p(x + 9, 0))) }
            // Each has its own setting: the arc it goes down by.
            for x in [52.0, 160, 268] { var path = Path(); path.move(to: s.p(x + 13, 66)); path.addQuadCurve(to: s.p(x + 34, 118), control: s.p(x + 32, 80)); s.c.stroke(path, with: .color(.paint(0xffffff, 0.45)), style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [0.5, 4])) }
            s.ridge(seed: 17, base: 142, height: 26, rough: 0.55, [0x2f3350, 0x23263e], light: 0xb9b6d8, strength: 0.22)
            s.ridge(seed: 41, base: 166, height: 22, rough: 0.2, [0x232338, 0x14141f])
        },
        // The fire that was told to be coolness and peace (21:69).
        "fire": { s in
            s.sky([0x130d16, 0x35191c, 0x7a3320], to: 160); s.stars(50, seed: 21, to: 60)
            s.ridge(seed: 9, base: 134, height: 22, rough: 0.5, [0x2a1718, 0x1c1012])
            s.rect(0, 132, 320, 48, s.down([0x5a2c1c, 0x24120d], 132, 180)); s.glow(160, 128, 150, 0xff7a2b, 0.6)
            var dice = SceneDice(6)
            for index in 0 ..< 46 { let x = 74 + dice.next() * 172, a = dice.next(-0.45...0.45), l = dice.next(18...38), y = 152 - dice.next() * 12; s.line(x - l * cos(a) / 2, y - l * sin(a) / 2, x + l * cos(a) / 2, y + l * sin(a) / 2, index.isMultiple(of: 3) ? 0x5a3018 : 0x2a150c, dice.next(2.4...4.6)) }
            for (layer, tones) in [([0xc7341a, 0x7c1b12] as [UInt32], 1.0), ([0xf4701f, 0xc7341a], 0.8), ([0xffb03a, 0xf4701f], 0.58), ([0xffe9a0, 0xffb03a], 0.34)].enumerated() {
                var fire = SceneDice(90 + layer * 7)
                for index in 0 ..< 15 {
                    let x = 160 + (Double(index) - 7) * 12 * tones.1 + fire.next(-4...4), near = 1 - abs(x - 160) / 104
                    let h = (34 + 92 * near) * tones.1 * fire.next(0.6...1.08), w = (15 + 9 * near) * (0.62 + tones.1 * 0.4), sway = fire.next(-9...9)
                    var flame = Path(); flame.move(to: s.p(x - w / 2, 150))
                    flame.addCurve(to: s.p(x + sway, 150 - h), control1: s.p(x - w * 0.95, 150 - h * 0.42), control2: s.p(x + sway - w * 0.12, 150 - h * 0.62))
                    flame.addCurve(to: s.p(x + w / 2, 150), control1: s.p(x + sway + w * 0.2, 150 - h * 0.58), control2: s.p(x + w * 0.95, 150 - h * 0.36)); flame.closeSubpath()
                    s.c.fill(flame, with: .linearGradient(Gradient(colors: [.paint(tones.0[0], 0.55), .paint(tones.0[0], 0.95), .paint(tones.0[1], 0.9)]), startPoint: s.p(x, 150 - h), endPoint: s.p(x, 150)))
                }
            }
            for _ in 0 ..< 60 { let x = 160 + dice.next(-1...1) * 90, y = dice.next(6...110); s.c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.3, height: 1.3)), with: .color(.paint(0xffc56a, dice.next(0.3...0.95)))) }
        },
        // Lut: the low salt plain on a road still travelled (15:76).
        "saltPlain": { s in
            s.sky([0x5b4a56, 0xb07f69, 0xeab98a, 0xf7dcae], to: 104)
            s.ridge(seed: 14, base: 98, height: 42, rough: 0.62, [0x8d6f77, 0xb58d80], light: 0xffe0b4)
            s.ridge(seed: 5, base: 106, height: 20, rough: 0.5, [0x7a5a5a, 0x94705f], light: 0xffcf9c)
            s.water(104, [0xe3bd98, 0x9fb0ab, 0x5f8a90], light: 0xfff0d2, seed: 9, count: 60); s.mist(104, 26, 0xffeccb, 0.55)
            var dice = SceneDice(19)
            for _ in 0 ..< 60 {
                let near = dice.next(), x = dice.next(-10...320), y = 118 + near * 56, w = 8 + near * 34
                s.c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: w, height: w * 0.2)), with: .color(.paint(0xfffaf0, 0.55 + near * 0.35))); s.c.stroke(Path(ellipseIn: CGRect(x: x, y: y + w * 0.05, width: w, height: w * 0.2)), with: .color(.paint(0x3f6e76, 0.28)), lineWidth: 0.7)
            }
            for (x, y, h) in [(38.0, 150.0, 30.0), (54, 154, 19), (262, 146, 25), (281, 152, 38), (300, 156, 20)] { s.shape([(x - h * 0.3, y), (x - h * 0.18, y - h * 0.7), (x + h * 0.02, y - h), (x + h * 0.17, y - h * 0.62), (x + h * 0.32, y)], s.across([0xfffaf0, 0xcfc6b8, 0x958f8a], x - h * 0.3, x + h * 0.32)) }
        },
        // Ibrahim and Ismail: the foundations of the House, raised course by course (2:127).
        "foundations": { s in
            s.sky([0x5e7ea6, 0xc3d2cf, 0xffe3b1], to: 120); s.sun(262, 48, 9)
            s.ridge(seed: 28, base: 108, height: 56, rough: 0.75, [0x6d5b58, 0x9a7d68], light: 0xffe0b0); s.ridge(seed: 7, base: 122, height: 34, rough: 0.7, [0x5b4640, 0x86664f], light: 0xffd09a)
            s.rect(0, 120, 320, 60, s.down([0xd8b585, 0xa87f52], 120, 180)); s.stones(90, seed: 8, from: 124, 0x7d5c3d, light: 0xffeccb)
            s.c.fill(Path(ellipseIn: CGRect(x: 86, y: 146, width: 160, height: 18)), with: .color(.paint(0x3a2414, 0.28)))
            let stone: [UInt32] = [0x9c8a78, 0x8a7766, 0xa99885, 0x7d6b5c]
            s.masonry(98, 98, 128, 56, course: 8, stone, joint: 0x3a2a20)
            s.shape([(226, 98), (246, 90), (246, 145), (226, 154)], s.down([0x6a5849, 0x54443a], 90, 154)); s.shape([(98, 98), (118, 90), (246, 90), (226, 98)], .color(.paint(0xc7b7a2)))
            s.shape([(106, 96.5), (121, 91.5), (238, 91.5), (222, 96.5)], .color(.paint(0x5b4a3d)))
            s.masonry(98, 90, 44, 8, course: 8, stone, joint: 0x3a2a20, seed: 3); s.masonry(98, 82, 20, 8, course: 8, stone, joint: 0x3a2a20, seed: 5)
            for (x, y, w) in [(60.0, 156.0, 22.0), (42, 162, 17), (252, 160, 24), (274, 154, 15)] { s.rect(x, y, w, w * 0.45, s.down([0xb7a692, 0x7d6b5c], y, y + w * 0.45), corner: 1); s.shape([(x, y), (x + 5, y - 4), (x + w + 5, y - 4), (x + w, y)], .color(.paint(0xd0c1ac))) }
        },
        // Ishaq: the land that was blessed (21:71).
        "olives": { s in
            s.sky([0x587fa8, 0xbad3d3, 0xffe7b8], to: 108); s.sun(76, 50, 9); s.cloud(180, 40, 90, 0xfff6e2, 0.6, seed: 5); s.cloud(240, 28, 70, 0xffffff, 0.5, seed: 8)
            s.ridge(seed: 3, base: 96, height: 24, rough: 0.2, [0x8ea6a2, 0xa3b08d]); s.ridge(seed: 15, base: 116, height: 26, rough: 0.15, [0x93a56b, 0x7f9155], light: 0xffeeb0, from: false, strength: 0.25)
            for index in 0 ..< 5 { let y = 122 + Double(index) * 11.5; let line = s.ridgeLine(seed: 50 + index, base: y, height: 6, rough: 0.1); s.land(line, index.isMultiple(of: 2) ? [0xb6a669, 0x9a8a4c] : [0x8f9b58, 0x75823f]); s.c.stroke(s.outline(line, closed: false), with: .color(.paint(0xf6ecd0, 0.75)), style: StrokeStyle(lineWidth: 1.6, dash: [4, 0.8])) }
            var dice = SceneDice(12); for index in 0 ..< 16 { let row = Double(index / 4), h = 17 + row * 8; s.tree(18 + dice.next() * 26 + Double(index % 4) * 80, 124 + row * 13, h, leaf: 0x5d6f45, light: 0xa9b783, seed: index + 3) }
        },
        // Yaqub: the tents of the desert he was brought in from (12:100).
        "tents": { s in
            s.sky([0x0b1330, 0x243062, 0x6d5a86, 0xc98a7a], to: 132); s.stars(190, seed: 33, to: 116); s.moon(250, 40, 9, lit: 0.13)
            s.ridge(seed: 10, base: 126, height: 24, rough: 0.35, [0x47406a, 0x5d4c69]); s.dune(250, 112, 280, 160, lit: [0x8a6a72, 0x6b4f5a], shade: [0x4a3a52, 0x382c42]); s.dune(60, 120, 300, 172, lit: [0x9a7470, 0x6f5055], shade: [0x4f3b4c, 0x35283a])
            s.rect(0, 150, 320, 30, s.down([0x6b4c4d, 0x33232c], 150, 180))
            s.tent(196, 150, 54, 0x2b2028, side: 0x120c12); s.tent(60, 156, 74, 0x33262a, side: 0x120c12, lit: true); s.tent(140, 162, 60, 0x2b1f24, side: 0x120c12, lit: true)
            s.glow(124, 166, 34, 0xff9a3c, 0.85); for (dx, h) in [(-3.0, 8.0), (0, 13), (3, 9)] { var f = Path(); f.move(to: s.p(124 + dx - 2.4, 167)); f.addQuadCurve(to: s.p(124 + dx, 167 - h), control: s.p(124 + dx - 3, 160)); f.addQuadCurve(to: s.p(124 + dx + 2.4, 167), control: s.p(124 + dx + 3, 160)); s.c.fill(f, with: .color(.paint(dx == 0 ? 0xffe39a : 0xff9a3c))) }
        },
        // Yusuf: eleven stars, the sun and the moon, over the well (12:4, 12:10).
        "wellAndStars": { s in
            s.sky([0x10163a, 0x2d3270, 0x7a5a8c, 0xe39a7c], to: 140); s.stars(80, seed: 44, to: 110, bright: 0.45)
            for index in 0 ..< 11 { let t = Double(index) / 10, a = .pi * (1.06 + 0.88 * t); s.star(160 + cos(a) * 112, 104 + sin(a) * 82, index.isMultiple(of: 2) ? 2.6 : 2) }
            s.sun(124, 62, 9); s.moon(196, 62, 9, lit: 0.22)
            s.ridge(seed: 18, base: 136, height: 26, rough: 0.4, [0x5a4468, 0x7a5666]); s.rect(0, 132, 320, 48, s.down([0x8d6257, 0x4a3038], 132, 180)); s.stones(60, seed: 18, from: 138, 0x3d2830, light: 0xd9a58a)
            s.c.fill(Path(ellipseIn: CGRect(x: 118, y: 158, width: 84, height: 15)), with: .color(.paint(0x1a0f16, 0.35)))
            s.masonry(126, 138, 68, 27, course: 6.6, [0xa27a68, 0x8a6457, 0xb58c77, 0x775347], joint: 0x2a1a1c)
            s.c.fill(Path(ellipseIn: CGRect(x: 124, y: 130, width: 72, height: 16)), with: .color(.paint(0xc79a80))); s.c.fill(Path(ellipseIn: CGRect(x: 131, y: 132.5, width: 58, height: 11)), with: s.down([0x0c0810, 0x33222c], 132, 144))
            s.line(134, 140, 138, 104, 0x3a2418, 2.4); s.line(186, 140, 182, 104, 0x3a2418, 2.4); s.line(133, 106, 187, 106, 0x5a3a24, 2.8); s.line(160, 106, 160, 138, 0xd9c09a, 0.9)
        },
        // Ayyub: the spring that rose at the stroke of his foot (38:42).
        "spring": { s in
            s.sky([0x6d93b0, 0xd3dfd0, 0xffe9bd], to: 110); s.sun(58, 44, 8)
            s.ridge(seed: 26, base: 106, height: 40, rough: 0.7, [0x9a8a80, 0xb79f82], light: 0xfff0cd, from: false); s.rect(0, 104, 320, 76, s.down([0xcfa873, 0x9c7244], 104, 180))
            for (x, y, w, h) in [(92.0, 126.0, 60.0, 44.0), (168, 126, 66, 52), (128, 116, 70, 40)] { s.shape([(x, y), (x + w * 0.12, y - h * 0.7), (x + w * 0.42, y - h), (x + w * 0.78, y - h * 0.8), (x + w, y)], s.across([0x6b5444, 0xa88768, 0xd9b88e], x, x + w)); s.shape([(x + w * 0.42, y - h), (x + w * 0.5, y - h * 0.4), (x + w * 0.4, y), (x + w, y), (x + w * 0.78, y - h * 0.8)], .color(.paint(0xe8c89c, 0.45))) }
            var stream = Path(); stream.move(to: s.p(154, 124)); stream.addCurve(to: s.p(60, 180), control1: s.p(140, 142), control2: s.p(118, 150)); stream.addLine(to: s.p(236, 180)); stream.addCurve(to: s.p(172, 124), control1: s.p(214, 152), control2: s.p(184, 142)); stream.closeSubpath()
            s.c.fill(stream, with: s.down([0xbfe3e4, 0x4d9aa8, 0x2b6d80], 122, 180))
            var clip = s; clip.c.clip(to: stream); var dice = SceneDice(2); for _ in 0 ..< 60 { let y = dice.next(126...179), x = 160 + dice.next(-1...1) * (y - 116) * 1.4; clip.line(x, y, x + dice.next(4...16), y, 0xffffff, 0.7, dice.next(0.2...0.7)) }
            s.glow(163, 124, 34, 0xe8f7f6, 0.7)
            for index in 0 ..< 26 { let a = dice.next(-1...1), h = 17 * (1 - a * a * 0.6) * dice.next(0.6...1.1); var jet = Path(); jet.move(to: s.p(163 + a * 5, 127)); jet.addQuadCurve(to: s.p(163 + a * 25, 131), control: s.p(163 + a * 13, 127 - h * 1.6)); s.c.stroke(jet, with: .color(.paint(index.isMultiple(of: 2) ? 0xffffff : 0xa9dbe0, 0.7)), lineWidth: dice.next(0.7...2)) }
            s.reeds(40, 90, 162, 26, 0x5f7f3c, seed: 5); s.reeds(228, 296, 164, 30, 0x6f8f45, seed: 9)
        },
        // Yunus: the laden ship, by night (37:140).
        "shipNight": { s in
            s.sky([0x050a18, 0x111d38, 0x2f4562], to: 118); s.stars(120, seed: 51, to: 100, bright: 0.8); s.moon(74, 36, 8, lit: 0.1)
            for (x, y, w, seed) in [(170.0, 34.0, 170.0, 4), (210, 60, 130, 7)] { s.cloud(x, y, w, 0x0c1426, 0.85, seed: seed, tall: 0.16) }
            s.waves(112, 16, 80, [0x24435d, 0x15283c], foamed: 0.3, seed: 8); s.glow(160, 96, 50, 0xffbe6b, 0.35); s.ship(108, 114, 104, wood: [0x6f4a2c, 0x2f1c10], cloth: [0xcdbb9a, 0x8a7a60], tilt: 4); s.star(196, 92, 1.7, 0xffc56a)
            s.waves(130, 20, 96, [0x1c3850, 0x0d1c2c], foamed: 0.5, shift: 30, seed: 3); s.waves(154, 18, 76, [0x122a3e, 0x060f1a], foamed: 0.6, shift: 8, seed: 15)
        },
    ]
}
#endif
