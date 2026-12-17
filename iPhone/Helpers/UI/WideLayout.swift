#if os(iOS)
import SwiftUI

// iPad and Mac: what a wide window changes, in one place (Design Grammar section 13).
//
// Everything here is decided by the WIDTH a view is given, never by the device: an iPad window dragged
// narrow is a phone to the app, and a Mac window can be any size at all. An iPhone never reaches the
// wide side of any of it.

/// Is this an iPad or a Mac at all: constant for the life of the process, so a modifier may branch on
/// it without ever swapping one branch for the other under a live view.
enum WideLayout {
    static let isWideIdiom: Bool = UIDevice.current.userInterfaceIdiom != .phone

    /// The narrowest window that holds two columns of cards, each still as wide as a large iPhone's: a
    /// 13-inch iPad either way up, every other iPad on its side, and most Mac windows.
    static let twoColumnWidth: CGFloat = 960

    /// The size of the window the app is in right now, before any view has been measured: what the
    /// first frame uses, so nothing is laid out twice on the way in.
    @MainActor static var windowSize: CGSize {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        return scene?.windows.first { $0.isKeyWindow }?.bounds.size
            ?? scene?.windows.first?.bounds.size
            ?? UIScreen.main.bounds.size
    }
}

// MARK: - One list as two

/// A tab whose page is one List, as two side by side when the window has room for both (the Adhan
/// tab). The first List is always the same List: the second appears beside it and the page moves
/// sections over, so a window dragged across the line keeps its scroll position and its state.
///
/// Both lists take what the page says outside this modifier (style, spacing, refresh, the ground behind
/// them, the Now Playing inset), because all of that travels by environment or wraps the pair.
/// On an iPhone the List passes through untouched.
struct SideBySideColumns<Side: View>: ViewModifier {
    /// Told the window's size as it changes; the page decides what goes where.
    let onResize: (CGSize) -> Void
    let showsSide: Bool
    @ViewBuilder let side: () -> Side

    @State private var width = WideLayout.windowSize.width

    /// Past this the pair is centered: wider rows only put more air between a name and its time.
    private static var maximumWidth: CGFloat { 1320 }
    /// An inset list keeps 20 pt either side of its cards, so two in a row stood 40 apart inside 20 pt
    /// edges. The lists overlap by the difference, and only their empty margins do.
    private static var overlap: CGFloat { 20 }

    func body(content: Content) -> some View {
        if WideLayout.isWideIdiom {
            HStack(spacing: -Self.overlap) {
                content
                if showsSide {
                    List { side() }
                        .transition(.opacity)
                }
            }
            .modifier(CenteredColumn(width: width, limit: showsSide ? Self.maximumWidth : ReadingColumn.width))
            .background(
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { note(proxy) }
                        .onChange(of: proxy.size) { _ in note(proxy) }
                }
            )
        } else {
            content
        }
    }

    /// The whole window, bars included: the reader here already stops at them.
    private func note(_ proxy: GeometryProxy) {
        if proxy.size.width != width { width = proxy.size.width }
        onResize(CGSize(width: proxy.size.width,
                        height: proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom))
    }
}

/// Side margins that center `limit` points of content in `width`, as safe area, so a list's ground and
/// its scrolling still reach the window's edges. iOS 17+, as `ReadingColumnMargins`.
private struct CenteredColumn: ViewModifier {
    let width: CGFloat
    let limit: CGFloat

    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.safeAreaPadding(.horizontal, max(0, (width - limit) / 2))
        } else {
            content
        }
    }
}

/// What the Adhan tab does with the window it is given. A value that only changes when the layout does,
/// so dragging a window's corner redraws the tab at the steps and not at every point between them.
struct AdhanColumnPlan: Equatable {
    /// Two columns: the sky and the times on the left, the tracker and At a Glance on the right.
    let isWide: Bool
    /// Two columns in a window tall enough for the tracker under the times (a 13-inch iPad upright),
    /// which leaves the right-hand column to At a Glance.
    let isTall: Bool
    /// The sky card's height: the standard 200 pt, plus what the left column has over.
    let skyHeight: CGFloat

