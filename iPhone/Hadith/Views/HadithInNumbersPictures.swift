#if os(iOS)
import SwiftUI

// The pictures of Hadith Stats (Abu, 2026-12-14: "HADITH TIMEEEEEEE LETS GOOO", after the Quran
// round's pictures): the shelf as spines, where the compilers came from, each book's chapters, where
// the agreed-upon and qudsi hadiths fall, the narrowest point and whose words drawn as chains, every
// narrator by generation and the Companions who narrated most. Each reads out what lies under a finger
// and opens it on a tap, as the Quran pictures do (QuranInNumbersPictures.swift); every figure comes
// from `HadithNumbers`, counted from the same packs the pages behind them read.

/// Where the callout sits in a picture pinned left to right: in the reading direction of the app.
private extension View {
    func calloutDirection() -> some View {
        environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
    }
}

// MARK: - The shelf

/// Every book standing on one plank, each spine as thick as its hadiths, the six books tallest, then
/// the early collections, the other books and the forties. A spine wide enough carries its title. A
/// finger lifts the spine under it and reads it out; a tap opens the book.
struct HadithShelfPicture: View {
    /// The row that holds it on the Hadith tab.
    static let tabRowID = "hadith-tab-shelf"

    struct Spine {
        let book: HadithNumbers.ShelfBook
        let rect: CGRect
        let shade: Double
    }

    let books: [HadithNumbers.ShelfBook]
    let accent: Color
    var open: ((String) -> Void)? = nil

    @State private var finger: String?

    private let height: CGFloat = 176
    private let plank: CGFloat = 7
    private let gap: CGFloat = 1.5
    private let groupGap: CGFloat = 9
    /// The forties hold forty hadiths each, a hair at this scale: they stand at least this wide.
    static let thinnest: CGFloat = 4

    static func tallness(_ group: HadithCatalogBook.Group) -> CGFloat {
        switch group {
        case .six: return 1
        case .early: return 0.9
        case .other: return 0.8
        case .forties: return 0.6
        }
    }

    /// The spines across `width`: one scale for every book, after the thinnest are set at their least.
    func spines(width: CGFloat) -> [Spine] {
        guard !books.isEmpty, width > 0 else { return [] }
        var groups = 0
        var last: HadithCatalogBook.Group?
        for book in books where book.book.group != last {
            groups += 1
            last = book.book.group
        }
        let room = width - gap * CGFloat(books.count - groups) - groupGap * CGFloat(max(groups - 1, 0))
        var thin = Set<String>()
        var scale: CGFloat = 0
        for _ in 0..<5 {
            let thick = books.filter { !thin.contains($0.id) }.reduce(0) { $0 + $1.hadiths }
            scale = max(room - Self.thinnest * CGFloat(thin.count), 0) / CGFloat(max(thick, 1))
            let next = Set(books.filter { CGFloat($0.hadiths) * scale < Self.thinnest }.map(\.id))
            if next == thin { break }
            thin = next
        }
        var x: CGFloat = 0
        var previous: HadithCatalogBook.Group?
        var place = 0
        var result: [Spine] = []
        let tallest = height - plank - 8
        for book in books {
            if let previous { x += previous == book.book.group ? gap : groupGap }
            if previous != book.book.group { place = 0 }
            let width = max(CGFloat(book.hadiths) * scale, Self.thinnest)
            let tall = tallest * Self.tallness(book.book.group)
            result.append(Spine(book: book, rect: CGRect(x: x, y: height - plank - tall, width: width, height: tall),
                                shade: place.isMultiple(of: 2) ? 1 : 0.72))
            x += width
            previous = book.book.group
            place += 1
        }
        return result
    }

    var body: some View {
        GeometryReader { geometry in
            shelf(spines(width: geometry.size.width))
        }
        .frame(height: height)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "The shelf"))
        .accessibilityValue(spokenValue)
    }

    private func shelf(_ spines: [Spine]) -> some View {
        let shown = spines.first { $0.book.id == finger }
        return ZStack(alignment: .topLeading) {
            Canvas { context, size in
                let board = CGRect(x: 0, y: height - plank, width: size.width, height: plank)
                context.fill(Path(roundedRect: board, cornerRadius: 2.5), with: .color(Color.primary.opacity(0.22)))
                for spine in spines {
                    var rect = spine.rect
                    if spine.book.id == finger { rect.origin.y -= 6 }
                    draw(spine, in: rect, context: context)
                }
            }

            DataScrubSurface(
                track: { location in
                    let found = location.flatMap { spine(at: $0.x, in: spines)?.book.id }
                    DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                    finger = found
                },
                tap: open.map { open -> (CGPoint) -> Void in
                    { location in
                        guard let spine = spine(at: location.x, in: spines) else { return }
                        Settings.shared.hapticFeedback()
                        open(spine.book.id)
                    }
                }
            )

            if let shown {
                DataCalloutPlacement(x: shown.rect.midX, top: shown.rect.minY - 8, ceiling: 0) {
                    DataCalloutView(callout: callout(shown.book))
                        .calloutDirection()
                }
                .allowsHitTesting(false)
            }
        }
    }

    /// A spine in its own layer, so the bands and the title cut through it to the ground behind.
    private func draw(_ spine: Spine, in rect: CGRect, context: GraphicsContext) {
        context.drawLayer { layer in
            layer.fill(Path(roundedRect: rect, cornerRadius: min(2.5, rect.width / 3)),
                       with: .color(accent.opacity(spine.shade)))
            guard rect.width >= 6 else { return }
            var cut = layer
            cut.blendMode = .destinationOut
            for y in [rect.minY + 9, rect.minY + 12.5, rect.maxY - 13.5, rect.maxY - 10] {
                cut.fill(Path(CGRect(x: rect.minX, y: y, width: rect.width, height: 1)), with: .color(.black))
            }
            guard rect.width >= 13 else { return }
            let title = cut.resolve(Text(spine.book.book.displayTitle)
                .font(.system(size: min(10.5, rect.width * 0.6), weight: .semibold)))
            let measured = title.measure(in: CGSize(width: 1000, height: 100))
            guard measured.width <= rect.height - 40 else { return }
            var turned = cut
            turned.translateBy(x: rect.midX, y: rect.midY)
            turned.rotate(by: .degrees(90))
            turned.draw(title, at: .zero, anchor: .center)
        }
    }

    private func spine(at x: CGFloat, in spines: [Spine]) -> Spine? {
        spines.min { distance(x, $0.rect) < distance(x, $1.rect) }
    }

    private func distance(_ x: CGFloat, _ rect: CGRect) -> CGFloat {
        x < rect.minX ? rect.minX - x : (x > rect.maxX ? x - rect.maxX : 0)
    }

    private func callout(_ book: HadithNumbers.ShelfBook) -> DataCallout {
        DataCallout(book.book.displayTitle, lines: [
            DataCallout.Line(value: HadithShare.adding(to: String(localized: "\(book.hadiths) hadiths"), book.hadiths,
                                                       of: books.reduce(0) { $0 + $1.hadiths }), color: accent),
            DataCallout.Line(value: String(localized: "\(book.chapterCount) chapters")),
            DataCallout.Line(value: book.book.displayAuthor)
        ])
    }

    private var spokenValue: String {
        let total = books.reduce(0) { $0 + $1.hadiths }
        return String(localized: "\(books.count) books") + ", " + String(localized: "\(total) hadiths")
    }
}

// MARK: - Where they came from

/// A town a compiler is named for or lived in, with his books.
struct CompilerPlace: Identifiable {
    enum Side { case left, right, above, below }

    let id: String
    let town: String
    let latitude: Double
    let longitude: Double
    /// Book slugs, the main book first: a tap opens it.
    let books: [String]
    let side: Side

