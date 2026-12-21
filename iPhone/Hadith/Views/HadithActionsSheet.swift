import SwiftUI

#if os(iOS)
/// What a hold on a hadith opens: the hadith on top and its actions under it, in the ayah actions
/// sheet's layout (`AyahActionsSheet`; Abu, 2026-12-13: "Hadith gets Quran-only features"). Until then
/// a hold lifted the row into a context menu, where a hold on an ayah opens its sheet. The ⋯ beside
/// the row keeps the menu, as the ayah row's does.
///
/// One strip for what a hold is most often for (Play, Bookmark, Note, Copy, Share), the highlighter's
/// dots, then the rest as pills under a word per group, in the ⋯ menu's order. A group that has nothing for this hadith is left out, as the menu leaves a row out.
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

    /// The rows' width, which their titles' shared size is worked out from.
    @State private var contentWidth: CGFloat = 0
    private var rowWidth: CGFloat { contentWidth > 0 ? contentWidth : AyahSheetMetrics.expectedRowWidth }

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

    /// The strip: Play where a voice can read the hadith, then Bookmark, Note, Copy and Share, as the
    /// ayah sheet has playing first and the same four after it.
    private var stripActions: [Action] {
        var list: [Action] = playAction.map { [$0] } ?? []
        list += [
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
        return list
    }

    private var playAction: Action? {
        if HadithRow.isBeingRead(speech.currentText, book: book, hadith: hadith) {
            return Action(id: "play", title: String(localized: "Stop"), systemImage: "stop.fill",
                          accessibilityLabel: String(localized: "Stop Reading"), action: {
                settings.hapticFeedback()
                ArabicSpeech.shared.stop()
            })
        }
        if canArabic && canEnglish {
            return Action(id: "play", title: String(localized: "Play"), systemImage: "play.fill",
                          kind: .playMenu, accessibilityLabel: String(localized: "Play Hadith"))
        }
        guard canArabic || canEnglish else { return nil }
        // One voice: the button reads in it, with no menu holding a single row.
        return Action(id: "play", title: String(localized: "Play"), systemImage: "play.fill",
                      accessibilityLabel: String(localized: "Play Hadith"), action: {
            settings.hapticFeedback()
            speak(arabic: canArabic)
        })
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

    /// One row of actions on one ground (`AyahActionsSheet.strip`).
    private var strip: some View {
        let items = stripActions
        let size = ActionStripLabel.titleSize(for: items.map(\.title), rowWidth: rowWidth)
        return HStack(alignment: .top, spacing: 0) {
            ForEach(items) { item in
                control(for: item) {
                    ActionStripLabel(title: item.title, systemImage: item.systemImage, color: accent, titleSize: size)
                }
                .accessibilityLabel(item.accessibilityLabel ?? item.title)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .actionStripGlass(accent)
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
        let groups = self.groups
        let size = AyahSheetPillLabel.pairedTitleSize(
            for: groups.flatMap { AyahActionLayout.rows(of: $0.items, columns: 2) }.filter { $0.count > 1 }
                .flatMap { $0 }.map { ($0.title, false) },
            rowWidth: rowWidth)
        return VStack(alignment: .leading, spacing: AyahActionsSheet.actionGroupSpacing) {
            ForEach(groups, id: \.title) { group in
                VStack(alignment: .leading, spacing: AyahActionsSheet.sectionHeaderSpacing) {
                    AyahSheetSectionHeader(title: group.title)
                    VStack(spacing: AyahActionsSheet.actionTileSpacing) {
                        ForEach(AyahActionLayout.rows(of: group.items, columns: 2), id: \.first?.id) { row in
                            HStack(spacing: AyahActionsSheet.actionTileSpacing) {
                                ForEach(row) { item in
                                    pill(item, paired: row.count > 1, titleSize: size)
                                }
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func pill(_ item: Action, paired: Bool, titleSize: CGFloat) -> some View {
        control(for: item) {
            AyahSheetPillLabel(title: item.title, systemImage: item.systemImage, paired: paired, titleSize: titleSize)
        }
        .ayahSheetPillGlass()
        .accessibilityLabel(item.accessibilityLabel ?? item.title)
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
                    HighlightedSnippet(source: HadithTashkeel.shown(HadithArabicChunks.preview(arabic)), term: "",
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
                    strip
                    highlightPalette
                    pillSections
                }
                .readsWidth(into: $contentWidth)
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
