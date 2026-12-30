#if os(iOS)
import SwiftUI
import CoreText

// The pieces the reader Legend's three pages are built from (Tajweed, Signs, Themes; Abu, 2026-12-21:
// "Consistency between all 3" and "add some consistency and standardized between long mode of tajweed
// and signs"). A page brings its own words and colors and nothing of its own shape.
//
//   LegendPages         a page's two forms, both kept, one shown: the short one and the full one
//   LegendPageBody      one of them: margins, spacing, scrolling
//   LegendLead          the page's first card: what it is, and its switch or its door
//   LegendLeadRow       the same row without the card, for a card of two rows (a switch and its option)
//   LegendHeading       a group's heading
//   LegendKeyTile       one entry of a page of many: a small mark beside its name, one screen for them all
//   LegendWordTile      one entry of a full page: a word of the mushaf over its name and what it means
//   LegendTileRows      tiles two a row, both as tall as the taller
//   LegendCardTile      a tile that opens its card, and LegendCardBody the card's own room
//   LegendCardWord, LegendCardHeader, LegendExampleRow, LegendMoreButton: what a card is made of
//
// ONE SURFACE EACH (Abu, 2026-12-23: "tajweed legend and the other legends are chopped"). A tile is one plain
// surface and a card is one plain page: nothing in either stands in a box of its own. A letter chip in a plate
// in a card in a sheet cut every entry into pieces, ten to a card. What a color is says itself: the word is
// painted, and a dot beside the name holds the mushaf's own shade.
//
// A TILE WEARS ITS COLOR (Abu, 2026-12-25: "make tajweed legend and stop sign and theme legend look better
// and prettier"). The surface itself takes the entry's color, gathered where its mark stands and thinning
// toward its far edge (`LegendWash`): a page of colors reads as one at a glance, where hair-thin letters on
// twenty grey tiles did not. The color comes at the surface's own lightness (`LegendTint`), so the tile turns
// hue and nothing on it loses contrast. It is the tile's own surface in another shade, not a box inside it.
// A tile with no color of its own stays plain. So does a grey one (grey marks a letter that is not read, and
// has no hue to lend), one whose color is switched off, and every tile under Increase Contrast.

enum LegendMetrics {
    static let tileRadius: CGFloat = 16
    static let margin: CGFloat = 16
    static let spacing: CGFloat = 8
    static let denseSpacing: CGFloat = 6
    /// A card's width in a popover.
    static let cardWidth: CGFloat = 340
    /// Where a small tile's letters stand, and a whole word where the tile has one (a riwayah's print
    /// colors words).
    static let mark = CGSize(width: 44, height: 38)
    static let word = CGSize(width: 62, height: 44)
    /// How much larger they stand at the accessibility sizes, where a tile has the whole row.
    static func markGrowth(_ typeSize: DynamicTypeSize) -> CGFloat { typeSize.isAccessibilitySize ? 1.6 : 1 }
    /// The mark at the head of a card.
    static let cardMark: CGFloat = 52
    /// A word of the Quran on a tile, in a card's rows, and leading a card.
    static let tileWord: CGFloat = 30
    static let rowWord: CGFloat = 28
    static let cardWord: CGFloat = 46
}

// MARK: - The page

/// A page's two forms: the tiles that stand on one screen, and everything. Both are kept and one is shown, so a
/// switch is a short fade that leaves each where it was read to.
///
/// They were one scroll view whose content was swapped under an animation: for 200 ms the two were drawn over
/// each other while the page slid, the long one jumped to other cards on its way out, and coming back began at
/// the top (Abu, 2026-12-23: "Glitch when switching between full and short"). The one that leaves is gone
/// before the other shows, so no two pages of words ever cross.
struct LegendPages<Short: View, Full: View>: View {
    @Environment(\.cardControlsReachable) private var isReachable
    let showsFull: Bool
    @ViewBuilder let short: () -> Short
    @ViewBuilder let full: () -> Full

    /// The other form is built once the sheet has settled, before anyone asks for it.
    @State private var keepsBoth = false

    var body: some View {
        ZStack {
            if keepsBoth || !showsFull { page(short(), shown: !showsFull) }
            if keepsBoth || showsFull { page(full(), shown: showsFull) }
        }
        .onChange(of: showsFull) { _ in keepsBoth = true }
        .task {
            try? await Task.sleep(nanoseconds: 900_000_000)
            keepsBoth = true
        }
    }

    private func page<Page: View>(_ page: Page, shown: Bool) -> some View {
        page
            .opacity(shown ? 1 : 0)
            .animation(shown ? .easeOut(duration: 0.14).delay(0.07) : .easeIn(duration: 0.07), value: shown)
            .allowsHitTesting(shown)
            .environment(\.cardControlsReachable, shown && isReachable)
            .accessibilityHidden(!shown)
            .zIndex(shown ? 1 : 0)
    }
}

/// Keeps a page that waits behind another out of the accessibility tree. It goes INSIDE the page's scroll view: hidden
/// only from outside, a page seen once stayed in the tree XCUITest reads. A List needs nothing: its cells hide
/// themselves from VoiceOver under the page's own `accessibilityHidden` (read in the running app, 2026-12-23).
struct LegendHiddenPageSilence: ViewModifier {
    @Environment(\.cardControlsReachable) private var isReachable

    func body(content: Content) -> some View {
        content.accessibilityHidden(!isReachable)
    }
}

