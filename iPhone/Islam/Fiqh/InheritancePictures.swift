import SwiftUI

#if os(iOS)
// "Inheritance in Pictures" (Abu, 2026-12-16: "artwork graphics diagrams charts ... then tools"): the family
// as a tree that divides an estate as relatives are tapped, the six shares and who may take each, what
// happens when the shares do not come to a whole, and what is paid before any of it. Every figure in the
// tree comes from `Faraid.distribute`, the calculator's own division.

extension FaraidHeir {
    /// One colour a relative keeps through the page. Relatives who can never inherit together share one.
    func pictureColor(in counts: [FaraidHeir: Int]) -> Color {
        switch self {
        case .husband, .wives: return DataPalette.categorical(4)
        case .father, .grandfather: return DataPalette.categorical(0)
        case .mother, .maternalGrandmother, .paternalGrandmother: return DataPalette.categorical(2)
        case .sons, .grandsons: return DataPalette.categorical(1)
        case .daughters, .maternalSiblings: return DataPalette.categorical(3)
        case .granddaughters: return DataPalette.categorical(6)
        case .fullSisters: return DataPalette.categorical(7)
        case .paternalSisters: return DataPalette.categorical((counts[.fullSisters] ?? 0) > 0 ? 6 : 7)
        default: return DataPalette.categorical(5)
        }
    }
}

// MARK: - The family

/// A family with a lesson in it, for the tree to open on.
private struct FamilyExample: Identifiable {
    let id: Int
    let title: String
    let counts: [FaraidHeir: Int]
    let words: String
    var source: (String, String)?

    static let all: [FamilyExample] = [
        FamilyExample(id: 0, title: String(localized: "A wife, a son and a daughter"), counts: [.wives: 1, .sons: 1, .daughters: 1],
                      words: String(localized: "After the wife's eighth, the son takes two parts and the daughter one.")),
        FamilyExample(id: 1, title: String(localized: "A husband and both parents"), counts: [.husband: 1, .father: 1, .mother: 1],
                      words: String(localized: "The mother takes a third of what is left after the husband's share, so the father has twice her share. ‘Umar judged it so.")),
        FamilyExample(id: 2, title: String(localized: "A daughter, a son's daughter and a sister"), counts: [.daughters: 1, .granddaughters: 1, .fullSisters: 1],
                      words: String(localized: "A half, a sixth, and the rest to the sister. Ibn Mas‘ud gave it as the Prophet ﷺ had judged it."), source: ("bukhari:6736", "Bukhārī 6736")),
        FamilyExample(id: 3, title: String(localized: "A wife, two daughters and both parents"), counts: [.wives: 1, .daughters: 2, .father: 1, .mother: 1],
                      words: String(localized: "The shares come to more than the whole, so all of them shrink together and the wife's eighth becomes a ninth.")),
        FamilyExample(id: 4, title: String(localized: "A mother and a daughter"), counts: [.mother: 1, .daughters: 1],
                      words: String(localized: "A sixth and a half leave a third over. With no one else to take it, it goes back to the two of them.")),
        FamilyExample(id: 5, title: String(localized: "A father and a brother"), counts: [.father: 1, .fullBrothers: 1],
                      words: String(localized: "The father shuts the brother out and takes everything.")),
    ]
}

/// The relatives round the one who died, each a tile that fills as far as its share. A tap on an empty
/// tile brings that relative into the family, and a tap on one already there tells why it gets what it
/// gets. The half-siblings hang from the parent they share with the deceased.
private struct FamilyTree: View {
    @Binding var counts: [FaraidHeir: Int]
    @Binding var selected: FaraidHeir?
    let result: Faraid.Result

    /// Where each relative stands, in columns from the left and rows from the top.
    private static let places: [(heir: FaraidHeir, x: CGFloat, row: Int)] = [
        (.grandfather, 0.5, 0), (.paternalGrandmother, 1.5, 0), (.maternalGrandmother, 4.5, 0),
        (.father, 1, 1), (.mother, 4.5, 1),
        (.paternalBrothers, 0.5, 2), (.paternalSisters, 1.5, 2), (.fullBrothers, 2.5, 2), (.fullSisters, 3.5, 2), (.maternalSiblings, 4.5, 2),
        (.husband, 1.7, 3), (.wives, 4.3, 3),
        (.sons, 2, 4), (.daughters, 4, 4),
        (.grandsons, 1.4, 5), (.granddaughters, 2.6, 5),
    ]
    private static let tall: CGFloat = 58, gap: CGFloat = 24
    static let height = tall * 6 + gap * 5

