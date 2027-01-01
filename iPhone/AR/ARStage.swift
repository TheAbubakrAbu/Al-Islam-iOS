// The stage every AR view stands on: it owns the camera (or the drawn world that stands in for it), finds
// north, keeps one anchor on the eye for the sky and one on the floor under the feet, and pins each label
// to its place on the screen.
//
// Two worlds:
//  - `camera`: ARKit behind the scene. Its world starts wherever the phone pointed, and `ARNorthFinder`
//    turns the anchors onto true north from the motion sensors, reading after reading.
//  - `drawn`: no camera. A painted sky and ground stand in, and the eye is turned by the phone's own motion,
//    or by a finger where there are no motion sensors (the simulator). It is what someone gets who has said
//    no to the camera, and it is how all of this was checked: the simulator has no camera to give.
//
// The scenes themselves know nothing of this file (they are plain SceneKit, ARSkyScene.swift and the rest).
// A driver (ARExperiences.swift) puts a scene on the stage and is told about every frame.
#if os(iOS)
import UIKit
import SceneKit
import ARKit
import CoreMotion
import CoreLocation
import AVFoundation
import os

/// Whether the AR views are offered on this device.
enum ARAvailability {
    /// The camera can place things in the room: every iPhone and iPad the app runs on, not a Mac.
    static var cameraWorks: Bool {
        ARWorldTrackingConfiguration.isSupported && !ProcessInfo.processInfo.isiOSAppOnMac
    }

    /// The views that are about where things ARE (the Qiblah, the sky) are offered only where the phone can
    /// tell which way it is pointing. Apple's guidance is to leave a door off an unsupported device rather
    /// than show an error behind it. The simulator keeps them, turned by a finger, so they can be checked.
    static var offersLiveViews: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return cameraWorks
        #endif
    }
}

/// How the phone is held, in the north frame, for whoever wants to guide the person.
struct ARPose {
    /// The line of sight.
    var forward: simd_float3
    /// The top of the screen.
    var up: simd_float3
    /// The compass bearing the phone points along: the line of sight, or, when that is nearly straight down
    /// or up, the way the top of the phone points.
    var heading: Double
    /// How far the line of sight is above the horizon, in degrees.
    var altitude: Double
    /// The eye, in the stage's own world.
    var eye: simd_float3
    /// The turn about the vertical that carries the north frame onto the stage's world.
    var yaw: Float
    /// Whether north is known. Without it the yaw is nothing, and so is the heading and whatever else is
    /// measured against north: nothing may be claimed from them.
    var hasNorth = true
    /// Whether the eye's place can be drawn on: the camera knows the room. Always so in the drawn world.
    var roomIsKnown = true
    /// The pose is the camera's, in the room, not the drawn world's eye.
    var isCamera = false

    static func make(forward: simd_float3, up: simd_float3, eye: simd_float3, yaw: Float, hasNorth: Bool = true,
                     roomIsKnown: Bool = true, isCamera: Bool = false) -> ARPose {
        let f = simd_normalize(forward), u = simd_normalize(up)
        let sight = ARMath.bearing(of: simd_double3(Double(f.x), Double(f.y), Double(f.z)))
        var heading = sight.azimuth
        if abs(f.y) > 0.82 {
            // Looking at the floor, the top of the phone points ahead; looking at the sky, behind.
            let ahead = f.y < 0 ? u : -u
            heading = ARMath.bearing(of: simd_double3(Double(ahead.x), 0, Double(ahead.z))).azimuth
        }
        return ARPose(forward: f, up: u, heading: heading, altitude: sight.altitude, eye: eye, yaw: yaw,
                      hasNorth: hasNorth, roomIsKnown: roomIsKnown, isCamera: isCamera)
    }
}

/// What a label says. The stage draws it; the driver decides the words.
struct ARLabel: Equatable {
    var title: String
    var subtitle: String? = nil
    /// An SF Symbol before the title.
    var symbol: String? = nil
    var tint: UIColor = .white
    /// Small and plain (a compass letter) rather than a capsule.
    var isPlain = false
    /// Whether a tap on it means something.
    var isTappable = false
}

protocol ARStageDriver: AnyObject {
    /// Every frame, on the render thread, after the anchors are placed.
    func stage(_ stage: ARStage, frame pose: ARPose, at time: TimeInterval)
    /// The places that carry labels. Read on the render thread.
    var marks: [ARMark] { get }
}

