#if os(iOS)
import SwiftUI

// MARK: - The word

/// A word of the Quran as Share Word sends it: what the word card shows about it, gathered when Share is
/// tapped (Hafs, as the card is).
struct SharedWord: Identifiable {
    /// A tajweed rule on the word: its own name, what it is in plain words, its length and its color.
    struct Rule: Identifiable {
        let id: String
        let name: String
        let english: String
        let counts: String?
        let color: UIColor

        /// As the card's chip reads: the plain name the word card gives it, and its length where the name
        /// does not already say it ("Madd Letters (2 Counts)").
        var chip: String {
            let plain = AppLanguage.isArabicScript ? name : english
            guard let counts, plain.rangeOfCharacter(from: .decimalDigits) == nil else { return plain }
            return plain + WordGrammarText.separator + counts
        }
    }

    let surah: Surah
    let ayah: Ayah
    /// Its place among the words of the ayah's raw text.
    let token: Int
    /// The word as the reader shows it, and the same word in its tajweed colors.
    let text: String
    let painted: NSAttributedString?
    let transliteration: String
    let meaning: String
    let rules: [Rule]
    /// Its root's letters, and how many words of the Quran share it.
    let root: String?
    let rootUses: Int
    let grammar: [WordGrammarText.Fact]
    /// The whole ayah, and where the word stands in it.
    let ayahText: String
    let range: NSRange

    var id: String { "\(surah.id):\(ayah.id):\(token)" }
    /// "Al-Baqarah 2:35".
    var reference: String { "\(surah.displayName) \(surah.id):\(ayah.id)" }
    var link: AppLink { .ayah(surah: surah.id, ayah: ayah.id) }

    /// The word at `token` of its ayah. `text` and `meaning` are the card's own; the rest is read from the
    /// packs its pages read. Tajweed is left out where the reader shows another riwayah, as on the card.
    static func make(surah: Surah, ayah: Ayah, token: Int, text: String, meaning: String) -> SharedWord? {
        let raw = ayah.rawArabicText(surahId: surah.id, qiraahOverride: "")
        let tokens = WordTokens.tokens(in: raw)
        let ranges = WordTokens.ranges(in: raw)
        guard tokens.count == ranges.count, tokens.indices.contains(token) else { return nil }
        let range = ranges[token]

        let latin = WordByWordStore.shared.transliterations(surah: surah.id, ayah: ayah.id)
        let grammar = WordGrammarStore.shared.grammar(surah: surah.id, ayah: ayah.id, token: token, tokenText: tokens[token])
        let root = MorphologyStore.shared.root(surah: surah.id, ayah: ayah.id, token: token)

        var rules: [Rule] = []
        var painted: NSAttributedString?
        if Settings.shared.isHafsDisplay {
            let store = TajweedStore.shared
            let causes = store.ruleCauses(surah: surah.id, ayah: ayah.id, text: raw, wordRange: range)
            rules = store.wordRules(surah: surah.id, ayah: ayah.id, text: raw, wordRange: range).map { rule in
                let named = causes[rule]?.named
                return Rule(id: rule.id,
                            name: AppLanguage.isArabicScript ? (named?.arabic ?? rule.arabicTitle) : (named?.name ?? rule.transliteration),
                            english: rule.englishTitle, counts: rule.countLabel, color: UIColor(rule.color))
            }
            painted = store.attributedText(surah: surah.id, ayah: ayah.id, text: raw)
                .flatMap { WordTokens.styledToken(token, in: $0, expecting: tokens.count) }
                .map { NSAttributedString($0) }
        }
        return SharedWord(
            surah: surah, ayah: ayah, token: token, text: text, painted: painted,
            transliteration: latin.flatMap { $0.indices.contains(token) ? $0[token] : nil } ?? "",
            meaning: meaning, rules: rules,
            root: root?.root.letters, rootUses: root.map { MorphologyStore.shared.occurrences(ofRoot: $0.id).count } ?? 0,
            grammar: grammar.map { WordGrammarText.facts($0, root: nil, lemma: nil).filter { !$0.arabic } } ?? [],
            ayahText: raw, range: range
        )
    }

    /// The parts a share can carry beside the word itself, which always goes.
    struct Parts: Equatable {
        var transliteration = true
        var meaning = true
        var tajweed = true
        var root = true
        var grammar = true
        var ayah = false
        var reference = true
    }

    /// "5 times in the Quran", of its root.
    var rootLine: String {
        rootUses == 1 ? String(localized: "once in the Quran") : String(localized: "\(rootUses) times in the Quran")
    }