    @Environment(\.appearance) private var appearance
    @Environment(\.layoutDirection) private var direction

    var body: some View {
        GeometryReader { geometry in
            let unit = min(geometry.size.width / 5, 92), left = (geometry.size.width - unit * 5) / 2
            let tile = CGSize(width: unit - 6, height: Self.tall)
            let point = { (x: CGFloat, row: Int) -> CGPoint in
                CGPoint(x: left + (direction == .rightToLeft ? 5 - x : x) * unit, y: CGFloat(row) * (Self.tall + Self.gap) + Self.tall / 2)
            }
            ZStack {
                lines(point, side: tile.width / 2)
                    .stroke(Color.secondary.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
                    .accessibilityHidden(true)
                let deceased = String(localized: "The deceased")
                Text(deceased)
                    .font(.system(size: WordFit.size(deceased, from: 12, weight: .semibold, width: tile.width - 8), weight: .semibold))
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(.white)
                    .padding(4)
                    .frame(width: tile.width + 8, height: tile.height)
                    .background(Capsule().fill(appearance.accent))
                    .position(point(3, 3))
                ForEach(Self.places, id: \.heir) { place in
                    person(place.heir, size: tile).position(point(place.x, place.row))
                }
            }
        }
        .frame(height: Self.height)
        .environment(\.layoutDirection, .leftToRight)
    }

    private func person(_ heir: FaraidHeir, size: CGSize) -> some View {
        let count = counts[heir] ?? 0
        let award = result.awards.first { $0.heir == heir }
        let color = heir.pictureColor(in: counts), shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return Button {
            Settings.shared.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.3)) {
                if count == 0 { counts = Self.adding(heir, to: counts) }
                selected = heir
            }
        } label: {
            VStack(spacing: 1) {
                let name = Self.name(heir)
                Text(name)
                    .font(.system(size: WordFit.size(name, from: 11, weight: .medium, width: size.width - 6), weight: .medium))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.7)
                    .frame(maxHeight: .infinity)
                if let award {
                    Text(award.share.displayString.localizedDigits)
                        .font(.system(size: 14, weight: .bold)).monospacedDigit()
                        .minimumScaleFactor(0.6).lineLimit(1)
                } else {
                    Image(systemName: count > 0 ? "nosign" : "plus").font(.system(size: 12, weight: .semibold))
                }
            }
            .foregroundStyle(count > 0 ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
            .padding(.horizontal, 3).padding(.vertical, 5)
            .frame(width: size.width, height: size.height)
            .background(alignment: .bottom) {
                color.opacity(0.5).frame(height: size.height * CGFloat(award?.share.doubleValue ?? 0))
            }
            .background(Color.secondary.opacity(count > 0 ? 0.2 : 0.06))
            .clipShape(shape)
            .overlay {
                if selected == heir, count > 0 {
                    shape.strokeBorder(Color.primary, lineWidth: 2)
                } else if count > 0 {
                    shape.strokeBorder(award == nil ? Color.secondary.opacity(0.5) : color, lineWidth: 1.5)
                } else {
                    shape.strokeBorder(Color.secondary.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
            }
            .overlay(alignment: .topTrailing) {
                if count > 1 {
                    Text("\(count)").font(.system(size: 11, weight: .bold)).monospacedDigit()
                        .foregroundStyle(.white)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Capsule().fill(color))
                        .offset(x: 4, y: -6)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(count > 1 ? String(localized: "\(heir.title) (\(count))") : heir.title)
        .accessibilityValue(award.map { $0.share.displayString.localizedDigits } ?? (count > 0 ? String(localized: "Inherits nothing here") : String(localized: "Not in this family")))
        .accessibilityAddTraits(selected == heir && count > 0 ? .isSelected : [])
    }

    /// The name on a tile. Half-siblings go by the short word: the line above them leads to the parent they
    /// share, and the full name is in the rows below and what VoiceOver says.
    private static func name(_ heir: FaraidHeir) -> String {
        switch heir {
        case .paternalBrothers: return String(localized: "Half-brothers", comment: "A tile in the family tree, hanging from the father: the half-brothers who share the father. Short.")
        case .paternalSisters: return String(localized: "Half-sisters", comment: "A tile in the family tree, hanging from the father: the half-sisters who share the father. Short.")
        case .maternalSiblings: return String(localized: "Half-siblings", comment: "A tile in the family tree, hanging from the mother: the half-brothers and half-sisters who share the mother. Short.")
        default: return heir.title
        }
    }

    static func adding(_ heir: FaraidHeir, to counts: [FaraidHeir: Int]) -> [FaraidHeir: Int] {
        var next = counts
        next[heir] = 1
        if heir == .husband { next[.wives] = nil }
        if heir == .wives { next[.husband] = nil }
        return next
    }

    /// Couples joined across, children hung below the two of them, and half-siblings from one alone.
    private func lines(_ point: (CGFloat, Int) -> CGPoint, side: CGFloat) -> Path {
        var path = Path()
        let half = Self.tall / 2
        /// Edge to edge, so nothing is drawn behind a name.
        func across(_ from: (CGFloat, Int), _ to: (CGFloat, Int)) {
            let start = point(from.0, from.1), end = point(to.0, to.1), inward = start.x < end.x ? side : -side
            path.move(to: CGPoint(x: start.x + inward, y: start.y))
            path.addLine(to: CGPoint(x: end.x - inward, y: end.y))
        }
        /// From a spot on a row down to children on the row below, through one shared rail.
        func down(_ x: CGFloat, _ row: Int, startsAtTile: Bool, to children: [CGFloat]) {
            let start = point(x, row), rail = start.y + half + Self.gap / 2
            path.move(to: CGPoint(x: start.x, y: start.y + (startsAtTile ? half : 0)))
            path.addLine(to: CGPoint(x: start.x, y: rail))
            for child in children {
                let end = point(child, row + 1)
                path.move(to: CGPoint(x: start.x, y: rail))
                path.addLine(to: CGPoint(x: end.x, y: rail))
                path.addLine(to: CGPoint(x: end.x, y: end.y - half))
            }
        }
        across((0.5, 0), (1.5, 0))
        down(1, 0, startsAtTile: false, to: [1])
        down(4.5, 0, startsAtTile: true, to: [4.5])
        across((1, 1), (4.5, 1))
        down(1, 1, startsAtTile: true, to: [0.5, 1.5])
        down(3, 1, startsAtTile: false, to: [2.5, 3.5])
        down(4.5, 1, startsAtTile: true, to: [4.5])
        // Between the full brothers and the full sisters, down to the one who died.
        let start = point(3, 1), end = point(3, 3)
        path.move(to: CGPoint(x: start.x, y: start.y + half + Self.gap / 2))
        path.addLine(to: end)
        across((1.7, 3), (4.3, 3))
        down(3, 3, startsAtTile: true, to: [2, 4])
        down(2, 4, startsAtTile: true, to: [1.4, 2.6])
        return path
    }
}

private struct FamilyPicture: View {
    @Environment(\.appearance) private var appearance
    @State private var counts: [FaraidHeir: Int]
    @State private var selected: FaraidHeir?

    /// Opens on the calculator's own family when one is entered there, or on the first example.
    init(family: [FaraidHeir: Int]) {
        _counts = State(initialValue: family.isEmpty ? FamilyExample.all[0].counts : family)
    }

    var body: some View {
        let result = Faraid.distribute(counts: counts)
        let example = FamilyExample.all.first { $0.counts == counts.filter { $0.value > 0 } }
        VStack(alignment: .leading, spacing: 14) {
            Menu {
                ForEach(FamilyExample.all) { family in
                    Button(family.title) { open(family.counts) }
                }
                Button(role: .destructive) { open([:]) } label: { Label("Clear the Family", systemImage: "trash") }
            } label: {
                HStack(spacing: 7) {
                    Text(example?.title ?? String(localized: "Your own family")).font(.subheadline.weight(.semibold)).multilineTextAlignment(.leading)
                    Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.bold))
                }
                .foregroundStyle(appearance.accent)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(Capsule().fill(appearance.accent.opacity(0.13)))
            }
            .frame(maxWidth: .infinity)
            FamilyTree(counts: $counts, selected: $selected, result: result)
                .padding(.top, 2)
            if !result.isEmpty { split(result) }
            if let selected, (counts[selected] ?? 0) > 0 {
                FamilyMember(heir: selected, counts: $counts, selected: $selected, result: result)
            } else if let example {
                VStack(alignment: .leading, spacing: 4) {
                    Text(example.words.localizedDigits).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if let source = example.source { PictureSource(source.0, source.1) }
                }
            } else if result.didAwl || result.didRadd {
                Text(result.didAwl ? String(localized: "Shares reduced in proportion (‘awl)") : String(localized: "Surplus returned to the heirs (radd)"))
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private func open(_ family: [FaraidHeir: Int]) {
        Settings.shared.hapticFeedback()
        withAnimation(.easeInOut(duration: 0.3)) {
            counts = family
            selected = nil
        }
    }

    private func split(_ result: Faraid.Result) -> some View {
        var parts = result.awards.map { award in
            DataSplitBar.Part(id: award.heir.rawValue, value: award.share.doubleValue, color: award.heir.pictureColor(in: counts),
                              spoken: "\(award.heir.title) \(award.share.displayString.localizedDigits)")
        }
        if !result.unclaimed.isZero {
            parts.append(DataSplitBar.Part(id: "unassigned", value: result.unclaimed.doubleValue, color: Color.secondary.opacity(0.35),
                                           spoken: "\(String(localized: "Unassigned")) \(result.unclaimed.displayString.localizedDigits)"))
        }
        return DataSplitBar(parts: parts, height: 16) { part in
            guard let heir = FaraidHeir(rawValue: part.id) else { return }
            withAnimation(.easeInOut(duration: 0.2)) { selected = heir }
        }
    }

}

/// The relative tapped on the tree: the share and why, or who shuts them out, and how many there are.
private struct FamilyMember: View {
    let heir: FaraidHeir
    @Binding var counts: [FaraidHeir: Int]
    @Binding var selected: FaraidHeir?
    let result: Faraid.Result

    var body: some View {
        let count = counts[heir] ?? 0, award = result.awards.first { $0.heir == heir }
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(heir.title).font(.headline)
                Spacer(minLength: 8)
                if let award {
                    Text(award.share.displayString.localizedDigits).font(.headline).monospacedDigit()
                    Text(award.share.doubleValue.formatted(.percent.precision(.fractionLength(0 ... 1)))).font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                }
            }
            Text((award?.basis ?? result.blocked.first { $0.heir == heir }?.reason ?? "").localizedDigits)
                .font(.subheadline).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if heir.isSingular {
                Button(role: .destructive) { change(heir, to: 0) } label: { Label("Take Out of the Family", systemImage: "minus.circle") }
                    .font(.subheadline)
                    .buttonStyle(.borderless)
                    .padding(.top, 2)
            } else {
                Stepper(value: Binding(get: { count }, set: { change(heir, to: $0) }), in: 0 ... heir.maximum) {
                    Text("How many: \(count)").font(.subheadline).monospacedDigit()
                }
            }
        }
        .padding(12)
        .background(heir.pictureColor(in: counts).opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func change(_ heir: FaraidHeir, to value: Int) {
        Settings.shared.hapticFeedback()
        withAnimation(.easeInOut(duration: 0.3)) {
            counts[heir] = value > 0 ? value : nil
            if value == 0 { selected = nil }
        }
    }
}

/// The tree on the calculator itself, over the family entered there: each share stands on its relative, and
/// a relative who is shut out is grey. A tap adds one, so the page can be filled in from here too.
struct CalculatorFamilyTree: View {
    @Binding var counts: [FaraidHeir: Int]
    let result: Faraid.Result
    @State private var selected: FaraidHeir?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FamilyTree(counts: $counts, selected: $selected, result: result)
            if let selected, (counts[selected] ?? 0) > 0 {
                FamilyMember(heir: selected, counts: $counts, selected: $selected, result: result)
            } else {
                Text("Tap a relative to add them, and the estate divides itself again")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 6)
    }
}

// MARK: - The six shares

/// A whole with one share of it filled.
private struct SharePie: View {
    let share: Fraction
    var color: Color

    var body: some View {
        Canvas { context, size in
            let box = CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1), middle = CGPoint(x: size.width / 2, y: size.height / 2)
            context.fill(Path(ellipseIn: box), with: .color(color.opacity(0.18)))
            var slice = Path()
            slice.move(to: middle)
            slice.addArc(center: middle, radius: box.width / 2, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * share.doubleValue), clockwise: false)
            slice.closeSubpath()
            context.fill(slice, with: .color(color))
            context.stroke(Path(ellipseIn: box), with: .color(color.opacity(0.6)), lineWidth: 1)
        }
    }
}

/// Every relative with a fixed share against the six shares the Quran names. A lit square means the
/// relative can take that share, in the colour of where it is set, and a tap on it says when.
struct FixedShares: View {
    enum Ground: Int, CaseIterable {
        case children, spouses, sisters, agreed

