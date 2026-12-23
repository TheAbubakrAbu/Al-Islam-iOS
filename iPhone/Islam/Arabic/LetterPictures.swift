#if os(iOS)
import SwiftUI

// The pictures of Letters in the Quran (Abu, 2026-12-16: "as much as u can artwork graphics diagrams
// charts"): the 28 letters as one wall, the mouth with a bubble at each place the letters come out of, the
// grid of letters that never stand side by side in a root, and how all 6,236 ayahs end. Every figure is
// counted when the page opens, from the Hafs text the reader shows and the roots its word card shows, so a
// picture here and a page there agree.

// MARK: - Counting

/// What the pictures need from the whole text, counted once off the main thread.
struct LetterBook: Sendable {
    /// One surah's ayah endings, in order: the last letter written in each.
    struct Endings: Identifiable, Sendable {
        let id: Int
        let name: String
        let letters: [Character]
    }

    /// Two letters side by side in a root, and the roots that hold them.
    struct Pair: Sendable {
        var count = 0
        var roots: [String] = []
    }

    var endings: [Endings] = []
    /// How often a letter is said from each of the sixteen exits letters come out of, by the exit's number.
    var exits: [Int: Int] = [:]
    /// [first letter][second letter], both in `LetterBook.byPlace` order.
    var pairs: [[Pair]] = []
    var roots = 0

    var said: Int { exits.values.reduce(0, +) }

    /// The letters from the deepest of the throat to the lips, the order al-Khalil ibn Ahmad gave the first
    /// Arabic dictionary, here by the exits the app teaches (`LetterTraits.makharij`): hamza first, the
    /// vowel alif left out, since no root holds it.
    static let byPlace: [Character] = Array("ءهعحغخقكجشيضلنرطدتصسزظذثفبمو")

    /// Where each zone of the mouth starts and ends in `byPlace`.
    static let zones: [(id: String, range: Range<Int>)] = [
        ("halq", 0 ..< 6), ("aqsaLisan", 6 ..< 8), ("wasatLisan", 8 ..< 12), ("tarafLisan", 12 ..< 24), ("shafatan", 24 ..< 28),
    ]

    static func make(_ quran: [Surah]) -> LetterBook {
        var book = LetterBook()
        for surah in quran {
            var letters: [Character] = []
            letters.reserveCapacity(surah.ayahs.count)
            for ayah in surah.ayahs {
                let text = ayah.textHafs
                if let last = lastLetter(text) { letters.append(last) }
                LetterSounds.count(text, into: &book.exits)
            }
            book.endings.append(Endings(id: surah.id, name: surah.displayName, letters: letters))
        }
        book.countPairs()
        return book
    }

    static func lastLetter(_ text: String) -> Character? {
        text.unicodeScalars.last { (0x0621...0x064A).contains($0.value) && $0.value != 0x0640 || $0.value == 0x0671 }
            .map(Character.init)
    }

    private mutating func countPairs() {
        let index = Dictionary(uniqueKeysWithValues: Self.byPlace.enumerated().map { ($1, $0) })
        pairs = Array(repeating: Array(repeating: Pair(), count: Self.byPlace.count), count: Self.byPlace.count)
        for (_, root, _) in MorphologyStore.shared.everyRoot() {
            let letters = root.letters.split(separator: " ").compactMap(\.first)
            guard letters.count == 3, let first = index[letters[0]], let second = index[letters[1]] else { continue }
            roots += 1
            pairs[first][second].count += 1
            if pairs[first][second].roots.count < 3 { pairs[first][second].roots.append(root.letters) }
        }
    }
}

/// How often each exit of the mouth is used when the text is read. Counted by what the marks say is said:
/// a silent letter (the small circle of the mushaf), the alif of hamzatul wasl and a letter merged into the
/// next are left out, a doubled letter is said twice, a tanween is the noon it sounds, and a long vowel, the
/// small alif, waaw and yaa included, comes from the empty space of the mouth.
enum LetterSounds {
    private static let exits: [UInt32: Int] = {
        let table: [(String, Int)] = [("ءأإؤئه", 2), ("عح", 3), ("غخ", 4), ("ق", 5), ("ك", 6), ("جشيى", 7), ("ض", 8),
                                      ("ل", 9), ("ن", 10), ("ر", 11), ("طدتة", 12), ("صسز", 13), ("ظذث", 14),
                                      ("ف", 15), ("بمو", 16)]
        var map: [UInt32: Int] = [:]
        for (letters, exit) in table { for scalar in letters.unicodeScalars { map[scalar.value] = exit } }
        return map
    }()

