// Imported unconditionally: the `focusableImage` modifier at the bottom of this file lives OUTSIDE the iOS-only
// block (the screens that use it build for the watch too), so SwiftUI has to be in scope on every platform.
import SwiftUI

#if os(iOS)

// MARK: - Fullscreen focus overlay

/// One thing shown as large as the screen allows: an Arabic letter, a surah name, or one of the 99 Names.
/// `arabic` is the hero - everything else is supporting text under it.
struct FocusItem: Identifiable, Equatable {
    let id: String
    let arabic: String
    let title: String
    let subtitle: String?
    let footnote: String?
    /// Extra Arabic shown small beneath the hero (a letter's three forms, a surah's number, …).
    let secondaryArabic: String?
    let shareLabel: String
    let shareText: String
    /// Letters from non-Arabic scripts (پ, چ, ژ …) aren't in the Quranic font, so they must fall back.
    let allowsQuranicFont: Bool
    /// An asset name. When set, the hero is that image - pinch/double-tap to zoom - instead of Arabic text,
    /// and the caption sits under it. This is what makes every diagram in the app openable full screen.
    let imageName: String?
    /// Parts of the image picked out (`ImageMarksOverlay`), as fractions of it: the rest is dimmed and
    /// each part ringed, full screen and in what Copy and Share send. Empty for a plain image.
    let imageMarks: [CGRect]
    /// One of the 99 Names, when the overlay was opened from a grid tile: the overlay then shows what
    /// the LIST row shows when it expands - Other Names, the description, and the two doors under it
    /// (Abu, 2026-09-23: "when I click on a name I want it to do the same thing that list mode does").
    /// Nil for every other kind of focus item, which has no such second half.
    let nameDetail: NameOfAllah?
    /// One of the 99 Names, whatever way the overlay was opened: its Share button then opens the Share
    /// Name sheet (the card, the text or the link, and what goes on it) instead of the system sheet
    /// with one line of text (Abu, 2026-12-01: "when I click share name it just shares text I want it
    /// to open share name picker"). Nil for every other kind of item, which shares as before.
    var shareName: NameOfAllah? = nil
    /// A letter of the alphabet, the same way: its Share button opens Share Letter (the card, the
    /// text or the link) instead of sending one line of text (Abu, 2026-12-13).
    var shareLetter: LetterData? = nil
    /// The link that opens this item in the app (AppLink.swift), for the items that are a place:
    /// a surah, a hadith book, a Name, a letter. Nil for a number or a picture. Set with `linked`.
    var link: AppLink? = nil
    /// What the share sheet calls that link.
    var linkTitle: String? = nil

    func sharingName(_ name: NameOfAllah) -> FocusItem {
        var copy = self
        copy.shareName = name
        return copy
    }

    func sharingLetter(_ letter: LetterData) -> FocusItem {
        var copy = self
        copy.shareLetter = letter
        return copy
    }

    func linked(to link: AppLink, title: String) -> FocusItem {
        var copy = self
        copy.link = link
        copy.linkTitle = title
        return copy
    }

    init(
        id: String,
        arabic: String,
        title: String,
        subtitle: String? = nil,
        footnote: String? = nil,
        secondaryArabic: String? = nil,
        shareLabel: String,
        shareText: String,
        allowsQuranicFont: Bool = true,
        imageName: String? = nil,
        imageMarks: [CGRect] = [],
        nameDetail: NameOfAllah? = nil
    ) {
        self.id = id
        self.arabic = arabic
        self.title = title
        self.subtitle = subtitle
        self.footnote = footnote
        self.secondaryArabic = secondaryArabic
        self.shareLabel = shareLabel
        self.shareText = shareText
        self.allowsQuranicFont = allowsQuranicFont
        self.imageName = imageName
        self.imageMarks = imageMarks
        self.nameDetail = nameDetail
    }

    /// The image as Copy and Share send it: the asset itself, or with its marks drawn in.
    @MainActor
    var shareImage: UIImage? {
        guard let imageName, let asset = UIImage(named: imageName) else { return nil }
        // ImageRenderer is iOS 16; the siblings that share this file still build for 15, where the
        // plain picture goes out instead.
        guard !imageMarks.isEmpty, #available(iOS 16.0, *) else { return asset }
        let renderer = ImageRenderer(content:
            Image(uiImage: asset)
                .resizable()
                .overlay(ImageMarksOverlay(marks: imageMarks))
                .frame(width: asset.size.width, height: asset.size.height)
        )
        renderer.scale = asset.scale
        return renderer.uiImage ?? asset
    }
}