/// A legend page's column. Lazy: the full pages run a few screens past the fold.
/// `compact`: the page of tiles, made to stand on one screen of the phone (Abu, 2026-12-22: "I liked that
/// short compact look we had before where we didn't need to scroll"), so it does not bounce where it fits.
struct LegendPageBody<Content: View>: View {
    var compact = false
    /// A page of tiles with one row more than the screen has room for: every tile and every gap gives a few points,
    /// so it still stands without scrolling (Hafs's, with the door to his own ways under his twenty tiles).
    var dense = false
    @ViewBuilder let content: () -> Content

    var body: some View {
        let page = ScrollView {
            LazyVStack(alignment: .leading, spacing: dense ? LegendMetrics.denseSpacing : LegendMetrics.spacing) { content() }
                .environment(\.legendDense, dense)
                .padding(.horizontal, LegendMetrics.margin)
                .padding(.top, 10)
                .padding(.bottom, compact ? 6 : 28)
                .modifier(LegendHiddenPageSilence())
        }
        if #available(iOS 16.4, *) {
            page.scrollBounceBehavior(compact ? .basedOnSize : .automatic)
        } else {
            page
        }
    }
}

/// The page's first card: what the page is and one line on it (or a control of its own in that line's place),
/// then its switch or its door.
struct LegendLead<Detail: View, Trailing: View>: View {
    let title: String
    @ViewBuilder let detail: () -> Detail
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        LegendLeadRow(title: title, detail: detail, trailing: trailing)
            .legendLeadSurface()
    }
}

/// A lead's words and its control without the card under them, for a card of two rows: a switch, and under
/// a hairline the option that belongs to it (`legendLeadSurface` draws the card).
struct LegendLeadRow<Detail: View, Trailing: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let title: String
    /// What the row switches on is still in beta: the app's one BETA capsule stands after its name, and its
    /// line says what may be wrong (Abu, 2026-12-26: "mention that the other tajweed colors are beta and
    /// could have issues").
    var beta = false
    @ViewBuilder let detail: () -> Detail
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        // At the accessibility sizes the words take the card's width, the switch or the door under them.
        let stacks = typeSize.isAccessibilitySize
        let layout = stacks ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                    if beta { BetaBadge() }
                }
                detail()
            }
            .fixedSize(horizontal: false, vertical: true)
            if !stacks { Spacer(minLength: 0) }
            trailing()
        }
        .padding(.leading, 14)
        .padding(.trailing, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Half of a lead card that holds two switches side by side: a name, a few words under it, and the switch. The
/// page of tiles stands on one screen and has no room for a second row (Abu, 2026-12-22: "I liked that short
/// compact look we had before where we didn't need to scroll"), so its two switches share one. Both halves are
/// set in the same smaller type, so neither is shrunk alone. Its words stay on one line and it is never
/// narrower than they are: wrapped, the card was 16 points taller than the one row it replaced and the page
/// scrolled. The page shows the two as rows where they do not fit side by side.
struct LegendLeadHalf<Trailing: View>: View {
    let title: String
    let caption: String
    @ViewBuilder let trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.footnote.weight(.semibold))
                Text(caption)
                    .font(.caption2)
                    .foregroundStyle(Color.secondaryOnGlass)
            }
            .lineLimit(1)
            .fixedSize()
            Spacer(minLength: 0)
            trailing()
        }
        .padding(.leading, 12)
        .padding(.trailing, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

extension LegendLeadRow where Detail == LegendCaption {
    init(title: String, beta: Bool = false, caption: String, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.init(title: title, beta: beta, detail: { LegendCaption(text: caption) }, trailing: trailing)
    }
}

extension View {
    /// A lead card's one surface.
    func legendLeadSurface() -> some View {
        contentSurface(rectangle: true, flat: true, cornerRadius: LegendMetrics.tileRadius)
    }
}

private struct LegendDenseKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// The small tiles here are a few points shorter (`LegendPageBody.dense`).
    var legendDense: Bool {
        get { self[LegendDenseKey.self] }
        set { self[LegendDenseKey.self] = newValue }
    }
}

// MARK: - Soft colors

private struct LegendSoftColorsKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// The colors under here are a riwayah's reading rules drawn soft (`ReadingRuleTone`): every mark, dot,
    /// count and word takes its color softened, as the page has it.
    var legendSoftColors: Bool {
        get { self[LegendSoftColorsKey.self] }
        set { self[LegendSoftColorsKey.self] = newValue }
    }
}

/// The line under a lead's title.
struct LegendCaption: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(Color.secondaryOnGlass)
    }
}

extension LegendLead where Detail == LegendCaption {
    init(title: String, caption: String, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.init(title: title, detail: { LegendCaption(text: caption) }, trailing: trailing)
    }
}

/// A lead's switch, its label the lead's own title.
struct LegendLeadToggle: View {
    let title: String
    let isOn: Binding<Bool>
    let accent: Color

    var body: some View {
        Toggle(title, isOn: Binding(
            get: { isOn.wrappedValue },
            set: { on in
                Settings.shared.hapticFeedback()
                withAnimation(.easeInOut(duration: 0.2)) { isOn.wrappedValue = on }
            }
        ))
        .labelsHidden()
        .tint(accent)
    }
}

