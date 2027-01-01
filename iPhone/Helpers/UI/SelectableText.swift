import SwiftUI

#if os(iOS)
import UIKit

// MARK: - Selectable prose

/// Read-only, drag-selectable text - the Apple News behaviour, where any run of a passage can be
/// highlighted and copied rather than the whole block or nothing.
///
/// **Why this exists rather than `Text(...).textSelection(.enabled)`.** Inside a `List` row, that
/// modifier loses the press-and-drag to the list's own scroll gesture, so the best you ever get is a
/// long-press "Copy" of the entire block. Almost every prose surface in this app - the Islam tab's
/// articles, the hadith collection notes, the credits - is a `List`, so the modifier alone would have
/// given a copy button dressed up as selection. `isEditable = false` with `isSelectable = true` gives
/// the real thing: drag to highlight any part, copy it, and never alter a word.
///
/// It is deliberately NOT the default everywhere. A `UITextView` per row is heavier than a `Text` and
/// answers accessibility differently, so it belongs on the passages a reader would actually quote -
/// article bodies, biographies, explanations - while short labels, values, and row titles stay `Text`.
/// The lighter `.textSelection(.enabled)` covers the rest via `selectableArticleList()`.
struct SelectableTextView: UIViewRepresentable {
    /// The fully-styled string to draw. Callers with plain text use the convenience initializer below;
    /// callers with markdown or search highlighting hand over an already-built attributed string.
    let attributed: NSAttributedString

    /// A range to bring on screen whenever it changes - find-in-page. The text view doesn't scroll
    /// itself (it sizes to its content and the surrounding scroll view does the scrolling), so this
    /// scrolls the ENCLOSING scroll view instead. See `scroll(_:to:)`.
    var scrollTarget: NSRange? = nil

    /// Where a tap on a `.link` run goes. Nil leaves UIKit's default (open the URL with the system),
    /// which is right for a web link and useless for the app's own schemes: the Miracles prose links
    /// to other articles through `alislam-miracle://`, which only the page's `openURL` handler knows.
    /// With a handler the string's own colour and underline draw the link (`linkTextAttributes` is
    /// cleared), the way the `Text` it replaced drew them.
    var onLink: ((URL) -> Void)? = nil
    /// The menu a long press on a link run shows (iOS 17+), in place of the system's preview of the
    /// address: an article's citations offer Open, Share Link and Copy Link. Nil keeps the default.
    var linkMenu: ((URL) -> UIMenu?)? = nil

    /// The text quotes Arabic in a paragraph of even lines (`InlineArabicLines`): it is laid out with
    /// TextKit 1, whose layout delegate can set each line's height and baseline (TextKit 2 has no such
    /// hook), and only then, so every other text keeps the system's default text system.
    let evenArabicLines: Bool

    init(attributed: NSAttributedString, scrollTarget: NSRange? = nil, onLink: ((URL) -> Void)? = nil,
         linkMenu: ((URL) -> UIMenu?)? = nil) {
        // What a reader selects here is copied by the system, not by the app: the open tanweens every app knows.
        self.attributed = QuranSigns.standard(attributed, asRead: Settings.shared.quranUsesSystemArabicFont)
        self.scrollTarget = scrollTarget
        self.onLink = onLink
        self.linkMenu = linkMenu
        self.evenArabicLines = attributed.hasInlineArabicLines
    }

    init(
        text: String,
        font: UIFont,
        color: UIColor = .label,
        isArabic: Bool = false,
        lineSpacing: CGFloat = 2,
        alignment: NSTextAlignment? = nil
    ) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment ?? (isArabic ? .right : .natural)
        paragraph.baseWritingDirection = isArabic ? .rightToLeft : .natural
        paragraph.lineSpacing = lineSpacing

