// The daytime sky's moments (Abu, 2026-12-15: "add cool stuff for day time too"): fair-weather clouds
// that drift, and race when the sun is dragged; the shadows the skyline casts, long in the morning,
// short at Dhuhr and long again by Asr; a faint ring round a high sun; a glint off the crescent and the
// great pyramid's tip; and a plane with its trail now and then.
//
// They keep the rule at the top of SkyMoments.swift: nothing here runs a clock in the app. The shadows
// are part of the skyline's own drawing (`SkyScene`), the ring is drawn once, the clouds are pictures
// Core Animation carries along a step at a time, and the glint and the plane are single short
// animations on a loose timer.
#if os(iOS)
import SwiftUI
import UIKit

// MARK: - The ring

/// The pale ring that stands round a high sun in thin cloud, red on its inside and blue on its outside.
/// Drawn once; `SkyAtmosphere` moves it with the sun and fades it as the sun comes down.
struct SkySunRing: View {
    var body: some View {
        Circle()
            .strokeBorder(
                RadialGradient(
                    stops: [
                        .init(color: Color(red: 1, green: 0.74, blue: 0.58).opacity(0), location: 0.76),
                        .init(color: Color(red: 1, green: 0.78, blue: 0.62).opacity(0.20), location: 0.83),
                        .init(color: Color(red: 1, green: 0.97, blue: 0.86).opacity(0.20), location: 0.87),
                        .init(color: Color(red: 0.74, green: 0.90, blue: 1).opacity(0.13), location: 0.92),
                        .init(color: Color(red: 0.74, green: 0.86, blue: 1).opacity(0), location: 1),
                    ],
                    center: .center, startRadius: 0, endRadius: Self.diameter / 2),
                lineWidth: Self.diameter * 0.14)
            .frame(width: Self.diameter, height: Self.diameter)
            .allowsHitTesting(false)
    }

    static let diameter: CGFloat = 92
}

// MARK: - The clouds

/// The fair-weather clouds: where each one sits. Two depths, so the near ones pass the far ones.
enum SkyClouds {
    struct Cloud {
        /// Where it starts, as a share of the lap; how low it rides, as a share of the band.
        let x, y: Double
        /// In points, on the card.
        let width: Double
        /// Which of the drawings it wears.
        let shape: Int
        let near: Bool
    }

    static let shapes = 4

    /// How much of them shows at a height of the sun (`SkyLight.elevation`). A low sun has clouds of its
    /// own, lit from under (`SkyLitClouds`), so these arrive as those leave.
    static func opacity(elevation: Double) -> Double {
        let t = min(max(elevation / 0.45, 0), 1)
        return t * t * (3 - 2 * t)
    }

    static let all: [Cloud] = {
        var seed = SkySeed(state: 0xFA1_C10D)
        // Spaced evenly and then nudged: thrown at random they pile up and leave a bare half.
        func row(_ count: Int, near: Bool, width: ClosedRange<Double>, y: ClosedRange<Double>) -> [Cloud] {
            (0..<count).map { index in
                Cloud(x: (Double(index) + seed.next(0.1...0.9)) / Double(count), y: seed.next(y),
                      width: seed.next(width), shape: index % shapes, near: near)
            }
        }
        // Low and small far off, higher and larger near by, as clouds over a plain are.
        return row(8, near: false, width: 26...46, y: 0.55...1) + row(6, near: true, width: 52...82, y: 0...0.5)
    }()

    /// The clouds go round a lap this many times the sky's width, so they do not all show at once.
    static let lap = 1.7

    /// How far the clouds have gone by a time of day, in points: what a drag of the sun runs through.
    static func travelled(at moment: Date, near: Bool, calendar: Calendar = .current) -> Double {
        moment.timeIntervalSince(calendar.startOfDay(for: moment)) / 3600 * (near ? 92 : 38)
    }

    /// How fast they drift by themselves: the near ones a screen pixel a step, the far ones every other.
    /// Slow on purpose: each step has the screen drawn again, and a cloud has nowhere to be. At one a
    /// second it is drawn with the countdown's own tick, for nothing.
    static let stepsPerSecond = 1.0
}

