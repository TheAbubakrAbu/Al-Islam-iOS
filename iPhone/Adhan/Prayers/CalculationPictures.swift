#if os(iOS)
import SwiftUI

// The calculation methods as pictures (Abu, 2026-12-22): where the sun stands below the horizon when Fajr
// begins and when Isha does by the chosen method, at the reader's own place today, and the minute each of
// the other methods would give. "Fajr: 18° / Isha: 17°" said none of that.

/// Fajr and Isha today by every method, at one place, with the sun's height through the dawn and the dusk.
struct MethodDay {
    struct Times {
        let fajr: Date
        let isha: Date
    }

    let sunrise: Date
    let sunset: Date
    let times: [String: Times]
    /// The sun's height each minute, back from sunrise and on from sunset.
    let dawn: [Double]
    let dusk: [Double]
    let city: String

    /// How long before sunrise the picture begins and after sunset it ends: past the farthest method.
    var reach: Double { Double(dawn.count - 1) }

    func dawnHeight(_ minutes: Double) -> Double { Self.height(dawn, minutes) }
    func duskHeight(_ minutes: Double) -> Double { Self.height(dusk, minutes) }

    private static func height(_ list: [Double], _ minutes: Double) -> Double {
        guard !list.isEmpty else { return 0 }
        let clamped = min(max(minutes, 0), Double(list.count - 1)), low = Int(clamped), high = min(low + 1, list.count - 1)
        return list[low] + (list[high] - list[low]) * (clamped - Double(low))
    }

    /// `getPrayerTimes` is main-thread only, so this stays there and gives the page a turn after every few.
    @MainActor
    static func make(settings: Settings, custom: PrayerCalculationMethod) async -> MethodDay? {
        guard let here = settings.currentLocation, here.latitude != 1000, here.longitude != 1000 else { return nil }
        let noon = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: Date()) ?? Date()
        func time(_ name: String, _ prayers: [Prayer]) -> Date? { prayers.first { $0.nameTransliteration == name }?.time }
        guard let own = settings.getPrayerTimes(for: noon, at: here, fullPrayers: true),
              let sunrise = time("Shurooq", own), let sunset = time("Maghrib", own) else { return nil }

        var times: [String: Times] = [:]
        for (index, method) in (PrayerCalculationCatalog.methods + [custom]).enumerated() {
            guard !Task.isCancelled else { return nil }
            if let list = settings.getPrayerTimes(for: noon, at: here, fullPrayers: true, calculationOverride: method.id),
               let fajr = time("Fajr", list), let isha = time("Isha", list) {
                times[method.id] = Times(fajr: fajr, isha: isha)
            }
            if index % 5 == 4 { await Task.yield() }
        }
        guard !times.isEmpty else { return nil }

        let earliest = times.values.map { sunrise.timeIntervalSince($0.fajr) / 60 }.max() ?? 90
        let latest = times.values.map { $0.isha.timeIntervalSince(sunset) / 60 }.max() ?? 90
        let reach = Int(min(max(earliest, latest, 60) + 18, 420))
        func height(_ date: Date) -> Double {
            SunQibla.position(at: date, latitude: here.latitude, longitude: here.longitude).altitude
        }
        return MethodDay(sunrise: sunrise, sunset: sunset, times: times,
                         dawn: (0...reach).map { height(sunrise.addingTimeInterval(-60 * Double($0))) },
                         dusk: (0...reach).map { height(sunset.addingTimeInterval(60 * Double($0))) },
                         city: here.displayCity)
    }
}

/// The two pictures over the list of methods.
struct CalculationPictures: View {
    let day: MethodDay
    let method: PrayerCalculationMethod

    var body: some View {
        if let times = day.times[method.id] {
            DataChartBlock(title: String(localized: "The Sun at Fajr and Isha"), note: note(times)) {
                TwilightPicture(day: day, times: times, method: method.id)
            }
            DataChartBlock(title: String(localized: "Every Method Today"),
                           note: String(localized: "Each dot is a method, at the minute it gives. Yours is in full color.")) {
                VStack(alignment: .leading, spacing: 14) {
                    MethodStrip(title: String(localized: "Fajr"), day: day, selected: method.id) { $0.fajr }
                    MethodStrip(title: String(localized: "Isha"), day: day, selected: method.id) { $0.isha }
                }
            }
        }
    }

