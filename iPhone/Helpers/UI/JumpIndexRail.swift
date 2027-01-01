#if os(iOS)
import SwiftUI

/// One stop on a `JumpIndexRail`: the short label the rail prints ("12"), and the title (with an
/// optional second line) the bubble beside the finger shows while scrubbing ("Juz 12", its name).
struct JumpIndexItem: Identifiable, Equatable {
    let id: Int
    let label: String
    let title: String
    var subtitle: String? = nil

    /// The stops for a numbered list (ayahs, hadiths, names, situations, chapters): its first number,
    /// every round step after it, and its last, the step the smallest of 5, 10, 20, 25, 50, 100 ...
    /// that keeps the rail to `maximumStops`, so the labels read as a ruler does (1, 10, 20 ... 280,
    /// 286), not as evenly spaced rows would (1, 11, 21 ...). `numbers` are the rows' numbers in list
    /// order, ascending; each stop's `id` is its row's index in them, for the caller to map back.
    static func numberedStops(_ numbers: [Int], maximumStops: Int = 30,
                              title: (Int) -> String, subtitle: (Int) -> String? = { _ in nil }) -> [JumpIndexItem] {
        guard let first = numbers.first, let last = numbers.last, last > first else { return [] }
        let span = last - first
        let step = [5, 10, 20, 25, 50, 100, 200, 250, 500, 1000, 2000, 2500, 5000]
            .first { span / $0 + 2 <= maximumStops } ?? 10000
        var indices = [0]
        var next = (first / step + 1) * step
        for (index, number) in numbers.enumerated() where number >= next {
            indices.append(index)
            next = (number / step + 1) * step
        }
        // The last row too, unless a round stop sits within half a step of it.
        if let stop = indices.last, stop != numbers.count - 1, last - numbers[stop] >= step / 2 {
            indices.append(numbers.count - 1)
        }
        return indices.map { index in
            JumpIndexItem(id: index, label: "\(numbers[index])".localizedDigits,
                          title: title(index), subtitle: subtitle(index))
        }
    }
}

/// The right-edge index of a long list, after UIKit's section index (Contacts' A to Z): tap a label
/// or drag along the rail to jump, with a bubble naming the stop under the finger.
///
/// Built by hand rather than with iOS 26's `sectionIndexLabel` (which the Quran tab's juz sort used
/// until 2026-10-27): that index exists on iOS 26 and later only, and it can point at `Section`s
/// only, while the Quran grid is one Section of chunk rows. This one hands its caller the stop and
/// lets it scroll to whatever row id it likes, on every iOS the app supports.
///
/// Lay it over the List with `.overlay(alignment: .trailing)`, the List itself first given
/// `jumpIndexRailRoom(items)` so its rows clear the labels: it takes the whole height to measure
/// itself but only its own column takes touches, so the list underneath scrolls as before. When the
/// height cannot fit every label (a phone in landscape), it prints every other one with a dot
/// between, as UIKit does; the finger still reaches every stop. While it shows, the list's own scroll
/// indicator is off, as under UIKit's index: it runs down the same strip of the edge.
private extension View {
    /// The default design for a condensed rail label, out of the app's rounded one (`appFontDesign`, iOS 16.1+).
    @ViewBuilder
    func railLabelDesign(condensed: Bool) -> some View {
        if condensed, #available(iOS 16.1, *) {
            fontDesign(.default)
        } else {
            self
        }
    }
}

struct JumpIndexRail: View {
    let items: [JumpIndexItem]
    let accent: Color
    /// The rail's VoiceOver name ("Juz index").
    let accessibilityName: String
    /// A new stop under the finger, or a VoiceOver swipe: jump there.
    let onSelect: (JumpIndexItem) -> Void
    /// The finger lifted on this stop (also sent after a VoiceOver swipe): the moment for a slower,
    /// corrective pass once the list has settled.
    var onSettle: (JumpIndexItem) -> Void = { _ in }

    /// The stop under the finger while it is down.
    @State private var activeIndex: Int?
    /// The finger's height on the rail, for the bubble.
    @State private var activeY: CGFloat = 0
    /// The last stop jumped to, so VoiceOver steps on from it.
    @State private var lastIndex: Int?

    private static let rowHeight: CGFloat = 15
    private static let minimumRowHeight: CGFloat = 11
    /// The touch target's least width: wider than the labels, reaching in toward the list.
    private static let minimumTouchWidth: CGFloat = 30
    private static let verticalMargin: CGFloat = 12

    var body: some View {
        GeometryReader { proxy in
            let height = max(0, proxy.size.height - Self.verticalMargin * 2)
            let slots = Self.slots(count: items.count, height: height)
            let row = slots.isEmpty ? Self.rowHeight : min(Self.rowHeight, height / CGFloat(slots.count))
            column(slots: slots, row: row, laneWidth: Self.laneWidth(for: items))
                // The face the lane is measured in, whatever design the list's subtree carries (a
                // reader's Arabic opts its rows out of the rounded design).
                .appFontDesign()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                .background {
                    ScrollIndicatorHider(listMinimumHeight: proxy.size.height / 2)
                        .frame(width: 1, height: 1)
                }
        }
    }

    // MARK: - Lane

