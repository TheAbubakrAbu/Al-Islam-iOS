#if os(iOS)
import SwiftUI
import SceneKit
import Combine
import CoreLocation

// The Earth in At a Glance (Abu, 2026-12-13: "for at a glance add the flight mode globe thing could
// be fireeee and even if I can't zoom in allow me to at least rotate and whatnot and wait let me zoom
// in just don't increase the detail actually"). Flight Mode's globe (FlightGlobe.swift) drawn for
// where you are: you as a dot with your city's name, the shortest way to Makkah dotted across the
// Earth (the Qiblah is the direction that line sets out in), home when you are away from it, and the
// side of the Earth where it is night right now. The tile opens it over the whole screen, where a
// finger turns it, a pinch brings it closer, and a beam from your dot shows where the phone points.
//
// The full-screen Earth is drawn by SceneKit, on the graphics chip, like the moon (`MoonViewer`).
// It was a SwiftUI Canvas that projected all seventeen thousand coastline points and blurred the
// night on every movement of a finger, about half the main thread while turning (Abu, 2026-12-14:
// "Earth is mad laggy bro horrible experience"). The coastlines are now painted once per opening
// into a map wrapped round a sphere (`EarthTexture`), and turning it moves only a camera. The same
// 68 KB of coastlines at every zoom: nothing is downloaded, and close up the outlines soften.

// MARK: - The scene

enum EarthGlobe {
    static let makkah = FlightCoordinate(latitude: QiblaView.kaabaCoordinate.latitude,
                                         longitude: QiblaView.kaabaCoordinate.longitude)

    /// Closer to the Kaaba than this there is no way to draw: the dot is on it.
    private static let atMakkah = 1_000.0
    /// Home gets a mark of its own only this far away: nearer, the dot is home.
    private static let awayFromHome = 30_000.0
    /// How far from the middle of the view a mark may be and still be well inside the near side.
    private static let inView = 75.0 * .pi / 180

    struct Home: Equatable {
        let coordinate: FlightCoordinate
        let label: String
    }

    /// Home, when it is set and somewhere other than where you are.
    static func home(_ location: Location?, here: FlightCoordinate?) -> Home? {
        guard let location, let coordinate = Self.here(location) else { return nil }
        if let here, FlightGeometry.distance(from: here, to: coordinate) < awayFromHome { return nil }
        return Home(coordinate: coordinate, label: location.displayCity)
    }

    /// Where the view rests: halfway along the way to Makkah, so you and the Kaaba are both on the
    /// near side (centred on New York, the Kaaba, 93° away, would be just over the edge). With home
    /// marked as well, the middle of the three, when all three fit.
    static func rest(here: FlightCoordinate, home: FlightCoordinate? = nil) -> FlightCoordinate {
        guard FlightGeometry.distance(from: here, to: makkah) > atMakkah else { return here }
        let pair = FlightGeometry.interpolate(from: here, to: makkah, fraction: 0.5)
        guard let home else { return pair }
        let sum = [here, makkah, home].map(WorldLand.unit).reduce(SIMD3<Float>(0, 0, 0), +)
        let length = (sum * sum).sum().squareRoot()
        guard length > 0.1 else { return pair }
        let middle = sum / length
        let center = FlightCoordinate(latitude: Double(asin(middle.z)) * 180 / .pi,
                                      longitude: Double(atan2(middle.y, middle.x)) * 180 / .pi)
        let fits = [here, makkah, home].allSatisfy { FlightGeometry.angle(from: center, to: $0) < inView }
        return fits ? center : pair
    }

    /// You, the way to Makkah, home, and the night as it stands at `date`.
    static func scene(here: FlightCoordinate?, hereLabel: String? = nil, home: Home? = nil, date: Date) -> FlightGlobeScene {
        // The sun to the ten minutes: the night's edge moves 2.5° in that time, and a scene that
        // changed every second would draw the globe again on every tick of the card around it.
        let step: TimeInterval = 600
        let sunDate = Date(timeIntervalSinceReferenceDate: (date.timeIntervalSinceReferenceDate / step).rounded(.down) * step)
        let sun = FlightGlobeScene.subsolarPoint(at: sunDate)
        guard let here else {
            return FlightGlobeScene(center: makkah, course: nil, origin: nil, originLabel: nil,
                                    destination: makkah, destinationLabel: String(localized: "Makkah"), sun: sun)
        }
        let far = FlightGeometry.distance(from: here, to: makkah) > atMakkah
        let way = far ? (0...96).map { FlightGeometry.interpolate(from: here, to: makkah, fraction: Double($0) / 96) } : []
        return FlightGlobeScene(center: rest(here: here, home: home?.coordinate), course: nil,
                                origin: here, originLabel: hereLabel,
                                destination: far ? makkah : nil, destinationLabel: far ? String(localized: "Makkah") : nil,
                                ahead: way, sun: sun, home: home?.coordinate, homeLabel: home?.label)
    }

    /// The phone's place, when it has one.
    static func here(_ location: Location?) -> FlightCoordinate? {
        guard let location, location.latitude != 1000, location.longitude != 1000 else { return nil }
        return FlightCoordinate(latitude: location.latitude, longitude: location.longitude)
    }

    /// The globe symbol turned to your side of the world.
    static func symbol(longitude: Double) -> String {
        switch longitude {
        case ..<(-25): return "globe.americas.fill"
        case ..<60: return "globe.europe.africa.fill"
        default: return "globe.asia.australia.fill"
        }
    }
}

// MARK: - The screen

/// The Earth over the whole screen, from the At a Glance tile: the moon viewer's way of being shown
/// (`MoonViewer`), the X on the right and the way back on the left, a panel under the globe.
struct EarthViewer: View {
    private let settings = Settings.shared
    @Environment(\.dismiss) private var dismiss

    /// Where you are, as it was when the screen opened, moved on only by a real move. Not the live
    /// value: the live state publishes for things this screen never shows (the altitude, every few
    /// seconds on a phone), and every publish drew the whole screen again in the middle of a drag.
    @State private var location = LiveState.shared.currentLocation

    /// The night is drawn as it was when the screen opened.
    private let opened = Date()
    /// Bumped to send the globe back to where it opened.
    @State private var resetToken = 0
    /// True once the globe has been turned or zoomed away from rest, which shows the way back.
    @State private var isAway = false
    @State private var showsHint = true
    /// False until the globe's first frame is on screen; until then the flat drawing stands in.
    @State private var globeReady = false
    /// True once the stand-in has faded: then it leaves the screen, so it is never drawn again.
    @State private var standInGone = false
    /// The bar and the panel, in global space: the Earth rests in what they leave.
    @State private var topBarFrame: CGRect = .zero
    @State private var panelFrame: CGRect = .zero
    /// The hint above the panel on a narrow screen. The Earth stops above it, so the hint never sits
    /// on the globe's edge; it keeps its place after it fades, so the Earth never jumps.
    @State private var hintFrame: CGRect = .zero

