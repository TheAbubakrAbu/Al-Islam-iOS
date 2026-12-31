import SwiftUI

#if os(iOS)
// "Zakaah in Pictures" (Abu, 2026-12-16: "artwork graphics diagrams charts ... then tools"): what is taken
// out of every forty, the two thresholds at about the size they are in the hand, the eight it goes to, and
// what is due on a herd. The calculator's own figures stay on its page.

// MARK: - Out of every forty

/// Forty coins with the ones that are given away lit: one for money, up to eight for buried treasure. The
/// less work the wealth took, the more of it is owed.
private struct FortyCoins: View {
    private struct Kind { let title: String; let given: Int; let words: String; let source: (String, String) }

    private static let kinds: [Kind] = [
        Kind(title: String(localized: "Money, gold, silver and trade goods"), given: 1, words: String(localized: "A fortieth, once a year"), source: ("abudawud:1572", "Abū Dāwūd 1572, Ṣaḥīḥ")),
        Kind(title: String(localized: "Crops you watered yourself"), given: 2, words: String(localized: "A twentieth, on the day of harvest"), source: ("bukhari:1483", "Bukhārī 1483")),
        Kind(title: String(localized: "Crops watered by the rain"), given: 4, words: String(localized: "A tenth, on the day of harvest"), source: ("bukhari:1483", "Bukhārī 1483")),
        Kind(title: String(localized: "Buried treasure"), given: 8, words: String(localized: "A fifth, the day it is found"), source: ("bukhari:1499", "Bukhārī 1499")),
    ]

    @Environment(\.appearance) private var appearance
    @State private var kind = 0

    var body: some View {
        let chosen = Self.kinds[kind]
        VStack(alignment: .leading, spacing: 14) {
            PicturePicker(title: chosen.title, options: Self.kinds.indices.map { ($0, Self.kinds[$0].title) }, selection: $kind.animation(.easeInOut(duration: 0.25)))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 10), spacing: 6) {
                ForEach(0 ..< 40, id: \.self) { index in
                    let given = index < chosen.given
                    Circle()
                        .fill(given ? appearance.accent : DataPalette.categorical(3).opacity(0.28))
                        .overlay(Circle().strokeBorder((given ? Color.white : DataPalette.categorical(3)).opacity(given ? 0.6 : 0.7), lineWidth: 1.2).padding(2.5))
                        .aspectRatio(1, contentMode: .fit)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(localized: "\(chosen.given) out of every 40"))
            VStack(alignment: .leading, spacing: 3) {
                Text(String(localized: "\(chosen.given) out of every 40").localizedDigits).font(.headline).monospacedDigit()
                Text(chosen.words).font(.subheadline).foregroundStyle(.secondary)
                PictureSource(chosen.source.0, chosen.source.1)
            }
        }
    }
}

// MARK: - The two thresholds

/// The nisab of gold and of silver as two cubes of the metal, drawn at about the size they would be on
/// the table: 85 grams of gold fills 4.4 cubic centimetres, 595 grams of silver fills 56.7.
private struct NisabCubes: View {
    /// The side of a cube in centimetres: the weight over the metal's density, and its cube root.
    private static let gold = pow(85 / 19.32, 1 / 3.0), silver = pow(595 / 10.49, 1 / 3.0)

    /// Points to a centimetre on this screen: 460 pixels an inch at three to a point on the iPhones with
    /// notches and islands, 326 at two on the others, 264 at two on an iPad.
    @MainActor private static var centimetre: CGFloat {
        if UIDevice.current.userInterfaceIdiom == .pad { return 52 }
        return UIScreen.main.scale >= 3 ? 60.4 : 64.2
    }

    private struct Cube: View {
        let side: CGFloat
        let metal: [Color]
        let weight: String
        let name: String
        private var depth: CGFloat { side * 0.2 }

