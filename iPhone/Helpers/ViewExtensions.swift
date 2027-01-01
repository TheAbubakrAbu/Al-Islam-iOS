import SwiftUI
import Combine

// MARK: - App-wide toggle style

/// The standard switch with 2pt of vertical padding (user rule: every toggle in the app breathes a
/// little). Applied ONCE at each app root via `.toggleStyle(PaddedSwitchToggleStyle())`, so no
/// individual settings row can forget it - and any future toggle gets it for free. The explicit
/// `.switch` inside is what stops the style from recursing into itself.
struct PaddedSwitchToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        // Rebuilt from the configuration's own binding + label rather than `Toggle(configuration)`,
        // which needs iOS 16 (the app deploys to 15). The explicit `.switch` inside is what stops the
        // style from recursing into itself.
        Toggle(isOn: configuration.$isOn) { configuration.label }
            .toggleStyle(.switch)
            .padding(.vertical, 2)
    }
}

// MARK: - Appearance environment (one snapshot, no per-row Settings subscriptions)

/// Everything the shared chrome used to read straight off `Settings`, snapshotted once at the app root.
///
/// `ConditionalGlassEffect`, `ThemedListRowBackground`, `ConditionalListStyle`, `AccentGlowOverlay`,
/// `AccentWashedBackground`, `AccentIconChip` and `SectionPillHeader` were each an `@ObservedObject`
/// subscriber to the whole `Settings` object - so a 114-row list registered 114 row-background
/// subscribers plus a glass subscriber per pill, and EVERY Settings publish (a page turn, a GPS fix, a
/// countdown tick) re-ran all of them. As an Equatable environment value it flows down once from the
/// root and only views that read a field that actually changed re-evaluate.
///
/// The performance flags ride along so a Low Power Mode flip re-evaluates the same views the same way.
struct AppearanceEnvironment: Equatable {
    var accent: Color
    var colorScheme: ColorScheme?
    var defaultView: Bool
    var hasCustomTheme: Bool
    /// `Settings.themeBackgroundColor`, nil on Light/Dark/System.
    var themeBackground: Color?
    /// `Settings.themeRowBackgroundColor`, nil on Light/Dark/System (so a single `if let` gates the row paint).
    var themeRowBackground: Color?
    /// `Settings.themeGlassTint`, nil for untinted system glass.
    var glassTint: Color?
    var showAccentGlow: Bool
    var alIslamGlow: Bool
    /// `Settings.wearsMulticolor`: each tab in its own color (`AccentPlace`).
    var multicolor: Bool
    /// `PerformanceProfile.shouldFlattenMaterials`: flat fills on the pre-Liquid-Glass fallback.
    var flattenMaterials: Bool
    /// `PerformanceProfile.shouldDropShadows`: `.softShadow` becomes a no-op.
    var dropShadows: Bool
    /// `PerformanceProfile.shouldReduceAnimations`: decorative animation off.
    var reduceAnimations: Bool
    /// `PerformanceProfile.tier == .reduced` (Low Power Mode, thermal throttling, a 3 GB-class device):
    /// the gate for work that is neither a material nor a shadow nor an animation, such as the
    /// Adhan tab's magnetometer, GPS burst and sky-clock cadence.
    var isReducedTier: Bool
    /// Whether the app's own glass surfaces use Liquid Glass: iOS/watchOS 26 with the Classic Look off
    /// and, when its Low Power Mode rule is on, Low Power Mode off. False on every earlier system, so a
    /// site can read this alone. `ConditionalGlassEffect` and the glass-only decorations key on it.
    /// Not keyed on it, by design: the search field (system glass on every iOS 26, Classic Look or
    /// not, Abu's rule) and `adaptiveSafeArea` (a flip there recreated every List).
    var liquidGlass: Bool
    /// `liquidGlass` for the glass that repeats down a scrolling list (a row's number pill, its
    /// buttons, a grid tile): also false on a hot or 3 GB-class phone
    /// (`PerformanceProfile.shouldPlainRowGlass`), where those shapes draw the Classic Look's fill and
    /// everything else keeps its glass. `conditionalGlassEffect(inRow: true)` is what reads it.
    var rowLiquidGlass: Bool
    /// `Settings.liquidGlassEverywhere` (or the DEBUG `-contentGlass` argument): content surfaces
    /// (`contentSurface(...)`) are glass too while `liquidGlass` is on, as before 2026-11-22. Off by
    /// default; `ConditionalGlassEffect` reads it.
    var glassEverywhere: Bool
    /// The Islam tab's Arabic face (`Settings.nonQuranArabicFontName`) and whether it is a bundled face
    /// rather than "Basic". Carried here so the article pages (Pillars, Beliefs, How-to guides, and
    /// every `ScriptureQuote` in them) read their accent and faces from this one snapshot instead of
    /// observing `Settings`: those pages are 100-300-node trees, and observation re-diffed all of them
    /// on every publish (a location tick, a countdown) while the reader scrolled.
    var islamArabicFontName: String
    var islamUsesCustomArabicFace: Bool
    /// `Settings.islamArabicScale`: Islam Settings' Arabic size, for the duas, dhikr and quotes that read
    /// their face from here (`islamReadingArabicFont`).
    var islamArabicScale: CGFloat
    /// `Settings.highlightAllahNamesIslam`: the name of Allah in red across the Islam tab's Arabic.
    /// Rides here for the same reason the faces do; `Text.islamArabic` is what spends it.
    var highlightAllahIslam: Bool
    /// The Quran face (`Settings.fontArabic`) for the ayat quoted on those pages, and its custom flag.
    var quranArabicFontName: String
    var quranUsesCustomArabicFace: Bool
    /// `Settings.quranArabicFontName(for: nil)`: the Quran face as the readers resolve it, with the
    /// script style folded in. The ported screens quote ayat in this one, not in the raw selection
    /// above, and it rides in the snapshot so a script-style change re-renders them.
    var quranDisplayFace: String
    /// The reader's type sizes and face switches (`Settings.useFontArabic`, `fontArabicSize`,
    /// `hadithArabicFontSize`, `englishFontSize`, `hadithArabicWantsCustomFace`, `cleanArabicText`):
    /// what the Tilawa port's pushed screens read beside the accent and the faces, carried here so
    /// they stop observing `Settings` (Tilawa Guide, Phase 8 step 1's tail, 2026-09-07).
    var useFontArabic: Bool
    var fontArabicSize: Double
    var hadithArabicFontSize: Double
    var englishFontSize: Double
    var hadithArabicWantsCustomFace: Bool
    var cleanArabicText: Bool
    /// `Settings.hideIslamTashkeel`, here so that a change redraws every page showing Arabic, and so that a page
    /// teaching the marks can keep them (`keepsTashkeel()`).
    var hidesTashkeel: Bool
    /// `Settings.arabicWriting`: the mushaf's sukoon and madd, which a page teaching the marks does without too.
    var arabicWriting: ArabicWriting.Style

    /// `Settings.scalableIslamArabicFont(base:relativeTo:)` off the snapshot.
    func islamArabicFont(base: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        Font.arabic(islamArabicFontName, size: base, relativeTo: style)
    }

    /// `islamArabicFont` at Islam Settings' Arabic size: for the Arabic a person READS on the Islam tab (a
    /// dua, a dhikr, a quote), not for labels, chips or the alphabet, which has a size of its own.
    func islamReadingArabicFont(base: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        Font.arabic(islamArabicFontName, size: (base * islamArabicScale).rounded(), relativeTo: style)
    }

    /// The Quran face at `size`, scaling with `style`.
    func quranArabicFont(size: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        Font.arabic(quranArabicFontName, size: size, relativeTo: style)
    }

    /// The resolved `liquidGlass` flag for a Settings/profile pair.
    static func liquidGlass(_ settings: Settings, profile: PerformanceProfile) -> Bool {
        guard #available(iOS 26.0, watchOS 26.0, *) else { return false }
        #if DEBUG
        // "-classicLook": force the Classic Look on the simulator without touching the stored toggle.
        if ProcessInfo.processInfo.arguments.contains("-classicLook") { return false }
        #endif
        if settings.classicLook { return false }
        if settings.classicLookInLowPower && profile.isLowPowerMode { return false }
        return true
    }

    /// The live flag, for the few static helpers with no environment (`SafeAreaInsetVStackSpacing`).
    static var liveLiquidGlass: Bool {
        liquidGlass(Settings.shared, profile: PerformanceProfile.shared)
    }

    /// The resolved `glassEverywhere` flag.
    static func glassEverywhere(_ settings: Settings) -> Bool {
        #if DEBUG
        // "-contentGlass": content surfaces in glass without touching the stored toggle, so one build
        // can shoot both sides of a comparison.
        if ProcessInfo.processInfo.arguments.contains("-contentGlass") { return true }
        #endif
        return settings.liquidGlassEverywhere
    }

    static func snapshot(_ settings: Settings, profile: PerformanceProfile) -> AppearanceEnvironment {
        let custom = settings.hasCustomThemeColors
        let glass = liquidGlass(settings, profile: profile)
        return AppearanceEnvironment(
            accent: settings.accentColor.color,
            colorScheme: settings.colorScheme,
            defaultView: settings.defaultView,
            hasCustomTheme: custom,
            themeBackground: custom ? settings.themeBackgroundColor : nil,
            themeRowBackground: custom ? settings.themeRowBackgroundColor : nil,
            glassTint: settings.themeGlassTint,
            showAccentGlow: settings.showAccentGlow,
            // Not under Multicolor, whatever is stored: there each tab glows in its own color (Abu, 2026-12-29).
            alIslamGlow: settings.alIslamGlow && !settings.wearsMulticolor,
            multicolor: settings.wearsMulticolor,
            flattenMaterials: profile.shouldFlattenMaterials,
            dropShadows: profile.shouldDropShadows,
            reduceAnimations: profile.shouldReduceAnimations,
            isReducedTier: profile.tier == .reduced,
            liquidGlass: glass,
            rowLiquidGlass: glass && !profile.shouldPlainRowGlass,
            glassEverywhere: glassEverywhere(settings),
            islamArabicFontName: settings.nonQuranArabicFontName,
            islamUsesCustomArabicFace: settings.islamUsesCustomArabicFace,
            islamArabicScale: settings.islamArabicScale,
            highlightAllahIslam: settings.highlightAllahNamesIslam,
            quranArabicFontName: settings.quranDisplayFontName,
            quranUsesCustomArabicFace: settings.quranUsesCustomArabicFace,
            quranDisplayFace: settings.quranArabicFontName(for: nil),
            useFontArabic: settings.useFontArabic,
            fontArabicSize: settings.fontArabicSize,
            hadithArabicFontSize: settings.hadithArabicFontSize,
            englishFontSize: settings.englishFontSize,
            hadithArabicWantsCustomFace: settings.hadithArabicWantsCustomFace,
            cleanArabicText: settings.cleanArabicText,
            hidesTashkeel: settings.hideIslamTashkeel,
            arabicWriting: settings.arabicWriting
        )
    }

    /// `arabic` with its vowel marks or without them, as this page has them (`keepsTashkeel()`), and written as the
    /// reader has the Arabic outside the Quran (`ArabicWriting`). `searched`: a search paints its term on this text,
    /// which finds a word by its letters, so the letters stay as they are typed.
    func tashkeel(_ arabic: String, searched: Bool = false) -> String {
        hidesTashkeel ? ArabicWriting.written(arabic, arabicWriting.intersection(.always)).removingArabicDiacriticsAndSigns
            : ArabicWriting.written(arabic, searched ? arabicWriting.subtracting(.madd) : arabicWriting)
    }

    /// The same for an English sentence with Arabic words in it (`IslamTashkeel.bareProse`).
    func proseTashkeel(_ text: String, searched: Bool = false) -> String {
        hidesTashkeel ? IslamTashkeel.bareProse(text)
            : ArabicWriting.written(text, arabicWriting.subtracting(searched ? [.signs, .madd] : .signs))
    }
}

// MARK: - Arabic names in the reader's Arabic face

/// Whose Arabic a short name is, so which of the reader's two faces it is written in: the Quran's (a
/// surah, a juz), or that of everything else (a riwayah, a rule, a narrator, a book, a grade).
enum ArabicNameFace { case quran, islam }

/// The one size for an Arabic name standing with English set in `style`. The bundled faces draw their
/// letters at their own share of the point size (`scale(for:)`), so the name is set to come out level
/// with the English, a little over it; and they declare a line box of 1.76 em for letters that rarely fill it, so a
/// name beside its English gives a share of that box back and the row keeps its height.
enum ArabicNameMetrics {
    static let trim: CGFloat = 0.2

    /// How much larger than its English a name is set in the face `name` (`ArabicFaceScale`).
    static func scale(for name: String) -> CGFloat { ArabicFaceScale.of(name) }

    /// `style` at the system's standard text size, the size `relativeTo:` scales from.
    static func base(_ style: Font.TextStyle) -> CGFloat {
        #if os(watchOS)
        switch style {
        case .largeTitle: return 36
        case .title: return 34
        case .title2: return 27
        case .title3: return 19
        case .headline, .body: return 16
        case .callout, .caption: return 15
        case .subheadline, .caption2: return 14
        case .footnote: return 12
        default: return 16
        }
        #else
        switch style {
        case .largeTitle: return 34
        case .title: return 28
        case .title2: return 22
        case .title3: return 20
        case .headline, .body: return 17
        case .callout: return 16
        case .subheadline: return 15
        case .footnote: return 13
        case .caption: return 12
        case .caption2: return 11
        default: return 17
        }
        #endif
    }

    static func size(_ style: Font.TextStyle, in name: String) -> CGFloat { (base(style) * scale(for: name)).rounded() }

    /// The face a name is written in, or nil where the reader chose Basic (the system's own Arabic).
    static func fontName(_ face: ArabicNameFace, in appearance: AppearanceEnvironment) -> String? {
        switch face {
        case .quran: return appearance.quranUsesCustomArabicFace ? appearance.quranArabicFontName : nil
        case .islam: return appearance.useFontArabic && appearance.islamUsesCustomArabicFace ? appearance.islamArabicFontName : nil
        }
    }
}

/// See `View.arabicName(_:face:weight:)`.
struct ArabicNameModifier: ViewModifier {
    @Environment(\.appearance) private var appearance

    let style: Font.TextStyle
    let face: ArabicNameFace
    let weight: Font.Weight?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let name = ArabicNameMetrics.fontName(face, in: appearance) {
            let size = ArabicNameMetrics.size(style, in: name)
            content
                .font(Font.arabic(name, size: size, relativeTo: style))
                .arabicFontDesign(custom: true)
                .padding(.vertical, -(size * ArabicNameMetrics.trim).rounded())
        } else {
            content
                .font(.system(style, design: .rounded).weight(weight ?? (style == .headline ? .semibold : .regular)))
        }
    }
}

extension View {
    /// An Arabic name or term beside, under or over the English that names the same thing, in the face
    /// the reader chose for Arabic and never the system's (Abu, 2026-12-15: "for all Arabic in Quran and
    /// Hadith make sure to stick to Arabic font"). `style` is the text style of the English it stands
    /// with, and `weight` is what Basic draws it in: the bundled faces have one weight.
    func arabicName(_ style: Font.TextStyle, face: ArabicNameFace = .islam, weight: Font.Weight? = nil) -> some View {
        modifier(ArabicNameModifier(style: style, face: face, weight: weight))
    }
}

extension View {
    /// A page that teaches the vowel marks shows them whatever the reader chose for the rest of the app, each as the
    /// lesson typed it: ْ and ۡ are two signs there. `asTyped` false is for a page that sets no ْ beside a ۡ: its
    /// quotations are then written as every other page writes them.
    func keepsTashkeel(asTyped: Bool = true) -> some View {
        transformEnvironment(\.appearance) {
            $0.hidesTashkeel = false
            if asTyped { $0.arabicWriting = [] }
        }
    }
}

/// "HAFS \u{00B7} حَفْصٌ" on one line: the English in the app's rounded face and the Arabic in the reader's, one
/// `Text`, so the pair wraps and shrinks together. For a header, whose English and Arabic are one title.
struct PairedName: View {
    @Environment(\.appearance) private var appearance

    let english: String
    let arabic: String
    var style: Font.TextStyle = .footnote
    var weight: Font.Weight = .regular
    var face: ArabicNameFace = .islam

    var body: some View {
        let latin = Text(verbatim: english + " \u{00B7} ").font(.system(style, design: .rounded).weight(weight))
        // A surah's name comes as the Quran's own switch has it.
        let arabic = face == .islam ? appearance.tashkeel(arabic) : arabic
        if let name = ArabicNameMetrics.fontName(face, in: appearance) {
            let size = ArabicNameMetrics.size(style, in: name)
            (latin + Text(verbatim: arabic).font(Font.arabic(name, size: size, relativeTo: style)))
                .arabicFontDesign(custom: true)
                .padding(.vertical, -(size * ArabicNameMetrics.trim).rounded())
        } else {
            latin + Text(verbatim: arabic).font(.system(style, design: .rounded).weight(weight))
        }
    }
}

/// A title that is in English or in Arabic by what it names (a tafsir's edition, a source), each in its
/// own face and both on a line of the same height, so a row of chips stays one height.
struct EitherScriptTitle: View {
    let text: String
    let style: Font.TextStyle
    let weight: Font.Weight

    init(_ text: String, _ style: Font.TextStyle, weight: Font.Weight = .semibold) {
        self.text = text
        self.style = style
        self.weight = weight
    }

    var body: some View {
        if !AppLanguage.isArabicScript, QuranicInline.isMostlyArabic(text) {
            Text(text)
                .arabicName(style, weight: weight)
                // What `arabicName` leaves of the face's tall line box over an English line's.
                .padding(.vertical, -(ArabicNameMetrics.base(style) * 0.27).rounded())
        } else {
            Text(text).font(.system(style, design: .rounded).weight(weight))
        }
    }
}

#if os(iOS)
/// An Arabic word as a segment of a segmented control, in the reader's Arabic face. The control sets every
/// text label in the system's font whatever the text asks for, and draws a picture as it comes, so the word
/// is drawn once as a template picture (the control still gives it its colour).
struct ArabicSegmentLabel: View {
    @Environment(\.appearance) private var appearance
    let word: String

    init(_ word: String) { self.word = word }

    var body: some View {
        if !AppLanguage.isArabicScript, let name = ArabicNameMetrics.fontName(.islam, in: appearance),
           let image = Self.image(of: appearance.tashkeel(word), face: name) {
            Image(uiImage: image).accessibilityLabel(Text(verbatim: word))
        } else {
            Text(appearance.tashkeel(word))
        }
    }

    private static let pictures = NSCache<NSString, UIImage>()

    private static func image(of word: String, face: String) -> UIImage? {
        let key = "\(face)|\(word)" as NSString
        if let made = pictures.object(forKey: key) { return made }
        // The control's own text is 13 points at every text size.
        guard let font = UIFont(name: face, size: ArabicNameMetrics.size(.footnote, in: face)) else { return nil }
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: word, attributes: [.font: font]))
        // The ink, not the line box: the faces declare a box of 1.76 em, which would sit the word low.
        let ink = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        guard ink.width > 0, ink.height > 0, ink.height.isFinite else { return nil }
        let size = CGSize(width: ceil(ink.width) + 2, height: ceil(ink.height) + 2)
        let image = UIGraphicsImageRenderer(size: size).image { context in
            let canvas = context.cgContext
            canvas.translateBy(x: 0, y: size.height)
            canvas.scaleBy(x: 1, y: -1)
            canvas.textPosition = CGPoint(x: 1 - ink.minX, y: 1 - ink.minY)
            CTLineDraw(line, canvas)
        }.withRenderingMode(.alwaysTemplate)
        image.accessibilityLabel = word
        pictures.setObject(image, forKey: key)
        return image
    }
}
#endif

/// An English sentence or title that quotes Arabic ("When a noon sound (ن) comes before: ل، ر"): the
/// Arabic in the reader's own Arabic face, a quarter larger as `arabicName` sets it, and the lines as
/// even as plain English ones. For the short texts of a list, a card or a header, on the watch too; an
/// article's prose does the same in TextKit (`ArabicInline`), where it can also be selected.
///
/// **Even lines.** The bundled faces declare a line box of 1.76 em, so a line holding one quoted letter
/// stood taller than its neighbours (Abu, 2026-12-07: "it messes up the size of the lines"). Two things
/// level them: the spaces between the English words are set in the Arabic face as well (their width
/// brought back by kerning), so every line measures the same above and below its baseline, and from
/// iOS 26 the pitch is fixed at one and a half times the text. Before 26 there is no way to fix it: the
/// lines are just as even, only further apart, with the Arabic at the text's own size to keep that small.
///
/// A text with no Arabic in it but ﷺ, and any text in an Arabic-script interface, is a plain `Text`.
struct QuotedArabicText: View {
    @Environment(\.appearance) private var appearance
    /// How far the reader's text size is from the standard one, for `style`.
    @ScaledMetric private var hundred: CGFloat

    private let text: String
    /// The same text with its own colours and bold words, when it has any.
    private let marked: AttributedString?
    private let style: Font.TextStyle
    private let weight: Font.Weight?

    init(_ text: String, _ style: Font.TextStyle, weight: Font.Weight? = nil) {
        self.init(text, marked: nil, style, weight: weight)
    }

    /// Prose with bold terms or the name of Allah painted: `marked` holds the very characters of `text`.
    init(_ text: String, marked: AttributedString?, _ style: Font.TextStyle, weight: Font.Weight? = nil) {
        self.text = text
        self.marked = marked
        self.style = style
        self.weight = weight
        _hundred = ScaledMetric(wrappedValue: 100, relativeTo: style)
    }

    init(_ marked: AttributedString, _ style: Font.TextStyle, weight: Font.Weight? = nil) {
        self.init(String(marked.characters), marked: marked, style, weight: weight)
    }

    /// One line to the next, over the text's size: the phone's prose pitch and a little, and tighter on
    /// the wrist, where the same air costs a line of every screen.
    private static let pitch: CGFloat = WatchMetric.pick(1.5, watch: 1.4)

    var body: some View {
        let system = Font.system(style, design: .rounded)
        let font = weight.map { system.weight($0) } ?? system
        let runs = AppLanguage.isArabicScript ? [] : QuotedArabic.runs(in: text)
        if runs.isEmpty {
            (marked.map { Text($0) } ?? Text(verbatim: text)).font(font)
        } else {
            let size = ArabicNameMetrics.base(style) * hundred / 100
            let name = ArabicNameMetrics.fontName(.islam, in: appearance)
            if #available(iOS 26.0, watchOS 26.0, *) {
                Text(QuotedArabic.string(text, marked: marked, runs: runs, face: name, size: size, scale: 1))
                    .font(font)
                    .arabicFontDesign(custom: true)
                    .lineHeight(.exact(points: (size * Self.pitch).rounded()))
            } else {
                QuotedArabic.joined(text, marked: marked, runs: runs, face: name, size: size, scale: 0.81)
                    .font(font)
                    .arabicFontDesign(custom: true)
                    .padding(.vertical, -(size * ArabicNameMetrics.trim).rounded())
            }
        }
    }
}

/// The pieces of a `QuotedArabicText`.
enum QuotedArabic {
    /// One stretch set in one font; `font` nil is the text's own. `kern` closes a space of the Arabic face
    /// to the width of an English one. `start` is where the stretch stands in the text, nil for one that
    /// was added to it.
    private struct Piece {
        var text: String
        var start: Int?
        var font: Font?
        var kern: CGFloat = 0
    }

    /// The Arabic runs, the honorifics left to the system face: ﷺ is one drawn sign, not a word.
    static func runs(in text: String) -> [(range: NSRange, quranic: Bool)] {
        guard text.utf16.contains(where: { (0x0600...0x08FF).contains($0) || (0xFB50...0xFDEF).contains($0) || (0xFE70...0xFEFC).contains($0) }) else { return [] }
        let string = text as NSString
        let runs = QuranicInline.arabicRuns(in: text).filter { run in
            string.substring(with: run.range).unicodeScalars.contains { CharacterSet.letters.contains($0) && !(0xFDF0...0xFDFF).contains($0.value) }
        }
        // An Arabic passage is left alone. A sentence that opens in English and lists Arabic words is not one,
        // though their marks outnumber its letters: untouched, it was drawn from its last word to its first.
        let first = text.unicodeScalars.first { CharacterSet.letters.contains($0) }?.value ?? 0
        let listsWords = runs.count > 1 && first < 0x0590
        return listsWords || !QuranicInline.isMostlyArabic(text) ? runs : []
    }

    /// `face` nil is Basic, the system's own Arabic, which still cannot draw the mushaf's marks. `scale` is
    /// over the size each face is set at for a name (`ArabicNameMetrics.scale`).
    private static func pieces(_ text: String, runs: [(range: NSRange, quranic: Bool)], face: String?, size: CGFloat, scale: CGFloat) -> [Piece] {
        let uthmani = Settings.bareUthmaniFontName(for: Settings.currentUthmaniFontName)
        func points(_ name: String) -> CGFloat { size * scale * ArabicNameMetrics.scale(for: name) }
        let plain = face.map { Font.custom($0, fixedSize: points($0)) }
        let quranic = Font.custom(uthmani, fixedSize: points(uthmani))
        // The face the spaces carry: the one the Arabic is in, and none where all of it is the system's.
        let spaceFace = runs.allSatisfy(\.quranic) ? uthmani : (face ?? (runs.contains(where: \.quranic) ? uthmani : nil))
        let advance = spaceFace.map { spaceAdvance($0) * points($0) } ?? 0
        let spaceFont = spaceFace.map { Font.custom($0, fixedSize: points($0)) }

        var result: [Piece] = []
        func english(_ stretch: String, at start: Int) {
            guard spaceFace != nil else { return result.append(Piece(text: stretch, start: start, font: nil)) }
            var place = start
            for (index, word) in stretch.components(separatedBy: " ").enumerated() {
                if index > 0 {
                    result.append(Piece(text: " ", start: place, font: spaceFont, kern: size * 0.241 - advance))
                    place += 1
                }
                if !word.isEmpty { result.append(Piece(text: word, start: place, font: nil)) }
                place += word.utf16.count
            }
        }
        let string = text as NSString
        var cursor = 0
        // What follows an Arabic word belongs to it, for the system, until an English letter: a list with only
        // commas printed backwards, and an ayah's number stood before its word ("(11:41) مجرىها", 2026-12-30). A
        // left-to-right mark ends the Arabic there.
        func endsArabic(before stretch: String) -> Bool {
            if [",", ";"].contains(stretch.trimmingCharacters(in: .whitespaces)) { return true }
            return stretch.unicodeScalars.first { CharacterSet.alphanumerics.contains($0) }.map(CharacterSet.decimalDigits.contains) ?? false
        }
        for run in runs {
            if run.range.location > cursor {
                let between = string.substring(with: NSRange(location: cursor, length: run.range.location - cursor))
                if cursor > 0, endsArabic(before: between) { result.append(Piece(text: "\u{200E}", font: nil)) }
                english(between, at: cursor)
            }
            // A phrase of two or three words (a root's و ق ي) stays on one line.
            var words = string.substring(with: run.range)
            if (1...2).contains(words.filter { $0 == " " }.count) { words = words.replacingOccurrences(of: " ", with: "\u{00A0}") }
            // A word of Urdu, Persian or Kurdish: the Arabic faces lack its letters, the system's draws all of it.
            result.append(Piece(text: words, start: run.range.location,
                                font: QuranicInline.isForeign(words) ? nil : run.quranic ? quranic : plain))
            cursor = run.range.location + run.range.length
        }
        if cursor < string.length {
            let rest = string.substring(from: cursor)
            if endsArabic(before: rest) { result.append(Piece(text: "\u{200E}", font: nil)) }
            english(rest, at: cursor)
        }
        // The last line can be one word with no space of its own: a space of no width measures it too.
        if spaceFace != nil { result.append(Piece(text: " ", font: spaceFont, kern: -advance)) }
        return result
    }

    /// The stretches of a text that is bold or coloured in places, by where they stand in it.
    private static func stretches(of marked: AttributedString) -> [(range: Range<Int>, attributes: AttributeContainer)] {
        var place = 0
        return marked.runs.map { run in
            let length = String(marked[run.range].characters).utf16.count
            defer { place += length }
            return (place..<place + length, run.attributes)
        }
    }

    /// `piece` in its parts, cut where the text's own bold or colour changes.
    private static func parts(_ piece: Piece, in stretches: [(range: Range<Int>, attributes: AttributeContainer)]) -> [(text: String, attributes: AttributeContainer?)] {
        guard let start = piece.start, !stretches.isEmpty else { return [(piece.text, nil)] }
        let string = piece.text as NSString
        let whole = start..<start + string.length
        return stretches.compactMap { stretch in
            let both = stretch.range.clamped(to: whole)
            guard !both.isEmpty else { return nil }
            return (string.substring(with: NSRange(location: both.lowerBound - start, length: both.count)), stretch.attributes)
        }
    }

    private final class Made { let value: AttributedString; init(_ value: AttributedString) { self.value = value } }
    /// A page of prose is redrawn far more often than it is read: each paragraph is put together once.
    private static let made: NSCache<NSString, Made> = {
        let cache = NSCache<NSString, Made>()
        cache.countLimit = 160
        return cache
    }()

    static func string(_ text: String, marked: AttributedString? = nil, runs: [(range: NSRange, quranic: Bool)], face: String?, size: CGFloat, scale: CGFloat) -> AttributedString {
        let key = "\(face ?? "")|\(size)|\(scale)|\(marked?.hashValue ?? 0)|\(text)" as NSString
        if let hit = made.object(forKey: key) { return hit.value }
        let own = marked.map(stretches) ?? []
        let whole = pieces(text, runs: runs, face: face, size: size, scale: scale).reduce(into: AttributedString()) { whole, piece in
            for cut in parts(piece, in: own) {
                var part = AttributedString(cut.text, attributes: cut.attributes ?? AttributeContainer())
                if let font = piece.font {
                    part.swiftUI.font = font
                    // The Arabic faces have one weight.
                    part.inlinePresentationIntent = nil
                }
                if piece.kern != 0 { part.swiftUI.kern = piece.kern }
                whole += part
            }
        }
        made.setObject(Made(whole), forKey: key)
        return whole
    }

    /// The same as joined `Text`s: before iOS 26 the fonts inside an `AttributedString` were not drawn
    /// (2026-10-27, `Text(quranicInline:)`).
    static func joined(_ text: String, marked: AttributedString? = nil, runs: [(range: NSRange, quranic: Bool)], face: String?, size: CGFloat, scale: CGFloat) -> Text {
        let own = marked.map(stretches) ?? []
        return pieces(text, runs: runs, face: face, size: size, scale: scale).reduce(Text(verbatim: "")) { whole, piece in
            parts(piece, in: own).reduce(whole) { whole, cut in
                var part = Text(verbatim: cut.text)
                if let font = piece.font {
                    part = part.font(font)
                } else if cut.attributes?.inlinePresentationIntent?.contains(.stronglyEmphasized) == true {
                    part = part.bold()
                }
                if let color = cut.attributes?.swiftUI.foregroundColor { part = part.foregroundColor(color) }
                if piece.kern != 0 { part = part.kerning(piece.kern) }
                return whole + part
            }
        }
    }

    private static var advances: [String: CGFloat] = [:]
    private static let lock = NSLock()

    /// The width of a face's space at one point.
    private static func spaceAdvance(_ name: String) -> CGFloat {
        lock.lock()
        defer { lock.unlock() }
        if let known = advances[name] { return known }
        let font = CTFontCreateWithName(name as CFString, 100, nil)
        var character = UniChar(0x20)
        var glyph = CGGlyph(0)
        var advance = CGSize.zero
        if CTFontGetGlyphsForCharacters(font, &character, &glyph, 1) {
            CTFontGetAdvancesForGlyphs(font, .horizontal, &glyph, &advance, 1)
        }
        advances[name] = advance.width / 100
        return advance.width / 100
    }
}

struct AppearanceEnvironmentKey: EnvironmentKey {
    /// For trees no root injects into: previews, and off-tree renders (`ImageRenderer` share cards),
    /// which never inherit the window's environment. Every real root applies
    /// `.appearanceEnvironment()`, and SwiftUI only asks for this when the key is absent.
    ///
    /// Computed, NOT a `static let`: the one-time snapshot froze the accent, theme and faces at their
    /// launch values for every reader below an un-injected root. That is how Al-Adhan and Al-Quran
    /// shipped an accent that only changed after a restart (their roots are per-app files the port
    /// never touches; `check_root_wiring.py` beside `sync_from_islam.sh` now fails the sync on it).
    /// A fresh read is still not LIVE, since nothing invalidates the reader when Settings changes,
    /// so an app root must inject; this only guarantees a fallback reader is right when it renders.
    ///
    /// Stored as an Optional (nil = no root injected) so the injectors can write through
    /// `injectedAppearance`, whose getter never builds the fallback: a key-path write reads the old
    /// value first, and through `appearance` that read built a default snapshot (and tripped the DEBUG
    /// tripwire) on every launch, from the root's own injection (Quality Guide G11).
    static let defaultValue: AppearanceEnvironment? = nil

    /// The fallback for a reader with no root above it (see above).
    static func fallback() -> AppearanceEnvironment {
        #if DEBUG
        AppearanceDefaultTripwire.note()
        #endif
        return AppearanceEnvironment.snapshot(Settings.shared, profile: PerformanceProfile.shared)
    }
}

#if DEBUG
/// Says so, once, when an on-screen tree falls back to the key's default in the app process: the mark
/// of a root (`WindowGroup`, a hand-made `UIHostingController`) that forgot `.appearanceEnvironment()`.
/// Off-tree renders trip it too and are fine; the line names the fix so the difference is obvious.
enum AppearanceDefaultTripwire {
    nonisolated(unsafe) private static var noted = false

    static func note() {
        guard !noted, Settings.isAppProcess else { return }
        noted = true
        NSLog("APPEARANCE ENV default read: a view rendered outside any `.appearanceEnvironment()` root. Expected for ImageRenderer share cards and previews; if the app's chrome ignores accent or theme changes until a restart, the app root is missing `.appearanceEnvironment()`.")
    }
}
#endif

extension EnvironmentValues {
    /// What every reader takes: the injected value, or the fallback for a tree no root reaches.
    var appearance: AppearanceEnvironment {
        get { self[AppearanceEnvironmentKey.self] ?? AppearanceEnvironmentKey.fallback() }
        set { self[AppearanceEnvironmentKey.self] = newValue }
    }

    /// What the injectors write (`.environment(\.injectedAppearance, value)`): the same storage, with
    /// a getter that never builds the fallback, so an injection is not itself a default read.
    var injectedAppearance: AppearanceEnvironment? {
        get { self[AppearanceEnvironmentKey.self] }
        set { self[AppearanceEnvironmentKey.self] = newValue }
    }
}

#if os(iOS) && HAS_QURAN
/// The tajweed colors an ayah quoted in an article wears, as the reader's own signature of them (which rules
/// show, in which colors); empty while they are off in the reader or in Islam Settings.
///
/// An object of its own, observed by the quotes alone. It was a field of `AppearanceEnvironment` until
/// 2026-12-29, and 600 views read that: turning on a color in the Legend redrew every tab, and the reader
/// under the Legend five times over with all its ayahs (Abu: "mad lag turning on reading colors").
final class QuoteTajweedColors: ObservableObject {
    static let shared = QuoteTajweedColors()

    @Published private(set) var signature: String

    private init() { signature = Self.current(Settings.shared) }

    /// Called by `RootAppearance` after a setting that could change it.
    func refresh(_ settings: Settings) {
        let next = Self.current(settings)
        if next != signature { signature = next }
    }

