import SwiftUI

#if os(iOS)
// Drawings the articles needed that no chart could be: the shadow that begins Asr, the two dawns, the first
// crescent, the masjids from above, a page of the mushaf and its marks, and the parts of the body, the ground and
// the sky that a sign speaks of. As in FigureNature.swift, a measure drawn is true to one scale or the note says so.

enum FigureDrawing: String, Equatable, CaseIterable {
    case asrShadow, twoDawns, crescentEvenings, nabawiPlan, aqsaPlan, kabahParts, mushafPage
    case brainMap, eyeCut, cosmicWeb, spiderWeb, slopeSlide, fireWhirl, coalLayers
    case sutrahPlan, hillWords, sharedDish, threeShirts, nuhPromise, oneHouse

    var height: Double {
        switch self {
        case .asrShadow: return 190; case .twoDawns: return 172; case .crescentEvenings: return 178; case .nabawiPlan: return 268; case .aqsaPlan: return 330; case .kabahParts: return 236; case .mushafPage: return 300
        case .brainMap: return 214; case .eyeCut: return 176; case .cosmicWeb: return 196; case .spiderWeb: return 220; case .slopeSlide: return 178; case .fireWhirl: return 220; case .coalLayers: return 214
        case .sutrahPlan: return 216; case .hillWords: return 170; case .sharedDish: return 176; case .threeShirts: return 178; case .nuhPromise: return 196; case .oneHouse: return 164
        }
    }

    var words: String {
        switch self {
        case .asrShadow: return "A stick at noon with a short shadow. Asr begins when the shadow has grown by the stick\u{2019}s own length; the Ḥanafī school waits until it has grown by twice that."
        case .twoDawns: return "The false dawn stands up from the horizon like a column and fades. The true dawn spreads along the horizon and grows, and with it Fajr begins."
        case .crescentEvenings: return "Three evenings in the west just after sunset. On the first the moon sets with the sun and cannot be seen. On the second a thin crescent stands low. On the third it is thicker and higher."
        case .nabawiPlan: return "The Prophet\u{2019}s masjid from above, the qiblah at the top: his house on the left, the pulpit on the right, the Rawḍah between them, and the Ṣuffah at the back."
        case .aqsaPlan: return "The whole walled ground of al-Masjid al-Aqṣā from above: the Qiblī prayer hall at its south, the Dome of the Rock at its middle, and gates in its walls."
        case .kabahParts: return "The Kaʿbah and its parts: the Black Stone in its eastern corner, the door above the ground, the covering, the spout, and the Ḥijr."
        case .mushafPage: return "A page of the muṣḥaf with its marks: the sūrah\u{2019}s heading, the basmalah, the number that ends an āyah, a pausing mark, a mark of prostration and a mark of a quarter."
        case .brainMap: return "The brain from the side: the front plans and chooses, the top feels touch, the side hears, the back sees, the cerebellum keeps balance, and the brainstem keeps the breath and the heart."
        case .eyeCut: return "The eye cut through: light passes the cornea and the lens to the retina at the back. A cataract is the lens grown cloudy."
        case .cosmicWeb: return "Galaxies strung along threads, the threads meeting in clusters, with great empty spaces between."
        case .spiderWeb: return "A web: a frame, spokes, and a sticky spiral."
        case .slopeSlide: return "A slope soaked by rain, its upper layer sliding over the firm rock beneath."
        case .fireWhirl: return "Air drawn in from all sides turns as it rises, and carries the flame up in a column."
        case .coalLayers: return "Green plants buried become peat, then brown coal, then black coal, as the ground above grows heavier."
        case .sutrahPlan: return "A place of prayer from above. A bag stands in front of the mat, no more than about three cubits from the feet. A path beyond the bag is open to anyone. A path between the mat and the bag is not."
        case .hillWords: return "A road over a hill. Where the land rises, Allāhu akbar. Where it falls, Subḥāna llāh."
        case .sharedDish: return "A shared dish from above. The edge, all the way round, is where to eat from. The middle, where the blessing comes down, is left until last."
        case .threeShirts: return "Three shirts: the first stained with false blood, the second torn from the back, the third whole."
        case .nuhPromise: return "A valley under rain. Around it stand the five things promised to those who ask forgiveness: rain, wealth, sons, gardens and rivers."
        case .oneHouse: return "A town in the dark with one house lit, and a road leaving it towards the first light of morning."
        }
    }
}

struct FigureDrawingView: View {
    let drawing: FigureDrawing

    var body: some View {
        Canvas { context, size in
            var inner = context; inner.scaleBy(x: size.width / 320, y: size.width / 320)
            DrawingPainter(s: ScenePainter(c: inner), h: drawing.height).draw(drawing)
        }
        .aspectRatio(320 / drawing.height, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement().accessibilityLabel(Text(verbatim: drawing.words))
    }
}

private struct DrawingPainter {
    let s: ScenePainter
    let h: Double

    // MARK: Its pens

