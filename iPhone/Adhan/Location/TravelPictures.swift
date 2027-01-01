#if os(iOS)
import SwiftUI
import CoreLocation

// Traveling Mode and Flight Mode in pictures (Abu, 2026-12-22, of the traveling page: "all text", "do flight
// mode too"): the distance that makes the difference, the five prayers as a traveler has them, how fast the
// day goes by in the air, why the sun sets later from a plane, and where each prayer of a flight is prayed.

// MARK: - Traveling

/// How the traveling pictures lay a distance along a road (Abu, 2026-12-29: "make it at least a little to scale
/// obviously not 100% cause I'm 8000 miles away but it seems like I'm 100"). To true scale the 48 miles would be a
/// hair's width beside 8,000, so the miles are drawn closer together the farther out they are, by one rule for
/// both pictures: at 100 miles the line is most of the way there, at 1,000 a third, at 8,000 a sixth.
enum TravelScale {
    /// How many times as far along the road as the 48-mile line.
    static func reach(_ meters: CLLocationDistance) -> Double {
        pow(max(meters, 0) / Settings.travelThresholdM, 0.35)
    }

    /// Round distances to mark on a road that ends at `away`, in the unit the locale measures in, each with where it
    /// falls between home (0) and there (1). The first of these to be placed keep their room.
    static func marks(before away: CLLocationDistance) -> [(label: String, place: Double)] {
        let unit: UnitLength = Locale.current.measurementSystem == .metric ? .kilometers : .miles
        return [1_000.0, 100, 5_000, 10_000, 500, 2_500].compactMap { value in
            let meters = Measurement(value: value, unit: unit).converted(to: .meters).value
            guard meters < away else { return nil }
            return (value.formatted(.number.precision(.fractionLength(0))), reach(meters) / reach(away))
        }
    }
}

/// Home, the 48 miles round it, and where the phone is now.
struct HomeDistancePicture: View {
    let home: String
    /// Metres from home, nil when either end is unknown or the two are the same place.
    let away: CLLocationDistance?

    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var direction

    /// Where the 48-mile line and the reader stand on the road. The line is in the middle until there is no more
    /// room beyond it; from there on the reader is at the road's end, and it is the line that moves towards home.
    private var places: (line: CGFloat, here: CGFloat) {
        let line = Settings.travelThresholdM, end = 0.94
        guard let away else { return (0.5, 0) }
        guard away > line else { return (0.5, CGFloat(0.5 * away / line)) }
        let reach = TravelScale.reach(away), here = min(0.5 * reach, end)
        return (CGFloat(here / reach), CGFloat(here))
    }