struct LegendHeading: View {
    let title: String
    var caption: String? = nil
    /// What the numbers on its tiles are, at the row's end.
    var note: String? = nil
    /// Over the small tiles, where every point counts.
    var tight = false
    /// The riwayah these are the rules of, as its pill at the row's end: a legend that is not Hafs's says whose it
    /// is before anything else (Abu, 2026-12-28: "for tajweed legend whenever it's not hafs make sure to mention
    /// what qiraah im in").
    var riwayah: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .textCase(.uppercase)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if let note {
                    Text(note)
                        .font(.caption2)
                        .padding(.trailing, 4)
                }
                #if HAS_QURAN
                if let riwayah { LegendRiwayahPill(tag: riwayah) }
                #endif
            }
            .foregroundStyle(Color.secondaryOnGlass)
            if let caption {
                QuotedArabicText(caption, .caption)
                    .foregroundStyle(Color.secondaryOnGlass)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 4)
        .padding(.top, tight ? 4 : 8)
    }
}

// MARK: - Tiles

/// A mark in its entry's color, deep enough to read. The mushaf's grey and its pale blue are made for whole
/// words on the page: as two small letters on white they were all but gone, and the dark red on black. The dot
/// beside a name keeps the color as the mushaf has it.
@MainActor
enum LegendInk {
    private static var known: [Color: Color] = [:]
    private static var knownLarge: [UIColor: UIColor] = [:]

    static func legible(_ color: Color) -> Color {
        // The text's own colors already read.
        if color == .primary || color == .secondary { return color }
        if let ink = known[color] { return ink }
        let ink = AccentContrast.legibleColor(UIColor(color))
        known[color] = ink
        return ink
    }

    /// For a word drawn large, which asks for 3:1 and not 4.5:1 (HIG, Accessibility), so it stays as near the
    /// mushaf's shade as it can.
    private static func large(_ color: UIColor) -> UIColor {
        if let ink = knownLarge[color] { return ink }
        func shade(dark: Bool, increased: Bool) -> UIColor {
            let ground = dark ? AccentContrast.darkGround : AccentContrast.lightGround
            return AccentContrast.uiColor(AccentContrast.legible(AccentContrast.resolved(color, dark: dark, increased: increased),
                                                                 against: ground, target: increased ? AccentContrast.textRatio : 3))
        }
        let (light, dark) = (shade(dark: false, increased: false), shade(dark: true, increased: false))
        let (lightHigh, darkHigh) = (shade(dark: false, increased: true), shade(dark: true, increased: true))
        let ink = UIColor { traits in
            let high = traits.accessibilityContrast == .high
            return traits.userInterfaceStyle == .dark ? (high ? darkHigh : dark) : (high ? lightHigh : light)
        }
        knownLarge[color] = ink
        return ink
    }

    /// A painted word or phrase with each of its colors deep enough for its size.
    static func word(_ painted: AttributedString) -> AttributedString {
        var word = painted
        for run in painted.runs {
            guard let color = run.uiKit.foregroundColor, color != .label else { continue }
            word[run.range].uiKit.foregroundColor = large(color)
        }
        return word
    }

    /// The same words with nothing painted: their color is switched off.
    static func plain(_ painted: AttributedString) -> AttributedString { AttributedString(String(painted.characters)) }

    /// A painted word or phrase with each of its colors softened (`ReadingRuleTone`).
    static func soft(_ painted: AttributedString) -> AttributedString {
        var word = painted
        for run in painted.runs {
            guard let color = run.uiKit.foregroundColor, color != .label else { continue }
            word[run.range].uiKit.foregroundColor = ReadingRuleTone.soft(color)
        }
        return word
    }

    /// A mark's color, softened first where the page draws it soft.
    static func legible(_ color: Color, soft: Bool) -> Color {
        legible(soft ? ReadingRuleTone.soft(color) : color)
    }
}

