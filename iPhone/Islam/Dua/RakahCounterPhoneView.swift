#if os(iOS)
import SwiftUI
import AVFoundation
import CoreMotion

// MARK: - Counting

/// The phone's Rakah Counter counts from the prayer mat (Abu, 2026-12-01, sharing
/// github.com/3dBelal/rakah-counter: "good idea for phone I reckon can we use it and credit him").
/// The idea is Belal's Rak'ah Counter for Android: the phone lies face up on the floor where the chest
/// comes down in sujood, and every two sujood it notices make one rakah. His repository carries no
/// license, so none of its code is here. This is the app's own version, and the screen's CREDIT row
/// and the Credits page (`rakah-counter-idea`) name him.
///
/// His app reads the camera's PICTURE: how much of the standing view the body hides. An iPhone with
/// Face ID can read DISTANCE instead. The TrueDepth camera measures how far each point over the
/// phone is, so a sujood is simply "most of what the camera sees is close". Standing, the nearest
/// thing is the face at well over a metre; in ruku the head is about a metre up; sitting, the body is
/// beside the phone, not over it; in sujood the chest is 25 to 45 cm above it.
///
/// This type is the counting alone, fed one reading at a time, so the rules can be tested without a
/// camera. The thresholds are first guesses from that geometry and want a real prayer on a device.
struct SujoodDepthCounter {
    enum Phase: Equatable {
        /// The phone is not lying flat, face up: nothing is counted (it may be in a hand).
        case notFlat
        /// The phone is flat but something is over it: it waits for the worshipper to stand back.
        case blocked
        /// Flat and clear: counting starts in a moment.
        case settling
        /// Counting.
        case counting
    }

    /// Closer than this is "over the phone", in metres.
    static let nearDistance: Float = 0.6
    /// Share of the camera's view that must be near for a sujood to begin...
    static let downAbove = 0.45
    /// ...and the share it must fall under for the sujood to end. The gap between the two keeps a
    /// reading that hovers near one line from counting twice.
    static let upBelow = 0.2
    /// How long the view must stay near before it is a sujood at all.
    static let downAfter: TimeInterval = 0.4
    /// How long it must stay clear before the sujood is over.
    static let upAfter: TimeInterval = 0.3
    /// A sujood held at least this long counts. Leaning over the phone to stand up from the
    /// tashahhud is quicker, and a sujood with its tasbih is longer.
    static let minimumSujood: TimeInterval = 1.0
    /// Flat and clear for this long before counting starts.
    static let settleFor: TimeInterval = 1.5

    let target: Int
    private(set) var phase: Phase = .notFlat
    /// Every sujood counted so far, including any after the last rakah (sujood as-sahw), which the
    /// rakah figures below never count.
    private(set) var sujood = 0
    /// The worshipper is in a sujood now.
    private(set) var isDown = false

    private var clearSince: TimeInterval?
    private var pendingSince: TimeInterval?
    private var downSince: TimeInterval = 0

    init(target: Int) {
        self.target = target
    }

    var rakahsDone: Int { min(sujood / 2, target) }
    var isComplete: Bool { sujood / 2 >= target }
    /// The rakah to show: the one being prayed, or the last one once the prayer is complete.
    var current: Int { min(sujood / 2 + 1, target) }
    /// Sujood made in the current rakah, 0 to 2.
    var sujoodInRakah: Int { isComplete ? 2 : sujood % 2 }
    /// Between the second rakah and the first sujood of the third: the middle tashahhud, and the
    /// standing after it.
    var isAfterMiddleTashahhud: Bool { target > 2 && sujood == 4 && !isDown }

