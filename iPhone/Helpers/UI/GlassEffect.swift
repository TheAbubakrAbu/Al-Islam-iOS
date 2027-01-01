import SwiftUI
import UIKit
#if os(iOS)
import UIKit.UIGestureRecognizerSubclass
#endif

/// The corner radius every rectangular glass surface uses, and that anything drawn ON one of them
/// (a selection border, a focus ring) must match.
///
/// It used to live privately inside the glass modifier while call sites that decorated a glass tile
/// hardcoded their own guess. The iPad/Mac sidebar's selection border guessed 12 against the tile's
/// real 24, so the highlight cut visible corners inside the tile it was meant to outline
/// (Abu, 2026-09-19, with a screenshot). One constant, so a border cannot drift from its shape again.
enum GlassCorner {
    /// The radius of `conditionalGlassEffect(rectangle: true)`. A 24pt curve reads right on
    /// iPhone-sized cards; on the watch's small tiles it rounds them into near-stadiums that look
    /// chopped, so the watch uses a gentler one.
    static var rectangle: CGFloat {
        #if os(watchOS)
        14
        #else
        24
        #endif
    }
}

/// The shape behind a chip of words: a capsule while the words take one line, a rounded rectangle once they
/// wrap (Abu, 2026-12-23: "any place that looks chopped cause too much info and is round, let's make
/// rectangular"). Round ends are half as tall as the chip, so around two lines they curve in on the first and
/// last letters. A long name, a longer language or a large text size gets there on its own, so every chip
/// whose words may wrap wears this and not `Capsule`. A number or a chip held to one line keeps the capsule.
struct ChipShape: InsettableShape {
    private let style: UIFont.TextStyle
    /// The style's line at the standard text size, and the tallest a chip of one such line stands: past it the
    /// words have wrapped.
    private let line: CGFloat
    private let oneLine: CGFloat
    private var inset: CGFloat = 0

    init(_ style: Font.TextStyle) {
        switch style {
        case .caption2: (self.style, line, oneLine) = (.caption2, 13, 28)
        case .caption: (self.style, line, oneLine) = (.caption1, 16, 34)
        case .footnote: (self.style, line, oneLine) = (.footnote, 18, 37)
        case .subheadline, .callout: (self.style, line, oneLine) = (.subheadline, 20, 46)
        default: (self.style, line, oneLine) = (.body, 22, 54)
        }
    }

    func path(in rect: CGRect) -> Path {
        // The limit grows with the reader's text size, by a line and a half: halfway from one line to two. Read
        // here and not in `init`, so a chip on screen follows a change of size.
        let grown = max(UIFontMetrics(forTextStyle: style).scaledValue(for: line) - line, 0)
        let round = min(rect.width, rect.height) / 2
        let corner = rect.height <= oneLine + 1.5 * grown ? round : min(round, oneLine < 37 ? 10 : 14)
        return RoundedRectangle(cornerRadius: max(corner - inset, 0), style: .continuous)
            .path(in: rect.insetBy(dx: inset, dy: inset))
    }

    func inset(by amount: CGFloat) -> ChipShape {
        var shape = self
        shape.inset += amount
        return shape
    }
}

struct ConditionalGlassEffect: ViewModifier {
    // The appearance snapshot, not `Settings`: this modifier sits on ~205 sites (35 on the Adhan tab
    // alone), and as an `@ObservedObject` each one was a subscriber that re-ran on every Settings
    // publish - a page turn re-rendered every pill in the app. The environment value changes only when
    // an appearance field (or the performance tier) does.
    @Environment(\.appearance) private var appearance
    /// The Adhan tab under its whole-tab sky (`Settings.skyFillsAdhanTab`, SkyPageBackground.swift):
    /// every glass surface inside that List draws the CLEAR Liquid Glass style, so the sky shows
    /// through the prayer tiles, the pills and the tracker instead of a frosted regular glass over a
    /// dark row (Abu, 2026-10-19: "if show sky is on then make liquid glass clear for adhan so it
    /// looks prettier"). Liquid Glass only: the pre-26 fallback's `clear` is the ultra-thin material,
    /// which the rows' dark wash would show straight through ("wayyy too transparent").
    @Environment(\.skyPageFill) private var skyPageFill

    var clear: Bool = false
    var rectangle: Bool = false
    var circle: Bool = false
    var useColor: Double? = nil
    /// When set, tints glass with this color (opacity from `useColor`, default 0.35) instead of the app accent.
    var customTint: Color? = nil
    var interactive: Bool = true
    /// When false, glass skips the Sepia/Gray reading-theme tint. Use for nested glass (e.g. a pill inside an
    /// already-tinted card) so it doesn't read as a heavy double-tinted box.
    var themeTint: Bool = true
    /// Pre-Liquid-Glass fallback only: a flat fill on every tier, not just the reduced one. For shapes
    /// that sit on a uniform list row (the prayer tiles, the bells, the Glance tiles): a material over a
    /// flat colour renders as that flat colour anyway, and each one was a backdrop-blur pass. iOS 26
    /// keeps its real glass.
    var flat: Bool = false
    /// Liquid Glass on every iOS 26, Classic Look or not. For the search bar's own chrome, which
    /// keeps the system glass field even when the rest of the app is on the classic fallback
    /// (Abu, 2026-09-04). Pre-26 systems still take the fallback.
    var systemGlass: Bool = false
    /// A shape that repeats down a scrolling list: a row's number pill, its buttons, a grid tile. On a
    /// hot or 3 GB-class phone these draw the Classic Look's fill while bars, cards, buttons and
    /// sheets keep their glass (`AppearanceEnvironment.rowLiquidGlass`): each glass shape costs 2.5 to
    /// 4 ms when its row is built, and a scroll builds rows without pause.
    ///
    /// Since 2026-11-22 nearly every such shape is a `contentSurface`, which draws that fill on every
    /// phone, so this flag now decides only what is still glass in a row: the buttons that act (the
    /// ayah actions sheet's tiles, a name row's View First Found), and a surface under the Adhan
    /// tab's sky.
    var inRow: Bool = false
    /// A rounded rectangle at a radius of the caller's own, for a shape `GlassCorner.rectangle` is
    /// too round for: a 62 pt action tile at 24 pt is most of the way to a capsule. Setting it
    /// implies `rectangle`. A border drawn on such a shape must use the same number.
    var cornerRadius: CGFloat? = nil
    /// The text style of a chip whose words may wrap: `ChipShape` in place of the capsule.
    var chip: Font.TextStyle? = nil
    /// A shape in the CONTENT layer, set by `contentSurface(...)`: a card, a tile, a banner, a
    /// read-only badge, anything that repeats down a scrolling list. It draws the Classic Look's
    /// fill and hairline with Liquid Glass on as well (unless the Liquid Glass Everywhere setting,
    /// off by default, asks for the old look), and the glass is left to what floats over the
    /// page (bars, floating headers, overlays) and to the buttons that act
    /// (Abu, 2026-11-22: "maybe make it a little less. I kind of like how it looks like with classic
    /// mode").
    ///
    /// Why a tile is not glass: inside a list card it has nothing to refract, so all that is left of
    /// the material is its lighting. Measured on the iPhone 17 Pro in Dark, a glass tile is a lit
    /// pillow (fill 58 on a card of 28, a rim at 110, a shadow under it) where the Classic tile is a
    /// quiet 42 with a hairline, and a screen of them (four summary tiles, six prayer tiles, a grid of
    /// surahs) outshouts its own text. It is Apple's rule too ("Don't use Liquid Glass in the content
    /// layer"), and the cheap one: a glass shape costs 2.5 to 4 ms when its row is built, the fill
    /// nothing measurable (Performance Guide, section 19).
    ///
    /// Under the Adhan tab's whole-tab sky a surface is still glass, the clear style: there the page
    /// behind it is a picture, which is what clear glass is for (`skyPageFill`). The watch keeps its
    /// glass: nothing was looked at there, and its ground is plain black.
    var surface: Bool = false

