import SwiftUI

#if os(iOS)
import Photos

// "Make Your Own", at the top of the Islamic Wallpapers (Abu, 2026-12-16: "do as much as u can artwork
// graphics ... then tools"): a wallpaper drawn from the geometry of Islamic art, in colours of its own, with
// words of the Quran or of remembrance in a medallion or without any. Everything is measured in the
// picture's width, so the preview, the small choices under it and the saved picture are one drawing.

// MARK: - The design

struct WallpaperDesign: Equatable {
    enum Pattern: Int, CaseIterable, Identifiable {
        case scene, eight, six, twelve, circles, lattice, arches, night
        var id: Int { rawValue }

        var title: String {
            switch self {
            case .eight: return String(localized: "Eight-Pointed Stars")
            case .six: return String(localized: "Six-Pointed Stars")
            case .twelve: return String(localized: "Twelve-Pointed Stars")
            case .circles: return String(localized: "Circles")
            case .lattice: return String(localized: "Window Lattice")
            case .arches: return String(localized: "Arches")
            case .night: return String(localized: "Tonight's Moon")
            case .scene: return String(localized: "Painted Scene")
            }
        }
    }

    /// A ground that darkens from top to bottom, the lines on it, and the ink of the words.
    struct Palette {
        let title: String
        let top: Color
        let bottom: Color
        let line: Color
        var isLight = false
        /// The ground's colour at a third of its light.
        var shade: Color = .black

        static let all: [Palette] = [
            Palette(title: String(localized: "Emerald"), top: Color(red: 0.02, green: 0.30, blue: 0.23), bottom: Color(red: 0.01, green: 0.14, blue: 0.12), line: Color(red: 0.91, green: 0.77, blue: 0.42), shade: Color(red: 0.004, green: 0.053, blue: 0.046)),
            Palette(title: String(localized: "Midnight"), top: Color(red: 0.07, green: 0.11, blue: 0.27), bottom: Color(red: 0.02, green: 0.03, blue: 0.10), line: Color(red: 0.82, green: 0.87, blue: 0.96), shade: Color(red: 0.008, green: 0.011, blue: 0.038)),
            Palette(title: String(localized: "Lapis"), top: Color(red: 0.05, green: 0.26, blue: 0.55), bottom: Color(red: 0.02, green: 0.11, blue: 0.30), line: Color(red: 0.96, green: 0.80, blue: 0.45), shade: Color(red: 0.008, green: 0.042, blue: 0.114)),
            Palette(title: String(localized: "Turquoise"), top: Color(red: 0.06, green: 0.46, blue: 0.50), bottom: Color(red: 0.02, green: 0.22, blue: 0.28), line: Color(red: 0.95, green: 0.95, blue: 0.88), shade: Color(red: 0.008, green: 0.084, blue: 0.106)),
            Palette(title: String(localized: "Pomegranate"), top: Color(red: 0.46, green: 0.08, blue: 0.16), bottom: Color(red: 0.20, green: 0.03, blue: 0.08), line: Color(red: 0.96, green: 0.80, blue: 0.60), shade: Color(red: 0.076, green: 0.011, blue: 0.03)),
            Palette(title: String(localized: "Black"), top: Color(white: 0.10), bottom: .black, line: Color(red: 0.85, green: 0.70, blue: 0.40)),
            Palette(title: String(localized: "Sand"), top: Color(red: 0.96, green: 0.91, blue: 0.80), bottom: Color(red: 0.87, green: 0.78, blue: 0.62), line: Color(red: 0.45, green: 0.28, blue: 0.12), isLight: true),
            Palette(title: String(localized: "Porcelain"), top: Color(red: 0.97, green: 0.98, blue: 1), bottom: Color(red: 0.86, green: 0.91, blue: 0.96), line: Color(red: 0.07, green: 0.28, blue: 0.58), isLight: true),
        ]
    }

    /// Words for the medallion: an ayah by its place and its words, so the letters are the mushaf's own, or
    /// a remembrance written out.
    struct Words: Identifiable {
        let id: Int
        let meaning: String
        var ayah: (surah: Int, ayah: Int, words: ClosedRange<Int>)?
        var text: String?

