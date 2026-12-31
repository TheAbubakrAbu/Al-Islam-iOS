#if os(iOS)
import SwiftUI

// Arabic Grammar in pictures (Abu, 2026-12-16: "as much as u can artwork graphics diagrams charts"): the
// three kinds of word as a ring, a surah with every word in its kind's color, all 114 surahs by how much of
// each they hold, who the verbs speak of and when, and the little words that hold it all together. Counted
// when the page opens, from the word grammar the reader's word card shows (the Quranic Arabic Corpus).

// MARK: - Counting

/// The three kinds every Arabic word is one of.
enum WordKind: String, CaseIterable, Identifiable {
    case ism, fil, harf

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ism: return String(localized: "grammar.picture.ism", defaultValue: "Ism, a noun")
        case .fil: return String(localized: "grammar.picture.fil", defaultValue: "Fiʿl, a verb")
        case .harf: return String(localized: "grammar.picture.harf", defaultValue: "Ḥarf, a particle")
        }
    }

    var arabic: String {
        switch self {
        case .ism: return "اِسم"
        case .fil: return "فِعل"
        case .harf: return "حَرف"
        }
    }

    var color: Color {
        switch self {
        case .ism: return DataPalette.categorical(0)
        case .fil: return DataPalette.categorical(1)
        case .harf: return DataPalette.categorical(2)
        }
    }

    /// The corpus's tag for a word's core, as one of the three. A question or condition word is a noun
    /// (who, how, when) or a harf (is it, if), told apart by the word itself. Nil for the letters that open
    /// some surahs, which are none of them.
    static func of(tag: String, word: String) -> WordKind? {
        switch tag {
        case "V": return .fil
        case "N", "PN", "ADJ", "PRON", "REL", "DEM", "T", "LOC", "IMPN": return .ism
        case "INTG", "COND": return ["إن", "لو", "لولا", "هل", "أما", "إلم", "إما"].contains(word) ? .harf : .ism
        case "INL": return nil
        default: return .harf
        }
    }
}

struct GrammarBook: Sendable {
    struct SurahKinds: Identifiable, Sendable {
        let id: Int
        let name: String
        var counts: [WordKind: Int] = [:]
        var total: Int { counts.values.reduce(0, +) }
        func share(_ kind: WordKind) -> Double { Double(counts[kind] ?? 0) / Double(max(total, 1)) }
    }

    /// A little word: how it is written, its plain meaning, how often it comes.
    struct Little: Identifiable, Sendable {
        let id: String
        let word: String
        let meaning: String
        let joined: Bool
        var count: Int
    }

    var surahs: [SurahKinds] = []
    /// Verbs by the corpus's person code: "3MS", "2MP", "1P".
    var persons: [String: Int] = [:]
    var littles: [Little] = []

    func total(_ kind: WordKind) -> Int { surahs.reduce(0) { $0 + ($1.counts[kind] ?? 0) } }
    var words: Int { surahs.reduce(0) { $0 + $1.total } }