    private static func current(_ settings: Settings) -> String {
        settings.showTajweedColors && settings.quotesShowTajweed ? settings.tajweedCategoryVisibilitySignature : ""
    }
}
#endif

/// The app root's view of `Settings`: the appearance fields above plus `firstLaunch`, re-snapshotted after
/// each Settings publish and republished ONLY when one of them changed.
///
/// The root used to hold `Settings` as an `@StateObject`, so every one of its ~236 publishing fields
/// re-evaluated the window, the tab host and all five mounted tab roots. This object turns that into a
/// publish on the rare change that actually reaches the root (an accent, a theme, a color scheme, the
/// first-launch flag). The refresh is coalesced to one per run-loop turn: `objectWillChange` fires
/// before the write, so the snapshot has to be taken on the next tick anyway.
final class RootAppearance: ObservableObject {
    static let shared = RootAppearance()

    @Published private(set) var environment: AppearanceEnvironment
    @Published private(set) var firstLaunch: Bool
    /// True until the About You question has been answered or skipped (the root's `.aboutYou` stage).
    @Published private(set) var needsAboutYou: Bool
    /// True until the iCloud Backup offer has been taken or declined (the root's `.cloudOffer` stage,
    /// after About You).
    @Published private(set) var needsCloudOffer: Bool
    /// Bumped by `replayLaunch(welcome:)`: the root raises the launch screen again on each bump.
    @Published private(set) var launchReplay = 0
    /// The welcome's pages are being replayed from Settings (Look and Feel): the root shows the splash
    /// after the launch screen as on a first launch, and the pages open on the reader's own settings.
    /// Never saved, and `firstLaunch` is never touched, so a replay left halfway does not come back.
    @Published private(set) var replayingWelcome = false
    /// The replay is the redone welcome, met by someone who had the app before it (`Settings.showsWelcomeToEveryone`).
    private(set) var welcomesBack = false
    /// This launch showed it: the iCloud page after it is talking to someone who had the app already.
    private(set) var returned = false

    /// Settings › Appearance › Look and Feel (Abu, 2026-11-29: "Option to reopen splash and launch
    /// screen"): the launch screen again, then, with `welcome`, the welcome's pages.
    func replayLaunch(welcome: Bool) {
        replayingWelcome = welcome
        welcomesBack = false
        launchReplay += 1
    }

    /// The replayed welcome's last page has gone (`SplashScreen.finishFirstLaunch`).
    func endWelcomeReplay() {
        #if os(iOS) && HAS_ICLOUD_BACKUP
        if welcomesBack {
            Settings.shared.welcomeVersionSeen = Settings.welcomeCurrentVersion
            returned = true
        }
        #endif
        replayingWelcome = false
        welcomesBack = false
    }

    private static func welcomesBack(_ settings: Settings) -> Bool {
        #if os(iOS) && HAS_ICLOUD_BACKUP
        guard Settings.showsWelcomeToEveryone, !settings.firstLaunch else { return false }
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if !arguments.contains("-welcomeEveryone"), arguments.contains("-skipNotificationPrompt") { return false }
        #endif
        return settings.welcomeVersionSeen < Settings.welcomeCurrentVersion
        #else
        return false
        #endif
    }

    private var cancellable: AnyCancellable?
    private var refreshScheduled = false

    private init() {
        let settings = Settings.shared
        environment = AppearanceEnvironment.snapshot(settings, profile: PerformanceProfile.shared)
        firstLaunch = settings.firstLaunch
        needsAboutYou = Self.needsAboutYou(settings)
        needsCloudOffer = Self.needsCloudOffer(settings)
        welcomesBack = Self.welcomesBack(settings)
        replayingWelcome = welcomesBack
        // Re-snapshot when a slice that feeds the snapshot publishes (the chrome, the system flags,
        // the reading faces and sizes): never for a prayer change, a tracker mark or a bookmark, which
        // used to re-run this through the whole-object publish (Performance Guide, section 18).
        let feeds: [any SettingsSlice] = [
            AppearanceSettings.shared, SystemSettings.shared, QuranDisplay.shared,
            HadithSettings.shared, IslamSettings.shared,
        ]
        cancellable = Publishers.MergeMany(feeds.map(\.willChange)).sink { [weak self] _ in self?.scheduleRefresh() }
        ObjectPublishCounter.attach(self, label: "RootAppearance")
    }

    private func scheduleRefresh() {
        guard !refreshScheduled else { return }
        refreshScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.refreshScheduled = false
            self.refresh()
        }
    }

    /// Re-read the inputs and publish what changed. Also called by `AppearanceEnvironmentInjector` on a
    /// performance-profile publish, so a Low Power Mode flip lands in the same snapshot.
    func refresh() {
        let settings = Settings.shared
        let next = AppearanceEnvironment.snapshot(settings, profile: PerformanceProfile.shared)
        if next != environment { environment = next }
        #if os(iOS) && HAS_QURAN
        QuoteTajweedColors.shared.refresh(settings)
        #endif
        if settings.firstLaunch != firstLaunch { firstLaunch = settings.firstLaunch }
        let asks = Self.needsAboutYou(settings)
        if asks != needsAboutYou { needsAboutYou = asks }
        let offers = Self.needsCloudOffer(settings)
        if offers != needsCloudOffer { needsCloudOffer = offers }
    }

    /// Everyone is asked once, including everyone who had the app before the question existed.
    ///
    /// DEBUG: a scripted launch (every headless recipe passes "-skipNotificationPrompt") is never
    /// asked, or each of them would land on a screen it cannot tap past. "-showAboutYou" asks anyway
    /// (it also resets the seen version in `Settings.init`), and wins over the automation marker.
    private static func needsAboutYou(_ settings: Settings) -> Bool {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if !arguments.contains("-showAboutYou"), arguments.contains("-skipNotificationPrompt") { return false }
        #endif
        return settings.aboutYouVersionSeen < Settings.aboutYouCurrentVersion
    }

    /// The iCloud offer follows the same rule (`-showCloudOffer` forces it). iPhone and iPad only,
    /// and Al-Islam only (`HAS_ICLOUD_BACKUP`): the watch has no CloudKit here, and the companion
    /// apps have no iCloud Backup, so for them this is always false.
    private static func needsCloudOffer(_ settings: Settings) -> Bool {
        #if os(iOS) && HAS_ICLOUD_BACKUP
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if !arguments.contains("-showCloudOffer"), arguments.contains("-skipNotificationPrompt") { return false }
        #endif
        return settings.cloudOfferVersionSeen < Settings.cloudOfferCurrentVersion
        #else
        return false
        #endif
    }
}

extension AppearanceEnvironment {
    /// This appearance on the Quran's own ground: everything else (the accent, the glass, the faces) stays the app's.
    func on(_ ground: QuranGround) -> AppearanceEnvironment {
        guard ground != .app else { return self }
        var copy = self
        let colors = Settings.readingThemeColors(ground.rawValue)
        copy.colorScheme = ground.colorScheme
        copy.hasCustomTheme = colors != nil
        copy.themeBackground = colors?.ground
        copy.themeRowBackground = colors?.row
        copy.glassTint = Settings.readingThemeGlassTint(ground.rawValue)
        return copy
    }
}

#if os(iOS)
/// Draws a Quran reader on the Quran's own ground, for the reader alone: written into its environment rather than at
/// the app's root, so its page slides in already on that ground and the tabs behind it never change color. The bars
/// over it follow. Always the same modifiers, whichever ground: a branch here would rebuild the reader and lose its place.
private struct QuranGroundModifier: ViewModifier {
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @Environment(\.appearance) private var appearance
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let ground = QuranGround(rawValue: quranDisplay.quranBackground) ?? .app
        content
            .toolbarColorScheme(ground.colorScheme, for: .navigationBar, .tabBar)
            .environment(\.injectedAppearance, appearance.on(ground))
            .environment(\.colorScheme, ground.colorScheme ?? colorScheme)
            .background(ScreenStyle(scheme: ground.colorScheme).accessibilityHidden(true))
    }
}

/// Sets light or dark on the one pushed screen it stands in, for what SwiftUI's environment does not reach: the page's
/// text view, and the bare ground of Pages and Printed PDF on Light and Dark, which is the screen's own. Without it a
/// dark Quran in a light app was white letters on white.
private struct ScreenStyle: UIViewRepresentable {
    let scheme: ColorScheme?

    func makeUIView(context: Context) -> Probe { Probe() }

    func updateUIView(_ probe: Probe, context: Context) {
        probe.style = scheme.map { $0 == .dark ? .dark : .light } ?? .unspecified
    }

    final class Probe: UIView {
        var style = UIUserInterfaceStyle.unspecified {
            didSet { if style != oldValue { apply() } }
        }

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            isHidden = true
        }

        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            apply()
        }

        private func apply() {
            guard window != nil else { return }
            let screens = sequence(first: self as UIResponder, next: \.next).lazy.compactMap { $0 as? UIViewController }
            // The screen the navigation pushed; never the navigation itself, whose other screens keep the app's look.
            guard let screen = screens.first(where: { $0.parent is UINavigationController }),
                  screen.overrideUserInterfaceStyle != style else { return }
            screen.overrideUserInterfaceStyle = style
        }
    }
}

extension View {
    func onQuranGround() -> some View { modifier(QuranGroundModifier()) }
}
#endif

#if DEBUG
/// `-printChanges` companion: logs WHICH `AppearanceEnvironment` fields differ between consecutive
/// injections ("APPEARANCE ENV changed: ..."), since every view reading `\.appearance` re-evaluates on
/// each change and a launch-time churn there is an app-wide re-render per flip.
enum AppearanceChangeLog {
    private static var last: AppearanceEnvironment?
    private static let enabled = ProcessInfo.processInfo.arguments.contains("-printChanges")

    private static var injections = 0

    static func note(_ next: AppearanceEnvironment) {
        guard enabled else { return }
        injections += 1
        NSLog("APPEARANCE ENV injection %d", injections)
        defer { last = next }
        guard let last else { return }
        guard last != next else { return }
        var changed: [String] = []
        for (before, after) in zip(Mirror(reflecting: last).children, Mirror(reflecting: next).children)
        where String(describing: before.value) != String(describing: after.value) {
            changed.append("\(before.label ?? "?"): \(before.value) -> \(after.value)")
        }
        NSLog("APPEARANCE ENV changed: %@", changed.joined(separator: "; "))
    }
}
#endif

/// Applied once at each app root (and at any secondary `UIHostingController` root, like the achievement
/// banner window): injects the live `AppearanceEnvironment` and asserts the accent + color scheme from it.
struct AppearanceEnvironmentInjector: ViewModifier {
    @ObservedObject private var root = RootAppearance.shared
    @ObservedObject private var profile = PerformanceProfile.shared

    func body(content: Content) -> some View {
        var environment = root.environment
        // Folded here rather than through `RootAppearance.refresh()` so a profile publish and its
        // consequences land in the SAME body pass, with no intermediate frame on the old flags.
        environment.flattenMaterials = profile.shouldFlattenMaterials
        environment.dropShadows = profile.shouldDropShadows
        environment.reduceAnimations = profile.shouldReduceAnimations
        environment.isReducedTier = profile.tier == .reduced
        environment.liquidGlass = AppearanceEnvironment.liquidGlass(Settings.shared, profile: profile)
        environment.rowLiquidGlass = environment.liquidGlass && !profile.shouldPlainRowGlass
        #if DEBUG
        AppearanceChangeLog.note(environment)
        #endif
        return content
            .environment(\.injectedAppearance, environment)
            .accentColor(environment.accent)
            .tint(environment.accent)
            .preferredColorScheme(environment.colorScheme)
    }
}

#if os(iOS)
/// Light or Dark pinned on the app's window. `preferredColorScheme` at the root colors the phone's clock for that
/// scheme too and never asks the page in front: a black clock on the Adhan tab's night sky, for whoever keeps the app on
/// Light. The nil is what lets the page answer, and it has to stand outside `appearanceEnvironment()`, since the root
/// goes by the outermost value; the lists below still say the scheme for the sheets they stand in.
private struct WindowAppearance: ViewModifier {
    @ObservedObject private var root = RootAppearance.shared

    func body(content: Content) -> some View {
        content
            .preferredColorScheme(nil)
            .background(WindowStyle(scheme: root.environment.colorScheme).accessibilityHidden(true))
    }
}

private struct WindowStyle: UIViewRepresentable {
    let scheme: ColorScheme?

    func makeUIView(context: Context) -> Probe {
        let probe = Probe()
        probe.isUserInteractionEnabled = false
        probe.isHidden = true
        return probe
    }

    func updateUIView(_ probe: Probe, context: Context) {
        probe.style = scheme.map { $0 == .dark ? .dark : .light } ?? .unspecified
    }

    final class Probe: UIView {
        var style = UIUserInterfaceStyle.unspecified {
            didSet { if style != oldValue { apply() } }
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            apply()
        }

        private func apply() {
            guard let window, window.overrideUserInterfaceStyle != style else { return }
            window.overrideUserInterfaceStyle = style
        }
    }
}

extension View {
    /// For the app's own root alone, right after `appearanceEnvironment()`. See `WindowAppearance`.
    func windowAppearance() -> some View { modifier(WindowAppearance()) }
}

import ImageIO

/// Large bundled images decoded at the size they are shown, not at their full pixel size.
/// `Image("Phone Wallpaper").resizable()` decoded the whole 1893x4096 asset (31 MB) to paint a
/// 340-point row; the four Wallpapers rows together were ~90 MB of footprint on open, a jetsam
/// candidate on a 3 GB device (Performance Guide, Phase 6 step 4).
///
/// These assets are DATA sets in the catalog, not image sets, on purpose: `UIImage(named:)` plus
/// `preparingThumbnail(of:)` decodes the full bitmap first and keeps it in the named-image cache
/// (measured: +31 MB per wallpaper, thumbnail on top), whereas ImageIO's thumbnail path over the
/// encoded bytes materialises only the thumbnail. The results live in a cost-limited cache so a
/// second visit is instant and the total stays bounded.
enum ImageThumbnails {
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 40 << 20
        return cache
    }()
    private static let aspectLock = NSLock()
    nonisolated(unsafe) private static var aspects: [String: CGFloat] = [:]

    /// A full-width list row in pixels: the screen minus the grouped insets, at the screen's scale.
    /// On the reduced tier (Low Power Mode, a 3 GB-class device) the scale is capped at 2x: a phone
    /// wallpaper thumbnail is 10 MB at 3x and 4.5 MB at 2x, and the preview row is the only place
    /// the difference could show.
    static var rowPixelWidth: CGFloat {
        let screen = UIScreen.main
        let scale = PerformanceProfile.shared.tier == .reduced ? min(screen.scale, 2) : screen.scale
        return (screen.bounds.width - 40) * scale
    }

    private static func key(_ name: String, _ width: CGFloat) -> NSString { "\(name)@\(Int(width))" as NSString }

    private static func source(_ name: String) -> CGImageSource? {
        guard let data = NSDataAsset(name: name)?.data else { return nil }
        return CGImageSourceCreateWithData(data as CFData, nil)
    }

    /// The full asset, decoded on demand (Copy / Save). Not cached: the caller keeps it only as
    /// long as the pasteboard or the photo library needs it.
    static func fullImage(_ name: String) -> UIImage? {
        NSDataAsset(name: name).flatMap { UIImage(data: $0.data) }
    }

    /// width / height from the header, so a placeholder can hold the row's height before the decode.
    static func aspectRatio(_ name: String) -> CGFloat {
        aspectLock.lock(); defer { aspectLock.unlock() }
        if let hit = aspects[name] { return hit }
        var aspect: CGFloat = 1
        if let source = source(name),
           let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let width = properties[kCGImagePropertyPixelWidth] as? CGFloat,
           let height = properties[kCGImagePropertyPixelHeight] as? CGFloat, height > 0 {
            aspect = width / height
        }
        aspects[name] = aspect
        return aspect
    }

    static func cached(_ name: String, maxPixelWidth: CGFloat) -> UIImage? {
        cache.object(forKey: key(name, maxPixelWidth))
    }

    /// The asset at most `maxPixelWidth` pixels wide (aspect kept), decoded off the main thread.
    static func thumbnail(_ name: String, maxPixelWidth: CGFloat) async -> UIImage? {
        if let hit = cached(name, maxPixelWidth: maxPixelWidth) { return hit }
        let image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let source = source(name) else { return nil }
            // The longest side is capped, so scale the cap by the aspect to land on the width.
            let aspect = aspectRatio(name)
            let maxPixel = aspect >= 1 ? maxPixelWidth : maxPixelWidth / aspect
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: Int(maxPixel.rounded(.up)),
            ]
            #if DEBUG
            let before = MemoryFootprint.megabytes
            #endif
            guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
            #if DEBUG
            if RenderCounter.enabled {
                NSLog("THUMB %@ -> %dx%d footprint %.1f -> %.1f MB", name, cgImage.width, cgImage.height, before, MemoryFootprint.megabytes)
            }
            #endif
            return UIImage(cgImage: cgImage)
        }.value
        if let image {
            let cost = Int(image.size.width * image.scale * image.size.height * image.scale * 4)
            cache.setObject(image, forKey: key(name, maxPixelWidth), cost: cost)
        }
        return image
    }
}

/// `Image(name).resizable()` for a large bundled DATA asset (see `ImageThumbnails`): shows the cached
/// thumbnail at once when there is one, otherwise a placeholder with the asset's aspect ratio (so the
/// row keeps its height) until the downsample lands. Add `.aspectRatio` / corner radii / menus
/// exactly as on the `Image` it replaces.
struct DownsampledImage: View {
    let name: String
    let maxPixelWidth: CGFloat
    @State private var image: UIImage?

    init(_ name: String, maxPixelWidth: CGFloat = ImageThumbnails.rowPixelWidth) {
        self.name = name
        self.maxPixelWidth = maxPixelWidth
        _image = State(initialValue: ImageThumbnails.cached(name, maxPixelWidth: maxPixelWidth))
    }

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
            } else {
                Color.clear
                    .aspectRatio(ImageThumbnails.aspectRatio(name), contentMode: .fit)
            }
        }
        .task(id: name) {
            if image == nil {
                image = await ImageThumbnails.thumbnail(name, maxPixelWidth: maxPixelWidth)
            }
        }
    }
}
#else
/// watchOS: the data asset decoded whole (the pre-Phase-6 behaviour), so the shared call sites read
/// the same. `ImageIO` thumbnails are iOS-only here because the watch never lists these screens
/// at a size where the decode matters.
enum ImageThumbnails {
    static func fullImage(_ name: String) -> UIImage? {
        NSDataAsset(name: name).flatMap { UIImage(data: $0.data) }
    }
}

struct DownsampledImage: View {
    let name: String
    init(_ name: String, maxPixelWidth: CGFloat = 0) { self.name = name }
    var body: some View {
        if let image = ImageThumbnails.fullImage(name) {
            Image(uiImage: image).resizable()
        } else {
            Color.clear
        }
    }
}
#endif

/// A drop shadow that disappears on the reduced performance tier. Shadows are offscreen render passes,
/// and the Adhan tab alone stacks a dozen of them on material layers; on A11-A13 hardware under Low
/// Power Mode that is the difference between a smooth and a stuttering scroll. Same signature and
/// default color as `View.shadow`, so a site is a one-word rename.
struct SoftShadow: ViewModifier {
    @Environment(\.appearance) private var appearance

    let color: Color
    let radius: CGFloat
    let x: CGFloat
    let y: CGFloat

    @ViewBuilder
    func body(content: Content) -> some View {
        if appearance.dropShadows {
            content
        } else {
            content.shadow(color: color, radius: radius, x: x, y: y)
        }
    }
}

/// See `settingsDependent()`. The rail reads the accent off the environment: it used to read
/// `Settings.shared.accentColor` with nothing observing it, so an accent change left every rail on
/// the old color until the app restarted (the Settings pages re-render, but a modifier with no
/// changed input is never re-evaluated).
private struct SettingsDependentRail: ViewModifier {
    @Environment(\.appearance) private var appearance

    func body(content: Content) -> some View {
        content
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, WatchMetric.pick(14, watch: 9))
            .padding(.vertical, WatchMetric.pick(4, watch: 2))
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(appearance.accent.opacity(0.55))
                    .frame(width: 3)
                    .padding(.vertical, 2)
            }
    }
}

extension View {
    /// See `AppearanceEnvironmentInjector`.
    func appearanceEnvironment() -> some View {
        modifier(AppearanceEnvironmentInjector())
    }

    /// Marks a setting that only exists because the setting above it is on.
    ///
    /// A dependent switch shown flush with its parent reads as a peer, and a reader hunting for why
    /// it vanished has nothing to look at. One step of indentation plus a thin accent rail on the
    /// leading edge says "this belongs to the row above" without a second header or a nested box.
    /// Used for the word-by-word lines, Hide Arabic Dots under Hide Tashkeel, the nagging schedule
    /// under Nagging Mode, and their kin. Vertically fixed so a caption wraps instead of truncating
    /// when the row animates in.
    func settingsDependent() -> some View {
        modifier(SettingsDependentRail())
    }

    /// `.shadow(...)` that the reduced performance tier skips. See `SoftShadow`.
    func softShadow(color: Color = Color(.sRGBLinear, white: 0, opacity: 0.33), radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> some View {
        modifier(SoftShadow(color: color, radius: radius, x: x, y: y))
    }
}

// MARK: - Apple Music-style bar minimization
//
// The system tab bar minimizes natively on iOS 26 (`tabBarMinimizeBehavior`); the app's custom glass bars
// mimic it by watching scroll direction (iOS 18+) and shrinking while the user scrolls down, re-expanding
// on scroll-up or at the top. Everything below no-ops on older OSes and on watchOS.

/// What the collapse watcher reads from the scroll geometry each change.
struct ScrollCollapseMetrics: Equatable {
    let offset: CGFloat
    let distanceFromBottom: CGFloat
}

/// A paragraph of body prose the iPhone reader can drag-select, the way Apple News lets you highlight
/// part of an article rather than all of it or none.
///
/// Declared here rather than beside `SelectableProse` (Helpers/SelectableText.swift, iPhone-only) so
/// views shared with the Watch app - the qiraat biographies, the credits - can use it too. watchOS has
/// no text selection and simply gets the plain `Text` it always had.
struct ProseText: View {
    let text: String
    var secondary: Bool = false

    var body: some View {
        #if os(iOS)
        SelectableProse(text: text, secondary: secondary)
        #else
        Text(text)
            .font(.prose)
            .foregroundColor(secondary ? .secondary : .primary)
            .fixedSize(horizontal: false, vertical: true)
        #endif
    }
}

/// Whether the custom bottom bars shrink while their list scrolls down (the Apple Music look). OFF
/// since 4.6.0: `minimizedBarStyle` and `collapsibleBarRow` draw nothing different, so with this off
/// `collapseBarsOnScroll` does not watch the scroll at all.
///
/// It used to keep watching, and wrote the screen's `barsCollapsed` on every change of direction for
/// a look nobody could see. That write is `@State` of the WHOLE screen, so each one ran the screen's
/// body again in the middle of a scroll (measured 2026-11-17 on the Quran tab: six runs in under
/// two seconds around one turn, 114 row builders each in list mode), and on the surah grid a run
/// after new rows had scrolled in made the List throw its off-screen rows away (see `OneRow`).
///
/// Before turning this back on: the flag should live in a small model that only the BARS observe
/// (as `ScrollProgressModel` does for the progress bar), not in the screen's own state.
enum BarShrink {
    static let isOn = false
}

extension View {
    /// Watches this scroll view's direction and drives `collapsed`: true while scrolling down, false on
    /// scroll-up or near either END of the content. Attach to the `List`/`ScrollView` whose bars should
    /// minimize. iOS 18+; on earlier OSes `collapsed` simply never becomes true. Nothing is watched
    /// and `collapsed` stays false while the shrink is off (`BarShrink.isOn`).
    @ViewBuilder
    func collapseBarsOnScroll(_ collapsed: Binding<Bool>) -> some View {
        #if os(iOS)
        if !BarShrink.isOn {
            self
        } else if #available(iOS 18.0, *) {
            self.onScrollGeometryChange(for: ScrollCollapseMetrics.self) { geometry in
                ScrollCollapseMetrics(
                    offset: geometry.contentOffset.y + geometry.contentInsets.top,
                    distanceFromBottom: geometry.contentSize.height + geometry.contentInsets.bottom
                        - (geometry.contentOffset.y + geometry.containerSize.height)
                )
            } action: { oldValue, newValue in
                // Near the top OR the bottom the bars always expand, and no further toggling happens there.
                // The bottom half of this matters doubly: collapsing/expanding a bar CHANGES the bottom
                // inset, which re-fires this watcher - near the end of a surah that fed back into an
                // oscillation of collapse/expand springs (the end-of-surah lag). Inside the end zones the
                // early return breaks the loop.
                if newValue.offset <= 24 || newValue.distanceFromBottom <= 140 {
                    if collapsed.wrappedValue {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                            collapsed.wrappedValue = false
                        }
                    }
                    return
                }
                let delta = newValue.offset - oldValue.offset
                // Jitter gate: ignore sub-2pt wobble (bounce, precision) so the bars don't flicker.
                guard abs(delta) > 2 else { return }
                let shouldCollapse = delta > 0
                if shouldCollapse != collapsed.wrappedValue {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        collapsed.wrappedValue = shouldCollapse
                    }
                }
            }
        } else {
            self
        }
        #else
        self
        #endif
    }

    /// Streams this scroll view's TRUE scroll progress (0...1 of the scrollable span) into `update`,
    /// or nil when the content fits the viewport and there is nothing to measure. iOS 18+ (same
    /// mechanism as `collapseBarsOnScroll`); on earlier OSes `update` is simply never called, so the
    /// consumer keeps whatever coarser fallback it has. Built for the reader's top progress bar: the
    /// ayah-anchor fill only moves when the TOP-visible ayah changes, which on a surah of a page or
    /// two meant sitting at ~25% and then snapping to 100% at the footer (user report).
    @ViewBuilder
    func trackScrollFraction(_ update: @escaping (Double?) -> Void) -> some View {
        #if os(iOS)
        if #available(iOS 18.0, *) {
            self.onScrollGeometryChange(for: Double.self) { geometry in
                // Same adjusted-offset convention as `collapseBarsOnScroll`: 0 at rest at the top,
                // and the span ends where `distanceFromBottom` reaches 0.
                let span = geometry.contentSize.height + geometry.contentInsets.top
                    + geometry.contentInsets.bottom - geometry.containerSize.height
                guard span > 1 else { return -1 }
                let offset = geometry.contentOffset.y + geometry.contentInsets.top
                return min(max(offset / span, 0), 1)
            } action: { _, newValue in
                update(newValue < 0 ? nil : newValue)
            }
        } else {
            self
        }
        #else
        self
        #endif
    }

    /// Drives `active` true while the user's finger is on this scroll view (including a still hold that
    /// hasn't moved it - `.tracking`) or while their flick is still coasting (`.decelerating`). Programmatic
    /// scrolls (`.animating`) don't count: they're ours, not the user's. iOS 18+, same pattern as
    /// `collapseBarsOnScroll`; on earlier OSes `active` simply never becomes true.
    @ViewBuilder
    func trackUserScrollTouch(_ active: Binding<Bool>) -> some View {
        #if os(iOS)
        if #available(iOS 18.0, *) {
            self.onScrollPhaseChange { _, newPhase in
                let touching: Bool
                switch newPhase {
                case .tracking, .interacting, .decelerating: touching = true
                default: touching = false
                }
                if active.wrappedValue != touching {
                    active.wrappedValue = touching
                }
            }
        } else {
            self
        }
        #else
        self
        #endif
    }

    /// The minimized look for a custom glass bar: scaled toward its bottom edge and slightly faded, the same
    /// visual language as the iOS 26 minimized tab bar. Pair with `collapsibleBarRow` for the bar's
    /// secondary rows.
    ///
    /// CURRENTLY OFF: the bars keep full size while scrolling. To bring the shrink back, uncomment the
    /// three modifiers below (0.75 is the agreed minimized scale) and turn `BarShrink.isOn` on, after
    /// reading its note.
    func minimizedBarStyle(_ collapsed: Bool) -> some View {
        self
            // .scaleEffect(collapsed ? 0.75 : 1, anchor: .bottom)
            // .opacity(collapsed ? 0.65 : 1)
            // .animation(.spring(response: 0.35, dampingFraction: 0.85), value: collapsed)
    }

    /// Collapses a bar's secondary row (font pickers, sliders) without unmounting it. Liquid Glass
    /// surfaces cannot participate in view insertion/removal transitions - mid-flight they snapshot as
    /// black boxes, which is exactly the blocky black flash that appeared when scrolling up re-expanded
    /// a minimized bar. So the row is never inserted or removed: it stays mounted and simply loses its
    /// height, opacity, and hit-testing while the bar is minimized. No transition, no snapshot, no flash.
    ///
    /// CURRENTLY OFF alongside `minimizedBarStyle`: with the shrink disabled the secondary rows stay
    /// visible too. Uncomment the modifiers below to restore the collapse.
    func collapsibleBarRow(_ collapsed: Bool) -> some View {
        self
            // .frame(height: collapsed ? 0 : nil)
            // .clipped()
            // .opacity(collapsed ? 0 : 1)
            // The row appears and disappears with NO animation of its own: the glass picker snaps in and
            // out while the bar's scale/fade (minimizedBarStyle) provides the motion. `nil` here overrides
            // the ambient `withAnimation` the scroll watcher wraps the state change in.
            // .animation(nil, value: collapsed)
            // .allowsHitTesting(!collapsed)
    }
}

#if os(iOS)
/// The navigation container for a SHEET: `NavigationStack` on iOS 16 and later, a stack-style
/// `NavigationView` on iOS 15. Sheets that open straight onto a sub-screen (the Adhan settings on
/// Traveling Mode or Prayer Calculation) push through `navigationDestination(isPresented:)`, which
/// only a `NavigationStack` honours; a legacy `NavigationLink(isActive:)` that is already true when a
/// `NavigationView` mounts never pushes at all (2026-09-05, seen on iOS 26).
///
/// It also carries the sheet's Now Playing bar. A safe-area inset applied OUTSIDE a `NavigationStack` /
/// `NavigationView` never reaches the scroll view inside it, so the bar the sheet host
/// (`SheetPresentationModifier`) drew around the container floated over the content: the ayah actions
/// sheet scrolled its last row of topic chips under the player with no way to bring it out (Abu,
/// 2026-10-28: "when I scroll down in a sheet it doesn't seem to be a safe area inset, it seems to cut off
/// stuff"; the tafsir sheet only looked fine because its search bar happens to sit at the foot of its own
/// stack). So the root screen draws the bar as its OWN bottom bar (`sheetNowPlayingBar()`), the way every
/// list already does, and claims it, so the host draws none.
///
/// Since 2026-11-01 the container itself draws the bar, UNDER the navigation stack as a sibling, so the
/// stack ends above the player on every screen it shows, the root and every screen pushed from it.
/// The per-screen bar (`sheetNowPlayingBar()`) and the lists' own (`ConditionalListStyle`) reached the
/// root only: a screen pushed inside the sheet had neither, the host drew its copy outside the stack,
/// and that copy floated over the pushed screen's rows with no way to scroll them out (Abu, with the
/// Legend's Waqf lesson open under a recitation: "it gets cut off, it's not a safe area inset"). Inside
/// this container those two stand down (`nowPlayingBarByContainer`); outside one they draw as before.
///
/// Since 2026-11-16 a screen with its own bottom bar (a search field, a composer) takes the player back:
/// drawn under the whole stack, the player sat BELOW the screen's search bar (Abu, with the tafsir and
/// About this Surah sheets open under a recitation: "always have searchbar at the bottom and now playing
/// view at the top"). The bottom bar (`adaptiveSafeArea(edge: .bottom)`) draws the player at its own
/// top and claims it in `SheetNowPlayingClaims`; while any screen on screen holds a claim, the
/// container draws none.
struct SheetNavigationContainer<Content: View>: View {
    private let content: () -> Content
    @Environment(\.nowPlayingInSheet) private var inSheet
    @ObservedObject private var playback = PlaybackVisibility.shared
    @StateObject private var claims = SheetNowPlayingClaims()

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
        PageOpening.watch()
    }

    var body: some View {
        VStack(spacing: 0) {
            stack
                // Only in a sheet: outside one the screens and lists inside keep drawing their own.
                .environment(\.nowPlayingBarByContainer, inSheet)
                .environment(\.sheetNowPlayingClaims, inSheet ? claims : nil)

            if inSheet, claims.isEmpty, playback.showsBar, let bar = playback.barContent {
                NowPlayingBarStack(bar: bar, shown: playback.showsBar)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut, value: playback.showsBar)
        .animation(.easeInOut, value: claims.isEmpty)
        // This container manages the bar: the sheet host around it draws none.
        .preference(key: NowPlayingBarProvidedKey.self, value: inSheet)
    }

    @ViewBuilder
    private var stack: some View {
        if #available(iOS 16.0, *) {
            NavigationStack { content().sheetNowPlayingBar() }
        } else {
            NavigationView { content().sheetNowPlayingBar() }
                .navigationViewStyle(.stack)
        }
    }
}

extension View {
    /// The Now Playing bar as this screen's own bottom bar while it sits in a sheet: for a sheet's root
    /// screen (`SheetNavigationContainer` applies it) and for every non-list screen PUSHED inside a sheet,
    /// which the root's bar never reaches either (each pushed screen is its own safe-area world). Lists
    /// carry the same bar through `applyConditionalListStyle`. Inert outside a sheet, so a screen that is
    /// pushed on a tab as well as in a sheet takes it unconditionally.
    func sheetNowPlayingBar() -> some View {
        modifier(SheetNowPlayingBar())
    }
}

/// See `sheetNowPlayingBar()`. Draws the bar as a plain safe-area INSET, so the screen's content ends
/// above the player, unless something inside already does (a list, or a nested screen with this
/// modifier), and reports it through `NowPlayingBarProvidedKey`, which stands the sheet host's own copy
/// down.
///
/// An inset, not a `safeAreaBar` (2026-11-01). The iOS 26 bar lets the text scroll under the player
/// behind a scroll-edge fade, and that fade never showed inside a sheet: the rows ran under the player
/// in full ink and the last ones peeked out below it (Abu: "it gets cut off, it's not a safe area
/// inset"). `spacing: 0`, as the bar had: `NowPlayingBarStack` carries its own cushion.
private struct SheetNowPlayingBar: ViewModifier {
    @Environment(\.nowPlayingInSheet) private var inSheet
    /// Inside a `SheetNavigationContainer`, which draws the bar under its stack for every screen.
    @Environment(\.nowPlayingBarByContainer) private var byContainer
    @ObservedObject private var playback = PlaybackVisibility.shared
    @State private var innerDrawsNowPlaying = false

    func body(content: Content) -> some View {
        content
            .onPreferenceChange(NowPlayingBarProvidedKey.self) { innerDrawsNowPlaying = $0 }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if inSheet, !byContainer, !innerDrawsNowPlaying, playback.showsBar, let bar = playback.barContent {
                    NowPlayingBarStack(bar: bar, shown: playback.showsBar)
                }
            }
            .preference(key: NowPlayingBarProvidedKey.self, value: inSheet)
    }
}

/// The screens of a `SheetNavigationContainer` whose own bottom bar is drawing the Now Playing bar right
/// now (see `SheetBottomBarPlayer`). Each bar claims on appear and lets go on disappear, so a screen
/// pushed over one without a bar of its own gets the container's copy back.
final class SheetNowPlayingClaims: ObservableObject {
    @Published private var claimed: Set<UUID> = []

    var isEmpty: Bool { claimed.isEmpty }

