#if os(iOS)
import SwiftUI

// MARK: - Finding a letter

extension LetterData {
    /// Every letter the alphabet has a page for: the 28, the special letters, the non-Arabic ones.
    static var everyLetter: [LetterData] {
        standardArabicLetters + otherArabicLetters + nonArabicArabicScriptLetters
    }

    /// The letter a `letter=` link names (`AppLink.letter`). The number is the letter's id: alif is 1
    /// and yaa 28, as the page's "LETTER 2 OF 28" counts them, then the special letters and the
    /// non-Arabic ones after them. The tables are append-only for that reason (`LetterID`).
    static func linked(_ id: Int) -> LetterData? {
        everyLetter.first { $0.id == id }
    }

    /// The name a Share sheet and a link's title give the letter: "Baa".
    var shareTitle: String {
        transliteration
    }
}

// MARK: - Presenting

/// Drives the Share Letter sheet from the letter menu, a free function shared by the alphabet's rows
/// and its grid tiles (many tiles sit in one List row, so the sheet cannot live on a tile: see
/// `NameSharePresenter`). The screen on top hosts it (`letterShareHost`); with no host on screen the
/// menu falls back to the system sheet with the letter's line, as it shared before.
@MainActor
final class LetterSharePresenter: ObservableObject {
    static let shared = LetterSharePresenter()
    private init() {}

    @Published var letter: LetterData?
    /// The hosts on screen, the latest last: only that one presents, so two screens kept alive in
    /// two tabs never both raise the sheet.
    ///
    /// Not published: it is read when `letter` changes, never shown. Published, a host leaving with its
    /// whole page told the host itself, whose view was already gone, and the app crashed: widening an
    /// iPad or Mac window with a page open (2026-12-16).
    fileprivate var hosts: [UUID] = []

    func present(_ letter: LetterData) {
        if hosts.isEmpty {
            presentSystemShareSheet(items: [FocusItem.letter(letter).shareText])
        } else {
            self.letter = letter
        }
    }
}

private struct LetterShareHost: ViewModifier {
    @ObservedObject private var presenter = LetterSharePresenter.shared
    @State private var id = UUID()

    private var binding: Binding<LetterData?> {
        Binding(
            get: { presenter.hosts.last == id ? presenter.letter : nil },
            set: { presenter.letter = $0 }
        )
    }

    func body(content: Content) -> some View {
        content
            .onAppear { if !presenter.hosts.contains(id) { presenter.hosts.append(id) } }
            .onDisappear { presenter.hosts.removeAll { $0 == id } }
            .sheet(item: binding) { letter in
                LetterShareSheet(letter: letter)
                    .smallMediumSheetPresentation(startLarge: true)
            }
    }
}

extension View {
    /// Hosts Share Letter for the letter menus on this screen. Attach it to the screen's List.
    func letterShareHost() -> some View { modifier(LetterShareHost()) }
}

// MARK: - The sheet