    private static let little: [(id: String, word: String, meaning: String, joined: Bool)] = [
        ("w", "وَ", String(localized: "grammar.little.wa", defaultValue: "and"), true),
        ("Al", "ٱلۡ", String(localized: "grammar.little.al", defaultValue: "the"), true),
        ("l", "لِ", String(localized: "grammar.little.li", defaultValue: "for, surely"), true),
        ("min", "مِنۡ", String(localized: "grammar.little.min", defaultValue: "from"), false),
        ("f", "فَ", String(localized: "grammar.little.fa", defaultValue: "so, then"), true),
        ("bi", "بِ", String(localized: "grammar.little.bi", defaultValue: "with, by"), true),
        ("la", "لَا", String(localized: "grammar.little.laa", defaultValue: "not, do not"), false),
        ("fi", "فِي", String(localized: "grammar.little.fee", defaultValue: "in"), false),
        ("inna", "إِنَّ", String(localized: "grammar.little.inna", defaultValue: "indeed"), false),
        ("ala", "عَلَىٰ", String(localized: "grammar.little.alaa", defaultValue: "upon"), false),
        ("ila", "إِلَىٰ", String(localized: "grammar.little.ilaa", defaultValue: "to"), false),
        ("ma", "مَا", String(localized: "grammar.little.maa", defaultValue: "not"), false),
        ("illa", "إِلَّا", String(localized: "grammar.little.illaa", defaultValue: "except"), false),
        ("an", "أَنۡ", String(localized: "grammar.little.an", defaultValue: "that, to"), false),
        ("in", "إِنۡ", String(localized: "grammar.little.in", defaultValue: "if"), false),
        ("a", "أَ", String(localized: "grammar.little.a", defaultValue: "a question"), true),
        ("an_", "عَنۡ", String(localized: "grammar.little.an2", defaultValue: "from, about"), false),
        ("qad", "قَدۡ", String(localized: "grammar.little.qad", defaultValue: "already, surely"), false),
        ("lam", "لَمۡ", String(localized: "grammar.little.lam", defaultValue: "did not"), false),
        ("anna", "أَنَّ", String(localized: "grammar.little.anna", defaultValue: "that"), false),
        ("thumma", "ثُمَّ", String(localized: "grammar.little.thumma", defaultValue: "then"), false),
    ]

    /// Which little word a core is, by its tag and its dictionary form.
    private static func little(tag: String, lemma: String) -> String? {
        switch (tag, lemma) {
        case ("P", "مِن"): return "min"
        case ("P", "فِي"): return "fi"
        case ("P", "عَلَىٰ"): return "ala"
        case ("P", "إِلَىٰ"): return "ila"
        case ("P", "عَن"): return "an_"
        case ("NEG", "لَا"), ("PRO", "لَا"): return "la"
        // Allaa is an and laa written as one, and its laa is counted above.
        case ("SUB", "لَا"): return "an"
        case ("NEG", "مَا"): return "ma"
        case ("NEG", "لَم"): return "lam"
        case ("ACC", "إِنّ"): return "inna"
        case ("ACC", "أَنّ"): return "anna"
        case ("RES", "إِلَّا"), ("EXP", "إِلَّا"): return "illa"
        case ("SUB", "أَن"): return "an"
        case ("COND", "إِن"): return "in"
        case ("CERT", "قَد"): return "qad"
        case ("CONJ", "ثُمّ"): return "thumma"
        default: return nil
        }
    }

    /// Halumma (6:150, 33:18) and hayta (12:23), by surah, ayah and token: verbs in the word card's edition
    /// of the corpus, nouns that do a verb's work (asmaa' al-af'aal) in the corrected edition Grammar in
    /// Numbers is counted from. Counted as nouns here too, so both pages say 19,353 verbs.
    private static let verbLikeNouns: Set<[Int]> = [[6, 150, 1], [33, 18, 8], [12, 23, 10]]

    private static func joinedHarf(_ surah: Surah, ayah: Int, token: Int) -> String? {
        guard surah.ayahs.indices.contains(ayah - 1) else { return nil }
        let tokens = surah.ayahs[ayah - 1].textHafs.split(whereSeparator: \.isWhitespace)
        guard tokens.indices.contains(token) else { return nil }
        let letters = tokens[token].unicodeScalars.filter { (0x0621...0x064A).contains($0.value) }.map(Character.init)
        switch letters.drop(while: { $0 == "و" }).first {
        case "م": return "min"
        case "ع": return "an_"
        case "ف": return "fi"
        default: return nil
        }
    }

