// The light in the sky card: what turns a two-colour gradient with a disc on it into a sky.
//
// Four things, in the order they are drawn (the rays, the lit clouds and the night are SkyMoments.swift;
// the day's clouds, the sun's ring and the shadows are SkyDaytime.swift). The gradient itself (`SkyGradient`) reaches the period's
// second colour AT THE GROUND, not at the card's bottom edge, and passes through a paler band on the
// way, the way a real sky does. Then `SkyAtmosphere` adds the light that gathers along the horizon
// around the sun and the halo round the sun or the moon, and `SkyDunes` puts low land behind the
// skyline. `SkySunDisc` is the sun.
//
// Everything here is derived from where the marker is on the card's own curve, so a drag moves the
// light exactly as it moves the sun: there is no clock, no state and no animation of its own. And what a
// drag changes is only where each piece sits and how strong it is, never the piece (SkyPanorama.swift).
#if os(iOS)
import SwiftUI

// MARK: - The gradient

/// The sky's gradient from a period's two colours (`Settings.skyGradientColors`).
enum SkyGradient {
    /// The stops for a sky whose ground runs at `ground` (0 top, 1 bottom). At 1 there is no ground:
    /// the whole-tab sky, and the preview in Sky Colors.
    ///
    /// Two colours mixed straight across went grey-green in the middle of the afternoon (blue into
    /// gold is olive), and the horizon's colour only arrived at the card's bottom edge, under the
    /// countdown, where nobody sees it. So the second colour now lands on the ground, the middle is
    /// lifted toward a warm white by day, and what lies under the ground is a deeper shade of it.
    static func stops(_ colors: [Color], ground: CGFloat = 1) -> [Gradient.Stop] {
        let top = components(colors.first ?? .black), bottom = components(colors.last ?? .black)
        let ground = min(max(ground, 0.2), 1)
        // A night sky has no pale band: lifting it would put fog over the stars.
        let day = daylight(bottom)
        let haze = mix(blend(top, bottom, 0.46), (0.99, 0.95, 0.89), 0.20 * day)
        var stops: [Gradient.Stop] = [
            .init(color: color(top), location: 0),
            .init(color: color(mix(top, bottom, 0.12)), location: ground * 0.30),
            .init(color: color(haze), location: ground * 0.70),
            .init(color: color(bottom), location: ground),
        ]
        if ground < 1 {
            stops.append(.init(color: color(scaled(bottom, 0.62)), location: min(ground + 0.16, 1)))
            stops.append(.init(color: color(scaled(bottom, 0.42)), location: 1))
        }
        return stops
    }

    static func fill(_ colors: [Color], ground: CGFloat = 1) -> LinearGradient {
        LinearGradient(stops: stops(colors, ground: ground), startPoint: .top, endPoint: .bottom)
    }

    /// The sky behind the whole Adhan tab: the period's colours at their full strength, only as light as white
    /// text can stand on.
    ///
    /// Until 2026-12-22 the shade that text needs was mixed in: first black, then a deep tone of the top colour.
    /// Either way a mixed shade takes the colour out as well, and from the prayer times down a day was mauve and
    /// brown (Abu: "it looks fine but can be better ... make it look really damn nice"). Now a colour that is
    /// too light is turned down with its strength kept, blue goes to gold by way of lilac and rose, and the
    /// light itself is laid over it (`SkyPageLight`).
    static func page(_ colors: [Color]) -> LinearGradient {
        LinearGradient(stops: pageTones(colors).map { .init(color: color($0.tone), location: $0.at) },
                       startPoint: .top, endPoint: .bottom)
    }

