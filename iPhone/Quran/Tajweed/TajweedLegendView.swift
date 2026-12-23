#if os(iOS)
import SwiftUI
import CoreText

struct TajweedLegendView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.presentationMode) private var presentationMode

    var showsDismissButton = true
    private let opensAt: String?

    /// The riwayah whose legend is being PREVIEWED, independent of what is being read (user rule: with
    /// qiraah details on, the legend can show any riwayah's tajweed). nil = follow the displayed riwayah.
    @State private var previewTag: String?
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
    /// The detailed page (every rule's card open, its color, the riwayat) instead of the tiles. Every
    /// open starts on the tiles; the toolbar button switches (Abu, 2026-11-17: "a toolbar button that
    /// allows us to change between detailed and compact").
    @State private var showsFullLegend = false
    /// The reader's legend sheet holds the switch itself and draws its button (`detailed`): its bar
    /// then stays the same on every page of its picker, and this page adds nothing to it.
    private let hostedDetailed: Binding<Bool>?
    /// The tile whose card is up (its popover), by its id.
    @State private var inspectedRule: String?
    /// The rule picked in a tile's card, brought to the top once the detailed page is up.
    @State private var pendingRule: String?
    /// The detailed page is on its way to a rule or a heading (`jump`).
    @State private var isLanding = false

    /// `opensFullLegend`: a door that leads to something only the full page has (Customize Tajweed
    /// Colors: the color pickers sit on the full page's rule cards) opens there instead of on the basic list.
    /// `detailed`: the host owns the Compact / Detailed switch and its toolbar button.
    /// `opensAt`: the Hafs rule (`LegendRule.id`) the detailed page opens at, for a door out of that rule's card.
    init(showsDismissButton: Bool = true, opensFullLegend: Bool = false, opensAt: String? = nil,
         detailed: Binding<Bool>? = nil) {
        self.showsDismissButton = showsDismissButton
        self.opensAt = opensAt
        self.hostedDetailed = detailed
        _showsFullLegend = State(initialValue: opensFullLegend || opensAt != nil)
    }

    private var detailedBinding: Binding<Bool> { hostedDetailed ?? $showsFullLegend }
    private var isDetailed: Bool { detailedBinding.wrappedValue }

    /// Every riwayah that ships a print-derived color pack - a cheap static check (`fileName`, no pack
    /// load), so building the picker menu never parses 19 packs.
    nonisolated private static let packOptions: [Settings.Riwayah.Option] = Settings.Riwayah.allOptions.filter {
        QiraahTajweedStore.fileName(for: $0.tag) != nil
    }

    /// The legend the page leads with: the previewed riwayah when one is picked (nil = the Hafs guide),
    /// else whatever is actually displayed.
    private var effectiveLegendTag: String? {
        // The compact page explains what is being read, never a previewed riwayah.
        guard isDetailed, let previewTag else { return currentRiwayahLegendTag }
        let canonical = Settings.Riwayah.canonicalTag(previewTag)
        return canonical == Settings.Riwayah.canonicalTag(Settings.Riwayah.hafsTag) ? nil : previewTag
    }

    private func optionLabel(forTag tag: String) -> String {
        let canonical = Settings.Riwayah.canonicalTag(tag)
        return Settings.Riwayah.allOptions
            .first { Settings.Riwayah.canonicalTag($0.tag) == canonical }?
            .displayLabel() ?? tag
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

    /// Show All / Hide All over a page's rules, Hafs's or a riwayah's own.
    private func visibilityButtons(_ setAll: @escaping (Bool) -> Void) -> some View {
        HStack(spacing: 10) {
            visibilityButton(title: String(localized: "Show All"), systemImage: "eye.fill") { setAll(true) }
            visibilityButton(title: String(localized: "Hide All"), systemImage: "eye.slash.fill") { setAll(false) }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func visibilityButton(title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button {
            settings.hapticFeedback()
            withAnimation { action() }
        } label: {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(settings.accentColor.color)
        .conditionalGlassEffect(rectangle: true)
    }

    /// Whose legend is on the page: Currently Reading, Hafs, then one submenu per qiraah.
    private var previewMenu: some View {
        Menu {
            Button {
                settings.hapticFeedback()
                withAnimation { previewTag = nil }
            } label: {
                Label("Currently Reading", systemImage: previewTag == nil ? "checkmark" : "book")
            }

            Divider()

            Button {
                settings.hapticFeedback()
                withAnimation { previewTag = Settings.Riwayah.hafsTag }
            } label: {
                selectionLabel(Settings.Riwayah.option(for: Settings.Riwayah.hafsTag).displayLabel(), tag: Settings.Riwayah.hafsTag)
            }

            // The same nested grammar as the riwayah picker everywhere else: one submenu
            // per qiraah, each opening its two riwayat - not a flat list of all twenty. The
            // six beta qiraat sit behind one Beta Riwayat door (2026-10-21): twelve rows were
            // the legend's longest menu.
            let groups = Settings.Riwayah.groups
            ForEach(groups.filter { !$0.isBeta }) { group in
                teacherMenu(group)
            }

            let beta = groups.filter(\.isBeta)
            if !beta.isEmpty {
                Menu {
                    ForEach(beta) { group in
                        teacherMenu(group)
                    }
                } label: {
                    Label("Beta Riwayat", systemImage: "testtube.2")
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text(previewTag.map { optionLabel(forTag: $0) }
                     ?? String(localized: "\(optionLabel(forTag: currentRiwayahLegendTag ?? Settings.Riwayah.hafsTag)) (reading)"))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.semibold))
            }
            .foregroundStyle(settings.accentColor.color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .conditionalGlassEffect()
        }
        .fixedMenuOrder()
    }

    /// The riwayah preview row: a menu naming whose legend is on the page, plus the compare toggle.
    /// Previewing never changes the reading riwayah - it only swaps which color code is explained below.
    private var riwayahPreviewCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            // The menu drops under "Showing" when the two miss one line, rather than a long riwayah
            // shrinking (Abu, 2026-12-10: "it's chopped").
            BesideOrBelow(spacing: 24, lineSpacing: 8) {
                Text("Showing")
                    .font(.subheadline.weight(.semibold))
            } value: {
                previewMenu
            }

            Text("Preview any riwayah's tajweed color code here without changing what you are reading.")
                .font(.caption)
                .foregroundStyle(.secondary)

            Button {
                settings.hapticFeedback()
                withAnimation { compareAll.toggle() }
            } label: {
                // The contentShape must sit INSIDE the label: with `.plain`, a shape applied outside
                // the Button never widened the hit area, so only the words themselves took the tap.
                Label(compareAll ? "Show Full Legend" : "Compare All Riwayat",
                      systemImage: compareAll ? "rectangle.stack.fill" : "rectangle.stack")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(settings.accentColor.color)
            .conditionalGlassEffect(rectangle: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentSurface(rectangle: true)
    }

    /// A menu row for one riwayah, checkmarked when it is the previewed one.
    /// One qiraah's submenu: its two riwayat, the teacher's name on the door.
    @ViewBuilder
    private func teacherMenu(_ group: Settings.Riwayah.Group) -> some View {
        Menu {
            ForEach(group.options, id: \.tag) { option in
                Button {
                    settings.hapticFeedback()
                    withAnimation { previewTag = option.tag }
                } label: {
                    selectionLabel(option.displayLabel(), tag: option.tag)
                }
            }
        } label: {
            Label(
                AppLanguage.isArabicScript ? group.teacherArabic : "\(group.teacher) - \(group.teacherArabic)",
                systemImage: group.options.contains(where: { option in
                    previewTag.map { tag in
                        Settings.Riwayah.canonicalTag(tag) == Settings.Riwayah.canonicalTag(option.tag)
                    } ?? false
                }) ? "checkmark" : "book.closed"
            )

            if let detail = Settings.Riwayah.teacherDetail(group.teacher) {
                Text(detail)
            }
        }
    }

    private func selectionLabel(_ title: String, tag: String) -> some View {
        let selected = previewTag.map {
            Settings.Riwayah.canonicalTag($0) == Settings.Riwayah.canonicalTag(tag)
        } ?? false
        return Label(title, systemImage: selected ? "checkmark" : "character.book.closed.fill.ar")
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
                            Text(verbatim: group.teacherArabic).arabicName(.caption, weight: .semibold)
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
            LoadingStateView("Indexing all riwayah legends…", symbol: "paintpalette", size: .page)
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
                            : "\(Settings.Riwayah.hafsLabel) - \(category.transliteration)",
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

    /// The way back to the canonical colors for the rules on the page, once one has been recolored.
    @ViewBuilder
    private func resetColorsButton(colorKeys: [String]) -> some View {
        // Read through Settings so the button appears and leaves with the stored string.
        let _ = settings.tajweedCustomColors
        let customized = colorKeys.filter { TajweedColorOverrides.shared.isCustomized($0) }
        if !customized.isEmpty {
            visibilityButton(title: String(localized: "Reset Colors"), systemImage: "arrow.counterclockwise") {
                settings.resetTajweedCustomColors(forKeys: customized)
            }
        }
    }

    /// Compare mode takes the page over: the button's whole point is to bring the comparison to
    /// the top, so while it's on nothing else renders (the always-on copy at the page's bottom is
    /// what you scroll past otherwise).
    private var compareOnlyMode: Bool { settings.showQiraahDetails && compareAll }

    /// The page header, so a riwayah tapped deep inside the comparison lands with its legend in view.
    private static let legendTopAnchorID = "tajweedLegendTop"

    var body: some View {
        legendPage
        // Pushed inside the Quran settings sheet as well as presented as one: its own bar either way.
        .sheetNowPlayingBar()
        .accentWashedBackground()
        // The examples of the legend on screen, painted ahead of the first card that opens.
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
        .onChange(of: isDetailed) { detailed in
            inspectedRule = nil
            if !detailed {
                previewTag = nil
                compareAll = false
            }
        }
    }

    // MARK: The page

    /// Both forms of the page, one column under the switch. The first is the key to the colors, one screen
    /// of small tiles (`LegendKeySection.hafs`; Abu, 2026-12-22: "I liked that short compact look we had
    /// before where we didn't need to scroll"). The detailed page is every rule a teacher names, the noon's
    /// first and the meem's after them (`LegendRuleSection.hafs`; Abu, 2026-12-21: "show all tajweed rules
    /// ... I want everything divide into nuun and meem"), its headings standing over it as chips.
    private var legendPage: some View {
        ScrollViewReader { scroll in
            VStack(spacing: 0) {
                if isDetailed, effectiveLegendTag == nil, !compareOnlyMode { sectionChips(scroll) }

                LegendPageBody(compact: !isDetailed) {
                    lead
                        .id(Self.legendTopAnchorID)

                    // With qiraah details on: preview ANY riwayah's color code from here, and a compare
                    // mode that lays every riwayah's rules out one after another (user rule), without
                    // changing what is actually being read.
                    if isDetailed, settings.showQiraahDetails { riwayahPreviewCard }

                    if compareOnlyMode {
                        compareAllSection(scroll: scroll)
                    } else {
                        // Reading (or previewing) a non-Hafs riwayah, the only legend that applies is its
                        // own printed color code: the Hafs rules would describe colors that are not on
                        // the page.
                        if let tag = effectiveLegendTag {
                            printedRules(tag: tag)
                        } else {
                            hafsRules
                        }

                        // The full riwayat comparison, ALWAYS at the very bottom with qiraah details on
                        // (user rule); Compare All Riwayat above brings it to the top.
                        if isDetailed, settings.showQiraahDetails {
                            compareAllSection(scroll: scroll)
                                .padding(.top, 16)
                        }
                    }
                }
                .opacity(isLanding ? 0 : 1)
            }
            .onAppear {
                // Once the page has laid out: a lazy stack has nothing to scroll to before.
                if let opensAt { DispatchQueue.main.async { jump(to: opensAt, scroll) } }
            }
            .onChange(of: pendingRule) { rule in
                guard let rule else { return }
                // Once the card has gone and the long page stands.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    jump(to: rule, scroll)
                    pendingRule = nil
                }
            }
            #if DEBUG
            // Headless screenshots only: "-legendDetailed" starts on the detailed page, "-legendInspect
            // <tile id>" opens that tile's card, "-legendScrollTo <rule or section id>" scrolls to it there.
            .onAppear {
                let args = ProcessInfo.processInfo.arguments
                func value(_ flag: String) -> String? {
                    args.firstIndex(of: flag).flatMap { args.indices.contains($0 + 1) ? args[$0 + 1] : nil }
                }
                if args.contains("-legendDetailed") { detailedBinding.wrappedValue = true }
                if let id = value("-legendScrollTo") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1) { jump(to: id, scroll) }
                }
                if let id = value("-legendInspect") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { inspectedRule = id }
                }
            }
            #endif
        }
    }

    /// The scroll anchor of a section's heading, and of a rule's card on the detailed page.
    private static func anchorID(_ id: String) -> String { "tajweedLegend.\(id)" }

    /// Brings a section, or a rule's card, to the top of the detailed page, behind a short fade.
    ///
    /// The stack only guesses the height of the cards it has not built. Going down the page the guess rights
    /// itself: the first scroll lands some cards short, and the next ones, with the cards around the landing
    /// built, land on it. Going up past cards never built it does not (a tap on Silent from the last madd
    /// moved two cards), so every jump starts from the top of the page, and the fade hides the steps.
    private func jump(to id: String, _ scroll: ScrollViewProxy) {
        let target = Self.anchorID(id)
        func at(_ seconds: Double, _ step: @escaping () -> Void) {
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: step)
        }
        withAnimation(.easeOut(duration: 0.12)) { isLanding = true }
        at(0.12) { scroll.scrollTo(Self.legendTopAnchorID, anchor: .top) }
        for step in [0.16, 0.26, 0.4] { at(step) { scroll.scrollTo(target, anchor: .top) } }
        at(0.46) { withAnimation(.easeIn(duration: 0.18)) { isLanding = false } }
    }

    /// From a tile's card to one of its rules on the detailed page.
    private func openRule(_ rule: LegendRule) {
        settings.hapticFeedback()
        inspectedRule = nil
        pendingRule = rule.id
        withAnimation(.easeInOut(duration: 0.2)) { detailedBinding.wrappedValue = true }
    }

    /// The headings as chips over the page, one tap from any of them.
    private func sectionChips(_ scroll: ScrollViewProxy) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(LegendRuleSection.hafs) { section in
                    Button {
                        settings.hapticFeedback()
                        jump(to: section.id, scroll)
                    } label: {
                        QuotedArabicText(section.short, .subheadline, weight: .semibold)
                            .foregroundStyle(settings.accentColor.color)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(settings.accentColor.color.opacity(0.12)))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(section.title)
                    .accessibilityHint("Scrolls to these rules")
                }
            }
            .padding(.horizontal, LegendMetrics.margin)
            .padding(.vertical, 6)
        }
    }

    private var lead: some View {
        LegendLead(title: String(localized: "Show Tajweed colors"), caption: leadCaption) {
            LegendLeadIcon(systemImage: "paintpalette.fill", accent: settings.accentColor.color)
        } trailing: {
            LegendLeadToggle(title: String(localized: "Show Tajweed colors"), isOn: tajweedColorsBinding,
                             accent: settings.accentColor.color)
        }
    }

    private var leadCaption: String {
        if !isDetailed { return String(localized: "Tap a color to see what it means") }
        // The reader's Legend button stays up with the colors off (grey dots), so this switch stays one
        // tap away; only Simple Mode folds the button while nothing is colored.
        return settings.hides(.legendPill) && ThemeHighlights.shared.isEmpty
            ? String(localized: "Simple Mode hides the Legend button while nothing is colored. To turn this back on, go to Quran Settings → Arabic Text")
            : String(localized: "The Legend button stays in the reader with the colors off, so you can turn this back on from there")
    }

    /// The master switch, mirrored onto every category so the tiles visibly go grey with it.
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

    // MARK: Hafs

    @ViewBuilder
    private var hafsRules: some View {
        if isDetailed {
            visibilityButtons { visible in
                TajweedLegendCategory.allCases.forEach { settings.setTajweedCategory($0, visible: visible) }
            }
            resetColorsButton(colorKeys: TajweedLegendCategory.allCases.map { TajweedColorOverrides.key(for: $0) })

            ForEach(LongRow.all) { row in
                switch row {
                case .heading(let section):
                    LegendHeading(title: section.title, caption: section.caption)
                case .rule(let rule):
                    LegendRuleCard(rule: rule, isLong: true)
                        .legendCard(LegendRuleCard.ink(rule))
                }
            }

            // The qiraat sentence only with riwayah/qiraah shown: with it hidden the legend never mentions
            // qiraat at all (user rule).
            Text(settings.showQiraahDetails
                 ? "This covers Tajweed rules for Hafs an Asim recitation, the most widely used qiraah. Other qiraat may apply these rules slightly differently."
                 : "This covers Tajweed rules for Hafs an Asim recitation, the most widely used way of reciting the Quran.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
                .padding(.top, 8)
        } else {
            ForEach(LegendKeySection.hafs) { section in
                LegendHeading(title: section.title, note: section.hasCounts ? Self.countsNote : nil, tight: true)
                LegendTileRows(items: section.keys, name: \.name) { keyTile($0) }
            }
        }
    }

    /// The detailed page's rows in one flat list. A lazy stack scrolls to a row it has not built yet only by
    /// the id its ForEach gives it, one level deep: with the cards in a ForEach inside the sections' own, a
    /// heading could be jumped to and a rule far down the page could not.
    private enum LongRow: Identifiable {
        case heading(LegendRuleSection)
        case rule(LegendRule)

        var id: String {
            switch self {
            case .heading(let section): return anchorID(section.id)
            case .rule(let rule): return anchorID(rule.id)
            }
        }

        static let all: [LongRow] = LegendRuleSection.hafs.flatMap { [.heading($0)] + $0.rules.map { .rule($0) } }
    }

    /// What the numbers on the tiles are.
    private static let countsNote = String(localized: "Numbers are counts")

    private func keyTile(_ key: LegendKey) -> some View {
        let visible = settings.isTajweedCategoryVisible(key.color)
        return LegendCardTile(id: key.id, inspected: $inspectedRule, hint: String(localized: "Shows what the rule means")) {
            if key.ruleIDs.count == 1, let rule = key.rules.first {
                LegendRuleCard(rule: rule)
            } else {
                LegendKeyCard(key: key, open: openRule)
            }
        } tile: {
            LegendKeyTile(title: key.name, subtitle: key.brief, pill: Self.countPill(key.counts, color: key.color.color),
                          color: key.color.color, dimmed: !visible) {
                LegendLetters(text: key.mark, plate: LegendMetrics.keyPlate)
            }
        }
        .accessibilityValue(visible ? "" : String(localized: "Hidden"))
    }

    private static func countPill(_ length: QiraatMaddLength?, color: Color) -> LegendPill? {
        length.map { LegendPill(text: $0.short, spoken: $0.label.localizedDigits, color: color) }
    }

    // MARK: A riwayah's own print

    /// The rules its print colors, each with a word of that print as its mark: large where there are up to
    /// four (al-Bazzi's; Abu, 2026-12-21: "look at ho wmuch free space there is in other qiraat yet we still
    /// have line limit 1"), beside their words where there are more (Warsh's eight). Then how long it holds
    /// every madd, on the same small tiles as Hafs's (Abu: "Mention the mudud for different qiraat just like
    /// for hafs an assim"). Any riwayah stands on one screen.
    @ViewBuilder
    private func printedRules(tag: String) -> some View {
        let entries = QiraahTajweedStore.shared.legend(for: tag)
        let counts = QiraahTajweedStore.shared.ruleWordCounts(for: tag)
        let madds = LegendHeldMadd.all(tag: tag)
        let label = optionLabel(forTag: tag)
        let roomy = entries.count <= 4
        // Qalun's print colors two rules alone.
        let plate = entries.count <= 2 ? LegendMetrics.topPlate * 1.6 : LegendMetrics.topPlate

        LegendHeading(title: String(localized: "Colored in the Mushaf"),
                      caption: String(localized: "The colors follow \(label)'s printed mushaf: each word or letter is colored exactly where that print colors it."),
                      tight: !isDetailed)
        if isDetailed {
            visibilityButtons { visible in
                entries.forEach { settings.setRiwayahTajweedRule($0.key, visible: visible) }
            }
            resetColorsButton(colorKeys: entries.map(\.colorKey))
            ForEach(entries) { entry in
                LegendPrintedRuleCard(entry: entry, tag: tag, count: counts[entry.key], isLong: true)
                    .legendCard(LegendPrintedRuleCard.ink(entry))
                    .id(Self.anchorID(entry.id))
            }
        } else {
            LegendTileRows(items: entries, name: \.english.localizedDisplay, arabic: \.arabic) { entry in
                let visible = settings.isRiwayahTajweedRuleVisible(entry.key)
                LegendCardTile(id: entry.id, inspected: $inspectedRule, hint: String(localized: "Shows what the rule means")) {
                    LegendPrintedRuleCard(entry: entry, tag: tag, count: counts[entry.key])
                } tile: {
                    let count = TajweedLegendExamples.countLabel(counts[entry.key])
                    if roomy {
                        LegendTile(title: entry.english.localizedDisplay,
                                   arabic: AppLanguage.isArabicScript ? nil : entry.arabic,
                                   count: count, color: entry.color, dimmed: !visible, plateHeight: plate) {
                            LegendPrintedWord(entry: entry, tag: tag, size: plate * 0.53, plate: plate, dimmed: !visible)
                        }
                    } else {
                        // Five or six leave room for the Arabic name too; Warsh's eight do not.
                        LegendKeyTile(title: entry.english.localizedDisplay,
                                      arabic: AppLanguage.isArabicScript || entries.count > 6 ? nil : entry.arabic,
                                      subtitle: count, color: entry.color,
                                      dimmed: !visible, plate: LegendMetrics.wordPlate, titleLines: 3) {
                            LegendPrintedWord(entry: entry, tag: tag, size: 24, plate: LegendMetrics.wordPlate.height, dimmed: !visible)
                        }
                    }
                }
                .accessibilityValue(visible ? "" : String(localized: "Hidden"))
            }
        }

        LegendHeading(title: TajweedLegendCategory.Section.madd.title,
                      caption: isDetailed ? String(localized: "How many counts \(label) holds each madd. The natural madd is always 2.") : nil,
                      note: isDetailed ? nil : Self.countsNote, tight: !isDetailed)
        if isDetailed {
            ForEach(madds) { madd in
                LegendHeldMaddCard(madd: madd)
                    .legendCard(madd.color)
                    .id(Self.anchorID(madd.id))
            }
        } else {
            LegendTileRows(items: madds, name: \.name) { madd in
                LegendCardTile(id: madd.id, inspected: $inspectedRule, hint: String(localized: "Shows what the rule means")) {
                    LegendHeldMaddCard(madd: madd)
                } tile: {
                    LegendKeyTile(title: madd.name, subtitle: madd.brief, pill: Self.countPill(madd.length, color: madd.color),
                                  color: madd.color) {
                        LegendLetters(text: madd.mark, plate: LegendMetrics.keyPlate)
                    }
                }
            }
        }
    }
}

