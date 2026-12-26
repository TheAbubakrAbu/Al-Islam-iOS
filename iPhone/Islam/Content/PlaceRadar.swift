#if os(iOS)
import SwiftUI
import CoreLocation

// "Around You", behind the round button on both locators' panel (Abu, 2026-12-16: "artwork graphics
// diagrams charts ... then tools"): the matches on a radar by their true direction and distance, the
// nearest as bars, and for a masjid the walk there counted in steps. The map stays the first layer.

/// One match as the radar needs it.
struct RadarPlace: Identifiable {
    let id: ObjectIdentifier
    let name: String
    /// "Restaurant", where MapKit says.
    let kind: String?
    let meters: Double
    /// Degrees clockwise from true north.
    let bearing: Double

    init(id: ObjectIdentifier, name: String, kind: String?, at place: CLLocationCoordinate2D, from origin: CLLocation) {
        self.id = id
        self.name = name
        self.kind = kind
        meters = origin.distance(from: CLLocation(latitude: place.latitude, longitude: place.longitude))
        bearing = Self.bearing(from: origin.coordinate, to: place)
    }

    /// The way to set out along the shortest line between two places on the globe.
    static func bearing(from start: CLLocationCoordinate2D, to end: CLLocationCoordinate2D) -> Double {
        let radians = Double.pi / 180, one = start.latitude * radians, two = end.latitude * radians, across = (end.longitude - start.longitude) * radians
        let degrees = atan2(sin(across) * cos(two), cos(one) * sin(two) - sin(one) * cos(two) * cos(across)) / radians
        return degrees < 0 ? degrees + 360 : degrees
    }

    /// Steps along a straight line, at about three quarters of a metre each, to the nearest ten.
    var steps: Int { max(Int((meters / 0.75 / 10).rounded()) * 10, 10) }
    /// Minutes on foot at five kilometres an hour.
    var minutes: Int { max(Int((meters / 5_000 * 60).rounded()), 1) }
}

struct PlaceRadarView: View {
    let places: [RadarPlace]
    /// The masjid locator's: the walk and the Qiblah.
    let isMasjid: Bool
    let qibla: Double?
    let distanceText: (Double) -> String
    /// A round number of the reader's own unit, in metres: what one ring of the radar stands for.
    let unit: Double
    let pick: (ObjectIdentifier) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var chosen: ObjectIdentifier?

    private var picked: RadarPlace { places.first { $0.id == chosen } ?? places.min { $0.meters < $1.meters } ?? places[0] }

    var body: some View {
        SheetNavigationContainer {
            List {
                Group {
                    Section {
                        DataChartBlock(title: String(localized: "Every match, where it really is from here"), note: nil) {
                            VStack(alignment: .leading, spacing: 12) {
                                Radar(places: places, chosen: picked.id, qibla: qibla, distanceText: distanceText, unit: unit) { chosen = $0 }
                                HStack(alignment: .center, spacing: 12) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(picked.name).font(.headline).fixedSize(horizontal: false, vertical: true)
                                        Text([picked.kind, distanceText(picked.meters)].compactMap { $0 }.joined(separator: JoinSeparator.dot))
                                            .font(.subheadline).foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 8)
                                    Button {
                                        Settings.shared.hapticFeedback()
                                        pick(picked.id)
                                        dismiss()
                                    } label: {
                                        Label("Show on the Map", systemImage: "map").labelStyle(.iconOnly).font(.title3)
                                    }
                                    .buttonStyle(.borderless)
                                }
                            }
                        }
                    } header: {
                        ResourceSectionHeader(String(localized: "AROUND YOU"), icon: "scope")
                    }
                    if isMasjid {
                        Section {
                            DataChartBlock(title: String(localized: "The walk to it, in footsteps"), note: nil) { WalkThere(place: picked) }
                        } header: {
                            ResourceSectionHeader(String(localized: "ON FOOT"), icon: "figure.walk")
                        }
                    }
                    Section {
                        DataChartBlock(title: String(localized: "The nearest, in a straight line"), note: nil) {
                            DataRowChart(bars: nearest, figure: { distanceText($0.value) }, labelLimit: 170) { bar in
                                withAnimation(.easeInOut(duration: 0.2)) { chosen = places.first { $0.name + "\($0.meters)" == bar.id }?.id }
                            }
                        }
                    } header: {
                        ResourceSectionHeader(String(localized: "HOW FAR"), icon: "ruler")
                    }
                }
                .themedListRowBackground()
            }
            .applyConditionalListStyle(disableNowPlayingInset: true)
            .islamPageBar()
            .navigationTitle(String(localized: "Around You"))
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
            .accentWashedBackground()
        }
    }

    private var nearest: [DataBar] {
        places.sorted { $0.meters < $1.meters }.prefix(10).map { place in
            DataBar(id: place.name + "\(place.meters)", label: place.name, value: place.meters, spoken: distanceText(place.meters))
        }
    }
}

