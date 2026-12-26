// The three AR views, each a model that puts a scene on the stage (ARStage.swift) and tells the screen
// (ARExperienceView.swift) what to say about it:
//
//  - the Qiblah: a line on the floor from your feet to Makkah, and a prayer mat to lay along it
//  - the sky: where the sun is at each prayer today, and where the moon is
//  - the Kaaba: a model to turn over, or to stand on a table, in a room, or at its true size; and the
//    Prophet's Mosque and al-Masjid al-Aqsa the same way (HolySite.swift says what each is)
//
// Every one of them works without the camera too, as a drawing turned by the phone's motion or a finger.
#if os(iOS)
import SwiftUI
import SceneKit
import CoreLocation

enum ARExperienceKind: String, Identifiable, CaseIterable {
    case qibla, sky, kaaba

    var id: String { rawValue }

    /// The name on its door and on its screen.
    var title: String {
        switch self {
        case .qibla: return String(localized: "Qiblah in AR")
        case .sky: return String(localized: "Sky in AR")
        case .kaaba: return String(localized: "Kaaba in 3D")
        }
    }

    /// Whether it is offered here at all. The two that show where things ARE need a phone that knows which
    /// way it points; the model of the Kaaba can be turned over anywhere, a Mac included.
    var isOffered: Bool {
        switch self {
        case .qibla, .sky:
            #if HAS_ADHAN
            return ARAvailability.offersLiveViews
            #else
            return false
            #endif
        case .kaaba:
            return true
        }
    }
}

/// The arrow toward something that is off the screen. On its own object so that only the arrow is drawn
/// again as the phone turns, not the whole screen.
final class ARGuide: ObservableObject {
    /// Degrees clockwise from the top of the screen; nil while the thing is in view.
    @Published fileprivate(set) var angle: Double?
}

// MARK: - What every view shares

class ARExperienceModel: NSObject, ObservableObject, ARStageDriver {
    let stage: ARStage
    let guide = ARGuide()

    @Published fileprivate(set) var world: ARStage.World
    @Published fileprivate(set) var trouble: ARStage.CameraTrouble?
    @Published fileprivate(set) var advice: ARStage.Advice?
    @Published fileprivate(set) var hasNorth: Bool
    /// The compass's own word on how far off it may be, in degrees.
    @Published fileprivate(set) var accuracy: Double?
    /// The system is showing how to move the phone so the camera can learn the room.
    @Published fileprivate(set) var isCoaching = false

    private let lock = NSLock()
    private var storedMarks: [ARMark] = []
    private var storedAccuracy: Double?
    private var lastGuide: TimeInterval = 0
    private var guideIsAway = true

    var marks: [ARMark] {
        lock.lock(); defer { lock.unlock() }
        return storedMarks
    }

    fileprivate func setMarks(_ marks: [ARMark]) {
        lock.lock(); storedMarks = marks; lock.unlock()
    }

    /// The accuracy, for the render thread.
    fileprivate var accuracyNow: Double? {
        lock.lock(); defer { lock.unlock() }
        return storedAccuracy
    }

    /// Runs `body` with the model's lock held: for the few things both threads touch.
    fileprivate func locked<T>(_ body: () -> T) -> T {
        lock.lock(); defer { lock.unlock() }
        return body()
    }

    init(stage: ARStage) {
        self.stage = stage
        world = stage.world
        hasNorth = stage.world == .drawn
        super.init()
        stage.driver = self
        stage.onWorld = { [weak self] world, trouble in
            guard let self else { return }
            self.world = world
            self.trouble = trouble
            if world == .drawn { self.hasNorth = true; self.advice = nil; self.isCoaching = false }
            self.worldChanged()
        }
        stage.onWorldReset = { [weak self] in self?.worldReset() }
        stage.onCoaching = { [weak self] on in
            guard let self, self.isCoaching != on else { return }
            self.isCoaching = on
        }
        stage.onAdvice = { [weak self] in self?.advice = $0 }
        stage.onNorth = { [weak self] in self?.hasNorth = $0 }
        stage.onAccuracy = { [weak self] accuracy in
            guard let self else { return }
            self.lock.lock(); self.storedAccuracy = accuracy; self.lock.unlock()
            if self.accuracy != accuracy { self.accuracy = accuracy }
        }
    }

    func stage(_ stage: ARStage, frame pose: ARPose, at time: TimeInterval) {}

    /// The camera came or went (main thread).
    func worldChanged() {}

    /// The camera's world began again (main thread): what was put down in the old one is no longer where it
    /// was, so it is taken up.
    func worldReset() {}

    func start() { stage.start() }
    func stop() { stage.stop() }

    var canUseCamera: Bool { ARAvailability.cameraWorks }

    /// Whether the camera can be turned on from here: the device has one that tracks, and it has not been
    /// refused or restricted (then the way is through Settings, which the card says).
    var offersCamera: Bool { canUseCamera && trouble != .denied && trouble != .restricted }

    func useCamera(_ on: Bool) {
        stage.setWorld(on ? .camera : .drawn)
    }

    func startOver() {
        stage.restart()
    }

    /// Points the guide's arrow at a direction in the north frame, or puts it away while that is in view.
    /// Called on the render thread. Returns whether the thing is in view.
    @discardableResult
    fileprivate func point(at direction: simd_float3?, pose: ARPose, time: TimeInterval) -> Bool {
        var angle: Double?
        var inView = false
        if let direction {
            let right = simd_normalize(simd_cross(pose.forward, pose.up))
            let x = simd_dot(direction, right), y = simd_dot(direction, pose.up), z = simd_dot(direction, pose.forward)
            // In view: inside the middle of the picture, with room to spare from its edges.
            inView = z > 0 && abs(ARMath.degrees(Double(atan2(x, z)))) < 13 && abs(ARMath.degrees(Double(atan2(y, z)))) < 24
            if !inView { angle = ARMath.degrees(Double(atan2(x, y))).rounded() }
        }
        if time - lastGuide > 1.0 / 24 || (angle == nil) != guideIsAway {
            lastGuide = time
            guideIsAway = angle == nil
            DispatchQueue.main.async { [guide] in
                if guide.angle != angle { guide.angle = angle }
            }
        }
        return inView
    }

