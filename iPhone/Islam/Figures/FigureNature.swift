import SwiftUI

#if os(iOS)
// The world itself, drawn to be read: the sea by its depth, the air by its height, a mountain and its root, water
// on its round. Where a drawing gives heights or depths they are true to one scale. These are the plain science
// an article speaks of; what an ayah means rests with the scholars of tafsir, and each note keeps the two apart.

enum FigureNature: String, Equatable {
    case seaLight, saltWedge, mountainRoot, waterRound, airLayers, magnet, rainBuild, skin, rock, fault, moonMirror, sinkhole, prints, starLight

    var height: Double {
        switch self {
        case .seaLight: return 262; case .saltWedge: return 150; case .mountainRoot: return 236; case .waterRound: return 196; case .airLayers: return 276; case .magnet: return 176; case .rainBuild: return 150
        case .skin: return 178; case .rock: return 150; case .fault: return 160; case .moonMirror: return 160; case .sinkhole: return 160; case .prints: return 132; case .starLight: return 150
        }
    }

    var words: String {
        switch self {
        case .seaLight: return "The sea by depth: sunlight to about 200 metres, twilight to 1,000, and below it no sunlight at all. Waves run on the surface and on the layers beneath it."
        case .saltWedge: return "Where a river meets the sea, fresh water rides over a wedge of salt water, with a sharp boundary between them."
        case .mountainRoot: return "A great range stands almost 9 kilometres above the sea on about 70 kilometres of crust; elsewhere the crust is about 40."
        case .waterRound: return "The sun lifts water from the sea, it gathers as cloud, falls as rain on the mountains, and runs back above and under the ground."
        case .airLayers: return "The air by height: weather to about 12 kilometres, the ozone layer in the stratosphere to 50, meteors burning up between 50 and 80, and the edge of space above."
        case .magnet: return "The Earth\u{2019}s magnetic field turns the solar wind aside before it reaches the air."
        case .rainBuild: return "Clouds driven, joined, heaped up, and rain and hail coming out from within them."
        case .skin: return "The skin cut through: the thin outer skin, the thicker layer with its nerve endings and vessels, and fat beneath."
        case .rock: return "Grains of rock with water held in the spaces between them, and a spring where the rock is cut."
        case .fault: return "Two blocks of ground slipped past each other along a fault, their layers no longer in line."
        case .moonMirror: return "The sun shines; the moon only returns its light to the Earth."
        case .sinkhole: return "Ground roofed over a hollow that water has eaten out of the rock, and the hollow after the roof falls."
        case .prints: return "Three patterns of fingerprint: a loop, a whorl and an arch."
        case .starLight: return "How long light has been on its way: 8 minutes from the sun, 4 years from the nearest star, 9 from Sirius, and two and a half million from the Andromeda galaxy."
        }
    }
}

struct FigureNatureView: View {
    let nature: FigureNature

    var body: some View {
        Canvas { context, size in
            var inner = context; inner.scaleBy(x: size.width / 320, y: size.width / 320)
            NaturePainter(s: ScenePainter(c: inner), h: nature.height).draw(nature)
        }
        .aspectRatio(320 / nature.height, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement().accessibilityLabel(Text(verbatim: nature.words))
    }
}

private struct NaturePainter {
    let s: ScenePainter
    let h: Double

    private func say(_ text: String, _ x: Double, _ y: Double, _ size: Double = 10, _ hex: UInt32 = 0xffffff, _ weight: Font.Weight = .bold, _ anchor: UnitPoint = .leading, plate: UInt32? = nil) {
        let words = s.c.resolve(Text(verbatim: text).font(.system(size: size, weight: weight)).foregroundColor(.paint(hex)))
        if let plate {
            let box = words.measure(in: CGSize(width: 320, height: 60)), left = x - box.width * anchor.x
            s.c.fill(Path(roundedRect: CGRect(x: left - 6, y: y - box.height / 2 - 2, width: box.width + 12, height: box.height + 4), cornerRadius: box.height / 2 + 2), with: .color(.paint(plate, 0.82)))
        }
        s.c.draw(words, at: s.p(x, y), anchor: anchor)
    }
    private func arrow(_ points: [(Double, Double)], _ hex: UInt32, _ width: Double = 2, _ alpha: Double = 1) {
        guard points.count > 2, let end = points.last else { return }
        var path = Path(); path.move(to: s.p(points[0].0, points[0].1)); path.addQuadCurve(to: s.p(end.0, end.1), control: s.p(points[1].0, points[1].1))
        s.c.stroke(path, with: .color(.paint(hex, alpha)), style: StrokeStyle(lineWidth: width, lineCap: .round))
        let a = atan2(end.1 - points[1].1, end.0 - points[1].0), r = width * 2.6
        s.shape([(end.0 + cos(a) * r, end.1 + sin(a) * r), (end.0 + cos(a + 2.3) * r, end.1 + sin(a + 2.3) * r), (end.0 + cos(a - 2.3) * r, end.1 + sin(a - 2.3) * r)], .color(.paint(hex, alpha)))
    }
    private func disc(_ x: Double, _ y: Double, _ r: Double, _ fill: GraphicsContext.Shading) { s.c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: fill) }
    private func dashes(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ hex: UInt32, _ alpha: Double = 0.8) { s.c.stroke(s.outline([(x1, y1), (x2, y2)], closed: false), with: .color(.paint(hex, alpha)), style: StrokeStyle(lineWidth: 1, dash: [4, 3])) }

