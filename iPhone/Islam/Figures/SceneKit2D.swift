import SwiftUI

#if os(iOS)
// The brush every painted scene of the articles is made with (Abu, 2026-12-21: "we need way more diagrams
// and artworks and charts, there's barely any and a lot of them suck"). A scene is a landscape in code: a sky
// for its hour, ridges one behind another, water, and the one thing its story is known by. No one is ever
// drawn, no prophet, no angel, no animal, and nothing of the unseen: a scene is a place and an object.
//
// Every scene is painted on the same 320 by 180 canvas and scaled to the card, so a line written for one is
// the same weight in all. Whatever looks random (stars, waves, the shape of a ridge) comes from a seed, so a
// scene is the same picture every time it is drawn.

/// Numbers that look random and never change: the same seed gives the same run.
struct SceneDice {
    private var state: UInt64
    init(_ seed: Int) { state = UInt64(bitPattern: Int64(seed)) &* 0x9E37_79B9_7F4A_7C15 | 1 }

    mutating func next() -> Double {
        state ^= state << 13; state ^= state >> 7; state ^= state << 17
        return Double(state >> 11) / Double(1 << 53)
    }
    mutating func next(_ range: ClosedRange<Double>) -> Double { range.lowerBound + next() * (range.upperBound - range.lowerBound) }
}

extension Color {
    /// A paint, by its hex.
    static func paint(_ hex: UInt32, _ alpha: Double = 1) -> Color {
        Color(.sRGB, red: Double((hex >> 16) & 0xff) / 255, green: Double((hex >> 8) & 0xff) / 255, blue: Double(hex & 0xff) / 255, opacity: alpha)
    }
}

/// The canvas, 320 by 180, and what can be painted on it.
struct ScenePainter {
    static let size = CGSize(width: 320, height: 180)
    var c: GraphicsContext

