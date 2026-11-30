// The welcome's shared pieces and its middle pages. SplashScreen.swift runs the pages in order: what the
// app is, About You (AboutYouView.swift), Location and Notifications (`WelcomePermissionsPage`, Al-Adhan
// and Al-Islam), Simple or Full (`WelcomeModePage`, Al-Islam), and on Al-Islam the iCloud offer
// (CloudBackupViews.swift) as the stage after it. Every page is one idea that fits the screen without
// scrolling (Abu, 2026-11-05: "make them look beautiful make them simple make them clear"): the same
// `WelcomeHeader`, at most two lines under it, and the same `WelcomeActionBar` with a Skip that skips
// that page alone. Nothing leaves the whole walk at once (Abu, 2026-10-19: "have each page option have a
// skip button but don't have way to leave the tutorial completely"). Shared with the companion apps like
// the splash, so per-app content sits behind flags.
#if os(iOS)
import SwiftUI

// MARK: - The bar every page ends in

/// One glass primary button and, under it, a plain secondary (Skip, or Not Now on the Adhan tab's
/// sheet), with Back beside it where a page has a step to go back to. The splash, About You, the
/// permissions sheet and page and the iCloud offer all end this way; they used to carry their own
/// copies, already drifting in padding and weight.
struct WelcomeActionBar: View {
    /// The accent off the environment, so an accent change redraws this view (a bare `Settings` read
    /// in a view that observes nothing kept the old colour).
    @Environment(\.appearance) private var appearance

    let primaryTitle: String
    /// A symbol drawn in place of the title, which is then only what VoiceOver reads. A sheet's
    /// closing button is the check, never the word "Done" (Abu, 2026-11-29).
    var primarySystemImage: String? = nil
    var primaryEnabled = true
    /// A spinner leads the title and both buttons wait (a permission being asked, a backup saving).
    var primaryBusy = false
    /// Only when a test needs it: an identifier replaces the label as what `app.buttons[...]` finds.
    var primaryIdentifier: String? = nil
    let primaryAction: () -> Void
    var secondaryTitle: String? = nil
    var secondaryIdentifier: String? = nil
    var secondaryAction: () -> Void = {}
    /// Back to the page's previous step (About You's tailored page), on the leading half of the row.
    var backAction: (() -> Void)? = nil
    /// The secondary row's height is kept even with nothing in it, so a page without Skip (the
    /// welcome's first) has its button where the pages after it have theirs.
    var holdsSecondaryRow = false

    var body: some View {
        VStack(spacing: 6) {
            // The call to action every notice in the app ends with (`BetaTextConsentCard`, the Adhan
            // tab's location ask): glass with the accent in it and on its label
            // (`GlassActionButtonStyle`). From 2026-10-26 to 2026-11-18 it was the system's prominent
            // button, a solid accent slab under a white label.
            Button {
                Settings.shared.hapticFeedback()
                primaryAction()
            } label: {
                HStack(spacing: 8) {
                    if primaryBusy { ProgressView().tint(appearance.accent) }
                    // A new title (Get Started to Continue, Allow Location to Allow Notifications)
                    // comes in as the old one is gone: crossed, the two words overlapped mid-fade.
                    // In a ZStack, so the two never stand side by side either.
                    ZStack {
                        Group {
                            if let primarySystemImage {
                                Image(systemName: primarySystemImage)
                                    .font(.headline.weight(.bold))
                                    .accessibilityLabel(Text(primaryTitle))
                            } else {
                                Text(primaryTitle)
                                    .font(.headline)
                            }
                        }
                            .id(primarySystemImage ?? primaryTitle)
                            .transition(.asymmetric(
                                insertion: AnyTransition.opacity.animation(.easeOut(duration: 0.2).delay(0.1)),
                                removal: AnyTransition.opacity.animation(.easeIn(duration: 0.1))
                            ))
                    }
                }
            }
            .buttonStyle(.glassAction)
            .disabled(!primaryEnabled || primaryBusy)
            .animation(.easeInOut(duration: 0.2), value: primaryEnabled)
            .modifier(OptionalIdentifier(identifier: primaryIdentifier))

            if secondaryTitle != nil || backAction != nil || holdsSecondaryRow {
                HStack(spacing: 0) {
                    if let backAction {
                        secondaryButton(String(localized: "Back"), systemImage: "chevron.backward", identifier: "welcomeBack", action: backAction)
                    }
                    if let secondaryTitle {
                        secondaryButton(secondaryTitle, identifier: secondaryIdentifier, action: secondaryAction)
                    } else if backAction == nil {
                        // The row's height, held (`holdsSecondaryRow`).
                        secondaryButton(" ", identifier: nil, action: {})
                            .hidden()
                            .accessibilityHidden(true)
                    }
                }
                // Skip fading in under the welcome's first Continue, Back arriving beside it.
                .animation(.easeInOut(duration: 0.25), value: secondaryTitle)
                .animation(.easeInOut(duration: 0.25), value: backAction == nil)
            }
        }
    }

