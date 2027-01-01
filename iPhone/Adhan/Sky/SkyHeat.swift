#if os(iOS)
import SwiftUI

/// How hot it is and how strong the sun is, as a colour (Abu, 2027-01-01: "if we could color them so I can take one look
/// and see hot or cold"). The temperature runs from violet through blue and green to amber and red; the UV index wears
/// the five colours the World Health Organization gives its steps. A light tint of that colour with an edge of it, not a
/// solid block (Abu, the same day: "don't make it full red or full orange make like opacity"), and the number on it, as
/// the colour is never the only thing that says it.
enum SkyHeat {
    private static let scale: [(celsius: Double, tone: SkyRGB)] = [
        (-20, SkyRGB(red: 0.36, green: 0.25, blue: 0.77)),
        (-5, SkyRGB(red: 0.20, green: 0.36, blue: 0.85)),
        (6, SkyRGB(red: 0.07, green: 0.47, blue: 0.76)),
        (15, SkyRGB(red: 0.05, green: 0.50, blue: 0.47)),
        (22, SkyRGB(red: 0.25, green: 0.52, blue: 0.20)),
        (27, SkyRGB(red: 0.93, green: 0.73, blue: 0.20)),
        (33, SkyRGB(red: 0.95, green: 0.52, blue: 0.13)),
        (39, SkyRGB(red: 0.80, green: 0.18, blue: 0.13)),
        (46, SkyRGB(red: 0.58, green: 0.07, blue: 0.22)),
    ]

    static func temperature(_ celsius: Double) -> SkyRGB {
        guard let next = scale.firstIndex(where: { $0.celsius >= celsius }) else { return scale[scale.count - 1].tone }
        guard next > 0 else { return scale[0].tone }
        let from = scale[next - 1], to = scale[next]
        return from.tone.mixed(toward: to.tone, by: (celsius - from.celsius) / (to.celsius - from.celsius))
    }

    /// Low, moderate, high, very high and extreme.
    static func uv(_ index: Int) -> SkyRGB {
        switch index {
        case ..<3: return SkyRGB(red: 0.16, green: 0.49, blue: 0.22)
        case 3...5: return SkyRGB(red: 0.96, green: 0.80, blue: 0.20)
        case 6...7: return SkyRGB(red: 0.95, green: 0.52, blue: 0.13)
        case 8...10: return SkyRGB(red: 0.80, green: 0.18, blue: 0.13)
        default: return SkyRGB(red: 0.50, green: 0.27, blue: 0.79)
        }
    }

    /// The shade under the tint, which every well on the card has, and how much of the colour is on it.
    static let shade = 0.28, tint = 0.30
    private static let white = SkyRGB(red: 1, green: 1, blue: 1), black = SkyRGB(red: 0, green: 0, blue: 0)

    /// The same colour light enough to read on that tint: what makes one look enough, with so little of it behind.
    static func words(_ tone: SkyRGB) -> SkyRGB { tone.mixed(toward: white, by: 0.64) }
    static func edge(_ tone: SkyRGB) -> SkyRGB { tone.mixed(toward: white, by: 0.18) }

    /// The contrast of the words on a pill over this sky, as the accessibility rules count it.
    static func contrast(on tone: SkyRGB, over sky: SkyRGB) -> Double {
        let ground = sky.mixed(toward: black, by: shade).mixed(toward: tone, by: tint)
        return (lightness(words(tone)) + 0.05) / (lightness(ground) + 0.05)
    }

    private static func lightness(_ tone: SkyRGB) -> Double {
        func linear(_ value: Double) -> Double { value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(tone.red) + 0.7152 * linear(tone.green) + 0.0722 * linear(tone.blue)
    }
}

/// A reading on a tint of its own colour: the temperature with the sky's symbol, or the UV index.
struct SkyHeatPill<Content: View>: View {
    let tone: SkyRGB
    @ViewBuilder let content: Content

    var body: some View {
        content
            .foregroundStyle(SkyHeat.words(tone).color)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 8)
            // One height, whatever the symbol in it.
            .frame(height: 20)
            .background(Capsule().fill(tone.color.opacity(SkyHeat.tint)))
            .background(Capsule().fill(Color.black.opacity(SkyHeat.shade)))
            .overlay(Capsule().strokeBorder(SkyHeat.edge(tone).color, lineWidth: 1))
            // A finger's room round it, and no gap between two of them.
            .contentShape(Rectangle().inset(by: -6))
    }
}

// MARK: - The sky in heat and cold