        self.attributed = NSAttributedString(string: text.shownMarks, attributes: [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraph,
        ])
        self.evenArabicLines = false
    }

    /// A non-scrolling text view whose intrinsic height always reflects the CURRENT width's layout.
    /// The stock view measures once before SwiftUI hands the row its real width (zero width = one
    /// endless line), and never re-reports - so every block stood one line tall, clipping the text
    /// and stopping any selection at that single visible line. Re-measure whenever the width moves.
    final class SelfSizingTextView: UITextView {
        private var lastMeasuredWidth: CGFloat = 0
        /// The height its text came to at each width asked about. A list asks several times for every row it brings
        /// in, and each answer laid the whole text out again.
        private var heights: [CGFloat: CGFloat] = [:]
        /// The TextKit 1 stack's text storage: a text view built on its own container does not keep it.
        private var ownedStorage: NSTextStorage?

        /// A TextKit 1 text view whose lines `EvenArabicLinesLayout` sets (`InlineArabicLines`), in a container
        /// with no height limit (`UnboundedTextContainer`).
        static func evenLines(delegate: NSLayoutManagerDelegate) -> SelfSizingTextView {
            let storage = NSTextStorage()
            let manager = NSLayoutManager()
            manager.delegate = delegate
            storage.addLayoutManager(manager)
            let container = UnboundedTextContainer(size: CGSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
            container.widthTracksTextView = true
            manager.addTextContainer(container)
            let textView = SelfSizingTextView(frame: .zero, textContainer: container)
            textView.ownedStorage = storage
            return textView
        }

        override var intrinsicContentSize: CGSize {
            let measureWidth = bounds.width > 0 ? bounds.width : UIView.layoutFittingExpandedSize.width
            return CGSize(width: UIView.noIntrinsicMetric, height: height(at: measureWidth))
        }

        func height(at width: CGFloat) -> CGFloat {
            if let height = heights[width] { return height }
            let height = ceil(sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height)
            heights[width] = height
            return height
        }

        func textChanged() {
            heights = [:]
            invalidateIntrinsicContentSize()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            if abs(bounds.width - lastMeasuredWidth) > 0.5 {
                lastMeasuredWidth = bounds.width
                invalidateIntrinsicContentSize()
            }
        }
    }

    func makeUIView(context: Context) -> UITextView {
        let textView: SelfSizingTextView
        if evenArabicLines {
            textView = SelfSizingTextView.evenLines(delegate: EvenArabicLinesLayout.shared)
        } else {
            textView = SelfSizingTextView()
        }
        textView.isEditable = false
        textView.isSelectable = true
        textView.isScrollEnabled = false          // let it size itself; the List scrolls
        textView.backgroundColor = .clear
        textView.textContainerInset = .zero
        textView.textContainer.lineFragmentPadding = 0
        textView.adjustsFontForContentSizeCategory = false
        // Without this the text view reports a huge intrinsic width and the row stops wrapping.
        textView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        textView.setContentHuggingPriority(.required, for: .vertical)
        if onLink != nil {
            textView.delegate = context.coordinator
            textView.linkTextAttributes = [:]
        }
        return textView
    }

    func updateUIView(_ textView: UITextView, context: Context) {
        // Guarded: assigning `attributedText` forces a full text re-layout, and SwiftUI calls this on
        // every render of the enclosing view. Find-in-page on a long tafsir re-renders every block on
        // each keystroke, so re-laying out the blocks whose text didn't actually change was the
        // difference between a smooth search field and a stuttering one.
        let storage = textView.textStorage
        if !attributed.isEqual(to: storage) {
            // A text that only GREW (an answer being written): the new words are appended, so TextKit lays out the last paragraph and not the whole text again,
            // and a selection the reader has begun stays where it is.
            let had = storage.length
            if had > 0, attributed.length > had,
               attributed.attributedSubstring(from: NSRange(location: 0, length: had)).isEqual(to: storage) {
                storage.append(attributed.attributedSubstring(from: NSRange(location: had, length: attributed.length - had)))
            } else {
                textView.attributedText = attributed
            }
            // New text = new height at the same width.
            (textView as? SelfSizingTextView)?.textChanged()
        }

        // Nil: the match stands in the page's other text (a tafsir's footnotes). Coming back to the same place
        // after that is a new request (2026-12-28: the arrows went back to a match and the page stayed put).
        guard let scrollTarget else { context.coordinator.lastScrollTarget = nil; return }
        guard scrollTarget != context.coordinator.lastScrollTarget else { return }
        context.coordinator.lastScrollTarget = scrollTarget
        // Deferred a runloop: when the text changed just above, the new glyph positions aren't laid
        // out yet and the rect would be measured against the old layout.
        DispatchQueue.main.async { Self.scroll(textView, to: scrollTarget) }
    }

    func makeCoordinator() -> Coordinator { Coordinator(onLink: onLink, linkMenu: linkMenu) }

    final class Coordinator: NSObject, UITextViewDelegate {
        var lastScrollTarget: NSRange?
        let onLink: ((URL) -> Void)?
        let linkMenu: ((URL) -> UIMenu?)?

        init(onLink: ((URL) -> Void)?, linkMenu: ((URL) -> UIMenu?)? = nil) {
            self.onLink = onLink
            self.linkMenu = linkMenu
        }

        @available(iOS 17.0, *)
        func textView(_ textView: UITextView, menuConfigurationFor textItem: UITextItem,
                      defaultMenu: UIMenu) -> UITextItem.MenuConfiguration? {
            // A note's number has no address to share or copy: a long press there selects the text.
            if case .link(let url) = textItem.content, url.scheme == FootnoteStyle.linkScheme { return nil }
            guard let linkMenu, case .link(let url) = textItem.content, let menu = linkMenu(url) else {
                return UITextItem.MenuConfiguration(menu: defaultMenu)
            }
            return UITextItem.MenuConfiguration(menu: menu)
        }

        // iOS 17+ asks for the link's primary action; the deprecated form below is what iOS 16 calls.
        @available(iOS 17.0, *)
        func textView(_ textView: UITextView, primaryActionFor textItem: UITextItem,
                      defaultAction: UIAction) -> UIAction? {
            guard let onLink, case .link(let url) = textItem.content else { return defaultAction }
            return UIAction { _ in onLink(url) }
        }

        func textView(_ textView: UITextView, shouldInteractWith URL: URL, in characterRange: NSRange,
                      interaction: UITextItemInteraction) -> Bool {
            guard let onLink, interaction == .invokeDefaultAction else { return URL.scheme != FootnoteStyle.linkScheme }
            onLink(URL)
            return false
        }
    }

    /// Brings a character range on screen by scrolling whatever scroll view the text view happens to
    /// live in. `scrollRangeToVisible` is no use here - it scrolls the text view's OWN scroll view,
    /// which is disabled so the view can size itself to its content inside the sheet's single
    /// scrolling column (the thing that lets the ayah card, the pickers and the tafsir scroll as one).
    private static func scroll(_ textView: UITextView, to range: NSRange) {
        guard let start = textView.position(from: textView.beginningOfDocument, offset: range.location),
              let end = textView.position(from: start, offset: range.length),
              let textRange = textView.textRange(from: start, to: end)
        else { return }

        let rect = textView.firstRect(for: textRange)
        guard !rect.isNull, rect.height.isFinite, rect.width.isFinite else { return }

        var ancestor: UIView? = textView.superview
        while let view = ancestor, !(view is UIScrollView) { ancestor = view.superview }
        guard let scrollView = ancestor as? UIScrollView else { return }

        // Converting INTO a scroll view's coordinate space yields content coordinates, so this is
        // directly comparable to `contentOffset`.
        let target = textView.convert(rect, to: scrollView)
        let centered = target.midY - scrollView.bounds.height / 2
        let maxOffset = max(0, scrollView.contentSize.height - scrollView.bounds.height)
        scrollView.setContentOffset(
            CGPoint(x: scrollView.contentOffset.x, y: min(max(0, centered), maxOffset)),
            animated: true
        )
    }

    /// iOS 16+: answer SwiftUI's size proposal directly with the wrapped height for the proposed
    /// width, so the row gets the right multi-line height on the FIRST layout pass - no
    /// invalidation round-trip (the subclass above still covers iOS 15).
    @available(iOS 16.0, *)
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        if let sized = uiView as? SelfSizingTextView { return CGSize(width: width, height: sized.height(at: width)) }
        let fitted = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: ceil(fitted.height))
    }
}