/// Drives the app-wide focus overlay. A singleton rather than an `EnvironmentObject` because the rows that
/// present it (letter rows, name rows, surah context menus) live deep inside lists across three tabs, and
/// threading a binding down to each of them would touch far more code than it's worth.
@MainActor
final class FocusOverlayPresenter: ObservableObject {
    static let shared = FocusOverlayPresenter()
    private init() {}

    @Published var item: FocusItem?

    func present(_ item: FocusItem) {
        withAnimation(.easeInOut(duration: 0.22)) {
            self.item = item
        }
    }

    func dismiss() {
        withAnimation(.easeInOut(duration: 0.2)) {
            item = nil
        }
    }
}

/// What a 99 Names grid tile's tap shows under the hero: everything the LIST row reveals when it
/// expands (Abu, 2026-09-23: "when I click on a name I want it to do the same thing that list mode
/// does ... but can't open it at the end").
///
/// The "can't open it at the end" is the constraint that shapes this. The overlay is a plain
/// `ZStack` layer at the app root, NOT inside a `NavigationStack`, so a `NavigationLink` here fires
/// into nothing. So the two doors the expanded row offers are re-routed rather than dropped:
/// - "More about this name" presents `NameDetailView` as a SHEET, which is what the row's own
///   `NameDetailLink` already does - so that one is unchanged in behavior.
/// - "View First Found" hands the ayah to `AppNavigation.pendingQuran` and closes the overlay, the
///   cross-tab route a Sunnah reminder's notification already uses. The Quran tab opens it.
struct FocusNameDetails: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let name: NameOfAllah

    @State private var showsDetail = false

    var body: some View {
        // Centered under the centered hero and caption (Abu, 2026-09-25: "make other names and the
        // description look prettier and centered"): the old block was the LIST row's layout,
        // leading-aligned, which read as a different page pasted under the name.
        VStack(spacing: 14) {
            if !name.otherNames.isEmpty {
                VStack(spacing: 8) {
                    Text("ALSO CALLED")
                        .font(.caption2.weight(.bold))
                        .tracking(AppLanguage.letterSpacing(0.8))
                        .foregroundColor(settings.accentColor.color)
                        .keepsFocusOverlayOpen()

                    otherNames
                        .keepsFocusOverlayOpen()
                }
            }

            Text.islamText(name.desc, highlightAllah: settings.highlightAllahNamesIslam)
                .font(.callout)
                .foregroundColor(.primary.opacity(0.85))
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(settings.accentColor.color.opacity(0.08))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(settings.accentColor.color.opacity(0.18), lineWidth: 1)
                )
                .keepsFocusOverlayOpen()

            doors
        }
        .frame(maxWidth: .infinity)
        .sheet(isPresented: $showsDetail) {
            SheetNavigationContainer {
                NameDetailView(name: name, isSheet: true)
            }
            .smallMediumSheetPresentation()
        }
    }

    /// The other names as chips, wrapped and centered row by row.
    @ViewBuilder
    private var otherNames: some View {
        if #available(iOS 16.0, *) {
            CenteredChipFlow(spacing: 6) {
                ForEach(name.otherNames, id: \.self) { other in
                    Text(other)
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.primary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(settings.accentColor.color.opacity(0.12)))
                }
            }
        } else {
            Text(name.otherNames.joined(separator: " \u{00B7} "))
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// "More about this name" and "View First Found", side by side and the same width.
    @ViewBuilder
    private var doors: some View {
        let hasDetail = NamesDetailsStore.isBundled
        #if HAS_QURAN
        let firstFound: (surah: Int, ayah: Int)? = name.firstFoundSurah.flatMap { surah in
            name.firstFoundAyah.map { (surah, $0) }
        }
        #else
        let firstFound: (surah: Int, ayah: Int)? = nil
        #endif
        if hasDetail || firstFound != nil {
            // Both as tall as the taller, should one name take two lines.
            HStack(spacing: 10) {
                if hasDetail {
                    Button {
                        settings.hapticFeedback()
                        showsDetail = true
                    } label: {
                        detailLabel(String(localized: "More about this name"), systemImage: "text.book.closed")
                    }
                    .buttonStyle(.plain)
                }

                #if HAS_QURAN
                if let firstFound {
                    Button {
                        settings.hapticFeedback()
                        // Close the overlay FIRST: the tab switch happens under it, and a layer left up
                        // over the arriving surah would read as the app ignoring the tap.
                        FocusOverlayPresenter.shared.dismiss()
                        AppNavigation.shared.pendingQuran = .ayah(firstFound.surah, firstFound.ayah)
                    } label: {
                        detailLabel(String(localized: "View First Found"), systemImage: "book")
                    }
                    .buttonStyle(.plain)
                }
                #endif
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func detailLabel(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.caption.weight(.semibold))
            // Wraps rather than shrinking: shrunk one at a time, the two doors' names came out at two
            // sizes side by side (Abu, 2026-12-10: "it's chopped").
            Text(title)
                .font(.caption.weight(.semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .foregroundColor(settings.accentColor.color)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .contentShape(Capsule())
        .conditionalGlassEffect(useColor: 0.2)
    }
}

/// Chips of any width, wrapped onto as many rows as they need, each row centered: the name overlay's
/// "Also called" line, where the chips sit under a centered hero.
@available(iOS 16.0, *)
struct CenteredChipFlow: Layout {
    var spacing: CGFloat = 6

    private func rows(_ subviews: Subviews, width: CGFloat) -> [[(index: Int, size: CGSize)]] {
        var rows: [[(index: Int, size: CGSize)]] = [[]]
        var x: CGFloat = 0
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            if !rows[rows.count - 1].isEmpty, x + size.width > width {
                rows.append([])
                x = 0
            }
            rows[rows.count - 1].append((index, size))
            x += size.width + spacing
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rows = rows(subviews, width: width)
        let height = rows.map { $0.map(\.size.height).max() ?? 0 }.reduce(0, +)
            + spacing * CGFloat(max(0, rows.count - 1))
        let widest = rows.map { row in
            row.map(\.size.width).reduce(0, +) + spacing * CGFloat(max(0, row.count - 1))
        }.max() ?? 0
        return CGSize(width: width == .infinity ? widest : width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(subviews, width: bounds.width) {
            let rowWidth = row.map(\.size.width).reduce(0, +) + spacing * CGFloat(max(0, row.count - 1))
            let rowHeight = row.map(\.size.height).max() ?? 0
            var x = bounds.midX - rowWidth / 2
            for item in row {
                subviews[item.index].place(at: CGPoint(x: x, y: y + (rowHeight - item.size.height) / 2),
                                           proposal: ProposedViewSize(item.size))
                x += item.size.width + spacing
            }
            y += rowHeight + spacing
        }
    }
}

/// Sits at the top of the app's root `ZStack` - not a sheet, so it can cover the tab bar and animate as a
/// plain cross-fade instead of the system's slide-up.
struct FocusOverlayHost: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var presenter = FocusOverlayPresenter.shared

    @State private var showingActivityView = false
    /// The Name whose Share Name sheet is up (`FocusItem.shareName`). The sheet hangs on the overlay
    /// itself: the 99 Names screen's own host (`nameShareHost`) is not mounted when the overlay was
    /// opened from elsewhere (the Today screen's Name card).
    @State private var sharingName: NameOfAllah?
    /// The letter whose Share Letter sheet is up (`FocusItem.shareLetter`), hung here for the same reason.
    @State private var sharingLetter: LetterData?

    private var useQuranicFont: Bool {
        settings.useFontArabic && (presenter.item?.allowsQuranicFont ?? false)
    }

    /// Whether the hero glyph resolves to a bundled face, and so must opt out of the app-wide rounded design.
    private var usesCustomArabicFace: Bool {
        useQuranicFont && settings.quranUsesCustomArabicFace
    }

    var body: some View {
        if let item = presenter.item {
            ZStack {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    closeRow

                    Spacer(minLength: 0)

                    hero(item)

                    Spacer(minLength: 0)

                    caption(item)

                    // A Name's second half, when it has one. In its own scroller so a long
                    // description can never push the Copy/Share buttons off the screen.
                    if let name = item.nameDetail {
                        ScrollView {
                            FocusNameDetails(name: name)
                        }
                        .frame(maxHeight: 260)
                        .padding(.bottom, 16)
                    }

                    actions(item)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
            // A tap ANYWHERE that is not text, a picture or a button closes the overlay (Abu, 2026-10-23,
            // the 99 Names: "exit outside of a name ... by touching anywhere that doesn't have text"):
            // the glass around the hero, the gaps between the blocks, the blank room in the details
            // scroller. The scrim alone used to take the tap, and nearly all of a Name's screen is the
            // hero card and the scroller, so most "outside" taps did nothing. Text and the picture swallow
            // their own taps (`keepsFocusOverlayOpen`): a tap while reading, or the first of a double tap
            // on the image, must not close the page. Buttons win over this gesture on their own.
            .contentShape(Rectangle())
            .onTapGesture { presenter.dismiss() }
            .accessibilityAction(.escape) { presenter.dismiss() }
            .transition(.opacity)
            // The hero is already at the largest size the screen fits; letting Dynamic Type scale it again
            // just overflows and clips the glyph.
            .dynamicTypeSize(.large)
            .sheet(isPresented: $showingActivityView) {
                ActivityView(activityItems: shareItems(item))
            }
            .sheet(item: $sharingName) { name in
                NameShareSheet(name: name)
            }
            .sheet(item: $sharingLetter) { letter in
                LetterShareSheet(letter: letter)
                    .smallMediumSheetPresentation(startLarge: true)
            }
        }
    }

    private var closeRow: some View {
        HStack {
            Spacer()

            Button {
                settings.hapticFeedback()
                presenter.dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(settings.accentColor.color)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
                    .conditionalGlassEffect(circle: true)
            }
        }
        .padding(.top, 12)
    }

    @ViewBuilder
    private func hero(_ item: FocusItem) -> some View {
        if let imageName = item.imageName {
            ZoomableImage(imageName: imageName, marks: item.imageMarks)
        } else {
            textHero(item)
        }
    }

    @ViewBuilder
    private func textHero(_ item: FocusItem) -> some View {
        VStack(spacing: 20) {
            Text(item.arabic)
                .font(useQuranicFont ? Font.arabic(settings.fontArabic, size: 130) : .system(size: 110))
                .arabicFontDesign(custom: usesCustomArabicFace)
                .foregroundStyle(settings.accentColor.color)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.15)
                .lineLimit(3)
                .textSelection(.enabled)
                .keepsFocusOverlayOpen()

            if let secondaryArabic = item.secondaryArabic {
                Text(secondaryArabic)
                    .font(useQuranicFont ? Font.arabic(settings.fontArabic, size: 34) : .system(size: 30))
                    .arabicFontDesign(custom: usesCustomArabicFace)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .keepsFocusOverlayOpen()
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 16)
        .conditionalGlassEffect(rectangle: true, useColor: 0.12)
    }

    @ViewBuilder
    private func caption(_ item: FocusItem) -> some View {
        VStack(spacing: 6) {
            Text(item.title)
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)

            if let subtitle = item.subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            if let footnote = item.footnote {
                Text(footnote)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
            }
        }
        .keepsFocusOverlayOpen()
        .padding(.top, 24)
        .padding(.bottom, 20)
    }

    private func actions(_ item: FocusItem) -> some View {
        HStack(spacing: 12) {
            Button {
                settings.hapticFeedback()
                // An image copies as an image; everything else copies its Arabic.
                if let image = item.shareImage {
                    AppClipboard.copy(image)
                } else {
                    AppClipboard.copy(item.arabic)
                }
            } label: {
                Label("Copy", systemImage: "doc.on.doc")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .conditionalGlassEffect()
            }

            Button {
                settings.hapticFeedback()
                if let name = item.shareName {
                    sharingName = name
                } else if let letter = item.shareLetter {
                    sharingLetter = letter
                } else {
                    showingActivityView = true
                }
            } label: {
                Label(item.shareLabel, systemImage: "square.and.arrow.up")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .conditionalGlassEffect(useColor: 0.25)
            }

            // A link that opens this surah, book or Name in the app (AppLink.swift): the glyph alone,
            // so the two worded buttons keep their width.
            if let link = item.link {
                Button {
                    AppLinkShare.share(link, title: item.linkTitle ?? item.title)
                } label: {
                    Image(systemName: "link")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 48)
                        .frame(minHeight: 44, maxHeight: .infinity)
                        .contentShape(Rectangle())
                        .conditionalGlassEffect()
                }
                .accessibilityLabel("Share Link")
            }
        }
        // One height for the row, whichever label wraps.
        .fixedSize(horizontal: false, vertical: true)
        .buttonStyle(.plain)
        .foregroundStyle(settings.accentColor.color)
    }

    /// What the share sheet sends: the image itself for an image item, the text otherwise.
    private func shareItems(_ item: FocusItem) -> [Any] {
        if let image = item.shareImage {
            return [image]
        }
        return [item.shareText]
    }
}

private extension View {
    /// Text and pictures inside the focus overlay keep it open: a tap on them is a tap on the CONTENT
    /// (reading, a selection about to start, a picture's double-tap zoom), not a request to leave. The
    /// empty gesture claims the tap before the overlay's own tap-to-close (`FocusOverlayHost`) sees it.
    func keepsFocusOverlayOpen() -> some View {
        onTapGesture {}
    }
}

// MARK: - Close on a tap outside

/// Every full-screen picture in the app closes on a tap on its background as well as on its X (Abu,
/// 2026-12-19: "for earth moon qibla even 99 names big screen ... if i click anywhere on the background it
/// collapses, annoying have to go to the top right"). The focus overlay above does it in its own way,
/// since it is a layer and not a cover. A globe closes itself through its own recognizer, which knows
/// where the globe ends (`MoonGlobeController`, `EarthGlobeController`).
extension View {
    /// On the whole page of a full-screen cover: a tap that nothing on it claims closes it, and so does
    /// VoiceOver's escape.
    func closesOnBackgroundTap(_ close: @escaping () -> Void) -> some View {
        contentShape(Rectangle())
            .onTapGesture(perform: close)
            .accessibilityAction(.escape, close)
    }

    /// On what such a page shows (a panel of words, the dial): a tap there is a tap on the content. The
    /// buttons and sliders in it still get theirs first.
    func isNotBackground<S: Shape>(_ shape: S) -> some View {
        contentShape(shape)
            .onTapGesture {}
    }
}

// MARK: - Pinch to zoom a row

/// The pinch that zooms ONE reader row in place (Abu, 2026-11-01: "allow me to zoom in for specific ayahs
/// ... Quran list and Hadith list", then "don't want it to open a sheet"): `scale` is the row's font
/// scale, 1 = the reader's own size, and it follows the fingers while they are down; `base` remembers
/// where this pinch began so a second pinch continues from the current size. A FONT scale, never a
/// `scaleEffect`, so the text re-wraps at every step instead of growing off the edge. Pinching back in
/// stops at 1: the reader's size is the floor, as the fitted page is for the page reader's zoom. Steps
/// of 0.05 so a pinch re-lays the row a dozen times, not a hundred. The scale is the row's own `@State`:
/// it lasts while the reader is open and is gone the next time, like the page's zoom.
struct RowZoomPinch: Gesture {
    @Binding var scale: CGFloat
    @Binding var base: CGFloat?
    var range: ClosedRange<CGFloat> = 1...3

    var body: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                let start = base ?? scale
                base = start
                let next = min(max(start * value, range.lowerBound), range.upperBound)
                let stepped = (next * 20).rounded() / 20
                if stepped != scale { scale = stepped }
            }
            .onEnded { _ in base = nil }
    }
}

// MARK: - Zoomable image

/// The image hero: pinch to zoom, drag to pan, double-tap to toggle between fit and 2.5×. Scale is clamped so
/// the image can't be shrunk away or blown up past legibility, and it springs back to fit when zoomed out.
struct ZoomableImage: View {
    let imageName: String
    var marks: [CGRect] = []

    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    private let minScale: CGFloat = 1
    private let maxScale: CGFloat = 5

    var body: some View {
        Image(imageName)
            .resizable()
            .scaledToFit()
            .overlay(ImageMarksOverlay(marks: marks))
            .scaleEffect(scale)
            .offset(offset)
            .gesture(
                // Panning only makes sense once you're zoomed in; at fit scale the drag would just slide the
                // image around inside empty space.
                DragGesture()
                    .onChanged { value in
                        guard scale > 1 else { return }
                        offset = CGSize(
                            width: lastOffset.width + value.translation.width,
                            height: lastOffset.height + value.translation.height
                        )
                    }
                    .onEnded { _ in lastOffset = offset }
            )
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { value in
                        scale = min(max(lastScale * value, minScale), maxScale)
                    }
                    .onEnded { _ in
                        lastScale = scale
                        if scale <= 1 { resetZoom() }
                    }
            )
            .onTapGesture(count: 2) {
                withAnimation(.easeInOut(duration: 0.2)) {
                    if scale > 1 {
                        resetZoom()
                    } else {
                        scale = 2.5
                        lastScale = 2.5
                    }
                }
            }
            // After the double tap, so a pair of taps still zooms: a lone tap on the picture does
            // nothing, instead of reaching the overlay's tap-to-close behind it.
            .keepsFocusOverlayOpen()
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .frame(maxWidth: .infinity)
    }

    private func resetZoom() {
        scale = 1
        lastScale = 1
        offset = .zero
        lastOffset = .zero
    }
}

