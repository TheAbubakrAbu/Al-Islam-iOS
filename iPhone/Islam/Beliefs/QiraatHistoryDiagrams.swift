import SwiftUI

// How the ten readings came to us, drawn (Abu, 2026-12-08, on a short video that tells the story from the
// Prophet ﷺ to the ten in diagrams: "include things and infos like that in Qiraat as diagams and whatnot
// make it nice and pretty and informative"). Three cards, iPhone only:
// - `QiraatJourneyCard`: the Prophet ﷺ, his Companions, the six cities, and the ten imams under the city
//   each taught in: the seven of Ibn Mujaahid's book apart from the three Ibn al-Jazari confirmed with them.
// - `AhrufStairCard`: one, two, three, then seven, the four visits of Sahih Muslim 821.
// - `SevenAndSevenCard`: the seven readers and the seven aHruf share a number and nothing else.
// - `QiraatWithinAhrufCard`: the ten inside the Uthmanic copies, inside the seven aHruf.
// The paragraphs beside them in QiraatView and AhrufView say the same with their sources, and the Ask AI
// corpus reads it there; the cards only draw it. The imams' cities and years are `QiraatProfiles`', so the
// rows further down the page and these cards cannot disagree. In a page's Diagrams version they are the
// blocks `.qiraatJourney`, `.sevenAndSeven` and `.qiraatWithinAhruf`.

// MARK: - The imams by city

/// One city of the readings and the imams who taught there, in the order the article lists them.
struct QiraatCity: Identifiable {
    let name: String
    let arabic: String
    /// `QiraatProfiles` master ids (`Settings.Riwayah.*Teacher`).
    let imams: [String]
    var id: String { name }

    /// Madinah to Baghdad as the copies went out and the readings followed: Kufah beside Baghdad, since
    /// Khalaf carried the Kufan reading there.
    static let all: [QiraatCity] = [
        QiraatCity(name: "Madinah", arabic: "المَدِينَة", imams: [Settings.Riwayah.nafiTeacher, Settings.Riwayah.abiJafarTeacher]),
        QiraatCity(name: "Makkah", arabic: "مَكَّة", imams: [Settings.Riwayah.ibnKathirTeacher]),
        QiraatCity(name: "Damascus", arabic: "الشَّام", imams: [Settings.Riwayah.ibnAmirTeacher]),
        QiraatCity(name: "Baṣrah", arabic: "البَصرَة", imams: [Settings.Riwayah.abiAmrTeacher, Settings.Riwayah.yaqubTeacher]),
        QiraatCity(name: "Kūfah", arabic: "الكُوفَة", imams: [Settings.Riwayah.asimTeacher, Settings.Riwayah.hamzahTeacher, Settings.Riwayah.kisaiTeacher]),
        QiraatCity(name: "Baghdād", arabic: "بَغدَاد", imams: [Settings.Riwayah.khalafAshirTeacher]),
    ]

    /// The imams' names as the articles spell them.
    static let spelling: [String: String] = [
        Settings.Riwayah.nafiTeacher: "Nāfiʿ", Settings.Riwayah.abiJafarTeacher: "Abū Jaʿfar",
        Settings.Riwayah.ibnKathirTeacher: "Ibn Kathīr", Settings.Riwayah.ibnAmirTeacher: "Ibn ʿĀmir",
        Settings.Riwayah.abiAmrTeacher: "Abū ʿAmr", Settings.Riwayah.yaqubTeacher: "Yaʿqūb",
        Settings.Riwayah.asimTeacher: "ʿĀṣim", Settings.Riwayah.hamzahTeacher: "Ḥamzah",
        Settings.Riwayah.kisaiTeacher: "al-Kisāʾī", Settings.Riwayah.khalafAshirTeacher: "Khalaf",
    ]

    static func name(_ id: String) -> String { spelling[id] ?? id }
    static func isSeven(_ id: String) -> Bool { QiraatProfiles.sevenIDs.contains(id) }
}

// MARK: - From the Prophet ﷺ to the ten