    private func say(_ text: String, _ x: Double, _ y: Double, _ size: Double = 10, _ hex: UInt32 = 0xffffff, _ weight: Font.Weight = .bold, _ anchor: UnitPoint = .leading, plate: UInt32? = nil) {
        let words = s.c.resolve(Text(verbatim: text).font(.system(size: size, weight: weight)).foregroundColor(.paint(hex)))
        if let plate {
            let box = words.measure(in: CGSize(width: 320, height: 60)), left = x - box.width * anchor.x
            s.c.fill(Path(roundedRect: CGRect(x: left - 6, y: y - box.height / 2 - 2, width: box.width + 12, height: box.height + 4), cornerRadius: min(box.height / 2 + 2, 10)), with: .color(.paint(plate, 0.86)))
        }
        s.c.draw(words, at: s.p(x, y), anchor: anchor)
    }
    private func line(_ points: [(Double, Double)], _ hex: UInt32, _ width: Double = 1.5, _ alpha: Double = 1, dash: [CGFloat] = []) {
        s.c.stroke(s.outline(points, closed: false), with: .color(.paint(hex, alpha)), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round, dash: dash))
    }
    private func arrow(_ from: (Double, Double), _ to: (Double, Double), bend: (Double, Double)? = nil, _ hex: UInt32, _ width: Double = 2, _ alpha: Double = 1) {
        let by = bend ?? ((from.0 + to.0) / 2, (from.1 + to.1) / 2)
        var path = Path(); path.move(to: s.p(from.0, from.1)); path.addQuadCurve(to: s.p(to.0, to.1), control: s.p(by.0, by.1))
        s.c.stroke(path, with: .color(.paint(hex, alpha)), style: StrokeStyle(lineWidth: width, lineCap: .round))
        let a = atan2(to.1 - by.1, to.0 - by.0), r = width * 2.6
        s.shape([(to.0 + cos(a) * r, to.1 + sin(a) * r), (to.0 + cos(a + 2.3) * r, to.1 + sin(a + 2.3) * r), (to.0 + cos(a - 2.3) * r, to.1 + sin(a - 2.3) * r)], .color(.paint(hex, alpha)))
    }
    private func disc(_ x: Double, _ y: Double, _ r: Double, _ fill: GraphicsContext.Shading) { s.c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: fill) }
    private func box(_ x: Double, _ y: Double, _ w: Double, _ t: Double, _ hex: UInt32, _ alpha: Double = 1, corner: Double = 2) { s.c.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: t), cornerRadius: corner), with: .color(.paint(hex, alpha))) }
    private func curve(_ start: (Double, Double), _ parts: [[Double]]) -> Path {
        var path = Path(); path.move(to: s.p(start.0, start.1))
        for q in parts { path.addCurve(to: s.p(q[4], q[5]), control1: s.p(q[0], q[1]), control2: s.p(q[2], q[3])) }
        return path
    }

    func draw(_ drawing: FigureDrawing) {
        switch drawing {
        case .asrShadow: asrShadow()
        case .twoDawns: twoDawns()
        case .crescentEvenings: crescentEvenings()
        case .nabawiPlan: nabawiPlan()
        case .aqsaPlan: aqsaPlan()
        case .kabahParts: kabahParts()
        case .mushafPage: mushafPage()
        case .brainMap: brainMap()
        case .eyeCut: eyeCut()
        case .cosmicWeb: cosmicWeb()
        case .spiderWeb: spiderWeb()
        case .slopeSlide: slopeSlide()
        case .fireWhirl: fireWhirl()
        case .coalLayers: coalLayers()
        case .sutrahPlan: sutrahPlan()
        case .hillWords: hillWords()
        case .sharedDish: sharedDish()
        case .threeShirts: threeShirts()
        case .nuhPromise: nuhPromise()
        case .oneHouse: oneHouse()
        }
    }

    // MARK: The hours of prayer

    /// A stick 62 units tall whose noon shadow is 18: Asr at 18 + 62, and at 18 + 124 for the Hanafi school. The
    /// sun stands on the line from each shadow's tip through the stick's top.
    private func asrShadow() {
        let foot = 132.0, x = 128.0, tall = 62.0
        s.rect(0, 0, 320, foot, s.down([0x8ec7dd, 0xf4ecd2], 0, foot)); s.rect(0, foot, 320, h - foot, s.down([0xe8cf98, 0xcfa964], foot, h))
        for (shade, hex) in [(142.0, 0xc9824a as UInt32), (80, 0xd9962e), (18, 0xf0b63c)] {
            let slope = tall / shade, reach = min((foot - tall - 20) / slope, 112), sun = (x - reach, foot - tall - reach * slope)
            line([(x + shade, foot), sun], hex, 1.1, 0.75, dash: [4, 3]); s.glow(sun.0, sun.1, 17, hex, 0.45); disc(sun.0, sun.1, 8.5, .color(.paint(hex)))
        }
        for (row, part) in [(18.0, "Nūn: at its shortest", 0x5d4014 as UInt32), (80, "Asr: one stick longer", 0x7d4f10), (142, "Ḥanafī: two longer", 0x7a3519)].enumerated() {
            let y = foot + 9 + Double(row) * 16.5
            box(x, y - 3, part.0, 6, 0x4a3a22, 0.75, corner: 3); say(part.1, x - 9, y, 9.8, part.2, .bold, .trailing)
            if row > 0 { line([(x + 18, y - 5), (x + 18, y + 5)], 0xffffff, 1.3); if row == 2 { line([(x + 80, y - 5), (x + 80, y + 5)], 0xffffff, 1.3) } }
        }
        box(x - 3, foot - tall, 6, tall + 3, 0x5b3a20, corner: 2.5)
        say("a stick", x + 9, foot - tall + 8, 9.5, 0x4a3420, .semibold)
    }

    private func twoDawns() {
        for (index, name) in ["The false dawn", "The true dawn"].enumerated() {
            let left = Double(index) * 162, mid = left + 79, ground = 122.0
            var part = s.c; part.clip(to: Path(CGRect(x: left, y: 0, width: 158, height: h)))
            let p = ScenePainter(c: part)
            p.rect(left, 0, 158, ground, p.down(index == 0 ? [0x060b20, 0x111c42] : [0x0c1636, 0x33467e], 0, ground)); p.stars(index == 0 ? 90 : 34, seed: 5 + index, to: 96)
            if index == 0 {
                var soft = part; soft.addFilter(.blur(radius: 7))
                soft.fill(s.outline([(mid - 13, ground), (mid + 5, 16), (mid + 17, 18), (mid + 21, ground)]), with: .linearGradient(Gradient(colors: [.paint(0xdfe6ff, 0.05), .paint(0xe6ecff, 0.72)]), startPoint: s.p(0, 14), endPoint: s.p(0, ground)))
            } else {
                p.rect(left, 66, 158, ground - 66, .linearGradient(Gradient(colors: [.paint(0xf3b27a, 0), .paint(0xf6c58e, 0.75), .paint(0xfdeccb, 1)]), startPoint: s.p(0, 66), endPoint: s.p(0, ground)))
            }
            p.shape([(left, ground), (left + 40, ground - 5), (left + 90, ground - 1), (left + 130, ground - 7), (left + 158, ground - 2), (left + 158, h), (left, h)], .color(.paint(0x0b0f1c)))
            say(name, mid, 135, 11.5, 0xffffff, .heavy, .center)
            say(index == 0 ? "stands up, then fades" : "spreads along the horizon", mid, 148.5, 9.3, 0xc3cbe2, .medium, .center)
            say(index == 0 ? "still night: you may eat" : "Fajr is in: the fast begins", mid, 160, 9.3, index == 0 ? 0xa9c7ff : 0xffd79a, .semibold, .center)
        }
        s.rect(158, 0, 4, h, .color(.paint(0x000000)))
    }

    private func crescentEvenings() {
        let ground = 128.0
        for index in 0 ..< 3 {
            let left = Double(index) * 107.5, mid = left + 52.5
            var part = s.c; part.clip(to: Path(CGRect(x: left, y: 0, width: 105, height: h)))
            let p = ScenePainter(c: part)
            p.rect(left, 0, 105, ground, p.down([0x27366e, 0x7d6a9a, 0xf0a868, 0xffd9a0], 0, ground)); p.glow(mid + 14, ground + 8, 46, 0xffc070, 0.7)
            // The moon follows the sun down; each evening it stands about twelve degrees further from it.
            let sun = (mid + 14, ground + 12.0)
            if index > 0 {
                let away = Double(index) * 38, moon = (sun.0 - away * 0.34, sun.1 - away * 1.0), r = 9.5
                line([(sun.0 - 3, sun.1 - 8), (moon.0 + 3.6, moon.1 + r + 2)], 0xffffff, 1, 0.55, dash: [3, 3])
                // Lit on the side the sun is on.
                var lit = part; lit.clip(to: Path(ellipseIn: CGRect(x: moon.0 - r, y: moon.1 - r, width: r * 2, height: r * 2)))
                lit.fill(Path(CGRect(x: moon.0 - r, y: moon.1 - r, width: r * 2, height: r * 2)), with: .color(.paint(0xfff6dc)))
                let slip = index == 1 ? 2.3 : 5.0
                lit.fill(Path(ellipseIn: CGRect(x: moon.0 - r - slip * 0.34, y: moon.1 - r - slip * 0.94, width: r * 2, height: r * 2)), with: .color(.paint(index == 1 ? 0x9a7e9c : 0x5d5a92)))
            }
            p.shape([(left, ground), (left + 30, ground - 3), (left + 74, ground + 1), (left + 105, ground - 4), (left + 105, h), (left, h)], .color(.paint(0x1a1626)))
            say(["The new moon", "The next evening", "The one after"][index], mid, ground + 14, 10, 0xffffff, .heavy, .center)
            say(["sets with the sun", "a thin crescent, low", "thicker and higher"][index], mid, ground + 26.5, 8.6, 0xcfc6dc, .medium, .center)
            say(["not seen", "the month begins", "an hour and more"][index], mid, ground + 38, 8.6, [0xff9d8a, 0xffd98f, 0xcfc6dc][index], .semibold, .center)
        }
        for x in [105.0, 212.5] { s.rect(x, 0, 2.5, h, .color(.paint(0x000000))) }
    }

    // MARK: The masjids

    /// As the reports describe it after the qiblah was turned: not a survey, so nothing on it is given in metres but its size.
    private func nabawiPlan() {
        s.rect(0, 0, 320, h, s.down([0xe9d6ab, 0xd8bd84], 0, h))
        let x = 62.0, y = 34.0, w = 196.0, t = 196.0
        box(x, y, w, t, 0xf4e9cd, corner: 3)
        // The roof of palm over the front rows, on trunks.
        box(x + 4, y + 4, w - 8, 66, 0xa9b56b, 0.55); for row in 0 ..< 3 { for column in 0 ..< 9 where row != 1 || column > 5 { disc(x + 16 + Double(column) * 20.5, y + 14 + Double(row) * 23, 2.6, .color(.paint(0x7a5230))) } }
        box(x + 4, y + t - 42, w - 8, 38, 0xc9b27a, 0.7)
        s.c.stroke(Path(roundedRect: CGRect(x: x, y: y, width: w, height: t), cornerRadius: 3), with: .color(.paint(0x8a6238)), lineWidth: 5)
        // The way to Makkah: south, so the east is on the left.
        arrow((160, 26), (160, 11), 0x2a8f86, 2.6); say("the qiblah, south", 170, 17, 9.5, 0x1c645d, .bold)
        // The Rawdah, between his house and his pulpit.
        box(x + 3, y + 6, 112, 58, 0x2a8f86, 0.4); s.c.stroke(Path(roundedRect: CGRect(x: x + 3, y: y + 6, width: 112, height: 58), cornerRadius: 4), with: .color(.paint(0x1c645d)), style: StrokeStyle(lineWidth: 1.6, dash: [4, 3]))
        say("The Rawḍah", x + 59, y + 32, 11.5, 0x0e3f3a, .heavy, .center); say("a garden of Paradise", x + 59, y + 46, 9, 0x17524c, .semibold, .center)
        box(x + 116, y + 12, 11, 24, 0x7a4a22); say("Pulpit", x + 132, y + 24, 9.5, 0x4a2d14, .bold)
        // The rooms of his wives, along the east wall.
        for room in 0 ..< 5 { box(26, y + 6 + Double(room) * 27, 33, 23, room == 0 ? 0xc98a52 : 0xd7b27c, corner: 2) }
        say("ʿĀʾishah\u{2019}s", 42.5, y + 13.5, 7.6, 0x3b210e, .bold, .center); say("room", 42.5, y + 22, 7.6, 0x3b210e, .bold, .center)
        say("His wives\u{2019}", 5, y + 154, 8.8, 0x5a3d1c, .semibold); say("rooms", 5, y + 164, 8.8, 0x5a3d1c, .semibold)
        say("The open court", 160, y + 112, 10.5, 0x7a6236, .semibold, .center)
        say("The Ṣuffah", 160, y + t - 28, 11, 0x4a3414, .heavy, .center); say("where the poor of the Companions stayed", 160, y + t - 16, 8.6, 0x5f4722, .semibold, .center)
        // The doors: the wall is cut.
        for (dx, dy, dw, dt) in [(x - 3, y + 84, 6.0, 20.0), (x + w - 3, y + 96, 6, 24)] { box(dx, dy, dw, dt, 0xe9d6ab, corner: 0) }
        say("Door", x + w + 8, y + 108, 9, 0x5a3d1c, .semibold); say("east", 10, 14, 8.5, 0x7a6236, .semibold); say("west", 310, 14, 8.5, 0x7a6236, .semibold, .trailing)
        say("Palm trunks for pillars, palm branches for a roof", 160, h - 20, 9.5, 0x5a3d1c, .semibold, .center); say("about 50 metres each way after Khaybar", 160, h - 8.5, 9, 0x7a6236, .medium, .center)
    }

    /// True to scale: 491 m on the west, 462 on the east, 310 on the north and 281 on the south.
    private func aqsaPlan() {
        s.rect(0, 0, 320, h, s.down([0xdccba0, 0xcdb786], 0, h))
        let k = 0.585, top = 22.0, left = 66.0
        let nw = (left, top), ne = (left + 310 * k, top + 6), se = (left + 297 * k, top + 462 * k + 4), sw = (left + 16 * k, top + 491 * k)
        s.shape([nw, ne, se, sw], .linearGradient(Gradient(colors: [.paint(0xa9bd7a), .paint(0x93aa66)]), startPoint: s.p(0, top), endPoint: s.p(0, h)))
        var dice = SceneDice(12)
        for _ in 0 ..< 46 { let x = dice.next(76...236), y = dice.next(34...300); if abs(x - 148) > 50 || y < 90 || (y > 190 && y < 246 && abs(x - 148) > 30) { disc(x, y, dice.next(2.2...3.8), .color(.paint(0x5d7f3c, 0.9))) } }
        s.c.stroke(s.outline([nw, ne, se, sw]), with: .color(.paint(0x7a6443)), lineWidth: 4.5)
        // The raised court and the Dome on it.
        s.shape([(104, 104), (196, 104), (192, 192), (106, 194)], .color(.paint(0xe9e0c8)))
        let dome = (146.0, 146.0); var eight: [(Double, Double)] = []
        for side in 0 ..< 8 { let a = (Double(side) + 0.5) * .pi / 4; eight.append((dome.0 + cos(a) * 16.5, dome.1 + sin(a) * 16.5)) }
        s.shape(eight, .color(.paint(0x2f6f96))); disc(dome.0, dome.1, 9, s.down([0xf2cf6a, 0xc08a2a], dome.1 - 9, dome.1 + 9))
        say("Dome of the Rock", dome.0, dome.1 + 27, 9.6, 0x33291a, .bold, .center)
        // The Qibli hall, against the southern wall.
        box(112, 246, 34, 50, 0xb9a886, corner: 2); box(118, 252, 22, 40, 0xa3916c, corner: 1); disc(129, 285, 6.5, s.down([0x8d99a3, 0x5d6972], 278, 292))
        say("The Qiblī hall", 129, 238, 9.8, 0x2c2415, .heavy, .center)
        s.c.stroke(Path(roundedRect: CGRect(x: 197, y: 262, width: 36, height: 30), cornerRadius: 2), with: .color(.paint(0x5b4a2e)), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])); say("Marwānī", 250, 272, 9, 0x4a3a20, .bold); say("below ground", 250, 282, 8, 0x4a3a20, .semibold)
        // The walls.
        line([(75, 236), (77, 272)], 0xd0643f, 5); say("Al-Burāq", 5, 249, 9, 0x7a2f14, .bold); say("wall", 5, 259, 9, 0x7a2f14, .bold)
        line([(246, 100), (246, 112)], 0xd0643f, 5); say("Bāb ar-", 254, 101, 9, 0x7a2f14, .bold); say("Raḥmah", 254, 111, 9, 0x7a2f14, .bold)
        arrow((292, 48), (292, 26), 0x5a4d35, 2); say("N", 292, 57, 10, 0x5a4d35, .heavy, .center)
        line([(16, h - 9), (16 + 100 * k, h - 9)], 0x4a3a20, 2); say("100 m", 20 + 100 * k, h - 9, 8.6, 0x4a3a20, .semibold)
        say("all within the walls is al-Masjid al-Aqṣā", 314, h - 9, 9, 0x4a3a20, .bold, .trailing)
    }

    private func kabahParts() {
        s.rect(0, 0, 320, 180, s.down([0x8fc3dc, 0xe9efe2], 0, 180)); s.rect(0, 176, 320, 60, s.down([0xf0ece2, 0xd5ccba], 176, h))
        // Two faces of the House, the eastern corner nearest.
        let edge = 132.0, top = 40.0, foot = 196.0
        s.shape([(edge, top), (226, top - 4), (226, foot - 16), (edge, foot)], s.across([0x1c1814, 0x0e0c0a], edge, 226))
        s.shape([(edge, top), (58, top - 3), (58, foot - 13), (edge, foot)], s.across([0x0b0a08, 0x15120f], 58, edge))
        s.shape([(58, top - 3), (150, top - 13), (226, top - 4), (edge, top)], .color(.paint(0xcfc7b6)))
        // The band of the covering.
        s.shape([(edge, 70), (226, 63), (226, 77), (edge, 85)], .color(.paint(0xd9b04a))); s.shape([(edge, 70), (58, 65), (58, 79), (edge, 85)], .color(.paint(0xb98f34)))
        // The door, above the reach of a man; and the Stone in the corner.
        s.shape([(150, 116), (172, 114), (172, 168), (150, 171)], s.down([0xf0cf72, 0xb98f34], 112, 172)); line([(161, 116), (161, 169)], 0x8a6720, 1)
        disc(edge, 163, 7, .color(.paint(0xd9d4cc))); disc(edge, 163, 4.4, .color(.paint(0x15110e)))
        s.shape([(edge, foot), (226, foot - 16), (229, foot - 12), (edge, foot + 6)], .color(.paint(0xbdb39e))); s.shape([(edge, foot), (58, foot - 13), (55, foot - 9), (edge, foot + 6)], .color(.paint(0xa79d88)))
        // The spout, and the Hijr under it.
        line([(226, top - 1), (243, top + 3)], 0xe0b84a, 4.5)
        var hijr = Path(); hijr.move(to: s.p(236, 178)); hijr.addCurve(to: s.p(248, 208), control1: s.p(312, 170), control2: s.p(318, 208)); s.c.stroke(hijr, with: .color(.paint(0xa39a86)), style: StrokeStyle(lineWidth: 11, lineCap: .round)); s.c.stroke(hijr, with: .color(.paint(0xe6dfd0)), style: StrokeStyle(lineWidth: 6, lineCap: .round))
        func tag(_ text: String, _ x: Double, _ y: Double, to: (Double, Double), _ anchor: UnitPoint = .leading) { line([(x, y), to], 0x7a2f14, 1.3); disc(to.0, to.1, 2.2, .color(.paint(0xd0643f))); say(text, x, y, 9.8, 0xffffff, .bold, anchor, plate: 0x7a2f14) }
        tag("The Black Stone", 52, 220, to: (edge - 4, 166), .center); tag("The door", 196, 220, to: (163, 160), .center)
        tag("The spout", 284, 24, to: (238, top + 1), .center); tag("The Ḥijr", 284, 222, to: (286, 194), .center)
        tag("The covering", 40, 24, to: (84, 60), .center); say("about 13 metres tall", 160, 14, 9.6, 0x2c4a58, .bold, .center)
    }

    private func mushafPage() {
        s.rect(0, 0, 320, h, s.down([0xb98f58, 0x8a6238], 0, h)); box(66, 8, 188, h - 16, 0xfdf7e6, corner: 4)
        s.c.stroke(Path(roundedRect: CGRect(x: 73, y: 15, width: 174, height: h - 30), cornerRadius: 3), with: .color(.paint(0x2a8f86)), lineWidth: 2.4); s.c.stroke(Path(roundedRect: CGRect(x: 77, y: 19, width: 166, height: h - 38), cornerRadius: 2), with: .color(.paint(0xd9b04a)), lineWidth: 1)
        // The heading of a surah and the basmalah: places on the page, their words left to the mushaf.
        box(82, 25, 156, 23, 0x2a8f86, corner: 6); box(90, 29, 140, 15, 0xf3e6bf, corner: 7.5); box(134, 33, 52, 7, 0x2b2418, 0.75, corner: 3.5)
        box(118, 56, 84, 6, 0x2b2418, 0.62, corner: 3)
        var dice = SceneDice(7)
        for row in 0 ..< 13 {
            let y = 73 + Double(row) * 16.2; var x = 236.0
            while x > 90 { let wide = min(dice.next(14...30), x - 84); if wide < 6 { break }; box(x - wide, y - 2.6, wide, 5.2, 0x2b2418, 0.5, corner: 2.6); x -= wide + 4 }
        }
        func ayah(_ x: Double, _ y: Double) { disc(x, y, 6.4, .color(.paint(0xfdf7e6))); s.c.stroke(Path(ellipseIn: CGRect(x: x - 5.6, y: y - 5.6, width: 11.2, height: 11.2)), with: .color(.paint(0xb8862d)), lineWidth: 1.8); disc(x, y, 1.8, .color(.paint(0xb8862d))) }
        for (x, y) in [(150.0, 89.2), (104, 121.6), (188, 154), (128, 186.4), (206, 218.8), (96, 251.2)] { ayah(x, y) }
        // A quarter begins, a pause, a prostration.
        box(176, 114, 15, 15, 0xfdf7e6); let star = (183.5, 121.6); for turn in [0.0, 45] { var c = s.c; c.translateBy(x: star.0, y: star.1); c.rotate(by: .degrees(turn)); c.stroke(Path(CGRect(x: -4.6, y: -4.6, width: 9.2, height: 9.2)), with: .color(.paint(0x9a5fb5)), lineWidth: 1.6) }
        say("\u{062C}", 150, 144.5, 11, 0xd0643f, .heavy, .center)
        box(146, 212, 16, 14, 0xfdf7e6); say("\u{06E9}", 154, 217, 16, 0x3f78c9, .heavy, .center)
        func tag(_ text: [String], _ y: Double, to: (Double, Double), left: Bool) {
            let x = left ? 58.0 : 262.0; line([(left ? 60 : 260, y), to], 0xffffff, 1.2, 0.9); disc(to.0, to.1, 2, .color(.paint(0xffffff)))
            for (index, part) in text.enumerated() { say(part, x, y + (Double(index) - Double(text.count - 1) / 2) * 11, 9.2, 0xffffff, .bold, left ? .trailing : .leading) }
        }
        tag(["The sūrah\u{2019}s", "name"], 36, to: (84, 36), left: true); tag(["The", "basmalah"], 62, to: (204, 59), left: false)
        tag(["An āyah", "ends"], 121.6, to: (97, 121.6), left: true); tag(["A quarter", "begins"], 113, to: (193, 119), left: false)
        tag(["You may", "stop here"], 160, to: (141, 148), left: true); tag(["Prostrate", "here"], 219, to: (164, 219), left: false)
    }

    // MARK: Within the body

    private func brainMap() {
        s.rect(0, 0, 320, h, s.down([0x1d2434, 0x0f1420], 0, h))
        let whole = curve((58, 118), [[50, 62, 104, 24, 164, 24], [226, 24, 270, 62, 266, 114], [264, 140, 246, 150, 226, 150], [196, 152, 176, 148, 160, 154], [134, 166, 110, 168, 96, 152], [80, 150, 60, 142, 58, 118]])
        var lobes = s.c; lobes.clip(to: whole)
        lobes.fill(Path(CGRect(x: 40, y: 10, width: 240, height: 170)), with: .color(.paint(0xd9962e)))
        lobes.fill(curve((40, 10), [[90, 10, 120, 10, 158, 10], [150, 50, 140, 78, 128, 104], [104, 112, 78, 118, 40, 122]]), with: .color(.paint(0xd0643f)))
        lobes.fill(curve((234, 20), [[228, 60, 226, 100, 218, 160], [250, 170, 290, 160, 290, 110], [290, 60, 270, 20, 234, 20]]), with: .color(.paint(0x3f78c9)))
        lobes.fill(curve((40, 122), [[90, 116, 150, 100, 206, 96], [222, 110, 222, 130, 220, 180], [150, 190, 60, 190, 40, 122]]), with: .color(.paint(0x5a9a48)))
        // Its folds.
        var dice = SceneDice(31)
        for _ in 0 ..< 58 { let x = dice.next(60...258), y = dice.next(30...158), a = dice.next(-0.9...0.9); lobes.stroke(curve((x, y), [[x + 6, y - 7 * a - 4, x + 13, y + 8 * a, x + 21, y - 2]]), with: .color(.paint(0x000000, 0.2)), style: StrokeStyle(lineWidth: 1.7, lineCap: .round)) }
        for edge in [curve((158, 24), [[150, 56, 142, 80, 128, 104]]), curve((60, 121), [[96, 116, 150, 100, 206, 96]]), curve((234, 38), [[228, 66, 226, 100, 219, 150]])] { lobes.stroke(edge, with: .color(.paint(0x000000, 0.42)), lineWidth: 2.6) }
        // The brainstem under it, and the cerebellum behind.
        s.c.fill(curve((160, 152), [[164, 170, 172, 184, 178, 206], [186, 208, 194, 207, 200, 204], [196, 182, 194, 168, 196, 150]]), with: .color(.paint(0xc9527a)))
        s.c.fill(curve((200, 156), [[216, 148, 256, 146, 258, 164], [258, 184, 226, 190, 206, 180], [198, 174, 196, 164, 200, 156]]), with: .color(.paint(0x9a5fb5)))
        for row in 0 ..< 4 { line([(206, 160 + Double(row) * 6), (252, 156 + Double(row) * 7)], 0x000000, 1.2, 0.28) }
        for (text, note, x, y) in [("Front", "plans, chooses", 98.0, 78.0), ("Top", "feels touch", 188, 56), ("Side", "hears", 140, 128), ("Back", "sees", 248, 96)] { say(text, x, y, 11.5, 0xffffff, .heavy, .center); say(note, x, y + 12.5, 9, 0xffffff, .semibold, .center) }
        say("Cerebellum: balance", 314, 199, 9.8, 0xd7b6ea, .bold, .trailing); say("Brainstem: breath", 166, 188, 9.8, 0xf0a9c0, .bold, .trailing); say("and heartbeat", 170, 200, 9.8, 0xf0a9c0, .bold, .trailing)
        arrow((42, 98), (18, 98), 0x8b95ab, 1.6); say("face", 30, 86, 8.6, 0x8b95ab, .semibold, .center)
    }

    private func eyeCut() {
        s.rect(0, 0, 320, h, s.down([0x18202e, 0x0d121b], 0, h))
        let x = 196.0, y = 82.0, r = 66.0
        disc(x, y, r + 4, .color(.paint(0xf1ece2))); disc(x, y, r - 1, .color(.paint(0xc9543e))); disc(x, y, r - 5, .linearGradient(Gradient(colors: [.paint(0xcfe4ec), .paint(0x8fb6c6)]), startPoint: s.p(x - r, y), endPoint: s.p(x + r, y)))
        // The window in front, the iris and the lens behind it.
        s.c.fill(curve((x - 57, y - 34), [[x - 92, y - 22, x - 92, y + 22, x - 57, y + 34]]), with: .color(.paint(0xbfe3ee, 0.85))); s.c.stroke(curve((x - 57, y - 34), [[x - 92, y - 22, x - 92, y + 22, x - 57, y + 34]]), with: .color(.paint(0xf1ece2)), lineWidth: 2.6)
        for side in [-1.0, 1] { line([(x - 55, y + side * 33), (x - 53, y + side * 12)], 0x5a7f3c, 5) }
        let lens = Path(ellipseIn: CGRect(x: x - 52, y: y - 22, width: 19, height: 44)); s.c.fill(lens, with: .color(.paint(0xeef6f8))); s.c.fill(lens, with: .linearGradient(Gradient(colors: [.paint(0xd9c9a0, 0.95), .paint(0xb8a272, 0.75)]), startPoint: s.p(x - 52, y - 22), endPoint: s.p(x - 33, y + 22)))
        for lift in [-9.0, 0, 9] { line([(8, y + lift * 1.5), (x - 72, y + lift), (x - 44, y + lift * 0.72)], 0xffd56b, 1.8, 0.95); line([(x - 42, y + lift * 0.72), (x + r - 6, y - lift * 0.15)], 0xffd56b, 1.4, 0.3, dash: [3, 4]) }
        s.c.fill(curve((x + r - 9, y + 12), [[x + r + 12, y + 16, x + r + 30, y + 22, 320, y + 30], [320, y + 38, 320, y + 44, 320, y + 48], [x + r + 22, y + 36, x + r + 4, y + 34, x + r - 17, y + 30]]), with: .color(.paint(0xe6c65c)))
        say("light", 10, y - 24, 10, 0xffd56b, .bold); line([(118, 132), (x - 74, y + 14)], 0xffffff, 1, 0.7); say("Cornea", 92, 138, 10.5, 0xffffff, .bold, .center)
        line([(146, 157), (x - 43, y + 20)], 0xffffff, 1, 0.7); say("Lens: clouded, a cataract", 118, 163, 10.5, 0xffffff, .bold, .center)
        line([(270, 150), (x + r * 0.72, y + r * 0.66)], 0xffffff, 1, 0.7); say("Retina: sees", 272, 158, 10.5, 0xffffff, .bold, .center); say("Nerve to", 316, 84, 9.5, 0xf3dc8c, .bold, .trailing); say("the brain", 316, 95, 9.5, 0xf3dc8c, .bold, .trailing)
    }

    // MARK: In the sky and on the ground

    private func cosmicWeb() {
        s.rect(0, 0, 320, h, s.down([0x04050f, 0x0b1030], 0, h))
        let knots = [(18.0, 30.0), (74, 74), (52, 140), (118, 176), (132, 34), (166, 96), (214, 148), (232, 44), (286, 88), (304, 168), (12, 190), (300, 14)]
        let threads = [(0, 1), (1, 2), (2, 3), (1, 4), (4, 5), (5, 3), (5, 6), (4, 7), (7, 5), (7, 8), (8, 6), (6, 9), (8, 9), (2, 10), (7, 11), (6, 3)]
        var soft = s.c; soft.addFilter(.blur(radius: 5)); var dice = SceneDice(41)
        for (index, thread) in threads.enumerated() {
            let a = knots[thread.0], b = knots[thread.1]
            soft.stroke(s.outline([a, b], closed: false), with: .color(.paint(index % 2 == 0 ? 0x9a5fd0 : 0x4f7fe0, 0.5)), lineWidth: 6)
            for _ in 0 ..< 42 { let t = dice.next(), x = a.0 + (b.0 - a.0) * t + dice.next(-4.5...4.5), y = a.1 + (b.1 - a.1) * t + dice.next(-4.5...4.5); disc(x, y, dice.next(0.3...1.05), .color(.paint(0xfff0d8, 0.95))) }
        }
        for knot in knots { s.glow(knot.0, knot.1, 14, 0xffe2b8, 0.85); for _ in 0 ..< 16 { disc(knot.0 + dice.next(-6...6), knot.1 + dice.next(-6...6), dice.next(0.4...1.4), .color(.paint(0xffffff))) } }
        say("A thread of galaxies", 160, 18, 10, 0xffffff, .bold, .leading, plate: 0x1a2350); line([(196, 26), (184, 40)], 0xffffff, 1, 0.8)
        say("A cluster, where they meet", 170, 74, 10, 0xffffff, .bold, .leading, plate: 0x1a2350); line([(180, 82), (171, 91)], 0xffffff, 1, 0.8)
        say("A void", 104, 120, 10, 0xb7c3ea, .semibold, .center)
    }

    private func spiderWeb() {
        s.rect(0, 0, 320, h, s.down([0x24402f, 0x101d17], 0, h))
        var leaf = SceneDice(4); for _ in 0 ..< 24 { disc(leaf.next(0...320), leaf.next(0...h), leaf.next(8...26), .color(.paint(leaf.next() < 0.5 ? 0x2f5a3c : 0x1a3325, 0.55))) }
        line([(20, 0), (36, 110), (14, h)], 0x5b4128, 9); line([(306, 0), (288, 100), (310, h)], 0x5b4128, 9)
        let middle = (160.0, 108.0), count = 18
        func reach(_ index: Int) -> Double { [118, 112, 100, 92, 96, 104, 96, 88, 90, 114, 118, 108, 96, 88, 86, 92, 98, 108][index % count] }
        func at(_ index: Int, _ share: Double) -> (Double, Double) { let a = Double(index) / Double(count) * 2 * .pi; return (middle.0 + cos(a) * reach(index) * share, middle.1 + sin(a) * reach(index) * share * 0.93) }
        line((0 ... count).map { at($0, 1) }, 0xffffff, 1.7, 0.95)
        for index in 0 ..< count { line([middle, at(index, 1)], 0xffffff, 0.9, 0.8) }
        for corner in [(2, (62.0, h)), (7, (30.0, 178.0)), (9, (33.0, 100.0)), (11, (28.0, 26.0)), (16, (300.0, 30.0)), (0, (290.0, 108.0)), (1, (300.0, 176.0))] { line([at(corner.0, 1), corner.1], 0xffffff, 1.4, 0.85) }
        var spiral: [(Double, Double)] = []; for step in 0 ..< count * 9 { spiral.append(at(step, 0.2 + 0.74 * Double(step) / Double(count * 9))) }
        line(spiral, 0xffe9b0, 0.8, 0.85); for (index, bead) in spiral.enumerated() where index % 3 == 0 { disc(bead.0, bead.1, 1.05, .color(.paint(0xffffff, 0.95))) }
        disc(middle.0, middle.1, 5, .color(.paint(0xffffff, 0.35)))
        say("Frame", 246, 192, 10.5, 0xffffff, .bold, .leading, plate: 0x16301f); line([(250, 184), at(2, 1)], 0xffffff, 1, 0.8)
        say("Spokes: dry", 160, 14, 10.5, 0xffffff, .bold, .center, plate: 0x16301f); say("Spiral: sticky", 96, 206, 10.5, 0xffe9b0, .bold, .center, plate: 0x16301f); line([(110, 197), at(5, 0.75)], 0xffe9b0, 1, 0.8)
    }

    private func slopeSlide() {
        s.rect(0, 0, 320, h, s.down([0x7f93a4, 0xcfd6d2], 0, h)); s.cloud(70, 16, 1.5, 0x5d6b78, 0.95); s.cloud(168, 12, 1.4, 0x6b7986, 0.95)
        for drop in 0 ..< 40 { let x = 26 + Double(drop % 20) * 10.4, y = 36 + Double(drop / 20) * 17 + Double(drop % 3) * 5; line([(x, y), (x - 3, y + 8)], 0x3f6f9a, 1.1, 0.7) }
        s.c.fill(curve((0, 58), [[60, 62, 110, 96, 160, 126], [210, 154, 260, 160, 320, 162], [320, 170, 320, 176, 320, h], [200, h, 100, h, 0, h], [0, 140, 0, 100, 0, 58]]), with: .linearGradient(Gradient(colors: [.paint(0x8a6a48), .paint(0x54402b)]), startPoint: s.p(0, 58), endPoint: s.p(0, h)))
        // The soaked layer: broken away at its head, heaped at its foot.
        s.c.fill(curve((0, 38), [[24, 40, 40, 44, 56, 50], [58, 58, 54, 66, 52, 72], [34, 64, 18, 60, 0, 58]]), with: .color(.paint(0x7f9a4a)))
        s.c.fill(curve((74, 74), [[110, 78, 140, 96, 176, 112], [214, 126, 246, 128, 268, 150], [274, 158, 268, 164, 258, 161], [206, 158, 178, 138, 150, 122], [116, 100, 92, 90, 74, 82]]), with: .linearGradient(Gradient(colors: [.paint(0xa9793f), .paint(0x7a5128)]), startPoint: s.p(70, 70), endPoint: s.p(260, 160)))
        line([(54, 52), (52, 73)], 0x3b2815, 2.6); for (x, y, lean) in [(98.0, 79.0, 20.0), (142, 98, 32), (196, 118, 48)] { var c = s.c; c.translateBy(x: x, y: y); c.rotate(by: .degrees(lean)); c.fill(Path(CGRect(x: -1.2, y: -14, width: 2.4, height: 15)), with: .color(.paint(0x4a3320))); c.fill(Path(ellipseIn: CGRect(x: -7, y: -28, width: 14, height: 17)), with: .color(.paint(0x3f6f36))) }
        arrow((110, 112), (190, 150), bend: (148, 136), 0xffffff, 2.6)
        say("Rain soaks in", 300, 40, 10.5, 0xffffff, .bold, .trailing, plate: 0x38506a); say("The wet layer slides", 312, 98, 10.5, 0xffffff, .bold, .trailing, plate: 0x6a451f); say("Firm rock stays", 14, 150, 10.5, 0xffffff, .bold, plate: 0x3b2c1c)
    }

    private func fireWhirl() {
        s.rect(0, 0, 320, h, s.down([0x1a0f14, 0x4a1d14, 0x9a3c1a], 0, h - 30)); s.rect(0, h - 30, 320, 30, .color(.paint(0x140c0a)))
        s.glow(160, h - 40, 120, 0xff7a2a, 0.6); var soft = s.c; soft.addFilter(.blur(radius: 5))
        func wide(_ share: Double) -> Double { 34 - 20 * share + 26 * share * share }
        soft.fill(s.outline((0 ... 20).map { let t = Double($0) / 20; return (160 - wide(t) + sin(t * 9) * 5, h - 30 - t * 176) } + (0 ... 20).reversed().map { let t = Double($0) / 20; return (160 + wide(t) + sin(t * 9) * 5, h - 30 - t * 176) }), with: .linearGradient(Gradient(colors: [.paint(0xffa22e, 0.35), .paint(0xff8a1e), .paint(0xffe08a)]), startPoint: s.p(0, 12), endPoint: s.p(0, h - 30)))
        for turn in 0 ..< 11 {
            let t = Double(turn) / 11, y = h - 38 - t * 166, r = wide(t) * 0.92, x = 160 + sin(t * 9) * 5
            s.c.stroke(curve((x - r, y), [[x - r * 0.7, y + 11, x + r * 0.7, y + 9, x + r, y - 6]]), with: .color(.paint(turn % 2 == 0 ? 0xfff1b8 : 0xffc04a, 0.9)), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
        }
        for (side, y) in [(-1.0, 178.0), (1, 170), (-1, 150), (1, 146)] { arrow((160 + side * 132, y), (160 + side * 52, y + 6), bend: (160 + side * 92, y + 16), 0xcfe0ee, 2.4, 0.9) }
        arrow((222, 100), (214, 34), bend: (228, 62), 0xffe9c0, 2.4)
        say("Air rushes in", 14, 132, 10.5, 0xffffff, .bold, plate: 0x3a2028); say("Hot air climbs", 238, 66, 10.5, 0xffffff, .bold, plate: 0x3a2028); say("Turning, it draws the fire up", 160, h - 13, 10.5, 0xffd9a0, .bold, .center)
    }

    private func coalLayers() {
        let names: [(String, String, UInt32, Double)] = [("Green plants", "a swamp forest", 0x4f8a3f, 46), ("Peat", "buried, wet, half rotted", 0x7a5a34, 36), ("Brown coal", "pressed and warmed", 0x5a4030, 38), ("Black coal", "deeper, harder, darker", 0x2a2624, 44), ("Anthracite", "almost all carbon", 0x121214, 50)]
        var y = 0.0; s.rect(0, 0, 320, 46, s.down([0xa9cfdc, 0xe2ecd8], 0, 46)); var dice = SceneDice(9)
        for (index, layer) in names.enumerated() {
            if index == 0 {
                for tree in 0 ..< 15 { let x = 8 + Double(tree) * 21 + dice.next(-4...4), t = dice.next(18...32); line([(x, 46), (x, 46 - t)], 0x5b4128, 2.4); disc(x, 46 - t, dice.next(7...10), .color(.paint(tree % 2 == 0 ? 0x4f8a3f : 0x3a7034))) }
                s.rect(0, 41, 320, 6, .color(.paint(0x3f6a34)))
            } else {
                s.rect(0, y, 320, layer.3 + 1, .color(.paint(layer.2)))
                for _ in 0 ..< 34 { let x = dice.next(0...320), z = y + dice.next(3...(layer.3 - 3)); line([(x, z), (x + dice.next(5...20), z + dice.next(-1...1))], index < 3 ? 0xc9a070 : 0x9aa0ac, 0.9, index < 3 ? 0.3 : 0.26) }
            }
            say(layer.0, 12, y + layer.3 / 2 - (index == 0 ? 4 : 6), 11.5, 0xffffff, .heavy, plate: index == 0 ? 0x2c4a24 : nil); if index > 0 { say(layer.1, 12, y + layer.3 / 2 + 7.5, 9.3, 0xe6dccb, .medium) }
            y += layer.3
        }
        arrow((296, 60), (296, 198), 0xffffff, 2.4, 0.9); say("deeper, hotter,", 286, 122, 9.8, 0xffffff, .semibold, .trailing); say("and older", 286, 134, 9.8, 0xffffff, .semibold, .trailing)
    }

    // MARK: The Sunnah pages

    /// The place of prayer from above, the qiblah at the top. The mat and the three cubits are to one scale: a cubit is 38 units.
    private func sutrahPlan() {
        s.rect(0, 0, 320, h, s.down([0xe9dcc0, 0xd8c39a], 0, h)); var dice = SceneDice(6)
        for _ in 0 ..< 70 { let x = dice.next(0...320), y = dice.next(0...h); line([(x, y), (x + dice.next(3...9), y)], 0xb39a6c, 0.9, 0.35) }
        // The way beyond, open.
        line([(18, 30), (286, 30)], 0x2f8f7f, 3, 1, dash: [2, 8]); arrow((276, 30), (292, 30), 0x2f8f7f, 3)
        say("Beyond it, anyone may pass", 160, 13, 11, 0x1d5f54, .bold, .center)
        // The bag, and the mat behind it.
        s.c.stroke(curve((149, 52), [[149, 41, 171, 41, 171, 52]]), with: .color(.paint(0x5a3418)), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
        box(138, 50, 44, 20, 0x7a4a26, corner: 6); box(138, 57, 44, 3, 0x5a3418, corner: 1); box(156, 55, 8, 7, 0xd9b05a, corner: 1.5)
        box(131, 98, 58, 98, 0x7d2531, corner: 3); box(135, 102, 50, 90, 0xd9b36a, corner: 2); box(137.5, 104.5, 45, 85, 0x8f2f3b, corner: 2)
        s.c.fill(s.arch(144, 184, 32, 66, point: 0.2), with: .color(.paint(0xd9b36a))); s.c.fill(s.arch(146.5, 181.5, 27, 59, point: 0.2), with: .color(.paint(0x1f5a50)))
        for x in stride(from: 133.0, through: 187, by: 4.5) { line([(x, 197), (x, 201)], 0xd9b36a, 1.2); line([(x, 97), (x, 93)], 0xd9b36a, 1.2) }
        // The way between, stopped.
        line([(18, 83), (100, 83)], 0xb5402c, 3, 1, dash: [2, 8]); line([(110, 77), (122, 89)], 0xb5402c, 3.4); line([(122, 77), (110, 89)], 0xb5402c, 3.4)
        say("Between you and it:", 14, 100, 10.2, 0x8a2c1c, .bold); say("hold out a hand", 14, 112.5, 10.2, 0x8a2c1c, .semibold)
        say("The sutrah: a bag,", 190, 48, 10.2, 0x4f2e14, .bold); say("a stick, a pillar, a wall", 190, 60, 10.2, 0x4f2e14, .semibold)
        line([(206, 73), (206, 187)], 0x4a3a22, 1.6); line([(201, 73), (211, 73)], 0x4a3a22, 1.6); line([(201, 187), (211, 187)], 0x4a3a22, 1.6)
        say("About three cubits", 215, 126, 10.2, 0x4a3a22, .bold); say("at most, from your", 215, 138, 10.2, 0x4a3a22, .semibold); say("feet to it", 215, 150, 10.2, 0x4a3a22, .semibold)
    }

    private func hillWords() {
        s.rect(0, 0, 320, h, s.down([0x86bcd6, 0xf6e6c4], 0, 130)); s.sun(160, 36, 9)
        s.ridge(seed: 8, base: 112, height: 26, rough: 0.5, [0xa9b3a4, 0x8fa089])
        s.c.fill(curve((0, 146), [[60, 142, 96, 66, 160, 64], [224, 66, 260, 142, 320, 146], [320, 150, 320, 160, 320, h], [220, h, 100, h, 0, h], [0, 160, 0, 150, 0, 146]]), with: s.down([0x9fb26a, 0x5f7d42], 64, h))
        s.c.stroke(curve((-4, 149), [[60, 146, 98, 72, 160, 70], [222, 72, 260, 146, 324, 149]]), with: .color(.paint(0xe6cf9b)), style: StrokeStyle(lineWidth: 9))
        s.c.stroke(curve((-4, 149), [[60, 146, 98, 72, 160, 70], [222, 72, 260, 146, 324, 149]]), with: .color(.paint(0x9c7b45, 0.8)), style: StrokeStyle(lineWidth: 1.2, dash: [6, 6]))
        s.tree(26, 142, 22); s.tree(296, 142, 24, seed: 9)
        arrow((44, 124), (112, 68), bend: (82, 100), 0x1f6b5f, 3); arrow((208, 68), (276, 124), bend: (238, 100), 0x7a3f8a, 3)
        say("Allāhu akbar", 66, 38, 13, 0xffffff, .heavy, .center, plate: 0x1f6b5f); say("Subḥāna llāh", 254, 38, 13, 0xffffff, .heavy, .center, plate: 0x7a3f8a)
        say("as the land rises", 94, 158, 10.5, 0xffffff, .bold, .center); say("as it falls", 226, 158, 10.5, 0xffffff, .bold, .center)
    }

    private func sharedDish() {
        s.rect(0, 0, 320, h, s.down([0x7c3b34, 0x5e2a28], 0, h))
        for x in stride(from: -h, through: 320, by: 22) { line([(x, h), (x + h, 0)], 0xe7c48a, 0.8, 0.22); line([(x, 0), (x + h, h)], 0xe7c48a, 0.8, 0.22) }
        let x = 92.0, y = h / 2
        disc(x + 2, y + 4, 79, .color(.paint(0x000000, 0.25))); disc(x, y, 78, .color(.paint(0xc98f4e))); disc(x, y, 73, .color(.paint(0xf3e4c6))); disc(x, y, 67, .color(.paint(0xe9c88a)))
        var dice = SceneDice(12)
        for _ in 0 ..< 420 { let a = dice.next(0...6.283), r = 65 * sqrt(dice.next()), g = (x + cos(a) * r, y + sin(a) * r), b = dice.next(0...3.14); line([g, (g.0 + cos(b) * 3.4, g.1 + sin(b) * 3.4)], dice.next() < 0.5 ? 0xfff3d2 : 0xd9a54e, 1.3, 0.9) }
        disc(x, y, 27, .color(.paint(0xf0b63c, 0.62))); s.c.stroke(Path(ellipseIn: CGRect(x: x - 27, y: y - 27, width: 54, height: 54)), with: .color(.paint(0x8a5312)), style: StrokeStyle(lineWidth: 1.6, dash: [4, 3]))
        for turn in 0 ..< 8 { let a = Double(turn) * .pi / 4 + .pi / 8; arrow((x + cos(a) * 76, y + sin(a) * 76), (x + cos(a) * 51, y + sin(a) * 51), 0x1f6b5f, 2.8) }
        line([(x + 20, y - 18), (182, 50)], 0xffe2a4, 1.3); line([(x + 62, y + 30), (182, 120)], 0xa9e0d3, 1.3)
        say("The middle", 187, 44, 13, 0xffe2a4, .heavy); say("Where the blessing comes", 187, 59, 9.8, 0xffffff, .medium); say("down: leave it until last", 187, 71, 10, 0xffffff, .medium)
        say("The edge", 187, 114, 13, 0xa9e0d3, .heavy); say("Eat from the side", 187, 129, 10, 0xffffff, .medium); say("in front of you", 187, 141, 10, 0xffffff, .medium)
    }

    /// The shirts of Sūrat Yūsuf hung side by side: the first two as they were when they spoke, the third as it was sent.
    private func threeShirts() {
        s.rect(0, 0, 320, h, s.down([0x3a2c44, 0x6d4a4c], 0, h)); line([(0, 17), (320, 17)], 0x2a1c14, 3.4); line([(0, 16), (320, 16)], 0x9a6d42, 1.4)
        for (index, words) in [("Stained", "with false blood,", "to hide a crime", 0xf1a08e as UInt32), ("Torn", "from the back,", "to prove innocence", 0xf3d08a), ("Cast", "over his father\u{2019}s face,", "to give back his sight", 0xa9e0d3)].enumerated() {
            let x = 55 + Double(index) * 105, cloth = [0xe6d3ae, 0xdcc9a6, 0xfaf4e4][index] as UInt32, shade = [0xb89a6a, 0xad9468, 0xd8cba9][index] as UInt32
            let shirt = s.c, body = s.outline([(x - 10, 20), (x - 30, 25), (x - 47, 62), (x - 34, 69), (x - 23, 50), (x - 27, 122), (x + 27, 122), (x + 23, 50), (x + 34, 69), (x + 47, 62), (x + 30, 25), (x + 10, 20), (x + 6, 25), (x, index == 1 ? 23 : 28), (x - 6, 25)])
            shirt.fill(body, with: s.down([cloth, shade], 20, 130)); shirt.stroke(body, with: .color(.paint(0x4a3522, 0.7)), lineWidth: 1.1)
            for fold in [-15.0, -5, 7, 16] { line([(x + fold, 78), (x + fold * 1.15, 118)], 0x8a6d44, 1, 0.35) }
            if index == 0 {
                var stain = s.c; stain.clip(to: body)
                stain.fill(curve((x - 16, 60), [[x - 12, 48, x + 6, 50, x + 13, 58], [x + 20, 66, x + 10, 72, x + 12, 82], [x + 10, 92, x + 2, 86, x - 3, 80], [x - 8, 76, x - 20, 74, x - 16, 60]]), with: .color(.paint(0x8f2b24, 0.85)))
            } else if index == 1 {
                s.shape([(x - 1, 24), (x - 5, 40), (x + 1, 54), (x - 6, 70), (x + 1, 84), (x - 2, 102), (x + 4, 86), (x + 7, 70), (x + 5, 54), (x + 6, 40)], .color(.paint(0x33222c)))
            } else {
                line([(x - 6, 25), (x, 29), (x + 6, 25)], 0xc49a4a, 1.8); line([(x, 29), (x, 50)], 0xc49a4a, 1.4); line([(x - 26, 118), (x + 26, 118)], 0xc49a4a, 1.8)
            }
            for loop in [x - 20, x + 20] { line([(loop, 14), (loop, 23)], 0xc9a06a, 2) }
            say(words.0, x, 137, 13, words.3, .heavy, .center); say(words.1, x, 152, 9.2, 0xffffff, .semibold, .center); say(words.2, x, 163.5, 9.2, 0xffffff, .semibold, .center)
        }
    }

    /// The five things of Quran 71:10-12 in one valley.
    private func nuhPromise() {
        s.rect(0, 0, 320, h, s.down([0x7fa9bd, 0xe9e2c0], 0, 118)); s.ridge(seed: 21, base: 104, height: 34, rough: 0.6, [0x8d9c93, 0x748876])
        s.c.fill(curve((0, 104), [[70, 92, 130, 112, 200, 102], [250, 96, 290, 100, 320, 104], [320, 130, 320, 160, 320, h], [200, h, 100, h, 0, h], [0, 160, 0, 130, 0, 104]]), with: s.down([0xa8b867, 0x5f7f3e], 96, h))
        s.cloud(6, 50, 116, 0x56697a, 0.95, tall: 0.2); s.cloud(20, 44, 84, 0x71859a, 0.9, seed: 7, tall: 0.18)
        for drop in 0 ..< 54 { let x = 16 + Double(drop % 18) * 6.2 + Double(drop / 18) * 2, y = 66 + Double(drop / 18) * 15 + Double(drop % 4) * 3; line([(x, y), (x - 2.5, y + 8)], 0x2f6f9c, 1.2, 0.75) }
        s.c.fill(curve((196, 101), [[170, 116, 214, 128, 176, 146], [150, 160, 176, 178, 150, h], [180, h, 200, h, 222, h], [226, 176, 204, 162, 224, 146], [252, 128, 206, 116, 204, 101]]), with: s.down([0xbfe3ea, 0x3f8fb0], 100, h))
        for (x, y, tall) in [(238.0, 118.0, 25.0), (262, 112, 23), (286, 119, 27), (252, 137, 29), (282, 141, 31), (308, 131, 27)] { s.tree(x, y, tall, seed: Int(x)); for dot in [(-4.0, -0.72), (4, -0.8), (0, -0.62)] { disc(x + dot.0, y + tall * dot.1, 1.5, .color(.paint(0xd9542f))) } }
        for (x, y, w) in [(28.0, 152.0, 21.0), (50, 154, 23), (39, 141, 20)] { s.c.fill(curve((x - w / 2, y), [[x - w * 0.7, y - 15, x - w * 0.3, y - 17, x - 3, y - 18], [x - 1, y - 21, x + 1, y - 21, x + 3, y - 18], [x + w * 0.3, y - 17, x + w * 0.7, y - 15, x + w / 2, y], [x + w * 0.2, y + 2, x - w * 0.2, y + 2, x - w / 2, y]]), with: s.down([0xe6c88a, 0xa8793e], y - 20, y)); line([(x - 4, y - 17.5), (x + 4, y - 17.5)], 0x5b3a20, 1.4) }
        for (x, y, w) in [(98.0, 128.0, 30.0), (124, 138, 36), (94, 150, 38)] { s.tent(x, y, w, 0xe9d6b0, side: 0xb08a58) }
        say("Ask forgiveness of your Lord, and He gives", 160, 15, 11.5, 0xffffff, .heavy, .center, plate: 0x24453f)
        for (name, x, y) in [("Rain", 66.0, 46.0), ("Wealth", 40, 172), ("Sons", 110, 172), ("Rivers", 188, 172), ("Gardens", 272, 172)] { say(name, x, y, 11.5, 0xffffff, .heavy, .center, plate: 0x33402a) }
    }

    /// The night of Quran 11:81 and 51:35-36: every house dark but one, and the road out of it.
    private func oneHouse() {
        s.rect(0, 0, 320, h, s.across([0x0a1026, 0x141d3f, 0x4a4470], 0, 320)); s.stars(70, seed: 31, to: 80)
        s.glow(330, 104, 120, 0xf0b27a, 0.6); s.ridge(seed: 14, base: 108, height: 16, rough: 0.4, [0x1d2342, 0x161b35])
        s.rect(0, 106, 320, h - 106, s.across([0x10152c, 0x1a2040, 0x38355a], 0, 320))
        var dice = SceneDice(17)
        for back in [true, false] {
            for index in 0 ..< (back ? 11 : 9) {
                let w = dice.next(18...27), x = (back ? 4.0 : 0) + Double(index) * (back ? 19 : 23), tall = dice.next(back ? 26...40 : 18...30), base = back ? 112.0 : 124
                s.rect(x, base - tall, w, tall, .color(.paint(back ? 0x1b2140 : 0x0c1024))); s.rect(x - 1, base - tall - 2, w + 2, 3, .color(.paint(back ? 0x242b50 : 0x151a35)))
                s.rect(x + w * 0.4, base - tall * 0.62, 4, 6, .color(.paint(0x05070f)))
            }
        }
        // The one lit house, at the edge of the town, and its road.
        s.c.fill(s.outline([(224, 126), (236, 126), (330, 112), (330, 108)]), with: .linearGradient(Gradient(colors: [.paint(0xd9b27a, 0.9), .paint(0xf3cf9c, 0.55)]), startPoint: s.p(224, 0), endPoint: s.p(320, 0)))
        s.glow(222, 108, 44, 0xffc76a, 0.75); s.rect(208, 94, 30, 32, s.down([0xb98a54, 0x7a5633], 94, 126)); s.rect(206, 91, 34, 4, .color(.paint(0xd0a068)))
        s.rect(213, 101, 7, 9, .color(.paint(0xffe9a8)), corner: 1); s.rect(226, 101, 7, 9, .color(.paint(0xffe9a8)), corner: 1); s.rect(219.5, 113, 8, 13, .color(.paint(0xffd27a)), corner: 1)
        line([(222, 88), (222, 66)], 0xffe2a4, 1.3); say("One house of believers", 222, 57, 12, 0xffe2a4, .heavy, .center)
        say("All the other houses", 92, 139, 11, 0xc3cbe2, .bold, .center); say("Out before the morning", 250, 139, 10.5, 0xffd79a, .bold, .center)
    }
}
#endif