/// The letters of a small tile, in the reader's Quran face: the mark that tells one entry from another where
/// several share a color. Sized and centered by their INK: a line of the Quran face is nearly twice its
/// letters' height and hangs off the middle of it, so "ٱ", "ن لّ" and "ـَآلّ" laid out as text came out three
/// sizes, some of them on their ground's floor.
struct LegendLetters: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.legendSoftColors) private var soft
    /// Each piece in its own color, nil for the text's.
    private let parts: [(text: String, color: Color?)]
    private let text: String
    /// The side of the square they fill.
    private let side: CGFloat

    init(text: String, color: Color? = nil, side: CGFloat = LegendMetrics.mark.width) {
        parts = [(text, color)]
        self.text = text
        self.side = side
    }

    /// `dimmed`: its color is switched off.
    init(mark: LegendMark, dimmed: Bool, side: CGFloat = LegendMetrics.mark.width) {
        parts = mark.parts.map { part in
            (part.text, dimmed ? .secondary : part.color.flatMap { Settings.shared.isTajweedCategoryVisible($0) ? $0.color : nil })
        }
        text = mark.text
        self.side = side
    }

    /// The reader's face, except the Hafs mushaf face, which writes a lone ي bare (the mushaf's final
    /// ya): its prose twin dots it, so a letter shown alone is the letter the rule is about.
    static func face(_ appearance: AppearanceEnvironment) -> String {
        let face = appearance.quranDisplayFace
        return face == Settings.hafsUthmaniFontName
            ? Settings.drawableArabicFontName(Settings.hafsUthmaniProseFontName) : face
    }

    private var painted: AttributedString {
        parts.reduce(into: AttributedString()) { line, part in
            var piece = AttributedString(part.text)
            piece.foregroundColor = part.color.map { LegendInk.legible($0, soft: soft) } ?? .primary
            line += piece
        }
    }

    var body: some View {
        let face = appearance.quranUsesCustomArabicFace ? Self.face(appearance) : nil
        let fit = Self.fit(text, face: face, plate: side)
        // A fixed size: the place it stands in is sized by the layout, not by the text size.
        Text(painted)
            .font(face.map { Font.custom($0, fixedSize: fit.size) } ?? .system(size: fit.size))
            .arabicFontDesign(custom: face != nil)
            .lineLimit(1)
            .fixedSize()
            .offset(fit.offset)
            // The name beside it says it.
            .accessibilityHidden(true)
    }

    private struct Fit {
        let size: CGFloat
        let offset: CGSize
    }

    private static var fits: [String: Fit] = [:]

    /// The font size at which the letters' ink fills the square, up to a size that keeps one thin alif from
    /// growing into a bar, and how far the line moves to stand that ink in the square's middle.
    private static func fit(_ text: String, face: String?, plate: CGFloat) -> Fit {
        let key = "\(face ?? "")|\(plate)|\(text)"
        if let known = fits[key] { return known }
        let reference: CGFloat = 100
        let largest = plate * 0.6
        let font = face.flatMap { UIFont(name: $0, size: reference) } ?? .systemFont(ofSize: reference)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        var fit = Fit(size: largest * 0.8, offset: .zero)
        if !ink.isNull, ink.width > 0, ink.height > 0 {
            let scale = min(largest / reference, plate * 0.9 / ink.width, plate * 0.66 / ink.height)
            let width = CTLineGetTypographicBounds(line, nil, nil, nil)
            fit = Fit(size: scale * reference,
                      offset: CGSize(width: (width / 2 - ink.midX) * scale,
                                     // Both up from the baseline: the ink's middle, the line box's middle.
                                     height: (ink.midY - (font.ascender + font.descender) / 2) * scale))
        }
        fits[key] = fit
        return fit
    }
}

/// A number that belongs to the line it ends: the counts a madd is held, the times a sign comes. VoiceOver
/// says it in words.
struct LegendPill: View {
    @Environment(\.legendSoftColors) private var soft
    let text: String
    let spoken: String
    var color: Color? = nil

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(color.map { LegendInk.legible($0, soft: soft) } ?? Color.secondaryOnGlass)
            .fixedSize()
            .accessibilityLabel(spoken)
    }
}

extension View {
    /// A tile's one surface, in its entry's color where it has one. `gathers`: the edge its mark stands at.
    func legendTile(wash: Color? = nil, gathers: UnitPoint = .leading) -> some View {
        background {
            // The text's own two colors are no color: a rule whose color is switched off is handed one.
            if let wash, !LegendWash.plain { LegendWash(color: wash, gathers: gathers) }
        }
        .contentSurface(rectangle: true, interactive: false, flat: true, inRow: true, cornerRadius: LegendMetrics.tileRadius)
        .contentShape(RoundedRectangle(cornerRadius: LegendMetrics.tileRadius, style: .continuous))
    }
}

/// An entry's color on its tile's surface: strongest at the edge the mark stands at, nearly gone at the far
/// one. The color is brought to the surface's own lightness first (`LegendTint`), so the tile changes hue and
/// keeps its depth, and a colored letter on it reads as it did on the plain tile. Told by more than color all
/// the same: the letters, the word and the dot say which rule it is.
struct LegendWash: View {
    /// "-legendWash none" draws the tiles plain. Headless comparisons only.
    static let plain: Bool = {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let flag = args.firstIndex(of: "-legendWash"), args.indices.contains(flag + 1) { return args[flag + 1] == "none" }
        #endif
        return false
    }()

    /// How much of the tint lies at the gathered edge and at the far one.
    static let near = 0.9
    static let far = 0.14

    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.legendSoftColors) private var soft
    let color: Color
    var gathers: UnitPoint = .leading

    private var away: UnitPoint { UnitPoint(x: 1 - gathers.x, y: 1 - gathers.y) }

    var body: some View {
        // Increase Contrast asks for plain surfaces, and a grey has no hue to lend.
        if contrast != .increased, let tint = LegendTint.ground(of: soft ? ReadingRuleTone.soft(color) : color) {
            RoundedRectangle(cornerRadius: LegendMetrics.tileRadius, style: .continuous)
                .fill(LinearGradient(colors: [tint.opacity(Self.near), tint.opacity(Self.far)], startPoint: gathers, endPoint: away))
                .accessibilityHidden(true)
        }
    }
}

/// A color at a tile's lightness. In dark it is darkened to the surface's own luminance, so a wash of it turns
/// the tile's hue and leaves every contrast on it as it was (measured 2026-12-25: a plain 26% wash took a
/// colored letter from 4.8:1 to 3.2:1, and a blue one under 3:1). In light, where the surface is white and has
/// no darker to go, it is paled to the ground every colored text is already held to (`AccentContrast`), so a
/// letter made to read at 4.5:1 or 3:1 there reads at that or better here.
enum LegendTint {
    /// The light tint's luminance: the grouped background's, the darkest light ground an ink is made for.
    static let paper = AccentContrast.luminance(AccentContrast.lightGround)

