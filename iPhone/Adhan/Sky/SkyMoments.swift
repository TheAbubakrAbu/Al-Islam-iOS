// The sky's moments: sun rays and lit clouds at the two ends of the day, the Milky Way and the shooting
// stars at night, and the rings that leave the minaret while the adhan sounds (Abu, 2026-12-15: "add
// more cool stuff but don't make it a resource hog"). The middle of the day has its own, in
// SkyDaytime.swift, which keeps the rule below too.
//
// The rule every one of them keeps: NOTHING here runs a clock in the app.
//  - What stands still (rays, clouds, Milky Way, most of the stars) is drawn ONCE into a layer with no
//    inputs, and from then on only moved or faded.
//  - What moves is handed to Core Animation, which plays it in the system's own render process: the
//    app does not wake for a frame of it.
//  - What comes and goes (a shooting star, a glint, a plane) is one short animation on a loose timer, then nothing.
// The night card paid for this: its 88 stars used to be redrawn six times a second.
// Everything stops when the card is off screen, in Low Power Mode and with Reduce Motion.
#if os(iOS)
import SwiftUI
import UIKit

/// The same small generator `SkyStars` uses, so a drawing comes out the same on every launch.
struct SkySeed {
    var state: UInt64
    mutating func next() -> Double {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Double((state >> 33) & 0xFFFF) / Double(0xFFFF)
    }
    mutating func next(_ range: ClosedRange<Double>) -> Double {
        range.lowerBound + next() * (range.upperBound - range.lowerBound)
    }
}

// MARK: - The two ends of the day

/// The fan of light round a low sun. Drawn once; `SkyAtmosphere` moves it with the sun and fades it as
/// the sun climbs.
struct SkySunRays: View {
    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = size.width / 2
            var seed = SkySeed(state: 0x5A11_4A75)
            context.addFilter(.blur(radius: radius * 0.018))
            let count = 18
            for index in 0..<count {
                // Evenly placed and then nudged: a fan with no nudge is a cartoon sun.
                let angle = (Double(index) + seed.next(-0.32...0.32)) / Double(count) * 2 * .pi
                let half = seed.next(0.020...0.062)
                let reach = radius * seed.next(0.62...1.0)
                var ray = Path()
                ray.move(to: center)
                ray.addLine(to: CGPoint(x: center.x + cos(angle - half) * reach, y: center.y + sin(angle - half) * reach))
                ray.addLine(to: CGPoint(x: center.x + cos(angle + half) * reach, y: center.y + sin(angle + half) * reach))
                ray.closeSubpath()
                context.fill(ray, with: .radialGradient(
                    Gradient(stops: [
                        .init(color: Color(red: 1, green: 0.93, blue: 0.74).opacity(0.42), location: 0),
                        .init(color: Color(red: 1, green: 0.86, blue: 0.62).opacity(0.20), location: 0.45),
                        .init(color: Color(red: 1, green: 0.80, blue: 0.60).opacity(0), location: 1),
                    ]),
                    center: center, startRadius: 0, endRadius: reach))
            }
        }
        .allowsHitTesting(false)
    }
}