    static func pageTones(_ colors: [Color]) -> [(at: CGFloat, tone: RGB)] {
        let top = components(colors.first ?? .black), bottom = components(colors.last ?? .black)
        // Blue into paler blue (noon) goes on getting lighter. Blue into gold has its light at the foot instead.
        let cool = coolness(bottom)
        func tone(_ t: Double, light: Double, strength: Double) -> RGB {
            vivid(dusk(road(top, bottom, t), light: light), strength)
        }
        return [
            (0, tone(0, light: 0.40, strength: 1.35)),
            (0.22, tone(0.14, light: 0.38, strength: 1.30)),
            (0.50, tone(0.38, light: 0.36 + 0.05 * cool, strength: 1.35 + 0.35 * cool)),
            (0.80, tone(0.70, light: 0.36 + 0.09 * cool, strength: 1.35 + 0.65 * cool)),
            (1, tone(0.92, light: 0.42 + 0.06 * cool, strength: 1.35 + 0.75 * cool)),
        ]
    }

    /// The page's colour `at` a share of its height.
    static func pageTone(_ colors: [Color], at: CGFloat) -> RGB {
        let tones = pageTones(colors)
        guard let next = tones.firstIndex(where: { $0.at >= at }), next > 0 else { return (tones.first ?? (0, (0, 0, 0))).tone }
        let from = tones[next - 1], to = tones[next]
        return mix(from.tone, to.tone, Double((at - from.at) / (to.at - from.at)))
    }

    /// What the tab's cards are made of: the sky's own deep colour, never black, which greyed the day and cut
    /// holes in the night. By night it is a shade lighter than the sky, as a raised surface is in the dark. As
    /// thin as the rows' grey captions allow over the lightest of the page.
    static func pageCard(_ colors: [Color]) -> (tone: RGB, opacity: Double) {
        let top = components(colors.first ?? .black), bottom = components(colors.last ?? .black)
        let night = 1 - daylight(bottom)
        let deep = scaled(vivid(dusk(road(top, bottom, 0.24), light: 0.34), 1.35 + 0.45 * coolness(bottom)), 0.38)
        let tone = mix(deep, (0.80, 0.86, 1), 0.015 + 0.05 * night)
        let glow = pageGlow(colors)
        let behind = pageTones(colors).dropLast().map { $0.at < 0.6 ? $0.tone : mix($0.tone, glow, 0.12) }
        let opacity = stride(from: 0.44 + 0.20 * night, through: 0.84, by: 0.04).first { opacity in
            behind.allSatisfy { sky in
                let card = mix(sky, tone, opacity)
                return contrast(mix(card, (0.92, 0.92, 0.96), 0.6), card) >= 4.5
            }
        }
        return (tone, opacity ?? 0.84)
    }

    /// The light a low sun lays along the foot of the page: gold, leaning to the period's own horizon.
    static func pageGlow(_ colors: [Color]) -> RGB {
        let bottom = components(colors.last ?? .black)
        let lit = vivid(scaled(bottom, 0.70 / max(luminance(bottom), 0.05)), 1.1)
        return mix(lit, (1, 0.70, 0.38), 0.55)
    }

    /// 1 for a day whose horizon is blue, 0 for one that is gold, and for a night.
    private static func coolness(_ bottom: RGB) -> Double {
        min(max((bottom.blue - bottom.red) * 3, 0), 1) * daylight(bottom)
    }

    /// 0 for a night's horizon, 1 for a day's.
    private static func daylight(_ bottom: RGB) -> Double { min(max((luminance(bottom) - 0.16) / 0.24, 0), 1) }

    /// `blend` for a page, where the grey stretch between blue and gold is half a screen tall: lilac first, then rose.
    private static func road(_ top: RGB, _ bottom: RGB, _ t: Double) -> RGB {
        let straight = mix(top, bottom, t)
        let lost = strength(top) * (1 - t) + strength(bottom) * t - strength(straight)
        let between = mix((0.56, 0.46, 0.86), (0.96, 0.52, 0.60), min(max((t - 0.15) / 0.55, 0), 1))
        return mix(straight, scaled(between, luminance(straight) / luminance(between)), min(max(lost * 2.4, 0), 0.8))
    }

    /// `a` no lighter than `light`. Orange with its light taken away is brown, and a dark warm sky is coral, so
    /// the more a warm colour has to be turned down the more it leans to rose.
    private static func dusk(_ a: RGB, light: Double) -> RGB {
        let now = luminance(a)
        guard now > light else { return a }
        let warm = min(max((a.red - a.blue) * 2.2, 0), 1)
        let rose: RGB = (0.95, 0.42, 0.46)
        let leaned = mix(a, scaled(rose, now / luminance(rose)), warm * min((now - light) / 0.30, 1) * 0.62)
        return scaled(leaned, light / now)
    }

