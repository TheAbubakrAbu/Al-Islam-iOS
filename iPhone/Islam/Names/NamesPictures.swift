import SwiftUI

#if os(iOS)
// "The Names in Pictures" (Abu, 2026-12-16: "artwork graphics diagrams charts ... worship and
// remembrance"): the ninety-nine by theme and by where each is found, the names the Quran sets side by side
// at the close of its ayahs, what was asked and the name it was asked by, and the names that share a root.
// Nothing here pictures Allah: every drawing is of words and counts.

// MARK: - All ninety-nine

/// A sunflower of ninety-nine seeds, cut into slices as large as the groups they belong to. The lens says
/// what the groups are; the finger reads each name out below.
private struct NamesSunflower: View {
    enum Lens: String, CaseIterable { case theme, source }

    let names: [NameOfAllah]
    let open: (NameOfAllah) -> Void

    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var direction
    @State private var lens: Lens = .theme
    @State private var shown = 1

    private struct Petal { let title: String; let color: Color; let names: [NameOfAllah] }
    private struct Seed: Identifiable { let id: Int; let place: CGPoint; let color: Color }

    /// Where a name comes from, as its own reference says.
    private static func source(of name: NameOfAllah) -> Int {
        if name.firstFoundSurah != nil { return 0 }
        return name.found.contains("3507") ? 2 : 1
    }

    private var petals: [Petal] {
        switch lens {
        case .theme:
            let store = NamesDetailsStore.shared
            let colors = (0 ..< 8).map { DataPalette.categorical($0) } + [Color(.systemBrown)]
            return store.themes.enumerated().map { index, theme in
                Petal(title: theme.label.localizedDisplay, color: colors[index % colors.count],
                      names: names.filter { store.detail($0.number)?.theme == theme.id })
            }
        case .source:
            let titles = [String(localized: "Named in the Quran"), String(localized: "Named in an authentic hadith"), String(localized: "Only in the list of Tirmidhi 3507").localizedDigits]
            let colors = [appearance.accent, DataPalette.categorical(3), Color(.systemGray)]
            return titles.indices.map { index in Petal(title: titles[index], color: colors[index], names: names.filter { Self.source(of: $0) == index }) }
        }
    }

    /// Ninety-nine places packed as a sunflower packs its seeds, shared out by their angle: each group takes
    /// the slice its share of them comes to, and fills it from the middle.
    private static func seeds(_ petals: [Petal], side: CGFloat) -> [Seed] {
        let count = petals.reduce(0) { $0 + $1.names.count }
        guard count > 0 else { return [] }
        let middle = side / 2, spread = (side / 2 - 12) / CGFloat(Double(count).squareRoot())
        let golden = Double.pi * (3 - 5.0.squareRoot())
        let places = (0 ..< count).map { index -> (turn: Double, reach: CGFloat) in
            let turn = (Double(index) * golden).truncatingRemainder(dividingBy: 2 * .pi)
            return (turn, spread * CGFloat((Double(index) + 0.6).squareRoot()))
        }.sorted { $0.turn < $1.turn }
        var out: [Seed] = [], next = 0
        for petal in petals {
            let slice = places[next ..< next + petal.names.count].sorted { $0.reach < $1.reach }
            next += petal.names.count
            for (name, place) in zip(petal.names, slice) {
                out.append(Seed(id: name.number, place: CGPoint(x: middle + place.reach * CGFloat(sin(place.turn)), y: middle - place.reach * CGFloat(cos(place.turn))), color: petal.color))
            }
        }
        return out
    }

