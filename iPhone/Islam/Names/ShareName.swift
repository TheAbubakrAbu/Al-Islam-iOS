#if os(iOS)
import SwiftUI

/// Drives the Share Name sheet from anywhere. A singleton for the same reason
/// `FocusOverlayPresenter` is one: the menu that opens it (`nameContextItems`) is a free function
/// shared by a List row's `contextMenu` AND by a grid tile's `GridTileMenu`, and many tiles sit in
/// ONE List row - so the sheet cannot live on the row (two presenters, one Bool: see
/// `sheet-on-section-double-bridge`) and the menu itself cannot hold state at all.
@MainActor
final class NameSharePresenter: ObservableObject {
    static let shared = NameSharePresenter()
    private init() {}

    @Published var name: NameOfAllah?

    func present(_ name: NameOfAllah) { self.name = name }
}

/// Hosts the Share Name sheet once, at the root of the 99 Names screen. Attach it to the List, not
/// to a row: a lazy row's own sheet does not exist until the row is on screen.
struct NameShareHost: ViewModifier {
    @ObservedObject private var presenter = NameSharePresenter.shared

    func body(content: Content) -> some View {
        content.sheet(item: $presenter.name) { name in
            NameShareSheet(name: name)
        }
    }
}

extension View {
    func nameShareHost() -> some View { modifier(NameShareHost()) }
}

