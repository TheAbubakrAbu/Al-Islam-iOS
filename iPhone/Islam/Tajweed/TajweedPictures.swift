#if os(iOS)
import SwiftUI

// Tajweed Foundations in pictures (Abu, 2026-12-16): the 28 letters as a wheel round the noon, the meem and
// the laam of al-, each colored by what it does to it; the madds as lengths a tap counts out; two letters
// side by side by their qualities; the stop signs; and where each rule gathers. Every rule is the one its
// own page teaches, for Hafs. The wheel's counts and examples are read off the Hafs text when the page opens.

// MARK: - The wheel's count

struct RuleWheelBook: Sendable {
    enum Wheel: String, CaseIterable, Identifiable, Sendable {
        case noon, meem, laam
        var id: String { rawValue }
        var letter: String { self == .noon ? "نۡ" : self == .meem ? "مۡ" : "ٱل" }
        var title: String {
            switch self {
            case .noon: return String(localized: "wheel.noon", defaultValue: "Noon")
            case .meem: return String(localized: "wheel.meem", defaultValue: "Meem")
            case .laam: return String(localized: "wheel.laam", defaultValue: "Al-")
            }
        }
    }

    /// What a letter does to the one before it.
    enum Rule: String, Sendable {
        case clear, merge, mergeNasal, turn, hide, sun, moon

        var title: String {
            switch self {
            case .clear: return String(localized: "Said clearly")
            case .merge: return String(localized: "Merged, with no ghunnah")
            case .mergeNasal: return String(localized: "Merged, with a ghunnah")
            case .turn: return String(localized: "Turned into a meem")
            case .hide: return String(localized: "Hidden, with a ghunnah")
            case .sun: return String(localized: "The laam is silent")
            case .moon: return String(localized: "The laam is said")
            }
        }

        var arabic: String {
            switch self {
            case .clear: return "إِظهَار"
            case .merge: return "إِدغَام بِلَا غُنَّة"
            case .mergeNasal: return "إِدغَام بِغُنَّة"
            case .turn: return "إِقلَاب"
            case .hide: return "إِخفَاء"
            case .sun: return "شَمسِيَّة"
            case .moon: return "قَمَرِيَّة"
            }
        }

        var color: Color {
            switch self {
            case .clear: return DataPalette.categorical(0)
            case .merge: return DataPalette.categorical(3)
            case .mergeNasal: return DataPalette.categorical(1)
            case .turn: return DataPalette.categorical(4)
            case .hide: return DataPalette.categorical(2)
            case .sun: return DataPalette.categorical(3)
            case .moon: return DataPalette.categorical(0)
            }
        }
    }

    struct Entry: Sendable {
        var count = 0
        var surah = 0, ayah = 0
        var example = ""
    }

    var entries: [Wheel: [Character: Entry]] = [:]

    /// The letters round each wheel, its rules as unbroken arcs. The hamza stands where alif would: an alif
    /// is never the letter that follows.
    static func letters(_ wheel: Wheel) -> [(letter: Character, rule: Rule)] {
        func arc(_ letters: String, _ rule: Rule) -> [(Character, Rule)] { letters.filter { $0 != " " }.map { ($0, rule) } }
        switch wheel {
        case .noon: return arc("ء ه ع ح غ خ", .clear) + arc("ل ر", .merge) + arc("ي ن م و", .mergeNasal) + arc("ب", .turn) + arc("ت ث ج د ذ ز س ش ص ض ط ظ ف ق ك", .hide)
        case .meem: return arc("م", .mergeNasal) + arc("ب", .hide) + arc("ء ت ث ج ح خ د ذ ر ز س ش ص ض ط ظ ع غ ف ق ك ل ن ه و ي", .clear)
        case .laam: return arc("ت ث د ذ ر ز س ش ص ض ط ظ ل ن", .sun) + arc("ء ب غ ح ج ك و خ ف ع ق ي م ه", .moon)
        }
    }

    static func make(_ quran: [Surah]) -> RuleWheelBook {
        var book = RuleWheelBook()
        for surah in quran {
            for ayah in surah.ayahs { book.read(ayah.textHafs, surah: surah.id, ayah: ayah.id) }
        }
        return book
    }

    private struct Unit {
        var letter: UInt32
        let word: Int
        var vowel = false, tanween = false, shaddah = false, sukoon = false, maddah = false, silent = false
    }