struct QiraatJourneyCard: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 0) {
            ArticleCardTitle(text: "From the Prophet ﷺ to the ten", systemImage: "point.3.filled.connected.trianglepath.dotted", accent: accent)
                .padding(.bottom, 10)

            if dynamicTypeSize.isAccessibilitySize {
                stacked(accent)
            } else {
                QiraatFan(accent: accent)
                    .frame(height: 132)
                    .accessibilityHidden(true)
                columns(accent)
            }

            legend(accent)
                .padding(.top, 14)
        }
        .padding(.vertical, 13)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.5))
        .sharesArticleCard("From the Prophet ﷺ to the ten")
        .padding(.vertical, 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: Self.spokenSummary))
    }

    /// The six cities side by side under the fan, each over its imams.
    private func columns(_ accent: Color) -> some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(QiraatCity.all) { city in
                VStack(spacing: 6) {
                    VStack(spacing: 1) {
                        // In a full line's height, so a name that shrinks to fit ("Damascus") does not
                        // lift its city's chips above the others.
                        ZStack {
                            Text(verbatim: "A").hidden().accessibilityHidden(true)
                            Text(verbatim: city.name)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .font(.caption2.weight(.bold))
                        .foregroundColor(.primary)
                        Text(verbatim: city.arabic.shownTashkeel)
                            .font(appearance.islamArabicFont(base: 13, relativeTo: .caption2))
                            .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                            .foregroundColor(accent)
                            .lineLimit(1)
                    }
                    ForEach(city.imams, id: \.self) { id in
                        QiraatImamChip(id: id, accent: accent)
                    }
                }
                .padding(.horizontal, 2)
                .frame(maxWidth: .infinity, alignment: .top)
            }
        }
    }

    /// The largest text sizes: a city a row, its imams under it, and no fan.
    private func stacked(_ accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: "The Prophet ﷺ taught his Companions, they taught in the cities, and in each city imāms took the reading from them.")
                .font(.footnote)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(QiraatCity.all) { city in
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: city.name)
                        .font(.subheadline.weight(.bold))
                    ForEach(city.imams, id: \.self) { id in
                        QiraatImamChip(id: id, accent: accent, wide: true)
                    }
                }
            }
        }
    }

    private func legend(_ accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            legendRow(seven: true, accent: accent, text: "The seven of Ibn Mujāhid’s Kitāb as-Sabʿah, around 300 AH")
            legendRow(seven: false, accent: accent, text: "The three Ibn al-Jazarī (d. 833 AH) confirmed with them: the ten")
            Text(verbatim: "Each number is the imām’s place among the ten, and each year the year he died (AH). Baghdād was only founded in 145 AH, so its line runs from Kūfah: Khalaf read the Kufan way and taught in Baghdād.")
                .font(.caption2)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func legendRow(seven: Bool, accent: Color, text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            QiraatChipGround(seven: seven, accent: accent, radius: 4)
                .frame(width: 18, height: 12)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2 }
            Text(verbatim: text)
                .font(.caption)
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    static var spokenSummary: String {
        let cities = QiraatCity.all.map { city in
            let imams = city.imams.map { id -> String in
                let died = QiraatProfiles.master(id: id).map { ", died \($0.diedAH) AH" } ?? ""
                return QiraatCity.name(id) + died
            }
            return "\(city.name): " + imams.joined(separator: "; ")
        }
        return "From the Prophet ﷺ, through his Companions, to six cities and the ten imāms. " + cities.joined(separator: ". ")
            + ". Seven are those of Ibn Mujāhid’s Kitāb as-Sabʿah; Abū Jaʿfar, Yaʿqūb and Khalaf are the three Ibn al-Jazarī confirmed with them."
    }
}

/// The Prophet ﷺ at the top, his Companions under him, and the lines down to each of the six cities: the
/// copies went out to the cities and the Companions taught there. Baghdad came later (145 AH), so its line
/// comes from Kufah, whose reading Khalaf carried there. The city stops sit over the columns under them.
private struct QiraatFan: View {
    @Environment(\.appearance) private var appearance
    let accent: Color