    /// The shelf's compilers by the towns their names carry (al-Bukhari of Bukhara, at-Tirmidhi of
    /// Tirmidh, an-Nasa'i of Nasa, Ibn Majah al-Qazwini, Muslim an-Naysaburi, Abu Dawud as-Sijistani,
    /// an-Nawawi of Nawa, at-Tabrizi, ad-Dihlawi of Delhi), or where they lived and taught: Malik in
    /// Madinah, Ahmad in Baghdad, ad-Darimi in Samarqand, Ibn Hajar in Cairo. The forty qudsi hadiths
    /// and the Virtues of the Quran are books of our own time, and stand on no town.
    static let all: [CompilerPlace] = [
        CompilerPlace(id: "madinah", town: String(localized: "Madinah"), latitude: 24.47, longitude: 39.61, books: ["malik"], side: .right),
        CompilerPlace(id: "baghdad", town: String(localized: "Baghdad"), latitude: 33.31, longitude: 44.37, books: ["ahmed", "thulathiyyat"], side: .below),
        CompilerPlace(id: "samarqand", town: String(localized: "Samarqand"), latitude: 39.65, longitude: 66.96, books: ["darimi"], side: .right),
        CompilerPlace(id: "bukhara", town: String(localized: "Bukhara"), latitude: 39.77, longitude: 64.42, books: ["bukhari", "aladab_almufrad"], side: .above),
        CompilerPlace(id: "nishapur", town: String(localized: "Nishapur"), latitude: 36.21, longitude: 58.80, books: ["muslim"], side: .below),
        CompilerPlace(id: "qazwin", town: String(localized: "Qazwin"), latitude: 36.27, longitude: 50.00, books: ["ibnmajah"], side: .below),
        CompilerPlace(id: "sijistan", town: String(localized: "Sijistan"), latitude: 30.96, longitude: 61.86, books: ["abudawud"], side: .right),
        CompilerPlace(id: "tirmidh", town: String(localized: "Tirmidh"), latitude: 37.22, longitude: 67.28, books: ["tirmidhi", "shamail_muhammadiyah"], side: .right),
        CompilerPlace(id: "nasa", town: String(localized: "Nasa"), latitude: 37.98, longitude: 58.20, books: ["nasai"], side: .left),
        CompilerPlace(id: "nawa", town: String(localized: "Nawa"), latitude: 32.89, longitude: 36.04, books: ["nawawi40", "riyad_assalihin"], side: .left),
        CompilerPlace(id: "tabriz", town: String(localized: "Tabriz"), latitude: 38.08, longitude: 46.29, books: ["mishkat_almasabih"], side: .above),
        CompilerPlace(id: "cairo", town: String(localized: "Cairo"), latitude: 30.04, longitude: 31.24, books: ["bulugh_almaram"], side: .below),
        CompilerPlace(id: "delhi", town: String(localized: "Delhi"), latitude: 28.61, longitude: 77.21, books: ["shahwaliullah40"], side: .below)
    ]

    static let makkah = (latitude: 21.42, longitude: 39.83)
    static var madinah: CompilerPlace { all[0] }

    /// Along the Earth's surface, in kilometres.
    func kilometres(to other: CompilerPlace) -> Double {
        let radians = Double.pi / 180
        let la1 = latitude * radians, la2 = other.latitude * radians
        let dLat = la2 - la1, dLon = (other.longitude - longitude) * radians
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(la1) * cos(la2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * 6371 * asin(min(1, h.squareRoot()))
    }
}

/// The lands from Egypt to India with the compilers' towns on them, each joined to Madinah by a faint
/// arc, and the Kaaba at Makkah. The coastlines are the Earth viewer's own (`WorldLand`). A finger reads
/// out the town under it; a tap opens its book.
struct CompilersMap: View {
    let land: [WorldLand.DegreeRing]
    let accent: Color
    var open: ((String) -> Void)? = nil

    @State private var finger: String?

    /// The window onto the Earth, in degrees: Cairo on the left, Delhi on the right.
    static let west = 28.5, east = 80.0, north = 44.5, south = 19.0
    /// Longitude squeezed by the cosine of the middle latitude, so the lands keep their shape.
    static var squeeze: Double { cos((north + south) / 2 * .pi / 180) }
    static var aspect: CGFloat { CGFloat((north - south) / ((east - west) * squeeze)) }

    static func project(latitude: Double, longitude: Double, width: CGFloat) -> CGPoint {
        let scale = width / CGFloat((east - west) * squeeze)
        return CGPoint(x: CGFloat((longitude - west) * squeeze) * scale, y: CGFloat(north - latitude) * scale)
    }

    var body: some View {
        GeometryReader { geometry in
            map(width: geometry.size.width)
        }
        .aspectRatio(1 / Self.aspect, contentMode: .fit)
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Where the compilers came from"))
        .accessibilityValue(CompilerPlace.all.map(\.town).formatted(.list(type: .and)))
    }

    private func point(_ place: CompilerPlace, width: CGFloat) -> CGPoint {
        Self.project(latitude: place.latitude, longitude: place.longitude, width: width)
    }

    private func map(width: CGFloat) -> some View {
        let shown = CompilerPlace.all.first { $0.id == finger }
        return ZStack(alignment: .topLeading) {
            CompilersMapInk(land: land, accent: accent, width: width)
                .equatable()

            if let shown {
                let at = point(shown, width: width)
                Circle()
                    .strokeBorder(Color.primary, lineWidth: 2)
                    .frame(width: 17, height: 17)
                    .position(at)
            }

            DataScrubSurface(
                track: { location in
                    let found = location.flatMap { place(near: $0, width: width)?.id }
                    DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                    finger = found
                },
                tap: open.map { open -> (CGPoint) -> Void in
                    { location in
                        guard let place = place(near: location, width: width), let book = place.books.first else { return }
                        Settings.shared.hapticFeedback()
                        open(book)
                    }
                }
            )

            if let shown {
                let at = point(shown, width: width)
                DataCalloutPlacement(x: at.x, top: at.y - 10, ceiling: 0) {
                    DataCalloutView(callout: callout(shown))
                        .calloutDirection()
                }
                .allowsHitTesting(false)
            }
        }
    }

    private func place(near location: CGPoint, width: CGFloat) -> CompilerPlace? {
        let scored = CompilerPlace.all.map { place -> (CompilerPlace, CGFloat) in
            let at = point(place, width: width)
            return (place, hypot(at.x - location.x, at.y - location.y))
        }
        guard let best = scored.min(by: { $0.1 < $1.1 }), best.1 < 28 else { return nil }
        return best.0
    }

    private func callout(_ place: CompilerPlace) -> DataCallout {
        let books = place.books.compactMap { slug in HadithCatalogBook.all.first { $0.slug == slug } }
        var lines: [DataCallout.Line] = []
        var authors: [String] = []
        for book in books where !authors.contains(book.displayAuthor) { authors.append(book.displayAuthor) }
        lines += authors.map { DataCallout.Line(value: $0) }
        lines += books.map { DataCallout.Line(value: $0.displayTitle, color: accent) }
        if place.id == CompilerPlace.madinah.id {
            lines.append(DataCallout.Line(value: String(localized: "The city of the Prophet ﷺ")))
        } else {
            let kilometres = (place.kilometres(to: CompilerPlace.madinah) / 10).rounded() * 10
            let distance = Measurement(value: kilometres, unit: UnitLength.kilometers)
                .formatted(.measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(0))))
            lines.append(DataCallout.Line(value: String(localized: "\(distance) from Madinah")))
        }
        return DataCallout(place.town, lines: lines)
    }
}

