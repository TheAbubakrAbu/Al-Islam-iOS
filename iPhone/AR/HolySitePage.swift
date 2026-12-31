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
                    SiteHero(site: site).overlay { SiteNumbers(places: numbered) }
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
                        entry(title: step.name, detail: step.detail, source: step.source, over: step.day,
                              stops: step.stops.compactMap { stop in numbered.firstIndex { $0.id == stop }.map { $0 + 1 } })
                    }
                } header: {
                    Text("DAY BY DAY")
                }
            }

            Section {
                ForEach(site.listed) { part in
                    if let info = site.info(part.id) {
                        entry(title: info.name, detail: info.detail, source: info.source, number: numbered.firstIndex { $0.id == part.id }.map { $0 + 1 },
                              hidden: !numbered.contains { $0.id == part.id })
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

    /// The places the picture shows, in the list's order: each wears its number on the picture and beside its name.
    private var numbered: [SitePicture.Place] {
        let shown = SitePicture.places(site)
        return site.listed.compactMap { part in shown.first { $0.id == part.id } }.filter { site.info($0.id) != nil }
    }

    private func open(_ way: SiteOpening) {
        settings.hapticFeedback()
        opening = way
    }

    /// A place, or a day, in words.
    private func entry(title: String, detail: String, source: String?, over: String? = nil, stops: [Int] = [], number: Int? = nil,
                       hidden: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let over {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(over.localizedDigits)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(settings.accentColor.color)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    // The day's way by the map's own numbers: 1, then 2.
                    HStack(spacing: 4) {
                        ForEach(Array(stops.enumerated()), id: \.offset) { index, stop in
                            if index > 0 {
                                Image(systemName: "arrow.forward")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.secondary)
                            }
                            pin(stop)
                        }
                    }
                    .fixedSize()
                    .accessibilityHidden(true)
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let number {
                    pin(number)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(.headline)
            }

            if hidden {
                Text("On the far side: turn the model to see it")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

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

    /// A place's number, as it stands on the picture.
    private func pin(_ number: Int) -> some View {
        Text(verbatim: number.formatted())
            .font(.caption.weight(.bold).monospacedDigit())
            .foregroundStyle(.white)
            .padding(.horizontal, 6)
            .frame(minWidth: 22, minHeight: 22)
            .background(Capsule().fill(SiteNumbers.ink))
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

private extension HolySite {
    /// The parts as the page lists and numbers them. The Hajj's stand along the road from Makkah to Arafah, so
    /// the numbers count the way on the map.
    var listed: [SitePart] {
        guard self == .hajj else { return parts }
        let road = ["makkah", "jamarat", "khayf", "mina", "muzdalifah", "mashar", "namirah", "arafah", "jabalRahmah"]
        return parts.sorted { (road.firstIndex(of: $0.id) ?? road.count) < (road.firstIndex(of: $1.id) ?? road.count) }
    }
}

/// The places' numbers on the model's picture, each beside what it names. Where two would touch they are moved
/// apart, with a line back to the place.
struct SiteNumbers: View {
    let places: [SitePicture.Place]

    static let ink = Color(red: 0.12, green: 0.36, blue: 0.62)
    private static let radius: CGFloat = 11

    var body: some View {
        Canvas { context, size in
            let targets = places.map { CGPoint(x: $0.point.x * size.width, y: $0.point.y * size.height) }
            for (index, spot) in Self.apart(targets, in: size).enumerated() {
                let target = targets[index]
                if hypot(spot.x - target.x, spot.y - target.y) > 3 {
                    var line = Path()
                    line.move(to: spot)
                    line.addLine(to: target)
                    context.stroke(line, with: .color(.white.opacity(0.9)), lineWidth: 1.5)
                    context.fill(Path(ellipseIn: CGRect(x: target.x - 2.5, y: target.y - 2.5, width: 5, height: 5)), with: .color(.white))
                }
                let disc = CGRect(x: spot.x - Self.radius, y: spot.y - Self.radius, width: Self.radius * 2, height: Self.radius * 2)
                context.fill(Path(ellipseIn: disc), with: .color(Self.ink))
                context.stroke(Path(ellipseIn: disc), with: .color(.white), lineWidth: 1.5)
                context.draw(Text(verbatim: (index + 1).formatted()).font(.system(size: 12, weight: .bold)).foregroundColor(.white), at: spot)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    static func apart(_ targets: [CGPoint], in size: CGSize) -> [CGPoint] {
        var spots = targets
        let gap = radius * 2 + 4
        for _ in 0 ..< 40 {
            for a in spots.indices {
                for b in spots.indices where b > a {
                    var dx = spots[b].x - spots[a].x, dy = spots[b].y - spots[a].y
                    var length = hypot(dx, dy)
                    guard length < gap else { continue }
                    if length < 0.5 { (dx, dy, length) = (1, 0, 1) }
                    let push = (gap - length) / 2
                    spots[a].x -= dx / length * push; spots[a].y -= dy / length * push
                    spots[b].x += dx / length * push; spots[b].y += dy / length * push
                }
            }
            for index in spots.indices {
                spots[index].x = min(max(spots[index].x, radius + 4), size.width - radius - 4)
                spots[index].y = min(max(spots[index].y, radius + 4), size.height - radius - 4)
            }
        }
        return spots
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

    /// A named place and where it stands in the picture, from 0 to 1 across and down.
    struct Place: Identifiable, Equatable {
        let id: String
        let point: CGPoint
    }

    /// The places the picture shows, by the same eye `make` draws it from: one that faces away, or falls outside
    /// the frame, is left out.
    static func places(_ site: HolySite) -> [Place] {
        let eye = eye(site)
        let ahead = simd_normalize(eye.look - eye.position)
        let right = simd_normalize(simd_cross(ahead, simd_float3(0, 1, 0))), up = simd_cross(right, ahead)
        let half = tan(Float(15) * .pi / 180)
        return site.parts.compactMap { part in
            let way = part.position - eye.position, depth = simd_dot(way, ahead)
            guard depth > 0 else { return nil }
            if let facing = part.facing, simd_dot(simd_normalize(facing), simd_normalize(-way)) < part.facingLimit { return nil }
            let x = simd_dot(way, right) / depth / half / Float(shape), y = simd_dot(way, up) / depth / half
            guard abs(x) < 0.97, abs(y) < 0.97 else { return nil }
            return Place(id: part.id, point: CGPoint(x: CGFloat(1 + x) / 2, y: CGFloat(1 - y) / 2))
        }
    }

    /// Where the picture's eye stands and what it looks at.
    private static func eye(_ site: HolySite) -> (position: simd_float3, look: simd_float3) {
        let rest = site.rest, look = pictureLook(site)
        let a = rest.azimuth * .pi / 180, h = (look.altitude ?? rest.altitude) * .pi / 180
        return (rest.target + look.distance * simd_float3(cos(h) * sin(a), sin(h), cos(h) * cos(a)), rest.target - simd_float3(0, look.drop, 0))
    }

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
        let stand = Self.eye(site)
        eye.simdPosition = stand.position
        eye.simdLook(at: stand.look, up: simd_float3(0, 1, 0), localFront: simd_float3(0, 0, -1))
        scene.rootNode.addChildNode(eye)

        let renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = scene
        renderer.pointOfView = eye
        renderer.autoenablesDefaultLighting = false
        let width: CGFloat = 400
        let size = CGSize(width: width * 3, height: width / shape * 3)
        return renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
    }

    #endif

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
