#if os(iOS)
import SwiftUI
import AVFoundation
import CoreMotion

// The phone's Rakah Counter counts from the prayer mat (Abu, 2026-12-01, sharing
// github.com/3dBelal/rakah-counter: "good idea for phone I reckon can we use it and credit him").
// The idea is Belal's Rak'ah Counter for Android: the phone lies face up on the floor where the chest
// comes down in sujood, and it counts each sujood. His repository carries no license, so none of its
// code is here. This is the app's own version, and the screen's CREDIT row and the Credits page
// (`rakah-counter-idea`) name him.
//
// His app reads the camera's PICTURE: how much of the standing view the body hides, and where the face
// is. An iPhone with Face ID can read DISTANCE as well, which works in the dark. This file is the
// camera, the session of one prayer, and the screens. The counting itself, with why it was redone on
// 2026-12-22, is RakahFloorCounter.swift.

// MARK: - The camera

/// The front camera lying on the floor, reduced to numbers: from the TrueDepth camera's distance map,
/// how much of the view is near and how much is far; from the picture, how bright it is. No picture
/// is kept or sent.
///
/// What a simulator cannot show, so it is written down: the depth camera measures from about 15 cm
/// to a few metres. Closer than that, and on black cloth, a point has no distance (NaN); with
/// something right on the lens it can stop sending frames altogether. Those are a sujood, and
/// `FloorCover` reads them as one. Depth is unfiltered on purpose: the filter fills every hole from
/// the frames before, which would hide a covered lens.
final class FloorCameraFeed: NSObject, AVCaptureDepthDataOutputDelegate, AVCaptureVideoDataOutputSampleBufferDelegate {
    /// iPhones with Face ID measure distance; the others count by light.
    static var hasDepthCamera: Bool { pretended == "depth" || depthDevice != nil }
    /// A Mac and a simulator have no front camera at all: the counter is then tapped.
    static var hasCamera: Bool { pretended != nil || anyDevice != nil }