/// The map's ink, drawn once for a width: the land, the parallels and meridians every ten degrees, the
/// arcs from Madinah, the Kaaba and the towns with their names.
private struct CompilersMapInk: View, Equatable {
    let land: [WorldLand.DegreeRing]
    let accent: Color
    let width: CGFloat

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.width == rhs.width && lhs.accent == rhs.accent && lhs.land.count == rhs.land.count
    }

    var body: some View {
        Canvas { context, size in
            let project = { (latitude: Double, longitude: Double) in
                CompilersMap.project(latitude: latitude, longitude: longitude, width: size.width)
            }
            // The meridians and parallels every ten degrees.
            var grid = Path()
            for longitude in stride(from: 30.0, through: 80.0, by: 10) {
                grid.move(to: project(CompilersMap.north, longitude))
                grid.addLine(to: project(CompilersMap.south, longitude))
            }
            for latitude in stride(from: 20.0, through: 40.0, by: 10) {
                grid.move(to: project(latitude, CompilersMap.west))
                grid.addLine(to: project(latitude, CompilersMap.east))
            }
            context.stroke(grid, with: .color(Color.primary.opacity(0.07)), lineWidth: 0.5)

            // The land, its seas inside it (the Caspian) cut out.
            var ground = Path()
            for ring in land {
                guard let first = ring.points.first else { continue }
                ground.move(to: project(Double(first.y), Double(first.x)))
                for point in ring.points.dropFirst() {
                    ground.addLine(to: project(Double(point.y), Double(point.x)))
                }
                ground.closeSubpath()
            }
            context.fill(ground, with: .color(Color.primary.opacity(0.1)), style: FillStyle(eoFill: true))
            context.stroke(ground, with: .color(Color.primary.opacity(0.22)), lineWidth: 0.6)

            // An arc from Madinah to each town, bowed to the north.
            let home = project(CompilerPlace.madinah.latitude, CompilerPlace.madinah.longitude)
            var arcs = Path()
            for place in CompilerPlace.all.dropFirst() {
                let end = project(place.latitude, place.longitude)
                let middle = CGPoint(x: (home.x + end.x) / 2, y: (home.y + end.y) / 2)
                // Bowed off the straight line by a seventh of its length, to the left of the way out.
                let dx: CGFloat = end.x - home.x
                let dy: CGFloat = end.y - home.y
                let bow = CGPoint(x: middle.x + dy * 0.14, y: middle.y - dx * 0.14)
                arcs.move(to: home)
                arcs.addQuadCurve(to: end, control: bow)
            }
            context.stroke(arcs, with: .color(accent.opacity(0.45)), style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [2.5, 3]))

            // The Kaaba.
            let kaaba = project(CompilerPlace.makkah.latitude, CompilerPlace.makkah.longitude)
            let block = CGRect(x: kaaba.x - 3.5, y: kaaba.y - 3.5, width: 7, height: 7)
            context.fill(Path(roundedRect: block, cornerRadius: 1), with: .color(.primary))
            context.fill(Path(CGRect(x: block.minX, y: block.minY + 2, width: block.width, height: 1)), with: .color(Color(red: 0.85, green: 0.68, blue: 0.25)))
            let makkah = context.resolve(Text("Makkah").font(.system(size: 9.5, weight: .medium)).foregroundColor(.secondary))
            context.draw(makkah, at: CGPoint(x: kaaba.x + 7, y: kaaba.y), anchor: .leading)

            // The towns, each ringed off the arcs beneath, and their names.
            for place in CompilerPlace.all {
                let at = project(place.latitude, place.longitude)
                let dot = CGRect(x: at.x - 4.5, y: at.y - 4.5, width: 9, height: 9)
                context.drawLayer { layer in
                    layer.blendMode = .destinationOut
                    layer.fill(Path(ellipseIn: dot.insetBy(dx: -1.8, dy: -1.8)), with: .color(.black))
                }
                context.fill(Path(ellipseIn: dot), with: .color(accent))
                let name = context.resolve(Text(place.town).font(.system(size: 10, weight: .semibold)).foregroundColor(.primary))
                switch place.side {
                case .left: context.draw(name, at: CGPoint(x: at.x - 8, y: at.y), anchor: .trailing)
                case .right: context.draw(name, at: CGPoint(x: at.x + 8, y: at.y), anchor: .leading)
                case .above: context.draw(name, at: CGPoint(x: at.x, y: at.y - 7), anchor: .bottom)
                case .below: context.draw(name, at: CGPoint(x: at.x, y: at.y + 7), anchor: .top)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Lanes: a line a book

/// Where the lanes of a lane picture stand: a line for a book's name above its lane, a lane, a gap.
struct HadithLaneMetrics: Equatable {
    var label: CGFloat = 15
    var lane: CGFloat = 11
    var gap: CGFloat = 10

    var row: CGFloat { label + lane + gap }

    func height(rows: Int) -> CGFloat { CGFloat(rows) * row - gap }

    func lane(_ index: Int, width: CGFloat) -> CGRect {
        CGRect(x: 0, y: CGFloat(index) * row + label, width: width, height: lane)
    }

    func row(at y: CGFloat, count: Int) -> Int {
        min(max(Int((y + gap / 2) / row), 0), max(count - 1, 0))
    }
}

/// A lane picture's names: the book's title on the reading side and its figure on the other.
private func drawLaneLabels(_ context: GraphicsContext, titles: [(String, String)], metrics: HadithLaneMetrics, width: CGFloat) {
    let rightToLeft = AppLanguage.isRightToLeft
    for (index, entry) in titles.enumerated() {
        let y = CGFloat(index) * metrics.row + metrics.label / 2 - 1
        let title = context.resolve(Text(entry.0).font(.system(size: 11, weight: .semibold)).foregroundColor(.primary))
        let figure = context.resolve(Text(entry.1).font(.system(size: 10)).monospacedDigit().foregroundColor(.secondary))
        context.draw(title, at: CGPoint(x: rightToLeft ? width : 0, y: y), anchor: rightToLeft ? .trailing : .leading)
        context.draw(figure, at: CGPoint(x: rightToLeft ? 0 : width, y: y), anchor: rightToLeft ? .leading : .trailing)
    }
}

/// The chapter run at a place along a book, by the runs' starts.
private func chapterIndex(at position: Int, in chapters: [HadithNumbers.ChapterRun]) -> Int? {
    guard !chapters.isEmpty else { return nil }
    var low = 0, high = chapters.count - 1, found = 0
    while low <= high {
        let middle = (low + high) / 2
        if chapters[middle].start <= position {
            found = middle
            low = middle + 1
        } else {
            high = middle - 1
        }
    }
    return found
}

/// Where a finger stands in a lane picture: the book, and the chapter or the mark under it.
private struct LaneSpot: Hashable {
    let book: Int
    let item: Int
}

// MARK: - Inside the books

/// Each book as one lane cut into its chapters in their order, each as long as its hadiths. A finger
/// reads out the chapter under it; a tap opens it.
struct BookChapterRibbons: View {
    let books: [HadithNumbers.ShelfBook]
    let accent: Color
    var open: ((String, Int, Int?) -> Void)? = nil

    @State private var finger: LaneSpot?
    private let metrics = HadithLaneMetrics()

    var body: some View {
        GeometryReader { geometry in
            ribbons(width: geometry.size.width)
        }
        .frame(height: max(metrics.height(rows: books.count), 1))
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Inside the books"))
        .accessibilityValue(books.map { "\($0.book.displayTitle), " + String(localized: "\($0.chapters.count) chapters") }.joined(separator: "; "))
    }

    private func ribbons(width: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            BookChapterRibbonsInk(books: books, accent: accent, metrics: metrics, width: width)
                .equatable()

            if let finger, let rect = segment(finger, width: width) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(Color.primary)
                    .frame(width: max(rect.width, 2) + 2, height: rect.height + 4)
                    .position(x: rect.midX, y: rect.midY)
            }

            DataScrubSurface(
                track: { location in
                    let found = location.flatMap { spot(at: $0, width: width) }
                    DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                    finger = found
                },
                tap: open.map { open -> (CGPoint) -> Void in
                    { location in
                        guard let spot = spot(at: location, width: width) else { return }
                        let book = books[spot.book]
                        Settings.shared.hapticFeedback()
                        open(book.id, book.chapters[spot.item].id, nil)
                    }
                }
            )

            if let finger, let rect = segment(finger, width: width) {
                DataCalloutPlacement(x: rect.midX, top: rect.minY - metrics.label, ceiling: 0) {
                    DataCalloutView(callout: callout(finger))
                        .calloutDirection()
                }
                .allowsHitTesting(false)
            }
        }
    }

    private func spot(at location: CGPoint, width: CGFloat) -> LaneSpot? {
        let row = metrics.row(at: location.y - metrics.label / 2, count: books.count)
        guard books.indices.contains(row), width > 0 else { return nil }
        let book = books[row]
        let total = book.chapters.reduce(0) { $0 + $1.count }
        let position = Int(min(max(location.x / width, 0), 0.9999) * CGFloat(total))
        return chapterIndex(at: position, in: book.chapters).map { LaneSpot(book: row, item: $0) }
    }

    private func segment(_ spot: LaneSpot, width: CGFloat) -> CGRect? {
        guard books.indices.contains(spot.book), books[spot.book].chapters.indices.contains(spot.item) else { return nil }
        let book = books[spot.book]
        let total = CGFloat(max(book.chapters.reduce(0) { $0 + $1.count }, 1))
        let chapter = book.chapters[spot.item]
        let lane = metrics.lane(spot.book, width: width)
        return CGRect(x: CGFloat(chapter.start) / total * width, y: lane.minY,
                      width: CGFloat(chapter.count) / total * width, height: lane.height)
    }

    private func callout(_ spot: LaneSpot) -> DataCallout {
        let book = books[spot.book]
        let chapter = book.chapters[spot.item]
        return DataCallout(chapter.title, lines: [
            DataCallout.Line(value: HadithShare.adding(to: String(localized: "\(chapter.count) hadiths"), chapter.count, of: book.hadiths), color: accent),
            DataCallout.Line(value: book.book.displayTitle)
        ])
    }
}

private struct BookChapterRibbonsInk: View, Equatable {
    let books: [HadithNumbers.ShelfBook]
    let accent: Color
    let metrics: HadithLaneMetrics
    let width: CGFloat

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.width == rhs.width && lhs.accent == rhs.accent && lhs.metrics == rhs.metrics && lhs.books.map(\.id) == rhs.books.map(\.id)
    }

    var body: some View {
        Canvas { context, size in
            drawLaneLabels(context, titles: books.map { ($0.book.displayTitle, String(localized: "\($0.chapters.count) chapters")) },
                           metrics: metrics, width: size.width)
            var full = Path(), pale = Path()
            for (index, book) in books.enumerated() {
                let lane = metrics.lane(index, width: size.width)
                let total = CGFloat(max(book.chapters.reduce(0) { $0 + $1.count }, 1))
                for (place, chapter) in book.chapters.enumerated() {
                    let x = CGFloat(chapter.start) / total * size.width
                    let length = CGFloat(chapter.count) / total * size.width
                    let cut: CGFloat = length > 2.5 ? 0.7 : 0
                    let rect = CGRect(x: x, y: lane.minY, width: max(length - cut, 0.4), height: lane.height)
                    if place.isMultiple(of: 2) { full.addRect(rect) } else { pale.addRect(rect) }
                }
            }
            context.fill(full, with: .color(accent))
            context.fill(pale, with: .color(accent.opacity(0.45)))
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Agreed upon, and qudsi

/// The books that mark agreed-upon or qudsi hadiths, a lane each in the book's order. Agreed upon:
/// the lane shaded by how much of each stretch of the book al-Bukhari and Muslim share. Qudsi: a
/// star for every qudsi hadith, where it stands in its book. A finger reads out the chapter (agreed
/// upon) or the hadith (qudsi) under it; a tap opens it.
struct HadithMarkLanes: View {
    enum Kind { case agreed, qudsi }

    let books: [HadithNumbers.ShelfBook]
    let kind: Kind
    let accent: Color
    /// A book, a chapter id, and the hadith (its idInBook) to land on.
    var open: ((String, Int, Int?) -> Void)? = nil

    @State private var finger: LaneSpot?
    private let metrics = HadithLaneMetrics(label: 15, lane: 13, gap: 10)

    var body: some View {
        GeometryReader { geometry in
            lanes(width: geometry.size.width)
        }
        .frame(height: max(metrics.height(rows: books.count), 1))
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(kind == .agreed ? String(localized: "Agreed upon") : String(localized: "Hadith Qudsi"))
        .accessibilityValue(books.map { "\($0.book.displayTitle), \(figure($0))" }.joined(separator: "; "))
    }

    private func figure(_ book: HadithNumbers.ShelfBook) -> String {
        kind == .agreed
            ? HadithShare.adding(to: String(localized: "\(book.agreed) of \(book.hadiths)"), book.agreed, of: book.hadiths)
            : book.qudsi.count.formatted()
    }

    private func lanes(width: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            HadithMarkLanesInk(books: books, kind: kind, accent: accent, metrics: metrics, width: width,
                               titles: books.map { ($0.book.displayTitle, figure($0)) })
                .equatable()

            if let finger, let mark = marker(finger, width: width) {
                switch kind {
                case .agreed:
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .strokeBorder(Color.primary, lineWidth: 1.5)
                        .frame(width: max(mark.width, 3) + 3, height: mark.height + 5)
                        .position(x: mark.midX, y: mark.midY)
                case .qudsi:
                    Circle()
                        .strokeBorder(Color.primary, lineWidth: 1.5)
                        .frame(width: 15, height: 15)
                        .position(x: mark.midX, y: mark.midY)
                }
            }

            DataScrubSurface(
                track: { location in
                    let found = location.flatMap { spot(at: $0, width: width) }
                    DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                    finger = found
                },
                tap: open.map { open -> (CGPoint) -> Void in
                    { location in
                        guard let spot = spot(at: location, width: width) else { return }
                        let book = books[spot.book]
                        Settings.shared.hapticFeedback()
                        switch kind {
                        case .agreed:
                            open(book.id, book.chapters[spot.item].id, nil)
                        case .qudsi:
                            let mark = book.qudsi[spot.item]
                            open(book.id, book.chapters[mark.chapter].id, mark.idInBook)
                        }
                    }
                }
            )

            if let finger, let mark = marker(finger, width: width) {
                DataCalloutPlacement(x: mark.midX, top: mark.minY - metrics.label, ceiling: 0) {
                    DataCalloutView(callout: callout(finger))
                        .calloutDirection()
                }
                .allowsHitTesting(false)
            }
        }
    }

    private func total(_ book: HadithNumbers.ShelfBook) -> CGFloat {
        CGFloat(max(book.chapters.reduce(0) { $0 + $1.count }, 1))
    }

    private func spot(at location: CGPoint, width: CGFloat) -> LaneSpot? {
        let row = metrics.row(at: location.y - metrics.label / 2, count: books.count)
        guard books.indices.contains(row), width > 0 else { return nil }
        let book = books[row]
        switch kind {
        case .agreed:
            let position = Int(min(max(location.x / width, 0), 0.9999) * total(book))
            return chapterIndex(at: position, in: book.chapters).map { LaneSpot(book: row, item: $0) }
        case .qudsi:
            let scale = width / total(book)
            guard let nearest = book.qudsi.indices.min(by: {
                abs((CGFloat(book.qudsi[$0].position) + 0.5) * scale - location.x)
                    < abs((CGFloat(book.qudsi[$1].position) + 0.5) * scale - location.x)
            }) else { return nil }
            let x = (CGFloat(book.qudsi[nearest].position) + 0.5) * scale
            return abs(x - location.x) < 18 ? LaneSpot(book: row, item: nearest) : nil
        }
    }

    private func marker(_ spot: LaneSpot, width: CGFloat) -> CGRect? {
        guard books.indices.contains(spot.book) else { return nil }
        let book = books[spot.book]
        let lane = metrics.lane(spot.book, width: width)
        let scale = width / total(book)
        switch kind {
        case .agreed:
            guard book.chapters.indices.contains(spot.item) else { return nil }
            let chapter = book.chapters[spot.item]
            return CGRect(x: CGFloat(chapter.start) * scale, y: lane.minY, width: CGFloat(chapter.count) * scale, height: lane.height)
        case .qudsi:
            guard book.qudsi.indices.contains(spot.item) else { return nil }
            let x = (CGFloat(book.qudsi[spot.item].position) + 0.5) * scale
            return CGRect(x: x - 5, y: lane.minY, width: 10, height: lane.height)
        }
    }

    private func callout(_ spot: LaneSpot) -> DataCallout {
        let book = books[spot.book]
        switch kind {
        case .agreed:
            let chapter = book.chapters[spot.item]
            return DataCallout(chapter.title, lines: [
                DataCallout.Line(value: HadithShare.adding(to: String(localized: "\(chapter.agreed) of \(chapter.count) agreed upon"),
                                                           chapter.agreed, of: chapter.count), color: accent),
                DataCallout.Line(value: book.book.displayTitle)
            ])
        case .qudsi:
            let mark = book.qudsi[spot.item]
            return DataCallout(book.book.displayReference(mark.number), lines: [
                DataCallout.Line(value: book.chapters[mark.chapter].title)
            ])
        }
    }
}

/// A four-pointed star, its sides drawn in.
func hadithSparkle(center: CGPoint, radius: CGFloat) -> Path {
    var path = Path()
    let waist = radius * 0.28
    path.move(to: CGPoint(x: center.x, y: center.y - radius))
    path.addQuadCurve(to: CGPoint(x: center.x + radius, y: center.y), control: CGPoint(x: center.x + waist, y: center.y - waist))
    path.addQuadCurve(to: CGPoint(x: center.x, y: center.y + radius), control: CGPoint(x: center.x + waist, y: center.y + waist))
    path.addQuadCurve(to: CGPoint(x: center.x - radius, y: center.y), control: CGPoint(x: center.x - waist, y: center.y + waist))
    path.addQuadCurve(to: CGPoint(x: center.x, y: center.y - radius), control: CGPoint(x: center.x - waist, y: center.y - waist))
    path.closeSubpath()
    return path
}

private struct HadithMarkLanesInk: View, Equatable {
    let books: [HadithNumbers.ShelfBook]
    let kind: HadithMarkLanes.Kind
    let accent: Color
    let metrics: HadithLaneMetrics
    let width: CGFloat
    let titles: [(String, String)]

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.width == rhs.width && lhs.accent == rhs.accent && lhs.kind == rhs.kind && lhs.books.map(\.id) == rhs.books.map(\.id)
    }

    var body: some View {
        Canvas { context, size in
            drawLaneLabels(context, titles: titles, metrics: metrics, width: size.width)
            for (index, book) in books.enumerated() {
                let lane = metrics.lane(index, width: size.width)
                let total = CGFloat(max(book.chapters.reduce(0) { $0 + $1.count }, 1))
                switch kind {
                case .agreed: drawAgreed(book, lane: lane, total: total, context: context)
                case .qudsi: drawQudsi(book, lane: lane, total: total, context: context)
                }
            }
        }
        .accessibilityHidden(true)
    }

    /// The book's lane in grey, then two-point columns in the accent, as strong as the share of the
    /// hadiths there that are agreed upon (five steps, one path each).
    private func drawAgreed(_ book: HadithNumbers.ShelfBook, lane: CGRect, total: CGFloat, context: GraphicsContext) {
        context.fill(Path(roundedRect: lane, cornerRadius: 2), with: .color(madaniInk.opacity(0.4)))
        let columns = max(Int(lane.width / 2), 1)
        var steps = Array(repeating: Path(), count: 5)
        var next = 0
        let positions = book.agreedPositions
        for column in 0..<columns {
            let from = Int(CGFloat(column) / CGFloat(columns) * total)
            let to = max(Int(CGFloat(column + 1) / CGFloat(columns) * total), from + 1)
            var count = 0
            while next < positions.count, positions[next] < to {
                if positions[next] >= from { count += 1 }
                next += 1
            }
            guard count > 0 else { continue }
            let share = Double(count) / Double(to - from)
            let step = min(Int((share * 5).rounded(.up)) - 1, 4)
            steps[max(step, 0)].addRect(CGRect(x: lane.minX + CGFloat(column) * 2, y: lane.minY, width: 2, height: lane.height))
        }
        for (step, path) in steps.enumerated() {
            context.fill(path, with: .color(accent.opacity(0.2 + 0.2 * Double(step))))
        }
    }

    /// A hairline for the book and a star at every qudsi hadith's place along it.
    private func drawQudsi(_ book: HadithNumbers.ShelfBook, lane: CGRect, total: CGFloat, context: GraphicsContext) {
        context.fill(Path(roundedRect: CGRect(x: lane.minX, y: lane.midY - 0.5, width: lane.width, height: 1), cornerRadius: 0.5),
                     with: .color(madaniInk))
        var stars = Path()
        let scale = lane.width / total
        for mark in book.qudsi {
            let x = (CGFloat(mark.position) + 0.5) * scale
            stars.addPath(hadithSparkle(center: CGPoint(x: min(max(x, 4), lane.maxX - 4), y: lane.midY), radius: 5))
        }
        context.fill(stars, with: .color(accent))
    }
}

// MARK: - The kinds, drawn as chains

/// One kind of hadith as a column: a little chain that shows what the kind means, its name in both
/// languages and its count, with a bar against the most common kind.
struct HadithKindColumn: Identifiable {
    enum Figure {
        /// Narrators layer by layer below the Prophet ﷺ; `narrow` is the layer at the narrowest point,
        /// nil where every layer is as wide.
        case narrowest(layers: [Int], narrow: Int?)
        /// A chain from the compiler rising to a rung: 0 the Prophet ﷺ, 1 a Companion, 2 a Successor.
        case reach(Int)
    }

    let id: String
    let title: String
    let arabic: String
    let count: Int
    let meaning: String
    let figure: Figure
    let kind: HadithClass
}

extension HadithKindColumn {
    init(_ name: HadithNarrowness, count: Int) {
        self.init(id: "\(name.rawValue)", title: name.title, arabic: name.arabic, count: count,
                  meaning: name.definition, figure: name.figure, kind: HadithClass(name))
    }

    init(_ kind: HadithAttribution, count: Int) {
        self.init(id: "\(kind.rawValue)", title: kind.title, arabic: kind.arabic, count: count,
                  meaning: kind.meaning, figure: kind.figure, kind: HadithClass(kind))
    }

    /// The rungs of the reach figure, from the top.
    static var rungNames: [String] {
        [String(localized: "The Prophet ﷺ"), String(localized: "A Companion"),
         String(localized: "A Successor"), String(localized: "The compiler")]
    }
}

extension HadithNarrowness {
    /// A little chain as narrow as the name allows, its narrowest layer lit.
    var figure: HadithKindColumn.Figure {
        switch self {
        case .ghareeb: return .narrowest(layers: [2, 1, 3, 4], narrow: 1)
        case .azeez: return .narrowest(layers: [3, 2, 3, 4], narrow: 1)
        case .mashhoor: return .narrowest(layers: [4, 3, 4, 5], narrow: 1)
        case .mutawaatir: return .narrowest(layers: [10, 10, 10, 10], narrow: nil)
        }
    }
}

extension HadithAttribution {
    var figure: HadithKindColumn.Figure { .reach(rawValue - 1) }
}

/// What one kind means, on its own page: its little chain with the words beside it. A kind the chains do
/// not draw (agreed upon, qudsi, the shortest chains) has none.
struct HadithKindLesson: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var typeSize
    let kind: HadithClass

    private static let height: CGFloat = 96

    static func draws(_ kind: HadithClass) -> Bool { kind.attribution != nil || !kind.names.isEmpty }

    var body: some View {
        if let attribution = kind.attribution {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    HadithKindFigure(figure: attribution.figure, accent: appearance.accent)
                        .frame(width: 44, height: Self.height)
                        .accessibilityHidden(true)
                    rungs(ending: attribution.rawValue - 1)
                }
                words
            }
        } else if kind.names.count == 1, let name = kind.names.first {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                                      : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
            layout {
                HadithKindFigure(figure: name.figure, accent: appearance.accent)
                    .frame(width: 124, height: Self.height)
                    .accessibilityHidden(true)
                words
            }
        } else if !kind.names.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 8) {
                    ForEach(kind.names.sorted { $0.rawValue < $1.rawValue }) { name in
                        VStack(spacing: 4) {
                            HadithKindFigure(figure: name.figure, accent: appearance.accent)
                                .frame(height: Self.height)
                            Text(name.title)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                                .insidePicture()
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .accessibilityHidden(true)
                words
            }
        }
    }

    private var words: some View {
        Text(kind.definition)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The names of the rungs beside the chain, the one it stops at in full ink.
    private func rungs(ending end: Int) -> some View {
        let names = HadithKindColumn.rungNames
        return GeometryReader { geometry in
            ForEach(names.indices, id: \.self) { index in
                Text(names[index])
                    .font(.caption.weight(index == end ? .bold : .regular))
                    .foregroundStyle(index == end ? AnyShapeStyle(appearance.accent) : index < end ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.secondary))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(width: geometry.size.width, alignment: .leading)
                    .position(x: geometry.size.width / 2,
                              y: geometry.size.height * HadithKindPicture.rungLevels[min(index, HadithKindPicture.rungLevels.count - 1)])
            }
        }
        .frame(height: Self.height)
        .insidePicture()
        .accessibilityHidden(true)
    }
}

