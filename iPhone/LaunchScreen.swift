import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Scales launch / splash hero UI on iPad so glows and icons fill the canvas.
enum LaunchScreenLayout {
    static func scale(for containerSize: CGSize) -> CGFloat {
        let d = min(containerSize.width, containerSize.height)
        #if os(iOS)
        if UIDevice.current.userInterfaceIdiom == .pad {
            return max(1.38, min(d / 410, 2.45))
        }
        #endif
        return 1.0
    }
}

/// Coordinates the "warm the main UI behind the launch screen, then reveal" hand-off.
///
/// The launch screen already has a quiet "hold on the logo and wait for init" phase; it now also waits for
/// `isWarm` before it plays its finale and hands off. `MainTabView` sets `isWarm` once it has built + retained
/// the heavy Quran tab (and the other tabs) and settled back on the Adhan landing tab - all behind the launch cover. Net effect: the
/// reveal happens only when everything is already built and on the right tab, so there's no tab flip and no
/// first-tap stall the user can see.
@MainActor
final class LaunchWarmup: ObservableObject {
    static let shared = LaunchWarmup()
    private init() {}

    /// A one-way flag with continuation-based waiters: `set()` resumes everyone parked in `wait`, and a
    /// waiter's own cap resumes it alone. No poll (the 20 ms sleep loop this replaces was a timer Low
    /// Power Mode throttles, which stretched the hold on the icon) and no task group: a group's `next()`
    /// and its teardown each cost a main-actor turn, and during the tab walk a turn is a whole tab
    /// realization (measured on the 17 Pro simulator: three such turns put the finale 650 ms after the
    /// warm signal). One resume, one turn.
    @MainActor
    private final class Gate {
        private(set) var isSet = false
        private var waiters: [UUID: CheckedContinuation<Void, Never>] = [:]

        func set() {
            guard !isSet else { return }
            isSet = true
            let parked = waiters
            waiters.removeAll()
            parked.values.forEach { $0.resume() }
        }

        func wait(maxWaitNanos: UInt64) async {
            if isSet { return }
            let id = UUID()
            await withCheckedContinuation { continuation in
                waiters[id] = continuation
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: maxWaitNanos)
                    guard let self, let parked = self.waiters.removeValue(forKey: id) else { return }
                    parked.resume()
                }
            }
        }
    }

    private let coverUpGate = Gate()
    private let warmGate = Gate()
    private let quranTabGate = Gate()

    @Published private(set) var isWarm = false
    /// The launch screen has appeared: the under-cover walk must not start before the cover's first
    /// frame (its first tab build would otherwise sit between the window and the icon).
    var isCoverUp: Bool { coverUpGate.isSet }
    /// The Quran tab has evaluated its first body behind the cover (list mode) or pushed its reader
    /// (page mode). `warmUnderCover` waits on this instead of a fixed settle, with the old sleep as
    /// the cap.
    var isQuranTabLaidOut: Bool { quranTabGate.isSet }

    func markCoverUp() { coverUpGate.set() }
    func markWarm() {
        LaunchClock.mark("warm")
        isWarm = true
        warmGate.set()
    }
    func markQuranTabLaidOut() { quranTabGate.set() }

    /// One gate for each of the light tabs (Hadith, Islam, Settings), by the tab's name: set when
    /// that tab's root has appeared, which the walk behind the cover waits for before it moves on.
    ///
    /// The walk used to give each of them one fixed frame (a 16 ms sleep) and go on to the next. But
    /// a selection only becomes a built tab at the next display update, and when the sleep came back
    /// first the walk had already selected the tab after it: the one before was never built, and its
    /// first real open paid for the whole tab in front of the reader (Abu, 2026-11-29: "Mad lag going
    /// opening settings for the first time idk why". A launch trace showed "light tabs walked" logged
    /// 128 ms BEFORE the Settings root's first body; only the wait for the Quran text that happened to
    /// follow gave that tab the time to build. Settings is last in the walk, so it lost most often.)
    private var tabGates: [String: Gate] = [:]

    private func tabGate(_ tab: String) -> Gate {
        if let gate = tabGates[tab] { return gate }
        let gate = Gate()
        tabGates[tab] = gate
        return gate
    }

    func markTabBuilt(_ tab: String) { tabGate(tab).set() }

    func waitUntilTabBuilt(_ tab: String, maxWaitNanos: UInt64) async {
        await tabGate(tab).wait(maxWaitNanos: maxWaitNanos)
    }

    /// The same pair for a two-column tab's RIGHT-HAND column (iPad and Mac, `DetailColumnGate`):
    /// set when that column's real content has appeared. Only the tab the app lands on is waited
    /// for, because only that one is built behind the cover.
    func markDetailBuilt(_ tab: String) { tabGate(tab + ".detail").set() }

    func waitUntilDetailBuilt(_ tab: String, maxWaitNanos: UInt64) async {
        await tabGate(tab + ".detail").wait(maxWaitNanos: maxWaitNanos)
    }

    /// Await `isWarm`, but never block the launch longer than `maxWaitNanos` (a safety cap so a failed warm can
    /// never strand the user on the launch screen).
    func waitUntilWarm(maxWaitNanos: UInt64) async {
        await warmGate.wait(maxWaitNanos: maxWaitNanos)
    }

    func waitUntilQuranTabLaidOut(maxWaitNanos: UInt64) async {
        await quranTabGate.wait(maxWaitNanos: maxWaitNanos)
    }

    func waitUntilCoverUp(maxWaitNanos: UInt64) async {
        await coverUpGate.wait(maxWaitNanos: maxWaitNanos)
    }
}

