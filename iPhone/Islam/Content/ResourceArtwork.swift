#if os(iOS)
import SwiftUI
import UIKit

// The pictures on the Islam resources' opening cards (`ResourceHero`).
//
// Abu, 2026-11-24: "for pillars and beliefs u know how there's cool artwork at the top? Each Islamic
// resource should get one". Pillars & Beliefs opens on the hadith of the five drawn as a building
// (`IslamPillarsHero`); every other resource opens on a drawing of the same kind: a real count, cycle or
// structure from its subject. None of it is decoration: each piece's doc comment says what it draws and
// the source it rests on.
//
// Redrawn as strips on 2026-12-05 (Abu: "Top artistic views need to be prettier and way smaller and not
// worthless. Like Arabic shamsiyyah versus qamriyyah bro what is that"). The pieces had grown into
// panels of panels, 60 to 240 points tall, each under a caption in tiny capitals, and read like a page
// of their own before the page. Each is now ONE band that says one thing at a glance, and the reader's
// own figures light it where the resource has them (favorites, this month, lessons done, days written).
//
// House rules for every piece here:
// - one band, about 30 to 50 points tall: no caption line over it (the card's eyebrow already names
//   it), no panel or box inside the card, no paragraph;
// - one thing lit: the accent's gradient (`artLit`) marks what matters (the answer, the reader's own,
//   today), the rest sits in faint accent (fills 0.12 to 0.45) with .primary/.secondary words, so it
//   reads in light and dark and with any accent;
// - words only where a mark cannot say it, at 8.5 to 12 points, every line able to shrink to fit;
// - a fixed height that never depends on a measured width (each piece is part of ONE List row, and a
//   row that answers a different height on each self-sizing pass traps on iOS 26): no GeometryReader,
//   no lazy grid, no continuous animation. Marks placed by position along the width sit in equal
//   columns (`ArtColumns`) or in a Shape, which is handed its rect;
// - one VoiceOver element per piece, describing what it shows (`artFrame`);
// - pure drawing: no Quran, Hadith or prayer-time types, so Al-Quran and Al-Adhan compile it too
//   (their floor is iOS 15, so nothing here needs iOS 16 unguarded);
// - the pieces that sit on English article pages (Miracles of the Quran, Miracles of the Prophets,
//   Prophecies, Sunnahs, Proving Islam, and the six reading libraries: Stories of the Prophets;
//   Sahabah, Ahlul Bayt & Salaf; Refuting Religions; Preservation of the Quran; Science of Hadith;
//   The Domino Process) keep English the way those pages do (`AppLanguage.article`), as the Pillars
//   building does; the rest are catalog keys.

// MARK: - Shared pieces

/// The lit mark's fill (the answer, the reader's own, today): the accent, deepening toward its foot.
private func artLit(_ accent: Color) -> LinearGradient {
    LinearGradient(colors: [accent.opacity(0.95), accent.opacity(0.7)],
                   startPoint: .topLeading, endPoint: .bottomTrailing)
}

/// The art's tracked caption, the Pillars building's own type ("ISLAM IS BUILT ON FIVE"). Rare in the
/// strips: only where a mark needs a word set the way a seal or a sum is.
private struct ArtCaption: View {
    @Environment(\.appearance) private var appearance
    private let text: Text
    private let color: Color?

    init(_ key: LocalizedStringKey, color: Color? = nil) {
        text = Text(key)
        self.color = color
    }

    /// On an English article page: English while the articles are (`AppLanguage.article`).
    init(article english: String, color: Color? = nil) {
        text = Text(verbatim: AppLanguage.article(english))
        self.color = color
    }

    var body: some View {
        text
            .font(.system(size: 8.5, weight: .heavy))
            .tracking(AppLanguage.letterSpacing(1.3))
            .foregroundColor(color ?? appearance.accent)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}

/// A word beside or under a mark: small, one line, shrinking before it is cut.
private struct ArtLabel: View {
    private let text: Text
    private let size: CGFloat
    private let weight: Font.Weight
    private let color: Color?

    init(_ key: LocalizedStringKey, size: CGFloat = 9.5, weight: Font.Weight = .semibold, color: Color? = nil) {
        self.init(text: Text(key), size: size, weight: weight, color: color)
    }

    /// On an English article page: English while the articles are (`AppLanguage.article`).
    init(article english: String, size: CGFloat = 9.5, weight: Font.Weight = .semibold, color: Color? = nil) {
        self.init(text: Text(verbatim: AppLanguage.article(english)), size: size, weight: weight, color: color)
    }

    init(verbatim string: String, size: CGFloat = 9.5, weight: Font.Weight = .semibold, color: Color? = nil) {
        self.init(text: Text(verbatim: string), size: size, weight: weight, color: color)
    }

    private init(text: Text, size: CGFloat, weight: Font.Weight, color: Color?) {
        self.text = text
        self.size = size
        self.weight = weight
        self.color = color
    }

    var body: some View {
        text
            .font(.system(size: size, weight: weight))
            .foregroundColor(color ?? .secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

/// Arabic in the art: the Islam tab's face, or the Quran face for Quranic words, which carry the
/// mushaf's marks the system face cannot draw (`QuranicInline`).
private struct ArtArabic: View {
    @Environment(\.appearance) private var appearance

    let text: String
    let size: CGFloat
    var quran = false
    var color: Color = .primary
    var highlightAllah = true

    init(_ text: String, size: CGFloat, quran: Bool = false, color: Color = .primary, highlightAllah: Bool = true) {
        self.text = text
        self.size = size
        self.quran = quran
        self.color = color
        self.highlightAllah = highlightAllah
    }

    var body: some View {
        Text.islamText(appearance.tashkeel(text), highlightAllah: highlightAllah && appearance.highlightAllahIslam)
            .font(quran
                  ? Font.arabic(appearance.quranDisplayFace, size: size * QuranicInline.scale)
                  : appearance.islamArabicFont(base: size, relativeTo: .caption))
            .arabicFontDesign(custom: quran || appearance.islamUsesCustomArabicFace)
            .foregroundColor(color)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }
}

/// A fraction set the way it is written by hand, the numerator over the denominator, in the
/// locale's digits.
private struct ArtFraction: View {
    let numerator: Int
    let denominator: Int
    var size: CGFloat = 13
    let color: Color

    var body: some View {
        VStack(spacing: 1) {
            Text(verbatim: "\(numerator)".localizedDigits)
            Rectangle()
                .fill(color)
                .frame(width: size * 0.95, height: 1.1)
            Text(verbatim: "\(denominator)".localizedDigits)
        }
        .font(.system(size: size, weight: .bold, design: .rounded))
        .foregroundColor(color)
        .fixedSize()
    }
}

/// Marks set at the centres of `count` equal columns across the width, each free to overhang its
/// column (an overlay takes no room): how a strip places marks by position without measuring itself.
private struct ArtColumns<Mark: View>: View {
    let count: Int
    let alignment: Alignment
    let mark: (Int) -> Mark

    init(_ count: Int, alignment: Alignment = .center, @ViewBuilder mark: @escaping (Int) -> Mark) {
        self.count = count
        self.alignment = alignment
        self.mark = mark
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { index in
                Color.clear
                    .frame(maxWidth: .infinity)
                    .overlay(mark(index).fixedSize(), alignment: alignment)
            }
        }
    }
}

/// A stretch of a strip's rail, between two of its `ArtColumns`' centres, `y` points from the top.
/// With a `gap` it stops that many points short of every column centre it passes, so a mark drawn
/// there sits in clear space: no fill has to hide the line, which on a themed card would show.
private struct Rail: Shape {
    let count: CGFloat
    let from: CGFloat
    let to: CGFloat
    let y: CGFloat
    var gap: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let slot = rect.width / count
        func x(_ column: CGFloat) -> CGFloat { rect.minX + slot * (column + 0.5) }
        var path = Path()
        var stops: [CGFloat] = [from]
        var column = from.rounded(.down) + 1
        while column < to {
            stops.append(column)
            column += 1
        }
        stops.append(to)
        for (start, end) in zip(stops, stops.dropFirst()) {
            let x0 = x(start) + (gap > 0 && start == start.rounded() ? gap : 0)
            let x1 = x(end) - (gap > 0 && end == end.rounded() ? gap : 0)
            guard x1 > x0 else { continue }
            path.move(to: CGPoint(x: x0, y: rect.minY + y))
            path.addLine(to: CGPoint(x: x1, y: rect.minY + y))
        }
        return path
    }
}

/// An SF Symbol newer than the siblings' iOS 15 floor gets a stand-in there, never an empty hole.
private func artSymbol(_ name: String, or fallback: String) -> String {
    UIImage(systemName: name) == nil ? fallback : name
}

/// A circle's slice from twelve o'clock, clockwise: an inheritance share as a pie.
private struct PieSlice: Shape {
    var fraction: Double

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        var path = Path()
        path.move(to: center)
        path.addArc(center: center, radius: radius, startAngle: .degrees(-90),
                    endAngle: .degrees(-90 + 360 * fraction), clockwise: false)
        path.closeSubpath()
        return path
    }
}

private extension View {
    /// Every piece: one element for VoiceOver with what it shows, and type that grows only so far
    /// inside a drawing of fixed size (every line also shrinks to fit).
    func artFrame(_ label: Text) -> some View {
        dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
    }
}

// MARK: - Dua & Supplications

/// Dua & Supplications (Abu, 2026-11-24: "Each Islamic resource should get one"): the four times a dua
/// is most hoped to be answered, each named under its sign.
/// - The last third of the night: Allah descends when it remains and asks who is calling on Him
///   (Sahih al-Bukhari 1145).
/// - Between the adhan and the iqamah (Sunan Abi Dawud 521, Jami at-Tirmidhi 212, sahih).
/// - In prostration, the nearest a servant is to his Lord (Sahih Muslim 482).
/// - The last hour of Friday: the hour of answer sought "in the last hour after 'Asr" (Sunan Abi Dawud
///   1048, sahih; the hour itself, Sahih al-Bukhari 935).
struct DuaAnswerHoursArt: View {
    @Environment(\.appearance) private var appearance