/// The clouds over the sky by day, as two pictures: the near row and the far one. They drift by themselves
/// a pixel at a time, with the app asleep, and a drag of the sun carries them along with the hours it passes.
struct SkyDayClouds: UIViewRepresentable {
    let moment: Date
    /// 0...1, see `SkyClouds.opacity`.
    let opacity: Double
    /// Where their undersides ride, in points from the top.
    let band: ClosedRange<CGFloat>
    /// How many times the card's size they are drawn at.
    var enlargement: CGFloat = 1
    /// On the whole-tab sky the card has no edge to go behind, so they thin out before it.
    let fadesAtSides: Bool
    let moves: Bool

    func makeUIView(context: Context) -> SkyDayCloudsView { SkyDayCloudsView() }

    func updateUIView(_ view: SkyDayCloudsView, context: Context) {
        view.show(.init(moment: moment, opacity: opacity, band: band, enlargement: enlargement, fadesAtSides: fadesAtSides,
                        moves: moves && opacity > 0.01),
                  eased: context.transaction.animation != nil)
    }
}

final class SkyDayCloudsView: UIView {
    struct Scene: Equatable {
        var moment: Date
        var opacity: Double
        var band: ClosedRange<CGFloat>
        var enlargement: CGFloat
        var fadesAtSides: Bool
        var moves: Bool
    }

    private var scene: Scene?
    private var drawnSize: CGSize = .zero
    /// A row is one lap of clouds in one picture, shown three times end to end: however far it has been
    /// carried and however far it has drifted since, there is a copy over every part of the sky.
    private let far = CALayer(), near = CALayer()
    private var drawn: SkyCloudRow.Plan?
    private var lap: CGFloat { bounds.width * SkyClouds.lap }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        clipsToBounds = true
        for row in [far, near] {
            for _ in 0..<3 { row.addSublayer(CALayer()) }
            layer.addSublayer(row)
        }
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError("not from a nib") }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.size != drawnSize, bounds.width > 1 else { return }
        drawnSize = bounds.size
        place()
        drift()
    }

    /// `eased`: the sun was let go and the sky is gliding back to now, so the clouds glide with it.
    func show(_ new: Scene, eased: Bool) {
        guard new != scene else { return }
        let old = scene
        scene = new
        guard drawnSize.width > 1 else { return }
        place()
        if old?.moves != new.moves { drift() }
        if eased, let old, old.moment != new.moment { glide(from: old.moment, to: new.moment) }
    }

    private func place() {
        guard let scene, lap > 1 else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let room = scene.band.upperBound - scene.band.lowerBound
        let plan = SkyCloudRow.Plan(lap: lap, room: room, enlargement: scene.enlargement)
        for (row, isNear) in [(far, false), (near, true)] {
            if plan != drawn {
                let picture = SkyCloudRow.picture(plan, near: isNear)
                for (index, copy) in (row.sublayers ?? []).enumerated() {
                    copy.contents = picture.image
                    copy.frame = CGRect(x: CGFloat(index - 2) * lap, y: picture.top, width: lap, height: picture.height)
                }
            }
            // The whole-tab sky is a shade deeper than the card's, so the same cloud on it is too bright.
            row.opacity = Float(scene.opacity * (scene.fadesAtSides ? 0.72 : 1) * (isNear ? 0.78 : 0.58))
            let travelled = SkyClouds.travelled(at: scene.moment, near: isNear) * scene.enlargement
            row.position = CGPoint(x: travelled.truncatingRemainder(dividingBy: lap), y: scene.band.lowerBound)
        }
        drawn = plan
        if scene.fadesAtSides {
            let sides = (layer.mask as? CAGradientLayer) ?? CAGradientLayer()
            sides.frame = bounds
            sides.startPoint = CGPoint(x: 0, y: 0.5)
            sides.endPoint = CGPoint(x: 1, y: 0.5)
            sides.colors = [0, 1, 1, 0].map { UIColor(white: 0, alpha: $0).cgColor }
            sides.locations = [0, 0.14, 0.86, 1]
            layer.mask = sides
        } else {
            layer.mask = nil
        }
        CATransaction.commit()
    }

    private func drift() {
        for (row, stride) in [(far, 2), (near, 1)] {
            row.removeAnimation(forKey: "drift")
            guard let scene, scene.moves, lap > 1 else { continue }
            let pixel = 1 / max(traitCollection.displayScale, 1)
            let steps = Int(lap / pixel)
            let drift = CAKeyframeAnimation(keyPath: "transform.translation.x")
            drift.calculationMode = .discrete
            drift.values = (0..<steps).map { CGFloat($0) * pixel }
            drift.duration = Double(steps * stride) / SkyClouds.stepsPerSecond
            // Both rows on the sky's beat, and counted from the device's own clock, so a tab that comes back
            // finds them further on.
            drift.beginTime = SkyBeat.start(on: layer) - CACurrentMediaTime().rounded(.down)
            drift.repeatCount = .infinity
            drift.isRemovedOnCompletion = false
            row.add(drift, forKey: "drift")
        }
    }

    private func glide(from old: Date, to new: Date) {
        guard lap > 1, let scene else { return }
        for (row, isNear) in [(far, false), (near, true)] {
            let distance = (SkyClouds.travelled(at: old, near: isNear) - SkyClouds.travelled(at: new, near: isNear)) * scene.enlargement
            let glide = CABasicAnimation(keyPath: "position.x")
            glide.isAdditive = true
            glide.fromValue = distance.remainder(dividingBy: lap)
            glide.toValue = 0
            glide.duration = 0.45
            glide.timingFunction = CAMediaTimingFunction(name: .easeOut)
            row.add(glide, forKey: "glide")
        }
    }
}

