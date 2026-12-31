import SwiftUI

#if os(iOS)
// "The Prayer in Pictures" (Abu, 2026-12-16: "artwork graphics diagrams charts ... worship and
// remembrance"), behind the Rakah Counter: a prayer drawn as the height of the head from the opening
// takbeer to the tasleem, the seven parts sujood is made on with the phone's own place among them, and
// where the two prostrations of forgetfulness go. No figure is drawn.

// MARK: - The steps of a prayer

/// One posture held for a while, as the line draws it.
struct PrayerStep: Identifiable, Equatable {
    enum Posture: String {
        case standing, bowing, rising, sujood, sitting, middleTashahhud, finalTashahhud, forgetfulness

        /// How high the head is, of a standing height. Drawn, not measured.
        var height: CGFloat {
            switch self {
            case .standing, .rising: return 1
            case .bowing: return 0.56
            case .sitting, .middleTashahhud, .finalTashahhud: return 0.42
            case .sujood, .forgetfulness: return 0.04
            }
        }

        var title: String {
            switch self {
            case .standing: return String(localized: "Standing")
            case .bowing: return String(localized: "Ruku")
            case .rising: return String(localized: "Standing up from ruku")
            case .sujood: return String(localized: "Sujood")
            case .sitting: return String(localized: "Sitting between the two")
            case .middleTashahhud: return String(localized: "The middle tashahhud")
            case .finalTashahhud: return String(localized: "The final tashahhud")
            case .forgetfulness: return String(localized: "Sujood as-sahw")
            }
        }
    }

    let id: Int
    let posture: Posture
    /// The rakah it belongs to, from 1; 0 for a drawing that is only the end of a prayer.
    let rakah: Int
    /// How much of the line it takes.
    let width: CGFloat
    /// The move into this posture is made with a takbeer (Bukhari 789).
    var takbeer = false
    /// The tasleem comes as this posture ends.
    var tasleem = false

    /// A whole prayer of `rakahs`, each with its standing, ruku, rising, two sujood and the sitting between.
    static func prayer(_ rakahs: Int) -> [PrayerStep] {
        var steps: [PrayerStep] = []
        func add(_ posture: Posture, _ rakah: Int, _ width: CGFloat, takbeer: Bool = true, tasleem: Bool = false) {
            steps.append(PrayerStep(id: steps.count, posture: posture, rakah: rakah, width: width, takbeer: takbeer, tasleem: tasleem))
        }
        for rakah in 1 ... max(rakahs, 1) {
            add(.standing, rakah, rakah <= 2 ? 5.2 : 3.4)
            add(.bowing, rakah, 1.9)
            add(.rising, rakah, 1.3, takbeer: false)
            add(.sujood, rakah, 1.8)
            add(.sitting, rakah, 1.2)
            add(.sujood, rakah, 1.8)
            if rakah == rakahs { add(.finalTashahhud, rakah, 4.6, tasleem: true) } else if rakah == 2 { add(.middleTashahhud, rakah, 2.8) }
        }
        return steps
    }

    /// Twenty-two in four rakahs, as Ibn Abbas called the Sunnah (Bukhari 788).
    static func takbeers(_ steps: [PrayerStep]) -> Int { steps.filter(\.takbeer).count }
}

// MARK: - The line

/// The steps as one line at the height of the head, with a dot where a takbeer is said and a mark at the
/// tasleem. Runs the way the language reads.
struct PrayerLine: View {
    let steps: [PrayerStep]
    var selected: Int? = nil
    var height: CGFloat = 130
    var showsRakahs = true
    var reached: ((Int) -> Void)? = nil

    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var direction

    /// Where each step begins and ends across, in shares of the width.
    private var spans: [(from: CGFloat, to: CGFloat)] {
        let total = steps.reduce(0) { $0 + $1.width }
        var x: CGFloat = 0
        return steps.map { step in defer { x += step.width / total }; return (x, x + step.width / total) }
    }