/// The kinds side by side. A finger reads out the kind under it; a tap opens its hadiths. With `rungs`,
/// the names of the reach figure's rungs stand in a column before the first.
struct HadithKindPicture: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var typeSize
    let columns: [HadithKindColumn]
    let accent: Color
    var rungs: [String] = []
    var open: ((HadithClass) -> Void)? = nil

    @State private var finger: Int?
    private let figureHeight: CGFloat = 96
    private let spacing: CGFloat = 8
    /// Where the reach figure's rungs stand, as shares of its height: the Prophet ﷺ, a Companion, a
    /// Successor, the compiler.
    static let rungLevels: [CGFloat] = [0.1, 0.38, 0.66, 0.94]
    private static let rungWidth: CGFloat = 82

    /// The rungs' one size: a little smaller for all of them when that keeps "The Prophet ﷺ" on one line (the
    /// ﷺ fell under it), and their own where a longer language takes two lines anyway.
    private var rungSize: CGFloat {
        // Caption 2 stops growing here at xLarge, as the column has no more room to give.
        let largest = UITraitCollection(preferredContentSizeCategory: typeSize > .large ? .extraLarge : .large)
        let size = UIFont.preferredFont(forTextStyle: .caption2, compatibleWith: largest).pointSize
        let fit = Self.rungWidth / max(DataTextWidth.widest(rungs, size: size) + 1, 1)
        return fit < 1 && fit >= 0.75 ? size * fit : size
    }

    var body: some View {
        HStack(alignment: .top, spacing: spacing) {
            if !rungs.isEmpty {
                let size = rungSize
                ZStack(alignment: .topLeading) {
                    ForEach(rungs.indices, id: \.self) { index in
                        Text(rungs[index])
                            .font(.system(size: size))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.75)
                            .frame(width: Self.rungWidth, alignment: .leading)
                            .position(x: Self.rungWidth / 2, y: figureHeight * Self.rungLevels[min(index, Self.rungLevels.count - 1)])
                    }
                }
                .frame(width: Self.rungWidth, height: figureHeight)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
            }
            GeometryReader { geometry in
                kinds(width: geometry.size.width)
            }
            .frame(height: figureHeight + 76)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(columns.map {
            "\($0.title), " + HadithShare.adding(to: String(localized: "\($0.count) hadiths"), $0.count, of: total)
        }.joined(separator: "; "))
    }

    /// The hadiths of every kind drawn, which each kind's share is of.
    private var total: Int { columns.reduce(0) { $0 + $1.count } }

    /// Each kind's count with its share, where every column has room for its own; otherwise the counts
    /// alone, and the shares in the callout.
    private func figures(slot: CGFloat) -> [String] {
        let shared = columns.map { HadithShare.adding(to: $0.count.formatted(), $0.count, of: total) }
        let size = textStylePointSize(.caption2, at: typeSize)
        return DataTextWidth.widest(shared, size: size, weight: .semibold) <= slot ? shared : columns.map { $0.count.formatted() }
    }

    private func slotWidth(_ width: CGFloat) -> CGFloat {
        (width - spacing * CGFloat(max(columns.count - 1, 0))) / CGFloat(max(columns.count, 1))
    }

    private func kinds(width: CGFloat) -> some View {
        let slot = slotWidth(width)
        let most = max(columns.map(\.count).max() ?? 1, 1)
        let written = figures(slot: slot)
        return ZStack(alignment: .topLeading) {
            if let finger {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.primary.opacity(0.07))
                    .frame(width: slot + 6, height: figureHeight + 80)
                    .position(x: CGFloat(finger) * (slot + spacing) + slot / 2, y: (figureHeight + 76) / 2)
            }
            HStack(alignment: .top, spacing: spacing) {
                ForEach(columns.indices, id: \.self) { index in
                    column(columns[index], figure: written[index], most: most, lit: finger == nil || finger == index)
                        .frame(width: slot)
                }
            }

            DataScrubSurface(
                track: { location in
                    let found = location.map { index(at: $0.x, width: width) }
                    DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                    finger = found
                },
                tap: open.map { open -> (CGPoint) -> Void in
                    { location in
                        Settings.shared.hapticFeedback()
                        open(columns[index(at: location.x, width: width)].kind)
                    }
                }
            )

            if let finger {
                DataCalloutPlacement(x: CGFloat(finger) * (slot + spacing) + slot / 2, top: 0, ceiling: 0) {
                    DataCalloutView(callout: DataCallout(columns[finger].title, lines: [
                        DataCallout.Line(value: columns[finger].meaning),
                        DataCallout.Line(value: HadithShare.adding(to: String(localized: "\(columns[finger].count) hadiths"),
                                                                   columns[finger].count, of: total), color: accent)
                    ]))
                    .calloutDirection()
                }
                .allowsHitTesting(false)
            }
        }
    }

    private func index(at x: CGFloat, width: CGFloat) -> Int {
        let slot = slotWidth(width)
        return min(max(Int((x + spacing / 2) / (slot + spacing)), 0), max(columns.count - 1, 0))
    }

    private func column(_ column: HadithKindColumn, figure: String, most: Int, lit: Bool) -> some View {
        VStack(spacing: 3) {
            HadithKindFigure(figure: column.figure, accent: accent)
                .frame(height: figureHeight)
                .opacity(lit ? 1 : 0.45)
            Text(column.title)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(HadithTashkeel.name(column.arabic))
                .font(appearance.islamArabicFont(base: 15, relativeTo: .caption))
                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                .lineLimit(1)
                .foregroundStyle(.secondary)
            Text(verbatim: figure)
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
                .fixedSize()
                .monospacedDigit()
                .foregroundStyle(.secondary)
            GeometryReader { geometry in
                Capsule()
                    .fill(accent)
                    .frame(width: max(geometry.size.width * CGFloat(column.count) / CGFloat(most), 3), height: 4)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .frame(height: 4)
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }
}

/// One kind's little chain, drawn to the box it is given.
struct HadithKindFigure: View {
    let figure: HadithKindColumn.Figure
    let accent: Color

    var body: some View {
        Canvas { context, size in
            switch figure {
            case let .narrowest(layers, narrow): drawLayers(layers, narrow: narrow, in: size, context: context)
            case let .reach(rung): drawReach(rung, in: size, context: context)
            }
        }
    }

    /// The Prophet ﷺ as a ring at the top, then each layer's narrators as dots, every dot joined to
    /// the layer above it, the narrowest layer in the accent.
    private func drawLayers(_ layers: [Int], narrow: Int?, in size: CGSize, context: GraphicsContext) {
        let top = CGPoint(x: size.width / 2, y: 8)
        let rows = layers.count
        let rowGap = (size.height - 18) / CGFloat(max(rows, 1))
        var previous: [CGPoint] = [top]
        var lines = Path()
        var dots: [(CGPoint, Bool)] = []
        for (row, count) in layers.enumerated() {
            let y = top.y + rowGap * CGFloat(row + 1)
            let spread = min(size.width * 0.82, CGFloat(count - 1) * 13)
            let points = (0..<count).map { index -> CGPoint in
                let x = count == 1 ? size.width / 2 : size.width / 2 - spread / 2 + spread * CGFloat(index) / CGFloat(count - 1)
                return CGPoint(x: x, y: y)
            }
            for point in points {
                for above in previous {
                    lines.move(to: above)
                    lines.addLine(to: point)
                }
            }
            let lit = narrow == nil || narrow == row
            dots += points.map { ($0, lit) }
            previous = points
        }
        context.stroke(lines, with: .color(Color.primary.opacity(0.18)), lineWidth: 0.7)
        context.stroke(Path(ellipseIn: CGRect(x: top.x - 4.5, y: top.y - 4.5, width: 9, height: 9)), with: .color(accent), lineWidth: 2)
        for (point, lit) in dots {
            let radius: CGFloat = lit ? 3.2 : 2.4
            context.fill(Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)),
                         with: .color(lit ? accent : madaniInk))
        }
    }

    /// The rungs as faint lines; a chain rises from the compiler at the foot to the rung its report
    /// ends at, a dot at each rung it passes and a ringed dot where it stops.
    private func drawReach(_ rung: Int, in size: CGSize, context: GraphicsContext) {
        let levels = HadithKindPicture.rungLevels.map { $0 * size.height }
        var guides = Path()
        for y in levels {
            guides.move(to: CGPoint(x: 0, y: y))
            guides.addLine(to: CGPoint(x: size.width, y: y))
        }
        context.stroke(guides, with: .color(Color.primary.opacity(0.1)), style: StrokeStyle(lineWidth: 0.7, dash: [2, 3]))
        let x = size.width / 2
        let end = levels[min(max(rung, 0), levels.count - 1)]
        var chain = Path()
        chain.move(to: CGPoint(x: x, y: levels.last ?? size.height))
        chain.addLine(to: CGPoint(x: x, y: end))
        context.stroke(chain, with: .color(accent.opacity(0.6)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        for (index, y) in levels.enumerated() where index >= rung {
            let stops = index == rung
            let radius: CGFloat = stops ? 5 : 2.8
            let dot = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
            context.fill(Path(ellipseIn: dot), with: .color(stops ? accent : madaniInk))
            if stops {
                context.stroke(Path(ellipseIn: dot.insetBy(dx: -3, dy: -3)), with: .color(accent), lineWidth: 1.2)
            }
        }
    }
}

// MARK: - Every narrator

/// Every narrator the chains name, as a dot in his generation's ring round the Prophet ﷺ at the
/// heart: the Companions nearest, each later generation further out, each dot as big as his
/// narrations, the busiest nearest the inside of his ring. A finger reads out the narrator under it;
/// a tap opens his page.
struct NarratorRings: View {
    struct Seed {
        let index: Int
        let point: CGPoint
        let radius: CGFloat
    }

    let narrators: [HadithNumbers.NarratorDot]
    let accent: Color
    var open: ((Int) -> Void)? = nil

    @State private var finger: Int?
    /// Where every dot stands, kept for the size it was laid out at: a finger on the rings draws this view again at
    /// each narrator it passes, and each time all 13,000 of them were laid out again (2026-12-28).
    @State private var memo = YouMemo()

    private var generations: Int { narrators.map(\.generation).max() ?? 1 }

    static func shade(_ generation: Int) -> Double {
        max(1 - Double(generation - 1) * 0.13, 0.32)
    }

    /// The ring of a generation, inside and outside radius.
    private func band(_ generation: Int, core: CGFloat, outer: CGFloat) -> (CGFloat, CGFloat) {
        let width = (outer - core) / CGFloat(max(generations, 1))
        return (core + width * CGFloat(generation - 1), core + width * CGFloat(generation))
    }

    private func seeds(in size: CGSize) -> (seeds: [Seed], core: CGFloat) {
        let outer = min(size.width, size.height) / 2 - 2
        let core = outer * 0.11
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let golden = Double.pi * (3 - 5.0.squareRoot())
        var seeds: [Seed] = []
        seeds.reserveCapacity(narrators.count)
        let byGeneration = Dictionary(grouping: narrators.indices, by: { narrators[$0].generation })
        for (generation, members) in byGeneration {
            let (inner, outside) = band(generation, core: core, outer: outer)
            let cap = (outside - inner) * 0.5
            let ordered = members.sorted { narrators[$0].narrations > narrators[$1].narrations }
            for (rank, index) in ordered.enumerated() {
                let share = (Double(rank) + 0.5) / Double(ordered.count)
                let reach = CGFloat((Double(inner * inner) + Double(outside * outside - inner * inner) * share).squareRoot())
                let angle = Double(rank) * golden - .pi / 2
                let radius = min(0.75 + 0.085 * CGFloat(Double(narrators[index].narrations).squareRoot()), cap)
                seeds.append(Seed(index: index,
                                  point: CGPoint(x: center.x + reach * CGFloat(cos(angle)), y: center.y + reach * CGFloat(sin(angle))),
                                  radius: radius))
            }
        }
        return (seeds, core)
    }

    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { geometry in
                rings(in: geometry.size)
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 420)
            .frame(maxWidth: .infinity)

            InkLegend {
                ForEach(1...min(max(generations, 1), 3), id: \.self) { generation in
                    InkKey(title: HadithNarratorGeneration.title(generation)) {
                        NarratorRingKey(ring: generation, accent: accent)
                    }
                }
                if generations > 3 {
                    InkKey(title: String(localized: "Later")) {
                        NarratorRingKey(ring: 4, accent: accent)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Every narrator"))
        .accessibilityValue(String(localized: "\(narrators.count) narrators"))
    }

    private func rings(in size: CGSize) -> some View {
        let laid = memo("\(size.width)x\(size.height) \(narrators.count)") { seeds(in: size) }
        let shown = laid.seeds.first { narrators[$0.index].id == finger }
        return ZStack(alignment: .topLeading) {
            NarratorRingsInk(seeds: laid.seeds, narrators: narrators, generations: generations, core: laid.core,
                             accent: accent, size: size)
                .equatable()

            if let shown {
                Circle()
                    .strokeBorder(Color.primary, lineWidth: 2)
                    .frame(width: shown.radius * 2 + 8, height: shown.radius * 2 + 8)
                    .position(shown.point)
            }

            DataScrubSurface(
                track: { location in
                    let found = location.flatMap { nearest(to: $0, in: laid.seeds) }.map { narrators[$0.index].id }
                    DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                    finger = found
                },
                tap: open.map { open -> (CGPoint) -> Void in
                    { location in
                        guard let seed = nearest(to: location, in: laid.seeds) else { return }
                        Settings.shared.hapticFeedback()
                        open(narrators[seed.index].id)
                    }
                }
            )

            if let shown {
                DataCalloutPlacement(x: shown.point.x, top: shown.point.y - shown.radius - 4, ceiling: 0) {
                    DataCalloutView(callout: callout(narrators[shown.index]))
                        .calloutDirection()
                }
                .allowsHitTesting(false)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    /// The narrator under the finger: the nearest whose dot it touches, or the nearest within reach.
    private func nearest(to point: CGPoint, in seeds: [Seed]) -> Seed? {
        var best: Seed?
        var bestScore = CGFloat.greatestFiniteMagnitude
        for seed in seeds {
            let distance = hypot(seed.point.x - point.x, seed.point.y - point.y)
            let score = distance - seed.radius
            if score < bestScore {
                bestScore = score
                best = seed
            }
        }
        return bestScore < 12 ? best : nil
    }

    private func callout(_ narrator: HadithNumbers.NarratorDot) -> DataCallout {
        DataCallout(narrator.displayName, lines: [
            DataCallout.Line(value: String(localized: "\(narrator.narrations) narrations"), color: accent.opacity(Self.shade(narrator.generation))),
            DataCallout.Line(value: HadithNarratorGeneration.title(narrator.generation))
        ])
    }
}

/// The key of one generation: the rings in small, its own drawn solid. The generations differ by place,
/// from the heart outward, so the key shows the place; their shades of one colour are too close to name.
private struct NarratorRingKey: View {
    /// 1 to 3, and 4 for every ring beyond them.
    let ring: Int
    let accent: Color

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let step = (min(size.width, size.height) / 2 - 1) / 4
            for index in 1...4 {
                let radius = step * CGFloat(index) - (index == ring ? step * 0.25 : 0)
                let circle = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                if index == ring, ring == 1 {
                    context.fill(circle, with: .color(accent))
                } else {
                    context.stroke(circle, with: .color(index == ring ? accent : Color.primary.opacity(0.28)),
                                   lineWidth: index == ring ? 2.2 : 0.8)
                }
            }
        }
        .frame(width: 18, height: 18)
    }
}

private struct NarratorRingsInk: View, Equatable {
    let seeds: [NarratorRings.Seed]
    let narrators: [HadithNumbers.NarratorDot]
    let generations: Int
    let core: CGFloat
    let accent: Color
    let size: CGSize

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.size == rhs.size && lhs.accent == rhs.accent && lhs.seeds.count == rhs.seeds.count
    }

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outer = min(size.width, size.height) / 2 - 2
            let width = (outer - core) / CGFloat(max(generations, 1))
            var guides = Path()
            for step in 0...generations {
                let radius = core + width * CGFloat(step)
                guides.addEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
            }
            context.stroke(guides, with: .color(Color.primary.opacity(0.1)), style: StrokeStyle(lineWidth: 0.6, dash: [2, 3]))

            // One path a generation, the small dots before the large so the large stay whole.
            var paths: [Int: Path] = [:]
            for seed in seeds.sorted(by: { $0.radius < $1.radius }) {
                let generation = narrators[seed.index].generation
                let rect = CGRect(x: seed.point.x - seed.radius, y: seed.point.y - seed.radius, width: seed.radius * 2, height: seed.radius * 2)
                paths[generation, default: Path()].addEllipse(in: rect)
            }
            for generation in paths.keys.sorted(by: >) {
                context.fill(paths[generation] ?? Path(), with: .color(accent.opacity(NarratorRings.shade(generation))))
            }

            // The heart: the Prophet ﷺ.
            let heart = CGRect(x: center.x - core * 0.86, y: center.y - core * 0.86, width: core * 1.72, height: core * 1.72)
            context.fill(Path(ellipseIn: heart), with: .color(accent.opacity(0.16)))
            context.stroke(Path(ellipseIn: heart), with: .color(accent), lineWidth: 1.2)
            let salutation = context.resolve(Text(verbatim: "ﷺ").font(.system(size: core * 1.05, weight: .semibold)).foregroundColor(accent))
            context.draw(salutation, at: center, anchor: .center)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - The Companions

/// The Companions who narrated most as bubbles, each as large in area as his or her narrations, packed
/// round the largest. A bubble wide enough carries the name, on up to three lines. A finger reads out the bubble under it; a
/// tap opens the narrator's page.
struct CompanionBubbles: View {
    let bubbles: [HadithNumbers.Bubble]
    let aspect: CGFloat
    let accent: Color
    var open: ((Int) -> Void)? = nil

    @State private var finger: Int?

    var body: some View {
        GeometryReader { geometry in
            field(width: geometry.size.width)
        }
        .aspectRatio(1 / max(aspect, 0.3), contentMode: .fit)
        .frame(maxWidth: 460)
        .frame(maxWidth: .infinity)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "The Companions who narrated most"))
        .accessibilityValue(bubbles.prefix(5).map { "\($0.narrator.displayName), \(String(localized: "\($0.narrator.narrations) narrations"))" }.joined(separator: "; "))
    }

    private func field(width: CGFloat) -> some View {
        let shown = bubbles.first { $0.id == finger }
        return ZStack(alignment: .topLeading) {
            CompanionBubblesInk(bubbles: bubbles, accent: accent, width: width)
                .equatable()

            if let shown {
                Circle()
                    .strokeBorder(Color.primary, lineWidth: 2)
                    .frame(width: shown.radius * width * 2 + 6, height: shown.radius * width * 2 + 6)
                    .position(x: shown.center.x * width, y: shown.center.y * width)
            }

            DataScrubSurface(
                track: { location in
                    let found = location.flatMap { bubble(at: $0, width: width)?.id }
                    DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                    finger = found
                },
                tap: open.map { open -> (CGPoint) -> Void in
                    { location in
                        guard let bubble = bubble(at: location, width: width) else { return }
                        Settings.shared.hapticFeedback()
                        open(bubble.id)
                    }
                }
            )

            if let shown {
                DataCalloutPlacement(x: shown.center.x * width, top: (shown.center.y - shown.radius) * width - 4, ceiling: 0) {
                    DataCalloutView(callout: DataCallout(shown.narrator.displayName, lines: [
                        DataCallout.Line(value: String(localized: "\(shown.narrator.narrations) narrations"), color: accent),
                        DataCallout.Line(value: String(localized: "\(shown.narrator.fromProphet) from the Prophet ﷺ"))
                    ]))
                    .calloutDirection()
                }
                .allowsHitTesting(false)
            }
        }
    }

    private func bubble(at location: CGPoint, width: CGFloat) -> HadithNumbers.Bubble? {
        let point = CGPoint(x: location.x / max(width, 1), y: location.y / max(width, 1))
        return bubbles.min {
            hypot($0.center.x - point.x, $0.center.y - point.y) - $0.radius < hypot($1.center.x - point.x, $1.center.y - point.y) - $1.radius
        }.flatMap { hypot($0.center.x - point.x, $0.center.y - point.y) - $0.radius < 10 / max(width, 1) ? $0 : nil }
    }
}

private struct CompanionBubblesInk: View, Equatable {
    let bubbles: [HadithNumbers.Bubble]
    let accent: Color
    let width: CGFloat

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.width == rhs.width && lhs.accent == rhs.accent && lhs.bubbles.map(\.id) == rhs.bubbles.map(\.id)
    }

    var body: some View {
        Canvas { context, size in
            let most = Double(bubbles.map(\.narrator.narrations).max() ?? 1)
            for bubble in bubbles {
                let center = CGPoint(x: bubble.center.x * size.width, y: bubble.center.y * size.width)
                let radius = bubble.radius * size.width
                let disc = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
                let share = Double(bubble.narrator.narrations) / max(most, 1)
                context.fill(Path(ellipseIn: disc), with: .color(accent.opacity(0.14 + 0.32 * share.squareRoot())))
                context.stroke(Path(ellipseIn: disc.insetBy(dx: 0.6, dy: 0.6)), with: .color(accent), lineWidth: 1.2)

                // The name as large as it goes: on one line, else broken between its words on two or
                // three, each line held to the circle's width at its own height.
                let showsCount = radius >= 24
                for size in stride(from: min(max(radius * 0.34, Self.smallestName), 14), through: Self.smallestName, by: -0.5) {
                    guard let lines = lines(of: bubble.narrator.displayName, count: showsCount ? bubble.narrator.narrations : nil,
                                            size: size, radius: radius, in: context) else { continue }
                    for line in lines { context.draw(line.text, at: CGPoint(x: center.x, y: center.y + line.offset), anchor: .center) }
                    break
                }
            }
        }
        .accessibilityHidden(true)
    }

    private static let smallestName: CGFloat = 9

    private struct Line {
        let text: GraphicsContext.ResolvedText
        /// Its middle, from the bubble's.
        let offset: CGFloat
    }

    /// The name at `size` on the fewest lines that fit the bubble, with the count under it, or nil.
    private func lines(of name: String, count narrations: Int?, size: CGFloat, radius: CGFloat, in context: GraphicsContext) -> [Line]? {
        let words = name.split(separator: " ").map(String.init)
        guard !words.isEmpty else { return nil }
        let height = size * 1.16
        let count = narrations.map {
            context.resolve(Text($0.formatted()).font(.system(size: size * 0.82)).monospacedDigit().foregroundColor(.secondary))
        }
        for rows in 1...min(3, words.count) {
            let total = rows + (count == nil ? 0 : 1)
            let offsets = (0..<total).map { (CGFloat($0) - CGFloat(total - 1) / 2) * height }
            /// The circle's width at a line's outer edge, a little in from the rim.
            func room(_ offset: CGFloat) -> CGFloat {
                let edge = abs(offset) + height * 0.42
                return edge < radius ? 2 * (radius * radius - edge * edge).squareRoot() * 0.94 : 0
            }
            var found: [Line] = []
            var next = 0
            for row in 0..<rows {
                // As many words as the line takes, leaving one at least for each line after it.
                var taken: GraphicsContext.ResolvedText?
                var end = next
                for last in next..<(words.count - (rows - row - 1)) {
                    let text = context.resolve(Text(words[next...last].joined(separator: " "))
                        .font(.system(size: size, weight: .semibold)).foregroundColor(.primary))
                    guard text.measure(in: CGSize(width: 1000, height: 100)).width <= room(offsets[row]) else { break }
                    taken = text
                    end = last + 1
                }
                guard let taken else { break }
                found.append(Line(text: taken, offset: offsets[row]))
                next = end
            }
            guard found.count == rows, next == words.count else { continue }
            if let count {
                guard count.measure(in: CGSize(width: 1000, height: 100)).width <= room(offsets[rows]) else { continue }
                found.append(Line(text: count, offset: offsets[rows]))
            }
            return found
        }
        return nil
    }
}

#endif
