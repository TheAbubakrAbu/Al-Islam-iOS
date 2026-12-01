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
    let link: AppLink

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

            Text(verbatim: link.url.absoluteString)
                .font(.footnote.monospaced())
                .foregroundColor(.primary.opacity(0.72))
                .multilineTextAlignment(.center)
                .textSelection(.enabled)
                .environment(\.layoutDirection, .leftToRight)

            Text("Opens this in \(AppIdentifiers.displayName). Without the app, it opens the App Store.")
                .font(.caption)
                .foregroundColor(.primary.opacity(0.55))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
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
            UIPasteboard.general.string = text
        } label: { Label("Copy Text", systemImage: "doc.on.doc") }

        if let image {
            Button {
                Settings.shared.hapticFeedback()
                UIPasteboard.general.image = image
            } label: { Label("Copy Image", systemImage: "doc.on.doc.fill") }
        }
    }
}

enum ShareAyahRender {
    /// The widest layout measure a share image is drawn at. iPhones are all narrower than this, so
    /// they render at their real screen width as always; iPad/Mac (where `UIScreen.main` reports the
    /// full 800-1400pt display regardless of the window) clamp down to a phone-proportioned card.
    static let maxImageWidth: CGFloat = 440
}

/// The name of Allah in red on a share card and its text preview: "Allah" in English, and every Arabic
/// spelling `HighlightedSnippet` counts as the name, so a card paints exactly what the reader paints.
enum ShareAllahInk {
    static func nsRanges(in source: String) -> [NSRange] {
        var ranges: [NSRange] = []

        var englishStart = source.startIndex
        while englishStart < source.endIndex,
              let match = source.range(
                of: "Allah",
                options: [.caseInsensitive, .diacriticInsensitive],
                range: englishStart..<source.endIndex
              ) {
            ranges.append(NSRange(match, in: source))
            englishStart = match.upperBound
        }

        for range in HighlightedSnippet.arabicAllahRanges(in: source) {
            ranges.append(NSRange(range, in: source))
        }

        return ranges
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