        var color: Color { DataPalette.categorical([0, 1, 2, 6][rawValue]) }
        var title: String {
            switch self {
            case .children: return String(localized: "Quran 4:11").localizedDigits
            case .spouses: return String(localized: "Quran 4:12").localizedDigits
            case .sisters: return String(localized: "Quran 4:176").localizedDigits
            case .agreed: return String(localized: "The Sunnah and agreement")
            }
        }
        var key: String? { [0: "quran:4:11", 1: "quran:4:12", 2: "quran:4:176"][rawValue] }
    }
    struct Claim { let share: Int; let ground: Ground; let when: String }
    struct Row { let name: String; let claims: [Claim] }

    static let shares: [Fraction] = [Fraction(1, 2), Fraction(1, 4), Fraction(1, 8), Fraction(2, 3), Fraction(1, 3), Fraction(1, 6)]
    /// The view the calculator follows (Abu Bakr's), which its own notes set beside Zayd's.
    private static var besideGrandfather: String {
        String(localized: "The father's father shuts her out too, on the view the calculator follows.")
    }
    static let rows: [Row] = [
        Row(name: String(localized: "Husband"), claims: [Claim(share: 0, ground: .spouses, when: String(localized: "When she left no child")),
                                                        Claim(share: 1, ground: .spouses, when: String(localized: "When she left a child"))]),
        Row(name: String(localized: "Wives"), claims: [Claim(share: 1, ground: .spouses, when: String(localized: "When he left no child, shared if there are several")),
                                                      Claim(share: 2, ground: .spouses, when: String(localized: "When he left a child, shared if there are several"))]),
        Row(name: String(localized: "Father"), claims: [Claim(share: 5, ground: .children, when: String(localized: "When there is a child"))]),
        Row(name: String(localized: "Mother"), claims: [Claim(share: 4, ground: .children, when: String(localized: "When there is no child and fewer than two siblings") + ". " + String(localized: "Beside a husband or wife and the father, it is a third of what the husband or wife leaves.")),
                                                       Claim(share: 5, ground: .children, when: String(localized: "When there is a child, or two siblings or more"))]),
        Row(name: String(localized: "Father's father"), claims: [Claim(share: 5, ground: .agreed, when: String(localized: "When there is a child and the father has died"))]),
        Row(name: String(localized: "Grandmother"), claims: [Claim(share: 5, ground: .agreed, when: String(localized: "When the mother has died, shared if there are two"))]),
        Row(name: String(localized: "Daughters"), claims: [Claim(share: 0, ground: .children, when: String(localized: "One alone, with no son")),
                                                          Claim(share: 3, ground: .children, when: String(localized: "Two or more, with no son"))]),
        Row(name: String(localized: "Son's daughters"), claims: [Claim(share: 0, ground: .agreed, when: String(localized: "One alone, with no child and no son's son")),
                                                                Claim(share: 3, ground: .agreed, when: String(localized: "Two or more, with no child and no son's son")),
                                                                Claim(share: 5, ground: .agreed, when: String(localized: "Beside one daughter, completing two thirds (Bukhari 6736)"))]),
        Row(name: String(localized: "Full sisters"), claims: [Claim(share: 0, ground: .sisters, when: String(localized: "One alone, with no child, no father and no brother") + ". " + besideGrandfather),
                                                             Claim(share: 3, ground: .sisters, when: String(localized: "Two or more, with no child, no father and no brother") + ". " + besideGrandfather)]),
        Row(name: String(localized: "Paternal half-sisters"), claims: [Claim(share: 0, ground: .sisters, when: String(localized: "One alone, when there are no full siblings either")),
                                                                      Claim(share: 3, ground: .sisters, when: String(localized: "Two or more, when there are no full siblings either")),
                                                                      Claim(share: 5, ground: .agreed, when: String(localized: "Beside one full sister, completing two thirds"))]),
        Row(name: String(localized: "Maternal half-siblings"), claims: [Claim(share: 5, ground: .spouses, when: String(localized: "One alone, with no child, no father and no father's father")),
                                                                       Claim(share: 4, ground: .spouses, when: String(localized: "Two or more, brothers and sisters alike, with no child, no father and no father's father"))]),
    ]