/// iPad and Mac: a two-column tab's RIGHT-HAND column is built when the reader first opens that tab,
/// not behind the launch cover.
///
/// The Quran, Hadith, Islam and Settings tabs are split views there, and the walk behind the cover
/// used to build both columns of each: the last-read surah's reader, the last-read hadith chapter,
/// an Islam page and a Settings page, none of which the iPhone builds at launch. That was 0.9 to
/// 2.3 s of main thread before the reveal on an iPad Pro simulator (Performance Guide, section 23),
/// spent on screens the reader may never open that session, and the Mac's launch was the one Abu
/// called "mad lag" (2026-12-12). His call on moving them, 2026-12-13: "I think it's fine to let
/// them open".
///
/// So the walk builds each tab's sidebar only. `DeferredDetailColumn` stands a blank column on the
/// same ground in the split view until the tab's gate opens, and `MainTabView` opens it: behind the
/// cover for the tab the app lands on (the first screen is whole at the reveal), and for every other
/// tab a frame after it is first selected, so the switch itself lands at once and the right-hand
/// column follows it. One gate a tab, opened once, never closed.
@MainActor
final class DetailColumnGate: ObservableObject {
    static let quran = DetailColumnGate(tab: "quran")
    static let hadith = DetailColumnGate(tab: "hadith")
    static let islam = DetailColumnGate(tab: "islam")
    static let settings = DetailColumnGate(tab: "settings")

    /// The tab's name, for the launch marks and for `LaunchWarmup.markDetailBuilt`.
    let tab: String
    @Published private(set) var isOpen = false
    /// The split view has shown its stand-in, so there IS a column to wait for. Never set on an
    /// iPhone or in a narrow iPad window: the tab is one stack there and nothing reads the gate.
    private(set) var isHeldBack = false

    private init(tab: String) {
        self.tab = tab
        #if DEBUG
        // "-detailColumnsAtLaunch": every gate open from the start, which is the launch as it was
        // before 2026-12-13 (both columns of every tab built behind the cover). It lets the two be
        // measured against each other in ALTERNATING launches of one build, the only comparison
        // that holds on a busy Mac (Performance Guide, section 23).
        if ProcessInfo.processInfo.arguments.contains("-detailColumnsAtLaunch") { isOpen = true }
        #endif
    }

    func open() {
        guard !isOpen else { return }
        LaunchClock.mark("\(tab) detail column asked for")
        isOpen = true
    }

    fileprivate func noteHeldBack() { isHeldBack = true }
}

#if os(iOS)
/// The detail closure of a two-column tab's split view: the tab's real right-hand column once its
/// gate is open, a blank column on the same ground until then (`DetailColumnGate`).
///
/// The one view that observes the gate, so opening it re-evaluates this column and never the tab
/// around it. No progress view while it waits: the column is a frame from being asked for, and a
/// spinner that flashes for that long reads as a glitch.
struct DeferredDetailColumn<Content: View>: View {
    @ObservedObject var gate: DetailColumnGate
    @ViewBuilder var content: () -> Content

