#if os(watchOS)
import SwiftUI
import CoreMotion
import WatchKit

/// The Rakah Counter's live side: the motion feed, the detector it drives, and the session that keeps
/// the app running with the wrist down (Abu, 2026-12-01: "Apple Watch islamic resource rakah counter,
/// uses the gyroscope to measure movement"). What a rakah looks like from the wrist is `RakahDetector`.
///
/// A prayer is several minutes with the wrist down and the screen off, and watchOS suspends an app soon
/// after the wrist drops. A mindfulness session (`WKExtendedRuntimeSession`, `WKBackgroundModes`
/// "mindfulness" in Info-Main.plist) keeps it frontmost and reading the sensors for up to an hour.
@MainActor
final class RakahCounterSession: NSObject, ObservableObject {
    static let shared = RakahCounterSession()

    @Published private(set) var isRunning = false
    @Published private(set) var rakahs = 0
    @Published private(set) var posture: RakahDetector.Posture = .down
    @Published private(set) var isBowing = false
    /// The worshipper has stood since Start: until then the screen is still being looked at.
    @Published private(set) var hasBegun = false
    /// The count when the last prayer ended, shown on the start screen.
    @Published private(set) var lastCount: Int?

    /// Simulators and some older watches have no device motion: the counter is then the minus and plus.
    let motionAvailable: Bool

    private let motion = CMMotionManager()
    private var detector = RakahDetector()
    private var runtime: WKExtendedRuntimeSession?
    private var target = 4
    private var tapsEachRakah = true

    private override init() {
        motionAvailable = motion.isDeviceMotionAvailable
        super.init()
    }

    func start(target: Int, tapsEachRakah: Bool) {
        guard !isRunning else { return }
        self.target = target
        self.tapsEachRakah = tapsEachRakah
        detector = RakahDetector()
        rakahs = 0
        posture = .down
        isBowing = false
        hasBegun = false
        isRunning = true

        let session = WKExtendedRuntimeSession()
        session.delegate = self
        session.start()
        runtime = session

        guard motionAvailable else { return }
        motion.deviceMotionUpdateInterval = 1.0 / 20
        motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let data else { return }
            MainActor.assumeIsolated { self?.take(data) }
        }
    }

    func stop() {
        guard isRunning else { return }
        motion.stopDeviceMotionUpdates()
        runtime?.invalidate()
        runtime = nil
        lastCount = rakahs
        isRunning = false
    }

    func adjust(by delta: Int) {
        detector.adjust(by: delta)
        rakahs = detector.rakahs
    }

    private func take(_ data: CMDeviceMotion) {
        let g = data.gravity, r = data.rotationRate
        let turning = (r.x * r.x + r.y * r.y + r.z * r.z).squareRoot()
        let counted = detector.add(x: g.x, y: g.y, z: g.z, rotation: turning, at: data.timestamp)

        // Twenty samples a second: publish only what changed, so the screen redraws on a change of
        // posture or count and not on every sample.
        if detector.posture != posture { posture = detector.posture }
        if detector.isBowing != isBowing { isBowing = detector.isBowing }
        if posture == .up && !hasBegun { hasBegun = true }
        guard counted else { return }
        rakahs = detector.rakahs
        if tapsEachRakah {
            // The last rakah of the prayer taps differently, so the final sitting is known without a look.
            WKInterfaceDevice.current().play(rakahs == target ? .success : .click)
        }
    }

    #if DEBUG
    /// `-rakahCounterPreview N`: the running screen standing in rakah N of 4, for screenshots on a
    /// simulator, which has no device motion to drive it.
    func showPreview(standingIn rakah: Int) {
        start(target: 4, tapsEachRakah: false)
        detector.adjust(by: rakah - 1)
        rakahs = detector.rakahs
        posture = .up
        hasBegun = true
    }
    #endif
}

extension RakahCounterSession: WKExtendedRuntimeSessionDelegate {
    nonisolated func extendedRuntimeSessionDidStart(_ extendedRuntimeSession: WKExtendedRuntimeSession) {}

    nonisolated func extendedRuntimeSessionWillExpire(_ extendedRuntimeSession: WKExtendedRuntimeSession) {}

    /// The hour ran out, or the system ended the session. The count stays on screen; the sensors stop.
    nonisolated func extendedRuntimeSession(_ extendedRuntimeSession: WKExtendedRuntimeSession,
                                            didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason,
                                            error: Error?) {
        Task { @MainActor in
            guard self.runtime === extendedRuntimeSession else { return }
            self.stop()
        }
    }
}

/// The Rakah Counter: pick how many rakahs, press Start, and pray with the watch on. The number on the
/// screen is the rakah you are in.
struct RakahCounterView: View {
    @EnvironmentObject private var settings: Settings
    @ObservedObject private var session = RakahCounterSession.shared

    @AppStorage("rakahCounterTarget") private var target = 4
    @AppStorage("rakahCounterTaps") private var tapsEachRakah = true

    private static let targets = [2, 3, 4]

