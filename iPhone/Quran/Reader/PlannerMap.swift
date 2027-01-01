#if os(iOS)
import SwiftUI

// The whole Quran on one map, for the planner (Abu, 2027-01-01: "we need to show it like diagrams"): what is read,
// what today asks for, what is left, and a flag where the plan began.

/// What the map shows: each surah as long as its pages, with the stretches of it that are read or today's.
struct PlannerMapContent: Equatable {
    enum State: Equatable { case left, read, today }

    /// A stretch of a surah in one state, in pages from the surah's beginning.
    struct Stretch: Equatable {
        let from: Double
        var to: Double
        let state: State
    }

    struct Piece: Equatable, Identifiable {
        let id: Int
        let name: String
        var length: Double
        var pages: ClosedRange<Int>
        var stretches: [Stretch]
        /// Where the plan begins, in pages from the surah's beginning.
        var flag: Double?

        /// How much of it is read, 0 to 1.
        var read: Double {
            length > 0 ? stretches.filter { $0.state == .read }.reduce(0) { $0 + $1.to - $1.from } / length : 0
        }
        var isToday: Bool { stretches.contains { $0.state == .today } }
    }

    /// One page: how much of it is read, and whether today asks for it.
    struct Sheet: Equatable, Identifiable {
        let id: Int
        var read: Double
        var isToday: Bool
    }

    var pieces: [Piece] = []
    var sheets: [Sheet] = []
    /// The page the plan begins on; nil for one that begins at the beginning.
    var flagPage: Int?

    var pagesRead: Int { sheets.filter { $0.read >= 0.999 }.count }

    /// - Parameters:
    ///   - refs: the plan's ayahs, in mushaf order.
    ///   - today: what today still asks for.
    ///   - start: the ayah the plan begins at, unless that is the first of them.
    init(_ refs: [PlannerBook.Ref], today: Set<Int>, start: Int?, quran: [Surah], isRead: (Int) -> Bool) {
        let names = Dictionary(quran.map { ($0.id, $0.displayName) }, uniquingKeysWith: { a, _ in a })
        for ref in refs {
            let page = ref.page ?? 0, key = ref.key
            let state: State = isRead(key) ? .read : today.contains(key) ? .today : .left
            if pieces.last?.id != ref.surahID {
                pieces.append(Piece(id: ref.surahID, name: names[ref.surahID] ?? ref.surahName, length: 0, pages: page...page, stretches: []))
            }
            let last = pieces.count - 1, from = pieces[last].length, to = from + ref.length
            pieces[last].length = to
            pieces[last].pages = min(pieces[last].pages.lowerBound, page)...max(pieces[last].pages.upperBound, page)
            if let open = pieces[last].stretches.last, open.state == state {
                pieces[last].stretches[pieces[last].stretches.count - 1].to = to
            } else {
                pieces[last].stretches.append(Stretch(from: from, to: to, state: state))
            }
            if key == start {
                pieces[last].flag = from
                flagPage = page
            }

            if sheets.last?.id != page { sheets.append(Sheet(id: page, read: 0, isToday: false)) }
            if state == .read { sheets[sheets.count - 1].read += ref.length }
            if state == .today { sheets[sheets.count - 1].isToday = true }
        }
    }
}

extension PlannerMapContent {
    /// A running plan as it stands.
    init(_ kind: PlannerKind, quran: [Surah]) {
        let today = PlannerToday(kind, quran: quran), refs = kind.set(quran)
        // A cycle finished today has emptied its marks, and is done all the same.
        let isClosed = today?.closed != nil
        let start = kind.start.flatMap { start in PlannerBook.turned(refs, to: start, quran: quran).first?.key }
        self.init(refs, today: Set(today?.left.map(\.key) ?? []), start: start == refs.first?.key ? nil : start, quran: quran) { isClosed || kind.isDone($0) }
    }
}

#if DEBUG
/// "-seedPlannerDemo <name>": a plan to photograph, made from nothing. It replaces the khatm's marks and both plans, so
/// it is for a simulator.
enum PlannerDemo {
    @MainActor
    static func seedIfAsked(_ quran: [Surah]) {
        let arguments = ProcessInfo.processInfo.arguments
        guard quran.count == 114, !isSeeded, let index = arguments.firstIndex(of: "-seedPlannerDemo"), arguments.indices.contains(index + 1) else { return }
        isSeeded = true
        seed(arguments[index + 1], quran)
    }
    private static var isSeeded = false