// MARK: - Image marks

/// Picks parts of an image out: everything else under a dark veil, each part ringed in teal edged in
/// black (the Makhaarij picture's own label colour). `marks` are fractions of the image (0 to 1 on
/// each axis), so one set fits the image inline, full screen, and at its own pixel size for sharing.
struct ImageMarksOverlay: View {
    let marks: [CGRect]
    var tint = Color(red: 0.29, green: 0.94, blue: 0.80)

    var body: some View {
        Canvas { context, size in
            guard !marks.isEmpty, size.width > 0 else { return }
            // Padding and line widths follow the drawn width, so a mark reads the same at every size.
            let pad = max(2.5, size.width * 0.008)
            let line = max(1, size.width * 0.003)
            let shapes = marks.map { mark -> Path in
                let rect = CGRect(x: mark.minX * size.width, y: mark.minY * size.height,
                                  width: mark.width * size.width, height: mark.height * size.height)
                    .insetBy(dx: -pad, dy: -pad)
                return Path(roundedRect: rect, cornerRadius: min(rect.width, rect.height) * 0.3, style: .continuous)
            }
            // The veil, with the marks cut out of it. Cleared rather than even-odd filled, so two marks
            // that overlap stay open where they meet.
            context.drawLayer { veil in
                veil.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(0.45)))
                veil.blendMode = .clear
                for shape in shapes { veil.fill(shape, with: .color(.black)) }
            }
            for shape in shapes {
                context.stroke(shape, with: .color(.black), lineWidth: line * 2.6)
                context.stroke(shape, with: .color(tint), lineWidth: line * 1.4)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Sharing

/// Wraps `UIActivityViewController` for use from a `.sheet`.
struct ActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]
    var applicationActivities: [UIActivity]? = nil
    /// Called when the activity sheet finishes; `completed` is false when the user cancelled. Lets a caller
    /// (e.g. the Share Ayah sheet) dismiss itself only after a REAL share, not on cancel.
    var onComplete: ((_ completed: Bool) -> Void)? = nil

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems: activityItems, applicationActivities: applicationActivities)
        vc.modalPresentationStyle = .formSheet
        // Always installed: a share that went through is a small win for the review prompt
        // (AppReview.swift), whichever screen it was shared from. A cancelled one is nothing.
        let onComplete = onComplete
        vc.completionWithItemsHandler = { _, completed, _, _ in
            if completed {
                AppReviewManager.shared.bank(.small)
                UsageLog.count(.shared)
            }
            onComplete?(completed)
        }
        return vc
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// Shares from a context-menu button. A `.sheet` can't be used there - the menu's host row is gone by the
/// time the action runs - so present the activity controller on the topmost view controller instead.
@MainActor
func presentSystemShareSheet(items: [Any]) {
    guard let top = topmostViewController() else { return }

    let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
    // iPad requires an anchor or the popover asserts on presentation.
    controller.popoverPresentationController?.sourceView = top.view
    controller.popoverPresentationController?.sourceRect = CGRect(
        x: top.view.bounds.midX, y: top.view.bounds.midY, width: 0, height: 0
    )
    controller.popoverPresentationController?.permittedArrowDirections = []
    // The same small win for the review prompt as a share from `ActivityView` above.
    controller.completionWithItemsHandler = { _, completed, _, _ in
        if completed {
            AppReviewManager.shared.bank(.small)
            UsageLog.count(.shared)
        }
    }
    top.present(controller, animated: true)
}

