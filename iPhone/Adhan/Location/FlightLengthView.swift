#if os(iOS)
import SwiftUI
import CoreLocation

// How Long Is a Flight? (Abu, 2027-01-01: "a thing that just allows me to see how long flights are from 2 airports or
// I can even just give u one airport and u tell me that which is closest and that which is farthest adding diagrams").
// One card holds the two ends, the card Flight Mode itself wears. With both ends chosen the page is that flight; with
// only the first it is the world from there, near and far. Everything is worked out on the phone from the bundled list,
// the way Flight Mode works out an arrival (`FlightPlan.gateToGate`), and the page says that it is an estimate.

// MARK: - From one airport

/// The airports round one place, by how far each is.
struct FlightReach {
    struct Stop: Identifiable {
        let airport: Airport
        let meters: Double
        var id: String { airport.code }
        var time: TimeInterval { FlightPlan.gateToGate(over: meters) }
        var coordinate: FlightCoordinate { FlightCoordinate(latitude: airport.latitude, longitude: airport.longitude) }
    }

    let from: FlightPlace
    /// Every airport there is to fly to, the closest first.
    let stops: [Stop]

    var closest: [Stop] { Array(stops.prefix(5)) }
    /// The farthest first.
    var farthest: [Stop] { Array(stops.suffix(5).reversed()) }

    /// `small`: the small airports too, which few airlines fly to.
    static func from(_ place: FlightPlace, small: Bool) -> FlightReach {
        let stops = Airports.all.filter { $0.code != place.code && (small || $0.size == "L") }.map { airport in
            Stop(airport: airport, meters: FlightGeometry.distance(from: place.coordinate, to: FlightCoordinate(latitude: airport.latitude, longitude: airport.longitude)))
        }
        return FlightReach(from: place, stops: stops.sorted { $0.meters < $1.meters })
    }
}

// MARK: - The map

/// The Earth laid flat round one airport: every place stands at its true distance and direction from the middle, so a
/// ring is so many hours of flying and a straight line from the middle is the way a plane goes. Whole, its rim is the
/// far side of the Earth; `span` brings the rim in, for the airports close by.
struct FlightReachProjection {
    private let toward: SIMD3<Float>, east: SIMD3<Float>, north: SIMD3<Float>
    private let middle: FlightCoordinate
    /// Metres from the middle to the rim.
    let span: Double
    /// Half the way round the Earth.
    static let farSide = Double.pi * FlightGeometry.earthRadius

    init(middle: FlightCoordinate, span: Double) {
        let view = FlightGlobeView(center: middle)
        (toward, east, north, self.middle, self.span) = (view.toward, view.east, view.north, middle, span)
    }

    /// How far out (1 is the far side of the Earth) and which way, in radians anticlockwise from east.
    private func polar(_ unit: SIMD3<Float>) -> (out: CGFloat, turn: CGFloat) {
        // From both the sine and the cosine: near the middle the cosine alone moves in steps of miles.
        let depth = Double((unit * toward).sum()), x = Double((unit * east).sum()), y = Double((unit * north).sum())
        return (CGFloat(atan2((x * x + y * y).squareRoot(), depth) / .pi), CGFloat(atan2(y, x)))
    }

    func point(_ place: FlightCoordinate, in disc: CGRect) -> CGPoint { point(polar(WorldLand.unit(place)), in: disc) }

    private func point(_ polar: (out: CGFloat, turn: CGFloat), in disc: CGRect) -> CGPoint {
        let radius = polar.out * CGFloat(Self.farSide / span) * disc.width / 2
        return CGPoint(x: disc.midX + cos(polar.turn) * radius, y: disc.midY - sin(polar.turn) * radius)
    }

    /// How far from the middle of the disc a distance reaches.
    func radius(_ meters: Double, in disc: CGRect) -> CGFloat { CGFloat(meters / span) * disc.width / 2 }

