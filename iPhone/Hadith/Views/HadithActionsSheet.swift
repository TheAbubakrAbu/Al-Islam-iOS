import SwiftUI

#if os(iOS)
/// What a hold on a hadith opens: the hadith on top and its actions under it, in the ayah actions
/// sheet's layout (`AyahActionsSheet`; Abu, 2026-12-13: "Hadith gets Quran-only features"). Until then
/// a hold lifted the row into a context menu, where a hold on an ayah opens its sheet. The ⋯ beside
/// the row keeps the menu, as the ayah row's does.
///
/// The ayah sheet's rows in the ayah sheet's order, from its own parts, so the two cannot drift (Abu, 2026-12-26:
/// "I want consistency between the two"): Listen, Mark, Copy and Share, Study, a count on each that opens a
/// list, and the same ⋯ at the top.
///
/// The sheet never presents another sheet. The note editor, Share Hadith, Select Text and the study
/// sheets are asked of the row (`onRequest`), which closes this one and opens the next once it is
/// down, so a sheet is never stacked on a sheet (the ayah sheet's rule).
struct HadithActionsSheet: View {
    /// The counts on the panel's symbols, read once as the sheet is made.
    @StateObject private var counts: HadithActionCounts
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    enum Request: Equatable {
        case note, share, selectText, explanation, chain, tree, similar, summarize
    }

    /// What this hadith has to offer, worked out by the row, which asks the same questions for its
    /// menu: the study it carries, where it lives on sunnah.com, and what the voices would read.
    struct Offers {
        var explanation = false
        var chain = false
        var tree = false
        var similar = false
        var sunnahURL: URL? = nil
        var summarize = false
        var arabicToSpeak = ""
        var englishToSpeak = ""
    }

    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var hadithSettings = HadithSettings.shared
    @ObservedObject private var userData = HadithUserData.shared
    @ObservedObject private var speech = ArabicSpeech.shared
    @Environment(\.dismiss) private var dismiss

    let book: HadithCatalogBook
    let hadith: HadithBookData.Hadith
    let offers: Offers
    /// Open in Hadith, where the row sits in a study sheet (`hadithOpenInBook`). Nil elsewhere.
    var openInBook: ((String, Int) -> Void)? = nil
    /// Starts the chapter reader's select mode with this hadith checked (the ayah sheet's Select
    /// Ayahs). Nil where the host has no select mode: no button then.
    var onSelectHadiths: (() -> Void)? = nil
    let onRequest: (Request) -> Void

    init(book: HadithCatalogBook, hadith: HadithBookData.Hadith, offers: Offers, openInBook: ((String, Int) -> Void)? = nil,
         onSelectHadiths: (() -> Void)? = nil, onRequest: @escaping (Request) -> Void) {
        self.book = book
        self.hadith = hadith
        self.offers = offers
        self.openInBook = openInBook
        self.onSelectHadiths = onSelectHadiths
        self.onRequest = onRequest
        _counts = StateObject(wrappedValue: HadithActionCounts(book: book, hadith: hadith, offers: offers))
    }

    /// The card shows the start of a long hadith until Show More (the actions stay in reach).
    @State private var expanded = false

    /// The rows' width, which their titles' shared size is worked out from.
    @State private var contentWidth: CGFloat = 0
    private var rowWidth: CGFloat { contentWidth > 0 ? contentWidth : AyahSheetMetrics.expectedRowWidth }

    private var isBookmarked: Bool { userData.isBookmarked(slug: book.slug, idInBook: hadith.idInBook) }
    private var note: String? { userData.note(slug: book.slug, idInBook: hadith.idInBook) }
    private var highlight: AyahHighlightColor? { userData.highlight(slug: book.slug, idInBook: hadith.idInBook) }
    private var accent: Color { settings.accentColor.accent1 }

    // MARK: The actions

    private struct Action: Identifiable {
        enum Kind { case button, noteMenu }

        let id: String
        let title: String
        let systemImage: String
        var kind: Kind = .button
        var accessibilityLabel: String? = nil
        /// How many it opens, on its symbol, and the same in words for the ⋯ menu's grey line.
        var badge: Int? = nil
        var menuSubtitle: String? = nil
        var action: () -> Void = {}
    }