    /// One reading: the share of the view closer than `nearDistance`, whether the phone lies flat,
    /// and when. True when it completed a sujood.
    mutating func add(near: Double, flat: Bool, at time: TimeInterval) -> Bool {
        guard flat else {
            // Lifted: pause. The count stays, and counting starts again once it is put down.
            phase = .notFlat
            clearSince = nil
            pendingSince = nil
            isDown = false
            return false
        }

        guard phase == .counting else {
            if near < Self.upBelow {
                let since = clearSince ?? time
                clearSince = since
                phase = time - since >= Self.settleFor ? .counting : .settling
            } else {
                clearSince = nil
                phase = .blocked
            }
            return false
        }

        if isDown {
            guard near < Self.upBelow else {
                pendingSince = nil
                return false
            }
            let since = pendingSince ?? time
            pendingSince = since
            guard time - since >= Self.upAfter else { return false }
            isDown = false
            pendingSince = nil
            guard since - downSince >= Self.minimumSujood else { return false }
            sujood += 1
            return true
        }

        guard near > Self.downAbove else {
            pendingSince = nil
            return false
        }
        let since = pendingSince ?? time
        pendingSince = since
        if time - since >= Self.downAfter {
            isDown = true
            downSince = since
            pendingSince = nil
        }
        return false
    }

    /// The minus and plus: a whole rakah either way, starting it afresh (no sujood made in it yet).
    mutating func adjust(by delta: Int) {
        let rakahs = min(max(sujood / 2 + delta, 0), target)
        sujood = rakahs * 2
        isDown = false
        pendingSince = nil
    }

    #if DEBUG
    /// `-rakahCounterPreview N`: counting, with N sujood made, for screenshots on a simulator, which
    /// has no depth camera.
    mutating func preview(sujood: Int) {
        phase = .counting
        self.sujood = sujood
    }
    #endif
}

// MARK: - The depth camera

/// The TrueDepth camera's distance map, reduced to one number per frame: the share of the view
/// closer than `SujoodDepthCounter.nearDistance`. Depth only: no picture is taken, kept or sent.
final class SujoodDepthFeed: NSObject, AVCaptureDepthDataOutputDelegate {
    /// iPhones with Face ID have it; the others (an iPhone SE) count by tapping.
    static var isAvailable: Bool { device != nil }

    private static var device: AVCaptureDevice? {
        AVCaptureDevice.default(.builtInTrueDepthCamera, for: .video, position: .front)
    }

    /// Called on the feed's own queue.
    var onReading: ((Double, TimeInterval) -> Void)?

    private let session = AVCaptureSession()
    private let output = AVCaptureDepthDataOutput()
    private let queue = DispatchQueue(label: "rakahCounter.depth")
    private var isConfigured = false

    func start() {
        queue.async { [self] in
            if !isConfigured { isConfigured = configure() }
            guard isConfigured, !session.isRunning else { return }
            session.startRunning()
        }
    }

    func stop() {
        queue.async { [self] in
            if session.isRunning { session.stopRunning() }
        }
    }

    private func configure() -> Bool {
        guard let device = Self.device, let input = try? AVCaptureDeviceInput(device: device) else { return false }
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        if session.canSetSessionPreset(.vga640x480) { session.sessionPreset = .vga640x480 }
        guard session.canAddInput(input) else { return false }
        session.addInput(input)
        guard session.canAddOutput(output) else { return false }
        session.addOutput(output)
        // Raw depth: filtering fills holes from the colour picture, which a dark room does not have.
        output.isFilteringEnabled = false
        output.alwaysDiscardsLateDepthData = true
        output.setDelegate(self, callbackQueue: queue)
        output.connection(with: .depthData)?.isEnabled = true

        // The smallest map is plenty for "how much of the view is close", and the cheapest to read.
        let formats = device.activeFormat.supportedDepthDataFormats
        let depthFormats = formats.filter {
            CMFormatDescriptionGetMediaSubType($0.formatDescription) == kCVPixelFormatType_DepthFloat16
        }
        let width = { (format: AVCaptureDevice.Format) in
            CMVideoFormatDescriptionGetDimensions(format.formatDescription).width
        }
        if let smallest = (depthFormats.isEmpty ? formats : depthFormats).min(by: { width($0) < width($1) }),
           (try? device.lockForConfiguration()) != nil {
            device.activeDepthDataFormat = smallest
            device.unlockForConfiguration()
        }
        return true
    }

    func depthDataOutput(_ output: AVCaptureDepthDataOutput, didOutput depthData: AVDepthData,
                         timestamp: CMTime, connection: AVCaptureConnection) {
        let depth = depthData.depthDataType == kCVPixelFormatType_DepthFloat32
            ? depthData
            : depthData.converting(toDepthDataType: kCVPixelFormatType_DepthFloat32)
        onReading?(Self.nearShare(of: depth.depthDataMap), timestamp.seconds)
    }