    var body: some View {
        let spans = spans, foot: CGFloat = showsRakahs ? 22 : 4
        GeometryReader { geometry in
            let size = geometry.size, mirrored = direction == .rightToLeft
            let x = { (share: CGFloat) -> CGFloat in let at = 6 + (size.width - 12) * share; return mirrored ? size.width - at : at }
            let y = { (tall: CGFloat) -> CGFloat in 8 + (size.height - foot - 14) * (1 - tall) }
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in
                    var line = Path(), ground = Path()
                    ground.move(to: CGPoint(x: x(0), y: y(0) + 4))
                    for (index, step) in steps.enumerated() {
                        // Each change of posture is a curve a sixth of the shorter step wide.
                        let level = y(step.posture.height), start = spans[index].from, end = spans[index].to
                        let lead = min(end - start, index > 0 ? spans[index - 1].to - spans[index - 1].from : end - start) * 0.28
                        let tail = min(end - start, index + 1 < steps.count ? spans[index + 1].to - spans[index + 1].from : end - start) * 0.28
                        let enter = CGPoint(x: x(index == 0 ? start : start + lead), y: level)
                        if index == 0 { line.move(to: enter) } else {
                            let from = line.currentPoint ?? enter, middle = (from.x + enter.x) / 2
                            line.addCurve(to: enter, control1: CGPoint(x: middle, y: from.y), control2: CGPoint(x: middle, y: enter.y))
                        }
                        line.addLine(to: CGPoint(x: x(index == steps.count - 1 ? end : end - tail), y: level))
                    }
                    ground.addPath(line)
                    var area = line
                    area.addLine(to: CGPoint(x: x(1), y: y(0) + 4))
                    area.addLine(to: CGPoint(x: x(0), y: y(0) + 4))
                    area.closeSubpath()
                    context.fill(area, with: .linearGradient(Gradient(colors: [appearance.accent.opacity(0.34), appearance.accent.opacity(0.05)]),
                                                             startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0, y: size.height - foot)))
                    // The ground the sujood comes down to.
                    var floor = Path()
                    floor.move(to: CGPoint(x: 0, y: y(0) + 4)); floor.addLine(to: CGPoint(x: size.width, y: y(0) + 4))
                    context.stroke(floor, with: .color(.primary.opacity(0.25)), lineWidth: 1)
                    context.stroke(line, with: .color(appearance.accent), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    for (index, step) in steps.enumerated() {
                        if index == selected || step.posture == .forgetfulness {
                            var mark = Path()
                            let lead = (spans[index].to - spans[index].from) * 0.2
                            mark.move(to: CGPoint(x: x(spans[index].from + lead), y: y(step.posture.height)))
                            mark.addLine(to: CGPoint(x: x(spans[index].to - lead), y: y(step.posture.height)))
                            context.stroke(mark, with: .color(index == selected ? .primary : DataPalette.categorical(3)), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        }
                        if step.takbeer {
                            let before = index > 0 ? steps[index - 1].posture.height : step.posture.height
                            let spot = CGPoint(x: x(spans[index].from), y: y((before + step.posture.height) / 2))
                            context.fill(Path(ellipseIn: CGRect(x: spot.x - 3.2, y: spot.y - 3.2, width: 6.4, height: 6.4)), with: .color(Color(.systemBackground)))
                            context.fill(Path(ellipseIn: CGRect(x: spot.x - 2.2, y: spot.y - 2.2, width: 4.4, height: 4.4)), with: .color(.primary))
                        }
                        if step.tasleem {
                            var gate = Path()
                            let at = x(spans[index].to)
                            gate.move(to: CGPoint(x: at, y: y(0.8))); gate.addLine(to: CGPoint(x: at, y: y(0) + 4))
                            context.stroke(gate, with: .color(DataPalette.categorical(1)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        }
                    }
                    if showsRakahs {
                        for rakah in Set(steps.map(\.rakah)) where rakah > 0 {
                            let mine = steps.indices.filter { steps[$0].rakah == rakah }
                            guard let first = mine.first, let last = mine.last else { continue }
                            let middle = (x(spans[first].from) + x(spans[last].to)) / 2
                            context.draw(Text(verbatim: rakah.formatted()).font(.system(size: 12, weight: .bold)).foregroundColor(.secondary), at: CGPoint(x: middle, y: size.height - 7))
                            if rakah > 1 {
                                var wall = Path()
                                wall.move(to: CGPoint(x: x(spans[first].from), y: size.height - 15)); wall.addLine(to: CGPoint(x: x(spans[first].from), y: size.height))
                                context.stroke(wall, with: .color(.primary.opacity(0.25)), lineWidth: 1)
                            }
                        }
                    }
                }
                if let reached {
                    PictureScrub<Int>(find: { point in
                        guard let index = spans.firstIndex(where: { span in
                            let a = x(span.from), b = x(span.to)
                            return (min(a, b) ... max(a, b)).contains(point.x)
                        }) else { return nil }
                        return PictureSpot(id: index, frame: CGRect(x: point.x, y: 0, width: 1, height: 1))
                    }, callout: { _ in nil }, tap: reached, reached: reached, ringed: false)
                }
            }
        }
        .frame(height: height)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}

/// A prayer of two, three or four rakahs with the posture under the finger read out below: what it is, the
/// words said in it and where they are narrated.
private struct PrayerReader: View {
    @State var rakahs: Int
    @State private var at = 3
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var textSize

    private func words(_ step: PrayerStep) -> (arabic: String?, said: String, source: (String, String)) {
        switch step.posture {
        case .standing:
            return (nil, step.rakah <= 2 ? String(localized: "Al-FaatiHah, then some more of the Quran") : String(localized: "Al-FaatiHah alone"), ("bukhari:776", "Bukhārī 776"))
        case .bowing: return ("\u{0633}\u{064F}\u{0628}\u{062D}\u{064E}\u{0627}\u{0646}\u{064E} \u{0631}\u{064E}\u{0628}\u{0651}\u{0650}\u{064A}\u{064E} \u{0627}\u{0644}\u{0639}\u{064E}\u{0638}\u{0650}\u{064A}\u{0645}", "Subḥāna Rabbi al-ʿAẓīm", ("abudawud:871", "Abū Dāwūd 871, Ṣaḥīḥ"))
        case .rising: return ("\u{0631}\u{064E}\u{0628}\u{0651}\u{064E}\u{0646}\u{064E}\u{0627} \u{0648}\u{064E}\u{0644}\u{064E}\u{0643}\u{064E} \u{0627}\u{0644}\u{062D}\u{064E}\u{0645}\u{062F}", "Rabbanā wa-laka l-ḥamd", ("bukhari:789", "Bukhārī 789"))
        case .sujood, .forgetfulness: return ("\u{0633}\u{064F}\u{0628}\u{062D}\u{064E}\u{0627}\u{0646}\u{064E} \u{0631}\u{064E}\u{0628}\u{0651}\u{0650}\u{064A}\u{064E} \u{0627}\u{0644}\u{0623}\u{064E}\u{0639}\u{0644}\u{064E}\u{0649}", "Subḥāna Rabbi al-Aʿlā", ("abudawud:871", "Abū Dāwūd 871, Ṣaḥīḥ"))
        case .sitting: return ("\u{0631}\u{064E}\u{0628}\u{0651}\u{0650} \u{0627}\u{063A}\u{0641}\u{0650}\u{0631} \u{0644}\u{0650}\u{064A}", "Rabbi ghfir lī", ("abudawud:874", "Abū Dāwūd 874, Ṣaḥīḥ"))
        case .middleTashahhud: return ("\u{0627}\u{0644}\u{062A}\u{0651}\u{064E}\u{062D}\u{0650}\u{064A}\u{0651}\u{064E}\u{0627}\u{062A}\u{064F} \u{0644}\u{0650}\u{0644}\u{0651}\u{064E}\u{0647}\u{0650}", String(localized: "At-taHiyyaatu lillah, to its end"), ("bukhari:831", "Bukhārī 831"))
        case .finalTashahhud: return ("\u{0627}\u{0644}\u{0644}\u{0651}\u{064E}\u{0647}\u{064F}\u{0645}\u{0651}\u{064E} \u{0635}\u{064E}\u{0644}\u{0651}\u{0650} \u{0639}\u{064E}\u{0644}\u{064E}\u{0649} \u{0645}\u{064F}\u{062D}\u{064E}\u{0645}\u{0651}\u{064E}\u{062F}", String(localized: "The tashahhud, blessings on the Prophet \u{FDFA}, then the tasleem"), ("bukhari:6357", "Bukhārī 6357"))
        }
    }

    var body: some View {
        let steps = PrayerStep.prayer(rakahs), step = steps[min(at, steps.count - 1)], words = words(step)
        VStack(alignment: .leading, spacing: 14) {
            PicturePicker(title: String(localized: "\(rakahs) rakahs"), options: [2, 3, 4].map { ($0, String(localized: "\($0) rakahs")) }, selection: $rakahs)
            PrayerLine(steps: steps, selected: step.id) { at = $0 }
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(step.posture.title).font(.headline)
                    Spacer(minLength: 8)
                    Text("Rakah \(step.rakah)").font(.subheadline).foregroundStyle(.secondary)
                }
                if let arabic = words.arabic {
                    QuotedArabicText(arabic.shownTashkeel, .title3, weight: .semibold).foregroundStyle(appearance.accent)
                }
                // The words in Latin letters are for a reader who needs them; a sentence about the step is for everyone.
                if !AppLanguage.isArabicScript || words.arabic == nil || step.posture == .middleTashahhud || step.posture == .finalTashahhud {
                    Text(words.said).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                }
                PictureSource(words.source.0, words.source.1)
            }
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
            SummaryTileGrid(columns: textSize.isAccessibilitySize ? 2 : 4, spacing: 8) {
                tile(PrayerStep.takbeers(steps), String(localized: "takbeers"), color: .primary)
                tile(rakahs, String(localized: "Al-FaatiHah"), color: appearance.accent)
                tile(rakahs, String(localized: "ruku"), color: appearance.accent)
                tile(rakahs * 2, String(localized: "sujood"), color: appearance.accent)
            }
            FlowLegend(names: [(String(localized: "Allahu Akbar"), .primary), (String(localized: "The tasleem"), DataPalette.categorical(1))])
        }
        .onChange(of: rakahs) { _ in at = 3 }
    }

