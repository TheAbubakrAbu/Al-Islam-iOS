import SwiftUI

// MARK: - Empty and loading placeholders

/// What a place with nothing to show draws instead of a bare grey sentence: an SF Symbol in a soft wash
/// of its tint, beside or above the sentence that says why it is empty (Abu, 2026-12-09: "Use
/// placeholders and sf symbols everywhere ... When loading or if there's no data make it pretty").
///
/// Two sizes:
/// - `.row` sits in a List section among other sections (an empty BOOKMARKS section on the Quran tab):
///   the symbol leads the sentence, the way a row's icon does.
/// - `.page` is a list, a section or a sheet with nothing else in it (a search that found nothing): the
///   symbol stands larger, centred over the words, as the system's `ContentUnavailableView` draws.
///   That view needs iOS 17 and watchOS 10; this app still supports iOS 16 and watchOS 9.
///
/// The sentence is a `Text`, built the way `Text` builds it, so every caller keeps the localized string
/// it already had. The tint is the accent unless the place means something else: green for a good
/// empty ("Nothing to make up"), orange for a failure, red for an error.
struct EmptyStateView: View {
    enum Size {
        /// The symbol leads the sentence: one row among others.
        case row
        /// The symbol stands over the sentence, centred: the only thing in its list or sheet.
        case page
    }

    @Environment(\.appearance) private var appearance

    let symbol: String
    let title: Text?
    let message: Text?
    var tint: Color?
    var size: Size

    init(message: Text?, symbol: String, title: Text? = nil, tint: Color? = nil, size: Size = .row) {
        self.symbol = symbol
        self.title = title
        self.message = message
        self.tint = tint
        self.size = size
    }

    /// A literal is looked up in the string catalog, as `Text("...")` does.
    init(_ message: LocalizedStringKey, symbol: String, title: LocalizedStringKey? = nil, tint: Color? = nil, size: Size = .row) {
        self.init(message: Text(message), symbol: symbol, title: title.map { Text($0) }, tint: tint, size: size)
    }

    /// A string that is already localized (`String(localized:)`, a value built in code) shows as it is,
    /// as `Text(someString)` does.
    @_disfavoredOverload
    init<S: StringProtocol>(_ message: S, symbol: String, title: S? = nil, tint: Color? = nil, size: Size = .row) {
        self.init(message: Text(message), symbol: symbol, title: title.map { Text($0) }, tint: tint, size: size)
    }

