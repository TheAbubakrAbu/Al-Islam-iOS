#if os(iOS)
import SwiftUI

/// What Share Dua and Share Dhikr send: the row's own words, where they come from, and the link that
/// opens the same dua in the app where it has one (`AppLink.dua`, `AppLink.dhikr`).
struct DuaShareContent: Identifiable, Equatable {
    enum Kind: Equatable { case dua, dhikr }

    let kind: Kind
    let arabic: String
    let transliteration: String
    let translation: String
    /// The citation as the row shows it ("Muslim 2698", "Quran Al-Baqarah 2:201").
    let source: String?
    let link: AppLink?

    var id: String { "\(kind)-\(transliteration)-\(arabic)" }

    /// The sheet's title, and the link's title in the system share sheet.
    var title: String {
        switch kind {
        case .dua: return String(localized: "Share Dua")
        case .dhikr: return String(localized: "Share Dhikr")
        }
    }

    /// What the Link preview says the link opens.
    var linkTitle: String {
        let name = transliteration.isEmpty ? translation : transliteration
        let trimmed = name.count > 80 ? String(name.prefix(78)) + "\u{2026}" : name
        return trimmed.isEmpty ? title : trimmed
    }
}

/// Share Dua / Share Dhikr: the Share Name sheet (ShareName.swift), for a dua or a remembrance. The
/// rows had only Copy Arabic, Copy Transliteration and Copy Translation (Abu, 2026-12-13: "finish
/// ... sharing"): this sheet sends any of the parts at once, as a drawn card, as text, or as a link
/// that opens the dua in the app. Same layout as the ayah, hadith and Name sheets: what is being made
/// at the top, the preview in the room that is left, the card's design, what goes on it, Copy and Share.
struct DuaShareSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @Environment(\.presentationMode) private var presentationMode

    let content: DuaShareContent

    // What travels with the share, remembered so the sheet reopens the way it was left.
    @AppStorage("shareDuaArabic") private var includeArabic = true
    @AppStorage("shareDuaTransliteration") private var includeTransliteration = true
    @AppStorage("shareDuaTranslation") private var includeTranslation = true
    @AppStorage("shareDuaSource") private var includeSource = true
    /// The card's Arabic face, image mode only.
    @AppStorage("shareDuaFontFace") private var shareFontFaceRaw = ""
    /// The hadith sheet's Hide Tashkeel and Signs, for a dua: it follows the app-wide Hide Tashkeel
    /// until it is set here (an `@AppStorage` default applies only while the key is absent).
    @AppStorage("shareDuaHideTashkeel") private var hideTashkeel = Settings.shared.cleanArabicText
    /// The mode last used; never Link (`ActionMode.restored`).
    @AppStorage("shareDuaLastActionMode") private var storedActionModeRaw: String = ActionMode.image.rawValue
    /// The card's design (`ShareBackdrop`).
    @AppStorage("shareDuaBackdrop") private var storedBackdrop = ShareBackdrop.classic.rawValue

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
    private static let shareImageQueue = DispatchQueue(label: "app.shareDua.imageGeneration", qos: .userInitiated)

    private var shareFace: Settings.IslamArabicFace {
        Settings.IslamArabicFace(rawValue: shareFontFaceRaw) ?? settings.islamArabicFace
    }

    private var shareFaceBinding: Binding<Settings.IslamArabicFace> {
        Binding(get: { shareFace }, set: { shareFontFaceRaw = $0.rawValue })
    }

    // A part the dua does not have (a Hisn excerpt with no transliteration, a dhikr with no
    // citation) is neither offered nor counted.
    private var hasArabic: Bool { !content.arabic.isEmpty }
    private var hasTransliteration: Bool { !content.transliteration.isEmpty }
    private var hasTranslation: Bool { !content.translation.isEmpty }
    private var hasSource: Bool { !(content.source ?? "").isEmpty }

    private var usesArabic: Bool { includeArabic && hasArabic }
    private var usesTransliteration: Bool { includeTransliteration && hasTransliteration }
    private var usesTranslation: Bool { includeTranslation && hasTranslation }
    private var usesSource: Bool { includeSource && hasSource }

    private var enabledPartCount: Int {
        [usesArabic, usesTransliteration, usesTranslation, usesSource].filter { $0 }.count
    }

    /// The Arabic as it is shared: without its marks when Hide Tashkeel is on.
    private var sharedArabic: String {
        hideTashkeel ? content.arabic.removingArabicDiacriticsAndSigns : content.arabic
    }

    /// The words as the text share and the card's Copy Text send them.
    private var composed: String {
        var parts: [String] = []
        if usesArabic { parts.append(sharedArabic) }
        if usesTransliteration { parts.append(content.transliteration) }
        if usesTranslation { parts.append(content.translation) }
        if usesSource, let source = content.source { parts.append(source) }
        // Every part off but one that is missing: the words that are there, rather than nothing.
        if parts.isEmpty { parts = [sharedArabic, content.transliteration, content.translation].filter { !$0.isEmpty } }
        return parts.joined(separator: "\n\n")
    }

    private var composedAttributedText: AttributedString {
        var text = AttributedString(composed)
        guard settings.highlightAllahNamesIslam else { return text }
        let plain = composed
        for range in ShareAllahInk.nsRanges(in: plain) {
            if let swiftRange = Range(range, in: plain), let attributed = Range(swiftRange, in: text) {
                text[attributed].foregroundColor = .red
            }
        }
        return text
    }

    var body: some View {
        SheetNavigationContainer {
            VStack(spacing: 0) {
                Picker("Action Mode", selection: $actionMode) {
                    Text("Image").tag(ActionMode.image)
                    Text("Text").tag(ActionMode.text)
                    if content.link != nil {
                        Text("Link").tag(ActionMode.link)
                    }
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
            .navigationTitle(content.title)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    // The options only shape the Arabic: nothing to offer without it, or for a link.
                    if usesArabic, actionMode != .link {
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
            // The parts left on last time may all be ones this dua does not have (only the citation, on an
            // excerpt without one): a card of nothing is not a share, so its own words come back on.
            if enabledPartCount == 0 {
                if hasArabic { includeArabic = true } else { includeTranslation = true }
            }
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
        .onChange(of: includeArabic) { _ in regenerate() }
        .onChange(of: includeTransliteration) { _ in regenerate() }
        .onChange(of: includeTranslation) { _ in regenerate() }
        .onChange(of: includeSource) { _ in regenerate() }
        .onChange(of: shareFontFaceRaw) { _ in regenerate() }
        .onChange(of: hideTashkeel) { _ in regenerate() }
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
                if let link = content.link {
                    ShareLinkPreview(title: content.linkTitle, link: link)
                }
            case .image:
                if let img = generatedImage {
                    ShareCardPreview(image: img, slot: slot, dimmed: isGeneratingImage) {
                        ShareCopyMenu(text: composed, image: img)
                    }
                } else {
                    LoadingStateView(message: nil, symbol: "photo", size: .page)
                }
            case .text:
                // The Arabic sits in an English text: the preview reads left to right, as the
                // ayah and Name sheets' text does.
                ShareTextPreview(text: composedAttributedText, slot: slot, leftToRight: true) {
                    ShareCopyMenu(text: composed, image: generatedImage)
                }
            }
        }
    }

    /// One chip for each part the dua has; the last one on stays on.
    private var includeRow: some View {
        let last = enabledPartCount <= 1
        return CenteredChipFlow(spacing: 8) {
            if hasArabic {
                ShareIncludeChip("Arabic", isOn: includeArabic, locked: last) { includeArabic = $0 }
            }
            if hasTransliteration {
                ShareIncludeChip("Transliteration", isOn: includeTransliteration, locked: last) { includeTransliteration = $0 }
            }
            if hasTranslation {
                ShareIncludeChip("Translation", isOn: includeTranslation, locked: last) { includeTranslation = $0 }
            }
            if hasSource {
                ShareIncludeChip("Source", isOn: includeSource, locked: last) { includeSource = $0 }
            }
        }
        .padding(.horizontal, 16)
    }

    private func regenerate() {
        guard didFinishInitialSetup else { return }
        settings.hapticFeedback()
        generatePreviewImage()
    }

    /// What shapes the Arabic, the hadith sheet's toolbar menu: the face on the card, and the
    /// tashkeel switch for the card and the text alike.
    private var optionsMenu: some View {
        Menu {
            if actionMode == .image {
                Picker("Arabic Font", selection: shareFaceBinding) {
                    Text("Uthmaani").tag(Settings.IslamArabicFace.uthmani)
                    Text("IndoPak").tag(Settings.IslamArabicFace.indopak)
                    Text("Hijaazi").tag(Settings.IslamArabicFace.hijazi)
                    Text("Koofi").tag(Settings.IslamArabicFace.kufi)
                    Text("Basic").tag(Settings.IslamArabicFace.basic)
                }
                .pickerStyle(.menu)
            }
            // `.automatic`, not the app's padded switch: inside a menu that style draws double-height
            // rows with stray checkmarks (see the memory note on menu toggles).
            Toggle(isOn: $hideTashkeel) {
                Label("Hide Tashkeel and Signs", systemImage: "textformat")
            }
            .toggleStyle(.automatic)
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
            guard let link = content.link else { return }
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
            guard let link = content.link else { return }
            presentShareSheet(with: [AppLinkShareItem(link: link, title: content.linkTitle)])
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
        var arabic: String
        var transliteration: String
        var translation: String
        var source: String
        var arabicFontName: String
        var accent: UIColor
        var highlightAllahNames: Bool
        var screenWidth: CGFloat
        var backdrop: ShareBackdrop
    }

    private func renderInput() -> RenderInput {
        let usesCustomFace = shareFace != .basic
        return RenderInput(
            arabic: usesArabic ? sharedArabic : "",
            transliteration: usesTransliteration ? content.transliteration : "",
            translation: usesTranslation ? content.translation : "",
            source: usesSource ? (content.source ?? "") : "",
            arabicFontName: usesCustomFace ? shareFace.fontName : Settings.systemArabicFontName,
            accent: settings.accentColor.color.uiColor,
            highlightAllahNames: settings.highlightAllahNamesIslam,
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

    /// The card, on the composer the ayah, hadith and Name cards share (ShareCard.swift): the Arabic
    /// first and largest, the rule, the transliteration and the meaning, then the citation in the
    /// accent at the foot, as the hadith card closes on its reference.
    private static func drawImage(_ input: RenderInput) -> UIImage {
        let backdrop = input.backdrop
        let inks = ShareCardInks(backdrop: backdrop, readerAccent: input.accent)
        let palette = inks.palette
        let accent = inks.accent
        let width = ShareCardComposer.width(screenWidth: input.screenWidth)

        let base = UIFont.preferredFont(forTextStyle: .body).pointSize
        let words = input.arabic.split(whereSeparator: { $0.isWhitespace }).count
        // A short dhikr reads as a title; a long dua as a passage.
        let arabicScale: CGFloat = words <= 4 ? 2.3 : words <= 12 ? 1.75 : words <= 30 ? 1.5 : 1.3
        let arabicSize = (base * arabicScale).rounded()
        let arabicFont = UIFont(name: input.arabicFontName, size: arabicSize) ?? UIFont.roundedSystemFont(ofSize: arabicSize)
        let transliterationFont = UIFont.roundedSystemFont(ofSize: base, weight: .semibold)
        let bodyFont = UIFont.roundedSystemFont(ofSize: base)
        let citationFont = UIFont.roundedSystemFont(ofSize: (base * 0.94).rounded(), weight: .semibold)

        let centersArabic = words <= 40
        let centersLatin = input.translation.count <= 280 && input.transliteration.count <= 280
        let arabicParagraph = ShareCardComposer.paragraph(centersArabic ? .center : .right, .rightToLeft,
                                                          lineSpacing: (arabicSize * 0.12).rounded())
        let latinParagraph = ShareCardComposer.paragraph(centersLatin ? .center : .left, .leftToRight, lineSpacing: 3)
        let centerParagraph = ShareCardComposer.paragraph(.center)

        let arabicAttr: [NSAttributedString.Key: Any] = [.font: arabicFont, .foregroundColor: palette.arabic, .paragraphStyle: arabicParagraph]
        var transliterationAttr: [NSAttributedString.Key: Any] = [.font: transliterationFont, .foregroundColor: palette.text, .paragraphStyle: latinParagraph]
        var bodyAttr: [NSAttributedString.Key: Any] = [.font: bodyFont, .foregroundColor: palette.caption, .paragraphStyle: latinParagraph]
        let citationAttr: [NSAttributedString.Key: Any] = [.font: citationFont, .foregroundColor: accent, .paragraphStyle: centerParagraph]
        if palette.textShadow {
            let shadow = NSShadow()
            shadow.shadowOffset = CGSize(width: 0, height: 1)
            shadow.shadowBlurRadius = 8
            shadow.shadowColor = UIColor(white: 0, alpha: 0.55)
            transliterationAttr[.shadow] = shadow
            bodyAttr[.shadow] = shadow
        }

        var pieces: [ShareCardPiece] = []
        func add(_ kind: ShareCardPiece.Kind, gap: CGFloat) {
            pieces.append(ShareCardPiece(kind: kind, gapAbove: pieces.isEmpty ? 0 : gap))
        }
        func addText(_ text: NSAttributedString, gap: CGFloat) {
            add(.text(inks.inked(text)), gap: gap)
        }
        func painted(_ string: String, _ attributes: [NSAttributedString.Key: Any], highlightAllah: Bool = true) -> NSAttributedString {
            let piece = NSMutableAttributedString(string: string, attributes: attributes)
            ShareAllahInk.apply(to: piece, source: string, enabled: highlightAllah && input.highlightAllahNames, color: palette.allah)
            return piece
        }

        if !input.arabic.isEmpty { addText(painted(input.arabic, arabicAttr), gap: 0) }
        let hasLatin = !input.transliteration.isEmpty || !input.translation.isEmpty
        if hasLatin, !pieces.isEmpty { add(.rule, gap: 18) }
        if !input.transliteration.isEmpty { addText(painted(input.transliteration, transliterationAttr, highlightAllah: false), gap: 18) }
        if !input.translation.isEmpty { addText(painted(input.translation, bodyAttr), gap: input.transliteration.isEmpty ? 18 : 8) }
        if !input.source.isEmpty {
            addText(NSAttributedString(string: input.source, attributes: citationAttr), gap: pieces.isEmpty ? 0 : 22)
        }

        guard !pieces.isEmpty else { return UIImage() }
        let overflow = NSAttributedString(string: String(localized: "The dua continues in the app."),
                                          attributes: [.font: UIFont.roundedSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .caption1).pointSize),
                                                       .foregroundColor: palette.caption, .paragraphStyle: centerParagraph])
        return ShareCardComposer.render(pieces: pieces, backdrop: backdrop, inks: inks, width: width, overflowNote: overflow)
    }
}

// MARK: - A dua opened from a link

/// The dua or dhikr a `dua=` or `dhikr=` link names, in a sheet over the Duas or Dhikr page the link
/// landed on: the same row the page shows, with its Listen button, its citation and its Share.
struct DuaLinkSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var library = DuaLibrary.shared

    enum Target: Equatable {
        case dua(String)
        case dhikr(Int)
    }

    let target: Target
    #if DEBUG
    /// `-openDuaShareSheet` with a `dua=`/`dhikr=` link: the linked row's Share sheet opens over this
    /// one, so the sheet can be screenshotted without a long press.
    @State private var debugShare: DuaShareContent?
    #endif

    var body: some View {
        SheetNavigationContainer {
            List {
                Group {
                    switch target {
                    case .dua(let key):
                        if let found = DuaLinks.dua(key, in: library) {
                            Section(header: Text(found.collection)) {
                                AdhkarRow(
                                    arabicText: found.item.arabicText,
                                    transliteration: found.item.transliteration,
                                    translation: found.item.translation,
                                    useQuranicFont: quranDisplay.useFontArabic,
                                    speechEnabled: true,
                                    source: found.item.displayReference,
                                    sourceTarget: found.item.sourceTarget
                                )
                                .shared(.dua(key), as: .dua)
                                .equatable()
                                .spokenRowWash(found.item.arabicText)
                            }
                        } else {
                            missing
                        }
                    case .dhikr(let number):
                        if commonDhikrItems.indices.contains(number - 1) {
                            let dhikr = commonDhikrItems[number - 1]
                            Section(header: Text("REMEMBRANCES OF ALLAH")) {
                                AdhkarRow(
                                    arabicText: dhikr.arabicText,
                                    transliteration: dhikr.transliteration,
                                    translation: dhikr.translation,
                                    useQuranicFont: quranDisplay.useFontArabic,
                                    speechEnabled: true,
                                    source: dhikr.source
                                )
                                .shared(.dhikr(number), as: .dhikr)
                                .equatable()
                                .spokenRowWash(dhikr.arabicText)
                            }
                        } else {
                            missing
                        }
                    }
                }
                .themedListRowBackground()
            }
            .applyConditionalListStyle()
            #if DEBUG
            .onAppear {
                guard ProcessInfo.processInfo.arguments.contains("-openDuaShareSheet") else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { debugShare = debugContent }
            }
            .sheet(item: $debugShare) { content in
                DuaShareSheet(content: content)
                    .smallMediumSheetPresentation(startLarge: true)
            }
            #endif
            .navigationTitle(target.isDhikr ? String(localized: "Dhikr & Remembrances") : String(localized: "Dua & Supplications"))
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
        }
        .accentColor(settings.accentColor.color)
        .smallMediumSheetPresentation()
    }

    #if DEBUG
    private var debugContent: DuaShareContent? {
        switch target {
        case .dua(let key):
            guard let found = DuaLinks.dua(key, in: library) else { return nil }
            return DuaShareContent(kind: .dua, arabic: found.item.arabicText, transliteration: found.item.transliteration,
                                   translation: found.item.translation, source: found.item.displayReference.map(QuranSurahNames.naming),
                                   link: .dua(key))
        case .dhikr(let number):
            guard commonDhikrItems.indices.contains(number - 1) else { return nil }
            let dhikr = commonDhikrItems[number - 1]
            return DuaShareContent(kind: .dhikr, arabic: dhikr.arabicText, transliteration: dhikr.transliteration,
                                   translation: dhikr.translation, source: dhikr.source.map(QuranSurahNames.naming),
                                   link: .dhikr(number))
        }
    }
    #endif

    /// A link from a later version naming a dua this build does not have.
    private var missing: some View {
        Section {
            EmptyStateView(target.isDhikr ? String(localized: "This dhikr is not in this version of the app.")
                                          : String(localized: "This dua is not in this version of the app."),
                           symbol: "questionmark.circle")
        }
    }
}

private extension DuaLinkSheet.Target {
    var isDhikr: Bool {
        if case .dhikr = self { return true }
        return false
    }
}

/// Finding the dua a link names.
@MainActor
enum DuaLinks {
    /// The keys of every dua the Dua page authors, read without resolving them: resolving keeps the
    /// identity and the transliteration a key is made from.
    static let authoredKeys: Set<String> = Set(DuaLibrary.authored.flatMap(\.items).compactMap(\.linkKey))

    /// The dua and the title of the collection it is in: the Dua page's collections first, then
    /// Hisn al-Muslim (whose ids are the book's own, "hisn-12").
    static func dua(_ key: String, in library: DuaLibrary) -> (item: DuaItem, collection: String)? {
        for collection in library.collections {
            if let item = collection.items.first(where: { $0.linkKey == key }) {
                return (item, collection.displayTitle)
            }
        }
        if let hisn = HisnDuasStore.shared.libraryIfLoaded, let entry = hisn.entryByID[key] {
            let category = hisn.categories.first { $0.id == entry.categoryID }
            return (entry.asDuaItem, category?.displayLabel ?? String(localized: "Fortress of the Muslim"))
        }
        return nil
    }
}
#endif