    /// `-rakahCounterAsIf depth|light`: a simulator shows the pages an iPhone with that camera gets.
    /// Start then finds no camera, which is the "not answering" path, end to end.
    private static let pretended: String? = {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-rakahCounterAsIf"), arguments.indices.contains(index + 1) {
            return arguments[index + 1]
        }
        #endif
        return nil
    }()

    private static var depthDevice: AVCaptureDevice? {
        AVCaptureDevice.default(.builtInTrueDepthCamera, for: .video, position: .front)
    }

    private static var anyDevice: AVCaptureDevice? {
        depthDevice ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
    }

    /// Called on the feed's own queue.
    var onDepth: ((FloorReading.Depth) -> Void)?
    var onLight: ((FloorReading.Light) -> Void)?
    /// A line for the readings log: how the camera was set up.
    var onNote: ((String) -> Void)?

    private let session = AVCaptureSession()
    private let depthOutput = AVCaptureDepthDataOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let queue = DispatchQueue(label: "rakahCounter.camera")
    private var camera: AVCaptureDevice?
    private var isConfigured = false
    private var videoFrames = 0

    private var observers: [NSObjectProtocol] = []

    func start() {
        queue.async { [self] in
            if !isConfigured {
                isConfigured = configure()
                if isConfigured { observe() }
            }
            guard isConfigured, !session.isRunning else { return }
            session.startRunning()
        }
    }

    func stop() {
        queue.async { [self] in
            if session.isRunning { session.stopRunning() }
        }
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
    }

    /// A camera that stops in the middle of a prayer says why in the readings, and after an error
    /// it is started again: the first version went quiet with no trace, and stayed quiet.
    private func observe() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: AVCaptureSession.runtimeErrorNotification, object: session, queue: nil) { [weak self] note in
            let error = note.userInfo?[AVCaptureSessionErrorKey] as? NSError
            self?.queue.async {
                guard let self else { return }
                self.onNote?("camera: error \(error?.code ?? 0), starting it again")
                if !self.session.isRunning { self.session.startRunning() }
            }
        })
        observers.append(center.addObserver(forName: AVCaptureSession.wasInterruptedNotification, object: session, queue: nil) { [weak self] note in
            let reason = (note.userInfo?[AVCaptureSessionInterruptionReasonKey] as? NSNumber)?.intValue
            self?.queue.async { self?.onNote?("camera: interrupted, reason \(reason ?? 0)") }
        })
        observers.append(center.addObserver(forName: AVCaptureSession.interruptionEndedNotification, object: session, queue: nil) { [weak self] _ in
            self?.queue.async { self?.onNote?("camera: interruption over") }
        })
    }

    /// The way Apple's own depth sample sets the camera up: the 640 x 480 preset, then the smallest
    /// depth map that preset's format offers.
    private func configure() -> Bool {
        guard let device = Self.anyDevice, let input = try? AVCaptureDeviceInput(device: device) else {
            onNote?("camera: none")
            return false
        }
        camera = device
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        if session.canSetSessionPreset(.vga640x480) { session.sessionPreset = .vga640x480 }
        guard session.canAddInput(input) else {
            onNote?("camera: input refused")
            return false
        }
        session.addInput(input)

        // The picture, for its brightness alone.
        if session.canAddOutput(videoOutput) {
            session.addOutput(videoOutput)
            videoOutput.alwaysDiscardsLateVideoFrames = true
            let fullRange = kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
            if videoOutput.availableVideoPixelFormatTypes.contains(fullRange) {
                videoOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: fullRange]
            }
            videoOutput.setSampleBufferDelegate(self, queue: queue)
        }

        guard Self.depthDevice != nil, session.canAddOutput(depthOutput) else {
            onNote?("camera: \(device.localizedName), no depth")
            return true
        }
        session.addOutput(depthOutput)
        depthOutput.isFilteringEnabled = false
        depthOutput.alwaysDiscardsLateDepthData = true
        depthOutput.setDelegate(self, callbackQueue: queue)
        depthOutput.connection(with: .depthData)?.isEnabled = true

        // The smallest map is plenty for "how much of the view is close", and the cheapest to read.
        let offered = Self.floatDepthFormats(of: device.activeFormat)
        if let smallest = offered.min(by: { Self.width(of: $0) < Self.width(of: $1) }),
           (try? device.lockForConfiguration()) != nil {
            device.activeDepthDataFormat = smallest
            device.unlockForConfiguration()
        }
        onNote?("camera: \(device.localizedName), preset 640x480, \(offered.count) depth formats")
        return true
    }

    /// Depth never answered: set the camera up the other way and try once more. Instead of a preset,
    /// which picks the picture format without asking whether it carries depth (a newer front camera
    /// may not, at that size), the picture format is chosen by hand from the ones that do.
    func tryChosenDepthFormat() {
        queue.async { [self] in
            guard isConfigured, let device = camera, Self.depthDevice != nil else { return }
            var best: (video: AVCaptureDevice.Format, depth: AVCaptureDevice.Format)?
            for format in device.formats {
                guard let depth = Self.floatDepthFormats(of: format).min(by: { Self.width(of: $0) < Self.width(of: $1) })
                else { continue }
                // At least 640 across (the smaller ones are odd high-speed formats), then the smallest.
                let width = Self.width(of: format)
                guard width >= 640 else { continue }
                if best == nil || width < Self.width(of: best!.video) { best = (format, depth) }
            }
            guard let best, (try? device.lockForConfiguration()) != nil else {
                onNote?("camera: no format carries depth")
                return
            }
            session.beginConfiguration()
            device.activeFormat = best.video
            device.activeDepthDataFormat = best.depth
            device.unlockForConfiguration()
            depthOutput.connection(with: .depthData)?.isEnabled = true
            session.commitConfiguration()
            onNote?("camera: chose format \(Self.width(of: best.video)) wide, depth \(Self.width(of: best.depth)) wide")
            if !session.isRunning { session.startRunning() }
        }
    }

    private static func floatDepthFormats(of format: AVCaptureDevice.Format) -> [AVCaptureDevice.Format] {
        let floats: Set<OSType> = [kCVPixelFormatType_DepthFloat16, kCVPixelFormatType_DepthFloat32,
                                   kCVPixelFormatType_DisparityFloat16, kCVPixelFormatType_DisparityFloat32]
        return format.supportedDepthDataFormats.filter {
            floats.contains(CMFormatDescriptionGetMediaSubType($0.formatDescription))
        }
    }

    private static func width(of format: AVCaptureDevice.Format) -> Int32 {
        CMVideoFormatDescriptionGetDimensions(format.formatDescription).width
    }

    // MARK: Depth

    func depthDataOutput(_ output: AVCaptureDepthDataOutput, didOutput depthData: AVDepthData,
                         timestamp: CMTime, connection: AVCaptureConnection) {
        let depth = depthData.depthDataType == kCVPixelFormatType_DepthFloat32
            ? depthData
            : depthData.converting(toDepthDataType: kCVPixelFormatType_DepthFloat32)
        guard let reading = Self.depthReading(of: depth.depthDataMap) else { return }
        onDepth?(reading)
    }

    /// The map as shares of the view, from a grid about 48 points across. A point with no distance
    /// (NaN, or nothing sensible) is in neither share.
    static func depthReading(of map: CVPixelBuffer) -> FloorReading.Depth? {
        guard CVPixelBufferGetPixelFormatType(map) == kCVPixelFormatType_DepthFloat32 else { return nil }
        CVPixelBufferLockBaseAddress(map, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(map, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(map) else { return nil }
        let width = CVPixelBufferGetWidth(map)
        let height = CVPixelBufferGetHeight(map)
        let rowBytes = CVPixelBufferGetBytesPerRow(map)
        let step = max(1, width / 48)
        let nearLine = Float32(FloorCover.nearDistance)
        var near = 0
        var far = 0
        var total = 0
        var nearSum: Float32 = 0
        for y in stride(from: 0, to: height, by: step) {
            let row = (base + y * rowBytes).assumingMemoryBound(to: Float32.self)
            for x in stride(from: 0, to: width, by: step) {
                total += 1
                let metres = row[x]
                guard metres.isFinite, metres > 0.05 else { continue }
                if metres < nearLine {
                    near += 1
                    nearSum += metres
                } else {
                    far += 1
                }
            }
        }
        guard total > 0 else { return nil }
        return FloorReading.Depth(near: Double(near) / Double(total), far: Double(far) / Double(total),
                                  nearMetres: near > 0 ? Double(nearSum) / Double(near) : 0)
    }

    // MARK: Light

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        // Every third picture: ten readings a second at the camera's thirty.
        videoFrames &+= 1
        guard videoFrames % 3 == 0, let camera, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer),
              let luma = Self.meanLuma(of: buffer) else { return }
        // The camera brightens a dark view by itself, so the picture alone says little. How bright the
        // SCENE is: how bright the picture came out, over how much exposure that took.
        let exposure = camera.exposureDuration.seconds * Double(camera.iso)
        guard exposure.isFinite, exposure > 0 else { return }
        let stops = log2(max(luma, 0.5) / 255) - log2(exposure)
        let isAtLimit = camera.iso >= camera.activeFormat.maxISO * 0.9 && luma < 45
        onLight?(FloorReading.Light(stops: stops, isAtLimit: isAtLimit))
    }

    /// The picture's average brightness, 0 to 255, from a coarse grid.
    static func meanLuma(of buffer: CVPixelBuffer) -> Double? {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        let format = CVPixelBufferGetPixelFormatType(buffer)
        let base: UnsafeMutableRawPointer?
        let width, height, rowBytes, pixelBytes, offset: Int
        switch format {
        case kCVPixelFormatType_420YpCbCr8BiPlanarFullRange, kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange:
            // The first plane is the brightness of every pixel.
            base = CVPixelBufferGetBaseAddressOfPlane(buffer, 0)
            width = CVPixelBufferGetWidthOfPlane(buffer, 0)
            height = CVPixelBufferGetHeightOfPlane(buffer, 0)
            rowBytes = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)
            pixelBytes = 1
            offset = 0
        case kCVPixelFormatType_32BGRA:
            // Green stands in for brightness.
            base = CVPixelBufferGetBaseAddress(buffer)
            width = CVPixelBufferGetWidth(buffer)
            height = CVPixelBufferGetHeight(buffer)
            rowBytes = CVPixelBufferGetBytesPerRow(buffer)
            pixelBytes = 4
            offset = 1
        default:
            return nil
        }
        guard let base, width > 0, height > 0 else { return nil }
        let step = max(1, width / 40)
        var sum = 0
        var count = 0
        for y in stride(from: 0, to: height, by: step) {
            let row = (base + y * rowBytes).assumingMemoryBound(to: UInt8.self)
            for x in stride(from: 0, to: width, by: step) {
                sum += Int(row[x * pixelBytes + offset])
                count += 1
            }
        }
        guard count > 0 else { return nil }
        let mean = Double(sum) / Double(count)
        // Video range runs 16 to 235.
        return format == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange ? max(0, (mean - 16) * 255 / 219) : mean
    }
}

