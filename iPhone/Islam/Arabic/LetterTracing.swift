// Writing the letters (Abu, 2026-12-24, of "tracing letters with a finger, since nothing teaches writing yet":
// "Yes do all that"): the strokes, what a finger has to do to have written them, and which are done. The page
// is LetterTracingView.swift.
//
// The strokes ship in Resources/Data/Islam/LetterStrokes.json.xz, built by Scripts/build_letter_strokes.py from
// the app's own Uthmani face, so the letter under the finger is the letter in the mushaf. Every length here is
// in that font's units (2048 to the em, y up, the writing line at 0); the page turns them into points.
#if os(iOS)
import SwiftUI

/// The shape a letter takes by where it stands in its word.
enum LetterPosition: String, CaseIterable, Hashable, Codable {
    case alone, start, middle, end

    var title: String {
        switch self {
        case .alone: return String(localized: "Alone")
        case .start: return String(localized: "Start")
        case .middle: return String(localized: "Middle")
        case .end: return String(localized: "End")
        }
    }

    /// As VoiceOver says it, and the page where the shape needs a whole phrase.
    var phrase: String {
        switch self {
        case .alone: return String(localized: "Standing alone")
        case .start: return String(localized: "Start of a word")
        case .middle: return String(localized: "Middle of a word")
        case .end: return String(localized: "End of a word")
        }
    }
}

/// One shape of one letter: its outline, and the lines a pen follows to fill it.
struct LetterStrokeForm {
    /// The outline, for filling and for clipping the ink to.
    let outline: CGPath
    /// The strokes in the order they are written, each in the direction it is written.
    let strokes: [LetterStrokeLine]
    /// The dots, written last: right to left, and the top one of three after the two under it.
    let dots: [CGPoint]

    init(outline: CGPath, strokes: [LetterStrokeLine], dots: [CGPoint]) {
        self.outline = outline
        self.strokes = strokes
        self.dots = dots
    }

    fileprivate init?(_ raw: LetterStrokes.Raw) {
        guard let outline = Self.path(raw.o) else { return nil }
        self.init(outline: outline,
                  strokes: raw.s.map { flat in
                      LetterStrokeLine(stride(from: 0, to: flat.count - 1, by: 2).map { CGPoint(x: flat[$0], y: flat[$0 + 1]) })
                  },
                  dots: raw.d.compactMap { $0.count == 2 ? CGPoint(x: $0[0], y: $0[1]) : nil })
    }

    /// "Mx yLx yQcx cy x yZ", the outline as the builder writes it.
    private static func path(_ text: String) -> CGPath? {
        let path = CGMutablePath()
        var numbers: [CGFloat] = []
        var command: Character = " "
        func flush() {
            switch command {
            case "M" where numbers.count == 2: path.move(to: CGPoint(x: numbers[0], y: numbers[1]))
            case "L" where numbers.count == 2: path.addLine(to: CGPoint(x: numbers[0], y: numbers[1]))
            case "Q" where numbers.count == 4:
                path.addQuadCurve(to: CGPoint(x: numbers[2], y: numbers[3]), control: CGPoint(x: numbers[0], y: numbers[1]))
            case "Z": path.closeSubpath()
            default: break
            }
            numbers.removeAll(keepingCapacity: true)
        }
        // A command letter ends the number before it: "M149 1296Q165 1295 164 1259".
        var digits = ""
        func number() {
            if let value = Double(digits) { numbers.append(CGFloat(value)) }
            digits = ""
        }
        for character in text {
            if character.isLetter {
                number()
                flush()
                command = character
            } else if character == " " {
                number()
            } else {
                digits.append(character)
            }
        }
        number()
        flush()
        return path.isEmpty ? nil : path
    }
}

/// A stroke's center line, measured along its length.
struct LetterStrokeLine: Equatable {
    private(set) var points: [CGPoint]
    /// How far along the line each point is.
    private(set) var along: [CGFloat]
    /// Where the pen turns back on itself, as at the tip of a tooth of the siin.
    private(set) var turns: [CGFloat]

    var length: CGFloat { along.last ?? 0 }
    var start: CGPoint { points.first ?? .zero }
    var end: CGPoint { points.last ?? .zero }
    /// A ring ends where it began, so it can be written either way round.
    var isRing: Bool { length > 600 && Self.distance(start, end) < 90 }

    init(_ points: [CGPoint]) {
        self.points = points
        var along: [CGFloat] = [0]
        for index in points.indices.dropFirst() {
            along.append(along[index - 1] + Self.distance(points[index - 1], points[index]))
        }
        self.along = points.isEmpty ? [] : along
        turns = Self.turns(points, along)
    }