    private mutating func read(_ text: String, surah: Int, ayah: Int) {
        let words = text.split { $0 == " " || $0 == "\u{00A0}" }.filter { $0 != "۞" }
        var units: [Unit] = []
        for (word, token) in words.enumerated() {
            for scalar in token.unicodeScalars {
                let value = scalar.value
                if (0x0621...0x064A).contains(value) || value == 0x0671 { units.append(Unit(letter: value, word: word)); continue }
                guard let last = units.indices.last else { continue }
                switch value {
                case 0x064E, 0x064F, 0x0650: units[last].vowel = true
                // The open tanweens of this text are written with U+0656, U+0657 and U+065E.
                case 0x064B, 0x064C, 0x064D, 0x0656, 0x0657, 0x065E: units[last].tanween = true
                // A small meem beside a vowel is a tanween before a baa; beside none it sits on a noon already bare.
                case 0x06E2, 0x06ED: if units[last].vowel { units[last].tanween = true }
                case 0x0651: units[last].shaddah = true
                // Not said, or (the small seen) parted from what follows by a pause.
                case 0x0652, 0x06DC: units[last].silent = true
                case 0x06E1: units[last].sukoon = true
                case 0x0653: units[last].maddah = true
                // A hamza with no seat rides on a tatweel.
                case 0x0654, 0x0655: if units[last].letter == 0x0640 { units[last].letter = 0x0621 }
                default: break
                }
            }
        }
        units.removeAll { $0.letter == 0x0640 }

        func note(_ wheel: Wheel, _ letter: Character, _ range: ClosedRange<Int>) {
            var entry = entries[wheel, default: [:]][letter] ?? Entry()
            entry.count += 1
            if entry.count == 1 {
                entry.surah = surah; entry.ayah = ayah
                entry.example = range.map { String(words[$0]) }.joined(separator: " ").filter { !"\u{06D6}\u{06D7}\u{06D8}\u{06D9}\u{06DA}\u{06DB}".contains($0) }
            }
            entries[wheel, default: [:]][letter] = entry
        }

        for (index, unit) in units.enumerated() {
            if unit.letter == 0x0671, units.indices.contains(index + 2), units[index + 1].letter == 0x0644 {
                let laam = units[index + 1], next = units[index + 2]
                guard laam.word == unit.word, next.word == unit.word else { continue }
                // Al-layl, alone, is written with its two laams as one (alladhee and its sisters, written the
                // same way, are words of their own, not a word with al- before it).
                if laam.shaddah, next.letter == 0x064A, next.sukoon { note(.laam, "ل", unit.word ... unit.word); continue }
                guard !laam.vowel, !laam.shaddah, let letter = Self.plain(next.letter) else { continue }
                // Allah's own name is not a word with al- before it: after its haa the word ends, or goes on to
                // the doubled meem of Allahumma. Al-lahw and al-lahab go on to another letter.
                if letter == "ل", units.indices.contains(index + 3), units[index + 3].letter == 0x0647, units[index + 3].vowel {
                    let after = units.indices.contains(index + 4) && units[index + 4].word == unit.word ? units[index + 4] : nil
                    if after == nil || after?.letter == 0x0645 && after?.shaddah == true { continue }
                }
                let rule = Self.rule(.laam, letter)
                if (rule == .sun && next.shaddah && !laam.sukoon) || (rule == .moon && laam.sukoon) { note(.laam, letter, unit.word ... unit.word) }
                continue
            }
            let bare = !unit.vowel && !unit.shaddah && !unit.maddah && !unit.silent
            let isNoon = unit.letter == 0x0646 && bare && !unit.tanween, isMeem = unit.letter == 0x0645 && bare && !unit.tanween
            guard isNoon || isMeem || unit.tanween else { continue }
            // The letter said next: past the alif or yaa a tanween's fatha sits on.
            var follow = index + 1
            if unit.tanween, units.indices.contains(follow), units[follow].word == unit.word { follow += 1 }
            guard units.indices.contains(follow) else { continue }
            let next = units[follow]
            // Before a hamzatul wasl the noon takes a kasra, and a sukoon is no more.
            guard next.letter != 0x0671, let letter = Self.plain(next.letter) else { continue }
            if isMeem {
                note(.meem, letter, unit.word ... next.word)
            } else {
                // In one word before yaa or waaw (dunyaa, sinwaan) the noon stays clear: not this arc's rule.
                if unit.word == next.word, letter == "ي" || letter == "و" { continue }
                note(.noon, letter, unit.word ... next.word)
            }
        }
    }

    static func rule(_ wheel: Wheel, _ letter: Character) -> Rule? {
        rules[wheel]?[letter]
    }

    private static let rules: [Wheel: [Character: Rule]] = Dictionary(uniqueKeysWithValues: Wheel.allCases.map { wheel in
        (wheel, Dictionary(uniqueKeysWithValues: letters(wheel).map { ($0.letter, $0.rule) }))
    })

    private static func plain(_ letter: UInt32) -> Character? {
        switch letter {
        case 0x0621, 0x0622, 0x0623, 0x0624, 0x0625, 0x0626, 0x0627: return "ء"
        case 0x0649: return "ي"
        case 0x0629: return "ت"
        default: return Unicode.Scalar(letter).map(Character.init)
        }
    }
}

// MARK: - The wheel

/// The 28 letters round the one they act on. Each letter's disc wears its rule's color, the bar behind it
/// is as long as the pair is common, and the letter last touched is read out below with an ayah.
struct RuleWheelView: View {
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let book: RuleWheelBook
    /// The one wheel a rule's own page shows; nil offers all three.
    let only: RuleWheelBook.Wheel?
    /// The one arc a lesson is about: the others stay in place, faded.
    let lit: RuleWheelBook.Rule?
    @Environment(\.appearance) private var appearance
    @State private var wheel: RuleWheelBook.Wheel
    @State private var chosen: [RuleWheelBook.Wheel: Character] = [.noon: "ب", .meem: "ب", .laam: "ش"]

    init(book: RuleWheelBook, only: RuleWheelBook.Wheel? = nil, lit: RuleWheelBook.Rule? = nil) {
        self.book = book
        self.only = only
        self.lit = lit
        _wheel = State(initialValue: only ?? .noon)
        if let only, let lit, let first = RuleWheelBook.letters(only).first(where: { $0.rule == lit }) {
            _chosen = State(initialValue: [only: first.letter])
        }
    }

    private func isLit(_ rule: RuleWheelBook.Rule) -> Bool { lit == nil || lit == rule }

