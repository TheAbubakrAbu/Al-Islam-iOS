#if os(iOS)
import SwiftUI

// What every share sheet draws with: the ayah's (ShareAyah.swift), the hadith's (ShareHadith.swift)
// and a Name of Allah's (ShareName.swift). Here rather than in ShareAyah.swift, which ships only with
// the Quran reader, so an app without it (Al-Adhan) still shares a Name of Allah exactly the way
// Al-Islam does. The card itself is composed in ShareCard.swift over a design from
// Quran/Sharing/ShareBackdrop.swift (UIKit only, nothing of the reader's): an app that takes this
// file takes those two with it.

/// The UIKit color a share renderer draws with (ShareName.swift passes the accent this way).
extension Color { var uiColor: UIColor { UIColor(self) } }

/// Whether a share sheet sends the words, a drawn card, or a link that opens the app on them
/// (AppLink.swift). Only `text` and `image` are ever stored as the sheet's last mode: a link is a
/// one-off, and the Copy shortcuts that read the stored mode know only those two.
enum ActionMode: String {
    case text
    case image
    case link

    /// The mode a sheet reopens in: the stored one, never Link.
    static func restored(_ raw: String) -> ActionMode {
        let mode = ActionMode(rawValue: raw) ?? .image
        return mode == .link ? .image : mode
    }
}

/// The share sheets' Link preview: what the link opens, the address itself, and what happens for
/// someone without the app, on a surface of the sheet's own (the Text preview's), so the modes swap
/// in one slot. It was white on a black slab in all three sheets until 2026-11-30.
struct ShareLinkPreview: View {
    @Environment(\.appearance) private var appearance
    let title: String
    let url: URL
    /// False for a link of another app's (a place in Maps).
    var opensHere = true

    init(title: String, link: AppLink) {
        self.title = title
        url = link.url
    }

    init(title: String, url: URL, opensHere: Bool) {
        self.title = title
        self.url = url
        self.opensHere = opensHere
    }

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "link")
                .font(.title3.weight(.semibold))
                .foregroundColor(appearance.accent)
                .frame(width: 48, height: 48)
                .background(Circle().fill(appearance.accent.opacity(0.22)))

            Text(title)
                .font(.headline)
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)

            Text(verbatim: url.absoluteString)
                .font(.footnote.monospaced())
                .foregroundColor(.primary.opacity(0.72))
                .multilineTextAlignment(.center)
                .textSelection(.enabled)
                .environment(\.layoutDirection, .leftToRight)

            if opensHere {
                Text("Opens this in \(AppIdentifiers.displayName). Without the app, it opens the App Store.")
                    .font(.caption)
                    .foregroundColor(.primary.opacity(0.55))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
        .contentSurface(cornerRadius: 22)
        .padding(.horizontal, 16)
        .transition(.opacity.combined(with: .scale(scale: 0.98)))
    }
}

// MARK: - The share sheets' shared controls

// One look for the three sheets (Abu, 2026-11-30, of Share Ayah: "prettier and simpler", then of the
// hadith and Name sheets: "Yes please"): what is being made at the top, the preview in the room that
// is left, the card's design as painted swatches, what goes on it as chips, Copy beside Share.

/// A chip of a share sheet's include row: filled in the accent while its part is included, the
/// tafsir bands' chip (`ChoiceChipRow`) with a mark in front, a check or a plus, so several can be
/// on at once and the chip keeps its width as it flips.
struct ShareIncludeChipLabel: View {
    @Environment(\.appearance) private var appearance
    let title: LocalizedStringKey
    let isOn: Bool
    /// Whether the chip opens a menu (the translations, a hadith's details and its chain).
    var isMenu = false

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: isOn ? "checkmark" : "plus")
                .font(.caption2.weight(.bold))
                .frame(width: 12)
            Text(title)
                .lineLimit(1)
            if isMenu {
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
                    .opacity(0.7)
            }
        }
        // A size under the tafsir bands' chips: three have to share a phone's width, the
        // narrowest ones included (measured 2026-11-30: at subheadline they needed 416 pt).
        .font(.footnote.weight(.semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .foregroundStyle(isOn ? Color.white : appearance.accent)
        .background(Capsule().fill(isOn ? appearance.accent : appearance.accent.opacity(0.12)))
        .contentShape(Capsule())
        .animation(.easeInOut(duration: 0.15), value: isOn)
    }
}