    var body: some View {
        let accent = appearance.accent, traveling = (away ?? 0) >= Settings.travelThresholdM, places = places
        HeightFromWidth(height: { _ in 132 }) {
            GeometryReader { geometry in
                let width = geometry.size.width, ground: CGFloat = 78, left: CGFloat = 26, right = width - 14
                let line = left + (right - left) * places.line, here = left + (right - left) * places.here
                // Under the reader's mark, and always on the card.
                let words = traveling ? min(max(here, line + 34), right - 26) : min(max(here, left + 38), line - 34)
                ZStack(alignment: .topLeading) {
                    // Beyond the line the mode is on.
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(accent.opacity(0.12))
                        .frame(width: right - line + 14, height: 104)
                        .offset(x: line)
                    Capsule().fill(Color.primary.opacity(0.14)).frame(width: right - left, height: 4).offset(x: left, y: ground - 2)
                    if away != nil {
                        Capsule().fill(accent).frame(width: max(here - left, 4), height: 4).offset(x: left, y: ground - 2)
                    }
                    Path { path in
                        path.move(to: CGPoint(x: line, y: 26)); path.addLine(to: CGPoint(x: line, y: ground + 14))
                    }
                    .stroke(accent, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))

                    ForEach(marks(from: left, line: line, here: here), id: \.label) { mark in
                        Capsule().fill(accent).frame(width: 2, height: 9).position(x: mark.x, y: ground)
                        Text(verbatim: mark.label)
                            .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                            .fixedSize().position(x: mark.x, y: ground - 14)
                    }

                    chip("house.fill", filled: false).position(x: left, y: ground)
                    label(home, detail: String(localized: "Home"))
                        .frame(width: traveling ? max(words - 44, 40) : line - 8, alignment: .leading).offset(x: 0, y: ground + 22)
                    Text(verbatim: TravelingModeBanner.distanceText(Settings.travelThresholdM))
                        .font(.caption2.weight(.bold)).foregroundStyle(accent)
                        .fixedSize().position(x: line, y: 14)
                    Text("Traveling Mode").font(.caption2.weight(.semibold)).foregroundStyle(accent)
                        .frame(width: right - line, alignment: .center).offset(x: line + 7, y: 30)
                    if let away {
                        chip(traveling ? "suitcase.fill" : "figure.walk", filled: true).position(x: max(here, left + 34), y: ground)
                        label(TravelingModeBanner.distanceText(away), detail: String(localized: "You, now"))
                            // Short of the line it stands over the road: under it is the home city's name.
                            .fixedSize().position(x: words, y: traveling ? ground + 38 : ground - 34)
                    }
                }
                .environment(\.layoutDirection, .leftToRight)
            }
        }
        .insidePicture()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("How Far From Home"))
        .accessibilityValue(Text(verbatim: away.map { String(localized: "You are \(TravelingModeBanner.distanceText($0)) away now.") } ?? home))
    }

    /// The round distances with room for their numbers between the line and the reader's mark.
    private func marks(from left: CGFloat, line: CGFloat, here: CGFloat) -> [(label: String, x: CGFloat)] {
        guard let away, away > Settings.travelThresholdM else { return [] }
        var placed: [(label: String, x: CGFloat)] = []
        for mark in TravelScale.marks(before: away) {
            let x = left + (here - left) * CGFloat(mark.place)
            // Its number is centered on it: half of it, and some air, before the dashed line.
            let half = (mark.label as NSString).size(withAttributes: [.font: UIFont.preferredFont(forTextStyle: .caption2)]).width / 2
            guard x >= line + half + 6, x <= here - 34, placed.allSatisfy({ abs($0.x - x) >= 38 }) else { continue }
            placed.append((mark.label, x))
        }
        return placed
    }

    private func chip(_ symbol: String, filled: Bool) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(filled ? Color.white : appearance.accent)
            .frame(width: 30, height: 30)
            .background(Circle().fill(filled ? appearance.accent : Color(.secondarySystemGroupedBackground)))
            .overlay(Circle().strokeBorder(appearance.accent, lineWidth: 1.5))
    }

    private func label(_ title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: title).font(.caption.weight(.semibold)).lineLimit(1)
            Text(verbatim: detail).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
        }
    }
}

/// The five prayers at home and on a journey: a block for each rakah, and the two pairs that may be joined.
struct TravelPrayersPicture: View {
    @Environment(\.appearance) private var appearance

    private struct Column: Identifiable {
        let id: String
        let name: String
        let home: Int
        let away: Int
    }

    /// Computed, so a prayer renamed while the app is open is renamed here too.
    private static var columns: [Column] { [
        Column(id: "Fajr", name: "Fajr".prayerDisplay, home: 2, away: 2),
        Column(id: "Dhuhr", name: "Dhuhr".prayerDisplay, home: 4, away: 2),
        Column(id: "Asr", name: "Asr".prayerDisplay, home: 4, away: 2),
        Column(id: "Maghrib", name: "Maghrib".prayerDisplay, home: 3, away: 3),
        Column(id: "Isha", name: "Isha".prayerDisplay, home: 4, away: 2),
    ] }

