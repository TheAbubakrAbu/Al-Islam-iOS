#if os(iOS)
import SwiftUI

// The Earth in At a Glance (Abu, 2026-12-13: "for at a glance add the flight mode globe thing could
// be fireeee and even if I can't zoom in allow me to at least rotate and whatnot and wait let me zoom
// in just don't increase the detail actually"). Flight Mode's globe (FlightGlobe.swift) drawn for
// where you are: you as a dot, the shortest way to Makkah dotted across the Earth (the Qiblah is the
// direction that line sets out in), and the side of the Earth where it is night right now. The tile
// opens it over the whole screen, where a finger turns it and a pinch brings it closer. The same
// 68 KB of coastlines at every zoom: nothing is downloaded, and close up the outlines simply show
// their corners.

// MARK: - The scene

enum EarthGlobe {
    static let makkah = FlightCoordinate(latitude: QiblaView.kaabaCoordinate.latitude,
                                         longitude: QiblaView.kaabaCoordinate.longitude)

    /// Closer to the Kaaba than this there is no way to draw: the dot is on it.
    private static let atMakkah = 1_000.0

    /// Where the view rests: halfway along the way to Makkah, so you and the Kaaba are both on the
    /// near side. Centred on New York, the Kaaba (93° away) would be just over the edge.
    static func home(for here: FlightCoordinate) -> FlightCoordinate {
        guard FlightGeometry.distance(from: here, to: makkah) > atMakkah else { return here }
        return FlightGeometry.interpolate(from: here, to: makkah, fraction: 0.5)
    }

    /// You, the way to Makkah, and the night as it stands at `date`.
    static func scene(here: FlightCoordinate?, date: Date) -> FlightGlobeScene {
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
        return FlightGlobeScene(center: home(for: here), course: nil, origin: here, originLabel: nil,
                                destination: far ? makkah : nil, destinationLabel: far ? String(localized: "Makkah") : nil,
                                ahead: way, sun: sun)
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
    @ObservedObject private var live = LiveState.shared
    @Environment(\.dismiss) private var dismiss

    /// The night is drawn as it was when the screen opened.
    private let opened = Date()
    /// The point in the middle of the view. Longitude is left unwrapped while turning, so an easing
    /// turn never takes the long way round past the date line.
    @State private var latitude: Double
    @State private var longitude: Double
    /// How many times the resting size: the same coastlines, larger.
    @State private var zoom: Double = 1
    @State private var dragStart: FlightCoordinate?
    @State private var pinchStart: Double?
    @State private var showsHint = true
    /// The bar and the panel, in global space: the Earth rests in what they leave.
    @State private var topBarFrame: CGRect = .zero
    @State private var panelFrame: CGRect = .zero

    private static let zoomRange: ClosedRange<Double> = 1...6

    init() {
        let rest = EarthGlobe.here(LiveState.shared.currentLocation).map(EarthGlobe.home(for:)) ?? EarthGlobe.makkah
        _latitude = State(initialValue: rest.latitude)
        _longitude = State(initialValue: rest.longitude)
        #if DEBUG
        // Screenshot hooks (a pinch cannot be scripted): `-earthZoom <x>` opens that close,
        // `-earthTurn <degrees>` turned that far east.
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-earthZoom"), arguments.indices.contains(index + 1),
           let zoom = Double(arguments[index + 1]) {
            _zoom = State(initialValue: min(max(zoom, Self.zoomRange.lowerBound), Self.zoomRange.upperBound))
        }
        if let index = arguments.firstIndex(of: "-earthTurn"), arguments.indices.contains(index + 1),
           let turn = Double(arguments[index + 1]) {
            _longitude = State(initialValue: rest.longitude + turn)
        }
        #endif
    }

    var body: some View {
        let here = EarthGlobe.here(live.currentLocation)
        let rest = here.map(EarthGlobe.home(for:)) ?? EarthGlobe.makkah
        let scene = EarthGlobe.scene(here: here, date: opened)
        GeometryReader { root in
            let wide = root.size.width > root.size.height * 1.1
            ZStack {
                GeometryReader { canvas in
                    let disc = restingDisc(canvas: canvas.frame(in: .global), wide: wide)
                    let radius = (min(disc.width, disc.height) / 2 - 7) * zoom
                    AnimatedEarth(scene: scene, latitude: latitude, longitude: longitude, zoom: zoom,
                                  disc: disc, tint: settings.accentColor.color)
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) { doubleTap(rest: rest, here: here) }
                        .gesture(turn(radius: radius).simultaneously(with: pinch))
                }
                .ignoresSafeArea()

                chrome(wide: wide, here: here, rest: rest)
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
                region = CGRect(x: 0, y: top, width: canvas.width, height: panelFrame.minY - canvas.minY - top)
            }
            region = region.insetBy(dx: 12, dy: 10)
        }
        let side = max(min(region.width, region.height), 60)
        return CGRect(x: region.midX - side / 2, y: region.midY - side / 2, width: side, height: side)
    }

    // MARK: Turning

