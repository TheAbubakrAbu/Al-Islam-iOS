import SwiftUI

// The search inside the reader, one for the list and the pages (Abu, 2026-12-24: "For list search have it be the
// same as page ... the difference is page by default is page and list by default is surah"). What it asks, how far
// it reaches, the card over its field, and the "Go to" rows live here; each reader keeps what it does with the
// answer (the pages turn to a match, the list lists them). Until then the list had a row of filter chips and a
// button that left the reader for the Quran tab.

#if os(iOS)
/// How far the reader's search reaches: the page on screen, the surah, or the whole Quran. One switch
/// (`ReaderFindCard`) names all three, each with how many matches it holds. Pages open on Page, the list on Surah.
enum ReaderFindScope: Hashable {
    case page, surah, quran

    var name: String {
        switch self {
        case .page: return String(localized: "Page")
        case .surah: return String(localized: "Surah")
        case .quran: return String(localized: "Quran")
        }
    }

    var symbol: String {
        switch self {
        case .page: return "doc"
        case .surah: return "book.closed"
        case .quran: return "books.vertical"
        }
    }

    /// The field's own words while it is empty.
    var placeholder: String {
        switch self {
        case .page: return String(localized: "Search this page")
        case .surah: return String(localized: "Search this surah")
        case .quran: return String(localized: "Search the whole Quran")
        }
    }
}

/// What the reader asks the whole-Quran engines (`ReaderQuranSearch`), as one value for `.task(id:)`:
/// the root search when the switch is on Root, else the exact scan, and the typed words' roots for
/// naming the switch. Empty = nothing to ask.
struct ReaderWideAsk: Equatable {
    /// The typed Arabic words, for their roots.
    var words = ""
    var byRoot = false
    /// The exact scan's term (the filters folded in), or empty when no scan is wanted.
    var term = ""
    var lane = QuranSearchFilters.Lane.all
    var letters: SearchLetters?
    var anyWord = false
    var without = ""
    var riwayah = ""

    var isEmpty: Bool { words.isEmpty && term.isEmpty }

    init() {}

    /// The ask for a text and its filters. `scans`: the exact scan is wanted.
    init(text: String, filters: QuranSearchFilters, riwayah: String?, scans: Bool) {
        let compiled = filters.compile(text)
        guard !compiled.navigation.isEmpty else { return }
        let arabic = compiled.semantic.containsArabicLetters
        self.riwayah = riwayah ?? ""
        if let root = compiled.root {
            words = root
            byRoot = true
            anyWord = filters.combine == .anyWord
            without = filters.excluded
        } else {
            words = arabic ? compiled.semantic : ""
            if scans {
                term = compiled.exact
                lane = arabic ? .all : filters.lane
                letters = filters.letters(for: text)
            }
        }
    }
}

/// The engines' answer: every match in the Quran, in the mushaf's order. Under Root each ayah
/// also names the words that answered, by their place in it (`Outcome.rowWords`), which the reader
/// lights where they stand.
struct ReaderWideFind {
    var ask = ReaderWideAsk()
    var refs: [HighlightedAyahRef] = []
    /// By `QuranSearchScope.key(surah:ayah:)`.
    var words: [Int: [Int]] = [:]
    /// Counts the answers that have landed: the memos' key, cheaper than comparing the lists.
    var stamp = 0

    /// Asks the engines. Nil when they could not answer (cancelled by a newer ask).
    @MainActor
    static func answer(to ask: ReaderWideAsk, filters: QuranSearchFilters) async -> (find: ReaderWideFind, roots: QuranRankedSearch.Outcome?)? {
        var find = ReaderWideFind(ask: ask)
        var roots: QuranRankedSearch.Outcome?
        if ask.byRoot {
            guard let outcome = await ReaderQuranSearch.roots(ask.words, filters: filters) else { return nil }
            find.refs = outcome.hits.map { HighlightedAyahRef(surahID: $0.surah, ayahID: $0.ayah) }
            for hit in outcome.hits {
                if let places = outcome.rowWords[hit.id] {
                    find.words[QuranSearchScope.key(surah: hit.surah, ayah: hit.ayah)] = places
                }
            }
            roots = outcome
        } else {
            if !ask.term.isEmpty {
                find.refs = await ReaderQuranSearch.scan(ask.term, lane: ask.lane, letters: ask.letters)
                    .map { HighlightedAyahRef(surahID: $0.surah, ayahID: $0.ayah) }
            }
            if !ask.words.isEmpty { roots = await ReaderQuranSearch.typedRoots(ask.words) }
        }
        return Task.isCancelled ? nil : (find, roots)
    }
}

