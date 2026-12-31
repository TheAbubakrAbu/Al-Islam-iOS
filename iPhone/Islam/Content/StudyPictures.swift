#if os(iOS)
import SwiftUI

// The pictures the practice pages share (Abu, 2026-12-16): the ladder of tiers as a trail up a mountain,
// for the Reading Test, the Tajweed Test and Quran Words, and what the Letter Quiz remembers of each letter.

// MARK: - The climb

/// A ladder of tiers for `StudyClimb`: its stages from the foot to the summit.
struct StudyClimbStage: Identifiable {
    struct Tier: Identifiable {
        let id: String
        let title: String
        let record: StudyRecord
        let isNext: Bool
    }

    let id: Int
    let title: String
    let systemImage: String
    let tiers: [Tier]
}

/// The ladder as a trail up a mountain: a stone a tier, a switchback a stage, the mushaf at the summit. A
/// passed stone is filled, a mastered one wears the seal, the next one is ringed. A tap opens the tier.
struct StudyClimb: View {
    let stages: [StudyClimbStage]
    let accent: Color
    var open: ((String) -> Void)? = nil

    private static let rowHeight: CGFloat = 52
    private static let summit: CGFloat = 74

    private var height: CGFloat { CGFloat(stages.count) * Self.rowHeight + Self.summit + 14 }

