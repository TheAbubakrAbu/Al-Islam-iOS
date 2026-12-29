#if os(iOS)
import SwiftUI

// Quran Stats page's pictures beyond its first charts (Abu, 2026-12-14: "diagrams galore for
// Quran go go gooooo diagrams artwork graphics explanations beauty pretty everything"): the whole mushaf
// as a wheel of its manzils, juz and surahs; every ayah's length as one waveform; the letters that open
// 29 surahs; the places of prostration; and the ayahs said again word for word. Each reads one
// `MushafAtlas`, built from the Hafs text the reader shows, so a place here and a page there agree.

// MARK: - Counting

extension Ayah {
    /// The ayah's words as they are read: its Hafs text split at the spaces, leaving out the ۞ that
    /// opens a quarter of a hizb. The pack's `wordCount` counts that ornament as a word (199 of them:
    /// 77,629 in all against the Quran's 77,430).
    var spokenWordCount: Int {
        textHafs.split(separator: " ").reduce(0) { count, token in
            token.unicodeScalars.contains { $0.properties.generalCategory == .otherLetter } ? count + 1 : count
        }
    }
}

/// The waqf signs (ۖ ۗ ۘ ۙ ۚ ۛ ۜ) taken out, so two ayahs that differ only in a pause mark read as one.
func textWithoutPauseMarks(_ text: String) -> String {
    let scalars = text.unicodeScalars.filter { !(0x06D6...0x06DC).contains($0.value) }
    return String(String.UnicodeScalarView(scalars)).split(separator: " ").joined(separator: " ")
}

// MARK: - The mushaf on one line

/// The whole mushaf laid along one line of pages, the measure every picture on the page shares: each
/// surah as wide as the pages it fills (`SurahPageLength`, the 604-page mushaf in twelfths), and each
/// ayah placed inside its surah by the words before it. Juz and manzil start where their first ayah
/// stands, so a juz that opens a surah meets the surah's edge exactly.
struct MushafAtlas {
    struct SurahSpan: Identifiable {
        let id: Int
        let name: String
        let arabic: String
        let makki: Bool
        /// Pages before it, and pages it fills.
        let start: Double
        let length: Double
        let ayahs: Int
        let words: Int
        let pages: ClosedRange<Int>
        let juz: ClosedRange<Int>
        /// Its first ayah's place among every ayah of the mushaf.
        let firstIndex: Int
        var end: Double { start + length }
    }

    /// One ayah on the line.
    struct Place: Identifiable, Hashable {
        let surah: Int
        let ayah: Int
        let at: Double
        let page: Int?
        let juz: Int?
        var id: String { "\(surah):\(ayah)" }
    }

    /// A stretch of the line: a juz, a manzil.
    struct Stretch: Identifiable {
        let id: Int
        let start: Double
        let end: Double
        var middle: Double { (start + end) / 2 }
    }

    /// One surah's ayahs, in order: their numbers, words, pages and juz.
    struct Run {
        let ids: [Int]
        let words: [Int]
        let before: [Int]
        let total: Int
        let pages: [Int?]
        let juz: [Int?]
        let sajdah: [Bool]
    }

    /// One page of the mushaf: the surahs on it with their words there, its juz, and its first ayah.
    struct Sheet: Identifiable {
        struct Part {
            let slot: Int
            let surah: Int
            let makki: Bool
            var words: Int
        }

        let id: Int
        let juz: Int
        let firstSurah: Int
        let firstAyah: Int
        var parts: [Part]
        var sajdah: Bool
    }

    var surahs: [SurahSpan] = []
    var runs: [Run] = []
    var juz: [Stretch] = []
    var manzils: [Stretch] = []
    var hizbs: [Stretch] = []
    var rukus: [Stretch] = []
    /// Every page, in order.
    var sheets: [Sheet] = []
    var sajdahs: [Place] = []
    var lastRead: Place?
    /// Every ayah's words in the mushaf's order, and whether its surah is Makki.
    var flatWords: [Int] = []
    var flatMakki: [Bool] = []
    /// The longest ayah, by words.
    var longest: Place?
    var longestWords = 0

    var total: Double { surahs.last?.end ?? 604 }

    static func make(_ quran: [Surah], lastRead: (surah: Int, ayah: Int)?) -> MushafAtlas {
        var atlas = MushafAtlas()
        var start = 0.0
        var index = 0
        for surah in quran.sorted(by: { $0.id < $1.id }) {
            // Hafs's own ayahs: the list also holds places another riwayah numbers an ayah Hafs does not.
            let ayahs = surah.ayahs.filter { $0.existsInQiraah(nil) }
            let words = ayahs.map(\.spokenWordCount)
            var before: [Int] = []
            var running = 0
            for count in words {
                before.append(running)
                running += count
            }
            let length = Double(surah.pageLengthTwelfths) / 12
            let pages = ayahs.compactMap(\.page), juzs = ayahs.compactMap(\.juz)
            let makki = surah.type == "makkan"
            atlas.surahs.append(SurahSpan(
                id: surah.id, name: surah.displayName, arabic: surah.nameArabic, makki: makki,
                start: start, length: length, ayahs: ayahs.count, words: running,
                pages: (pages.min() ?? 0)...(pages.max() ?? 0), juz: (juzs.min() ?? 0)...(juzs.max() ?? 0),
                firstIndex: index
            ))
            atlas.runs.append(Run(ids: ayahs.map(\.id), words: words, before: before, total: running,
                                  pages: ayahs.map(\.page), juz: ayahs.map(\.juz),
                                  sajdah: ayahs.map { $0.textHafs.contains("\u{06E9}") }))
            atlas.flatWords += words
            atlas.flatMakki += Array(repeating: makki, count: words.count)
            start += length
            index += ayahs.count
        }

        var juzStarts: [Int: Double] = [:]
        for (slot, run) in atlas.runs.enumerated() {
            for position in run.ids.indices {
                if let juz = run.juz[position], juzStarts[juz] == nil {
                    juzStarts[juz] = atlas.position(slot, position, middle: false)
                }
                if run.sajdah[position], let place = atlas.place(slot, position) {
                    atlas.sajdahs.append(place)
                }
                if run.words[position] > atlas.longestWords {
                    atlas.longestWords = run.words[position]
                    atlas.longest = atlas.place(slot, position)
                }
            }
        }
        let numbers = juzStarts.keys.sorted()
        atlas.juz = numbers.enumerated().map { order, number in
            Stretch(id: number, start: juzStarts[number] ?? 0,
                    end: order + 1 < numbers.count ? (juzStarts[numbers[order + 1]] ?? atlas.total) : atlas.total)
        }

        // The manzils, hizbs and rukus, from the mushaf's division table (`QuranMetadata`).
        atlas.manzils = atlas.stretches(.manzil)
        atlas.hizbs = atlas.stretches(.hizb)
        atlas.rukus = atlas.stretches(.ruku)

        // The pages, each with the surahs on it and how many of their words it holds.
        var sheets: [Int: Sheet] = [:]
        for (slot, run) in atlas.runs.enumerated() {
            let span = atlas.surahs[slot]
            for position in run.ids.indices {
                guard let page = run.pages[position] else { continue }
                var sheet = sheets[page] ?? Sheet(id: page, juz: run.juz[position] ?? 0, firstSurah: span.id,
                                                  firstAyah: run.ids[position], parts: [], sajdah: false)
                // A broken-letter ayah still takes a line of the page.
                let words = max(run.words[position], 1)
                if let last = sheet.parts.indices.last, sheet.parts[last].slot == slot {
                    sheet.parts[last].words += words
                } else {
                    sheet.parts.append(Sheet.Part(slot: slot, surah: span.id, makki: span.makki, words: words))
                }
                if run.sajdah[position] { sheet.sajdah = true }
                sheets[page] = sheet
            }
        }
        atlas.sheets = sheets.keys.sorted().compactMap { sheets[$0] }

        atlas.mark(lastRead: lastRead)
        return atlas
    }

    /// Sets the mark for where the reader is, which is all of the atlas their reading changes.
    mutating func mark(lastRead place: (surah: Int, ayah: Int)?) {
        lastRead = place.flatMap { $0.surah > 0 ? self.place(surah: $0.surah, ayah: max($0.ayah, 1)) : nil }
    }

    /// A division of the table laid on the line, each from its first ayah to the next one's.
    private func stretches(_ division: QuranMetadata.Division) -> [Stretch] {
        let count = QuranMetadata.count(of: division)
        guard count > 0 else { return [] }
        var starts: [Double] = []
        for number in 1...count {
            if let range = QuranMetadata.range(of: division, number: number),
               let place = place(surah: range.start.surah, ayah: range.start.ayah, middle: false) {
                starts.append(place.at)
            }
        }
        return starts.enumerated().map { order, at in
            Stretch(id: order + 1, start: at, end: order + 1 < starts.count ? starts[order + 1] : total)
        }
    }

    /// The `index`th ayah of the mushaf, counted from 0.
    func place(atAyahIndex index: Int) -> Place? {
        guard let span = surah(atAyahIndex: index), let slot = slot(of: span.id) else { return nil }
        return place(slot, index - span.firstIndex)
    }