        var body: some View {
            Canvas { context, _ in
                let front = CGRect(x: 0, y: depth, width: side, height: side)
                var top = Path()
                top.move(to: CGPoint(x: 0, y: depth)); top.addLine(to: CGPoint(x: depth, y: 0))
                top.addLine(to: CGPoint(x: side + depth, y: 0)); top.addLine(to: CGPoint(x: side, y: depth)); top.closeSubpath()
                var end = Path()
                end.move(to: CGPoint(x: side, y: depth)); end.addLine(to: CGPoint(x: side + depth, y: 0))
                end.addLine(to: CGPoint(x: side + depth, y: side)); end.addLine(to: CGPoint(x: side, y: side + depth)); end.closeSubpath()
                context.fill(Path(front), with: .linearGradient(Gradient(colors: [metal[0], metal[1]]), startPoint: CGPoint(x: 0, y: depth), endPoint: CGPoint(x: side, y: side + depth)))
                context.fill(top, with: .color(metal[0]))
                context.fill(top, with: .color(.white.opacity(0.35)))
                context.fill(end, with: .color(metal[1]))
                context.fill(end, with: .color(.black.opacity(0.22)))
                context.stroke(Path(front.insetBy(dx: side * 0.06, dy: side * 0.06)), with: .color(.black.opacity(0.14)), lineWidth: 1)
            }
            .frame(width: side + depth, height: side + depth)
            .overlay(alignment: .bottomLeading) {
                VStack(spacing: 0) {
                    Text(weight).font(.system(size: max(side * 0.12, 17), weight: .bold)).monospacedDigit()
                    Text(name).font(.system(size: max(side * 0.065, 12), weight: .semibold))
                }
                .foregroundStyle(Color.black.opacity(0.75))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .frame(width: side, height: side)
            }
        }
    }

    var body: some View {
        let point = Self.centimetre
        VStack(alignment: .leading, spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                Cube(side: CGFloat(Self.silver) * point, metal: [Color(white: 0.9), Color(white: 0.68)], weight: String(localized: "595 g").localizedDigits, name: String(localized: "Silver"))
                    .padding(.trailing, 40)
                Cube(side: CGFloat(Self.gold) * point, metal: [Color(red: 1, green: 0.84, blue: 0.36), Color(red: 0.85, green: 0.62, blue: 0.14)], weight: String(localized: "85 g").localizedDigits, name: String(localized: "Gold"))
                    .shadow(color: .black.opacity(0.3), radius: 8, x: -3, y: 3)
            }
            .environment(\.layoutDirection, .leftToRight)
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            Text("Twenty dinars of gold or two hundred dirhams of silver. Own the worth of either for a lunar year and zakaah is due.")
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            PictureSource("abudawud:1573", "Abū Dāwūd 1573, Ṣaḥīḥ")
        }
    }
}

// MARK: - The eight

/// The eight the ayah names, as the eight petals of a star. Touch one to read who they are.
private struct EightRecipients: View {
    private struct Recipient { let name: String; let who: String; let icon: String }

    private static let all: [Recipient] = [
        Recipient(name: String(localized: "The poor"), who: String(localized: "Those with nothing, or next to nothing"), icon: "basket"),
        Recipient(name: String(localized: "The needy"), who: String(localized: "Those with something, but not enough"), icon: "house"),
        Recipient(name: String(localized: "Those who work on it"), who: String(localized: "Appointed to collect it and hand it out"), icon: "tray.full"),
        Recipient(name: String(localized: "Hearts to be brought together"), who: String(localized: "Those whose faith is hoped for, or made firm by it"), icon: "heart"),
        Recipient(name: String(localized: "Freeing captives"), who: String(localized: "Buying the freedom of those who are held or enslaved"), icon: "lock.open"),
        Recipient(name: String(localized: "Those in debt"), who: String(localized: "Those who owe what they cannot pay back"), icon: "creditcard"),
        Recipient(name: String(localized: "In the cause of Allah"), who: String(localized: "Those who strive in His path"), icon: "flag"),
        Recipient(name: String(localized: "The stranded traveler"), who: String(localized: "Cut off from their money on the way, even if they are rich at home"), icon: "figure.walk"),
    ]

    @Environment(\.appearance) private var appearance
    @State private var shown = 0

