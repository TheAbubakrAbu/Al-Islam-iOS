#if os(iOS)
import SwiftUI

/// Today's five prayers round the clock: noon at the top, midnight at the foot, each prayer's time an arc as long as it
/// lasts, inside the sky's own colours hour by hour (Abu, 2027-01-01: "five prayers round the day would be fire to add
/// to adhan stats", of the drawing in the articles, whose times are an example's: these are the reader's own). The
/// centre says the prayer that is on, or the one under the finger.
struct FivePrayersRing: View {
    let day: SunDay
    let now: Date

    /// Each prayer's colour, here and on the bars under the ring: the articles' own five.
    static let paints: [String: Color] = ["window-Fajr": FigurePaint.color(3), "window-Dhuhr": FigurePaint.color(2), "window-Asr": FigurePaint.color(0),
                                          "window-Maghrib": FigurePaint.color(6), "window-Isha": FigurePaint.color(4)]

    private let settings = Settings.shared
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// The prayer under the finger.
    @State private var held: String?
    /// Room for the names outside the ring, growing with the text.
    @ScaledMetric(relativeTo: .caption2) private var labelRoom: CGFloat = 54

    private static let band: CGFloat = 22

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size, labelsOut = !dynamicTypeSize.isAccessibilitySize
            let outer = max(70, min(size.width / 2 - (labelsOut ? labelRoom : 6), size.height / 2 - (labelsOut ? 34 : 6)))
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            // The sky's thin ring outside, the prayers' wide one inside it.
            let middle = outer - 8 - Self.band / 2
            ZStack {
                PrayerRingInk(day: day, size: size, outer: outer, middle: middle, band: Self.band, held: held).equatable()

                Circle()
                    .fill(Color(uiColor: .systemBackground))
                    .frame(width: 14, height: 14)
                    .overlay(Circle().strokeBorder(Color.primary, lineWidth: 3))
                    .position(dialPoint(center, middle, day.clockAngle(now)))

                if labelsOut {
                    RadialLabelsLayout(angles: day.windows.map { day.clockAngle($0.start) }, radius: outer + 2, gap: 4) {
                        ForEach(day.windows) { window in
                            VStack(spacing: 0) {
                                Text(window.title).font(.caption2.weight(.semibold)).foregroundStyle(Color.primary)
                                Text(settings.formatDate(window.start)).font(.caption2).monospacedDigit().foregroundStyle(.secondary)
                            }
                            .fixedSize()
                        }
                    }
                    .frame(width: size.width, height: size.height)
                }

                readout
                    .frame(width: max((middle - Self.band / 2) * 1.35, 60))
                    .position(center)
                    .allowsHitTesting(false)

                DataScrubSurface(track: { place in
                    let next = place.flatMap { window(at: $0, center: center, outer: outer) }
                    DataScrubFeedback.step(from: held.map { AnyHashable($0) }, to: next.map { AnyHashable($0) })
                    held = next
                }, turns: { place in abs(hypot(place.x - center.x, place.y - center.y) - middle) <= 30 })
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .aspectRatio(dynamicTypeSize.isAccessibilitySize ? 1 : 1.12, contentMode: .fit)
        .frame(maxWidth: 420)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Five prayers round the day"))
        .accessibilityValue(day.windows.map { "\($0.title), \(settings.formatDate($0.start)) – \(settings.formatDate($0.end))" }.joined(separator: "; "))
    }

    private func window(at place: CGPoint, center: CGPoint, outer: CGFloat) -> String? {
        let out = hypot(place.x - center.x, place.y - center.y)
        guard out > 30, out < outer + 20 else { return nil }
        let date = day.date(atClockAngle: DialTurnSurface.angle(of: place, about: center))
        return day.windows.first { $0.contains(date) }?.id
    }

    /// The prayer that is on and how long is left of it; between sunrise and Dhuhr, how long until Dhuhr; under the
    /// finger, a prayer's own two times.
    private var readout: some View {
        let on = day.windows.first { $0.id == held } ?? day.windows.first { $0.contains(now) }
        let next = day.windows.first { $0.start > now }
        return VStack(spacing: 2) {
            if let on {
                words(on.title, paint: Self.paints[on.id],
                      big: PrayerYearView.duration((held == nil ? on.end.timeIntervalSince(now) : on.end.timeIntervalSince(on.start)) / 3600),
                      small: held == nil ? String(localized: "left, until \(settings.formatDate(on.end))")
                                         : SymbolNumber.rightToLeftLine("\(settings.formatDate(on.start)) – \(settings.formatDate(on.end))"))
            } else if let next {
                words(next.title, paint: Self.paints[next.id], big: PrayerYearView.duration(next.start.timeIntervalSince(now) / 3600),
                      small: String(localized: "until it begins"))
            }
        }
        .multilineTextAlignment(.center)
        .minimumScaleFactor(0.7)
        .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
        .insidePicture()
    }