    func contains(_ id: UUID) -> Bool { claimed.contains(id) }

    func claim(_ id: UUID) {
        guard !claimed.contains(id) else { return }
        claimed.insert(id)
    }

    func release(_ id: UUID) {
        guard claimed.contains(id) else { return }
        claimed.remove(id)
    }
}

private struct SheetNowPlayingClaimsKey: EnvironmentKey {
    static let defaultValue: SheetNowPlayingClaims? = nil
}

extension EnvironmentValues {
    /// The claims of the `SheetNavigationContainer` around this view, in a sheet only.
    var sheetNowPlayingClaims: SheetNowPlayingClaims? {
        get { self[SheetNowPlayingClaimsKey.self] }
        set { self[SheetNowPlayingClaimsKey.self] = newValue }
    }
}

/// Set by a bottom bar that hosts the sheet's Now Playing bar, so a bottom bar applied OUTSIDE it on the
/// same screen (lower on screen: bottom insets stack outward) stands down. The player rides the top of
/// the screen's bottom stack, never between two of its bars.
struct SheetBottomBarHostsPlayerKey: PreferenceKey {
    static var defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// A screen's bottom bar in a sheet: the Now Playing bar on top, then the bar itself, so the search
/// field (or composer) sits at the very bottom and the player above it, as on the tabs. Inert outside a
/// `SheetNavigationContainer` in a sheet: there the lists and screens keep drawing the player themselves.
struct SheetBottomBarPlayer<Bar: View>: View {
    /// A bottom bar further in (higher on screen) already hosts it.
    let standsDown: Bool
    let bar: Bar

    @Environment(\.sheetNowPlayingClaims) private var claims

    var body: some View {
        if let claims {
            ClaimingStack(claims: claims, standsDown: standsDown, bar: bar)
        } else {
            bar
        }
    }

    private struct ClaimingStack: View {
        @ObservedObject var claims: SheetNowPlayingClaims
        let standsDown: Bool
        let bar: Bar

        @ObservedObject private var playback = PlaybackVisibility.shared
        @State private var id = UUID()
        @State private var isVisible = false

        var body: some View {
            VStack(spacing: 0) {
                // Drawn once the claim has landed, so the container's copy and this one never show together.
                if claims.contains(id), playback.showsBar, let content = playback.barContent {
                    NowPlayingBarStack(bar: content, shown: playback.showsBar)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                bar
            }
            .animation(.easeInOut, value: playback.showsBar)
            .onAppear {
                isVisible = true
                update(standsDown: standsDown)
            }
            .onDisappear {
                isVisible = false
                claims.release(id)
            }
            // The new value is the parameter. The closure is the one made BEFORE the change, so `standsDown`
            // read off the view inside it is the old one: until 2026-12-24 this bar claimed the player at
            // the moment a bar further in took it, and let go of it when that bar went.
            .onChange(of: standsDown) { update(standsDown: $0) }
        }

        private func update(standsDown: Bool) {
            if isVisible, !standsDown {
                claims.claim(id)
            } else {
                claims.release(id)
            }
        }
    }
}
#endif

/// `safeAreaBar` (the scroll-edge effect under a floating bar) on iOS 26, a plain `safeAreaInset`
/// on earlier systems.
///
/// The branch is on the OS ONLY, never on `appearance.liquidGlass`. It used to switch to
/// `safeAreaInset` under the Classic Look, and that flip (the toggle itself, or Low Power Mode
/// with the automatic rule on) swapped the modifier around the List, which recreated the List and
/// scrolled every screen back to the top; the Adhan tab, with no bottom bar, was the one screen
/// that kept its place. A constant modifier chain keeps the List's identity, so a look change is
/// now a restyle, not a reset. The bar's pills still follow the Classic Look through
/// `conditionalGlassEffect`; the scroll-edge treatment under a BOTTOM bar is the hard style in both
/// looks since 2026-11-22 (`groundsBar`, and the reason in `placed`), and a top bar's stays the
/// system's choice.
///
/// `spacing` is the pre-26 `safeAreaInset` spacing between the bar and what sits above it. Its
/// default there is 8pt, while `safeAreaBar` adds none, so a screen that stacks a second bar above
/// this one (the surah reader's legend row, the Quran tab's mini player) read 16pt between the two
/// on iOS 18 against 8pt on iOS 26. Those screens pass 0; a lone bar keeps the default clearance.
///
/// A BOTTOM bar in a sheet also carries the Now Playing bar above itself (`SheetBottomBarPlayer`), so a
/// sheet's search field sits under the player, never over it (2026-11-16). `edge` is a constant per call
/// site, so the branch never swaps under a mounted screen.
struct AdaptiveSafeArea<InsetContent: View>: ViewModifier {
    let edge: VerticalEdge
    var spacing: CGFloat? = nil
    /// iOS 26, a BOTTOM bar only: the rows end in the system's blurred ground behind the bar (the
    /// hard scroll-edge style, see `placed`). False for a bar that floats over a page that should keep
    /// showing around it (the Tasbih counter, the Masjid Locator): a plain `safeAreaInset`, never a
    /// `safeAreaBar`, so no blurred band is drawn behind it on any version (in a sheet the page still
    /// ends above it, see `body`).
    var groundsBar: Bool = true
    let inset: InsetContent

    #if os(iOS)
    /// A bottom bar applied further in on this screen already hosts the sheet's player.
    @State private var innerBarHostsPlayer = false
    /// Set only under a `SheetNavigationContainer` in a sheet; constant for a mounted screen.
    @Environment(\.sheetNowPlayingClaims) private var sheetClaims
    #endif

    @ViewBuilder
    func body(content: Content) -> some View {
        #if os(iOS)
        if edge == .bottom {
            let base = content.onPreferenceChange(SheetBottomBarHostsPlayerKey.self) { innerBarHostsPlayer = $0 }
            let bar = SheetBottomBarPlayer(standsDown: innerBarHostsPlayer, bar: inset).heldToReadingColumn()
            Group {
                if !groundsBar, sheetClaims == nil {
                    // A bar that floats over the page (the Masjid Locator's button and card, the
                    // Tasbih counter) is a plain inset: no scroll-edge blur behind it. On iOS 27 a
                    // `safeAreaBar` draws its blurred ground even left on `.automatic`, so the Masjid
                    // Locator's location button sat in a blurred band the width of the screen (Abu,
                    // 2026-12-12: "the location button has blur behind it taking up the whole row
                    // ... rather than it just floating by itself"). Not in a sheet: there the page
                    // still ends above its bar (below), because the Select Location sheet's map,
                    // run under its card through a plain inset, never drew a tile (measured on the
                    // iOS 27 simulator, 2026-12-12).
                    base.safeAreaInset(edge: edge, spacing: spacing) { bar }
                } else if sheetClaims != nil {
                    // In a sheet the screen ENDS above its bars, as it did above the player the
                    // container drew under the stack. A bar the rows scroll under shows them in full
                    // ink there, between the player and the field and under both: iOS 26's
                    // scroll-edge fade never draws inside a sheet (2026-11-01, measured again 11-16).
                    // The bar stands on the page's own ground. With none, a half-height sheet's glass showed
                    // through there, and the search field sat in a band of whatever lay behind the sheet: pink
                    // under a sunset in Prayer Calculation (2026-12-30).
                    VStack(spacing: 0) {
                        base
                        bar
                            .frame(maxWidth: .infinity)
                            .background { if groundsBar { PageGround().ignoresSafeArea() } }
                    }
                } else {
                    placed(base, bar)
                }
            }
            .preference(key: SheetBottomBarHostsPlayerKey.self, value: true)
        } else {
            placed(content, inset.heldToReadingColumn())
        }
        #else
        content.safeAreaInset(edge: edge, spacing: spacing) { inset }
        #endif
    }

    #if os(iOS)
    @ViewBuilder
    private func placed<Base: View, Bar: View>(_ base: Base, _ bar: Bar) -> some View {
        if #available(iOS 26.0, *) {
            if edge == .bottom, groundsBar {
                // The HARD scroll-edge style under a bottom bar: the rows end in a blurred ground
                // behind the bar instead of showing through it. Left to `.automatic`, the system
                // draws that ground only when a bar holds text outside glass, which is the Classic
                // Look and never Liquid Glass. So with glass on, the Quran tab's surah tiles stood in
                // full ink behind the search field ("Al-Fatihah The Opener" under "Search") and
                // between it and the tab bar, while the Classic Look's bar on the same screen was
                // clean (Abu, 2026-11-22: "I kind of like how it looks like with classic mode"; that
                // the bars were part of it is the session's reading, not his words). `.soft` was tried
                // too: it fades the rows only near the screen's edge, and the sort row and the search
                // field of a three-row stack still had text behind them. Both looks take this now;
                // `edge` and `groundsBar` are constants per call site, so the branch never swaps
                // under a mounted screen.
                base.safeAreaBar(edge: edge) { bar }
                    .scrollEdgeEffectStyle(.hard, for: .bottom)
            } else {
                base.safeAreaBar(edge: edge) { bar }
            }
        } else {
            base.safeAreaInset(edge: edge, spacing: spacing) { bar }
        }
    }
    #endif
}

#if os(iOS)
/// A list's Now Playing inset: the plain inset on a tab screen and in a sheet alike since 2026-11-01
/// (a sheet used the iOS 26 `safeAreaBar`, whose scroll-edge fade never showed there: see
/// `SheetNowPlayingBar`). In a sheet the inset keeps no spacing, as the bar kept none, so the sheet's
/// screens all sit the same distance over the player. `inSheet` never changes for a mounted list, so
/// the branch never swaps under it.
struct NowPlayingListInset<Bar: View>: ViewModifier {
    let inSheet: Bool
    @ViewBuilder let bar: () -> Bar

    @ViewBuilder
    func body(content: Content) -> some View {
        if inSheet {
            content.safeAreaInset(edge: .bottom, spacing: 0) { bar() }
        } else {
            content.safeAreaInset(edge: .bottom) { bar() }
        }
    }
}

/// The Now Playing bar as every bottom inset lays it out: the player, its side margins, the cushion
/// under it and a ground that takes touches. One copy for the lists (`ConditionalListStyle`), the sheet
/// host (`SheetPresentationModifier`) and the sheet screens (`sheetNowPlayingBar()`), so the three
/// never drift apart.
struct NowPlayingBarStack: View {
    let bar: () -> AnyView
    /// The visibility the bar animates on.
    let shown: Bool

    var body: some View {
        VStack(spacing: SafeAreaInsetVStackSpacing.standard) {
            bar()
        }
        .padding(.horizontal, 24)
        .heldToReadingColumn()
        .padding(.bottom, BottomBarCushion.standard)
        .background(Color.white.opacity(0.00001))
        .animation(.easeInOut, value: shown)
    }
}
#endif

#if os(watchOS)
/// `tabRootTitle`'s words on the clock's line: 27.5 pt over the page's top, which is where the system
/// centers the clock. A search field pulled down pushes the page's top down under it, so the title
/// measures from where that top rests rather than from where it is. A page still being laid out
/// reports 0 (the Adhan tab did under the launch cover, and its title then stood off the screen for
/// good), so a top above the clock's own line is never taken for the resting one.
private struct WatchClockLineTitle: View {
    let title: LocalizedStringKey
    @State private var restingTop: CGFloat?
    @Environment(\.layoutDirection) private var layoutDirection

    /// Whether the watch's own language runs right to left. The clock follows that one, the page the
    /// app's, and the two differ when only the app was set to Arabic or Urdu.
    static let watchRunsRightToLeft: Bool = {
        let languages = CFPreferencesCopyValue("AppleLanguages" as CFString, kCFPreferencesAnyApplication,
                                               kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? [String]
        guard let code = languages?.first?.split(whereSeparator: { $0 == "-" || $0 == "_" }).first else { return false }
        // A list, not `Locale.Language.characterDirection`: that loads the system's language library,
        // 50 ms of the launch for a question with ten answers.
        return ["ar", "he", "iw", "fa", "ur", "ps", "sd", "ug", "yi", "dv", "ckb"].contains(String(code))
    }()

    /// The side the clock is not on.
    private var side: Alignment {
        (layoutDirection == .rightToLeft) == Self.watchRunsRightToLeft ? .leading : .trailing
    }

    /// The smallest watch's page rests at 32.5.
    private static let highestRest: CGFloat = 25

    private func rest(_ top: CGFloat) {
        guard top >= Self.highestRest else { return }
        restingTop = min(restingTop ?? top, top)
    }

    var body: some View {
        GeometryReader { page in
            let top = page.frame(in: .global).minY
            Text(title)
                .font(.headline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(height: 20)
                .padding(.horizontal, 14)
                .frame(width: page.size.width, alignment: side)
                .offset(y: min(restingTop ?? top, top) - top - 27.5)
                .onAppear { rest(top) }
                .onChange(of: top) { rest($0) }
        }
        .allowsHitTesting(false)
        .accessibilityAddTraits(.isHeader)
    }
}
#endif

extension View {
    /// A tab root's title. On the phone it is the navigation title it always was. On the watch it
    /// stands small at the leading end of the clock's own line, so the tab's content starts where the
    /// large title used to: that title and its line were a fifth of the first screen (2026-12-15).
    @ViewBuilder
    func tabRootTitle(_ title: LocalizedStringKey) -> some View {
        #if os(watchOS)
        if #available(watchOS 26.0, *) {
            self
                .navigationTitle("")
                .navigationBarTitleDisplayMode(.inline)
                .overlay(alignment: .topLeading) { WatchClockLineTitle(title: title) }
        } else if #available(watchOS 10.0, *) {
            // The bar's own leading slot: before watchOS 26 the bar blurs what lies under it, and a
            // page with a search field counts as scrolled from the start, so the Quran tab's drawn
            // title was a smudge. Its other slot when the app and the watch run opposite ways, because
            // the clock then stands in the leading one.
            toolbar {
                ToolbarItem(placement: AppLanguage.isArabicScript == WatchClockLineTitle.watchRunsRightToLeft
                            ? .topBarLeading : .topBarTrailing) {
                    Text(title)
                        .font(.headline)
                        .foregroundColor(.secondary)
                        .fixedSize()
                        .accessibilityAddTraits(.isHeader)
                }
            }
        } else {
            navigationTitle(title)
        }
        #else
        navigationTitle(title)
        #endif
    }

    /// A List row that stands on the page itself on the watch: no card, and no more room than its words
    /// (the reader's opening line, its page marks). Its List sets `.watchShortRows()`, or the row is
    /// still `WatchScreen.minRowHeight` tall. Nothing on the phone.
    @ViewBuilder
    func watchBareRow(vertical: CGFloat = 0) -> some View {
        #if os(watchOS)
        listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: vertical, leading: 4, bottom: vertical, trailing: 4))
        #else
        self
        #endif
    }

    /// On a watch List: its rows may be as short as their words (`watchBareRow`). Innermost wins, so it
    /// goes before `applyConditionalListStyle`.
    @ViewBuilder
    func watchShortRows() -> some View {
        #if os(watchOS)
        environment(\.defaultMinListRowHeight, 1)
        #else
        self
        #endif
    }

    /// A List row's insets on the watch alone, where the system's are as deep as a line of text.
    @ViewBuilder
    func watchRowInsets(_ insets: EdgeInsets) -> some View {
        #if os(watchOS)
        listRowInsets(insets)
        #else
        self
        #endif
    }

    func adaptiveSafeArea<InsetContent: View>(
        edge: VerticalEdge,
        spacing: CGFloat? = nil,
        groundsBar: Bool = true,
        @ViewBuilder content: () -> InsetContent
    ) -> some View {
        modifier(AdaptiveSafeArea(edge: edge, spacing: spacing, groundsBar: groundsBar, inset: content()))
    }

    /// `readingWidth`: the rows keep to a centered 840 pt column on wide layouts (`ReadingColumnMargins`).
    /// Every list since 2026-12-15; only the reading lists asked for it before, and a settings row on a
    /// 13-inch iPad ran 1,000 pt from its name to its value. False is for a screen that lays out the
    /// width itself (the Adhan tab's two columns).
    /// `followsListViewLive`: restyle at once when "Default List View" flips. Only the screen that
    /// holds that switch wants it; every other List keeps the style it opened with (see
    /// `ConditionalListStyle.latchedDefaultView`).
    func applyConditionalListStyle(disableNowPlayingInset: Bool = false, topContentMargin: CGFloat = 0,
                                   readingWidth: Bool = true, followsListViewLive: Bool = false,
                                   file: StaticString = #fileID, line: UInt = #line) -> some View {
        PageOpening.watch()
        return modifier(ConditionalListStyle(disableNowPlayingInset: disableNowPlayingInset, topContentMargin: topContentMargin,
                                      readingWidth: readingWidth, followsListViewLive: followsListViewLive, file: file, line: line))
    }


    /// `applyConditionalListStyle()` plus text selection, for the app's ARTICLE screens - the Islam
    /// tab's explainers, the tajweed topics, the how-to guides, the qiraat biographies.
    ///
    /// This is the cheap, broad half of making the app's prose selectable: it costs nothing, changes
    /// no rendering, and gives every paragraph on the screen at least a long-press "Copy". The
    /// passages worth quoting precisely use `SelectableProse` (Helpers/SelectableText.swift) on top
    /// of it, which is what actually allows a partial highlight inside a List - see the note there
    /// for why the modifier alone can't. SwiftUI doesn't apply text selection to text inside
    /// controls, so rows that are navigation links or buttons keep behaving as taps.
    ///
    /// It also carries the search's landing: a page opened from an article search result arrives with
    /// `articleScrollTarget` set to a section heading, and the list scrolls to that `ArticleHeader`
    /// as it appears (see IslamSearch.swift).
    ///
    /// `article` is the page's catalog id ("ShahadahView") for the Pillars & Beliefs and How-to pages:
    /// it puts the page's own search bar at the foot (`ArticleSearchChrome`), which finds the page's
    /// sections and scrolls to them. Pages outside the catalog (the tajweed topics, the qiraat
    /// biographies) have no searchable text and leave it nil.
    ///
    /// `fallback` is a generated page's own sections (`IslamArticle.generated`) for an `article` id the
    /// corpus does not carry (a prophecy, a prophet's sign): the bar scans those instead, and a hit
    /// scrolls to the same `ArticleHeader` heading.
    ///
    /// `pageSearch` false keeps the Share and AI an `article` id brings but leaves out the search bar at
    /// the foot.
    ///
    /// `kind` `.page` is a translated page the corpus carries in English (the Tajweed Foundations
    /// pages, Abu, 2026-11-24: "add a search bar to those pages with no search bar"): its bar reads
    /// the page in the reader's language (`IslamArticle.translatedForSearch`) and finds only on it.
    func selectableArticleList(article: String? = nil, fallback: IslamArticle? = nil,
                               disableNowPlayingInset: Bool = false, topContentMargin: CGFloat = 0,
                               pageSearch: Bool = true, kind: ArticleSearchKind = .article) -> some View {
        PageOpening.watch()
        return modifier(SelectableArticleList(article: article, fallback: fallback,
                                       disableNowPlayingInset: disableNowPlayingInset,
                                       topContentMargin: topContentMargin, pageSearch: pageSearch, kind: kind))
    }

    #if os(iOS)
    /// A page of the app's own that the corpus does not carry, as an article page: its search bar at
    /// the foot, and Share and the AI in the bar's ⋯ (`PageBar`; Abu, 2026-11-24:
    /// "add a search bar to those pages with no search bar like tajweed foundations, Hadith
    /// explanations, miracles. Tajweed course if possible"). A Tajweed Course lesson, a hadith's
    /// explanation, a Miracles of the Quran article.
    ///
    /// `id` is the page's article id (`IslamArticle.lessonPrefix`, `encyclopediaPrefix`, "Miracle-").
    /// `page` is its text as the bar searches it, in the language it is shown, each passage landing
    /// on the anchor the page put where it begins (`IslamArticle.searchable`, `articleAnchor`). `ai`
    /// is its text as the AI reads it, in English. Both are built when they are first needed (the
    /// first query, the AI's tap), never on a render.
    ///
    /// `visuals` is how many diagrams and key terms the page draws, for a page that has a Diagrams
    /// version of its own (a Miracles of the Quran article, `MiracleCard`): it gives the page its switch.
    ///
    /// `steps` are the pages before and after this one, at the two ends of the bar (a lesson, whose bar says
    /// which it is). `settingsGear` false leaves Islam Settings out of the menu, for a page of another tab.
    func searchablePage(id: String, kind: ArticleSearchKind = .page, share: PageShare?,
                        page: @escaping () -> IslamArticle?, ai: @escaping () -> IslamArticle?,
                        disableNowPlayingInset: Bool = false, visuals: Int = 0,
                        steps: PageSteps? = nil, settingsGear: Bool = true) -> some View {
        PageOpening.watch()
        return modifier(SelectableArticleList(article: id, fallback: nil, disableNowPlayingInset: disableNowPlayingInset,
                                       topContentMargin: 0, pageSearch: true, kind: kind,
                                       page: page, ai: ai, share: share, steps: steps, settingsGear: settingsGear,
                                       visuals: visuals))
    }
    #endif

    /// The bar of a page that is not an article's (`PageBar`): its name whole, and one ⋯ with Share, what the page
    /// alone has (`pageBarItems`, `pageBarHidesEnglish`), and Islam Settings. `resource` is the resource of the
    /// Islam tab whose link its Share sends, under the page's own name; nil for a page that is the reader's own
    /// (the journal), which has nothing to link to. Nothing on the watch.
    @ViewBuilder
    func islamPageBar(resource: String? = nil, fitsTitle: Bool = true) -> some View {
        #if os(iOS)
        modifier(PageBar(resource: resource, fitsTitle: fitsTitle))
        #else
        self
        #endif
    }

    /// The article pages' list styling on its own: the reading-width list style plus text selection on
    /// iOS. `selectableArticleList` applies it, and so does the in-page search, which has to wrap the
    /// page BEFORE the style so its results share the page's wash and bottom insets.
    func articleListStyle(disableNowPlayingInset: Bool = false, topContentMargin: CGFloat = 0) -> some View {
        let styled = applyConditionalListStyle(
            disableNowPlayingInset: disableNowPlayingInset,
            topContentMargin: topContentMargin,
            readingWidth: true
        )
        #if os(iOS)
        return styled.textSelection(.enabled)
        #else
        return styled
        #endif
    }

    /// Tints list rows for the Sepia / Gray reading themes. Apply this to the rows/sections INSIDE a `List`
    /// (not to the `List` itself) - `.listRowBackground` only propagates when attached to row content, which
    /// is why the list-level version in `ConditionalListStyle` couldn't color the cells.
    func themedListRowBackground() -> some View {
        modifier(ThemedListRowBackground())
    }

    /// The gap around one row's Section in a reading list (the ayah list, a hadith chapter): the
    /// list's own `.compact` (`compactListSectionSpacing`), or a tighter one while the reader's Compact
    /// switch is on (Abu, 2026-11-30: "make vertical padding and spacing less too as well as spacing
    /// between ayahs/sections"). Never `.default`: a section asking for it opened a gap three times
    /// the list's. A value, never a branch, so flipping the switch keeps every row's identity.
    @ViewBuilder
    func readerSectionSpacing(compact: Bool) -> some View {
        #if os(iOS)
        if #available(iOS 17.0, *) {
            self.listSectionSpacing(compact ? .custom(6) : .compact)
        } else {
            self
        }
        #else
        self
        #endif
    }

    @ViewBuilder
    func compactListSectionSpacing() -> some View {
        #if os(iOS)
        if #available(iOS 17.0, macOS 14.0, tvOS 17.0, visionOS 1.0, *) {
            self.listSectionSpacing(.compact)
        } else {
            self
        }
        #elseif os(watchOS)
        if #available(watchOS 10.0, *) {
            self.listSectionSpacing(.compact)
        } else {
            self
        }
        #else
        self
        #endif
    }

    #if os(watchOS)
    /// Sections as close together as the rows inside them, for a watch screen made of one-row sections
    /// (the Adhan tab). On the rows' side of `ConditionalListStyle`, which asks for `.compact`.
    @ViewBuilder
    func watchTightSections(_ spacing: CGFloat = 4) -> some View {
        if #available(watchOS 10.0, *) {
            listSectionSpacing(.custom(spacing))
        } else {
            self
        }
    }
    #endif

    func endEditing() {
        #if os(iOS)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }

    func dismissKeyboardOnScroll() -> some View {
        modifier(DismissKeyboardOnScrollModifier())
    }

    /// The keyboard goes away at the first touch here, before any menu in this view opens. For the
    /// search filter rows: a menu whose own label or toggles change while it is on screen over a live
    /// keyboard re-entered SwiftUI's graph update through the keyboard's re-layout and aborted in
    /// AttributeGraph (iOS 26.5, found by the monkey 2026-10-09). With the keyboard down first, no
    /// menu in the row is ever updated over one.
    @ViewBuilder
    func endsEditingOnTouch() -> some View {
        #if os(iOS)
        simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in endEditing() })
        #else
        self
        #endif
    }

    /// Marks a search filter row as in use at its first touch, so the screen can keep the row up after
    /// that same touch drops the keyboard (`endsEditingOnTouch`): the row is mounted while the field
    /// is focused, and with nothing typed it vanished mid-scroll before a chip could be picked.
    func holdsSearchFilterRow(_ held: Binding<Bool>) -> some View {
        simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in
            if !held.wrappedValue { held.wrappedValue = true }
        })
    }

    func apply<V: View>(@ViewBuilder _ block: (Self) -> V) -> V {
        block(self)
    }
    
    /// Air between the bar above a list and its first row. It is part of the list's safe area, not a
    /// margin of its content: `scrollTo(_:anchor: .top)` lines a row up with the safe area and knows
    /// nothing of a content margin, so every jump (Next, a searched ayah, a rail stop, the ayah being
    /// recited) parked its card flush against the bar, and the air showed only for a reader who
    /// scrolled to the top by hand (Abu, 2026-12-15: "no padding or spacing ... so ugly").
    @ViewBuilder
    func topContentMargin(_ length: CGFloat? = 0) -> some View {
        if #available(iOS 17.0, watchOS 10.0, *) {
            if let length, length > 0 {
                self.contentMargins(.top, 0).safeAreaPadding(.top, length)
            } else {
                self.contentMargins(.top, length)
            }
        } else {
            self
        }
    }
}

/// Vertical spacing between views inside `safeAreaInset` stacks: 8pt everywhere. It was 12pt on
/// pre-26 systems and on the Classic Look, which read as a visibly wider gap between the sort row
/// and the search field than iOS 26 draws (Abu, 2026-09-04: "make it like post 26").
enum SafeAreaInsetVStackSpacing {
    static var standard: CGFloat { 8 }
}

#if os(iOS)
/// A reading list on a phone in LANDSCAPE, given its full width back.
///
/// Measured 2026-10-05 on an iPhone 17 Pro in landscape: the ayah list's own frame came out
/// 750 x 119 pt inside an 874 x 289 pt band, because the sensor housing's safe area insets the
/// scroll view 62 pt on BOTH sides. That is 124 pt (14% of the screen) spent on nothing, on the axis
/// a landscape reader has least to spare, and it makes every line of Arabic and translation wrap
/// harder than it needs to (Abu, 2026-10-05: "it just takes up horizontal padding").
///
/// Taking it back is two halves, and both are needed:
/// 1. the SCROLL VIEW ignores the horizontal container safe area, so the list is the full 874 pt and
///    its backgrounds, dividers and row cards reach both edges;
/// 2. the ROWS re-apply the clearance themselves through `safeAreaPadding`, which (unlike the inset
///    it replaces) is the REAL per-side value - so the notch side keeps its 62 pt and the other side,
///    which never had anything to clear, reads edge to edge.
///
/// Net on the measured band: the text column goes from 750 pt to ~812 pt and nothing moves under the
/// housing. Portrait and the iPad/Mac are untouched: `enabled` is only ever true for a compact
/// height, and the modifier is structurally constant in both states so the List is never rebuilt
/// (flipping between two branches here would reset its scroll position, Quality Guide G3).
///
/// `keepsTrailing` leaves the trailing gutter alone, for a list with a `JumpIndexRail` there: the
/// rail stays inside the safe area (the sensor housing can be on that side), so the rows must too,
/// or the rail lands on their trailing buttons (2026-10-27, the Quran tab's juz rail on the JUZ n
/// headers' info and shuffle buttons).
private struct ReaderLandscapeWidth: ViewModifier {
    let enabled: Bool
    let keepsTrailing: Bool

    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            let edges: Edge.Set = keepsTrailing ? .leading : .horizontal
            content
                .ignoresSafeArea(enabled ? .container : [], edges: edges)
                .safeAreaPadding(enabled ? edges : [])
        } else {
            content
        }
    }
}
#endif

extension View {
    /// Gives a reading list its full width back on a phone in landscape - see `ReaderLandscapeWidth`.
    /// Pass `verticalSizeClass == .compact`; it is inert everywhere else. `keepsTrailing`: the
    /// trailing side keeps its safe area, for a side index there.
    @ViewBuilder
    func readerLandscapeWidth(_ enabled: Bool, keepsTrailing: Bool = false) -> some View {
        #if os(iOS)
        modifier(ReaderLandscapeWidth(enabled: enabled, keepsTrailing: keepsTrailing))
        #else
        self
        #endif
    }
}

/// The cushion UNDER a floating bottom bar (above the tab bar / home indicator). On iOS 26 the bar
/// floats over content and 8pt reads right. Pre-26 this has swung both ways: 8pt read as dead space
/// when the bars were built on UISearchBar, whose own fat internal padding stacked onto it ("a lot
/// of padding on pre iOS 26"), so it went to 0 - but after the 38pt SwiftUI search field replaced
/// UISearchBar, 0 left the row sitting flush on the opaque tab bar ("no spacing at the bottom looks
/// bad"). With the compact field the same 8pt now reads right on both, so the cushion is uniform.
enum BottomBarCushion {
    static var standard: CGFloat { 8 }

    /// What a floating glass bar leaves between its own bottom edge and the screen's, measured off the
    /// app's ordinary chrome: 25.5pt.
    ///
    /// Only needed where a bar sits over a HIDDEN tab bar. Normally the tab bar absorbs the home
    /// indicator's safe area and `standard` rides on top of it, which lands right. Hide the tab bar and
    /// that safe area comes back as bottom inset, so the same 8pt floats the bar ~42pt up - measured on
    /// the folded mushaf page, 2026-10-05 ("the ground from the surah/juz to bototm is 43 and for the
    /// noraml iquidi glass is 25.5"). Subtract the live safe area from this to get the padding that puts
    /// a bar back on the standard, and never let the result go below `standard`.
    static var floatingGlassGround: CGFloat { 25.5 }

    /// How much of the home indicator's safe area a bar must reach back DOWN into to sit
    /// `floatingGlassGround` off the screen edge.
    ///
    /// The bar is laid out above `safeArea`, so its own edge starts at `safeArea` + `standard`; pulling
    /// back by this much lands it on the standard. Never negative: where the inset is already smaller
    /// than the target (no home indicator), the bar stays where it is.
    static func groundedOffset(safeArea: CGFloat) -> CGFloat {
        max((safeArea + standard) - floatingGlassGround, 0)
    }
}

/// The now-playing bar's narrow seam between shared chrome and whichever module owns playback.
///
/// Lives in HELPERS - not next to QuranPlayer - so shared files never name a Quran type: this is what
/// lets the Adhan/Hadith/Islam folders plus Helpers compile in sibling apps (Al-Adhan, Al-Hadith) that
/// don't ship the Quran module at all. Apps WITH recitation wire it up from their player: QuranPlayer's
/// `isPlaying`/`isPaused`/`isLoading` didSets call `update(live:loading:)`, and `QuranPlayer.init` installs `barContent`.
/// Apps without simply never touch it - the flag stays false, the closure stays nil, everything compiles.
///
/// Publishes only when the bar actually appears or disappears (the narrow slice, NOT the whole player:
/// this wraps every list in the app, and observing `QuranPlayer` re-rendered all of them on every
/// per-ayah publish during recitation). Main-thread by the same convention as the player's publishes.
final class PlaybackVisibility: ObservableObject {
    static let shared = PlaybackVisibility()
    private init() {}

    @Published private(set) var showsNowPlaying = false

    /// The same, and while the first sound of what was just asked for is on its way: a sheet and a plain list show the
    /// bar from the tap, with "Loading…" on it, so a press is never in doubt (Abu, 2026-12-29: "whenever I play an ayah
    /// or surah in a sheet u gotta make it clear that its loading cause sometimes im like woah did i press it??"). The
    /// Quran tab and the readers go by `showsNowPlaying`: their own play button turns meanwhile.
    @Published private(set) var showsBar = false

    /// The bar view itself, installed once by the module that owns it (`QuranPlayer.init` returns
    /// `AnyView(NowPlayingView())`). Nil means this app has no bar.
    var barContent: (() -> AnyView)? = nil

    /// `live`: playing or paused.
    func update(live: Bool, loading: Bool = false) {
        if showsNowPlaying != live { showsNowPlaying = live }
        let bar = live || loading
        if showsBar != bar { showsBar = bar }
    }
}

/// True wherever a `ConditionalListStyle` list sits, or a sheet screen that draws its own bar
/// (`sheetNowPlayingBar()`, which every `SheetNavigationContainer` root has): that screen manages the Now
/// Playing bar itself (shows it, or was told not to), so a sheet host (`SheetPresentationModifier`) adds
/// none of its own.
/// The bar reaches the sheets built on a `ScrollView` (the ayah actions sheet, the tafsir and word
/// cards, Share Ayah) through the host instead (Abu, 2026-10-26: "put now playing view in hold down
/// ayah sheet, put it in every sheet").
struct NowPlayingBarProvidedKey: PreferenceKey {
    static var defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// True inside a sheet's content (`SheetPresentationModifier` sets it). The Now Playing bar in a
/// sheet is a plain inset: a `SheetNavigationContainer` draws it under its whole stack, and a sheet
/// without one gets it from the screen (`sheetNowPlayingBar()`), its list (`ConditionalListStyle`) or
/// the host, in that order. On 2026-10-28 the sheet copies were iOS 26 `safeAreaBar`s for their
/// scroll-edge fade (Abu: "when I scroll down in a sheet it doesn't seem to be a safe area inset, it
/// seems to cut off stuff"); the fade never showed in a sheet, so on 2026-11-01 they went back to
/// insets and the container took the bar over (see `SheetNavigationContainer`). Tab screens keep
/// their inset as it is.
private struct NowPlayingInSheetKey: EnvironmentKey {
    static let defaultValue = false
}

/// True under a `SheetNavigationContainer` that is in a sheet: it draws the Now Playing bar for every
/// screen of its stack, so the screens' and lists' own copies stand down.
private struct NowPlayingBarByContainerKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var nowPlayingInSheet: Bool {
        get { self[NowPlayingInSheetKey.self] }
        set { self[NowPlayingInSheetKey.self] = newValue }
    }

    var nowPlayingBarByContainer: Bool {
        get { self[NowPlayingBarByContainerKey.self] }
        set { self[NowPlayingBarByContainerKey.self] = newValue }
    }
}

