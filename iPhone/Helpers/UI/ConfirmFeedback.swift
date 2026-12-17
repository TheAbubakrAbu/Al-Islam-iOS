import SwiftUI

// How the app says "done", and how it makes sure (Abu, 2026-12-16: "like pulse to confirm and a bunch
// of other stuff just a bunch of quality of life things"). Two halves:
//
// - THE PULSE. A mark that takes (a bookmark, a favorite, a prayer ticked) swells once and lets go of one
//   soft ring, with the success haptic. One beat, under half a second, never a loop: Apple's Motion page
//   asks feedback to be brief and precise, and kept off things that happen all the time.
// - PRESS AND HOLD. The few erases nothing brings back (Erase Everything, a progress reset, Delete All)
//   are held until a ring closes, where a dialog's second tap was as quick as its first.
//
// The notices ("Copied", "Note removed, Undo") are in BannerWindow.swift, which the watch does not have.
// This file is in the watch target too: the shared rows call `confirmPulse`, and it draws nothing there.

// MARK: - What was just saved

/// Something the reader can save or tick, named the same way by whatever saves it and whatever draws it.
enum SavedMark: Hashable {
    case ayah(surah: Int, ayah: Int)
    case surah(Int)
    case hadith(slug: String, idInBook: Int)
    case letter(String)
    case name(Int)
    case reflection(String)
    /// A tracker slot: the prayer as recorded, on the day it belongs to.
    case prayer(String, day: Date)

    static func prayerSlot(_ name: String, on day: Date) -> SavedMark {
        .prayer(name, day: Calendar.current.startOfDay(for: day))
    }
}

/// The mark saved a moment ago. An icon pulses only when its own mark is this one and still fresh, so a
/// row scrolling in, a tab opening or the day changing on a page never sets one off.
@MainActor
enum SaveMoment {
    private static var latest: (mark: SavedMark, at: Date)?
    /// Long enough for a menu to close over the row it was opened from.
    static let freshness: TimeInterval = 1

    /// Something took: felt at once, and drawn by whichever icon shows it.
    static func note(_ mark: SavedMark) {
        latest = (mark, Date())
        Settings.shared.hapticSuccess()
    }

    static func isFresh(_ mark: SavedMark, at now: Date = Date()) -> Bool {
        guard let latest, latest.mark == mark else { return false }
        return now.timeIntervalSince(latest.at) < freshness
    }
}

// MARK: - The pulse

extension View {
    /// Pulses this icon when `mark` has just been saved. On an icon that is always there, pass whether it
    /// is on now; one that only exists while it is on (a row's corner bookmark) pulses as it arrives.
    func confirmPulse(_ mark: SavedMark, isOn: Bool = true, color: Color) -> some View {
        #if os(iOS)
        modifier(ConfirmPulse(mark: mark, isOn: isOn, color: color))
        #else
        self
        #endif
    }

    /// One beat each time `beat` grows by a whole number: the swell and the ring, drawn from the
    /// fraction on the way there. At rest it draws the content alone.
    func pulseBeat(_ beat: CGFloat, color: Color, swell: CGFloat = 0.3) -> some View {
        modifier(PulseBeat(beat: beat, color: color, swell: swell))
    }
}

private struct PulseBeat: ViewModifier, Animatable {
    var beat: CGFloat
    let color: Color
    let swell: CGFloat

    var animatableData: CGFloat {
        get { beat }
        set { beat = newValue }
    }