    @ViewBuilder
    private func words(_ name: String, paint: Color?, big: String, small: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(paint ?? .secondary).frame(width: 8, height: 8)
            Text(name).font(.subheadline.weight(.semibold)).lineLimit(1)
        }
        Text(big).font(.title2.weight(.bold)).monospacedDigit().lineLimit(1)
        Text(small).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
    }
}

/// The ring's still part, drawn again only for another day, another size or another prayer under the finger.
private struct PrayerRingInk: View, Equatable {
    let day: SunDay
    let size: CGSize
    let outer: CGFloat, middle: CGFloat, band: CGFloat
    let held: String?
    /// The clock its hours are written on.
    private let clock = ClockFormat.style

    init(day: SunDay, size: CGSize, outer: CGFloat, middle: CGFloat, band: CGFloat, held: String?) {
        (self.day, self.size, self.outer, self.middle, self.band, self.held) = (day, size, outer, middle, band, held)
    }

    static func == (a: Self, b: Self) -> Bool {
        a.size == b.size && a.outer == b.outer && a.held == b.held && a.clock == b.clock && a.day.start == b.day.start
            && a.day.latitude == b.day.latitude && a.day.longitude == b.day.longitude
            && a.day.windows.map(\.start) == b.day.windows.map(\.start) && a.day.windows.map(\.end) == b.day.windows.map(\.end)
    }

    var body: some View {
        let center = CGPoint(x: size.width / 2, y: size.height / 2), inner = middle - band / 2
        ZStack {
            Canvas { context, _ in
                day.drawRing(in: context, center: center, radius: outer - 2, width: 4)
                var track = Path()
                track.addEllipse(in: CGRect(x: center.x - middle, y: center.y - middle, width: middle * 2, height: middle * 2))
                context.stroke(track, with: .color(.primary.opacity(0.07)), lineWidth: band)
                for window in day.windows {
                    let paint = FivePrayersRing.paints[window.id] ?? .accentColor, dim = held != nil && held != window.id
                    func arc(_ start: Date, _ end: Date) -> Path {
                        // A sliver of ground between two neighbours.
                        let from = day.clockAngle(start) + 0.7
                        var to = day.clockAngle(end) - 0.7
                        while to < from { to += 360 }
                        var path = Path()
                        path.addArc(center: center, radius: middle, startAngle: .degrees(from - 90), endAngle: .degrees(to - 90), clockwise: false)
                        return path
                    }
                    // Isha is best prayed before the middle of the night: past it, its arc is faint.
                    context.stroke(arc(window.start, window.end), with: .color(paint.opacity(window.fadesAt == nil ? (dim ? 0.3 : 1) : (dim ? 0.14 : 0.35))), lineWidth: band)
                    if let fades = window.fadesAt {
                        context.stroke(arc(window.start, fades), with: .color(paint.opacity(dim ? 0.3 : 1)), lineWidth: band)
                    }
                }
                for hour in 0..<24 {
                    let at = Double(hour - 12) / 24 * 360
                    var tick = Path()
                    tick.move(to: dialPoint(center, inner - 4, at))
                    tick.addLine(to: dialPoint(center, inner - (hour % 6 == 0 ? 10 : 6), at))
                    context.stroke(tick, with: .color(Color.secondary.opacity(hour % 6 == 0 ? 0.8 : 0.4)),
                                   style: StrokeStyle(lineWidth: hour % 6 == 0 ? 1.5 : 1, lineCap: .round))
                }
            }
            // Noon and midnight: the two hours that say which way up the ring is.
            ForEach([0, 12], id: \.self) { hour in
                Text(hour == 12 ? String(localized: "Noon") : String(localized: "Midnight"))
                    .font(.caption2).foregroundStyle(.secondary).fixedSize()
                    .position(dialPoint(center, inner - 20, Double(hour - 12) / 24 * 360))
            }
        }
        .insidePicture()
    }
}
#endif
