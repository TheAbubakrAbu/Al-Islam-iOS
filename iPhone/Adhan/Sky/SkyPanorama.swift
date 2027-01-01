// The sky as a drawing: the land, the light, the clouds, the sun and what they do to each other, for any
// size. The Adhan tab's card (`SkyCard`) and the full-screen sky (`SkyViewer`) are both this, each with
// its own path for the sun and its own words.
//
// Everything here is a picture made once and kept (Abu, 2026-12-15: "can we make it pre processed and
// easy and not hard on cpu or memory"). Moving the sun moves, tilts and fades those pictures; it does not
// draw them again. Three things cost most before and are the ones to keep out:
//  - a live blur. `.shadow` on something over the sky is blurred afresh on every step anything near it
//    takes, so text is flattened with its shadow (`flattened()`) and the sun's glow is a gradient.
//  - a mask. `.mask { Rectangle() }` is drawn apart and put back; a `.clipped()` frame is not.
//  - one big `Canvas` with the sun's place among its inputs, which is redrawn whole for every point the
//    sun moves. The skyline is four pictures now, and only the smallest depends on the sun.
#if os(iOS)
import SwiftUI

extension View {
    /// Draws this once, shadows and all, into a picture that is then only shown. `bleed` is how far its
    /// shadows reach past its frame. For things that stand still over a moving sky.
    func flattened(bleed: CGFloat = 8) -> some View {
        padding(bleed).drawingGroup().padding(-bleed)
    }
}

// MARK: - The drawing

/// What stands on the ground, and how large. Nil in `SkyPanorama` when the skyline is off.
struct SkylinePlan: Equatable {
    var style: SkySceneStyle
    /// Nil only for the card's first frame, before its time lines are measured.
    var spans: SkylineSpans?
}

struct SkyPanorama<Graph: View>: View {
    let size: CGSize
    /// The line everything stands on.
    let groundY: CGFloat
    let light: SkyLight
    /// Where the sun is, in both of its halves of the day.
    let shadow: SkyShadow
    /// Where the light on the buildings comes from: the sun's place at the last half hour (`settled`). The
    /// picture of that light is made again whenever this changes, so it must not be the sun's own place.
    let lightSource: CGPoint
    let moment: Date
    let skyColors: [Color]
    /// The land behind the skyline takes this colour; the card's horizon, or the page's own sky.
    let horizonColor: SkyGradient.RGB
    let skyline: SkylinePlan?
    /// Where clouds lie and planes cross, in points from the top; nil for none.
    let clouds: ClosedRange<CGFloat>?
    let planes: ClosedRange<CGFloat>?
    /// How many times the card's size the sun, its light and the clouds are drawn at.
    var enlargement: CGFloat = 1
    /// See `SkyAtmosphere.fadesAtSides`.
    var fadesAtSides = false
    /// The sky is showing the real weather, which brings clouds of its own.
    let showsWeather: Bool
    /// False off screen, in Low Power Mode and with Reduce Motion.
    let moves: Bool
    let isScrubbing: Bool
    let adhanPlays: Bool
    /// How hot or cold it is out (`SkyHeat.feel`).
    var feel = 0.0
    /// The sun's path, under the sun and over its light.
    @ViewBuilder let graph: Graph

