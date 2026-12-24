import SwiftUI

// The banner that floats over the whole app while the adhan sounds in-app, so the recording can
// always be stopped from wherever you happen to be (Abu, 2026-10-06), and while an adhan is on
// OFFER, so the Play button is reachable from any tab too (Abu, 2026-10-19: "all adhans if playing
// should have a banner", and the button "where stop adhan would be"). The sky card's footer button
// is the other half of this and stays: dismissing the banner must never strand a playing adhan
// with no way to stop it.

#if os(iOS)

/// Raises and retires the adhan banner in step with `ForegroundAdhanPlayer`.
///
/// Driven from `adhanBannerHost()` on the app root rather than from the player itself, so the player
/// stays a pure audio engine with no window machinery in it - the same split the achievement banner
/// uses between its store and its presenter.
@MainActor
final class AdhanBannerPresenter: ObservableObject {
    static let shared = AdhanBannerPresenter()

    /// What the card says, captured from the player. A snapshot rather than a live read, so the card
    /// still has its words while it slides away after the player has already gone quiet.
    struct Card: Equatable {
        let prayerName: String
        let isPlaying: Bool
        let reason: ForegroundAdhanPlayer.OfferReason?
        let key: String
    }

    /// The banner the user dismissed, by the player's key ("pending:Dhuhr", "playing:Dhuhr"). The
    /// adhan keeps going; only the card goes away. Keyed on the STATE as well as the prayer, so hiding
    /// the Play offer never hides the PLAYING card that follows a tap on the footer: every adhan that
    /// sounds gets its banner. Cleared when the player goes quiet, so the next adhan banners again.
    @Published private(set) var dismissedKey: String?

    /// The card on screen, or the last one while it leaves.
    @Published private(set) var card: Card?

    /// Whether the card belongs on screen. It turns false the moment the card starts to leave; the
    /// window stays up a little longer (`exitDuration`) so the slide out is seen.
    @Published private(set) var isShowing = false

    private let window = BannerWindow { AdhanBannerHost() }

    /// Takes the window down once the card has finished leaving. Cancelled when a card comes back in
    /// the meantime, which then slides back in on the window that is still up.
    private var retireTask: Task<Void, Never>?

    /// Long enough for the exit spring to finish before the window goes away underneath it: the
    /// window used to be hidden in the same moment the card was told to leave, so the banner vanished
    /// in one frame instead of sliding out. The achievement banner waits the same.
    private static let exitDuration: UInt64 = 420_000_000

    private init() {}

    /// Whether the card should be on screen for this player state.
    func shouldShow(key: String?, dismissed: String?) -> Bool {
        guard let key else { return false }
        return key != dismissed
    }

    func sync(player: ForegroundAdhanPlayer) {
        guard let key = player.bannerKey,
              let prayerName = player.playingPrayerName ?? player.pendingPrayerName else {
            // The adhan ended (finished, stopped from anywhere, or the offer lapsed): forget the
            // dismissal so the next adhan raises its own banner.
            dismissedKey = nil
            retire()
            return
        }
        guard shouldShow(key: key, dismissed: dismissedKey) else {
            retire()
            return
        }
        card = Card(prayerName: prayerName, isPlaying: player.isPlaying, reason: player.pendingReason, key: key)
        retireTask?.cancel()
        retireTask = nil
        isShowing = true
        window.present()
    }

    /// Hides the card without touching the audio or the offer.
    func dismiss(key: String?) {
        dismissedKey = key
        retire()
    }

    func setInteractiveFrame(_ frame: CGRect) { window.setInteractiveFrame(frame) }

    /// Slides the card out, then takes the window down.
    private func retire() {
        guard isShowing else { return }
        isShowing = false
        // Surrendered as the card starts to leave, the way the achievement banner does: its frame
        // reporter goes away WITH the card, and the window outlives it by the exit, which would be
        // that long of taps swallowed where nothing is drawn any more.
        window.setInteractiveFrame(.zero)
        retireTask?.cancel()
        retireTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: Self.exitDuration)
            guard let self, !Task.isCancelled else { return }
            self.retireTask = nil
            self.window.dismiss()
        }
    }
}

// MARK: - Banner UI

struct AdhanBannerHost: View {
    @ObservedObject private var presenter = AdhanBannerPresenter.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// False for the window's first frame. The window is made with the card already due, and a view
    /// that is there from the first frame has nothing to transition from, so the banner used to pop
    /// in at full size. Raised a beat after the window appears, the card slides down into place.
    @State private var mounted = false

    /// What the entrance and exit animate on: which prayer's card is on screen, or none. The prayer,
    /// not the player's state: the Play offer turning into the playing adhan is the SAME card
    /// changing its words in place. Keyed on the state, the offer slid up and away while a second
    /// card slid down into the same spot (Abu, 2026-12-12: "keeps going back and forth").
    private var presence: String? {
        guard mounted, presenter.isShowing else { return nil }
        return presenter.card?.prayerName
    }

