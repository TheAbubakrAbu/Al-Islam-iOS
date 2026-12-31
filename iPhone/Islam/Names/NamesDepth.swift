#if os(iOS)
import SwiftUI

// The depth behind each of the 99 Names: a browsing theme (nine groups), the Arabic root, a short
// explanation with a concrete illustration, one line on what believing the name asks of a person,
// and every place the Quran names it, with the word tinted in the ayah. The authored copy is
// Tilawa's (Jamil Hammoudeh, with permission); the occurrences are located in this app's own Hafs
// text from the name's own references. Built by Scripts/build_names_details.py into
// Resources/Data/Islam/NamesDetails.json.xz.

struct NameDepth {
    struct Verse: Identifiable {
        let surah: Int
        let ayah: Int
        /// 0-based token index of the name's word in the raw Hafs text, -1 when the verse carries
        /// the attribute in another form (a verb, a plural) and nothing is tinted.
        let tokenStart: Int
        let tokenCount: Int

        var id: String { "\(surah):\(ayah)" }
        var tokens: [Int] { tokenStart >= 0 ? Array(tokenStart..<(tokenStart + tokenCount)) : [] }
    }

    let theme: String
    let root: String
    let explanation: String
    let living: String
    let verses: [Verse]
}

final class NamesDetailsStore: @unchecked Sendable {
    static let shared = NamesDetailsStore()

    struct Theme: Identifiable, Equatable {
        let id: String
        let label: String
    }

    static var packURL: URL? {
        Bundle.main.url(forResource: "NamesDetails", withExtension: "json.xz", subdirectory: "Data/Islam")
            ?? Bundle.main.url(forResource: "NamesDetails", withExtension: "json.xz", subdirectory: "Islam")
            ?? Bundle.main.url(forResource: "NamesDetails", withExtension: "json.xz")
    }

    static let isBundled: Bool = packURL != nil

    private let lock = NSLock()
    private var loaded: (themes: [Theme], names: [Int: NameDepth])?
    private var loadFailed = false
    private var loading = false

    /// Flips on the main thread when the pack has parsed: the chips row observes it, so the Names
    /// list body never parses the pack itself (Tilawa Guide, Phase 6 step 6).
    final class Readiness: ObservableObject {
        @Published fileprivate(set) var isLoaded = false
    }
    let readiness = Readiness()

    private init() {}

    /// Parses off-main, once; the Names screen kicks it as it appears.
    func prewarm() {
        guard Self.isBundled else { return }
        lock.lock()
        let already = loaded != nil
        let needed = loaded == nil && !loadFailed && !loading
        if needed { loading = true }
        lock.unlock()
        if already, !readiness.isLoaded {
            // Parsed by another path (the widget writer's detached build reads the depth directly):
            // the flag still has to flip for the observers that wait on it.
            DispatchQueue.main.async { self.readiness.isLoaded = true }
            return
        }
        guard needed else { return }
        DispatchQueue.global(qos: .utility).async {
            _ = self.library()
            self.lock.lock()
            self.loading = false
            self.lock.unlock()
            DispatchQueue.main.async { self.readiness.isLoaded = true }
        }
    }

    /// The themes when the pack is in memory, else nil (and the parse is kicked): for bodies.
    var themesIfLoaded: [Theme]? {
        lock.lock()
        let loaded = loaded
        let failed = loadFailed
        lock.unlock()
        if let loaded { return loaded.themes }
        if failed { return [] }
        prewarm()
        return nil
    }

    private func library() -> (themes: [Theme], names: [Int: NameDepth])? {
        lock.lock()
        if let loaded { lock.unlock(); return loaded }
        if loadFailed { lock.unlock(); return nil }
        lock.unlock()
        let parsed = Self.load()
        lock.lock(); defer { lock.unlock() }
        if let loaded { return loaded }
        if let parsed {
            loaded = parsed
            return parsed
        }
        loadFailed = true
        return nil
    }

    var themes: [Theme] { library()?.themes ?? [] }

    func detail(_ number: Int) -> NameDepth? { library()?.names[number] }

    func themeLabel(_ id: String) -> String {
        themes.first { $0.id == id }?.label ?? id.capitalized
    }