    @MainActor
    private static func seed(_ name: String, _ quran: [Surah]) {
        let settings = Settings.shared, all = PlannerBook.all(quran)
        settings.resetAllKhatmProgress()
        settings.resetRevisionProgress()
        settings.quranPlan = nil
        settings.quranRevisionPlan = nil
        func day(_ away: Int) -> Date { Calendar.current.date(byAdding: .day, value: away, to: Calendar.current.startOfDay(for: Date())) ?? Date() }
        func plan(from start: Int?, days: Int, ago: Int, read: Double) {
            let order = PlannerBook.turned(all, to: start, quran: quran)
            var sum = 0.0
            let before = order.prefix { sum += $0.length; return sum <= read }
            settings.markKhatmByHand(before.map(\.key))
            var history: [String: Int] = [:]
            for back in stride(from: ago, to: 0, by: -1) { history[QuranPlan.dayKey(for: day(-back))] = before.count / max(ago, 1) + (back % 3) * 9 - 9 }
            settings.quranPlan = QuranPlan(startDate: day(-ago), endDate: day(days - ago - 1), ayahsPerDay: nil, dayKey: QuranPlan.dayKey(for: Date()),
                                           dayStartCompleted: before.count, startCompleted: 0, completedDate: nil, history: history, startPages: 0, start: start)
            settings.settlePlanner()
        }
        func readToday(_ share: Double) {
            guard let today = PlannerToday(.khatm, quran: quran) else { return }
            settings.markKhatmByHand(Array(today.refs.map(\.key).prefix(Int(Double(today.refs.count) * share))))
        }
        switch name {
        case "middle": plan(from: 36_001, days: 60, ago: 12, read: 121); readToday(0.35)
        case "fresh": plan(from: nil, days: 60, ago: 7, read: 70)
        case "turned": plan(from: 36_001, days: 60, ago: 16, read: 161)
        case "late": plan(from: 36_001, days: 60, ago: 20, read: 121)
        case "passed": plan(from: nil, days: 60, ago: 66, read: 540)
        case "done": plan(from: 36_001, days: 60, ago: 12, read: 121); readToday(1)
        case "big": plan(from: nil, days: 10, ago: 0, read: 0)
        case "small": plan(from: nil, days: 600, ago: 9, read: 9)
        case "complete": plan(from: nil, days: 60, ago: 58, read: 590); settings.markKhatmByHand(all.map(\.key)); settings.settlePlanner()
        case "revision", "revised":
            settings.quranRevisionPlan = QuranRevisionPlan(scope: .juzRange(from: 28, to: 30), cycleDays: 14, startDate: day(-4), cycleStartDate: day(-4), cyclesCompleted: 2,
                                                           dayKey: QuranPlan.dayKey(for: Date()), dayStartRevised: 0, carriedToday: 0, history: [:], revisedBeforeToday: [], start: 67_001)
            let order = PlannerKind.revision.left(quran)
            settings.markRevisionByHand(order.prefix(420).map(\.key))
            settings.quranRevisionPlan?.dayStartRevised = 420
            settings.quranRevisionPlan?.revisedBeforeToday = AyahRuns.runs(of: order.prefix(420).map(\.key))
            settings.quranRevisionPlan?.marks = nil
            settings.settlePlanner()
            if name == "revised", let today = PlannerToday(.revision, quran: quran) { settings.markRevisionByHand(today.refs.map(\.key)) }
        case "read": settings.markKhatmByHand(all.prefix(700).map(\.key))
        default: break
        }
    }
}
#endif

// MARK: - The picture

/// Each surah a block as wide as its pages, one after another and on to the next line, as words on a page. Chosen over a
/// square for each page, a row for each juz (2027-01-01): a surah is found here by its name.
struct PlannerSurahMap: View {
    let content: PlannerMapContent

    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var direction

    private static let tall: CGFloat = 21
    private static let air: CGFloat = 5
    private static let gap: CGFloat = 1.5
    /// A surah of half a page would be a hair: it keeps room enough to be seen, and found with a finger.
    private static let least: CGFloat = 7

    /// A surah, or the part of it that stands on one line.
    private struct Block {
        let piece: Int
        var frame: CGRect
        /// The pages of the surah it holds.
        let from: Double
        let to: Double
        var opens: Bool { from <= 0.0001 }
        var closes = false
    }

    private func blocks(_ width: CGFloat) -> [Block] {
        let total = max(content.pieces.reduce(0) { $0 + $1.length }, 1)
        let unit = min(max(width * 13 / CGFloat(total), 7.4), 30)
        var blocks: [Block] = [], x: CGFloat = 0, line: CGFloat = 0
        for (index, piece) in content.pieces.enumerated() {
            let wide = max(CGFloat(piece.length) * unit, Self.least), scale = Double(wide) / max(piece.length, 0.0001)
            var from = 0.0, rest = wide
            while rest > 0.01 {
                var room = width - x
                if room < min(rest, 12) {
                    x = 0
                    line += 1
                    room = width
                }
                var take = min(room, rest)
                // Never a crumb of it on the next line.
                if rest - take > 0, rest - take < 10 { take = rest - 10 }
                let to = rest - take < 0.01 ? piece.length : from + Double(take) / scale
                let left = direction == .rightToLeft ? width - x - take : x
                blocks.append(Block(piece: index, frame: CGRect(x: left, y: Self.air + line * (Self.tall + Self.air), width: take, height: Self.tall),
                                    from: from, to: to, closes: rest - take < 0.01))
                from = to
                rest -= take
                x += take + (rest < 0.01 ? Self.gap : 0)
            }
        }
        return blocks
    }