    /// The four winds' letters in the reader's language.
    fileprivate static var windLetters: [String] {
        [String(localized: "N"), String(localized: "E"), String(localized: "S"), String(localized: "W")]
    }
}

#if HAS_ADHAN
import Adhan

/// Where the phone is, for the views that need to know: the aircraft's place in the air, as the Qiblah
/// compass uses, else the saved location. Nil when there is none yet.
private func arLocation() -> Location? {
    if let aircraft = FlightMode.shared.aircraftLocation() { return aircraft }
    guard let here = LiveState.shared.currentLocation, here.latitude != 1000, here.longitude != 1000,
          abs(here.latitude) <= 90, abs(here.longitude) <= 180 else { return nil }
    return here
}

// MARK: - The Qiblah

final class ARQiblaModel: ARExperienceModel {
    enum Problem {
        case noLocation
        case atKaaba
    }

    /// A thing in the sky to set north by.
    enum Aim: String, Identifiable {
        case sun, moon
        var id: String { rawValue }
    }

    let problem: Problem?
    let place: String
    let bearingText: String
    let distanceText: String
    /// The side of the Kaaba faced from here.
    let faces: ARQiblaScene.FacedPart?

    /// Degrees to turn, to the right when positive; nil until north is known.
    @Published private(set) var turn: Int?
    @Published private(set) var isFacing = false
    /// Whether the compass can be believed enough to say "you are facing it".
    @Published private(set) var isTrusted = true
    @Published private(set) var matIsLaid = false
    @Published private(set) var isSighted = false
    @Published var aim: Aim?
    @Published private(set) var aimMissed = false

    private let latitude: Double
    private let longitude: Double
    private let qibla: Double
    private var scenery: ARQiblaScene?
    private var backdrop: SCNNode?
    private var drawnFloor: SCNNode?
    private var mat: SCNNode?
    private var lastPublished: TimeInterval = 0
    private var wasFacing = false

    init() {
        let here = arLocation()
        latitude = here?.latitude ?? 0
        longitude = here?.longitude ?? 0
        place = here?.displayCity ?? ""
        var problem: Problem?
        var qibla = 0.0
        var faces: ARQiblaScene.FacedPart?
        var bearingText = "", distanceText = ""
        if let here {
            let kaaba = CLLocation(latitude: QiblaView.kaabaCoordinate.latitude, longitude: QiblaView.kaabaCoordinate.longitude)
            if CLLocation(latitude: here.latitude, longitude: here.longitude).distance(from: kaaba) <= 1_000 {
                problem = .atKaaba
            } else {
                qibla = Qibla(coordinates: Coordinates(latitude: here.latitude, longitude: here.longitude)).direction
                let values = GlanceCard.qiblaValues(latitude: here.latitude, longitude: here.longitude)
                bearingText = values.bearing ?? ""
                distanceText = values.distance ?? ""
                faces = ARQiblaScene.facedPart(finalBearing: Self.finalBearing(latitude: here.latitude, longitude: here.longitude))
            }
        } else {
            problem = .noLocation
        }
        self.problem = problem
        self.qibla = qibla
        self.faces = faces
        self.bearingText = bearingText
        self.distanceText = distanceText
        // With nothing to draw (no location, or standing at the Kaaba) the camera is not asked for.
        super.init(stage: ARStage(prefersCamera: problem == nil, wantsPlanes: true))
        build()
    }

    /// The compass bearing someone is travelling on as they arrive at the Kaaba from here, along the
    /// shortest way over the Earth.
    static func finalBearing(latitude: Double, longitude: Double) -> Double {
        let here = FlightCoordinate(latitude: latitude, longitude: longitude)
        return ARMath.wrapped(FlightGeometry.bearing(from: FlightGeometry.kaaba, to: here) + 180)
    }

    private func build() {
        guard problem == nil else { return }
        let arriving = Self.finalBearing(latitude: latitude, longitude: longitude)
        let face = ARQiblaScene.doorWallBearing(initial: qibla, final: arriving)
        let scenery = ARQiblaScene(qiblaAzimuth: qibla, kaabaFaceAzimuth: face, winds: Self.windLetters)
        self.scenery = scenery
        stage.floorAnchor.addChildNode(scenery.root)
        setMarks(scenery.marks)
        stage.reloadLabels(["makkah": ARLabel(title: String(localized: "Kaaba").shownMarks, subtitle: distanceText.localizedDigits)])
        worldChanged()
    }

    override func worldChanged() {
        guard problem == nil else { return }
        if world == .drawn {
            if backdrop == nil {
                let sun = Celestial.sun(at: Date(), latitude: latitude, longitude: longitude)
                let sky = ARBackdrop.make(sunAltitude: sun.altitude)
                stage.skyAnchor.addChildNode(sky)
                backdrop = sky
                let floor = ARQiblaScene.drawnFloor()
                stage.floorAnchor.addChildNode(floor)
                drawnFloor = floor
            }
        } else {
            backdrop?.removeFromParentNode()
            drawnFloor?.removeFromParentNode()
            backdrop = nil
            drawnFloor = nil
        }
        if aim != nil, world != .camera { aim = nil }
    }

    override func startOver() {
        super.startOver()
        isSighted = false
        aim = nil
    }

    override func worldReset() {
        // The mat lay at a place in the old world, and the sighting was of the old world's north.
        if let old = locked({ () -> SCNNode? in let old = self.mat; self.mat = nil; return old }) {
            old.removeFromParentNode()
            matIsLaid = false
        }
        isSighted = false
        aim = nil
        aimMissed = false
    }

    // MARK: Every frame

