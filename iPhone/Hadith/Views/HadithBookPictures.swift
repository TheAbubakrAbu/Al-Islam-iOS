#if os(iOS)
import SwiftUI

// The pictures of the books (Abu, 2026-12-15: "Go go go more in Hadith"): a book as a skyline, a tower
// for every hadith as tall as its words; nine books on a circle, joined by the hadiths they share; how
// each book's hadiths are graded; the longest stories of the two Sahihs; and each book's own Stats
// page, opened from its card. The lengths, the grades and the shares are `HadithPictureData`'s; the rest
// is counted from the packs the pages behind them read.

private extension View {
    func calloutDirection() -> some View {
        environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
    }
}

// MARK: - A book as a skyline

/// How long each hadith of a book is: the book from its first hadith to its last, a tower for each as
/// tall as the words of its text after the chain, its chapters in two shades by turns. Where a book has
/// more hadiths than the picture has room for, a tower is the longest of those that stand there. A
/// finger reads out the tower under it; a tap opens its hadith.
struct HadithSkyline: View {
    struct Tower {
        /// The hadith's row in its book.
        let row: Int
        let words: Int
        /// Its chapter, by index into the book's runs.
        let chapter: Int
    }

    let book: HadithNumbers.ShelfBook
    /// Each hadith's words, by row.
    let words: [UInt16]
    /// A hadith's number as a reader cites it, by row.
    let number: (Int) -> String
    let accent: Color
    let open: (Tower) -> Void

    /// Where the scale's figures stand, beside the towers.
    static let gutter: CGFloat = 36
    static let height: CGFloat = 170

    var body: some View {
        GeometryReader { geometry in
            let towers = towers(width: geometry.size.width - Self.gutter)
            SkylineField(book: book, towers: towers, tallest: max(towers.map(\.words).max() ?? 1, 1), number: number,
                         accent: accent, size: geometry.size, open: open)
        }
        .frame(height: Self.height)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "How long each hadith is"))
        .accessibilityValue(String(localized: "\(book.hadiths) hadiths"))
    }

    private func towers(width: CGFloat) -> [Tower] {
        let total = book.chapters.reduce(0) { $0 + $1.count }
        guard total > 0, width >= 2.4 else { return [] }
        let columns = min(total, Int(width / 2.4))
        var found = [Tower?](repeating: nil, count: columns)
        for (index, chapter) in book.chapters.enumerated() {
            for offset in 0..<chapter.count {
                let row = chapter.firstRow + offset
                guard words.indices.contains(row) else { continue }
                let column = (chapter.start + offset) * columns / total
                if found[column].map({ Int(words[row]) > $0.words }) ?? true {
                    found[column] = Tower(row: row, words: Int(words[row]), chapter: index)
                }
            }
        }
        return found.compactMap { $0 }
    }
}

private struct SkylineField: View {
    let book: HadithNumbers.ShelfBook
    let towers: [HadithSkyline.Tower]
    let tallest: Int
    let number: (Int) -> String
    let accent: Color
    let size: CGSize
    let open: (HadithSkyline.Tower) -> Void

    @State private var finger: Int?

    private var left: CGFloat { AppLanguage.isRightToLeft ? 0 : HadithSkyline.gutter }
    private var plot: CGRect { CGRect(x: left, y: 0, width: max(size.width - HadithSkyline.gutter, 1), height: size.height) }
    private var step: CGFloat { plot.width / CGFloat(max(towers.count, 1)) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            SkylineInk(slug: book.id, towers: towers, tallest: tallest, accent: accent, plot: plot)
                .equatable()

            if let finger, towers.indices.contains(finger) {
                let tall = SkylineInk.height(towers[finger].words, tallest: tallest, in: plot)
                Rectangle()
                    .fill(Color.primary)
                    .frame(width: max(step, 2.5), height: tall)
                    .position(x: plot.minX + (CGFloat(finger) + 0.5) * step, y: plot.maxY - tall / 2)
            }

            DataScrubSurface(
                track: { location in
                    let found = location.flatMap { tower(at: $0.x) }
                    DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                    finger = found
                },
                tap: { location in
                    guard let found = tower(at: location.x) else { return }
                    Settings.shared.hapticFeedback()
                    open(towers[found])
                }
            )

            if let finger, towers.indices.contains(finger) {
                DataCalloutPlacement(x: plot.minX + (CGFloat(finger) + 0.5) * step, top: 0, ceiling: 0) {
                    DataCalloutView(callout: callout(towers[finger]))
                        .calloutDirection()
                }
                .allowsHitTesting(false)
            }
        }
    }

    private func tower(at x: CGFloat) -> Int? {
        guard !towers.isEmpty else { return nil }
        return min(max(Int((x - plot.minX) / step), 0), towers.count - 1)
    }

    private func callout(_ tower: HadithSkyline.Tower) -> DataCallout {
        DataCallout(book.book.displayReference(number(tower.row)), lines: [
            DataCallout.Line(value: String(localized: "\(tower.words) words"), color: accent),
            DataCallout.Line(value: book.chapters[tower.chapter].title)
        ])
    }
}

