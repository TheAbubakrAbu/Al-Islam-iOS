#if os(iOS)
import SwiftUI

// An ayah of the Qiraat Explorer drawn as threads (Abu, 2026-12-15: "add more diagrams and charts and
// helpful stuff and artwork and graphics for qiraat explorer too"). Each riwayah on the screen is one
// thread in the colour of its city, and the ayah runs down the page. The threads go together as a rope
// where the words are the same. At a word read more than one way they gather at the word as the first
// copies wrote it, with no dots and no vowels, part into a lane for each reading, and come together again.
// That word stands in two hands (Abu, 2026-12-20: "we have hijazi no dots or tashekel then underneath that
// put the same arabic font as below but no dots or tashkeel"): the first copies' Hijazi, and under it the
// face the readings below are set in, so the eye goes from the old letters to today's and on to each reading.
//
// It is drawn from the printed texts the word cards are drawn from (`QiraatPlace.sites`), so the two never
// disagree about who reads what. Compare Two draws its two sides the same way, as two thick threads.

extension GraphicsContext {
    /// A word of the Quran in a print's own face. The app rounds its type everywhere, and a bundled Arabic
    /// face asked to be rounded falls back to the system's: this says no to it (`arabicFontDesign`).
    func mushafWord(_ text: String, face: String, size: CGFloat, color: Color = .primary) -> ResolvedText {
        var word = Text(verbatim: text).font(.custom(face, fixedSize: size)).foregroundColor(color)
        if #available(iOS 16.1, *) { word = word.fontDesign(nil) }
        return resolve(word)
    }
}

// MARK: - What is drawn

struct QiraatThreadsModel: Equatable {
    /// One way a word is read, and who reads it so.
    struct Lane: Equatable {
        let text: String
        /// The face its print is set in.
        let face: String
        /// Places in `QiraatRoster.voices`.
        let voices: [Int]
        /// Who they are, in words.
        let names: String
    }

    /// A word, or a short run of words, read more than one way.
    struct Knot: Equatable {
        /// `QiraatSite.id`: its card further down the page.
        let site: Int
        /// The word's letters without dots or vowels, where every reading here has the same ones.
        let skeleton: String?
        let lanes: [Lane]

        func lane(of voice: Int) -> Int { lanes.firstIndex { $0.voices.contains(voice) } ?? 0 }
    }

    let voices: [Int]
    let knots: [Knot]
    /// How many words are the same before the first knot, between each two, and after the last.
    let alike: [Int]

    init(voices: [Int], knots: [Knot], alike: [Int]) {
        self.voices = voices
        self.knots = knots
        self.alike = alike
    }

    init(sites: [QiraatSite], words: [QiraatWordDiff.Token], tags: [String], face: (String) -> String) {
        let voices = tags.compactMap { QiraatRoster.voice($0)?.index }.sorted()
        knots = sites.map { site in
            Knot(site: site.id, skeleton: Self.skeleton(site.readings.map(\.text)), lanes: site.readings.map { reading in
                Lane(text: reading.text, face: face(reading.fontTag),
                     voices: reading.tags.compactMap { QiraatRoster.voice($0)?.index }.filter(voices.contains).sorted(),
                     names: QiraatRoster.readers(reading.tags))
            })
        }
        // A sign standing alone (a stop, the rub's star) is no word.
        func count(_ range: Range<Int>) -> Int { words[range].filter { !$0.folded.isEmpty }.count }
        var alike: [Int] = [], at = 0
        for site in sites {
            let start = min(max(site.range.lowerBound, at), words.count)
            alike.append(count(at..<start))
            at = min(max(site.range.upperBound + 1, at), words.count)
        }
        alike.append(count(at..<words.count))
        self.alike = alike
        self.voices = voices
    }