    override func stage(_ stage: ARStage, frame pose: ARPose, at time: TimeInterval) {
        guard problem == nil else { return }
        let turn = ARMath.turn(from: pose.heading, to: qibla)
        // A sighting of the sun, or a world turned by a finger, is exact; the compass says how sure it is.
        let sighted = stage.isSighted
        let exact = sighted || stage.turnsByFinger
        let accuracy = accuracyNow
        // The compass's own north is off by the local declination, however sure the compass is of itself.
        let trusted = exact || (!stage.usesMagneticNorth && QiblaView.isTrustworthy(accuracy: accuracy))
        let tolerance = exact ? QiblaView.minimumAlignmentTolerance : QiblaView.alignmentTolerance(forAccuracy: accuracy)
        // A little give on the way out, so the claim does not flicker at the edge.
        // Without north the heading is measured against nothing: no claim is made from it, and no arrow.
        let facing = pose.hasNorth && trusted && abs(turn) <= (wasFacing ? tolerance + 1.5 : tolerance)
        wasFacing = facing
        scenery?.setFacing(facing)

        if let mat = locked({ self.mat }) {
            // While north is lost (the camera covered, the room not known again yet) there is no saying
            // which way the mat lies: it goes with the line, and comes back with it.
            let lost = stage.floorAnchor.isHidden
            if mat.isHidden != lost { mat.isHidden = lost }
            if !lost {
                // The mat stays where it was laid and keeps pointing along the line as north settles.
                mat.simdPosition.y = stage.floorY
                mat.simdEulerAngles = simd_float3(0, pose.yaw - Float(ARMath.radians(qibla)), 0)
            }
        }

        let marker: simd_float3 = ARMath.direction(azimuth: qibla, altitude: 3)
        point(at: pose.hasNorth ? marker : nil, pose: pose, time: time)

        guard time - lastPublished > 0.1 else { return }
        lastPublished = time
        let rounded = Int(turn.rounded())
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let shown: Int? = self.hasNorth ? rounded : nil
            if self.turn != shown { self.turn = shown }
            if self.isTrusted != trusted { self.isTrusted = trusted }
            if self.isSighted != sighted { self.isSighted = sighted }
            if self.isFacing != facing {
                self.isFacing = facing
                if facing { Settings.shared.hapticSuccess() }
            }
        }
    }

    #if DEBUG
    override func start() {
        super.start()
        // `-arMat`: the prayer mat laid a moment after the view opens, for a picture.
        guard ProcessInfo.processInfo.arguments.contains("-arMat") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            guard let self, !self.matIsLaid else { return }
            self.toggleMat()
        }
    }
    #endif

    // MARK: The prayer mat

    func toggleMat() {
        if let old = locked({ self.mat }) {
            locked { self.mat = nil }
            old.removeFromParentNode()
            matIsLaid = false
            return
        }
        // Without north there is no line to lay it along.
        guard problem == nil, hasNorth else { return }
        let node = ARQiblaScene.prayerMat()
        // Its foot a step ahead of the feet, along the line.
        let ahead: simd_float3 = ARMath.direction(azimuth: qibla, altitude: 0)
        node.simdPosition = stage.floorAnchor.simdConvertPosition(ahead * 1.0, to: nil)
        node.simdEulerAngles = simd_float3(0, stage.floorAnchor.simdEulerAngles.y - Float(ARMath.radians(qibla)), 0)
        node.opacity = 0
        stage.scene.rootNode.addChildNode(node)
        node.runAction(.fadeIn(duration: 0.3))
        locked { self.mat = node }
        matIsLaid = true
        Settings.shared.hapticSuccess()
    }

    // MARK: Setting north by the sun or the moon

    private var sunNow: CelestialPoint { Celestial.sun(at: Date(), latitude: latitude, longitude: longitude) }
    private var moonNow: CelestialPoint { Celestial.moon(at: Date(), latitude: latitude, longitude: longitude) }

    /// What can be sighted right now: the sun while it is clear of the horizon and not overhead, the moon
    /// while it is up in the dark and bright enough to find.
    var aims: [Aim] {
        guard world == .camera, problem == nil else { return [] }
        var out: [Aim] = []
        let sun = sunNow
        // High in the sky a small slip of the hand is a large slip of the compass: at 60 degrees up, one
        // degree of aim is two of direction.
        if sun.altitude > 4, sun.altitude < 60 { out.append(.sun) }
        let moon = moonNow
        if moon.altitude > 6, moon.altitude < 60, Celestial.moonLight(at: Date()).fraction > 0.12, sun.altitude < 0 { out.append(.moon) }
        return out
    }

    func begin(_ aim: Aim) {
        aimMissed = false
        self.aim = aim
    }

    func cancelAim() {
        aim = nil
        aimMissed = false
    }

    /// The circle is on it: take north from where it is known to be.
    func confirmAim() {
        guard let aim else { return }
        let body = aim == .sun ? sunNow : moonNow
        if stage.sight(azimuth: body.azimuth, altitude: body.altitude) {
            self.aim = nil
            aimMissed = false
            isSighted = true
            Settings.shared.hapticSuccess()
        } else {
            aimMissed = true
            Settings.shared.hapticWarning()
        }
    }

    func forgetSighting() {
        stage.forgetSighting()
        isSighted = false
    }
}

// MARK: - The sky

final class ARSkyModel: ARExperienceModel {
    enum Body: String, Identifiable {
        case sun, moon
        var id: String { rawValue }
    }

    let hasLocation: Bool
    let place: String

    /// The moment the sky is drawn at: now, or wherever the time bar has been moved to.
    @Published private(set) var moment = Date()
    @Published private(set) var isLive = true
    @Published private(set) var sun = CelestialPoint(azimuth: 0, altitude: 0, distance: 0)
    @Published private(set) var moon = CelestialPoint(azimuth: 0, altitude: 0, distance: 0)
    @Published private(set) var moonPhase = ""
    @Published private(set) var moonPercent = 0
    @Published var seeking: Body?
    /// The day is being played through, from where the time bar stood to midnight.
    @Published private(set) var isPlaying = false
    /// The shadow stick is standing on the floor.
    @Published private(set) var stickIsOut = false
    /// What there is to say of today's shadows, while the stick is out: the shortest, and where Asr comes.
    @Published private(set) var shadowNote: String?
    /// How long the stick's shadow is at the moment shown, in words, while the stick is out.
    @Published private(set) var shadowLine: String?
    /// The bright stars come out at night. Kept from one visit to the next.
    @Published private(set) var showsStars = UserDefaults.standard.object(forKey: ARSkyModel.starsKey) as? Bool ?? true
    static let starsKey = "arSkyShowsStars"

