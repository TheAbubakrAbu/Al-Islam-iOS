import SwiftUI

// The screens built on `LetterTraits` (ArabicLetterTraits.swift): the Letter Families index, one
// family's page, the tajweed profile every letter page carries, and the sound-alike comparison.
// Compiled for the Watch too, like the rest of the alphabet.

// MARK: - Doors

/// Where a tap on one of these screens leads. Letter tiles sit many to a List row, and a row may hold
/// only ONE NavigationLink (every link in a row fires on any tap), so tiles are Buttons that write
/// one of these and the List owns a single destination: `arabicDoorDestination`.
enum ArabicDoor {
    case letter(LetterData)
    case family(LetterFamily)
    case axes(title: String, axes: [LetterAxis])
    case families
    case soundAlikes
    case quiz
    case readingTest
    /// The reading topics: Explore tiles since 2026-09-22, link rows of their own before that.
    /// Baa on Haa and Laam Alif left the shelf again the same day (Abu: "take baa on haa and laam
    /// alif and put it after special letters") - they are shapes, not a study tool, so they are rows
    /// under the letters they are made of.
    case tashkeel
    /// The table of which mark a letter carries when nothing else says: its own tile since
    /// 2026-09-22 ("then have it be tashkeel then put default tashkeel then basic grammar"), still
    /// reachable from the Tashkeel table's own page.
    case defaultTashkeel
    case baaHaa
    case laamAlif
    case basics
    /// Any page of the topic catalogue, by its id: the alphabet's shelves and the Arabic Grammar
    /// resource's grid (2026-11-30). `ArabicTopicDestination` maps the id to the screen.
    case topic(String)
}

extension LetterTraits {
    /// The alphabet's own record of a letter, by its glyph.
    static func letterData(for glyph: String) -> LetterData? {
        standardArabicLetters.first { $0.letter == glyph } ?? otherArabicLetters.first { $0.letter == glyph }
    }
}

private struct ArabicDoorDestination: ViewModifier {
    @Binding var door: ArabicDoor?
    /// The door last opened, kept so the page being popped still has content while it slides away
    /// (the binding is already nil by then).
    @State private var lastDoor: ArabicDoor?
    /// The screens open down to HERE. A `navigationDestination` page takes its environment from the
    /// navigation stack, not from the view that declared it, so without handing these on a letter
    /// opened from a tile arrived believing nothing was open above it, and its link back to the page
    /// it came from stayed live (measured: Qalqalah topic, qaaf tile, "Learn the Qalqalah Rule").
    /// A classic NavigationLink's destination does inherit them, which is why links never needed this.
    @Environment(\.openScreens) private var openScreens
    @Environment(\.openScreenInstances) private var openScreenInstances

    private var isPresented: Binding<Bool> {
        Binding(
            get: { door != nil },
            set: { if !$0 { door = nil } }
        )
    }

    func body(content: Content) -> some View {
        Group {
            if #available(iOS 16.0, watchOS 9.0, *) {
                // Lazy, as in `PushDestination`: the door's screen is built when the push shows it.
                content.navigationDestination(isPresented: isPresented) { LazyDestination { destination } }
            } else {
                content.background(
                    NavigationLink(isActive: isPresented) { destination } label: { EmptyView() }
                        .opacity(0)
                )
            }
        }
        .onChange(of: door != nil) { open in
            if open { lastDoor = door }
        }
    }

    private var destination: some View {
        page
            .environment(\.openScreens, openScreens)
            .environment(\.openScreenInstances, openScreenInstances)
    }

    @ViewBuilder
    private var page: some View {
        switch door ?? lastDoor {
        case .letter(let letter): ArabicLetterView(letterData: letter)
        case .family(let family): LetterFamilyView(family: family)
        case .axes(let title, let axes): LetterFamiliesView(title: title, axes: axes)
        // The catalogue's pages open through its one switch, whichever door: there each one carries
        // its Share Link (`PageShare.arabicTopic`).
        case .families: ArabicTopicDestination(id: "families")
        case .soundAlikes: ArabicTopicDestination(id: "soundAlikes")
        case .quiz: quizDestination
        case .readingTest: readingTestDestination
        case .tashkeel: ArabicTopicDestination(id: "tashkeel")
        case .defaultTashkeel: ArabicTopicDestination(id: "defaultTashkeel")
        case .baaHaa: ArabicTopicDestination(id: "baaHaa")
        case .laamAlif: ArabicTopicDestination(id: "laamAlif")
        case .basics: ArabicTopicDestination(id: "basics")
        case .topic(let id): ArabicTopicDestination(id: id)
        case nil: EmptyView()
        }
    }

    /// The quiz is a phone screen: it wants a two-by-two answer grid the watch has no room for.
    @ViewBuilder
    private var quizDestination: some View {
        #if os(iOS)
        ArabicTopicDestination(id: "quiz")
        #else
        EmptyView()
        #endif
    }

    /// The Reading Test is a phone screen for the same reason, and its files are in the phone target only.
    @ViewBuilder
    private var readingTestDestination: some View {
        #if os(iOS)
        ArabicTopicDestination(id: "readingTest")
        #else
        EmptyView()
        #endif
    }
}

extension View {
    /// The ONE destination a screen's letter tiles and chips share. Attach it to the List: a lazy
    /// row's own destination never fires.
    func arabicDoorDestination(_ door: Binding<ArabicDoor?>) -> some View {
        modifier(ArabicDoorDestination(door: door))
    }
}

// MARK: - Shared pieces

/// An Arabic term or letter in the Islam tab's Arabic face.
private struct TraitArabicText: View {
    @Environment(\.appearance) private var appearance

    let text: String
    let base: CGFloat
    let style: Font.TextStyle

    var body: some View {
        Text(text)
            .font(appearance.useFontArabic ? appearance.islamArabicFont(base: base, relativeTo: style) : .system(style))
            .arabicFontDesign(custom: appearance.useFontArabic && appearance.islamUsesCustomArabicFace)
    }
}

/// The same face for a `Text` that is already built (a header's Arabic, a family's name), so the
/// Arabic on these pages stops falling back to the system font beside letters drawn in the reader's
/// face (Abu, 2026-12-09: "Let's not use basic font if using uthmani/indopak/others in Arabic
/// alphabet and other places"). Under Basic it changes nothing: the caller's own `.font`, set
/// outside this modifier, still applies.
struct IslamArabicFaceModifier: ViewModifier {
    @Environment(\.appearance) private var appearance

    let base: CGFloat
    let style: Font.TextStyle

    @ViewBuilder
    func body(content: Content) -> some View {
        if appearance.useFontArabic {
            content
                .font(appearance.islamArabicFont(base: base, relativeTo: style))
                .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
        } else {
            content
        }
    }
}

extension View {
    /// Arabic in the Islam tab's face at `base` points relative to `style`; see `IslamArabicFaceModifier`.
    func islamArabicFace(base: CGFloat, relativeTo style: Font.TextStyle) -> some View {
        modifier(IslamArabicFaceModifier(base: base, style: style))
    }

    /// A short label that is one of a row or board of equals (the names under a grid's glyphs, the
    /// readings under a table's columns): on the phone it takes up to `lines` lines and never shrinks
    /// on its own, since a per-label shrink set "Dhaal" smaller than "Baa" beside it (Abu, 2026-12-10:
    /// "it's chopped"). The Watch's tiles are too narrow to wrap even one word, so there it keeps the
    /// lines and the shrink it always had.
    @ViewBuilder
    func wrapOnPhone(lines: Int = 2, watchLines: Int = 1, watchScale: CGFloat = 0.5) -> some View {
        #if os(watchOS)
        self.lineLimit(watchLines)
            .minimumScaleFactor(watchScale)
        #else
        self.lineLimit(lines)
            .fixedSize(horizontal: false, vertical: true)
        #endif
    }
}

/// One letter as a small tile: the glyph over its name. The family pages, the Tajweed topic pages
/// and the comparison page all draw their letters with it.
struct LetterGlyphTile: View {
    @Environment(\.appearance) private var appearance

    let letter: LetterData
    /// This page's own letter, or the one being spoken: drawn filled.
    var isLit: Bool = false
    /// Already open further up the stack: drawn dimmed, and its button does nothing.
    var isDimmed: Bool = false
    var tint: Color? = nil