    /// The letters the readings share once their dots, vowels and hamzahs are taken off, or nil where they
    /// do not share them: a letter more or less, or a word one print spells another way.
    static func skeleton(_ texts: [String]) -> String? {
        let forms = Set(texts.map(bare))
        guard forms.count == 1, let only = forms.first, !only.isEmpty else { return nil }
        return only
    }

    private static let inner: [UInt32: Unicode.Scalar] = [0x0649: "\u{066E}", 0x06BA: "\u{066E}", 0x066F: "\u{06A1}"]

    static func bare(_ text: String) -> String {
        var scalars = String.UnicodeScalarView()
        var previous: Unicode.Scalar?
        for scalar in text.unicodeScalars {
            defer { previous = scalar }
            if ArabicRasm.isSmallZaa(scalar, after: previous) { continue }
            if scalar.properties.isWhitespace {
                if scalars.last.map({ $0 != " " }) ?? false { scalars.append(" ") }
            } else if ((0x0622...0x064A).contains(scalar.value) && scalar.value != 0x0640) || scalar.value == 0x0671 {
                // Before another letter a ya and a noon are the tooth a ba is, and a qaf is a fa: without
                // dots تعملون and يعملون are one word.
                if let last = scalars.last, let joined = inner[last.value] {
                    scalars.removeLast()
                    scalars.append(joined)
                }
                scalars.append(ArabicRasm.dotless(scalar))
            }
        }
        return String(scalars).trimmingCharacters(in: .whitespaces)
    }
}

// MARK: - Where it stands

/// The picture laid out at one width: where each thread runs at every height, and where the words stand.
struct QiraatThreadsPlot: Equatable {
    struct Plate: Equatable {
        let box: CGRect
        let lines: [String]
        let size: CGFloat
        let names: String
        let lane: Int
    }

    /// The word the readings part from, bare of its dots and vowels, in the two hands of its one plate.
    struct Root: Equatable {
        /// One line of it: its face, its size, the height its ink is centered on, and how far that ink's
        /// middle stands above its baseline (bare letters sit low in the tall line box of a Quran face).
        struct Hand: Equatable {
            let face: String
            let size: CGFloat
            let middle: CGFloat
            let rise: CGFloat
        }

        let box: CGRect
        /// The first copies' hand.
        let old: Hand
        /// The face the readings are printed in; nil where they are already set in the old hand.
        let today: Hand?
        /// Where the plate is ruled between the two.
        let rule: CGFloat
    }

    struct Band: Equatable {
        /// The old word's plate, where the knot has one.
        let root: Root?
        let plates: [Plate]
        let top: CGFloat
        let bottom: CGFloat
    }

    /// Every thread's place at one height; between two rows it runs smoothly from one to the next.
    private struct Row: Equatable {
        let y: CGFloat
        let x: [CGFloat]
    }