    private static let lock = NSLock()
    private static var known: [Color: Color?] = [:]

    /// The tint of `color`, or nil for a grey and for the text's own two colors.
    static func ground(of color: Color) -> Color? {
        if color == .primary || color == .secondary { return nil }
        lock.lock()
        defer { lock.unlock() }
        if let hit = known[color] { return hit }
        let own = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        let hued = own.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)).getRed(&r, green: &g, blue: &b, alpha: &a)
            && max(r, g, b) - min(r, g, b) >= 0.06
        let tint: Color? = hued ? Color(UIColor { traits in
            let (red, green, blue) = linear(own.resolvedColor(with: traits))
            let luminance = max(0.2126 * red + 0.7152 * green + 0.0722 * blue, 0.0001)
            if traits.userInterfaceStyle == .dark {
                let surface = linear(UIColor.tertiarySystemBackground.resolvedColor(with: traits))
                let target = 0.2126 * surface.0 + 0.7152 * surface.1 + 0.0722 * surface.2
                let scale = min(1, target / luminance)
                return display(red * scale, green * scale, blue * scale)
            }
            // Toward white until it is as light as the paper.
            let mix = luminance >= paper ? 0 : (paper - luminance) / (1 - luminance)
            return display(red + (1 - red) * mix, green + (1 - green) * mix, blue + (1 - blue) * mix)
        }) : nil
        known[color] = tint
        return tint
    }

    /// sRGB to linear light and back, where luminance adds up.
    private static func linear(_ color: UIColor) -> (CGFloat, CGFloat, CGFloat) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        func one(_ v: CGFloat) -> CGFloat { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return (one(min(max(r, 0), 1)), one(min(max(g, 0), 1)), one(min(max(b, 0), 1)))
    }

    private static func display(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> UIColor {
        func one(_ v: CGFloat) -> CGFloat { v <= 0.0031308 ? v * 12.92 : 1.055 * pow(v, 1 / 2.4) - 0.055 }
        return UIColor(red: one(r), green: one(g), blue: one(b), alpha: 1)
    }
}

/// What stands before a tile's name: the color as the mushaf has it, a ring where the mushaf gives none, or the
/// eye of a color that is switched off.
enum LegendDot {
    case color(Color)
    case uncolored
    case hidden
}

struct LegendDotMark: View {
    @Environment(\.legendSoftColors) private var soft
    let dot: LegendDot
    @ScaledMetric(relativeTo: .subheadline) private var side: CGFloat = 9

    var body: some View {
        Group {
            switch dot {
            case .color(let color):
                Circle().fill(soft ? ReadingRuleTone.soft(color) : color).frame(width: side, height: side)
            case .uncolored:
                Circle().strokeBorder(Color.secondaryOnGlass, lineWidth: 1.5).frame(width: side, height: side)
            case .hidden:
                Image(systemName: "eye.slash")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.secondaryOnGlass)
            }
        }
        .accessibilityHidden(true)
    }
}