extension NSAttributedString {
    /// Renders a SwiftUI `AttributedString` into UIKit attributes a `UITextView` can draw.
    ///
    /// `NSAttributedString(someAttributedString)` is NOT enough: markdown parsing leaves bold/italic as
    /// `inlinePresentationIntent` (a semantic marker SwiftUI resolves at draw time, not a font), and
    /// `foregroundColor`/`backgroundColor` land in the SwiftUI attribute scope, which UIKit ignores.
    /// Handed straight to a text view, a tafsir would come out uniformly regular and un-highlighted.
    /// So the runs are walked and each intent is resolved against `baseFont` here.
    static func selectableProse(
        _ attributed: AttributedString,
        baseFont: UIFont,
        baseColor: UIColor,
        paragraph: NSParagraphStyle,
        arabicInline: Bool = false
    ) -> NSAttributedString {
        let result = NSMutableAttributedString()
        // A text view draws what it is given, where a `Text` asks for itself (`LatinMarks`).
        let attributed = LatinMarks.hidden ? LatinMarks.plain(attributed) : attributed

        for run in attributed.runs {
            var font = baseFont
            var attributes: [NSAttributedString.Key: Any] = [
                .foregroundColor: baseColor,
                .paragraphStyle: paragraph,
            ]

            if let intent = run.inlinePresentationIntent {
                var traits = baseFont.fontDescriptor.symbolicTraits
                if intent.contains(.stronglyEmphasized) { traits.insert(.traitBold) }
                if intent.contains(.emphasized) { traits.insert(.traitItalic) }
                // Derived from the base descriptor, so the app's rounded design survives the trait.
                if let descriptor = baseFont.fontDescriptor.withSymbolicTraits(traits) {
                    font = UIFont(descriptor: descriptor, size: baseFont.pointSize)
                }
                if intent.contains(.strikethrough) {
                    attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
                }
            }

            attributes[.font] = font
            // The search highlighter's tint, and the box on the find-in-page "current" match.
            if let foreground = run.foregroundColor { attributes[.foregroundColor] = UIColor(foreground) }
            if let background = run.backgroundColor { attributes[.backgroundColor] = UIColor(background) }
            // No bundled tafsir or surah-info source contains a markdown link today, but carrying the
            // attribute costs nothing and means a source that gains one stays tappable rather than
            // silently flattening to plain text.
            if let link = run.link { attributes[.link] = link }
            // SwiftUI's `underlineStyle` is a `Text.LineStyle`, not an option set, so its presence is
            // all that can be read across generically - drawn as a single rule.
            if run.underlineStyle != nil {
                attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
            }

            result.append(NSAttributedString(
                string: String(attributed[run.range].characters),
                attributes: attributes
            ))
        }

        // Quranic spellings quoted inside the prose (ٱ, the Uthmani sukoon, the imalah dot) in the face
        // that has their glyphs.
        QuranicInline.apply(to: result)
        // An article's prose: every Arabic word it quotes in an Arabic face, larger (`ArabicInline`).
        if arabicInline { ArabicInline.apply(to: result) }
        return result
    }
}