    /// A 24pt radius reads right on iPhone-sized cards; on the watch's small tiles it rounds them into
    /// near-stadiums that look chopped, so the watch uses a gentler curve.
    private var rectangleCornerRadius: CGFloat { cornerRadius ?? GlassCorner.rectangle }
    private var drawsRectangle: Bool { rectangle || cornerRadius != nil }

    /// Whether this shape is glass at all while Liquid Glass is on (see `surface`). A content surface
    /// is glass again with Liquid Glass Everywhere on (`AppearanceEnvironment.glassEverywhere`, off by
    /// default; the DEBUG `-contentGlass` argument sets it too), the look before 2026-11-22.
    private var drawsGlassWhenOn: Bool {
        #if os(watchOS)
        true
        #else
        !surface || skyPageFill || appearance.glassEverywhere
        #endif
    }

    func body(content: Content) -> some View {
        // `appearance.liquidGlass` is false on every pre-26 system and under the Classic Look (manual,
        // or automatic in Low Power Mode), so one flag routes every site to the fallback. The shapes
        // inside scrolling rows read their own flag, which a hot or 3 GB-class phone also clears, and
        // a content surface takes the fallback unless Liquid Glass Everywhere is on.
        let liquidGlass = drawsGlassWhenOn && (inRow ? appearance.rowLiquidGlass : appearance.liquidGlass)
        if #available(iOS 26.0, watchOS 26.0, *), liquidGlass || systemGlass {
            modernGlass(content: content)
        } else {
            fallbackGlass(content: content)
        }
    }

    @available(iOS 26.0, watchOS 26.0, *)
    private func modernGlass(content: Content) -> some View {
        Group {
            let regularStyle: Glass = {
                if let tintColor {
                    return interactive ? .regular.tint(tintColor).interactive() : .regular.tint(tintColor)
                }
                return interactive ? .regular.interactive() : .regular
            }()

            let clearStyle: Glass = {
                if let tintColor {
                    return interactive ? .clear.tint(tintColor).interactive() : .clear.tint(tintColor)
                }
                return interactive ? .clear.interactive() : .clear
            }()

            // Clear by the caller's choice, or for every site under the whole-tab sky (see `skyPageFill`).
            let drawsClear = clear || skyPageFill

            if circle {
                content.glassEffect(drawsClear ? clearStyle : regularStyle, in: Circle())
            } else if drawsRectangle {
                content.glassEffect(drawsClear ? clearStyle : regularStyle, in: RoundedRectangle(cornerRadius: rectangleCornerRadius, style: .continuous))
            } else if let chip {
                content.glassEffect(drawsClear ? clearStyle : regularStyle, in: ChipShape(chip))
            } else if drawsClear {
                content.glassEffect(clearStyle)
            } else {
                content.glassEffect(regularStyle)
            }
        }
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func fallbackGlass(content: Content) -> some View {
        if circle {
            fallbackGlassShape(content: content, shape: Circle())
        } else if drawsRectangle {
            fallbackGlassShape(content: content, shape: RoundedRectangle(cornerRadius: rectangleCornerRadius, style: .continuous))
        } else if let chip {
            fallbackGlassShape(content: content, shape: ChipShape(chip))
        } else {
            fallbackGlassShape(content: content, shape: Capsule())
        }
    }

    private func fallbackGlassShape<S: Shape>(content: Content, shape: S) -> some View {
        let fallbackBaseFill: Color = {
            #if os(iOS)
            return Color(UIColor.secondarySystemBackground).opacity(clear ? 0.7 : 1.0)
            #else
            return Color.gray.opacity(clear ? 0.12 : 0.18)
            #endif
        }()

        let fallbackOverlayColor = tintColor ?? .clear

        return content
            .background {
                // Reduced tier (Low Power Mode, thermal throttling, a 3 GB-class device) or Reduce
                // Transparency: a flat fill. Every material here is a backdrop blur pass, and a screen
                // stacks dozens of them; on A11-A13 GPUs that is the scroll stutter people report. The
                // tint overlay and the hairline stroke below still apply, so the pill keeps its shape.
                if appearance.flattenMaterials {
                    shape.fill(fallbackBaseFill)
                } else if flat {
                    // The colour a material lands on over a uniform list row (measured: ultra-thin
                    // and regular both read ~#2D2E2E on a dark grouped row, white on a light one),
                    // so a flat tile is indistinguishable from the blurred one it replaces.
                    #if os(iOS)
                    shape.fill(Color(UIColor.tertiarySystemBackground))
                    #else
                    shape.fill(fallbackBaseFill)
                    #endif
                } else if #available(iOS 15.0, watchOS 10.0, *) {
                    // Regular material, not ultra-thin: on pre-Liquid-Glass systems these pills float
                    // straight over list content, and ultra-thin let the rows bleed through them
                    // ("wayyy too transparent" - user report). `clear` keeps the see-through variant
                    // for surfaces that want it.
                    if clear {
                        shape.fill(.ultraThinMaterial)
                    } else {
                        shape.fill(.regularMaterial)
                    }
                } else {
                    shape.fill(fallbackBaseFill)
                }
            }
            // Overlays must not intercept taps - otherwise buttons/menus underneath never receive touches.
            .overlay(shape.fill(fallbackOverlayColor).allowsHitTesting(false))
            .overlay(shape.stroke(Color.primary.opacity(0.12), lineWidth: 1).allowsHitTesting(false))
    }

    private var tintColor: Color? {
        if let customTint {
            return customTint.opacity(useColor ?? 0.35)
        }
        if let useColor {
            return appearance.accent.opacity(useColor)
        }
        // Untinted glass picks up the active reading theme so cards aren't plain white/black in Sepia/Gray,
        // unless the caller opts out (nested glass that would otherwise double-tint).
        return themeTint ? appearance.glassTint : nil
    }
}