    var body: some View {
        let here = EarthGlobe.here(location)
        let home = EarthGlobe.home(settings.homeLocation, here: here)
        let scene = EarthGlobe.scene(here: here, hereLabel: location?.displayCity, home: home, date: opened)
        let tint = settings.accentColor.color
        GeometryReader { root in
            let wide = root.size.width > root.size.height * 1.1
            ZStack {
                GeometryReader { canvas in
                    let disc = restingDisc(canvas: canvas.frame(in: .global), wide: wide)
                    EarthGlobe3D(scene: scene, disc: disc, tint: UIColor(tint), resetToken: resetToken,
                                 onInteract: hideHint,
                                 onAwayChange: { away in withAnimation(.easeInOut(duration: 0.2)) { isAway = away } },
                                 onReady: globeDidAppear)

                    // The tile's flat drawing, exactly where and as large as the globe will be, while
                    // the map is painted and the shader is built (a few tenths of a second). The screen
                    // grows out of the tile with this one in it, and it gives way to the globe when
                    // the first frame is up.
                    if !standInGone {
                        FlightGlobe(scene: scene, hereTint: tint, disc: disc)
                            .opacity(globeReady ? 0 : 1)
                            .allowsHitTesting(false)
                    }
                }
                .ignoresSafeArea()

                chrome(wide: wide, here: here)
            }
        }
        .background(Color.black.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        // The panel has to leave the Earth most of the screen.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .statusBarHidden()
        .task {
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            hideHint()
        }
        .onReceive(LiveState.shared.$currentLocation) { latest in
            guard let latest, let now = location else {
                if location == nil { location = latest }
                return
            }
            let moved = FlightGeometry.distance(from: FlightCoordinate(latitude: now.latitude, longitude: now.longitude),
                                                to: FlightCoordinate(latitude: latest.latitude, longitude: latest.longitude))
            if moved > 1_000 || latest.displayCity != now.displayCity { location = latest }
        }
    }

    private func globeDidAppear() {
        withAnimation(.easeOut(duration: 0.35)) { globeReady = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { standInGone = true }
    }

    /// The square the Earth fills at rest, in the canvas's own points: under the bar and above the
    /// panel, or right of the panel on a wide screen. Before the first layout reports the two, a
    /// plain inset.
    private func restingDisc(canvas: CGRect, wide: Bool) -> CGRect {
        let whole = CGRect(origin: .zero, size: canvas.size)
        var region: CGRect
        if topBarFrame == .zero || panelFrame == .zero {
            region = whole.insetBy(dx: 16, dy: 80)
        } else {
            let top = topBarFrame.maxY - canvas.minY
            if wide {
                let left = panelFrame.maxX - canvas.minX
                region = CGRect(x: left, y: top, width: canvas.width - left, height: panelFrame.maxY - canvas.minY - top)
            } else {
                let bottom = hintFrame == .zero ? panelFrame.minY : min(hintFrame.minY, panelFrame.minY)
                region = CGRect(x: 0, y: top, width: canvas.width, height: bottom - canvas.minY - top)
            }
            region = region.insetBy(dx: 12, dy: 10)
        }
        let side = max(min(region.width, region.height), 60)
        return CGRect(x: region.midX - side / 2, y: region.midY - side / 2, width: side, height: side)
    }

    private func hideHint() {
        guard showsHint else { return }
        withAnimation(.easeOut(duration: 0.4)) { showsHint = false }
    }

    // MARK: Chrome

    @ViewBuilder
    private func chrome(wide: Bool, here: FlightCoordinate?) -> some View {
        VStack(spacing: 0) {
            topBar
                .reportingFrame(into: $topBarFrame)

            Spacer(minLength: 0)

            if wide {
                HStack(alignment: .bottom, spacing: 0) {
                    panel(here)
                        .frame(width: 350)
                        .reportingFrame(into: $panelFrame)
                    Spacer(minLength: 0)
                }
            } else {
                hint
                    .reportingFrame(into: $hintFrame)
                    .padding(.bottom, 10)
                panel(here)
                    .frame(maxWidth: 560)
                    .reportingFrame(into: $panelFrame)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .overlay(alignment: .bottom) {
            if wide {
                hint.padding(.bottom, 16)
            }
        }
    }

    private var hint: some View {
        Text("Drag to turn, pinch to zoom")
            .font(.caption)
            .foregroundStyle(.white.opacity(0.7))
            .multilineTextAlignment(.center)
            .opacity(showsHint ? 1 : 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            if isAway {
                circleButton("arrow.counterclockwise") {
                    resetToken &+= 1
                }
                .accessibilityLabel("Reset View")
                .transition(.scale.combined(with: .opacity))
            }

            Spacer()

            // Where every full-screen overlay in the app keeps its X (`FocusOverlay`).
            circleButton("xmark") {
                dismiss()
            }
            .accessibilityLabel("Close")
        }
        .padding(.top, 8)
    }

    private func circleButton(_ systemImage: String, action: @escaping () -> Void) -> some View {
        Button {
            settings.hapticFeedback()
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(settings.accentColor.color)
                .frame(width: 36, height: 36)
                .contentShape(Circle())
                .conditionalGlassEffect(circle: true)
        }
        .buttonStyle(.plain)
    }

    // MARK: Panel

    private func panel(_ here: FlightCoordinate?) -> some View {
        let qibla = here.map { GlanceCard.qiblaValues(latitude: $0.latitude, longitude: $0.longitude) }
        return VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(location?.displayCity ?? String(localized: "Earth"))
                    .font(.title3.weight(.bold))
                    .foregroundColor(.primary)

                if let here {
                    Text(FlightFormat.position(here))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            if let qibla, let bearing = qibla.bearing, let distance = qibla.distance {
                // Both tiles as tall as the taller, like the moon's.
                HStack(spacing: 10) {
                    valueTile(String(localized: "Qiblah"), bearing)
                    valueTile(String(localized: "Distance to Makkah"), distance)
                }
                .fixedSize(horizontal: false, vertical: true)
            }

            // The beam is drawn only where there is a compass to steer it, so only there is it explained.
            Group {
                if CLLocationManager.headingAvailable() {
                    Text(String(localized: "The dotted line is the shortest way to Makkah, and your Qiblah is the direction it sets out in. The beam from your dot shows where your phone points, and the shaded side of the Earth is in night right now.").namingThisDevice)
                } else {
                    Text("The dotted line is the shortest way to Makkah, and your Qiblah is the direction it sets out in. The shaded side of the Earth is in night right now.")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .conditionalGlassEffect(rectangle: true)
    }

    private func valueTile(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.localizedUppercase)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)

            Text(value.localizedDigits)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.primary)
        }
        // Wraps at large text rather than each tile shrinking on its own (Abu, 2026-12-10: "it's chopped").
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.07)))
        .accessibilityElement(children: .combine)
    }
}

private extension View {
    /// Keeps `frame` at this view's frame in global space.
    func reportingFrame(into frame: Binding<CGRect>) -> some View {
        background(GeometryReader { geo in
            Color.clear
                .onAppear { frame.wrappedValue = geo.frame(in: .global) }
                .onChange(of: geo.frame(in: .global)) { frame.wrappedValue = $0 }
        })
    }
}

// MARK: - The globe

private struct EarthGlobe3D: UIViewRepresentable {
    let scene: FlightGlobeScene
    /// Where the Earth rests at zoom 1, in this view's points (the stand-in's `disc`).
    let disc: CGRect
    let tint: UIColor
    let resetToken: Int
    let onInteract: () -> Void
    let onAwayChange: (Bool) -> Void
    let onReady: () -> Void