    var body: some View {
        let petals = petals
        VStack(alignment: .leading, spacing: 14) {
            PicturePicker(title: lens == .theme ? String(localized: "By what they tell us") : String(localized: "By where each is found"),
                          options: [(.theme, String(localized: "By what they tell us")), (.source, String(localized: "By where each is found"))],
                          selection: $lens)
            HeightFromWidth(height: { min($0, 330) }) {
                GeometryReader { geometry in
                    let side = min(geometry.size.width, geometry.size.height)
                    let seeds = Self.seeds(petals, side: side), radius = side * 0.031
                    ZStack(alignment: .topLeading) {
                        Canvas { context, _ in
                            for seed in seeds {
                                let lit = seed.id == shown, reach = lit ? radius + 3 : radius
                                let box = CGRect(x: seed.place.x - reach, y: seed.place.y - reach, width: reach * 2, height: reach * 2)
                                context.fill(Path(ellipseIn: box), with: .color(seed.color.opacity(lit ? 1 : 0.82)))
                                if lit { context.stroke(Path(ellipseIn: box.insetBy(dx: -2.5, dy: -2.5)), with: .color(.primary), lineWidth: 1.5) }
                            }
                        }
                        PictureScrub<Int>(find: { point in
                            nearestSpot(seeds.map { PictureSpot(id: $0.id, frame: CGRect(x: $0.place.x - radius, y: $0.place.y - radius, width: radius * 2, height: radius * 2), corner: radius) }, to: point, reach: 24)
                        }, callout: { _ in nil }, tap: { shown = $0 }, reached: { shown = $0 }, ringed: false)
                    }
                    .frame(width: side, height: side)
                    .frame(maxWidth: .infinity)
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)

            if let name = names.first(where: { $0.number == shown }) {
                Button { open(name) } label: { NameLine(name: name, caption: petals.first { $0.names.contains(name) }?.title) }
                    .buttonStyle(.plain)
            }
            FlowLegend(items: petals.filter { !$0.names.isEmpty }.map { ($0.title, $0.color, $0.names.count) })
        }
    }
}

/// A name on one line of a picture: its Arabic, how it is said and what it means, and the way into its page.
private struct NameLine: View {
    @Environment(\.appearance) private var appearance
    let name: NameOfAllah
    var caption: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                // In Arabic script the name itself is at the other end: no Latin letters and no English meaning, as on the names' own page.
                if !AppLanguage.isArabicScript { Text(name.transliteration).font(.headline).lineLimit(1).minimumScaleFactor(0.6) }
                if !AppLanguage.isArabicScript { Text(name.meaning.localizedDisplay).font(.subheadline).foregroundStyle(.secondary) }
                if let caption { Text(caption).font(AppLanguage.isArabicScript ? .headline : .caption).foregroundStyle(AppLanguage.isArabicScript ? Color.primary : Color.secondary) }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Text(verbatim: name.name.shownTashkeel).arabicName(.title, weight: .semibold)
                .foregroundStyle(appearance.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Image(systemName: "chevron.forward").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14).padding(.vertical, 12)
        .frame(minHeight: 84)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(appearance.accent.opacity(0.1)))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

#if HAS_QURAN
// MARK: - Side by side at the close of an ayah

/// Two names that close an ayah together, and where: the last two words of the ayah, both names of Allah
/// there. Counted over the Hafs text by Scripts' own pass and read place by place, leaving out the ten
/// places the same words are someone or something else (the Prophet in 9:128, Yusuf in 12:55, the Book in
/// 43:4, man in 76:2, and the like). `NamesPicturesTests` counts them again from the text.
struct NamePair: Identifiable, Hashable {
    let first: Int
    let second: Int
    let places: [String]
    var id: String { "\(first)-\(second)" }

    /// Names outside the list of ninety-nine that the Quran closes ayahs with, numbered past its end.
    static let others: [Int: (arabic: String, said: String)] = [
        100: ("\u{0627}\u{0644}\u{0642}\u{064E}\u{062F}\u{0650}\u{064A}\u{0631}", "Al-Qadīr"),
        101: ("\u{0627}\u{0644}\u{0634}\u{0651}\u{064E}\u{0627}\u{0643}\u{0650}\u{0631}", "Ash-Shākir"),
        102: ("\u{0627}\u{0644}\u{062E}\u{064E}\u{0644}\u{0651}\u{064E}\u{0627}\u{0642}", "Al-Khallāq"),
        103: ("\u{0627}\u{0644}\u{0642}\u{064E}\u{0631}\u{0650}\u{064A}\u{0628}", "Al-Qarīb"),
        104: ("\u{0627}\u{0644}\u{0645}\u{064E}\u{0644}\u{0650}\u{064A}\u{0643}", "Al-Malīk"),
    ]

    static func arabic(_ number: Int) -> String {
        others[number]?.arabic ?? NamesViewModel.shared.namesOfAllah.first { $0.number == number }?.name ?? ""
    }

    static func said(_ number: Int) -> String {
        others[number]?.said ?? NamesViewModel.shared.namesOfAllah.first { $0.number == number }?.transliteration ?? ""
    }

    var title: String {
        AppLanguage.isArabicScript ? "\(Self.arabic(first)) \(Self.arabic(second))" : "\(Self.said(first)) \(Self.said(second))"
    }