#Preview {
    AlIslamPreviewContainer(embedInNavigation: false) {
        TajweedLegendView()
    }
}

// MARK: - The cards

/// One Hafs rule explained: what a tile opens, and one card each on the detailed page, where its color
/// can be changed too.
struct LegendRuleCard: View {
    private let settings = Settings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let rule: LegendRule
    var isLong = false

    /// The rule's color; the text's own where nothing colors it, grey while its color is hidden.
    static func ink(_ rule: LegendRule) -> Color {
        guard let category = rule.color else { return .primary }
        return Settings.shared.isTajweedCategoryVisible(category) ? category.color : .secondary
    }

    var body: some View {
        let ink = Self.ink(rule)
        VStack(alignment: .leading, spacing: 12) {
            LegendCardHeader(title: rule.name, arabic: rule.arabic, subtitle: rule.meaning,
                             counts: [rule.count?.localizedDigits].compactMap { $0 }, color: ink) {
                LegendLetters(text: rule.sample)
            }

            QuotedArabicText(rule.gist, .subheadline)
                .fixedSize(horizontal: false, vertical: true)

            if let tip = rule.tip { LegendTip(text: tip, color: ink) }

            if let letters = rule.letters {
                TajweedRuleLetterChips(caption: letters.caption, letters: letters.letters, color: ink)
            }
            LetterFamilyPills(ids: rule.families, tint: ink)

            if !rule.examples.isEmpty {
                VStack(spacing: 6) {
                    ForEach(rule.examples) { TajweedPhraseExampleRow(example: $0) }
                }
            }
            if !rule.kinds.isEmpty { TajweedRuleKindsList(kinds: rule.kinds, tint: ink) }

            if isLong, let note = rule.note {
                QuotedArabicText(note, .footnote)
                    .foregroundStyle(Color.secondaryOnGlass)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let category = rule.color {
                LegendColorControls(
                    visible: settings.isTajweedCategoryVisible(category),
                    setVisible: { settings.setTajweedCategory(category, visible: $0) },
                    sharedWith: rule.sharesColorWith
                ) {
                    if isLong {
                        TajweedRuleColorRow(
                            colorKey: TajweedColorOverrides.key(for: category),
                            ruleName: rule.name,
                            current: category.color,
                            customCaption: String(localized: "Your color"),
                            defaultCaption: String(localized: "Default color")
                        )
                    }
                }
            } else {
                Label("Not colored in the mushaf", systemImage: "circle.slash")
                    .font(.caption)
                    .foregroundStyle(Color.secondaryOnGlass)
            }
        }
    }
}

/// What a tile that stands for several rules opens: what they share, then each by name, a door to its card
/// on the detailed page.
struct LegendKeyCard: View {
    private let settings = Settings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let key: LegendKey
    let open: (LegendRule) -> Void