    private static func load() -> (themes: [Theme], names: [Int: NameDepth])? {
        PackTrace.measure("NamesDetails") { () -> (result: (themes: [Theme], names: [Int: NameDepth])?, bytes: Int) in
            guard let url = packURL, let blob = try? Data(contentsOf: url),
                  let json = SolidPack.xzDecompress(blob) else { return (nil, 0) }
            return (parse(json), json.count)
        }
    }

    private static func parse(_ json: Data) -> (themes: [Theme], names: [Int: NameDepth])? {
        guard let root = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any],
              let rows = root["names"] as? [String: [String: Any]] else { return nil }
        let themes = (root["themes"] as? [[String: Any]] ?? []).compactMap { row -> Theme? in
            guard let id = row["id"] as? String, let label = row["label"] as? String else { return nil }
            return Theme(id: id, label: label)
        }
        var names: [Int: NameDepth] = [:]
        for (key, row) in rows {
            guard let number = Int(key) else { continue }
            let verses = (row["verses"] as? [[Int]] ?? []).compactMap { parts -> NameDepth.Verse? in
                guard parts.count == 4 else { return nil }
                return NameDepth.Verse(surah: parts[0], ayah: parts[1], tokenStart: parts[2], tokenCount: parts[3])
            }
            names[number] = NameDepth(theme: row["theme"] as? String ?? "",
                                      root: row["root"] as? String ?? "",
                                      explanation: row["explanation"] as? String ?? "",
                                      living: row["living"] as? String ?? "",
                                      verses: verses)
        }
        return names.isEmpty ? nil : (themes, names)
    }
}

// MARK: - Theme chips

/// The nine ways to browse the 99: a row of chips over the list, one lit at a time.
struct NameThemeChips: View {
    @ObservedObject private var readiness = NamesDetailsStore.shared.readiness
    @Binding var active: String?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(String(localized: "All"), id: nil)
                // Nil until the pack has parsed off-main; `readiness` re-evaluates this row then.
                ForEach(NamesDetailsStore.shared.themesIfLoaded ?? []) { theme in
                    // The pack's English label (the theme's id stays the filter): translated to show.
                    chip(theme.label.localizedDisplay, id: theme.id)
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func chip(_ label: String, id: String?) -> some View {
        let lit = active == id
        return Button {
            Settings.shared.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.2)) { active = id }
        } label: {
            Text(label)
        }
        .buttonStyle(.accentChip(filled: lit))
        .accessibilityAddTraits(lit ? .isSelected : [])
    }
}

// MARK: - The name's page

/// One name in full: the hero, its theme and root, what it means, what living by it asks, the
/// other names it goes by, and every verse that names it, the word tinted.
struct NameDetailView: View {
    @Environment(\.appearance) private var appearance
    #if HAS_QURAN
    @ObservedObject private var quranData = QuranData.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    /// The verses' sheet host (`ListedAyahRow`): the ⋯ menu's and the hold's sheets.
    @State private var rowSheet: AyahRowSheetRequest?
    /// The verse a tap opens in the reader. Pushed from state, not by a `NavigationLink` around the
    /// row: a link takes every tap in its row, the ⋯ and the ▶ included (`one-link-per-list-row`).
    @State private var openedVerse: HighlightedAyahRef?
    /// The name's root, its page opened from the chip under the name.
    @State private var openedRoot: Int?
    #endif

    let name: NameOfAllah
    /// True when presented as a sheet (the Names list's "More about this name"), which is the only
    /// case that needs its own Done button - a pushed copy gets the stack's back button.
    var isSheet: Bool = false

    private var accent: Color { appearance.accent }
    private var depth: NameDepth? { NamesDetailsStore.shared.detail(name.number) }