/// One entry of a page of many, small enough that they all stand on one screen: its mark, its name, and under
/// it a few words with the number that belongs to them. The mark is what tells the entries apart, since four of
/// them are grey and five green (Abu, 2026-12-22: "not just a color but also give it a marker sign").
struct LegendKeyTile<Mark: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.legendDense) private var dense
    let title: String
    var arabic: String? = nil
    var subtitle: String? = nil
    var pill: LegendPill? = nil
    var dimmed = false
    var markSize = LegendMetrics.mark
    /// The lines its name may take at the standard text size; past it, as many as it needs.
    var titleLines = 1
    /// The entry's color, for the tile's surface; nil for an entry with none.
    var wash: Color? = nil
    @ViewBuilder let mark: () -> Mark

    var body: some View {
        let grows = typeSize > .large
        /// A name with nothing under it stands in the middle of its tile.
        let isAlone = subtitle == nil && pill == nil && arabic == nil && !dimmed
        let growth = LegendMetrics.markGrowth(typeSize)
        HStack(spacing: 7) {
            mark()
                .frame(width: markSize.width * growth, height: (markSize.height - (dense ? 2 : 0)) * growth)
            VStack(alignment: .leading, spacing: 0) {
                LegendTileName(title: title, dimmed: dimmed, alignment: isAlone ? .leading : .topLeading, lines: grows ? nil : titleLines)
                // One line, as under the large tiles. Text a step or two larger would wrap or cut it in half a
                // row, so there it waits on the card; the largest sizes give the tile the whole row.
                if let arabic, !grows || typeSize.isAccessibilitySize {
                    Text(arabic)
                        .arabicName(.caption2)
                        .foregroundStyle(Color.secondaryOnGlass)
                        .lineLimit(grows ? nil : 1)
                        .minimumScaleFactor(0.8)
                }
                if subtitle != nil || pill != nil || dimmed {
                    HStack(spacing: 4) {
                        if let subtitle {
                            Text(subtitle)
                                .font(.caption)
                                .foregroundStyle(Color.secondaryOnGlass)
                                .lineLimit(grows ? nil : 1)
                                .minimumScaleFactor(0.85)
                        }
                        Spacer(minLength: 0)
                        if dimmed { LegendDotMark(dot: .hidden) } else { pill }
                    }
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            // Larger text can wrap the line under one name alone: from the top, the two names stay level.
            .frame(maxWidth: .infinity, maxHeight: grows ? .infinity : nil, alignment: isAlone ? .leading : .topLeading)
        }
        .padding(.vertical, dense ? 4 : 5)
        .padding(.leading, 6)
        .padding(.trailing, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .legendTile(wash: dimmed ? nil : wash)
    }
}

/// One entry of a full page: a word or two of the mushaf with the entry's color on them, then its name, what it
/// means and its number. A tile with a row to itself sets the word beside the name, so the row is full and no
/// taller than it needs to be.
struct LegendWordTile<Word: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.legendRowNames) private var rowNames
    let title: String
    var arabic: String? = nil
    var caption: String? = nil
    var pill: LegendPill? = nil
    /// The number in the corner over the word, where that room is free: beside the caption it broke it in two.
    var pillInCorner = false
    var dot: LegendDot? = nil
    /// The color of the tile's surface where it is not the dot's (a sign's tile has no dot).
    var wash: Color? = nil
    @ViewBuilder let word: () -> Word

    private var dimmed: Bool {
        if case .hidden = dot { return true }
        return false
    }

    /// The surface takes the dot's color: the mushaf's own shade, the same one beside the name.
    private var surfaceColor: Color? {
        if let wash { return wash }
        if case .color(let color) = dot { return color }
        return nil
    }

    var body: some View {
        // A tile with the row to itself has its word at the far end; the others have it on top.
        let wide = rowNames.names.count == 1 && !typeSize.isAccessibilitySize
        Group {
            if wide {
                HStack(spacing: 12) {
                    words(centered: false).frame(maxWidth: .infinity, alignment: .leading)
                    word().frame(maxWidth: .infinity)
                }
                .padding(.vertical, 6)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    word().frame(maxWidth: .infinity)
                    words(centered: rowNames.names.count > 1)
                }
                .padding(.top, 6)
                .padding(.bottom, 10)
            }
        }
        .padding(.horizontal, 12)
        // As tall as the tile beside it, the words at the top.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay(alignment: .topTrailing) {
            if pillInCorner { pill.padding(.top, 8).padding(.trailing, 12) }
        }
        .legendTile(wash: surfaceColor, gathers: wide ? .trailing : .top)
    }

    /// `centered`: a tile that shares its row sets its name and line under the word's own middle (Abu, 2026-12-26:
    /// "should for legend it be centered rather than leading?"). A tile as wide as the page keeps the near edge,
    /// where its longer line reads as a list does.
    private func words(centered: Bool) -> some View {
        VStack(alignment: centered ? .center : .leading, spacing: 1) {
            LegendTileName(title: title, dimmed: dimmed, alignment: centered ? .top : .topLeading, closes: true, dot: dot)
            if let arabic {
                LegendLevelWords(text: arabic, row: rowNames.arabic, alignment: centered ? .top : .topLeading) { text in
                    Text(text)
                        .arabicName(.caption)
                        .foregroundStyle(Color.secondaryOnGlass)
                }
            }
            if centered, let pill, !pillInCorner {
                // Beside a line that wraps, the number would hang at the end of its first words: it goes under.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        line.lineLimit(1).minimumScaleFactor(0.9)
                        pill
                    }
                    VStack(spacing: 1) {
                        line
                        pill
                    }
                }
            } else if caption != nil || (pill != nil && !pillInCorner) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    line
                    if !centered { Spacer(minLength: 0) }
                    if !pillInCorner { pill }
                }
            }
        }
        .multilineTextAlignment(centered ? .center : .leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
    }

    @ViewBuilder private var line: some View {
        if let caption {
            QuotedArabicText(caption, .caption)
                .foregroundStyle(Color.secondaryOnGlass)
        }
    }
}

/// What the tiles of one row are called, in English and in Arabic.
private struct LegendRowNames {
    var names: [String] = []
    var arabic: [String] = []
}

private struct LegendRowNamesKey: EnvironmentKey {
    static let defaultValue = LegendRowNames()
}

private extension EnvironmentValues {
    var legendRowNames: LegendRowNames {
        get { self[LegendRowNamesKey.self] }
        set { self[LegendRowNamesKey.self] = newValue }
    }
}

/// Words in a box as tall as the tallest of their row: beside a name of two lines, a name of one leaves the
/// second empty, so what stands under the names is level across the row (Abu, 2026-12-22: "Look at how words
/// are in different heights bring them same height").
private struct LegendLevelWords<Words: View>: View {
    let text: String
    let row: [String]
    let alignment: Alignment
    @ViewBuilder let words: (String) -> Words

    var body: some View {
        ZStack(alignment: alignment) {
            ForEach(row.filter { $0 != text }, id: \.self) { other in
                words(other)
                    .hidden()
                    .accessibilityHidden(true)
            }
            words(text)
        }
    }
}

/// A tile's name.
struct LegendTileName: View {
    @Environment(\.legendRowNames) private var rowNames
    let title: String
    var dimmed = false
    let alignment: Alignment
    /// The lines it may take, shrinking a little to keep to them; nil for as many as it needs.
    var lines: Int? = nil
    /// A name a hair too long for one line is drawn a point smaller rather than broken in two, which left a
    /// hole under the name beside it.
    var closes = false
    /// The color dot before the name. It stands with the name's own words, so it stays against them when the
    /// name is set in the middle of a box as wide as the longest name of its row.
    var dot: LegendDot? = nil
    @ScaledMetric(relativeTo: .subheadline) private var smaller: CGFloat = 14

