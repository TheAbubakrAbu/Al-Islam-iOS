#if os(iOS)
import SwiftUI

// The day as a ring for the pages about worship at its times (Abu, 2026-12-16): Dhikr's set times and the
// times a dua is answered, laid on today's own prayer times.

// MARK: - Today's times

/// Today's prayer times as the ring needs them. With no place set it is an ordinary day, and says so.
struct WorshipDay: Equatable {
    var fajr, sunrise, dhuhr, asr, maghrib, isha, lastThird: Date
    var isExample = false

    var prayers: [(name: String, time: Date)] {
        [("Fajr".prayerDisplay, fajr), ("Dhuhr".prayerDisplay, dhuhr), ("Asr".prayerDisplay, asr),
         ("Maghrib".prayerDisplay, maghrib), ("Isha".prayerDisplay, isha)]
    }

    static func today(_ now: Date = Date()) -> WorshipDay {
        #if HAS_ADHAN
        let settings = Settings.shared
        if let here = settings.currentLocation, let prayers = settings.getPrayerTimes(for: now, fullPrayers: true) {
            func time(_ name: String) -> Date? { prayers.first { $0.nameTransliteration == name }?.time }
            let night = settings.optionalPrayers(for: now, at: here, duha: false, islamicMidnight: false, lastThird: true)
            // Fridays call Dhuhr Jumuah.
            if let fajr = time("Fajr"), let sunrise = time("Shurooq"), let dhuhr = time("Dhuhr") ?? time("Jumuah") ?? time("Jumu\u{2019}ah") ?? time("Jumu'ah"),
               let asr = time("Asr"), let maghrib = time("Maghrib"), let isha = time("Isha"), let third = night.first?.time {
                return WorshipDay(fajr: fajr, sunrise: sunrise, dhuhr: dhuhr, asr: asr, maghrib: maghrib, isha: isha, lastThird: third)
            }
        }
        #endif
        let start = Calendar.current.startOfDay(for: now)
        func at(_ hour: Double) -> Date { start.addingTimeInterval(hour * 3600) }
        return WorshipDay(fajr: at(5), sunrise: at(6.4), dhuhr: at(12.2), asr: at(15.6), maghrib: at(18.1), isha: at(19.5), lastThird: at(1.4), isExample: true)
    }
}

// MARK: - A moment

/// A stretch of the day, or points in it, that worship belongs to.
struct WorshipMoment: Identifiable {
    let id: String
    let title: String
    let color: Color
    /// Stretches from a start to an end; one past midnight runs round the foot of the ring.
    var spans: [(start: Date, end: Date)] = []
    var points: [Date] = []

    /// "5:02 AM to 6:24 AM", or nothing for points.
    var hours: String? {
        guard let span = spans.first else { return nil }
        return String(localized: "\(Settings.shared.formatDate(span.start)) to \(Settings.shared.formatDate(span.end))")
    }
}

// MARK: - The ring

/// Twenty-four hours round, noon at the top and midnight at the foot as on the Adhan tab's own dial: day
/// and night on the ring, the five prayers named outside it, and each moment an arc inside. A finger on
/// the ring reads out the hour and what belongs to it.
struct WorshipDial: View {
    let day: WorshipDay
    let moments: [WorshipMoment]
    var now = Date()

    @Environment(\.appearance) private var appearance
    @State private var chosen: Double?

    /// Degrees clockwise from the top, noon at zero.
    static func angle(_ date: Date) -> Double {
        let parts = Calendar.current.dateComponents([.hour, .minute, .second], from: date)
        let hours = Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60 + Double(parts.second ?? 0) / 3600
        return (hours / 24 * 360 + 180).truncatingRemainder(dividingBy: 360)
    }

    private static func holds(_ moment: WorshipMoment, _ angle: Double) -> Bool {
        moment.spans.contains { span in
            let start = Self.angle(span.start), length = (Self.angle(span.end) - start + 360).truncatingRemainder(dividingBy: 360)
            return (angle - start + 360).truncatingRemainder(dividingBy: 360) <= length
        } || moment.points.contains { abs((angle - Self.angle($0) + 540).truncatingRemainder(dividingBy: 360) - 180) < 4 }
    }

