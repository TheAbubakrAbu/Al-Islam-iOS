#if os(iOS)
import SwiftUI

// Quran Words in pictures (Abu, 2026-12-16): the commonest words as a sky that lights up as they are
// learned, how much of each surah the known words already cover, a root grown into its words, and the
// words the Quran says only once. The counts are the pack's (Scripts/build_quran_vocabulary.py) and the
// word card's roots.

// MARK: - The sky

/// Where each word of the sky stands, worked out once for a width: the commonest in the middle, the rest
/// spiralling out to wherever there is room.
struct WordSky {
    struct Star: Identifiable {
        let word: QuranWord
        let size: CGFloat
        /// The letters' own box, marks included, and where the text is laid so its letters fill it.
        let box: CGRect
        let center: CGPoint
        var id: String { word.key }
    }

    let stars: [Star]

    static func make(_ words: [QuranWord], in size: CGSize, font name: String) -> WordSky {
        let top = Double(words.first?.uses ?? 1)
        var stars: [Star] = []
        for word in words {
            let points = 13 + 42 * CGFloat((Double(word.uses) / top).squareRoot())
            let font = UIFont(name: name, size: points) ?? .systemFont(ofSize: points)
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: word.arabic, attributes: [.font: font]))
            var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
            let width = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
            let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
            // The text's middle, from the middle of its ink.
            let shift = CGPoint(x: width / 2 - ink.midX, y: (ascent + descent) / 2 - (ascent - ink.midY))
            let need = CGSize(width: ink.width + 7, height: ink.height + 5)
            guard let box = place(need, among: stars, in: size) else { continue }
            stars.append(Star(word: word, size: points, box: box.insetBy(dx: 1, dy: 1),
                              center: CGPoint(x: box.midX + shift.x, y: box.midY + shift.y)))
        }
        return WordSky(stars: stars)
    }

    private static func place(_ need: CGSize, among stars: [Star], in size: CGSize) -> CGRect? {
        let middle = CGPoint(x: size.width / 2, y: size.height / 2), bounds = CGRect(origin: .zero, size: size)
        var turn = 0.0
        while turn < 90 {
            let reach = CGFloat(turn) * 2.1
            let box = CGRect(x: middle.x + cos(turn) * reach * 1.15 - need.width / 2, y: middle.y + sin(turn) * reach - need.height / 2,
                             width: need.width, height: need.height)
            if bounds.contains(box), !stars.contains(where: { $0.box.intersects(box) }) { return box }
            turn += 0.16
        }
        return nil
    }
}

/// The commonest words, each as large as how often it comes. A word marked known is lit, the rest wait in
/// the dark; a tap opens the word.
struct WordSkyView: View {
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let words: [QuranWord]
    let known: Set<String>
    let accent: Color
    let open: (QuranWord) -> Void

    @State private var sky: WordSky?
    @State private var madeFor: CGFloat = 0

