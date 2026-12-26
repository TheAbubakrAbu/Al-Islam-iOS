#if os(watchOS)
import SwiftUI

/// The watch's sky card: the countdown to the next prayer inside the day's own arc, first on the Adhan
/// tab. It is the phone's `SkyView` cut to what a raised wrist asks for.
///
/// Top line: the next prayer and its time. Under it the arc, sunrise to sunset by day and sunset to
/// sunrise by night, with the sun (or tonight's moon) where it is, a dot for each prayer, and the time
/// left standing inside it. The line the arc stands on is the progress from this prayer to the next.
/// The prayer it is now is the lit tile right under the card, and tonight's moon stands beside the
/// Hijri date (`AdhanView.watchPlaceCard`), so the card says neither. Until 2026-12-15 the countdown was
/// a card of its own under the prayer times, with the arc as a strip inside it, and neither was on the
/// first screen; now the card and all six prayers fit on it.
///
/// Press and hold, then slide, to move the sun: the card names the prayer and the time under the finger
/// and the prayer tiles follow. It is a hold because the card is now where a thumb lands to scroll the
/// tab or turn to the next one, which the old strip's touch-down drag would have taken.
struct WatchSkyCard: View {
    let next: Prayer
    let nextName: String
    /// 0...1 through the current prayer's time, refreshed by `PrayerCountdown`.
    let progress: Double

    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    /// The shared scrub model (the phone's sky uses it too). The watch is its own process, so the two
    /// never meet.
    @ObservedObject private var scrubber = DayScrubber.shared
    /// True while a finger holds the sun. A `@GestureState`, so it falls back by itself however the hold
    /// ends: `onEnded` is not called for a touch the system takes away (a palm over the screen, a
    /// notification, the wrist going down), and the card then stayed on a frozen clock time, its tiles
    /// lit for that time, until the next hold and release (2026-12-25).
    @GestureState private var holdsTheSun = false

    /// Tall enough that the digits stand under the curve with air on both sides (Abu, 2026-12-22: "not
    /// much horizontal padding between countdown and the solar graph").
    private static let arcHeight: CGFloat = WatchScreen.isNarrow ? 42 : 50
    /// The digits' own height at the reader's text size, which decides how wide the arc is beside them.
    @ScaledMetric(relativeTo: .title3) private var digitHeight: CGFloat = 14

    /// Re-drawn every minute: the sun crosses the card in hours, and the digits tick by themselves.
    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            card(now: context.date)
        }
    }

    private func card(now: Date) -> some View {
        let shown = scrubber.scrubbedDate ?? now
        let arc = DayArc(around: now, settings: settings)
        let period = settings.skyPeriodName(at: shown)

        return VStack(spacing: 1) {
            titleLine

            ZStack(alignment: .bottom) {
                if let arc {
                    SkyArc(arc: arc, date: shown)
                        .contentShape(Rectangle())
                        .accessibilityHidden(true)
                }

                GeometryReader { geo in
                    digits(shown: shown)
                        .padding(.horizontal, arc == nil ? 4 : SkyArc.inset(besideDigits: digitHeight, in: geo.size))
                        .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
                        // The line's own descent is empty under digits: they stand just off the horizon.
                        .offset(y: 2)
                }
            }
            .frame(height: Self.arcHeight)
            .overlay {
                if let arc { scrubSurface(arc: arc, now: now) }
            }

            progressLine
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .background(ground(period: period, isNight: arc?.isNight ?? false))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .environment(\.colorScheme, .dark)
        .animation(.easeInOut(duration: 0.15), value: scrubber.isScrubbing)
        .animation(.easeInOut(duration: 0.4), value: period)
    }

    /// The next prayer and its time; while the sun is being moved, the prayer under the finger.
    private var titleLine: some View {
        let preview = scrubber.previewPrayer
        let name = preview?.displayName ?? nextName
        return HStack(spacing: 4) {
            Image(systemName: (preview ?? next).image)
                .font(.caption2.weight(.semibold))
                .accessibilityHidden(true)

            Text(name)
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Spacer(minLength: 4)

            ClockText((preview ?? next).time, period: .small)
                .font(.caption2.monospacedDigit())
                .opacity(0.9)
                .lineLimit(1)
                .fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func digits(shown: Date) -> some View {
        Group {
            if scrubber.isScrubbing {
                Text(settings.formatDate(shown))
            } else {
                Text(next.time, style: .timer)
            }
        }
        .font(.system(.title3, design: .rounded).monospacedDigit().weight(.bold))
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
    }

    /// The arc's horizon, and how far the current prayer's time has run.
    private var progressLine: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.24))
                Capsule()
                    .fill(.white)
                    .frame(width: max(3, geo.size.width * min(max(progress, 0), 1)))
            }
        }
        .frame(height: 3)
        .accessibilityElement()
        .accessibilityLabel("Progress until \(nextName)")
        .accessibilityValue("\(Int((min(max(progress, 0), 1) * 100).rounded()))%")
    }

    /// The reader's own sky colours for the period the sky is really in (past Isha it is Isha's even
    /// while a traveler's list says Maghrib/Isha), dimmed a little so white reads on a midday blue.
    private func ground(period: String?, isNight: Bool) -> some View {
        ZStack {
            LinearGradient(colors: settings.skyGradientColors(forPrayer: period), startPoint: .top, endPoint: .bottom)
            LinearGradient(colors: [.black.opacity(0.12), .black.opacity(0.30)], startPoint: .top, endPoint: .bottom)
            if isNight { NightStars() }
        }
    }

    // MARK: Moving the sun

    private func scrubSurface(arc: DayArc, now: Date) -> some View {
        GeometryReader { geo in
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    LongPressGesture(minimumDuration: 0.2)
                        .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .local))
                        .updating($holdsTheSun) { value, held, _ in
                            if case .second(true, _) = value { held = true }
                        }
                        .onChanged { value in
                            guard case .second(true, let drag?) = value else { return }
                            if !scrubber.isScrubbing {
                                settings.hapticFeedback()
                                scrubber.begin(timeline: settings.getPrayerTimes(for: now, fullPrayers: true) ?? [])
                            }
                            let x = min(max(drag.location.x / max(geo.size.width, 1), 0), 1)
                            scrubber.scrub(to: arc.date(at: x))
                        }
                        .onEnded { _ in scrubber.end() }
                )
                .onChange(of: holdsTheSun) { held in
                    if !held, scrubber.isScrubbing { scrubber.end() }
                }
                .onDisappear {
                    if scrubber.isScrubbing { scrubber.end() }
                }
        }
        .accessibilityHidden(true)
    }
}