// MARK: - Focus items for each kind of content
//
// Only the kinds this file can build on its own. Content types that live outside Helpers - a Quran `Surah`,
// say - declare their own `FocusItem` factory next to the model, so this file drops into an app that has no
// Quran (Al-Adhan) without dragging the Quran folder along.

extension FocusItem {
    static func letter(_ data: LetterData) -> FocusItem {
        FocusItem(
            id: "letter-\(data.id)",
            arabic: data.letter,
            title: data.transliteration,
            subtitle: data.name,
            footnote: data.weightRule?.localizedDisplay,
            // `forms` is [final, medial, initial]; reversed so this RTL-rendered text puts the initial form on the right.
            secondaryArabic: data.writtenForms.reversed().joined(separator: "   "),
            shareLabel: String(localized: "Share Letter"),
            // Always share as "English - Arabic", e.g. "Baa - ب".
            shareText: "\(data.transliteration) - \(data.letter)",
            allowsQuranicFont: !data.isNonArabicScriptLetter
        )
        .sharingLetter(data)
        .linked(to: .letter(data.id), title: data.shareTitle)
    }

    /// Any asset image, blown up full screen and zoomable, with `marks` picked out on it.
    static func image(_ assetName: String, title: String, subtitle: String? = nil, marks: [CGRect] = []) -> FocusItem {
        // The marks are part of the identity: the same picture with another letter picked out is
        // another item, so the overlay swaps rather than keeping the first one's marks.
        let markKey = marks.map { String(format: "%.4f,%.4f,%.4f,%.4f", $0.minX, $0.minY, $0.width, $0.height) }.joined(separator: ";")
        return FocusItem(
            id: marks.isEmpty ? "image-\(assetName)" : "image-\(assetName)-\(markKey)",
            arabic: "",
            title: title,
            subtitle: subtitle,
            shareLabel: String(localized: "Share Image"),
            shareText: title,
            imageName: assetName,
            imageMarks: marks
        )
    }