// MARK: - The radar

/// North at the top, the reader in the middle, and a ring at each round distance. Distance is drawn by its
/// square root, so a street away and a city away both have room.
private struct Radar: View {
    let places: [RadarPlace]
    let chosen: ObjectIdentifier
    let qibla: Double?
    let distanceText: (Double) -> String
    let unit: Double
    let reach: (ObjectIdentifier) -> Void

    @Environment(\.appearance) private var appearance

    var body: some View {
        let farthest = max(places.map(\.meters).max() ?? unit, unit * 0.5)
        let rings = [0.25, 0.5, 1, 2, 5, 10, 20, 50, 100, 200].map { $0 * unit }
        let edge = rings.first { $0 >= farthest } ?? farthest
        let shown = Array(rings.filter { $0 <= edge && $0 >= edge * 0.04 }.suffix(4))
        GeometryReader { geometry in
            let center = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)
            let outer = min(geometry.size.width, geometry.size.height) / 2 - 22
            let spot = { (place: RadarPlace) -> CGPoint in YouRound.point(center, outer * CGFloat((place.meters / edge).squareRoot()), place.bearing) }
            ZStack {
                Canvas { context, _ in
                    for ring in shown {
                        let radius = outer * CGFloat((ring / edge).squareRoot())
                        let circle = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                        context.fill(circle, with: .color(appearance.accent.opacity(0.07)))
                        context.stroke(circle, with: .color(appearance.accent.opacity(0.4)), lineWidth: 1)
                    }
                    var cross = Path()
                    for degrees in stride(from: 0.0, to: 360, by: 90) {
                        cross.move(to: center)
                        cross.addLine(to: YouRound.point(center, outer, degrees))
                    }
                    context.stroke(cross, with: .color(appearance.accent.opacity(0.2)), lineWidth: 1)
                    if let picked = places.first(where: { $0.id == chosen }) {
                        var line = Path()
                        line.move(to: center)
                        line.addLine(to: spot(picked))
                        context.stroke(line, with: .color(.primary), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                    }
                    for place in places.sorted(by: { $0.meters > $1.meters }) {
                        let at = spot(place), lit = place.id == chosen, size: CGFloat = lit ? 15 : 10
                        let dot = Path(ellipseIn: CGRect(x: at.x - size / 2, y: at.y - size / 2, width: size, height: size))
                        context.fill(dot, with: .color(appearance.accent))
                        context.stroke(dot, with: .color(lit ? .primary : Color(UIColor.systemBackground)), lineWidth: lit ? 2 : 1.2)
                    }
                    let here = CGRect(x: center.x - 7, y: center.y - 7, width: 14, height: 14)
                    context.fill(Path(ellipseIn: here), with: .color(DataPalette.categorical(0)))
                    context.stroke(Path(ellipseIn: here), with: .color(.white), lineWidth: 2)
                    for ring in shown {
                        let radius = outer * CGFloat((ring / edge).squareRoot())
                        let label = context.resolve(Text(distanceText(ring)).font(.system(size: 10, weight: .semibold)).foregroundColor(.secondary))
                        let size = label.measure(in: CGSize(width: 80, height: 20)), at = YouRound.point(center, radius, 180)
                        context.fill(Path(roundedRect: CGRect(x: at.x - size.width / 2 - 4, y: at.y - size.height / 2 - 1, width: size.width + 8, height: size.height + 2), cornerRadius: 7), with: .color(Color(UIColor.secondarySystemBackground)))
                        context.draw(label, at: at)
                    }
                }
                ForEach(Array([String(localized: "N", comment: "North"), String(localized: "E", comment: "East"), "", String(localized: "W", comment: "West")].enumerated()), id: \.offset) { index, letter in
                    Text(letter).font(.system(size: 13, weight: .bold)).foregroundStyle(index == 0 ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                        .position(YouRound.point(center, outer + 12, Double(index) * 90))
                }
                if let qibla {
                    Image(systemName: "location.north.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(DataPalette.categorical(3))
                        .rotationEffect(.degrees(qibla))
                        .position(YouRound.point(center, outer + 1, qibla))
                }
                PictureScrub<ObjectIdentifier>(find: { point in
                    nearestSpot(places.map { place in
                        let at = spot(place)
                        return PictureSpot(id: place.id, frame: CGRect(x: at.x - 6, y: at.y - 6, width: 12, height: 12), corner: 6)
                    }, to: point, reach: 60)
                }, callout: { _ in nil }, tap: reach, reached: reach, ringed: false)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 440)
        .frame(maxWidth: .infinity)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "\(places.count) matches found"))
        if qibla != nil {
            FlowLegend(names: [(String(localized: "The Qiblah"), DataPalette.categorical(3)), (String(localized: "radar.you", defaultValue: "You"), DataPalette.categorical(0))])
        }
    }
}

// MARK: - The walk

/// The way to the chosen masjid as a winding trail of footprints, with the steps it comes to.
private struct WalkThere: View {
    let place: RadarPlace
    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var direction

