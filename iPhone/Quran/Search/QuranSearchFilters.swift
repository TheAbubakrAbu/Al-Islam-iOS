import SwiftUI

// The Quran search's row of filter buttons and its All Filters sheet. The model they edit, and the
// account of what each filter does, is QuranSearchFilterModel.swift.

#if os(iOS)
// MARK: - The filter bar

/// The row of buttons over the search results. By default the few most readers reach for (their
/// collections, Makki and Madani) plus any filter that is set; with More, every filter one tap away,
/// several at once, the words first (Match, Words, Without), as the Hadith search's row has them.
struct QuranSearchFilterBar: View {
    @Environment(\.appearance) private var appearance
    @AppStorage(SearchFilterBar.everyButtonKey) private var showsEveryButton = false
    @Binding var filters: QuranSearchFilters
    let surahs: [Surah]
    /// The search in hand is by root (the switch is on Root and the typed text is Arabic): the two
    /// rules about a word's spelling, Exact Letters and Match, step out of the row, as they leave
    /// the sheet. A root is not a spelling, and a button that changes nothing is worse than none.
    var rootInForce = false
    let onOpenSheet: () -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // Where you are and the way out of it, before anything else.
                ForEach(QuranSearchFilters.Library.allCases.filter(filters.libraries.contains)) { library in
                    LeaveCollectionChip(title: library.title, systemImage: library.systemImage) {
                        filters.libraries.remove(library)
                    }
                }

                allFiltersChip

                // First, and always in the row, so it is easy to spot (Abu, 2026-12-20: "an easy button
                // for all search filters near the beginning").
                if !rootInForce {
                    chipButton(title: SearchLetters.title, systemImage: "equal", isOn: filters.exactLetters) {
                        filters.exactLetters.toggle()
                    }
                    .accessibilityHint(SearchLetters.detail)
                }

                if filters.hasOtherSessionFilters {
                    chipButton(title: String(localized: "Reset"), systemImage: "xmark", isOn: false) {
                        filters.resetSession()
                    }
                }

                if showsEveryButton {
                    divider
                    if !rootInForce { matchMenu }
                    combineMenu
                    withoutChip
                    scopeAndLayoutChips
                } else {
                    simpleChips
                }