    let width: CGFloat
    let height: CGFloat
    let stroke: CGFloat
    let bands: [Band]
    /// The stretches of words that are the same: where each stands and how many words it is.
    let stretches: [(y: CGFloat, words: Int)]
    let ropeEdge: CGFloat
    /// The first word with the room beside it to name its two hands: they are named once.
    let named: Int?
    private let rows: [Row]
    private let model: QiraatThreadsModel

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.width == rhs.width && lhs.height == rhs.height && lhs.stroke == rhs.stroke && lhs.bands == rhs.bands && lhs.model == rhs.model
    }

    func draws(_ other: QiraatThreadsModel) -> Bool { model == other }

    static let oldFace = Settings.hijaziFontName
    /// The names of the two hands, beside the first word that has the room.
    static var hands: (old: String, today: String) { (String(localized: "First copies"), String(localized: "Today's script")) }

    init(_ model: QiraatThreadsModel, width: CGFloat, scale: CGFloat) {
        self.model = model
        self.width = width
        let count = max(model.voices.count, 1)
        let center = width / 2
        let pitch: CGFloat = count <= 2 ? 11 : min(6.5, 84 / CGFloat(count))
        stroke = count <= 2 ? 6 : pitch * 0.62
        let rightToLeft = AppLanguage.isRightToLeft
        func mirrored(_ x: CGFloat) -> CGFloat { rightToLeft ? width - x : x }
        let rope = model.voices.indices.map { mirrored(center + (CGFloat($0) - CGFloat(count - 1) / 2) * pitch) }
        ropeEdge = center + CGFloat(count) * pitch / 2
        // Words that never part more than two ways have the room to be larger.
        let roomy = model.knots.allSatisfy { $0.lanes.count <= 2 }
        let oldSize = (roomy ? 28 : 23) * scale, todaySize = (roomy ? 25 : 20) * scale
        // The height the threads have to part in, and to come together in.
        let turn: CGFloat = 32

        var rows: [Row] = [], bands: [Band] = [], stretches: [(y: CGFloat, words: Int)] = []
        var y: CGFloat = 0
        func stretch(_ words: Int, edge: Bool) {
            rows.append(Row(y: y, x: rope))
            let long: CGFloat = words > 0 ? 24 * scale + min(CGFloat(words), 50) * 0.5 : (edge ? 8 : 12)
            if words > 0 { stretches.append((y + long / 2, words)) }
            y += long
            rows.append(Row(y: y, x: rope))
        }

        for (index, knot) in model.knots.enumerated() {
            stretch(model.alike.indices.contains(index) ? model.alike[index] : 0, edge: index == 0)
            let top = y
            var root: Root?
            if let skeleton = knot.skeleton {
                let made = Self.root(skeleton, today: knot.lanes.first?.face, sizes: (oldSize, todaySize),
                                     heights: ((roomy ? 46 : 38) * scale, (roomy ? 42 : 35) * scale),
                                     center: center, top: y, width: width)
                root = made
                y = made.box.maxY
                rows.append(Row(y: y, x: rope))
            }

            // A lane for each reading, Hafs's first from the side the language starts from. Past four they
            // stand in two rows, so each word has two lanes' room.
            let lanes = knot.lanes.count
            let lane = width / CGFloat(max(lanes, 1))
            let deep = lanes > 4 ? 2 : 1
            let bundle = min(pitch, (lane - 8) / CGFloat(max(knot.lanes.map(\.voices.count).max() ?? 1, 1)))
            let room = deep == 1 ? lane - 8 : lane * 2 - 14 - bundle * CGFloat(min(knot.lanes.map(\.voices.count).max() ?? 1, 5))
            var xs = rope
            var plates: [Plate] = []
            y += turn
            var rowTop = y
            for row in 0..<deep {
                var tall: CGFloat = 0
                for (at, reading) in knot.lanes.enumerated() where at % deep == row {
                    let middle = mirrored((CGFloat(at) + 0.5) * lane)
                    for (place, voice) in reading.voices.enumerated() {
                        guard let thread = model.voices.firstIndex(of: voice) else { continue }
                        let offset = (CGFloat(place) - CGFloat(reading.voices.count - 1) / 2) * bundle
                        xs[thread] = middle + (rightToLeft ? -offset : offset)
                    }
                    let word = reading.text.isEmpty ? String(localized: "(none)") : reading.text
                    let set = Self.set(word, face: reading.face, from: todaySize, width: room - 14)
                    let name = min(DataTextWidth.widest([reading.names], size: 10 * scale, weight: .medium), room - 14)
                    let wide = min(max(set.width, name, 34) + 14, room)
                    let high = CGFloat(set.lines.count) * set.size * 1.62 + 19 * scale + 8
                    tall = max(tall, high)
                    // At the ends of a two-row knot a plate may be wider than its lane: it stays inside.
                    let left = min(max(middle - wide / 2, 0), width - wide)
                    plates.append(Plate(box: CGRect(x: left, y: rowTop, width: wide, height: high), lines: set.lines,
                                        size: set.size, names: reading.names, lane: at))
                }
                // Plates beside each other are one height.
                plates = plates.map { plate in
                    plate.box.minY == rowTop
                        ? Plate(box: CGRect(x: plate.box.minX, y: rowTop, width: plate.box.width, height: tall), lines: plate.lines,
                                size: plate.size, names: plate.names, lane: plate.lane)
                        : plate
                }
                rowTop += tall + 10
            }
            rows.append(Row(y: y, x: xs))
            y = rowTop - 10
            rows.append(Row(y: y, x: xs))
            y += turn
            rows.append(Row(y: y, x: rope))
            bands.append(Band(root: root, plates: plates, top: top, bottom: y))
        }
        if model.knots.isEmpty {
            // Read alike from end to end: one rope, tall enough to be a picture.
            rows = [Row(y: 0, x: rope), Row(y: 64 * scale, x: rope)]
            stretches = [(32 * scale, model.alike.last ?? 0)]
            y = 64 * scale
        } else {
            stretch(model.alike.last ?? 0, edge: true)
        }
        let label = DataTextWidth.widest([Self.hands.old, Self.hands.today], size: 10.5 * scale)
        let edge = ropeEdge
        named = bands.firstIndex { band in
            guard let root = band.root, root.today != nil else { return false }
            return max(root.box.maxX, edge) + 10 + label <= width
        }
        self.rows = rows
        self.bands = bands
        self.stretches = stretches
        height = y
    }

    /// The bare word's plate: the first copies' hand, and today's under it.
    private static func root(_ skeleton: String, today face: String?, sizes: (old: CGFloat, today: CGFloat),
                             heights: (old: CGFloat, today: CGFloat), center: CGFloat, top: CGFloat, width: CGFloat) -> Root {
        func hand(_ face: String, from size: CGFloat, middle: CGFloat) -> Root.Hand {
            let points = largest(skeleton, face: face, from: size, least: 13, width: width * 0.8)
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: skeleton, attributes: [.font: font(face, points)]))
            let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
            return Root.Hand(face: face, size: points, middle: middle, rise: ink.midY.isFinite ? ink.midY : 0)
        }
        let old = hand(oldFace, from: sizes.old, middle: top + heights.old / 2)
        // Someone who reads the whole Quran in Hijazi has the readings in it too: once is enough.
        var today: Root.Hand?
        if let face, !Settings.isHijaziFontName(face) {
            today = hand(face, from: sizes.today, middle: top + heights.old + heights.today / 2)
        }
        let widest = [old, today].compactMap { $0 }.map { measure(skeleton, face: $0.face, size: $0.size) }.max() ?? 0
        let wide = min(widest + 26, width * 0.9)
        return Root(box: CGRect(x: center - wide / 2, y: top, width: wide, height: heights.old + (today == nil ? 0 : heights.today)),
                    old: old, today: today, rule: top + heights.old)
    }

    // MARK: The threads

    func x(_ thread: Int, at y: CGFloat) -> CGFloat {
        guard let after = rows.firstIndex(where: { $0.y >= y }), after > 0 else { return rows.first?.x[thread] ?? 0 }
        let from = rows[after - 1], to = rows[after]
        guard to.y > from.y, from.x[thread] != to.x[thread] else { return to.x[thread] }
        let t = (y - from.y) / (to.y - from.y)
        return from.x[thread] + (to.x[thread] - from.x[thread]) * t * t * (3 - 2 * t)
    }

    func path(_ thread: Int) -> Path {
        var path = Path()
        guard let first = rows.first else { return path }
        path.move(to: CGPoint(x: first.x[thread], y: first.y))
        for index in rows.indices.dropFirst() {
            let from = rows[index - 1], to = rows[index]
            if from.x[thread] != to.x[thread], to.y > from.y {
                let middle = (from.y + to.y) / 2
                path.addCurve(to: CGPoint(x: to.x[thread], y: to.y), control1: CGPoint(x: from.x[thread], y: middle),
                              control2: CGPoint(x: to.x[thread], y: middle))
            } else {
                path.addLine(to: CGPoint(x: to.x[thread], y: to.y))
            }
        }
        return path
    }

    /// The thread nearest a point: in a lane's own row the plate under the finger speaks for its lane.
    func thread(at point: CGPoint) -> Int? {
        model.voices.indices.min { abs(x($0, at: point.y) - point.x) < abs(x($1, at: point.y) - point.x) }
    }

    /// The knot at a height, or the nearest one.
    func knot(at y: CGFloat) -> Int? {
        bands.indices.min { distance($0, y) < distance($1, y) }
    }

    private func distance(_ band: Int, _ y: CGFloat) -> CGFloat {
        max(bands[band].top - y, y - bands[band].bottom, 0)
    }

    // MARK: Fitting words

    static func font(_ face: String, _ size: CGFloat) -> UIFont { UIFont(name: face, size: size) ?? .systemFont(ofSize: size) }

    static func measure(_ text: String, face: String, size: CGFloat) -> CGFloat {
        ceil((text as NSString).size(withAttributes: [.font: font(face, size)]).width)
    }

    /// The largest size at which the text fits one line.
    static func largest(_ text: String, face: String, from size: CGFloat, least: CGFloat, width: CGFloat) -> CGFloat {
        let wide = measure(text, face: face, size: size)
        return wide <= width ? size : max(least, size * width / wide)
    }

    /// A reading set in as many lines as it needs: one or two at full size where it fits, smaller before
    /// more lines than that.
    static func set(_ text: String, face: String, from size: CGFloat, width: CGFloat) -> (lines: [String], size: CGFloat, width: CGFloat) {
        let words = text.split(separator: " ").map(String.init)
        var points = size
        while true {
            let font = font(face, points)
            func wide(_ text: String) -> CGFloat { ceil((text as NSString).size(withAttributes: [.font: font]).width) }
            var lines: [String] = []
            for word in words {
                if let last = lines.last, wide(last + " " + word) <= width {
                    lines[lines.count - 1] = last + " " + word
                } else {
                    lines.append(word)
                }
            }
            let widest = lines.map(wide).max() ?? 0
            if (widest <= width && lines.count <= 2) || points <= 12 {
                return (lines, widest <= width ? points : max(points * width / max(widest, 1), 8), min(widest, width))
            }
            points -= 1
        }
    }
}