/// An include chip that flips one part. `locked` holds the last part on: a card or a text of
/// nothing is not a share.
struct ShareIncludeChip: View {
    let title: LocalizedStringKey
    let isOn: Bool
    var locked = false
    let set: (Bool) -> Void

    init(_ title: LocalizedStringKey, isOn: Bool, locked: Bool = false, set: @escaping (Bool) -> Void) {
        self.title = title
        self.isOn = isOn
        self.locked = locked
        self.set = set
    }

    var body: some View {
        Button {
            guard !(isOn && locked) else { return }
            withAnimation(.easeInOut) { set(!isOn) }
        } label: {
            ShareIncludeChipLabel(title: title, isOn: isOn)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Keeps a menu of switches open while they are flipped (iOS 16.4).
struct ShareMenuStaysOpen: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.4, *) {
            content.menuActionDismissBehavior(.disabled)
        } else {
            content
        }
    }
}

/// The image card's design: one small picture per backdrop, the design itself painted with bars in
/// its inks where the words go, so a design is chosen by its look (they were five captioned chips
/// with SF Symbols standing in for the designs until 2026-11-30). `selection` is the sheet's own
/// remembered choice, a `ShareBackdrop` raw value.
struct ShareStyleRow: View {
    @Environment(\.appearance) private var appearance
    @Binding var selection: String

    var body: some View {
        HStack(spacing: 10) {
            ForEach(ShareBackdrop.allCases) { backdrop in
                let selected = (ShareBackdrop(rawValue: selection) ?? .classic) == backdrop
                Button {
                    Settings.shared.hapticFeedback()
                    withAnimation(.easeInOut(duration: 0.2)) { selection = backdrop.rawValue }
                } label: {
                    Image(uiImage: backdrop.swatch(accent: Settings.shared.accentColor.color.uiColor))
                        .resizable()
                        .frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.16), lineWidth: 1)
                        )
                        .padding(4)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(appearance.accent, lineWidth: 2.5)
                                .opacity(selected ? 1 : 0)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(backdrop.title)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// The card in a share sheet's preview slot, at its own size when the slot has the room and scaled
/// to fit when it does not. A card the full-height sheet would shrink below about half its size (a
/// long ayah, a long narration) scrolls at full width instead, where its words can still be read;
/// a card a chain made wider than the phone scrolls both ways at a size its names can be read at.
struct ShareCardPreview<MenuItems: View>: View {
    let image: UIImage
    let slot: CGSize
    /// A render is running: the card on screen predates the last choice.
    let dimmed: Bool
    @ViewBuilder let menu: () -> MenuItems

    var body: some View {
        let room = CGSize(width: max(1, slot.width - 40), height: max(1, slot.height - 36))
        let widthScale = min(1, room.width / max(1, image.size.width))
        let fitScale = min(widthScale, room.height / max(1, image.size.height))
        let wide = widthScale < 0.6 && slot.height >= 320
        let tall = !wide && fitScale < widthScale * 0.55 && slot.height >= 320
        let scale = wide ? 0.6 : (tall ? widthScale : fitScale)
        let card = Image(uiImage: image)
            .resizable()
            .frame(width: image.size.width * scale, height: image.size.height * scale)
            .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 20 * scale, style: .continuous))
            .contextMenu { menu() }
            // The card floats over the sheet: on the black card, the rim is what holds its edge.
            .shadow(color: .black.opacity(0.28), radius: 18, x: 0, y: 10)
            .opacity(dimmed ? 0.6 : 1)
            .animation(.easeInOut(duration: 0.15), value: dimmed)
            .transition(.opacity)
            .accessibilityLabel("Preview")
        if wide {
            ScrollViewReader { proxy in
                ScrollView([.horizontal, .vertical]) {
                    card
                        .padding(18)
                        .id("card")
                }
                // The middle of the card's top: its words are centred, and a chain opens at its head.
                .onAppear { proxy.scrollTo("card", anchor: UnitPoint(x: 0.5, y: 0)) }
            }
        } else if tall {
            ScrollView {
                card
                    .padding(.vertical, 18)
                    .frame(maxWidth: .infinity)
            }
        } else {
            card
        }
    }
}