                divider
                chipButton(title: showsEveryButton ? String(localized: "Fewer") : String(localized: "More"),
                           systemImage: showsEveryButton ? "chevron.backward" : "ellipsis", isOn: false) {
                    showsEveryButton.toggle()
                }
                .accessibilityHint(showsEveryButton ? String(localized: "Shows only the common filters") : String(localized: "Shows every filter as a button"))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
        }
        // The keyboard first: a menu here updated over a live keyboard aborted (`endsEditingOnTouch`).
        .endsEditingOnTouch()
    }

    /// Always offered in the full row: the symbols that used to say "without" can no longer be typed.
    private var withoutChip: some View {
        chipButton(title: filters.excludedWords.isEmpty ? String(localized: "Without") : String(localized: "Without: \(filters.excludedWords.joined(separator: ", "))"),
                   systemImage: "minus.circle", isOn: !filters.excludedWords.isEmpty, action: onOpenSheet)
    }

    /// The short row: the scopes a reader knows at a glance, then any other filter that is SET (from the
    /// sheet), so it can be seen and changed where it acts. The ayah order is chosen beside the results'
    /// count since 2026-11-29 (`ResultsSortMenu`), and in the sheet.
    @ViewBuilder
    private var simpleChips: some View {
        divider
        libraryChips
        divider
        revelationChips

        if !filters.byRoot, filters.wordRule != .contains { matchMenu }
        if filters.combine != .phrase { combineMenu }
        if !filters.excludedWords.isEmpty { withoutChip }
        if !filters.juzs.isEmpty { juzMenu }
        if !filters.surahs.isEmpty { surahChip }
        if filters.lane != .all { laneMenu }
        if filters.goTo != nil { goToMenu }
    }

    /// The reader's own collections: "search my bookmarks" is the scope people reach for.
    private var libraryChips: some View {
        ForEach(QuranSearchFilters.Library.allCases.filter { !filters.libraries.contains($0) }) { library in
            chipButton(title: library.title, systemImage: library.systemImage, isOn: false) {
                filters.libraries.insert(library)
            }
        }
    }

    private var revelationChips: some View {
        ForEach(QuranSearchFilters.Revelation.allCases) { place in
            chipButton(title: place.title, systemImage: nil, isOn: filters.revelation == place) {
                filters.revelation = filters.revelation == place ? nil : place
            }
        }
    }

    @ViewBuilder
    private var scopeAndLayoutChips: some View {
        divider
        libraryChips

        divider
        revelationChips
        juzMenu
        surahChip
        laneMenu

        divider
        goToMenu

        divider
        ForEach(QuranSearchFilters.Kind.allCases) { kind in
            chipButton(title: kind.title, systemImage: kind.systemImage, isOn: filters.shows(kind)) {
                if filters.hiddenKinds.contains(kind) {
                    filters.hiddenKinds.remove(kind)
                } else if filters.hiddenKinds.count < QuranSearchFilters.Kind.allCases.count - 1 {
                    // Never the last one: a search that shows nothing reads as broken.
                    filters.hiddenKinds.insert(kind)
                }
            }
        }
    }

    private var divider: some View {
        Capsule()
            .fill(Color.secondary.opacity(0.3))
            .frame(width: 1, height: 18)
    }

    private var allFiltersChip: some View {
        Button {
            Settings.shared.hapticFeedback()
            onOpenSheet()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "slider.horizontal.3")
                if filters.activeCount > 0 {
                    Text("\(filters.activeCount)")
                        .monospacedDigit()
                }
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .foregroundStyle(filters.activeCount > 0 ? Color.white : appearance.accent)
            .background(filters.activeCount > 0 ? Capsule().fill(appearance.accent) : nil)
            .conditionalGlassEffect(useColor: filters.activeCount > 0 ? nil : 0.25, themeTint: false)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("All search filters")
    }

    /// The word rules. Root is the other side of the Word | Root switch, not a row here; while it
    /// is on, this button reads plain "Match", and choosing a rule from it is asking for the word
    /// again (`QuranSearchFilters.wordRule`).
    private var matchMenu: some View {
        let lit = !filters.byRoot && filters.wordRule != .contains
        return Menu {
            Picker("Match", selection: $filters.wordRule) {
                ForEach(QuranSearchFilters.Match.wordCases) { Text($0.title).tag($0) }
            }
        } label: {
            chipLabel(title: lit ? filters.wordRule.title : String(localized: "Match"),
                      systemImage: "character.cursor.ibeam", isOn: lit, isMenu: true)
        }
    }

    private var combineMenu: some View {
        Menu {
            Picker("Several Words", selection: $filters.combine) {
                ForEach(QuranSearchFilters.Combine.allCases) { Text($0.title).tag($0) }
            }
        } label: {
            chipLabel(title: filters.combine == .phrase ? String(localized: "Several Words") : filters.combine.title,
                      systemImage: "text.word.spacing", isOn: filters.combine != .phrase, isMenu: true)
        }
    }

    private var laneMenu: some View {
        Menu {
            Picker("Search In", selection: $filters.lane) {
                ForEach(QuranSearchFilters.Lane.allCases) { Text($0.title).tag($0) }
            }
        } label: {
            chipLabel(title: filters.lane == .all ? String(localized: "Search In") : filters.lane.title,
                      systemImage: "character.book.closed", isOn: filters.lane != .all, isMenu: true)
        }
    }

    private var goToMenu: some View {
        Menu {
            Picker("Go To", selection: $filters.goTo) {
                Text("Off").tag(QuranSearchFilters.GoTo?.none)
                ForEach(QuranSearchFilters.GoTo.allCases) { place in
                    Text(place.title).tag(QuranSearchFilters.GoTo?.some(place))
                }
            }
        } label: {
            chipLabel(title: filters.goTo.map { String(localized: "Go to \($0.title)") } ?? String(localized: "Go To"),
                      systemImage: "arrow.turn.down.right", isOn: filters.goTo != nil, isMenu: true)
        }
    }

    private var juzMenu: some View {
        Menu {
            if !filters.juzs.isEmpty {
                Button("Any Juz") { filters.juzs = [] }
            }
            // Three submenus of ten, not thirty rows in one (Abu, 2026-10-21: menus "not too long"). A
            // submenu's label counts what it holds, so a filter set inside it still shows from outside.
            ForEach(Array(stride(from: 0, to: QuranData.juzList.count, by: 10)), id: \.self) { start in
                let juzs = Array(QuranData.juzList[start..<min(start + 10, QuranData.juzList.count)])
                if let first = juzs.first, let last = juzs.last {
                    let picked = juzs.filter { filters.juzs.contains($0.id) }.count
                    Menu {
                        ForEach(juzs) { juz in
                            Toggle("Juz \(juz.id) · \(juz.displayName)", isOn: Binding(
                                get: { filters.juzs.contains(juz.id) },
                                set: { isOn in
                                    if isOn { filters.juzs.insert(juz.id) } else { filters.juzs.remove(juz.id) }
                                }
                            ))
                            // The root PaddedSwitchToggleStyle draws double-height menu rows on iOS 26.
                            .toggleStyle(.automatic)
                        }
                    } label: {
                        Label(picked > 0 ? String(localized: "Juz \(first.id)–\(last.id) (\(picked))") : String(localized: "Juz \(first.id)–\(last.id)"),
                              systemImage: picked > 0 ? "checkmark" : "square.stack.3d.up")
                    }
                }
            }
        } label: {
            chipLabel(title: Self.summary(of: filters.juzs, noun: "Juz"), systemImage: "square.stack.3d.up",
                      isOn: !filters.juzs.isEmpty, isMenu: true)
        }
        .keepingMenuOpen()
    }

    /// 114 rows are a list, not a menu: the chip opens the sheet, where the surahs are searchable.
    private var surahChip: some View {
        chipButton(title: Self.summary(of: filters.surahs, noun: "Surah"), systemImage: "book.closed",
                   isOn: !filters.surahs.isEmpty, action: onOpenSheet)
    }

    static func summary(of ids: Set<Int>, noun: String) -> String {
        let isJuz = noun == "Juz"
        switch ids.count {
        case 0: return isJuz ? String(localized: "Juz") : String(localized: "Surah")
        case 1...3:
            // The locale's digits and list comma ("الجزء ١، ٢"), as the sentence around them has.
            let list = ids.sorted().map { $0.formatted() }.joined(separator: AppLanguage.isArabicScript ? "، " : ", ")
            return isJuz ? String(localized: "Juz \(list)") : String(localized: "Surah \(list)")
        default: return isJuz ? String(localized: "\(ids.count) Juz") : String(localized: "\(ids.count) Surahs")
        }
    }

    private func chipButton(title: String, systemImage: String?, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            chipLabel(title: title, systemImage: systemImage, isOn: isOn, isMenu: false)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func chipLabel(title: String, systemImage: String?, isOn: Bool, isMenu: Bool) -> some View {
        HStack(spacing: 5) {
            if let systemImage {
                Image(systemName: systemImage)
            }
            Text(title)
                .lineLimit(1)
            if isMenu {
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
                    .opacity(0.7)
            }
        }
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .foregroundStyle(isOn ? Color.white : appearance.accent)
        .background(isOn ? Capsule().fill(appearance.accent) : nil)
        .conditionalGlassEffect(useColor: isOn ? nil : 0.25, themeTint: false)
        .contentShape(Capsule())
    }
}

