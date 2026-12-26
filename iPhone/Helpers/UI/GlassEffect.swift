import SwiftUI
import UIKit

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

    init(startLarge: Bool = false, dismissDisabled: Bool = false) {
        _isLarge = State(initialValue: startLarge)
        self.dismissDisabled = dismissDisabled
    }

    func body(content: Content) -> some View {
        detents(content)
            .environment(\.nowPlayingInSheet, true)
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
        if !listDrawsNowPlaying, playback.showsNowPlaying, let bar = playback.barContent {
            NowPlayingBarStack(bar: bar, shown: playback.showsNowPlaying)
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
// MARK: - Cards in popovers

/// A card in a popover at a small control (a chip, a term, a legend row), kept ABOVE or BELOW it on
/// whichever half of the screen leaves it more room, never beside it. Left to choose, UIKit set a tall
/// card beside a chip in the middle of the screen, where a 320 pt card got about 276 pt and lost both
/// its edges (Abu, 2026-12-09, the Asim card in the riwayat sheet: "the sheet gets cut off"). Above or
/// below, the card has the screen's width and scrolls for height (each card's `ViewThatFits`).
/// SwiftUI honours the edge on a phone from iOS 18.1; before that the system picks as it always has,
/// and `popoverCardWidth` lets the card narrow instead of clipping. The edge names the side of the
/// CARD its arrow sits on, not the side of the control: `.top` opens the card below the chip (measured
/// on the 17 Pro simulator, 2026-12-09; the other reading sent a lower-half chip's card off the bottom).
private struct VerticalCardPopover<Card: View>: ViewModifier {
    @Binding var isPresented: Bool
    /// False for a control that does more than show its card (`cardPopover(isPresented:switches:)`).
    let switches: Bool
    let card: () -> Card
    @State private var opensBelow = true

    func body(content: Content) -> some View {
        if #available(iOS 18.1, *) {
            // A flag, not the frame: the action then runs when the control crosses the middle, not on
            // every frame of a scroll for every chip on screen.
            let middle = UIScreen.main.bounds.height / 2
            content
                .onGeometryChange(for: Bool.self) { $0.frame(in: .global).midY < middle } action: { opensBelow = $0 }
                .overlay { marker }
                .popover(isPresented: $isPresented, arrowEdge: opensBelow ? .top : .bottom, content: probedCard)
        } else {
            content
                .overlay { marker }
                .popover(isPresented: $isPresented, content: probedCard)
        }
    }

    @ViewBuilder
    private var marker: some View {
        if switches { CardControlMarker(isPresented: $isPresented).accessibilityHidden(true) }
    }

    private func probedCard() -> some View {
        card().background { CardPassthroughProbe().accessibilityHidden(true) }
    }
}

// MARK: One tap from card to card

/// A view over each control that opens a card, so a tap on one control while another's card is up
/// closes that card AND opens its own.
///
/// iOS takes the first tap outside a popover for closing it and never hands it on, so in a grid of
/// tiles every second tile took two taps (Abu, 2026-12-21: "Sometimes I have to double tap a button for
/// the popover to pull up like for tajweed legend"). Apple asks for one: "let people close one popover
/// and open another with a single click or tap" (HIG, Popovers). UIKit has the door for it: the views in
/// a popover's `passthroughViews` still take touches while it is up. A SwiftUI button is no view of its
/// own, so this one stands over it, at its exact frame, and answers for it only then: with no card up it
/// is not there to a touch (`point(inside:)`), and the button takes it. Over it, not behind: iOS passes a
/// tap on only when the window's own hit test lands on one of those views, and in a List row that test
/// found the row (the Legend's Themes page). A tap anywhere else still only closes the card.
private struct CardControlMarker: UIViewRepresentable {
    @Environment(\.cardControlsReachable) private var isReachable
    @Binding var isPresented: Bool

    func makeUIView(context: Context) -> CardControlView { CardControlView() }

    func updateUIView(_ view: CardControlView, context: Context) {
        view.isOpen = isPresented
        view.isReachable = isReachable
        view.setOpen = { isPresented = $0 }
    }
}

private struct CardControlsReachableKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    /// False on a page kept mounted but not shown (the Legend's other two): its controls lie under the
    /// finger all the same, and a tap meant for the page on screen would open a card on the hidden one.
    var cardControlsReachable: Bool {
        get { self[CardControlsReachableKey.self] }
        set { self[CardControlsReachableKey.self] = newValue }
    }
}

final class CardControlView: UIView {
    var isOpen = false
    var isReachable = true
    var setOpen: (Bool) -> Void = { _ in }