/// One lap of one row of clouds in one picture.
@MainActor
private enum SkyCloudRow {
    struct Plan: Hashable {
        /// How long the lap is, and how far apart the highest and lowest undersides are, in points.
        let lap, room, enlargement: CGFloat
    }

    struct Picture {
        let image: CGImage?
        /// Where its top edge goes, from the band's.
        let top, height: CGFloat
    }

    /// The card's and the full screen's, so opening one does not draw the other again.
    private static var kept: [(plan: Plan, near: Bool, picture: Picture)] = []

    static func picture(_ plan: Plan, near: Bool) -> Picture {
        if let known = kept.first(where: { $0.plan == plan && $0.near == near }) { return known.picture }
        let made = draw(plan, near: near)
        kept.append((plan, near, made))
        if kept.count > 4 { kept.removeFirst() }
        return made
    }

    private static func draw(_ plan: Plan, near: Bool) -> Picture {
        let clouds = SkyClouds.all.filter { $0.near == near }.map { cloud -> (frame: CGRect, shape: Int) in
            let width = cloud.width * plan.enlargement, height = width / SkyCloudPicture.aspect
            return (CGRect(x: cloud.x * plan.lap, y: cloud.y * plan.room - height * SkyCloudPicture.underside, width: width, height: height), cloud.shape)
        }
        let top = clouds.map(\.frame.minY).min() ?? 0, bottom = clouds.map(\.frame.maxY).max() ?? 1
        let format = UIGraphicsImageRendererFormat()
        // A cloud has no edge that a third pixel would sharpen, and a larger one needs fewer still.
        format.scale = plan.enlargement > 1.2 ? 1.5 : 2
        format.opaque = false
        format.preferredRange = .standard
        let size = CGSize(width: plan.lap, height: max(bottom - top, 1))
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            for (frame, shape) in clouds {
                guard let drawing = SkyCloudPicture.images[shape] else { continue }
                // One that runs past the end of the lap comes in again at its start.
                for shift in [0, -plan.lap] where frame.maxX + shift > 0 {
                    drawing.draw(in: frame.offsetBy(dx: shift, dy: -top))
                }
            }
        }
        return Picture(image: image.cgImage, top: top, height: size.height)
    }
}

/// The clouds' drawings: round tops, flat undersides in shade.
private enum SkyCloudPicture {
    static let size = CGSize(width: 112, height: 42)
    static var aspect: CGFloat { size.width / size.height }
    /// How far down the picture the cloud's flat underside is.
    static let underside: CGFloat = 0.80
    static let images: [UIImage?] = (0..<SkyClouds.shapes).map(draw)