    static let all: [NamePair] = table.split(separator: "\n").map { line in
        let words = line.split(separator: " ").map(String.init)
        return NamePair(first: Int(words[0]) ?? 0, second: Int(words[1]) ?? 0, places: Array(words[2...]))
    }

    /// The names round the wheel, set so that the ones that meet most sit nearest each other.
    static let wheel = [16, 14, 53, 8, 46, 45, 19, 26, 27, 31, 30, 101, 102, 18, 103, 44, 70, 104, 33, 36, 37, 78, 63, 62, 66, 15, 48, 55, 42, 88, 56, 79, 47, 1, 83, 80, 2, 34, 35, 32, 82, 100]

    private static let table = """
34 2 2:173 2:182 2:192 2:199 2:218 2:226 3:31 3:89 3:129 4:23 4:25 4:96 4:100 4:106 4:110 4:129 4:152 5:3 5:34 5:39 5:74 5:98 6:54 6:145 6:165 7:153 7:167 8:69 8:70 9:5 9:27 9:91 9:99 9:102 10:107 11:41 12:53 12:98 14:36 15:49 16:18 16:110 16:115 16:119 24:5 24:22 24:33 24:62 25:6 25:70 27:11 28:16 33:5 33:24 33:50 33:59 33:73 39:53 41:32 42:5 46:8 48:14 49:5 49:14 57:28 58:12 60:7 60:12 64:14 66:1 73:20
8 46 2:129 2:209 2:220 2:228 2:240 2:260 3:6 3:18 3:62 3:126 4:56 4:158 4:165 5:38 5:118 8:10 8:49 8:63 8:67 9:40 9:71 14:4 16:60 27:9 29:26 29:42 30:27 31:9 31:27 34:27 35:2 39:1 40:8 42:3 45:2 45:37 46:2 48:7 48:19 57:1 59:1 59:24 60:5 61:1 62:1 62:3 64:18
26 19 2:127 2:137 2:181 2:224 2:227 2:244 2:256 3:34 3:35 3:121 4:148 5:76 6:13 6:115 7:200 8:17 8:42 8:53 8:61 9:98 9:103 10:65 12:34 21:4 24:21 24:60 26:220 29:5 29:60 41:36 44:6 49:1
19 46 2:32 4:11 4:17 4:24 4:26 4:92 4:104 4:111 4:170 8:71 9:15 9:28 9:60 9:97 9:106 9:110 12:6 12:83 12:100 22:52 24:18 24:58 24:59 33:1 48:4 49:8 60:10 66:2 76:30
8 2 26:9 26:68 26:104 26:122 26:140 26:159 26:175 26:191 26:217 30:5 32:6 36:5 44:42
26 27 4:58 4:134 17:1 22:61 22:75 31:28 40:20 40:56 42:11 58:1
88 56 2:267 4:131 14:8 22:64 31:12 31:26 35:15 57:24 60:6 64:6
80 2 2:37 2:54 2:128 2:160 4:16 4:64 9:104 9:118 49:12
83 2 2:143 9:117 16:7 16:47 22:65 24:20 57:9 59:10
45 19 2:115 2:247 2:261 2:268 3:73 5:54 24:32
46 19 6:83 6:128 6:139 15:25 27:6 43:84 51:30
53 8 11:66 22:40 22:74 33:25 42:19 57:25 58:21
1 2 1:1 1:3 2:163 27:30 41:2 59:22
8 19 6:96 27:78 36:38 40:2 41:12 43:9
66 15 12:39 13:16 14:48 38:65 39:4 40:16
30 31 6:103 22:63 31:16 33:34 67:14
31 27 17:17 17:30 17:96 35:31 42:27
36 37 4:34 22:62 31:30 34:23 40:12
19 31 4:35 31:34 49:13 66:3
19 100 16:70 30:54 35:44 42:50
34 32 2:225 2:235 3:155 5:101
46 31 6:18 6:73 11:1 34:1
82 34 4:43 4:99 22:60 58:2
8 14 38:66 39:5 40:42
8 56 14:1 34:6 85:8
19 32 4:12 22:59 33:51
34 35 35:30 35:34 42:23
8 34 35:28 67:2
32 34 17:44 35:41
36 33 2:255 42:4
101 19 2:158 4:147
102 19 15:86 36:81
2 34 34:2
2 47 11:90
8 16 38:9
8 70 54:42
18 19 34:26
26 103 34:50
34 47 85:14
35 32 64:17
36 46 42:51
37 78 13:9
45 46 4:130
46 56 41:42
55 56 42:28
56 48 11:73
62 63 3:2
79 2 52:28
80 46 24:10
82 100 4:149
88 32 2:263
88 42 27:40
103 44 11:61
104 70 54:55
"""
}

/// Every name that closes an ayah beside another, round a ring, a thread between two for the ayahs they
/// close together: the thicker, the more. Touch a name and only its own threads stay lit.
private struct NamesThreads: View {
    let open: (NamePair) -> Void