#if os(iOS)
/// The bar draws no glass behind a `.principal` title, so the title draws its own and has to land on the
/// color of the buttons the system draws beside it. Three things kept it off that color: the reading
/// themes tint the app's glass and never the system's (Sepia: 238 beside 246), the Classic Look turned the
/// title into a flat fill while the buttons stayed glass, and in the dark a wide piece of glass gathers more
/// of the tab's glow than a round button does (the list reader: 56, 71, 61 beside 48, 63, 53). That last one
/// is the small darkening here; the light and the reading themes match without it.
private struct BarTitleGlass: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appearance) private var appearance

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            let darkens = colorScheme == .dark && appearance.glassTint == nil
            content.conditionalGlassEffect(useColor: darkens ? 0.05 : nil, customTint: darkens ? .black : nil,
                                           themeTint: false, systemGlass: true)
        } else {
            // Before iOS 26 the bar's buttons have no background to match.
            content.conditionalGlassEffect()
        }
    }
}

/// The one place every sheet's size is decided. A sheet opens SMALL (about half the screen) and can be dragged
/// up to full height if its content needs the room - so a sheet never covers the screen for a choice that
/// takes a moment. On iPad a sheet is a centred card, where a half-height detent is meaningless, so it stays
/// full-size.
struct SheetPresentationModifier: ViewModifier {
    #if DEBUG
    /// "-sheetLarge" - open every sheet at full height. Sheets can't be dragged headlessly (taps
    /// aren't scriptable in the simulator), so verifying anything below the medium detent's fold
    /// needs the sheet to start there.
    private static let forceLarge = ProcessInfo.processInfo.arguments.contains("-sheetLarge")
    #else
    private static let forceLarge = false
    #endif

    /// Open at the large detent, with the medium one still a drag away: for a sheet whose content
    /// the medium detent would show only a sliver of (the ayah actions sheet of a long ayah, whose
    /// preview card reads at the reader's size). A plain Bool rather than a stored
    /// `PresentationDetent`, which does not exist on iOS 15.
    @State private var isLarge: Bool

    /// The sheet's own reason to refuse interactive dismissal (a save in flight, a system prompt up),
    /// folded in with the opening guard below. Passed here rather than stacked as a second
    /// `interactiveDismissDisabled` outside this modifier: nested copies resolve in one direction
    /// only, and whichever lost would be silently ignored.
    var dismissDisabled: Bool

    /// True for the first moments after the sheet appears. A sheet opened by a tap is closed by the
    /// SECOND tap of a double tap: UIKit presents on the first, and the second lands on the dimmed
    /// backdrop above the still-rising sheet, which is its "tap outside to close" (reproduced on the
    /// simulator at a 300 ms gap; at 150 ms the transition still swallows it). The ayah preview card
    /// opens a word card on ONE tap, so a double-tapped word opened its card and closed it again in
    /// the same motion (Abu, 2026-10-22: "when I double click a word there it auto dismisses it").
    /// Nobody means to close a sheet half a second after opening it, so interactive dismissal (the
    /// backdrop tap, the swipe down) waits that long; programmatic dismissal never does.
    @State private var settling = true
    private static let settleDuration: TimeInterval = 0.6

    /// Whether the Now Playing bar is up (the narrow slice, not the player: see `PlaybackVisibility`).
    @ObservedObject private var playback = PlaybackVisibility.shared
    /// True while a List inside this sheet draws the bar itself (`ConditionalListStyle` sets the
    /// preference), so the sheet never stacks a second one under it.
    @State private var listDrawsNowPlaying = false
    /// A sheet comes up on its skeleton, as a pushed page does.
    @State private var opening = PageOpening.ofPage()

    init(startLarge: Bool = false, dismissDisabled: Bool = false) {
        _isLarge = State(initialValue: startLarge)
        self.dismissDisabled = dismissDisabled
    }

    func body(content: Content) -> some View {
        detents(content)
            .environment(\.nowPlayingInSheet, true)
            .environment(\.pageOpening, opening)
            .environment(\.skeletonShape, .list)
            #if DEBUG
            .onAppear { opening.trace(Content.self) }
            #endif
            .interactiveDismissDisabled(settling || dismissDisabled)
            .onPreferenceChange(NowPlayingBarProvidedKey.self) { listDrawsNowPlaying = $0 }
            // The content came to need the room (`sheetPrefersLarge`): lift once, as the keyboard does.
            .onPreferenceChange(SheetPrefersLargeKey.self) { if $0 { isLarge = true } }
            // A plain inset since 2026-11-01: the sheet's content ends above the player. It was the
            // iOS 26 `safeAreaBar` for its scroll-edge fade, which never showed in a sheet, so the text
            // ran under the player in full ink (Abu: "it gets cut off, it's not a safe area inset").
            .safeAreaInset(edge: .bottom, spacing: 0) { nowPlayingInset }
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + Self.settleDuration) { settling = false }
            }
    }

    /// The Now Playing bar at the foot of the sheet while a recitation plays (Abu, 2026-10-26: "put
    /// now playing view in hold down ayah sheet, put it in every sheet"), the inset every list draws
    /// (`ConditionalListStyle`), for a sheet built on a `ScrollView`: the ayah actions sheet, the
    /// tafsir and word cards, Share Ayah. A sheet whose List already draws the bar gets nothing here, and
    /// neither does one in a `SheetNavigationContainer`, whose screens draw their own (`sheetNowPlayingBar()`):
    /// this copy would sit outside the navigation stack, where its inset never reaches the content.
    @ViewBuilder
    private var nowPlayingInset: some View {
        if !listDrawsNowPlaying, playback.showsBar, let bar = playback.barContent {
            NowPlayingBarStack(bar: bar, shown: playback.showsBar)
        }
    }

    /// The keyboard came up for a field in THIS sheet while it stood at the medium detent: commit the
    /// large detent. UIKit already lifts a medium sheet to make room for the keyboard, so nothing moves
    /// that was not already moving; what changes is the way OUT. Closed with the keyboard up (the X, a
    /// pick, a swipe), a sheet that was merely lifted snapped back toward its medium height while
    /// sliding away, its content re-laid out mid-slide (Abu, 2026-10-23, Choose Surah: "when it's half
    /// screen and I type and then dismiss it does a weird glitch thing"; frame-scanned on the
    /// simulator: the sheet jumped about 90 pt down a quarter of the way out and its search bar
    /// vanished). At a committed large detent the same close is one clean slide (checked first with
    /// `-sheetLarge`). The sheet then STAYS large once the keyboard goes, which the results it was
    /// typed for want anyway; it can still be dragged back down. Every sheet with a search bar or a
    /// text field gets this, so none of them needs to open full screen for it.
    private func growForKeyboard() {
        guard !isLarge else { return }
        isLarge = true
    }

    @ViewBuilder
    private func detents(_ content: Content) -> some View {
        if #available(iOS 16.0, *) {
            if UIDevice.current.userInterfaceIdiom == .phone {
                content
                    .background(SheetKeyboardProbe(onKeyboard: growForKeyboard))
                    .presentationDetents(
                        Self.forceLarge ? [.large] : [.medium, .large],
                        selection: Binding(
                            get: { (isLarge || Self.forceLarge) ? .large : .medium },
                            set: { isLarge = $0 == .large }
                        )
                    )
                    .presentationDragIndicator(.visible)
            } else {
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.hidden)
            }
        } else {
            content
        }
    }
}