    private enum Vowel { case a, i, u, tanween }

    private struct Unit {
        let letter: UInt32
        var vowel: Vowel?
        var shaddah = false, silent = false, dropped = false, sukoon = false, dagger = false, hamza = false, maddah = false
        var small = 0
        /// Any mark that makes the letter a consonant said here.
        var voiced: Bool { vowel != nil || shaddah || sukoon || hamza }
    }

    static func count(_ text: String, into exits: inout [Int: Int]) {
        var units: [Unit] = []
        units.reserveCapacity(text.unicodeScalars.count / 2)
        for scalar in text.unicodeScalars {
            let value = scalar.value
            if (0x0621...0x064A).contains(value) || value == 0x0671 {
                units.append(Unit(letter: value))
                continue
            }
            guard !units.isEmpty else { continue }
            let last = units.count - 1
            switch value {
            case 0x064E: units[last].vowel = .a
            case 0x064F: units[last].vowel = .u
            case 0x0650: units[last].vowel = .i
            case 0x064B, 0x064C, 0x064D, 0x0656, 0x0657, 0x065E: units[last].vowel = .tanween
            case 0x0651: units[last].shaddah = true
            case 0x0652: units[last].silent = true
            case 0x06E0: units[last].dropped = true
            case 0x06E1: units[last].sukoon = true
            case 0x0653: units[last].maddah = true
            case 0x0654, 0x0655: units[last].hamza = true
            case 0x0670: units[last].dagger = true
            case 0x06E5, 0x06E6, 0x06E7: units[last].small += 1
            default: break
            }
        }
        var before: Vowel?
        for (index, unit) in units.enumerated() {
            if unit.small > 0 || unit.dagger { exits[1, default: 0] += unit.small + (unit.dagger ? 1 : 0) }
            switch unit.letter {
            case _ where unit.silent, 0x0671:
                break
            case 0x0640:
                if unit.hamza { exits[2, default: 0] += 1 }
            case 0x0627:
                if before == .a, !unit.dropped { exits[1, default: 0] += 1 }
            case 0x0648, 0x0649, 0x064A:
                if unit.voiced {
                    exits[Self.exits[unit.letter] ?? 0, default: 0] += unit.shaddah ? 2 : 1
                } else if !unit.dagger, before == (unit.letter == 0x0648 ? .u : .i) {
                    exits[1, default: 0] += 1
                }
            default:
                guard let exit = Self.exits[unit.letter] else { break }
                // Bare before a doubled letter: merged into it, and counted there.
                if !unit.voiced, !unit.maddah, units.indices.contains(index + 1), units[index + 1].shaddah { break }
                exits[exit, default: 0] += unit.shaddah ? 2 : 1
            }
            if unit.vowel == .tanween { exits[10, default: 0] += 1 }
            if unit.letter != 0x0640 || unit.vowel != nil { before = unit.vowel }
        }
    }
}

/// The face lone letters are drawn in on this page: the Islam tab's, with its dots kept.
private struct PictureLetter: View {
    @Environment(\.appearance) private var appearance
    let letter: String
    let size: CGFloat
    var color: Color = .primary

    var body: some View {
        Text(verbatim: letter)
            .font(.arabic(dottedArabicFace(appearance.islamArabicFontName), size: size))
            .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
            .foregroundStyle(color)
            .lineLimit(1)
            .fixedSize()
            .insidePicture()
    }
}

// MARK: - The wall

/// The 28 letters as one wall, each stone as large as its share of the Quran's letters, the most written at
/// the right. The seven heavy letters wear the reader's heavy color.
struct LetterWall: View {
    let names: [String: String]
    let accent: Color
    var height: CGFloat = 300

    private static let ranked = QuranLetterCounts.table.sorted { $0.count > $1.count }

