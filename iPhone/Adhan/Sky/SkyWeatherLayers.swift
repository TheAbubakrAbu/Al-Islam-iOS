// The real weather, moving: rain, snow, drifting clouds, fog banks and a storm's lightning over the sky.
//
// Each is a small picture made once and slid along by Core Animation, a step at a time, with the app
// asleep. Until 2026-12-15 the app drew every raindrop itself thirty times a second and blurred every
// cloud eight times a second, which made a rainy sky by far the dearest one (Abu: "can we make it pre
// processed and easy and not hard on cpu or memory"). What falls is a tile of drops that repeats across
// the sky, three or five of them at different speeds so that the sheet never moves as one; a cloud is one
// blurred picture on its own lane (`SkyWeatherField.Lane`). How it all looks is unchanged, and the widgets
// and the settings' pictures still draw a single frame with `SkyWeatherOverlay`.
#if os(iOS)
import SwiftUI
import UIKit

struct SkyWeatherLayers: UIViewRepresentable {
    let look: SkyWeatherLook
    /// True over a night gradient: the clouds go grey instead of white.
    let night: Bool
    /// False off screen, in Low Power Mode and with Reduce Motion: everything stays where it is.
    let moves: Bool

    func makeUIView(context: Context) -> SkyWeatherView { SkyWeatherView() }
    func updateUIView(_ view: SkyWeatherView, context: Context) {
        view.show(.init(look: look, night: night, moves: moves))
    }
    static func dismantleUIView(_ view: SkyWeatherView, coordinator: ()) { view.stop() }
}

final class SkyWeatherView: UIView {
    struct Scene: Equatable {
        var look: SkyWeatherLook
        var night: Bool
        var moves: Bool
    }

    private var scene: Scene?
    private var drawnSize: CGSize = .zero
    private let lightning = SkyLightningView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        clipsToBounds = true
        isAccessibilityElement = false
        accessibilityElementsHidden = true
        addSubview(lightning)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a nib") }

    override func layoutSubviews() {
        super.layoutSubviews()
        lightning.frame = bounds
        guard bounds.size != drawnSize, bounds.width > 1, bounds.height > 1 else { return }
        drawnSize = bounds.size
        build()
    }

    func show(_ new: Scene) {
        guard new != scene else { return }
        scene = new
        if drawnSize.width > 1 { build() }
    }

    func stop() { lightning.active = false }

    private func build() {
        guard let scene else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.sublayers?.filter { $0 !== lightning.layer }.forEach { $0.removeFromSuperlayer() }
        if !scene.look.isClear {
            addClouds(scene)
            if scene.look.fog > 0 { addFog(scene) }
            switch scene.look.precipitation {
            case .none: break
            case .rain(let amount): addRain(scene, amount: amount)
            case .snow(let amount): addSnow(scene, amount: amount)
            }
        }
        CATransaction.commit()
        lightning.peak = scene.night ? 0.22 : 0.16
        lightning.active = scene.look.storm && scene.moves
    }

    // MARK: Clouds and fog

    /// A puff moves a few points a second, and steps this often.
    private static let cloudStepsPerSecond = 5.0

    private func addClouds(_ scene: Scene) {
        let opacity = SkyWeatherOverlay.cloudOpacity(scene.look, night: scene.night)
        let colour = scene.night ? UIColor(white: 0.78, alpha: 1) : .white
        let blur = SkyWeatherOverlay.cloudBlur(width: bounds.width)
        for lane in SkyWeatherField.cloudLanes(cover: scene.look.cloudCover, size: bounds.size) {
            let lobes = SkyWeatherOverlay.puffLobes.map { lobe in
                CGRect(x: lobe.dx * lane.width - lane.width * lobe.scale / 2, y: -lane.height * lobe.scale / 2,
                       width: lane.width * lobe.scale, height: lane.height * lobe.scale)
            }
            add(lane, lobes: lobes, blur: blur, colour: colour, opacity: opacity, moves: scene.moves)
        }
    }

    /// A veil that thickens toward the ground, where fog sits, with banks drifting through it, so fog is
    /// weather and not only a tint.
    private func addFog(_ scene: Scene) {
        let fog = scene.look.fog, colour = scene.night ? UIColor(white: 0.6, alpha: 1) : .white
        let veil = CAGradientLayer()
        veil.frame = bounds
        // The even veil and the one that thickens, in one: what is left of the sky under both.
        let even = 0.10 * fog, low = 1 - (1 - even) * (1 - 0.32 * fog)
        veil.colors = [even, even, low].map { colour.withAlphaComponent($0).cgColor }
        veil.locations = [0, 0.35, 1]
        layer.insertSublayer(veil, below: lightning.layer)
        for lane in SkyWeatherField.fogLanes(size: bounds.size) {
            let bank = CGRect(x: -lane.width / 2, y: -lane.height / 2, width: lane.width, height: lane.height)
            add(lane, lobes: [bank], blur: SkyWeatherOverlay.fogBlur(width: bounds.width), colour: colour,
                opacity: (scene.night ? 0.07 : 0.11) * fog, moves: scene.moves)
        }
    }

