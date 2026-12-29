#if os(iOS)
import SwiftUI

// The Highlight Themes screen: Tilawa's Themes page in this app's list grammar. One switch washes
// every passage of the Quran in its meaning's colour; the legend says what the colours mean; a
// surah's passages can be lit one by one; and the lit themes from Browse by Theme are listed with
// a way to put each out. Reached from Quran Settings, from Browse by Theme, and from the settings
// search; and it is the reader Legend's Themes page, where it opens on the surah being read and its
// colors are the Legend's own tiles and cards (LegendKit.swift), as on the Tajweed and Signs pages.

struct ThemeHighlightsView: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var quranData = QuranData.shared
    @ObservedObject private var themeHighlights = ThemeHighlights.shared
    @Environment(\.appearance) private var appearance
    @Environment(\.colorScheme) private var colorScheme

    /// Opens an ayah in the reader; nil where there is no reader to open (the Settings tab), in which
    /// case the row lands on the Quran tab through `AppNavigation`.
    private let onOpenAyah: ((Int, Int) -> Void)?
    /// The Legend's Compact / Detailed switch, held by its sheet; nil anywhere else.
    private let detailed: Binding<Bool>?

    /// The surah whose passages are listed: the one on screen in the Legend (Abu, 2026-12-21: "have it
    /// open on the Surah I'm in"), the last one read anywhere else, until the picker says otherwise.
    @State private var surahID: Int
    /// The color whose card is up.
    @State private var inspected: String?

    init(legendSurahID: Int? = nil, detailed: Binding<Bool>? = nil, onOpenAyah: ((Int, Int) -> Void)? = nil) {
        self.onOpenAyah = onOpenAyah
        self.detailed = detailed
        _surahID = State(initialValue: max(1, min(114, legendSurahID ?? Settings.shared.lastReadSurah)))
    }

    private var sections: [SurahSection] { SurahSectionsStore.shared.sections(surah: surahID) }

    var body: some View {
        Group {
            if let detailed {
                LegendPages(showsFull: detailed.wrappedValue) {
                    page { colorTilesSection(full: false) }
                } full: {
                    page { colorTilesSection(full: true) }
                }
            } else {
                page {
                    introSection
                    everyPassageSection
                    legendSection
                }
            }
        }
        .navigationTitle("Highlight Themes")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: detailed?.wrappedValue) { _ in inspected = nil }
        // "Highlight Every Passage" colors all 747 passages at the tap: they are made ready here, off the main thread
        // (2026-12-28; the launch does it only for a reader who has the switch on). The Legend's page has no such switch.
        .task {
            guard detailed == nil else { return }
            await Task.detached(priority: .utility) { SurahSectionsStore.shared.prewarmColors() }.value
        }
        #if DEBUG
        // "-themesDetailed" starts the Legend's Themes page on its full form. Headless screenshots only.
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("-themesDetailed") { detailed?.wrappedValue = true }
        }
        #endif
    }

    private func page<Top: View>(@ViewBuilder top: () -> Top) -> some View {
        let top = top()
        // The reader is for "-themesScrollToPassages" alone (DEBUG): it lays nothing out.
        return ScrollViewReader { proxy in
            List {
                Group {
                    top
                    passagesSection
                    litThemesSection
                }
                .themedListRowBackground()
            }
            .applyConditionalListStyle()
            .compactListSectionSpacing()
            #if DEBUG
            // "-themesScrollToPassages" brings the PASSAGES section to the top a beat after the page appears
            // (a list cannot be scrolled headlessly).
            .onAppear {
                guard ProcessInfo.processInfo.arguments.contains("-themesScrollToPassages") else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { proxy.scrollTo(Self.passagesAnchor, anchor: .top) }
            }
            #endif
        }
    }

    /// Where "-themesScrollToPassages" scrolls to: the surah picker, the PASSAGES section's first row.
    private static let passagesAnchor = "themePassages"

    private var introSection: some View {
        Section {
            Text("Wash the ayahs of a passage or a theme in the color of what they speak about, in the list and page readers. A theme lights its own ayahs across the whole Quran; a passage lights one stretch of a surah.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    /// Tilawa's "Thematic Highlighting" switch: every passage of every surah at once.
    private var everyPassage: Binding<Bool> {
        Binding(get: { themeHighlights.allSectionsLit }, set: { themeHighlights.setAllSectionsLit($0) })
    }

    private var everyPassageCaption: String {
        themeHighlights.allSectionsLit
            ? String(localized: "All \(SurahSectionsStore.shared.allSections().count) passages, each in its meaning's color")
            : String(localized: "Every surah, passage by passage, in the colors below")
    }

    @ViewBuilder
    private var outlineSource: some View {
        if SurahSectionsStore.isBundled {
            Text("Passage outlines from Quranpedia. The colors follow the legend, matched from each passage's title, so a passage about the Day of Judgment reads orange wherever it falls.")
        }
    }

    private var everyPassageSection: some View {
        Section {
            Toggle(isOn: Binding(
                get: { everyPassage.wrappedValue },
                set: { on in
                    settings.hapticFeedback()
                    everyPassage.wrappedValue = on
                }
            )) {
                HStack(spacing: 12) {
                    ThemeLegendChip(size: 30)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Highlight Every Passage")
                            .font(.subheadline.weight(.semibold))
                        Text(everyPassageCaption)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .tint(settings.accentColor.color)
        } footer: {
            outlineSource
        }
    }

    private var legendSection: some View {
        Section(header: Text("COLOR MEANINGS")) {
            ThemeColorLegend()
                .padding(.vertical, 4)
        }
    }

    /// The Legend's first card and the seven colors, as its other two pages show theirs: the switch, then
    /// tiles that open a card, or on the full page tiles that say it all. On the page's own ground, past the
    /// List's cards, so the three pages line up.
    private func colorTilesSection(full: Bool) -> some View {
        Section {
            VStack(alignment: .leading, spacing: LegendMetrics.spacing) {
                LegendLead(title: String(localized: "Highlight Every Passage"), caption: everyPassageCaption) {
                    LegendLeadToggle(title: String(localized: "Highlight Every Passage"), isOn: everyPassage,
                                     accent: settings.accentColor.color)
                }
                LegendHeading(title: String(localized: "Color Meanings"), tight: !full)
                LegendTileRows(items: ThemeWashColor.allCases, name: \.meaning) { color in
                    if full {
                        ThemeColorTile(color: color)
                    } else {
                        LegendCardTile(id: color.id, inspected: $inspected, hint: String(localized: "Shows what the color means")) {
                            ThemeColorCard(color: color)
                        } tile: {
                            LegendKeyTile(title: color.meaning, titleLines: 2, wash: color.color) {
                                ThemeColorMark(color: color, side: 30)
                            }
                        }
                    }
                }
            }
            // The other pages' air under the bar; below, enough that the row's own rounded corners miss the tiles'.
            .padding(.top, 10)
            .padding(.bottom, 8)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
    }

    /// The chosen surah's passages as toggles, the picker above them.
    @ViewBuilder
    private var passagesSection: some View {
        let sections = self.sections
        let litCount = themeHighlights.litSectionCount(inSurah: surahID)
        Section {
            surahPicker
                .id(Self.passagesAnchor)

            passagesRibbon

            if sections.isEmpty {
                EmptyStateView("No passage outline for this surah.", symbol: "text.alignleft")
            }

            ForEach(sections) { section in
                passageRow(section)
            }
        } header: {
            passagesHeader(litCount: litCount)
        } footer: {
            // Elsewhere the page says it under its first switch.
            if detailed != nil { outlineSource }
        }
    }

    /// The chosen surah from its first ayah to its last, a block for each passage in its color: the picture
    /// the surah's info sheet draws, over the passages it stands for (Abu, 2026-12-24: "Add it in theme
    /// legend too"). A finger slid over it names each passage; a tap opens one. A surah of one passage has
    /// nothing to show changing, so it has no ribbon.
    @ViewBuilder
    private var passagesRibbon: some View {
        if let surah = quranData.surah(surahID) {
            let segments = SurahThemeAtlas.passages(surah: surahID, ayahCount: surah.numberOfAyahs)
            if segments.count > 1 {
                VStack(alignment: .leading, spacing: 8) {
                    SurahThemeRibbon(segments: segments, ayahCount: surah.numberOfAyahs) { ayah in
                        openAyah(surah: surahID, ayah: QiraahComparison.readerNumber(forHafs: ayah, surahID: surahID))
                    }
                    Text("A block for each passage, as wide as it runs. Slide over them to read their names, or tap one to open it.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 6)
            }
        }
    }

    private func passagesHeader(litCount: Int) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text("PASSAGES")
                // In the Legend, the heading its other groups have (`LegendHeading`), so one page has one kind.
                .font(detailed == nil ? nil : .caption.weight(.semibold))
            Spacer()
            if themeHighlights.allSectionsLit {
                Text("All lit")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(settings.accentColor.color)
            } else if litCount > 0 {
                Button("Put Out \(litCount)") {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) {
                        for section in sections where themeHighlights.isLit(section: section) {
                            themeHighlights.toggle(section: section)
                        }
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundColor(settings.accentColor.color)
            }
        }
        // In the Legend, where its other headings start: 4 points in from the tiles' edge, not a list's 16.
        .padding(.horizontal, detailed == nil ? 0 : -12)
    }

    /// A menu of the 114 surahs, showing the chosen one's name and how many passages it has.
    private var surahPicker: some View {
        // A plain binding: an animated one puts the selection in an animated transaction and the menu's
        // label lags the tap (memory "picker-no-animated-binding", Quality Guide G8).
        Picker(selection: $surahID) {
            ForEach(quranData.quran) { surah in
                Text("\(surah.id). \(surah.displayName)").tag(surah.id)
            }
        } label: {
            // The menu beside it names the surah: here, what the row picks and how much there is of it. (The
            // name stood on both sides before.)
            HStack(spacing: 12) {
                AccentIconChip(systemImage: "book.closed.fill", size: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Surah")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                    Text(passageCountLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .pickerStyle(.menu)
        .tint(settings.accentColor.color)
        .onChange(of: surahID) { _ in settings.hapticFeedback() }
    }

    private var passageCountLabel: String {
        let count = sections.count
        return (count == 1 ? String(localized: "\(count) passage") : String(localized: "\(count) passages")).localizedDigits
    }

    /// One passage: its meaning's dot, the range, the title in both languages, the ayah count, and a
    /// check circle in the passage's colour. Tapping lights it; the whole-Quran switch makes the rows
    /// read-only (every one is lit) rather than pretending a single passage could be put out.
    private func passageRow(_ section: SurahSection) -> some View {
        let color = SurahSectionsStore.shared.color(for: section)
        let lit = themeHighlights.isLit(section: section)
        return Button {
            guard !themeHighlights.allSectionsLit else { return }
            settings.hapticFeedback()
            withAnimation(.easeInOut) { themeHighlights.toggle(section: section) }
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(color.color)
                            .frame(width: 8, height: 8)
                        Text(section.rangeLabel.localizedUppercase)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.secondary)
                        Text("· \(color.meaning)")
                            .font(.caption2)
                            .foregroundColor(color.ink)
                            .lineLimit(1)
                    }

                    Text(section.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    if !section.titleArabic.isEmpty {
                        Text(Surah.arabicLabel(section.titleArabic))
                            .font(.custom(settings.nonQuranArabicFontName, size: 14))
                            .arabicFontDesign(custom: settings.islamUsesCustomArabicFace)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 6) {
                    Text(section.ayahCount == 1 ? String(localized: "\(section.ayahCount) ayah") : String(localized: "\(section.ayahCount) ayahs"))
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(lit ? color.ink : .secondary)
                        .monospacedDigit()

                    ZStack {
                        Circle()
                            .fill(lit ? color.color.opacity(0.22) : Color.clear)
                        Circle()
                            .strokeBorder(lit ? color.color : color.color.opacity(0.35), lineWidth: 1)
                        if lit {
                            Image(systemName: "checkmark")
                                .font(.caption.weight(.bold))
                                .foregroundColor(color.ink)
                        }
                    }
                    .frame(width: 26, height: 26)
                }
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // A lit passage carries its wash on the row itself, the whole row (`rowWash`): the reader's
        // own wash, so the row looks exactly like the ayahs it lights.
        .rowWash(lit ? color.tint(colorScheme, on: appearance.themeRowBackground) : nil)
        .contextMenu {
            Button {
                settings.hapticFeedback()
                openAyah(surah: section.surahID, ayah: QiraahComparison.readerNumber(forHafs: section.ayahStart, surahID: section.surahID))
            } label: {
                Label("Read from Ayah \(section.ayahStart)", systemImage: "book")
            }
        }
    }

    /// The themes lit from Browse by Theme, each in its meaning's colour, and the door to more of them.
    @ViewBuilder
    private var litThemesSection: some View {
        Section(header: SectionHeaderLine(String(localized: "THEMES")) {
            if !themeHighlights.lit.isEmpty {
                SectionHeaderAction(String(localized: "Put Out All")) {
                    withAnimation(.easeInOut) { themeHighlights.clear() }
                }
            }
        }) {
            ForEach(themeHighlights.lit) { theme in
                HStack(spacing: 10) {
                    Circle()
                        .fill(theme.color.color)
                        .frame(width: 12, height: 12)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(theme.name)
                            .font(.subheadline)
                        Text("\(theme.color.name.capitalized) · \(theme.color.meaning)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(theme.count)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .hiddenInSimple(.sectionCounts)
                    Button {
                        settings.hapticFeedback()
                        withAnimation(.easeInOut) { themeHighlights.remove(theme.id) }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Put out \(theme.name)")
                }
            }

            if ThematicTopicsStore.isBundled {
                NavigationLink(destination: LazyDestination {
                    ThemesBrowseView { surahID, ayahID in openAyah(surah: surahID, ayah: ayahID) }
                }) {
                    SettingsRowLabel(
                        title: String(localized: "Browse by Theme"),
                        systemImage: "square.grid.2x2.fill",
                        subtitle: themeHighlights.lit.isEmpty ? String(localized: "Light a subject across the whole Quran") : String(localized: "Light more subjects")
                    )
                }
                .tint(settings.accentColor.color)
            }
        }
    }

    private func openAyah(surah: Int, ayah: Int) {
        if let onOpenAyah {
            onOpenAyah(surah, ayah)
        } else {
            AppNavigation.shared.open(.ayah(surah, ayah))
        }
    }
}

/// A wash's color with its picture inside, so it is never told by the color alone.
private struct ThemeColorMark: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let color: ThemeWashColor
    let side: CGFloat

    var body: some View {
        let side = side * LegendMetrics.markGrowth(typeSize)
        RoundedRectangle(cornerRadius: side * 0.28, style: .continuous)
            .fill(color.color)
            .overlay {
                Image(systemName: color.symbol)
                    .font(.system(size: side * 0.46, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: side, height: side)
            .accessibilityHidden(true)
    }
}

/// One wash on the full page: its color, what it means and what a passage in it is about.
private struct ThemeColorTile: View {
    let color: ThemeWashColor

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                ThemeColorMark(color: color, side: 30)
                LegendTileName(title: color.meaning, alignment: .leading)
            }
            Text(color.legendDescription)
                .font(.caption)
                .foregroundStyle(Color.secondaryOnGlass)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .legendTile(wash: color.color, gathers: .topLeading)
        .accessibilityElement(children: .combine)
    }
}

/// One wash explained: its color and what a passage in it is about.
private struct ThemeColorCard: View {
    let color: ThemeWashColor

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            LegendCardHeader(title: color.meaning, subtitle: color.name.capitalized) {
                ThemeColorMark(color: color, side: 44)
            }
            Text(color.legendDescription)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The legend as one chip: the seven colours in a ring around a paintbrush, the row icon for
/// Highlight Themes wherever the app links to it.
struct ThemeLegendChip: View {
    var size: CGFloat = 29

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(
                    AngularGradient(
                        colors: ThemeWashColor.allCases.map { $0.color.opacity(0.9) } + [ThemeWashColor.allCases[0].color.opacity(0.9)],
                        center: .center
                    )
                )
            Image(systemName: "paintbrush.pointed.fill")
                .font(.system(size: size * 0.45, weight: .semibold))
                .foregroundColor(.white)
        }
        .frame(width: size, height: size)
    }
}
#endif