// MARK: - The readings, kept

/// What the sensors read during one prayer, as text: a few lines a second, numbers only. Shared from
/// the LAST PRAYER section when the count was wrong, because a counter that reads the real world can
/// only be put right from what it really read (the first version had no such record, and no way to
/// tell why it never counted).
struct RakahCounterLog {
    private(set) var lines: [String] = ["seconds,phase,basis,cover,covered,near,far,nearMetres,light,lightAtLimit,flat,rakahs,sujood"]
    private var lastSample: TimeInterval = -1

    /// Forty minutes at five lines a second.
    private static let most = 12_000

    mutating func note(_ text: String, at seconds: TimeInterval) {
        guard lines.count < Self.most else { return }
        lines.append(String(format: "# %.1f ", seconds) + text)
    }

    mutating func sample(at seconds: TimeInterval, reading: FloorReading, flat: Bool, counter: RakahFloorCounter, force: Bool) {
        guard force || seconds - lastSample >= 0.2, lines.count < Self.most else { return }
        lastSample = seconds
        func number(_ value: Double?, _ format: String = "%.2f") -> String { value.map { String(format: format, $0) } ?? "" }
        lines.append([
            String(format: "%.1f", seconds), "\(counter.phase)", counter.basis.rawValue,
            number(counter.coverShare), counter.isCovered ? "1" : "0",
            number(reading.depth?.near), number(reading.depth?.far), number(reading.depth?.nearMetres),
            number(reading.light?.stops, "%.1f"), reading.light.map { $0.isAtLimit ? "1" : "0" } ?? "",
            flat ? "1" : "0", "\(counter.rakahsDone)", "\(counter.sujoodInRakah)",
        ].joined(separator: ","))
    }

    /// Where the last prayer's readings are kept until the next one.
    static var fileURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Rakah Counter Readings.csv")
    }

    /// One writer at a time, in order: the last save is the one that stays.
    private static let writer = DispatchQueue(label: "rakahCounter.readings", qos: .utility)

    /// Written now, and waited for: Done reads the file next.
    func save() {
        let lines = lines
        Self.writer.sync {
            try? lines.joined(separator: "\n").write(to: Self.fileURL, atomically: true, encoding: .utf8)
        }
    }

    /// Written behind the prayer, so an app that is closed mid-prayer still leaves its readings.
    func saveInBackground() {
        let lines = lines
        Self.writer.async {
            try? lines.joined(separator: "\n").write(to: Self.fileURL, atomically: true, encoding: .utf8)
        }
    }

    /// The last prayer's readings go as the next one starts.
    static func forget() {
        writer.async { try? FileManager.default.removeItem(at: fileURL) }
    }
}

// MARK: - One prayer

/// One prayer's count: the camera and the motion sensor in, the counter's state out. It also watches
/// for the sensors going silent, which the first version never did: a camera that sends nothing must
/// become a message and another way of counting within seconds, not a waiting screen for a whole prayer.
@MainActor
final class PhoneRakahCounterSession: ObservableObject {
    /// Why the screen is being tapped instead of watched.
    enum TapReason: Equatable {
        /// No front camera (a Mac, a simulator).
        case noCamera
        /// Camera access is off for the app.
        case denied
        /// The camera has sent nothing.
        case notAnswering
        /// No depth, and too dark for the light to tell covered from clear.
        case cannotSee
    }

    enum Mode: Equatable {
        /// Counting from the camera.
        case sensing
        /// A tap anywhere is a rakah.
        case tapping(TapReason)
    }

    let target: Int
    @Published private(set) var mode: Mode
    /// What the screen shows: a copy of `engine`, taken only when something the screen draws changes,
    /// so thirty frames a second do not redraw the screen thirty times.
    @Published private(set) var counter: RakahFloorCounter
    /// The live numbers, as one line, while they are asked for (a long press on the rakah number).
    @Published private(set) var readout: String?
    @Published var showsReadout = false {
        didSet { if !showsReadout { readout = nil } }
    }

