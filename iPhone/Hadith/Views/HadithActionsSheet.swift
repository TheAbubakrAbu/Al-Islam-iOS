import SwiftUI

#if os(iOS)
/// What a hold on a hadith opens: the hadith on top and its actions under it, in the ayah actions
/// sheet's layout (`AyahActionsSheet`; Abu, 2026-12-13: "Hadith gets Quran-only features"). Until then
/// a hold lifted the row into a context menu, where a hold on an ayah opens its sheet. The ⋯ beside
/// the row keeps the menu, as the ayah row's does.
///
/// Square buttons for what a hold is most often for (Bookmark, Note, Play), Copy and Share in one row
/// under them, the highlighter's dots, then the rest as pills under a word per group, in the ⋯
/// menu's order. A group that has nothing for this hadith is left out, as the menu leaves a row out.
///
/// The sheet never presents another sheet. The note editor, Share Hadith, Select Text and the study
/// sheets are asked of the row (`onRequest`), which closes this one and opens the next once it is
/// down, so a sheet is never stacked on a sheet (the ayah sheet's rule).
struct HadithActionsSheet: View {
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
    /// Ayahs). Nil where the host has no select mode: no pill then.
    var onSelectHadiths: (() -> Void)? = nil
    let onRequest: (Request) -> Void

    /// The card shows the start of a long hadith until Show More (the actions stay in reach).
    @State private var expanded = false

    private var isBookmarked: Bool { userData.isBookmarked(slug: book.slug, idInBook: hadith.idInBook) }
    private var note: String? { userData.note(slug: book.slug, idInBook: hadith.idInBook) }
    private var highlight: AyahHighlightColor? { userData.highlight(slug: book.slug, idInBook: hadith.idInBook) }
    private var accent: Color { settings.accentColor.accent1 }

    // MARK: The actions

    private struct Action: Identifiable {
        enum Kind { case button, noteMenu, playMenu }

        let id: String
        let title: String
        let systemImage: String
        var kind: Kind = .button
        var accessibilityLabel: String? = nil
        var action: () -> Void = {}
    }

    /// The squares: Bookmark, Note, and Play where a voice can read the hadith (the ayah sheet's
    /// Bookmark, Note, Play and Play From; a hadith has no recitation to carry on from).
    private var quickActions: [Action] {
        var list: [Action] = [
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
        ]

        if HadithRow.isBeingRead(speech.currentText, book: book, hadith: hadith) {
            list.append(Action(id: "play", title: String(localized: "Stop"), systemImage: "stop.fill",
                               accessibilityLabel: String(localized: "Stop Reading"), action: {
                settings.hapticFeedback()
                ArabicSpeech.shared.stop()
            }))
        } else if canArabic && canEnglish {
            list.append(Action(id: "play", title: String(localized: "Play"), systemImage: "play.fill",
                               kind: .playMenu, accessibilityLabel: String(localized: "Play Hadith")))
        } else if canArabic || canEnglish {
            // One voice: the square reads in it, with no menu holding a single row.
            list.append(Action(id: "play", title: String(localized: "Play"), systemImage: "play.fill",
                               accessibilityLabel: String(localized: "Play Hadith"), action: {
                settings.hapticFeedback()
                speak(arabic: canArabic)
            }))
        }
        return list
    }

    private var canArabic: Bool { ArabicSpeech.shared.isAvailable && !offers.arabicToSpeak.isEmpty }
    private var canEnglish: Bool { ArabicSpeech.shared.isEnglishAvailable && !offers.englishToSpeak.isEmpty }

    /// Reads the hadith aloud and closes the sheet, as Play This Ayah does: the row behind it wears
    /// the reading wash while the voice reads.
    private func speak(arabic: Bool) {
        if arabic {
            ArabicSpeech.shared.speak(offers.arabicToSpeak, rate: 0.42)
        } else {
            ArabicSpeech.shared.speakEnglish(offers.englishToSpeak)
        }
        dismiss()
    }