    private static let prophetY: CGFloat = 40
    private static let companionY: CGFloat = 82
    private static let cityY: CGFloat = 126
    /// The Companions' dots, as fractions of the width, with the label in the gap between them.
    private static let companions: [CGFloat] = [0.07, 0.19, 0.31, 0.69, 0.81, 0.93]

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let top = CGPoint(x: width / 2, y: Self.prophetY)
            let cities = (0..<QiraatCity.all.count).map { CGPoint(x: (CGFloat($0) + 0.5) / CGFloat(QiraatCity.all.count) * width, y: Self.cityY) }
            let companions = Self.companions.map { CGPoint(x: $0 * width, y: Self.companionY) }
            let label = CGPoint(x: width / 2, y: Self.companionY)
            ZStack {
                // The glow the Prophet's name stands in.
                Circle()
                    .fill(RadialGradient(colors: [accent.opacity(0.35), accent.opacity(0)], center: .center, startRadius: 2, endRadius: 46))
                    .frame(width: 92, height: 92)
                    .position(x: width / 2, y: 22)

                // The Prophet ﷺ to his Companions.
                Path { path in
                    for point in companions + [label] {
                        path.move(to: top)
                        path.addCurve(to: point, control1: CGPoint(x: top.x, y: top.y + 26), control2: CGPoint(x: point.x, y: point.y - 26))
                    }
                }
                .stroke(accent.opacity(0.55), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))

                // The Companions to the cities they taught in: each to the cities nearest it, so the
                // lines braid the way the teaching did. Baghdad (the last city) is left out here.
                Path { path in
                    for point in companions + [label] {
                        for city in cities.dropLast() where abs(city.x - point.x) < width * 0.27 {
                            path.move(to: point)
                            path.addCurve(to: city, control1: CGPoint(x: point.x, y: point.y + 22), control2: CGPoint(x: city.x, y: city.y - 22))
                        }
                    }
                }
                .stroke(accent.opacity(0.32), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))

                // Kufah to Baghdad.
                if cities.count >= 2 {
                    let kufah = cities[cities.count - 2], baghdad = cities[cities.count - 1]
                    Path { path in
                        path.move(to: kufah)
                        path.addCurve(to: baghdad, control1: CGPoint(x: kufah.x + 10, y: kufah.y - 22), control2: CGPoint(x: baghdad.x - 10, y: baghdad.y - 22))
                    }
                    .stroke(accent.opacity(0.6), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, dash: [3, 3]))
                }

                Text(verbatim: "The Prophet ﷺ")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(accent)
                    .fixedSize()
                    .position(x: width / 2, y: 16)
                stop(size: 11).position(top)

                ForEach(companions.indices, id: \.self) { index in
                    stop(size: 8).position(companions[index])
                }
                Text(verbatim: "His Companions")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(accent)
                    .fixedSize()
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    // The row's own ground under the tint, so the lines behind do not show through.
                    .background(ZStack {
                        Capsule().fill(appearance.themeRowBackground ?? Color(uiColor: .secondarySystemGroupedBackground))
                        Capsule().fill(accent.opacity(0.12))
                    })
                    .overlay(Capsule().strokeBorder(accent.opacity(0.45), lineWidth: 1))
                    .position(label)

                ForEach(cities.indices, id: \.self) { index in
                    stop(size: 10).position(cities[index])
                }
            }
        }
    }

    private func stop(size: CGFloat) -> some View {
        Circle()
            .fill(accent)
            .frame(width: size, height: size)
            .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 1))
    }
}

/// The ground of an imam's chip: the seven filled, the three dashed, so the two books show at a glance.
private struct QiraatChipGround: View {
    let seven: Bool
    let accent: Color
    var radius: CGFloat = 9

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if seven {
            shape.fill(accent.opacity(0.2))
                .overlay(shape.strokeBorder(accent.opacity(0.55), lineWidth: 1))
        } else {
            shape.fill(accent.opacity(0.06))
                .overlay(shape.strokeBorder(accent.opacity(0.8), style: StrokeStyle(lineWidth: 1.2, dash: [3, 2])))
        }
    }
}