    private static let height: CGFloat = 380

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(LinearGradient(colors: [Color(red: 0.05, green: 0.08, blue: 0.20), Color(red: 0.10, green: 0.10, blue: 0.28)],
                                         startPoint: .top, endPoint: .bottom))
                SkyDust(width: geometry.size.width, height: Self.height).equatable()
                if let sky {
                    ForEach(sky.stars) { star in
                        let lit = known.contains(star.word.key)
                        Text(verbatim: star.word.arabic)
                            .font(.custom(fontName, fixedSize: star.size))
                            .arabicFontDesign(custom: true)
                            .foregroundStyle(lit ? Color(red: 1, green: 0.86, blue: 0.45) : Color.white.opacity(0.62))
                            .shadow(color: lit ? Color(red: 1, green: 0.8, blue: 0.3).opacity(0.7) : .clear, radius: 5)
                            .fixedSize()
                            .position(star.center)
                    }
                    PictureScrub<String>(find: { point in
                        sky.stars.first { $0.box.insetBy(dx: -3, dy: -3).contains(point) }
                            .map { PictureSpot(id: $0.id, frame: $0.box, corner: 6) }
                    }, callout: { key in
                        guard let star = sky.stars.first(where: { $0.id == key }) else { return nil }
                        return DataCallout(star.word.meaning, value: String(localized: "\(star.word.uses) times"))
                    }, tap: { key in
                        if let word = sky.stars.first(where: { $0.id == key })?.word { open(word) }
                    })
                }
            }
            .onAppear { make(geometry.size.width) }
            .onChange(of: geometry.size.width) { make($0) }
        }
        .environment(\.layoutDirection, .leftToRight)
        .frame(height: Self.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "The commonest words of the Quran"))
        .accessibilityValue(words.prefix(6).map(\.meaning).joined(separator: ", "))
    }

    private var fontName: String { Settings.shared.quranArabicFontName(for: nil) }

    private func make(_ width: CGFloat) {
        guard width > 60, width != madeFor else { return }
        madeFor = width
        sky = WordSky.make(words, in: CGSize(width: width - 12, height: Self.height - 12), font: fontName)
            .shifted(by: CGPoint(x: 6, y: 6))
    }

    private struct SkyDust: View, Equatable {
        let width: CGFloat
        let height: CGFloat
        var body: some View {
            Canvas { context, size in
                var seed: UInt64 = 7
                func next() -> CGFloat {
                    seed = seed &* 6364136223846793005 &+ 1442695040888963407
                    return CGFloat(seed >> 40) / CGFloat(1 << 24)
                }
                for _ in 0 ..< 110 {
                    let side = 0.6 + next() * 1.3
                    context.fill(Path(ellipseIn: CGRect(x: next() * size.width, y: next() * size.height, width: side, height: side)),
                                 with: .color(.white.opacity(0.10 + Double(next()) * 0.25)))
                }
            }
        }
    }
}

private extension WordSky {
    func shifted(by offset: CGPoint) -> WordSky {
        WordSky(stars: stars.map {
            Star(word: $0.word, size: $0.size, box: $0.box.offsetBy(dx: offset.x, dy: offset.y),
                 center: CGPoint(x: $0.center.x + offset.x, y: $0.center.y + offset.y))
        })
    }
}

// MARK: - What you can read

/// Which words the surah tiles are filled by: the reader's own, or the list's first hundred, two, three
/// or five.
enum WordsKnownAs: Hashable, Identifiable {
    case mine
    case first(Int)

    var id: String {
        switch self {
        case .mine: return "mine"
        case .first(let count): return "\(count)"
        }
    }

    var title: String {
        switch self {
        case .mine: return String(localized: "Yours")
        case .first(let count): return count.formatted()
        }
    }
}

/// The 114 surahs from the right, each tile filled from its foot by how much of the surah the chosen words
/// make up.
struct SurahReachGrid: View {
    let shares: [Double]
    let names: [String]
    let accent: Color

    var body: some View {
        let columns = 12, gap: CGFloat = 4
        HeightFromWidth(height: { width in
            let side = (min(width, 480) - gap * CGFloat(columns - 1)) / CGFloat(columns)
            return side * 10 + gap * 9
        }) {
            GeometryReader { geometry in
                let width = min(geometry.size.width, 480), side = (width - gap * CGFloat(columns - 1)) / CGFloat(columns)
                let box = { (index: Int) in
                    CGRect(x: width - side - CGFloat(index % columns) * (side + gap), y: CGFloat(index / columns) * (side + gap), width: side, height: side)
                }
                ZStack(alignment: .topLeading) {
                    Canvas { context, _ in
                        for (index, share) in shares.enumerated() {
                            let tile = box(index), shape = Path(roundedRect: tile, cornerRadius: 5)
                            context.fill(shape, with: .color(Color.primary.opacity(0.08)))
                            var inside = context
                            inside.clip(to: shape)
                            let filled = tile.height * CGFloat(min(share, 1))
                            inside.fill(Path(CGRect(x: tile.minX, y: tile.maxY - filled, width: tile.width, height: filled)),
                                        with: .color(accent.opacity(0.35 + 0.65 * share)))
                            context.draw(Text(verbatim: (index + 1).formatted()).font(.system(size: 9, weight: .semibold)).foregroundColor(.primary.opacity(0.8)),
                                         at: CGPoint(x: tile.midX, y: tile.midY))
                        }
                    }
                    PictureScrub<Int>(find: { point in
                        shares.indices.first { box($0).insetBy(dx: -gap / 2, dy: -gap / 2).contains(point) }
                            .map { PictureSpot(id: $0, frame: box($0), corner: 5) }
                    }, callout: { index in
                        DataCallout("\(index + 1). \(names.indices.contains(index) ? names[index] : "")",
                                    value: String(localized: "\(shares[index].formatted(.percent.precision(.fractionLength(0)))) of its words"))
                    })
                }
                .frame(width: width)
                .frame(maxWidth: .infinity)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "How much of each surah these words cover"))
    }
}