    var body: some View {
        VStack(spacing: 0) {
            if presence != nil, let card = presenter.card {
                AdhanBannerCard(card: card)
                    .id(card.prayerName)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        // Clears the Dynamic Island the way a system notification does, rather than tucking up
        // against it. Same inset as the achievement banner, so the two read as one family.
        .padding(.top, 16)
        // A touch more damping than before (0.78): with the old bounce the card overshot and came
        // back, a small back-and-forth of its own every time it arrived.
        .animation(.spring(response: 0.45, dampingFraction: 0.88), value: presence)
        .onAppear {
            DispatchQueue.main.async { mounted = true }
        }
        .onDisappear { AdhanBannerPresenter.shared.setInteractiveFrame(.zero) }
    }
}

private struct AdhanBannerCard: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let card: AdhanBannerPresenter.Card

    private var prayerName: String { card.prayerName.prayerDisplay }
    private var isPlaying: Bool { card.isPlaying }
    private var reason: ForegroundAdhanPlayer.OfferReason? { card.reason }
    private var key: String { card.key }

    private var kicker: String { isPlaying ? String(localized: "ADHAN PLAYING") : String(localized: "ADHAN TIME") }

    /// What the card says under the prayer name: how to end a playing adhan, or why an offered one
    /// did not start by itself.
    private var subtitle: String {
        guard !isPlaying else { return String(localized: "Tap Stop to end the adhan") }
        switch reason {
        case .silenced: return String(localized: "In Silent Mode · Tap Play to hear it")
        case .manual, .none: return String(localized: "Tap Play to hear the adhan")
        }
    }

    private var iconName: String {
        if isPlaying { return "speaker.wave.2.fill" }
        return reason == .silenced ? "speaker.slash.fill" : "play.fill"
    }

    @State private var pulse = false
    @State private var dragOffset: CGFloat = 0

    #if DEBUG
    /// `-bannerShiftProbe`: moves the card's contents 30 pt in the very update that starts the pulse,
    /// the coincidence `PulseIsolation` exists for. Film it with `-fakeAdhanSequence`: the speaker
    /// must jump with the rest of the card and then only breathe, never swing.
    private static let shiftProbe = ProcessInfo.processInfo.arguments.contains("-bannerShiftProbe")
    #endif

    var body: some View {
        let accent = settings.accentColor.color

        HStack(spacing: 12) {
            icon(accent)

            VStack(alignment: .leading, spacing: 2) {
                Text(kicker)
                    .font(.system(size: 10, weight: .heavy))
                    .tracking(AppLanguage.letterSpacing(0.8))
                    .foregroundStyle(accent)

                // Both wrap rather than shrink: at the largest text the line under the name was cut
                // to "Tap Stop to end the ad..." (Abu, 2026-12-10: "it's chopped").
                Text(prayerName)
                    .font(.headline)
                    .foregroundColor(.primary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            actionButton(accent)
            dismissButton
        }
        #if DEBUG
        .padding(.top, Self.shiftProbe && !pulse ? 30 : 0)
        #endif
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        // A tap on Play turns the offer into the playing adhan on this same card: its words, icon
        // and button cross-fade where they stand, and nothing moves.
        .animation(.easeInOut(duration: 0.25), value: isPlaying)
        .background(background(accent))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(accent.opacity(0.35), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.22), radius: 14, y: 6)
        .shadow(color: accent.opacity(0.22), radius: 18, y: 2)
        .offset(y: dragOffset)
        .gesture(
            DragGesture()
                // Upward only: dragging down would fight the notification-shade pull the banner sits
                // under, and there is nothing below it to reveal anyway.
                .onChanged { dragOffset = min(0, $0.translation.height) }
                .onEnded { value in
                    if value.translation.height < -18 {
                        dismiss()
                    } else {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { dragOffset = 0 }
                    }
                }
        )
        // Deliberately NOT `.onTapGesture { dismiss() }` the way the achievement card is: the two
        // buttons here do different things, and a stray tap that hid the stop control would be the
        // opposite of what this banner is for.
        .accessibilityElement(children: .contain)
        .accessibilityLabel(isPlaying ? "\(prayerName) adhan playing" : "Time for \(prayerName)")
        .background(BannerFrameReporter { AdhanBannerPresenter.shared.setInteractiveFrame($0) })
        .onAppear { setPulse(playing: isPlaying) }
        // The value handed in, never `isPlaying` read off the card: this closure belongs to the body
        // from BEFORE the change, where the card is still the offer. Read that way, the speaker never
        // started to breathe once Play was tapped (measured, 2026-12-12: the disc held one size).
        .onChange(of: isPlaying) { playing in setPulse(playing: playing) }
    }

    // MARK: Pieces

    /// Stop while the adhan sounds; Play while it is on offer. The same place on the card for both,
    /// the way the sky-card footer swaps the one capsule for the other.
    private func actionButton(_ accent: Color) -> some View {
        Button {
            settings.hapticFeedback()
            if isPlaying {
                ForegroundAdhanPlayer.shared.stopAdhan()
            } else {
                ForegroundAdhanPlayer.shared.playOfferedAdhan()
            }
        } label: {
            Text(isPlaying ? "Stop" : "Play")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(ChipShape(.caption).fill(accent))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isPlaying ? "Stop adhan" : "Play adhan")
    }

    private var dismissButton: some View {
        Button {
            settings.hapticFeedback()
            dismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .padding(7)
                .background(Circle().fill(.ultraThinMaterial))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Hide banner")
        .accessibilityHint(isPlaying ? "The adhan keeps playing" : "The Play button stays on the prayer card")
    }

    /// A speaker whose rings breathe while the recording runs, so the card reads as something
    /// currently making sound rather than as a notification about something that happened. Still
    /// while the adhan is only on offer.
    private func icon(_ accent: Color) -> some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [accent.opacity(0.95), accent.opacity(0.55)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 42, height: 42)
                .shadow(color: accent.opacity(0.45), radius: 7, y: 2)
                .scaleEffect(pulse ? 1.06 : 1)
                // The breathing is scoped to the disc. It used to start inside a
                // `withAnimation(.repeatForever)` as the card appeared, and that transaction is the
                // card's entrance too: anything still settling in it would repeat forever with it.
                .animation(pulse ? .easeInOut(duration: 1.1).repeatForever(autoreverses: true)
                                 : .easeOut(duration: 0.2), value: pulse)
                // Scoped is not enough by itself: the disc's own place on screen is still inside
                // that animation. Outside it, so the group is placed by the card, not by the pulse.
                .modifier(PulseIsolation())

            Image(systemName: iconName)
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.white)
        }
        .frame(width: 46, height: 46)
        .accessibilityHidden(true)
    }