/// One imam: his number among the ten, his name, and the year he died.
private struct QiraatImamChip: View {
    let id: String
    let accent: Color
    /// A row of its own at the largest text sizes: number, name and year on one line.
    var wide = false

    var body: some View {
        let seven = QiraatCity.isSeven(id)
        let ordinal = QiraatProfiles.ordinal(ofMaster: id).map(String.init) ?? ""
        let died = QiraatProfiles.master(id: id).map { $0.englishYears.replacingOccurrences(of: "died", with: "d.").replacingOccurrences(of: " AH", with: "") } ?? ""
        Group {
            if wide {
                HStack(spacing: 8) {
                    badge(ordinal)
                    Text(verbatim: QiraatCity.name(id)).font(.subheadline.weight(.semibold))
                    Text(verbatim: "\(died) AH").font(.footnote).foregroundColor(.secondary)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 10)
            } else {
                VStack(spacing: 2) {
                    badge(ordinal)
                    // A one-word name shrinks rather than breaking mid-word ("Hamza / h");
                    // a name with a space may take two lines.
                    // Every name sits in two lines' height, so the ten chips are one size and line up
                    // across the cities (Abu, 2026-12-14: never side by side at different heights).
                    let name = QiraatCity.name(id)
                    ZStack {
                        Text(verbatim: "A\nA").hidden().accessibilityHidden(true)
                        Text(verbatim: name)
                            .multilineTextAlignment(.center)
                            .lineLimit(name.contains(" ") ? 2 : 1)
                            .minimumScaleFactor(0.7)
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: died)
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundColor(.secondary)
                        .fixedSize()
                }
                .padding(.vertical, 6)
                .padding(.horizontal, 3)
                .frame(maxWidth: .infinity)
            }
        }
        .background(QiraatChipGround(seven: seven, accent: accent))
    }

    private func badge(_ ordinal: String) -> some View {
        Text(verbatim: ordinal)
            .font(.system(size: 10, weight: .bold).monospacedDigit())
            .foregroundColor(QiraatCity.isSeven(id) ? Color(uiColor: .systemBackground) : accent)
            .frame(width: 17, height: 17)
            .background(Circle().fill(QiraatCity.isSeven(id) ? accent : accent.opacity(0.14)))
    }
}

// MARK: - The steps up to seven

/// One, two, three, then seven: how Jibril came back each time the Prophet ﷺ asked for more ease
/// (Sahih Muslim 821), drawn as a stair that widens as it climbs.
struct AhrufStairCard: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let steps: [(visit: String, ahruf: Int, answer: String)] = [
        ("First", 1, "“My people are not capable of doing it”"),
        ("Second", 2, "He asked for more ease"),
        ("Third", 3, "He asked once more"),
        ("Fourth", 7, "“Whichever they recite, they would be right”"),
    ]

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 12) {
            ArticleCardTitle(text: "One, two, three, then seven", systemImage: "stairs", accent: accent)
            Text(verbatim: "Four times Jibrīl came to the Prophet ﷺ with how his people were to recite, and three times he asked Allah for more ease.")
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 8) {
                    ForEach(Self.steps.indices, id: \.self) { step($0, accent: accent) }
                }
            } else {
                HStack(alignment: .bottom, spacing: 5) {
                    ForEach(Self.steps.indices, id: \.self) { index in
                        step(index, accent: accent)
                            // The stair: every step stands a little higher than the one before it.
                            .padding(.top, CGFloat(Self.steps.count - 1 - index) * 26)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }

            Text(verbatim: "Ṣaḥīḥ Muslim 821")
                .font(.caption2.weight(.semibold))
                .foregroundColor(accent)
        }
        .padding(.vertical, 13)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.5))
        .sharesArticleCard("One, two, three, then seven")
        .padding(.vertical, 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Four times Jibrīl came to the Prophet ﷺ with how his people were to recite the Quran. First in one Ḥarf, and he said: my people are not capable of doing it. Then in two, then in three, and each time he asked Allah for more ease. The fourth time in seven aḥruf: whichever they recite, they would be right (Ṣaḥīḥ Muslim 821)."))
    }

    private func step(_ index: Int, accent: Color) -> some View {
        let step = Self.steps[index]
        let last = index == Self.steps.count - 1
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return VStack(spacing: 6) {
            Text(verbatim: "\(step.ahruf)")
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundColor(accent)
            lights(step.ahruf, accent: accent)
            Text(verbatim: step.visit.uppercased())
                .font(.caption2.weight(.bold))
                .foregroundColor(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(verbatim: step.answer)
                .font(.caption2)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 5)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(
            shape.fill(accent.opacity(0.06 + Double(index) * 0.05))
                .overlay(shape.strokeBorder(accent.opacity(last ? 0.6 : 0.28), lineWidth: last ? 1.5 : 1))
        )
    }

    /// A light for every Harf, in rows of up to four.
    private func lights(_ count: Int, accent: Color) -> some View {
        VStack(spacing: 3) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: 3) {
                    let here = row == 0 ? min(count, 4) : max(count - 4, 0)
                    ForEach(0..<max(here, 1), id: \.self) { _ in
                        Circle()
                            .fill(RadialGradient(colors: [accent, accent.opacity(0.35)], center: .center, startRadius: 0, endRadius: 6))
                            .frame(width: 10, height: 10)
                            .opacity(here == 0 ? 0 : 1)
                    }
                }
            }
        }
    }
}