    /// Steps to each print: 100, or more where that would crowd the trail.
    private var each: Int { [100, 200, 500, 1_000, 2_000, 5_000, 10_000, 50_000].first { place.steps / $0 <= 46 } ?? 100_000 }

    var body: some View {
        let count = max(place.steps / each, 1)
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { geometry in
                let size = geometry.size
                let at = { (turn: Double) -> CGPoint in
                    let x = 30 + (size.width - 64) * CGFloat(turn), y = size.height / 2 + sin(turn * 2 * .pi) * size.height * 0.28
                    return CGPoint(x: direction == .rightToLeft ? size.width - x : x, y: y)
                }
                ZStack {
                    Canvas { context, _ in
                        for index in 0 ..< count {
                            let turn = (Double(index) + 0.5) / Double(count) * 0.94 + 0.03
                            let here = at(turn), next = at(turn + 0.004), heading = atan2(next.y - here.y, next.x - here.x)
                            let out: CGFloat = index.isMultiple(of: 2) ? 4.5 : -4.5
                            var print = Path(ellipseIn: CGRect(x: -4.6, y: -2.1, width: 6.4, height: 4.2))
                            print.addEllipse(in: CGRect(x: 2.2, y: -1.7, width: 3, height: 3.4))
                            let placed = print.applying(CGAffineTransform(translationX: here.x, y: here.y).rotated(by: heading).translatedBy(x: 0, y: out))
                            context.fill(placed, with: .color(appearance.accent.opacity(0.45 + 0.55 * turn)))
                        }
                    }
                    Image(systemName: "house.fill").foregroundStyle(.secondary).position(x: direction == .rightToLeft ? size.width - 12 : 12, y: size.height / 2)
                    Image(systemName: "moon.stars.fill").foregroundStyle(appearance.accent).position(x: direction == .rightToLeft ? 14 : size.width - 14, y: size.height / 2)
                }
                .environment(\.layoutDirection, .leftToRight)
            }
            .frame(height: 92)
            .accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline) {
                Text("At least \(place.steps) steps").font(.headline).monospacedDigit()
                Spacer(minLength: 8)
                Text("\(place.minutes) min").font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
            }
            Text("Each footprint here is \(each) steps.").font(.caption).foregroundStyle(.secondary)
            Text("For each step, once the wudoo’ is done well and only the prayer brings you out, you are raised a degree and a sin is taken away.")
                .font(.subheadline).fixedSize(horizontal: false, vertical: true)
            PictureSource("bukhari:647", "Bukhārī 647")
        }
    }
}
#endif