    init(window: CGSize) {
        isWide = WideLayout.isWideIdiom && window.width >= WideLayout.twoColumnWidth
        isTall = isWide && window.height >= 1250
        // The left column at the usual text size with a standard sky, from the top of the window.
        let column: CGFloat = isTall ? 1310 : 853
        let spare = ((window.height - column - 20) / 10).rounded(.down) * 10
        skyHeight = SkyCard.standardHeight + (isWide ? min(max(spare, 0), 100) : 0)
    }
}

// MARK: - The two-column tabs

/// How wide a split view's sidebar is in a window this wide. The system's own 320 pt is the width of
/// the smallest iPhone, on a 13-inch iPad or a Mac as well: there it cut the search fields to "Search
/// the whole..." and broke the longer surah and book names over two lines, with more than a thousand
/// points spare beside it (2026-12-15). The reading column (840 pt) is served first at every step.
enum SplitSidebarWidth {
    static let minimum: CGFloat = 320
    static let maximum: CGFloat = 480

    /// `largeText`: an accessibility text size, where the sidebar takes up to two fifths of the window.
    /// At the usual width its headings broke inside the word ("SURAH" over "S").
    static func ideal(in window: CGFloat, largeText: Bool = false) -> CGFloat {
        if largeText { return min(max((window * 0.38).rounded(), minimum), maximum) }
        switch window {
        case 1600...: return 400
        case 1300...: return 372
        case 1000...: return 352
        default: return minimum
        }
    }
}

private struct SplitSidebarWidthKey: EnvironmentKey {
    static let defaultValue: CGFloat = SplitSidebarWidth.minimum
}

extension EnvironmentValues {
    /// The sidebar width the split view around this column asks for (`splitViewFillsWindow()`).
    var splitSidebarWidth: CGFloat {
        get { self[SplitSidebarWidthKey.self] }
        set { self[SplitSidebarWidthKey.self] = newValue }
    }
}

extension View {
    /// Every tab's `NavigationSplitView` (Quran, Hadith, Islam, Settings): the split reaches all four
    /// edges of the window, and its sidebar is as wide as the window allows.
    ///
    /// Left to itself the split stopped at the safe area, so whatever the columns paint behind their
    /// bars started under a black band: 32 pt of it on three tabs, and 96 on the Quran tab, whose bars
    /// also sat lower than the others' (iPadOS 27, 2026-12-15). Its columns still keep their content
    /// clear of the status bar and the tab bar: UIKit hands them the same insets wherever the split
    /// starts.
    func splitViewFillsWindow() -> some View {
        modifier(SplitViewFrame())
    }
}

private struct SplitViewFrame: ViewModifier {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.unboostedDynamicTypeSize) private var unboosted
    @State private var sidebarWidth = SplitSidebarWidth.ideal(in: WideLayout.windowSize.width)

    /// The size the sidebar is set in (`SplitSidebarColumn`), not the wide column's.
    private var largeText: Bool { (unboosted ?? dynamicTypeSize).isAccessibilitySize }

    func body(content: Content) -> some View {
        content
            .environment(\.splitSidebarWidth, sidebarWidth)
            .ignoresSafeArea(.container)
            .background(
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { note(proxy.size.width) }
                        .onChange(of: SplitSidebarWidth.ideal(in: proxy.size.width, largeText: largeText)) { sidebarWidth = $0 }
                }
            )
            .background(TabBarInsetSettler().accessibilityHidden(true))
    }

    private func note(_ width: CGFloat) {
        let ideal = SplitSidebarWidth.ideal(in: width, largeText: largeText)
        if ideal != sidebarWidth { sidebarWidth = ideal }
    }
}

/// A split view whose list is the tab's front page (Islam, Settings): the list stands beside the page at any
/// width that has two columns. Left to itself the system hides it on an 11-inch iPad or a mini held upright,
/// and the tab opened inside one of its pages (the alphabet, Islam Settings) with no menu in sight. The two
/// reading tabs keep the system's rule: there the page wants the whole width.
@available(iOS 16.0, *)
struct ListFirstSplitView<Sidebar: View, Detail: View>: View {
    @ViewBuilder let sidebar: () -> Sidebar
    @ViewBuilder let detail: () -> Detail
    @State private var columns = NavigationSplitViewVisibility.all