    var body: some View {
        HeightFromWidth(height: { (blocks($0).last?.frame.maxY ?? 0) + 1 }) {
            GeometryReader { geometry in
                let blocks = blocks(geometry.size.width)
                ZStack(alignment: .topLeading) {
                    Canvas { context, _ in draw(blocks, context) }
                    PictureScrub<Int>(find: { point in
                        guard let index = blocks.firstIndex(where: { $0.frame.insetBy(dx: -Self.gap, dy: -Self.air / 2).contains(point) }) else { return nil }
                        return PictureSpot(id: index, frame: blocks[index].frame, corner: 5)
                    }, callout: { index in
                        blocks.indices.contains(index) ? PlannerMapWords.callout(content.pieces[blocks[index].piece], color: appearance.accent) : nil
                    })
                }
            }
        }
        .insidePicture()
    }

    private func draw(_ blocks: [Block], _ context: GraphicsContext) {
        let accent = appearance.accent, rtl = direction == .rightToLeft
        // The widest part of a surah carries its name.
        let named = Dictionary(grouping: blocks.indices, by: { blocks[$0].piece }).compactMapValues { $0.max { blocks[$0].frame.width < blocks[$1].frame.width } }
        for (index, block) in blocks.enumerated() {
            let piece = content.pieces[block.piece], frame = block.frame, span = max(block.to - block.from, 0.0001)
            func x(_ page: Double) -> CGFloat {
                let along = CGFloat((min(max(page, block.from), block.to) - block.from) / span) * frame.width
                return rtl ? frame.maxX - along : frame.minX + along
            }
            func rect(_ stretch: PlannerMapContent.Stretch) -> CGRect {
                let a = x(stretch.from), b = x(stretch.to)
                return CGRect(x: min(a, b), y: frame.minY, width: abs(b - a), height: frame.height)
            }
            let lead: CGFloat = block.opens ? 4.5 : 0, trail: CGFloat = block.closes ? 4.5 : 0
            let corners = RectangleCornerRadii(topLeading: rtl ? trail : lead, bottomLeading: rtl ? trail : lead,
                                               bottomTrailing: rtl ? lead : trail, topTrailing: rtl ? lead : trail)
            let shape = Path(roundedRect: frame, cornerRadii: corners)
            context.fill(shape, with: .color(.primary.opacity(0.09)))

            var read = Path(), today: CGRect?
            for stretch in piece.stretches where stretch.to > block.from && stretch.from < block.to {
                if stretch.state == .read { read.addRect(rect(stretch)) }
                if stretch.state == .today { today = today.map { $0.union(rect(stretch)) } ?? rect(stretch) }
            }
            var inside = context
            inside.clip(to: shape)
            inside.fill(read, with: .color(accent))
            if let today { inside.fill(Path(today), with: .color(accent.opacity(0.28))) }

            // Ringed as well as tinted, so it is told from the rest without its color.
            if let today {
                context.stroke(Path(roundedRect: today.insetBy(dx: 0.75, dy: 0.75), cornerRadius: 3.5), with: .color(accent), lineWidth: 2)
            }
            if named[block.piece] == index {
                let words = [piece.name, piece.id.formatted().localizedDigits]
                if let word = words.first(where: { DataTextWidth.widest([$0], size: 10.5, weight: .semibold) + 9 <= frame.width }) {
                    let at = CGPoint(x: word == piece.name ? (rtl ? frame.maxX - 5 : frame.minX + 5) : frame.midX, y: frame.midY)
                    let anchor: UnitPoint = word == piece.name ? (rtl ? .trailing : .leading) : .center
                    func write(_ color: Color, in area: Path, inverse: Bool) {
                        var ink = context
                        ink.clip(to: area, options: inverse ? .inverse : [])
                        ink.draw(Text(verbatim: word).font(.system(size: 10.5, weight: .semibold)).foregroundColor(color), at: at, anchor: anchor)
                    }
                    write(.primary, in: read, inverse: true)
                    if !read.isEmpty { write(PlannerInk.on(accent), in: read, inverse: false) }
                }
            }
            if let flag = piece.flag, flag >= block.from, flag < block.to {
                PlannerMapFlag.draw(at: CGPoint(x: x(flag), y: frame.minY), tall: frame.height, rtl: rtl, context)
            }
        }
    }
}