/// The words as they will be pasted, on a surface of the sheet's own (they were white on a black
/// slab until 2026-11-30). Long text scrolls rather than shrinking to fit; short text rests in the
/// middle of the slot.
struct ShareTextPreview<MenuItems: View>: View {
    let text: AttributedString
    let slot: CGSize
    /// The words read left to right whatever the interface (they carry English).
    var leftToRight = false
    @ViewBuilder let menu: () -> MenuItems

    var body: some View {
        ScrollView {
            Text(text)
                .font(.body)
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .leftToRightContent(leftToRight)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .contentSurface(cornerRadius: 22)
                .padding(.horizontal, 16)
                .contextMenu { menu() }
                .transition(.opacity)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: slot.height)
        }
    }
}

/// Copy beside Share, the two ends of every share sheet: plain glass and tinted glass, each with
/// its symbol (they were two unlabelled-by-symbol slabs of the same tint).
struct ShareSheetActions: View {
    /// The share is being handed to the system sheet: the Share label dips.
    let isSharing: Bool
    let copy: () -> Void
    let share: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button {
                copy()
            } label: {
                Label("Copy", systemImage: "doc.on.doc")
                    .font(.headline)
            }
            .buttonStyle(.glassAction(tinted: false))

            Button {
                Settings.shared.hapticFeedback()
                share()
            } label: {
                Label("Share", systemImage: "square.and.arrow.up")
                    .font(.headline)
                    .scaleEffect(isSharing ? 0.96 : 1)
            }
            .buttonStyle(.glassAction)
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 12)
    }
}

/// What a share sheet's preview card and its Text preview offer on a hold: the words, and the card.
struct ShareCopyMenu: View {
    let text: String
    let image: UIImage?

    var body: some View {
        Text("Copy")
            .foregroundStyle(.secondary)

        Button {
            Settings.shared.hapticFeedback()
            AppClipboard.copy(text)
        } label: { Label("Copy Text", systemImage: "doc.on.doc") }

        if let image {
            Button {
                Settings.shared.hapticFeedback()
                AppClipboard.copy(image)
            } label: { Label("Copy Image", systemImage: "doc.on.doc") }
        }
    }
}

// MARK: - The one share screen