    var body: some View {
        let letters = RuleWheelBook.letters(wheel)
        let entries = book.entries[wheel] ?? [:]
        let top = Double(entries.values.map(\.count).max() ?? 1)
        VStack(spacing: 14) {
            if only == nil {
                Picker(String(localized: "The wheel"), selection: $wheel) {
                    ForEach(RuleWheelBook.Wheel.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            HeightFromWidth(height: { min($0, 350) }) {
                GeometryReader { geometry in
                    let side = min(geometry.size.width, 350), middle = CGPoint(x: side / 2, y: side / 2)
                    let ring = side * 0.335, disc = side * 0.074
                    let spots = letters.indices.map { index -> PictureSpot<Int> in
                        let angle = (Double(index) / Double(letters.count) - 0.25) * 2 * .pi
                        return PictureSpot(id: index, frame: CGRect(x: middle.x + cos(angle) * ring - disc / 2, y: middle.y + sin(angle) * ring - disc / 2, width: disc, height: disc), corner: disc / 2)
                    }
                    ZStack(alignment: .topLeading) {
                        Canvas { context, _ in
                            for (index, entry) in letters.enumerated() {
                                let angle = (Double(index) / Double(letters.count) - 0.25) * 2 * .pi
                                let share = (Double(entries[entry.letter]?.count ?? 0) / top).squareRoot()
                                let reach = ring + disc / 2 + 3 + (side / 2 - ring - disc / 2 - 4) * CGFloat(share)
                                var bar = Path()
                                bar.move(to: CGPoint(x: middle.x + cos(angle) * (ring + disc / 2 + 3), y: middle.y + sin(angle) * (ring + disc / 2 + 3)))
                                bar.addLine(to: CGPoint(x: middle.x + cos(angle) * reach, y: middle.y + sin(angle) * reach))
                                context.stroke(bar, with: .color(entry.rule.color.opacity(isLit(entry.rule) ? 0.85 : 0.18)), style: StrokeStyle(lineWidth: side * 0.022, lineCap: .round))
                                if chosen[wheel] == entry.letter {
                                    var spoke = Path()
                                    spoke.move(to: CGPoint(x: middle.x + cos(angle) * side * 0.17, y: middle.y + sin(angle) * side * 0.17))
                                    spoke.addLine(to: CGPoint(x: middle.x + cos(angle) * (ring - disc / 2 - 2), y: middle.y + sin(angle) * (ring - disc / 2 - 2)))
                                    context.stroke(spoke, with: .color(entry.rule.color), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                                }
                            }
                        }
                        ForEach(letters.indices, id: \.self) { index in
                            let entry = letters[index], held = chosen[wheel] == entry.letter, on = held || isLit(entry.rule)
                            Circle()
                                .fill(entry.rule.color.opacity(held ? 1 : on ? 0.22 : 0.06))
                                .overlay(Circle().strokeBorder(entry.rule.color.opacity(on ? 1 : 0.25), lineWidth: 1))
                                .overlay(glyph(String(entry.letter), size: disc * 0.62, color: held ? .white : .primary.opacity(on ? 1 : 0.5)).insidePicture())
                                .frame(width: disc, height: disc)
                                .position(x: spots[index].frame.midX, y: spots[index].frame.midY)
                        }
                        Circle()
                            .fill(appearance.accent.opacity(0.16))
                            .overlay(glyph(wheel.letter, size: side * 0.15, color: appearance.accent).insidePicture())
                            .frame(width: side * 0.32, height: side * 0.32)
                            .position(middle)
                        PictureScrub<Int>(find: { point in
                            // Anywhere along a letter's spoke is that letter.
                            let dx = point.x - middle.x, dy = point.y - middle.y
                            guard hypot(dx, dy) > side * 0.17, hypot(dx, dy) < side * 0.56 else { return nil }
                            var turn = atan2(dy, dx) / (2 * .pi) + 0.25
                            if turn < 0 { turn += 1 }
                            let index = Int((turn * Double(letters.count)).rounded()) % letters.count
                            return spots[index]
                        }, callout: { _ in nil }, tap: { chosen[wheel] = letters[$0].letter }, reached: { chosen[wheel] = letters[$0].letter }, ringed: false)
                    }
                    .frame(width: side, height: side)
                    .frame(maxWidth: .infinity)
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)

            panel(entries)
            legend(letters)
        }
    }

    private func glyph(_ text: String, size: CGFloat, color: Color) -> some View {
        Text(verbatim: text)
            .font(.arabic(dottedArabicFace(appearance.islamArabicFontName), size: size))
            .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
            .foregroundStyle(color)
            .fixedSize()
    }

    @ViewBuilder
    private func panel(_ entries: [Character: RuleWheelBook.Entry]) -> some View {
        let letter = chosen[wheel] ?? "ب"
        if let rule = RuleWheelBook.rule(wheel, letter) {
            let entry = entries[letter]
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Circle().fill(rule.color).frame(width: 9, height: 9)
                    Text(rule.title).font(.subheadline.weight(.semibold))
                    Spacer(minLength: 8)
                    QuotedArabicText(rule.arabic, .subheadline)
                }
                if let entry, !entry.example.isEmpty {
                    Text(verbatim: entry.example)
                        .font(.custom(Settings.shared.quranArabicFontName(for: nil), size: 27, relativeTo: .title2))
                        .arabicFontDesign(custom: true)
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .frame(maxWidth: .infinity)
                    HStack {
                        Text(String(localized: "Quran \(entry.surah):\(entry.ayah)"))
                        Spacer(minLength: 8)
                        Text(String(localized: "\(entry.count) times in the Quran"))
                    }
                    .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("Never in the Quran")
                        .font(.caption).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(rule.color.opacity(0.12)))
        }
    }

    private func legend(_ letters: [(letter: Character, rule: RuleWheelBook.Rule)]) -> some View {
        let entries = book.entries[wheel] ?? [:]
        var rules: [(rule: RuleWheelBook.Rule, count: Int, times: Int)] = []
        for entry in letters {
            let times = entries[entry.letter]?.count ?? 0
            if let index = rules.firstIndex(where: { $0.rule == entry.rule }) {
                rules[index].count += 1
                rules[index].times += times
            } else {
                rules.append((entry.rule, 1, times))
            }
        }
        return VStack(alignment: .leading, spacing: 6) {
            ForEach(rules.filter { isLit($0.rule) }, id: \.rule) { one in
                HStack(spacing: 8) {
                    Circle().fill(one.rule.color).frame(width: 8, height: 8)
                    Text(one.rule.title)
                    Spacer(minLength: 8)
                    Text((one.count == 1 ? String(localized: "1 letter") : String(localized: "\(one.count) letters"))
                         + " · " + String(localized: "\(one.times) times")).monospacedDigit()
                        .multilineTextAlignment(.trailing)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }
}

// MARK: - The madds

/// Each madd as its length against a ruler of six counts: solid for the shortest it is held, pale as far
/// as it may be. A tap counts it out, one beat after another.
struct MaddRuler: View {
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    /// The madds a lesson is about, by id; nil draws all six.
    var only: [String]? = nil

    private struct Madd: Identifiable {
        let id: String
        let name: String
        let word: String
        let when: String
        let least: Int
        let most: Int
        let length: String
        let category: TajweedLegendCategory
    }

    private static let madds: [Madd] = [
        Madd(id: "natural", name: String(localized: "Natural"), word: "قَالَ", when: String(localized: "nothing after it"), least: 2, most: 2, length: String(localized: "2 counts"), category: .maddNatural),
        Madd(id: "badal", name: String(localized: "Badal"), word: "ءَامَنُواْ", when: String(localized: "a hamzah before it"), least: 2, most: 2, length: String(localized: "2 counts"), category: .maddNatural),
        Madd(id: "munfasil", name: String(localized: "Munfasil"), word: "إِنَّآ أَعۡطَيۡنَٰكَ", when: String(localized: "a hamzah in the next word"), least: 2, most: 5, length: String(localized: "2, 4 or 5 counts"), category: .maddSeparated),
        Madd(id: "muttasil", name: String(localized: "Muttasil"), word: "ٱلسَّمَآءِ", when: String(localized: "a hamzah in the same word"), least: 4, most: 5, length: String(localized: "4 or 5 counts"), category: .maddConnected),
        Madd(id: "aarid", name: String(localized: "\u{2018}AariD"), word: "ٱلۡعَٰلَمِينَ", when: String(localized: "stopping on the word"), least: 2, most: 6, length: String(localized: "2, 4 or 6 counts"), category: .maddSukoon),
        Madd(id: "laazim", name: String(localized: "Laazim"), word: "ٱلضَّآلِّينَ", when: String(localized: "a fixed sukoon after it"), least: 6, most: 6, length: String(localized: "6 counts"), category: .maddNecessary),
    ]

    @State private var playing: String?
    @State private var beat = 0
    @State private var run: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 12) {
            ForEach(Self.madds.filter { only?.contains($0.id) ?? true }) { madd in
                Button { count(madd) } label: { row(madd) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(madd.name), \(madd.when)")
                    .accessibilityValue(madd.length.localizedDigits)
            }
        }
        .onDisappear { run?.cancel() }
    }

    private func row(_ madd: Madd) -> some View {
        let on = playing == madd.id, color = madd.category.color
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(madd.name).font(.subheadline.weight(.semibold))
                    Text(madd.when).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Text(verbatim: madd.word)
                    .font(.custom(Settings.shared.quranArabicFontName(for: nil), size: 22, relativeTo: .title3))
                    .arabicFontDesign(custom: true)
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
            HStack(spacing: 4) {
                ForEach(1 ... 6, id: \.self) { index in
                    let solid = index <= madd.least, allowed = index <= madd.most
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(on && index <= beat ? color : solid ? color.opacity(on ? 0.25 : 1) : allowed ? color.opacity(0.25) : Color.primary.opacity(0.05))
                        .frame(height: 16)
                        .overlay {
                            if allowed {
                                Text(verbatim: index.formatted())
                                    .font(.system(size: 10, weight: .bold)).monospacedDigit()
                                    .foregroundStyle((on && index <= beat) || (solid && !on) ? Color.white : Color.primary.opacity(0.65))
                                    .shadow(color: .black.opacity((on && index <= beat) || (solid && !on) ? 0.45 : 0), radius: 1)
                            }
                        }
                }
            }
            Text(madd.length.localizedDigits).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }

    /// One count is about the time a finger takes to fold or open, unhurried.
    private func count(_ madd: Madd) {
        run?.cancel()
        playing = madd.id
        beat = 0
        run = Task { @MainActor in
            for next in 1 ... madd.most {
                withAnimation(.easeOut(duration: 0.12)) { beat = next }
                Settings.shared.hapticFeedback()
                try? await Task.sleep(nanoseconds: 480_000_000)
                if Task.isCancelled { return }
            }
            withAnimation(.easeOut(duration: 0.3)) { playing = nil; beat = 0 }
        }
    }
}

// MARK: - Madd laazim, counted out

/// Madd laazim past its six counts: what the letter AFTER the long vowel is held for (Abu, 2026-12-25: "the
/// alif madd is 6 counts then there's a jump and how long do u hold the next letter? Especially for like alif
/// laam meem like alif laaaaaa mmm mmmeeem"). The six counts are the vowel's alone; the next letter gets only
/// what it always gets: once for a plain letter, a press for a doubled one, a ghunnah of two for a doubled
/// meem or noon. A numbered box is one count, a pale box a letter said once. A tap counts a line out.
struct MaddLaazimCounts: View {
    private struct Part: Identifiable {
        let id: Int
        /// The sound in Latin letters, as it is said.
        let sound: String
        /// Counts held: 0 for a letter that is only said.
        let counts: Int
        /// The rule whose colour the counts take: nil for a letter that is only said.
        var category: TajweedLegendCategory? = nil

        var boxes: Int { max(counts, 1) }
    }

    private struct Line: Identifiable {
        let id: String
        let name: String
        let when: String
        let word: String
        let parts: [Part]
        let length: String

        /// Where each part's first box sits in the line's count.
        var starts: [Int] {
            var next = 0
            return parts.map { part in
                defer { next += part.boxes }
                return next
            }
        }
    }

    private static let lines: [Line] = [
        Line(id: "alm", name: "Alif Lām Mīm", when: String(localized: "the m of lām joins the m of mīm"), word: "\u{0627}\u{0644}\u{0653}\u{0645}\u{0653}",
             parts: [Part(id: 0, sound: "a-lif", counts: 0), Part(id: 1, sound: "lā", counts: 6, category: .maddNecessary),
                     Part(id: 2, sound: "mm", counts: 2, category: .generalGhunnah), Part(id: 3, sound: "mī", counts: 6, category: .maddNecessary),
                     Part(id: 4, sound: "m", counts: 0)],
             length: String(localized: "No madd, then 6, a ghunnah of 2, and 6")),
        Line(id: "qaf", name: "Qāf", when: String(localized: "a plain letter follows"), word: "\u{0642}\u{0653}",
             parts: [Part(id: 0, sound: "qā", counts: 6, category: .maddNecessary), Part(id: 1, sound: "f", counts: 0)],
             length: String(localized: "6 counts, then the f is said once")),
        Line(id: "dalleen", name: "aḍ-ḍāllīn", when: String(localized: "a doubled letter follows"),
             word: "\u{0671}\u{0644}\u{0636}\u{0651}\u{064E}\u{0627}\u{0653}\u{0644}\u{0651}\u{0650}\u{064A}\u{0646}\u{064E}",
             parts: [Part(id: 0, sound: "aḍ", counts: 0), Part(id: 1, sound: "ḍā", counts: 6, category: .maddNecessary),
                     Part(id: 2, sound: "ll", counts: 0), Part(id: 3, sound: "īn", counts: 0)],
             length: String(localized: "6 counts, then the doubled l is pressed, not held")),
        Line(id: "tammah", name: "aṭ-ṭāmmah", when: String(localized: "a doubled m follows"),
             word: "\u{0671}\u{0644}\u{0637}\u{0651}\u{064E}\u{0627}\u{0653}\u{0645}\u{0651}\u{064E}\u{0629}\u{064F}",
             parts: [Part(id: 0, sound: "aṭ", counts: 0), Part(id: 1, sound: "ṭā", counts: 6, category: .maddNecessary),
                     Part(id: 2, sound: "mm", counts: 2, category: .generalGhunnah), Part(id: 3, sound: "ah", counts: 0)],
             length: String(localized: "6 counts, then a ghunnah of 2")),
    ]

    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @State private var playing: String?
    /// How many boxes of the line being counted are lit, across all its parts.
    @State private var lit = 0
    @State private var run: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 14) {
            ForEach(Self.lines) { line in
                Button { count(line) } label: { row(line) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(line.name), \(line.when)")
                    .accessibilityValue(line.length.localizedDigits)
            }
        }
        .onDisappear { run?.cancel() }
    }

    private func row(_ line: Line) -> some View {
        let on = playing == line.id
        let starts = line.starts
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(marked: line.name).font(.subheadline.weight(.semibold))
                    Text(line.when).font(.caption).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Text(verbatim: line.word)
                    .font(.custom(Settings.shared.quranArabicFontName(for: nil), size: 22, relativeTo: .title3))
                    .arabicFontDesign(custom: true)
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
            WeightedRow(weights: line.parts.map { CGFloat($0.boxes) }) {
                ForEach(line.parts) { part in
                    VStack(spacing: 3) {
                        Text(marked: part.sound)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(part.category == nil ? Color.secondary : Color.primary)
                            .lineLimit(1).minimumScaleFactor(0.6)
                        HStack(spacing: 3) {
                            ForEach(0 ..< part.boxes, id: \.self) { index in
                                box(part, index: index, isLit: on && starts[part.id] + index < lit, counting: on)
                            }
                        }
                    }
                }
            }
            Text(line.length.localizedDigits).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
    }

    private func box(_ part: Part, index: Int, isLit: Bool, counting: Bool) -> some View {
        let color = part.category?.color ?? Color.primary.opacity(0.35)
        let held = part.category != nil
        let strong = held && (isLit || !counting)
        return RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(held ? color.opacity(strong ? 1 : 0.25) : Color.primary.opacity(isLit ? 0.3 : 0.07))
            .frame(height: 16)
            .overlay {
                if held {
                    Text(verbatim: (index + 1).formatted())
                        .font(.system(size: 10, weight: .bold)).monospacedDigit()
                        .foregroundStyle(strong ? Color.white : Color.primary.opacity(0.65))
                        .shadow(color: .black.opacity(strong ? 0.45 : 0), radius: 1)
                }
            }
    }

    /// One count is about the time a finger takes to fold or open, unhurried (`MaddRuler`); a letter that is
    /// only said passes in half of one.
    private func count(_ line: Line) {
        run?.cancel()
        playing = line.id
        lit = 0
        run = Task { @MainActor in
            for part in line.parts {
                for _ in 0 ..< part.boxes {
                    withAnimation(.easeOut(duration: 0.12)) { lit += 1 }
                    if part.counts > 0 { Settings.shared.hapticFeedback() }
                    try? await Task.sleep(nanoseconds: part.counts > 0 ? 480_000_000 : 240_000_000)
                    if Task.isCancelled { return }
                }
            }
            withAnimation(.easeOut(duration: 0.3)) { playing = nil; lit = 0 }
        }
    }
}

/// Children side by side, each as wide as its share of `weights`: a part held six counts is six times the
/// width of a letter that is only said, so one box is one width all along the line.
private struct WeightedRow: Layout {
    let weights: [CGFloat]
    var spacing: CGFloat = 5

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 300
        let widths = widths(in: width)
        var height: CGFloat = 0
        for (index, view) in subviews.enumerated() where index < widths.count {
            height = max(height, view.sizeThatFits(ProposedViewSize(width: widths[index], height: nil)).height)
        }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let widths = widths(in: bounds.width)
        var x = bounds.minX
        for (index, view) in subviews.enumerated() where index < widths.count {
            view.place(at: CGPoint(x: x, y: bounds.maxY), anchor: .bottomLeading,
                       proposal: ProposedViewSize(width: widths[index], height: bounds.height))
            x += widths[index] + spacing
        }
    }

    private func widths(in width: CGFloat) -> [CGFloat] {
        let total = max(weights.reduce(0, +), 1)
        let room = max(width - spacing * CGFloat(max(weights.count - 1, 0)), 0)
        return weights.map { room * $0 / total }
    }
}

// MARK: - Two letters side by side

/// Two letters on the five scales every letter stands on, and the extra qualities each has: where the two
/// dots part is what tells the letters apart.
struct LetterCompare: View {
    @Environment(\.appearance) private var appearance
    @State private var a = "س"
    @State private var b = "ص"

    private struct Scale: Identifiable {
        let id: String
        let low: LetterFamily
        let middle: LetterFamily?
        let high: LetterFamily
    }

    private static let scales: [Scale] = [
        Scale(id: "breath", low: LetterTraits.hams, middle: nil, high: LetterTraits.jahr),
        Scale(id: "sound", low: LetterTraits.rakhawah, middle: LetterTraits.tawassut, high: LetterTraits.shiddah),
        Scale(id: "tongue", low: LetterTraits.istifal, middle: nil, high: LetterTraits.istila),
        Scale(id: "clamp", low: LetterTraits.infitah, middle: nil, high: LetterTraits.itbaq),
    ]
    private static let extras: [LetterFamily] = [LetterTraits.safeer, LetterTraits.qalqalah, LetterTraits.leen, LetterTraits.inhiraf,
                                                 LetterTraits.takreer, LetterTraits.tafashshi, LetterTraits.istitalah, LetterTraits.ghunnah]
    /// Pairs people mix up, for the shuffle.
    private static let pairs: [(String, String)] = [("س", "ص"), ("ت", "ط"), ("د", "ض"), ("ذ", "ظ"), ("ك", "ق"), ("ه", "ح"), ("ء", "ع"), ("ث", "س"), ("ز", "ذ"), ("غ", "خ"), ("ض", "ظ")]

    private var colorA: Color { DataPalette.categorical(0) }
    private var colorB: Color { DataPalette.categorical(1) }

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                picker($a, color: colorA)
                Button {
                    Settings.shared.hapticFeedback()
                    let next = Self.pairs.filter { $0.0 != a || $0.1 != b }.randomElement() ?? Self.pairs[0]
                    withAnimation(.easeInOut(duration: 0.3)) { a = next.0; b = next.1 }
                } label: {
                    Image(systemName: "shuffle").font(.body.weight(.semibold)).foregroundStyle(appearance.accent).frame(width: 44, height: 44)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(String(localized: "Another pair"))
                picker($b, color: colorB)
            }

            VStack(spacing: 14) {
                ForEach(Self.scales) { scale(for: $0) }
            }

            HStack(alignment: .top, spacing: 10) {
                extra(a, color: colorA)
                extra(b, color: colorB)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func place(_ letter: String, on scale: Scale) -> CGFloat {
        if let middle = scale.middle, middle.letters.contains(letter) { return 0.5 }
        return scale.high.letters.contains(letter) ? 1 : 0
    }

    private func picker(_ letter: Binding<String>, color: Color) -> some View {
        Menu {
            Picker("", selection: letter) {
                ForEach(LetterTraits.alphabet, id: \.self) { glyph in
                    Text(verbatim: "\(glyph)  \(LetterTraits.letterData(for: glyph)?.displayName ?? "")".interfaceParagraph).tag(glyph)
                }
            }
        } label: {
            HStack(spacing: 6) {
                Text(verbatim: letter.wrappedValue)
                    .font(.arabic(dottedArabicFace(appearance.islamArabicFontName), size: 34))
                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                    .fixedSize()
                    .frame(height: 46)
                Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.bold)).foregroundStyle(.secondary)
            }
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(color.opacity(0.13)))
        }
    }

    private func scale(for scale: Scale) -> some View {
        let atA = place(a, on: scale), atB = place(b, on: scale), same = atA == atB
        return VStack(spacing: 5) {
            HStack {
                Text(scale.low.displayMeaning)
                Spacer(minLength: 4)
                if let middle = scale.middle { Text(middle.displayMeaning).foregroundStyle(.tertiary); Spacer(minLength: 4) }
                Text(scale.high.displayMeaning)
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
            GeometryReader { geometry in
                let width = geometry.size.width - 24
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.10)).frame(height: 5).frame(maxHeight: .infinity)
                    if !same {
                        Capsule().fill(Color.primary.opacity(0.28))
                            .frame(width: width * abs(atA - atB), height: 5)
                            .offset(x: 12 + width * min(atA, atB))
                    }
                    Circle().fill(colorA).frame(width: 16, height: 16).offset(x: 4 + width * atA - (same ? 6 : 0))
                    Circle().fill(colorB).frame(width: 16, height: 16).offset(x: 4 + width * atB + (same ? 6 : 0))
                }
            }
            .frame(height: 18)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(scale.low.displayMeaning), \(scale.high.displayMeaning)")
        .accessibilityValue("\(a): \(name(atA, scale)), \(b): \(name(atB, scale))")
    }

    private func name(_ place: CGFloat, _ scale: Scale) -> String {
        place == 1 ? scale.high.displayMeaning : place == 0 ? scale.low.displayMeaning : scale.middle?.displayMeaning ?? ""
    }

    private func extra(_ letter: String, color: Color) -> some View {
        let has = Self.extras.filter { $0.letters.contains(letter) }
        return VStack(alignment: .leading, spacing: 4) {
            Text(has.isEmpty ? String(localized: "No quality of its own") : String(localized: "And of its own"))
                .font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(has) { family in
                Text(verbatim: "\(family.displayName)\(AppLanguage.isArabicScript ? "،" : ",") \(family.displayMeaning.localizedLowercase)".interfaceParagraph).font(.caption.weight(.semibold))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(color.opacity(0.10)))
    }
}

// MARK: - The stop signs

/// The mushaf's stop signs as road signs, from stop to read on, with how many the Hafs text holds.
struct StopSignRoad: View {
    let counts: [String: Int]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let colors: [String: Color] = [
        "mandatory": DataPalette.categorical(7), "preferred": DataPalette.categorical(1), "permissible": DataPalette.categorical(3),
        "preferContinue": DataPalette.categorical(5), "stopAtOne": DataPalette.categorical(6), "shortPause": DataPalette.categorical(0),
    ]
    private static let shown = ["mandatory", "preferred", "permissible", "preferContinue", "stopAtOne", "shortPause"]

    var body: some View {
        SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 1 : 3, spacing: 8) {
            ForEach(StopSignInfo.all.filter { Self.shown.contains($0.key) }) { sign in
                // A tap says what the sign asks, with the sign in an ayah.
                ExplainButton(term: .sign(sign.key)) { tile(sign) }
            }
        }
    }

    private func tile(_ sign: StopSignInfo) -> some View {
        let color = Self.colors[sign.key] ?? .gray
        return VStack(spacing: 7) {
            ZStack {
                if sign.key == "mandatory" {
                    StopOctagon().fill(color)
                    StopOctagon().stroke(.white, lineWidth: 2).padding(4)
                } else if sign.key == "preferContinue" || sign.key == "stopAtOne" {
                    Circle().fill(color)
                    Circle().stroke(.white, lineWidth: 2).padding(4)
                } else {
                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(color).rotationEffect(.degrees(45)).padding(7)
                    RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(.white, lineWidth: 2).rotationEffect(.degrees(45)).padding(11)
                }
                Text(verbatim: sign.symbol)
                    .font(.arabic(Settings.hafsUthmaniProseFontName, size: 20))
                    .arabicFontDesign(custom: true)
                    .foregroundStyle(.white)
                    .fixedSize()
            }
            .frame(width: 58, height: 58)
            Text(sign.gist).font(.caption.weight(.semibold)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Text((counts[sign.key] ?? 0).formatted()).font(.caption2).monospacedDigit().foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, 10).padding(.horizontal, 5)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.05)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(sign.title)
        .accessibilityValue("\(sign.gist), \((counts[sign.key] ?? 0).formatted())")
    }

    /// The signs the Hafs text of this app prints. The triplets come in twos, a pair to a place; the pause is
    /// Hafs's four, since the small seen is also written over a Saad it has nothing to do with.
    static func count(_ quran: [Surah]) -> [String: Int] {
        var marks: [UInt32: Int] = [:]
        for surah in quran { for ayah in surah.ayahs { for scalar in ayah.textHafs.unicodeScalars where (0x06D6...0x06DB).contains(scalar.value) { marks[scalar.value, default: 0] += 1 } } }
        return ["mandatory": marks[0x06D8] ?? 0, "preferred": marks[0x06D7] ?? 0, "permissible": marks[0x06DA] ?? 0,
                "preferContinue": marks[0x06D6] ?? 0, "stopAtOne": (marks[0x06DB] ?? 0) / 2, "shortPause": 4]
    }

    private struct StopOctagon: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            for step in 0 ..< 8 {
                let angle = (Double(step) + 0.5) / 8 * 2 * .pi
                let point = CGPoint(x: rect.midX + cos(angle) * rect.width * 0.53, y: rect.midY + sin(angle) * rect.height * 0.53)
                step == 0 ? path.move(to: point) : path.addLine(to: point)
            }
            path.closeSubpath()
            return path
        }
    }
}

