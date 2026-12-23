#if os(iOS)
import SwiftUI

/// A badge struck as a medal (Abu, 2026-12-22): each family has a shape and an enamel of its own, inside a
/// gold rim, so a row of them reads as a collection and not as one circle over and over. Prayer is a mihrab's
/// arch, the Quran the eight-pointed star of its margins, listening a rounded rosette, the library a hexagon,
/// hadith an octagon and dhikr a ring of beads. One still to be earned is the same medal in plain grey.
struct BadgeMedal: View, Equatable {
    let family: AlIslamBadge.Family
    let symbol: String
    let earned: Bool
    var size: CGFloat = 46

    init(_ badge: AlIslamBadge, earned: Bool, size: CGFloat = 46) {
        family = badge.family
        symbol = badge.systemImage
        self.earned = earned
        self.size = size
    }

    var body: some View {
        Canvas { context, canvas in
            let box = CGRect(origin: .zero, size: canvas).insetBy(dx: canvas.width * 0.04, dy: canvas.width * 0.04)
            let outer = Self.shape(family, in: box), inner = Self.shape(family, in: box.insetBy(dx: box.width * 0.075, dy: box.width * 0.075))
            let center = CGPoint(x: box.midX, y: box.midY)
            if earned {
                let enamel = Self.enamel(family)
                var lifted = context
                lifted.addFilter(.shadow(color: enamel.dark.opacity(0.45), radius: canvas.width * 0.05, y: canvas.width * 0.03))
                lifted.fill(outer, with: .linearGradient(Gradient(colors: Self.gold), startPoint: CGPoint(x: box.minX, y: box.minY), endPoint: CGPoint(x: box.maxX, y: box.maxY)))
                context.fill(inner, with: .linearGradient(Gradient(colors: [enamel.light, enamel.dark]), startPoint: CGPoint(x: box.midX, y: box.minY), endPoint: CGPoint(x: box.midX, y: box.maxY)))
                // Rays cut into the enamel, and light along its top.
                var cut = context
                cut.clip(to: inner)
                var rays = Path()
                for ray in 0..<24 {
                    let angle = Double(ray) / 24 * 2 * .pi
                    rays.move(to: center)
                    rays.addLine(to: CGPoint(x: center.x + cos(angle) * box.width, y: center.y + sin(angle) * box.width))
                }
                cut.stroke(rays, with: .color(.white.opacity(0.1)), lineWidth: max(0.5, canvas.width * 0.012))
                cut.fill(Path(ellipseIn: CGRect(x: box.minX - box.width * 0.2, y: box.minY - box.height * 0.62, width: box.width * 1.4, height: box.height)), with: .color(.white.opacity(0.16)))
                context.stroke(inner, with: .color(enamel.dark.opacity(0.7)), lineWidth: max(0.5, canvas.width * 0.012))
            } else {
                context.fill(outer, with: .color(.secondary.opacity(0.12)))
                context.stroke(outer, with: .color(.secondary.opacity(0.35)), lineWidth: max(1, canvas.width * 0.02))
                context.stroke(inner, with: .color(.secondary.opacity(0.18)), lineWidth: max(0.5, canvas.width * 0.012))
            }
            var mark = context.resolve(Text(Image(systemName: symbol)).font(.system(size: canvas.width * 0.36, weight: .semibold)))
            mark.shading = .color(earned ? .white : .secondary)
            // The arch is wider low down, where its symbol sits.
            let drop = box.height * Self.sink(family), whole = mark.measure(in: canvas), most = box.width * 0.5
            let scale = min(1, most / max(whole.width, whole.height, 1))
            var top = context
            if earned { top.addFilter(.shadow(color: Self.enamel(family).dark.opacity(0.6), radius: canvas.width * 0.015, y: canvas.width * 0.012)) }
            top.draw(mark, in: CGRect(x: center.x - whole.width * scale / 2, y: center.y + drop - whole.height * scale / 2, width: whole.width * scale, height: whole.height * scale))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private static let gold = [Color(red: 0.99, green: 0.89, blue: 0.62), Color(red: 0.80, green: 0.59, blue: 0.24), Color(red: 0.97, green: 0.85, blue: 0.55), Color(red: 0.70, green: 0.48, blue: 0.16)]

    /// Each dark enough for a white symbol.
    private static func enamel(_ family: AlIslamBadge.Family) -> (light: Color, dark: Color) {
        switch family {
        #if HAS_ADHAN
        case .prayer: return (Color(red: 0.77, green: 0.46, blue: 0.10), Color(red: 0.50, green: 0.26, blue: 0.05))
        #endif
        #if HAS_QURAN
        case .quran: return (Color(red: 0.09, green: 0.53, blue: 0.35), Color(red: 0.03, green: 0.32, blue: 0.23))
        case .listening: return (Color(red: 0.48, green: 0.36, blue: 0.84), Color(red: 0.27, green: 0.18, blue: 0.57))
        case .library: return (Color(red: 0.06, green: 0.50, blue: 0.57), Color(red: 0.02, green: 0.30, blue: 0.39))
        #endif
        #if HAS_HADITH
        case .hadith: return (Color(red: 0.17, green: 0.42, blue: 0.84), Color(red: 0.07, green: 0.22, blue: 0.55))
        #endif
        case .dhikr: return (Color(red: 0.79, green: 0.27, blue: 0.43), Color(red: 0.52, green: 0.12, blue: 0.27))
        }
    }

    private static func sink(_ family: AlIslamBadge.Family) -> CGFloat {
        #if HAS_ADHAN
        if family == .prayer { return 0.07 }
        #endif
        return 0
    }

    static func shape(_ family: AlIslamBadge.Family, in box: CGRect) -> Path {
        switch family {
        #if HAS_ADHAN
        case .prayer:
            // A pointed arch on straight sides, its feet rounded.
            let left = box.minX + box.width * 0.08, right = box.maxX - box.width * 0.08, spring = box.minY + box.height * 0.42
            let foot = box.width * 0.1
            var path = Path()
            path.move(to: CGPoint(x: box.midX, y: box.minY))
            path.addCurve(to: CGPoint(x: right, y: spring), control1: CGPoint(x: box.midX + box.width * 0.16, y: box.minY + box.height * 0.13), control2: CGPoint(x: right, y: box.minY + box.height * 0.2))
            path.addLine(to: CGPoint(x: right, y: box.maxY - foot))
            path.addQuadCurve(to: CGPoint(x: right - foot, y: box.maxY), control: CGPoint(x: right, y: box.maxY))
            path.addLine(to: CGPoint(x: left + foot, y: box.maxY))
            path.addQuadCurve(to: CGPoint(x: left, y: box.maxY - foot), control: CGPoint(x: left, y: box.maxY))
            path.addLine(to: CGPoint(x: left, y: spring))
            path.addCurve(to: CGPoint(x: box.midX, y: box.minY), control1: CGPoint(x: left, y: box.minY + box.height * 0.2), control2: CGPoint(x: box.midX - box.width * 0.16, y: box.minY + box.height * 0.13))
            path.closeSubpath()
            return path
        #endif
        #if HAS_QURAN
        case .quran: return PointedStar(points: 8, inner: 0.8).path(in: box)
        case .listening: return rosette(lobes: 8, depth: 0.09, in: box)
        case .library: return polygon(6, turn: 0, in: box)
        #endif
        #if HAS_HADITH
        case .hadith: return polygon(8, turn: 1.0 / 16, in: box)
        #endif
        case .dhikr: return rosette(lobes: 18, depth: 0.045, in: box)
        }
    }

    /// A circle whose edge runs in and out `lobes` times.
    private static func rosette(lobes: Int, depth: CGFloat, in box: CGRect) -> Path {
        let radius = box.width / 2, steps = lobes * 14
        var path = Path()
        for step in 0...steps {
            let turn = Double(step) / Double(steps) * 2 * .pi
            // Its waves are rounder outward than inward, as petals and beads are.
            let wave = abs(cos(turn * Double(lobes) / 2))
            let reach = radius * (1 - depth * 2 + depth * 2 * CGFloat(wave))
            let point = CGPoint(x: box.midX + CGFloat(cos(turn - .pi / 2)) * reach, y: box.midY + CGFloat(sin(turn - .pi / 2)) * reach)
            step == 0 ? path.move(to: point) : path.addLine(to: point)
        }
        path.closeSubpath()
        return path
    }

    /// An even-sided figure with softened corners.
    private static func polygon(_ sides: Int, turn: Double, in box: CGRect) -> Path {
        let radius = box.width / 2
        let corners = (0..<sides).map { side -> CGPoint in
            let angle = (Double(side) / Double(sides) + turn - 0.25) * 2 * .pi
            return CGPoint(x: box.midX + CGFloat(cos(angle)) * radius, y: box.midY + CGFloat(sin(angle)) * radius)
        }
        var path = Path()
        let first = corners[0], last = corners[sides - 1]
        path.move(to: CGPoint(x: (first.x + last.x) / 2, y: (first.y + last.y) / 2))
        for side in 0..<sides { path.addArc(tangent1End: corners[side], tangent2End: corners[(side + 1) % sides], radius: radius * 0.16) }
        path.closeSubpath()
        return path
    }
}
#endif
