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
///
/// Abu, 2026-12-22: "never got going". On his wrist the screen stayed on "Lower your arm and begin" for
/// a whole prayer, which can only happen when no samples arrive while the arm is down. So nothing here
/// is taken on trust any more: the screen says when the motion sensor is silent, when the session that
/// keeps the app awake did not start or ended, and how long the app was not running (`unseen`), and a
/// session that ends early is started again instead of ending the count.
@MainActor
final class RakahCounterSession: NSObject, ObservableObject {
    static let shared = RakahCounterSession()

    /// What is wrong with the counting, when something is. One line on the live screen.
    enum Trouble: Equatable {
        /// No motion sample has arrived since Start.
        case motionSilent
        /// The session that keeps the app awake could not be started, or ended and would not restart.
        case notKeptAwake
        /// The app was not running for this many seconds of the prayer.
        case paused(seconds: Int)
    }

    @Published private(set) var isRunning = false
    @Published private(set) var rakahs = 0
    /// The rakah being prayed (`RakahDetector.current`).
    @Published private(set) var current = 1
    @Published private(set) var posture: RakahDetector.Posture = .down
    @Published private(set) var isBowing = false
    /// The worshipper has stood since Start: until then the screen is still being looked at.
    @Published private(set) var hasBegun = false
    @Published private(set) var trouble: Trouble?
    /// The count when the last prayer ended, shown on the start screen.
    @Published private(set) var lastCount: Int?
    /// When that prayer's first rakah was counted: the time the Prayer Tracker's question goes by
    /// (RakahTrackerLink.swift), nearer the takbir than Done is.
    private(set) var lastCountedAt: Date?

    /// Simulators and some older watches have no device motion: the counter is then the minus and plus.
    let motionAvailable: Bool

    private let motion = CMMotionManager()
    private var detector = RakahDetector()
    private var runtime: WKExtendedRuntimeSession?
    private var runtimeRestarts = 0
    private var sawSample = false
    private var silenceCheck: DispatchWorkItem?
    private var target = 4
    private var tapsEachRakah = true
    private var firstCountedAt: Date?
    /// When the posture last changed, a rakah was counted or the count was corrected. A count nobody
    /// ended (Done forgotten after the salam) ends itself after half an hour of none of them
    /// (2026-12-25): it kept the motion sensor on and asked to be kept awake again every time the wrist
    /// came up, for the rest of the day. No posture of a prayer is held that long, and the count it
    /// reached stays on the start screen.
    private var lastMoveAt: Date?
    private static let idleLimit: TimeInterval = 30 * 60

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
        current = 1
        posture = .down
        isBowing = false
        hasBegun = false
        trouble = nil
        sawSample = false
        runtimeRestarts = 0
        firstCountedAt = nil
        lastMoveAt = nil
        isRunning = true

        startRuntime()