        static let all: [Words] = {
            var words = [
                Words(id: 1, meaning: String(localized: "Glory be to Allah"), text: "سُبۡحَٰنَ ٱللَّهِ"),
                Words(id: 2, meaning: String(localized: "All praise is for Allah"), text: "ٱلۡحَمۡدُ لِلَّهِ"),
                Words(id: 3, meaning: String(localized: "None has the right to be worshipped but Allah"), text: "لَآ إِلَٰهَ إِلَّا ٱللَّهُ"),
                Words(id: 4, meaning: String(localized: "Allah is the Greatest"), text: "ٱللَّهُ أَكۡبَرُ"),
            ]
            #if HAS_QURAN
            words += [
                Words(id: 5, meaning: String(localized: "In the name of Allah, the Most Merciful, the Giver of mercy"), ayah: (1, 1, 0 ... 3)),
                Words(id: 6, meaning: String(localized: "Remember Me, and I will remember you"), ayah: (2, 152, 0 ... 1)),
                Words(id: 7, meaning: String(localized: "In the remembrance of Allah hearts find rest"), ayah: (13, 28, 6 ... 10)),
                Words(id: 8, meaning: String(localized: "With hardship comes ease"), ayah: (94, 6, 0 ... 3)),
                Words(id: 9, meaning: String(localized: "My Lord, increase me in knowledge"), ayah: (20, 114, 14 ... 16)),
                Words(id: 10, meaning: String(localized: "Allah is enough for us, and how good a Guardian"), ayah: (3, 173, 13 ... 16)),
                Words(id: 11, meaning: String(localized: "Do not despair of the mercy of Allah"), ayah: (39, 53, 6 ... 10)),
                Words(id: 12, meaning: String(localized: "Whoever relies on Allah, He is enough for them"), ayah: (65, 3, 5 ... 10)),
            ]
            #endif
            return words
        }()

        /// The Arabic, without the pause sign its last word may carry in the mushaf.
        var arabic: String? {
            if let text { return text }
            #if HAS_QURAN
            guard let ayah, let verse = QuranData.shared.ayah(surah: ayah.surah, ayah: ayah.ayah) else { return nil }
            // The words alone: a rub' sign before the ayah is not one of them.
            let tokens = verse.textHafs.split(separator: " ").filter { $0.unicodeScalars.contains { (0x0621 ... 0x064A).contains($0.value) } }
            guard tokens.indices.contains(ayah.words.upperBound) else { return nil }
            var scalars = Array(tokens[ayah.words].joined(separator: " ").unicodeScalars)
            while let last = scalars.last, (0x06D6 ... 0x06DC).contains(last.value) { scalars.removeLast() }
            return String(String.UnicodeScalarView(scalars))
            #else
            return nil
            #endif
        }

        var place: String? { ayah.map { String(localized: "Quran \($0.surah):\($0.ayah)") } }
    }

    /// The painted scenes offered (`ArticleScenes`): places and things that stand on their own, without the
    /// story or the dua they were painted for.
    static let scenes = ["dawn", "kaabahDay", "kaabahNight", "aqsa", "stillLake", "masjidGate", "eveningTown", "adhan", "crescent", "nightSky",
                         "prayerHall", "fortress", "palmBank", "meadow", "olives", "rainMercy", "tents", "seaRoad", "whiteMinaret", "lanterns",
                         "arafah", "riverValley", "aboveClouds", "openMushaf"]

    var pattern = Pattern.eight
    /// Which of `scenes` a painted wallpaper shows.
    var scene = 0
    var palette = 0
    /// Nil for the pattern alone.
    var words: Int? = nil
    /// How large the pattern is, and how strongly it is drawn.
    var scale = 1.0
    var strength = 0.7
    /// The medallion at the foot of the screen rather than in the middle.
    var low = false

    static func random() -> WallpaperDesign {
        WallpaperDesign(pattern: Pattern.allCases.randomElement() ?? .eight, scene: scenes.indices.randomElement() ?? 0, palette: Palette.all.indices.randomElement() ?? 0,
                        words: Bool.random() ? Words.all.randomElement()?.id : nil, scale: Double.random(in: 0.7 ... 1.5), strength: Double.random(in: 0.5 ... 0.9))
    }
}

// MARK: - The drawing

/// The wallpaper itself, at whatever size it is given.
struct WallpaperArt: View {
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let design: WallpaperDesign
    /// The words are written as the reader has the tashkeel.
    @ObservedObject private var islamSettings = IslamSettings.shared

