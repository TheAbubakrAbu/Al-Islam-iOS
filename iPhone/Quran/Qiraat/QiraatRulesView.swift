#if os(iOS)
import SwiftUI

// The rules of a reading as its madds are shown (Abu, 2026-12-29: "I like the mudud stuff can we do that with other
// things too"): a card for each rule an ayah has, its words in the text of whoever says them so, and the readers as
// their pills. The Explorer, the comparison sheet and the word card all show this card. Behind it stands The Rules of
// the Ten, which goes through the eighteen one by one, as The Madds of the Ten does the madds.

// MARK: - In an ayah

/// One rule in one ayah.
struct QiraatRulesInAyah: View {
    let entry: QiraatRuleEntry
    /// Everyone compared who has a text of this ayah.
    let compared: [String]
    let accent: Color
    let face: (String) -> String
    let customFace: Bool
    let fontSize: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    QiraatRuleTitle(kind: entry.kind, color: color)
                    Spacer(minLength: 8)
                    CountPill(count: entry.count)
                }
                Text(entry.kind.meaning)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            ForEach(entry.groups) { group in
                VStack(alignment: .leading, spacing: 6) {
                    FlowLayout(spacing: 14) {
                        ForEach(group.words) { word in
                            Text(QiraatTint.attributed(word.text, tokens: [], spec: word.tint, base: .primary, tint: accent))
                                .font(.custom(face(word.fontTag), size: CGFloat(fontSize * 0.86)))
                                .arabicFontDesign(custom: customFace)
                                .lineLimit(1)
                        }
                    }
                    .environment(\.layoutDirection, .rightToLeft)
                    ForEach(group.rows) { row in readers(row) }
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    /// The rule's own color, as its letters wear it.
    private var color: Color? { entry.groups.lazy.flatMap(\.words).first { !$0.tint.rules.isEmpty }?.tint.rules.first?.color(beside: accent) }

    /// Who does it so. Where doing it at all is the whole of it, those who do not may be shorter to name.
    private func readers(_ row: QiraatRuleEntry.Row) -> some View {
        let others = compared.filter { !row.tags.contains($0) }
        let fewer = row.way.label == nil && others.count * 2 < row.tags.count
        let title = row.way.label.map { Text($0).fontWeight(.semibold).foregroundColor(accent) }
            ?? Text(fewer ? String(localized: "Everyone but") : String(localized: "Read by")).foregroundColor(.secondary)
        return QiraatLabelledReaders(title, tags: fewer ? others : row.tags, accent: accent)
    }
}

/// A rule's name, and the word a teacher uses for it.
private struct QiraatRuleTitle: View {
    let kind: QiraatRuleKind
    var color: Color? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            if let color {
                Circle().fill(color).frame(width: 9, height: 9)
                    .accessibilityHidden(true)
            }
            (Text(kind.name).font(.subheadline.weight(.semibold))
                + Text(verbatim: kind.term == nil ? "" : "  ").font(.caption)
                + Text(kind.term ?? "").font(.caption).foregroundColor(.secondary))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The door to The Rules of the Ten, wherever one ayah's rules are listed and wherever the qiraat are studied.
struct QiraatRulesDoorRow: View {
    var body: some View {
        OpenScreenLink(screen: .qiraatRules) {
            QiraatRulesView()
        } label: {
            QiraatDoorRow(systemImage: "slider.horizontal.3", title: String(localized: "The Rules of the Ten"),
                          subtitle: String(localized: "Hamzahs, leaned vowels, joined pronouns, merged letters: who does what"))
        }
    }
}

// MARK: - The page

struct QiraatRulesView: View {
    @Environment(\.appearance) private var appearance

    @State private var door: QiraatNumbersDoor?
    /// The rules whose counts are open.
    @State private var counted: Set<QiraatRuleKind> = []

    /// The rules in the order a student meets them, by what they are about.
    static let parts: [(title: String, kinds: [QiraatRuleKind])] = [
        (String(localized: "THE HAMZAH"), [.hamzah, .moved, .added]),
        (String(localized: "THE VOWELS"), [.lean, .lips]),
        (String(localized: "THE PRONOUNS"), [.meem, .pronoun, .dammah]),
        (String(localized: "ONE LETTER INTO THE NEXT"), [.merging, .noHum, .doubled, .hum]),
        (String(localized: "THE SAAD, THE RAA AND THE LAAM"), [.sad, .raa, .laam]),
        (String(localized: "THE BREATH"), [.sakt]),
        (String(localized: "THE YAA AT THE END"), [.openYaa, .addedYaa]),
    ]

    var body: some View {
        List {
            Group {
                ResourceHeroSection(ResourceHero(
                    eyebrow: String(localized: "THE RULES OF THE TEN"),
                    systemImage: "slider.horizontal.3",
                    headline: String(localized: "What each reader does all through the Quran"),
                    message: String(localized: "Most of what sets one reading apart is not another word. It is a habit: the same thing done to a hamzah, a vowel or a letter wherever it comes, and the meaning stays as it is.")
                ) { EmptyView() })

                ForEach(Self.parts, id: \.title) { part in
                    Section {
                        ForEach(part.kinds) { rule($0) }
                    } header: {
                        Text(part.title)
                    }
                }

                Section {
                    QiraatMaddsDoorRow()
                    QiraatHamzahDoorRow()
                } header: {
                    Text("MORE ON TWO OF THEM")
                }

                Section {
                    Text("Read off the twenty printed texts, word by word: their signs beside Hafs's, and the colors of each printed mushaf. A print shows one way where two are transmitted, so a reader may have another way at some words. Qalun's meem is one: his mushaf prints it resting. What a reader does only when he stops is not written, and not counted here.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("WHERE THIS COMES FROM")
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "qiraatExplorer")
        .navigationTitle("The Rules of the Ten")
        .navigationBarTitleDisplayMode(.inline)
        .openScreen(.qiraatRules)
        .pushDestination(item: $door) { QiraatNumbersDestination(door: $0) }
    }

    private func open(_ door: QiraatNumbersDoor) { self.door = door }

    private func rule(_ kind: QiraatRuleKind) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                QiraatRuleTitle(kind: kind)
                QuotedArabicText(kind.meaning, .subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            QiraatMaddWords(words: Self.examples[kind] ?? [], open: open)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(QiraatRuleTable.rows(kind)) { row in
                    QiraatLabelledReaders(Text(row.title).fontWeight(.semibold).foregroundColor(appearance.accent), tags: row.isTheRest ? [] : row.tags,
                                          rest: row.isTheRest ? String(localized: "Everyone else") : nil, accent: appearance.accent)
                }
            }
            counts(kind)
        }
        .padding(.vertical, 6)
    }

    /// How many words each reader has it in, folded away: the pills answer who, and this how much.
    @ViewBuilder
    private func counts(_ kind: QiraatRuleKind) -> some View {
        let words = QiraatRuleTable.words(kind).sorted { $0.words > $1.words }
        if let most = words.first?.words, most > 0 {
            let isOpen = counted.contains(kind)
            Button {
                Settings.shared.hapticFeedback()
                RowGrowth.toggle { if isOpen { counted.remove(kind) } else { counted.insert(kind) } }
            } label: {
                HStack(spacing: 6) {
                    Text("How many words")
                        .font(.footnote.weight(.semibold))
                    Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                        .font(.caption2.weight(.bold))
                        .accessibilityHidden(true)
                    Spacer(minLength: 0)
                }
                .foregroundColor(appearance.accent)
                .frame(minHeight: 32)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .opensBelow(isOpen, spacing: 6) {
                DataRowChart(bars: words.map { row in
                    DataBar(id: row.tag, label: QiraatRoster.voice(row.tag)?.fullName ?? row.tag, value: Double(row.words),
                            spoken: String(localized: "\(row.words) words"))
                }, rowHeight: 22)
            }
        }
    }

    // MARK: Words

    /// Words of Hafs where the readers part by the rule. Each opens the Explorer, whose card shows who says it how.
    static let examples: [QiraatRuleKind: [QiraatMaddExample]] = [
        .hamzah: [.init("يُؤۡمِنُونَ", 2, 3), .init("ءَأَنذَرۡتَهُمۡ", 2, 6), .init("جَآءَ أَحَدٞ", 4, 43)],
        .moved: [.init("قَدۡ أَفۡلَحَ", 23, 1), .init("ٱلۡأَرۡضِ", 2, 11), .init("ٱلۡقُرۡءَانُ", 2, 185)],
        .added: [.init("هُزُوٗاۖ", 2, 67), .init("ٱلۡبَرِيَّةِ", 98, 6)],
        .lean: [.init("ٱلۡهُدَىٰۗ", 2, 120), .init("ٱلنَّارِۖ", 2, 39), .init("مَجۡر۪ىٰهَا", 11, 41)],
        .lips: [.init("قِيلَ", 2, 11), .init("وَغِيضَ", 11, 44), .init("سِيٓءَ", 11, 77)],
        .meem: [.init("عَلَيۡهِمۡ", 1, 7), .init("لَكُمۡ", 2, 187)],
        .pronoun: [.init("فِيهِۛ", 2, 2), .init("عَلَيۡهِۚ", 2, 37)],
        .dammah: [.init("عَلَيۡهِمۡ", 1, 7), .init("إِلَيۡهِمۡ", 3, 77), .init("فِيهِمَآ", 2, 219)],
        .merging: [.init("إِذۡ تَبَرَّأَ", 2, 166), .init("ٱتَّخَذۡتُمُ", 2, 51), .init("قَالَ رَبُّكَ", 2, 30)],
        .noHum: [.init("مَن يَقُولُ", 2, 8), .init("ظُلُمَٰتٞ وَرَعۡدٞ", 2, 19)],
        .doubled: [.init("وَلَا تَيَمَّمُواْ", 2, 267), .init("وَلَا تَفَرَّقُواْۚ", 3, 103)],
        .hum: [.init("مِّنۡ خَيۡرٖ", 2, 105), .init("مِّنۡ غِلّٖ", 7, 43)],
        .sad: [.init("ٱلصِّرَٰطَ", 1, 6), .init("أَصۡدَقُ", 4, 87)],
        .raa: [.init("وَبِٱلۡأٓخِرَةِ", 2, 4), .init("خَيۡرٞ", 2, 54)],
        .laam: [.init("ٱلصَّلَوٰةَ", 2, 3), .init("ظَلَمُواْ", 2, 59)],
        .sakt: [.init("ٱلۡأَرۡضِ", 2, 11), .init("مَنۡۜ", 75, 27), .init("الٓمٓ", 2, 1)],
        .openYaa: [.init("إِنِّيٓ", 2, 30), .init("بَيۡتِيَ", 2, 125)],
        .addedYaa: [.init("فَٱتَّقُونِ", 2, 41), .init("ٱلدَّاعِ", 2, 186)],
    ]
}

// MARK: - Who does it, over the whole Quran

enum QiraatRuleTable {
    struct Row: Identifiable, Equatable {
        let title: String
        let tags: [String]
        /// All who are in no other row, and too many to name.
        var isTheRest = false
        var id: String { title }
    }

    /// Every reader who has the rule somewhere, and in how many words.
    static func words(_ kind: QiraatRuleKind) -> [(tag: String, words: Int)] {
        let rows = QiraatRuleCounts.rows.filter { $0.kind == kind.rawValue }
        return QiraatRoster.voices.enumerated().compactMap { index, voice in
            let words = rows.reduce(0) { $0 + ($1.words.indices.contains(index) ? $1.words[index] : 0) }
            return words > 0 ? (voice.tag, words) : nil
        }
    }

    /// Those who do it most, and those who do it in fewer words: under a third of whoever has it most. Where doing it at
    /// all is not the whole of it, the first row is one for each way.
    static func rows(_ kind: QiraatRuleKind) -> [Row] {
        let words = words(kind)
        guard let most = words.map(\.words).max() else { return [] }
        let often = words.filter { $0.words * 3 >= most }.map(\.tag), seldom = words.filter { $0.words * 3 < most }.map(\.tag)
        func row(_ title: String, _ tags: [String]) -> Row? {
            tags.isEmpty ? nil : Row(title: title, tags: tags, isTheRest: tags.count > 10 && words.count == QiraatRoster.voices.count)
        }
        switch kind {
        case .lean:
            func count(_ tag: String, _ way: QiraatRuleWay) -> Int {
                guard let index = QiraatRoster.voices.firstIndex(where: { $0.tag == tag }) else { return 0 }
                return QiraatRuleCounts.rows.first { $0.kind == kind.rawValue && $0.way == way.rawValue }?.words[index] ?? 0
            }
            // Abu Amr's two lean fully in some words and slightly in others, and each about half the time.
            let full = often.filter { count($0, .slight) == 0 }, slight = often.filter { count($0, .full) == 0 }
            return [row(String(localized: "Fully"), full), row(String(localized: "Slightly"), slight),
                    row(String(localized: "Both, by the word"), often.filter { !full.contains($0) && !slight.contains($0) }),
                    row(String(localized: "In fewer words"), seldom)].compactMap { $0 }
        case .meem:
            return [row(String(localized: "Joined"), often.filter { $0 != Settings.Riwayah.qaloon }),
                    row(String(localized: "Either way"), [Settings.Riwayah.qaloon]),
                    row(String(localized: "Only before a hamzah"), seldom)].compactMap { $0 }
        default:
            if seldom.isEmpty { return [row(String(localized: "Read by"), often)].compactMap { $0 } }
            return [row(String(localized: "Most often"), often), row(String(localized: "In fewer words"), seldom)].compactMap { $0 }
        }
    }
}

#if DEBUG
/// "-exportQiraatRules": every rule of every ayah, counted by riwayah, into Documents/qiraat-rules.json, for
/// `Scripts/build_qiraat_rule_counts.py`. "words" lists each kind's words with who says them, to look through.
enum QiraatRulesExport {
    @MainActor
    static func run() async {
        let quranData = QuranData.shared
        guard await quranData.qiraatTexts() else { return NSLog("QIRAAT RULES EXPORT FAILED: the riwayah texts did not load") }
        let tags = Settings.Riwayah.options.map(\.tag).filter { !$0.isEmpty }, everyone = [Settings.Riwayah.hafsTag] + tags
        var counts: [String: [String: Int]] = [:]
        var words: [String: [[String]]] = [:]
        for surah in quranData.quran {
            for ayah in surah.ayahs where ayah.existsInQiraah(nil, surahID: surah.id) {
                let place = await QiraatPlaceBuilder.build(surah: surah.id, hafsAyah: ayah.id, tags: tags, everyDifference: true, quranData: quranData)
                for entry in QiraatRuleEntry.entries(place.rules, tags: everyone) {
                    for group in entry.groups {
                        for row in group.rows {
                            for tag in row.tags { counts["\(entry.kind.rawValue)|\(row.way.rawValue)", default: [:]][tag, default: 0] += group.words.count }
                        }
                        let who = group.rows.map { "\($0.way.rawValue):" + $0.tags.map { QiraatRoster.voice($0)?.id ?? $0 }.joined(separator: ",") }.joined(separator: " ")
                        for word in group.words { words[entry.kind.rawValue, default: []].append(["\(surah.id):\(ayah.id)", word.text, who]) }
                    }
                }
            }
            NSLog("QIRAAT RULES surah %d", surah.id)
        }
        guard let data = try? JSONSerialization.data(withJSONObject: ["voices": QiraatRoster.voices.map(\.tag), "counts": counts, "words": words], options: [.sortedKeys]),
              let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        try? data.write(to: documents.appendingPathComponent("qiraat-rules.json"))
        NSLog("QIRAAT RULES EXPORT done")
    }
}
#endif
#endif