    /// A drag turns the Earth under the finger: the point touched stays under it, near enough. A
    /// flick carries on and eases to a stop.
    private func turn(radius: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                hideHint()
                let start = dragStart ?? FlightCoordinate(latitude: latitude, longitude: longitude)
                if dragStart == nil { dragStart = start }
                let turned = Self.turned(start, by: value.translation, radius: radius)
                latitude = turned.latitude
                longitude = turned.longitude
            }
            .onEnded { value in
                dragStart = nil
                let fling = CGSize(width: (value.predictedEndTranslation.width - value.translation.width) * 0.5,
                                   height: (value.predictedEndTranslation.height - value.translation.height) * 0.5)
                guard abs(fling.width) + abs(fling.height) > 6 else { return }
                let turned = Self.turned(FlightCoordinate(latitude: latitude, longitude: longitude), by: fling, radius: radius)
                withAnimation(.easeOut(duration: 0.8)) {
                    latitude = turned.latitude
                    longitude = turned.longitude
                }
            }
    }

    private var pinch: some Gesture {
        MagnificationGesture()
            .onChanged { scale in
                hideHint()
                let start = pinchStart ?? zoom
                if pinchStart == nil { pinchStart = start }
                zoom = min(max(start * Double(scale), Self.zoomRange.lowerBound), Self.zoomRange.upperBound)
            }
            .onEnded { _ in pinchStart = nil }
    }

    /// The middle of the view after the surface moved by `translation` points on an Earth of
    /// `radius`. North stays up, and the poles are as far as it goes.
    private static func turned(_ start: FlightCoordinate, by translation: CGSize, radius: CGFloat) -> FlightCoordinate {
        let degreesPerPoint = 180 / Double.pi / Double(max(radius, 1))
        let latitude = min(max(start.latitude + Double(translation.height) * degreesPerPoint, -85), 85)
        // A degree of longitude is shorter toward the poles, so the same drag turns farther there.
        let longitude = start.longitude - Double(translation.width) * degreesPerPoint / max(cos(start.latitude * .pi / 180), 0.35)
        return FlightCoordinate(latitude: latitude, longitude: longitude)
    }

    private func isAway(from rest: FlightCoordinate) -> Bool {
        abs(zoom - 1) > 0.01
            || FlightGeometry.angle(from: FlightCoordinate(latitude: latitude, longitude: longitude), to: rest) > 0.01
    }

    /// Back to where it opened, the short way round.
    private func goBack(to rest: FlightCoordinate) {
        var apart = (longitude - rest.longitude).truncatingRemainder(dividingBy: 360)
        if apart > 180 { apart -= 360 } else if apart < -180 { apart += 360 }
        withAnimation(.easeInOut(duration: 0.55)) {
            latitude = rest.latitude
            longitude -= apart
            zoom = 1
        }
    }

    /// Away from rest it goes back; at rest it comes in close on you.
    private func doubleTap(rest: FlightCoordinate, here: FlightCoordinate?) {
        hideHint()
        settings.hapticFeedback()
        if isAway(from: rest) {
            goBack(to: rest)
        } else if let here {
            var apart = (longitude - here.longitude).truncatingRemainder(dividingBy: 360)
            if apart > 180 { apart -= 360 } else if apart < -180 { apart += 360 }
            withAnimation(.easeInOut(duration: 0.55)) {
                latitude = min(max(here.latitude, -85), 85)
                longitude -= apart
                zoom = 2.5
            }
        }
    }

    private func hideHint() {
        guard showsHint else { return }
        withAnimation(.easeOut(duration: 0.4)) { showsHint = false }
    }

    // MARK: Chrome

    @ViewBuilder
    private func chrome(wide: Bool, here: FlightCoordinate?, rest: FlightCoordinate) -> some View {
        VStack(spacing: 0) {
            topBar(rest: rest)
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

    private func topBar(rest: FlightCoordinate) -> some View {
        HStack(spacing: 10) {
            if isAway(from: rest) {
                circleButton("arrow.counterclockwise") {
                    goBack(to: rest)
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
        .animation(.easeInOut(duration: 0.2), value: isAway(from: rest))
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
                Text(live.currentLocation?.displayCity ?? String(localized: "Earth"))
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

            Text("The dotted line is the shortest way to Makkah, and your Qiblah is the direction it sets out in. The shaded side of the Earth is in night right now.")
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

/// The globe with its turn and zoom animatable, so going back and a flick ease rather than jump.
private struct AnimatedEarth: View, Animatable {
    let scene: FlightGlobeScene
    var latitude: Double
    var longitude: Double
    var zoom: Double
    let disc: CGRect
    let tint: Color

    var animatableData: AnimatablePair<AnimatablePair<Double, Double>, Double> {
        get { AnimatablePair(AnimatablePair(latitude, longitude), zoom) }
        set {
            latitude = newValue.first.first
            longitude = newValue.first.second
            zoom = newValue.second
        }
    }

    var body: some View {
        var turned = scene
        turned.center = FlightCoordinate(latitude: latitude, longitude: longitude)
        return FlightGlobe(scene: turned, zoom: CGFloat(zoom), hereTint: tint, disc: disc)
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
#endif
