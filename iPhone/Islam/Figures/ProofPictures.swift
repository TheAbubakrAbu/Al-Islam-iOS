#if os(iOS)
import SwiftUI

// The charts made for the Proofs & Dawah pages alone: the strands of the case drawn into one rope, the dominoes a
// finger pushes, the Quran's signs from the galaxies to the sea floor, and how long each prophecy took. Every part
// opens its page.

// MARK: - Where a part leads

/// The page a part of a picture opens: an article, a sunnah, a prophecy, a prophet's miracle or a miracle of the
/// Quran, by its id.
enum PicturePage {
    static func prophecy(_ id: String) -> PropheciesView.Entry? { id.hasPrefix("Prophecy-") ? PropheciesView.entries.first { $0.id == id.dropFirst(9) } : nil }
    static func sign(_ id: String) -> ProphetMiraclesView.Entry? { id.hasPrefix("ProphetMiracle-") ? ProphetMiraclesView.entries.first { $0.id == id.dropFirst(15) } : nil }
    static func miracle(_ id: String) -> MiracleArticle? { id.hasPrefix("Miracle-") ? MiraclesStore.shared.article(slug: String(id.dropFirst(8))) : nil }

    @MainActor static func exists(_ id: String) -> Bool {
        prophecy(id) != nil || sign(id) != nil || miracle(id) != nil || SunnahView.entries.contains { $0.id == id } || IslamArticles.has(id)
    }

    /// The page's own title.
    @MainActor static func title(_ id: String) -> String {
        SunnahView.entries.first { $0.id == id }?.title ?? prophecy(id)?.title ?? sign(id)?.title ?? miracle(id)?.title
            ?? IslamArticleCatalog.byID[id]?.title ?? IslamArticles.all.first { $0.id == id }?.title ?? id
    }

    @MainActor @ViewBuilder static func view(_ id: String) -> some View {
        if let sunnah = SunnahView.entries.first(where: { $0.id == id }) {
            SunnahArticleView(entry: sunnah)
        } else if let entry = prophecy(id) {
            ProphecyArticleView(entry: entry)
        } else if let entry = sign(id) {
            ProphetMiracleArticleView(entry: entry)
        } else if let article = miracle(id) {
            MiracleArticleView(article: article)
        } else {
            IslamArticleCatalog.destination(id: id)
        }
    }
}

// MARK: - Strands of one rope

/// The chapters of Proving Islam down the side, a strand running from each into one rope.
struct CaseRope: View {
    @Environment(\.figureDoors) private var doors
    @ScaledMetric(relativeTo: .caption) private var line: CGFloat = 27

    private static let strands: [(id: String, title: String, paint: Int)] = IslamArticleCatalog.provingGroups.enumerated().flatMap { index, group in
        group.entries.map { ($0.id, $0.title, [7, 0, 1, 2, 3, 5, 4][index % 7]) }
    }

