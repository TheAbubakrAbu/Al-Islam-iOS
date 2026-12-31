#if os(iOS) && (HAS_QURAN || HAS_HADITH)
import SwiftUI

// A subject's own page: every passage a hand-written theme (Scripts/theme_atlas) lists, under the
// theme's own headings, in the readers' own rows. What "Browse the Theme" opens from an Ask AI
// answer: the answer shows the first few passages of a few headings, this shows all of them.
//
// The words are the app's data throughout: the headings and the choice of passages were written and
// checked ahead of time, the verses and narrations are drawn by `ListedAyahRow` and `HadithListRow`,
// and no model has a part in it.

struct AskAIThemePage: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared

    /// The theme's shelf in the Atlas.
    let shelf: Int

    private struct Row: Identifiable {
        enum Passage {
            #if HAS_QURAN
            case verse(Surah, Ayah)
            #endif
            #if HAS_HADITH
            case narration(HadithListEntry)
            #endif
        }
        let id: String
        let passage: Passage
    }

    private struct Part: Identifiable {
        let id: Int
        let label: String
        let rows: [Row]
    }

    @State private var parts: [Part] = []
    @State private var verses = 0
    /// How many of its ayahs each surah holds, and the first row of each: the columns over the headings.
    @State private var spread: [Int: Int] = [:]
    @State private var firstRows: [Int: String] = [:]
    @State private var narrations = 0
    @State private var isLoaded = false

    #if HAS_QURAN
    @AppStorage("quranSurahSearchCompact") private var compactAyahs = false
    @State private var rowSheet: AyahRowSheetRequest?
    @State private var openedVerse: HighlightedAyahRef?
    #endif
    #if HAS_HADITH
    @AppStorage("hadithChapterSearchCompact") private var compactHadiths = false
    @State private var openedNarration: HadithListEntry?
    #endif

    private var theme: ThemeAtlas.Shelf? { ThemeAtlas.shared.shelf(shelf) }

    var body: some View {
        page
            .applyConditionalListStyle()
            .navigationTitle(theme?.title ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .openScreen(.theme, id: theme?.key ?? "")
            #if HAS_QURAN
            .listedAyahSheets($rowSheet)
            .pushDestination(item: $openedVerse) { verse in
                if let surah = QuranData.shared.surah(verse.surahID) {
                    SurahView(surah: surah, ayah: verse.ayahID)
                }
            }
            #endif
            #if HAS_HADITH
            .pushDestination(item: $openedNarration) { HadithEntryReader(entry: $0) }
            #endif
            .task { if !isLoaded { await load() } }
    }

    private var page: some View {
        ScrollViewReader { proxy in list(proxy) }
    }

    private func list(_ proxy: ScrollViewProxy) -> some View {
        List {
            Group {
                if isLoaded {
                    ResourceHeroSection(ResourceHero(
                        eyebrow: String(localized: "Theme"), systemImage: "square.grid.2x2.fill",
                        headline: theme?.title ?? "", message: "", stats: stats
                    ).folding(.message))

                    #if HAS_QURAN
                    if SurahSpread.isWorthDrawing(spread) {
                        Section {
                            SurahSpread(counts: spread, unit: { ($0 == 1 ? String(localized: "\($0) ayah") : String(localized: "\($0) ayahs")).localizedDigits }) { surah in
                                if let row = firstRows[surah] { proxy.scrollTo(row, anchor: .center) }
                            }
                        }
                    }
                    #endif

                    ForEach(parts) { part in
                        // No count beside it: a heading here is a phrase that wraps, and the card above
                        // has the totals.
                        Section(header: SectionIconHeader(part.label.localizedUppercase, icon: nil)) {
                            ForEach(part.rows) { row(for: $0) }
                        }
                    }

                    relatedSection
                } else {
                    Section { LoadingRows(symbol: "square.grid.2x2") }
                }
            }
            .themedListRowBackground()
        }
    }

    private var stats: [ResourceHeroStat] {
        var out: [ResourceHeroStat] = []
        if verses > 0 { out.append(ResourceHeroStat(verses.formatted(), String(localized: "Ayahs"))) }
        if narrations > 0 { out.append(ResourceHeroStat(narrations.formatted(), String(localized: "Hadiths"))) }
        return out
    }

    @ViewBuilder
    private func row(for row: Row) -> some View {
        switch row.passage {
        #if HAS_QURAN
        case .verse(let surah, let ayah):
            ListedAyahRow(surah: surah, ayah: ayah, compact: compactAyahs,
                          onOpen: { surahID, ayahID in openedVerse = HighlightedAyahRef(surahID: surahID, ayahID: ayahID) },
                          sheet: $rowSheet)
        #endif
        #if HAS_HADITH
        case .narration(let entry):
            HadithListRow(entry: entry, compact: compactHadiths, open: { openedNarration = entry })
        #endif
        }
    }

    @ViewBuilder
    private var relatedSection: some View {
        let related = (theme?.related ?? []).compactMap { index in
            ThemeAtlas.shared.shelf(index).map { (shelf: index, key: $0.key, title: $0.title) }
        }
        if !related.isEmpty {
            Section(header: SectionPillHeader(title: String(localized: "RELATED"), count: related.count)) {
                ForEach(related, id: \.shelf) { other in
                    OpenScreenLink(screen: .theme, id: other.key) {
                        AskAIThemePage(shelf: other.shelf)
                    } label: {
                        Text(other.title)
                            .font(.subheadline)
                    }
                }
            }
        }
    }

    /// The theme's passages as rows. The narrations' books are opened, and their words read, before
    /// the rows show, off the main thread.
    private func load() async {
        guard let theme else { isLoaded = true; return }
        #if HAS_QURAN
        await QuranData.shared.waitUntilCoreLoaded()
        #endif
        var found: [Part] = []
        var verseCount = 0, narrationCount = 0
        var held: [Int: Set<Int>] = [:], firsts: [Int: String] = [:]
        for (index, facet) in theme.facets.enumerated() {
            var rows: [Row] = []
            for member in facet.members where theme.members.indices.contains(member) {
                switch theme.members[member].passage {
                case .verse(let surahID, let ayahID):
                    #if HAS_QURAN
                    if let surah = QuranData.shared.surah(surahID), let ayah = QuranData.shared.ayah(surah: surahID, ayah: ayahID) {
                        rows.append(Row(id: "\(surahID):\(ayahID)", passage: .verse(surah, ayah)))
                        verseCount += 1
                        held[surahID, default: []].insert(ayahID)
                        if firsts[surahID] == nil { firsts[surahID] = "\(surahID):\(ayahID)" }
                    }
                    #else
                    _ = (surahID, ayahID)
                    #endif
                case .narration(let slug, let line):
                    #if HAS_HADITH
                    guard let book = HadithCatalogBook.bySlug[slug], let data = await HadithStore.shared.openOffMain(book),
                          data.hadiths.indices.contains(line) else { continue }
                    await Task.detached(priority: .userInitiated) { data.prewarmText(rows: line..<(line + 1)) }.value
                    if let entry = HadithListEntry.make([.init(slug: slug, idInBook: data.hadiths[line].idInBook)]).first {
                        rows.append(Row(id: entry.id, passage: .narration(entry)))
                        narrationCount += 1
                    }
                    #else
                    _ = (slug, line)
                    #endif
                }
            }
            if !rows.isEmpty { found.append(Part(id: index, label: facet.label, rows: rows)) }
        }
        guard !Task.isCancelled else { return }
        parts = found
        verses = verseCount
        spread = held.mapValues(\.count)
        firstRows = firsts
        narrations = narrationCount
        isLoaded = true
    }
}
#endif