    private let latitude: Double
    private let longitude: Double
    private let sky: ARSkyScene
    private var player: Timer?
    private var backdrop: SCNNode?
    private var backdropAltitude = 1_000.0
    private(set) var dayStart = Date()
    private var stops: [(id: String, name: String, date: Date, azimuth: Double, altitude: Double)] = []
    private var lastTick: TimeInterval = 0
    /// What the arrow is after, for the render thread: a direction in the north frame.
    private var sought: simd_float3?
    private let location: Location?
    /// The shadow stick, while it is out. Both threads: under the lock.
    private var stick: ARShadowStick?
    /// The arrow is leading down to the stick, until it has been seen once. Under the lock.
    private var seeksStick = false
    /// Where the stick's foot is, in the stage's world, while it is out. Main thread.
    private var stickFoot: simd_float3?
    /// Where the eye last was, so that the stick can be stood ahead of it. Under the lock.
    private var latestPose: ARPose?
    /// Dhuhr and Asr, the two prayers a shadow tells.
    private var shadowStops: [(id: String, name: String, date: Date)] = []
    /// The moments today the sun lines up with the Qiblah, as the Adhan tab's Qiblah by the Sun has them.
    private var sunQiblaStops: [(id: String, name: String, date: Date)] = []
    private var qiblaAzimuth: Double?

    init() {
        let here = arLocation()
        location = here
        hasLocation = here != nil
        latitude = here?.latitude ?? 0
        longitude = here?.longitude ?? 0
        place = here?.displayCity ?? ""
        sky = ARSkyScene(moonTexture: Bundle.main.url(forResource: "MoonColor", withExtension: "jpg"))
        // The floor is looked for so that the shadow stick stands on it, not near it.
        super.init(stage: ARStage(prefersCamera: true, wantsPlanes: true))
        guard hasLocation else { return }
        sky.showsStars = showsStars
        stage.skyAnchor.addChildNode(sky.root)
        rebuildDay(for: Date())
        show(Date())
        worldChanged()
    }

    /// How far through the day the moment is, 0 at midnight and 1 at the next.
    var dayFraction: Double {
        min(1, max(0, moment.timeIntervalSince(dayStart) / 86_400))
    }

    private func rebuildDay(for date: Date) {
        dayStart = Calendar.current.startOfDay(for: date)
        let dayEnd = dayStart.addingTimeInterval(86_400)
        // At the place the sun is drawn for: in Flight Mode that is the aircraft's, not the saved one.
        let prayers = location.flatMap { Settings.shared.getPrayerTimes(for: dayStart, at: $0, fullPrayers: true) } ?? []
        // Far north in summer Isha comes after midnight: yesterday's then falls in today, and is drawn with it.
        let dayBefore = Calendar.current.date(byAdding: .day, value: -1, to: dayStart) ?? dayStart.addingTimeInterval(-86_400)
        let late = location.flatMap { Settings.shared.getPrayerTimes(for: dayBefore, at: $0, fullPrayers: true) } ?? []
        let listed = late.enumerated().map { (id: "y\($0.offset)", prayer: $0.element) }
            + prayers.enumerated().map { (id: "\($0.offset)", prayer: $0.element) }
        stops = listed.compactMap { id, prayer in
            guard prayer.time >= dayStart, prayer.time < dayEnd else { return nil }
            let sun = Celestial.sun(at: prayer.time, latitude: latitude, longitude: longitude)
            return (id: id, name: prayer.displayName, date: prayer.time, azimuth: sun.azimuth, altitude: sun.altitude)
        }
        var qibla: Double?
        let kaaba = CLLocation(latitude: QiblaView.kaabaCoordinate.latitude, longitude: QiblaView.kaabaCoordinate.longitude)
        if CLLocation(latitude: latitude, longitude: longitude).distance(from: kaaba) > 1_000 {
            qibla = Qibla(coordinates: Coordinates(latitude: latitude, longitude: longitude)).direction
        }
        qiblaAzimuth = qibla
        sky.rebuild(dayStart: dayStart, latitude: latitude, longitude: longitude,
                    stops: stops.map { ARSkyScene.Stop(id: $0.id, date: $0.date) }, qiblaAzimuth: qibla)

        func prayer(_ name: String) -> Prayer? {
            prayers.first { $0.nameTransliteration == name && $0.time >= dayStart && $0.time < dayEnd }
        }
        // Friday's Dhuhr is listed as Jumuah.
        let told: [(String, Prayer?)] = [("dhuhr", prayer("Dhuhr") ?? prayer("Jumuah")), ("asr", prayer("Asr"))]
        shadowStops = told.compactMap { id, prayer in prayer.map { (id: id, name: $0.displayName, date: $0.time) } }
        if let stick = locked({ self.stick }) {
            layDay(under: stick)
            setMarks(sky.marks + stick.marks)
        } else {
            setMarks(sky.marks)
        }
    }

    private func show(_ date: Date) {
        moment = date
        sky.setMoment(date)
        sun = sky.sunNow
        moon = sky.moonNow
        if let stick = locked({ self.stick }) {
            stick.setMoment(sky.sunNow)
            let line = Self.shadowLine(stick.ratioNow, sunIsUp: sky.sunNow.altitude > 0)
            if shadowLine != line { shadowLine = line }
        }
        let phase = MoonPhase.on(date)
        moonPhase = phase.name
        moonPercent = phase.illuminationPercent
        if let seeking { locked { self.sought = self.direction(of: seeking) } }
        paintBackdrop()
        reloadLabels()
    }

    private func direction(of body: Body) -> simd_float3 {
        let point = body == .sun ? sun : moon
        return ARMath.direction(azimuth: point.azimuth, altitude: point.altitude)
    }

