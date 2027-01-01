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
/// For a load that genuinely happens while you look. A page on its way in has its skeleton instead
/// (`PageOpening`), and a page whose data is still being read has `LoadingRows` or `LoadingPage`.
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
    /// Where in the code the list is styled: the page's name for `PagePace`.
    let file: StaticString
    let line: UInt
    @Environment(\.pageOpening) private var opening
    @Environment(\.skeletonShape) private var shape

    func body(content: Content) -> some View {
        if let opening {
            OpeningGate(opening: opening, shape: shape, name: "\(file):\(line)") { content }
        } else {
            content
        }
    }
}

extension View {
    /// `OpensOnSkeleton` for a page or a sheet that scrolls without being a list.
    func opensOnSkeleton(_ shape: SkeletonShape, file: StaticString = #fileID, line: UInt = #line) -> some View {
        PageOpening.watch()
        return modifier(OpensOnSkeleton(file: file, line: line)).environment(\.skeletonShape, shape)
    }
}

/// SwiftUI's own, for every page of the app, and one thing more: the page watches its opening (`PageOpening.watch`).
/// A list inside a reader is made by the reader, not by the page, so a page that loads something as it appears
/// would not know that its rows had come.
struct ScrollViewReader<Content: View>: View {
    private let content: (ScrollViewProxy) -> Content

    init(@ViewBuilder content: @escaping (ScrollViewProxy) -> Content) {
        PageOpening.watch()
        self.content = content
    }

    var body: some View { SwiftUI.ScrollViewReader(content: content) }
}

/// The same for a page whose work is in making its view, not in laying it out (the word card reads its
/// grammar as it is made): `page` is not asked for until the skeleton is up.
struct MadeBehindSkeleton<Page: View>: View {
    private let shape: SkeletonShape
    /// The page's name for `PagePace`.
    private let name: String
    private let page: () -> Page
    @Environment(\.pageOpening) private var opening

    init(shape: SkeletonShape, name: String, @ViewBuilder page: @escaping () -> Page) {
        self.shape = shape
        self.name = name
        self.page = page
        PageOpening.watch()
    }