    @Environment(\.appearance) private var appearance
    @State private var picked: (row: Int, share: Int) = (3, 4)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(spacing: 5) {
                HStack(alignment: .bottom, spacing: 4) {
                    Color.clear.frame(height: 1).frame(maxWidth: .infinity)
                    ForEach(Self.shares.indices, id: \.self) { index in
                        VStack(spacing: 3) {
                            SharePie(share: Self.shares[index], color: picked.share == index ? appearance.accent : .secondary).frame(width: 22, height: 22)
                            Text(Self.shares[index].displayString.localizedDigits).font(.system(size: 12, weight: .semibold)).monospacedDigit()
                                .foregroundStyle(picked.share == index ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                        }
                        .frame(width: 34)
                    }
                }
                .accessibilityHidden(true)
                ForEach(Self.rows.indices, id: \.self) { index in row(index) }
            }
            FlowLegend(names: Ground.allCases.map { ($0.title, $0.color) })
            if let claim = Self.rows[picked.row].claims.first(where: { $0.share == picked.share }) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: "\(Self.rows[picked.row].name): \(Self.shares[claim.share].displayString.localizedDigits)".interfaceParagraph).font(.headline).monospacedDigit()
                    Text(claim.when.localizedDigits).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if let key = claim.ground.key { PictureSource(key, claim.ground.title) }
                }
            }
        }
    }

    private func row(_ index: Int) -> some View {
        let heir = Self.rows[index]
        return HStack(spacing: 4) {
            Text(heir.name)
                .font(.footnote.weight(picked.row == index ? .semibold : .regular))
                .lineLimit(2).minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity, alignment: .leading)
            ForEach(Self.shares.indices, id: \.self) { share in
                if let claim = heir.claims.first(where: { $0.share == share }) {
                    Button {
                        Settings.shared.hapticFeedback()
                        withAnimation(.easeInOut(duration: 0.2)) { picked = (index, share) }
                    } label: {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(claim.ground.color)
                            .overlay { if picked == (index, share) { RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.primary, lineWidth: 2.5) } }
                            .frame(width: 34, height: 30)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(heir.name), \(Self.shares[share].displayString.localizedDigits), \(claim.when)")
                } else {
                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.secondary.opacity(0.1)).frame(width: 34, height: 30)
                        .accessibilityHidden(true)
                }
            }
        }
    }
}