    var body: some View {
        LegendLevelWords(text: title, row: rowNames.names, alignment: alignment) { text in
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if let dot { LegendDotMark(dot: dot) }
                Group {
                    if closes {
                        ViewThatFits(in: .horizontal) {
                            name(text).lineLimit(1)
                            name(text, .system(size: smaller, weight: .semibold)).lineLimit(1)
                            // A single word shrinks further instead of breaking with a hyphen.
                            name(text).lineLimit(text.contains(" ") ? nil : 1)
                        }
                    } else {
                        name(text).lineLimit(lines)
                    }
                }
                .minimumScaleFactor(0.85)
                .foregroundStyle(dimmed ? Color.secondary : Color.primary)
            }
        }
    }

    private func name(_ text: String, _ font: Font = .subheadline.weight(.semibold)) -> some View {
        Text(text).font(font)
    }
}

/// One row of tiles, all as tall as the tallest. `name` and `arabic`: what each tile is called, so the words
/// under the names stay level where one takes more lines than the other.
struct LegendTileRow<Item: Identifiable, Tile: View>: View {
    let items: [Item]
    let name: KeyPath<Item, String>
    var arabic: KeyPath<Item, String>? = nil
    @ViewBuilder let tile: (Item) -> Tile

    /// Two a row, one a row at the accessibility text sizes.
    static func rows(_ items: [Item], _ typeSize: DynamicTypeSize) -> [[Item]] {
        let columns = typeSize.isAccessibilitySize ? 1 : 2
        return stride(from: 0, to: items.count, by: columns).map { Array(items[$0 ..< min($0 + columns, items.count)]) }
    }

    var body: some View {
        HStack(spacing: LegendMetrics.spacing) {
            ForEach(items) { tile($0) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .environment(\.legendRowNames, LegendRowNames(names: items.map { $0[keyPath: name] },
                                                      arabic: arabic.map { path in items.map { $0[keyPath: path] } } ?? []))
    }
}

/// Tiles two a row, and an odd last tile the whole row, so no row ends in a hole.
struct LegendTileRows<Item: Identifiable, Tile: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let items: [Item]
    let name: KeyPath<Item, String>
    var arabic: KeyPath<Item, String>? = nil
    @ViewBuilder let tile: (Item) -> Tile

    private struct Row: Identifiable {
        let items: [Item]
        var id: Item.ID { items[0].id }
    }

    var body: some View {
        ForEach(LegendTileRow<Item, Tile>.rows(items, typeSize).map(Row.init)) { row in
            LegendTileRow(items: row.items, name: name, arabic: arabic, tile: tile)
        }
    }
}

/// A tile that opens its card: the button, the haptic, the card at the tile, one card at a time.
struct LegendCardTile<Tile: View, Card: View>: View {
    let id: String
    /// Set by the page to raise this entry's card from outside (a launch argument, for pictures). A tap never
    /// writes it: whether the card is up is the tile's own state. Kept on the page, every open and every close
    /// drew and laid out all of the page's tiles again (measured 2026-12-29: two such passes for one card).
    @Binding var inspected: String?
    let hint: String
    @ViewBuilder let card: () -> Card
    @ViewBuilder let tile: () -> Tile
    @State private var showsCard = false

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            showsCard.toggle()
        } label: {
            tile()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(hint)
        .cardPopover(isPresented: $showsCard) {
            LegendCardBody(card: card)
                .popoverCardWidth(LegendMetrics.cardWidth)
        }
        .onChange(of: inspected) { showsCard = $0 == id }
        // A tile of a lazy page made after the page asked for its card.
        .onAppear { if inspected == id { showsCard = true } }
    }
}

// MARK: - Cards

/// What a card has open: its Show More, a letter group, and the rule picked from a card of several. Held outside
/// the card, which `LegendCardBody` draws in one of two places: kept inside, opening More on a card that then
/// had to scroll closed it again.
struct LegendCardState {
    let showsMore: Binding<Bool>
    let family: Binding<String?>
    let rule: Binding<String?>
}

private struct LegendCardStateKey: EnvironmentKey {
    static let defaultValue: LegendCardState? = nil
}

extension EnvironmentValues {
    var legendCard: LegendCardState? {
        get { self[LegendCardStateKey.self] }
        set { self[LegendCardStateKey.self] = newValue }
    }
}

/// A card in its popover. Scrolls where the screen has less room above or below the tile than the card is tall:
/// a popover clips what does not fit. The scroll bar flashes as it opens, so a card cut at the edge reads as one
/// that scrolls.
struct LegendCardBody<Card: View>: View {
    @ViewBuilder let card: () -> Card
    @State private var showsMore = LegendCardDebug.opensMore
    @State private var family: String?
    @State private var rule: String?

    var body: some View {
        let body = card()
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
        ViewThatFits(in: .vertical) {
            body
            Group {
                if #available(iOS 17.0, *) {
                    ScrollView { body }.scrollIndicatorsFlash(onAppear: true)
                } else {
                    ScrollView { body }
                }
            }
            // A point off the card's edges, or the words scroll on into its arrow.
            .padding(.vertical, 1)
        }
        .environment(\.legendCard, LegendCardState(showsMore: $showsMore, family: $family, rule: $rule))
        .onChange(of: rule) { _ in
            showsMore = false
            family = nil
        }
    }
}