/// The top-of-screen accent wash: a quiet radial glow bleeding down from the top, gone by mid-screen.
/// Every list screen gets it through `ConditionalListStyle`'s background; the page-mode readers (the
/// Quran mushaf and the Hadith pager) apply it directly, since they are not lists.
///
/// Structurally constant: all three gradients are always in the tree, and the settings only drive
/// their opacities - the accent one for the normal glow, the yellow (leading) + green (trailing)
/// pair for the Al-Islam glow, the app icon's palette split across the top corners. Everything
/// collapses to invisible when the glow is off or a custom reading theme owns the background.
///
/// Under Multicolor each tab washes in its own color, and the yellow and green stay with the app's own pages.
/// Al-Islam Glow is for an app of one color.
struct AccentGlowOverlay: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.accentPlace) private var accentPlace
    @Environment(\.colorScheme) private var systemColorScheme

    /// How far down the wash reaches before it is fully faded. The default covers the navigation
    /// area and dies before mid-screen. The PDF mushaf reader passes a short reach that ends at the
    /// surah-info bar: the facsimile page starts right below it, and the wash tinting the background
    /// around the page made the (black) night page read as a separate slab on a green field.
    var verticalReach: CGFloat = 380

    /// Light mode gets the HIGHER opacity, which looks backwards written down but is what parity
    /// requires: a translucent tint over white barely shifts the pixel, while the same tint over black
    /// is most of the light in it. At the old matched-ish 0.10 the light-mode wash was invisible - the
    /// yellow half especially, yellow-on-white being the weakest pairing in the brand palette. 0.26
    /// against dark's 0.16 reads as the same glow in both; measured side by side, not guessed.
    private var resolvedStrength: Double {
        guard !appearance.hasCustomTheme, appearance.showAccentGlow else { return 0 }
        return (appearance.colorScheme ?? systemColorScheme) == .dark ? 0.16 : 0.26
    }

    @ViewBuilder
    var body: some View {
        let strength = resolvedStrength
        let brand = appearance.alIslamGlow || (appearance.multicolor && accentPlace.resolved == .app)

        // Nothing to draw: skip the GeometryReader and the three zero-opacity gradients rather than
        // composing (and compositing) invisible layers behind ~90 screens. The wash lives inside a
        // `.background`, so swapping this subtree never touches the List it sits behind.
        if strength == 0 {
            Color.clear.allowsHitTesting(false)
        } else {
            glow(strength: strength, brand: brand)
        }
    }

    private func glow(strength: Double, brand: Bool) -> some View {

        // Top-only, by explicit choice (a bottom band was tried and rolled back): the wash lights the
        // navigation-bar edge and fades before mid-screen, leaving the bottom bars on plain background.
        //
        // The radius must track the screen width or wide screens break the look: 380pt covers an
        // iPhone edge-to-edge, but on iPad/Mac the single-color glow died mid-screen (lit middle,
        // dark corners) and the brand corners never met in the middle. Scaling the circle up would
        // also drag the wash way down the page, so the vertical axis is pinned back to the iPhone's
        // reach with a y-compression - the glow becomes a wide, shallow ellipse across the whole top.
        GeometryReader { geo in
            let radius = max(380, geo.size.width)

            ZStack {
                RadialGradient(
                    colors: [appearance.accent.opacity(brand ? 0 : strength), .clear],
                    center: .top,
                    startRadius: 8,
                    endRadius: radius
                )

                // Absolute corners, not leading/trailing: the brand look is yellow on the LEFT and
                // green on the RIGHT, and it shouldn't mirror when the app runs in an RTL locale.
                RadialGradient(
                    colors: [Color.yellow.opacity(brand ? strength : 0), .clear],
                    center: UnitPoint(x: 0, y: 0),
                    startRadius: 8,
                    endRadius: radius
                )

                RadialGradient(
                    colors: [Color.green.opacity(brand ? strength : 0), .clear],
                    center: UnitPoint(x: 1, y: 0),
                    startRadius: 8,
                    endRadius: radius
                )
            }
            .frame(width: geo.size.width, height: radius)
            .scaleEffect(y: verticalReach / radius, anchor: .top)
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }
}

#if os(watchOS)
/// The watch's top accent glow: a quiet radial wash bleeding down from the top edge - the
/// wrist-scale mirror of the iPhone's top accent wash (`AccentGlowOverlay`). Every list screen gets
/// it through `ConditionalListStyle`'s watch branch, so the whole watch app sits on the same
/// grounded light. (A bottom-anchored version shipped first and read as upside-down next to the
/// iPhone, so it now matches the phone: light from the top.)
///
/// Structurally constant like its iOS sibling: all three gradients are always in the tree and the
/// settings only drive their opacities - the accent one for the normal glow, the yellow (left) +
/// green (right) pair for the Al-Islam brand look. Everything collapses to invisible when the glow
/// is off or a custom reading theme owns the background, and theme/accent flips never recreate the
/// List they sit behind.
struct WatchTopGlowOverlay: View {
    @Environment(\.appearance) private var appearance

    var body: some View {
        // The watch renders on pure black OLED, so the wash can sit a touch brighter than the
        // iPhone's dark-mode 0.16 and still stay quiet.
        let strength: Double = (appearance.hasCustomTheme || !appearance.showAccentGlow) ? 0 : 0.20
        let brand = appearance.alIslamGlow

        // Same width-tracking ellipse as the iPhone overlay: the radius follows the screen width
        // (198pt on a 45mm, wider on Ultra) so the wash spans the whole top edge, then compresses
        // vertically to the tuned 150pt reach so it still dies well above the bottom.
        GeometryReader { geo in
            let radius = max(190, geo.size.width)
            let verticalReach: CGFloat = 150

            ZStack {
                RadialGradient(
                    colors: [appearance.accent.opacity(brand ? 0 : strength), .clear],
                    center: .top,
                    startRadius: 4,
                    endRadius: radius
                )

                // Absolute corners, not leading/trailing: the brand look is yellow on the LEFT and
                // green on the RIGHT, and it shouldn't mirror when the app runs in an RTL locale.
                RadialGradient(
                    colors: [Color.yellow.opacity(brand ? strength : 0), .clear],
                    center: UnitPoint(x: 0, y: 0),
                    startRadius: 4,
                    endRadius: radius
                )

                RadialGradient(
                    colors: [Color.green.opacity(brand ? strength : 0), .clear],
                    center: UnitPoint(x: 1, y: 0),
                    startRadius: 4,
                    endRadius: radius
                )
            }
            .frame(width: geo.size.width, height: radius)
            .scaleEffect(y: verticalReach / radius, anchor: .top)
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }
}
#endif

/// The app's ambient wash as a standalone modifier - the ONE implementation of "every screen sits on
/// the same light": the themed base color + top accent glow on iOS, the top accent glow on the
/// watch. `ConditionalListStyle` routes through this for every List screen; screens that are NOT
/// system Lists (ScrollView sheets like tafsir/comparison/share, custom canvases) apply it directly
/// via `.accentWashedBackground()`. Edit the look HERE and every screen on every platform follows.
///
/// Also re-asserts the theme's color scheme and accent: sheets are their own presentation contexts
/// and don't inherit the root's `preferredColorScheme` - without this, a forced-Dark theme would
/// paint a black wash behind light-mode sheet content.
struct AccentWashedBackground: ViewModifier {
    @Environment(\.appearance) private var appearance
    /// A List's own latched "Default List View" (`ConditionalListStyle`), so its ground matches the
    /// style it kept; nil follows the setting.
    var defaultViewOverride: Bool? = nil

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .background(
                ZStack(alignment: .top) {
                    PageGround(defaultViewOverride: defaultViewOverride)

                    AccentGlowOverlay()
                }
                .ignoresSafeArea()
            )
            .accentColor(appearance.accent)
            .tint(appearance.accent)
            .preferredColorScheme(appearance.colorScheme)
        #elseif os(watchOS)
        // The watch does NOT honor the reading themes (user rule: don't send background/theme colors
        // to the watch) - a themed ground painted the whole watch gray and its flat row color erased
        // the native rounded section cards. The watch keeps its black ground + glow, always.
        content
            .background(
                ZStack(alignment: .top) {
                    WatchTopGlowOverlay()
                }
                .ignoresSafeArea()
            )
        #else
        content
        #endif
    }
}

#if os(iOS)
/// The color every theme resolves a page's ground to, without the glow: under a list (`AccentWashedBackground`), and
/// under a sheet's bottom bar, which stands on the same ground as the list above it (`AdaptiveSafeArea`).
struct PageGround: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.colorScheme) private var systemColorScheme
    var defaultViewOverride: Bool? = nil

    var body: some View { color }

    private var color: Color {
        if appearance.hasCustomTheme {
            return appearance.themeBackground ?? Color(.systemGroupedBackground)
        }
        if defaultViewOverride ?? appearance.defaultView {
            return Color(.systemGroupedBackground)
        }
        return (appearance.colorScheme ?? systemColorScheme) == .dark ? .black : .white
    }
}
#endif

/// The reading theme's base color alone (no glow, no scheme assertion) - for the page-mode readers,
/// which draw their own `AccentGlowOverlay` but historically fell through to the bare system window
/// background, so Sepia/Gray/Custom never reached them. No-op on Light/Dark/System.
struct ThemedReaderBackground: ViewModifier {
    @Environment(\.appearance) private var appearance

    func body(content: Content) -> some View {
        content.background((appearance.themeBackground ?? Color.clear).ignoresSafeArea())
    }
}

extension View {
    /// The themed base + accent glow for screens that are not system Lists - see `AccentWashedBackground`.
    func accentWashedBackground() -> some View {
        modifier(AccentWashedBackground())
    }

    /// The reading theme's base color for page-mode readers - see `ThemedReaderBackground`.
    func themedReaderBackground() -> some View {
        modifier(ThemedReaderBackground())
    }

    /// Clamp to `limit` lines AND always reserve that much height, so a one-line item and a three-line
    /// one occupy the same box and a column of preview cards never comes out ragged. `reservesSpace`
    /// is iOS 16+; below that this degrades to a plain clamp (ragged, but never clipped or crashed).
    func reservedLineLimit(_ limit: Int = 2) -> some View {
        modifier(ReservedLineLimit(limit: limit))
    }
}

/// Backing modifier for `reservedLineLimit(_:)` - the availability branch lives here so call sites stay
/// one clean modifier.
struct ReservedLineLimit: ViewModifier {
    let limit: Int

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 16.0, watchOS 9.0, *) {
            content.lineLimit(limit, reservesSpace: true)
        } else {
            content.lineLimit(limit)
        }
    }
}

#if os(iOS)
/// The one column width of every list and the bars over it on iPad and Mac.
enum ReadingColumn {
    static let width: CGFloat = 840
}

/// Lists on wide layouts: an iPad landscape detail column is ~800 pt, the 13-inch and a Mac
/// window over 1,000, and a 20 pt translation ran 110+ characters per line there (2026-09-06 iPad
/// pass). The list's content is held to `readingWidth` and centered, so the ayah / hadith /
/// article cards and their text narrow together, and since 2026-12-15 every other list's rows with
/// them, under bars held to the same column (`heldToReadingColumn()`). Margins are 0 until the column is wider than that,
/// and iPhones never get the modifier (constant per device, so the List is never rebuilt). Measured
/// from the list's own frame, so it follows split-view resizes and rotation. iOS 17+; earlier
/// systems keep the full width.
///
/// Safe-area padding, not `contentMargins(for: .scrollContent)` (2026-10-12): beside iPadOS 26's
/// floating sidebar, which hands the detail column its width as a leading safe-area inset, the
/// scroll-content margin landed on the trailing edge only (the cards sat flush against the sidebar
/// with all the spare width on the right), and on the next launch not at all. A safe-area inset is
/// what the list already honours for the sidebar, so the margin adds to it on both sides.
private struct ReadingColumnMargins: ViewModifier {
    let enabled: Bool
    @State private var width: CGFloat = 0
    /// A sidebar is never wider than the column, so its list is not measured for nothing.
    @Environment(\.isSidebarColumn) private var isSidebarColumn

    static let readingWidth: CGFloat = ReadingColumn.width
    fileprivate static let wideIdiom: Bool = UIDevice.current.userInterfaceIdiom != .phone

    func body(content: Content) -> some View {
        if enabled, Self.wideIdiom, !isSidebarColumn, #available(iOS 17.0, *) {
            content
                .safeAreaPadding(.horizontal, max(0, (width - Self.readingWidth) / 2))
                .background(
                    GeometryReader { proxy in
                        Color.clear
                            .onAppear { width = proxy.size.width; Self.log(proxy) }
                            .onChange(of: proxy.size.width) { width = $0; Self.log(proxy) }
                    }
                )
        } else {
            content
        }
    }

    /// "-layoutLog": the list's frame, safe-area insets and the margin it was given, one line per
    /// change, for reading a wide layout headlessly (`log show --predicate 'eventMessage CONTAINS "LAYOUT"'`).
    private static func log(_ proxy: GeometryProxy) {
        #if DEBUG
        guard ProcessInfo.processInfo.arguments.contains("-layoutLog") else { return }
        let frame = proxy.frame(in: .global)
        NSLog("LAYOUT reading-column size=%.1fx%.1f global x=%.1f...%.1f safe l=%.1f r=%.1f margin=%.1f",
              proxy.size.width, proxy.size.height, frame.minX, frame.maxX,
              proxy.safeAreaInsets.leading, proxy.safeAreaInsets.trailing,
              max(0, (proxy.size.width - readingWidth) / 2))
        #endif
    }
}
#endif

extension View {
    /// iPad and Mac: a bar pinned over a list (the search field, the surah and chapter headers, the
    /// player) is as wide as the list's own column and centered over it. Full width, the field ran
    /// 100 pt past the cards on both sides on a 13-inch iPad, and further on a Mac (2026-12-15).
    /// Nothing on an iPhone or a watch.
    @ViewBuilder
    func heldToReadingColumn() -> some View {
        #if os(iOS)
        if ReadingColumnMargins.wideIdiom, #available(iOS 17.0, *) {
            self
                .frame(maxWidth: ReadingColumnMargins.readingWidth)
                .frame(maxWidth: .infinity)
        } else {
            self
        }
        #else
        self
        #endif
    }
}

struct ConditionalListStyle: ViewModifier {
    @Environment(\.appearance) private var appearance
    #if os(iOS)
    @Environment(\.nowPlayingInSheet) private var inSheet
    /// Inside a `SheetNavigationContainer` in a sheet, which draws the bar under its whole stack.
    @Environment(\.nowPlayingBarByContainer) private var byContainer
    #endif
    @ObservedObject private var playback = PlaybackVisibility.shared

    let disableNowPlayingInset: Bool
    var topContentMargin: CGFloat = 0
    var readingWidth: Bool = true
    var followsListViewLive: Bool = false
    /// The page's name for `PagePace`.
    let file: StaticString
    let line: UInt

    /// "Default List View" as this List first appeared with it. The style is an `AnyView` swap (the two
    /// list styles are different types), so a live flip destroyed and rebuilt every mounted List, 277
    /// of them: no animation, and each lost its scroll position and state (the Quran reader in another
    /// tab came back at the top of its surah). Latched, a flip restyles each screen as it next opens
    /// (Quality Guide G3); the Look and Feel page, which holds the switch, follows it live.
    @State private var latchedDefaultView: Bool?

    private var usesDefaultView: Bool {
        followsListViewLive ? appearance.defaultView : (latchedDefaultView ?? appearance.defaultView)
    }

    private var shouldShowNowPlaying: Bool {
        playback.showsBar
    }

    func body(content: Content) -> some View {
        Group {
            #if os(iOS)
            styledContent(content)
                .modifier(ReadingColumnMargins(enabled: readingWidth))
                .navigationBarTitleDisplayMode(.inline)
            #else
            watchStyledContent(content)
            #endif
        }
        .accentColor(appearance.accent)
        .tint(appearance.accent)
        .dismissKeyboardOnScroll()
        .topContentMargin(topContentMargin)
        .onAppear {
            if latchedDefaultView == nil { latchedDefaultView = appearance.defaultView }
        }
        // Force the theme's light/dark base here (not just at the app root) so sheets - which are their own
        // presentation contexts and don't inherit the root's preferredColorScheme - also adopt the theme.
        .preferredColorScheme(appearance.colorScheme)
        #if os(iOS)
        // This list manages the bar (shown, or deliberately not): a sheet around it adds none.
        .preference(key: NowPlayingBarProvidedKey.self, value: true)
        .modifier(NowPlayingListInset(inSheet: inSheet) { nowPlayingBar })
        #endif
    }

    #if os(iOS)
    @ViewBuilder
    private var nowPlayingBar: some View {
        if !disableNowPlayingInset && !byContainer && shouldShowNowPlaying, let bar = playback.barContent {
            NowPlayingBarStack(bar: bar, shown: shouldShowNowPlaying)
        }
    }
    #endif

    #if os(iOS)
    // Single, structurally-constant modifier chain (only the VALUES change with the theme). Switching to/from
    // Sepia/Gray used to flip between if/else branches, which changed the view tree and recreated the List -
    // scrolling it back to the top. Keeping one branch preserves the List, so no theme change resets scroll.
    // (Row colors are handled separately by `themedListRowBackground()` applied inside each List. The wash
    // itself lives in `AccentWashedBackground` - one implementation for lists, sheets, and the watch.)
    @ViewBuilder
    private func styledContent(_ content: Content) -> some View {
        // A page on its way in holds its list back until its skeleton is up (`PageOpening`).
        let held = content.modifier(OpensOnSkeleton(file: file, line: line))
        let base = (usesDefaultView ? AnyView(held) : AnyView(held.listStyle(.plain)))
            // The style the rows are drawn in, for a row that paints its own cell (`rowWash`).
            .environment(\.listUsesDefaultView, usesDefaultView)

        if #available(iOS 16.0, *) {
            // Always hidden (not just for custom themes): the wash reproduces every theme's system
            // color exactly, and hiding the system layer is what lets the accent glow show through.
            base
                .scrollContentBackground(.hidden)
                .modifier(AccentWashedBackground(defaultViewOverride: usesDefaultView))
        } else {
            base
                .modifier(AccentWashedBackground(defaultViewOverride: usesDefaultView))
        }
    }
    #endif

    #if os(watchOS)
    /// The watch styling pass: the top accent glow behind every list (via the shared
    /// `AccentWashedBackground`) plus compact section spacing, so the small screen spends its pixels
    /// on content instead of gaps. The watch List canvas is transparent over black, so the wash reads
    /// through it; the chain stays structurally constant (the glow zeroes its opacities rather than
    /// leaving the tree), preserving List identity across theme and accent flips.
    @ViewBuilder
    private func watchStyledContent(_ content: Content) -> some View {
        Group {
            if #available(watchOS 10.0, *) {
                // Half the system's `.compact` (12 pt): a section here is often one row.
                content
                    .listSectionSpacing(.custom(6))
            } else {
                content
            }
        }
        // A row is as tall as its words, from a 36 pt floor (the system's is 44): a one-line row with
        // its insets stood 62 pt, three rows to a screen (2026-12-15).
        .environment(\.defaultMinListRowHeight, WatchScreen.minRowHeight)
        // What a row's plain `Text` is set in: the system's 17 pt body leaves about 20 letters to a
        // line. A `Text` that names its own font is not touched.
        .font(.caption2)
        .modifier(AccentWashedBackground())
    }
    #endif
}

/// `selectableArticleList`'s body: the list style, text selection on iOS, the page's own search bar
/// (catalog articles), and the scroll to a search result's section. The scroll waits a beat for the
/// pushed page to lay its rows out; scrolling in the same frame as `onAppear` lands on nothing.
private struct SelectableArticleList: ViewModifier {
    @Environment(\.articleScrollTarget) private var scrollTarget
    /// The page's landing handle: the headers register their views with it (see `ArticleScroll`).
    @StateObject private var handle = ArticleScrollHandle()

    let article: String?
    /// The page's own sections when the corpus has no article for `article` (see `ArticleSearchChrome`).
    let fallback: IslamArticle?
    let disableNowPlayingInset: Bool
    let topContentMargin: CGFloat
    /// The search bar at the foot, for an `article` page (see `selectableArticleList(pageSearch:)`).
    var pageSearch = true
    /// An English article, or a page of the app's own (see `ArticleSearchKind`).
    var kind: ArticleSearchKind = .article
    /// The page's text as its bar searches it (see `searchablePage`).
    var page: (() -> IslamArticle?)? = nil
    /// The page's text as the AI reads it (see `searchablePage`).
    var ai: (() -> IslamArticle?)? = nil
    #if os(iOS)
    /// What the page's Share sends, for a page `AppLink.articlePage(id:)` does not know.
    var share: PageShare? = nil
    /// The pages before and after this one, at the ends of the bar.
    var steps: PageSteps? = nil
    /// Islam Settings in the menu, on every article but another tab's.
    var settingsGear = true
    #endif
    /// The cards of a page that counts its own (`searchablePage(visuals:)`).
    var visuals = 0

    private var opensOnSection: Bool { !(scrollTarget ?? "").isEmpty }

    /// Hidden while a landing runs, and from the first frame of a page opened on a section until its
    /// landing is done, so the reader sees the page once, on the heading (see `ArticleScroll`).
    private var veiled: Bool { handle.isLanding || (opensOnSection && !handle.hasLanded) }

    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            styled(content, proxy: proxy)
                #if os(iOS)
                .environment(\.skeletonShape, .article)
                #endif
                // The page's versions, its switch and the question it asks, and its contents' jumps
                // (ArticleLength.swift).
                .modifier(ArticleLengthPage(article: article, handle: handle, proxy: proxy, fallback: fallback,
                                            counted: visuals))
                .environment(\.articleScrollHandle, handle)
                #if os(iOS)
                .modifier(PageBar(share: share ?? article.flatMap { PageShare.article(id: $0, page: shownPage($0)) },
                                  article: article.map { PageBarArticle(id: $0, fallback: fallback, make: ai) },
                                  settings: settingsGear, fitsTitle: steps == nil))
                #endif
                .onAppear {
                    // Once per page: `onAppear` runs again on the way back from a page this one pushed
                    // and on a tab switch, and the reader has moved on from the section by then.
                    guard let scrollTarget, !scrollTarget.isEmpty, !handle.openingLandingRequested else { return }
                    handle.openingLandingRequested = true
                    ArticleScroll.land(on: scrollTarget, proxy: proxy, after: 0.45, handle: handle)
                }
        }
    }

    /// What the bar reads: the page's own text, or for a translated page the corpus carries in
    /// English, that text in the reader's language. Nil for an article, which the corpus has as shown.
    private func searchedPage(_ article: String) -> (() -> IslamArticle?)? {
        if let page { return page }
        guard kind == .page else { return nil }
        return { IslamArticles.all.first { $0.id == article }?.translatedForSearch() }
    }

    #if os(iOS)
    /// The page's words as Share sends them: as the page shows them.
    private func shownPage(_ article: String) -> (() -> IslamArticle?)? {
        searchedPage(article) ?? fallback.map { page in { page } }
    }
    #endif

    @ViewBuilder
    private func styled(_ content: Content, proxy: ScrollViewProxy) -> some View {
        #if os(iOS)
        if let article, pageSearch {
            // The search chrome applies `articleListStyle` itself, around the page AND its results.
            // Inside it, a view-based page gives way to its diagrams when that version is chosen.
            content.modifier(ArticleVisualsPage(article: article))
                   .modifier(ArticleSearchChrome(articleID: article, proxy: proxy, handle: handle,
                                                 disableNowPlayingInset: disableNowPlayingInset,
                                                 topContentMargin: topContentMargin, veiled: veiled,
                                                 fallback: fallback, page: searchedPage(article), kind: kind,
                                                 steps: steps))
        } else {
            veiledPage(content)
                .articleListStyle(disableNowPlayingInset: disableNowPlayingInset, topContentMargin: topContentMargin)
        }
        #else
        veiledPage(content)
            .articleListStyle(disableNowPlayingInset: disableNowPlayingInset, topContentMargin: topContentMargin)
        #endif
    }

    private func veiledPage(_ content: Content) -> some View {
        content
            .opacity(veiled ? 0 : 1)
            .animation(.easeOut(duration: 0.2), value: veiled)
    }
}

/// Paints the per-row background for the Sepia / Gray reading themes. Must be applied to rows/sections inside
/// a `List` so `.listRowBackground` actually reaches the cells. No-op for Light/Dark/System (system colors).
/// Under the whole-tab sky (`skyPageFill`) every row is the sky's glass instead, whatever the theme.
struct ThemedListRowBackground: ViewModifier {
    @Environment(\.appearance) private var appearance
    @Environment(\.skyPageFill) private var skyPageFill

    @ViewBuilder
    func body(content: Content) -> some View {
        // iOS only: on the watch a flat `.listRowBackground` color REPLACES the native rounded
        // section cards (rows read as square, "cut off") - and the reading themes are phone-only
        // looks anyway (they no longer sync to the watch).
        #if os(iOS)
        if skyPageFill {
            content.listRowBackground(SkyPageCard())
        } else if let rowColor = appearance.themeRowBackground {
            content.listRowBackground(rowColor)
        } else {
            content
        }
        #else
        content
        #endif
    }
}

/// The Adhan tab under its whole-tab sky (`Settings.skyFillsAdhanTab`, SkyPageBackground.swift).
/// Declared for every platform (the watch compiles the modifiers that read it; only iOS ever sets it).
final class SkyPageTone: ObservableObject {
    static let shared = SkyPageTone()

    /// What every row wears over the sky: a glass of the sky's own deep colour (`SkyGradient.pageCard`), so the
    /// page shows through and white text reads on it at any hour. It was black until 2026-12-22, which is grey
    /// over a day and a hole in a night.
    var card: Color { deep.opacity(opacity) }
    /// The same colour whole, for a shade that comes and goes (the countdown card's).
    private(set) var deep = Color.black
    private var opacity = 0.30
    private var hasStarted = false

    /// The colour before anything is on screen, so nothing is told of it.
    func start(_ first: () -> (Color, Double)) {
        guard !hasStarted else { return }
        hasStarted = true
        (deep, opacity) = first()
    }

    func wear(_ next: (deep: Color, opacity: Double)) {
        guard next.deep != deep || next.opacity != opacity else { return }
        objectWillChange.send()
        (deep, opacity) = next
    }
}

/// A row's ground, or a card's, under the whole-tab sky. It turns with the sky from one prayer to the next.
struct SkyPageCard: View {
    @ObservedObject private var tone = SkyPageTone.shared

    var body: some View {
        tone.card.animation(.easeInOut(duration: 1), value: tone.card)
    }
}

private struct SkyPageFillKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True inside the Adhan tab's List while the sky fills the tab: the row backgrounds
    /// (`ThemedListRowBackground`, `RowWashBackground`) paint the sky's glass instead of a theme's or
    /// the system's opaque cell.
    var skyPageFill: Bool {
        get { self[SkyPageFillKey.self] }
        set { self[SkyPageFillKey.self] = newValue }
    }
}

private struct ListUsesDefaultViewKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    /// The style the enclosing List draws its rows in: inset-grouped cards ("Default List View" on) or
    /// plain full-width rows. `ConditionalListStyle` sets it from the value it LATCHED, so it stays true
    /// to the List on screen after the switch flips.
    var listUsesDefaultView: Bool {
        get { self[ListUsesDefaultViewKey.self] }
        set { self[ListUsesDefaultViewKey.self] = newValue }
    }
}

extension View {
    /// The wash a List row wears while it is marked: the ayah being recited, the ayah or hadith the
    /// reader tapped or landed on, a row picked in select mode, the dhikr being counted, the current
    /// prayer. Pass nil while the row is not marked.
    ///
    /// It is the row's CELL background, not a shape behind the row's content. A shape behind the
    /// content reaches only as far as its guessed outset, and the cell's edges move with the list
    /// style and the iOS version: on iOS 27 the ayah's wash stopped 4 pt short of its card on every
    /// side and the hadith's 10 pt (Abu, 2026-10-09: "make sure it takes up full vertical and
    /// horizontal"). The cell background fills the cell exactly: the whole card, rounded corners
    /// included, with "Default List View" on, and the full width between the separators with it off.
    ///
    /// It stands in for the cell's own ground, so it paints that too: the reading theme's row color,
    /// else the system color of the List style around it. An unmarked row comes out exactly as the
    /// plain cell would. Apply it to the row itself, the view the List holds: from inside a Button's
    /// label or a `.background` it never reaches the cell. On a row it wins over the List-wide
    /// `themedListRowBackground()`.
    ///
    /// The watch keeps each row's own wash: there a cell background replaces the rounded section cards.
    ///
    /// `fade` is how long the wash takes to come and go.
    ///
    /// `cardRadius`: the row is a card of its own inside a Section of many (a hadith chapter's card
    /// rows, `HadithChapterCards`), so its cell rounds all four corners itself. Still the cell's
    /// background, so it still fills the cell exactly; only the corner is the caller's to know.
    func rowWash(_ wash: Color?, fade: Double = 0.15, cardRadius: CGFloat? = nil) -> some View {
        modifier(RowWash(wash: wash, fade: fade, cardRadius: cardRadius))
    }
}

/// See `rowWash`.
struct RowWash: ViewModifier {
    let wash: Color?
    let fade: Double
    var cardRadius: CGFloat? = nil

    func body(content: Content) -> some View {
        #if os(iOS)
        content.listRowBackground(RowWashBackground(wash: wash, fade: fade, cardRadius: cardRadius))
        #else
        content
        #endif
    }
}

#if os(iOS)
/// The cell background `rowWash` installs. A view of its own so it reads the List's environment (the
/// theme, the latched style) and fades its own changes: a cell background is updated outside the
/// transaction that changed it, so a `withAnimation` around the change never reaches it.
///
/// Hand it to `.listRowBackground` yourself only when the row must not observe what marks it: a view
/// that observes the state and builds this one re-renders alone (see AdhkarView's `SpokenRowWash`).
struct RowWashBackground: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.listUsesDefaultView) private var usesDefaultView
    @Environment(\.skyPageFill) private var skyPageFill

    let wash: Color?
    var fade: Double = 0.15
    /// See `rowWash`: the corner of a row that is a card of its own. Nil everywhere else, where the
    /// List rounds the cell (the first and last rows of a Section) or leaves it square.
    var cardRadius: CGFloat? = nil

    var body: some View {
        if let cardRadius {
            ground.clipShape(RoundedRectangle(cornerRadius: cardRadius, style: .continuous))
        } else {
            ground
        }
    }

    private var ground: some View {
        ZStack {
            if skyPageFill {
                SkyPageCard()
            } else {
                appearance.themeRowBackground
                    ?? Color(usesDefaultView ? UIColor.secondarySystemGroupedBackground : UIColor.systemBackground)
            }
            wash ?? .clear
        }
        .animation(.easeInOut(duration: fade), value: wash)
    }
}
#endif

/// The tints the two readers mark a row with, shared so an ayah and a hadith marked the same way look
/// the same.
enum ReaderRowTint {
    /// Tapped, landed on, or holding an open sheet.
    static let attention = Color.secondary.opacity(0.18)

    /// Being recited, or picked in select mode: the accent, stronger on the plain list's bare ground.
    static func accent(_ color: Color, defaultView: Bool) -> Color {
        color.opacity(defaultView ? 0.15 : 0.25)
    }
}

struct DismissKeyboardOnScrollModifier: ViewModifier {
    func body(content: Content) -> some View {
        Group {
            #if os(iOS)
            if #available(iOS 16.0, *) {
                // Keep `.immediately` (both `.immediately` and `.interactively` showed a weird lurch). The
                // lurch isn't the dismiss mode - it's the bottom safe-area bar re-animating its position on a
                // curve that fights the keyboard's. That's fixed at the bar itself: the search-bar container
                // strips its inherited animation transaction (see QuranView `bottomControls`) so it snaps with
                // the keyboard instead of easing separately - the same `.transaction { $0.animation = nil }`
                // fix used in NowPlayingView.
                content.scrollDismissesKeyboard(.immediately)
            } else {
                content.gesture(
                    DragGesture().onChanged { _ in
                        dismissKeyboard()
                    }
                )
            }
            #else
            content
            #endif
        }
    }

    private func dismissKeyboard() {
        #if os(iOS)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }
}

#if os(iOS)
/// A calculator's explanation, moved off the screen and behind a tap.
///
/// The zakah and inheritance screens carry a lot of fiqh - which view they follow, who held what,
/// the hadith behind a threshold - and it is the most valuable thing on them. It was also printed
/// as section footers, so ~340 words sat between the reader and the number they came for (Abu,
/// 2026-09-19: "so cluttered and ugly and confusing"). Nothing is deleted: each section keeps a
/// one-line caption and puts the full text behind this button, which opens it as a sheet.
struct ExplainerButton: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    let title: String
    let body_: String
    /// A short line that stays visible under the section, when one is worth having.
    var caption: String? = nil

    @State private var showing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let caption {
                Text(caption.localizedDigits)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                settings.hapticFeedback()
                showing = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "info.circle")
                        .font(.caption2.weight(.semibold))
                    Text(title.localizedDigits)
                        .font(.caption.weight(.semibold))
                }
                .foregroundColor(settings.accentColor.accent1)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .sheet(isPresented: $showing) {
            SheetNavigationContainer {
                List {
                    Section {
                        Text(body_.localizedDigits)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.vertical, 2)
                    }
                    .themedListRowBackground()
                }
                .applyConditionalListStyle()
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .sheetDismissToolbar()
            }
        }
    }
}

/// The big answer a calculator exists to produce, at the TOP of its screen.
struct CalculatorResultCard<Detail: View>: View {
    private let settings = Settings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    let title: String
    let value: String
    /// Shown under the number: the working, or why there is nothing to pay.
    @ViewBuilder let detail: () -> Detail

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.localizedUppercase)
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)

            Text(value)
                .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundColor(settings.accentColor.accent2)
                .lineLimit(1)
                .minimumScaleFactor(0.5)

            detail()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
    }
}

// The reciter's menu rows and picker: the Quran player's.
#if HAS_QURAN
/// The "Choose Reciter" row every play menu opens with, captioned with who is reciting right now
/// (Abu, 2026-09-19: the menu said only "Choose Reciter", so the current reciter was invisible until
/// you opened the picker).
///
/// A `Label` cannot carry a subtitle, but a menu Button whose label is two `Text`s and an `Image`
/// renders as a title with a smaller grey line under it - the shape Apple's own menus use. See
/// `ReciterCaptionedMenuLabel` for the one form that works.
struct ChooseReciterMenuLabel: View {
    var title: String = String(localized: "Choose Reciter")

    var body: some View {
        ReciterCaptionedMenuLabel(title: title, systemImage: "headphones")
    }
}

/// A menu row captioned with the current reciter: "Choose Reciter" itself, and a "Play Surah" row in
/// a menu that has NO Choose Reciter row (the surah-row context menu). A menu names the reciter
/// ONCE: where Choose Reciter carries it, Play Surah is a plain Label (Abu, 2026-09-21: "no point in
/// saying the name twice").
struct ReciterCaptionedMenuLabel: View {
    let title: String
    let systemImage: String

    // OBSERVED, not read once at build time. The 09-20 version read `Settings.shared` bare on the
    // belief that a menu's content is rebuilt each time it opens; it is not. A `Menu`'s items are
    // built when its HOST's body runs, and reopening the menu shows the same items again. So after
    // Choose Reciter -> pick -> reopen, the page reader's footer menu still named the old reciter,
    // because nothing in the reader had re-rendered in between (Abu, 2026-09-21, reproduced with idb:
    // the store said Saud Al-Shuraim, the reopened menu said Saad Al-Ghamdi). Subscribing here lets
    // the reciter write re-run this label, and SwiftUI carries that into the menu's items.
    private let settings = Settings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    init(title: String, systemImage: String) {
        self.title = title
        self.systemImage = systemImage
    }

    var body: some View {
        let reciter = settings.currentReciterDisplayName
        // The three as bare SIBLINGS: a menu row reads its label's first Text as the title, the
        // second as the grey subtitle and the Image as the glyph. Wrapped in a VStack (the 09-19
        // version) the menu flattened the stack to its first Label and dropped the reciter line.
        Text(title)
        Text(reciter)
        Image(systemName: systemImage)
    }
}