    private func add(_ lane: SkyWeatherField.Lane, lobes: [CGRect], blur: CGFloat, colour: UIColor, opacity: Double, moves: Bool) {
        let puff = CALayer()
        let reach = blur * 2.6
        let box = lobes.reduce(CGRect.null) { $0.union($1) }.insetBy(dx: -reach, dy: -reach)
        puff.bounds = CGRect(origin: .zero, size: box.size)
        puff.contents = Self.softened(lobes.map { $0.offsetBy(dx: -box.minX, dy: -box.minY) }, size: box.size, blur: blur, colour: colour)
        puff.opacity = Float(min(opacity / Self.softenedStrength, 1))
        let now = Date().timeIntervalSinceReferenceDate
        func x(_ seconds: Double) -> CGFloat { lane.puff(at: now + seconds, across: bounds.width).x + box.midX }
        puff.position = CGPoint(x: x(0), y: lane.y + box.midY)
        layer.insertSublayer(puff, below: lightning.layer)
        guard moves, lane.speed > 0 else { return }
        let seconds = lane.lap(across: bounds.width) / lane.speed
        let steps = max(Int(seconds * Self.cloudStepsPerSecond), 2)
        let drift = CAKeyframeAnimation(keyPath: "position.x")
        drift.calculationMode = .discrete
        drift.values = (0..<steps).map { x(Double($0) / Self.cloudStepsPerSecond) }
        drift.duration = Double(steps) / Self.cloudStepsPerSecond
        start(drift, on: puff)
    }

    /// Plays `animation` with its steps on the beat everything else keeps (every pace here divides a second).
    private func start(_ animation: CAKeyframeAnimation, on moving: CALayer) {
        animation.beginTime = SkyBeat.start(on: layer)
        animation.repeatCount = .infinity
        animation.isRemovedOnCompletion = false
        moving.add(animation, forKey: "weather")
    }

    /// How strong each ellipse is in its picture; the layer's opacity brings it down to what the sky wants.
    /// Drawn at the sky's own few hundredths, eight bits would show as rings.
    private static let softenedStrength = 0.20