    var body: some View {
        let ranked = Self.ranked
        let total = Double(QuranLetterCounts.total)
        GeometryReader { geometry in
            let boxes = treemap(ranked.map { Double($0.count) }, in: CGRect(origin: .zero, size: geometry.size))
            ZStack(alignment: .topLeading) {
                ForEach(ranked.indices, id: \.self) { index in
                    let entry = ranked[index], box = boxes[index].insetBy(dx: 1.5, dy: 1.5)
                    let heavy = QuranLetterCounts.alwaysHeavy.contains(entry.letter)
                    let tone = heavy ? TajweedLegendCategory.tafkhim.color : accent
                    let strength = 0.14 + 0.62 * (Double(entry.count) / Double(ranked[0].count)).squareRoot()
                    RoundedRectangle(cornerRadius: min(8, box.width / 5), style: .continuous)
                        .fill(tone.opacity(strength))
                        .overlay {
                            let numbered = box.height > 60 && box.width > 44
                            PictureLetter(letter: entry.letter, size: min(box.width, box.height) * (numbered ? 0.46 : 0.62))
                                .offset(y: numbered ? -6 : 0)
                        }
                        .overlay(alignment: .bottom) {
                            if box.height > 60, box.width > 44 {
                                Text(verbatim: entry.count.formatted())
                                    .font(.system(size: 10, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(Color.primary.opacity(0.75))
                                    .fixedSize()
                                    .padding(.bottom, 5)
                            }
                        }
                        .frame(width: max(box.width, 1), height: max(box.height, 1))
                        .position(x: box.midX, y: box.midY)
                }
                PictureScrub<Int>(find: { point in
                    boxes.firstIndex { $0.contains(point) }.map { PictureSpot(id: $0, frame: boxes[$0].insetBy(dx: 1.5, dy: 1.5), corner: 6) }
                }, callout: { index in
                    let entry = ranked[index]
                    return DataCallout("\u{200E}\(entry.letter)  \(names[entry.letter] ?? "")",
                                       value: String(localized: "\(entry.count) times, \((Double(entry.count) / total).formatted(.percent.precision(.fractionLength(1))))"))
                })
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Every letter by how often it is written"))
        .accessibilityValue(ranked.prefix(6).map { "\(names[$0.letter] ?? $0.letter) \($0.count.formatted())" }.joined(separator: ", "))
    }
}

// MARK: - The mouth

/// The head from the side with a bubble at each place letters come out of, as large as its share of the
/// letters as they are said, and the four parts of the mouth beside their shares.
struct LetterMouth: View {
    let book: LetterBook
    let accent: Color

    private struct Zone: Identifiable {
        let id: String
        let title: String
        let exits: ClosedRange<Int>
        let letters: String
        let color: Color
    }

    private static let zones: [Zone] = [
        Zone(id: "tongue", title: String(localized: "The tongue"), exits: 5 ... 14, letters: "ق ك ج ش ي ض ل ن ر ط د ت ص س ز ظ ذ ث", color: DataPalette.categorical(1)),
        Zone(id: "lips", title: String(localized: "The lips"), exits: 15 ... 16, letters: "ف ب م و", color: DataPalette.categorical(4)),
        Zone(id: "throat", title: String(localized: "The throat"), exits: 2 ... 4, letters: "ء ه ع ح غ خ", color: DataPalette.categorical(0)),
        Zone(id: "jawf", title: String(localized: "The open mouth"), exits: 1 ... 1, letters: "ا و ي", color: DataPalette.categorical(2)),
    ]

    private func zone(of exit: Int) -> Zone { Self.zones.first { $0.exits.contains(exit) } ?? Self.zones[0] }
    private func share(_ count: Int) -> String {
        (Double(count) / Double(max(book.said, 1))).formatted(.percent.precision(.fractionLength(0)))
    }

    var body: some View {
        VStack(spacing: 14) {
            HeightFromWidth(height: { min($0, 320) * 0.94 }) { head }

            VStack(spacing: 9) {
                ForEach(Self.zones) { zone in
                    let count = zone.exits.reduce(0) { $0 + (book.exits[$1] ?? 0) }
                    HStack(spacing: 10) {
                        Circle().fill(zone.color).frame(width: 10, height: 10)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(zone.title).font(.subheadline.weight(.semibold))
                            QuotedArabicText(zone.letters, .caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        VStack(alignment: .trailing, spacing: 1) {
                            Text(share(count)).font(.subheadline.weight(.bold)).monospacedDigit()
                            Text(count.formatted()).font(.caption2).monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private var head: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height / 0.94)
            let origin = CGPoint(x: (geometry.size.width - side) / 2, y: -side * 0.06)
            let spots = bubbles(side: side, origin: origin)
            ZStack(alignment: .topLeading) {
                MakhrajSideView(exits: [])
                    .frame(width: side, height: side)
                    .opacity(0.55)
                    .offset(x: origin.x, y: origin.y)
                ForEach(spots, id: \.id) { spot in
                    Circle()
                        .fill(zone(of: spot.id).color.opacity(0.82))
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.9), lineWidth: 1.2))
                        .frame(width: spot.frame.width, height: spot.frame.height)
                        .position(x: spot.frame.midX, y: spot.frame.midY)
                }
                PictureScrub<Int>(find: { nearestSpot(spots, to: $0, reach: 16) }, callout: { exit in
                    guard let place = LetterTraits.makharij.first(where: { $0.id == exit }) else { return nil }
                    let count = book.exits[exit] ?? 0
                    return DataCallout(place.displayMeaning,
                                       lines: [DataCallout.Line(value: "\u{200F}" + place.letters.joined(separator: " "), color: zone(of: exit).color),
                                               DataCallout.Line(value: String(localized: "\(count) times, \(share(count))"))])
                })
            }
        }
        .clipped()
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Where in the mouth the Quran's letters are said"))
    }

    /// A bubble an exit, its area the exit's share, nudged off its neighbours where the tip of the tongue
    /// holds six exits within a few millimetres.
    private func bubbles(side: CGFloat, origin: CGPoint) -> [PictureSpot<Int>] {
        let top = Double(book.exits.values.max() ?? 1)
        var placed = (1 ... 16).compactMap { exit -> (id: Int, home: CGPoint, at: CGPoint, radius: CGFloat)? in
            guard let contact = MakhrajExitDrawing.of(exit).contact, let count = book.exits[exit], count > 0 else { return nil }
            let home = CGPoint(x: origin.x + contact.x / 100 * side, y: origin.y + contact.y / 100 * side)
            return (exit, home, home, side * 0.085 * CGFloat((Double(count) / top).squareRoot()))
        }
        for _ in 0 ..< 120 {
            for a in placed.indices {
                for b in placed.indices where b > a {
                    let dx = placed[b].at.x - placed[a].at.x, dy = placed[b].at.y - placed[a].at.y
                    let distance = max(hypot(dx, dy), 0.01), need = placed[a].radius + placed[b].radius + 1.5
                    guard distance < need else { continue }
                    let push = (need - distance) / 2
                    placed[a].at.x -= dx / distance * push; placed[a].at.y -= dy / distance * push
                    placed[b].at.x += dx / distance * push; placed[b].at.y += dy / distance * push
                }
            }
            for index in placed.indices {
                placed[index].at.x += (placed[index].home.x - placed[index].at.x) * 0.04
                placed[index].at.y += (placed[index].home.y - placed[index].at.y) * 0.04
            }
        }
        return placed.map { spot in
            PictureSpot(id: spot.id, frame: CGRect(x: spot.at.x - spot.radius, y: spot.at.y - spot.radius,
                                                   width: spot.radius * 2, height: spot.radius * 2), corner: spot.radius)
        }
    }
}

// MARK: - Letters that never meet

/// Every pair of letters as a square: the first letter of a root down the right, the second along the top,
/// stronger the more roots open with that pair, empty where none does. The letters run from the throat to
/// the lips, and each zone of the mouth is framed where it crosses itself.
struct LetterMeetings: View {
    let book: LetterBook
    let accent: Color

    private struct Plot: Equatable {
        let cell: CGFloat
        let count: Int
        var side: CGFloat { cell * CGFloat(count + 1) }
        /// Row and column are letters; the first column stands at the right.
        func box(row: Int, column: Int) -> CGRect {
            CGRect(x: side - cell * CGFloat(column + 2), y: cell * CGFloat(row + 1), width: cell, height: cell)
        }
    }

    var body: some View {
        let letters = LetterBook.byPlace
        HeightFromWidth(height: { min($0, 460) }) {
            GeometryReader { geometry in
                let plot = Plot(cell: min(geometry.size.width, 460) / CGFloat(letters.count + 1), count: letters.count)
                ZStack(alignment: .topLeading) {
                    ink(plot)
                    ForEach(letters.indices, id: \.self) { index in
                        let box = plot.box(row: index, column: index)
                        PictureLetter(letter: String(letters[index]), size: plot.cell * 0.82, color: .secondary)
                            .position(x: box.midX, y: plot.cell * 0.42)
                        PictureLetter(letter: String(letters[index]), size: plot.cell * 0.82, color: .secondary)
                            .position(x: plot.side - plot.cell * 0.42, y: box.midY)
                    }
                    PictureScrub<Int>(find: { point in
                        let column = Int((plot.side - point.x) / plot.cell) - 1, row = Int(point.y / plot.cell) - 1
                        guard letters.indices.contains(column), letters.indices.contains(row) else { return nil }
                        return PictureSpot(id: row * 100 + column, frame: plot.box(row: row, column: column), corner: 2)
                    }, callout: { id in
                        let first = letters[id / 100], second = letters[id % 100], pair = book.pairs[id / 100][id % 100]
                        return DataCallout("\u{200F}\(first) \u{2190} \(second)",
                                           lines: pair.count == 0
                                               ? [DataCallout.Line(value: String(localized: "No root begins this way"))]
                                               : [DataCallout.Line(value: String(localized: "\(pair.count) roots")),
                                                  DataCallout.Line(value: "\u{200F}" + pair.roots.map { $0.replacingOccurrences(of: " ", with: "\u{2009}") }.joined(separator: "، "))])
                    })
                }
                .frame(width: plot.side, height: plot.side)
                .frame(maxWidth: .infinity)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Which letters open a root together"))
        .accessibilityValue(String(localized: "\(empty) of \(letters.count * letters.count) pairs never do"))
    }

    var empty: Int { book.pairs.reduce(0) { $0 + $1.filter { $0.count == 0 }.count } }

    /// The share of empty pairs inside the frames, where both letters come from one part of the mouth, and
    /// outside them.
    var emptyShares: (inside: Double, outside: Double) {
        var inside = (empty: 0, all: 0), outside = (empty: 0, all: 0)
        for (row, line) in book.pairs.enumerated() {
            for (column, pair) in line.enumerated() {
                let near = LetterBook.zones.contains { $0.range.contains(row) && $0.range.contains(column) }
                if near { inside.all += 1; inside.empty += pair.count == 0 ? 1 : 0 } else { outside.all += 1; outside.empty += pair.count == 0 ? 1 : 0 }
            }
        }
        return (Double(inside.empty) / Double(max(inside.all, 1)), Double(outside.empty) / Double(max(outside.all, 1)))
    }

    private func ink(_ plot: Plot) -> some View {
        let top = Double(book.pairs.flatMap { $0 }.map(\.count).max() ?? 1)
        return Canvas { context, _ in
            for (row, line) in book.pairs.enumerated() {
                for (column, pair) in line.enumerated() {
                    let box = plot.box(row: row, column: column).insetBy(dx: 0.6, dy: 0.6)
                    let square = Path(roundedRect: box, cornerRadius: 1.5)
                    if pair.count == 0 {
                        context.fill(square, with: .color(Color.primary.opacity(0.045)))
                    } else {
                        context.fill(square, with: .color(accent.opacity(0.28 + 0.72 * (Double(pair.count) / top).squareRoot())))
                    }
                }
            }
            for zone in LetterBook.zones {
                let first = plot.box(row: zone.range.lowerBound, column: zone.range.lowerBound)
                let last = plot.box(row: zone.range.upperBound - 1, column: zone.range.upperBound - 1)
                context.stroke(Path(roundedRect: first.union(last).insetBy(dx: -0.5, dy: -0.5), cornerRadius: 3),
                               with: .color(Color.primary.opacity(0.75)), lineWidth: 1.2)
            }
        }
        .frame(width: plot.side, height: plot.side)
    }
}

// MARK: - How the ayahs end

/// The letters an ayah ends on, the five most common each in a hue of its own and the rest grey.
enum AyahEndingInk {
    static let shown: [Character] = ["ن", "ا", "م", "ر", "ى", "د"]

    static func color(_ letter: Character) -> Color {
        shown.firstIndex(of: letter).map(DataPalette.categorical) ?? Color(.systemGray)
    }
}

/// Every ayah as one stitch, colored by the letter it ends on, running from the top right the way the
/// mushaf does. Surahs with one ending show as bands of one color.
struct AyahEndingCarpet: View {
    let endings: [LetterBook.Endings]
    let names: [String: String]

    private struct Plot: Equatable {
        let columns: Int
        let rows: Int
        let width: CGFloat
        var cell: CGFloat { width / CGFloat(columns) }
        func box(_ index: Int) -> CGRect {
            CGRect(x: width - cell * CGFloat(index % columns + 1), y: cell * CGFloat(index / columns), width: cell, height: cell)
        }
    }

    var body: some View {
        let flat = endings.flatMap(\.letters)
        let columns = 76, rows = (flat.count + columns - 1) / columns
        VStack(spacing: 12) {
            HeightFromWidth(height: { min($0, 460) / CGFloat(columns) * CGFloat(rows) }) {
                GeometryReader { geometry in
                    let plot = Plot(columns: columns, rows: rows, width: min(geometry.size.width, 460))
                    ZStack(alignment: .topLeading) {
                        Stitches(flat: flat, plot: plot).equatable()
                        PictureScrub<Int>(find: { point in
                            let column = Int((plot.width - point.x) / plot.cell), row = Int(point.y / plot.cell)
                            guard (0 ..< columns).contains(column), row >= 0 else { return nil }
                            let index = row * columns + column
                            return flat.indices.contains(index) ? PictureSpot(id: index, frame: plot.box(index), corner: 1.5) : nil
                        }, callout: { index in
                            guard let place = place(index) else { return nil }
                            let letter = flat[index]
                            return DataCallout("\(place.name)\(AppLanguage.isArabicScript ? "،" : ",") \(place.surah):\(place.ayah)",
                                               value: "\u{200E}\(letter)  \(letterName(letter))", color: AyahEndingInk.color(letter))
                        })
                    }
                    .frame(width: plot.width)
                    .frame(maxWidth: .infinity)
                }
            }
            .environment(\.layoutDirection, .leftToRight)

            legend(flat)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "How every ayah ends"))
        .accessibilityValue(shares(flat).prefix(5).map { "\(letterName($0.letter)) \($0.count.formatted())" }.joined(separator: ", "))
    }

    private func letterName(_ letter: Character) -> String {
        if let name = names[String(letter)] { return name }
        return otherArabicLetters.first { $0.letter == String(letter) }?.displayName ?? ""
    }

    private func shares(_ flat: [Character]) -> [(letter: Character, count: Int)] {
        Dictionary(grouping: flat, by: { $0 }).map { ($0.key, $0.value.count) }.sorted { $0.1 > $1.1 }
    }

    private func legend(_ flat: [Character]) -> some View {
        let counted = Dictionary(shares(flat).map { ($0.letter, $0.count) }, uniquingKeysWith: +)
        let rest = flat.count - AyahEndingInk.shown.reduce(0) { $0 + (counted[$1] ?? 0) }
        return VStack(spacing: 6) {
            SummaryTileGrid(adaptiveMinimum: 92, spacing: 6, rightToLeft: true) {
                ForEach(AyahEndingInk.shown, id: \.self) { letter in
                    key(letter: String(letter), color: AyahEndingInk.color(letter), count: counted[letter] ?? 0, of: flat.count)
                }
            }
            key(letter: "", color: Color(.systemGray), count: rest, of: flat.count)
        }
    }

    private func key(letter: String, color: Color, count: Int, of total: Int) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 11, height: 11)
            if letter.isEmpty {
                Text("Every other letter").font(.caption).lineLimit(1).minimumScaleFactor(0.7)
            } else {
                PictureLetter(letter: letter, size: 17)
            }
            Spacer(minLength: 0)
            Text((Double(count) / Double(max(total, 1))).formatted(.percent.precision(.fractionLength(0))))
                .font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(.secondary)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 9)
        .frame(maxWidth: .infinity, minHeight: 34, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.primary.opacity(0.05)))
    }

    private func place(_ index: Int) -> (surah: Int, ayah: Int, name: String)? {
        var left = index
        for surah in endings {
            if left < surah.letters.count { return (surah.id, left + 1, surah.name) }
            left -= surah.letters.count
        }
        return nil
    }

    /// The stitches, drawn once: 6,236 squares are worth not repainting while a finger moves.
    private struct Stitches: View, Equatable {
        let flat: [Character]
        let plot: Plot

        static func == (lhs: Self, rhs: Self) -> Bool { lhs.plot == rhs.plot && lhs.flat.count == rhs.flat.count }

        var body: some View {
            Canvas { context, _ in
                var inks: [Character: Path] = [:]
                for (index, letter) in flat.enumerated() {
                    let key: Character = AyahEndingInk.shown.contains(letter) ? letter : "*"
                    inks[key, default: Path()].addRect(plot.box(index).insetBy(dx: 0.35, dy: 0.35))
                }
                for (letter, path) in inks { context.fill(path, with: .color(AyahEndingInk.color(letter))) }
            }
            .frame(width: plot.width, height: plot.cell * CGFloat(plot.rows))
        }
    }
}

/// The surahs whose every ayah ends on one letter, a tile each: the letter, the surah, how many ayahs.
struct OneEndingSurahs: View {
    let endings: [LetterBook.Endings]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    static func surahs(_ endings: [LetterBook.Endings]) -> [LetterBook.Endings] {
        endings.filter { Set($0.letters).count == 1 && $0.letters.count >= 3 }
    }

    var body: some View {
        SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 2 : 4, spacing: 7) {
            ForEach(Self.surahs(endings)) { surah in
                tile(surah)
            }
        }
    }

    /// A tile opens its surah where the app has the reader (Abu, 2026-12-22: "let me actually see it").
    @ViewBuilder
    private func tile(_ surah: LetterBook.Endings) -> some View {
        #if HAS_QURAN
        Button { AppNavigation.shared.open(.surah(surah.id)) } label: { face(surah) }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Opens the surah"))
        #else
        face(surah)
        #endif
    }

    private func face(_ surah: LetterBook.Endings) -> some View {
        VStack(spacing: 2) {
            PictureLetter(letter: String(surah.letters[0]), size: 24, color: AyahEndingInk.color(surah.letters[0]))
            // A break allowed after the hyphen: Russian will not break there by itself, and splits the name.
            Text(surah.name.replacingOccurrences(of: "-", with: "-\u{200B}"))
                .font(.caption2.weight(.semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.75)
            Text(String(localized: "\(surah.letters.count) ayahs"))
                .font(.caption2).foregroundStyle(.secondary)
                .lineLimit(1).minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.primary.opacity(0.05)))
        .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The door's plate

/// The wall in miniature: the twelve most written letters as stones, for the door on the alphabet's page.
struct LetterWallPlate: View {
    let accent: Color

    var body: some View {
        let ranked = QuranLetterCounts.table.sorted { $0.count > $1.count }.prefix(12)
        GeometryReader { geometry in
            let boxes = treemap(ranked.map { Double($0.count) }, in: CGRect(origin: .zero, size: geometry.size))
            ForEach(Array(ranked.enumerated()), id: \.offset) { index, entry in
                let box = boxes[index].insetBy(dx: 0.75, dy: 0.75)
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(accent.opacity(0.25 + 0.6 * (Double(entry.count) / Double(ranked[0].count)).squareRoot()))
                    .overlay(PictureLetter(letter: entry.letter, size: min(box.width, box.height) * 0.66, color: .white))
                    .frame(width: max(box.width, 1), height: max(box.height, 1))
                    .position(x: box.midX, y: box.midY)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}
#endif