    /// Bookmark and Note, Copy and Share: the ayah sheet's four, in its order.
    private var stripActions: [Action] {
        [
            Action(
                id: "bookmark",
                title: isBookmarked ? String(localized: "Unbookmark") : String(localized: "Bookmark"),
                systemImage: isBookmarked ? "bookmark.fill" : "bookmark",
                accessibilityLabel: isBookmarked ? String(localized: "Unbookmark Hadith") : String(localized: "Bookmark Hadith"),
                action: {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) { userData.toggleBookmarkOrConfirm(book: book, hadith: hadith) }
                }
            ),
            // Add Note, or once there is one the Note menu (Edit Note, Remove Note), as on the ayah sheet.
            Action(
                id: "note",
                title: String(localized: "Note"),
                systemImage: "note.text",
                kind: note == nil ? .button : .noteMenu,
                accessibilityLabel: note == nil ? String(localized: "Add Note") : String(localized: "Note"),
                action: {
                    settings.hapticFeedback()
                    onRequest(.note)
                }
            ),
            Action(id: "copy", title: String(localized: "Copy"), systemImage: "doc.on.doc",
                   accessibilityLabel: String(localized: "Copy Hadith"), action: {
                settings.hapticFeedback()
                HadithShareSheet.copyToPasteboard(book: book, hadiths: [hadith])
                dismiss()
            }),
            Action(id: "share", title: String(localized: "Share"), systemImage: "square.and.arrow.up",
                   accessibilityLabel: String(localized: "Share Hadith"), action: {
                settings.hapticFeedback()
                onRequest(.share)
            }),
        ]
    }

    /// Every way to play the hadith, in one row over the strip, where the ayah sheet has its Listen panel: each
    /// language a voice can read, or Stop while it reads. One Play among the strip's four until 2026-12-26,
    /// which left them out of line with the ayah's and hid the two languages in a menu.
    private var playActions: [Action] {
        if HadithRow.isBeingRead(speech.currentText, book: book, hadith: hadith) {
            return [Action(id: "stop", title: String(localized: "Stop"), systemImage: "stop.fill",
                           accessibilityLabel: String(localized: "Stop Reading"), action: {
                settings.hapticFeedback()
                ArabicSpeech.shared.stop()
            })]
        }
        var list: [Action] = []
        if canArabic {
            list.append(Action(id: "playArabic", title: String(localized: "Play Arabic"), systemImage: "play.fill", action: {
                settings.hapticFeedback()
                speak(arabic: true)
            }))
        }
        if canEnglish {
            list.append(Action(id: "playEnglish", title: String(localized: "Play English"), systemImage: "play.fill", action: {
                settings.hapticFeedback()
                speak(arabic: false)
            }))
        }
        return list
    }

    private var canArabic: Bool { ArabicSpeech.shared.isAvailable && !offers.arabicToSpeak.isEmpty }
    private var canEnglish: Bool { ArabicSpeech.shared.isEnglishAvailable && !offers.englishToSpeak.isEmpty }

    /// Reads the hadith aloud and closes the sheet, as Play This Ayah does, unless Keep Sheet Open While
    /// Playing is on: the row behind it wears the reading wash while the voice reads.
    private func speak(arabic: Bool) {
        if arabic {
            ArabicSpeech.shared.speak(offers.arabicToSpeak, rate: 0.42)
        } else {
            ArabicSpeech.shared.speakEnglish(offers.englishToSpeak)
        }
        if !settings.keepAyahSheetOpenOnPlay { dismiss() }
    }

    /// The ⋯ menu's study, laid flat: Open in Hadith in a study sheet, See Explanation, Chain of
    /// Narrators, then Study Hadith's rows (the tree, similar narrations, sunnah.com, the summary).
    private var studyActions: [Action] {
        var list: [Action] = []
        if let openInBook {
            list.append(Action(id: "open", title: OpenInTab.hadithTitle, systemImage: OpenInTab.hadithSymbol, action: {
                settings.hapticFeedback()
                dismiss()
                openInBook(book.slug, hadith.idInBook)
            }))
        }
        if offers.explanation {
            list.append(request(.explanation, id: "explanation", title: String(localized: "See Explanation"),
                                systemImage: "text.book.closed"))
        }
        if offers.chain {
            list.append(request(.chain, id: "chain", title: String(localized: "Chain of Narrators"),
                                systemImage: "point.3.connected.trianglepath.dotted",
                                count: counts.narrators, words: HadithReachLine.lengthWords))
        }
        if offers.tree {
            list.append(request(.tree, id: "tree", title: String(localized: "Tree of Narrators"),
                                systemImage: "arrow.triangle.branch", count: counts.chains, words: HadithActionCounts.chains))
        }
        if offers.similar {
            list.append(request(.similar, id: "similar", title: String(localized: "Similar Hadiths"),
                                systemImage: "doc.text.magnifyingglass", count: counts.similar, words: HadithActionCounts.hadiths))
        }
        if let url = offers.sunnahURL {
            list.append(Action(id: "sunnah", title: String(localized: "Open on Sunnah.com"), systemImage: "safari", action: {
                settings.hapticFeedback()
                UIApplication.shared.open(url)
            }))
        }
        if offers.summarize {
            list.append(request(.summarize, id: "summarize", title: String(localized: "Summarize with AI"),
                                systemImage: "text.append"))
        }
        return list
    }

    /// Select Text and, in the chapter reader, Select Hadiths (the ayah sheet's Select Ayahs).
    private var textActions: [Action] {
        var list = [request(.selectText, id: "selectText", title: String(localized: "Select Text"),
                            systemImage: "selection.pin.in.out")]
        if let onSelectHadiths {
            list.append(Action(id: "selectHadiths", title: String(localized: "Select Hadiths"), systemImage: "checkmark.circle", action: {
                settings.hapticFeedback()
                dismiss()
                onSelectHadiths()
            }))
        }
        return list
    }

    private func request(_ kind: Request, id: String, title: String, systemImage: String,
                         count: Int = 0, words: (Int) -> String = { _ in "" }) -> Action {
        Action(id: id, title: title, systemImage: systemImage, accessibilityLabel: count > 0 ? title + ", " + words(count) : nil,
               badge: count > 0 ? count : nil, menuSubtitle: count > 0 ? words(count) : nil, action: {
            settings.hapticFeedback()
            onRequest(kind)
        })
    }

    // MARK: Controls

    /// The Button or Menu behind an action, under any label.
    @ViewBuilder
    private func control<L: View>(for item: Action, @ViewBuilder label: () -> L) -> some View {
        switch item.kind {
        case .noteMenu:
            Menu {
                noteMenuRow
            } label: {
                label()
            }

        case .button:
            Button(action: item.action) {
                label()
            }
            .buttonStyle(.plain)
        }
    }

    private var noteMenuRow: some View {
        NoteMenuRow {
            onRequest(.note)
        } remove: {
            userData.removeNoteWithUndo(slug: book.slug, idInBook: hadith.idInBook)
        }
    }

    /// Bookmark and Note over the highlighter's dots: a tap on one paints the hadith (and bookmarks it), a tap on the
    /// color it wears lifts it.
    private var markPanel: some View {
        VStack(spacing: 0) {
            grid(stripActions.filter { Self.markIDs.contains($0.id) }, columns: 2)
            Divider()
                .padding(.horizontal, 14)
            ActionHighlightDots(current: highlight, accent: accent) { color in
                userData.setHighlight(book: book, hadith: hadith, color: highlight == color ? nil : color)
            }
        }
        .actionStripGlass(accent)
    }

    private static let markIDs: Set<String> = ["bookmark", "note"]
    private var shareActions: [Action] { stripActions.filter { !Self.markIDs.contains($0.id) } + textActions }

    /// Actions on one ground, in the ayah sheet's columns (`ActionGrid`).
    private func panel(_ items: [Action], columns: Int? = nil) -> some View {
        grid(items, columns: columns)
            .actionStripGlass(accent)
    }

    private func grid(_ items: [Action], columns: Int? = nil) -> some View {
        ActionGrid(items: items, title: \.title, rowWidth: rowWidth, columns: columns) { item, size in
            control(for: item) {
                ActionStripLabel(title: item.title, systemImage: item.systemImage, color: accent, titleSize: size, badge: item.badge)
            }
            .accessibilityLabel(item.accessibilityLabel ?? item.title)
        }
    }

    // MARK: The ⋯ at the top right

    @ViewBuilder
    private func menuRow(_ item: Action?) -> some View {
        if let item {
            if let subtitle = item.menuSubtitle {
                Button(action: item.action) {
                    AyahMenuCaptionedLabel(title: item.title, subtitle: subtitle, systemImage: item.systemImage)
                }
            } else {
                Button(action: item.action) { Label(item.title, systemImage: item.systemImage) }
            }
        }
    }

    /// The ayah sheet's ⋯ (`AyahActionsSheet.moreMenu`), row for row: mark, study, the text, then the sheet's two
    /// switches. Built from this sheet's own actions, so a row and the button below it are the same thing.
    private var moreMenu: some View {
        let strip = stripActions
        let study = studyActions
        func item(_ id: String, in list: [Action]) -> Action? { list.first { $0.id == id } }
        let tree = item("tree", in: study)
        let similar = item("similar", in: study)
        let sunnah = item("sunnah", in: study)
        let summarize = item("summarize", in: study)
        return Menu {
            MenuRow {
                if let bookmark = item("bookmark", in: strip) {
                    Toggle(isOn: Binding(get: { isBookmarked }, set: { _ in bookmark.action() })) {
                        Label("Bookmark", systemImage: bookmark.systemImage)
                    }
                    .toggleStyle(.automatic)
                }
                if let copy = item("copy", in: strip) {
                    Button(action: copy.action) { Label("Copy", systemImage: copy.systemImage) }
                }
                if let share = item("share", in: strip) {
                    Button(action: share.action) { Label("Share", systemImage: share.systemImage) }
                }
            }
            HighlightMenuRow(
                current: highlight,
                settings: settings,
                toggle: { color in
                    userData.setHighlight(book: book, hadith: hadith, color: highlight == color ? nil : color)
                },
                remove: { userData.setHighlight(book: book, hadith: hadith, color: nil) }
            )
            if note == nil {
                Button {
                    settings.hapticFeedback()
                    onRequest(.note)
                } label: {
                    Label("Add Note", systemImage: "note.text")
                }
            } else {
                noteMenuRow
            }
            Divider()
            menuRow(item("open", in: study))
            menuRow(item("explanation", in: study))
            menuRow(item("chain", in: study))
            if tree != nil || similar != nil || sunnah != nil || summarize != nil {
                Menu {
                    menuRow(tree)
                    menuRow(similar)
                    if let sunnah {
                        Divider()
                        menuRow(sunnah)
                    }
                    if let summarize {
                        Divider()
                        menuRow(summarize)
                    }
                } label: {
                    Label("Study Hadith", systemImage: "books.vertical")
                }
            }
            Divider()
            ForEach(textActions) { menuRow($0) }
            Divider()
            ActionSheetSwitches(offersPlaying: canArabic || canEnglish)
        } label: {
            Image(systemName: "ellipsis")
                .accessibilityLabel(Text("Hadith Actions"))
        }
        .accessibilityIdentifier("hadithSheetOptions")
    }

    // MARK: The hadith

    /// A hadith longer than this many characters in either language opens folded to its start.
    private static let foldLength = 220
    /// The card's Arabic, a size up from the English under it, as the ayah card's is.
    private static let arabicSize: CGFloat = 21

    /// The narration without its chain, when the chain index knows where the chain ends; else all of it.
    private static func matn(of arabic: String, book: HadithCatalogBook, hadith: HadithBookData.Hadith) -> String {
        guard let cut = HadithChainStore.shared.matnStart(slug: book.slug, idInBook: hadith.idInBook, arabic: arabic),
              let parts = HadithChainCut.split(arabic, at: cut, spans: []),
              !parts.matn.isEmpty else { return arabic }
        return parts.matn
    }

    /// The hadith itself, so the sheet says what was held (the ayah sheet's card): the Arabic as the
    /// reader shows it (tashkeel hidden when Hide Tashkeel is on), the English with its narrator, and
    /// the note under them. A long hadith shows its start, with Show More to read it here. Folded, the
    /// Arabic starts at the Prophet's words rather than the chain, as the English starts at its
    /// narrator: three lines of "haddathana" say nothing about which hadith was held.
    private var card: some View {
        let text = hadith.allText
        let english = [text.narrator, text.text].filter { !$0.isEmpty }.joined(separator: "\n")
        let folds = !expanded && (text.arabic.count > Self.foldLength || english.count > Self.foldLength)
        let arabic = folds ? Self.matn(of: text.arabic, book: book, hadith: hadith) : text.arabic

        // In the reader's face, through the reader's own renderers (Abu, 2026-12-20: "why not use Arabic
        // font??"): the Names of Allah painted as the reader paints them, and a long hadith opened here
        // drawn in chunks, which keeps the chosen face past the length a single Text can shape.
        let customFace = settings.hadithArabicWantsCustomFace
        let arabicFont: Font = customFace
            ? Font.arabic(settings.nonQuranArabicFontName, size: Self.arabicSize)
            : .system(size: Self.arabicSize)

        return VStack(alignment: .leading, spacing: 10) {
            if !arabic.isEmpty {
                if folds {
                    HighlightedSnippet(source: HadithTashkeel.preview(arabic), term: "",
                                       font: arabicFont, accent: settings.accentColor.color, fg: .primary,
                                       lineLimit: 3, highlightAllahNames: settings.highlightAllahNamesHadith)
                        .arabicFontDesign(custom: customFace)
                        .lineSpacing(6)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .environment(\.layoutDirection, .leftToRight)
                } else {
                    HadithArabicText(text: arabic, term: "", font: arabicFont, lineSpacing: 6)
                }
            }
            if !english.isEmpty {
                Text(english)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .lineLimit(folds ? 4 : nil)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .leftToRightContent()
            }
            // On one line where both fit, so the way it reached us takes no room from the buttons.
            let showsMore = folds || expanded
            if showsMore, counts.reach != nil {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 12) {
                        moreButton
                        Spacer(minLength: 0)
                        roadButton
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        roadButton
                        moreButton
                    }
                }
            } else if showsMore {
                moreButton
            } else {
                roadButton
            }
            if let note {
                Label(note, systemImage: "note.text")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: AyahActionsSheet.cardCornerRadius, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        )
    }

    private var moreButton: some View {
        Button {
            settings.hapticFeedback()
            withAnimation(.easeInOut) { expanded.toggle() }
        } label: {
            Label(expanded ? "Show Less" : "Show More", systemImage: expanded ? "chevron.up" : "chevron.down")
                .labelStyle(TrailingIconLabelStyle())
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(accent)
        }
        .buttonStyle(.plain)
    }

    /// How it reached us, a tap from its tree, or from its one chain.
    @ViewBuilder
    private var roadButton: some View {
        if let reach = counts.reach {
            Button {
                settings.hapticFeedback()
                onRequest(offers.tree ? .tree : .chain)
            } label: {
                HadithReachPicture(reach: reach, accent: accent).contentShape(Rectangle().inset(by: -8))
            }
            .buttonStyle(.plain)
        }
    }

    var body: some View {
        SheetNavigationContainer {
            ScrollView {
                VStack(spacing: AyahActionsSheet.actionGroupSpacing) {
                    card
                    // The ayah sheet's four sections.
                    if !playActions.isEmpty {
                        ActionSheetSection(String(localized: "Listen")) { panel(playActions, columns: playActions.count) }
                    }
                    ActionSheetSection(String(localized: "MARK")) { markPanel }
                    ActionSheetSection(String(localized: "Copy and Share")) { panel(shareActions, columns: shareActions.count) }
                    if !studyActions.isEmpty {
                        ActionSheetSection(String(localized: "Study")) { panel(studyActions) }
                    }
                }
                .readsWidth(into: $contentWidth)
                .padding(.horizontal, AyahActionsSheet.contentHorizontalPadding)
                .padding(.top, AyahActionsSheet.contentTopPadding)
                .padding(.bottom, 16)
            }
            .opensOnSkeleton(.hadiths)
            .navigationTitle(book.displayReference(hadith.displayNumber))
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    moreMenu
                }
            }
            .accentWashedBackground()
        }
        .keepScreenAwake(while: quranDisplay.ayahSheetKeepsScreenOn)
        // The UI tests' sign that this sheet is up.
        .accessibilityIdentifier("hadithActionsSheet")
    }
}