    var body: some View {
        NavigationSplitView(columnVisibility: $columns, sidebar: sidebar) {
            detail()
                .navigationSplitViewColumnWidth(min: 320, ideal: 600)
        }
            .navigationSplitViewStyle(.balanced)
            .splitViewFillsWindow()
    }
}

/// Keeps a split view's bars where they belong under the tab bar, which on iPad and Mac is at the top.
///
/// UIKit answers "how far down does the tab bar reach" for a tab as the tab is FIRST selected, and SwiftUI
/// has not put the split view in it yet: the whole tab is given the bar's height (96 pt from the window's
/// top). Selected again, with a split view to be seen, the tab is given the status bar alone (32) and the
/// split view's own columns step below the bar (90.5). Left in the first state, the next push in either
/// column added the second step to the first: both bars dropped by 58.5 pt and stayed there, an empty
/// band under the tabs (iPadOS 27, 2026-12-16; the launch walk selects every tab twice but the Quran tab
/// once when the app opens on it, so it was the one that did this).
///
/// Hiding the tab bar and showing it again, unanimated and inside one pass, makes UIKit ask again;
/// nothing is drawn in between. Only where the first answer is still standing.
private struct TabBarInsetSettler: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView { Probe() }
    func updateUIView(_ view: UIView, context: Context) {}

    private final class Probe: UIView {
        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil { settle(triesLeft: 6) }
        }

        /// The split view may land in the tab a pass or two after this view does, so it asks a few times.
        private func settle(triesLeft: Int) {
            guard triesLeft > 0 else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + (triesLeft == 6 ? 0 : 0.1)) { [weak self] in
                guard #available(iOS 18.0, *), let self, self.window != nil,
                      let tabs = self.tabBarController, let tab = tabs.selectedViewController,
                      self.isDescendant(of: tab.view), !tabs.isTabBarHidden,
                      tab.view.safeAreaInsets.top > tabs.view.safeAreaInsets.top + 1 else { return }
                tabs.setTabBarHidden(true, animated: false)
                tabs.setTabBarHidden(false, animated: false)
                self.settle(triesLeft: triesLeft - 1)
            }
        }

        private var tabBarController: UITabBarController? {
            sequence(first: self as UIResponder, next: \.next).lazy.compactMap { $0 as? UITabBarController }.first
        }
    }
}

extension View {
    /// A split view's sidebar column (iPad and Mac). The pad idiom's one-step type boost
    /// (`regularIdiomTypeBoost`) is for the wide detail column: a 320 pt sidebar is narrower than any
    /// iPhone, and boosted there it cut the Quran summary tiles to "Last Listen...", the sort menu to
    /// "Broken L..." and the help doors' captions (13-inch iPad, 2026-10-12). The sidebar keeps the
    /// reader's own size, as the iPad's system sidebars do, and tells its rows where they are
    /// (`isSidebarColumn`). Apply it to the sidebar closure's root view, once per split view.
    func splitSidebarColumn() -> some View {
        modifier(SplitSidebarColumn())
            .modifier(SplitSidebarColumnWidth())
    }

    /// The same for a page pushed INSIDE a sidebar (a hadith book's chapters): a `navigationDestination`
    /// builds its page in an environment of its own, so what the sidebar's root was told never reaches
    /// it. The book page kept the larger type and a second settings gear, and cut its own title to
    /// "Sahih al-Bu..." for them (2026-12-15).
    func sidebarColumnContent() -> some View {
        modifier(SplitSidebarColumn())
    }
}

private struct SplitSidebarColumn: ViewModifier {
    @Environment(\.unboostedDynamicTypeSize) private var unboosted
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        content
            .environment(\.isSidebarColumn, true)
            .dynamicTypeSize(unboosted ?? dynamicTypeSize)
    }
}

/// The sidebar's half: asks the split for its width. iOS 16+, where the split view begins.
private struct SplitSidebarColumnWidth: ViewModifier {
    @Environment(\.splitSidebarWidth) private var width

    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.navigationSplitViewColumnWidth(min: SplitSidebarWidth.minimum, ideal: width,
                                                   max: SplitSidebarWidth.maximum)
        } else {
            content
        }
    }
}
#endif