    func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
    func down(_ colors: [UInt32], _ from: Double, _ to: Double) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors: colors.map { .paint($0) }), startPoint: p(0, from), endPoint: p(0, to))
    }
    func across(_ colors: [UInt32], _ from: Double, _ to: Double) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors: colors.map { .paint($0) }), startPoint: p(from, 0), endPoint: p(to, 0))
    }
    func shape(_ points: [(Double, Double)], _ fill: GraphicsContext.Shading) { c.fill(outline(points), with: fill) }
    func outline(_ points: [(Double, Double)], closed: Bool = true) -> Path {
        var path = Path()
        for (index, point) in points.enumerated() { index == 0 ? path.move(to: p(point.0, point.1)) : path.addLine(to: p(point.0, point.1)) }
        if closed { path.closeSubpath() }
        return path
    }
    func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ fill: GraphicsContext.Shading, corner: Double = 0) {
        c.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: corner), with: fill)
    }
    func line(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ hex: UInt32, _ width: Double = 1, _ alpha: Double = 1) {
        c.stroke(outline([(x1, y1), (x2, y2)], closed: false), with: .color(.paint(hex, alpha)), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }

    // MARK: The sky

    func sky(_ colors: [UInt32], to bottom: Double = 180) { rect(0, 0, 320, 180, down(colors, 0, bottom)) }

    func stars(_ count: Int, seed: Int, to bottom: Double = 110, bright: Double = 0.9) {
        var dice = SceneDice(seed)
        for _ in 0 ..< count {
            let x = dice.next(0...320), y = dice.next(0...bottom), size = dice.next(0.35...1.25)
            let fade = bright * dice.next(0.35...1) * (1 - y / bottom * 0.7)
            c.fill(Path(ellipseIn: CGRect(x: x - size / 2, y: y - size / 2, width: size, height: size)), with: .color(.paint(0xfff8e8, fade)))
        }
    }

    /// A star with light round it and four fine rays.
    func star(_ x: Double, _ y: Double, _ size: Double, _ hex: UInt32 = 0xfff3cf) {
        glow(x, y, size * 5, hex, 0.55)
        for (dx, dy) in [(1.0, 0.0), (0.0, 1.0)] {
            shape([(x - dx * size * 3 - dy * 0.35, y - dy * size * 3 - dx * 0.35), (x + dy * size * 0.45, y + dx * size * 0.45),
                   (x + dx * size * 3 + dy * 0.35, y + dy * size * 3 + dx * 0.35), (x - dy * size * 0.45, y - dx * size * 0.45)], .color(.paint(hex, 0.9)))
        }
        c.fill(Path(ellipseIn: CGRect(x: x - size * 0.7, y: y - size * 0.7, width: size * 1.4, height: size * 1.4)), with: .color(.paint(0xffffff)))
    }

    func glow(_ x: Double, _ y: Double, _ radius: Double, _ hex: UInt32, _ alpha: Double = 0.6) {
        c.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
               with: .radialGradient(Gradient(stops: [.init(color: .paint(hex, alpha), location: 0), .init(color: .paint(hex, alpha * 0.32), location: 0.35),
                                                      .init(color: .paint(hex, 0), location: 1)]), center: p(x, y), startRadius: 0, endRadius: radius))
    }

    func sun(_ x: Double, _ y: Double, _ radius: Double, _ hex: UInt32 = 0xfff1c4, glow light: UInt32 = 0xffc46b) {
        glow(x, y, radius * 7, light, 0.5)
        glow(x, y, radius * 2.6, light, 0.75)
        c.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)), with: .color(.paint(hex)))
    }

    /// The moon, `lit` from a thin crescent (0) to full (1), its light on the right.
    func moon(_ x: Double, _ y: Double, _ radius: Double, lit: Double = 0.2) {
        glow(x, y, radius * 5, 0xdfe9ff, 0.38)
        var path = Path()
        path.addArc(center: p(x, y), radius: radius, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
        let bend = radius * (1 - 2 * lit)
        path.addCurve(to: p(x, y - radius), control1: p(x + bend * 1.33, y + radius * 0.72), control2: p(x + bend * 1.33, y - radius * 0.72))
        c.fill(path, with: .color(.paint(0xfdf7e6)))
    }

    /// A bank of cloud: soft round heaps along a line.
    func cloud(_ x: Double, _ y: Double, _ width: Double, _ hex: UInt32, _ alpha: Double = 0.85, seed: Int = 3, tall: Double = 0.24) {
        var dice = SceneDice(seed), soft = c
        soft.addFilter(.blur(radius: 2.2))
        let heaps = max(5, Int(width / 9))
        for index in 0 ..< heaps {
            let t = (Double(index) + 0.5) / Double(heaps), swell = sin(t * .pi)
            let r = width * tall * (0.35 + 0.65 * swell) * dice.next(0.7...1.1)
            soft.fill(Path(ellipseIn: CGRect(x: x + t * width - r, y: y - r * 0.72 - swell * width * 0.05, width: r * 2, height: r * 1.3)), with: .color(.paint(hex, alpha)))
        }
    }

    // MARK: The land

    /// A line of hills from side to side: `rough` 0 for dunes, 1 for crags.
    func ridgeLine(seed: Int, base: Double, height: Double, rough: Double, step: Double = 2) -> [(Double, Double)] {
        var dice = SceneDice(seed)
        let waves = (0 ..< 7).map { index in
            (reach: pow(rough * 0.42 + 0.3, Double(index)), rate: pow(2.05, Double(index)) * dice.next(0.8...1.2) * 0.013, phase: dice.next(0...(2 * .pi)))
        }
        let total = waves.reduce(0) { $0 + $1.reach }
        return stride(from: 0.0, through: 320.0, by: step).map { x in
            let sum = waves.reduce(0.0) { sum, wave in
                let turn = sin(x * wave.rate + wave.phase)
                return sum + wave.reach * ((1 - rough) * (turn + 1) / 2 + rough * (1 - abs(turn)))
            }
            return (x, base - height * sum / total)
        }
    }

    func land(_ line: [(Double, Double)], _ colors: [UInt32], to bottom: Double = 180) {
        let top = line.map(\.1).min() ?? 0
        shape(line + [(320, bottom), (0, bottom)], down(colors, top, bottom))
    }

    /// A ridge with the light on one side of every crag: the slopes that face it are painted lighter.
    func ridge(seed: Int, base: Double, height: Double, rough: Double = 0.7, _ colors: [UInt32], light: UInt32? = nil, from right: Bool = true, strength: Double = 0.35) {
        let line = ridgeLine(seed: seed, base: base, height: height, rough: rough)
        land(line, colors)
        guard let light else { return }
        for index in 1 ..< line.count {
            let a = line[index - 1], b = line[index], rise = right ? a.1 - b.1 : b.1 - a.1
            guard rise < -0.12 else { continue }
            let deep = min(26, 5 - rise * 11), slide = right ? -deep * 0.35 : deep * 0.35
            shape([(a.0, a.1), (b.0 + 0.2, b.1), (b.0 + 0.2 + slide, b.1 + deep), (a.0 + slide, a.1 + deep)],
                  .linearGradient(Gradient(colors: [.paint(light, strength), .paint(light, 0)]), startPoint: p(a.0, a.1), endPoint: p(a.0 + slide, a.1 + deep)))
        }
    }

    /// One dune: a crest that runs from the skyline down toward the eye, lit on one side, in shadow on the other.
    func dune(_ x: Double, _ y: Double, _ width: Double, _ bottom: Double, lit: [UInt32], shade: [UInt32], lean: Double = 0.18) {
        let left = x - width * 0.5, right = x + width * 0.5
        var bright = Path()
        bright.move(to: p(left, bottom))
        bright.addCurve(to: p(x, y), control1: p(left + width * 0.22, bottom - (bottom - y) * 0.1), control2: p(x - width * 0.16, y + 1))
        bright.addCurve(to: p(x + width * lean, bottom), control1: p(x + width * 0.13, y + (bottom - y) * 0.36), control2: p(x - width * 0.11, y + (bottom - y) * 0.6))
        bright.closeSubpath()
        var dark = Path()
        dark.move(to: p(x, y))
        dark.addCurve(to: p(right, bottom), control1: p(x + width * 0.12, y + 3), control2: p(right - width * 0.2, bottom - (bottom - y) * 0.1))
        dark.addLine(to: p(x + width * lean, bottom))
        dark.addCurve(to: p(x, y), control1: p(x - width * 0.11, y + (bottom - y) * 0.6), control2: p(x + width * 0.13, y + (bottom - y) * 0.36))
        dark.closeSubpath()
        c.fill(dark, with: down(shade, y, bottom))
        c.fill(bright, with: down(lit, y, bottom))
    }

    func mist(_ y: Double, _ height: Double, _ hex: UInt32, _ alpha: Double = 0.5) {
        rect(0, y - height / 2, 320, height, .linearGradient(Gradient(colors: [.paint(hex, 0), .paint(hex, alpha), .paint(hex, 0)]), startPoint: p(0, y - height / 2), endPoint: p(0, y + height / 2)))
    }

    /// Small stones on the ground, nearer ones larger.
    func stones(_ count: Int, seed: Int, from top: Double, _ hex: UInt32, light: UInt32) {
        var dice = SceneDice(seed)
        for _ in 0 ..< count {
            let near = pow(dice.next(), 1.5), y = top + (176 - top) * near, x = dice.next(0...320), w = 1 + near * dice.next(2...6), h = w * dice.next(0.45...0.7)
            c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)), with: .color(.paint(hex, 0.8)))
            c.fill(Path(ellipseIn: CGRect(x: x + w * 0.1, y: y, width: w * 0.7, height: h * 0.45)), with: .color(.paint(light, 0.6)))
        }
    }

    // MARK: Water

    /// Still water from `top` down, with the light lying on it under `x`.
    func water(_ top: Double, _ colors: [UInt32], light: UInt32, under x: Double? = nil, seed: Int = 5, count: Int = 90) {
        rect(0, top, 320, 180 - top, down(colors, top, 180))
        var dice = SceneDice(seed)
        for _ in 0 ..< count {
            let near = dice.next(), y = top + 1 + (178 - top) * near * near, width = 3 + near * 20
            let at = x.map { $0 + dice.next(-1...1) * (8 + near * 46) * dice.next(0.2...1) } ?? dice.next(0...320)
            line(at - width / 2, y, at + width / 2, y, light, 0.4 + near * 0.9, dice.next(0.12...(x == nil ? 0.35 : 0.65)))
        }
    }

    /// A row of waves along `y`, their crests breaking white.
    func waves(_ y: Double, _ height: Double, _ length: Double, _ colors: [UInt32], foam: UInt32 = 0xdff0f5, foamed: Double = 0.7, shift: Double = 0, seed: Int = 1) {
        var dice = SceneDice(seed), path = Path(), crests: [(Double, Double, Double)] = []
        path.move(to: p(-40, 180))
        var x = -40.0 + shift
        path.addLine(to: p(x, y))
        while x < 340 {
            let run = length * dice.next(0.75...1.25), rise = height * dice.next(0.6...1.15)
            path.addCurve(to: p(x + run * 0.62, y - rise), control1: p(x + run * 0.25, y), control2: p(x + run * 0.42, y - rise * 0.95))
            path.addCurve(to: p(x + run, y), control1: p(x + run * 0.78, y - rise * 0.9), control2: p(x + run * 0.7, y))
            crests.append((x + run * 0.62, y - rise, run))
            x += run
        }
        path.addLine(to: p(360, 180)); path.closeSubpath()
        c.fill(path, with: down(colors, y - height, min(180, y + 60)))
        for crest in crests {
            var white = Path()
            white.move(to: p(crest.0 - crest.2 * 0.24, crest.1 + height * 0.26))
            white.addQuadCurve(to: p(crest.0 + crest.2 * 0.17, crest.1 + height * 0.2), control: p(crest.0, crest.1 - height * 0.12))
            white.addQuadCurve(to: p(crest.0 - crest.2 * 0.24, crest.1 + height * 0.26), control: p(crest.0, crest.1 + height * 0.12))
            c.fill(white, with: .color(.paint(foam, foamed)))
        }
    }

    // MARK: What grows

    func palm(_ x: Double, _ y: Double, _ height: Double, lean: Double = 6, trunk: UInt32 = 0x4a3423, leaf: UInt32 = 0x2f5b32, light: UInt32 = 0x6f9a48, dates: Bool = false, seed: Int = 2) {
        let top = p(x + lean, y - height), wide = height * 0.045
        var body = Path()
        body.move(to: p(x - wide, y))
        body.addQuadCurve(to: p(top.x - wide * 0.55, top.y), control: p(x + lean * 0.15 - wide * 0.8, y - height * 0.55))
        body.addLine(to: p(top.x + wide * 0.55, top.y))
        body.addQuadCurve(to: p(x + wide, y), control: p(x + lean * 0.15 + wide * 0.8, y - height * 0.55))
        c.fill(body, with: .color(.paint(trunk)))
        for index in 1 ..< Int(height / 3) {
            let t = Double(index) * 3 / height, at = x + lean * t * t, w = wide * (1 - t * 0.4)
            line(at - w, y - height * t, at + w, y - height * t - 0.8, 0x000000, 0.5, 0.28)
        }
        if dates {
            for side in [-1.0, 1.0] {
                for index in 0 ..< 11 {
                    let a = Double(index)
                    c.fill(Path(ellipseIn: CGRect(x: top.x + side * (2.5 + a.truncatingRemainder(dividingBy: 3) * 1.5) - 1, y: top.y + 2.5 + a * 0.75, width: 2.1, height: 2.7)), with: .color(.paint(index.isMultiple(of: 2) ? 0x9c4a1a : 0xc26a24)))
                }
            }
        }
        var dice = SceneDice(seed)
        for (index, angle) in [200.0, 338, 178, 2, 222, 316, 245, 294, 270, 160, 22].enumerated() {
            let reach = height * dice.next(0.42...0.54), a = angle * .pi / 180
            let tip = p(top.x + cos(a) * reach, top.y + sin(a) * reach * 0.62 + reach * 0.3)
            let bend = p(top.x + cos(a) * reach * 0.55, top.y + sin(a) * reach * 0.95 - reach * 0.06)
            let paint = index.isMultiple(of: 2) ? leaf : light
            var spine = Path(); spine.move(to: top); spine.addQuadCurve(to: tip, control: bend)
            c.stroke(spine, with: .color(.paint(paint)), lineWidth: max(0.5, height * 0.014))
            for part in 2 ... 15 {
                let t = Double(part) / 15, u = 1 - t
                let at = p(u * u * top.x + 2 * u * t * bend.x + t * t * tip.x, u * u * top.y + 2 * u * t * bend.y + t * t * tip.y)
                let dx = 2 * u * (bend.x - top.x) + 2 * t * (tip.x - bend.x), dy = 2 * u * (bend.y - top.y) + 2 * t * (tip.y - bend.y), long = hypot(dx, dy)
                let length = reach * 0.24 * sin(.pi * (0.16 + 0.8 * t))
                for side in [-1.0, 1.0] {
                    let nx = -dy / long * side, ny = dx / long * side
                    line(at.x, at.y, at.x + (nx * 0.62 + dx / long * 0.75) * length, at.y + (ny * 0.62 + dy / long * 0.75) * length + length * 0.22, paint, max(0.35, height * 0.011))
                }
            }
        }
    }

    /// A round tree on a bent trunk (olive, sidr): leaves in small dabs, the light from above.
    func tree(_ x: Double, _ y: Double, _ height: Double, leaf: UInt32 = 0x4d6338, light: UInt32 = 0x8b9f62, trunk: UInt32 = 0x46382a, seed: Int = 4) {
        var dice = SceneDice(seed)
        var stem = Path()
        stem.move(to: p(x - height * 0.07, y)); stem.addQuadCurve(to: p(x - height * 0.03, y - height * 0.5), control: p(x + height * 0.02, y - height * 0.25))
        stem.addLine(to: p(x + height * 0.05, y - height * 0.5)); stem.addQuadCurve(to: p(x + height * 0.08, y), control: p(x + height * 0.09, y - height * 0.25))
        c.fill(stem, with: .color(.paint(trunk)))
        for index in 0 ..< 85 {
            let a = dice.next(0...(2 * .pi)), r = dice.next().squareRoot(), size = height * dice.next(0.07...0.15)
            let at = p(x + cos(a) * r * height * 0.45, y - height * 0.66 + sin(a) * r * height * 0.32)
            let high = at.y < y - height * 0.7
            c.fill(Path(ellipseIn: CGRect(x: at.x - size / 2, y: at.y - size * 0.4, width: size, height: size * 0.8)), with: .color(.paint(high && index > 25 ? light : leaf, 0.9)))
        }
    }

    func reeds(_ from: Double, _ to: Double, _ y: Double, _ height: Double, _ hex: UInt32, seed: Int, every: Double = 3) {
        var dice = SceneDice(seed), x = from
        while x < to {
            let tall = height * dice.next(0.55...1.1), lean = dice.next(-0.22...0.22) * tall
            var blade = Path(); blade.move(to: p(x, y)); blade.addQuadCurve(to: p(x + lean, y - tall), control: p(x, y - tall * 0.6))
            c.stroke(blade, with: .color(.paint(hex)), style: StrokeStyle(lineWidth: 1, lineCap: .round))
            if dice.next() > 0.55 { c.fill(Path(ellipseIn: CGRect(x: x + lean - 1.1, y: y - tall - 5, width: 2.2, height: 7)), with: .color(.paint(0x6b4a2b))) }
            x += every * dice.next(0.6...1.5)
        }
    }

    // MARK: What is built

    /// The Kaaba, two sides seen: `w` wide, its foot at `y`.
    func kaabah(_ x: Double, _ y: Double, _ w: Double) {
        let h = w * 0.82, mid = x + w * 0.56, dip = w * 0.1
        c.fill(Path(ellipseIn: CGRect(x: x - w * 0.08, y: y - w * 0.06, width: w * 1.16, height: w * 0.2)), with: .color(.paint(0x000000, 0.22)))
        shape([(x, y - dip * 0.8), (mid, y), (mid, y - h), (x, y - h + dip * 0.55)], across([0x15130f, 0x2b2620], x, mid))
        shape([(mid, y), (x + w, y - dip), (x + w, y - h + dip * 0.7), (mid, y - h)], across([0x3a332a, 0x24201a], mid, x + w))
        let a = h * 0.74, b = h * 0.6
        shape([(x, y - a + dip * 0.35), (mid, y - a - dip * 0.15), (mid, y - b - dip * 0.15), (x, y - b + dip * 0.28)], across([0xb98a2e, 0xe5bf62], x, mid))
        shape([(mid, y - a - dip * 0.15), (x + w, y - a + dip * 0.42), (x + w, y - b + dip * 0.36), (mid, y - b - dip * 0.15)], across([0xe9c56b, 0xa67a26], mid, x + w))
        shape([(mid + w * 0.09, y - dip * 0.22), (mid + w * 0.2, y - dip * 0.45), (mid + w * 0.2, y - h * 0.44), (mid + w * 0.09, y - h * 0.46)], down([0xf0cd77, 0xa87b27], y - h * 0.46, y))
    }

    /// A wall of courses of stone, light from above.
    func masonry(_ x: Double, _ y: Double, _ w: Double, _ h: Double, course: Double, _ colors: [UInt32], joint: UInt32, seed: Int = 6) {
        var dice = SceneDice(seed), row = 0, top = y
        while top < y + h - 0.2 {
            let tall = min(course, y + h - top)
            var at = x - (row.isMultiple(of: 2) ? 0 : course)
            while at < x + w {
                let long = course * dice.next(1.5...2.6), left = max(at, x), right = min(at + long, x + w)
                if right > left { rect(left, top, right - left - 0.5, tall - 0.5, .color(.paint(colors[Int(dice.next() * Double(colors.count)) % colors.count])), corner: 0.4) }
                at += long
            }
            top += course; row += 1
        }
        c.stroke(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(.paint(joint, 0.35)), lineWidth: 0.4)
    }

    /// A round arch as a path: `w` wide, `h` tall with its foot at `y`; `point` lifts its crown to a point.
    func arch(_ x: Double, _ y: Double, _ w: Double, _ h: Double, point: Double = 0.12) -> Path {
        var path = Path()
        let spring = y - h + w * (0.5 + point)
        path.move(to: p(x, y)); path.addLine(to: p(x, spring))
        path.addCurve(to: p(x + w / 2, y - h), control1: p(x, spring - w * 0.34), control2: p(x + w * 0.27, y - h + w * point * 0.75))
        path.addCurve(to: p(x + w, spring), control1: p(x + w * 0.73, y - h + w * point * 0.75), control2: p(x + w, spring - w * 0.34))
        path.addLine(to: p(x + w, y)); path.closeSubpath()
        return path
    }

    func minaret(_ x: Double, _ y: Double, _ h: Double, _ colors: [UInt32], w: Double = 9) {
        let fill = across(colors, x - w / 2, x + w / 2)
        rect(x - w / 2, y - h * 0.62, w, h * 0.62, fill)
        rect(x - w * 0.72, y - h * 0.64, w * 1.44, h * 0.03, fill)
        rect(x - w * 0.36, y - h * 0.84, w * 0.72, h * 0.2, fill)
        rect(x - w * 0.52, y - h * 0.855, w * 1.04, h * 0.022, fill)
        var cap = Path(); cap.move(to: p(x - w * 0.34, y - h * 0.855)); cap.addQuadCurve(to: p(x, y - h), control: p(x - w * 0.36, y - h * 0.94))
        cap.addQuadCurve(to: p(x + w * 0.34, y - h * 0.855), control: p(x + w * 0.36, y - h * 0.94)); cap.closeSubpath()
        c.fill(cap, with: fill)
        c.fill(arch(x - w * 0.12, y - h * 0.7, w * 0.24, h * 0.09), with: .color(.paint(0x2a2320, 0.6)))
        for level in [0.18, 0.4] { c.fill(arch(x - w * 0.13, y - h * level, w * 0.26, h * 0.08), with: .color(.paint(0x2a2320, 0.45))) }
    }

    /// A black hair tent, its poles showing, a lamp lit inside when `lit`.
    func tent(_ x: Double, _ y: Double, _ w: Double, _ hex: UInt32, side: UInt32, lit: Bool = false) {
        let h = w * 0.42
        if lit { glow(x + w * 0.5, y - h * 0.25, w * 0.7, 0xffb14e, 0.6) }
        shape([(x, y), (x + w * 0.2, y - h * 0.8), (x + w * 0.5, y - h), (x + w * 0.8, y - h * 0.8), (x + w, y)], .color(.paint(hex)))
        shape([(x + w * 0.32, y), (x + w * 0.42, y - h * 0.62), (x + w * 0.58, y - h * 0.62), (x + w * 0.68, y)], .color(lit ? .paint(0xffc873) : .paint(side)))
        line(x, y, x - w * 0.14, y + 1, 0x2a2018, 0.5); line(x + w, y, x + w * 1.14, y + 1, 0x2a2018, 0.5)
        line(x + w * 0.5, y - h, x + w * 0.5, y - h - 2.5, 0x2a2018, 0.8)
    }

    /// A wooden ship seen from its side, `w` long, its waterline at `y`.
    func ship(_ x: Double, _ y: Double, _ w: Double, sail: Bool = true, wood: [UInt32] = [0x8a5a32, 0x4b2d18], cloth: [UInt32] = [0xf1e2c4, 0xc7ab7c], tilt: Double = 0) {
        var part = self
        part.c.translateBy(x: x + w / 2, y: y); part.c.rotate(by: .degrees(tilt)); part.c.translateBy(x: -w / 2, y: 0)
        let h = w * 0.17
        if sail {
            part.line(w * 0.48, -h, w * 0.48, -w * 0.74, 0x3b2415, w * 0.014)
            var cloth0 = Path()
            cloth0.move(to: p(w * 0.2, -w * 0.26)); cloth0.addQuadCurve(to: p(w * 0.86, -w * 0.72), control: p(w * 0.44, -w * 0.6))
            cloth0.addQuadCurve(to: p(w * 0.74, -w * 0.24), control: p(w * 0.92, -w * 0.42)); cloth0.addQuadCurve(to: p(w * 0.2, -w * 0.26), control: p(w * 0.46, -w * 0.18))
            cloth0.closeSubpath()
            part.c.fill(cloth0, with: part.down(cloth, -w * 0.72, -w * 0.18))
            part.line(w * 0.14, -w * 0.23, w * 0.9, -w * 0.75, 0x3b2415, w * 0.011)
        }
        var hull = Path()
        hull.move(to: p(0, -h * 1.35)); hull.addQuadCurve(to: p(w, -h * 1.6), control: p(w * 0.5, -h * 0.45))
        hull.addQuadCurve(to: p(w * 0.82, h * 0.5), control: p(w * 0.95, h * 0.1)); hull.addLine(to: p(w * 0.16, h * 0.5))
        hull.addQuadCurve(to: p(0, -h * 1.35), control: p(w * 0.03, h * 0.05)); hull.closeSubpath()
        part.c.fill(hull, with: part.down(wood, -h * 1.5, h * 0.5))
        for index in 1 ... 4 {
            let t = Double(index) / 5
            var plank = Path(); plank.move(to: p(w * 0.02 + w * 0.05 * t, -h * 1.35 + h * 1.6 * t))
            plank.addQuadCurve(to: p(w * 0.98 - w * 0.07 * t, -h * 1.6 + h * 1.85 * t), control: p(w * 0.5, -h * 0.45 + h * 1.02 * t))
            part.c.stroke(plank, with: .color(.paint(0x2a180c, 0.45)), lineWidth: 0.5)
        }
    }
}