final class ARStage: NSObject, ARSCNViewDelegate, ARSessionDelegate, ARCoachingOverlayViewDelegate,
                     CLLocationManagerDelegate, UIGestureRecognizerDelegate {
    enum World: Equatable {
        case camera
        case drawn
    }

    /// Why the camera is not behind the scene, when it could have been.
    enum CameraTrouble: Equatable {
        case denied
        /// Turned off by Screen Time or a profile: nothing the person can change in Settings.
        case restricted
        case failed
    }

    /// What the camera needs from the person right now, in their words.
    enum Advice: Equatable {
        case moveSlower
        case moreLight
        case lookAround
        /// Something else has the camera for now (a call, another app beside this one).
        case paused
    }

    // MARK: What a driver builds on

    let scene = SCNScene()
    /// Centred on the eye and turned to the north frame: the sky hangs here.
    let skyAnchor = SCNNode()
    /// On the floor under the eye and turned to the north frame: the Qiblah's line starts here.
    let floorAnchor = SCNNode()
    /// The height of the floor in the stage's world.
    private(set) var floorY: Float = -1.45
    private(set) var world: World
    weak var driver: ARStageDriver?

    // MARK: What the screen is told (all on the main thread)

    var onPose: ((ARPose) -> Void)?
    var onWorld: ((World, CameraTrouble?) -> Void)?
    var onAdvice: ((Advice?) -> Void)?
    /// The compass's own estimate of how far off it may be, in degrees; nil when it has none.
    var onAccuracy: ((Double?) -> Void)?
    var onNorth: ((Bool) -> Void)?
    var onTap: ((CGPoint) -> Void)?
    var onLabelTap: ((String) -> Void)?
    var onPinch: ((CGFloat, UIGestureRecognizer.State) -> Void)?
    var onTwist: ((CGFloat, UIGestureRecognizer.State) -> Void)?
    /// A horizontal surface was found under this point of the screen (camera world only).
    var onSurface: (() -> Void)?
    /// The camera's world has been thrown away and begun again (a new session, Start Over, the app coming
    /// back): whatever was put down in the old one is no longer where it was.
    var onWorldReset: (() -> Void)?
    /// The system's "move your iPhone" coaching is up, or has gone.
    var onCoaching: ((Bool) -> Void)?
    /// Whether labels wait for north. False for a thing that stands in the room whichever way north is.
    var needsNorth = true

    /// What stands behind the scene in the drawn world, where no painted sky covers it. The camera leaves
    /// its own picture there, so this is put back every time the drawn world takes over.
    var drawnBackground: Any = UIColor.black {
        didSet { if world == .drawn { scene.background.contents = drawnBackground } }
    }

    let view = ARStageHost()
    private(set) var sceneView: SCNView
    private var arView: ARSCNView? { sceneView as? ARSCNView }
    private let labelLayer = ARLabelLayer()
    private let eye = SCNNode()
    private var coaching: ARCoachingOverlayView?

    // North.
    private var finder = ARNorthFinder()
    private let motion = CMMotionManager()
    private let motionQueue: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "ar.motion"
        queue.maxConcurrentOperationCount = 1
        return queue
    }()
    /// What the main thread, the motion queue and the render thread all touch. Everything else about north
    /// and the floor (`finder`, `planes`, `floorTarget`, `surfaceAnnounced`) is the render thread's alone:
    /// the main thread asks for them to be emptied through `needsReset` and never empties them itself.
    private struct Shared {
        var attitude: ARDeviceAttitude?
        var turning = 0.0
        /// How many readings have come since the sensors were last started.
        var samples = 0
        /// Set by a sighting of the sun or the moon: exact, and kept until the camera's world changes.
        var sightedYaw: Double?
        /// The finder's latest answer, for the main thread to check a sighting against.
        var foundYaw: Double?
        var needsReset = false
        var isInterrupted = false
    }
    private let shared = OSAllocatedUnfairLock(uncheckedState: Shared())
    private let headingManager = CLLocationManager()
    /// North is the compass's own (magnetic) north, because true north needs to know where the phone is and
    /// that was not allowed: off by the local declination, which passes ten degrees in places.
    private(set) var usesMagneticNorth = false
    /// Whether the phone may say where it is. When it may and north is still the compass's own, true north
    /// was asked for and did not come in time.
    private(set) var isLocated = true
    private var motionAttempt = 0

    // The drawn world's eye.
    private var lookAzimuth = 0.0
    private var lookAltitude = 0.0
    private var hasMotion = false
    private var interface: UIInterfaceOrientation = .portrait

    // The floor (the render thread's).
    private var floorTarget: Float?
    private var planes: [UUID: (y: Float, isFloor: Bool)] = [:]
    private var surfaceAnnounced = false
    /// A new world was asked for and has not been seen yet (the render thread's).
    private var awaitsFreshWorld = false
    private var resetTime: TimeInterval = 0
    /// When the picture that stood as the new world was asked for was taken: the old world's last.
    private var staleFrameStamp: TimeInterval?

    private var isRunning = false
    private var hadNorth = false
    private var lastPosePublished: TimeInterval = 0
    private var labelUpdatePending = false
    private var wantsPlanes: Bool
    private let needsSurface: Bool
    private var orbits = false

    /// - Parameters:
    ///   - prefersCamera: false asks for the drawn world even where the camera works.
    ///   - wantsPlanes: whether real surfaces are looked for (the floor, a table).
    ///   - needsSurface: whether nothing can begin until one is found, so the person is coached to find one.
    init(prefersCamera: Bool = true, wantsPlanes: Bool = false, needsSurface: Bool = false) {
        self.wantsPlanes = wantsPlanes
        self.needsSurface = needsSurface
        let arguments = ProcessInfo.processInfo.arguments
        let camera = prefersCamera && ARAvailability.cameraWorks && !arguments.contains("-arDrawn")
        world = camera ? .camera : .drawn
        sceneView = camera ? ARSCNView(frame: .zero) : SCNView(frame: .zero)
        super.init()

        #if DEBUG
        // `-arLook 58,-12` points the drawn world's eye for a picture.
        if let i = arguments.firstIndex(of: "-arLook"), arguments.indices.contains(i + 1) {
            let parts = arguments[i + 1].split(separator: ",").compactMap { Double($0) }
            if parts.count == 2 { lookAzimuth = parts[0]; lookAltitude = parts[1] }
        }
        #endif

        scene.rootNode.addChildNode(skyAnchor)
        scene.rootNode.addChildNode(floorAnchor)
        let camNode = SCNCamera()
        camNode.zNear = 0.05
        camNode.zFar = 3_000
        camNode.fieldOfView = 63
        eye.camera = camNode
        scene.rootNode.addChildNode(eye)
        scene.rootNode.addChildNode(KaabaModel.studioLights())
        scene.lightingEnvironment.contents = KaabaModel.studioEnvironment()

        view.stage = self
        view.clipsToBounds = true       // the scene may reach past an edge (`frameScene`)
        install(sceneView)
        labelLayer.onTap = { [weak self] id in self?.onLabelTap?(id) }
        view.addSubview(labelLayer)

        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
        tap.delegate = self
        view.addGestureRecognizer(tap)
        let pan = UIPanGestureRecognizer(target: self, action: #selector(panned(_:)))
        pan.delegate = self
        pan.maximumNumberOfTouches = 1
        view.addGestureRecognizer(pan)
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(pinched(_:)))
        pinch.delegate = self
        view.addGestureRecognizer(pinch)
        let twist = UIRotationGestureRecognizer(target: self, action: #selector(twisted(_:)))
        twist.delegate = self
        view.addGestureRecognizer(twist)

        headingManager.delegate = self
        headingManager.headingFilter = 2
    }

    private func install(_ new: SCNView) {
        // The old view stops calling back before it goes, so its render thread does not meet a stage that is
        // halfway between two worlds.
        sceneView.delegate = nil
        sceneView.isPlaying = false
        sceneView.removeFromSuperview()
        sceneView = new
        new.scene = scene
        new.delegate = self
        new.backgroundColor = .black
        new.autoenablesDefaultLighting = false
        new.preferredFramesPerSecond = 60
        new.rendersContinuously = true
        new.isPlaying = true
        new.isUserInteractionEnabled = false
        if let ar = new as? ARSCNView {
            ar.session.delegate = self
            // The room's light is read each frame and applied by hand. Left to itself the view adds a light
            // of its own to the scene, which is shared with the drawn world, and never takes it away.
            ar.automaticallyUpdatesLighting = false
            ar.antialiasingMode = .multisampling2X
        } else {
            new.antialiasingMode = .multisampling4X
            new.pointOfView = eye
        }
        new.frame = view.bounds
        new.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.insertSubview(new, at: 0)
    }

    // MARK: Starting and stopping

    func start() {
        guard !isRunning else { return }
        isRunning = true
        sceneView.delegate = self
        sceneView.isPlaying = true
        startSensors()
        ScreenWakeLock.shared.acquire()
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(wentToBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)
        center.addObserver(self, selector: #selector(cameToForeground), name: UIApplication.willEnterForegroundNotification, object: nil)
        guard world == .camera else {
            onWorld?(.drawn, nil)
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            // The session begins again from nothing, so whatever a run before this one left put down, or
            // sighted, belongs to a world that is gone.
            forgetWorld()
            runSession(reset: true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self, self.isRunning else { return }
                    if granted {
                        self.forgetWorld()
                        self.runSession(reset: true)
                    } else {
                        self.fallBack(.denied)
                    }
                }
            }
        case .restricted:
            fallBack(.restricted)
        default:
            fallBack(.denied)
        }
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        arView?.session.pause()
        stopSensors()
        ScreenWakeLock.shared.release()
        let center = NotificationCenter.default
        center.removeObserver(self, name: UIApplication.didEnterBackgroundNotification, object: nil)
        center.removeObserver(self, name: UIApplication.willEnterForegroundNotification, object: nil)
        // Nothing more is drawn, so the render thread lets go of the stage before the screen does.
        sceneView.isPlaying = false
        sceneView.delegate = nil
        // The render thread and the motion queue each hold the stage, and the render thread its driver, for
        // the length of one call. Whoever lets go last frees the views, and that has to be the main thread:
        // so it holds on a moment longer than they can.
        let driver = driver
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [self] in
            withExtendedLifetime((self, driver)) {}
        }
    }

    private func startSensors() {
        startMotion()
        if CLLocationManager.headingAvailable() { headingManager.startUpdatingHeading() }
    }

    private func stopSensors() {
        motionAttempt += 1
        motion.stopDeviceMotionUpdates()
        headingManager.stopUpdatingHeading()
    }

    // The app plays the Quran in the background, so it is not suspended there: the sensors are stopped by
    // hand, and started again when the app comes back.
    @objc private func wentToBackground() {
        guard isRunning else { return }
        stopSensors()
    }

    @objc private func cameToForeground() {
        guard isRunning else { return }
        startSensors()
    }

    /// Starts again from nothing: for when the room has been lost, or things are plainly in the wrong place.
    func restart() {
        guard isRunning else { return }
        forgetWorld()
        if world == .camera { runSession(reset: true) }
    }

    /// The camera's world is about to be another one, and nothing learned in the old one may outlive it: a
    /// sighting, north, the floor, the surfaces. The render thread owns the last three, so it is asked to
    /// empty them.
    private func forgetWorld() {
        shared.withLockUnchecked {
            $0.sightedYaw = nil
            $0.foundYaw = nil
            $0.needsReset = true
            $0.isInterrupted = false
        }
        onWorldReset?()
    }

    /// Goes between the camera and the drawn world, where both are possible.
    func setWorld(_ wanted: World) {
        guard wanted != world, wanted == .drawn || ARAvailability.cameraWorks else { return }
        forgetWorld()
        if wanted == .drawn {
            arView?.session.pause()
            removeCoaching()
            world = .drawn
            install(SCNView(frame: view.bounds))
            scene.background.contents = drawnBackground
            if orbits { applyOrbit() }
            onWorld?(.drawn, nil)
        } else {
            world = .camera
            sceneView.allowsCameraControl = false
            labelLayer.letsTouchesThrough = false
            // The camera's own picture goes behind the scene; the drawn world's must not be left in its way.
            scene.background.contents = nil
            install(ARSCNView(frame: view.bounds))
            if isRunning { stop(); start() }
        }
    }

    private func runSession(reset: Bool) {
        guard let arView else { return }
        let configuration = ARWorldTrackingConfiguration()
        // Gravity only. ARKit can set its world to the compass itself, but it does so once and then jumps
        // when the compass changes its mind; the north finder averages instead.
        configuration.worldAlignment = .gravity
        configuration.planeDetection = wantsPlanes ? [.horizontal] : []
        configuration.isLightEstimationEnabled = true
        if reset { shared.withLockUnchecked { $0.needsReset = true } }
        arView.session.run(configuration, options: reset ? [.resetTracking, .removeExistingAnchors] : [])
        if coaching == nil {
            let overlay = ARCoachingOverlayView()
            overlay.session = arView.session
            overlay.delegate = self
            // The Qiblah's line has a floor to lie on before any real one is found, so it waits only for the
            // camera to know the room; a thing stood on a table waits for the table.
            overlay.goal = needsSurface ? .horizontalPlane : .tracking
            overlay.activatesAutomatically = true
            overlay.frame = view.bounds
            overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.insertSubview(overlay, belowSubview: labelLayer)
            coaching = overlay
        }
        onWorld?(.camera, nil)
    }

    private func removeCoaching() {
        guard coaching != nil else { return }
        coaching?.removeFromSuperview()
        coaching = nil
        onCoaching?(false)
    }

    func coachingOverlayViewWillActivate(_ coachingOverlayView: ARCoachingOverlayView) {
        onCoaching?(true)
    }

    func coachingOverlayViewDidDeactivate(_ coachingOverlayView: ARCoachingOverlayView) {
        onCoaching?(false)
    }

    private func fallBack(_ trouble: CameraTrouble) {
        forgetWorld()
        arView?.session.pause()
        removeCoaching()
        world = .drawn
        install(SCNView(frame: view.bounds))
        scene.background.contents = drawnBackground
        if orbits { applyOrbit() }
        onWorld?(.drawn, trouble)
    }

    /// - Parameter magnetic: true to settle for the compass's own north (true north did not come).
    private func startMotion(magnetic: Bool = false) {
        guard motion.isDeviceMotionAvailable else { hasMotion = false; return }
        // True north needs to know where on Earth the phone is; without that, the compass's own north.
        let located: Bool = {
            switch headingManager.authorizationStatus {
            case .authorizedAlways, .authorizedWhenInUse: return true
            default: return false
            }
        }()
        isLocated = located
        let frames = CMMotionManager.availableAttitudeReferenceFrames()
        let wantsTrue = located && !magnetic && frames.contains(.xTrueNorthZVertical)
        let frame: CMAttitudeReferenceFrame = wantsTrue ? .xTrueNorthZVertical : .xMagneticNorthZVertical
        guard frames.contains(frame) else { hasMotion = false; return }
        hasMotion = true
        usesMagneticNorth = !wantsTrue
        motionAttempt += 1
        let attempt = motionAttempt
        shared.withLockUnchecked { $0.samples = 0 }
        motion.deviceMotionUpdateInterval = 1.0 / 60
        motion.startDeviceMotionUpdates(using: frame, to: motionQueue) { [weak self] sample, _ in
            guard let self, let sample else { return }
            let m = sample.attitude.rotationMatrix
            let attitude = ARDeviceAttitude(row1: simd_double3(m.m11, m.m12, m.m13), row2: simd_double3(m.m21, m.m22, m.m23),
                                            row3: simd_double3(m.m31, m.m32, m.m33),
                                            gravity: simd_double3(sample.gravity.x, sample.gravity.y, sample.gravity.z))
            let rate = sample.rotationRate
            let speed = (rate.x * rate.x + rate.y * rate.y + rate.z * rate.z).squareRoot()
            self.shared.withLockUnchecked {
                $0.attitude = attitude
                $0.turning = speed
                $0.samples += 1
            }
        }
        // True north can be refused (the phone has no fix on where it is yet), and then no reading ever
        // comes. Three seconds without one: settle for the compass's north, and after that for a finger.
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            guard let self, self.isRunning, attempt == self.motionAttempt,
                  self.shared.withLockUnchecked({ $0.samples == 0 }) else { return }
            self.motion.stopDeviceMotionUpdates()
            if wantsTrue { self.startMotion(magnetic: true) } else { self.hasMotion = false }
        }
    }

    // MARK: The object on a turntable

    /// Turns the drawn world into a turntable round `target`: a finger turns the view, a pinch moves closer.
    /// - Parameter halfWidth: how far to either side of the target the thing reaches, in metres, so that a
    ///   tall, narrow screen stands far enough back to fit it across.
    func orbit(target: simd_float3, distance: Float, azimuth: Float, altitude: Float, halfWidth: Float) {
        orbits = true
        orbitTarget = target
        orbitStart = (distance, azimuth, altitude)
        orbitHalfWidth = halfWidth
        if world == .drawn { applyOrbit() }
    }

    private var orbitTarget = simd_float3(0, 0, 0)
    private var orbitStart: (distance: Float, azimuth: Float, altitude: Float) = (40, 60, 15)
    private var orbitHalfWidth: Float = 10
    /// The size of screen the turntable's eye was last set for.
    private var orbitFramedSize = CGSize.zero

    /// Whether a screen of this size has the card at its side, not across its foot.
    static func isWide(_ size: CGSize) -> Bool { size.width > size.height * 1.1 }
    /// How wide the card is on such a screen, and how much it takes with the margin outside it.
    static let sideCard: CGFloat = 350
    private static let sideRoom = sideCard + 16

    /// How much of the screen's width the card leaves clear: 301 points on the smallest phone, held sideways. A window
    /// too narrow for both gives the model two fifths.
    static func clearWidth(_ size: CGSize) -> CGFloat {
        isWide(size) ? max(size.width - sideRoom, size.width * 0.4) : size.width
    }

    /// Whether the card's side is the right one: the app's own direction, which may not be the phone's.
    var readsRightToLeft = false {
        didSet { if readsRightToLeft != oldValue, orbits, world == .drawn, view.bounds.width > 0 { frameScene() } }
    }

    /// The drawn scene reaches past the screen's far edge by as much as the card takes, so that its middle, where
    /// the model is and what a finger turns it about, is the middle of what is clear. Until 2026-12-29 a phone held
    /// sideways had Makkah behind the card.
    private func frameScene() {
        let size = view.bounds.size, past = size.width - Self.clearWidth(size)
        sceneView.frame = CGRect(x: readsRightToLeft ? -past : 0, y: 0, width: size.width + past, height: size.height)
    }

    /// Where the turntable's eye rests for a screen of `size`: the distance, and the point it looks at.
    /// A tall screen is narrow, so the eye stands back until the thing fits across, and looks a little
    /// under it, which lifts it into the part of the screen the card leaves clear. On a wide one it stands
    /// back until the thing fits beside the card, with a fifth of that to spare.
    static func orbitRest(size: CGSize, target: simd_float3, distance: Float, halfWidth: Float, fieldOfView: Float = 42)
        -> (distance: Float, target: simd_float3) {
        let half = tan(fieldOfView / 2 * .pi / 180)
        if size.height > 0, isWide(size) {
            return (max(distance, halfWidth / (half * Float(clearWidth(size) * 0.8 / size.height))), target)
        }
        guard size.width > 0, size.height > size.width else { return (distance, target) }
        let fitted = max(distance, halfWidth / (half * Float(size.width / size.height)))
        var lowered = target
        // A tenth of the screen's height: from the screen's middle to the middle of what the card leaves.
        lowered.y -= 0.10 * 2 * fitted * half
        return (fitted, lowered)
    }

    private func applyOrbit() {
        orbitFramedSize = view.bounds.size
        frameScene()
        if let near = orbitNear {
            // A place of the model is being looked at from near: the new shape of screen keeps it.
            let frame = Self.orbitNear(size: view.bounds.size, point: near.point, reach: near.reach, rise: near.rise)
            aimOrbit(at: frame.target, from: near.direction, distance: frame.distance)
            return
        }
        let a = orbitStart.azimuth * .pi / 180, h = orbitStart.altitude * .pi / 180
        let rest = Self.orbitRest(size: view.bounds.size, target: orbitTarget, distance: orbitStart.distance, halfWidth: orbitHalfWidth)
        aimOrbit(at: rest.target, from: simd_float3(cos(h) * sin(a), sin(h), cos(h) * cos(a)), distance: rest.distance)
    }

    /// Stands the turntable's eye `distance` from `target` along `direction`, looking at it, and makes the
    /// target the point a finger turns the view about.
    private func aimOrbit(at orbitTarget: simd_float3, from direction: simd_float3, distance: Float) {
        eye.simdPosition = orbitTarget + distance * direction
        eye.simdLook(at: orbitTarget, up: simd_float3(0, 1, 0), localFront: simd_float3(0, 0, -1))
        eye.camera?.fieldOfView = 42
        sceneView.pointOfView = eye
        sceneView.allowsCameraControl = true
        sceneView.isUserInteractionEnabled = true
        labelLayer.letsTouchesThrough = true
        let controller = sceneView.defaultCameraController
        controller.interactionMode = .orbitTurntable
        controller.target = SCNVector3(orbitTarget)
        controller.minimumVerticalAngle = 2
        controller.maximumVerticalAngle = 85
        controller.inertiaEnabled = true
        sceneView.cameraControlConfiguration.allowsTranslation = false
    }

    /// Puts the turntable's eye back where it began.
    func resetOrbit() {
        guard orbits, world == .drawn else { return }
        orbitNear = nil
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0.45
        sceneView.defaultCameraController.stopInertia()
        applyOrbit()
        SCNTransaction.commit()
    }

    // MARK: Going in on one place of a wide model

    /// The place being looked at from near, how far to either side of it and above and below it the view
    /// reaches, and the side the eye went in from. Nil while the whole model is in view.
    private var orbitNear: (point: simd_float3, reach: Float, rise: Float, direction: simd_float3)?

    /// Whether the turntable has gone in on one place.
    var orbitIsNear: Bool { orbitNear != nil }

    /// How far off the eye stands to see `reach` to either side of `point` and `rise` above and below it,
    /// and the point it looks at: on a tall screen a little under the place, which lifts it clear of the
    /// card, as `orbitRest` does.
    static func orbitNear(size: CGSize, point: simd_float3, reach: Float, rise: Float, fieldOfView: Float = 42)
        -> (distance: Float, target: simd_float3) {
        let half = tan(fieldOfView / 2 * .pi / 180)
        guard size.width > 0, size.height > 0 else { return (max(reach, rise) / half, point) }
        let shape = Float(clearWidth(size) / size.height)
        let distance = max(reach / (half * shape), rise / half)
        var lowered = point
        if size.width < size.height { lowered.y -= 0.10 * 2 * distance * half }
        return (distance, lowered)
    }

    /// Where the turntable's eye is now, from the point it turns about. A finger that has turned the view
    /// has moved SceneKit's own eye, which is a copy of ours. Until the first frame is drawn SceneKit has
    /// nothing to present and answers with the origin, which would send the eye in from a side nobody was on;
    /// what it was set to is the answer then.
    private var orbitSight: simd_float3 {
        let node = sceneView.pointOfView ?? eye
        let shown = node.presentation.simdWorldPosition
        let from = shown == simd_float3(0, 0, 0) ? node.simdWorldPosition : shown
        return from - simd_float3(sceneView.defaultCameraController.target)
    }

    /// Moves the turntable's eye in on one place of the model, from the side it is already on, and makes that
    /// place the one a finger turns the view about. A mosque's enclosure is hundreds of metres across, so on
    /// a phone a building in it is a few millimetres wide until the eye goes to it.
    /// - Parameters:
    ///   - point: the middle of the place, in the stage's world.
    ///   - reach: how far to either side of it should be in view.
    ///   - rise: how far above and below it.
    func nearOrbit(on point: simd_float3, reach: Float, rise: Float) {
        guard orbits, world == .drawn else { return }
        sceneView.defaultCameraController.stopInertia()
        // The side the eye is on now, no lower than clears the roofs round a place and no higher than
        // still shows its walls.
        let now = orbitSight
        let length = simd_length(now)
        let level = simd_length(simd_float2(now.x, now.z))
        let azimuth = level > 0.001 ? atan2(now.x, now.z) : orbitStart.azimuth * .pi / 180
        let height = length > 0.001 ? asin(max(-1, min(1, now.y / length))) : orbitStart.altitude * .pi / 180
        let altitude = min(max(height, 24 * .pi / 180), 40 * .pi / 180)
        let direction = simd_float3(cos(altitude) * sin(azimuth), sin(altitude), cos(altitude) * cos(azimuth))
        orbitNear = (point, reach, rise, direction)
        guard view.bounds.width > 0 else { return }       // the first layout frames it
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0.6
        SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        applyOrbit()
        SCNTransaction.commit()
    }

    /// Back out to the whole model, from the side the eye is on now.
    func wholeOrbit() {
        guard orbits, world == .drawn, orbitNear != nil else { return }
        orbitNear = nil
        sceneView.defaultCameraController.stopInertia()
        let now = orbitSight
        guard simd_length(now) > 0.001, view.bounds.width > 0 else { applyOrbit(); return }
        let rest = Self.orbitRest(size: view.bounds.size, target: orbitTarget, distance: orbitStart.distance, halfWidth: orbitHalfWidth)
        SCNTransaction.begin()
        SCNTransaction.animationDuration = 0.6
        SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        aimOrbit(at: rest.target, from: simd_normalize(now), distance: rest.distance)
        SCNTransaction.commit()
    }

    // MARK: Sighting the sun or the moon

    /// Sets north exactly, from a thing whose place in the sky is known and which the phone is pointed at.
    /// False when the phone is not pointed at that thing's height, so a lamp is not taken for the sun.
    @discardableResult
    func sight(azimuth: Double, altitude: Double) -> Bool {
        guard world == .camera, let frame = arView?.session.currentFrame, case .normal = frame.camera.trackingState else { return false }
        let t = frame.camera.transform
        let forward = simd_double3(Double(-t.columns.2.x), Double(-t.columns.2.y), Double(-t.columns.2.z))
        guard let yaw = ARNorthFinder.yaw(sighting: forward, ofAzimuth: azimuth, altitude: altitude) else { return false }
        // The compass is rough, not blind. A "sun" more than an eighth of a turn from where the compass puts
        // the sun is a lamp, a window or a reflection, and taking north from it would be wrong with full
        // confidence.
        if let found = shared.withLockUnchecked({ $0.foundYaw }),
           abs(ARMath.turn(from: ARMath.degrees(found), to: ARMath.degrees(yaw))) > Self.sightingLeeway { return false }
        shared.withLockUnchecked { $0.sightedYaw = yaw }
        return true
    }

    /// How far, in degrees, a sighting may disagree with the compass and still be believed.
    static let sightingLeeway = 45.0

    var isSighted: Bool { shared.withLockUnchecked { $0.sightedYaw != nil } }

    /// Whether the phone has motion sensors to turn the drawn world by. Without them a finger does.
    var turnsByFinger: Bool { world == .drawn && !hasMotion && !orbits }

    func forgetSighting() {
        shared.withLockUnchecked { $0.sightedYaw = nil }
    }

    // MARK: Finding things on the screen

    /// Where a real horizontal surface lies under a point of the screen, in the stage's world.
    func surface(under point: CGPoint) -> simd_float3? {
        guard let arView, let query = arView.raycastQuery(from: point, allowing: .estimatedPlane, alignment: .horizontal),
              let hit = arView.session.raycast(query).first else { return nil }
        let t = hit.worldTransform
        return simd_float3(t.columns.3.x, t.columns.3.y, t.columns.3.z)
    }

    /// Where the line of sight through a point of the screen meets the floor.
    func floorPoint(under point: CGPoint) -> simd_float3? {
        if let real = surface(under: point) { return real }
        let near = sceneView.unprojectPoint(SCNVector3(Float(point.x), Float(point.y), 0))
        let far = sceneView.unprojectPoint(SCNVector3(Float(point.x), Float(point.y), 1))
        let a = simd_float3(near), b = simd_float3(far)
        let d = b - a
        guard abs(d.y) > 1e-5 else { return nil }
        let t = (floorY - a.y) / d.y
        guard t > 0 else { return nil }
        return a + d * t
    }

    func reloadLabels(_ contents: [String: ARLabel]) {
        labelLayer.setLabels(contents)
    }

    // MARK: Every frame (the render thread)

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        let (attitude, speed, sighted, reset, interrupted) = shared.withLockUnchecked { state -> (ARDeviceAttitude?, Double, Double?, Bool, Bool) in
            let reset = state.needsReset
            state.needsReset = false
            return (state.attitude, state.turning, state.sightedYaw, reset, state.isInterrupted)
        }
        if reset {
            finder.reset()
            planes = [:]
            floorTarget = nil
            surfaceAnnounced = false
            awaitsFreshWorld = true
            resetTime = time
            staleFrameStamp = nil
        }

        var yaw: Float = 0
        var hasNorth = true
        // In the drawn world, whether the sensors that turn it have said which way the phone points.
        var sensorsHaveSpoken = true
        // Whether what the camera says of the room can be drawn on.
        var roomIsKnown = true
        var forward = simd_float3(0, 0, -1), up = simd_float3(0, 1, 0), position = simd_float3(0, 0, 0)

        // The view that is drawing says which world this is: the stage's own word can be a moment ahead of
        // it while the main thread changes worlds.
        let camera = renderer as? ARSCNView
        switch camera {
        case let camera?:
            guard let frame = camera.session.currentFrame else { return }
            let t = frame.camera.transform
            position = simd_float3(t.columns.3.x, t.columns.3.y, t.columns.3.z)
            forward = -simd_float3(t.columns.2.x, t.columns.2.y, t.columns.2.z)
            let right = simd_float3(t.columns.0.x, t.columns.0.y, t.columns.0.z)
            let top = simd_float3(t.columns.1.x, t.columns.1.y, t.columns.1.z)
            // The camera's picture is upright with the phone on its side; the top of the SCREEN depends on
            // which way up the screen is being used.
            switch interface {
            case .landscapeRight: up = top
            case .landscapeLeft: up = -top
            case .portraitUpsideDown: up = right
            default: up = -right
            }
            if awaitsFreshWorld {
                // Beginning again leaves the old world's last picture in place until a new one comes: the
                // picture standing when the new world was asked for is the old world's, however long the
                // camera takes over the next. After it, a new world always starts unsure of itself: until
                // that is seen (or a second has gone by), the camera's word on where it is still belongs
                // to the world that was thrown away.
                let stale = staleFrameStamp ?? frame.timestamp
                staleFrameStamp = stale
                if frame.timestamp > stale {
                    if case .normal = frame.camera.trackingState, time - resetTime < 1 {} else { awaitsFreshWorld = false }
                }
            }
            roomIsKnown = !awaitsFreshWorld && !interrupted
            // The compass reading and the camera's picture are from slightly different moments, so north is
            // learned only while the phone is nearly still.
            if roomIsKnown, let attitude, speed < 0.4, case .normal = frame.camera.trackingState {
                let rotation = simd_double3x3(columns: (
                    simd_double3(Double(t.columns.0.x), Double(t.columns.0.y), Double(t.columns.0.z)),
                    simd_double3(Double(t.columns.1.x), Double(t.columns.1.y), Double(t.columns.1.z)),
                    simd_double3(Double(t.columns.2.x), Double(t.columns.2.y), Double(t.columns.2.z))))
                finder.add(attitude, camera: rotation, at: time)
            }
            let found = finder.yaw
            shared.withLockUnchecked { $0.foundYaw = found }
            if !roomIsKnown {
                hasNorth = false
            } else if let exact = sighted {
                yaw = Float(exact)
            } else if let found {
                yaw = Float(found)
            } else {
                hasNorth = false
            }
            if roomIsKnown {
                if floorTarget == nil {
                    // A new world's first guess, taken at once: easing toward it from the old world's floor
                    // would leave whatever is put down in the first moments at a height between the two.
                    floorTarget = position.y - 1.35
                    floorY = position.y - 1.35
                }
                if let target = bestFloor(below: position.y) ?? floorTarget {
                    floorY += (target - floorY) * 0.12
                }
            }
            if let light = frame.lightEstimate {
                // A dim room dims the model a little and a bright one lifts it: enough to sit in the room,
                // never so much that black cloth goes to nothing.
                let wanted = min(1.25, max(0.55, light.ambientIntensity / 1000))
                scene.lightingEnvironment.intensity += (wanted - scene.lightingEnvironment.intensity) * 0.08
            }

        case nil:
            if scene.lightingEnvironment.intensity != 1 { scene.lightingEnvironment.intensity = 1 }
            guard !orbits else {
                // The turntable moves its own eye; labels still follow.
                if let point = renderer.pointOfView {
                    position = point.simdWorldPosition
                    forward = point.simdWorldFront
                    up = point.simdWorldUp
                }
                break
            }
            if hasMotion, let attitude {
                let axes = ARNorthFinder.deviceAxes(attitude)
                func f(_ v: simd_double3) -> simd_float3 { simd_float3(Float(v.x), Float(v.y), Float(v.z)) }
                let x = f(axes.columns.0), y = f(axes.columns.1), z = f(axes.columns.2)
                let (right, top): (simd_float3, simd_float3) = {
                    switch interface {
                    case .landscapeRight: return (-y, x)
                    case .landscapeLeft: return (y, -x)
                    case .portraitUpsideDown: return (-x, -y)
                    default: return (x, y)
                    }
                }()
                eye.simdOrientation = simd_quatf(simd_float3x3(columns: (right, top, z)))
                forward = -z
                up = top
            } else {
                // The sensors turn this world and have not spoken yet (or are about to be given up on): the
                // view rests where a finger would have it, and nothing is claimed of which way the phone
                // points until they do.
                if hasMotion { sensorsHaveSpoken = false }
                let sight: simd_float3 = ARMath.direction(azimuth: lookAzimuth, altitude: lookAltitude)
                eye.simdLook(at: sight * 10, up: simd_float3(0, 1, 0), localFront: simd_float3(0, 0, -1))
                forward = sight
                up = eye.simdWorldUp
            }
            eye.simdPosition = simd_float3(0, 0, 0)
            floorY = -1.45
        }

        if !orbits || camera != nil {
            skyAnchor.simdPosition = position
            skyAnchor.simdEulerAngles = simd_float3(0, yaw, 0)
            floorAnchor.simdPosition = simd_float3(position.x, floorY, position.z)
            floorAnchor.simdEulerAngles = simd_float3(0, yaw, 0)
            skyAnchor.isHidden = !hasNorth
            floorAnchor.isHidden = !hasNorth
        }

        // The pose is given in the north frame: the world's vectors turned back by the yaw.
        let back = simd_quatf(angle: -yaw, axis: simd_float3(0, 1, 0))
        let pose = ARPose.make(forward: back.act(forward), up: back.act(up), eye: position, yaw: yaw,
                               hasNorth: hasNorth && sensorsHaveSpoken, roomIsKnown: roomIsKnown, isCamera: camera != nil)
        driver?.stage(self, frame: pose, at: time)

        if hasNorth != hadNorth {
            hadNorth = hasNorth
            DispatchQueue.main.async { [weak self] in self?.onNorth?(hasNorth) }
        }
        if time - lastPosePublished > 1.0 / 15 {
            lastPosePublished = time
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                // Turning straight from one landscape to the other changes no size, so nothing is laid out
                // again and the stage would go on believing the old way up.
                if let now = self.view.window?.windowScene?.interfaceOrientation, now != self.interface { self.interface = now }
                self.onPose?(pose)
            }
        }
        placeLabels(renderer, eye: position, forward: forward, visible: roomIsKnown && (hasNorth || !needsNorth))
    }

    /// The floor: the lowest real surface far enough under the eye to be one, a classified floor first.
    private func bestFloor(below eyeY: Float) -> Float? {
        let under = planes.values.filter { $0.y < eyeY - 0.55 && $0.y > eyeY - 2.6 }
        if let floor = under.filter(\.isFloor).map(\.y).min() { return floor }
        return under.map(\.y).min()
    }

    private func placeLabels(_ renderer: SCNSceneRenderer, eye: simd_float3, forward: simd_float3, visible: Bool) {
        guard let marks = driver?.marks, !marks.isEmpty, !labelUpdatePending else { return }
        var placed: [(String, CGPoint, Int)] = []
        if visible {
            for mark in marks {
                guard let node = mark.node, !Self.isHidden(node) else { continue }
                let world = node.simdConvertPosition(mark.local, to: nil)
                guard simd_dot(world - eye, forward) > 0.01 else { continue }
                if let facing = mark.facing {
                    let out = simd_normalize(node.simdConvertVector(facing, to: nil))
                    if simd_dot(out, simd_normalize(eye - world)) < mark.facingLimit { continue }
                }
                let p = renderer.projectPoint(SCNVector3(world))
                guard p.z > 0, p.z < 1 else { continue }
                placed.append((mark.id, CGPoint(x: CGFloat(p.x), y: CGFloat(p.y)), mark.rank))
            }
        }
        labelUpdatePending = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            // From the scene's own place to the screen's: on a wide screen it may begin before the edge (`frameScene`).
            let start = self.sceneView.frame.minX
            self.labelLayer.place(start == 0 ? placed : placed.map { ($0.0, CGPoint(x: $0.1.x + start, y: $0.1.y), $0.2) })
            self.labelUpdatePending = false
        }
    }

    /// Whether a node, or anything it hangs from, is hidden.
    private static func isHidden(_ node: SCNNode) -> Bool {
        var current: SCNNode? = node
        while let here = current {
            if here.isHidden { return true }
            current = here.parent
        }
        return false
    }

    // MARK: Surfaces the camera finds

    func renderer(_ renderer: SCNSceneRenderer, didAdd node: SCNNode, for anchor: ARAnchor) { note(anchor) }
    func renderer(_ renderer: SCNSceneRenderer, didUpdate node: SCNNode, for anchor: ARAnchor) { note(anchor) }
    func renderer(_ renderer: SCNSceneRenderer, didRemove node: SCNNode, for anchor: ARAnchor) {
        planes[anchor.identifier] = nil
    }

    private func note(_ anchor: ARAnchor) {
        guard let plane = anchor as? ARPlaneAnchor, plane.alignment == .horizontal else { return }
        var isFloor = false, isFurniture = false
        if ARPlaneAnchor.isClassificationSupported {
            switch plane.classification {
            case .floor: isFloor = true
            case .table, .seat: isFurniture = true
            default: break
            }
        }
        let centre = plane.transform * simd_float4(plane.center.x, plane.center.y, plane.center.z, 1)
        // A desk or a chair is a surface to stand something on, but it is not the floor, however far it
        // sits under a phone held up.
        planes[anchor.identifier] = isFurniture ? nil : (centre.y, isFloor)
        if !surfaceAnnounced {
            surfaceAnnounced = true
            DispatchQueue.main.async { [weak self] in self?.onSurface?() }
        }
    }

    // MARK: The camera's troubles

    func session(_ session: ARSession, didFailWithError error: Error) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.world == .camera else { return }
            let denied = (error as? ARError)?.code == .cameraUnauthorized
            self.fallBack(denied ? .denied : .failed)
        }
    }

    func session(_ session: ARSession, cameraDidChangeTrackingState camera: ARCamera) {
        // While something else has the camera, "the camera is paused" stays up.
        guard !shared.withLockUnchecked({ $0.isInterrupted }) else { return }
        let advice: Advice?
        switch camera.trackingState {
        case .limited(.excessiveMotion): advice = .moveSlower
        case .limited(.insufficientFeatures): advice = .moreLight
        case .limited(.relocalizing): advice = .lookAround
        default: advice = nil
        }
        DispatchQueue.main.async { [weak self] in self?.onAdvice?(advice) }
    }

    func sessionWasInterrupted(_ session: ARSession) {
        // The frame loop hides everything while this is set, and says so in words: the picture is frozen.
        shared.withLockUnchecked { $0.isInterrupted = true }
        DispatchQueue.main.async { [weak self] in self?.onAdvice?(.paused) }
    }

    func sessionInterruptionEnded(_ session: ARSession) {
        // The stage hears of this twice (as the view's delegate and as the session's): once is enough.
        let was = shared.withLockUnchecked { state -> Bool in
            let was = state.isInterrupted
            state.isInterrupted = false
            return was
        }
        guard was else { return }
        // What the camera knew of the room is stale: begin again rather than draw things where they are not.
        DispatchQueue.main.async { [weak self] in
            self?.onAdvice?(nil)
            self?.restart()
        }
    }

    // MARK: The compass's own word on its accuracy

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let accuracy = newHeading.headingAccuracy
        onAccuracy?(accuracy >= 0 ? accuracy.rounded(.up) : nil)
    }

    func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool { false }

    // MARK: Touches

    @objc private func tapped(_ gesture: UITapGestureRecognizer) {
        if labelLayer.letsTouchesThrough, let id = labelLayer.label(at: gesture.location(in: labelLayer)) {
            onLabelTap?(id)
            return
        }
        onTap?(gesture.location(in: view))
    }

    @objc private func panned(_ gesture: UIPanGestureRecognizer) {
        // A finger turns the drawn world only where nothing else can: no motion sensors, no turntable.
        guard world == .drawn, !hasMotion, !orbits else { return }
        let move = gesture.translation(in: view)
        gesture.setTranslation(.zero, in: view)
        let perPoint = 63.0 / Double(max(view.bounds.height, 1))
        lookAzimuth = ARMath.wrapped(lookAzimuth - Double(move.x) * perPoint)
        lookAltitude = max(-89, min(89, lookAltitude + Double(move.y) * perPoint))
    }

    /// Turns the drawn world to face a place in the sky, where a finger is what turns it. With the camera, or
    /// the sensors, the phone itself says which way it looks.
    func look(azimuth: Double, altitude: Double) {
        #if DEBUG
        // `-arLook` has the last word, for a picture.
        if ProcessInfo.processInfo.arguments.contains("-arLook") { return }
        #endif
        lookAzimuth = ARMath.wrapped(azimuth)
        lookAltitude = max(-89, min(89, altitude))
    }

    @objc private func pinched(_ gesture: UIPinchGestureRecognizer) {
        onPinch?(gesture.scale, gesture.state)
        gesture.scale = 1
    }

    @objc private func twisted(_ gesture: UIRotationGestureRecognizer) {
        onTwist?(gesture.rotation, gesture.state)
        gesture.rotation = 0
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        // On the turntable SceneKit's own gestures do the turning and the pinching.
        if orbits, world == .drawn, !(gestureRecognizer is UITapGestureRecognizer) { return false }
        // A tap on a label is the label's own.
        if gestureRecognizer is UITapGestureRecognizer, labelLayer.hitTest(gestureRecognizer.location(in: labelLayer), with: nil) != nil { return false }
        return true
    }

    fileprivate func laidOut() {
        labelLayer.frame = view.bounds
        interface = view.window?.windowScene?.interfaceOrientation ?? .portrait
        if !orbits {
            eye.camera?.fieldOfView = view.bounds.height >= view.bounds.width ? 63 : 42
        } else if world == .drawn, view.bounds.width > 0, view.bounds.size != orbitFramedSize {
            // A new shape of screen (the first layout, a turn of the phone): frame the thing for it.
            applyOrbit()
        }
    }
}