    func makeCoordinator() -> EarthGlobeController { EarthGlobeController() }

    func makeUIView(context: Context) -> EarthGlobeView {
        context.coordinator.makeView()
    }

    func updateUIView(_ view: EarthGlobeView, context: Context) {
        let controller = context.coordinator
        controller.onInteract = onInteract
        controller.onAwayChange = onAwayChange
        controller.onReady = onReady
        controller.show(scene, tint: tint)
        controller.setDisc(disc)
        controller.reset(token: resetToken)
    }

    static func dismantleUIView(_ view: EarthGlobeView, coordinator: EarthGlobeController) {
        coordinator.stop()
    }
}

/// An `SCNView` that tells its controller when its size changes: the framing is worked out from it.
final class EarthGlobeView: SCNView {
    var onLayout: ((CGSize) -> Void)?

    override func layoutSubviews() {
        super.layoutSubviews()
        onLayout?(bounds.size)
    }
}

/// The scene and the hands on it, built the moon's way (`MoonGlobeController`): the Earth stands
/// still and the camera orbits it, yaw (longitude) over pitch (latitude), north up. The camera is
/// ORTHOGRAPHIC, as the flat drawing is, so the globe at rest is the tile's picture to the point and
/// the stand-in can give way to it without a jump.
///
/// World axes: +y through the north pole, +z through 0° N 0° E (where `SCNSphere` puts the middle of
/// its map), +x through 0° N 90° E.
final class EarthGlobeController: NSObject, UIGestureRecognizerDelegate, SCNSceneRendererDelegate {
    private let scene = SCNScene()
    private let yawNode = SCNNode()
    private let pitchNode = SCNNode()
    private let cameraNode = SCNNode()
    private let camera = SCNCamera()
    private let earthMaterial = SCNMaterial()
    private let glowMaterial = SCNMaterial()
    private let routeNode = SCNNode()
    private let marksNode = SCNNode()
    private weak var view: EarthGlobeView?
    private var link: CADisplayLink?

    var onInteract: () -> Void = {}
    var onAwayChange: (Bool) -> Void = { _ in }
    var onReady: () -> Void = {}
    /// Set once the first frame with the scene in it has rendered (on SceneKit's render thread).
    private var hasRendered = false

    /// The point in the middle of the view, in degrees. Longitude is left unwrapped while turning, so
    /// an easing turn never takes the long way round past the date line.
    private var latitude = 0.0
    private var longitude = 0.0
    /// How many times the resting size.
    private var zoom = 1.0
    private var pinchStartZoom = 1.0
    /// Degrees per second of latitude and longitude, from the end of a drag.
    private var velocity = SIMD2<Double>(0, 0)
    /// The place the finger took hold of: it is kept under the finger (or under the middle of two)
    /// for the whole drag. Nil when the drag began off the Earth, which then turns it by distance.
    private var held: FlightCoordinate?
    private var heldTouches = 0
    private var lastTouch: CGPoint = .zero
    private var isDragging = false
    /// The place under the pinch, kept there while it zooms when no drag is holding one.
    private var pinchHeld: FlightCoordinate?
    /// The last moments of a drag, to carry its speed on after the finger lifts.
    private var recent: [(time: CFTimeInterval, latitude: Double, longitude: Double)] = []
    /// A turn or zoom easing to a place (going back, the double-tap).
    private var easing: (from: SIMD3<Double>, to: SIMD3<Double>, start: CFTimeInterval, duration: Double)?
    private var disc: CGRect = .zero
    private var size: CGSize = .zero
    private var shown: FlightGlobeScene?
    private var tint: UIColor?
    private var rest = FlightCoordinate(latitude: 0, longitude: 0)
    private var resetToken: Int?
    private var isAway = false
    /// The dotted way's spacing step, so it is rebuilt only when the zoom crosses a doubling.
    private var routeLevel: Int?
    private var routeRadius: CGFloat = 0

    private var marks: [Mark] = []
    private var hereMark: Mark?
    /// The heading beam: rides your dot, in the plane of the ground there.
    private let beamNode = SCNNode()
    private let beamTurn = SCNNode()
    private var heading: Double?
    private let compass = LocalQiblaCompass { Settings.shared.currentLocation }
    private var compassWatch: AnyCancellable?

    static let zoomRange: ClosedRange<Double> = 1...6
    /// Where the camera sits on its axis, in Earth radii: well clear, since the view is orthographic.
    private static let cameraDistance: Float = 10