// MARK: - A root and its words

/// A root grown into the words the Quran makes from it.
struct RootTree: Identifiable {
    struct Leaf: Identifiable {
        let id: Int
        let word: String
        let meaning: String
        let count: Int
    }

    let id: Int
    let letters: String
    let words: Int
    let leaves: [Leaf]
    /// The dictionary forms past the leaves drawn.
    let more: Int

    static let slots = 8

    static func make(id: Int) -> RootTree? {
        let store = MorphologyStore.shared
        guard let root = store.root(id: id) else { return nil }
        let places = store.occurrences(ofRoot: id)
        var counts: [Int: (count: Int, first: WordLocation)] = [:]
        for place in places {
            guard let lemma = store.lemma(surah: place.surah, ayah: place.ayah, token: place.token) else { continue }
            counts[lemma.id] = (counts[lemma.id, default: (0, place)].count + 1, counts[lemma.id]?.first ?? place)
        }
        let leaves = counts.sorted { $0.value.count == $1.value.count ? $0.key < $1.key : $0.value.count > $1.value.count }
            .compactMap { id, entry in
                store.lemma(id: id).map { Leaf(id: id, word: $0.text, meaning: WordRootPage.gloss(at: entry.first), count: entry.count) }
            }
        return RootTree(id: id, letters: root.letters, words: places.count, leaves: Array(leaves.prefix(slots)), more: max(leaves.count - slots, 0))
    }
}

/// The tree: the root's letters in the ground, a branch to each word, the commoner the larger.
struct RootTreeView: View {
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let tree: RootTree
    let accent: Color