// MARK: - The picture

/// The last few plots drawn. A plot measures every word it holds in its own face, and a page asks for its height many
/// times over while it is laid out: made anew each time, it was the largest part of a scroll's hitches that was the
/// app's own (2027-01-01).
private enum QiraatThreadsPlots {
    private static let lock = NSLock()
    private static var kept: [(scale: CGFloat, plot: QiraatThreadsPlot)] = []

    static func plot(_ model: QiraatThreadsModel, width: CGFloat, scale: CGFloat) -> QiraatThreadsPlot {
        lock.lock()
        defer { lock.unlock() }
        if let found = kept.first(where: { $0.scale == scale && $0.plot.width == width && $0.plot.draws(model) }) { return found.plot }
        let plot = QiraatThreadsPlot(model, width: width, scale: scale)
        kept.append((scale, plot))
        if kept.count > 8 { kept.removeFirst() }
        return plot
    }
}

struct QiraatThreads: View {
    let model: QiraatThreadsModel
    /// What a tapped word says of itself, on a card at the word: its `QiraatSite.id`, and what puts the card away.
    var explain: ((_ site: Int, _ close: @escaping () -> Void) -> AnyView)? = nil

    /// The word whose card is up.
    @State private var asked: Int?
    @Environment(\.appearance) private var appearance
    @ScaledMetric(relativeTo: .footnote) private var scaled: CGFloat = 1