    private func tile(_ count: Int, _ label: String, color: Color) -> some View {
        YouTile(value: count.formatted(), label: label, color: color)
    }
}

// MARK: - The seven parts

/// A prayer mat from above with the seven parts sujood is made on marked where they touch it, and the
/// place the phone lies to count them. Touch one for its name.
private struct SevenParts: View {
    private enum Part: String, CaseIterable { case forehead, rightHand, leftHand, rightKnee, leftKnee, rightFoot, leftFoot, phone }

    @Environment(\.appearance) private var appearance
    @State private var shown: Part = .forehead

    private static func place(_ part: Part) -> CGPoint {
        switch part {
        case .forehead: return CGPoint(x: 0.5, y: 0.2)
        case .leftHand: return CGPoint(x: 0.24, y: 0.22)
        case .rightHand: return CGPoint(x: 0.76, y: 0.22)
        case .phone: return CGPoint(x: 0.5, y: 0.44)
        case .leftKnee: return CGPoint(x: 0.38, y: 0.63)
        case .rightKnee: return CGPoint(x: 0.62, y: 0.63)
        case .leftFoot: return CGPoint(x: 0.4, y: 0.89)
        case .rightFoot: return CGPoint(x: 0.6, y: 0.89)
        }
    }

    private static func title(_ part: Part) -> String {
        switch part {
        case .forehead: return String(localized: "The forehead, with the nose")
        case .rightHand: return String(localized: "The right hand")
        case .leftHand: return String(localized: "The left hand")
        case .rightKnee: return String(localized: "The right knee")
        case .leftKnee: return String(localized: "The left knee")
        case .rightFoot: return String(localized: "The toes of the right foot")
        case .leftFoot: return String(localized: "The toes of the left foot")
        case .phone: return String(localized: "Your phone, face up under your chest, when you count with it")
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { geometry in
                let size = geometry.size
                let spots = Part.allCases.map { part in
                    PictureSpot(id: part, frame: CGRect(x: Self.place(part).x * size.width - 15, y: Self.place(part).y * size.height - 15, width: 30, height: 30), corner: 15)
                }
                ZStack(alignment: .topLeading) {
                    Canvas { context, _ in
                        Self.drawMat(context, size: size, accent: appearance.accent)
                        for spot in spots where spot.id != .phone {
                            let on = spot.id == shown
                            context.fill(Path(ellipseIn: spot.frame.insetBy(dx: on ? 1 : 4, dy: on ? 1 : 4)), with: .color(on ? appearance.accent : appearance.accent.opacity(0.75)))
                            context.stroke(Path(ellipseIn: spot.frame.insetBy(dx: on ? -3 : 0, dy: on ? -3 : 0)), with: .color(appearance.accent.opacity(0.5)), lineWidth: 1.5)
                        }
                        if let phone = spots.first(where: { $0.id == .phone }) {
                            Self.drawPhone(context, at: CGPoint(x: phone.frame.midX, y: phone.frame.midY), isLit: shown == .phone)
                        }
                    }
                    PictureScrub<Part>(find: { nearestSpot(spots, to: $0, reach: 40) }, callout: { _ in nil }, tap: { shown = $0 }, reached: { shown = $0 }, ringed: false)
                }
            }
            .frame(width: 210, height: 300)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)

            Text(Self.title(shown))
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)
                .frame(minHeight: 40)
            PictureSource("bukhari:812", "Bukhārī 812")
        }
        .frame(maxWidth: .infinity)
    }

    fileprivate static func drawMat(_ context: GraphicsContext, size: CGSize, accent: Color) {
        let mat = CGRect(origin: .zero, size: size), scale = size.width / 210
        context.fill(Path(roundedRect: mat, cornerRadius: 10 * scale), with: .color(accent.opacity(0.16)))
        context.stroke(Path(roundedRect: mat.insetBy(dx: 7 * scale, dy: 7 * scale), cornerRadius: 6 * scale), with: .color(accent.opacity(0.5)), lineWidth: 1.5)
        // The woven arch, its point toward the qiblah.
        var arch = Path()
        let left = size.width * 0.14, right = size.width * 0.86, shoulder = size.height * 0.3, foot = size.height - 16 * scale
        arch.move(to: CGPoint(x: left, y: foot))
        arch.addLine(to: CGPoint(x: left, y: shoulder))
        arch.addQuadCurve(to: CGPoint(x: size.width / 2, y: 16 * scale), control: CGPoint(x: left, y: size.height * 0.11))
        arch.addQuadCurve(to: CGPoint(x: right, y: shoulder), control: CGPoint(x: right, y: size.height * 0.11))
        arch.addLine(to: CGPoint(x: right, y: foot))
        arch.closeSubpath()
        context.fill(arch, with: .color(accent.opacity(0.14)))
        context.stroke(arch, with: .color(accent.opacity(0.6)), lineWidth: 1.5)
    }

    fileprivate static func drawPhone(_ context: GraphicsContext, at middle: CGPoint, isLit: Bool) {
        let body = CGRect(x: middle.x - 12, y: middle.y - 23, width: 24, height: 46)
        context.fill(Path(roundedRect: body, cornerRadius: 6), with: .color(Color(white: 0.12)))
        context.stroke(Path(roundedRect: body, cornerRadius: 6), with: .color(isLit ? .primary : Color(white: 0.55)), lineWidth: isLit ? 2.5 : 1.5)
        context.fill(Path(roundedRect: CGRect(x: body.midX - 4, y: body.minY + 4, width: 8, height: 2.5), cornerRadius: 1.2), with: .color(Color(white: 0.55)))
    }

    /// The same mat small, for the counter's own page: where the phone lies, with the places of the hands and
    /// the knees either side of it only outlined.
    fileprivate static func drawPhonePlace(_ context: GraphicsContext, size: CGSize, accent: Color) {
        drawMat(context, size: size, accent: accent)
        for part in [Part.leftHand, .rightHand, .leftKnee, .rightKnee] {
            let spot = CGRect(x: place(part).x * size.width - 8, y: place(part).y * size.height - 8, width: 16, height: 16)
            context.stroke(Path(ellipseIn: spot), with: .color(accent), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
        }
        drawPhone(context, at: CGPoint(x: place(.phone).x * size.width, y: place(.phone).y * size.height), isLit: true)
    }
}

