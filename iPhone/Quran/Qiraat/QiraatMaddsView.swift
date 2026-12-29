#if os(iOS)
import SwiftUI

// The Madds of the Ten (Abu, 2026-12-15: "I want you to put the mudud for all the qiraat. Warsh has that
// special ءا and I want you to explain when it happens and how many counts it is, and what the counts are
// for the other three"): a table of who holds what how long, each madd with its words and its lengths, and
// Warsh's two that no one else stretches, with every place they stop.
//
// Opened from the study doors, the Sounds part of Qiraat Stats, each imam's and narrator's page, and
// the Explorer, which lists the madds of the ayah it stands on (`QiraatMaddsInAyah`). The lengths are
// `QiraatMaddLengths`, the rules `QiraatMaddFinder`; the sources are at the page's foot.

// MARK: - Shared pieces

/// A word of the Quran that shows a madd, and where it is.
struct QiraatMaddExample: Identifiable, Hashable {
    let text: String
    let surah: Int
    let ayah: Int

    init(_ text: String, _ surah: Int, _ ayah: Int) {
        self.text = text
        self.surah = surah
        self.ayah = ayah
    }

    var id: String { "\(surah):\(ayah) \(text)" }
    var reference: String { "\(surah.formatted()):\(ayah.formatted())" }
}

/// Example words in the mushaf's face, from the right, each opening the Explorer at its ayah.
struct QiraatMaddWords: View {
    @Environment(\.appearance) private var appearance