    /// Every one alive, in every window. Weak: a tile scrolled out of a lazy stack leaves by itself.
    private static let all = NSHashTable<CardControlView>.weakObjects()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
        Self.all.add(self)
    }

    required init?(coder: NSCoder) { nil }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        guard isReachable, !isOpen, let window else { return false }
        return super.point(inside: point, with: event) && Self.all.allObjects.contains { $0.isOpen && $0.window === window }
    }

    /// The controls a tap may reach while a card is up over `screen`: every one on it but the card's own,
    /// whose tap closes its card as a tap outside does. Never one the screen covers (the reader under a sheet).
    static func reachable(on screen: UIView?) -> [UIView] {
        guard let screen else { return [] }
        return all.allObjects.filter { $0.isReachable && !$0.isOpen && $0.window != nil && $0.isDescendant(of: screen) }
    }

    /// The card on screen, told by the probe inside it.
    static weak var openCard: UIViewController?

    @objc private func tapped() {
        Settings.shared.hapticFeedback()
        for other in Self.all.allObjects where other !== self && other.isOpen && other.window === window {
            other.setOpen(false)
        }
        // Its own card once the other has left: asked for in the same moment, SwiftUI drops it when the two
        // controls share a List row (the Legend's Themes page), and the tile took a second tap after all.
        Self.whenGone(Self.openCard) { [weak self] in self?.setOpen(true) }
    }

    private static func whenGone(_ card: UIViewController?, tries: Int = 40, then open: @escaping () -> Void) {
        guard let card, card.presentingViewController != nil, tries > 0 else { return open() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.025) { whenGone(card, tries: tries - 1, then: open) }
    }
}

/// Inside a card: hands its popover the controls that may still be tapped. Asked again whenever the card
/// moves to a window or lays out, since the tiles under it can change while it is up.
private struct CardPassthroughProbe: UIViewRepresentable {
    func makeUIView(context: Context) -> ProbeView { ProbeView() }
    func updateUIView(_ view: ProbeView, context: Context) { view.connect() }

    final class ProbeView: UIView {
        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            connect()
        }

        func connect() {
            guard window != nil else { return }
            var responder: UIResponder? = self
            while let next = responder?.next {
                responder = next
                guard let controller = next as? UIViewController, let screen = controller.presentingViewController,
                      let popover = controller.popoverPresentationController else { continue }
                CardControlView.openCard = controller
                popover.passthroughViews = CardControlView.reachable(on: screen.view)
                return
            }
        }
    }
}

/// `VerticalCardPopover` for a popover keyed by an item.
private struct VerticalCardItemPopover<Item: Identifiable, Card: View>: ViewModifier {
    @Binding var item: Item?
    let card: (Item) -> Card
    @State private var opensBelow = true

    func body(content: Content) -> some View {
        if #available(iOS 18.1, *) {
            let middle = UIScreen.main.bounds.height / 2
            content
                .onGeometryChange(for: Bool.self) { $0.frame(in: .global).midY < middle } action: { opensBelow = $0 }
                .popover(item: $item, arrowEdge: opensBelow ? .top : .bottom, content: card)
        } else {
            content.popover(item: $item, content: card)
        }
    }
}

extension View {
    /// A card's popover above or below this control, never beside it (`VerticalCardPopover`).
    ///
    /// While one card is up, a tap on another such control closes it and opens the other's
    /// (`CardControlMarker`), by setting `isPresented` true: a binding made from a shared selection has
    /// to take a true as well as a false. `switches: false` keeps a control out of that, for one whose
    /// tap does more than show its card.
    func cardPopover<Card: View>(isPresented: Binding<Bool>, switches: Bool = true,
                                 @ViewBuilder card: @escaping () -> Card) -> some View {
        modifier(VerticalCardPopover(isPresented: isPresented, switches: switches, card: card))
    }

    /// A card's popover for `item`, above or below this control, never beside it.
    func cardPopover<Item: Identifiable, Card: View>(item: Binding<Item?>, @ViewBuilder card: @escaping (Item) -> Card) -> some View {
        modifier(VerticalCardItemPopover(item: item, card: card))
    }

    /// A popover card's width: `ideal` where the popover has the room, narrower where it has not. A
    /// fixed width was clipped at both edges by a popover narrower than it.
    func popoverCardWidth(_ ideal: CGFloat) -> some View {
        frame(minWidth: 0, idealWidth: ideal, maxWidth: ideal, alignment: .leading)
    }
}
#endif