    var body: some View {
        let fair = showsWeather || clouds == nil ? 0 : SkyClouds.opacity(elevation: light.elevation)
        let sunny = light.elevation > 0.25 && light.clarity > 0.5
        // The sky's own colour where the land meets it: the skyline is a shade of exactly this.
        let sky = SkyScene.skyComponents(of: skyColors, at: groundY / max(size.height, 1))
        // The land and the buildings turn with the gradient behind them, at its speed.
        let turn = Animation.easeInOut(duration: isScrubbing ? 0.2 : 1.0)
        ZStack(alignment: .topLeading) {
            if fair > 0, let clouds {
                SkyDayClouds(moment: moment, opacity: fair, band: clouds, enlargement: enlargement, fadesAtSides: fadesAtSides, moves: moves)
                    .transition(.opacity)
            }

            // The light the sun or the moon puts in the sky (SkyAtmosphere.swift), under the graph.
            SkyAtmosphere(light: light, groundY: groundY, fadesAtSides: fadesAtSides, haloDiameter: 210 * enlargement,
                          showsLitClouds: !showsWeather, enlargement: enlargement)

            // A plane and its trail, now and then, in a sky clear enough to see one (SkyDaytime.swift).
            if sunny, let planes {
                SkyPlane(band: planes, enlargement: enlargement, active: moves)
            }

            graph

            // The sun, UNDER the skyline so it sinks behind the mosque rather than in front of it. With no
            // skyline the plain card keeps the dimmed underground sun it always had.
            let sun = SkySunDisc(light: light, enlargement: enlargement).position(light.marker)
            if skyline != nil {
                ZStack { sun }
                    .frame(width: size.width, height: max(groundY, 0))
                    .clipped()
                    // Gone by the time the moon has fully taken its place, or the sun's rim shows round the
                    // moon for as long as the night path runs above the ground.
                    .opacity(min(light.day * 2, 1))
            } else {
                // 1 by day, 0.45 by night, interpolated - not a two-value switch.
                sun.opacity(0.45 + 0.55 * light.day)
            }

            if let skyline {
                let rect = CGRect(origin: .zero, size: size)
                SkyDunes(sky: sky, horizon: horizonColor, groundY: groundY, enlargement: enlargement, feel: feel)
                    .equatable()
                    .animation(turn, value: [sky.red, sky.green, sky.blue])

                // Snow on every roof: the buildings in a soft white a little higher, behind themselves.
                if feel < 0 {
                    Color(red: 0.95, green: 0.98, blue: 1).opacity(0.36 + 0.14 * light.day)
                        .frame(width: size.width, height: size.height)
                        .mask(alignment: .topLeading) {
                            Skyline(size: size, groundY: groundY, plan: skyline, sky: sky, turn: turn,
                                    light: SkylineLight(source: lightSource, day: 1))
                        }
                        .offset(y: -2.4 * enlargement)
                        .allowsHitTesting(false)
                }

                Skyline(size: size, groundY: groundY, plan: skyline, sky: sky, turn: turn,
                        light: SkylineLight(source: lightSource, day: light.day, shadow: shadow))

                // The sun caught by the crescent or the great pyramid's tip, now and then.
                if sunny {
                    SkyGlints(points: SkyScene.glintPoints(rect: rect, horizonY: groundY, style: skyline.style, spans: skyline.spans),
                              active: moves)
                }

                // While the adhan plays in the app, rings of it leave the minaret (SkyMoments.swift).
                if adhanPlays, let minaret = SkyScene.callingMinaret(rect: rect, horizonY: groundY, style: skyline.style, spans: skyline.spans) {
                    ZStack { SkyAdhanRings(center: minaret, moves: moves) }
                        .frame(width: size.width, height: max(groundY, 0))
                        .clipped()
                        .transition(.opacity)
                }
            }
        }
        .overlay {
            // Over the land only: the plain card has no sky without words in it.
            if skyline != nil, feel != 0 { SkyHeatAir(feel: feel, day: light.day, groundY: groundY, enlargement: enlargement, moves: moves) }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
}

// MARK: - The skyline

/// The pyramids and the mosque as four pictures, each remade only when what it shows has changed: the
/// shadows and the buildings with the sky's colours, the light on the buildings a few times as the sun
/// crosses the sky, the lamps never.
private struct Skyline: View {
    let size: CGSize
    let groundY: CGFloat
    let plan: SkylinePlan
    let sky: SkyGradient.RGB
    let turn: Animation
    let light: SkylineLight

    var body: some View {
        let night = SkyScene.nightFactor(overSky: sky)
        let rect = CGRect(origin: .zero, size: size)
        let up = SkyScene.height(rect: rect, horizonY: groundY, spans: plan.spans)
        let piece = SkylinePiece(sky: sky, night: night, size: size, groundY: groundY, style: plan.style, spans: plan.spans,
                                 parts: .buildings, light: nil, top: max(groundY - up - 3, 0), bottom: min(groundY + up, size.height))
        ZStack(alignment: .topLeading) {
            // Laid down and leaned by a transform: the picture itself is the same at every hour.
            if let shadow = light.shadow, shadow.strength > 0.01 {
                Color.clear
                    .modifier(piece.showing(.shadows, from: groundY - up, to: groundY))
                    .animation(turn, value: [sky.red, sky.green, sky.blue])
                    .frame(width: size.width, height: up)
                    .transformEffect(shadow.laidDown(groundY: up))
                    .opacity(shadow.strength)
                    .offset(y: groundY - up)
            }
            Color.clear
                .modifier(piece)
                .animation(turn, value: [sky.red, sky.green, sky.blue])
                .frame(width: size.width, height: piece.bottom - piece.top)
                .offset(y: piece.top)
            Color.clear
                .modifier(piece.showing(.light, from: piece.top, to: groundY, light: light.settled))
                .animation(turn, value: [sky.red, sky.green, sky.blue])
                .frame(width: size.width, height: groundY - piece.top)
                .offset(y: piece.top)
            // Lit as the sun goes down and put out as it comes up, on the ramp that swaps it for the moon.
            if light.day < 0.99 {
                Color.clear
                    .modifier(piece.showing(.lamps, from: piece.top, to: piece.bottom, light: .lampsLit))
                    .frame(width: size.width, height: piece.bottom - piece.top)
                    .offset(y: piece.top)
                    .opacity(1 - light.day)
            }
        }
        .allowsHitTesting(false)
    }
}

extension SkylineLight {
    /// The light the pyramids' faces are drawn for, in steps too small to see: without them the picture
    /// would be remade for every point the sun is dragged. Its source is stepped by whoever knows the
    /// sun's path (`halfHour`), so that sideways and up are one step and not two.
    var settled: SkylineLight { SkylineLight(source: source, day: (day * 8).rounded() / 8) }

    /// `fraction` of a day at the nearest half hour.
    static func halfHour(_ fraction: Double) -> Double { (fraction * 48).rounded() / 48 }

    static let lampsLit = SkylineLight(source: .zero, day: 0)
}

/// One of the skyline's pictures, with a colour that TRAVELS when the sky turns over at a prayer.
///
/// It is a `ViewModifier`, and that is the load-bearing detail. A `Canvas` redraws with whatever `Color`
/// it is handed, so `.animation(value:)` around one has nothing to interpolate and the silhouette snaps
/// from its night shade to its day shade in a single frame. SwiftUI drives `animatableData` frame by frame
/// on a `Shape`, a `ViewModifier` and a couple of other protocols; on a plain `View` conforming to
/// `Animatable` it is quietly ignored and the body renders once with the final value. A first attempt made
/// this a `View`, which compiled, looked right and still snapped, so at the turn from Maghrib to Isha the
/// buildings changed colour all at once (Abu, 2026-09-16: "switching from maghrib to isha the color of the
/// mosque/pyramids is so abrupt").
///
/// Before that the card crossfaded a dark skyline and a pale one, which needed both translucent, and a
/// translucent silhouette is what let the solar arc show straight through the buildings. Each frame now
/// resolves one opaque colour for that instant.
private struct SkylinePiece: ViewModifier, Animatable {
    var sky: SkyGradient.RGB
    /// `SkyScene.nightFactor` of the sky being turned TO. It travels beside the sky's components
    /// rather than being read off them each frame; `SkyScene.tint(overSky:night:)` says why.
    var night: Double
    var size: CGSize
    var groundY: CGFloat
    var style: SkySceneStyle
    var spans: SkylineSpans?
    var parts: SkylineParts
    var light: SkylineLight?
    /// The strip of the sky this picture covers, in points from the top: no more of it than there is
    /// something to show in, since an empty pixel takes as much memory as a full one.
    var top: CGFloat
    var bottom: CGFloat

    func showing(_ parts: SkylineParts, from top: CGFloat, to bottom: CGFloat, light: SkylineLight? = nil) -> SkylinePiece {
        var other = self
        other.parts = parts
        other.top = top
        other.bottom = bottom
        other.light = light
        return other
    }

    /// FOUR numbers travel: the sky's three components, and how far into the night look the
    /// skyline is. It is NOT the silhouette's own colour that is interpolated: that is what made the
    /// turn from Maghrib to Isha pass through 1.00x contrast, because the two ends sat on opposite
    /// sides of the sky's luminance and the straight line between them ran through the sky itself.
    /// Interpolating the sky and re-deriving the fill from it keeps the relationship at every step.
    var animatableData: AnimatablePair<Double, AnimatablePair<Double, AnimatablePair<Double, Double>>> {
        get { .init(night, .init(sky.red, .init(sky.green, sky.blue))) }
        set {
            night = newValue.first
            sky = (newValue.second.first, newValue.second.second.first, newValue.second.second.second)
        }
    }

    func body(content: Content) -> some View {
        let _ = RenderCounter.hit("SkylinePiece.\(parts.rawValue)")
        let tint = SkyScene.tint(overSky: sky, night: night)
        Canvas { context, _ in
            context.translateBy(x: 0, y: -top)
            let rect = CGRect(origin: .zero, size: size)
            if parts == .shadows {
                SkyScene.drawUprightShadows(in: context, rect: rect, horizonY: groundY, style: style, spans: spans, color: tint.bottom)
            } else {
                SkyScene.draw(in: &context, rect: rect, horizonY: groundY, tint: tint, style: style, spans: spans, light: light, parts: parts)
            }
        }
    }
}

// MARK: - The sun's path

/// A line across the sky, drawn once for the day.
struct SkyTrack: View, Equatable {
    let points: [CGPoint]
    let color: Color
    let width: CGFloat
    var dash: [CGFloat] = []
    /// A wider, fainter line under it, in its own colour.
    var glow: Color? = nil

    static func == (a: SkyTrack, b: SkyTrack) -> Bool {
        a.points == b.points && a.color == b.color && a.width == b.width && a.dash == b.dash && a.glow == b.glow
    }

    var body: some View {
        let _ = RenderCounter.hit("SkyTrack")
        Canvas { context, _ in
            var line = Path()
            line.addLines(points)
            if let glow {
                context.stroke(line, with: .color(glow), style: StrokeStyle(lineWidth: width * 2.9, lineCap: .round))
            }
            context.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: dash.isEmpty ? .round : .butt, dash: dash))
        }
        .allowsHitTesting(false)
    }
}

extension View {
    /// Shows only what lies left of `x`: the sun's path is lit as far as the sun, by uncovering a path that
    /// is already drawn to its end.
    func uncovered(to x: CGFloat, height: CGFloat) -> some View {
        frame(width: max(x, 0), height: height, alignment: .topLeading).clipped()
    }
}
#endif