    /// An Arabic numeral, so the numbers open full screen like the letters do.
    static func number(_ data: (number: String, name: String, transliteration: String, englishNumber: String)) -> FocusItem {
        FocusItem(
            id: "number-\(data.englishNumber)",
            arabic: data.number,
            title: data.transliteration,
            subtitle: data.name,
            footnote: String(localized: "Number \(data.englishNumber)"),
            secondaryArabic: data.englishNumber,
            shareLabel: String(localized: "Share Number"),
            shareText: "\(data.transliteration) - \(data.number)",
            // The Hafs face draws Arabic-Indic digits as ayah medallions (a dot in a ring), so a
            // numeral is always set in the system face.
            allowsQuranicFont: false
        )
    }

    /// `withDetails` adds the name's second half (Other Names, the description, and the two doors);
    /// see `FocusNameDetails`. A TAP passes true, in the grid and (since 2026-09-25) the list
    /// alike: it is the one way to that content in both. The context menu's "View Fullscreen"
    /// passes false, the name alone at full size.
    static func name(_ name: NameOfAllah, withDetails: Bool = false) -> FocusItem {
        FocusItem(
            id: "name-\(name.number)",
            arabic: name.displayArabicName,
            title: name.transliteration,
            subtitle: name.meaning,
            footnote: String(localized: "First found: \(name.firstFoundShort)"),
            secondaryArabic: name.numberArabic,
            shareLabel: String(localized: "Share Name"),
            // Always share as "English - Arabic", e.g. "Ar-Rahman - الرحمن".
            shareText: "\(name.transliteration) - \(name.name.removeDiacriticsFromLastLetter())",
            nameDetail: withDetails ? name : nil
        )
        .sharingName(name)
        .linked(to: .name(name.number), title: name.transliteration)
    }
}

#endif

// MARK: - Presenting

// Outside the `#if os(iOS)` above: the screens that carry these images (Tajweed, Pillars) build for the watch
// too, so the modifier has to EXIST there or every call site fails to compile. There's no focus overlay on
// watchOS - no room for one - so it's a no-op there rather than a per-call-site `#if`.
extension View {
    /// Makes an inline image open full screen (zoomable, shareable) on tap. Attach it to the `Image` itself:
    ///
    ///     Image("Makharij1").resizable().scaledToFit().focusableImage("Makharij1", title: "Makharij")
    ///
    /// The whole image is the hit target, so it's easy to hit - the diagrams in Pillars and Tajweed are far too
    /// small to read inline, and this is the way out of that.
    @ViewBuilder
    func focusableImage(_ assetName: String, title: String, subtitle: String? = nil, marks: [CGRect] = []) -> some View {
        #if os(iOS)
        contentShape(Rectangle())
            .onTapGesture {
                Settings.shared.hapticFeedback()
                FocusOverlayPresenter.shared.present(.image(assetName, title: title, subtitle: subtitle, marks: marks))
            }
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("\(title). Open full screen")
        #else
        self
        #endif
    }
}