/// The view the stage lives in.
final class ARStageHost: UIView {
    fileprivate weak var stage: ARStage?

    override func layoutSubviews() {
        super.layoutSubviews()
        stage?.laidOut()
    }
}

// MARK: - Labels

/// The words over the scene. Each label is an ordinary view moved to where its mark falls, so it keeps one
/// size however far its mark is, takes Dynamic Type, and is read by VoiceOver.
final class ARLabelLayer: UIView {
    var onTap: ((String) -> Void)?
    private var views: [String: ARLabelView] = [:]

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// On the turntable a name lets the finger through, so a drag that starts on one turns the thing under it
    /// like any other drag. The stage then asks `label(at:)` what a tap landed on.
    var letsTouchesThrough = false

    /// Only the labels take touches; everything else falls through to the stage.
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard !letsTouchesThrough else { return nil }
        let hit = super.hitTest(point, with: event)
        return hit === self ? nil : hit
    }

    /// The label showing at a point, if it is one that can be tapped.
    func label(at point: CGPoint) -> String? {
        (super.hitTest(point, with: nil) as? ARLabelView)?.id
    }

    func setLabels(_ contents: [String: ARLabel]) {
        for (id, view) in views where contents[id] == nil {
            view.removeFromSuperview()
            views[id] = nil
        }
        for (id, content) in contents {
            if let view = views[id] {
                view.show(content)
            } else {
                let view = ARLabelView(id: id)
                view.show(content)
                view.alpha = 0
                view.addTarget(self, action: #selector(tapped(_:)), for: .touchUpInside)
                addSubview(view)
                views[id] = view
            }
        }
    }

    @objc private func tapped(_ sender: ARLabelView) {
        onTap?(sender.id)
    }

    /// How near the screen's side a whole label may come.
    private static let edgeMargin: CGFloat = 8

    /// Moves every label to its mark. Where two would overlap, the one of lower rank stays.
    func place(_ placed: [(String, CGPoint, Int)]) {
        var taken: [CGRect] = []
        var shown = Set<String>()
        // The clock and the Dynamic Island stand over the top of the picture.
        let top = window.map { convert(CGPoint(x: 0, y: $0.safeAreaInsets.top), from: $0).y } ?? bounds.minY
        for (id, point, _) in placed.sorted(by: { $0.2 < $1.2 }) {
            guard let view = views[id] else { continue }
            let size = view.fittedSize
            // The label sits over its mark, a little clear of it.
            var frame = CGRect(x: point.x - size.width / 2, y: point.y - size.height - view.gap, width: size.width, height: size.height)
            // A name is whole or it is not there. Near the screen's side it slides in instead of being cut, and
            // once its mark has left it goes too: half a name can read as another one (the first word of
            // Procyon's Arabic name is all of Sirius's).
            if size.width + 2 * Self.edgeMargin <= bounds.width {
                // A name already showing holds on a little past the side, so a hand's tremble at the very edge
                // does not flicker it.
                let slack: CGFloat = view.alpha > 0 ? 12 : 0
                guard point.x >= bounds.minX - slack, point.x <= bounds.maxX + slack else { continue }
                frame.origin.x = min(max(frame.minX, bounds.minX + Self.edgeMargin), bounds.maxX - Self.edgeMargin - size.width)
            }
            guard bounds.insetBy(dx: -size.width / 2, dy: -size.height).intersects(frame) else { continue }
            // Whole at the top as well: not cut by the screen's edge, and not behind the Dynamic Island.
            guard frame.minY >= top - (view.alpha > 0 ? 6 : 0) else { continue }
            if taken.contains(where: { $0.insetBy(dx: -4, dy: -2).intersects(frame) }) { continue }
            taken.append(frame)
            shown.insert(id)
            view.bounds = CGRect(origin: .zero, size: size)
            view.center = CGPoint(x: frame.midX, y: frame.midY)
            if view.alpha < 1 { view.alpha = min(1, view.alpha + 0.2) }
        }
        for (id, view) in views where !shown.contains(id) && view.alpha > 0 {
            view.alpha = max(0, view.alpha - 0.25)
        }
    }
}