/// Where the phone lies on the mat, seen from above, for the Rakah Counter's HOW IT COUNTS.
struct PhoneOnMat: View {
    @Environment(\.appearance) private var appearance

    var body: some View {
        Canvas { SevenParts.drawPhonePlace($0, size: $1, accent: appearance.accent) }
            .frame(width: 105, height: 150)
            .accessibilityHidden(true)
    }
}

/// One rakah and the standing that opens the next, as the line of a prayer: the number under it changes at the
/// wall, where you rise from the second sujood.
struct RakahChangeLine: View {
    private static let steps = PrayerStep.prayer(2).filter { $0.rakah == 1 || $0.posture == .standing }

    var body: some View {
        PrayerLine(steps: Self.steps, height: 110)
    }
}

// MARK: - When you forget

/// Five slips, and for each what to do and whether the two prostrations come before the tasleem or after,
/// drawn as the end of the prayer's line.
private struct ForgetfulnessTree: View {
    private struct Slip: Identifiable {
        let id: Int
        let title: String
        let act: String
        let after: Bool
        let source: (String, String)
    }

    private static let slips: [Slip] = [
        Slip(id: 0, title: String(localized: "I do not know how many I prayed, and neither number seems likelier"), act: String(localized: "Go by the smaller number and finish."), after: false, source: ("muslim:571a", "Muslim 571")),
        Slip(id: 1, title: String(localized: "I do not know how many, but one number seems likelier"), act: String(localized: "Go by the likelier one and finish."), after: true, source: ("bukhari:401", "Bukhārī 401")),
        Slip(id: 2, title: String(localized: "I stood up without the middle tashahhud"), act: String(localized: "Once you are upright, carry on and do not go back."), after: false, source: ("bukhari:1224", "Bukhārī 1224")),
        Slip(id: 3, title: String(localized: "I added something"), act: String(localized: "If you are in an extra rakah, sit at once. Then finish."), after: true, source: ("bukhari:1226", "Bukhārī 1226")),
        Slip(id: 4, title: String(localized: "I said the tasleem too early"), act: String(localized: "Stand, pray what was left, and say the tasleem."), after: true, source: ("bukhari:1228", "Bukhārī 1228")),
    ]