    /// The share of the map closer than `nearDistance`, from a grid about 48 points across. A hole
    /// (no reading) counts as far: the ceiling over a standing worshipper is mostly holes.
    static func nearShare(of map: CVPixelBuffer) -> Double {
        CVPixelBufferLockBaseAddress(map, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(map, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(map) else { return 0 }
        let width = CVPixelBufferGetWidth(map)
        let height = CVPixelBufferGetHeight(map)
        let rowBytes = CVPixelBufferGetBytesPerRow(map)
        let step = max(1, width / 48)
        var near = 0
        var total = 0
        for y in stride(from: 0, to: height, by: step) {
            let row = (base + y * rowBytes).assumingMemoryBound(to: Float32.self)
            for x in stride(from: 0, to: width, by: step) {
                let metres = row[x]
                if metres.isFinite && metres > 0.05 && metres < SujoodDepthCounter.nearDistance { near += 1 }
                total += 1
            }
        }
        return total == 0 ? 0 : Double(near) / Double(total)
    }
}

// MARK: - One prayer

/// One prayer's count: the depth feed and the motion sensor in, the counter's state out.
@MainActor
final class PhoneRakahCounterSession: ObservableObject {
    enum Mode: Equatable {
        /// Counting from the depth camera.
        case automatic
        /// No TrueDepth camera on this iPhone: a tap anywhere is a rakah.
        case manualNoCamera
        /// Camera access is off for the app: a tap anywhere is a rakah.
        case manualDenied
    }

    let target: Int
    @Published private(set) var mode: Mode
    /// What the screen shows: a copy of `engine`, taken only when the phase, the sujood or the
    /// posture changes, so thirty frames a second do not redraw the screen thirty times.
    @Published private(set) var counter: SujoodDepthCounter
    #if DEBUG
    /// The latest near share, shown small at the top in a debug build to tune the thresholds.
    @Published private(set) var nearReading = 0.0
    #endif

    /// The counter the frames run through.
    private var engine: SujoodDepthCounter
    private let feed = SujoodDepthFeed()
    private let motion = CMMotionManager()
    private var isFlat = false
    private var isRunning = false
    private var idleTimerWasDisabled = false

    init(target: Int) {
        self.target = target
        engine = SujoodDepthCounter(target: target)
        counter = engine
        mode = SujoodDepthFeed.isAvailable ? .automatic : .manualNoCamera
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        // The screen stays on for the whole prayer, then goes back to what it was.
        idleTimerWasDisabled = UIApplication.shared.isIdleTimerDisabled
        UIApplication.shared.isIdleTimerDisabled = true
        guard mode == .automatic else { return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            startSensors()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor in
                    guard let self, self.isRunning else { return }
                    if granted { self.startSensors() } else { self.mode = .manualDenied }
                }
            }
        default:
            mode = .manualDenied
        }
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        UIApplication.shared.isIdleTimerDisabled = idleTimerWasDisabled
        feed.stop()
        motion.stopDeviceMotionUpdates()
    }

    func adjust(by delta: Int) {
        engine.adjust(by: delta)
        counter = engine
    }

    private func startSensors() {
        if motion.isDeviceMotionAvailable {
            motion.deviceMotionUpdateInterval = 0.1
            motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
                guard let data else { return }
                // Face up: gravity points out of the back of the phone. Within about 25 degrees of level.
                MainActor.assumeIsolated { self?.isFlat = data.gravity.z < -0.9 }
            }
        } else {
            isFlat = true
        }
        feed.onReading = { [weak self] near, time in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.take(near: near, at: time) }
            }
        }
        feed.start()
    }

    private func take(near: Double, at time: TimeInterval) {
        guard isRunning, mode == .automatic else { return }
        #if DEBUG
        if abs(near - nearReading) >= 0.02 { nearReading = near }
        #endif
        _ = engine.add(near: near, flat: isFlat, at: time)
        if engine.phase != counter.phase || engine.sujood != counter.sujood || engine.isDown != counter.isDown {
            counter = engine
        }
    }

    #if DEBUG
    func showPreview(sujood: Int) {
        mode = .automatic
        engine.preview(sujood: sujood)
        counter = engine
    }
    #endif
}