    func makeView() -> EarthGlobeView {
        let view = EarthGlobeView(frame: .zero, options: nil)
        view.backgroundColor = .black
        view.antialiasingMode = .multisampling4X
        view.pointOfView = cameraNode
        // The panel under it says what it shows; VoiceOver reads that, not a picture.
        view.isAccessibilityElement = false
        view.accessibilityElementsHidden = true
        view.onLayout = { [weak self] size in self?.layout(size) }
        buildScene()
        addGestures(to: view)
        self.view = view
        view.delegate = self
        #if DEBUG
        // Screenshot hooks (a pinch cannot be scripted): `-earthZoom <x>` opens that close,
        // `-earthTurn <degrees>` turned that far east, `-earthCenter <lat,lon>` looking straight down
        // on a place.
        let arguments = ProcessInfo.processInfo.arguments
        func value(_ name: String) -> Double? {
            guard let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
            return Double(arguments[index + 1])
        }
        debugZoom = value("-earthZoom").map { min(max($0, Self.zoomRange.lowerBound), Self.zoomRange.upperBound) }
        debugTurn = value("-earthTurn")
        if let index = arguments.firstIndex(of: "-earthCenter"), arguments.indices.contains(index + 1) {
            let parts = arguments[index + 1].split(separator: ",").compactMap { Double($0) }
            if parts.count == 2 { debugCenter = FlightCoordinate(latitude: parts[0], longitude: parts[1]) }
        }
        #endif
        // The map is painted off the main thread (a tenth of a second or so), and the scene goes up
        // only once it is on the sphere and the shaders are built. The flat stand-in covers the wait.
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let map = EarthTexture.make()
            DispatchQueue.main.async {
                guard let self, let view = self.view else { return }
                self.earthMaterial.diffuse.contents = map
                view.prepare([self.scene]) { [weak self, weak view] _ in
                    DispatchQueue.main.async {
                        guard let self, let view else { return }
                        view.scene = self.scene
                        view.pointOfView = self.cameraNode
                    }
                }
            }
        }
        startCompass()
        return view
    }

    #if DEBUG
    private var debugZoom: Double?
    private var debugTurn: Double?
    private var debugCenter: FlightCoordinate?
    #endif

    func stop() {
        link?.invalidate()
        link = nil
        compassWatch = nil
        compass.stop()
    }

    func renderer(_ renderer: SCNSceneRenderer, didRenderScene scene: SCNScene, atTime time: TimeInterval) {
        guard !hasRendered, scene === self.scene else { return }
        hasRendered = true
        DispatchQueue.main.async { [weak self] in self?.onReady() }
    }

    // MARK: Scene

    private func buildScene() {
        scene.background.contents = UIColor.black

        let sphere = SCNSphere(radius: 1)
        sphere.segmentCount = 144
        earthMaterial.lightingModel = .constant
        earthMaterial.diffuse.contents = UIColor.black
        earthMaterial.diffuse.mipFilter = .linear
        earthMaterial.diffuse.maxAnisotropy = 8
        earthMaterial.diffuse.wrapS = .repeat
        earthMaterial.shaderModifiers = [.fragment: Self.earthShader]
        earthMaterial.setValue(NSValue(scnVector3: SCNVector3(0, 0, 1)), forKey: "sunDirection")
        earthMaterial.setValue(NSNumber(value: Float(0.55)), forKey: "coastStrength")
        earthMaterial.setValue(NSNumber(value: Float(0.07)), forKey: "duskWidth")
        sphere.firstMaterial = earthMaterial
        scene.rootNode.addChildNode(SCNNode(geometry: sphere))

        camera.usesOrthographicProjection = true
        camera.zNear = 1
        camera.zFar = 30
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0, Self.cameraDistance)
        pitchNode.addChildNode(cameraNode)
        yawNode.addChildNode(pitchNode)
        scene.rootNode.addChildNode(yawNode)

        // The air: a thin glow past the edge, on a card behind the Earth that turns with the camera.
        let glowCard = SCNPlane(width: 2.6, height: 2.6)
        glowMaterial.lightingModel = .constant
        glowMaterial.diffuse.contents = UIColor.white
        glowMaterial.blendMode = .add
        glowMaterial.writesToDepthBuffer = false
        glowMaterial.shaderModifiers = [.fragment: Self.glowShader]
        glowMaterial.setValue(NSNumber(value: Float(180)), forKey: "pointsPerUnit")
        glowCard.firstMaterial = glowMaterial
        let glow = SCNNode(geometry: glowCard)
        glow.position = SCNVector3(0, 0, -1.5)
        glow.renderingOrder = 1
        pitchNode.addChildNode(glow)

        routeNode.renderingOrder = 5
        scene.rootNode.addChildNode(routeNode)
        scene.rootNode.addChildNode(marksNode)

        beamNode.addChildNode(beamTurn)
        let beamCard = SCNPlane(width: CGFloat(Self.beamLength), height: CGFloat(Self.beamLength))
        beamCard.firstMaterial = Self.flatMaterial(Self.beamImage(tint: .white))
        let beamPlane = SCNNode(geometry: beamCard)
        beamPlane.position = SCNVector3(0, Self.beamLength / 2, 0)
        beamPlane.renderingOrder = 10
        beamTurn.addChildNode(beamPlane)
        beamNode.opacity = 0
        scene.rootNode.addChildNode(beamNode)
    }

    /// The Earth's colours, from a map whose red is land, green the coastline and blue the grid
    /// (`EarthTexture`), mixed the way the flat drawing layers them (`FlightGlobe.draw`): the sea lit
    /// from the upper left, the grid on the sea, the land and its edge, the night, softened at dusk
    /// as the blur softens it (`duskWidth`), and the ball's own shade toward its rim. Worked in the
    /// drawing's colour space and handed back linear through the sRGB curve, which is how SceneKit
    /// renders; a plain power curve left the deep sea a few levels darker than the stand-in.
    private static let earthShader = """
    #pragma arguments
    float3 sunDirection;
    float coastStrength;
    float duskWidth;
    #pragma body
    float3 mask = _surface.diffuse.rgb;
    float3 n = normalize(_surface.normal);
    float t = saturate(length(n.xy - float2(-0.35, 0.40)) / 1.55);
    float3 ocean = mix(mix(float3(0.20, 0.47, 0.78), float3(0.07, 0.22, 0.50), saturate(t * 2.0)),
                       float3(0.03, 0.10, 0.28), saturate(t * 2.0 - 1.0));
    float3 c = mix(ocean, float3(1.0), mask.b * 0.09 * (1.0 - mask.r));
    c = mix(c, float3(0.56, 0.82, 0.62), mask.r);
    c = mix(c, float3(0.80, 0.95, 0.82), mask.g * coastStrength);
    float3 sunView = normalize((scn_frame.viewTransform * float4(sunDirection, 0.0)).xyz);
    float night = (1.0 - smoothstep(-duskWidth, duskWidth, dot(n, sunView))) * 0.62;
    c = mix(c, float3(0.01, 0.02, 0.10), night);
    c = mix(c, float3(0.0), saturate((length(n.xy) - 0.72) / 0.28) * 0.34);
    float3 lit = mix(c / 12.92, pow((c + 0.055) / 1.055, float3(2.4)), step(float3(0.04045), c));
    _output.color = float4(lit, 1.0);
    """

    /// The glow the flat drawing puts round the disc: white fading from 30% at the edge to nothing
    /// eight points out, whatever the zoom (`pointsPerUnit` is the Earth's radius in points).
    private static let glowShader = """
    #pragma arguments
    float pointsPerUnit;
    #pragma body
    float4 middle = scn_node.modelViewTransform * float4(0.0, 0.0, 0.0, 1.0);
    float r = length(_surface.position.xy - middle.xy);
    float inner = 1.0 - 1.0 / pointsPerUnit;
    float u = saturate((r - inner) / (8.0 / pointsPerUnit));
    float a = u < 0.5 ? mix(0.30, 0.10, u * 2.0) : mix(0.10, 0.0, u * 2.0 - 1.0);
    a = a <= 0.04045 ? a / 12.92 : pow((a + 0.055) / 1.055, 2.4);
    _output.color = float4(a, a, a, 1.0);
    """

    /// A flat card's material: an image, unlit, drawn over everything in its rendering order (each
    /// mark's visibility is worked out by hand from the side of the Earth it is on).
    private static func flatMaterial(_ image: UIImage) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = image
        material.diffuse.mipFilter = .linear
        material.readsFromDepthBuffer = false
        material.writesToDepthBuffer = false
        material.blendMode = .alpha
        return material
    }

    /// A unit vector in the scene's axes.
    static func point(_ coordinate: FlightCoordinate) -> SIMD3<Float> {
        let lat = coordinate.latitude * .pi / 180, lon = coordinate.longitude * .pi / 180
        return SIMD3(Float(cos(lat) * sin(lon)), Float(sin(lat)), Float(cos(lat) * cos(lon)))
    }

    // MARK: What it shows

    func show(_ scene: FlightGlobeScene, tint: UIColor) {
        guard scene != shown || tint != self.tint else { return }
        let first = shown == nil
        let restMoved = scene.center != shown?.center
        shown = scene
        self.tint = tint

        let sun = Self.point(scene.sun)
        earthMaterial.setValue(NSValue(scnVector3: SCNVector3(sun.x, sun.y, sun.z)), forKey: "sunDirection")

        rest = scene.center
        if first {
            latitude = rest.latitude
            longitude = rest.longitude
            #if DEBUG
            if let debugZoom { zoom = debugZoom }
            if let debugTurn { longitude += debugTurn }
            if let debugCenter {
                latitude = debugCenter.latitude
                longitude = debugCenter.longitude
            }
            #endif
        } else if restMoved && !isAway {
            latitude = rest.latitude
            longitude = rest.longitude
        }

        // The marks: Makkah, home, and you on top with the beam under you.
        marksNode.childNodes.forEach { $0.removeFromParentNode() }
        marks = []
        hereMark = nil
        if let destination = scene.destination {
            marks.append(Mark(at: destination, icon: Self.makkahImage(), label: scene.destinationLabel, order: 12))
        }
        if let home = scene.home {
            marks.append(Mark(at: home, icon: Self.homeImage(tint: tint), label: scene.homeLabel, order: 11))
        }
        if let origin = scene.origin {
            let mark = Mark(at: origin, icon: Self.hereImage(tint: tint), label: scene.originLabel, order: 13)
            marks.append(mark)
            hereMark = mark
            placeBeam(at: origin, tint: tint)
        }
        marks.forEach { marksNode.addChildNode($0.node) }

        routeLevel = nil
        applyCamera()
        updateAway()
    }

    private func placeBeam(at place: FlightCoordinate, tint: UIColor) {
        // The ground's own axes there: east, north and up, so the beam lies flat on the Earth and
        // leans away as the place turns toward the edge.
        let lat = place.latitude * .pi / 180, lon = place.longitude * .pi / 180
        let up = Self.point(place) * 1.003
        let east = SIMD3<Float>(Float(cos(lon)), 0, Float(-sin(lon)))
        let north = SIMD3<Float>(Float(-sin(lat) * sin(lon)), Float(cos(lat)), Float(-sin(lat) * cos(lon)))
        let normal = Self.point(place)
        beamNode.simdTransform = simd_float4x4(SIMD4(east, 0), SIMD4(north, 0), SIMD4(normal, 0), SIMD4(up, 1))
        if let plane = beamTurn.childNodes.first?.geometry {
            plane.firstMaterial = Self.flatMaterial(Self.beamImage(tint: tint))
        }
        applyHeading()
    }

    // MARK: Heading

    private func startCompass() {
        compassWatch = compass.$direction.combineLatest(compass.$hasHeading)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] direction, hasHeading in
                guard let self else { return }
                if hasHeading, let bearing = self.compass.bearingDegrees {
                    self.heading = LocalQiblaCompass.normalizedDegrees(bearing - direction)
                } else {
                    self.heading = nil
                }
                self.applyHeading()
            }
        compass.start()
    }

    private func applyHeading() {
        if let heading {
            // Clockwise from north, seen from above: a turn the other way round the ground's "up".
            beamTurn.simdEulerAngles = SIMD3(0, 0, Float(-heading * .pi / 180))
        }
        updateMarks()
    }

    // MARK: Framing

    private func layout(_ size: CGSize) {
        guard size != self.size else { return }
        self.size = size
        applyCamera()
    }

    func setDisc(_ disc: CGRect) {
        guard disc != self.disc else { return }
        self.disc = disc
        applyCamera()
    }

    /// The Earth's radius on screen at rest, in points: the flat drawing's (`FlightGlobe.draw`).
    private var restRadius: CGFloat {
        let area = disc.isEmpty ? CGRect(origin: .zero, size: size) : disc
        return max(min(area.width, area.height) / 2 - 7, 10)
    }

    /// Points to scene units at the current zoom.
    private var unitsPerPoint: Float { Float(1 / (restRadius * CGFloat(zoom))) }

    /// Places the camera for the turn, the zoom and the disc. The camera slides sideways in its own
    /// plane to put the Earth in the middle of the disc (a lens shift, as the moon's does), and its
    /// scale is the one at which a scene unit, the Earth's radius, is `restRadius x zoom` points.
    private func applyCamera() {
        guard size.width > 0, size.height > 0 else { return }
        let area = disc.isEmpty ? CGRect(origin: .zero, size: size) : disc
        let perPoint = unitsPerPoint
        camera.orthographicScale = Double(size.height / 2) * Double(perPoint)
        let shiftX = Float(area.midX - size.width / 2)
        let shiftY = Float(area.midY - size.height / 2)
        cameraNode.position = SCNVector3(-shiftX * perPoint, shiftY * perPoint, Self.cameraDistance)
        yawNode.simdEulerAngles = SIMD3(0, Float(longitude * .pi / 180), 0)
        pitchNode.simdEulerAngles = SIMD3(Float(-latitude * .pi / 180), 0, 0)

        glowMaterial.setValue(NSNumber(value: Float(restRadius * CGFloat(zoom))), forKey: "pointsPerUnit")
        // A thicker line at a closer look reads as heavier, so it fades as it grows.
        earthMaterial.setValue(NSNumber(value: Float(0.55 / zoom.squareRoot())), forKey: "coastStrength")
        // Dusk as soft as the flat drawing's blur: 7% of the Earth's radius, at most 26 points.
        earthMaterial.setValue(NSNumber(value: Float(min(0.07, 26 / (Double(restRadius) * zoom)))), forKey: "duskWidth")
        rebuildRouteIfNeeded()
        updateMarks()
    }

    /// The dotted way, five points apart at every doubling of the zoom: dots as far apart on the
    /// ground at any zoom would spread to thirty points close up.
    private func rebuildRouteIfNeeded() {
        let level = Int(log2(max(zoom, 1)).rounded(.down))
        guard level != routeLevel || restRadius != routeRadius else { return }
        routeLevel = level
        routeRadius = restRadius
        guard let scene = shown, let first = scene.ahead.first, let last = scene.ahead.last else {
            routeNode.geometry = nil
            return
        }
        let spacing = 5 / (Double(restRadius) * pow(2, Double(level)))
        let span = FlightGeometry.angle(from: first, to: last)
        let count = max(Int(span / spacing), 2)
        var positions: [SCNVector3] = []
        positions.reserveCapacity(count + 1)
        for index in 0...count {
            let place = FlightGeometry.interpolate(from: first, to: last, fraction: Double(index) / Double(count))
            let at = Self.point(place) * 1.003
            positions.append(SCNVector3(at.x, at.y, at.z))
        }
        let element = SCNGeometryElement(indices: Array(0..<Int32(positions.count)), primitiveType: .point)
        // A dot 1.6 points across at any zoom, as the flat drawing's dash is.
        let radius = 1.1 * (view?.contentScaleFactor ?? UIScreen.main.scale)
        element.pointSize = 0.001
        element.minimumPointScreenSpaceRadius = radius
        element.maximumPointScreenSpaceRadius = radius
        let geometry = SCNGeometry(sources: [SCNGeometrySource(vertices: positions)], elements: [element])
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = UIColor(white: 1, alpha: 0.9)
        material.writesToDepthBuffer = false
        geometry.firstMaterial = material
        routeNode.geometry = geometry
    }

    /// Keeps every mark the same size on screen, hides the ones on the far side (fading them at the
    /// edge, as the flat drawing drops them), and puts a name under its mark near the top of the
    /// disc so it stays on the Earth.
    private func updateMarks() {
        let perPoint = unitsPerPoint
        let toward = Self.point(FlightCoordinate(latitude: latitude, longitude: longitude))
        let lat = latitude * .pi / 180, lon = longitude * .pi / 180
        let up = SIMD3<Float>(Float(-sin(lat) * sin(lon)), Float(cos(lat)), Float(-sin(lat) * cos(lon)))
        for mark in marks {
            let facing = (mark.unit * toward).sum()
            // Never quite 1: SceneKit draws a see-through node with its own pipeline, built the first
            // time one is drawn. A mark that rested fully opaque had that built in the middle of the
            // first drag that faded it at the edge, a quarter-second hitch. Kept always a hair short of
            // opaque, it is built with the first frame, which the flat stand-in still covers.
            mark.node.opacity = CGFloat(min(max((facing - 0.02) / 0.08, 0), 0.999))
            mark.node.simdScale = SIMD3(repeating: perPoint)
            mark.placeLabel(height: (mark.unit * up).sum())
        }
        beamNode.simdScale = SIMD3(repeating: perPoint)
        beamNode.opacity = heading == nil ? 0 : (hereMark?.node.opacity ?? 0)
    }

    func reset(token: Int) {
        guard let current = resetToken else {
            resetToken = token
            return
        }
        guard token != current else { return }
        resetToken = token
        goBack()
    }

    private func updateAway() {
        let away = abs(zoom - 1) > 0.01
            || FlightGeometry.angle(from: FlightCoordinate(latitude: latitude, longitude: longitude), to: rest) > 0.01
        guard away != isAway else { return }
        isAway = away
        let callback = onAwayChange
        DispatchQueue.main.async { callback(away) }
    }

    // MARK: Hands

    private func addGestures(to view: UIView) {
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        // Two fingers turn it too, so a pinch can move the Earth as it zooms and a finger left behind
        // after a pinch carries on turning it.
        pan.maximumNumberOfTouches = 2
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        for recognizer in [pan, pinch, doubleTap] as [UIGestureRecognizer] {
            recognizer.delegate = self
            view.addGestureRecognizer(recognizer)
        }
    }

    private func isOwn(_ recognizer: UIGestureRecognizer) -> Bool {
        recognizer.view === view
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        isOwn(gestureRecognizer) && isOwn(other)
    }

    /// Anything that is not the globe's own (the zoom transition's pull-down-to-close above all) waits
    /// for the globe's turn and pinch to fail, so turning the Earth downward never drags the screen
    /// away. The X closes it.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
        !isOwn(other) && !(gestureRecognizer is UITapGestureRecognizer)
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard let view else { return }
        let touch = gesture.location(in: view)
        switch gesture.state {
        case .began:
            stopMotion()
            onInteract()
            isDragging = true
            // Taken hold of where the finger is NOW, not where it first came down: the pan starts
            // ten points along, and catching up on those in one frame was a jump at every start.
            hold(at: touch, touches: gesture.numberOfTouches)
        case .changed:
            // A finger added or lifted moves the middle of the touches: take hold again there
            // rather than jump the Earth to the new middle.
            if gesture.numberOfTouches != heldTouches {
                hold(at: touch, touches: gesture.numberOfTouches)
                return
            }
            follow(touch)
        case .ended:
            isDragging = false
            fling()
        default:
            isDragging = false
            recent = []
        }
    }

    private func hold(at touch: CGPoint, touches: Int) {
        held = place(at: touch)
        heldTouches = touches
        lastTouch = touch
        recent = [(CACurrentMediaTime(), latitude, longitude)]
    }

    /// The held place under the finger, or, for a drag that began off the Earth, a turn by the
    /// distance moved.
    private func follow(_ touch: CGPoint) {
        if let held {
            keep(held, under: touch)
        } else {
            turn(by: SIMD2(Double(touch.x - lastTouch.x), Double(touch.y - lastTouch.y)))
        }
        lastTouch = touch
        let now = CACurrentMediaTime()
        recent.append((now, latitude, longitude))
        recent.removeAll { now - $0.time > 0.12 }
        applyCamera()
        updateAway()
    }

    /// The finger's speed over its last tenth of a second, carried on as the Earth's own. Nothing
    /// carries on when the finger stopped before it lifted.
    private func fling() {
        let now = CACurrentMediaTime()
        defer { recent = [] }
        guard let last = recent.last, now - last.time < 0.05,
              let first = recent.first(where: { now - $0.time <= 0.1 }), last.time - first.time > 0.01
        else { return }
        let span = last.time - first.time
        velocity = SIMD2((last.latitude - first.latitude) / span, (last.longitude - first.longitude) / span)
        if pointsPerSecond(velocity) > 60 { startLink() } else { velocity = .zero }
    }

    /// A turn of `degrees` per second as points per second on the screen, at the middle of the view.
    private func pointsPerSecond(_ degrees: SIMD2<Double>) -> Double {
        let across = degrees.y * cos(latitude * .pi / 180)
        return (degrees.x * degrees.x + across * across).squareRoot() * .pi / 180 * Double(restRadius) * zoom
    }

    /// A drag that began off the Earth: the surface moves about as far as the finger. North stays up,
    /// and a degree of longitude is shorter toward the poles, so the same drag turns farther there.
    private func turn(by points: SIMD2<Double>) {
        let degreesPerPoint = 180 / Double.pi / (Double(restRadius) * zoom)
        latitude = min(max(latitude + points.y * degreesPerPoint, -Self.maxLatitude), Self.maxLatitude)
        longitude -= points.x * degreesPerPoint / max(cos(latitude * .pi / 180), 0.35)
    }

    static let maxLatitude = 85.0

    /// Where a point of the view lies on the Earth's face, as a point of the unit disc (x right, y up),
    /// at the current zoom.
    private func discPoint(_ touch: CGPoint) -> SIMD2<Double> {
        let area = disc.isEmpty ? CGRect(origin: .zero, size: size) : disc
        let radius = Double(restRadius) * zoom
        return SIMD2(Double(touch.x - area.midX) / radius, -Double(touch.y - area.midY) / radius)
    }

    /// The place under a point of the view, or nil off the Earth. The orthographic view's own
    /// formula, turned round: the view looks straight down on (latitude, longitude), north up.
    private func place(at touch: CGPoint) -> FlightCoordinate? {
        let p = discPoint(touch)
        let flat = p.x * p.x + p.y * p.y
        guard flat < 0.97 else { return nil }
        let z = (1 - flat).squareRoot()
        let lat0 = latitude * .pi / 180
        let lat = asin(min(max(p.y * cos(lat0) + z * sin(lat0), -1), 1))
        let lon = longitude * .pi / 180 + atan2(p.x, z * cos(lat0) - p.y * sin(lat0))
        return FlightCoordinate(latitude: lat * 180 / .pi, longitude: lon * 180 / .pi)
    }

    /// Turns the Earth so `place` sits under `touch`, as near as north-up allows. With the place at a
    /// latitude whose circle is narrower than the touch is far from the middle, the touch is drawn in
    /// to the nearest point it can reach, so the place slides along the edge rather than the Earth
    /// jumping.
    private func keep(_ place: FlightCoordinate, under touch: CGPoint) {
        var p = discPoint(touch)
        let reach = 0.995
        let length = (p.x * p.x + p.y * p.y).squareRoot()
        if length > reach { p *= reach / length }
        let lat = place.latitude * .pi / 180
        let widest = cos(lat) * reach
        p.x = min(max(p.x, -widest), widest)
        let z = max(1 - p.x * p.x - p.y * p.y, 0).squareRoot()

        // sin(lat) = y cos(lat0) + z sin(lat0): two answers, the one nearer the current tilt kept.
        let r = (p.y * p.y + z * z).squareRoot()
        guard r > 1e-6 else { return }
        let angle = atan2(z, p.y)
        let spread = acos(min(max(sin(lat) / r, -1), 1))
        let current = latitude * .pi / 180
        let candidates = [angle + spread, angle - spread].filter { abs($0) <= .pi / 2 }
        guard let lat0 = candidates.min(by: { abs($0 - current) < abs($1 - current) }) else { return }
        let limit = Self.maxLatitude * .pi / 180
        let tilt = min(max(lat0, -limit), limit)

        var lon0 = (place.longitude * .pi / 180 - atan2(p.x, z * cos(tilt) - p.y * sin(tilt))) * 180 / .pi
        // The short way round from where it is, so the turn never wraps the long way.
        lon0 += ((longitude - lon0) / 360).rounded() * 360
        latitude = tilt * 180 / .pi
        longitude = lon0
    }

    @objc private func handlePinch(_ gesture: UIPinchGestureRecognizer) {
        guard let view else { return }
        let middle = gesture.location(in: view)
        switch gesture.state {
        case .began:
            stopMotion()
            onInteract()
            pinchStartZoom = zoom
            pinchHeld = place(at: middle)
        case .changed:
            zoom = min(max(pinchStartZoom * Double(gesture.scale), Self.zoomRange.lowerBound), Self.zoomRange.upperBound)
            // It zooms in on the place between the fingers, as a map does: the drag's place when one
            // is held (it is under the same middle), otherwise the place the pinch began on.
            if isDragging, let held {
                keep(held, under: lastTouch)
            } else if let pinchHeld, gesture.numberOfTouches == 2 {
                keep(pinchHeld, under: middle)
            }
            applyCamera()
            updateAway()
        default:
            pinchHeld = nil
        }
    }

    /// Away from rest it goes back; at rest it comes in close on the place tapped (on you when the
    /// tap was off the Earth).
    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        onInteract()
        Settings.shared.hapticFeedback()
        if isAway {
            goBack()
        } else if let target = view.flatMap({ place(at: gesture.location(in: $0)) }) ?? shown?.origin {
            ease(to: FlightCoordinate(latitude: min(max(target.latitude, -Self.maxLatitude), Self.maxLatitude),
                                      longitude: target.longitude), zoom: 2.5)
        }
    }

    /// Back to where it opened, the short way round.
    private func goBack() {
        ease(to: rest, zoom: 1)
    }

    private func ease(to place: FlightCoordinate, zoom target: Double) {
        stopMotion()
        var apart = (longitude - place.longitude).truncatingRemainder(dividingBy: 360)
        if apart > 180 { apart -= 360 } else if apart < -180 { apart += 360 }
        easing = (SIMD3(latitude, longitude, zoom), SIMD3(place.latitude, longitude - apart, target),
                  CACurrentMediaTime(), 0.55)
        startLink()
    }

    // MARK: Motion

    private func startLink() {
        guard link == nil else { return }
        let link = CADisplayLink(target: EarthMotionTarget(self), selector: #selector(EarthMotionTarget.tick(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    private func stopMotion() {
        link?.invalidate()
        link = nil
        velocity = .zero
        easing = nil
    }

    fileprivate func tick(_ link: CADisplayLink) {
        if let easing {
            let progress = min((CACurrentMediaTime() - easing.start) / easing.duration, 1)
            // Ease in and out.
            let eased = progress * progress * (3 - 2 * progress)
            let now = easing.from + (easing.to - easing.from) * eased
            latitude = now.x
            longitude = now.y
            zoom = now.z
            applyCamera()
            if progress >= 1 {
                stopMotion()
                updateAway()
            }
            return
        }
        let step = min(max(link.targetTimestamp - link.timestamp, 1.0 / 240), 1.0 / 30)
        let tilted = latitude + velocity.x * step
        latitude = min(max(tilted, -Self.maxLatitude), Self.maxLatitude)
        if latitude != tilted { velocity.x = 0 }
        longitude += velocity.y * step
        applyCamera()
        updateAway()
        // Most of the spin is gone within a second, the way a globe on a stand slows.
        velocity *= pow(0.03, step)
        if pointsPerSecond(velocity) < 12 {
            stopMotion()
        }
    }

    // MARK: Pictures

    private static let beamLength: Float = 46

    /// The heading beam: a wedge from its point at the bottom middle, fading as it goes out, the way
    /// Maps shows where the phone faces.
    private static func beamImage(tint: UIColor) -> UIImage {
        let side = CGFloat(beamLength)
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { context in
            let apex = CGPoint(x: side / 2, y: side)
            let wedge = UIBezierPath()
            wedge.move(to: apex)
            let half = 30 * CGFloat.pi / 180
            wedge.addArc(withCenter: apex, radius: side, startAngle: -.pi / 2 - half, endAngle: -.pi / 2 + half, clockwise: true)
            wedge.close()
            wedge.addClip()
            let colors = [tint.withAlphaComponent(0.85).cgColor, tint.withAlphaComponent(0).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                context.cgContext.drawRadialGradient(gradient, startCenter: apex, startRadius: 0,
                                                     endCenter: apex, endRadius: side, options: [])
            }
        }
    }

    /// You: a tinted dot in a white ring, the Maps way (the flat drawing's `hereTint`).
    private static func hereImage(tint: UIColor) -> UIImage {
        ringImage(diameter: 12) { context, middle in
            tint.setFill()
            context.fillEllipse(in: CGRect(x: middle.x - 4.2, y: middle.y - 4.2, width: 8.4, height: 8.4))
        }
    }

    /// Home: a house in a white ring.
    private static func homeImage(tint: UIColor) -> UIImage {
        ringImage(diameter: 14) { _, middle in
            let configuration = UIImage.SymbolConfiguration(pointSize: 8, weight: .bold)
            if let house = UIImage(systemName: "house.fill", withConfiguration: configuration)?
                .withTintColor(tint, renderingMode: .alwaysOriginal) {
                house.draw(in: CGRect(x: middle.x - house.size.width / 2, y: middle.y - house.size.height / 2,
                                      width: house.size.width, height: house.size.height))
            }
        }
    }

    /// Makkah: a deep-blue dot ringed in white, the flat drawing's destination.
    private static func makkahImage() -> UIImage {
        let side: CGFloat = 10
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { context in
            let dot = CGRect(x: 1.5, y: 1.5, width: 7, height: 7)
            UIColor(red: 0.03, green: 0.10, blue: 0.28, alpha: 1).setFill()
            context.cgContext.fillEllipse(in: dot)
            UIColor.white.setStroke()
            context.cgContext.setLineWidth(1.8)
            context.cgContext.strokeEllipse(in: dot)
        }
    }

    /// A white disc with a soft shadow, and whatever goes on it.
    private static func ringImage(diameter: CGFloat, content: (CGContext, CGPoint) -> Void) -> UIImage {
        let side = diameter + 8
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { context in
            let cg = context.cgContext
            let middle = CGPoint(x: side / 2, y: side / 2)
            cg.saveGState()
            cg.setShadow(offset: .zero, blur: 3, color: UIColor.black.withAlphaComponent(0.45).cgColor)
            UIColor.white.setFill()
            cg.fillEllipse(in: CGRect(x: middle.x - diameter / 2, y: middle.y - diameter / 2, width: diameter, height: diameter))
            cg.restoreGState()
            content(cg, middle)
        }
    }

    /// A place's name in the flat drawing's type: rounded, heavy, white, with a dark halo.
    fileprivate static func labelImage(_ text: String) -> UIImage {
        let base = UIFont.systemFont(ofSize: 11, weight: .heavy)
        let font = base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: 11) } ?? base
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.white]
        let textSize = (text as NSString).size(withAttributes: attributes)
        let pad: CGFloat = 4
        let size = CGSize(width: ceil(textSize.width) + pad * 2, height: ceil(textSize.height) + pad * 2)
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            context.cgContext.setShadow(offset: .zero, blur: 3, color: UIColor.black.withAlphaComponent(0.7).cgColor)
            (text as NSString).draw(at: CGPoint(x: pad, y: pad), withAttributes: attributes)
        }
    }

    /// One marked place: its picture, and its name above it (or below it near the top of the disc).
    /// The node faces the camera and is scaled from points, so the cards are sized in points.
    fileprivate final class Mark {
        let node = SCNNode()
        let unit: SIMD3<Float>
        private var labelNode: SCNNode?
        private var below: Bool?

        init(at place: FlightCoordinate, icon: UIImage, label: String?, order: Int) {
            unit = EarthGlobeController.point(place)
            let at = unit * 1.003
            node.simdPosition = at
            node.constraints = [SCNBillboardConstraint()]
            let card = SCNPlane(width: icon.size.width, height: icon.size.height)
            card.firstMaterial = EarthGlobeController.flatMaterial(icon)
            let iconNode = SCNNode(geometry: card)
            iconNode.renderingOrder = order
            node.addChildNode(iconNode)
            if let label, !label.isEmpty {
                let image = EarthGlobeController.labelImage(label)
                let plane = SCNPlane(width: image.size.width, height: image.size.height)
                plane.firstMaterial = EarthGlobeController.flatMaterial(image)
                let labelNode = SCNNode(geometry: plane)
                labelNode.renderingOrder = order + 10
                node.addChildNode(labelNode)
                self.labelNode = labelNode
            }
        }

        /// Under the mark near the top of the disc (`height` toward 1), so the name stays on the Earth.
        /// It switches a little past the middle either way: one threshold flickered the name back and
        /// forth while a mark rested on it.
        func placeLabel(height: Float) {
            let below = self.below == true ? height > 0.5 : height > 0.6
            guard let labelNode, below != self.below else { return }
            self.below = below
            // Its text 12 points from the dot's middle, as the flat drawing sets it.
            labelNode.simdPosition = SIMD3(0, below ? -12 : 12, 0)
        }
    }
}