    private static let height: CGFloat = 372
    /// Where the leaves hang, the first for the commonest.
    private static let slots: [CGPoint] = [
        CGPoint(x: 0.50, y: 0.10), CGPoint(x: 0.19, y: 0.20), CGPoint(x: 0.81, y: 0.20), CGPoint(x: 0.50, y: 0.36),
        CGPoint(x: 0.17, y: 0.43), CGPoint(x: 0.83, y: 0.43), CGPoint(x: 0.22, y: 0.64), CGPoint(x: 0.78, y: 0.64),
    ]

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width, top = Double(tree.leaves.first?.count ?? 1)
            let spots = tree.leaves.indices.map { index -> PictureSpot<Int> in
                let strength = CGFloat((Double(tree.leaves[index].count) / top).squareRoot())
                let size = CGSize(width: 74 + 30 * strength, height: 50 + 14 * strength)
                return PictureSpot(id: index, frame: CGRect(x: Self.slots[index].x * width - size.width / 2, y: Self.slots[index].y * Self.height - size.height / 2,
                                                            width: size.width, height: size.height), corner: size.height / 2)
            }
            ZStack(alignment: .topLeading) {
                Branches(width: width, height: Self.height, ends: spots.map { CGPoint(x: $0.frame.midX, y: $0.frame.midY) }, accent: accent).equatable()
                ForEach(tree.leaves.indices, id: \.self) { index in
                    leaf(tree.leaves[index], size: spots[index].frame.size, strength: (Double(tree.leaves[index].count) / top).squareRoot())
                        .position(x: spots[index].frame.midX, y: spots[index].frame.midY)
                }
                HStack(spacing: 8) {
                    ForEach(Array(tree.letters.split(separator: " ").map(String.init).enumerated().reversed()), id: \.offset) { _, letter in
                        Text(verbatim: letter)
                            .font(.custom(Settings.shared.quranArabicFontName(for: nil), fixedSize: 25))
                            .arabicFontDesign(custom: true)
                            .foregroundStyle(.white)
                            .frame(width: 42, height: 42)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(red: 0.45, green: 0.30, blue: 0.18)))
                    }
                }
                .position(x: width / 2, y: Self.height - 24)
                PictureScrub<Int>(find: { point in
                    spots.first { $0.frame.contains(point) }
                }, callout: { index in
                    let leaf = tree.leaves[index]
                    return DataCallout(leaf.meaning.isEmpty ? leaf.word : leaf.meaning, value: String(localized: "\(leaf.count) times"))
                })
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .frame(height: Self.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Root \(tree.letters)"))
        .accessibilityValue(tree.leaves.map { "\($0.word) \($0.count.formatted())" }.joined(separator: ", "))
    }

    private func leaf(_ leaf: RootTree.Leaf, size: CGSize, strength: Double) -> some View {
        LeafShape()
            .fill(accent.opacity(0.30 + 0.55 * strength))
            .background(LeafShape().fill(Color(.secondarySystemGroupedBackground)))
            .overlay(LeafShape().stroke(accent.opacity(0.7), lineWidth: 1))
            .overlay {
                VStack(spacing: -2) {
                    Text(verbatim: leaf.word)
                        .font(.custom(Settings.shared.quranArabicFontName(for: nil), fixedSize: 16 + 6 * strength))
                        .arabicFontDesign(custom: true)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Text(verbatim: leaf.count.formatted()).font(.system(size: 10, weight: .semibold)).monospacedDigit().foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
            }
            .frame(width: size.width, height: size.height)
    }

    /// A leaf lying down, pointed at both ends.
    private struct LeafShape: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addCurve(to: CGPoint(x: rect.maxX, y: rect.midY), control1: CGPoint(x: rect.minX + rect.width * 0.2, y: rect.minY - rect.height * 0.17),
                          control2: CGPoint(x: rect.maxX - rect.width * 0.2, y: rect.minY - rect.height * 0.17))
            path.addCurve(to: CGPoint(x: rect.minX, y: rect.midY), control1: CGPoint(x: rect.maxX - rect.width * 0.2, y: rect.maxY + rect.height * 0.17),
                          control2: CGPoint(x: rect.minX + rect.width * 0.2, y: rect.maxY + rect.height * 0.17))
            return path
        }
    }

    private struct Branches: View, Equatable {
        let width: CGFloat
        let height: CGFloat
        let ends: [CGPoint]
        let accent: Color

        var body: some View {
            Canvas { context, _ in
                let bark = Color(red: 0.50, green: 0.35, blue: 0.22), foot = CGPoint(x: width / 2, y: height - 46)
                // The ground.
                var ground = Path()
                ground.move(to: CGPoint(x: 0, y: height - 34))
                ground.addQuadCurve(to: CGPoint(x: width, y: height - 34), control: CGPoint(x: width / 2, y: height - 62))
                ground.addLine(to: CGPoint(x: width, y: height)); ground.addLine(to: CGPoint(x: 0, y: height)); ground.closeSubpath()
                context.fill(ground, with: .color(accent.opacity(0.13)))
                // The trunk, then a branch to each leaf out of it.
                var trunk = Path()
                trunk.move(to: CGPoint(x: foot.x - 11, y: foot.y))
                trunk.addCurve(to: CGPoint(x: foot.x - 2.5, y: height * 0.30), control1: CGPoint(x: foot.x - 4, y: foot.y - 50), control2: CGPoint(x: foot.x - 6, y: height * 0.5))
                trunk.addLine(to: CGPoint(x: foot.x + 2.5, y: height * 0.30))
                trunk.addCurve(to: CGPoint(x: foot.x + 11, y: foot.y), control1: CGPoint(x: foot.x + 6, y: height * 0.5), control2: CGPoint(x: foot.x + 4, y: foot.y - 50))
                trunk.closeSubpath()
                context.fill(trunk, with: .color(bark))
                for end in ends {
                    let start = CGPoint(x: foot.x, y: min(end.y + (foot.y - end.y) * 0.42, foot.y - 8))
                    var branch = Path()
                    branch.move(to: start)
                    branch.addQuadCurve(to: end, control: CGPoint(x: foot.x + (end.x - foot.x) * 0.35, y: end.y + (start.y - end.y) * 0.12))
                    context.stroke(branch, with: .color(bark), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                }
            }
        }
    }
}