    static func make(_ quran: [Surah]) -> GrammarBook {
        var book = GrammarBook()
        var littles: [String: Int] = [:]
        let morphology = MorphologyStore.shared
        for surah in quran {
            var one = SurahKinds(id: surah.id, name: surah.displayName)
            var lemmas: [Int] = [], lastAyah = 0
            WordGrammarStore.shared.forEachWord(surah: surah.id) { ayah, token, segments in
                if ayah != lastAyah { lemmas = morphology.ids(surah: surah.id, ayah: ayah)?.lemmas ?? []; lastAyah = ayah }
                for segment in segments {
                    if segment.kind == .prefix {
                        let code = segment.features.first ?? ""
                        let letter = String(code.prefix { $0 != ":" && $0 != "+" })
                        let key = letter == "A" && segment.tag == "INTG" ? "a" : letter
                        littles[key, default: 0] += 1
                    } else if segment.kind == .stem {
                        let lemma = lemmas.indices.contains(token) ? morphology.lemma(id: lemmas[token]) : nil
                        let nounlike = segment.tag == "V" && verbLikeNouns.contains([surah.id, ayah, token])
                        if let kind = nounlike ? .ism : WordKind.of(tag: segment.tag, word: lemma?.clean ?? "") { one.counts[kind, default: 0] += 1 }
                        if nounlike {
                            continue
                        } else if segment.tag == "V" {
                            if let person = segment.features.first(where: { $0.count <= 3 && "123".contains($0.first ?? " ") }) {
                                book.persons[person, default: 0] += 1
                            }
                        } else if segment.tag == "P", segments.filter({ $0.kind == .stem }).count > 1 {
                            // Two words written as one (mimmaa, \u{2018}ammaa, feemaa): the dictionary form is the
                            // second's, so the first is told by its letter.
                            if let key = joinedHarf(surah, ayah: ayah, token: token) { littles[key, default: 0] += 1 }
                        } else if let key = little(tag: segment.tag, lemma: lemma?.text ?? "") {
                            littles[key, default: 0] += 1
                        }
                    }
                }
            }
            book.surahs.append(one)
        }
        book.littles = little.map { Little(id: $0.id, word: $0.word, meaning: $0.meaning, joined: $0.joined, count: littles[$0.id] ?? 0) }
            .filter { $0.count > 0 }
            .sorted { $0.count > $1.count }
        return book
    }
}

// MARK: - The ring

struct ThreeKindsRing: View {
    let book: GrammarBook
    @State private var held: WordKind?