    var reversed: LetterStrokeLine { LetterStrokeLine(points.reversed()) }

    static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }

    /// Looked at two points to each side, since a tip is a little rounded; one turn for a run of points.
    private static func turns(_ points: [CGPoint], _ along: [CGFloat]) -> [CGFloat] {
        guard points.count > 6 else { return [] }
        var found: [(at: CGFloat, sharpness: CGFloat)] = []
        for index in 2 ..< points.count - 2 {
            let into = CGPoint(x: points[index].x - points[index - 2].x, y: points[index].y - points[index - 2].y)
            let out = CGPoint(x: points[index + 2].x - points[index].x, y: points[index + 2].y - points[index].y)
            let size = hypot(into.x, into.y) * hypot(out.x, out.y)
            guard size > 0 else { continue }
            let cosine = (into.x * out.x + into.y * out.y) / size
            guard cosine < -0.25 else { continue }
            if let last = found.last, along[index] - last.at < 90 {
                if cosine < last.sharpness { found[found.count - 1] = (along[index], cosine) }
            } else {
                found.append((along[index], cosine))
            }
        }
        return found.map(\.at)
    }

    /// The point `distance` along the line.
    func point(at distance: CGFloat) -> CGPoint {
        guard let first = points.first else { return .zero }
        guard distance > 0 else { return first }
        guard let upper = along.firstIndex(where: { $0 >= distance }), upper > 0 else { return end }
        let span = along[upper] - along[upper - 1]
        let part = span > 0 ? (distance - along[upper - 1]) / span : 0
        let a = points[upper - 1], b = points[upper]
        return CGPoint(x: a.x + (b.x - a.x) * part, y: a.y + (b.y - a.y) * part)
    }

    /// The nearest place to `point` between two distances along the line, and how far off it is.
    func nearest(to point: CGPoint, from lower: CGFloat, through upper: CGFloat) -> (along: CGFloat, off: CGFloat) {
        var best = (along: lower, off: Self.distance(point, self.point(at: lower)))
        for index in points.indices.dropFirst() where along[index] >= lower && along[index - 1] <= upper {
            let a = points[index - 1], b = points[index]
            let span = along[index] - along[index - 1]
            guard span > 0 else { continue }
            let projected = ((point.x - a.x) * (b.x - a.x) + (point.y - a.y) * (b.y - a.y)) / (span * span)
            let from = max(0, (lower - along[index - 1]) / span), to = min(1, (upper - along[index - 1]) / span)
            guard from <= to else { continue }
            let part = min(max(projected, from), to)
            let place = CGPoint(x: a.x + (b.x - a.x) * part, y: a.y + (b.y - a.y) * part)
            let off = Self.distance(point, place)
            if off < best.off { best = (along[index - 1] + span * part, off) }
        }
        return best
    }

    /// The line between two distances along it.
    func path(from lower: CGFloat = 0, to upper: CGFloat) -> CGPath {
        let path = CGMutablePath()
        guard upper > lower else { return path }
        path.move(to: point(at: lower))
        for index in points.indices where along[index] > lower && along[index] < upper { path.addLine(to: points[index]) }
        path.addLine(to: point(at: upper))
        return path
    }
}

/// The letters that can be traced, and their strokes.
enum LetterStrokes {
    /// The 28, then the hamza on its seats, the taa marbuuTah and the alif maqSoorah. The pack holds exactly
    /// these (`LetterTracingTests`), so a page can ask before anything is read.
    static let letters: [String] = alphabet + others
    static let alphabet = ["ا", "ب", "ت", "ث", "ج", "ح", "خ", "د", "ذ", "ر", "ز", "س", "ش", "ص", "ض", "ط", "ظ", "ع",
                           "غ", "ف", "ق", "ك", "ل", "م", "ن", "ه", "و", "ي"]
    static let others = ["ء", "أ", "إ", "آ", "ؤ", "ئ", "ة", "ى"]

    private static let neverJoinForward: Set<String> = ["ا", "د", "ذ", "ر", "ز", "و", "أ", "إ", "آ", "ؤ", "ة", "ى"]

    /// The shapes a letter has, in the order they are learned.
    static func shapes(of letter: String) -> [LetterPosition] {
        if letter == "ء" { return [.alone] }
        return neverJoinForward.contains(letter) ? [.alone, .end] : LetterPosition.allCases
    }

    fileprivate struct Raw: Decodable {
        let o: String
        let s: [[Double]]
        let d: [[Double]]
    }

