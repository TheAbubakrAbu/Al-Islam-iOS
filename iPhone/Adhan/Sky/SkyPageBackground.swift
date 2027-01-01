// The sky behind the whole Adhan tab (Abu, 2026-10-11: "a setting (off by default) to make the whole
// background of adhan tab sky color"). The same period gradient and stars the sky card paints,
// stretched under every row of the tab, only as light as the rows' white text can stand on, with the sun's
// own light over it: from above by day, along the foot of the page when it is low, on the side it rises or
// sets (`SkyPageLight`). The cards are made of the same sky (`SkyPageTone`).
// The weather greys the colours and hides the stars here, but its clouds, rain and snow stay on the
// card: behind the rows the clouds read as smudges and the rain ran through the words (Abu, 2026-12-21:
// "either include weather animating and moving in the background or get rid of it from the background and
// keep it in the solar countdown").
// `Settings.skyFillsAdhanTab` turns it on; AdhanView applies it through
// `skyPageFill(active:paused:)`, which also turns the rows to glass (`SkyPageCard`) and
// the list's content to the dark scheme.
#if os(iOS)
import SwiftUI

/// Where the light on the page comes from at a moment. It follows the sun through the day, so dragging the sun on
/// the countdown card moves the light over the whole tab.
struct SkyPageLight: Equatable {
    /// Across the page, 0 to 1: east on the left, as on the card.
    let x: CGFloat
    /// The sun high, the sun low or just gone, and neither.
    let day: Double, warmth: Double, night: Double

    /// How long before sunrise and after sunset the horizon is lit.
    private static let twilight: TimeInterval = 80 * 60

    init(moment: Date, sunrise: Date?, sunset: Date?) {
        guard let sunrise, let sunset, sunrise < sunset else {
            (x, day, warmth, night) = (0.5, 0, 0, 1)
            return
        }
        func ease(_ value: Double) -> Double { let t = min(max(value, 0), 1); return t * t * (3 - 2 * t) }
        let through = moment.timeIntervalSince(sunrise) / sunset.timeIntervalSince(sunrise)
        if (0...1).contains(through) {
            let height = sin(.pi * through)
            x = 0.12 + 0.76 * through
            warmth = 1 - ease(height / 0.85)
            day = ease(height / 0.15) * (1 - 0.8 * warmth)
        } else {
            let gap = through < 0 ? sunrise.timeIntervalSince(moment) : moment.timeIntervalSince(sunset)
            x = through < 0 ? 0.12 : 0.88
            warmth = 1 - ease(gap / Self.twilight)
            day = 0
        }
        night = through < 0 || through > 1 ? 1 - warmth : 0
    }
}

struct SkyPageBackground: View {
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var scrubber = DayScrubber.shared
    @Environment(\.appearance) private var appearance
    @Environment(\.scenePhase) private var scenePhase
    #if HAS_WEATHER
    @ObservedObject private var weatherStore = SkyWeatherStore.shared
    #endif

    /// True while another tab is in front: the stars' twinkle pauses, as on the card.
    let paused: Bool

    @State private var clockAnchor = Date()

    init(paused: Bool) {
        self.paused = paused
        // The cards' first frame is already the sky's.
        SkyPageTone.shared.start { Self.card(colors(at: SkyView.effectiveNow(Date()))) }
    }

    private static func card(_ colors: [Color]) -> (Color, Double) {
        let card = SkyGradient.pageCard(colors)
        return (SkyGradient.color(card.tone), card.opacity)
    }

    private var weather: SkyWeather? {
        #if HAS_WEATHER
        return weatherStore.freshWeather
        #else
        return nil
        #endif
    }

    private func colors(at moment: Date) -> [Color] {
        settings.skyGradientColors(forPrayer: settings.skyPeriodName(at: moment), weather: weather)
    }