/// A scene on its canvas: as wide as it is given, always 16 by 9, the same picture in every language.
struct SceneCanvas: View, Equatable {
    let scene: String
    /// Only a band this tall, as wide as it is offered, cut a little below the scene's middle: the
    /// ground and what stands on it, not the open sky.
    var band: CGFloat? = nil
    /// The picture in this shape instead of its own 16 by 9, cut at the same place as a band.
    var ratio: CGFloat? = nil
    /// Whatever size it is offered, cut like a band: a card's top, as tall as the words on it.
    var fills = false

    static func == (a: SceneCanvas, b: SceneCanvas) -> Bool { a.scene == b.scene && a.band == b.band && a.ratio == b.ratio && a.fills == b.fills }

    var body: some View {
        // No ratio at all for the band: a ratio of nil means the canvas's own square.
        if fills {
            canvas
        } else if let band {
            canvas.frame(maxWidth: .infinity).frame(height: band)
        } else {
            canvas.aspectRatio(ratio ?? ScenePainter.size.width / ScenePainter.size.height, contentMode: .fit)
        }
    }

    private var canvas: some View {
        Canvas(rendersAsynchronously: false) { context, size in
            guard let paint = ArticleScenes.all[scene] else { return }
            var inner = context
            let scale = max(size.width / ScenePainter.size.width, size.height / ScenePainter.size.height)
            inner.translateBy(x: (size.width - ScenePainter.size.width * scale) / 2, y: (size.height - ScenePainter.size.height * scale) * (band == nil && ratio == nil && !fills ? 0.5 : ArticleScenes.cut[scene] ?? 0.7))
            inner.scaleBy(x: scale, y: scale)
            paint(ScenePainter(c: inner))
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}
#endif
