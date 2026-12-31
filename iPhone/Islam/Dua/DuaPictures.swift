#if os(iOS)
import SwiftUI

// Duas in pictures (Abu, 2026-12-16): the hours a dua is answered on today's own ring, what Allah answers
// to each ayah of al-Fatihah, the order of a dua and its three answers as one road, the whole of Hisn
// al-Muslim as one mosaic, and where the Quran's Rabbana duas are. Every claim opens its narration.

// MARK: - The hours

private struct DuaHours: View {
    private struct Row: Identifiable {
        let id: String
        let title: String
        let detail: String?
        let color: Color?
        var systemImage: String? = nil
        let sources: [(link: String, cite: String)]
    }

    let day: WorshipDay
    @Environment(\.appearance) private var appearance

    private var isFriday: Bool { Calendar.current.component(.weekday, from: Date()) == 6 }

    /// Friday is twelve hours, sunrise to sunset: the last of them, after Asr.
    private var friday: (start: Date, end: Date) {
        (day.maghrib.addingTimeInterval(-day.maghrib.timeIntervalSince(day.sunrise) / 12), day.maghrib)
    }

    private var moments: [WorshipMoment] {
        var moments = [
            WorshipMoment(id: "third", title: String(localized: "The last third of the night"), color: DataPalette.categorical(6), spans: [(day.lastThird, day.fajr)]),
            WorshipMoment(id: "adhan", title: String(localized: "Between the adhan and the iqaamah"), color: appearance.accent, points: day.prayers.map(\.time)),
        ]
        if isFriday { moments.append(WorshipMoment(id: "friday", title: String(localized: "Friday\u{2019}s last hour"), color: DataPalette.categorical(1), spans: [friday])) }
        return moments
    }

    private var rows: [Row] {
        func hours(_ span: (start: Date, end: Date)) -> String { String(localized: "\(Settings.shared.formatDate(span.start)) to \(Settings.shared.formatDate(span.end))") }
        return [
            Row(id: "third", title: String(localized: "The last third of the night"), detail: hours((day.lastThird, day.fajr)), color: DataPalette.categorical(6),
                sources: [("bukhari:1145", "Bukhārī 1145; Muslim 758")]),
            Row(id: "adhan", title: String(localized: "Between the adhan and the iqaamah"), detail: String(localized: "Five times a day"), color: appearance.accent,
                sources: [("abudawud:521", "Abū Dāwūd 521, Ṣaḥīḥ")]),
            Row(id: "friday", title: String(localized: "Friday\u{2019}s last hour"), detail: String(localized: "About \(Settings.shared.formatDate(friday.start)) until Maghrib"), color: DataPalette.categorical(1),
                sources: [("abudawud:1048", "Abū Dāwūd 1048, Ṣaḥīḥ")]),
            Row(id: "sujood", title: String(localized: "In prostration"), detail: String(localized: "The nearest a servant is to their Lord"), color: nil, systemImage: "arrow.down.to.line",
                sources: [("muslim:482", "Muslim 482")]),
            Row(id: "waking", title: String(localized: "On waking in the night"), detail: String(localized: "With the words of the hadith first"), color: nil, systemImage: "moon.zzz",
                sources: [("bukhari:1154", "Bukhārī 1154")]),
            Row(id: "three", title: String(localized: "A traveler, a parent, anyone wronged"), detail: String(localized: "Three duas with no doubt about them"), color: nil, systemImage: "person.3",
                sources: [("abudawud:1536", "Abū Dāwūd 1536, Ḥasan")]),
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            WorshipDial(day: day, moments: moments)
            ForEach(rows) { row in
                HStack(alignment: .top, spacing: 10) {
                    Group {
                        if let image = row.systemImage { Image(systemName: image).font(.footnote.weight(.semibold)).foregroundStyle(appearance.accent).insidePicture() }
                        else { Circle().fill(row.color ?? .gray).frame(width: 10, height: 10).padding(.top, 5) }
                    }
                    .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.title).font(.subheadline.weight(.semibold))
                        if let detail = row.detail { Text(detail).font(.caption).monospacedDigit().foregroundStyle(.secondary) }
                        ForEach(row.sources, id: \.link) { PictureSource($0.link, $0.cite) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
            }
        }
    }
}

// MARK: - Al-Fatihah, answered

#if HAS_QURAN
/// The surah Allah divided between Himself and His servant: each ayah beside what He answers to it, the
/// praise in one color, the asking in another, and the ayah between them in both.
private struct FatihahAnswered: View {
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    private static let answers: [(ayahs: ClosedRange<Int>, said: String)] = [
        (2 ... 2, String(localized: "My servant has praised Me.")),
        (3 ... 3, String(localized: "My servant has extolled Me.")),
        (4 ... 4, String(localized: "My servant has glorified Me.")),
        (5 ... 5, String(localized: "This is between Me and My servant, and My servant shall have what he asks.")),
        (6 ... 7, String(localized: "This is for My servant, and My servant shall have what he asks.")),
    ]