/// The half of the day a moment falls in: sunrise to sunset, or the night on either side of it.
struct DayArc {
    let start: Date
    let end: Date
    let isNight: Bool
    /// Each obligatory prayer inside the span, 0 at its start and 1 at its end. Fajr and Isha ride the
    /// night's arc, Dhuhr and Asr the day's.
    let prayers: [Double]

    /// nil where the day has no sunrise or sunset to hang an arc on.
    init?(around now: Date, settings: Settings) {
        let calendar = Calendar.current
        func table(_ offset: Int) -> [Prayer] {
            guard let day = calendar.date(byAdding: .day, value: offset, to: now) else { return [] }
            // The full list: while traveling, the combined one has no Maghrib row of its own.
            return settings.getPrayerTimes(for: day, fullPrayers: true) ?? []
        }
        func time(_ name: String, in table: [Prayer]) -> Date? {
            table.first { $0.nameTransliteration == name }?.time
        }

        let today = table(0)
        guard let sunrise = time("Shurooq", in: today), let sunset = time("Maghrib", in: today), sunrise < sunset else { return nil }

        var timeline = today
        if now < sunrise {
            let yesterday = table(-1)
            guard let before = time("Maghrib", in: yesterday) else { return nil }
            timeline += yesterday
            (start, end, isNight) = (before, sunrise, true)
        } else if now >= sunset {
            let tomorrow = table(1)
            guard let after = time("Shurooq", in: tomorrow) else { return nil }
            timeline += tomorrow
            (start, end, isNight) = (sunset, after, true)
        } else {
            (start, end, isNight) = (sunrise, sunset, false)
        }

        let span = end.timeIntervalSince(start)
        guard span > 0 else { return nil }
        let first = start
        prayers = timeline
            .filter { Settings.adhanEligiblePrayerNames.contains($0.nameTransliteration) }
            .map { $0.time.timeIntervalSince(first) / span }
            .filter { $0 >= 0 && $0 <= 1 }
    }

    /// Where a moment sits on the arc, resting at an end rather than flying off it.
    func fraction(of date: Date) -> Double {
        min(max(date.timeIntervalSince(start) / end.timeIntervalSince(start), 0), 1)
    }

    func date(at fraction: Double) -> Date {
        start.addingTimeInterval(fraction * end.timeIntervalSince(start))
    }
}

/// The arc itself: lit up to now and dashed after, a dot per prayer, and the sun or the moon on it.
private struct SkyArc: View {
    let arc: DayArc
    let date: Date