    /// The counter the readings run through.
    private var engine: RakahFloorCounter
    private let feed = FloorCameraFeed()
    private let motion = CMMotionManager()
    private var log = RakahCounterLog()
    private var isFlat = false
    private var isRunning = false
    /// The screen is being held awake through the app's one lock (`ScreenWakeLock`).
    private var holdsScreen = false
    private var sensorsStarted = false
    private var watch: Timer?
    /// When the count last moved, by sensing or by hand.
    private var lastCountAt: TimeInterval = 0
    private var lastSavedAt: TimeInterval = 0
    private var restartedCameraAt: TimeInterval?

    /// Left running with nothing counted for this long, the camera and the screen are let go...
    private static let leftRunningAfter: TimeInterval = 30 * 60
    /// ...and for this long once the prayer is complete.
    private static let leftCompleteAfter: TimeInterval = 10 * 60

    private var startedAt: TimeInterval = 0
    /// When the camera last sent anything, depth or picture.
    private var lastSensorAt: TimeInterval = 0
    /// The counter has had something to judge by at least once.
    private var hasSeen = false
    private var lastDepthAt: TimeInterval?
    private var lastLight: (reading: FloorReading.Light, at: TimeInterval)?
    private var triedChosenFormat = false
    private var blindSince: TimeInterval?
    private var depthFrames = 0
    private var lightFrames = 0
    private var lastDepth: FloorReading.Depth?