/// "Share Name" for one of the 99 Names - the Share Ayah / Share Hadith sheet, for a Name
/// (Abu, 2026-09-23: "instead of having a million copy x on context menu 99 names of Allah add a
/// similar thing to share ayah/share hadith").
///
/// The name's context menu used to carry SIX copy items (Copy All, Arabic, Transliteration,
/// Translation, First Found, Description). They are all one question - "which parts do you want?" -
/// and a menu is the wrong shape for it: you cannot see what you are about to get, and picking two
/// parts means copying twice. This sheet asks the question once, with a live preview, and its Copy
/// button replaces every one of them.
///
/// Built on `ShareAyahSheet`'s shape, as `HadithShareSheet` is: what is being made at the top (the
/// picture, the words or a link), the preview in the room that is left, the card's design, what goes
/// on it as chips, then Copy and Share (ShareSupport.swift). The three surfaces are deliberately
/// identical, so knowing one is knowing all three.
struct NameShareSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @Environment(\.presentationMode) private var presentationMode

    let name: NameOfAllah

    // What travels with the share - persisted, so the sheet reopens the way it was left, and read
    // back by `composedText` so any other caller composes exactly what this sheet previews.
    @AppStorage("shareNameArabic") private var includeArabic = true
    @AppStorage("shareNameTransliteration") private var includeTransliteration = true
    @AppStorage("shareNameTranslation") private var includeTranslation = true
    @AppStorage("shareNameOtherNames") private var includeOtherNames = false
    @AppStorage("shareNameFirstFound") private var includeFirstFound = false
    @AppStorage("shareNameDescription") private var includeDescription = false
    /// The share's Arabic face, image mode only - the face is a property of the drawn card, not of
    /// the text, exactly as in `HadithShareSheet`.
    @AppStorage("shareNameFontFace") private var shareFontFaceRaw = ""
    /// ShareAyah's `shareAyahLastActionMode`, for names: the sheet reopens in the mode last used.
    @AppStorage("shareNameLastActionMode") private var storedActionModeRaw: String = ActionMode.image.rawValue
    /// The card's design (`ShareBackdrop`), the Name card's own remembered choice.
    @AppStorage("shareNameBackdrop") private var storedBackdrop = ShareBackdrop.classic.rawValue

    @State private var actionMode: ActionMode = .image
    @State private var generatedImage: UIImage?
    @State private var activityItems: [Any] = []
    @State private var showingActivityView = false
    /// Whether the last system share actually completed (vs. cancelled) - gates the auto-dismiss.
    @State private var didCompleteShare = false
    @State private var didInit = false
    @State private var didFinishInitialSetup = false
    @State private var isGeneratingImage = false
    @State private var isSharing = false
    /// ShareAyah's generation guard: rapid toggle flips overlap renders, and without this the LAST
    /// render to FINISH won - a stale frame could land over the current options' image.
    @State private var imageGenerationID = 0
    private static let shareImageQueue = DispatchQueue(label: "app.shareName.imageGeneration", qos: .userInitiated)

    private var shareFace: Settings.IslamArabicFace {
        Settings.IslamArabicFace(rawValue: shareFontFaceRaw) ?? settings.islamArabicFace
    }

    private var shareFaceBinding: Binding<Settings.IslamArabicFace> {
        Binding(get: { shareFace }, set: { shareFontFaceRaw = $0.rawValue })
    }

    private var composed: String { Self.composedText(name) }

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

    /// The unified composition, honoring the persisted include toggles. Static and defaults-driven
    /// for the same reason `HadithShareSheet.composedText` is: anything else that wants "the name as
    /// the reader has chosen to share it" gets the identical string without building the sheet.
    static func composedText(_ name: NameOfAllah) -> String {
        let defaults = UserDefaults.standard
        /// An absent key means "never touched", which takes the sheet's own default - so the two
        /// can never disagree about what a fresh install shares.
        func flag(_ key: String, default fallback: Bool) -> Bool {
            defaults.object(forKey: key) == nil ? fallback : defaults.bool(forKey: key)
        }

        var parts: [String] = []
        if flag("shareNameArabic", default: true) {
            parts.append(name.name.removeDiacriticsFromLastLetter().sentTashkeel)
        }
        if flag("shareNameTransliteration", default: true) {
            parts.append(name.transliteration)
        }
        if flag("shareNameTranslation", default: true) {
            parts.append(name.meaning)
        }
        if flag("shareNameOtherNames", default: false), !name.otherNames.isEmpty {
            // The Arabic sentence takes the Arabic comma ("،"), not a Latin ", ".
            parts.append(String(localized: "Other Names: \(name.otherNames.joined(separator: AppLanguage.isArabicScript ? "، " : ", "))"))
        }
        // The First Found entries are Quran references; apps without the Quran have none.
        #if HAS_QURAN
        if flag("shareNameFirstFound", default: false) {
            parts.append(String(localized: "First Found: \(name.firstFoundShort.localizedDigits)"))
        }
        #endif
        if flag("shareNameDescription", default: false) {
            parts.append(name.desc)
        }
        if parts.isEmpty { parts.append(name.name.removeDiacriticsFromLastLetter().sentTashkeel) }
        return parts.joined(separator: "\n\n")
    }

    /// How many parts are on - the last one standing can't be turned off (an empty share is nothing).
    private var enabledPartCount: Int {
        var flags = [includeArabic, includeTransliteration, includeTranslation,
                     includeOtherNames && !name.otherNames.isEmpty,
                     includeDescription]
        #if HAS_QURAN
        flags.append(includeFirstFound)
        #endif
        return flags.filter { $0 }.count
    }

    var body: some View {
        SheetNavigationContainer {
            VStack(spacing: 0) {
                // What is being made comes first, the picture, the words or a link; the preview and
                // the choices under it follow.
                Picker("Action Mode", selection: $actionMode) {
                    Text("Image").tag(ActionMode.image)
                    Text("Text").tag(ActionMode.text)
                    Text("Link").tag(ActionMode.link)
                }
                .pickerStyle(SegmentedPickerStyle())
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 6)

                // The preview takes every point the controls leave it.
                GeometryReader { slot in
                    preview(in: slot.size)
                        .frame(width: slot.size.width, height: slot.size.height)
                }
                .scaleEffect(isSharing ? 0.98 : 1)
                .animation(.easeInOut(duration: 0.2), value: actionMode)
                .animation(.easeInOut, value: isSharing)

                // The card's design and what goes on it (or into the text); a link carries neither.
                // The face shapes the card rather than choosing what goes on it: it is in the
                // toolbar menu (`optionsMenu`).
                if actionMode != .link {
                    VStack(spacing: 12) {
                        if actionMode == .image { ShareStyleRow(selection: $storedBackdrop) }
                        includeRow
                    }
                    .padding(.top, 10)
                }

                ShareSheetActions(isSharing: isSharing, copy: performCopyOrGenerate, share: performShareOrGenerate)
                    .sheet(isPresented: $showingActivityView) {
                        if #available(iOS 16.0, *) {
                            ActivityView(activityItems: activityItems, onComplete: { didCompleteShare = $0 })
                                .presentationDetents([.medium])
                        } else {
                            ActivityView(activityItems: activityItems, onComplete: { didCompleteShare = $0 })
                        }
                    }
            }
            .navigationTitle(name.transliteration)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    // The face only matters on the drawn card with Arabic on it.
                    if includeArabic, actionMode == .image {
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
            // Only Other Names left on, and this Name has none: a card of nothing is not a share (the dua sheet's rule).
            if enabledPartCount == 0 { includeArabic = true }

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
        // Every trigger gated on didFinishInitialSetup, the ayah sheet's rule: onAppear already
        // renders once, and the state seeding used to echo through as a second, discarded render.
        .onChange(of: includeArabic) { _ in regenerate() }
        .onChange(of: includeTransliteration) { _ in regenerate() }
        .onChange(of: includeTranslation) { _ in regenerate() }
        .onChange(of: includeOtherNames) { _ in regenerate() }
        .onChange(of: includeFirstFound) { _ in regenerate() }
        .onChange(of: includeDescription) { _ in regenerate() }
        .onChange(of: shareFontFaceRaw) { _ in regenerate() }
        .onChange(of: actionMode) { newValue in
            if didFinishInitialSetup { settings.hapticFeedback() }
            // A link is a one-off, never the mode the sheet reopens in (`ActionMode.restored`).
            if newValue != .link { storedActionModeRaw = newValue.rawValue }
            if newValue == .image && generatedImage == nil { generatePreviewImage() }
        }
        .onChange(of: showingActivityView) { open in
            // Close the whole sheet only after a COMPLETED share. On cancel, stay put with the
            // configured preview intact.
            if !open && didCompleteShare {
                // A finished share with the sheet on its way out: a natural break for the review
                // prompt (AppReview.swift). `ActivityView` has already counted the share itself.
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
                ShareLinkPreview(title: name.transliteration, link: .name(name.number))
            case .image:
                if let img = generatedImage {
                    // The PREVIOUS image stays on screen while a regeneration runs, dimmed slightly
                    // so the swap reads as an update, not a teardown.
                    ShareCardPreview(image: img, slot: slot, dimmed: isGeneratingImage) {
                        ShareCopyMenu(text: composed, image: img)
                    }
                } else {
                    // First render only.
                    LoadingStateView(message: nil, symbol: "photo", size: .page)
                }
            case .text:
                // The name's English content, its own direction in either interface.
                ShareTextPreview(text: composedAttributedText, slot: slot, leftToRight: true) {
                    ShareCopyMenu(text: composed, image: generatedImage)
                }
            }
        }
    }

    /// What goes on the card or into the text, one chip each: on is the filled chip, and the last
    /// one on stays on. They were six switch rows in a 200 pt scroller that cut the fifth in half.
    private var includeRow: some View {
        let last = enabledPartCount == 1
        return CenteredChipFlow(spacing: 8) {
            ShareIncludeChip("Arabic", isOn: includeArabic, locked: last) { includeArabic = $0 }
            ShareIncludeChip("Transliteration", isOn: includeTransliteration, locked: last) { includeTransliteration = $0 }
            ShareIncludeChip("Translation", isOn: includeTranslation, locked: last) { includeTranslation = $0 }
            if !name.otherNames.isEmpty {
                ShareIncludeChip("Other Names", isOn: includeOtherNames, locked: last) { includeOtherNames = $0 }
            }
            #if HAS_QURAN
            ShareIncludeChip("First Found", isOn: includeFirstFound, locked: last) { includeFirstFound = $0 }
            #endif
            ShareIncludeChip("Description", isOn: includeDescription, locked: last) { includeDescription = $0 }
        }
        .padding(.horizontal, 16)
    }

    private func regenerate() {
        guard didFinishInitialSetup else { return }
        settings.hapticFeedback()
        generatePreviewImage()
    }

    /// The card's face, as the toolbar options menu (Design Grammar 6, the ayah share sheet's layout).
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

    private func performCopyOrGenerate() {
        settings.hapticFeedback()
        // Copying a Name to take somewhere else is a small win for the review prompt
        // (AppReview.swift), and with this sheet about to close, a moment it may ask at.
        AppReviewManager.shared.celebrate(.small)
        switch actionMode {
        case .link:
            AppClipboard.copy(AppLink.name(name.number).url.absoluteString)
            presentationMode.wrappedValue.dismiss()
        case .text:
            AppClipboard.copy(composed)
            presentationMode.wrappedValue.dismiss()
        case .image:
            // Not while a render is in flight: the image on screen then predates the last choice.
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

    private func performShareOrGenerate() {
        switch actionMode {
        case .link:
            presentShareSheet(with: [AppLinkShareItem(link: .name(name.number), title: name.transliteration)])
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

    /// Everything the card is drawn from, captured on the main actor before the render hops queues -
    /// the ayah sheet's rule: the render queue must never read view state a later toggle could be
    /// rewriting (and `UIScreen.main` is main-thread-only).
    private struct RenderInput {
        var arabic: String
        var transliteration: String
        var translation: String
        var otherNames: String
        var firstFound: String
        var desc: String
        var arabicFontName: String
        var accent: UIColor
        var highlightAllahNames: Bool
        var screenWidth: CGFloat
        var backdrop: ShareBackdrop
    }

    private func renderInput() -> RenderInput {
        let arabicText = includeArabic ? name.name.removeDiacriticsFromLastLetter().shownTashkeel : ""
        // "Basic" is a sentinel with no real UIFont and lands on the rounded-system fallback in
        // `drawImage`, the hadith card's rule.
        let usesCustomFace = shareFace != .basic
        var firstFound = ""
        #if HAS_QURAN
        if includeFirstFound { firstFound = name.firstFoundShort.localizedDigits }
        #endif
        return RenderInput(
            arabic: arabicText,
            transliteration: includeTransliteration ? name.transliteration : "",
            translation: includeTranslation ? name.meaning : "",
            otherNames: includeOtherNames && !name.otherNames.isEmpty
                ? name.otherNames.joined(separator: ", ") : "",
            firstFound: firstFound,
            desc: includeDescription ? name.desc : "",
            arabicFontName: usesCustomFace ? shareFace.fontName : Settings.systemArabicFontName,
            accent: settings.accentColor.color.uiColor,
            highlightAllahNames: settings.highlightAllahNamesIslam,
            // Clamped to a phone-like measure, exactly like the ayah card: on iPad/Mac the SCREEN is
            // 800-1400pt wide even when the window is narrow, and a card that wide reads terribly.
            screenWidth: min(UIScreen.main.bounds.width, ShareAyahRender.maxImageWidth),
            backdrop: ShareBackdrop(rawValue: storedBackdrop) ?? .classic
        )
    }

    /// Renders off the main thread on a serial queue, ShareAyah's way, so toggling never hitches.
    private func generatePreviewImage(completion: @escaping (UIImage) -> Void = { _ in }) {
        let input = renderInput()
        let generationID = imageGenerationID + 1
        imageGenerationID = generationID
        // The previous image deliberately STAYS visible (dimmed via isGeneratingImage) while this
        // render runs - nilling it here would collapse the preview and make the sheet jump.
        isGeneratingImage = true
        Self.shareImageQueue.async {
            // Superseded before we started drawing? Skip the render rather than draw and discard.
            // main.sync is deadlock-free here: nothing on the main thread blocks on this queue.
            let stillCurrent = DispatchQueue.main.sync { self.imageGenerationID == generationID }
            guard stillCurrent else { return }

            let img: UIImage = autoreleasepool { Self.drawImage(input) }
            DispatchQueue.main.async {
                guard self.imageGenerationID == generationID else { return }
                // Scoped to the image swap only - an unscoped withAnimation animates the whole
                // sheet's layout and amplifies the jump.
                withAnimation(.easeInOut(duration: 0.15)) {
                    self.generatedImage = img
                    self.isGeneratingImage = false
                }
                if self.actionMode == .image { self.activityItems = [img] }
                completion(img)
            }
        }
    }

    /// The share card, composed by the composer the ayah and hadith cards share (ShareCard.swift) on
    /// the chosen design (`ShareBackdrop`).
    ///
    /// The Name's own grammar, unlike the ayah and hadith cards: the Arabic is the HERO, centered
    /// and large, because a Name is one or two words and reads as a title. Its transliteration and
    /// meaning sit under it as a title's lines do, and what is said about it (its other names, where
    /// it is first found, its description) follows under the rule.
    private static func drawImage(_ input: RenderInput) -> UIImage {
        let backdrop = input.backdrop
        let inks = ShareCardInks(backdrop: backdrop, readerAccent: input.accent)
        let palette = inks.palette
        let accent = inks.accent
        let width = ShareCardComposer.width(screenWidth: input.screenWidth)

        // Rounded, to match the app's system-font design (the `fontDesign` environment does not
        // reach this UIKit-drawn image, so the design is asked for explicitly).
        let base = UIFont.preferredFont(forTextStyle: .body).pointSize
        let bodyFont = UIFont.roundedSystemFont(ofSize: base)
        // The hero: far larger than a passage's Arabic, because it is a title.
        let heroSize = (base * 2.9).rounded()
        let heroFont = UIFont(name: input.arabicFontName, size: heroSize) ?? UIFont.roundedSystemFont(ofSize: heroSize)
        let titleFont = UIFont.roundedSystemFont(ofSize: (base * 1.3).rounded(), weight: .semibold)
        let captionFont = UIFont.roundedSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .footnote).pointSize)

        let center = ShareCardComposer.paragraph(.center)
        let centerArabic = ShareCardComposer.paragraph(.center, .rightToLeft)
        // A description long enough to be a paragraph is set from the left, where the eye can find
        // the next line; a short one is centered under the name like the rest.
        let descriptionParagraph = ShareCardComposer.paragraph(input.desc.count <= 220 ? .center : .left, .leftToRight, lineSpacing: 3)

        // The classic card's hero takes the reader's accent, as it always has; a design's takes its own Arabic ink.
        let heroAttr: [NSAttributedString.Key: Any] = [.font: heroFont, .foregroundColor: backdrop == .classic ? accent : palette.arabic,
                                                       .paragraphStyle: centerArabic]
        var titleAttr: [NSAttributedString.Key: Any] = [.font: titleFont, .foregroundColor: palette.text, .paragraphStyle: center]
        var meaningAttr: [NSAttributedString.Key: Any] = [.font: bodyFont, .foregroundColor: palette.caption, .paragraphStyle: center]
        var bodyAttr: [NSAttributedString.Key: Any] = [.font: bodyFont, .foregroundColor: palette.text, .paragraphStyle: descriptionParagraph]
        var captionAttr: [NSAttributedString.Key: Any] = [.font: captionFont, .foregroundColor: palette.text.withAlphaComponent(0.85), .paragraphStyle: center]
        if palette.textShadow {
            // Lines over scenery carry a soft shadow so they read on the sea.
            let shadow = NSShadow()
            shadow.shadowOffset = CGSize(width: 0, height: 1)
            shadow.shadowBlurRadius = 8
            shadow.shadowColor = UIColor(white: 0, alpha: 0.55)
            titleAttr[.shadow] = shadow
            meaningAttr[.shadow] = shadow
            bodyAttr[.shadow] = shadow
            captionAttr[.shadow] = shadow
        }

        var pieces: [ShareCardPiece] = []
        func add(_ kind: ShareCardPiece.Kind, gap: CGFloat) {
            pieces.append(ShareCardPiece(kind: kind, gapAbove: pieces.isEmpty ? 0 : gap))
        }
        func addText(_ text: NSAttributedString, gap: CGFloat) {
            add(.text(inks.inked(text)), gap: gap)
        }
        /// The Share Ayah card's Allah-name reddening: the live rows highlight the names, so the
        /// shared image must too.
        func words(_ string: String, _ attributes: [NSAttributedString.Key: Any], highlightAllah: Bool = true) -> NSAttributedString {
            let piece = NSMutableAttributedString(string: string, attributes: attributes)
            ShareAllahInk.apply(to: piece, source: string, enabled: highlightAllah && input.highlightAllahNames, color: palette.allah)
            return piece
        }
        func kicker(_ string: String) -> NSAttributedString {
            ShareCardComposer.kicker(string, color: palette.caption, paragraph: center)
        }

        // The name, then the lines that read it: the transliteration names the glyph above it.
        if !input.arabic.isEmpty { addText(words(input.arabic, heroAttr), gap: 0) }
        if !input.transliteration.isEmpty { addText(words(input.transliteration, titleAttr, highlightAllah: false), gap: 6) }
        if !input.translation.isEmpty { addText(words(input.translation, meaningAttr), gap: 3) }

        // What is said about it, under the rule.
        let hasMore = !input.otherNames.isEmpty || !input.firstFound.isEmpty || !input.desc.isEmpty
        if hasMore, !pieces.isEmpty { add(.rule, gap: 20) }
        if !input.otherNames.isEmpty {
            addText(kicker(String(localized: "Other Names")), gap: 18)
            addText(words(input.otherNames, captionAttr), gap: 5)
        }
        if !input.firstFound.isEmpty {
            addText(kicker(String(localized: "First Found")), gap: 18)
            addText(words(input.firstFound, captionAttr, highlightAllah: false), gap: 5)
        }
        if !input.desc.isEmpty {
            addText(words(input.desc, bodyAttr), gap: 18)
        }

        guard !pieces.isEmpty else { return UIImage() }
        return ShareCardComposer.render(pieces: pieces, backdrop: backdrop, inks: inks, width: width)
    }
}
#endif