/// Thin high clouds lit from under by a low sun: rose higher up, gold by the horizon. They are there at
/// dawn and at sunset and gone by day, so they read as the light and not as the weather (and a sky that
/// shows the real weather leaves them out, see `SkyCard`).
struct SkyLitClouds: View {
    var body: some View {
        Canvas { context, size in
            var seed = SkySeed(state: 0xC1_0D5)
            context.addFilter(.blur(radius: 1.6))
            for index in 0..<11 {
                let low = Double(index) / 10
                let y = size.height * (0.34 + 0.52 * low) + seed.next(-3...3)
                let width = size.width * seed.next(0.22...0.50)
                let x = size.width * seed.next(-0.05...1.05)
                let thickness = seed.next(1.6...3.8)
                let color = Color(red: 1, green: 0.64 + 0.18 * low, blue: 0.62 - 0.10 * low)
                // Each is a few strands, one above the other and each a little shorter, as cirrus is.
                for strand in 0..<3 {
                    let length = width * (1 - 0.24 * Double(strand))
                    let rect = CGRect(x: x - length / 2 + seed.next(-10...10), y: y - Double(strand) * thickness * 1.15,
                                      width: length, height: thickness)
                    context.fill(Path(ellipseIn: rect), with: .linearGradient(
                        Gradient(colors: [color.opacity(0), color.opacity(0.50 - 0.12 * Double(strand)), color.opacity(0)]),
                        startPoint: CGPoint(x: rect.minX, y: rect.midY), endPoint: CGPoint(x: rect.maxX, y: rect.midY)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - The night

/// The stars over the night prayers: the Milky Way and the still stars in one layer that is drawn once,
/// the brightest few twinkling over it, all of it sliding a little across the sky as the night goes on
/// (or as it is dragged), and now and then a shooting star.
///
/// Positions come from a fixed seed (`SkyStars`), so the sky does not reshuffle itself on every render.
/// The whole-tab sky (`SkyPageBackground`) draws the same field under the rows.
struct StarFieldView: View {
    @Environment(\.appearance) private var appearance

    let opacity: Double
    /// The moment the sky is drawn for, which says how far across the stars have moved.
    let moment: Date
    /// True while the card is off screen (another tab is selected): TabView keeps the card alive.
    let paused: Bool

    private var moves: Bool { opacity > 0.01 && !paused && !appearance.reduceAnimations }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let tile = CGSize(width: size.width * SkyStars.tileWidth, height: size.height * SkyStars.tileHeight)
            let drift = SkyStars.drift(at: moment)
            ZStack {
                // Not in the tree at all by day: no layer, no memory.
                if opacity > 0 {
                    ZStack {
                        SkyStarTile()
                        SkyTwinkle(moves: moves)
                    }
                    .frame(width: tile.width, height: tile.height)
                    .position(x: size.width * (0.5 + drift), y: tile.height / 2)
                    .opacity(opacity)
                    .transition(.opacity)
                    // Full night only: a streak across Maghrib's or Fajr's bright sky would not be seen.
                    SkyShootingStars(active: moves && opacity > 0.7)
                }
            }
            .frame(width: size.width, height: size.height)
            .animation(.easeInOut(duration: 0.6), value: opacity)
        }
        // The stars go the way the moon does, which is left to right in every language (`SkyCard.arc`).
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The still part of the night. No inputs, so once drawn it is only ever moved and faded.
private struct SkyStarTile: View {
    var body: some View {
        Canvas { context, size in
            let sky = CGSize(width: size.width / SkyStars.tileWidth, height: size.height / SkyStars.tileHeight)
            let margin = (size.width - sky.width) / 2
            for shift in [-1.0, 0, 1] {
                var copy = context
                copy.translateBy(x: margin + shift * sky.width, y: 0)
                Self.drawMilkyWay(in: copy, sky: sky)
                for star in SkyStars.still {
                    SkyStars.draw(star, in: copy, size: sky, alpha: star.brightness * 0.72)
                }
            }
        }
    }

    /// A band of soft light and star dust climbing from the horizon, with the dark lane that splits it.
    private static func drawMilkyWay(in context: GraphicsContext, sky: CGSize) {
        var seed = SkySeed(state: 0x6A1A_C71C)
        let foot = CGPoint(x: sky.width * 0.20, y: sky.height * 0.60)
        let head = CGPoint(x: sky.width * 0.76, y: sky.height * -0.06)
        let length = hypot(head.x - foot.x, head.y - foot.y)
        guard length > 1 else { return }
        let along = CGPoint(x: (head.x - foot.x) / length, y: (head.y - foot.y) / length)
        func point(_ t: Double, _ side: Double) -> CGPoint {
            // A slight bow, so it is a river and not a ruler.
            let bow = sin(t * .pi) * length * 0.05
            return CGPoint(x: foot.x + along.x * length * t - along.y * (side + bow),
                           y: foot.y + along.y * length * t + along.x * (side + bow))
        }
        let breadth = min(sky.width, length) * 0.085
        // It comes out of the dark and goes back into it, with no end to see.
        func fade(_ t: Double) -> Double { min(max(sin(t * .pi), 0) * 1.6, 1) }

        var glow = context
        glow.addFilter(.blur(radius: breadth * 0.42))
        for index in 0..<22 {
            let t = (Double(index) + seed.next()) / 22
            let center = point(t, seed.next(-0.35...0.35) * breadth)
            let radius = breadth * seed.next(0.55...1.15)
            let warm = seed.next()
            let color = Color(red: 0.58 + 0.20 * warm, green: 0.66 + 0.06 * warm, blue: 1)
            glow.fill(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                      with: .color(color.opacity(0.095 * fade(t))))
        }
        var lane = Path()
        lane.move(to: point(0.10, breadth * 0.10))
        for step in 1...8 { lane.addLine(to: point(0.10 + 0.085 * Double(step), seed.next(-0.22...0.26) * breadth)) }
        var rift = context
        rift.addFilter(.blur(radius: breadth * 0.14))
        // The lane is the glow missing, not something dark in front of it: painted, it was a smear across
        // the paler sky of dawn.
        rift.blendMode = .destinationOut
        rift.stroke(lane, with: .color(.black.opacity(0.75)),
                    style: StrokeStyle(lineWidth: breadth * 0.22, lineCap: .round, lineJoin: .round))

        // As thick with stars on the whole tab, where the band is twice as long, as on the card.
        for _ in 0..<Int(min(length * 0.72, 480)) {
            // Three throws of the dice averaged: thick in the middle of the band, thin at its edges.
            let side = (seed.next(-1...1) + seed.next(-1...1) + seed.next(-1...1)) / 3
            let t = seed.next()
            let center = point(t, side * breadth * 2.3)
            let radius = seed.next(0.24...0.56)
            context.fill(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)),
                         with: .color(.white.opacity(seed.next(0.16...0.55) * fade(t))))
        }
    }
}

/// The brightest stars, each a tiny layer whose light Core Animation breathes. Stepped, not smooth: a
/// star's light changes by under a tenth a step, so two steps a second look the same as sixty, and
/// the screen is only redrawn when a step is due. Which is why every star steps on the SAME beat
/// (`SkyBeat`; its period and its head start are whole numbers of steps): sixteen stars on sixteen beats
/// would have the screen redrawn sixty times a second again.
private struct SkyTwinkle: UIViewRepresentable {
    let moves: Bool

    func makeUIView(context: Context) -> SkyTwinkleView { SkyTwinkleView() }
    func updateUIView(_ view: SkyTwinkleView, context: Context) { view.moves = moves }
}

private final class SkyTwinkleView: UIView {
    var moves = false { didSet { if moves != oldValue { animate() } } }
    private var stars: [(layer: CALayer, star: SkyStars.Star)] = []
    private var drawnSize: CGSize = .zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a nib") }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.size != drawnSize, bounds.width > 1 else { return }
        drawnSize = bounds.size
        stars.forEach { $0.layer.removeFromSuperlayer() }
        stars = []
        let sky = CGSize(width: bounds.width / SkyStars.tileWidth, height: bounds.height / SkyStars.tileHeight)
        let margin = (bounds.width - sky.width) / 2
        for star in SkyStars.twinkling {
            for shift in [-1.0, 0, 1] {
                let center = CGPoint(x: margin + (star.x + shift) * sky.width, y: star.y * sky.height)
                guard center.x > -8, center.x < bounds.width + 8 else { continue }
                let dot = CALayer()
                let side = star.radius * 2 * SkyStars.bloom
                dot.frame = CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side)
                dot.contents = SkySprite.star(SkyStars.warmth(star))
                dot.opacity = Float(Self.light(star, turn: 0.1))
                layer.addSublayer(dot)
                stars.append((dot, star))
            }
        }
        animate()
    }

    private static let stepsPerSecond = 2.0

    private static func light(_ star: SkyStars.Star, turn: Double) -> Double {
        min(star.brightness * 1.35 * (0.58 + 0.42 * sin(2 * .pi * turn)), 1)
    }

    private func animate() {
        let start = SkyBeat.start(on: layer)
        for (layer, star) in stars {
            layer.removeAnimation(forKey: "twinkle")
            guard moves else { continue }
            // 6 to 10 seconds a breath: slow enough that no single step shows.
            let steps = Int((12 + 8 * star.phase).rounded())
            let twinkle = CAKeyframeAnimation(keyPath: "opacity")
            twinkle.calculationMode = .discrete
            twinkle.values = (0..<steps).map { Self.light(star, turn: Double($0) / Double(steps) + star.phase) }
            twinkle.duration = Double(steps) / Self.stepsPerSecond
            twinkle.beginTime = start
            twinkle.repeatCount = .infinity
            // Or the app comes back from the background to a frozen sky.
            twinkle.isRemovedOnCompletion = false
            layer.add(twinkle, forKey: "twinkle")
        }
    }
}

/// A star's small picture, in the three tints stars come in; every star's layer shares them.
private enum SkySprite {
    private static let images: [CGImage?] = [
        UIColor.white, UIColor(red: 1, green: 0.90, blue: 0.76, alpha: 1), UIColor(red: 0.78, green: 0.87, blue: 1, alpha: 1),
    ].map(draw)

    static func star(_ warmth: SkyStars.Warmth) -> CGImage? { images[warmth.rawValue] }

    private static func draw(_ color: UIColor) -> CGImage? {
        let side: CGFloat = 12
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        format.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { renderer in
            let context = renderer.cgContext, middle = CGPoint(x: side / 2, y: side / 2)
            let colors = [color.withAlphaComponent(0.34).cgColor, color.withAlphaComponent(0).cgColor] as CFArray
            if let bloom = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                context.drawRadialGradient(bloom, startCenter: middle, startRadius: 0, endCenter: middle, endRadius: side / 2, options: [])
            }
            let core = side / 2 / SkyStars.bloom * 0.72
            context.setFillColor(color.cgColor)
            context.fillEllipse(in: CGRect(x: middle.x - core, y: middle.y - core, width: core * 2, height: core * 2))
        }.cgImage
    }
}

/// The one beat the sky keeps.
///
/// Whatever moves by itself here moves in steps, and every step has the screen drawn again: that, and not
/// what is in the picture, is what a resting sky costs (5 ms a time on the simulator, whether a cloud moved
/// or a whole sheet of rain). So the steps of everything fall together, on the whole seconds of the clock
/// and on even parts of them, and once a second they fall on the countdown's own tick
/// (`CountdownDigits`), which has the screen drawn anyway.
enum SkyBeat {
    /// When an animation on `layer` has to begin for its steps to land on the beat: in the second before now.
    static func start(on layer: CALayer) -> CFTimeInterval {
        let clock = Date().timeIntervalSinceReferenceDate
        return layer.convertTime(CACurrentMediaTime() - (clock - clock.rounded(.down)) - 1, from: nil)
    }
}

/// Something the sky does now and then: one short animation, then nothing until a loose timer comes
/// round again. What it does is `play()`.
class SkyNowAndThenView: UIView {
    /// How long until the first one, and between one and the next, in seconds.
    var first: ClosedRange<TimeInterval> { 5...10 }
    var gap: ClosedRange<TimeInterval> { 18...42 }
    func play() {}

    var active = false {
        didSet {
            guard active != oldValue else { return }
            timer?.invalidate()
            timer = nil
            // The first one soon, so someone who opens the app has a chance of seeing it.
            if active { schedule(after: Self.fixedGap ?? .random(in: first)) }
        }
    }
    private var timer: Timer?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        clipsToBounds = true
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a nib") }

    deinit { timer?.invalidate() }

    #if DEBUG
    /// "-skyMomentEvery <seconds>": a fixed, short gap, for recordings.
    private static let fixedGap: TimeInterval? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-skyMomentEvery"), arguments.indices.contains(index + 1) else { return nil }
        return TimeInterval(arguments[index + 1])
    }()
    #else
    private static let fixedGap: TimeInterval? = nil
    #endif

    private func schedule(after gap: TimeInterval) {
        let timer = Timer(timeInterval: gap, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.active else { return }
                if self.window != nil, self.bounds.width > 40 { self.play() }
                self.schedule(after: Self.fixedGap ?? .random(in: self.gap))
            }
        }
        // Let the system fold the wake into one it was making anyway.
        timer.tolerance = gap * 0.2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Puts `moving` in the sky for as long as its animations last, and takes it out again. One with no
    /// "opacity" among them has to end out of sight, since it shows until the moment it is taken away.
    func run(_ animations: [CAAnimation], on moving: CALayer, for duration: TimeInterval, timing: CAMediaTimingFunctionName) {
        if animations.contains(where: { ($0 as? CAPropertyAnimation)?.keyPath == "opacity" }) { moving.opacity = 0 }
        CATransaction.begin()
        CATransaction.setCompletionBlock { moving.removeFromSuperlayer() }
        layer.addSublayer(moving)
        for (index, animation) in animations.enumerated() {
            animation.duration = duration
            // Half the frames are plenty for something gone in a second.
            animation.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
            animation.timingFunction = CAMediaTimingFunction(name: timing)
            moving.add(animation, forKey: "moment\(index)")
        }
        CATransaction.commit()
    }
}

/// A shooting star every so often: under a second of one layer moving, then nothing for half a minute.
private struct SkyShootingStars: UIViewRepresentable {
    let active: Bool

