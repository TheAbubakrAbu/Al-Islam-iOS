#if os(iOS)
import SwiftUI

// The Faith & Knowledge resources in pictures (Abu, 2026-12-21): what their seven pages share, and the charts
// made for them alone. A page is sections of figures from `ArticleFigures`, every part of which opens its
// article, round one chart of the whole subject. English, as the articles they open are.

// MARK: - The page

/// An article or a sunnah to open, by its id.
private struct OpenedPage: Equatable { let id: String }

/// The frame of a page of Faith & Knowledge pictures: its list, its title, and the push its parts share.
struct FaithPicturesPage<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    @State private var opened: OpenedPage?

    var body: some View {
        List {
            Group { content }.themedListRowBackground()
        }
        .environment(\.figureDoors, FigureDoors(open: { id in
            Settings.shared.hapticFeedback()
            opened = OpenedPage(id: id)
        }))
        .applyConditionalListStyle()
        .englishArticle()
        .navigationTitle(Text(verbatim: title))
        .navigationBarTitleDisplayMode(.inline)
        .pushDestination(item: $opened) { page in
            if let sunnah = SunnahView.entries.first(where: { $0.id == page.id }) {
                SunnahArticleView(entry: sunnah)
            } else {
                IslamArticleCatalog.destination(id: page.id)
            }
        }
    }
}

/// A section of a page of pictures, under the header every resource uses.
struct FaithPart<Content: View>: View {
    let title: String
    let icon: String
    @ViewBuilder let content: Content

    init(_ title: String, _ icon: String, @ViewBuilder content: () -> Content) { self.title = title; self.icon = icon; self.content = content() }

    var body: some View {
        Section { content } header: { ResourceSectionHeader(title, icon: icon) }
    }
}

/// One figure of the articles on a page of pictures, its parts opening their pages.
struct FaithFigure: View {
    @Environment(\.appearance) private var appearance
    let key: String
    let pages: [String: String]

    init(_ key: String, opens pages: [String: String] = [:]) { self.key = key; self.pages = pages }

    var body: some View {
        if let figure = ArticleFigures.all[key] {
            FaithDrawing(title: figure.title, note: figure.note.isEmpty ? nil : figure.note, pages: pages) {
                ArticleFigureDrawing(kind: figure.kind, accent: appearance.accent)
            }
        }
    }
}

/// A drawing with its title and note, its parts opening their pages.
struct FaithDrawing<Drawing: View>: View {
    @Environment(\.figureDoors) private var doors
    let title: String
    var note: String?
    var pages: [String: String] = [:]
    @ViewBuilder let drawing: Drawing

    var body: some View {
        DataChartBlock(title: title, note: note) {
            drawing.environment(\.figureDoors, FigureDoors(pages: pages, open: doors.open))
        }
    }
}

// MARK: - The prophets across the Quran