    private static let praise = DataPalette.categorical(0), asking = DataPalette.categorical(5)
    /// The reader's own quote marks: „ “ in German, « » in French.
    private static let locale = Locale(identifier: AppLanguage.code)
    private static let open = locale.quotationBeginDelimiter ?? "\u{201C}", close = locale.quotationEndDelimiter ?? "\u{201D}"
    /// There from the first frame when the Quran is in memory, which it is on all but a cold launch.
    @State private var ayahs = FatihahAnswered.read()

    private static func read() -> [Int: String] {
        Dictionary(uniqueKeysWithValues: (QuranData.shared.quran.first?.ayahs ?? []).map { ($0.id, $0.textHafs) })
    }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Self.answers.indices, id: \.self) { index in
                let answer = Self.answers[index]
                HStack(alignment: .top, spacing: 12) {
                    Rectangle()
                        .fill(LinearGradient(colors: index < 3 ? [Self.praise, Self.praise] : index > 3 ? [Self.asking, Self.asking] : [Self.praise, Self.asking], startPoint: .top, endPoint: .bottom))
                        .frame(width: 5)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(verbatim: answer.ayahs.compactMap { ayahs[$0] }.joined(separator: " "))
                            .font(.custom(Settings.shared.quranArabicFontName(for: nil), size: 22, relativeTo: .title3))
                            .arabicFontDesign(custom: true)
                            .multilineTextAlignment(.trailing)
                            .lineSpacing(6)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .environment(\.layoutDirection, .leftToRight)
                        Text(verbatim: Self.open + answer.said + Self.close)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(index < 3 ? Self.praise : index > 3 ? Self.asking : Color.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 9)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
            .clipShape(Rectangle())
            InkLegend {
                InkKey(title: String(localized: "His")) { RoundedRectangle(cornerRadius: 2).fill(Self.praise).frame(width: 14, height: 5) }
                InkKey(title: String(localized: "His servant\u{2019}s")) { RoundedRectangle(cornerRadius: 2).fill(Self.asking).frame(width: 14, height: 5) }
            }
            .padding(.top, 10)
            PictureSource("muslim:395", "Muslim 395").frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
        }
        .task {
            guard ayahs.isEmpty else { return }
            QuranData.shared.ensureLoading()
            await QuranData.shared.waitUntilCoreLoaded()
            ayahs = Self.read()
        }
    }
}

/// Where the Quran's Rabbana duas are, a column a surah.
struct RabbanaSurahs: View {
    let accent: Color
    @State private var names = QuranData.shared.quran.map(\.displayName)

    /// The forty of the Duas page, counted once.
    private static let counts = count(DuaLibrary.shared.collections.first { $0.title == "40 Rabbana Duas" }?.items ?? [])

    static func count(_ duas: [DuaItem]) -> [Int] {
        var counts = Array(repeating: 0, count: 114)
        for dua in duas {
            guard case let .quran(reference, _)? = dua.source, let surah = QuranQuoteReference(reference)?.surah, (1 ... 114).contains(surah) else { continue }
            counts[surah - 1] += 1
        }
        return counts
    }

    var body: some View {
        let counts = Self.counts
        SurahColumns(values: counts.map(Double.init), color: accent, height: 84, label: String(localized: "Where the Rabbana duas are")) { index in
            DataCallout(names.indices.contains(index) ? "\(index + 1). \(names[index])" : "\(index + 1)",
                        value: counts[index] == 1 ? String(localized: "1 dua") : String(localized: "\(counts[index]) duas"))
        }
        .task {
            guard names.isEmpty else { return }
            QuranData.shared.ensureLoading()
            await QuranData.shared.waitUntilCoreLoaded()
            names = QuranData.shared.quran.map(\.displayName)
        }
    }
}
#endif