    private static func draw(_ index: Int) -> UIImage? {
        var seed = SkySeed(state: 0xC1_0D00 &+ UInt64(index) &* 7919)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        format.opaque = false
        let space = CGColorSpaceCreateDeviceRGB()
        func gradient(_ colors: [UIColor], _ stops: [CGFloat]) -> CGGradient? {
            CGGradient(colorsSpace: space, colors: colors.map(\.cgColor) as CFArray, locations: stops)
        }
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            let context = renderer.cgContext
            let base = size.height * underside
            guard let puff = gradient([UIColor(white: 1, alpha: 0.96), UIColor(white: 1, alpha: 0.80), UIColor(white: 1, alpha: 0)],
                                      [0, 0.58, 1]),
                  let shade = gradient([UIColor(red: 0.60, green: 0.70, blue: 0.84, alpha: 0), UIColor(red: 0.56, green: 0.66, blue: 0.82, alpha: 0.72)],
                                       [0, 1]),
                  let floor = gradient([.white, UIColor(white: 1, alpha: 0)], [0, 1]) else { return }
            // The highest part stands off centre, a different way in each drawing.
            let crown = seed.next(0.34...0.66)
            let count = 11
            for step in 0..<count {
                let t = (Double(step) + 0.5) / Double(count)
                let tall = max(0, 1 - pow(abs(t - crown) / (t < crown ? crown : 1 - crown), 1.7))
                let radius = size.height * (0.15 + 0.24 * tall) * seed.next(0.82...1.18)
                let center = CGPoint(x: size.width * (0.11 + 0.78 * t), y: base - radius * 0.42 - size.height * 0.16 * tall * seed.next(0.5...1))
                context.drawRadialGradient(puff, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
            }
            context.setBlendMode(.sourceAtop)
            context.drawLinearGradient(shade, start: CGPoint(x: 0, y: size.height * 0.34), end: CGPoint(x: 0, y: base), options: [.drawsAfterEndLocation])
            context.setBlendMode(.destinationIn)
            context.drawLinearGradient(floor, start: CGPoint(x: 0, y: base - size.height * 0.10), end: CGPoint(x: 0, y: base + size.height * 0.06),
                                       options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
    }
}

// MARK: - Now and then

/// The sun caught for a second by the mosque's crescent or the great pyramid's tip.
struct SkyGlints: UIViewRepresentable {
    let points: [CGPoint]
    let active: Bool

    func makeUIView(context: Context) -> SkyGlintsView { SkyGlintsView() }
    func updateUIView(_ view: SkyGlintsView, context: Context) {
        view.points = points
        view.active = active && !points.isEmpty
    }
    static func dismantleUIView(_ view: SkyGlintsView, coordinator: ()) { view.active = false }
}

final class SkyGlintsView: SkyNowAndThenView {
    var points: [CGPoint] = []
    private var turn = 0

    override var first: ClosedRange<TimeInterval> { 2...4 }
    override var gap: ClosedRange<TimeInterval> { 9...20 }

    override func play() {
        guard !points.isEmpty else { return }
        turn += 1
        let glint = CALayer()
        glint.bounds = CGRect(x: 0, y: 0, width: 18, height: 18)
        glint.contents = Self.picture
        glint.position = points[turn % points.count]
        let grow = CAKeyframeAnimation(keyPath: "transform.scale")
        grow.values = [0.1, 1, 0.1]
        let turnRound = CABasicAnimation(keyPath: "transform.rotation.z")
        turnRound.fromValue = -0.35
        turnRound.toValue = 0.35
        let light = CAKeyframeAnimation(keyPath: "opacity")
        light.values = [0, 1, 0]
        run([grow, turnRound, light], on: glint, for: 1.1, timing: .easeInEaseOut)
    }

    /// A four-pointed spark.
    private static let picture: CGImage? = {
        let side: CGFloat = 22
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        format.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { renderer in
            let context = renderer.cgContext, middle = CGPoint(x: side / 2, y: side / 2)
            let warm = UIColor(red: 1, green: 0.95, blue: 0.80, alpha: 1)
            let colors = [warm.withAlphaComponent(0.75).cgColor, warm.withAlphaComponent(0).cgColor] as CFArray
            if let bloom = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                context.drawRadialGradient(bloom, startCenter: middle, startRadius: 0, endCenter: middle, endRadius: side * 0.30, options: [])
            }
            let spark = UIBezierPath()
            for point in 0..<8 {
                let angle = Double(point) * .pi / 4, reach = point.isMultiple(of: 2) ? side / 2 : side * 0.055
                let corner = CGPoint(x: middle.x + cos(angle) * reach, y: middle.y + sin(angle) * reach)
                point == 0 ? spark.move(to: corner) : spark.addLine(to: corner)
            }
            spark.close()
            UIColor.white.setFill()
            spark.fill()
        }.cgImage
    }()
}

/// A plane crossing high over the skyline with its trail behind it: the day's shooting star.
struct SkyPlane: UIViewRepresentable {
    /// Where it may fly, in points from the top: clear of the words above it and the skyline below.
    let band: ClosedRange<CGFloat>
    var enlargement: CGFloat = 1
    let active: Bool

