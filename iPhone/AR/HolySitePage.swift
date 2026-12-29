// The page for one of the models (the three mosques, and the map of the Hajj): a
// picture of the model, the two ways into it, and under them every named place in words, for whoever would
// rather read than turn a model over (and for VoiceOver). HolySite.swift says what each one is.
#if os(iOS)
import SwiftUI
import SceneKit
import Metal

struct HolySitePage: View {
    let site: HolySite

    private enum Opening: String, Identifiable {
        case model, room
        var id: String { rawValue }
    }

    private let settings = Settings.shared
    @State private var opening: Opening?
    @State private var picture: UIImage?

    var body: some View {
        List {
            Section {
                Button {
                    open(.model)
                } label: {
                    hero
                }
                .buttonStyle(.plain)
                .listRowInsets(EdgeInsets())
                .accessibilityLabel(site.pictureLabel)
                .accessibilityHint("Opens the model")
                .accessibilityIdentifier("sitePageHero")

                Button {
                    open(.model)
                } label: {
                    SettingsRowLabel(title: String(localized: "Open the Model"), systemImage: "cube",
                                     subtitle: String(localized: "Turn it over and tap a name"), showsChevron: true)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("sitePageModel")

                if ARAvailability.cameraWorks {
                    Button {
                        open(.room)
                    } label: {
                        SettingsRowLabel(title: String(localized: "See It in Your Room"), systemImage: "arkit",
                                         subtitle: site.roomLine,
                                         subtitleLineLimit: 2, showsChevron: true)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("sitePageRoom")
                }

                if let article = site.article {
                    NavigationLink(destination: LazyDestination {
                        IslamArticles.destination(for: article.id) ?? AnyView(EmptyView())
                    }) {
                        SettingsRowLabel(title: article.title, systemImage: article.symbol,
                                         subtitle: String(localized: "The guide, step by step"))
                    }
                    .accessibilityIdentifier("sitePageArticle")
                }
            }

            if !site.steps.isEmpty {
                Section {
                    ForEach(site.steps) { step in
                        entry(title: step.name, detail: step.detail, source: step.source, over: step.day)
                    }
                } header: {
                    Text("DAY BY DAY")
                }
            }

            Section {
                ForEach(site.parts) { part in
                    if let info = site.info(part.id) {
                        entry(title: info.name, detail: info.detail, source: info.source)
                    }
                }
            } header: {
                Text(site.partsHeader)
            } footer: {
                Text(site.partsFooter)
            }
        }
        .islamPageBar()
        .navigationTitle(site.title)
        .applyConditionalListStyle()
        .fullScreenCover(item: $opening) { opening in
            ARExperienceView(kind: .kaaba, site: site, startsInRoom: opening == .room)
        }
        .task {
            guard picture == nil else { return }
            let scale = UIScreen.main.scale
            let site = site
            let made = await Task.detached(priority: .userInitiated) { SitePicture.make(site, scale: scale) }.value
            withAnimation(.easeOut(duration: 0.25)) { picture = made }
        }
        #if DEBUG
        // `-kaabaOpen model` (or `room`): the viewer over this page, once the page is up, for screenshot runs.
        .task {
            let arguments = ProcessInfo.processInfo.arguments
            guard let i = arguments.firstIndex(of: "-kaabaOpen"), arguments.indices.contains(i + 1),
                  let way = Opening(rawValue: arguments[i + 1]) else { return }
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            opening = way
        }
        #endif
    }

    private func open(_ way: Opening) {
        settings.hapticFeedback()
        opening = way
    }

    /// A place, or a day, in words.
    private func entry(title: String, detail: String, source: String?, over: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let over {
                Text(over.localizedDigits)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(settings.accentColor.color)
            }

            Text(title)
                .font(.headline)

            Text(detail)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)

            if let source {
                Text(source)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    /// The model's picture, in the shape it keeps before the picture is there, so nothing moves when it arrives.
    private var hero: some View {
        Color(red: 0.06, green: 0.07, blue: 0.10)
            .aspectRatio(SitePicture.shape, contentMode: .fit)
            .overlay {
                if let picture {
                    Image(uiImage: picture)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .transition(.opacity)
                }
            }
            .clipped()
            .contentShape(Rectangle())
    }
}

/// A still of a model from where its turntable rests, drawn off screen once and kept.
enum SitePicture {
    /// Width over height.
    static let shape: CGFloat = 16.0 / 10.0
    private static let lock = NSLock()
    private static var kept: [HolySite: UIImage] = [:]

    /// The picture already drawn, if there is one, without drawing it.
    static func ready(_ site: HolySite) -> UIImage? {
        lock.lock(); defer { lock.unlock() }
        return kept[site]
    }

    static func make(_ site: HolySite, scale: CGFloat) -> UIImage? {
        lock.lock(); defer { lock.unlock() }
        if let made = kept[site] { return made }
        guard let device = MTLCreateSystemDefaultDevice() else { return nil }
        let scene = SCNScene()
        scene.background.contents = KaabaModel.studioBackdrop()
        scene.lightingEnvironment.contents = KaabaModel.studioEnvironment()
        scene.rootNode.addChildNode(KaabaModel.studioLights())
        scene.rootNode.addChildNode(site.makeModel())
        if let ring = site.makeRing() { scene.rootNode.addChildNode(ring) }

        let eye = SCNNode()
        let camera = SCNCamera()
        camera.fieldOfView = 30
        camera.zNear = 0.5
        camera.zFar = 3_000
        eye.camera = camera
        let rest = site.rest
        let look = pictureLook(site)
        let a = rest.azimuth * .pi / 180, h = (look.altitude ?? rest.altitude) * .pi / 180
        eye.simdPosition = rest.target + look.distance * simd_float3(cos(h) * sin(a), sin(h), cos(h) * cos(a))
        eye.simdLook(at: rest.target - simd_float3(0, look.drop, 0), up: simd_float3(0, 1, 0), localFront: simd_float3(0, 0, -1))
        scene.rootNode.addChildNode(eye)

        let renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = scene
        renderer.pointOfView = eye
        renderer.autoenablesDefaultLighting = false
        let width: CGFloat = 400
        let size = CGSize(width: width * min(scale, 3), height: width / shape * min(scale, 3))
        let image = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
        kept[site] = image
        return image
    }

    /// How far off the picture's eye stands, and how far under the resting target it looks. The picture is
    /// wide where the screen is tall: the Kaaba, which is tall, is seen from a little nearer than the
    /// turntable rests; the other mosques are wide and low, and are fitted across the picture's width.
    /// `altitude` is how high it stands, in degrees, where that is not as high as the turntable rests.
    static func pictureLook(_ site: HolySite) -> (distance: Float, drop: Float, altitude: Float?) {
        switch site {
        case .kaaba:
            return (site.rest.distance * 1.18, 2.2, nil)
        // Half the picture's width, at this field of view, is 0.43 of the distance. Each stands a little
        // farther off than fits its width, and is looked at a little under its middle, so that its near
        // corner is not cut off by the picture's lower edge.
        case .nabawi:
            return (site.rest.halfWidth / 0.43 * 1.14, 1.5, nil)
        case .aqsa:
            return (site.rest.halfWidth / 0.43 * 1.16, 3.0, nil)
        case .hajj:
            // Longer than it is wide, so it is seen from lower down: both ends of the way fit, and the
            // mountains stand up.
            return (57, 0.6, 34)
        }
    }
}
#endif