enum LegendCardDebug {
    /// "-legendMore" opens every card with its Show More open. Headless screenshots only.
    static var opensMore: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-legendMore")
        #else
        false
        #endif
    }
}

/// The word that leads a card, large, over where it stands in the Quran.
struct LegendCardWord: View {
    let styled: AttributedString
    let fontName: String
    var reference: String? = nil
    var size: CGFloat = LegendMetrics.cardWord
    /// One line for a word or two; nil for a sentence, which takes the lines it needs.
    var lines: Int? = 1

    var body: some View {
        VStack(spacing: 2) {
            LegendQuranWord(styled: styled, fontName: fontName, size: size, lines: lines)
            if let reference {
                Text(reference)
                    .font(.caption)
                    .foregroundStyle(Color.secondaryOnGlass)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Painted words of the Quran, their colors deep enough to read at this size.
struct LegendQuranWord: View {
    @Environment(\.legendSoftColors) private var soft
    let styled: AttributedString
    let fontName: String
    var size: CGFloat = LegendMetrics.tileWord
    var lines: Int? = 1

    var body: some View {
        Text(LegendInk.word(soft ? LegendInk.soft(styled) : styled))
            .font(Font.arabic(fontName, size: size))
            .arabicFontDesign(custom: fontName != Settings.systemArabicFontName)
            .multilineTextAlignment(.center)
            .lineLimit(lines)
            .minimumScaleFactor(lines == nil ? 1 : 0.5)
            .fixedSize(horizontal: false, vertical: true)
            // Arabic wraps from the right in every language.
            .environment(\.layoutDirection, .rightToLeft)
    }
}

/// A card's names: what it is, how long or how often at the row's end, then what it means and the Arabic.
/// `mark`: what stands before them, where the card has no word to lead with.
struct LegendCardHeader<Mark: View>: View {
    let title: String
    var arabic: String? = nil
    var subtitle: String? = nil
    var counts: [String] = []
    @ViewBuilder let mark: () -> Mark

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            if Mark.self != EmptyView.self {
                mark().frame(width: LegendMetrics.cardMark, height: LegendMetrics.cardMark)
            }
            VStack(alignment: .leading, spacing: 3) {
                pair(shows: !counts.isEmpty) {
                    Text(title)
                        .font(.title3.weight(.semibold))
                } value: {
                    Text(counts.joined(separator: " · "))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.secondaryOnGlass)
                }
                if let subtitle, !subtitle.isEmpty {
                    pair(shows: arabic?.isEmpty == false) {
                        QuotedArabicText(subtitle, .footnote)
                    } value: {
                        Text(arabic ?? "").arabicName(.subheadline)
                    }
                    .foregroundStyle(Color.secondaryOnGlass)
                } else if let arabic, !arabic.isEmpty {
                    Text(arabic)
                        .arabicName(.subheadline)
                        .foregroundStyle(Color.secondaryOnGlass)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    /// Two texts on one line, the second at its end, or under the first where the two do not fit; the first
    /// alone where there is no second.
    @ViewBuilder
    private func pair<Name: View, Value: View>(shows: Bool, @ViewBuilder _ name: @escaping () -> Name,
                                               @ViewBuilder value: @escaping () -> Value) -> some View {
        if shows {
            BesideOrBelow(spacing: 10, lineSpacing: 3, name: name, value: value)
        } else {
            name()
        }
    }
}

extension LegendCardHeader where Mark == EmptyView {
    init(title: String, arabic: String? = nil, subtitle: String? = nil, counts: [String] = []) {
        self.init(title: title, arabic: arabic, subtitle: subtitle, counts: counts, mark: { EmptyView() })
    }
}

/// Rows of a card, a hairline over each.
struct LegendCardRows<Item: Identifiable, Row: View>: View {
    let items: [Item]
    @ViewBuilder let row: (Item) -> Row

    var body: some View {
        VStack(spacing: 0) {
            ForEach(items) { item in
                Divider()
                row(item)
                    .padding(.vertical, 6)
            }
        }
    }
}

/// A few painted words on the right; on the left which case of the rule they are, over where they stand.
struct LegendExampleRow: View {
    var type: String? = nil
    let reference: String
    let styled: AttributedString
    let fontName: String

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                if let type {
                    QuotedArabicText(type, .subheadline, weight: .semibold)
                }
                Text(reference)
                    .font(type == nil ? .footnote : .caption)
                    .foregroundStyle(Color.secondaryOnGlass)
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            LegendQuranWord(styled: styled, fontName: fontName, size: LegendMetrics.rowWord)
                .layoutPriority(1)
        }
        .accessibilityElement(children: .combine)
    }
}

/// What the rest of a card waits behind: one example is on it, and the others are a tap away (Abu, 2026-12-23:
/// "Don't show multiple examples, unless they're different related examples, click a button to see more").
struct LegendMoreButton: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    @Binding var isOpen: Bool

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            isOpen.toggle()
        } label: {
            HStack(spacing: 5) {
                Text(isOpen ? "Show Less" : "Show More")
                Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                    .font(.caption.weight(.bold))
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Settings.shared.accentColor.color)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // The row's own height is a finger's; its words need less of the card.
        .padding(.vertical, -8)
    }
}

/// "How to tell": what to look for on the page.
struct LegendTip: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "eye")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.secondaryOnGlass)
                .accessibilityHidden(true)
            QuotedArabicText(text, .footnote)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
#endif