    /// More colour at the same light.
    private static func vivid(_ a: RGB, _ amount: Double) -> RGB {
        let grey = luminance(a)
        func pushed(_ value: Double) -> Double { min(max(grey + (value - grey) * amount, 0), 1) }
        return (pushed(a.red), pushed(a.green), pushed(a.blue))
    }

    private static func strength(_ c: RGB) -> Double { max(c.red, c.green, c.blue) - min(c.red, c.green, c.blue) }

    /// WCAG's contrast ratio.
    static func contrast(_ a: RGB, _ b: RGB) -> Double {
        func light(_ c: RGB) -> Double {
            func linear(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear(c.red) + 0.7152 * linear(c.green) + 0.0722 * linear(c.blue)
        }
        let one = light(a), other = light(b)
        return (max(one, other) + 0.05) / (min(one, other) + 0.05)
    }

    /// `top` into `bottom`, by way of rose where the straight road goes through grey.
    ///
    /// Blue and orange are opposites, so halfway between them there is no colour left. A real sky
    /// between a blue height and a warm horizon is pink there. How much rose is measured by how much
    /// colour the straight mix lost, so blue into pale blue (noon) and navy into indigo (night), which
    /// lose none, are untouched.
    static func blend(_ top: RGB, _ bottom: RGB, _ t: Double) -> RGB {
        let straight = mix(top, bottom, t)
        let lost = strength(top) * (1 - t) + strength(bottom) * t - strength(straight)
        let rose: RGB = (0.96, 0.56, 0.62)
        let level = luminance(straight) / luminance(rose)
        return mix(straight, scaled(rose, level), min(max(lost * 1.5, 0), 0.6))
    }

    typealias RGB = (red: Double, green: Double, blue: Double)

    static func components(_ color: Color) -> RGB {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        UIColor(color).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return (Double(red), Double(green), Double(blue))
    }

    static func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB {
        (a.red + (b.red - a.red) * t, a.green + (b.green - a.green) * t, a.blue + (b.blue - a.blue) * t)
    }

    static func scaled(_ a: RGB, _ factor: Double) -> RGB { (a.red * factor, a.green * factor, a.blue * factor) }

    static func color(_ a: RGB) -> Color { Color(red: a.red, green: a.green, blue: a.blue) }

    static func luminance(_ a: RGB) -> Double { 0.2126 * a.red + 0.7152 * a.green + 0.0722 * a.blue }
}

// MARK: - The sun's light

/// Where the sun is in its day, as the light needs it: all three run smoothly through the horizon, so
/// nothing switches on or off as the sun is dragged across it.
struct SkyLight: Equatable {
    /// The marker's centre on the card.
    let marker: CGPoint
    /// Where the light meets the ground: under the sun by day, and at the point it rose or set once
    /// it is below (the marker itself goes on along the night's path; the glow it leaves does not).
    let glowX: CGFloat
    /// 1 while the sun is up, 0 through the night (`SolarCurve.daylightPresence`).
    let day: Double
    /// 0 at the horizon, 1 at noon; 0 at night.
    let elevation: Double
    /// How much colour the low sun leaves in the sky: 1 as it crosses the horizon, easing away as it
    /// climbs, and fading out through Fajr and Maghrib as it sinks.
    let warmth: Double
    /// What the weather leaves of it (`SkyWeatherLook.starFactor`): an overcast sky has no glow.
    let clarity: Double