    var body: some View {
        let strands = Self.strands, step = min(line, 40), tall = step * CGFloat(strands.count)
        HeightFromWidth(height: { _ in tall }) {
            GeometryReader { geometry in
                let wide = geometry.size.width, names = wide * 0.6, end = CGPoint(x: wide - 30, y: tall / 2)
                ZStack(alignment: .topLeading) {
                    Canvas { context, _ in
                        for (index, strand) in strands.enumerated() {
                            let y = step * (CGFloat(index) + 0.5), slot = (CGFloat(index) / CGFloat(max(strands.count - 1, 1)) - 0.5) * 26
                            var path = Path(); path.move(to: CGPoint(x: names + 6, y: y))
                            path.addCurve(to: CGPoint(x: end.x, y: end.y + slot), control1: CGPoint(x: names + (wide - names) * 0.45, y: y), control2: CGPoint(x: names + (wide - names) * 0.34, y: end.y + slot))
                            context.stroke(path, with: .color(FigurePaint.color(strand.paint).opacity(0.9)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                            context.fill(Path(ellipseIn: CGRect(x: names + 2, y: y - 4, width: 8, height: 8)), with: .color(FigurePaint.color(strand.paint)))
                        }
                        // What the strands become: one rope, bound.
                        for turn in 0 ..< 3 {
                            let x = end.x - 2 + CGFloat(turn) * 8
                            context.fill(Path(roundedRect: CGRect(x: x, y: end.y - 17, width: 5, height: 34), cornerRadius: 2.5), with: .color(FigurePaint.color(2)))
                        }
                        context.draw(Text(verbatim: "one\ncase").font(.system(size: 11, weight: .heavy)).foregroundColor(.primary), at: CGPoint(x: end.x + 8, y: end.y + 34))
                    }
                    .accessibilityHidden(true)
                    ForEach(strands.indices, id: \.self) { index in
                        Button { doors.open(strands[index].id) } label: {
                            Text(verbatim: strands[index].title).font(.caption.weight(.semibold)).foregroundStyle(Color.primary)
                                .lineLimit(1).minimumScaleFactor(0.55)
                                .frame(width: names - 4, height: step, alignment: .trailing).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain).offset(y: step * CGFloat(index))
                    }
                }
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .environment(\.layoutDirection, .leftToRight)
    }
}

// MARK: - The run of dominoes

/// Seven dominoes to push over, one after another: a tap knocks down every one before it and says what the next
/// one claims.
struct DominoRun: View {
    @Environment(\.figureDoors) private var doors
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var at = 1

    static let claims: [(claim: String, why: String, page: String)] = [
        ("Things exist that did not have to exist.", "You are one of them. Nothing you see explains its own existence.", "DominoRealityView"),
        ("So something exists that depends on nothing.", "A chain of borrowed things, however long, never explains why there is anything at all.", "DominoRealityView"),
        ("That source chose, so it knows and wills.", "It brought about this universe out of countless possible ones, and choosing is what a will does.", "DominoCreatorView"),
        ("There is only one.", "Two ultimate beings would limit each other, or could not be told apart.", "DominoOneView"),
        ("A Creator who made us ask why may be expected to answer.", "The world is full of claims that He did speak.", "DominoRevelationView"),
        ("Test the claims by one fair standard.", "A creed that holds together, a message for everyone, a messenger who can be examined, a book that was kept.", "DominoTestView"),
        ("Islam is what they fall on.", "Worship the One who made you, as His last Messenger taught.", "DominoIslamView"),
    ]

    var body: some View {
        let claim = Self.claims[at - 1]
        VStack(alignment: .leading, spacing: 12) {
            DominoInk(run: Double(at - 1), here: [at])
                .overlay {
                    HStack(spacing: 0) {
                        ForEach(1 ... 7, id: \.self) { index in
                            Button { push(to: index) } label: { Color.clear.contentShape(Rectangle()) }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text(verbatim: "Domino \(index), \(FigureDominoes.names[index - 1])"))
                                .accessibilityAddTraits(index == at ? .isSelected : [])
                        }
                    }
                }
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: "\(at). \(claim.claim)").font(.subheadline.weight(.bold))
                Text(verbatim: claim.why).font(.caption).foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 10) {
                DoorCapsule(title: "Read the chapter", symbol: "book") { doors.open(claim.page) }
                DoorCapsule(title: at == 7 ? "Start again" : "Push", symbol: at == 7 ? "arrow.counterclockwise" : "hand.tap") { push(to: at == 7 ? 1 : at + 1) }
            }
        }
    }

    private func push(to index: Int) {
        guard index != at else { return }
        Settings.shared.hapticFeedback()
        withAnimation(still ? nil : .easeIn(duration: 0.32 + 0.12 * Double(abs(index - at)))) { at = index }
    }
}

/// A small capsule under a drawing: what to read next, or what to do with it.
struct DoorCapsule: View {
    @Environment(\.appearance) private var appearance
    let title: String
    let symbol: String
    let act: () -> Void