/// The collection a search is held to, lit, with the ✕ that ends it: first in the row on the Quran and Hadith searches.
struct LeaveCollectionChip: View {
    @Environment(\.appearance) private var appearance
    let title: String
    let systemImage: String
    let leave: () -> Void

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            withAnimation(.easeInOut) { leave() }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                Text(title)
                    .lineLimit(1)
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
            }
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .foregroundStyle(Color.white)
            .background(Capsule().fill(appearance.accent))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityHint(Text("Searches everything again"))
        .accessibilityAddTraits(.isSelected)
        .accessibilityIdentifier("leaveCollectionSearch")
    }
}

private extension View {
    /// A multi-select menu stays open between taps where the system allows it (iOS 16.4).
    @ViewBuilder
    func keepingMenuOpen() -> some View {
        if #available(iOS 16.4, *) {
            menuActionDismissBehavior(.disabled)
        } else {
            self
        }
    }
}

// MARK: - Word or Root

/// Word or Root: the one switch at the top of every Quran search (the Quran tab's results, the
/// search inside a surah, page mode's find, and the Search Filters sheet of each). Word, the
/// default, is the typed word; Root is every word of its root (`QuranSearchFilters.byRoot`).
/// Abu, 2026-12-20: "allow me to only search just for what I searched or all roots", and
/// 2026-12-21: "shouldnt word and root also be at the top? by default word?".
struct QuranWordRootSwitch: View {
    @Binding var filters: QuranSearchFilters
    /// What is known of the typed text (`QuranRankedSearch.typedRoots`): two words read "Words",
    /// two roots "Roots". Nil (the answer for this text is still on its way) reads by `typedWords`.
    var known: QuranRankedSearch.Outcome? = nil
    /// How many words are typed (`QuranWordRootSwitch.wordCount`), for the names until `known`
    /// is in, so they do not blink between one and many on every keystroke.
    var typedWords = 1
    /// Runs after a tap changed the side, for a screen with something of its own to do then.
    var onChange: ((Bool) -> Void)? = nil
    /// Page mode's find card, where a native segmented control takes no touches
    /// (`DrawnSegmentedSwitch`): the same switch, drawn.
    var drawn = false

    private var manyWords: Bool { (known?.words ?? typedWords) > 1 }
    private var manyRoots: Bool { (known?.roots.count ?? typedWords) > 1 }

    /// The words in what was typed, operators aside.
    static func wordCount(_ text: String) -> Int {
        QuranSearchFilters.plainWords(text).split(separator: " ").count
    }

    /// Whether a screen offers the switch for what is typed: as soon as it holds Arabic letters,
    /// before anything is known of its roots. Waiting for the roots (the first rule) made the row
    /// leave and come back about 200 ms after every keystroke, and as the FIRST row of the
    /// results it pushed the whole list up and down each time (Abu, 2026-12-21: "sometimes
    /// scrolls, sometimes doesn't, sometimes smooth sometimes buggy").
    static func offered(for text: String) -> Bool {
        MorphologyStore.isBundled && text.containsArabicLetters
    }

    private func choose(_ byRoot: Bool) {
        guard byRoot != filters.byRoot else { return }
        Settings.shared.hapticFeedback()
        filters.byRoot = byRoot
        onChange?(byRoot)
    }