/// How many matches each scope holds. Nil where there is nothing to say yet.
struct ReaderFindCounts {
    var page: Int?
    var surah: Int?
    var quran: Int?
    /// The scopes whose count is still on its way.
    var counting: Set<ReaderFindScope> = []

    subscript(scope: ReaderFindScope) -> Int? {
        switch scope {
        case .page: return page
        case .surah: return surah
        case .quran: return quran
        }
    }
}

// MARK: - The card

/// The search's choices, in ONE card over the field (Abu, 2026-12-21: "make mushaf search better
/// whether searching on page or surah or global"). Where: the scope switch, with the filters
/// button that opens the Search Filters sheet. What: Word or Root, once Arabic is typed.
struct ReaderFindCard: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    @Binding var filters: QuranSearchFilters
    let text: String
    /// The typed words' roots, once known (`ReaderWideFind.answer`).
    let roots: QuranRankedSearch.Outcome?
    let scopes: [ReaderFindScope]
    let scope: ReaderFindScope
    let counts: ReaderFindCounts?
    let openFilters: () -> Void
    let choose: (ReaderFindScope) -> Void

    private let settings = Settings.shared

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                filtersButton
                // Drawn, not a native segmented `Picker`: over the page the card hangs outside the bar,
                // and a native one took no touches there (`DrawnSegmentedSwitch`).
                DrawnSegmentedSwitch(label: "Where to Search",
                                     segments: scopes.map { .init(value: $0, title: $0.name, count: counts?[$0],
                                                                  counting: counts?.counting.contains($0) ?? false) },
                                     selection: scope, select: choose)
            }
            // As soon as Arabic is typed, never waiting on the roots: a row that arrives late grows
            // the card under the finger (`QuranWordRootSwitch.offered`).
            if QuranWordRootSwitch.offered(for: text) {
                QuranWordRootSwitch(filters: $filters, known: roots,
                                    typedWords: QuranWordRootSwitch.wordCount(text), drawn: true)
            }
        }
        .padding(8)
        .conditionalGlassEffect(rectangle: true)
    }

    /// The door to the Search Filters sheet (Match, Several Words, Without, Search In, and Word or
    /// Root): the filter row's own first button, with how many filters are set.
    private var filtersButton: some View {
        let active = filters.activeCount
        return Button {
            settings.hapticFeedback()
            openFilters()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "slider.horizontal.3")
                if active > 0 {
                    Text("\(active)")
                        .monospacedDigit()
                }
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 12)
            .frame(height: 32)
            .foregroundStyle(active > 0 ? Color.white : settings.accentColor.color)
            .background(Capsule().fill(active > 0 ? settings.accentColor.color : settings.accentColor.color.opacity(0.14)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("All search filters")
        .accessibilityIdentifier("readerFindFilters")
    }
}