    var body: some View {
        let visible = settings.isTajweedCategoryVisible(key.color)
        let ink = visible ? key.color.color : Color.secondary
        VStack(alignment: .leading, spacing: 12) {
            LegendCardHeader(title: key.name, arabic: key.arabic, subtitle: key.brief,
                             counts: [key.counts?.label.localizedDigits].compactMap { $0 }, color: ink) {
                LegendLetters(text: key.mark)
            }

            QuotedArabicText(key.gist, .subheadline)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 6) {
                ForEach(key.rules) { rule in
                    Button { open(rule) } label: { row(rule, ink: ink) }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityHint("Opens the rule in the detailed legend")
                }
            }

            LegendColorControls(visible: visible, setVisible: { settings.setTajweedCategory(key.color, visible: $0) },
                                sharedWith: key.sharesColorWith) { EmptyView() }
        }
    }

    private func row(_ rule: LegendRule, ink: Color) -> some View {
        HStack(spacing: 10) {
            LegendPlate(color: ink) { LegendLetters(text: rule.sample, plate: LegendMetrics.rowPlate) }
                .frame(width: LegendMetrics.rowPlate, height: LegendMetrics.rowPlate)
            VStack(alignment: .leading, spacing: 1) {
                Text(rule.name)
                    .font(.subheadline.weight(.semibold))
                QuotedArabicText(rule.meaning, .caption)
                    .foregroundStyle(Color.secondaryOnGlass)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.forward")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.secondaryOnGlass)
                .accessibilityHidden(true)
        }
        .padding(6)
        .padding(.trailing, 6)
        .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Color.primary.opacity(0.05)))
        .contentShape(Rectangle())
    }
}