    private func secondaryButton(_ title: String, systemImage: String? = nil, identifier: String?,
                                 action: @escaping () -> Void) -> some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            HStack(spacing: 4) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.footnote.weight(.semibold))
                }
                Text(title)
            }
            .font(.subheadline.weight(.medium))
            // The accent, as a text link under a prominent button reads on the system's own sheets
            // ("Not Now" under "Continue").
            .foregroundColor(appearance.accent)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(primaryBusy)
        .modifier(OptionalIdentifier(identifier: identifier))
    }

    /// Always the same modifier, empty when there is no identifier: two branches made a different
    /// button of the same one, so a page's bar that gained an identifier (the welcome's About You,
    /// then Allow Location) swapped the whole button at once instead of fading its title. An empty
    /// identifier is none; `app.buttons["Continue"]` still finds the button by its label.
    private struct OptionalIdentifier: ViewModifier {
        let identifier: String?

        func body(content: Content) -> some View {
            content.accessibilityIdentifier(identifier ?? "")
        }
    }
}

/// What the bar shows, not what its buttons do: closures don't compare, and every action here reads
/// its page's state when tapped, not when the bar was made. (The splash tells pages apart by their
/// slot, `WelcomeBarPreference`, never by this: About You's bar and Simple or Full's read alike.)
extension WelcomeActionBar: Equatable {
    static func == (lhs: WelcomeActionBar, rhs: WelcomeActionBar) -> Bool {
        lhs.primaryTitle == rhs.primaryTitle
            && lhs.primaryEnabled == rhs.primaryEnabled
            && lhs.primaryBusy == rhs.primaryBusy
            && lhs.primaryIdentifier == rhs.primaryIdentifier
            && lhs.secondaryTitle == rhs.secondaryTitle
            && lhs.secondaryIdentifier == rhs.secondaryIdentifier
            && (lhs.backAction == nil) == (rhs.backAction == nil)
            && lhs.holdsSecondaryRow == rhs.holdsSecondaryRow
    }
}

// MARK: - One bar under every page

/// The splash draws ONE bar under all its pages, and each page hands its buttons up to it, so from
/// page to page the button stays where it is and only its title changes. Each page used to carry
/// its own bar and slid in whole, bar and all, past the one leaving, with Get Started 38 pt lower
/// than every Continue after it (Abu, 2026-11-27: the walk "looks so ugly and chopped").
///
/// The page's index while the splash hosts its bar; nil where a page draws its own (About You as a
/// stage of its own or a sheet).
private struct WelcomeBarSlotKey: EnvironmentKey {
    static let defaultValue: Int? = nil
}

extension EnvironmentValues {
    var welcomeBarSlot: Int? {
        get { self[WelcomeBarSlotKey.self] }
        set { self[WelcomeBarSlotKey.self] = newValue }
    }
}

/// The bars handed up, by page index. While one page leaves and the next arrives both are in the
/// tree; the splash shows the one for the page it is on.
struct WelcomeBarPreference: PreferenceKey {
    static let defaultValue: [Int: WelcomeActionBar] = [:]

    static func reduce(value: inout [Int: WelcomeActionBar], nextValue: () -> [Int: WelcomeActionBar]) {
        value.merge(nextValue()) { _, next in next }
    }
}