    private func reloadLabels() {
        var labels: [String: ARLabel] = [:]
        let settings = Settings.shared
        // In the drawing, the stone the stick stands on covers part of what is under the horizon: no
        // names over it for what it hides.
        let foot = world == .drawn ? stickFoot : nil
        func shows(_ point: CelestialPoint) -> Bool {
            guard let foot else { return true }
            return !Self.stoneCovers(azimuth: point.azimuth, altitude: point.altitude, foot: foot)
        }
        for stop in stops where shows(CelestialPoint(azimuth: stop.azimuth, altitude: stop.altitude, distance: 0)) {
            labels["stop.\(stop.id)"] = ARLabel(title: stop.name, subtitle: settings.formatDate(stop.date))
        }
        if shows(sun) {
            labels["sun"] = ARLabel(title: String(localized: "Sun"), subtitle: isLive ? nil : settings.formatDate(moment),
                                    symbol: "sun.max.fill", tint: UIColor(red: 1, green: 0.84, blue: 0.3, alpha: 1))
        }
        if shows(moon) {
            labels["moon"] = ARLabel(title: String(localized: "Moon"), subtitle: "\(moonPhase), \(moonPercent)%".localizedDigits,
                                     symbol: "moon.fill", tint: UIColor(red: 0.86, green: 0.9, blue: 1, alpha: 1))
        }
        let winds = [("N", String(localized: "N")), ("NE", String(localized: "NE")), ("E", String(localized: "E")), ("SE", String(localized: "SE")),
                     ("S", String(localized: "S")), ("SW", String(localized: "SW")), ("W", String(localized: "W")), ("NW", String(localized: "NW"))]
        for (id, letter) in winds { labels["wind.\(id)"] = ARLabel(title: letter, isPlain: true) }
        labels["qibla"] = ARLabel(title: String(localized: "Qiblah"), symbol: "location.north.fill", tint: ARColor.gold.platform)
        for event in sky.moonEvents {
            let title = event.id == "moonrise" ? String(localized: "Moonrise") : String(localized: "Moonset")
            labels[event.id] = ARLabel(title: title, subtitle: settings.formatDate(event.date))
        }
        let starsShown = sky.starsShown
        if !starsShown.isEmpty {
            for star in ARStar.all where starsShown.contains(star.id) {
                labels["star.\(star.id)"] = Self.label(for: star)
            }
        }
        if stickIsOut {
            for stop in shadowStops + sunQiblaStops {
                labels["shadow.\(stop.id)"] = ARLabel(title: stop.name, subtitle: settings.formatDate(stop.date))
            }
            // The line on the floor is green, and so is its name.
            labels["shadow.qibla"] = ARLabel(title: String(localized: "Qiblah"), symbol: "location.north.fill",
                                             tint: UIColor(red: 0.45, green: 0.92, blue: 0.6, alpha: 1))
        }
        stage.reloadLabels(labels)
    }

    /// A star's name as people know it, with the Arabic it came from beside it and what that means under
    /// it. An interface written in Arabic letters names a thing once, by its Arabic name.
    static func label(for star: ARStar) -> ARLabel {
        let words = star.words
        let title: String
        if let arabic = words.arabic {
            title = AppLanguage.isArabicScript ? arabic : "\(words.name)  \(arabic)"
        } else {
            title = words.name
        }
        return ARLabel(title: title, subtitle: words.note)
    }

    /// In the drawing, whether the stone lies between the eye and something under the horizon. The eye is
    /// over the middle of the drawn world, as high as the floor is deep: the sight line comes down on the
    /// floor that far out, and the stone covers it if that is on the stone.
    static func stoneCovers(azimuth: Double, altitude: Double, foot: simd_float3) -> Bool {
        guard altitude < -0.5 else { return false }
        let reach = Float(1.45 / tan(ARMath.radians(-altitude)))
        let way: simd_float3 = ARMath.direction(azimuth: azimuth, altitude: 0)
        let landing = way * reach
        return simd_length(simd_float2(landing.x - foot.x, landing.z - foot.z)) < ARShadowStick.stoneRadius
    }

    /// The painted sky behind the lines when there is no camera: day, dusk or night as the sun is.
    private func paintBackdrop() {
        guard world == .drawn, hasLocation else { return }
        guard backdrop == nil || abs(backdropAltitude - sun.altitude) > 1.5 else { return }
        backdropAltitude = sun.altitude
        if let backdrop {
            backdrop.geometry?.firstMaterial?.diffuse.contents = ARBackdrop.picture(sunAltitude: sun.altitude)
        } else {
            let node = ARBackdrop.make(sunAltitude: sun.altitude)
            stage.skyAnchor.addChildNode(node)
            backdrop = node
        }
    }

    override func worldChanged() {
        guard hasLocation else { return }
        // The dome's own lines are for the drawing; through the camera the real sky needs none.
        sky.grid.isHidden = world == .camera
        if let stick = locked({ self.stick }) {
            stick.setWorld(drawn: world == .drawn)
            reloadLabels()
        }
        if world == .drawn {
            paintBackdrop()
        } else {
            backdrop?.removeFromParentNode()
            backdrop = nil
        }
    }