// MARK: - Seven and seven

/// The seven readers and the seven aHruf: one number, two different things.
struct SevenAndSevenCard: View {
    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 12) {
            ArticleCardTitle(text: "Seven readers, seven aḥruf", systemImage: "equal.circle", accent: accent)

            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(alignment: .center, spacing: 6))
            layout {
                panel(accent: accent, numbered: true, title: "THE SEVEN QIRĀʾĀT",
                      caption: "Seven imāms of the first two centuries AH, gathered in one book by Ibn Mujāhid around 300 AH")
                VStack(spacing: 2) {
                    Text(verbatim: "=")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundColor(accent)
                    Text(verbatim: "in number\nonly")
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize()
                }
                panel(accent: accent, numbered: false, title: "THE SEVEN AḤRUF",
                      caption: "The modes the Quran was revealed in, taught by the Prophet ﷺ himself")
            }
            // Both panels take the taller one's height.
            .fixedSize(horizontal: false, vertical: true)

            Text(verbatim: "Ibn Mujāhid kept to the number of the copies ʿUthmān sent out, and it fell on seven, the number of the aḥruf. Those who did not know the history took the seven readings for the seven aḥruf.")
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: "Makkī ibn Abī Ṭālib, in Ibn Ḥajar, Fatḥ al-Bārī 9/31–32")
                .font(.caption2.weight(.semibold))
                .foregroundColor(accent)
        }
        .padding(.vertical, 13)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.5))
        .sharesArticleCard("Seven readers, seven aḥruf")
        .padding(.vertical, 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Seven readers and seven aḥruf share a number and nothing else. The seven Qirāʾāt: seven imāms of the first two centuries AH, gathered in one book by Ibn Mujāhid around 300 AH. The seven aḥruf: the modes the Quran was revealed in, taught by the Prophet ﷺ himself. Ibn Mujāhid kept to the number of the copies ʿUthmān sent out, and it fell on seven, the number of the aḥruf; those who did not know the history took the seven readings for the seven aḥruf (Makkī ibn Abī Ṭālib, in Ibn Ḥajar, Fatḥ al-Bārī 9/31–32)."))
    }

    private func panel(accent: Color, numbered: Bool, title: String, caption: String) -> some View {
        VStack(spacing: 7) {
            Text(verbatim: "7")
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundColor(accent)
            Text(verbatim: title)
                .font(.caption2.weight(.bold))
                .tracking(AppLanguage.letterSpacing(0.8))
                .foregroundColor(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            HStack(spacing: 3) {
                ForEach(1...7, id: \.self) { n in
                    if numbered {
                        Text(verbatim: "\(n)")
                            .font(.system(size: 9, weight: .bold).monospacedDigit())
                            .foregroundColor(Color(uiColor: .systemBackground))
                            .frame(width: 14, height: 14)
                            .background(Circle().fill(accent))
                    } else {
                        Circle()
                            .fill(RadialGradient(colors: [accent, accent.opacity(0.35)], center: .center, startRadius: 0, endRadius: 7))
                            .frame(width: 14, height: 14)
                    }
                }
            }
            Text(verbatim: caption)
                .font(.caption2)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(accent.opacity(numbered ? 0.1 : 0.16))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(accent.opacity(0.35), lineWidth: 1))
        )
    }
}