    var body: some View {
        if let opening {
            OpeningGate(opening: opening, shape: shape, name: name, page: page)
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
    /// Its name for `PagePace`.
    private let name: String
    private let shape: SkeletonShape
    /// The page's own, which it keeps to cover itself with when its rows change (`PageOpening.cover`).
    private let opening: PageOpening
    private let page: () -> Page

    init(title: String, name: String, shape: SkeletonShape, opening: PageOpening, @ViewBuilder page: @escaping () -> Page) {
        self.title = title
        self.name = name
        self.shape = shape
        self.opening = opening
        self.page = page
        PageOpening.watch()
    }

    var body: some View {
        OpeningGate(opening: opening, shape: shape, name: name, title: title) {
            page().environment(\.pageOpening, nil)
        }
    }
}

private struct OpeningGate<Page: View>: View {
    @ObservedObject var opening: PageOpening
    let shape: SkeletonShape
    let name: String
    var title: String? = nil
    @ViewBuilder let page: () -> Page

    private var hidden: Bool { opening.stage != .shown || opening.covered != nil }

    var body: some View {
        let _ = opening.meet(name, shape: shape)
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

/// The skeleton itself: soft bars where the words will be, in the cards they will stand in, and a light that passes
/// over them the way the page is read. One UIKit view of three shape layers, and the light a Core Animation one: it
/// costs a frame nothing to draw, and it goes on while the main thread builds the page behind it, where a SwiftUI
/// animation would stop.
struct SkeletonPage: UIViewRepresentable {
    @Environment(\.appearance) private var appearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.listUsesDefaultView) private var usesDefaultView
    @Environment(\.layoutDirection) private var layoutDirection

    var shape: SkeletonShape = .list
    /// For words that are being read, which may take no time at all: nothing gray until a moment has passed.
    var late = false

    func makeUIView(context: Context) -> SkeletonCanvas { SkeletonCanvas(late: late) }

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

        /// Arabic is read from the right whatever the app's own language.
        var lightFromTheLeft: Bool {
            switch shape {
            case .ayahs, .hadiths, .ayahRows, .picture: return false
            case .drawn(let drawing): return drawing.leftToRight
            case .list, .resource, .article, .rows: return !mirrored
            }
        }
    }

    /// How far the outline grows with the reader's text size.
    static let largest: CGFloat = 1.6
    static let rowHeight: CGFloat = 54
    static let ayahRowHeight: CGFloat = 84

    private var look: Look?
    private let cards = CAShapeLayer()
    /// The bars and what wears the tint, seen by the light.
    private let ink = CALayer()
    private let bars = CAShapeLayer()
    private let tints = CAShapeLayer()
    private let light = CAGradientLayer()
    private var drawnSize = CGSize.zero
    private let late: Bool

    init(frame: CGRect = .zero, late: Bool = false) {
        self.late = late
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        accessibilityElementsHidden = true
        clipsToBounds = true
        backgroundColor = .clear
        for shape in [cards, bars, tints] {
            shape.actions = ["path": NSNull(), "fillColor": NSNull(), "opacity": NSNull()]
        }
        layer.addSublayer(cards)
        layer.addSublayer(ink)
        ink.addSublayer(bars)
        ink.addSublayer(tints)
        light.colors = [0.5, 1, 0.5].map { UIColor(white: 0, alpha: $0).cgColor }
        light.locations = [-0.8, -0.4, 0]
    }

    required init?(coder: NSCoder) { nil }

    func wear(_ next: Look) {
        guard next != look else { return }
        look = next
        drawnSize = .zero
        setNeedsLayout()
        shine()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        shine()
        guard late, window != nil else { return }
        let come = CABasicAnimation(keyPath: "opacity")
        come.fromValue = 0
        come.toValue = 1
        come.beginTime = CACurrentMediaTime() + 0.15
        come.duration = 0.15
        come.fillMode = .backwards
        layer.add(come, forKey: "come")
    }

    override func traitCollectionDidChange(_ previous: UITraitCollection?) {
        super.traitCollectionDidChange(previous)
        drawnSize = .zero
        setNeedsLayout()
    }

    /// The light passes over the bars again and again. Without it they stand still, a little fainter.
    private func shine() {
        light.removeAnimation(forKey: "pass")
        let still = look?.still != false
        ink.mask = still ? nil : light
        ink.opacity = still ? 0.7 : 1
        guard !still, window != nil else { return }
        let pass = CABasicAnimation(keyPath: "locations")
        pass.fromValue = [-0.8, -0.4, 0]
        pass.toValue = [1, 1.4, 1.8]
        pass.duration = 1.5
        pass.repeatCount = .infinity
        light.add(pass, forKey: "pass")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let look, bounds.width > 40, bounds.size != drawnSize else { return }
        drawnSize = bounds.size
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        ink.frame = bounds
        light.frame = bounds
        let start: CGFloat = look.lightFromTheLeft ? 0 : 1
        light.startPoint = CGPoint(x: start, y: 0.4)
        light.endPoint = CGPoint(x: 1 - start, y: 0.6)

        if case .drawn(let drawing) = look.shape {
            let drawn = drawing.draw(bounds.size)
            cards.path = nil
            bars.path = drawn.bars
            tints.path = drawn.tints
        } else {
            let scale = min(Self.largest, UIFontMetrics(forTextStyle: .body).scaledValue(for: 100, compatibleWith: traitCollection) / 100)
            var pen = Pen(width: bounds.width, height: bounds.height, mirrored: look.mirrored, scale: scale,
                          bare: look.shape == .rows || look.shape == .ayahRows)
            pen.draw(look.shape)
            cards.path = pen.cards
            bars.path = pen.bars
            tints.path = pen.tints
        }
        let card = look.shape == .picture ? .tertiarySystemFill : look.card
        cards.fillColor = card.resolvedColor(with: traitCollection).cgColor
        // On black the same share of white reads fainter than it does of black on a light page.
        let isDark = traitCollection.userInterfaceStyle == .dark
        bars.fillColor = UIColor.label.resolvedColor(with: traitCollection).withAlphaComponent(isDark ? 0.26 : 0.18).cgColor
        tints.fillColor = look.tint.resolvedColor(with: traitCollection).withAlphaComponent(isDark ? 0.62 : 0.5).cgColor
    }

    /// Lays the outline out, top to bottom, until the screen is full.
    private struct Pen {
        let cards = CGMutablePath(), bars = CGMutablePath(), tints = CGMutablePath()
        private let bounds: CGSize, mirrored: Bool, scale: CGFloat
        /// The column the rows stand in: the list's own margins, and its reading width on a wide screen.
        private let left: CGFloat, width: CGFloat
        private var y: CGFloat = 0
        private var line = 0
        private var word = 0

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
                while y < bounds.height { header(); rows(line % 2 == 0 ? 4 : 6) }
            case .resource:
                y = 8
                hero()
                while y < bounds.height { header(); rows(line % 2 == 0 ? 4 : 6) }
            case .article:
                y = 8
                hero()
                while y < bounds.height { header(); prose(5) }
            case .ayahs:
                y = 8
                // Some ayahs are longer than others.
                var ayah = 0
                while y < bounds.height {
                    verse(arabic: [2, 3, 1, 4][ayah % 4], english: [3, 4, 2, 5][ayah % 4])
                    ayah += 1
                }
            case .hadiths:
                y = 8
                while y < bounds.height { verse(arabic: 4, english: 5) }
            case .rows:
                rows(max(1, Int((bounds.height / (SkeletonCanvas.rowHeight * scale)).rounded())), inset: 0)
            case .ayahRows:
                let height = SkeletonCanvas.ayahRowHeight * scale
                for index in 0..<max(1, Int((bounds.height / height).rounded())) {
                    let top = height * CGFloat(index)
                    add(tints, x: 0, y: top + 12 * scale, width: 44 * scale, height: 16 * scale, corner: 8 * scale)
                    arabic(1, x: 60 * scale, y: top + 4 * scale, width: width - 60 * scale, step: 38 * scale)
                    bar(x: 0, y: top + 52 * scale, width: width * (0.6 + share() / 2), height: 11 * scale)
                }
            case .picture:
                let height = min(bounds.height - 16, width * 0.9), step = min(44 * scale, height / 6)
                y = (bounds.height - height) / 2
                let top = card(height)
                add(tints, x: width / 2 - 44, y: top + step * 0.6, width: 88, height: step * 0.4, corner: step * 0.2)
                arabic(3, x: 24, y: top + step * 1.4, width: width - 48, step: step)
                for index in 0..<2 { bar(x: 24, y: top + step * (4.6 + 0.5 * CGFloat(index)), width: (width - 48) * (index == 0 ? 0.92 : 0.56), height: step * 0.24) }
            case .drawn:
                break
            }
        }

        /// Lines of Arabic, the last of them ending where it ends, at the ayah's mark. Both sides of a card have the
        /// same margin, so they stand in one place whichever way the app runs.
        private mutating func arabic(_ count: Int, x: CGFloat, y: CGFloat, width: CGFloat, step: CGFloat) {
            for index in 0..<count {
                let last = index == count - 1
                let room = last && count > 1 ? width * [0.58, 0.74, 0.44][(line + count) % 3] : width
                var parts: [SkeletonLine.Part] = [], filled: CGFloat = 0
                while filled < room * 0.92 {
                    let letters = [4, 2, 6, 3, 5, 7, 3, 4, 6, 2, 5][word % 11]
                    word += 1
                    parts.append(.word(CGFloat(letters)))
                    filled += (CGFloat(letters) * 0.2 + 0.24) * step
                }
                if last { parts.append(.mark) }
                let start = mirrored ? left + x : left + x + width - room
                SkeletonLine(parts: parts).draw(in: CGRect(x: start, y: y + step * CGFloat(index), width: room, height: step),
                                                words: bars, marks: tints)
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

        private mutating func verse(arabic lines: Int, english: Int) {
            let arabicStep = 44 * scale, englishStep = 23 * scale, lead = 28 * scale
            let top = card(16 + lead + 12 + arabicStep * CGFloat(lines) + 12 + englishStep * CGFloat(english) + 8)
            add(tints, x: 16, y: top + 16, width: 60 * scale, height: lead, corner: lead / 2)
            for button in 1...2 {
                add(bars, x: width - 16 - (lead + 6) * CGFloat(button) + 6, y: top + 16, width: lead, height: lead, corner: lead / 2)
            }
            var at = top + 16 + lead + 12
            arabic(lines, x: 16, y: at, width: width - 32, step: arabicStep)
            at += arabicStep * CGFloat(lines) + 12
            line += 1
            for index in 0..<english {
                bar(x: 16, y: at, width: (width - 32) * (index == english - 1 ? 0.5 : 0.96 - 0.05 * CGFloat(index % 2)), height: 11 * scale)
                at += englishStep
            }
        }
    }
}

/// A line of Arabic in outline: a bar for each word, from the right, as long as the word is, and a small ring where an
/// ayah ends. They fill the line, as the words of a mushaf do.
struct SkeletonLine {
    enum Part: Equatable {
        /// By its letters.
        case word(CGFloat)
        case mark
    }

    var parts: [Part]
    var leftToRight = false

    func draw(in line: CGRect, words: CGMutablePath, marks: CGMutablePath) {
        guard !parts.isEmpty, line.width > 1, line.height > 1 else { return }
        let height = line.height * 0.42
        // A line of many short words has smaller gaps, never words of no length.
        let gap = min(line.height * 0.2, line.width * 0.3 / CGFloat(parts.count))
        let discs = CGFloat(parts.filter { $0 == .mark }.count)
        let disc = min(line.height * 0.56, discs > 0 ? line.width * 0.3 / discs : .infinity)
        let letters = parts.reduce(0) { sum, part in if case .word(let letters) = part { return sum + letters + 1 } else { return sum } }
        let letter = (line.width - gap * CGFloat(parts.count - 1) - disc * discs) / max(letters, 1)
        var x: CGFloat = 0
        for part in parts {
            let width: CGFloat
            if case .word(let count) = part { width = (count + 1) * letter } else { width = disc }
            let tall = part == .mark ? disc : height
            let box = CGRect(x: leftToRight ? line.minX + x : line.maxX - x - width, y: line.midY - tall / 2, width: width, height: tall)
            if part == .mark {
                Self.ring(in: box, marks)
            } else {
                let corner = min(tall, width) / 2
                words.addRoundedRect(in: box, cornerWidth: corner, cornerHeight: corner)
            }
            x += width + gap
        }
    }

    /// Hollow, with a dot where the number stands. The hole turns the other way, so the one fill leaves it out.
    static func ring(in box: CGRect, _ path: CGMutablePath) {
        let center = CGPoint(x: box.midX, y: box.midY), radius = min(box.width, box.height) / 2
        func circle(_ share: CGFloat, turning turn: CGFloat = 1) {
            path.move(to: CGPoint(x: center.x + radius * share, y: center.y))
            path.addRelativeArc(center: center, radius: radius * share, startAngle: 0, delta: .pi * 2 * turn)
            path.closeSubpath()
        }
        circle(1)
        circle(0.8, turning: -1)
        circle(0.36)
    }
}
#endif

// MARK: - A page whose words are still being read

/// A section whose rows are on their way (a pack being parsed as its page opens, a search under way): their
/// outline, in the card they will stand in, instead of a spinner. The watch, which has no room for an outline,
/// keeps the symbol and its spinner.
struct LoadingRows: View {
    var spoken: LocalizedStringKey? = nil
    let symbol: String
    var count = 6
    /// Rows of Arabic over its translation.
    var ayahs = false

    #if os(iOS)
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1
    #endif

    var body: some View {
        #if os(iOS)
        SkeletonPage(shape: ayahs ? .ayahRows : .rows, late: true)
            .frame(height: (ayahs ? SkeletonCanvas.ayahRowHeight : SkeletonCanvas.rowHeight)
                * min(scale, SkeletonCanvas.largest) * CGFloat(count))
            .accessibilityElement()
            .accessibilityLabel(Text(spoken ?? "Loading…"))
        #else
        LoadingStateView(message: spoken.map { Text($0) }, symbol: symbol, size: .page)
        #endif
    }
}

/// `LoadingRows` for a whole page with no list of its own yet.
struct LoadingPage: View {
    var spoken: LocalizedStringKey? = nil
    let symbol: String
    /// Cards of rows, where the page will be a list of them. Cards of text otherwise.
    var list = false

    var body: some View {
        #if os(iOS)
        SkeletonPage(shape: list ? .list : .article, late: true)
            .ignoresSafeArea(edges: .bottom)
            .accentWashedBackground()
            .accessibilityElement()
            .accessibilityLabel(Text(spoken ?? "Loading…"))
        #else
        LoadingStateView(message: spoken.map { Text($0) }, symbol: symbol, size: .page)
        #endif
    }
}

#if os(iOS)
/// The outline of a picture that is being made to be shared.
struct LoadingPicture: View {
    var body: some View {
        SkeletonPage(shape: .picture, late: true)
            .frame(maxWidth: .infinity, minHeight: 200)
            .accessibilityElement()
            .accessibilityLabel("Loading…")
    }
}
#endif