    var body: some View {
        if gate.isOpen {
            content()
                .onAppear {
                    #if DEBUG
                    LaunchClock.markOnce("\(gate.tab) detail column up")
                    #endif
                    LaunchWarmup.shared.markDetailBuilt(gate.tab)
                }
        } else {
            // The ground every detail screen stands on (and the Now Playing bar, which the sidebar
            // leaves to this column), so the content arrives on it instead of replacing a bare one.
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .applyConditionalListStyle()
                .onAppear { gate.noteHeldBack() }
        }
    }
}
#endif

struct LaunchScreen: View {
    /// The accent and colour scheme come from the appearance environment (injected at the root, so the
    /// cover has them on its first frame); observing Settings re-evaluated the cover's blurred gradient
    /// tree on every publish of the launch window (the first fetch writes several) (Phase 10.4).
    @Environment(\.appearance) private var appearance
    // Note: QuranData / QuranPlayer / NamesViewModel are intentionally NOT observed here. They publish
    // frequently while loading (load-state changes, the 6k-entry verse index, player/names state), and
    // observing them would re-render the launch screen mid-animation - the source of the startup chop.
    // Readiness is awaited via the `.shared` singletons below, which doesn't subscribe to their changes.
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.customColorScheme) private var customColorScheme

    @Binding var isLaunching: Bool

    // Initial state = a plain background with the Al-Islam icon already at rest: no gradient, no glow, no
    // motion. Everything heavy loads during the quiet "hold" below; the gradient / rings / companion apps are
    // only brought in for the finale once the app is fully ready - so nothing animates while the CPU is busy.
    @State private var size = 0.9
    @State private var opacity = 1.0
    @State private var gradientSize: CGFloat = 0.6
    @State private var glowOpacity: Double = 0.0
    @State private var ringScale: CGFloat = 0.9
    @State private var ringOpacity: Double = 0.0
    @State private var logoRotation: Double = 0
    @State private var logoYOffset: CGFloat = 0
    @State private var textOffset: CGFloat = 0
    @State private var shimmerOffset: CGFloat = -220
    @State private var glassFloat: CGFloat = 0
    @State private var glassTilt: Double = 0
    @State private var glassOpacity: Double = 0.0
    @State private var leftGlassOffset: CGFloat = 0
    @State private var rightGlassOffset: CGFloat = 0

    var body: some View {
        #if DEBUG
        let _ = LaunchClock.markOnce("launch screen: first body")
        #endif
        GeometryReader { geo in
            let layoutScale = LaunchScreenLayout.scale(for: geo.size)
            ZStack {
                LaunchScreenBackground(
                    backgroundColor: backgroundColor,
                    accentColor: accent,
                    yellowAndGreen: appearance.multicolor,
                    isDarkMode: currentColorScheme == .dark,
                    gradientSize: gradientSize,
                    glowOpacity: glowOpacity,
                    ringScale: ringScale,
                    ringOpacity: ringOpacity,
                    layoutScale: layoutScale
                )

                #if os(iOS)
                companionCards(layoutScale: layoutScale)
                #endif
                
                logoCard(layoutScale: layoutScale)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .animation(.easeInOut, value: isLaunching)
            .transition(.opacity)
        }
        .ignoresSafeArea()
        .onAppear {
            LaunchClock.mark("launch screen: on appear")
            Task { @MainActor in
                await runLaunchAnimation()
            }
        }
        // No `.blur(radius:)` on the whole screen any more: it was bound to a state that never left 0,
        // and a zero-radius blur still put the entire launch screen through a filter pass per frame.
    }

    private var currentColorScheme: ColorScheme {
        appearance.colorScheme ?? systemColorScheme
    }

    /// Under Multicolor the cover is the app's own yellow and green (Abu, 2026-12-25). The accent there is a color a tab,
    /// so the cover opened gold, green or blue by the tab behind it. The card's rim and the rings take the green.
    private var accent: Color { appearance.multicolor ? .green : appearance.accent }

    private var backgroundColor: Color {
        switch currentColorScheme {
        case .light:
            return .white
        case .dark:
            return .black
        @unknown default:
            return .white
        }
    }

    private func companionCards(layoutScale: CGFloat) -> some View {
        ZStack {
            let card: CGFloat = 120 * layoutScale
            let cr = 32 * layoutScale
            let inset = 10 * layoutScale
            
            LaunchCompanionCard(
                imageName: "Al-Adhan",
                accentColor: accent,
                isDarkMode: currentColorScheme == .dark,
                width: card,
                height: card,
                cornerRadius: cr,
                imageInset: inset,
                opacity: glassOpacity * 0.58
            )
            .rotationEffect(.degrees(-glassTilt * 0.8))
            .offset(x: (-74 + leftGlassOffset) * layoutScale, y: glassFloat + 4 * layoutScale)

            LaunchCompanionCard(
                imageName: "Al-Quran",
                accentColor: accent,
                isDarkMode: currentColorScheme == .dark,
                width: card,
                height: card,
                cornerRadius: cr,
                imageInset: inset,
                opacity: glassOpacity
            )
            .rotationEffect(.degrees(glassTilt))
            .offset(x: (80 + rightGlassOffset) * layoutScale, y: glassFloat + 4 * layoutScale)
        }
    }

    private func logoCard(layoutScale: CGFloat) -> some View {
        VStack {
            VStack {
                LaunchLogoCard(
                    title: "Al-Islam",
                    accentColor: accent,
                    isDarkMode: currentColorScheme == .dark,
                    shimmerOffset: shimmerOffset,
                    layoutScale: layoutScale
                )
                // One rasterized layer for the card, its two soft shadows and the shimmer, so the
                // finale's scale spring transforms a single texture instead of re-rendering two
                // 20-24 pt shadow blurs every frame. Pixel-identical (the shimmer never leaves the
                // opaque icon, so its screen blend has nothing outside the group to mix with).
                .compositingGroup()
                .rotationEffect(.degrees(logoRotation))
                .offset(y: logoYOffset)
                .padding(16 * layoutScale)
            }
            .foregroundColor(accent)
            .scaleEffect(size)
            .opacity(opacity)
        }
    }

    @MainActor
    private func runLaunchAnimation() async {
        // 1) Nothing animates yet. The initial state already shows just the Al-Islam icon on a plain background
        //    (no gradient), so the heavy load + warm in step 2 stays perfectly smooth: there are no running
        //    animations to drop frames.
        triggerHapticFeedback(.soft)
        LaunchClock.mark("launch screen up")
        LaunchWarmup.shared.markCoverUp()

        // 2) Hold on the icon and wait for everything to finish initializing. Nothing is animating during this
        //    window, so background-init contention is invisible; the screen simply rests on the icon for as
        //    long as it takes. This is the "keep Al-Islam there and wait" behavior.
        async let settingsReady: Void = Settings.shared.waitUntilReady()
        #if HAS_QURAN
        async let quranReady: Void = {
            if QuranData.shared.shouldWaitForFullLaunchReadiness {
                await QuranData.shared.waitUntilLoaded()
            } else {
                await QuranData.shared.waitUntilCoreLoaded()
            }
        }()
        #endif
        // Only what the landing tab needs. The player and the 99 Names used to be in this group too;
        // neither is on the Adhan tab, and the Names parse (8 s cap, a background-QoS task) lost the
        // race under Low Power Mode and held the icon for whole seconds after the Quran was in.
        // (Without the Quran, Al-Adhan's case, the Adhan tab needs only Settings.)
        #if HAS_QURAN
        _ = await (settingsReady, quranReady)
        #else
        _ = await settingsReady
        #endif
        LaunchClock.mark("stores ready")

        #if os(iOS)
        // Still nothing animating: also let the main tabs build + warm behind this cover (the Quran tab is
        // realized and retained, then we settle on Adhan). Waiting here means the flourish + hand-off below run
        // against an already-built UI, so the reveal is instant and the first Quran tap doesn't stall. Capped so
        // a failed warm can never strand us on the launch screen. iPhone-only: the Watch has no such tab warm.
        await LaunchWarmup.shared.waitUntilWarm(maxWaitNanos: 6_000_000_000)
        #endif
        LaunchClock.mark("finale starts")

        // 3) Everything is ready and the CPU is free, so the finale plays smoothly on top of the resting icon:
        //    the gradient/glow blooms in, the rings expand, the shimmer sweeps the logo, and - a beat later -
        //    the Quran/Adhan companion apps are released outward.
        triggerHapticFeedback(.soft)
        // The finale is SACRED: these three animation blocks (springs, shimmer, companion release) play
        // exactly like this on every device, every mode - no Reduce Motion branch, no Low Power branch,
        // no alternate curves. The user has been explicit, repeatedly: optimize the loading and caching
        // around it all you like, but never change what this looks like.
        withAnimation(.spring(response: 0.6, dampingFraction: 0.82)) {
            size = 0.94
            gradientSize = 3.4
            glowOpacity = 1.0
            ringScale = 1.08
            ringOpacity = 1.0
        }
        withAnimation(.easeInOut(duration: 0.85)) {
            shimmerOffset = 220
        }
        withAnimation(.spring(response: 0.55, dampingFraction: 0.82).delay(0.08)) {
            glassFloat = -10
            glassTilt = 7
            glassOpacity = 1.0
            leftGlassOffset = -34
            rightGlassOffset = 34
        }

        // DELIBERATELY SLOW - DO NOT SPEED UP. Everything from the moment loading finishes to the
        // hand-off below (the gradient/color bloom, the Quran/Adhan companion icons floating out,
        // this 900ms hold, and the 0.5s dissolve) is hand-tuned pacing, not waste. It has been
        // "optimized" faster several times and every time the finale looked rushed and hideous -
        // the reveal needs this beat to land. Data loading above is fair game; this finale is not.
        try? await Task.sleep(nanoseconds: 900_000_000)

        // 4) Smoothly hand off to the app (revealing the already-warm Adhan tab underneath).
        triggerHapticFeedback(.soft)
        LaunchClock.mark("reveal")
        withAnimation(.easeInOut(duration: 0.5)) {
            isLaunching = false
        }
    }

    private func triggerHapticFeedback(_ feedbackType: HapticFeedbackType) {
        guard Settings.shared.hapticOn else { return }

        #if os(iOS)
        switch feedbackType {
        case .soft:
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        case .light:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .medium:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .heavy:
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        }
        #else
        WKInterfaceDevice.current().play(.click)
        #endif
    }

    enum HapticFeedbackType {
        case soft
        case light
        case medium
        case heavy
    }
}