    var body: some View {
        let accent = appearance.accent
        return HStack(alignment: .top, spacing: 6) {
            hour("moon.stars.fill", Text("Last Third of the Night"), accent: accent)
            hour("speaker.wave.2.fill", Text("Between the adhan and the iqaamah"), accent: accent)
            hour("arrow.down.to.line", Text("Prostration"), accent: accent)
            hour("calendar", Text("The last hour of Friday"), accent: accent)
        }
        .frame(height: 50, alignment: .top)
        .artFrame(Text("When a dua is most hoped to be answered: in the last third of the night, between the adhan and the iqaamah, in prostration, and in the last hour of Friday, after Asr."))
    }

    private func hour(_ symbol: String, _ title: Text, accent: Color) -> some View {
        VStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 24, height: 24)
                .background(Circle().fill(artLit(accent)))
            title
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Tasbih Counter

/// Tasbih Counter: a hundred beads, the words said after every prescribed prayer: "Glory be to Allah"
/// thirty-three times, "Praise be to Allah" thirty-three times, "Allah is most Great" thirty-four times
/// (Sahih Muslim 596). One string hung in three swags of 33, 33 and 34 from marker beads, the head bead
/// where it starts, each swag's count and words under it.
struct TasbihBeadsArt: View {
    @Environment(\.appearance) private var appearance

    private static let words: [(count: Int, arabic: String)] = [
        (33, "سُبحَانَ اللَّهِ"),
        (33, "الحَمدُ لِلَّهِ"),
        (34, "اللَّهُ أَكبَرُ"),
    ]

    var body: some View {
        let accent = appearance.accent
        return VStack(spacing: 2) {
            ZStack {
                TasbihGarland(part: .string).stroke(accent.opacity(0.3), lineWidth: 0.75)
                TasbihGarland(part: .beads).fill(accent.opacity(0.8))
                TasbihGarland(part: .markers).fill(artLit(accent))
            }
            .frame(height: 16)
            .flipsForRightToLeftLayoutDirection(true)

            HStack(spacing: 0) {
                ForEach(Self.words.indices, id: \.self) { index in
                    HStack(spacing: 4) {
                        Text(verbatim: "\(Self.words[index].count)".localizedDigits)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(accent)
                        ArtArabic(Self.words[index].arabic, size: 12)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 22)
        }
        .artFrame(Text("A string of a hundred beads: thirty-three for SubHaanAllah, thirty-three for AlHamdulillah and thirty-four for Allahu Akbar, said after every prayer."))
    }
}

/// The hundred beads as one string in three swags (33, 33, 34), hung from a marker bead at each peak,
/// the long head bead at the start.
private struct TasbihGarland: Shape {
    enum Part { case string, beads, markers }
    let part: Part

    private static let groups = [33, 33, 34]
    private static let marker: CGFloat = 2.6

    func path(in rect: CGRect) -> Path {
        let r = Self.marker
        let left = rect.minX + r
        let top = rect.minY + r
        let sag = max(rect.height - 2 * r - 1.5, 2)
        let swag = (rect.width - 2 * r) / CGFloat(Self.groups.count)
        var path = Path()

        for (index, count) in Self.groups.enumerated() {
            let start = CGPoint(x: left + CGFloat(index) * swag, y: top)
            let end = CGPoint(x: start.x + swag, y: top)
            // A quadratic's lowest point is half way to its control.
            let control = CGPoint(x: (start.x + end.x) / 2, y: top + 2 * sag)
            switch part {
            case .string:
                path.move(to: start)
                path.addQuadCurve(to: end, control: control)
            case .beads:
                let bead = min(1.55, swag / CGFloat(count + 2) * 0.45)
                for place in 1...count {
                    let t = CGFloat(place) / CGFloat(count + 1)
                    let u = 1 - t
                    let x = u * u * start.x + 2 * u * t * control.x + t * t * end.x
                    let y = u * u * start.y + 2 * u * t * control.y + t * t * end.y
                    path.addEllipse(in: CGRect(x: x - bead, y: y - bead, width: 2 * bead, height: 2 * bead))
                }
            case .markers:
                break
            }
        }

        if part == .markers {
            for index in 0...Self.groups.count {
                let x = left + CGFloat(index) * swag
                if index == 0 {
                    path.addRoundedRect(in: CGRect(x: x - r * 0.8, y: top - r, width: r * 1.6, height: r * 2.8),
                                        cornerSize: CGSize(width: r * 0.8, height: r * 0.8))
                } else {
                    path.addEllipse(in: CGRect(x: x - r, y: top - r, width: 2 * r, height: 2 * r))
                }
            }
        }
        return path
    }
}

// MARK: - 99 Names of Allah

/// 99 Names of Allah: ninety-nine points woven in three rows of thirty-three, one for each of His
/// names in the list's order, the reader's favorites lit. "Allah has ninety-nine names, one hundred
/// minus one; whoever enumerates them enters Paradise" (Sahih al-Bukhari 2736), whose
/// "مِائَةً إِلَّا وَاحِدًا" closes the strip.
struct NamesRosetteArt: View {
    @Environment(\.appearance) private var appearance

    /// The numbers (1...99) of the names the reader has favorited.
    let favorites: Set<Int>

    var body: some View {
        let accent = appearance.accent
        return HStack(spacing: 14) {
            ZStack {
                NamesWeave(numbers: Set(1...99).subtracting(favorites), radius: 1.9)
                    .fill(accent.opacity(0.55))
                NamesWeave(numbers: favorites, radius: 2.9)
                    .fill(accent)
            }
            .frame(height: 17)
            .flipsForRightToLeftLayoutDirection(true)

            VStack(alignment: .trailing, spacing: 0) {
                ArtArabic("مِائَةً إِلَّا وَاحِدًا", size: 14, color: accent)
                    .frame(height: 22)
                // Its meaning, except where it would only say the same words again.
                if !AppLanguage.code.hasPrefix("ar") {
                    ArtCaption("ONE HUNDRED MINUS ONE", color: .secondary)
                }
            }
            .fixedSize()
        }
        .frame(height: 36)
        .artFrame(Text("Ninety-nine points, one for each of His names, with your favorites lit."))
    }
}

/// The names' points: name n sits in row (n - 1) / 33 at place (n - 1) % 33, the middle row half a
/// place along so the three weave together, packed close enough to read as one band.
private struct NamesWeave: Shape {
    let numbers: Set<Int>
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let step = rect.width / 33.5
        let row = rect.height / 3
        var path = Path()
        for number in numbers where (1...99).contains(number) {
            let line = (number - 1) / 33
            let place = (number - 1) % 33
            let x = rect.minX + step * (CGFloat(place) + 0.5 + (line == 1 ? 0.5 : 0))
            let y = rect.minY + row * (CGFloat(line) + 0.5)
            path.addEllipse(in: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius))
        }
        return path
    }
}

// MARK: - Zakah Calculator

/// Zakah Calculator: the rate as the Prophet's letter on zakah words it, "a quarter of a tenth" (رُبْعُ
/// الْعُشْرِ, on silver: Sahih al-Bukhari 1454). Forty bars in ten groups: the last group, a tenth,
/// bracketed; one bar of it, a quarter of that tenth, lit: one fortieth, the 2.5% the card's first
/// figure gives.
struct ZakahQuarterTenthArt: View {
    @Environment(\.appearance) private var appearance

    var body: some View {
        let accent = appearance.accent
        return HStack(spacing: 14) {
            ZStack {
                ZakahBars(part: .rest).fill(accent.opacity(0.16))
                ZakahBars(part: .tenth).fill(accent.opacity(0.3))
                ZakahBars(part: .quarter).fill(artLit(accent))
                ZakahBars(part: .bracket).stroke(accent.opacity(0.65), lineWidth: 1)
            }
            .frame(height: 24)
            .flipsForRightToLeftLayoutDirection(true)

            VStack(alignment: .trailing, spacing: 0) {
                ArtArabic("رُبعُ العُشرِ", size: 15, color: accent)
                    .frame(height: 22)
                Text(verbatim: "1/4 \u{00D7} 1/10 = 1/40".localizedDigits)
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            .fixedSize()
        }
        .frame(height: 38)
        .artFrame(Text("Forty cells: one tenth of them marked, and a quarter of that tenth filled. One fortieth, two and a half percent: the zakaah due on wealth held for a lunar year."))
    }
}

/// Forty bars in ten groups of four (bar, gap and group gap in the ratio 1 : 0.6 : 1.8), the last group
/// bracketed and its first bar lit.
private struct ZakahBars: Shape {
    enum Part { case rest, tenth, quarter, bracket }
    let part: Part

    func path(in rect: CGRect) -> Path {
        let inset: CGFloat = 2.5
        let bar = (rect.width - inset) / (40 + 30 * 0.6 + 9 * 1.8)
        let gap = bar * 0.6
        let groupGap = bar * 1.8
        var path = Path()
        var x = rect.minX
        for group in 0..<10 {
            let groupStart = x
            let isTenth = group == 9
            for index in 0..<4 {
                let shape = CGRect(x: x, y: rect.minY + inset, width: bar, height: rect.height - 2 * inset)
                let draws: Bool
                switch part {
                case .rest: draws = !isTenth
                case .tenth: draws = isTenth && index > 0
                case .quarter: draws = isTenth && index == 0
                case .bracket: draws = false
                }
                if draws {
                    path.addRoundedRect(in: shape, cornerSize: CGSize(width: bar / 2, height: bar / 2))
                }
                x += bar + (index < 3 ? gap : 0)
            }
            if part == .bracket && isTenth {
                path.addRoundedRect(in: CGRect(x: groupStart - inset, y: rect.minY,
                                               width: x - groupStart + 2 * inset, height: rect.height),
                                    cornerSize: CGSize(width: 4, height: 4))
            }
            x += groupGap
        }
        return path
    }
}

// MARK: - Inheritance Calculator

/// Inheritance Calculator: the six shares Surah an-Nisa names, as pies, in the two families the
/// scholars of fara'id teach them in: a half, its half and its quarter (½, ¼, ⅛), and two thirds, its
/// half and its quarter (⅔, ⅓, ⅙). Who takes each, by the ayah:
/// - ½ the husband with no child (4:12), an only daughter (4:11), an only full sister (4:176);
/// - ¼ the husband with a child, the wives with none (4:12); ⅛ the wives with a child (4:12);
/// - ⅔ two or more daughters (4:11), two or more sisters (4:176);
/// - ⅓ the mother with no child and fewer than two siblings (4:11), maternal half-siblings together (4:12);
/// - ⅙ the father or the mother beside a child (4:11).
/// The heirs moved out of the drawing on 2026-12-05 (the strips); the calculator under it names them,
/// and VoiceOver still reads them here.
struct InheritanceSharesArt: View {
    @Environment(\.appearance) private var appearance