    private static func ending(after: Bool) -> [PrayerStep] {
        if after {
            return [PrayerStep(id: 0, posture: .sujood, rakah: 0, width: 1.6), PrayerStep(id: 1, posture: .finalTashahhud, rakah: 0, width: 4, tasleem: true),
                    PrayerStep(id: 2, posture: .sitting, rakah: 0, width: 1.6), PrayerStep(id: 3, posture: .forgetfulness, rakah: 0, width: 1.8),
                    PrayerStep(id: 4, posture: .sitting, rakah: 0, width: 1.2), PrayerStep(id: 5, posture: .forgetfulness, rakah: 0, width: 1.8),
                    PrayerStep(id: 6, posture: .sitting, rakah: 0, width: 1.6, tasleem: true)]
        }
        return [PrayerStep(id: 0, posture: .sujood, rakah: 0, width: 1.6), PrayerStep(id: 1, posture: .finalTashahhud, rakah: 0, width: 5.6),
                PrayerStep(id: 3, posture: .forgetfulness, rakah: 0, width: 1.8), PrayerStep(id: 4, posture: .sitting, rakah: 0, width: 1.2),
                PrayerStep(id: 5, posture: .forgetfulness, rakah: 0, width: 1.8), PrayerStep(id: 6, posture: .sitting, rakah: 0, width: 1.6, tasleem: true)]
    }