    var body: some View {
        Group {
            if session.isRunning {
                RakahCounterLiveView(session: session, target: target)
            } else {
                setupList
            }
        }
        .navigationTitle("Rakah Counter")
        .navigationBarBackButtonHidden(session.isRunning)
        #if DEBUG
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            guard let index = arguments.firstIndex(of: "-rakahCounterPreview"), arguments.indices.contains(index + 1),
                  let rakah = Int(arguments[index + 1]) else { return }
            target = 4
            session.showPreview(standingIn: rakah)
        }
        #endif
    }

    /// The setup is one screen: how many, then Start. The option and what is good to know are under it.
    private var setupList: some View {
        List {
            Section {
                VStack(spacing: 6) {
                    HStack(spacing: 6) {
                        ForEach(Self.targets, id: \.self) { count in
                            targetButton(count)
                        }
                    }

                    startButton
                }
                .watchBareRow()
            } header: {
                SectionIconHeader(String(localized: "RAKAHS"), icon: nil)
            }

            Section {
                Toggle("Tap each rakah", isOn: $tapsEachRakah)
                    .font(.caption2)

                if let last = session.lastCount {
                    HStack {
                        Text("LAST PRAYER")
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(.secondary)
                        Spacer(minLength: 4)
                        (last == 1 ? Text("1 rakah") : Text("\(last) rakahs"))
                            .font(.caption2)
                    }
                }
            }

            // One card of short notes, not a card for each.
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    if session.motionAvailable {
                        Text("Press Start before the takbir and pray as usual. A rakah is counted when you go down into sujood after ruku.")
                        Text("A tap on your wrist at each sujood, and a different one at the last rakah.")
                    } else {
                        Text("This watch cannot read its motion, so count with the minus and plus buttons.")
                    }
                    Text("Wear the watch snugly, on either wrist.")
                    Text("Looking at the watch while standing does not count as a rakah, and neither does a sajdah of recitation.")
                    Text("If you pray with your arms at your sides, look at the watch only while sitting. Use minus and plus to correct the count.")
                }
                .font(.footnote)
                .foregroundColor(.secondary)
                .padding(.vertical, 4)
            } header: {
                SectionIconHeader(String(localized: "GOOD TO KNOW"), icon: nil)
            }
        }
        .applyConditionalListStyle()
        .compactListSectionSpacing()
    }

    private var startButton: some View {
        Button {
            settings.hapticFeedback()
            session.start(target: target, tapsEachRakah: tapsEachRakah)
        } label: {
            // The verb: plain "Start" is the noun ("a page's start") in the catalog.
            Label(String(localized: "counter.start", defaultValue: "Start"), systemImage: "play.fill")
                .font(.caption.weight(.semibold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity, minHeight: 38)
                .background(Capsule().fill(settings.accentColor.color))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func targetButton(_ count: Int) -> some View {
        let selected = count == target
        return Button {
            settings.hapticFeedback()
            target = count
        } label: {
            Text("\(count)")
                .font(.title3.weight(.semibold))
                .monospacedDigit()
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundColor(selected ? settings.accentColor.color : .primary)
                // Chosen is a tint and a ring: the one solid button on the screen is Start.
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(selected ? settings.accentColor.color.opacity(0.22) : Color.secondary.opacity(0.2))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(settings.accentColor.color, lineWidth: selected ? 1.5 : 0)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(count) rakahs"))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The screen during the prayer: the rakah you are in, large, and what the wrist says you are doing.
/// With the wrist down (the always-on display) only the number and the posture stay.
private struct RakahCounterLiveView: View {
    @EnvironmentObject private var settings: Settings
    @ObservedObject var session: RakahCounterSession
    let target: Int

    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    /// Standing or bowing, you are in the rakah after the last one counted; in sujood or sitting, in the
    /// one just counted.
    private var current: Int {
        session.posture == .up ? session.rakahs + 1 : max(session.rakahs, 1)
    }

    private var isPastTarget: Bool { session.hasBegun && current > target }

    private var postureText: Text {
        if !session.hasBegun { return Text("Lower your arm and begin") }
        if isPastTarget { return Text("Past \(target) rakahs") }
        switch session.posture {
        case .up: return session.isBowing ? Text("Ruku") : Text("Standing")
        case .down: return Text("Sujood or sitting")
        }
    }

    var body: some View {
        // No "RAKAH" caption over the number: the navigation title already names the screen, and on a
        // 41 mm watch the caption pushed the stack up under the title.
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(current)")
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(isPastTarget ? .orange : settings.accentColor.color)

                Text("of \(target)")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Rakah \(current) of \(target)"))

            // Two lines before it shrinks: on one line a long prompt ("Lower your arm and begin") could
            // drop to 70% on a 41 mm watch (Abu, 2026-12-10: "it's chopped"). The 0.85 is only the last
            // guard after wrapping.
            postureText
                .font(.footnote.weight(.medium))
                .foregroundColor(isPastTarget ? .orange : .primary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .padding(.top, 4)

            if !isLuminanceReduced {
                Spacer(minLength: 6)

                // Two round corrections and Done between them with the rest of the width: three equal
                // buttons cut it to "Do..." on the smallest face.
                HStack(spacing: 6) {
                    correction("minus", by: -1)
                        .accessibilityLabel(Text("One rakah fewer"))

                    Button {
                        settings.hapticFeedback()
                        session.stop()
                    } label: {
                        Text("Done")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .padding(.horizontal, 6)
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(Capsule().fill(settings.accentColor.color))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    correction("plus", by: 1)
                        .accessibilityLabel(Text("One rakah more"))
                }
            }
        }
        .padding(.horizontal, 4)
        .accessibilityElement(children: .contain)
    }

    private func correction(_ systemImage: String, by delta: Int) -> some View {
        Button {
            settings.hapticFeedback()
            session.adjust(by: delta)
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(settings.accentColor.color)
                .frame(width: 40, height: 40)
                .background(Circle().fill(settings.accentColor.color.opacity(0.2)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }
}
#endif
