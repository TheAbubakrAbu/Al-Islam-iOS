#if os(iOS)
import SwiftUI

// The Atlas (2026-12-22): every place on every article's map, on one map. The dots are read off the figures
// themselves, so a map added to an article is on it without a word written here, and a place opens the pages
// it stands in (`FigureHomes`). English, as the articles are.

// MARK: - The places

struct AtlasPlace: Identifiable, Equatable, Sendable {
    /// The name most of the maps give it.
    let name: String
    /// What else the maps mark within a few miles of it: Quba’ and Uhud by Madinah, al-Hirah by Kufah.
    let also: [String]
    let latitude: Double
    let longitude: Double
    /// How many maps it is on.
    let maps: Int
    /// Every map that has it says its site is only thought to be there.
    let isUnsure: Bool
    /// The pages it stands in, most maps first, by `PicturePage`'s ids.
    let pages: [String]
    var id: String { name }

    /// Every place of the articles' maps, the most mapped first. Names within a few miles of each other share a
    /// dot, and so does one name two maps set a little apart ("Hadramawt", a land and not a point).
    static let all: [AtlasPlace] = {
        func plain(_ name: String) -> String { name.lowercased().filter(\.isLetter) }
        struct Spot { var latitude: Double, longitude: Double, names: [String: Int] = [:], maps = 0, sure = false, pages: [String: Int] = [:] }
        var spots: [Spot] = []
        for (key, figure) in ArticleFigures.all.sorted(by: { $0.key < $1.key }) {
            guard case .map(let map) = figure.kind, !map.isLocal else { continue }
            for place in map.places where !place.atlas.isEmpty {
                let at = spots.firstIndex { abs($0.latitude - place.latitude) < 0.16 && abs($0.longitude - place.longitude) < 0.16 }
                    ?? spots.firstIndex { spot in
                        abs(spot.latitude - place.latitude) < 5 && abs(spot.longitude - place.longitude) < 5 && spot.names.keys.contains { plain($0) == plain(place.atlas) }
                    }
                let index = at ?? { spots.append(Spot(latitude: place.latitude, longitude: place.longitude)); return spots.count - 1 }()
                spots[index].names[place.atlas, default: 0] += 1
                spots[index].maps += 1
                if place.mark != .unsure { spots[index].sure = true }
                for page in FigureHomes.pages[key] ?? [] { spots[index].pages[page, default: 0] += 1 }
            }
        }
        return spots.compactMap { spot -> AtlasPlace? in
            let names = spot.names.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map(\.key)
            guard let first = names.first else { return nil }
            return AtlasPlace(name: first, also: Array(names.dropFirst()), latitude: spot.latitude, longitude: spot.longitude, maps: spot.maps, isUnsure: !spot.sure,
                              pages: spot.pages.sorted { ($1.value, $0.key) < ($0.value, $1.key) }.map(\.key))
        }
        .sorted { ($1.maps, $0.name) < ($0.maps, $1.name) }
    }()
}

/// The windows the map is seen through.
enum AtlasWindow: String, CaseIterable, Identifiable {
    case arabia, sham, iraq, lands, world
    var id: String { rawValue }

    var title: String {
        switch self {
        case .arabia: return "Arabia"
        case .sham: return "Shām & Egypt"
        case .iraq: return "Iraq & Persia"
        case .lands: return "The Muslim Lands"
        case .world: return "The World"
        }
    }

    var map: FigureMap {
        switch self {
        case .arabia: return FigureMap(west: 33.5, east: 57, north: 31.5, south: 11.5, scale: 500)
        case .sham: return FigureMap(west: 28.4, east: 42.2, north: 38, south: 26.6, scale: 200)
        case .iraq: return FigureMap(west: 38, east: 70, north: 43, south: 26, scale: 500)
        case .lands: return FigureMap(west: -12, east: 78, north: 48, south: 4, scale: 1_000)
        case .world: return FigureMap(west: -100, east: 146, north: 64, south: -14, scale: 3_000)
        }
    }