    private struct Pack: Decodable { let letters: [String: [String: Raw]] }

    private static let pack: [String: [String: Raw]] = PackTrace.measure("LetterStrokes") { () -> (result: [String: [String: Raw]], bytes: Int) in
        let url = Bundle.main.url(forResource: "LetterStrokes", withExtension: "json.xz", subdirectory: "Data/Islam")
            ?? Bundle.main.url(forResource: "LetterStrokes", withExtension: "json.xz", subdirectory: "Islam")
            ?? Bundle.main.url(forResource: "LetterStrokes", withExtension: "json.xz")
        guard let url, let blob = try? Data(contentsOf: url), let json = SolidPack.xzDecompress(blob),
              let pack = try? JSONDecoder().decode(Pack.self, from: json) else { return ([:], 0) }
        return (pack.letters, json.count)
    }

    /// Reads the pack the first time it is asked, so never on the main thread: see `load`.
    static func form(_ letter: String, _ shape: LetterPosition) -> LetterStrokeForm? {
        pack[letter]?[shape.rawValue].flatMap(LetterStrokeForm.init)
    }

    static func load(_ letter: String, _ shape: LetterPosition) async -> LetterStrokeForm? {
        await Task.detached(priority: .userInitiated) { form(letter, shape) }.value
    }

    /// What the pack holds, for the tests.
    static var packedShapes: [String: Set<String>] { pack.mapValues { Set($0.keys) } }

    /// The letter's page in the alphabet's own tables: its names and its joined shapes.
    static func data(_ letter: String) -> LetterData? {
        standardArabicLetters.first { $0.letter == letter } ?? otherArabicLetters.first { $0.letter == letter }
    }

    /// How the letter is written, in a sentence or two.
    static func how(_ letter: String) -> String? {
        switch letter {
        case "ا": return String(localized: "One straight line, from the top down. Joined to the letter before it, it goes from the line up.")
        case "ب": return String(localized: "A shallow bowl from right to left, then one dot under it. At the start and in the middle, only a small tooth is left of the bowl.")
        case "ت": return String(localized: "The shape of ب, then two dots above it.")
        case "ث": return String(localized: "The shape of ب, then three dots above it, the top one last.")
        case "ج": return String(localized: "Across to the right, back, and round into a deep belly below the line. Its dot goes inside the belly.")
        case "ح": return String(localized: "The shape of ج, with no dot.")
        case "خ": return String(localized: "The shape of ج, with its dot on top.")
        case "د": return String(localized: "A short slant down, then a turn to the left along the line.")
        case "ذ": return String(localized: "The shape of د, then one dot above it.")
        case "ر": return String(localized: "One curve that drops below the line and runs to the left.")
        case "ز": return String(localized: "The shape of ر, then one dot above it.")
        case "س": return String(localized: "Small teeth, then a deep bowl that dips below the line. At the start and in the middle, only the teeth are left.")
        case "ش": return String(localized: "The shape of س, then three dots above it, the top one last.")
        case "ص": return String(localized: "A long loop, a small tooth, then a deep bowl that dips below the line. At the start and in the middle, only the loop and the tooth are left.")
        case "ض": return String(localized: "The shape of ص, then one dot above it.")
        case "ط": return String(localized: "A long loop, then a tall line from the top down to meet it.")
        case "ظ": return String(localized: "The shape of ط, then one dot above the loop.")
        case "ع": return String(localized: "A small open curve, then a wide belly below the line. In the middle and at the end, the curve closes into a loop.")
        case "غ": return String(localized: "The shape of ع, then one dot above it.")
        case "ف": return String(localized: "A small round head, then a long shallow bowl along the line, and one dot above the head.")
        case "ق": return String(localized: "A small round head, then a deep bowl that dips below the line, and two dots above the head.")
        case "ك": return String(localized: "A tall line down, then left along the line, and a small mark inside. At the start and in the middle, the mark gives way to a long slanting stroke on top, written last.")
        case "ل": return String(localized: "A tall line down into a deep bowl that dips below the line. At the start and in the middle, only the tall line is left.")
        case "م": return String(localized: "A small round head, then a tail straight down. At the start and in the middle, only the head is left.")
        case "ن": return String(localized: "A deep bowl that dips below the line, then one dot above it. At the start and in the middle it is a small tooth, like ب.")
        case "ه": return String(localized: "Alone it is one small ring. It changes more than any other letter: two loops at the start, and one above the line and one below it in the middle.")
        case "و": return String(localized: "A small round head, then a tail that curves below the line to the left.")
        case "ي": return String(localized: "Two bends, one each way, then two dots under it. At the start and in the middle it is a small tooth, like ب.")
        case "ء": return String(localized: "A small curve, like the head of ع, then a short slant under it.")
        case "أ": return String(localized: "An alif, then a hamza above it.")
        case "إ": return String(localized: "An alif, then a hamza under it.")
        case "آ": return String(localized: "An alif, then a small wave above it.")
        case "ؤ": return String(localized: "The shape of و, then a hamza above it.")
        case "ئ": return String(localized: "The shape of ي with no dots, then a hamza above it.")
        case "ة": return String(localized: "The shape of a ه at the end of a word, then two dots above it.")
        case "ى": return String(localized: "The shape of ي, with no dots.")
        default: return nil
        }
    }
}

