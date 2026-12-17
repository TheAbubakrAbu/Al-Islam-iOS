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
