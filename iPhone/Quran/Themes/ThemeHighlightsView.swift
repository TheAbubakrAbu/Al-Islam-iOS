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
        List {
            Group {
                if let detailed {
                    colorTilesSection(detailed: detailed.wrappedValue)
                } else {
                    introSection
                    everyPassageSection
                    legendSection
                }
                passagesSection
                litThemesSection
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .compactListSectionSpacing()
        .navigationTitle("Highlight Themes")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: detailed?.wrappedValue) { _ in inspected = nil }
    }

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
    /// tiles that open a card, or on the detailed page the cards. On the page's own ground, past the List's
    /// cards, so the three pages line up.
    private func colorTilesSection(detailed: Bool) -> some View {
        Section {
            VStack(alignment: .leading, spacing: LegendMetrics.spacing) {
                LegendLead(title: String(localized: "Highlight Every Passage"), caption: everyPassageCaption) {
                    ThemeLegendChip(size: 32)
                } trailing: {
                    LegendLeadToggle(title: String(localized: "Highlight Every Passage"), isOn: everyPassage,
                                     accent: settings.accentColor.color)
                }
                LegendHeading(title: String(localized: "Color Meanings"))
                if detailed {
                    ForEach(ThemeWashColor.allCases) { color in
                        ThemeColorCard(color: color)
                            .legendCard(color.color)
                    }
                } else {
                    LegendTileRows(items: ThemeWashColor.allCases, name: \.meaning) { color in
                        LegendCardTile(id: color.id, inspected: $inspected, hint: String(localized: "Shows what the color means")) {
                            ThemeColorCard(color: color)
                        } tile: {
                            LegendTile(title: color.meaning, subtitle: color.name.capitalized, color: color.color) {
                                Image(systemName: color.symbol)
                                    .font(.title2.weight(.semibold))
                                    .foregroundStyle(color.ink)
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

    private func passagesHeader(litCount: Int) -> some View {
        HStack {
            Text("PASSAGES")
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
            HStack(spacing: 12) {
                AccentIconChip(systemImage: "book.closed.fill", size: 30)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Surah")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(quranData.surah(surahID)?.displayName ?? String(localized: "Surah \(surahID)"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                }
            }
        }
        .pickerStyle(.menu)
        .tint(settings.accentColor.color)
        .onChange(of: surahID) { _ in settings.hapticFeedback() }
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
                        Text(section.titleArabic)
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
                openAyah(surah: section.surahID, ayah: section.ayahStart)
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

/// One wash explained: its color and what a passage in it is about.
private struct ThemeColorCard: View {
    let color: ThemeWashColor

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            LegendCardHeader(title: color.meaning, subtitle: color.name.capitalized, color: color.color) {
                Image(systemName: color.symbol)
                    .font(.title.weight(.semibold))
                    .foregroundStyle(color.ink)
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