    /// The land as one path, its lakes left out of it, and the coast alone (the map's own edges at 180° and at the
    /// pole are no coast).
    func land(_ rings: [WorldLand.DegreeRing], in disc: CGRect) -> (ground: Path, coast: Path) {
        var ground = Path(), coast = Path()
        for ring in rings {
            var outline: [CGPoint] = [], turned: CGFloat = 0
            var before = ring.points[ring.points.count - 1], last = polar(WorldLand.unit(latitude: Double(before.y), longitude: Double(before.x)))
            var drawing = false
            for next in ring.points {
                let here = polar(WorldLand.unit(latitude: Double(next.y), longitude: Double(next.x)))
                var step = here.turn - last.turn
                if step > .pi { step -= 2 * .pi } else if step < -.pi { step += 2 * .pi }
                turned += step
                // Near the rim a short way on the Earth is a long way round it.
                let pieces = last.out > 0.6 ? max(1, Int(abs(step) / 0.06)) : 1
                let isEdge = (abs(before.x) > 179.98 && abs(next.x) > 179.98) || (before.y < -89.9 || next.y < -89.9)
                if !drawing || isEdge { coast.move(to: point(last, in: disc)) }
                for piece in 1...pieces {
                    let t = CGFloat(piece) / CGFloat(pieces)
                    let at = point((last.out + (here.out - last.out) * t, last.turn + step * t), in: disc)
                    outline.append(at)
                    if isEdge { coast.move(to: at) } else { coast.addLine(to: at) }
                }
                (before, last, drawing) = (next, here, true)
            }
            ground.addLines(outline)
            ground.closeSubpath()
            // A land the far side of the Earth is in runs out to the rim, not in to the middle.
            if abs(turned) > .pi, !Self.holds(ring.points, middle) {
                let radius = CGFloat(Self.farSide / span) * disc.width / 2
                ground.addEllipse(in: CGRect(x: disc.midX - radius, y: disc.midY - radius, width: radius * 2, height: radius * 2))
            }
        }
        return (ground, coast)
    }

    private static func holds(_ ring: [SIMD2<Float>], _ place: FlightCoordinate) -> Bool {
        let x = Float(place.longitude), y = Float(place.latitude)
        var inside = false, before = ring[ring.count - 1]
        for next in ring {
            if (next.y > y) != (before.y > y), x < (before.x - next.x) * (y - next.y) / (before.y - next.y) + next.x { inside.toggle() }
            before = next
        }
        return inside
    }
}

/// The map's still part: the sea, the land, the rings and every airport as a speck. Equal to itself while the airport
/// in the middle is the same, so a finger over it draws nothing again.
struct FlightReachInk: View, Equatable {
    struct Ring: Equatable {
        let meters: Double
        let label: String
    }

    let middle: FlightCoordinate
    let span: Double
    let rings: [Ring]
    let airports: [FlightCoordinate]
    /// The ones the list under the map names, by their letters.
    let named: [FlightReach.Stop]
    let land: [WorldLand.DegreeRing]

    static func == (a: Self, b: Self) -> Bool {
        a.middle == b.middle && a.span == b.span && a.rings == b.rings && a.airports.count == b.airports.count
            && a.named.map(\.id) == b.named.map(\.id) && a.land.count == b.land.count
    }

    static func disc(in size: CGSize) -> CGRect {
        let side = min(size.width, size.height) - 4
        return CGRect(x: (size.width - side) / 2, y: (size.height - side) / 2, width: side, height: side)
    }

    private static let mark = Color(red: 1, green: 0.78, blue: 0.36)