    private static let block = CGSize(width: 30, height: 11)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            row(String(localized: "At home"), tall: 4) { $0.home }.fixedSize(horizontal: false, vertical: true)
            row(String(localized: "Traveling"), tall: 3) { $0.away }.fixedSize(horizontal: false, vertical: true)
                .background(alignment: .bottom) {
                    // The two pairs, each in one frame.
                    GeometryReader { geometry in
                        let step = geometry.size.width / 5, direction = AppLanguage.isRightToLeft
                        ForEach([1, 3], id: \.self) { first in
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(appearance.accent.opacity(0.12))
                                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(appearance.accent.opacity(0.4), lineWidth: 1))
                                .frame(width: step * 2 - 4, height: geometry.size.height - 14)
                                .position(x: direction ? geometry.size.width - step * CGFloat(first + 1) : step * CGFloat(first + 1), y: geometry.size.height / 2 + 13)
                        }
                    }
                    .environment(\.layoutDirection, .leftToRight)
                }
        }
        .padding(.bottom, 6)
        .insidePicture()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Your Prayers on a Journey"))
        .accessibilityValue(Text(verbatim: Self.columns.map { "\($0.name): \($0.home), \($0.away)" }.joined(separator: "; ")))
    }

    private func row(_ title: String, tall: Int, count: @escaping (Column) -> Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(Self.columns) { column in
                    VStack(spacing: 5) {
                        VStack(spacing: 3) {
                            ForEach(0..<count(column), id: \.self) { _ in
                                RoundedRectangle(cornerRadius: 3.5, style: .continuous).fill(appearance.accent.opacity(0.85))
                                    .frame(width: Self.block.width, height: Self.block.height)
                            }
                        }
                        .frame(height: CGFloat(tall) * (Self.block.height + 3) - 3, alignment: .bottom)
                        Text(verbatim: column.name).font(.caption2.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
                            // Its own height, always: offered a point less, one row of names came out smaller than the other.
                            .frame(minHeight: 14).layoutPriority(1)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 2)
        }
    }
}

/// When the phone calls to prayer: five times a day at home, three on a journey, where a pair's one notification
/// comes at its first prayer's time.
struct TravelBellsPicture: View {
    @Environment(\.appearance) private var appearance

    private static let home = [["Fajr"], ["Dhuhr"], ["Asr"], ["Maghrib"], ["Isha"]]
    private static let away = [["Fajr"], ["Dhuhr", "Asr"], ["Maghrib", "Isha"]]