    struct Spot: Hashable {
        let thread: Int
        let knot: Int?
    }

    private var scale: CGFloat { min(max(scaled, 1), 1.5) }

    private func plot(_ width: CGFloat) -> QiraatThreadsPlot { QiraatThreadsPlots.plot(model, width: max(width, 1), scale: scale) }

    var body: some View {
        HeightFromWidth(height: { plot($0).height }) {
            ScrubPicture(
                ink: { size in QiraatThreadsInk(model: model, plot: plot(size.width), scale: scale, accent: appearance.accent, lit: nil).equatable() },
                find: { point, size -> Spot? in
                    let plot = plot(size.width)
                    return plot.thread(at: point).map { Spot(thread: $0, knot: plot.knot(at: point.y)) }
                },
                mark: { spot, size in
                    if let spot {
                        // The others step back behind the page's own colour.
                        ZStack {
                            Rectangle().fill(Color(.secondarySystemGroupedBackground).opacity(0.84))
                            QiraatThreadsInk(model: model, plot: plot(size.width), scale: scale, accent: appearance.accent, lit: spot.thread).equatable()
                        }
                        .allowsHitTesting(false)
                    }
                },
                anchor: { spot, size in
                    let plot = plot(size.width)
                    guard let knot = spot.knot else { return CGPoint(x: size.width / 2, y: plot.height / 2) }
                    let lane = model.knots[knot].lane(of: model.voices[spot.thread])
                    let plate = plot.bands[knot].plates.first { $0.lane == lane }?.box ?? .zero
                    return CGPoint(x: plate.midX, y: plate.minY)
                },
                callout: { spot in callout(spot) },
                tap: explain.map { _ in { spot in
                    guard let knot = spot.knot else { return }
                    Settings.shared.hapticFeedback()
                    let site = model.knots[knot].site
                    asked = asked == site ? nil : site
                } }
            )
            .overlay { asking }
        }
        .frame(maxWidth: 520)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("The riwayat as threads"))
        .accessibilityValue(spoken)
    }

    /// The card at the tapped word, from its old letters to its last reading, so none of it is covered.
    @ViewBuilder
    private var asking: some View {
        if let explain, let asked, let knot = model.knots.firstIndex(where: { $0.site == asked }) {
            GeometryReader { geometry in
                let band = plot(geometry.size.width).bands[knot]
                let box = ([band.root?.box].compactMap { $0 } + band.plates.map(\.box)).reduce(CGRect.null) { $0.union($1) }
                Color.clear
                    .frame(width: box.width, height: box.height)
                    .cardPopover(isPresented: Binding(get: { self.asked == asked }, set: { if !$0, self.asked == asked { self.asked = nil } })) {
                        explain(asked) { self.asked = nil }
                    }
                    .position(x: box.midX, y: box.midY)
            }
            .id(asked)
            .allowsHitTesting(false)
        }
    }

    /// Who the thread is. The word itself stands lit under the finger, in its own print's face.
    private func callout(_ spot: Spot) -> DataCallout {
        let voice = QiraatRoster.voices[model.voices[spot.thread]]
        guard let knot = spot.knot, model.voices.count > 2 else { return DataCallout(nil, value: voice.fullName, color: voice.color) }
        let readers = model.knots[knot].lanes[model.knots[knot].lane(of: voice.index)].voices.count
        return DataCallout(voice.fullName, lines: [
            DataCallout.Line(value: readers == 1 ? String(localized: "The only one to read it so") : String(localized: "One of \(readers) who read it so"), color: voice.color),
        ])
    }

    private var spoken: String {
        guard !model.knots.isEmpty else { return String(localized: "Same words: \(model.alike.reduce(0, +))") }
        return model.knots.map { knot in
            knot.lanes.map { "\($0.text.isEmpty ? String(localized: "(none)") : $0.text): \($0.names)" }.joined(separator: ", ")
        }.joined(separator: ". ")
    }
}