/// A page's bar: handed to the splash when it hosts one (`welcomeBarSlot`), drawn here otherwise.
struct WelcomePageBar: View {
    @Environment(\.welcomeBarSlot) private var slot

    let bar: WelcomeActionBar

    var body: some View {
        if let slot {
            Color.clear
                .frame(height: 0)
                .preference(key: WelcomeBarPreference.self, value: [slot: bar])
        } else {
            bar
                .frame(maxWidth: 560)
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
        }
    }
}

extension AnyTransition {
    /// A welcome page's content going and the next one's coming: the leaving page drifts a little
    /// toward `leavingTo` and is gone in `welcomePageExit`, and the next drifts in from `enteringFrom`
    /// as it goes. Nothing crosses the whole screen and two pages never stand half faded on top of
    /// each other, which is how the walk read when each page slid the full width with a fade on top.
    ///
    /// The change must not be made in a `withAnimation`: a transaction's curve replaces the timing
    /// carried here, and the two pages cross-fade as one.
    static func welcomePage(enteringFrom: HorizontalEdge, leavingTo: HorizontalEdge,
                            layoutDirection: LayoutDirection) -> AnyTransition {
        .asymmetric(
            insertion: AnyTransition.offset(x: welcomePageShift(toward: enteringFrom, layoutDirection))
                .combined(with: .opacity)
                .animation(.easeOut(duration: 0.32).delay(welcomePageExit)),
            removal: AnyTransition.offset(x: welcomePageShift(toward: leavingTo, layoutDirection))
                .combined(with: .opacity)
                .animation(.easeIn(duration: welcomePageExit))
        )
    }
}

/// How long a welcome page takes to leave (`AnyTransition.welcomePage`, and the last page before the
/// iCloud offer, SplashScreen.swift).
let welcomePageExit: Double = 0.16

/// How far a welcome page drifts as it comes or goes. `offset` does not mirror in a right-to-left
/// language; the edges do.
func welcomePageShift(toward edge: HorizontalEdge, _ layoutDirection: LayoutDirection) -> CGFloat {
    let distance: CGFloat = edge == .leading ? -36 : 36
    return layoutDirection == .rightToLeft ? -distance : distance
}

// MARK: - Where in the welcome

/// One capsule per page, the current one long and in the accent (the tips tour's footer, reused).
struct WelcomeProgressDots: View {
    @Environment(\.appearance) private var appearance

    let count: Int
    let index: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<max(count, 1), id: \.self) { page in
                Capsule()
                    .fill(page == index ? appearance.accent : Color.secondary.opacity(0.3))
                    .frame(width: page == index ? 18 : 6, height: 6)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: index)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(index + 1) of \(count)")
    }
}

// MARK: - The head of a page

/// What every page after the first opens with: one symbol on an accent tile, the title, and at most two
/// lines under it.
struct WelcomeHeader: View {
    @Environment(\.appearance) private var appearance

    let systemImage: String
    let title: String
    var text: String? = nil