/// Drag-selectable prose that keeps markdown styling and search highlighting - the tafsir and surah-info
/// bodies. Takes the same `AttributedString` the `Text` it replaces was given.
struct SelectableAttributedProse: View {
    let attributed: AttributedString
    var textStyle: UIFont.TextStyle = .body
    var weight: UIFont.Weight = .regular
    /// The whole passage slanted (`Text.italic()`), the Miracles closer.
    var italic: Bool = false
    var secondary: Bool = false
    /// Overrides the label/secondary-label default.
    var color: Color? = nil
    var lineSpacing: CGFloat = 5
    var alignment: NSTextAlignment = .natural
    /// Where a tap on a link run goes; see `SelectableTextView.onLink`.
    var onLink: ((URL) -> Void)? = nil
    /// A long press on a link run; see `SelectableTextView.linkMenu`.
    var linkMenu: ((URL) -> UIMenu?)? = nil
    /// Every Arabic word quoted in the English set in an Arabic face, larger (`ArabicInline`): the
    /// articles' prose. The tafsir and surah-info bodies keep their own measure.
    var arabicInline: Bool = false

    @Environment(\.sizeCategory) private var sizeCategory

    var body: some View {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        paragraph.lineSpacing = lineSpacing
        if arabicInline, !QuranicInline.isMostlyArabic(String(attributed.characters)) {
            // Prose that quotes Arabic reads in its own direction, whatever letter it opens with. Left to
            // the first letter, a step that opened on a quoted mark ("ـۡ Normal sukoon: ...") was laid out
            // right to left, its words trailing to the right edge (Abu, 2026-12-07).
            paragraph.baseWritingDirection = .leftToRight
        }
        let font = resolvedFont
        let string = NSAttributedString.selectableProse(
            attributed,
            baseFont: font,
            baseColor: color.map(UIColor.init) ?? (secondary ? .secondaryLabel : .label),
            paragraph: paragraph,
            arabicInline: arabicInline
        )
        let text = SelectableTextView(attributed: string, onLink: onLink, linkMenu: linkMenu)

        return text
            // See `SelectableProse` - the text view opts out of automatic content-size tracking, so the
            // font is rebuilt from this instead. A text that gains or loses even lines needs a new text
            // view too: its text system is chosen when the view is made.
            .id(ProseIdentity(sizeCategory: sizeCategory, evenLines: text.evenArabicLines))
            .frame(maxWidth: .infinity, alignment: .leading)
            .alignmentGuide(.firstTextBaseline) { d in string.firstBaseline(width: d.width, fallback: font.ascender) }
    }