    func draw(_ nature: FigureNature) {
        switch nature {
        case .seaLight: seaLight()
        case .saltWedge: saltWedge()
        case .mountainRoot: mountainRoot()
        case .waterRound: waterRound()
        case .airLayers: airLayers()
        case .magnet: magnet()
        case .rainBuild: rainBuild()
        case .skin: skin()
        case .rock: rock()
        case .fault: fault()
        case .moonMirror: moonMirror()
        case .sinkhole: sinkhole()
        case .prints: prints()
        case .starLight: starLight()
        }
    }

    /// 0 to 1,300 metres, true to scale.
    private func seaLight() {
        func y(_ metres: Double) -> Double { 32 + metres * 0.177 }
        s.rect(0, 0, 320, 40, s.down([0x9fc4d4, 0xdfeee6], 0, 40)); s.sun(270, 12, 6)
        s.rect(0, y(0), 320, h, .linearGradient(Gradient(stops: [.init(color: .paint(0x4fb0be), location: 0), .init(color: .paint(0x17608c), location: 0.16), .init(color: .paint(0x0a2c58), location: 0.42), .init(color: .paint(0x030a1c), location: 0.8), .init(color: .paint(0x010308), location: 1)]), startPoint: s.p(0, y(0)), endPoint: s.p(0, h)))
        for index in 0 ..< 8 { let x = 60 + Double(index) * 34; s.shape([(x, y(0)), (x + 8, y(0)), (x + 20, y(210)), (x + 4, y(210))], .linearGradient(Gradient(colors: [.paint(0xe6fbf6, 0.4), .paint(0xe6fbf6, 0)]), startPoint: s.p(0, y(0)), endPoint: s.p(0, y(210)))) }
        func swell(_ depth: Double, _ rise: Double, _ long: Double, _ hex: UInt32, _ alpha: Double) { var line = Path(), x = -10.0; line.move(to: s.p(x, y(depth))); while x < 330 { line.addQuadCurve(to: s.p(x + long / 2, y(depth)), control: s.p(x + long / 4, y(depth) - rise)); line.addQuadCurve(to: s.p(x + long, y(depth)), control: s.p(x + long * 0.75, y(depth) + rise)); x += long }; s.c.stroke(line, with: .color(.paint(hex, alpha)), lineWidth: 1.6) }
        swell(0, 5, 26, 0xffffff, 0.95); swell(120, 9, 92, 0xbfeef0, 0.75); swell(330, 12, 124, 0x8fc4e0, 0.55); swell(620, 12, 140, 0x6f9ac8, 0.4)
        for (depth, name) in [(200.0, "200 m"), (1000, "1,000 m")] { dashes(0, y(depth), 320, y(depth), 0xffffff, 0.6); say(name, 314, y(depth) - 7, 9.5, 0xffffff, .bold, .trailing) }
        say("Waves on the surface", 8, 22, 9.5, 0x15384a); say("Sunlight zone", 10, y(60), 11, plate: 0x0a3a56); say("Waves on the layers beneath", 312, y(280), 9.5, 0xd6eef6, .semibold, .trailing)
        say("Twilight zone", 10, y(450), 11); say("too little light for plants to grow", 10, y(525), 9.5, 0xb9d3e6, .medium); say("Midnight zone", 10, y(1090), 11); say("no sunlight at all", 10, y(1165), 9.5, 0x9fb0c8, .medium)
    }