    var body: some View {
        let color = tint ?? appearance.accent
        VStack(spacing: 1) {
            Group {
                if letter.isNonArabicScriptLetter {
                    // The Quran faces have no glyph for the letters Persian and Urdu added: they drew a dot.
                    Text(letter.letter).font(WatchMetric.pick(Font.title2, watch: Font.caption))
                } else {
                    TraitArabicText(text: letter.letter, base: WatchMetric.pick(26, watch: 21), style: .title2)
                }
            }
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.4)

            Text(letter.transliteration)
                .font(WatchMetric.pick(Font.caption2.weight(.semibold), watch: Font.footnote))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                // Two words take two lines on the watch ("hamza on alif" was cut to "hamza on...").
                .wrapOnPhone(watchLines: letter.transliteration.contains(" ") ? 2 : 1, watchScale: 0.7)
        }
        // A grid row's tiles one height, whichever name takes two lines.
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, WatchMetric.pick(appearance.useFontArabic ? 4 : 8, watch: 2))
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(color.opacity(isLit ? 0.24 : 0.09))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isLit ? color : .clear, lineWidth: 1.5)
        )
        .opacity(isDimmed ? 0.4 : 1)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(letter.transliteration)
    }
}

/// A family's letters as tappable tiles, all in one List row. Each opens that letter's page through
/// the parent's door, except a letter whose page is already open above this one.
struct LetterTileStrip: View {
    @Environment(\.openScreenInstances) private var openInstances
    @ObservedObject private var speech = ArabicSpeech.shared

    let letters: [String]
    /// The letter whose page this strip sits on, if it sits on one.
    var current: String? = nil
    var tint: Color? = nil
    let onOpen: (LetterData) -> Void

    #if os(watchOS)
    private static let tileMinimum: CGFloat = 42
    #else
    private static let tileMinimum: CGFloat = 60
    #endif

    private func isOpen(_ glyph: String) -> Bool {
        openInstances.contains(OpenScreenInstance(screen: .arabicLetter, id: glyph))
    }

    var body: some View {
        // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different height on each
        // self-sizing pass, which iOS 26 traps on.
        // Right to left, as the alphabet's grids all run: the family's first letter on the right.
        SummaryTileGrid(adaptiveMinimum: Self.tileMinimum, spacing: WatchMetric.pick(8, watch: 4), rightToLeft: true) {
            ForEach(letters, id: \.self) { glyph in
                if let letter = LetterTraits.letterData(for: glyph) {
                    let open = isOpen(glyph)
                    Button {
                        guard !open else { return }
                        Settings.shared.hapticFeedback()
                        onOpen(letter)
                    } label: {
                        LetterGlyphTile(
                            letter: letter,
                            isLit: glyph == current || speech.currentText == letter.name,
                            isDimmed: open && glyph != current,
                            tint: tint
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(open ? String(localized: "You are already on this letter's page") : String(localized: "Opens the letter"))
                }
            }
        }
        .padding(.vertical, WatchMetric.pick(4, watch: 0))
        .watchBareRow()
    }
}

/// The header of a letters section: the title, the count, and a Listen pill that says every letter's
/// name in turn (nothing, where the device has no Arabic voice).
private struct LettersHeader: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var speech = ArabicSpeech.shared

    let title: String
    let letters: [String]

    private var names: [String] { letters.compactMap { LetterTraits.letterData(for: $0)?.name } }

    var body: some View {
        SectionHeaderLine(title) {
            CountPill(count: letters.count)

            if speech.isAvailable, !names.isEmpty {
                Image(systemName: speech.isSpeakingQueue ? "stop.fill" : "speaker.wave.2.fill")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(appearance.accent)
                    .frame(width: SectionPillHeader.pillHeight, height: SectionPillHeader.pillHeight)
                    .contentSurface(circle: true)
                    .onTapGesture {
                        Settings.shared.hapticFeedback()
                        if speech.isSpeakingQueue { speech.stop() } else { speech.speakAll(names) }
                    }
                    .accessibilityLabel(speech.isSpeakingQueue ? String(localized: "Stop") : String(localized: "Hear every letter's name"))
                    .accessibilityAddTraits(.isButton)
            }
        }
    }
}

/// One line of a letter's profile or of the families index: an icon tile, the family in English and
/// in Arabic, and what it means underneath.
struct LetterTraitRow: View {
    @Environment(\.appearance) private var appearance

    let systemImage: String
    var tint: Color? = nil
    /// A small line over the title saying which question the row answers ("After noon sakinah").
    var lead: String? = nil
    let title: String
    let arabic: String
    let caption: String
    /// A line of Arabic under the caption: the family's letters on the index, the surah openings on
    /// a letter's page.
    var letters: [String] = []

    private var titleText: some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundColor(.primary)
    }

    private var arabicText: some View {
        TraitArabicText(text: arabic, base: 18, style: .body)
            .foregroundColor(tint ?? appearance.accent)
    }

    /// The Arabic term under the English one: the layout that always fits.
    private var stackedHeading: some View {
        VStack(alignment: .leading, spacing: 1) {
            titleText.fixedSize(horizontal: false, vertical: true)
            arabicText
        }
    }

    /// The Arabic term sits opposite the English one when the two fit on a line, and under it when
    /// they do not. It is never shrunk or cut to make room: a long rule name used to squeeze it down
    /// to an unreadable stub with an ellipsis.
    ///
    /// Phone only. A watch face has no room for the pair side by side, and `ViewThatFits` with two
    /// children does not back-deploy there: the Watch target warned that the builder's tuple content
    /// only conforms to View from watchOS 26 and "may crash on earlier versions of the OS".
    @ViewBuilder
    private var heading: some View {
        #if os(iOS)
        if #available(iOS 16.0, *) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    titleText
                    Spacer(minLength: 8)
                    arabicText
                }