    init(marker: CGPoint, sunriseX: CGFloat, sunsetX: CGFloat, height: Double, horizon: Double,
         beforeNoon: Bool, day: Double, clarity: Double) {
        let up = (height - horizon) / max(1 - horizon, 0.0001)
        let down = (horizon - height) / max(horizon + 1, 0.0001)
        self.marker = marker
        self.day = day
        self.clarity = clarity
        elevation = min(max(up, 0), 1)
        glowX = up >= 0 ? marker.x : (beforeNoon ? sunriseX : sunsetX)
        if up >= 0 {
            warmth = 1 - Self.ease(min(up / 0.62, 1))
        } else {
            // The night's dip is as deep as the season makes it; twilight is over a third of the way down.
            warmth = 1 - Self.ease(min(down / 0.42, 1))
        }
    }

    /// The fan of rays round the sun: there while it is up and low, gone by the time it is high.
    var rays: Double { warmth * day * clarity }

    /// The pale ring round it: there around Dhuhr, gone by Asr, before the sun is beside the columns' words.
    var ring: Double { Self.ease(min(max((elevation - 0.74) / 0.22, 0), 1)) * day * clarity }

    private static func ease(_ x: Double) -> Double { x * x * (3 - 2 * x) }

    /// Warm and deep near the horizon, pale overhead. In sixteen shades, so the pictures drawn in it are
    /// not remade for every point the sun moves.
    var color: Color {
        let height = (elevation * 16).rounded() / 16
        return Color(red: 1, green: 0.62 + 0.35 * height, blue: 0.25 + 0.62 * height)
    }

    /// Whether any of it reaches within `margin` of the sides of a sky `width` wide.
    func reachesSides(width: CGFloat, margin: CGFloat) -> Bool {
        guard clarity > 0.01 else { return false }
        return warmth > 0.01 || (day > 0.01 && (marker.x < margin || marker.x > width - margin))
    }
}

/// The glow along the horizon and the halo round the marker, under the graph and the skyline.
struct SkyAtmosphere: View {
    let light: SkyLight
    /// Where the ground runs. The horizon's glow stops on it: light does not shine through the land.
    let groundY: CGFloat
    /// The card paints no sky of its own (`SkyView.pageSky`), so its light has to die away before the
    /// card's sides or they would show as two straight edges on the page.
    let fadesAtSides: Bool
    /// How wide the sun whitens the sky around it; the settings' small pictures pass their own.
    var haloDiameter: CGFloat = 210
    /// The thin clouds a low sun lights (`SkyLitClouds`). Off while the sky shows the real weather,
    /// which draws its own clouds or says there are none.
    var showsLitClouds: Bool = true
    /// How many times the card's size the sky is drawn at.
    var enlargement: CGFloat = 1

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack(alignment: .topLeading) {
                // Wide and low, the way light lies along a horizon.
                SkyGlow(colors: [Color(red: 1, green: 0.66, blue: 0.36).opacity(0.62), Color(red: 1, green: 0.50, blue: 0.42).opacity(0.24), .clear])
                    .equatable()
                    .frame(width: size.width * 1.5, height: min(groundY * 1.9, size.width * 1.1))
                    .position(x: light.glowX, y: groundY)
                    .opacity(light.warmth * light.clarity)
                if showsLitClouds, light.warmth > 0 {
                    // Drawn at the card's size and enlarged with the sky: they are soft enough for it.
                    SkyLitClouds()
                        .frame(width: size.width / enlargement, height: max(groundY / enlargement, 0))
                        .scaleEffect(enlargement, anchor: .topLeading)
                        .opacity(light.warmth * light.clarity)
                }
                if light.rays > 0 {
                    SkySunRays()
                        .frame(width: haloDiameter * 1.7 / enlargement, height: haloDiameter * 1.7 / enlargement)
                        .scaleEffect(enlargement)
                        .position(light.marker)
                        .opacity(light.rays)
                }
                // By day the sun whitens the sky it stands in, however high it is.
                SkyGlow(colors: [Color(red: 1, green: 0.96, blue: 0.86).opacity(0.50), light.color.opacity(0.16), .clear])
                    .equatable()
                    .frame(width: haloDiameter, height: haloDiameter)
                    .position(light.marker)
                    .opacity(light.day * light.clarity)
                if light.ring > 0 {
                    SkySunRing()
                        .scaleEffect(haloDiameter / 210)
                        .position(light.marker)
                        .opacity(light.ring)
                }
                // The night's own depth: a breath of blue resting on the horizon.
                nightBreath(size: size)
                    .opacity((1 - light.day) * (1 - light.warmth))
            }
            .frame(width: size.width, height: max(groundY, 0), alignment: .topLeading)
            .clipped()
            // Only while there is something at the sides to fade. A mask is drawn apart and put back, every
            // time anything under it or over it moves.
            .modifier(SideFade(active: fadesAtSides && light.reachesSides(width: size.width, margin: haloDiameter / 2 + size.width * 0.14)))
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func nightBreath(size: CGSize) -> some View {
        let blue = Color(red: 0.46, green: 0.55, blue: 0.92).opacity(0.22), reach = groundY * 0.62
        if fadesAtSides {
            // Its own fade at the sides, so the night needs no mask.
            EllipticalGradient(colors: [blue, .clear], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
                .frame(width: size.width, height: reach * 2)
                .offset(y: groundY - reach)
        } else {
            LinearGradient(colors: [.clear, blue], startPoint: .top, endPoint: .bottom)
                .frame(width: size.width, height: reach)
                .offset(y: groundY - reach)
        }
    }
}

/// A patch of light, strongest in the middle.
private struct SkyGlow: View, Equatable {
    let colors: [Color]

