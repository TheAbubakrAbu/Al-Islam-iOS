import SwiftUI

// The window a floating banner lives in, shared by every banner the app raises (achievements,
// the playing adhan). Extracted from Achievements.swift when the adhan banner arrived, rather
// than copied: the two fixes below were each a live crash or a visible bug, and a second
// hand-rolled banner window would have had to rediscover them.

#if os(iOS)

/// Hosts a banner in its own `UIWindow`, above everything the app itself presents.
///
/// That is the whole reason a banner can be trusted: achievements are crossed from inside sheets
/// (the tasbih counter, the ayah bookmark sheet, the prayer nag dialog) and the adhan can start
/// while any screen at all is up. A root overlay renders UNDERNEATH a presented sheet, so the
/// banner would be invisible exactly when it fires. A window above `.alert` level always wins.
///
/// The window is created on demand and torn down when the banner goes away, so the app carries no
/// extra window in the ordinary case.
@MainActor
final class BannerWindow {
    private var window: PassthroughWindow?
    private let content: () -> AnyView

    /// - Parameter content: the banner's root view, built fresh each time the window is raised.
    init<Content: View>(@ViewBuilder content: @escaping () -> Content) {
        self.content = { AnyView(content()) }
    }

    func present() {
        if let window {
            window.isHidden = false
            window.applyAppearance()
            return
        }

        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
        else { return }

        // Its own window, so nothing from the app root's environment reaches it: inject the appearance
        // snapshot here too, or the banner's glass and accent would read a frozen default.
        let host = BannerHost(rootView: content().appFontDesign().appearanceEnvironment())
        host.view.backgroundColor = .clear

        let window = PassthroughWindow(windowScene: scene)
        window.rootViewController = host
        window.backgroundColor = .clear
        window.windowLevel = .alert + 1
        window.applyAppearance()
        window.isHidden = false
        self.window = window
    }

    func dismiss() {
        // Take the window OUT of the stored property before letting it deallocate. Releasing it
        // inside the `window = nil` assignment ran UIWindow dealloc - and the hosting view's
        // teardown - while the property's exclusive write access was still open; the teardown
        // re-entered `setInteractiveFrame`, whose read of `window` then trapped ("Simultaneous
        // accesses ... modification requires exclusive access", live crash on dismissing a
        // bookmark achievement's banner). The local keeps it alive until this scope ends, after
        // the write access has closed.
        let retiring = window
        window = nil
        retiring?.isHidden = true
    }

    /// The card reports its own frame so the window can pass every touch outside it straight
    /// through. Without this the window would swallow the whole screen: a SwiftUI hosting view
    /// answers `hitTest` for any point it covers, so "is the hit view the root view?" is not a
    /// usable test once the card carries gestures of its own.
    func setInteractiveFrame(_ frame: CGRect) {
        window?.interactiveFrame = frame
    }
}

// MARK: - Notices

/// The app's one short answer at the top of the screen: "Copied", or what was just taken away with an
/// Undo beside it. A window of its own, so it shows over whatever sheet or menu the action came from.
/// A new notice replaces the one showing.
@MainActor
final class AppNotice: ObservableObject {
    static let shared = AppNotice()
    private init() {}

    struct Notice: Identifiable {
        let id: Int
        let title: String
        let systemImage: String
        /// Puts back what was taken away. Nil for a notice that only says something.
        var undo: (() -> Void)?
        /// Something could not be done (`failed`): no "done" pulse, and it stays long enough to read.
        var isProblem = false
    }

    @Published private(set) var current: Notice?

    private let window = BannerWindow { NoticeHost() }
    private var count = 0
    private var dismissal: Task<Void, Never>?

    /// Something is on the clipboard (`AppClipboard`).
    func copied() {
        Settings.shared.hapticSuccess()
        show(Notice(id: next(), title: String(localized: "Copied"), systemImage: "checkmark.circle.fill"))
    }

    /// Something that leaves no other trace on the screen just finished (the settings were reset).
    func done(_ title: String) {
        Settings.shared.hapticSuccess()
        show(Notice(id: next(), title: title, systemImage: "checkmark.circle.fill"))
    }

    /// Something asked for could not be done, and nothing else on the screen says so: a recitation that would
    /// not load, a picture Photos would not take (2026-12-25: both used to fail without a word).
    func failed(_ title: String) {
        Settings.shared.hapticWarning()
        show(Notice(id: next(), title: title, systemImage: "exclamationmark.triangle.fill", isProblem: true))
    }

    /// Something the reader made was just deleted. `undo` puts it back, and is offered for a few seconds.
    func removed(_ title: String, systemImage: String = "trash.fill", undo: @escaping () -> Void) {
        show(Notice(id: next(), title: title, systemImage: systemImage, undo: undo))
    }

    /// The notice's Undo.
    func undoCurrent() {
        guard let undo = current?.undo else { return }
        withAnimation(.easeInOut) { undo() }
        Settings.shared.hapticSuccess()
        show(Notice(id: next(), title: String(localized: "Restored"), systemImage: "arrow.uturn.backward.circle.fill"))
    }