#if os(iOS)
/// "Choose Reciter" as a row drawn on a page (the ayah sheet, the surah's sheet): the title over the
/// reciter who recites now, after the headphones, with a chevron. `ChooseReciterMenuLabel` is the same
/// thing as a menu row. Wherever the app offers Choose Reciter it names the current one (Abu,
/// 2026-12-19: "Any time there is choose reciter it should mention who the current reciter is").
/// Put `.accessibilityLabel("Reciter: ...")` on the button that wears it.
struct ChooseReciterRowLabel: View {
    /// The height the surah's sheet gives the row, beside its square play button. It grows with the words at the
    /// larger text sizes, where a fixed 52 cut them off.
    static let height: CGFloat = 52

    private let settings = Settings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @Environment(\.appearance) private var appearance

    var titleColor: Color = .primary

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "headphones")
                .font(.body.weight(.semibold))
                .foregroundColor(appearance.accent)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 1) {
                Text("Choose Reciter")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(titleColor)

                Text(settings.currentReciterDisplayName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            Spacer(minLength: 8)

            Image(systemName: "chevron.forward")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: Self.height)
        .contentShape(Rectangle())
    }
}
#endif

/// The reciter picker as a sheet, with the house X. Was copy-pasted into the Quran list, the reader
/// and the page reader; now also used by the per-ayah menu, whose Play/Repeat submenus grew their own
/// "Choose Reciter" entry (Abu, 2026-09-19).
struct ReciterPickerSheet: ViewModifier {
    private let settings = Settings.shared
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented) {
            SheetNavigationContainer {
                ReciterListView(dismissAfterSelectingReciter: true)
                    .environmentObject(settings)
                    .sheetDismissToolbar()
            }
            // Full height, the current reciter named under the title (Abu, 2026-12-13).
            .smallMediumSheetPresentation(startLarge: true)
        }
    }
}
#endif

#endif

/// How a row or a tile carries its menu: a row as its context menu, a grid tile as the hold menu
/// its whole face opens (`GridTileMenu`). Two TYPES, and the caller names one, because a modifier
/// that chose between them with an `if` (`if let gridTileAction { GridTileMenu ... } else {
/// content.contextMenu ... }`) made every ROW wearing it a branch by its type, a row the List has to
/// build to count (see `OneRow`). `items` is type-erased so one protocol covers both; it is the
/// menu's content, never the row.
protocol MenuAttachment: ViewModifier {
    init(items: AnyView, tileAction: (() -> Void)?)
}

/// A List row's menu: the row itself is left as it is, cell modifiers and all.
struct RowMenuAttachment: MenuAttachment {
    let items: AnyView

    init(items: AnyView, tileAction: (() -> Void)?) {
        self.items = items
    }

    func body(content: Content) -> some View {
        content.contextMenu { items }
    }
}

#if os(iOS)
/// A grid tile's menu: the tile becomes the label of a `GridTileMenu`, and a tap is `tileAction`.
struct TileMenuAttachment: MenuAttachment {
    let items: AnyView
    let action: () -> Void

    init(items: AnyView, tileAction: (() -> Void)?) {
        self.items = items
        self.action = tileAction ?? {}
    }

    func body(content: Content) -> some View {
        GridTileMenu(primaryAction: action) { items } label: { content }
    }
}

/// A grid tile that taps to act and PRESSES-AND-HOLDS to open its row's menu.
///
/// Grid tiles carried no menu for most of this app's life, because a `.contextMenu` on a tile lifts the
/// WHOLE `List` row as its preview - and a grid is one `LazyVGrid` inside a single row, so every tile in
/// the section rose at once. The workaround was a corner star for favoriting and nothing else, which left
/// the grid modes with a fraction of the actions the list rows offer.
///
/// `Menu { } label: { } primaryAction: { }` has neither problem: `primaryAction` runs on a plain tap, the
/// menu opens on a long press, and SwiftUI renders it as a popover anchored to the LABEL rather than as a
/// lifted context-menu preview of the row. `TrackerPrayerToggle` (PrayerTrackerView.swift) proved the
/// pattern on the prayer tracker's five slots; Abu asked for it across every grid (2026-09-19).
///
/// Two rules for call sites:
/// - Put `.contentShape(Rectangle())` INSIDE the label, so the whole tile is pressable.
/// - Keep `gridFavoriteStar` OUTSIDE this call. Inside the label its 30 pt tap target competes with the
///   menu's long press; outside, the star keeps its own tap and the rest of the tile keeps the menu.
///
/// THE FAST HOLD (2026-09-21). Abu found the hold "very slow", here and on the prayer tracker. Measured:
/// the menu opened at ~0.45 s, which is simply UIKit's context-menu delay. SwiftUI backs this `Menu`
/// with a `UIButton` whose hold timer is a private recognizer (`_UITouchDurationObservingGestureRecognizer`),
/// so there is no public way to shorten it. What IS public: `UIControl.performPrimaryAction()` (iOS 17.4)
/// presents the menu of a button that shows its menu as the primary action, which is exactly what a
/// SwiftUI `Menu` WITHOUT `primaryAction` is. So the fast path keeps such a menu behind the label as an
/// untouchable anchor, and lays its own tap + `GridTileMenuHold.duration` recognizers over the tile; the
/// hold finds the anchor's button by frame and fires it. Below iOS 17.4, under VoiceOver (whose users
/// get the system's own menu semantics), and if the button is ever not found (a future SwiftUI backing
/// the menu some other way), the tile is the plain `Menu(primaryAction:)` it always was.
struct GridTileMenu<Label: View, Menu: View>: View {
    let primaryAction: () -> Void
    @ViewBuilder let menu: () -> Menu
    @ViewBuilder let label: () -> Label

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverOn
    @ObservedObject private var hold = GridTileMenuHold.shared
    @State private var isPressed = false

    var body: some View {
        if #available(iOS 17.4, *), !voiceOverOn, !hold.isUnavailable {
            label()
                // The dim a plain button gives its label while a finger is on it.
                .opacity(isPressed ? 0.55 : 1)
                .background(
                    SwiftUI.Menu {
                        menu()
                    } label: {
                        Color.clear
                    }
                    .menuIndicator(.hidden)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                )
                .overlay(
                    GridTileHoldLayer(isEnabled: isEnabled, isPressed: $isPressed, onTap: primaryAction)
                )
                .pointerHighlight()
                // Switch Control and Voice Control see a button, as they do on the system path.
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { primaryAction() }
        } else {
            SwiftUI.Menu {
                menu()
            } label: {
                label()
            } primaryAction: {
                primaryAction()
            }
            // The tile IS the control - a menu chevron drawn into a 4-across grid cell is noise.
            .menuIndicator(.hidden)
            .buttonStyle(.plain)
            .pointerHighlight()
        }
    }
}

#if os(iOS)
/// Hands a reader's title pill (a surah's, a chapter's) the text size it is laid out at: all of it is sized by number
/// (`NavigationTitlePill.pointSize`), which only follows the reader's size if it is read here, under the bar's ceiling.
struct TitlePillText<Content: View>: View {
    @ViewBuilder let content: (DynamicTypeSize) -> Content
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View { content(typeSize) }
}

/// Offers the title pill a width of its own choosing. A `Menu` in the bar's title place asks its label only
/// for the size it would like, never saying how much room there is, so a long name was drawn over the
/// buttons on either side.
///
/// The room is taken whole and the pill centred in it, so every surah's title keeps one centre, midway
/// between the back button and the pair on the other side. Left to the bar, a name that no longer fitted the
/// middle of the screen went hard against the back button, and a short one did not: the title jumped from
/// surah to surah as the pages turned.
struct TitlePillRoom: Layout {
    let width: CGFloat
    /// The pill stands at the start of the room, beside the back button.
    var leading = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let pill = subviews.first?.sizeThatFits(offer) else { return .zero }
        return CGSize(width: width.isFinite ? width : pill.width, height: pill.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: leading ? bounds.minX : bounds.midX, y: bounds.midY),
                              anchor: leading ? .leading : .center, proposal: offer)
    }

    private var offer: ProposedViewSize { ProposedViewSize(width: width, height: nil) }
}
#endif

/// The round button of a card's or a line's header: ▶ and ⋯ on every ayah, hadith and summary line. The glass is the
/// 28 pt slot, the height of the reference pill beside it, not the glyph's 25: hugging the glyph, the button read 3 pt
/// shorter than the pill (Abu, 2026-11-16: "make sure the ellipses button height" matches, in every ayah and hadith row).
struct RowCircleIcon: View {
    static let side: CGFloat = 28

    private let systemName: String
    private let tint: Color
    private let small: Bool

    init(_ systemName: String, tint: Color, small: Bool = false) {
        self.systemName = systemName
        self.tint = tint
        self.small = small
    }

    var body: some View {
        Image(systemName: systemName)
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: small ? 19 : 25, height: small ? 19 : 25)
            .foregroundColor(tint)
            .frame(width: small ? 22 : Self.side, height: small ? 22 : Self.side)
            .contentSurface(inRow: true)
            .contentShape(Rectangle())
    }
}

/// A menu with optional, explicitly named shortcuts. Single tap always opens the original menu.
/// VoiceOver keeps native menu activation; shortcuts are also exposed as named accessibility actions.
///
/// THE COST OF A DOUBLE TAP. With `doubleTap` set, the single tap cannot fire until the double-tap
/// recognizer has failed, so every plain tap opens the menu one double-tap interval late (about a third
/// of a second: `GridTileHoldLayer` wires `tap.require(toFail: doubleTap)`, and UIKit's interval is not
/// tunable). A `hold` alone costs a tap nothing: the hold fails the moment the finger lifts early. So a
/// control whose first job is to open its menu takes a hold shortcut, not a double tap: the tabs' ⋯ menus
/// since 2026-10-26 (the wait read as lag beside the Adhan tab's shortcut-free menu), and since
/// 2026-11-01 every other menu button too, the readers' play buttons, the ayah and hadith ▶ and ⋯, the
/// history pills (Abu: "lag for when I touch play menu surah, check all menus"). No caller passes
/// `doubleTap` any more; the parameter stays for a control whose shortcut IS the common action and whose
/// menu is the rarer tap, where the wait would be the price of that shortcut.
struct MenuShortcut {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }
}

struct ShortcutMenu<Content: View, Label: View>: View {
    var doubleTap: MenuShortcut? = nil
    var hold: MenuShortcut? = nil
    /// The square the label fills while the shortcut layer draws it, for a toolbar item: that item is
    /// not a button, so its glass takes the label's size plus the bar's 4 pt a side (36 makes the 44 pt
    /// circle the gear beside it wears; 44 made a 52 x 44 ellipse, measured 2026-10-18). Never on the
    /// native menu, whose toolbar button already sizes its glass: a 44 pt label inside it stretched the
    /// Adhan tab's circle the same way.
    var shortcutLabelSize: CGFloat? = nil
    @ViewBuilder let content: () -> Content
    @ViewBuilder let label: () -> Label

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverOn
    @StateObject private var availability = GridTileMenuHold()
    @State private var isPressed = false
    @State private var menuRequest = 0

    private var hint: String {
        var parts = [String(localized: "Tap for menu.")]
        if let doubleTap { parts.append(String(localized: "Double tap to \(doubleTap.title.midSentence).")) }
        if let hold { parts.append(String(localized: "Hold to \(hold.title.midSentence).")) }
        return parts.joined(separator: " ")
    }

    var body: some View {
        control
            .accessibilityHint(voiceOverOn ? String(localized: "Actions are also available in the menu.") : hint)
            .modifier(MenuShortcutAccessibilityAction(shortcut: doubleTap))
            .modifier(MenuShortcutAccessibilityAction(shortcut: hold))
    }

    @ViewBuilder private var control: some View {
        if #available(iOS 17.4, *), !voiceOverOn, !availability.isUnavailable,
           doubleTap != nil || hold != nil {
            label()
                .frame(width: shortcutLabelSize, height: shortcutLabelSize)
                .contentShape(Rectangle())
                // A native menu tints its label; this one is drawn outside any button, so it says so
                // (the ⋯ of every tab with a shortcut came out white beside the Adhan tab's accent one).
                .foregroundStyle(.tint)
                .opacity(isPressed ? 0.55 : 1)
                .background(
                    SwiftUI.Menu { content() } label: { Color.clear }
                        .fixedMenuOrder()
                        .menuIndicator(.hidden)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                )
                .overlay(
                    GridTileHoldLayer(isEnabled: isEnabled, isPressed: $isPressed, onTap: {},
                                      tapOpensMenu: true, onDoubleTap: doubleTap?.action,
                                      onHold: hold?.action, menuRequest: menuRequest,
                                      onUnavailable: { availability.markUnavailable() })
                )
                .pointerHighlight(Circle())
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { menuRequest += 1 }
        } else {
            SwiftUI.Menu { content() } label: { label() }
                .fixedMenuOrder()
        }
    }
}

private struct MenuShortcutAccessibilityAction: ViewModifier {
    let shortcut: MenuShortcut?

    @ViewBuilder func body(content: Content) -> some View {
        if let shortcut {
            content.accessibilityAction(named: Text(shortcut.title), shortcut.action)
        } else {
            content
        }
    }
}

/// The fast hold's one tunable and its kill switch. See `GridTileMenu`.
final class GridTileMenuHold: ObservableObject {
    static let shared = GridTileMenuHold()

    /// Half the system's delay. Shorter than this and a thumb resting before a scroll opens menus.
    static let duration: TimeInterval = 0.25

    /// Set the first time a hold finds no menu button to fire: every tile then falls back to the
    /// system `Menu(primaryAction:)`, slow but certain, for the rest of the run.
    @Published private(set) var isUnavailable = false

    func markUnavailable() {
        if !isUnavailable { isUnavailable = true }
    }
}

/// The clear UIKit layer over a fast-hold tile: tap runs the tile's action, a short hold (or a
/// secondary click, for a pointer) opens the anchor menu underneath.
///
/// RIGHT CLICK (2026-09-29, Abu: "Right click doesnt work on grids on mac"). On a Mac running the app as
/// Designed for iPad, and on an iPad trackpad, a secondary click does not arrive as a touch at all (the
/// app does not opt into indirect input events), so the secondary-button tap below never fired. UIKit
/// sends a right click to a context-menu interaction instead, and the layer covers the anchor, so the
/// click found none. On the pad idiom (which a Mac is, here) the layer now carries one. It stands aside
/// for a finger: the interaction's own hold comes after the fast hold has opened the menu, and a second
/// open there dismissed it (and could flip every tile to the slow fallback), so it answers only while
/// the hold recognizer holds no touch and has not just opened the menu.
private struct GridTileHoldLayer: UIViewRepresentable {
    let isEnabled: Bool
    @Binding var isPressed: Bool
    let onTap: () -> Void
    var tapOpensMenu = false
    var onDoubleTap: (() -> Void)? = nil
    var onHold: (() -> Void)? = nil
    var menuRequest = 0
    var onUnavailable: () -> Void = { GridTileMenuHold.shared.markUnavailable() }

    func makeUIView(context: Context) -> HoldView {
        let view = HoldView()
        view.backgroundColor = .clear
        view.install()
        return view
    }

    func updateUIView(_ view: HoldView, context: Context) {
        view.onUnavailable = onUnavailable
        view.tapOpensMenu = tapOpensMenu
        view.onDoubleTap = onDoubleTap
        view.onHold = onHold
        view.doubleTapRecognizer?.isEnabled = onDoubleTap != nil
        view.onTap = onTap
        if view.menuRequest != menuRequest {
            view.menuRequest = menuRequest
            DispatchQueue.main.async { [weak view] in view?.openMenu() }
        }
        view.isUserInteractionEnabled = isEnabled
        view.onPressChange = { pressed in
            if isPressed != pressed { isPressed = pressed }
        }
    }

    final class HoldView: UIView, UIContextMenuInteractionDelegate, UIGestureRecognizerDelegate {
        var onTap: () -> Void = {}
        var tapOpensMenu = false
        var onDoubleTap: (() -> Void)?
        var onHold: (() -> Void)?
        var menuRequest = 0
        var onUnavailable: () -> Void = {}
        weak var doubleTapRecognizer: UITapGestureRecognizer?
        var onPressChange: (Bool) -> Void = { _ in }
        private weak var holdRecognizer: UILongPressGestureRecognizer?
        /// When the menu last opened here, by any route. Two routes answering one press (the fast hold,
        /// then the interaction's own hold) opened it twice, and the second open dismissed it.
        private var openedAt: Date = .distantPast
        private var openedJustNow: Bool { Date().timeIntervalSince(openedAt) < 1.5 }

        func install() {
            let hold = UILongPressGestureRecognizer(target: self, action: #selector(held(_:)))
            hold.minimumPressDuration = GridTileMenuHold.duration
            hold.delegate = self
            addGestureRecognizer(hold)
            holdRecognizer = hold

            let doubleTap = UITapGestureRecognizer(target: self, action: #selector(doubleTapped))
            doubleTap.numberOfTapsRequired = 2
            doubleTap.require(toFail: hold)
            addGestureRecognizer(doubleTap)
            doubleTapRecognizer = doubleTap

            // The single tap waits for the double tap only on controls offering that shortcut.
            let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
            tap.require(toFail: hold)
            tap.require(toFail: doubleTap)
            addGestureRecognizer(tap)

            // Never after a hold: on the iPadOS 26.5 simulator this recognizer also took a finger held
            // about a second, and its second open at the lift closed the menu the hold had opened (0 of
            // 10 long holds kept their menu; measured 2026-09-29). A real right click is quick, so the
            // hold has failed by its lift.
            let secondary = UITapGestureRecognizer(target: self, action: #selector(secondaryClicked))
            secondary.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.indirectPointer.rawValue)]
            secondary.buttonMaskRequired = .secondary
            secondary.require(toFail: hold)
            addGestureRecognizer(secondary)

            if UIDevice.current.userInterfaceIdiom == .pad {
                addInteraction(UIContextMenuInteraction(delegate: self))
            }
        }

        // SwiftUI installs a row's context menu on its UIKit cell, even when the modifier is on
        // just the text. That recognizer must wait for a control's sheet shortcut. Panning stays
        // independent so scrolling still cancels a hold as soon as the finger moves.
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            guard onHold != nil, gestureRecognizer === holdRecognizer,
                  let owner = otherGestureRecognizer.view, owner !== self,
                  isDescendant(of: owner), !(otherGestureRecognizer is UIPanGestureRecognizer) else { return false }
            return otherGestureRecognizer is UILongPressGestureRecognizer
                || owner.interactions.contains { $0 is UIContextMenuInteraction }
        }

        /// A right click: the anchor's own menu at the pointer when its button exposes one, else the
        /// anchor opened the way a hold opens it.
        func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
                                    configurationForMenuAtLocation location: CGPoint) -> UIContextMenuConfiguration? {
            guard isUserInteractionEnabled, !openedJustNow else { return nil }
            if let hold = holdRecognizer,
               hold.numberOfTouches > 0 || hold.state == .began || hold.state == .changed {
                return nil
            }
            if let menu = (anchorButton() as? UIButton)?.menu {
                openedAt = Date()
                Settings.shared.hapticFeedback()
                return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ in menu }
            }
            DispatchQueue.main.async { [weak self] in self?.openMenu() }
            return nil
        }

        @objc private func tapped() {
            if tapOpensMenu { openMenu() } else { onTap() }
        }

        @objc private func doubleTapped() { onDoubleTap?() }

        @objc private func secondaryClicked() {
            if !openedJustNow { openMenu() }
        }

        @objc private func held(_ recognizer: UILongPressGestureRecognizer) {
            guard recognizer.state == .began else { return }
            onPressChange(false)
            if let onHold {
                // Suppress a later pointer context-menu callback for the same physical hold.
                openedAt = Date()
                onHold()
            } else {
                openMenu()
            }
        }

        func openMenu() {
            openedAt = Date()
            onPressChange(false)
            guard #available(iOS 17.4, *), let button = anchorButton() else {
                onUnavailable()
                return
            }
            // The system's hold buzzes as its menu opens; a programmatic open is silent without this.
            Settings.shared.hapticFeedback()
            button.performPrimaryAction()
        }

        /// The anchor `Menu`'s button: the menu-as-primary-action control sharing this tile's frame.
        /// Searched from the window down on each hold (a few hundred views, once per press) rather
        /// than cached, because a lazy grid recycles both this view and the button.
        private func anchorButton() -> UIControl? {
            guard let window else { return nil }
            let mine = convert(bounds, to: nil)
            var best: (control: UIControl, distance: CGFloat)?
            func walk(_ view: UIView) {
                if let control = view as? UIControl, control.showsMenuAsPrimaryAction,
                   control.contextMenuInteraction != nil {
                    let theirs = control.convert(control.bounds, to: nil)
                    let centerDistance = abs(theirs.midX - mine.midX) + abs(theirs.midY - mine.midY)
                    let sizeDistance = abs(theirs.width - mine.width) + abs(theirs.height - mine.height)
                    let distance = centerDistance + sizeDistance
                    // Toolbars inset the native menu button (e.g. 48×36 around a 44×44 label).
                    // Match its center while allowing those insets, without accepting a neighboring
                    // control. Grid tiles retain their original exact-frame match.
                    let matches = tapOpensMenu
                        ? centerDistance < 4 && sizeDistance < 40
                        : distance < 4
                    if matches, distance < (best?.distance ?? .greatestFiniteMagnitude) {
                        best = (control, distance)
                    }
                }
                for child in view.subviews where !child.isHidden { walk(child) }
            }
            walk(window)
            return best?.control
        }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            super.touchesBegan(touches, with: event)
            onPressChange(true)
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            super.touchesEnded(touches, with: event)
            onPressChange(false)
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            super.touchesCancelled(touches, with: event)
            onPressChange(false)
        }
    }
}

/// A section header's title with its controls (the Today pill, a count, a fold button) trailing it on
/// one line when both fit, and under it when they don't, at the trailing edge either way (Abu,
/// 2026-12-15: "make sure it's on the right side not leading side"). Squeezed onto one line in an iPad sidebar the
/// title wrapped mid-word ("YOUR SUM- / MARY") beside a pill reading "To- / da / y" (2026-09-29).
/// Between the two, a title a little too long for the line shrinks up to a fifth first
/// (`HeaderLineLayout`): "NEED A HAND?" missed a sidebar's line by a few points and would otherwise
/// have left its count and chevron alone on a second line. Before iOS 16 (no `ViewThatFits`) it is the
/// one line it always was.
struct AdaptiveSectionHeader<Title: View, Controls: View>: View {
    var forceStacked = false
    @ViewBuilder let title: () -> Title
    @ViewBuilder let controls: () -> Controls

    private var stacked: some View {
        VStack(alignment: .leading, spacing: 8) {
            title()
            HStack(spacing: 8) { controls() }
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    var body: some View {
        if forceStacked {
            stacked
        } else if #available(iOS 16.0, *) {
            ViewThatFits(in: .horizontal) {
                HeaderLineLayout {
                    title()
                        .lineLimit(1)
                        .minimumScaleFactor(HeaderLineLayout.minimumScale)
                    HStack(spacing: 8) { controls() }
                        .fixedSize()
                }
                stacked
            }
        } else {
            LegacyHeaderLine(title: title, controls: controls)
        }
    }
}

/// A label beside its controls (subview 0 at the leading edge, subview 1 at the trailing edge), the
/// label free to wrap to `maxLines` lines in the room the controls leave. Its IDEAL width is the
/// narrowest line on which the label still takes no more than `maxLines` lines, so in a `ViewThatFits`
/// the stacked alternative takes over before the label is squeezed so narrow it breaks inside a word:
/// "Show- / ing / prayer / s for" beside the day stepper at the largest standard text size
/// (2026-12-10), where "Showing prayers / for" beside it at the usual size is fine.
@available(iOS 16.0, watchOS 9.0, *)
struct LabelBesideLayout: Layout {
    var spacing: CGFloat = 12
    var maxLines = 2

    /// The narrowest width at which the label takes `maxLines` lines or fewer, found by halving.
    private func narrowestLabelWidth(_ label: LayoutSubview) -> CGFloat {
        let line = label.sizeThatFits(.unspecified)
        // Half a line of slack: two lines measure a hair over twice one, and three are a whole line more.
        let tallest = line.height * (CGFloat(maxLines) + 0.5)
        var tooNarrow = line.width / CGFloat(max(maxLines, 1)) - 1
        var wide = line.width
        for _ in 0..<12 where wide - tooNarrow > 1 {
            let middle = (tooNarrow + wide) / 2
            if label.sizeThatFits(ProposedViewSize(width: middle, height: nil)).height <= tallest {
                wide = middle
            } else {
                tooNarrow = middle
            }
        }
        return wide.rounded(.up)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let controls = subviews[1].sizeThatFits(.unspecified)
        let width = proposal.width ?? (narrowestLabelWidth(subviews[0]) + spacing + controls.width)
        let room = max(width - spacing - controls.width, 0)
        let label = subviews[0].sizeThatFits(ProposedViewSize(width: room, height: nil))
        return CGSize(width: width, height: max(label.height, controls.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let controls = subviews[1].sizeThatFits(.unspecified)
        let room = max(bounds.width - spacing - controls.width, 0)
        subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading,
                          proposal: ProposedViewSize(width: room, height: nil))
        subviews[1].place(at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing, proposal: .unspecified)
    }
}

/// `AdaptiveSectionHeader` before iOS 16: the one line it always was. Its own view, not an `HStack`
/// written in the `else` above: with Al-Islam's floor at iOS 16 (2026-10-09), a several-child builder
/// inside a dead `#available` branch made the compiler warn twice (no `buildLimitedAvailability`, and a
/// `TupleContent` conformance it can only promise from iOS 26). Kept rather than deleted because
/// Al-Quran and Al-Adhan still ship this file on iOS 15.
private struct LegacyHeaderLine<Title: View, Controls: View>: View {
    let title: () -> Title
    let controls: () -> Controls

    var body: some View {
        HStack(spacing: 8) {
            title()
            Spacer()
            controls()
        }
    }
}

/// One header line: the title (subview 0) at the leading edge, the controls (subview 1) at the
/// trailing edge, both centred vertically. Its IDEAL width is the tightest line it can make, the title
/// at `minimumScale`, so `ViewThatFits` takes it whenever the shrunk title fits; placed, the title gets
/// all the room the controls leave, and scales only as far as it must.
@available(iOS 16.0, *)
struct HeaderLineLayout: Layout {
    static let minimumScale: CGFloat = 0.8
    var spacing: CGFloat = 8

    /// The title's ideal width times this is the least room it can take on the line. A little above
    /// `minimumScale`: an icon beside the words does not shrink with them.
    private static let fitFactor: CGFloat = 0.85

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let title = subviews[0].sizeThatFits(.unspecified)
        let controls = subviews[1].sizeThatFits(.unspecified)
        let width = proposal.width ?? (title.width * Self.fitFactor + spacing + controls.width)
        let titleWidth = min(title.width, max(width - spacing - controls.width, 0))
        let titleHeight = subviews[0].sizeThatFits(ProposedViewSize(width: titleWidth, height: nil)).height
        return CGSize(width: width, height: max(titleHeight, controls.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let title = subviews[0].sizeThatFits(.unspecified)
        let controls = subviews[1].sizeThatFits(.unspecified)
        let titleWidth = min(title.width, max(bounds.width - spacing - controls.width, 0))
        subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading,
                          proposal: ProposedViewSize(width: titleWidth, height: nil))
        subviews[1].place(at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing,
                          proposal: ProposedViewSize(width: controls.width, height: controls.height))
    }
}
#endif

/// A name and its value on one line when both fit at full size (the name leading, the value trailing),
/// and the value on its own line under the name when they don't. For the rows where the value used
/// to shrink and then cut instead: "Last Listened Surah" beside "Al-..." at the largest standard text
/// size, a language row whose value was squeezed to a sliver (Abu, 2026-12-10: "it's chopped").
///
/// A `Layout`, not a `ViewThatFits`: it answers one size for one width, so a List row measures the
/// form it draws (`ViewThatFits` in a List row measured the taller form while the shorter one drew,
/// `SummaryRow`). Before iOS 16 it is the one line it always was.
struct BesideOrBelow<Name: View, Value: View>: View {
    /// Between the name and the value on one line.
    var spacing: CGFloat = 8
    /// Between the name and the value when the value drops under it.
    var lineSpacing: CGFloat = 2
    @ViewBuilder let name: () -> Name
    @ViewBuilder let value: () -> Value

    var body: some View {
        // One view by its type in a List row (`OneRow`).
        OneRow {
            if #available(iOS 16.0, watchOS 9.0, *) {
                BesideOrBelowLayout(spacing: spacing, lineSpacing: lineSpacing) {
                    name()
                    value()
                }
            } else {
                LegacyBesideLine(spacing: spacing, name: name, value: value)
            }
        }
    }
}

/// `BesideOrBelow`'s two pieces, subview 0 the name and subview 1 the value.
@available(iOS 16.0, watchOS 9.0, *)
struct BesideOrBelowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 2

    /// Whether both pieces fit one line of `width` at their full, unwrapped size.
    private func fitsBeside(_ subviews: Subviews, width: CGFloat?) -> Bool {
        guard let width, width.isFinite else { return true }
        let name = subviews[0].sizeThatFits(.unspecified).width
        let value = subviews[1].sizeThatFits(.unspecified).width
        return name + spacing + value <= width + 0.5
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        if fitsBeside(subviews, width: proposal.width) {
            let name = subviews[0].sizeThatFits(.unspecified)
            let value = subviews[1].sizeThatFits(.unspecified)
            return CGSize(width: proposal.width ?? (name.width + spacing + value.width),
                          height: max(name.height, value.height))
        }
        let width = proposal.width ?? 0
        let name = subviews[0].sizeThatFits(ProposedViewSize(width: width, height: nil))
        let value = subviews[1].sizeThatFits(ProposedViewSize(width: width, height: nil))
        return CGSize(width: width, height: name.height + lineSpacing + value.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        if fitsBeside(subviews, width: bounds.width) {
            let value = subviews[1].sizeThatFits(.unspecified)
            subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading,
                              // Never under its own full width: `fitsBeside` forgives half a point, and
                              // a name offered that half point less than it needs wraps.
                              proposal: ProposedViewSize(width: max(bounds.width - spacing - value.width,
                                                                    subviews[0].sizeThatFits(.unspecified).width), height: nil))
            subviews[1].place(at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing, proposal: .unspecified)
        } else {
            let column = ProposedViewSize(width: bounds.width, height: nil)
            let name = subviews[0].sizeThatFits(column)
            subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.minY), anchor: .topLeading, proposal: column)
            subviews[1].place(at: CGPoint(x: bounds.minX, y: bounds.minY + name.height + lineSpacing),
                              anchor: .topLeading, proposal: column)
        }
    }
}

/// `BesideOrBelow` before iOS 16 (Al-Quran and Al-Adhan still ship this file on iOS 15): one line.
/// Its own view so the dead `#available` branch above holds one child (see `LegacyHeaderLine`).
private struct LegacyBesideLine<Name: View, Value: View>: View {
    let spacing: CGFloat
    let name: () -> Name
    let value: () -> Value

    var body: some View {
        HStack(spacing: spacing) {
            name()
            Spacer(minLength: 0)
            value()
        }
    }
}

// MARK: - Summary tile grid

/// The YOUR SUMMARY tiles' grid (the Quran and Hadith tabs), and every other small grid that is a List
/// row's content. Not lazy: inside a List row a `LazyVGrid` answered 246 pt and then 242 pt for the
/// same width on consecutive self-sizing passes, and iOS 26's collection view traps on a row that
/// never settles ("stuck in a recursive layout loop"). It took real Last Listened tiles and juz sort,
/// whose section index narrows every row, to land there (six crashes on 2026-10-07, reproduced
/// 2026-10-09); the iPad sidebar's narrow rows hit it too. A grid in a List row is built whole anyway,
/// so the laziness bought nothing. Here, with no `#if`, because the Adhan and Islam grids use it too
/// and Al-Adhan compiles none of the Quran folder.
///
/// The grid rows one List row holds where a grid is long (bookmarks, the 99 Names, the 604 pages):
/// `tileGridChunk(columns:)` tiles per List row, the rest in further rows, so the List keeps
/// virtualizing. ONE row, down from the 24 tiles of 2026-10-09: scrolling the pages sort in grid
/// mode spent 70% of its main-thread time re-laying out the visible chunk cells, and a cell of 24
/// ayah tiles - each with glass, a hold layer and a menu - is what every scroll frame re-laid out
/// (Abu, 2026-10-22: "604 items and it gets really laggy"). Measured over the same six swipes on
/// the simulator: 4349 ms of main thread with 24 tiles a row, 3644 with three rows a List row,
/// 3424 with one, against 3078 for the plain list; the 183 ms and 110 ms hitches at the old chunk
/// boundaries are gone. The chunk follows the column count so a row is never short; a rotation that
/// changes the columns re-identifies the rows, which the grid rebuilds anyway (checked live).
let tileGridRowsPerChunk = 1

/// Tiles per List row of a chunked grid with `columns` columns (see `tileGridRowsPerChunk`).
func tileGridChunk(columns: Int) -> Int { max(1, columns) * tileGridRowsPerChunk }

/// The same for a grid that takes more columns on a wide page (`SummaryTileGrid.wide`): enough tiles
/// that the row is full whichever of the two counts the width allows.
func tileGridChunk(columns: Int, wide: Int) -> Int {
    #if os(iOS)
    if UIDevice.current.userInterfaceIdiom == .pad, wide > columns {
        return (wide.isMultiple(of: columns) ? wide : wide * columns) * tileGridRowsPerChunk
    }
    #endif
    return tileGridChunk(columns: columns)
}

/// The columns of a tab's tile grids (the Quran tab's bookmarks, favorites and surahs; the Hadith
/// tab's bookmarks, books and a book's chapters): two across. A phone held in landscape doubles the
/// columns rather than each tile's width, which left a name adrift in a field of empty glass; the
/// accessibility text sizes step down a column, where two cut the names to "...الفَ". One rule for
/// both tabs (2026-12-13): the Hadith grids were two on every width until then.
func tabGridColumnCount(accessibilitySize: Bool, compactHeight: Bool) -> Int {
    if accessibilitySize { return compactHeight ? 2 : 1 }
    return compactHeight ? 4 : 2
}

/// A List row's default leading / trailing content inset on iOS 26 (measured: the tiles of a
/// default-inset row start 16 pt inside the section card, in both list styles). Restated by the rows
/// that must set `listRowInsets` themselves, since the modifier takes all four edges at once.
let listRowDefaultInset: CGFloat = 16

/// A List row's default top / bottom content inset on iOS 26 (30 pt measured between two default
/// rows' content on the iPhone, 15 a side). See `listRowDefaultInset`.
let listRowDefaultVerticalInset: CGFloat = 15

/// The air the Quran grids keep above their first row and below their last, in place of the vertical
/// insets their rows give up: the default inset plus the 4 pt the grid always had there.
let tileGridOuterInset: CGFloat = listRowDefaultVerticalInset + 4