    var body: some View {
        if drawn {
            DrawnSegmentedSwitch(label: "Word or Root", segments: [
                .init(value: false, title: manyWords ? String(localized: "Words") : String(localized: "Word")),
                .init(value: true, title: manyRoots ? String(localized: "Roots") : String(localized: "Root"))
            ], selection: filters.byRoot, select: choose)
        } else {
            // A plain assignment: an animated selection makes the segmented indicator slide, snap
            // back and slide again (the rule at `SettingsQuranView.arabicFontPicker`).
            Picker("Word or Root", selection: Binding(get: { filters.byRoot }, set: choose)) {
                Text(manyWords ? "Words" : "Word").tag(false)
                Text(manyRoots ? "Roots" : "Root").tag(true)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }
}

/// A segmented switch drawn in SwiftUI to the native one's measure: a capsule track 32 pt tall,
/// the chosen segment a lighter capsule, equal segments. For the one place a native
/// `Picker(.segmented)` does not work: page mode's find card hangs over the page, outside the bar
/// it belongs to, and there the UIKit control never got its touches (measured 2026-12-21: the
/// SwiftUI button beside it took a tap, the two pickers took none). A segment may carry a count,
/// drawn quieter than its name. Everywhere a native one works, use the native one.
struct DrawnSegmentedSwitch<Value: Hashable>: View {
    struct Segment: Identifiable {
        let value: Value
        let title: String
        var count: Int? = nil
        /// Its count is on its way: a small turning mark in the count's place.
        var counting = false
        var id: Value { value }
    }

    let label: LocalizedStringKey
    let segments: [Segment]
    let selection: Value
    let select: (Value) -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // One text size for every segment: when the longest name would not fit its share, the
        // whole row steps down together, never one label alone.
        ViewThatFits(in: .horizontal) {
            row(.footnote)
            row(.caption)
            row(.caption2)
        }
        .padding(2)
        .background(Capsule().fill(Color.primary.opacity(0.08)))
        // As the native control: its names do not grow with the largest text sizes.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .animation(.easeOut(duration: 0.15), value: selection)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    private func row(_ font: Font) -> some View {
        EqualSegmentsLayout {
            ForEach(segments) { segment in
                let chosen = segment.value == selection
                Button {
                    if !chosen { select(segment.value) }
                } label: {
                    HStack(spacing: 4) {
                        // Both weights hold the width, so choosing a segment moves nothing.
                        ZStack {
                            Text(segment.title).fontWeight(.semibold).opacity(chosen ? 1 : 0)
                            Text(segment.title).fontWeight(.medium).opacity(chosen ? 0 : 1)
                        }
                        if let count = segment.count {
                            Text(String(count).localizedDigits)
                                .fontWeight(.medium)
                                .monospacedDigit()
                                .foregroundStyle(Color.secondary)
                        } else if segment.counting {
                            CountingMark()
                        }
                    }
                    .font(font)
                    .lineLimit(1)
                    .fixedSize()
                    // The label colours themselves, not the levels of whatever tint the bar around
                    // the switch wears (inside the find bar `.primary` came out in the accent).
                    .foregroundStyle(Color.primary)
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity)
                    .frame(height: 28)
                    .background {
                        if chosen {
                            Capsule()
                                .fill(colorScheme == .dark ? Color.white.opacity(0.22) : Color.white)
                                .shadow(color: .black.opacity(colorScheme == .dark ? 0 : 0.12), radius: 2, y: 1)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chosen ? .isSelected : [])
            }
        }
    }
}

/// A number still being counted: a small turning mark where the number will stand (Abu, 2026-12-29: "instead of
/// putting a 0 then changing out a small loading view").
struct CountingMark: View {
    var body: some View {
        ProgressView()
            .controlSize(.mini)
            .scaleEffect(0.85)
            .frame(width: 14, height: 14)
            .tint(.secondary)
            .accessibilityLabel("Searching")
    }
}

/// Equal widths across the width proposed; with none proposed, each as wide as the widest wants
/// to be, which is what lets `ViewThatFits` ask whether every name fits its share.
private struct EqualSegmentsLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ideal = subviews.map { $0.sizeThatFits(.unspecified) }
        let widest = ideal.map(\.width).max() ?? 0
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? widest * CGFloat(subviews.count)
        return CGSize(width: width, height: ideal.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let width = bounds.width / CGFloat(subviews.count)
        for (index, subview) in subviews.enumerated() {
            subview.place(at: CGPoint(x: bounds.minX + width * CGFloat(index), y: bounds.minY),
                          proposal: ProposedViewSize(width: width, height: bounds.height))
        }
    }
}

/// What the chosen side lists, in one line under the switch: the typed word, or the root by its
/// letters. A typed word the corpus gives no root (a name, a particle) is matched as typed under
/// Root, and the line says so. One line on either side, so the list under it holds still.
struct QuranWordRootCaption: View {
    let byRoot: Bool
    let known: QuranRankedSearch.Outcome?
    /// As on the switch: how many words are typed, until `known` is in.
    var typedWords = 1

    var body: some View {
        if !byRoot {
            Text((known?.words ?? typedWords) > 1 ? "The words you typed." : "The word you typed.")
        } else if let known {
            let letters = known.roots.compactMap { MorphologyStore.shared.root(id: $0)?.letters }
            let unrooted = known.rootless.map { "\u{201C}\($0)\u{201D}" }.formatted(.list(type: .and))
            if letters.isEmpty {
                Text("No root is known for \(unrooted). Matched as typed.")
            } else if known.rootless.isEmpty {
                Text(letters.count == 1 ? "Every word from the root \(letters[0])."
                                        : "Every word from the roots \(letters.formatted(.list(type: .and))).")
            } else {
                Text(letters.count == 1 ? "Every word from the root \(letters[0]). \(unrooted) has no root and is matched as typed."
                                        : "Every word from the roots \(letters.formatted(.list(type: .and))). \(unrooted) has no root and is matched as typed.")
            }
        } else {
            Text("Every word from the same root.")
        }
    }
}

/// The whole-Quran engines, asked from INSIDE the reader: the search inside a surah and page
/// mode's find answer a Root search, and the find its Quran scope, from the same root search and
/// exact scan the Quran tab runs, so the three never disagree on what a word's root holds. Each
/// call waits for the ayah index (built on the first ask), hands the engine its immutable
/// snapshot on the main actor and runs it detached, as `QuranView`'s own fetchers do.
enum ReaderQuranSearch {
    @MainActor
    private static func snapshot() async -> QuranData.VerseSearchSnapshot? {
        let quranData = QuranData.shared
        quranData.ensureVerseSearchIndex()
        if !quranData.isVerseSearchReady {
            for await ready in quranData.$isVerseSearchReady.values where ready { break }
        }
        guard !Task.isCancelled else { return nil }
        return quranData.verseSearchSnapshot()
    }

    /// What the corpus knows of the typed Arabic words' roots: whether the switch is offered, and
    /// what its caption names.
    static func typedRoots(_ words: String) async -> QuranRankedSearch.Outcome? {
        guard MorphologyStore.isBundled, words.containsArabicLetters, let snapshot = await snapshot() else { return nil }
        let scan = Task.detached(priority: .userInitiated) {
            QuranRankedSearch.typedRoots(words, snapshot: snapshot)
        }
        return await withTaskCancellationHandler {
            await scan.value
        } onCancel: {
            scan.cancel()
        }
    }

    /// Root: every ayah holding a word of each typed word's root, in the mushaf's order, with the
    /// words that answered by place (`Outcome.rowWords`). `surah` keeps it to one surah.
    static func roots(_ words: String, filters: QuranSearchFilters, surah: Int? = nil) async -> QuranRankedSearch.Outcome? {
        guard MorphologyStore.isBundled, let snapshot = await snapshot() else { return nil }
        let anyWord = filters.combine == .anyWord
        let without = filters.excludedWords
        let scope = surah.map { QuranSearchScope(surahs: [$0], ranges: [], lane: .all) }
        let scan = Task.detached(priority: .userInitiated) {
            QuranRankedSearch.rootSearch(words, snapshot: snapshot, anyWord: anyWord, without: without, scope: scope,
                                         ranked: false, limit: .max)
        }
        return await withTaskCancellationHandler {
            await scan.value
        } onCancel: {
            scan.cancel()
        }
    }