/// Share Letter: the Share Ayah, Share Hadith and Share Name sheet, for a letter of the alphabet
/// (Abu, 2026-12-13: "share Arabic alphabet similar to share ayah and share Hadith"). The letter
/// menu used to send one line of text ("Baa - ب"). This sheet sends the letter as a card, as text,
/// or as a link that opens the letter's page in the app, with its name, its three forms, its sound
/// and the facts the page shows under it.
struct LetterShareSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @Environment(\.presentationMode) private var presentationMode

    let letter: LetterData

    // What travels with the share, remembered so the sheet reopens the way it was left.
    @AppStorage("shareLetterGlyph") private var includeGlyph = true
    @AppStorage("shareLetterName") private var includeName = true
    @AppStorage("shareLetterForms") private var includeForms = true
    @AppStorage("shareLetterSound") private var includeSound = true
    @AppStorage("shareLetterFacts") private var includeFacts = true
    /// The card's Arabic face, image mode only.
    @AppStorage("shareLetterFontFace") private var shareFontFaceRaw = ""
    /// The mode last used; never Link (`ActionMode.restored`).
    @AppStorage("shareLetterLastActionMode") private var storedActionModeRaw: String = ActionMode.image.rawValue
    /// The card's design (`ShareBackdrop`).
    @AppStorage("shareLetterBackdrop") private var storedBackdrop = ShareBackdrop.classic.rawValue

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
    private static let shareImageQueue = DispatchQueue(label: "app.shareLetter.imageGeneration", qos: .userInitiated)

    private var shareFace: Settings.IslamArabicFace {
        Settings.IslamArabicFace(rawValue: shareFontFaceRaw) ?? settings.islamArabicFace
    }

    private var shareFaceBinding: Binding<Settings.IslamArabicFace> {
        Binding(get: { shareFace }, set: { shareFontFaceRaw = $0.rawValue })
    }

    private var link: AppLink { .letter(letter.id) }

    /// The letter's facts as the page's chips say them: its weight, where it is made, what sets it apart.
    private var facts: [String] {
        ArabicLetterPage.quickFacts(for: letter).map(\.text)
    }

    /// The sound line, and what the letter is not where its spelling misleads ("Not a Z").
    private var sound: String? {
        guard let sound = letter.englishSound?.localizedDisplay else { return nil }
        guard let caution = LetterCaution.of(letter.letter) else { return sound }
        return "\(sound)\n\(caution.title)."
    }

    // A part the letter does not have (a hamza seat with no sound line, a letter with no profile) is
    // neither offered nor counted.
    private var usesGlyph: Bool { includeGlyph }
    private var usesName: Bool { includeName }
    private var usesForms: Bool { includeForms && !letter.writtenForms.isEmpty }
    private var usesSound: Bool { includeSound && sound != nil }
    private var usesFacts: Bool { includeFacts && !facts.isEmpty }

    private var enabledPartCount: Int {
        [usesGlyph, usesName, usesForms, usesSound, usesFacts].filter { $0 }.count
    }

    /// The forms in reading order, start first: `forms` is [end, middle, start].
    private var formsLine: String { letter.writtenForms.reversed().joined(separator: "  ") }

    /// The words as the text share and the card's Copy Text send them.
    private var composed: String {
        var parts: [String] = []
        if usesGlyph { parts.append(letter.letter) }
        if usesName { parts.append("\(letter.shareTitle) · \(letter.name)") }
        if usesForms { parts.append(formsLine) }
        if usesSound, let sound { parts.append(sound) }
        if usesFacts { parts.append(facts.joined(separator: " · ")) }
        if parts.isEmpty { parts = [FocusItem.letter(letter).shareText] }
        return parts.joined(separator: "\n\n")
    }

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
            .navigationTitle(letter.shareTitle)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    // The face only matters on a drawn card with Arabic letters the Quranic faces have.
                    if actionMode == .image, !letter.isNonArabicScriptLetter, usesGlyph || usesName || usesForms {
                        optionsMenu
                    }
                }
            }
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
        .onChange(of: includeGlyph) { _ in regenerate() }
        .onChange(of: includeName) { _ in regenerate() }
        .onChange(of: includeForms) { _ in regenerate() }
        .onChange(of: includeSound) { _ in regenerate() }
        .onChange(of: includeFacts) { _ in regenerate() }
        .onChange(of: shareFontFaceRaw) { _ in regenerate() }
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
                ShareLinkPreview(title: letter.shareTitle, link: link)
            case .image:
                if let img = generatedImage {
                    ShareCardPreview(image: img, slot: slot, dimmed: isGeneratingImage) {
                        ShareCopyMenu(text: composed, image: img)
                    }
                } else {
                    LoadingStateView(message: nil, symbol: "photo", size: .page)
                }
            case .text:
                // The letter's English lines, read left to right in either interface, as the Name
                // sheet's text is.
                ShareTextPreview(text: AttributedString(composed), slot: slot, leftToRight: true) {
                    ShareCopyMenu(text: composed, image: generatedImage)
                }
            }
        }
    }

    /// One chip for each part the letter has; the last one on stays on.
    private var includeRow: some View {
        let last = enabledPartCount <= 1
        return CenteredChipFlow(spacing: 8) {
            ShareIncludeChip("Letter", isOn: includeGlyph, locked: last) { includeGlyph = $0 }
            ShareIncludeChip("Name", isOn: includeName, locked: last) { includeName = $0 }
            if !letter.writtenForms.isEmpty {
                ShareIncludeChip("Forms", isOn: includeForms, locked: last) { includeForms = $0 }
            }
            if sound != nil {
                ShareIncludeChip("Sound", isOn: includeSound, locked: last) { includeSound = $0 }
            }
            if !facts.isEmpty {
                ShareIncludeChip("At a Glance", isOn: includeFacts, locked: last) { includeFacts = $0 }
            }
        }
        .padding(.horizontal, 16)
    }

    private func regenerate() {
        guard didFinishInitialSetup else { return }
        settings.hapticFeedback()
        generatePreviewImage()
    }

    private var optionsMenu: some View {
        Menu {
            ArabicFaceMenuRows(
                uthmani: String(localized: "Uthmaani"), indopak: String(localized: "IndoPak"),
                hijazi: String(localized: "Hijaazi"), kufi: String(localized: "Koofi"),
                selection: shareFaceBinding.wrappedValue
            ) { shareFaceBinding.wrappedValue = $0 }
        } label: {
            Image(systemName: "slider.horizontal.3")
        }
        .fixedMenuOrder()
        .tint(settings.accentColor.color)
        .accessibilityLabel("Share options")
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
            AppClipboard.copy(link.url.absoluteString)
            presentationMode.wrappedValue.dismiss()
        case .text:
            AppClipboard.copy(composed)
            presentationMode.wrappedValue.dismiss()
        case .image:
            if !isGeneratingImage, let img = generatedImage {
                AppClipboard.copy(img)
                presentationMode.wrappedValue.dismiss()
            } else {
                generatePreviewImage { img in
                    AppClipboard.copy(img)
                    presentationMode.wrappedValue.dismiss()
                }
            }
        }
    }

    private func performShare() {
        switch actionMode {
        case .link:
            presentShareSheet(with: [AppLinkShareItem(link: link, title: letter.shareTitle)])
        case .text:
            presentShareSheet(with: [composed])
        case .image:
            if !isGeneratingImage, let img = generatedImage {
                presentShareSheet(with: [img])
            } else {
                generatePreviewImage { img in presentShareSheet(with: [img]) }
            }
        }
    }

    // MARK: Card rendering

    /// Everything the card is drawn from, read on the main actor before the render changes queues.
    private struct RenderInput {
        var glyph: String
        var position: String
        var title: String
        var arabicName: String
        /// [(form, its position's name)], start first.
        var forms: [(String, String)]
        var sound: String
        var facts: [String]
        var arabicFontName: String
        var accent: UIColor
        var screenWidth: CGFloat
        var backdrop: ShareBackdrop
    }

    private func renderInput() -> RenderInput {
        // Letters of other scripts (پ, چ, ژ) are not in the Quranic faces.
        let usesCustomFace = shareFace != .basic && !letter.isNonArabicScriptLetter
        let positionNames = [String(localized: "End"), String(localized: "Middle"), String(localized: "Start")]
        let forms = letter.writtenFormIndices.reversed().map { (letter.forms[$0], positionNames[$0]) }
        var position = ""
        if usesName, let index = standardArabicLetters.firstIndex(where: { $0.id == letter.id }) {
            let place = "\(index + 1)".localizedDigits
            let total = "\(standardArabicLetters.count)".localizedDigits
            position = String(localized: "LETTER \(place) OF \(total)")
        }
        return RenderInput(
            glyph: usesGlyph ? letter.letter : "",
            position: position,
            title: usesName ? letter.shareTitle : "",
            arabicName: usesName ? letter.name : "",
            forms: usesForms ? forms : [],
            sound: usesSound ? (sound ?? "") : "",
            facts: usesFacts ? facts : [],
            arabicFontName: usesCustomFace ? shareFace.fontName : Settings.systemArabicFontName,
            accent: settings.accentColor.color.uiColor,
            screenWidth: min(UIScreen.main.bounds.width, ShareAyahRender.maxImageWidth),
            backdrop: ShareBackdrop(rawValue: storedBackdrop) ?? .classic
        )
    }

    private func generatePreviewImage(completion: @escaping (UIImage) -> Void = { _ in }) {
        let input = renderInput()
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

    /// The card, on the composer every share card uses (ShareCard.swift), in the Name card's grammar:
    /// the letter is the hero, large and centered, its name under it as a title's lines are; under the
    /// rule its three forms with the position each is written in, its sound, and its facts as chips.
    private static func drawImage(_ input: RenderInput) -> UIImage {
        let backdrop = input.backdrop
        let inks = ShareCardInks(backdrop: backdrop, readerAccent: input.accent)
        let palette = inks.palette
        let accent = inks.accent
        let width = ShareCardComposer.width(screenWidth: input.screenWidth)

        let base = UIFont.preferredFont(forTextStyle: .body).pointSize
        let heroSize = (base * 4.4).rounded()
        let heroFont = UIFont(name: input.arabicFontName, size: heroSize) ?? UIFont.roundedSystemFont(ofSize: heroSize)
        let titleFont = UIFont.roundedSystemFont(ofSize: (base * 1.3).rounded(), weight: .semibold)
        let nameSize = (base * 1.5).rounded()
        let nameFont = UIFont(name: input.arabicFontName, size: nameSize) ?? UIFont.roundedSystemFont(ofSize: nameSize)
        let bodyFont = UIFont.roundedSystemFont(ofSize: base)
        let chipFont = UIFont.roundedSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .footnote).pointSize, weight: .semibold)

        let center = ShareCardComposer.paragraph(.center)
        let centerArabic = ShareCardComposer.paragraph(.center, .rightToLeft)
        let centerLatin = ShareCardComposer.paragraph(.center, .leftToRight, lineSpacing: 3)

        // The classic card's hero takes the reader's accent, as the Name card's does.
        let heroAttr: [NSAttributedString.Key: Any] = [.font: heroFont, .foregroundColor: backdrop == .classic ? accent : palette.arabic,
                                                       .paragraphStyle: centerArabic]
        var titleAttr: [NSAttributedString.Key: Any] = [.font: titleFont, .foregroundColor: palette.text, .paragraphStyle: center]
        let nameAttr: [NSAttributedString.Key: Any] = [.font: nameFont, .foregroundColor: palette.caption, .paragraphStyle: centerArabic]
        var bodyAttr: [NSAttributedString.Key: Any] = [.font: bodyFont, .foregroundColor: palette.text, .paragraphStyle: centerLatin]
        if palette.textShadow {
            let shadow = NSShadow()
            shadow.shadowOffset = CGSize(width: 0, height: 1)
            shadow.shadowBlurRadius = 8
            shadow.shadowColor = UIColor(white: 0, alpha: 0.55)
            titleAttr[.shadow] = shadow
            bodyAttr[.shadow] = shadow
        }

        var pieces: [ShareCardPiece] = []
        func add(_ kind: ShareCardPiece.Kind, gap: CGFloat) {
            pieces.append(ShareCardPiece(kind: kind, gapAbove: pieces.isEmpty ? 0 : gap))
        }
        func addText(_ text: NSAttributedString, gap: CGFloat) {
            add(.text(inks.inked(text)), gap: gap)
        }

        if !input.position.isEmpty {
            addText(ShareCardComposer.kicker(input.position, color: palette.caption, paragraph: center), gap: 0)
        }
        if !input.glyph.isEmpty { addText(NSAttributedString(string: input.glyph, attributes: heroAttr), gap: 4) }
        if !input.title.isEmpty { addText(NSAttributedString(string: input.title, attributes: titleAttr), gap: 6) }
        if !input.arabicName.isEmpty { addText(NSAttributedString(string: input.arabicName, attributes: nameAttr), gap: 2) }

        let hasMore = !input.forms.isEmpty || !input.sound.isEmpty || !input.facts.isEmpty
        if hasMore, !pieces.isEmpty { add(.rule, gap: 20) }

        if !input.forms.isEmpty {
            let column = ShareCardComposer.column(width: width, backdrop: backdrop)
            add(.diagram(formsDiagram(input, column: column, palette: palette, accent: accent)), gap: 18)
        }
        if !input.sound.isEmpty {
            addText(NSAttributedString(string: input.sound, attributes: bodyAttr), gap: 18)
        }
        if !input.facts.isEmpty {
            let fill = palette.text.withAlphaComponent(palette.isDark ? 0.10 : 0.07)
            let ink = palette.text.withAlphaComponent(0.86)
            let chips = input.facts.map { fact in
                ShareCardChip(text: NSAttributedString(string: fact, attributes: [.font: chipFont, .foregroundColor: ink]), fill: fill)
            }
            add(.chips(chips), gap: 16)
        }

        guard !pieces.isEmpty else { return UIImage() }
        return ShareCardComposer.render(pieces: pieces, backdrop: backdrop, inks: inks, width: width)
    }

    /// The forms side by side, each over the name of its position, laid out right to left as they are
    /// read: the start of a word on the right, its end on the left.
    private static func formsDiagram(_ input: RenderInput, column: CGFloat, palette: ShareBackdrop.Palette, accent: UIColor) -> ShareCardDiagram {
        let base = UIFont.preferredFont(forTextStyle: .body).pointSize
        let formSize = (base * 2.1).rounded()
        let formFont = UIFont(name: input.arabicFontName, size: formSize) ?? UIFont.roundedSystemFont(ofSize: formSize)
        let captionFont = UIFont.roundedSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .caption1).pointSize, weight: .semibold)
        let center = ShareCardComposer.paragraph(.center, .rightToLeft)
        let captionCenter = ShareCardComposer.paragraph(.center)

        let forms = input.forms.map { form, place in
            (NSAttributedString(string: form, attributes: [.font: formFont, .foregroundColor: palette.arabic, .paragraphStyle: center]),
             NSAttributedString(string: place, attributes: [.font: captionFont, .foregroundColor: palette.caption, .paragraphStyle: captionCenter]))
        }
        let cellWidth = min(110, column / CGFloat(max(1, forms.count)))
        let formHeight = ceil(forms.map { $0.0.boundingRect(with: CGSize(width: cellWidth, height: .greatestFiniteMagnitude),
                                                            options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height }.max() ?? formSize)
        let captionHeight = ceil(captionFont.lineHeight)
        let tileHeight = formHeight + 12
        let size = CGSize(width: cellWidth * CGFloat(forms.count), height: tileHeight + 6 + captionHeight)
        let tileFill = accent.withAlphaComponent(palette.isDark ? 0.16 : 0.10)
        let tileStroke = accent.withAlphaComponent(0.32)

        return ShareCardDiagram(size: size) { cg in
            for (index, form) in forms.enumerated() {
                // Right to left: the first form (the start) takes the rightmost cell.
                let x = size.width - cellWidth * CGFloat(index + 1)
                let tile = CGRect(x: x + 6, y: 0, width: cellWidth - 12, height: tileHeight)
                let path = UIBezierPath(roundedRect: tile, cornerRadius: 12)
                cg.setFillColor(tileFill.cgColor)
                cg.addPath(path.cgPath)
                cg.fillPath()
                cg.setStrokeColor(tileStroke.cgColor)
                cg.setLineWidth(1)
                cg.addPath(path.cgPath)
                cg.strokePath()
                form.0.draw(with: CGRect(x: x, y: 6, width: cellWidth, height: formHeight),
                            options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
                form.1.draw(with: CGRect(x: x, y: tileHeight + 6, width: cellWidth, height: captionHeight),
                            options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
            }
        }
    }
}

// MARK: - A topic page's link

/// The share button of an Arabic Alphabet page with no bar at its foot (its Learn tiles, the Arabic Practice
/// pages): the system share sheet with the `arabic=` link that opens the page in the app. A page
/// with no link of its own (a Reading Test tier) goes without, and so does one that shares from its foot.
struct ArabicTopicShareButton: ViewModifier {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let topicID: String

    /// The pages with Share beside their size slider or their search field.
    private static let sharedFromTheFoot: Set<String> = [
        "families", "tashkeel", "defaultTashkeel", "baaHaa", "laamAlif", "maqsurahYaa", "wasl", "smallLetters",
        "vowelLetters", "tanweenShapes", "tongueTwisters", "letterCombinations",
    ]

    func body(content: Content) -> some View {
        if !Self.sharedFromTheFoot.contains(topicID), SpecialRule(topicID: topicID) == nil,
           let topic = ArabicTopicCatalog.topic(id: topicID), let link = AppLink(key: "arabic", value: topicID) {
            content.toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        AppLinkShare.share(link, title: topic.title)
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                            .font(.body.weight(.semibold))
                    }
                    .tint(Settings.shared.accentColor.color)
                    .accessibilityLabel("Share Link")
                    .accessibilityHint("Shares a link that opens this page")
                }
            }
        } else {
            content
        }
    }
}
#endif