struct LaunchScreenBackground: View {
    let backgroundColor: Color
    let accentColor: Color
    /// Two lights in opposite corners in place of the one color that floods the screen. They never meet: the first try
    /// ran yellow into green across the whole cover, which is lime (Abu, 2026-12-25: "hideous").
    var yellowAndGreen = false
    let isDarkMode: Bool
    let gradientSize: CGFloat
    let glowOpacity: Double
    let ringScale: CGFloat
    let ringOpacity: Double
    var layoutScale: CGFloat = 1

    var body: some View {
        let s = layoutScale
        let ringInner: CGFloat = 210 * s
        let ringOuter: CGFloat = 260 * s

        ZStack {
            backgroundColor
                .ignoresSafeArea()

            if yellowAndGreen {
                cornerLights
            } else {
                flood
            }

            Circle()
                .stroke(accentColor.opacity(0.18), lineWidth: max(1.5, 1.2 * s))
                .frame(width: ringInner, height: ringInner)
                .scaleEffect(ringScale)
                .opacity(ringOpacity)

            Circle()
                .stroke(Color.white.opacity(isDarkMode ? 0.12 : 0.2), lineWidth: max(1, 0.9 * s))
                .frame(width: ringOuter, height: ringOuter)
                .scaleEffect(ringScale * 0.96)
                .opacity(ringOpacity * 0.75)
        }
    }