/// What the hold sheet counts of a hadith, each the number the page behind the button shows: the narrators in
/// its chain, the chains its tree joins, and the hadiths like it. 0 where there is nothing to count.
@MainActor
final class HadithActionCounts: ObservableObject {
    let narrators: Int
    let chains: Int
    let similar: Int
    /// How it reached us, for the line at the card's foot; nil where the app counts no chain of it.
    let reach: HadithIsnadTreesPack.Summary?

    init(book: HadithCatalogBook, hadith: HadithBookData.Hadith, offers: HadithActionsSheet.Offers) {
        narrators = offers.chain ? HadithChainPage.narrators(book: book, hadith: hadith) : 0
        let tree = offers.tree ? HadithIsnadTreeStore.shared.summary(slug: book.slug, idInBook: hadith.idInBook) : nil
        chains = tree?.chains ?? 0
        reach = offers.tree || offers.chain
            ? HadithIsnadTreeStore.shared.reach(slug: book.slug, idInBook: hadith.idInBook).flatMap { $0.chains > 0 ? $0 : nil } : nil
        similar = offers.similar ? SimilarHadithsStore.shared.matchCount(slug: book.slug, idInBook: hadith.idInBook) : 0
    }

    static func chains(_ count: Int) -> String {
        count == 1 ? String(localized: "1 chain") : String(localized: "\(count) chains")
    }

    static func hadiths(_ count: Int) -> String {
        count == 1 ? String(localized: "1 hadith") : String(localized: "\(count) hadiths")
    }
}

/// "Show More ⌄": the word first and the chevron after it, as the chapter heading's Show More reads.
private struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.title
            configuration.icon
        }
    }
}
#endif