        guard motionAvailable else { return }
        // Ten a second is plenty for postures held for seconds, and half the work of twenty: an app
        // that stays busy with the screen off is one the system stops keeping awake.
        motion.deviceMotionUpdateInterval = 1.0 / 10
        motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let data else { return }
            MainActor.assumeIsolated { self?.take(data) }
        }
        // Samples come ten a second. None after three seconds means the sensor is not answering.
        let check = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.isRunning, !self.sawSample else { return }
                self.trouble = .motionSilent
            }
        }
        silenceCheck = check
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: check)
    }

    func stop() {
        guard isRunning else { return }
        silenceCheck?.cancel()
        silenceCheck = nil
        motion.stopDeviceMotionUpdates()
        let session = runtime
        runtime = nil
        session?.invalidate()
        lastCount = rakahs
        lastCountedAt = firstCountedAt ?? Date()
        isRunning = false
    }

    func adjust(by delta: Int) {
        detector.adjust(by: delta)
        rakahs = detector.rakahs
        current = detector.current
        lastMoveAt = nil
        noteCount()
    }

    /// Keeps the time of the first rakah counted; taken back to none, it is forgotten.
    private func noteCount() {
        if rakahs == 0 {
            firstCountedAt = nil
        } else if firstCountedAt == nil {
            firstCountedAt = Date()
        }
    }

    private func startRuntime() {
        let session = WKExtendedRuntimeSession()
        session.delegate = self
        runtime = session
        session.start()
    }

    private func take(_ data: CMDeviceMotion) {
        let g = data.gravity, r = data.rotationRate
        let turning = (r.x * r.x + r.y * r.y + r.z * r.z).squareRoot()
        let counted = detector.add(x: g.x, y: g.y, z: g.z, rotation: turning, at: data.timestamp)

        // Ten samples a second: publish only what changed, so the screen redraws on a change of
        // posture or count and not on every sample.
        if !sawSample {
            sawSample = true
            if trouble == .motionSilent { trouble = nil }
        }
        let now = Date()
        if detector.posture != posture || counted || lastMoveAt == nil {
            lastMoveAt = now
        } else if let last = lastMoveAt, now.timeIntervalSince(last) > Self.idleLimit {
            stop()
            return
        }
        if detector.posture != posture { posture = detector.posture }
        if detector.isBowing != isBowing { isBowing = detector.isBowing }
        if detector.hasStood != hasBegun { hasBegun = detector.hasStood }
        if detector.current != current { current = detector.current }
        // A gap in the samples is the app not running: say so, in whole seconds and only once it matters.
        let unseen = Int(detector.unseen)
        if unseen >= 5, trouble != .paused(seconds: unseen) { trouble = .paused(seconds: unseen) }
        guard counted else { return }
        rakahs = detector.rakahs
        noteCount()
        if tapsEachRakah {
            // The last rakah of the prayer taps differently, so the final sitting is known without a look.
            WKInterfaceDevice.current().play(rakahs == target ? .success : .click)
        }
    }

    /// The session that keeps the app awake ended on its own. Up to its hour that is a failure, so it
    /// is started again (twice at most); the count goes on either way.
    private func runtimeEnded(_ session: WKExtendedRuntimeSession) {
        guard isRunning, runtime === session else { return }
        runtime = nil
        guard runtimeRestarts < 2, WKApplication.shared().applicationState == .active else {
            if trouble == nil || trouble == .motionSilent { trouble = .notKeptAwake }
            return
        }
        runtimeRestarts += 1
        startRuntime()
    }

    /// The app is in front again (the wrist came up). A count that lost its keep-awake session while
    /// the wrist was down gets a new one here: the system only starts one for an app in front, so
    /// the callback that saw the old one end could not, and nothing else ever tried again.
    func becameActive() {
        guard isRunning, runtime == nil else { return }
        runtimeRestarts = 0
        if trouble == .notKeptAwake { trouble = nil }
        startRuntime()
    }

    #if DEBUG
    /// `-rakahCounterPreview N`: the running screen standing in rakah N of 4, for screenshots on a
    /// simulator, which has no device motion to drive it. `-rakahCounterTrouble silent|awake|paused`
    /// adds the line for a counter that cannot count.
    func showPreview(standingIn rakah: Int) {
        start(target: 4, tapsEachRakah: false)
        silenceCheck?.cancel()
        detector.preview(standingIn: rakah)
        rakahs = detector.rakahs
        current = detector.current
        posture = .up
        hasBegun = true
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-rakahCounterTrouble"), arguments.indices.contains(index + 1) {
            switch arguments[index + 1] {
            case "silent": trouble = .motionSilent
            case "awake": trouble = .notKeptAwake
            default: trouble = .paused(seconds: 45)
            }
        }
    }
    #endif
}

extension RakahCounterSession: WKExtendedRuntimeSessionDelegate {
    nonisolated func extendedRuntimeSessionDidStart(_ extendedRuntimeSession: WKExtendedRuntimeSession) {}

    nonisolated func extendedRuntimeSessionWillExpire(_ extendedRuntimeSession: WKExtendedRuntimeSession) {}

    /// The hour ran out, the system ended the session, or it never started. The count stays on screen
    /// and the sensors keep being read for as long as the app runs.
    nonisolated func extendedRuntimeSession(_ extendedRuntimeSession: WKExtendedRuntimeSession,
                                            didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason,
                                            error: Error?) {
        Task { @MainActor in
            self.runtimeEnded(extendedRuntimeSession)
        }
    }
}

/// The Rakah Counter: pick how many rakahs, press Start, and pray with the watch on. The number on the
/// screen is the rakah you are in.
struct RakahCounterView: View {
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var prayerTracker = PrayerTracker.shared
    @EnvironmentObject private var settings: Settings
    @ObservedObject private var session = RakahCounterSession.shared