    var body: some View {
        VStack(spacing: 8) {
            AccentIconChip(systemImage: systemImage, size: 64)
                .shadow(color: appearance.accent.opacity(0.35), radius: 14, y: 6)
                .padding(.bottom, 10)
                .accessibilityHidden(true)

            Text(title)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            if let text {
                Text(text)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// The filled card every welcome page puts its rows on: a surface with a hairline edge, not glass (on
/// this plain ground clear glass draws no surface in the light themes). Selected, it wears the accent.
struct WelcomeCardSurface: View {
    @Environment(\.appearance) private var appearance

    var selected = false

    var body: some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(selected ? appearance.accent.opacity(0.16) : Color(UIColor.secondarySystemBackground))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(selected ? appearance.accent : Color.primary.opacity(0.08), lineWidth: selected ? 2 : 1)
            )
    }
}

// MARK: - Location and Notifications

#if HAS_ADHAN
/// The two permissions as two rows with their status (PermissionsSheet.swift, `PermissionCards`) over ONE
/// button that walks them in turn: Allow Location, then Allow Notifications, then Continue. Each tap
/// raises one system prompt, never both at once (Abu, 2026-10-19). Skip moves on and leaves whatever is
/// unanswered that way: the Adhan tab's own cards (`AdhanPermissionSection`) offer it from there.
struct WelcomePermissionsPage: View {
    @StateObject private var asker = PermissionAsker()
    /// Asked on this page already. A question the system would not put (Allow Notifications off in the
    /// app, a headless run) is not offered twice: the button moves on.
    @State private var askedLocation = false
    @State private var askedNotifications = false

    let onFinished: () -> Void

    private enum Step {
        case location, notifications, done
    }

    private var step: Step {
        if asker.locationUndetermined, !askedLocation { return .location }
        if asker.notificationsUndetermined, !askedNotifications { return .notifications }
        return .done
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 22) {
                    WelcomeHeader(systemImage: "mappin.and.ellipse",
                                  title: String(localized: "Prayer times for where you are"),
                                  text: String(localized: "Location finds today's times. Notifications call you to them."))
                    PermissionCards(asker: asker)
                    Text(PermissionCards.footnote)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 22)
                .padding(.top, 8)
                .padding(.bottom, 16)
            }

            WelcomePageBar(bar: WelcomeActionBar(
                primaryTitle: primaryTitle,
                primaryBusy: asker.asking,
                primaryIdentifier: primaryIdentifier,
                primaryAction: primaryAction,
                secondaryTitle: String(localized: "Skip"),
                secondaryIdentifier: "welcomeSkip",
                secondaryAction: onFinished
            ))
        }
        .task { await asker.refresh() }
    }

    private var primaryTitle: String {
        switch step {
        case .location: return String(localized: "Allow Location")
        case .notifications: return String(localized: "Allow Notifications")
        case .done: return String(localized: "Continue")
        }
    }

    /// The two asks keep the identifiers their own buttons had; Continue is found by its label.
    private var primaryIdentifier: String? {
        switch step {
        case .location: return "permissionsAllowLocation"
        case .notifications: return "permissionsAllowNotifications"
        case .done: return nil
        }
    }

    private func primaryAction() {
        switch step {
        case .location: asker.askLocation { askedLocation = true }
        case .notifications: asker.askNotifications { askedNotifications = true }
        case .done: onFinished()
        }
    }
}
#endif

// MARK: - Simple or Full

/// How much of the app to show (Docs/Product/Simple Mode Guide.md, Splash): two cards, Full preselected.
/// The choice is written by the splash when its page ends, not here. Al-Islam only: the companions skip
/// the question at the first launch and keep Full (Abu, 2026-10-14); Simple Mode is still in their
/// Settings.
struct WelcomeModePage: View {
    private let settings = Settings.shared
    @Environment(\.appearance) private var appearance

    @Binding var choosesSimple: Bool

    var body: some View {
        VStack(spacing: 22) {
            WelcomeHeader(systemImage: "slider.horizontal.3",
                          title: String(localized: "Simple or Full?"),
                          text: String(localized: "You can change it any time in Settings."))

            VStack(spacing: 10) {
                modeCard(simple: true, title: String(localized: "Simple"),
                         text: String(localized: "The essentials. Extras stay tucked away."),
                         systemImage: "rectangle.compress.vertical")
                modeCard(simple: false, title: String(localized: "Full"),
                         text: String(localized: "Every tool and detail, right on screen."),
                         systemImage: "rectangle.expand.vertical")
            }
        }
    }

    private func modeCard(simple: Bool, title: String, text: String, systemImage: String) -> some View {
        let selected = choosesSimple == simple
        return Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.2)) { choosesSimple = simple }
        } label: {
            HStack(spacing: 14) {
                AccentIconChip(systemImage: systemImage, size: 40)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.headline)
                        .foregroundColor(.primary)

                    Text(text)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // The column takes the row's width itself: beside a Spacer it gave up a line's worth.
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundColor(selected ? appearance.accent : Color.secondary.opacity(0.5))
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background(WelcomeCardSurface(selected: selected))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title). \(text)")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(simple ? "splashChoiceSimple" : "splashChoiceFull")
    }
}
#endif