    func makeUIView(context: Context) -> SkyShootingStarsView { SkyShootingStarsView() }
    func updateUIView(_ view: SkyShootingStarsView, context: Context) { view.active = active }
    static func dismantleUIView(_ view: SkyShootingStarsView, coordinator: ()) { view.active = false }
}

private final class SkyShootingStarsView: SkyNowAndThenView {
    override func play() {
        let leftward = Bool.random()
        let slope = Double.random(in: 0.26...0.52)
        let angle = leftward ? .pi - slope : slope
        let travel = bounds.width * .random(in: 0.34...0.50)
        let start = CGPoint(x: bounds.width * (leftward ? .random(in: 0.50...0.92) : .random(in: 0.08...0.50)),
                            y: min(bounds.height * 0.16, 150) * .random(in: 0.2...1))
        let end = CGPoint(x: start.x + cos(angle) * travel, y: start.y + sin(angle) * travel)

        let tail = CAGradientLayer()
        tail.bounds = CGRect(x: 0, y: 0, width: travel * 0.46, height: 2)
        tail.cornerRadius = 1
        tail.startPoint = CGPoint(x: 0, y: 0.5)
        tail.endPoint = CGPoint(x: 1, y: 0.5)
        tail.colors = [UIColor(white: 1, alpha: 0).cgColor, UIColor(red: 0.82, green: 0.90, blue: 1, alpha: 0.70).cgColor, UIColor.white.cgColor]
        tail.locations = [0, 0.7, 1]
        // Its head is the layer's right-hand end, so that is the point that travels.
        tail.anchorPoint = CGPoint(x: 1, y: 0.5)
        tail.position = end
        tail.transform = CATransform3DMakeRotation(angle, 0, 0, 1)
        let head = CALayer()
        head.frame = CGRect(x: tail.bounds.width - 7, y: tail.bounds.midY - 7, width: 14, height: 14)
        head.contents = SkySprite.star(.white)
        tail.addSublayer(head)

        let move = CABasicAnimation(keyPath: "position")
        move.fromValue = start
        move.toValue = end
        let grow = CABasicAnimation(keyPath: "transform.scale.x")
        grow.fromValue = 0.15
        grow.toValue = 1
        let light = CAKeyframeAnimation(keyPath: "opacity")
        light.values = [0, 1, 0.95, 0]
        light.keyTimes = [0, 0.18, 0.62, 1]
        run([move, grow, light], on: tail, for: .random(in: 0.65...0.95), timing: .easeOut)
    }
}

// MARK: - The adhan

/// Rings of sound leaving a minaret while the adhan plays in the app, and only then. Three still rings
/// with Reduce Motion.
struct SkyAdhanRings: UIViewRepresentable {
    let center: CGPoint
    let moves: Bool