    /// The exact scan over the whole Quran, in the mushaf's order: page mode's Quran scope.
    static func scan(_ term: String, lane: QuranSearchFilters.Lane, letters: SearchLetters?) async -> [VerseIndexEntry] {
        guard let snapshot = await snapshot() else { return [] }
        let scope: QuranSearchScope? = lane == .all && letters == nil
            ? nil : QuranSearchScope(surahs: nil, ranges: [], lane: lane, letters: letters)
        let scan = Task.detached(priority: .userInitiated) {
            snapshot.search(term: term, limit: .max, offset: 0, scope: scope)
        }
        return await withTaskCancellationHandler {
            await scan.value
        } onCancel: {
            scan.cancel()
        }
    }
}

// MARK: - The search settings kit
//
// The parts every search's settings sheet is built from: the Quran's here, the Hadith tab's
// (HadithSearchFilters.swift) and the Islam tab's (IslamSearchFilters.swift), so the three read as one
// screen with different content (Abu, 2026-12-20: "change search settings all over ... make things
// easy to understand"). The rows are the Settings pages' own (Design Grammar section 8b): a chip,
// a title and where the row stands, with a menu for a short choice, a switch, and a door for a list
// that needs its own page. The grammar itself is Design Grammar section 14.

/// One page of a search's settings: the sheet's first page, or the page behind one of its doors.
struct SearchSettingsPage<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    init(_ title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    var body: some View {
        List {
            Group {
                content()
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A door on a search settings page: the chip, the title, what is chosen behind it in gray, and the
/// chevron. The value is what makes the first page readable at a glance: every filter says where
/// it stands without being opened.
struct SearchSettingsDoor<Destination: View>: View {
    let title: String
    let systemImage: String
    let tint: Color
    let value: String
    @ViewBuilder let destination: () -> Destination

    var body: some View {
        NavigationLink(destination: LazyDestination(build: destination)) {
            SettingsRowLabel(title: title, systemImage: systemImage, tint: tint, value: value)
        }
    }
}

/// A short choice made in place: the chip and the title, then the chosen value in the accent with
/// its up and down chevrons, and the choices in a menu. The Settings pages' `SettingsMenuRow` to the
/// eye, but the value is drawn here and not by a menu `Picker`: over the glass of a sheet at its half
/// height iOS 26 draws a picker's value in white and only its chevrons in the tint (measured
/// 2026-12-21: white at the medium detent, the accent at the large one, the same sheet), and half
/// height is how these sheets open. A white value reads as plain text, not as "choose here".
struct SearchSettingsMenuRow<Selection: Hashable, Options: View>: View {
    let title: String
    let systemImage: String
    let tint: Color
    /// The chosen option's own name.
    let value: String
    @Binding var selection: Selection
    @ViewBuilder let options: () -> Options

    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(_ title: String, systemImage: String, tint: Color, value: String,
         selection: Binding<Selection>, @ViewBuilder options: @escaping () -> Options) {
        self.title = title
        self.systemImage = systemImage
        self.tint = tint
        self.value = value
        self._selection = selection
        self.options = options
    }

    var body: some View {
        Menu {
            Picker(title, selection: hapticBinding) {
                options()
            }
        } label: {
            Group {
                // Under the title at the accessibility sizes, as iOS Settings stacks a row there.
                if dynamicTypeSize.isAccessibilitySize {
                    SearchSettingsStackedRow(title: title, systemImage: systemImage, tint: tint) {
                        chosen(.leading)
                    }
                } else {
                    HStack(spacing: 12) {
                        SettingsControlLabel(title: title, systemImage: systemImage, chipTint: tint)
                        Spacer(minLength: 8)
                        chosen(.trailing)
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityElement(children: .combine)
    }

    private func chosen(_ alignment: TextAlignment) -> some View {
        HStack(spacing: 4) {
            Text(value)
                .multilineTextAlignment(alignment)
            Image(systemName: "chevron.up.chevron.down")
                .font(.footnote.weight(.semibold))
                .accessibilityHidden(true)
        }
        .foregroundStyle(appearance.accent)
    }

    /// A haptic on every real change, written plainly: a picker's binding never carries an animation.
    private var hapticBinding: Binding<Selection> {
        Binding(
            get: { selection },
            set: { newValue in
                guard newValue != selection else { return }
                Settings.shared.hapticFeedback()
                selection = newValue
            }
        )
    }
}

/// A row with its value in place (a menu, a field) at the accessibility sizes: the chip, then the
/// title with the value under it and starting where the title starts, the way a door
/// (`SettingsRowLabel`) stacks there. Under the chip instead, the value read as a row of its own.
struct SearchSettingsStackedRow<Value: View>: View {
    let title: String
    let systemImage: String
    let tint: Color
    @ViewBuilder let value: () -> Value

    var body: some View {
        HStack(spacing: 12) {
            AccentIconChip(systemImage: systemImage, tint: tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title.localizedDigits)
                    .foregroundColor(.primary)
                value()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One choice on a page behind a door: its name, a line saying what it does, and a check.
struct SearchSettingsOption: View {
    let title: String
    var detail: String? = nil
    let isOn: Bool
    let action: () -> Void

    @Environment(\.appearance) private var appearance

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundStyle(.primary)
                    if let detail, !detail.isEmpty {
                        QuotedArabicText(detail.localizedDigits, .caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isOn ? appearance.accent : Color.secondary.opacity(0.5))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Without: the chip and the title, with the words to leave out typed at the row's trailing edge,
/// the way iOS Settings sets a field beside its name. Under the title at the accessibility sizes.
struct SearchSettingsWithoutRow: View {
    @Binding var text: String
    let tint: Color

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let title = String(localized: "Without")
    private let systemImage = "minus.circle.fill"

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            SearchSettingsStackedRow(title: title, systemImage: systemImage, tint: tint) {
                field
            }
        } else {
            HStack(spacing: 12) {
                SettingsControlLabel(title: title, systemImage: systemImage, chipTint: tint)
                    .layoutPriority(1)
                field
                    .multilineTextAlignment(.trailing)
            }
        }
    }

    private var field: some View {
        TextField("Words to leave out", text: $text)
            .autocorrectionDisabled(true)
            .textInputAutocapitalization(.never)
    }
}

/// Exact Letters (`SearchLetters`), the same switch on every search.
struct SearchSettingsLettersRow: View {
    @Binding var isOn: Bool
    let tint: Color

    var body: some View {
        SettingsToggle(SearchLetters.title, systemImage: "equal", chipTint: tint, isOn: $isOn)
    }
}

/// Under a search that found nothing with Exact Letters on: why, and the one tap that lets the search read
/// other spellings again. The mushaf writes many words its own way (ٱلصَّلَوٰة), so the everyday spelling can
/// come up empty for a word the Quran is full of.
struct ExactLettersOffRow: View {
    @Environment(\.appearance) private var appearance
    @Binding var isOn: Bool
    /// The mushaf's own spellings are the reason only where the mushaf is what was searched.
    var searchesQuran = false

    var body: some View {
        if isOn {
            VStack(alignment: .leading, spacing: 8) {
                QuotedArabicText(searchesQuran
                                 ? String(localized: "\(SearchLetters.title) is on, and the mushaf writes some words its own way: الصلاة is ٱلصَّلَوٰة there.")
                                 : String(localized: "\(SearchLetters.title) is on, so another spelling of the word does not count."), .footnote)
                    .foregroundStyle(.secondary)
                Button {
                    Settings.shared.hapticFeedback()
                    isOn = false
                } label: {
                    Label(String(localized: "Turn Off \(SearchLetters.title)"), systemImage: "equal")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(appearance.accent)
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 4)
        }
    }
}

/// The lines under a WORDS card: what the chosen Match does, then what Exact Letters does, then
/// anything the search adds. One line for each, so a reader learns a choice by making it (Design
/// Grammar 8c: a footer reads the chosen value) and not from a page of every choice at once.
struct SearchSettingsWordsFooter: View {
    let match: String
    var more: [String] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            QuotedArabicText(match.localizedDigits, .footnote)
            QuotedArabicText(String(localized: "\(SearchLetters.title) keeps every letter as you typed it: أن does not find ان, and ة does not find ه."), .footnote)
            ForEach(more, id: \.self) { Text($0) }
        }
    }
}

/// The red row that closes a search settings page.
struct SearchSettingsReset: View {
    let title: String
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Section {
            Button(role: .destructive) {
                Settings.shared.hapticFeedback()
                action()
            } label: {
                Text(title)
                    .frame(maxWidth: .infinity)
            }
            .disabled(!isEnabled)
        }
    }
}

/// OPEN ON, the one preference the Quran and the Hadith searches share: which list leads when both
/// the words and the meaning answered.
struct SearchSettingsOpenOnSection: View {
    @AppStorage(SearchFilterBar.aiFirstKey) private var opensOnAI = false
    let keywordDetail: String
    let aiDetail: String
    let footer: String

    var body: some View {
        Section {
            SearchSettingsOption(title: String(localized: "Keyword Results"), detail: keywordDetail, isOn: !opensOnAI) {
                opensOnAI = false
            }
            SearchSettingsOption(title: String(localized: "AI Results"), detail: aiDetail, isOn: opensOnAI) {
                opensOnAI = true
            }
        } header: {
            Text("OPEN ON")
        } footer: {
            Text(footer)
        }
    }
}

/// THE ROW OVER THE RESULTS, the other preference the two searches share: how many of the filters
/// stand as buttons over the results.
struct SearchSettingsButtonRowSection: View {
    @AppStorage(SearchFilterBar.everyButtonKey) private var showsEveryButton = false
    let footer: String

    var body: some View {
        Section {
            SettingsToggle(String(localized: "Every Filter as a Button"),
                           caption: String(localized: "The row over the results shows all of these, not only the common ones"),
                           isOn: $showsEveryButton)
        } header: {
            Text("THE ROW OVER THE RESULTS")
        } footer: {
            Text(footer)
        }
    }
}

/// What a door says is chosen behind it.
enum SearchSettingsValue {
    /// Nothing narrowed: the door leaves everything in.
    static var all: String { String(localized: "All") }

    /// "All" while every one of `total` shows, else "3 of 5".
    static func shown(_ shown: Int, of total: Int) -> String {
        shown >= total ? all : String(localized: "\(shown) of \(total)")
    }

    /// "All" with nothing picked, the one or two picked by name, else "3 Chosen".
    static func picked(_ names: [String]) -> String {
        switch names.count {
        case 0: return all
        case 1, 2: return names.joined(separator: AppLanguage.isArabicScript ? "\u{060C} " : ", ")
        default: return String(localized: "\(names.count) Chosen")
        }
    }
}

// MARK: - The filter sheet

/// The Quran search's settings (Abu, 2026-12-20: "change search settings all over ... make things easy
/// to understand"). It was one page of fifteen sections and some forty captioned rows, every choice
/// of every filter spelled out at once. Now the first page is a dozen rows in three cards, each
/// saying where it stands: the WORDS (how what was typed is matched), WHERE TO LOOK, and the
/// RESULTS. The long lists (the juz, the surahs, the result sections) and the rarely used (Go To,
/// which list a search opens on) are one door down, where each choice keeps its line of explanation.
/// Nothing was removed.
struct QuranSearchFilterSheet: View {
    @Environment(\.appearance) private var appearance
    @Binding var filters: QuranSearchFilters
    let surahs: [Surah]
    /// Inside one surah or page only the filters that shape the words apply: the WORDS card alone.
    var inReader = false

    private let tint = SettingsTint.quran

    var body: some View {
        SheetNavigationContainer {
            SearchSettingsPage(String(localized: "Search Filters")) {
                wordsSection
                if !inReader {
                    whereSection
                    resultsSection
                    MoreOptionsSection(caption: String(localized: "Go To, which results open first, the row of buttons"), tint: tint) {
                        QuranSearchMoreOptionsPage(filters: $filters)
                    }
                }
                SearchSettingsReset(title: String(localized: "Reset All Filters"), isEnabled: filters.activeCount > 0) {
                    filters = QuranSearchFilters()
                }
            }
            .sheetDismissToolbar()
        }
        .tint(appearance.accent)
    }

    /// Word or Root first, the same switch that heads the results (Abu, 2026-12-21: "shouldnt word
    /// and root also be at the top? by default word?"), then the WORDS card. Match and Exact
    /// Letters are rules for a word's letters, so they leave the card while Root is on.
    @ViewBuilder
    private var wordsSection: some View {
        Section {
            QuranWordRootSwitch(filters: $filters)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
        } footer: {
            QuotedArabicText(String(localized: "Word finds what you typed. Root finds every word from the same root: العلم also finds يعلمون and عليم."), .footnote)
        }

        Section {
            if !filters.byRoot {
                SearchSettingsMenuRow(String(localized: "Match"), systemImage: "character.cursor.ibeam", tint: tint,
                                value: filters.wordRule.title,
                                selection: $filters.wordRule) {
                    ForEach(QuranSearchFilters.Match.wordCases) { Text($0.title).tag($0) }
                }
                SearchSettingsLettersRow(isOn: $filters.exactLetters, tint: tint)
            }
            SearchSettingsMenuRow(String(localized: "Several Words"), systemImage: "text.word.spacing", tint: tint,
                            value: filters.combine.title,
                            selection: $filters.combine) {
                ForEach(QuranSearchFilters.Combine.allCases) { Text($0.title).tag($0) }
            }
            SearchSettingsWithoutRow(text: $filters.excluded, tint: tint)
            SearchSettingsMenuRow(String(localized: "Search In"), systemImage: "character.book.closed.fill", tint: tint,
                            value: filters.lane.title,
                            selection: $filters.lane) {
                ForEach(QuranSearchFilters.Lane.allCases) { Text($0.title).tag($0) }
            }
        } header: {
            Text("WORDS")
        } footer: {
            if !filters.byRoot {
                SearchSettingsWordsFooter(match: filters.wordRule.detail)
            }
        }
    }

    private var whereSection: some View {
        Section {
            ForEach(QuranSearchFilters.Library.allCases) { library in
                SettingsToggle(library.title, systemImage: library.systemImage, chipTint: tint, isOn: Binding(
                    get: { filters.libraries.contains(library) },
                    set: { isOn in
                        if isOn { filters.libraries.insert(library) } else { filters.libraries.remove(library) }
                    }
                ))
            }
            SearchSettingsMenuRow(String(localized: "Revelation"), systemImage: "mappin.and.ellipse", tint: tint,
                            value: filters.revelation?.title ?? String(localized: "Makki and Madani"),
                            selection: $filters.revelation) {
                Text("Makki and Madani").tag(QuranSearchFilters.Revelation?.none)
                ForEach(QuranSearchFilters.Revelation.allCases) { place in
                    Text(place.title).tag(QuranSearchFilters.Revelation?.some(place))
                }
            }
            SearchSettingsDoor(title: String(localized: "Juz"), systemImage: "square.stack.3d.up.fill", tint: tint,
                               value: filters.juzs.isEmpty ? SearchSettingsValue.all : QuranSearchFilterBar.summary(of: filters.juzs, noun: "Juz")) {
                QuranSearchJuzPage(filters: $filters)
            }
            SearchSettingsDoor(title: String(localized: "Surahs"), systemImage: "book.closed.fill", tint: tint, value: surahValue) {
                QuranSearchSurahsPage(filters: $filters, surahs: surahs)
            }
        } header: {
            Text("WHERE TO LOOK")
        } footer: {
            Text("Bookmarks and Favorites keep a search to your own. With nothing typed, they list everything in them.")
        }
    }

    /// One chosen surah by its name; more as "Surah 2, 18" and then a count, the filter row's own summary.
    private var surahValue: String {
        if filters.surahs.isEmpty { return SearchSettingsValue.all }
        if filters.surahs.count == 1, let id = filters.surahs.first, let surah = surahs.first(where: { $0.id == id }) {
            return surah.displayName
        }
        return QuranSearchFilterBar.summary(of: filters.surahs, noun: "Surah")
    }

    private var resultsSection: some View {
        Section {
            SearchSettingsMenuRow(String(localized: "Order"), systemImage: "arrow.up.arrow.down", tint: tint,
                            value: filters.sort.title,
                            selection: $filters.sort) {
                ForEach(QuranSearchFilters.Sort.allCases) { Text($0.title).tag($0) }
            }
            SearchSettingsDoor(title: String(localized: "Show"), systemImage: "eye.fill", tint: tint,
                               value: SearchSettingsValue.shown(QuranSearchFilters.Kind.allCases.filter(filters.shows).count,
                                                                of: QuranSearchFilters.Kind.allCases.count)) {
                QuranSearchShowPage(filters: $filters)
            }
        } header: {
            Text("RESULTS")
        } footer: {
            Text("Remembered between searches.")
        }
    }
}

/// Behind Juz: the thirty, any number of them.
private struct QuranSearchJuzPage: View {
    @Environment(\.appearance) private var appearance
    @Binding var filters: QuranSearchFilters

    var body: some View {
        SearchSettingsPage(String(localized: "Juz")) {
            Section {
                // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different height on
                // each self-sizing pass, which iOS 26 traps on.
                SummaryTileGrid(columns: 6, spacing: 8) {
                    ForEach(QuranData.juzList) { juz in
                        let isOn = filters.juzs.contains(juz.id)
                        Button {
                            Settings.shared.hapticFeedback()
                            if isOn { filters.juzs.remove(juz.id) } else { filters.juzs.insert(juz.id) }
                        } label: {
                            Text("\(juz.id)")
                                .font(.subheadline.weight(.semibold))
                                .monospacedDigit()
                                .frame(maxWidth: .infinity, minHeight: 36)
                                .foregroundStyle(isOn ? Color.white : appearance.accent)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(isOn ? appearance.accent : appearance.accent.opacity(0.12))
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Juz \(juz.id)")
                        .accessibilityAddTraits(isOn ? .isSelected : [])
                    }
                }
                .padding(.vertical, 4)
            } footer: {
                Text(filters.juzs.isEmpty ? String(localized: "Tap any number of juz to search inside them only.")
                                          : String(localized: "Searching inside \(QuranSearchFilterBar.summary(of: filters.juzs, noun: "Juz"))."))
            }

            if !filters.juzs.isEmpty {
                Section {
                    Button("Clear \(filters.juzs.count) Chosen") {
                        Settings.shared.hapticFeedback()
                        filters.juzs = []
                    }
                }
            }
        }
    }
}

/// Behind Surahs: the 114, with a field to find one.
private struct QuranSearchSurahsPage: View {
    @Binding var filters: QuranSearchFilters
    let surahs: [Surah]

    @State private var query = ""

    private var matching: [Surah] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return surahs }
        return QuranData.shared.filteredSurahs(for: trimmed, countQuery: nil)
    }

    var body: some View {
        SearchSettingsPage(String(localized: "Surahs")) {
            Section {
                TextField("Find a surah", text: $query)
                    .autocorrectionDisabled(true)
                if !filters.surahs.isEmpty {
                    Button("Clear \(filters.surahs.count) Chosen") {
                        Settings.shared.hapticFeedback()
                        filters.surahs = []
                    }
                }
            } footer: {
                Text("Ayah results come from the chosen surahs only.")
            }

            Section {
                ForEach(matching, id: \.id) { surah in
                    SearchSettingsOption(title: surah.numberedName, detail: surah.displayMeaning,
                                         isOn: filters.surahs.contains(surah.id)) {
                        if filters.surahs.contains(surah.id) {
                            filters.surahs.remove(surah.id)
                        } else {
                            filters.surahs.insert(surah.id)
                        }
                    }
                }
            }
        }
    }
}

/// Behind Show: which kinds of result a search lists.
private struct QuranSearchShowPage: View {
    @Binding var filters: QuranSearchFilters

    var body: some View {
        SearchSettingsPage(String(localized: "Show")) {
            Section {
                ForEach(QuranSearchFilters.Kind.allCases) { kind in
                    SearchSettingsOption(title: kind.title, detail: kind.detail, isOn: filters.shows(kind)) {
                        if filters.hiddenKinds.contains(kind) {
                            filters.hiddenKinds.remove(kind)
                        } else if filters.hiddenKinds.count < QuranSearchFilters.Kind.allCases.count - 1 {
                            // Never the last one: a search that lists nothing reads as broken.
                            filters.hiddenKinds.insert(kind)
                        }
                    }
                }
            } footer: {
                Text("Which kinds of result a search lists. Remembered between searches.")
            }
        }
    }
}

/// Behind More Options: what few searches need. Go To, which list a search opens on, and how much
/// of the row of buttons over the results shows.
private struct QuranSearchMoreOptionsPage: View {
    @Binding var filters: QuranSearchFilters

    var body: some View {
        SearchSettingsPage(String(localized: "More Options")) {
            Section {
                SearchSettingsOption(title: String(localized: "Off"), detail: String(localized: "A number offers its surah, page and juz together"),
                                     isOn: filters.goTo == nil) {
                    filters.goTo = nil
                }
                ForEach(QuranSearchFilters.GoTo.allCases) { place in
                    SearchSettingsOption(title: place.title, detail: String(localized: "\(place.placeholder). Typed: \(place.rawValue) 5"),
                                         isOn: filters.goTo == place) {
                        filters.goTo = place
                    }
                }
            } header: {
                Text("GO TO")
            } footer: {
                Text(String(localized: "Reads what you type as one kind of place. Counting from the end works everywhere: -1 is the last.").localizedDigits)
            }

            SearchSettingsOpenOnSection(
                keywordDetail: String(localized: "The ayahs carrying your words, closest match first"),
                aiDetail: String(localized: "The ayahs closest in meaning, found on this device"),
                footer: String(localized: "When both answer a search, one switch chooses between them. This is the side it starts on. For the Hadith search too."))

            SearchSettingsButtonRowSection(
                footer: String(localized: "Off, the row keeps to your collections and Makki and Madani, plus any filter set here. The More button in the row does the same. For the Hadith search too."))
        }
    }
}
#endif