/// One rule of a riwayah's print: its names, how many words the print colors with it, the note, and an
/// ayah painted with this rule alone.
struct LegendPrintedRuleCard: View {
    private let settings = Settings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let entry: QiraahTajweedStore.LegendEntry
    let tag: String
    let count: Int?
    var isLong = false

    static func ink(_ entry: QiraahTajweedStore.LegendEntry) -> Color {
        Settings.shared.isRiwayahTajweedRuleVisible(entry.key) ? entry.color : .secondary
    }

    var body: some View {
        let ink = Self.ink(entry)
        VStack(alignment: .leading, spacing: 12) {
            LegendCardHeader(title: entry.english.localizedDisplay,
                             arabic: AppLanguage.isArabicScript ? nil : entry.arabic,
                             counts: [LegendHeldMadd.printedLength(entry.key, tag: tag)?.label.localizedDigits,
                                      TajweedLegendExamples.countLabel(count)].compactMap { $0 },
                             color: ink) {
                LegendPrintedWord(entry: entry, tag: tag, size: 30, plate: LegendMetrics.cardPlate,
                                  dimmed: !settings.isRiwayahTajweedRuleVisible(entry.key))
            }

            let note = entry.longDescription.isEmpty ? entry.shortDescription : entry.longDescription
            if !note.isEmpty {
                QuotedArabicText(note, .subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let example = TajweedLegendExamples.riwayah(entry, tag: tag) {
                VStack(spacing: 6) {
                    example
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.04)))
                    ForEach(TajweedLegendExamples.riwayahWords(entry, tag: tag)) { more in
                        LegendExampleRow(reference: more.reference, styled: more.word, fontName: example.fontName,
                                         isCustomFace: example.fontName != Settings.systemArabicFontName)
                    }
                }
            }

            LegendColorControls(
                visible: settings.isRiwayahTajweedRuleVisible(entry.key),
                setVisible: { settings.setRiwayahTajweedRule(entry.key, visible: $0) },
                sharedWith: []
            ) {
                if isLong {
                    // A rule key means the same thing in every pack, so the pick follows the rule, not the
                    // riwayah: the caption says so, because the change reaches past the legend on screen.
                    TajweedRuleColorRow(
                        colorKey: entry.colorKey,
                        ruleName: entry.english.localizedDisplay,
                        current: entry.color,
                        customCaption: String(localized: "Your color, in every riwayah that marks this rule"),
                        defaultCaption: String(localized: "The printed mushaf's color")
                    )
                }
            }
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
    let color: Color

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
                  length: QiraatMaddLength? = nil) -> LegendHeldMadd? {
            guard let rule = LegendRuleSection.rule(rule),
                  let length = length ?? kind.flatMap({ QiraatMaddLengths.length($0, canonical) }) else { return nil }
            let key = LegendKeySection.hafs.flatMap(\.keys).first { $0.ruleIDs.first == rule.id }
            /// The tile's own words, where it stands for more than this one rule.
            let wide = key.flatMap { $0.ruleIDs.count > 1 ? $0 : nil }
            let hafs = kind.flatMap { QiraatMaddLengths.length($0, Settings.Riwayah.hafsTag) }
            let color = entries.first { printed[$0.key] == kind && kind != nil }.map { LegendPrintedRuleCard.ink($0) }
            return LegendHeldMadd(id: "madd.\(rule.id)", name: key?.name ?? rule.name, arabic: wide?.arabic ?? rule.arabic,
                                  meaning: wide?.brief ?? rule.meaning, brief: brief ?? key?.brief ?? rule.meaning,
                                  mark: key?.mark ?? rule.sample, sample: sample, gist: gist ?? wide?.gist ?? rule.gist,
                                  length: length, hafs: hafs == length ? nil : hafs, color: color ?? .primary)
        }
        return [
            madd("maddTabee", nil, sample: "قَالَ", length: .init(2)),
            madd("maddBadal", .badal, brief: String(localized: "Hamzah first"), sample: QiraatMaddKind.badal.example,
                 gist: String(localized: "The hamzah comes first and its long vowel follows.")),
            madd("muttasil", .muttasil, sample: QiraatMaddKind.muttasil.example),
            madd("munfasil", .munfasil, sample: QiraatMaddKind.munfasil.example),
            madd("laazimKalimi", .lazim, sample: QiraatMaddKind.lazim.example),
            madd("leen", .lin, brief: String(localized: "Soft letters"), sample: QiraatMaddKind.lin.example,
                 gist: String(localized: "A waaw or yaa with a sukoon after a fatha, then a hamzah in the same word. Warsh alone holds it while reading on.")),
            madd("aarid", nil, sample: "نَسۡتَعِينُ", length: .init(2, 4, 6)),
        ].compactMap { $0 }
    }
}

