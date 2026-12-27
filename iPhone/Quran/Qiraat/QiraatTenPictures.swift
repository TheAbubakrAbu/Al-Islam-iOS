#if os(iOS)
import SwiftUI

// The people of Qiraat Stats, drawn: the ten and their twenty as a flower, the years each lived, the
// cities they taught in and where they are recited now, the Companions behind them, the routes Ibn
// al-Jazari gathered, and the readers each early book kept.
//
// One colour a city on every picture of the page (`QiraatCity.all`, in `DataPalette` order), so a reader
// who has learned that Kufah is pink here reads the agreement pictures by it too. Each picture is ink
// drawn once under `ScrubPicture`.

// MARK: - Words in the ink

extension GraphicsContext {
    /// A name at `size`, smaller where it would run past `width`, with the room it takes.
    func fitted(_ text: String, size: CGFloat, least: CGFloat = 6.5, weight: Font.Weight = .regular,
                color: Color = .primary, width: CGFloat) -> (text: ResolvedText, size: CGSize) {
        var points = size
        while true {
            let resolved = resolve(Text(text).font(.system(size: points, weight: weight)).monospacedDigit().foregroundColor(color))
            let room = resolved.measure(in: CGSize(width: 2_000, height: 200))
            if room.width <= width || points <= least { return (resolved, room) }
            points = max(least, points * max(width / room.width, 0.8))
        }
    }

    /// Names beside their points, each in the first place round its point that covers no other name and no
    /// point: above, below, then to the sides, then further off.
    func place(_ names: [(text: String, point: CGPoint, gap: CGFloat, weight: Font.Weight)], avoiding taken: inout [CGRect],
               in size: CGSize, size points: CGFloat, color: Color = .primary) {
        for entry in names {
            let name = resolve(Text(entry.text).font(.system(size: points, weight: entry.weight)).monospacedDigit().foregroundColor(color))
            let room = name.measure(in: CGSize(width: 300, height: 40))
            let half = CGSize(width: room.width / 2, height: room.height / 2 - 1)
            let at = entry.point, up = entry.gap + half.height, side = entry.gap + 1 + half.width
            let spots = [
                CGPoint(x: at.x, y: at.y - up), CGPoint(x: at.x, y: at.y + up), CGPoint(x: at.x + side, y: at.y), CGPoint(x: at.x - side, y: at.y),
                CGPoint(x: at.x + half.width, y: at.y + up), CGPoint(x: at.x - half.width, y: at.y + up),
                CGPoint(x: at.x + half.width, y: at.y - up), CGPoint(x: at.x - half.width, y: at.y - up),
                CGPoint(x: at.x, y: at.y - up - 11), CGPoint(x: at.x, y: at.y + up + 11),
            ]
            func box(_ center: CGPoint) -> CGRect {
                CGRect(x: center.x - half.width, y: center.y - half.height, width: half.width * 2, height: half.height * 2)
            }
            func cost(_ rect: CGRect) -> CGFloat {
                var cost = (max(-rect.minX, 0) + max(rect.maxX - size.width, 0) + max(-rect.minY, 0) + max(rect.maxY - size.height, 0)) * 40
                for other in taken {
                    let shared = other.intersection(rect)
                    if !shared.isNull { cost += shared.width * shared.height }
                }
                return cost
            }
            let best = spots.enumerated().min { cost(box($0.element)) + CGFloat($0.offset) < cost(box($1.element)) + CGFloat($1.offset) }?.element ?? at
            taken.append(box(best))
            draw(name, at: best, anchor: .center)
        }
    }

    /// A name of two words as two lines, broken at its last space.
    func broken(_ name: String) -> [String] {
        guard let space = name.lastIndex(of: " ") else { return [name] }
        return [String(name[..<space]), String(name[name.index(after: space)...])]
    }

    /// A name written along a radius, from `inner` to `outer`, upright on both sides of the circle: read
    /// outward on the right half and inward on the left. A name of two words takes two lines where it
    /// would not fit on one.
    func radialName(_ name: String, center: CGPoint, degrees: Double, inner: CGFloat, outer: CGFloat,
                    size: CGFloat, weight: Font.Weight, color: Color) {
        let angle = degrees.truncatingRemainder(dividingBy: 360) < 0 ? degrees + 360 : degrees.truncatingRemainder(dividingBy: 360)
        let right = angle < 180
        let reach = outer - inner
        var lines = [name]
        let whole = resolve(Text(name).font(.system(size: size, weight: weight))).measure(in: CGSize(width: 2_000, height: 200))
        if whole.width > reach { lines = broken(name) }
        var turned = self
        let at = YouRound.point(center, inner, angle)
        turned.translateBy(x: at.x, y: at.y)
        turned.rotate(by: .degrees(right ? angle - 90 : angle + 90))
        let texts = lines.map { fitted($0, size: size, weight: weight, color: color, width: reach) }
        let height = texts.map(\.size.height).max() ?? 0
        let step = height * 0.86
        for (index, entry) in texts.enumerated() {
            let y = (CGFloat(index) - CGFloat(texts.count - 1) / 2) * step
            turned.draw(entry.text, at: CGPoint(x: 0, y: y), anchor: right ? .leading : .trailing)
        }
    }
}

// MARK: - The ten and their twenty

/// Ten petals round a ten-pointed star, an imam in each with his two narrators at its tip.
struct QiraatFlower: View {
    enum Spot: Hashable { case imam(Int), voice(Int) }

    let accent: Color
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    private static let imamSpan = 36.0

    fileprivate struct Rings: Equatable {
        let center: CGPoint
        let star: CGFloat
        let imam: ClosedRange<CGFloat>
        let dot: CGFloat
        let voice: ClosedRange<CGFloat>
        let edge: CGFloat

        init(_ size: CGSize) {
            let side = min(size.width, size.height)
            center = CGPoint(x: size.width / 2, y: size.height / 2)
            star = side * 0.078
            imam = side * 0.1...side * 0.262
            dot = side * 0.296
            voice = side * 0.322...side * 0.476
            edge = side * 0.498
        }
    }

    /// Clockwise from the top, or the other way round where the language reads right to left.
    fileprivate static func degrees(imam: Int) -> Double { Double(imam) * imamSpan * (AppLanguage.isRightToLeft ? -1 : 1) }
    fileprivate static func degrees(voice: QiraatRoster.Voice) -> Double {
        let side = voice.index.isMultiple(of: 2) ? -0.25 : 0.25
        return (Double(voice.imam) + side) * imamSpan * (AppLanguage.isRightToLeft ? -1 : 1)
    }

