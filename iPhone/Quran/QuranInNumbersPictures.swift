#if os(iOS)
import SwiftUI

// Quran Stats page's second set of pictures (Abu, 2026-12-14: "Explain what manzil is. More
// diagrams in Quran. More artwork more graphics more pretty"): how the mushaf is divided, the seven
// manzils as a week's reading, every page as a mosaic, where its middle falls, the surahs on a
// sunflower's spiral in the order they came down, the ten ways a surah opens, and the basmalah written
// 114 times. Each reads the same `MushafAtlas` as the pictures in QuranInNumbersVisuals.swift.

// MARK: - How it is divided

/// The mushaf's divisions as a ladder of bars on one line of pages, from the 7 manzils down to the
/// pages, each step a paler ink. A finger along it marks the division under it on every bar and reads
/// out the ayah there with its number in each; a tap opens it.
struct MushafDivisions: View {
    struct Level: Identifiable {
        let id: Int
        let name: String
        let gloss: String
        let stretches: [MushafAtlas.Stretch]
        /// The ink's strength: the big divisions bold, the fine ones pale.
        let strength: Double
    }

    let atlas: MushafAtlas
    let accent: Color
    var open: ((Int, Int?) -> Void)? = nil

    /// The finger's place on the line, in pages from the start.
    @State private var finger: Double?
    private let barHeight: CGFloat = 14

    private var levels: [Level] {
        let pageCount = max(Int(atlas.total.rounded()), 1)
        let pages = (1...pageCount).map { MushafAtlas.Stretch(id: $0, start: Double($0 - 1), end: Double($0)) }
        return [
            Level(id: 0, name: QuranMetadata.Division.manzil.title,
                  gloss: String(localized: "a seventh, one a day for a week"), stretches: atlas.manzils, strength: 1),
            Level(id: 1, name: String(localized: "Juz"),
                  gloss: String(localized: "a thirtieth, one a day for a month"), stretches: atlas.juz, strength: 0.8),
            Level(id: 2, name: QuranMetadata.Division.hizb.title,
                  gloss: String(localized: "half a juz"), stretches: atlas.hizbs, strength: 0.64),
            Level(id: 3, name: QuranMetadata.Division.ruku.title,
                  gloss: String(localized: "a passage, by its meaning"), stretches: atlas.rukus, strength: 0.5),
            Level(id: 4, name: String(localized: "Page"),
                  gloss: String(localized: "as the Madinah mushaf prints it"), stretches: pages, strength: 0.38),
        ]
        .filter { !$0.stretches.isEmpty }
    }