    private func background(_ accent: Color) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(.ultraThinMaterial)
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [accent.opacity(0.20), accent.opacity(0.06)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
    }

    private func dismiss() {
        AdhanBannerPresenter.shared.dismiss(key: key)
    }

    /// Breathes while the recording runs, still while it is only on offer (and wherever the pulse
    /// cannot be kept from carrying the disc's position with it, see `PulseIsolation`).
    private func setPulse(playing: Bool) {
        pulse = playing && !reduceMotion && PulseIsolation.isAvailable
    }
}

/// Keeps the speaker's endless pulse from carrying its position with it.
///
/// An animation that repeats forever repeats EVERYTHING that changes in the update it starts in,
/// and by default each view works out its own place on screen. So when the card moves in the update
/// that starts the pulse (it has just arrived in a new window whose layout is still settling, or its
/// text has just rewrapped), the disc's move becomes part of the endless animation, and it swings
/// between the old place and the new one for as long as the adhan plays (Abu, 2026-12-12: "keeps
/// going back and forth on appear", and only while playing, which is the only time there is a pulse).
/// Reproduced with `-bannerShiftProbe` on iOS 27: the disc swung about 25 pt every 2.2 s; with this
/// it jumps once with the card and holds.
///
/// `geometryGroup()` makes the disc take its place from the card as one piece, outside the pulse's
/// animation, so its size is the only thing left to repeat. It needs iOS 17. Before that there is
/// nothing to isolate the disc with, so it does not pulse at all (`isAvailable`): a speaker that
/// holds still is better than one that swings.
private struct PulseIsolation: ViewModifier {
    static var isAvailable: Bool {
        if #available(iOS 17.0, *) { return true }
        return false
    }

    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.geometryGroup()
        } else {
            content
        }
    }
}

// MARK: - Root hook

extension View {
    /// Keeps the adhan banner in step with the player. Attach once, on the app root.
    func adhanBannerHost() -> some View {
        modifier(AdhanBannerTracker())
    }
}

private struct AdhanBannerTracker: ViewModifier {
    @ObservedObject private var player = ForegroundAdhanPlayer.shared

    func body(content: Content) -> some View {
        content
            .onChange(of: player.bannerKey) { _ in
                AdhanBannerPresenter.shared.sync(player: player)
            }
            // The reason can change under the same key (an offer raised again for the same prayer),
            // and the card's line under the name says it.
            .onChange(of: player.pendingReason) { _ in
                AdhanBannerPresenter.shared.sync(player: player)
            }
            // `.onChange` has no previous value on the first body: an adhan already sounding when the
            // root mounts (a cold launch inside the window) would otherwise never get its banner.
            .onAppear {
                AdhanBannerPresenter.shared.sync(player: player)
            }
    }
}

#endif