extension View {
    /// One List row of a grid chunked by `chunk` tiles (`tileGridChunk(columns:)`), starting at tile
    /// `start` of `count`: no separator, and the grid's own row gap (`spacing`) drawn INSIDE the row
    /// where two chunks meet, with the row's vertical insets at zero so the List adds nothing of its
    /// own there. `horizontalInset` is the tiles' distance from the cell's edges (the List's default,
    /// unless the grid used to pad out of it) and `outerInset` the air above the first row and below
    /// the last, in place of the vertical insets the rows give up.
    ///
    /// It used to take the List's inter-row spacing back with -10 pt of padding on each side of the
    /// seam (30 pt measured on the iPhone, 10 wanted). That made the tiles overflow their cells by
    /// 10 pt, and the seam was only right while the List really did add 30: on the Mac it added
    /// nothing, the two rows' glass tiles overlapped by 20 pt, and Liquid Glass drew the overlap as a
    /// bright band across the tiles above every seam (Abu, 2026-10-22, tiles 23/24). A tile now never
    /// leaves its cell, so a List that spaces its rows differently can at most widen the seam, never
    /// collide two glass shapes. The horizontal insets are the List's default (`listRowDefaultInset`)
    /// restated, because `listRowInsets` takes all four edges at once.
    @ViewBuilder
    func tileGridChunkRow(start: Int, count: Int, chunk: Int, spacing: CGFloat = 10,
                          horizontalInset: CGFloat = listRowDefaultInset,
                          outerInset: CGFloat = tileGridOuterInset) -> some View {
        let first = start == 0
        let last = start + chunk >= count
        let padded = self
            .padding(.top, first ? WatchMetric.pick(outerInset, watch: 0) : 0)
            // The watch's List keeps its own few points between two rows.
            .padding(.bottom, WatchMetric.pick(last ? outerInset : spacing, watch: 0))
        #if os(iOS)
        padded
            .listRowInsets(EdgeInsets(top: 0, leading: horizontalInset, bottom: 0, trailing: horizontalInset))
            .listRowSeparator(.hidden)
        #else
        // On the wrist the tiles are the cards: no card around them, and the width of the face.
        padded
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        #endif
    }
}

/// One List row, whatever is inside it. Wrap a row that is a bare branch: an `if / else`, a `switch`,
/// an `if #available`.
///
/// A List row must be ONE view by its type. A row that is a bare branch (those, an `if let`, an
/// `AnyView`, a conditional modifier on the row; a `Group` round it changes nothing) is "one of
/// several views" to SwiftUI: it cannot read how many rows the ForEach makes off the type, so it
/// counts them by BUILDING them. Measured 2026-11-18, on a 60-row test list and on the app's own:
/// - every run of the screen's body builds every row of the ForEach, not just those near the screen
///   (60 of 60 against 34; Hadith History built all 166 of its rows each time);
/// - once the list has scrolled a screen or so (about 20 frames), it has forgotten the rows it
///   left, and the next run of the body tells the collection view to DELETE them and INSERT them
///   again. UIKit then forgets their measured heights (Hadith History: the content 714 pt shorter
///   in one frame, the scroll bar jumping). At rest it holds the visible rows still; in the middle
///   of a scroll the list leapt to other rows and rebuilt a screenful, cross-faded (Abu,
///   2026-11-17: "Why are rows being remade as I'm scrolling down Quran view").
///
/// Inside one real container the row is one view again: the List counts it without building it and
/// never forgets it. The ZStack here stacks nothing; it is that container.
///
/// Two things it cannot do:
/// - Carry the row's own modifiers. `listRowInsets`, `listRowBackground`, `listRowSeparator`,
///   `swipeActions`, `id` and `tag` speak to the CELL, and from inside a container they never
///   reach it: put them on the `OneRow`, not in it.
/// - Stand in for an optional row (`if let x { row }`): it would show an empty row where there was
///   none. Move that branch into the DATA (filter or resolve before the ForEach).
///
/// A branch round a whole Section or round the ForEach is harmless, and so is one row per Section.
struct OneRow<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ZStack { content }
    }
}

extension Sequence {
    /// Each element beside what `find` looks up for it, the elements it finds nothing for left out.
    ///
    /// For a ForEach whose row needs something found per element (the surah a bookmark names, the
    /// book a history entry is from): `ForEach(items.paired { lookup($0) }, id: \.item.id)`. The
    /// row then takes what was found and is never an `if let`, which is the fix `OneRow` cannot
    /// give an optional row.
    func paired<Found>(with find: (Element) -> Found?) -> [(item: Element, found: Found)] {
        compactMap { item in find(item).map { (item: item, found: $0) } }
    }
}

/// Labels that sit side by side as equals (a row of prayer names, the tiles of one board) shrink
/// TOGETHER when room runs short, never one by one. `.minimumScaleFactor` on each label shrinks only
/// the long ones: in the One Row at large text "Maghrib" came out smaller than "Asr" beside it, and at
/// the largest sizes "Shurooq" still cut to "Shur..." (Abu, 2026-12-10: "it's chopped"). This lays the
/// content out at the reader's own text size, then one and two sizes smaller, the whole group at once,
/// and when even that won't fit it gives way to `fallback` (a scroller, a second line) instead of
/// shrinking further or cutting a word.
///
/// Each try is judged by its IDEAL width, the room it asks for when offered unlimited width, so the
/// content must ask honestly: `SummaryTileGrid` (every cell as wide as the widest), or text that does
/// not stretch. And the labels inside drop their own `.minimumScaleFactor`, which would hide the very
/// overflow this measures.
struct ShrinkTogether<Content: View, Fallback: View>: View {
    @ViewBuilder let content: () -> Content
    @ViewBuilder let fallback: () -> Fallback

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if #available(iOS 16.0, watchOS 9.0, *) {
            ViewThatFits(in: .horizontal) {
                content()
                content().dynamicTypeSize(smaller(by: 1))
                content().dynamicTypeSize(smaller(by: 2))
                fallback()
            }
        } else {
            content()
        }
    }

    /// The text size `steps` below the reader's, stopping at the smallest.
    private func smaller(by steps: Int) -> DynamicTypeSize {
        let sizes = DynamicTypeSize.allCases
        guard let index = sizes.firstIndex(of: typeSize) else { return typeSize }
        return sizes[max(index - steps, 0)]
    }
}

extension View {
    /// Turns a trimmed `Circle` so its ring begins at the top and fills clockwise, in every language: read
    /// right to left, a plain `rotationEffect(.degrees(-90))` is mirrored and the ring began at its foot
    /// (2026-12-15; the last eight such rings moved here 2026-12-16).
    func ringFromTop() -> some View {
        rotationEffect(.degrees(-90)).environment(\.layoutDirection, .leftToRight)
    }

    /// For a ring that fills as its screen opens: placed by its parent as one piece, outside the fill's
    /// animation, so only the fill moves (Abu, 2026-12-20, on the badge sheet: "the circle comes later
    /// from top left"). Without it the sheet's first layout lands in the same update as the fill, and the
    /// ring slides in from the corner while it fills. iOS 17; before that, start the fill once the screen
    /// has settled (`fillOnceSettled`).
    @ViewBuilder
    func placedAsOnePiece() -> some View {
        if #available(iOS 17.0, watchOS 10.0, *) {
            geometryGroup()
        } else {
            self
        }
    }

    /// Fills a ring from empty when its screen appears and empties it when it goes. On iOS 17 the ring is
    /// placed as one piece (`placedAsOnePiece`), so it can start at once; before that it waits for the
    /// screen's first layout, or the ring would slide in from the corner.
    func fillOnceSettled(_ filled: Binding<Bool>) -> some View {
        modifier(FillOnceSettled(filled: filled))
    }
}

private struct FillOnceSettled: ViewModifier {
    @Binding var filled: Bool

    func body(content: Content) -> some View {
        content
            .task {
                if #unavailable(iOS 17.0, watchOS 10.0) {
                    try? await Task.sleep(nanoseconds: 80_000_000)
                }
                filled = true
            }
            .onDisappear { filled = false }
    }
}

#if os(watchOS)
/// A tile on the wrist: a name over its number, on the prayer tiles' own surface. For a `SummaryTileGrid`,
/// whose rows stretch every tile to the tallest.
struct WatchTile: View {
    let title: String
    let detail: String
    let tint: Color
    /// The Arabic name across from the number.
    var trailing: String? = nil

    var body: some View {
        VStack(spacing: 0) {
            Text(verbatim: title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.primary)

            HStack(spacing: 4) {
                Text(verbatim: detail.localizedDigits)
                    .foregroundStyle(tint)
                    .monospacedDigit()
                if let trailing {
                    Text(verbatim: trailing)
                        .arabicName(.footnote, face: .quran)
                        .foregroundStyle(.secondary)
                }
            }
            .font(.footnote.weight(.medium))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, 4)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentSurface(clear: true, rectangle: true, flat: true)
        .contentShape(Rectangle())
    }
}
#endif

// MARK: - A split view's wide column

/// One page for a split view's wide column (`DetailColumn`).
struct DetailPage: Identifiable {
    let id = UUID()
    let build: () -> AnyView
}

/// The wide column of a split view (iPad and Mac), as its sidebar opens pages in it. A tab with a
/// sidebar holds one, hands it down the sidebar (`\.detailColumn`) and puts `detailPages(_:)` on what
/// the column shows.
///
/// Why the sidebar never pushes by itself: a push from there (`navigationDestination(isPresented:)`, or
/// a `NavigationLink(destination:)` in a List without a selection) does open in the wide column, but it
/// REPLACES what the column declares and nothing brings that back. After About, Today, Stats or
/// one search result, every surah, chapter and resource lit up when tapped and never opened, until the
/// app was started again (the Quran, Hadith and Islam tabs alike, iPadOS 27, 2026-12-16). Here the page
/// goes on the column's OWN stack, over the reader, with a Back button; the next page takes its place,
/// and choosing anything in the sidebar closes it.
///
/// The tab holds it in a plain `@State`: only `detailPages` observes it, so a page opening never runs
/// the tab's body again.
@MainActor
final class DetailColumn: ObservableObject {
    @Published private(set) var page: DetailPage?

    func open<Page: View>(@ViewBuilder _ page: @escaping () -> Page) {
        self.page = DetailPage { AnyView(page()) }
    }

    func close() {
        if page != nil { page = nil }
    }

    fileprivate func wentBack(from id: UUID) {
        if page?.id == id { page = nil }
    }
}

private struct DetailColumnKey: EnvironmentKey {
    static let defaultValue: DetailColumn? = nil
}

extension EnvironmentValues {
    /// Set inside a split view's sidebar, nil everywhere else.
    var detailColumn: DetailColumn? {
        get { self[DetailColumnKey.self] }
        set { self[DetailColumnKey.self] = newValue }
    }
}

extension View {
    /// The pages `column` opens, pushed over this view: the root of the wide column's own stack.
    func detailPages(_ column: DetailColumn) -> some View {
        modifier(DetailPages(column: column))
    }

    #if os(iOS)
    /// The same pages on the stack a narrow iPad or Mac window turns the split view into: a page open
    /// beside the list stays open when the window is made small, and goes back beside it when it grows.
    /// Nothing on an iPhone, which has no wide column to bring one from.
    @ViewBuilder
    func detailPagesInStack(_ column: DetailColumn) -> some View {
        if UIDevice.current.userInterfaceIdiom == .phone {
            self
        } else {
            detailPages(column)
        }
    }
    #endif
}

private struct DetailPages: ViewModifier {
    @ObservedObject var column: DetailColumn
    /// What the stack is showing. It follows `column.page`.
    @State private var shown: DetailPage?
    /// The page with something pushed over it, nil while the page itself is on top.
    @State private var covered: UUID?

    private static let still: Transaction = {
        var still = Transaction()
        still.disablesAnimations = true
        return still
    }()

    func body(content: Content) -> some View {
        content
            .pushDestination(item: Binding(
                get: { shown },
                set: { new in
                    guard new == nil, let left = shown else { return }
                    shown = nil
                    column.wentBack(from: left.id)
                }
            )) { page in
                page.build()
                    .id(page.id)
                    .onAppear { if covered == page.id { covered = nil } }
                    .onDisappear { covered = page.id }
            }
            .onChange(of: column.page?.id) { _ in follow() }
            // A page asked for before this stack was there (a launch argument, a window made wider), and
            // the second half of `follow`'s swap: the root is back, so the next page can go up.
            .onAppear { DispatchQueue.main.async(execute: raise) }
    }

    private func follow() {
        guard column.page != nil, let standing = shown else {
            shown = column.page
            return
        }
        // One page for another: in place. Never a pop and a push a moment apart: the stack reports the pop
        // after the push is up, takes it for a Back, and is left showing an empty page (2026-12-16).
        if covered != standing.id {
            withTransaction(Self.still) { shown = column.page }
            return
        }
        // Something is pushed over it, and would stay on top of the page that took its place: back to the
        // root, and up again once the root is there (`onAppear`; the delay only covers it never saying so).
        withTransaction(Self.still) { shown = nil }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: raise)
    }

    private func raise() {
        guard shown == nil, column.page != nil else { return }
        withTransaction(Self.still) { shown = column.page }
    }
}

/// A row that opens a page, wherever the row stands: a `NavigationLink` in a stack, and in a split
/// view's sidebar a button that opens the page in the wide column (`DetailColumn`).
///
/// A bare branch, not a `OneRow`: a label may bring the cell its own modifiers (`HadithRow`'s swipes), and
/// they would not reach the cell from inside a container. The List builds this body to count its rows,
/// which is cheap here: a branch between two single views, the label's own body left alone.
struct ColumnLink<Destination: View, Label: View>: View {
    @Environment(\.detailColumn) private var detailColumn

    /// False for a link that is not a whole row (a header's pill).
    var fillsRow = true
    /// What the tap does beside a wide column instead of opening `destination` over it: a hit that IS a
    /// place in the column's reader (a chapter, a hadith) goes there, with no page to come back from.
    /// False when it has no place there after all, and `destination` opens as usual.
    var select: (() -> Bool)? = nil
    @ViewBuilder let destination: () -> Destination
    @ViewBuilder let label: () -> Label

    var body: some View {
        #if os(iOS)
        if let detailColumn {
            Button {
                Settings.shared.hapticFeedback()
                // A push puts the keyboard away; this one opens beside it, under half a screen of keys.
                endEditing()
                if select?() != true { detailColumn.open(destination) }
            } label: {
                label()
                    .frame(maxWidth: fillsRow ? .infinity : nil, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            NavigationLink(destination: LazyDestination(build: destination)) { label() }
        }
        #else
        NavigationLink(destination: LazyDestination(build: destination)) { label() }
        #endif
    }
}

/// More columns for a `SummaryTileGrid` where there is the width for them.
struct WideColumns {
    let count: Int
    /// The narrowest a tile may come out: about its width on an iPhone.
    let tile: CGFloat

    init(_ count: Int, tile: CGFloat) {
        self.count = count
        self.tile = tile
    }

    /// A board of letters, seven, six or five across, whichever leaves the fewest gaps in its last row:
    /// the 28 letters in four rows of seven, the twelve special ones in two of six.
    static func letters(_ items: Int) -> WideColumns {
        func gaps(_ columns: Int) -> Int { (columns - items % columns) % columns }
        return WideColumns([7, 6, 5].min { gaps($0) < gaps($1) } ?? 7, tile: 84)
    }
}

/// `spacing` is the replaced grid's row spacing, and its column spacing too unless `columnSpacing`
/// says otherwise; `alignment: .top` stands for its `GridItem(alignment: .top)`, and anything else
/// centres a cell in its row. `adaptiveMinimum` stands for `GridItem(.adaptive(minimum:))`: as many
/// columns as fit at that width, the spare width shared out equally.
///
/// `wide` is the count for a wide page, an iPad's or a Mac's, where the phone's columns are tiles
/// twice the width of what is in them (2026-12-16). It is taken when each tile would still be
/// `WideColumns.tile` across, so the same grid in a sidebar or a narrow window keeps the phone's.
struct SummaryTileGrid<Content: View>: View {
    let columns: Int
    var wide: WideColumns? = nil
    let adaptiveMinimum: CGFloat?
    let spacing: CGFloat
    let columnSpacing: CGFloat
    let alignment: VerticalAlignment
    /// Arabic's reading order: the first cell on the right and each row running leftward, in either
    /// interface (Abu, 2026-11-30: the Tashkeel page's letters ran "left to right baa taa thaa but it
    /// should be right to left ... let's be consistent"). Only the ORDER turns: inside each cell the
    /// interface keeps its own direction, so a tile's English caption, star or chevron stays put.
    let rightToLeft: Bool
    let content: Content

    @Environment(\.layoutDirection) private var interfaceDirection

    init(columns: Int, wide: WideColumns? = nil, spacing: CGFloat = WatchMetric.pick(10, watch: 4), columnSpacing: CGFloat? = nil,
         alignment: VerticalAlignment = .center, rightToLeft: Bool = false, @ViewBuilder content: () -> Content) {
        self.columns = columns
        self.wide = wide
        self.adaptiveMinimum = nil
        self.spacing = spacing
        self.columnSpacing = columnSpacing ?? spacing
        self.alignment = alignment
        self.rightToLeft = rightToLeft
        self.content = content()
    }

    init(adaptiveMinimum: CGFloat, spacing: CGFloat = WatchMetric.pick(10, watch: 4), columnSpacing: CGFloat? = nil,
         alignment: VerticalAlignment = .center, rightToLeft: Bool = false, @ViewBuilder content: () -> Content) {
        self.columns = 1
        self.adaptiveMinimum = adaptiveMinimum
        self.spacing = spacing
        self.columnSpacing = columnSpacing ?? spacing
        self.alignment = alignment
        self.rightToLeft = rightToLeft
        self.content = content()
    }

    var body: some View {
        // One view by its type, as a List row must be (see `OneRow`: this is the row that taught it,
        // 52 of the surah grid's 57 rows deleted and inserted, surahs 31-40 swapped for 61-68). The
        // branch stays for the sibling apps' iOS 15.
        OneRow {
            if #available(iOS 16.0, watchOS 9.0, *) {
                EqualColumnsLayout(columns: columns, wideColumns: wide?.count, wideTile: wide?.tile ?? 0,
                                   adaptiveMinimum: adaptiveMinimum, spacing: spacing,
                                   columnSpacing: columnSpacing, alignment: alignment) { cells }
            } else {
                let cellAlignment: Alignment? = alignment == .top ? .top : nil
                let items = adaptiveMinimum.map {
                    [GridItem(.adaptive(minimum: $0), spacing: columnSpacing, alignment: cellAlignment)]
                } ?? Array(repeating: GridItem(.flexible(), spacing: columnSpacing, alignment: cellAlignment), count: columns)
                LazyVGrid(columns: items, alignment: .leading, spacing: spacing) { cells }
            }
        }
        // The grid lays its cells out in this direction; `cells` hands each cell the interface's back.
        .environment(\.layoutDirection, rightToLeft ? .rightToLeft : interfaceDirection)
    }

    /// The cells, each in the interface's own direction whichever way the grid runs (a modifier on
    /// the builder's content reaches every cell, and the layout still sees them one by one).
    private var cells: some View {
        content.environment(\.layoutDirection, interfaceDirection)
    }
}

/// Equal columns (a fixed count, or as many as fit at `adaptiveMinimum`), rows as tall as their
/// tallest cell: what the `LazyVGrid` drew, as a pure function of the proposed width.
@available(iOS 16.0, watchOS 9.0, *)
struct EqualColumnsLayout: Layout {
    let columns: Int
    /// The count for a wide page, when each tile would still be `wideTile` across.
    var wideColumns: Int? = nil
    var wideTile: CGFloat = 0
    var adaptiveMinimum: CGFloat? = nil
    let spacing: CGFloat
    var columnSpacing: CGFloat? = nil
    /// `.top` pins each cell to its row's top; anything else centres it vertically.
    var alignment: VerticalAlignment = .center

    private var gap: CGFloat { columnSpacing ?? spacing }

    private func columnCount(_ width: CGFloat?) -> Int {
        guard let minimum = adaptiveMinimum else {
            if let wideColumns, wideColumns > columns, let width, width.isFinite,
               width - gap * CGFloat(wideColumns - 1) >= wideTile * CGFloat(wideColumns) {
                return wideColumns
            }
            return max(columns, 1)
        }
        guard let width, width.isFinite, minimum + gap > 0 else { return 1 }
        return max(1, Int(((width + gap) / (minimum + gap)).rounded(.down)))
    }

    private func columnWidth(_ width: CGFloat?, count: Int, _ subviews: Subviews) -> CGFloat {
        if let width, width.isFinite {
            return max(0, (width - gap * CGFloat(count - 1)) / CGFloat(count))
        }
        return subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
    }

    /// The measured row heights per column width. `sizeThatFits` and then `placeSubviews` both need
    /// them, and each used to re-measure every tile (shaping its Arabic text through CoreText) on
    /// its own. The cache spares the placement pass; a List's self-sizing measurement still arrives
    /// with a fresh cache, so that pass measures once per cell. SwiftUI empties the cache
    /// (`updateCache`) whenever the subviews change, a tile changing size included.
    struct Cache {
        var heightsByWidth: [CGFloat: [CGFloat]] = [:]
        var perRow = 0
        var count = 0
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) { cache = Cache() }

    private func rowHeights(_ width: CGFloat, perRow: Int, _ subviews: Subviews, cache: inout Cache) -> [CGFloat] {
        let key = (width * 2).rounded() / 2
        if cache.perRow == perRow, cache.count == subviews.count, let heights = cache.heightsByWidth[key] {
            return heights
        }
        let heights: [CGFloat] = stride(from: 0, to: subviews.count, by: perRow).map { start in
            subviews[start..<min(start + perRow, subviews.count)]
                .map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
                .max() ?? 0
        }
        if cache.perRow != perRow || cache.count != subviews.count {
            cache = Cache(perRow: perRow, count: subviews.count)
        }
        if cache.heightsByWidth.count >= 8 { cache.heightsByWidth.removeAll() }
        cache.heightsByWidth[key] = heights
        return heights
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let count = columnCount(proposal.width)
        let width = columnWidth(proposal.width, count: count, subviews)
        let heights = rowHeights(width, perRow: count, subviews, cache: &cache)
        let total = heights.reduce(0, +) + spacing * CGFloat(max(heights.count - 1, 0))
        return CGSize(width: width * CGFloat(count) + gap * CGFloat(count - 1), height: total)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        let count = columnCount(bounds.width)
        let width = columnWidth(bounds.width, count: count, subviews)
        let heights = rowHeights(width, perRow: count, subviews, cache: &cache)
        let top = alignment == .top
        var y = bounds.minY
        for (row, height) in heights.enumerated() {
            for column in 0..<count {
                let index = row * count + column
                guard index < subviews.count else { break }
                // Centred across the column, as `LazyVGrid` centres a cell narrower than its column.
                let x = bounds.minX + CGFloat(column) * (width + gap) + width / 2
                subviews[index].place(at: CGPoint(x: x, y: top ? y : y + height / 2),
                                      anchor: top ? .top : .center,
                                      proposal: ProposedViewSize(width: width, height: height))
            }
            y += height + spacing
        }
    }
}

extension View {
    #if os(iOS)
    #if HAS_QURAN
    /// See `ReciterPickerSheet`.
    func reciterPickerSheet(isPresented: Binding<Bool>) -> some View {
        modifier(ReciterPickerSheet(isPresented: isPresented))
    }
    #endif

    /// Wraps this view as a `GridTileMenu`'s label. See that type for the whole story.
    func gridTileMenu<MenuContent: View>(
        primaryAction: @escaping () -> Void,
        @ViewBuilder menu: @escaping () -> MenuContent
    ) -> some View {
        GridTileMenu(primaryAction: primaryAction, menu: menu) { self }
    }
    #endif

    /// The corner favorite star every grid tile shares: a small overlay (never part of the tile's own
    /// stack, so it costs no layout) tucked into the top-trailing corner with a hair of breathing room.
    /// The visible glyph is small; the tap target is padded well past it.
    ///
    /// `showsOutline: false` draws the star on favorites alone, so it marks something: 114 outlines said
    /// nothing about 114 surahs (the Quran tab, 2026-12-22). The tile's hold offers Favorite either way.
    func gridFavoriteStar(
        isFavorite: Bool,
        accent: Color,
        accessibilityName: String,
        showsOutline: Bool = true,
        onToggle: @escaping () -> Void
    ) -> some View {
        overlay(alignment: .topTrailing) {
            if isFavorite || showsOutline {
                GridFavoriteStar(isFavorite: isFavorite, accent: accent, accessibilityName: accessibilityName,
                                 onToggle: onToggle)
            }
        }
    }

    /// The ring a grid tile wears while its screen fills the iPad/Mac detail column. A grid is ONE
    /// `List` row, so `List(selection:)` has no row of its own to highlight and the tile has to draw
    /// the selection itself. The Islam sidebar's look, shared by every grid beside a detail column
    /// (Quran, Hadith, Islam, the Settings cards) so it cannot drift again: the chapter tiles marked
    /// the open chapter with a lighter accent tint, which "just highlights the back as if its
    /// favorited", and the Quran tiles marked nothing at all (Abu, 2026-09-25).
    ///
    /// Apply it to the tile's LABEL, inside `GridTileMenu`, so it dims with the press like the rest of
    /// the tile. `cornerRadius` is the tile's own shape, `GlassCorner.rectangle` for a glass tile: at
    /// 12 against the glass's 24 the ring cut visible corners inside the tile it was meant to trace
    /// (Abu, 2026-09-19).
    func gridSelectionRing(_ isSelected: Bool, cornerRadius: CGFloat = GlassCorner.rectangle) -> some View {
        modifier(GridSelectionRing(isSelected: isSelected, cornerRadius: cornerRadius))
    }

    /// The highlight a LIST ROW wears while its screen fills the iPad/Mac detail column - the row
    /// counterpart of `gridSelectionRing`.
    ///
    /// Rows beside a detail column are plain `Button`s (a Button, not a NavigationLink, so re-tapping
    /// the open row still answers by popping its section back to the root), and `.buttonStyle(.plain)`
    /// draws no selection of its own. Where the sidebar is a `List(selection:)` the tag handles it;
    /// where it is not - the Quran and Hadith tabs drive their columns off a route instead - nothing
    /// was drawn at all, so a tap opened the detail with no sign of which row it came from
    /// (Abu, 2026-10-05: "sometimes it doesnt highlight at all").
    ///
    /// A filled bed rather than the tiles' ring: that is how a system sidebar marks a selected row,
    /// and a 2 pt ring around a full-width row reads as a box, not a selection.
    ///
    /// The bed fills the selected row's whole cell in UIKit's own selection shape: the pill a sidebar
    /// cell is drawn as (its corner radius read off the cell, 26 pt on iPadOS 26), a plain rectangle in
    /// a plain list. Until 2026-10-09 it was a 10 pt shape 8 pt past the label, inside the system's grey
    /// pill: a box within a box (Abu: every highlight takes up the full row). As the row's own cell
    /// background it still survives the three things that wiped the system's selection bed: a
    /// plain-styled Button, the reading theme's row color, and the plain list style. Apply it to the
    /// row itself, not to a Button's label: from inside a label it cannot reach the cell.
    ///
    /// Only the selected row paints its cell. A sidebar draws its other cells transparent over the
    /// section's card, with their own hover and press states; painting them all (as `rowWash` does)
    /// lifted every row off the card. `isActive` false is for the screens that share these rows
    /// with the iPhone's stack: the row comes out as the List-wide `themedListRowBackground()`
    /// leaves it.
    ///
    /// `wash` is for a row that is never selected but may be marked instead (Choose Surah tints the
    /// surah being read): given, the row wears `rowWash(wash)` and no selection, so the two marks
    /// that claim a row's cell are one modifier and cannot fight over it.
    func rowSelectionHighlight(_ isSelected: Bool, isActive: Bool = true, wash: RowCellWash = .none) -> some View {
        modifier(RowSelectionHighlight(isSelected: isSelected, isActive: isActive, wash: wash))
    }
}

/// See `rowSelectionHighlight(_:isActive:wash:)`.
enum RowCellWash: Equatable {
    /// The row is not a washed one: selection, or nothing.
    case none
    /// The row wears `rowWash` with this tint (nil while unmarked).
    case tint(Color?)
}

/// See `rowSelectionHighlight`.
private struct RowSelectionHighlight: ViewModifier {
    @Environment(\.appearance) private var appearance
    @Environment(\.skyPageFill) private var skyPageFill
    #if os(iOS)
    @StateObject private var cellShape = SidebarCellShape()
    #endif

    let isSelected: Bool
    let isActive: Bool
    var wash: RowCellWash = .none

    func body(content: Content) -> some View {
        #if os(iOS)
        // ONE chain whatever the state, never `if isActive { ... } else { content }`: this sits on
        // List rows, and a branch here made every one of them a row the List has to build to count
        // (see `OneRow`). So the cell background is always written, and the idle cases write what
        // the row would have had anyway.
        content
            .background(showsSelection ? SidebarCellProbe(shape: cellShape, isSelected: isSelected) : nil)
            .listRowBackground(cellBackground)
        #else
        content
        #endif
    }

    #if os(iOS)
    private var showsSelection: Bool { isActive && wash == .none }

    private var cellBackground: AnyView? {
        if case .tint(let tint) = wash { return AnyView(RowWashBackground(wash: tint)) }
        if isActive, isSelected {
            return AnyView(SidebarSelectionPill(shape: cellShape, ground: appearance.themeRowBackground,
                                                fill: appearance.accent.opacity(0.15)))
        }
        // Idle: the system's cell, or what the List-wide `themedListRowBackground()` gives a row
        // (the sky's glass, the theme's row color). A row's own background wins over the
        // List-wide one, so a bare nil here would wipe those.
        if skyPageFill, !isActive { return AnyView(SkyPageCard()) }
        return appearance.themeRowBackground.map { AnyView($0) }
    }
    #endif
}

#if os(iOS)
/// The corner radius UIKit gives a cell's selected background, read off the cell by `SidebarCellProbe`.
@MainActor
private final class SidebarCellShape: ObservableObject {
    @Published var cornerRadius: CGFloat = 0
}

/// The selected row's cell: the accent in the shape UIKit would draw its own selection, over the row's
/// ground (clear in a sidebar, where the section's card shows through).
private struct SidebarSelectionPill: View {
    @ObservedObject var shape: SidebarCellShape
    let ground: Color?
    let fill: Color

    var body: some View {
        ZStack {
            ground ?? Color.clear
            RoundedRectangle(cornerRadius: shape.cornerRadius, style: .continuous)
                .fill(fill)
        }
    }
}

/// Reaches the List cell the row sits in, for the two things SwiftUI does not expose: the corner radius
/// UIKit draws a selected cell with, and the cell's focus ring.
///
/// UIKit rings a focused cell whose background it does not draw itself, and the selected row's
/// background is the pill. In these sidebars the selection follows keyboard focus, so the pill already
/// shows where focus is and the ring only doubled it as a hard square around the pill (measured on the
/// iPadOS 26 simulator, which has a hardware keyboard, as every Mac does). `.focusEffectDisabled()` does
/// not reach the cell's ring; the cell's own `focusEffect` does.
private struct SidebarCellProbe: UIViewRepresentable {
    let shape: SidebarCellShape
    let isSelected: Bool

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: ProbeView, context: Context) {
        view.shape = shape
        view.isSelected = isSelected
        view.apply()
    }

    final class ProbeView: UIView {
        weak var shape: SidebarCellShape?
        var isSelected = false

        override func didMoveToWindow() {
            super.didMoveToWindow()
            apply()
        }

        func apply() {
            guard window != nil else { return }
            var ancestor = superview
            while let view = ancestor, !(view is UICollectionViewListCell) {
                ancestor = view.superview
            }
            guard let cell = ancestor as? UICollectionViewListCell else { return }
            if isSelected { cell.focusEffect = nil }
            // `defaultBackgroundConfiguration()` is iOS 16; on 15 the shape keeps its default radius.
            guard #available(iOS 16.0, *) else { return }
            var state = cell.configurationState
            state.isSelected = true
            let radius = cell.defaultBackgroundConfiguration().updated(for: state).cornerRadius
            if let shape, shape.cornerRadius != radius {
                // Not inside SwiftUI's update of the row.
                DispatchQueue.main.async { shape.cornerRadius = radius }
            }
        }
    }
}
#endif

/// The corner star of `gridFavoriteStar`.
private struct GridFavoriteStar: View {
    let isFavorite: Bool
    let accent: Color
    let accessibilityName: String
    let onToggle: () -> Void

    var body: some View {
        Image(systemName: isFavorite ? "star.fill" : "star")
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(isFavorite ? accent : .secondary)
            // The tap target is a 30pt square CENTERED ON THE GLYPH, sized before the corner
            // positioning, not after. The old shape came after the 10/11pt paddings and then
            // inflated by another 10 (`inset(by: -10)`), hit-testing a ~40pt+ zone anchored at the
            // corner: on a small grid tile, tapping anywhere on the right side toggled the star
            // instead of opening the tile.
            .frame(width: 30, height: 30)
            .contentShape(Rectangle())
            .onTapGesture {
                Settings.shared.hapticFeedback()
                withAnimation(.easeInOut) {
                    onToggle()
                }
            }
            .padding(.top, 1)
            .padding(.trailing, 2)
            .accessibilityLabel(isFavorite ? String(localized: "Unfavorite \(accessibilityName.shownMarks)") : String(localized: "Favorite \(accessibilityName.shownMarks)"))
            // A tap-gesture image: VoiceOver announced it as an image, not something to press.
            .accessibilityRemoveTraits(.isImage)
            .accessibilityAddTraits(.isButton)
    }
}

/// See `gridSelectionRing`. The accent comes from the appearance snapshot, the one every tile's own
/// tint is drawn from.
private struct GridSelectionRing: ViewModifier {
    @Environment(\.appearance) private var appearance

    let isSelected: Bool
    let cornerRadius: CGFloat

    func body(content: Content) -> some View {
        content.overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(appearance.accent, lineWidth: 2)
                // Faded out rather than stroked at 0: a zero-width stroke is no promise of nothing drawn.
                .opacity(isSelected ? 1 : 0)
                // Decoration only: it must never sit between a finger and the tile, its star or its menu.
                .allowsHitTesting(false)
        )
    }
}

#if os(iOS)
/// The shared five-way Arabic face picker for the non-Quran Arabic screens (Hadith, Adhkar, Duas,
/// 99 Names, Arabic Alphabet). One control, one setting - every screen that shows standard Arabic
/// text offers the same choice: Uthmani, IndoPak, Hijazi, Kufi, or the system font.
struct IslamArabicFontPicker: View {
    private let settings = Settings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @ObservedObject private var systemSettings = SystemSettings.shared
    var body: some View {
        Picker("Arabic Font", selection: Binding(
            get: { settings.islamArabicFace },
            set: { newValue in
                guard newValue != settings.islamArabicFace else { return }
                settings.hapticFeedback()
                settings.islamArabicFace = newValue
            }
        )) {
            Text("Uthmani").tag(Settings.IslamArabicFace.uthmani)
            Text("IndoPak").tag(Settings.IslamArabicFace.indopak)
            Text("Hijazi").tag(Settings.IslamArabicFace.hijazi)
            Text("Kufi").tag(Settings.IslamArabicFace.kufi)
            Text("Basic").tag(Settings.IslamArabicFace.basic)
        }
        .pickerStyle(.segmented)
    }
}

/// The same choice on a settings page, as the faces themselves (`ArabicFaceTiles`). The segmented picker
/// stays where it floats over the letters it changes (the Arabic alphabet).
struct IslamArabicFontTiles: View {
    private let settings = Settings.shared
    @ObservedObject private var islamSettings = IslamSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    var body: some View {
        ArabicFaceTiles(faces: [(Settings.IslamArabicFace.uthmani, String(localized: "Uthmani"), Settings.IslamArabicFace.uthmani.fontName),
                                (.indopak, String(localized: "IndoPak"), Settings.IslamArabicFace.indopak.fontName),
                                (.hijazi, String(localized: "Hijazi"), Settings.IslamArabicFace.hijazi.fontName),
                                (.kufi, String(localized: "Kufi"), Settings.IslamArabicFace.kufi.fontName),
                                (.basic, String(localized: "Basic"), Settings.IslamArabicFace.basic.fontName)],
                        selected: settings.islamArabicFace,
                        choose: { settings.islamArabicFace = $0 })
            .rowSeparatorAtTitle(inset: 0)
    }
}