    var body: some View {
        let levels = levels
        VStack(alignment: .leading, spacing: 10) {
            ForEach(levels) { level in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(level.name)
                            .font(.caption.weight(.semibold))
                        Text(level.gloss)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 6)
                        Text(verbatim: level.stretches.count.formatted())
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(accent)
                    }
                    bar(level)
                }
            }
            HStack {
                Text(verbatim: "1")
                Spacer()
                Text(verbatim: Int(atlas.total.rounded()).formatted())
            }
            .font(.caption2)
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .environment(\.layoutDirection, .leftToRight)
        }
        .overlay { scrub }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "How the mushaf is divided"))
        .accessibilityValue(levels.map { "\($0.name) \($0.stretches.count)" }.joined(separator: ", "))
    }

    private func bar(_ level: Level) -> some View {
        Canvas { context, size in
            let scale = size.width / CGFloat(max(atlas.total, 1))
            // Pieces too narrow for a gap touch, and their alternating ink becomes a texture.
            let fine = size.width / CGFloat(max(level.stretches.count, 1)) < 4
            for (index, stretch) in level.stretches.enumerated() {
                let from = CGFloat(stretch.start) * scale, to = CGFloat(stretch.end) * scale
                let rect = CGRect(x: from, y: 0, width: max(to - from - (fine ? 0 : 1.5), 0.5), height: size.height)
                let ink = accent.opacity(level.strength * (index.isMultiple(of: 2) ? 1 : 0.55))
                context.fill(Path(roundedRect: rect, cornerRadius: fine ? 0 : 3), with: .color(ink))
            }
            if let finger, let stretch = level.stretches.last(where: { $0.start <= finger }) {
                let from = CGFloat(stretch.start) * scale
                let width = max(CGFloat(stretch.end) * scale - from, 2.5)
                let rect = CGRect(x: min(from, size.width - width), y: 0, width: width, height: size.height)
                context.fill(Path(roundedRect: rect, cornerRadius: min(3, width / 2)), with: .color(.primary))
            }
        }
        .frame(height: barHeight)
        .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
        .environment(\.layoutDirection, .leftToRight)
    }

    private var scrub: some View {
        GeometryReader { geometry in
            let width = max(geometry.size.width, 1)
            ZStack(alignment: .topLeading) {
                DataScrubSurface(
                    track: { location in
                        guard let location else {
                            finger = nil
                            return
                        }
                        let at = Double(min(max(location.x, 0), width - 0.01) / width) * atlas.total
                        // A tick at each new page, not each ayah: 6,236 of them would buzz.
                        DataScrubFeedback.step(from: finger.map { AnyHashable(Int($0)) }, to: AnyHashable(Int(at)))
                        finger = at
                    },
                    tap: open.map { open -> (CGPoint) -> Void in
                        { location in
                            let at = Double(min(max(location.x, 0), width - 0.01) / width) * atlas.total
                            guard let place = atlas.place(at: at) else { return }
                            Settings.shared.hapticFeedback()
                            open(place.surah, place.ayah)
                        }
                    }
                )
                if let finger, let place = atlas.place(at: finger) {
                    DataCalloutPlacement(x: CGFloat(finger / max(atlas.total, 1)) * width, top: 0, ceiling: 0) {
                        DataCalloutView(callout: callout(place))
                            .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
                    }
                    .allowsHitTesting(false)
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    /// The ayah under the finger and its number in every division.
    private func callout(_ place: MushafAtlas.Place) -> DataCallout {
        var lines: [DataCallout.Line] = []
        func add(_ division: QuranMetadata.Division) {
            if let number = QuranMetadata.number(of: division, surah: place.surah, ayah: place.ayah) {
                lines.append(DataCallout.Line(label: division.title, value: "\(number)"))
            }
        }
        add(.manzil)
        if let juz = place.juz { lines.append(DataCallout.Line(label: String(localized: "Juz"), value: "\(juz)")) }
        add(.hizb)
        add(.ruku)
        if let page = place.page { lines.append(DataCallout.Line(label: String(localized: "Page"), value: "\(page)")) }
        let name = atlas.span(place.surah)?.name ?? ""
        return DataCallout(String(localized: "\(place.surah):\(place.ayah), \(name)"), lines: lines)
    }
}

// MARK: - The seven manzils

/// The seven manzils as a week's reading: a column for each, as tall as its pages and striped with its
/// surahs, the first on the right so that their initials, in the medallions over them, spell فَمِي
/// بِشَوْقٍ as Arabic is read. A finger across the columns reads each one out; a tap opens its first surah.
struct ManzilWeek: View {
    struct Night: Identifiable {
        let id: Int
        let stretch: MushafAtlas.Stretch
        let spans: [MushafAtlas.SurahSpan]
        let letter: Character?
        var pages: Double { stretch.end - stretch.start }
    }

    let atlas: MushafAtlas
    let accent: Color
    var open: ((Int, Int?) -> Void)? = nil

    @Environment(\.appearance) private var appearance
    @State private var finger: Int?
    private let tallest: CGFloat = 150

    /// The first letter of each manzil's first surah, as the saying gives it: al-Fatihah, al-Ma'idah,
    /// Yunus, Bani Isra'il (al-Isra), ash-Shu'ara, wa's-Saffat and Qaf.
    static let initials: [Int: Character] = [1: "ف", 5: "م", 10: "ي", 17: "ب", 26: "ش", 37: "و", 50: "ق"]

    static func nights(_ atlas: MushafAtlas) -> [Night] {
        atlas.manzils.map { manzil in
            let spans = atlas.surahs.filter { $0.start >= manzil.start - 0.001 && $0.start < manzil.end - 0.001 }
            return Night(id: manzil.id, stretch: manzil, spans: spans, letter: spans.first.flatMap { initials[$0.id] })
        }
    }

    var body: some View {
        let nights = Self.nights(atlas)
        let longest = nights.map(\.pages).max() ?? 1
        VStack(spacing: 14) {
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(nights) { night in
                    column(night, height: tallest * CGFloat(night.pages / max(longest, 1)))
                }
            }
            // The first manzil on the right, so the letters read as the phrase under them.
            .environment(\.layoutDirection, .rightToLeft)
            .overlay { scrub(nights) }

            if nights.count == 7, nights.allSatisfy({ $0.letter != nil }) {
                VStack(spacing: 2) {
                    Text(verbatim: appearance.tashkeel("فَمِي بِشَوقٍ"))
                        .font(Font.arabic(dottedArabicFace(appearance.islamArabicFontName), size: 30, relativeTo: .title))
                        .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                        .foregroundStyle(accent)
                    Text("“My mouth, with longing”")
                        .font(.caption.italic())
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func column(_ night: Night, height: CGFloat) -> some View {
        let isShown = finger == night.id
        return VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(accent.opacity(isShown ? 0.3 : 0.14))
                Circle()
                    .strokeBorder(accent, lineWidth: 1.5)
                if let letter = night.letter {
                    // A lone ي in an Uthmani face loses its dots: the prose twin keeps them.
                    Text(verbatim: String(letter))
                        .font(Font.arabic(dottedArabicFace(appearance.islamArabicFontName), size: 18, relativeTo: .body))
                        .arabicFontDesign(custom: appearance.islamUsesCustomArabicFace)
                        .foregroundStyle(accent)
                } else {
                    Text(verbatim: "\(night.id)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(accent)
                }
            }
            .frame(width: 32, height: 32)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)

            Canvas { context, size in
                let total = night.spans.reduce(0) { $0 + $1.length }
                var y: CGFloat = 0
                for (index, span) in night.spans.enumerated() {
                    let band = size.height * CGFloat(span.length / max(total, 0.0001))
                    let ink = span.makki ? accent : madaniInk
                    let rect = CGRect(x: 0, y: y, width: size.width, height: max(band - (band > 3 ? 1 : 0), 0.4))
                    context.fill(Path(rect), with: .color(index.isMultiple(of: 2) ? ink : ink.opacity(0.6)))
                    y += band
                }
            }
            .frame(height: max(height, 8))
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(Color.primary, lineWidth: isShown ? 1.5 : 0)
            )

            Text(verbatim: "\(night.spans.count)")
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(isShown ? Color.primary : Color.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Manzil \(night.id)"))
        .accessibilityValue(spoken(night))
        .accessibilityAddTraits(open == nil ? [] : .isButton)
        .accessibilityAction {
            if let open, let first = night.spans.first { open(first.id, nil) }
        }
    }

    private func scrub(_ nights: [Night]) -> some View {
        GeometryReader { geometry in
            let width = max(geometry.size.width, 1)
            let step = width / CGFloat(max(nights.count, 1))
            // Laid out from the right: the slot at the left is the last manzil.
            let night: (CGFloat) -> Night? = { x in
                let slot = min(max(Int(x / step), 0), nights.count - 1)
                return nights.indices.contains(nights.count - 1 - slot) ? nights[nights.count - 1 - slot] : nil
            }
            ZStack(alignment: .topLeading) {
                DataScrubSurface(
                    track: { location in
                        let found = location.flatMap { night($0.x)?.id }
                        DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                        finger = found
                    },
                    tap: open.map { open -> (CGPoint) -> Void in
                        { location in
                            guard let first = night(location.x)?.spans.first else { return }
                            Settings.shared.hapticFeedback()
                            open(first.id, nil)
                        }
                    }
                )
                if let finger, let index = nights.firstIndex(where: { $0.id == finger }) {
                    let slot = nights.count - 1 - index
                    DataCalloutPlacement(x: (CGFloat(slot) + 0.5) * step, top: 0, ceiling: 0) {
                        DataCalloutView(callout: callout(nights[index]))
                            .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
                    }
                    .allowsHitTesting(false)
                }
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func callout(_ night: Night) -> DataCallout {
        var lines: [DataCallout.Line] = []
        if let first = night.spans.first, let last = night.spans.last {
            lines.append(DataCallout.Line(value: first.id == last.id ? first.name : String(localized: "\(first.name) to \(last.name)")))
        }
        lines.append(DataCallout.Line(value: String(localized: "\(night.spans.count) surahs")))
        lines.append(DataCallout.Line(value: String(localized: "\(Int(night.pages.rounded())) pages")))
        return DataCallout(String(localized: "Manzil \(night.id)"), lines: lines)
    }

    private func spoken(_ night: Night) -> String {
        guard let first = night.spans.first, let last = night.spans.last else { return "" }
        return "\(String(localized: "\(first.name) to \(last.name)")), \(String(localized: "\(night.spans.count) surahs")), \(String(localized: "\(Int(night.pages.rounded())) pages"))"
    }
}

// MARK: - Every page

/// Where each page's square stands in the mosaic.
struct PageMosaicMetrics: Equatable {
    let width: CGFloat
    let columns: Int
    let label: CGFloat
    let gap: CGFloat
    let rowHeight: CGFloat
    /// In Arabic and Urdu a row starts at the right, as the mushaf itself does.
    var mirrored = AppLanguage.isRightToLeft

    /// The middle of the juz numbers, beside each row's first page.
    var labelX: CGFloat { mirrored ? width - (label / 2 - 2) : label / 2 - 2 }

    var cellWidth: CGFloat { max((width - label - gap * CGFloat(columns - 1)) / CGFloat(max(columns, 1)), 2) }

    func cell(row: Int, column: Int) -> CGRect {
        let x = label + CGFloat(column) * (cellWidth + gap)
        return CGRect(x: mirrored ? width - x - cellWidth : x, y: CGFloat(row) * (rowHeight + gap),
                      width: cellWidth, height: rowHeight)
    }

    func height(rows: Int) -> CGFloat { CGFloat(rows) * (rowHeight + gap) - gap }

    func spot(_ point: CGPoint) -> (row: Int, column: Int) {
        let x = mirrored ? width - point.x : point.x
        return (Int(point.y / (rowHeight + gap)), Int((x - label) / (cellWidth + gap)))
    }
}

/// The mushaf's pages as a mosaic, a row for each juz: each page a square, split between the surahs on
/// it by their words there, Makki in the accent and Madani in grey. The pages with a prostration carry
/// a white dot and the last read page a ring. A finger reads out the page under it; a tap opens it.
struct MushafPages: View {
    let atlas: MushafAtlas
    let accent: Color
    var open: ((Int, Int?) -> Void)? = nil

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var finger: Int?

    private let rowHeight: CGFloat = 13
    private let gap: CGFloat = 2
    private let label: CGFloat = 20

    /// The pages in rows, a row for each juz (the juz of each page's first ayah).
    static func rows(_ atlas: MushafAtlas) -> [[MushafAtlas.Sheet]] {
        Dictionary(grouping: atlas.sheets, by: \.juz).sorted { $0.key < $1.key }.map(\.value)
    }

    var body: some View {
        let rows = Self.rows(atlas)
        let columns = max(rows.map(\.count).max() ?? 20, 1)
        let height = CGFloat(rows.count) * (rowHeight + gap) - gap
        VStack(spacing: 12) {
            GeometryReader { geometry in
                let metrics = PageMosaicMetrics(width: geometry.size.width, columns: columns, label: label,
                                                gap: gap, rowHeight: rowHeight)
                mosaic(rows, metrics: metrics)
            }
            .frame(height: max(height, 1))
            .frame(maxWidth: 460)
            .frame(maxWidth: .infinity)
            .environment(\.layoutDirection, .leftToRight)

            InkLegend {
                InkKey(title: String(localized: "Makki")) { RoundedRectangle(cornerRadius: 2).fill(accent).frame(width: 8, height: 10) }
                InkKey(title: String(localized: "Madani")) { RoundedRectangle(cornerRadius: 2).fill(madaniInk).frame(width: 8, height: 10) }
                InkKey(title: String(localized: "Prostration")) { prostrationDot.frame(width: 7, height: 7) }
                if atlas.lastRead != nil {
                    InkKey(title: String(localized: "Last Read")) {
                        RoundedRectangle(cornerRadius: 2).strokeBorder(Color.primary, lineWidth: 1.5).frame(width: 10, height: 12)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Every page of the mushaf"))
        .accessibilityValue(spokenValue(rows))
    }

    private func mosaic(_ rows: [[MushafAtlas.Sheet]], metrics: PageMosaicMetrics) -> some View {
        let lastPage = atlas.lastRead?.page
        let shown = finger.flatMap { page in locate(page, in: rows) }
        let read = lastPage.flatMap { locate($0, in: rows) }
        return ZStack(alignment: .topLeading) {
            MushafPagesInk(rows: rows, accent: accent, metrics: metrics)
                .equatable()

            ForEach(rows.indices, id: \.self) { index in
                if index == 0 || (index + 1).isMultiple(of: 5) {
                    Text(verbatim: "\(rows[index].first?.juz ?? index + 1)")
                        .font(.system(size: 9, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .fixedSize()
                        .position(x: metrics.labelX, y: metrics.cell(row: index, column: 0).midY)
                }
            }

            if let read {
                let cell = metrics.cell(row: read.row, column: read.column)
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .strokeBorder(Color.primary, lineWidth: 1.5)
                    .frame(width: cell.width + 5, height: cell.height + 5)
                    .position(x: cell.midX, y: cell.midY)
            }
            if let shown {
                let cell = metrics.cell(row: shown.row, column: shown.column)
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(Color.primary)
                    .frame(width: cell.width + 3, height: cell.height + 3)
                    .position(x: cell.midX, y: cell.midY)
            }

            DataScrubSurface(
                track: { location in
                    let found = location.flatMap { sheet(at: $0, rows: rows, metrics: metrics)?.id }
                    DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                    finger = found
                },
                tap: open.map { open -> (CGPoint) -> Void in
                    { location in
                        guard let sheet = sheet(at: location, rows: rows, metrics: metrics) else { return }
                        Settings.shared.hapticFeedback()
                        open(sheet.firstSurah, sheet.firstAyah)
                    }
                }
            )

            if let shown {
                let cell = metrics.cell(row: shown.row, column: shown.column)
                DataCalloutPlacement(x: cell.midX, top: cell.minY - 2, ceiling: 0) {
                    DataCalloutView(callout: callout(rows[shown.row][shown.column]))
                        .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
                }
                .allowsHitTesting(false)
            }
        }
    }

    private func locate(_ page: Int, in rows: [[MushafAtlas.Sheet]]) -> (row: Int, column: Int)? {
        for (row, sheets) in rows.enumerated() {
            if let column = sheets.firstIndex(where: { $0.id == page }) { return (row, column) }
        }
        return nil
    }

    private func sheet(at point: CGPoint, rows: [[MushafAtlas.Sheet]], metrics: PageMosaicMetrics) -> MushafAtlas.Sheet? {
        let spot = metrics.spot(point)
        guard rows.indices.contains(spot.row), rows[spot.row].indices.contains(spot.column) else { return nil }
        return rows[spot.row][spot.column]
    }

    private func callout(_ sheet: MushafAtlas.Sheet) -> DataCallout {
        var lines = sheet.parts.map { part in
            DataCallout.Line(value: String(localized: "Surah \(part.surah), \(atlas.span(part.surah)?.name ?? "")"),
                             color: part.makki ? accent : madaniInk)
        }
        lines.append(DataCallout.Line(value: String(localized: "Juz \(sheet.juz)")))
        return DataCallout(String(localized: "Page \(sheet.id)"), lines: lines)
    }

    private func spokenValue(_ rows: [[MushafAtlas.Sheet]]) -> String {
        String(localized: "\(atlas.sheets.count) pages") + ", " + String(localized: "Juz \(rows.count)")
    }
}

/// A prostration: a white dot ringed in grey, as on the wheel.
private var prostrationDot: some View {
    Circle()
        .fill(Color.white)
        .overlay(Circle().strokeBorder(Color.black.opacity(0.35), lineWidth: 1))
}

/// The mosaic's ink, drawn once: some 650 squares are worth not repainting while a finger moves.
private struct MushafPagesInk: View, Equatable {
    let rows: [[MushafAtlas.Sheet]]
    let accent: Color
    let metrics: PageMosaicMetrics

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.accent == rhs.accent && lhs.metrics == rhs.metrics && lhs.rows.count == rhs.rows.count
    }

    var body: some View {
        Canvas { context, _ in
            // Four inks, each one path: Makki and Madani, each a step paler for every other surah.
            var makki = Path(), makkiPale = Path(), madani = Path(), madaniPale = Path()
            var dots = Path(), rings = Path()
            for (row, sheets) in rows.enumerated() {
                for (column, sheet) in sheets.enumerated() {
                    let rect = metrics.cell(row: row, column: column)
                    let total = CGFloat(max(sheet.parts.reduce(0) { $0 + $1.words }, 1))
                    var y = rect.minY
                    for part in sheet.parts {
                        let band = rect.height * CGFloat(part.words) / total
                        let piece = sheet.parts.count == 1
                            ? Path(roundedRect: rect, cornerRadius: 1.5)
                            : Path(CGRect(x: rect.minX, y: y, width: rect.width, height: max(band - 0.5, 0.5)))
                        switch (part.makki, part.slot.isMultiple(of: 2)) {
                        case (true, true): makki.addPath(piece)
                        case (true, false): makkiPale.addPath(piece)
                        case (false, true): madani.addPath(piece)
                        case (false, false): madaniPale.addPath(piece)
                        }
                        y += band
                    }
                    if sheet.sajdah {
                        let dot = CGRect(x: rect.midX - 2.5, y: rect.midY - 2.5, width: 5, height: 5)
                        dots.addEllipse(in: dot)
                        rings.addEllipse(in: dot.insetBy(dx: 0.25, dy: 0.25))
                    }
                }
            }
            context.fill(makki, with: .color(accent))
            context.fill(makkiPale, with: .color(accent.opacity(0.6)))
            context.fill(madani, with: .color(madaniInk))
            context.fill(madaniPale, with: .color(madaniInk.opacity(0.6)))
            context.fill(dots, with: .color(.white))
            context.stroke(rings, with: .color(.black.opacity(0.35)), lineWidth: 0.75)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Where the middle falls

/// The mushaf's middle counted four ways: each bar the whole mushaf with its first half in the accent,
/// cut where the half falls by pages, by words, by ayahs and by surahs, with a tick at the middle page.
/// A tap on a bar opens the ayah at its cut.
struct MushafMiddles: View {
    struct Half: Identifiable {
        let id: Int
        let name: String
        /// Where the cut falls on the line, in pages.
        let at: Double
        let mark: String
        let surah: Int
        let ayah: Int?
    }

    let atlas: MushafAtlas
    let accent: Color
    var open: ((Int, Int?) -> Void)? = nil

    static func halves(_ atlas: MushafAtlas) -> [Half] {
        var halves: [Half] = []
        let total = atlas.total
        if let place = atlas.place(at: total / 2 - 0.01) {
            halves.append(Half(id: 0, name: String(localized: "Pages"), at: total / 2,
                               mark: String(localized: "Page \(Int((total / 2).rounded()))"), surah: place.surah, ayah: place.ayah))
        }
        if let place = atlas.middleWord {
            halves.append(Half(id: 1, name: String(localized: "Words"), at: place.at,
                               mark: "\(place.surah):\(place.ayah)", surah: place.surah, ayah: place.ayah))
        }
        if let place = atlas.middleAyah {
            halves.append(Half(id: 2, name: String(localized: "Ayahs"), at: place.at,
                               mark: "\(place.surah):\(place.ayah)", surah: place.surah, ayah: place.ayah))
        }
        let half = atlas.surahs.count / 2
        if atlas.surahs.indices.contains(half), half > 0 {
            let next = atlas.surahs[half]
            halves.append(Half(id: 3, name: String(localized: "Surahs"), at: next.start,
                               mark: "\(atlas.surahs[half - 1].id) | \(next.id)", surah: next.id, ayah: nil))
        }
        return halves
    }

    var body: some View {
        let halves = Self.halves(atlas)
        VStack(alignment: .leading, spacing: 12) {
            ForEach(halves) { half in
                if let open {
                    Button {
                        Settings.shared.hapticFeedback()
                        open(half.surah, half.ayah)
                    } label: {
                        row(half).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(String(localized: "Opens the ayah"))
                } else {
                    row(half)
                }
            }
            InkLegend {
                InkKey(title: String(localized: "First half")) { Capsule().fill(accent).frame(width: 14, height: 6) }
                InkKey(title: String(localized: "Second half")) { Capsule().fill(Color.primary.opacity(0.18)).frame(width: 14, height: 6) }
                InkKey(title: String(localized: "Middle page")) { Rectangle().fill(Color.primary.opacity(0.6)).frame(width: 1.5, height: 12) }
            }
        }
    }

    private func row(_ half: Half) -> some View {
        let share = CGFloat(half.at / max(atlas.total, 1))
        return VStack(spacing: 3) {
            HStack {
                Text(half.name)
                    .font(.caption.weight(.semibold))
                Spacer(minLength: 0)
            }
            .frame(height: 16)
            .overlay {
                // The cut's place, over the cut.
                GeometryReader { geometry in
                    let width = geometry.size.width
                    Text(verbatim: half.mark)
                        .font(.caption.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(accent)
                        .fixedSize()
                        .position(x: min(max(share * width, 40), width - 28), y: geometry.size.height / 2)
                }
            }
            Canvas { context, size in
                let cut = share * size.width
                let barTop: CGFloat = 3, barHeight = size.height - 6
                let first = CGRect(x: 0, y: barTop, width: max(cut - 1.5, 1), height: barHeight)
                let second = CGRect(x: cut + 1.5, y: barTop, width: max(size.width - cut - 1.5, 1), height: barHeight)
                context.fill(Path(roundedRect: first, cornerRadius: 4), with: .color(accent))
                context.fill(Path(roundedRect: second, cornerRadius: 4), with: .color(Color.primary.opacity(0.18)))
                var tick = Path()
                tick.addRect(CGRect(x: size.width / 2 - 0.75, y: 0, width: 1.5, height: size.height))
                context.fill(tick, with: .color(Color.primary.opacity(0.6)))
            }
            .frame(height: 18)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(half.name)
        .accessibilityValue(half.mark)
    }
}

// MARK: - As they came down

/// The surahs on a sunflower's spiral in the order of revelation: the first at the heart, each later one
/// a golden angle round and a little further out, Makki in the accent and Madani in grey, each dot as
/// big as its surah's pages. A dashed ring marks the Hijrah between them. A finger reads out the dot
/// under it; a tap opens the surah.
struct RevelationSpiral: View {
    struct Seed {
        let surah: QuranNumbers.SurahLine
        let point: CGPoint
        let radius: CGFloat
    }

    let surahs: [QuranNumbers.SurahLine]
    let accent: Color
    var open: ((Int, Int?) -> Void)? = nil

    @State private var finger: Int?

    private var ordered: [QuranNumbers.SurahLine] {
        surahs.filter { $0.revealed != nil }.sorted { ($0.revealed ?? 0) < ($1.revealed ?? 0) }
    }

    /// The Makki surahs before the first Madani one, where every Makki surah comes first.
    private var makkiRun: Int? {
        let ordered = ordered
        let makki = ordered.filter(\.makki).count
        return ordered.prefix(makki).allSatisfy(\.makki) && makki > 0 && makki < ordered.count ? makki : nil
    }

    /// The spiral's step: the n-th seed stands `step * √(n + ½)` from the heart.
    private func step(in size: CGSize, count: Int) -> CGFloat {
        min(size.width, size.height) / 2 * 0.92 / CGFloat((Double(count) + 0.5).squareRoot())
    }

    private func seeds(in size: CGSize) -> [Seed] {
        let ordered = ordered
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let step = step(in: size, count: ordered.count)
        let biggest = max(ordered.map(\.pages).max() ?? 1, 1)
        let golden = Double.pi * (3 - 5.0.squareRoot())
        return ordered.enumerated().map { index, surah in
            let reach = step * CGFloat((Double(index) + 0.5).squareRoot())
            let angle = Double(index) * golden - .pi / 2
            return Seed(surah: surah,
                        point: CGPoint(x: center.x + reach * CGFloat(cos(angle)), y: center.y + reach * CGFloat(sin(angle))),
                        radius: step * CGFloat(0.42 + 0.4 * (surah.pages / biggest).squareRoot()))
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { geometry in
                spiral(in: geometry.size)
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 400)
            .frame(maxWidth: .infinity)

            InkLegend {
                InkKey(title: String(localized: "Makki")) { Circle().fill(accent).frame(width: 8, height: 8) }
                InkKey(title: String(localized: "Madani")) { Circle().fill(madaniInk).frame(width: 8, height: 8) }
                if makkiRun != nil {
                    InkKey(title: String(localized: "Hijrah")) {
                        Circle().strokeBorder(Color.primary.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
                            .frame(width: 10, height: 10)
                    }
                }
                InkKey(title: String(localized: "First and last")) {
                    Circle().strokeBorder(Color.primary, lineWidth: 1.5).frame(width: 10, height: 10)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "The surahs as they came down"))
        .accessibilityValue(spokenValue)
    }

    private func spiral(in size: CGSize) -> some View {
        let seeds = seeds(in: size)
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let step = step(in: size, count: seeds.count)
        let hijrah = makkiRun.map { step * CGFloat(Double($0).squareRoot()) }
        let shown = seeds.first { $0.surah.id == finger }
        return ZStack(alignment: .topLeading) {
            Canvas { context, _ in
                if let hijrah {
                    let ring = Path(ellipseIn: CGRect(x: center.x - hijrah, y: center.y - hijrah, width: hijrah * 2, height: hijrah * 2))
                    context.stroke(ring, with: .color(Color.primary.opacity(0.55)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
                for seed in seeds {
                    let disc = CGRect(x: seed.point.x - seed.radius, y: seed.point.y - seed.radius,
                                      width: seed.radius * 2, height: seed.radius * 2)
                    // A thin cut round each seed, so seeds that touch stay apart.
                    var cut = context
                    cut.blendMode = .destinationOut
                    cut.fill(Path(ellipseIn: disc.insetBy(dx: -1.2, dy: -1.2)), with: .color(.black))
                    context.fill(Path(ellipseIn: disc), with: .color(seed.surah.makki ? accent : madaniInk))
                }
                for seed in [seeds.first, seeds.last].compactMap({ $0 }) {
                    let ring = CGRect(x: seed.point.x - seed.radius - 3, y: seed.point.y - seed.radius - 3,
                                      width: seed.radius * 2 + 6, height: seed.radius * 2 + 6)
                    context.stroke(Path(ellipseIn: ring), with: .color(.primary), lineWidth: 1.5)
                }
            }

            if let shown {
                Circle()
                    .strokeBorder(Color.primary, lineWidth: 2)
                    .frame(width: shown.radius * 2 + 8, height: shown.radius * 2 + 8)
                    .position(shown.point)
            }

            DataScrubSurface(
                track: { location in
                    let found = location.flatMap { nearest(to: $0, in: seeds)?.surah.id }
                    DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                    finger = found
                },
                tap: open.map { open -> (CGPoint) -> Void in
                    { location in
                        guard let seed = nearest(to: location, in: seeds) else { return }
                        Settings.shared.hapticFeedback()
                        open(seed.surah.id, nil)
                    }
                }
            )

            if let shown {
                DataCalloutPlacement(x: shown.point.x, top: shown.point.y - shown.radius - 4, ceiling: 0) {
                    DataCalloutView(callout: callout(shown.surah))
                        .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
                }
                .allowsHitTesting(false)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func nearest(to point: CGPoint, in seeds: [Seed]) -> Seed? {
        guard let seed = seeds.min(by: { hypot($0.point.x - point.x, $0.point.y - point.y) < hypot($1.point.x - point.x, $1.point.y - point.y) }),
              hypot(seed.point.x - point.x, seed.point.y - point.y) < max(seed.radius + 14, 22) else { return nil }
        return seed
    }

    private func callout(_ surah: QuranNumbers.SurahLine) -> DataCallout {
        let place = surah.makki ? String(localized: "Makki") : String(localized: "Madani")
        return DataCallout(String(localized: "Surah \(surah.id), \(surah.name)"),
                           value: String(localized: "Revealed \(surah.revealed ?? 0) of 114, \(place)"),
                           color: surah.makki ? accent : madaniInk)
    }

    private var spokenValue: String {
        let ordered = ordered
        return [ordered.first, ordered.last].compactMap { $0 }
            .map { String(localized: "Surah \($0.id), \($0.name)") }
            .joined(separator: " … ")
    }
}

// MARK: - How the surahs open

/// One of the ten kinds of opening as-Suyuti passes on in al-Itqan (from Ibn Abi al-Isba'), with its
/// surahs and an opening that shows it.
struct SurahOpeningKind: Identifiable {
    let id: String
    let surahs: [Int]
    let sample: Ayah?
    let sampleSurah: Int
    let sampleWords: Int

    var name: String {
        switch id {
        case "letters": return String(localized: "Broken letters")
        case "statement": return String(localized: "A statement")
        case "oath": return String(localized: "An oath")
        case "praise": return String(localized: "Praise of Allah")
        case "call": return String(localized: "A call")
        case "condition": return String(localized: "A condition")
        case "command": return String(localized: "A command")
        case "question": return String(localized: "A question")
        case "invocation": return String(localized: "An invocation")
        default: return String(localized: "A reason")
        }
    }

    /// The count, checked against the text: all 114 surahs, each once. Al-Fatihah's sample is its second
    /// ayah, as its first is the basmalah.
    private static let table: [(id: String, surahs: [Int], surah: Int, ayah: Int, words: Int)] = [
        ("letters", [2, 3, 7, 10, 11, 12, 13, 14, 15, 19, 20, 26, 27, 28, 29, 30, 31, 32, 36, 38, 40, 41, 42, 43, 44, 45, 46, 50, 68], 2, 1, 1),
        ("statement", [8, 9, 16, 21, 23, 24, 39, 47, 48, 54, 55, 58, 69, 70, 71, 75, 80, 90, 97, 98, 101, 102, 108], 23, 1, 2),
        ("oath", [37, 51, 52, 53, 77, 79, 85, 86, 89, 91, 92, 93, 95, 100, 103], 103, 1, 1),
        ("praise", [1, 6, 17, 18, 25, 34, 35, 57, 59, 61, 62, 64, 67, 87], 1, 2, 2),
        ("call", [4, 5, 22, 33, 49, 60, 65, 66, 73, 74], 4, 1, 2),
        ("condition", [56, 63, 81, 82, 84, 99, 110], 110, 1, 2),
        ("command", [72, 96, 109, 112, 113, 114], 112, 1, 1),
        ("question", [76, 78, 88, 94, 105, 107], 78, 1, 2),
        ("invocation", [83, 104, 111], 83, 1, 2),
        ("reason", [106], 106, 1, 2),
    ]

    static func make(_ quran: [Surah]) -> [SurahOpeningKind] {
        table.map { row in
            let sample = quran.first { $0.id == row.surah }?.ayahs.first { $0.id == row.ayah }
            return SurahOpeningKind(id: row.id, surahs: row.surahs, sample: sample, sampleSurah: row.surah, sampleWords: row.words)
        }
    }
}

/// The ten kinds of opening as bars, each with words that show it, over the 114 surahs as numbered
/// tiles. A tap on a kind lights its surahs; a finger over the tiles reads each one out and lights its
/// kind while it rests there; a tap on a tile opens the surah.
struct SurahOpenings: View {
    let kinds: [SurahOpeningKind]
    let atlas: MushafAtlas
    let accent: Color
    var open: ((Int, Int?) -> Void)? = nil

    @Environment(\.appearance) private var appearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var chosen: String?
    @State private var finger: Int?

    private var columns: Int { dynamicTypeSize.isAccessibilitySize ? 6 : 12 }
    private var tileHeight: CGFloat { dynamicTypeSize.isAccessibilitySize ? 40 : 26 }
    private let gap: CGFloat = 4

    private func kind(of surah: Int) -> SurahOpeningKind? {
        kinds.first { $0.surahs.contains(surah) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(spacing: 2) {
                ForEach(kinds) { kind in
                    kindRow(kind)
                }
            }
            tiles
        }
    }

    private func kindRow(_ kind: SurahOpeningKind) -> some View {
        let most = Double(kinds.map(\.surahs.count).max() ?? 1)
        let isChosen = chosen == kind.id
        let faded = chosen != nil && !isChosen
        return Button {
            Settings.shared.hapticFeedback()
            withAnimation(.easeInOut(duration: 0.2)) { chosen = isChosen ? nil : kind.id }
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(kind.name)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.primary)
                        Spacer(minLength: 6)
                        Text(verbatim: "\(kind.surahs.count)")
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(accent)
                    }
                    GeometryReader { geometry in
                        Capsule()
                            .fill(accent.opacity(faded ? 0.3 : 0.9))
                            .frame(width: max(geometry.size.width * CGFloat(Double(kind.surahs.count) / most), 5), height: 6)
                    }
                    .frame(height: 6)
                }
                Text(verbatim: sampleText(kind))
                    .font(appearance.quranArabicFont(size: 19, relativeTo: .body))
                    .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                    .foregroundStyle(faded ? Color.secondary : Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(width: dynamicTypeSize.isAccessibilitySize ? 140 : 108, alignment: .trailing)
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 8)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isChosen ? accent.opacity(0.14) : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(kind.name)
        .accessibilityValue(String(localized: "\(kind.surahs.count) surahs"))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    /// The first words of the sample ayah, as the reader writes them, with no pause mark.
    private func sampleText(_ kind: SurahOpeningKind) -> String {
        guard let sample = kind.sample else { return "" }
        let text = textWithoutPauseMarks(sample.displayArabicText(surahId: kind.sampleSurah, clean: appearance.cleanArabicText, qiraahOverride: ""))
        return text.split(separator: " ").prefix(kind.sampleWords).joined(separator: " ")
    }

    private var tiles: some View {
        let columns = columns
        let rows = (atlas.surahs.count + columns - 1) / columns
        let height = CGFloat(rows) * (tileHeight + gap) - gap
        // The finger's kind while it rests on a tile, else the kind tapped.
        let litKind = finger.flatMap { kind(of: $0)?.id } ?? chosen
        let lit = Set(kinds.first { $0.id == litKind }?.surahs ?? [])
        return GeometryReader { geometry in
            let width = (geometry.size.width - CGFloat(columns - 1) * gap) / CGFloat(columns)
            let rect: (Int) -> CGRect = { index in
                CGRect(x: CGFloat(index % columns) * (width + gap), y: CGFloat(index / columns) * (tileHeight + gap),
                       width: width, height: tileHeight)
            }
            let index: (CGPoint) -> Int? = { point in
                let column = Int(point.x / (width + gap)), row = Int(point.y / (tileHeight + gap))
                let found = row * columns + column
                return column < columns && found >= 0 && found < atlas.surahs.count ? found : nil
            }
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in
                    for (slot, span) in atlas.surahs.enumerated() {
                        let tile = rect(slot)
                        let isLit = lit.contains(span.id)
                        let shape = Path(roundedRect: tile, cornerRadius: 6)
                        context.fill(shape, with: .color(isLit ? accent.opacity(0.3) : Color.primary.opacity(0.05)))
                        if isLit { context.stroke(shape, with: .color(accent), lineWidth: 1) }
                        if finger == span.id {
                            context.stroke(Path(roundedRect: tile.insetBy(dx: -1, dy: -1), cornerRadius: 7), with: .color(.primary), lineWidth: 2)
                        }
                        var number = context.resolve(
                            Text(verbatim: "\(span.id)")
                                .font(.caption2.weight(isLit ? .bold : .regular))
                                .monospacedDigit()
                        )
                        number.shading = .color(isLit ? Color.primary : Color.secondary)
                        context.draw(number, at: CGPoint(x: tile.midX, y: tile.midY))
                    }
                }

                DataScrubSurface(
                    track: { location in
                        let found = location.flatMap { index($0) }.map { atlas.surahs[$0].id }
                        DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                        finger = found
                    },
                    tap: open.map { open -> (CGPoint) -> Void in
                        { location in
                            guard let slot = index(location) else { return }
                            Settings.shared.hapticFeedback()
                            open(atlas.surahs[slot].id, nil)
                        }
                    }
                )

                if let finger, let slot = atlas.surahs.firstIndex(where: { $0.id == finger }) {
                    let tile = rect(slot)
                    DataCalloutPlacement(x: tile.midX, top: tile.minY, ceiling: 0) {
                        DataCalloutView(callout: DataCallout(
                            String(localized: "Surah \(finger), \(atlas.surahs[slot].name)"),
                            value: kind(of: finger)?.name ?? ""))
                            .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
                    }
                    .allowsHitTesting(false)
                }
            }
        }
        .frame(height: max(height, 1))
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "The 114 surahs"))
        .accessibilityValue(litKind.flatMap { id in kinds.first { $0.id == id } }
            .map { kind in "\(kind.name): \(kind.surahs.map { "\($0)" }.joined(separator: ", "))" } ?? "")
    }
}

// MARK: - The basmalah

/// The basmalah over a field of 114 eight-pointed stars, one for each surah: filled where it heads the
/// surah, hollow for at-Tawbah, which opens without it, and doubled for an-Naml, which holds it again in
/// Sulayman's letter. A finger reads out the star under it; a tap opens the surah.
struct BasmalahStars: View {
    let atlas: MushafAtlas
    let basmalah: Ayah?
    let accent: Color
    var open: ((Int, Int?) -> Void)? = nil

    @Environment(\.appearance) private var appearance
    @State private var finger: Int?
    private let columns = 19

    /// At-Tawbah opens without it; an-Naml holds it a second time, at 27:30.
    static let without = 9
    static let twice = (surah: 27, ayah: 30)

    var body: some View {
        let rows = (atlas.surahs.count + columns - 1) / columns
        VStack(spacing: 12) {
            if let basmalah {
                Text(verbatim: textWithoutPauseMarks(basmalah.displayArabicText(surahId: 1, clean: appearance.cleanArabicText, qiraahOverride: "")))
                    .font(appearance.quranArabicFont(size: 26, relativeTo: .title2))
                    .arabicFontDesign(custom: appearance.quranUsesCustomArabicFace)
                    .foregroundStyle(accent)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
            }
            GeometryReader { geometry in
                field(in: geometry.size)
            }
            .aspectRatio(CGFloat(columns) / CGFloat(max(rows, 1)), contentMode: .fit)
            .frame(maxWidth: 460)
            .frame(maxWidth: .infinity)

            InkLegend {
                InkKey(title: String(localized: "At its head")) { star(filled: true).frame(width: 11, height: 11) }
                InkKey(title: String(localized: "Opens without it")) { star(filled: false).frame(width: 11, height: 11) }
                InkKey(title: String(localized: "Written twice")) {
                    Canvas { context, size in
                        Self.pair(in: context, center: CGPoint(x: size.width / 2, y: size.height / 2),
                                  radius: min(size.width, size.height) / 2 / 1.14, color: accent)
                    }
                    .frame(width: 14, height: 14)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "The basmalah, written 114 times"))
        .accessibilityValue(spoken(Self.without) + "; " + spoken(Self.twice.surah))
    }

    private func star(filled: Bool) -> some View {
        Canvas { context, size in
            let path = Self.star(center: CGPoint(x: size.width / 2, y: size.height / 2), radius: min(size.width, size.height) / 2)
            if filled { context.fill(path, with: .color(accent)) } else { context.stroke(path, with: .color(accent), lineWidth: 1) }
        }
    }

    /// An eight-pointed star, two squares turned an eighth of a turn apart: 16 points, the outer ones on
    /// `radius` and the inner where the squares' sides cross.
    static func star(center: CGPoint, radius: CGFloat) -> Path {
        var path = Path()
        let inner = radius * 0.7654
        for corner in 0..<16 {
            let reach = corner.isMultiple(of: 2) ? radius : inner
            let angle = Double(corner) * .pi / 8 - .pi / 2
            let point = CGPoint(x: center.x + reach * CGFloat(cos(angle)), y: center.y + reach * CGFloat(sin(angle)))
            if corner == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }

    /// An-Naml's mark: two equal stars, one over the other, for the basmalah at its head and again at
    /// 27:30. A thin cut round the front star keeps the two apart; the pair stays inside 1.14 `radius`.
    static func pair(in context: GraphicsContext, center: CGPoint, radius: CGFloat, color: Color) {
        let shift = radius * 0.42, each = radius * 0.72
        let back = CGPoint(x: center.x - shift, y: center.y + shift)
        let front = CGPoint(x: center.x + shift, y: center.y - shift)
        context.fill(star(center: back, radius: each), with: .color(color))
        var cut = context
        cut.blendMode = .destinationOut
        cut.fill(star(center: front, radius: each * 1.22), with: .color(.black))
        context.fill(star(center: front, radius: each), with: .color(color))
    }

    private func field(in size: CGSize) -> some View {
        let cell = size.width / CGFloat(columns)
        let center: (Int) -> CGPoint = { slot in
            CGPoint(x: (CGFloat(slot % columns) + 0.5) * cell, y: (CGFloat(slot / columns) + 0.5) * cell)
        }
        let slotAt: (CGPoint) -> Int? = { point in
            let column = Int(point.x / cell), row = Int(point.y / cell)
            let slot = row * columns + column
            return column < columns && slot >= 0 && slot < atlas.surahs.count ? slot : nil
        }
        return ZStack(alignment: .topLeading) {
            Canvas { context, _ in
                let radius = cell * 0.4
                for (slot, span) in atlas.surahs.enumerated() {
                    let point = center(slot)
                    if span.id == Self.without {
                        context.stroke(Self.star(center: point, radius: radius * 0.92), with: .color(Color.secondary), lineWidth: 1)
                    } else if span.id == Self.twice.surah {
                        Self.pair(in: context, center: point, radius: radius, color: accent.opacity(span.id == finger ? 1 : 0.85))
                    } else {
                        context.fill(Self.star(center: point, radius: radius), with: .color(accent.opacity(span.id == finger ? 1 : 0.85)))
                    }
                    if span.id == finger {
                        context.stroke(Path(ellipseIn: CGRect(x: point.x - radius - 3, y: point.y - radius - 3,
                                                              width: radius * 2 + 6, height: radius * 2 + 6)),
                                       with: .color(.primary), lineWidth: 1.5)
                    }
                }
            }

            DataScrubSurface(
                track: { location in
                    let found = location.flatMap { slotAt($0) }.map { atlas.surahs[$0].id }
                    DataScrubFeedback.step(from: finger.map { AnyHashable($0) }, to: found.map { AnyHashable($0) })
                    finger = found
                },
                tap: open.map { open -> (CGPoint) -> Void in
                    { location in
                        guard let slot = slotAt(location) else { return }
                        let id = atlas.surahs[slot].id
                        Settings.shared.hapticFeedback()
                        open(id, id == Self.twice.surah ? Self.twice.ayah : nil)
                    }
                }
            )

            if let finger, let slot = atlas.surahs.firstIndex(where: { $0.id == finger }) {
                let point = center(slot)
                DataCalloutPlacement(x: point.x, top: point.y - cell / 2, ceiling: 0) {
                    DataCalloutView(callout: DataCallout(String(localized: "Surah \(finger), \(atlas.surahs[slot].name)"),
                                                         value: spoken(finger)))
                        .environment(\.layoutDirection, AppLanguage.isRightToLeft ? .rightToLeft : .leftToRight)
                }
                .allowsHitTesting(false)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func spoken(_ surah: Int) -> String {
        switch surah {
        case Self.without: return String(localized: "Opens without it")
        case Self.twice.surah: return String(localized: "At its head, and again at \(Self.twice.surah):\(Self.twice.ayah)")
        case 1: return String(localized: "Its first ayah")
        default: return String(localized: "At its head")
        }
    }
}

#endif