/// The display link's target: a link retains its target, and the controller must be free to go when
/// the viewer closes mid-spin.
private final class EarthMotionTarget: NSObject {
    private weak var controller: EarthGlobeController?

    init(_ controller: EarthGlobeController) {
        self.controller = controller
    }

    @objc func tick(_ link: CADisplayLink) {
        guard let controller else {
            link.invalidate()
            return
        }
        controller.tick(link)
    }
}

// MARK: - The map

/// The coastlines painted once into a map of the whole Earth (longitude across, latitude down, the
/// way `SCNSphere` wraps a picture), in three channels the Earth's shader colours: red the land,
/// green the coastline, blue the grid every thirty degrees. 4096 x 2048: a coastline point is about
/// a tenth of a degree, and close up (6x) a map pixel is about a point and a half.
enum EarthTexture {
    static let width = 4096
    static let height = 2048

    static func make() -> UIImage? {
        let w = CGFloat(width), h = CGFloat(height)
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        context.setFillColor(red: 0, green: 0, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: w, height: h))
        // North at the top.
        context.translateBy(x: 0, y: h)
        context.scaleBy(x: 1, y: -1)
        func at(_ point: SIMD2<Float>) -> CGPoint {
            CGPoint(x: CGFloat(point.x + 180) / 360 * w, y: CGFloat(90 - point.y) / 180 * h)
        }