    var body: some View {
        let color = tint ?? appearance.accent
        Group {
            switch size {
            case .row:
                HStack(spacing: WatchMetric.pick(12, watch: 7)) {
                    PlaceholderSymbol(symbol: symbol, tint: color, size: .row)
                    words(alignment: .leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 4)
            case .page:
                VStack(spacing: 12) {
                    PlaceholderSymbol(symbol: symbol, tint: color, size: .page)
                    words(alignment: .center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func words(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 3) {
            if let title {
                title
                    .font(size == .page ? .headline : .subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
            }
            if let message {
                message
                    .font(size == .page ? .subheadline : .footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(alignment == .center ? .center : .leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// What a place shows while its content is on the way: the symbol of what is coming, breathing in its
/// wash, and a small spinner beside the sentence ("Loading the names..."). Same two sizes as
/// `EmptyStateView`, so a place that loads and then turns out empty keeps one shape.
///
/// A spinner still means real work: a pushed screen must have its content ready when it opens (Abu,
/// 2026-11-13), so this is for the loads that genuinely happen while you look.
struct LoadingStateView: View {
    @Environment(\.appearance) private var appearance

    let symbol: String
    let message: Text?
    var tint: Color?
    var size: EmptyStateView.Size

    init(message: Text?, symbol: String, tint: Color? = nil, size: EmptyStateView.Size = .row) {
        self.symbol = symbol
        self.message = message
        self.tint = tint
        self.size = size
    }

    init(_ message: LocalizedStringKey, symbol: String, tint: Color? = nil, size: EmptyStateView.Size = .row) {
        self.init(message: Text(message), symbol: symbol, tint: tint, size: size)
    }

    @_disfavoredOverload
    init<S: StringProtocol>(_ message: S, symbol: String, tint: Color? = nil, size: EmptyStateView.Size = .row) {
        self.init(message: Text(message), symbol: symbol, tint: tint, size: size)
    }

    var body: some View {
        let color = tint ?? appearance.accent
        Group {
            switch size {
            case .row:
                HStack(spacing: 12) {
                    // The wrist has room for the spinner and its words.
                    #if os(iOS)
                    PlaceholderSymbol(symbol: symbol, tint: color, size: .row, pulses: true)
                    #endif
                    spinnerLine
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 4)
            case .page:
                VStack(spacing: 12) {
                    PlaceholderSymbol(symbol: symbol, tint: color, size: .page, pulses: true)
                    spinnerLine
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var spinnerLine: some View {
        HStack(spacing: 8) {
            ProgressView()
                .controlSize(.small)
                #if os(watchOS)
                // It takes all the width it is offered there.
                .frame(width: 18, height: 18)
                #endif
            if let message {
                message
                    .font(size == .page ? .subheadline : .footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// The symbol of a placeholder: hierarchical, in its tint, on a round wash of the same tint. Scales with
/// Dynamic Type. A loading placeholder's symbol breathes (iOS 17 and watchOS 10 draw the system's
/// pulse; iOS 16 fades it by hand), except under Reduce Motion or Low Power Mode.
struct PlaceholderSymbol: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let symbol: String
    let tint: Color
    let size: EmptyStateView.Size
    var pulses = false

    @ScaledMetric(relativeTo: .subheadline) private var rowDiameter: CGFloat = PlaceholderSymbol.rowBase
    @ScaledMetric(relativeTo: .title) private var pageDiameter: CGFloat = PlaceholderSymbol.pageBase

    #if os(watchOS)
    private static let rowBase: CGFloat = 26
    private static let pageBase: CGFloat = 44
    #else
    private static let rowBase: CGFloat = 32
    private static let pageBase: CGFloat = 64
    #endif

    @State private var dimmed = false

    var body: some View {
        let diameter = size == .row ? rowDiameter : pageDiameter
        let still = !pulses || reduceMotion || appearance.reduceAnimations
        ZStack {
            Circle()
                .fill(tint.opacity(0.14))
            glyph(diameter: diameter, still: still)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func glyph(diameter: CGFloat, still: Bool) -> some View {
        let image = Image(systemName: symbol)
            .font(.system(size: diameter * 0.45, weight: .semibold))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(tint)
        if still {
            image
        } else if #available(iOS 17, watchOS 10, *) {
            image.symbolEffect(.pulse, options: .repeating)
        } else {
            image
                .opacity(dimmed ? 0.4 : 1)
                .onAppear {
                    withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { dimmed = true }
                }
        }
    }
}

// MARK: - The skeleton of a page that is opening

#if os(iOS)
private struct SkeletonShapeKey: EnvironmentKey {
    static let defaultValue: SkeletonShape = .list
}

extension EnvironmentValues {
    /// The outline this page opens on.
    var skeletonShape: SkeletonShape {
        get { self[SkeletonShapeKey.self] }
        set { self[SkeletonShapeKey.self] = newValue }
    }
}

/// A page's list, held back until its skeleton is on screen (`PageOpening`). In `ConditionalListStyle`, so
/// every list of the app has it; it does nothing where nothing is opening.
struct OpensOnSkeleton: ViewModifier {
    @Environment(\.pageOpening) private var opening
    @Environment(\.skeletonShape) private var shape

    func body(content: Content) -> some View {
        if let opening {
            OpeningGate(opening: opening, shape: shape) { content }
        } else {
            content
        }
    }
}

extension View {
    /// `OpensOnSkeleton` for a page or a sheet that scrolls without being a list.
    func opensOnSkeleton(_ shape: SkeletonShape) -> some View {
        modifier(OpensOnSkeleton()).environment(\.skeletonShape, shape)
    }
}

/// The same for a page whose work is in making its view, not in laying it out (the word card reads its
/// grammar as it is made): `page` is not asked for until the skeleton is up.
struct MadeBehindSkeleton<Page: View>: View {
    let shape: SkeletonShape
    @ViewBuilder let page: () -> Page
    @Environment(\.pageOpening) private var opening

    var body: some View {
        if let opening {
            OpeningGate(opening: opening, shape: shape, page: page)
        } else {
            page()
        }
    }
}

/// A whole page held back until its skeleton is on screen: for a page that finds its place as it appears (a
/// surah at an ayah, a chapter at a hadith), whose bars and first scroll belong with its rows.
struct OpensBehindSkeleton<Page: View>: View {
    /// What the bar says until the page's own bar is there.
    private let title: String
    private let shape: SkeletonShape
    /// The page's own, which it keeps to cover itself with when its rows change (`PageOpening.cover`).
    private let opening: PageOpening
    private let page: () -> Page

    init(title: String, shape: SkeletonShape, opening: PageOpening, @ViewBuilder page: @escaping () -> Page) {
        self.title = title
        self.shape = shape
        self.opening = opening
        self.page = page
    }

    var body: some View {
        OpeningGate(opening: opening, shape: shape, title: title) {
            page().environment(\.pageOpening, nil)
        }
    }
}

private struct OpeningGate<Page: View>: View {
    @ObservedObject var opening: PageOpening
    let shape: SkeletonShape
    var title: String? = nil
    @ViewBuilder let page: () -> Page

    private var hidden: Bool { opening.stage != .shown || opening.covered != nil }

    var body: some View {
        ZStack {
            if opening.stage != .skeleton {
                page().opacity(hidden ? 0 : 1)
            }
            if hidden {
                skeleton
                    .transition(.opacity)
                    .onAppear { opening.begin() }
            }
        }
    }

    @ViewBuilder
    private var skeleton: some View {
        if opening.covered != nil {
            // Over a page whose bar is its own.
            SkeletonPage(shape: opening.covered ?? shape)
                .ignoresSafeArea(edges: .bottom)
                .accentWashedBackground()
        } else if let title {
            SkeletonPage(shape: shape)
                .ignoresSafeArea(edges: .bottom)
                .accentWashedBackground()
                .navigationTitle(Text(verbatim: title))
                .navigationBarTitleDisplayMode(.inline)
        } else {
            SkeletonPage(shape: shape)
                .ignoresSafeArea(edges: .bottom)
        }
    }
}

/// The skeleton itself: soft bars where the words will be, in the cards they will stand in. One UIKit view of
/// three shape layers, and the pulse a Core Animation one: it costs a frame nothing to draw, and it goes on
/// breathing while the main thread builds the page behind it, where a SwiftUI animation would stop.
struct SkeletonPage: UIViewRepresentable {
    @Environment(\.appearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.listUsesDefaultView) private var usesDefaultView
    @Environment(\.layoutDirection) private var layoutDirection

    var shape: SkeletonShape = .list

    func makeUIView(context: Context) -> SkeletonCanvas { SkeletonCanvas() }

    func updateUIView(_ canvas: SkeletonCanvas, context: Context) {
        canvas.wear(SkeletonCanvas.Look(
            shape: shape,
            card: usesDefaultView || appearance.themeRowBackground != nil
                ? appearance.themeRowBackground.map(UIColor.init) ?? .secondarySystemGroupedBackground : .clear,
            tint: UIColor(appearance.accent),
            still: reduceMotion || appearance.reduceAnimations,
            mirrored: layoutDirection == .rightToLeft
        ))
    }
}

final class SkeletonCanvas: UIView {
    struct Look: Equatable {
        var shape: SkeletonShape
        var card: UIColor
        var tint: UIColor
        var still: Bool
        var mirrored: Bool
    }

    /// How far the outline grows with the reader's text size.
    static let largest: CGFloat = 1.6
    static let rowHeight: CGFloat = 54

    private var look: Look?
    private let cards = CAShapeLayer()
    private let bars = CAShapeLayer()
    private let tints = CAShapeLayer()
    private var drawnSize = CGSize.zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        accessibilityElementsHidden = true
        clipsToBounds = true
        backgroundColor = .clear
        for shape in [cards, bars, tints] {
            shape.actions = ["path": NSNull(), "fillColor": NSNull(), "opacity": NSNull()]
            layer.addSublayer(shape)
        }
    }

    required init?(coder: NSCoder) { nil }

    func wear(_ next: Look) {
        guard next != look else { return }
        look = next
        drawnSize = .zero
        setNeedsLayout()
        pulse()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        pulse()
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        drawnSize = .zero
        setNeedsLayout()
    }

    private func pulse() {
        for shape in [bars, tints] {
            shape.removeAnimation(forKey: "pulse")
            guard window != nil, look?.still == false else { continue }
            let breath = CABasicAnimation(keyPath: "opacity")
            breath.fromValue = 1
            breath.toValue = 0.45
            breath.duration = 0.8
            breath.autoreverses = true
            breath.repeatCount = .infinity
            breath.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            shape.add(breath, forKey: "pulse")
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let look, bounds.width > 40, bounds.size != drawnSize else { return }
        drawnSize = bounds.size
        let scale = min(Self.largest, UIFontMetrics(forTextStyle: .body).scaledValue(for: 100, compatibleWith: traitCollection) / 100)
        var pen = Pen(width: bounds.width, height: bounds.height, mirrored: look.mirrored, scale: scale, bare: look.shape == .rows)
        pen.draw(look.shape)
        cards.path = pen.cards
        bars.path = pen.bars
        tints.path = pen.tints
        cards.fillColor = look.card.resolvedColor(with: traitCollection).cgColor
        bars.fillColor = UIColor.label.resolvedColor(with: traitCollection).withAlphaComponent(0.09).cgColor
        tints.fillColor = look.tint.resolvedColor(with: traitCollection).withAlphaComponent(0.16).cgColor
    }

    /// Lays the outline out, top to bottom, until the screen is full.
    private struct Pen {
        let cards = CGMutablePath(), bars = CGMutablePath(), tints = CGMutablePath()
        private let bounds: CGSize, mirrored: Bool, scale: CGFloat
        /// The column the rows stand in: the list's own margins, and its reading width on a wide screen.
        private let left: CGFloat, width: CGFloat
        private var y: CGFloat = 0
        private var line = 0

        private static var corner: CGFloat {
            if #available(iOS 26.0, *) { return 26 }
            return 10
        }

        init(width: CGFloat, height: CGFloat, mirrored: Bool, scale: CGFloat, bare: Bool) {
            bounds = CGSize(width: width, height: height)
            self.mirrored = mirrored
            self.scale = scale
            let margin: CGFloat = bare ? 0 : width >= 390 ? 20 : 16
            self.width = min(width - margin * 2, ReadingColumn.width - margin * 2)
            left = (width - self.width) / 2
        }

        mutating func draw(_ shape: SkeletonShape) {
            switch shape {
            case .list:
                y = 8
                hero()
                while y < bounds.height { header(); rows(line % 2 == 0 ? 4 : 6) }
            case .sheet:
                while y < bounds.height { header(); rows(line % 2 == 0 ? 4 : 6) }
            case .article:
                y = 8
                hero()
                while y < bounds.height { header(); prose(5) }
            case .ayahs:
                y = 8
                while y < bounds.height { verse(arabic: 2, english: 2) }
            case .hadiths:
                y = 8
                while y < bounds.height { verse(arabic: 4, english: 5) }
            case .rows:
                rows(max(1, Int((bounds.height / (SkeletonCanvas.rowHeight * scale)).rounded())), inset: 0)
            case .mushaf:
                let lines = 15, step = bounds.height * 0.9 / CGFloat(lines)
                for index in 0..<lines {
                    bar(x: 6, y: bounds.height * 0.03 + step * CGFloat(index), width: width - 12, height: min(26, step * 0.5))
                }
            }
        }

        private func place(_ rect: CGRect) -> CGRect {
            mirrored ? CGRect(x: bounds.width - rect.maxX, y: rect.minY, width: rect.width, height: rect.height) : rect
        }

        /// `x` counts from the column's leading edge.
        private func add(_ path: CGMutablePath, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat, corner: CGFloat) {
            guard width > 1, height > 1 else { return }
            let corner = min(corner, height / 2, width / 2)
            path.addRoundedRect(in: place(CGRect(x: left + x, y: y, width: width, height: height)), cornerWidth: corner, cornerHeight: corner)
        }

        private func bar(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) {
            add(bars, x: x, y: y, width: width, height: height, corner: 5)
        }

        private mutating func card(_ height: CGFloat) -> CGFloat {
            let top = y
            add(cards, x: 0, y: top, width: width, height: height, corner: Self.corner)
            y += height + 12
            return top
        }

        /// The words' lengths, uneven as words are, the same every time.
        private mutating func share() -> CGFloat {
            line += 1
            return [0.62, 0.44, 0.71, 0.52, 0.38, 0.66, 0.48][line % 7]
        }

        private mutating func hero() {
            let top = card(118 * scale), icon = 48 * scale
            add(tints, x: 16, y: top + 16, width: icon, height: icon, corner: 14)
            bar(x: icon + 30, y: top + 21, width: (width - icon - 46) * 0.6, height: 16 * scale)
            bar(x: icon + 30, y: top + 21 + 26 * scale, width: (width - icon - 46) * 0.85, height: 11 * scale)
            bar(x: 16, y: top + 82 * scale, width: (width - 32) * 0.92, height: 11 * scale)
        }

        private mutating func header() {
            bar(x: 16, y: y + 10, width: 112 * scale, height: 11 * scale)
            y += 10 + 11 * scale + 9
        }

        private mutating func rows(_ count: Int, inset: CGFloat = 16) {
            let height = SkeletonCanvas.rowHeight * scale, icon = 28 * scale
            let top = inset == 0 ? 0 : card(height * CGFloat(count))
            for index in 0..<count {
                let middle = top + height * (CGFloat(index) + 0.5)
                add(tints, x: inset, y: middle - icon / 2, width: icon, height: icon, corner: 8)
                bar(x: inset + icon + 14, y: middle - 7 * scale, width: (width - icon - 60) * share(), height: 14 * scale)
            }
        }

        private mutating func prose(_ count: Int) {
            let step = 25 * scale
            let top = card(step * CGFloat(count) + 20)
            for index in 0..<count {
                let last = index == count - 1
                bar(x: 16, y: top + 16 + step * CGFloat(index), width: (width - 32) * (last ? 0.55 : 0.94 + 0.02 * CGFloat(index % 3)), height: 12 * scale)
            }
        }

        private mutating func verse(arabic: Int, english: Int) {
            let arabicStep = 44 * scale, englishStep = 23 * scale, lead = 26 * scale
            let top = card(16 + lead + 14 + arabicStep * CGFloat(arabic) + 6 + englishStep * CGFloat(english) + 10)
            add(tints, x: 16, y: top + 16, width: 54 * scale, height: lead, corner: lead / 2)
            add(tints, x: width - 16 - lead, y: top + 16, width: lead, height: lead, corner: lead / 2)
            var at = top + 16 + lead + 14
            for index in 0..<arabic {
                // Arabic begins on the right, whatever the app's own language.
                let length = (width - 32) * (index == arabic - 1 ? 0.58 : 1)
                bar(x: mirrored ? 16 : width - 16 - length, y: at + 8 * scale, width: length, height: 22 * scale)
                at += arabicStep
            }
            at += 6
            for index in 0..<english {
                bar(x: 16, y: at, width: (width - 32) * (index == english - 1 ? 0.5 : 0.96), height: 12 * scale)
                at += englishStep
            }
        }
    }
}
#endif

// MARK: - A page whose words are still being read

/// A section whose rows are on their way (a pack being parsed as its page opens): their outline, in the
/// card they will stand in, instead of a spinner. The watch, which has no room for an outline, keeps the
/// symbol and its spinner.
struct LoadingRows: View {
    var spoken: LocalizedStringKey? = nil
    let symbol: String
    var count = 6

    #if os(iOS)
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1
    #endif

    var body: some View {
        #if os(iOS)
        SkeletonPage(shape: .rows)
            .frame(height: SkeletonCanvas.rowHeight * min(scale, SkeletonCanvas.largest) * CGFloat(count))
            .accessibilityElement()
            .accessibilityLabel(Text(spoken ?? "Loading…"))
        #else
        LoadingStateView(message: spoken.map { Text($0) }, symbol: symbol, size: .page)
        #endif
    }
}

/// `LoadingRows` for a whole page with no list of its own yet.
struct LoadingPage: View {
    let symbol: String

    var body: some View {
        #if os(iOS)
        SkeletonPage(shape: .article)
            .ignoresSafeArea(edges: .bottom)
            .accentWashedBackground()
            .accessibilityElement()
            .accessibilityLabel("Loading…")
        #else
        LoadingStateView(message: nil, symbol: symbol, size: .page)
        #endif
    }
}
