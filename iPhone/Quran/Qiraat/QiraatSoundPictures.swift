#if os(iOS)
import SwiftUI

// The sounds and the counts of Qiraat Stats, drawn: a meadow whose blades lean as often as each
// riwayah tilts its vowels, the long vowel held for its counts, the three ways between two surahs, each
// print's colour code as a window, the counts of the ayahs drifting apart through the mushaf, the surahs
// every text counts alike, and the twenty texts as pillars of one length.

// MARK: - The meadow

/// A tuft of grass for each riwayah, a blade for every hundred words. The blades that lean are the words
/// whose vowel it tilts: far over for the full tilt (imalah), a little for the slight one (taqlil).
struct QiraatMeadow: View {
    let leans: [QiraatLean]
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    fileprivate static let columns = 5
    fileprivate static let blades = 20
    fileprivate static let row: CGFloat = 78

    fileprivate static func slot(_ index: Int, _ width: CGFloat) -> CGRect {
        let wide = width / CGFloat(columns)
        let x = CGFloat(index % columns) * wide
        return CGRect(x: AppLanguage.isRightToLeft ? width - x - wide : x, y: CGFloat(index / columns) * row, width: wide, height: row)
    }

    /// How many blades a count bends: at least one where there is a word at all.
    static func bent(_ words: Int) -> Int { words == 0 ? 0 : max(Int((Double(words) / 100).rounded()), 1) }

    var body: some View {
        ScrubPicture(
            ink: { size in QiraatMeadowInk(leans: leans.map { [$0.voice.index, $0.full, $0.slight] }, width: size.width).equatable() },
            find: { point, size -> Int? in leans.indices.first { Self.slot($0, size.width).contains(CGPoint(x: min(max(point.x, 0), size.width - 1), y: max(point.y, 0))) } },
            mark: { spot, size in
                if let spot {
                    let slot = Self.slot(spot, size.width)
                    RoundedRectangle(cornerRadius: 9).strokeBorder(Color.primary.opacity(0.6), lineWidth: 1.2)
                        .frame(width: slot.width - 2, height: slot.height - 4).position(x: slot.midX, y: slot.midY)
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in
                let slot = Self.slot(spot, size.width)
                return CGPoint(x: slot.midX, y: slot.minY)
            },
            callout: { spot in
                let lean = leans[spot]
                var lines: [DataCallout.Line] = []
                if lean.full > 0 { lines.append(DataCallout.Line(label: String(localized: "Full tilt"), value: lean.full.formatted(), color: lean.voice.color)) }
                if lean.slight > 0 { lines.append(DataCallout.Line(label: String(localized: "Slight tilt"), value: lean.slight.formatted(), color: lean.voice.color.opacity(0.55))) }
                return DataCallout(lean.voice.fullName, lines: lines)
            },
            tap: open.map { open in { open(.narrator(leans[$0].voice.tag)) } }
        )
        .frame(height: CGFloat((leans.count + Self.columns - 1) / Self.columns) * Self.row)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(leans.map { "\($0.voice.fullName): \($0.full + $0.slight)" }.joined(separator: ", "))
    }
}

private struct QiraatMeadowInk: View, Equatable {
    /// The riwayah, its full tilts and its slight ones.
    let leans: [[Int]]
    let width: CGFloat