    private static let shares: [(numerator: Int, denominator: Int)] = [(1, 2), (1, 4), (1, 8), (2, 3), (1, 3), (1, 6)]

    var body: some View {
        let accent = appearance.accent
        return HStack(spacing: 0) {
            ForEach(Self.shares.indices, id: \.self) { index in
                if index == 3 {
                    Rectangle()
                        .fill(accent.opacity(0.25))
                        .frame(width: 1, height: 26)
                }
                share(index, accent: accent)
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 32)
        .artFrame(Text("The six shares Surah an-Nisa names. One half: the husband, an only daughter, an only full sister. One quarter: the husband, the wives. One eighth: the wives. Two thirds: daughters, full sisters. One third: the mother, maternal half-siblings. One sixth: the father, the mother."))
    }

    private func share(_ index: Int, accent: Color) -> some View {
        let share = Self.shares[index]
        return HStack(spacing: 5) {
            ZStack {
                Circle().fill(accent.opacity(0.14))
                PieSlice(fraction: Double(share.numerator) / Double(share.denominator))
                    .fill(artLit(accent))
                Circle().strokeBorder(accent.opacity(0.4), lineWidth: 0.75)
            }
            .frame(width: 20, height: 20)

            ArtFraction(numerator: share.numerator, denominator: share.denominator, size: 10, color: accent)
        }
    }
}

// MARK: - Hijri Date Converter

/// Hijri Date Converter: the twelve lunar months in a row, in order. "The number of months with Allah
/// is twelve; of these, four are sacred" (Quran 9:36), and the four are the lit ones: Muharram, then
/// Rajab alone, then Dhul-Qa'dah and Dhul-Hijjah together at the year's end ("three in succession ...
/// and Rajab of Mudar, between Jumada and Sha'ban", Sahih al-Bukhari 3197). The month of the date on
/// the converter is ringed and named under the row.
struct HijriMonthsGridArt: View {
    @Environment(\.appearance) private var appearance

    /// The Hijri month (1...12) of the date on the converter, ringed; nil rings none.
    let month: Int?

    /// The months' names in the interface language: the app's own spellings in English ("Rabi
    /// al-Awwal"), the calendar's standalone names anywhere else.
    static let names: [String] = {
        if AppLanguage.code.hasPrefix("en") { return hijriMonths.map(\.english.localizedDisplay) }
        let formatter = DateFormatter()
        var calendar = Calendar(identifier: .islamicUmmAlQura)
        calendar.locale = Locale(identifier: AppLanguage.code)
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: AppLanguage.code)
        let symbols = formatter.standaloneMonthSymbols ?? []
        return symbols.count == 12 ? symbols : hijriMonths.map(\.english.localizedDisplay)
    }()

    var body: some View {
        let accent = appearance.accent
        return VStack(spacing: 6) {
            HStack(spacing: 3) {
                ForEach(hijriMonths) { item in
                    tile(item, accent: accent)
                }
            }
            .frame(height: 22)

            HStack(spacing: 5) {
                if let month, (1...12).contains(month) {
                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.9), lineWidth: 1.4)
                        .frame(width: 9, height: 9)
                    Text(verbatim: Self.names[month - 1])
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Spacer(minLength: 6)
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(artLit(accent))
                    .frame(width: 9, height: 9)
                ArtLabel("Sacred", size: 10)
            }
            .frame(height: 13)
        }
        .artFrame(Text("The twelve lunar months in order. Four are sacred: Muharram, Rajab, Dhul-Qa‘dah and Dhul-Hijjah."))
    }

    private func tile(_ item: HijriMonth, accent: Color) -> some View {
        let sacred = item.isSacred
        return Text(verbatim: "\(item.number)".localizedDigits)
            .font(.system(size: 10.5, weight: .bold, design: .rounded))
            .foregroundColor(sacred ? .white : accent)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 6, style: .continuous).fill(accent.opacity(0.12))
                    RoundedRectangle(cornerRadius: 6, style: .continuous).fill(artLit(accent)).opacity(sacred ? 1 : 0)
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(Color.primary.opacity(item.number == month ? 0.9 : 0), lineWidth: 1.6)
            )
    }
}

// MARK: - Islamic Wallpapers

/// Islamic Wallpapers: the screens the wallpapers are made for, at their shapes: a fan of phones, one
/// for each phone wallpaper (1893 by 4096), a laptop and a wide desktop (3840 by 1620), each screen
/// filled with the eight-pointed star, two squares turned on each other, the figure at the heart of
/// Islamic geometric art.
struct WallpaperFormatsArt: View {
    @Environment(\.appearance) private var appearance

    /// How many of the wallpapers are for a phone.
    let phones: Int

    var body: some View {
        let accent = appearance.accent
        let count = min(max(phones, 1), 4)
        let middle = Double(count - 1) / 2
        return HStack(alignment: .bottom, spacing: 26) {
            ZStack(alignment: .bottom) {
                ForEach(0..<count, id: \.self) { index in
                    screen(accent, corner: 3.5)
                        .frame(width: 14, height: 29)
                        .rotationEffect(.degrees((Double(index) - middle) * 13), anchor: .bottom)
                }
            }
            .frame(width: 40, height: 30, alignment: .bottom)

            VStack(spacing: 0) {
                screen(accent, corner: 2).frame(width: 44, height: 27)
                LaptopBase().fill(accent.opacity(0.6)).frame(width: 56, height: 4)
            }

            VStack(spacing: 0) {
                screen(accent, corner: 2).frame(width: 62, height: 26)
                Rectangle().fill(accent.opacity(0.5)).frame(width: 3, height: 3)
                Capsule().fill(accent.opacity(0.6)).frame(width: 18, height: 2)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 32)
        .artFrame(Text("Phones, a laptop and a desktop, each screen filled with an eight-pointed star pattern: the screens the wallpapers are made for."))
    }

    private func screen(_ accent: Color, corner: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: corner, style: .continuous)
            .fill(accent.opacity(0.1))
            .overlay(
                StarLattice(cell: 7)
                    .stroke(accent.opacity(0.55), lineWidth: 0.5)
                    .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            )
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(accent.opacity(0.8), lineWidth: 1.2)
            )
    }
}

/// The eight-pointed star (two squares, one turned through 45 degrees) on a square lattice.
private struct StarLattice: Shape {
    let cell: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let half = cell * 0.34
        let tip = half * 1.414
        var y = rect.minY + cell / 2
        while y < rect.maxY + cell {
            var x = rect.minX + cell / 2
            while x < rect.maxX + cell {
                path.addRect(CGRect(x: x - half, y: y - half, width: 2 * half, height: 2 * half))
                path.move(to: CGPoint(x: x, y: y - tip))
                path.addLine(to: CGPoint(x: x + tip, y: y))
                path.addLine(to: CGPoint(x: x, y: y + tip))
                path.addLine(to: CGPoint(x: x - tip, y: y))
                path.closeSubpath()
                x += cell
            }
            y += cell
        }
        return path
    }
}

/// The laptop's keyboard deck, seen edge on.
private struct LaptopBase: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + 6, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - 6, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - 1.5))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - 2, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + 2, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - 1.5), control: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Islamic Journal

/// Islamic Journal: the last fourteen days, one mark for each, lit on a day the reader wrote an entry
/// and today's ringed, beside "Nun. By the pen" (Quran 68:1, in the mushaf's own text).
///
/// An open notebook with a line inked for each entry until 2026-12-05 (the strips): it drew how many,
/// which the card's figures already say, and nothing of when.
struct JournalDaysArt: View {
    @Environment(\.appearance) private var appearance

    /// How many days ago (0 is today) each day with an entry was, within the strip.
    private let written: Set<Int>
    /// Each column's weekday initial, oldest first, in the interface language.
    private let weekdays: [String]

    private static let days = 14

    init(dates: [Date], now: Date = Date()) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        var written = Set<Int>()
        for date in dates {
            let day = calendar.startOfDay(for: date)
            if let ago = calendar.dateComponents([.day], from: day, to: today).day, (0..<Self.days).contains(ago) {
                written.insert(ago)
            }
        }
        self.written = written