    private struct ProseIdentity: Hashable {
        let sizeCategory: ContentSizeCategory
        let evenLines: Bool
    }

    private var resolvedFont: UIFont {
        let base = UIFont.roundedSystemFont(
            ofSize: UIFont.preferredFont(forTextStyle: textStyle).pointSize,
            weight: weight
        )
        guard italic, let descriptor = base.fontDescriptor.withSymbolicTraits(
            base.fontDescriptor.symbolicTraits.union(.traitItalic)
        ) else { return base }
        return UIFont(descriptor: descriptor, size: base.pointSize)
    }
}

/// A scholar's Arabic, as the tafsirs have theirs: the reader's Arabic face, the ayahs in it in the mushaf's own and in the
/// accent, and any part of it can be selected. The Hadith Encyclopedia's explanations, lessons and sources (2026-12-26).
struct ArabicPassageText: View {
    let text: String
    /// Of the Arabic itself, as `Font.arabic` has it.
    let size: CGFloat
    let face: String
    let accent: Color
    var secondary = false

    @Environment(\.sizeCategory) private var sizeCategory

    var body: some View {
        SelectableTextView(attributed: attributed)
            .id(sizeCategory)
            .frame(maxWidth: .infinity, alignment: .trailing)
            // The right edge in the Arabic interface too.
            .environment(\.layoutDirection, .leftToRight)
    }

    private var attributed: NSAttributedString {
        let isSystem = face == Settings.systemArabicFontName
        // What stands between the words (numbers, brackets, quotation marks) is the system's, at the size it has beside them.
        let plain = isSystem ? size : size / ArabicPassage.scale(face)
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .right
        paragraph.baseWritingDirection = .rightToLeft
        // The Arabic faces carry their own air between the lines.
        paragraph.lineSpacing = isSystem ? 5 : 0
        let string = NSMutableAttributedString(string: text, attributes: [
            .font: UIFont.roundedSystemFont(ofSize: plain),
            .foregroundColor: secondary ? UIColor.secondaryLabel : UIColor.label,
            .paragraphStyle: paragraph,
        ])
        ArabicPassage.apply(to: string, size: plain, face: face)
        string.enumerateAttribute(.quotedAyah, in: NSRange(location: 0, length: string.length)) { value, range, _ in
            if value != nil { string.addAttribute(.foregroundColor, value: UIColor(accent), range: range) }
        }
        return string
    }
}