private struct QiraatThreadsInk: View, Equatable {
    let model: QiraatThreadsModel
    let plot: QiraatThreadsPlot
    let scale: CGFloat
    let accent: Color
    /// One thread alone, with the words its reader reads.
    let lit: Int?

    var body: some View {
        Canvas { context, _ in
            let rightToLeft = AppLanguage.isRightToLeft
            for thread in model.voices.indices where lit == nil || lit == thread {
                let voice = QiraatRoster.voices[model.voices[thread]]
                context.stroke(plot.path(thread), with: .color(voice.color),
                               style: StrokeStyle(lineWidth: lit == nil ? plot.stroke : max(plot.stroke, 4), lineCap: .round))
            }
            if lit == nil {
                for stretch in plot.stretches {
                    let x = plot.ropeEdge + 10
                    context.countPill(String(localized: "Same words: \(stretch.words)"), at: CGPoint(x: rightToLeft ? plot.width - x : x, y: stretch.y),
                                      anchor: rightToLeft ? .trailing : .leading, size: 10.5 * scale, accent: accent)
                }
            }
            for (index, band) in plot.bands.enumerated() {
                let knot = model.knots[index]
                if let root = band.root, let skeleton = knot.skeleton {
                    plate(root.box, stroke: .primary.opacity(0.22), in: context)
                    write(skeleton, in: root.old, of: root.box, on: context)
                    if let today = root.today {
                        let rule = Path { line in
                            line.move(to: CGPoint(x: root.box.minX + 10, y: root.rule))
                            line.addLine(to: CGPoint(x: root.box.maxX - 10, y: root.rule))
                        }
                        context.stroke(rule, with: .color(.primary.opacity(0.14)), lineWidth: 1)
                        write(skeleton, in: today, of: root.box, on: context)
                        if lit == nil, plot.named == index {
                            let x = max(root.box.maxX, plot.ropeEdge) + 10
                            let hands = QiraatThreadsPlot.hands
                            for (name, y) in [(hands.old, root.old.middle), (hands.today, today.middle)] {
                                context.inkLabel(name, at: CGPoint(x: rightToLeft ? plot.width - x : x, y: y),
                                                 anchor: rightToLeft ? .trailing : .leading, size: 10.5 * scale)
                            }
                        }
                    }
                }
                let mine = lit.map { knot.lane(of: model.voices[$0]) }
                for set in band.plates where mine == nil || mine == set.lane {
                    let lane = knot.lanes[set.lane]
                    plate(set.box, stroke: mine == nil ? .primary.opacity(0.14) : QiraatRoster.voices[model.voices[lit ?? 0]].color, in: context)
                    let line = set.size * 1.62
                    let top = set.box.minY + 4
                    for (row, words) in set.lines.enumerated() {
                        // A reading with no word of its own here says so in the app's own face.
                        let word = lane.text.isEmpty ? context.fitted(words, size: 12 * scale, width: set.box.width - 10).text
                            : context.mushafWord(words, face: lane.face, size: set.size)
                        context.draw(word, at: CGPoint(x: set.box.midX, y: top + (CGFloat(row) + 0.5) * line), anchor: .center)
                    }
                    write(lane, at: CGPoint(x: set.box.midX, y: set.box.maxY - 5 - 8.5 * scale), width: set.box.width - 10, on: context)
                }
            }
        }
        .accessibilityHidden(true)
    }