    /// The ayah standing at a place on the line (pages from the start).
    func place(at position: Double) -> Place? {
        guard let span = surah(at: position), let slot = slot(of: span.id) else { return nil }
        let run = runs[slot]
        let words = (position - span.start) / max(span.length, 0.0001) * Double(run.total)
        var low = 0, high = run.before.count - 1, found = 0
        while low <= high {
            let middle = (low + high) / 2
            if Double(run.before[middle]) <= words { found = middle; low = middle + 1 } else { high = middle - 1 }
        }
        return place(slot, found)
    }

    /// The ayah that holds the middle word of the mushaf.
    var middleWord: Place? {
        let half = flatWords.reduce(0, +) / 2
        var running = 0
        for (index, words) in flatWords.enumerated() {
            running += words
            if running >= half { return place(atAyahIndex: index) }
        }
        return nil
    }

    /// The last ayah of the first half, counted in ayahs.
    var middleAyah: Place? {
        flatWords.isEmpty ? nil : place(atAyahIndex: flatWords.count / 2 - 1)
    }

    /// Where the ayah at `position` of the surah in `slot` stands: its start, or the middle of its words.
    private func position(_ slot: Int, _ position: Int, middle: Bool = true) -> Double {
        let span = surahs[slot], run = runs[slot]
        let words = Double(run.before[position]) + (middle ? Double(run.words[position]) / 2 : 0)
        return span.start + span.length * words / Double(max(run.total, 1))
    }

    private func place(_ slot: Int, _ position: Int, middle: Bool = true) -> Place? {
        guard surahs.indices.contains(slot), runs[slot].ids.indices.contains(position) else { return nil }
        let run = runs[slot]
        return Place(surah: surahs[slot].id, ayah: run.ids[position], at: self.position(slot, position, middle: middle),
                     page: run.pages[position], juz: run.juz[position])
    }

    /// An ayah's place on the line, or nil if Hafs has no such ayah.
    func place(surah: Int, ayah: Int, middle: Bool = true) -> Place? {
        guard let slot = slot(of: surah), let position = runs[slot].ids.firstIndex(of: ayah) else { return nil }
        return place(slot, position, middle: middle)
    }

    func span(_ surah: Int) -> SurahSpan? {
        slot(of: surah).map { surahs[$0] }
    }

    private func slot(of surah: Int) -> Int? {
        if surahs.indices.contains(surah - 1), surahs[surah - 1].id == surah { return surah - 1 }
        return surahs.firstIndex { $0.id == surah }
    }

    /// The surah at a place on the line (pages from the start).
    func surah(at position: Double) -> SurahSpan? {
        lastSurah { $0.start <= position }
    }

    /// The surah holding the `index`th ayah of the mushaf.
    func surah(atAyahIndex index: Int) -> SurahSpan? {
        lastSurah { $0.firstIndex <= index }
    }

    private func lastSurah(where isBefore: (SurahSpan) -> Bool) -> SurahSpan? {
        var low = 0, high = surahs.count - 1, found: Int?
        while low <= high {
            let middle = (low + high) / 2
            if isBefore(surahs[middle]) { found = middle; low = middle + 1 } else { high = middle - 1 }
        }
        return found.map { surahs[$0] }
    }

    /// "Pages 2–49 · Juz 1–3" for a surah.
    static func placeText(_ span: SurahSpan) -> String {
        let pages = span.pages.lowerBound == span.pages.upperBound
            ? String(localized: "Page \(span.pages.lowerBound)")
            : String(localized: "Pages \(span.pages.lowerBound)–\(span.pages.upperBound)")
        let juz = span.juz.lowerBound == span.juz.upperBound
            ? String(localized: "Juz \(span.juz.lowerBound)")
            : String(localized: "Juz \(span.juz.lowerBound)–\(span.juz.upperBound)")
        return "\(pages) · \(juz)"
    }

    /// "Page 176 · Juz 9" for an ayah.
    static func placeText(_ place: Place) -> String {
        var parts: [String] = []
        if let page = place.page { parts.append(String(localized: "Page \(page)")) }
        if let juz = place.juz { parts.append(String(localized: "Juz \(juz)")) }
        return parts.joined(separator: " · ")
    }
}

/// Makki in the accent, Madani in grey, as on every chart of the page.
let madaniInk = Color.primary.opacity(0.45)

/// An Arabic face that keeps the dots of a lone or final ي: the Uthmani faces write it as the mushaf
/// writes a final yaa, without them, so they hand over to their prose twin.
func dottedArabicFace(_ name: String) -> String {
    Settings.isUthmaniArabicFont(name) ? Settings.drawableArabicFontName(Settings.hafsUthmaniProseFontName) : name
}

/// A legend key: a swatch and its name.
struct InkKey<Swatch: View>: View {
    let title: String
    @ViewBuilder let swatch: Swatch

    var body: some View {
        HStack(spacing: 5) {
            swatch
            Text(title)
        }
    }
}

/// The keys in a row, or a column where a row does not fit.
struct InkLegend<Items: View>: View {
    @ViewBuilder let items: Items

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 14) { items }
            VStack(alignment: .leading, spacing: 5) { items }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }
}

// MARK: - The wheel

/// The 604 pages as one turn, starting at the top and running clockwise. From the inside out: the 7
/// manzils, the 30 juz, and the 114 surahs, each as wide as its pages, Makki in the accent and Madani
/// in grey. The prostrations are white dots on the surah ring and the last read place a knob. A finger
/// slid round the wheel reads out the surah under it in the middle; a tap on the rings opens it.
struct MushafWheel: View {
    let atlas: MushafAtlas
    let accent: Color
    var open: ((Int, Int?) -> Void)? = nil

    @Environment(\.appearance) private var appearance
    @State private var finger: Int?

    private let surahRing: CGFloat = 22
    private let juzRing: CGFloat = 18
    private let manzilRing: CGFloat = 14
    private let gap: CGFloat = 3
    /// Room outside the ring for the page labels.
    private let labelRoom: CGFloat = 30

    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { geometry in
                wheel(in: geometry.size)
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 420)
            .frame(maxWidth: .infinity)