// MARK: - The resource

/// The Rakah Counter resource: how many rakahs, Start, and how it counts.
struct RakahCounterPhoneView: View {
    private let settings = Settings.shared

    @AppStorage("rakahCounterTarget") private var target = 4
    @State private var isPraying = false
    @State private var lastCount: Int?
    @State private var previewSujood: Int?

    private static let targets = [2, 3, 4]
    private let hasDepthCamera = SujoodDepthFeed.isAvailable
    private static let creditURL = URL(string: "https://github.com/3dBelal/rakah-counter")!

    var body: some View {
        ScrollViewReader { proxy in
            list
            #if DEBUG
                .onAppear {
                    // `-rakahCounterScrollToCredit`: the CREDIT row in view, for screenshots.
                    guard ProcessInfo.processInfo.arguments.contains("-rakahCounterScrollToCredit") else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                        proxy.scrollTo("rakahCounterCredit", anchor: .bottom)
                    }
                }
            #endif
        }
        .navigationTitle("Rakah Counter")
        .onAppear(perform: matchCurrentPrayer)
        .fullScreenCover(isPresented: $isPraying) {
            RakahCounterPrayingView(target: target, previewSujood: previewSujood) { count in
                lastCount = count
                isPraying = false
            }
        }
        #if DEBUG
        .onAppear {
            // `-rakahCounterPreview N`: the counting screen with N sujood made, for screenshots.
            let arguments = ProcessInfo.processInfo.arguments
            guard let index = arguments.firstIndex(of: "-rakahCounterPreview"), arguments.indices.contains(index + 1),
                  let sujood = Int(arguments[index + 1]) else { return }
            target = 4
            previewSujood = sujood
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { isPraying = true }
        }
        #endif
    }

    private var list: some View {
        List {
            ResourceHeroSection(ResourceHero(
                eyebrow: String(localized: "COUNT YOUR RAKAHS"),
                systemImage: "figure.mind.and.body",
                headline: String(localized: "If one of you is unsure in his prayer and does not know whether he has prayed three or four, let him cast aside the doubt and build on what he is sure of."),
                source: String(localized: "Sahih Muslim 571"),
                message: hasDepthCamera
                    ? String(localized: "Lay your phone face up on the floor where your chest comes down in sujood. Its Face ID camera measures how close you are, and every two sujood make one rakah. The screen stays dark and silent.").namingThisDevice
                    : String(localized: "This iPhone has no Face ID camera to notice your sujood, so the screen is a large, dark counter: tap anywhere on it after each rakah.").namingThisDevice
            ))

            InPicturesSection {
                NavigationLink(destination: LazyDestination { PrayerPicturesView(rakahs: target) }) {
                    PictureDoorLabel(title: String(localized: "The Prayer in Pictures"),
                                     caption: String(localized: "The shape of a prayer, the seven parts of sujood, and what to do when you forget")) {
                        PrayerLinePlate()
                    }
                }
            }

            Section(header: ResourceSectionHeader(String(localized: "RAKAHS"), icon: "123.rectangle")) {
                HStack(spacing: 10) {
                    ForEach(Self.targets, id: \.self) { count in
                        targetButton(count)
                    }
                }
                .padding(.vertical, 4)
            }

            Section {
                Button {
                    settings.hapticFeedback()
                    previewSujood = nil
                    isPraying = true
                } label: {
                    // The verb, a key of its own: plain "Start" is the noun (a page's start, a letter's
                    // initial form) and reads "Anfang" or "البداية" on a button.
                    Label(String(localized: "counter.start", defaultValue: "Start"), systemImage: "play.fill")
                        .font(.headline)
                        .foregroundColor(settings.accentColor.color)
                        .frame(maxWidth: .infinity)
                }
            } footer: {
                Text(String(localized: "Press Start, lay the phone down and stand at your place. A red glow at the edges means it is not ready yet; one green pulse and it is counting.").namingThisDevice)
            }

            if let lastCount {
                // Gray: it stands between gray sections (`SectionIconHeader.accentTitle`'s rule).
                Section(header: ResourceSectionHeader(String(localized: "LAST PRAYER"), icon: "clock.arrow.circlepath")) {
                    (lastCount == 1 ? Text("1 rakah") : Text("\(lastCount) rakahs"))
                        .foregroundColor(.secondary)
                }
            }

            Section(header: ResourceSectionHeader(String(localized: "HOW IT COUNTS"), icon: "info.circle")) {
                // The rows' size, not the header's: on the Section it shrank the header too.
                Group {
                    if hasDepthCamera {
                        Text(String(localized: "Put the phone a little in front of where your knees will be, so your chest comes down over it.").namingThisDevice)
                        Text(String(localized: "A sujood counts when your body stays over the phone for about a second. The number changes as you rise from the second sujood.").namingThisDevice)
                        Text("It shows when the tashahhud comes and when you are in the last rakah. Sujood as-sahw at the end adds nothing.")
                        Text(String(localized: "Lifting the phone pauses the count until you put it down again.").namingThisDevice)
                        Text("Only distance is measured. No picture is taken, saved or sent.")
                    }
                    Text("Correct a miss with the minus and plus at the bottom of the screen.")
                }
                .font(.footnote)
                .foregroundColor(.secondary)
            }

            Section(header: ResourceSectionHeader(String(localized: "CREDIT"), icon: "lightbulb")) {
                Link(destination: Self.creditURL) {
                    HStack(spacing: 12) {
                        AccentIconChip(systemImage: "lightbulb.fill", tint: settings.accentColor.color, size: 30)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Idea from Rak'ah Counter, by Belal")
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.primary)
                            Text("His Android app counts your rakahs from the floor. This is Al-Islam's own version of the idea.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.up.right")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.secondary)
                    }
                }
                .id("rakahCounterCredit")
            }
        }
        .applyConditionalListStyle()
        .compactListSectionSpacing()
    }

    /// Opened during a fard prayer's time, the choice starts at that prayer's rakahs (Fajr 2,
    /// Maghrib 3, the rest 4), still one tap from any other.
    private func matchCurrentPrayer() {
        guard let rakahs = settings.currentPrayer.flatMap({ Int($0.rakah) }), Self.targets.contains(rakahs) else { return }
        target = rakahs
    }

    private func targetButton(_ count: Int) -> some View {
        let selected = count == target
        return Button {
            settings.hapticFeedback()
            target = count
        } label: {
            Text("\(count)")
                .font(.title2.weight(.semibold))
                .monospacedDigit()
                .frame(maxWidth: .infinity, minHeight: 48)
                .foregroundColor(selected ? .white : .primary)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(selected ? settings.accentColor.color : Color.secondary.opacity(0.15))
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(count) rakahs"))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - During the prayer

/// The screen on the floor: near black, the rakah you are in large and dim, a dot for each sujood
/// made in it, and a word when the tashahhud or the last rakah comes. Nothing flashes or sounds.
private struct RakahCounterPrayingView: View {
    @StateObject private var session: PhoneRakahCounterSession
    private let previewSujood: Int?
    private let onFinish: (Int) -> Void
    private let accent = Settings.shared.accentColor.color

    /// One green pulse at the edges when counting starts.
    @State private var pulse = false

    init(target: Int, previewSujood: Int?, onFinish: @escaping (Int) -> Void) {
        _session = StateObject(wrappedValue: PhoneRakahCounterSession(target: target))
        self.previewSujood = previewSujood
        self.onFinish = onFinish
    }

    private var counter: SujoodDepthCounter { session.counter }
    private var isManual: Bool { session.mode != .automatic }
    private var isWaiting: Bool { !isManual && counter.phase != .counting }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            // Red while it cannot count yet, one green pulse when it starts.
            Rectangle()
                .strokeBorder(pulse ? Color.green.opacity(0.7) : (isWaiting ? Color.red.opacity(0.45) : .clear), lineWidth: 16)
                .blur(radius: 20)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .animation(.easeInOut(duration: 0.6), value: isWaiting)
                .animation(.easeInOut(duration: 0.5), value: pulse)

            VStack(spacing: 0) {
                topLine
                Spacer(minLength: 0)
                number
                sujoodDots
                    .padding(.top, 18)
                caption
                    .padding(.top, 22)
                    .padding(.horizontal, 32)
                Spacer(minLength: 0)
                controls
            }
            .padding(.vertical, 24)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            // Without the depth camera the whole screen is the counter.
            if isManual { session.adjust(by: 1) }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .preferredColorScheme(.dark)
        .onAppear {
            #if DEBUG
            if let previewSujood {
                session.showPreview(sujood: previewSujood)
                return
            }
            #endif
            session.start()
        }
        .onDisappear { session.stop() }
        .onChange(of: counter.phase) { phase in
            guard phase == .counting else { return }
            pulse = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { pulse = false }
        }
    }

    @ViewBuilder
    private var topLine: some View {
        Group {
            switch session.mode {
            case .automatic:
                #if DEBUG
                Text(verbatim: String(format: "near %.0f%%", session.nearReading * 100))
                #else
                Color.clear
                #endif
            case .manualNoCamera:
                Text("Tap anywhere after each rakah")
            case .manualDenied:
                Text("Camera access is off, so tap anywhere after each rakah. You can allow it in Settings.")
            }
        }
        .font(.footnote)
        .foregroundColor(.white.opacity(0.4))
        .multilineTextAlignment(.center)
        .padding(.horizontal, 32)
        .frame(minHeight: 20)
    }

    private var number: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(counter.current)")
                .font(.system(size: 200, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .foregroundColor(accent.opacity(isWaiting ? 0.25 : 0.6))
            Text("of \(counter.target)")
                .font(.title3)
                .foregroundColor(.white.opacity(0.3))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Rakah \(counter.current) of \(counter.target)"))
    }

    /// A dot for each sujood of the rakah: the doubt "was that one sujood or two?" answered.
    @ViewBuilder
    private var sujoodDots: some View {
        if !isManual {
            HStack(spacing: 14) {
                ForEach(0..<2, id: \.self) { index in
                    Circle()
                        .fill(index < counter.sujoodInRakah ? accent.opacity(0.6) : Color.white.opacity(0.12))
                        .frame(width: 12, height: 12)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(counter.sujoodInRakah == 1 ? Text("1 sujood made") : Text("\(counter.sujoodInRakah) sujood made"))
        }
    }

    private var caption: some View {
        captionText
            .font(.title3.weight(.medium))
            .foregroundColor(.white.opacity(0.45))
            .multilineTextAlignment(.center)
            .frame(minHeight: 60, alignment: .top)
    }

    private var captionText: Text {
        if isWaiting {
            switch counter.phase {
            case .notFlat: return Text(String(localized: "Lay the phone face up on the floor, where your chest comes down in sujood").namingThisDevice)
            case .blocked: return Text(String(localized: "Stand back so nothing is over the phone").namingThisDevice)
            case .settling, .counting: return Text("Getting ready")
            }
        }
        if counter.isComplete { return Text("Last tashahhud") }
        if counter.isAfterMiddleTashahhud { return Text("After the tashahhud") }
        if counter.current == counter.target { return Text("Last rakah") }
        if counter.current == 2 && counter.target > 2 { return Text("Tashahhud after this rakah") }
        return Text(verbatim: " ")
    }

    private var controls: some View {
        HStack(spacing: 28) {
            roundButton(systemImage: "minus", label: Text("One rakah fewer")) { session.adjust(by: -1) }
            Button {
                Settings.shared.hapticFeedback()
                session.stop()
                onFinish(counter.rakahsDone)
            } label: {
                Text("Done")
                    .font(.headline)
                    .foregroundColor(counter.isComplete ? .black : .white.opacity(0.6))
                    .padding(.horizontal, 30)
                    .frame(height: 50)
                    .background(Capsule().fill(counter.isComplete ? accent.opacity(0.8) : Color.white.opacity(0.1)))
            }
            .buttonStyle(.plain)
            roundButton(systemImage: "plus", label: Text("One rakah more")) { session.adjust(by: 1) }
        }
    }

    private func roundButton(systemImage: String, label: Text, action: @escaping () -> Void) -> some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.title3.weight(.semibold))
                .foregroundColor(.white.opacity(0.6))
                .frame(width: 50, height: 50)
                .background(Circle().fill(Color.white.opacity(0.1)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
#endif