private struct SkylineInk: View, Equatable {
    let slug: String
    let towers: [HadithSkyline.Tower]
    let tallest: Int
    let accent: Color
    let plot: CGRect

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.slug == rhs.slug && lhs.plot == rhs.plot && lhs.accent == rhs.accent && lhs.towers.count == rhs.towers.count
    }

    /// The scale rises by the square root, its lines marked, so a book of thirty-word hadiths still shows
    /// beside a story of fifteen hundred.
    static func height(_ words: Int, tallest: Int, in plot: CGRect) -> CGFloat {
        max((plot.height - 12) * CGFloat((Double(words) / Double(max(tallest, 1))).squareRoot()), words > 0 ? 1.5 : 0)
    }

    var body: some View {
        Canvas { context, _ in
            let rightToLeft = AppLanguage.isRightToLeft
            var last: CGFloat = plot.maxY
            for mark in [25, 50, 100, 250, 500, 1000, 2000] where mark <= tallest {
                let y = plot.maxY - Self.height(mark, tallest: tallest, in: plot)
                guard last - y >= 20 else { continue }
                last = y
                var line = Path()
                line.move(to: CGPoint(x: plot.minX, y: y))
                line.addLine(to: CGPoint(x: plot.maxX, y: y))
                context.stroke(line, with: .color(Color.primary.opacity(0.14)), lineWidth: 0.5)
                let figure = context.resolve(Text(mark.formatted()).font(.system(size: 10)).monospacedDigit().foregroundColor(.secondary))
                context.draw(figure, at: CGPoint(x: rightToLeft ? plot.maxX + 6 : plot.minX - 6, y: y), anchor: rightToLeft ? .leading : .trailing)
            }
            let step = plot.width / CGFloat(max(towers.count, 1))
            let gap: CGFloat = step > 4 ? 1 : 0.4
            var full = Path(), pale = Path()
            for (index, tower) in towers.enumerated() {
                let tall = Self.height(tower.words, tallest: tallest, in: plot)
                let rect = CGRect(x: plot.minX + CGFloat(index) * step, y: plot.maxY - tall, width: max(step - gap, 0.8), height: tall)
                if tower.chapter.isMultiple(of: 2) { full.addRect(rect) } else { pale.addRect(rect) }
            }
            context.fill(full, with: .color(accent))
            context.fill(pale, with: .color(accent.opacity(0.5)))
        }
        .accessibilityHidden(true)
    }
}

// MARK: - The books together

/// How many hadiths the nine books share, two by two: the six books, the Muwatta, ad-Darimi and Ahmad.
struct HadithSharing {
    struct Node: Identifiable {
        let book: HadithCatalogBook
        let hadiths: Int
        var id: String { book.slug }
    }

    let nodes: [Node]
    /// How many of the row's hadiths the column's book carries too.
    let counts: [[Int]]

    static let empty = HadithSharing(nodes: [], counts: [])

    static func make(_ shelf: [HadithNumbers.ShelfBook]) -> HadithSharing {
        let nodes = shelf.filter { $0.book.group == .six || $0.book.group == .early }.map { Node(book: $0.book, hadiths: $0.hadiths) }
        let counts = nodes.map { node -> [Int] in
            let shared = HadithPictureData.shared.shared(node.id)
            return nodes.map { shared[$0.id] ?? 0 }
        }
        guard counts.contains(where: { $0.contains { $0 > 0 } }) else { return .empty }
        return HadithSharing(nodes: nodes, counts: counts)
    }

    /// The hadiths two books share, between the one's count and the other's.
    func between(_ first: Int, _ second: Int) -> Double { Double(counts[first][second] + counts[second][first]) / 2 }

    func share(of first: Int, in second: Int) -> Double { Double(counts[first][second]) / Double(max(nodes[first].hadiths, 1)) }
}

/// The nine books round a circle, each as large as its hadiths, joined by bands as wide as the hadiths
/// the two share. A finger on a book lights its bands and reads out how much of it each other book
/// carries; a tap opens it.
struct BooksTogether: View {
    let sharing: HadithSharing
    let accent: Color
    let open: (String) -> Void

    @State private var finger: Int?

    private static let side: CGFloat = 340
    private static let reach: CGFloat = 96

    private func center(in size: CGSize) -> CGPoint { CGPoint(x: size.width / 2, y: size.height / 2) }

    /// How far the books stand from the middle: further on a wide card.
    private static func reach(across width: CGFloat) -> CGFloat { min(reach + max(width - side, 0) / 4, 130) }

    /// The picture grows with its circle, so the names above and below keep their room. Held at 274 at every
    /// width, an iPad cut off the book at the top and the two at the bottom.
    static func height(across width: CGFloat) -> CGFloat { 274 + 2 * (reach(across: width) - reach) }

    static func angle(_ index: Int, of count: Int) -> Double { -.pi / 2 + 2 * .pi * Double(index) / Double(max(count, 1)) }

    static func place(_ index: Int, of count: Int, in size: CGSize) -> CGPoint {
        let turn = angle(index, of: count)
        let reach = Self.reach(across: size.width)
        return CGPoint(x: size.width / 2 + reach * CGFloat(cos(turn)), y: size.height / 2 + reach * CGFloat(sin(turn)))
    }

    var body: some View {
        HeightFromWidth(height: Self.height(across:)) {
            GeometryReader { geometry in
                circle(in: geometry.size)
            }
        }
        .frame(maxWidth: 460)
        .frame(maxWidth: .infinity)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "The hadiths the books share"))
        .accessibilityValue(sharing.nodes.indices.map { index in
            "\(sharing.nodes[index].book.displayTitle): " + lines(index).map { "\($0.label ?? "") \($0.value)" }.joined(separator: ", ")
        }.joined(separator: "; "))
    }

    private func circle(in size: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            BooksTogetherInk(sharing: sharing, accent: accent, lit: finger)

            DataScrubSurface(
                track: { location in
                    let found = location.flatMap { node(at: $0, in: size) }
                    DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                    finger = found
                },
                tap: { location in
                    guard let found = node(at: location, in: size) else { return }
                    Settings.shared.hapticFeedback()
                    open(sharing.nodes[found].id)
                }
            )

            if let finger {
                // In the middle of the circle, where no book's name stands.
                let node = sharing.nodes[finger]
                let at = Self.place(finger, of: sharing.nodes.count, in: size)
                let above = at.y > size.height / 2
                DataCalloutPlacement(x: size.width / 2, top: above ? size.height * 0.56 : size.height * 0.86, ceiling: 0) {
                    DataCalloutView(callout: DataCallout(String(localized: "Of \(node.book.displayTitle), also in"), lines: lines(finger)))
                        .calloutDirection()
                }
                .allowsHitTesting(false)
            }
        }
    }

    /// The four books that carry the most of it.
    private func lines(_ index: Int) -> [DataCallout.Line] {
        sharing.nodes.indices.filter { $0 != index }
            .sorted { sharing.counts[index][$0] > sharing.counts[index][$1] }
            .prefix(4)
            .map { other in
                DataCallout.Line(label: sharing.nodes[other].book.displayTitle,
                                 value: HadithShare.percent(sharing.counts[index][other], of: sharing.nodes[index].hadiths))
            }
    }

    /// The book the finger is towards, from the middle out; none while it is at the very middle.
    private func node(at location: CGPoint, in size: CGSize) -> Int? {
        let middle = center(in: size)
        let dx = location.x - middle.x, dy = location.y - middle.y
        guard hypot(dx, dy) > 24, !sharing.nodes.isEmpty else { return nil }
        return sharing.nodes.indices.min { first, second in
            let one = Self.place(first, of: sharing.nodes.count, in: size), two = Self.place(second, of: sharing.nodes.count, in: size)
            return hypot(one.x - location.x, one.y - location.y) < hypot(two.x - location.x, two.y - location.y)
        }
    }
}