// MARK: - The finger

/// Follows a finger over a letter. The ink runs along the stroke as the finger does, never ahead of it, so what
/// has been written is always right: a finger that wanders off simply stops writing until it comes back.
struct LetterTraceJudge {
    enum Hint: Equatable {
        /// Put the finger on the dot of stroke `n` (counted from 0).
        case start(Int)
        case follow
        case comeBack
        case otherEnd
        case goOn
        case dots(Int)
        case dotsLater
        case written
    }

    enum Event: Equatable { case none, stroke, dot, letter }

    private(set) var lines: [LetterStrokeLine]
    let dots: [CGPoint]
    /// How far from the line a finger may be, in the font's units.
    let reach: CGFloat

    /// How much of each stroke is written.
    private(set) var written: [CGFloat]
    private(set) var dotted: [Bool]
    private(set) var hint: Hint = .start(0)
    /// The finger is on the line, writing.
    private(set) var isWriting = false
    private var last: CGPoint?

    /// How far ahead of the ink the finger may be found: short enough that a loop is gone round, not across.
    static let ahead: CGFloat = 240

    init(_ form: LetterStrokeForm, reach: CGFloat) {
        lines = form.strokes
        dots = form.dots
        self.reach = reach
        written = Array(repeating: 0, count: form.strokes.count)
        dotted = Array(repeating: false, count: form.dots.count)
        hint = restingHint
    }

    /// The stroke being written, nil once they all are.
    var stroke: Int? { lines.indices.first { written[$0] < lines[$0].length } }
    var isWritten: Bool { stroke == nil && !dotted.contains(false) }
    var hasInk: Bool { written.contains { $0 > 0 } }

    /// What to do next, with no finger down.
    private var restingHint: Hint {
        if let stroke { return written[stroke] > 0 ? .goOn : .start(stroke) }
        let left = dotted.filter { !$0 }.count
        return left > 0 ? .dots(left) : .written
    }

    mutating func began(at point: CGPoint) -> Event {
        isWriting = false
        last = point
        guard let stroke else { return touchDot(at: point) }
        let line = lines[stroke]
        if take(point, within: 1.35) { return .none }
        if written[stroke] > 0 {
            hint = .goOn
        } else if LetterStrokeLine.distance(point, line.end) < reach {
            hint = .otherEnd
        } else if dots.contains(where: { LetterStrokeLine.distance(point, $0) < reach }) {
            hint = .dotsLater
        } else {
            hint = .start(stroke)
        }
        return .none
    }

    mutating func moved(to point: CGPoint) -> Event {
        guard let stroke else { return .none }
        // A quick finger is heard a few times a stroke: every place it passed through counts.
        let from = last ?? point
        let steps = max(1, Int((LetterStrokeLine.distance(from, point) / 24).rounded(.up)))
        last = point
        for step in 1...steps {
            let part = CGFloat(step) / CGFloat(steps)
            let place = CGPoint(x: from.x + (point.x - from.x) * part, y: from.y + (point.y - from.y) * part)
            if !isWriting {
                // Slid onto the ink's end from somewhere else: that is where it would have started.
                _ = take(place, within: 0.8)
            } else if follow(place, stroke) {
                isWriting = false
                hint = restingHint
                return isWritten ? .letter : .stroke
            }
        }
        return .none
    }

    mutating func ended() -> Event {
        defer { isWriting = false; last = nil }
        guard let stroke, isWriting else {
            if stroke != nil, hint == .comeBack || hint == .follow { hint = restingHint }
            return .none
        }
        // Lifted a little short of the end, as a hand does.
        if lines[stroke].length - written[stroke] < reach * 0.9 {
            written[stroke] = lines[stroke].length
            hint = restingHint
            return isWritten ? .letter : .stroke
        }
        hint = restingHint
        return .none
    }