    private static func softened(_ ellipses: [CGRect], size: CGSize, blur: CGFloat, colour: UIColor) -> CGImage? {
        let format = UIGraphicsImageRendererFormat()
        // It has no edge at all, so a quarter of the pixels says everything.
        format.scale = 1
        format.opaque = false
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            let context = renderer.cgContext
            for ellipse in ellipses {
                // Only its shadow falls inside the picture, which is the ellipse blurred.
                let away = size.width + ellipse.width
                context.setShadow(offset: CGSize(width: away, height: 0), blur: blur * 2,
                                  color: colour.withAlphaComponent(softenedStrength).cgColor)
                context.setFillColor(UIColor.black.cgColor)
                context.fillEllipse(in: ellipse.offsetBy(dx: -away, dy: 0))
            }
        }.cgImage
    }

    // MARK: Rain and snow

    /// The side of the square of sky that what falls repeats in.
    private var tileSide: CGFloat { min(max(max(bounds.width, bounds.height) * 0.5, 240), 420).rounded() }

    private func addRain(_ scene: Scene, amount: Double) {
        let side = tileSide, length = max(9, bounds.height * 0.06)
        let ink = UIColor(white: 1, alpha: scene.night ? 0.16 : 0.24)
        // As many drops for its size as the whole sky has for its own.
        let drops = (30 + 70 * amount) * (side * side) / (bounds.width * bounds.height)
        var seed = SkySeed(state: 0x51CE_C10D)
        let stepsPerSecond = 20.0
        for sheet in 0..<3 {
            let count = max(Int((drops / 3).rounded()), 2)
            let tile = Self.tile(side: side, scale: side > 300 ? 1.5 : 2) { context in
                context.setStrokeColor(ink.cgColor)
                context.setLineWidth(1)
                for _ in 0..<count {
                    let x = seed.next() * side, y = seed.next() * side
                    Self.repeated(side: side, reach: length) { dx, dy in
                        context.move(to: CGPoint(x: x + dx, y: y + dy))
                        context.addLine(to: CGPoint(x: x + dx - length * 0.25, y: y + dy + length))
                    }
                }
                context.strokePath()
            }
            // Each sheet at its own pace along the same lean: a quarter of a tile left for each one down.
            let speed = (1.0 + 0.5 * (Double(sheet) + 0.5) / 3) * bounds.height
            let steps = max(Int((4 * side / speed * stepsPerSecond).rounded()), 4)
            fall(tile, side: side, steps: steps, stepsPerSecond: stepsPerSecond, moves: scene.moves) { step in
                let down = 4 * side * Double(step) / Double(steps)
                return CGPoint(x: -0.25 * down, y: down)
            }
        }
    }

    private func addSnow(_ scene: Scene, amount: Double) {
        let side = tileSide
        let ink = UIColor(white: 1, alpha: scene.night ? 0.45 : 0.6)
        let flakes = (24 + 56 * amount) * (side * side) / (bounds.width * bounds.height)
        var seed = SkySeed(state: 0x5A0F_1A4E)
        let stepsPerSecond = 15.0, sheets = 5
        for sheet in 0..<sheets {
            // The big flakes are the near ones, falling faster and swinging wider.
            let near = Double(sheet) / Double(sheets - 1)
            let count = max(Int((flakes / Double(sheets)).rounded()), 2)
            let tile = Self.tile(side: side, scale: 2) { context in
                context.setFillColor(ink.cgColor)
                for _ in 0..<count {
                    let x = seed.next() * side, y = seed.next() * side
                    let radius = 0.9 + 1.4 * min(max(near + seed.next(-0.12...0.12), 0), 1)
                    Self.repeated(side: side, reach: radius * 2) { dx, dy in
                        context.fillEllipse(in: CGRect(x: x + dx - radius, y: y + dy - radius, width: radius * 2, height: radius * 2))
                    }
                }
            }
            let speed = (0.08 + 0.10 * near) * min(bounds.height, 420)
            let steps = max(Int((side / speed * stepsPerSecond).rounded()), 4)
            // Whole swings to a lap, so it comes round without a jump.
            let swings = max((Double(steps) / stepsPerSecond / seed.next(2.4...4)).rounded(), 1), phase = seed.next()
            fall(tile, side: side, steps: steps, stepsPerSecond: stepsPerSecond, moves: scene.moves) { step in
                let t = Double(step) / Double(steps)
                return CGPoint(x: (5 + 7 * near) * sin(2 * .pi * (swings * t + phase)), y: side * t)
            }
        }
    }

    /// A sky full of one tile, moved through `place` a step at a time. It covers the sky and one tile more
    /// on each side, and a place is only ever worth what is left of it after whole tiles.
    private func fall(_ tile: UIImage, side: CGFloat, steps: Int, stepsPerSecond: Double, moves: Bool, place: (Int) -> CGPoint) {
        let sheet = CALayer()
        sheet.anchorPoint = .zero
        sheet.bounds = CGRect(x: 0, y: 0, width: bounds.width + 2 * side, height: bounds.height + 2 * side)
        sheet.backgroundColor = UIColor(patternImage: tile).cgColor
        func corner(_ step: Int) -> CGPoint {
            let at = place(step)
            return CGPoint(x: SkyWeatherField.wrapped(at.x, span: side) - side, y: SkyWeatherField.wrapped(at.y, span: side) - side)
        }
        sheet.position = corner(0)
        layer.insertSublayer(sheet, below: lightning.layer)
        guard moves else { return }
        let move = CAKeyframeAnimation(keyPath: "position")
        move.calculationMode = .discrete
        move.values = (0..<steps).map { NSValue(cgPoint: corner($0)) }
        move.duration = Double(steps) / stepsPerSecond
        start(move, on: sheet)
    }

    private static func tile(side: CGFloat, scale: CGFloat, draw: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { draw($0.cgContext) }
    }

    /// Draws something in its place and again a tile away on every side, so that what crosses an edge of
    /// the tile comes in at the opposite one.
    private static func repeated(side: CGFloat, reach: CGFloat, draw: (CGFloat, CGFloat) -> Void) {
        for dx in [-side, 0, side] { for dy in [-side, 0, side] { draw(dx, dy) } }
    }
}

/// A storm's whole-sky flash every ten seconds or so: two flickers out of the clouds, brightest at the
/// top, faint enough to read as weather and never as a strobe.
private final class SkyLightningView: SkyNowAndThenView {
    var peak = 0.16

    override var first: ClosedRange<TimeInterval> { 3...7 }
    override var gap: ClosedRange<TimeInterval> { 7...16 }

    override func play() {
        let flash = CAGradientLayer()
        flash.frame = bounds
        flash.colors = [peak, peak * 0.35].map { UIColor(white: 1, alpha: $0).cgColor }
        let flicker = CAKeyframeAnimation(keyPath: "opacity")
        flicker.values = [1, 0.25, 0.7, 0]
        flicker.keyTimes = [0, 0.42, 0.43, 1]
        run([flicker], on: flash, for: 0.28, timing: .linear)
    }
}
#endif