    private static func petal(_ index: Int, middle: CGPoint, reach: CGFloat) -> Path {
        func point(_ turn: Double, _ share: CGFloat) -> CGPoint {
            let angle = (Double(index) + turn) / 8 * 2 * .pi
            return CGPoint(x: middle.x + reach * share * CGFloat(sin(angle)), y: middle.y - reach * share * CGFloat(cos(angle)))
        }
        var path = Path()
        path.move(to: point(0, 0.3))
        path.addLine(to: point(-0.5, 0.72))
        path.addLine(to: point(0, 1))
        path.addLine(to: point(0.5, 0.72))
        path.closeSubpath()
        return path
    }

    var body: some View {
        VStack(spacing: 12) {
            HeightFromWidth(height: { min($0, 290) }) {
                GeometryReader { geometry in
                    let side = min(geometry.size.width, geometry.size.height), middle = CGPoint(x: side / 2, y: side / 2), reach = side / 2 - 3
                    ZStack(alignment: .topLeading) {
                        Canvas { context, _ in
                            for index in Self.all.indices {
                                let petal = Self.petal(index, middle: middle, reach: reach), on = index == shown
                                context.fill(petal, with: .color(appearance.accent.opacity(on ? 1 : 0.2)))
                                context.stroke(petal, with: .color(Color(.secondarySystemGroupedBackground)), lineWidth: 3)
                            }
                        }
                        ForEach(Self.all.indices, id: \.self) { index in
                            let angle = Double(index) / 8 * 2 * .pi
                            Image(systemName: Self.all[index].icon)
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(index == shown ? Color.white : appearance.accent)
                                .position(x: middle.x + reach * 0.71 * CGFloat(sin(angle)), y: middle.y - reach * 0.71 * CGFloat(cos(angle)))
                        }
                        PictureScrub<Int>(find: { point in
                            guard hypot(point.x - middle.x, point.y - middle.y) > reach * 0.2 else { return nil }
                            let turn = (atan2(Double(point.x - middle.x), Double(middle.y - point.y)) / (2 * .pi) + 1 + 1 / 16.0).truncatingRemainder(dividingBy: 1)
                            return PictureSpot(id: min(Int(turn * 8), 7), frame: CGRect(origin: middle, size: .zero))
                        }, callout: { _ in nil }, tap: { shown = $0 }, reached: { shown = $0 }, ringed: false)
                    }
                    .frame(width: side, height: side)
                    .frame(maxWidth: .infinity)
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)
            VStack(spacing: 3) {
                Text(Self.all[shown].name).font(.headline)
                Text(Self.all[shown].who).font(.subheadline).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 62, alignment: .top)
            PictureSource("quran:9:60", String(localized: "Quran 9:60"))
        }
    }
}

// MARK: - A herd

/// What is due on a herd of grazing animals, as the steps it climbs in. Drag along it for the size of the
/// herd.
struct HerdSteps: View {
    enum Herd: String, CaseIterable {
        case sheep, cattle, camels

        var title: String {
            switch self {
            case .sheep: return String(localized: "Sheep and goats")
            case .cattle: return String(localized: "Cattle")
            case .camels: return String(localized: "Camels")
            }
        }
        var most: Int { self == .sheep ? 520 : self == .cattle ? 125 : 155 }
        var source: (String, String) { self == .cattle ? ("abudawud:1576", "Abū Dāwūd 1576, Ṣaḥīḥ") : ("bukhari:1454", "Bukhārī 1454") }
    }