    private func saltWedge() {
        s.rect(0, 0, 320, 52, s.down([0x8fc0d6, 0xe6f0e0], 0, 52)); s.rect(0, 100, 320, 60, s.down([0xb98f5e, 0x7d5a36], 100, h)); s.shape([(0, 104), (0, 36), (46, 44), (70, 50), (70, 104)], s.down([0x7fa04a, 0x5a6a34], 36, 100))
        s.shape([(40, 50), (320, 50), (320, 132), (210, 128), (110, 112), (40, 84)], s.down([0x1f6f9e, 0x0c3a66], 50, 132))
        var fresh = Path(); fresh.move(to: s.p(0, 50)); fresh.addLine(to: s.p(268, 50)); fresh.addCurve(to: s.p(96, 104), control1: s.p(214, 58), control2: s.p(160, 88)); fresh.addLine(to: s.p(40, 86)); fresh.addLine(to: s.p(0, 78)); fresh.closeSubpath(); s.c.fill(fresh, with: s.down([0xbfe0c0, 0x7fb8a0], 50, 104))
        var edge = Path(); edge.move(to: s.p(268, 50)); edge.addCurve(to: s.p(96, 104), control1: s.p(214, 58), control2: s.p(160, 88)); s.c.stroke(edge, with: .color(.paint(0xffffff, 0.95)), style: StrokeStyle(lineWidth: 2, dash: [5, 3]))
        arrow([(16, 66), (60, 62), (104, 66)], 0x2a6a4a, 2.4); arrow([(300, 116), (240, 116), (184, 104)], 0xcfe6f6, 2.4)
        say("Fresh river water", 34, 42, 10.5, 0x1e3a26); say("Salt sea water", 312, 88, 10.5, 0xffffff, .bold, .trailing); say("the boundary between them", 196, 142, 9.5, 0xffffff, .bold, .center, plate: 0x3a2412); s.line(170, 134, 164, 88, 0xffffff, 1)
    }

    /// 2.4 units to a kilometre, up and down alike.
    private func mountainRoot() {
        let sea = 46.0, k = 2.4
        s.rect(0, 0, 320, sea + 4, s.down([0x6fa3c4, 0xe6eed8], 0, sea)); s.rect(0, sea, 320, h, s.down([0xe67a3c, 0xf5a34a, 0xffcb6e], sea + 80, h))
        for index in 0 ..< 7 { let y = 168 + Double(index) * 11; s.line(0, y, 320, y, 0xfff3cf, 1, 0.16) }
        var crust = Path(); crust.move(to: s.p(0, sea)); crust.addLine(to: s.p(84, sea)); for (x, up) in [(100.0, 3.0), (112, 2), (128, 6), (136, 4.6), (150, 8.0), (160, 8.8), (170, 6.6), (182, 7.6), (196, 4), (206, 5), (222, 2), (236, 0)] { crust.addLine(to: s.p(x, sea - up * k)) }
        crust.addLine(to: s.p(320, sea)); crust.addLine(to: s.p(320, sea + 40 * k)); crust.addCurve(to: s.p(160, sea + 70 * k), control1: s.p(240, sea + 40 * k), control2: s.p(226, sea + 70 * k)); crust.addCurve(to: s.p(0, sea + 40 * k), control1: s.p(94, sea + 70 * k), control2: s.p(80, sea + 40 * k)); crust.closeSubpath()
        s.c.fill(crust, with: s.down([0xa8937e, 0x8a6f58, 0x5f4434], sea - 22, sea + 170)); s.c.stroke(crust, with: .color(.paint(0x3a2418, 0.6)), lineWidth: 1)
        for index in 1 ..< 5 { let d = Double(index) * 8 * k; var seam = Path(); seam.move(to: s.p(0, sea + d)); seam.addCurve(to: s.p(160, sea + d * 1.72), control1: s.p(84, sea + d), control2: s.p(100, sea + d * 1.72)); seam.addCurve(to: s.p(320, sea + d), control1: s.p(220, sea + d * 1.72), control2: s.p(236, sea + d)); s.c.stroke(seam, with: .color(.paint(0xf0d6b4, 0.25)), lineWidth: 1.2) }
        s.shape([(150, sea - 8 * k), (160, sea - 8.8 * k), (170, sea - 6.6 * k), (163, sea - 7 * k), (157, sea - 6 * k)], .color(.paint(0xffffff)))
        s.line(160, sea + 3, 160, sea + 70 * k - 3, 0xffffff, 1.4); s.line(155, sea + 3, 165, sea + 3, 0xffffff, 1.4); s.line(155, sea + 70 * k - 3, 165, sea + 70 * k - 3, 0xffffff, 1.4); s.line(34, sea + 3, 34, sea + 40 * k - 3, 0xffffff, 1.4); s.line(29, sea + 3, 39, sea + 3, 0xffffff, 1.4); s.line(29, sea + 40 * k - 3, 39, sea + 40 * k - 3, 0xffffff, 1.4)
        say("8.8 km above the sea", 178, 14, 10, 0x2a3a44); say("about 70 km", 168, sea + 74, 11); say("the root under the range", 168, sea + 88, 9.5, 0xf6e6d0, .medium); say("about 40 km", 42, sea + 44, 11); say("under level ground", 42, sea + 58, 9.5, 0xf6e6d0, .medium); say("Hot rock of the mantle", 10, h - 12, 10, 0x5a2410)
    }