    var body: some View {
        let nowAngle = Self.angle(now), shown = chosen ?? nowAngle
        // The foot of the ring is the foot of the picture, except where a late Isha or an early Fajr stands under it.
        let lowest = day.prayers.map { -cos(Self.angle($0.time) * .pi / 180) }.max() ?? 0
        HeightFromWidth(height: {
            let side = min($0, 340)
            return side / 2 + max(side * 0.397, lowest * side * 0.433 + 14) + 6
        }) {
            GeometryReader { geometry in
                let side = min(geometry.size.width, 340), middle = CGPoint(x: side / 2, y: side / 2), ring = side * 0.345
                ZStack {
                    WorshipDialInk(day: day, moments: moments, ring: ring).equatable()
                    ForEach(day.prayers, id: \.name) { prayer in
                        let turn = Self.angle(prayer.time) * .pi / 180
                        VStack(spacing: 0) {
                            Text(prayer.name).font(.system(size: 11, weight: .bold))
                            Text(Settings.shared.formatDate(prayer.time)).font(.system(size: 9.5)).monospacedDigit().foregroundStyle(.secondary)
                        }
                        .fixedSize()
                        .position(x: middle.x + sin(turn) * (ring + side * 0.112), y: middle.y - cos(turn) * (ring + side * 0.088))
                    }
                    // Where the finger is, or now.
                    Circle().fill(Color.white).frame(width: 15, height: 15)
                        .overlay(Circle().strokeBorder(appearance.accent, lineWidth: 4))
                        .shadow(color: .black.opacity(0.3), radius: 2)
                        .position(x: middle.x + sin(shown * .pi / 180) * ring, y: middle.y - cos(shown * .pi / 180) * ring)
                    centre(shown).frame(width: ring * 1.24)
                    PictureScrub<Int>(find: { point in
                        let dx = point.x - middle.x, dy = point.y - middle.y
                        guard hypot(dx, dy) > ring * 0.45 else { return nil }
                        let turn = (atan2(dx, -dy) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
                        // Five minutes at a time.
                        return PictureSpot(id: Int((turn / 1.25).rounded()) % 288, frame: .zero)
                    }, callout: { _ in nil }, tap: { chosen = Double($0) * 1.25 }, reached: { chosen = Double($0) * 1.25 }, ringed: false)
                }
                .frame(width: side, height: side)
                .frame(maxWidth: .infinity)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Today, as a ring of twenty-four hours"))
        .accessibilityValue(moments.map { [$0.title, $0.hours].compactMap { $0 }.joined(separator: ", ") }.joined(separator: ". "))
    }

    private func centre(_ angle: Double) -> some View {
        let held = moments.filter { Self.holds($0, angle) }
        let minutes = Int((((angle + 180).truncatingRemainder(dividingBy: 360)) / 360 * 1440).rounded())
        // By the hour and minute on the clock: as minutes added to midnight, every time after the change
        // read an hour off on the day the clocks change (2026-12-25).
        let clock = min(max(minutes, 0), 1439)
        let midnight = Calendar.current.startOfDay(for: now)
        let time = Calendar.current.date(bySettingHour: clock / 60, minute: clock % 60, second: 0, of: midnight)
            ?? midnight.addingTimeInterval(Double(clock) * 60)
        return VStack(spacing: 3) {
            Text(chosen == nil ? String(localized: "Now") : Settings.shared.formatDate(time))
                .font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(.secondary)
            if held.isEmpty {
                Text("Any time").font(.headline)
            } else {
                ForEach(held.prefix(2)) { moment in
                    Text(moment.title).font(.headline).foregroundStyle(moment.color).lineLimit(2).minimumScaleFactor(0.7)
                }
            }
        }
        .multilineTextAlignment(.center)
        .allowsHitTesting(false)
    }
}

private struct WorshipDialInk: View, Equatable {
    let day: WorshipDay
    let moments: [WorshipMoment]
    let ring: CGFloat

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.day == rhs.day && lhs.ring == rhs.ring && lhs.moments.map(\.id) == rhs.moments.map(\.id) }

    var body: some View {
        Canvas { context, size in
            let middle = CGPoint(x: size.width / 2, y: size.height / 2)
            func arc(_ from: Double, _ to: Double, _ radius: CGFloat) -> Path {
                var path = Path()
                let sweep = (to - from + 360).truncatingRemainder(dividingBy: 360)
                path.addArc(center: middle, radius: radius, startAngle: .degrees(from - 90), endAngle: .degrees(from + sweep - 90), clockwise: false)
                return path
            }
            let fajr = WorshipDial.angle(day.fajr), sunrise = WorshipDial.angle(day.sunrise), maghrib = WorshipDial.angle(day.maghrib), isha = WorshipDial.angle(day.isha)
            let band = StrokeStyle(lineWidth: size.width * 0.052)
            context.stroke(arc(isha, fajr, ring), with: .color(Color(red: 0.17, green: 0.20, blue: 0.42)), style: band)
            context.stroke(arc(fajr, sunrise, ring), with: .color(Color(red: 0.62, green: 0.44, blue: 0.62)), style: band)
            context.stroke(arc(sunrise, maghrib, ring), with: .color(Color(red: 0.42, green: 0.66, blue: 0.90)), style: band)
            context.stroke(arc(maghrib, isha, ring), with: .color(Color(red: 0.78, green: 0.45, blue: 0.38)), style: band)
            for hour in 0 ..< 24 {
                let turn = Double(hour) * 15 * .pi / 180, long = hour.isMultiple(of: 6)
                var tick = Path()
                tick.move(to: CGPoint(x: middle.x + sin(turn) * (ring + size.width * 0.034), y: middle.y - cos(turn) * (ring + size.width * 0.034)))
                tick.addLine(to: CGPoint(x: middle.x + sin(turn) * (ring + size.width * (long ? 0.052 : 0.044)), y: middle.y - cos(turn) * (ring + size.width * (long ? 0.052 : 0.044))))
                context.stroke(tick, with: .color(.primary.opacity(long ? 0.5 : 0.2)), lineWidth: 1)
            }
            for moment in moments {
                for span in moment.spans {
                    context.stroke(arc(WorshipDial.angle(span.start), WorshipDial.angle(span.end), ring - size.width * 0.052), with: .color(moment.color), style: StrokeStyle(lineWidth: size.width * 0.026, lineCap: .round))
                }
                for point in moment.points {
                    let turn = WorshipDial.angle(point) * .pi / 180
                    let spot = CGPoint(x: middle.x + sin(turn) * (ring - size.width * 0.052), y: middle.y - cos(turn) * (ring - size.width * 0.052))
                    context.fill(Path(ellipseIn: CGRect(x: spot.x - 6, y: spot.y - 6, width: 12, height: 12)), with: .color(moment.color))
                }
            }
        }
    }
}

// MARK: - Small pieces

/// A citation that opens its source, in a caption's size.
struct PictureSource: View {
    let target: DuaSourceTarget
    let cite: String

    init(_ link: String, _ cite: String) {
        target = link.hasPrefix("quran:") ? .quran(reference: String(link.dropFirst(6))) : .shelf(link: link, cite: cite)
        self.cite = cite
    }

    var body: some View {
        DuaSourceButton(target: target) { Text(verbatim: Self.shown(cite)).font(.caption) }
    }

    /// The citation in the reader's own script: "Abu Dawud 871, Sahih" is "أبو داود ٨٧١، صحيح" in Arabic. The
    /// other languages keep the collectors in Latin letters, as every citation in the app does, and use their own
    /// word for the Quran.
    static func shown(_ cite: String) -> String {
        guard AppLanguage.isArabicScript else {
            return cite.hasPrefix("Quran ") ? String(localized: "Quran") + cite.dropFirst(5) : cite
        }
        let names: [(String, String, String)] = [
            ("Musnad Ahmad", "مسند أحمد", "مسند احمد"), ("Abū Dāwūd", "أبو داود", "ابو داؤد"), ("Tirmidhī", "الترمذي", "ترمذی"),
            ("Ibn Mājah", "ابن ماجه", "ابن ماجہ"), ("Nasāʾī", "النسائي", "نسائی"), ("Bukhārī", "البخاري", "بخاری"), ("Muslim", "مسلم", "مسلم"),
            ("Quran", "القرآن", "قرآن"), ("Sahih", "صحيح", "صحیح"), ("Hasan", "حسن", "حسن"), (", ", "، ", "، "), ("; ", "؛ ", "؛ "),
        ]
        return names.reduce(cite) { $0.replacingOccurrences(of: $1.0, with: AppLanguage.isUrdu ? $1.2 : $1.1) }.localizedDigits.interfaceParagraph
    }
}

/// How many times something is said, as that many dots, twenty-five to a line.
struct CountDots: View {
    let count: Int
    let color: Color
    private static let step: CGFloat = 6

    var body: some View {
        let lines = (count + 24) / 25
        Canvas { context, size in
            let mirrored = context.environment.layoutDirection == .rightToLeft
            for index in 0 ..< count {
                let x = CGFloat(index % 25) * Self.step, y = CGFloat(index / 25) * Self.step
                context.fill(Path(ellipseIn: CGRect(x: mirrored ? size.width - x - 4.5 : x, y: y, width: 4.5, height: 4.5)), with: .color(color))
            }
        }
        .frame(width: 25 * Self.step, height: CGFloat(lines) * Self.step)
        .accessibilityHidden(true)
    }
}
#endif