    private func note(_ times: MethodDay.Times) -> String {
        let fajr = ClockFormat.string(times.fajr), isha = ClockFormat.string(times.isha)
        switch method.isha {
        case .angle(let angle):
            return String(localized: "Today in \(day.city), Fajr begins at \(fajr) and Isha at \(isha). This method puts the sun \(IshaRule.degrees(method.fajrAngle)) below the horizon for Fajr and \(IshaRule.degrees(angle)) for Isha.")
        case .minutesAfterMaghrib(let minutes):
            return String(localized: "Today in \(day.city), Fajr begins at \(fajr) and Isha at \(isha). This method puts the sun \(IshaRule.degrees(method.fajrAngle)) below the horizon for Fajr, and Isha \(minutes) minutes after Maghrib.")
        }
    }
}

// MARK: - The sun below the horizon

/// The dawn on one side and the dusk on the other, the day between them folded away: the sky's own colors, the
/// horizon, and the sun on its way up and down with the two moments marked on it.
private struct TwilightPicture: View {
    let day: MethodDay
    let times: MethodDay.Times
    let method: String

    @Environment(\.layoutDirection) private var direction
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let mirrored = direction == .rightToLeft
        HeightFromWidth(height: { min(max($0 * 0.56, 170), 260) }) {
            ZStack {
                TwilightSky(day: day, others: day.times.filter { $0.key != method }.map(\.value), mirrored: mirrored)
                TwilightMarks(day: day, mirrored: mirrored,
                              fajr: day.sunrise.timeIntervalSince(times.fajr) / 60, isha: times.isha.timeIntervalSince(day.sunset) / 60)
                    .animation(still ? nil : .spring(response: 0.55, dampingFraction: 0.85), value: method)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .insidePicture()
        .accessibilityElement()
        .accessibilityLabel(Text("The Sun at Fajr and Isha"))
        .accessibilityValue(Text(verbatim: "\(String(localized: "Fajr")) \(ClockFormat.spoken(times.fajr)), \(String(localized: "Isha")) \(ClockFormat.spoken(times.isha))"))
    }
}

/// Where a moment of the dawn or the dusk stands in the picture.
private struct TwilightFrame {
    let day: MethodDay
    let size: CGSize
    let mirrored: Bool

    /// Heights the picture spans: a little sky over the horizon, and past the deepest any method asks for.
    static let top = 7.0
    static let bottom = -24.0

    func x(dawn minutes: Double) -> CGFloat { turned(size.width / 2 * CGFloat(1 - minutes / day.reach)) }
    func x(dusk minutes: Double) -> CGFloat { turned(size.width / 2 * CGFloat(1 + minutes / day.reach)) }
    func y(_ height: Double) -> CGFloat { size.height * CGFloat((Self.top - height) / (Self.top - Self.bottom)) }
    private func turned(_ x: CGFloat) -> CGFloat { mirrored ? size.width - x : x }
}

private struct TwilightSky: View {
    let day: MethodDay
    let others: [MethodDay.Times]
    let mirrored: Bool