    /// The labels' column. It was a fixed 18 pt and the labels shrank to fit it, so "100" to "286"
    /// ran out of the 16 pt gutter onto the cards and the Musnad's four-figure chapters printed "10…"
    /// (Abu, 2026-11-10: "Fix the right numbers theres overlap in the scrolling and whatnot"). Now it
    /// is as wide as the widest label at full size, and the rows make room for it (`listRoom`).
    ///
    /// The labels are the app's SF Rounded, 9.5 pt semibold (Abu, 2027-01-01: "Make sure rounded font used
    /// everywhere"), up to three figures. A Musnad chapter's "2440" in that face took 27 pt and pushed every
    /// card 19 pt in, a column of heavy four-figure numbers down the edge (Abu, 2026-12-08: "the numbers are
    /// toooooo big too wide"), so a list with one of those is in SF condensed: SF Rounded has no condensed cut,
    /// and `.width(.condensed)` under it is silently dropped (measured 2026-11-10).
    private static func isCondensed(_ items: [JumpIndexItem]) -> Bool { items.last.map { $0.label.count > 3 } ?? false || (items.first?.label.count ?? 0) > 3 }
    private static func labelFont(condensed: Bool) -> Font {
        condensed ? .system(size: 10, weight: .semibold, design: .default).width(.condensed).monospacedDigit()
            : .system(size: 9.5, weight: .semibold, design: .rounded).monospacedDigit()
    }

    /// `labelFont` as UIKit measures it.
    private static let roundedMeasure = measuringFont(.roundedSystemFont(ofSize: 9.5, weight: .semibold))
    private static let condensedMeasure = measuringFont(.systemFont(ofSize: 10, weight: .semibold, width: .condensed))
    private static func measuringFont(_ font: UIFont) -> UIFont {
        let figures = font.fontDescriptor.addingAttributes([.featureSettings: [[
            UIFontDescriptor.FeatureKey.type: kNumberSpacingType,
            UIFontDescriptor.FeatureKey.selector: kMonospacedNumbersSelector,
        ]]])
        return UIFont(descriptor: figures, size: font.pointSize)
    }

    /// Space each side of a label inside the column.
    private static let labelInset: CGFloat = 1
    /// The list's own trailing margin beside its cards on a phone, which the column sits in.
    private static let listGutter: CGFloat = 16
    /// What the column keeps clear of the cards.
    private static let cardGap: CGFloat = 2
    /// The column before iOS 17, where the rows cannot make room (`jumpIndexRailRoom`): the width it
    /// always had, the longer labels shrinking into it as they did.
    private static let fixedLaneWidth: CGFloat = 18

    /// Each label's width at full size, measured once (2026-12-26). The lane is asked for by the rail and
    /// by the rows' room on every pass of the screen that carries them, and each pass measured every
    /// label again: 2.2 ms for Al-Baqarah's 286 and 20 ms for a Musnad chapter's 2,440, against 0.01 and
    /// 0.08 ms looked up. The labels are short numbers and the font never changes, so it stays small.
    private static var labelWidths: [String: CGFloat] = [:]

    static func laneWidth(for items: [JumpIndexItem]) -> CGFloat {
        var widest: CGFloat = 0
        let condensed = isCondensed(items), font = condensed ? condensedMeasure : roundedMeasure
        for item in items {
            let key = condensed ? "c" + item.label : item.label
            if let known = labelWidths[key] {
                widest = max(widest, known)
                continue
            }
            let width = (item.label as NSString).size(withAttributes: [.font: font]).width
            if labelWidths.count >= 20_000 { labelWidths.removeAll(keepingCapacity: true) }
            labelWidths[key] = width
            widest = max(widest, width)
        }
        let fitted = ceil(widest) + labelInset * 2
        if #available(iOS 17.0, *) { return fitted }
        return min(fitted, fixedLaneWidth)
    }

    /// How far the list's rows move in so the column clears them: nothing for two figures (the juz
    /// rail), a few points for three or four (a long surah's ayahs, a Musnad chapter's hadiths).
    /// Nothing without stops.
    static func listRoom(for items: [JumpIndexItem]) -> CGFloat {
        guard !items.isEmpty else { return 0 }
        return max(0, laneWidth(for: items) + cardGap - listGutter)
    }

    // MARK: - Layout

    /// What each printed slot shows: a stop's label, or a dot standing for the stops between two
    /// labels when the height is short.
    private enum Slot {
        case label(Int)
        case dot
    }

    /// The slots that fit `height`: every stop when they all fit at the minimum row height, else an
    /// odd number of slots alternating label and dot, the first and the last stop always printed.
    private static func slots(count: Int, height: CGFloat) -> [Slot] {
        guard count > 0 else { return [] }
        let fitting = Int(max(0, height) / minimumRowHeight)
        if count <= fitting { return (0..<count).map { .label($0) } }
        var slotCount = max(3, fitting)
        if slotCount % 2 == 0 { slotCount -= 1 }
        return (0..<slotCount).map { slot in
            slot % 2 == 0 ? .label(itemIndex(atSlot: CGFloat(slot), slots: slotCount, count: count)) : .dot
        }
    }

    /// The stop at a (fractional) slot position: slot centres land on the stops they print, so a
    /// finger on a label picks that label even when dots stand between.
    private static func itemIndex(atSlot slot: CGFloat, slots: Int, count: Int) -> Int {
        guard slots > 1, count > 1 else { return 0 }
        let fraction = min(max(slot / CGFloat(slots - 1), 0), 1)
        return Int((fraction * CGFloat(count - 1)).rounded())
    }