/// Which match this is of how many, and the two ways on, in one piece of glass between the field and its ✕: the
/// same control in the list and on the page, there from the first letter, keyboard up or down (Abu, 2026-12-29:
/// "I can't see back and forward buttons when searching in surahview or page").
struct ReaderFindStepper: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    /// The match in hand, counted from 1; 0 before the first step.
    let current: Int
    let count: Int
    /// The matches are still being looked for: a turning mark in place of a "0/0" that is about to change.
    var counting = false
    /// The arrows alone: select mode's, where the title counts the ayahs picked.
    var arrowsOnly = false
    /// -1 is the match before, 1 the one after.
    let step: (Int) -> Void

    var body: some View {
        HStack(spacing: 0) {
            if !arrowsOnly { place }
            button(-1, "chevron.up", "Previous match", id: "findPrevious")
            button(1, "chevron.down", "Next match", id: "findNext")
        }
        .foregroundStyle(Settings.shared.accentColor.color)
        .padding(.leading, arrowsOnly ? 4 : 12)
        .padding(.trailing, 4)
        .conditionalGlassEffect()
    }

    private var place: some View {
        Text(verbatim: "\(current)/\(count)")
            .font(.footnote.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(count == 0 ? .secondary : .primary)
            // One line, at its own width: squeezed in landscape it broke into "0", "/", "0".
            .lineLimit(1)
            .fixedSize()
            // It keeps the number's room, so the field beside it holds still.
            .opacity(counting ? 0 : 1)
            .overlay { if counting { CountingMark() } }
            .padding(.trailing, 2)
            .accessibilityLabel(counting ? Text("Searching") : Text("Match \(current) of \(count)"))
    }

    private func button(_ by: Int, _ symbol: String, _ label: LocalizedStringKey, id: String) -> some View {
        Button { step(by) } label: {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                // Beside select mode's bar they are as tall as it is: the row's height.
                .frame(width: arrowsOnly ? 36 : 32, height: arrowsOnly ? nil : 50)
                .frame(maxHeight: arrowsOnly ? .infinity : nil)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(count == 0 || counting)
        .opacity(count == 0 || counting ? 0.4 : 1)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }
}

/// A phone in landscape: the card's choices in ONE chip, a menu (`pop-up-buttons.md`: a pop-up
/// button "when space is limited"). The field's row there is about 240 pt, and the switch, the
/// filters button and the field did not fit it together: the field was squeezed to nothing and the
/// bar ran off the screen (measured 2026-12-21). The chip is the scope's own symbol (its name would
/// cost the field a third of what is left); its menu holds the scopes by name with their counts,
/// Word or Root, and the door to the filters.
struct ReaderFindMenu: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    @Binding var filters: QuranSearchFilters
    let text: String
    let scopes: [ReaderFindScope]
    let scope: ReaderFindScope
    /// Counted only when the menu opens.
    let counts: () -> ReaderFindCounts?
    let openFilters: () -> Void
    let choose: (ReaderFindScope) -> Void

    private let settings = Settings.shared

    var body: some View {
        Menu {
            let counts = counts()
            MenuChoiceRows(
                String(localized: "Where to Search"),
                choices: scopes.map { scope in
                    MenuChoice(scope, counts?[scope].map { "\(scope.name) (\($0))".localizedDigits } ?? scope.name,
                               systemImage: scope.symbol)
                },
                selection: scope, choose: choose
            )
            if QuranWordRootSwitch.offered(for: text) {
                MenuChoiceRows(String(localized: "Word or Root"), choices: [
                    MenuChoice(false, String(localized: "Word"), systemImage: "character.ar"),
                    MenuChoice(true, String(localized: "Root"), systemImage: "arrow.branch"),
                ], selection: filters.byRoot) { filters.byRoot = $0 }
            }
            Button(action: openFilters) {
                Label("Search Filters", systemImage: "slider.horizontal.3")
            }
        } label: {
            Image(systemName: scope == .page ? "doc.text" : scope.symbol)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(settings.accentColor.color)
                .frame(width: 50, height: 50)
                .contentShape(Circle())
                .conditionalGlassEffect(circle: true)
        }
        // The keyboard first: a menu whose label changes over a live keyboard aborted (`endsEditingOnTouch`).
        .endsEditingOnTouch()
        .accessibilityLabel("Where to Search")
        .accessibilityValue(scope.name)
    }
}

// MARK: - The rows over it

/// One way on, over the card: "Go to Al-Baqarah 2:255", a wider scope, the matches as a list. On glass, since
/// it sits over the reader's text.
struct ReaderFindLink: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.caption)
                // A second line rather than smaller words (Abu, 2026-12-10: "it's chopped").
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .foregroundColor(Settings.shared.accentColor.color)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .conditionalGlassEffect(rectangle: true)
        }
        .buttonStyle(.plain)
    }
}

/// A typed place rather than a word: "2:255", "Baqarah 255", "٢:٢٥٥", or a surah by name.
struct ReaderReference: Identifiable {
    let surah: Surah
    /// Nil: the surah itself.
    let ayahID: Int?
    /// The mushaf page it opens on.
    let page: Int?

    @MainActor init(surah: Surah, ayahID: Int?, qiraah: String?) {
        self.surah = surah
        self.ayahID = ayahID
        page = ayahID.map { MushafPagination.page(of: $0, in: surah, qiraah: qiraah) } ?? surah.pageStart ?? surah.ayahs.first?.page
    }

    var id: String { "\(surah.id):\(ayahID ?? 0)" }