struct LegendHeldMaddCard: View {
    let madd: LegendHeldMadd

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            LegendCardHeader(title: madd.name, arabic: madd.arabic, subtitle: madd.meaning,
                             counts: [madd.length.label.localizedDigits], color: madd.color) {
                LegendLetters(text: madd.sample)
            }
            QuotedArabicText(madd.gist, .subheadline)
                .fixedSize(horizontal: false, vertical: true)
            if let hafs = madd.hafs {
                Text(String(localized: "In Hafs: \(hafs.label)").localizedDigits)
                    .font(.footnote)
                    .foregroundStyle(Color.secondaryOnGlass)
            }
        }
    }
}

/// The word a riwayah's print colors with the rule, painted as the print paints it, on the rule's plate.
/// A beta riwayah's text stays closed until the reader opens beta text, while its printed mushaf and this
/// legend do not wait for it: there the rule's own letters stand in, never a plain dot (Abu, 2026-12-22:
/// "make sure looks good for all qiraat").
struct LegendPrintedWord: View {
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    let entry: QiraahTajweedStore.LegendEntry
    let tag: String
    let size: CGFloat
    /// The height of the plate it stands on, for the letters.
    let plate: CGFloat
    /// Its color is switched off: the word goes grey with the rest of its tile.
    var dimmed = false