    private var palette: WallpaperDesign.Palette { WallpaperDesign.Palette.all[design.palette] }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size, narrow = min(size.width, size.height)
            let disc = min(size.width * 0.74, size.height * 0.56), middle = CGPoint(x: size.width / 2, y: size.height * (design.low ? 0.78 : size.height > size.width ? 0.56 : 0.5))
            ZStack {
                Canvas { context, _ in
                    context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [palette.top, palette.bottom]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                    switch design.pattern {
                    case .night: night(context, size)
                    case .scene: painted(context, size)
                    default: tiles(context, size, unit: narrow / 3.6 * CGFloat(design.scale))
                    }
                    // Quiet behind the clock of a phone's lock screen.
                    if size.height > size.width, design.pattern != .night, design.pattern != .scene {
                        context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: size.height * 0.34)),
                                     with: .linearGradient(Gradient(stops: [.init(color: palette.top.opacity(0.75), location: 0), .init(color: palette.top.opacity(0.55), location: 0.6), .init(color: palette.top.opacity(0), location: 1)]),
                                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.34)))
                    }
                }
                if let words = design.words.flatMap({ id in WallpaperDesign.Words.all.first { $0.id == id } }), let arabic = words.arabic {
                    medallion(arabic, disc).position(middle)
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    /// The picture at a screen's own pixels.
    @MainActor static func picture(_ design: WallpaperDesign, pixels: CGSize) -> UIImage? {
        let renderer = ImageRenderer(content: WallpaperArt(design: design).frame(width: pixels.width / 3, height: pixels.height / 3))
        renderer.scale = 3
        renderer.isOpaque = true
        return renderer.uiImage
    }

    private func medallion(_ arabic: String, _ disc: CGFloat) -> some View {
        ZStack {
            PointedStar(points: 16, inner: 0.9).fill(palette.bottom)
            PointedStar(points: 16, inner: 0.9).stroke(palette.line, lineWidth: disc * 0.008)
            Circle().fill(LinearGradient(colors: [palette.top, palette.bottom], startPoint: .top, endPoint: .bottom)).padding(disc * 0.075)
            Circle().strokeBorder(palette.line, lineWidth: disc * 0.006).padding(disc * 0.075)
            Circle().strokeBorder(palette.line.opacity(0.5), lineWidth: disc * 0.003).padding(disc * 0.095)
            Text(arabic.shownTashkeel)
                .font(.custom(Settings.shared.quranArabicFontName(for: nil), fixedSize: disc * 0.19))
                .arabicFontDesign(custom: true)
                .foregroundStyle(palette.line)
                .multilineTextAlignment(.center)
                .lineSpacing(disc * 0.01)
                .minimumScaleFactor(0.3)
                .lineLimit(arabic.split(separator: " ").count > 2 ? 3 : 1)
                .frame(width: disc * 0.66, height: disc * 0.56)
        }
        .frame(width: disc, height: disc)
        .environment(\.layoutDirection, .rightToLeft)
    }

    // MARK: Geometry

    private func tiles(_ context: GraphicsContext, _ size: CGSize, unit: CGFloat, of pattern: WallpaperDesign.Pattern? = nil, strength: Double? = nil) {
        // A canvas with no size yet (the first pass of a sheet opening) makes a tile of no size, and the
        // rows below step by it: a loop that never ends, or a range that runs backward (2026-12-25).
        guard unit > 0, unit.isFinite else { return }
        let strength = strength ?? design.strength, thin = unit * 0.012
        let line = palette.line.opacity(0.55 * strength), bright = palette.line.opacity(0.9 * strength), wash = palette.line.opacity(0.10 * strength)
        func star(_ points: Int, _ inner: CGFloat, _ center: CGPoint, _ radius: CGFloat, turn: Double = 0) -> Path {
            PointedStar(points: points, inner: inner, turn: turn).path(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
        }
        func polygon(_ sides: Int, _ center: CGPoint, _ radius: CGFloat, turn: Double = 0) -> Path {
            var path = Path()
            for side in 0 ..< sides {
                let point = YouRound.point(center, radius, (Double(side) / Double(sides) + turn) * 360)
                side == 0 ? path.move(to: point) : path.addLine(to: point)
            }
            path.closeSubpath()
            return path
        }
        func circle(_ center: CGPoint, _ radius: CGFloat) -> Path { Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)) }
        /// Every centre of a square grid, or of a grid whose rows step aside by half, that reaches the screen.
        func centers(_ across: CGFloat, _ down: CGFloat, staggered: Bool) -> [CGPoint] {
            let columns = Int(size.width / across / 2) + 2, rows = Int(size.height / down / 2) + 2
            return (-rows ... rows).flatMap { row in
                (-columns ... columns).map { column in
                    CGPoint(x: size.width / 2 + (CGFloat(column) + (staggered && !row.isMultiple(of: 2) ? 0.5 : 0)) * across, y: size.height / 2 + CGFloat(row) * down)
                }
            }
        }
        func stroke(_ path: Path, _ color: Color, _ width: CGFloat) { context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineJoin: .round)) }

        switch pattern ?? design.pattern {
        case .eight:
            // Stars touching at their points; what is left between them is the cross.
            for center in centers(unit, unit, staggered: false) {
                context.fill(star(8, 0.765, center, unit / 2), with: .color(wash))
                stroke(polygon(4, center, unit / 2), line, thin)
                stroke(polygon(4, center, unit / 2, turn: 0.125), line, thin)
                stroke(star(8, 0.765, center, unit / 2), bright, thin * 1.6)
                stroke(star(8, 0.765, center, unit * 0.24), line, thin)
                context.fill(star(8, 0.5, center, unit * 0.10), with: .color(bright))
                let cross = CGPoint(x: center.x + unit / 2, y: center.y + unit / 2)
                stroke(polygon(4, cross, unit * 0.13), line, thin)
                context.fill(polygon(4, cross, unit * 0.05), with: .color(bright))
            }
        case .six:
            for center in centers(unit, unit * 0.8660254, staggered: true) {
                context.fill(star(6, 0.5773503, center, unit / 2, turn: 1 / 12), with: .color(wash))
                stroke(polygon(3, center, unit / 2, turn: 1 / 12), line, thin)
                stroke(polygon(3, center, unit / 2, turn: 3 / 12), line, thin)
                stroke(star(6, 0.5773503, center, unit / 2, turn: 1 / 12), bright, thin * 1.6)
                stroke(polygon(6, center, unit * 0.5 * 0.5773503), line, thin)
                stroke(star(6, 0.5773503, center, unit * 0.16), bright, thin)
                context.fill(circle(center, unit * 0.035), with: .color(bright))
            }
        case .twelve:
            let wide = unit * 1.5
            for center in centers(wide, wide * 0.8660254, staggered: true) {
                context.fill(star(12, 0.76, center, wide / 2), with: .color(wash))
                stroke(star(12, 0.76, center, wide / 2), bright, thin * 1.6)
                stroke(star(12, 0.6, center, wide * 0.38, turn: 1 / 24), line, thin)
                stroke(star(12, 0.76, center, wide * 0.23), bright, thin)
                stroke(circle(center, wide * 0.23), line, thin)
                stroke(star(6, 0.5773503, center, wide * 0.13), line, thin)
                context.fill(circle(center, wide * 0.025), with: .color(bright))
                // The small star in each of the two gaps beside it.
                for side in [-1.0, 1.0] {
                    let gap = CGPoint(x: center.x + wide / 2 * side, y: center.y + wide * 0.2886751)
                    context.fill(star(3, 0.5, gap, wide * 0.05, turn: 0.5), with: .color(bright))
                }
            }
        case .circles:
            let step = unit * 0.62
            for center in centers(step, step * 0.8660254, staggered: true) {
                stroke(circle(center, step), line, thin)
                stroke(circle(center, step / 2), palette.line.opacity(0.28 * strength), thin)
                context.fill(star(6, 0.35, center, step * 0.11), with: .color(bright))
            }
        case .lattice:
            let corner = unit / 2 / CGFloat(cos(Double.pi / 8))
            for center in centers(unit, unit, staggered: false) {
                context.fill(polygon(8, center, corner, turn: 1 / 16), with: .color(wash))
                stroke(polygon(8, center, corner, turn: 1 / 16), bright, thin * 2)
                stroke(star(8, 0.54, center, unit / 2 * 0.98), line, thin * 1.4)
                stroke(polygon(8, center, unit * 0.20, turn: 1 / 16), bright, thin)
                context.fill(star(8, 0.6, center, unit * 0.09), with: .color(bright))
                let gap = CGPoint(x: center.x + unit / 2, y: center.y + unit / 2)
                context.fill(polygon(4, gap, unit * 0.12), with: .color(palette.line.opacity(0.35 * strength)))
            }
        case .arches:
            let wide = unit * 0.86, tall = wide * 0.62
            let columns = Int(size.width / wide / 2) + 2, rows = Int(size.height / tall) + 3
            func arch(_ foot: CGPoint, _ scale: CGFloat) -> Path {
                let half = wide / 2 * scale, high = tall * 1.62 * scale
                var path = Path()
                path.move(to: CGPoint(x: foot.x - half, y: foot.y))
                path.addCurve(to: CGPoint(x: foot.x, y: foot.y - high), control1: CGPoint(x: foot.x - half, y: foot.y - high * 0.52), control2: CGPoint(x: foot.x - half * 0.30, y: foot.y - high * 0.72))
                path.addCurve(to: CGPoint(x: foot.x + half, y: foot.y), control1: CGPoint(x: foot.x + half * 0.30, y: foot.y - high * 0.72), control2: CGPoint(x: foot.x + half, y: foot.y - high * 0.52))
                return path
            }
            for row in 0 ... rows {
                let y = CGFloat(row) * tall, share = min(max(y / size.height, 0), 1)
                for column in -columns ... columns {
                    let foot = CGPoint(x: size.width / 2 + (CGFloat(column) + (row.isMultiple(of: 2) ? 0 : 0.5)) * wide, y: y)
                    context.fill(arch(foot, 1), with: .color(palette.top))
                    context.fill(arch(foot, 1), with: .color(palette.bottom.opacity(0.35 + 0.6 * share)))
                    stroke(arch(foot, 1), bright, thin * 1.6)
                    stroke(arch(foot, 0.76), line, thin)
                    context.fill(star(8, 0.6, CGPoint(x: foot.x, y: foot.y - tall * 0.72), wide * 0.06), with: .color(bright))
                }
            }
        case .night, .scene: break
        }
    }

    /// A painted scene: the whole of a wide screen, and on a tall one seen through a pointed window under the
    /// clock, in a wall of stars.
    private func painted(_ context: GraphicsContext, _ size: CGSize) {
        let name = WallpaperDesign.scenes.indices.contains(design.scene) ? WallpaperDesign.scenes[design.scene] : "dawn"
        guard let paint = ArticleScenes.all[name] else { return }
        let canvas = ScenePainter.size
        func scene(_ context: GraphicsContext, in box: CGRect) {
            var inner = context
            let scale = max(box.width / canvas.width, box.height / canvas.height) * CGFloat(min(max(design.scale, 1), 1.6))
            inner.translateBy(x: box.midX - canvas.width * scale / 2, y: box.maxY - canvas.height * scale)
            inner.scaleBy(x: scale, y: scale)
            paint(ScenePainter(c: inner))
        }
        guard size.height > size.width else {
            scene(context, in: CGRect(origin: .zero, size: size))
            return
        }
        tiles(context, size, unit: size.width / 3.6, of: .eight, strength: design.strength * 0.55)
        let wide = size.width * 0.80, left = (size.width - wide) / 2, foot = size.height * 0.885, high = min(wide * 1.42, size.height * 0.55)
        func window(_ grow: CGFloat) -> Path {
            let x = left - grow, w = wide + grow * 2, y = foot + grow, h = high + grow * 2.1, spring = y - h + w * 0.62
            var path = Path()
            path.move(to: CGPoint(x: x, y: y)); path.addLine(to: CGPoint(x: x, y: spring))
            path.addCurve(to: CGPoint(x: x + w / 2, y: y - h), control1: CGPoint(x: x, y: spring - w * 0.34), control2: CGPoint(x: x + w * 0.27, y: y - h + w * 0.09))
            path.addCurve(to: CGPoint(x: x + w, y: spring), control1: CGPoint(x: x + w * 0.73, y: y - h + w * 0.09), control2: CGPoint(x: x + w, y: spring - w * 0.34))
            path.addLine(to: CGPoint(x: x + w, y: y)); path.closeSubpath()
            return path
        }
        let unit = size.width
        context.fill(window(unit * 0.045), with: .color(palette.bottom))
        context.stroke(window(unit * 0.045), with: .color(palette.line.opacity(0.9)), lineWidth: unit * 0.004)
        context.fill(window(unit * 0.022), with: .linearGradient(Gradient(colors: [palette.line, palette.line.opacity(0.72)]), startPoint: CGPoint(x: 0, y: foot - high), endPoint: CGPoint(x: 0, y: foot)))
        context.drawLayer { layer in
            layer.fill(window(0), with: .color(palette.bottom))
            layer.clip(to: window(0))
            scene(layer, in: CGRect(x: left, y: foot - high, width: wide, height: high))
        }
        context.stroke(window(0), with: .color(.black.opacity(0.28)), lineWidth: unit * 0.004)
    }

    /// Tonight's moon as it is, over a row of domes.
    private func night(_ context: GraphicsContext, _ size: CGSize) {
        let narrow = min(size.width, size.height), phase = MoonPhase.onCurrentHour(), unit = narrow * CGFloat(design.scale)
        // The same sky every time: a fixed walk through the numbers, not a dice roll.
        var seed: UInt64 = 1_447
        func next() -> Double { seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407; return Double(seed >> 33) / Double(UInt64(1) << 31) }
        for _ in 0 ..< 190 {
            let x = next() * size.width, y = next() * size.height * 0.8, large = next()
            let radius = narrow * (0.0012 + 0.0022 * large * large)
            context.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)), with: .color(palette.line.opacity((0.25 + 0.65 * next()) * design.strength)))
        }
        // Above the medallion where there is one, and beside it on a wide screen.
        let tall = size.height > size.width, crowded = design.words != nil && !design.low
        let moon = unit * 0.30, at = CGPoint(x: size.width * (tall ? 0.5 : 0.8), y: size.height * (tall ? (crowded ? 0.29 : 0.40) : 0.32))
        let box = CGRect(x: at.x - moon / 2, y: at.y - moon / 2, width: moon, height: moon)
        context.fill(Path(ellipseIn: box.insetBy(dx: -moon, dy: -moon)), with: .radialGradient(Gradient(colors: [palette.line.opacity(0.22), palette.line.opacity(0)]), center: at, startRadius: moon * 0.4, endRadius: moon * 1.5))
        context.fill(Path(ellipseIn: box), with: .color(palette.line.opacity(0.10)))
        context.fill(MoonLitShape(illumination: phase.illumination, isWaxing: phase.isWaxing).path(in: box), with: .color(palette.line))

        func dome(_ x: CGFloat, _ width: CGFloat, _ ground: CGFloat, _ color: Color) {
            let body = width * 0.42
            var path = Path(CGRect(x: x - width / 2, y: ground - body, width: width, height: size.height))
            path.move(to: CGPoint(x: x - width * 0.40, y: ground - body))
            path.addCurve(to: CGPoint(x: x, y: ground - body - width * 0.66), control1: CGPoint(x: x - width * 0.52, y: ground - body - width * 0.34), control2: CGPoint(x: x - width * 0.16, y: ground - body - width * 0.50))
            path.addCurve(to: CGPoint(x: x + width * 0.40, y: ground - body), control1: CGPoint(x: x + width * 0.16, y: ground - body - width * 0.50), control2: CGPoint(x: x + width * 0.52, y: ground - body - width * 0.34))
            path.addRect(CGRect(x: x - width * 0.008, y: ground - body - width * 0.78, width: width * 0.016, height: width * 0.14))
            context.fill(path, with: .color(color))
        }
        func minaret(_ x: CGFloat, _ width: CGFloat, _ high: CGFloat, _ ground: CGFloat, _ color: Color) {
            var path = Path(CGRect(x: x - width / 2, y: ground - high, width: width, height: size.height))
            path.addRect(CGRect(x: x - width * 0.85, y: ground - high * 0.78, width: width * 1.7, height: width * 0.36))
            path.move(to: CGPoint(x: x - width * 0.62, y: ground - high))
            path.addQuadCurve(to: CGPoint(x: x, y: ground - high - width * 2.1), control: CGPoint(x: x - width * 0.5, y: ground - high - width * 1.1))
            path.addQuadCurve(to: CGPoint(x: x + width * 0.62, y: ground - high), control: CGPoint(x: x + width * 0.5, y: ground - high - width * 1.1))
            context.fill(path, with: .color(color))
        }
        let ground = size.height * 0.93, step = narrow
        // The nearer masjid darker than the sky behind it, or in the ink of a light design.
        let far = palette.line.opacity(0.16), near = palette.isLight ? palette.line : palette.shade
        for side in stride(from: -2.0, through: 2, by: 1) {
            let x = size.width / 2 + CGFloat(side) * step * 0.62
            dome(x + step * 0.31, step * 0.26, ground - step * 0.02, far)
            minaret(x + step * 0.13, step * 0.026, step * 0.34, ground, far)
        }
        for side in stride(from: -1.0, through: 1, by: 1) where size.width > size.height || side == 0 {
            let x = size.width / 2 + CGFloat(side) * step * 1.15
            dome(x, step * 0.46, ground + step * 0.06, near)
            dome(x - step * 0.30, step * 0.20, ground + step * 0.08, near)
            dome(x + step * 0.30, step * 0.20, ground + step * 0.08, near)
            minaret(x - step * 0.43, step * 0.036, step * 0.46, ground + step * 0.08, near)
            minaret(x + step * 0.43, step * 0.036, step * 0.46, ground + step * 0.08, near)
        }
        context.fill(Path(CGRect(x: 0, y: ground + step * 0.03, width: size.width, height: size.height)), with: .color(near))
    }
}

