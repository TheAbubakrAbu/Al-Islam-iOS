import SwiftUI

// A List row that opens where it stands (Abu, 2026-12-25: "when I expand it by adding something like opening
// actual pronounciation it makes everything jump. How to prevent that other than adding a new list item").
//
// What the jump was, filmed a frame at a time on the reader's Actual Pronunciation box (2026-12-26): a List
// gives a row its new height in ONE frame, however the state was flipped, while `withAnimation` goes on moving
// what is inside the row for a third of a second. For that third the row is drawn in the middle of a cell that
// is already full height, so every line of it drops and climbs back, and whatever SwiftUI does not animate
// (the Arabic, drawn by UIKit) is already where it will end up, on top of the rest. Holding the row to the top
// of its cell did not stop it; turning the animation off only trades the drift for a snap.
//
// So the height itself is what animates. The part that opens is laid out whole and shown from its top, a
// little more each frame, and the row asks the List for that much: nothing above the part moves, and
// everything under it, in the row and in the list, moves with it.
//
//     GrowsInPlace(isOpen: isOpen) { TheHiddenPart() }      // in place of `if isOpen { TheHiddenPart() }`
//     RowGrowth.toggle { isOpen.toggle() }                  // in place of `withAnimation { isOpen.toggle() }`
//
// In a stack with spacing, the part goes under the view above it, or the stack leaves a gap where a shut part stands:
//
//     title.opensBelow(isOpen, spacing: 8) { TheHiddenPart() }
//     answers.opensBelow(chosen, spacing: 8) { TheAnswer($0) }   // a part that needs what was chosen
//     row.opensBeside(isSelected, spacing: 12) { PlayButton() }  // a control that comes in at the row's start
//
// Every row in the app that opens where it stands uses these since 2026-12-29 (Abu: "when I open anything and it
// expands within a list row it does a weird animation"). Rows that ADD rows of their own (Show All 25 Prophets) are
// the List's to animate and never had the jump.
//
// The price is one layout of the LIST per frame, and a list with a Section for every row pays for each of
// them: measured in a debug build on a simulator, on a Mac busy with other builds, about 12 ms of main thread
// a frame in al-Qalam (52 rows, about 50 frames a second) and about 70 ms in al-Baqarah (286 rows, about 14).
// It is a third of a second either way, and it is never the float. Two rules follow:
// - The state that flips must be ONE row's. A state every row reads, such as a setting, redraws them all
//   before the first frame (290 ms in al-Baqarah): flip a `@State` of the row at the tap and save the setting
//   when the part has stopped, as the reader's box does (`AyahRow.toggleMuqattaatHelper`).
// - Not measured on a phone or in a Release build. If a very long list stutters there, that list can flip
//   its state with no animation instead: one frame, one layout, and still nothing floats.

/// How a List row's hidden part opens and closes.
enum RowGrowth {
    /// How long the part takes to open or close.
    static let duration: Double = 0.3

    /// Flip a row's open state so that its `GrowsInPlace` part unrolls. With Reduce Motion on, the part
    /// is simply there: one frame, and nothing floats.
    static func toggle(_ change: () -> Void) {
        #if os(iOS)
        if UIAccessibility.isReduceMotionEnabled {
            change()
            return
        }
        #endif
        withAnimation(.easeInOut(duration: duration), change)
    }
}

/// The part of a List row that opens and closes in place.
struct GrowsInPlace<Content: View>: View {
    let isOpen: Bool
    /// The part stands beside the rest of its row, so its width opens too.
    var beside = false
    @ViewBuilder let content: () -> Content

    /// The part stays built while it closes and is dropped once it is shut, so a shut part costs its row
    /// nothing.
    @State private var staysBuilt: Bool
    @State private var changes = 0

    init(isOpen: Bool, beside: Bool = false, @ViewBuilder content: @escaping () -> Content) {
        self.isOpen = isOpen
        self.beside = beside
        self.content = content
        _staysBuilt = State(initialValue: isOpen)
    }

    var body: some View {
        RevealHeight(fraction: isOpen ? 1 : 0, beside: beside) {
            if isOpen || staysBuilt { content() }
        }
        .clipShape(RevealClip(beside: beside))
        // Cut from sight is not cut from touch or from VoiceOver: a closing part takes neither.
        .allowsHitTesting(isOpen)
        .accessibilityHidden(!isOpen)
        .onChange(of: isOpen) { open in
            changes += 1
            guard !open else {
                staysBuilt = true
                return
            }
            // `changes` is read where it is kept, so a part opened again on the way is left alone.
            let mine = changes
            DispatchQueue.main.asyncAfter(deadline: .now() + RowGrowth.duration + 0.1) {
                if changes == mine { staysBuilt = false }
            }
        }
    }
}

/// What of an opening part is in sight. A part that opens downwards is cut at its foot only: its width is asked for the
/// moment it is built, and cut at the sides too it slid open from the left as well (filmed 2026-12-29).
private struct RevealClip: Shape {
    let beside: Bool