    /// The words as the text share and the card's Copy Text send them: a part the word does not have is
    /// left out.
    func composed(_ parts: Parts) -> String {
        var blocks: [String] = []
        var opening = [text]
        if parts.transliteration, !transliteration.isEmpty { opening.append(transliteration) }
        if parts.meaning, !meaning.isEmpty { opening.append(meaning) }
        blocks.append(opening.joined(separator: "\n"))
        if parts.tajweed, !rules.isEmpty {
            let lines = rules.map { rule -> String in
                var line = "• \(rule.name)"
                if !AppLanguage.isArabicScript { line += " (\(rule.english))" }
                if let counts = rule.counts { line += ", \(counts)" }
                return line
            }
            blocks.append(([String(localized: "Tajweed")] + lines).joined(separator: "\n"))
        }
        if parts.root, let root {
            blocks.append(String(localized: "Root: \(root)") + "\n" + rootLine)
        }
        if parts.grammar, !grammar.isEmpty {
            let lines = grammar.map { "• \($0.label): \($0.value)" }
            blocks.append(([String(localized: "Grammar")] + lines).joined(separator: "\n"))
        }
        if parts.ayah { blocks.append(ayahText) }
        if parts.reference { blocks.append(reference) }
        return blocks.joined(separator: "\n\n")
    }
}

// MARK: - The sheet