    func holds(_ place: AtlasPlace) -> Bool {
        let map = self.map
        return place.longitude > map.west && place.longitude < map.east && place.latitude < map.north && place.latitude > map.south
    }
}

// MARK: - The map

/// The ground with every place in the window on it: a dot as large as the maps it is on, and as many of the
/// names as there is room for, the most mapped first.
struct AtlasMap: View {
    let window: AtlasWindow
    @Binding var chosen: AtlasPlace?
    @State private var land = FigureLand.rings

    var body: some View {
        let map = window.map, places = AtlasPlace.all.filter(window.holds)
        FigureMapInk(map: map, land: land).equatable()
            .overlay {
                GeometryReader { geometry in
                    let width = geometry.size.width
                    ZStack(alignment: .topLeading) {
                        AtlasDots(window: window, places: places, chosen: chosen?.id).equatable()
                        PictureScrub<String>(find: { point in
                            nearestSpot(places.map { place in
                                let at = map.point(place.latitude, place.longitude, width), r = AtlasDots.radius(place, width)
                                return PictureSpot(id: place.id, frame: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2), corner: r)
                            }, to: point, reach: 26)
                        }, callout: { id in
                            places.first { $0.id == id }.map { DataCallout($0.name, value: $0.maps == 1 ? "On 1 map" : "On \($0.maps) maps") }
                        }, tap: { id in chosen = places.first { $0.id == id } }, reached: { id in chosen = places.first { $0.id == id } })
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .frame(maxWidth: 720).frame(maxWidth: .infinity)
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: "\(window.title): \(places.count) places"))
            .task {
                guard land.isEmpty else { return }
                land = await FigureLand.load()
            }
    }
}

private struct AtlasDots: View, Equatable {
    let window: AtlasWindow
    let places: [AtlasPlace]
    let chosen: String?

    static func radius(_ place: AtlasPlace, _ width: CGFloat) -> CGFloat { (2.6 + CGFloat(Double(place.maps).squareRoot()) * 1.25) * max(1, min(width / 360, 1.7)) }