    /// Everything written but the dots, for someone who asks to be shown, and the dots.
    mutating func write(_ distance: CGFloat, of stroke: Int) {
        written[stroke] = min(max(0, distance), lines[stroke].length)
    }

    mutating func writeDots(_ count: Int) {
        for index in dotted.indices { dotted[index] = index < count }
    }

    private mutating func take(_ point: CGPoint, within factor: CGFloat) -> Bool {
        guard let stroke, LetterStrokeLine.distance(point, lines[stroke].point(at: written[stroke])) <= reach * factor else { return false }
        isWriting = true
        hint = .follow
        return true
    }

    /// Carries the ink on to where the finger is. True when that finished the stroke.
    private mutating func follow(_ point: CGPoint, _ stroke: Int) -> Bool {
        var line = lines[stroke]
        if line.isRing, written[stroke] < reach {
            // A ring goes whichever way the finger sets off.
            let other = line.reversed
            let on = line.nearest(to: point, from: written[stroke], through: written[stroke] + Self.ahead)
            let back = other.nearest(to: point, from: 0, through: Self.ahead)
            if back.off < reach, back.along > on.along + 40 {
                lines[stroke] = other
                line = other
                written[stroke] = 0
            }
        }
        let now = written[stroke]
        let turn = line.turns.first { $0 > now + 1 }
        let limit = min(now + Self.ahead, line.length, turn ?? .infinity)
        let place = line.nearest(to: point, from: now, through: limit)
        guard place.off <= reach else {
            if place.off > reach * 1.25 { hint = .comeBack }
            return false
        }
        hint = .follow
        written[stroke] = place.along
        // The tip of a tooth has to be gone up to before the pen can come back down from it.
        if let turn, turn - place.along < reach * 0.7, LetterStrokeLine.distance(point, line.point(at: turn)) < reach * 0.7 {
            written[stroke] = turn
        }
        guard line.length - written[stroke] < 30 else { return false }
        written[stroke] = line.length
        return true
    }

    private mutating func touchDot(at point: CGPoint) -> Event {
        let near = dots.indices.filter { !dotted[$0] }
            .map { (index: $0, off: LetterStrokeLine.distance(point, dots[$0])) }
            .min { $0.off < $1.off }
        guard let near, near.off <= max(reach * 1.35, 170) else {
            hint = restingHint
            return .none
        }
        dotted[near.index] = true
        hint = restingHint
        return isWritten ? .letter : .dot
    }
}

// MARK: - What is done

/// Which shapes of which letters the reader has written. Small, in UserDefaults (and in the iCloud backup), as
/// the grammar course's ticks are (`GrammarLessonProgress`).
@MainActor
final class LetterTracingProgress: ObservableObject {
    static let shared = LetterTracingProgress()
    nonisolated static let key = "letterTracingDone"

    /// "ب.start"
    @Published private(set) var done: Set<String>
    private var storageObserver: StoredContentObserver?

    private init() {
        done = Set(UserDefaults.standard.stringArray(forKey: Self.key) ?? [])
        ObjectPublishCounter.attach(self, label: "LetterTracingProgress")
        storageObserver = StoredContentObserver(reload: {
            let stored = Set(UserDefaults.standard.stringArray(forKey: LetterTracingProgress.key) ?? [])
            if stored != LetterTracingProgress.shared.done { LetterTracingProgress.shared.done = stored }
        })
    }

    nonisolated static func id(_ letter: String, _ shape: LetterPosition) -> String { "\(letter).\(shape.rawValue)" }

    func isDone(_ letter: String, _ shape: LetterPosition) -> Bool { done.contains(Self.id(letter, shape)) }

    func isDone(_ letter: String) -> Bool { LetterStrokes.shapes(of: letter).allSatisfy { isDone(letter, $0) } }

    func finish(_ letter: String, _ shape: LetterPosition) {
        guard !isDone(letter, shape) else { return }
        done.insert(Self.id(letter, shape))
        UserDefaults.standard.set(done.sorted(), forKey: Self.key)
    }

    /// Of the 28, how many are written in every shape they have.
    var lettersDone: Int { LetterStrokes.alphabet.filter { isDone($0) }.count }

    /// Where to go on: the first of the 28 not yet finished, or the alif again once they all are.
    var nextLetter: String { LetterStrokes.alphabet.first { !isDone($0) } ?? LetterStrokes.alphabet[0] }

    /// The first shape of a letter still to be written, its first when none is.
    func nextShape(of letter: String) -> LetterPosition {
        let shapes = LetterStrokes.shapes(of: letter)
        return shapes.first { !isDone(letter, $0) } ?? shapes[0]
    }
}
#endif