    init(target: Int) {
        self.target = target
        engine = RakahFloorCounter(target: target)
        counter = engine
        mode = FloorCameraFeed.hasCamera ? .sensing : .tapping(.noCamera)
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        startedAt = CACurrentMediaTime()
        lastCountAt = startedAt
        lastSavedAt = startedAt
        // The screen stays on for the whole prayer. Through the app's one lock, never by writing the
        // flag here: the lock writes it again from its own count every time the app comes back to the
        // front (ScreenWakeLock.reassert), so a flag set behind its back was cleared by the camera
        // permission question on the very first prayer, by Control Center, by a call, and the phone
        // then locked itself a minute into the standing.
        ScreenWakeLock.shared.acquire()
        holdsScreen = true
        RakahCounterLog.forget()
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        RunLoop.main.add(timer, forMode: .common)
        watch = timer
        guard mode == .sensing else { return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            startSensors()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor in
                    guard let self, self.isRunning else { return }
                    if granted { self.startSensors() } else { self.mode = .tapping(.denied) }
                }
            }
        default:
            mode = .tapping(.denied)
        }
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        letGo()
        if log.lines.count > 1 {
            log.note("done: \(engine.rakahsDone) of \(target), depth frames \(depthFrames), light frames \(lightFrames)", at: seconds)
            log.save()
        }
    }

    /// The camera, the motion sensor, the timer and the screen, let go once.
    private func letGo() {
        watch?.invalidate()
        watch = nil
        feed.stop()
        motion.stopDeviceMotionUpdates()
        if holdsScreen {
            holdsScreen = false
            ScreenWakeLock.shared.release()
        }
    }

    func adjust(by delta: Int) {
        engine.adjust(by: delta)
        counter = engine
        lastCountAt = CACurrentMediaTime()
        log.note("button \(delta > 0 ? "+" : "")\(delta): \(engine.rakahsDone)", at: seconds)
    }

    private var seconds: TimeInterval { CACurrentMediaTime() - startedAt }

    private func startSensors() {
        // The permission question may have taken a while: the clock for "nothing yet" starts here.
        startedAt = CACurrentMediaTime()
        lastSensorAt = startedAt
        lastCountAt = startedAt
        lastSavedAt = startedAt
        sensorsStarted = true
        if motion.isDeviceMotionAvailable {
            motion.deviceMotionUpdateInterval = 0.2
            motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
                guard let data else { return }
                // Face up: gravity points out of the back of the phone. Within about 35 degrees of
                // level, so a thick rug or a folded mat under it is still the floor.
                MainActor.assumeIsolated { self?.isFlat = data.gravity.z < -0.8 }
            }
        } else {
            isFlat = true
        }
        feed.onDepth = { [weak self] depth in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.take(depth: depth) }
            }
        }
        feed.onLight = { [weak self] light in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.take(light: light) }
            }
        }
        feed.onNote = { [weak self] text in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.log.note(text, at: self.seconds)
                }
            }
        }
        feed.start()
    }

    private func take(depth: FloorReading.Depth) {
        guard isRunning else { return }
        let now = CACurrentMediaTime()
        depthFrames += 1
        lastSensorAt = now
        lastDepthAt = now
        lastDepth = depth
        // The light that goes with it, if it is fresh.
        let light = lastLight.flatMap { now - $0.at < 1 ? $0.reading : nil }
        feedEngine(FloorReading(time: now, depth: depth, light: light))
    }

    private func take(light: FloorReading.Light) {
        guard isRunning else { return }
        let now = CACurrentMediaTime()
        lightFrames += 1
        lastSensorAt = now
        lastLight = (light, now)
        // With depth answering, the light rides along on its readings. Without, it is the reading.
        if let lastDepthAt, now - lastDepthAt < 0.5 { return }
        feedEngine(FloorReading(time: now, depth: nil, light: light))
    }

    private func feedEngine(_ reading: FloorReading) {
        let changed = engine.add(reading, flat: isFlat)
        if changed { lastCountAt = reading.time }
        if engine.basis != .none { hasSeen = true }
        let redraw = changed || engine.phase != counter.phase || engine.isCovered != counter.isCovered
            || engine.basis != counter.basis
        log.sample(at: reading.time - startedAt, reading: reading, flat: isFlat, counter: engine, force: redraw)
        if redraw { counter = engine }
    }

    /// Twice a second: is anything arriving, and can it tell?
    private func check() {
        guard isRunning else { return }
        let now = CACurrentMediaTime()

        // Left on the floor: nothing ends a prayer but Done, and the camera, its projector and a
        // screen held awake would otherwise run until the battery is flat. The count stays up, and a
        // tap still counts.
        if now - lastCountAt > (engine.isComplete ? Self.leftCompleteAfter : Self.leftRunningAfter) {
            log.note("left running: the camera and the screen are let go", at: seconds)
            letGo()
            if sensorsStarted {
                mode = .tapping(.notAnswering)
                log.saveInBackground()
            }
            return
        }
        guard sensorsStarted else { return }

        // The readings so far, kept every twenty seconds: an app closed mid-prayer leaves them.
        if now - lastSavedAt > 20, log.lines.count > 1 {
            lastSavedAt = now
            log.saveInBackground()
        }

        // It was answering and has stopped for three seconds: start it again, once per silence. (An
        // interruption ends by itself; a camera stopped by an error does not.)
        if depthFrames + lightFrames > 0, now - lastSensorAt > 3 {
            if restartedCameraAt == nil {
                restartedCameraAt = now
                log.note("camera silent for 3 s: starting it again", at: seconds)
                feed.start()
            }
        } else {
            restartedCameraAt = nil
        }

        // Nothing at all for a second: the rules that run on time (a quiet camera over a sujood, the
        // end of a group) still have to move, so the silence itself is fed as a reading.
        if now - lastSensorAt > 1 {
            feedEngine(FloorReading(time: now, depth: nil, light: nil))
        }

        // Depth has never answered, though the picture has for three seconds: set the camera up the
        // other way, once.
        if FloorCameraFeed.hasDepthCamera, depthFrames == 0, lightFrames > 0, !triedChosenFormat, now - startedAt > 3 {
            triedChosenFormat = true
            log.note("no depth after 3 s: choosing a format by hand", at: seconds)
            feed.tryChosenDepthFormat()
        }

        let sensed = depthFrames + lightFrames > 0
        if !sensed {
            // No picture and no depth four seconds in: the camera is not answering.
            if now - startedAt > 4, mode == .sensing {
                mode = .tapping(.notAnswering)
                log.note("camera silent: tapping", at: seconds)
            }
        } else if engine.basis == .none && engine.phase != .notFlat {
            // Readings, but nothing to judge by (no depth, and too dark for the light). Said after
            // five seconds when it has never been able to tell; after twenty once it has, because a
            // long sujood in a dark room, right on the lens, looks the same for a while, and the
            // screen must not start taking taps under a chest.
            let since = blindSince ?? now
            blindSince = since
            if now - since > (hasSeen ? 20 : 5), mode == .sensing {
                // Too dark to tell, or a camera that has stopped sending: say which.
                let silent = now - lastSensorAt > 5
                mode = .tapping(silent ? .notAnswering : .cannotSee)
                log.note(silent ? "camera stopped: tapping" : "cannot see: tapping", at: seconds)
            }
        } else {
            blindSince = nil
            if mode == .tapping(.notAnswering) || mode == .tapping(.cannotSee) {
                mode = .sensing
                log.note("sensing again", at: seconds)
            }
        }

        if showsReadout { readout = readoutLine(at: now) }
    }

    private func readoutLine(at now: TimeInterval) -> String {
        let elapsed = max(now - startedAt, 1)
        var parts = ["\(engine.basis.rawValue) \(Int((engine.coverShare * 100).rounded()))%"]
        if let depth = lastDepth, let lastDepthAt, now - lastDepthAt < 1 {
            parts.append(String(format: "near %.0f far %.0f at %.2f m", depth.near * 100, depth.far * 100, depth.nearMetres))
        } else {
            parts.append(depthFrames == 0 ? "no depth" : "depth quiet")
        }
        if let lastLight, now - lastLight.at < 1 {
            parts.append(String(format: "light %.1f%@", lastLight.reading.stops, lastLight.reading.isAtLimit ? " (limit)" : ""))
        } else {
            parts.append("no light")
        }
        parts.append(String(format: "%.0f + %.0f a second", Double(depthFrames) / elapsed, Double(lightFrames) / elapsed))
        parts.append(isFlat ? "flat" : "not flat")
        return parts.joined(separator: " · ")
    }

    #if DEBUG
    /// `-rakahCounterPreview N`: counting, with N sujood made, for screenshots on a simulator, which
    /// has no camera. `-rakahCounterShow light|silent|dark|waiting` shows one of the other states.
    func showPreview(sujood: Int) {
        mode = .sensing
        engine.preview(sujood: sujood)
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-rakahCounterShow"), arguments.indices.contains(index + 1) {
            switch arguments[index + 1] {
            case "light":
                engine = RakahFloorCounter(target: target)
                for step in 0..<20 {
                    engine.add(FloorReading(time: Double(step) * 0.1, depth: nil, light: .init(stops: -3, isAtLimit: false)), flat: true)
                }
            case "silent": mode = .tapping(.notAnswering)
            case "dark": mode = .tapping(.cannotSee)
            case "waiting": engine = RakahFloorCounter(target: target)
            default: break
            }
        }
        counter = engine
    }
    #endif
}

// MARK: - The resource