    @Environment(\.appearance) private var appearance
    @State private var lit = 2

    private static let threads: [(a: Int, b: Int, count: Int)] = {
        var sums: [[Int]: Int] = [:]
        for pair in NamePair.all { sums[[min(pair.first, pair.second), max(pair.first, pair.second)], default: 0] += pair.places.count }
        return sums.map { ($0.key[0], $0.key[1], $0.value) }.sorted { $0.count < $1.count }
    }()
    private static let totals: [Int: Int] = threads.reduce(into: [:]) { $0[$1.a, default: 0] += $1.count; $0[$1.b, default: 0] += $1.count }

    private static func turn(_ number: Int) -> Double {
        (Double(NamePair.wheel.firstIndex(of: number) ?? 0) + 0.5) / Double(NamePair.wheel.count) * 2 * .pi
    }

    var body: some View {
        let mine = NamePair.all.filter { $0.first == lit || $0.second == lit }
        VStack(alignment: .leading, spacing: 14) {
            HeightFromWidth(height: { min($0, 400) }) {
                GeometryReader { geometry in
                    let side = min(geometry.size.width, geometry.size.height), middle = CGPoint(x: side / 2, y: side / 2)
                    let ring = side / 2 - 50
                    let place = { (number: Int, reach: CGFloat) -> CGPoint in
                        CGPoint(x: middle.x + reach * CGFloat(sin(Self.turn(number))), y: middle.y - reach * CGFloat(cos(Self.turn(number))))
                    }
                    ZStack(alignment: .topLeading) {
                        Canvas { context, _ in
                            for thread in Self.threads.filter({ $0.a != lit && $0.b != lit }) + Self.threads.filter({ $0.a == lit || $0.b == lit }) {
                                let on = thread.a == lit || thread.b == lit
                                var path = Path()
                                path.move(to: place(thread.a, ring))
                                path.addQuadCurve(to: place(thread.b, ring), control: middle)
                                context.stroke(path, with: .color(on ? appearance.accent : Color.primary.opacity(0.1)),
                                               style: StrokeStyle(lineWidth: 0.8 + 1.25 * CGFloat(Double(thread.count).squareRoot()), lineCap: .round))
                            }
                            for number in NamePair.wheel {
                                let on = number == lit, reach = 2.5 + 0.6 * CGFloat(Double(Self.totals[number] ?? 0).squareRoot()), spot = place(number, ring)
                                context.fill(Path(ellipseIn: CGRect(x: spot.x - reach, y: spot.y - reach, width: reach * 2, height: reach * 2)),
                                             with: .color(on ? Color.primary : appearance.accent))
                            }
                        }
                        ForEach(NamePair.wheel, id: \.self) { number in
                            let turn = Self.turn(number), left = turn > .pi
                            Text(verbatim: NamePair.arabic(number).replacingOccurrences(of: "\n", with: " ").shownTashkeel)
                                .arabicName(.caption, weight: number == lit ? .bold : .medium)
                                .uprightArabic()
                                .foregroundStyle(number == lit ? appearance.accent : Color.primary.opacity(0.9))
                                .fixedSize()
                                .frame(width: 46, alignment: left ? .trailing : .leading)
                                .rotationEffect(.radians(turn - .pi / 2 + (left ? .pi : 0)))
                                .position(place(number, ring + 31))
                        }
                        PictureScrub<Int>(find: { point in
                            let across = point.x - middle.x, down = point.y - middle.y
                            guard hypot(across, down) > ring * 0.45 else { return nil }
                            let turn = (atan2(Double(across), Double(-down)) + 2 * .pi).truncatingRemainder(dividingBy: 2 * .pi)
                            let number = NamePair.wheel[min(Int(turn / (2 * .pi) * Double(NamePair.wheel.count)), NamePair.wheel.count - 1)]
                            let spot = place(number, ring)
                            return PictureSpot(id: number, frame: CGRect(x: spot.x - 4, y: spot.y - 4, width: 8, height: 8))
                        }, callout: { _ in nil }, tap: { lit = $0 }, reached: { lit = $0 }, ringed: false)
                    }
                    .frame(width: side, height: side)
                    .frame(maxWidth: .infinity)
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            .dynamicTypeSize(.large)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(AppLanguage.isArabicScript ? NamePair.arabic(lit).shownTashkeel : NamePair.said(lit)).font(.headline)
                    Spacer(minLength: 8)
                    CountPill(count: Self.totals[lit] ?? 0, countText: String(localized: "\(Self.totals[lit] ?? 0) ayahs"))
                }
                // Every pair, so the bars add up to the count over them.
                DataRowChart(bars: mine.map { DataBar(id: $0.id, label: $0.title, value: Double($0.places.count), spoken: String(localized: "\($0.places.count) ayahs")) },
                             labelLimit: 190, tint: appearance.accent) { bar in
                    if let pair = mine.first(where: { $0.id == bar.id }) { open(pair) }
                }
            }
        }
    }
}

/// The ayahs two names close together, each the reader's own row.
private struct NamePairAyahs: View {
    @ObservedObject private var quranData = QuranData.shared
    @State private var rowSheet: AyahRowSheetRequest?
    @State private var openedVerse: HighlightedAyahRef?
    let pair: NamePair