    @Environment(\.appearance) private var appearance
    @State private var chosen = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(spacing: 8) {
                ForEach(Self.slips) { slip in
                    let on = slip.id == chosen
                    Button {
                        Settings.shared.hapticFeedback()
                        withAnimation(.easeInOut(duration: 0.2)) { chosen = slip.id }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: on ? "largecircle.fill.circle" : "circle").foregroundStyle(on ? appearance.accent : Color.secondary)
                            Text(slip.title).font(.subheadline).foregroundStyle(.primary).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? appearance.accent.opacity(0.14) : Color.primary.opacity(0.04)))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            let slip = Self.slips[chosen]
            VStack(alignment: .leading, spacing: 8) {
                Text(slip.act).font(.headline).fixedSize(horizontal: false, vertical: true)
                Text(slip.after ? String(localized: "Then prostrate twice after the tasleem, and say the tasleem again.") : String(localized: "Then prostrate twice just before the tasleem."))
                    .font(.subheadline).fixedSize(horizontal: false, vertical: true)
                PrayerLine(steps: Self.ending(after: slip.after), height: 92, showsRakahs: false)
                    .accessibilityHidden(true)
                FlowLegend(names: [(String(localized: "The two prostrations"), DataPalette.categorical(3)), (String(localized: "The tasleem"), DataPalette.categorical(1))])
                PictureSource(slip.source.0, slip.source.1)
            }
        }
    }
}