    /// The bare word in one of its two hands, its letters in the middle of their half of the plate.
    private func write(_ skeleton: String, in hand: QiraatThreadsPlot.Root.Hand, of box: CGRect, on context: GraphicsContext) {
        let word = context.mushafWord(skeleton, face: hand.face, size: hand.size)
        let room = CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        context.draw(word, at: CGPoint(x: box.midX, y: hand.middle + hand.rise - word.firstBaseline(in: room)), anchor: .top)
    }

    private func plate(_ box: CGRect, stroke: Color, in context: GraphicsContext) {
        let shape = Path(roundedRect: box, cornerRadius: 10, style: .continuous)
        context.fill(shape, with: .color(Color(.tertiarySystemGroupedBackground)))
        context.stroke(shape, with: .color(stroke), lineWidth: 1)
    }

    /// Who reads it so, by name where the names fit under the word, else how many they are, in the app's count pill.
    private func write(_ lane: QiraatThreadsModel.Lane, at point: CGPoint, width: CGFloat, on context: GraphicsContext) {
        // One reader's name is worth a smaller size; a number alone is what a narrow lane has room for.
        let readers = lane.voices.map { QiraatRoster.voices[$0] }
        // "ad-Duri (Abu Amr)" is "ad-Duri" where that is all there is room for: his thread has his city's color.
        let alone = readers.count == 1 ? readers.map(\.name) : []
        for text in [lane.names] + alone {
            let name = context.fitted(text, size: 10 * scale, least: (readers.count <= 2 ? 8 : 9) * scale, weight: .medium, color: .secondary, width: width)
            if name.size.width <= width { return context.draw(name.text, at: point, anchor: .center) }
        }
        let words = QiraatReaderNames.count(readers.map(\.tag))
        let fits = DataTextWidth.widest([words], size: 10 * scale, weight: .semibold) + 12 <= width
        context.countPill(fits ? words : lane.voices.count.formatted(), at: point, anchor: .center, size: 10 * scale, accent: accent)
    }
}