/// Share Word: the Share Ayah, Share Hadith and Share Letter sheet, for one word of the Quran (Abu,
/// 2026-12-23: "Allow me to share word for double tap word and I can customize what to share: the tajweed,
/// the root, the grammar, etc"). A card, text, or the link to its ayah; the chips are the word card's own
/// pages, and only the ones this word has.
struct ShareWordSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @Environment(\.presentationMode) private var presentationMode

    let word: SharedWord

    // What travels with the share, remembered so the sheet reopens the way it was left.
    @AppStorage("shareWordTransliteration") private var includeTransliteration = true
    @AppStorage("shareWordMeaning") private var includeMeaning = true
    @AppStorage("shareWordTajweed") private var includeTajweed = true
    @AppStorage("shareWordRoot") private var includeRoot = true
    @AppStorage("shareWordGrammar") private var includeGrammar = true
    @AppStorage("shareWordAyah") private var includeAyah = false
    @AppStorage("shareWordReference") private var includeReference = true
    /// The mode last used; never Link (`ActionMode.restored`).
    @AppStorage("shareWordLastActionMode") private var storedActionModeRaw: String = ActionMode.image.rawValue
    /// The card's design (`ShareBackdrop`).
    @AppStorage("shareWordBackdrop") private var storedBackdrop = ShareBackdrop.classic.rawValue

    @State private var actionMode: ActionMode = .image
    @State private var generatedImage: UIImage?
    @State private var activityItems: [Any] = []
    @State private var showingActivityView = false
    @State private var didCompleteShare = false
    @State private var didInit = false
    @State private var didFinishInitialSetup = false
    @State private var isGeneratingImage = false
    @State private var isSharing = false
    /// The last render to START wins, never the last to finish (ShareName's guard).
    @State private var imageGenerationID = 0
    private static let shareImageQueue = DispatchQueue(label: "app.shareWord.imageGeneration", qos: .userInitiated)

    private var parts: SharedWord.Parts {
        SharedWord.Parts(transliteration: includeTransliteration, meaning: includeMeaning, tajweed: includeTajweed,
                         root: includeRoot, grammar: includeGrammar, ayah: includeAyah, reference: includeReference)
    }

    private var composed: String { word.composed(parts) }

    var body: some View {
        SheetNavigationContainer {
            VStack(spacing: 0) {
                Picker("Action Mode", selection: $actionMode) {
                    Text("Image").tag(ActionMode.image)
                    Text("Text").tag(ActionMode.text)
                    Text("Link").tag(ActionMode.link)
                }
                .pickerStyle(SegmentedPickerStyle())
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 6)

                GeometryReader { slot in
                    preview(in: slot.size)
                        .frame(width: slot.size.width, height: slot.size.height)
                }
                .scaleEffect(isSharing ? 0.98 : 1)
                .animation(.easeInOut(duration: 0.2), value: actionMode)
                .animation(.easeInOut, value: isSharing)

                if actionMode != .link {
                    VStack(spacing: 12) {
                        if actionMode == .image { ShareStyleRow(selection: $storedBackdrop) }
                        includeRow
                    }
                    .padding(.top, 10)
                }

                ShareSheetActions(isSharing: isSharing, copy: performCopy, share: performShare)
                    .sheet(isPresented: $showingActivityView) {
                        ActivityView(activityItems: activityItems, onComplete: { didCompleteShare = $0 })
                            .presentationDetents([.medium])
                    }
            }
            .navigationTitle("Share Word")
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accentWashedBackground()
        }
        .accentColor(settings.accentColor.color)
        .onAppear {
            guard !didInit else { return }
            didInit = true
            withAnimation {
                actionMode = ActionMode.restored(storedActionModeRaw)
                generatePreviewImage()
            }
            DispatchQueue.main.async { didFinishInitialSetup = true }
        }
        .onChange(of: storedBackdrop) { _ in
            guard didFinishInitialSetup else { return }
            generatePreviewImage()
        }
        .onChange(of: parts) { _ in
            guard didFinishInitialSetup else { return }
            settings.hapticFeedback()
            generatePreviewImage()
        }
        .onChange(of: actionMode) { newValue in
            if didFinishInitialSetup { settings.hapticFeedback() }
            if newValue != .link { storedActionModeRaw = newValue.rawValue }
            if newValue == .image && generatedImage == nil { generatePreviewImage() }
        }
        .onChange(of: showingActivityView) { open in
            // Close only after a COMPLETED share; on cancel the preview stays as it was set up.
            if !open && didCompleteShare {
                AppReviewManager.shared.notePause()
                presentationMode.wrappedValue.dismiss()
            }
        }
    }

    @ViewBuilder
    private func preview(in slot: CGSize) -> some View {
        ZStack {
            switch actionMode {
            case .link:
                ShareLinkPreview(title: word.reference, link: word.link)
            case .image:
                if let img = generatedImage {
                    ShareCardPreview(image: img, slot: slot, dimmed: isGeneratingImage) {
                        ShareCopyMenu(text: composed, image: img)
                    }
                } else {
                    LoadingStateView(message: nil, symbol: "photo", size: .page)
                }
            case .text:
                ShareTextPreview(text: AttributedString(composed), slot: slot, leftToRight: !AppLanguage.isRightToLeft) {
                    ShareCopyMenu(text: composed, image: generatedImage)
                }
            }
        }
    }

    /// One chip for each part the word has. The word itself always goes, so no chip has to stay on.
    private var includeRow: some View {
        CenteredChipFlow(spacing: 8) {
            if !word.transliteration.isEmpty {
                ShareIncludeChip("Transliteration", isOn: includeTransliteration) { includeTransliteration = $0 }
            }
            if !word.meaning.isEmpty {
                ShareIncludeChip("Meaning", isOn: includeMeaning) { includeMeaning = $0 }
            }
            if !word.rules.isEmpty {
                ShareIncludeChip("Tajweed", isOn: includeTajweed) { includeTajweed = $0 }
            }
            if word.root != nil {
                ShareIncludeChip("Root", isOn: includeRoot) { includeRoot = $0 }
            }
            if !word.grammar.isEmpty {
                ShareIncludeChip("Grammar", isOn: includeGrammar) { includeGrammar = $0 }
            }
            ShareIncludeChip("Ayah", isOn: includeAyah) { includeAyah = $0 }
            ShareIncludeChip("Reference", isOn: includeReference) { includeReference = $0 }
        }
        .padding(.horizontal, 16)
    }

    private func animateShare(completion: @escaping () -> Void) {
        withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) { isSharing = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            completion()
            withAnimation(.easeOut(duration: 0.18)) { isSharing = false }
        }
    }

    private func presentShareSheet(with items: [Any]) {
        animateShare {
            didCompleteShare = false
            activityItems = items
            showingActivityView = true
        }
    }

    private func performCopy() {
        settings.hapticFeedback()
        AppReviewManager.shared.celebrate(.small)
        switch actionMode {
        case .link:
            AppClipboard.copy(word.link.url.absoluteString)
            presentationMode.wrappedValue.dismiss()
        case .text:
            AppClipboard.copy(composed)
            presentationMode.wrappedValue.dismiss()
        case .image:
            withCurrentImage { img in
                AppClipboard.copy(img)
                presentationMode.wrappedValue.dismiss()
            }
        }
    }

    private func performShare() {
        switch actionMode {
        case .link:
            presentShareSheet(with: [AppLinkShareItem(link: word.link, title: word.reference)])
        case .text:
            presentShareSheet(with: [composed])
        case .image:
            withCurrentImage { img in presentShareSheet(with: [img]) }
        }
    }

    /// The card on screen, or the one still being drawn.
    private func withCurrentImage(_ use: @escaping (UIImage) -> Void) {
        if !isGeneratingImage, let img = generatedImage { use(img) } else { generatePreviewImage(completion: use) }
    }

    // MARK: Card rendering

    /// Everything the card is drawn from, read on the main actor before the render changes queues.
    struct RenderInput {
        var word: SharedWord
        var parts: SharedWord.Parts
        var arabicFontName: String
        var ayahNumber: String
        var accent: UIColor
        var screenWidth: CGFloat
        var backdrop: ShareBackdrop
    }

    @MainActor static func renderInput(_ word: SharedWord, parts: SharedWord.Parts, backdrop: ShareBackdrop) -> RenderInput {
        RenderInput(
            word: word, parts: parts,
            // The word card's own face: the reader's, for Hafs.
            arabicFontName: Settings.shared.quranArabicFontName(for: nil),
            ayahNumber: AyahNumberGlue.suffix(AyahNumberGlue.number(word.ayah.id)),
            accent: Settings.shared.accentColor.color.uiColor,
            screenWidth: min(UIScreen.main.bounds.width, ShareAyahRender.maxImageWidth),
            backdrop: backdrop
        )
    }

    private func generatePreviewImage(completion: @escaping (UIImage) -> Void = { _ in }) {
        let input = Self.renderInput(word, parts: parts, backdrop: ShareBackdrop(rawValue: storedBackdrop) ?? .classic)
        let generationID = imageGenerationID + 1
        imageGenerationID = generationID
        // The previous card stays on screen, dimmed, while this one is drawn.
        isGeneratingImage = true
        Self.shareImageQueue.async {
            let stillCurrent = DispatchQueue.main.sync { self.imageGenerationID == generationID }
            guard stillCurrent else { return }
            let img: UIImage = autoreleasepool { Self.drawImage(input) }
            DispatchQueue.main.async {
                guard self.imageGenerationID == generationID else { return }
                withAnimation(.easeInOut(duration: 0.15)) {
                    self.generatedImage = img
                    self.isGeneratingImage = false
                }
                if self.actionMode == .image { self.activityItems = [img] }
                completion(img)
            }
        }
    }

    /// The card, on the composer every share card uses (ShareCard.swift), in the Letter card's grammar:
    /// the word is the hero, large and centered, with how it is said and what it means under it; under the
    /// rule its tajweed, its root and its grammar, each under its own small label, then the ayah with the
    /// word lit.
    static func drawImage(_ input: RenderInput) -> UIImage {
        let word = input.word
        let parts = input.parts
        let backdrop = input.backdrop
        let inks = ShareCardInks(backdrop: backdrop, readerAccent: input.accent)
        let palette = inks.palette
        let width = ShareCardComposer.width(screenWidth: input.screenWidth)

        let base = UIFont.preferredFont(forTextStyle: .body).pointSize
        func arabic(_ size: CGFloat) -> UIFont {
            UIFont(name: input.arabicFontName, size: size.rounded()) ?? UIFont.roundedSystemFont(ofSize: size.rounded())
        }
        let chipFont = UIFont.roundedSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .footnote).pointSize, weight: .semibold)
        let captionFont = UIFont.roundedSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .footnote).pointSize)
        let latinFont = UIFont.roundedSystemFont(ofSize: base, weight: .semibold)

        let center = ShareCardComposer.paragraph(.center)
        let centerArabic = ShareCardComposer.paragraph(.center, .rightToLeft)
        let centerLatin = ShareCardComposer.paragraph(.center, .leftToRight, lineSpacing: 3)

        var shadow: [NSAttributedString.Key: Any] = [:]
        if palette.textShadow {
            let soft = NSShadow()
            soft.shadowOffset = CGSize(width: 0, height: 1)
            soft.shadowBlurRadius = 8
            soft.shadowColor = UIColor(white: 0, alpha: 0.55)
            shadow[.shadow] = soft
        }
        func styled(_ text: String, _ font: UIFont, _ color: UIColor, _ paragraph: NSParagraphStyle) -> NSAttributedString {
            NSAttributedString(string: text, attributes: shadow.merging([.font: font, .foregroundColor: color, .paragraphStyle: paragraph]) { $1 })
        }

        var pieces: [ShareCardPiece] = []
        func add(_ kind: ShareCardPiece.Kind, gap: CGFloat) {
            pieces.append(ShareCardPiece(kind: kind, gapAbove: pieces.isEmpty ? 0 : gap))
        }
        func addText(_ text: NSAttributedString, gap: CGFloat) { add(.text(inks.inked(text)), gap: gap) }
        func addLabel(_ text: String, gap: CGFloat) {
            addText(ShareCardComposer.kicker(text, color: palette.caption, paragraph: center), gap: gap)
        }

        // --- The word.
        if parts.reference { addLabel(word.reference, gap: 0) }
        let heroFont = arabic(base * 3.2)
        if parts.tajweed, let painted = word.painted {
            addText(painted.onCard(font: heroFont, paragraph: centerArabic, plain: palette.arabic), gap: 6)
        } else {
            addText(styled(word.text, heroFont, palette.arabic, centerArabic), gap: 6)
        }
        if parts.transliteration, !word.transliteration.isEmpty {
            let font = latinFont.fontDescriptor.withSymbolicTraits(.traitItalic).map { UIFont(descriptor: $0, size: 0) } ?? latinFont
            addText(styled(word.transliteration, font, inks.accent, centerLatin), gap: 6)
        }
        if parts.meaning, !word.meaning.isEmpty {
            addText(styled(word.meaning, UIFont.roundedSystemFont(ofSize: (base * 1.2).rounded(), weight: .semibold), palette.text, centerLatin), gap: 6)
        }

        // --- What is known about it.
        let showsTajweed = parts.tajweed && !word.rules.isEmpty
        let showsRoot = parts.root && word.root != nil
        let showsGrammar = parts.grammar && !word.grammar.isEmpty
        if showsTajweed || showsRoot || showsGrammar || parts.ayah { add(.rule, gap: 20) }

        let fill = palette.text.withAlphaComponent(palette.isDark ? 0.10 : 0.07)
        let ink = palette.text.withAlphaComponent(0.86)
        if showsTajweed {
            addLabel(String(localized: "Tajweed"), gap: 18)
            add(.chips(word.rules.map { rule in
                let text = NSMutableAttributedString(string: "\u{25CF} ", attributes: [.font: chipFont, .foregroundColor: rule.color])
                text.append(NSAttributedString(string: rule.chip, attributes: [.font: chipFont, .foregroundColor: ink]))
                return ShareCardChip(text: inks.inked(text), fill: fill)
            }), gap: 8)
        }
        if showsRoot, let root = word.root {
            addLabel(String(localized: "Root"), gap: 18)
            addText(styled(root, arabic(base * 1.5), palette.arabic, centerArabic), gap: 2)
            addText(styled(word.rootLine, captionFont, palette.caption, center), gap: 2)
        }
        if showsGrammar {
            addLabel(String(localized: "Grammar"), gap: 18)
            add(.chips(word.grammar.map { fact in
                ShareCardChip(text: NSAttributedString(string: fact.value.capitalizingFirstLetter,
                                                       attributes: [.font: chipFont, .foregroundColor: ink]), fill: fill)
            }), gap: 8)
        }
        if parts.ayah {
            addLabel(String(localized: "Ayah"), gap: 18)
            let line = NSMutableAttributedString(attributedString: styled(word.ayahText + input.ayahNumber, arabic(base * 1.45), palette.arabic, centerArabic))
            if NSMaxRange(word.range) <= line.length { line.addAttribute(.foregroundColor, value: inks.accent, range: word.range) }
            addText(line, gap: 4)
        }
        return ShareCardComposer.render(pieces: pieces, backdrop: backdrop, inks: inks, width: width)
    }
}

private extension NSAttributedString {
    /// The reader's painted word set for a card: the card's face, and the card's ink for every letter no
    /// rule colors (they are the page's label color, which a card's ground does not share).
    func onCard(font: UIFont, paragraph: NSParagraphStyle, plain: UIColor) -> NSAttributedString {
        let copy = NSMutableAttributedString(attributedString: self)
        let whole = NSRange(location: 0, length: copy.length)
        copy.addAttributes([.font: font, .paragraphStyle: paragraph], range: whole)
        // Both sides under one fixed trait, as Share Ayah compares them: this runs off the main thread.
        let traits = UITraitCollection(userInterfaceStyle: .light)
        let label = UIColor.label.resolvedColor(with: traits)
        copy.enumerateAttribute(.foregroundColor, in: whole) { value, range, _ in
            let color = value as? UIColor
            if color == nil || color?.resolvedColor(with: traits).isVisuallyEqual(to: label) == true {
                copy.addAttribute(.foregroundColor, value: plain, range: range)
            }
        }
        return copy
    }
}
#endif