/// Every share sheet's frame: what is being made at the top (a picture, words or a link), the preview in
/// the room that is left, the card's design, what goes on it, then Copy beside Share, with ✕ on the left
/// and the options on the right.
///
/// One frame since 2026-12-29 (Abu: "all places where share exists I want consistency between all of them
/// ... reuse shared components"). The ayah, hadith, Name, letter, dua and word sheets were six copies of
/// this layout, and everything else (an article, a lesson, a surah, a book, a result) went straight to
/// iOS's own sheet with a bare link. A sheet brings its preview, its chips and its options; the order, the
/// spacing and the way out are here.
struct ShareSheetFrame<Preview: View, Includes: View, Options: View>: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @Environment(\.presentationMode) private var presentationMode

    /// "Share Ayah", "Share Article": what the menu row that opened it said.
    let title: String
    @Binding var mode: ActionMode
    /// What can be made: no picture of a very long selection, no link for what has none.
    var modes: [ActionMode] = [.image, .text, .link]
    /// The card's design, a `ShareBackdrop` raw value the sheet remembers.
    @Binding var backdrop: String
    /// False for a picture that is not a card of the app's (a chart as it stands on its page).
    var hasStyles = true
    let isSharing: Bool
    /// iOS's own sheet, over this one, with what Share hands it.
    @Binding var showsSystemSheet: Bool
    let items: [Any]
    /// Why the card is not what was expected, under the preview.
    var notes: [String] = []
    /// Whether the options have anything to change now.
    var showsOptions = false
    let copy: () -> Void
    let share: () -> Void
    @ViewBuilder let preview: (CGSize) -> Preview
    @ViewBuilder let includes: () -> Includes
    @ViewBuilder let options: () -> Options

    @State private var didCompleteShare = false
    /// The mode it opened in has settled: a change after this is the reader's.
    @State private var hasOpened = false

    var body: some View {
        SheetNavigationContainer {
            VStack(spacing: 0) {
                if modes.count > 1 {
                    Picker("Action Mode", selection: $mode) {
                        if modes.contains(.image) { Text("Image").tag(ActionMode.image) }
                        if modes.contains(.text) { Text("Text").tag(ActionMode.text) }
                        if modes.contains(.link) { Text("Link").tag(ActionMode.link) }
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 6)
                }

                // The preview takes every point the controls leave it.
                GeometryReader { slot in
                    ZStack { preview(slot.size) }
                        .frame(width: slot.size.width, height: slot.size.height)
                }
                .scaleEffect(isSharing ? 0.98 : 1)
                .animation(.easeInOut(duration: 0.2), value: mode)
                .animation(.easeInOut, value: isSharing)

                ForEach(notes, id: \.self) { note in
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 24)
                        .padding(.top, 4)
                        .transition(.opacity)
                }

                // The card's design and what goes on it (or into the text); a link carries neither. What
                // shapes the card rather than choosing what goes on it (the face, the signs) is an option.
                if mode != .link, hasStyles {
                    VStack(spacing: 12) {
                        if mode == .image { ShareStyleRow(selection: $backdrop) }
                        includes()
                    }
                    .padding(.top, 10)
                }

                ShareSheetActions(isSharing: isSharing, copy: copy, share: share)
                    .sheet(isPresented: $showsSystemSheet) {
                        ActivityView(activityItems: items, onComplete: { didCompleteShare = $0 })
                            .presentationDetents([.medium])
                    }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if showsOptions, mode != .link { options() }
                }
            }
            .sheetDismissToolbar()
            // Full size before the wash, so the background always covers the whole sheet.
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accentWashedBackground()
        }
        // Switched to the card in a sheet that opened at half height (on Text): the card is drawn at its
        // real size, so the sheet rises to show it.
        .sheetPrefersLarge(hasOpened && mode == .image)
        .accentColor(settings.accentColor.color)
        .onAppear { DispatchQueue.main.async { hasOpened = true } }
        .onChange(of: showsSystemSheet) { open in
            if open {
                didCompleteShare = false
            } else if didCompleteShare {
                // Closed only by a share that went through: cancelling iOS's sheet keeps the card as it was
                // set up. A finished share is a natural break for the review prompt (AppReview.swift).
                AppReviewManager.shared.notePause()
                presentationMode.wrappedValue.dismiss()
            }
        }
    }
}

/// The options button of a share sheet, the same glyph on every one.
struct ShareOptionsMenu<Items: View>: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ViewBuilder let items: () -> Items

    var body: some View {
        Menu {
            items()
        } label: {
            Image(systemName: "slider.horizontal.3")
        }
        .fixedMenuOrder()
        .tint(Settings.shared.accentColor.color)
        .accessibilityLabel("Share options")
    }
}