    func makeUIView(context: Context) -> SkyAdhanRingsView { SkyAdhanRingsView() }
    func updateUIView(_ view: SkyAdhanRingsView, context: Context) { view.show(at: center, moves: moves) }
}

final class SkyAdhanRingsView: UIView {
    private static let reach: CGFloat = 46
    private static let period = 3.3
    private var rings: [CAShapeLayer] = []
    private var shown: (center: CGPoint, moves: Bool)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        let box = CGRect(x: 0, y: 0, width: Self.reach * 2, height: Self.reach * 2)
        for _ in 0..<3 {
            let ring = CAShapeLayer()
            ring.bounds = box
            ring.path = UIBezierPath(ovalIn: box.insetBy(dx: 1, dy: 1)).cgPath
            ring.fillColor = nil
            ring.strokeColor = UIColor(red: 1, green: 0.90, blue: 0.70, alpha: 1).cgColor
            ring.lineWidth = 1.5
            layer.addSublayer(ring)
            rings.append(ring)
        }
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a nib") }

    func show(at center: CGPoint, moves: Bool) {
        if let shown, shown.center == center, shown.moves == moves { return }
        shown = (center, moves)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (index, ring) in rings.enumerated() {
            let share = Double(index + 1) / Double(rings.count)
            ring.removeAnimation(forKey: "ring")
            ring.position = center
            ring.opacity = moves ? 0 : Float(0.62 * (1 - share) + 0.10)
            ring.transform = moves ? CATransform3DIdentity : CATransform3DMakeScale(share * 0.8, share * 0.8, 1)
            guard moves else { continue }
            let grow = CABasicAnimation(keyPath: "transform.scale")
            grow.fromValue = 0.06
            grow.toValue = 1
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0, 0.75, 0.30, 0]
            fade.keyTimes = [0, 0.12, 0.6, 1]
            let wave = CAAnimationGroup()
            wave.animations = [grow, fade]
            wave.duration = Self.period
            wave.timeOffset = Self.period * share
            wave.repeatCount = .infinity
            wave.isRemovedOnCompletion = false
            // Slow and faint, and it goes on for as long as the adhan does.
            wave.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 20)
            ring.add(wave, forKey: "ring")
        }
        CATransaction.commit()
    }
}
#endif