    var body: some View {
        Canvas { context, _ in
            for (index, lean) in leans.enumerated() {
                let slot = QiraatMeadow.slot(index, width)
                let voice = QiraatRoster.voices[lean[0]]
                let ground = slot.maxY - 22
                let full = QiraatMeadow.bent(lean[1]), slight = QiraatMeadow.bent(lean[2])
                // The tuft leans one way: the blades furthest over on that side, the upright ones behind.
                for blade in (0..<QiraatMeadow.blades).reversed() {
                    let lean: (degrees: Double, strength: Double) = blade < full ? (58, 1) : blade < full + slight ? (27, 0.72) : (0, 0.3)
                    let spread = CGFloat(blade) / CGFloat(QiraatMeadow.blades - 1) * 2 - 1
                    let wave = CGFloat((blade * 7) % 5) / 4
                    let foot = CGPoint(x: slot.midX + spread * slot.width * 0.24 + 4, y: ground)
                    let tall = 34 + wave * 11
                    let turn = -(lean.degrees + Double(wave) * 5 - 2.5) * .pi / 180
                    let tip = CGPoint(x: foot.x + tall * CGFloat(sin(turn)) * 0.92, y: foot.y - tall * CGFloat(cos(turn)))
                    let bend = CGPoint(x: foot.x + (tip.x - foot.x) * 0.12, y: foot.y - tall * (lean.degrees > 0 ? 0.66 : 0.5))
                    var shape = Path()
                    shape.move(to: CGPoint(x: foot.x - 1.5, y: foot.y))
                    shape.addQuadCurve(to: tip, control: CGPoint(x: bend.x - 1.3, y: bend.y))
                    shape.addQuadCurve(to: CGPoint(x: foot.x + 1.5, y: foot.y), control: CGPoint(x: bend.x + 1.3, y: bend.y))
                    shape.closeSubpath()
                    context.fill(shape, with: .color(voice.color.opacity(lean.strength)))
                }
                var soil = Path()
                soil.move(to: CGPoint(x: slot.midX - slot.width * 0.34, y: ground))
                soil.addLine(to: CGPoint(x: slot.midX + slot.width * 0.34, y: ground))
                context.stroke(soil, with: .color(.primary.opacity(0.25)), lineWidth: 0.8)
                let name = context.fitted(voice.name, size: 10, weight: .semibold, color: .primary, width: slot.width - 4)
                context.draw(name.text, at: CGPoint(x: slot.midX, y: ground + 10), anchor: .center)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - The long vowel

/// How long each of `tags` holds a madd: a wave for each length, a crest for each count, with those who
/// hold it so. One reader alone has no name under his wave.
struct QiraatMaddWaves: View {
    var kind: QiraatMaddKind = .munfasil
    var tags: [String] = QiraatRoster.voices.map(\.tag)
    /// Every length drawn near these, so their beads are one size; nil is this madd's own.
    var beside: [QiraatMaddLength]? = nil
    let accent: Color

    var body: some View {
        let holds = QiraatMaddLengths.holds(kind, tags)
        VStack(alignment: .leading, spacing: 14) {
            ForEach(holds) { hold in
                VStack(alignment: .leading, spacing: 3) {
                    QiraatMaddBar(length: hold.length, beside: beside ?? holds.map(\.length), accent: accent)
                    if hold.isTheRest || hold.tags.count == QiraatRoster.voices.count {
                        Text(hold.isTheRest ? hold.readers : String(localized: "All ten readers"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else if hold.tags.count < tags.count || tags.count == QiraatRoster.voices.count {
                        QiraatReadersFlow(tags: hold.tags, accent: accent, compact: true, showsBeta: false)
                            .padding(.top, 2)
                    }
                }
                .accessibilityElement(children: .contain)
            }
        }
    }
}

/// One length: its wave, and the count in words.
struct QiraatMaddBar: View {
    let length: QiraatMaddLength
    /// Every length of the same picture. Each bar gives its words the widest one's room, so a bead is one
    /// length in all of them.
    let beside: [QiraatMaddLength]
    let accent: Color

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            QiraatMaddWave(counts: length.longest, sure: length.shortest, accent: accent)
                .frame(height: 30)
            ZStack(alignment: .trailing) {
                ForEach(beside, id: \.self) { Text($0.label).hidden() }
                Text(length.label)
            }
            .font(.footnote.weight(.semibold))
            .monospacedDigit()
            .fixedSize()
        }
    }
}

/// The vowel as a wave: a crest a count, on a track six counts long. The crests past `sure` are the
/// longer of two lengths, drawn open.
private struct QiraatMaddWave: View {
    let counts: Int
    let sure: Int
    let accent: Color

    var body: some View {
        Canvas { context, size in
            let rightToLeft = AppLanguage.isRightToLeft
            let step = size.width / 6, middle = size.height / 2
            var track = Path()
            track.move(to: CGPoint(x: 0, y: middle))
            track.addLine(to: CGPoint(x: size.width, y: middle))
            context.stroke(track, with: .color(.primary.opacity(0.12)), style: StrokeStyle(lineWidth: 1, dash: [2, 4]))
            for count in 0..<counts {
                let from = CGFloat(count) * step
                let shape = Path(ellipseIn: CGRect(x: (rightToLeft ? size.width - from - step : from) + 0.8, y: middle - size.height * 0.42,
                                                   width: step - 1.6, height: size.height * 0.84))
                if count < sure {
                    context.fill(shape, with: .linearGradient(Gradient(colors: [accent, accent.opacity(0.55)]),
                                                              startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0, y: size.height)))
                } else {
                    context.stroke(shape, with: .color(accent.opacity(0.8)), style: StrokeStyle(lineWidth: 1.2, dash: [3, 2.5]))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Between two surahs

/// The three ways from the end of one surah to the start of the next, and who takes each.
struct QiraatSurahBridges: View {
    enum Way: CaseIterable { case basmalah, pause, joined }

    let accent: Color

    /// Who reads each way between two surahs, as the profiles give it: the basmalah for five narrations'
    /// worth of imams, straight on for Hamzah and Khalaf al-Ashir, and all three for the rest.
    static let always: [String] = [
        Settings.Riwayah.qaloon, Settings.Riwayah.buzzi, Settings.Riwayah.qunbul, Settings.Riwayah.hafsTag, Settings.Riwayah.shubah,
        Settings.Riwayah.abuHarith, Settings.Riwayah.duriKisai, Settings.Riwayah.ibnWardan, Settings.Riwayah.ibnJammaz,
    ]
    static let straight: [String] = [Settings.Riwayah.khalaf, Settings.Riwayah.khallad, Settings.Riwayah.ishaq, Settings.Riwayah.idris]
    static let free: [String] = [
        Settings.Riwayah.warsh, Settings.Riwayah.duri, Settings.Riwayah.susi, Settings.Riwayah.hisham, Settings.Riwayah.ibnDhakwan,
        Settings.Riwayah.ruways, Settings.Riwayah.rawh,
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            row([.basmalah], tags: Self.always, title: String(localized: "The basmalah between them"))
            row([.joined], tags: Self.straight, title: String(localized: "Straight on, with no basmalah"))
            row([.basmalah, .pause, .joined], tags: Self.free, title: String(localized: "All three: the basmalah, a pause without a breath, or straight on"))
        }
    }

    private func row(_ ways: [Way], tags: [String], title: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            QiraatBridgeInk(ways: ways, accent: accent)
                .frame(height: 14 + CGFloat(ways.count) * 18)
                .accessibilityHidden(true)
            Text(title)
                .font(.footnote.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            QiraatReadersFlow(tags: tags, accent: accent, compact: true, showsBeta: false)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Two surahs as two medallions, and between them a strand for each way: one with the basmalah's star on
/// it, one broken by a pause, one unbroken.
private struct QiraatBridgeInk: View, Equatable {
    let ways: [QiraatSurahBridges.Way]
    let accent: Color

    var body: some View {
        Canvas { context, size in
            let middle = size.height / 2
            let disc: CGFloat = 13
            let left = disc + 1, right = size.width - disc - 1
            for (index, way) in ways.enumerated() {
                let bow = (CGFloat(index) - CGFloat(ways.count - 1) / 2) * 34
                let center = CGPoint(x: size.width / 2, y: middle + bow / 2)
                var strand = Path()
                strand.move(to: CGPoint(x: left + disc, y: middle))
                strand.addQuadCurve(to: CGPoint(x: right - disc, y: middle), control: CGPoint(x: size.width / 2, y: middle + bow))
                context.stroke(strand, with: .color(accent.opacity(0.75)), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                switch way {
                case .joined:
                    break
                case .pause:
                    // The breath held: a gap in the strand between two bars.
                    context.blendMode = .destinationOut
                    context.fill(Path(CGRect(x: center.x - 7, y: center.y - 6, width: 14, height: 12)), with: .color(.black))
                    context.blendMode = .normal
                    for side in [-1.0, 1.0] as [CGFloat] {
                        context.fill(Path(roundedRect: CGRect(x: center.x + side * 5 - 1.2, y: center.y - 5, width: 2.4, height: 10), cornerRadius: 1.2), with: .color(accent))
                    }
                case .basmalah:
                    context.fill(Self.star(center, 9), with: .color(Color(.secondarySystemGroupedBackground)))
                    context.fill(Self.star(center, 7.5), with: .color(accent))
                }
            }
            for x in [left, right] {
                let circle = CGRect(x: x - disc, y: middle - disc, width: disc * 2, height: disc * 2)
                context.fill(Path(ellipseIn: circle), with: .color(accent.opacity(0.18)))
                context.stroke(Path(ellipseIn: circle.insetBy(dx: 1, dy: 1)), with: .color(accent), lineWidth: 1.4)
                context.stroke(Path(ellipseIn: circle.insetBy(dx: 4.5, dy: 4.5)), with: .color(accent.opacity(0.6)), lineWidth: 0.8)
            }
        }
    }

    private static func star(_ center: CGPoint, _ reach: CGFloat) -> Path {
        var path = Path()
        for point in 0..<16 {
            let at = YouRound.point(center, point.isMultiple(of: 2) ? reach : reach * 0.68, Double(point) * 22.5)
            if point == 0 { path.move(to: at) } else { path.addLine(to: at) }
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - The windows

/// Each print's colour code as a window of coloured glass: a pane for each thing it marks, as large as
/// the words it marks, in the colours the app colours them.
struct QiraatWindows: View {
    let windows: [QiraatWindow]
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    struct Spot: Hashable {
        let window: Int
        let pane: Int
    }

    fileprivate static let columns = 5
    fileprivate static let row: CGFloat = 112

    fileprivate static func slot(_ index: Int, count: Int, _ width: CGFloat) -> CGRect {
        let wide = width / CGFloat(columns)
        // The last row stands in the middle.
        let row = index / columns, inRow = min(count - row * columns, columns)
        let x = CGFloat(index % columns) * wide + CGFloat(columns - inRow) * wide / 2
        return CGRect(x: AppLanguage.isRightToLeft ? width - x - wide : x, y: CGFloat(row) * Self.row, width: wide, height: Self.row)
    }

    fileprivate static func frame(_ slot: CGRect) -> CGRect {
        CGRect(x: slot.minX + 4, y: slot.minY + 2, width: slot.width - 8, height: slot.height - 24)
    }

    /// The panes laid out in the frame, largest first: each takes its share off the longer side.
    fileprivate static func panes(_ window: QiraatWindow, in frame: CGRect) -> [CGRect] {
        var rest = frame
        var left = window.panes.reduce(0.0) { $0 + weight($1) }
        return window.panes.map { pane in
            let share = left > 0 ? CGFloat(weight(pane) / left) : 0
            left -= weight(pane)
            if rest.height >= rest.width {
                let tall = rest.height * share
                defer { rest = CGRect(x: rest.minX, y: rest.minY, width: rest.width, height: rest.height - tall) }
                return CGRect(x: rest.minX, y: rest.maxY - tall, width: rest.width, height: tall)
            }
            let wide = rest.width * share
            defer { rest = CGRect(x: rest.minX + wide, y: rest.minY, width: rest.width - wide, height: rest.height) }
            return CGRect(x: rest.minX, y: rest.minY, width: wide, height: rest.height)
        }
    }

    /// On the root: a rule of a dozen words keeps a pane the eye can find beside one of twenty thousand.
    private static func weight(_ pane: QiraatWindow.Pane) -> Double { Double(pane.words).squareRoot() }

    fileprivate static func arch(_ frame: CGRect) -> Path {
        let spring = frame.minY + frame.width * 0.62
        var path = Path()
        path.move(to: CGPoint(x: frame.minX, y: frame.maxY))
        path.addLine(to: CGPoint(x: frame.minX, y: spring))
        path.addQuadCurve(to: CGPoint(x: frame.midX, y: frame.minY), control: CGPoint(x: frame.minX + frame.width * 0.04, y: frame.minY + frame.width * 0.2))
        path.addQuadCurve(to: CGPoint(x: frame.maxX, y: spring), control: CGPoint(x: frame.maxX - frame.width * 0.04, y: frame.minY + frame.width * 0.2))
        path.addLine(to: CGPoint(x: frame.maxX, y: frame.maxY))
        path.closeSubpath()
        return path
    }

    var body: some View {
        ScrubPicture(
            ink: { size in QiraatWindowsInk(windows: windows, width: size.width).equatable() },
            find: { point, size -> Spot? in
                let at = CGPoint(x: min(max(point.x, 0), size.width - 1), y: max(point.y, 0))
                guard let window = windows.indices.first(where: { Self.slot($0, count: windows.count, size.width).contains(at) }) else { return nil }
                let rects = Self.panes(windows[window], in: Self.frame(Self.slot(window, count: windows.count, size.width)))
                guard !rects.isEmpty else { return nil }
                let pane = rects.firstIndex { $0.contains(at) } ?? 0
                return Spot(window: window, pane: pane)
            },
            mark: { spot, size in
                if let spot {
                    let frame = Self.frame(Self.slot(spot.window, count: windows.count, size.width))
                    ZStack {
                        Self.arch(frame).stroke(Color.primary, lineWidth: 2)
                        Path(Self.panes(windows[spot.window], in: frame)[spot.pane]).stroke(Color.primary, lineWidth: 1.5)
                            .clipShape(QiraatArch(frame: frame))
                    }
                    .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in
                let frame = Self.frame(Self.slot(spot.window, count: windows.count, size.width))
                return CGPoint(x: frame.midX, y: frame.minY)
            },
            callout: { spot in
                let window = windows[spot.window], pane = window.panes[spot.pane]
                return DataCallout(window.voice.fullName, lines: [
                    DataCallout.Line(value: pane.name, color: pane.color),
                    DataCallout.Line(value: String(localized: "\(pane.words.formatted()) words")),
                ])
            },
            tap: open.map { open in { open(.narrator(windows[$0.window].voice.tag)) } }
        )
        .frame(height: CGFloat((windows.count + Self.columns - 1) / Self.columns) * Self.row)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(windows.map { window in
            "\(window.voice.fullName): " + window.panes.prefix(4).map { "\($0.name) \($0.words.formatted())" }.joined(separator: ", ")
        }.joined(separator: "; "))
    }
}

private struct QiraatArch: Shape {
    let frame: CGRect
    func path(in rect: CGRect) -> Path { QiraatWindows.arch(frame) }
}

private struct QiraatWindowsInk: View, Equatable {
    let windows: [QiraatWindow]
    let width: CGFloat

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.width == rhs.width && lhs.windows.map(\.panes) == rhs.windows.map(\.panes) }

    var body: some View {
        Canvas { context, _ in
            for (index, window) in windows.enumerated() {
                let slot = QiraatWindows.slot(index, count: windows.count, width)
                let frame = QiraatWindows.frame(slot)
                let arch = QiraatWindows.arch(frame)
                var glass = context
                glass.clip(to: arch)
                for (pane, rect) in zip(window.panes, QiraatWindows.panes(window, in: frame)) {
                    glass.fill(Path(rect), with: .linearGradient(Gradient(colors: [pane.color.opacity(0.95), pane.color.opacity(0.62)]),
                                                                  startPoint: CGPoint(x: rect.minX, y: rect.minY), endPoint: CGPoint(x: rect.maxX, y: rect.maxY)))
                    // The lead between the panes.
                    glass.stroke(Path(rect), with: .color(Color(.secondarySystemGroupedBackground)), lineWidth: 2)
                }
                context.stroke(arch, with: .color(.primary.opacity(0.45)), lineWidth: 1.4)
                let name = context.fitted(window.voice.name, size: 9.5, weight: .semibold, color: .primary, width: slot.width - 3)
                context.draw(name.text, at: CGPoint(x: slot.midX, y: frame.maxY + 10), anchor: .center)
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - The counts

/// Each text's count of the ayahs against Hafs's, surah by surah: a line falls where it counts fewer and
/// rises where it counts more.
struct QiraatCountDrift: View {
    let lines: [QiraatCountNumbers.Line]
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    fileprivate struct Plot: Equatable {
        let rect: CGRect
        let low: Int
        let high: Int

        init(_ size: CGSize, lines: [QiraatCountNumbers.Line]) {
            let gutter: CGFloat = 30
            low = min(lines.flatMap(\.drift).min() ?? -1, -1)
            high = max(lines.flatMap(\.drift).max() ?? 1, 1)
            rect = CGRect(x: AppLanguage.isRightToLeft ? gutter : 2, y: 8, width: size.width - gutter - 2, height: size.height - 28)
        }

        func x(_ surah: Int) -> CGFloat {
            let along = rect.width * CGFloat(surah) / 113
            return AppLanguage.isRightToLeft ? rect.maxX - along : rect.minX + along
        }
        func y(_ drift: Int) -> CGFloat { rect.minY + rect.height * CGFloat(high - drift) / CGFloat(high - low) }
        func surah(_ x: CGFloat) -> Int {
            let along = AppLanguage.isRightToLeft ? rect.maxX - x : x - rect.minX
            return min(max(Int((along / rect.width * 113).rounded()), 0), 113)
        }
    }

    var body: some View {
        ScrubPicture(
            ink: { size in QiraatCountDriftInk(drifts: lines.map(\.drift), colors: lines.map(\.color), plot: Plot(size, lines: lines)).equatable() },
            find: { point, size -> Int? in Plot(size, lines: lines).surah(point.x) },
            mark: { spot, size in
                if let spot {
                    let plot = Plot(size, lines: lines)
                    ZStack(alignment: .topLeading) {
                        Rectangle().fill(Color.primary.opacity(0.35)).frame(width: 1, height: plot.rect.height)
                            .position(x: plot.x(spot), y: plot.rect.midY)
                        ForEach(lines) { line in
                            Circle().fill(line.color).frame(width: 8, height: 8)
                                .overlay(Circle().stroke(Color(.systemBackground), lineWidth: 1.5))
                                .position(x: plot.x(spot), y: plot.y(line.drift[spot]))
                        }
                    }
                    .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in CGPoint(x: Plot(size, lines: lines).x(spot), y: 0) },
            callout: { spot in
                DataCallout("\(spot + 1). \(QiraatPrintNumbers.surahName(spot + 1))".localizedDigits, lines: lines.map { line in
                    DataCallout.Line(label: line.names, value: line.perSurah[spot].formatted(), color: line.color)
                })
            }
        )
        .frame(height: 220)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(lines.map { "\($0.names): \($0.total.formatted())" }.joined(separator: "; "))
    }
}

private struct QiraatCountDriftInk: View, Equatable {
    let drifts: [[Int]]
    let colors: [Color]
    let plot: QiraatCountDrift.Plot

    var body: some View {
        Canvas { context, size in
            let rightToLeft = AppLanguage.isRightToLeft
            for mark in stride(from: 0, through: plot.low, by: -10) {
                let y = plot.y(mark)
                var line = Path()
                line.move(to: CGPoint(x: plot.rect.minX, y: y))
                line.addLine(to: CGPoint(x: plot.rect.maxX, y: y))
                context.stroke(line, with: .color(.primary.opacity(mark == 0 ? 0.3 : 0.1)), lineWidth: mark == 0 ? 0.8 : 0.5)
                context.inkLabel((mark == 0 ? "0" : "−\(-mark)").localizedDigits, at: CGPoint(x: rightToLeft ? plot.rect.minX - 5 : plot.rect.maxX + 5, y: y),
                                 anchor: rightToLeft ? .trailing : .leading, size: 9)
            }
            for surah in [1, 20, 40, 60, 80, 100] {
                context.inkLabel("\(surah)".localizedDigits, at: CGPoint(x: plot.x(surah - 1), y: size.height - 7),
                                 anchor: surah == 1 ? (rightToLeft ? .trailing : .leading) : .center, size: 9)
            }
            for (index, drift) in drifts.enumerated() {
                var path = Path()
                for (surah, value) in drift.enumerated() {
                    let at = CGPoint(x: plot.x(surah), y: plot.y(value))
                    if surah == 0 {
                        path.move(to: CGPoint(x: plot.x(0), y: plot.y(0)))
                        path.addLine(to: at)
                    } else {
                        path.addLine(to: CGPoint(x: at.x, y: plot.y(drift[surah - 1])))
                        path.addLine(to: at)
                    }
                }
                context.stroke(path, with: .color(colors[index]), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
            }
        }
        .accessibilityHidden(true)
    }
}

/// The 114 surahs as tiles: quiet where every text counts the same ayahs, stronger the further the
/// counts spread.
struct QiraatCountTiles: View {
    let range: [ClosedRange<Int>]
    let accent: Color
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    fileprivate static let columns = 12

    fileprivate static func tile(_ index: Int, _ width: CGFloat) -> CGRect {
        let side = width / CGFloat(columns)
        let x = CGFloat(index % columns) * side
        return CGRect(x: AppLanguage.isRightToLeft ? width - x - side : x, y: CGFloat(index / columns) * side * 0.86, width: side, height: side * 0.86)
    }

    var body: some View {
        ScrubPicture(
            ink: { size in QiraatCountTilesInk(spreads: range.map { $0.upperBound - $0.lowerBound }, accent: accent, width: size.width).equatable() },
            find: { point, size -> Int? in range.indices.first { Self.tile($0, size.width).contains(point) } },
            mark: { spot, size in
                if let spot {
                    let tile = Self.tile(spot, size.width)
                    RoundedRectangle(cornerRadius: 6).strokeBorder(Color.primary, lineWidth: 1.8)
                        .frame(width: tile.width, height: tile.height).position(x: tile.midX, y: tile.midY)
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in
                let tile = Self.tile(spot, size.width)
                return CGPoint(x: tile.midX, y: tile.minY)
            },
            callout: { spot in
                let span = range[spot]
                let text = span.lowerBound == span.upperBound ? String(localized: "\(span.lowerBound) ayahs in every text")
                    : String(localized: "\(span.lowerBound) to \(span.upperBound) ayahs")
                return DataCallout("\(spot + 1). \(QiraatPrintNumbers.surahName(spot + 1))".localizedDigits, value: text)
            },
            // A surah the texts count differently opens the list on it; any other, the list itself.
            tap: open.map { open in { spot in open(.surahCounts(spot + 1)) } }
        )
        .aspectRatio(CGFloat(Self.columns) / (10 * 0.86), contentMode: .fit)
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(String(localized: "\(range.filter { $0.lowerBound == $0.upperBound }.count) surahs counted alike"))
    }
}

private struct QiraatCountTilesInk: View, Equatable {
    let spreads: [Int]
    let accent: Color
    let width: CGFloat

    var body: some View {
        Canvas { context, _ in
            for (index, spread) in spreads.enumerated() {
                let tile = QiraatCountTiles.tile(index, width).insetBy(dx: 1.5, dy: 1.5)
                let shape = Path(roundedRect: tile, cornerRadius: 5)
                let strength = spread == 0 ? 0 : 0.24 + 0.76 * min(Double(spread - 1) / 5, 1)
                context.fill(shape, with: .color(spread == 0 ? Color.primary.opacity(0.06) : accent.opacity(strength)))
                let number = context.resolve(Text("\(index + 1)".localizedDigits).font(.system(size: 9.5, weight: spread == 0 ? .regular : .semibold)).monospacedDigit()
                    .foregroundColor(strength > 0.6 ? .white : spread == 0 ? .secondary : .primary))
                context.draw(number, at: CGPoint(x: tile.midX, y: tile.midY), anchor: .center)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The twenty texts as the pillars of one building, each as tall as its words: the tallest is taller
/// than the shortest by less than the width of a hair.
struct QiraatPillars: View {
    let texts: [(voice: QiraatRoster.Voice, words: Int, ayahs: Int)]
    let accent: Color
    var open: ((QiraatNumbersDoor) -> Void)? = nil

    fileprivate static let head: CGFloat = 46
    fileprivate static let foot: CGFloat = 12

    fileprivate static func x(_ index: Int, _ width: CGFloat) -> CGFloat {
        let step = (width - 16) / 20
        let x = 8 + (CGFloat(index) + 0.5) * step
        return AppLanguage.isRightToLeft ? width - x : x
    }

    var body: some View {
        ScrubPicture(
            ink: { size in QiraatPillarsInk(words: texts.map(\.words), accent: accent, size: size).equatable() },
            find: { point, size -> Int? in texts.indices.min { abs(Self.x($0, size.width) - point.x) < abs(Self.x($1, size.width) - point.x) } },
            mark: { spot, size in
                if let spot {
                    RoundedRectangle(cornerRadius: 4).strokeBorder(Color.primary, lineWidth: 1.6)
                        .frame(width: (size.width - 16) / 20 + 1, height: size.height - Self.head - Self.foot + 4)
                        .position(x: Self.x(spot, size.width), y: (size.height - Self.foot + Self.head) / 2)
                        .allowsHitTesting(false)
                }
            },
            anchor: { spot, size in CGPoint(x: Self.x(spot, size.width), y: Self.head) },
            callout: { spot in
                let text = texts[spot]
                return DataCallout(text.voice.fullName, lines: [
                    DataCallout.Line(value: String(localized: "\(text.words.formatted()) words"), color: text.voice.color),
                    DataCallout.Line(value: String(localized: "\(text.ayahs.formatted()) ayahs")),
                ])
            },
            tap: open.map { open in { open(.narrator(texts[$0].voice.tag)) } }
        )
        .frame(height: 190)
        .accessibilityElement(children: .ignore)
        .accessibilityValue(texts.map { "\($0.voice.fullName): \($0.words.formatted())" }.joined(separator: ", "))
    }
}

private struct QiraatPillarsInk: View, Equatable {
    let words: [Int]
    let accent: Color
    let size: CGSize

    var body: some View {
        Canvas { context, _ in
            let head = QiraatPillars.head, floor = size.height - QiraatPillars.foot
            let most = CGFloat(words.max() ?? 1)
            // The roof, its arch line and the steps.
            var roof = Path()
            roof.move(to: CGPoint(x: 2, y: head - 9))
            roof.addLine(to: CGPoint(x: size.width / 2, y: 2))
            roof.addLine(to: CGPoint(x: size.width - 2, y: head - 9))
            roof.closeSubpath()
            context.fill(roof, with: .color(accent.opacity(0.2)))
            context.stroke(roof, with: .color(accent), lineWidth: 1.2)
            context.fill(Path(roundedRect: CGRect(x: 2, y: head - 8, width: size.width - 4, height: 6), cornerRadius: 1.5), with: .color(accent.opacity(0.55)))
            context.fill(Path(roundedRect: CGRect(x: 2, y: floor + 1, width: size.width - 4, height: 5), cornerRadius: 1.5), with: .color(accent.opacity(0.55)))
            context.fill(Path(roundedRect: CGRect(x: 0, y: floor + 7, width: size.width, height: 5), cornerRadius: 1.5), with: .color(accent.opacity(0.35)))
            let center = CGPoint(x: size.width / 2, y: (head - 9) * 0.68)
            for point in 0..<8 {
                var ray = Path()
                ray.move(to: center)
                ray.addLine(to: YouRound.point(center, 8, Double(point) * 45))
                context.stroke(ray, with: .color(accent), lineWidth: 1.2)
            }

            let step = (size.width - 16) / 20, wide = step * 0.56
            for (index, count) in words.enumerated() {
                let color = QiraatRoster.voices[index].color
                let x = QiraatPillars.x(index, size.width)
                // To scale from nothing: the whole spread among the twenty is a twentieth of a point.
                let tall = (floor - head) * CGFloat(count) / most
                let shaft = CGRect(x: x - wide / 2, y: floor - tall + 5, width: wide, height: tall - 10)
                context.fill(Path(shaft), with: .linearGradient(Gradient(colors: [color.opacity(0.5), color.opacity(0.95), color.opacity(0.5)]),
                                                                 startPoint: CGPoint(x: shaft.minX, y: 0), endPoint: CGPoint(x: shaft.maxX, y: 0)))
                for flute in [0.34, 0.66] as [CGFloat] {
                    var line = Path()
                    line.move(to: CGPoint(x: shaft.minX + wide * flute, y: shaft.minY + 2))
                    line.addLine(to: CGPoint(x: shaft.minX + wide * flute, y: shaft.maxY - 2))
                    context.stroke(line, with: .color(.white.opacity(0.35)), lineWidth: 0.6)
                }
                for y in [shaft.minY - 5, shaft.maxY] {
                    context.fill(Path(roundedRect: CGRect(x: x - wide * 0.72, y: y, width: wide * 1.44, height: 5), cornerRadius: 1.5), with: .color(color))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
#endif
