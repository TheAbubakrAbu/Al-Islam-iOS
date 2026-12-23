#if os(iOS)
import SwiftUI

// How an article shows its figures: `ArticleFigureCard("key")`, one row with the figure's title, its drawing
// and its note, and `ArticleSceneCard`, the picture that opens the page.

/// One figure of `ArticleFigures` as an article's card. The words on it are English, as the articles are.
struct ArticleFigureCard: View {
    @Environment(\.appearance) private var appearance
    let key: String

    init(_ key: String) { self.key = key }

    var body: some View {
        let accent = appearance.accent
        ZStack {
            if let figure = ArticleFigures.all[key] {
                VStack(alignment: .leading, spacing: 11) {
                    ArticleCardTitle(text: figure.title, systemImage: figure.symbol, accent: accent)
                    ArticleFigureDrawing(kind: figure.kind, accent: accent)
                    if !figure.note.isEmpty {
                        Text(verbatim: figure.note).font(.caption).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 13).padding(.horizontal, 14)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(ArticleCardGround(accent: accent, strength: 0.5))
        .sharesChart(ArticleFigures.all[key]?.title ?? "")
        .articleCardMargin()
    }
}

/// The coastlines every map draws, read once off the main thread and kept.
enum FigureLand {
    @MainActor private(set) static var rings: [WorldLand.DegreeRing] = []
    private static let reading = Task.detached(priority: .userInitiated) { WorldLand.degreeRings() }

    @MainActor static func load() async -> [WorldLand.DegreeRing] {
        if rings.isEmpty { rings = await reading.value }
        return rings
    }
}

/// A map a finger can read: over a place, its name and what happened there.
struct FigureMapView: View {
    let map: FigureMap
    @State private var land = FigureLand.rings
    @Environment(\.figureDoors) private var doors

    var body: some View {
        FigureMapInk(map: map, land: map.isLocal ? [] : land).equatable()
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                GeometryReader { geometry in
                    let width = geometry.size.width
                    PictureScrub<String>(find: { point in
                        nearestSpot(map.places.filter { !$0.note.isEmpty }.map { place in
                            let at = map.point(place.latitude, place.longitude, width)
                            return PictureSpot(id: place.id, frame: CGRect(x: at.x - 9, y: at.y - 9, width: 18, height: 18), corner: 9)
                        } + map.regions.filter { !$0.note.isEmpty }.map { region in
                            let at = map.point(region.latitude, region.longitude, width)
                            return PictureSpot(id: region.name, frame: CGRect(x: at.x - 30, y: at.y - 11, width: 60, height: 22), corner: 11)
                        }, to: point, reach: 34)
                    }, callout: { id in
                        map.places.first { $0.id == id }.map { DataCallout($0.name, value: $0.note) }
                            ?? map.regions.first { $0.name == id }.map { DataCallout($0.name, value: $0.note) }
                    }, tap: doors.pages.isEmpty ? nil : { id in if let page = doors.pages[id] { doors.open(page) } })
                }
            }
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: "Map: " + map.places.map { $0.note.isEmpty ? $0.name : "\($0.name), \($0.note)" }.joined(separator: "; ")))
            .accessibilityActions {
                ForEach(doors.pages.keys.sorted(), id: \.self) { id in
                    Button { if let page = doors.pages[id] { doors.open(page) } } label: { Text(verbatim: id) }
                }
            }
            .frame(maxWidth: 560).frame(maxWidth: .infinity)
            .task {
                guard !map.isLocal, land.isEmpty else { return }
                land = await FigureLand.load()
            }
    }
}

/// The 114 surahs a finger can read: under it, the surah's name and how many of its ayahs say the word.
struct FigureMentionsView: View {
    let mentions: FigureMentions

    var body: some View {
        let counts = mentions.counts
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: FigureMentionsInk.sum(counts)).font(.caption).foregroundStyle(.secondary)
            FigureMentionsInk(mentions: mentions)
                .dataSlotScrub(.horizontal, count: 114) { index in
                    let count = counts[index + 1] ?? 0
                    return DataCallout("\(index + 1). \(QuranMentions.surahNames[index])", value: count == 0 ? "None" : count == 1 ? "1 āyah" : "\(count) āyahs")
                }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: FigureMentionsInk.sum(counts) + ". Most: " + counts.sorted { ($0.value, -$0.key) > ($1.value, -$1.key) }.prefix(5).map { "\(QuranMentions.surahNames[$0.key - 1]), \($0.value)" }.joined(separator: "; ")))
    }
}

/// The picture at the top of an article, with the words that say what it is.
struct ArticleSceneCard: View {
    let scene: ArticleScenes.Placed
    @Environment(\.verticalSizeClass) private var height

    var body: some View {
        // On a phone turned on its side the whole picture would be the whole screen: a band through its middle.
        let low = height == .compact
        SceneCanvas(scene: scene.scene, band: low ? 130 : nil)
            .overlay(alignment: .bottomLeading) {
                Text(verbatim: scene.caption)
                    .font(.caption.weight(.semibold)).foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.6), radius: 3, y: 1)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14).padding(.bottom, 11).padding(.top, 30)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .top, endPoint: .bottom))
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5))
            .frame(maxWidth: 620).frame(maxWidth: .infinity)
            .articleCardRow()
            .accessibilityElement().accessibilityLabel(Text(verbatim: scene.caption)).accessibilityAddTraits(.isImage)
    }
}
#endif