/// A sheet's content asking for the large detent (`View.sheetPrefersLarge`).
struct SheetPrefersLargeKey: PreferenceKey {
    static var defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

extension View {
    /// Lifts the standard sheet this view is in (`smallMediumSheetPresentation`) to its large detent
    /// the moment `prefers` turns true: for content that comes to need the room after the sheet
    /// opened (Share Ayah switched from its text to its card, which is drawn at its real size). Only
    /// the change lifts it, so a sheet dragged back down to medium afterwards stays where it was put.
    func sheetPrefersLarge(_ prefers: Bool) -> some View {
        preference(key: SheetPrefersLargeKey.self, value: prefers)
    }
}

/// Reports a keyboard coming up for a first responder inside the sheet this view sits in, and not for
/// one in a sheet stacked above it or anywhere else: the keyboard notification is app-wide, so the probe
/// finds the root of its own presentation up the responder chain and checks that the first responder is
/// a descendant of that controller's view. Inert otherwise: no size of its own, no touches.
private struct SheetKeyboardProbe: UIViewRepresentable {
    let onKeyboard: () -> Void

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.onKeyboard = onKeyboard
        return view
    }

    func updateUIView(_ view: ProbeView, context: Context) {
        view.onKeyboard = onKeyboard
    }

    final class ProbeView: UIView {
        var onKeyboard: (() -> Void)?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            backgroundColor = .clear
            // Selector-based, so the observation ends with the view and nothing has to be removed.
            NotificationCenter.default.addObserver(
                self, selector: #selector(keyboardWillShow),
                name: UIResponder.keyboardWillShowNotification, object: nil
            )
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        @objc private func keyboardWillShow() {
            guard let window, let sheet = presentedRoot,
                  let responder = Self.firstResponder(in: window),
                  responder.isDescendant(of: sheet.view) else { return }
            onKeyboard?()
        }

        /// The root of the presentation this view is part of: up the responder chain to the first view
        /// controller that is presented, then up its parents. A navigation stack inside the sheet is a
        /// CHILD of the presented controller, and a `.searchable` field lives in its bar, outside the
        /// content's own view, so the check has to be against the root.
        private var presentedRoot: UIViewController? {
            var responder: UIResponder? = next
            while let current = responder {
                if let controller = current as? UIViewController, controller.presentingViewController != nil {
                    var root = controller
                    while let parent = root.parent { root = parent }
                    return root
                }
                responder = current.next
            }
            return nil
        }

        private static func firstResponder(in view: UIView) -> UIView? {
            if view.isFirstResponder { return view }
            for subview in view.subviews {
                if let found = firstResponder(in: subview) { return found }
            }
            return nil
        }
    }
}

/// The standard sheet toolbar: an X to close, and (when the sheet edits something) a checkmark to confirm.
///
/// This exact pair was copy-pasted into a dozen sheets, and had already drifted - one used `.subheadline`
/// where the rest used `.body`, several dropped the accent tint, and a few sheets used a text "Done" button or
/// had no dismiss control at all. Defining it once means every sheet dismisses the same way.
struct SheetDismissToolbar: ViewModifier {
    @Environment(\.appearance) private var appearance
    @Environment(\.dismiss) private var dismiss

    /// When non-nil, a checkmark is shown. Returning `false` keeps the sheet open (e.g. a failed validation).
    var onConfirm: (() -> Bool)?
    /// Asked before the X closes the sheet. Returning `false` keeps it open (writing that would be lost).
    var onClose: (() -> Bool)? = nil

    // Branching happens here at the VIEW level, not inside the `toolbar` builder: `ToolbarContentBuilder`'s
    // `if` needs iOS 16, and the app deploys to 15.
    @ViewBuilder
    func body(content: Content) -> some View {
        if let onConfirm {
            content
                .toolbar { closeItem }
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button {
                            Settings.shared.hapticFeedback()
                            if onConfirm() { dismiss() }
                        } label: {
                            Image(systemName: "checkmark")
                                .font(.body.weight(.semibold))
                        }
                        .tint(appearance.accent)
                        .accessibilityLabel("Done")
                    }
                }
        } else {
            content.toolbar { closeItem }
        }
    }

    private var closeItem: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button {
                Settings.shared.hapticFeedback()
                if onClose?() ?? true { dismiss() }
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
            }
            .tint(appearance.accent)
            .accessibilityLabel("Close")
        }
    }
}

/// The keyboard bar's "finished typing" control: the sheet toolbar's checkmark, in the same weight and
/// tint, where a text "Done" stood until 2026-11-29 (Abu: "DONT SAY DONE ... or have text for the
/// toolbar have check and x mark"). The word is kept for VoiceOver, which has no glyph to read.
///
/// The accent is read off `Settings`, not the environment: a keyboard bar is hosted outside the view
/// that declares it and does not reliably inherit that view's custom environment values.
struct KeyboardDoneButton: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "checkmark")
                .font(.body.weight(.semibold))
        }
        .tint(Settings.shared.accentColor.color)
        .accessibilityLabel("Done")
    }
}
#endif

extension View {
    func conditionalGlassEffect(
        clear: Bool = false,
        rectangle: Bool = false,
        circle: Bool = false,
        useColor: Double? = nil,
        customTint: Color? = nil,
        interactive: Bool = true,
        themeTint: Bool = true,
        flat: Bool = false,
        systemGlass: Bool = false,
        inRow: Bool = false,
        cornerRadius: CGFloat? = nil,
        chip: Font.TextStyle? = nil
    ) -> some View {
        modifier(ConditionalGlassEffect(clear: clear, rectangle: rectangle, circle: circle, useColor: useColor, customTint: customTint, interactive: interactive, themeTint: themeTint, flat: flat, systemGlass: systemGlass, inRow: inRow, cornerRadius: cornerRadius, chip: chip))
    }

    /// The shape of something in the CONTENT layer: a card, a tile, a banner, a read-only badge or
    /// count, a button that repeats down a scrolling list. The Classic Look's fill and hairline on
    /// every system and in both looks; glass only under the Adhan tab's whole-tab sky, or everywhere
    /// with the Liquid Glass Everywhere setting on (see `ConditionalGlassEffect.surface`).
    ///
    /// Which one a new shape takes: `conditionalGlassEffect` if it FLOATS over the page (a bar, a
    /// pinned or floating header, an overlay, a control in one of those) or if it is a button that
    /// acts and stands alone (a call to action, an action tile, the location pill); `contentSurface`
    /// for everything else. The parameters mean what they mean there, and still shape the fallback
    /// (`clear` is the thinner fill, `flat` skips the material) and the sky's glass.
    func contentSurface(
        clear: Bool = false,
        rectangle: Bool = false,
        circle: Bool = false,
        useColor: Double? = nil,
        customTint: Color? = nil,
        interactive: Bool = true,
        themeTint: Bool = true,
        flat: Bool = false,
        inRow: Bool = false,
        cornerRadius: CGFloat? = nil,
        chip: Font.TextStyle? = nil
    ) -> some View {
        modifier(ConditionalGlassEffect(clear: clear, rectangle: rectangle, circle: circle, useColor: useColor, customTint: customTint, interactive: interactive, themeTint: themeTint, flat: flat, inRow: inRow, cornerRadius: cornerRadius, chip: chip, surface: true))
    }