// MARK: - When the shares do not come to a whole

/// The fixed shares laid end to end against the estate, as the verses give them and as they are paid:
/// shrunk together when they run past it, grown together when they fall short and nobody takes the rest.
private struct SharesThatMustFit: View {
    private struct Case { let title: String; let counts: [FaraidHeir: Int]; let written: [(FaraidHeir, Fraction)]; let words: String }

    private static let cases: [Case] = [
        Case(title: String(localized: "A husband and two sisters"), counts: [.husband: 1, .fullSisters: 2], written: [(.husband, Fraction(1, 2)), (.fullSisters, Fraction(2, 3))],
             words: String(localized: "3 parts and 4 parts out of 6 make 7, so the estate is cut into 7 and each keeps their number of parts.")),
        Case(title: String(localized: "A wife, two daughters and both parents"), counts: [.wives: 1, .daughters: 2, .father: 1, .mother: 1],
             written: [(.wives, Fraction(1, 8)), (.father, Fraction(1, 6)), (.mother, Fraction(1, 6)), (.daughters, Fraction(2, 3))],
             words: String(localized: "27 parts out of 24, so the estate is cut into 27. The wife's 3 parts were an eighth and are now a ninth.")),
        Case(title: String(localized: "A mother and a daughter"), counts: [.mother: 1, .daughters: 1], written: [(.mother, Fraction(1, 6)), (.daughters, Fraction(1, 2))],
             words: String(localized: "1 part and 3 parts out of 6 leave 2 over, so the estate is cut into 4 and nothing is left out.")),
    ]

