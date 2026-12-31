#if os(iOS)
import SwiftUI

/// Where a tip or a tutorial card's feature is, drawn as a small phone (Abu, 2026-12-22): the tab it is on lit
/// in the bar, the page as it is laid out, and a ring round the part the card is about. Read off the card's own
/// place ("Settings › Prayer Settings › Traveling Mode"), so a card and its picture cannot disagree, and a new
/// tip gets one by saying where it is. A place that is no screen of the app ("Everywhere") has none.
struct PlacePicture: View {
    /// The part of the page a card is about.
    enum Spot {
        case page, top, date, compass, sky, times, bell, tracker
        case card, rows, search, title, book, ayah, play, words
        case grade, chain, menu, mark, tiles
    }

    private enum Screen { case adhan, quran, reader, hadith, narration, islam, settings, lock, control, watch }

    private let screen: Screen
    private let path: [String]
    private let spot: Spot
    private let symbol: String
    private let tint: Color

    /// 1 is the size it is drawn at; a card that leads with the feature's own picture shows it small.
    private let scale: CGFloat

    @Environment(\.colorScheme) private var scheme

    private static let size = CGSize(width: 236, height: 180)

    init?(place: InterfaceText, spot: Spot? = nil, symbol: String, tint: Color, scale: CGFloat = 1) {
        // Compared without the marks of the transliteration ("Adhān tab"), so the names below stay plain.
        let english = place.english.foldingLatinDiacritics
        let screens: [(String, Screen)] = [
            ("Adhan tab", .adhan), ("Prayer Tracker", .adhan), ("Quran tab", .quran), ("Quran Stats", .quran), ("Quran reader", .reader), ("Quran list reader", .reader),
            ("Tajweed Legend", .reader), ("Tajwid Legend", .reader), ("Riwayah picker", .reader), ("Now Playing bar", .reader), ("Hadith tab", .hadith), ("Hadith reader", .narration), ("A hadith", .narration),
            ("Islam tab", .islam), ("Settings", .settings), ("Quran Settings", .settings), ("Prayer Settings", .settings), ("Prayer Calculation", .settings), ("Notifications", .settings),
            ("Hadith Settings", .settings), ("Islam Settings", .settings), ("⋯ More, or Settings", .settings), ("Home Screen", .lock), ("Lock Screen", .lock), ("Any prayer notification", .lock),
            ("Control Center", .control), ("Apple Watch", .watch),
        ]
        guard let found = screens.first(where: { english.hasPrefix($0.0) }) else { return nil }
        screen = found.1
        self.spot = spot ?? .page
        self.symbol = symbol
        self.tint = tint
        self.scale = scale
        // The reader's own words for the pages on the way, for the rows of a settings page.
        path = place.display.components(separatedBy: " › ").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    var body: some View {
        Canvas { context, size in
            if screen == .watch { watch(context, size) } else { phone(context, size) }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .scaleEffect(scale)
        .frame(width: Self.size.width * scale, height: Self.size.height * scale)
        .environment(\.layoutDirection, .leftToRight)
        .insidePicture()
        .accessibilityHidden(true)
    }

    // MARK: Inks

    private var ground: Color { scheme == .dark ? Color(white: 0.11) : .white }
    private var page: Color { scheme == .dark ? Color(white: 0.05) : Color(white: 0.95) }
    private var ink: Color { .primary.opacity(0.22) }
    private var faint: Color { .primary.opacity(0.12) }

    private func round(_ c: GraphicsContext, _ box: CGRect, _ corner: CGFloat, _ color: Color) {
        c.fill(Path(roundedRect: box, cornerRadius: corner, style: .continuous), with: .color(color))
    }
    private func line(_ c: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ color: Color? = nil, tall: CGFloat = 4) {
        round(c, CGRect(x: x, y: y, width: width, height: tall), tall / 2, color ?? ink)
    }
    private func icon(_ c: GraphicsContext, _ name: String, _ at: CGPoint, _ size: CGFloat = 9, _ color: Color? = nil) {
        c.draw(Text(Image(systemName: name)).font(.system(size: size, weight: .semibold)).foregroundColor(color ?? .secondary), at: at)
    }
    private func ring(_ c: GraphicsContext, _ box: CGRect, _ corner: CGFloat = 9) {
        let edge = Path(roundedRect: box.insetBy(dx: -3, dy: -3), cornerRadius: corner, style: .continuous)
        c.fill(edge, with: .color(tint.opacity(0.14)))
        c.stroke(edge, with: .color(tint.opacity(0.3)), lineWidth: 5)
        c.stroke(edge, with: .color(tint), lineWidth: 2)
    }

    // MARK: The phone

    private func phone(_ context: GraphicsContext, _ size: CGSize) {
        var c = context
        let body = CGRect(origin: .zero, size: size).insetBy(dx: 2, dy: 2)
        let shell = Path(roundedRect: body, cornerRadius: 30, style: .continuous)
        c.fill(shell, with: .color(page))
        c.stroke(shell, with: .color(.primary.opacity(0.28)), lineWidth: 2.5)
        c.clip(to: Path(roundedRect: body.insetBy(dx: 2, dy: 2), cornerRadius: 28, style: .continuous))
        switch screen {
        case .adhan: adhan(c)
        case .quran: quran(c)
        case .reader: reader(c)
        case .hadith: hadith(c)
        case .narration: narration(c)
        case .islam: islam(c)
        case .settings: settings(c)
        case .lock: return lock(c)
        case .control: return control(c)
        case .watch: return
        }
        tabs(c)
    }

    private func tabs(_ c: GraphicsContext) {
        let bar = CGRect(x: 18, y: 146, width: 200, height: 25)
        round(c, bar, 12.5, ground)
        c.stroke(Path(roundedRect: bar, cornerRadius: 12.5), with: .color(.primary.opacity(0.1)), lineWidth: 0.7)
        let icons = [NewerSymbol.named("mecca"), "character.book.closed.ar", "books.vertical", "moon.stars", "gearshape"]
        let on: Int
        switch screen {
        case .adhan: on = 0
        case .quran, .reader: on = 1
        case .hadith, .narration: on = 2
        case .islam: on = 3
        default: on = 4
        }
        for (index, name) in icons.enumerated() {
            let x = bar.minX + 20 + CGFloat(index) * 40
            if index == on { round(c, CGRect(x: x - 18, y: bar.minY + 2.5, width: 36, height: 20), 10, tint.opacity(0.2)) }
            icon(c, name, CGPoint(x: x, y: bar.midY), 10.5, index == on ? tint : .secondary)
        }
    }

    private func field(_ c: GraphicsContext) {
        let box = CGRect(x: 18, y: 124, width: 200, height: 17)
        if spot == .search { ring(c, box, 12) }
        round(c, box, 8.5, ground)
        icon(c, "magnifyingglass", CGPoint(x: 29, y: box.midY), 8)
        line(c, 38, box.midY - 1.5, 46, faint, tall: 3)
    }

    private func adhan(_ c: GraphicsContext) {
        let sky = CGRect(x: 14, y: 12, width: 208, height: 52)
        c.fill(Path(roundedRect: sky, cornerRadius: 14, style: .continuous), with: .linearGradient(
            Gradient(colors: [SkyHeightPalette.color(34), SkyHeightPalette.color(12)]), startPoint: CGPoint(x: 0, y: sky.minY), endPoint: CGPoint(x: 0, y: sky.maxY)))
        var arc = Path()
        arc.move(to: CGPoint(x: 24, y: 58)); arc.addQuadCurve(to: CGPoint(x: 212, y: 58), control: CGPoint(x: 118, y: -14))
        c.stroke(arc, with: .color(.white.opacity(0.7)), style: StrokeStyle(lineWidth: 1.3, dash: [3, 3]))
        c.fill(Path(ellipseIn: CGRect(x: 158, y: 21, width: 15, height: 15)), with: .color(Color(red: 1, green: 0.86, blue: 0.42)))
        line(c, 88, 38, 60, .white.opacity(0.95), tall: 8)
        line(c, 100, 50, 36, .white.opacity(0.7))
        // The city and its date, the compass at the end.
        line(c, 18, 72, 58); line(c, 18, 80, 36, faint, tall: 3)
        c.stroke(Path(ellipseIn: CGRect(x: 203, y: 69, width: 16, height: 16)), with: .color(tint), lineWidth: 1.5)
        icon(c, "location.north.fill", CGPoint(x: 211, y: 77), 7, tint)
        round(c, CGRect(x: 14, y: 90, width: 208, height: 50), 11, ground)
        if spot == .tracker {
            for prayer in 0..<5 {
                let dot = CGRect(x: 32 + CGFloat(prayer) * 38, y: 104, width: 20, height: 20)
                prayer < 3 ? c.fill(Path(ellipseIn: dot), with: .color(tint)) : c.stroke(Path(ellipseIn: dot), with: .color(ink), lineWidth: 1.5)
                if prayer < 3 { icon(c, "checkmark", CGPoint(x: dot.midX, y: dot.midY), 9, .white) }
            }
        } else {
            for (index, name) in ["sunrise.fill", "sun.max.fill", "sun.min.fill"].enumerated() {
                let y = 99 + CGFloat(index) * 15.5
                icon(c, name, CGPoint(x: 27, y: y), 8, tint)
                line(c, 38, y - 2, index == 1 ? 40 : 30); line(c, 160, y - 2, 26, faint)
                icon(c, "bell.fill", CGPoint(x: 206, y: y), 7.5, index == 1 ? tint : nil)
            }
        }
        switch spot {
        case .sky: ring(c, sky.insetBy(dx: 3, dy: 3), 14)
        case .date, .top: ring(c, CGRect(x: 16, y: 69, width: 66, height: 16))
        case .compass: ring(c, CGRect(x: 202, y: 68, width: 18, height: 18), 12)
        case .times: ring(c, CGRect(x: 18, y: 94, width: 200, height: 42), 11)
        case .bell: ring(c, CGRect(x: 199, y: 95, width: 14, height: 40))
        case .tracker: ring(c, CGRect(x: 18, y: 94, width: 200, height: 42), 11)
        default: break
        }
    }

    private func quran(_ c: GraphicsContext) {
        line(c, 18, 18, 52, .primary.opacity(0.4), tall: 7)
        let last = CGRect(x: 14, y: 34, width: 208, height: 30)
        round(c, last, 10, ground)
        line(c, 24, 42, 44, tint.opacity(0.7)); line(c, 24, 52, 70, faint)
        line(c, 150, 44, 62, ink, tall: 6)
        round(c, CGRect(x: 14, y: 70, width: 208, height: 48), 10, ground)
        for row in 0..<3 {
            let y = 78 + CGFloat(row) * 15
            c.fill(PointedStar(points: 8, inner: 0.8).path(in: CGRect(x: 22, y: y - 5, width: 11, height: 11)), with: .color(tint.opacity(0.45)))
            line(c, 40, y - 1, [46, 34, 52][row]); line(c, 176, y - 1.5, [34, 26, 36][row], ink, tall: 5)
        }
        if spot == .card { ring(c, last.insetBy(dx: 3, dy: 3), 10) }
        if spot == .rows { ring(c, CGRect(x: 18, y: 73, width: 200, height: 42), 10) }
        field(c)
    }

    private func bar(_ c: GraphicsContext, _ trailing: String) {
        icon(c, "chevron.left", CGPoint(x: 24, y: 20), 10, tint)
        let title = CGRect(x: 78, y: 11, width: 80, height: 18), button = CGRect(x: 198, y: 10, width: 20, height: 20)
        if spot == .title { ring(c, title, 11) }
        if spot == .book || spot == .menu { ring(c, button, 13) }
        round(c, title, 9, ground); line(c, 96, 18, 44, .primary.opacity(0.4))
        round(c, button, 10, ground); icon(c, trailing, CGPoint(x: 208, y: 20), 9, tint)
    }

    private func reader(_ c: GraphicsContext) {
        bar(c, "book")
        for ayah in 0..<2 {
            let y = 38 + CGFloat(ayah) * 49, box = CGRect(x: 14, y: y, width: 208, height: 44)
            round(c, box, 10, ground)
            if ayah == 0, spot == .ayah { ring(c, box.insetBy(dx: 3, dy: 3), 10) }
            let words: [(CGFloat, CGFloat)] = [(188, 26), (158, 26), (118, 36), (92, 22)]
            for (index, word) in words.enumerated() {
                let lit = spot == .words && ayah == 0
                line(c, word.0, y + 9, word.1, lit ? DataPalette.categorical([2, 1, 0, 6][index]) : .primary.opacity(0.5), tall: 7)
            }
            line(c, 24, y + 24, 150, faint); line(c, 24, y + 32, 112, faint)
        }
        let play = CGRect(x: 104, y: 113, width: 28, height: 28)
        if spot == .play { ring(c, play, 17) }
        round(c, play, 14, spot == .play ? tint : ground); icon(c, "play.fill", CGPoint(x: play.midX + 1, y: play.midY), 11, spot == .play ? .white : tint)
        if spot == .search { field(c) }
    }

    private func hadith(_ c: GraphicsContext) {
        line(c, 18, 18, 58, .primary.opacity(0.4), tall: 7)
        for index in 0..<4 {
            let box = CGRect(x: 14 + CGFloat(index % 2) * 106, y: 34 + CGFloat(index / 2) * 44, width: 102, height: 39)
            round(c, box, 10, ground)
            round(c, CGRect(x: box.minX + 9, y: box.minY + 8, width: 15, height: 22), 3, DataPalette.categorical([0, 2, 6, 1][index]).opacity(0.75))
            line(c, box.minX + 32, box.minY + 12, [52, 44, 56, 40][index]); line(c, box.minX + 32, box.minY + 22, 32, faint)
        }
        if spot == .rows || spot == .tiles { ring(c, CGRect(x: 17, y: 37, width: 96, height: 33), 10) }
        field(c)
    }

    private func narration(_ c: GraphicsContext) {
        bar(c, spot == .menu ? "ellipsis" : "book")
        let box = CGRect(x: 14, y: 38, width: 208, height: 102)
        round(c, box, 11, ground)
        let grade = CGRect(x: 24, y: 46, width: 40, height: 13), mark = CGRect(x: 199, y: 45, width: 14, height: 15)
        if spot == .grade { ring(c, grade, 9) }
        if spot == .mark { ring(c, mark) }
        round(c, grade, 6.5, Color.green.opacity(0.28)); line(c, 32, 51, 24, Color.green, tall: 3.5)
        icon(c, spot == .mark ? "bookmark.fill" : "bookmark", CGPoint(x: mark.midX, y: mark.midY), 9.5, tint)
        // The chain: one narrator from another.
        for person in 0..<5 {
            let x = 30 + CGFloat(person) * 44
            if person < 4 { line(c, x + 5, 71.5, 34, spot == .chain ? tint.opacity(0.5) : faint, tall: 2) }
            c.fill(Path(ellipseIn: CGRect(x: x - 5, y: 67.5, width: 10, height: 10)), with: .color(spot == .chain ? tint : ink))
        }
        if spot == .chain { ring(c, CGRect(x: 23, y: 65, width: 190, height: 15), 10) }
        line(c, 94, 88, 118, .primary.opacity(0.5), tall: 6); line(c, 128, 99, 84, .primary.opacity(0.5), tall: 6)
        line(c, 24, 112, 170, faint); line(c, 24, 120, 150, faint); line(c, 24, 128, 96, faint)
        if spot == .ayah || spot == .words { ring(c, CGRect(x: 21, y: 85, width: 194, height: 50), 10) }
        if spot == .search { field(c) }
    }

    private func islam(_ c: GraphicsContext) {
        line(c, 18, 18, 44, .primary.opacity(0.4), tall: 7)
        let start = CGRect(x: 14, y: 33, width: 208, height: 24)
        round(c, start, 9, ground)
        icon(c, "figure.walk", CGPoint(x: 28, y: 45), 10, tint); line(c, 40, 43, 82); icon(c, "chevron.right", CGPoint(x: 210, y: 45), 7)
        let symbols = ["character.book.closed.ar", "hands.sparkles.fill", "moon.stars.fill", "text.book.closed.fill", "circle.hexagonpath.fill", "building.columns.fill", "heart.fill", "globe"]
        for index in 0..<8 {
            let box = CGRect(x: 14 + CGFloat(index % 4) * 53, y: 63 + CGFloat(index / 4) * 29.5, width: 49, height: 26)
            round(c, box, 8, ground)
            icon(c, symbols[index], CGPoint(x: box.midX, y: box.minY + 10), 9.5, tint.opacity(0.85)); line(c, box.midX - 12, box.minY + 19, 24, faint, tall: 3)
        }
        if spot == .card { ring(c, start.insetBy(dx: 3, dy: 3), 9) }
        if spot == .tiles || spot == .rows { ring(c, CGRect(x: 17, y: 66, width: 202, height: 49.5), 10) }
        if spot == .mark { ring(c, CGRect(x: 123, y: 95.5, width: 43, height: 20), 9) }
        field(c)
    }

    /// The page before the last on the way, with the last as its lit row, under its own name.
    private func settings(_ c: GraphicsContext) {
        let row = path.last ?? "", title = path.count > 1 ? path[path.count - 2] : String(localized: "Settings")
        c.draw(Text(verbatim: title).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundColor(.primary), at: CGPoint(x: 18, y: 21), anchor: .leading)
        round(c, CGRect(x: 14, y: 35, width: 208, height: 104), 12, ground)
        for index in 0..<4 {
            let y = 48 + CGFloat(index) * 26, lit = index == 1
            if lit { ring(c, CGRect(x: 19, y: y - 10.5, width: 198, height: 21), 9) }
            round(c, CGRect(x: 25, y: y - 7, width: 14, height: 14), 4, lit ? tint : ink)
            icon(c, "chevron.right", CGPoint(x: 210, y: y), 7)
            if lit {
                icon(c, symbol, CGPoint(x: 32, y: y), 8, .white)
                let words = c.resolve(Text(verbatim: row).font(.system(size: 11, weight: .semibold, design: .rounded)).foregroundColor(.primary))
                let whole = words.measure(in: CGSize(width: 400, height: 20)), scale = min(1, 155 / max(whole.width, 1))
                c.draw(words, in: CGRect(x: 47, y: y - whole.height * scale / 2, width: whole.width * scale, height: whole.height * scale))
            } else {
                line(c, 47, y - 2, [74, 0, 58, 88][index])
            }
        }
    }

    // MARK: Outside the app

    private func lock(_ c: GraphicsContext) {
        c.fill(Path(CGRect(origin: .zero, size: Self.size)), with: .linearGradient(
            Gradient(colors: [SkyHeightPalette.color(-14), SkyHeightPalette.color(-3)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: Self.size.height)))
        c.draw(Text(verbatim: ClockFormat.string(Calendar.current.date(bySettingHour: 17, minute: 42, second: 0, of: Date()) ?? Date())).font(.system(size: 34, weight: .semibold, design: .rounded)).foregroundColor(.white),
               at: CGPoint(x: 118, y: 42))
        let widget = CGRect(x: 52, y: 70, width: 132, height: 36)
        ring(c, widget, 13)
        round(c, widget, 10, .white.opacity(0.22))
        icon(c, symbol, CGPoint(x: 70, y: widget.midY), 14, .white)
        line(c, 88, 80, 62, .white.opacity(0.95), tall: 5); line(c, 88, 91, 80, .white.opacity(0.6))
        let note = CGRect(x: 20, y: 122, width: 196, height: 38)
        round(c, note, 12, .white.opacity(0.2))
        round(c, CGRect(x: 30, y: 131, width: 20, height: 20), 5, tint)
        line(c, 60, 134, 90, .white.opacity(0.9)); line(c, 60, 144, 124, .white.opacity(0.55))
    }

    private func control(_ c: GraphicsContext) {
        c.fill(Path(CGRect(origin: .zero, size: Self.size)), with: .linearGradient(
            Gradient(colors: [Color(white: 0.24), Color(white: 0.12)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: Self.size.height)))
        let symbols = ["airplane", "wifi", "speaker.wave.2.fill", symbol, "flashlight.off.fill", "timer"]
        for index in 0..<6 {
            let box = CGRect(x: 34 + CGFloat(index % 3) * 60, y: 34 + CGFloat(index / 3) * 60, width: 48, height: 48)
            if index == 3 { ring(c, box, 27) }
            round(c, box, 24, index == 3 ? tint : .white.opacity(0.18))
            icon(c, symbols[index], CGPoint(x: box.midX, y: box.midY), 17, .white)
        }
    }

    private func watch(_ c: GraphicsContext, _ size: CGSize) {
        round(c, CGRect(x: 88, y: 2, width: 60, height: 176), 14, .primary.opacity(0.14))
        let face = CGRect(x: 60, y: 24, width: 116, height: 132)
        round(c, face, 34, Color(white: 0.3)); round(c, face.insetBy(dx: 5, dy: 5), 29, .black)
        round(c, CGRect(x: 170, y: 66, width: 9, height: 22), 4, Color(white: 0.4))
        icon(c, symbol, CGPoint(x: 118, y: 62), 24, tint)
        line(c, 88, 88, 60, .white.opacity(0.9), tall: 6)
        for row in 0..<3 { line(c, 80, 104 + CGFloat(row) * 12, [76, 60, 68][row], .white.opacity(0.35)) }
    }
}
#endif
