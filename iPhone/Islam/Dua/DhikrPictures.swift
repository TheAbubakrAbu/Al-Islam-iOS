#if os(iOS)
import SwiftUI

// Dhikr in pictures (Abu, 2026-12-16): the hundred after a prayer as a ring of beads a tap fills, what the
// Prophet ﷺ said is given for what is said, drawn to scale, and the day's own times for remembrance on a
// ring of today's prayers. Every number is the narration's own, sahih or hasan, and opens it.

// MARK: - The hundred

/// The hundred after a prayer, or on lying down, as beads round what to say now. A tap anywhere in the ring
/// says the next one.
struct HundredRing: View {
    @ObservedObject private var systemSettings = SystemSettings.shared

    enum Set: String, CaseIterable, Identifiable {
        case prayer, bed
        var id: String { rawValue }
        var title: String { self == .prayer ? String(localized: "After a prayer") : String(localized: "At bedtime") }
        /// Which dhikr of `commonDhikrItems`, how many, its color.
        var steps: [(item: Int, count: Int, color: Int)] {
            self == .prayer ? [(0, 33, 0), (1, 33, 2), (2, 33, 3), (8, 1, 4)] : [(0, 33, 0), (1, 33, 2), (2, 34, 3)]
        }
        var source: (link: String, cite: String) { self == .prayer ? ("muslim:597", "Muslim 597") : ("bukhari:3113", "Bukhārī 3113; Muslim 2727") }
        var promise: String {
            self == .prayer ? String(localized: "Sins are forgiven for it, even if they are like the foam of the sea.")
                            : String(localized: "Better than a servant, he told Fatimah and Ali.")
        }
    }

    @Environment(\.appearance) private var appearance
    @State private var set = Set.prayer
    @State private var said = 0