    private struct Stone: Identifiable, Equatable {
        let id: String
        let number: Int
        let point: CGPoint
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HeightFromWidth(height: { _ in height }) {
                GeometryReader { geometry in
                    let stones = stones(width: geometry.size.width)
                    let tiers = Dictionary(uniqueKeysWithValues: stages.flatMap(\.tiers).map { ($0.id, $0) })
                    ZStack(alignment: .topLeading) {
                        ClimbMountain(width: geometry.size.width, height: height, accent: accent,
                                      trail: stones.map(\.point), walked: walked).equatable()
                        ForEach(stones) { stone in
                            if let tier = tiers[stone.id] {
                                StudyStone(number: stone.number, tier: tier, accent: accent)
                                    .position(stone.point)
                            }
                        }
                        PictureScrub<String>(find: { point in
                            nearestSpot(stones.map { PictureSpot(id: $0.id, frame: CGRect(x: $0.point.x - 14, y: $0.point.y - 14, width: 28, height: 28), corner: 14) },
                                        to: point, reach: 14)
                        }, callout: { id in
                            guard let tier = tiers[id] else { return nil }
                            return DataCallout(tier.title, value: StudyRecordBadge.label(tier.record, isNext: tier.isNext))
                        }, tap: open)
                    }
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(localized: "The climb, a stone for each tier"))
            .accessibilityValue(String(localized: "\(walked) of \(stages.reduce(0) { $0 + $1.tiers.count }) tiers passed"))

            VStack(spacing: 9) {
                ForEach(stages.reversed()) { stage in
                    let passed = stage.tiers.filter(\.record.passed).count
                    HStack(spacing: 10) {
                        Image(systemName: stage.systemImage)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(accent)
                            .frame(width: 22)
                        Text(stage.title)
                            .font(.subheadline)
                        Spacer(minLength: 8)
                        HStack(spacing: 3) {
                            ForEach(stage.tiers) { tier in
                                Capsule()
                                    .fill(tier.record.passed ? accent : Color.primary.opacity(0.14))
                                    .frame(width: 12, height: 5)
                            }
                        }
                        Text("\(passed) of \(stage.tiers.count)")
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(minWidth: 38, alignment: .trailing)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    /// How many stones are passed from the foot without a gap: how far the trail is lit.
    private var walked: Int { stages.flatMap(\.tiers).prefix { $0.record.passed }.count }

    private func stones(width: CGFloat) -> [Stone] {
        var stones: [Stone] = []
        var number = 0
        for (row, stage) in stages.enumerated() {
            let y = height - 20 - CGFloat(row) * Self.rowHeight - Self.rowHeight / 2
            // Inside the mountain's own edges, which narrow as it rises.
            let half = width * max(ClimbMountain.half(at: (y - 4) / height) - 0.055, 0.10)
            for index in stage.tiers.indices {
                number += 1
                let step = stage.tiers.count == 1 ? 0.5 : CGFloat(index) / CGFloat(stage.tiers.count - 1)
                let along = row.isMultiple(of: 2) ? step : 1 - step
                // The trail climbs a little along each switchback.
                stones.append(Stone(id: stage.tiers[index].id, number: number,
                                    point: CGPoint(x: width / 2 - half + 2 * half * along, y: y - 16 * step + 8)))
            }
        }
        return stones
    }
}

/// A placement's answer on the ladder: the steps rise from the easiest, the ones answered are tinted, and the
/// one to start at stands full with a flag on it. A finger names a step.
struct StudyStartLadder: View {
    /// Each step's name, in the ladder's order.
    let names: [String]
    /// The step to start at, from 0; nil when nothing on the ladder was missed.
    let start: Int?

    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var direction

    private static let flag: CGFloat = 20

    var body: some View {
        GeometryReader { geometry in
            let boxes = boxes(in: geometry.size)
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in
                    for (index, box) in boxes.enumerated() {
                        let color = index == start || start == nil ? appearance.accent
                            : index < (start ?? 0) ? appearance.accent.opacity(0.4) : Color.primary.opacity(0.14)
                        context.fill(Path(roundedRect: box, cornerRadius: min(4, box.width / 3)), with: .color(color))
                    }
                    if let start, boxes.indices.contains(start) {
                        let flag = context.resolve(Text(Image(systemName: "flag.fill")).font(.system(size: 14, weight: .semibold)).foregroundColor(appearance.accent))
                        context.draw(flag, at: CGPoint(x: boxes[start].midX, y: boxes[start].minY - 11))
                    }
                }
                PictureScrub<Int>(find: { point in
                    guard let index = boxes.indices.min(by: { abs(boxes[$0].midX - point.x) < abs(boxes[$1].midX - point.x) }) else { return nil }
                    return PictureSpot(id: index, frame: boxes[index], corner: 4)
                }, callout: { index in
                    names.indices.contains(index) ? DataCallout("\((index + 1).formatted())", value: names[index]) : nil
                })
            }
        }
        .frame(height: 92)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func boxes(in size: CGSize) -> [CGRect] {
        guard !names.isEmpty else { return [] }
        let step = min(size.width / CGFloat(names.count), 26), left = (size.width - step * CGFloat(names.count)) / 2
        let tallest = size.height - Self.flag
        return names.indices.map { index in
            let share = names.count == 1 ? 1 : CGFloat(index) / CGFloat(names.count - 1)
            let tall = tallest * (0.2 + 0.8 * share)
            let place = direction == .rightToLeft ? names.count - 1 - index : index
            return CGRect(x: left + CGFloat(place) * step + step * 0.12, y: size.height - tall, width: step * 0.76, height: tall)
        }
    }
}

private struct StudyStone: View {
    let number: Int
    let tier: StudyClimbStage.Tier
    let accent: Color

    var body: some View {
        ZStack {
            Circle().fill(Color(.systemBackground))
            Circle().fill(tier.record.passed ? accent : accent.opacity(0.14))
            if tier.record.mastered {
                Image(systemName: "star.fill").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
            } else {
                Text(verbatim: number.formatted())
                    .font(.system(size: 11.5, weight: .bold)).monospacedDigit()
                    .foregroundStyle(tier.record.passed ? Color.white : Color.primary.opacity(tier.isNext ? 1 : 0.55))
            }
        }
        .frame(width: 26, height: 26)
        .overlay(Circle().strokeBorder(tier.isNext ? accent : accent.opacity(0.35), lineWidth: tier.isNext ? 2.5 : 1))
        .overlay {
            if tier.isNext { Circle().strokeBorder(accent.opacity(0.35), lineWidth: 4).frame(width: 38, height: 38) }
        }
    }
}

/// The mountain, its snow, the trail and the mushaf at the top, drawn once.
private struct ClimbMountain: View, Equatable {
    let width: CGFloat
    let height: CGFloat
    let accent: Color
    let trail: [CGPoint]
    let walked: Int

    /// The mountain's edge from its foot to its peak: how far down the picture, and how far out from the
    /// middle, both as shares of it.
    private static let edge: [(y: CGFloat, half: CGFloat)] = [
        (0.13, 0), (0.17, 0.045), (0.20, 0.10), (0.24, 0.165), (0.30, 0.19), (0.37, 0.245), (0.43, 0.262), (0.50, 0.305),
        (0.56, 0.322), (0.63, 0.365), (0.69, 0.382), (0.76, 0.42), (0.82, 0.436), (0.89, 0.465), (1, 0.5),
    ]

    static func half(at y: CGFloat) -> CGFloat {
        guard let next = edge.firstIndex(where: { $0.y >= y }), next > 0 else { return y < edge[0].y ? 0 : 0.5 }
        let a = edge[next - 1], b = edge[next]
        return a.half + (b.half - a.half) * (y - a.y) / (b.y - a.y)
    }

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height, peak = CGPoint(x: w / 2, y: 52)
            func ridge(_ points: [(CGFloat, CGFloat)]) -> Path {
                var path = Path()
                path.move(to: CGPoint(x: points[0].0 * w, y: points[0].1 * h))
                for point in points.dropFirst() { path.addLine(to: CGPoint(x: point.0 * w, y: point.1 * h)) }
                path.closeSubpath()
                return path
            }
            // Far hills, the mountain, its shaded side.
            context.fill(ridge([(0, 1), (0, 0.62), (0.13, 0.45), (0.25, 0.60), (0.36, 0.48), (0.5, 0.7), (0.5, 1)]),
                         with: .color(accent.opacity(0.07)))
            context.fill(ridge([(0.5, 1), (0.5, 0.7), (0.66, 0.46), (0.77, 0.58), (0.9, 0.40), (1, 0.55), (1, 1)]),
                         with: .color(accent.opacity(0.07)))
            let top = peak.y / h
            let mountain = ridge(Self.edge.reversed().map { (0.5 - $0.half, $0.y) } + Self.edge.dropFirst().map { (0.5 + $0.half, $0.y) })
            context.fill(mountain, with: .linearGradient(Gradient(colors: [accent.opacity(0.30), accent.opacity(0.12)]),
                                                         startPoint: peak, endPoint: CGPoint(x: w / 2, y: h)))
            var shaded = context
            shaded.clip(to: mountain)
            shaded.fill(ridge([(0.5, top), (0.53, 0.30), (0.47, 0.44), (0.58, 0.62), (0.50, 0.80), (0.60, 1), (1, 1), (1, top)]),
                        with: .color(Color.black.opacity(0.10)))
            // Snow on the peak.
            var snow = Path()
            snow.move(to: peak)
            for point in [(0.465, 0.155), (0.48, 0.19), (0.495, 0.165), (0.515, 0.20), (0.535, 0.16)] as [(CGFloat, CGFloat)] {
                snow.addLine(to: CGPoint(x: point.0 * w, y: max(point.1 * h, peak.y + 12)))
            }
            snow.closeSubpath()
            context.fill(snow, with: .color(Color.white.opacity(0.75)))

            // The trail, lit as far as it has been walked.
            func path(_ points: some Collection<CGPoint>) -> Path {
                var path = Path()
                for (index, point) in points.enumerated() { index == 0 ? path.move(to: point) : path.addLine(to: point) }
                return path
            }
            let whole = path(trail + [CGPoint(x: peak.x, y: peak.y + 8)])
            context.stroke(whole, with: .color(Color.primary.opacity(0.25)), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round, dash: [2, 5]))
            if walked > 0 {
                let lit = path(trail.prefix(min(walked + 1, trail.count)) + (walked == trail.count ? [CGPoint(x: peak.x, y: peak.y + 8)] : []))
                context.stroke(lit, with: .color(accent), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            }
            // The mushaf at the summit.
            let book = context.resolve(Image(systemName: "book.fill"))
            let halo = CGRect(x: peak.x - 21, y: peak.y - 46, width: 42, height: 42)
            context.fill(Path(ellipseIn: halo), with: .color(accent.opacity(0.22)))
            context.drawLayer { layer in
                layer.addFilter(.colorMultiply(accent))
                layer.draw(book, in: CGRect(x: peak.x - 12, y: peak.y - 34, width: 24, height: 18))
            }
        }
        .frame(width: width, height: height)
    }
}

// MARK: - What the Letter Quiz remembers

/// How each letter was answered in the Letter Quiz, kept on the device like the best run beside it: how
/// often it was asked, how often named right, and which letter was picked instead.
enum LetterTally {
    static let key = "letterQuizTallyData"