    func body(content: Content) -> some View {
        let part = beat - beat.rounded(.down)
        content
            .scaleEffect(1 + swell * sin(.pi * part))
            .overlay {
                if part > 0 {
                    Circle()
                        .stroke(color, lineWidth: 1 + 1.5 * (1 - part))
                        .aspectRatio(1, contentMode: .fit)
                        .scaleEffect(0.8 + 1.3 * part)
                        .opacity(0.7 * Double(1 - part))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
    }
}

#if os(iOS)
private struct ConfirmPulse: ViewModifier {
    let mark: SavedMark
    let isOn: Bool
    let color: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var beat: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .pulseBeat(beat, color: color)
            // Arrived with the save: most often out of a menu or a swipe, which is still closing over the
            // row, so the beat waits for it.
            .onAppear { if isOn { play(after: 0.28) } }
            .onChange(of: isOn) { on in if on { play(after: 0) } }
    }

    private func play(after delay: Double) {
        // Reduce Motion keeps the haptic, which `SaveMoment.note` has already played.
        guard !reduceMotion, SaveMoment.isFresh(mark) else { return }
        withAnimation(.easeOut(duration: 0.45).delay(delay)) { beat = beat.rounded() + 1 }
    }
}
#endif

// MARK: - Press and hold

extension View {
    /// Asks before an erase nothing brings back, in place of a `.confirmationDialog`: the same title and
    /// words, out of the control that asked, but held until its ring closes instead of tapped. With
    /// VoiceOver or Switch Control on, where a long hold is a gesture of its own, and on the watch, it is
    /// the plain dialog. For the big erases only: everything smaller keeps its dialog, or an Undo.
    func holdToConfirm(
        _ title: String,
        isPresented: Binding<Bool>,
        action: String,
        systemImage: String = "trash",
        message: String,
        perform: @escaping () -> Void
    ) -> some View {
        modifier(HoldToConfirm(title: title, isPresented: isPresented, action: action, systemImage: systemImage,
                               message: message, perform: perform))
    }
}

private struct HoldToConfirm: ViewModifier {
    let title: String
    @Binding var isPresented: Bool
    let action: String
    let systemImage: String
    let message: String
    let perform: () -> Void

    private var usesDialog: Bool {
        #if os(iOS)
        UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning
        #else
        true
        #endif
    }

    private func presented(asDialog: Bool) -> Binding<Bool> {
        Binding(get: { isPresented && usesDialog == asDialog }, set: { if !$0 { isPresented = false } })
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: isPresented) { asks in if asks { Settings.shared.hapticWarning() } }
            .confirmationDialog(title, isPresented: presented(asDialog: true), titleVisibility: .visible) {
                Button(action, role: .destructive) {
                    Settings.shared.hapticFeedback()
                    perform()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(message)
            }
            #if os(iOS)
            .popover(isPresented: presented(asDialog: false)) {
                HoldToConfirmCard(title: title, message: message, action: action, systemImage: systemImage) {
                    isPresented = false
                    // After the card has gone: an erase can take away the row the card came out of.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: perform)
                } cancel: {
                    isPresented = false
                }
                .holdCardPresentation()
            }
            #endif
    }
}

#if os(iOS)
private extension View {
    /// A card out of the control that asked, on iPhone as on iPad. Before iOS 16.4 a popover on iPhone is
    /// always a sheet, so there it is a half one.
    @ViewBuilder
    func holdCardPresentation() -> some View {
        if #available(iOS 16.4, *) {
            presentationCompactAdaptation(.popover)
        } else {
            presentationDetents([.medium])
        }
    }
}

private struct HoldToConfirmCard: View {
    let title: String
    let message: String
    let action: String
    let systemImage: String
    let finish: () -> Void
    let cancel: () -> Void

    /// The least of a long message worth showing over the ring: about four lines.
    private static let leastMessage: CGFloat = 88

    var body: some View {
        // The ring and Cancel are always in sight. A message longer than the room there is (Erase
        // Everything, beside a row in the middle of a phone) scrolls above them, as it does in a system
        // alert; only where that leaves no room for it, a phone on its side, does the whole card scroll.
        ViewThatFits(in: .vertical) {
            card(wordsScroll: false)
            card(wordsScroll: true)
            ScrollView { card(wordsScroll: false) }
        }
        .frame(idealWidth: 340, maxWidth: 360)
    }