    private func waterRound() {
        s.rect(0, 0, 320, h, s.down([0x8fc4dc, 0xe0eedc], 0, 130)); s.sun(42, 32, 11)
        s.shape([(180, 140), (214, 92), (232, 104), (258, 58), (276, 84), (296, 70), (320, 96), (320, h), (180, h)], s.down([0x9a8a7a, 0x7a9a52, 0x55703a], 58, 150)); s.shape([(258, 58), (268, 72), (260, 78), (250, 74)], .color(.paint(0xffffff, 0.95))); s.rect(0, 138, 190, 60, s.down([0x3f9bb4, 0x145a86], 138, h)); s.shape([(130, 138), (200, 134), (320, 150), (320, h), (118, h)], s.down([0x9fb85a, 0x7d5a36], 134, h))
        var river = Path(); river.move(to: s.p(262, 82)); river.addCurve(to: s.p(148, 146), control1: s.p(236, 116), control2: s.p(210, 146)); s.c.stroke(river, with: .color(.paint(0x3f9bc4)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round)); arrow([(296, 170), (226, 178), (146, 168)], 0x9fd6ea, 2.6)
        s.cloud(112, 38, 74, 0xffffff, 0.95, seed: 4, tall: 0.18); s.cloud(208, 32, 96, 0x8a9caa, 0.95, seed: 7, tall: 0.18); for index in 0 ..< 16 { let x = 214 + Double(index) * 5.6; s.line(x, 50 + Double(index % 3) * 5, x - 3, 59 + Double(index % 3) * 5, 0x2a6f9a, 1.3, 0.9) }
        for x in [40.0, 66, 92] { arrow([(x, 132), (x - 8, 102), (x + 12, 66)], 0xffffff, 2.2, 0.95) }; arrow([(172, 30), (188, 24), (206, 28)], 0xffffff, 2.2, 0.95)
        say("1  The sun lifts it", 8, 118, 10, 0xffffff, plate: 0x1f5a7a); say("2  Clouds gather", 104, 16, 10, 0xffffff, plate: 0x1f5a7a); say("3  Rain", 236, 78, 10, 0xffffff, plate: 0x1f5a7a); say("4  Rivers run back", 196, 128, 10, 0xffffff, plate: 0x1f5a7a); say("5  And under the ground", 186, 184, 10, 0xffffff, plate: 0x1f5a7a)
    }

    /// 2 units to a kilometre from the ground up to 120.
    private func airLayers() {
        func y(_ km: Double) -> Double { h - 16 - km * 2.05 }
        s.rect(0, 0, 320, h, .linearGradient(Gradient(stops: [.init(color: .paint(0x04060f), location: 0), .init(color: .paint(0x0c1a44), location: 0.3), .init(color: .paint(0x27518f), location: 0.62), .init(color: .paint(0x79b4d8), location: 0.88), .init(color: .paint(0xd6ebea), location: 1)]), startPoint: .zero, endPoint: s.p(0, h))); s.stars(90, seed: 6, to: 120)
        s.rect(0, y(35), 320, y(15) - y(35), .linearGradient(Gradient(colors: [.paint(0xa8e6c4, 0), .paint(0xa8e6c4, 0.45), .paint(0xa8e6c4, 0)]), startPoint: s.p(0, y(35)), endPoint: s.p(0, y(15))))
        for (x, from, length) in [(206.0, 82.0, 26.0), (238, 78, 20), (270, 86, 34), (292, 76, 16)] { s.c.stroke(s.outline([(x, y(from)), (x - length, y(from) + length * 1.1)], closed: false), with: .linearGradient(Gradient(colors: [.paint(0xffb45a, 0), .paint(0xffe9b0)]), startPoint: s.p(x, y(from)), endPoint: s.p(x - length, y(from) + length * 1.1)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round)); s.glow(x - length, y(from) + length * 1.1, 6, 0xffe0a0, 0.9) }
        for (km, name) in [(12.0, "12 km"), (50, "50 km"), (80, "80 km"), (100, "100 km")] { dashes(0, y(km), 320, y(km), 0xffffff, 0.45); say(name, 314, y(km) - 6, 9, 0xffffff, .bold, .trailing) }
        s.shape([(196, y(0)), (214, y(3.6)), (222, y(3)), (236, y(8.8)), (250, y(4)), (258, y(5)), (280, y(0))], s.down([0xffffff, 0x8a7a70], y(8.8), y(0))); s.rect(0, y(0), 320, 20, s.down([0x7fa04a, 0x4a6a34], y(0), h))
        say("Edge of space", 10, y(108), 11); say("Meteors burn up here", 10, y(68), 11); say("mesosphere", 10, y(62), 9.5, 0xcfdcf6, .medium); say("Ozone holds back harmful light", 10, y(28), 11); say("stratosphere", 10, y(22), 9.5, 0xe0ecf6, .medium); say("Weather, and the air we breathe", 10, y(6), 10.5, 0x12304a); say("Everest", 236, y(0) + 8, 9, 0xffffff, .bold, .center)
    }