    var body: some View {
        let map = window.map
        Canvas { context, size in
            let unit = max(1, min(size.width / 360, 1.5))
            let spots = places.map { (place: $0, at: map.point($0.latitude, $0.longitude, size.width), r: Self.radius($0, size.width)) }
            for spot in spots.reversed() {
                let box = CGRect(x: spot.at.x - spot.r, y: spot.at.y - spot.r, width: spot.r * 2, height: spot.r * 2)
                context.fill(Path(ellipseIn: box.insetBy(dx: -1.2, dy: -1.2)), with: .color(.paint(0xfff6df)))
                if spot.place.isUnsure {
                    context.stroke(Path(ellipseIn: box), with: .color(.paint(0x7a2d17)), style: StrokeStyle(lineWidth: 1.4, dash: [2, 1.6]))
                } else {
                    context.fill(Path(ellipseIn: box), with: .color(.paint(spot.place.id == chosen ? 0x0c7a5c : 0x9c3a1c)))
                }
                if spot.place.id == chosen { context.stroke(Path(ellipseIn: box.insetBy(dx: -4, dy: -4)), with: .color(.paint(0x0c7a5c)), lineWidth: 2.2) }
            }
            // A name goes to the right of its dot, or left, above or below, wherever it covers no dot and no other name.
            var taken = spots.map { CGRect(x: $0.at.x - $0.r, y: $0.at.y - $0.r, width: $0.r * 2, height: $0.r * 2) }
            let ordered = spots.sorted { ($0.place.id == chosen ? 1 : 0, $0.place.maps) > ($1.place.id == chosen ? 1 : 0, $1.place.maps) }
            for spot in ordered {
                let words = Text(verbatim: spot.place.name).font(.system(size: 9.8 * unit, weight: spot.place.maps > 4 || spot.place.id == chosen ? .heavy : .semibold))
                let ink = context.resolve(words.foregroundColor(.paint(0x33180c))), wide = ink.measure(in: CGSize(width: 300, height: 40)), gap = spot.r + 3
                let boxes = [CGRect(x: spot.at.x + gap, y: spot.at.y - wide.height / 2, width: wide.width, height: wide.height),
                             CGRect(x: spot.at.x - gap - wide.width, y: spot.at.y - wide.height / 2, width: wide.width, height: wide.height),
                             CGRect(x: spot.at.x - wide.width / 2, y: spot.at.y - gap - wide.height, width: wide.width, height: wide.height),
                             CGRect(x: spot.at.x - wide.width / 2, y: spot.at.y + gap, width: wide.width, height: wide.height)]
                let own = CGRect(x: spot.at.x - spot.r, y: spot.at.y - spot.r, width: spot.r * 2, height: spot.r * 2), room = CGRect(origin: .zero, size: size).insetBy(dx: 2, dy: 2)
                guard let box = boxes.first(where: { box in room.contains(box) && !taken.contains { $0 != own && $0.intersects(box.insetBy(dx: -1, dy: 0.5)) } }) else { continue }
                taken.append(box)
                let halo = context.resolve(words.foregroundColor(.paint(0xfff4d8, 0.95)))
                for (dx, dy) in [(-1.1, 0.0), (1.1, 0), (0, -1.1), (0, 1.1), (-0.8, -0.8), (0.8, 0.8)] { context.draw(halo, at: CGPoint(x: box.midX + dx, y: box.midY + dy)) }
                context.draw(ink, at: CGPoint(x: box.midX, y: box.midY))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
    }
}

// MARK: - The page

struct AtlasView: View {
    var body: some View {
        FaithPicturesPage(title: "The Atlas", scene: "mapTable") { AtlasContent() }
    }
}

private struct AtlasContent: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.figureDoors) private var doors
    @State private var window = AtlasWindow.arabia
    @State private var chosen = AtlasPlace.all.first
    @State private var showsAll = false

    private static let shown = 6

    var body: some View {
        Section {
            DataChartBlock(title: "Every place on every map",
                           note: "\(AtlasPlace.all.count) places, from every map in the articles but the close-up ones. A larger dot is on more of them, and a dashed one is a site scholars only think is there.") {
                VStack(alignment: .leading, spacing: 12) {
                    FlowLayout(spacing: 6) {
                        ForEach(AtlasWindow.allCases) { entry in
                            Button {
                                Settings.shared.hapticFeedback()
                                window = entry
                                if let place = chosen, !entry.holds(place) { chosen = AtlasPlace.all.first(where: entry.holds) }
                            } label: { Text(verbatim: entry.title) }
                                .buttonStyle(.accentChip(filled: window == entry))
                                .accessibilityAddTraits(window == entry ? .isSelected : [])
                        }
                    }
                    AtlasMap(window: window, chosen: $chosen)
                }
            }
        } header: {
            ResourceSectionHeader("THE MAP", icon: "map")
        }
        .onChange(of: chosen) { _ in showsAll = false }

        if let chosen {
            Section {
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: chosen.name).font(.headline)
                    Text(verbatim: detail(chosen)).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 2)
                ForEach(showsAll ? chosen.pages : Array(chosen.pages.prefix(Self.shown)), id: \.self) { page in
                    Button { doors.open(page) } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "book").foregroundStyle(appearance.accent).frame(width: 22)
                            Text(verbatim: PicturePage.title(page)).foregroundStyle(Color.primary).multilineTextAlignment(.leading)
                            Spacer(minLength: 6)
                            Image(systemName: "chevron.forward").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        }
                        .font(.subheadline).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                if chosen.pages.count > Self.shown, !showsAll {
                    Button {
                        Settings.shared.hapticFeedback()
                        withAnimation(.easeInOut(duration: 0.2)) { showsAll = true }
                    } label: { Text(verbatim: "Show all \(chosen.pages.count)").font(.subheadline.weight(.semibold)).foregroundStyle(appearance.accent) }
                        .buttonStyle(.plain)
                }
            } header: {
                ResourceSectionHeader("READ ABOUT IT", icon: "book")
            }
        }

        Section {
            DataChartBlock(title: "The places on the most maps", note: "Tap one to see its pages.") {
                DataRowChart(bars: AtlasPlace.all.prefix(12).map { place in
                    DataBar(id: place.id, label: place.name, value: Double(place.maps), spoken: "\(place.maps) maps")
                }, select: { bar in
                    guard let place = AtlasPlace.all.first(where: { $0.id == bar.id }) else { return }
                    Settings.shared.hapticFeedback()
                    if !window.holds(place) { window = AtlasWindow.allCases.first { $0.holds(place) } ?? .world }
                    chosen = place
                })
            }
        } header: {
            ResourceSectionHeader("MOST MAPPED", icon: "chart.bar.xaxis")
        }
    }

    private func detail(_ place: AtlasPlace) -> String {
        var parts = [place.maps == 1 ? "On 1 map" : "On \(place.maps) maps"]
        parts.append(place.pages.count == 1 ? "in 1 article" : "in \(place.pages.count) articles")
        var line = parts.joined(separator: ", ")
        if !place.also.isEmpty { line += ". Its dot also stands for " + place.also.formatted(.list(type: .and)) }
        if place.isUnsure { line += ". Its site is only thought to be here" }
        return line + "."
    }
}