        // The land, and its coastline without the seams the source cuts it along: the date line
        // (Chukotka, Fiji) and Antarctica's closing run along the south pole.
        let land = CGMutablePath()
        let coast = CGMutablePath()
        for ring in WorldLand.degreeRings() {
            let raw = ring.points
            let walked = unwrapped(raw)
            for shift in shifts(for: walked) {
                let moved = walked.map { at(SIMD2($0.x + shift, $0.y)) }
                land.addLines(between: moved)
                land.closeSubpath()
                var drawing = false
                for index in raw.indices {
                    let before = index == 0 ? raw.count - 1 : index - 1
                    let a = raw[before], b = raw[index]
                    let seam = (abs(a.y) >= 89.99 && abs(b.y) >= 89.99)
                        || (abs(abs(a.x) - 180) < 0.01 && abs(abs(b.x) - 180) < 0.01)
                    if seam {
                        drawing = false
                        continue
                    }
                    if !drawing { coast.move(to: moved[before]) }
                    coast.addLine(to: moved[index])
                    drawing = true
                }
            }
        }
        context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        context.addPath(land)
        context.fillPath(using: .evenOdd)

        context.setBlendMode(.plusLighter)
        let grid = CGMutablePath()
        for longitude in stride(from: -180.0, through: 180.0, by: 30.0) {
            let x = CGFloat(longitude + 180) / 360 * w
            grid.move(to: CGPoint(x: x, y: 0))
            grid.addLine(to: CGPoint(x: x, y: h))
        }
        for latitude in stride(from: -60.0, through: 60.0, by: 30.0) {
            let y = CGFloat(90 - latitude) / 180 * h
            grid.move(to: CGPoint(x: 0, y: y))
            grid.addLine(to: CGPoint(x: w, y: y))
        }
        context.setStrokeColor(red: 0, green: 0, blue: 1, alpha: 1)
        context.setLineWidth(2)
        context.addPath(grid)
        context.strokePath()