    var body: some View {
        let steps = set.steps, place = place(said)
        VStack(spacing: 14) {
            Picker(String(localized: "Which hundred"), selection: $set) {
                ForEach(Set.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .onChange(of: set) { _ in said = 0 }

            Button(action: say) {
                HeightFromWidth(height: { min($0, 310) }) {
                    GeometryReader { geometry in
                        let side = min(geometry.size.width, 310)
                        ZStack {
                            beads(steps)
                            VStack(spacing: 6) {
                                if said == 100 {
                                    Image(systemName: "checkmark.circle.fill").font(.system(size: 40)).foregroundStyle(appearance.accent)
                                    Text("That is the hundred").font(.headline)
                                    Text(set.promise).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                                } else {
                                    let item = commonDhikrItems[steps[place.step].item]
                                    Text(verbatim: item.arabicText.shownTashkeel)
                                        .font(.arabic(appearance.islamArabicFontName, size: steps[place.step].count == 1 ? 21 : 34))
                                        .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                                        .multilineTextAlignment(.center)
                                        .minimumScaleFactor(0.6)
                                        .foregroundStyle(DataPalette.categorical(steps[place.step].color))
                                    if steps[place.step].count > 1, !AppLanguage.isArabicScript { Text(item.transliteration).font(.footnote).foregroundStyle(.secondary) }
                                    Text(verbatim: String(localized: "\(place.done) of \(steps[place.step].count)"))
                                        .font(.title3.weight(.bold)).monospacedDigit()
                                        .foregroundStyle(Color.primary)
                                }
                            }
                            .frame(width: side * 0.70)
                        }
                        .frame(width: side, height: side)
                        .frame(maxWidth: .infinity)
                    }
                }
                .contentShape(Rectangle())
                // The beads run clockwise in every language; the words around them follow the reader.
                .environment(\.layoutDirection, .leftToRight)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Say the next one"))
            .accessibilityValue(said == 100 ? String(localized: "That is the hundred") : "\(commonDhikrItems[steps[place.step].item].transliteration), \(place.done)")

            HStack(alignment: .firstTextBaseline) {
                PictureSource(set.source.link, set.source.cite)
                Spacer(minLength: 8)
                if said > 0 {
                    Button("Start Over") {
                        Settings.shared.hapticFeedback()
                        withAnimation(.easeOut(duration: 0.25)) { said = 0 }
                    }
                    .buttonStyle(.borderless)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(appearance.accent)
                }
            }
        }
    }

    private func place(_ said: Int) -> (step: Int, done: Int) {
        var left = said
        for (index, step) in set.steps.enumerated() {
            if left < step.count { return (index, left) }
            left -= step.count
        }
        return (set.steps.count - 1, set.steps.last?.count ?? 0)
    }

    private func say() {
        guard said < 100 else { return }
        let before = place(said).step
        said += 1
        // A firmer knock where the words change, so the ring can be followed without looking.
        if said == 100 || place(said).step != before {
            if Settings.shared.hapticOn { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        } else {
            Settings.shared.hapticFeedback()
        }
    }

    private func beads(_ steps: [(item: Int, count: Int, color: Int)]) -> some View {
        let colors = steps.flatMap { step in Array(repeating: step.color, count: step.count) }
        let said = said
        return Canvas { context, size in
            let middle = CGPoint(x: size.width / 2, y: size.height / 2), ring = size.width / 2 - 8
            for index in colors.indices {
                let turn = (Double(index) + 0.5) / Double(colors.count) * 2 * .pi
                let radius: CGFloat = index == said ? 5.2 : 3.7
                let spot = CGPoint(x: middle.x + sin(turn) * ring, y: middle.y - cos(turn) * ring)
                let color = DataPalette.categorical(colors[index])
                context.fill(Path(ellipseIn: CGRect(x: spot.x - radius, y: spot.y - radius, width: radius * 2, height: radius * 2)),
                             with: .color(index < said ? color : color.opacity(index == said ? 0.7 : 0.3)))
            }
        }
    }
}

// MARK: - Said and given

/// What is said beside what is given for it, a dot each, at one size.
struct SaidAndGiven: View {
    private struct Gift: Identifiable {
        let id: String
        let name: String
        let said: Int
        let saidLabel: String
        let given: [(count: Int, label: String, color: Int)]
        let note: String
        let source: (link: String, cite: String)
    }

    private static let gifts: [Gift] = [
        Gift(id: "day", name: String(localized: "After prayers and at bedtime"), said: 250, saidLabel: String(localized: "on the tongue"),
             given: [(2500, String(localized: "on the scale"), 3)],
             note: String(localized: "SubHaanAllah, AlHamdulillah and Allahu Akbar ten times each after the five prayers are 150, and a hundred at bedtime make 250."),
             source: ("abudawud:5065", "Abū Dāwūd 5065, Ṣaḥīḥ")),
        Gift(id: "tasbih", name: String(localized: "SubHaanAllah a hundred times"), said: 100, saidLabel: String(localized: "said"),
             given: [(1000, String(localized: "good deeds written, or sins wiped away"), 5)],
             note: String(localized: "His answer when they asked how anyone could earn a thousand good deeds in a day."),
             source: ("muslim:2698", "Muslim 2698")),
        Gift(id: "tahlil", name: String(localized: "La ilaaha illallah waHdah a hundred times"), said: 100, saidLabel: String(localized: "said in a day"),
             given: [(10, String(localized: "slaves freed, the like of it"), 4), (100, String(localized: "good deeds written"), 5), (100, String(localized: "sins wiped away"), 0)],
             note: String(localized: "And a shield from Shaytaan that day until evening."),
             source: ("bukhari:3293", "Bukhārī 3293; Muslim 2691")),
        Gift(id: "salah", name: String(localized: "One prayer upon the Prophet"), said: 1, saidLabel: String(localized: "from you"),
             given: [(10, String(localized: "from Allah upon you"), 6)],
             note: String(localized: "Whoever sends one prayer upon him, Allah sends ten upon them."),
             source: ("muslim:408", "Muslim 408")),
    ]

    @Environment(\.appearance) private var appearance
    @State private var chosen = "day"

    var body: some View {
        let gift = Self.gifts.first { $0.id == chosen } ?? Self.gifts[0]
        let most = max(gift.said, gift.given.map(\.count).max() ?? 1)
        let columns = most > 100 ? 50 : 20
        VStack(alignment: .leading, spacing: 12) {
            PicturePicker(title: gift.name, options: Self.gifts.map { ($0.id, $0.name) }, selection: $chosen)
            field(gift.said, gift.saidLabel, color: appearance.accent, columns: columns)
            ForEach(gift.given, id: \.label) { given in
                field(given.count, given.label, color: DataPalette.categorical(given.color), columns: columns)
            }
            Text(gift.note.localizedDigits).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            PictureSource(gift.source.link, gift.source.cite)
        }
    }

    private func field(_ count: Int, _ label: String, color: Color, columns: Int) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: count.formatted()).font(.headline).monospacedDigit()
                Text(label).font(.caption).foregroundStyle(.secondary)
            }
            HeightFromWidth(height: { width in
                let across = DotField.across(columns, width: width)
                return CGFloat((count + across - 1) / across) * width / CGFloat(across)
            }) {
                DotField(count: count, columns: columns, color: color).equatable()
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct DotField: View, Equatable {
    let count: Int
    let columns: Int
    let color: Color

    /// Twice as many to a row on an iPad's or a Mac's page, so a dot stays about the size it has on a
    /// phone: 2,500 of them at fifty a row were taller than the window.
    static func across(_ columns: Int, width: CGFloat) -> Int { width > 560 ? columns * 2 : columns }

    var body: some View {
        Canvas { context, size in
            let columns = Self.across(columns, width: size.width)
            let step = size.width / CGFloat(columns), mirrored = context.environment.layoutDirection == .rightToLeft
            var path = Path()
            for index in 0 ..< count {
                let x = CGFloat(index % columns) * step
                path.addEllipse(in: CGRect(x: (mirrored ? size.width - x - step : x) + step * 0.1, y: CGFloat(index / columns) * step + step * 0.1, width: step * 0.8, height: step * 0.8))
            }
            context.fill(path, with: .color(color))
        }
    }
}

// MARK: - The day

/// What is said at each of the day's times, under the ring that shows when they are.
struct DhikrDay: View {
    private struct Line: Identifiable {
        let id: String
        let text: String
        let count: Int
        let source: (link: String, cite: String)
    }

    let day: WorshipDay
    @Environment(\.appearance) private var appearance

    private var moments: [WorshipMoment] {
        [
            WorshipMoment(id: "morning", title: String(localized: "Morning"), color: DataPalette.categorical(3), spans: [(day.fajr, day.sunrise)]),
            WorshipMoment(id: "prayers", title: String(localized: "After each prayer"), color: appearance.accent, points: day.prayers.map(\.time)),
            WorshipMoment(id: "evening", title: String(localized: "Evening"), color: DataPalette.categorical(1), spans: [(day.asr, day.maghrib)]),
            WorshipMoment(id: "night", title: String(localized: "Before dawn"), color: DataPalette.categorical(6), spans: [(day.lastThird, day.fajr)]),
        ]
    }

    private static let lines: [String: [Line]] = [
        "morning": [
            Line(id: "d1", text: AppLanguage.isArabicScript ? "سُبحَانَ اللَّهِ وَبِحَمدِه" : "Subḥāna llāhi wa-bi-ḥamdih", count: 100, source: ("muslim:2692", "Muslim 2692")),
            Line(id: "d2", text: String(localized: "Al-Ikhlas, al-Falaq and an-Nas"), count: 3, source: ("abudawud:5082", "Abū Dāwūd 5082, Ḥasan")),
            Line(id: "d3", text: AppLanguage.isArabicScript ? "بِسمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسمِهِ شَيء" : "Bismi llāhi lladhī lā yaḍurru maʿa smihi shay\u{2019}", count: 3, source: ("abudawud:5088", "Abū Dāwūd 5088, Ṣaḥīḥ")),
        ],
        "prayers": [
            Line(id: "p1", text: AppLanguage.isArabicScript ? "أَستَغفِرُ اللَّه" : "Astaghfiru llāh", count: 3, source: ("muslim:591", "Muslim 591")),
            Line(id: "p2", text: String(localized: "The hundred above"), count: 100, source: ("muslim:597", "Muslim 597")),
        ],
        "night": [Line(id: "n1", text: String(localized: "Asking forgiveness, as the Quran praises"), count: 0, source: ("quran:51:18", "Quran 51:18"))],
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            WorshipDial(day: day, moments: moments)
            // Morning and evening share their words, so they share a list.
            ForEach(moments.filter { $0.id != "evening" }) { moment in
                VStack(alignment: .leading, spacing: 8) {
                    heading(moment)
                    if moment.id == "morning", let evening = moments.first(where: { $0.id == "evening" }) { heading(evening) }
                    ForEach(Self.lines[moment.id] ?? []) { line in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(line.text).font(.footnote).fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 8)
                                if line.count > 0 { Text(verbatim: "×\(line.count.formatted())").font(.footnote.weight(.semibold)).monospacedDigit() }
                            }
                            if line.count > 0 { CountDots(count: line.count, color: moment.color) }
                            PictureSource(line.source.link, line.source.cite)
                        }
                        .padding(.leading, 18)
                    }
                }
            }
        }
    }