    private func magnet() {
        s.rect(0, 0, 320, h, s.across([0x2a1a2c, 0x0a0f28, 0x04060f], 0, 320)); s.stars(80, seed: 15, to: h); disc(-26, h / 2, 62, .radialGradient(Gradient(colors: [.paint(0xfff6d0), .paint(0xffb04a), .paint(0xe0602a)]), center: s.p(-26, h / 2), startRadius: 8, endRadius: 62)); s.glow(-10, h / 2, 110, 0xffa04a, 0.5)
        for index in 0 ..< 9 { let y = 12 + Double(index) * 19, off = y - h / 2, bend = off == 0 ? 0 : (off > 0 ? 1.0 : -1.0) * max(0, 74 - abs(off)) * 0.9; var way = Path(); way.move(to: s.p(44, y)); way.addCurve(to: s.p(316, y + bend * 1.1), control1: s.p(118, y), control2: s.p(136, y + bend * 1.5)); if abs(off) > 4 { s.c.stroke(way, with: .color(.paint(0xffc86a, 0.75)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [6, 4])) } }
        for (near, far, tall) in [(34.0, 44.0, 26.0), (52, 74, 42), (70, 112, 58), (88, 160, 74)] { for reach in [-near, far] { var loop = Path(); loop.move(to: s.p(196, h / 2 - 12)); loop.addCurve(to: s.p(196, h / 2 + 12), control1: s.p(196 + reach * 1.05, h / 2 - tall * 1.25), control2: s.p(196 + reach * 1.05, h / 2 + tall * 1.25)); s.c.stroke(loop, with: .color(.paint(0x7fd6ea, 0.85)), lineWidth: 1.3) } }
        disc(196, h / 2, 14, .radialGradient(Gradient(colors: [.paint(0xbfe6f6), .paint(0x3f86c4), .paint(0x143a6a)]), center: s.p(191, h / 2 - 5), startRadius: 1, endRadius: 18)); s.shape([(190, h / 2 - 8), (198, h / 2 - 9), (201, h / 2 - 3), (195, h / 2), (189, h / 2 - 2)], .color(.paint(0x6fa85a, 0.9))); s.shape([(196, h / 2 + 3), (203, h / 2 + 2), (201, h / 2 + 9), (197, h / 2 + 10)], .color(.paint(0x6fa85a, 0.9)))
        say("Sun", 8, h - 10, 10, 0xffe0a8); say("solar wind", 46, h / 2, 10, 0xffd48a); say("Earth", 196, h / 2 + 24, 9.5, 0xffffff, .bold, .center); say("its magnetic field", 312, h - 24, 10, 0x9fe0f0, .bold, .trailing)
    }

    private func rainBuild() {
        s.rect(0, 0, 320, h, s.down([0x5f7f9c, 0xb9ccd0, 0xe6dfc0], 0, 128)); s.rect(0, 126, 320, 30, s.down([0x8aa04f, 0x55702f], 126, h))
        s.cloud(8, 78, 34, 0xffffff, 0.95, seed: 3, tall: 0.2); s.cloud(34, 62, 26, 0xf2f6f6, 0.95, seed: 5, tall: 0.2); s.cloud(12, 48, 22, 0xf2f6f6, 0.9, seed: 8, tall: 0.2); arrow([(16, 96), (36, 92), (60, 96)], 0xffffff, 2)
        s.cloud(82, 74, 66, 0xf6f8f8, 0.95, seed: 4, tall: 0.17); s.cloud(92, 60, 48, 0xffffff, 0.95, seed: 9, tall: 0.17)
        for (y, w, hue) in [(80.0, 66.0, 0xb9c6cc as UInt32), (64, 60, 0xd6dfe2), (48, 48, 0xeef3f3), (34, 34, 0xffffff)] { s.cloud(196 - w / 2, y, w, hue, 0.97, seed: Int(y), tall: 0.22) }
        for (y, w, hue) in [(82.0, 74.0, 0x55636f as UInt32), (66, 72, 0x7d8d98), (48, 62, 0xaebbc2), (30, 58, 0xe0e8ea), (18, 80, 0xf6fafa)] { s.cloud(278 - w / 2, y, w, hue, 0.97, seed: Int(y) + 2, tall: 0.2) }
        for index in 0 ..< 17 { let x = 248 + Double(index) * 3.8; s.line(x, 94 + Double(index % 4) * 6, x - 2.4, 103 + Double(index % 4) * 6, 0x2a5f8a, 1.2, 0.9) }; for (x, y) in [(256.0, 112.0), (270, 104), (284, 115), (298, 107), (263, 122), (291, 122)] { disc(x, y, 2.2, .color(.paint(0xffffff))) }
        for (index, name) in ["Driven", "Joined", "Heaped up", "Rain and hail"].enumerated() { let x = 38 + Double(index) * 80.5; disc(x, 12, 8, .color(.paint(0x1f4a6a))); say("\(index + 1)", x, 12, 10, 0xffffff, .heavy, .center); say(name, x, 139, 10, 0xffffff, .bold, .center) }
    }