    #if DEBUG
    override func start() {
        super.start()
        // `-arSkyHour 15.5`: the time bar moved to that hour. `-arSeek moon`: the arrow sent after it.
        let arguments = ProcessInfo.processInfo.arguments
        if let i = arguments.firstIndex(of: "-arSkyHour"), arguments.indices.contains(i + 1), let hour = Double(arguments[i + 1]) {
            scrub(to: hour / 24)
        }
        if let i = arguments.firstIndex(of: "-arSeek"), arguments.indices.contains(i + 1), let body = Body(rawValue: arguments[i + 1]) {
            seek(body)
        }
        // `-arSkyPlay`: the day playing.
        if arguments.contains("-arSkyPlay") { togglePlaying() }
        // `-arStick`: the shadow stick stood a moment after the view opens, for a picture.
        if arguments.contains("-arStick") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                guard let self, !self.stickIsOut else { return }
                self.toggleStick()
            }
        }
    }
    #endif

    override func worldReset() {
        // The stick stood at a place in the old world.
        if stickIsOut { takeUpStick() }
    }

    override func stop() {
        pause()
        super.stop()
    }

    // MARK: The time bar

    /// A finger on the time bar: whatever was playing stops where the finger puts it.
    func scrub(to fraction: Double) {
        pause()
        move(to: fraction)
    }

    private func move(to fraction: Double) {
        isLive = false
        // To the nearest five minutes, so the time read out is a round one.
        let seconds = (min(1, max(0, fraction)) * 86_400 / 300).rounded() * 300
        show(dayStart.addingTimeInterval(min(seconds, 86_399)))
    }

    /// Plays the day through, five minutes at a step and a whole day in about a quarter of a minute, so
    /// the sun can be watched along its path. From midnight if the bar is at the day's end.
    func togglePlaying() {
        if isPlaying { pause(); return }
        guard hasLocation else { return }
        if dayFraction >= 0.995 { move(to: 0) }
        isPlaying = true
        let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
            guard let self else { return }
            let next = self.dayFraction + 300.0 / 86_400
            if next >= 1 {
                self.move(to: 1)
                self.pause()
            } else {
                self.move(to: next)
            }
        }
        // Common modes, so it goes on while a finger is on the screen.
        RunLoop.main.add(timer, forMode: .common)
        player = timer
    }

    private func pause() {
        player?.invalidate()
        player = nil
        if isPlaying { isPlaying = false }
    }

    func goLive() {
        pause()
        isLive = true
        let now = Date()
        // By the calendar, not by 24 hours: the day the clocks go back is 25 long.
        if Calendar.current.startOfDay(for: now) != dayStart { rebuildDay(for: now) }
        show(now)
    }

    // MARK: The stars

    /// Brings the stars out at night, or puts them away.
    func toggleStars() {
        showsStars.toggle()
        UserDefaults.standard.set(showsStars, forKey: Self.starsKey)
        sky.showsStars = showsStars
        show(moment)
    }

    // MARK: The shadow stick

    /// Stands the stick on the floor two steps ahead, the way the phone looks, or takes it up again.
    func toggleStick() {
        if stickIsOut {
            takeUpStick()
            return
        }
        // Without north there is no saying which way the shadow lies.
        guard hasLocation, hasNorth, let pose = locked({ self.latestPose }) else { return }
        // The pose is in the north frame: turned by the yaw it is in the stage's world.
        let turn = simd_quatf(angle: pose.yaw, axis: simd_float3(0, 1, 0))
        var ahead = turn.act(pose.forward)
        ahead.y = 0
        if simd_length(ahead) < 0.05 {
            // Looking straight down, the top of the phone points ahead; straight up, behind.
            ahead = turn.act(pose.up) * (pose.forward.y < 0 ? 1 : -1)
            ahead.y = 0
        }
        guard simd_length(ahead) > 0.001 else { return }

        let stick = ARShadowStick()
        layDay(under: stick)
        stick.setWorld(drawn: world == .drawn)
        stick.setMoment(sun)
        var foot = pose.eye + simd_normalize(ahead) * 1.8
        foot.y = stage.floorY
        stick.root.simdPosition = foot
        stick.root.simdEulerAngles = simd_float3(0, pose.yaw, 0)
        stick.root.opacity = 0
        stage.scene.rootNode.addChildNode(stick.root)
        stick.root.runAction(.fadeIn(duration: 0.3))
        // It is at the feet, below where the phone is looking: the arrow leads down to it.
        if seeking != nil { seek(nil) }
        locked {
            self.stick = stick
            self.seeksStick = true
        }
        stickFoot = foot
        stickIsOut = true
        shadowNote = todaysShadowNote()
        shadowLine = Self.shadowLine(stick.ratioNow, sunIsUp: sun.altitude > 0)
        setMarks(sky.marks + stick.marks)
        reloadLabels()
        Settings.shared.hapticSuccess()
    }

    private func takeUpStick() {
        let old = locked { () -> ARShadowStick? in
            let old = self.stick
            self.stick = nil
            self.seeksStick = false
            return old
        }
        old?.root.removeFromParentNode()
        stickFoot = nil
        stickIsOut = false
        shadowNote = nil
        shadowLine = nil
        setMarks(sky.marks)
        reloadLabels()
    }

    /// The shadow's length in the words the Day and Night page's chart uses, or that there is none.
    private static func shadowLine(_ ratio: Double?, sunIsUp: Bool) -> String {
        guard let ratio else {
            // Right at the horizon the sun is up, but its shadow runs off without an end.
            return sunIsUp ? String(localized: "The sun is too low for a shadow") : String(localized: "No shadow while the sun is down")
        }
        return String(localized: "A shadow \(ShadowDay.lengthText(ratio)) times as long")
    }

    /// The line the shadow's tip draws today, with its rings at Dhuhr and Asr.
    private func layDay(under stick: ARShadowStick) {
        sunQiblaStops = todaysSunQiblaMoments()
        let rings = shadowStops.map { ARShadowStick.Stop(id: $0.id, date: $0.date) }
            + sunQiblaStops.map { ARShadowStick.Stop(id: $0.id, date: $0.date, isQibla: true) }
        stick.rebuild(dayStart: dayStart, latitude: latitude, longitude: longitude, stops: rings, qiblaAzimuth: qiblaAzimuth)
        if stickIsOut { shadowNote = todaysShadowNote() }
    }

    /// When the shadow lies along the Qiblah line today, or straight away from it: the same moments, in the
    /// same words, as the Adhan tab's Qiblah by the Sun tile, so the stick shows that tile happening.
    private func todaysSunQiblaMoments() -> [(id: String, name: String, date: Date)] {
        guard let qibla = qiblaAzimuth else { return [] }
        let (latitude, longitude, start) = (latitude, longitude, dayStart)
        let end = start.addingTimeInterval(86_400)
        let found: [(date: Date, faces: Bool)] = MainActor.assumeIsolated {
            var found: [(date: Date, faces: Bool)] = []
            var after = start
            while found.count < 4, let moment = SunQibla.next(after: after, latitude: latitude, longitude: longitude, qibla: qibla),
                  moment.date < end {
                found.append((moment.date, moment.kind == .facing))
                after = moment.date
            }
            return found
        }
        return found.enumerated().map { index, moment in
            (id: "sun\(index)", name: moment.faces ? String(localized: "Face the sun") : String(localized: "Follow your shadow"), date: moment.date)
        }
    }

    /// The same two sentences the Day and Night page says under its shadow chart, so the two agree: how
    /// short the shadow is at noon, and when it has grown enough for Asr in each school.
    private func todaysShadowNote() -> String? {
        guard let location else { return nil }
        let noon = dayStart.addingTimeInterval(43_200)
        return MainActor.assumeIsolated {
            let settings = Settings.shared
            guard let day = SunDay.make(settings: settings, location: location, now: noon) else { return nil }
            return ShadowDay(day: day, hanafi: settings.hanafiMadhab)?.note(settings: settings)
        }
    }

    // MARK: Finding the sun and the moon

    func seek(_ body: Body?) {
        seeking = body
        let direction = body.map { self.direction(of: $0) }
        locked {
            self.sought = direction
            // The arrow has a new errand: it does not swing back to the stick afterwards.
            if direction != nil { self.seeksStick = false }
        }
    }

    override func stage(_ stage: ARStage, frame pose: ARPose, at time: TimeInterval) {
        guard hasLocation else { return }
        let (sought, stick, seeksStick) = locked { () -> (simd_float3?, ARShadowStick?, Bool) in
            // Without north the pose says nothing of where ahead is among the sky's lines.
            self.latestPose = pose.hasNorth ? pose : nil
            return (self.sought, self.stick, self.seeksStick)
        }
        var aim = sought
        // While north is lost (the camera covered, the room not known again yet) there is no saying which
        // way the shadow lies: the stick goes with the sky, and comes back with it.
        let lost = stage.floorAnchor.isHidden
        if let stick, stick.root.isHidden != lost { stick.root.isHidden = lost }
        if let stick, !lost {
            // It stays where it was stood, on the floor, and keeps to north as north settles.
            stick.root.simdPosition.y = stage.floorY
            stick.root.simdEulerAngles = simd_float3(0, pose.yaw, 0)
            if aim == nil, seeksStick {
                let toward = stick.root.simdPosition + simd_float3(0, ARShadowStick.height / 2, 0) - pose.eye
                if simd_length(toward) > 0.01 {
                    aim = simd_quatf(angle: -pose.yaw, axis: simd_float3(0, 1, 0)).act(simd_normalize(toward))
                }
            }
        }
        // Without north nothing is pointed at, and nothing is found by chance.
        let found = point(at: pose.hasNorth ? aim : nil, pose: pose, time: time)
        if found, sought != nil {
            locked { self.sought = nil }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.seeking != nil else { return }
                self.seeking = nil
                Settings.shared.hapticSuccess()
            }
        } else if found, seeksStick {
            locked { self.seeksStick = false }
        }
        // Now moves on: the sun a quarter of a degree a minute.
        if time - lastTick > 20 {
            lastTick = time
            DispatchQueue.main.async { [weak self] in
                guard let self, self.isLive else { return }
                self.goLive()
            }
        }
    }
}
#endif