    private func column(slots: [Slot], row: CGFloat, laneWidth: CGFloat) -> some View {
        let railHeight = row * CGFloat(slots.count)
        let touchWidth = max(Self.minimumTouchWidth, laneWidth + 12)
        let condensed = Self.isCondensed(items)
        return VStack(spacing: 0) {
            ForEach(Array(slots.enumerated()), id: \.offset) { _, slot in
                switch slot {
                case .label(let index):
                    Text(verbatim: items[index].label)
                        .font(Self.labelFont(condensed: condensed))
                        // Under the rounded design the condensed width would be dropped.
                        .railLabelDesign(condensed: condensed)
                        .lineLimit(1)
                        // Full size wherever the column is fitted to the labels; only the fixed
                        // column before iOS 17 shrinks them.
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(accent)
                        .frame(width: laneWidth, height: row)
                case .dot:
                    Circle()
                        .fill(accent.opacity(0.6))
                        .frame(width: 3.5, height: 3.5)
                        .frame(width: laneWidth, height: row)
                }
            }
        }
        .padding(.vertical, 6)
        .background {
            Capsule()
                .fill(accent.opacity(activeIndex == nil ? 0 : 0.14))
        }
        .frame(width: touchWidth, alignment: .trailing)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .local)
                .onChanged { value in
                    // The column is padded 6 pt top and bottom; slot 0's centre is half a row in.
                    let y = value.location.y - 6
                    activeY = min(max(value.location.y, 6), railHeight + 6)
                    let slot = y / max(row, 1) - 0.5
                    let index = Self.itemIndex(atSlot: slot, slots: slots.count, count: items.count)
                    guard items.indices.contains(index), index != activeIndex else { return }
                    activeIndex = index
                    lastIndex = index
                    onSelect(items[index])
                }
                .onEnded { _ in
                    if let index = activeIndex, items.indices.contains(index) {
                        onSettle(items[index])
                    }
                    activeIndex = nil
                }
        )
        .overlay(alignment: .trailing) {
            if let index = activeIndex, items.indices.contains(index) {
                bubble(items[index])
                    .fixedSize()
                    // Beside the rail (padding, so it flips with the layout direction), centred on
                    // the finger: the overlay centres it on the column, 6 pt padding included.
                    .padding(.trailing, touchWidth + 6)
                    .offset(y: activeY - (railHeight + 12) / 2)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.12), value: activeIndex == nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityName)
        .accessibilityValue(lastIndex.flatMap { items.indices.contains($0) ? items[$0].title : nil } ?? "")
        .accessibilityHint(Text("Swipe up or down to jump."))
        .accessibilityAdjustableAction { direction in
            guard !items.isEmpty else { return }
            // `lastIndex` outlives a change of `items`: the list reader swaps its surah in place, so a
            // stop from al-Baqarah's 30 can meet Al Imran's 21, and stepping down from it indexed past
            // the end. A stop the list no longer has counts as none.
            let current = lastIndex.flatMap { items.indices.contains($0) ? $0 : nil } ?? -1
            let next: Int
            switch direction {
            case .increment: next = min(items.count - 1, current + 1)
            case .decrement: next = max(0, current - 1)
            @unknown default: return
            }
            lastIndex = next
            onSelect(items[next])
            onSettle(items[next])
        }
    }

    private func bubble(_ item: JumpIndexItem) -> some View {
        VStack(spacing: 1) {
            Text(verbatim: item.title)
                .font(.headline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(accent)
            if let subtitle = item.subtitle {
                Text(verbatim: subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
        // A situation's or a chapter's name can be a sentence: it truncates rather than running the
        // bubble off the far edge.
        .frame(maxWidth: 240)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
    }
}

/// Turns off the vertical scroll indicator of the list a rail lies over, and back on when the rail
/// goes. Mid-scroll the indicator was drawn straight through the labels (measured 396 to 399 pt on
/// the 17 Pro, the labels 387 to 400). UIKit, not `.scrollIndicators(.hidden)`: that one is an
/// environment value, so it would reach every scroll view under the list as well, the sheets its
/// rows present among them. A 1 pt probe at the middle of the rail's area looks for the list among
/// the views beside it: the scroll view under that point at least half the rail's height (a row's
/// horizontal strip never is).
///
/// It looks until it finds the list, and again whenever the rail is laid out or its list scrolls: in
/// Choose Surah the sheet mounts the rail before the list has a size, and nothing redraws the rail
/// after that, so the one look it used to take found nothing and the indicator stayed (Abu,
/// 2026-12-21). SwiftUI may also turn the indicator back on when it updates its list.
private struct ScrollIndicatorHider: UIViewRepresentable {
    let listMinimumHeight: CGFloat

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.isUserInteractionEnabled = false
        view.listMinimumHeight = listMinimumHeight
        return view
    }

    func updateUIView(_ uiView: ProbeView, context: Context) {
        uiView.listMinimumHeight = listMinimumHeight
        uiView.attach()
    }

    static func dismantleUIView(_ uiView: ProbeView, coordinator: ()) {
        uiView.release()
    }

    final class ProbeView: UIView {
        var listMinimumHeight: CGFloat = 0
        private weak var list: UIScrollView?
        private var scrolling: NSKeyValueObservation?
        /// When to look again for a list that was not there yet, in seconds after the last look.
        private var looks: [TimeInterval] = []

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return release() }
            looks = [0, 0.1, 0.3, 0.6, 1.2]
            attach()
            lookAgain()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            attach()
        }

        /// The list can join the window, or take its size, some passes after the overlay does.
        private func lookAgain() {
            guard list == nil, !looks.isEmpty else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + looks.removeFirst()) { [weak self] in
                self?.attach()
                self?.lookAgain()
            }
        }

        func attach() {
            guard window != nil else { return }
            if list == nil, let found = OverlaidList.find(from: self, minimumHeight: listMinimumHeight) {
                list = found
                scrolling = found.observe(\.contentOffset) { [weak self] _, _ in self?.hide() }
            }
            hide()
        }

        private func hide() {
            if list?.showsVerticalScrollIndicator == true { list?.showsVerticalScrollIndicator = false }
        }

        func release() {
            scrolling?.invalidate()
            scrolling = nil
            looks = []
            list?.showsVerticalScrollIndicator = true
            list = nil
        }
    }
}