/// The Rakah Counter resource: how many rakahs, Start, and how it counts.
struct RakahCounterPhoneView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let settings = Settings.shared
    @ObservedObject private var adhanSettings = AdhanSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var prayerTracker = PrayerTracker.shared
    @ObservedObject private var systemSettings = SystemSettings.shared

    @AppStorage("rakahCounterTarget") private var target = 4
    @State private var isPraying = false
    @State private var lastCount: Int?
    @State private var previewSujood: Int? = RakahCounterPhoneView.previewArgument

    private static let targets = [2, 3, 4]
    private let hasDepthCamera = FloorCameraFeed.hasDepthCamera
    private let hasCamera = FloorCameraFeed.hasCamera
    /// The last prayer's readings are there to share (`RakahCounterLog`).
    @State private var hasReadings = false
    #if HAS_ADHAN
    /// The Prayer Tracker's slot for the prayer just counted, when the count and the time name one
    /// (RakahTrackerLink.swift): its three answers sit under LAST PRAYER.
    @State private var lastPrayer: RakahTrackerQuestion?
    /// Set as a prayer ends, spent as the counting screen closes: the question is asked once.
    @State private var owesQuestion = false
    /// "Did you pray Dhuhr?", up.
    @State private var asking: RakahTrackerQuestion?
    #endif
    /// The number was set to the prayer whose time it is, once (`matchCurrentPrayer`).
    @State private var matchedPrayer = false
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
        .islamPageBar(resource: "rakahCounter")
        .navigationTitle("Rakah Counter")
        .onAppear(perform: matchCurrentPrayer)
        .fullScreenCover(isPresented: $isPraying, onDismiss: askAboutLastPrayer) {
            RakahCounterPrayingView(target: target, previewSujood: previewSujood) { count, countedAt in
                lastCount = count
                hasReadings = FileManager.default.fileExists(atPath: RakahCounterLog.fileURL.path)
                noteLastPrayer(count: count, countedAt: countedAt)
                isPraying = false
            }
        }
        #if DEBUG
        .onAppear {
            // `-rakahCounterPreview N`: the counting screen with N sujood made, for screenshots.
            let arguments = ProcessInfo.processInfo.arguments
            // `-rakahCounterAutoStart`: Start pressed for you, so the real session runs on a simulator
            // (with `-rakahCounterAsIf depth` that is a camera that never answers).
            if arguments.contains("-rakahCounterAutoStart") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { isPraying = true }
                return
            }
            // `-rakahCounterFinished N`: a prayer of N rakahs has just ended, so LAST PRAYER and the
            // tracker's question show as they do after Done. The match is the real one, against now.
            if let index = arguments.firstIndex(of: "-rakahCounterFinished"), arguments.indices.contains(index + 1),
               let count = Int(arguments[index + 1]), lastCount == nil {
                lastCount = count
                noteLastPrayer(count: count, countedAt: Date())
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { askAboutLastPrayer() }
                return
            }
            guard previewSujood != nil else { return }
            target = 4
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { isPraying = true }
        }
        #endif
    }

    /// `-rakahCounterPreview N`, read once: the state holds it from the first frame. Set later, in
    /// onAppear, the cover was sometimes built from the nil before it, since nothing else in the body
    /// reads it, and the preview was skipped.
    private static var previewArgument: Int? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-rakahCounterPreview"), arguments.indices.contains(index + 1) {
            return Int(arguments[index + 1])
        }
        #endif
        return nil
    }

    private var list: some View {
        List {
            ResourceHeroSection(ResourceHero(
                eyebrow: String(localized: "COUNT YOUR RAKAHS"),
                systemImage: "figure.mind.and.body",
                headline: String(localized: "If one of you is unsure in his prayer and does not know whether he has prayed three or four, let him cast aside the doubt and build on what he is sure of."),
                source: String(localized: "Sahih Muslim 571"),
                message: heroMessage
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
                #if HAS_ADHAN
                // On the row Start was pressed on, so it is on screen when the counting screen closes
                // (a presentation on a row that is scrolled away never comes up).
                .rakahTrackerQuestion($asking)
                #endif
            } footer: {
                if hasCamera {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(String(localized: "Press Start, lay the phone down and stand at your place. A red glow at the edges means it is not ready yet; one green pulse and it is counting.").namingThisDevice)
                        // The check that costs five seconds instead of a prayer.
                        Text(String(localized: "Then hold your hand over the phone: the edges glow while it sees something over it.").namingThisDevice)
                    }
                }
            }

            if let lastCount {
                // Gray: it stands between gray sections (`SectionIconHeader.accentTitle`'s rule).
                Section {
                    lastPrayerRow(count: lastCount)
                    if hasReadings {
                        ShareLink(item: RakahCounterLog.fileURL) {
                            Label("Share the Readings", systemImage: "square.and.arrow.up")
                                .foregroundColor(settings.accentColor.color)
                        }
                    }
                } header: {
                    ResourceSectionHeader(String(localized: "LAST PRAYER"), icon: "clock.arrow.circlepath")
                } footer: {
                    if hasReadings {
                        Text("If the count was wrong, the readings show why: how near and how bright it was, second by second, in numbers. No picture. To see them live, touch and hold the rakʿah number while it counts.")
                    }
                }
            }

            Section(header: ResourceSectionHeader(String(localized: "HOW IT COUNTS"), icon: "info.circle")) {
                // The rows' size, not the header's: on the Section it shrank the header too.
                Group {
                    if hasCamera {
                        let place = Text(String(localized: "Put the phone where your chest comes down, between where your knees and your hands will be.").namingThisDevice)
                        // The words beside the mat, and under it at the largest text sizes.
                        Group {
                            if dynamicTypeSize.isAccessibilitySize {
                                VStack(alignment: .leading, spacing: 10) {
                                    PhoneOnMat()
                                    place.fixedSize(horizontal: false, vertical: true)
                                }
                            } else {
                                HStack(spacing: 16) {
                                    PhoneOnMat()
                                    place.fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                        VStack(alignment: .leading, spacing: 8) {
                            RakahChangeLine()
                            Text(String(localized: "A sujood counts when your body stays over the phone for about a second. The number changes as you rise from the second sujood.").namingThisDevice)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, 4)
                        Text("Sujūd close together are one rakʿah. If it sees only one of your two, the number moves on once you are standing again.")
                        Text("It shows when the tashahhud comes and when you are in the last rakah. Sujood as-sahw at the end adds nothing.")
                        Text(String(localized: "Lifting the phone pauses the count until you put it down again.").namingThisDevice)
                        if hasDepthCamera {
                            Text("Only distance and brightness are measured. No picture is saved or sent.")
                        } else {
                            Text("It counts by light, so the room must be lit. Only brightness is measured. No picture is saved or sent.")
                        }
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
                        Image(systemName: "arrow.up.forward")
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

    private var heroMessage: String {
        if hasDepthCamera {
            return String(localized: "Lay your phone face up on the floor where your chest comes down in sujood. Its Face ID camera measures how close you are, and every two sujood make one rakah. The screen stays dark and silent.").namingThisDevice
        }
        if hasCamera {
            return String(localized: "Lay your phone face up on the floor where your chest comes down in sujūd. Its camera notices the dark as you come down over it, and every two sujūd make one rakʿah. The screen stays dark and silent.").namingThisDevice
        }
        return String(localized: "This iPhone has no Face ID camera to notice your sujood, so the screen is a large, dark counter: tap anywhere on it after each rakah.").namingThisDevice
    }

    /// How many rakahs the last prayer came to. When the count and the time name a prayer the tracker
    /// records, its name leads the row and the tracker's own three answers follow, as they do
    /// inside a prayer's card on the Adhan tab: one row, so it reads as one thing about that prayer.
    @ViewBuilder
    private func lastPrayerRow(count: Int) -> some View {
        let rakahs = (count == 1 ? Text("1 rakah") : Text("\(count) rakahs")).foregroundColor(.secondary)
        #if HAS_ADHAN
        if let lastPrayer {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(lastPrayer.displayName)
                    Spacer(minLength: 8)
                    rakahs
                }
                PrayerMarkChooser(prayer: lastPrayer.prayer, day: lastPrayer.day)
            }
        } else {
            rakahs
        }
        #else
        rakahs
        #endif
    }

    /// A prayer just ended: which of the tracker's prayers it was, if the count and the time say.
    /// `countedAt` is when its first rakah was counted, which is nearer the takbir than Done is: a
    /// Dhuhr finished a minute into Asr's time is still Dhuhr.
    private func noteLastPrayer(count: Int, countedAt: Date) {
        #if HAS_ADHAN
        lastPrayer = settings.rakahTrackerQuestion(counted: count, at: countedAt)
        owesQuestion = true
        #endif
    }

    /// The counting screen has closed: ask, once, when the tracker has no answer for that prayer.
    /// Not of someone who put the tracker away by hand (its three answers still sit under LAST
    /// PRAYER); a tracker still waiting for its first mark asks (`raisesRakahTrackerQuestion`).
    private func askAboutLastPrayer() {
        #if HAS_ADHAN
        guard owesQuestion else { return }
        owesQuestion = false
        guard let lastPrayer, settings.raisesRakahTrackerQuestion(lastPrayer) else { return }
        asking = lastPrayer
        #endif
    }

    /// Opened during a fard prayer's time, the choice starts at that prayer's rakahs (Fajr 2,
    /// Maghrib 3, the rest 4), still one tap from any other.
    /// Once a visit: back from another tab or page it changed a number chosen by hand (2 when traveling)
    /// to the prayer's own again (2026-12-25).
    private func matchCurrentPrayer() {
        guard !matchedPrayer else { return }
        matchedPrayer = true
        // Asked afresh: the current prayer is moved on by the Adhan tab's own clock, which rests while another
        // tab is in front, so a prayer that came in while reading left the counter on the one before it
        // (Maghrib opened on Asr's four) (2026-12-26).
        settings.updateCurrentAndNextPrayer()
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
///
/// The edges are the counter saying what it sees: red while it cannot count yet, one green pulse when
/// it starts, and a soft glow in the accent colour for as long as something is over the phone. That
/// last one is new (2026-12-22): a hand held over the phone before the takbir shows it is working,
/// where the first version gave no sign until a whole prayer had gone by uncounted.
private struct RakahCounterPrayingView: View {
    @StateObject private var session: PhoneRakahCounterSession
    private let previewSujood: Int?
    private let onFinish: (Int, Date) -> Void
    private let accent = Settings.shared.accentColor.color
    /// When the first rakah was counted: the time the Prayer Tracker's question goes by
    /// (RakahTrackerLink.swift). Gone again if the count is taken back to none.
    @State private var firstCountedAt: Date?

    /// One green pulse at the edges when counting starts.
    @State private var pulse = false
    @Environment(\.dynamicTypeSize) private var typeSize

    init(target: Int, previewSujood: Int?, onFinish: @escaping (Int, Date) -> Void) {
        _session = StateObject(wrappedValue: PhoneRakahCounterSession(target: target))
        self.previewSujood = previewSujood
        self.onFinish = onFinish
    }

    private var counter: RakahFloorCounter { session.counter }
    private var isManual: Bool { session.mode != .sensing }
    private var isWaiting: Bool { !isManual && counter.phase != .counting }
    /// Counting, and something is over the phone.
    private var seesCover: Bool { !isManual && counter.phase == .counting && counter.isCovered }

    private var edgeGlow: Color {
        if pulse { return Color.green.opacity(0.7) }
        if isWaiting { return Color.red.opacity(0.45) }
        return seesCover ? accent.opacity(0.55) : .clear
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            // Red while it cannot count yet, one green pulse when it starts, the accent while it
            // sees something over it.
            Rectangle()
                .strokeBorder(edgeGlow, lineWidth: 16)
                .blur(radius: 20)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .animation(.easeInOut(duration: 0.6), value: isWaiting)
                .animation(.easeInOut(duration: 0.5), value: pulse)
                .animation(.easeInOut(duration: 0.25), value: seesCover)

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
            // When the camera cannot count, the whole screen is the counter.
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
        .onChange(of: counter.rakahsDone) { done in
            if done == 0 {
                firstCountedAt = nil
            } else if firstCountedAt == nil {
                firstCountedAt = Date()
            }
        }
    }

    /// Room for a number of lines whatever the words are, so the rakah number holds still when a
    /// line appears, grows or goes. (A clear colour as the empty line grew to fill, took a third
    /// of the spare height, and the number sat low and jumped.) At the accessibility text sizes
    /// the room is one line: there the words need the height more than the number needs to hold.
    private func room<Words: View>(lines: Int, @ViewBuilder for words: () -> Words) -> some View {
        ZStack(alignment: .top) {
            Text(verbatim: Array(repeating: " ", count: typeSize.isAccessibilitySize ? 1 : lines).joined(separator: "\n"))
                .hidden()
                .accessibilityHidden(true)
            words()
        }
    }

    private var topLine: some View {
        room(lines: 2) {
            switch session.mode {
            case .sensing:
                if let readout = session.readout {
                    // The live numbers, asked for with a long press on the rakah number.
                    Text(verbatim: readout)
                } else if counter.basis == .light && counter.phase == .counting {
                    Text("Counting by light")
                }
            case .tapping(.noCamera):
                Text("Tap anywhere after each rakah")
            case .tapping(.denied):
                Text("Camera access is off, so tap anywhere after each rakah. You can allow it in Settings.")
            case .tapping(.notAnswering):
                Text("The camera is not answering, so tap anywhere after each rakʿah.")
            case .tapping(.cannotSee):
                Text("It is too dark here to see you, so tap anywhere after each rakʿah.")
            }
        }
        .font(.footnote)
        // Dim like the rest while it counts. A line that says it cannot count must be readable:
        // white at 0.6 on black is about 6 to 1, where 0.4 was under the 4.5 small text needs.
        .foregroundColor(.white.opacity(isManual ? 0.6 : 0.4))
        .multilineTextAlignment(.center)
        .padding(.horizontal, 32)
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
        .accessibilityValue(seesCover ? Text(String(localized: "Something is over the phone").namingThisDevice) : Text(verbatim: ""))
        // What the sensors read right now, as one small line at the top: for the day it counts wrong.
        .onLongPressGesture(minimumDuration: 1) {
            Settings.shared.hapticFeedback()
            session.showsReadout.toggle()
        }
    }

    /// A dot for each sujood of the rakah: the doubt "was that one sujood or two?" answered.
    /// Counting by taps has none to show, but their room stays, so the number does not move
    /// when the screen changes to taps in the middle of a prayer.
    private var sujoodDots: some View {
        HStack(spacing: 14) {
            ForEach(0..<2, id: \.self) { index in
                Circle()
                    .fill(index < counter.sujoodInRakah ? accent.opacity(0.6) : Color.white.opacity(0.12))
                    .frame(width: 12, height: 12)
            }
        }
        .opacity(isManual ? 0 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(counter.sujoodInRakah == 1 ? Text("1 sujood made") : Text("\(counter.sujoodInRakah) sujood made"))
        .accessibilityHidden(isManual)
    }

    private var caption: some View {
        room(lines: 3) { captionText }
            .font(.title3.weight(.medium))
            .foregroundColor(.white.opacity(0.45))
            .multilineTextAlignment(.center)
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
        // The green pulse is easy to miss while standing up: until the first sujood, say it in a word.
        if counter.rakahsDone == 0 && counter.sujoodInRakah == 0 && !counter.isCovered { return Text("Counting") }
        return Text(verbatim: " ")
    }

    private var controls: some View {
        HStack(spacing: 28) {
            roundButton(systemImage: "minus", label: Text("One rakah fewer")) { session.adjust(by: -1) }
            Button {
                Settings.shared.hapticFeedback()
                session.stop()
                onFinish(counter.rakahsDone, firstCountedAt ?? Date())
            } label: {
                Text("Done")
                    .font(.headline)
                    .foregroundColor(counter.isComplete ? .black : .white.opacity(0.6))
                    .padding(.horizontal, 30)
                    .frame(height: 50)
                    .background(ChipShape(.headline).fill(counter.isComplete ? accent.opacity(0.8) : Color.white.opacity(0.1)))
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

#if HAS_ADHAN
private extension View {
    /// "Did you pray Dhuhr?" after a counted prayer: the question, the answers and the line under
    /// them are the ones a tapped prayer notification asks with (AppDelegate), so the two never read
    /// differently. Yes is "on time" while the prayer's time runs; past it (Isha after the middle of
    /// the night) the reader says which.
    func rakahTrackerQuestion(_ asking: Binding<RakahTrackerQuestion?>) -> some View {
        confirmationDialog(
            asking.wrappedValue.map { String(localized: "Did you pray \($0.displayName)?") } ?? "",
            isPresented: Binding(get: { asking.wrappedValue != nil }, set: { if !$0 { asking.wrappedValue = nil } }),
            titleVisibility: .visible,
            presenting: asking.wrappedValue
        ) { question in
            let record: @MainActor (PrayerMark) -> Void = { mark in
                Settings.shared.hapticFeedback()
                Settings.shared.recordTrackerMark(mark, for: question.prayerName, on: question.day)
            }
            if question.offersLate {
                Button("Yes, on time") { record(.onTime) }
                Button("Yes, but late") { record(.late) }
            } else {
                Button("Yes, I prayed it") { record(.onTime) }
            }
            Button("Dismiss", role: .cancel) {}
        } message: { _ in
            if Settings.shared.naggingMode {
                Text("Answering yes marks it in the prayer tracker and stops the remaining reminders.")
            } else {
                Text("Answering yes marks it in the prayer tracker.")
            }
        }
    }
}
#endif
#endif