    #if os(iOS)
    /// The glass under a title that is a button in the navigation bar, beside the system's own round
    /// buttons: the same color as theirs (Abu, 2026-12-25: "the color of the background is different from
    /// the other buttons??"). See `BarTitleGlass`.
    func barTitleGlass() -> some View {
        modifier(BarTitleGlass())
    }
    #endif

    /// What a mouse or a trackpad's pointer does over a control the app draws for itself: the system's
    /// highlight, in the control's own shape (pointing-devices.md: "Prefer system-provided pointer
    /// effects for custom elements that behave like standard elements"). The system gives it to bar
    /// buttons, tabs and menus unasked; a `.plain` button says nothing under a pointer.
    ///
    /// On the tiles, the capsules and the button styles the whole app shares, never on a card that only
    /// shows something. iPad and Mac; an iPhone has no pointer, and its rows carry nothing extra.
    @ViewBuilder
    func pointerHighlight<S: Shape>(_ shape: S) -> some View {
        #if os(iOS)
        if UIDevice.current.userInterfaceIdiom == .pad {
            self
                .contentShape(.hoverEffect, shape)
                .hoverEffect(.highlight)
        } else {
            self
        }
        #else
        self
        #endif
    }

    /// The same for a tile in the app's standard rounded rectangle (`GlassCorner.rectangle`).
    func pointerHighlight() -> some View {
        pointerHighlight(RoundedRectangle(cornerRadius: GlassCorner.rectangle, style: .continuous))
    }

    /// Presents a `Menu`'s items in DECLARED order, top to bottom, wherever the menu pops up from.
    /// iOS's automatic ordering reverses a menu that opens UPWARD (e.g. from a play button at the bottom
    /// of the screen) so the first-declared item lands nearest the finger - which visually dumped
    /// "Choose Reciter" to the BOTTOM of every play menu that deliberately declares it first. No-op below
    /// iOS 16, where the modifier doesn't exist and menus keep the system behavior.
    @ViewBuilder
    func fixedMenuOrder() -> some View {
        if #available(iOS 16.0, watchOS 9.0, *) {
            self.menuOrder(.fixed)
        } else {
            self
        }
    }

    #if os(iOS)
    /// `startLarge` opens the sheet at full height (see `SheetPresentationModifier.isLarge`);
    /// `dismissDisabled` is the sheet's own reason to refuse interactive dismissal (see
    /// `SheetPresentationModifier.dismissDisabled`). Every standard sheet also refuses it for its
    /// first moments on screen (`SheetPresentationModifier.settling`).
    func smallMediumSheetPresentation(startLarge: Bool = false, dismissDisabled: Bool = false) -> some View {
        modifier(SheetPresentationModifier(startLarge: startLarge, dismissDisabled: dismissDisabled))
    }

    /// An X to close, plus an optional checkmark to confirm. See `SheetDismissToolbar`.
    func sheetDismissToolbar(onConfirm: (() -> Bool)? = nil, onClose: (() -> Bool)? = nil) -> some View {
        modifier(SheetDismissToolbar(onConfirm: onConfirm, onClose: onClose))
    }

    /// `sheetDismissToolbar()` only when this copy of the screen IS a sheet. For the views that are
    /// reached both ways (pushed onto a stack and presented as a sheet): a pushed copy already has
    /// the stack's back button, and a second dismiss control beside it is wrong.
    @ViewBuilder
    func sheetDismissToolbarIf(_ isSheet: Bool, onConfirm: (() -> Bool)? = nil) -> some View {
        if isSheet { modifier(SheetDismissToolbar(onConfirm: onConfirm)) } else { self }
    }
    #endif
}

#if os(iOS)
// MARK: - Cards at their controls

/// A card at a small control (a chip, a term, a legend tile): above or below it, on whichever side leaves it
/// more room, with a beak at the control. The app draws it on the control's own screen (`CardStagePresenter`);
/// UIKit presents nothing.
///
/// Until 2026-12-29 each control had the system's popover. Measured that day on the iPhone 17 Pro simulator
/// (Abu: "Tajweed popover still mad broken and laggy and stupid"):
/// - Going from one card to another was two presentations end to end, the old card's leaving and then the new
///   one's arriving, and the second waited on a poll for the first to finish (0.6 to 1.1 s). When the poll ran
///   out first, SwiftUI dropped the new card and the tile took a second tap.
/// - A tap on a tile under the open card never landed, and the system's clear glass showed that tile through
///   the card, so about half the Legend's tiles took two taps.
/// - Every open built a view controller and a glass popover, and the Legend kept "which card" in the page's own
///   state, so every open laid the whole page out again, twice.
/// Here a screen has one stage, kept after its first card. A card is a change of that stage's state: it opens in
/// one short motion, the next card takes its place in the same motion, and a touch anywhere else closes it and
/// still reaches what it touched (HIG, Popovers: "let people close one popover and open another with a single
/// click or tap"). The ground is a thick material, so the page under a card never reads as something to tap.
private struct CardAtControl<Card: View>: ViewModifier {
    @Binding var isPresented: Bool
    let card: () -> Card