#if HAS_QURAN
/// Same Font Everywhere (`Settings.oneArabicFont`): one switch, under every Arabic font picker of the app.
struct OneArabicFontToggle: View {
    @ObservedObject private var islamSettings = IslamSettings.shared

    private var caption: String {
        #if HAS_HADITH
        return String(localized: "The hadith books, duas, names and articles use the Quran's font. Off, they keep their own.")
        #else
        return String(localized: "The duas, names and articles use the Quran's font. Off, they keep their own.")
        #endif
    }

    var body: some View {
        SettingsToggle(String(localized: "Same Font Everywhere"), caption: caption,
                       isOn: Binding(get: { islamSettings.oneArabicFont }, set: { Settings.shared.setOneArabicFont($0) }))
    }
}
#endif
#endif

extension Color {
    /// Secondary text on the app's glass tiles and cards (2026-09-27). The system `.secondary` renders
    /// at 3.1:1 there (measured on the Adhan and Quran tiles, #878789 on #3B3B3D), under the 4.5:1
    /// small text needs; a plain primary at 65% keeps the step down from the headline and reads at 5:1
    /// or better in both appearances.
    static let secondaryOnGlass = Color.primary.opacity(0.65)
}

// MARK: - Section header accessories (count pill / collapse / shuffle)

// MARK: - Scroll Down

/// Scroll Down, on a result of a search over a list: the search ends and the list lands on the row's own
/// place in it, among its neighbours. A full swipe from the leading edge does it, on every searched list
/// whose rows have such a place (Abu, 2026-12-23: "Add scroll down to other places in the app that it
/// applies to"; it was the ayahs' and the hadiths' alone). One button, so they all read the same.
///
/// A list without a jump of its own takes two lines: `scrollDownHost` on the List, and `scrollDownRow`
/// on each result with the id its row has in the full list (the `ForEach`'s, which is the one a List
/// scrolls by). A list that already had one puts `ScrollDownButton` first in its leading swipe.
struct ScrollDownButton: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    let action: () -> Void

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            Label("Scroll Down", systemImage: "arrow.down.to.line")
        }
        .tint(Settings.shared.accentColor.color)
    }
}

/// What a searched list lends its rows. A reference that never changes, so handing it down re-renders none
/// of them.
@MainActor
final class ScrollDownJump {
    fileprivate var land: ((@escaping (ScrollViewProxy) -> Void) -> Void)?

    /// Ends the search and lands on the row with `id`. The id goes to the List as the type it is: wrapped
    /// in an `AnyHashable` it matches no row, and the list stays where it was.
    func callAsFunction(_ id: some Hashable) {
        land?({ $0.scrollTo(id, anchor: .top) })
    }
}

private struct ScrollDownJumpKey: EnvironmentKey {
    static let defaultValue: ScrollDownJump? = nil
}

extension EnvironmentValues {
    var scrollDownJump: ScrollDownJump? {
        get { self[ScrollDownJumpKey.self] }
        set { self[ScrollDownJumpKey.self] = newValue }
    }
}

private struct ScrollDownHost: ViewModifier {
    @Binding var searchText: String
    @State private var jump = ScrollDownJump()

    func body(content: Content) -> some View {
        ScrollViewReader { proxy in
            content
                .environment(\.scrollDownJump, jump)
                .onAppear {
                    let searchText = $searchText
                    jump.land = { scroll in
                        EmptyView().endEditing()
                        // Without a slide: the whole list has only just come back, unmeasured, and a slide
                        // across it shows empty screens and stops short (the surah list's rule). And never in
                        // the search's own update, which is still swapping the rows. The second landing is
                        // for a list that filters a moment after the last letter, and for one whose rows
                        // measured differently once they were drawn.
                        searchText.wrappedValue = ""
                        for delay in [0.15, 0.45] {
                            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { scroll(proxy) }
                        }
                    }
                }
        }
    }
}

private struct ScrollDownRow<ID: Hashable>: ViewModifier {
    @Environment(\.scrollDownJump) private var jump
    let id: ID
    let isResult: Bool
    let prepare: (() -> Void)?

    private func land() {
        prepare?()
        jump?(id)
    }

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .swipeActions(edge: .leading, allowsFullSwipe: true) {
                if isResult, jump != nil { ScrollDownButton(action: land) }
            }
            .contextMenu {
                if isResult, jump != nil { ScrollDownButton(action: land) }
            }
        #else
        content
        #endif
    }
}

extension View {
    /// Lets the results of this List's search scroll down to their own rows (`scrollDownRow`).
    func scrollDownHost(_ searchText: Binding<String>) -> some View {
        modifier(ScrollDownHost(searchText: searchText))
    }

    /// Scroll Down on a result, by a leading swipe or its menu. `id` is the row's in the full list.
    /// `isResult` is false while the list is whole and the row is already in its place; `prepare` opens
    /// whatever the row is folded into.
    func scrollDownRow(_ id: some Hashable, isResult: Bool = true, prepare: (() -> Void)? = nil) -> some View {
        modifier(ScrollDownRow(id: id, isResult: isResult, prepare: prepare))
    }
}

/// Explicit units for search pills. Group counts describe the loaded matches; a + marks
/// a lower bound when more matches have yet to be retrieved.
enum SearchResultCount {
    enum Unit {
        case ayah, surah, hadith, book, chapter, heading, resource, article, passage, dua, page, juz
    }

    static func text(_ count: Int, _ unit: Unit, overflow: Bool = false, total: Int? = nil) -> String {
        // "1,062 Hadiths", the way every other count in the app writes a thousand.
        let shown = count < 1000 ? "\(count)" : count.formatted()
        let number = total.map { count < $0 ? String(localized: "\(count) of \($0)") : shown }
            ?? "\(shown)\(overflow ? "+" : "")"
        let singular = (total ?? count) == 1 && !overflow
        switch unit {
        case .ayah: return singular ? String(localized: "\(number) Ayah") : String(localized: "\(number) Ayahs")
        case .surah: return singular ? String(localized: "\(number) Surah") : String(localized: "\(number) Surahs")
        case .hadith: return singular ? String(localized: "\(number) Hadith") : String(localized: "\(number) Hadiths")
        case .book: return singular ? String(localized: "\(number) Book") : String(localized: "\(number) Books")
        case .chapter: return singular ? String(localized: "\(number) Chapter") : String(localized: "\(number) Chapters")
        case .heading: return singular ? String(localized: "\(number) Heading") : String(localized: "\(number) Headings")
        case .page: return singular ? String(localized: "\(number) Page") : String(localized: "\(number) Pages")
        case .juz: return String(localized: "\(number) Juz")
        case .resource: return singular ? String(localized: "\(number) Resource") : String(localized: "\(number) Resources")
        case .article: return singular ? String(localized: "\(number) Article") : String(localized: "\(number) Articles")
        case .passage: return singular ? String(localized: "\(number) Passage") : String(localized: "\(number) Passages")
        case .dua: return singular ? String(localized: "\(number) Dua") : String(localized: "\(number) Duas")
        }
    }

    static func grouped(_ count: Int, _ unit: Unit, groups: Int, _ groupUnit: Unit,
                        overflow: Bool = false, total: Int? = nil) -> String {
        text(count, unit, overflow: overflow, total: total) + " • "
            + text(groups, groupUnit, overflow: overflow || (total.map { count < $0 } ?? false))
    }
}

/// The small numeric badge the Quran tab's section headers wear: caption-semibold, monospaced digits,
/// on the content surface (glass until 2026-11-22: it is a read-out, not a control). One view so every counted section in the app shows the identical pill.
struct CountPill: View {
    @Environment(\.appearance) private var appearance

    let count: Int
    /// "5+" style - set when the count is a floor from an early-exited search, not an exact total.
    var overflow: Bool = false
    /// A read-out in place of the number ("12 of 40", "Page 2 • 7 Ayahs"), in the same pill.
    var countText: String? = nil
    /// A row's own count, at its trailing edge. The wrist draws the bare figure there: the capsule took
    /// the width a name like "Morning & Evening" needs, and the header above already wears one.
    var inRow: Bool = false

    var body: some View {
        // The number alone on the wrist: "1 Surah" beside MATCHING SURAHS broke over three lines. A header
        // that only has words to say (a page's place) has no number, and so no pill.
        #if os(watchOS)
        if count > 0 {
            if inRow {
                Text("\(count)")
                    .font(.footnote.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(appearance.accent)
                    .fixedSize()
            } else {
                pill(Text("\(count)\(overflow ? "+" : "")").font(.footnote.weight(.semibold)))
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        #else
        pill(Text(countText?.localizedDigits ?? "\(count.formatted())\(overflow ? "+" : "")").font(.caption.weight(.semibold)))
        #endif
    }

    private func pill(_ text: Text) -> some View {
        text
            .monospacedDigit()
            .foregroundStyle(appearance.accent)
            .padding(.horizontal, WatchMetric.pick(8, watch: 6))
            .padding(.vertical, WatchMetric.pick(4, watch: 2))
            .contentSurface()
    }
}

/// "Compact", the switch at the head of a list of ayahs or hadiths (Abu, 2026-11-27: "When searching quran
/// or hadith within a chapter or surah where it says the count pill at the top right have a button on the
/// left saying compact mode so i can see all the ayahs/hadiths easily"). It sits LEFT of the count, where
/// he asked for it, which is the one place the trailing cluster's order (count first, then the buttons)
/// gives way.
///
/// What Compact means, the same in both readers (Abu, 2026-12-14: "Compact is a mess. especially for
/// hadith ... it would be like im searching in quran view"):
/// - SEARCHING, the matches are the tab-wide search's own rows, all in one card: an ayah with the lines
///   that match (`AyahSearchRow`), a hadith as the stretch around its match (`HadithRow.compact`).
/// - READING, the ayah or the hadith and nothing beside it, smaller and tighter (`AyahRow.compact`,
///   `HadithRow.dense`).
/// Each kind of row has one switch, app-wide (`quranSurahSearchCompact`, `hadithChapterSearchCompact`).
///
/// It is drawn as the search filters beside it are: the accent fill when on, a quiet surface when off.
/// The glyph never changes, so the capsule keeps its width and nothing beside it moves.
struct CompactResultsToggle: View {
    @Environment(\.appearance) private var appearance
    @Binding var isOn: Bool

    var body: some View {
        Button {
            CompactSwitch.set($isOn, to: !isOn)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "rectangle.compress.vertical")
                    .font(.caption2.weight(.bold))
                Text("Compact")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(isOn ? Color.white : appearance.accent)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(isOn ? Capsule().fill(appearance.accent) : nil)
            .contentSurface()
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Compact")
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityHint("Shows every match in a short row")
    }
}

#if DEBUG
extension View {
    /// `post:Compact` in a transition script presses a reader's Compact: while reading it sits in the title
    /// menu, which no script can open.
    func debugCompactPress(_ isOn: Binding<Bool>) -> some View {
        onReceive(NotificationCenter.default.publisher(for: Notification.Name("AlIslamDebugCompact"))) { _ in
            CompactSwitch.set(isOn, to: !isOn.wrappedValue)
        }
    }
}
#endif

/// Turns Compact on or off, from any of its switches (`CompactResultsToggle`, the readers' title menus).
///
/// The rows of a List cannot morph from one look to the other: animated, every card slid to its new
/// height while its text jumped to its new size, and the rows above the reader's place shrank, so the
/// hadith being read slid off the screen. So the list changes at once under a picture of itself, the
/// row at the top of the screen is put back where it was, and the picture dissolves into the new list.
@MainActor
enum CompactSwitch {
    static func set(_ isOn: Binding<Bool>, to newValue: Bool) {
        Settings.shared.hapticFeedback()
        #if os(iOS)
        let window = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first
        // The switch does not know its list (a title menu stands outside it): every vertical list in the
        // window takes part, and one that does not change dissolves into itself.
        let lists = window.map(Self.lists) ?? []
        let covers = lists.map(Cover.init)
        isOn.wrappedValue = newValue
        // Not in this turn: the List takes its new rows in SwiftUI's next update.
        DispatchQueue.main.async {
            covers.forEach { $0.keepPlace() }
            UIView.animate(withDuration: 0.25, delay: 0, options: [.curveEaseInOut, .allowUserInteraction]) {
                covers.forEach { $0.dissolve() }
            } completion: { _ in
                covers.forEach { $0.remove() }
            }
        }
        #else
        isOn.wrappedValue = newValue
        #endif
    }

    #if os(iOS)
    /// A change that leaves the rows as they are and gives them another height (the text size, from the
    /// reader's book menu): the row at the top of the screen stays there. No picture over the list: the
    /// size is tapped up and down with the menu open, and the text should be seen to change.
    static func keepingPlace(_ change: () -> Void) {
        let window = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first
        let places = (window.map(Self.lists) ?? []).map { Cover($0, draws: false) }
        change()
        DispatchQueue.main.async { places.forEach { $0.keepPlace() } }
    }

    /// A search giving way to the whole list, landed on the match that was tapped, under the same picture:
    /// `change` clears the search, the landing scrolls while the picture is up, and the two dissolve.
    /// Without it the list showed its first screen for a moment on the way to the match (Abu, 2026-12-21).
    static func hold(for seconds: Double = 0.14, _ change: () -> Void) {
        let window = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first
        let covers = (window.map(Self.lists) ?? []).map(Cover.init)
        change()
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
            UIView.animate(withDuration: 0.2, delay: 0, options: [.curveEaseInOut, .allowUserInteraction]) {
                covers.forEach { $0.dissolve() }
            } completion: { _ in
                covers.forEach { $0.remove() }
            }
        }
    }

    /// The vertical lists on screen under `view`.
    fileprivate static func lists(in view: UIView) -> [UICollectionView] {
        guard !view.isHidden else { return [] }
        if let list = view as? UICollectionView {
            let isVertical = list.contentSize.width <= list.bounds.width + 1
            return isVertical && list.bounds.height > 200 ? [list] : []
        }
        return view.subviews.flatMap(lists)
    }

    /// A list's picture over it while its rows change, and the row to put back at the top.
    @MainActor
    private final class Cover {
        private let list: UICollectionView
        private let picture: UIView?
        private let rowCount: Int
        /// The row at the top of the screen, counted through every section: a search's matches are a
        /// Section each, and with Compact on they are the rows of one, in the same order.
        private let topRow: Int?
        /// How far the top of that row is from the top of the visible area, and its height.
        private let topRowOffset: CGFloat
        private let topRowHeight: CGFloat

        convenience init(_ list: UICollectionView) { self.init(list, draws: true) }

        init(_ list: UICollectionView, draws: Bool) {
            self.list = list
            rowCount = Self.rowCount(of: list)
            let top = list.contentOffset.y + list.adjustedContentInset.top
            let first = list.indexPathsForVisibleItems.sorted()
                .compactMap { list.layoutAttributesForItem(at: $0) }
                .first { $0.frame.maxY > top + 1 }
            topRow = first.map { Self.row(of: $0.indexPath, in: list) }
            topRowOffset = (first?.frame.minY ?? top) - top
            topRowHeight = first?.frame.height ?? 0
            picture = draws ? list.snapshotView(afterScreenUpdates: false) : nil
            if let picture, let parent = list.superview {
                picture.frame = list.frame
                picture.isUserInteractionEnabled = false
                parent.insertSubview(picture, aboveSubview: list)
                list.alpha = 0
            }
        }

        /// Scrolls the new rows so the one that was at the top still is. Part way through a row, the
        /// reader stays as far through it as they were.
        func keepPlace() {
            list.window?.layoutIfNeeded()
            guard let topRow, Self.rowCount(of: list) == rowCount,
                  let path = Self.indexPath(ofRow: topRow, in: list) else { return }
            // Rows above are measured as they are reached: the first pass brings the row on screen, the
            // later ones place it from its real height.
            for _ in 0..<3 {
                list.layoutIfNeeded()
                guard let row = list.layoutAttributesForItem(at: path) else { return }
                let offset = topRowOffset < 0 && topRowHeight > 0
                    ? topRowOffset * min(1, row.frame.height / topRowHeight) : topRowOffset
                let inset = list.adjustedContentInset
                let lowest = max(-inset.top, list.contentSize.height + inset.bottom - list.bounds.height)
                let target = min(max(row.frame.minY - offset - inset.top, -inset.top), lowest)
                guard abs(target - list.contentOffset.y) > 0.5 else { return }
                list.setContentOffset(CGPoint(x: list.contentOffset.x, y: target), animated: false)
            }
        }

        func dissolve() {
            list.alpha = 1
            picture?.alpha = 0
        }

        func remove() {
            list.alpha = 1
            picture?.removeFromSuperview()
        }

        private static func rowCount(of list: UICollectionView) -> Int {
            (0..<list.numberOfSections).reduce(0) { $0 + list.numberOfItems(inSection: $1) }
        }

        private static func row(of path: IndexPath, in list: UICollectionView) -> Int {
            (0..<path.section).reduce(path.item) { $0 + list.numberOfItems(inSection: $1) }
        }

        private static func indexPath(ofRow row: Int, in list: UICollectionView) -> IndexPath? {
            var left = row
            for section in 0..<list.numberOfSections {
                let count = list.numberOfItems(inSection: section)
                if left < count { return IndexPath(item: left, section: section) }
                left -= count
            }
            return nil
        }
    }
    #endif
}

#if os(iOS)
/// The list a search field searches, found from the field: the nearest one on its page.
@MainActor
enum SearchedList {
    /// Puts it at its top, where a changed search has its best match.
    static func showTop(from field: UIView) {
        var ancestor = field.superview
        while let view = ancestor {
            // A field that is itself a row of the list scrolls with it: moving the list would take the
            // field off the screen under the keyboard.
            if view is UIScrollView { return }
            if let list = CompactSwitch.lists(in: view).first {
                let top = -list.adjustedContentInset.top
                guard !list.isTracking, list.contentOffset.y > top + 0.5 else { return }
                list.setContentOffset(CGPoint(x: list.contentOffset.x, y: top), animated: false)
                return
            }
            ancestor = view.superview
        }
    }
}
#endif

/// A search's order, chosen beside its count (Abu, 2026-11-29: "let's have a filter where the hit count
/// is where we can sort by Surah/book/chapter/number ... or by ranked choices"): the list's own order,
/// named for what it follows ("By Surah", "By Book", "By Chapter", "By Number"), or Best Match. The same
/// setting the search filters' sheet holds; the filter row no longer carries it.
struct ResultsSortMenu: View {
    @Environment(\.appearance) private var appearance
    /// The list's own order, as the capsule and the menu name it.
    let orderTitle: String
    @Binding var bestMatch: Bool
    /// Which end the list starts from, where the list has a direction to offer (the Quran's ayahs,
    /// Abu 2026-11-30): true runs it from the end. Best Match keeps its ranking and breaks only ties
    /// this way. Nil leaves the menu with the order alone.
    var descending: Binding<Bool>? = nil
    /// The count pill's own vertical padding beside it.
    var verticalPadding: CGFloat = 4

    var body: some View {
        #if os(iOS)
        Menu {
            MenuChoiceRows(String(localized: "Order"), choices: [
                MenuChoice(false, orderTitle, systemImage: "list.number"),
                MenuChoice(true, String(localized: "Best Match"), systemImage: "star"),
            ], selection: bestMatch) { bestMatch = $0 }

            if let descending {
                MenuChoiceRows(String(localized: "Sort Direction"), choices: [
                    MenuChoice(false, String(localized: "Ascending"), systemImage: "arrow.up"),
                    MenuChoice(true, String(localized: "Descending"), systemImage: "arrow.down"),
                ], selection: descending.wrappedValue) { descending.wrappedValue = $0 }
            }
        } label: {
            capsule
        }
        .accessibilityLabel(String(localized: "Order"))
        .accessibilityValue(Text(accessibilityValue))
        #else
        Button { choose(!bestMatch) } label: { capsule }
            .buttonStyle(.plain)
        #endif
    }

    private var accessibilityValue: String {
        let order = bestMatch ? String(localized: "Best Match") : orderTitle
        guard let descending else { return order }
        let direction = descending.wrappedValue ? String(localized: "Descending") : String(localized: "Ascending")
        // The catalog's "%@, %@" writes the language's own comma (، in Arabic and Urdu).
        return String(localized: "\(order), \(direction)")
    }

    #if !os(iOS)
    private func choose(_ value: Bool) {
        guard value != bestMatch else { return }
        Settings.shared.hapticFeedback()
        bestMatch = value
    }
    #endif

    /// With a direction on offer the arrow says which way the list runs (the Quran sort row's arrows:
    /// up for ascending, down for descending); without one, the plain two-way arrow.
    private var capsuleSymbol: String {
        guard let descending else { return "arrow.up.arrow.down" }
        return descending.wrappedValue ? "arrow.down" : "arrow.up"
    }

    private var capsule: some View {
        HStack(spacing: 4) {
            Image(systemName: capsuleSymbol)
                .font(.caption2.weight(.bold))
            Text(bestMatch ? String(localized: "Best Match") : orderTitle)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(appearance.accent)
        .padding(.horizontal, 9)
        .padding(.vertical, verticalPadding)
        .contentSurface()
        .contentShape(Capsule())
    }
}

/// A full section header in the Quran tab's visual language: optional leading icon, the title, then on
/// the right an optional shuffle button, the count pill, and an optional collapse chevron. Pass
/// `isExpanded` to make the section collapsible (the same chevron.circle control Favorite Surahs and
/// Bookmarked Ayahs use) and `onShuffle` for sections where jumping to a random item makes sense.
extension String {
    /// Interface text set CENTERED (a tile's title or read-out), as a right-to-left line in a right-to-left
    /// interface. SwiftUI takes a line's direction from its first strong letter, not from the layout
    /// direction, so an Arabic caption that opens on a Latin name ("iCloud ...") laid out left to right.
    /// A RIGHT-TO-LEFT MARK in front settles it; unchanged left to right. Interface text only: English
    /// content (a book title, a translation) keeps its own direction.
    var interfaceParagraph: String {
        AppLanguage.isRightToLeft && !isEmpty ? "\u{200F}" + self : self
    }

    /// A line that says "iPhone" or "your phone", naming the iPad or Mac it is read on. The key keeps the
    /// iPhone's words, so every translation carries over: "iPhone" is written in Latin letters in all of
    /// them. The plain word "phone" changes in English only; elsewhere it stays the reader's own word.
    var namingThisDevice: String {
        #if os(iOS)
        guard let name = ThisDevice.otherName else { return self }
        let named = replacingOccurrences(of: "iPhone", with: name)
        guard AppLanguage.isEnglish else { return named }
        return named.replacingOccurrences(of: #"\b(your|the|this) phone\b"#, with: "$1 " + name,
                                          options: [.regularExpression, .caseInsensitive])
        #else
        return self
        #endif
    }
}

#if os(iOS)
/// What this device is called in a sentence, when it is not an iPhone.
enum ThisDevice {
    static let otherName: String? = {
        if ProcessInfo.processInfo.isiOSAppOnMac { return "Mac" }
        return UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : nil
    }()
}
#endif

/// A small accent-gradient icon chip - the iOS Settings app's row-icon grammar, tinted the app's
/// way. Shared by the Settings hub, settings search results, and the Islam tab's resource rows.
struct AccentIconChip: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.locale) private var locale

    /// Symbols that draw LATIN letters on purpose (the English Text pages, an English reading choice).
    /// SwiftUI draws a localized symbol in the interface's script, so under Arabic "textformat" drew
    /// "أ" and an English Text row read as a second Arabic Text row. An English locale keeps their Latin
    /// face in both languages; Arabic rows name their own variant ("textformat.ar").
    static let latinScriptSymbols: Set<String> = ["textformat", "textformat.abc"]

    let systemImage: String
    var tint: Color? = nil
    /// A SECOND colour, so the chip can carry two: it then runs from `tint` at the top-leading corner
    /// to this at the bottom-trailing, in place of the one-colour light-to-dark ramp. For what belongs to the
    /// whole app and no tab (About You): BOTH of Al-Islam's colours, yellow into green (`SettingsTint.brand`).
    var secondaryTint: Color? = nil
    var size: CGFloat = 29
    /// The symbol on it: white, unless the ground is too pale to carry white.
    var glyph: Color = .white

    /// On the watch a row's chip is one size wherever it is drawn, whatever the phone's row asks for;
    /// only a chip that is the picture of its page (40 pt and up) keeps its own.
    private var drawnSize: CGFloat {
        #if os(watchOS)
        return size > 22 && size < 40 ? WatchScreen.chipSize : size
        #else
        return size
        #endif
    }

    var body: some View {
        let size = drawnSize
        let tint = tint ?? appearance.accent
        // One colour ramps light-to-dark as it always has; two run corner to corner at full strength,
        // since dimming the second half would read as a smudge rather than as a second colour.
        let colors: [Color] = secondaryTint.map { [tint, $0] } ?? [tint.opacity(0.95), tint.opacity(0.65)]
        Image(systemName: systemImage)
            .environment(\.locale, Self.latinScriptSymbols.contains(systemImage) ? Locale(identifier: "en") : locale)
            // Scales with the chip (~footnote at the default 29pt), so mini chips stay balanced.
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundColor(glyph)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: colors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            // Decoration beside a title in every one of its ~60 uses: VoiceOver read the symbol's own
            // name ("Hands With Sparkles, Filled") before the title it illustrates.
            .accessibilityHidden(true)
    }
}

/// Whether the Quran tab is the one on screen, as `MainTabView` sees it (`QuranView.isActiveTab`).
/// Read by the page reader's `MushafRootTabBarHidden`, which must not hide the SHARED root tab bar
/// while another tab is front - see the note there on the launch warm pass.
///
/// Declared here rather than beside its one reader because `QuranView.swift`, which PUBLISHES it,
/// compiles into the Watch target too, and MushafReader.swift does not.
struct QuranTabActiveKey: EnvironmentKey {
    /// True so a reader hosted outside the tab (a sheet, a preview) behaves as it always has.
    static let defaultValue = true
}

extension EnvironmentValues {
    var isQuranTabActive: Bool {
        get { self[QuranTabActiveKey.self] }
        set { self[QuranTabActiveKey.self] = newValue }
    }
}

/// The symbols a header about letters or numbers wears: the glyph inside a frame, so it reads as a picture
/// beside the title and not as its first word (`SectionIconHeader`).
enum HeaderSymbol {
    /// ع on a letter tile, as the tiles under the header draw it. The tile is iOS 18's; before it, the
    /// framed letter (`NewerSymbol`).
    static let arabicLetters = NewerSymbol.named("character.square.ar")
    /// The Arabic digits in a frame.
    static let arabicNumbers = "123.rectangle.ar"
    /// The marks: what the pen adds to the letters.
    static let marks = "pencil.line"
}

/// A section header's title with an accent SF Symbol leading it: the one look for every major
/// section of a tab root (SURAHS, PRAYER TIMES, THE SIX BOOKS, SETTINGS...), with or without a count
/// pill beside it (Abu, 2026-10-11: "for each major section with a header ... put an sf symbol next to
/// it"). `SectionPillHeader` draws its title through this, so the two line up to the point.
///
/// The icon must be a PICTURE, never a bare letter or digit: at the title's own size and weight the symbol
/// "character" beside STANDARD ARABIC LETTERS read as a stray word, "A STANDARD ARABIC LETTERS" (Abu,
/// 2026-12-14). A section about letters or numbers takes one of `HeaderSymbol`'s framed ones;
/// `ArabicTopicSearchTests.testNoHeaderDrawsABareGlyph` holds every header and hero to it.
struct SectionIconHeader: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.skyPageFill) private var skyPageFill

    let title: String
    /// nil draws the bare title: `SectionPillHeader` without an icon.
    let icon: String?
    /// Accent the title AND its icon; false keeps both the header's gray. The rule (Abu, 2026-10-18,
    /// "make it consistent which ones are and which ones aren't"): a section that is YOURS is accent
    /// (Your Summary, Favorites, Bookmarks, Saved Reflections, notes, Last Read, Khatm Progress, Start
    /// Here, Need a Hand?); a catalog, a setting or a search result is gray. The Adhan tab's own sections
    /// are all gray, the Prayer Tracker with them (Abu, 2026-12-19, "lets be consistent"). On any
    /// other page the accent headers stand at its top or its foot, and one that would land between gray ones
    /// is gray too; favorites and bookmarks are accent wherever they stand, and so is a level above the gray
    /// headers (QIRAAH OF). Same day: "im fine with color being at the top or the bottom just not in the
    /// middle unless its special or favorite". The
    /// icon follows its title ("it looks weird with colored sf symbols and non colored text").
    var accentTitle = false

    #if os(watchOS)
    private static let iconGap: CGFloat = 5
    #else
    private static let iconGap: CGFloat = 8
    #endif

    init(_ title: String, icon: String?, accentTitle: Bool = false) {
        self.title = title
        self.icon = icon
        self.accentTitle = accentTitle
    }

    var body: some View {
        #if os(watchOS)
        // One small line on the wrist, where the system's header is as large as the rows under it. A long
        // title goes a size down, then takes a second line: it is never cut.
        ViewThatFits(in: .horizontal) {
            label
                .font(.footnote.weight(.semibold))
                .lineLimit(1)

            label
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)

            label
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(title.contains(" ") ? 2 : 1)
                .minimumScaleFactor(0.8)
        }
        #else
        if skyPageFill, !accentTitle {
            // The header's gray is made for a plain page; over a sky it sinks into it.
            label.foregroundStyle(Color.white.opacity(0.82))
        } else {
            label
        }
        #endif
    }

    private var label: some View {
        HStack(spacing: Self.iconGap) {
            if let icon {
                // Unstyled when the title is: it then takes whatever the header gives its title
                // (`.foreground` resolved to black, not the header's gray).
                Group {
                    if accentTitle {
                        Image(systemName: icon)
                            .foregroundStyle(appearance.accent)
                    } else {
                        Image(systemName: icon)
                    }
                }
                // Decoration beside the title: VoiceOver read the symbol's own name as a heading
                // of its own ("Question Mark In A Filled Circle", "Bookmark") before the title.
                .accessibilityHidden(true)
            }

            // The heading trait said explicitly: a List hands it to the header's FIRST element, which
            // was the icon, so the title itself read as plain text.
            Group {
                if accentTitle {
                    Text(title)
                        .foregroundStyle(appearance.accent)
                } else {
                    Text(title)
                }
            }
            .accessibilityAddTraits(.isHeader)
        }
    }
}

struct SectionPillHeader: View {
    @Environment(\.appearance) private var appearance

    let title: String
    let count: Int
    var icon: String? = nil
    /// Accent the icon + title, for a section that is yours (`SectionIconHeader.accentTitle`'s rule);
    /// false keeps both the standard header gray.
    var accentTitle: Bool = false
    var isExpanded: Binding<Bool>? = nil
    var onShuffle: (() -> Void)? = nil
    /// "5+" style count - set when the count is a floor from an early-exited search.
    var overflow: Bool = false
    /// A magnifier that starts a search held to this section's items (the Quran bookmarks and
    /// favorites). Sits between the count and the shuffle.
    var onSearch: (() -> Void)? = nil
    /// A trash that puts the whole section away (NEED A HAND?), drawn only while the section is
    /// folded: the arrow folds it, the trash removes it (Abu, 2026-10-10: "when a tips tab is
    /// collapsed have a button to trash remove it"). The owner confirms before removing anything.
    var onRemove: (() -> Void)? = nil
    /// A read-out in the count's pill instead of the number (`CountPill.countText`).
    var countText: String? = nil
    /// The section's pages read English in every interface language (FAITH & PROOFS): an "English
    /// only" tag leads the trailing cluster, outside English (`EnglishOnly`).
    var englishOnly: Bool = false
    /// A reader search's Compact switch, just left of the count, or under it where the line is full
    /// (`listHeader`).
    var compactToggle: Binding<Bool>? = nil
    /// A search's order, just left of the count, or under it where the line is full (`listHeader`).
    var sortMenu: ResultsSortMenu? = nil
    /// How the page's own list is ordered (`ListSortPill`), in the same place.
    var sortPill: AnyView? = nil
    /// Starts picking several of the section's saved things (`SavedSelectButton`), after the shuffle, while the section
    /// is open.
    var selectButton: SavedSelectButton? = nil

    /// The count pill's rendered height (caption line height + 2 x 4pt padding) - the shuffle circle
    /// matches it so the two controls read as one family.
    static var pillHeight: CGFloat {
        #if os(watchOS)
        return UIFont.preferredFont(forTextStyle: .footnote).lineHeight + 4
        #else
        return UIFont.preferredFont(forTextStyle: .caption1).lineHeight + 8
        #endif
    }

    var body: some View {
        #if os(iOS)
        // The count and buttons drop under the title where the two do not fit on one line: squeezed
        // beside them in an iPad sidebar, "NEED A HAND?" wrapped to two lines (2026-09-29).
        if hasListControls, #available(iOS 16.0, *) {
            listHeader
        } else {
            AdaptiveSectionHeader { titleLabel } controls: { controls }
        }
        #else
        HStack(spacing: 5) {
            titleLabel
                .layoutPriority(1)

            Spacer(minLength: 0)

            controls
        }
        #endif
    }

    private var titleLabel: some View {
        SectionIconHeader(title, icon: icon, accentTitle: accentTitle)
    }

    private var hasListControls: Bool { sortMenu != nil || sortPill != nil || compactToggle != nil }

    #if os(iOS)
    /// A list's header with its order or Compact: one line while it all fits. Where it does not, the
    /// count keeps its place at the trailing edge beside the title, as on every other header, and the
    /// order and Compact take the line under it. The whole cluster used to drop together, which put
    /// "3 Hadiths • 2 Books" at the leading edge under MATCHING HADITHS (Abu, 2026-12-15: "where is Y
    /// Books? Also make sure it's on the right side").
    @available(iOS 16.0, *)
    private var listHeader: some View {
        ViewThatFits(in: .horizontal) {
            HeaderLineLayout {
                titleLabel
                    .lineLimit(1)
                    .minimumScaleFactor(HeaderLineLayout.minimumScale)
                HStack(spacing: 8) { controls }
                    .fixedSize()
            }

            VStack(alignment: .trailing, spacing: 8) {
                HeaderLineLayout {
                    titleLabel
                        .lineLimit(1)
                        .minimumScaleFactor(HeaderLineLayout.minimumScale)
                    HStack(spacing: 8) { countControls }
                        .fixedSize()
                }
                HStack(spacing: 8) { listControls }
            }

            // The largest text sizes: the title, the count and the controls each take a line.
            VStack(alignment: .trailing, spacing: 8) {
                titleLabel
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 8) { countControls }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { listControls }
                        .fixedSize()
                    VStack(alignment: .trailing, spacing: 8) { listControls }
                }
            }
        }
    }
    #endif

    @ViewBuilder
    private var controls: some View {
        listControls
        countControls
    }

    /// What the list's reader sets: its order and Compact.
    @ViewBuilder
    private var listControls: some View {
        if let sortMenu {
            sortMenu
        }
        if let sortPill {
            sortPill
        }
        if let compactToggle {
            CompactResultsToggle(isOn: compactToggle)
        }
    }

    @ViewBuilder
    private var countControls: some View {
        // The trailing cluster's ONE ordering rule, app-wide: the count pill sits at the far LEFT
        // of the cluster (it is information, not a control), then the buttons: search, shuffle, trash,
        // then the expand chevron. SurahsHeader lays out the same way; a header that hand-rolls its
        // cluster must follow this order too. The English-only tag is information too, so
        // it comes first.
        if englishOnly && EnglishOnly.isShown {
            EnglishOnlyTag()
        }
        CountPill(count: count, overflow: overflow, countText: countText)

        // The wrist keeps the count and the fold: with the search and the shuffle beside them the title
        // was cut to three letters, and on the 40 mm face to its icon.
        #if os(iOS)
        if let onSearch {
            Image(systemName: "magnifyingglass")
                .font(.caption2.weight(.semibold))
                .foregroundColor(appearance.accent)
                .frame(width: Self.pillHeight, height: Self.pillHeight)
                .contentSurface(circle: true)
                .onTapGesture {
                    Settings.shared.hapticFeedback()
                    onSearch()
                }
                .accessibilityLabel("Search \(title.lowercased())")
                .accessibilityRemoveTraits(.isImage)
                .accessibilityAddTraits(.isButton)
        }

        if let onShuffle {
            // A circle exactly as tall as the count pill (caption line + its 4pt vertical padding),
            // and as wide as it is tall.
            Image(systemName: "shuffle")
                .font(.caption2.weight(.semibold))
                .foregroundColor(appearance.accent)
                .frame(width: Self.pillHeight, height: Self.pillHeight)
                .contentSurface(circle: true)
                .onTapGesture {
                    Settings.shared.hapticFeedback()
                    onShuffle()
                }
                .accessibilityLabel("Random \(title.lowercased())")
                // Tap-gesture images: without these VoiceOver said "image" and offered no action.
                .accessibilityRemoveTraits(.isImage)
                .accessibilityAddTraits(.isButton)
        }

        if isExpanded?.wrappedValue ?? true, let selectButton {
            selectButton
        }
        #endif

        if let isExpanded {
            SectionFoldControls(title: title, isExpanded: isExpanded, onRemove: onRemove)
        }
    }
}