final class ARLabelView: UIControl {
    let id: String
    private let stack = UIStackView()
    private let icon = UIImageView()
    private let title = UILabel()
    private let subtitle = UILabel()
    private let texts = UIStackView()
    private var content: ARLabel?
    private(set) var fittedSize = CGSize.zero
    /// How far above its mark the label sits.
    private(set) var gap: CGFloat = 8

    init(id: String) {
        self.id = id
        super.init(frame: .zero)
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 5
        stack.isUserInteractionEnabled = false
        texts.axis = .vertical
        texts.alignment = .leading
        texts.spacing = 0
        // `show` gives each line its font for the text size in use, and runs again when that changes. Left to
        // resize themselves, the lines were measured before they had the view's size limit and drawn after.
        title.adjustsFontForContentSizeCategory = false
        subtitle.adjustsFontForContentSizeCategory = false
        title.textColor = .white
        subtitle.textColor = UIColor(white: 1, alpha: 0.78)
        icon.contentMode = .scaleAspectFit
        texts.addArrangedSubview(title)
        texts.addArrangedSubview(subtitle)
        stack.addArrangedSubview(icon)
        stack.addArrangedSubview(texts)
        addSubview(stack)
        layer.cornerCurve = .continuous
        isAccessibilityElement = true
        // Labels stop growing where the app's full-screen pictures do, so a sky of them stays a sky.
        maximumContentSizeCategory = .extraExtraLarge
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(_ new: ARLabel) {
        guard new != content else { return }
        content = new
        // Sized for the text size the label is drawn at, not the system's: past the largest size a label
        // grows to, the box was measured with bigger letters than it held and stood loose around its words.
        let traits = drawnTraits
        title.font = UIFontMetrics(forTextStyle: .footnote).scaledFont(for: .roundedSystemFont(ofSize: 13, weight: .semibold), compatibleWith: traits)
        subtitle.font = UIFontMetrics(forTextStyle: .caption2).scaledFont(for: .roundedSystemFont(ofSize: 11, weight: .medium), compatibleWith: traits)
        title.text = new.title
        subtitle.text = new.subtitle
        subtitle.isHidden = new.subtitle == nil
        if let symbol = new.symbol, let image = UIImage(systemName: symbol) ?? UIImage(named: symbol) {
            icon.image = image.withConfiguration(UIImage.SymbolConfiguration(font: title.font, scale: .medium))
            icon.tintColor = new.tint
            icon.isHidden = false
        } else {
            icon.isHidden = true
        }
        isUserInteractionEnabled = new.isTappable
        if new.isPlain {
            backgroundColor = .clear
            title.textColor = UIColor(white: 1, alpha: 0.92)
            layer.shadowColor = UIColor.black.cgColor
            layer.shadowOpacity = 0.7
            layer.shadowRadius = 2
            layer.shadowOffset = .zero
            gap = 2
        } else {
            backgroundColor = UIColor(white: 0, alpha: 0.52)
            layer.shadowOpacity = 0
            gap = 8
        }
        accessibilityLabel = [new.title, new.subtitle].compactMap { $0 }.joined(separator: ", ")
        accessibilityTraits = new.isTappable ? .button : .staticText

        let inner = stack.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        let padding: CGSize = new.isPlain ? CGSize(width: 4, height: 2) : CGSize(width: 9, height: 5)
        fittedSize = CGSize(width: ceil(inner.width) + padding.width * 2, height: ceil(inner.height) + padding.height * 2)
        stack.frame = CGRect(x: padding.width, y: padding.height, width: ceil(inner.width), height: ceil(inner.height))
        layer.cornerRadius = new.isPlain ? 0 : min(14, fittedSize.height / 2)
    }

    /// The text size the label is drawn at: the system's, stopped where `maximumContentSizeCategory` stops it.
    private var drawnTraits: UITraitCollection {
        var category = traitCollection.preferredContentSizeCategory
        if category == .unspecified { category = UIApplication.shared.preferredContentSizeCategory }
        if category > .extraExtraLarge { category = .extraExtraLarge }
        return UITraitCollection(preferredContentSizeCategory: category)
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        guard previous?.preferredContentSizeCategory != traitCollection.preferredContentSizeCategory, let content else { return }
        self.content = nil
        show(content)
    }

    /// VoiceOver's double tap goes straight to the label's own action, whoever takes the touches.
    override func accessibilityActivate() -> Bool {
        guard isUserInteractionEnabled else { return false }
        sendActions(for: .touchUpInside)
        return true
    }

    /// A finger is wider than a short label: the touch area is never under 44 points either way.
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        bounds.insetBy(dx: min(0, (bounds.width - 44) / 2), dy: min(0, (bounds.height - 44) / 2)).contains(point)
    }
}
#endif