    /// One color over the whole screen: a wash, the glow behind the icon, and the disk that grows past the edges.
    @ViewBuilder
    private var flood: some View {
        let s = layoutScale
        let radialEnd = 220 * s
        let disk: CGFloat = 420 * s
        let blurMain = max(12, 10 * s)
        let blurDisk = max(6, 5 * s)

        LinearGradient(
            colors: [
                accentColor.opacity(isDarkMode ? 0.18 : 0.08),
                .clear,
                Color.cyan.opacity(isDarkMode ? 0.12 : 0.05)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
        // Gated with the glow so the very first frame is a plain background + icon; the wash blooms in only
        // for the finale.
        .opacity(glowOpacity)

        RadialGradient(
            colors: [
                accentColor.opacity(0.45),
                accentColor.opacity(0.12),
                .clear
            ],
            center: .center,
            startRadius: 20 * s,
            endRadius: radialEnd
        )
        .scaleEffect(gradientSize * 1.15)
        .blur(radius: blurMain)
        .opacity(glowOpacity)

        LinearGradient(
            colors: [
                accentColor.opacity(0.18),
                accentColor.opacity(0.45),
                Color.cyan.opacity(isDarkMode ? 0.18 : 0.12)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .clipShape(Circle())
        .contentShape(Circle())
        .frame(width: disk, height: disk)
        .scaleEffect(gradientSize)
        .blur(radius: blurDisk)
        // The colored disk behind the logo is the most visible "gradient"; keep it hidden until the finale
        // blooms it in (it also scales up via `gradientSize`).
        .opacity(glowOpacity)
    }

    /// Yellow from the top left, green from the bottom right, and the plain ground between them behind the icon. In the
    /// dark the yellow fades through gold: a yellow that only dims turns olive over black. Absolute corners, as the
    /// Al-Islam glow has them (`AccentGlowOverlay`), and they grow with the rest of the finale (`gradientSize`).
    private var cornerLights: some View {
        let yellow = Color(red: 1, green: 0.84, blue: 0.04)
        let gold = Color(red: 1, green: 0.68, blue: 0.05)
        let green = Color(red: 0.19, green: 0.82, blue: 0.35)
        let deepGreen = Color(red: 0.1, green: 0.7, blue: 0.3)
        return GeometryReader { geo in
            let reach = max(geo.size.width, geo.size.height) * 0.52
            let grown = 0.7 + 0.3 * min(1, max(0, (gradientSize - 0.6) / 2.8))
            ZStack {
                cornerLight(yellow, fading: isDarkMode ? gold : yellow, strength: isDarkMode ? 0.95 : 0.85,
                            at: UnitPoint(x: 0, y: 0), reach: reach)
                    .scaleEffect(grown, anchor: UnitPoint(x: 0, y: 0))
                cornerLight(green, fading: deepGreen, strength: isDarkMode ? 0.85 : 0.7,
                            at: UnitPoint(x: 1, y: 1), reach: reach)
                    .scaleEffect(grown, anchor: UnitPoint(x: 1, y: 1))
            }
        }
        .ignoresSafeArea()
        .opacity(glowOpacity)
    }

    private func cornerLight(_ color: Color, fading: Color, strength: Double, at corner: UnitPoint, reach: CGFloat) -> some View {
        RadialGradient(stops: [.init(color: color.opacity(strength), location: 0),
                               .init(color: fading.opacity(strength * (isDarkMode ? 0.38 : 0.32)), location: 0.42),
                               .init(color: fading.opacity(0), location: 1)],
                       center: corner, startRadius: 0, endRadius: reach)
    }
}

/// An app icon from the smallest copy that covers the size it is drawn at, so it is never blurred and
/// never unpacked bigger than the screen shows. The "<title>" asset is the 1024 px marketing image, 4 MB
/// once unpacked, and the system keeps it unpacked for the session: the launch screen's three cards held
/// 12 MB of a phone's memory behind every tab (2026-12-15), and were the whole "Image IO" line of the
/// watch's. "<title> Tile" is the 300 px copy and "<title> Launch" the 512 px one; an app whose catalog
/// has neither draws the full image, and so does an icon that is no bigger than its copy to begin with
/// (Sabacc Droid's, which is see-through where its tile has a white ground).
enum AppIconArt {
    private static let copies: [(suffix: String, pixels: CGFloat)] = [(" Tile", 300), (" Launch", 512)]

    static func image(_ title: String, points: CGFloat, scale: CGFloat) -> Image {
        Image(assetName(title, pixels: points * scale))
    }

    static func assetName(_ title: String, pixels: CGFloat) -> String {
        guard let copy = copies.first(where: { pixels <= $0.pixels && UIImage(named: title + $0.suffix) != nil }),
              let full = UIImage(named: title), full.size.width * full.scale > copy.pixels else { return title }
        return title + copy.suffix
    }
}

struct LaunchLogoCard: View {
    let title: String
    let accentColor: Color
    let isDarkMode: Bool
    let shimmerOffset: CGFloat
    var layoutScale: CGFloat = 1
    var showShimmer: Bool = true

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let s = layoutScale
        let outer: CGFloat = 170 * s
        let inner: CGFloat = 146 * s
        let cr: CGFloat = 34 * s
        let imgCr: CGFloat = 24 * s
        let glossCr: CGFloat = 26 * s

        ZStack {
            #if os(iOS)
            // Glass has to be built from opposite materials on the two backgrounds. On black, white at
            // low opacity IS the glass: the material lifts off the background and the white edge reads
            // as a lit rim. On white, every one of those cues is nothing - a white edge on white is
            // invisible, and a near-white material over white has nothing to lift off, which left the
            // light launch screen looking like the icon floating on a bare page. So light mode gets the
            // inverse: a faint accent tint so the body isn't the same white as the page, a dark neutral
            // rim instead of a white one, and a real drop shadow, which is what actually makes a pale
            // card read as floating rather than painted on.
            RoundedRectangle(cornerRadius: cr, style: .continuous)
                .fill(.ultraThinMaterial.opacity(isDarkMode ? 0.45 : 0.7))
                .frame(width: outer, height: outer)
                .overlay(
                    // NEUTRAL, not accent. Tinting the body with the accent turned the card into a
                    // green plate - a color cast reads as painted plastic, where glass reads as a
                    // faint grey because it is slightly darker than the page behind it.
                    RoundedRectangle(cornerRadius: cr, style: .continuous)
                        .fill(Color.black.opacity(isDarkMode ? 0 : 0.05))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: cr, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: isDarkMode
                                    ? [Color.white.opacity(0.55), accentColor.opacity(0.4)]
                                    : [Color.black.opacity(0.20), accentColor.opacity(0.45)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: max(1.2, 1 * s)
                        )
                )
                // The accent halo is dialled DOWN on light, not up: at full strength it swamped the
                // card in green and became the only thing on screen. It's brand seasoning here; the
                // neutral shadow below is what actually carries the depth.
                .shadow(color: accentColor.opacity(isDarkMode ? 0.22 : 0.16), radius: 24 * s, y: 10 * s)
                .shadow(color: Color.black.opacity(isDarkMode ? 0 : 0.18), radius: 20 * s, y: 10 * s)
                .overlay(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: glossCr, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(isDarkMode ? 0.18 : 0.34),
                                    Color.white.opacity(0.02)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 110 * s, height: 54 * s)
                        .blur(radius: 0.3)
                        .padding(12 * s)
                }
            #endif

            AppIconArt.image(title, points: inner, scale: displayScale)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .cornerRadius(imgCr)
                .frame(maxWidth: inner, maxHeight: inner)
                .overlay(alignment: .topLeading) {
                    if showShimmer {
                        LinearGradient(
                            colors: [
                                .white.opacity(0.0),
                                .white.opacity(0.32),
                                .white.opacity(0.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .rotationEffect(.degrees(22))
                        .offset(x: shimmerOffset)
                        .blendMode(.screen)
                        .mask(
                            RoundedRectangle(cornerRadius: imgCr, style: .continuous)
                                .frame(width: inner, height: inner)
                        )
                    }
                }
        }
    }
}

struct LaunchCompanionCard: View {
    let imageName: String
    let accentColor: Color
    let isDarkMode: Bool
    let width: CGFloat
    let height: CGFloat
    let cornerRadius: CGFloat
    let imageInset: CGFloat
    let opacity: Double

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                #if os(iOS)
                .fill(.ultraThinMaterial.opacity(isDarkMode ? 0.22 : 0.38))
                #else
                .fill(Color.white.opacity(isDarkMode ? 0.08 : 0.16))
                #endif
                .overlay(
                    // Same white-on-white problem as `LaunchLogoCard` above, same fix: on light the
                    // rim has to be darker than the page, not lighter.
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .stroke(
                            isDarkMode ? Color.white.opacity(0.12) : Color.black.opacity(0.12),
                            lineWidth: 1
                        )
                )

            AppIconArt.image(imageName, points: width - imageInset * 2, scale: displayScale)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .cornerRadius(max(18, cornerRadius - 8))
                .padding(imageInset)
        }
        .frame(width: width, height: height)
        .opacity(opacity)
    }
}