    /// "Go to 14. Ibrahim (Page 255)", "Go to Al-Baqarah 2:255 (Page 42)": the number with the name, as everywhere, so "14" and
    /// "ibrahim" are answered the same way, and where in the mushaf it opens (Abu, 2027-01-01: "Should we also mention page too?").
    var title: String {
        let place = ayahID.map { "\(surah.displayName) \(surah.id):\($0)".localizedDigits } ?? surah.numberedName
        guard let page else { return String(localized: "Go to \(place)") }
        let named = String(localized: "\(place) (\(String(localized: "Page \(page)")))")
        return String(localized: "Go to \(named)")
    }

    /// The places the text can mean, brought to both readers from the Quran tab's `getSurahAndAyah`
    /// lanes: "2:255", "Baqarah:255", "Baqarah 255", Arabic numerals, and every English surah spelling
    /// `resolveSurahIdentifier` knows. A bare surah name resolves to the surah alone; a bare NUMBER
    /// offers the ayah in the surah on screen first ("255" while reading al-Baqarah) and the surah
    /// with that number second, so "2" can mean 2:2 here or Surah al-Baqarah without the reader losing
    /// either. The text matches keep working beside them.
    @MainActor static func places(in text: String, reading scope: Surah?, qiraah: String?, quranData: QuranData) -> [ReaderReference] {
        let raw = QuranData.referenceText(text)
        guard !raw.isEmpty else { return [] }

        // An ayah the DISPLAYED riwayah numbers: checked against Hafs, "2:286" passed in Warsh (285
        // ayahs in al-Baqarah) and landed on the surah's first page with a non-existent ayah marked
        // (Quality Guide A6).
        func exists(_ surahID: Int, _ ayahID: Int) -> Bool {
            quranData.ayah(surah: surahID, ayah: ayahID)?.existsInQiraah(qiraah, surahID: surahID) ?? false
        }

        // Western AND Arabic-Indic/Eastern digits - `applyingTransform(.toLatin)` does not touch
        // digits, so the mapping is explicit (the same lane the list's `arabicToEnglishNumber` covers).
        func number(_ token: String) -> Int? {
            if let n = Int(token) { return n }
            // Every script's digits (Bangla, Hindi, Tamil and Malayalam too, 2026-12-25).
            return Int(token.normalizingArabicIndicDigitsToWestern)
        }

        // "S:A" - surah by name or number before the colon, ayah number after it.
        let colonParts = raw.split(separator: ":").map { String($0).trimmingCharacters(in: .whitespaces) }
        if colonParts.count == 2 {
            guard let surah = quranData.resolveSurahIdentifier(colonParts[0]),
                  let ayah = number(colonParts[1]),
                  exists(surah.id, ayah) else { return [] }
            return [ReaderReference(surah: surah, ayahID: ayah, qiraah: qiraah)]
        }
        guard colonParts.count == 1 else { return [] }

        // A bare number: this surah's ayah first, the surah with that number second.
        if let n = number(raw) {
            var places: [ReaderReference] = []
            if let scope, exists(scope.id, n) {
                places.append(ReaderReference(surah: scope, ayahID: n, qiraah: qiraah))
            }
            if (1...114).contains(n), let surah = quranData.surah(n) {
                places.append(ReaderReference(surah: surah, ayahID: nil, qiraah: qiraah))
            }
            return places
        }

        // "Baqarah 255" - the colon form with a space, since that's how it gets typed half the time.
        let words = raw.split(separator: " ").map(String.init)
        if words.count >= 2, let ayah = number(words[words.count - 1]),
           let surah = quranData.resolveSurahIdentifier(words.dropLast().joined(separator: " ")),
           exists(surah.id, ayah) {
            return [ReaderReference(surah: surah, ayahID: ayah, qiraah: qiraah)]
        }

        // A bare surah name: offer the surah itself. Requiring a resolvable name keeps ordinary
        // word searches from sprouting a bogus jump row. PLAINLY named: the resolver alone accepts any
        // run of letters inside any alias, which offered al-Hijr (also called ربما) for the word رب.
        if let surah = quranData.resolveSurahIdentifier(raw), quranData.plainlyNames(raw, surah: surah) {
            return [ReaderReference(surah: surah, ayahID: nil, qiraah: qiraah)]
        }
        return []
    }
}
#endif