/// The end of a collapsible header's trailing cluster: the trash while the section is folded (when
/// the section can be removed at all), then the fold arrow. `SectionPillHeader` draws it after its
/// count and buttons; a header with a read-out of its own (the prayer tracker's streak) puts it in a
/// `SectionHeaderLine`'s controls, so every foldable section folds and removes the same way.
struct SectionFoldControls: View {
    @Environment(\.appearance) private var appearance

    let title: String
    let isExpanded: Binding<Bool>
    /// Puts the whole section away. The owner confirms before removing anything.
    var onRemove: (() -> Void)? = nil

    var body: some View {
        // Only while folded: an open section's cards are still in use, and the arrow is the way to put
        // them out of sight. The shuffle's circle, so the cluster reads as one family.
        if let onRemove, !isExpanded.wrappedValue {
            Image(systemName: "trash")
                .font(.caption2.weight(.semibold))
                .foregroundColor(appearance.accent)
                .frame(width: SectionPillHeader.pillHeight, height: SectionPillHeader.pillHeight)
                .contentSurface(circle: true)
                .onTapGesture {
                    Settings.shared.hapticFeedback()
                    onRemove()
                }
                .accessibilityLabel("Remove \(title.lowercased())")
                .accessibilityRemoveTraits(.isImage)
                .accessibilityAddTraits(.isButton)
        }

        Image(systemName: isExpanded.wrappedValue ? "chevron.down.circle" : "chevron.up.circle")
            .foregroundColor(appearance.accent)
            #if os(watchOS)
            // As tall as the count beside it, with a finger's target around it.
            .font(.system(size: SectionPillHeader.pillHeight - 2, weight: .regular))
            .frame(width: SectionPillHeader.pillHeight, height: SectionPillHeader.pillHeight)
            .padding(8)
            .contentShape(Rectangle())
            #else
            .padding(4)
            .contentSurface()
            #endif
            .onTapGesture {
                Settings.shared.hapticFeedback()
                withAnimation { isExpanded.wrappedValue.toggle() }
            }
            .padding(WatchMetric.pick(0, watch: -8))
            .accessibilityLabel(isExpanded.wrappedValue ? String(localized: "Collapse \(title.midSentence)") : String(localized: "Expand \(title.midSentence)"))
            .accessibilityRemoveTraits(.isImage)
            .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Resource section header

/// A section header on a resource's own screen (an Islam tab resource): the tab root's header, a symbol
/// and the title, with a count where the section lists things you open (Abu, 2026-12-13, Design Grammar
/// sections 1 and 9). A section of controls or prose passes no count. Pages opened FROM a resource (an
/// article, a lesson, a letter) keep `ArticleHeader`.
///
/// A header that needs more than this (a shuffle, a fold arrow, a menu) is a `SectionPillHeader` with the
/// same title, symbol and count, plus its control.
struct ResourceSectionHeader: View {
    let title: String
    var count: Int? = nil
    let icon: String
    /// A section that is yours (START HERE, CONTINUE, favorites): `SectionIconHeader.accentTitle`'s rule.
    var accentTitle = false

    init(_ title: String, count: Int? = nil, icon: String, accentTitle: Bool = false) {
        self.title = title
        self.count = count
        self.icon = icon
        self.accentTitle = accentTitle
    }

    var body: some View {
        if let count {
            SectionPillHeader(title: title, count: count, icon: icon, accentTitle: accentTitle)
        } else {
            SectionIconHeader(title, icon: icon, accentTitle: accentTitle)
        }
    }
}

// MARK: - Section header line, header actions, chips and badges

/// A section header that carries its own controls, in the one grammar every such header follows
/// (2026-10-26 consistency pass): `SectionIconHeader` for the title (icon optional, accent only for a
/// section that is yours) and the controls at the trailing edge, the two dropping onto separate
/// lines where they do not fit (`AdaptiveSectionHeader`). `SectionPillHeader` is this header with
/// the count pill and its buttons built in; this is the open form for a header with a control of its
/// own (Clear All, Attach, Listen All, a count as text, a favorite star). It replaced the hand-rolled
/// `HStack { Text; Spacer; Button }` headers, which each spaced and sized themselves a little
/// differently.
struct SectionHeaderLine<Controls: View>: View {
    let title: String
    var icon: String? = nil
    var accentTitle = false
    /// Stack the controls under the title without measuring (the accessibility text sizes, where a
    /// Today pill beside "YOUR SUMMARY" had room only for "YOUR / SUM- / MARY").
    var forceStacked = false
    @ViewBuilder let controls: () -> Controls

    init(_ title: String, icon: String? = nil, accentTitle: Bool = false, forceStacked: Bool = false,
         @ViewBuilder controls: @escaping () -> Controls) {
        self.title = title
        self.icon = icon
        self.accentTitle = accentTitle
        self.forceStacked = forceStacked
        self.controls = controls
    }

    var body: some View {
        #if os(iOS)
        AdaptiveSectionHeader(forceStacked: forceStacked) {
            SectionIconHeader(title, icon: icon, accentTitle: accentTitle)
        } controls: {
            controls()
        }
        #else
        HStack(spacing: 8) {
            SectionIconHeader(title, icon: icon, accentTitle: accentTitle)

            Spacer()

            controls()
        }
        #endif
    }
}

/// A link to a page on the web, and on the watch its words alone: no web page opens there. A tap drew
/// "URL failed to load. This URL can be viewed on your iPhone" over the whole face (2026-12-15).
struct WebLink<Label: View>: View {
    let destination: URL
    @ViewBuilder let label: () -> Label

    var body: some View {
        #if os(iOS)
        Link(destination: destination, label: label)
        #else
        label()
        #endif
    }
}

#if os(watchOS)
/// A watch tab's navigation. A stack, because `navigationDestination` (`pushDestination`, the letters'
/// `arabicDoorDestination`) does nothing inside a `NavigationView`: every tile that opened a page by
/// writing a door was dead on the wrist, with no warning anywhere (2026-12-15).
struct WatchTabNavigation<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        if #available(watchOS 9.0, *) {
            NavigationStack { content().watchTabRoot() }
        } else {
            NavigationView { content().watchTabRoot() }
        }
    }
}

/// The four tab dots at the bottom of the screen, shown on a tab's own first page only. They stay up over
/// whatever a tab has pushed, and never fade, so a surah was read with its last line under them
/// (2026-12-15); a page deeper they point at nothing the reader is choosing between.
final class WatchTabDots: ObservableObject {
    static let shared = WatchTabDots()
    /// The tabs whose first page has a page over it.
    @Published private(set) var covered: Set<Int> = []

    func set(_ tab: Int, covered isCovered: Bool) {
        guard covered.contains(tab) != isCovered else { return }
        if isCovered { covered.insert(tab) } else { covered.remove(tab) }
    }
}

private struct WatchTabIndexKey: EnvironmentKey { static let defaultValue: Int? = nil }

extension EnvironmentValues {
    /// Which tab a watch page belongs to (the app's root sets it).
    var watchTabIndex: Int? {
        get { self[WatchTabIndexKey.self] }
        set { self[WatchTabIndexKey.self] = newValue }
    }
}

private struct WatchTabRoot: ViewModifier {
    @Environment(\.watchTabIndex) private var tab

    func body(content: Content) -> some View {
        content
            .onAppear { if let tab { WatchTabDots.shared.set(tab, covered: false) } }
            .onDisappear { if let tab { WatchTabDots.shared.set(tab, covered: true) } }
    }
}

extension View {
    /// This is a tab's first page: the tab dots show over it, and not over what it pushes.
    func watchTabRoot() -> some View { modifier(WatchTabRoot()) }

    /// The tab dots of a paging `TabView`, hidden while `tab` is a page deep.
    func watchTabDots(for tab: Int) -> some View { modifier(WatchTabDotsStyle(tab: tab)) }
}

/// Its own modifier, so a push re-evaluates this and not the app's whole root.
private struct WatchTabDotsStyle: ViewModifier {
    @ObservedObject private var dots = WatchTabDots.shared
    let tab: Int

    func body(content: Content) -> some View {
        content.tabViewStyle(.page(indexDisplayMode: dots.covered.contains(tab) ? .never : .automatic))
    }
}

/// Which groups of a long index are open (`WatchIndexGroup`). Until the reader taps one, the index's
/// own first choice is: the first group, or the chapter a course has reached.
struct WatchOpenGroups {
    private var chosen: Set<String>?

    func contains(_ id: String, first: String?) -> Bool {
        chosen?.contains(id) ?? (id == first)
    }

    mutating func toggle(_ id: String, first: String?) {
        var open = chosen ?? Set([first].compactMap { $0 })
        if open.remove(id) == nil { open.insert(id) }
        chosen = open
    }
}

/// One group of a long index, on the watch: a row that opens its pages in place. Pillars & Beliefs is
/// sixty pages, thirteen screens of them in one run with no search; as groups it is two.
struct WatchIndexGroup<Rows: View>: View {
    let title: String
    var systemImage: String? = nil
    let count: Int
    /// How many of a course's lessons are done, said under the name once there is one.
    var doneCount = 0
    let isOpen: Bool
    let toggle: () -> Void
    @ViewBuilder let rows: () -> Rows

    var body: some View {
        Section {
            Button {
                Settings.shared.hapticFeedback()
                withAnimation(.easeInOut(duration: 0.22)) { toggle() }
            } label: {
                HStack(spacing: WatchScreen.chipGap) {
                    if let systemImage { AccentIconChip(systemImage: systemImage) }

                    VStack(alignment: .leading, spacing: 0) {
                        Text(title)
                            .font(.caption2.weight(.semibold))
                            .foregroundColor(.primary)
                            .multilineTextAlignment(.leading)
                        if doneCount > 0 {
                            Text("\(doneCount) of \(count) done")
                                .font(.footnote)
                                .foregroundColor(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if doneCount == 0 {
                        Text(verbatim: count.formatted())
                            .font(.footnote)
                            .monospacedDigit()
                            .foregroundColor(.secondary)
                    }

                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.secondary)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityValue(isOpen ? Text("Expanded") : Text("Collapsed"))

            if isOpen { rows() }
        }
    }
}

/// One page in an index, on the watch: its mark (a symbol chip, a lesson's number), its name, and its
/// Arabic name at the far edge while the two fit on one line, under it when not. Every index draws
/// this row (the Islam tab, the tajweed pages, the grammar lessons, the guides), so a list of pages
/// looks the same wherever it opens. The phone's caption under the title stays on the phone: the page
/// it describes is one tap away, and it made each row a third of the screen.
struct WatchIndexRow<Mark: View>: View {
    @Environment(\.appearance) private var appearance

    let title: String
    let arabic: String?
    /// A short read-out under the name ("9 min").
    let detail: String?
    let mark: Mark

    init(_ title: String, arabic: String? = nil, detail: String? = nil, @ViewBuilder mark: () -> Mark) {
        self.title = title
        self.arabic = arabic
        self.detail = detail
        self.mark = mark()
    }

    var body: some View {
        HStack(spacing: WatchScreen.chipGap) {
            mark

            VStack(alignment: .leading, spacing: 0) {
                if let arabic, !arabic.isEmpty {
                    BesideOrBelow(spacing: 6, lineSpacing: 0) {
                        name
                    } value: {
                        Text(appearance.tashkeel(arabic))
                            .font(appearance.islamArabicFont(base: 13, relativeTo: .footnote))
                            .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                            .foregroundColor(appearance.accent)
                            .lineLimit(1)
                            .accessibilityHidden(true)
                    }
                } else {
                    name
                }

                if let detail {
                    Text(detail)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private var name: some View {
        Text(title)
            .font(.caption2)
            .foregroundColor(.primary)
            .multilineTextAlignment(.leading)
    }
}

extension WatchIndexRow where Mark == EmptyView {
    /// A page inside an open group, whose row carries the symbol.
    init(_ title: String, arabic: String? = nil) {
        self.init(title, arabic: arabic, detail: nil) { EmptyView() }
    }
}

extension WatchIndexRow where Mark == AccentIconChip {
    init(_ title: String, systemImage: String, arabic: String? = nil, detail: String? = nil) {
        self.init(title, arabic: arabic, detail: detail) { AccentIconChip(systemImage: systemImage) }
    }
}

/// A lesson's number in an index row, a check once it is done: the size of the symbol chip, quieter.
struct WatchLessonMark: View {
    @Environment(\.appearance) private var appearance

    let number: Int?
    let done: Bool

    var body: some View {
        Group {
            if done {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
            } else {
                Text(number.map { String($0).localizedDigits } ?? "")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(appearance.accent)
            }
        }
        .frame(width: WatchScreen.chipSize, height: WatchScreen.chipSize)
        .background(
            RoundedRectangle(cornerRadius: WatchScreen.chipSize * 0.28, style: .continuous)
                .fill(appearance.accent.opacity(done ? 0.85 : 0.18))
        )
        .accessibilityHidden(!done)
        .accessibilityLabel(done ? String(localized: "Done") : "")
    }
}
#endif

/// A header's trailing text action ("Clear All", "Attach", "Put Out All"): caption-semibold accent
/// text with an optional symbol, in title case (the Health app's "Edit" beside a header), with the
/// haptic built in. Three headers each drew this by hand before the 2026-10-26 pass.
struct SectionHeaderAction: View {
    @Environment(\.appearance) private var appearance

    let title: String
    var systemImage: String? = nil
    let action: () -> Void

    init(_ title: String, systemImage: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            Group {
                if let systemImage {
                    Label(title, systemImage: systemImage)
                } else {
                    Text(title)
                }
            }
            .font(.caption.weight(.semibold))
            .foregroundColor(appearance.accent)
            // A List uppercases its header; the action reads as a button, in title case.
            .textCase(nil)
        }
        .buttonStyle(.plain)
    }
}

/// A header's DOOR ("Show All", "View All", the summaries' Today): the accent pill the Quran and Hadith
/// summaries' headers have always carried (Abu, 2026-12-20: "Make show all button at the top of Al Islam
/// look like a pill"). A page opens from a pill; an action on the section itself (Hide, Clear All, Attach)
/// stays `SectionHeaderAction`'s words.
struct SectionHeaderPill: View {
    let title: String
    var systemImage: String? = nil
    let action: () -> Void

    init(_ title: String, systemImage: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            SectionHeaderPillLabel(title, systemImage: systemImage)
        }
        .buttonStyle(.plain)
    }
}

/// The pill itself, for a header whose door is a link of its own.
struct SectionHeaderPillLabel<Symbol: View>: View {
    @Environment(\.appearance) private var appearance

    let title: String
    let symbol: Symbol

    init(_ title: String, @ViewBuilder symbol: () -> Symbol) {
        self.title = title
        self.symbol = symbol()
    }

    var body: some View {
        HStack(spacing: 4) {
            symbol
                .accessibilityHidden(true)
            Text(title)
                .lineLimit(1)
        }
        .font(.caption.weight(.semibold))
        .foregroundColor(appearance.accent)
        // A List uppercases its header; a door reads in title case.
        .textCase(nil)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Capsule().fill(appearance.accent.opacity(0.2)))
        // The edge the count pills and the tab capsules have, so it reads as one of them on a dark ground.
        .overlay(Capsule().strokeBorder(appearance.accent.opacity(0.3), lineWidth: 0.75))
        // Taller to the finger than to the eye.
        .contentShape(Rectangle().inset(by: -5))
    }
}

extension SectionHeaderPillLabel where Symbol == Image? {
    init(_ title: String, systemImage: String? = nil) {
        self.init(title) { systemImage.map { Image(systemName: $0) } }
    }
}

#if os(iOS)
/// How a page's list is ordered or grouped, as a pill beside the list's title: the order in use on it, the
/// others in its menu. The Quran tab's sort (2026-12-22), and since 2026-12-26 the Arabic Alphabet's and the
/// 99 Names' too, so a list says how it is ordered in one place on every page.
struct ListSortPill<Choices: View>: View {
    let title: String
    @ViewBuilder let choices: () -> Choices

    init(_ title: String, @ViewBuilder choices: @escaping () -> Choices) {
        self.title = title
        self.choices = choices
    }

    var body: some View {
        Menu {
            choices()
        } label: {
            SectionHeaderPillLabel(title, systemImage: "arrow.up.arrow.down")
        }
        .fixedMenuOrder()
        .accessibilityLabel(Text("Sort"))
        .accessibilityValue(Text(title))
    }
}
#endif

/// The sort symbol with the order in use lit: up for ascending, down for descending. The two arrows
/// together say "sort"; one arrow alone read as "scroll up" (2026-12-22).
struct SortOrderSymbol: View {
    let descending: Bool

    var body: some View {
        HStack(spacing: -1.5) {
            Image(systemName: "arrow.up").opacity(descending ? 0.35 : 1)
            Image(systemName: "arrow.down").opacity(descending ? 1 : 0.35)
        }
    }
}

/// The BETA capsule beside a riwayah whose text is still beta (user rule: "say beta for the riwayah in
/// qiraah comparison"). One view, so every surface draws the identical badge.
///
/// Since 2026-12-05 it marks a beta riwayah EVERYWHERE its text or its name stands for its text (Abu:
/// "for qiraat explorer or in the 20 make it clear when its beta ... also maybe same thing for double
/// tap on word and everywhere else"): the Explorer's qiraah chips, the word card's cells, and
/// `BetaTextNote` says once what the badge means.
struct BetaBadge: View {
    var body: some View {
        Text("BETA")
            .font(.caption2.weight(.bold))
            .foregroundStyle(.orange)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.orange.opacity(0.15), in: Capsule())
            .accessibilityLabel("Beta")
    }
}

/// What the BETA badge means, said once where beta riwayat are on screen: the badge, then the line
/// Share Ayah's card already carries. Without it the badge only says "beta", not what is beta about
/// it (the riwayah is exact in its printed mushaf; its TEXT was read from that print by machine).
struct BetaTextNote: View {
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            BetaBadge()
                .accessibilityHidden(true)
            Text("Beta text: read from its printed mushaf by machine, and it may contain errors.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

extension Text {
    /// A sentence of riwayah names whose beta ones say so ("Ibn Amir (Hisham and Ibn Dhakwan, Beta)",
    /// `QiraatReaderNames.grouped(marksBeta:)`), with the word Beta in the badge's orange and bold: in
    /// grey, inside a line of grey names, nobody saw it.
    static func markingBeta(_ sentence: String) -> Text {
        let word = String(localized: "Beta")
        var attributed = AttributedString(sentence)
        var searchStart = attributed.startIndex
        while searchStart < attributed.endIndex,
              let range = attributed[searchStart...].range(of: word) {
            attributed[range].foregroundColor = .orange
            attributed[range].inlinePresentationIntent = .stronglyEmphasized
            searchStart = range.upperBound
        }
        return Text(attributed)
    }
}

/// The small tinted-capsule button that sits INSIDE a row or a card (Hear Hafs, a goal preset, Hear
/// It): caption-semibold accent text on the accent at 12%, or white on the accent when `filled` (an
/// active state such as "Stop"). Header accessories are glass pills (`CountPill`, the shuffle); this
/// is the in-row family, with one radius, one padding and one tint strength for all of them. Before
/// the 2026-10-26 pass these were a mix of `.bordered` buttons and hand-drawn capsules at 0.08,
/// 0.12, 0.14 and 0.15.
struct AccentChipButtonStyle: ButtonStyle {
    @Environment(\.appearance) private var appearance
    @Environment(\.isEnabled) private var isEnabled

    var filled = false
    /// The chip's own colour where it is not the accent (a tajweed rule's colour).
    var tint: Color? = nil

    func makeBody(configuration: Configuration) -> some View {
        let tint = tint ?? appearance.accent
        configuration.label
            .font(.caption.weight(.semibold))
            .foregroundColor(filled ? .white : tint)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(ChipShape(.caption).fill(filled ? tint : tint.opacity(0.12)))
            .contentShape(ChipShape(.caption))
            .pointerHighlight(ChipShape(.caption))
            .opacity(configuration.isPressed ? 0.6 : (isEnabled ? 1 : 0.5))
    }
}

extension ButtonStyle where Self == AccentChipButtonStyle {
    /// `.buttonStyle(.accentChip)`: the in-row chip.
    static var accentChip: AccentChipButtonStyle { AccentChipButtonStyle() }

    /// The chip in its filled (active) form, or in a colour of its own.
    static func accentChip(filled: Bool = false, tint: Color? = nil) -> AccentChipButtonStyle {
        AccentChipButtonStyle(filled: filled, tint: tint)
    }
}

/// A full-width call to action (Share Ayah, a welcome page's Continue, Allow Location, a dua
/// session's Next): Liquid Glass carrying a breath of the accent, with the label in the accent.
///
/// These were solid accent slabs under white labels until 2026-11-18, the system's
/// `.borderedProminent` in the notices and two hand-drawn fills (Abu: "that full colored background
/// share ayah is hideous and so are all buttons like that lets make it liquid glass and look
/// prettier"). The tint is what sets the primary apart from a plain glass button beside it (the dua
/// session's Listen), and `tinted: false` is that plain glass for a second full-width choice under
/// a primary (Use the Beta Text), which was the system's `.bordered`. Under the Classic Look and
/// before iOS 26 the same shape draws the glass fallback, a material under the tint, so it is never
/// the slab again.
///
/// The button is as wide as it is offered and at least `minHeight` tall; the label brings its own
/// font. A capsule, or a rounded rectangle at `cornerRadius` where it closes a block of tiles.
struct GlassActionButtonStyle: ButtonStyle {
    @Environment(\.appearance) private var appearance
    @Environment(\.isEnabled) private var isEnabled

    /// How much of the accent the primary's glass carries.
    static let tint: Double = 0.16

    /// The capsule's least height: 50 pt on the phone, 36 on the watch, where 50 is a quarter of the face.
    #if os(watchOS)
    static let standardHeight: CGFloat = 36
    private static let sidePadding: CGFloat = 10
    #else
    static let standardHeight: CGFloat = 50
    private static let sidePadding: CGFloat = 16
    #endif

    var tinted = true
    var minHeight: CGFloat = GlassActionButtonStyle.standardHeight
    var cornerRadius: CGFloat? = nil

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundColor(appearance.accent)
            .multilineTextAlignment(.center)
            .padding(.horizontal, Self.sidePadding)
            .frame(maxWidth: .infinity)
            .frame(minHeight: minHeight)
            .contentShape(Rectangle())
            .conditionalGlassEffect(useColor: tinted ? Self.tint : nil, cornerRadius: cornerRadius)
            .pointerHighlight(RoundedRectangle(cornerRadius: cornerRadius ?? minHeight / 2, style: .continuous))
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.5)
    }
}

extension ButtonStyle where Self == GlassActionButtonStyle {
    /// `.buttonStyle(.glassAction)`: the full-width call to action.
    static var glassAction: GlassActionButtonStyle { GlassActionButtonStyle() }

    /// The call to action at a height of its own, squared off to sit with a block of tiles, or
    /// untinted as the second choice under a primary.
    static func glassAction(tinted: Bool = true, minHeight: CGFloat = GlassActionButtonStyle.standardHeight,
                            cornerRadius: CGFloat? = nil) -> GlassActionButtonStyle {
        GlassActionButtonStyle(tinted: tinted, minHeight: minHeight, cornerRadius: cornerRadius)
    }
}

/// A button INSIDE a card, a row or a popover, as wide as it is offered (Change Home City, View Full Prayers,
/// Learn More, Tree of Narrators): the accent's words on a breath of the accent, at one height, in one shape
/// and in one font, wherever it stands.
///
/// Abu, 2026-12-30: "We need consistency in buttons and components ... like change home city and view full
/// prayers". The two were 36 and 37 points tall, one filled and one glass, one in the footnote font and one in
/// the body; nine more had each been drawn by hand since. The page's or the sheet's own action, standing by
/// itself, is `GlassActionButtonStyle`; a small chip beside words is `AccentChipButtonStyle`.
///
/// `isMain` fills it, for the one of several that is the answer most people want. Two side by side go in a
/// `CardButtonRow`, which gives them one height.
struct CardButtonStyle: ButtonStyle {
    var isMain = false
    /// The words' own color where it is not the accent (the Adhan tab's quiet words under Multicolor).
    var tint: Color? = nil
    /// Only as wide as its words, where it stands beside or under text instead of filling the card.
    var hugs = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .cardButtonLook(isMain: isMain, tint: tint, hugs: hugs, isPressed: configuration.isPressed)
    }
}

/// What a `.cardButton` looks like, for the label of a `Menu`, which takes no button style.
private struct CardButtonLook: ViewModifier {
    @Environment(\.appearance) private var appearance
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.skyPageFill) private var skyPageFill
    @Environment(\.sharesCardButtonHeight) private var sharesHeight

    /// With the finger's margin around it the target is 44 points.
    #if os(watchOS)
    private static let height: CGFloat = 32
    #else
    private static let height: CGFloat = 40
    #endif

    let isMain: Bool
    let tint: Color?
    let hugs: Bool
    let isPressed: Bool

    func body(content: Content) -> some View {
        let accent = tint ?? appearance.accent
        let shape = ChipShape(.subheadline)
        let words = content
            .font(.subheadline.weight(.semibold))
            .foregroundColor(isMain ? .white : accent)
            .multilineTextAlignment(.center)
            .padding(.horizontal, hugs ? 16 : 12)
            .padding(.vertical, 8)
            .frame(maxWidth: hugs ? nil : .infinity, minHeight: Self.height, maxHeight: sharesHeight ? .infinity : nil)
        Group {
            if skyPageFill && !isMain {
                // Under the Adhan tab's whole-tab sky the page behind is a picture, so the quiet button is clear
                // glass there, as every other shape on that page is.
                words.conditionalGlassEffect(chip: .subheadline)
            } else {
                words.background(shape.fill(isMain ? accent.underWhiteText(dark: colorScheme == .dark) : accent.opacity(0.14)))
            }
        }
        .contentShape(Rectangle().inset(by: -2))
        .pointerHighlight(shape)
        .opacity(isEnabled ? (isPressed ? 0.6 : 1) : 0.5)
    }
}

extension View {
    /// See `CardButtonStyle`.
    func cardButtonLook(isMain: Bool = false, tint: Color? = nil, hugs: Bool = false, isPressed: Bool = false) -> some View {
        modifier(CardButtonLook(isMain: isMain, tint: tint, hugs: hugs, isPressed: isPressed))
    }
}

extension Color {
    /// This color as the ground of white words, darkened only as far as they need to read at 4.5:1. Worked out
    /// where it is drawn: a fixed shade took Multicolor's color from the tab the app was on, so a badge drawn
    /// while coming from Settings stayed green on the gold Adhan tab.
    func underWhiteText(dark: Bool) -> Color {
        #if os(iOS)
        let base = UIColor(self)
        let style = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
        let white = AccentContrast.RGB(r: 1, g: 1, b: 1)
        return Color(UIColor { traits in
            let shade = AccentContrast.rgb(base.resolvedColor(with: UITraitCollection(traitsFrom: [traits, style])))
            return AccentContrast.uiColor(AccentContrast.legible(shade, against: white, target: AccentContrast.textRatio))
        })
        #else
        return self
        #endif
    }
}

extension ButtonStyle where Self == CardButtonStyle {
    /// `.buttonStyle(.cardButton)`: a button inside a card, a row or a popover.
    static var cardButton: CardButtonStyle { CardButtonStyle() }

    /// The card's main answer, filled; a button in a color of its own; or one no wider than its words.
    static func cardButton(isMain: Bool = false, tint: Color? = nil, hugs: Bool = false) -> CardButtonStyle {
        CardButtonStyle(isMain: isMain, tint: tint, hugs: hugs)
    }
}

/// Two or three `.cardButton`s side by side, each as tall as the tallest, whichever language makes one of them
/// wrap. One under another at the accessibility sizes, where half a row holds a few letters.
struct CardButtonRow<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ViewBuilder let content: () -> Content

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 8) { content() }
            } else {
                HStack(spacing: 8) { content() }
            }
        }
        .sharesCardButtonHeight()
        .fixedSize(horizontal: false, vertical: true)
    }
}

extension View {
    /// The `.cardButton`s in here are each as tall as they are offered: `CardButtonRow`'s, and a flow's whose rows
    /// have one height.
    func sharesCardButtonHeight() -> some View { environment(\.sharesCardButtonHeight, true) }
}

private struct SharesCardButtonHeightKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    fileprivate var sharesCardButtonHeight: Bool {
        get { self[SharesCardButtonHeightKey.self] }
        set { self[SharesCardButtonHeightKey.self] = newValue }
    }
}

// MARK: - Compact/regular layout migrations

// Not iOS-gated: the Quran tab (which owns one of these migrations) compiles for watchOS too, where
// `columns` is simply always false and this never fires. Nothing inside is platform-specific.
/// Runs a sidebar/stack state migration when the window REALLY crosses the compact/regular boundary,
/// and never when iOS crosses it on its own behalf.
///
/// The iPad and Mac tabs (Islam, Quran, Hadith) each swap between a `NavigationSplitView` and a
/// `NavigationStack`, and each carries the open item across the swap so a Split View drag or a Stage
/// Manager resize does not dump the user back on the list. Those migrations are LOSSY by nature - the
/// stack path holds only the top-level section, so anything pushed deeper inside the detail column's
/// own stack (a Pillars & Beliefs article, say) is not in it and does not survive the round trip.
///
/// That was fine while only a real resize could trigger one. It isn't: sending the app to the
/// background makes iOS re-lay the window out COMPACT and then REGULAR again for its app-switcher
/// snapshots. Measured on an iPad Pro 11-inch, half a second after `.background`: compact at +494 ms,
/// regular again at +931 ms. Both flips ran the migration with nobody looking, so simply leaving the
/// app and coming back re-seated the navigation - the article gone, the section back at its root, the
/// scroll position lost. "When I screenshot or disappear and come back sometimes it reorients itself"
/// (Abu, 2026-09-09, iPad/Mac).
///
/// So: never migrate while the scene is `.background`, and remember the layout each migration settled
/// on. A flip observed while the app is away updates nothing, so the state still describes the layout
/// the user left. If the window genuinely DID change shape while the app was away (resized from the
/// app switcher, say), the phase change on the way back finds the mismatch and migrates then, once.
///
/// `.background` rather than "only while `.active`": the snapshot passes all land squarely in
/// `.background` (measured), while `.inactive` is an ordinary state for a foreground app - a system
/// alert over it, a Control Center pull, an unfocused Mac window - and a resize made in any of those
/// is a real one that should still carry.
struct ColumnLayoutMigration: ViewModifier {
    let columns: Bool
    let migrate: (Bool) -> Void

    @Environment(\.scenePhase) private var scenePhase
    /// The layout the state was last reconciled against; nil until the first active observation, which
    /// only records (there is nothing to carry across on the way in).
    @State private var reconciled: Bool?

    /// The layout and the phase together, handed to `reconcile` as they are NOW. An `onChange` closure
    /// is the view's from before the change: reading `columns` there answered the old layout, so on the
    /// tab on screen nothing was carried until the NEXT resize, which then carried the wrong way. A
    /// window widened over Al-Baqarah came back on Al-Fatihah and saved that as the last read
    /// (2026-12-16; the other tabs appear again after a resize, and `onAppear` covered them).
    private struct Now: Equatable {
        let columns: Bool
        let phase: ScenePhase
    }

    /// The newest pass's `migrate`, for the same reason: the old one belongs to a tab that still reads
    /// its old width (the Hadith tab asks for it again before it reopens the book).
    private final class Latest {
        var migrate: (Bool) -> Void = { _ in }
    }
    @State private var latest = Latest()

    func body(content: Content) -> some View {
        let now = Now(columns: columns, phase: scenePhase)
        latest.migrate = migrate
        return content
            .onChange(of: now) { reconcile($0) }
            .onAppear { reconcile(now) }
    }

    private func reconcile(_ now: Now) {
        guard now.phase != .background else { return }
        guard let previous = reconciled else {
            reconciled = now.columns
            return
        }
        guard previous != now.columns else { return }
        reconciled = now.columns
        latest.migrate(now.columns)
    }
}

extension View {
    /// See `ColumnLayoutMigration`: `migrate` runs only for a boundary crossing the USER caused.
    func columnLayoutMigration(columns: Bool, migrate: @escaping (Bool) -> Void) -> some View {
        modifier(ColumnLayoutMigration(columns: columns, migrate: migrate))
    }
}

/// Rounds a view's height UP to a whole number of points: for a List row that draws its own hairlines.
///
/// A hairline is one pixel tall, and it is drawn between the two pixel rows its edges round to. The
/// summary's row is as tall as its text makes it, a fraction of a point more often than not, while
/// the List's cell is a whole number of points; the row sits centred in the cell, so the difference
/// moved everything in it by half of itself, and when that was half a pixel each hairline's two
/// edges rounded either to the SAME pixel row (no line) or to rows two apart (a line twice as
/// thick). Which text size and how many lines do that is chance: on Abu's phone the line under the
/// Ayah of the Day was missing while the Hadith of the Day's, the same code, was there (2026-11-29:
/// "Divided between Hadith of the day and the stuff below but not for quran ayah of the day"); on
/// the iPhone 17 Pro it went missing at the Extra Small text size, with the hairline after it two
/// pixels thick.
///
/// Used on each row of a summary (`SummaryRow`), so the hairline under it starts on a pixel under
/// text of any height. The Islam tab's
/// TODAY row does the same round its one line (`IslamTodaySection`), which is why this lives here
/// and not with the summary's rows: the siblings without the Quran folder compile that section.
/// `SummaryHairlineTests` pins the rounding. (Before iOS 16 there is no `Layout`, and the text
/// keeps its fraction.)
struct WholePointHeight: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 16.0, watchOS 9.0, *) {
            WholePointHeightLayout { content }
        } else {
            content
        }
    }
}

@available(iOS 16.0, watchOS 9.0, *)
private struct WholePointHeightLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let size = child.sizeThatFits(proposal)
        return CGSize(width: size.width, height: size.height.rounded(.up))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        // From the top: the fraction of a point that was added sits under the text.
        subviews.first?.place(at: CGPoint(x: bounds.minX, y: bounds.minY), anchor: .topLeading,
                              proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
}