    var body: some View {
        GeometryReader { geo in
            let frame = Self.frame(in: geo.size)
            let fraction = arc.fraction(of: date)
            let body = Self.point(at: fraction, in: frame)

            ZStack(alignment: .topLeading) {
                Self.path(in: frame)
                    .fill(LinearGradient(colors: [.white.opacity(0.16), .white.opacity(0.02)],
                                         startPoint: .top, endPoint: .bottom))

                Self.path(in: frame)
                    .stroke(.white.opacity(0.42), style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [1.5, 3]))

                Self.path(in: frame)
                    .trim(from: 0, to: fraction)
                    .stroke(.white.opacity(0.85), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))

                // Under the sun, so it covers a prayer's dot as it reaches it.
                ForEach(arc.prayers.indices, id: \.self) { index in
                    Circle()
                        .fill(.white)
                        .frame(width: 4, height: 4)
                        .position(Self.point(at: arc.prayers[index], in: frame))
                }

                if arc.isNight {
                    MoonPhaseView(date: date, diameter: Self.moonSize)
                        .position(body)
                } else {
                    Circle()
                        .fill(RadialGradient(colors: [Self.sunColor(fraction).opacity(0.55), .clear],
                                             center: .center, startRadius: 2, endRadius: 14))
                        .frame(width: 28, height: 28)
                        .position(body)
                    Circle()
                        .fill(Self.sunColor(fraction))
                        .frame(width: 9, height: 9)
                        .position(body)
                }
            }
        }
        // Time runs left to right on the arc in every language, as it does on the phone's sky.
        .environment(\.layoutDirection, .leftToRight)
    }

    private static let moonSize: CGFloat = 11

    /// What the digits leave free on each side, so the sun or the moon passes them with a clear gap
    /// wherever it is: the arc is measured where its body would be level with the digits' top.
    static func inset(besideDigits height: CGFloat, in size: CGSize) -> CGFloat {
        let frame = frame(in: size)
        let descent: CGFloat = 3, gap: CGFloat = WatchScreen.isNarrow ? 5 : 8
        // Arabic, Urdu and the other digits with their own zero stand taller than the Western ones.
        let height = AppLanguage.localeZero == nil ? height : height * 1.1
        let level = min((descent + height + moonSize / 2) / max(frame.height, 1), 0.9)
        // The curve is a parabola standing on the card's horizon.
        let halfWidth = frame.width / 2 * (1 - level).squareRoot()
        return size.width / 2 - halfWidth + moonSize / 2 + gap
    }

    /// Room for the sun at the top of the arc and at either foot.
    private static func frame(in size: CGSize) -> CGRect {
        CGRect(x: 4, y: 5, width: size.width - 8, height: size.height - 5)
    }

    private static func path(in frame: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: frame.minX, y: frame.maxY))
            path.addQuadCurve(to: CGPoint(x: frame.maxX, y: frame.maxY), control: control(in: frame))
        }
    }

    /// A quadratic's top is halfway to its control point, so this puts the arc's top at the frame's.
    private static func control(in frame: CGRect) -> CGPoint {
        CGPoint(x: frame.midX, y: frame.minY - frame.height)
    }

    private static func point(at fraction: Double, in frame: CGRect) -> CGPoint {
        let t = min(max(fraction, 0), 1), rest = 1 - t
        let top = control(in: frame)
        return CGPoint(x: rest * rest * frame.minX + 2 * rest * t * top.x + t * t * frame.maxX,
                       y: rest * rest * frame.maxY + 2 * rest * t * top.y + t * t * frame.maxY)
    }

    /// Orange at either horizon, near white overhead (`SkyView.sunColor`'s formula).
    private static func sunColor(_ fraction: Double) -> Color {
        let height = 4 * fraction * (1 - fraction)
        return Color(red: 1, green: 0.66 + 0.28 * height, blue: 0.30 + 0.58 * height)
    }
}

/// A handful of still stars. Nothing moves: the wrist has no redraws to spend on a twinkle.
private struct NightStars: View {
    private static let stars: [(x: Double, y: Double, size: Double)] = [
        (0.05, 0.40, 1.2), (0.12, 0.13, 1.6), (0.21, 0.30, 1.0), (0.30, 0.07, 1.2), (0.42, 0.20, 0.9),
        (0.50, 0.05, 1.4), (0.61, 0.26, 1.0), (0.70, 0.10, 1.5), (0.79, 0.34, 1.1), (0.88, 0.17, 1.2),
        (0.95, 0.44, 1.5), (0.08, 0.66, 0.9), (0.92, 0.70, 1.0), (0.36, 0.36, 0.8),
    ]

    var body: some View {
        Canvas { context, size in
            for star in Self.stars {
                let rect = CGRect(x: star.x * size.width, y: star.y * size.height, width: star.size, height: star.size)
                context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.35 + star.size * 0.25)))
            }
        }
        .accessibilityHidden(true)
    }
}
#endif