    var body: some View {
        let interval: TimeInterval = appearance.isReducedTier ? 300 : 60
        TimelineView(.periodic(from: clockAnchor, by: interval)) { context in
            frame(now: SkyView.effectiveNow(context.date))
        }
        .onAppear { clockAnchor = Date() }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func frame(now: Date) -> some View {
        // The dragged moment, like the card: scrubbing the sun recolors the whole page with it.
        let moment = scrubber.scrubbedDate ?? now
        let period = settings.skyPeriodName(at: moment)
        let weather = self.weather
        let colors = settings.skyGradientColors(forPrayer: period, weather: weather)
        let clarity = weather?.look.starFactor ?? 1
        let starOpacity = SkyStars.opacity(forPeriod: period) * clarity
        // The full table: a traveler's has no Maghrib of its own to set the sun at.
        let table = settings.getPrayerTimes(for: moment, fullPrayers: true)
        let light = SkyPageLight(moment: moment, sunrise: table?.first { $0.nameTransliteration == "Shurooq" }?.time,
                                 sunset: table?.first { $0.nameTransliteration == "Maghrib" }?.time)
        let paused = paused || scenePhase != .active
        let tintKey = "\(period ?? "")|\(weather?.look.signature ?? "")"

        return ZStack {
            Group {
                SkyGradient.page(colors)

                SkyPageGlow(light: light, clarity: clarity, foot: SkyGradient.color(SkyGradient.pageGlow(colors)))
            }
            .animation(.easeInOut(duration: scrubber.isScrubbing ? 0.2 : 1.0), value: tintKey)
            .animation(.easeInOut(duration: 0.25), value: settings.skyGradientsJSON)

            StarFieldView(opacity: starOpacity, moment: moment, paused: paused)
        }
        .onAppear { SkyPageTone.shared.wear(Self.card(colors)) }
        // The moment is read here, not taken from `now`: these closures are the ones made at the tick BEFORE
        // the change, and their `now` is that tick's. When the period turned over with the clock, the old
        // minute was still in the old period, so the cards kept its colour until the tab next appeared
        // (found 2026-12-24).
        .onChange(of: tintKey) { _ in
            SkyPageTone.shared.wear(Self.card(self.colors(at: scrubber.scrubbedDate ?? SkyView.effectiveNow(Date()))))
        }
        .onChange(of: settings.skyGradientsJSON) { _ in
            SkyPageTone.shared.wear(Self.card(self.colors(at: scrubber.scrubbedDate ?? SkyView.effectiveNow(Date()))))
        }
    }
}

/// The page's light. Four soft gradients that never change, only slide and fade, so a drag costs no drawing.
private struct SkyPageGlow: View {
    let light: SkyPageLight
    /// What the weather leaves of it (`SkyWeatherLook.starFactor`).
    let clarity: Double
    /// The colour of a low sun's light (`SkyGradient.pageGlow`).
    let foot: Color

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width, height = geo.size.height
            ZStack {
                // The day's, from over the top.
                patch(Color(red: 0.80, green: 0.93, blue: 1).opacity(0.30), Color(red: 0.70, green: 0.88, blue: 1).opacity(0.10))
                    .frame(width: width * 2.6, height: height * 0.80)
                    .position(x: width * light.x, y: height * -0.04)
                    .opacity(light.day * clarity)
                // A low sun's, along the foot.
                patch(foot.opacity(0.74), Color(red: 1, green: 0.55, blue: 0.42).opacity(0.28))
                    .frame(width: width * 2.4, height: height * 0.92)
                    .position(x: width * light.x, y: height * 1.05)
                    .opacity(light.warmth * clarity)
                // The night's own: blue off the horizon, and violet across from it.
                patch(Color(red: 0.34, green: 0.44, blue: 0.95).opacity(0.30), Color(red: 0.34, green: 0.44, blue: 0.95).opacity(0.13))
                    .frame(width: width * 2.2, height: height * 0.90)
                    .position(x: width * 0.3, y: height * 1.04)
                    .opacity(light.night * clarity)
                patch(Color(red: 0.55, green: 0.34, blue: 0.90).opacity(0.22), Color(red: 0.55, green: 0.34, blue: 0.90).opacity(0.10))
                    .frame(width: width * 1.7, height: height * 0.70)
                    .position(x: width * 0.95, y: height * 0.30)
                    .opacity(light.night * clarity)
            }
            .frame(width: width, height: height)
            .clipped()
        }
        // East is on the left in every language, as on the card.
        .environment(\.layoutDirection, .leftToRight)
    }

    private func patch(_ middle: Color, _ halfway: Color) -> some View {
        EllipticalGradient(colors: [middle, halfway, .clear], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
    }
}