private struct BooksTogetherInk: View {
    let sharing: HadithSharing
    let accent: Color
    let lit: Int?

    var body: some View {
        Canvas { context, size in
            let count = sharing.nodes.count
            guard count > 1 else { return }
            let places = (0..<count).map { BooksTogether.place($0, of: count, in: size) }
            let middle = CGPoint(x: size.width / 2, y: size.height / 2)
            let largest = Double(sharing.nodes.map(\.hadiths).max() ?? 1)
            let radii = sharing.nodes.map { max(CGFloat((Double($0.hadiths) / largest).squareRoot()) * 17, 5) }
            var pairs: [(first: Int, second: Int, shared: Double)] = []
            for first in 0..<count { for second in (first + 1)..<max(count, first + 1) { pairs.append((first, second, sharing.between(first, second))) } }
            let most = pairs.map(\.shared).max() ?? 1

            // The bands, the narrow over the wide, with room cut for the books themselves.
            context.drawLayer { layer in
                for pair in pairs.sorted(by: { $0.shared > $1.shared }) where pair.shared > 0 {
                    var path = Path()
                    path.move(to: places[pair.first])
                    // Drawn in towards the middle, the further apart the two stand the nearer to it.
                    let between = CGPoint(x: (places[pair.first].x + places[pair.second].x) / 2, y: (places[pair.first].y + places[pair.second].y) / 2)
                    path.addQuadCurve(to: places[pair.second], control: CGPoint(x: middle.x + (between.x - middle.x) * 0.3, y: middle.y + (between.y - middle.y) * 0.3))
                    let isLit = lit == nil || lit == pair.first || lit == pair.second
                    let ink = lit == nil ? 0.16 + 0.3 * pair.shared / most : (isLit ? 0.72 : 0.06)
                    layer.stroke(path, with: .color(accent.opacity(ink)),
                                 style: StrokeStyle(lineWidth: max(13 * CGFloat(pair.shared / most), 0.8), lineCap: .round))
                }
                layer.blendMode = .destinationOut
                for index in 0..<count {
                    let ring = radii[index] + 2.5
                    layer.fill(Path(ellipseIn: CGRect(x: places[index].x - ring, y: places[index].y - ring, width: ring * 2, height: ring * 2)), with: .color(.black))
                }
            }

            for index in 0..<count {
                let radius = radii[index]
                let dot = CGRect(x: places[index].x - radius, y: places[index].y - radius, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: dot), with: .color(accent))
                if lit == index { context.stroke(Path(ellipseIn: dot.insetBy(dx: -3, dy: -3)), with: .color(.primary), lineWidth: 2) }

                let turn = BooksTogether.angle(index, of: count)
                let across = CGFloat(cos(turn)), down = CGFloat(sin(turn))
                let edge = CGPoint(x: places[index].x + (radius + 7) * across, y: places[index].y + (radius + 7) * down)
                let room = across > 0.25 ? size.width - edge.x : (across < -0.25 ? edge.x : 120)
                let name = context.resolve(Text(sharing.nodes[index].book.displayTitle)
                    .font(.system(size: 11, weight: .semibold)).foregroundColor(.primary))
                let measured = name.measure(in: CGSize(width: max(room, 40), height: 60))
                let x = across > 0.25 ? edge.x : (across < -0.25 ? edge.x - measured.width : edge.x - measured.width / 2)
                let y = edge.y - measured.height / 2 + measured.height / 2 * down
                context.draw(name, in: CGRect(x: min(max(x, 0), max(size.width - measured.width, 0)), y: y, width: measured.width, height: measured.height))
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - A count and its share

/// A count beside its share of the whole it is part of: "3,481 Sahih (69%)" (Abu, 2026-12-20: "would be cool
/// whenever mentioning numbers to also put percemtage too maybe on the bar itself if it fits else with the
/// popover"). Whole percents, honest at both ends: a part that is there never reads 0%, and one that is not
/// all of it never reads 100%.
enum HadithShare {
    static func percent(_ count: Int, of total: Int) -> String {
        func written(_ whole: Int) -> String {
            (Double(whole) / 100).formatted(.percent.precision(.fractionLength(0)))
        }
        guard count > 0, total > 0 else { return written(0) }
        let whole = Int((Double(count) / Double(total) * 100).rounded())
        let short: String
        if whole < 1 {
            short = "<" + written(1)
        } else if whole >= 100, count < total {
            short = ">" + written(99)
        } else {
            return written(min(whole, 100))
        }
        // The sign and its number stay in that order in a right-to-left interface.
        return AppLanguage.isRightToLeft ? "\u{2066}" + short + "\u{2069}" : short
    }

    /// `text`, which already says the count, with its share after it.
    static func adding(to text: String, _ count: Int, of total: Int) -> String {
        "\(text) (\(percent(count, of: total)))"
    }

    /// "3,481 Sahih (69%)".
    static func graded(_ count: Int, _ category: HadithGradeCategory, of total: Int) -> String {
        adding(to: "\(count.formatted()) \(category.title)", count, of: total)
    }
}

// MARK: - The grades

/// How many of a book's hadiths have each grade, by the grader the reader goes by (`HadithGrader`).
struct HadithBookGrades: Identifiable {
    let book: HadithCatalogBook
    let counts: [(category: HadithGradeCategory, count: Int)]
    let total: Int

    var id: String { book.slug }

    /// Those with a grade of any kind.
    var graded: Int { total - (counts.first { $0.category == HadithGradeCategory.none }?.count ?? 0) }

    /// A book most of whose hadiths have no grade recorded shows no bar: it would be all grey.
    var isWorthDrawing: Bool { total > 0 && graded * 2 >= total }

    static func make(_ book: HadithCatalogBook, hadiths: Int) -> HadithBookGrades? {
        guard let data = HadithPictureData.shared.book(book.slug, rows: hadiths) else { return nil }
        var counts: [Int: Int] = [:]
        for grade in data.grades { counts[Int(grade), default: 0] += 1 }
        return HadithBookGrades(book: book, counts: HadithGradeCategory.allCases.compactMap { category in
            counts[category.rawValue].map { (category, $0) }
        }, total: hadiths)
    }
}

/// A book's hadiths as one bar in the colours of the grades, each part's share of the book written in it
/// where it fits. A finger reads out each part, its count and its share; a tap opens the hadiths it
/// stands for.
struct HadithGradeBar: View {
    let grades: HadithBookGrades
    let open: (HadithGradeCategory) -> Void

    @ScaledMetric(relativeTo: .caption2) private var textSize: CGFloat = 11
    /// Past this a figure would outgrow what a bar is for; the counts beside it carry on growing.
    private var figureSize: CGFloat { min(textSize, 20) }

    var body: some View {
        DataSplitBar(parts: grades.counts.map { entry in
            DataSplitBar.Part(id: "\(entry.category.rawValue)", value: Double(entry.count),
                              color: HadithNarratorCard.color(entry.category),
                              spoken: HadithShare.graded(entry.count, entry.category, of: grades.total))
        }, height: figureSize + 9) { part in
            Int(part.id).flatMap(HadithGradeCategory.init(rawValue:)).map(open)
        }
        .overlay(shares)
    }

    /// The shares, each over its own part of `DataSplitBar`, which lays its parts out by the same rule. A
    /// part its figure does not fit in goes without: never a figure cut short or shrunk.
    private var shares: some View {
        GeometryReader { geometry in
            let room = geometry.size.width - 2 * CGFloat(max(grades.counts.count - 1, 0))
            HStack(spacing: 2) {
                ForEach(grades.counts, id: \.category.rawValue) { entry in
                    let width = max(1, room * CGFloat(entry.count) / CGFloat(max(grades.total, 1)))
                    let share = HadithShare.percent(entry.count, of: grades.total)
                    ZStack {
                        if DataTextWidth.widest([share], size: figureSize, weight: .semibold) + 10 <= width {
                            Text(verbatim: share)
                                .font(.system(size: figureSize, weight: .semibold))
                                .monospacedDigit()
                                .foregroundColor(Self.ink(on: entry.category))
                                .fixedSize()
                        }
                    }
                    .frame(width: width, height: geometry.size.height)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The three grades are drawn deep on a light page and bright on a dark one, so what reads on them is
    /// the page's own colour; the greys are faint on both.
    private static func ink(on category: HadithGradeCategory) -> Color {
        switch category {
        case .sahih, .hasan, .daif: return Color(.systemBackground)
        case .differ, .other, .none: return .primary
        }
    }
}

/// The colours of the grades, named, with how many hadiths have each and their share.
struct HadithGradeLegend: View {
    let counts: [(category: HadithGradeCategory, count: Int)]
    let total: Int

    var body: some View {
        FlowLayout(spacing: 12) {
            ForEach(counts, id: \.category.rawValue) { entry in
                InkKey(title: HadithShare.graded(entry.count, entry.category, of: total)) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(HadithNarratorCard.color(entry.category))
                        .frame(width: 10, height: 10)
                }
            }
        }
        .font(.caption)
        .monospacedDigit()
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
    }
}

/// How every book of the shelf is graded, for the chart on the Hadith tab and on Hadith Stats.
struct HadithShelfGrades: Identifiable {
    /// The same row of a list whoever's grades it holds.
    var id: String { Self.rowID }
    static let rowID = "hadith-shelf-grades"
    /// The books most of whose hadiths have a grade, in the shelf's order.
    let books: [HadithBookGrades]
    /// The others, by title.
    let ungraded: [String]
    let grader: HadithGrader

    /// Those books' hadiths together, by grade.
    let counts: [(category: HadithGradeCategory, count: Int)]
    let total: Int

    /// Kept for the session under the grader they were counted by (`StatsCount`).
    private static let kept = StatsCount<String, HadithShelfGrades>()
    /// The shelf's grades by the grader the reader goes by now, if they have been counted.
    static var ifMade: HadithShelfGrades? { kept.ifMade(HadithGrader.current.rawValue) }
    /// The shelf's grades, counted off the main thread the first time.
    static func counted(priority: TaskPriority = .userInitiated) async -> HadithShelfGrades {
        await kept.counted(HadithGrader.current.rawValue, priority: priority) { make() }
    }

    /// Counted from the grades the app ships, so no book is opened for it. Off the main thread.
    static func make() -> HadithShelfGrades {
        let grader = HadithGrader.current
        let every = HadithCatalogBook.all.compactMap { book in
            HadithPictureData.shared.rowCount(book.slug).flatMap { HadithBookGrades.make(book, hadiths: $0) }
        }
        let books = every.filter(\.isWorthDrawing)
        let counts = HadithGradeCategory.allCases.compactMap { category -> (category: HadithGradeCategory, count: Int)? in
            let count = books.reduce(0) { sum, book in
                sum + (book.counts.first { $0.category == category }?.count ?? 0)
            }
            return count > 0 ? (category, count) : nil
        }
        return HadithShelfGrades(books: books, ungraded: every.filter { !$0.isWorthDrawing }.map(\.book.displayTitle),
                                 grader: grader, counts: counts, total: books.reduce(0) { $0 + $1.total })
    }
}

/// What the charts and lists of grades count by, in a sentence.
extension HadithGrader {
    var countingRule: String {
        self == .all
            ? String(localized: "A grade is the strongest word of each grader's verdict, and where the graders do not agree the hadith counts under Graders differ.")
            : String(localized: "The grades are \(title)'s, and the next grader's where \(title) gave none.")
    }

    /// The setting, for a picker.
    @MainActor
    static var choice: Binding<HadithGrader> {
        Binding(get: { current }, set: { Settings.shared.hadithGrader = $0.rawValue })
    }
}

/// The graders to choose from, for a picker over `HadithGrader`.
struct HadithGraderOptions: View {
    var body: some View {
        ForEach(HadithGrader.allCases) { grader in
            Text(verbatim: grader.title).tag(grader)
        }
    }
}

/// Whose grades a chart counts, and the Hadith Grades setting in the same words: changed here, the chart is
/// counted again in place.
struct HadithGraderMenu: View {
    @Environment(\.appearance) private var appearance
    @AppStorage(HadithGrader.settingKey) private var stored = HadithGrader.albani.rawValue

    var body: some View {
        let grader = HadithGrader(rawValue: stored) ?? .albani
        Menu {
            Picker("Hadith Grades", selection: Binding(get: { grader }, set: { picked in
                guard picked != grader else { return }
                Settings.shared.hapticFeedback()
                HadithGrader.choice.wrappedValue = picked
            })) {
                HadithGraderOptions()
            }
        } label: {
            HStack(spacing: 4) {
                Text(verbatim: grader == .all ? grader.title : String(localized: "Graded by \(grader.title)"))
                    .multilineTextAlignment(.leading)
                Image(systemName: "chevron.up.chevron.down")
                    .imageScale(.small)
            }
            .font(.caption.weight(.semibold))
            .foregroundColor(appearance.accent)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .padding(.vertical, -6)
        .accessibilityHint(Text("Chooses whose grading the app goes by"))
    }
}

/// How each book's hadiths are graded, a bar a book under one key (Abu, 2026-12-20: "for how each books
/// hadiths are graded that is so sick that should be on the main page"): the Hadith tab's section and the
/// first chart of Hadith Stats are this one view.
struct HadithGradesChart: View {
    let shelf: HadithShelfGrades
    /// On the tab: the note keeps to whose grades they are.
    var brief = false
    let open: (String, HadithGradeCategory) -> Void

    var body: some View {
        DataChartBlock(title: String(localized: "How each book's hadiths are graded"), note: note) {
            VStack(alignment: .leading, spacing: 12) {
                HadithGraderMenu()
                HadithGradeLegend(counts: shelf.counts, total: shelf.total)
                ForEach(shelf.books) { book in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(book.book.displayTitle).font(.caption.weight(.semibold))
                            Spacer(minLength: 8)
                            CountPill(count: book.total, countText: String(localized: "\(book.total) hadiths"))
                        }
                        HadithGradeBar(grades: book) { open(book.id, $0) }
                    }
                }
            }
        }
    }

    private var note: String {
        var parts = [String(localized: "Each bar is a book, and each percentage is of that book; the key counts these books together."),
                     shelf.grader.countingRule,
                     String(localized: "The two Sahihs carry no grade line and count as sahih. Tap a part to see its hadiths.")]
        if brief { parts.removeFirst() }
        if !brief, !shelf.ungraded.isEmpty {
            parts.append(String(localized: "Left out, having no grade for most of their hadiths: \(shelf.ungraded.formatted(.list(type: .and)))."))
        }
        return parts.joined(separator: " ")
    }
}

/// Every hadith of a book with one grade.
struct HadithGradeListView: View {
    let book: HadithCatalogBook
    let category: HadithGradeCategory
    @AppStorage(HadithGrader.settingKey) private var grader = HadithGrader.albani.rawValue

    var body: some View {
        // Another grader's list is another list.
        HadithGradeList(book: book, category: category)
            .id(grader)
    }
}

private struct HadithGradeList: View {
    let book: HadithCatalogBook
    let category: HadithGradeCategory
    @StateObject private var list: HadithListModel

    init(book: HadithCatalogBook, category: HadithGradeCategory) {
        self.book = book
        self.category = category
        _list = StateObject(wrappedValue: HadithListModel(requests: Self.requests(book, category)))
    }

    @MainActor
    private static func requests(_ book: HadithCatalogBook, _ category: HadithGradeCategory) -> [HadithListEntry.Request] {
        guard let data = HadithStore.shared.book(book),
              let grades = HadithPictureData.shared.book(book.slug, rows: data.hadiths.count)?.grades else { return [] }
        return data.hadiths.indices.filter { Int(grades[$0]) == category.rawValue }.map {
            HadithListEntry.Request(slug: book.slug, idInBook: data.hadiths[$0].idInBook, category: category)
        }
    }

    var body: some View {
        HadithResolvedList(
            model: list,
            emptyText: String(localized: "No hadith of this book has this grade."),
            footnote: HadithGrader.current.countingRule + " " + String(localized: "Sahih al-Bukhari and Sahih Muslim carry no grade line and count as sahih, as the collections are.")
                + (book.slug == "muslim" ? " " + String(localized: "Muslim's Introduction, his own words on narrators, is left ungraded.") : "")
        ) {
            EmptyView()
        }
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - The longest stories

/// One of the longest hadiths of the two Sahihs: where one story is told in several of them, its
/// longest telling.
struct HadithLongStory: Identifiable {
    let slug: String
    /// As the book is cited: "2769a".
    let number: String
    let title: String

    var id: String { slug + number }

    /// The ten, read and named by hand from the counts of Scripts/build_hadith_pictures.py; a unit test
    /// (`HadithPictureDataTests`) holds them to the counts.
    static let all: [HadithLongStory] = [
        HadithLongStory(slug: "muslim", number: "2769a", title: String(localized: "The repentance of Ka‘b ibn Malik")),
        HadithLongStory(slug: "bukhari", number: "2731", title: String(localized: "The treaty of al-Hudaybiyah")),
        HadithLongStory(slug: "bukhari", number: "4141", title: String(localized: "The slander against ‘Aishah")),
        HadithLongStory(slug: "muslim", number: "1807a", title: String(localized: "Salamah ibn al-Akwa‘, from al-Hudaybiyah to Khaybar")),
        HadithLongStory(slug: "muslim", number: "3006", title: String(localized: "Abu al-Yasar, and Jabir's long account")),
        HadithLongStory(slug: "muslim", number: "1218a", title: String(localized: "The farewell Hajj, as Jabir told it")),
        HadithLongStory(slug: "bukhari", number: "3700", title: String(localized: "The martyrdom of ‘Umar and the pledge to ‘Uthman")),
        HadithLongStory(slug: "bukhari", number: "6830", title: String(localized: "‘Umar's sermon and the pledge to Abu Bakr")),
        HadithLongStory(slug: "bukhari", number: "3364", title: String(localized: "Ibrahim, Hajar and Isma‘il at Makkah")),
        HadithLongStory(slug: "bukhari", number: "7", title: String(localized: "Heraclius asks about the Prophet ﷺ"))
    ]
}

/// A long story with its place and its words.
struct HadithStoryRow: View {
    @Environment(\.appearance) private var appearance

    let title: String
    let reference: String
    let words: Int
    /// The longest of the list, the whole width of the bar.
    let longest: Int

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                GeometryReader { geometry in
                    Capsule().fill(appearance.accent)
                        .frame(width: max(geometry.size.width * CGFloat(words) / CGFloat(max(longest, 1)), 4))
                }
                .frame(height: 4)
                Text(verbatim: "\(reference) · " + String(localized: "\(words) words"))
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
            }
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - One book in numbers

/// What a book's Stats page draws, counted off the main thread.
struct HadithBookNumbers {
    let shelf: HadithNumbers.ShelfBook
    /// Each hadith's words by row; empty when the file was counted on other rows.
    let words: [UInt16]
    let grades: HadithBookGrades?
    /// The other books with the most of its hadiths, and how many.
    let shared: [(book: HadithCatalogBook, count: Int)]
    let companions: [HadithNumbers.Bubble]
    let companionsAspect: CGFloat
    /// The compiler's own teachers he narrates from most.
    let teachers: [(id: Int, name: String, count: Int)]
    let lengths: [(length: Int, count: Int)]

    /// The middle hadith by length: half are shorter.
    let usualWords: Int
    /// The longest hadith's row.
    let longest: Int?

    static func make(_ book: HadithCatalogBook, data: HadithBookData) -> HadithBookNumbers {
        let shelf = HadithNumbers.shelfBook(book, data: data)
        let words = HadithPictureData.shared.book(book.slug, rows: data.hadiths.count)?.words ?? []
        let told = words.filter { $0 > 0 }.sorted()
        let scope = HadithNarratorScope.make(book: book)
        let profiles = Dictionary(HadithNarratorStore.shared.allProfiles().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let companions = scope.tallies.compactMap { id, tally -> HadithNumbers.NarratorDot? in
            guard let profile = profiles[id], profile.generation == 1, tally.fromProphet > 0 else { return nil }
            return HadithNumbers.NarratorDot(id: id, arabic: profile.name, english: profile.english, generation: 1,
                                             narrations: tally.narrations, fromProphet: tally.fromProphet)
        }
        .sorted { ($1.narrations, $0.id) < ($0.narrations, $1.id) }
        let packed = companions.count >= 5 ? HadithNumbers.pack(Array(companions.prefix(24))) : ([], 0.7)
        let teachers = scope.tallies.filter { $0.value.teacher > 0 }
            .sorted { ($1.value.teacher, $0.key) < ($0.value.teacher, $1.key) }
            .prefix(10)
            .compactMap { id, tally in
                profiles[id].map { (id: id, name: HadithNumbers.narratorName(arabic: $0.name, english: $0.english), count: tally.teacher) }
            }
        let counts = HadithKindCounts.shelf()
        let lengths = counts.lengthRows.keys.sorted().compactMap { length -> (length: Int, count: Int)? in
            let count = counts.lengthRows[length]?[book.slug]?.count ?? 0
            return count > 0 ? (length, count) : nil
        }
        // Hisn al-Muslim is counted too and is not on this shelf (it is the Islam tab's): left out here.
        let shared = HadithPictureData.shared.shared(book.slug).filter { $0.value > 0 }
            .sorted { ($1.value, $0.key) < ($0.value, $1.key) }
            .compactMap { slug, count in HadithCatalogBook.bySlug[slug].map { (book: $0, count: count) } }
            .prefix(8)
        return HadithBookNumbers(shelf: shelf, words: words, grades: HadithBookGrades.make(book, hadiths: data.hadiths.count),
                                 shared: Array(shared), companions: packed.0, companionsAspect: packed.1, teachers: teachers, lengths: lengths,
                                 usualWords: told.isEmpty ? 0 : Int(told[told.count / 2]),
                                 longest: words.indices.max { words[$0] < words[$1] })
    }
}

/// What a picture on a book's Stats page opens.
enum HadithBookNumbersDoor: Hashable {
    /// A chapter, landing on one of its hadiths (its idInBook) where one is named.
    case chapter(Int, hadith: Int?)
    case grade(HadithGradeCategory)
    case narrator(Int)
}

/// One book in pictures, opened from its card: how long its hadiths are, its longest chapters, its
/// grades, which other books carry its hadiths, and the Companions and teachers it is narrated from.
/// A part the book has nothing for is left out.
struct HadithBookNumbersView: View {
    @Environment(\.appearance) private var appearance
    private let settings = Settings.shared

    let book: HadithCatalogBook
    let bookData: HadithBookData

    @State private var numbers: HadithBookNumbers?
    @State private var door: HadithBookNumbersDoor?
    @AppStorage(HadithGrader.settingKey) private var grader = HadithGrader.albani.rawValue
    @State private var countedBy: String?

    var body: some View {
        List {
            hero
            if let numbers {
                skylineSection(numbers)
                chaptersSection(numbers)
                gradesSection(numbers)
                sharedSection(numbers)
                companionsSection(numbers)
                teachersSection(numbers)
                lengthsSection(numbers)
                marksSections(numbers)
            }
        }
        .applyConditionalListStyle()
        .themedListRowBackground()
        .navigationTitle(String(localized: "Stats"))
        .navigationBarTitleDisplayMode(.inline)
        .pushDestination(item: $door) { door in destination(door) }
        // Counted once, and again when the reader goes by another grader.
        .task(id: grader) {
            guard countedBy != grader else { return }
            let book = book, data = bookData
            let made = await Task.detached(priority: .userInitiated) { HadithBookNumbers.make(book, data: data) }.value
            guard !Task.isCancelled else { return }
            numbers = made
            countedBy = grader
        }
    }

    @ViewBuilder
    private func destination(_ door: HadithBookNumbersDoor) -> some View {
        switch door {
        case let .chapter(id, hadith):
            if let chapter = bookData.chapter(id: id) {
                LazyDestination { HadithChapterView(book: book, bookData: bookData, chapter: chapter, scrollToHadithId: hadith) }
            }
        case let .grade(category):
            HadithGradeListView(book: book, category: category)
        case let .narrator(id):
            HadithNarratorView(narratorID: id, scope: HadithNarratorScope.ready(book: book))
        }
    }

    private var hero: some View {
        var stats = [
            ResourceHeroStat(bookData.hadiths.count.formatted(), String(localized: "hadiths")),
            ResourceHeroStat(bookData.chapters.count.formatted(),
                             bookData.chapters.count == 1 ? String(localized: "chapter") : String(localized: "chapters"))
        ]
        if let usual = numbers?.usualWords, usual > 0 {
            stats.append(ResourceHeroStat(usual.formatted(), String(localized: "words usually")))
        }
        return ResourceHeroSection(ResourceHero(
            eyebrow: String(localized: "STATS"),
            systemImage: "chart.bar.xaxis",
            headline: book.displayTitle,
            arabic: AppLanguage.isArabicScript ? nil : HadithTashkeel.name(book.arabicTitle),
            message: String(localized: "Slide a finger across any picture to read it, and tap to open what it shows."),
            stats: stats
        ).scene("library").folding(.message))
    }

    private func open(_ chapter: Int, _ hadith: Int?) { door = .chapter(chapter, hadith: hadith) }

    // MARK: The hadiths

    @ViewBuilder
    private func skylineSection(_ numbers: HadithBookNumbers) -> some View {
        if !numbers.words.isEmpty, numbers.shelf.hadiths > 1 {
            let data = bookData
            Section {
                DataChartBlock(title: String(localized: "How long each hadith is"), note: skylineNote(numbers)) {
                    HadithSkyline(book: numbers.shelf, words: numbers.words, number: { data.hadiths[$0].displayNumber },
                                  accent: appearance.accent) { tower in
                        open(numbers.shelf.chapters[tower.chapter].id, data.hadiths[tower.row].idInBook)
                    }
                }
            } header: {
                Text("FROM FIRST TO LAST")
            }
        }
    }

    private func skylineNote(_ numbers: HadithBookNumbers) -> String {
        var note = String(localized: "The book from its first hadith to its last, each tower as tall as the words of a hadith after its chain, in Arabic. The shade changes with the chapter.")
        if numbers.shelf.hadiths > 140 {
            note += " " + String(localized: "Where many hadiths share a place, the tower is the longest of them.")
        }
        if let longest = numbers.longest, bookData.hadiths.indices.contains(longest) {
            note += " " + String(localized: "The longest is \(book.displayReference(bookData.hadiths[longest].displayNumber)), \(Int(numbers.words[longest]).formatted()) words.")
        }
        return note
    }

    @ViewBuilder
    private func chaptersSection(_ numbers: HadithBookNumbers) -> some View {
        let chapters = numbers.shelf.chapters
        if chapters.count > 3 {
            let ranked = chapters.sorted { ($1.count, $0.start) < ($0.count, $1.start) }.prefix(8)
            Section {
                DataChartBlock(title: String(localized: "The longest chapters"),
                               note: String(localized: "By how many hadiths each holds. Tap one to open it.")) {
                    DataRowChart(bars: ranked.map { chapter in
                        DataBar(id: "\(chapter.id)", label: Self.shortTitle(chapter.title), value: Double(chapter.count),
                                spoken: HadithShare.adding(to: String(localized: "\(chapter.count) hadiths"), chapter.count,
                                                           of: numbers.shelf.hadiths))
                    }, rowHeight: 28, select: { bar in
                        if let id = Int(bar.id) { open(id, nil) }
                    })
                }
            } header: {
                Text("CHAPTERS")
            }
        }
    }

    /// "Prayer (Kitab Al-Salat)" without its transliteration: a bar's name has half the row, and the
    /// first half says which chapter it is.
    private static func shortTitle(_ title: String) -> String {
        guard let bracket = title.range(of: " ("), title.hasSuffix(")") else { return title }
        return String(title[..<bracket.lowerBound])
    }

    @ViewBuilder
    private func gradesSection(_ numbers: HadithBookNumbers) -> some View {
        // The two Sahihs are sahih throughout: a bar of one colour says nothing their name does not.
        if let grades = numbers.grades, grades.isWorthDrawing, grades.counts.count > 1 {
            Section {
                DataChartBlock(title: String(localized: "How its hadiths are graded"),
                               note: HadithGrader.current.countingRule + " " + String(localized: "Tap a grade to see its hadiths.")) {
                    VStack(alignment: .leading, spacing: 12) {
                        HadithGraderMenu()
                        HadithGradeBar(grades: grades) { door = .grade($0) }
                        FlowLayout(spacing: 6) {
                            ForEach(grades.counts, id: \.category.rawValue) { entry in
                                Button {
                                    settings.hapticFeedback()
                                    door = .grade(entry.category)
                                } label: {
                                    HStack(spacing: 5) {
                                        Circle().fill(HadithNarratorCard.color(entry.category)).frame(width: 8, height: 8)
                                        Text(verbatim: HadithShare.graded(entry.count, entry.category, of: grades.total)).monospacedDigit()
                                    }
                                }
                                .buttonStyle(.accentChip)
                            }
                        }
                    }
                }
            } header: {
                Text("GRADES")
            }
        }
    }

    @ViewBuilder
    private func sharedSection(_ numbers: HadithBookNumbers) -> some View {
        if numbers.shared.count > 1 {
            let total = Double(max(numbers.shelf.hadiths, 1))
            Section {
                DataChartBlock(title: String(localized: "Its hadiths in other books"),
                               note: String(localized: "How much of \(book.displayTitle) each other book carries too, in the same words or nearly.")) {
                    DataRowChart(bars: numbers.shared.map { entry in
                        DataBar(id: entry.book.slug, label: entry.book.displayTitle, value: Double(entry.count) / total,
                                spoken: HadithShare.adding(to: String(localized: "\(entry.count) hadiths"), entry.count,
                                                           of: numbers.shelf.hadiths))
                    }, figure: { HadithShare.percent(Int(($0.value * total).rounded()), of: numbers.shelf.hadiths) })
                }
            } header: {
                Text("SHARED WITH OTHER BOOKS")
            }
        }
    }

    // MARK: The narrators

    @ViewBuilder
    private func companionsSection(_ numbers: HadithBookNumbers) -> some View {
        if let first = numbers.companions.first {
            Section {
                DataChartBlock(title: String(localized: "The Companions it is narrated from most"),
                               note: String(localized: "Each bubble is as large as the hadiths of this book whose chains name that Companion; \(first.narrator.displayName) leads with \(first.narrator.narrations.formatted()).")) {
                    CompanionBubbles(bubbles: numbers.companions, aspect: numbers.companionsAspect, accent: appearance.accent) {
                        door = .narrator($0)
                    }
                }
            } header: {
                Text("THE COMPANIONS")
            }
        }
    }

    @ViewBuilder
    private func teachersSection(_ numbers: HadithBookNumbers) -> some View {
        if numbers.teachers.count > 2 {
            Section {
                DataChartBlock(title: String(localized: "The compiler's teachers"),
                               note: String(localized: "Those the compiler heard the most hadiths of this book from himself, the last name in their chains. Tap one to open the narrator's page.")) {
                    DataRowChart(bars: numbers.teachers.map { teacher in
                        DataBar(id: "\(teacher.id)", label: teacher.name, value: Double(teacher.count),
                                spoken: HadithShare.adding(to: String(localized: "\(teacher.count) hadiths"), teacher.count,
                                                           of: numbers.shelf.hadiths))
                    }, rowHeight: 28, select: { bar in
                        if let id = Int(bar.id) { door = .narrator(id) }
                    })
                }
            } header: {
                Text("HIS TEACHERS")
            }
        }
    }

    @ViewBuilder
    private func lengthsSection(_ numbers: HadithBookNumbers) -> some View {
        if numbers.lengths.count > 1 {
            let counted = numbers.lengths.reduce(0) { $0 + $1.count }
            Section {
                DataChartBlock(title: String(localized: "Hadiths by narrators to the Prophet ﷺ"),
                               note: String(localized: "The hadiths of this book with a whole chain, by how many narrators stand between the compiler and the Prophet ﷺ.")) {
                    DataColumnChart(bars: numbers.lengths.map { entry in
                        DataBar(id: "\(entry.length)", label: "\(entry.length)", value: Double(entry.count),
                                spoken: HadithShare.adding(to: String(localized: "\(entry.count) hadiths"), entry.count, of: counted))
                    }, selected: numbers.lengths.max { $0.count < $1.count }.map { "\($0.length)" },
                       height: 140, xTitle: String(localized: "Narrators in the chain"))
                }
            } header: {
                Text("CHAIN LENGTHS")
            }
        }
    }

    // MARK: Agreed upon, and qudsi

    @ViewBuilder
    private func marksSections(_ numbers: HadithBookNumbers) -> some View {
        let shelf = numbers.shelf
        if shelf.agreed > 0, shelf.agreed < shelf.hadiths {
            Section {
                DataChartBlock(title: String(localized: "Where al-Bukhari and Muslim agree"),
                               note: String(localized: "The book from its first hadith to its last, shaded where its hadiths are agreed upon: the more of them, the deeper the shade.")) {
                    HadithMarkLanes(books: [shelf], kind: .agreed, accent: appearance.accent) { _, chapter, hadith in open(chapter, hadith) }
                }
            } header: {
                Text("AGREED UPON")
            }
        }
        if !shelf.qudsi.isEmpty, shelf.qudsi.count < shelf.hadiths {
            Section {
                DataChartBlock(title: String(localized: "Its hadith qudsi"),
                               note: String(localized: "Each star is a hadith in which the Prophet ﷺ relates what Allah said, where it stands in the book.")) {
                    HadithMarkLanes(books: [shelf], kind: .qudsi, accent: appearance.accent) { _, chapter, hadith in open(chapter, hadith) }
                }
            } header: {
                Text("HADITH QUDSI")
            }
        }
    }
}

#endif