// MARK: - The road of a dua

/// How the Prophet ﷺ said to order a dua, then the three things that can come of it.
private struct DuaRoad: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let accent = appearance.accent
        VStack(spacing: 0) {
            step(1, String(localized: "Praise Allah"), "sparkles", accent)
            stem(accent)
            step(2, String(localized: "Send blessings on the Prophet"), "heart.fill", accent)
            stem(accent)
            step(3, String(localized: "Ask for what you want"), "hands.sparkles.fill", accent)
            if dynamicTypeSize.isAccessibilitySize { stem(accent) } else {
                RoadFork().stroke(accent.opacity(0.5), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)).frame(height: 26)
            }
            SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 1 : 3, spacing: 8) {
                answer(String(localized: "Given soon"), "gift.fill", DataPalette.categorical(5))
                answer(String(localized: "Kept for the Hereafter"), "archivebox.fill", DataPalette.categorical(6))
                answer(String(localized: "A harm like it turned away"), "shield.fill", DataPalette.categorical(1))
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("As long as it is not for a sin or for cutting off family, and you do not give up on it.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                PictureSource("abudawud:1481", "Abū Dāwūd 1481, Ṣaḥīḥ")
                PictureSource("ahmed:11133", "Musnad Aḥmad 11133, Ḥasan")
                PictureSource("muslim:2735", "Muslim 2735")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 12)
        }
    }

    private func step(_ number: Int, _ title: String, _ image: String, _ color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: image).font(.body.weight(.semibold)).foregroundStyle(.white)
                .frame(width: 34, height: 34).background(Circle().fill(color))
            Text(title).font(.subheadline.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Text(verbatim: number.formatted()).font(.title3.weight(.bold)).monospacedDigit().foregroundStyle(color.opacity(0.6))
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(color.opacity(0.12)))
        .accessibilityElement(children: .combine)
    }

    private func stem(_ color: Color) -> some View {
        Rectangle().fill(color.opacity(0.5)).frame(width: 2, height: 12)
    }

    private func answer(_ title: String, _ image: String, _ color: Color) -> some View {
        VStack(spacing: 7) {
            Image(systemName: image).font(.title3).foregroundStyle(color).frame(height: 26)
            Text(title).font(.caption.weight(.semibold)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, 11).padding(.horizontal, 6)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(color.opacity(0.13)))
        .accessibilityElement(children: .combine)
    }

    /// One road parting into three.
    private struct RoadFork: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            for x in [rect.width / 6, rect.width * 5 / 6] {
                path.move(to: CGPoint(x: rect.midX, y: rect.midY))
                path.addLine(to: CGPoint(x: x, y: rect.midY))
                path.addLine(to: CGPoint(x: x, y: rect.maxY))
            }
            return path
        }
    }
}

// MARK: - Hisn al-Muslim

/// The book's 132 situations as one mosaic, each as large as its duas are many, colored by the part of
/// life it belongs to. A tap opens the situation.
struct HisnMosaic: View {
    /// The parts of life the mosaic is colored by: the book's own collections, then its chapters that are in none.
    enum Part: Int, CaseIterable {
        case prayer, day, people, home, death, trouble, remembrance, road, nature

        var title: String {
            switch self {
            case .prayer: return String(localized: "hisn.prayer", defaultValue: "Prayer")
            case .day: return String(localized: "Day and night")
            case .people: return String(localized: "Among people")
            case .home: return String(localized: "Food, clothes and home")
            case .death: return String(localized: "Illness and death")
            case .trouble: return String(localized: "Distress and protection")
            case .remembrance: return String(localized: "Remembrance and forgiveness")
            case .road: return String(localized: "Travel and Hajj")
            case .nature: return String(localized: "Weather and animals")
            }
        }

        var color: Color { self == .nature ? Color(.systemGray) : DataPalette.categorical([0, 3, 4, 1, 6, 7, 5, 2][rawValue]) }