    var body: some View {
        let found = pair.places.compactMap { place -> (place: String, surah: Surah, ayah: Ayah)? in
            let parts = place.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2, let surah = quranData.surah(parts[0]), let ayah = quranData.ayah(surah: parts[0], ayah: parts[1]) else { return nil }
            return (place, surah, ayah)
        }
        List {
            Group {
                Section {
                    // By its place ("3:129"): an ayah's own id is its number in its surah, and 4:129 has the same.
                    ForEach(found, id: \.place) { match in
                        let words = match.ayah.textArabic.split(separator: " ").count
                        ListedAyahRow(surah: match.surah, ayah: match.ayah, markedWords: [words - 2, words - 1],
                                      onOpen: { surahID, ayahID in openedVerse = HighlightedAyahRef(surahID: surahID, ayahID: ayahID) },
                                      sheet: $rowSheet)
                    }
                } header: {
                    SectionPillHeader(title: String(localized: "AYAHS"), count: found.count)
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "namesOfAllah")
        .navigationTitle(pair.title)
        .navigationBarTitleDisplayMode(.inline)
        .listedAyahSheets($rowSheet)
        .pushDestination(item: $openedVerse) { verse in
            if let surah = quranData.surah(verse.surahID) { SurahView(surah: surah, ayah: verse.ayahID) }
        }
    }
}

// MARK: - Asked by name

/// What was asked of Allah in the Quran, joined to the names it was asked by. Touch either end.
private struct AskedByName: View {
    private struct Ask: Identifiable {
        let id: String
        let who: String
        let what: String
        let names: [Int]
    }

    private static let asks: [Ask] = [
        Ask(id: "2:127", who: String(localized: "Ibrahim and Ismaeel"), what: String(localized: "Accept this from us"), names: [26, 19]),
        Ask(id: "3:35", who: String(localized: "The wife of Imran"), what: String(localized: "Accept what I have pledged"), names: [26, 19]),
        Ask(id: "2:129", who: String(localized: "Ibrahim and Ismaeel"), what: String(localized: "Send them a messenger"), names: [8, 46]),
        Ask(id: "60:5", who: String(localized: "Ibrahim and those with him"), what: String(localized: "Forgive us"), names: [8, 46]),
        Ask(id: "40:8", who: String(localized: "The angels, for the believers"), what: String(localized: "Admit them to the Gardens"), names: [8, 46]),
        Ask(id: "2:128", who: String(localized: "Ibrahim and Ismaeel"), what: String(localized: "Accept our repentance"), names: [80, 2]),
        Ask(id: "59:10", who: String(localized: "The believers who came after"), what: String(localized: "Forgive us and our brothers"), names: [83, 2]),
        Ask(id: "3:8", who: String(localized: "Those firm in knowledge"), what: String(localized: "Do not let our hearts deviate"), names: [16]),
        Ask(id: "38:35", who: String(localized: "names.sulayman", defaultValue: "Sulayman"), what: String(localized: "Forgive me, and grant me a kingdom"), names: [16]),
    ]
    private static let names = [26, 19, 8, 46, 80, 2, 83, 16]
    /// Taller rows in a language where a plea and its speaker can both run to two lines.
    private static let roomy: CGFloat = asks.contains {
        DataTextWidth.widest([$0.what], size: 13, weight: .semibold) > 180 && DataTextWidth.widest(["\($0.who), \($0.id)"], size: 11) > 180
    } ? 1.32 : 1

    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var direction
    @ScaledMetric(relativeTo: .footnote) private var line: CGFloat = 56
    @State private var lit: Set<String> = ["2:127"]

    private var row: CGFloat { line * Self.roomy }

    var body: some View {
        let height = row * CGFloat(Self.asks.count), step = height / CGFloat(Self.names.count)
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Self.asks) { ask in
                    let on = lit.contains(ask.id)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(ask.what).font(.footnote.weight(.semibold)).foregroundStyle(on ? Color.primary : Color.secondary)
                        Text(verbatim: "\(ask.who)\(AppLanguage.isArabicScript ? "،" : ",") \(ask.id)".localizedDigits.interfaceParagraph).font(.caption2).foregroundStyle(.secondary)
                    }
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, minHeight: row, maxHeight: row, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture { pick([ask.id]) }
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(ask.names.map(NamePair.said).joined(separator: ", "))
                }
            }
            .frame(maxWidth: .infinity)
            Canvas { context, size in
                let mirrored = direction == .rightToLeft
                for on in [false, true] {
                    for (index, ask) in Self.asks.enumerated() where lit.contains(ask.id) == on {
                        for name in ask.names {
                            let from = CGPoint(x: mirrored ? size.width : 0, y: row * (CGFloat(index) + 0.5))
                            let to = CGPoint(x: mirrored ? 0 : size.width, y: step * (CGFloat(Self.names.firstIndex(of: name) ?? 0) + 0.5))
                            var path = Path()
                            path.move(to: from)
                            path.addCurve(to: to, control1: CGPoint(x: size.width / 2, y: from.y), control2: CGPoint(x: size.width / 2, y: to.y))
                            context.stroke(path, with: .color(on ? appearance.accent : Color.primary.opacity(0.13)), style: StrokeStyle(lineWidth: on ? 3 : 1.6, lineCap: .round))
                        }
                    }
                }
            }
            .frame(width: 58, height: height)
            .accessibilityHidden(true)
            VStack(spacing: 0) {
                ForEach(Self.names, id: \.self) { name in
                    let on = Self.asks.contains { lit.contains($0.id) && $0.names.contains(name) }
                    // The spacing is for the letters that hang under the line (ع, م).
                    VStack(spacing: 5) {
                        Text(verbatim: NamePair.arabic(name).shownTashkeel).arabicName(.title3, weight: .semibold)
                            .foregroundStyle(on ? appearance.accent : Color.secondary)
                        if !AppLanguage.isArabicScript { Text(NamePair.said(name)).font(.caption2).foregroundStyle(on ? Color.primary : Color.secondary) }
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(width: 88, height: step)
                    .contentShape(Rectangle())
                    .onTapGesture { pick(Set(Self.asks.filter { $0.names.contains(name) }.map(\.id))) }
                    .accessibilityHidden(true)
                }
            }
        }
        // On a wide screen the threads would start a hand away from the words they join.
        .frame(maxWidth: 460)
        .frame(maxWidth: .infinity)
        if lit.count == 1, let ask = lit.first {
            PictureSource("quran:\(ask)", String(localized: "Quran \(ask)"))
        }
    }