    var body: some View {
        let _ = RenderCounter.hit("NameDetailView")
        List {
            Group {
                heroSection

                if let depth {
                    if !depth.explanation.isEmpty {
                        Section(header: Text("WHAT IT MEANS")) {
                            SelectableProse(text: depth.explanation)
                                .leftToRightContent()
                                .padding(.vertical, 2)
                        }
                    }
                    if !depth.living.isEmpty {
                        // The article kit's callout (Abu, 2026-10-03), its title standing in for the
                        // section header it replaced. `paragraphs:` draws the text verbatim through
                        // `Text.islamText`, so Highlight Allah still paints it (the plain init reads
                        // markdown).
                        Section {
                            ArticleCallout(paragraphs: [depth.living], title: String(localized: "Living by It"), systemImage: "figure.walk")
                                .articleCardRow()
                        }
                    }
                }

                if !name.desc.isEmpty || !name.otherNames.isEmpty {
                    Section(header: Text("ALSO KNOWN AS")) {
                        VStack(alignment: .leading, spacing: 8) {
                            if !name.desc.isEmpty {
                                Text.islamText(name.desc, highlightAllah: appearance.highlightAllahIslam)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .leftToRightContent()
                            }
                            if !name.otherNames.isEmpty {
                                FlowLayoutView(spacing: 6) {
                                    ForEach(name.otherNames, id: \.self) { other in
                                        Text(other)
                                            .font(.caption.weight(.semibold))
                                            .foregroundColor(accent)
                                            .padding(.horizontal, 9)
                                            .padding(.vertical, 4)
                                            .background(ChipShape(.caption).fill(accent.opacity(0.12)))
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }

                versesSection
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "namesOfAllah")
        #if os(iOS)
        // Share Name, the sheet its row and its tile open.
        .pageBarShare(PageShare(link: .name(name.number), title: name.transliteration),
                      action: { ShareScreen.present(NameShareSheet(name: name)) })
        #endif
        .navigationTitle(name.transliteration)
        .navigationBarTitleDisplayMode(.inline)
        // The house X, not a text "Done" (Abu, 2026-09-18): every sheet dismisses the same way.
        .sheetDismissToolbarIf(isSheet)
        #if HAS_QURAN
        .listedAyahSheets($rowSheet)
        .pushDestination(item: $openedVerse) { verse in
            if let surah = quranData.surah(verse.surahID) {
                SurahView(surah: surah, ayah: verse.ayahID)
            }
        }
        #if os(iOS)
        .pushDestination(item: $openedRoot) { id in
            RootOccurrencesView(title: String(localized: "Root \(MorphologyStore.shared.root(id: id)?.letters ?? "")"),
                                locations: MorphologyStore.shared.occurrences(ofRoot: id), rootID: id)
        }
        #endif
        #endif
    }

    private var heroSection: some View {
        Section {
            VStack(spacing: 8) {
                Text(String(localized: "\(name.number) of 99").localizedDigits)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)

                Text.islamArabic(name.displayArabicName, highlightAllah: appearance.highlightAllahIslam)
                    .font(appearance.useFontArabic ? Font.arabic(appearance.islamArabicFontName, size: 48) : .system(size: 42, weight: .semibold))
                    .arabicFontDesign(custom: appearance.useFontArabic && appearance.islamArabicFontName != Settings.systemArabicFontName)
                    .foregroundColor(accent)
                    .multilineTextAlignment(.center)
                    .softShadow(color: accent.opacity(0.22), radius: 12)
                    .padding(.top, 4)

                Text(name.transliteration)
                    .font(.title3.weight(.bold))

                Text.islamText(name.meaning, highlightAllah: appearance.highlightAllahIslam)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .leftToRightContent()

                if let depth {
                    HStack(spacing: 8) {
                        chip(NamesDetailsStore.shared.themeLabel(depth.theme).localizedDisplay, systemImage: "square.grid.2x2")
                        if !depth.root.isEmpty { rootChip(depth.root) }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(LinearGradient(colors: [accent.opacity(0.16), accent.opacity(0.05)],
                                         startPoint: .top, endPoint: .bottom))
            )
            .padding(.vertical, 2)
        }
    }

    /// The name's root, a door to the root's own page: what it means, its words and its ayahs. The meaning is not
    /// written here: it is the language's, and what the name says of Allah is the section below.
    @ViewBuilder
    private func rootChip(_ letters: String) -> some View {
        let label = String(localized: "Root \(letters)")
        #if HAS_QURAN && os(iOS)
        if let id = RootMeaningStore.shared.id(ofLetters: letters) {
            Button {
                Settings.shared.hapticFeedback()
                openedRoot = id
            } label: {
                chip(label, systemImage: nil, opens: true)
            }
            .buttonStyle(.plain)
        } else {
            chip(label, systemImage: nil)
        }
        #else
        chip(label, systemImage: nil)
        #endif
    }

    private func chip(_ text: String, systemImage: String?, opens: Bool = false) -> some View {
        HStack(spacing: 4) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.caption2.weight(.semibold))
            }
            Text(text)
                .font(.caption.weight(.semibold))
            if opens {
                Image(systemName: "chevron.forward")
                    .font(.caption2.weight(.semibold))
            }
        }
        .foregroundColor(accent)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .frame(maxHeight: .infinity)
        .background(ChipShape(.caption).fill(accent.opacity(0.12)))
    }

    @ViewBuilder
    private var versesSection: some View {
        let verses = depth?.verses ?? []
        Section {
            if verses.isEmpty {
                EmptyStateView("The Quran carries this attribute in other wordings rather than in this exact name.", symbol: "book")
            } else {
                #if HAS_QURAN
                // The surah and the ayah are found HERE, not by an `if let` in the row: a row that
                // may be nothing is one the List has to build to count (see `OneRow`).
                let found = verses.compactMap { verse in
                    quranData.surah(verse.surah).flatMap { surah in
                        quranData.ayah(surah: verse.surah, ayah: verse.ayah).map { (verse: verse, surah: surah, ayah: $0) }
                    }
                }
                // The reader's own row, the name painted in the accent: the ⋯ and the hold carry
                // Share, Copy, Tafsir and the rest, as in the Quran tab. A tap opens the ayah.
                ForEach(found, id: \.verse.id) { match in
                    ListedAyahRow(surah: match.surah, ayah: match.ayah,
                                  caption: match.verse.tokens.isEmpty ? String(localized: "Named in another form here") : nil,
                                  markedWords: match.verse.tokens,
                                  onOpen: { surahID, ayahID in openedVerse = HighlightedAyahRef(surahID: surahID, ayahID: ayahID) },
                                  sheet: $rowSheet)
                }
                #else
                // Without the Quran text (Al-Adhan) there is no verse to print or reader to open, so the
                // names are cited by reference alone.
                ForEach(verses) { verse in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Quran \("\(verse.surah):\(verse.ayah)".localizedDigits)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(accent)
                        if verse.tokens.isEmpty {
                            Text("Named in another form here")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 2)
                }
                #endif
            }
        } header: {
            SectionPillHeader(title: String(localized: "IN THE QURAN"), count: verses.count)
        } footer: {
            // The page keeps five at most, chosen by hand: Al-Hakim alone closes 91 ayahs beside another name.
            if verses.count >= 3 {
                Text("Some of the āyahs with this name. The Quran may say it many more times.")
            }
        }
    }
}

/// The door from a name's row into its page: "More about this name", which opens the name's depth
/// as a SHEET rather than pushing it (Abu, 2026-09-18).
///
/// A push was the bug as much as the style: the expanded row already carries a hidden
/// `NavigationLink` for "View First Found", and SwiftUI fires EVERY link in a List row on a tap, so
/// one tap here opened both screens (the depth, with the ayah stacked behind it). A sheet takes the
/// second link out of the row entirely, which is what actually fixes it - and the chevron goes with
/// the push, since a sheet does not lead anywhere deeper.
struct NameDetailLink: View {
    @Environment(\.appearance) private var appearance
    let name: NameOfAllah

    @State private var showsDetail = false

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            showsDetail = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "text.book.closed")
                    .font(.caption.weight(.semibold))
                Text("More about this name")
                    .font(.caption.weight(.semibold))
                Spacer()
            }
            .foregroundColor(appearance.accent)
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .contentShape(Rectangle())
            .conditionalGlassEffect(useColor: 0.2, chip: .caption)
        }
        .buttonStyle(.plain)
        .padding(.top, 6)
        .sheet(isPresented: $showsDetail) {
            SheetNavigationContainer {
                NameDetailView(name: name, isSheet: true)
            }
            .smallMediumSheetPresentation()
        }
    }
}
#endif