    @AppStorage("rakahCounterTarget") private var target = 4
    @AppStorage("rakahCounterTaps") private var tapsEachRakah = true
    #if HAS_ADHAN
    /// "Did you pray Dhuhr?" after a counted prayer, when the count and the time name one
    /// (RakahTrackerLink.swift). The watch holds no tracker: a yes travels to the phone's.
    @State private var asking: RakahTrackerQuestion?
    /// The prayer a yes was sent for, named under LAST PRAYER.
    @State private var answered: String?
    #endif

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
        #if HAS_ADHAN
        .onChange(of: session.isRunning) { running in
            if running {
                answered = nil
            } else if let count = session.lastCount {
                ask(counted: count, at: session.lastCountedAt ?? Date())
            }
        }
        .confirmationDialog(
            asking.map { String(localized: "Did you pray \($0.displayName)?") } ?? "",
            isPresented: Binding(get: { asking != nil }, set: { if !$0 { asking = nil } }),
            titleVisibility: .visible,
            presenting: asking
        ) { question in
            // The words a prayer notification's question uses on the phone. Yes is "on time" while
            // the prayer's time runs; past it (Isha after the middle of the night) the reader says which.
            if question.offersLate {
                Button("Yes, on time") { send(.onTime, for: question) }
                Button("Yes, but late") { send(.late, for: question) }
            } else {
                Button("Yes, I prayed it") { send(.onTime, for: question) }
            }
            Button("Dismiss", role: .cancel) {}
        } message: { _ in
            Text("Answering yes marks it in the prayer tracker.")
        }
        #endif
        #if DEBUG
        .onAppear {
            let arguments = ProcessInfo.processInfo.arguments
            #if HAS_ADHAN
            // `-rakahCounterFinished N`: a prayer of N rakahs has just ended, so the tracker's question
            // shows as it does after Done. The match is the real one, against now.
            if let index = arguments.firstIndex(of: "-rakahCounterFinished"), arguments.indices.contains(index + 1),
               let count = Int(arguments[index + 1]), asking == nil, answered == nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { ask(counted: count, at: Date()) }
                return
            }
            #endif
            guard let index = arguments.firstIndex(of: "-rakahCounterPreview"), arguments.indices.contains(index + 1),
                  let rakah = Int(arguments[index + 1]) else { return }
            target = 4
            session.showPreview(standingIn: rakah)
        }
        #endif
    }

    #if HAS_ADHAN
    /// A prayer just ended: ask about the tracker's prayer it was, if the count and the time name one
    /// and this watch has not already sent a yes for it.
    private func ask(counted: Int, at moment: Date) {
        // Without the iPhone app there is no tracker for a yes to reach (2026-12-26).
        guard !settings.shouldScheduleNotificationsLocally,
              let question = settings.rakahTrackerQuestion(counted: counted, at: moment), question.asks else { return }
        asking = question
    }

    private func send(_ mark: PrayerMark, for question: RakahTrackerQuestion) {
        settings.hapticFeedback()
        RakahWatchAnswers.send(mark, for: question)
        answered = question.displayName
    }
    #endif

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
                    #if HAS_ADHAN
                    // A yes to the question: the prayer it marked, in the tracker's "on time" green.
                    if let answered {
                        Label {
                            Text(answered)
                        } icon: {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                        }
                        .font(.caption2)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(Text("Prayer Tracker"))
                        .accessibilityValue(Text(answered))
                    }
                    #endif
                }
            }

            // One card of short notes, not a card for each.
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    if session.motionAvailable {
                        Text("Press Start before the takbir and pray as usual. A rakah is counted when you go down into sujood after ruku.")
                        Text("A tap on your wrist when each rakah is counted, and a different one at the last.")
                        // The check that costs ten seconds instead of a prayer.
                        Text("To check it first, press Start, let your arm hang, then rest your palm on your thigh: it should say Standing, then Sujood or sitting.")
                        Text("Wear the watch snugly, on either wrist.")
                        Text("A short look at the watch while standing does not count as a rakah, and a sajdah of recitation usually does not either.")
                    } else {
                        Text("This watch cannot read its motion, so count with the minus and plus buttons.")
                    }
                    Text("Use minus and plus to correct the count.")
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
                .background(ChipShape(.caption).fill(settings.accentColor.color))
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
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    @EnvironmentObject private var settings: Settings
    @ObservedObject var session: RakahCounterSession
    let target: Int

    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @Environment(\.scenePhase) private var scenePhase

    /// The rakah being prayed: the one after the last counted once you have stood again. It no longer
    /// follows the posture of the moment, which made the number drop by one whenever the watch was
    /// looked at while standing (a look turns the screen up, like a sujood). It stops at the prayer's
    /// last rakah: getting up after the salam is not a fifth.
    private var current: Int { min(session.current, max(target, session.rakahs)) }

    /// More rakahs counted than the prayer has. Standing up after the last one is not that: it read
    /// "5 of 4, Past 4 rakahs" after a correct prayer.
    private var isPastTarget: Bool { session.hasBegun && session.rakahs > target }

    /// The line under the number: what is wrong, when the counter cannot be trusted; otherwise what
    /// the wrist says you are doing.
    private var postureText: Text {
        switch session.trouble {
        case .motionSilent: return Text("No motion readings. Count with the buttons.")
        case .notKeptAwake: return Text("May pause with your wrist down")
        case .paused(let seconds): return Text("Paused for \(seconds) s. Check the count.")
        case nil: break
        }
        if !session.hasBegun { return Text("Lower your arm and begin") }
        if isPastTarget { return Text("Past \(target) rakahs") }
        switch session.posture {
        case .up: return session.isBowing ? Text("Ruku") : Text("Standing")
        case .down: return Text("Sujood or sitting")
        }
    }

    private var isWarning: Bool { isPastTarget || session.trouble != nil }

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
                .foregroundColor(isWarning ? .orange : .primary)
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
        .onChange(of: scenePhase) { phase in
            if phase == .active { session.becameActive() }
        }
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
