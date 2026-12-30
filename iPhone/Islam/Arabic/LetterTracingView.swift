// Trace the Letters: the page (2026-12-24). The strokes, the judge and the progress are LetterTracing.swift.
#if os(iOS)
import SwiftUI
import UIKit

/// One letter to write with a finger, in each of its shapes. The letter it shows is STATE, as on the letter's
/// own page (`ArabicLetterView`), so the bar's arrows step through the alphabet in place.
struct LetterTracingView: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var typeSize
    @ObservedObject private var progress = LetterTracingProgress.shared
    @StateObject private var tracer = LetterTracer()

    @State private var letter: String
    @State private var shape: LetterPosition
    /// From memory: the letter and its guide are hidden, and only the dot to start at is left.
    @State private var fromMemory = false
    @State private var choosing = false
    @State private var barsCollapsed = false

    /// The link row's specimen: "khatt", handwriting.
    static let specimen = "خَطّ"

    /// Opens on the letter asked for, or where the reader left off.
    init(letter: String? = nil) {
        let progress = LetterTracingProgress.shared
        var letter = letter ?? progress.nextLetter
        var shape = progress.nextShape(of: letter)
        #if DEBUG
        // "-traceLetter ق", "-traceShape middle": for a screenshot of any shape.
        let arguments = ProcessInfo.processInfo.arguments
        func argument(_ name: String) -> String? {
            guard let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
            return arguments[index + 1]
        }
        if let asked = argument("-traceLetter"), LetterStrokes.letters.contains(asked) {
            letter = asked
            shape = argument("-traceShape").flatMap(LetterPosition.init) ?? .alone
        }
        #endif
        _letter = State(initialValue: letter)
        _shape = State(initialValue: shape)
    }

    private var data: LetterData? { LetterStrokes.data(letter) }
    private var name: String { data?.transliteration ?? letter }
    private var shapes: [LetterPosition] { LetterStrokes.shapes(of: letter) }

    var body: some View {
        List {
            Group {
                Section {
                    // One card, not four rows: the lines between them said nothing.
                    Group {
                        shapeTiles
                        canvas
                        statusRow
                        controls
                    }
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                } header: {
                    SectionHeaderLine(name.localizedUppercase) {
                        if let spoken = data?.name { PracticeListenButton(text: spoken) }
                    }
                }

                if let how = LetterStrokes.how(letter) {
                    Section {
                        Text(how)
                            .font(.prose)
                            .fixedSize(horizontal: false, vertical: true)
                    } header: {
                        Text("HOW IT IS WRITTEN")
                    } footer: {
                        Text("This is the usual order in Naskh, the hand of the mushaf and of most print. Teachers differ a little, mostly on the loops.")
                    }
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "arabicPractice")
        .navigationTitle("Trace the Letters")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: LetterTracingProgress.id(letter, shape)) { await tracer.open(letter, shape) }
        .onDisappear {
            tracer.stopShowing()
            ArabicSpeech.shared.stop()
        }
        .collapseBarsOnScroll($barsCollapsed)
        .adaptiveSafeArea(edge: .bottom) {
            HStack(spacing: 8) {
                stepButton(-1, systemImage: "chevron.backward", label: String(localized: "Previous letter"))
                chooser
                stepButton(1, systemImage: "chevron.forward", label: String(localized: "Next letter"))
            }
            .minimizedBarStyle(barsCollapsed)
            .padding(.horizontal, 24)
            .padding(.bottom, BottomBarCushion.standard)
            .background(Color.white.opacity(0.00001))
        }
        .sheet(isPresented: $choosing) {
            LetterTracingChooser(current: letter) { open($0) }
                .smallMediumSheetPresentation()
        }
    }

    // MARK: The shapes

    /// Laid out as the letter's own page lays them (DIFFERENT FORMS): the start of a word on the right, the way
    /// the word runs, and the letter alone before them all.
    private var shapeTiles: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(shapes.reversed(), id: \.self) { shape in shapeTile(shape) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .environment(\.layoutDirection, .leftToRight)
        .padding(.top, 10)
    }

    private func shapeTile(_ shape: LetterPosition) -> some View {
        let selected = shape == self.shape
        let done = progress.isDone(letter, shape)
        return Button {
            Settings.shared.hapticFeedback()
            open(letter, shape)
        } label: {
            VStack(spacing: 4) {
                Text(glyph(shape))
                    .font(Font.arabic(Settings.hafsUthmaniProseFontName, size: 28, relativeTo: .title))
                    .arabicFontDesign(custom: true)
                    .foregroundStyle(selected ? appearance.accent : Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)

                HStack(spacing: 3) {
                    if done {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(appearance.accent)
                    }
                    Text(shape.title)
                        .foregroundStyle(selected ? Color.primary : Color.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .font(.caption2.weight(.semibold))
                // Four across: past this the longest name shrinks and the others do not.
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 4)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(appearance.accent.opacity(selected ? 0.2 : 0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(appearance.accent.opacity(selected ? 0.6 : 0), lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(shape.phrase)
        .accessibilityValue(done ? String(localized: "Done") : "")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    /// `LetterData.forms` is [end, middle, start].
    private func glyph(_ shape: LetterPosition) -> String {
        guard let forms = data?.forms, forms.count == 3 else { return letter }
        switch shape {
        case .alone: return letter
        case .start: return forms[2]
        case .middle: return forms[1]
        case .end: return forms[0]
        }
    }

    // MARK: Writing

    private var canvas: some View {
        LetterTracingCanvas(tracer: tracer, accent: appearance.accent, fromMemory: fromMemory) {
            progress.finish(letter, shape)
        }
        .frame(height: 264)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
        .accessibilityElement()
        .accessibilityLabel(String(localized: "\(name), \(shape.phrase)"))
        .accessibilityHint(LetterStrokes.how(letter) ?? "")
        .accessibilityAction(named: Text("Show Me")) { tracer.show() }
    }

    /// What to do now, and once the letter is written, the way on. The button keeps its place, so nothing on
    /// the page moves when it comes. At the largest text sizes the words need the whole width, and the button
    /// comes under them.
    @ViewBuilder
    private var statusRow: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 10) {
                statusText
                if tracer.isWritten { nextButton }
            }
        } else {
            HStack(spacing: 12) {
                statusText
                nextButton
                    .opacity(tracer.isWritten ? 1 : 0)
                    .disabled(!tracer.isWritten)
                    .accessibilityHidden(!tracer.isWritten)
            }
            .frame(minHeight: 44)
            .animation(.easeInOut(duration: 0.2), value: tracer.isWritten)
        }
    }

    private var statusText: some View {
        Text(tracer.isShowing ? String(localized: "Watch the order, then try it.") : tracer.message(fromMemory: fromMemory))
            .font(.subheadline)
            .foregroundStyle(tracer.isWritten ? Color.primary : Color.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.updatesFrequently)
    }

    private var nextButton: some View {
        Button {
            Settings.shared.hapticFeedback()
            goOn()
        } label: {
            HStack(spacing: 5) {
                Text("Next")
                Image(systemName: "chevron.forward")
                    .imageScale(.small)
            }
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .foregroundStyle(appearance.accent)
            .background(Capsule().fill(appearance.accent.opacity(0.18)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var controls: some View {
        SummaryTileGrid(columns: typeSize.isAccessibilitySize ? 1 : 3, spacing: 8) {
            control(tracer.isShowing ? String(localized: "Stop") : String(localized: "Show Me"),
                    systemImage: tracer.isShowing ? "stop.fill" : "play.fill") {
                if tracer.isShowing { tracer.stopShowing() } else { tracer.show() }
            }
            control(String(localized: "Start Over"), systemImage: "arrow.counterclockwise") { tracer.startOver() }
            control(fromMemory ? String(localized: "Show Letter") : String(localized: "Hide Letter"),
                    systemImage: fromMemory ? "eye" : "eye.slash") {
                fromMemory.toggle()
                tracer.startOver()
            }
        }
        .padding(.bottom, 10)
    }

    private func control(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button {
            Settings.shared.hapticFeedback()
            action()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(appearance.accent)
                    .frame(height: 22)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 6)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(appearance.accent.opacity(0.1))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Getting about

    private func open(_ letter: String, _ shape: LetterPosition? = nil) {
        ArabicSpeech.shared.stop()
        tracer.stopShowing()
        let shape = shape ?? progress.nextShape(of: letter)
        withAnimation(.easeInOut(duration: 0.2)) {
            self.letter = letter
            self.shape = shape
        }
        // The same shape again is asked for by tapping its tile: a clean sheet.
        tracer.startOver()
    }

    /// The letter's next shape, then the next letter.
    private func goOn() {
        if let at = shapes.firstIndex(of: shape), at + 1 < shapes.count {
            open(letter, shapes[at + 1])
        } else if let next = neighbour(1) {
            open(next, LetterStrokes.shapes(of: next)[0])
        } else {
            open(progress.nextLetter)
        }
    }

    private func neighbour(_ offset: Int) -> String? {
        guard let at = LetterStrokes.letters.firstIndex(of: letter),
              LetterStrokes.letters.indices.contains(at + offset) else { return nil }
        return LetterStrokes.letters[at + offset]
    }

    private func stepButton(_ offset: Int, systemImage: String, label: String) -> some View {
        let target = neighbour(offset)
        return PageStepButton(step: .init(label: target.flatMap { LetterStrokes.data($0) }.map { "\(label), \($0.transliteration)" } ?? label,
                                          go: target.map { target in { open(target) } }),
                              systemImage: systemImage, side: ArabicSizeSlider.height)
    }

    /// Which letter this is, and the door to all of them.
    private var chooser: some View {
        Button {
            Settings.shared.hapticFeedback()
            choosing = true
        } label: {
            HStack(spacing: 6) {
                Text(name)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                if let at = LetterStrokes.alphabet.firstIndex(of: letter) {
                    let place = "\(at + 1)".localizedDigits, total = "\(LetterStrokes.alphabet.count)".localizedDigits
                    Text("\(place) of \(total)")
                        .foregroundStyle(.secondary)
                }
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(appearance.accent)
            }
            .font(.subheadline)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .padding(.horizontal, 14)
            .contentShape(Capsule())
            .conditionalGlassEffect()
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the list of letters")
    }
}

// MARK: - The state of the page

/// The letter under the finger: what the judge says, and the showing of it.
@MainActor
final class LetterTracer: ObservableObject {
    @Published private(set) var form: LetterStrokeForm?
    @Published private(set) var judge: LetterTraceJudge?
    /// The finger's own path since it came down, in the font's units.
    @Published private(set) var trail: [CGPoint] = []
    /// When the showing began, nil while there is none.
    @Published private(set) var shownSince: Date?
    private var reach: CGFloat = 130
    private var ending: Task<Void, Never>?

    /// Units of line a second: a slow hand.
    private static let speed: Double = 1250
    private static let pause: Double = 0.35

    var isShowing: Bool { shownSince != nil }
    var isWritten: Bool { !isShowing && judge?.isWritten == true }

    func open(_ letter: String, _ shape: LetterPosition) async {
        let form = await LetterStrokes.load(letter, shape)
        guard !Task.isCancelled else { return }
        stopShowing()
        self.form = form
        trail = []
        judge = form.map { LetterTraceJudge($0, reach: reach) }
    }

    /// A finger's reach is the same on every letter; what it is in the font's units depends on the size the
    /// letter is drawn at.
    func setReach(_ units: CGFloat) {
        guard abs(units - reach) > 1 else { return }
        reach = units
        if let form, judge?.hasInk != true { judge = LetterTraceJudge(form, reach: units) }
    }

    func startOver() {
        stopShowing()
        trail = []
        judge = form.map { LetterTraceJudge($0, reach: reach) }
    }

    func touched(_ phase: LetterTouchSurface.Phase, at point: CGPoint) -> LetterTraceJudge.Event {
        guard var judge, !isShowing else { return .none }
        let event: LetterTraceJudge.Event
        switch phase {
        case .began:
            trail = [point]
            event = judge.began(at: point)
        case .moved:
            trail.append(point)
            event = judge.moved(to: point)
        case .ended:
            trail = []
            event = judge.ended()
        }
        self.judge = judge
        return event
    }

    // MARK: Showing it

    func show() {
        guard let form else { return }
        startOver()
        shownSince = Date()
        let length = Self.length(form)
        ending = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64((length + 0.9) * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.stopShowing()
        }
    }

    func stopShowing() {
        ending?.cancel()
        ending = nil
        if shownSince != nil { shownSince = nil }
    }

    private static func length(_ form: LetterStrokeForm) -> Double {
        form.strokes.reduce(0) { $0 + Double($1.length) / speed + pause } + Double(form.dots.count) * pause
    }

    /// The letter as far as the showing has written it by `date`.
    func shown(at date: Date) -> LetterTraceJudge? {
        guard let form, let shownSince else { return nil }
        var judge = LetterTraceJudge(form, reach: reach)
        var left = date.timeIntervalSince(shownSince) - 0.2
        for (index, line) in form.strokes.enumerated() {
            guard left > 0 else { return judge }
            judge.write(CGFloat(left * Self.speed), of: index)
            left -= Double(line.length) / Self.speed + Self.pause
        }
        if left > 0 { judge.writeDots(Int(left / Self.pause) + 1) }
        return judge
    }

    func message(fromMemory: Bool) -> String {
        guard let judge else { return "" }
        switch judge.hint {
        case .start(0):
            return fromMemory ? String(localized: "Start at the dot, from memory.")
                              : String(localized: "Follow the line from the dot.")
        case .start: return String(localized: "Now the next stroke, from its dot.")
        case .follow: return String(localized: "Follow the line.")
        case .comeBack: return String(localized: "Come back to the line and go on.")
        case .otherEnd: return String(localized: "Start from the other end, at the dot.")
        case .goOn: return String(localized: "Go on from where you stopped.")
        case .dots(1): return judge.dots.count == 1 ? String(localized: "Now tap its dot.") : String(localized: "One dot left.")
        case .dots: return String(localized: "Now tap its dots.")
        case .dotsLater: return String(localized: "Write the letter first, then its dots.")
        case .written: return String(localized: "Well written.")
        }
    }
}

// MARK: - The sheet it is written on

private struct LetterTracingCanvas: View {
    @ObservedObject var tracer: LetterTracer
    let accent: Color
    let fromMemory: Bool
    let written: () -> Void

    /// How far a finger may be from the line, in points.
    private static let fingerReach: CGFloat = 26
    /// Wide enough to fill the letter's thickest part; the outline trims what spills over.
    private static let nib: CGFloat = 250

    var body: some View {
        GeometryReader { geometry in
            let place = placing(in: geometry.size)
            TimelineView(.animation(minimumInterval: nil, paused: !tracer.isShowing)) { timeline in
                Canvas { context, size in
                    guard let form = tracer.form, let place,
                          let judge = tracer.shown(at: timeline.date) ?? tracer.judge else { return }
                    draw(form, judge, place, in: size, context: context)
                }
            }
            .overlay(
                LetterTouchSurface { phase, point in
                    guard let place else { return }
                    touch(phase, point.applying(place.inverted()))
                }
            )
            .onAppear { setReach(place) }
            .onChange(of: place) { setReach($0) }
        }
    }

    private func setReach(_ place: CGAffineTransform?) {
        guard let place, place.a > 0 else { return }
        tracer.setReach(min(max(Self.fingerReach / place.a, 100), 170))
    }

    /// From the font's units to the sheet's points: the letter in the middle, as large as it goes, up to a size
    /// at which the small letters still look small beside the tall ones.
    private func placing(in size: CGSize) -> CGAffineTransform? {
        guard let form = tracer.form, size.width > 0, size.height > 0 else { return nil }
        let box = form.outline.boundingBoxOfPath
        guard box.width > 0, box.height > 0 else { return nil }
        let scale = min((size.width - 56) / box.width, (size.height - 52) / box.height, 0.19)
        return CGAffineTransform(a: scale, b: 0, c: 0, d: -scale,
                                 tx: size.width / 2 - box.midX * scale, ty: size.height / 2 + box.midY * scale)
    }

    private func touch(_ phase: LetterTouchSurface.Phase, _ point: CGPoint) {
        if phase == .began { ArabicSpeech.shared.stop() }
        switch tracer.touched(phase, at: point) {
        case .none: break
        case .stroke, .dot: Settings.shared.hapticSelection()
        case .letter:
            Settings.shared.hapticSuccess()
            written()
        }
    }

    // MARK: Drawing

    private func draw(_ form: LetterStrokeForm, _ judge: LetterTraceJudge, _ place: CGAffineTransform, in size: CGSize,
                      context: GraphicsContext) {
        let scale = place.a
        let outline = Path(form.outline).applying(place)
        let showing = tracer.isShowing
        let guided = !fromMemory || showing

        // The writing line.
        var ground = Path()
        let line = place.ty
        ground.move(to: CGPoint(x: 16, y: line))
        ground.addLine(to: CGPoint(x: size.width - 16, y: line))
        context.stroke(ground, with: .color(.secondary.opacity(0.35)), style: StrokeStyle(lineWidth: 1, dash: [2, 5]))

        if guided { context.fill(outline, with: .color(.primary.opacity(0.13))) }

        // The ink.
        if judge.isWritten {
            context.fill(outline, with: .color(accent))
        } else {
            context.drawLayer { layer in
                layer.clip(to: outline)
                for (index, stroke) in judge.lines.enumerated() where judge.written[index] > 0 {
                    layer.stroke(Path(stroke.path(to: judge.written[index])).applying(place), with: .color(accent),
                                 style: StrokeStyle(lineWidth: Self.nib * scale, lineCap: .round, lineJoin: .round))
                }
                for (index, dot) in judge.dots.enumerated() where judge.dotted[index] {
                    layer.fill(circle(dot.applying(place), 175 * scale), with: .color(accent))
                }
            }
        }

        // The finger, a hair of what it did beside the ink.
        if tracer.trail.count > 1, !showing {
            var trail = Path()
            trail.addLines(tracer.trail.map { $0.applying(place) })
            context.stroke(trail, with: .color(.primary.opacity(0.35)), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }

        guard !judge.isWritten else { return }
        drawGuide(judge, place, guided: guided, showing: showing, context: context)
    }

    /// The way still to go on this stroke, and the numbers: the one to start at filled, the later ones quiet.
    private func drawGuide(_ judge: LetterTraceJudge, _ place: CGAffineTransform, guided: Bool, showing: Bool, context: GraphicsContext) {
        if let current = judge.stroke {
            let line = judge.lines[current]
            let from = judge.written[current]
            if guided {
                let way = Path(line.path(from: from, to: line.length)).applying(place)
                context.stroke(way, with: .color(.primary.opacity(0.55)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [1, 5]))
                var mark = from + 300
                while mark < line.length - 60 {
                    context.fill(arrow(line.point(at: mark - 20).applying(place), line.point(at: mark + 20).applying(place)),
                                 with: .color(.primary.opacity(0.7)))
                    mark += 420
                }
            }
            for later in judge.lines.indices where later > current && guided {
                badge(later + 1, at: judge.lines[later].start.applying(place), filled: false, context: context)
            }
            let pen = line.point(at: from).applying(place)
            if from == 0, !showing {
                badge(judge.lines.count > 1 ? current + 1 : nil, at: pen, filled: true, context: context)
            } else {
                context.fill(circle(pen, 7), with: .color(.white))
                context.stroke(circle(pen, 7), with: .color(accent), lineWidth: 3)
            }
        } else if guided || judge.stroke == nil {
            for (index, dot) in judge.dots.enumerated() where !judge.dotted[index] {
                context.stroke(circle(dot.applying(place), 15), with: .color(accent), lineWidth: 2)
            }
        }
    }

    private func circle(_ center: CGPoint, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }

    private func arrow(_ tail: CGPoint, _ head: CGPoint) -> Path {
        let angle = atan2(head.y - tail.y, head.x - tail.x)
        let middle = CGPoint(x: (tail.x + head.x) / 2, y: (tail.y + head.y) / 2)
        var path = Path()
        for (turn, size) in [(CGFloat(0), CGFloat(6)), (2.5, 5), (-2.5, 5)] {
            let corner = CGPoint(x: middle.x + cos(angle + turn) * size, y: middle.y + sin(angle + turn) * size)
            if path.isEmpty { path.move(to: corner) } else { path.addLine(to: corner) }
        }
        path.closeSubpath()
        return path
    }

    private func badge(_ number: Int?, at center: CGPoint, filled: Bool, context: GraphicsContext) {
        let shape = circle(center, filled ? 12 : 9)
        context.fill(shape, with: .color(filled ? accent : Color(.systemGray)))
        context.stroke(shape, with: .color(.white), lineWidth: filled ? 2 : 1)
        if let number {
            context.draw(Text("\(number)".localizedDigits).font(.system(size: filled ? 13 : 11, weight: .bold)).foregroundColor(.white), at: center)
        }
    }
}

/// Where a finger writes. It has the touch from the moment it lands, so the page does not scroll under a letter
/// being written, a sheet does not come down, and iOS 26's swipe back from anywhere waits.
struct LetterTouchSurface: UIViewRepresentable {
    enum Phase { case began, moved, ended }
    let touch: (Phase, CGPoint) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(touch) }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        view.accessibilityElementsHidden = true
        let pen = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.follow(_:)))
        pen.minimumPressDuration = 0
        pen.allowableMovement = .greatestFiniteMagnitude
        pen.numberOfTouchesRequired = 1
        pen.delegate = context.coordinator
        view.addGestureRecognizer(pen)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) { context.coordinator.touch = touch }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var touch: (Phase, CGPoint) -> Void

        init(_ touch: @escaping (Phase, CGPoint) -> Void) { self.touch = touch }

        @objc func follow(_ recognizer: UILongPressGestureRecognizer) {
            let point = recognizer.location(in: recognizer.view)
            switch recognizer.state {
            case .began: touch(.began, point)
            case .changed: touch(.moved, point)
            case .ended, .cancelled, .failed: touch(.ended, point)
            default: break
            }
        }

        /// The scroll, a sheet's drag and the swipes back wait for the pen, which is down at once.
        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
            guard other.view !== recognizer.view else { return false }
            if other is UIPanGestureRecognizer { return true }
            var responder: UIResponder? = recognizer.view
            while let next = responder {
                if let navigation = next as? UINavigationController {
                    if other === navigation.interactivePopGestureRecognizer { return true }
                    if #available(iOS 26.0, *), other === navigation.interactiveContentPopGestureRecognizer { return true }
                }
                responder = next.next
            }
            return false
        }
    }
}

// MARK: - Choosing a letter

private struct LetterTracingChooser: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @ObservedObject private var progress = LetterTracingProgress.shared

    let current: String
    let choose: (String) -> Void

    var body: some View {
        NavigationView {
            List {
                Group {
                    Section {
                        grid(LetterStrokes.alphabet)
                    } header: {
                        ResourceSectionHeader(String(localized: "LETTERS"), icon: HeaderSymbol.arabicLetters)
                    } footer: {
                        let done = "\(progress.lettersDone)".localizedDigits, total = "\(LetterStrokes.alphabet.count)".localizedDigits
                        Text("\(done) of \(total) letters written in every shape.")
                    }

                    Section {
                        grid(LetterStrokes.others)
                    } header: {
                        ResourceSectionHeader(String(localized: "HAMZA AND SPECIAL LETTERS"), icon: "sparkles")
                    }
                }
                .themedListRowBackground()
            }
            .applyConditionalListStyle()
            .navigationTitle("Choose a Letter")
            .navigationBarTitleDisplayMode(.inline)
            .sheetDismissToolbar()
        }
        .navigationViewStyle(.stack)
    }

    private func grid(_ letters: [String]) -> some View {
        SummaryTileGrid(columns: typeSize.isAccessibilitySize ? 4 : 7, spacing: 6, rightToLeft: true) {
            ForEach(letters, id: \.self) { letter in tile(letter) }
        }
        .padding(.vertical, 4)
    }

    private func tile(_ letter: String) -> some View {
        let done = progress.isDone(letter)
        let selected = letter == current
        return Button {
            Settings.shared.hapticFeedback()
            choose(letter)
            dismiss()
        } label: {
            VStack(spacing: 2) {
                Text(letter)
                    .font(Font.arabic(Settings.hafsUthmaniProseFontName, size: 24, relativeTo: .title2))
                    .arabicFontDesign(custom: true)
                    .foregroundStyle(selected ? appearance.accent : Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.caption2)
                    .foregroundStyle(done ? appearance.accent : Color.secondary.opacity(0.4))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(appearance.accent.opacity(selected ? 0.2 : 0.08))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(LetterStrokes.data(letter)?.transliteration ?? letter)
        .accessibilityValue(done ? String(localized: "Done") : "")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}
#endif