    private func skin() {
        s.rect(0, 0, 320, h, s.down([0xf6e2cc, 0xf0c8a8], 0, 30)); func edge(_ y: Double, _ rise: Double, _ long: Double, _ fill: GraphicsContext.Shading) { var path = Path(), x = 0.0; path.move(to: s.p(0, y)); while x < 320 { path.addQuadCurve(to: s.p(x + long, y), control: s.p(x + long / 2, y + rise)); x += long }; path.addLine(to: s.p(320, h)); path.addLine(to: s.p(0, h)); path.closeSubpath(); s.c.fill(path, with: fill) }
        edge(26, -3, 32, s.down([0xe0a07a, 0xd08a68], 24, 58)); edge(56, 12, 26, s.down([0xf0b6a0, 0xd98a80], 56, 134)); edge(134, 9, 40, s.down([0xf6dc96, 0xe6b95e], 134, h))
        var dice = SceneDice(4); for _ in 0 ..< 60 { let x = dice.next(0...320), y = dice.next(148...176), r = dice.next(5...9); disc(x, y, r, .color(.paint(0xfff0c0, 0.55))) }
        for (index, x) in [28.0, 74, 120, 166, 212, 258, 300].enumerated() { let top = 44 + Double(index % 2) * 5; var nerve = Path(); nerve.move(to: s.p(160, 128)); nerve.addCurve(to: s.p(x, 82), control1: s.p((160 + x) / 2, 126), control2: s.p(x, 104)); nerve.addLine(to: s.p(x, top)); s.c.stroke(nerve, with: .color(.paint(0xf2c230)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round)); for side in [-7.0, 0, 7] { s.line(x, top + 9, x + side, top, 0xf2c230, 1.3); disc(x + side, top, 2, .color(.paint(0xffe27a))) } }
        s.c.stroke(s.outline([(0, 118), (60, 112), (150, 122), (240, 112), (320, 118)], closed: false), with: .color(.paint(0xb03a3a, 0.8)), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)); s.c.stroke(s.outline([(0, 125), (70, 120), (160, 129), (250, 120), (320, 125)], closed: false), with: .color(.paint(0x3f5a9a, 0.7)), style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
        say("Outer skin", 8, 34, 10, 0xffffff, plate: 0x6a3420); say("Nerve endings feel the burn", 312, 74, 10, 0xffffff, .bold, .trailing, plate: 0x6a4a10); say("Inner skin", 8, 98, 10, 0xffffff, plate: 0x6a3420); say("Fat, with few of them", 8, 162, 10, 0xffffff, plate: 0x6a3420)
    }