    /// Where each airport's letters go: beside, under or over its mark, whichever keeps them inside the disc and clear
    /// of the other marks and letters. With no room they are left out, and the list under the map still has them.
    static func codeSpots(_ codes: [(at: CGPoint, width: CGFloat)], marks: [CGPoint], in disc: CGRect) -> [CGRect?] {
        let blocked = marks.map { CGRect(x: $0.x - 5, y: $0.y - 5, width: 10, height: 10) }, tall: CGFloat = 13
        var taken: [CGRect] = []
        return codes.map { code in
            let (at, wide) = code, side = wide / 2 + 8, high = tall / 2 + 6
            let steps: [(CGFloat, CGFloat)] = [(side, 0), (-side, 0), (0, high), (0, -high), (side, high), (-side, high), (side, -high), (-side, -high)]
            let spot = steps.lazy.map { CGRect(x: at.x + $0.0 - wide / 2, y: at.y + $0.1 - tall / 2, width: wide, height: tall) }.first { spot in
                let farthest = [CGPoint(x: spot.minX, y: spot.minY), CGPoint(x: spot.maxX, y: spot.minY), CGPoint(x: spot.minX, y: spot.maxY), CGPoint(x: spot.maxX, y: spot.maxY)]
                    .map { hypot($0.x - disc.midX, $0.y - disc.midY) }.max() ?? 0
                return farthest < disc.width / 2 - 3 && !blocked.contains { $0.intersects(spot) } && !taken.contains { $0.insetBy(dx: -4, dy: -1).intersects(spot) }
            }
            if let spot { taken.append(spot) }
            return spot
        }
    }

    /// Closer in than this the coast the app carries is a few straight lines, which would put a harbour inland.
    static let closestLand = 600_000.0