        context.setStrokeColor(red: 0, green: 1, blue: 0, alpha: 1)
        context.setLineWidth(2)
        context.setLineJoin(.round)
        context.addPath(coast)
        context.strokePath()

        return context.makeImage().map { UIImage(cgImage: $0) }
    }

    /// A ring with a step of more than half the world across the date line is walked on without the
    /// jump, so it does not streak across the whole map; one source ring that is not split there would.
    private static func unwrapped(_ points: [SIMD2<Float>]) -> [SIMD2<Float>] {
        var result: [SIMD2<Float>] = []
        result.reserveCapacity(points.count)
        var offset: Float = 0
        var previous: SIMD2<Float>?
        for point in points {
            if let previous, abs(previous.y) < 89.99 || abs(point.y) < 89.99 {
                let step = point.x + offset - previous.x
                if step > 180 { offset -= 360 } else if step < -180 { offset += 360 }
            }
            let moved = SIMD2(point.x + offset, point.y)
            result.append(moved)
            previous = moved
        }
        return result
    }

    /// The copies of a walked ring to paint: once, or a second time a world over when walking it
    /// without the jump carries it past either edge of the map.
    private static func shifts(for walked: [SIMD2<Float>]) -> [Float] {
        let xs = walked.map(\.x)
        guard let low = xs.min(), let high = xs.max() else { return [0] }
        var result: [Float] = [0]
        if low < -180 { result.append(360) }
        if high > 180 { result.append(-360) }
        return result
    }
}
#endif