    struct Letter {
        var asked = 0
        var right = 0
        /// Picked in its place, and how often.
        var instead: [String: Int] = [:]
        var share: Double { asked == 0 ? 0 : Double(right) / Double(asked) }
    }

    /// `"ب"` asked, `"ب+"` right, `"ب>ت"` a taa picked for it: one flat table of counts, so two devices
    /// merge by the larger of each (`CloudMergeRules`).
    private static var table: [String: Int] {
        get {
            UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode([String: Int].self, from: $0) } ?? [:]
        }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: key) }
    }

    static func note(asked: String, picked: String) {
        var table = table
        table[asked, default: 0] += 1
        table[asked == picked ? asked + "+" : asked + ">" + picked, default: 0] += 1
        self.table = table
    }

    static func letters() -> [String: Letter] {
        var letters: [String: Letter] = [:]
        for (key, count) in table {
            if let mark = key.firstIndex(of: ">") {
                letters[String(key[..<mark]), default: Letter()].instead[String(key[key.index(after: mark)...])] = count
            } else if key.hasSuffix("+") {
                letters[String(key.dropLast()), default: Letter()].right = count
            } else {
                letters[key, default: Letter()].asked = count
            }
        }
        return letters
    }

    #if DEBUG
    /// `-letterTallySeed`: a few weeks of quizzes, for a screenshot of the map in use.
    static func seedIfAsked() {
        guard ProcessInfo.processInfo.arguments.contains("-letterTallySeed") else { return }
        var table: [String: Int] = [:]
        let missed: [(String, String, Int)] = [("ح", "خ", 3), ("ض", "ظ", 4), ("ط", "ت", 2), ("ق", "ف", 1), ("ث", "ذ", 3), ("ص", "س", 2), ("ع", "غ", 1)]
        for (index, letter) in standardArabicLetters.map(\.letter).enumerated() where index % 9 != 8 {
            let wrong = missed.filter { $0.0 == letter }.reduce(0) { $0 + $1.2 }
            table[letter] = 5 + index % 4 + wrong
            table[letter + "+"] = 5 + index % 4
        }
        for miss in missed { table[miss.0 + ">" + miss.1] = miss.2 }
        self.table = table
    }
    #endif
}