/// The door to it, on Islam Stats and on the pages of pictures that are full of places.
struct AtlasDoorLabel: View {
    var body: some View {
        PictureDoorLabel(title: "The Atlas", caption: "Every place on the articles\u{2019} maps, and the pages each one is in") {
            Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.paint(0x3f7f8c)))
                let window = FigureMap(west: 28, east: 62, north: 38, south: 12)
                func at(_ latitude: Double, _ longitude: Double) -> CGPoint { CGPoint(x: size.width * CGFloat((longitude - window.west) / (window.east - window.west)), y: size.height * CGFloat((window.north - latitude) / (window.north - window.south))) }
                // Arabia between its two seas, and the lands over it.
                var ground = Path()
                for (index, point) in [(38.0, 28.0), (36.6, 31), (36.6, 36), (31.3, 34), (31.2, 28), (12, 28), (12, 39), (21, 37), (27.6, 34), (29.4, 35), (21, 39.2), (12.8, 43.4), (15.6, 52), (22.4, 59.8), (24, 56.4), (24.2, 51.6), (30, 48.2), (27, 52), (25.4, 58), (25, 62), (38, 62)].enumerated() {
                    index == 0 ? ground.move(to: at(point.0, point.1)) : ground.addLine(to: at(point.0, point.1))
                }
                ground.closeSubpath()
                context.fill(ground, with: .color(.paint(0xe6cd99)))
                for (latitude, longitude, r) in [(21.4, 39.8, 4.2), (24.5, 39.6, 4.0), (33.5, 36.3, 3.0), (31.8, 35.2, 2.6), (32, 44.4, 2.9), (30.4, 47.7, 2.4), (30, 31.2, 2.5), (15.4, 44.2, 2.2), (36.2, 58.8, 2)] {
                    let p = at(latitude, longitude)
                    context.fill(Path(ellipseIn: CGRect(x: p.x - r - 0.8, y: p.y - r - 0.8, width: (r + 0.8) * 2, height: (r + 0.8) * 2)), with: .color(.paint(0xfff6df)))
                    context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(.paint(0x9c3a1c)))
                }
            }
            .environment(\.layoutDirection, .leftToRight)
        }
    }
}
#endif