    func body(content: Content) -> some View {
        content.overlay {
            CardAnchor(isPresented: $isPresented, card: card)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// `CardAtControl` for a card keyed by an item.
private struct CardAtControlForItem<Item: Identifiable, Card: View>: ViewModifier {
    @Binding var item: Item?
    let card: (Item) -> Card

    func body(content: Content) -> some View {
        content.overlay {
            CardAnchor(isPresented: Binding(get: { item != nil }, set: { if !$0 { item = nil } })) {
                if let item { card(item) }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

private struct CardControlsReachableKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    /// False on a page kept mounted but not shown (the Legend's other two): a card asked for there stays down.
    var cardControlsReachable: Bool {
        get { self[CardControlsReachableKey.self] }
        set { self[CardControlsReachableKey.self] = newValue }
    }
}

// MARK: The control's side

/// Stands at the control's exact frame: where the card points, and the way to the screen it is drawn on.
/// It takes no touches, so the control under it is tapped as always.
private struct CardAnchor<Card: View>: UIViewRepresentable {
    @Environment(\.cardControlsReachable) private var isReachable
    @Binding var isPresented: Bool
    @ViewBuilder let card: () -> Card

    func makeUIView(context: Context) -> CardAnchorView { CardAnchorView() }

    func updateUIView(_ view: CardAnchorView, context: Context) {
        // The card is drawn in another hosting view, which inherits nothing: it takes the control's whole
        // environment, as it had inside the system's popover.
        let environment = context.environment
        let card = card
        let isPresented = $isPresented
        view.setOpen = { if isPresented.wrappedValue != $0 { isPresented.wrappedValue = $0 } }
        view.makeCard = { AnyView(card().environment(\.self, environment)) }
        view.colorScheme = environment.colorScheme
        view.sync(open: self.isPresented && isReachable)
    }

    static func dismantleUIView(_ view: CardAnchorView, coordinator: ()) {
        view.retire()
    }
}

final class CardAnchorView: UIView {
    var setOpen: (Bool) -> Void = { _ in }
    var makeCard: () -> AnyView = { AnyView(EmptyView()) }
    var colorScheme = ColorScheme.light
    private(set) var isShown = false
    /// Asked to show before it had a window or a frame (a card opened as its page appears).
    private var isWaiting = false
    private weak var stage: CardStagePresenter?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) { nil }

    /// What the control's state says, on every update of it.
    func sync(open: Bool) {
        if open {
            if isShown { stage?.refresh(self) } else { show() }
        } else {
            isWaiting = false
            guard isShown else { return }
            isShown = false
            stage?.hide(self)
        }
    }

    private func show() {
        guard window != nil, bounds.width > 0, let stage = CardStagePresenter.stage(for: self) else {
            isWaiting = true
            return
        }
        isWaiting = false
        isShown = true
        self.stage = stage
        stage.show(self)
    }

    /// Closed from outside the control: a touch elsewhere, or another control's card. The state is written on
    /// the next turn of the run loop, since this can be reached from inside a view update.
    func close() {
        guard isShown else { return }
        isShown = false
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.isShown else { return }
            self.setOpen(false)
        }
    }

    func retire() {
        isWaiting = false
        guard isShown else { return }
        isShown = false
        stage?.hide(self)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            guard isShown else { return }
            stage?.hide(self)
            close()
        } else if isWaiting {
            DispatchQueue.main.async { [weak self] in
                guard let self, self.isWaiting else { return }
                self.show()
            }
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if isWaiting { show() }
    }
}

// MARK: A card with no control of its own

/// A card at the place that was touched (`LastTouch`), for a question asked by code: a menu's item, a swipe, a row that
/// does something else first. The same stage and the same look as a card at its control. One at a time; a touch
/// anywhere else closes it unanswered.
@MainActor
enum CardAtTouch {
    private static var anchor: CardAnchorView?

    /// `card` is handed the way to close itself. Raised a turn later, when the menu that asked has let go of the screen.
    static func present<Card: View>(@ViewBuilder _ card: @escaping (_ close: @escaping () -> Void) -> Card) {
        DispatchQueue.main.async {
            guard let top = topmostViewController(), let ground = top.view else { return }
            dismiss()
            let view = CardAnchorView()
            // A question nobody touched for (a key on a Mac) stands at the foot of the screen.
            view.frame = LastTouch.rect(in: ground)
                ?? CGRect(x: ground.bounds.midX - 18, y: ground.bounds.maxY - ground.safeAreaInsets.bottom - 36, width: 36, height: 36)
            view.colorScheme = ground.traitCollection.userInterfaceStyle == .dark ? .dark : .light
            view.makeCard = { AnyView(card { dismiss() }) }
            view.setOpen = { [weak view] open in if !open, anchor === view { dismiss() } }
            ground.addSubview(view)
            anchor = view
            view.sync(open: true)
        }
    }

    static func dismiss() {
        guard let view = anchor else { return }
        anchor = nil
        view.sync(open: false)
        view.removeFromSuperview()
    }
}

// MARK: The stage

private enum CardStageMetrics {
    /// From the card to the screen's edges and its safe areas.
    static let margin: CGFloat = 8
    /// From the control to the beak's tip.
    static let gap: CGFloat = 2
    static let beak = CGSize(width: 28, height: 12)
    static let corner: CGFloat = 24
    static let space = "cardStage"
}

final class CardStageModel: ObservableObject {
    struct Shown {
        /// A new number for every card, so one card leaves and the next arrives.
        let id: Int
        /// The control's frame on the stage.
        var anchor: CGRect
        var card: AnyView
        /// The control's, for what the card stands on: a page under a drawn sky is dark on a phone that is light, and
        /// its cards were white words on white.
        var colorScheme: ColorScheme
    }

    @Published var shown: Shown?
    /// The part of the stage a card may stand in: what is on screen, inside the safe areas and above the keyboard.
    @Published var region: CGRect = .zero
    @Published var bounds: CGRect = .zero
    /// Where the card stands, for the stage's hit test. Not published: nothing is drawn from it.
    var frame: CGRect = .zero
}

/// One screen's stage: the root of the window or a sheet, whichever the control is on. A sheet has its own, so
/// a card stays on the sheet that asked for it and goes when that sheet goes.
final class CardStagePresenter: NSObject {
    private static var key: UInt8 = 0

    /// The stage of the topmost presented screen that holds `anchor`, made on first use and kept by that screen.
    static func stage(for anchor: UIView) -> CardStagePresenter? {
        guard let window = anchor.window, var top = window.rootViewController else { return nil }
        var root = top
        while let next = top.presentedViewController, !next.isBeingDismissed {
            top = next
            if next.isViewLoaded, anchor.isDescendant(of: next.view) { root = next }
        }
        if let stage = objc_getAssociatedObject(root, &key) as? CardStagePresenter { return stage }
        let stage = CardStagePresenter(root: root)
        objc_setAssociatedObject(root, &key, stage, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        return stage
    }

    private weak var root: UIViewController?
    private let model = CardStageModel()
    private let overlay = CardStageOverlay()
    private let host: UIHostingController<CardStage>
    private weak var owner: CardAnchorView?
    private var watcher: CardTouchWatcher?
    private var putAway: DispatchWorkItem?
    private var count = 0
    private var isInstalled = false

    private init(root: UIViewController) {
        self.root = root
        host = UIHostingController(rootView: CardStage(model: model))
        super.init()
        host.view.backgroundColor = .clear
        if #available(iOS 16.4, *) { host.safeAreaRegions = [] }
        overlay.model = model
        overlay.laidOut = { [weak self] in self?.follow() }
        overlay.escaped = { [weak self] in self?.closeOwner() }
    }

    func show(_ anchor: CardAnchorView) {
        guard let ground = root?.view else { return }
        if let owner, owner !== anchor { owner.close() }
        owner = anchor
        install(on: ground)
        putAway?.cancel()
        measure()
        count += 1
        model.shown = CardStageModel.Shown(id: count, anchor: anchor.convert(anchor.bounds, to: overlay), card: anchor.makeCard(),
                                               colorScheme: anchor.colorScheme)
        watch()
        overlay.accessibilityViewIsModal = true
        UIAccessibility.post(notification: .screenChanged, argument: host.view)
    }

    /// The same card, drawn again from the control's latest state and environment.
    func refresh(_ anchor: CardAnchorView) {
        guard owner === anchor, var shown = model.shown else { return }
        shown.card = anchor.makeCard()
        shown.colorScheme = anchor.colorScheme
        shown.anchor = anchor.convert(anchor.bounds, to: overlay)
        model.shown = shown
    }

    func hide(_ anchor: CardAnchorView) {
        guard owner === anchor else { return }
        owner = nil
        model.frame = .zero
        model.shown = nil
        unwatch()
        overlay.accessibilityViewIsModal = false
        UIAccessibility.post(notification: .screenChanged, argument: nil)
        // The stage stays in the screen, hidden once the card has faded: the next card costs no new view.
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.owner == nil else { return }
            self.overlay.isHidden = true
        }
        putAway = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }

    private func closeOwner() {
        guard let owner else { return }
        owner.close()
        hide(owner)
    }

    private func install(on ground: UIView) {
        if !isInstalled, let root {
            isInstalled = true
            overlay.frame = ground.bounds
            overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            root.addChild(host)
            ground.addSubview(overlay)
            host.view.frame = overlay.bounds
            host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            overlay.addSubview(host.view)
            host.didMove(toParent: root)
        } else if overlay.superview !== ground {
            overlay.frame = ground.bounds
            ground.addSubview(overlay)
        }
        ground.bringSubviewToFront(overlay)
        overlay.isHidden = false
    }

    private func measure() {
        var region = overlay.bounds
        if let window = overlay.window {
            var seen = window.bounds.inset(by: window.safeAreaInsets)
            let keys = window.keyboardLayoutGuide.layoutFrame
            if keys.minY > seen.minY, keys.minY < seen.maxY { seen.size.height = keys.minY - seen.minY }
            region = region.intersection(overlay.convert(seen, from: window))
        }
        region = region.insetBy(dx: CardStageMetrics.margin, dy: CardStageMetrics.margin)
        if model.bounds != overlay.bounds { model.bounds = overlay.bounds }
        if model.region != region { model.region = region }
    }

    /// The screen was laid out again (a turn of the phone, a sheet at another height): the card goes where its
    /// control went.
    private func follow() {
        guard let owner, owner.window != nil, var shown = model.shown else { return }
        measure()
        let anchor = owner.convert(owner.bounds, to: overlay)
        guard anchor != shown.anchor else { return }
        shown.anchor = anchor
        model.shown = shown
    }

    // MARK: A touch anywhere else

    private func watch() {
        guard watcher == nil, let window = overlay.window else { return }
        let watcher = CardTouchWatcher(target: nil, action: nil)
        watcher.began = { [weak self] in self?.touched($0) }
        window.addGestureRecognizer(watcher)
        self.watcher = watcher
    }

    private func unwatch() {
        guard let watcher else { return }
        watcher.view?.removeGestureRecognizer(watcher)
        self.watcher = nil
    }

    /// A finger came down. On the card: nothing. On the card's own control: nothing, its own tap closes the card.
    /// On a screen above this one (a color picker the card opened): nothing. Anywhere else the card goes, and the
    /// touch carries on to what it landed on, so the next tile opens in that same tap and a drag scrolls at once.
    private func touched(_ touch: UITouch) {
        guard let owner, let ground = root?.view, let view = touch.view, view.isDescendant(of: ground) else { return }
        if model.frame.contains(touch.location(in: overlay)) { return }
        if owner.bounds.contains(touch.location(in: owner)) { return }
        closeOwner()
    }
}

/// Covers the screen and takes touches only where the card is.
private final class CardStageOverlay: UIView {
    weak var model: CardStageModel?
    var laidOut: () -> Void = {}
    var escaped: () -> Void = {}

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard let model, model.shown != nil, model.frame.contains(point) else { return nil }
        return super.hitTest(point, with: event)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        laidOut()
    }

    override func accessibilityPerformEscape() -> Bool {
        escaped()
        return true
    }
}

/// Sees every finger come down in the window and claims none: it fails at once, so no other gesture waits on it.
final class CardTouchWatcher: UIGestureRecognizer {
    var began: ((UITouch) -> Void)?

    override init(target: Any?, action: Selector?) {
        super.init(target: target, action: action)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        if let touch = touches.first { began?(touch) }
        state = .failed
    }

    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }
}

private struct CardStage: View {
    @ObservedObject var model: CardStageModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let shown = model.shown {
                // The page steps back a little, so the card reads as the thing in front.
                Color.black.opacity(colorScheme == .dark ? 0.26 : 0.1)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .transition(.opacity)
                CardBubble(shown: shown, region: model.region) { [model] in model.frame = $0 }
                    .id(shown.id)
                    .transition(arrival(of: shown))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .coordinateSpace(name: CardStageMetrics.space)
        .ignoresSafeArea()
        // The stage is measured in the screen's own points, left to right; the card inside keeps its language's
        // direction, which came with its environment.
        .environment(\.layoutDirection, .leftToRight)
        // In with a soft spring, out faster: a card that lingers after the tap that sent it away reads as lag. (The
        // spring was 0.2 until 2026-12-30, when Abu said it "seems instant how the popover comes". What made the old
        // cards lag was two presentations end to end, not the length of a motion: this one starts with the tap, and
        // the card takes touches from its first frame.)
        .animation(model.shown == nil ? .easeOut(duration: 0.16) : reduceMotion ? .easeOut(duration: 0.2) : .cardOpens,
                   value: model.shown?.id)
    }

    /// Out of its control and back to it: the card grows from the beak's tip, and fades as it starts back.
    private func arrival(of shown: CardStageModel.Shown) -> AnyTransition {
        guard !reduceMotion, model.bounds.width > 0, model.bounds.height > 0 else { return .opacity }
        let below = CardPlacement.opensBelow(shown.anchor, in: model.region)
        let tip = UnitPoint(x: shown.anchor.midX / model.bounds.width,
                            y: (below ? shown.anchor.maxY : shown.anchor.minY) / model.bounds.height)
        return .asymmetric(insertion: .scale(scale: 0.72, anchor: tip).combined(with: .opacity),
                           removal: .scale(scale: 0.94, anchor: tip).combined(with: .opacity))
    }
}

/// What every card stands on.
private struct CardGround: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: CardStageMetrics.corner, style: .continuous)
        content
            .background(.thickMaterial)
            .clipShape(shape)
            .overlay { shape.strokeBorder(Color.primary.opacity(0.1), lineWidth: 1).allowsHitTesting(false) }
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.45 : 0.2), radius: 20, y: 8)
    }
}