    var body: some View {
        EllipticalGradient(colors: colors, center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
    }
}

private struct SideFade: ViewModifier {
    let active: Bool

    func body(content: Content) -> some View {
        if active {
            content.mask {
                LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.14),
                                       .init(color: .black, location: 0.86), .init(color: .clear, location: 1)],
                               startPoint: .leading, endPoint: .trailing)
            }
        } else {
            content
        }
    }
}

/// The sun: white at the middle and its own colour at the rim, with the glow it has always worn.
struct SkySunDisc: View {
    let light: SkyLight
    var enlargement: CGFloat = 1
    static let diameter: CGFloat = 20

    var body: some View {
        // Below the ground it is a grey disc (the plain card's underground sun).
        Face(color: light.elevation > 0 ? light.color : Color(white: 0.75), part: .glow)
            .equatable()
            // It comes up with the sun and goes down with it, never switched at the horizon.
            .opacity(light.day)
            .overlay {
                Face(color: light.elevation > 0 ? light.color : Color(white: 0.75), part: .disc).equatable()
            }
            .frame(width: Self.diameter, height: Self.diameter)
            .scaleEffect(enlargement)
    }

    /// Its two pictures, remade only when its colour has changed.
    private struct Face: View, Equatable {
        enum Part { case glow, disc }
        let color: Color
        let part: Part

        var body: some View {
            switch part {
            case .glow:
                // The glow was a shadow 12 points soft. This is that shadow's own fall-off as a gradient, which
                // costs nothing to move; the shadow was blurred again for every point the sun moved.
                RadialGradient(stops: SkySunDisc.glow.map { .init(color: color.opacity(0.9 * $0.strength), location: $0.at) },
                               center: .center, startRadius: 0, endRadius: SkySunDisc.diameter * 2)
                    .frame(width: SkySunDisc.diameter * 4, height: SkySunDisc.diameter * 4)
            case .disc:
                Circle()
                    .fill(RadialGradient(colors: [.white, color], center: .center, startRadius: 1, endRadius: SkySunDisc.diameter * 0.62))
                    .frame(width: SkySunDisc.diameter, height: SkySunDisc.diameter)
            }
        }
    }

    /// A disc 20 points wide blurred by 12: how strong it is at each share of 40 points from its middle.
    private static let glow: [(at: CGFloat, strength: Double)] = [
        (0, 0.293), (0.125, 0.273), (0.25, 0.219), (0.375, 0.152), (0.5, 0.091), (0.625, 0.047), (0.75, 0.021), (0.875, 0.008), (1, 0),
    ]
}

/// The soft light round the moon while it is the marker on the path.
struct SkyMoonHalo: View {
    var body: some View {
        Circle()
            .fill(RadialGradient(colors: [Color(red: 0.80, green: 0.86, blue: 1).opacity(0.42), .clear],
                                 center: .center, startRadius: 6, endRadius: 34))
            .frame(width: 68, height: 68)
            .allowsHitTesting(false)
    }
}