    private func heading(_ moment: WorshipMoment) -> some View {
        HStack(spacing: 8) {
            Circle().fill(moment.color).frame(width: 10, height: 10)
            Text(moment.title).font(.subheadline.weight(.semibold))
            Spacer(minLength: 8)
            if let hours = moment.hours { Text(hours).font(.caption).monospacedDigit().foregroundStyle(.secondary) }
        }
    }
}

// MARK: - The page

struct DhikrPicturesView: View {
    @State private var day = WorshipDay.today()

    var body: some View {
        List {
            Group {
                SceneSection(scene: "morningWindow")
                Section {
                    DataChartBlock(title: String(localized: "Tap to say the next one"), note: nil) { HundredRing() }
                } header: {
                    ResourceSectionHeader(String(localized: "THE HUNDRED"), icon: "circle.dotted")
                }

                Section {
                    DataChartBlock(title: String(localized: "A little said, a great deal given"), note: nil) { SaidAndGiven() }
                } header: {
                    ResourceSectionHeader(String(localized: "WHAT IT IS WORTH"), icon: "scalemass")
                }

                Section {
                    DataChartBlock(title: String(localized: "When, and how many"),
                                   note: day.isExample ? String(localized: "An ordinary day. Set your location on the Adhan tab for your own times.") : nil) {
                        DhikrDay(day: day)
                    }
                } header: {
                    ResourceSectionHeader(String(localized: "YOUR DAY OF REMEMBRANCE"), icon: "clock")
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "commonAdhkar")
        .navigationTitle(String(localized: "Dhikr in Pictures"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { day = WorshipDay.today() }
    }
}

/// A ring of beads in miniature, for the door on the Dhikr page.
struct HundredPlate: View {
    var body: some View {
        Canvas { context, size in
            let middle = CGPoint(x: size.width / 2, y: size.height / 2), ring = size.height / 2 - 2
            for index in 0 ..< 30 {
                let turn = (Double(index) + 0.5) / 30 * 2 * .pi
                let spot = CGPoint(x: middle.x + sin(turn) * ring, y: middle.y - cos(turn) * ring)
                let color = DataPalette.categorical([0, 2, 3][index / 10])
                context.fill(Path(ellipseIn: CGRect(x: spot.x - 1.8, y: spot.y - 1.8, width: 3.6, height: 3.6)), with: .color(index < 21 ? color : color.opacity(0.3)))
            }
            context.draw(Text(verbatim: "100").font(.system(size: 13, weight: .bold)).foregroundColor(.primary), at: middle)
        }
    }
}
#endif