        private static let chapters: [Part: Set<Int>] = [
            .prayer: [8, 9, 15, 26, 32, 33], .day: [29, 30, 31],
            .people: [47, 77, 78, 79, 80, 81, 84, 85, 86, 87, 89, 90, 91, 93, 106, 108, 109, 112, 113, 114, 122, 123, 132],
            .home: [2, 3, 4, 5, 6, 7, 68, 127], .death: [49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60],
            .trouble: [36, 37, 40, 41, 42, 43, 46, 82, 83, 92, 94, 124, 125, 126], .remembrance: [44, 107, 131], .road: [95],
            .nature: [61, 62, 63, 64, 65, 66, 67, 110, 111],
        ]

        static func of(_ number: String, shelves labels: Set<String>) -> Part? {
            if !labels.isDisjoint(with: ["Morning", "Evening", "Before Sleep", "Waking Up"]) { return .day }
            if !labels.isDisjoint(with: ["After Salaah", "Prayer", "Mosque"]) { return .prayer }
            if !labels.isDisjoint(with: ["Travel", "Hajj & Umrah"]) { return .road }
            if !labels.isDisjoint(with: ["Food", "Home"]) { return .home }
            if !labels.isDisjoint(with: ["Anxiety", "Protection"]) { return .trouble }
            if labels.contains("Forgiveness") { return .remembrance }
            return Int(number).flatMap { number in chapters.first { $0.value.contains(number) }?.key }
        }
    }

    let library: HisnDuasStore.Library
    let open: (HisnDuasStore.Category) -> Void