                stackedHeading
            }
        } else {
            stackedHeading
        }
        #else
        stackedHeading
        #endif
    }

    #if os(watchOS)
    /// The wrist's row: the term in both languages beside its chip, the question over it, the family's
    /// letters opposite the Arabic term where they fit, and the sentence under them at the row's full
    /// width, three lines of it: the family's page has the rest.
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let lead {
                Text(lead)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(alignment: .center, spacing: 6) {
                AccentIconChip(systemImage: systemImage, tint: tint, size: 30)

                if letters.isEmpty {
                    BesideOrBelow(spacing: 4) {
                        rowTitle
                    } value: {
                        rowArabic
                    }
                } else {
                    VStack(alignment: .leading, spacing: 0) {
                        rowTitle
                        BesideOrBelow(spacing: 6, lineSpacing: 0) {
                            rowArabic
                        } value: {
                            rowLetters
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            if !caption.isEmpty {
                Text(caption)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .lineLimit(3)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    private var rowTitle: some View {
        Text(title)
            .font(.caption2.weight(.semibold))
            .foregroundColor(.primary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var rowArabic: some View {
        TraitArabicText(text: arabic, base: 14, style: .footnote)
            .foregroundColor(tint ?? appearance.accent)
    }

    /// White, so the letters and the term's name do not read as one Arabic phrase.
    private var rowLetters: some View {
        TraitArabicText(text: letters.joined(separator: "\u{2002}"), base: 15, style: .footnote)
            .foregroundColor(.primary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .environment(\.layoutDirection, .rightToLeft)
    }
    #else
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AccentIconChip(systemImage: systemImage, tint: tint, size: 30)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 3) {
                if let lead {
                    Text(lead.localizedUppercase)
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(.secondary)
                }

                heading

                Text(caption)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if !letters.isEmpty {
                    TraitArabicText(text: letters.joined(separator: "\u{2002}"), base: 18, style: .body)
                        .foregroundColor((tint ?? appearance.accent).opacity(0.9))
                        .lineLimit(1)
                        .minimumScaleFactor(0.35)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .environment(\.layoutDirection, .rightToLeft)
                        // The mushaf faces carry a very tall line box, which left the letters
                        // floating a line below the sentence they belong to.
                        .padding(.top, appearance.useFontArabic && appearance.islamUsesCustomArabicFace ? -8 : 0)
                }
            }
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }
    #endif
}

/// A row that opens one of the alphabet's tajweed pages, or sits greyed out when that very page is
/// already open further up the stack. A letter links to its families and topics, and each of those
/// links back to letters: without this the pair is a corridor you can walk forever. The Watch
/// compiles these screens too, so this is `OpenScreenLink` without its iOS-only parts.
struct GuardedScreenLink<Destination: View, Label: View>: View {
    @Environment(\.openScreenInstances) private var openInstances

    let screen: OpenScreen
    let id: String
    var alreadyHere: String? = nil
    @ViewBuilder let destination: () -> Destination
    @ViewBuilder let label: () -> Label

    private var isOpen: Bool { openInstances.contains(OpenScreenInstance(screen: screen, id: id)) }

    var body: some View {
        // One view by its type: this is a List row wherever it is used (see `OneRow`).
        OneRow {
            if isOpen {
                VStack(alignment: .leading, spacing: 2) {
                    label()

                    Text(alreadyHere ?? screen.alreadyHereCaption)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                .opacity(0.55)
                .accessibilityElement(children: .combine)
            } else {
                NavigationLink(destination: LazyDestination(build: destination)) {
                    label()
                }
            }
        }
    }
}

/// A row that opens a family's page.
struct LetterFamilyLink<Label: View>: View {
    let family: LetterFamily
    @ViewBuilder let label: () -> Label

    var body: some View {
        GuardedScreenLink(screen: .letterFamily, id: family.id) {
            LetterFamilyView(family: family)
        } label: {
            label()
        }
    }
}

extension LetterFamily {
    /// The reader's colour for this rule, where the mushaf paints one. The solar laam is the
    /// exception: the reader paints it GREY, as a letter that is not read, and a grey icon tile or a
    /// grey row of tiles reads as switched off. Its family page still shows the grey swatch.
    var legendColor: Color? { legend == .lamShamsiyah ? nil : legend?.color }
}

// MARK: - The index

/// Every family of letters, shelf by shelf: where letters are made, how they sound, and what they do
/// to their neighbours. Given `axes`, it shows only those (the Tajweed Foundations topics and the
/// alphabet's "about this grouping" link open it that way).
struct LetterFamiliesView: View {
    @Environment(\.appearance) private var appearance

    var title: String = String(localized: "Letter Families")
    var axes: [LetterAxis]? = nil
    #if os(iOS)
    /// The article id of the page's Share (`AppLink.articlePage(id:)`):
    /// the Sifaat shelf, which Tajweed Foundations lists as one of its pages and shares like them.
    var shareArticle: String? = nil
    #endif

    @State private var searchText = ""
    #if os(iOS)
    @State private var barsCollapsed = false
    #endif

    private var shownShelves: [LetterAxis.Shelf] {
        guard let axes else { return LetterAxis.Shelf.allCases }
        return LetterAxis.Shelf.allCases.filter { shelf in axes.contains { $0.shelf == shelf } }
    }

    private func shownAxes(on shelf: LetterAxis.Shelf) -> [LetterAxis] {
        shelf.axes.filter { axes?.contains($0) ?? true }
    }

    /// The families on screen, in index order: every one, or the given axes' own. Each once: qalqalah
    /// sits on two axes, and a search result listed twice is a duplicate ForEach id.
    private var shownFamilies: [LetterFamily] {
        var seen = Set<String>()
        return shownShelves.flatMap { shelf in shownAxes(on: shelf).flatMap(\.families) }
            .filter { seen.insert($0.id).inserted }
    }

    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Every family's folded search key (name, Arabic, meaning, summary, keywords and its letters),
    /// by family id, built once, never per keystroke.
    private static let searchKeys: [String: String] = Dictionary(
        LetterTraits.allFamilies.map { family in
            (family.id, IslamArticles.fold(([family.name, family.arabic, family.meaning, family.summary] + family.keywords + family.letters).joined(separator: " ")))
        },
        uniquingKeysWith: { first, _ in first }
    )

    /// Every term has to hit, the rule the Prophecies and Miracles indexes search by; held to the
    /// families this screen shows, so the Sifaat shelf never answers with a rule family.
    private var results: [LetterFamily] {
        let terms = IslamArticles.fold(query).split(separator: " ").map(String.init)
        guard !terms.isEmpty else { return [] }
        let matched = shownFamilies.filter { family in
            guard let key = Self.searchKeys[family.id] else { return false }
            return terms.allSatisfy { key.contains($0) }
        }
        return SearchRank.sorted(matched, by: query) { [$0.name, $0.arabic, $0.meaning] + $0.keywords }
    }

    var body: some View {
        List {
            Group {
                if query.isEmpty {
                    #if os(iOS)
                    if axes == nil { introSection }
                    #endif

                    ForEach(shownShelves) { shelf in
                        if axes == nil || shownShelves.count > 1 {
                            shelfHeading(shelf)
                        }

                        ForEach(shownAxes(on: shelf)) { axis in
                            axisSection(axis)
                        }
                    }

                    // The families lead on the watch, and what a family is closes the page.
                    #if os(watchOS)
                    if axes == nil { introSection }
                    #endif
                } else {
                    let matches = results
                    if matches.isEmpty {
                        Section {
                            EmptyStateView("No families match \"\(query)\".", symbol: "magnifyingglass", size: .page)
                        }
                    } else {
                        Section(header: SectionPillHeader(title: String(localized: "FAMILIES"), count: matches.count)) {
                            ForEach(matches) { familyLink($0).scrollDownRow($0.id) }
                        }
                    }
                }
            }
            .themedListRowBackground()
        }
        #if os(watchOS)
        .searchable(text: (AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut)), prompt: Text("Search"))
        // The watch has no floating bottom bar to order against, so it is styled here.
        .applyConditionalListStyle()
        #else
        // Applied BEFORE the bottom bar below it: bottom safe-area insets stack outward, so the inset
        // added first sits nearest the content and later ones go underneath it.
        .applyConditionalListStyle()
        .collapseBarsOnScroll($barsCollapsed)
        .adaptiveSafeArea(edge: .bottom) {
            SearchBar(text: AppPerformance.shouldReduceAnimations ? $searchText : $searchText.animation(.easeInOut),
                      placeholder: String(localized: "Search families"))
                .minimizedBarStyle(barsCollapsed)
                .animation(.spring(response: 0.35, dampingFraction: 0.85), value: barsCollapsed)
                .padding(.horizontal, 24)
                .padding(.bottom, BottomBarCushion.standard)
                .background(Color.white.opacity(0.00001))
        }
        #endif
        .scrollDownHost($searchText)
        .islamPageBar(resource: "arabicAlphabet")
        #if os(iOS)
        .pageBarShare(shareArticle.flatMap { PageShare.article(id: $0) })
        #endif
        .navigationTitle(title)
        .openScreen(.letterFamilies)
        .onDisappear { ArabicSpeech.shared.stop() }
    }

    /// The article lead, with the how-to line under it as the section's footer (2026-10-03).
    private var introSection: some View {
        Section {
            ArticleLead(String(localized: "Every letter has a place it is made (its makhraj) and qualities it is said with (its sifaat). Letters that share one are a family, and the tajweed books give every family an Arabic name."), eyebrow: String(localized: "IN SHORT"))
        } footer: {
            #if os(iOS)
            Text("Open a family to see its letters, how to hear what they share, and the phrase that gathers them.")
            #endif
        }
    }

    /// A shelf's name in both languages, as a row of its own above the shelf's sections.
    private func shelfHeading(_ shelf: LetterAxis.Shelf) -> some View {
        Section {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(shelf.title)
                        .font(WatchMetric.pick(Font.headline, watch: Font.caption2.weight(.semibold)))
                        .foregroundColor(appearance.accent)

                    Text(shelf.transliteration)
                        .font(WatchMetric.pick(Font.caption, watch: Font.footnote))
                        .foregroundColor(.secondary)
                }

                Spacer(minLength: WatchMetric.pick(8, watch: 2))

                TraitArabicText(text: shelf.arabic, base: WatchMetric.pick(24, watch: 17), style: .title2)
                    .foregroundColor(appearance.accent)
            }
            .padding(.vertical, 2)
            .accessibilityElement(children: .combine)
        }
    }

    /// A family's row and its page: the axis sections and the search results share it, so a result
    /// opens the family the way its shelf does.
    private func familyLink(_ family: LetterFamily) -> some View {
        LetterFamilyLink(family: family) {
            LetterTraitRow(
                systemImage: family.systemImage,
                tint: family.legendColor,
                title: family.title,
                arabic: family.arabic,
                // Its letters say which family it is; what they share is on its page.
                caption: WatchMetric.pick(family.summary, watch: family.letters.isEmpty ? family.summary : ""),
                letters: family.letters
            )
        }
    }

    private func axisSection(_ axis: LetterAxis) -> some View {
        Section {
            ForEach(axis.families) { familyLink($0) }
        } header: {
            HStack(alignment: .firstTextBaseline) {
                Text(axis.title.localizedUppercase)

                Spacer(minLength: 8)

                Text(axis.arabic)
                    .islamArabicFace(base: 13, relativeTo: .footnote)
                    .textCase(nil)
            }
        } footer: {
            #if os(iOS)
            Text(axis.question)
            #endif
        }
    }

}

// MARK: - One family

struct LetterFamilyView: View {
    @Environment(\.appearance) private var appearance
    @State private var door: ArabicDoor?

    let family: LetterFamily

    private var axis: LetterAxis? { LetterTraits.axis(of: family) }
    private var siblings: [LetterFamily] { (axis?.families ?? []).filter { $0 != family } }

    var body: some View {
        List {
            Group {
                heroSection
                picturesSection
                lettersSection
                detailSection
                siblingsSection
                legendSection
                lessonSection
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .arabicDoorDestination($door)
        .islamPageBar(resource: "arabicAlphabet")
        .navigationTitle(family.displayName)
        .openScreen(.letterFamily, id: family.id)
        .onDisappear { ArabicSpeech.shared.stop() }
    }

    /// The family's `ResourceHero` (2026-10-03), worn in the reader's colour for its rule where it has
    /// one, as the old centred card's Arabic was. The watch keeps the centred card: the hero draws
    /// nothing there.
    @ViewBuilder
    private var heroSection: some View {
        #if os(iOS)
        let tint = family.legendColor ?? appearance.accent
        Section {
            ResourceHero(
                eyebrow: (axis?.title ?? String(localized: "Letter Families")).localizedUppercase,
                systemImage: family.systemImage,
                headline: family.title,
                arabic: family.arabic,
                message: family.summary
            )
            .transformEnvironment(\.appearance) { $0.accent = tint }
            .articleCardRow()
        } footer: {
            if let axis { Text(axis.question) }
        }
        #else
        Section {
            VStack(spacing: 1) {
                TraitArabicText(text: family.arabic, base: 26, style: .title2)
                    .foregroundColor(family.legendColor ?? appearance.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)

                Text(family.title)
                    .font(.caption2.weight(.semibold))
                    .multilineTextAlignment(.center)

                Text(family.summary)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 2)
            .accessibilityElement(children: .combine)
        }
        #endif
    }

    /// The exits this family is about: the one, for an exit family; every exit in the zone, for a
    /// zone (the `LetterAxis.makhraj` families); nil for a family of qualities or rules.
    private var pictureExits: [LetterMakhraj]? {
        if family.id.hasPrefix("exit"), let id = Int(family.id.dropFirst(4)) {
            return LetterTraits.makharij.filter { $0.id == id }
        }
        if axis == .makhraj {
            return LetterTraits.makharij.filter { $0.zoneID == family.id }
        }
        // The ghunnah is the one quality with a place of its own: the seventeenth exit, the nasal passage.
        if family.id == "ghunnah" {
            return LetterTraits.makharij.filter { $0.id == 17 }
        }
        return nil
    }

    private func pictureFooter(_ exits: [LetterMakhraj], isZone: Bool) -> String {
        if exits.first?.id == 17 {
            return String(localized: "A cut through the head, face to the left. The dot sits in the nasal passage, the brick red space above the mouth: the hum passes through it while the mouth holds the noon or meem.")
        }
        if isZone && exits.count > 1 {
            return String(localized: "A cut through the head, face to the left: the mouth's open space is green, the throat blue, the nasal passage brick red. A black dot marks each of the zone's exits; the close-up shows the part of the mouth they share.")
        }
        return String(localized: "A cut through the head, face to the left: the mouth's open space is green, the throat blue, the nasal passage brick red. The black dot marks the exit, and the parts drawn in teal meet there. The close-up shows the organ on its own.")
    }

    /// The pictures, for the makhraj families: an exit's two, or a zone's side view with every exit
    /// of the zone marked beside the zone's organ.
    @ViewBuilder
    private var picturesSection: some View {
        #if os(iOS)
        if let exits = pictureExits, !exits.isEmpty {
            let isZone = axis == .makhraj
            Section {
                MakhrajPicturesRow(
                    exits: exits,
                    detail: isZone ? MakhrajDetailPicture.forZone(family.id) : nil,
                    numbered: !isZone || exits.count == 1
                )

                MakhrajChartsRow(letters: family.letters, exits: Set(exits.map(\.id)), subject: family.title)
            } header: {
                Text("WHERE IT IS MADE")
            } footer: {
                Text(pictureFooter(exits, isZone: isZone))
            }
        }
        #endif
    }

    private var lettersSection: some View {
        Section {
            LetterTileStrip(letters: family.letters, tint: family.legendColor) { door = .letter($0) }

            if let mnemonic = family.mnemonic {
                VStack(spacing: WatchMetric.pick(6, watch: 1)) {
                    TraitArabicText(text: mnemonic, base: WatchMetric.pick(24, watch: 19), style: .title3)
                        .foregroundColor(family.legendColor ?? appearance.accent)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    if let note = family.mnemonicNote {
                        Text(note)
                            .font(WatchMetric.pick(Font.caption, watch: Font.footnote))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
            }
        } header: {
            LettersHeader(title: String(localized: "THE LETTERS"), letters: family.letters)
        } footer: {
            #if os(iOS)
            Text("Tap a letter to open its page.")
            #endif
        }
    }

    @ViewBuilder
    private var detailSection: some View {
        if !family.detail.isEmpty {
            Section(header: Text("HOW TO HEAR IT")) {
                ForEach(family.detail, id: \.self) { paragraph in
                    Text(paragraph)
                        .font(.prose)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder
    private var siblingsSection: some View {
        if let axis, !siblings.isEmpty {
            Section {
                ForEach(siblings) { sibling in
                    LetterFamilyLink(family: sibling) {
                        LetterTraitRow(
                            systemImage: sibling.systemImage,
                            tint: sibling.legendColor,
                            title: sibling.title,
                            arabic: sibling.arabic,
                            caption: sibling.summary,
                            letters: sibling.letters
                        )
                    }
                }
            } header: {
                HStack(alignment: .firstTextBaseline) {
                    Text(axis.title.localizedUppercase)

                    Spacer(minLength: 8)

                    Text(axis.arabic)
                        .islamArabicFace(base: 13, relativeTo: .footnote)
                        .textCase(nil)
                }
            } footer: {
                Text("The other answers to the same question.")
            }
        }
    }

    /// The reader's own paint for this rule, so the letter page, this page and the mushaf agree.
    @ViewBuilder
    private var legendSection: some View {
        if let legend = family.legend {
            Section(header: Text("IN THE QURAN READER")) {
                HStack(spacing: 12) {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(legend.color)
                        .frame(width: 26, height: 26)

                    Text("With tajweed colors on, the reader paints this rule in this color (\(legend.englishTitle)).")
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 2)
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// The lesson that teaches this family in full. Guarded: a lesson lists its families, so the
    /// family you came through from a lesson points back at that lesson, greyed.
    @ViewBuilder
    private var lessonSection: some View {
        if let lessonID = family.lessonID, TajweedLessonsStore.isBundled {
            Section(header: Text("IN THE TAJWEED COURSE")) {
                TajweedLessonLink(lessonID: lessonID) {
                    Label("Study the Full Lesson", systemImage: "graduationcap")
                        .font(.prose)
                        .foregroundColor(appearance.accent)
                }
            }
        }
    }
}

// MARK: - A letter's tajweed profile

/// The tajweed sections of a letter's page: where it is made, the qualities it is said with, and the
/// rules it triggers in the letters around it, each with a Quran example (Abu, 2026-09-20: "yaa is an
/// idgham bighunnah letter show that there").
struct LetterTajweedProfile: View {
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @Environment(\.appearance) private var appearance

    /// The letter the tables are read by (the hamza, for every seat a hamza sits on).
    let letter: String
    let letterData: LetterData
    /// The part of the letter's page it opens (`LetterPartHeader`), where no section comes before it there.
    var part: LetterPart? = nil

    private var makharij: [LetterMakhraj] { LetterTraits.makharij(of: letter) }
    private var sifaat: [LetterFamily] { LetterTraits.sifaat(of: letter) }

    var body: some View {
        Group {
            profileSection
            rulesSection
            soundAlikeSection
        }
    }

    // MARK: Where and how

    private func groupLine(_ makhraj: LetterMakhraj) -> String {
        var line = makhraj.place + "."
        if let role = makhraj.roleNote, makharij.count > 1 { line = String(localized: "\(makhraj.place) (\(role)).") }
        if let group = makhraj.groupName, let arabic = makhraj.groupArabic, makhraj.letters.count > 1 {
            let letters = makhraj.letters.joined(separator: " ")
            line += " " + String(localized: "One of the \(group.midSentence) letters (\(arabic)): \(letters).")
        }
        return line
    }

    /// One row of the exits: an exit's pictures (iPhone), or the link to its zone beneath them.
    private struct MakhrajRow: Identifiable {
        let makhraj: LetterMakhraj
        /// The zone the row opens; nil for the pictures row.
        let zone: LetterFamily?
        let id: String
    }

    /// Each exit's pictures and then its zone's link, as the entries of one flat list, so that a
    /// row is one view by its type (see `OneRow`): an element that was a row or two made the List
    /// build and re-insert these rows. The first exit's pictures carry the id the
    /// "-scrollToMakhraj" launch argument scrolls to.
    private var makhrajRows: [MakhrajRow] {
        makharij.flatMap { makhraj -> [MakhrajRow] in
            var rows: [MakhrajRow] = []
            #if os(iOS)
            rows.append(MakhrajRow(makhraj: makhraj, zone: nil,
                                   id: makhraj.id == makharij.first?.id ? "makhrajPictures" : "makhrajPictures\(makhraj.id)"))
            #endif
            if let zone = LetterTraits.family(id: makhraj.zoneID) {
                rows.append(MakhrajRow(makhraj: makhraj, zone: zone, id: "makhrajZone\(makhraj.id)"))
            }
            return rows
        }
    }

    #if os(iOS)
    /// The exit's number and short place over its two pictures, opening the exit's own family
    /// where it has one. The row's one view and its id are `profileSection`'s (see `makhrajRows`).
    @ViewBuilder
    private func makhrajPictures(_ makhraj: LetterMakhraj) -> some View {
        let row = VStack(alignment: .leading, spacing: 6) {
            // The place drops under the number when the two don't fit one line, rather than shrinking
            // (Abu, 2026-12-10: "it's chopped").
            BesideOrBelow {
                Text("EXIT \(makhraj.id) OF 17")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.secondary)
            } value: {
                Text(makhraj.displayMeaning)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            MakhrajPicturesRow(exits: [makhraj], letter: letter)
        }

        if let exitFamily = LetterTraits.family(id: "exit\(makhraj.id)") {
            LetterFamilyLink(family: exitFamily) { row }
        } else {
            row
        }
    }
    #endif

    private var profileSection: some View {
        Section {
            // The pictures first: the exit on a cut through the head, and the organ on its own (Abu,
            // 2026-10-22: "for each letter there is a picture/pictures explaining the makhraj").
            // They open the exit's own family; the row under them opens the wider zone.
            ForEach(makhrajRows) { entry in
                OneRow {
                    if let zone = entry.zone {
                        LetterFamilyLink(family: zone) {
                            LetterTraitRow(
                                systemImage: "mouth",
                                lead: String(localized: "Where it is made"),
                                title: zone.displayMeaning,
                                arabic: entry.makhraj.arabic,
                                caption: groupLine(entry.makhraj)
                            )
                        }
                    } else {
                        #if os(iOS)
                        makhrajPictures(entry.makhraj)
                        #endif
                    }
                }
                .id(entry.id)
            }

            #if os(iOS)
            // The Makhaarij page's two pictures as well, the letter picked out on each (Abu, 2026-10-23:
            // "use the other main pictures too for each letter"). Its own row, not a link: a tap enlarges.
            MakhrajChartsRow(letters: [letter], exits: MakhrajChart.exits(of: letter), subject: String(localized: "Where \(letterData.displayName) is made"))
                .id("makhrajCharts")
            #endif

            ForEach(sifaat) { family in
                LetterFamilyLink(family: family) {
                    LetterTraitRow(
                        systemImage: family.systemImage,
                        tint: family.legendColor,
                        title: family.title,
                        arabic: family.arabic,
                        caption: family.summary
                    )
                }
            }
        } header: {
            HStack(alignment: .firstTextBaseline) {
                LetterPartHeader(part: part, title: String(localized: "TAJWEED PROFILE"))

                #if os(iOS)
                Spacer(minLength: 8)

                Text("المَخرَج وَالصِّفَات")
                    .islamArabicFace(base: 13, relativeTo: .footnote)
                    .textCase(nil)
                #endif
            }
        } footer: {
            #if os(iOS)
            Text("Where the letter is made, then the qualities it is said with. Tap a line to meet the rest of its family.")
            #endif
        }
    }

    // MARK: What it does to its neighbours

    private var noonRule: LetterFamily? { LetterTraits.family(of: letter, on: .noonSakinah) }
    private var meemRule: LetterFamily? { LetterTraits.family(of: letter, on: .meemSakinah) }
    private var lamRule: LetterFamily? { LetterTraits.family(of: letter, on: .lamOfAl) }
    private var maddRule: LetterFamily? { LetterTraits.family(of: letter, on: .madd) }
    private var openerRule: LetterFamily? { LetterTraits.family(of: letter, on: .openers) }

    /// The ikhfaa before a heavy letter is itself heavy, and the reader paints it its own colour.
    private var noonTint: Color? {
        guard let noonRule else { return nil }
        if noonRule.id == "ikhfaa", let first = letter.first, TajweedRules.ikhfaaHeavyLetters.contains(first) {
            return TajweedLegendCategory.ikhfaaHeavy.color
        }
        return noonRule.legendColor
    }

    /// `hasExample`: its example is the next row, and the two are read as one, so no line comes between them.
    private func ruleRow(
        _ family: LetterFamily, lead: String, tint: Color? = nil, caption: String? = nil, letters: [String] = [],
        hasExample: Bool = false
    ) -> some View {
        LetterFamilyLink(family: family) {
            LetterTraitRow(
                systemImage: family.systemImage,
                tint: tint ?? family.legendColor,
                lead: lead,
                title: family.title,
                arabic: family.arabic,
                caption: caption ?? family.summary,
                letters: letters
            )
        }
        #if os(iOS)
        .listRowSeparator(hasExample ? .hidden : .automatic, edges: .bottom)
        #endif
    }

    /// The rule's example in the rule's own color (Abu, 2026-12-05: "Use tajweed ... for the tajweed
    /// stuff"): only that rule's letters are painted, so the color points at what the row above names.
    /// A rule the reader does not color (idhaar, the moon letters) stays plain.
    private func exampleRow(_ example: LetterRuleExample?, category: TajweedLegendCategory?) -> some View {
        Group {
            if let example {
                #if os(iOS)
                TajweedRuleExampleRow(example: example, category: category)
                #else
                ArabicExampleRow(arabic: example.text, transliteration: String(localized: "Example"), note: example.citation)
                #endif
            }
        }
    }

    /// The color the reader paints the noon's rule in: an ikhfaa before a heavy letter has its own.
    private var noonCategory: TajweedLegendCategory? {
        guard let noonRule else { return nil }
        if noonRule.id == "ikhfaa", let first = letter.first, TajweedRules.ikhfaaHeavyLetters.contains(first) {
            return .ikhfaaHeavy
        }
        return noonRule.legend
    }

    /// The color the reader paints the meem's rule in. The engine draws a meem before a baa (ikhfaa
    /// shafawi) in iqlab's color, the same lip-closed nasal, so the row and its example use that too.
    private var meemCategory: TajweedLegendCategory? {
        guard let meemRule else { return nil }
        if let first = letter.first, let painted = TajweedRules.categoryForNoTashkeelMeem(nextLetter: first) {
            return painted
        }
        return meemRule.legend
    }

    /// How many surahs this letter helps open, ahead of the openings themselves (drawn as their own
    /// line of Arabic: inside an English sentence they came out tiny and in the wrong face).
    private var openingsLine: String {
        let count = Set(LetterTraits.openings(containing: letter).flatMap(\.surahs)).count
        return count == 1
            ? String(localized: "In the openings of \(count) surah, shown below.")
            : String(localized: "In the openings of \(count) surahs, shown below.")
    }

    @ViewBuilder
    private var rulesSection: some View {
        if noonRule != nil || meemRule != nil || lamRule != nil || maddRule != nil || openerRule != nil {
            Section {
                if let noonRule {
                    ruleRow(noonRule, lead: String(localized: "After noon sakinah or tanween"), tint: noonTint,
                            hasExample: LetterTraits.noonExamples[letter] != nil)
                    exampleRow(LetterTraits.noonExamples[letter], category: noonCategory)
                }

                if let meemRule {
                    ruleRow(meemRule, lead: String(localized: "After meem sakinah"), tint: meemCategory?.color,
                            hasExample: LetterTraits.meemExamples[letter] != nil)
                    exampleRow(LetterTraits.meemExamples[letter], category: meemCategory)
                }

                if let lamRule {
                    ruleRow(lamRule, lead: String(localized: "After the definite article"),
                            hasExample: LetterTraits.lamExamples[letter] != nil)
                    exampleRow(LetterTraits.lamExamples[letter], category: lamRule.legend)
                }

                if let maddRule {
                    ruleRow(maddRule, lead: String(localized: "As a vowel"))
                }

                if let openerRule {
                    ruleRow(openerRule, lead: String(localized: "As an opening letter"),
                            caption: openerRule.summary + " " + openingsLine,
                            letters: LetterTraits.openings(containing: letter).map(\.text))
                }
            } header: {
                HStack(alignment: .firstTextBaseline) {
                    Text("RULES THIS LETTER TRIGGERS")

                    #if os(iOS)
                    Spacer(minLength: 8)

                    Text("الأَحكَام")
                        .islamArabicFace(base: 13, relativeTo: .footnote)
                        .textCase(nil)
                    #endif
                }
            } footer: {
                #if os(iOS)
                Text(rulesFooter)
                #endif
            }
            #if DEBUG
            // "-scrollToRules" on the letter page brings this section to the top.
            .id("rulesSection")
            #endif
        }
    }

    private var rulesFooter: String {
        if letter == "ا" {
            return String(localized: "Alif only ever follows a fatha, so it never comes after a noon sakinah, a meem sakinah or the laam of \u{0671}\u{0644}. Tap an example to select it, then press play to hear it.")
        }
        return String(localized: "What happens when \(letterData.displayName) FOLLOWS each of these. Every example is from the Quran: tap one to select it, then press play to hear it.")
    }

    // MARK: Sound-alikes

    @ViewBuilder
    private var soundAlikeSection: some View {
        let pairs = LetterTraits.soundAlikes(for: letter)
        if !pairs.isEmpty {
            Section {
                ForEach(pairs) { pair in
                    SoundAlikeLink(pair: pair, from: letter)
                }

                SoundAlikeIndexLink()
            } header: {
                Text("OFTEN CONFUSED WITH")
            }
        }
    }
}

/// One confusable partner on a letter's page: both glyphs, then what tells them apart. Opens the
/// partner's page, unless that page is already open above this one.
private struct SoundAlikeLink: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.openScreenInstances) private var openInstances

    let pair: SoundAlikePair
    let from: String

    private var partner: LetterData? { LetterTraits.letterData(for: pair.partner(of: from)) }

    private var label: some View {
        HStack(alignment: .center, spacing: 12) {
            TraitArabicText(text: "\(from)  \(pair.partner(of: from))", base: WatchMetric.pick(26, watch: 20), style: .title2)
                .foregroundColor(appearance.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(minWidth: WatchMetric.pick(58, watch: 40))
                .padding(.vertical, appearance.useFontArabic ? 0 : 6)
                .padding(.horizontal, 6)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(appearance.accent.opacity(0.10))
                )
                .environment(\.layoutDirection, .rightToLeft)

            VStack(alignment: .leading, spacing: 2) {
                if let partner {
                    Text(partner.transliteration)
                        .font(WatchMetric.pick(Font.subheadline.weight(.semibold), watch: Font.caption2.weight(.semibold)))
                        .foregroundColor(.primary)
                }

                Text(pair.tip)
                    .font(WatchMetric.pick(Font.caption, watch: Font.footnote))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }

    var body: some View {
        // One view by its type: a List row (see `OneRow`).
        OneRow {
            if let partner, !openInstances.contains(OpenScreenInstance(screen: .arabicLetter, id: partner.letter)) {
                NavigationLink(destination: LazyDestination { ArabicLetterView(letterData: partner) }) { label }
            } else {
                label.opacity(0.55)
            }
        }
    }
}

/// The door to the full comparison page, inert when that page is what brought you here.
private struct SoundAlikeIndexLink: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.openScreens) private var openScreens

    var body: some View {
        if openScreens.contains(.soundAlikes) {
            Label("You came from Sound-Alike Letters", systemImage: "ear")
                .font(WatchMetric.pick(Font.body, watch: Font.caption2))
                .foregroundColor(.secondary)
                .opacity(0.55)
        } else {
            NavigationLink(destination: LazyDestination { SoundAlikeLettersView() }) {
                Label("Compare All Sound-Alike Letters", systemImage: "ear")
                    .font(WatchMetric.pick(Font.body, watch: Font.caption2))
                    .foregroundColor(appearance.accent)
            }
        }
    }
}

// MARK: - Sound-alike letters

/// The pairs a learner swaps, side by side: hear each one, read the one thing that separates them,
/// and see which qualities they share and which they do not. The qualities are read from
/// `LetterTraits`, never written by hand, so the comparison cannot drift from the letter pages.
struct SoundAlikeLettersView: View {
    @Environment(\.appearance) private var appearance
    /// The interface's own direction, handed back to each letter's column inside the pair's
    /// right-to-left row.
    @Environment(\.layoutDirection) private var interfaceDirection
    @ObservedObject private var speech = ArabicSpeech.shared
    @State private var door: ArabicDoor?

    /// The syllable a letter is heard in: the letter with a fatha (a hamza needs its alif seat).
    private static func syllable(_ letter: String) -> String {
        (letter == "ء" ? "أ" : letter) + "\u{064E}"
    }

    var body: some View {
        List {
            Group {
                // The article lead, the advice under it as the footer (2026-10-03).
                Section {
                    ArticleLead(String(localized: "Most mistakes in recitation are one letter said as its neighbour. Each pair below shares almost everything, which is why the ear confuses them, and differs in the one or two things listed."), eyebrow: String(localized: "IN SHORT"))
                } footer: {
                    #if os(iOS)
                    Text("Listen to a pair back to back, then say it yourself. Alternating the two is what trains the difference: drilling one letter alone only repeats what you already do.")
                    #endif
                }

                ForEach(LetterTraits.soundAlikes) { pair in
                    pairSection(pair)
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .arabicDoorDestination($door)
        .islamPageBar(resource: "arabicAlphabet")
        .navigationTitle("Sound-Alike Letters")
        .openScreen(.soundAlikes)
        .onDisappear { ArabicSpeech.shared.stop() }
    }

    private func pairSection(_ pair: SoundAlikePair) -> some View {
        let differences = LetterTraits.differences(between: pair.first, and: pair.second)
        let sameExit = LetterTraits.shareExit(pair.first, pair.second)

        return Section {
            HStack(alignment: .top, spacing: WatchMetric.pick(10, watch: 4)) {
                ForEach([pair.first, pair.second], id: \.self) { glyph in
                    letterColumn(glyph)
                        .environment(\.layoutDirection, interfaceDirection)
                }
            }
            // Right to left, as every row of letters in the alphabet runs: the pair's first letter
            // on the right.
            .environment(\.layoutDirection, .rightToLeft)
            .padding(.vertical, 4)
            .rowSeparatorFromLeadingEdge()

            Text(pair.tip)
                .font(WatchMetric.pick(Font.subheadline, watch: Font.caption2))
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: WatchMetric.pick(6, watch: 3)) {
                // What separates the two is the lesson: the watch leaves out the questions both answer alike.
                ForEach(WatchMetric.pick(differences, watch: differences.filter { !($0.axis == .makhraj ? sameExit : $0.isShared) })) { difference in
                    differenceRow(difference, pair: pair, sameExit: sameExit)
                }
            }
            .padding(.vertical, 2)
        } header: {
            HStack(spacing: 8) {
                Text(pairTitle(pair))

                Spacer()

                if speech.isAvailable {
                    let texts = [Self.syllable(pair.first), Self.syllable(pair.second)]
                    let playing = speech.isSpeakingQueue && texts.contains(speech.currentText ?? "")
                    Image(systemName: playing ? "stop.fill" : "speaker.wave.2.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(appearance.accent)
                        .frame(width: SectionPillHeader.pillHeight, height: SectionPillHeader.pillHeight)
                        .contentSurface(circle: true)
                        .onTapGesture {
                            Settings.shared.hapticFeedback()
                            if playing { speech.stop() } else { speech.speakAll(texts, rate: 0.3) }
                        }
                        .accessibilityLabel(playing ? String(localized: "Stop") : String(localized: "Hear the pair back to back"))
                        .accessibilityAddTraits(.isButton)
                }
            }
        }
    }

    /// The pair's names with their glyphs: "TĀʾ" and "ṬĀʾ" are a dot apart, and three of the pairs are
    /// exactly such twins (ت ط, ه ح, ذ ظ).
    private func pairTitle(_ pair: SoundAlikePair) -> String {
        let names = [pair.first, pair.second].map { glyph in
            let name = LetterTraits.letterData(for: glyph)?.transliteration.uppercased() ?? ""
            return "\(name) (\(glyph))"
        }
        return String(localized: "\(names[0])  AND  \(names[1])")
    }

    private func letterColumn(_ glyph: String) -> some View {
        let syllable = Self.syllable(glyph)
        return VStack(spacing: 6) {
            if let letter = LetterTraits.letterData(for: glyph) {
                Button {
                    Settings.shared.hapticFeedback()
                    door = .letter(letter)
                } label: {
                    LetterGlyphTile(letter: letter, isLit: speech.currentText == syllable)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the letter")
            }

            PracticeListenButton(text: syllable)
        }
        .frame(maxWidth: .infinity)
    }

    /// One question, and each letter's answer to it: grey when they agree, accent when they differ.
    private func differenceRow(_ difference: LetterTraits.Difference, pair: SoundAlikePair, sameExit: Bool) -> some View {
        // Sharing a zone is not sharing an exit: ذ and ز are both at the tongue tip, a few
        // millimetres apart, and that gap is the whole difference between them.
        let isPlace = difference.axis == .makhraj
        let shared = isPlace ? sameExit : difference.isShared
        let firstText = answer(difference.first, letter: pair.first, isPlace: isPlace, shared: shared)
        let secondText = answer(difference.second, letter: pair.second, isPlace: isPlace, shared: shared)

        return VStack(alignment: .leading, spacing: 2) {
            Text(difference.axis.title.localizedUppercase)
                .font(WatchMetric.pick(Font.caption2.weight(.semibold), watch: Font.footnote))
                .foregroundColor(.secondary)

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: shared ? "equal.circle" : "arrow.left.arrow.right.circle.fill")
                    .font(.caption)
                    .foregroundColor(shared ? .secondary : appearance.accent)
                    .frame(width: 18)

                if shared {
                    Text(isPlace ? String(localized: "Same exit: \(firstText)") : String(localized: "Both: \(firstText)"))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(pair.first)  \(firstText)")
                        Text("\(pair.second)  \(secondText)")
                    }
                    .font(WatchMetric.pick(Font.caption.weight(.semibold), watch: Font.footnote.weight(.semibold)))
                    .foregroundColor(appearance.accent)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func answer(_ family: LetterFamily?, letter: String, isPlace: Bool, shared: Bool) -> String {
        if isPlace, !shared, let makhraj = LetterTraits.makharij(of: letter).last {
            return makhraj.place
        }
        return family?.title ?? String(localized: "None")
    }
}

// MARK: - Letter quiz

#if os(iOS)
/// Ten quick questions on the alphabet, five ways: name a letter, find one, read a joined form, place
/// a letter in its tajweed family, or pick the letter you hear. Every answer comes out of the same
/// tables the pages are drawn from (`standardArabicLetters`, `LetterTraits`), so the quiz can never
/// teach something the letter pages do not say.
struct LetterQuizView: View {
    @Environment(\.appearance) private var appearance
    @ObservedObject private var speech = ArabicSpeech.shared
    @AppStorage("letterQuizBestStreak") private var bestStreak = 0

    enum Mode: String, CaseIterable, Identifiable {
        case name
        case glyph
        case form
        case family
        case listen

        var id: String { rawValue }

        var title: String {
            switch self {
            case .name: return String(localized: "Name the Letter")
            case .glyph: return String(localized: "Find the Letter")
            case .form: return String(localized: "Read the Joined Form")
            case .family: return String(localized: "Which Family?")
            case .listen: return String(localized: "Listen and Pick")
            }
        }

        var caption: String {
            switch self {
            case .name: return String(localized: "See a letter, choose its name")
            case .glyph: return String(localized: "See a name, choose its letter")
            case .form: return String(localized: "A letter as it looks inside a word: whose shape is it?")
            case .family: return String(localized: "Whistling, bouncing, throat, sun and moon: place the letter")
            case .listen: return String(localized: "Hear a letter's name, choose the letter")
            }
        }

        var specimen: String {
            switch self {
            case .name: return "ب"
            case .glyph: return "؟"
            case .form: return "ـعـ"
            case .family: return "ص"
            case .listen: return "نُون"
            }
        }
    }

    struct Choice: Identifiable {
        let id: Int
        let text: String
        var caption: String? = nil
        var isArabic = false
        /// The letter this choice stands for, whichever way it is written: what the tally keeps.
        var letter: String? = nil
    }

    struct Question {
        let prompt: String
        var promptIsArabic = true
        let ask: String
        let choices: [Choice]
        let answer: Int
        let explanation: String
        /// Set for the listening quiz: what the speaker button says.
        var spoken: String? = nil
    }

    private static let roundLength = 10

    @State private var mode: Mode?
    @State private var questions: [Question] = []
    @State private var index = 0
    @State private var chosen: Int?
    @State private var correct = 0
    @State private var streak = 0
    @State private var finished = false

    private var modes: [Mode] {
        Mode.allCases.filter { $0 != .listen || speech.isAvailable }
    }

    var body: some View {
        List {
            Group {
                if mode == nil {
                    chooserSection
                } else if finished {
                    resultsSection
                } else if questions.indices.contains(index) {
                    questionSections(questions[index])
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "arabicPractice")
        .navigationTitle(mode?.title ?? String(localized: "Letter Quiz"))
        .onDisappear { ArabicSpeech.shared.stop() }
    }

    // MARK: Choosing

    private var chooserSection: some View {
        Section {
            ForEach(modes) { mode in
                Button {
                    Settings.shared.hapticFeedback()
                    start(mode)
                } label: {
                    HStack(spacing: 0) {
                        ArabicTopicLinkLabel(specimen: mode.specimen, title: mode.title, caption: mode.caption)

                        Spacer(minLength: 8)

                        Image(systemName: "play.circle.fill")
                            .font(.title3)
                            .foregroundColor(appearance.accent)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        } header: {
            Text("CHOOSE A QUIZ")
        } footer: {
            Text(bestStreak > 0
                 ? String(localized: "Ten questions a round. Your best run of right answers so far: \(bestStreak).")
                 : String(localized: "Ten questions a round."))
        }
    }

    // MARK: Asking

    @ViewBuilder
    private func questionSections(_ question: Question) -> some View {
        Section {
            VStack(spacing: 10) {
                if let spoken = question.spoken {
                    Button {
                        Settings.shared.hapticFeedback()
                        speech.speak(spoken)
                    } label: {
                        Image(systemName: speech.currentText == spoken ? "speaker.wave.3.fill" : "speaker.wave.2.fill")
                            .font(.system(size: 40, weight: .semibold))
                            .foregroundColor(appearance.accent)
                            .frame(width: 96, height: 96)
                            .background(Circle().fill(appearance.accent.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Hear it again")
                } else if question.promptIsArabic {
                    TraitArabicText(text: question.prompt, base: 64, style: .largeTitle)
                        .foregroundColor(appearance.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.3)
                        .frame(minHeight: 96)
                } else {
                    Text(question.prompt)
                        .font(.largeTitle.weight(.bold))
                        .foregroundColor(appearance.accent)
                        .multilineTextAlignment(.center)
                        .frame(minHeight: 96)
                }

                Text(question.ask)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        } header: {
            HStack {
                Text("QUESTION \(index + 1) OF \(questions.count)")

                Spacer()

                if streak > 1 {
                    Label("\(streak) in a row", systemImage: "flame.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(appearance.accent)
                        .textCase(nil)
                }
            }
        }

        Section {
            // Not lazy (`SummaryTileGrid`): a lazy grid in a List row can answer a different height on
            // each self-sizing pass, which iOS 26 traps on.
            SummaryTileGrid(columns: 2) {
                ForEach(question.choices) { choice in
                    choiceButton(choice, in: question)
                }
            }
            .padding(.vertical, 4)

            if let chosen {
                VStack(alignment: .leading, spacing: 6) {
                    Label(chosen == question.answer ? String(localized: "Right") : String(localized: "Not quite"),
                          systemImage: chosen == question.answer ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(chosen == question.answer ? .green : .red)

                    Text(question.explanation)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 2)

                Button {
                    Settings.shared.hapticFeedback()
                    advance()
                } label: {
                    Text(index + 1 == questions.count ? String(localized: "See Results") : String(localized: "Next Question"))
                        .font(.body.weight(.semibold))
                        .foregroundColor(appearance.accent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .conditionalGlassEffect(rectangle: true)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func choiceButton(_ choice: Choice, in question: Question) -> some View {
        let answered = chosen != nil
        let isAnswer = choice.id == question.answer
        let isWrongPick = chosen == choice.id && !isAnswer
        let stroke: Color = !answered ? .clear : isAnswer ? .green : isWrongPick ? .red : .clear

        return Button {
            guard chosen == nil else { return }
            Settings.shared.hapticFeedback()
            withAnimation(StudyMotion.settle) { choose(choice.id, in: question) }
        } label: {
            VStack(spacing: 2) {
                if choice.isArabic {
                    TraitArabicText(text: choice.text, base: 34, style: .title)
                        .foregroundColor(appearance.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)
                } else {
                    // Answers are equals: each wraps rather than shrinking alone (Abu, 2026-12-10).
                    Text(choice.text)
                        .font(.title3.weight(.semibold))
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                // The caption NAMES the choice, so it appears only once the question is answered.
                if let caption = choice.caption, answered {
                    Text(caption)
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            // A row's two answers one height, whichever wraps.
            .frame(maxWidth: .infinity, minHeight: 64, maxHeight: .infinity)
            .padding(.horizontal, 6)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(appearance.accent.opacity(answered && isAnswer ? 0.18 : 0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(stroke, lineWidth: 2)
            )
            .opacity(answered && !isAnswer && !isWrongPick ? 0.45 : 1)
            .studyAnswerFeedback(StudyChoiceState(answered: answered, isAnswer: isAnswer, picked: chosen == choice.id))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // The caption names the choice: VoiceOver hears it once the question is answered, as the eye sees it.
        .accessibilityLabel(answered ? (choice.caption.map { "\(choice.text), \($0)" } ?? choice.text) : choice.text)
    }

    // MARK: Results

    private var resultsSection: some View {
        Section {
            VStack(spacing: 8) {
                Text("\(correct) of \(questions.count)")
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .foregroundColor(appearance.accent)

                Text(correct == questions.count ? String(localized: "Every one right.")
                     : correct * 2 >= questions.count ? String(localized: "Most of it is there. Another round will settle the rest.")
                     : String(localized: "Open the letters you missed, then come back for another round."))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                if bestStreak > 0 {
                    Label("Best run of right answers: \(bestStreak)", systemImage: "flame.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(appearance.accent)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)

            Button {
                Settings.shared.hapticFeedback()
                if let mode { start(mode) }
            } label: {
                Label("Play Again", systemImage: "arrow.clockwise")
                    .font(.body.weight(.semibold))
                    .foregroundColor(appearance.accent)
            }

            Button {
                Settings.shared.hapticFeedback()
                mode = nil
            } label: {
                Label("Choose Another Quiz", systemImage: "list.bullet")
                    .font(.prose)
                    .foregroundColor(appearance.accent)
            }
        } header: {
            Text("RESULTS")
        }
    }

    // MARK: Running a round

    private func start(_ mode: Mode) {
        self.mode = mode
        questions = Self.makeRound(mode)
        index = 0
        chosen = nil
        correct = 0
        finished = false
        speakCurrent()
    }

    private func choose(_ id: Int, in question: Question) {
        chosen = id
        if let asked = question.choices[question.answer].letter, let picked = question.choices.first(where: { $0.id == id })?.letter {
            LetterTally.note(asked: asked, picked: picked)
        }
        if id == question.answer {
            correct += 1
            streak += 1
            if streak > bestStreak { bestStreak = streak }
        } else {
            streak = 0
        }
    }

    private func advance() {
        chosen = nil
        if index + 1 >= questions.count {
            finished = true
            // The round's results are up: the review prompt hears how it went (AppReview.swift).
            AppReviewManager.shared.noteFinishedRun(correct: correct, attempts: questions.count)
        } else {
            index += 1
            speakCurrent()
        }
    }

    /// The listening quiz says its letter as the question arrives.
    private func speakCurrent() {
        guard questions.indices.contains(index), let spoken = questions[index].spoken else { return }
        speech.speak(spoken, after: 0.35)
    }

    // MARK: Building questions

    /// Letters whose shapes differ only by dots, so a wrong answer is a plausible one.
    private static let shapeGroups: [[String]] = [
        ["ب", "ت", "ث", "ن", "ي"], ["ج", "ح", "خ"], ["د", "ذ"], ["ر", "ز"], ["س", "ش"],
        ["ص", "ض"], ["ط", "ظ"], ["ع", "غ"], ["ف", "ق"], ["ك", "ل"],
    ]

    /// Three wrong letters for `letter`: look-alikes and sound-alikes first, then anyone.
    private static func distractors(for letter: LetterData) -> [LetterData] {
        let lookAlikes = shapeGroups.first { $0.contains(letter.letter) } ?? []
        let soundAlikes = LetterTraits.soundAlikes(for: letter.letter).map { $0.partner(of: letter.letter) }
        var picked: [LetterData] = []
        for glyph in (lookAlikes + soundAlikes).shuffled() where glyph != letter.letter {
            guard let data = standardArabicLetters.first(where: { $0.letter == glyph }),
                  !picked.contains(data) else { continue }
            picked.append(data)
            if picked.count == 2 { break }
        }
        for data in standardArabicLetters.shuffled() where data != letter && !picked.contains(data) {
            if picked.count == 3 { break }
            picked.append(data)
        }
        return picked
    }

    /// The four choices in random order, and where the right one landed.
    private static func shuffledChoices(
        right: LetterData, wrong: [LetterData], arabic: Bool
    ) -> (choices: [Choice], answer: Int) {
        let order = ([right] + wrong).shuffled()
        let choices = order.enumerated().map { offset, data in
            arabic
                ? Choice(id: offset, text: data.letter, caption: data.transliteration, isArabic: true, letter: data.letter)
                : Choice(id: offset, text: data.transliteration, letter: data.letter)
        }
        return (choices, order.firstIndex(of: right) ?? 0)
    }

    /// The question for a letter shown as `forms[position]`, as a whole sentence: the form at the end,
    /// in the middle, or at the start of a word.
    private static func formAsk(_ position: Int) -> String {
        switch position {
        case 0: return String(localized: "This is a letter at the end of a word. Which one?")
        case 1: return String(localized: "This is a letter in the middle of a word. Which one?")
        default: return String(localized: "This is a letter at the start of a word. Which one?")
        }
    }

    /// Whose form `forms[position]` is, and where in a word it sits.
    private static func formExplanation(_ letter: LetterData, name: String, position: Int) -> String {
        let form = letter.forms[position]
        switch position {
        case 0: return String(localized: "\(form) is \(name) (\(letter.letter)) at the end of a word.")
        case 1: return String(localized: "\(form) is \(name) (\(letter.letter)) in the middle of a word.")
        default: return String(localized: "\(form) is \(name) (\(letter.letter)) at the start of a word.")
        }
    }

    /// Families a letter can sensibly be "placed in": the named side of each pair and the small
    /// groups, not the complements ("every other letter" is not a fair question).
    private static let quizFamilies: [LetterFamily] = [
        LetterTraits.hams, LetterTraits.shiddah, LetterTraits.tawassut, LetterTraits.istila,
        LetterTraits.itbaq, LetterTraits.idhlaq, LetterTraits.safeer, LetterTraits.qalqalah,
        LetterTraits.inhiraf, LetterTraits.ghunnah, LetterTraits.halq, LetterTraits.aqsaLisan,
        LetterTraits.wasatLisan, LetterTraits.shafatan, LetterTraits.idhaar, LetterTraits.idghamGhunnah,
        LetterTraits.idghamBilaGhunnah, LetterTraits.ikhfaa, LetterTraits.sunLetters,
        LetterTraits.moonLetters, LetterTraits.heavy, LetterTraits.maddLetters,
    ]

    private static func makeRound(_ mode: Mode) -> [Question] {
        switch mode {
        case .family:
            return quizFamilies.shuffled().prefix(roundLength).compactMap(familyQuestion)
        default:
            return standardArabicLetters.shuffled().prefix(roundLength).map { letterQuestion($0, mode: mode) }
        }
    }

    private static func letterQuestion(_ letter: LetterData, mode: Mode) -> Question {
        let wrong = distractors(for: letter)
        let name = letter.transliteration
        let sound = letter.englishSound.map { " " + $0.localizedDisplay } ?? ""

        switch mode {
        case .glyph:
            let (choices, answer) = shuffledChoices(right: letter, wrong: wrong, arabic: true)
            return Question(prompt: name, promptIsArabic: false, ask: String(localized: "Which letter is \(name)?"),
                            choices: choices, answer: answer, explanation: String(localized: "\(letter.letter) is \(name).") + sound)
        case .form:
            let position = Int.random(in: 0..<min(3, letter.forms.count))
            let (choices, answer) = shuffledChoices(right: letter, wrong: wrong, arabic: false)
            return Question(prompt: letter.forms[position], ask: formAsk(position),
                            choices: choices, answer: answer,
                            explanation: formExplanation(letter, name: name, position: position))
        case .listen:
            let (choices, answer) = shuffledChoices(right: letter, wrong: wrong, arabic: true)
            return Question(prompt: "", ask: String(localized: "Which letter did you hear named?"), choices: choices, answer: answer,
                            explanation: String(localized: "That was \(name) (\(letter.letter)).") + sound, spoken: letter.name)
        default:
            let (choices, answer) = shuffledChoices(right: letter, wrong: wrong, arabic: false)
            return Question(prompt: letter.letter, ask: String(localized: "Which letter is this?"), choices: choices, answer: answer,
                            explanation: String(localized: "\(letter.letter) is \(name).") + sound)
        }
    }

    private static func familyQuestion(_ family: LetterFamily) -> Question? {
        guard let rightGlyph = family.letters.randomElement(),
              let right = LetterTraits.letterData(for: rightGlyph) else { return nil }
        let outsiders = LetterTraits.alphabet
            .filter { !family.contains($0) }
            .compactMap { LetterTraits.letterData(for: $0) }
            .shuffled()
            .prefix(3)
        guard outsiders.count == 3 else { return nil }
        let (choices, answer) = shuffledChoices(right: right, wrong: Array(outsiders), arabic: true)
        return Question(
            prompt: family.arabic,
            ask: String(localized: "Which of these letters belongs to \(family.displayName) (\(family.displayMeaning))? \(family.summary)"),
            choices: choices, answer: answer,
            explanation: "\(family.title): \(family.letters.joined(separator: " "))"
        )
    }
}
#endif