    private func card(wordsScroll: Bool) -> some View {
        VStack(spacing: 18) {
            if wordsScroll {
                // The ideal height is what the choice above measures, so it is the least that will do.
                ScrollView { words }
                    .frame(minHeight: Self.leastMessage, idealHeight: Self.leastMessage, maxHeight: .infinity)
            } else {
                words
            }

            // The two ways out stop growing before they fill the card, so they stay pinned at every text
            // size. The message does not: it keeps the reader's size and scrolls.
            VStack(spacing: 18) {
                HoldRingButton(action: action, systemImage: systemImage, finish: finish)

                Button {
                    Settings.shared.hapticFeedback()
                    cancel()
                } label: {
                    Text("Cancel")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Settings.shared.accentColor.color)
            }
            .fixedSize(horizontal: false, vertical: true)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        .padding(.horizontal, 20)
        .padding(.top, 22)
        .padding(.bottom, 8)
    }

    private var words: some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(message)
                .font(.footnote)
                // Stronger than secondary: this is the one thing to read here, and the glass shows
                // whatever the card happens to cover.
                .foregroundStyle(.primary.opacity(0.8))
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
    }
}

/// The button itself: a red ring that fills while it is held, empties when it is let go early, and
/// pulses as it closes.
private struct HoldRingButton: View {
    let action: String
    let systemImage: String
    let finish: () -> Void

    /// Long enough to think twice, short enough not to be a chore.
    static let seconds = 1.2
    private static let size: CGFloat = 84

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var filled: CGFloat = 0
    @State private var isHeld = false
    @State private var letGoEarly = false
    @State private var isDone = false
    @State private var beat: CGFloat = 0
    @State private var ticking: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle().fill(Color.red.opacity(isHeld || isDone ? 0.2 : 0.12))
                Circle().stroke(Color.red.opacity(0.2), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: filled)
                    .stroke(Color.red, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    // Mirrored, a ring starts at its foot.
                    .environment(\.layoutDirection, .leftToRight)
                Image(systemName: isDone ? "checkmark" : systemImage)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(.red)
            }
            .frame(width: Self.size, height: Self.size)
            .scaleEffect(isHeld && !reduceMotion ? 1.06 : 1)
            .pulseBeat(beat, color: .red, swell: 0.1)
            .contentShape(Circle())
            .onLongPressGesture(minimumDuration: Self.seconds, maximumDistance: 60, perform: close) { pressing in
                if pressing { hold() } else { letGo() }
            }
            .accessibilityElement()
            .accessibilityLabel(action)
            .accessibilityHint("Press and hold")
            .accessibilityAddTraits(.isButton)
            // Voice Control and Full Keyboard Access cannot hold: choosing it here is the second step.
            .accessibilityAction { close() }
            .accessibilityIdentifier("holdToConfirm")

            VStack(spacing: 2) {
                Text(action)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.red)
                Text(letGoEarly ? "Keep holding until the ring closes" : "Press and hold")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .accessibilityHidden(true)
        }
        .onDisappear { ticking?.cancel() }
    }

    private func hold() {
        guard !isDone else { return }
        withAnimation(.easeOut(duration: 0.2)) { isHeld = true }
        withAnimation(.linear(duration: Self.seconds)) { filled = 1 }
        // Felt filling, too: four soft taps, each firmer than the last.
        ticking?.cancel()
        ticking = Task { @MainActor in
            for step in 1 ... 4 {
                Settings.shared.hapticHold(intensity: 0.25 * Double(step))
                try? await Task.sleep(nanoseconds: UInt64(Self.seconds / 4 * 1_000_000_000))
                guard !Task.isCancelled else { return }
            }
        }
    }

    private func letGo() {
        ticking?.cancel()
        guard !isDone else { return }
        withAnimation(.easeOut(duration: 0.25)) {
            isHeld = false
            filled = 0
            letGoEarly = true
        }
    }

    private func close() {
        guard !isDone else { return }
        isDone = true
        ticking?.cancel()
        Settings.shared.hapticSuccess()
        withAnimation(.easeOut(duration: 0.15)) {
            isHeld = false
            filled = 1
        }
        if !reduceMotion {
            withAnimation(.easeOut(duration: 0.45)) { beat += 1 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: finish)
    }
}
#endif