private struct CardBubble: View {
    let shown: CardStageModel.Shown
    let region: CGRect
    let report: (CGRect) -> Void

    var body: some View {
        let below = CardPlacement.opensBelow(shown.anchor, in: region)
        CardPlacement(anchor: shown.anchor, region: region, below: below) {
            shown.card
                .cardGround()
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(CardStageMetrics.space)) } action: { report($0) }
            CardBeak()
                .fill(.thickMaterial)
                .frame(width: CardStageMetrics.beak.width, height: CardStageMetrics.beak.height)
                .rotationEffect(below ? .zero : .degrees(180))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .environment(\.colorScheme, shown.colorScheme)
    }
}

/// The beak, pointing up: a card under its control. Turned over for a card above it.
private struct CardBeak: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.midX - 3, y: rect.minY + 2.5),
                          control: CGPoint(x: rect.minX + rect.width * 0.3, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.midX + 3, y: rect.minY + 2.5),
                          control: CGPoint(x: rect.midX, y: rect.minY - 0.5))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY),
                          control: CGPoint(x: rect.maxX - rect.width * 0.3, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// Places the card and its beak on the stage: the card as tall as it wants where the side has the room, a scroll
/// where it has not (the card's own `ViewThatFits`), its middle on the control's and never past the region.
private struct CardPlacement: Layout {
    let anchor: CGRect
    let region: CGRect
    let below: Bool

    /// The side with more room. A control in the upper half opens its card under it.
    static func opensBelow(_ anchor: CGRect, in region: CGRect) -> Bool {
        region.maxY - anchor.maxY >= anchor.minY - region.minY
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2, region.width > 0, region.height > 0 else { return }
        let beak = CardStageMetrics.beak
        let reach = CardStageMetrics.gap + beak.height
        let room = below ? region.maxY - anchor.maxY - reach : anchor.minY - reach - region.minY
        // A control in the middle of a short screen leaves neither side much: the card then takes what it needs
        // of the region and covers its control.
        let tallest = max(room, min(region.height, 220))
        var size = subviews[0].sizeThatFits(ProposedViewSize(width: region.width, height: nil))
        if size.height > tallest {
            size = subviews[0].sizeThatFits(ProposedViewSize(width: region.width, height: tallest))
            size.height = min(size.height, tallest)
        }
        let x = min(max(anchor.midX - size.width / 2, region.minX), max(region.maxX - size.width, region.minX))
        var y = below ? anchor.maxY + reach : anchor.minY - reach - size.height
        y = min(max(y, region.minY), max(region.maxY - size.height, region.minY))
        subviews[0].place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + y), proposal: ProposedViewSize(size))

        let inset = CardStageMetrics.corner + beak.width / 2 - 6
        let beakX = min(max(anchor.midX, x + inset), max(x + size.width - inset, x + inset))
        let beakY = below ? y - beak.height + 1 : y + size.height - 1
        subviews[1].place(at: CGPoint(x: bounds.minX + beakX - beak.width / 2, y: bounds.minY + beakY),
                          proposal: ProposedViewSize(beak))
    }
}