    var body: some View {
        ScrubPicture(
            ink: { size in QiraatFlowerInk(accent: accent, rings: Rings(size)).equatable() },
            find: { point, size -> Spot? in
                let rings = Rings(size)
                let reach = hypot(point.x - rings.center.x, point.y - rings.center.y)
                guard reach > rings.star, reach < rings.edge + 8 else { return nil }
                var turn = YouRound.angle(of: point, from: rings.center) * (AppLanguage.isRightToLeft ? -1 : 1)
                turn = (turn + Self.imamSpan / 2 + 360).truncatingRemainder(dividingBy: 360)
                let imam = min(Int(turn / Self.imamSpan), 9)
                guard reach > rings.imam.upperBound + 4 else { return .imam(imam) }
                let second = turn - Double(imam) * Self.imamSpan > Self.imamSpan / 2
                return .voice(imam * 2 + (second ? 1 : 0))
            },
            mark: { spot, size in
                if let spot { lit(spot, rings: Rings(size)).allowsHitTesting(false) }
            },
            anchor: { spot, size in
                let rings = Rings(size)
                switch spot {
                case let .imam(index): return YouRound.point(rings.center, rings.imam.upperBound, Self.degrees(imam: index))
                case let .voice(index): return YouRound.point(rings.center, rings.voice.lowerBound, Self.degrees(voice: QiraatRoster.voices[index]))
                }
            },
            callout: { QiraatCallouts.person($0) },
            tap: open.map { open in { spot in open(QiraatNumbersDoor(spot)) } }
        )
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 440)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(QiraatRoster.imams.map { imam in
            "\(imam.name): " + imam.voices.map(\.name).formatted(.list(type: .and))
        }.joined(separator: "; "))
    }

    private func lit(_ spot: Spot, rings: Rings) -> some View {
        let shape: Path
        let color: Color
        switch spot {
        case let .imam(index):
            shape = Self.imamPetal(rings, degrees: Self.degrees(imam: index))
            color = QiraatRoster.imams[index].color
        case let .voice(index):
            let voice = QiraatRoster.voices[index]
            shape = Self.voicePetal(rings, degrees: Self.degrees(voice: voice))
            color = voice.color
        }
        return shape.stroke(color, lineWidth: 2)
    }

    fileprivate static func imamPetal(_ rings: Rings, degrees: Double) -> Path {
        YouRound.slice(rings.center, inner: rings.star * 1.12, outer: rings.imam.upperBound + 3, from: degrees - 17, to: degrees + 17)
    }

    /// A narrator's half of the petal, its far edge bowed out to a tip.
    fileprivate static func voicePetal(_ rings: Rings, degrees: Double) -> Path {
        let half = 8.35
        let foot = rings.imam.upperBound + 6, shoulder = rings.voice.upperBound - (rings.edge - rings.voice.lowerBound) * 0.18
        var path = Path()
        path.move(to: YouRound.point(rings.center, foot, degrees - half))
        path.addLine(to: YouRound.point(rings.center, shoulder, degrees - half))
        path.addQuadCurve(to: YouRound.point(rings.center, shoulder, degrees + half),
                          control: YouRound.point(rings.center, rings.edge * 2 - shoulder, degrees))
        path.addLine(to: YouRound.point(rings.center, foot, degrees + half))
        path.addArc(center: rings.center, radius: foot, startAngle: .degrees(degrees + half - 90),
                    endAngle: .degrees(degrees - half - 90), clockwise: true)
        path.closeSubpath()
        return path
    }
}

private struct QiraatFlowerInk: View, Equatable {
    let accent: Color
    let rings: QiraatFlower.Rings

    var body: some View {
        Canvas { context, _ in
            for imam in QiraatRoster.imams {
                let degrees = QiraatFlower.degrees(imam: imam.index)
                context.fill(QiraatFlower.imamPetal(rings, degrees: degrees), with: .color(imam.color.opacity(0.24)))
                context.radialName(imam.name, center: rings.center, degrees: degrees, inner: rings.imam.lowerBound + 4,
                                   outer: rings.imam.upperBound, size: 10.5, weight: .bold, color: .primary)
                for voice in imam.voices {
                    let tip = QiraatFlower.degrees(voice: voice)
                    context.fill(QiraatFlower.voicePetal(rings, degrees: tip), with: .color(imam.color.opacity(0.13)))
                    let at = YouRound.point(rings.center, rings.dot, tip)
                    context.fill(Path(ellipseIn: CGRect(x: at.x - 3, y: at.y - 3, width: 6, height: 6)), with: .color(imam.color))
                    context.radialName(voice.name, center: rings.center, degrees: tip, inner: rings.voice.lowerBound,
                                       outer: rings.voice.upperBound, size: 10, weight: .medium, color: .primary)
                }
            }
            // The star the ten stand on: ten points, each joined to the third from it.
            var star = Path()
            for point in 0..<10 {
                star.move(to: YouRound.point(rings.center, rings.star, Double(point) * 36))
                star.addLine(to: YouRound.point(rings.center, rings.star, Double(point + 3) * 36))
            }
            context.stroke(star, with: .color(accent), lineWidth: 1)
            context.fill(Path(ellipseIn: CGRect(x: rings.center.x - 3, y: rings.center.y - 3, width: 6, height: 6)), with: .color(accent))
        }
        .accessibilityHidden(true)
    }
}

/// What the callout says of an imam or a narrator, on every picture that shows one.
enum QiraatCallouts {
    static func person(_ spot: QiraatFlower.Spot) -> DataCallout {
        switch spot {
        case let .imam(index):
            let imam = QiraatRoster.imams[index]
            guard let profile = QiraatProfiles.master(id: imam.id) else { return DataCallout(imam.name, lines: []) }
            return DataCallout(String(localized: "Imam \(index + 1) of the ten"), lines: [
                DataCallout.Line(value: imam.name, color: imam.color),
                DataCallout.Line(value: profile.city.localizedDisplay),
                DataCallout.Line(value: profile.lifespan),
            ])
        case let .voice(index):
            let voice = QiraatRoster.voices[index]
            guard let profile = QiraatProfiles.narrator(tag: voice.tag) else { return DataCallout(voice.name, lines: []) }
            var lines = [
                DataCallout.Line(value: voice.name, color: voice.color),
                DataCallout.Line(value: profile.city.localizedDisplay),
                DataCallout.Line(value: profile.lifespan),
            ]
            let links = QiraatIsnad.narratorChains[voice.tag]?.links ?? []
            if !links.isEmpty {
                let names = QiraatReaderNames.list(links.map { AppLanguage.isArabicScript ? $0.arabic : $0.name })
                lines.append(DataCallout.Line(value: String(localized: "Through \(names)")))
            }
            return DataCallout(String(localized: "Narrates from \(QiraatRoster.imams[voice.imam].name)"), lines: lines)
        }
    }
}

/// The cities' names beside their colours.
struct QiraatCityLegend: View {
    /// The places in `QiraatRoster.voices` the picture draws, where it does not draw all twenty: a color that
    /// is not in the picture has no line under it.
    var voices: [Int]? = nil

    private var cities: [(name: String, color: Color)] {
        guard let voices else { return QiraatRoster.cities }
        let drawn = Set(voices.map { QiraatRoster.imams[QiraatRoster.voices[$0].imam].city })
        return QiraatRoster.cities.indices.filter(drawn.contains).map { QiraatRoster.cities[$0] }
    }