// MARK: - The plate

/// A few words of the sky, for the door on Quran Words.
struct WordSkyPlate: View {
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        let words: [(String, CGFloat, CGFloat, CGFloat, Bool)] = [
            ("ٱللَّه", 22, 0.52, 0.48, true), ("مِن", 13, 0.15, 0.30, true), ("رَبّ", 14, 0.86, 0.28, false), ("قَالَ", 11, 0.84, 0.80, false), ("عِلۡم", 11, 0.17, 0.80, true),
        ]
        GeometryReader { geometry in
            ForEach(words.indices, id: \.self) { index in
                let word = words[index]
                Text(verbatim: word.0)
                    .font(.custom(Settings.shared.quranArabicFontName(for: nil), fixedSize: word.1))
                    .arabicFontDesign(custom: true)
                    .foregroundStyle(word.4 ? Color(red: 1, green: 0.86, blue: 0.45) : Color.white.opacity(0.7))
                    .fixedSize()
                    .position(x: word.2 * geometry.size.width, y: word.3 * geometry.size.height)
            }
        }
        .background(LinearGradient(colors: [Color(red: 0.05, green: 0.08, blue: 0.20), Color(red: 0.12, green: 0.12, blue: 0.32)], startPoint: .top, endPoint: .bottom).padding(-7))
        .environment(\.layoutDirection, .leftToRight)
    }
}

// MARK: - The page

struct QuranWordsPicturesView: View {
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @Environment(\.appearance) private var appearance
    @ObservedObject private var known = QuranWordsKnown.shared

    let vocabulary: QuranVocabulary

    @State private var names: [String]
    @State private var basis: WordsKnownAs
    @State private var roots: [Garden.Root]
    @State private var tree: RootTree?
    @State private var lone: WordLocation?
    @State private var studied: QuranWord?

    /// The sixty roots with the most words, and the tree the garden opens on.
    private struct Garden {
        typealias Root = (id: Int, letters: String, words: Int)
        let roots: [Root]
        let tree: RootTree?

        static func make() -> Garden {
            let roots = MorphologyStore.shared.everyRoot().sorted { $0.words > $1.words }.prefix(60)
                .map { (id: $0.id, letters: $0.root.letters, words: $0.words) }
            return Garden(roots: roots, tree: (roots.first { $0.letters == "ع ل م" } ?? roots.first).flatMap { RootTree.make(id: $0.id) })
        }
    }

    /// Kept for the session (`StatsCount`), and counted ahead of the page for its door.
    private static let kept = StatsCount<Int, Garden>()

    static func warm() async {
        QuranData.shared.ensureLoading()
        _ = await kept.counted(0, priority: .utility) { Garden.make() }
    }

    init(vocabulary: QuranVocabulary) {
        self.vocabulary = vocabulary
        let garden = Self.kept.ifMade(0)
        _names = State(initialValue: QuranData.shared.quran.map(\.displayName))
        _basis = State(initialValue: QuranWordsKnown.shared.knownCount(in: vocabulary.words) > 0 ? .mine : .first(100))
        _roots = State(initialValue: garden?.roots ?? [])
        _tree = State(initialValue: garden?.tree)
        _lone = State(initialValue: garden == nil ? nil : vocabulary.once.randomElement())
    }