/// The air and the land say how hot or cold it is, and the sky keeps its own colours (Abu, 2027-01-01: "maybe we can
/// affect sky somehow to reflect the weather like the cold or heat?", and of the three ways drawn, the air and the land
/// together). In the heat the air shimmers over sunlit sand; at freezing and below there is snow on the land and the
/// roofs, and ice glitters in the air. The snow is a soft gray at every cold, never a hard white (Abu, the same day: "the
/// soft gray is good but the strong white is horrible").
extension SkyHeat {
    /// 1 at forty degrees and hotter, easing to 0 at twenty-eight; nothing down to freezing, and -1 from there on, where
    /// snow can lie at all.
    static func feel(_ celsius: Double?) -> Double {
        guard let celsius else { return 0 }
        return celsius > 28 ? min((celsius - 28) / 12, 1) : celsius <= 0 ? -1 : 0
    }
}

/// The air over the ground in heat and in cold.
struct SkyHeatAir: View {
    /// `SkyHeat.feel`.
    let feel: Double
    /// 1 while the sun is up, 0 through the night: it is the sun on the ground that makes the air waver.
    let day: Double
    let groundY: CGFloat
    /// How many times the card's size the sky is drawn at.
    let enlargement: CGFloat
    let moves: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 12, paused: !moves)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                if feel > 0 { heat(context, size, time) } else { ice(context, size, time) }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Warm haze off the ground, with the light wavering in it.
    private func heat(_ context: GraphicsContext, _ size: CGSize, _ time: TimeInterval) {
        let feel = feel * day, rise = 64 * enlargement, warm = Color(red: 1, green: 0.72, blue: 0.36)
        guard feel > 0.01 else { return }
        context.fill(Path(CGRect(x: 0, y: groundY - rise, width: size.width, height: rise)), with: .linearGradient(
            Gradient(colors: [warm.opacity(0), warm.opacity(0.42 * feel)]), startPoint: CGPoint(x: 0, y: groundY - rise), endPoint: CGPoint(x: 0, y: groundY)))
        for line in 0..<8 {
            let y = groundY - (5 + CGFloat(line) * 7) * enlargement, fade = 1 - Double(line) / 8
            var path = Path()
            for x in stride(from: 0, through: size.width, by: 4) {
                let wave = sin(Double(x) / 17 + time * 2.2 + Double(line) * 1.7) + 0.6 * sin(Double(x) / 7.3 - time * 3.1 + Double(line))
                let point = CGPoint(x: x, y: y + CGFloat(wave) * (1.1 + CGFloat(line) * 0.18) * enlargement)
                if x == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            context.stroke(path, with: .linearGradient(Gradient(colors: [.clear, Color(red: 1, green: 0.93, blue: 0.78).opacity(0.5 * fade * feel), .clear]),
                                                       startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0)), lineWidth: 1.3)
        }
    }

    /// Pale mist on the ground, and ice in the air that catches the light and lets it go: near the ground, between the
    /// words over it and the time left under it.
    private func ice(_ context: GraphicsContext, _ size: CGSize, _ time: TimeInterval) {
        let rise = 58 * enlargement, pale = Color(red: 0.84, green: 0.93, blue: 1)
        context.fill(Path(CGRect(x: 0, y: groundY - rise, width: size.width, height: rise)), with: .linearGradient(
            Gradient(colors: [pale.opacity(0), pale.opacity(0.12 * (0.4 + 0.6 * day))]), startPoint: CGPoint(x: 0, y: groundY - rise), endPoint: CGPoint(x: 0, y: groundY)))
        for grain in 0..<18 {
            func chance(_ salt: Double) -> Double { let value = sin(Double(grain) * 12.9898 + salt * 78.233) * 43758.5453; return value - value.rounded(.down) }
            let at = CGPoint(x: (Double(grain) + 0.2 + 0.6 * chance(1)) / 18 * size.width, y: groundY - (17 + 30 * chance(2)) * enlargement)
            let light = pow(max(0, sin(time * (0.7 + chance(3)) + chance(4) * 6.28)), 3), reach = (1.4 + 1.8 * chance(5) * light) * enlargement
            var star = Path()
            star.move(to: CGPoint(x: at.x - reach, y: at.y)); star.addLine(to: CGPoint(x: at.x + reach, y: at.y))
            star.move(to: CGPoint(x: at.x, y: at.y - reach)); star.addLine(to: CGPoint(x: at.x, y: at.y + reach))
            context.stroke(star, with: .color(.white.opacity(0.12 + 0.34 * light)), style: StrokeStyle(lineWidth: 0.9 * enlargement, lineCap: .round))
        }
    }
}
#endif