    var body: some View {
        Canvas { context, size in
            let disc = Self.disc(in: size), rim = Path(ellipseIn: disc), map = FlightReachProjection(middle: middle, span: span)
            context.fill(rim, with: .radialGradient(
                Gradient(colors: [Color(red: 0.16, green: 0.40, blue: 0.68), Color(red: 0.06, green: 0.19, blue: 0.43), Color(red: 0.03, green: 0.10, blue: 0.28)]),
                center: CGPoint(x: disc.midX, y: disc.midY), startRadius: 0, endRadius: disc.width / 2))
            var inside = context
            inside.clip(to: rim)
            if span >= Self.closestLand {
                let (ground, coast) = map.land(land, in: disc)
                inside.fill(ground, with: .color(Color(red: 0.30, green: 0.54, blue: 0.44)), style: FillStyle(eoFill: true))
                inside.stroke(coast, with: .color(Color(red: 0.80, green: 0.95, blue: 0.82).opacity(0.45)), lineWidth: 0.5)
            } else {
                // No land to tell the way by: the four directions, as on a compass.
                for turn in stride(from: 0.0, to: 2 * .pi, by: .pi / 2) {
                    let out = disc.width / 2, way = CGPoint(x: sin(turn), y: -cos(turn))
                    var tick = Path()
                    tick.move(to: CGPoint(x: disc.midX + way.x * out, y: disc.midY + way.y * out))
                    tick.addLine(to: CGPoint(x: disc.midX + way.x * (out - 7), y: disc.midY + way.y * (out - 7)))
                    inside.stroke(tick, with: .color(.white.opacity(0.7)), lineWidth: 2)
                }
                inside.draw(Text("N", comment: "North, on a map").font(.system(size: 13, weight: .heavy, design: .rounded)).foregroundColor(.white),
                            at: CGPoint(x: disc.midX, y: disc.minY + 17))
            }

            var specks = Path()
            for airport in airports {
                let at = map.point(airport, in: disc)
                specks.addEllipse(in: CGRect(x: at.x - 0.8, y: at.y - 0.8, width: 1.6, height: 1.6))
            }
            inside.fill(specks, with: .color(.white.opacity(0.6)))

            // The rings, each with its number at its foot.
            var words = context
            words.addFilter(.shadow(color: .black.opacity(0.75), radius: 2))
            for ring in rings {
                let out = map.radius(ring.meters, in: disc)
                guard out > 14, out < disc.width / 2 - 2 else { continue }
                inside.stroke(Path(ellipseIn: CGRect(x: disc.midX - out, y: disc.midY - out, width: out * 2, height: out * 2)),
                              with: .color(.white.opacity(0.55)), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                words.draw(Text(verbatim: ring.label).font(.system(size: 10.5, weight: .bold, design: .rounded)).foregroundColor(.white),
                           at: CGPoint(x: disc.midX, y: disc.midY + out - 8))
            }

            // The way to each one named, which is a straight line on this map, and its letters.
            let middle = CGPoint(x: disc.midX, y: disc.midY), marks = named.map { map.point($0.coordinate, in: disc) }
            for mark in marks {
                var way = Path()
                way.move(to: middle)
                way.addLine(to: mark)
                inside.stroke(way, with: .color(Self.mark.opacity(0.75)), lineWidth: 1)
            }
            for mark in marks {
                let dot = Path(ellipseIn: CGRect(x: mark.x - 3.5, y: mark.y - 3.5, width: 7, height: 7))
                context.fill(dot, with: .color(Self.mark))
                context.stroke(dot, with: .color(Color(red: 0.03, green: 0.10, blue: 0.28)), lineWidth: 1)
            }
            let letters = named.map { context.resolve(Text(verbatim: $0.airport.code).font(.system(size: 11, weight: .heavy, design: .rounded)).foregroundColor(.white)) }
            let spots = Self.codeSpots(zip(marks, letters).map { ($0, $1.measure(in: size).width) }, marks: marks + [middle], in: disc)
            for (letter, spot) in zip(letters, spots) {
                if let spot { words.draw(letter, at: CGPoint(x: spot.midX, y: spot.midY)) }
            }

            context.fill(Path(ellipseIn: CGRect(x: middle.x - 5, y: middle.y - 5, width: 10, height: 10)), with: .color(.white))
            context.fill(Path(ellipseIn: CGRect(x: middle.x - 3, y: middle.y - 3, width: 6, height: 6)), with: .color(Color(red: 0.03, green: 0.10, blue: 0.28)))
            context.stroke(rim, with: .color(.white.opacity(0.35)), lineWidth: 1)
        }
        // A map never mirrors.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// The map under a finger: over an airport, its name, how long the flight is and how far; a tap chooses it.
private struct FlightReachMap: View {
    let reach: FlightReach
    /// Only as far as the closest ones, or the whole Earth.
    let near: Bool
    let choose: (Airport) -> Void

    @MainActor private static var kept: [WorldLand.DegreeRing] = []
    @State private var land = FlightReachMap.kept

    private var named: [FlightReach.Stop] { near ? reach.closest : reach.farthest }

    private var span: Double {
        near ? max((reach.closest.last?.meters ?? 100_000) * 1.18, 20_000) : FlightReachProjection.farSide
    }

    /// Hours of flying on the whole Earth; close by, where every flight is under an hour or two, round distances.
    private var rings: [FlightReachInk.Ring] {
        guard near else {
            return [5, 10, 15, 20].map { hours in
                .init(meters: FlightPlan.distance(gateToGate: hours * 3600), label: FlightFormat.duration(hours * 3600))
            }
        }
        let unit: UnitLength = Locale.current.measurementSystem == .metric ? .kilometers : .miles
        let reach = Measurement(value: span, unit: UnitLength.meters).converted(to: unit).value
        let step = [5.0, 10, 20, 25, 50, 100, 200, 250, 500, 1_000, 2_000].first { reach / $0 < 3.6 } ?? 2_500
        return (1...3).map { count in
            let value = Measurement(value: step * Double(count), unit: unit)
            return .init(meters: value.converted(to: .meters).value, label: FlightFormat.distance(value.converted(to: .meters).value))
        }
    }

    var body: some View {
        HeightFromWidth(height: { min($0, 380) }) {
            FlightReachInk(middle: reach.from.coordinate, span: span, rings: rings, airports: reach.stops.map(\.coordinate), named: named, land: land)
                .equatable()
                .overlay {
                    GeometryReader { geometry in
                        let disc = FlightReachInk.disc(in: geometry.size), map = FlightReachProjection(middle: reach.from.coordinate, span: span)
                        PictureScrub<String>(find: { finger in
                            guard hypot(finger.x - disc.midX, finger.y - disc.midY) <= disc.width / 2 else { return nil }
                            func spot(_ stop: FlightReach.Stop) -> PictureSpot<String> {
                                let at = map.point(stop.coordinate, in: disc)
                                return PictureSpot(id: stop.id, frame: CGRect(x: at.x - 4, y: at.y - 4, width: 8, height: 8), corner: 4)
                            }
                            // The ones named are easier to take hold of than the specks round them.
                            return nearestSpot(named.map(spot), to: finger, reach: 14) ?? nearestSpot(reach.stops.map(spot), to: finger, reach: 18)
                        }, callout: { code in
                            reach.stops.first { $0.id == code }.map { stop in
                                DataCallout("\(stop.airport.displayCity) (\(stop.id))",
                                            lines: [.init(value: FlightFormat.duration(stop.time)), .init(value: FlightFormat.distance(stop.meters))])
                            }
                        }, tap: { code in
                            if let airport = Airports.airport(code: code) { choose(airport) }
                        })
                    }
                }
        }
        .accessibilityHidden(true)
        .task {
            guard land.isEmpty else { return }
            if Self.kept.isEmpty { Self.kept = await Task.detached(priority: .userInitiated) { WorldLand.degreeRings() }.value }
            land = Self.kept
        }
    }
}

// MARK: - The page

struct FlightLengthView: View {
    static var title: String { String(localized: "How Long Is a Flight?") }

    private enum End: Hashable { case from, to }

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @State private var from: FlightPlace?
    @State private var to: FlightPlace?
    @State private var door: End?
    @State private var reach: FlightReach?
    @State private var includesSmall = false
    /// The sky of the hour, read once.
    @State private var period: String?

    /// How far the two ends are from each other, nil until both are chosen.
    private var meters: Double? {
        guard let from, let to else { return nil }
        return FlightGeometry.distance(from: from.coordinate, to: to.coordinate)
    }

    var body: some View {
        List {
            Group {
                Section {
                    FlightPass(origin: from, destination: to, length: meters.map(FlightPlan.gateToGate), distance: meters,
                               period: period, title: String(localized: "Flight Time"),
                               pickOrigin: { open(.from) }, pickDestination: { open(.to) }) {
                        Text(line.localizedDigits)
                            .font(.subheadline.weight(.semibold))
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                if let from, let to, let meters {
                    flightSections(from: from, to: to, meters: meters)
                } else if let reach {
                    reachSections(reach)
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(Self.title)
        .pushDestination(item: $door) { door in
            switch door {
            case .from:
                AirportPickerView(title: String(localized: "Departure Airport"), showsNearby: true, selection: $from)
            case .to:
                AirportPickerView(title: String(localized: "Arrival Airport"), showsNearby: false, allowsNone: true,
                                  why: String(localized: "Without one, you see the closest and the farthest airports from where you leave."),
                                  selection: $to)
            }
        }
        .onAppear(perform: begin)
        .onChange(of: from) { place in look(from: place, small: includesSmall) }
        .onChange(of: includesSmall) { small in look(from: from, small: small) }
    }

    private func open(_ end: End) {
        guard door == nil else { return }
        settings.hapticFeedback()
        door = end
    }

    private func look(from place: FlightPlace?, small: Bool) {
        reach = place.map { FlightReach.from($0, small: small) }
    }

    /// From the flight that is on, or from the airport the phone is nearest to.
    private func begin() {
        if period == nil { period = settings.skyPeriodName(at: Date()) }
        guard from == nil else { return }
        let plan = FlightMode.shared.plan
        from = plan?.origin ?? FlightMode.shared.lastKnownPlace()
        to = plan?.destination
        #if DEBUG
        // `-flightLengthFrom LAX`, `-flightLengthTo JED`: the two ends, for a simulator nobody can tap.
        let defaults = UserDefaults.standard
        if let code = defaults.string(forKey: "flightLengthFrom") { from = Airports.airport(code: code)?.place }
        if let code = defaults.string(forKey: "flightLengthTo") { to = Airports.airport(code: code)?.place }
        #endif
    }

    /// Under the card's tear line: how much of it is in the air, or what to do next.
    private var line: String {
        guard from != nil else { return String(localized: "Choose where you leave from.") }
        guard let meters else { return String(localized: "Choose where you land, or see how far you can go.") }
        guard meters > 0 else { return String(localized: "The two airports are the same.") }
        return String(localized: "\(FlightFormat.duration(FlightPlan.airTime(over: meters))) in the air, and the rest at the two airports")
    }

    /// What every time on the page rests on.
    private var basis: Text {
        let speed = Measurement(value: FlightPlan.cruise * 3.6, unit: UnitSpeed.kilometersPerHour)
            .formatted(.measurement(width: .abbreviated, usage: .general, numberFormatStyle: .number.precision(.fractionLength(0))))
        return Text(String(localized: "Every time here is an estimate, gate to gate: the shortest way over the Earth at \(speed), with 12 minutes for the climb and the descent and 23 at the two airports. The wind can add or take an hour on a long flight, and not every pair has a flight without a stop.").localizedDigits)
    }

    // MARK: One airport

    @ViewBuilder
    private func reachSections(_ reach: FlightReach) -> some View {
        let city = reach.from.spokenCity.cityDisplay
        Section(header: Text("CLOSEST")) {
            DataChartBlock(title: String(localized: "The Closest Airports to \(city)"), note: String(localized: "Each one at its true distance and direction, with north at the top.")) {
                FlightReachMap(reach: reach, near: true, choose: choose)
            }
            ForEach(reach.closest) { row($0) }
        }

        Section(header: Text("FARTHEST")) {
            DataChartBlock(title: String(localized: "The Whole World From \(city)"),
                           note: String(localized: "A ring is how long it takes to fly there, and the rim is the far side of the Earth. Slide a finger over the map for any airport, and tap to choose it.")) {
                FlightReachMap(reach: reach, near: false, choose: choose)
            }
            ForEach(reach.farthest) { row($0) }
        }

        Section(footer: basis) {
            SettingsToggle(String(localized: "Include Small Airports"), caption: String(localized: "Airfields that few airlines fly to"), isOn: $includesSmall)
        }
    }

    private func choose(_ airport: Airport) {
        withAnimation { to = airport.place }
    }

    private func row(_ stop: FlightReach.Stop) -> some View {
        Button {
            settings.hapticFeedback()
            choose(stop.airport)
        } label: {
            AirportRow(airport: stop.airport, isChosen: false, time: FlightFormat.duration(stop.time), distance: FlightFormat.distance(stop.meters))
        }
        .buttonStyle(.plain)
    }

    // MARK: Two airports

    @ViewBuilder
    private func flightSections(from: FlightPlace, to: FlightPlace, meters: Double) -> some View {
        Section(header: Text("THE WAY THERE")) {
            DataChartBlock(title: String(localized: "The Shortest Way Over the Earth"), note: String(localized: "On a flat map the line would bend. On the round Earth it is the straight way.")) {
                FlightGlobe(scene: scene(from: from, to: to))
                    .equatable()
                    .frame(maxWidth: 280, maxHeight: 280)
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: .infinity)
            }
        }

        Section(header: Text("THE CLOCKS")) {
            SettingsRowLabel(title: String(localized: "Time Difference"), systemImage: "clock.fill", tint: SettingsTint.prayer, value: clocks(from: from, to: to))
            let noon = noonFlight(from: from, to: to, length: FlightPlan.gateToGate(over: meters))
            SettingsRowLabel(title: String(localized: "Leave at \(noon.leaves)"), systemImage: "airplane.departure",
                             subtitle: String(localized: "On the clock in \(from.spokenCity.cityDisplay)"), tint: SettingsTint.prayer)
            SettingsRowLabel(title: noon.lands, systemImage: "airplane.arrival",
                             subtitle: String(localized: "On the clock in \(to.spokenCity.cityDisplay)"), tint: SettingsTint.prayer)
        }

        if let reach, reach.from == from, let near = reach.closest.first, let far = reach.farthest.first {
            Section(header: Text("BESIDE OTHER FLIGHTS"), footer: basis) {
                DataChartBlock(title: String(localized: "From \(from.spokenCity.cityDisplay)")) {
                    DataRowChart(bars: [bar("near", String(localized: "Closest: \(near.airport.displayCity)"), near.meters),
                                        bar("this", String(localized: "This flight"), meters),
                                        bar("far", String(localized: "Farthest: \(far.airport.displayCity)"), far.meters)],
                                 figure: { FlightFormat.duration($0.value) })
                }
            }
        }
    }

    private func bar(_ id: String, _ label: String, _ meters: Double) -> DataBar {
        let time = FlightPlan.gateToGate(over: meters)
        return DataBar(id: id, label: label, value: time, spoken: "\(FlightFormat.duration(time)), \(FlightFormat.distance(meters))")
    }

    private func scene(from: FlightPlace, to: FlightPlace) -> FlightGlobeScene {
        func letters(_ place: FlightPlace) -> String { place.isAirport ? place.code : place.spokenCity.cityDisplay }
        let middle = FlightGeometry.interpolate(from: from.coordinate, to: to.coordinate, fraction: 0.5)
        return FlightGlobeScene(
            center: middle, course: nil,
            origin: from.coordinate, originLabel: letters(from), destination: to.coordinate, destinationLabel: letters(to),
            flown: (0...60).map { FlightGeometry.interpolate(from: from.coordinate, to: to.coordinate, fraction: Double($0) / 60) },
            // Both ends in daylight: this is the way there, not what the sky is like now.
            sun: middle)
    }

    private func clocks(from: FlightPlace, to: FlightPlace) -> String {
        let now = Date(), ahead = to.timeZone.secondsFromGMT(for: now) - from.timeZone.secondsFromGMT(for: now)
        guard ahead != 0 else { return String(localized: "The same") }
        let apart = FlightFormat.duration(TimeInterval(abs(ahead)))
        return ahead > 0 ? String(localized: "\(apart) ahead") : String(localized: "\(apart) behind")
    }

    /// A flight that leaves at noon: what both clocks say, and on which day.
    private func noonFlight(from: FlightPlace, to: FlightPlace, length: TimeInterval) -> (leaves: String, lands: String) {
        var here = Calendar(identifier: .gregorian), there = here
        here.timeZone = from.timeZone
        there.timeZone = to.timeZone
        let noon = here.date(bySettingHour: 12, minute: 0, second: 0, of: Date()) ?? Date(), landing = noon.addingTimeInterval(length)
        func day(_ date: Date, _ calendar: Calendar) -> Date {
            var flat = Calendar(identifier: .gregorian)
            flat.timeZone = TimeZone(identifier: "UTC") ?? .current
            return flat.date(from: calendar.dateComponents([.year, .month, .day], from: date)) ?? date
        }
        let days = Int((day(landing, there).timeIntervalSince(day(noon, here)) / 86_400).rounded())
        let time = FlightFormat.time(landing, in: to.timeZone)
        let lands: String
        switch days {
        case ..<0: lands = String(localized: "Land at \(time) the day before")
        case 0: lands = String(localized: "Land at \(time) the same day")
        case 1: lands = String(localized: "Land at \(time) the next day")
        default: lands = String(localized: "Land at \(time) two days later")
        }
        return (FlightFormat.time(noon, in: from.timeZone), lands)
    }
}
#endif