    /// The letters each rule is about, by its key.
    static let letters: [String: String] = [
        "khilaf_word": "ي ت", "khilaf_harf": "ي ت", "idgham": "ذ تّ", "imalah": "ىٰ", "imalah_taqlil": "ىٰ", "taqlil": "ىٰ",
        "silah_meem": "مُۥ", "ha_dhamir": "هِۦ", "sakt": "س", "ishmam_sad": "ص ز", "tashdid_ta": "تّ", "ibtida_wasl": "ٱ",
        "ghunnah_kha_ghayn": "ن خ", "madd_badal": "ءَا", "madd_leen": "ـَيۡ", "raa_muraqqaqah": "رِ", "lam_mughallazah": "لَ",
    ]

    var body: some View {
        if let word = TajweedLegendExamples.riwayahWord(entry, tag: tag) {
            let face = Settings.shared.quranArabicFontName(for: tag)
            Text(dimmed ? AttributedString(String(word.characters)) : word)
                .font(Font.custom(face, fixedSize: size))
                .arabicFontDesign(custom: face != Settings.systemArabicFontName)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.horizontal, 6)
                .accessibilityHidden(true)
        } else if let letters = Self.letters[entry.key] {
            LegendLetters(text: letters, plate: plate)
        } else {
            Circle().frame(width: 12, height: 12)
        }
    }
}

/// A colored rule's foot: show or hide its color, the rules that wear the same one, and on the detailed
/// page the color itself.
struct LegendColorControls<ColorRow: View>: View {
    let visible: Bool
    let setVisible: (Bool) -> Void
    let sharedWith: [String]
    @ViewBuilder let colorRow: () -> ColorRow

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            colorRow()

            Button {
                Settings.shared.hapticFeedback()
                withAnimation { setVisible(!visible) }
            } label: {
                Label(visible ? "Hide This Color" : "Show This Color", systemImage: visible ? "eye.slash" : "eye")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Settings.shared.accentColor.color)
            .contentSurface(rectangle: true)