/// Share for everything that is not an ayah, a hadith, a Name, a letter, a dua or a word, on the same
/// screen as those: a page and its first words, a surah, a book, a day's dates, a calculator's result
/// (`PageShare`, AppLink.swift). As a picture, as words, or as the link that opens it in the app.
struct PageShareSheet: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @Environment(\.presentationMode) private var presentationMode

    let share: PageShare

    // What travels with the share, remembered so the sheet reopens the way it was left.
    @AppStorage("sharePageArabic") private var includeArabic = true
    @AppStorage("sharePageWords") private var includeWords = true
    @AppStorage("sharePageSource") private var includeSource = true
    /// The words as text: the whole page, or only what the card shows.
    @AppStorage("sharePageWhole") private var includeWhole = true
    /// The link under the words, for whoever wants to read the page itself.
    @AppStorage("sharePageLink") private var includeLink = true
    /// The mode last used; never Link (`ActionMode.restored`).
    @AppStorage("sharePageLastActionMode") private var storedActionModeRaw: String = ActionMode.image.rawValue
    /// The card's design (`ShareBackdrop`).
    @AppStorage("sharePageBackdrop") private var storedBackdrop = ShareBackdrop.classic.rawValue

    @State private var actionMode: ActionMode = .image
    /// Built once, as the sheet opens: a page's words are read from its pack.
    @State private var words = ""
    @State private var whole = ""
    @State private var generatedImage: UIImage?
    @State private var activityItems: [Any] = []
    @State private var showingActivityView = false
    @State private var didInit = false
    @State private var didFinishInitialSetup = false
    @State private var isGeneratingImage = false
    @State private var isSharing = false
    /// The last render to START wins, never the last to finish (ShareName's guard).
    @State private var imageGenerationID = 0
    private static let shareImageQueue = DispatchQueue(label: "app.sharePage.imageGeneration", qos: .userInitiated)

    /// A bare link with a name (a citation) has nothing to draw or to say: it is sent as the link it is.
    private var modes: [ActionMode] {
        if share.url == nil { return [.image, .text] }
        return hasArabic || share.words != nil || share.text != nil ? [.image, .text, .link] : [.link]
    }
    private var hasArabic: Bool { !share.arabic.isEmpty }
    private var hasSource: Bool { !share.source.isEmpty }
    /// A page with more to say than its card shows.
    private var hasWhole: Bool { !whole.isEmpty && whole != words }

    /// The words as the text share and the card's Copy Text send them.
    private var composed: String { composed(limit: .max) }

    private func composed(limit: Int) -> String {
        var parts: [String] = []
        if hasArabic, includeArabic { parts.append(share.arabic) }
        parts.append(share.title)
        if hasSource, includeSource { parts.append(share.source) }
        let body = hasWhole && includeWhole ? whole : (includeWords ? words : "")
        if !body.isEmpty { parts.append(body.count > limit ? String(body.prefix(limit)) + "\u{2026}" : body) }
        if let url = share.url, includeLink { parts.append(url.absoluteString) }
        return parts.joined(separator: "\n\n")
    }

    private var previewText: AttributedString {
        // All of it is sent; a book-long page is only shown as far as anyone would scroll here.
        let plain = composed(limit: 6000)
        var text = AttributedString(plain)
        guard settings.highlightAllahNamesIslam else { return text }
        for range in ShareAllahInk.nsRanges(in: plain) {
            if let swiftRange = Range(range, in: plain), let attributed = Range(swiftRange, in: text) {
                text[attributed].foregroundColor = .red
            }
        }
        return text
    }

    var body: some View {
        ShareSheetFrame(title: share.sheetTitle, mode: $actionMode, modes: modes, backdrop: $storedBackdrop,
                        isSharing: isSharing, showsSystemSheet: $showingActivityView, items: activityItems,
                        copy: performCopy, share: performShare) { slot in
            preview(in: slot)
        } includes: {
            includeRow
        } options: {
            EmptyView()
        }
        .onAppear {
            guard !didInit else { return }
            didInit = true
            words = share.words?() ?? ""
            whole = share.text?() ?? ""
            if words.isEmpty { words = PageShare.opening(of: whole) }
            withAnimation {
                actionMode = modes == [.link] || (share.opensOnLink && share.url != nil) ? .link : ActionMode.restored(storedActionModeRaw)
                generatePreviewImage()
            }
            DispatchQueue.main.async { didFinishInitialSetup = true }
        }
        .onChange(of: storedBackdrop) { _ in
            guard didFinishInitialSetup else { return }
            generatePreviewImage()
        }
        .onChange(of: includeArabic) { _ in regenerate() }
        .onChange(of: includeWords) { _ in regenerate() }
        .onChange(of: includeSource) { _ in regenerate() }
        .onChange(of: actionMode) { newValue in
            guard didFinishInitialSetup else { return }
            settings.hapticFeedback()
            // A link is a one-off, never the mode the sheet reopens in (`ActionMode.restored`).
            if newValue != .link { storedActionModeRaw = newValue.rawValue }
            if newValue == .image && generatedImage == nil { generatePreviewImage() }
        }
    }

    @ViewBuilder
    private func preview(in slot: CGSize) -> some View {
        switch actionMode {
        case .link:
            if let url = share.url { ShareLinkPreview(title: share.title, url: url, opensHere: share.link != nil) }
        case .image:
            if let img = generatedImage {
                ShareCardPreview(image: img, slot: slot, dimmed: isGeneratingImage) {
                    ShareCopyMenu(text: composed, image: img)
                }
            } else {
                LoadingStateView(message: nil, symbol: "photo", size: .page)
            }
        case .text:
            ShareTextPreview(text: previewText, slot: slot) {
                ShareCopyMenu(text: composed, image: generatedImage)
            }
        }
    }

    /// One chip for each part this share has. The title always goes, so no chip has to stay on.
    @ViewBuilder
    private var includeRow: some View {
        CenteredChipFlow(spacing: 8) {
            if hasArabic {
                ShareIncludeChip("Arabic", isOn: includeArabic) { includeArabic = $0 }
            }
            if hasSource {
                ShareIncludeChip("Source", isOn: includeSource) { includeSource = $0 }
            }
            if !words.isEmpty, !(actionMode == .text && hasWhole && includeWhole) {
                ShareIncludeChip(hasWhole ? "First Words" : "Details", isOn: includeWords) { includeWords = $0 }
            }
            if actionMode == .text, hasWhole {
                ShareIncludeChip("Whole Page", isOn: includeWhole) { includeWhole = $0 }
            }
            if actionMode == .text, share.url != nil {
                ShareIncludeChip("Link", isOn: includeLink) { includeLink = $0 }
            }
        }
        .padding(.horizontal, 16)
    }

    private func regenerate() {
        guard didFinishInitialSetup else { return }
        settings.hapticFeedback()
        generatePreviewImage()
    }

    private func presentSystemSheet(with items: [Any]) {
        withAnimation(.spring(response: 0.2, dampingFraction: 0.7)) { isSharing = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            activityItems = items
            showingActivityView = true
            withAnimation(.easeOut(duration: 0.18)) { isSharing = false }
        }
    }

    private func performCopy() {
        settings.hapticFeedback()
        AppReviewManager.shared.celebrate(.small)
        switch actionMode {
        case .link:
            guard let url = share.url else { return }
            AppClipboard.copy(url.absoluteString)
        case .text:
            AppClipboard.copy(composed)
        case .image:
            guard !isGeneratingImage, let img = generatedImage else {
                generatePreviewImage { img in
                    AppClipboard.copy(img)
                    presentationMode.wrappedValue.dismiss()
                }
                return
            }
            AppClipboard.copy(img)
        }
        presentationMode.wrappedValue.dismiss()
    }

    private func performShare() {
        switch actionMode {
        case .link:
            guard let url = share.url else { return }
            presentSystemSheet(with: [AppLinkShareItem(url: url, title: share.title)])
        case .text:
            presentSystemSheet(with: [composed])
        case .image:
            if !isGeneratingImage, let img = generatedImage {
                presentSystemSheet(with: [img])
            } else {
                generatePreviewImage { img in presentSystemSheet(with: [img]) }
            }
        }
    }

    // MARK: Card rendering

    /// Everything the card is drawn from, read on the main actor before the render changes queues.
    private struct RenderInput {
        var title: String
        var arabic: String
        var words: String
        var source: String
        var arabicFontName: String
        var accent: UIColor
        var highlightAllahNames: Bool
        var screenWidth: CGFloat
        var backdrop: ShareBackdrop
    }

    private func renderInput() -> RenderInput {
        let face = settings.islamArabicFace
        return RenderInput(
            title: share.title,
            arabic: includeArabic ? share.arabic : "",
            words: includeWords ? words : "",
            source: includeSource ? share.source : "",
            arabicFontName: face != .basic ? face.fontName : Settings.systemArabicFontName,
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

    /// The card, on the composer every share card is drawn by (ShareCard.swift): the Arabic first where there
    /// is some, the name, the rule, the words, and where it is from in the accent at the foot.
    private static func drawImage(_ input: RenderInput) -> UIImage {
        let backdrop = input.backdrop
        let inks = ShareCardInks(backdrop: backdrop, readerAccent: input.accent)
        let palette = inks.palette
        let width = ShareCardComposer.width(screenWidth: input.screenWidth)

        let base = UIFont.preferredFont(forTextStyle: .body).pointSize
        let arabicWords = input.arabic.split(whereSeparator: { $0.isWhitespace }).count
        let arabicScale: CGFloat = arabicWords <= 4 ? 2.3 : arabicWords <= 12 ? 1.75 : 1.5
        let arabicSize = (base * arabicScale).rounded()
        let arabicFont = UIFont(name: input.arabicFontName, size: arabicSize) ?? UIFont.roundedSystemFont(ofSize: arabicSize)
        let titleScale: CGFloat = input.title.count <= 44 ? 1.45 : 1.25
        let titleFont = UIFont.roundedSystemFont(ofSize: (base * titleScale).rounded(), weight: .bold)
        let bodyFont = UIFont.roundedSystemFont(ofSize: base)
        let sourceFont = UIFont.roundedSystemFont(ofSize: (base * 0.94).rounded(), weight: .semibold)

        let arabicParagraph = ShareCardComposer.paragraph(.center, .rightToLeft, lineSpacing: (arabicSize * 0.12).rounded())
        let centerParagraph = ShareCardComposer.paragraph(.center, lineSpacing: 2)
        // A result in lines, or a few words, is centred; a passage reads from its own edge.
        let isPassage = input.words.count > 280 || input.words.contains("\n")
        let passageParagraph = ShareCardComposer.paragraph(isPassage ? .natural : .center, lineSpacing: 3, paragraphSpacing: 4)

        var titleAttr: [NSAttributedString.Key: Any] = [.font: titleFont, .foregroundColor: palette.text, .paragraphStyle: centerParagraph]
        var bodyAttr: [NSAttributedString.Key: Any] = [.font: bodyFont, .foregroundColor: palette.caption, .paragraphStyle: passageParagraph]
        if palette.textShadow {
            let shadow = NSShadow()
            shadow.shadowOffset = CGSize(width: 0, height: 1)
            shadow.shadowBlurRadius = 8
            shadow.shadowColor = UIColor(white: 0, alpha: 0.55)
            titleAttr[.shadow] = shadow
            bodyAttr[.shadow] = shadow
        }

        var pieces: [ShareCardPiece] = []
        func add(_ string: String, _ attributes: [NSAttributedString.Key: Any], gap: CGFloat, highlightAllah: Bool = false) {
            let text = NSMutableAttributedString(string: string, attributes: attributes)
            ShareAllahInk.apply(to: text, source: string, enabled: highlightAllah && input.highlightAllahNames, color: palette.allah)
            pieces.append(ShareCardPiece(kind: .text(inks.inked(text)), gapAbove: pieces.isEmpty ? 0 : gap))
        }

        if !input.arabic.isEmpty {
            add(input.arabic, [.font: arabicFont, .foregroundColor: palette.arabic, .paragraphStyle: arabicParagraph], gap: 0, highlightAllah: true)
        }
        add(input.title, titleAttr, gap: 14)
        if !input.words.isEmpty {
            pieces.append(ShareCardPiece(kind: .rule, gapAbove: 18))
            add(input.words, bodyAttr, gap: 18, highlightAllah: true)
        }
        if !input.source.isEmpty {
            add(input.source, [.font: sourceFont, .foregroundColor: inks.accent, .paragraphStyle: centerParagraph], gap: 22)
        }

        let overflow = NSAttributedString(string: "\u{2026}", attributes: bodyAttr)
        return ShareCardComposer.render(pieces: pieces, backdrop: backdrop, inks: inks, width: width, overflowNote: overflow)
    }
}

/// Opens a share screen from anywhere: a bar's menu, a row's long press, a result's button. Presented on the
/// screen in front rather than by a `.sheet`, because a menu's own row is gone by the time its action runs
/// (`presentSystemShareSheet`).
@MainActor
enum ShareScreen {
    static func present(_ share: PageShare) { present(PageShareSheet(share: share)) }

    static func present<Sheet: View>(_ sheet: Sheet) {
        guard let top = topmostViewController() else { return }
        // A tree of its own, so the app's type, colors and tab are handed to it.
        let host = UIHostingController(rootView: sheet
            .smallMediumSheetPresentation(startLarge: true)
            .environment(\.accentPlace, .here)
            .appFontDesign()
            .appearanceEnvironment())
        if UIDevice.current.userInterfaceIdiom == .phone, let presentation = host.sheetPresentationController {
            presentation.detents = [.medium(), .large()]
            presentation.selectedDetentIdentifier = .large
            presentation.prefersGrabberVisible = true
        }
        top.present(host, animated: true)
    }
}

enum ShareAyahRender {
    /// The widest layout measure a share image is drawn at. iPhones are all narrower than this, so
    /// they render at their real screen width as always; iPad/Mac (where `UIScreen.main` reports the
    /// full 800-1400pt display regardless of the window) clamp down to a phone-proportioned card.
    static let maxImageWidth: CGFloat = 440
}

/// The name of Allah in red on a share card and its text preview: every spelling, Latin and Arabic, that
/// `HighlightedSnippet` counts as the name, so a card paints exactly what the reader paints.
enum ShareAllahInk {
    static func nsRanges(in source: String) -> [NSRange] {
        (HighlightedSnippet.latinAllahRanges(in: source) + HighlightedSnippet.arabicAllahRanges(in: source))
            .map { NSRange($0, in: source) }
    }

    /// `color`: the share card passes its backdrop's own Allah ink (`ShareBackdrop.Palette.allah`).
    /// `plainColor`: on tajweed-colored text, the card's plain text color - any other color on a letter
    /// of the name is a rule's and stays (`AllahNameInk`). Nil reddens the whole name.
    static func apply(to attributed: NSMutableAttributedString, source: String, enabled: Bool,
                      color: UIColor = .red, plainColor: UIColor? = nil) {
        guard enabled, attributed.length > 0 else { return }
        for range in nsRanges(in: source) {
            if let plainColor {
                AllahNameInk.paint(attributed, range: range, color: color, plain: plainColor)
            } else {
                attributed.addAttribute(.foregroundColor, value: color, range: range)
            }
        }
    }

    static func swiftUIText(_ string: String, baseColor: Color, enabled: Bool) -> AttributedString {
        var attributed = AttributedString(string)
        attributed.foregroundColor = baseColor
        guard enabled else { return attributed }
        let mutable = NSMutableAttributedString(attributedString: NSAttributedString(attributed))
        for range in nsRanges(in: string) {
            mutable.addAttribute(.foregroundColor, value: UIColor.red, range: range)
        }
        return AttributedString(mutable)
    }
}
#endif