// MARK: - The maker

struct WallpaperMakerView: View {
    /// The screens a wallpaper can be made for, in pixels.
    private enum Screen: String, CaseIterable, Identifiable {
        case here, phone, wide
        var id: String { rawValue }

        static var offered: [Screen] { UIDevice.current.userInterfaceIdiom == .pad ? [.here, .phone, .wide] : [.phone, .wide] }
        var title: String {
            switch self {
            case .here: return "iPad"
            case .phone: return String(localized: "Phone")
            case .wide: return String(localized: "Computer")
            }
        }
        @MainActor var pixels: CGSize {
            let native = UIScreen.main.nativeBounds.size
            switch self {
            case .here: return native
            case .phone: return UIDevice.current.userInterfaceIdiom == .phone ? native : CGSize(width: 1_320, height: 2_868)
            case .wide: return CGSize(width: 3_840, height: 2_160)
            }
        }
    }

    /// Kept while the app runs, so the maker opens on the last design.
    private static var last = WallpaperDesign()

    @Environment(\.appearance) private var appearance
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var design = WallpaperMakerView.last
    @State private var screen = Screen.offered[0]
    @State private var showsMore = false
    @State private var saved = false
    /// A save on its way: a second tap must not put a second copy in Photos.
    @State private var isSaving = false
    @State private var refused = false