    var body: some View {
        Canvas { context, size in
            let frame = TwilightFrame(day: day, size: size, mirrored: mirrored)
            // The sky, a column at a time, as it is at that moment.
            let step = max(1.5, size.width / 240)
            for column in stride(from: CGFloat(0), to: size.width, by: step) {
                let place = Double((mirrored ? size.width - column : column) / size.width) * 2
                let height = place < 1 ? day.dawnHeight((1 - place) * day.reach) : day.duskHeight((place - 1) * day.reach)
                context.fill(Path(CGRect(x: column, y: 0, width: step + 0.5, height: size.height)), with: .color(SkyHeightPalette.color(height)))
            }
            // Under the horizon.
            context.fill(Path(CGRect(x: 0, y: frame.y(0), width: size.width, height: size.height)), with: .color(.black.opacity(0.34)))
            for depth in [6.0, 12, 18] {
                var line = Path()
                line.move(to: CGPoint(x: 0, y: frame.y(-depth))); line.addLine(to: CGPoint(x: size.width, y: frame.y(-depth)))
                context.stroke(line, with: .color(.white.opacity(0.16)), style: StrokeStyle(lineWidth: 0.7, dash: [3, 4]))
                context.draw(Text(verbatim: IshaRule.degrees(depth)).font(.system(size: 10, weight: .medium, design: .rounded)).foregroundColor(.white.opacity(0.75)),
                             at: CGPoint(x: size.width / 2, y: frame.y(-depth)))
            }
            var horizon = Path()
            horizon.move(to: CGPoint(x: 0, y: frame.y(0))); horizon.addLine(to: CGPoint(x: size.width, y: frame.y(0)))
            context.stroke(horizon, with: .color(.white.opacity(0.75)), lineWidth: 1.2)
            context.draw(Text("Horizon").font(.system(size: 10, weight: .semibold, design: .rounded)).foregroundColor(.black.opacity(0.72)),
                         at: CGPoint(x: size.width / 2, y: frame.y(0) - 9))

            // The sun's way, up in the dawn and down in the dusk.
            var rise = Path(), fall = Path()
            for minute in stride(from: 0.0, through: day.reach, by: 2) {
                let up = CGPoint(x: frame.x(dawn: minute), y: frame.y(day.dawnHeight(minute)))
                let down = CGPoint(x: frame.x(dusk: minute), y: frame.y(day.duskHeight(minute)))
                if minute == 0 { rise.move(to: up); fall.move(to: down) } else { rise.addLine(to: up); fall.addLine(to: down) }
            }
            for way in [rise, fall] { context.stroke(way, with: .color(.white.opacity(0.55)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round)) }

            for other in others {
                let before = day.sunrise.timeIntervalSince(other.fajr) / 60, after = other.isha.timeIntervalSince(day.sunset) / 60
                for spot in [CGPoint(x: frame.x(dawn: before), y: frame.y(day.dawnHeight(before))),
                             CGPoint(x: frame.x(dusk: after), y: frame.y(day.duskHeight(after)))] {
                    context.fill(Path(ellipseIn: CGRect(x: spot.x - 2.2, y: spot.y - 2.2, width: 4.4, height: 4.4)), with: .color(.white.opacity(0.6)))
                }
            }
        }
    }
}

/// The two moments, which slide along the sun's way when another method is chosen, their times and depths
/// counting as they go.
private struct TwilightMarks: View, Animatable {
    let day: MethodDay
    let mirrored: Bool
    /// Minutes before sunrise, and after sunset.
    var fajr: Double
    var isha: Double

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(fajr, isha) }
        set { fajr = newValue.first; isha = newValue.second }
    }

    var body: some View {
        Canvas { context, size in
            let frame = TwilightFrame(day: day, size: size, mirrored: mirrored)
            mark(context, frame, at: CGPoint(x: frame.x(dawn: fajr), y: frame.y(day.dawnHeight(fajr))), name: String(localized: "Fajr"),
                 time: day.sunrise.addingTimeInterval(-60 * fajr), depth: -day.dawnHeight(fajr))
            mark(context, frame, at: CGPoint(x: frame.x(dusk: isha), y: frame.y(day.duskHeight(isha))), name: String(localized: "Isha"),
                 time: day.sunset.addingTimeInterval(60 * isha), depth: -day.duskHeight(isha))
        }
    }

    private func mark(_ context: GraphicsContext, _ frame: TwilightFrame, at spot: CGPoint, name: String, time: Date, depth: Double) {
        let horizon = frame.y(0)
        var drop = Path()
        drop.move(to: CGPoint(x: spot.x, y: horizon)); drop.addLine(to: spot)
        context.stroke(drop, with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
        context.fill(Path(ellipseIn: CGRect(x: spot.x - 15, y: spot.y - 15, width: 30, height: 30)),
                     with: .radialGradient(Gradient(colors: [Color(red: 1, green: 0.83, blue: 0.45).opacity(0.7), .clear]), center: spot, startRadius: 4, endRadius: 15))
        context.fill(Path(ellipseIn: CGRect(x: spot.x - 7, y: spot.y - 7, width: 14, height: 14)), with: .color(Color(red: 1, green: 0.83, blue: 0.45)))
        context.stroke(Path(ellipseIn: CGRect(x: spot.x - 7, y: spot.y - 7, width: 14, height: 14)), with: .color(.white), lineWidth: 1.5)

        // Over the horizon: the prayer and its time. Beside the drop: how deep the sun is.
        let words = context.resolve(Text(verbatim: name).font(.system(size: 12, weight: .bold, design: .rounded)).foregroundColor(.white))
        let clock = context.resolve(Text(verbatim: ClockFormat.string(time)).font(.system(size: 12, weight: .semibold, design: .rounded).monospacedDigit()).foregroundColor(.white.opacity(0.92)))
        let room = CGSize(width: 200, height: 40), one = words.measure(in: room), two = clock.measure(in: room)
        let half = max(one.width, two.width) / 2 + 8
        let x = min(max(spot.x, half), frame.size.width - half)
        context.draw(words, at: CGPoint(x: x, y: horizon - two.height - one.height / 2 - 3))
        context.draw(clock, at: CGPoint(x: x, y: horizon - two.height / 2 - 4))
        let deep = context.resolve(Text(verbatim: IshaRule.degrees((depth * 2).rounded() / 2)).font(.system(size: 13, weight: .bold, design: .rounded).monospacedDigit()).foregroundColor(.white))
        let wide = deep.measure(in: room).width / 2 + 12
        // On the side away from the edge of the picture and off the sun's own way.
        let side: CGFloat = spot.x < frame.size.width / 2 ? -1 : 1
        let beside = spot.x + side * wide
        context.draw(deep, at: CGPoint(x: beside < wide || beside > frame.size.width - wide ? spot.x - side * wide : beside, y: (horizon + spot.y) / 2))
    }
}