// MARK: - The plate

/// The wheel in miniature, for the door on Tajweed Foundations.
struct RuleWheelPlate: View {
    @Environment(\.appearance) private var appearance

    var body: some View {
        let letters = RuleWheelBook.letters(.noon)
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height) + 8, middle = CGPoint(x: geometry.size.width / 2, y: geometry.size.height / 2)
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in
                    for (index, entry) in letters.enumerated() {
                        let angle = (Double(index) / Double(letters.count) - 0.25) * 2 * .pi
                        let point = CGPoint(x: middle.x + cos(angle) * side * 0.43, y: middle.y + sin(angle) * side * 0.43)
                        context.fill(Path(ellipseIn: CGRect(x: point.x - 2.1, y: point.y - 2.1, width: 4.2, height: 4.2)), with: .color(entry.rule.color))
                    }
                }
                Text(verbatim: "ن")
                    .font(.arabic(Settings.hafsUthmaniProseFontName, size: 22))
                    .arabicFontDesign(custom: true)
                    .foregroundStyle(appearance.accent)
                    .fixedSize()
                    .position(middle)
            }
        }
    }
}

// MARK: - The page

struct TajweedPicturesView: View {
    @Environment(\.appearance) private var appearance
    @State private var book = TajweedPicturesView.kept.ifMade(0)?.wheel
    @State private var signs = TajweedPicturesView.kept.ifMade(0)?.signs ?? [:]
    @State private var names = QuranData.shared.quran.map(\.displayName)
    @State private var vocabulary: QuranVocabulary? = QuranVocabularyStore.shared.ifLoaded
    @State private var rule = TajweedLegendCategory.qalqalah