/// The list an overlay lies over, found from a probe view inside that overlay: the scroll view under
/// the probe's own point, among the views beside it, that is at least `minimumHeight` tall (a row's
/// horizontal strip never is). The nearest ancestors first, so the overlay's own list wins over any
/// further away. The rail's indicator switch and the progress bar both look this way.
private enum OverlaidList {
    static func find(from probe: UIView, minimumHeight: CGFloat) -> UIScrollView? {
        guard let window = probe.window else { return nil }
        let point = probe.convert(CGPoint(x: probe.bounds.midX, y: probe.bounds.midY), to: window)
        var branch: UIView = probe
        var ancestor = probe.superview
        var levels = 0
        while let container = ancestor, container !== window, levels < 8 {
            for view in container.subviews.reversed() where view !== branch {
                if let found = scrollView(in: view, under: point, window: window, minimumHeight: minimumHeight) { return found }
            }
            branch = container
            ancestor = container.superview
            levels += 1
        }
        return nil
    }

    private static func scrollView(in view: UIView, under point: CGPoint, window: UIWindow,
                                   minimumHeight: CGFloat) -> UIScrollView? {
        guard !view.isHidden, view.alpha > 0 else { return nil }
        if let scroll = view as? UIScrollView, !(scroll is UITextView) {
            let frame = scroll.convert(scroll.bounds, to: window)
            return frame.contains(point) && frame.height >= minimumHeight ? scroll : nil
        }
        for sub in view.subviews.reversed() {
            if let found = scrollView(in: sub, under: point, window: window, minimumHeight: minimumHeight) { return found }
        }
        return nil
    }
}

extension View {
    /// Moves a List's rows in from the trailing edge by what a rail with these stops needs beyond the
    /// list's own margin (`JumpIndexRail.listRoom`), so no label sits on a card. Safe-area padding,
    /// as the reading column's margins are (`ReadingColumnMargins`): the rows already honour it.
    /// iOS 17+; before it the rail keeps its fixed column.
    ///
    /// Apply it to the List ITSELF, before `applyConditionalListStyle`: the style's Now Playing bar
    /// is a bottom inset on the styled list, and padding laid around that squeezed the bar in from
    /// the same edge (measured 2026-11-10 on the Musnad's chapters, 19 pt). No stops is no room, so
    /// it stays on the List while a search hides the rail.
    ///
    /// No room either while the rail's switch is off (`JumpRailSwitch`).
    func jumpIndexRailRoom(_ items: [JumpIndexItem], following railSwitch: JumpRailSwitch = .lists) -> some View {
        modifier(JumpIndexRailRoom(items: items, railSwitch: railSwitch))
    }

    /// A `JumpIndexRail` down the trailing edge of a List that jumps by row id (the reader's ayahs, a
    /// chapter's hadiths, the 99 Names, Hisn al-Muslim's situations, a book's chapters; Abu,
    /// 2026-10-27, on the rail going to other screens: "could be fire"). A stop scrolls its row to the
    /// top at once, unanimated so a drag along the rail keeps up; when the finger lifts, the same row
    /// once more, after the rows a far jump passed over have measured themselves (a lazy List lands
    /// the first time on estimated heights). No `items` draws nothing, and neither does a rail
    /// switched off (`Settings.showJumpRail`, on by default). The List takes the same `items` in
    /// `jumpIndexRailRoom`, so its rows clear the labels.
    ///
    /// A list whose numbers are switched off says how far down it is with a bar under the navigation bar
    /// instead (`scrollProgressBar`), never both. `showsProgress` is false on the two readers, which draw
    /// that bar themselves (`WithoutJumpRail`).
    func jumpIndexRail<ID: Hashable>(_ items: [JumpIndexItem], accessibilityName: String,
                                     proxy: ScrollViewProxy, showsProgress: Bool = true, tint: Color? = nil,
                                     rowID: @escaping (JumpIndexItem) -> ID?) -> some View {
        modifier(JumpIndexRailOverlay(items: items, accessibilityName: accessibilityName, proxy: proxy,
                                      showsProgress: showsProgress, tint: tint, rowID: rowID))
    }

    /// How far down a long list is, as the 3 pt bar the surah reader and a hadith chapter carry
    /// under the navigation bar: the Quran tab, a book's chapters, the 99 Names and Hisn al-Muslim draw it
    /// here, wherever no numbers run down their right edge (Abu, 2027-01-01: "Don't put a top progress view
    /// unless there is no progress view scroller on the right". From 2026-11-15 the two came together).
    /// `shown` is the screen's own rule (a list being browsed, no search typed); the rail's switch
    /// (`railSwitch`) is watched here. An overlay, so the rows do not move for it.
    ///
    /// It fills by ROWS, not by points scrolled (`ListProgressProbe`): a lazy list only guesses the
    /// height of the rows it has not laid out, and guesses low for a grid's tiles, so the scrolled
    /// share of the content ran ahead of the truth (measured 2026-11-15 on the Quran grid: 36% shown
    /// at surah 17, where 23% of the list lay above).
    ///
    /// `railSwitch` nil is a page that has no rail: an article and a lesson, which show it always.
    func scrollProgressBar(_ shown: Bool, following railSwitch: JumpRailSwitch? = .lists) -> some View {
        modifier(ScrollProgressBarModifier(shown: shown, railSwitch: railSwitch))
    }
}

/// Which switch a rail, and the progress bar that stands in for it, answers to (Abu, 2026-11-30: "for
/// right hand rail maybe lets turn it off by default for everything except juz"). The Quran tab's
/// 1 to 30 has its own, on by default (`Settings.showJuzRail`); every other rail shares
/// `Settings.showJumpRail`, on by default too since 2026-12-14. Read inside the modifiers, which observe
/// `SystemSettings`, so a flip in Settings reaches a list that is already open.
enum JumpRailSwitch {
    case juz
    case lists

    func isOn(_ settings: SystemSettings) -> Bool {
        switch self {
        case .juz: return settings.showJuzRail
        case .lists: return settings.showJumpRail
        }
    }
}