    private func pick(_ asks: Set<String>) {
        Settings.shared.hapticFeedback()
        withAnimation(.easeInOut(duration: 0.2)) { lit = asks }
    }
}
#endif

// MARK: - Two sides of one meaning

/// Names the revelation sets opposite each other, the words that set them so between them.
private struct NamesFacing: View {
    private struct Facing: Identifiable {
        let id: Int
        let other: Int
        let words: String
        let source: (link: String, cite: String)
    }

    private static let rows: [Facing] = [
        Facing(id: 73, other: 74, words: String(localized: "Nothing before Him, nothing after Him"), source: ("muslim:2713", "Muslim 2713")),
        Facing(id: 75, other: 76, words: String(localized: "Nothing above Him, nothing beyond Him"), source: ("muslim:2713", "Muslim 2713")),
        Facing(id: 60, other: 61, words: String(localized: "He gives life and causes death"), source: ("quran:57:2", "Quran 57:2")),
        Facing(id: 58, other: 59, words: String(localized: "He originates and He repeats"), source: ("quran:85:13", "Quran 85:13")),
        Facing(id: 20, other: 21, words: String(localized: "He withholds and He grants abundance"), source: ("quran:2:245", "Quran 2:245")),
        Facing(id: 24, other: 25, words: String(localized: "He honors whom He wills and humbles whom He wills"), source: ("quran:3:26", "Quran 3:26")),
        Facing(id: 22, other: 23, words: String(localized: "He lowers the scale and raises it"), source: ("muslim:179", "Muslim 179")),
        Facing(id: 71, other: 72, words: String(localized: "He brings forward and He puts back"), source: ("bukhari:1120", "Bukhārī 1120")),
    ]