    /// Counted from the whole text, kept for the session (`StatsCount`).
    private struct Counts {
        let wheel: RuleWheelBook
        let signs: [String: Int]
    }

    private static let kept = StatsCount<Int, Counts>()

    /// Counted ahead of the page, for its door.
    static func warm() async {
        _ = await counted(.utility)
        _ = await Task.detached(priority: .utility) { QuranVocabularyStore.shared.load() }.value
    }

    private static func counted(_ priority: TaskPriority) async -> Counts {
        QuranData.shared.ensureLoading()
        await QuranData.shared.waitUntilCoreLoaded()
        let quran = QuranData.shared.quran
        return await kept.counted(0, priority: priority) { Counts(wheel: RuleWheelBook.make(quran), signs: StopSignRoad.count(quran)) }
    }

    var body: some View {
        List {
            Group {
                SceneSection(scene: "mihrab")
                if let book {
                    Section {
                        DataChartBlock(title: String(localized: "What the next letter does"), note: String(localized: "Touch a letter. The bar behind it is how often the two meet in the Quran.")) {
                            RuleWheelView(book: book)
                        }
                    } header: {
                        ResourceSectionHeader(String(localized: "THE RULE WHEEL"), icon: "circle.dotted")
                    }
                }

                Section {
                    DataChartBlock(title: String(localized: "How long each madd is held"), note: String(localized: "Tap a madd to count it out. Solid is its shortest, pale as far as it may go. Keep one length through a whole recitation.")) {
                        MaddRuler()
                    }
                } header: {
                    ResourceSectionHeader(String(localized: "THE MADDS"), icon: "metronome")
                }

                Section {
                    DataChartBlock(title: String(localized: "What tells two letters apart"), note: String(localized: "Where the two dots part, the letters differ. Pick any two, or shuffle the pairs people mix up.")) {
                        LetterCompare()
                    }
                } header: {
                    ResourceSectionHeader(String(localized: "TWO LETTERS SIDE BY SIDE"), icon: "arrow.left.arrow.right")
                }

                if !signs.isEmpty {
                    Section {
                        DataChartBlock(title: String(localized: "The signs on the road"), note: String(localized: "From stop to read on, with how many the Hafs text has of each.")) {
                            StopSignRoad(counts: signs)
                        }
                    } header: {
                        ResourceSectionHeader(String(localized: "THE STOP SIGNS"), icon: "signpost.right")
                    }
                }

                if let vocabulary, vocabulary.tajweedBySurah.count == 114, names.count == 114 { gathering(vocabulary) }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "tajweedFoundations")
        .navigationTitle(String(localized: "Tajweed in Pictures"))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if vocabulary == nil { vocabulary = await QuranVocabularyStore.shared.loaded() }
            guard book == nil || names.isEmpty else { return }
            let counted = await Self.counted(.userInitiated)
            names = QuranData.shared.quran.map(\.displayName)
            withAnimation(.easeOut(duration: 0.25)) { book = counted.wheel; signs = counted.signs }
        }
    }