    func dismiss() {
        dismissal?.cancel()
        guard current != nil else { return }
        current = nil
        // Given up as the card starts to leave: the window outlives it by the length of its exit.
        window.setInteractiveFrame(.zero)
        dismissal = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            self?.window.dismiss()
        }
    }

    /// The card reports where it is, so a tap on Undo reaches it and every other tap goes through.
    func cardMoved(to frame: CGRect) {
        window.setInteractiveFrame(current?.undo == nil ? .zero : frame)
    }

    private func next() -> Int {
        count += 1
        return count
    }

    private func show(_ notice: Notice) {
        dismissal?.cancel()
        window.present()
        if notice.undo == nil { window.setInteractiveFrame(.zero) }
        // A turn later when the window has only now gone up, so the card is seen arriving.
        DispatchQueue.main.async { self.current = notice }

        let canUndo = notice.undo != nil
        UIAccessibility.post(notification: .announcement,
                             argument: canUndo ? notice.title + ". " + String(localized: "Undo") : notice.title)
        // An Undo is worth reading, then reaching for; with VoiceOver, finding.
        // A sentence about what went wrong takes longer to read than "Copied".
        let seconds: Double = canUndo ? (UIAccessibility.isVoiceOverRunning ? 20 : 5) : (notice.isProblem ? 4 : 1.6)
        dismissal = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.dismiss()
        }
    }
}

private struct NoticeHost: View {
    @ObservedObject private var notices = AppNotice.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            if let notice = notices.current {
                NoticeCard(notice: notice)
                    .id(notice.id)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
        // Straight under the status bar, so it lines up with the title and buttons it covers.
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: notices.current?.id)
    }
}

private struct NoticeCard: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    let notice: AppNotice.Notice

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var beat: CGFloat = 0

    private var accent: Color { Settings.shared.accentColor.color }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: notice.systemImage)
                .foregroundStyle(notice.undo == nil && !notice.isProblem ? accent : .secondary)
                .pulseBeat(beat, color: accent)
                .accessibilityHidden(true)

            Text(notice.title)
                .fixedSize(horizontal: false, vertical: true)

            if notice.undo != nil {
                Button {
                    AppNotice.shared.undoCurrent()
                } label: {
                    Text("Undo")
                        .foregroundStyle(accent)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("noticeUndo")
            }
        }
        .font(.subheadline.weight(.semibold))
        .padding(.leading, 18)
        .padding(.trailing, notice.undo == nil ? 18 : 4)
        .padding(.vertical, notice.undo == nil ? 12 : 2)
        .background(.regularMaterial, in: ChipShape(.subheadline))
        .overlay(ChipShape(.subheadline).strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
        .softShadow(color: .black.opacity(0.16), radius: 12, y: 4)
        .background(BannerFrameReporter { AppNotice.shared.cardMoved(to: $0) })
        .gesture(DragGesture(minimumDistance: 8).onEnded { if $0.translation.height < -8 { AppNotice.shared.dismiss() } })
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(notice.undo == nil ? "copyConfirmation" : "undoNotice")
        .onAppear {
            // The pulse says "done", so only a notice of something done has one.
            guard notice.undo == nil, !notice.isProblem, !reduceMotion else { return }
            withAnimation(.easeOut(duration: 0.45).delay(0.18)) { beat += 1 }
        }
    }
}

// MARK: - The clipboard

/// Every Copy in the app, so every one of them answers (2026-12-16: about a hundred did not). Use this,
/// never `UIPasteboard.general` by itself, except where the button says "Copied" on its own face.
@MainActor
enum AppClipboard {
    /// - Parameter countsForReview: copying a passage of the Quran or a hadith is a small win for the
    ///   review prompt (AppReview.swift). Only remembered, because whoever copied it is about to paste
    ///   it somewhere else.
    static func copy(_ text: String?, countsForReview: Bool = false) {
        guard let text else { return }
        UIPasteboard.general.string = text.sentText
        answer(countsForReview)
    }

    static func copy(_ image: UIImage?, countsForReview: Bool = false) {
        guard let image else { return }
        UIPasteboard.general.image = image
        answer(countsForReview)
    }

    private static func answer(_ countsForReview: Bool) {
        if countsForReview { AppReviewManager.shared.bank(.small) }
        AppNotice.shared.copied()
    }
}

/// The topmost window decides the color of the phone's clock, so a banner over the Adhan tab's sky turned it black in a
/// light app. It says what the app under it says.
private final class BannerHost<Content: View>: UIHostingController<Content> {
    override var childForStatusBarStyle: UIViewController? { nil }

    override var preferredStatusBarStyle: UIStatusBarStyle {
        var front = view.window?.windowScene?.windows.first { $0.windowLevel == .normal }?.rootViewController
        while let cover = front?.presentedViewController, !cover.isBeingDismissed, cover.presentationController?.shouldRemovePresentersView == true {
            front = cover
        }
        while let child = front?.childForStatusBarStyle { front = child }
        return front?.preferredStatusBarStyle ?? .default
    }
}

private final class PassthroughWindow: UIWindow {
    var interactiveFrame: CGRect = .zero

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard interactiveFrame.contains(point) else { return nil }
        return super.hitTest(point, with: event)
    }

    /// A separate window doesn't inherit the app's `preferredColorScheme`, so a user who has pinned
    /// the app to dark while the phone is light would get a light banner over a dark app.
    func applyAppearance() {
        switch Settings.shared.colorScheme {
        case .some(.dark):  overrideUserInterfaceStyle = .dark
        case .some(.light): overrideUserInterfaceStyle = .light
        default:            overrideUserInterfaceStyle = .unspecified
        }
    }
}

/// Publishes a banner card's on-screen rect to its hosting window, so everything outside the card
/// stays tappable. Attach to the card itself (`.background(BannerFrameReporter(...))`).
struct BannerFrameReporter: View {
    let report: (CGRect) -> Void

    var body: some View {
        GeometryReader { proxy in
            Color.clear
                .onAppear { report(proxy.frame(in: .global)) }
                .onChange(of: proxy.frame(in: .global)) { frame in
                    report(frame)
                }
        }
    }
}

#endif