    var body: some View {
        SheetNavigationContainer {
            Group {
                if verticalSizeClass == .compact {
                    // On its side the phone has no height to stack these in, so the preview stands beside them.
                    HStack(spacing: 0) {
                        preview
                        ViewThatFits(in: .vertical) {
                            controls
                            ScrollView { controls }
                        }
                        .frame(maxWidth: 440)
                    }
                } else {
                    VStack(spacing: 0) {
                        screens.padding(.top, 4)
                        preview
                        choices
                        actions.padding(.top, 14).padding(.bottom, 12)
                    }
                }
            }
            .islamPageBar(resource: "islamicWallpapers")
            .navigationTitle(String(localized: "Make a Wallpaper"))
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
            .accentWashedBackground()
            .questionDialog("Photos is off for Al-Islam", isPresented: $refused, titleVisibility: .visible) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Allow adding photos in Settings, then save the wallpaper again.")
            }
        }
        .accentColor(appearance.accent)
        // The preview has to keep its place above the buttons, so they stop short of the largest sizes.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .onChange(of: design) { new in
            Self.last = new
            saved = false
        }
        // "Saved" is of one size: another one has not been saved yet (2026-12-25).
        .onChange(of: screen) { _ in saved = false }
        #if HAS_QURAN
        .task { QuranData.shared.ensureLoading() }
        #endif
    }

    private var screens: some View {
        Picker("Screen", selection: $screen.animation(.easeInOut(duration: 0.25))) {
            ForEach(Screen.offered) { Text($0.title).tag($0) }
        }
        .pickerStyle(.segmented)
        .padding(.horizontal, 16)
    }

    private var preview: some View {
        let shape = RoundedRectangle(cornerRadius: screen == .wide ? 12 : 30, style: .continuous)
        return WallpaperArt(design: design)
            .aspectRatio(screen.pixels, contentMode: .fit)
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(0.2), lineWidth: 1))
            .shadow(color: .black.opacity(0.28), radius: 18, x: 0, y: 10)
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement()
            .accessibilityLabel("\(design.pattern.title), \(WallpaperDesign.Palette.all[design.palette].title)")
    }

    private var choices: some View {
        VStack(spacing: 12) {
            if showsMore { more } else { patterns }
            if design.pattern == .scene, !showsMore { scenes }
            // On a computer's screen the scene is the whole picture, and there is no wall to colour.
            if design.pattern != .scene || screen != .wide { colours }
            WordShareRow {
                wordsMenu
                chip(String(localized: "Surprise Me"), "dice") {
                    withAnimation(.easeInOut(duration: 0.25)) { design = .random() }
                }
                chip(showsMore ? String(localized: "Patterns") : String(localized: "Adjust"), showsMore ? "square.grid.2x2" : "slider.horizontal.3") {
                    withAnimation(.easeInOut(duration: 0.2)) { showsMore.toggle() }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private var actions: some View {
        HStack(spacing: 12) {
            Button { save() } label: {
                Label(saved ? String(localized: "Saved") : String(localized: "Save to Photos"), systemImage: saved ? "checkmark" : "square.and.arrow.down").font(.headline).lineLimit(1).minimumScaleFactor(0.5)
            }
            .buttonStyle(.glassAction(tinted: false))
            Button {
                Settings.shared.hapticFeedback()
                if let image = WallpaperArt.picture(design, pixels: screen.pixels) { presentSystemShareSheet(items: [image]) }
            } label: {
                Label("Share", systemImage: "square.and.arrow.up").font(.headline).lineLimit(1).minimumScaleFactor(0.6)
            }
            .buttonStyle(.glassAction)
        }
        .padding(.horizontal, 16)
    }

    private var controls: some View {
        VStack(spacing: 12) {
            screens
            choices
            actions
        }
        .padding(.vertical, 8)
    }

    private var patterns: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(WallpaperDesign.Pattern.allCases) { pattern in
                    let selected = design.pattern == pattern
                    Button {
                        Settings.shared.hapticFeedback()
                        withAnimation(.easeInOut(duration: 0.25)) { design.pattern = pattern }
                    } label: {
                        WallpaperArt(design: WallpaperDesign(pattern: pattern, scene: design.scene, palette: design.palette, scale: pattern == .scene ? 1 : 1.5, strength: 1))
                            .frame(width: 54, height: 76)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.16), lineWidth: 1))
                            .padding(4)
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(appearance.accent, lineWidth: 2.5).opacity(selected ? 1 : 0))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(pattern.title)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 16)
        }
        .frame(height: 84)
    }

    /// The painted scenes, once the pattern is one.
    private var scenes: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 6) {
                    ForEach(WallpaperDesign.scenes.indices, id: \.self) { index in
                        let selected = design.scene == index
                        Button {
                            Settings.shared.hapticFeedback()
                            withAnimation(.easeInOut(duration: 0.25)) { design.scene = index }
                        } label: {
                            SceneThumb(scene: WallpaperDesign.scenes[index], corner: 9)
                                .frame(width: 84)
                                .padding(3)
                                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(appearance.accent, lineWidth: 2.5).opacity(selected ? 1 : 0))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(String(localized: "Scene \(index + 1) of \(WallpaperDesign.scenes.count)"))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .id(index)
                    }
                }
                .padding(.horizontal, 16)
            }
            .frame(height: 54)
            .onAppear { proxy.scrollTo(design.scene, anchor: .center) }
        }
    }

    private var colours: some View {
        HStack(spacing: 2) {
            ForEach(WallpaperDesign.Palette.all.indices, id: \.self) { index in
                let palette = WallpaperDesign.Palette.all[index], selected = design.palette == index
                Button {
                    Settings.shared.hapticFeedback()
                    withAnimation(.easeInOut(duration: 0.25)) { design.palette = index }
                } label: {
                    Circle()
                        .fill(LinearGradient(colors: [palette.top, palette.bottom], startPoint: .top, endPoint: .bottom))
                        .overlay(PointedStar().fill(palette.line).padding(9))
                        .overlay(Circle().strokeBorder(Color.primary.opacity(0.16), lineWidth: 1))
                        .frame(width: 32, height: 32)
                        .padding(4)
                        .overlay(Circle().strokeBorder(appearance.accent, lineWidth: 2.5).opacity(selected ? 1 : 0))
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(palette.title)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .frame(maxWidth: 420)
        .padding(.horizontal, 16)
    }

    private var wordsMenu: some View {
        Menu {
            Picker("Words", selection: $design.words.animation(.easeInOut(duration: 0.25))) {
                Text("No Words").tag(Int?.none)
                ForEach(WallpaperDesign.Words.all) { words in
                    Text([words.meaning, words.place].compactMap { $0 }.joined(separator: "\n")).tag(Int?.some(words.id))
                }
            }
        } label: {
            chipLabel(String(localized: "Words"), "character.textbox", lit: design.words != nil)
        }
        .fixedMenuOrder()
    }

    /// The finer choices, one level down.
    private var more: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                Text("Size").font(.subheadline)
                Slider(value: $design.scale, in: 0.5 ... 2)
                Text("Lines").font(.subheadline)
                Slider(value: $design.strength, in: 0.25 ... 1)
            }
            Toggle("Words at the Foot", isOn: $design.low.animation(.easeInOut(duration: 0.25)))
                .font(.subheadline)
                .tint(appearance.accent)
                .disabled(design.words == nil)
        }
        .padding(.horizontal, 20)
        .frame(height: 84)
    }

    private func chip(_ title: String, _ symbol: String, act: @escaping () -> Void) -> some View {
        Button {
            Settings.shared.hapticFeedback()
            act()
        } label: { chipLabel(title, symbol, lit: false) }
            .buttonStyle(.plain)
    }

    private func chipLabel(_ title: String, _ symbol: String, lit: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
            Text(title).lineLimit(1).minimumScaleFactor(0.7)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(lit ? Color.white : appearance.accent)
        .frame(maxWidth: .infinity, minHeight: 38)
        .padding(.horizontal, 8)
        .background(Capsule().fill(lit ? AnyShapeStyle(appearance.accent) : AnyShapeStyle(appearance.accent.opacity(0.13))))
        .contentShape(Capsule())
    }

    private func save() {
        Settings.shared.hapticFeedback()
        // What this save is of: "Saved" is said only if the design and the size still stand when Photos
        // answers, and a save Photos would not take is said too (2026-12-25: the button just stayed as it was).
        let saving = (design: design, screen: screen)
        let couldNot = { DispatchQueue.main.async { isSaving = false; AppNotice.shared.failed(String(localized: "The picture could not be saved.")) } }
        guard !isSaving, let picture = WallpaperArt.picture(design, pixels: screen.pixels) else { return }
        isSaving = true
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { isSaving = false; refused = true }
                return
            }
            // As a PNG: Photos keeps a plain image as a JPEG, which smudges lines this fine. Written here, off
            // the main thread, where three million points of it held the screen still.
            guard let image = picture.pngData() else { couldNot(); return }
            PHPhotoLibrary.shared().performChanges({ PHAssetCreationRequest.forAsset().addResource(with: .photo, data: image, options: nil) }) { done, _ in
                guard done else { couldNot(); return }
                DispatchQueue.main.async {
                    isSaving = false
                    if design == saving.design, screen == saving.screen { withAnimation { saved = true } }
                }
            }
        }
    }
}

/// Three little wallpapers side by side, for the door.
struct WallpaperPlate: View {
    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array([(WallpaperDesign.Pattern.scene, 0), (.night, 1), (.twelve, 4)].enumerated()), id: \.offset) { _, choice in
                WallpaperArt(design: WallpaperDesign(pattern: choice.0, palette: choice.1, scale: 1.4, strength: 1))
                    .frame(width: 21, height: 42)
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            }
        }
    }
}
#endif