extension View {
    /// A card at this control, above or below it, never beside it (`CardAtControl`). One card at a time on a
    /// screen: opening another closes this one and sets `isPresented` false. `switches` is no longer needed
    /// (every touch outside a card reaches what it touched) and is kept for the callers that pass it.
    func cardPopover<Card: View>(isPresented: Binding<Bool>, switches: Bool = true,
                                 @ViewBuilder card: @escaping () -> Card) -> some View {
        modifier(CardAtControl(isPresented: isPresented, card: card))
    }

    /// A card for `item` at this control, above or below it, never beside it.
    func cardPopover<Item: Identifiable, Card: View>(item: Binding<Item?>, @ViewBuilder card: @escaping (Item) -> Card) -> some View {
        modifier(CardAtControlForItem(item: item, card: card))
    }

    /// A card's width: `ideal` where the screen has the room, narrower where it has not.
    func popoverCardWidth(_ ideal: CGFloat) -> some View {
        frame(minWidth: 0, idealWidth: ideal, maxWidth: ideal, alignment: .leading)
    }

    /// The ground of a card at its control, for one a screen draws itself (`ReaderJumpCard`).
    func cardGround() -> some View { modifier(CardGround()) }
}

extension Animation {
    /// A card coming out of its control.
    static var cardOpens: Animation { .spring(response: 0.36, dampingFraction: 0.84) }
}

// MARK: - A finger over a card's choices

/// Where each choice stands, for the finger. A box, not state: nothing is drawn from it.
final class SlidePlaces<ID: Hashable> {
    var frames: [ID: CGRect] = [:]
    fileprivate var lastChoice = Date.distantPast
}

/// One surface over all of a card's choices, as Datapad's menu has over its tiles (Abu, 2026-12-30: "allow me to like
/// slide it with my hands rather than just be buttons have it be either"). A tap chooses the one under it. A finger that
/// rests on them and slides lights each as it comes to it, with a tick, and chooses the one it is lifted from; lifted
/// off them all, it chooses nothing.
///
/// Where the card `scrolls`, a finger that moves at once scrolls it, and one that rests for a moment first slides.
private struct SlideToChoose<ID: Hashable>: ViewModifier {
    let offered: [ID]
    let places: SlidePlaces<ID>
    let space: String
    let scrolls: Bool
    @Binding var lit: ID?
    let choose: (ID) -> Void
    /// Taken back by the system with the touch, when that ends without being heard of.
    @GestureState private var isTouching = false

    func body(content: Content) -> some View {
        Group {
            if scrolls {
                content.contentShape(Rectangle()).gesture(tap.simultaneously(with: hold))
            } else {
                content.contentShape(Rectangle()).gesture(slide)
            }
        }
        .onChange(of: isTouching) { if !$0 { lit = nil } }
    }

    private var drag: DragGesture { DragGesture(minimumDistance: 0, coordinateSpace: .named(space)) }

    private var slide: some Gesture {
        drag
            .updating($isTouching) { _, state, _ in state = true }
            .onChanged { light(at: $0.location, ticks: $0.translation != .zero) }
            .onEnded { take(at: $0.location) }
    }

    private var tap: some Gesture {
        SpatialTapGesture(coordinateSpace: .named(space)).onEnded { take(at: $0.location) }
    }

    private var hold: some Gesture {
        LongPressGesture(minimumDuration: 0.18, maximumDistance: 8)
            .sequenced(before: drag)
            .updating($isTouching) { value, state, _ in if case .second = value { state = true } }
            // The first tick says that the finger slides now and no longer scrolls.
            .onChanged { if case .second(_, let drag?) = $0 { light(at: drag.location, ticks: true) } }
            .onEnded { if case .second(_, let drag?) = $0 { take(at: drag.location) } }
    }

    private func light(at point: CGPoint, ticks: Bool) {
        let next = choice(at: point)
        guard next != lit else { return }
        // A tick from one to the next. (Not for the first of a tap: choosing it is felt.)
        if next != nil, ticks { Settings.shared.hapticSelection() }
        lit = next
    }

    /// Once for each finger: a hold that never moved ends as a tap too.
    private func take(at point: CGPoint) {
        guard let chosen = choice(at: point), Date().timeIntervalSince(places.lastChoice) > 0.3 else { return }
        places.lastChoice = Date()
        choose(chosen)
    }

    /// The gaps between choices are shared out, so that no lift falls between two.
    private func choice(at point: CGPoint) -> ID? {
        offered.first { places.frames[$0]?.insetBy(dx: -4, dy: -3).contains(point) == true }
    }
}

extension View {
    /// Makes the choices inside, each a `slideChoice`, answer to a tap and to a finger that slides over them.
    /// In a card that `scrolls`, hold its scroll still while something is `lit` (`scrollDisabled`).
    func slideToChoose<ID: Hashable>(_ offered: [ID], places: SlidePlaces<ID>, space: String, scrolls: Bool = false, lit: Binding<ID?>,
                                     choose: @escaping (ID) -> Void) -> some View {
        modifier(SlideToChoose(offered: offered, places: places, space: space, scrolls: scrolls, lit: lit, choose: choose))
    }

    /// One choice under `slideToChoose`. The finger is the surface's, so this is a button to VoiceOver and a keyboard alone.
    func slideChoice<ID: Hashable>(_ id: ID, places: SlidePlaces<ID>, space: String, choose: @escaping (ID) -> Void) -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .named(space)) } action: { places.frames[id] = $0 }
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { choose(id) }
    }
}
#endif