    /// Copy Hadith and Share Hadith, one row as wide as the sheet under the squares.
    private var copyShareActions: [Action] {
        [
            Action(id: "copy", title: String(localized: "Copy Hadith"), systemImage: "doc.on.doc", action: {
                settings.hapticFeedback()
                HadithShareSheet.copyToPasteboard(book: book, hadiths: [hadith])
                dismiss()
            }),
            Action(id: "share", title: String(localized: "Share Hadith"), systemImage: "square.and.arrow.up", action: {
                settings.hapticFeedback()
                onRequest(.share)
            }),
        ]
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
                                systemImage: "point.3.connected.trianglepath.dotted"))
        }
        if offers.tree {
            list.append(request(.tree, id: "tree", title: String(localized: "Tree of Narrators"),
                                systemImage: "arrow.triangle.branch"))
        }
        if offers.similar {
            list.append(request(.similar, id: "similar", title: String(localized: "Similar Hadiths"),
                                systemImage: "doc.text.magnifyingglass"))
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

    private func request(_ kind: Request, id: String, title: String, systemImage: String) -> Action {
        Action(id: id, title: title, systemImage: systemImage, action: {
            settings.hapticFeedback()
            onRequest(kind)
        })
    }

    private var groups: [(title: String, items: [Action])] {
        [(String(localized: "Study"), studyActions), (String(localized: "Text"), textActions)]
            .filter { !$0.1.isEmpty }
    }

    // MARK: Controls

    /// The Button or Menu behind an action, under any label.
    @ViewBuilder
    private func control<L: View>(for item: Action, @ViewBuilder label: () -> L) -> some View {
        switch item.kind {
        case .noteMenu:
            Menu {
                Button {
                    settings.hapticFeedback()
                    onRequest(.note)
                } label: {
                    Label("Edit Note", systemImage: "note.text")
                }

                Button(role: .destructive) {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) {
                        userData.removeNoteWithUndo(slug: book.slug, idInBook: hadith.idInBook)
                    }
                } label: {
                    Label("Remove Note", systemImage: "minus.circle")
                }
            } label: {
                label()
            }

        case .playMenu:
            // The ⋯ menu's Play Hadith submenu.
            Menu {
                Button {
                    settings.hapticFeedback()
                    speak(arabic: true)
                } label: {
                    Label("Arabic", systemImage: "speaker.wave.2")
                }
                Button {
                    settings.hapticFeedback()
                    speak(arabic: false)
                } label: {
                    Label("English", systemImage: "speaker.wave.2")
                }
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

    /// The squares, one width each, filling the row (`AyahActionsSheet.quickRow`).
    private var quickRow: some View {
        HStack(spacing: AyahActionsSheet.actionTileSpacing) {
            ForEach(quickActions) { item in
                control(for: item) {
                    VStack(spacing: 7) {
                        Image(systemName: item.systemImage)
                            .font(.system(size: 20, weight: .semibold))
                            .frame(height: 24)
                        Text(item.title)
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .allowsTightening(true)
                            .dynamicTypeSize(...DynamicTypeSize.large)
                    }
                    .padding(.horizontal, 4)
                    .foregroundStyle(accent)
                    .frame(maxWidth: .infinity)
                    .frame(height: AyahActionsSheet.squareHeight)
                    .contentShape(RoundedRectangle(cornerRadius: AyahActionsSheet.actionTileCornerRadius, style: .continuous))
                }
                .conditionalGlassEffect(useColor: 0.16, customTint: accent, inRow: true,
                                        cornerRadius: AyahActionsSheet.actionTileCornerRadius)
                .accessibilityLabel(item.accessibilityLabel ?? item.title)
            }
        }
        .padding(.top, 2)
    }

    private var copyShareRow: some View {
        HStack(spacing: AyahActionsSheet.actionTileSpacing) {
            ForEach(copyShareActions) { item in
                pill(item)
            }
        }
    }

    /// The highlighter's six colors as dots in one row (`AyahActionsSheet.highlightPalette`): a tap
    /// paints the hadith (and bookmarks it), a tap on the color it wears lifts it.
    private var highlightPalette: some View {
        let current = highlight
        return HStack(spacing: 0) {
            Image(systemName: "highlighter")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(current?.color ?? accent)
                .frame(width: 36)
                .accessibilityHidden(true)
            ForEach(AyahHighlightColor.allCases) { color in
                let on = current == color
                Button {
                    settings.hapticFeedback()
                    withAnimation(.easeInOut) {
                        userData.setHighlight(book: book, hadith: hadith, color: on ? nil : color)
                    }
                } label: {
                    Circle()
                        .fill(color.color)
                        .frame(width: on ? 30 : 24, height: on ? 30 : 24)
                        .overlay(Circle().strokeBorder(Color.white.opacity(on ? 0.95 : 0), lineWidth: 2.5))
                        .overlay {
                            if on {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 12, weight: .heavy))
                                    .foregroundColor(.white)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(color.title))
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(.horizontal, 8)
        .frame(minHeight: 52)
        .conditionalGlassEffect(useColor: AyahActionsSheet.actionTileTint, customTint: current?.color ?? accent,
                                inRow: true, cornerRadius: AyahActionsSheet.actionTileCornerRadius)
    }

    /// The rest as pills, a word over each group, two to a row (`AyahActionsSheet.pillSections`).
    private var pillSections: some View {
        VStack(alignment: .leading, spacing: AyahActionsSheet.actionGroupSpacing) {
            ForEach(groups, id: \.title) { group in
                VStack(alignment: .leading, spacing: AyahActionsSheet.sectionHeaderSpacing) {
                    AyahSheetSectionHeader(title: group.title)
                    VStack(spacing: AyahActionsSheet.actionTileSpacing) {
                        ForEach(AyahActionLayout.rows(of: group.items, columns: 2), id: \.first?.id) { row in
                            HStack(spacing: AyahActionsSheet.actionTileSpacing) {
                                ForEach(row) { item in
                                    pill(item)
                                }
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func pill(_ item: Action) -> some View {
        control(for: item) {
            HStack(spacing: 7) {
                Image(systemName: item.systemImage)
                    .font(.system(size: 14, weight: .semibold))
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .allowsTightening(true)
            }
            .foregroundStyle(accent)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .frame(height: AyahActionsSheet.pillHeight)
            .contentShape(Capsule())
            .dynamicTypeSize(...DynamicTypeSize.large)
        }
        .conditionalGlassEffect(useColor: AyahActionsSheet.actionTileTint, customTint: accent, inRow: true,
                                cornerRadius: AyahActionsSheet.pillHeight / 2)
        .accessibilityLabel(item.accessibilityLabel ?? item.title)
    }

    // MARK: The hadith

    /// A hadith longer than this many characters in either language opens folded to its start.
    private static let foldLength = 220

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

        return VStack(alignment: .leading, spacing: 10) {
            if !arabic.isEmpty {
                Text(HadithTashkeel.shown(arabic))
                    .font(settings.hadithArabicWantsCustomFace
                          ? Font.arabic(settings.nonQuranArabicFontName, size: 21)
                          : .system(size: 21))
                    .lineSpacing(6)
                    .multilineTextAlignment(.trailing)
                    .lineLimit(folds ? 3 : nil)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .environment(\.layoutDirection, .leftToRight)
            }
            if !english.isEmpty {
                Text(english)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .lineLimit(folds ? 4 : nil)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .leftToRightContent()
            }
            if folds || expanded {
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

    var body: some View {
        SheetNavigationContainer {
            ScrollView {
                VStack(spacing: AyahActionsSheet.contentSpacing) {
                    card
                    quickRow
                    copyShareRow
                    highlightPalette
                    pillSections
                }
                .padding(.horizontal, AyahActionsSheet.contentHorizontalPadding)
                .padding(.top, AyahActionsSheet.contentTopPadding)
                .padding(.bottom, 16)
            }
            .navigationTitle(book.displayReference(hadith.displayNumber))
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
            .accentWashedBackground()
        }
        // The UI tests' sign that this sheet is up.
        .accessibilityIdentifier("hadithActionsSheet")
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