/// How far down a list is, 0 to 1, or nil while it fits its screen. Held outside the screen's own
/// state, as the readers' visibility models are, so a scroll redraws the strip and nothing else.
/// Half-percent steps: a full pass down a list publishes at most 200 times, not once a frame.
final class ScrollProgressModel: ObservableObject {
    @Published private(set) var fraction: Double?

    func set(_ value: Double?) {
        let quantized = value.map { ($0 * 200).rounded() / 200 }
        if quantized != fraction { fraction = quantized }
    }
}

/// The bar itself, the one observer of `ScrollProgressModel`, with the probe that feeds it.
private struct ScrollProgressStrip: View {
    @ObservedObject var model: ScrollProgressModel
    let color: Color

    var body: some View {
        ZStack(alignment: .top) {
            GeometryReader { proxy in
                ListProgressProbe(model: model, listMinimumHeight: proxy.size.height / 2)
                    .frame(width: 1, height: 1)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            if let fraction = model.fraction {
                TrackedBar(fraction: CGFloat(fraction), height: 3, color: color)
            }
        }
        .allowsHitTesting(false)
    }
}

/// The air under a progress bar that heads a list (Abu, 2026-11-29: "Any time there is a progress
/// view at the top in a list or scroll view put some padding between the top and the stuff"). The
/// bar is drawn over the list's top edge, and a list that opens on a card (the 99 Names, a hadith
/// book) had the card's rim touching it; under a section header (the Quran tab, Hisn al-Muslim)
/// the header's own few points were all there was.
enum TopProgressBar {
    /// From the list's top edge to whatever the list starts with. The bar is the first 3 pt of it,
    /// and a card draws its rim 2 pt inside its row: a card's rim stands 7 pt under the bar.
    static let clearance: CGFloat = 8
}

/// `scrollProgressBar`. The model is plain `@State`, a reference nobody here observes: the list this
/// wraps is never asked to redraw by its own scrolling.
private struct ScrollProgressBarModifier: ViewModifier {
    let shown: Bool
    let railSwitch: JumpRailSwitch?
    @State private var model = ScrollProgressModel()
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    func body(content: Content) -> some View {
        let barOn = shown && railSwitch?.isOn(systemSettings) != true
        content
            .modifier(TopProgressBarClearance(isOn: barOn))
            .overlay(alignment: .top) {
                if barOn {
                    ScrollProgressStrip(model: model, color: appearanceSettings.accentColor.color)
                }
            }
    }
}

/// A reader's own progress bar, only while its list has no numbers down the right edge: too few rows for them, or the
/// switch for them off.
struct WithoutJumpRail<Bar: View>: View {
    let items: [JumpIndexItem]
    var railSwitch: JumpRailSwitch = .lists
    @ViewBuilder let bar: () -> Bar
    @ObservedObject private var systemSettings = SystemSettings.shared

    var body: some View {
        if items.isEmpty || !railSwitch.isOn(systemSettings) { bar() }
    }
}

/// `TopProgressBar.clearance` at the head of the list's content, while the bar is on. A margin of the
/// CONTENT, so it scrolls away with the first row and the rows still pass under the bar; nothing
/// (no change to the list's own margin) while the bar is off. iOS 17+, as the rail's room is.
private struct TopProgressBarClearance: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.contentMargins(.top, isOn ? TopProgressBar.clearance : nil, for: .scrollContent)
        } else {
            content
        }
    }
}

extension View {
    /// Before iOS 18 a list reports no scroll phase (`trackUserScrollTouch`): this hands over the list itself, to
    /// be asked.
    @ViewBuilder
    func handsOverListBeforeScrollPhases(_ found: @escaping (UIScrollView) -> Void) -> some View {
        if #available(iOS 18.0, *) { self } else { overlay(ListFinder(found: found).allowsHitTesting(false)) }
    }
}

/// Not private: iOS 18 and later never use it, so a unit test is the only thing that runs it on a new simulator.
struct ListFinder: UIViewRepresentable {
    let found: (UIScrollView) -> Void

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.isUserInteractionEnabled = false
        view.found = found
        return view
    }

    func updateUIView(_ uiView: ProbeView, context: Context) { uiView.look() }

    final class ProbeView: UIView {
        var found: ((UIScrollView) -> Void)?
        private weak var list: UIScrollView?
        /// When to look again for a list that was not there yet, as `ScrollIndicatorHider` does.
        private var looks: [TimeInterval] = []

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return }
            looks = [0, 0.1, 0.3, 0.6, 1.2]
            lookAgain()
        }

        private func lookAgain() {
            look()
            guard list == nil, !looks.isEmpty else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + looks.removeFirst()) { [weak self] in self?.lookAgain() }
        }

        func look() {
            guard list == nil, let scroll = OverlaidList.find(from: self, minimumHeight: 200) else { return }
            list = scroll
            found?(scroll)
        }
    }
}