    @State private var index = 0
    @State private var paid = false

    var body: some View {
        let chosen = Self.cases[index], result = Faraid.distribute(counts: chosen.counts)
        VStack(alignment: .leading, spacing: 14) {
            PicturePicker(title: chosen.title, options: Self.cases.indices.map { ($0, Self.cases[$0].title) },
                          selection: Binding(get: { index }, set: { new in withAnimation(.easeInOut(duration: 0.25)) { index = new; paid = false } }))
            Picker("The Shares", selection: $paid.animation(.easeInOut(duration: 0.5))) {
                Text("As Set").tag(false)
                Text("As Paid").tag(true)
            }
            .pickerStyle(.segmented)
            GeometryReader { geometry in
                // The estate takes 82% of the width, so a claim past its end still has room to show.
                let whole = geometry.size.width * 0.82
                // What runs past the estate's end: the last label keeps to this side of the line.
                let past = paid ? 0 : max(CGFloat(chosen.written.reduce(0) { $0 + $1.1.doubleValue }) - 1, 0) * whole
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.secondary.opacity(0.14)).frame(width: whole, height: 54)
                    HStack(spacing: 0) {
                        ForEach(chosen.written, id: \.0) { heir, set in
                            let share = paid ? (result.awards.first { $0.heir == heir }?.share ?? set) : set
                            VStack(spacing: 0) {
                                Text(share.displayString.localizedDigits).font(.system(size: 15, weight: .bold)).monospacedDigit()
                                Text(heir.title).font(.system(size: 10, weight: .semibold))
                            }
                            .lineLimit(1).minimumScaleFactor(0.6)
                            .foregroundStyle(Color.black.opacity(0.8))
                            .padding(.horizontal, 2)
                            .padding(.trailing, heir == chosen.written.last?.0 ? past : 0)
                            .frame(width: max(whole * CGFloat(share.doubleValue) - 2, 1), height: 46)
                            .background(heir.pictureColor(in: chosen.counts), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .padding(.trailing, 2)
                        }
                    }
                    Rectangle().fill(Color.primary).frame(width: 2, height: 70).offset(x: whole - 1)
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 74)
            .accessibilityElement(children: .combine)
            Text("The line is the end of the estate.").font(.caption).foregroundStyle(.secondary)
            Text(chosen.words.localizedDigits).font(.subheadline).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Before any share

/// The estate as a bar that gets shorter: the burial, the debts, a bequest of a third of the rest at
/// most, and then the heirs. The burial and the debts are drawn at a size made up for the picture.
private struct EstateSteps: View {
    private struct Step { let name: String; let words: String; let from: CGFloat; let cut: CGFloat; let color: Color; let source: (String, String)? }

    private static let steps: [Step] = [
        Step(name: String(localized: "The burial"), words: String(localized: "What it costs to wash, shroud and bury"), from: 1, cut: 0.08, color: DataPalette.categorical(2), source: nil),
        Step(name: String(localized: "Every debt"), words: String(localized: "What was owed to people, and to Allah, such as unpaid zakaah"), from: 0.92, cut: 0.2, color: DataPalette.categorical(7), source: ("quran:4:11", "Quran 4:11")),
        Step(name: String(localized: "A bequest"), words: String(localized: "A third of what is left at most, and to no one who already inherits"), from: 0.72, cut: 0.24, color: DataPalette.categorical(3), source: ("bukhari:2744", "Bukhārī 2744")),
        Step(name: String(localized: "The heirs"), words: String(localized: "All that remains, by the shares"), from: 0.48, cut: 0.48, color: DataPalette.categorical(5), source: ("bukhari:6732", "Bukhārī 6732")),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(Self.steps.indices, id: \.self) { index in
                let step = Self.steps[index]
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(index + 1)").font(.headline).monospacedDigit().foregroundStyle(.secondary)
                        Text(step.name).font(.headline)
                    }
                    GeometryReader { geometry in
                        let width = geometry.size.width
                        HStack(spacing: 2) {
                            if step.from > step.cut {
                                RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.secondary.opacity(0.3)).frame(width: width * (step.from - step.cut))
                            }
                            RoundedRectangle(cornerRadius: 6, style: .continuous).fill(step.color).frame(width: width * step.cut)
                        }
                    }
                    .frame(height: 22)
                    .accessibilityHidden(true)
                    Text(step.words).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if let source = step.source { PictureSource(source.0, source.1) }
                }
                .accessibilityElement(children: .contain)
            }
        }
    }
}