extension View {
    /// A `UIViewRepresentable` has no text baseline of its own, so an `HStack(alignment:
    /// .firstTextBaseline)` would hang a bullet mark or a checklist icon off the block's BOTTOM edge.
    /// The text view draws its first line from the top of its bounds with no inset, which puts the
    /// first baseline one ascender down: handed to SwiftUI as the guide, the mark sits on the first
    /// line the way it did beside a `Text`.
    func textViewFirstBaseline(_ font: UIFont) -> some View {
        alignmentGuide(.firstTextBaseline) { _ in font.ascender }
    }
}

/// A drop-in replacement for `Text(prose).font(.body)` that the reader can drag-select.
///
/// Styled from a `UIFont.TextStyle` rather than a fixed point size so it tracks Dynamic Type the way
/// the `Text` it replaces did, and rendered in SF Rounded to match everything around it.
struct SelectableProse: View {
    let text: String
    var textStyle: UIFont.TextStyle = .body
    var weight: UIFont.Weight = .regular
    var secondary: Bool = false
    /// Overrides the label/secondary-label default - for accented pull quotes and the like.
    var color: Color? = nil
    var lineSpacing: CGFloat = 2
    var isArabic: Bool = false
    var alignment: NSTextAlignment? = nil

    @Environment(\.sizeCategory) private var sizeCategory

    var body: some View {
        SelectableTextView(
            text: text,
            font: resolvedFont,
            color: color.map(UIColor.init) ?? (secondary ? .secondaryLabel : .label),
            isArabic: isArabic,
            lineSpacing: lineSpacing,
            alignment: alignment
        )
        // The text view is told not to auto-track content size (it would fight the intrinsic-height
        // measurement), so the font is rebuilt here instead - reading `sizeCategory` is what makes
        // SwiftUI re-run this body when the user changes text size in Settings.
        .id(sizeCategory)
        .frame(maxWidth: .infinity, alignment: .leading)
        .textViewFirstBaseline(resolvedFont)
    }

    private var resolvedFont: UIFont {
        let size = UIFont.preferredFont(forTextStyle: textStyle).pointSize
        return .roundedSystemFont(ofSize: size, weight: weight)
    }
}

/// A text container as tall as the text needs, whatever height the text view gives it. TextKit 1 checks
/// whether a line fits the container by the line's NATURAL height, before the layout delegate sets it
/// (`InlineArabicLines`): a line quoting Uthmani text stands about 42pt there (the face's 1.76em box)
/// against an even pitch of about 28pt. With scrolling off, the text view sizes its container to its
/// own height, which was measured at the even pitch, so the last line quoting Arabic "did not fit" and
/// TextKit stopped laying out: the line went missing and left its space blank. The text view's frame,
/// measured with the delegate, is the only bound that is wanted here.
final class UnboundedTextContainer: NSTextContainer {
    override var size: CGSize {
        get { super.size }
        set { super.size = CGSize(width: newValue.width, height: .greatestFiniteMagnitude) }
    }
}

/// The lines of a paragraph that quotes Arabic, all one height (`InlineArabicLines`, built by
/// `ArabicInline`): TextKit's own line would take the Arabic face's tall line box and stand much
/// taller than its neighbours. Every line of such a paragraph gets the paragraph's pitch with its
/// baseline in the same place, so the prose reads at an even measure. The pitch's extra air goes
/// above each line's letters, where it clears the Arabic of the line before; the text's FIRST line has
/// no line before it, so it takes only what its own letters need: the prose's ascent, or its own
/// Arabic if that stands taller. (A full pitch there, or room for Arabic further down, sat a step's
/// first line well below its number badge: the 4 Sukoon summary, 2026-12-07.) A later paragraph's
/// first line keeps the full pitch, clearing the paragraph before, plus what its own Arabic needs.
/// The text's last line gets the room its own Arabic needs below, so the text view cuts nothing off.
/// Lines of any other paragraph are TextKit's own.
/// Shared and stateless, so the first-baseline guide (`NSAttributedString.firstBaseline`) lays the
/// first line out exactly as the text view does.
final class EvenArabicLinesLayout: NSObject, NSLayoutManagerDelegate {
    static let shared = EvenArabicLinesLayout()