    private func rock() {
        s.rect(0, 0, 320, 34, s.down([0x9fcbe0, 0xe6f0e0], 0, 34)); s.rect(0, 30, 320, h, s.down([0x2f7fae, 0x1a5686], 30, h)); var dice = SceneDice(17), y = 38.0, row = 0
        while y < h + 10 { var x = row % 2 == 0 ? -4.0 : 10; while x < 328 { let r = dice.next(11...15.5); disc(x + dice.next(-1.5...1.5), y + dice.next(-1.5...1.5), r, s.down([0xd9b98a, 0x9a7448], y - r, y + r)); x += 29 }; y += 23; row += 1 }
        s.rect(0, 28, 320, 7, s.down([0x7fa04a, 0x55703a], 28, 35)); s.shape([(262, 28), (320, 28), (320, h), (236, h), (246, 92)], s.down([0xbfdfe8, 0x8fc0d0], 28, h)); s.shape([(236, h), (320, h), (320, 134), (240, 130)], s.down([0x4fa6c4, 0x1f6f9a], 130, h)); var spring = Path(); spring.move(to: s.p(246, 92)); spring.addQuadCurve(to: s.p(266, 132), control: s.p(264, 98)); s.c.stroke(spring, with: .color(.paint(0xe6f8fc)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        for x in [46.0, 112, 178] { arrow([(x, 6), (x + 2, 16), (x, 26)], 0x2a6f9a, 2) }; say("Rain sinks in", 200, 14, 10, 0x1e3a4a); say("Water in the spaces between the grains", 12, 88, 10, 0xffffff, plate: 0x123a56); say("A spring", 314, 84, 10, 0x14384a, .bold, .trailing)
    }

    private func fault() {
        s.rect(0, 0, 320, 60, s.down([0x9fc4d4, 0xf0e8cc], 0, 60)); let layers: [[UInt32]] = [[0x8aa050, 0x6a803a], [0xd9b07a, 0xc2925a], [0xb07a54, 0x96613e], [0x8f7468, 0x74584c], [0x6a5a5e, 0x4f4247]]
        for (side, drop) in [(0, 0.0), (1, 24.0)] { var block = s; block.c.clip(to: s.outline(side == 0 ? [(0, 0), (184, 0), (128, h), (0, h)] : [(184, 0), (320, 0), (320, h), (128, h)])); var top = 38 + drop; for (index, layer) in layers.enumerated() { let tall = index == 0 ? 8.0 : 26; block.rect(0, top, 320, tall + 1, s.down(layer, top, top + tall)); top += tall }; block.rect(0, top, 320, 80, .color(.paint(0x3f3438))) }
        s.line(178, 18, 130, h - 6, 0x1c1214, 2.6); for (x, y, up) in [(118.0, 92.0, true), (178, 92, false)] { arrow(up ? [(x - 8, y + 18), (x, y), (x + 6, y - 16)] : [(x + 10, y - 16), (x + 3, y), (x - 4, y + 18)], 0xffffff, 3) }
        s.tree(48, 39, 24, seed: 3); s.tree(262, 63, 24, seed: 5); say("Fault", 196, 14, 11, 0x2a1c14); say("The layers were once in line", 12, h - 12, 10, 0xffffff, plate: 0x2a1c1a)
    }

    private func moonMirror() {
        s.rect(0, 0, 320, h, s.down([0x050a20, 0x111c48], 0, h)); s.stars(110, seed: 33, to: h); disc(-8, 44, 44, .radialGradient(Gradient(colors: [.paint(0xfff8dc), .paint(0xffc45a), .paint(0xf08a30)]), center: s.p(-8, 44), startRadius: 6, endRadius: 44)); s.glow(6, 44, 96, 0xffc46a, 0.55)
        for y in [30.0, 38, 46, 54] { arrow([(54, y + 4), (140, y), (226, y - 2)], 0xffe08a, 1.6, 0.95) }; disc(256, 44, 22, .color(.paint(0x3a3f56))); var lit = Path(); lit.addArc(center: s.p(256, 44), radius: 22, startAngle: .degrees(90), endAngle: .degrees(270), clockwise: false); lit.closeSubpath(); s.c.fill(lit, with: s.across([0xfffaf0, 0xd6d0bc], 234, 256)); for (x, y, r) in [(246.0, 36.0, 3.6), (244, 52, 4.4), (251, 58, 2.4)] { disc(x, y, r, .color(.paint(0xaaa490, 0.6))) }
        arrow([(238, 66), (208, 94), (182, 112)], 0xe6ecff, 2, 0.95); arrow([(230, 58), (196, 84), (166, 104)], 0xe6ecff, 2, 0.95); disc(142, 130, 26, .radialGradient(Gradient(colors: [.paint(0xbfe6f6), .paint(0x3f86c4), .paint(0x12305a)]), center: s.p(134, 118), startRadius: 2, endRadius: 34)); s.shape([(128, 116), (144, 112), (152, 124), (142, 132), (130, 128)], .color(.paint(0x6fa85a, 0.85))); s.shape([(146, 138), (158, 134), (156, 146), (148, 150)], .color(.paint(0x6fa85a, 0.85)))
        say("The sun gives light", 44, 12, 10.5, 0xffe08a); say("The moon returns it", 312, 118, 10.5, 0xe6ecff, .bold, .trailing); say("Earth", 142, 131, 10, 0xffffff, .heavy, .center)
    }

    private func sinkhole() {
        s.rect(0, 0, 320, 44, s.down([0x9fc8dc, 0xe6f0dc], 0, 44)); for side in 0 ..< 2 { let x = Double(side) * 160; s.rect(x, 44, 160, 10, s.down([0x8aa84f, 0x64803a], 44, 54)); s.rect(x, 54, 160, 30, s.down([0xc29a68, 0xa67c4c], 54, 84)); s.rect(x, 84, 160, 90, s.down([0xd6d0c0, 0xa8a090], 84, h)); for row in 0 ..< 5 { s.line(x, 98 + Double(row) * 15, x + 160, 98 + Double(row) * 15, 0x7d7668, 0.8, 0.6) } }
        s.shape([(40, 152), (44, 108), (62, 92), (94, 92), (114, 106), (120, 152)], s.down([0x2a2420, 0x14384e], 92, 152)); s.rect(41, 134, 78, 18, s.down([0x4fa6c4, 0x1f6a94], 134, 152)); func house(_ x: Double, _ y: Double, _ tilt: Double) { var home = s; home.c.translateBy(x: x, y: y); home.c.rotate(by: .degrees(tilt)); home.c.scaleBy(x: 0.74, y: 0.74); home.rect(-14, -18, 28, 18, home.across([0xf6ead2, 0xd6bf98], -14, 14)); home.shape([(-18, -18), (0, -31), (18, -18)], home.across([0xb0543c, 0x8a3c2c], -18, 18)); home.rect(-4, -11, 8, 11, .color(.paint(0x5a3a26))) }
        house(80, 45, 0); s.shape([(196, 44), (204, 86), (198, 108), (202, 152), (284, 152), (286, 106), (280, 84), (290, 44)], s.down([0x3a2c22, 0x1c1614, 0x14384e], 44, 152)); s.rect(202, 138, 82, 14, s.down([0x4fa6c4, 0x1f6a94], 138, 152)); s.shape([(206, 152), (216, 132), (238, 126), (262, 130), (280, 152)], s.down([0xb98f5e, 0x7d5a36], 126, 152)); house(244, 132, 17); s.rect(158.6, 0, 2.8, h, .color(.paint(0xffffff, 0.9)))
        say("Water hollows the rock", 80, 11, 10, 0x1e3a4a, .bold, .center); say("The roof falls in", 240, 11, 10, 0x1e3a4a, .bold, .center)
    }

    private func prints() {
        s.rect(0, 0, 320, h, s.down([0xf6efe0, 0xe6dac2], 0, h))
        for (index, name) in ["Loop", "Whorl", "Arch"].enumerated() {
            let x = 56 + Double(index) * 104, y = 56.0; var tip = s; tip.c.clip(to: Path(ellipseIn: CGRect(x: x - 37, y: y - 49, width: 74, height: 98))); tip.rect(x - 40, 0, 80, 120, .color(.paint([0xf0c8b0, 0xbfdcd6, 0xcfd6ee][index])))
            for k in 0 ..< 15 {
                let r = 3 + Double(k) * 4.4; var ridge = Path()
                switch index {
                case 0: ridge.move(to: s.p(x - 60, y + 30 - r * 0.75)); ridge.addCurve(to: s.p(x + 4 + r * 0.72, y - 2), control1: s.p(x - 34, y + 14 - r * 1.05), control2: s.p(x + 4 + r * 0.55, y - 6 - r * 1.15)); ridge.addCurve(to: s.p(x - 60, y + 44 + r * 1.15), control1: s.p(x + 4 + r * 0.85, y + 12 + r * 0.7), control2: s.p(x - 26, y + 30 + r * 1.0))
                case 1: ridge.addEllipse(in: CGRect(x: x - r * 0.8, y: y - r, width: r * 1.6, height: r * 2.05))
                default: let base = y + 58 - Double(k) * 8.2, rise = 10 + 26 * max(0, 1 - abs(Double(k) - 6) / 8); ridge.move(to: s.p(x - 44, base + 8)); ridge.addCurve(to: s.p(x + 44, base + 8), control1: s.p(x - 12, base + 2), control2: s.p(x - 2, base - rise * 1.5)); 
                }
                tip.c.stroke(ridge, with: .color(.paint([0x8a3c24, 0x1f5a54, 0x2f3f7a][index], 0.9)), lineWidth: 1.8)
            }
            s.c.stroke(Path(ellipseIn: CGRect(x: x - 37, y: y - 49, width: 74, height: 98)), with: .color(.paint(0x3a2a20, 0.35)), lineWidth: 1); say(name, x, 119, 11, 0x3a2a20, .bold, .center)
        }
    }

    /// Each step along the line is ten times as far: 8 minutes and 2.5 million years cannot share a plain scale.
    private func starLight() {
        s.rect(0, 0, 320, h, s.across([0x1a1436, 0x0a1030, 0x04060f], 0, 320)); s.stars(140, seed: 47, to: h); let y = 74.0; dashes(24, y, 300, y, 0xffffff, 0.6)
        disc(22, y, 9, .radialGradient(Gradient(colors: [.paint(0xbfe6f6), .paint(0x3f86c4), .paint(0x12305a)]), center: s.p(19, y - 3), startRadius: 1, endRadius: 12))
        s.sun(84, y, 8); s.star(158, y, 3.4, 0xffc9a0); s.star(196, y, 4.6, 0xcfe0ff); var far = s; far.c.translateBy(x: 286, y: y); far.c.rotate(by: .degrees(-28)); far.c.scaleBy(x: 1, y: 0.4); far.glow(0, 0, 26, 0xc4ccff, 0.9); far.glow(0, 0, 10, 0xfff0d0, 1)
        say("You", 22, y + 20, 9.5, 0xffffff, .bold, .center); for (x, up, name, when) in [(84.0, true, "The sun", "8 minutes ago"), (150, false, "The nearest star", "4 years ago"), (204, true, "Sirius", "9 years ago"), (264, false, "Andromeda", "2.5 million years ago")] { let at = up ? y - 40 : y + 38; let pole = [150.0: 158.0, 204: 196, 264: 286][x] ?? x; s.line(pole, up ? y - 26 : y + 26, pole, up ? y - 13 : y + 13, 0xffffff, 0.8, 0.6); say(name, x, at - 6, 10.5, 0xffffff, .bold, .center); say(when, x, at + 7, 9.5, 0xffe0a0, .semibold, .center) }
    }
}
#endif