// MARK: - The page

struct PrayerPicturesView: View {
    let rakahs: Int

    var body: some View {
        List {
            Group {
                SceneSection(scene: "prayerMat")
                Section {
                    DataChartBlock(title: String(localized: "As high as your head, from the first takbeer to the tasleem"), note: nil) { PrayerReader(rakahs: rakahs) }
                } header: {
                    ResourceSectionHeader(String(localized: "THE SHAPE OF A PRAYER"), icon: "waveform.path")
                }
                Section {
                    DataChartBlock(title: String(localized: "What touches the ground in sujood"), note: nil) { SevenParts() }
                } header: {
                    ResourceSectionHeader(String(localized: "ON SEVEN PARTS"), icon: "hand.raised.fingers.spread")
                }
                Section {
                    DataChartBlock(title: String(localized: "What happened?"), note: nil) { ForgetfulnessTree() }
                } header: {
                    ResourceSectionHeader(String(localized: "WHEN YOU FORGET"), icon: "arrow.triangle.branch")
                }
                AlsoInTheAppSection(doors: [.article("HowToPrayView"), .article("SujudSahwView")])
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "rakahCounter")
        .navigationTitle(String(localized: "The Prayer in Pictures"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Two rakahs of the line in miniature, for the door on the Rakah Counter page.
struct PrayerLinePlate: View {
    var body: some View {
        PrayerLine(steps: PrayerStep.prayer(2), height: 42, showsRakahs: false)
    }
}
#endif