        var named = calendar
        named.locale = Locale(identifier: AppLanguage.code)
        let symbols = named.veryShortWeekdaySymbols
        weekdays = (0..<Self.days).map { column in
            let date = calendar.date(byAdding: .day, value: column - (Self.days - 1), to: today) ?? today
            let weekday = calendar.component(.weekday, from: date) - 1
            return symbols.indices.contains(weekday) ? symbols[weekday] : ""
        }
    }

    var body: some View {
        let accent = appearance.accent
        return HStack(spacing: 12) {
            ArtArabic("نٓۚ وَٱلۡقَلَمِ", size: 14, quran: true, color: accent)
                .fixedSize()

            HStack(spacing: 0) {
                ForEach(0..<Self.days, id: \.self) { column in
                    day(column, accent: accent)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .frame(height: 32)
        .artFrame(Text("The last fourteen days, with a dot lit for each day you wrote in your journal."))
    }

    private func day(_ column: Int, accent: Color) -> some View {
        let ago = Self.days - 1 - column
        let wrote = written.contains(ago)
        return VStack(spacing: 3) {
            ZStack {
                Circle().fill(accent.opacity(0.13))
                Circle().fill(artLit(accent)).opacity(wrote ? 1 : 0)
                Circle().strokeBorder(Color.primary.opacity(ago == 0 ? 0.85 : 0), lineWidth: 1.4)
            }
            .frame(width: 13, height: 13)

            Text(verbatim: weekdays[column])
                .font(.system(size: 8.5, weight: .semibold))
                .foregroundColor(ago == 0 ? .primary : .secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}

// MARK: - Miracles of the Quran

/// Miracles of the Quran: the ayah the library opens on, drawn. "We will show them Our signs in the
/// horizons and within themselves" (Quran 41:53): its two phrases in the mushaf's text either side of a
/// horizon, with the library's own fields set beside the phrase that holds them (their symbols are the
/// field list's): the heavens, the rain, the earth's layers, water, plants and animals in the horizons,
/// and the embryo, the heart and the body's cells within. English, like the page (`AppLanguage.article`).
struct MiraclesHorizonsArt: View {
    @Environment(\.appearance) private var appearance

    private static let horizons = ["cloud.rain", "star", "sparkles", "square.stack.3d.up", "drop", "leaf",
                                   artSymbol("pawprint", or: "hare")]
    private static let selves = [artSymbol("figure.and.child.holdinghands", or: "person.2"), "heart",
                                 artSymbol("allergens", or: "circle.hexagongrid")]

    var body: some View {
        let accent = appearance.accent
        return VStack(alignment: .leading, spacing: 0) {
            row("فِي ٱلۡأٓفَاقِ", symbols: Self.horizons, accent: accent)
            Horizon()
                .stroke(accent.opacity(0.45), style: StrokeStyle(lineWidth: 1, lineCap: .round))
                .frame(height: 6)
            row("وَفِيٓ أَنفُسِهِمۡ", symbols: Self.selves, accent: accent)
        }
        .frame(height: 46)
        .environment(\.layoutDirection, .leftToRight)
        .artFrame(Text(verbatim: AppLanguage.article("Quran 41:53 as a horizon: above it, the signs in the horizons, the heavens, the rain, the earth's layers, water, plants and animals; below it, the signs within themselves, the embryo, the heart and the body's cells.")))
    }

    private func row(_ arabic: String, symbols: [String], accent: Color) -> some View {
        HStack(spacing: 0) {
            ArtArabic(arabic, size: 13, quran: true, color: accent)
                .frame(width: 92, height: 20, alignment: .leading)
            HStack(spacing: 15) {
                ForEach(symbols, id: \.self) { name in
                    Image(systemName: name)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(accent.opacity(0.85))
                        .frame(width: 14)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

/// A horizon that bows up a little in the middle, as the earth's edge does.
private struct Horizon: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY), control: CGPoint(x: rect.midX, y: rect.minY - rect.height * 0.6))
        return path
    }
}

// MARK: - Miracles of the Prophets

/// Miracles of the Prophets: the house of prophethood, with its last brick. "My likeness among the
/// prophets before me is that of a man who built a house, made it fine and beautiful, except for the
/// place of one brick in a corner ... I am that brick, and I am the last of the prophets" (Sahih
/// al-Bukhari 3535). Two courses of bricks, each a prophet with the sign the library tells (in its
/// order): Nuh's ark, Hud's wind, Ibrahim's fire made cool, Yusuf's dream, Musa's sea, Dawud's armour,
/// Sulayman's birds, Yunus's fish, Zakariya's son, 'Isa's healing of the blind. The corner brick is the
/// Prophet ﷺ, lit. English, like the page (`AppLanguage.article`).
struct ProphetsLastBrickArt: View {
    @Environment(\.appearance) private var appearance

    private struct Brick {
        let name: String
        let symbol: String
    }

    private static let lower = [
        Brick(name: "Nūḥ", symbol: artSymbol("sailboat", or: "drop")),
        Brick(name: "Hūd", symbol: "wind"),
        Brick(name: "Ibrāhīm", symbol: "flame"),
        Brick(name: "Yūsuf", symbol: "moon.stars"),
        Brick(name: "Mūsā", symbol: artSymbol("water.waves", or: "drop")),
    ]
    private static let upper = [
        Brick(name: "Dāwūd", symbol: "shield"),
        Brick(name: "Sulaymān", symbol: artSymbol("bird", or: "leaf")),
        Brick(name: "Yūnus", symbol: artSymbol("fish", or: "drop")),
        Brick(name: "Zakariyyā", symbol: artSymbol("figure.and.child.holdinghands", or: "person.2")),
        Brick(name: "ʿĪsā", symbol: "eye"),
    ]
    private static let course: CGFloat = 19
    private static let lastWidth: CGFloat = 78

    var body: some View {
        let accent = appearance.accent
        return VStack(spacing: 3) {
            HStack(spacing: 3) {
                ForEach(Self.upper.indices, id: \.self) { brick(Self.upper[$0], accent: accent) }
                lastBrick(accent)
                    .frame(width: Self.lastWidth)
            }
            // The lower course is laid half a brick along, as a wall is.
            HStack(spacing: 3) {
                plain(accent).frame(width: 16)
                ForEach(Self.lower.indices, id: \.self) { brick(Self.lower[$0], accent: accent) }
                // Under the corner, his own words for it: "I am that brick."
                plain(accent)
                    .overlay(ArtArabic("فَأَنَا اللَّبِنَةُ", size: 10.5, color: accent).padding(.horizontal, 3))
                    .frame(width: Self.lastWidth - 16)
            }
        }
        .frame(height: 2 * Self.course + 3)
        // The house stands as the hadith builds it, in every interface.
        .environment(\.layoutDirection, .leftToRight)
        .artFrame(Text(verbatim: AppLanguage.article("A wall of bricks, each a prophet with one of his signs: Nūḥ's ark, Hūd's wind, Ibrāhīm's fire, Yūsuf's dream, Mūsā's sea, Dāwūd's armour, Sulaymān's birds, Yūnus's fish, Zakariyā's son, ʿĪsā healing the blind. The last brick, at the corner, is Muḥammad, peace and blessings be upon him, with the revelation he was given.")))
    }

    private func brick(_ brick: Brick, accent: Color) -> some View {
        HStack(spacing: 1.5) {
            Image(systemName: brick.symbol)
                .font(.system(size: 7, weight: .semibold))
                .foregroundColor(accent)
            Text(verbatim: AppLanguage.article(brick.name))
                .font(.system(size: 8.5, weight: .semibold))
                .foregroundColor(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.horizontal, 1.5)
        .frame(maxWidth: .infinity)
        .frame(height: Self.course)
        .background(RoundedRectangle(cornerRadius: 3, style: .continuous).fill(accent.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(accent.opacity(0.3), lineWidth: 0.75))
    }

    private func plain(_ accent: Color) -> some View {
        RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(accent.opacity(0.06))
            .overlay(RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(accent.opacity(0.2), lineWidth: 0.75))
            .frame(height: Self.course)
    }

    private func lastBrick(_ accent: Color) -> some View {
        Text(verbatim: AppLanguage.article("Muḥammad \u{FDFA}"))
            .font(.system(size: 9.5, weight: .bold))
            .foregroundColor(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity)
            .frame(height: Self.course)
            .background(RoundedRectangle(cornerRadius: 3, style: .continuous).fill(artLit(accent)))
    }
}

// MARK: - Prophecies of the Prophet

/// Prophecies of the Prophet: a line of time from the first revelation (610), each stop a prophecy from
/// the library fulfilled while people who heard it lived, then our own day, then a dashed line on to
/// the signs still to come. The stops and their years:
/// - 624, Badr: "their assembly will be defeated" (Quran 54:45, revealed years before in Makkah);
/// - 630, Makkah: "He will return you to a place of return" (Quran 28:85; Sahih al-Bukhari 4773);
/// - 651, the last Chosroes dies, his line with him (Sahih al-Bukhari 3618);
/// - 657, 'Ammar killed at Siffin by "the transgressing party" (Sahih al-Bukhari 2812);
/// - 661, al-Hasan reconciles two great parties of Muslims (Sahih al-Bukhari 3629);
/// - today, the barefoot shepherds competing in tall buildings (Sahih Muslim 8), then what is awaited.
/// English, like the page (`AppLanguage.article`).
struct PropheciesTimelineArt: View {
    @Environment(\.appearance) private var appearance

    private enum Kind { case origin, fulfilled, now, awaited }

    private struct Stop {
        let name: String
        let year: String
        let kind: Kind
    }

    private static let stops = [
        Stop(name: "Revealed", year: "610", kind: .origin),
        Stop(name: "Badr", year: "624", kind: .fulfilled),
        Stop(name: "Makkah", year: "630", kind: .fulfilled),
        Stop(name: "Persia", year: "651", kind: .fulfilled),
        Stop(name: "Ṣiffīn", year: "657", kind: .fulfilled),
        Stop(name: "Peace", year: "661", kind: .fulfilled),
        Stop(name: "Today", year: "", kind: .now),
        Stop(name: "", year: "", kind: .awaited),
        Stop(name: "", year: "", kind: .awaited),
    ]

    private static var nowIndex: CGFloat { CGFloat(stops.firstIndex { $0.kind == .now } ?? 0) }
    /// The rail runs through the nodes' centres, under the names.
    private static let nameRow: CGFloat = 11
    private static let node: CGFloat = 15
    private static var railY: CGFloat { nameRow + 3 + node / 2 }

    var body: some View {
        let accent = appearance.accent
        let count = CGFloat(Self.stops.count)
        let gap = Self.node / 2 + 1.5
        return ZStack(alignment: .top) {
            Rail(count: count, from: 0, to: Self.nowIndex - 1.3, y: Self.railY, gap: gap)
                .stroke(accent.opacity(0.6), lineWidth: 2)
            Rail(count: count, from: Self.nowIndex - 0.7, to: Self.nowIndex, y: Self.railY, gap: gap)
                .stroke(accent.opacity(0.6), lineWidth: 2)
            Rail(count: count, from: Self.nowIndex, to: count - 1, y: Self.railY, gap: gap)
                .stroke(accent.opacity(0.45), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [3, 4]))

            ArtColumns(Self.stops.count, alignment: .top) { index in
                column(Self.stops[index], accent: accent)
            }
        }
        .frame(height: Self.nameRow + 3 + Self.node + 3 + 10)
        // Time runs left to right, as on the page.
        .environment(\.layoutDirection, .leftToRight)
        .artFrame(Text(verbatim: AppLanguage.article("A timeline from the first revelation in 610: prophecies fulfilled at Badr in 624, at the return to Makkah in 630, in the end of the Persian kings in 651, in ʿAmmār's death in 657 and al-Ḥasan's peace in 661, signs seen in our own day, and a dashed line on to the signs still to come.")))
    }

    private func column(_ stop: Stop, accent: Color) -> some View {
        VStack(spacing: 3) {
            ArtLabel(article: stop.name, size: 8.5, weight: .bold, color: stop.kind == .fulfilled ? .primary : accent)
                .frame(height: Self.nameRow)
            node(stop.kind, accent: accent)
                .frame(width: Self.node, height: Self.node)
            ArtLabel(verbatim: stop.year, size: 8.5, weight: .semibold)
                .frame(height: 10)
        }
    }

    @ViewBuilder
    private func node(_ kind: Kind, accent: Color) -> some View {
        switch kind {
        case .origin:
            Circle().fill(accent.opacity(0.6)).padding(3)
        case .fulfilled:
            Image(systemName: "checkmark")
                .font(.system(size: 7.5, weight: .heavy))
                .foregroundColor(.white)
                .frame(width: Self.node, height: Self.node)
                .background(Circle().fill(artLit(accent)))
        case .now:
            Image(systemName: "hourglass")
                .font(.system(size: 7.5, weight: .bold))
                .foregroundColor(accent)
                .frame(width: Self.node, height: Self.node)
                .overlay(Circle().strokeBorder(accent, lineWidth: 1.5))
        case .awaited:
            Circle()
                .strokeBorder(accent.opacity(0.55), style: StrokeStyle(lineWidth: 1.2, dash: [2, 2]))
        }
    }
}

// MARK: - Sunnahs of the Prophet

/// Sunnahs of the Prophet: his day as one bar from midnight to midnight, the night faint and the day
/// bright, with sunnahs from the library set over the hours they belong to: the siwak on rising, the
/// night prayer and Witr in the last part of the night, the two rak'ahs before Fajr, Duha, the evening
/// remembrances, sleeping soon after 'Isha, and lying down on the right side. Each rests on the
/// narration its article quotes. English, like the page (`AppLanguage.article`).
struct SunnahDayDialArt: View {
    @Environment(\.appearance) private var appearance

    /// Each sunnah's sign at its time, in half hours from midnight (0...47): waking with the siwak at
    /// 2:00, the night prayer and Witr at 3:30, the two rak'ahs before Fajr at 5:00, Duha at 9:00, the
    /// evening remembrances at 17:00, sleep at 21:00 and the right side at 22:30.
    private static let marks: [Int: String] = [
        4: artSymbol("alarm.fill", or: "bell.fill"),
        7: "moon.stars.fill",
        10: "sparkle",
        18: "sun.max.fill",
        34: "sunset.fill",
        42: "bed.double.fill",
        45: "moon.zzz.fill",
    ]
    /// The prayers under the bar, at their times in half hours.
    private static let prayers: [Int: String] = [10: "Fajr", 25: "Dhuhr", 36: "Maghrib"]

    var body: some View {
        let accent = appearance.accent
        return VStack(spacing: 3) {
            ArtColumns(48, alignment: .bottom) { slot in
                if let symbol = Self.marks[slot] {
                    Image(systemName: symbol)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(accent)
                }
            }
            .frame(height: 14)

            Capsule()
                .fill(LinearGradient(stops: [
                    .init(color: accent.opacity(0.14), location: 0),
                    .init(color: accent.opacity(0.14), location: 0.19),
                    .init(color: accent.opacity(0.55), location: 0.3),
                    .init(color: accent.opacity(0.7), location: 0.5),
                    .init(color: accent.opacity(0.55), location: 0.7),
                    .init(color: accent.opacity(0.14), location: 0.8),
                    .init(color: accent.opacity(0.14), location: 1),
                ], startPoint: .leading, endPoint: .trailing))
                .frame(height: 7)

            ArtColumns(48, alignment: .top) { slot in
                if let prayer = Self.prayers[slot] {
                    ArtLabel(article: prayer, size: 8.5)
                }
            }
            .frame(height: 10)
        }
        .frame(height: 38)
        .environment(\.layoutDirection, .leftToRight)
        .artFrame(Text(verbatim: AppLanguage.article("His day from midnight to midnight, the night faint and the day bright: the night prayer and Witr, the siwāk on rising, the two rakʿahs before Fajr, Duha, the evening remembrances, sleeping soon after Isha, and lying down on the right side.")))
    }
}

// MARK: - Proving Islam

/// Proving Islam: the case the library makes, drawn as its hero states it. A human author leaves
/// errors, a fraud leaves motives, a borrowed text leaves its sources, a fragile scripture leaves scars
/// (the chapters on science, the Prophet's character, his sources and preservation). Each is struck
/// through, and they give way to the one explanation left: "a revelation from the Lord of the worlds"
/// (Quran 56:80, in the mushaf's text). The test is the Quran's own: "Had it been from other than
/// Allah, they would have found in it much contradiction" (4:82). English, like the page
/// (`AppLanguage.article`).
struct ProvingFingerprintsArt: View {
    @Environment(\.appearance) private var appearance

    private static let marks: [(english: String, symbol: String)] = [
        ("Errors", "exclamationmark.triangle"),
        ("Motives", "crown"),
        ("Sources", "books.vertical"),
        ("Scars", artSymbol("bandage", or: "cross.case")),
    ]

    var body: some View {
        let accent = appearance.accent
        return HStack(spacing: 8) {
            HStack(spacing: 0) {
                ForEach(Self.marks.indices, id: \.self) { index in
                    VStack(spacing: 3) {
                        ZStack {
                            Circle().fill(accent.opacity(0.1))
                            Image(systemName: Self.marks[index].symbol)
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundColor(accent.opacity(0.6))
                            Capsule()
                                .fill(accent)
                                .frame(width: 1.5, height: 22)
                                .rotationEffect(.degrees(45))
                        }
                        .frame(width: 22, height: 22)
                        ArtLabel(article: Self.marks[index].english, size: 8.5)
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            Image(systemName: "arrow.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(accent.opacity(0.7))

            VStack(spacing: 0) {
                ArtArabic("تَنزِيلٞ مِّن رَّبِّ ٱلۡعَٰلَمِينَ", size: 12, quran: true, color: .white, highlightAllah: false)
                    .frame(height: 20)
                Text(verbatim: "56:80")
                    .font(.system(size: 8, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.85))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background(Capsule().fill(artLit(accent)))
            .fixedSize()
        }
        .frame(height: 40)
        .environment(\.layoutDirection, .leftToRight)
        .artFrame(Text(verbatim: AppLanguage.article("Four fingerprints a human author would leave: errors, motives, sources and scars. None is found, and the four lines meet in the one explanation left: a revelation from the Lord of the worlds, Quran 56:80.")))
    }
}

// MARK: - Arabic Alphabet

/// Arabic Alphabet: a word of the ayah above it (Quran 12:2), عَرَبِيّٗا (ʿarabiyyan, Arabic), taken apart
/// letter by letter, each letter in the shape it has in the word, with its sound and its place. The two
/// things the hero's message names, how a letter is written at the start, middle and end of a word and
/// the marks that give it a vowel, both at work in one real word. Raa never joins the letter after it,
/// so the baa after it starts again; the shaddah doubles the yaa; the last alif is not read as the ayah
/// runs on.
///
/// Chosen 2026-11-30 (Abu: "B") over a version that set 'ayn's four shapes and baa under the four marks
/// side by side. Until that day the twenty-eight letters split into sun and moon letters (Abu: "redraw
/// the art for arabic its lame and not that helpful"): it repeated the alphabet the page lists right
/// under it. One strip since 2026-12-05: the word, then its five pieces, with no tiles round them.
struct ArabicAlphabetArt: View {
    @Environment(\.appearance) private var appearance

    /// Quran 12:2, cut from the Hafs text: U+0639 064E 0631 064E 0628 0650 064A 0651 0657 0627.
    private static let word = "\u{0639}\u{064E}\u{0631}\u{064E}\u{0628}\u{0650}\u{064A}\u{0651}\u{0657}\u{0627}"

    /// From the right: each letter of the word in its joined shape, with its marks, how it is said
    /// (nil for the alif, which is not read), and where in the word it stands.
    private static let parts: [(glyph: String, sound: String?, place: LocalizedStringKey)] = [
        ("\u{0639}\u{064E}\u{0640}", "ʿa", "Start"),
        ("\u{0640}\u{0631}\u{064E}", "ra", "End"),
        ("\u{0628}\u{0650}\u{0640}", "bi", "Start"),
        ("\u{0640}\u{064A}\u{0651}\u{0657}\u{0640}", "yyan", "Middle"),
        ("\u{0640}\u{0627}", nil, "End"),
    ]

    var body: some View {
        let accent = appearance.accent
        return HStack(alignment: .top, spacing: 4) {
            VStack(spacing: 0) {
                ArtArabic(Self.word, size: 24, quran: true, color: accent)
                    .frame(height: 32)
                // The word in Latin letters, for a reader who cannot read the script yet: left out
                // where the interface reads in Arabic script.
                if !AppLanguage.isArabicScript {
                    Text(verbatim: "ʿarabiyyan")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(accent)
                }
            }
            .fixedSize()

            Text(verbatim: "=")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(.secondary)
                .frame(height: 32)
                .padding(.horizontal, 4)

            ForEach(Self.parts.indices, id: \.self) { index in
                piece(index, accent: accent)
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 50, alignment: .top)
        // The word runs from the right in every interface.
        .environment(\.layoutDirection, .rightToLeft)
        .artFrame(Text("A word of the ayah, 'arabiyyan, Arabic, letter by letter: 'ayn at the start, raa at the end, baa starting again, the yaa doubled in the middle, and a silent alif at the end. Raa never joins the letter after it."))
    }

    private func piece(_ index: Int, accent: Color) -> some View {
        let item = Self.parts[index]
        return VStack(spacing: 0) {
            ArtArabic(item.glyph, size: 19, quran: true)
                .frame(height: 30)
            // How each letter is said, as the word under it: left out in an Arabic-script interface.
            if !AppLanguage.isArabicScript {
                if let sound = item.sound {
                    Text(verbatim: sound)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(accent)
                } else {
                    Text("silent")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(.secondary)
                }
            }
            Text(item.place)
                .font(.system(size: 8.5, weight: .medium))
                .foregroundColor(.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        // The piece's own words in the interface's direction, whatever the row's.
        .environment(\.layoutDirection, AppLanguage.isArabicScript ? .rightToLeft : .leftToRight)
    }
}

// MARK: - Tajweed Course

/// One stage of the Tajweed Course as its path draws it: its names, how many of its lessons are done,
/// and which of its chapters are finished.
struct TajweedPathStage: Identifiable {
    let id: String
    let title: String
    let arabic: String
    let lessons: Int
    let done: Int
    let chaptersDone: [Bool]

    /// The four stages before the course pack is parsed (the pack's own names and chapter counts), so
    /// the card has its height from the first frame.
    static var placeholder: [TajweedPathStage] {
        [
            TajweedPathStage(id: "read", title: "Read the letters".localizedDisplay, arabic: "القِرَاءَة",
                             lessons: 0, done: 0, chaptersDone: [false]),
            TajweedPathStage(id: "shape", title: "Shape the letters".localizedDisplay, arabic: "المَخَارِجُ وَالصِّفَات",
                             lessons: 0, done: 0, chaptersDone: [false, false, false]),
            TajweedPathStage(id: "rules", title: "Apply the rules".localizedDisplay, arabic: "الأَحكَام",
                             lessons: 0, done: 0, chaptersDone: [false, false, false, false]),
            TajweedPathStage(id: "mushaf", title: "Read the muSHaf".localizedDisplay, arabic: "الوَقفُ وَالِابتِدَاء",
                             lessons: 0, done: 0, chaptersDone: [false, false]),
        ]
    }
}

/// Tajweed Course: the course's four stages in the classical order it teaches them (read the letters,
/// shape them, apply the rules, read the mushaf), each a numbered bar that fills as its lessons are
/// done; a finished stage's number turns to a tick.
struct TajweedCoursePathArt: View {
    @Environment(\.appearance) private var appearance

    let stages: [TajweedPathStage]

    var body: some View {
        let accent = appearance.accent
        return HStack(alignment: .top, spacing: 8) {
            ForEach(stages.indices, id: \.self) { index in
                stage(index, accent: accent)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(height: 42, alignment: .top)
        .artFrame(Text("The course's four stages: read the letters, shape them, apply the rules, then read the muSHaf. Each stage's bar fills as you finish its lessons."))
    }

    private func stage(_ index: Int, accent: Color) -> some View {
        let stage = stages[index]
        let progress = stage.lessons > 0 ? min(Double(stage.done) / Double(stage.lessons), 1) : 0
        let complete = stage.lessons > 0 && stage.done >= stage.lessons
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                ZStack {
                    Circle().fill(accent.opacity(0.15))
                    Circle().fill(artLit(accent)).opacity(progress > 0 ? 1 : 0)
                    if complete {
                        Image(systemName: "checkmark")
                            .font(.system(size: 7.5, weight: .heavy))
                            .foregroundColor(.white)
                    } else {
                        Text(verbatim: "\(index + 1)".localizedDigits)
                            .font(.system(size: 8.5, weight: .bold, design: .rounded))
                            .foregroundColor(progress > 0 ? .white : accent)
                    }
                }
                .frame(width: 15, height: 15)

                ZStack(alignment: .leading) {
                    Capsule().fill(accent.opacity(0.15))
                    Capsule().fill(artLit(accent))
                        .scaleEffect(x: CGFloat(progress), y: 1, anchor: .leading)
                }
                .frame(height: 4)
                .flipsForRightToLeftLayoutDirection(true)
            }

            Text(verbatim: stage.title)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundColor(.primary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Dhikr & Remembrances

/// Dhikr & Remembrances: "The dearest words to Allah are four: Subhan Allah, Alhamdulillah, La ilaha
/// illa Allah and Allahu Akbar. It does not matter which of them you begin with" (Sahih Muslim 2137).
/// The four side by side, each in Arabic with how it is said beneath.
struct DhikrFourWordsArt: View {
    @Environment(\.appearance) private var appearance

    private static let words: [(arabic: String, said: String)] = [
        ("سُبحَانَ اللَّهِ", "Subḥāna llāh"),
        ("الحَمدُ لِلَّهِ", "Al-ḥamdu li-llāh"),
        ("لَا إِلَٰهَ إِلَّا اللَّهُ", "Lā ilāha illā llāh"),
        ("اللَّهُ أَكبَرُ", "Allāhu akbar"),
    ]

    var body: some View {
        let accent = appearance.accent
        return HStack(spacing: 0) {
            ForEach(Self.words.indices, id: \.self) { index in
                if index > 0 {
                    Rectangle()
                        .fill(accent.opacity(0.25))
                        .frame(width: 1, height: 24)
                }
                VStack(spacing: 1) {
                    ArtArabic(Self.words[index].arabic, size: 14, color: accent)
                        .frame(height: 22)
                    Text(verbatim: Self.words[index].said)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .padding(.horizontal, 3)
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 36)
        .artFrame(Text("The four words most beloved to Allah: SubHaanAllah, AlHamdulillah, La ilaaha illallah and Allahu Akbar. It does not matter which you begin with."))
    }
}

// MARK: - Stories of the Prophets

/// Stories of the Prophets: the twenty-five prophets the Quran names, as twenty-five marks along one
/// arc of time, from Adam to Muhammad ﷺ in the order they lived, the library's order. Eighteen are
/// named in one passage (Quran 6:83-86); Adam, Idris, Hud, Salih, Shu'ayb, Dhul-Kifl and Muhammad ﷺ
/// elsewhere. The five of firm resolve stand larger and lit: "So be patient, as those of firm resolve
/// among the messengers were patient" (Quran 46:35), the five the covenant names, "from you, and from
/// Nuh, Ibrahim, Musa and 'Isa son of Maryam" (Quran 33:7). The line is dashed before the last, who
/// came "after an interval of the messengers" (Quran 5:19). English, like the library
/// (`AppLanguage.article`).
struct ProphetStoriesArt: View {
    @Environment(\.appearance) private var appearance

    private static let names = [
        "Ādam", "Idrīs", "Nūḥ", "Hūd", "Ṣāliḥ", "Ibrāhīm", "Lūṭ", "Ismāʿīl", "Isḥāq", "Yaʿqūb", "Yūsuf",
        "Ayyūb", "Shuʿayb", "Mūsā", "Hārūn", "Dhul-Kifl", "Dāwūd", "Sulaymān", "Ilyās", "Alyasaʿ", "Yūnus",
        "Zakariyyā", "Yaḥyā", "ʿĪsā", "Muḥammad",
    ]
    /// Nuh, Ibrahim, Musa, 'Isa and Muhammad ﷺ: the five of firm resolve (Quran 46:35, 33:7).
    private static let firm: Set<Int> = [2, 5, 13, 23, 24]
    /// A slot for each prophet and one more, empty, before the last: the interval (Quran 5:19).
    private static let slots = 26
    private static var last: Int { names.count - 1 }
    /// How far the arc's middle rises over its ends.
    private static let rise: CGFloat = 5
    private static let markRow: CGFloat = 20

    /// The prophet in `slot`; nil for the interval before the last.
    private static func prophet(_ slot: Int) -> Int? {
        if slot < last { return slot }
        return slot == slots - 1 ? last : nil
    }

    fileprivate static func lift(_ slot: Int) -> CGFloat {
        rise * CGFloat(sin(Double.pi * (Double(slot) + 0.5) / Double(slots)))
    }

    private static func radius(_ index: Int) -> CGFloat {
        if index == last { return 5.5 }
        if firm.contains(index) { return 4.5 }
        return index == 0 ? 3.5 : 2.1
    }

    var body: some View {
        let accent = appearance.accent
        return VStack(spacing: 0) {
            // The four of firm resolve between the ends, named over their marks.
            ArtColumns(Self.slots, alignment: .bottom) { slot in
                if let index = Self.prophet(slot), Self.firm.contains(index), index != Self.last {
                    ArtLabel(article: Self.names[index], size: 9, weight: .bold, color: .primary)
                        .offset(y: -Self.lift(slot))
                }
            }
            .frame(height: 11)

            ZStack {
                StoriesArc(slots: Self.slots, solidTo: Self.slots - 3, rise: Self.rise)
                    .stroke(accent.opacity(0.35), lineWidth: 1)
                StoriesArc(slots: Self.slots, solidTo: Self.slots - 3, rise: Self.rise, dashedPart: true)
                    .stroke(accent.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [2, 2.5]))
                ArtColumns(Self.slots) { slot in
                    if let index = Self.prophet(slot) {
                        mark(index, accent: accent)
                            .offset(y: -Self.lift(slot))
                    }
                }
            }
            .frame(height: Self.markRow)

            HStack {
                ArtLabel(article: Self.names[0], size: 9, weight: .bold, color: .primary)
                Spacer(minLength: 8)
                ArtLabel(article: Self.names[Self.last], size: 9, weight: .bold, color: accent)
            }
            .frame(height: 11)
        }
        .padding(.top, Self.rise)
        .environment(\.layoutDirection, .leftToRight)
        .artFrame(Text(verbatim: AppLanguage.article("The twenty-five prophets named in the Quran along one arc of time, from Ādam to Muḥammad, peace and blessings be upon him. The five of firm resolve stand larger: Nūḥ, Ibrāhīm, Mūsā, ʿĪsā and Muḥammad.")))
    }

    private func mark(_ index: Int, accent: Color) -> some View {
        let radius = Self.radius(index)
        let lit = Self.firm.contains(index)
        return ZStack {
            Circle().fill(accent.opacity(index == 0 ? 0.75 : 0.5))
            Circle().fill(artLit(accent)).opacity(lit ? 1 : 0)
        }
        .frame(width: 2 * radius, height: 2 * radius)
    }
}

/// The line under the prophets' marks: through each slot's centre at its height on the arc, solid up to
/// `solidTo` and dashed after it (`dashedPart`).
private struct StoriesArc: Shape {
    let slots: Int
    let solidTo: Int
    let rise: CGFloat
    var dashedPart = false

    func path(in rect: CGRect) -> Path {
        let slot = rect.width / CGFloat(slots)
        func point(_ index: Int) -> CGPoint {
            let lift = rise * CGFloat(sin(Double.pi * (Double(index) + 0.5) / Double(slots)))
            return CGPoint(x: rect.minX + slot * (CGFloat(index) + 0.5), y: rect.midY - lift)
        }
        var path = Path()
        let range = dashedPart ? solidTo...(slots - 1) : 0...solidTo
        path.move(to: point(range.lowerBound))
        for index in range.dropFirst() {
            path.addLine(to: point(index))
        }
        return path
    }
}

// MARK: - Sahabah, Ahlul Bayt & Salaf

/// Sahabah, Ahlul Bayt & Salaf: "The best of people is my generation, then those who follow them, then
/// those who follow them" (Sahih al-Bukhari 2652). The three generations along one line, each a step
/// fainter than the one before it: the Sahabah, the Tabi'un and the Atba' at-Tabi'in, together the
/// Salaf, each with the hadith's own words for it. English, like the library (`AppLanguage.article`).
struct BestGenerationsArt: View {
    @Environment(\.appearance) private var appearance

    private static let tiers: [(name: String, words: String)] = [
        ("Ṣaḥābah", "My generation"),
        ("Tābiʿūn", "Then those who follow them"),
        ("Atbāʿ at-Tābiʿīn", "Then those who follow them"),
    ]
    /// The first fullest.
    private static let ink: [Double] = [1, 0.62, 0.38]
    private static let medallion: CGFloat = 20

    var body: some View {
        let accent = appearance.accent
        return ZStack(alignment: .top) {
            Rail(count: 3, from: 0, to: 2, y: Self.medallion / 2, gap: Self.medallion / 2 + 4)
                .stroke(accent.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [2, 3]))

            HStack(alignment: .top, spacing: 0) {
                ForEach(Self.tiers.indices, id: \.self) { index in
                    VStack(spacing: 2) {
                        Text(verbatim: "\(index + 1)")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .frame(width: Self.medallion, height: Self.medallion)
                            .background(Circle().fill(accent.opacity(Self.ink[index])))
                        ArtLabel(article: Self.tiers[index].name, size: 10.5, weight: .bold, color: .primary)
                        ArtLabel(article: Self.tiers[index].words, size: 8.5)
                    }
                    .padding(.horizontal, 3)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .frame(height: 46)
        .environment(\.layoutDirection, .leftToRight)
        .artFrame(Text(verbatim: AppLanguage.article("The three best generations as three tiers, the first the fullest: the Ṣaḥābah, the Prophet's generation, then the Tābiʿūn who followed them, then the Atbāʿ at-Tābiʿīn who followed them.")))
    }
}

// MARK: - Refuting Religions

/// Refuting Religions: "And this is My path, straight, so follow it, and do not follow the other ways,
/// for they will separate you from His way" (Quran 6:153), drawn as Ibn Mas'ud describes the Prophet ﷺ
/// drawing it: he drew a line and said, "This is the path of Allah," then drew lines to its right and
/// its left and said, "These are paths, on each of which is a devil calling to it," then recited the
/// ayah (Musnad Ahmad, an-Nasa'i, ad-Darimi; Mishkat al-Masabih 166, its chain graded hasan). One
/// straight path in the accent, and short paths leaving it on both sides, each bending away from it and
/// ending at its caller. English, like the library (`AppLanguage.article`).
struct StraightPathArt: View {
    @Environment(\.appearance) private var appearance

    var body: some View {
        let accent = appearance.accent
        return VStack(spacing: 3) {
            ZStack {
                PathWays(part: .ways)
                    .stroke(accent.opacity(0.35), style: StrokeStyle(lineWidth: 1, lineCap: .round))
                PathWays(part: .callers)
                    .stroke(accent.opacity(0.55), lineWidth: 0.9)
                StraightArrow()
                    .fill(artLit(accent))
            }
            .frame(height: 28)

            HStack {
                ArtLabel(article: "The path of Allah \u{00B7} 6:153", size: 9, weight: .bold, color: accent)
                Spacer(minLength: 8)
                ArtLabel(article: "Side paths, a devil on each", size: 9)
            }
            .frame(height: 11)
        }
        .environment(\.layoutDirection, .leftToRight)
        .artFrame(Text(verbatim: AppLanguage.article("One straight path, the path of Allah, with short paths leaving it on both sides and a devil calling on each, as the Prophet, peace and blessings be upon him, drew it for Quran 6:153.")))
    }
}

/// The straight path: a bar the height of a stroke, with its arrowhead.
private struct StraightArrow: Shape {
    func path(in rect: CGRect) -> Path {
        let y = rect.midY
        let half: CGFloat = 1.2
        let head: CGFloat = 7
        var path = Path()
        path.addRoundedRect(in: CGRect(x: rect.minX, y: y - half, width: rect.width - head + 1, height: 2 * half),
                            cornerSize: CGSize(width: half, height: half))
        path.move(to: CGPoint(x: rect.maxX, y: y))
        path.addLine(to: CGPoint(x: rect.maxX - head, y: y - head * 0.6))
        path.addLine(to: CGPoint(x: rect.maxX - head, y: y + head * 0.6))
        path.closeSubpath()
        return path
    }
}

private struct PathWays: Shape {
    enum Part { case ways, callers }
    let part: Part

    /// Where each path leaves (a fraction of the width) and how far it climbs from the straight one, as a
    /// fraction of the room above or below it: over it when positive, under it when negative.
    private static let ways: [(at: CGFloat, rise: CGFloat)] = [
        (0.08, 0.8), (0.15, -0.7), (0.22, 1), (0.29, -0.85), (0.36, 0.7), (0.43, -0.95),
        (0.5, 0.85), (0.57, -0.7), (0.64, 0.95), (0.71, -0.8), (0.78, 0.72), (0.85, -0.92),
    ]
    private static let caller: CGFloat = 2

    func path(in rect: CGRect) -> Path {
        let room = rect.height / 2 - Self.caller - 0.5
        var path = Path()
        for way in Self.ways {
            let rise = way.rise * room
            let start = CGPoint(x: rect.minX + rect.width * way.at, y: rect.midY)
            let reach = abs(rise) * 1.6
            let end = CGPoint(x: start.x + reach, y: rect.midY - rise)
            switch part {
            case .ways:
                let control = CGPoint(x: start.x + reach * 0.6, y: rect.midY - rise * 0.12)
                // Stop at the caller's ring, not inside it.
                let dx = end.x - control.x
                let dy = end.y - control.y
                let length = max((dx * dx + dy * dy).squareRoot(), 1)
                path.move(to: start)
                path.addQuadCurve(to: CGPoint(x: end.x - dx / length * Self.caller, y: end.y - dy / length * Self.caller),
                                  control: control)
            case .callers:
                path.addEllipse(in: CGRect(x: end.x - Self.caller, y: end.y - Self.caller,
                                           width: 2 * Self.caller, height: 2 * Self.caller))
            }
        }
        return path
    }
}

// MARK: - Preservation of the Quran

/// Preservation of the Quran: "Indeed, it is We who sent down the Reminder, and indeed, We will be its
/// guardian" (Quran 15:9), and the two ways it was kept, side by side from the revelation (610) to
/// today. In the hearts, "clear ayat in the breasts of those given knowledge" (Quran 29:49): a line of
/// dots, a memoriser in every generation, never broken. On the page, with its milestones, every date
/// approximate: the whole gathered into one copy under Abu Bakr after al-Yamamah (632; Sahih al-Bukhari
/// 4986), the copies 'Uthman sent to the cities (~650; Sahih al-Bukhari 4987), the dots that tell the
/// letters apart (~690, under the Umayyads), and the vowel signs still written today, al-Khalil ibn
/// Ahmad's (~770). The same Quran stands at both ends. English, like the library (`AppLanguage.article`).
struct QuranTwoWaysArt: View {
    @Environment(\.appearance) private var appearance

    private static let stops: [(name: String, year: String)] = [
        ("Revealed", "610"),
        ("Abū Bakr", "632"),
        ("ʿUthmān", "~650"),
        ("Dots", "~690"),
        ("Vowels", "~770"),
        ("Today", ""),
    ]
    /// The two lines, in points from the drawing's top.
    private static let heartsY: CGFloat = 4.5
    private static let pageY: CGFloat = 17
    private static let node: CGFloat = 9

    var body: some View {
        let accent = appearance.accent
        let count = CGFloat(Self.stops.count)
        return HStack(alignment: .top, spacing: 6) {
            VStack(spacing: 3.5) {
                Image(systemName: "heart.fill")
                Image(systemName: "book.closed.fill")
            }
            .font(.system(size: 8.5, weight: .semibold))
            .foregroundColor(accent)
            .frame(height: 22, alignment: .top)

            ZStack(alignment: .top) {
                // In the hearts: unbroken, through every generation.
                Rail(count: count, from: 0, to: count - 1, y: Self.heartsY)
                    .stroke(accent.opacity(0.75), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [0.1, 4.5]))
                // On the page, its long last stretch cut short.
                Rail(count: count, from: 0, to: count - 1.65, y: Self.pageY, gap: Self.node / 2 + 1.5)
                    .stroke(accent.opacity(0.6), lineWidth: 2)
                Rail(count: count, from: count - 1.35, to: count - 1, y: Self.pageY, gap: Self.node / 2 + 1.5)
                    .stroke(accent.opacity(0.6), lineWidth: 2)

                ArtColumns(Self.stops.count, alignment: .top) { index in
                    VStack(spacing: 2) {
                        ZStack {
                            Circle().strokeBorder(accent.opacity(0.75), lineWidth: 1.5)
                            Circle().fill(artLit(accent)).opacity(index == 0 || index == Self.stops.count - 1 ? 1 : 0)
                        }
                        .frame(width: Self.node, height: Self.node)
                        ArtLabel(article: Self.stops[index].name, size: 9, weight: .bold, color: .primary)
                        ArtLabel(verbatim: Self.stops[index].year, size: 8.5)
                    }
                    .padding(.top, Self.pageY - Self.node / 2)
                }
            }
        }
        .frame(height: 46)
        .environment(\.layoutDirection, .leftToRight)
        .artFrame(Text(verbatim: AppLanguage.article("The Quran kept two ways, side by side from its revelation in 610 to today: in the hearts, memorised in every generation, and on the page, gathered under Abū Bakr in 632, copied under ʿUthmān around 650, given its dots around 690 and its vowel signs around 770.")))
    }
}

// MARK: - Science of Hadith

/// Science of Hadith: the five conditions of a sahih hadith in Ibn as-Salah's definition, the one the
/// library's chapter on them opens with: "the musnad hadith whose chain is connected by the transmission
/// of an upright, precise narrator from an upright, precise narrator to its end, and which is neither
/// shadh nor mu'allal" ('Ulum al-Hadith). Five ticked links of one chain (ittisal as-sanad, 'adalah,
/// dabt, no shudhudh, no 'illah) leading to the grade they earn together, and only together: sahih.
/// English, like the library (`AppLanguage.article`).
struct SahihConditionsArt: View {
    @Environment(\.appearance) private var appearance

    private static let conditions = ["Connected", "Upright", "Precise", "No shudhūdh", "No ʿillah"]
    private static let tick: CGFloat = 18

    var body: some View {
        let accent = appearance.accent
        let count = CGFloat(Self.conditions.count)
        return HStack(spacing: 6) {
            ZStack(alignment: .top) {
                Rail(count: count, from: 0, to: count - 1, y: Self.tick / 2)
                    .stroke(accent.opacity(0.4), lineWidth: 1.5)
                ArtColumns(Self.conditions.count, alignment: .top) { index in
                    VStack(spacing: 3) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 8, weight: .heavy))
                            .foregroundColor(.white)
                            .frame(width: Self.tick, height: Self.tick)
                            .background(Circle().fill(artLit(accent)))
                        ArtLabel(article: Self.conditions[index], size: 8.5)
                    }
                }
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(accent.opacity(0.6))
                .frame(height: Self.tick)
                .frame(maxHeight: .infinity, alignment: .top)

            VStack(spacing: 1) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(artLit(accent))
                ArtCaption(article: "SAHIH")
            }
            .fixedSize()
        }
        .frame(height: 34)
        .environment(\.layoutDirection, .leftToRight)
        .artFrame(Text(verbatim: AppLanguage.article("The five conditions of a Ṣaḥīḥ hadith, all met: a connected chain, upright narrators, precise narrators, no irregularity and no hidden defect. Together they make it Ṣaḥīḥ.")))
    }
}

// MARK: - The Domino Process

/// The Domino Process: the library's one argument (adapted from the Domino Process dawah workshops) as
/// seven dominoes, each toppled by the one before it, the seven steps its opening card names: something
/// exists (Reality), something exists necessarily (Necessary), it has will and knowledge (Creator), it is
/// one (One), it has spoken (Revelation), its word can be tested (Which?), and one revelation passes
/// every test (Islam). No step may be skipped, as the Pillars page's own Domino Effect puts it, and
/// nobody is asked to assume Islam at the start. A still of the fall, drawn, never animated: the first
/// leans furthest, the last still stands, lit. English, like the library (`AppLanguage.article`).
struct DominoesArt: View {
    @Environment(\.appearance) private var appearance

    private static let steps = ["Reality", "Necessary", "Creator", "One", "Revelation", "Which?", "Islam"]
    /// Each domino's lean in degrees, pivoting on its front foot: the first furthest over, the last upright.
    private static let tilts: [Double] = [48, 40, 32, 24, 16, 8, 0]
    private static let domino = CGSize(width: 10, height: 22)

    private static var last: Int { steps.count - 1 }

    var body: some View {
        let accent = appearance.accent
        return HStack(alignment: .bottom, spacing: 0) {
            ForEach(Self.steps.indices, id: \.self) { index in
                VStack(spacing: 4) {
                    domino(index, accent: accent)
                        .rotationEffect(.degrees(Self.tilts[index]), anchor: .bottomTrailing)
                        .frame(height: Self.domino.height, alignment: .bottom)
                    ArtLabel(article: Self.steps[index], size: 8.5, weight: index == Self.last ? .bold : .semibold,
                             color: index == Self.last ? accent : nil)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 38)
        .environment(\.layoutDirection, .leftToRight)
        .artFrame(Text(verbatim: AppLanguage.article("Seven dominoes falling one into the next: reality, the necessary, a Creator, that He is One, revelation, which revelation, and Islam.")))
    }

    private func domino(_ index: Int, accent: Color) -> some View {
        let isLast = index == Self.last
        return ZStack {
            RoundedRectangle(cornerRadius: 2.5, style: .continuous).fill(accent.opacity(0.16))
            RoundedRectangle(cornerRadius: 2.5, style: .continuous).fill(artLit(accent)).opacity(isLast ? 1 : 0)
            RoundedRectangle(cornerRadius: 2.5, style: .continuous).strokeBorder(accent.opacity(isLast ? 0 : 0.5), lineWidth: 0.9)
            VStack(spacing: 3) {
                Circle().frame(width: 2.6, height: 2.6)
                Rectangle().frame(width: 6, height: 0.8)
                Circle().frame(width: 2.6, height: 2.6).opacity(0)
            }
            .foregroundColor(isLast ? .white : accent.opacity(0.8))
        }
        .frame(width: Self.domino.width, height: Self.domino.height)
    }
}

#if DEBUG
/// `-artGallery` (DEBUG): every hero drawing rendered on its own into Documents/art/<scheme>-<name>.png,
/// at the width a drawing has inside a hero card on an iPhone, in the dark and the light appearance.
/// The way to look at all of them in one launch: on their screens each sits a scroll apart, and a
/// simulator screenshot shows one at a time.
enum ResourceArtGallery {
    @MainActor
    static func exportIfAsked() async {
        guard ProcessInfo.processInfo.arguments.contains("-artGallery") else { return }
        guard #available(iOS 16.0, *) else { return }
        try? await Task.sleep(nanoseconds: 5_000_000_000)
        let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("art")
        try? FileManager.default.removeItem(at: folder)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let day: TimeInterval = 86_400
        let now = Date()
        let pieces: [(String, AnyView)] = [
            ("01-alphabet", AnyView(ArabicAlphabetArt())),
            ("02-course", AnyView(TajweedCoursePathArt(stages: TajweedPathStage.placeholder))),
            ("03-dhikr", AnyView(DhikrFourWordsArt())),
            ("04-dua", AnyView(DuaAnswerHoursArt())),
            ("05-tasbih", AnyView(TasbihBeadsArt())),
            ("06-names", AnyView(NamesRosetteArt(favorites: [1, 2, 33, 48, 70]))),
            ("07-zakah", AnyView(ZakahQuarterTenthArt())),
            ("08-inheritance", AnyView(InheritanceSharesArt())),
            ("09-hijri", AnyView(HijriMonthsGridArt(month: 6))),
            ("10-wallpapers", AnyView(WallpaperFormatsArt(phones: 3))),
            ("11-journal", AnyView(JournalDaysArt(dates: [now, now - day, now - 3 * day, now - 4 * day, now - 9 * day]))),
            ("12-stories", AnyView(ProphetStoriesArt())),
            ("13-generations", AnyView(BestGenerationsArt())),
            ("14-preservation", AnyView(QuranTwoWaysArt())),
            ("15-hadith", AnyView(SahihConditionsArt())),
            ("16-proving", AnyView(ProvingFingerprintsArt())),
            ("17-domino", AnyView(DominoesArt())),
            ("18-religions", AnyView(StraightPathArt())),
            ("19-miracles", AnyView(MiraclesHorizonsArt())),
            ("20-prophets", AnyView(ProphetsLastBrickArt())),
            ("21-prophecies", AnyView(PropheciesTimelineArt())),
            ("22-sunnahs", AnyView(SunnahDayDialArt())),
        ]
        var written = 0
        for scheme in [ColorScheme.dark, .light] {
            for (name, piece) in pieces {
                let card = piece
                    .frame(width: 335)
                    .padding(14)
                    .background(scheme == .dark ? Color(white: 0.09) : Color(white: 0.96))
                    .environment(\.colorScheme, scheme)
                let renderer = ImageRenderer(content: card)
                renderer.scale = 2
                guard let data = renderer.uiImage?.pngData() else { continue }
                let label = scheme == .dark ? "dark" : "light"
                if (try? data.write(to: folder.appendingPathComponent("\(label)-\(name).png"))) != nil { written += 1 }
            }
        }
        NSLog("ARTGALLERY wrote %d drawings to %@", written, folder.path)
    }
}
#endif
#endif