extension View {
    /// The Adhan tab's whole-tab sky: `SkyPageBackground` under the List, every row on the sky's
    /// glass and the list's content in the dark scheme, with the navigation bar's title to match.
    /// Apply it to the List BEFORE `applyConditionalListStyle()` (so the sky sits over the reading
    /// theme's ground) and keep the sheets outside it: the dark scheme is set on the list's CONTENT
    /// through `skyPageContent`, never on the List itself, or every sheet presented from the tab would
    /// inherit it.
    @ViewBuilder
    func skyPageFill(active: Bool, paused: Bool) -> some View {
        if active {
            self
                .background(SkyPageBackground(paused: paused))
                .modifier(SkyPageToolbar())
        } else {
            self
        }
    }

    /// The content half of `skyPageFill`: the rows' glass and the dark scheme, on the Group inside
    /// the List. `scheme` is the scheme the content keeps when the sky is off.
    func skyPageContent(active: Bool, scheme: ColorScheme) -> some View {
        self
            .environment(\.skyPageFill, active)
            .environment(\.colorScheme, active ? .dark : scheme)
    }
}

/// The navigation bar over the page sky: its title in white, since the bar blends into the sky, the phone's clock with
/// it, and the rows fading out under it rather than cut by a line across the picture.
private struct SkyPageToolbar: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .toolbarColorScheme(.dark, for: .navigationBar)
                .background(WhiteClock().accessibilityHidden(true))
                .scrollEdgeEffectStyle(.soft, for: .top)
        } else if #available(iOS 16.0, *) {
            content
                .toolbarColorScheme(.dark, for: .navigationBar)
                .background(WhiteClock().accessibilityHidden(true))
        } else {
            content
        }
    }
}

/// White for the phone's clock and battery while the page it stands in is in front.
///
/// Left to itself iOS 26 and later goes by how light the picture behind them is, and holds on to what it last chose: over
/// a day's sky they were black after a light tab and white after a dark one, under a title that is always white. UIKit's
/// way is for the navigation controller to pass the question to the page on top. SwiftUI's never does, so it is taught
/// to for a page that asks, and answers for itself everywhere else. Were that ever to stop working, iOS would choose again.
struct WhiteClock: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Page { Page() }
    func updateUIViewController(_ page: Page, context: Context) {}

    final class Page: UIViewController {
        private static let teachNavigation: Void = {
            let navigation = UINavigationController.self
            guard let own = class_getInstanceMethod(navigation, #selector(getter: UIViewController.childForStatusBarStyle)),
                  let asking = class_getInstanceMethod(navigation, #selector(UINavigationController.pageForStatusBarStyle)) else { return }
            method_exchangeImplementations(own, asking)
        }()

        init() {
            Self.teachNavigation
            super.init(nibName: nil, bundle: nil)
        }

        required init?(coder: NSCoder) { nil }

        override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

        override func viewDidLoad() {
            super.viewDidLoad()
            view.isUserInteractionEnabled = false
        }

        /// The sky can start filling the page while it is already in front.
        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            setNeedsStatusBarAppearanceUpdate()
        }
    }
}

private extension UINavigationController {
    /// The page on top's own `WhiteClock`, or what this controller would have said. (The two methods have changed
    /// places, so the call at the end is UIKit's.)
    @objc func pageForStatusBarStyle() -> UIViewController? {
        func clock(in screen: UIViewController) -> UIViewController? {
            screen is WhiteClock.Page ? screen : screen.children.lazy.compactMap(clock).first
        }
        return topViewController.flatMap(clock) ?? pageForStatusBarStyle()
    }
}
#endif