    var body: some View {
        List {
            Group {
                SceneSection(scene: "nightWell")
                Section {
                    DataChartBlock(title: String(localized: "The sky of the Quran\u{2019}s words"),
                                   note: String(localized: "The larger, the more often it comes. A word you mark known is lit. Tap one to open it.")) {
                        WordSkyView(words: Array(vocabulary.words.prefix(90)), known: known.known, accent: appearance.accent) { studied = $0 }
                    }
                } header: {
                    ResourceSectionHeader(String(localized: "THE WORD SKY"), icon: "sparkles")
                }

                if !vocabulary.surahs.isEmpty { reach }
                if let tree { garden(tree) }
                if let lone { once(lone) }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "quranWords")
        .navigationTitle(String(localized: "Words in Pictures"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $studied) { QuranWordStudySheet(word: $0) }
        .task {
            if names.isEmpty {
                QuranData.shared.ensureLoading()
                await QuranData.shared.waitUntilCoreLoaded()
                names = QuranData.shared.quran.map(\.displayName)
            }
            guard roots.isEmpty else { return }
            let garden = await Self.kept.counted(0) { Garden.make() }
            roots = garden.roots
            withAnimation(.easeOut(duration: 0.25)) {
                tree = garden.tree
                lone = vocabulary.once.randomElement()
            }
        }
    }

    // MARK: What you can read

    private func shares() -> [Double] {
        switch basis {
        case .first(let count): return vocabulary.surahs.map { $0.share { $0 <= count } }
        case .mine:
            let ranks = Set(vocabulary.words.filter { known.contains($0) }.map(\.rank))
            return vocabulary.surahs.map { $0.share { ranks.contains($0) } }
        }
    }

    private var reach: some View {
        let shares = shares()
        let nearest = shares.indices.sorted { shares[$0] > shares[$1] }.prefix(5)
        return Section {
            DataChartBlock(title: String(localized: "How much of each surah you would know"), note: nil) {
                VStack(spacing: 14) {
                    Picker(String(localized: "Words known"), selection: $basis) {
                        ForEach([WordsKnownAs.mine, .first(100), .first(200), .first(300), .first(500)]) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()

                    SurahReachGrid(shares: shares, names: names, accent: appearance.accent)

                    if names.count == 114, (shares.max() ?? 0) > 0 {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("The nearest to you")
                                .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            ForEach(Array(nearest), id: \.self) { index in
                                HStack(spacing: 10) {
                                    Text(names[index]).font(.subheadline).lineLimit(1).minimumScaleFactor(0.65)
                                    Spacer(minLength: 8)
                                    Capsule().fill(Color.primary.opacity(0.1)).frame(width: 110, height: 6)
                                        .overlay(alignment: .leading) { Capsule().fill(appearance.accent).frame(width: 110 * shares[index], height: 6) }
                                    Text(shares[index].formatted(.percent.precision(.fractionLength(0))))
                                        .font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(.secondary)
                                        .frame(minWidth: 36, alignment: .trailing)
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }
                }
            }
        } header: {
            ResourceSectionHeader(String(localized: "WHAT YOU CAN READ"), icon: "book.closed")
        } footer: {
            Text("Every form of a word counts as that word: \u{201C}they said\u{201D} and \u{201C}he says\u{201D} are both \u{201C}he said\u{201D}.")
        }
    }

    // MARK: A root

    private func garden(_ tree: RootTree) -> some View {
        Section {
            DataChartBlock(title: String(localized: "\(tree.words) words from three letters"),
                           note: tree.more > 0
                               ? String(localized: "The commonest words of this root, and \(tree.more) more. Touch a leaf for its meaning.")
                               : String(localized: "Every word of this root. Touch a leaf for its meaning.")) {
                VStack(spacing: 12) {
                    HStack(spacing: 10) {
                        Menu {
                            ForEach(roots, id: \.id) { root in
                                Button { show(root.id) } label: { Text(verbatim: "\(root.letters)  (\(root.words.formatted()))".interfaceParagraph) }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text(verbatim: tree.letters)
                                    .font(.custom(Settings.shared.quranArabicFontName(for: nil), size: 19, relativeTo: .body))
                                    .arabicFontDesign(custom: true)
                                Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.bold))
                            }
                            .foregroundStyle(appearance.accent)
                            .padding(.horizontal, 14).padding(.vertical, 5)
                            .background(Capsule().fill(appearance.accent.opacity(0.13)))
                        }
                        Button {
                            Settings.shared.hapticFeedback()
                            if let other = roots.filter({ $0.id != tree.id }).randomElement() { show(other.id) }
                        } label: {
                            Label("Another Root", systemImage: "shuffle").font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.6)
                        }
                        .buttonStyle(.borderless)
                        Spacer(minLength: 0)
                    }
                    RootMeaningLines(rootID: tree.id, showsWords: false)
                    RootTreeView(tree: tree, accent: appearance.accent)
                }
            }
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }

            NavigationLink(destination: LazyDestination {
                RootOccurrencesView(title: String(localized: "Root \(tree.letters)"), locations: MorphologyStore.shared.occurrences(ofRoot: tree.id), rootID: tree.id)
            }) {
                Label("Every Word From This Root", systemImage: "text.magnifyingglass")
            }
        } header: {
            ResourceSectionHeader(String(localized: "THE ROOT GARDEN"), icon: "leaf")
        }
    }

    private func show(_ id: Int) {
        Task {
            let grown = await Task.detached(priority: .userInitiated) { RootTree.make(id: id) }.value
            withAnimation(.easeInOut(duration: 0.25)) { if let grown { tree = grown } }
        }
    }

    // MARK: Met once

    private func once(_ place: WordLocation) -> some View {
        let surah = QuranData.shared.quran.first { $0.id == place.surah }
        let tokens = surah?.ayahs.first { $0.id == place.ayah }?.textHafs.split(whereSeparator: \.isWhitespace).map(String.init) ?? []
        return Section {
            VStack(spacing: 8) {
                Text(verbatim: tokens.indices.contains(place.token) ? tokens[place.token] : "")
                    .font(.custom(Settings.shared.quranArabicFontName(for: nil), size: 40, relativeTo: .largeTitle))
                    .arabicFontDesign(custom: true)
                    .foregroundStyle(appearance.accent)
                    .lineLimit(1).minimumScaleFactor(0.5)
                Text(WordRootPage.gloss(at: place)).font(.headline).multilineTextAlignment(.center)
                Text(verbatim: "\(surah?.displayName ?? "") \(place.surah):\(place.ayah)".localizedDigits.interfaceParagraph).font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }

            Button {
                Settings.shared.hapticFeedback()
                withAnimation(.easeInOut(duration: 0.2)) { lone = vocabulary.once.randomElement() }
            } label: {
                Label("Another Word", systemImage: "shuffle").foregroundStyle(appearance.accent)
            }

            NavigationLink(destination: LazyDestination {
                RootOccurrencesView(title: String(localized: "Said Once"), locations: [place])
            }) {
                Label("See It in Its Ayah", systemImage: "book")
            }

            if names.count == 114 {
                DataChartBlock(title: String(localized: "Where the once-only words are"),
                               note: String(localized: "Each surah\u{2019}s share of words whose dictionary form comes nowhere else in the Quran. The short surahs at the end have the most.")) {
                    let counts = Dictionary(grouping: vocabulary.once, by: \.surah).mapValues(\.count)
                    // The mushaf's own count of each surah's words, the one its facts and Quran Stats print;
                    // the corpus joins and splits a few words and was one off in seven surahs.
                    let mushaf = QuranData.shared.quran.map(\.wordCount)
                    let words = mushaf.count == vocabulary.surahs.count ? mushaf : vocabulary.surahs.map(\.words)
                    SurahColumns(values: words.indices.map { Double(counts[$0 + 1] ?? 0) / Double(max(words[$0], 1)) },
                                 color: appearance.accent, label: String(localized: "Where the once-only words are")) { index in
                        DataCallout("\(index + 1). \(names[index])", value: String(localized: "\(counts[index + 1] ?? 0) of its \(words[index]) words"))
                    }
                }
            }
        } header: {
            ResourceSectionHeader(String(localized: "SAID ONLY ONCE"), count: vocabulary.totals.usedOnce, icon: "1.circle")
        }
    }
}
#endif