    func path(in rect: CGRect) -> Path {
        Path(beside ? rect : rect.insetBy(dx: -2000, dy: 0))
    }
}

/// Shows the top `fraction` of its one child: 0 is shut, 1 is all of it. The fraction animates, so the height
/// the row asks for changes a frame at a time and the List follows it.
struct RevealHeight: Layout {
    var fraction: CGFloat
    var beside = false

    var animatableData: CGFloat {
        get { fraction }
        set { fraction = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let child = subviews.first else { return .zero }
        let full = child.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: beside ? max(0, full.width * fraction) : full.width, height: max(0, full.height * fraction))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let child = subviews.first else { return }
        if beside {
            child.place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: .unspecified)
        } else {
            child.place(at: bounds.origin, anchor: .topLeading,
                        proposal: ProposedViewSize(width: bounds.width, height: nil))
        }
    }
}

extension View {
    /// `part` opens under this view, `spacing` below it.
    func opensBelow<Part: View>(_ isOpen: Bool, spacing: CGFloat, alignment: HorizontalAlignment = .leading,
                                @ViewBuilder part: @escaping () -> Part) -> some View {
        VStack(alignment: alignment, spacing: 0) {
            self
            GrowsInPlace(isOpen: isOpen) {
                VStack(alignment: alignment, spacing: spacing) { part() }.padding(.top, spacing)
            }
        }
    }

    /// The same for a part drawn from what was chosen, which it keeps showing while it closes.
    func opensBelow<Item: Equatable, Part: View>(_ item: Item?, spacing: CGFloat, alignment: HorizontalAlignment = .leading,
                                                 @ViewBuilder part: @escaping (Item) -> Part) -> some View {
        modifier(OpensBelowForItem(item: item, spacing: spacing, alignment: alignment, part: part))
    }

    /// `part` comes in at the start of this row, `spacing` before it.
    func opensBeside<Part: View>(_ isOpen: Bool, spacing: CGFloat, @ViewBuilder part: @escaping () -> Part) -> some View {
        HStack(alignment: .center, spacing: 0) {
            GrowsInPlace(isOpen: isOpen, beside: true) { part().padding(.trailing, spacing) }
            self
        }
    }
}

/// A line that opens what is under it: the words, and the chevron every row that opens in place wears. In place
/// of the system's `DisclosureGroup`, whose arrow points sideways and whose part jumps in a List row.
struct FoldOut<Label: View, Part: View>: View {
    @State private var isOpen = false
    var spacing: CGFloat = 10
    @ViewBuilder let part: () -> Part
    @ViewBuilder let label: () -> Label

    var body: some View {
        Button {
            Settings.shared.hapticFeedback()
            RowGrowth.toggle { isOpen.toggle() }
        } label: {
            HStack(spacing: 8) {
                label()
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.down")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOpen ? .isSelected : [])
        .opensBelow(isOpen, spacing: spacing, part: part)
    }
}

private struct OpensBelowForItem<Item: Equatable, Part: View>: ViewModifier {
    let item: Item?
    let spacing: CGFloat
    let alignment: HorizontalAlignment
    let part: (Item) -> Part

    @State private var last: Item?

    func body(content: Content) -> some View {
        content
            .opensBelow(item != nil, spacing: spacing, alignment: alignment) {
                if let shown = item ?? last { part(shown) }
            }
            .onChange(of: item) { if let new = $0 { last = new } }
            .onAppear { if let item { last = item } }
    }
}

#if DEBUG && os(iOS)
/// What a stretch of time costs the main thread, written to the app's tmp/rowgrowth.txt: its CPU time (which
/// a busy Mac does not stretch the way it stretches the clock), the frames drawn, and the longest wait
/// between two. `-muqattaatToggleAfter <seconds>` runs it on the reader's box.
final class RowGrowthMeter: NSObject {
    static let shared = RowGrowthMeter()
    private var last: CFTimeInterval = 0
    private var frames = 0
    private var worst: CFTimeInterval = 0

    private static func mainThreadCPU() -> Double {
        var time = timespec()
        clock_gettime(CLOCK_THREAD_CPUTIME_ID, &time)
        return Double(time.tv_sec) + Double(time.tv_nsec) / 1e9
    }

    func measure(_ label: String, for seconds: Double, _ change: () -> Void = {}) {
        let cpu = Self.mainThreadCPU(), wall = CACurrentMediaTime()
        frames = 0
        worst = 0
        last = 0
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        change()
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [self] in
            link.invalidate()
            let line = String(format: "%@ cpu=%.1fms wall=%.0fms frames=%d worstGap=%.1fms\n",
                              label, (Self.mainThreadCPU() - cpu) * 1000,
                              (CACurrentMediaTime() - wall) * 1000, frames, worst * 1000)
            let file = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("rowgrowth.txt")
            let old = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
            try? (old + line).write(to: file, atomically: true, encoding: .utf8)
        }
    }

    @objc private func tick(_ link: CADisplayLink) {
        if last > 0 { worst = max(worst, link.timestamp - last) }
        last = link.timestamp
        frames += 1
    }
}
#endif