    var body: some View {
        // One grid, so a pair stands exactly under its two prayers.
        Grid(horizontalSpacing: 6, verticalSpacing: 8) {
            title(String(localized: "At home"))
            GridRow { ForEach(Self.home, id: \.self) { bar($0) } }
            title(String(localized: "Traveling")).padding(.top, 6)
            GridRow { ForEach(Self.away, id: \.self) { bar($0).gridCellColumns($0.count) } }
        }
        .padding(.bottom, 4)
        .insidePicture()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("One notification for each pair"))
        .accessibilityValue(Text(verbatim: [(String(localized: "At home"), Self.home), (String(localized: "Traveling"), Self.away)]
            .map { "\($0.0): \($0.1.map { $0.map(\.prayerDisplay).joined(separator: " + ") }.joined(separator: ", "))" }.joined(separator: "; ")))
    }

    private func title(_ words: String) -> some View {
        Text(verbatim: words).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The time a notification is for, with its bell where it rings.
    private func bar(_ prayers: [String]) -> some View {
        VStack(spacing: 5) {
            HStack(spacing: 0) {
                ForEach(prayers, id: \.self) { prayer in
                    Image(systemName: "bell.fill")
                        .font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 26, height: 26).background(Circle().fill(appearance.accent))
                        .opacity(prayer == prayers.first ? 1 : 0)
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 34)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(appearance.accent.opacity(0.14)))
            HStack(spacing: 0) {
                ForEach(prayers, id: \.self) { prayer in
                    Text(verbatim: prayer.prayerDisplay).font(.caption2.weight(.semibold)).fixedSize()
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

/// Shortening and combining, side by side: a prayer of four becomes two, and two prayers' times become one.
struct TravelChoicePicture: View {
    @Environment(\.appearance) private var appearance

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            tile(String(localized: "Shortening"), String(localized: "The Sunnah of the traveler")) {
                HStack(spacing: 10) { stack(4); arrow; stack(2) }
            }
            tile(String(localized: "Combining"), String(localized: "An ease, for when you need it")) {
                HStack(spacing: 8) {
                    VStack(spacing: 6) { clock; clock }
                    arrow
                    clock.padding(6).background(Capsule().fill(appearance.accent.opacity(0.18)))
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .insidePicture()
    }

    private func tile<Drawing: View>(_ name: String, _ detail: String, @ViewBuilder _ drawing: () -> Drawing) -> some View {
        VStack(spacing: 6) {
            drawing().frame(height: 62).accessibilityHidden(true)
            Text(verbatim: name).font(.caption.weight(.semibold))
            Text(verbatim: detail).font(.caption2).foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary.opacity(0.05)))
        .accessibilityElement(children: .combine)
    }

    private func stack(_ blocks: Int) -> some View {
        VStack(spacing: 3) {
            ForEach(0..<blocks, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 3.5, style: .continuous).fill(appearance.accent.opacity(0.85)).frame(width: 30, height: 11)
            }
        }
        .frame(height: 53, alignment: .bottom)
    }

    private var clock: some View {
        Image(systemName: "clock.fill").font(.system(size: 20, weight: .semibold)).foregroundStyle(appearance.accent)
    }

    private var arrow: some View {
        Image(systemName: "arrow.forward").font(.system(size: 14, weight: .bold)).foregroundStyle(.secondary)
    }
}

// MARK: - In the air

/// How much of the day goes by in an hour: on the ground, flying east to meet the sun, and flying west after it.
struct FlightDayPace: View {
    /// A jet's speed over the ground, and the latitude it is taken at.
    static let kilometresAnHour = 830.0
    static let latitude = 45.0

    /// Minutes of the day in an hour's flight: the sun crosses 15° an hour, and the plane adds or takes its own.
    static func minutes(east: Bool) -> Double {
        let degrees = kilometresAnHour / (111.32 * cos(latitude * .pi / 180))
        return 60 * (1 + (east ? degrees : -degrees) / 15)
    }

    var body: some View {
        let east = Self.minutes(east: true), west = Self.minutes(east: false)
        DataRowChart(bars: [bar("east", String(localized: "Flying east"), east), bar("ground", String(localized: "On the ground"), 60), bar("west", String(localized: "Flying west"), west)],
                     figure: { String(localized: "\(Int($0.value.rounded())) min") })
    }

    private func bar(_ id: String, _ label: String, _ minutes: Double) -> DataBar {
        DataBar(id: id, label: label, value: minutes, spoken: String(localized: "\(Int(minutes.rounded())) min"))
    }
}

/// Why the sun sets later from a plane: from up there the edge of the Earth is farther off and lower, so the
/// sun the ground has lost is still in sight. The Earth's curve and the plane's height are far larger here
/// than they are.
struct FlightHorizonPicture: View {
    var body: some View {
        HeightFromWidth(height: { min($0 * 0.56, 220) }) {
            Canvas { context, size in
                let w = size.width, h = size.height
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                    Gradient(colors: [SkyHeightPalette.color(-14), SkyHeightPalette.color(-6), SkyHeightPalette.color(-1)]),
                    startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: w, y: h * 0.75)))
                // The Earth, its top under the traveler.
                let radius = w * 0.95, top = CGPoint(x: w * 0.27, y: h * 0.66), center = CGPoint(x: top.x, y: top.y + radius)
                let earth = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                let plane = CGPoint(x: top.x, y: h * 0.2)
                // The plane's line of sight, touching the Earth and going on past it.
                let distance = center.y - plane.y, angle = acos(radius / distance)
                let touch = CGPoint(x: center.x + radius * sin(angle), y: center.y - radius * cos(angle))
                func along(_ from: CGPoint, _ to: CGPoint, x: CGFloat) -> CGPoint {
                    CGPoint(x: x, y: from.y + (to.y - from.y) * (x - from.x) / (to.x - from.x))
                }
                let far = along(plane, touch, x: w * 0.9)
                // The sun: under the ground's level line, on the plane's.
                let sun = CGPoint(x: w * 0.88, y: (top.y + far.y) / 2 + 2)
                context.fill(Path(ellipseIn: CGRect(x: sun.x - 44, y: sun.y - 44, width: 88, height: 88)), with: .radialGradient(
                    Gradient(colors: [Color(red: 1, green: 0.8, blue: 0.4).opacity(0.85), .clear]), center: sun, startRadius: 6, endRadius: 44))
                context.fill(Path(ellipseIn: CGRect(x: sun.x - 11, y: sun.y - 11, width: 22, height: 22)), with: .color(Color(red: 1, green: 0.86, blue: 0.5)))
                context.fill(earth, with: .linearGradient(Gradient(colors: [Color(red: 0.13, green: 0.27, blue: 0.33), Color(red: 0.05, green: 0.1, blue: 0.16)]),
                                                          startPoint: top, endPoint: CGPoint(x: top.x, y: h)))
                context.stroke(earth, with: .color(.white.opacity(0.35)), lineWidth: 1)

                var level = Path(), sight = Path()
                level.move(to: CGPoint(x: top.x, y: top.y - 7)); level.addLine(to: CGPoint(x: w, y: top.y - 7))
                sight.move(to: plane); sight.addLine(to: along(plane, touch, x: w))
                context.stroke(level, with: .color(.white.opacity(0.55)), style: StrokeStyle(lineWidth: 1.3, dash: [4, 4]))
                context.stroke(sight, with: .color(Color(red: 1, green: 0.86, blue: 0.5)), style: StrokeStyle(lineWidth: 1.5))

                func words(_ text: String, _ at: CGPoint, _ anchor: UnitPoint, bold: Bool = true) {
                    context.draw(Text(verbatim: text).font(.system(size: 11.5, weight: bold ? .bold : .medium, design: .rounded)).foregroundColor(.white), at: at, anchor: anchor)
                }
                context.draw(Text(Image(systemName: "airplane")).font(.system(size: 20, weight: .bold)).foregroundColor(.white), at: plane)
                context.draw(Text(Image(systemName: "figure.stand")).font(.system(size: 15, weight: .bold)).foregroundColor(.white), at: CGPoint(x: top.x, y: top.y - 8))
                words(String(localized: "From the plane: still in sight"), CGPoint(x: plane.x + 20, y: plane.y - 6), .leading)
                words(String(localized: "On the ground: the sun has set"), CGPoint(x: 14, y: top.y + 34), .leading)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .environment(\.layoutDirection, .leftToRight)
        .insidePicture()
        .accessibilityElement()
        .accessibilityLabel(Text("Why the Sun Sets Later Up There"))
        .accessibilityValue(Text(verbatim: "\(String(localized: "On the ground: the sun has set")). \(String(localized: "From the plane: still in sight"))"))
    }
}

/// Where a prayer of the flight is prayed: three prayers' times beside the flight, one for each answer.
struct FlightWherePicture: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var direction

    private struct Lane: Identifiable {
        let id: Int
        let from: Double
        let to: Double
        /// Where it is prayed.
        let at: Double
        let title: String
        let detail: String
    }

    private static let takeoff = 0.27, landing = 0.73
    private static let lanes = [
        Lane(id: 0, from: 0.38, to: 0.6, at: 0.14, title: String(localized: "Before you board"), detail: String(localized: "It may be joined with the prayer before it")),
        Lane(id: 1, from: 0.33, to: 0.66, at: 0.5, title: String(localized: "On board"), detail: String(localized: "Its time comes in and ends in the air")),
        Lane(id: 2, from: 0.52, to: 0.97, at: 0.86, title: String(localized: "After you land"), detail: String(localized: "Its time is still open on the ground")),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Takeoff", systemImage: "airplane.departure")
                Spacer(minLength: 8)
                Label("Landing", systemImage: "airplane.arrival")
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 28)
            ForEach(Self.lanes) { lane in
                VStack(alignment: .leading, spacing: 5) {
                    bar(lane)
                    Text(verbatim: lane.title).font(.caption.weight(.semibold))
                        + Text(verbatim: "  " + lane.detail).font(.caption).foregroundColor(.secondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func bar(_ lane: Lane) -> some View {
        GeometryReader { geometry in
            let width = geometry.size.width, mirrored = direction == .rightToLeft
            let x: (Double) -> CGFloat = { mirrored ? width * CGFloat(1 - $0) : width * CGFloat($0) }
            let middle: (Double, Double) -> CGFloat = { (x($0) + x($1)) / 2 }
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.primary.opacity(0.07))
                Rectangle().fill(Color(red: 0.36, green: 0.62, blue: 0.9).opacity(0.22))
                    .frame(width: width * CGFloat(Self.landing - Self.takeoff)).position(x: middle(Self.takeoff, Self.landing), y: 14)
                Capsule().fill(appearance.accent.opacity(0.4))
                    .frame(width: width * CGFloat(lane.to - lane.from), height: 10).position(x: middle(lane.from, lane.to), y: 14)
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .heavy)).foregroundStyle(.white)
                    .frame(width: 20, height: 20).background(Circle().fill(appearance.accent))
                    .position(x: x(lane.at), y: 14)
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .frame(height: 28)
        .accessibilityHidden(true)
    }
}

/// A flight in Flight Mode from the gate to the ground again: what you do, and what it does by itself.
struct FlightStagesPicture: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private struct Stop: Identifiable {
        let id: Int
        let symbol: String
        let title: String
        let detail: String
    }

    private static let stops = [
        Stop(id: 0, symbol: "hand.tap.fill", title: String(localized: "At the gate"), detail: String(localized: "One tap turns it on")),
        Stop(id: 1, symbol: "airplane.departure", title: String(localized: "Takeoff"), detail: String(localized: "Traveling Mode comes on")),
        Stop(id: 2, symbol: "location.fill", title: String(localized: "In the air"), detail: String(localized: "GPS follows the plane")),
        Stop(id: 3, symbol: "airplane.arrival", title: String(localized: "Landing"), detail: String(localized: "It ends by itself")),
    ]
    /// How high each stop stands, of the picture's height.
    private static let heights: [CGFloat] = [0.84, 0.5, 0.16, 0.84]

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geometry in
                let size = geometry.size
                let places = Self.stops.map { CGPoint(x: size.width * (CGFloat($0.id) + 0.5) / 4, y: size.height * Self.heights[$0.id]) }
                ZStack {
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: places[0].y)); path.addLine(to: CGPoint(x: size.width, y: places[0].y))
                    }
                    .stroke(Color.primary.opacity(0.14), lineWidth: 3)
                    Path { path in
                        path.move(to: places[0])
                        for (from, to) in zip(places, places.dropFirst()) {
                            let half = (to.x - from.x) / 2
                            path.addCurve(to: to, control1: CGPoint(x: from.x + half, y: from.y), control2: CGPoint(x: to.x - half, y: to.y))
                        }
                    }
                    .stroke(appearance.accent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [1, 6]))
                    .flipsForRightToLeftLayoutDirection(true)
                    ForEach(Self.stops) { stop in
                        Image(systemName: stop.symbol)
                            .font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 32, height: 32).background(Circle().fill(appearance.accent))
                            .position(places[stop.id])
                    }
                }
            }
            .frame(height: 104)
            .accessibilityHidden(true)

            HStack(alignment: .top, spacing: 6) {
                ForEach(Self.stops) { stop in
                    VStack(spacing: 2) {
                        Text(verbatim: stop.title).font(.caption.weight(.semibold))
                        Text(verbatim: stop.detail).font(.caption2).foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .insidePicture()
    }
}

/// When each prayer's time ends, on one day's sky: a pair of prayers shares an end, and Fajr has its own.
struct FlightEndsPicture: View {
    @Environment(\.appearance) private var appearance

    private struct Span: Identifiable {
        let id: Int
        let prayers: [String]
        let from: Double
        let to: Double
        let end: String
    }

    /// A day's hours from three in the morning to midnight and a little after, sunrise at six and sunset at six.
    private static func place(_ hour: Double) -> Double { (hour - 3) / 22 }
    private static var spans: [Span] { [
        Span(id: 0, prayers: ["Fajr"], from: place(4.5), to: place(6), end: String(localized: "Sunrise")),
        Span(id: 1, prayers: ["Dhuhr", "Asr"], from: place(12), to: place(17.5), end: String(localized: "The sun yellows")),
        Span(id: 2, prayers: ["Maghrib", "Isha"], from: place(18), to: place(23.4), end: String(localized: "Middle of the Night")),
    ] }
    /// The part of the width each end's words may use, from one mark to the next.
    private static let lanes = [0...0.28, 0.3...0.67, 0.69...1]
    /// The sun's height at each of those hours, near enough for its colour.
    private static let sky = Gradient(stops: stride(from: 3.0, through: 25, by: 0.5).map {
        .init(color: SkyHeightPalette.color(sin(($0 - 6) / 12 * .pi) * 62), location: place($0))
    })

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width, top: CGFloat = 46
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(LinearGradient(gradient: Self.sky, startPoint: .leading, endPoint: .trailing))
                    .frame(height: 24).position(x: width / 2, y: top)
                ForEach(Self.spans) { span in
                    let from = width * CGFloat(span.from), to = width * CGFloat(span.to)
                    Text(verbatim: span.prayers.map(\.prayerDisplay).joined(separator: " + "))
                        .font(.caption.weight(.semibold)).fixedSize()
                        .position(x: max((from + to) / 2, 22), y: 12)
                    Capsule().fill(appearance.accent).frame(width: to - from, height: 7)
                        .position(x: (from + to) / 2, y: 26)
                    Capsule().fill(Color.primary).frame(width: 2.5, height: 44).position(x: to, y: top - 1)
                    // Each in a lane of its own, so long words go to a second line and never into the next one's.
                    let lane = Self.lanes[span.id]
                    Text(verbatim: span.end)
                        .font(.caption2).foregroundStyle(.secondary)
                        .multilineTextAlignment(span.id == 0 ? .center : .trailing)
                        .lineLimit(2).minimumScaleFactor(0.8)
                        .frame(width: width * CGFloat(lane.upperBound - lane.lowerBound), height: 30, alignment: span.id == 0 ? .top : .topTrailing)
                        .position(x: width * CGFloat(lane.lowerBound + lane.upperBound) / 2, y: top + 40)
                }
            }
        }
        .frame(height: 101)
        .environment(\.layoutDirection, .leftToRight)
        .insidePicture()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("When a time ends"))
        .accessibilityValue(Text(verbatim: Self.spans.map { "\($0.prayers.map(\.prayerDisplay).joined(separator: " + ")): \($0.end)" }.joined(separator: "; ")))
    }
}