    private func gathering(_ vocabulary: QuranVocabulary) -> some View {
        let index = vocabulary.tajweed.firstIndex { $0.category == rule } ?? 0
        let counts = vocabulary.tajweedBySurah.map { $0.indices.contains(index) ? $0[index] : 0 }
        // The mushaf's own count of each surah's words, the one its facts and Quran Stats print; the corpus
        // joins and splits a few words and was one off in seven surahs.
        let mushaf = QuranData.shared.quran.map(\.wordCount)
        let words = mushaf.count == vocabulary.surahs.count ? mushaf : vocabulary.surahs.map(\.words)
        let rates = counts.indices.map { Double(counts[$0]) / Double(max(words[$0], 1)) }
        let top = rates.indices.max { rates[$0] < rates[$1] } ?? 0
        return Section {
            DataChartBlock(title: String(localized: "Where a rule gathers"),
                           note: String(localized: "Marks for every hundred words of each surah, al-Fatihah at the right. \(names[top]) has the most: \(counts[top]) in \(words[top]) words.")) {
                VStack(spacing: 14) {
                    PicturePicker(title: rule.englishTitle, color: rule.color, options: vocabulary.tajweed.map { ($0.category, $0.category.englishTitle) }, selection: $rule)
                    SurahColumns(values: rates, color: rule.color, label: String(localized: "Where a rule gathers")) { surah in
                        DataCallout("\(surah + 1). \(names[surah])", value: String(localized: "\(counts[surah]) in \(words[surah]) words"))
                    }
                }
            }

            NavigationLink(destination: LazyDestination { TajweedRuleFrequencyView() }) {
                TajweedLinkLabel(systemImage: "chart.bar.fill", title: String(localized: "How Often Each Rule Comes"),
                                 caption: String(localized: "Five rules are most of the colors on every page"))
            }
        } header: {
            ResourceSectionHeader(String(localized: "ACROSS THE QURAN"), icon: "book.closed")
        }
    }
}
#endif
