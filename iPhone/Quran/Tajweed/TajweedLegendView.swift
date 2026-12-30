#if os(iOS)
import SwiftUI
import CoreText

struct TajweedLegendView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.presentationMode) private var presentationMode
    @Environment(\.dynamicTypeSize) private var typeSize

    var showsDismissButton = true
    private let opensAt: String?

    /// The riwayah whose legend is being PREVIEWED, independent of what is being read (user rule: with
    /// qiraah details on, the legend can show any riwayah's tajweed). nil = follow the displayed riwayah.
    @State private var previewTag: String?
    @State private var showsPreviewPicker = false
    /// The compare mode: every riwayah's printed color code, one after another.
    @State private var compareAll = false
    /// How the comparison is grouped: false = one card per riwayah under its qiraah's section,
    /// true = one section per rule listing the riwayat that mark it. Remembered across opens.
    @AppStorage("tajweedCompareGrouping") private var compareByRule = false
    /// The by-rule index, built once (off-main) the first time By Rule is opened.
    @State private var ruleSections: [CompareRuleSection]?
    /// The comparison's third grouping: each madd, and how long every riwayah holds it. Not remembered,
    /// so the page opens on the colors it is about.
    @State private var compareMadds = false
    /// The full page (every rule in its group, its color, the riwayat) instead of the one screen of tiles. Every
    /// open starts on the tiles; the toolbar button switches (Abu, 2026-11-17: "a toolbar button that
    /// allows us to change between detailed and compact").
    @State private var showsFullLegend = false
    /// The reader's legend sheet holds the switch itself and draws its button (`detailed`): its bar
    /// then stays the same on every page of its picker, and this page adds nothing to it.
    private let hostedDetailed: Binding<Bool>?
    /// The tile whose card is up (its popover), by its id.
    @State private var inspectedRule: String?
    /// The full page is on its way to a rule or a heading (`jump`).
    @State private var isLanding = false
    /// It has gone to `opensAt`, which it does once.
    @State private var hasLanded = false

    /// `opensFullLegend`: a door that leads to something only the full page has (Customize Tajweed
    /// Colors, which lists every rule there is to color) opens there instead of on the tiles.
    /// `detailed`: the host owns the Compact / Detailed switch and its toolbar button.
    /// `opensAt`: the Hafs rule (`LegendRule.id`) the full page opens at, for a door out of that rule's card.
    init(showsDismissButton: Bool = true, opensFullLegend: Bool = false, opensAt: String? = nil,
         detailed: Binding<Bool>? = nil) {
        self.showsDismissButton = showsDismissButton
        self.opensAt = opensAt
        self.hostedDetailed = detailed
        _showsFullLegend = State(initialValue: opensFullLegend || opensAt != nil)
    }

    private var detailedBinding: Binding<Bool> { hostedDetailed ?? $showsFullLegend }
    /// Raised by each tap on the door to Its Own Ways.
    @State private var ownWaysAsked = 0
    private var isDetailed: Bool { detailedBinding.wrappedValue }

    /// Every riwayah that ships a print-derived color pack - a cheap static check (`fileName`, no pack
    /// load), so building the picker menu never parses 19 packs.
    nonisolated private static let packOptions: [Settings.Riwayah.Option] = Settings.Riwayah.allOptions.filter {
        QiraahTajweedStore.fileName(for: $0.tag) != nil
    }

    /// The legend the full page shows: the previewed riwayah when one is picked (nil = the Hafs guide),
    /// else whatever is actually displayed, which is all the short page ever explains.
    private var effectiveLegendTag: String? {
        guard let previewTag else { return currentRiwayahLegendTag }
        let canonical = Settings.Riwayah.canonicalTag(previewTag)
        return canonical == Settings.Riwayah.canonicalTag(Settings.Riwayah.hafsTag) ? nil : previewTag
    }

    private func optionLabel(forTag tag: String, short: Bool = false) -> String {
        let canonical = Settings.Riwayah.canonicalTag(tag)
        return Settings.Riwayah.allOptions
            .first { Settings.Riwayah.canonicalTag($0.tag) == canonical }?
            .displayLabel(omitsDefaultSuffix: short) ?? tag
    }

    /// The By Rule index's rows of riwayat.
    private var compareColumns: [GridItem] {
        [
            GridItem(.flexible(), spacing: 10, alignment: .top),
            GridItem(.flexible(), spacing: 10, alignment: .top)
        ]
    }

    /// The displayed riwayah's tag when it is non-Hafs and ships a print-derived
    /// color pack - its own legend then leads the page.
    private var currentRiwayahLegendTag: String? { settings.riwayahTajweedPackTag }

    /// Picks whose legend the page shows, and leaves the comparison for it.
    private func preview(_ tag: String?) {
        settings.hapticFeedback()
        withAnimation {
            previewTag = tag
            compareAll = false
        }
    }

    /// Whose legend is on the page: Currently Reading, or any of the twenty, on the app's one riwayah picker.
    private var previewMenu: some View {
        Button {
            settings.hapticFeedback()
            showsPreviewPicker.toggle()
        } label: {
            HStack(spacing: 4) {
                // The button says which one is being read, and which is the default.
                Text(optionLabel(forTag: previewTag ?? currentRiwayahLegendTag ?? Settings.Riwayah.hafsTag, short: true))
                    .multilineTextAlignment(.leading)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.semibold))
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(settings.accentColor.color)
            .frame(minHeight: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows any riwayah's colors without changing what you are reading")
        .cardPopover(isPresented: $showsPreviewPicker) {
            QiraahPickerCard(
                current: previewTag.map(Settings.Riwayah.canonicalTag),
                // A printed mushaf's colors are exact for all twenty, whatever the beta text switch says.
                options: Settings.Riwayah.options, explainsBeta: false,
                following: QiraahPickerCard.Following(title: String(localized: "Currently Reading"), isChosen: previewTag == nil) {
                    showsPreviewPicker = false
                    preview(nil)
                },
                choose: { option in
                    showsPreviewPicker = false
                    preview(option.tag)
                },
                close: { showsPreviewPicker = false })
        }
    }

    /// The compare mode: every riwayah's printed color code, groupable three ways. By qiraah (default):
    /// one compact card per riwayah under its qiraah's section header - Hafs an Asim's section always
    /// first with its engine rules on top, the other qiraat alphabetical. By rule: one section per
    /// print-derived rule in the app's rule order (`QiraahTajweedStore.ruleOrder`), listing which riwayat
    /// mark it (Hafs first where its own legend colors an equivalent, the rest alphabetical). LazyVStack, so by-qiraah cards only parse their pack when
    /// scrolled into view; the by-rule index is built once, off the main thread. By madd: how long each
    /// riwayah holds each one, which no print colors.
    private func compareAllSection(scroll: ScrollViewProxy?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("All Riwayat Compared")
                .font(.headline)

            Text("Each riwayah's mushaf prints its own color code. The same rule keeps the same meaning everywhere; what changes is which rules that riwayah marks.")
                .font(.caption)
                .foregroundStyle(.secondary)

            Picker("Group By", selection: compareGrouping) {
                Text("By Qiraah").tag(CompareGrouping.qiraah)
                Text("By Rule").tag(CompareGrouping.rule)
                Text("Madd Lengths").tag(CompareGrouping.madds)
            }
            .pickerStyle(SegmentedPickerStyle())

            if compareMadds {
                compareMaddsContent
            } else {
                if compareByRule {
                    compareByRuleContent(scroll: scroll)
                } else {
                    compareByQiraahContent(scroll: scroll)
                }

                Text("Tap any riwayah to see its full legend.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .task(id: compareByRule) {
            guard compareByRule, ruleSections == nil else { return }
            let sections = await Task.detached(priority: .userInitiated) {
                Self.buildRuleSections()
            }.value
            withAnimation(.easeInOut) { ruleSections = sections }
        }
    }

    private enum CompareGrouping: Hashable { case qiraah, rule, madds }

    /// The picker over the two flags: the remembered one keeps its stored key and its two values.
    private var compareGrouping: Binding<CompareGrouping> {
        Binding(
            get: { compareMadds ? .madds : compareByRule ? .rule : .qiraah },
            set: { grouping in
                settings.hapticFeedback()
                compareMadds = grouping == .madds
                if grouping != .madds { compareByRule = grouping == .rule }
            }
        )
    }

    /// Each madd, and how many counts every riwayah holds it, longest first (Abu, 2026-12-20: "Mention madd
    /// lengths in tajweed legend and in comparing"). The prints color almost none of these, so the lengths
    /// are the app's own table of the twenty (`QiraatMaddLengths`), drawn as The Madds of the Ten draws them.
    private var compareMaddsContent: some View {
        // Every length on the page, so a bead is one size from the first madd to the last.
        let voices = QiraatRoster.voices.map(\.tag)
        let lengths = Array(Set(QiraatMaddKind.allCases.flatMap { kind in voices.compactMap { QiraatMaddLengths.length(kind, $0) } }))
        return VStack(alignment: .leading, spacing: 10) {
            Text("How long each riwayah holds each madd, by ash-Shatibiyyah and ad-Durrah. A bead is one count. Open beads are the longer lengths of a madd taught with more than one.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(QiraatMaddKind.allCases, id: \.self) { kind in
                VStack(alignment: .leading, spacing: 10) {
                    QiraatMaddName(kind: kind)
                    QiraatMaddWaves(kind: kind, tags: voices, beside: lengths, accent: settings.accentColor.color)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentSurface(rectangle: true)
            }

            Text("The natural madd is 2 counts in every riwayah, and a madd made by stopping on a word may be 2, 4 or 6 in all of them. Hafs is also read with the separated madd at 2 by the routes of Tayyibat an-Nashr, so his legend gives it as 2, 4, or 5.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func compareByQiraahContent(scroll: ScrollViewProxy?) -> some View {
        LazyVStack(alignment: .leading, spacing: 14) {
            ForEach(Self.compareQiraahGroups) { group in
                VStack(alignment: .leading, spacing: 10) {
                    Group {
                        if AppLanguage.isArabicScript {
                            Text(verbatim: Surah.arabicLabel(group.teacherArabic)).arabicName(.caption, weight: .semibold)
                        } else {
                            PairedName(english: group.teacher.localizedUppercase, arabic: group.teacherArabic,
                                       style: .caption, weight: .semibold)
                        }
                    }
                    .foregroundStyle(.secondary)

                    if group.includesHafs {
                        // The Arabic interface titles the card with the Arabic name, so the corner
                        // caption (the same name again) stays empty there.
                        compareCardShell(
                            title: Settings.Riwayah.option(for: Settings.Riwayah.hafsTag).displayLabel(),
                            arabic: AppLanguage.isArabicScript ? "" : Settings.Riwayah.hafsArabic,
                            tag: Settings.Riwayah.hafsTag
                        ) {
                            ForEach(TajweedLegendCategory.allCases.sorted { $0.sortRank < $1.sortRank }) { item in
                                compareRuleRow(color: item.color, english: item.transliteration)
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { previewRiwayah(tag: Settings.Riwayah.hafsTag, scroll: scroll) }
                    }

                    ForEach(group.options, id: \.tag) { option in
                        let counts = QiraahTajweedStore.shared.ruleWordCounts(for: option.tag)
                        compareCardShell(title: option.displayLabel(), arabic: AppLanguage.isArabicScript ? "" : option.arabic,
                                         tag: option.tag) {
                            ForEach(QiraahTajweedStore.shared.legend(for: option.tag)) { entry in
                                compareRuleRow(color: entry.color, english: entry.english.localizedDisplay,
                                               count: counts[entry.key])
                            }
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { previewRiwayah(tag: option.tag, scroll: scroll) }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func compareByRuleContent(scroll: ScrollViewProxy?) -> some View {
        if let ruleSections {
            LazyVStack(alignment: .leading, spacing: 10) {
                ForEach(ruleSections) { section in
                    VStack(alignment: .leading, spacing: 8) {
                        // The Arabic drops under the name when the two miss one line, never shrunk
                        // (Abu, 2026-12-10: "it's chopped").
                        BesideOrBelow(spacing: 22) {
                            Text(section.english.localizedDisplay)
                                .font(.subheadline.weight(.semibold))
                        } value: {
                            Text(section.arabic)
                                .arabicName(.caption)
                                .foregroundStyle(.secondary)
                        }

                        if !section.description.isEmpty {
                            QuotedArabicText(section.description, .caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        LazyVGrid(columns: compareColumns, alignment: .leading, spacing: 6) {
                            ForEach(section.rows) { row in
                                compareRuleRow(color: row.color, english: row.title, count: row.count)
                                    .contentShape(Rectangle())
                                    .onTapGesture { previewRiwayah(tag: row.tag, scroll: scroll) }
                            }
                        }
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentSurface(rectangle: true)
                }
            }
        } else {
            LoadingRows(spoken: "Indexing all riwayah legends…", symbol: "paintpalette")
                .padding(.horizontal, 12)
                .contentSurface(rectangle: true)
        }
    }

    /// The by-qiraah sections: Asim first (Hafs an Asim on top of it - user rule), the other
    /// qiraat alphabetically (ignoring "al-"), each holding its bundled riwayah packs.
    private struct CompareQiraahGroup: Identifiable {
        let teacher: String
        let teacherArabic: String
        let includesHafs: Bool
        let options: [Settings.Riwayah.Option]
        var id: String { teacher }
    }

    private static let compareQiraahGroups: [CompareQiraahGroup] = {
        let hafs = Settings.Riwayah.option(for: Settings.Riwayah.hafsTag)
        let byTeacher = Dictionary(grouping: packOptions, by: \.teacher)
        func alphaKey(_ teacher: String) -> String {
            let lower = teacher.lowercased()
            return lower.hasPrefix("al-") ? String(lower.dropFirst(3)) : lower
        }
        var groups: [CompareQiraahGroup] = [
            CompareQiraahGroup(
                teacher: hafs.teacher,
                teacherArabic: hafs.teacherArabic,
                includesHafs: true,
                options: (byTeacher[hafs.teacher] ?? []).sorted { $0.label < $1.label }
            )
        ]
        let rest = byTeacher.keys
            .filter { $0 != hafs.teacher }
            .sorted { alphaKey($0) < alphaKey($1) }
        for teacher in rest {
            guard let opts = byTeacher[teacher], let first = opts.first else { continue }
            groups.append(CompareQiraahGroup(
                teacher: teacher,
                teacherArabic: first.teacherArabic,
                includesHafs: false,
                options: opts.sorted { $0.label < $1.label }
            ))
        }
        return groups
    }()

    // MARK: By-rule index

    private struct CompareRuleRowItem: Identifiable {
        let id: String
        let color: Color
        let title: String
        /// The riwayah this row stands for - tapping it previews that riwayah's own legend.
        let tag: String
        /// The words this riwayah's print colors with the rule; nil for the Hafs engine rows.
        var count: Int? = nil
    }

    private struct CompareRuleSection: Identifiable {
        let key: String
        let english: String
        let arabic: String
        let description: String
        let rows: [CompareRuleRowItem]
        var id: String { key }
    }

    /// Print-derived rule keys whose equivalent the HAFS legend also colors - only these get a
    /// "Hafs an Asim" row (at the top of their section, user rule). Kept deliberately narrow:
    /// a Hafs row claims "the standard Hafs color code marks this", so rules Hafs applies but
    /// never colors (its four sakt places, the lone imalah of 11:41) stay off this list.
    nonisolated private static let hafsColoredCounterparts: [String: [TajweedLegendCategory]] = [
        "idgham": [.idghamGhunnah, .idghamBilaGhunnah],
        "madd_badal": [.maddNatural],
        "madd_leen": [.maddSukoon],
    ]

    /// Rule keys that are ONE rule printed under two captions, folded into a single section. Sixteen of
    /// the prints call the magenta "the letter differing from Hafs" and three (ad-Duri, Khalaf, Khallad)
    /// call it "the word differing from Hafs" - the same color marking the same thing. Split across two
    /// sections the index read as "only some riwayat mark what differs from Hafs" (Abu's report); every
    /// riwayah does. The per-riwayah cards still show each print's own wording. The fold itself lives in
    /// the store (`QiraahTajweedStore.ruleAliases`), shared with the riwayat page's color-code guide.
    nonisolated private static var compareRuleAliases: [String: String] { QiraahTajweedStore.ruleAliases }

    /// Titles and descriptions for a folded section, so it isn't named after whichever print sorted first.
    /// `english` is the plain English title (`QiraahTajweedStore.ruleTitleOverrides`), untranslated like
    /// the packs' captions; the section header translates it when it draws it.
    nonisolated private static let compareRuleOverrides: [String: (english: String, arabic: String, description: String)] = [
        "khilaf_harf": (
            QiraahTajweedStore.ruleTitleOverrides["khilaf_harf"]?.english ?? "Differing from Ḥafṣ",
            QiraahTajweedStore.ruleTitleOverrides["khilaf_harf"]?.arabic ?? "المُخَالِفُ لِحَفصٍ",
            String(localized: "Read differently from the Ḥafṣ an ʿĀṣim reading. Every riwayah marks this.")
        )
    ]

    /// Loads every bundled pack's legend and inverts it: rule key -> the riwayat that mark it.
    /// Hafs-only engine rules do NOT get sections of their own (user rule) - Hafs appears only
    /// inside sections other riwayat opened, via `hafsColoredCounterparts`.
    nonisolated private static func buildRuleSections() -> [CompareRuleSection] {
        struct Collected {
            var english: String
            var arabic: String
            var rows: [CompareRuleRowItem] = []
            /// The printed caption each riwayah gives this rule, in label order - only ever more than
            /// one for a folded section, and then it is worth telling the reader which print says what.
            var captions: [(english: String, labels: [String])] = []

            mutating func note(caption: String, label: String) {
                if let idx = captions.firstIndex(where: { $0.english == caption }) {
                    captions[idx].labels.append(label)
                } else {
                    captions.append((english: caption, labels: [label]))
                }
            }
        }
        var byKey: [String: Collected] = [:]

        for option in packOptions.sorted(by: { $0.label < $1.label }) {
            let counts = QiraahTajweedStore.shared.ruleWordCounts(for: option.tag)
            for entry in QiraahTajweedStore.shared.legend(for: option.tag) {
                let key = compareRuleAliases[entry.key] ?? entry.key
                var collected = byKey[key] ?? Collected(english: entry.english, arabic: entry.arabic)
                collected.rows.append(CompareRuleRowItem(
                    id: "\(key)-\(option.tag)",
                    color: entry.color,
                    title: option.displayLabel(),
                    tag: option.tag,
                    count: counts[entry.key]
                ))
                collected.note(caption: entry.english, label: option.displayLabel())
                byKey[key] = collected
            }
        }

        return byKey
            .map { key, collected -> CompareRuleSection in
                let hafsRows = (hafsColoredCounterparts[key] ?? []).map { category in
                    CompareRuleRowItem(
                        id: "\(key)-hafs-\(category.rawValue)",
                        color: category.color,
                        title: AppLanguage.isArabicScript
                            ? "\(Settings.Riwayah.option(for: Settings.Riwayah.hafsTag).displayLabel(omitsDefaultSuffix: true)) - \(category.transliteration)"
                            : "\(Settings.Riwayah.hafsLabel.markedName) - \(category.transliteration)",
                        tag: Settings.Riwayah.hafsTag
                    )
                }
                let override = compareRuleOverrides[key]
                let base = override?.description ?? QiraahTajweedStore.shortDescriptions[key] ?? ""
                return CompareRuleSection(
                    key: key,
                    english: override?.english ?? collected.english,
                    arabic: override?.arabic ?? collected.arabic,
                    description: [base, captionNote(collected.captions)]
                        .filter { !$0.isEmpty }
                        .joined(separator: " "),
                    rows: hafsRows + collected.rows
                )
            }
            // The app's one rule order (`QiraahTajweedStore.ruleOrder`): taqlil right after imalah, the
            // merges before the tilts, instead of wherever the alphabet left them (Abu, 2026-11-01).
            .sorted {
                let rankA = QiraahTajweedStore.ruleRank($0.key), rankB = QiraahTajweedStore.ruleRank($1.key)
                return rankA == rankB ? $0.english < $1.english : rankA < rankB
            }
    }

#if DEBUG
    /// "-auditTajweedLegends": the by-rule index exactly as the compare screen builds it, printed and
    /// written to Documents/legendaudit.txt. The legend page is reachable only by tapping, and taps are
    /// not scriptable in the simulator, so this is the only way to check what the index actually lists.
    nonisolated static func auditRuleSections() {
        var lines: [String] = []
        for section in buildRuleSections() {
            lines.append("\(section.key) | \(section.english) | \(section.arabic) | \(section.rows.count) rows")
            lines.append("   rows: \(section.rows.map(\.title).joined(separator: ", "))")
            if !section.description.isEmpty { lines.append("   \(section.description)") }
        }
        for line in lines { print("LEGEND AUDIT \(line)") }
        fflush(stdout)
        if let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            try? lines.joined(separator: "\n").write(to: documents.appendingPathComponent("legendaudit.txt"),
                                                     atomically: true, encoding: .utf8)
        }
    }
#endif

    /// "The prints caption it differently: ..." - written only for a folded section, and only naming the
    /// riwayat whose caption is the minority one, so the sentence stays a sentence.
    nonisolated private static func captionNote(_ captions: [(english: String, labels: [String])]) -> String {
        guard captions.count > 1,
              let majority = captions.max(by: { $0.labels.count < $1.labels.count }) else { return "" }
        let others = captions
            .filter { $0.english != majority.english }
            .map { String(localized: "“\($0.english.localizedDisplay)” in \(ListFormatter.localizedString(byJoining: $0.labels))") }
        guard !others.isEmpty else { return "" }
        // Arabic separates the clauses with its own semicolon ("؛").
        let separator = AppLanguage.isArabicScript ? "؛ " : "; "
        return String(localized: "The prints caption it differently: \(others.joined(separator: separator)); “\(majority.english.localizedDisplay)” in the rest.")
    }

    /// One riwayah's card: the rules its print colors, then how long it holds each madd.
    private func compareCardShell<Rows: View>(title: String, arabic: String, tag: String,
                                              @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // The Arabic drops under the title when the two miss one line, never shrunk (Abu,
            // 2026-12-10: "it's chopped").
            BesideOrBelow(spacing: 22) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
            } value: {
                Text(arabic)
                    .arabicName(.caption)
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: compareColumns, alignment: .leading, spacing: 6) {
                rows()
            }

            Text("Madd lengths, in counts")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.top, 2)
                .accessibilityHidden(true)

            QiraatMaddStrip(tag: tag)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentSurface(rectangle: true)
    }

    /// Tapping any riwayah in the comparison previews ITS legend - the reason to read the comparison
    /// is to find the riwayah you want to look at properly, and the alternative was scrolling back to
    /// the picker and finding the same name in a two-level menu. Leaves the compare mode (the previewed
    /// legend is what you asked to see) and returns the page to the top, since the content underneath
    /// the finger is replaced wholesale. Never touches what is being READ.
    private func previewRiwayah(tag: String, scroll: ScrollViewProxy?) {
        settings.hapticFeedback()
        withAnimation {
            previewTag = tag
            compareAll = false
            scroll?.scrollTo(Self.legendTopAnchorID, anchor: .top)
        }
    }

    /// `count`: the words the riwayah's print colors with the rule, when known (Abu, 2026-11-01:
    /// "for comparing riwayaat mention the count of each riwayah"); the Hafs engine rows have none.
    private func compareRuleRow(color: Color, english: String, count: Int? = nil) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)

            // A second line rather than a shrink beside a short name (Abu, 2026-12-10: "it's chopped").
            Text(english)
                .font(.caption2)
                .foregroundStyle(.primary)
                .lineLimit(2)

            if let count {
                Spacer(minLength: 2)

                Text(count.formatted())
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(color)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The full page alone: with the comparison brought up, nothing else of it renders (the always-on copy at
    /// its bottom is what you scroll past otherwise).
    private var compareOnlyMode: Bool { settings.showQiraahDetails && compareAll }

    /// The page header, so a riwayah tapped deep inside the comparison lands with its legend in view.
    private static let legendTopAnchorID = "tajweedLegendTop"

    var body: some View {
        // The key to the colors on one screen, and every rule a teacher names under its group, the noon's first
        // and the meem's after them (Abu, 2026-12-21: "show all tajweed rules ... I want everything divide into
        // nuun and meem"; 2026-12-23: "for the full view bring back grid mode divided into all the new groups").
        LegendPages(showsFull: isDetailed) { shortPage } full: { fullPage }
        // Pushed inside the Quran settings sheet as well as presented as one: its own bar either way.
        .sheetNowPlayingBar()
        .accentWashedBackground()
        // The examples of both pages, painted ahead of the first tile and the first card.
        .task(id: currentRiwayahLegendTag) { TajweedLegendExamples.prewarm(tag: currentRiwayahLegendTag) }
        .task(id: effectiveLegendTag) { TajweedLegendExamples.prewarm(tag: effectiveLegendTag) }
        .navigationTitle("Legend")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showsDismissButton {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        settings.hapticFeedback()
                        presentationMode.wrappedValue.dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                    }
                    .tint(settings.accentColor.color)
                }
            }
            // In the reader's legend sheet the sheet draws the switch, the same on its three pages.
            if hostedDetailed == nil {
                ToolbarItem(placement: .primaryAction) {
                    LegendModeButton(showsDetailed: isDetailed, toggle: detailedBinding)
                }
            }
        }
        .onChange(of: isDetailed) { _ in inspectedRule = nil }
        #if DEBUG
        // Headless screenshots only: "-legendDetailed" starts on the full page, "-legendInspect <tile id>" opens
        // that tile's card ("full.<rule id>" on the full page).
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-legendDetailed") { detailedBinding.wrappedValue = true }
            if let flag = args.firstIndex(of: "-legendInspect"), args.indices.contains(flag + 1) {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { inspectedRule = args[flag + 1] }
            }
        }
        #endif
    }

    // MARK: The pages

    /// One screen of small tiles, about what is being read (Abu, 2026-12-22: "I liked that short compact look
    /// we had before where we didn't need to scroll").
    private var shortPage: some View {
        ScrollViewReader { scroll in
            LegendPageBody(compact: true, dense: currentRiwayahLegendTag == nil) {
                shortLead
                if let tag = currentRiwayahLegendTag {
                    printedKeys(tag: tag)
                } else {
                    ForEach(LegendKeySection.hafs) { section in
                        LegendHeading(title: section.title, note: section.hasCounts ? Self.countsNote : nil, tight: true)
                        LegendTileRows(items: section.keys, name: \.name) { keyTile($0) }
                    }
                    ownWaysDoor
                }
            }
            #if DEBUG
            // "-legendScrollTo readingRules" brings the Reading Rules card to the top. Headless screenshots only.
            .onAppear {
                let args = ProcessInfo.processInfo.arguments
                if let flag = args.firstIndex(of: "-legendScrollTo"), args.indices.contains(flag + 1) {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { scroll.scrollTo(args[flag + 1], anchor: .top) }
                }
            }
            #endif
        }
    }

    /// Every rule, each on a word of the Quran.
    private var fullPage: some View {
        ScrollViewReader { scroll in
            LegendPageBody {
                VStack(spacing: 0) {
                    LegendLeadRow(title: Self.leadTitle) {
                        // With qiraah details on: the color code of ANY riwayah, without changing what is being read.
                        if settings.showQiraahDetails { previewMenu } else { LegendCaption(text: fullCaption) }
                    } trailing: {
                        HStack(spacing: 10) {
                            pageMenu
                            tajweedToggle
                        }
                    }
                    Divider()
                        .padding(.leading, 14)
                    allahRow
                }
                .legendLeadSurface()
                .id(Self.legendTopAnchorID)

                if compareOnlyMode {
                    compareAllSection(scroll: scroll)
                        .padding(.top, 8)
                } else {
                    // Reading (or previewing) a non-Hafs riwayah, the only legend that applies is its own
                    // printed color code: the Hafs rules would describe colors that are not on the page.
                    if let tag = effectiveLegendTag {
                        printedRules(tag: tag)
                    } else {
                        hafsRules
                    }

                    // The full riwayat comparison, ALWAYS at the very bottom with qiraah details on (user
                    // rule); Compare All Riwayat in the page's menu brings it to the top.
                    if settings.showQiraahDetails {
                        compareAllSection(scroll: scroll)
                            .padding(.top, 16)
                    }
                }
            }
            .opacity(isLanding ? 0 : 1)
            // Asked for by the door at the foot of the page of tiles, once this page has faded in.
            .onChange(of: ownWaysAsked) { _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { jump(to: Self.ownWaysID, scroll) }
            }
            .onAppear {
                // Once the page has laid out: a lazy stack has nothing to scroll to before.
                if let target = opensAt ?? (ownWaysAsked > 0 ? Self.ownWaysID : nil), !hasLanded { DispatchQueue.main.async { jump(to: target, scroll) } }
                hasLanded = true
            }
            #if DEBUG
            // "-legendScrollTo <rule or section id>" scrolls to it here. Headless screenshots only.
            .onAppear {
                let args = ProcessInfo.processInfo.arguments
                if let flag = args.firstIndex(of: "-legendScrollTo"), args.indices.contains(flag + 1) {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { jump(to: args[flag + 1], scroll) }
                }
            }
            #endif
        }
    }

    /// Brings a group's heading, or the row a rule's tile stands in, to the top of the full page, behind a
    /// short fade.
    ///
    /// The stack only guesses the height of the rows it has not built. Going down the page the guess rights
    /// itself: the first scroll lands some rows short, and the next ones, with the rows around the landing
    /// built, land on it.
    private func jump(to id: String, _ scroll: ScrollViewProxy) {
        let target = FullRow.rows(typeSize).first { $0.holds(id) }?.id ?? id
        func at(_ seconds: Double, _ step: @escaping () -> Void) {
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: step)
        }
        withAnimation(.easeOut(duration: 0.12)) { isLanding = true }
        for step in [0.12, 0.22, 0.36] { at(step) { scroll.scrollTo(target, anchor: .top) } }
        at(0.42) { withAnimation(.easeIn(duration: 0.18)) { isLanding = false } }
    }

    // MARK: The first card

    private static let leadTitle = String(localized: "Show Tajweed colors")

    private var fullCaption: String {
        // The reader's Legend button stays up with the colors off (grey dots), so this switch stays one
        // tap away; only Simple Mode folds the button while nothing is colored.
        settings.hides(.legendPill) && ThemeHighlights.shared.isEmpty
            ? String(localized: "Simple Mode hides the Legend button while nothing is colored. To turn this back on, go to Quran Settings → Arabic Text")
            : String(localized: "Tap a rule to see what it means")
    }

    private var tajweedToggle: some View {
        LegendLeadToggle(title: Self.leadTitle, isOn: tajweedColorsBinding, accent: settings.accentColor.color)
    }

    private static let allahTitle = String(localized: "Highlight Allah")
    private static let colorsTitle = String(localized: "Tajweed Colors")

    /// The name of Allah in red, one switch here for the whole app (Abu, 2026-12-29: "Highlight name of Allah
    /// should be at the top of tajweed legend say it controls it for everything though"). Settings keeps a
    /// switch each for the Quran, the hadiths and the Islam tab; this one sets the three together, and shows
    /// the Quran's, which the page under the Legend is drawn with. It is not one of the colors, so the
    /// colors' switch does not grey it.
    private var allahToggle: some View {
        LegendLeadToggle(title: Self.allahTitle, isOn: Binding(
            get: { quranDisplay.highlightAllahNames },
            set: { on in
                settings.highlightAllahNames = on
                settings.highlightAllahNamesHadith = on
                settings.highlightAllahNamesIslam = on
            }
        ), accent: settings.accentColor.color)
        .accessibilityHint(Text("Sets it in the Quran, the hadiths and the Islam tab"))
    }

    /// The full page's row of it, under the colors' own.
    private var allahRow: some View {
        LegendLeadRow(title: Self.allahTitle, caption: String(localized: "His name in red, in the whole app: Quran, hadiths and the Islam tab")) {
            allahToggle
        }
    }

    /// The short page's first card: the two switches side by side, each with its words on one line, since a
    /// second row would push the tiles off the one screen they are made to stand on. Where the words do not fit
    /// that way (a narrow phone, a long language, a large text size) the card is the book page's two rows.
    private var shortLead: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                LegendLeadHalf(title: Self.colorsTitle, caption: String(localized: "Tap a color")) { tajweedToggle }
                Divider()
                LegendLeadHalf(title: Self.allahTitle, caption: String(localized: "In the whole app")) { allahToggle }
            }
            .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 0) {
                LegendLeadRow(title: Self.leadTitle, caption: String(localized: "Tap a color to see what it means")) { tajweedToggle }
                Divider().padding(.leading, 14)
                allahRow
            }
        }
        .legendLeadSurface()
    }

    /// The master switch, mirrored onto every category so the tiles visibly go plain with it.
    private var tajweedColorsBinding: Binding<Bool> {
        Binding(
            get: { settings.showTajweedColors },
            set: { newValue in
                settings.showTajweedColors = newValue
                TajweedLegendCategory.allCases.forEach {
                    settings.setTajweedCategory($0, visible: newValue)
                }
            }
        )
    }

    /// What acts on the whole page: the comparison, every color at once, and the way back to the mushaf's own
    /// once one has been changed. Three rows of buttons stood over the rules before (Abu, 2026-12-23: "we gotta
    /// a lot of empty space we can fix").
    private var pageMenu: some View {
        // Read through Settings so Reset Colors comes and goes with the stored string.
        let _ = settings.tajweedCustomColors
        let entries = effectiveLegendTag.map { QiraahTajweedStore.shared.legend(for: $0) }
        let keys = entries?.map(\.colorKey) ?? TajweedLegendCategory.allCases.map { TajweedColorOverrides.key(for: $0) }
        let customized = keys.filter { TajweedColorOverrides.shared.isCustomized($0) }
        return Menu {
            if settings.showQiraahDetails {
                Button {
                    settings.hapticFeedback()
                    withAnimation { compareAll.toggle() }
                } label: {
                    Label(compareAll ? "Show Full Legend" : "Compare All Riwayat",
                          systemImage: compareAll ? "rectangle.stack.fill" : "rectangle.stack")
                }
                Divider()
            }
            Button { setAll(entries, visible: true) } label: { Label("Show All", systemImage: "eye") }
            Button { setAll(entries, visible: false) } label: { Label("Hide All", systemImage: "eye.slash") }
            if !customized.isEmpty {
                Button {
                    settings.hapticFeedback()
                    withAnimation { settings.resetTajweedCustomColors(forKeys: customized) }
                } label: {
                    Label("Reset Colors", systemImage: "arrow.counterclockwise")
                }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.title3)
                .foregroundStyle(settings.accentColor.color)
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .fixedMenuOrder()
        .accessibilityLabel("More")
    }

    /// Every rule on the page, Hafs's or a riwayah's own.
    private func setAll(_ entries: [QiraahTajweedStore.LegendEntry]?, visible: Bool) {
        settings.hapticFeedback()
        withAnimation {
            if let entries {
                entries.forEach { settings.setRiwayahTajweedRule($0.key, visible: visible) }
                // The reading rules' tiles stand on the same page while they are on.
                if showsReadingRules { TajweedLegendCategory.allCases.forEach { settings.setTajweedCategory($0, visible: visible) } }
            } else {
                TajweedLegendCategory.allCases.forEach { settings.setTajweedCategory($0, visible: visible) }
            }
        }
    }

    // MARK: Hafs

    /// The full page's rows in one flat list. A lazy stack scrolls to a row it has not built yet only by the
    /// id its ForEach gives it, one level deep.
    private enum FullRow: Identifiable {
        case heading(LegendRuleSection)
        case tiles([LegendRule])
        /// Hafs's own ways, after his rules: a row of the list like the rest, so the door to them finds it.
        case ownWays

        var id: String {
            switch self {
            case .ownWays: return TajweedLegendView.ownWaysID
            case .heading(let section): return "full.section.\(section.id)"
            case .tiles(let rules): return "full.row.\(rules[0].id)"
            }
        }

        func holds(_ id: String) -> Bool {
            switch self {
            case .ownWays: return false
            case .heading(let section): return section.id == id
            case .tiles(let rules): return rules.contains { $0.id == id }
            }
        }

        static func rows(_ typeSize: DynamicTypeSize, sections: [LegendRuleSection] = LegendRuleSection.hafs) -> [FullRow] {
            sections.flatMap { section in
                [.heading(section)] + LegendTileRow<LegendRule, EmptyView>.rows(section.rules, typeSize).map { .tiles($0) }
            }
        }
    }

    /// Groups of Hafs's rules, each heading over its rows of tiles.
    private func ruleRows(_ rows: [FullRow]) -> some View {
        ForEach(rows) { row in
            switch row {
            case .heading(let section):
                LegendHeading(title: section.title,
                              note: Self.sectionsThatExplainCounts.contains(section.id) ? Self.countsNote : nil)
            case .tiles(let rules):
                LegendTileRow(items: rules, name: \.name) { ruleTile($0) }
            case .ownWays:
                hafsOwnWays
            }
        }
    }

    @ViewBuilder
    private var hafsRules: some View {
        ruleRows(FullRow.rows(typeSize) + [.ownWays])

        // The qiraat sentence only with riwayah/qiraah shown: with it hidden the legend never mentions
        // qiraat at all (user rule).
        Text(settings.showQiraahDetails
             ? "This covers Tajweed rules for Hafs an Asim recitation, the most widely used qiraah. Other qiraat may apply these rules slightly differently."
             : "This covers Tajweed rules for Hafs an Asim recitation, the most widely used way of reciting the Quran.")
            .font(.caption)
            .foregroundStyle(Color.secondaryOnGlass)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
            .padding(.top, 8)
    }

    /// What the numbers on the tiles are.
    private static let countsNote = String(localized: "Numbers are counts")
    /// The first group with numbers, and the first of the madds, some screens below it.
    private static let sectionsThatExplainCounts = ["noon", "maddTwo"]

    /// A rule on a word of the Quran: its letters in their colors there, so the color is learned where it is read.
    private func ruleTile(_ rule: LegendRule) -> some View {
        let visible = rule.color.map { settings.isTajweedCategoryVisible($0) } ?? true
        return LegendCardTile(id: "full.\(rule.id)", inspected: $inspectedRule, hint: String(localized: "Shows what the rule means")) {
            LegendRuleCard(rule: rule)
                .environment(\.legendSoftColors, softensReadingRules)
        } tile: {
            LegendWordTile(title: rule.name, caption: rule.meaning, pill: Self.countPill(rule.length, color: rule.color?.color),
                           pillInCorner: true, dot: visible ? (rule.color.map { .color($0.color) } ?? .uncolored) : .hidden) {
                if let lead = rule.lead { LegendPhrase(example: lead, dimmed: !visible) }
            }
        }
        .environment(\.legendSoftColors, softensReadingRules)
        .accessibilityValue(visible ? "" : String(localized: "Hidden"))
    }

    private func keyTile(_ key: LegendKey) -> some View {
        let visible = settings.isTajweedCategoryVisible(key.color)
        return LegendCardTile(id: key.id, inspected: $inspectedRule, hint: String(localized: "Shows what the rule means")) {
            Group {
                if key.ruleIDs.count == 1, let rule = key.rules.first {
                    LegendRuleCard(rule: rule)
                } else {
                    LegendKeyCard(key: key)
                }
            }
            .environment(\.legendSoftColors, softensReadingRules)
        } tile: {
            LegendKeyTile(title: key.name, subtitle: key.brief, pill: Self.countPill(key.counts, color: key.color.color), dimmed: !visible,
                          wash: key.color.color) {
                LegendLetters(mark: key.mark, dimmed: !visible, side: LegendMetrics.mark.width * LegendMetrics.markGrowth(typeSize))
            }
        }
        .environment(\.legendSoftColors, softensReadingRules)
        .accessibilityValue(visible ? "" : String(localized: "Hidden"))
    }

    private static func countPill(_ length: QiraatMaddLength?, color: Color?) -> LegendPill? {
        length.map { LegendPill(text: $0.short, spoken: $0.label.localizedDigits, color: color) }
    }

    // MARK: A riwayah's own print

    /// The rules its print colors on the first page, each with a word of that print: large where there are up to
    /// four (al-Bazzi's; Abu, 2026-12-21: "look at ho wmuch free space there is in other qiraat yet we still
    /// have line limit 1"), beside their names where there are more (Warsh's eight). Then how long it holds
    /// every madd, on the same small tiles as Hafs's (Abu: "Mention the mudud for different qiraat just like
    /// for hafs an assim"). Any riwayah stands on one screen.
    @ViewBuilder
    private func printedKeys(tag: String) -> some View {
        let entries = QiraahTajweedStore.shared.legend(for: tag)
        let counts = QiraahTajweedStore.shared.ruleWordCounts(for: tag)
        // Qalun's print colors two rules alone.
        let size: CGFloat = entries.count <= 2 ? 52 : 38

        LegendHeading(title: String(localized: "Colored in the Mushaf"), caption: Self.printCaption, tight: true, riwayah: tag)
        LegendTileRows(items: entries, name: \.english.localizedDisplay, arabic: \.arabic) { entry in
            if entries.count <= 4 {
                entryTile(entry, tag: tag, id: entry.id, count: counts[entry.key], size: size,
                          caption: TajweedLegendExamples.countLabel(counts[entry.key]))
            } else {
                let visible = settings.isRiwayahTajweedRuleVisible(entry.key)
                LegendCardTile(id: entry.id, inspected: $inspectedRule, hint: String(localized: "Shows what the rule means")) {
                    LegendPrintedRuleCard(entry: entry, tag: tag, count: counts[entry.key])
                } tile: {
                    // Five or six leave room for the Arabic name too; Warsh's eight do not.
                    LegendKeyTile(title: entry.english.localizedDisplay,
                                  arabic: AppLanguage.isArabicScript || entries.count > 6 ? nil : entry.arabic,
                                  subtitle: TajweedLegendExamples.countLabel(counts[entry.key]),
                                  dimmed: !visible, markSize: LegendMetrics.word, titleLines: 3, wash: entry.color) {
                        LegendPrintedWord(entry: entry, tag: tag, size: 26, dimmed: !visible)
                    }
                }
                .accessibilityValue(visible ? "" : String(localized: "Hidden"))
            }
        }

        readingRulesLead(compact: true)
        LegendHeading(title: TajweedLegendCategory.Section.madd.title, note: Self.countsNote, tight: true)
        LegendTileRows(items: LegendHeldMadd.all(tag: tag), name: \.name) { madd in
            LegendCardTile(id: madd.id, inspected: $inspectedRule, hint: String(localized: "Shows what the rule means")) {
                LegendHeldMaddCard(madd: madd, tag: tag)
            } tile: {
                LegendKeyTile(title: madd.name, subtitle: madd.brief, pill: Self.countPill(madd.length, color: madd.color), wash: madd.color) {
                    LegendLetters(text: madd.mark, color: madd.color, side: LegendMetrics.mark.width * LegendMetrics.markGrowth(typeSize))
                }
            }
        }
        if showsReadingRules {
            ForEach(LegendKeySection.hafs.filter { $0.id != "madd" }) { section in
                LegendHeading(title: section.title, note: section.hasCounts ? Self.countsNote : nil, tight: true)
                LegendTileRows(items: section.keys, name: \.name) { keyTile($0) }
            }
        }
        ownWaysDoor
    }

    /// The same rules on the full page, each word over what the color says, then the madds the same way.
    @ViewBuilder
    private func printedRules(tag: String) -> some View {
        let entries = QiraahTajweedStore.shared.legend(for: tag)
        let counts = QiraahTajweedStore.shared.ruleWordCounts(for: tag)
        let label = optionLabel(forTag: tag)

        LegendHeading(title: String(localized: "Colored in the Mushaf"), caption: Self.printCaption, riwayah: tag)
        LegendTileRows(items: entries, name: \.english.localizedDisplay, arabic: \.arabic) { entry in
            entryTile(entry, tag: tag, id: "full.\(entry.id)", count: counts[entry.key], size: 34,
                      caption: entry.shortDescription.isEmpty ? nil : entry.shortDescription)
        }

        readingRulesLead(compact: false)
        LegendHeading(title: TajweedLegendCategory.Section.madd.title,
                      caption: String(localized: "How many counts \(label) holds each madd. The natural madd is always 2."))
        LegendTileRows(items: LegendHeldMadd.all(tag: tag), name: \.name) { madd in
            LegendCardTile(id: "full.\(madd.id)", inspected: $inspectedRule, hint: String(localized: "Shows what the rule means")) {
                LegendHeldMaddCard(madd: madd, tag: tag)
            } tile: {
                LegendWordTile(title: madd.name, caption: madd.meaning, pill: Self.countPill(madd.length, color: madd.color),
                               pillInCorner: true, dot: madd.color.map { .color($0) } ?? .uncolored) {
                    LegendHeldMaddWord(madd: madd, tag: tag, size: LegendMetrics.tileWord)
                }
            }
        }
        if showsReadingRules {
            ruleRows(FullRow.rows(typeSize, sections: LegendRuleSection.hafs.filter { !Self.maddSections.contains($0.id) }))
        }
        ownWays(tag: tag)
    }

    // MARK: Reading rules

    /// The second kind of color on a riwayah's page, off until it is asked for: the rules every riwayah is
    /// recited by, in the colors Hafs's legend gives them. The page's first card over again (a name, a line,
    /// a switch), between what the print colors and everything else: on, it colors the madds under it and
    /// brings the other rules' tiles in below them. `compact`: the short page, where the line is a few words.
    ///
    /// They are in beta, so the name carries the BETA capsule and the line says they may have mistakes.
    ///
    /// On, the card has a second row for how strongly they are drawn: soft, so the print's colors stand out,
    /// until Full Color is switched on (Abu, 2026-12-25: "I lowkey like B but have a setting so if a person
    /// really just wants to only read that qiraah they can have A"). It is an option of this switch and of
    /// nothing else, so it stands under it and only while it is on.
    private func readingRulesLead(compact: Bool) -> some View {
        VStack(spacing: 0) {
            LegendLeadRow(title: Self.readingTitle, beta: true, caption: readingCaption(compact: compact)) {
                LegendLeadToggle(title: Self.readingTitle, isOn: Binding(
                    get: { settings.showRiwayahReadingRules },
                    set: { settings.showRiwayahReadingRules = $0 }
                ), accent: settings.accentColor.color)
                // With the colors off there is nothing for it to add to (Design Grammar 2: the reason is the line).
                .disabled(!settings.showTajweedColors)
            }
            if showsReadingRules {
                Divider()
                    .padding(.leading, 14)
                LegendLeadRow(title: Self.fullColorTitle, caption: fullColorCaption(compact: compact)) {
                    LegendLeadToggle(title: Self.fullColorTitle, isOn: Binding(
                        get: { settings.riwayahReadingRulesFullColor },
                        set: { settings.riwayahReadingRulesFullColor = $0 }
                    ), accent: settings.accentColor.color)
                }
            }
        }
        .legendLeadSurface()
        .padding(.top, 6)
        .id(Self.readingRulesID)
    }

    private static let readingRulesID = "readingRules"
    private static let readingTitle = String(localized: "Reading Rules")
    private static let fullColorTitle = String(localized: "Full Color")

    /// The line says what they are and, in beta, what may be wrong with them: unlike the colors above, these
    /// are not a print's. The engine works them out from the spelling, so a slip in it is a wrong color.
    private func readingCaption(compact: Bool) -> String {
        guard settings.showTajweedColors else { return String(localized: "Turn on Tajweed colors to use this") }
        return compact
            ? String(localized: "Madd, ghunnah and more. May have mistakes.")
            : String(localized: "Madd, ghunnah, qalqalah and the other rules every riwayah is read by, in the colors of Hafs. They are worked out from the spelling instead of taken from a print, so they may have mistakes.")
    }

    private func fullColorCaption(compact: Bool) -> String {
        compact
            ? String(localized: "As strong as the mushaf's own colors")
            : String(localized: "As strong as the mushaf's own colors. Off, they are softer, so the mushaf's colors stand out.")
    }

    /// The reading rules are being drawn, so their tiles stand under the riwayah's own.
    private var showsReadingRules: Bool { settings.showRiwayahReadingRules && settings.showTajweedColors }

    /// A riwayah's page draws the reading rules soft until Full Color is on, and their tiles and cards with
    /// them, so a color on a tile is the color on the page. Hafs's own page is never soft.
    private var softensReadingRules: Bool {
        (isDetailed ? effectiveLegendTag : currentRiwayahLegendTag) != nil && !settings.riwayahReadingRulesFullColor
    }

    /// Hafs's madd groups. Under a riwayah they give way to its own Madd group, whose counts are its own.
    private static let maddSections: Set<String> = ["maddTwo", "maddHamzah", "maddSukoon"]

    /// The riwayah's name stands over it, as the heading's pill.
    private static let printCaption = String(localized: "Colored exactly as in its printed mushaf")

    // MARK: A riwayah's own ways

    /// What a riwayah does that no color on the page can show (Abu, 2026-12-28: "mention unique qiraah stuff in
    /// tajweed legend like basmallah and whatnot"), each beside what Hafs does there. After every color, on the
    /// full page; the page of tiles ends in a door to it, since it stands on one screen.
    @ViewBuilder
    private func ownWays(tag: String) -> some View {
        LegendHeading(title: Self.ownWaysTitle, caption: String(localized: "What no color can show, and what Hafs does there"), riwayah: tag)
            .id(Self.ownWaysID)
        QiraahOwnWaysCard(tag: tag)
    }

    /// Hafs's, on his own page and whether or not the qiraat are shown (Abu, 2026-12-30: "Keep this for hafs alone
    /// too"). With them hidden it names no other reader. Every one of his words has a page of its own, with where it
    /// comes and its sound, so the card ends in the door to them.
    private var hafsOwnWays: some View {
        let namesOthers = settings.showQiraahDetails
        return VStack(alignment: .leading, spacing: LegendMetrics.spacing) {
            LegendHeading(title: Self.ownWaysTitle,
                          caption: namesOthers ? String(localized: "What no color can show, and what the others do there")
                                               : String(localized: "What no color can show"),
                          riwayah: namesOthers ? Settings.Riwayah.hafsTag : nil)
            QiraahOwnWaysCard(tag: Settings.Riwayah.hafsTag, namesOthers: namesOthers)
            NavigationLink {
                LazyDestination { SpecialRulesView() }
            } label: {
                doorRow(title: String(localized: "Special Rules"), caption: String(localized: "Hear each word, and why it is read that way"))
            }
            .buttonStyle(.plain)
            .legendLeadSurface()
        }
    }

    private func doorRow(title: String, caption: String) -> some View {
        LegendLeadRow(title: title) {
            LegendCaption(text: caption)
        } trailing: {
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
    }

    private var ownWaysDoor: some View {
        Button {
            settings.hapticFeedback()
            // The full page may still be on another riwayah, or comparing them: the door is to this one's.
            previewTag = nil
            compareAll = false
            detailedBinding.wrappedValue = true
            ownWaysAsked += 1
        } label: {
            doorRow(title: Self.ownWaysTitle, caption: String(localized: "The basmalah and what else no color can show"))
        }
        .buttonStyle(.plain)
        .legendLeadSurface()
        .padding(.top, currentRiwayahLegendTag == nil ? 2 : 6)
    }

    fileprivate static let ownWaysID = "ownWays"
    private static let ownWaysTitle = String(localized: "Its Own Ways")

    private func entryTile(_ entry: QiraahTajweedStore.LegendEntry, tag: String, id: String, count: Int?, size: CGFloat,
                           caption: String?) -> some View {
        let visible = settings.isRiwayahTajweedRuleVisible(entry.key)
        return LegendCardTile(id: id, inspected: $inspectedRule, hint: String(localized: "Shows what the rule means")) {
            LegendPrintedRuleCard(entry: entry, tag: tag, count: count)
        } tile: {
            LegendWordTile(title: entry.english.localizedDisplay, arabic: AppLanguage.isArabicScript ? nil : entry.arabic,
                           caption: caption, dot: visible ? .color(entry.color) : .hidden) {
                LegendPrintedWord(entry: entry, tag: tag, size: size, dimmed: !visible)
            }
        }
        .accessibilityValue(visible ? "" : String(localized: "Hidden"))
    }
}

#Preview {
    AlIslamPreviewContainer(embedInNavigation: false) {
        TajweedLegendView()
    }
}

// MARK: - The cards

/// A few words of the Quran in a Hafs rule's colors.
struct LegendPhrase: View {
    @Environment(\.appearance) private var appearance
    let example: TajweedPhraseExample
    /// Its color is switched off: the words stand plain, as they do on the page.
    var dimmed = false
    var size: CGFloat = LegendMetrics.tileWord

    var body: some View {
        if let styled = TajweedLegendExamples.phrase(example) {
            LegendQuranWord(styled: dimmed ? LegendInk.plain(styled) : styled, fontName: appearance.quranDisplayFace, size: size)
        }
    }
}

/// One Hafs rule explained, the same card from either page: its word, large, what it is called, what to do, and
/// the letters it is about. A rule of several kinds shows a word of each instead. The rest waits behind Show More
/// (Abu, 2026-12-23: "Don't show multiple examples, unless they're different related examples, click a button to
/// see more"), and its color is changed or switched off at the foot.
struct LegendRuleCard: View {
    private let settings = Settings.shared
    @Environment(\.appearance) private var appearance
    @Environment(\.legendCard) private var card
    @Environment(\.legendSoftColors) private var soft
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let rule: LegendRule
    /// The kind of the rule a word is, when the card was asked for from that word: the card leads with it
    /// (Abu, 2026-12-29, of ءَآللَّهُ: "the madd al farq is really down in the list to find ... make the focus
    /// madd farq and explain it is part of madd lazim? Do that for all others?").
    var focus: LegendRuleFocus? = nil

    private var focused: TajweedRuleKind? {
        guard let focus else { return nil }
        return rule.kinds.first { $0.id == focus.kind }
    }

    /// The focused kind has a name of its own, which the word's row already used: it takes the card's names.
    private var headed: TajweedRuleKind? { focus?.takesNames == true ? focused : nil }

    var body: some View {
        let showsMore = card?.showsMore.wrappedValue ?? false
        let ink = rule.color.map { LegendInk.legible($0.color, soft: soft) } ?? Color.primary
        let counts = [rule.length?.label.localizedDigits].compactMap { $0 }
        VStack(alignment: .leading, spacing: 12) {
            if let lead = focused?.examples.first ?? (rule.showsKinds ? nil : rule.lead),
               let styled = TajweedLegendExamples.phrase(lead) {
                LegendCardWord(styled: styled, fontName: appearance.quranDisplayFace,
                               reference: TajweedLegendExamples.reference(surah: lead.surah, ayah: lead.ayah))
            }

            if let kind = headed {
                LegendCardHeader(title: kind.name, arabic: kind.arabic.isEmpty ? rule.arabic : kind.arabic,
                                 subtitle: String(localized: "A kind of \(rule.fullName)"), counts: counts)

                QuotedArabicText(kind.detail, .subheadline)
                    .fixedSize(horizontal: false, vertical: true)

                // What it is a kind of, in that rule's own words.
                VStack(alignment: .leading, spacing: 3) {
                    Text(rule.fullName)
                        .font(.footnote.weight(.semibold))
                    QuotedArabicText(rule.gist, .footnote)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(Color.secondaryOnGlass)
                .accessibilityElement(children: .combine)
            } else {
                LegendCardHeader(title: rule.name, arabic: rule.arabic, subtitle: rule.meaning, counts: counts)

                QuotedArabicText(rule.gist, .subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !rule.parts.isEmpty { partsKey }

            if let letters = rule.letters {
                TajweedRuleLetterChips(caption: letters.caption, letters: letters.letters,
                                       color: rule.lettersWear.map { LegendInk.legible($0.color, soft: soft) } ?? .primary)
            }

            if rule.showsKinds, headed == nil {
                // The word's own kind first.
                LegendCardRows(items: orderedKinds) { TajweedRuleKindRow(kind: $0, showsMore: showsMore || $0.id == focused?.id) }
            } else if headed == nil, let kind = focused {
                // The case this word is, said on the card itself; the other cases wait behind Show More.
                LegendCardRows(items: [kind]) { TajweedRuleKindRow(kind: $0, showsMore: true, leadsCard: true) }
            }

            if showsMore { more(ink) }
            if let card, hasMore {
                Divider()
                LegendMoreButton(isOpen: card.showsMore)
            }

            Divider()
            if let category = rule.color {
                LegendColorControls(
                    colorKey: TajweedColorOverrides.key(for: category), ruleName: rule.name, current: category.color,
                    customCaption: String(localized: "Your color"),
                    visible: settings.isTajweedCategoryVisible(category),
                    setVisible: { settings.setTajweedCategory(category, visible: $0) }
                )
            } else {
                Label(rule.allExamples.contains { !$0.paints.isEmpty } ? "No color of its own" : "Not colored in the mushaf",
                      systemImage: "circle.slash")
                    .font(.footnote)
                    .foregroundStyle(Color.secondaryOnGlass)
            }
        }
    }

    /// What each color of its word says.
    private var partsKey: some View {
        WrappingHStack(spacing: 14, lineSpacing: 4) {
            ForEach(rule.parts) { part in
                HStack(spacing: 6) {
                    LegendDotMark(dot: .color(part.color.color))
                    Text(part.text)
                        .font(.footnote)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// The examples past the one on the card: the focused kind's own first, then the rule's.
    private var others: [TajweedPhraseExample] {
        let led = focused?.examples.first ?? rule.lead
        let own = headed.map { Array($0.examples.dropFirst()) } ?? []
        return own + rule.examples.filter { $0.id != led?.id }
    }

    /// The rule's kinds with the word's own first.
    private var orderedKinds: [TajweedRuleKind] {
        guard let focused else { return rule.kinds }
        return [focused] + rule.kinds.filter { $0.id != focused.id }
    }

    /// The kinds the card has not already shown: none where it lists them all, and every one but the word's own
    /// where that kind leads the card.
    private var otherKinds: [TajweedRuleKind] {
        rule.showsKinds && headed == nil ? [] : rule.kinds.filter { $0.id != focused?.id }
    }

    private var hasMore: Bool {
        !others.isEmpty || !otherKinds.isEmpty || rule.tip != nil || !rule.families.isEmpty || rule.note != nil
            || !rule.sharesColorWith.isEmpty
    }

    @ViewBuilder
    private func more(_ ink: Color) -> some View {
        if !others.isEmpty { LegendCardRows(items: others) { TajweedPhraseExampleRow(example: $0) } }
        // A rule led by one word and still of several kinds.
        if !otherKinds.isEmpty {
            if focused != nil {
                Text("The other kinds of \(rule.fullName)")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.secondaryOnGlass)
            }
            LegendCardRows(items: otherKinds) { TajweedRuleKindRow(kind: $0, showsMore: true) }
        }
        if let tip = rule.tip { LegendTip(text: tip) }
        LetterFamilyPills(ids: rule.families, tint: ink)
        let shared = rule.sharesColorWith
        let notes = [LegendRuleSection.section(of: rule.id)?.caption, rule.note,
                     shared.isEmpty ? nil : String(localized: "The same color marks \(ListFormatter.localizedString(byJoining: shared)).")]
        ForEach(notes.compactMap { $0 }, id: \.self) { note in
            QuotedArabicText(note, .footnote)
                .foregroundStyle(Color.secondaryOnGlass)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// What a tile that stands for several rules opens: what they share, then each by name with a word of its own.
/// A tap on one opens its card in the same place, with the way back over it.
struct LegendKeyCard: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @Environment(\.legendCard) private var card
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let key: LegendKey

    var body: some View {
        if let id = card?.rule.wrappedValue, let rule = key.rules.first(where: { $0.id == id }) {
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    settings.hapticFeedback()
                    card?.rule.wrappedValue = nil
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.backward")
                        Text(key.name)
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(settings.accentColor.color)
                    .frame(minHeight: 28)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back")
                LegendRuleCard(rule: rule)
            }
        } else {
            overview
        }
    }

    private var overview: some View {
        VStack(alignment: .leading, spacing: 12) {
            LegendCardHeader(title: key.name, arabic: key.arabic, subtitle: key.brief,
                             counts: [key.counts?.label.localizedDigits].compactMap { $0 })

            QuotedArabicText(key.gist, .subheadline)
                .fixedSize(horizontal: false, vertical: true)

            LegendCardRows(items: key.rules) { rule in
                Button {
                    settings.hapticFeedback()
                    card?.rule.wrappedValue = rule.id
                } label: {
                    row(rule)
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Shows what the rule means")
            }

            Divider()
            LegendColorControls(
                colorKey: TajweedColorOverrides.key(for: key.color), ruleName: key.name, current: key.color.color,
                customCaption: String(localized: "Your color"),
                visible: settings.isTajweedCategoryVisible(key.color),
                setVisible: { settings.setTajweedCategory(key.color, visible: $0) }
            )
        }
    }

    private func row(_ rule: LegendRule) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(rule.name)
                    .font(.subheadline.weight(.semibold))
                QuotedArabicText(rule.meaning, .caption)
                    .foregroundStyle(Color.secondaryOnGlass)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if let lead = rule.lead {
                LegendPhrase(example: lead, size: LegendMetrics.rowWord)
                    .frame(maxWidth: 124, alignment: .trailing)
            }
            Image(systemName: "chevron.forward")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.secondaryOnGlass)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
    }
}

/// One rule of a riwayah's print: a word the print colors with it, its names and how many words wear it, the
/// note, and behind Show More the ayah that word is from and words from other surahs.
struct LegendPrintedRuleCard: View {
    private let settings = Settings.shared
    @Environment(\.legendCard) private var card
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let entry: QiraahTajweedStore.LegendEntry
    let tag: String
    let count: Int?

    var body: some View {
        let example = TajweedLegendExamples.riwayah(entry, tag: tag)
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 2) {
                LegendPrintedWord(entry: entry, tag: tag, size: LegendMetrics.cardWord)
                if let example {
                    Text(example.reference)
                        .font(.caption)
                        .foregroundStyle(Color.secondaryOnGlass)
                }
            }
            .frame(maxWidth: .infinity)

            LegendCardHeader(title: entry.english.localizedDisplay,
                             arabic: AppLanguage.isArabicScript ? nil : entry.arabic,
                             counts: [LegendHeldMadd.printedLength(entry.key, tag: tag)?.label.localizedDigits,
                                      TajweedLegendExamples.countLabel(count)].compactMap { $0 })

            let note = entry.longDescription.isEmpty ? entry.shortDescription : entry.longDescription
            if !note.isEmpty {
                QuotedArabicText(note, .subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // The rule beside the one reading most people know (Abu, 2026-12-28: "explain what it is compared to
            // hafs cause im a little confused by some of the rules").
            if let hafs = QiraahTajweedStore.hafsBeside[entry.key] { QiraahHafsLine(text: hafs) }

            if let card, let example {
                if card.showsMore.wrappedValue {
                    Divider()
                    example
                    LegendCardRows(items: TajweedLegendExamples.riwayahWords(entry, tag: tag)) { more in
                        LegendExampleRow(reference: more.reference, styled: more.word, fontName: example.fontName)
                    }
                }
                Divider()
                LegendMoreButton(isOpen: card.showsMore)
            }

            Divider()
            // A rule key means the same thing in every pack, so the pick follows the rule, not the riwayah: the
            // caption says so, because the change reaches past the legend on screen.
            LegendColorControls(
                colorKey: entry.colorKey, ruleName: entry.english.localizedDisplay, current: entry.color,
                customCaption: String(localized: "Your color, in every riwayah that marks this rule"),
                visible: settings.isRiwayahTajweedRuleVisible(entry.key),
                setVisible: { settings.setRiwayahTajweedRule(entry.key, visible: $0) }
            )
        }
    }
}

/// How long one riwayah holds one madd (`QiraatMaddLengths`), as an entry of its legend. The names are
/// the Hafs rules' own; the color is the print's where it colors that madd, else none.
struct LegendHeldMadd: Identifiable {
    let id: String
    let name: String
    let arabic: String
    let meaning: String
    /// On its tile: the few words and the letters Hafs's tile has for the same madd.
    let brief: String
    let mark: String
    let sample: String
    let gist: String
    let length: QiraatMaddLength
    /// Hafs's own length, where this riwayah's is another.
    let hafs: QiraatMaddLength?
    /// The print's own rule, where it colors this madd.
    let entry: QiraahTajweedStore.LegendEntry?
    /// The Hafs rule whose color the reading rules draw this madd in, where the print gives it none.
    let reading: TajweedLegendCategory?

    @MainActor var color: Color? {
        let settings = Settings.shared
        if let entry { return settings.isRiwayahTajweedRuleVisible(entry.key) ? entry.color : .secondary }
        // With Reading Rules on, the madd has on its tile the color it has on the page.
        guard let reading, settings.showRiwayahReadingRules else { return nil }
        guard settings.isTajweedCategoryVisible(reading) else { return .secondary }
        return settings.riwayahReadingRulesFullColor ? reading.color : ReadingRuleTone.soft(reading.color)
    }

    /// The sample with its madd in the color the page gives it while Reading Rules are on: the first letters
    /// the reading rules read as this madd. A page that keeps the separated madd at two counts writes no sign
    /// over it and the sample has one, so where the tile's own rule is not in the word, its first madd is taken.
    @MainActor var paintedSample: AttributedString {
        let settings = Settings.shared
        guard entry == nil, let reading, settings.showRiwayahReadingRules, settings.showTajweedColors,
              settings.isTajweedCategoryVisible(reading) else { return AttributedString(sample) }
        let rules = QiraahReadingRules.rules(in: sample).map { $0?.rawValue }
        let own = rules.contains(reading.rawValue)
        func holds(_ rule: String?) -> Bool { own ? rule == reading.rawValue : rule?.hasPrefix("madd") == true }
        guard let first = rules.firstIndex(where: holds) else { return AttributedString(sample) }
        let end = rules[first...].firstIndex { !holds($0) } ?? rules.count
        let painted = NSMutableAttributedString(string: sample)
        let color = UIColor(reading.color)
        painted.addAttribute(.foregroundColor, value: settings.riwayahReadingRulesFullColor ? color : ReadingRuleTone.soft(color),
                             range: NSRange(location: first, length: end - first))
        return (try? AttributedString(painted, including: \.uiKit)) ?? AttributedString(sample)
    }

    /// The pages that write no madd sign over a separated madd, their reader keeping it at two counts:
    /// there it is drawn as the two-count madd it is read as (`QiraahReadingRulesTests` holds this to the texts).
    static let pagesWithoutSeparatedSign: Set<String> = [
        Settings.Riwayah.qaloon, Settings.Riwayah.buzzi, Settings.Riwayah.qunbul, Settings.Riwayah.susi,
        Settings.Riwayah.ibnWardan, Settings.Riwayah.ibnJammaz, Settings.Riwayah.ruways, Settings.Riwayah.rawh,
    ]

    /// The madds a print colors, by its rule's key.
    private static let printed: [String: QiraatMaddKind] = ["madd_badal": .badal, "madd_leen": .lin]

    static func printedLength(_ ruleKey: String, tag: String) -> QiraatMaddLength? {
        printed[ruleKey].flatMap { QiraatMaddLengths.length($0, Settings.Riwayah.canonicalTag(tag)) }
    }

    static func all(tag: String) -> [LegendHeldMadd] {
        let canonical = Settings.Riwayah.canonicalTag(tag)
        let entries = QiraahTajweedStore.shared.legend(for: tag)
        /// `rule`: the Hafs entry whose names it takes, or its tile's where the tile stands for it, so the
        /// same madd reads the same on both pages. `kind` nil: held alike by all.
        func madd(_ rule: String, _ kind: QiraatMaddKind?, brief: String? = nil, sample: String, gist: String? = nil,
                  length: QiraatMaddLength? = nil, reading: TajweedLegendCategory? = nil) -> LegendHeldMadd? {
            guard let rule = LegendRuleSection.rule(rule),
                  let length = length ?? kind.flatMap({ QiraatMaddLengths.length($0, canonical) }) else { return nil }
            let key = LegendKeySection.hafs.flatMap(\.keys).first { $0.ruleIDs.first == rule.id }
            /// The tile's own words, where it stands for more than this one rule.
            let wide = key.flatMap { $0.ruleIDs.count > 1 ? $0 : nil }
            let hafs = kind.flatMap { QiraatMaddLengths.length($0, Settings.Riwayah.hafsTag) }
            return LegendHeldMadd(id: "madd.\(rule.id)", name: key?.name ?? rule.name, arabic: wide?.arabic ?? rule.arabic,
                                  meaning: wide?.brief ?? rule.meaning, brief: brief ?? key?.brief ?? rule.meaning,
                                  mark: key?.mark.text ?? rule.sample, sample: sample, gist: gist ?? wide?.gist ?? rule.gist,
                                  length: length, hafs: hafs == length ? nil : hafs,
                                  entry: entries.first { printed[$0.key] == kind && kind != nil }, reading: reading)
        }
        return [
            madd("maddTabee", nil, sample: "قَالَ", length: .init(2), reading: .maddNatural),
            madd("maddBadal", .badal, brief: String(localized: "Hamzah first"), sample: QiraatMaddKind.badal.example,
                 gist: String(localized: "The hamzah comes first and its long vowel follows."), reading: .maddNatural),
            madd("muttasil", .muttasil, sample: QiraatMaddKind.muttasil.example, reading: .maddConnected),
            madd("munfasil", .munfasil, sample: QiraatMaddKind.munfasil.example,
                 reading: pagesWithoutSeparatedSign.contains(canonical) ? .maddNatural : .maddSeparated),
            madd("laazimKalimi", .lazim, sample: QiraatMaddKind.lazim.example, reading: .maddNecessary),
            madd("leen", .lin, brief: String(localized: "Soft letters"), sample: QiraatMaddKind.lin.example,
                 gist: String(localized: "A waaw or yaa with a sukoon after a fatha, then a hamzah in the same word. Warsh alone holds it while reading on.")),
            madd("aarid", nil, sample: "نَسۡتَعِينُ", length: .init(2, 4, 6), reading: .maddSukoon),
        ].compactMap { $0 }
    }
}

/// A word with the madd in it: the print's own where it colors that madd, else a plain one, its madd in the
/// reading rules' color while those are on.
struct LegendHeldMaddWord: View {
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @Environment(\.appearance) private var appearance
    let madd: LegendHeldMadd
    let tag: String
    let size: CGFloat

    var body: some View {
        if let entry = madd.entry {
            LegendPrintedWord(entry: entry, tag: tag, size: size, dimmed: !Settings.shared.isRiwayahTajweedRuleVisible(entry.key))
        } else {
            LegendQuranWord(styled: madd.paintedSample, fontName: appearance.quranDisplayFace, size: size)
        }
    }
}

struct LegendHeldMaddCard: View {
    let madd: LegendHeldMadd
    let tag: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            LegendHeldMaddWord(madd: madd, tag: tag, size: LegendMetrics.cardWord)
                .frame(maxWidth: .infinity)
            LegendCardHeader(title: madd.name, arabic: madd.arabic, subtitle: madd.meaning,
                             counts: [madd.length.label.localizedDigits])
            QuotedArabicText(madd.gist, .subheadline)
                .fixedSize(horizontal: false, vertical: true)
            QiraahHafsLine(text: madd.hafs?.label.localizedDigits ?? String(localized: "The same length."))
        }
    }
}

/// The word a riwayah's print colors with the rule, painted as the print paints it.
/// A beta riwayah's text stays closed until the reader opens beta text, while its printed mushaf and this
/// legend do not wait for it: there the rule's own letters stand in, never a plain dot (Abu, 2026-12-22:
/// "make sure looks good for all qiraat").
struct LegendPrintedWord: View {
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    let entry: QiraahTajweedStore.LegendEntry
    let tag: String
    let size: CGFloat
    /// Its color is switched off: the word stands plain, as it does on the page.
    var dimmed = false

    /// The letters each rule is about, by its key.
    static let letters: [String: String] = [
        "khilaf_word": "ي ت", "khilaf_harf": "ي ت", "idgham": "ذ تّ", "imalah": "ىٰ", "imalah_taqlil": "ىٰ", "taqlil": "ىٰ",
        "silah_meem": "مُۥ", "ha_dhamir": "هِۦ", "sakt": "س", "ishmam_sad": "ص ز", "tashdid_ta": "تّ", "ibtida_wasl": "ٱ",
        "ghunnah_kha_ghayn": "ن خ", "madd_badal": "ءَا", "madd_leen": "ـَيۡ", "raa_muraqqaqah": "رِ", "lam_mughallazah": "لَ",
    ]

    var body: some View {
        if let word = TajweedLegendExamples.riwayahWord(entry, tag: tag) {
            LegendQuranWord(styled: dimmed ? LegendInk.plain(word) : word,
                            fontName: Settings.shared.quranArabicFontName(for: tag), size: size)
        } else if let letters = Self.letters[entry.key] {
            LegendLetters(text: letters, color: dimmed ? .secondary : entry.color, side: size * 1.6)
                .frame(height: size * 1.6)
        } else {
            LegendDotMark(dot: dimmed ? .hidden : .color(entry.color))
                .frame(height: size * 1.6)
        }
    }
}

/// A colored rule's foot, one row on both pages: the color itself, the only place it changes (Abu, 2026-09-20),
/// and the switch that takes it off the mushaf.
///
/// The system picker reports every step of a drag across its spectrum. Each stored change republishes
/// Settings and sends both readers to repaint, so the pick is committed once the hand has rested
/// (`commitDelay`); the well itself follows the finger meanwhile.
struct LegendColorControls: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    /// `TajweedColorOverrides` key of the rule.
    let colorKey: String
    /// Names the rule for VoiceOver ("Color for Qalqalah").
    let ruleName: String
    /// The color the rule wears now, custom or canonical.
    let current: Color
    let customCaption: String
    let visible: Bool
    let setVisible: (Bool) -> Void

    @State private var draft: Color?
    @State private var commit: Task<Void, Never>?

    private static let commitDelay: UInt64 = 250_000_000

    private var isCustom: Bool {
        // Read through Settings so the caption and Reset follow the stored string.
        let _ = settings.tajweedCustomColors
        return draft != nil || TajweedColorOverrides.shared.isCustomized(colorKey)
    }

    private var selection: Binding<Color> {
        Binding(
            get: { draft ?? current },
            set: { picked in
                draft = picked
                commit?.cancel()
                commit = Task { @MainActor in
                    try? await Task.sleep(nanoseconds: Self.commitDelay)
                    guard !Task.isCancelled else { return }
                    settings.setTajweedCustomColor(picked.hexString, forKey: colorKey)
                    draft = nil
                }
            }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            BesideOrBelow(spacing: 12, lineSpacing: 8) {
                HStack(spacing: 8) {
                    ColorPicker("Color for \(ruleName)", selection: selection, supportsOpacity: false)
                        .labelsHidden()
                    Text("Color")
                        .font(.subheadline.weight(.semibold))
                        .accessibilityHidden(true)
                    if isCustom { resetButton }
                }
            } value: {
                Button {
                    settings.hapticFeedback()
                    withAnimation { setVisible(!visible) }
                } label: {
                    Text(visible ? "Hide This Color" : "Show This Color")
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(settings.accentColor.color)
            }
            if isCustom {
                Text(customCaption)
                    .font(.caption)
                    .foregroundStyle(Color.secondaryOnGlass)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var resetButton: some View {
        Button {
            settings.hapticFeedback()
            commit?.cancel()
            draft = nil
            withAnimation { settings.setTajweedCustomColor(nil, forKey: colorKey) }
        } label: {
            Image(systemName: "arrow.counterclockwise")
                .font(.subheadline.weight(.semibold))
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(settings.accentColor.color)
        .accessibilityLabel("Reset the color for \(ruleName)")
    }
}

// MARK: - Rule examples

/// A rule's example (Abu, 2026-11-01: "for all qiraat including hafs give an example in more detail
/// using Arabic font and everything"): one ayah in the reader's Quran face, the rule's letters in its
/// color and every other letter plain, under the ayah's reference. A riwayah rule takes the earliest
/// short ayah its print colors with it (`QiraahTajweedStore.exampleAyah`).
struct TajweedRuleExample: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    /// "Al-Fatihah 1:2".
    let reference: String
    let text: String
    let styled: AttributedString?
    let fontName: String
    var size: CGFloat = 26

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Example: \(reference)")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Color.secondaryOnGlass)

            HighlightedSnippet(
                source: text,
                term: "",
                font: Font.arabic(fontName, size: size),
                accent: Settings.shared.accentColor.color,
                fg: .primary,
                preStyledSource: styled,
                lineLimit: nil
            )
            .arabicFontDesign(custom: fontName != Settings.systemArabicFontName)
            .multilineTextAlignment(.trailing)
            .frame(maxWidth: .infinity, alignment: .trailing)
            // Arabic keeps the right edge: in the Arabic interface `.trailing` is the left.
            .environment(\.layoutDirection, .leftToRight)
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Builds the legend's example blocks; both legends (Hafs and a riwayah's) call it.
enum TajweedLegendExamples {
    /// The surah's name and the reference, "Al-Fatihah 1:2".
    static func reference(surah: Int, ayah: Int) -> String {
        let name = QuranData.shared.surah(surah)?.displayName ?? "\(surah)"
        return "\(name) \(surah):\(ayah)".localizedDigits
    }

    /// A short Hafs example (`TajweedPhraseExample`): its few words painted as the reader paints them.
    static func phrase(_ example: TajweedPhraseExample) -> AttributedString? {
        guard let ayah = QuranData.shared.ayah(surah: example.surah, ayah: example.ayah) else { return nil }
        let text = ayah.rawArabicText(surahId: example.surah, qiraahOverride: Settings.Riwayah.hafsTag)
        guard !text.isEmpty else { return nil }
        return TajweedStore.legendExamples.phraseText(surah: example.surah, ayah: example.ayah, text: text,
                                                      first: example.first, last: example.last,
                                                      categories: example.paints)
    }

    /// The riwayah rule's example: its own text, only this rule colored (every other rule of the
    /// print hidden for the paint).
    static func riwayah(_ entry: QiraahTajweedStore.LegendEntry, tag: String) -> TajweedRuleExample? {
        let store = QiraahTajweedStore.shared
        guard let example = store.exampleAyah(tag: tag, ruleKey: entry.key) else { return nil }
        let hidden = Set(store.legend(for: tag).map(\.key)).subtracting([entry.key])
        let styled = store.attributedText(tag: tag, surah: example.surah, ayah: example.ayah,
                                          displayText: example.text, hiddenRules: hidden)
        return TajweedRuleExample(
            reference: reference(surah: example.surah, ayah: example.ayah),
            text: example.text,
            styled: styled,
            fontName: Settings.shared.quranArabicFontName(for: tag)
        )
    }

    /// The one word of that example the rule colors, for the rule's plate. The word, not the ayah: it is
    /// the first the rule paints, whichever of its letters wear the color.
    static func riwayahWord(_ entry: QiraahTajweedStore.LegendEntry, tag: String) -> AttributedString? {
        riwayah(entry, tag: tag)?.styled.flatMap(firstPaintedWord)
    }

    private static func firstPaintedWord(_ styled: AttributedString) -> AttributedString? {
        guard let painted = try? NSAttributedString(styled, including: \.uiKit) else { return nil }
        let words = WordTokens.ranges(in: painted.string)
        var word: NSRange?
        painted.enumerateAttribute(.foregroundColor, in: NSRange(location: 0, length: painted.length)) { value, range, stop in
            guard let color = value as? UIColor, color != .label,
                  let hit = words.first(where: { NSIntersectionRange($0, range).length > 0 }) else { return }
            word = hit
            stop.pointee = true
        }
        return word.flatMap { try? AttributedString(painted.attributedSubstring(from: $0), including: \.uiKit) }
    }

    /// A word of a riwayah's print in a rule's color, with where it stands.
    struct RiwayahWord: Identifiable {
        let id: String
        let reference: String
        let word: AttributedString
    }

    private static let wordPlacesLock = NSLock()
    private static var wordPlaces: [String: [QiraahTajweedStore.ExampleAyah]] = [:]

    /// Up to three more words the rule colors, each another word from another surah, the short surahs at
    /// the end of the Quran first (Abu, 2026-12-22: "give multiple examples by the way especially of
    /// different types"). The places are found once; the words are painted as asked, so they follow a color
    /// the reader picks.
    static func riwayahWords(_ entry: QiraahTajweedStore.LegendEntry, tag: String) -> [RiwayahWord] {
        let store = QiraahTajweedStore.shared
        guard let shown = store.exampleAyah(tag: tag, ruleKey: entry.key), let pack = store.pack(for: tag) else { return [] }
        let hidden = Set(store.legend(for: tag).map(\.key)).subtracting([entry.key])
        func word(_ place: QiraahTajweedStore.ExampleAyah) -> AttributedString? {
            store.attributedText(tag: tag, surah: place.surah, ayah: place.ayah, displayText: place.text, hiddenRules: hidden)
                .flatMap(firstPaintedWord)
        }
        func result(_ places: [QiraahTajweedStore.ExampleAyah]) -> [RiwayahWord] {
            places.compactMap { place in
                word(place).map { RiwayahWord(id: "\(place.surah):\(place.ayah)", reference: reference(surah: place.surah, ayah: place.ayah), word: $0) }
            }
        }
        let canonical = Settings.Riwayah.canonicalTag(tag)
        let key = "\(canonical)|\(entry.key)"
        wordPlacesLock.lock()
        let known = wordPlaces[key]
        wordPlacesLock.unlock()
        if let known { return result(known) }

        /// The letters alone: the same word with another vowel or a pause sign is not another example.
        func letters(_ word: AttributedString) -> String {
            String(String.UnicodeScalarView(String(word.characters).unicodeScalars.filter { (0x0621...0x064A).contains($0.value) || $0.value == 0x0671 }))
        }
        var seen = Set([word(shown)].compactMap { $0 }.map(letters))
        var places: [QiraahTajweedStore.ExampleAyah] = []
        for surah in pack.rules.keys.sorted(by: >) where surah != shown.surah {
            guard let ayahs = pack.rules[surah] else { continue }
            for number in ayahs.keys.sorted() {
                guard ayahs[number]?.values.contains(where: { $0.contains { $0.letter == entry.letter } }) == true,
                      let ayah = QuranData.shared.ayah(surah: surah, ayah: number), ayah.existsInQiraah(canonical, surahID: surah) else { continue }
                let place = QiraahTajweedStore.ExampleAyah(surah: surah, ayah: number, text: ayah.textArabic(for: canonical, surahID: surah))
                guard let found = word(place), seen.insert(letters(found)).inserted else { continue }
                places.append(place)
                break
            }
            if places.count == 3 { break }
        }
        wordPlacesLock.lock()
        wordPlaces[key] = places
        wordPlacesLock.unlock()
        return result(places)
    }

    /// Paints every example of the legend on screen off the main thread, so a card or a row opens
    /// with its example ready instead of running the engine in its body. Hafs when `tag` is nil.
    static func prewarm(tag: String?) {
        Task.detached(priority: .utility) {
            if let tag {
                for entry in QiraahTajweedStore.shared.legend(for: tag) {
                    _ = riwayah(entry, tag: tag)
                    _ = riwayahWords(entry, tag: tag)
                }
                _ = QiraahTajweedStore.shared.ruleWordCounts(for: tag)
            } else {
                for rule in LegendRuleSection.hafs.flatMap(\.rules) {
                    for example in rule.allExamples { _ = phrase(example) }
                }
            }
        }
    }

    /// "1,544 words": how many words of the riwayah's text the print colors with the rule.
    static func countLabel(_ count: Int?) -> String? {
        guard let count else { return nil }
        return String(localized: "\(count) words").localizedDigits
    }
}

// MARK: - Stop signs

/// The legends' toolbar switch between the one-screen tiles and the full page: the book on the
/// tiles (open everything), the grid on the full page (back to the tiles). The tajweed and the Signs
/// pages share it, so the two read as one legend.
struct LegendModeButton: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let showsDetailed: Bool
    let action: () -> Void

    init(showsDetailed: Bool, action: @escaping () -> Void) {
        self.showsDetailed = showsDetailed
        self.action = action
    }

    /// The button over the page's own switch: each page drops its open card and whatever only the
    /// other form shows when the value changes, so the sheet that hosts a page can flip it too.
    init(showsDetailed: Bool, toggle: Binding<Bool>) {
        self.init(showsDetailed: showsDetailed) {
            // Not animated here: the page fades itself (`LegendPages`), and an animation from outside would slide
            // whatever else moves with the value.
            toggle.wrappedValue.toggle()
        }
    }

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            Image(systemName: showsDetailed ? "square.grid.2x2" : "text.book.closed")
                .font(.body.weight(.semibold))
        }
        .tint(Settings.shared.accentColor.color)
        .accessibilityLabel(showsDetailed ? "Compact Legend" : "Detailed Legend")
    }
}

extension StopSignInfo {
    /// The example's words out of the app's Hafs text, whatever riwayah is being read, with the sign
    /// that text does not carry added where the example asks (`Example.addsMark`, `endsWithNumber`);
    /// nil without an example or before the Quran has loaded.
    var examplePhrase: String? { example.flatMap(phrase) }

    /// The words of one of its places.
    func phrase(_ place: Example) -> String? {
        guard let ayah = QuranData.shared.ayah(surah: place.surah, ayah: place.ayah) else { return nil }
        let tokens = WordTokens.tokens(in: ayah.rawArabicText(surahId: place.surah, qiraahOverride: Settings.Riwayah.hafsTag))
        guard tokens.indices.contains(place.words.lowerBound), tokens.indices.contains(place.words.upperBound) else { return nil }
        var words = Array(tokens[place.words])
        if let added = place.addsMark, place.words.contains(added.word), let scalar = Unicode.Scalar(added.scalar) {
            words[added.word - place.words.lowerBound].unicodeScalars.append(scalar)
        }
        if place.endsWithNumber { words.append(AyahNumberGlue.number(place.ayah)) }
        return words.joined(separator: " ")
    }
}

/// The reader Legend's Signs page (Abu, 2026-11-01: "add a third tajweed legend, stopping signs"): the
/// mushaf's stop and pause signs, built from the same pieces as the Tajweed and Themes pages
/// (LegendKit.swift): ten tiles on one screen, each opening a card with what the sign asks, how many times the mushaf
/// prints it and a place it does, and on the full page a row each, with all the sign asks. The signs are
/// printed in every riwayah's text, so unlike the two color codes this page is never "off".
struct QuranStopSignsLegendView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    /// A row to a sign instead of the tiles. Every open starts on the tiles, as the tajweed page does.
    @State private var showsDetailed = false
    /// The reader's legend sheet holds the switch and draws its button (see `TajweedLegendView.init`).
    private let hostedDetailed: Binding<Bool>?
    /// The tile whose card is up, by sign key.
    @State private var inspectedSign: String?

    init(detailed: Binding<Bool>? = nil) {
        hostedDetailed = detailed
    }

    private var detailedBinding: Binding<Bool> { hostedDetailed ?? $showsDetailed }
    private var isDetailed: Bool { detailedBinding.wrappedValue }

    private var accent: Color { settings.accentColor.color }

    var body: some View {
        LegendPages(showsFull: isDetailed) {
            page(full: false)
        } full: {
            page(full: true)
        }
        .sheetNowPlayingBar()
        .accentWashedBackground()
        .navigationTitle("Signs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // In the reader's legend sheet the sheet draws the switch, the same on its three pages.
            if hostedDetailed == nil {
                ToolbarItem(placement: .primaryAction) {
                    LegendModeButton(showsDetailed: isDetailed, toggle: detailedBinding)
                }
            }
        }
        .onChange(of: isDetailed) { _ in inspectedSign = nil }
        #if DEBUG
        // "-signsInspect <sign key>" opens that tile's card; "-signsDetailed" starts on the detailed
        // page. Headless screenshots only.
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-signsDetailed") { detailedBinding.wrappedValue = true }
            if let index = args.firstIndex(of: "-signsInspect"), args.indices.contains(index + 1) {
                let key = args[index + 1]
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { inspectedSign = key }
            }
        }
        #endif
    }

    private func page(full: Bool) -> some View {
        LegendPageBody(compact: !full) {
            lead(full: full)
            ForEach(StopSignSection.all) { section in
                LegendHeading(title: section.title, tight: !full)
                if full {
                    ForEach(section.signs) { StopSignTile(sign: $0, inspected: $inspectedSign, accent: accent, wide: true) }
                } else {
                    LegendTileRows(items: section.signs, name: \.title) { StopSignTile(sign: $0, inspected: $inspectedSign, accent: accent) }
                }
            }
        }
    }

    /// What to do here, and the door to the waqf lesson where the Tajweed page has its switch.
    private func lead(full: Bool) -> some View {
        LegendLead(title: String(localized: "Stop Signs"),
                   caption: full
                       ? String(localized: "The small signs over the words say where a reciter may stop, must stop, or must read on.")
                       : String(localized: "Tap a sign to see what it asks")) {
            NavigationLink {
                LazyDestination { TajweedWaqfView() }
            } label: {
                HStack(spacing: 3) {
                    Text("Learn")
                        .lineLimit(1)
                    Image(systemName: "chevron.forward")
                        .font(.caption2.weight(.bold))
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(accent.opacity(0.14)))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Learn About Waqf")
        }
    }
}

// MARK: - The signs, drawn one way everywhere

/// The signs in the Legend's two groups: whether to stop, then the pause and the marks that are not
/// stops (`StopSignInfo.all`'s order). The reader Legend's Signs page and every other grid of the
/// signs (`QuranSignsGrid`) draw these.
struct StopSignSection: Identifiable {
    let id: String
    let title: String
    let signs: [StopSignInfo]

    static let all: [StopSignSection] = [
        StopSignSection(id: "stop", title: String(localized: "Stop or Read On"), signs: Array(StopSignInfo.all.prefix(6))),
        StopSignSection(id: "marks", title: String(localized: "Pauses and Other Marks"), signs: Array(StopSignInfo.all.dropFirst(6))),
    ]
}

/// The sign in the Quran's own face (SF draws قلى as a word, not the mushaf's ligature), in the
/// accent. At its own size whatever frame it is centered in: the Quran face's line is nearly twice
/// its letters' height, so a sign fitted into a plate or a badge would shrink to make room for air.
/// A fixed size, since the plate and the badge it sits on are sized by the layout, not by the text size.
struct StopSignGlyph: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let sign: StopSignInfo
    let size: CGFloat
    let fallback: Font
    let accent: Color

    /// The Quran face draws these well under the letters' size (they sit over and between words), so
    /// beside ج and صلى they read as specks without a lift.
    private static let scale: [String: CGFloat] = ["mandatory": 1.35, "stopAtOne": 1.3, "ayahEnd": 1.15, "sujood": 1.9, "hizb": 1.9]

    var body: some View {
        let settings = Settings.shared
        let quranFace = settings.quranDisplayUsesCustomArabicFace
        let fontName = settings.quranDisplayFontName
        let scaled = size * (Self.scale[sign.key] ?? 1)
        Text(sign.symbol)
            .font(quranFace ? Font.custom(fontName, fixedSize: scaled) : fallback)
            .arabicFontDesign(custom: quranFace)
            .foregroundStyle(accent)
            .lineLimit(1)
            .fixedSize()
            .offset(y: quranFace ? Self.inkLift(sign.symbol, fontName: fontName) * scaled : 0)
            // The title says it; VoiceOver would spell the glyph's letters.
            .accessibilityHidden(true)
    }

    private static var inkLifts: [String: CGFloat] = [:]

    /// How far to move a line of `text` so its INK sits in the middle of its frame, per point of font
    /// size (down is positive). A centered Text centers its line box, and in the Quran face the ink
    /// is nowhere near the middle of that: ج and قلى hang off the baseline and touched the bottom of
    /// their plate while لا floated in the middle of its own.
    private static func inkLift(_ text: String, fontName: String) -> CGFloat {
        let key = fontName + "|" + text
        if let known = inkLifts[key] { return known }
        var lift: CGFloat = 0
        let reference: CGFloat = 100
        if let font = UIFont(name: fontName, size: reference) {
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
            let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
            if !ink.isNull, ink.height > 0 {
                // Both measured up from the baseline: the middle of the ink, the middle of the line box.
                lift = (ink.midY - (font.ascender + font.descender) / 2) / reference
            }
        }
        inkLifts[key] = lift
        return lift
    }
}

extension StopSignInfo {
    /// "511 times", or that this text does not print it.
    var countLabel: String {
        guard count > 0 else { return String(localized: "Not in this print") }
        return String(localized: "\(count) times").localizedDigits
    }

    /// "511×" on its tile, and "0×" where this text does not print it: no number at all read as a count left
    /// out, and its card says why it is zero (`absence`).
    var countPill: LegendPill? {
        LegendPill(text: "\(count.formatted())×".localizedDigits, spoken: countLabel)
    }

    /// The words of its first example that show the sign, for its tile: the word that carries it, or the two of a
    /// pair, with the word beside it where the sign stands alone (۞, the ring) or that word is only a letter or
    /// two. `wide`: up to two words after it as well, so what the sign asks can be seen.
    func tileWords(wide: Bool) -> String? {
        guard let phrase = examplePhrase else { return nil }
        let words = WordTokens.tokens(in: phrase)
        let carriers = words.indices.filter { index in words[index].unicodeScalars.contains { marks.contains($0.value) } }
        guard var first = carriers.first, var last = carriers.last else { return nil }
        let letters = (first ... last).reduce(0) { count, index in
            count + words[index].unicodeScalars.filter { (0x0621 ... 0x064A).contains($0.value) || $0.value == 0x0671 }.count
        }
        if letters == 0 {
            if first > 0 { first -= 1 } else if last + 1 < words.count { last += 1 }
        } else if letters < 3, last + 1 < words.count {
            last += 1
        }
        if wide {
            while last - first < 2, last + 1 < words.count { last += 1 }
            if last == first, first > 0 { first -= 1 }
        }
        return words[first ... last].joined(separator: " ")
    }

    /// `words` with each that carries the sign in the accent. The whole word, not the sign alone: a mark draws
    /// in its letter's color (a lone accent ۛ came out white), and the word is the place the reciter stops or
    /// reads on. In the UIKit scope over a label-colored base, as the tajweed painter writes its colors.
    func painted(_ words: String, accent: Color) -> AttributedString {
        let painted = NSMutableAttributedString(string: words, attributes: [.foregroundColor: UIColor.label])
        let units = words as NSString
        let accentColor = UIColor(accent)
        for range in WordTokens.ranges(in: words) {
            let carriesSign = (range.location ..< NSMaxRange(range)).contains { marks.contains(UInt32(units.character(at: $0))) }
            if carriesSign { painted.addAttribute(.foregroundColor, value: accentColor, range: range) }
        }
        return (try? AttributedString(painted, including: \.uiKit)) ?? AttributedString(words)
    }
}

/// A sign's tile, in two halves (Abu, 2026-12-23: "for stop sign maybe divide it into 2: half of it is just big
/// sign the other half is the example"): the sign, large, and the word of the Quran it stands on; under them its
/// name, what it asks and how many times the mushaf prints it. A tap opens its card. The reader Legend's Signs
/// page and every other grid of the signs use this one tile (Abu, 2026-11-30: "Make Quran signs in Arabic
/// alphabet look like stop signs in Quran the exact same").
struct StopSignTile: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let sign: StopSignInfo
    /// The key of the sign whose card is up, shared by the grid so only one is ever open.
    @Binding var inspected: String?
    let accent: Color
    /// A row of its own on the full page: more of the ayah, and all the sign asks.
    var wide = false
    /// How much larger the reader's text is: the word grows with it, so its half does too.
    @ScaledMetric(relativeTo: .body) private var growth: CGFloat = 1
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        LegendCardTile(id: wide ? "full.\(sign.key)" : sign.key, inspected: $inspected, hint: String(localized: "Shows what the sign means")) {
            StopSignDetail(sign: sign, accent: accent)
        } tile: {
            LegendWordTile(title: sign.title, caption: wide ? sign.meaning : sign.gist, pill: sign.countPill, wash: accent) {
                HStack(spacing: 0) {
                    StopSignGlyph(sign: sign, size: (wide ? 44 : 34) * LegendMetrics.markGrowth(typeSize), fallback: .title.weight(.semibold), accent: accent)
                        .frame(maxWidth: .infinity)
                    Rectangle()
                        .fill(Color.primary.opacity(0.14))
                        .frame(width: 1, height: (wide ? 50 : 38) * growth)
                    Group {
                        if let words = sign.tileWords(wide: wide) {
                            LegendQuranWord(styled: sign.painted(words, accent: accent),
                                            fontName: Settings.shared.quranArabicFontName(for: nil), size: wide ? 30 : 26)
                        }
                    }
                    .padding(.leading, 6)
                    .frame(maxWidth: .infinity)
                }
                // Every sign's half as tall as every other's: some are drawn at twice the size, and their line of
                // type with them.
                .frame(height: (wide ? 66 : 52) * growth)
            }
        }
    }
}

/// The sign's names, what it asks, and a place the Hafs mushaf prints it; the other places behind Show More.
struct StopSignDetail: View {
    @Environment(\.legendCard) private var card
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let sign: StopSignInfo
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // In Arabic and Urdu the title already is the Arabic term.
            LegendCardHeader(title: sign.title,
                             arabic: AppLanguage.isArabicScript ? nil : sign.arabicName,
                             subtitle: AppLanguage.isArabicScript ? nil : sign.transliteration,
                             counts: [sign.countLabel]) {
                StopSignGlyph(sign: sign, size: 40, fallback: .title.weight(.semibold), accent: accent)
            }

            QuotedArabicText(sign.meaning, .subheadline)
                .fixedSize(horizontal: false, vertical: true)

            if let absence = sign.absence {
                QuotedArabicText(absence, .footnote)
                    .foregroundStyle(Color.secondaryOnGlass)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let first = sign.examples.first {
                Divider()
                example(first)
            }

            if let card, sign.examples.count > 1 || sign.also != nil {
                if card.showsMore.wrappedValue {
                    ForEach(sign.examples.dropFirst()) { place in
                        Divider()
                        example(place)
                    }
                    if let also = sign.also {
                        Divider()
                        QuotedArabicText(also, .footnote)
                            .foregroundStyle(Color.secondaryOnGlass)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !sign.places.isEmpty { places }
                }
                Divider()
                LegendMoreButton(isOpen: card.showsMore)
            }
        }
    }

    /// Every place it stands, for a sign the mushaf prints fewer than five times (Abu, 2026-12-21: "if its
    /// less than 5 times mention all times explicitly").
    private var places: some View {
        let list = sign.places.map { TajweedLegendExamples.reference(surah: $0.surah, ayah: $0.ayah) }
        return VStack(alignment: .leading, spacing: 2) {
            Text("Every place it comes")
                .font(.footnote.weight(.semibold))
            Text(ListFormatter.localizedString(byJoining: list))
                .font(.footnote)
                .foregroundStyle(Color.secondaryOnGlass)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    /// The words in the Hafs face, each word carrying the sign in the accent, over where they stand and why.
    @ViewBuilder
    private func example(_ place: StopSignInfo.Example) -> some View {
        if let phrase = sign.phrase(place) {
            VStack(alignment: .leading, spacing: 6) {
                LegendCardWord(styled: sign.painted(phrase, accent: accent), fontName: Settings.shared.quranArabicFontName(for: nil),
                               reference: TajweedLegendExamples.reference(surah: place.surah, ayah: place.ayah),
                               size: LegendMetrics.tileWord, lines: nil)
                if let note = place.note {
                    QuotedArabicText(note, .footnote)
                        .foregroundStyle(Color.secondaryOnGlass)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

/// The signs as the reader Legend's Signs page draws them, for a page of its own kind (a List row, a
/// guide's column): the same two groups, the same tiles, the same cards. Taps open one card at a time.
struct QuranSignsGrid: View {
    let accent: Color

    @State private var inspected: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(StopSignSection.all) { section in
                LegendHeading(title: section.title)
                LegendTileRows(items: section.signs, name: \.title) { StopSignTile(sign: $0, inspected: $inspected, accent: accent) }
            }
        }
        .padding(.vertical, 4)
        #if DEBUG
        // "-signsInspect <sign key>" opens that tile's card here too, as on the Legend's page.
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            if let index = args.firstIndex(of: "-signsInspect"), args.indices.contains(index + 1) {
                let key = args[index + 1]
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { inspected = key }
            }
        }
        #endif
    }
}

/// The door from a grid of the signs to the waqf lesson, the Legend's "Learn": a row of its own, so in
/// a List it never shares a row with the tiles' buttons (one link per row).
struct QuranSignsLearnLink: View {
    let accent: Color

    var body: some View {
        NavigationLink {
            LazyDestination { TajweedWaqfView() }
        } label: {
            Label("Learn About Waqf", systemImage: "text.book.closed")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(accent)
        }
    }
}

// MARK: - A rule's letters, letter groups and kinds

/// The letters a rule is about, on one line in the reader's Quran face beside what they are to the rule
/// (Abu, 2026-12-09: "for tajweed legend even the short one have it where when I tap on it it mentions
/// the letters that are affected"), or under it where they do not fit. Right to left, the way they are read,
/// each a text of its own so no bidi pass reorders them.
struct TajweedRuleLetterChips: View {
    @Environment(\.appearance) private var appearance
    let caption: String
    let letters: [String]
    let color: Color

    var body: some View {
        BesideOrBelow(spacing: 14, lineSpacing: 2) {
            Text(caption)
                .font(.footnote)
                .foregroundStyle(Color.secondaryOnGlass)
        } value: {
            WrappingHStack(spacing: 9, lineSpacing: 0, alignment: .leading) {
                ForEach(letters, id: \.self) { letter in
                    Text(letter)
                        .font(Font.arabic(LegendLetters.face(appearance), size: 24))
                        .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                        .foregroundStyle(color)
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
        }
        .accessibilityElement(children: .combine)
    }
}

/// The letter groups behind a rule, as pills; a tapped pill opens what the group is right under the
/// pills (Abu, 2026-12-09: "mention what makes the rule happen like if yarmaloon and whatnot and if I tap
/// on it it explains it"): its phrase, what its letters share, and the letters. Inline rather than in a
/// popover, so it works inside the legend's own popover card as well as on the word card.
struct LetterFamilyPills: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.legendCard) private var card
    let ids: [String]
    var tint: Color? = nil
    @State private var openHere: String?

    /// The group that is open: the card's own memory of it where there is a card.
    private var open: Binding<String?> { card?.family ?? $openHere }

    var body: some View {
        let families = ids.compactMap(LetterTraits.family(id:))
        if !families.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                WrappingHStack(spacing: 6, lineSpacing: 6) {
                    ForEach(families) { family in
                        pill(family)
                    }
                }
                if let family = families.first(where: { $0.id == open.wrappedValue }) {
                    LetterFamilyExplainer(family: family, tint: family.legendColor ?? tint ?? appearance.accent, boxed: card == nil)
                        .transition(.opacity)
                }
            }
        }
    }

    private func pill(_ family: LetterFamily) -> some View {
        let color = LegendInk.legible(family.legendColor ?? tint ?? appearance.accent)
        let isOpen = open.wrappedValue == family.id
        return Button {
            Settings.shared.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.2)) { open.wrappedValue = isOpen ? nil : family.id }
        } label: {
            HStack(spacing: 5) {
                Text(family.displayName)
                    .font(.caption.weight(.semibold))
                if let mnemonic = family.mnemonic, !mnemonic.contains("\n") {
                    Text(mnemonic)
                        .font(appearance.islamArabicFont(base: 15, relativeTo: .caption))
                        .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                }
                Image(systemName: isOpen ? "chevron.up" : "info.circle")
                    .font(.caption2.weight(.semibold))
            }
            .lineLimit(1)
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(color.opacity(isOpen ? 0.2 : 0.11)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityHint(isOpen ? Text("Hides what this letter group is") : Text("Explains this letter group"))
    }
}

/// One letter group explained in a few lines: its names, the phrase that holds its letters, what they
/// share, and the letters themselves. In a box of its own on a page of other things, plain on a Legend card.
struct LetterFamilyExplainer: View {
    @Environment(\.appearance) private var appearance
    let family: LetterFamily
    let tint: Color
    var boxed = true

    var body: some View {
        let ink = LegendInk.legible(tint)
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(family.title)
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 0)
                Text(family.arabic)
                    .font(appearance.islamArabicFont(base: 17, relativeTo: .subheadline))
                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                    .foregroundStyle(Color.secondaryOnGlass)
            }
            if let mnemonic = family.mnemonic {
                Text(mnemonic)
                    .font(appearance.islamArabicFont(base: 24, relativeTo: .title3))
                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                    .foregroundStyle(ink)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .fixedSize(horizontal: false, vertical: true)
                if let note = family.mnemonicNote {
                    QuotedArabicText(note, .caption)
                        .foregroundStyle(Color.secondaryOnGlass)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            QuotedArabicText(family.summary, .footnote)
                .fixedSize(horizontal: false, vertical: true)
            if let first = family.detail.first {
                QuotedArabicText(first, .caption)
                    .foregroundStyle(Color.secondaryOnGlass)
                    .fixedSize(horizontal: false, vertical: true)
            }
            TajweedRuleLetterChips(caption: String(localized: "The letters"), letters: family.letters, color: ink)
        }
        .padding(boxed ? 12 : 0)
        .background {
            if boxed {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(tint.opacity(0.07))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(tint.opacity(0.2), lineWidth: 1))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// One of a rule's kinds: its name over where its word stands, and the word (Abu, 2026-12-09: "for idghaam
/// bighunnah show one with nuun and one with meem ... break down the different names"). `showsMore`: what sets it
/// apart and its other examples as well.
struct TajweedRuleKindRow: View {
    @Environment(\.appearance) private var appearance
    let kind: TajweedRuleKind
    let showsMore: Bool
    /// Its first word already stands at the top of the card, large: the row is its name and what sets it apart.
    var leadsCard = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !leadsCard, let lead = kind.examples.first, let styled = TajweedLegendExamples.phrase(lead) {
                LegendExampleRow(type: kind.name, reference: TajweedLegendExamples.reference(surah: lead.surah, ayah: lead.ayah),
                                 styled: styled, fontName: appearance.quranDisplayFace)
            } else {
                Text(kind.name)
                    .font(.subheadline.weight(.semibold))
            }
            if showsMore {
                if !kind.arabic.isEmpty {
                    Text(kind.arabic)
                        .arabicName(.footnote)
                        .foregroundStyle(Color.secondaryOnGlass)
                }
                QuotedArabicText(kind.detail, .footnote)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(kind.examples.dropFirst()) { TajweedPhraseExampleRow(example: $0) }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// One short Hafs example, painted with its rule's colors.
struct TajweedPhraseExampleRow: View {
    @Environment(\.appearance) private var appearance
    let example: TajweedPhraseExample

    var body: some View {
        if let styled = TajweedLegendExamples.phrase(example) {
            LegendExampleRow(type: example.type,
                             reference: TajweedLegendExamples.reference(surah: example.surah, ayah: example.ayah),
                             styled: styled, fontName: appearance.quranDisplayFace)
        }
    }
}

#endif