/// The Qiblah from a seat: the plane from above, its nose up, and how far round from the nose the Kaaba lies.
struct FlightSeatPicture: View {
    @Environment(\.appearance) private var appearance
    /// The example's own turn, clockwise from the nose.
    private static let turn = 60.0

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size, radius = min(size.height / 2 - 16, size.width / 2 - 20), center = CGPoint(x: size.width / 2, y: size.height / 2)
            let nose = dialPoint(center, radius, 0), qiblah = dialPoint(center, radius, Self.turn)
            ZStack {
                Circle().stroke(Color.primary.opacity(0.16), lineWidth: 1.5).frame(width: radius * 2, height: radius * 2).position(center)
                Path { path in
                    path.move(to: center)
                    path.addArc(center: center, radius: radius, startAngle: .degrees(-90), endAngle: .degrees(Self.turn - 90), clockwise: false)
                    path.closeSubpath()
                }
                .fill(appearance.accent.opacity(0.16))
                Path { path in path.move(to: center); path.addLine(to: nose) }
                    .stroke(Color.secondary, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                Path { path in path.move(to: center); path.addLine(to: qiblah) }
                    .stroke(appearance.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                Image(systemName: "airplane").font(.system(size: 46, weight: .semibold)).foregroundStyle(.secondary)
                    .rotationEffect(.degrees(-90)).position(center)
                RoundedRectangle(cornerRadius: 3, style: .continuous).fill(Color.black)
                    .overlay(alignment: .top) { Color(red: 0.9, green: 0.75, blue: 0.38).frame(height: 4).padding(.top, 5) }
                    .overlay(RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(Color.white.opacity(0.7), lineWidth: 1))
                    .frame(width: 24, height: 24).position(qiblah)
                Text(verbatim: FlightFormat.qiblaPhrase(relative: Self.turn))
                    .font(.caption.weight(.semibold)).foregroundStyle(appearance.accent)
                    .frame(width: max(size.width - qiblah.x - 20, 60), alignment: .leading)
                    .position(x: qiblah.x + 18 + max(size.width - qiblah.x - 20, 60) / 2, y: qiblah.y)
            }
        }
        .frame(height: 168)
        .environment(\.layoutDirection, .leftToRight)
        .insidePicture()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Qiblah from your seat"))
        .accessibilityValue(Text(verbatim: FlightFormat.qiblaPhrase(relative: Self.turn)))
    }
}
#endif