/// Reads how far down its list is and hands it to the model: a 1 pt view in the bar's overlay that
/// finds the list beside it (`OverlaidList`) and watches its offset and its content size.
///
/// The measure is rows. With `above` the rows over the top edge of the visible area and `below` the
/// rows under its bottom edge, each counted with the visible part of the row that edge cuts, the
/// bar shows above / (above + below): 0 at the top, 1 at the very end, rising all the way, and the
/// same whether or not the rows further down have been measured yet. A scroll view that is not a
/// List's collection view falls back to the share of its content scrolled.
private struct ListProgressProbe: UIViewRepresentable {
    let model: ScrollProgressModel
    let listMinimumHeight: CGFloat

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.isUserInteractionEnabled = false
        view.model = model
        view.listMinimumHeight = listMinimumHeight
        return view
    }

    func updateUIView(_ uiView: ProbeView, context: Context) {
        uiView.model = model
        uiView.listMinimumHeight = listMinimumHeight
        uiView.attach()
    }

    static func dismantleUIView(_ uiView: ProbeView, coordinator: ()) {
        uiView.release()
    }

    final class ProbeView: UIView {
        weak var model: ScrollProgressModel?
        var listMinimumHeight: CGFloat = 0
        private weak var list: UIScrollView?
        private var observations: [NSKeyValueObservation] = []
        private var measuring = false
        private var measureWaits = false

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return release() }
            attach()
            // The list can join the window a pass after the overlay does.
            DispatchQueue.main.async { [weak self] in self?.attach() }
        }

        func attach() {
            guard window != nil else { return }
            if list == nil, let found = OverlaidList.find(from: self, minimumHeight: listMinimumHeight) {
                list = found
                observations = [
                    found.observe(\.contentOffset) { [weak self] _, _ in self?.moved() },
                    found.observe(\.contentSize) { [weak self] _, _ in self?.moved() },
                ]
            }
            // After this pass, never inside it: `attach` is also called while SwiftUI updates the
            // strip, and the model must not publish from within that update.
            measureSoon()
        }

        /// The list moved or changed its height. Under a finger, and in the glide after it, that is read at
        /// once, so the bar keeps up. Everything else can happen INSIDE a SwiftUI update (a changed search
        /// takes its list to the top, `SearchedList`; a sort swaps the rows), where the model must not
        /// publish: read when that update is done, once however often it moved. What the measuring itself
        /// moves (it can lay out a cell) is already in what it read.
        private func moved() {
            guard let list, !measuring else { return }
            if list.isTracking || list.isDragging || list.isDecelerating { measure() } else { measureSoon() }
        }

        private func measureSoon() {
            guard !measureWaits else { return }
            measureWaits = true
            DispatchQueue.main.async { [weak self] in
                self?.measureWaits = false
                self?.measure()
            }
        }

        func release() {
            observations.forEach { $0.invalidate() }
            observations = []
            list = nil
        }

        private func measure() {
            guard let list, !measuring else { return }
            measuring = true
            let fraction = Self.fraction(of: list)
            measuring = false
            model?.set(fraction)
        }

        static func fraction(of list: UIScrollView) -> Double? {
            let top = list.contentOffset.y + list.adjustedContentInset.top
            let bottom = list.contentOffset.y + list.bounds.height - list.adjustedContentInset.bottom
            guard bottom > top else { return nil }
            guard let collection = list as? UICollectionView else {
                let span = list.contentSize.height - (bottom - top)
                return span > 1 ? Double(min(max(top / span, 0), 1)) : nil
            }

            var starts: [Int] = []
            var total = 0
            for section in 0..<collection.numberOfSections {
                starts.append(total)
                total += collection.numberOfItems(inSection: section)
            }
            guard total > 0 else { return nil }
            // The rows the visible area touches, bars aside: the list also keeps the rows under the
            // navigation bar and the tab bar.
            var first: (index: Int, frame: CGRect)?
            var last: (index: Int, frame: CGRect)?
            for path in collection.indexPathsForVisibleItems where starts.indices.contains(path.section) {
                guard let frame = collection.layoutAttributesForItem(at: path)?.frame,
                      frame.maxY > top, frame.minY < bottom, frame.height > 0 else { continue }
                let index = starts[path.section] + path.item
                if first == nil || index < first!.index { first = (index, frame) }
                if last == nil || index > last!.index { last = (index, frame) }
            }
            guard let first, let last else { return nil }
            let above = Double(first.index) + Double(min(max((top - first.frame.minY) / first.frame.height, 0), 1))
            let below = Double(total - 1 - last.index) + Double(min(max((last.frame.maxY - bottom) / last.frame.height, 0), 1))
            // Nothing above and nothing below: the list fits its screen.
            guard above + below > 0.01 else { return nil }
            return above / (above + below)
        }
    }
}

/// `jumpIndexRailRoom`: it watches the rail's switch itself, so a screen that carries a rail needs
/// no observation of its own for it and gives the room back the moment the switch goes off.
private struct JumpIndexRailRoom: ViewModifier {
    let items: [JumpIndexItem]
    let railSwitch: JumpRailSwitch
    @ObservedObject private var systemSettings = SystemSettings.shared

    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.safeAreaPadding(.trailing, JumpIndexRail.listRoom(for: railSwitch.isOn(systemSettings) ? items : []))
        } else {
            content
        }
    }
}

/// `jumpIndexRail`: the rail itself, under the same switch (`JumpRailSwitch.lists`: the Quran tab's
/// juz rail is built by hand in `QuranView`).
private struct JumpIndexRailOverlay<ID: Hashable>: ViewModifier {
    let items: [JumpIndexItem]
    let accessibilityName: String
    let proxy: ScrollViewProxy
    let showsProgress: Bool
    /// The numbers' color where it is not the accent.
    let tint: Color?
    let rowID: (JumpIndexItem) -> ID?
    @ObservedObject private var systemSettings = SystemSettings.shared
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared

    func body(content: Content) -> some View {
        if showsProgress {
            rail(content).scrollProgressBar(!items.isEmpty)
        } else {
            rail(content)
        }
    }

    private func rail(_ content: Content) -> some View {
        content.overlay(alignment: .trailing) {
            if JumpRailSwitch.lists.isOn(systemSettings), !items.isEmpty {
                JumpIndexRail(
                    items: items,
                    accent: tint ?? appearanceSettings.accentColor.color,
                    accessibilityName: accessibilityName,
                    onSelect: { item in
                        Settings.shared.hapticSelection()
                        if let id = rowID(item) { proxy.scrollTo(id, anchor: .top) }
                    },
                    onSettle: { item in
                        guard let id = rowID(item) else { return }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { proxy.scrollTo(id, anchor: .top) }
                    }
                )
            }
        }
    }
}

