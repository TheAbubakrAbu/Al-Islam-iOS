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
    /// Whether the details under the caption carry the footnote: a Name's first ayah is named in its
    /// View First Found door.
    var footnoteInDetails: Bool {
        #if HAS_QURAN
        nameDetail?.firstFoundSurah != nil && nameDetail?.firstFoundAyah != nil
        #else
        false
        #endif
    }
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
    /// What Copy sends where the hero is drawn in the mushaf's spelling: the ordinary one (2026-12-26).
    var copiedArabic: String? = nil

    func copying(_ arabic: String) -> FocusItem {
        var copy = self
        copy.copiedArabic = arabic
        return copy
    }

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
        //
        // The mix since 2026-12-21 (Abu: "mix of 99 names before and after"): the Name keeps its card and
        // the words under it stand on the screen. The two doors are rows of one card, not two more pills:
        // with the other names as chips and Copy and Share under them, pills made three rows of the same
        // shape, and only one of the three acts on the Name.
        VStack(spacing: 18) {
            Text.islamText(name.desc, highlightAllah: settings.highlightAllahNamesIslam)
                .font(.body)
                .foregroundColor(.primary.opacity(0.9))
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity)
                .keepsFocusOverlayOpen()

            if !name.otherNames.isEmpty {
                VStack(spacing: 8) {
                    Text("ALSO CALLED")
                        .font(.caption.weight(.semibold))
                        .tracking(AppLanguage.letterSpacing(0.6))
                        .foregroundStyle(.secondary)
                        .keepsFocusOverlayOpen()

                    otherNames
                        .keepsFocusOverlayOpen()
                }
            }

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
                        .font(.subheadline)
                        .foregroundColor(.primary.opacity(0.9))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(ChipShape(.subheadline).fill(Color.primary.opacity(0.08)))
                }
            }
        } else {
            Text(name.otherNames.joined(separator: " \u{00B7} "))
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// "More about this name" and "View First Found", the rows of one card.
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
            VStack(spacing: 0) {
                if hasDetail {
                    Button {
                        settings.hapticFeedback()
                        showsDetail = true
                    } label: {
                        doorRow(String(localized: "More about this name"), systemImage: "text.book.closed")
                    }
                    .buttonStyle(.plain)
                }

                #if HAS_QURAN
                if let firstFound {
                    if hasDetail {
                        Divider().padding(.leading, 46)
                    }
                    Button {
                        settings.hapticFeedback()
                        // Close the overlay FIRST: the tab switch happens under it, and a layer left up
                        // over the arriving surah would read as the app ignoring the tap.
                        FocusOverlayPresenter.shared.dismiss()
                        AppNavigation.shared.openHafsAyah(firstFound.surah, firstFound.ayah)
                    } label: {
                        // The row carries the ayah, so the caption above does not repeat it.
                        doorRow(String(localized: "View First Found"),
                                value: "\(firstFound.surah):\(firstFound.ayah)", systemImage: "book")
                    }
                    .buttonStyle(.plain)
                }
                #endif
            }
            .background(Self.doorCard.fill(Color.primary.opacity(0.06)))
            .overlay(Self.doorCard.strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
            .clipShape(Self.doorCard)
        }
    }

    private static let doorCard = RoundedRectangle(cornerRadius: 18, style: .continuous)

    /// A door as a settings row draws one: its symbol in the accent, its name, its value in gray, and the
    /// chevron that says it leads somewhere.
    private func doorRow(_ title: String, value: String? = nil, systemImage: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(settings.accentColor.color)
                .frame(width: 22)
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            if let value {
                Text(value)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 44)
        .contentShape(Rectangle())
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
            var size = subviews[index].sizeThatFits(.unspecified)
            // A chip wider than the whole row wraps inside it instead of running past both edges.
            if size.width > width { size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil)) }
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
                // The page behind shows as a wash of its colors and no more. Under the thinnest material
                // alone its rows came through as grey and green patches behind the words (Abu,
                // 2026-12-21: "it still look sugly").
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .overlay(Color(.systemBackground).opacity(0.45))
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    closeRow

                    if item.imageName != nil {
                        Spacer(minLength: 0)
                        hero(item)
                        Spacer(minLength: 0)
                        caption(item)
                            .padding(.top, 16)
                            .padding(.bottom, 20)
                    } else {
                        middle(item)
                    }

                    // Its own air: a column that scrolls ends right on top of it.
                    actions(item)
                        .padding(.top, 10)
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
            // A layer over the tabs, not a cover (2026-12-26): VoiceOver went on reading the page behind it.
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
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

    /// The card, and what a Name says under it: in the middle of the screen where it fits, scrolling
    /// under the close button where it does not (a long description, a small phone, a phone on its side),
    /// so nothing here can push Copy and Share off the screen.
    @ViewBuilder
    private func middle(_ item: FocusItem) -> some View {
        let column = VStack(spacing: 20) {
            card(item)
            if let name = item.nameDetail {
                FocusNameDetails(name: name)
            }
        }
        .padding(.vertical, 12)

        if #available(iOS 16.0, *) {
            ViewThatFits(in: .vertical) {
                column.frame(maxHeight: .infinity)
                ScrollView(showsIndicators: false) { column }
            }
            .frame(maxHeight: .infinity)
        } else {
            ScrollView(showsIndicators: false) { column }
        }
    }

    @ViewBuilder
    private func hero(_ item: FocusItem) -> some View {
        if let imageName = item.imageName {
            ZoomableImage(imageName: imageName, marks: item.imageMarks)
        }
    }

    /// The Arabic and the words that name it, on one card lit from the top as the word card's is. Until
    /// 2026-12-20 the card held the Arabic alone and the words stood under it; for a day after that there
    /// was no card and the Arabic floated. Together they read as one thing (Abu, 2026-12-21: "mix of 99
    /// names before and after").
    private func card(_ item: FocusItem) -> some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        let accent = settings.accentColor.color
        return VStack(spacing: 0) {
            arabic(item.arabic)
                .arabicFontDesign(custom: usesCustomArabicFace)
                .foregroundStyle(accent)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity)

            caption(item)
                .padding(.top, 6)
        }
        .padding(.horizontal, 16)
        .padding(.top, 20)
        .padding(.bottom, 22)
        .background(shape.fill(LinearGradient(colors: [accent.opacity(0.20), accent.opacity(0.06)],
                                              startPoint: .top, endPoint: .bottom)))
        .overlay(shape.strokeBorder(accent.opacity(0.24), lineWidth: 1))
        .contentShape(shape)
        .keepsFocusOverlayOpen()
    }

    /// The Arabic on one line, as large as the card is wide: a Name of three words (ذُو الجَلَالِ وَالإِكرَام)
    /// at the one size every Name had took three lines and pushed its own meaning off the screen. Only what
    /// one line cannot hold at a readable size (a book's whole title) runs on to a second.
    @ViewBuilder
    private func arabic(_ text: String) -> some View {
        // A Name of several words breaks after each one, for its tile in the grid (`displayArabicName`).
        let line = text.replacingOccurrences(of: "\n", with: " ")
        if #available(iOS 16.0, *) {
            ViewThatFits(in: .horizontal) {
                arabicLine(line, size: 124)
                arabicLine(line, size: 108)
                arabicLine(line, size: 94)
                arabicLine(line, size: 82)
                arabicLine(line, size: 71)
                arabicLine(line, size: 62)
                arabicLine(line, size: 54)
                arabicLine(line, size: 46)
                arabicLines(text)
            }
        } else {
            arabicLines(text)
        }
    }

    private func arabicFont(_ size: CGFloat) -> Font {
        useQuranicFont ? Font.arabic(settings.fontArabic, size: size) : .system(size: (size * 0.89).rounded())
    }

    private func arabicLine(_ text: String, size: CGFloat) -> some View {
        Text(text)
            .font(arabicFont(size))
            .lineLimit(1)
            .fixedSize()
            // A Quran face keeps about a third of its line over and under a word, for the stacked marks:
            // without part of it the card is as much air as Name.
            .padding(.vertical, useQuranicFont ? -(size * 0.2).rounded() : 0)
    }

    private func arabicLines(_ text: String) -> some View {
        Text(text)
            .font(arabicFont(54))
            .multilineTextAlignment(.center)
            .minimumScaleFactor(0.4)
            .lineLimit(3)
    }

    @ViewBuilder
    private func caption(_ item: FocusItem) -> some View {
        VStack(spacing: 4) {
            if let secondaryArabic = item.secondaryArabic {
                Text(secondaryArabic)
                    .font(useQuranicFont ? Font.arabic(settings.fontArabic, size: 32) : .system(size: 30))
                    .arabicFontDesign(custom: usesCustomArabicFace)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .padding(.bottom, 2)
            }

            Text(item.title)
                .font(.title2.weight(.bold))
                .multilineTextAlignment(.center)

            if let subtitle = item.subtitle {
                Text(subtitle)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            // A Name with its details names its first ayah in the View First Found door instead.
            if let footnote = item.footnote, !item.footnoteInDetails {
                Text(footnote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .keepsFocusOverlayOpen()
    }

    private func actions(_ item: FocusItem) -> some View {
        HStack(spacing: 12) {
            Button {
                settings.hapticFeedback()
                // An image copies as an image; everything else copies its Arabic.
                if let image = item.shareImage {
                    AppClipboard.copy(image)
                } else {
                    AppClipboard.copy(item.copiedArabic ?? item.arabic)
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
            // A right-to-left layout mirrors the offset and not the finger: in Arabic a zoomed picture slid
            // left as it was dragged right (2026-12-25). A picture has no reading direction of its own.
            .environment(\.layoutDirection, .leftToRight)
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
        let vc = UIActivityViewController(activityItems: shownItems(activityItems), applicationActivities: applicationActivities)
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

/// What is shared, with its texts as the reader has the transliteration marks and as any other app can draw them.
private func shownItems(_ items: [Any]) -> [Any] {
    items.map { ($0 as? String)?.sentText ?? $0 }
}

/// Shares from a context-menu button. A `.sheet` can't be used there - the menu's host row is gone by the
/// time the action runs - so present the activity controller on the topmost view controller instead.
@MainActor
func presentSystemShareSheet(items: [Any]) {
    guard let top = topmostViewController() else { return }

    let controller = UIActivityViewController(activityItems: shownItems(items), applicationActivities: nil)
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
    /// alike: it is the one way to that content in both. The context menu's "Full Screen"
    /// passes false, the name alone at full size.
    static func name(_ name: NameOfAllah, withDetails: Bool = false) -> FocusItem {
        FocusItem(
            id: "name-\(name.number)",
            arabic: name.displayArabicName.shownTashkeel,
            title: name.transliteration,
            subtitle: name.meaning,
            footnote: String(localized: "First found: \(name.firstFoundShort)"),
            secondaryArabic: name.numberArabic,
            shareLabel: String(localized: "Share Name"),
            // Always share as "English - Arabic", e.g. "Ar-Rahman - الرحمن".
            shareText: "\(name.transliteration) - \(name.name.removeDiacriticsFromLastLetter().sentTashkeel)",
            nameDetail: withDetails ? name : nil
        )
        .sharingName(name)
        .copying(name.displayArabicName.sentTashkeel)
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