    var body: some View {
        FlowLayout(spacing: 10) {
            ForEach(cities, id: \.name) { city in
                HStack(spacing: 5) {
                    Circle().fill(city.color).frame(width: 8, height: 8)
                    Text(city.name)
                }
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .accessibilityHidden(true)
    }
}

// MARK: - The years they lived

/// A line for each of the thirty, from birth to death, an imam's thick and his narrators' under it. A
/// birth no book gives fades in; a ring before a narrator's line is a teacher between him and his imam.
struct QiraatLifelines: View {
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    struct Row: Equatable {
        let spot: QiraatFlower.Spot
        let name: String
        let born: Int?
        let died: Int
        let links: Int
        let color: Color
        var isImam: Bool { if case .imam = spot { return true } else { return false } }
    }

    /// Those who taught earliest first, so the lines climb through the years.
    static let rows: [Row] = QiraatRoster.imams
        .sorted { (QiraatProfiles.master(id: $0.id)?.diedAH ?? 0) < (QiraatProfiles.master(id: $1.id)?.diedAH ?? 0) }
        .flatMap { imam -> [Row] in
            guard let master = QiraatProfiles.master(id: imam.id) else { return [] }
            let first = Row(spot: .imam(imam.index), name: imam.name, born: master.bornAH, died: master.diedAH, links: 0, color: imam.color)
            return [first] + imam.voices.compactMap { voice in
                QiraatProfiles.narrator(tag: voice.tag).map {
                    Row(spot: .voice(voice.index), name: voice.name, born: $0.bornAH, died: $0.diedAH,
                        links: QiraatIsnad.narratorChains[voice.tag]?.links.count ?? 0, color: imam.color)
                }
            }
        }

    fileprivate static let row: CGFloat = 13
    fileprivate static let gap: CGFloat = 7
    fileprivate static let foot: CGFloat = 16
    static var height: CGFloat { CGFloat(rows.count) * row + CGFloat(rows.count / 3 - 1) * gap + foot }
    fileprivate static let years = 0.0...300.0
    /// Measured once, not on every step of a finger (2026-12-26): the rows' names are fixed for the run.
    fileprivate static let nameWidth = DataTextWidth.widest(rows.map(\.name), size: 10, weight: .semibold)

    fileprivate static func y(_ index: Int) -> CGFloat { CGFloat(index) * row + CGFloat(index / 3) * gap + row / 2 }

    fileprivate struct Plot: Equatable {
        let left: CGFloat
        let right: CGFloat
        let names: CGFloat

        init(_ width: CGFloat) {
            names = min(QiraatLifelines.nameWidth + 8, width * 0.36)
            let rightToLeft = AppLanguage.isRightToLeft
            left = rightToLeft ? 4 : names
            right = rightToLeft ? width - names : width - 4
        }

        /// Where a year of the Hijrah stands: time runs the way the language reads.
        func x(_ year: Double) -> CGFloat {
            let share = CGFloat((year - QiraatLifelines.years.lowerBound) / (QiraatLifelines.years.upperBound - QiraatLifelines.years.lowerBound))
            return AppLanguage.isRightToLeft ? right - share * (right - left) : left + share * (right - left)
        }
    }

    var body: some View {
        ScrubPicture(
            ink: { size in QiraatLifelinesInk(plot: Plot(size.width)).equatable() },
            find: { point, _ -> Int? in
                Self.rows.indices.min { abs(Self.y($0) - point.y) < abs(Self.y($1) - point.y) }
            },
            mark: { spot, size in
                if let spot {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.primary.opacity(0.08))
                        .frame(width: size.width, height: Self.row + 2)
                        .position(x: size.width / 2, y: Self.y(spot))
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in
                CGPoint(x: Plot(size.width).x(Double(Self.rows[spot].died)), y: Self.y(spot) - Self.row / 2)
            },
            callout: { QiraatCallouts.person(Self.rows[$0].spot) },
            tap: open.map { open in { open(QiraatNumbersDoor(Self.rows[$0].spot)) } }
        )
        .frame(height: Self.height)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(Self.rows.map { row in
            row.born.map { "\(row.name) \($0)–\(row.died)" } ?? "\(row.name) \(row.died)"
        }.joined(separator: ", ").localizedDigits)
    }
}

private struct QiraatLifelinesInk: View, Equatable {
    let plot: QiraatLifelines.Plot

    var body: some View {
        Canvas { context, size in
            let rightToLeft = AppLanguage.isRightToLeft
            let floor = size.height - QiraatLifelines.foot
            for year in [100, 200, 300] {
                let x = plot.x(Double(year))
                var line = Path()
                line.move(to: CGPoint(x: x, y: 0))
                line.addLine(to: CGPoint(x: x, y: floor + 2))
                context.stroke(line, with: .color(.primary.opacity(0.12)), lineWidth: 0.5)
                let edge = year == 300
                context.inkLabel(String(localized: "\(year) AH").localizedDigits, at: CGPoint(x: x, y: size.height - 5),
                                 anchor: edge ? (rightToLeft ? .leading : .trailing) : .center, size: 9)
            }
            for (index, row) in QiraatLifelines.rows.enumerated() {
                let y = QiraatLifelines.y(index)
                let thick: CGFloat = row.isImam ? 8 : 5
                let name = context.fitted(row.name, size: 10, weight: row.isImam ? .semibold : .regular,
                                          color: row.isImam ? .primary : .secondary, width: plot.names - 8)
                context.draw(name.text, at: CGPoint(x: rightToLeft ? size.width : 0, y: y), anchor: rightToLeft ? .trailing : .leading)

                let end = plot.x(Double(row.died))
                let start = plot.x(Double(row.born ?? row.died - 50))
                let bar = CGRect(x: min(start, end), y: y - thick / 2, width: abs(end - start), height: thick)
                let ink = row.color.opacity(row.isImam ? 1 : 0.62)
                if row.born == nil {
                    context.fill(Path(roundedRect: bar, cornerRadius: thick / 2),
                                 with: .linearGradient(Gradient(colors: [row.color.opacity(0), ink, ink]),
                                                       startPoint: CGPoint(x: start, y: y), endPoint: CGPoint(x: end, y: y)))
                } else {
                    context.fill(Path(roundedRect: bar, cornerRadius: thick / 2), with: .color(ink))
                }
                // The teachers between a narrator and his imam.
                let back: CGFloat = rightToLeft ? 1 : -1
                for link in 0..<row.links {
                    let x = (row.born == nil ? start + 8 * -back : start) + back * (6 + CGFloat(link) * 7)
                    context.stroke(Path(ellipseIn: CGRect(x: x - 2.2, y: y - 2.2, width: 4.4, height: 4.4)), with: .color(row.color), lineWidth: 1.1)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Where they taught, and where they are recited

/// A window onto the Earth, in degrees, its longitudes squeezed so the lands keep their shape.
struct QiraatMapWindow: Equatable {
    let west: Double, east: Double, north: Double, south: Double

    private var squeeze: Double { cos((north + south) / 2 * .pi / 180) }
    var aspect: CGFloat { CGFloat((east - west) * squeeze / (north - south)) }

    func point(_ latitude: Double, _ longitude: Double, width: CGFloat) -> CGPoint {
        let scale = width / CGFloat((east - west) * squeeze)
        return CGPoint(x: CGFloat((longitude - west) * squeeze) * scale, y: CGFloat(north - latitude) * scale)
    }

    func ground(_ land: [WorldLand.DegreeRing], width: CGFloat) -> Path {
        var ground = Path()
        for ring in land where ring.points.contains(where: {
            Double($0.x) > west - 12 && Double($0.x) < east + 12 && Double($0.y) > south - 12 && Double($0.y) < north + 12
        }) {
            guard let first = ring.points.first else { continue }
            ground.move(to: point(Double(first.y), Double(first.x), width: width))
            for next in ring.points.dropFirst() { ground.addLine(to: point(Double(next.y), Double(next.x), width: width)) }
            ground.closeSubpath()
        }
        return ground
    }
}

/// The cities of the readings with everyone who taught in each: the imams as large dots, the narrators as
/// small ones in the colour of the city their reading came from, and an arc for each reading that moved.
struct QiraatCitiesMap: View {
    struct Town: Identifiable, Equatable {
        enum Side { case left, right, above, below }
        let id: String
        let name: String
        let latitude: Double
        let longitude: Double
        let side: Side
    }

    /// The towns as `QiraatProfiles` names them.
    static let towns: [Town] = [
        Town(id: "Madinah", name: String(localized: "Madinah"), latitude: 24.47, longitude: 39.61, side: .left),
        Town(id: "Makkah", name: String(localized: "Makkah"), latitude: 21.42, longitude: 39.83, side: .left),
        Town(id: "Damascus", name: String(localized: "Damascus"), latitude: 33.51, longitude: 36.29, side: .left),
        Town(id: "Basrah", name: String(localized: "Basrah"), latitude: 30.5, longitude: 47.8, side: .below),
        Town(id: "Kufah", name: String(localized: "Kufah"), latitude: 31.4, longitude: 43.4, side: .left),
        Town(id: "Baghdad", name: String(localized: "Baghdad"), latitude: 34.3, longitude: 45.4, side: .right),
        Town(id: "Egypt", name: String(localized: "Egypt"), latitude: 30.04, longitude: 31.24, side: .below),
        Town(id: "Raqqa", name: String(localized: "Raqqa"), latitude: 36.2, longitude: 39.01, side: .above),
    ]

    static let window = QiraatMapWindow(west: 26.5, east: 54, north: 38.6, south: 19.2)

    static func imams(in town: String) -> [QiraatRoster.Imam] {
        QiraatRoster.imams.filter { QiraatProfiles.master(id: $0.id)?.city == town }
    }

    static func voices(in town: String) -> [QiraatRoster.Voice] {
        QiraatRoster.voices.filter { QiraatProfiles.narrator(tag: $0.tag)?.city == town }
    }

    let land: [WorldLand.DegreeRing]

    var body: some View {
        ScrubPicture(
            ink: { size in QiraatCitiesMapInk(land: land, width: size.width).equatable() },
            find: { point, size -> String? in
                Self.towns.map { town -> (String, CGFloat) in
                    let at = Self.window.point(town.latitude, town.longitude, width: size.width)
                    return (town.id, hypot(at.x - point.x, at.y - point.y))
                }
                .min { $0.1 < $1.1 }
                .flatMap { $0.1 < 44 ? $0.0 : nil }
            },
            mark: { spot, size in
                if let town = Self.towns.first(where: { $0.id == spot }) {
                    let radius = Self.reach(town.id) + 4
                    Circle()
                        .strokeBorder(Color.primary, lineWidth: 1.5)
                        .frame(width: radius * 2, height: radius * 2)
                        .position(Self.window.point(town.latitude, town.longitude, width: size.width))
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in
                guard let town = Self.towns.first(where: { $0.id == spot }) else { return .zero }
                let at = Self.window.point(town.latitude, town.longitude, width: size.width)
                return CGPoint(x: at.x, y: at.y - Self.reach(spot) - 4)
            },
            callout: { spot in callout(spot) }
        )
        .aspectRatio(Self.window.aspect, contentMode: .fit)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(Self.towns.map { town in
            let people = Self.imams(in: town.id).map(\.name) + Self.voices(in: town.id).map(\.name)
            return "\(town.name): " + people.formatted(.list(type: .and))
        }.joined(separator: "; "))
    }

    private func callout(_ id: String) -> DataCallout {
        var lines = Self.imams(in: id).map { DataCallout.Line(label: String(localized: "Imam"), value: $0.name, color: $0.color) }
        lines += Self.voices(in: id).map { DataCallout.Line(label: String(localized: "Narrator"), value: $0.fullName, color: $0.color) }
        return DataCallout(Self.towns.first { $0.id == id }?.name, lines: lines)
    }

    /// The people of a town round its middle: the imams in a row, the narrators round them.
    fileprivate static func places(_ town: String) -> (imams: [CGPoint], voices: [CGPoint]) {
        let imams = imams(in: town).count, voices = voices(in: town).count
        let inner: [CGPoint]
        switch imams {
        case 0: inner = []
        case 1: inner = [.zero]
        case 2: inner = [CGPoint(x: -6, y: 0), CGPoint(x: 6, y: 0)]
        default: inner = (0..<imams).map { YouRound.point(.zero, 6.8, Double($0) * 360 / Double(imams)) }
        }
        let ring: CGFloat = imams == 0 ? (voices == 1 ? 0 : 5) : (imams == 1 ? 11 : 16.5)
        let outer = (0..<voices).map { YouRound.point(.zero, ring, (Double($0) + 0.5) * 360 / Double(max(voices, 1))) }
        return (inner, outer)
    }

    fileprivate static func reach(_ town: String) -> CGFloat {
        let places = places(town)
        return max(places.imams.map { hypot($0.x, $0.y) + 5.5 }.max() ?? 0, places.voices.map { hypot($0.x, $0.y) + 3.5 }.max() ?? 0)
    }
}

private struct QiraatCitiesMapInk: View, Equatable {
    let land: [WorldLand.DegreeRing]
    let width: CGFloat

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.width == rhs.width && lhs.land.count == rhs.land.count }

    var body: some View {
        Canvas { context, _ in
            let window = QiraatCitiesMap.window
            let at = { (id: String) -> CGPoint in
                guard let town = QiraatCitiesMap.towns.first(where: { $0.id == id }) else { return .zero }
                return window.point(town.latitude, town.longitude, width: width)
            }
            let ground = window.ground(land, width: width)
            context.fill(ground, with: .color(.primary.opacity(0.1)), style: FillStyle(eoFill: true))
            context.stroke(ground, with: .color(.primary.opacity(0.2)), lineWidth: 0.6)

            // A reading that settled in another city than its imam's.
            var bows: [String: CGFloat] = [:]
            for voice in QiraatRoster.voices {
                guard let from = QiraatProfiles.master(id: QiraatRoster.imams[voice.imam].id)?.city,
                      let to = QiraatProfiles.narrator(tag: voice.tag)?.city, from != to else { continue }
                let start = at(from), end = at(to)
                let turn = 0.16 + (bows[from + to] ?? 0)
                bows[from + to, default: 0] += 0.14
                let control = CGPoint(x: (start.x + end.x) / 2 + (end.y - start.y) * turn, y: (start.y + end.y) / 2 - (end.x - start.x) * turn)
                var arc = Path()
                arc.move(to: start)
                arc.addQuadCurve(to: end, control: control)
                context.stroke(arc, with: .color(voice.color.opacity(0.8)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, dash: [3, 3]))
            }

            for town in QiraatCitiesMap.towns {
                let middle = at(town.id)
                let reach = QiraatCitiesMap.reach(town.id)
                let places = QiraatCitiesMap.places(town.id)
                let disc = CGRect(x: middle.x - reach, y: middle.y - reach, width: reach * 2, height: reach * 2)
                context.fill(Path(ellipseIn: disc), with: .color(Color(.systemBackground).opacity(0.85)))
                for (imam, place) in zip(QiraatCitiesMap.imams(in: town.id), places.imams) {
                    context.fill(Path(ellipseIn: CGRect(x: middle.x + place.x - 5, y: middle.y + place.y - 5, width: 10, height: 10)), with: .color(imam.color))
                }
                for (voice, place) in zip(QiraatCitiesMap.voices(in: town.id), places.voices) {
                    context.fill(Path(ellipseIn: CGRect(x: middle.x + place.x - 2.8, y: middle.y + place.y - 2.8, width: 5.6, height: 5.6)), with: .color(voice.color))
                }
                let name = context.resolve(Text(town.name).font(.system(size: 10.5, weight: .semibold)).foregroundColor(.primary))
                switch town.side {
                case .left: context.draw(name, at: CGPoint(x: middle.x - reach - 4, y: middle.y), anchor: .trailing)
                case .right: context.draw(name, at: CGPoint(x: middle.x + reach + 4, y: middle.y), anchor: .leading)
                case .above: context.draw(name, at: CGPoint(x: middle.x, y: middle.y - reach - 3), anchor: .bottom)
                case .below: context.draw(name, at: CGPoint(x: middle.x, y: middle.y + reach + 3), anchor: .top)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Africa and the lands east of it, lit where a narration other than Hafs is recited by the people: the
/// countries `QiraatProfiles.recitedToday` names for each.
struct QiraatTodayMap: View {
    struct Land: Identifiable, Equatable {
        /// The country's code: the system names it in the reader's language.
        let id: String
        let latitude: Double
        let longitude: Double
        let tag: String
        /// Recited there by some, beside another narration.
        var partly = false
        var name: String { Locale.current.localizedString(forRegionCode: id) ?? id }
    }

    static let lands: [Land] = [
        Land(id: "MA", latitude: 32, longitude: -6, tag: Settings.Riwayah.warsh),
        Land(id: "DZ", latitude: 28, longitude: 2.5, tag: Settings.Riwayah.warsh),
        Land(id: "MR", latitude: 20.5, longitude: -10.5, tag: Settings.Riwayah.warsh),
        Land(id: "SN", latitude: 14, longitude: -14.5, tag: Settings.Riwayah.warsh),
        Land(id: "ML", latitude: 17, longitude: -2, tag: Settings.Riwayah.warsh),
        Land(id: "NE", latitude: 17, longitude: 9, tag: Settings.Riwayah.warsh),
        Land(id: "LY", latitude: 27, longitude: 17.5, tag: Settings.Riwayah.qaloon),
        Land(id: "TN", latitude: 34.6, longitude: 9.5, tag: Settings.Riwayah.qaloon),
        Land(id: "SD", latitude: 15.5, longitude: 30, tag: Settings.Riwayah.duri),
        Land(id: "TD", latitude: 14.5, longitude: 19, tag: Settings.Riwayah.duri),
        Land(id: "SO", latitude: 5, longitude: 46, tag: Settings.Riwayah.duri),
        Land(id: "NG", latitude: 9.2, longitude: 8, tag: Settings.Riwayah.duri, partly: true),
    ]

    static let window = QiraatMapWindow(west: -19, east: 62, north: 41, south: -3)

    let land: [WorldLand.DegreeRing]
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    /// Qalun's lands are ringed, so his and Warsh's, both of Madinah, are not told apart by a shade.
    static func isRing(_ land: Land) -> Bool { land.tag == Settings.Riwayah.qaloon || land.partly }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrubPicture(
                ink: { size in QiraatTodayMapInk(land: land, width: size.width).equatable() },
                find: { point, size -> String? in
                    Self.lands.map { land -> (String, CGFloat) in
                        let at = Self.window.point(land.latitude, land.longitude, width: size.width)
                        return (land.id, hypot(at.x - point.x, at.y - point.y))
                    }
                    .min { $0.1 < $1.1 }
                    .flatMap { $0.1 < 30 ? $0.0 : nil }
                },
                mark: { spot, size in
                    if let land = Self.lands.first(where: { $0.id == spot }) {
                        Circle()
                            .strokeBorder(Color.primary, lineWidth: 1.5)
                            .frame(width: 18, height: 18)
                            .position(Self.window.point(land.latitude, land.longitude, width: size.width))
                            .allowsHitTesting(false)
                    }
                },
                anchor: { spot, size in
                    guard let land = Self.lands.first(where: { $0.id == spot }) else { return .zero }
                    let at = Self.window.point(land.latitude, land.longitude, width: size.width)
                    return CGPoint(x: at.x, y: at.y - 9)
                },
                callout: { spot in
                    guard let land = Self.lands.first(where: { $0.id == spot }), let voice = QiraatRoster.voice(land.tag) else { return DataCallout(nil, lines: []) }
                    let name = voice.fullName
                    return DataCallout(land.name, value: land.partly ? String(localized: "\(name), in places") : name, color: voice.color)
                },
                tap: open.map { open in { spot in
                    if let land = Self.lands.first(where: { $0.id == spot }) { open(.narrator(land.tag)) }
                } }
            )
            .aspectRatio(Self.window.aspect, contentMode: .fit)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)

            InkLegend {
                ForEach([Settings.Riwayah.warsh, Settings.Riwayah.qaloon, Settings.Riwayah.duri], id: \.self) { tag in
                    if let voice = QiraatRoster.voice(tag) {
                        InkKey(title: voice.fullName) {
                            if tag == Settings.Riwayah.qaloon {
                                Circle().strokeBorder(voice.color, lineWidth: 2).frame(width: 9, height: 9)
                            } else {
                                Circle().fill(voice.color).frame(width: 9, height: 9)
                            }
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityValue(Self.lands.map { land in "\(land.name): \(QiraatRoster.voice(land.tag)?.fullName ?? "")" }.joined(separator: ", "))
    }
}

private struct QiraatTodayMapInk: View, Equatable {
    let land: [WorldLand.DegreeRing]
    let width: CGFloat

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.width == rhs.width && lhs.land.count == rhs.land.count }

    var body: some View {
        Canvas { context, _ in
            let window = QiraatTodayMap.window
            let ground = window.ground(land, width: width)
            context.fill(ground, with: .color(.primary.opacity(0.1)), style: FillStyle(eoFill: true))

            // A lamp over each country, its light falling on the land alone.
            var lit = context
            lit.clip(to: ground, style: FillStyle(eoFill: true))
            for entry in QiraatTodayMap.lands {
                guard let color = QiraatRoster.voice(entry.tag)?.color else { continue }
                let at = window.point(entry.latitude, entry.longitude, width: width)
                let reach = width * (entry.partly ? 0.06 : 0.105)
                lit.fill(Path(ellipseIn: CGRect(x: at.x - reach, y: at.y - reach, width: reach * 2, height: reach * 2)),
                         with: .radialGradient(Gradient(colors: [color.opacity(0.6), color.opacity(0.28), color.opacity(0)]),
                                               center: at, startRadius: 0, endRadius: reach))
            }
            context.stroke(ground, with: .color(.primary.opacity(0.2)), lineWidth: 0.6)

            for entry in QiraatTodayMap.lands {
                guard let color = QiraatRoster.voice(entry.tag)?.color else { continue }
                let at = window.point(entry.latitude, entry.longitude, width: width)
                let dot = CGRect(x: at.x - 4, y: at.y - 4, width: 8, height: 8)
                if QiraatTodayMap.isRing(entry) {
                    context.stroke(Path(ellipseIn: dot.insetBy(dx: 1, dy: 1)), with: .color(color), lineWidth: 2)
                } else {
                    context.fill(Path(ellipseIn: dot), with: .color(color))
                }
                let name = context.fitted(entry.name, size: 8.5, weight: .semibold, color: .primary, width: width * 0.2)
                let half = name.size.width / 2
                context.draw(name.text, at: CGPoint(x: min(max(at.x, half), width - half), y: at.y + 6), anchor: .top)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - The Companions behind them

/// The thirteen Companions whose recitation reached the ten on one side, the ten on the other, a ribbon
/// for each chain that joins two.
struct QiraatCompanionRibbons: View {
    enum Spot: Hashable { case companion(Int), imam(Int) }

    struct Flow: Equatable {
        let companion: Int
        let imam: Int
    }

    /// The Companions, those behind the most of the ten first.
    static let companions: [QiraatIsnad.Companion] = {
        var behind: [(companion: QiraatIsnad.Companion, imams: Int, died: Int)] = []
        for companion in QiraatIsnad.Companion.allCases {
            let imams = QiraatIsnad.imamChains.values.filter { $0.companions.contains(companion) }.count
            if imams > 0 { behind.append((companion, imams, companion.node.diedAH ?? 0)) }
        }
        return behind.sorted { $0.imams == $1.imams ? $0.died < $1.died : $0.imams > $1.imams }.map(\.companion)
    }()

    static let flows: [Flow] = companions.enumerated().flatMap { index, companion in
        QiraatRoster.imams.compactMap { imam in
            QiraatIsnad.imamChains[imam.id]?.companions.contains(companion) == true ? Flow(companion: index, imam: imam.index) : nil
        }
    }

    static func name(_ companion: QiraatIsnad.Companion) -> String {
        AppLanguage.isArabicScript ? companion.node.arabic.removingArabicDiacriticsAndSigns : companion.short.localizedDisplay
    }

    static let height: CGFloat = 400
    /// Measured once, not on every step of a finger (2026-12-26). The imams' names are fixed for the run; the
    /// Companions' follow the marks switch, so theirs are still measured as they are drawn.
    fileprivate static let imamWidth = DataTextWidth.widest(QiraatRoster.imams.map(\.name), size: 10, weight: .semibold)

    fileprivate struct Plot: Equatable {
        let width: CGFloat
        let near: CGFloat
        let far: CGFloat
        let unit: CGFloat
        let companionTops: [CGFloat]
        let imamTops: [CGFloat]

        init(_ size: CGSize) {
            width = size.width
            near = min(DataTextWidth.widest(QiraatCompanionRibbons.companions.map(QiraatCompanionRibbons.name), size: 10, weight: .semibold) + 8, size.width * 0.34)
            far = min(QiraatCompanionRibbons.imamWidth + 8, size.width * 0.34)
            let flows = QiraatCompanionRibbons.flows
            let companions = QiraatCompanionRibbons.companions.indices.map { index in CGFloat(flows.filter { $0.companion == index }.count) }
            let imams = QiraatRoster.imams.indices.map { index in CGFloat(flows.filter { $0.imam == index }.count) }
            // Two neighbours stand at least a line of text apart, so the thin blocks at the foot keep
            // their names whole; the blocks share what height is left.
            let line: CGFloat = 13
            func gaps(_ unit: CGFloat) -> [CGFloat] {
                companions.indices.map { index in
                    let half = companions[index] * unit / 2
                    guard index + 1 < companions.count else { return max(line / 2 - half, 0) }
                    return max(line - half - companions[index + 1] * unit / 2, 6)
                }
            }
            var unit = size.height / CGFloat(max(flows.count, 1)) * 0.8
            for _ in 0..<8 { unit = (size.height - gaps(unit).reduce(0, +)) / CGFloat(max(flows.count, 1)) }
            self.unit = unit
            func tops(_ counts: [CGFloat], _ gaps: [CGFloat]) -> [CGFloat] {
                var at: CGFloat = 0
                return counts.indices.map { index in
                    defer { at += counts[index] * unit + gaps[index] }
                    return at
                }
            }
            companionTops = tops(companions, gaps(unit))
            let spare = size.height - CGFloat(flows.count) * unit
            imamTops = tops(imams, Array(repeating: spare / CGFloat(max(imams.count - 1, 1)), count: imams.count))
        }

        /// The ribbons' two ends: the Companions on the side the language starts from.
        var start: CGFloat { near + 6 }
        var end: CGFloat { width - far - 6 }
        func x(_ x: CGFloat) -> CGFloat { AppLanguage.isRightToLeft ? width - x : x }

        func count(_ spot: Spot) -> Int {
            QiraatCompanionRibbons.flows.filter { flow in
                switch spot {
                case let .companion(index): return flow.companion == index
                case let .imam(index): return flow.imam == index
                }
            }.count
        }

        func middle(_ spot: Spot) -> CGFloat {
            switch spot {
            case let .companion(index): return companionTops[index] + CGFloat(count(spot)) * unit / 2
            case let .imam(index): return imamTops[index] + CGFloat(count(spot)) * unit / 2
            }
        }

        func ribbon(_ flow: Flow) -> Path {
            let flows = QiraatCompanionRibbons.flows
            let from = companionTops[flow.companion] + CGFloat(flows.filter { $0.companion == flow.companion && $0.imam < flow.imam }.count) * unit
            let to = imamTops[flow.imam] + CGFloat(flows.filter { $0.imam == flow.imam && $0.companion < flow.companion }.count) * unit
            let a = x(start), b = x(end), middle = (a + b) / 2
            var path = Path()
            path.move(to: CGPoint(x: a, y: from))
            path.addCurve(to: CGPoint(x: b, y: to), control1: CGPoint(x: middle, y: from), control2: CGPoint(x: middle, y: to))
            path.addLine(to: CGPoint(x: b, y: to + unit - 0.6))
            path.addCurve(to: CGPoint(x: a, y: from + unit - 0.6), control1: CGPoint(x: middle, y: to + unit - 0.6), control2: CGPoint(x: middle, y: from + unit - 0.6))
            path.closeSubpath()
            return path
        }
    }

    var body: some View {
        ScrubPicture(
            ink: { size in QiraatCompanionRibbonsInk(plot: Plot(size), lit: nil).equatable() },
            find: { point, size -> Spot? in
                let plot = Plot(size)
                let x = plot.x(point.x)
                if x < size.width / 2 {
                    return Self.companions.indices.map { Spot.companion($0) }.min { abs(plot.middle($0) - point.y) < abs(plot.middle($1) - point.y) }
                }
                return QiraatRoster.imams.indices.map { Spot.imam($0) }.min { abs(plot.middle($0) - point.y) < abs(plot.middle($1) - point.y) }
            },
            mark: { spot, size in
                if let spot {
                    // The rest of the ribbons step back behind the page's own colour.
                    ZStack {
                        Rectangle().fill(Color(.secondarySystemGroupedBackground).opacity(0.82))
                        QiraatCompanionRibbonsInk(plot: Plot(size), lit: spot).equatable()
                    }
                    .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in
                let plot = Plot(size)
                return CGPoint(x: size.width / 2, y: plot.middle(spot) - 12)
            },
            callout: { spot in callout(spot) },
            tap: nil
        )
        .frame(height: Self.height)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(QiraatRoster.imams.map { imam in
            let names = Self.flows.filter { $0.imam == imam.index }.map { Self.name(Self.companions[$0.companion]) }
            return "\(imam.name): " + names.formatted(.list(type: .and))
        }.joined(separator: "; "))
    }

    private func callout(_ spot: Spot) -> DataCallout {
        switch spot {
        case let .companion(index):
            let companion = Self.companions[index]
            let count = Self.flows.filter { $0.companion == index }.count
            return DataCallout(AppLanguage.isArabicScript ? companion.node.arabic : companion.node.name.localizedDisplay, lines: [
                DataCallout.Line(value: String(localized: "Behind \(count) of the ten")),
            ] + [companion.node.detail].compactMap { $0 }.map { DataCallout.Line(value: $0) })
        case let .imam(index):
            let imam = QiraatRoster.imams[index]
            let chain = QiraatIsnad.imamChains[imam.id]
            let companions = chain?.companions.count ?? 0
            let line: String
            switch chain?.teachers.count ?? 0 {
            // Abu Jafar read to Companions themselves, and Ibn Amir's chain names one teacher.
            case 0: line = String(localized: "\(companions) Companions")
            case 1: line = String(localized: "\(companions) Companions, through 1 teacher")
            case let teachers: line = String(localized: "\(companions) Companions, through \(teachers) teachers")
            }
            return DataCallout(imam.name, lines: [DataCallout.Line(value: line)])
        }
    }
}

private struct QiraatCompanionRibbonsInk: View, Equatable {
    let plot: QiraatCompanionRibbons.Plot
    let lit: QiraatCompanionRibbons.Spot?

    var body: some View {
        Canvas { context, _ in
            let rightToLeft = AppLanguage.isRightToLeft
            let shown = QiraatCompanionRibbons.flows.filter { flow in
                switch lit {
                case nil: return true
                case let .companion(index): return flow.companion == index
                case let .imam(index): return flow.imam == index
                }
            }
            for flow in shown {
                context.fill(plot.ribbon(flow), with: .color(QiraatRoster.imams[flow.imam].color.opacity(lit == nil ? 0.38 : 0.75)))
            }
            let companions = Set(shown.map(\.companion)), imams = Set(shown.map(\.imam))
            for index in companions {
                let top = plot.companionTops[index], tall = CGFloat(plot.count(.companion(index))) * plot.unit
                let bar = CGRect(x: plot.x(plot.start) - (rightToLeft ? 0 : 4), y: top, width: 4, height: tall - 0.6)
                context.fill(Path(roundedRect: bar, cornerRadius: 1.5), with: .color(.primary.opacity(0.55)))
                let name = context.fitted(QiraatCompanionRibbons.name(QiraatCompanionRibbons.companions[index]), size: 10, weight: .semibold,
                                          color: .primary, width: plot.near - 4)
                context.draw(name.text, at: CGPoint(x: plot.x(plot.near), y: top + tall / 2), anchor: rightToLeft ? .leading : .trailing)
            }
            for index in imams {
                let imam = QiraatRoster.imams[index]
                let top = plot.imamTops[index], tall = CGFloat(plot.count(.imam(index))) * plot.unit
                let bar = CGRect(x: plot.x(plot.end) - (rightToLeft ? 4 : 0), y: top, width: 4, height: tall - 0.6)
                context.fill(Path(roundedRect: bar, cornerRadius: 1.5), with: .color(imam.color))
                let name = context.fitted(imam.name, size: 10, weight: .semibold, color: .primary, width: plot.far - 4)
                context.draw(name.text, at: CGPoint(x: plot.x(plot.width - plot.far), y: top + tall / 2), anchor: rightToLeft ? .trailing : .leading)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - The routes

/// Every route Ibn al-Jazari gathered, a line each, fanned out from him and bundled by narrator and imam.
struct QiraatRoadsFan: View {
    let accent: Color
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    struct Bundle: Equatable {
        let voice: Int
        let count: Int
        /// Degrees from the top.
        let from: Double
        let to: Double
    }

    fileprivate static let sweep = 104.0

    /// The narrators in order across the fan, a small gap between two and a wider one between imams.
    static let bundles: [Bundle] = {
        let voices = QiraatRoster.voices
        let total = voices.reduce(0) { $0 + (QiraatNashr.routes[$1.tag] ?? 0) }
        let gap = 0.7, wide = 2.6
        let gaps = Double(voices.count / 2) * gap + Double(voices.count / 2 - 1) * wide
        let each = (sweep * 2 - gaps) / Double(max(total, 1))
        var at = -sweep
        return voices.map { voice in
            let count = QiraatNashr.routes[voice.tag] ?? 0
            let bundle = Bundle(voice: voice.index, count: count, from: at, to: at + Double(count) * each)
            at = bundle.to + (voice.index.isMultiple(of: 2) ? gap : wide)
            return bundle
        }
    }()

    /// Read once (2026-12-26): one drawing asked for the app's language about 3,000 times.
    private static let mirrored = AppLanguage.isRightToLeft
    fileprivate static func side(_ degrees: Double) -> Double { mirrored ? -degrees : degrees }

    fileprivate struct Plot: Equatable {
        let base: CGPoint
        let reach: CGFloat

        init(_ size: CGSize) {
            // Room for a name at each side and above.
            reach = min(size.width / 2 - 42, (size.height - 38) / (1 + CGFloat(-cos(QiraatRoadsFan.sweep * .pi / 180))))
            base = CGPoint(x: size.width / 2, y: 20 + reach)
        }
    }

    var body: some View {
        ScrubPicture(
            ink: { size in QiraatRoadsFanInk(accent: accent, plot: Plot(size)).equatable() },
            find: { point, size -> Int? in
                let plot = Plot(size)
                let reach = hypot(point.x - plot.base.x, point.y - plot.base.y)
                guard reach > plot.reach * 0.14, reach < plot.reach + 26 else { return nil }
                var turn = YouRound.angle(of: point, from: plot.base)
                if turn > 180 { turn -= 360 }
                turn = Self.side(turn)
                guard abs(turn) < Self.sweep + 6 else { return nil }
                return Self.bundles.indices.min { distance(turn, Self.bundles[$0]) < distance(turn, Self.bundles[$1]) }
            },
            mark: { spot, size in
                if let spot {
                    let plot = Plot(size)
                    let bundle = Self.bundles[spot]
                    let ends = [Self.side(bundle.from), Self.side(bundle.to)].sorted()
                    YouRound.slice(plot.base, inner: plot.reach * 0.14, outer: plot.reach + 3, from: ends[0] - 0.4, to: ends[1] + 0.4)
                        .stroke(Color.primary, lineWidth: 1.5)
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in
                let plot = Plot(size)
                let bundle = Self.bundles[spot]
                return YouRound.point(plot.base, plot.reach * 0.62, Self.side((bundle.from + bundle.to) / 2))
            },
            callout: { spot in
                let bundle = Self.bundles[spot]
                let voice = QiraatRoster.voices[bundle.voice], imam = QiraatRoster.imams[voice.imam]
                let sum = Self.bundles.filter { QiraatRoster.voices[$0.voice].imam == voice.imam }.reduce(0) { $0 + $1.count }
                return DataCallout(nil, lines: [
                    DataCallout.Line(label: voice.name, value: String(localized: "\(bundle.count) routes"), color: voice.color),
                    DataCallout.Line(label: imam.name, value: String(localized: "\(sum) routes")),
                ])
            },
            tap: open.map { open in { open(.narrator(QiraatRoster.voices[Self.bundles[$0].voice].tag)) } }
        )
        .aspectRatio(1.68, contentMode: .fit)
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(Self.bundles.map { "\(QiraatRoster.voices[$0.voice].fullName): \($0.count)" }.joined(separator: ", "))
    }

    private func distance(_ turn: Double, _ bundle: Bundle) -> Double {
        turn < bundle.from ? bundle.from - turn : max(turn - bundle.to, 0)
    }
}

private struct QiraatRoadsFanInk: View, Equatable {
    let accent: Color
    let plot: QiraatRoadsFan.Plot

    var body: some View {
        Canvas { context, size in
            for bundle in QiraatRoadsFan.bundles {
                let color = QiraatRoster.voices[bundle.voice].color
                var lines = Path(), eyes = Path()
                let step = (bundle.to - bundle.from) / Double(max(bundle.count, 1))
                let middle = (bundle.from + bundle.to) / 2
                for road in 0..<bundle.count {
                    let turn = QiraatRoadsFan.side(bundle.from + (Double(road) + 0.5) * step)
                    // Feathers of slightly different lengths, the same at every drawing.
                    let frill = CGFloat(1 - 0.085 * Double((road * 7 + bundle.voice * 3) % 10) / 9)
                    let tip = YouRound.point(plot.base, plot.reach * frill, turn)
                    lines.move(to: YouRound.point(plot.base, plot.reach * 0.14, QiraatRoadsFan.side(middle * 0.94 + (bundle.from + Double(road) * step) * 0.06)))
                    lines.addQuadCurve(to: tip, control: YouRound.point(plot.base, plot.reach * 0.42, QiraatRoadsFan.side(middle)))
                    eyes.addEllipse(in: CGRect(x: tip.x - 0.95, y: tip.y - 0.95, width: 1.9, height: 1.9))
                }
                context.stroke(lines, with: .color(color.opacity(0.5)), lineWidth: 0.45)
                context.fill(eyes, with: .color(color))
            }
            for imam in QiraatRoster.imams {
                let own = QiraatRoadsFan.bundles.filter { QiraatRoster.voices[$0.voice].imam == imam.index }
                guard let first = own.first, let last = own.last else { continue }
                let turn = QiraatRoadsFan.side((first.from + last.to) / 2)
                let at = YouRound.point(plot.base, plot.reach + 7, turn)
                let lean = CGFloat(sin(turn * .pi / 180))
                // Beside the fan a name of two words takes two lines, so it stands clear of the feathers.
                let words = abs(lean) > 0.75 ? context.broken(imam.name) : [imam.name]
                let names = words.map { context.fitted($0, size: 9, least: 6, weight: .semibold, color: .primary, width: abs(lean) > 0.75 ? 38 : 70) }
                let half = (names.map(\.size.width).max() ?? 0) / 2
                let height = names.map(\.size.height).max() ?? 0
                let x = min(max(at.x + lean * half, half), size.width - half)
                let y = at.y - CGFloat(cos(turn * .pi / 180)) * height * CGFloat(names.count) / 2
                for (index, name) in names.enumerated() {
                    context.draw(name.text, at: CGPoint(x: x, y: y + (CGFloat(index) - CGFloat(names.count - 1) / 2) * height * 0.9), anchor: .center)
                }
            }
            let core = plot.reach * 0.1
            context.fill(Path(ellipseIn: CGRect(x: plot.base.x - core, y: plot.base.y - core, width: core * 2, height: core * 2)), with: .color(accent))
            let label = context.fitted(String(localized: "Ibn al-Jazari"), size: 10.5, weight: .bold, color: .primary, width: 150)
            context.draw(label.text, at: CGPoint(x: plot.base.x, y: plot.base.y + core + 4), anchor: .top)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - The books

/// A flower for each early book of the readings, a petal for each reader it kept.
struct QiraatBookFlowers: View {
    let accent: Color

    fileprivate static let columns = 4
    static let height: CGFloat = 232

    fileprivate static func center(_ index: Int, size: CGSize) -> CGPoint {
        let row = index / columns
        let inRow = row == 0 ? columns : QiraatNashr.books.count - columns
        let step = size.width / CGFloat(inRow == columns ? columns : inRow + 1)
        var x = (CGFloat(index % columns) + (inRow == columns ? 0.5 : 1)) * step
        if AppLanguage.isRightToLeft { x = size.width - x }
        return CGPoint(x: x, y: 38 + CGFloat(row) * size.height / 2)
    }

    var body: some View {
        ScrubPicture(
            ink: { _ in QiraatBookFlowersInk(accent: accent).equatable() },
            find: { point, size -> Int? in
                QiraatNashr.books.indices.min { a, b in
                    let first = Self.center(a, size: size), second = Self.center(b, size: size)
                    return hypot(first.x - point.x, first.y + 14 - point.y) < hypot(second.x - point.x, second.y + 14 - point.y)
                }
            },
            mark: { spot, size in
                if let spot {
                    Circle().strokeBorder(Color.primary, lineWidth: 1.5).frame(width: 76, height: 76)
                        .position(Self.center(spot, size: size))
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in
                let at = Self.center(spot, size: size)
                return CGPoint(x: at.x, y: at.y - 36)
            },
            callout: { spot in
                let book = QiraatNashr.books[spot]
                return DataCallout(book.author, lines: [
                    DataCallout.Line(value: book.note),
                    DataCallout.Line(value: String(localized: "d. \(book.died) AH").localizedDigits),
                ])
            }
        )
        .frame(height: Self.height)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(QiraatNashr.books.map { "\($0.author): \($0.note)" }.joined(separator: " "))
    }
}

private struct QiraatBookFlowersInk: View, Equatable {
    let accent: Color

    var body: some View {
        Canvas { context, size in
            for (index, book) in QiraatNashr.books.enumerated() {
                let center = QiraatBookFlowers.center(index, size: size)
                let reach: CGFloat = 34
                // Fifty petals need a thinner petal than five, and stand in two rows.
                let rows = book.readers > 30 ? 2 : 1
                let each = (book.readers + rows - 1) / rows
                for row in 0..<rows {
                    let length = reach * (row == 0 ? 1 : 0.66)
                    let width = min(length * 0.36, 2 * .pi * length * 0.62 / CGFloat(each) * 0.96)
                    for petal in 0..<each {
                        var turned = context
                        turned.translateBy(x: center.x, y: center.y)
                        turned.rotate(by: .degrees((Double(petal) + Double(row) * 0.5) * 360 / Double(each)))
                        let shape = Path(ellipseIn: CGRect(x: -width / 2, y: -length, width: width, height: length * 0.72))
                        turned.fill(shape, with: .color(accent.opacity(row == 0 ? 0.42 : 0.75)))
                        turned.stroke(shape, with: .color(accent.opacity(0.9)), lineWidth: 0.5)
                    }
                }
                let heart = reach * 0.24
                context.fill(Path(ellipseIn: CGRect(x: center.x - heart, y: center.y - heart, width: heart * 2, height: heart * 2)), with: .color(accent))
                let slot = size.width / CGFloat(QiraatBookFlowers.columns) - 6
                let name = context.fitted(book.author, size: 11, weight: .semibold, color: .primary, width: slot)
                context.draw(name.text, at: CGPoint(x: center.x, y: center.y + reach + 4), anchor: .top)
                let count = (book.atLeast ? "\(book.readers)+" : "\(book.readers)").localizedDigits
                let figure = context.fitted(count, size: 11, weight: .regular, color: .secondary, width: slot)
                context.draw(figure.text, at: CGPoint(x: center.x, y: center.y + reach + 4 + name.size.height), anchor: .top)
            }
        }
        .accessibilityHidden(true)
    }
}
#endif