    var body: some View {
        let total = Double(max(book.words, 1))
        let shares = WordKind.allCases.map { (kind: $0, share: Double(book.total($0)) / total) }
        VStack(spacing: 14) {
            HeightFromWidth(height: { min($0, 250) }) {
                GeometryReader { geometry in
                    let side = min(geometry.size.width, 250)
                    let starts = shares.indices.map { shares[..<$0].reduce(0) { $0 + $1.share } }
                    ZStack {
                        ForEach(shares.indices, id: \.self) { index in
                            let one = shares[index]
                            let middle = (starts[index] + one.share / 2 - 0.25) * 2 * .pi
                            RingSlice(from: starts[index] + 0.004, to: starts[index] + one.share - 0.004, hole: 0.56)
                                .fill(one.kind.color.opacity(held == nil || held == one.kind ? 1 : 0.35))
                            QuotedArabicText(one.kind.arabic, .title3, weight: .bold)
                                .foregroundStyle(.white)
                                .offset(x: cos(middle) * side * 0.39, y: sin(middle) * side * 0.39)
                        }
                        VStack(spacing: 2) {
                            Text(held.map { book.total($0).formatted() } ?? book.words.formatted())
                                .font(.title2.weight(.bold)).monospacedDigit()
                            Text(held?.title ?? String(localized: "words"))
                                .font(.caption).foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(width: side * 0.48)
                        DataScrubSurface(track: { point in
                            let next = point.flatMap { point -> WordKind? in
                                let dx = point.x - side / 2, dy = point.y - side / 2, reach = hypot(dx, dy) / (side / 2)
                                guard reach > 0.4, reach < 1.15 else { return nil }
                                var turn = atan2(dy, dx) / (2 * .pi) + 0.25
                                if turn < 0 { turn += 1 }
                                return shares.indices.last { starts[$0] <= turn }.map { shares[$0].kind }
                            }
                            DataScrubFeedback.step(from: held.map { AnyHashable($0) }, to: next.map { AnyHashable($0) })
                            if next != held { held = next }
                        })
                    }
                    .frame(width: side, height: side)
                    .frame(maxWidth: .infinity)
                    .insidePicture()
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)

            VStack(spacing: 8) {
                ForEach(shares, id: \.kind) { one in
                    HStack(spacing: 10) {
                        Circle().fill(one.kind.color).frame(width: 10, height: 10)
                        Text(one.kind.title).font(.subheadline)
                        Spacer(minLength: 8)
                        Text(one.share.formatted(.percent.precision(.fractionLength(0))))
                            .font(.subheadline.weight(.bold)).monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

// MARK: - A surah, word by word

/// A short surah with every piece of every word in its kind's color: the waaw joined to a verb stands out
/// from it, and the pronoun at its end too.
struct SurahInKinds: View {
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let surahs: [Surah]
    @Environment(\.appearance) private var appearance
    @State private var chosen = 1
    @State private var text = AttributedString()
    @State private var counts: [WordKind: Int] = [:]

    /// Short enough to read at a glance: al-Fatihah and the last surahs of the mushaf.
    static let offered = [1] + Array(93 ... 114)

    var body: some View {
        VStack(spacing: 14) {
            Menu {
                Picker(String(localized: "Surah"), selection: $chosen) {
                    ForEach(surahs.filter { Self.offered.contains($0.id) }) { surah in
                        Text(verbatim: "\(surah.id.formatted()). \(surah.displayName)".interfaceParagraph).tag(surah.id)
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(surahs.first { $0.id == chosen }?.displayName ?? "")
                        .font(.subheadline.weight(.semibold))
                    Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.bold))
                }
                .foregroundStyle(appearance.accent)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(Capsule().fill(appearance.accent.opacity(0.13)))
            }

            Text(text)
                .font(.custom(Settings.shared.quranArabicFontName(for: nil), size: 27, relativeTo: .title2))
                .arabicFontDesign(custom: true)
                .lineSpacing(14)
                .multilineTextAlignment(.center)
                .environment(\.layoutDirection, .rightToLeft)
                .frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true)

            DataSplitBar(parts: WordKind.allCases.map { kind in
                DataSplitBar.Part(id: kind.id, value: Double(counts[kind] ?? 0), color: kind.color, spoken: "\(kind.title), \((counts[kind] ?? 0).formatted())")
            }, height: 12)
        }
        .onAppear { if text.characters.isEmpty { paint() } }
        .onChange(of: chosen) { _ in paint() }
    }

    private func paint() {
        guard let surah = surahs.first(where: { $0.id == chosen }) else { return }
        var whole = AttributedString(), tally: [WordKind: Int] = [:]
        for (index, ayah) in surah.ayahs.enumerated() {
            if index > 0 { whole += AttributedString("\n") }
            let tokens = ayah.textHafs.split(whereSeparator: \.isWhitespace).map(String.init)
            for (token, word) in tokens.enumerated() {
                if token > 0 { whole += AttributedString(" ") }
                let grammar = WordGrammarStore.shared.grammar(surah: surah.id, ayah: ayah.id, token: token, tokenText: word)
                let lemma = MorphologyStore.shared.lemma(surah: surah.id, ayah: ayah.id, token: token)?.lemma.clean ?? ""
                guard let grammar, grammar.isCutFromToken else { whole += AttributedString(word); continue }
                for segment in grammar.segments {
                    var piece = AttributedString(segment.form)
                    if let kind = WordKind.of(tag: segment.tag, word: lemma) {
                        piece.foregroundColor = kind.color
                        if segment.kind == .stem { tally[kind, default: 0] += 1 }
                    }
                    whole += piece
                }
            }
        }
        text = whole
        counts = tally
    }
}

// MARK: - Every surah

/// The 114 surahs from the right, each a column of its three kinds, so a surah full of verbs stands out.
struct SurahKindColumns: View {
    let surahs: [GrammarBook.SurahKinds]

    var body: some View {
        HeightFromWidth(height: { _ in 170 }) {
            GeometryReader { geometry in
                let size = geometry.size, step = size.width / CGFloat(max(surahs.count, 1))
                ZStack(alignment: .topLeading) {
                    Ink(surahs: surahs, size: size).equatable()
                    PictureScrub<Int>(find: { point in
                        let index = Int((size.width - point.x) / step)
                        guard surahs.indices.contains(index) else { return nil }
                        return PictureSpot(id: index, frame: CGRect(x: size.width - step * CGFloat(index + 1), y: 0, width: step, height: size.height), corner: 1)
                    }, callout: { index in
                        let one = surahs[index]
                        return DataCallout("\(one.id). \(one.name)", lines: WordKind.allCases.map { kind in
                            DataCallout.Line(value: "\(kind.title) \(one.share(kind).formatted(.percent.precision(.fractionLength(0))))", color: kind.color)
                        })
                    })
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "The three kinds of word in every surah"))
    }

    private struct Ink: View, Equatable {
        let surahs: [GrammarBook.SurahKinds]
        let size: CGSize
        static func == (lhs: Self, rhs: Self) -> Bool { lhs.size == rhs.size && lhs.surahs.count == rhs.surahs.count }

        var body: some View {
            Canvas { context, _ in
                let step = size.width / CGFloat(max(surahs.count, 1))
                for (index, surah) in surahs.enumerated() {
                    var top: CGFloat = 0
                    for kind in [WordKind.ism, .harf, .fil] {
                        let height = size.height * CGFloat(surah.share(kind))
                        context.fill(Path(CGRect(x: size.width - step * CGFloat(index + 1) + 0.2, y: top, width: step - 0.4, height: height)), with: .color(kind.color))
                        top += height
                    }
                }
            }
        }
    }
}

// MARK: - The verbs

/// The three tenses along the line of time, each circle as large as its share of the verbs, from the
/// Grammar Stats lesson's own table.
struct VerbTimeline: View {
    private typealias Counts = QuranGrammarCounts

    var body: some View {
        let moments: [(title: String, arabic: String, count: Int, color: Color)] = [
            (String(localized: "grammar.past", defaultValue: "Past"), "فَعَلَ", Counts.verbs.past, DataPalette.categorical(0)),
            (String(localized: "grammar.present", defaultValue: "Present"), "يَفۡعَلُ", Counts.verbs.present, DataPalette.categorical(1)),
            (String(localized: "grammar.command", defaultValue: "Command"), "ٱفۡعَلۡ", Counts.verbs.command, DataPalette.categorical(6)),
        ]
        let top = Double(moments.map(\.count).max() ?? 1)
        HStack(spacing: 0) {
            ForEach(moments.indices, id: \.self) { index in
                let moment = moments[index]
                let side = 96 * CGFloat((Double(moment.count) / max(top, 1)).squareRoot())
                VStack(spacing: 6) {
                    ZStack {
                        Circle().fill(moment.color.opacity(0.9)).frame(width: side, height: side)
                        QuotedArabicText(moment.arabic, side > 60 ? .title3 : .subheadline, weight: .semibold)
                            .foregroundStyle(.white)
                            .insidePicture()
                    }
                    .frame(height: 98)
                    Text(moment.title).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                    Text(moment.count.formatted()).font(.caption).monospacedDigit().foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
        .background(alignment: .top) {
            TimeArrow().stroke(Color.primary.opacity(0.25), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                .frame(height: 98)
                .flipsForRightToLeftLayoutDirection(true)
        }
    }

    private struct TimeArrow: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX + 4, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX - 4, y: rect.midY))
            path.move(to: CGPoint(x: rect.maxX - 12, y: rect.midY - 7))
            path.addLine(to: CGPoint(x: rect.maxX - 4, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX - 12, y: rect.midY + 7))
            return path
        }
    }
}

/// Who a verb speaks of, as people: him and her, the two, them, you, and me and us, each circle as large as
/// how often a verb is said of them.
struct VerbPersons: View {
    let persons: [String: Int]

    private struct Seat: Identifiable {
        let id: String
        let word: String
        let arabic: String
        let woman: Bool
    }

    /// Rows are the one spoken of, spoken to and speaking; columns one, two and many.
    private static let rows: [(title: String, seats: [[Seat]])] = [
        (String(localized: "grammar.person.of", defaultValue: "Spoken of"), [
            [Seat(id: "3MS", word: String(localized: "grammar.person.he", defaultValue: "he"), arabic: "هُوَ", woman: false),
             Seat(id: "3FS", word: String(localized: "grammar.person.she", defaultValue: "she"), arabic: "هِيَ", woman: true)],
            [Seat(id: "3MD", word: String(localized: "grammar.person.theytwo", defaultValue: "they two"), arabic: "هُمَا", woman: false),
             Seat(id: "3FD", word: String(localized: "grammar.person.theytwoF", defaultValue: "they two, women"), arabic: "هُمَا", woman: true)],
            [Seat(id: "3MP", word: String(localized: "grammar.person.they", defaultValue: "they"), arabic: "هُمۡ", woman: false),
             Seat(id: "3FP", word: String(localized: "grammar.person.theyF", defaultValue: "they, women"), arabic: "هُنَّ", woman: true)],
        ]),
        (String(localized: "grammar.person.to", defaultValue: "Spoken to"), [
            [Seat(id: "2MS", word: String(localized: "grammar.person.you", defaultValue: "you, a man"), arabic: "أَنتَ", woman: false),
             Seat(id: "2FS", word: String(localized: "grammar.person.youF", defaultValue: "you, a woman"), arabic: "أَنتِ", woman: true)],
            [Seat(id: "2D", word: String(localized: "grammar.person.youtwo", defaultValue: "you two"), arabic: "أَنتُمَا", woman: false)],
            [Seat(id: "2MP", word: String(localized: "grammar.person.youall", defaultValue: "you all"), arabic: "أَنتُمۡ", woman: false),
             Seat(id: "2FP", word: String(localized: "grammar.person.youallF", defaultValue: "you, women"), arabic: "أَنتُنَّ", woman: true)],
        ]),
        (String(localized: "grammar.person.speaking", defaultValue: "Speaking"), [
            [Seat(id: "1S", word: String(localized: "grammar.person.i", defaultValue: "I"), arabic: "أَنَا", woman: false)],
            [],
            [Seat(id: "1P", word: String(localized: "grammar.person.we", defaultValue: "we"), arabic: "نَحۡنُ", woman: false)],
        ]),
    ]

    private static func count(_ seat: Seat, _ persons: [String: Int]) -> Int {
        seat.id == "2D" ? (persons["2D"] ?? 0) + (persons["2MD"] ?? 0) + (persons["2FD"] ?? 0) : persons[seat.id] ?? 0
    }

    var body: some View {
        let top = Double(persons.values.max() ?? 1)
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                ForEach([String(localized: "grammar.number.one", defaultValue: "One"), String(localized: "grammar.number.two", defaultValue: "Two"), String(localized: "grammar.number.many", defaultValue: "Many")], id: \.self) { title in
                    Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }
            ForEach(Self.rows, id: \.title) { row in
                VStack(alignment: .leading, spacing: 5) {
                    Text(row.title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        ForEach(row.seats.indices, id: \.self) { index in
                            cell(row.seats[index], top: top)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func cell(_ seats: [Seat], top: Double) -> some View {
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(seats) { seat in
                let count = Self.count(seat, persons)
                let side = max(52 * CGFloat((Double(count) / max(top, 1)).squareRoot()), 5)
                VStack(spacing: 3) {
                    Circle()
                        .fill(DataPalette.categorical(seat.woman ? 4 : 0))
                        .frame(width: side, height: side)
                        .frame(height: 54, alignment: .bottom)
                    QuotedArabicText(seat.arabic, .footnote)
                        .lineLimit(1)
                        .fixedSize()
                    Text(count.formatted()).font(.caption2).monospacedDigit().foregroundStyle(.secondary)
                        .lineLimit(1).minimumScaleFactor(0.5)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(seat.word)
                .accessibilityValue(count.formatted())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 8).padding(.horizontal, 4)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.primary.opacity(seats.isEmpty ? 0 : 0.05)))
    }
}

// MARK: - The little words

/// The commonest harfs as one wall, each stone as large as how often the word comes, its meaning under it.
/// The ones written joined to the next word are the brighter stones.
struct LittleWordsWall: View {
    let littles: [GrammarBook.Little]
    @Environment(\.appearance) private var appearance

    /// The meaning, or only the first of its words ("not" of "not, do not") where the stone is too narrow.
    private static func label(_ meaning: String, width: CGFloat) -> String {
        guard DataTextWidth.widest([meaning], size: 10, weight: .semibold) * 0.7 > width else { return meaning }
        return meaning.split(whereSeparator: { ",،;".contains($0) }).first.map(String.init) ?? meaning
    }

    var body: some View {
        HeightFromWidth(height: { _ in 290 }) {
            GeometryReader { geometry in
                let boxes = treemap(littles.map { Double($0.count) }, in: CGRect(origin: .zero, size: geometry.size))
                ZStack(alignment: .topLeading) {
                    ForEach(littles.indices, id: \.self) { index in
                        let one = littles[index], box = boxes[index].insetBy(dx: 1.5, dy: 1.5)
                        let named = box.width > 46 && box.height > 50
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(WordKind.harf.color.opacity(one.joined ? 0.75 : 0.42))
                            .overlay {
                                Text(verbatim: one.word)
                                    .font(.arabic(dottedArabicFace(appearance.islamArabicFontName), size: min(min(box.width * 0.42, box.height * 0.40), 44)))
                                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                                    .fixedSize()
                                    .insidePicture()
                                    .offset(y: named ? -8 : 0)
                            }
                            .overlay(alignment: .bottom) {
                                if named {
                                    Text(Self.label(one.meaning, width: box.width - 8))
                                        .font(.system(size: 10, weight: .semibold))
                                        .lineLimit(1).minimumScaleFactor(0.7)
                                        .padding(.horizontal, 4).padding(.bottom, 6)
                                }
                            }
                            .frame(width: max(box.width, 1), height: max(box.height, 1))
                            .position(x: box.midX, y: box.midY)
                    }
                    PictureScrub<Int>(find: { point in
                        boxes.firstIndex { $0.contains(point) }.map { PictureSpot(id: $0, frame: boxes[$0].insetBy(dx: 1.5, dy: 1.5), corner: 8) }
                    }, callout: { index in
                        let one = littles[index]
                        return DataCallout("\u{200E}\(one.word)  \(one.meaning)", value: String(localized: "\(one.count) times"))
                    })
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "The commonest little words"))
        .accessibilityValue(littles.prefix(6).map { "\($0.word) \($0.count.formatted())" }.joined(separator: ", "))
    }
}

// MARK: - The plate

/// The ring in miniature beside three bars, for the door on Arabic Grammar.
struct GrammarRingPlate: View {
    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                RingSlice(from: 0.01, to: 0.53, hole: 0.5).fill(WordKind.ism.color)
                RingSlice(from: 0.55, to: 0.78, hole: 0.5).fill(WordKind.fil.color)
                RingSlice(from: 0.80, to: 0.99, hole: 0.5).fill(WordKind.harf.color)
            }
            VStack(alignment: .leading, spacing: 5) {
                Capsule().fill(WordKind.ism.color).frame(width: 26, height: 5)
                Capsule().fill(WordKind.fil.color).frame(width: 17, height: 5)
                Capsule().fill(WordKind.harf.color).frame(width: 12, height: 5)
            }
        }
    }
}

// MARK: - The page

struct GrammarPicturesView: View {
    @Environment(\.appearance) private var appearance
    @State private var book = GrammarPicturesView.kept.ifMade(0)
    @State private var surahs = QuranData.shared.quran

    /// Kept for the session (`StatsCount`): the whole page is drawn from it, and it used to be counted on
    /// every visit, on a blank page.
    private static let kept = StatsCount<Int, GrammarBook>()

    /// Counted ahead of the page, for its door.
    static func warm() async { _ = await counted(.utility) }

    private static func counted(_ priority: TaskPriority) async -> GrammarBook {
        QuranData.shared.ensureLoading()
        await QuranData.shared.waitUntilCoreLoaded()
        let quran = QuranData.shared.quran
        return await kept.counted(0, priority: priority) { GrammarBook.make(quran) }
    }

    var body: some View {
        List {
            Group {
                SceneSection(scene: "studyDesk")
                if let book { pictures(book) }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "arabicGrammar")
        .navigationTitle(String(localized: "Grammar in Pictures"))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard book == nil else { return }
            let counted = await Self.counted(.userInitiated)
            surahs = QuranData.shared.quran
            withAnimation(.easeOut(duration: 0.25)) { book = counted }
        }
    }

    @ViewBuilder
    private func pictures(_ book: GrammarBook) -> some View {
        Section {
            DataChartBlock(title: String(localized: "Every word is one of three kinds"),
                           note: String(localized: "Each word is counted by its core. The small harfs and pronouns joined to it are not counted here.")
                               + " " + String(localized: "Two words written as one, like \u{0645}\u{0650}\u{0645}\u{0651}\u{064E}\u{0627}, count as two, so this passes the muṣḥaf's \(QuranGrammarCounts.mushafWords.formatted()).")) {
                ThreeKindsRing(book: book)
            }
        } header: {
            ResourceSectionHeader(String(localized: "THE THREE KINDS"), icon: "chart.pie")
        }

        Section {
            DataChartBlock(title: String(localized: "See them in a surah"), note: String(localized: "Joined pieces wear their own kind: the waaw before a verb is a harf, the pronoun after it an ism.")) {
                SurahInKinds(surahs: surahs)
            }
        } header: {
            ResourceSectionHeader(String(localized: "WORD BY WORD"), icon: "text.word.spacing")
        }

        let whole = book.surahs.filter { $0.total >= 25 }
        let most = whole.max { $0.share(.fil) < $1.share(.fil) }, least = whole.min { $0.share(.fil) < $1.share(.fil) }
        Section {
            DataChartBlock(title: String(localized: "All 114 surahs, al-Fatihah at the right"),
                           note: String(localized: "Of the surahs of 25 words or more, \(most?.name ?? "") has the most verbs, \((most?.share(.fil) ?? 0).formatted(.percent.precision(.fractionLength(0)))) of its words, and \(least?.name ?? "") the fewest, \((least?.share(.fil) ?? 0).formatted(.percent.precision(.fractionLength(0)))).")) {
                VStack(spacing: 10) {
                    SurahKindColumns(surahs: book.surahs)
                    InkLegend {
                        ForEach(WordKind.allCases) { kind in
                            InkKey(title: kind.title) { Circle().fill(kind.color).frame(width: 9, height: 9) }
                        }
                    }
                }
            }
        } header: {
            ResourceSectionHeader(String(localized: "EVERY SURAH"), icon: "chart.bar")
        }

        Section {
            DataChartBlock(title: String(localized: "\(QuranGrammarCounts.verbTotal.formatted()) verbs, along the line of time"), note: nil) {
                VerbTimeline()
            }

            DataChartBlock(title: String(localized: "Who the verbs speak of"),
                           note: String(localized: "Blue for men and mixed groups, pink for women. \u{201C}You two\u{201D} and the speaker are the same word for both.")) {
                VerbPersons(persons: book.persons)
            }
        } header: {
            ResourceSectionHeader(String(localized: "THE VERBS"), icon: "figure.run")
        }

        Section {
            DataChartBlock(title: String(localized: "The little words that hold it together"),
                           note: String(localized: "The brighter stones are written joined to the next word.")
                               + " " + String(localized: "Scholars part a few of them differently, so another page's count can differ by a few.")) {
                LittleWordsWall(littles: book.littles)
            }
        } header: {
            ResourceSectionHeader(String(localized: "THE HARFS"), icon: "link")
        }

        Section {
            NavigationLink(destination: LazyDestination { ArabicGrammarTopic.inNumbers.pagedDestination }) {
                TajweedLinkLabel(systemImage: "chart.bar", title: String(localized: "grammar.numbers.door", defaultValue: "Grammar Stats"),
                                 caption: String(localized: "The endings, the moods and the verb forms, counted"))
            }
        } footer: {
            Text("Counted from the Quranic Arabic Corpus, the grammar the word card shows.")
        }
    }
}
#endif