    let names: [NameOfAllah]
    let open: (NameOfAllah) -> Void
    @Environment(\.appearance) private var appearance

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Self.rows) { row in
                VStack(spacing: 7) {
                    HStack(alignment: .center, spacing: 8) {
                        side(row.id)
                        // A thread from one to the other.
                        ZStack {
                            Capsule().fill(appearance.accent.opacity(0.35)).frame(height: 2)
                            HStack { Circle().frame(width: 7, height: 7); Spacer(minLength: 0); Circle().frame(width: 7, height: 7) }.foregroundStyle(appearance.accent)
                        }
                        .frame(width: 50)
                        .accessibilityHidden(true)
                        side(row.other)
                    }
                    Text(row.words).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    PictureSource(row.source.link, row.source.cite)
                }
                .padding(.vertical, 12)
                if row.id != Self.rows.last?.id { Divider() }
            }
        }
    }

    @ViewBuilder
    private func side(_ number: Int) -> some View {
        if let name = names.first(where: { $0.number == number }) {
            Button { open(name) } label: {
                VStack(spacing: 5) {
                    Text(verbatim: name.name.shownTashkeel).arabicName(.title2, weight: .semibold).foregroundStyle(appearance.accent)
                    if !AppLanguage.isArabicScript { Text(name.transliteration).font(.caption.weight(.semibold)) }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                // Its own height, or a pair with longer words under it shrinks its names to make room.
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - One root, two names

private struct NameRoots: View {
    let names: [NameOfAllah]
    let open: (NameOfAllah) -> Void
    /// The root's own page, from its letters.
    let openRoot: (String) -> Void
    @Environment(\.appearance) private var appearance

    private var families: [(root: String, names: [NameOfAllah])] {
        let store = NamesDetailsStore.shared
        var groups: [String: [NameOfAllah]] = [:]
        for name in names { if let root = store.detail(name.number)?.root, !root.isEmpty { groups[root, default: []].append(name) } }
        return groups.filter { $0.value.count > 1 }.map { ($0.key, $0.value.sorted { $0.number < $1.number }) }.sorted { $0.names[0].number < $1.names[0].number }
    }

    var body: some View {
        SummaryTileGrid(columns: 2, spacing: 10) {
            ForEach(families, id: \.root) { family in
                VStack(spacing: 10) {
                    Button { openRoot(family.root) } label: {
                        Text(verbatim: family.root).arabicName(.title3, weight: .bold)
                            .foregroundStyle(appearance.accent)
                            .padding(.horizontal, 12).padding(.vertical, 3)
                            .background(Capsule().fill(appearance.accent.opacity(0.14)))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(String(localized: "Root \(family.root)"))
                    ForEach(family.names) { name in
                        Button { open(name) } label: {
                            VStack(spacing: 4) {
                                Text(verbatim: name.name.shownTashkeel).arabicName(.title3, weight: .semibold)
                                if !AppLanguage.isArabicScript { Text(name.transliteration).font(.caption.weight(.semibold)) }
                                if !AppLanguage.isArabicScript { Text(name.meaning.localizedDisplay).font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center) }
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.primary.opacity(0.05)))
            }
        }
    }
}

// MARK: - The page

struct NamesPicturesView: View {
    @ObservedObject private var namesData = NamesViewModel.shared
    @ObservedObject private var readiness = NamesDetailsStore.shared.readiness
    @State private var opened: NameOfAllah?
    #if HAS_QURAN
    @State private var openedPair: NamePair?
    @State private var openedRoot: Int?
    #endif

    var body: some View {
        let names = namesData.namesOfAllah
        List {
            Group {
                SceneSection(scene: "nightSky")
                if readiness.isLoaded, !names.isEmpty {
                    Section {
                        DataChartBlock(title: String(localized: "Touch a seed to read its name"), note: nil) { NamesSunflower(names: names) { opened = $0 } }
                    } header: {
                        ResourceSectionHeader(String(localized: "ALL NINETY-NINE"), icon: "circle.hexagongrid")
                    }

                    #if HAS_QURAN
                    Section {
                        DataChartBlock(title: String(localized: "\(NamePair.all.reduce(0) { $0 + $1.places.count }) ayahs close with two of His names"),
                                       note: String(localized: "Each thread joins two names that end an ayah together. Touch a name for its own, and a pair for its ayahs.")) {
                            NamesThreads { openedPair = $0 }
                        }
                        DataChartBlock(title: String(localized: "Surah by surah"), note: nil) {
                            SurahColumns(values: Self.bySurah, color: DataPalette.categorical(2), label: String(localized: "Ayahs that close with two of His names, surah by surah")) { index in
                                DataCallout(QuranData.shared.surah(index + 1)?.nameTransliteration ?? "", value: String(localized: "\(Int(Self.bySurah[index])) ayahs"))
                            }
                        }
                    } header: {
                        ResourceSectionHeader(String(localized: "SIDE BY SIDE IN THE QURAN"), icon: "point.3.connected.trianglepath.dotted")
                    }

                    Section {
                        DataChartBlock(title: String(localized: "What they asked, and the name they asked by"), note: nil) { AskedByName() }
                    } header: {
                        ResourceSectionHeader(String(localized: "CALLING ON HIM BY THEM"), icon: "hands.sparkles")
                    }
                    #endif

                    Section {
                        DataChartBlock(title: String(localized: "Said together, each completes the other"), note: nil) { NamesFacing(names: names) { opened = $0 } }
                    } header: {
                        ResourceSectionHeader(String(localized: "TWO BY TWO"), icon: "arrow.left.and.right")
                    }

                    Section {
                        DataChartBlock(title: String(localized: "Two names grown from the same three letters"), note: nil) { NameRoots(names: names, open: { opened = $0 }, openRoot: openRoot) }
                    } header: {
                        ResourceSectionHeader(String(localized: "ONE ROOT, TWO NAMES"), icon: "leaf")
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "namesOfAllah")
        .navigationTitle(String(localized: "The Names in Pictures"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { NamesDetailsStore.shared.prewarm(); namesData.retryIfNeeded() }
        .pushDestination(item: $opened) { NameDetailView(name: $0) }
        #if HAS_QURAN
        .pushDestination(item: $openedPair) { NamePairAyahs(pair: $0) }
        .pushDestination(item: $openedRoot) { RootOccurrencesView(rootID: $0) }
        #endif
    }

    private func openRoot(_ letters: String) {
        #if HAS_QURAN
        guard let id = RootMeaningStore.shared.id(ofLetters: letters) else { return }
        Settings.shared.hapticFeedback()
        openedRoot = id
        #endif
    }

    #if HAS_QURAN
    static let bySurah: [Double] = {
        var sums = Array(repeating: 0.0, count: 114)
        for place in NamePair.all.flatMap(\.places) { if let surah = Int(place.prefix { $0 != ":" }) { sums[surah - 1] += 1 } }
        return sums
    }()
    #endif
}

/// The sunflower in miniature, for the door on the Names page.
struct SunflowerPlate: View {
    var body: some View {
        Canvas { context, size in
            let golden = Double.pi * (3 - 5.0.squareRoot()), middle = CGPoint(x: size.width / 2, y: size.height / 2)
            for index in 0 ..< 60 {
                let turn = (Double(index) * golden).truncatingRemainder(dividingBy: 2 * .pi), reach = size.height / 2 / 7.8 * CGFloat((Double(index) + 0.6).squareRoot())
                let spot = CGPoint(x: middle.x + reach * CGFloat(sin(turn)), y: middle.y - reach * CGFloat(cos(turn)))
                context.fill(Path(ellipseIn: CGRect(x: spot.x - 1.9, y: spot.y - 1.9, width: 3.8, height: 3.8)), with: .color(DataPalette.categorical(Int(turn / (2 * .pi) * 8))))
            }
        }
    }
}
#endif
