// The welcome (Abu, 2026-10-19: "for splash screen force them to go through it"): a first launch walks
// the pages in `SplashScreen.pages`, each ending in the same bar (WelcomePages.swift), Skip skipping its
// own page; the Islam tab's "Learn More" shows the first page alone as a sheet. The pages after the first
// are other files' views, embedded: AboutYouView.swift, WelcomePages.swift (permissions), and on Al-Islam its own
// first page and questions (WelcomeQuestions.swift); there the iCloud offer follows as the next root stage
// (CloudBackupViews.swift). Each page is
// one idea that fits the screen without scrolling (Abu, 2026-11-05: "make them look beautiful make them
// simple make them clear"); what was cut from the walk that day (the four tab cards, the Tips & Tricks
// card, the tutorials list) still lives in the app, behind Need a Hand? and the tabs' menus.
#if os(iOS)
import SwiftUI

struct SplashScreen: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// True when the Islam tab's "Learn More" presents this as a sheet over a running app. The sheet shows
    /// the first page alone, its button reads "Done" and dismisses the sheet; on first launch (the
    /// default) the pages run in order and the last clears `firstLaunch`, so the root fades the splash
    /// away itself.
    var presentedAsSheet = false

    init(presentedAsSheet: Bool = false) {
        self.presentedAsSheet = presentedAsSheet
        // The sheet has no launch cover over it, so it shows at once (see `enter`).
        _contentShown = State(initialValue: presentedAsSheet)
        // A replay from Settings opens on the reader's own choice, so Continue changes nothing.
        let replaying = !presentedAsSheet && RootAppearance.shared.replayingWelcome
        isReplay = replaying
        var walk = replaying && RootAppearance.shared.welcomesBack ? Self.returningPages : Self.pages
        #if HAS_ICLOUD_BACKUP
        // What makes the app special closes the welcome: after the iCloud page, which shows it itself, or here without one.
        if !RootAppearance.shared.needsCloudOffer { walk.append(.features) }
        #endif
        _pages = State(initialValue: walk)
    }

    /// The pages replayed from Settings › Look and Feel (`RootAppearance.replayLaunch`): each opens on
    /// the reader's own settings rather than a new install's suggestions, and the last ends the replay
    /// instead of the first launch.
    private let isReplay: Bool

    /// The welcome's pages, in order (Abu, 2026-10-19: "for splash screen force them to go through it"):
    /// what the app is, About You, Al-Islam's questions (Color and Sky, List or Pages, Arabic Font and
    /// Translation, 2026-12-29; `HAS_ICLOUD_BACKUP` because no flag names Al-Islam itself), then Location and
    /// Notifications (the apps with prayer times). On Al-Islam the iCloud offer is the stage after the last page
    /// (CloudBackupViews.swift), so it reads as one more page, and a page of the app's standout features closes the walk
    /// (`WelcomeFeatures`, 2026-12-30: there, or here when there is no iCloud page). Nothing dismisses the welcome; every page after the
    /// first can be skipped, and a skip skips that page alone. Simple or Full was asked here until 2026-12-29.
    enum Page: Equatable {
        case welcome, aboutYou, look, reading, words, permissions, features
    }

    static let pages: [Page] = {
        var pages: [Page] = [.welcome, .aboutYou]
        #if HAS_ICLOUD_BACKUP
        pages += [.look, .reading, .words]
        #endif
        #if HAS_ADHAN
        pages.append(.permissions)
        #endif
        return pages
    }()

    /// What there is to ask someone who has the app already: nothing they have answered.
    private static var returningPages: [Page] {
        pages.filter { page in
            switch page {
            case .aboutYou: return Settings.shared.aboutYouVersionSeen < Settings.aboutYouCurrentVersion
            #if HAS_ADHAN
            case .permissions: return Settings.locationManager.authorizationStatus == .notDetermined
            #endif
            default: return true
            }
        }
    }

    /// Settled when the walk begins: an answer given on the way must not take its page out from under the reader.
    @State private var pages: [Page]
    /// The pages of the walk that ran last, for the iCloud page after it.
    private(set) static var walked = pages
    /// The welcome has been shown since the app opened: the iCloud page ends on the features as its last page.
    private(set) static var hasWalked = false

    @State private var pageIndex = 0
    #if HAS_ICLOUD_BACKUP
    /// The first page's scroll, which its sky follows.
    @State private var skyOffset: CGFloat = 0
    #endif
    /// Which way the pages are moving, for their drift.
    @State private var goesBack = false
    /// When the page last moved on (`advance`). Never read by the body.
    @State private var lastAdvance = Date.distantPast
    @State private var popCenter = false
    @State private var popLeft = false
    @State private var popRight = false
    /// One shimmer sweep across the Al-Islam card after the pop-in settles (the launch screen's
    /// gloss, reused) - the range LaunchLogoCard expects is -220 ... 220.
    @State private var splashShimmer: CGFloat = -220
    /// The page itself, under the backdrop. Held back on first launch until the launch screen's
    /// dissolve is mostly over (`enter`).
    @State private var contentShown: Bool
    /// The bar under every page, as the page on screen handed it up (`WelcomeBarPreference`).
    @State private var shownBar: HostedBar?
    /// The last page has drifted off. The splash then fades away holding only its ground, its dots
    /// and its bar, which the iCloud offer under it draws in the same places, so the offer's page
    /// arrives the way each page of the walk did (CloudBackupViews.swift, `isShowing`). Faded out
    /// whole, the splash's last page and the offer's stood half on top of each other.
    @State private var lastPageGone = false

    /// A page's bar and which page it came from: two questions' Continue and Skip read exactly alike, and
    /// the actions are not the same.
    private struct HostedBar: Equatable {
        let page: Int
        let bar: WelcomeActionBar
    }

    private var page: Page {
        pages[min(max(pageIndex, 0), pages.count - 1)]
    }

    /// Al-Islam's first page, under the sky (WelcomeQuestions.swift); the "Learn More" sheet and the companion apps
    /// have the family of apps on theirs.
    private var opensOnSky: Bool {
        #if HAS_ICLOUD_BACKUP
        return !presentedAsSheet
        #else
        return false
        #endif
    }

    private var currentColorScheme: ColorScheme {
        settings.colorScheme ?? systemColorScheme
    }

    private var isDarkMode: Bool {
        currentColorScheme == .dark
    }

    private var accent: Color {
        settings.accentColor.color
    }

    /// The app family below the card, as a fraction of the launch screen's size: whatever the page's
    /// height leaves once the greeting, the three promises and the button have theirs (`textHeight`, at
    /// the default text size, with air above the family's aura), up to 0.92. It was a fixed 0.74, which
    /// the feature card ran under on the iPhone 17 Pro.
    private static func heroFraction(height: CGFloat, scale s: CGFloat, holdsSecondaryRow: Bool) -> CGFloat {
        // An iPad's greeting and gaps are drawn at its scale; the card and the button are not
        // (measured on the iPad Pro 11: about 100 pt more per step of scale). The walk's bar keeps
        // the Skip row's height under Get Started (`WelcomeActionBar.holdsSecondaryRow`).
        let textHeight = 495 + 100 * (s - 1) + (holdsSecondaryRow ? Self.secondaryRowHeight : 0)
        // The family's height at full size (`appHeroStack`'s `stackHeight`).
        let fullHero = (275 + auraClearance + (s > 1 ? 24 : 0)) * s
        return min(0.92, (height - textHeight) / fullHero)
    }

    /// How far the family's outer halo ring reaches below `appHeroStack`'s frame, at full size (the
    /// ring is 300 across on a 275 stack and sits 10 low), with its stroke. The stack keeps this much
    /// room under itself, so the ring closes above the button instead of running under it.
    private static let auraClearance: CGFloat = 26

    /// Skip under the button and the gap above it (`WelcomeActionBar`), at the default text size.
    private static let secondaryRowHeight: CGFloat = 38

    /// Under this the family is too small to stand on its own (a short phone).
    private static let smallestStandingHero: CGFloat = 0.55
    /// The family's size when it scrolls with the text.
    private static let scrollingHero: CGFloat = 0.74

    /// At the accessibility text sizes the family row and its labels would take half the screen and
    /// leave the promises a sliver, and on a short phone there is no room left under them, so the
    /// family scrolls with the text instead of standing below it.
    private func heroScrolls(fraction: CGFloat) -> Bool {
        dynamicTypeSize.isAccessibilitySize || fraction < Self.smallestStandingHero
    }

    /// One dot per page, and on Al-Islam two more when the iCloud offer follows: its own and the features page's
    /// (CloudBackupViews.swift carries the same row on).
    static var dotCount: Int { walked.count + 2 }

    private static func dotCount(of pages: [Page]) -> Int {
        #if HAS_ICLOUD_BACKUP
        // A replay from Settings ends with its last page.
        return pages.count + (RootAppearance.shared.needsCloudOffer ? 2 : 0)
        #else
        return pages.count
        #endif
    }

    private var heroSpring: Animation {
        .spring(response: 0.52, dampingFraction: 0.62, blendDuration: 0)
    }

    /// The next page drifts in from the trailing side as the one before drifts off toward the leading
    /// side; the bar under them stays (WelcomePages.swift, `welcomePage`).
    private var pageTransition: AnyTransition {
        goesBack ? .welcomePage(enteringFrom: .leading, leavingTo: .trailing) : .welcomePage(enteringFrom: .trailing, leavingTo: .leading)
    }

    var body: some View {
        NavigationView {
            GeometryReader { geo in
                let s = LaunchScreenLayout.scale(for: geo.size)
                // One reading column: 20 pt gutters on a phone, a comfortable measure on an iPad.
                let column = min(geo.size.width - 40, 520 * min(s, 1.3))
                ZStack {
                    splashBackdrop(scale: s)
                    #if HAS_ICLOUD_BACKUP
                    skyGround(in: geo)
                    #endif

                    VStack(spacing: 0) {
                        ZStack {
                            Group {
                                switch page {
                                case .welcome:
                                    #if HAS_ICLOUD_BACKUP
                                    if opensOnSky {
                                        WelcomeSalaamPage(skyHeight: skyHeight(in: geo), isReturning: isReplay, onNext: advance,
                                                          onRestored: skipToPermissions) { featureCard }
                                    } else {
                                        welcomePage(scale: s, column: column, height: geo.size.height)
                                    }
                                    #else
                                    welcomePage(scale: s, column: column, height: geo.size.height)
                                    #endif
                                case .aboutYou:
                                    AboutYouView(isNewInstall: !isReplay, embedded: true) { advance() }
                                case .permissions:
                                    #if HAS_ADHAN
                                    #if HAS_ICLOUD_BACKUP
                                    WelcomePermissionsPage(onFinished: advance, onBack: goBack)
                                    #else
                                    WelcomePermissionsPage { advance() }
                                    #endif
                                    #else
                                    EmptyView()
                                    #endif
                                case .look, .reading, .words, .features:
                                    #if HAS_ICLOUD_BACKUP
                                    if page == .look {
                                        WelcomeLookPage(onFinished: advance, onBack: goBack)
                                    } else if page == .reading {
                                        WelcomeReadingPage(onFinished: advance, onBack: goBack)
                                    } else if page == .features {
                                        WelcomeFeaturesPage(onFinished: advance, onBack: goBack)
                                    } else {
                                        WelcomeWordsPage(onFinished: advance, onBack: goBack)
                                    }
                                    #else
                                    EmptyView()
                                    #endif
                                }
                            }
                            // Each page hands its buttons to the one bar below (WelcomePages.swift).
                            .environment(\.welcomeBarSlot, pageIndex)
                            .id(pageIndex)
                            .transition(pageTransition)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .opacity(lastPageGone ? 0 : 1)
                        .offset(x: lastPageGone ? welcomePageShift(toward: .leading) : 0)

                        // The page's bar, outside the page change: from page to page the button stays
                        // where it is and only its title changes. Before the first page has handed
                        // its bar up (one pass), page one's is drawn from here.
                        if let bar = shownBar?.bar ?? (page == .welcome ? welcomeBar : nil) {
                            bar
                                .frame(width: column)
                                .padding(.top, 4)
                                .padding(.bottom, 16)
                        }
                    }
                    .opacity(contentShown ? 1 : 0)
                }
                .frame(width: geo.size.width, height: geo.size.height)
                // A new page's title, a choice made, a permission answered: the bar animates the
                // change itself (`WelcomeActionBar`).
                #if HAS_ICLOUD_BACKUP
                .onPreferenceChange(WelcomeSkyOffset.self) { if skyOffset != $0 { skyOffset = $0 } }
                #endif
                .onPreferenceChange(WelcomeBarPreference.self) { bars in
                    guard let bar = bars[pageIndex] else { return }
                    let next = HostedBar(page: pageIndex, bar: bar)
                    if next != shownBar { shownBar = next }
                }
                .animation(.easeInOut, value: settings.firstLaunch)
                .transition(.opacity)
            }
            .navigationBarTitleDisplayMode(.inline)
            // Where in the welcome, in the bar's centre; a sheet shows one page and needs no dots. (The
            // branch is inside the item, not the toolbar builder: the companions deploy to iOS 15.)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    if !presentedAsSheet {
                        WelcomeProgressDots(count: Self.dotCount(of: pages), index: pageIndex, onSky: opensOnSky && page == .welcome)
                            .opacity(contentShown ? 1 : 0)
                    }
                }
            }
            #if HAS_ICLOUD_BACKUP
            .toolbarColorScheme(opensOnSky && page == .welcome ? .dark : nil, for: .navigationBar)
            #endif
            // As a sheet ("Learn More") this had NO dismiss control at all: the only way out was the
            // full-width hero button at the bottom of a scroll view (Abu, 2026-09-18). The hero button
            // stays - it is the screen's own call to action, and on first launch it reads "Get
            // Started" - but the sheet now also closes from the house X, like every other sheet.
            .sheetDismissToolbarIf(presentedAsSheet)
            .onAppear(perform: enter)
            #if DEBUG
            // `-splashStep N` lands on page N (1 = the welcome, 2 = About You, ...) for screenshots
            // (taps aren't scriptable).
            .onAppear {
                let args = ProcessInfo.processInfo.arguments
                if !presentedAsSheet, let index = args.firstIndex(of: "-splashStep"), index + 1 < args.count,
                   let step = Int(args[index + 1]) {
                    pageIndex = min(max(step - 1, 0), pages.count - 1)
                }
            }
            #endif
        }
        .navigationViewStyle(.stack)
    }

    // MARK: Page one: what the app is

    /// The greeting and the promises scroll only when they must (a small phone, a large text size, the
    /// sheet); the family row and the button stay put.
    private func welcomePage(scale s: CGFloat, column: CGFloat, height: CGFloat) -> some View {
        let hero = Self.heroFraction(height: height, scale: s, holdsSecondaryRow: !presentedAsSheet)
        let scrollsHero = heroScrolls(fraction: hero)
        return VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 22 * s) {
                    greeting(scale: s)
                    featureCard
                    if scrollsHero {
                        appHeroStack(layoutScale: s, fraction: Self.scrollingHero)
                    }
                }
                .frame(width: column)
                .frame(maxWidth: .infinity)
                .padding(.top, 10 * s)
                .padding(.bottom, 12)
            }

            // Under the card, not over it: the aura spreads past its own frame, and on
            // top it washed the last row's text.
            if !scrollsHero {
                appHeroStack(layoutScale: s, fraction: hero)
                    .zIndex(-1)
            }

            WelcomePageBar(bar: welcomeBar)
        }
    }

    /// No Skip here: there is nothing on this page to skip, and it did what Get Started does. Its row
    /// is held empty, so Get Started stands where every Continue after it does; the "Learn More"
    /// sheet is one page, and Done, with no walk to line up with. (A check from 2026-11-29 to 12-06:
    /// the "no Done" rule is for toolbars only, never a button in the body.)
    private var welcomeBar: WelcomeActionBar {
        WelcomeActionBar(
            primaryTitle: presentedAsSheet ? String(localized: "Done") : String(localized: "Get Started"),
            primaryAction: primaryAction,
            holdsSecondaryRow: !presentedAsSheet
        )
    }

    // MARK: Moving on

    /// The first page moves on; a sheet opened from "Learn More" over the running app has no first
    /// launch to end, only the sheet, so a promotional sheet never changes a setting.
    private func primaryAction() {
        if presentedAsSheet {
            dismiss()
        } else {
            advance()
        }
    }

    private func advance() {
        // The bar stays in place between pages, so the second tap of a double tap landed on the next
        // page's button: Skip on About You also skipped Location & Notifications, and the permissions
        // were never offered there (2026-12-26).
        let now = Date()
        guard now.timeIntervalSince(lastAdvance) > 0.5 else { return }
        lastAdvance = now
        if pageIndex + 1 < pages.count {
            move(to: pageIndex + 1)
        } else {
            finishFirstLaunch()
        }
    }

    private func goBack() {
        let now = Date()
        guard pageIndex > 0, now.timeIntervalSince(lastAdvance) > 0.5 else { return }
        lastAdvance = now
        move(to: pageIndex - 1)
    }

    /// Not in a `withAnimation`: its curve would replace the page transition's own timing (out, then in) with one
    /// shared cross-fade, two pages half there at once. The dots and the bar animate themselves. A turn of direction
    /// is drawn first: the page leaving goes the way it was last drawn to go.
    private func move(to index: Int) {
        let back = index < pageIndex
        guard back != goesBack else { pageIndex = index; return }
        goesBack = back
        DispatchQueue.main.async { pageIndex = index }
    }

    #if HAS_ICLOUD_BACKUP
    /// A backup was taken on the first page. It holds the answers to the questions, so only what a backup cannot
    /// carry is left: what this device is allowed to do.
    private func skipToPermissions() {
        settings.aboutYouVersionSeen = Settings.aboutYouCurrentVersion
        settings.cloudOfferVersionSeen = Settings.cloudOfferCurrentVersion
        if let index = pages.firstIndex(of: .permissions) { move(to: index) } else { finishFirstLaunch() }
    }

    /// The sky behind the first page, up to the top of the screen. It stands under the pages, not in one, so it fades
    /// where it is while the page drifts off it.
    @ViewBuilder
    private func skyGround(in geo: GeometryProxy) -> some View {
        VStack(spacing: 0) {
            if opensOnSky, page == .welcome {
                WelcomeSky(height: skyHeight(in: geo) + geo.safeAreaInsets.top, topInset: geo.safeAreaInsets.top)
                    .transition(.opacity)
            }
            Spacer(minLength: 0)
        }
        .offset(y: min(0, skyOffset))
        .opacity(contentShown ? 1 : 0)
        .animation(.easeInOut(duration: 0.35), value: page)
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
    }

    private func skyHeight(in geo: GeometryProxy) -> CGFloat {
        // A returning reader's page has no promises under it, so its sky is taller; a short phone's is lower.
        geo.size.height * (isReplay ? 0.56 : geo.size.height < 640 ? 0.3 : 0.37)
    }
    #endif

    /// The first launch ends as it always has, once the last page has left the way every page before it did
    /// (`lastPageGone`).
    private func finishFirstLaunch() {
        withAnimation(.easeIn(duration: welcomePageExit)) {
            lastPageGone = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + welcomePageExit) {
            withAnimation {
                if isReplay {
                    RootAppearance.shared.endWelcomeReplay()
                } else {
                    #if HAS_ICLOUD_BACKUP
                    settings.welcomeVersionSeen = Settings.welcomeCurrentVersion
                    #endif
                    settings.firstLaunch = false
                }
            }
        }
    }

    /// On first launch this view is mounted as the launch screen starts its 0.5 s dissolve. Drawn at
    /// once, the launch's three app cards sat over the greeting and the promises while this page's own
    /// family popped in lower down: two families on one screen (Abu, 2026-11-27: "looks so ugly and
    /// chopped"). So the page waits out the dissolve (0.35 s still left the launch cards ghosting
    /// behind the promises in a recorded frame), then comes in, and the family's pop plays where it
    /// can be seen.
    private func enter() {
        if !presentedAsSheet {
            Self.walked = pages
            Self.hasWalked = true
        }
        guard !contentShown else {
            runHeroPopAnimation()
            return
        }
        popCenter = false
        popLeft = false
        popRight = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            withAnimation(.easeOut(duration: 0.45)) {
                contentShown = true
            }
            runHeroPopAnimation()
        }
    }

    private func runHeroPopAnimation() {
        popCenter = false
        popLeft = false
        popRight = false
        withAnimation(heroSpring) {
            popCenter = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            withAnimation(heroSpring) {
                popLeft = true
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            withAnimation(heroSpring) {
                popRight = true
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            withAnimation(.easeInOut(duration: 1.1)) {
                splashShimmer = 220
            }
        }
    }

    private func appHeroStack(layoutScale screenScale: CGFloat, fraction: CGFloat) -> some View {
        let s = screenScale * fraction
        let card = 120 * s
        let cr = 32 * s
        let inset = 10 * s
        let titleFont: Font = screenScale > 1.15 ? .callout.weight(.semibold) : .caption.weight(.semibold)
        let jump: CGFloat = 88 * s
        let oxLeft: CGFloat = -132 * s
        let oxRight: CGFloat = 136 * s
        let oy: CGFloat = -2 * s
        let stackHeight = (275 * s) + (screenScale > 1 ? 24 * s : 0)
        let clearance = Self.auraClearance * s

        return ZStack {
            // Borrow the launch-style glow language for the splash hero only.
            bottomHeroAura(scale: s)

            Button {
                openAppStoreFromHero(Self.alAdhanAppURL)
            } label: {
                VStack(spacing: 10 * s) {
                    // The family's names in the interface language (الأذان، القرآن، الإسلام in Arabic), like the
                    // tab titles; the card art below carries the Latin logos.
                    Text("Al-Adhan")
                        .font(titleFont)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    
                    LaunchCompanionCard(
                        imageName: "Al-Adhan",
                        accentColor: settings.accentColor.color,
                        isDarkMode: isDarkMode,
                        width: card,
                        height: card,
                        cornerRadius: cr,
                        imageInset: inset,
                        opacity: 1
                    )
                }
            }
            .contentShape(Rectangle())
            .scaleEffect(popLeft ? 1 : 0.18)
            .offset(y: popLeft ? 0 : jump)
            .opacity(popLeft ? 1 : 0.35)
            .rotationEffect(.degrees(-5.6))
            .offset(x: oxLeft, y: oy)
            .zIndex(2)
            .accessibilityLabel("Al-Adhan on the App Store")

            Button {
                openAppStoreFromHero(Self.alQuranAppURL)
            } label: {
                VStack(spacing: 10 * s) {
                    Text("Al-Quran")
                        .font(titleFont)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    LaunchCompanionCard(
                        imageName: "Al-Quran",
                        accentColor: settings.accentColor.color,
                        isDarkMode: isDarkMode,
                        width: card,
                        height: card,
                        cornerRadius: cr,
                        imageInset: inset,
                        opacity: 1
                    )
                }
            }
            .contentShape(Rectangle())
            .scaleEffect(popRight ? 1 : 0.18)
            .offset(y: popRight ? 0 : jump)
            .opacity(popRight ? 1 : 0.35)
            .rotationEffect(.degrees(7))
            .offset(x: oxRight, y: oy)
            .zIndex(2)
            .accessibilityLabel("Al-Quran on the App Store")

            Button {
                openAppStoreFromHero(Self.alIslamAppURL)
            } label: {
                VStack(spacing: 10 * s) {
                    Text("Al-Islam")
                        .font(titleFont)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    
                    LaunchLogoCard(
                        title: "Al-Islam",
                        accentColor: settings.accentColor.color,
                        isDarkMode: isDarkMode,
                        shimmerOffset: splashShimmer,
                        layoutScale: s,
                        showShimmer: true
                    )
                }
            }
            .contentShape(Rectangle())
            .scaleEffect(popCenter ? 1 : 0.2)
            .offset(y: popCenter ? 0 : jump * 1.05)
            .opacity(popCenter ? 1 : 0.4)
            .zIndex(1)
            .accessibilityLabel("Al-Islam on the App Store")
        }
        .frame(height: stackHeight)
        .padding(.bottom, clearance)
    }

    /// A quiet accent wash behind the greeting - the launch screen's glow language at whisper
    /// volume, so the hero cards' aura below stays the loudest thing on screen.
    private func splashBackdrop(scale s: CGFloat) -> some View {
        VStack {
            RadialGradient(
                colors: [
                    settings.accentColor.color.opacity(isDarkMode ? 0.22 : 0.14),
                    .clear
                ],
                center: .top,
                startRadius: 10 * s,
                endRadius: 380 * s
            )
            .frame(height: 420 * s)

            Spacer(minLength: 0)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func greeting(scale s: CGFloat) -> some View {
        VStack(spacing: 4 * s) {
            Text(verbatim: "ٱلسَّلَامُ عَلَيكُم".shownTashkeel)
                .font(Font.arabic(settings.nonQuranArabicFontName, size: 34 * s))
                .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                .foregroundColor(accent)

            // The Arabic greeting above already says it in Arabic.
            if !AppLanguage.isArabicScript {
                Text("Assalamu Alaikum")
                    .font(.title.bold())
                    .foregroundColor(.primary)
            }

            Text("Welcome to \(AppIdentifiers.displayName): \(Self.whatTheAppIs)")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
    }

    /// One line on what the app holds, by the domains this app ships (Abu, 2026-10-19: "explain what
    /// al islam is").
    private static var whatTheAppIs: String {
        #if HAS_ADHAN && HAS_QURAN
        return String(localized: "prayer times, the Quran, hadith and more, in one place.")
        #elseif HAS_ADHAN
        return String(localized: "prayer times, the adhan, the Qiblah and more, in one place.")
        #else
        return String(localized: "the Quran with its tajweed, translations and reciters, in one place.")
        #endif
    }

    private struct Feature: Identifiable {
        let icon: String
        let title: String
        let text: String
        /// A small capsule beside the title, for what only this app has.
        var tag: String? = nil
        var id: String { title }
    }

    /// What every app in the family promises, and what only Al-Islam has: three rows, one line each.
    /// iCloud is Al-Islam's alone (`HAS_ICLOUD_BACKUP`, which the companion apps do not define),
    /// so their third row names the family instead (Abu, 2026-10-11: "mention in splash screen al Islam
    /// has iCloud support amongst other things"). In Al-Islam the family is the three apps drawn below.
    private var features: [Feature] {
        let shared = [
            Feature(icon: "lock.shield.fill", title: String(localized: "Private by design"),
                    text: String(localized: "No accounts, no tracking, works offline.")),
            Feature(icon: "heart.fill", title: String(localized: "Free forever"),
                    text: String(localized: "No ads or fees. A sadaqah jariyah.")),
        ]
        #if HAS_ICLOUD_BACKUP
        return shared + [
            Feature(icon: "icloud.fill", title: String(localized: "The same on every device"),
                    text: String(localized: "Optional, in your own private iCloud."),
                    // Beside its companions, drawn under the card on this sheet alone.
                    tag: presentedAsSheet ? String(localized: "Only in Al-Islam") : nil),
        ]
        #else
        return shared + [
            Feature(icon: "square.grid.2x2.fill", title: String(localized: "One family of apps"),
                    text: String(localized: "Al-Islam has all of this and more, in one app.")),
        ]
        #endif
    }

    /// The promises as one card, in the grammar of the About You and iCloud offer cards that follow
    /// this screen: a filled surface with a hairline edge, not glass (on this plain ground clear glass
    /// draws no surface in the light themes).
    private var featureCard: some View {
        let items = features
        return VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, feature in
                featureRow(feature)
                if index < items.count - 1 {
                    Divider()
                        .padding(.leading, 61)
                }
            }
        }
        .padding(.vertical, 4)
        .background(WelcomeCardSurface())
    }

    private func featureRow(_ feature: Feature) -> some View {
        HStack(alignment: .center, spacing: 13) {
            AccentIconChip(systemImage: feature.icon, size: 34)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                // The tag drops under the title at the accessibility sizes rather than squeezing it.
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 4) {
                        featureTitle(feature)
                        featureTag(feature)
                    }
                } else {
                    HStack(spacing: 6) {
                        featureTitle(feature)
                        featureTag(feature)
                    }
                }

                Text(feature.text)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .accessibilityElement(children: .combine)
    }

    private func featureTitle(_ feature: Feature) -> some View {
        Text(feature.title)
            .font(.subheadline.weight(.semibold))
            .foregroundColor(.primary)
    }

    @ViewBuilder
    private func featureTag(_ feature: Feature) -> some View {
        if let tag = feature.tag {
            Text(tag)
                .font(.caption2.weight(.bold))
                .foregroundColor(accent)
                .lineLimit(1)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Capsule().fill(accent.opacity(isDarkMode ? 0.24 : 0.14)))
        }
    }

    private func bottomHeroAura(scale s: CGFloat) -> some View {
        let disk = 350 * s
        let ring = 250 * s
        return ZStack {
            RadialGradient(
                colors: [
                    Color.yellow.opacity(isDarkMode ? 0.45 : 0.34),
                    Color.green.opacity(isDarkMode ? 0.45 : 0.34),
                    .clear
                ],
                center: .center,
                startRadius: 12 * s,
                endRadius: 200 * s
            )
            .frame(width: disk, height: disk)
            .blur(radius: 8 * s)

            LinearGradient(
                colors: [
                    .yellow.opacity(isDarkMode ? 0.24 : 0.17),
                    .green.opacity(isDarkMode ? 0.18 : 0.12),
                    .clear
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .clipShape(Circle())
            .frame(width: disk * 0.88, height: disk * 0.88)

            Circle()
                .stroke(settings.accentColor.color.opacity(0.2), lineWidth: max(1, 1.2 * s))
                .frame(width: ring, height: ring)

            // The outer halo ring. White on light mode is white on white - invisible, the same trap
            // the launch card's rim fell into; on light it has to be darker than the page.
            Circle()
                .stroke(
                    isDarkMode ? Color.white.opacity(0.14) : Color.black.opacity(0.10),
                    lineWidth: max(0.8, 1 * s)
                )
                .frame(width: ring * 1.2, height: ring * 1.2)
        }
        .offset(y: 10 * s)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func openAppStoreFromHero(_ url: URL?) {
        settings.hapticFeedback()
        openURLIfPossible(url)
    }

    private func openURLIfPossible(_ url: URL?) {
        guard let url else { return }
        openURL(url)
    }

    private static let alAdhanAppURL = URL(string: "https://apps.apple.com/us/app/al-adhan-prayer-times/id6475015493?platform=iphone")
    private static let alIslamAppURL = URL(string: "https://apps.apple.com/us/app/al-islam-islamic-pillars/id6449729655?platform=iphone")
    private static let alQuranAppURL = URL(string: "https://apps.apple.com/us/app/al-quran-beginner-quran/id6474894373?platform=iphone")
}

#Preview {
    SplashScreen()
        .environmentObject(Settings.shared)
}
#endif