            InkLegend {
                InkKey(title: String(localized: "Makki")) { Circle().fill(accent).frame(width: 8, height: 8) }
                InkKey(title: String(localized: "Madani")) { Circle().fill(madaniInk).frame(width: 8, height: 8) }
                InkKey(title: String(localized: "Prostration")) { dot.frame(width: 8, height: 8) }
                if atlas.lastRead != nil {
                    InkKey(title: String(localized: "Last Read")) { knob(size: 14) }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "The mushaf as a wheel"))
        .accessibilityValue(spokenValue)
        .accessibilityHint(String(localized: "Swipe up or down to go from surah to surah."))
        .accessibilityAdjustableAction { direction in
            let count = atlas.surahs.count
            switch direction {
            case .increment: finger = min((finger ?? 0) + 1, count)
            case .decrement: finger = max((finger ?? 2) - 1, 1)
            @unknown default: break
            }
        }
        .accessibilityAction(named: String(localized: "Open Surah")) {
            if let open, let finger { open(finger, nil) }
        }
    }

    // MARK: Geometry

    /// Degrees clockwise from the top.
    private func angle(_ position: Double) -> Double {
        position / max(atlas.total, 1) * 360
    }

    private func point(_ center: CGPoint, _ radius: CGFloat, _ degrees: Double) -> CGPoint {
        let radians = degrees * .pi / 180
        return CGPoint(x: center.x + radius * sin(radians), y: center.y - radius * cos(radians))
    }

    // MARK: Drawing

    private func wheel(in size: CGSize) -> some View {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let outer = max(90, min(size.width, size.height) / 2 - labelRoom)
        let surahMiddle = outer - surahRing / 2
        let juzOuter = outer - surahRing - gap
        let juzMiddle = juzOuter - juzRing / 2
        let manzilOuter = juzOuter - juzRing - gap
        let manzilMiddle = manzilOuter - manzilRing / 2
        let face = manzilOuter - manzilRing - 4
        let shown = finger.flatMap { atlas.span($0) }

        return ZStack {
            Circle()
                .fill(Color.primary.opacity(0.035))
                .frame(width: face * 2, height: face * 2)
                .position(center)

            Canvas { context, _ in
                func arc(_ from: Double, _ to: Double, _ radius: CGFloat, _ width: CGFloat, _ color: Color) {
                    // A hair of space between neighbours wide enough to spare it.
                    let trim = to - from > 1.6 ? 0.3 : 0
                    var path = Path()
                    path.addArc(center: center, radius: radius, startAngle: .degrees(from + trim - 90),
                                endAngle: .degrees(to - trim - 90), clockwise: false)
                    context.stroke(path, with: .color(color), lineWidth: width)
                }
                for (index, manzil) in atlas.manzils.enumerated() {
                    arc(angle(manzil.start), angle(manzil.end), manzilMiddle, manzilRing,
                        accent.opacity(index.isMultiple(of: 2) ? 0.34 : 0.2))
                }
                for (index, juz) in atlas.juz.enumerated() {
                    arc(angle(juz.start), angle(juz.end), juzMiddle, juzRing,
                        Color.primary.opacity(index.isMultiple(of: 2) ? 0.17 : 0.09))
                }
                for (index, surah) in atlas.surahs.enumerated() {
                    let ink = surah.makki ? accent : madaniInk
                    arc(angle(surah.start), angle(surah.end), surahMiddle, surahRing,
                        index.isMultiple(of: 2) ? ink : ink.opacity(0.6))
                }
                // A tick at every hundredth page, outside the ring.
                for page in [1, 100, 200, 300, 400, 500] {
                    var tick = Path()
                    let at = angle(Double(page) - 0.5)
                    tick.move(to: point(center, outer + 2, at))
                    tick.addLine(to: point(center, outer + 6, at))
                    context.stroke(tick, with: .color(Color.secondary.opacity(0.7)),
                                   style: StrokeStyle(lineWidth: 1, lineCap: .round))
                }
                // The surah under the finger, an arc just outside the ring.
                if let shown {
                    let from = angle(shown.start)
                    let to = max(angle(shown.end), from + 1.2)
                    var path = Path()
                    path.addArc(center: center, radius: outer + 4, startAngle: .degrees(from - 90),
                                endAngle: .degrees(to - 90), clockwise: false)
                    context.stroke(path, with: .color(.primary), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                }
            }

            ForEach(atlas.juz) { juz in
                Text("\(juz.id)")
                    .font(.system(size: 11, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Color.primary.opacity(0.75))
                    .fixedSize()
                    .position(point(center, juzMiddle, angle(juz.middle)))
            }
            ForEach(atlas.manzils) { manzil in
                Text("\(manzil.id)")
                    .font(.system(size: 11, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(accent)
                    .fixedSize()
                    .position(point(center, manzilMiddle, angle(manzil.middle)))
            }
            ForEach([1, 100, 200, 300, 400, 500], id: \.self) { page in
                Text("\(page)")
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    .fixedSize()
                    .position(point(center, outer + 19, angle(Double(page) - 0.5)))
            }
            ForEach(atlas.sajdahs) { place in
                dot
                    .frame(width: 6, height: 6)
                    .position(point(center, surahMiddle, angle(place.at)))
            }
            if let place = atlas.lastRead {
                knob(size: 22)
                    .position(point(center, surahMiddle, angle(place.at)))
            }

            readout(shown)
                .frame(width: max(face * 1.6, 80))
                .position(center)

            DataScrubSurface(
                track: { location in
                    guard let location else {
                        finger = nil
                        return
                    }
                    let found = surah(at: location, center: center)
                    DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                    finger = found
                },
                tap: open.map { open -> (CGPoint) -> Void in
                    { location in
                        // Only on the rings: a tap in the middle is not a choice of surah.
                        let distance = hypot(location.x - center.x, location.y - center.y)
                        guard distance >= face, distance <= outer + 14,
                              let id = surah(at: location, center: center) else { return }
                        Settings.shared.hapticFeedback()
                        open(id, nil)
                    }
                }
            )
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func surah(at location: CGPoint, center: CGPoint) -> Int? {
        var degrees = atan2(location.x - center.x, -(location.y - center.y)) * 180 / .pi
        if degrees < 0 { degrees += 360 }
        return atlas.surah(at: degrees / 360 * atlas.total)?.id
    }

    /// A prostration: a white dot ringed in grey, as the prayers sit on the Day and Night dial.
    private var dot: some View {
        Circle()
            .fill(Color.white)
            .overlay(Circle().strokeBorder(Color.black.opacity(0.35), lineWidth: 1))
    }

    /// The last read place: a knob with a book in it.
    private func knob(size: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(Color(uiColor: .systemBackground))
                .shadow(color: .black.opacity(size > 16 ? 0.25 : 0), radius: 3, y: 1)
            Circle()
                .strokeBorder(accent, lineWidth: size > 16 ? 2 : 1.5)
            Image(systemName: "book.fill")
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(accent)
        }
        .frame(width: size, height: size)
    }

    /// The middle: the surah under the finger, or the whole mushaf's figures.
    private func readout(_ shown: MushafAtlas.SurahSpan?) -> some View {
        VStack(spacing: 2) {
            if let shown {
                Text(String(localized: "Surah \(shown.id)").uppercased())
                    .font(.caption2.weight(.bold))
                    .tracking(AppLanguage.letterSpacing(1))
                    .foregroundStyle(accent)
                Text(verbatim: Surah.arabicLabel(shown.arabic))
                    .font(appearance.quranArabicFont(size: 24, relativeTo: .title3))
                    .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                    .foregroundStyle(Color.primary)
                Text(shown.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.primary)
                Text(MushafAtlas.placeText(shown))
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            } else {
                Text(Int(atlas.total.rounded()).formatted())
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(Color.primary)
                Text("pages")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                tally
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .minimumScaleFactor(0.7)
        .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
        .allowsHitTesting(false)
    }

    /// "114 surahs · 30 juz · 7 manzils" on one line when it fits, otherwise one item a line: wrapped
    /// as it came, the line broke after a separator and left it hanging at the end.
    private var tally: some View {
        let line = String(localized: "\(atlas.surahs.count) surahs · \(atlas.juz.count) juz · \(atlas.manzils.count) manzils")
        // Arabic and Urdu write the separator as a bullet (the catalog's `directional`).
        let parts = line.components(separatedBy: line.contains(" \u{2022} ") ? " \u{2022} " : " \u{00B7} ")
        return ViewThatFits(in: .horizontal) {
            Text(verbatim: line)
                .lineLimit(1)
            Text(verbatim: parts.joined(separator: "\n"))
                .lineLimit(parts.count)
        }
    }

    private var spokenValue: String {
        if let shown = finger.flatMap({ atlas.span($0) }) {
            let place = shown.makki ? String(localized: "Makki") : String(localized: "Madani")
            return "\(String(localized: "Surah \(shown.id), \(shown.name)")), \(MushafAtlas.placeText(shown)), \(place)"
        }
        return String(localized: "\(Int(atlas.total.rounded())) pages, \(atlas.surahs.count) surahs, \(atlas.juz.count) juz, \(atlas.manzils.count) manzils")
    }
}

// MARK: - Every ayah

/// Every ayah of the mushaf as a hairline, its height its words, Makki in the accent and Madani in grey,
/// with each surah's average as a step line over them. A finger reads out the surah under it.
struct AyahWaveform: View {
    let atlas: MushafAtlas
    let accent: Color

    @State private var finger: Int?
    private let plotHeight: CGFloat = 150
    private let axisWidth: CGFloat = 28

    /// The top of the scale: the longest ayah and some room for its label.
    private var ceiling: Double { max(Double(atlas.longestWords) * 1.15, 10) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 4) {
                yAxis
                plot
            }
            .environment(\.layoutDirection, .leftToRight)
            HStack {
                // Both ends formatted alike: the catalog's "1" is an Arabic-Indic ١ beside a Western 6,236.
                Text(verbatim: 1.formatted())
                Spacer()
                Text(verbatim: atlas.flatWords.count.formatted())
            }
            .font(.caption2)
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .padding(.leading, axisWidth + 4)
            // The mushaf runs left to right in the plot, so its two ends do too, in an Arabic app as well.
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)

            InkLegend {
                InkKey(title: String(localized: "Makki")) { Circle().fill(accent).frame(width: 8, height: 8) }
                InkKey(title: String(localized: "Madani")) { Circle().fill(madaniInk).frame(width: 8, height: 8) }
                InkKey(title: String(localized: "Surah average")) { Capsule().fill(Color.primary).frame(width: 14, height: 2) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Every ayah's length in words"))
        .accessibilityValue(spokenValue)
    }

    private var gridValues: [Double] {
        Array(stride(from: 0, through: ceiling, by: ceiling > 120 ? 50 : 25))
    }

    private var yAxis: some View {
        ZStack(alignment: .topTrailing) {
            ForEach(gridValues, id: \.self) { value in
                Text("\(Int(value))")
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .fixedSize()
                    .position(x: axisWidth / 2, y: plotHeight * (1 - value / ceiling))
            }
        }
        .frame(width: axisWidth, height: plotHeight)
        .accessibilityHidden(true)
    }

    private var plot: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let count = max(atlas.flatWords.count, 1)
            let shown = finger.flatMap { atlas.span($0) }
            ZStack(alignment: .topLeading) {
                if let shown {
                    let from = CGFloat(shown.firstIndex) / CGFloat(count) * width
                    let to = CGFloat(shown.firstIndex + shown.ayahs) / CGFloat(count) * width
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(Color.primary.opacity(0.09))
                        .frame(width: max(to - from, 3), height: plotHeight)
                        .position(x: (from + to) / 2, y: plotHeight / 2)
                }

                AyahWaveformInk(atlas: atlas, accent: accent, ceiling: ceiling, grid: gridValues)
                    .equatable()

                if let longest = atlas.longest, let span = atlas.span(longest.surah),
                   let position = atlas.runs[span.id - 1].ids.firstIndex(of: longest.ayah) {
                    let x = (CGFloat(span.firstIndex + position) + 0.5) / CGFloat(count) * width
                    let y = plotHeight * (1 - Double(atlas.longestWords) / ceiling)
                    Text(verbatim: "\(longest.surah):\(longest.ayah)")
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Color.primary)
                        .fixedSize()
                        .position(x: min(max(x + 22, 20), width - 20), y: max(y - 2, 8))
                }

                DataScrubSurface { location in
                    guard let location else {
                        finger = nil
                        return
                    }
                    let index = Int(min(max(location.x / max(width, 1), 0), 0.9999) * CGFloat(count))
                    let found = atlas.surah(atAyahIndex: index)?.id
                    DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                    finger = found
                }

                if let shown {
                    let from = CGFloat(shown.firstIndex) / CGFloat(count) * width
                    let to = CGFloat(shown.firstIndex + shown.ayahs) / CGFloat(count) * width
                    DataCalloutPlacement(x: (from + to) / 2, top: 0, ceiling: 0) {
                        DataCalloutView(callout: callout(shown))
                            .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
                    }
                    .allowsHitTesting(false)
                }
            }
            .frame(width: width, height: plotHeight)
        }
        .frame(height: plotHeight)
        .environment(\.layoutDirection, .leftToRight)
    }

    private func callout(_ span: MushafAtlas.SurahSpan) -> DataCallout {
        let average = Double(span.words) / Double(max(span.ayahs, 1))
        var lines = [
            DataCallout.Line(value: String(localized: "\(span.ayahs) ayahs"), color: span.makki ? accent : madaniInk),
            DataCallout.Line(value: String(localized: "\(average.formatted(.number.precision(.fractionLength(1)))) words an ayah on average")),
        ]
        let run = atlas.runs[span.id - 1]
        if let top = run.words.indices.max(by: { run.words[$0] < run.words[$1] }) {
            lines.append(DataCallout.Line(value: String(localized: "Longest: ayah \(run.ids[top]), \(run.words[top]) words")))
        }
        return DataCallout(String(localized: "Surah \(span.id), \(span.name)"), lines: lines)
    }

    private var spokenValue: String {
        guard let longest = atlas.longest else { return "" }
        return String(localized: "\(atlas.flatWords.count) ayahs. The longest is \(longest.surah):\(longest.ayah), with \(atlas.longestWords) words.")
    }
}

/// The waveform's ink, drawn once: 6,236 hairlines are worth not repainting while a finger moves.
private struct AyahWaveformInk: View, Equatable {
    let atlas: MushafAtlas
    let accent: Color
    let ceiling: Double
    let grid: [Double]

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.ceiling == rhs.ceiling && lhs.accent == rhs.accent && lhs.grid == rhs.grid
            && lhs.atlas.flatWords.count == rhs.atlas.flatWords.count
    }

    var body: some View {
        Canvas { context, size in
            let count = max(atlas.flatWords.count, 1)
            let step = size.width / CGFloat(count)
            func y(_ words: Double) -> CGFloat { size.height * (1 - words / ceiling) }

            for value in grid {
                var line = Path()
                line.addRect(CGRect(x: 0, y: y(value) - 0.25, width: size.width, height: 0.5))
                context.fill(line, with: .color(Color.primary.opacity(value == 0 ? 0.3 : 0.12)))
            }

            var makki = Path(), madani = Path()
            for index in atlas.flatWords.indices {
                let words = Double(atlas.flatWords[index])
                let rect = CGRect(x: CGFloat(index) * step, y: y(words), width: max(step, 0.5),
                                  height: size.height - y(words))
                if atlas.flatMakki[index] { makki.addRect(rect) } else { madani.addRect(rect) }
            }
            context.fill(makki, with: .color(accent.opacity(0.85)))
            context.fill(madani, with: .color(madaniInk))

            // Each surah's average, a step across its ayahs.
            var average = Path()
            for span in atlas.surahs where span.ayahs > 0 {
                let level = y(Double(span.words) / Double(span.ayahs))
                let from = CGFloat(span.firstIndex) * step
                let to = CGFloat(span.firstIndex + span.ayahs) * step
                if average.isEmpty { average.move(to: CGPoint(x: from, y: level)) } else { average.addLine(to: CGPoint(x: from, y: level)) }
                average.addLine(to: CGPoint(x: to, y: level))
            }
            context.stroke(average, with: .color(Color.primary.opacity(0.85)),
                           style: StrokeStyle(lineWidth: 1.2, lineJoin: .round))

            // The longest ayah's top, a ring.
            if let longest = atlas.longest, let span = atlas.span(longest.surah),
               let position = atlas.runs[span.id - 1].ids.firstIndex(of: longest.ayah) {
                let x = (CGFloat(span.firstIndex + position) + 0.5) * step
                let ring = Path(ellipseIn: CGRect(x: x - 3, y: y(Double(atlas.longestWords)) - 3, width: 6, height: 6))
                context.stroke(ring, with: .color(.primary), lineWidth: 1.5)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Places along the mushaf

/// The mushaf as a ribbon of its 30 juz, page 1 at the start, with a dot over each place it marks. Dots
/// too close to sit side by side stack upward, so a run of them (the seven Ḥā Mīm surahs) rises as a
/// column. A finger reads out the dot nearest it; a tap opens its ayah.
struct MushafRibbon: View {
    struct Mark: Identifiable {
        let id: String
        let place: MushafAtlas.Place
        let title: String
        let detail: String
        var lit: Bool = true
    }

    let marks: [Mark]
    let atlas: MushafAtlas
    let accent: Color
    var open: ((Int, Int?) -> Void)? = nil

    @State private var finger: String?
    private let dot: CGFloat = 8
    private let step: CGFloat = 9
    private let band: CGFloat = 12
    private let labels: CGFloat = 16

    var body: some View {
        let levels = Self.levels(marks, total: atlas.total)
        let rows = (levels.values.max() ?? 0) + 1
        let dots = CGFloat(rows) * step + 6
        GeometryReader { geometry in
            content(width: geometry.size.width, levels: levels, dots: dots)
        }
        .frame(height: dots + band + labels)
        .environment(\.layoutDirection, .leftToRight)
    }

    /// Each mark's row: the lowest where it clears the marks already there by about 3% of the mushaf.
    static func levels(_ marks: [Mark], total: Double) -> [String: Int] {
        var lastAt: [Double] = []
        var levels: [String: Int] = [:]
        let room = total * 0.03
        for mark in marks.sorted(by: { $0.place.at < $1.place.at }) {
            var level = 0
            while level < lastAt.count, mark.place.at - lastAt[level] < room { level += 1 }
            if level == lastAt.count { lastAt.append(mark.place.at) } else { lastAt[level] = mark.place.at }
            levels[mark.id] = level
        }
        return levels
    }

    private func content(width: CGFloat, levels: [String: Int], dots: CGFloat) -> some View {
        func x(_ at: Double) -> CGFloat { CGFloat(at / max(atlas.total, 1)) * width }
        func y(_ mark: Mark) -> CGFloat { dots - CGFloat(levels[mark.id] ?? 0) * step - dot / 2 - 3 }
        let shown = marks.first { $0.id == finger }

        return ZStack(alignment: .topLeading) {
            ForEach(Array(atlas.juz.enumerated()), id: \.element.id) { index, juz in
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(Color.primary.opacity(index.isMultiple(of: 2) ? 0.16 : 0.09))
                    .frame(width: max(1, x(juz.end) - x(juz.start) - 1), height: band)
                    .position(x: (x(juz.start) + x(juz.end)) / 2, y: dots + band / 2)
            }
            ForEach(atlas.juz.filter { $0.id == 1 || $0.id % 5 == 0 }) { juz in
                Text(juz.id == 1 ? String(localized: "Juz 1") : "\(juz.id)")
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    .fixedSize()
                    .position(x: juz.id == 1 ? x(juz.start) + 18 : x(juz.middle), y: dots + band + labels / 2 + 1)
            }
            ForEach(marks) { mark in
                Rectangle()
                    .fill(accent.opacity(mark.lit ? 0.45 : 0.15))
                    .frame(width: 1, height: max(dots - y(mark), 0))
                    .position(x: x(mark.place.at), y: (y(mark) + dots) / 2)
            }
            ForEach(marks) { mark in
                Circle()
                    .fill(mark.lit ? accent : accent.opacity(0.25))
                    .frame(width: dot, height: dot)
                    .position(x: x(mark.place.at), y: y(mark))
            }
            if let shown {
                Circle()
                    .strokeBorder(Color.primary, lineWidth: 1.5)
                    .frame(width: dot + 6, height: dot + 6)
                    .position(x: x(shown.place.at), y: y(shown))
            }

            DataScrubSurface(
                track: { location in
                    let found = location.flatMap { nearest(to: $0.x, x: x)?.id }
                    DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                    finger = found
                },
                tap: open.map { open -> (CGPoint) -> Void in
                    { location in
                        guard let mark = nearest(to: location.x, x: x), abs(x(mark.place.at) - location.x) < 22 else { return }
                        Settings.shared.hapticFeedback()
                        open(mark.place.surah, mark.place.ayah)
                    }
                }
            )

            if let shown {
                DataCalloutPlacement(x: x(shown.place.at), top: y(shown) - dot, ceiling: 0) {
                    DataCalloutView(callout: DataCallout(shown.title, value: shown.detail, color: shown.lit ? accent : nil))
                        .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
                }
                .allowsHitTesting(false)
            }
        }
        .frame(width: width, height: dots + band + labels)
    }

    private func nearest(to location: CGFloat, x: (Double) -> CGFloat) -> Mark? {
        marks.min { abs(x($0.place.at) - location) < abs(x($1.place.at) - location) }
    }
}

// MARK: - The letters that open surahs

/// One of the 14 ways the broken letters are put together, and the surahs that open with it.
struct MuqattaatForm: Identifiable {
    let letters: [Character]
    var surahs: [Int]
    /// Where the mushaf first writes it: that surah, its opening ayahs, and whether the letters are only
    /// the first word of the ayah (الٓر, صٓ) or the whole of it (الٓمٓ).
    let sampleSurah: Int
    let sample: [Ayah]
    let firstWordOnly: Bool
    var id: String { String(letters) }

    static func make(_ quran: [Surah]) -> [MuqattaatForm] {
        var forms: [MuqattaatForm] = []
        for opening in Muqattaat.openings {
            if let index = forms.firstIndex(where: { $0.letters == opening.letters }) {
                forms[index].surahs.append(opening.surah)
                continue
            }
            guard let surah = quran.first(where: { $0.id == opening.surah }) else { continue }
            let ayahs = opening.ayahs.compactMap { id in surah.ayahs.first { $0.id == id } }
            forms.append(MuqattaatForm(letters: opening.letters, surahs: [opening.surah], sampleSurah: surah.id,
                                       sample: ayahs,
                                       firstWordOnly: TajweedRules.firstWordOnlyMuqattaatSurahs.contains(surah.id)))
        }
        return forms
    }
}

/// The alphabet with the 14 letters that open surahs lit, each with how many openings use it; the 14
/// forms they make; and where the 29 surahs fall in the mushaf. A tap on a letter shows the forms that
/// hold it.
struct BrokenLettersDiagram: View {
    let forms: [MuqattaatForm]
    let atlas: MushafAtlas
    let accent: Color
    var open: ((Int, Int?) -> Void)? = nil

    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var chosen: Character?

    /// The 28 letters in their order, with the names the app spells them by.
    static let alphabet: [(letter: Character, name: String)] = [
        ("ا", "Alif"), ("ب", "Bā"), ("ت", "Tā"), ("ث", "Thā"), ("ج", "Jīm"), ("ح", "Ḥā"), ("خ", "Khā"),
        ("د", "Dāl"), ("ذ", "Dhāl"), ("ر", "Rā"), ("ز", "Zāy"), ("س", "Sīn"), ("ش", "Shīn"), ("ص", "Ṣād"),
        ("ض", "Ḍād"), ("ط", "Ṭā"), ("ظ", "Ẓā"), ("ع", "ʿAyn"), ("غ", "Ghayn"), ("ف", "Fā"), ("ق", "Qāf"),
        ("ك", "Kāf"), ("ل", "Lām"), ("م", "Mīm"), ("ن", "Nūn"), ("ه", "Hā"), ("و", "Wāw"), ("ي", "Yā"),
    ]

    /// How many of the openings use `letter`.
    func count(_ letter: Character) -> Int {
        forms.reduce(0) { $0 + ($1.letters.contains(letter) ? $1.surahs.count : 0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            alphabetGrid
            formsGrid
            MushafRibbon(marks: marks, atlas: atlas, accent: accent, open: open)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(localized: "Where they open surahs in the mushaf"))
                .accessibilityValue(forms.flatMap(\.surahs).sorted().map { String(localized: "Surah \($0)") }.joined(separator: ", "))
        }
    }

    private func lit(_ form: MuqattaatForm) -> Bool {
        chosen.map { form.letters.contains($0) } ?? true
    }

    private var marks: [MushafRibbon.Mark] {
        forms.flatMap { form in
            form.surahs.compactMap { surah -> MushafRibbon.Mark? in
                guard let place = atlas.place(surah: surah, ayah: 1, middle: false), let span = atlas.span(surah) else { return nil }
                return MushafRibbon.Mark(id: "\(surah)", place: place,
                                         title: String(localized: "Surah \(surah), \(span.name)"),
                                         detail: "\(names(form)) · \(MushafAtlas.placeText(place))",
                                         lit: lit(form))
            }
        }
    }

    private func names(_ form: MuqattaatForm) -> String {
        form.letters.compactMap { Muqattaat.letterNames[$0]?.transliteration }.joined(separator: " ")
    }

    private var alphabetGrid: some View {
        // The alphabet runs from the right, as it is written.
        SummaryTileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 4 : 7, spacing: 6, rightToLeft: true) {
            ForEach(Self.alphabet, id: \.letter) { entry in
                letterCell(entry.letter, name: entry.name)
            }
        }
    }

    private var letterFace: String {
        dottedArabicFace(appearance.islamArabicFontName)
    }

    private func letterCell(_ letter: Character, name: String) -> some View {
        let uses = count(letter)
        let isChosen = chosen == letter
        return Button {
            Settings.shared.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.2)) { chosen = isChosen ? nil : letter }
        } label: {
            VStack(spacing: 0) {
                // A lone letter in the Islam tab's face. The Uthmani faces write a lone ي as the mushaf
                // writes a final one, without its dots, so they hand over to their prose twin, which keeps them.
                Text(verbatim: String(letter))
                    .font(Font.arabic(letterFace, size: 22, relativeTo: .title3))
                    .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                    .foregroundStyle(uses > 0 ? (isChosen ? Color.primary : accent) : Color.secondary.opacity(0.45))
                Text(uses > 0 ? "\(uses)" : " ")
                    .font(.caption2.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 50, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(uses > 0 ? accent.opacity(isChosen ? 0.32 : 0.13) : Color.primary.opacity(0.035))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(accent, lineWidth: isChosen ? 1.5 : 0)
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(uses == 0)
        .accessibilityLabel(name)
        .accessibilityValue(uses > 0 ? String(localized: "Opens \(uses) surahs") : String(localized: "Opens none"))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private var formsGrid: some View {
        SummaryTileGrid(adaptiveMinimum: dynamicTypeSize.isAccessibilitySize ? 150 : 92, spacing: 8) {
            ForEach(forms) { form in
                let isLit = lit(form)
                VStack(spacing: 3) {
                    Text(verbatim: text(form))
                        .font(appearance.quranArabicFont(size: 24, relativeTo: .title3))
                        .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                        .foregroundStyle(isLit ? Color.primary : Color.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(verbatim: form.surahs.map { "\($0)" }.joined(separator: " · "))
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // As tall as its row, whichever form opens more surahs than fit one line.
                .frame(maxWidth: .infinity, minHeight: 66, maxHeight: .infinity)
                .padding(.vertical, 6)
                .padding(.horizontal, 4)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(isLit && chosen != nil ? accent.opacity(0.14) : Color.primary.opacity(0.05))
                )
                .opacity(isLit ? 1 : 0.4)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(names(form))
                .accessibilityValue(form.surahs.map { String(localized: "Surah \($0)") }.joined(separator: ", "))
            }
        }
    }

    /// How the mushaf writes the form: the whole opening ayah, or its first word, with no pause mark.
    private func text(_ form: MuqattaatForm) -> String {
        let texts = form.sample.map { $0.displayArabicText(surahId: form.sampleSurah, clean: appearance.cleanArabicText, qiraahOverride: "") }
        let raw = form.firstWordOnly ? (texts.first?.split(separator: " ").first.map(String.init) ?? "") : texts.joined(separator: " ")
        return textWithoutPauseMarks(raw)
    }
}

// MARK: - Ayahs said again

/// A surah's ayahs that come back word for word.
struct RefrainGroup: Identifiable {
    struct Refrain: Identifiable {
        /// Its first time in the surah, for the words.
        let ayah: Ayah
        let positions: [Int]
        /// The same words in other surahs: "83:10".
        let elsewhere: [String]
        var id: Int { ayah.id }
    }

    let id: Int
    let name: String
    let ayahs: Int
    let refrains: [Refrain]
    var most: Int { refrains.map(\.positions.count).max() ?? 0 }

    /// Every whole ayah said at least `least` times in one surah, word for word (the pause marks aside),
    /// grouped by that surah; the surahs with the most repeats first.
    static func make(_ quran: [Surah], least: Int = 4) -> [RefrainGroup] {
        var seen: [String: [(surah: Int, ayah: Ayah)]] = [:]
        for surah in quran {
            for ayah in surah.ayahs where ayah.existsInQiraah(nil) {
                seen[textWithoutPauseMarks(ayah.textHafs), default: []].append((surah.id, ayah))
            }
        }
        var bySurah: [Int: [Refrain]] = [:]
        for places in seen.values where places.count >= least {
            let counts = Dictionary(grouping: places, by: \.surah).mapValues(\.count)
            guard let home = counts.max(by: { ($0.value, -$0.key) < ($1.value, -$1.key) }), home.value >= least else { continue }
            let inHome = places.filter { $0.surah == home.key }.sorted { $0.ayah.id < $1.ayah.id }
            guard let first = inHome.first else { continue }
            let elsewhere = places.filter { $0.surah != home.key }.map { "\($0.surah):\($0.ayah.id)" }
            bySurah[home.key, default: []].append(Refrain(ayah: first.ayah, positions: inHome.map(\.ayah.id), elsewhere: elsewhere))
        }
        return bySurah.compactMap { id, refrains -> RefrainGroup? in
            guard let surah = quran.first(where: { $0.id == id }) else { return nil }
            return RefrainGroup(id: id, name: surah.displayName,
                                ayahs: surah.ayahs.filter { $0.existsInQiraah(nil) }.count,
                                refrains: refrains.sorted { ($0.positions.first ?? 0) < ($1.positions.first ?? 0) })
        }
        .sorted { ($0.most, -$0.id) > ($1.most, -$1.id) }
    }
}

/// One surah's ayahs as a strip, a tick at each place a refrain is said.
struct RefrainBarcode: View {
    let ayahs: Int
    let marks: [Int]
    let accent: Color

    var body: some View {
        Canvas { context, size in
            let step = size.width / CGFloat(max(ayahs, 1))
            var base = Path()
            base.addRect(CGRect(x: 0, y: size.height / 2 - 0.5, width: size.width, height: 1))
            context.fill(base, with: .color(Color.primary.opacity(0.15)))
            for mark in marks {
                let width = max(step * 0.7, 1.5)
                let x = (CGFloat(mark) - 0.5) * step - width / 2
                context.fill(Path(roundedRect: CGRect(x: x, y: 0, width: width, height: size.height), cornerRadius: 1),
                             with: .color(accent))
            }
        }
        .frame(height: 18)
        .dataSlotScrub(.horizontal, count: max(ayahs, 1)) { index in
            let ayah = index + 1
            guard let order = marks.firstIndex(of: ayah) else { return nil }
            return DataCallout(String(localized: "Ayah \(ayah)"), value: String(localized: "\(order + 1) of \(marks.count)"))
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Said at ayahs \(marks.map { "\($0)" }.joined(separator: ", "))"))
    }
}

/// One surah's refrains: each one's words, its translation, and where in the surah it comes back.
struct RefrainGroupView: View {
    let group: RefrainGroup
    let accent: Color
    var open: ((Int, Int?) -> Void)? = nil

    @ObservedObject private var quranDisplay = QuranDisplay.shared
    @Environment(\.appearance) private var appearance
    private let settings = Settings.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(String(localized: "Surah \(group.id), \(group.name)"))
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 8)
                Text(String(localized: "\(group.ayahs) ayahs"))
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            ForEach(group.refrains) { refrain in
                VStack(alignment: .leading, spacing: 5) {
                    words(refrain)
                    HStack(spacing: 8) {
                        RefrainBarcode(ayahs: group.ayahs, marks: refrain.positions, accent: accent)
                        Text(String(localized: "\(refrain.positions.count) times"))
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(accent)
                            .fixedSize()
                    }
                    if !refrain.elsewhere.isEmpty {
                        Text(String(localized: "Also at \(refrain.elsewhere.joined(separator: ", "))"))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func words(_ refrain: RefrainGroup.Refrain) -> some View {
        let label = VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: textWithoutPauseMarks(refrain.ayah.displayArabicText(surahId: group.id, clean: appearance.cleanArabicText, qiraahOverride: "")))
                .font(appearance.quranArabicFont(size: 21, relativeTo: .title3))
                .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                .foregroundStyle(Color.primary)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .environment(\.layoutDirection, .leftToRight)
            let meaning = settings.oneMeaning(of: refrain.ayah, surah: group.id).text
            Text(meaning)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentDirection(of: meaning)
        }
        if let open {
            Button {
                settings.hapticFeedback()
                open(group.id, refrain.ayah.id)
            } label: {
                label.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(String(localized: "Opens the ayah"))
        } else {
            label
        }
    }
}

// MARK: - A surah's place

/// Where one surah stands, for its info sheet: its pages along the mushaf's 30 juz, and its place
/// in the order of revelation among the 114, the Makki surahs before the Hijrah and the Madani after.
struct SurahPlaceStrips: View {
    let surah: Surah
    let quran: [Surah]
    let accent: Color

    /// The page each juz starts on, worked out once from the ayahs.
    private static var juzPages: [Int] = []

    private var juzStarts: [Int] {
        if Self.juzPages.isEmpty {
            var first: [Int: Int] = [:]
            for surah in quran {
                for ayah in surah.ayahs {
                    if let juz = ayah.juz, let page = ayah.page, page < (first[juz] ?? .max) { first[juz] = page }
                }
            }
            Self.juzPages = first.keys.sorted().compactMap { first[$0] }
        }
        return Self.juzPages
    }

    /// The page each manzil starts on, worked out once from the division table.
    private static var manzilPages: [Int] = []

    private var manzilStarts: [Int] {
        if Self.manzilPages.isEmpty, QuranMetadata.count(of: .manzil) > 0 {
            Self.manzilPages = (1...QuranMetadata.count(of: .manzil)).compactMap { number in
                guard let start = QuranMetadata.range(of: .manzil, number: number)?.start else { return nil }
                return quran.first { $0.id == start.surah }?.ayahs.first { $0.id == start.ayah }?.page
            }
        }
        return Self.manzilPages
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            mushafStrip
            manzilStrip
            revelationStrip
        }
        .padding(.top, 6)
        .accessibilityElement(children: .combine)
    }

    private var mushafStrip: some View {
        let total = CGFloat(max(quran.compactMap(\.pageEnd).max() ?? 604, 1))
        let first = surah.pageStart ?? 1, last = surah.pageEnd ?? first
        let starts = juzStarts
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text("In the mushaf")
                    .font(.caption.weight(.semibold))
                Spacer(minLength: 8)
                Text(first == last ? String(localized: "Page \(first)") : String(localized: "Pages \(first)–\(last)"))
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            GeometryReader { geometry in
                let width = geometry.size.width
                ZStack(alignment: .topLeading) {
                    ForEach(Array(starts.enumerated()), id: \.offset) { index, page in
                        let end = index + 1 < starts.count ? starts[index + 1] : Int(total) + 1
                        let from = CGFloat(page - 1) / total * width, to = CGFloat(end - 1) / total * width
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(Color.primary.opacity(index.isMultiple(of: 2) ? 0.16 : 0.09))
                            .frame(width: max(to - from - 1, 1), height: 10)
                            .position(x: (from + to) / 2, y: 8)
                    }
                    let from = CGFloat(first - 1) / total * width
                    let span = max(CGFloat(last - first + 1) / total * width, 3)
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(accent)
                        .frame(width: span, height: 16)
                        .position(x: min(from + span / 2, width - span / 2), y: 8)
                }
            }
            .frame(height: 16)
            .environment(\.layoutDirection, .leftToRight)
            HStack {
                Text("Juz 1")
                Spacer()
                Text(String(localized: "Juz \(starts.count)"))
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .environment(\.layoutDirection, .leftToRight)
        }
    }

    /// Its manzil among the seven, the week's reading (Abu, 2026-12-14: "Explain what manzil is").
    @ViewBuilder
    private var manzilStrip: some View {
        let starts = manzilStarts
        if starts.count > 1, let mine = QuranMetadata.number(of: .manzil, surah: surah.id, ayah: 1) {
            let total = CGFloat(max(quran.compactMap(\.pageEnd).max() ?? 604, 1))
            let first = surah.pageStart ?? 1, last = surah.pageEnd ?? first
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text("In a week's reading")
                        .font(.caption.weight(.semibold))
                    Spacer(minLength: 8)
                    Text(String(localized: "Manzil \(mine) of \(starts.count)"))
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                GeometryReader { geometry in
                    let width = geometry.size.width
                    ZStack(alignment: .topLeading) {
                        ForEach(Array(starts.enumerated()), id: \.offset) { index, page in
                            let end = index + 1 < starts.count ? starts[index + 1] : Int(total) + 1
                            let from = CGFloat(page - 1) / total * width, to = CGFloat(end - 1) / total * width
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(index + 1 == mine ? accent.opacity(0.35) : Color.primary.opacity(index.isMultiple(of: 2) ? 0.16 : 0.09))
                                .frame(width: max(to - from - 2, 1), height: 10)
                                .position(x: (from + to) / 2, y: 8)
                        }
                        let from = CGFloat(first - 1) / total * width
                        let span = max(CGFloat(last - first + 1) / total * width, 3)
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(accent)
                            .frame(width: span, height: 16)
                            .position(x: min(from + span / 2, width - span / 2), y: 8)
                    }
                }
                .frame(height: 16)
                .environment(\.layoutDirection, .leftToRight)
                HStack {
                    Text(String(localized: "Manzil \(1)"))
                    Spacer()
                    Text(String(localized: "Manzil \(starts.count)"))
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .environment(\.layoutDirection, .leftToRight)
            }
        }
    }

    @ViewBuilder
    private var revelationStrip: some View {
        let ordered = quran.filter { $0.revelationOrder != nil }.sorted { ($0.revelationOrder ?? 0) < ($1.revelationOrder ?? 0) }
        let makki = ordered.filter { $0.type == "makkan" }.count
        // The Hijrah between the two only where every Makki surah comes before every Madani one.
        let divides = ordered.prefix(makki).allSatisfy { $0.type == "makkan" }
        if let order = surah.revelationOrder, !ordered.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text("In the order of revelation")
                        .font(.caption.weight(.semibold))
                    Spacer(minLength: 8)
                    Text(String(localized: "\(order) of \(ordered.count)"))
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                GeometryReader { geometry in
                    let width = geometry.size.width
                    let step = width / CGFloat(ordered.count)
                    ZStack(alignment: .topLeading) {
                        Canvas { context, _ in
                            for (index, each) in ordered.enumerated() {
                                let isThis = each.id == surah.id
                                let rect = CGRect(x: CGFloat(index) * step + 0.3, y: isThis ? 0 : 3,
                                                  width: max(step - 0.6, 0.8), height: isThis ? 16 : 10)
                                let ink: Color = isThis ? accent
                                    : (each.type == "makkan" ? accent.opacity(0.3) : Color.primary.opacity(0.22))
                                context.fill(Path(roundedRect: rect, cornerRadius: 0.8), with: .color(ink))
                            }
                            if divides, makki > 0, makki < ordered.count {
                                var line = Path()
                                line.addRect(CGRect(x: CGFloat(makki) * step - 0.5, y: -2, width: 1, height: 20))
                                context.fill(line, with: .color(Color.primary.opacity(0.7)))
                            }
                        }
                        if let index = ordered.firstIndex(where: { $0.id == surah.id }) {
                            Image(systemName: "arrowtriangle.down.fill")
                                .font(.system(size: 7))
                                .foregroundStyle(accent)
                                .position(x: (CGFloat(index) + 0.5) * step, y: -6)
                        }
                    }
                }
                .frame(height: 16)
                .padding(.top, 8)
                .environment(\.layoutDirection, .leftToRight)
                if divides, makki > 0 {
                    GeometryReader { geometry in
                        let split = geometry.size.width * CGFloat(makki) / CGFloat(ordered.count)
                        ZStack(alignment: .topLeading) {
                            Text("Makki")
                                .fixedSize()
                                .position(x: split / 2, y: 7)
                            Text("Hijrah")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(Color.primary)
                                .fixedSize()
                                .position(x: split, y: 7)
                            Text("Madani")
                                .fixedSize()
                                .position(x: split + (geometry.size.width - split) / 2 + 10, y: 7)
                        }
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(height: 14)
                    .environment(\.layoutDirection, .leftToRight)
                }
            }
        }
    }
}

// MARK: - A surah's themes

// A surah's themes as pictures on its info sheet (Abu, 2026-12-23: "Could be nice to have Surah info and
// theme charts and graphics like showing how the themes change"). Two things the packs already hold, drawn
// along the surah's own ayahs:
// - its PASSAGES (`SurahSectionsStore`, the outline Highlight Themes paints) as one ribbon from the first
//   ayah to the last, each passage as wide as its ayahs and in its own colour, with the passages named
//   under it;
// - its TOPICS (`ThematicTopicsStore`), the ones naming the most of its ayahs, each a row of marks where it
//   falls.
// Counted from the packs when the sheet opens, never typed in. The ribbon says nothing about how much of the
// surah a colour's MEANING takes: `ThemeColorGuide` gives a passage it cannot read a colour by rotation, so
// a share by meaning would count guesses.

/// One stretch of a surah under one passage of its outline. An outline can nest a passage in a passage: the
/// narrowest passage naming an ayah has it, as in the reader's wash, so a wide passage a narrow one sits
/// inside comes back after it as a second stretch.
struct SurahThemeSegment: Identifiable, Hashable {
    let id: String
    let section: SurahSection
    let first: Int
    let last: Int

    var ayahCount: Int { last - first + 1 }

    /// "Ayahs 7-18", or "Ayah 3".
    var rangeLabel: String {
        first == last ? String(localized: "Ayah \(first)") : String(localized: "Ayahs \(first)-\(last)")
    }

    /// The passage's name in the interface's script.
    var title: String {
        AppLanguage.isArabicScript && !section.titleArabic.isEmpty ? section.titleArabic : section.title
    }
}

/// A surah's passages and topics, counted once a surah and kept.
struct SurahThemeAtlas {
    struct TopicRow: Identifiable {
        let topic: ThemeTopic
        /// The surah's ayahs the topic names, in order.
        let ayahs: [Int]

        var id: String { topic.id }
    }

    let surah: Int
    let ayahCount: Int
    /// The surah from its first ayah to its last, a stretch for each passage.
    let segments: [SurahThemeSegment]
    /// Every topic naming an ayah of the surah, the one naming the most first.
    let topics: [TopicRow]

    var isEmpty: Bool { segments.isEmpty && topics.isEmpty }

    private static let lock = NSLock()
    private static var kept: [Int: SurahThemeAtlas] = [:]

    /// The atlas counted earlier in this run, if it was.
    static func kept(surah: Int) -> SurahThemeAtlas? {
        lock.lock(); defer { lock.unlock() }
        return kept[surah]
    }

    /// The surah's atlas, counted now if it has not been. Safe off the main thread.
    static func atlas(surah: Int, ayahCount: Int) -> SurahThemeAtlas {
        if let found = kept(surah: surah), found.ayahCount == ayahCount { return found }
        let made = SurahThemeAtlas(surah: surah, ayahCount: ayahCount)
        lock.lock(); defer { lock.unlock() }
        kept[surah] = made
        return made
    }

    private static var keptPassages: [Int: (ayahCount: Int, segments: [SurahThemeSegment])] = [:]

    /// The surah's passages alone, for a ribbon with no topics under it (the theme legend, the held ayah's
    /// sheet): counted the first time, which is light enough for a body pass, and kept. Safe off the main
    /// thread.
    static func passages(surah: Int, ayahCount: Int) -> [SurahThemeSegment] {
        lock.lock()
        if let found = keptPassages[surah], found.ayahCount == ayahCount { lock.unlock(); return found.segments }
        lock.unlock()

        var segments: [SurahThemeSegment] = []
        let sections = SurahSectionsStore.isBundled ? SurahSectionsStore.shared.sections(surah: surah) : []
        if !sections.isEmpty, ayahCount > 0 {
            var running: (section: SurahSection, first: Int)?
            func close(before ayah: Int) {
                guard let stretch = running else { return }
                segments.append(SurahThemeSegment(id: "\(stretch.section.id)#\(stretch.first)", section: stretch.section,
                                                  first: stretch.first, last: ayah - 1))
                running = nil
            }
            for ayah in 1...ayahCount {
                // The narrowest passage naming the ayah; of two as narrow, the outline's earlier one.
                let owner = sections.filter { $0.contains(ayah: ayah) }
                    .min { ($0.ayahCount, $0.order) < ($1.ayahCount, $1.order) }
                if owner?.id != running?.section.id { close(before: ayah) }
                if running == nil, let owner { running = (owner, ayah) }
            }
            close(before: ayahCount + 1)
        }
        lock.lock(); defer { lock.unlock() }
        keptPassages[surah] = (ayahCount, segments)
        return segments
    }

    init(surah: Int, ayahCount: Int) {
        self.surah = surah
        self.ayahCount = ayahCount
        self.segments = Self.passages(surah: surah, ayahCount: ayahCount)

        var rows: [TopicRow] = []
        if ThematicTopicsStore.isBundled, ayahCount > 0 {
            rows = Self.rows(of: ThematicTopicsStore.shared.topics(), surah: surah, ayahCount: ayahCount)
        }
        topics = rows
    }

    /// The given topics with the surah's ayahs each one names, the one naming the most first.
    static func rows(of topics: [ThemeTopic], surah: Int, ayahCount: Int) -> [TopicRow] {
        let prefix = "\(surah):"
        return topics.compactMap { topic -> TopicRow? in
            var mine = Set<Int>()
            for key in topic.ayahs where key.hasPrefix(prefix) {
                if let ayah = Int(key.dropFirst(prefix.count)), (1...max(ayahCount, 1)).contains(ayah) { mine.insert(ayah) }
            }
            return mine.isEmpty ? nil : TopicRow(topic: topic, ayahs: mine.sorted())
        }
        .sorted { one, other in
            if one.ayahs.count != other.ayahs.count { return one.ayahs.count > other.ayahs.count }
            if one.ayahs[0] != other.ayahs[0] { return one.ayahs[0] < other.ayahs[0] }
            return one.topic.name < other.topic.name
        }
    }
}

/// A surah's passages as one ribbon from its first ayah to its last: a block for each passage, as wide as its
/// ayahs and in the color Highlight Themes gives it, with the first and last ayah named under its ends. One
/// picture in three places: the surah's info sheet, the theme legend's PASSAGES, and the held ayah's sheet,
/// where a pin stands on the ayah (Abu, 2026-12-24: "Add it in theme legend too ... maybe hold down ayah
/// showing like where it is"). A finger slid over it names each passage.
struct SurahThemeRibbon: View {
    let segments: [SurahThemeSegment]
    let ayahCount: Int
    var height: CGFloat = 18
    /// The ayah the pin stands on, where the ribbon says where one ayah is.
    var marked: Int? = nil
    /// A passage was tapped: its first ayah, where the ribbon opens what it shows.
    var open: ((Int) -> Void)? = nil

    /// The passage holding an ayah, as the ribbon draws it.
    static func segment(holding ayah: Int, in segments: [SurahThemeSegment]) -> SurahThemeSegment? {
        segments.first { ($0.first...$0.last).contains(ayah) }
    }

    var body: some View {
        VStack(spacing: 4) {
            DataSplitBar(parts: segments.map { segment in
                DataSplitBar.Part(id: segment.id, value: Double(segment.ayahCount),
                                  color: SurahSectionsStore.shared.color(for: segment.section).color,
                                  spoken: segment.title, heading: segment.rangeLabel)
            }, height: height, select: open.map { open -> (DataSplitBar.Part) -> Void in
                { part in
                    if let segment = segments.first(where: { $0.id == part.id }) { open(segment.first) }
                }
            // An ayah takes the stretch from the one before it to itself: the pin stands in its middle.
            }, marker: marked.map { Double($0 - (segments.first?.first ?? 1)) + 0.5 })
            HStack(spacing: 4) {
                Text(String(localized: "Ayah \(1)").localizedDigits)
                Spacer(minLength: 4)
                Text(String(localized: "Ayah \(ayahCount)").localizedDigits)
            }
            .font(.caption2)
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .accessibilityHidden(true)
        }
    }
}

/// The two pictures of a surah's themes, for its info sheet: how its passages follow one another, and where
/// its most-named topics fall. A passage opens its first ayah; a topic opens its page.
struct SurahThemesPictures: View {
    let atlas: SurahThemeAtlas
    let accent: Color
    /// A passage was chosen: its first ayah opens in the reader.
    let openAyah: (Int) -> Void
    /// A topic was chosen: its page opens.
    let openTopic: (ThemeTopic) -> Void

    @Environment(\.chartShare) private var share
    @State private var showsEveryPassage = false

    /// An outline longer than this folds to its first few passages.
    static let foldsPast = 6
    static let foldedPassages = 4
    /// The topics the second picture has room for.
    static let topicRows = 5

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !atlas.segments.isEmpty { passages }
            if !atlas.segments.isEmpty, !atlas.topics.isEmpty { Divider() }
            if !atlas.topics.isEmpty { topics }
        }
    }

    private func heading(_ title: String, _ symbol: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Label(title, systemImage: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(accent)
                .frame(maxWidth: .infinity, alignment: .leading)
            ShareChartButton()
        }
    }

    private func note(_ text: String) -> some View {
        Text(text.localizedDigits)
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: The passages

    private var passages: some View {
        let segments = atlas.segments
        let title = String(localized: "How the Themes Change")
        return VStack(alignment: .leading, spacing: 8) {
            heading(title, "rectangle.split.3x1.fill")
            if segments.count > 1 {
                SurahThemeRibbon(segments: segments, ayahCount: atlas.ayahCount, open: openAyah)
            }
            PassageRows(segments: segments, folds: share?.photographing != true, showsEvery: $showsEveryPassage, accent: accent, open: openAyah)
            note(segments.count > 1
                 ? String(localized: "The surah from its first ayah to its last. Each block is one passage, as wide as its ayahs, in the color Highlight Themes gives it. Tap a passage to open it.")
                 : String(localized: "This surah is one passage from its first ayah to its last, in the color Highlight Themes gives it. Tap it to open it."))
        }
        .sharesChart(title)
    }

    /// The passages by name under the ribbon: a long outline shows its first few until asked for the rest.
    private struct PassageRows: View {
        let segments: [SurahThemeSegment]
        /// False while the picture is being sent, when every passage stands in it.
        let folds: Bool
        @Binding var showsEvery: Bool
        let accent: Color
        let open: (Int) -> Void

        var body: some View {
            let long = segments.count > SurahThemesPictures.foldsPast
            let folded = long && folds && !showsEvery
            VStack(alignment: .leading, spacing: 0) {
                ForEach(folded ? Array(segments.prefix(SurahThemesPictures.foldedPassages)) : segments) { segment in
                    row(segment)
                }
                if long, folds {
                    Button {
                        Settings.shared.hapticFeedback()
                        withAnimation(.easeInOut) { showsEvery.toggle() }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: showsEvery ? "chevron.up.circle" : "chevron.down.circle")
                                .font(.subheadline)
                                .accessibilityHidden(true)
                            Text(showsEvery ? String(localized: "Show Fewer") : String(localized: "Show All \(segments.count) Passages"))
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                        }
                        .foregroundColor(accent)
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }

        /// One passage: its colour's dot and range, its name, and how many ayahs it runs.
        private func row(_ segment: SurahThemeSegment) -> some View {
            let wash = SurahSectionsStore.shared.color(for: segment.section)
            let count = segment.ayahCount == 1 ? String(localized: "\(segment.ayahCount) ayah") : String(localized: "\(segment.ayahCount) ayahs")
            return Button {
                Settings.shared.hapticFeedback()
                open(segment.first)
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(wash.color)
                                .frame(width: 8, height: 8)
                            Text(segment.rangeLabel.localizedDigits.localizedUppercase)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.secondary)
                        }
                        Text(segment.title)
                            .font(.footnote.weight(.medium))
                            .foregroundColor(.primary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    Text(count.localizedDigits)
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 5)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text("Opens the ayah"))
        }
    }

    // MARK: The topics

    private var topics: some View {
        let rows = Array(atlas.topics.prefix(Self.topicRows))
        let title = String(localized: "Where Its Topics Fall")
        return VStack(alignment: .leading, spacing: 8) {
            heading(title, "tag.fill")
            DataTickRowChart(rows: rows.map { row in
                DataTickRowChart.Row(id: row.id, label: row.topic.displayName, places: row.ayahs, spoken: Self.spoken(row.ayahs))
            }, slots: 1...max(atlas.ayahCount, 1),
               ends: (first: String(localized: "Ayah \(1)"), last: String(localized: "Ayah \(atlas.ayahCount)")),
               tint: accent, select: { chosen in
                if let row = rows.first(where: { $0.id == chosen.id }) { openTopic(row.topic) }
            })
            note(atlas.topics.count > rows.count
                 ? String(localized: "The \(rows.count) topics that name the most of its ayahs, each marked where it falls. \(atlas.topics.count) topics name an ayah of this surah. Tap a topic to read its ayahs.")
                 : String(localized: "Every topic that names an ayah of this surah, each marked where it falls. Tap a topic to read its ayahs."))
        }
        .sharesChart(title)
    }

    /// "8 ayahs, from ayah 3 to ayah 30", or "Ayah 5".
    static func spoken(_ ayahs: [Int]) -> String {
        guard let first = ayahs.first, let last = ayahs.last else { return "" }
        return ayahs.count == 1 ? String(localized: "Ayah \(first)")
                                : String(localized: "\(ayahs.count) ayahs, from ayah \(first) to ayah \(last)")
    }
}

/// The themes card of a surah's info sheet: `SurahThemesPictures` on the sheet's own card. The packs are
/// read off the main thread the first time (the topics' is not open until something asks), so the sheet
/// opens at once and the card joins it a moment later; every time after, it is there from the first frame.
struct SurahThemesCard: View {
    let surah: Int
    let ayahCount: Int
    let accent: Color
    let openAyah: (Int) -> Void
    let openTopic: (ThemeTopic) -> Void

    @State private var atlas: SurahThemeAtlas?

    init(surah: Int, ayahCount: Int, accent: Color, openAyah: @escaping (Int) -> Void, openTopic: @escaping (ThemeTopic) -> Void) {
        self.surah = surah
        self.ayahCount = ayahCount
        self.accent = accent
        self.openAyah = openAyah
        self.openTopic = openTopic
        _atlas = State(initialValue: SurahThemeAtlas.kept(surah: surah))
    }

    var body: some View {
        // A stack, not a Group: a task on a Group with nothing in it never starts.
        VStack(spacing: 0) {
            if let atlas, atlas.surah == surah, !atlas.isEmpty {
                SurahThemesPictures(atlas: atlas, accent: accent, openAyah: openAyah, openTopic: openTopic)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentSurface(rectangle: true, useColor: 0.08)
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(accent.opacity(0.18), lineWidth: 1)
                    )
            }
        }
        .task(id: surah) {
            guard atlas?.surah != surah else { return }
            let surah = surah, ayahCount = ayahCount
            atlas = await Task.detached(priority: .userInitiated) { SurahThemeAtlas.atlas(surah: surah, ayahCount: ayahCount) }.value
        }
    }
}

#endif