    /// The animals due on `count`, by kind: for sheep `[sheep]`, for cattle `[yearlings, cows in their
    /// third year]`, for camels `[sheep, second year, third year, fourth year, fifth year]`.
    static func due(_ herd: Herd, _ count: Int) -> [Int] {
        switch herd {
        case .sheep:
            return [count < 40 ? 0 : count <= 120 ? 1 : count <= 200 ? 2 : count < 400 ? 3 : count / 100]
        case .cattle:
            // Every thirty a yearling and every forty a cow in her third year, shared out to leave the fewest over.
            guard count >= 30 else { return [0, 0] }
            var best = (left: Int.max, yearlings: 0, older: 0)
            for older in 0 ... count / 40 {
                for yearlings in 0 ... (count - older * 40) / 30 {
                    let left = count - older * 40 - yearlings * 30
                    if left < best.left || (left == best.left && older > best.older) { best = (left, yearlings, older) }
                }
            }
            return [best.yearlings, best.older]
        case .camels:
            switch count {
            case ..<5: return [0, 0, 0, 0, 0]
            case ..<25: return [count / 5, 0, 0, 0, 0]
            case ...35: return [0, 1, 0, 0, 0]
            case ...45: return [0, 0, 1, 0, 0]
            case ...60: return [0, 0, 0, 1, 0]
            case ...75: return [0, 0, 0, 0, 1]
            case ...90: return [0, 0, 2, 0, 0]
            case ...120: return [0, 0, 0, 2, 0]
            default:
                // Past 120, every forty one in her third year and every fifty one in her fourth.
                let tens = count / 10
                for older in stride(from: tens / 5, through: 0, by: -1) where (tens - older * 5).isMultiple(of: 4) { return [0, 0, (tens - older * 5) / 4, older, 0] }
                return [0, 0, 0, 0, 0]
            }
        }
    }

    /// The sizes at which what is due changes.
    static func thresholds(_ herd: Herd) -> [Int] {
        var out: [Int] = [], last = due(herd, 0)
        for count in 1 ... herd.most { let now = due(herd, count); if now != last { out.append(count); last = now } }
        return out
    }

    private static func words(_ herd: Herd, _ count: Int) -> String {
        let due = due(herd, count)
        guard due.contains(where: { $0 > 0 }) else { return String(localized: "Nothing is due") }
        var parts: [String] = []
        switch herd {
        case .sheep: parts = [due[0] == 1 ? String(localized: "One sheep") : String(localized: "\(due[0]) sheep")]
        case .cattle:
            if due[0] > 0 { parts.append(due[0] == 1 ? String(localized: "One calf a year old") : String(localized: "\(due[0]) calves a year old")) }
            if due[1] > 0 { parts.append(due[1] == 1 ? String(localized: "One cow in her third year") : String(localized: "\(due[1]) cows in their third year")) }
        case .camels:
            if due[0] > 0 { parts.append(due[0] == 1 ? String(localized: "One sheep") : String(localized: "\(due[0]) sheep")) }
            if due[1] > 0 { parts.append(String(localized: "One she-camel in her second year")) }
            if due[2] > 0 { parts.append(due[2] == 1 ? String(localized: "One she-camel in her third year") : String(localized: "\(due[2]) she-camels in their third year")) }
            if due[3] > 0 { parts.append(due[3] == 1 ? String(localized: "One she-camel in her fourth year") : String(localized: "\(due[3]) she-camels in their fourth year")) }
            if due[4] > 0 { parts.append(String(localized: "One she-camel in her fifth year")) }
        }
        return parts.joined(separator: "\n")
    }

    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var direction
    @State private var herd: Herd = .sheep
    @State private var count = 150