// MARK: - Its flag, its words and its key

private enum PlannerMapFlag {
    /// A pole as tall as the line and a pennant over it, in the page's own ink.
    static func draw(at point: CGPoint, tall: CGFloat, rtl: Bool, _ context: GraphicsContext) {
        let side: CGFloat = rtl ? -1 : 1
        var pole = Path()
        pole.move(to: CGPoint(x: point.x, y: point.y - 5))
        pole.addLine(to: CGPoint(x: point.x, y: point.y + tall))
        var pennant = Path()
        pennant.move(to: CGPoint(x: point.x, y: point.y - 5.5))
        pennant.addLine(to: CGPoint(x: point.x + 9 * side, y: point.y - 1.5))
        pennant.addLine(to: CGPoint(x: point.x, y: point.y + 2.5))
        pennant.closeSubpath()
        context.stroke(pole, with: .color(.primary), lineWidth: 1.75)
        context.fill(pennant, with: .color(.primary))
    }
}

private enum PlannerMapWords {
    /// "36. Ya-Sin", its pages, and how it stands.
    static func callout(_ piece: PlannerMapContent.Piece, color: Color) -> DataCallout {
        let pages = piece.pages.count == 1 ? String(localized: "Page \(piece.pages.lowerBound)") : String(localized: "Pages \(piece.pages.lowerBound) to \(piece.pages.upperBound)")
        let stands = piece.read >= 0.999 ? String(localized: "Read") : piece.isToday ? String(localized: "Today")
            : piece.read > 0 ? String(localized: "\(piece.read.formatted(.percent.precision(.fractionLength(0)))) read") : String(localized: "Left")
        return DataCallout(Surah.numbered(piece.id, piece.name), lines: [DataCallout.Line(value: pages), DataCallout.Line(value: stands, color: color)])
    }
}

/// The map with its title over it and its key under it.
struct PlannerMap: View {
    let content: PlannerMapContent
    var title = String(localized: "The Whole Quran")
    /// On the page a plan is made on or changed: the plan's own words stand over it.
    var isDraft = false
    /// Not begun yet: its first day stands out, and the flag is where it will begin.
    var isNew = false
    var kind = PlannerKind.khatm

    @Environment(\.appearance) private var appearance

    var body: some View {
        // On the setup page the plan's own words stand over it.
        if isDraft { map } else {
            DataChartBlock(title: title, note: kind == .khatm ? String(localized: "\(content.pagesRead.formatted()) of \(content.sheets.count.formatted()) pages read.")
                           : String(localized: "\(content.pagesRead.formatted()) of \(content.sheets.count.formatted()) pages revised.")) { map }
        }
    }

    /// The picture in words, for VoiceOver. The surahs of the day are named above it.
    private var spoken: String {
        let read = content.pagesRead.formatted(), all = content.sheets.count.formatted(), today = content.sheets.filter(\.isToday).count
        var words = [kind == .khatm ? String(localized: "\(read) of \(all) pages read.") : String(localized: "\(read) of \(all) pages revised.")]
        if today > 0 { words.append((isNew ? String(localized: "First Day") : String(localized: "Today")) + ": " + PlannerWords.pageTotal(today) + ".") }
        if let page = content.flagPage { words.append((isNew ? String(localized: "You Begin Here") : String(localized: "You Began Here")) + ": " + String(localized: "Page \(page)") + ".") }
        return words.joined(separator: " ")
    }

    private var map: some View {
        VStack(alignment: .leading, spacing: 12) {
            PlannerSurahMap(content: content)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: title))
                .accessibilityValue(Text(verbatim: spoken))
                .accessibilityIdentifier("plannerMap")
            InkLegend {
                if !isDraft || content.pagesRead > 0 { InkKey(title: kind == .khatm ? String(localized: "Read") : String(localized: "Revised")) { RoundedRectangle(cornerRadius: 2).fill(appearance.accent).frame(width: 9, height: 10) } }
                InkKey(title: isNew ? String(localized: "First Day") : String(localized: "Today")) {
                    RoundedRectangle(cornerRadius: 2).fill(appearance.accent.opacity(0.28))
                        .overlay { RoundedRectangle(cornerRadius: 2).strokeBorder(appearance.accent, lineWidth: 1.5) }
                        .frame(width: 9, height: 10)
                }
                InkKey(title: String(localized: "Left")) { RoundedRectangle(cornerRadius: 2).fill(Color.primary.opacity(0.12)).frame(width: 9, height: 10) }
                if content.flagPage != nil {
                    InkKey(title: isNew ? String(localized: "You Begin Here") : String(localized: "You Began Here")) { Image(systemName: "flag.fill").font(.system(size: 10)).foregroundStyle(.primary) }
                }
            }
        }
    }
}
#endif