// MARK: - Floating juz

/// The juz a row of the Quran tab's list belongs to, as the floating juz pill names it: "Juz 30 ·
/// An-Naba". A surah that runs through several juz names them all ("Juz 1–3 · Al-Baqarah"); a row of
/// the Juz sort, a page or an ayah names the one it sits in.
struct FloatingJuzMark: Equatable {
    let firstJuz: Int
    let lastJuz: Int
    let surahName: String

    init(juz: Int, through lastJuz: Int? = nil, surahName: String) {
        self.firstJuz = juz
        self.lastJuz = max(lastJuz ?? juz, juz)
        self.surahName = surahName
    }

    var juzTitle: String {
        firstJuz == lastJuz
            ? String(localized: "Juz \(firstJuz)")
            : String(localized: "Juz \(firstJuz)–\(lastJuz)")
    }
}

extension View {
    /// Tags a row (or a grid tile) of the Quran tab's list with its juz, for the floating juz pill.
    /// A zero-size UIKit view behind the row: the pill's probe finds the one under the pill among
    /// the list's cells, which no SwiftUI preference can do from inside a List row.
    func floatingJuzMark(_ mark: FloatingJuzMark?) -> some View {
        background(FloatingJuzMarker(mark: mark))
    }

    /// The floating juz pill (Abu, 2026-12-10, from Tilawa's surah list: "the juz being at the top of
    /// surahs no matter what not as a section header but as like a floating thing"): a glass capsule
    /// at the top of the list naming the juz of the row under it, in every sort. It shows once the
    /// first marked row reaches it (the summary and bookmarks above the surahs carry no mark) and
    /// goes while `shown` is false (a search typed). It ignores touches, so the row under it stays
    /// tappable.
    func floatingJuzPill(_ shown: Bool) -> some View {
        modifier(FloatingJuzPillModifier(shown: shown))
    }
}

private struct FloatingJuzMarker: UIViewRepresentable {
    let mark: FloatingJuzMark?

    func makeUIView(context: Context) -> MarkerView {
        let view = MarkerView()
        view.isUserInteractionEnabled = false
        view.mark = mark
        return view
    }

    func updateUIView(_ uiView: MarkerView, context: Context) {
        uiView.mark = mark
    }

    final class MarkerView: UIView {
        var mark: FloatingJuzMark?
    }
}

/// The mark the pill shows (nil = no pill). Plain state of the modifier, observed only by the overlay,
/// so a scroll redraws the pill and nothing else; it publishes only when the mark CHANGES (a juz or a
/// surah boundary passing the pill), never per frame.
final class FloatingJuzModel: ObservableObject {
    @Published private(set) var mark: FloatingJuzMark?

    func set(_ value: FloatingJuzMark?) {
        if value != mark { mark = value }
    }
}

private struct FloatingJuzPillModifier: ViewModifier {
    let shown: Bool
    @State private var model = FloatingJuzModel()

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if shown {
                FloatingJuzOverlay(model: model)
            }
        }
    }
}

private struct FloatingJuzOverlay: View {
    @ObservedObject var model: FloatingJuzModel
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @Environment(\.appearance) private var appearance

    /// From the list's top edge to the pill: under the progress bar and its clearance.
    private static let topInset: CGFloat = TopProgressBar.clearance + 4
    /// The pill's height at the default text size, near enough for the probe's band.
    private static let pillHeight: CGFloat = 30

    var body: some View {
        ZStack(alignment: .top) {
            GeometryReader { proxy in
                FloatingJuzProbe(model: model, listMinimumHeight: proxy.size.height / 2,
                                 band: Self.topInset...(Self.topInset + Self.pillHeight))
                    .frame(width: 1, height: 1)
                    .frame(maxWidth: .infinity, alignment: .center)
            }

            if let mark = model.mark {
                pill(mark)
                    .padding(.top, Self.topInset)
                    .transition(.opacity)
            }
        }
        .animation(appearance.reduceAnimations ? nil : .easeOut(duration: 0.2), value: model.mark == nil)
        .allowsHitTesting(false)
    }

    private func pill(_ mark: FloatingJuzMark) -> some View {
        HStack(spacing: 6) {
            Text(mark.juzTitle.localizedDigits)
                .font(.subheadline.weight(.bold))
                .foregroundColor(appearanceSettings.accentColor.color)

            Text(verbatim: "·")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.secondary)

            Text(mark.surahName)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.primary)
        }
        .lineLimit(1)
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        // It floats over the list: glass, as the bars are (`contentSurface` is for what scrolls).
        .conditionalGlassEffect(interactive: false)
        .accessibilityElement(children: .combine)
    }
}

/// Finds the row under the pill: a 1 pt view at the top of the overlay that finds the list beside it
/// (`OverlaidList`, as the progress bar does), watches its offset and its content size, and reads the
/// `FloatingJuzMarker` of the cell at the pill's line. In a grid row several tiles carry marks: the
/// one the line crosses wins, the leading one of a pair; in the gap between two rows of tiles, the
/// next one down. A line between rows reads the next row down; a line over a row with no mark (the
/// summary, a bookmark) reads nothing, and the pill goes.
///
/// It also goes while a section header passes under it: the Juz sorts head every juz with its own
/// "JUZ n" header, and the pill sat right on it after a jump from the rail (2026-12-10, on the 17 Pro).
/// The header says it there; the pill comes back once the header has scrolled up past it.
private struct FloatingJuzProbe: UIViewRepresentable {
    let model: FloatingJuzModel
    let listMinimumHeight: CGFloat
    /// The pill's top and bottom, from the top of the overlay. The rows are read at its middle.
    let band: ClosedRange<CGFloat>