extension GraphicsContext {
    /// `CountPill` inside a drawing: the same accent figure on the same quiet surface.
    func countPill(_ text: String, at point: CGPoint, anchor: UnitPoint, size: CGFloat, accent: Color) {
        let words = resolve(Text(text.localizedDigits).font(.system(size: size, weight: .semibold)).monospacedDigit().foregroundColor(accent))
        let measured = words.measure(in: CGSize(width: 1_000, height: 100))
        let box = CGSize(width: measured.width + size * 1.2, height: measured.height + size * 0.36)
        let origin = CGPoint(x: point.x - box.width * anchor.x, y: point.y - box.height * anchor.y)
        fill(Path(roundedRect: CGRect(origin: origin, size: box), cornerRadius: box.height / 2, style: .continuous), with: .color(.primary.opacity(0.09)))
        draw(words, at: CGPoint(x: origin.x + box.width / 2, y: origin.y + box.height / 2), anchor: .center)
    }
}

// MARK: - The first visit

/// Seven threads that part into three and meet again: the first-visit card's picture of what the page is.
struct QiraatThreadsEmblem: View {
    var body: some View {
        Canvas { context, size in
            let lanes: [CGFloat] = [0.16, 0.16, 0.5, 0.5, 0.5, 0.84, 0.84]
            for (index, lane) in lanes.enumerated() {
                let rope = size.height / 2 + (CGFloat(index) - 3) * 4.2
                let away = size.height * lane + (CGFloat(index % 3) - 1) * 4.2
                var path = Path()
                path.move(to: CGPoint(x: 0, y: rope))
                path.addLine(to: CGPoint(x: size.width * 0.1, y: rope))
                path.addCurve(to: CGPoint(x: size.width * 0.38, y: away), control1: CGPoint(x: size.width * 0.24, y: rope), control2: CGPoint(x: size.width * 0.24, y: away))
                path.addLine(to: CGPoint(x: size.width * 0.62, y: away))
                path.addCurve(to: CGPoint(x: size.width * 0.9, y: rope), control1: CGPoint(x: size.width * 0.76, y: away), control2: CGPoint(x: size.width * 0.76, y: rope))
                path.addLine(to: CGPoint(x: size.width, y: rope))
                context.stroke(path, with: .color(DataPalette.categorical(index % 5)), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
            }
        }
        .accessibilityHidden(true)
    }
}
#endif