    let words: [QiraatMaddExample]
    let open: (QiraatNumbersDoor) -> Void

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(words) { word in
                Button {
                    Settings.shared.hapticFeedback()
                    open(.place(surah: word.surah, ayah: word.ayah))
                } label: {
                    VStack(spacing: 0) {
                        Text(word.text)
                            .font(appearance.quranArabicFont(size: 24, relativeTo: .title2))
                            .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        Text(word.reference)
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundColor(appearance.accent)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(appearance.accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(word.text)
                .accessibilityHint(String(localized: "Opens the Explorer at \(word.reference)"))
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }
}

/// Who holds each madd how long: a row for each reader, the box stronger the longer he holds it. Where a
/// name will not fit beside its boxes (large text, a longer language), every reader's boxes go under his
/// name instead, so no name is ever cut.
struct QiraatMaddTable: View {
    static let kinds: [QiraatMaddKind] = [.muttasil, .munfasil, .lazim, .badal]

    let open: (QiraatNumbersDoor) -> Void

    var body: some View {
        ShrinkTogether {
            QiraatMaddRows(stacked: false, open: open)
        } fallback: {
            QiraatMaddRows(stacked: true, open: open)
        }
    }
}

/// The table in one of its two layouts. A view of its own so that its box follows the text size
/// `ShrinkTogether` tries.
private struct QiraatMaddRows: View {
    @Environment(\.appearance) private var appearance
    @ScaledMetric(relativeTo: .footnote) private var boxWidth: CGFloat = 50
    @ScaledMetric(relativeTo: .caption2) private var nameSize: CGFloat = 11

    let stacked: Bool
    let open: (QiraatNumbersDoor) -> Void

    private let kinds = QiraatMaddTable.kinds

    /// The widest of the four names over the boxes.
    private var widestName: CGFloat { DataTextWidth.widest(kinds.map(\.name), size: nameSize, weight: .semibold) }
    /// Wide enough for that name at four fifths of its size: the longer names of Russian or Malayalam all
    /// come down to fit, and alike, but never to a size that cannot be read.
    private var box: CGFloat { max(boxWidth, widestName * 0.8) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !stacked { header }
            ForEach(QiraatMaddLengths.rows) { row in
                Button {
                    Settings.shared.hapticFeedback()
                    open(row.door)
                } label: {
                    if stacked {
                        VStack(alignment: .leading, spacing: 4) {
                            name(row)
                            // The four names are equals, so they shrink as one and never one by one.
                            ShrinkTogether {
                                SummaryTileGrid(columns: kinds.count, spacing: 4) { boxes(row, fitEach: false) }
                            } fallback: {
                                SummaryTileGrid(columns: 2, spacing: 4) { boxes(row, fitEach: true) }
                            }
                        }
                        .padding(.vertical, 4)
                    } else {
                        HStack(spacing: 4) {
                            name(row)
                            boxes(row, fitEach: true)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(row.name)
                .accessibilityValue(kinds.compactMap { kind in length(kind, row).map { "\(kind.name): \($0.label)" } }.joined(separator: ", "))
                .accessibilityAddTraits(.isButton)
            }
        }
    }

    private func length(_ kind: QiraatMaddKind, _ row: QiraatMaddLengths.Row) -> QiraatMaddLength? {
        row.tags.first.flatMap { QiraatMaddLengths.length(kind, $0) }
    }

    private var header: some View {
        let size = nameSize * min(1, box / max(widestName, 1))
        return HStack(alignment: .bottom, spacing: 4) {
            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
            ForEach(kinds, id: \.self) { kind in
                Text(kind.name)
                    .font(.system(size: size, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize()
                    .frame(width: box)
            }
        }
        .accessibilityHidden(true)
    }

    private func name(_ row: QiraatMaddLengths.Row) -> some View {
        HStack(spacing: 7) {
            Circle()
                .fill(QiraatRoster.imams[row.imam].color)
                .frame(width: 7, height: 7)
            Text(row.name)
                .font(.footnote.weight(.medium))
                .foregroundColor(.primary)
                .lineLimit(stacked ? nil : 1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The row's four boxes, each with its madd's name in it where there is no header over them.
    private func boxes(_ row: QiraatMaddLengths.Row, fitEach: Bool) -> some View {
        ForEach(kinds, id: \.self) { kind in
            if let length = length(kind, row) {
                VStack(spacing: 0) {
                    if stacked {
                        Text(kind.name)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Text(length.short)
                        .font(.footnote.weight(.semibold))
                        .monospacedDigit()
                        .foregroundColor(.primary)
                }
                .lineLimit(1)
                .minimumScaleFactor(fitEach ? 0.6 : 1)
                .padding(.vertical, 5)
                .padding(.horizontal, 2)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .frame(width: stacked ? nil : box)
                .background(appearance.accent.opacity(length.wash), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
        }
    }
}

private extension QiraatMaddLength {
    /// How strong its box is: the longer it is held, the stronger.
    var wash: Double { 0.06 + 0.085 * Double(longest - 2) + (longest == 2 ? 0 : 0.06) }
}

/// One riwayah's madds in a row of boxes, the table's boxes with each madd's name over its counts: for the
/// tajweed legend and its comparison (Abu, 2026-12-20: "Mention madd lengths in tajweed legend and in
/// comparing"). The lengths are that riwayah's own (`QiraatMaddLengths`), so Warsh has his fifth box.
struct QiraatMaddStrip: View {
    @Environment(\.appearance) private var appearance

    let tag: String

    private struct Held: Identifiable {
        let kind: QiraatMaddKind
        let length: QiraatMaddLength
        var id: QiraatMaddKind { kind }
    }

    private var held: [Held] {
        let tag = Settings.Riwayah.canonicalTag(tag)
        return QiraatMaddKind.allCases.compactMap { kind in
            QiraatMaddLengths.length(kind, tag).map { Held(kind: kind, length: $0) }
        }
    }

    var body: some View {
        let held = held
        // The names are equals, so they shrink as one and never one by one.
        ShrinkTogether {
            SummaryTileGrid(columns: held.count, spacing: 4) { boxes(held, fitEach: false) }
        } fallback: {
            SummaryTileGrid(columns: 2, spacing: 4) { boxes(held, fitEach: true) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Madd Lengths"))
        .accessibilityValue(held.map { "\($0.kind.name): \($0.length.label)" }.joined(separator: ", "))
    }

    private func boxes(_ held: [Held], fitEach: Bool) -> some View {
        ForEach(held) { madd in
            VStack(spacing: 0) {
                Text(madd.kind.name)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(madd.length.short)
                    .font(.footnote.weight(.semibold))
                    .monospacedDigit()
                    .foregroundColor(.primary)
            }
            .lineLimit(1)
            .minimumScaleFactor(fitEach ? 0.6 : 1)
            .padding(.vertical, 5)
            .padding(.horizontal, 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(appearance.accent.opacity(madd.length.wash), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
    }
}

/// Each madd as one reader holds it, or an imam's two narrators: for their own pages.
struct QiraatMaddSection: View {
    @Environment(\.appearance) private var appearance

    let tags: [String]

    private var kinds: [QiraatMaddKind] {
        QiraatMaddKind.allCases.filter { kind in tags.contains { QiraatMaddLengths.length(kind, $0) != nil } }
    }

    var body: some View {
        // Every length on the card, so a bead is one size from the first madd to the last.
        let lengths = kinds.flatMap { kind in tags.compactMap { QiraatMaddLengths.length(kind, $0) } }
        Section {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(kinds, id: \.self) { kind in
                    VStack(alignment: .leading, spacing: 4) {
                        QiraatMaddName(kind: kind)
                        QiraatMaddWaves(kind: kind, tags: tags.filter { QiraatMaddLengths.length(kind, $0) != nil },
                                        beside: Array(Set(lengths)), accent: appearance.accent)
                    }
                }
            }
            .padding(.vertical, 6)
            QiraatMaddsDoorRow()
        } header: {
            Text("HOW LONG THE MADDS ARE HELD")
        } footer: {
            Text("A bead is one count. Open beads are the longer lengths of a madd taught with more than one.")
        }
    }
}

/// "Muttasil · the joined" with its word at the other edge.
struct QiraatMaddName: View {
    @Environment(\.appearance) private var appearance

    let kind: QiraatMaddKind

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            (Text(kind.name).font(.subheadline.weight(.semibold))
                + Text(verbatim: "  ").font(.caption)
                + Text(kind.meaning).font(.caption).foregroundColor(.secondary))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Text(kind.example)
                .font(appearance.quranArabicFont(size: 19, relativeTo: .body))
                .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                .foregroundColor(appearance.accent)
                .lineLimit(1)
        }
    }
}

/// The door to the page, among the Qiraat study doors and wherever a madd's length is given.
struct QiraatMaddsDoorRow: View {
    var body: some View {
        OpenScreenLink(screen: .qiraatMadds) {
            QiraatMaddsView()
        } label: {
            QiraatDoorRow(systemImage: "waveform.path", title: String(localized: "The Madds of the Ten"),
                          subtitle: String(localized: "How many counts each reader holds a long vowel, and Warsh's own two madds"))
        }
    }
}

// MARK: - In the Explorer

/// The madds of the ayah the Explorer stands on: each kind with its words, whose they are where not
/// everyone has them, and how long each reader holds it.
struct QiraatMaddsInAyah: View {
    let entry: QiraatMaddEntry
    /// Everyone compared who has a text of this ayah.
    let compared: [String]
    let accent: Color
    let face: (String) -> String
    let customFace: Bool
    let fontSize: Double

    /// Those who read these madds, or those who do not, whichever is shorter to say.
    private func who(_ group: QiraatMaddEntry.Group) -> some View {
        let others = compared.filter { !group.tags.contains($0) }
        let fewer = others.count * 2 < group.tags.count
        return readersLine(Text(fewer ? String(localized: "Everyone but") : String(localized: "Read by")).foregroundColor(.secondary),
                           tags: fewer ? others : group.tags)
    }

    /// A few words, then the readers they are about as their pills, on the line where they fit.
    private func readersLine(_ title: Text, tags: [String]) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            title
                .font(.caption)
                .fixedSize()
            QiraatReadersFlow(tags: tags, accent: accent, compact: true, showsBeta: false)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                (Text(entry.kind.name).font(.subheadline.weight(.semibold))
                    + Text(verbatim: "  ").font(.caption)
                    + Text(entry.kind.meaning).font(.caption).foregroundColor(.secondary))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Text(entry.count.formatted())
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            ForEach(entry.groups) { group in
                VStack(alignment: .leading, spacing: 2) {
                    FlowLayout(spacing: 14) {
                        ForEach(group.words) { word in
                            Text(word.text)
                                .font(.custom(face(word.fontTag), size: CGFloat(fontSize * 0.86)))
                                .arabicFontDesign(custom: customFace)
                                .lineLimit(1)
                        }
                    }
                    .environment(\.layoutDirection, .rightToLeft)
                    // Warsh's two are his alone, and the lengths under them say so.
                    if !group.isEveryone, entry.kind != .badal, entry.kind != .lin {
                        who(group)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                ForEach(QiraatMaddLengths.holds(entry.kind, entry.readers)) { hold in
                    if hold.isTheRest {
                        (Text(hold.length.label).fontWeight(.semibold).foregroundColor(accent)
                            + Text(verbatim: "  ")
                            + Text(hold.readers).foregroundColor(.secondary))
                            .font(.caption)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        readersLine(Text(hold.length.label).fontWeight(.semibold).foregroundColor(accent), tags: hold.tags)
                    }
                }
                if !entry.dropped.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("The first of two hamzahs is dropped or softened here by these readers, so the madd may be 2 or keep its length.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        QiraatReadersFlow(tags: entry.dropped, accent: accent, compact: true, showsBeta: false)
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - The page

struct QiraatMaddsView: View {
    @Environment(\.appearance) private var appearance

    @State private var door: QiraatNumbersDoor?

    /// Words and what they show, for the rules of Warsh's madd.
    struct Rule: Identifiable {
        let words: [QiraatMaddExample]
        let text: String
        var id: String { words.map(\.id).joined() }
    }

    var body: some View {
        List {
            Group {
                hero
                tableSection
                kindSection(.muttasil, header: String(localized: "MADD MUTTASIL"),
                            rule: String(localized: "A long vowel and then a hamzah, in the same word. No one keeps it short."),
                            words: Self.muttasil)
                kindSection(.munfasil, header: String(localized: "MADD MUNFASIL"),
                            rule: String(localized: "A long vowel ends one word and a hamzah opens the next. The pronoun's small waw or ya before a hamzah is the same madd, and so is the waw of those who join the mim to a hamzah. Two counts here is called qasr."),
                            words: Self.munfasil)
                kindSection(.lazim, header: String(localized: "MADD LAAZIM"),
                            rule: String(localized: "A long vowel and then a letter that is doubled or never takes a vowel, and the letters that open surahs."),
                            words: Self.lazim)
                kindSection(.badal, header: String(localized: "MADD BADAL, WARSH'S ءا"),
                            rule: String(localized: "The other way round: the hamzah first, then its long vowel, an alif, a waw or a ya. Nineteen of the twenty read it at 2. Warsh alone may stretch it, reading on or stopping, and he chooses one length and keeps it for every such word. Al-Qadi puts 2 first of the three."),
                            words: Self.badal)
                rulesSection(String(localized: "EVEN WHERE HE CHANGES THE HAMZAH"), Self.changed)
                rulesSection(String(localized: "WHERE HE KEEPS IT AT TWO"), Self.kept)
                rulesSection(String(localized: "WHERE A STRONGER MADD TAKES OVER"), Self.stronger)
                kindSection(.lin, header: String(localized: "MADD LEEN, WARSH'S شَيۡء"),
                            rule: String(localized: "A resting waw or ya after a fathah, and then a hamzah in the same word. Warsh holds it, reading on or stopping. With the others there is no madd in it while reading on. He leaves out مَوۡئِلٗا\u{200E} (18:58) and the first waw of ٱلۡمَوۡءُۥدَةُ\u{200E} (81:8), and the waw of سَوۡءَٰت is held for 4 or not at all."),
                            words: Self.lin)
                countsSection
                finerSection
                sourcesSection
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle("The Madds of the Ten")
        .navigationBarTitleDisplayMode(.inline)
        .openScreen(.qiraatMadds)
        .pushDestination(item: $door) { QiraatNumbersDestination(door: $0) }
    }

    private func open(_ door: QiraatNumbersDoor) { self.door = door }

    // MARK: Sections

    private var hero: some View {
        ResourceHeroSection(ResourceHero(
            eyebrow: String(localized: "THE MADDS OF THE TEN"),
            systemImage: "waveform.path",
            headline: String(localized: "How long each reader holds a long vowel"),
            message: String(localized: "A long vowel is 2 counts. A hamzah or a resting letter beside it can make it longer, and each reader has his own measure, handed down by ear from teacher to student.")
        ) { EmptyView() })
    }

    private var tableSection: some View {
        Section {
            DataChartBlock(title: String(localized: "In counts, while reading on"),
                           note: String(localized: "Where a box has more than one number, each is taught: a reciter chooses one and keeps to it. Tap a reader to open his page.")) {
                QiraatMaddTable(open: open)
            }
        } header: {
            Text("WHO HOLDS IT HOW LONG")
        }
    }

    private func kindSection(_ kind: QiraatMaddKind, header: String, rule: String, words: [QiraatMaddExample]) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                QuotedArabicText(rule, .subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                QiraatMaddWords(words: words, open: open)
                QiraatMaddWaves(kind: kind, tags: QiraatRoster.voices.map(\.tag).filter { QiraatMaddLengths.length(kind, $0) != nil },
                                accent: appearance.accent)
            }
            .padding(.vertical, 6)
        } header: {
            Text(header)
        }
    }

    private func rulesSection(_ header: String, _ rules: [Rule]) -> some View {
        Section {
            ForEach(rules) { rule in
                VStack(alignment: .leading, spacing: 8) {
                    QiraatMaddWords(words: rule.words, open: open)
                    QuotedArabicText(rule.text, .subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
            }
        } header: {
            Text(header)
        }
    }

    private var countsSection: some View {
        let order: [QiraatMaddKind] = [.munfasil, .muttasil, .badal, .lin, .lazim]
        return Section {
            DataChartBlock(title: String(localized: "How many words have each"),
                           note: String(localized: "Counted in the printed texts by the rules above: Warsh's two in his own mushaf, the other three in Hafs's.")) {
                DataRowChart(bars: order.map { kind in
                    let words = QiraatMaddLengths.words[kind] ?? 0
                    return DataBar(id: kind.rawValue, label: kind.name, value: Double(words), spoken: words.formatted())
                })
            }
        } header: {
            Text("HOW OFTEN THEY COME")
        }
    }

    private var finerSection: some View {
        Section {
            ForEach(Self.finer, id: \.title) { point in
                DisclosureGroup {
                    QuotedArabicText(point.text, .subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } label: {
                    QuotedArabicText(point.title, .subheadline, weight: .semibold)
                        .foregroundColor(.primary)
                }
            }
        } header: {
            Text("FINER POINTS")
        }
    }

    private var sourcesSection: some View {
        Section {
            ForEach(Self.sources, id: \.url) { source in
                if let url = URL(string: source.url) {
                    Link(destination: url) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(source.title)
                                .font(.subheadline.weight(.semibold))
                            QuotedArabicText(source.detail, .caption)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        } header: {
            Text("SOURCES")
        } footer: {
            Text("The lengths are those of ash-Shatibiyyah and ad-Durrah. A madd is learned by ear: let a teacher set your measure.")
        }
    }

    // MARK: Words and rules

    static let muttasil = [QiraatMaddExample("جَآءَ", 110, 1), .init("ٱلسَّمَآءِ", 2, 19), .init("سُوٓءَ", 2, 49), .init("أُوْلَٰٓئِكَ", 2, 5)]
    static let munfasil = [QiraatMaddExample("بِمَآ أُنزِلَ", 2, 4), .init("قَالُوٓاْ ءَامَنَّا", 2, 14), .init("يَٰٓأَيُّهَا", 2, 21), .init("بِهِۦٓ أَن", 2, 27)]
    static let lazim = [QiraatMaddExample("ٱلضَّآلِّينَ", 1, 7), .init("ٱلۡحَآقَّةُ", 69, 1), .init("الٓمٓ", 2, 1), .init("ءَآلۡـَٰٔنَ", 10, 51)]
    static let badal = [QiraatMaddExample("ءَامَنُواْ", 2, 9), .init("أُوتُواْ", 2, 101), .init("إِيمَٰنٗا", 3, 173), .init("جَآءُو", 3, 184)]
    static let lin = [QiraatMaddExample("شَيۡءٖ", 2, 20), .init("سَوۡءٖ", 19, 28), .init("كَهَيۡـَٔةِ", 3, 49), .init("تَاْيۡـَٔسُواْ", 12, 87)]

    static let changed = [
        Rule(words: [.init("وَبِٱلۡأٓخِرَةِ", 2, 4), .init("ٱلۡإِيمَٰنَ", 49, 7)],
             text: String(localized: "He gives the hamzah's vowel to the letter before it and drops the hamzah, and the long vowel keeps its three lengths. His mushaf writes وَبِالَاخِرَةِ.")),
        Rule(words: [.init("مَنۡ ءَامَنَ", 2, 62)],
             text: String(localized: "The same from one word to the next.")),
        Rule(words: [.init("ءَأَٰلِهَتُنَا", 43, 58)],
             text: String(localized: "He softens the second of two hamzahs.")),
        Rule(words: [.init("ٱلسَّمَآءِ ءَايَةٗ", 26, 4)],
             text: String(localized: "He turns the second hamzah into a ya.")),
    ]

    static let kept = [
        Rule(words: [.init("ٱلۡقُرۡءَانُ", 2, 185), .init("ٱلظَّمۡـَٔانُ", 24, 39), .init("مَسۡـُٔولٗا", 17, 34)],
             text: String(localized: "The hamzah comes after a resting letter of its own word. A soft letter or a long vowel before it does not count, so جَآءُو and سَوۡءَٰت still have the three.")),
        Rule(words: [.init("إِسۡرَٰٓءِيلَ", 2, 40)],
             text: String(localized: "Its ya. The madd before the hamzah is the joined one, held for 6.")),
        Rule(words: [.init("يُؤَاخِذُكُمُ", 2, 225)],
             text: String(localized: "This verb in all its forms. He reads it with a waw, يُوَاخِذُ.")),
        Rule(words: [.init("دُعَآءٗ", 2, 171), .init("مَلۡجَـًٔا", 9, 57)],
             text: String(localized: "When he stops, the alif that stands for the tanwin.")),
        Rule(words: [.init("ٱئۡتِ", 10, 15), .init("ٱؤۡتُمِنَ", 2, 283), .init("ٱئۡذَن", 9, 49)],
             text: String(localized: "When he begins on the word: its first hamzah is a joining one, said only there.")),
        Rule(words: [.init("ءَآلۡـَٰٔنَ", 10, 51), .init("ٱلۡأُولَىٰ", 53, 50)],
             text: String(localized: "Taught both ways: the second alif of the first word, and the waw of the other in this ayah alone.")),
    ]

    static let stronger = [
        Rule(words: [.init("ءَآمِّينَ", 5, 2)],
             text: String(localized: "A doubled letter follows, so it is madd laazim: 6.")),
        Rule(words: [.init("بُرَءَٰٓؤُاْ", 60, 4)],
             text: String(localized: "Another hamzah follows in the same word, so it is madd muttasil: 6.")),
        Rule(words: [.init("وَجَآءُوٓ أَبَاهُمۡ", 12, 16)],
             text: String(localized: "A hamzah opens the next word, so it is madd munfasil: 6. If he stops on the first word, the three lengths return.")),
    ]

    static let finer: [(title: String, text: String)] = [
        (String(localized: "Another measure, in four lengths"),
         String(localized: "The table follows ash-Shatibi, who taught the joined madd at two lengths, 6 and 4. Ad-Dani, whose book he put into verse, has four: 6 for Warsh and Hamzah, 5 for Asim, 4 for Ibn Amir, al-Kisai and Khalaf al-Ashir, and 3 for the rest. By his measure Qalun and ad-Duri (Abu Amr) hold the separated madd for 2 or 3. Asim is taught at 4 and at 5 today, so his boxes have both. Keep to one measure and do not mix the two.")),
        (String(localized: "When one of two hamzahs is dropped or softened"),
         String(localized: "In جَآءَ أَجَلُهُمۡ\u{200E} (7:34) Qalun, al-Bazzi and Abu Amr drop the first hamzah. The long vowel before it may then keep its length or go back to 2. The same holds wherever a reader softens the hamzah that made the madd.")),
        (String(localized: "The letters that open surahs"),
         String(localized: "The letters ن ق ص س ل ك م are held for 6, since the name of each has a long vowel and then a resting letter. The letter ع is held for 6 or 4, and 6 is preferred. The letters ح ي ط ه ر are held for 2, and alif is not held at all. Joining الٓمٓ to the next ayah at the start of Al Imran, the mim is held for 6 or 2.")),
        (String(localized: "Three words all ten may soften"),
         String(localized: "All ten read ءَآلذَّكَرَيۡنِ\u{200E} (6:143), ءَآللَّهُ\u{200E} (10:59) and ءَآلۡـَٰٔنَ\u{200E} (10:51) with a madd of 6, or with the second hamzah softened and no madd.")),
        (String(localized: "Warsh's second hamzah turned into an alif"),
         String(localized: "In ءَأَنذَرۡتَهُمۡ\u{200E} (2:6) and أَرَءَيۡتَ\u{200E} (107:1) Warsh may turn the second hamzah into an alif. A resting letter follows it, so he holds it for 6. He also softens it instead, and then there is no madd.")),
        (String(localized: "When a reader stops"),
         String(localized: "Stopping on ٱلۡعَٰلَمِينَ or خَوۡفٖ makes the last letter rest. All ten may then hold the vowel or the soft letter before it for 2, 4 or 6.")),
    ]

    static let sources: [(title: String, detail: String, url: String)] = [
        (String(localized: "Al-Wafi, Abd al-Fattah al-Qadi"),
         String(localized: "His commentary on ash-Shatibiyyah, the chapter on the madd, pages 73 to 83"), "https://shamela.ws/book/38075/71"),
        (String(localized: "Al-Budur az-Zahirah, Abd al-Fattah al-Qadi"),
         String(localized: "The ten readings by ash-Shatibiyyah and ad-Durrah, volume 1, pages 16 to 20"), "https://shamela.ws/book/57/13"),
        (String(localized: "An-Nashr, Ibn al-Jazari"),
         String(localized: "The chapter on the madd, volume 1, from page 313"), "https://shamela.ws/book/22642/325"),
    ]
}
#endif