// MARK: - A model: the Kaaba, the Prophet's Mosque, al-Masjid al-Aqsa (HolySite.swift)

/// One of the three mosques as a model: on its turntable, or standing in the room through the camera.
final class ARSiteModel: ARExperienceModel {
    let site: HolySite
    /// How large it can stand in the room: the first is where it starts.
    let sizes: [HolySite.Size]

    @Published private(set) var size: HolySite.Size
    @Published private(set) var isPlaced = false
    @Published var showsNames = true {
        didSet { if showsNames != oldValue { reloadLabels() } }
    }
    @Published var showsTawaf = true {
        didSet { ring?.isHidden = !showsTawaf }
    }
    @Published var selected: SitePartInfo? {
        didSet { if selected != oldValue { goNear() } }
    }

    private let holder = SCNNode()
    private let model: SCNNode
    /// The way round the Kaaba. The other two have nothing that goes round them.
    private let ring: SCNNode?
    private var pinch: Float = 1
    private var latestPose: ARPose?
    private var lastTry: TimeInterval = 0
    private let startsInRoom: Bool
    private var hasStarted = false

    var hasRing: Bool { ring != nil }

    /// - Parameter startsInRoom: opens through the camera rather than on the turntable, where there is one.
    init(site: HolySite = .kaaba, startsInRoom: Bool = false) {
        self.site = site
        sizes = site.sizes
        size = sizes[0]
        self.startsInRoom = startsInRoom && ARAvailability.cameraWorks
        model = site.makeModel()
        ring = site.makeRing()
        super.init(stage: ARStage(prefersCamera: false, wantsPlanes: true, needsSurface: true))
        // It stands in the room whichever way north is.
        stage.needsNorth = false
        holder.name = "siteHolder"
        holder.addChildNode(model)
        if let ring { holder.addChildNode(ring) }
        stage.scene.rootNode.addChildNode(holder)
        stage.drawnBackground = KaabaModel.studioBackdrop() as Any
        let rest = site.rest
        stage.orbit(target: rest.target, distance: rest.distance, azimuth: rest.azimuth, altitude: rest.altitude, halfWidth: rest.halfWidth)
        setMarks(site.parts.map {
            ARMark(id: $0.id, node: model, local: $0.position, rank: $0.rank, facing: $0.facing, facingLimit: $0.facingLimit)
        })
        reloadLabels()

        stage.onLabelTap = { [weak self] id in
            guard let self, let info = self.site.info(id) else { return }
            Settings.shared.hapticFeedback()
            self.selected = self.selected == info ? nil : info
        }
        stage.onTap = { [weak self] point in self?.tapped(point) }
        stage.onPinch = { [weak self] scale, _ in self?.pinched(scale) }
        stage.onTwist = { [weak self] rotation, _ in self?.twisted(rotation) }
        stage.onSurface = { [weak self] in
            guard let self, !self.isPlaced else { return }
            self.placeAhead()
        }
    }

    private func reloadLabels() {
        guard showsNames else { stage.reloadLabels([:]); return }
        var labels: [String: ARLabel] = [:]
        for part in site.parts {
            labels[part.id] = ARLabel(title: site.label(part.id).shownMarks, isTappable: true)
        }
        stage.reloadLabels(labels)
    }

    var isInRoom: Bool { world == .camera }

    /// On the turntable, the view of a wide site goes in on the place whose card is open, and back out to
    /// the whole of it when the card closes. In a room nothing moves: the person walks up to it.
    private func goNear() {
        guard !isInRoom else { return }
        if let id = selected?.id, let near = site.near(id), let part = site.parts.first(where: { $0.id == id }) {
            stage.nearOrbit(on: part.position - simd_float3(0, near.drop, 0), reach: near.reach, rise: near.rise)
        } else {
            stage.wholeOrbit()
        }
    }