    func makeUIView(context: Context) -> SkyPlaneView { SkyPlaneView() }
    func updateUIView(_ view: SkyPlaneView, context: Context) {
        view.band = band
        view.enlargement = enlargement
        view.active = active
    }
    static func dismantleUIView(_ view: SkyPlaneView, coordinator: ()) { view.active = false }
}

final class SkyPlaneView: SkyNowAndThenView {
    var band: ClosedRange<CGFloat> = 0...0
    var enlargement: CGFloat = 1

    override var first: ClosedRange<TimeInterval> { 6...12 }
    /// Not often: for the twenty seconds it takes to cross it costs more than everything else in the sky.
    override var gap: ClosedRange<TimeInterval> { 150...300 }

    override func play() {
        let leftward = Bool.random()
        let trail = 96 * enlargement, nose = 8 * enlargement
        let low = band.upperBound, high = CGFloat.random(in: band.lowerBound...(band.lowerBound + band.upperBound) / 2)
        let start = CGPoint(x: leftward ? bounds.width + nose : -nose, y: low)
        // Far enough past the edge to take its whole trail with it.
        let end = CGPoint(x: leftward ? -trail - nose : bounds.width + trail + nose, y: high)
        let angle = atan2(end.y - start.y, end.x - start.x)

        let flight = CALayer()
        flight.bounds = CGRect(x: 0, y: 0, width: trail, height: nose)
        // The nose is the layer's right-hand end, so that is the point that travels.
        flight.anchorPoint = CGPoint(x: 1, y: 0.5)
        flight.position = end
        flight.transform = CATransform3DMakeRotation(angle, 0, 0, 1)
        let line = CAGradientLayer()
        line.frame = CGRect(x: 0, y: nose / 2 - 0.6, width: trail - nose * 0.7, height: 1.2)
        line.startPoint = CGPoint(x: 0, y: 0.5)
        line.endPoint = CGPoint(x: 1, y: 0.5)
        line.colors = [UIColor(white: 1, alpha: 0).cgColor, UIColor(white: 1, alpha: 0.70).cgColor]
        flight.addSublayer(line)
        let plane = CALayer()
        plane.frame = CGRect(x: trail - nose, y: 0, width: nose, height: nose)
        plane.contentsGravity = .resizeAspect
        plane.contents = Self.picture
        flight.addSublayer(plane)

        // In steps of a point, as the clouds go, and not on every frame: left to itself this one small
        // layer had the whole card drawn sixty times a second for as long as it was up, which cost more
        // than the rest of the day's sky put together.
        let duration = Double(abs(end.x - start.x)) / Self.pointsPerSecond
        let steps = max(Int(duration * Self.stepsPerSecond), 2)
        let move = CAKeyframeAnimation(keyPath: "position")
        move.calculationMode = .discrete
        move.values = (0..<steps).map { step in
            let t = Double(step) / Double(steps)
            return CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t)
        }
        run([move], on: flight, for: duration, timing: .linear)
    }

    /// Slow, as a plane that high looks from the ground.
    private static let pointsPerSecond = 18.0
    private static let stepsPerSecond = 15.0

    private static let picture: CGImage? = UIImage(systemName: "airplane", withConfiguration: UIImage.SymbolConfiguration(pointSize: 24))?
        .withTintColor(.white, renderingMode: .alwaysOriginal).rasterized()
}

private extension UIImage {
    /// A symbol's image has no `cgImage` in its own colour until it is drawn.
    func rasterized() -> CGImage? {
        UIGraphicsImageRenderer(size: size).image { _ in draw(at: .zero) }.cgImage
    }
}
#endif