    func layoutManager(_ layoutManager: NSLayoutManager,
                       shouldSetLineFragmentRect lineFragmentRect: UnsafeMutablePointer<CGRect>,
                       lineFragmentUsedRect: UnsafeMutablePointer<CGRect>,
                       baselineOffset: UnsafeMutablePointer<CGFloat>,
                       in textContainer: NSTextContainer,
                       forGlyphRange glyphRange: NSRange) -> Bool {
        guard let storage = layoutManager.textStorage, storage.length > 0 else { return false }
        let characters = layoutManager.characterRange(forGlyphRange: glyphRange, actualGlyphRange: nil)
        guard characters.location < storage.length,
              let lines = storage.attribute(.inlineArabicLines, at: characters.location,
                                            effectiveRange: nil) as? InlineArabicLines
        else { return false }

        let text = storage.string as NSString
        let paragraph = text.paragraphRange(for: NSRange(location: characters.location, length: 0))
        let opensParagraph = characters.location == paragraph.location
        let endsText = NSMaxRange(characters) >= storage.length
        // What TextKit puts under a line: the line spacing, and the paragraph spacing after a paragraph's
        // last line. (TextKit 1 counts it in the used rect too.)
        let style = storage.attribute(.paragraphStyle, at: characters.location, effectiveRange: nil) as? NSParagraphStyle
        var spacing = style?.lineSpacing ?? 0
        if NSMaxRange(characters) >= NSMaxRange(paragraph) { spacing += style?.paragraphSpacing ?? 0 }

        // How far this line's own Arabic reaches above its baseline, and past the prose's descent below.
        var above: CGFloat = 0
        var below: CGFloat = 0
        if opensParagraph || endsText {
            storage.enumerateAttribute(.inlineArabicInk, in: characters) { value, _, _ in
                guard let ink = value as? InlineArabicInk else { return }
                above = max(above, ink.above)
                below = max(below, ink.below - lines.descent)
            }
        }
        // From the top of this line to its baseline.
        let baseline: CGFloat
        if characters.location == 0 {
            baseline = ceil(max(lines.ascent, above))
        } else {
            baseline = lines.baseline + (opensParagraph ? ceil(max(0, above - lines.baseline)) : 0)
        }
        let bottom = endsText ? ceil(max(0, below)) : spacing
        let height = baseline + lines.descent + bottom
        lineFragmentRect.pointee.size.height = height
        lineFragmentUsedRect.pointee.size.height = height
        baselineOffset.pointee = baseline
        return true
    }
}

extension NSAttributedString {
    /// Whether any paragraph of the text quotes Arabic and takes even lines (`InlineArabicLines`).
    var hasInlineArabicLines: Bool {
        var found = false
        enumerateAttribute(.inlineArabicLines, in: NSRange(location: 0, length: length)) { value, _, stop in
            if value != nil { found = true; stop.pointee = true }
        }
        return found
    }

    /// Where the text's first baseline sits below its top at `width`: `fallback` (the font's ascender,
    /// TextKit's own line) unless the text opens with a paragraph of even lines. Then the first line
    /// is laid out the way the text view lays it out (`EvenArabicLinesLayout`), since the room over it
    /// depends on which words the line holds.
    func firstBaseline(width: CGFloat, fallback: CGFloat) -> CGFloat {
        guard length > 0, width > 0, attribute(.inlineArabicLines, at: 0, effectiveRange: nil) != nil
        else { return fallback }
        let storage = NSTextStorage(attributedString: self)
        let manager = NSLayoutManager()
        manager.delegate = EvenArabicLinesLayout.shared
        storage.addLayoutManager(manager)
        let container = UnboundedTextContainer(size: CGSize(width: width, height: CGFloat.greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        manager.addTextContainer(container)
        manager.ensureLayout(forGlyphRange: NSRange(location: 0, length: 1))
        guard manager.numberOfGlyphs > 0 else { return fallback }
        let line = manager.lineFragmentRect(forGlyphAt: 0, effectiveRange: nil)
        return line.minY + manager.location(forGlyphAt: 0).y
    }
}

#endif