    func makeUIView(context: Context) -> ProbeView {
        let view = ProbeView()
        view.isUserInteractionEnabled = false
        view.model = model
        view.listMinimumHeight = listMinimumHeight
        view.band = band
        return view
    }

    func updateUIView(_ uiView: ProbeView, context: Context) {
        uiView.model = model
        uiView.listMinimumHeight = listMinimumHeight
        uiView.band = band
        uiView.attach()
    }

    static func dismantleUIView(_ uiView: ProbeView, coordinator: ()) {
        uiView.release()
    }

    final class ProbeView: UIView {
        weak var model: FloatingJuzModel?
        var listMinimumHeight: CGFloat = 0
        var band: ClosedRange<CGFloat> = 0...0
        private weak var list: UIScrollView?
        private var observations: [NSKeyValueObservation] = []
        private var measuring = false
        private var measureWaits = false

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil else { return release() }
            attach()
            // The list can join the window a pass after the overlay does.
            DispatchQueue.main.async { [weak self] in self?.attach() }
        }

        func attach() {
            guard window != nil else { return }
            if list == nil, let found = OverlaidList.find(from: self, minimumHeight: listMinimumHeight) {
                list = found
                observations = [
                    found.observe(\.contentOffset) { [weak self] _, _ in self?.moved() },
                    found.observe(\.contentSize) { [weak self] _, _ in self?.moved() },
                ]
            }
            // After this pass, never inside it: `attach` also runs while SwiftUI updates the overlay,
            // and the model must not publish from within that update.
            measureSoon()
        }

        /// The list moved or changed its height. Under a finger, and in the glide after it, that is read at
        /// once, so the pill keeps up. Everything else can happen INSIDE a SwiftUI update (a changed search
        /// takes its list to the top, `SearchedList`; a sort swaps the rows), where the model must not
        /// publish: read when that update is done, once however often it moved. What the measuring itself
        /// moves (it can lay out a cell) is already in what it read.
        private func moved() {
            guard let list, !measuring else { return }
            if list.isTracking || list.isDragging || list.isDecelerating { measure() } else { measureSoon() }
        }

        private func measureSoon() {
            guard !measureWaits else { return }
            measureWaits = true
            DispatchQueue.main.async { [weak self] in
                self?.measureWaits = false
                self?.measure()
            }
        }

        func release() {
            observations.forEach { $0.invalidate() }
            observations = []
            list = nil
        }

        private func measure() {
            guard let collection = list as? UICollectionView, window != nil, !measuring else { return }
            measuring = true
            defer { measuring = false }
            let top = convert(CGPoint(x: bounds.midX, y: band.lowerBound), to: collection).y
            let bottom = convert(CGPoint(x: bounds.midX, y: band.upperBound), to: collection).y
            let headerUnder = collection.visibleSupplementaryViews(ofKind: UICollectionView.elementKindSectionHeader)
                .contains { header in
                    let frame = header.frame
                    return !header.isHidden && frame.height > 1 && frame.maxY > top && frame.minY < bottom
                }
            model?.set(headerUnder ? nil : Self.mark(in: collection, at: (top + bottom) / 2))
        }

        static func mark(in collection: UICollectionView, at y: CGFloat) -> FloatingJuzMark? {
            var crossed: UICollectionViewCell?
            var below: UICollectionViewCell?
            for cell in collection.visibleCells where !cell.isHidden {
                let frame = cell.frame
                if frame.minY <= y, y < frame.maxY {
                    crossed = cell
                    break
                }
                if frame.minY > y, below.map({ frame.minY < $0.frame.minY }) ?? true {
                    below = cell
                }
            }
            guard let cell = crossed ?? below else { return nil }

            var markers: [(view: FloatingJuzMarker.MarkerView, frame: CGRect)] = []
            collect(in: cell.contentView, into: &markers, depth: 0)
            let marked = markers.compactMap { entry -> (mark: FloatingJuzMark, frame: CGRect)? in
                guard let mark = entry.view.mark else { return nil }
                return (mark, entry.view.convert(entry.view.bounds, to: collection))
            }
            guard !marked.isEmpty else { return nil }
            let leadingFirst: ((mark: FloatingJuzMark, frame: CGRect), (mark: FloatingJuzMark, frame: CGRect)) -> Bool = {
                collection.effectiveUserInterfaceLayoutDirection == .rightToLeft
                    ? $0.frame.maxX > $1.frame.maxX : $0.frame.minX < $1.frame.minX
            }
            if let hit = marked.filter({ $0.frame.minY <= y && y < $0.frame.maxY }).sorted(by: leadingFirst).first {
                return hit.mark
            }
            let next = marked.filter { $0.frame.minY > y }
            if let nearest = next.map(\.frame.minY).min() {
                return next.filter { $0.frame.minY == nearest }.sorted(by: leadingFirst).first?.mark
            }
            // Under the last row of tiles in this cell: the last ones above the line.
            let farthest = marked.map(\.frame.minY).max()
            return marked.filter { $0.frame.minY == farthest }.sorted(by: leadingFirst).first?.mark
        }

        /// Every marker in a cell, depth first. Bounded: SwiftUI draws a row in a handful of views, and
        /// the markers sit near the top of them.
        private static func collect(in view: UIView, into markers: inout [(view: FloatingJuzMarker.MarkerView, frame: CGRect)],
                                    depth: Int) {
            if let marker = view as? FloatingJuzMarker.MarkerView {
                markers.append((marker, marker.frame))
                return
            }
            guard depth < 16 else { return }
            for sub in view.subviews where !sub.isHidden {
                collect(in: sub, into: &markers, depth: depth + 1)
            }
        }
    }
}
#endif