/// The twenty-five prophets down the side and the 114 surahs across, a mark where a surah names him: darker
/// the more ayahs of it do. A finger reads a mark; a tap opens his story.
struct ProphetsAcrossSurahs: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.figureDoors) private var doors
    @State private var mostFirst = false
    @ScaledMetric(relativeTo: .caption) private var row: CGFloat = 20

    var body: some View {
        let all = mostFirst ? ProphetFacts.all.sorted { $0.times > $1.times } : ProphetFacts.all
        VStack(spacing: 12) {
            Picker(selection: $mostFirst) {
                Text(verbatim: "As they came").tag(false)
                Text(verbatim: "Named most").tag(true)
            } label: { Text(verbatim: "Order") }
            .pickerStyle(.segmented)

            HeightFromWidth(height: { _ in row * CGFloat(all.count) + 18 }) {
                GeometryReader { geometry in
                    let name: CGFloat = 86, count: CGFloat = 32, wide = geometry.size.width - name - count, step = wide / 114
                    ZStack(alignment: .topLeading) {
                        Canvas { context, _ in
                            for tick in [1, 30, 60, 90, 114] {
                                let x = name + (CGFloat(tick) - 0.5) * step
                                var line = Path(); line.move(to: CGPoint(x: x, y: 0)); line.addLine(to: CGPoint(x: x, y: row * CGFloat(all.count)))
                                context.stroke(line, with: .color(.primary.opacity(0.1)), lineWidth: 1)
                                context.draw(Text(verbatim: "\(tick)").font(.caption2).foregroundColor(.secondary), at: CGPoint(x: min(x, name + wide - 6), y: row * CGFloat(all.count) + 10))
                            }
                            for (index, prophet) in all.enumerated() {
                                let y = row * (CGFloat(index) + 0.5)
                                context.draw(Text(verbatim: prophet.name).font(.caption.weight(.semibold)).foregroundColor(.primary), at: CGPoint(x: 0, y: y), anchor: .leading)
                                context.draw(Text(verbatim: "\(prophet.times)").font(.caption.monospacedDigit()).foregroundColor(.secondary), at: CGPoint(x: geometry.size.width, y: y), anchor: .trailing)
                                var rail = Path(); rail.move(to: CGPoint(x: name, y: y)); rail.addLine(to: CGPoint(x: name + wide, y: y))
                                context.stroke(rail, with: .color(.primary.opacity(0.07)), lineWidth: 1)
                                for surah in prophet.surahs {
                                    let strong = min(1, 0.45 + Double(surah.ayahs.count) * 0.08), w = max(step * 0.95, 2.4)
                                    context.fill(Path(roundedRect: CGRect(x: name + (CGFloat(surah.number) - 0.5) * step - w / 2, y: y - row * 0.36, width: w, height: row * 0.72), cornerRadius: 1.1),
                                                 with: .color(appearance.accent.opacity(strong)))
                                }
                            }
                        }
                        PictureScrub<String>(find: { point in
                            let line = Int(point.y / row)
                            guard all.indices.contains(line), point.y >= 0 else { return nil }
                            let prophet = all[line], top = row * CGFloat(line)
                            if point.x < name { return PictureSpot(id: prophet.key, frame: CGRect(x: 0, y: top + 1, width: name - 6, height: row - 2)) }
                            guard let near = prophet.surahs.min(by: { abs(place($0.number) - point.x) < abs(place($1.number) - point.x) }) else { return nil }
                            func place(_ number: Int) -> CGFloat { name + (CGFloat(number) - 0.5) * step }
                            return PictureSpot(id: "\(prophet.key) \(near.number)", frame: CGRect(x: place(near.number) - 2, y: top + 1, width: 4, height: row - 2), corner: 1)
                        }, callout: { id in
                            let parts = id.split(separator: " ")
                            guard let prophet = ProphetFacts.named(String(parts[0])) else { return nil }
                            if parts.count > 1, let surah = prophet.surahs.first(where: { $0.number == Int(parts[1]) }) {
                                return DataCallout(prophet.name, value: "\(surah.number). \(surah.name), \(surah.ayahs.count) \(surah.ayahs.count == 1 ? "ayah" : "ayahs")")
                            }
                            return DataCallout(prophet.name, value: "Named \(prophet.times) times in \(prophet.surahs.count) surahs")
                        }, tap: { id in
                            if let prophet = ProphetFacts.named(String(id.prefix { $0 != " " })), let page = prophet.stories.first ?? (prophet.pillars.isEmpty ? nil : prophet.pillars) { doors.open(page) }
                        })
                    }
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityRepresentation {
                VStack { ForEach(all, id: \.key) { prophet in Text(verbatim: "\(prophet.name), named \(prophet.times) times in \(prophet.surahs.count) surahs") } }
            }
        }
    }
}

// MARK: - The surahs as they came down

#if HAS_QURAN
/// The 114 surahs as columns as tall as their ayahs, coloured by where they came down: in the order of
/// revelation, or in the mushaf's own.
struct SurahsAsTheyCame: View {
    @State private var asRevealed = true
    private let height: CGFloat = 150

    var body: some View {
        let quran = QuranData.shared.quran
        let surahs = asRevealed ? quran.filter { $0.revelationOrder != nil }.sorted { ($0.revelationOrder ?? 0) < ($1.revelationOrder ?? 0) } : quran
        let top = CGFloat(max(surahs.map(\.numberOfAyahs).max() ?? 1, 1))
        VStack(spacing: 12) {
            Picker(selection: $asRevealed) {
                Text(verbatim: "As revealed").tag(true)
                Text(verbatim: "As in the mushaf").tag(false)
            } label: { Text(verbatim: "Order") }
            .pickerStyle(.segmented)
            GeometryReader { geometry in
                let step = geometry.size.width / CGFloat(max(surahs.count, 1))
                ZStack(alignment: .topLeading) {
                    Canvas { context, size in
                        for (index, surah) in surahs.enumerated() {
                            let tall = max(size.height * CGFloat(surah.numberOfAyahs) / top, 2)
                            context.fill(Path(roundedRect: CGRect(x: step * CGFloat(index) + 0.3, y: size.height - tall, width: step - 0.6, height: tall), cornerRadius: 0.8),
                                         with: .color(Self.color(surah.type)))
                        }
                    }
                    PictureScrub<Int>(find: { point in
                        let index = Int(point.x / step)
                        guard surahs.indices.contains(index), point.x >= 0 else { return nil }
                        let tall = max(height * CGFloat(surahs[index].numberOfAyahs) / top, 2)
                        return PictureSpot(id: index, frame: CGRect(x: step * CGFloat(index), y: height - tall, width: step, height: tall), corner: 1)
                    }, callout: { index in
                        guard surahs.indices.contains(index) else { return nil }
                        let surah = surahs[index]
                        return DataCallout(surah.nameTransliteration, value: "\(surah.numberOfAyahs) ayahs, \(surah.type == "makkan" ? "Makkan" : "Madinan")" + (surah.revelationOrder.map { ", number \($0) to come down" } ?? ""))
                    })
                }
            }
            .frame(height: height)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement().accessibilityLabel(Text(verbatim: "The 114 surahs as columns as tall as their ayahs, \(asRevealed ? "in the order they came down" : "in the order of the mushaf")"))
            FigureLegend(items: [("Makkan: \(surahs.filter { $0.type == "makkan" }.count) surahs", 0), ("Madinan: \(surahs.filter { $0.type != "makkan" }.count) surahs", 1)])
        }
    }

    private static func color(_ type: String) -> Color { FigurePaint.color(type == "makkan" ? 0 : 1) }
}
#endif

// MARK: - The sunnahs round a day

/// Every sunnah of the library as a dot, at the hour of the day it falls in; those that belong to no hour
/// stand on the ring inside. A group is chosen by a finger, and its sunnahs are listed under the clock.
struct SunnahClock: View {
    typealias Group = SunnahView.Entry.Group
    @Binding var chosen: Group

    /// A group's stretch of its ring in turns from the top (noon), clockwise, and its paint.
    private static let outer: [(group: Group, from: Double, to: Double, paint: Int)] = [
        (.waking, FigureRing.hour(27.6), FigureRing.hour(30.4), 3), (.home, FigureRing.hour(30.7), FigureRing.hour(35), 0),
        (.food, FigureRing.hour(12), FigureRing.hour(15.4), 2), (.day, FigureRing.hour(15.8), FigureRing.hour(20.4), 5), (.night, FigureRing.hour(20.8), FigureRing.hour(26.8), 4),
    ]
    private static let inner: [(group: Group, from: Double, to: Double, paint: Int)] = [
        (.prayer, -0.1, 0.1, 1), (.week, 0.1, 0.3, 7), (.occasions, 0.3, 0.5, 6), (.company, 0.5, 0.7, 2), (.purification, 0.7, 0.9, 0),
    ]
    static let counts: [Group: Int] = Dictionary(grouping: SunnahView.entries, by: \.group).mapValues(\.count)
    static func paint(_ group: Group) -> Int { (outer + inner).first { $0.group == group }?.paint ?? 1 }

    var body: some View {
        GeometryReader { geometry in
            // A little inside the square it is given, so the hours beside it are never cut.
            let whole = min(geometry.size.width, geometry.size.height), side = whole * 0.94, middle = CGPoint(x: geometry.size.width / 2, y: whole / 2)
            ZStack {
                Canvas { context, _ in draw(context, middle, side) }
                VStack(spacing: 3) {
                    Image(systemName: chosen.systemImage).font(.title3.weight(.semibold)).foregroundStyle(FigurePaint.color(Self.paint(chosen)))
                    Text(verbatim: chosen.rawValue).font(.caption.weight(.bold)).multilineTextAlignment(.center)
                    Text(verbatim: "\(Self.counts[chosen] ?? 0) sunnahs").font(.caption2).foregroundStyle(.secondary)
                }
                .frame(width: side * 0.27).insidePicture().position(middle)
                PictureScrub<Group>(find: { point in
                    let reach = hypot(point.x - middle.x, point.y - middle.y)
                    guard reach > side * 0.15, reach < side * 0.5 else { return nil }
                    var turn = Double(atan2(point.y - middle.y, point.x - middle.x)) / (2 * .pi) + 0.25
                    turn -= turn.rounded(.down)
                    let ring = reach > side * 0.315 ? Self.outer : Self.inner
                    // The slice under the finger, or the nearest one: the hours between two groups are nobody's.
                    let near = ring.min { gap(turn, $0) < gap(turn, $1) }
                    return near.map { PictureSpot(id: $0.group, frame: CGRect(x: point.x, y: point.y, width: 1, height: 1)) }
                }, callout: { _ in nil }, tap: { chosen = $0 }, reached: { chosen = $0 }, ringed: false)
            }
        }
        .aspectRatio(1, contentMode: .fit).frame(maxWidth: 400).frame(maxWidth: .infinity)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement().accessibilityLabel(Text(verbatim: "The sunnahs round a day: \(chosen.rawValue), \(Self.counts[chosen] ?? 0) sunnahs"))
        .accessibilityAdjustableAction { direction in
            let all = Group.allCases, at = all.firstIndex(of: chosen) ?? 0
            chosen = all[(at + (direction == .increment ? 1 : all.count - 1)) % all.count]
        }
    }

    private func gap(_ turn: Double, _ slice: (group: Group, from: Double, to: Double, paint: Int)) -> Double {
        let half = (slice.to - slice.from) / 2
        var away = abs(turn - (slice.from + half)); away -= away.rounded(.down); away = min(away, 1 - away)
        return max(0, away - half)
    }

    private func draw(_ context: GraphicsContext, _ middle: CGPoint, _ side: CGFloat) {
        func spot(_ turn: Double, _ radius: CGFloat) -> CGPoint { let a = (turn - 0.25) * 2 * .pi; return CGPoint(x: middle.x + cos(a) * radius, y: middle.y + sin(a) * radius) }
        // The day itself: noon's light above and the night below.
        var day = Path(ellipseIn: CGRect(x: middle.x - side * 0.435, y: middle.y - side * 0.435, width: side * 0.87, height: side * 0.87))
        day.addEllipse(in: CGRect(x: middle.x - side * 0.415, y: middle.y - side * 0.415, width: side * 0.83, height: side * 0.83))
        context.fill(day, with: .linearGradient(Gradient(colors: [.paint(0x8ec5dd), .paint(0xf5c98d), .paint(0x4a4a86), .paint(0x121a3c)]), startPoint: CGPoint(x: 0, y: middle.y - side * 0.43), endPoint: CGPoint(x: 0, y: middle.y + side * 0.43)), style: FillStyle(eoFill: true))
        for (ring, near, far) in [(Self.outer, side * 0.325, side * 0.405), (Self.inner, side * 0.185, side * 0.3)] {
            for slice in ring {
                let hue = FigurePaint.color(slice.paint), on = slice.group == chosen
                var wedge = Path()
                wedge.addArc(center: middle, radius: far, startAngle: .radians((slice.from + 0.004 - 0.25) * 2 * .pi), endAngle: .radians((slice.to - 0.004 - 0.25) * 2 * .pi), clockwise: false)
                wedge.addArc(center: middle, radius: near, startAngle: .radians((slice.to - 0.004 - 0.25) * 2 * .pi), endAngle: .radians((slice.from + 0.004 - 0.25) * 2 * .pi), clockwise: true)
                wedge.closeSubpath()
                context.fill(wedge, with: .color(hue.opacity(on ? 0.3 : 0.1)))
                if on { context.stroke(wedge, with: .color(hue), lineWidth: 2) }
                // Its sunnahs, a dot each, in as many rows as its slice needs.
                let count = Self.counts[slice.group] ?? 0
                guard count > 0 else { continue }
                let long = (slice.to - slice.from - 0.02) * 2 * .pi * Double(near + far) / 2, deep = Double(far - near) * 0.8
                let rows = max(1, Int((Double(count) * deep / long).squareRoot().rounded(.up))), across = Int((Double(count) / Double(rows)).rounded(.up))
                let dot = min(CGFloat(long) / CGFloat(across), CGFloat(deep) / CGFloat(rows)) * 0.33
                for index in 0 ..< count {
                    let line = index / across, inLine = min(across, count - line * across)
                    let radius = near + (far - near) * (0.1 + 0.8 * (CGFloat(line) + 0.5) / CGFloat(rows))
                    let turn = slice.from + 0.01 + (slice.to - slice.from - 0.02) * (Double(index % across) + 0.5 + Double(across - inLine) / 2) / Double(across)
                    let at = spot(turn, radius)
                    context.fill(Path(ellipseIn: CGRect(x: at.x - dot, y: at.y - dot, width: dot * 2, height: dot * 2)), with: .color(hue.opacity(on ? 1 : 0.75)))
                }
            }
        }
        for (name, turn) in [("noon", 0.0), ("6 pm", 0.25), ("midnight", 0.5), ("6 am", 0.75)] {
            context.draw(Text(verbatim: name).font(.system(size: side * 0.03, weight: .semibold)).foregroundColor(.secondary), at: spot(turn, side * (turn == 0.25 || turn == 0.75 ? 0.468 : 0.458)))
        }
    }
}

// MARK: - The door

/// The seven resources that have a page of pictures here, each with its door.
enum FaithPictures: String, CaseIterable, Identifiable {
    case stories, companions, preservation, hadithScience, pillars, guides, sunnahs
    var id: String { rawValue }

    init?(home: IslamArticleHome) {
        switch home {
        case .stories: self = .stories
        case .companions: self = .companions
        case .preservation: self = .preservation
        case .hadithScience: self = .hadithScience
        case .pillars: self = .pillars
        case .guides: self = .guides
        default: return nil
        }
    }

    var title: String {
        switch self {
        case .stories: return "The Prophets in Pictures"
        case .companions: return "The Companions in Pictures"
        case .preservation: return "The Preservation in Pictures"
        case .hadithScience: return "Hadith Science in Pictures"
        case .pillars: return "The Pillars in Pictures"
        case .guides: return "The Guides in Pictures"
        case .sunnahs: return "The Sunnahs in Pictures"
        }
    }

    var caption: String {
        switch self {
        case .stories: return "One family tree, the lands of the nations, and every prophet across the 114 surahs"
        case .companions: return "The Prophet\u{2019}s \u{FDFA} family, the caliphs side by side, and who narrated most"
        case .preservation: return "The road to your hand, the surahs as they came down, and the oldest leaves"
        case .hadithScience: return "One hadith spreading, the five tests, and the size of the books"
        case .pillars: return "Worship across a day, a year and a life, and how the beliefs connect"
        case .guides: return "Hajj on the map and day by day, umrah, wudu and the prayer"
        case .sunnahs: return "All \(SunnahView.entries.count) round the clock, at the hour each one falls"
        }
    }

    @ViewBuilder var page: some View {
        switch self {
        case .stories: ProphetsPicturesView()
        case .companions: CompanionsPicturesView()
        case .preservation: PreservationPicturesView()
        case .hadithScience: HadithSciencePicturesView()
        case .pillars: PillarsPicturesView()
        case .guides: GuidesPicturesView()
        case .sunnahs: SunnahsPicturesView()
        }
    }
}

/// The IN PICTURES door of a Faith & Knowledge resource, under its hero.
struct FaithPicturesSection: View {
    let pictures: FaithPictures

    var body: some View {
        InPicturesSection {
            NavigationLink { LazyDestination { pictures.page } } label: { FaithPicturesLabel(pictures: pictures) }
        }
    }
}

struct FaithPicturesLabel: View {
    let pictures: FaithPictures
    var body: some View {
        PictureDoorLabel(title: pictures.title, caption: pictures.caption) { FaithPlate(pictures: pictures) }
    }
}

/// What is behind the door, in miniature.
struct FaithPlate: View {
    let pictures: FaithPictures

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            func paint(_ index: Int) -> GraphicsContext.Shading { .color(FigurePaint.color(index)) }
            func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ index: Int) { context.fill(Path(ellipseIn: CGRect(x: w * x - r, y: h * y - r, width: r * 2, height: r * 2)), with: paint(index)) }
            func line(_ x: CGFloat, _ y: CGFloat, _ u: CGFloat, _ v: CGFloat, _ index: Int, _ thick: CGFloat = 2) {
                var path = Path(); path.move(to: CGPoint(x: w * x, y: h * y)); path.addLine(to: CGPoint(x: w * u, y: h * v)); context.stroke(path, with: paint(index), style: StrokeStyle(lineWidth: thick, lineCap: .round))
            }
            switch pictures {
            case .stories:
                line(0.5, 0.12, 0.5, 0.42, 7); line(0.5, 0.42, 0.2, 0.9, 1); line(0.5, 0.42, 0.72, 0.66, 3); line(0.72, 0.66, 0.56, 0.92, 3); line(0.72, 0.66, 0.9, 0.92, 3)
                dot(0.5, 0.12, 4, 7); dot(0.5, 0.42, 5, 0); dot(0.2, 0.88, 5, 1); dot(0.72, 0.66, 4, 3); dot(0.56, 0.9, 3.5, 3); dot(0.9, 0.9, 3.5, 3)
            case .companions:
                for (index, span) in [(0.0, 0.1), (0.1, 0.44), (0.44, 0.82), (0.82, 1.0)].enumerated() { line(0.04 + span.0 * 0.92 + 0.02, 0.14 + CGFloat(index) * 0.24, 0.04 + span.1 * 0.92, 0.14 + CGFloat(index) * 0.24, index, 6) }
            case .preservation:
                for (index, tall) in [0.2, 0.32, 0.24, 0.46, 0.36, 0.6, 0.5, 0.42, 1, 0.7, 0.86, 0.56, 0.66, 0.4].enumerated() { let x = 0.04 + CGFloat(index) * 0.0708; line(x, 0.96, x, 0.96 - CGFloat(tall) * 0.9, index < 8 ? 0 : 1, 3.4) }
            case .hadithScience:
                for y in [0.2, 0.5, 0.8] { line(0.08, 0.5, 0.36, y, 1); for lift in [-0.1, 0.1] { line(0.36, y, 0.66, y + lift, 2, 1.6); line(0.66, y + lift, 0.94, y + lift * 1.3, 3, 1.4); dot(0.66, y + lift, 2.4, 2); dot(0.94, y + lift * 1.3, 2.4, 3) }; dot(0.36, y, 3.2, 1) }
                dot(0.08, 0.5, 5, 0)
            case .pillars:
                var roof = Path(); roof.move(to: CGPoint(x: w * 0.04, y: h * 0.34)); roof.addLine(to: CGPoint(x: w * 0.5, y: 0)); roof.addLine(to: CGPoint(x: w * 0.96, y: h * 0.34)); roof.closeSubpath()
                context.fill(roof, with: paint(1))
                for (index, hue) in [1, 2, 5, 4, 0].enumerated() { let x = 0.14 + CGFloat(index) * 0.18; line(x, 0.48, x, 0.84, hue, 6) }
                line(0.06, 0.96, 0.94, 0.96, 7, 3)
            case .guides:
                for (index, hue) in [1, 2, 3, 0, 4].enumerated() { let x = 0.08 + CGFloat(index) * 0.21, y = 0.76 - CGFloat(index % 2) * 0.5; if index < 4 { line(x, y, x + 0.21, 0.76 - CGFloat((index + 1) % 2) * 0.5, 7, 1.6) }; dot(x, y, 5.5, hue) }
            case .sunnahs:
                let r = h * 0.47, middle = CGPoint(x: w / 2, y: h / 2)
                for (index, hue) in [2, 5, 4, 3, 0].enumerated() {
                    var arc = Path(); arc.addArc(center: middle, radius: r - 4, startAngle: .degrees(Double(index) * 72 - 86), endAngle: .degrees(Double(index) * 72 - 24), clockwise: false)
                    context.stroke(arc, with: paint(hue), style: StrokeStyle(lineWidth: 6.5, lineCap: .round))
                }
                context.fill(Path(ellipseIn: CGRect(x: middle.x - 4, y: middle.y - 4, width: 8, height: 8)), with: paint(2))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}
#endif