// MARK: - The ten inside the seven

/// The ten readings inside the Uthmanic copies, inside the seven aHruf: Makki's "part of the seven aHruf".
struct QiraatWithinAhrufCard: View {
    @Environment(\.appearance) private var appearance

    var body: some View {
        let accent = appearance.accent
        VStack(alignment: .leading, spacing: 12) {
            ArticleCardTitle(text: "The ten, inside the seven aḥruf", systemImage: "square.3.layers.3d.down.right", accent: accent)

            ring(accent: accent, level: 0, title: "THE SEVEN AḤRUF", caption: "The modes the Quran was revealed in") {
                ring(accent: accent, level: 1, title: "THE UTHMANIC COPIES", caption: "The whole of the final review, in one written skeleton") {
                    ring(accent: accent, level: 2, title: "THE TEN QIRĀʾĀT", caption: "And their twenty riwāyāt, all read today") {
                        LeadingChipFlow(spacing: 5) {
                            ForEach(QiraatProfiles.sevenIDs + QiraatProfiles.threeIDs, id: \.self) { id in
                                Text(verbatim: QiraatCity.name(id))
                                    .font(.caption2.weight(.semibold))
                                    .foregroundColor(.primary)
                                    .padding(.vertical, 4)
                                    .padding(.horizontal, 8)
                                    .background(QiraatChipGround(seven: QiraatCity.isSeven(id), accent: accent, radius: 8))
                            }
                        }
                    }
                }
            }

            Text(verbatim: "“These readings that are recited today, whose narrations are sound from the imāms, are part of the seven aḥruf in which the Quran was revealed.”")
                .font(.subheadline)
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: "Makkī ibn Abī Ṭālib, in Ibn Ḥajar, Fatḥ al-Bārī 9/31")
                .font(.caption2.weight(.semibold))
                .foregroundColor(accent)
            Text(verbatim: "Whether the copies are upon one Ḥarf, as most of the Salaf held, or carry what their skeleton can of all seven, as Ibn al-Jazarī put it, the ten lie inside them.")
                .font(.caption2)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 13)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ArticleCardGround(accent: accent, strength: 0.5))
        .sharesArticleCard("The ten, inside the seven aḥruf")
        .padding(.vertical, 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "The ten Qirāʾāt, and their twenty riwāyāt, lie inside the Uthmanic copies, which hold the whole of the final review in one written skeleton, and those lie inside the seven aḥruf the Quran was revealed in. Makkī ibn Abī Ṭālib: these readings that are recited today, whose narrations are sound from the imāms, are part of the seven aḥruf in which the Quran was revealed (in Ibn Ḥajar, Fatḥ al-Bārī 9/31)."))
    }

    /// One ring of the three, deeper ones a little stronger.
    private func ring<Content: View>(accent: Color, level: Int, title: String, caption: String, @ViewBuilder content: () -> Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14 - CGFloat(level) * 2, style: .continuous)
        return VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: title)
                    .font(.caption2.weight(.bold))
                    .tracking(AppLanguage.letterSpacing(0.9))
                    .foregroundColor(accent)
                Text(verbatim: caption)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            content()
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            shape.fill(accent.opacity(0.06 + Double(level) * 0.05))
                .overlay(shape.strokeBorder(accent.opacity(0.25 + Double(level) * 0.2), lineWidth: 1))
        )
    }
}