// MARK: - The land

/// Two low lines of dunes on the horizon, behind the pyramids and the mosque, in the horizon's own
/// colour a shade on. They give the ground somewhere to go, and they carry the countdown's "TIME
/// LEFT": the swell in the middle stands behind the caption, which used to sit on the brightest band
/// of the sky. They die away at the sides, so the whole-tab sky shows no cut edge.
struct SkyDunes: View, Equatable {
    /// The sky where the skyline stands, which says whether this is a day or a night (`SkyScene`).
    let sky: SkyGradient.RGB
    /// The sky's colour at the ground: what distance hazes the land toward.
    let horizon: SkyGradient.RGB
    let groundY: CGFloat
    var enlargement: CGFloat = 1
    /// How hot or cold the land looks (`SkyHeat.feel`).
    var feel = 0.0

    static func == (a: SkyDunes, b: SkyDunes) -> Bool {
        a.sky == b.sky && a.horizon == b.horizon && a.groundY == b.groundY && a.enlargement == b.enlargement && a.feel == b.feel
    }

    var body: some View {
        // The same turn the skyline makes: darker than a day sky, a little paler than a night one.
        let night = SkyScene.nightFactor(overSky: sky)
        ZStack {
            let far = DuneLine(groundY: groundY, heights: [0, 6, 20, 13, 7, 0].map { $0 * enlargement })
            let near = DuneLine(groundY: groundY, heights: [0, 3, 9, 17, 5, 0].map { $0 * enlargement })
            far.fill(tone(0.80, 0.05, night))
            if feel < 0 { far.fill(snow(night)).frame(height: max(groundY, 1)).frame(maxHeight: .infinity, alignment: .top) }
            near.fill(tone(0.60, 0.09, night))
            if feel < 0 { near.fill(snow(night)).frame(height: max(groundY, 1)).frame(maxHeight: .infinity, alignment: .top) }
        }
        .allowsHitTesting(false)
    }

    /// Deep on the crests and thin at the foot, where white words stand on it.
    private func snow(_ night: Double) -> LinearGradient {
        let white = Color(red: 0.93, green: 0.97, blue: 1), deep = 0.5 * (1 - 0.45 * night)
        return LinearGradient(stops: [.init(color: white.opacity(0.95 * deep), location: 0), .init(color: white.opacity(0.18 * deep), location: 1)],
                              startPoint: UnitPoint(x: 0.5, y: 1 - 20 * enlargement / max(groundY, 1)), endPoint: .bottom)
    }

    private func tone(_ shade: Double, _ lift: Double, _ night: Double) -> Color {
        let land = SkyGradient.mix(SkyGradient.scaled(horizon, shade), SkyGradient.mix(sky, (0.92, 0.94, 1), lift), night)
        // Sand with the sun on it all day.
        return SkyGradient.color(feel > 0 ? SkyGradient.mix(land, (0.95 * max(shade, 0.66), 0.68 * max(shade, 0.66), 0.36 * max(shade, 0.66)), 0.85 * feel * (1 - night)) : land)
    }
}

/// A smooth line of low hills: evenly spaced heights over the ground, joined by curves.
private struct DuneLine: Shape {
    let groundY: CGFloat
    let heights: [CGFloat]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard heights.count > 1 else { return path }
        let step = rect.width / CGFloat(heights.count - 1)
        func point(_ index: Int) -> CGPoint {
            CGPoint(x: rect.minX + CGFloat(index) * step, y: groundY - heights[index])
        }
        path.move(to: point(0))
        for index in 1..<heights.count {
            let from = point(index - 1), to = point(index)
            path.addCurve(to: to, control1: CGPoint(x: from.x + step / 2, y: from.y),
                          control2: CGPoint(x: to.x - step / 2, y: to.y))
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: groundY))
        path.addLine(to: CGPoint(x: rect.minX, y: groundY))
        path.closeSubpath()
        return path
    }
}
#endif
