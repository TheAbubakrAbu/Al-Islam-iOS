// The page for one of the models (the three mosques, and the map of the Hajj): a
// picture of the model, the two ways into it, and under them every named place in words, for whoever would
// rather read than turn a model over (and for VoiceOver). HolySite.swift says what each one is.
#if os(iOS)
import SwiftUI
import SceneKit
import Metal

/// The two ways into a model: on its turntable, or standing in the room.
private enum SiteOpening: String, Identifiable {
    case model, room
    var id: String { rawValue }
}

struct HolySitePage: View {
    let site: HolySite

    private let settings = Settings.shared
    @State private var opening: SiteOpening?

    var body: some View {
        List {
            Section {
                Button {
                    open(.model)
                } label: {
                    SiteHero(site: site)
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
        .islamPageBar(resource: site.resource)
        .navigationTitle(site.title)
        .applyConditionalListStyle()
        .fullScreenCover(item: $opening) { opening in
            ARExperienceView(kind: .kaaba, site: site, startsInRoom: opening == .room)
        }
        #if DEBUG
        // `-kaabaOpen model` (or `room`): the viewer over this page, once the page is up, for screenshot runs.
        .task {
            let arguments = ProcessInfo.processInfo.arguments
            guard let i = arguments.firstIndex(of: "-kaabaOpen"), arguments.indices.contains(i + 1),
                  let way = SiteOpening(rawValue: arguments[i + 1]) else { return }
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            opening = way
        }
        #endif
    }

    private func open(_ way: SiteOpening) {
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
}

/// The model's picture, in its own shape.
private struct SiteHero: View {
    let site: HolySite

    var body: some View {
        Color(red: 0.06, green: 0.07, blue: 0.10)
            .aspectRatio(SitePicture.shape, contentMode: .fit)
            .overlay {
                SitePicture.whole(site)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            }
            .clipped()
            .contentShape(Rectangle())
    }
}

/// One of the models as an article's card: its picture, which opens it, and under it the ways in. It stands on
/// the pages of the three mosques, where a painting of each stood until 2026-12-29, and on the pages about the
/// Hajj and the Umrah. The viewer covers the page instead of being pushed, so an article and a model's own page
/// can never lead round to each other. Its words are the articles' language (`AppLanguage.article`).
struct HolySiteCard: View {
    @Environment(\.appearance) private var appearance

    private let site: HolySite?
    @State private var opening: SiteOpening?

    /// `key` is a `HolySite`'s raw value, as an article's block names it (`ArticleBlock.holySite`).
    init(_ key: String) {
        site = HolySite(rawValue: key)
    }

    var body: some View {
        let accent = appearance.accent
        ZStack {
            if let site {
                VStack(alignment: .leading, spacing: 11) {
                    ArticleCardTitle(text: site.articleName, systemImage: site.symbol, accent: accent)

                    Button {
                        open(.model)
                    } label: {
                        SiteHero(site: site)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(site.pictureLabel)
                    .accessibilityHint("Opens the model")
                    .accessibilityIdentifier("siteCardPicture")

                    ways(accent)
                }
                // At its own height: the buttons fill their row, and offered more they took it from the picture.
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 560, alignment: .leading)
                .padding(.vertical, 13).padding(.horizontal, 14)
                .frame(maxWidth: .infinity)
                .fullScreenCover(item: $opening) { opening in
                    ARExperienceView(kind: .kaaba, site: site, startsInRoom: opening == .room)
                }
            }
        }
        .background(ArticleCardGround(accent: accent, strength: 0.5))
        .articleCardMargin()
    }

    /// The two ways in side by side, or the one a device without the camera's view of the room has.
    @ViewBuilder
    private func ways(_ accent: Color) -> some View {
        if Self.offersRoom {
            ShrinkTogether {
                SummaryTileGrid(columns: 2, spacing: 8) {
                    way(.model, accent).lineLimit(1)
                    way(.room, accent).lineLimit(1)
                }
            } fallback: {
                VStack(spacing: 8) {
                    way(.model, accent)
                    way(.room, accent)
                }
            }
        } else {
            way(.model, accent)
        }
    }

    private func way(_ way: SiteOpening, _ accent: Color) -> some View {
        Button {
            open(way)
        } label: {
            // Not a `Label`: in a list one keeps extra room for its icon, which the fit above does not count, and
            // the words were cut.
            HStack(spacing: 5) {
                Image(systemName: way == .model ? "cube" : "arkit")
                Text(AppLanguage.article(way == .model ? "Open the Model" : "See It in Your Room"))
                    .fixedSize(horizontal: false, vertical: true)
            }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(accent)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 6).padding(.vertical, 6)
                .frame(maxWidth: .infinity, minHeight: 40, maxHeight: .infinity)
                .background(ChipShape(.subheadline).fill(accent.opacity(0.14)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(way == .model ? "siteCardModel" : "siteCardRoom")
    }

    private func open(_ way: SiteOpening) {
        Settings.shared.hapticFeedback()
        opening = way
    }

    private static var offersRoom: Bool {
        #if DEBUG
        // `-siteCardRoom`: both ways on a simulator, which has no camera, so the pair can be pictured.
        if ProcessInfo.processInfo.arguments.contains("-siteCardRoom") { return true }
        #endif
        return ARAvailability.cameraWorks
    }
}

/// A still of a model from where its turntable rests, finished and in the app (Resources/Images.xcassets/Models).
///
/// Until 2026-12-29 each was drawn when it was first wanted: the whole model built and rendered, four of them for
/// the 44 point pictures of the AR page. That page waited for them on the main thread, 1.8 s of its first 12 on a
/// simulator (Abu: "opening AR has crazy lag"). Nothing draws one in the app any more. After a change to a model
/// `testTheModelsPicturesAreTheModels` fails and says how to put its new picture in.
enum SitePicture {
    /// Width over height.
    static let shape: CGFloat = 16.0 / 10.0

    /// The whole picture, for a page or a card.
    static func whole(_ site: HolySite) -> Image { Image(name(site)) }
    /// Its middle, small, for a row.
    static func tile(_ site: HolySite) -> Image { Image(name(site) + " Tile") }

    static func name(_ site: HolySite) -> String { site.rawValue.capitalized + " Model" }

    #if DEBUG
    /// Draws the picture from the model itself. Slow: for the test, never for a page.
    static func make(_ site: HolySite) -> UIImage? {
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
        let size = CGSize(width: width * 3, height: width / shape * 3)
        return renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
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
    #endif
}
#endif