// MARK: - Every method's minute

/// One prayer by every method: a dot each at the minute it gives, those that agree stacked.
private struct MethodStrip: View {
    let title: String
    let day: MethodDay
    let selected: String
    let time: (MethodDay.Times) -> Date

    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var direction

    private struct Group {
        let date: Date
        let methods: [String]
    }

    private static let dot: CGFloat = 9
    private static let step: CGFloat = 10.5

    private var groups: [Group] {
        // The custom angles only while they are the method in use: nobody else's dot is theirs.
        let shown = day.times.filter { $0.key != PrayerCalculationCatalog.customID || selected == $0.key }
        return Dictionary(grouping: shown.keys) { id in Int((time(shown[id]!).timeIntervalSinceReferenceDate / 60).rounded(.down)) }
            .map { Group(date: Date(timeIntervalSinceReferenceDate: Double($0.key) * 60), methods: $0.value.sorted { ($0 == selected ? 0 : 1, $0) < ($1 == selected ? 0 : 1, $1) }) }
            .sorted { $0.date < $1.date }
    }

    var body: some View {
        let groups = groups
        if let first = groups.first?.date, let last = groups.last?.date, let own = day.times[selected].map(time) {
            let tall = CGFloat(groups.map(\.methods.count).max() ?? 1) * Self.step + 4
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline) {
                    Text(title).font(.caption.weight(.semibold))
                    Spacer(minLength: 8)
                    Text(verbatim: ClockFormat.string(own)).font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(appearance.accent)
                }
                HeightFromWidth(height: { _ in tall }) {
                    GeometryReader { geometry in
                        let size = geometry.size, mirrored = direction == .rightToLeft
                        let length = max(last.timeIntervalSince(first), 60)
                        let place: (Date) -> CGFloat = { date in
                            let x = 8 + (size.width - 16) * CGFloat(date.timeIntervalSince(first) / length)
                            return mirrored ? size.width - x : x
                        }
                        ZStack(alignment: .topLeading) {
                            Canvas { context, _ in
                                for group in groups {
                                    for (index, id) in group.methods.enumerated() {
                                        let box = CGRect(x: place(group.date) - Self.dot / 2, y: size.height - 3 - CGFloat(index) * Self.step - Self.dot, width: Self.dot, height: Self.dot)
                                        context.fill(Path(ellipseIn: box), with: .color(id == selected ? appearance.accent : appearance.accent.opacity(0.3)))
                                    }
                                }
                                context.fill(Path(CGRect(x: 0, y: size.height - 1, width: size.width, height: 1)), with: .color(.primary.opacity(0.2)))
                            }
                            PictureScrub<Int>(find: { point in
                                guard let nearest = groups.indices.min(by: { abs(place(groups[$0].date) - point.x) < abs(place(groups[$1].date) - point.x) }) else { return nil }
                                let high = CGFloat(groups[nearest].methods.count) * Self.step
                                return PictureSpot(id: nearest, frame: CGRect(x: place(groups[nearest].date) - 7, y: size.height - 3 - high, width: 14, height: high), corner: 7)
                            }, callout: { index in
                                DataCallout(ClockFormat.string(groups[index].date), value: names(groups[index].methods))
                            })
                        }
                    }
                }
                HStack {
                    Text(verbatim: ClockFormat.string(first))
                    Spacer(minLength: 0)
                    Text(verbatim: ClockFormat.string(last))
                }
                .font(.caption2).monospacedDigit().foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: title))
            .accessibilityValue(Text(verbatim: groups.map { "\(ClockFormat.spoken($0.date)): \(names($0.methods, most: 30))" }.joined(separator: "; ")))
        }
    }

    private func names(_ ids: [String], most: Int = 4) -> String {
        let all = ids.map { id in
            id == PrayerCalculationCatalog.customID ? String(localized: "Custom Angles")
                : PrayerCalculationCatalog.shortName(of: PrayerCalculationCatalog.method(id: id)?.name ?? id, atComma: true)
        }
        guard all.count > most else { return all.formatted(.list(type: .and, width: .narrow)) }
        return String(localized: "\(all.prefix(most).formatted(.list(type: .and, width: .narrow))) and \(all.count - most) more")
    }
}
#endif