            if !sharedWith.isEmpty {
                Text("The same color marks \(ListFormatter.localizedString(byJoining: sharedWith)).")
                    .font(.caption)
                    .foregroundStyle(Color.secondaryOnGlass)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// The color control at the foot of a rule's long-description card: the ONLY place a tajweed rule's
/// color changes (Abu, 2026-09-20), for the Hafs categories and the riwayah rules alike.
///
/// The system picker reports every step of a drag across its spectrum. Each stored change republishes
/// Settings and sends both readers to repaint, so the pick is committed once the hand has rested
/// (`commitDelay`); the well itself follows the finger meanwhile.
struct TajweedRuleColorRow: View {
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
    let defaultCaption: String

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
        VStack(alignment: .leading, spacing: 10) {
            Divider()

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Color")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(isCustom ? customCaption : defaultCaption)
                        .font(.caption2)
                        .foregroundStyle(Color.secondaryOnGlass)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                if isCustom {
                    Button {
                        settings.hapticFeedback()
                        commit?.cancel()
                        draft = nil
                        withAnimation { settings.setTajweedCustomColor(nil, forKey: colorKey) }
                    } label: {
                        Text("Reset")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(settings.accentColor.color)
                    .accessibilityLabel("Reset the color for \(ruleName)")
                }

                ColorPicker("Color for \(ruleName)", selection: selection, supportsOpacity: false)
                    .labelsHidden()
            }
        }
        // The card around this row toggles the rule on a tap; a near miss beside the color well must
        // not hide the rule the reader is busy recoloring.
        .contentShape(Rectangle())
        .onTapGesture {}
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
                    for example in rule.examples + rule.kinds.flatMap(\.examples) { _ = phrase(example) }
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

/// The legends' toolbar switch between the one-screen tiles and the detailed page: the book on the
/// tiles (open the details), the grid on the details (back to the tiles). The tajweed and the Signs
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
            withAnimation(.easeInOut(duration: 0.2)) { toggle.wrappedValue.toggle() }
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
/// prints it and a place it does, and the toolbar's Detailed button for every card at once. The signs are
/// printed in every riwayah's text, so unlike the two color codes this page is never "off".
struct QuranStopSignsLegendView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    /// Every card at once instead of the tiles. Every open starts on the tiles, as the tajweed page does.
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
        LegendPageBody(compact: !isDetailed) {
            lead
            ForEach(StopSignSection.all) { section in
                LegendHeading(title: section.title, tight: !isDetailed)
                if isDetailed {
                    ForEach(section.signs) { sign in
                        StopSignDetail(sign: sign, accent: accent)
                            .legendCard(accent)
                    }
                } else {
                    LegendTileRows(items: section.signs, name: \.title) { StopSignTile(sign: $0, inspected: $inspectedSign, accent: accent) }
                }
            }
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

    /// What to do here, and the door to the waqf lesson where the Tajweed page has its switch.
    private var lead: some View {
        LegendLead(title: String(localized: "Stop Signs"),
                   caption: isDetailed
                       ? String(localized: "The small signs over the words say where a reciter may stop, must stop, or must read on.")
                       : String(localized: "Tap a sign to see what it asks")) {
            LegendLeadIcon(systemImage: "hand.raised.fill", accent: accent)
        } trailing: {
            NavigationLink {
                TajweedWaqfView()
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

    /// "511×" on its tile; nothing where this text does not print it, which its card says.
    func countPill(_ color: Color) -> LegendPill? {
        count > 0 ? LegendPill(text: "\(count.formatted())×".localizedDigits, spoken: countLabel, color: color) : nil
    }
}

/// A sign's tile: the sign large on its plate over its name, then what it asks in a few words and how many
/// times the mushaf prints it, on one line so the ten stand on one screen. A tap opens its card. The reader Legend's Signs page and every other grid
/// of the signs use this one tile (Abu, 2026-11-30: "Make Quran signs in Arabic alphabet look like stop
/// signs in Quran the exact same").
struct StopSignTile: View {
    let sign: StopSignInfo
    /// The key of the sign whose card is up, shared by the grid so only one is ever open.
    @Binding var inspected: String?
    let accent: Color

    var body: some View {
        LegendCardTile(id: sign.key, inspected: $inspected, hint: String(localized: "Shows what the sign means")) {
            StopSignDetail(sign: sign, accent: accent)
        } tile: {
            LegendTile(title: sign.title, subtitle: sign.gist, pill: sign.countPill(accent), color: accent, plateHeight: 48) {
                StopSignGlyph(sign: sign, size: 34, fallback: .title.weight(.semibold), accent: accent)
            }
        }
    }
}

/// The sign's names, what it asks, and a place the Hafs mushaf prints it: the card's body, and one
/// row each on the Legend's detailed page.
struct StopSignDetail: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    let sign: StopSignInfo
    let accent: Color
    /// The place the mushaf prints it, and its note. Off on the word card, where the tapped word
    /// already is the place.
    var showsExample = true

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // In Arabic and Urdu the title already is the Arabic term.
            LegendCardHeader(title: sign.title,
                             arabic: AppLanguage.isArabicScript ? nil : sign.arabicName,
                             subtitle: AppLanguage.isArabicScript ? nil : sign.transliteration,
                             counts: [sign.countLabel], color: accent) {
                StopSignGlyph(sign: sign, size: 36, fallback: .title.weight(.semibold), accent: accent)
            }

            QuotedArabicText(sign.meaning, .subheadline)
                .fixedSize(horizontal: false, vertical: true)

            if let also = sign.also {
                QuotedArabicText(also, .footnote)
                    .foregroundStyle(Color.secondaryOnGlass)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Where the examples below are every place there is, the heading stands over them instead.
            if !sign.places.isEmpty { places(listed: !showsExample || !examplesAreEveryPlace) }

            if showsExample {
                ForEach(shownExamples) { place in
                    if let example = example(place) {
                        VStack(alignment: .leading, spacing: 6) {
                            example
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.04)))
                            if let note = place.note {
                                QuotedArabicText(note, .footnote)
                                    .foregroundStyle(Color.secondaryOnGlass)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }
        }
    }

    /// Every place it stands, for a sign the mushaf prints fewer than five times (Abu, 2026-12-21: "if its
    /// less than 5 times mention all times explicitly").
    private func places(listed: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Every place it comes")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.secondaryOnGlass)
            if listed {
                WrappingHStack(spacing: 6, lineSpacing: 6) {
                    ForEach(sign.places, id: \.self) { place in
                        LegendCount(text: TajweedLegendExamples.reference(surah: place.surah, ayah: place.ayah), color: accent, large: true)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var examplesAreEveryPlace: Bool {
        !sign.places.isEmpty && Set(sign.examples.map { StopSignInfo.Place(surah: $0.surah, ayah: $0.ayah) }) == Set(sign.places)
    }

    /// In the mushaf's order where they are every place there is.
    private var shownExamples: [StopSignInfo.Example] {
        examplesAreEveryPlace ? sign.examples.sorted { ($0.surah, $0.ayah) < ($1.surah, $1.ayah) } : sign.examples
    }

    /// An example block: the words in the Hafs face, each word carrying the sign in the accent.
    private func example(_ place: StopSignInfo.Example) -> TajweedRuleExample? {
        guard let phrase = sign.phrase(place) else { return nil }
        // The whole word that carries the sign, not the sign alone: a mark draws in its letter's color
        // (a lone accent ۛ came out white), and the word is the place the reciter stops or reads on.
        // In the UIKit scope over a label-colored base, as the tajweed painter writes its colors.
        let painted = NSMutableAttributedString(string: phrase, attributes: [.foregroundColor: UIColor.label])
        let units = phrase as NSString
        let accentColor = UIColor(accent)
        for range in WordTokens.ranges(in: phrase) {
            let carriesSign = (range.location ..< NSMaxRange(range)).contains { sign.marks.contains(UInt32(units.character(at: $0))) }
            if carriesSign { painted.addAttribute(.foregroundColor, value: accentColor, range: range) }
        }
        let styled = (try? AttributedString(painted, including: \.uiKit)) ?? AttributedString(phrase)
        return TajweedRuleExample(
            reference: TajweedLegendExamples.reference(surah: place.surah, ayah: place.ayah),
            text: phrase,
            styled: styled,
            fontName: Settings.shared.quranArabicFontName(for: nil),
            size: 28
        )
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
            TajweedWaqfView()
        } label: {
            Label("Learn About Waqf", systemImage: "text.book.closed")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(accent)
        }
    }
}

// MARK: - A rule's letters, letter groups and kinds

/// The letters a rule is about, as chips in the reader's Quran face under what they are to the rule
/// (Abu, 2026-12-09: "for tajweed legend even the short one have it where when I tap on it it mentions
/// the letters that are affected"). Right to left, the way they are read, each in a chip of its own so
/// no bidi pass reorders them.
struct TajweedRuleLetterChips: View {
    @Environment(\.appearance) private var appearance
    let caption: String
    let letters: [String]
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(caption)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.secondaryOnGlass)
                .fixedSize(horizontal: false, vertical: true)
            WrappingHStack(spacing: 6, lineSpacing: 6, alignment: .leading) {
                ForEach(letters, id: \.self) { letter in
                    Text(letter)
                        .font(Font.arabic(LegendLetters.face(appearance), size: 22))
                        .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                        .foregroundStyle(color)
                        .frame(minWidth: 22)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(color.opacity(0.13)))
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
            .frame(maxWidth: .infinity, alignment: .trailing)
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
    let ids: [String]
    var tint: Color? = nil
    @State private var open: String?

    var body: some View {
        let families = ids.compactMap(LetterTraits.family(id:))
        if !families.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                WrappingHStack(spacing: 6, lineSpacing: 6) {
                    ForEach(families) { family in
                        pill(family)
                    }
                }
                if let family = families.first(where: { $0.id == open }) {
                    LetterFamilyExplainer(family: family, tint: family.legendColor ?? tint ?? appearance.accent)
                        .transition(.opacity)
                }
            }
        }
    }

    private func pill(_ family: LetterFamily) -> some View {
        let color = family.legendColor ?? tint ?? appearance.accent
        let isOpen = open == family.id
        return Button {
            Settings.shared.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.2)) { open = isOpen ? nil : family.id }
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
/// share, and the letters themselves.
struct LetterFamilyExplainer: View {
    @Environment(\.appearance) private var appearance
    let family: LetterFamily
    let tint: Color

    var body: some View {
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
                    .foregroundStyle(tint)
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
            TajweedRuleLetterChips(caption: String(localized: "The letters"), letters: family.letters, color: tint)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(tint.opacity(0.07)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(tint.opacity(0.2), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

/// A rule's kinds, each under its own name with what sets it apart and one or two short examples
/// (Abu, 2026-12-09: "for idghaam bighunnah show one with nuun and one
/// with meem ... break down the different names").
struct TajweedRuleKindsList: View {
    @Environment(\.appearance) private var appearance
    let kinds: [TajweedRuleKind]
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(kinds) { kind in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(kind.name)
                            .font(.subheadline.weight(.semibold))
                        Spacer(minLength: 0)
                        if !kind.arabic.isEmpty {
                            Text(kind.arabic)
                                .font(appearance.islamArabicFont(base: 16, relativeTo: .subheadline))
                                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                                .foregroundStyle(tint)
                        }
                    }
                    QuotedArabicText(kind.detail, .footnote)
                        .foregroundStyle(Color.secondaryOnGlass)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(kind.examples) { example in
                        TajweedPhraseExampleRow(example: example)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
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
                             styled: styled, fontName: appearance.quranDisplayFace,
                             isCustomFace: appearance.quranUsesCustomArabicFace)
        }
    }
}

/// A few painted words on the right; on the left which case of the rule they are, over where they stand.
struct LegendExampleRow: View {
    var type: String? = nil
    let reference: String
    let styled: AttributedString
    let fontName: String
    let isCustomFace: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                if let type {
                    QuotedArabicText(type, .caption, weight: .semibold)
                }
                Text(reference)
                    .font(.caption2.weight(type == nil ? .semibold : .regular))
                    .foregroundStyle(Color.secondaryOnGlass)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Text(styled)
                .font(Font.arabic(fontName, size: 26))
                .arabicFontDesign(custom: isCustomFace)
                .multilineTextAlignment(.trailing)
                .environment(\.layoutDirection, .leftToRight)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.04)))
        .accessibilityElement(children: .combine)
    }
}

#endif