// MARK: - The page

struct InheritancePicturesView: View {
    let family: [FaraidHeir: Int]

    var body: some View {
        List {
            Group {
                SceneSection(scene: "homestead")
                Section {
                    DataChartBlock(title: String(localized: "Tap a relative to add them, and the estate divides itself again"), note: nil) { FamilyPicture(family: family) }
                } header: {
                    ResourceSectionHeader(String(localized: "THE FAMILY"), icon: "person.3")
                }
                Section {
                    DataChartBlock(title: String(localized: "Six shares, and who can take each"), note: nil) { FixedShares() }
                } header: {
                    ResourceSectionHeader(String(localized: "THE SIX SHARES"), icon: "square.grid.3x3")
                }
                Section {
                    DataChartBlock(title: String(localized: "When the shares are more than the estate, or less"), note: nil) { SharesThatMustFit() }
                } header: {
                    ResourceSectionHeader(String(localized: "MAKING THEM FIT"), icon: "arrow.left.and.right")
                }
                Section {
                    DataChartBlock(title: String(localized: "What is paid before anyone inherits"), note: nil) { EstateSteps() }
                } header: {
                    ResourceSectionHeader(String(localized: "THE ORDER"), icon: "list.number")
                }
            }
            .themedListRowBackground()
        }
        .applyConditionalListStyle()
        .islamPageBar(resource: "inheritanceCalculator")
        .navigationTitle(String(localized: "Inheritance in Pictures"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A small family tree, for the door on the calculator.
struct FamilyTreePlate: View {
    @Environment(\.appearance) private var appearance

    var body: some View {
        Canvas { context, size in
            let wide = size.width, tall = size.height, node = min(wide, tall) * 0.2
            let spots: [(CGPoint, Color)] = [
                (CGPoint(x: wide * 0.28, y: tall * 0.16), DataPalette.categorical(0)), (CGPoint(x: wide * 0.72, y: tall * 0.16), DataPalette.categorical(2)),
                (CGPoint(x: wide * 0.5, y: tall * 0.5), appearance.accent),
                (CGPoint(x: wide * 0.2, y: tall * 0.84), DataPalette.categorical(1)), (CGPoint(x: wide * 0.5, y: tall * 0.84), DataPalette.categorical(1)), (CGPoint(x: wide * 0.8, y: tall * 0.84), DataPalette.categorical(3)),
            ]
            var lines = Path()
            lines.move(to: spots[0].0); lines.addLine(to: spots[1].0)
            lines.move(to: CGPoint(x: wide * 0.5, y: tall * 0.16)); lines.addLine(to: spots[4].0)
            lines.move(to: CGPoint(x: wide * 0.2, y: tall * 0.84)); lines.addLine(to: CGPoint(x: wide * 0.2, y: tall * 0.67))
            lines.addLine(to: CGPoint(x: wide * 0.8, y: tall * 0.67)); lines.addLine(to: spots[5].0)
            context.stroke(lines, with: .color(.secondary.opacity(0.6)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
            for (spot, color) in spots {
                context.fill(Path(ellipseIn: CGRect(x: spot.x - node / 2, y: spot.y - node / 2, width: node, height: node)), with: .color(color))
            }
        }
    }
}
#endif