/// The 28 letters from the right, each tile filled from its foot by how often it was named right. A letter
/// not asked yet is an empty outline.
struct LetterTallyMap: View {
    let tally: [String: LetterTally.Letter]
    let accent: Color
    var open: ((String) -> Void)? = nil
    @Environment(\.appearance) private var appearance

    var body: some View {
        let letters = standardArabicLetters
        let columns = 7, gap: CGFloat = 6
        HeightFromWidth(height: { width in
            let side = (min(width, 480) - gap * CGFloat(columns - 1)) / CGFloat(columns)
            return side * 4 + gap * 3
        }) {
            GeometryReader { geometry in
                let width = min(geometry.size.width, 480), side = (width - gap * CGFloat(columns - 1)) / CGFloat(columns)
                let boxes = letters.indices.map { index in
                    CGRect(x: width - side - CGFloat(index % columns) * (side + gap), y: CGFloat(index / columns) * (side + gap), width: side, height: side)
                }
                ZStack(alignment: .topLeading) {
                    ForEach(letters.indices, id: \.self) { index in
                        let one = tally[letters[index].letter]
                        ZStack(alignment: .bottom) {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(one == nil ? Color.clear : Color.primary.opacity(0.07))
                            if let one, one.asked > 0 {
                                Rectangle()
                                    .fill(accent.opacity(0.55))
                                    .frame(height: side * one.share)
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay {
                            if one == nil {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                            }
                        }
                        .overlay {
                            Text(verbatim: letters[index].letter)
                                .font(.arabic(dottedArabicFace(appearance.islamArabicFontName), size: side * 0.5))
                                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                                .foregroundStyle(Color.primary.opacity(one == nil ? 0.4 : 1))
                                .fixedSize()
                        }
                        .frame(width: side, height: side)
                        .position(x: boxes[index].midX, y: boxes[index].midY)
                    }
                    PictureScrub<Int>(find: { point in
                        boxes.firstIndex { $0.insetBy(dx: -gap / 2, dy: -gap / 2).contains(point) }
                            .map { PictureSpot(id: $0, frame: boxes[$0], corner: 9) }
                    }, callout: { index in
                        let letter = letters[index]
                        guard let one = tally[letter.letter], one.asked > 0 else {
                            return DataCallout("\u{200E}\(letter.letter)  \(letter.displayName)", value: String(localized: "Not asked yet"))
                        }
                        var lines = [DataCallout.Line(value: String(localized: "\(one.right) of \(one.asked) right"))]
                        if let worst = one.instead.max(by: { $0.value < $1.value }) {
                            lines.append(DataCallout.Line(value: String(localized: "Mixed up with \(worst.key)")))
                        }
                        return DataCallout("\u{200E}\(letter.letter)  \(letter.displayName)", lines: lines)
                    }, tap: open.map { open in { open(letters[$0].letter) } })
                }
                .frame(width: width)
                .frame(maxWidth: .infinity)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Your letters"))
        .accessibilityValue(String(localized: "\(tally.count) of 28 asked"))
    }
}

/// The pairs mixed up most, the two letters face to face and how often.
struct LetterMixUps: View {
    let tally: [String: LetterTally.Letter]
    let accent: Color
    @Environment(\.appearance) private var appearance

    /// Both ways round as one pair, the most mixed up first.
    static func pairs(_ tally: [String: LetterTally.Letter]) -> [(a: String, b: String, count: Int)] {
        var counts: [String: Int] = [:]
        for (letter, one) in tally {
            for (other, count) in one.instead { counts[[letter, other].sorted().joined(separator: "|"), default: 0] += count }
        }
        return counts.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.map { key, count in
            let both = key.split(separator: "|").map(String.init)
            return (both[0], both[1], count)
        }
    }

    var body: some View {
        let pairs = Array(Self.pairs(tally).prefix(6))
        SummaryTileGrid(columns: 3, spacing: 8) {
            ForEach(pairs.indices, id: \.self) { index in
                let pair = pairs[index]
                VStack(spacing: 2) {
                    HStack(spacing: 10) {
                        glyph(pair.b)
                        Image(systemName: "arrow.left.arrow.right").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
                        glyph(pair.a)
                    }
                    Text(pair.count == 1 ? String(localized: "once") : String(localized: "\(pair.count) times"))
                        .font(.caption2).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.primary.opacity(0.05)))
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func glyph(_ letter: String) -> some View {
        Text(verbatim: letter)
            .font(.arabic(dottedArabicFace(appearance.islamArabicFontName), size: 24))
            .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
            .foregroundStyle(accent)
            .insidePicture()
    }
}

// MARK: - The plate

/// The mountain in miniature, for a door to a climb.
struct ClimbPlate: View {
    let accent: Color
    /// 0 at the foot, 1 at the summit.
    let progress: Double

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            func line(_ points: [(CGFloat, CGFloat)]) -> Path {
                var path = Path()
                for (index, point) in points.enumerated() {
                    let at = CGPoint(x: point.0 * w, y: point.1 * h)
                    index == 0 ? path.move(to: at) : path.addLine(to: at)
                }
                return path
            }
            var mountain = line([(0, 1), (0.22, 0.60), (0.32, 0.66), (0.56, 0.10), (0.78, 0.58), (0.86, 0.52), (1, 1)])
            mountain.closeSubpath()
            context.fill(mountain, with: .linearGradient(Gradient(colors: [accent.opacity(0.75), accent.opacity(0.3)]), startPoint: CGPoint(x: w / 2, y: 0), endPoint: CGPoint(x: w / 2, y: h)))
            let trail = line([(0.18, 0.94), (0.72, 0.84), (0.34, 0.70), (0.66, 0.56), (0.46, 0.42), (0.56, 0.16)])
            context.stroke(trail, with: .color(.white.opacity(0.45)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, dash: [1.5, 3]))
            if progress > 0 {
                context.stroke(trail.trimmedPath(from: 0, to: progress), with: .color(.white), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            }
            context.fill(Path(ellipseIn: CGRect(x: 0.56 * w - 3.5, y: 0.10 * h - 4, width: 7, height: 7)), with: .color(.white))
        }
    }
}
#endif