    var body: some View {
        Button(action: act) {
            // Not a `Label`: in a list's row it gives its icon a column of its own, and squeezed the words out.
            HStack(spacing: 6) { Image(systemName: symbol).accessibilityHidden(true); Text(verbatim: title).lineLimit(1).fixedSize() }
                .font(.caption.weight(.semibold)).foregroundStyle(appearance.accent)
                .padding(.horizontal, 12).frame(minHeight: 32)
                .background(Capsule().fill(appearance.accent.opacity(0.14))).contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - From the galaxies to the sea floor

/// The miracles of the Quran set where each one happens: from the threads of galaxies down through the air, over the
/// mountains and the fields, and on under the ground and the sea.
struct SkyToSea: View {
    @Environment(\.figureDoors) private var doors

    private struct Stop { let slug: String, name: String, x: Double, y: Double }
    /// On a canvas 320 wide and `tall` high; `x` is where the name's middle stands.
    private static let tall = 1180.0
    private static let stops: [Stop] = [
        .init(slug: "galaxy_filaments", name: "Threads of galaxies", x: 92, y: 34), .init(slug: "big_bang_crunch", name: "The Big Bang", x: 236, y: 58), .init(slug: "expanding_universe", name: "An expanding universe", x: 100, y: 92), .init(slug: "primordial_smoke", name: "Smoke before the stars", x: 212, y: 124), .init(slug: "stars", name: "Where the stars were", x: 98, y: 160),
        .init(slug: "moonlight", name: "Moonlight", x: 246, y: 200), .init(slug: "magnetosphere", name: "The magnetic shield", x: 96, y: 238), .init(slug: "atmosphere", name: "The roof of air", x: 230, y: 276), .init(slug: "atmospheric_pressure", name: "Thin air", x: 74, y: 316),
        .init(slug: "clouds_weight", name: "The weight of clouds", x: 214, y: 360), .init(slug: "water_cycle", name: "Sun, cloud and rain", x: 92, y: 398), .init(slug: "cloud_seeding", name: "Winds that seed", x: 232, y: 436), .init(slug: "flash_blindness", name: "Lightning", x: 70, y: 468),
        .init(slug: "freshwater", name: "Fresh water on high", x: 96, y: 536), .init(slug: "minerals", name: "Streaked mountains", x: 232, y: 566), .init(slug: "mountains", name: "Mountains with roots", x: 98, y: 604),
        .init(slug: "gardens", name: "Gardens of joy", x: 236, y: 644), .init(slug: "pollination", name: "Pollen on the wind", x: 90, y: 676), .init(slug: "honey", name: "Honey", x: 262, y: 700), .init(slug: "plant_stress", name: "Leaves gone yellow", x: 92, y: 732),
        .init(slug: "soil_expansion", name: "Soil that swells", x: 74, y: 790), .init(slug: "sinkhole", name: "Sinkholes", x: 62, y: 834), .init(slug: "porous_rocks", name: "Water in rock", x: 70, y: 880), .init(slug: "coal", name: "Stones that burn", x: 74, y: 930), .init(slug: "fault_lines", name: "The cracked earth", x: 78, y: 986), .init(slug: "earthquake", name: "Earthquakes", x: 68, y: 1050),
        .init(slug: "halocline", name: "Two seas", x: 244, y: 836), .init(slug: "internal_waves", name: "Waves beneath waves", x: 226, y: 926), .init(slug: "photic_zone", name: "Where light ends", x: 234, y: 1046),
    ]

    var body: some View {
        HeightFromWidth(height: { $0 * Self.tall / 320 }) {
            GeometryReader { geometry in
                let unit = geometry.size.width / 320
                ZStack {
                    Canvas { context, _ in
                        var inner = context; inner.scaleBy(x: unit, y: unit); Self.paint(ScenePainter(c: inner))
                    }
                    .accessibilityHidden(true)
                    ForEach(Self.stops, id: \.slug) { stop in
                        Button { doors.open("Miracle-" + stop.slug) } label: {
                            Text(verbatim: stop.name).font(.caption.weight(.bold)).foregroundStyle(.white).lineLimit(1).fixedSize()
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .background(Capsule().fill(Color.black.opacity(0.42))).overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 0.7))
                                .contentShape(Capsule().inset(by: -4))
                        }
                        .buttonStyle(.plain).position(x: stop.x * unit, y: stop.y * unit)
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .frame(maxWidth: 460).frame(maxWidth: .infinity)
        .environment(\.layoutDirection, .leftToRight)
    }

    static var slugs: [String] { stops.map(\.slug) }

    private static func paint(_ s: ScenePainter) {
        func band(_ from: Double, _ to: Double, _ colors: [UInt32]) { s.rect(0, from, 320, to - from + 0.6, s.down(colors, from, to)) }
        band(0, 640, [0x04050f, 0x0a1030, 0x122050, 0x24488a, 0x5f98c4, 0xa6ccdc, 0xe0ebd8, 0xf0ecd0]); s.stars(420, seed: 77, to: 300)
        // Galaxies, threaded.
        var dice = SceneDice(19), soft = s.c; soft.addFilter(.blur(radius: 5)); let knots = [(20.0, 20.0), (80, 64), (150, 30), (196, 88), (262, 26), (300, 84), (140, 110), (40, 124)]
        for index in 1 ..< knots.count { let a = knots[index - 1], b = knots[index]; soft.stroke(s.outline([a, b], closed: false), with: .color(.paint(index % 2 == 0 ? 0xb06bd0 : 0x5a7fe0, 0.45)), lineWidth: 5); for _ in 0 ..< 34 { let t = dice.next(), x = a.0 + (b.0 - a.0) * t + dice.next(-6...6), y = a.1 + (b.1 - a.1) * t + dice.next(-6...6), r = dice.next(0.3...1); s.c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(.paint(0xfff0d8, 0.9))) } }
        for knot in knots { s.glow(knot.0, knot.1, 12, 0xffe2b8, 0.8) }
        s.star(196, 160, 3); s.star(286, 150, 2); s.star(30, 196, 2.4, 0xffc9a0); s.moon(292, 172, 13, lit: 0.5)
        // The shield, and stones burning on the air.
        for (index, y) in [226.0, 234, 242].enumerated() { var arc = Path(); arc.move(to: s.p(-10, y + 26)); arc.addQuadCurve(to: s.p(330, y + 26), control: s.p(160, y - 22)); s.c.stroke(arc, with: .color(.paint(0x7fd6ea, 0.5 - Double(index) * 0.12)), lineWidth: 1.5) }
        for (x, y, l) in [(156.0, 268.0, 22.0), (180, 288, 16), (128, 292, 18)] { s.c.stroke(s.outline([(x, y), (x - l, y + l)], closed: false), with: .linearGradient(Gradient(colors: [.paint(0xffb45a, 0), .paint(0xffe9b0)]), startPoint: s.p(x, y), endPoint: s.p(x - l, y + l)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round)) }
        // Weather.
        s.sun(40, 356, 11); for (x, y, w, hue, seed) in [(120.0, 366.0, 170.0, 0xffffff as UInt32, 3), (-20, 432, 150, 0xe6eef0, 8), (150, 440, 190, 0x8a9cab, 5), (170, 424, 130, 0xc9d4da, 9)] { s.cloud(x, y, w, hue, 0.94, seed: seed, tall: 0.14) }
        for _ in 0 ..< 70 { let x = dice.next(170...320), y = dice.next(458...506); s.line(x, y, x - 3, y + 10, 0x2f6a94, 0.9, 0.6) }
        let bolt: [(Double, Double)] = [(140, 452), (130, 476), (139, 477), (124, 508)]; s.glow(132, 480, 30, 0xfff3c0, 0.8); s.c.stroke(s.outline(bolt, closed: false), with: .color(.paint(0xfff6d2)), style: StrokeStyle(lineWidth: 2.4, lineJoin: .round))
        // Mountains, then the field.
        s.shape([(0, 590), (0, 548), (34, 520), (60, 540), (104, 486), (128, 512), (160, 474), (196, 520), (228, 496), (262, 534), (292, 512), (320, 540), (320, 660), (0, 660)], s.down([0x9d93a0, 0x8a7468, 0x7a8a52], 474, 640))
        for (x, y) in [(104.0, 486.0), (160, 474), (228, 496), (292, 512), (34, 520)] { s.shape([(x, y), (x + 13, y + 17), (x + 4, y + 14), (x - 2, y + 20), (x - 6, y + 13), (x - 13, y + 17)], .color(.paint(0xffffff, 0.95))) }
        for (y, hue) in [(556.0, 0xb0604a as UInt32), (566, 0xe0b684), (576, 0x7d4a44)] { s.c.stroke(s.outline([(170, y + 16), (214, y - 4), (262, y + 6), (320, y - 8)], closed: false), with: .color(.paint(hue, 0.55)), style: StrokeStyle(lineWidth: 6, lineJoin: .round)) }
        band(622, 760, [0x8fb458, 0x5d8f3c, 0x3f6f2c]); for (x, y, h) in [(28.0, 652.0, 40.0), (180, 652, 34), (300, 676, 46), (178, 716, 40)] { s.tree(x, y, h, leaf: 0x3f6f2f, light: 0x93bb55, seed: Int(x)) }
        for _ in 0 ..< 150 { let x = dice.next(0...320), y = dice.next(664...748), r = dice.next(1...2.6); s.c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(.paint([0xe2574c, 0xf4c542, 0xffffff, 0xb06bd0][Int(dice.next() * 4) % 4], 0.95))) }
        // The ground cut open on the left, the sea on the right.
        s.rect(0, 760, 320, 440, s.down([0x3f9bb0, 0x17608c, 0x0a2c58, 0x030a1c, 0x01040c], 760, 1180))
        for index in 0 ..< 5 { let x = 176 + Double(index) * 30; s.shape([(x, 762), (x + 8, 762), (x + 26, 900), (x + 4, 900)], .linearGradient(Gradient(colors: [.paint(0xe6fbf6, 0.32), .paint(0xe6fbf6, 0)]), startPoint: s.p(0, 762), endPoint: s.p(0, 900))) }
        for (y, rise, hue, alpha) in [(766.0, 5.0, 0xffffff as UInt32, 0.95), (880, 9, 0xbfeef0, 0.6), (956, 12, 0x8fc4e0, 0.45), (1010, 12, 0x6f9ac8, 0.35)] { var line = Path(), x = 120.0; line.move(to: s.p(x, y)); while x < 330 { line.addQuadCurve(to: s.p(x + 22, y), control: s.p(x + 11, y - rise)); line.addQuadCurve(to: s.p(x + 44, y), control: s.p(x + 33, y + rise)); x += 44 }; s.c.stroke(line, with: .color(.paint(hue, alpha)), lineWidth: 1.7) }
        let shore: [(Double, Double)] = [(0, 756), (168, 756), (150, 800), (156, 870), (138, 960), (146, 1050), (120, 1180), (0, 1180)]; var land = s; land.c.clip(to: s.outline(shore))
        for (from, to, colors) in [(752.0, 812.0, [0x6b4a30, 0x8a6240] as [UInt32]), (812, 906, [0xc9b896, 0xa8926e]), (906, 962, [0x2c2628, 0x3f3634]), (962, 1080, [0xa87a58, 0x7d5640]), (1080, 1180, [0xb0502c, 0xe0803a])] { land.rect(0, from, 200, to - from + 1, s.down(colors, from, to)) }
        for _ in 0 ..< 60 { let x = dice.next(0...160), y = dice.next(850...904); land.c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 5, height: 3.4)), with: .color(.paint(0x3f8fb4, 0.75))) }
        for (a, b) in [((36.0, 962.0), (72.0, 1080.0)), ((118, 966), (96, 1076))] { land.line(a.0, a.1, b.0, b.1, 0x1c1210, 2.4, 0.8) }; s.c.stroke(s.outline(shore, closed: false), with: .color(.paint(0x2a1c14, 0.5)), lineWidth: 1.6)
    }
}

// MARK: - How long each took

/// The prophecies whose event can be dated, by how long it took: a line for each, on a scale where each step is ten
/// times as long.
struct ProphecyLag: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.figureDoors) private var doors
    @ScaledMetric(relativeTo: .caption) private var line: CGFloat = 30

    struct Item { let id: String, name: String, days: Double, says: String }
    private static let year = 354.0
    static let items: [Item] = [
        .init(id: "mutah-martyrs", name: "Three deaths at Muʾtah", days: 1, says: "the same day"), .init(id: "najashi", name: "The Negus has died", days: 1, says: "the same day"),
        .init(id: "badr-places", name: "Where each would fall at Badr", days: 1.4, says: "the next day"), .init(id: "khaybar-banner", name: "Tomorrow, at Khaybar", days: 1.4, says: "the next day"),
        .init(id: "farewell-hajj", name: "I may not perform Ḥajj again", days: 90, says: "3 months"), .init(id: "fatimah-first", name: "Fāṭimah, the first to follow", days: 177, says: "6 months"),
        .init(id: "enter-masjid-haram", name: "You will enter the Mosque", days: year, says: "a year"), .init(id: "two-bracelets", name: "The two liars", days: year * 1.7, says: "within 2 years"),
        .init(id: "byzantines", name: "The Romans will win", days: year * 9, says: "within 9 years"), .init(id: "return-to-makkah", name: "Brought back to Makkah", days: year * 8, says: "8 years"), .init(id: "abu-lahab", name: "Abū Lahab", days: year * 10, says: "10 years"),
        .init(id: "longest-arm", name: "The longest arm", days: year * 10.5, says: "about 10 years"), .init(id: "trench-rock", name: "The cities of Chosroes", days: year * 11, says: "about 11 years"),
        .init(id: "umm-haram-sea", name: "The first fleet", days: year * 21, says: "about 20 years"), .init(id: "uhud-martyrs", name: "Two martyrs on Uḥud", days: year * 29, says: "about 30 years"), .init(id: "hasan-reconciles", name: "Al-Ḥasan’s peace", days: year * 32, says: "about 30 years"), .init(id: "ammar-killed", name: "ʿAmmār", days: year * 36, says: "36 years"),
        .init(id: "thaqif-liar", name: "The destroyer of Thaqīf", days: year * 62, says: "about 60 years"), .init(id: "turks-mongols", name: "Faces like shields", days: year * 610, says: "about 600 years"), .init(id: "fire-hijaz", name: "The fire of the Ḥijāz", days: year * 645, says: "about 640 years"), .init(id: "shepherds-buildings", name: "The herders’ towers", days: year * 1400, says: "1,400 years"),
    ].sorted { $0.days < $1.days }

    private static let ticks: [(days: Double, says: String)] = [(1, "day"), (29.5, "month"), (year, "year"), (year * 10, "10"), (year * 100, "100"), (year * 1000, "1,000 years")]

    var body: some View {
        let items = Self.items, step = line, tall = step * CGFloat(items.count)
        VStack(spacing: 4) {
            HeightFromWidth(height: { _ in tall }) {
                GeometryReader { geometry in
                    ZStack(alignment: .topLeading) {
                        Canvas { context, size in
                            for tick in Self.ticks {
                                var rule = Path(); let x = Self.place(tick.days, size.width); rule.move(to: CGPoint(x: x, y: 0)); rule.addLine(to: CGPoint(x: x, y: size.height)); context.stroke(rule, with: .color(.primary.opacity(0.1)), lineWidth: 1)
                            }
                            for (index, item) in items.enumerated() {
                                let y = step * (CGFloat(index) + 1) - 7, x = Self.place(item.days, size.width), hue = appearance.accent
                                var path = Path(); path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: x, y: y)); context.stroke(path, with: .linearGradient(Gradient(colors: [hue.opacity(0.2), hue]), startPoint: .zero, endPoint: CGPoint(x: x, y: 0)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                context.fill(Path(ellipseIn: CGRect(x: x - 5, y: y - 5, width: 10, height: 10)), with: .color(hue))
                            }
                        }
                        .accessibilityHidden(true)
                        ForEach(items.indices, id: \.self) { index in
                            Button { doors.open("Prophecy-" + items[index].id) } label: {
                                (Text(verbatim: items[index].name).fontWeight(.semibold).foregroundColor(.primary) + Text(verbatim: "  " + items[index].says).foregroundColor(.secondary))
                                    .font(.caption).lineLimit(1).minimumScaleFactor(0.6)
                                    .frame(width: geometry.size.width, height: step, alignment: .topLeading).padding(.top, 1).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).frame(height: step).offset(y: step * CGFloat(index))
                        }
                    }
                }
            }
            GeometryReader { geometry in
                ForEach(Self.ticks.indices, id: \.self) { index in
                    Text(verbatim: Self.ticks[index].says).font(.caption2).foregroundStyle(.secondary).fixedSize()
                        .position(x: min(max(Self.place(Self.ticks[index].days, geometry.size.width), 10), geometry.size.width - 28), y: 8)
                }
            }
            .frame(height: 16).dynamicTypeSize(...DynamicTypeSize.large).accessibilityHidden(true)
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private static func place(_ days: Double, _ width: CGFloat) -> CGFloat { 8 + (width - 16) * CGFloat(log10(max(days, 1)) / log10(year * 1500)) }
}

// MARK: - The fields

/// How many miracles each field of the library holds.
struct MiracleFields: View {
    @State private var counts = MiracleFields.kept.ifMade(0) ?? []

    /// Kept for the session (`StatsCount`), and counted ahead of the page by its door.
    private static let kept = StatsCount<Int, [(MiracleCategory, Int)]>()

    static func warm() async { _ = await counted(.utility) }

    private static func counted(_ priority: TaskPriority) async -> [(MiracleCategory, Int)] {
        await kept.counted(0, priority: priority) {
            guard let library = MiraclesStore.shared.library() else { return [] }
            return MiracleCategory.allCases.map { ($0, library.count(in: $0)) }.filter { $0.1 > 0 }.sorted { $0.1 > $1.1 }
        }
    }

    var body: some View {
        ZStack {
            if !counts.isEmpty {
                FigureBarsView(bars: FigureBars(bars: counts.enumerated().map { index, item in .init(item.0.title, Double(item.1), "\(item.1)", index) }))
            }
        }
        .frame(maxWidth: .infinity, minHeight: 40)
        .task {
            guard counts.isEmpty else { return }
            counts = await Self.counted(.userInitiated)
        }
    }
}
#endif