    var body: some View {
        var shelves: [String: Set<String>] = [:]
        for shelf in library.collections { for number in shelf.categoryNumbers { shelves[number, default: []].insert(shelf.label) } }
        let categories = library.categories.map { (category: $0, part: Part.of($0.number, shelves: shelves[$0.number] ?? []) ?? .nature) }
            .sorted { ($0.part.rawValue, -$0.category.count) < ($1.part.rawValue, -$1.category.count) }
        let parts = Part.allCases.map { part in categories.filter { $0.part == part } }.filter { !$0.isEmpty }
            .sorted { $0.reduce(0) { $0 + $1.category.count } > $1.reduce(0) { $0 + $1.category.count } }
        let byID = Dictionary(library.categories.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return VStack(spacing: 12) {
            HeightFromWidth(height: { min($0, 420) }) {
                GeometryReader { geometry in
                    let spots = spots(parts, in: CGRect(origin: .zero, size: geometry.size))
                    ZStack(alignment: .topLeading) {
                        Canvas { context, _ in
                            for spot in spots {
                                let box = spot.spot.frame
                                context.fill(Path(roundedRect: box, cornerRadius: 3), with: .color(spot.part.color.opacity(0.85)))
                                guard box.width > 30, box.height > 22, let category = byID[spot.spot.id] else { continue }
                                context.draw(Text(verbatim: category.count.formatted()).font(.system(size: min(box.height * 0.5, 22), weight: .bold)).foregroundColor(.white), at: CGPoint(x: box.midX, y: box.midY))
                            }
                        }
                        PictureScrub<String>(find: { point in spots.first { $0.spot.frame.contains(point) }?.spot }, callout: { id in
                            byID[id].map { DataCallout($0.displayLabel, value: $0.count == 1 ? String(localized: "1 dua") : String(localized: "\($0.count) duas")) }
                        }, tap: { id in byID[id].map(open) })
                    }
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(localized: "Hisn al-Muslim, every situation by its duas"))

            FlowLegend(items: parts.compactMap { part in part.first.map { ($0.part.title, $0.part.color, part.reduce(0) { $0 + $1.category.count }) } })
        }
    }

    private func spots(_ parts: [[(category: HisnDuasStore.Category, part: Part)]], in rect: CGRect) -> [(spot: PictureSpot<String>, part: Part)] {
        let blocks = treemap(parts.map { Double($0.reduce(0) { $0 + $1.category.count }) }, in: rect)
        return zip(parts, blocks).flatMap { part, block in
            zip(part, treemap(part.map { Double($0.category.count) }, in: block.insetBy(dx: 1.5, dy: 1.5))).map {
                (PictureSpot(id: $0.category.id, frame: $1.insetBy(dx: 0.75, dy: 0.75), corner: 3), $0.part)
            }
        }
    }
}

// MARK: - The page

struct DuaPicturesView: View {
    @Environment(\.appearance) private var appearance
    @State private var day = WorshipDay.today()
    @State private var library: HisnDuasStore.Library? = HisnDuasStore.shared.libraryIfLoaded
    @State private var opened: DuaCollection?

    /// Hisn al-Muslim and the Quran read ahead of the page, for its door.
    static func warm() async {
        QuranData.shared.ensureLoading()
        guard HisnDuasStore.shared.libraryIfLoaded == nil else { return }
        _ = await Task.detached(priority: .utility) { HisnDuasStore.shared.loaded() }.value
    }

    var body: some View {
        List {
            Group {
                SceneSection(scene: "dawn")
                Section {
                    DataChartBlock(title: String(localized: "The hours a dua is answered"),
                                   note: day.isExample ? String(localized: "An ordinary day. Set your location on the Adhan tab for your own times.") : nil) {
                        DuaHours(day: day)
                    }
                } header: {
                    ResourceSectionHeader(String(localized: "WHEN TO ASK"), icon: "clock")
                }

                Section {
                    DataChartBlock(title: String(localized: "From the first word to the answer"), note: nil) { DuaRoad() }
                } header: {
                    ResourceSectionHeader(String(localized: "HOW A DUA GOES"), icon: "arrow.triangle.branch")
                }

                #if HAS_QURAN
                Section {
                    DataChartBlock(title: String(localized: "What Allah answers to each ayah"), note: nil) { FatihahAnswered() }
                } header: {
                    ResourceSectionHeader(String(localized: "THE DUA IN EVERY PRAYER"), icon: "quote.opening")
                }
                #endif

                if let library {
                    Section {
                        DataChartBlock(title: String(localized: "Every situation, as large as its duas are many"), note: String(localized: "Touch one to read its name, tap it to open it.")) {
                            HisnMosaic(library: library) { opened = HisnDuaLibraryView.collection(for: $0, library: library) }
                        }
                    } header: {
                        ResourceSectionHeader(String(localized: "HISN AL-MUSLIM ON ONE PAGE"), icon: "square.grid.3x3.square")
                    }
                }

                #if HAS_QURAN
                Section {
                    DataChartBlock(title: String(localized: "Where the Rabbana duas are"), note: String(localized: "The forty Rabbana duas of the Duas page, a column a surah, al-Fatihah at the right.")) {
                        RabbanaSurahs(accent: appearance.accent)
                    }
                } header: {
                    ResourceSectionHeader(String(localized: "OUR LORD"), icon: "book.closed")
                }
                #endif
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "commonDuas")
        .navigationTitle(String(localized: "Duas in Pictures"))
        .navigationBarTitleDisplayMode(.inline)
        .pushDestination(item: $opened) { DuaCollectionView(collection: $0) }
        .onAppear { day = WorshipDay.today() }
        .task {
            if library == nil { library = await Task.detached(priority: .userInitiated) { HisnDuasStore.shared.loaded() }.value }
        }
    }
}

/// The three answers in miniature, for the door on the Duas page.
struct DuaRoadPlate: View {
    @Environment(\.appearance) private var appearance

    var body: some View {
        Canvas { context, size in
            let accent = appearance.accent, middle = size.width / 2
            var road = Path()
            road.move(to: CGPoint(x: middle, y: 12)); road.addLine(to: CGPoint(x: middle, y: size.height - 8))
            for x in [size.width * 0.16, size.width * 0.84] {
                road.move(to: CGPoint(x: middle, y: size.height * 0.5)); road.addLine(to: CGPoint(x: x, y: size.height * 0.5)); road.addLine(to: CGPoint(x: x, y: size.height - 8))
            }
            context.stroke(road, with: .color(accent.opacity(0.55)), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            context.fill(Path(ellipseIn: CGRect(x: middle - 7, y: 0, width: 14, height: 14)), with: .color(accent))
            for (x, color) in zip([size.width * 0.16, middle, size.width * 0.84], [5, 6, 1]) {
                context.fill(Path(roundedRect: CGRect(x: x - 8, y: size.height - 12, width: 16, height: 12), cornerRadius: 3.5), with: .color(DataPalette.categorical(color)))
            }
        }
    }
}
#endif