    var body: some View {
        let thresholds = Self.thresholds(herd), most = herd.most
        VStack(alignment: .leading, spacing: 14) {
            PicturePicker(title: herd.title, options: Herd.allCases.map { ($0, $0.title) }, selection: $herd)
            GeometryReader { geometry in
                let size = geometry.size, mirrored = direction == .rightToLeft, floor = size.height - 18
                let x = { (count: Int) -> CGFloat in let at = size.width * CGFloat(count) / CGFloat(most); return mirrored ? size.width - at : at }
                let y = { (step: Int) -> CGFloat in floor - (floor - 12) * CGFloat(step) / CGFloat(max(thresholds.count, 1)) }
                ZStack(alignment: .topLeading) {
                    Canvas { context, _ in
                        var last: CGFloat = -.infinity
                        for (index, threshold) in thresholds.enumerated() {
                            let next = index + 1 < thresholds.count ? thresholds[index + 1] : most
                            let left = min(x(threshold), x(next)), right = max(x(threshold), x(next))
                            let on = count >= threshold && (count < next || index == thresholds.count - 1)
                            context.fill(Path(roundedRect: CGRect(x: left, y: y(index + 1), width: max(right - left - 1, 1), height: floor - y(index + 1)), cornerRadius: 2),
                                         with: .color(appearance.accent.opacity(on ? 1 : 0.28)))
                            // A number under a step where there is room for it.
                            if abs(x(threshold) - last) > 22 {
                                context.draw(Text(verbatim: threshold.formatted()).font(.system(size: 10, weight: .medium)).foregroundColor(.secondary), at: CGPoint(x: x(threshold), y: size.height - 6),
                                             anchor: UnitPoint(x: 0.5, y: 0.5))
                                last = x(threshold)
                            }
                        }
                        var ground = Path()
                        ground.move(to: CGPoint(x: 0, y: floor)); ground.addLine(to: CGPoint(x: size.width, y: floor))
                        context.stroke(ground, with: .color(.primary.opacity(0.25)), lineWidth: 1)
                        var here = Path()
                        here.move(to: CGPoint(x: x(count), y: 4)); here.addLine(to: CGPoint(x: x(count), y: floor))
                        context.stroke(here, with: .color(.primary), lineWidth: 1.5)
                        context.fill(Path(ellipseIn: CGRect(x: x(count) - 4, y: 0, width: 8, height: 8)), with: .color(.primary))
                    }
                    PictureScrub<Int>(find: { point in
                        let share = min(max((mirrored ? size.width - point.x : point.x) / size.width, 0), 1)
                        return PictureSpot(id: max(Int((share * CGFloat(most)).rounded()), 1), frame: .zero)
                    }, callout: { _ in nil }, tap: { count = $0 }, reached: { count = $0 }, ringed: false)
                }
            }
            .frame(height: 170)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(count) in the herd").font(.headline).monospacedDigit()
                    Text(Self.words(herd, count)).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Stepper("", value: $count, in: 1 ... most).labelsHidden()
            }
            .frame(minHeight: 68, alignment: .top)
            PictureSource(herd.source.0, herd.source.1)
        }
        .onChange(of: herd) { count = min([.sheep: 150, .cattle: 70, .camels: 37][$0] ?? 40, $0.most) }
    }
}

// MARK: - The page

struct ZakahPicturesView: View {
    var body: some View {
        List {
            Group {
                SceneSection(scene: "coins")
                Section {
                    DataChartBlock(title: String(localized: "The less work the wealth took, the more of it is given"), note: nil) { FortyCoins() }
                } header: {
                    ResourceSectionHeader(String(localized: "OUT OF EVERY FORTY"), icon: "circle.grid.3x3")
                }
                Section {
                    DataChartBlock(title: String(localized: "The threshold, about the size it is in your hand"), note: nil) { NisabCubes() }
                } header: {
                    ResourceSectionHeader(String(localized: "THE NISAAB"), icon: "cube")
                }
                Section {
                    DataChartBlock(title: String(localized: "Who it goes to, and no one else"), note: nil) { EightRecipients() }
                } header: {
                    ResourceSectionHeader(String(localized: "THE EIGHT"), icon: "person.3")
                }
                Section {
                    DataChartBlock(title: String(localized: "What a herd owes, step by step"),
                                   note: String(localized: "For animals kept for milk or breeding that graze on open land most of the year.")) { HerdSteps() }
                } header: {
                    ResourceSectionHeader(String(localized: "LIVESTOCK"), icon: "pawprint")
                }
                AlsoInTheAppSection(doors: [.article("ZakahView"), .article("HowToZakahView")])
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "zakahCalculator")
        .navigationTitle(String(localized: "Zakaah in Pictures"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Coins with one given, in miniature, for the door on the Zakah page.
struct FortyCoinsPlate: View {
    @Environment(\.appearance) private var appearance

    var body: some View {
        Canvas { context, size in
            let step = min(size.width / 8, size.height / 5), start = CGPoint(x: (size.width - step * 8) / 2, y: (size.height - step * 5) / 2)
            for index in 0 ..< 40 {
                let box = CGRect(x: start.x + CGFloat(index % 8) * step + 1, y: start.y + CGFloat(index / 8) * step + 1, width: step - 2, height: step - 2)
                context.fill(Path(ellipseIn: box), with: .color(index == 0 ? appearance.accent : DataPalette.categorical(3).opacity(0.45)))
            }
        }
    }
}
#endif