    override func start() {
        super.start()
        guard !hasStarted else { return }
        hasStarted = true
        if startsInRoom { setInRoom(true) }
        #if DEBUG
        // `-kaabaPart blackStone`: that part's card open, for a picture.
        let arguments = ProcessInfo.processInfo.arguments
        if let i = arguments.firstIndex(of: "-kaabaPart"), arguments.indices.contains(i + 1) {
            selected = site.info(arguments[i + 1])
        }
        #endif
    }

    /// Into the room through the camera, or back to the model on its turntable.
    func setInRoom(_ on: Bool) {
        guard on != isInRoom else { return }
        selected = nil
        if on {
            isPlaced = false
            holder.isHidden = true
            pinch = 1
            locked { self.latestPose = nil }
            useCamera(true)
        } else {
            useCamera(false)
        }
    }

    override func worldChanged() {
        if world == .drawn {
            // Back on the turntable at its own size, whether asked for or because the camera was refused.
            holder.isHidden = false
            holder.simdPosition = simd_float3(0, 0, 0)
            holder.simdEulerAngles = simd_float3(0, 0, 0)
            holder.simdScale = simd_float3(repeating: 1)
            isPlaced = false
        } else {
            holder.isHidden = !isPlaced
        }
    }

    override func startOver() {
        if isInRoom {
            isPlaced = false
            holder.isHidden = true
            pinch = 1
            super.startOver()
        } else {
            // From near one place, starting over is also closing its card.
            if stage.orbitIsNear { selected = nil }
            stage.resetOrbit()
        }
    }

    func choose(_ new: HolySite.Size) {
        guard new != size else { return }
        size = new
        pinch = 1
        Settings.shared.hapticSelection()
        if isInRoom, isPlaced { placeAhead() }
    }

    override func stage(_ stage: ARStage, frame pose: ARPose, at time: TimeInterval) {
        let tries: Bool = locked {
            // Only the camera's word on a room it knows: the turntable's eye, or the last picture of a world
            // that has been thrown away, is no place to stand anything from.
            self.latestPose = pose.isCamera && pose.roomIsKnown ? pose : nil
            guard time - self.lastTry > 0.25 else { return false }
            self.lastTry = time
            return true
        }
        // Until it stands somewhere, it keeps looking for a surface under the middle of the screen: the
        // first surface the camera finds is seldom the one being pointed at.
        if tries {
            DispatchQueue.main.async { [weak self] in
                guard let self, self.isInRoom, !self.isPlaced, !self.isCoaching else { return }
                self.placeAhead()
            }
        }
    }

    override func worldReset() {
        // Where it stood was a place in the old world, and so was where the eye last was.
        locked { self.latestPose = nil }
        guard isInRoom else { return }
        isPlaced = false
        holder.isHidden = true
        selected = nil
    }

    // MARK: Placing it in the room

    /// The eye and the level way it looks, in the stage's world.
    private var eyeAndSight: (eye: simd_float3, sight: simd_float3)? {
        guard let pose = locked({ self.latestPose }) else { return nil }
        let world = simd_quatf(angle: pose.yaw, axis: simd_float3(0, 1, 0)).act(pose.forward)
        var level = simd_float3(world.x, 0, world.z)
        if simd_length(level) < 0.05 {
            // Looking straight down: the top of the phone points ahead.
            let top = simd_quatf(angle: pose.yaw, axis: simd_float3(0, 1, 0)).act(pose.up)
            level = simd_float3(top.x, 0, top.z)
        }
        guard simd_length(level) > 0.001 else { return nil }
        return (pose.eye, simd_normalize(level))
    }

    /// Stands it on whatever surface lies under the middle of the screen.
    private func placeAhead() {
        let middle = CGPoint(x: stage.view.bounds.midX, y: stage.view.bounds.midY)
        place(under: middle)
    }

    private func tapped(_ point: CGPoint) {
        guard isInRoom else {
            if selected != nil { selected = nil }
            return
        }
        place(under: point)
    }

    private func place(under point: CGPoint) {
        guard isInRoom, let view = eyeAndSight else { return }
        var spot: simd_float3
        if let off = size.standsOff {
            // At its true size it stands well off, far enough to see the whole of it: its middle that many
            // metres away, on the ground, the way the phone is pointed.
            var way = view.sight
            if let floor = stage.floorPoint(under: point) {
                let toward = simd_float3(floor.x - view.eye.x, 0, floor.z - view.eye.z)
                if simd_length(toward) > 0.2 { way = simd_normalize(toward) }
            }
            spot = view.eye + way * off
            spot.y = stage.floorY
        } else {
            guard let found = stage.surface(under: point) ?? (isPlaced ? stage.floorPoint(under: point) : nil) else { return }
            spot = found
        }
        // Its front turns to face whoever placed it: the Kaaba's door, the side the other two rest on.
        let back = simd_float3(view.eye.x - spot.x, 0, view.eye.z - spot.z)
        let yaw = (simd_length(back) > 0.001 ? atan2(-back.z, back.x) : 0) - site.frontAngle
        SCNTransaction.begin()
        SCNTransaction.animationDuration = isPlaced ? 0.25 : 0
        holder.simdPosition = spot
        holder.simdEulerAngles = simd_float3(0, yaw, 0)
        holder.simdScale = simd_float3(repeating: size.scale * pinch)
        SCNTransaction.commit()
        if !isPlaced {
            holder.opacity = 0
            holder.isHidden = false
            holder.runAction(.fadeIn(duration: 0.35))
            isPlaced = true
            Settings.shared.hapticSuccess()
        }
    }

    private func pinched(_ scale: CGFloat) {
        guard isInRoom, isPlaced else { return }
        pinch = min(3, max(0.35, pinch * Float(scale)))
        holder.simdScale = simd_float3(repeating: size.scale * pinch)
    }

    private func twisted(_ rotation: CGFloat) {
        guard isInRoom, isPlaced else { return }
        // Fingers turning clockwise turn it clockwise as seen from above.
        holder.simdEulerAngles.y -= Float(rotation)
    }
}
#endif
