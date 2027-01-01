#if os(iOS)
import SwiftUI

// The app's features, each drawn small (Abu, 2026-12-30, on the welcome's last page: "damn that looks so beautiful I
// want more previews and artwork and graphics and diagrams and charts everywhere"). One picture for one feature, and
// the same one wherever the feature is spoken of: the welcome, Tips & Tricks, Unique and Beginner Features, Need a
// Hand? and the tutorials. A tip, a tutorial card or a question finds its own by id (`FeatureArt.byTip`, `.byTutorial`,
// `.byDoor`); `FeaturePictureTests` fails when one that should have a picture has none.
//
// What a picture shows is true: the Quran is the Quran's own text, tajweed is painted by the reader's own painter in
// the reader's own colors, the skies are the reader's skies, the shares of an estate add up. No words but the app's own
// names, so nothing in one needs a caption or a translation. Every length goes through `s`, so a picture is as sharp on
// a tutorial's card as on a tile.

enum FeatureArt: String, CaseIterable, Identifiable {
    // Prayer times
    case nagging, travel, flight, qiblahAR, qiblah, skyColors, weather, sky, moon, times, angles, homeCity, notification
    case sounds, names, offsets, tracker, pause, dayBegins, rakahs, hijri, widgets, watch
    case fasting, iqamah
    // Quran
    case words, readings, spacing, latin, tajweed, testMode, themes, listOrPages, moving, gestures, listen, reciters
    case sunnah, planner, similar, madds, share, khatmRings
    // Hadith
    case chain, grades, books, hadith, languages, allahRed, textSize, crossLanguage, keep
    // Islam
    case startHere, library, favorites, pillars, letters, tasbih, beautifulNames, course, askAI, inheritance, zakah
    case mosques, hajj, fonts
    // The app
    case search, menu, simple, aboutYou, appThemes, icloud, stats, questions, tips, reopen
    case multicolor, carPlay

    var id: String { rawValue }

    /// The tips with a picture (`TipCatalog`). One tip to a picture in each list, so no list shows one twice.
    static let byTip: [String: FeatureArt] = [
        "adhan.weather": .weather, "adhan.scrub": .sky, "adhan.skycolors": .skyColors, "adhan.moon3d": .moon,
        "adhan.rowdetail": .times, "adhan.bell": .notification, "adhan.compass": .qiblah, "adhan.arqibla": .qiblahAR,
        "adhan.rakaah": .rakahs, "adhan.citytimes": .homeCity, "adhan.trackerhold": .tracker, "adhan.history": .stats,
        "adhan.menses": .pause, "adhan.hijri": .hijri, "adhan.travel": .travel, "adhan.angles": .angles,
        "adhan.names": .names, "adhan.offsets": .offsets, "adhan.widgets": .widgets, "adhan.watch": .watch,
        "notif.nagging": .nagging, "notif.perprayer": .sounds, "notif.sunnah": .sunnah, "notif.meanings": .notification,
        "quran.wordtap": .words, "quran.compare": .readings, "quran.beginnermode": .spacing, "quran.transliteration": .latin,
        "quran.tajweedcolors": .tajweed, "quran.testmode": .testMode, "quran.themes": .themes, "quran.modes": .listOrPages,
        "quran.wheel": .moving, "quran.holdayah": .menu, "quran.playmenu": .listen, "quran.download": .reciters,
        "quran.planner": .planner, "quran.similar": .similar, "quran.madds": .madds, "quran.share": .share,
        "quran.refs": .search, "quran.widgets": .widgets, "quran.qiraatnumbers": .stats, "quran.notes": .keep,
        "hadith.grades": .grades, "hadith.crosslanguage": .crossLanguage, "hadith.rowmenu": .menu, "hadith.reference": .search,
        "hadith.doors": .chain, "hadith.onelanguage": .languages, "hadith.allah": .allahRed, "hadith.pills": .hadith,
        "hadith.share": .share, "hadith.ai": .askAI,
        "islam.letters": .letters, "islam.course": .course, "islam.tasbih": .tasbih, "islam.names": .beautifulNames,
        "islam.askai": .askAI, "islam.inheritance": .inheritance, "islam.zakah": .zakah, "islam.kaaba3d": .mosques,
        "islam.hajj3d": .hajj, "islam.fajr": .dayBegins, "islam.font": .fonts, "islam.favorites": .favorites,
        "islam.articles": .search,
        "app.aboutyou": .aboutYou, "app.icloud": .icloud, "app.themes": .appThemes,
        "app.numbers": .stats, "app.helpdoors": .questions, "app.search": .search, "app.menushortcuts": .menu,
    ]

    /// The tutorials' cards (`TutorialCatalog`): every one has its picture.
    static let byTutorial: [String: FeatureArt] = [
        "adhan.times": .times, "adhan.calculation": .angles, "adhan.homecity": .homeCity, "adhan.travel": .travel,
        "adhan.notifications": .notification, "adhan.qibla": .qiblah, "adhan.tracker": .tracker, "adhan.sky": .sky,
        "adhan.further": .nagging, "adhan.reopen": .reopen,
        "quran.tab": .library, "quran.modes": .listOrPages, "quran.moving": .moving, "quran.gestures": .gestures,
        "quran.listen": .listen, "quran.tajweed": .tajweed, "quran.english": .latin, "quran.beginner": .spacing,
        "quran.search": .search, "quran.further": .tips, "quran.reopen": .reopen,
        "hadith.books": .books, "hadith.reading": .hadith, "hadith.grades": .grades, "hadith.bookmarks": .keep,
        "hadith.menu": .menu, "hadith.chains": .chain, "hadith.search": .search, "hadith.language": .languages,
        "hadith.further": .tips, "hadith.reopen": .reopen,
        "islam.starthere": .startHere, "islam.library": .library, "islam.favorites": .favorites, "islam.basics": .pillars,
        "islam.arabic": .letters, "islam.remember": .tasbih, "islam.search": .search, "islam.readable": .textSize,
        "islam.further": .tips, "islam.reopen": .reopen,
    ]

    /// Need a Hand?'s questions (`HelpDoorCatalog`): a question wears its tip's picture, and these have no tip, or one
    /// whose picture says something else.
    static let byDoor: [String: FeatureArt] = [
        "adhan.flight": .flight, "hadith.textsize": .textSize, "islam.textsize": .textSize,
    ]

    static func door(_ id: String, tip: String?) -> FeatureArt? { byDoor[id] ?? tip.flatMap { byTip[$0] } }

    /// What's New (`WhatsNewCatalog`): one picture for each note, never the same one twice in a release.
    static let byNote: [String: FeatureArt] = [
        "4.7.0-multicolor": .multicolor, "4.7.0-calmer": .simple, "4.7.0-devices-agree": .icloud,
        "4.7.0-carplay": .carPlay,
        "4.7.0-pictures": .stats, "4.7.0-ar": .qiblahAR, "4.7.0-fasting-tracker": .fasting, "4.7.0-iqamah": .iqamah,
        "4.7.0-khatm": .khatmRings, "4.7.0-trace-letters": .letters,
    ]
}

// MARK: - The picture

/// A feature's picture on a wash of its color, as wide as it is let be.
struct FeaturePicture: View {
    let art: FeatureArt
    let tint: Color
    var height: CGFloat = 68

    var body: some View {
        GeometryReader { geo in
            ZStack {
                tint.opacity(0.16)
                // Drawn for 150 by 68, and smaller where a narrow phone leaves less.
                FeatureDrawing(art: art, tint: tint, u: min(height / 68, geo.size.width / 150))
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 12 * max(1, height / 90), style: .continuous))
        .environment(\.layoutDirection, .leftToRight)
        .dynamicTypeSize(.large)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A feature as a tile: its picture, its name and one line, with the setting's state where it has one.
struct FeatureTile: View {
    let art: FeatureArt?
    let symbol: String
    let tint: Color
    let title: String
    let text: String
    var value: String? = nil
    var isOn = false

    @Environment(\.appearance) private var appearance

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Group {
                if let art {
                    FeaturePicture(art: art, tint: tint)
                } else {
                    // A feature nobody has drawn yet: its symbol on the same wash.
                    ZStack {
                        tint.opacity(0.16)
                        Image(systemName: symbol).font(.system(size: 30, weight: .semibold)).foregroundColor(tint)
                    }
                    .frame(height: 68)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityHidden(true)
                }
            }
            .padding(.bottom, 6)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)
            Text(text.localizedDigits)
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let value {
                Spacer(minLength: 4)
                Text(value)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(isOn ? appearance.accent : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(isOn ? appearance.accent.opacity(0.16) : Color.primary.opacity(0.08)))
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(10)
        .contentShape(RoundedRectangle(cornerRadius: Self.corner, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    static let corner: CGFloat = 20
}

/// Tiles side by side, two to a row (one at the accessibility sizes, more on a wide screen), every row one height. On a
/// phone an odd last one takes the whole row, so no list ends on a hole.
struct FeatureTileGrid<Item: Identifiable, Tile: View>: View {
    let items: [Item]
    let tile: (Item) -> Tile

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var width

    init(_ items: [Item], @ViewBuilder tile: @escaping (Item) -> Tile) {
        self.items = items
        self.tile = tile
    }

    var body: some View {
        let single = dynamicTypeSize.isAccessibilitySize
        let last = !single && width != .regular && items.count % 2 == 1 ? items.last : nil
        let paired = last == nil ? items : Array(items.dropLast())
        VStack(spacing: 10) {
            if !paired.isEmpty {
                SummaryTileGrid(columns: single ? 1 : 2, wide: single ? nil : WideColumns(items.count % 4 == 0 || items.count % 3 == 1 ? 4 : 3, tile: 190),
                                alignment: .top) {
                    ForEach(paired) { tile($0) }
                }
            }
            if let last { tile(last) }
        }
    }
}

// MARK: - The drawings

private struct FeatureDrawing: View {
    let art: FeatureArt
    let tint: Color
    /// 1 is a picture 68 points tall and about 150 wide.
    let u: CGFloat

    private let settings = Settings.shared
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        switch art {
        case .nagging, .travel, .flight, .qiblahAR, .qiblah, .skyColors, .weather, .sky, .moon, .times, .angles, .homeCity,
             .notification, .sounds, .names, .offsets, .tracker, .pause, .dayBegins, .rakahs, .hijri, .widgets, .watch,
             .fasting, .iqamah:
            #if HAS_ADHAN
            prayer
            #else
            other
            #endif
        case .words, .readings, .spacing, .latin, .tajweed, .testMode, .themes, .listOrPages, .moving, .gestures, .listen,
             .reciters, .sunnah, .planner, .similar, .madds, .share, .khatmRings:
            #if HAS_QURAN
            quran
            #else
            other
            #endif
        case .chain, .grades, .books, .hadith, .languages, .allahRed, .textSize, .crossLanguage, .keep:
            narration
        case .startHere, .library, .favorites, .pillars, .letters, .tasbih, .beautifulNames, .course, .askAI, .inheritance,
             .zakah, .mosques, .hajj, .fonts:
            islam
        case .search, .menu, .simple, .aboutYou, .appThemes, .icloud, .stats, .questions, .tips, .reopen, .multicolor,
             .carPlay:
            app
        }
    }

    /// A picture of a tab this app does not have. Nothing asks for one.
    private var other: some View { symbol("sparkles", 28) }

    // MARK: The kit

    private func s(_ points: CGFloat) -> CGFloat { points * u }
    /// The tint where it has to be read: dark enough on white, light enough on black.
    private var ink: Color { Color(AccentContrast.legibleUIColor(UIColor(tint))) }
    private var paper: Color { Color(UIColor.systemBackground) }
    private var quiet: Color { Color.primary.opacity(0.28) }

    private func symbol(_ name: String, _ size: CGFloat, _ color: Color? = nil) -> some View {
        Image(systemName: name).font(.system(size: s(size), weight: .semibold)).foregroundColor(color ?? ink)
    }

    private func bar(_ width: CGFloat? = nil, _ height: CGFloat = 3.5, _ color: Color? = nil) -> some View {
        Capsule().fill(color ?? quiet).frame(width: width.map(s), height: s(height))
    }

    private func words(_ text: String, _ size: CGFloat, _ color: Color = .primary, weight: Font.Weight = .semibold) -> some View {
        Text(verbatim: text)
            .font(.system(size: s(size), weight: weight))
            .foregroundColor(color)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }

    private func arabic(_ text: String, _ size: CGFloat, face: String = Settings.hafsUthmaniFontName) -> some View {
        Text(verbatim: text)
            .font(Font.arabic(face, size: s(size)))
            .arabicFontDesign(custom: true)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }

    private func card<Content: View>(_ corner: CGFloat = 9, padding: CGFloat = 6, @ViewBuilder _ content: () -> Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: s(corner), style: .continuous)
        return content()
            .padding(s(padding))
            .background(shape.fill(paper))
            .overlay(shape.strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.75))
    }

    private func disc<Content: View>(_ size: CGFloat, filled: Bool = false, @ViewBuilder _ content: () -> Content) -> some View {
        content()
            .frame(width: s(size), height: s(size))
            .background(Circle().fill(filled ? ink : paper))
            .overlay(Circle().strokeBorder(ink.opacity(filled ? 0 : 0.6), lineWidth: s(1.25)))
    }

    /// White on a filled disc, which in the dark is a light one.
    private var onInk: Color { scheme == .dark ? .black : .white }

    // MARK: Prayer times

    #if HAS_ADHAN
    @ViewBuilder private var prayer: some View {
        switch art {
        case .nagging: banner(rings: false)
        case .travel: travel
        case .flight: flight
        case .qiblahAR: kaaba
        case .qiblah: compass
        case .skyColors: skies
        case .weather: rain
        case .sky: sunset
        case .moon: moon
        case .times: times
        case .angles: angles
        case .homeCity: map
        case .fasting: fasting
        case .iqamah: iqamah
        case .notification: banner(rings: true)
        case .sounds: sounds
        case .names: renamed
        case .offsets: offsets
        case .tracker: marks
        case .pause: paused
        case .dayBegins: dayBegins
        case .rakahs: rakahs
        case .hijri: dates
        case .widgets: widgets
        default: watch
        }
    }

    /// The question on the Lock Screen and the one after it, or a prayer's own notification with its bell ringing.
    private func banner(rings: Bool) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: s(11), style: .continuous)
                .fill(paper.opacity(0.55))
                .frame(height: s(36))
                .padding(.horizontal, s(10))
                .offset(y: s(7))
            card(11, padding: 7) {
                HStack(spacing: s(6)) {
                    Image(AppIdentifiers.appName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: s(22), height: s(22))
                        .clipShape(RoundedRectangle(cornerRadius: s(5.5), style: .continuous))
                    if rings {
                        VStack(alignment: .leading, spacing: s(4)) {
                            words("Maghrib".prayerDisplay, 11)
                            bar(54, 3)
                        }
                    } else {
                        Text("Did you pray \("Asr".prayerDisplay)?")
                            .font(.system(size: s(11), weight: .semibold))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    Spacer(minLength: 0)
                    if rings { symbol("bell.and.waves.left.and.right.fill", 13) }
                }
            }
            .offset(y: -s(4))
        }
        .frame(maxWidth: s(190))
        .padding(.horizontal, s(8))
    }

    /// Away from home, two prayers of four become two of two, prayed together.
    private var travel: some View {
        VStack(spacing: s(7)) {
            HStack(spacing: s(5)) {
                disc(24) { symbol("house.fill", 10) }
                road(24)
                symbol(NewerSymbol.named("car.side.fill"), 12)
                road(24)
                disc(24, filled: true) { symbol("suitcase.fill", 10, onInk) }
            }
            card(9, padding: 5) {
                HStack(spacing: s(5)) {
                    words("Dhuhr".prayerDisplay + " " + "2".localizedDigits, 9.5)
                    symbol("plus", 7)
                    words("Asr".prayerDisplay + " " + "2".localizedDigits, 9.5)
                }
                .padding(.horizontal, s(5))
            }
        }
        .padding(.horizontal, s(6))
    }

    private func road(_ width: CGFloat) -> some View {
        Line().stroke(ink.opacity(0.7), style: StrokeStyle(lineWidth: s(1.75), lineCap: .round, dash: [s(2), s(4)]))
            .frame(width: s(width), height: s(2))
    }

    private var flight: some View {
        ZStack {
            SettingsSkyPicture(prayer: "Maghrib", style: nil, ground: 1)
            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                Path { path in
                    path.move(to: CGPoint(x: w * 0.1, y: h * 0.8))
                    path.addQuadCurve(to: CGPoint(x: w * 0.9, y: h * 0.8), control: CGPoint(x: w * 0.5, y: -h * 0.22))
                }
                .stroke(Color.white.opacity(0.85), style: StrokeStyle(lineWidth: s(1.75), lineCap: .round, dash: [s(3), s(5)]))
                ForEach([0.1, 0.9], id: \.self) { x in
                    Circle().fill(.white).frame(width: s(6), height: s(6)).position(x: w * x, y: h * 0.8)
                }
                // The top of the curve: halfway to its control point.
                symbol("airplane", 21, .white)
                    .shadow(color: .black.opacity(0.35), radius: s(3), y: s(1))
                    .position(x: w * 0.5, y: h * 0.29)
            }
        }
    }

    /// The model's own picture, in a camera's frame.
    private var kaaba: some View {
        site(.kaaba)
            .overlay {
                Finder(arm: s(11)).stroke(Color.white, style: StrokeStyle(lineWidth: s(2), lineCap: .round, lineJoin: .round))
                    .shadow(color: .black.opacity(0.35), radius: s(2))
                    .padding(s(8))
            }
    }

    private var compass: some View {
        ZStack {
            Circle().fill(paper).frame(width: s(60), height: s(60))
            ForEach(0..<24, id: \.self) { tick in
                Capsule().fill(Color.primary.opacity(tick % 6 == 0 ? 0.6 : 0.22))
                    .frame(width: s(tick % 6 == 0 ? 1.75 : 1), height: s(tick % 6 == 0 ? 5 : 3.5))
                    .offset(y: -s(26))
                    .rotationEffect(.degrees(Double(tick) * 15))
            }
            ZStack {
                symbol(NewerSymbol.named("mecca"), 13).rotationEffect(.degrees(-38)).offset(y: -s(15))
                symbol("location.north.fill", 17).offset(y: s(6))
            }
            .rotationEffect(.degrees(38))
        }
    }

    /// Five prayers' skies in the reader's own colors.
    private var skies: some View {
        ZStack {
            HStack(spacing: 0) {
                ForEach(["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"], id: \.self) { prayer in
                    LinearGradient(colors: settings.skyGradientHexes(for: prayer).map { Color(hex: $0) ?? .black }, startPoint: .top, endPoint: .bottom)
                }
            }
            disc(30) { symbol("paintpalette.fill", 14, SettingsTint.sky) }
                .shadow(color: .black.opacity(0.25), radius: s(4), y: s(1))
        }
    }

    private var rain: some View {
        ZStack {
            SettingsSkyPicture(prayer: "Asr", style: nil, weather: SkyWeatherLook(condition: "rain", cloudCover: 0.75), ground: 1)
            HStack(spacing: s(7)) {
                symbol("cloud.rain.fill", 22, .white)
                words("16°".localizedDigits, 22, .white)
            }
            .shadow(color: .black.opacity(0.35), radius: s(3), y: s(1))
        }
    }

    private var sunset: some View {
        ZStack {
            SettingsSkyPicture(prayer: "Maghrib", style: .pyramidsMosque, ground: 0.78, sunSize: s(12))
            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                Path { path in
                    path.move(to: CGPoint(x: w * 0.06, y: h * 0.78))
                    path.addQuadCurve(to: CGPoint(x: w * 0.94, y: h * 0.78), control: CGPoint(x: w * 0.5, y: -h * 0.5))
                }
                .stroke(Color.white.opacity(0.6), style: StrokeStyle(lineWidth: s(1.25), lineCap: .round, dash: [s(2), s(4)]))
            }
        }
    }

    private var moon: some View {
        ZStack {
            SettingsSkyPicture(prayer: "Isha", style: nil, ground: 1)
            SkyMoonPicture(date: Self.crescent, diameter: s(48))
        }
    }

    /// Six days old: a moon on any day but today would be new, and nothing to see, once a month.
    private static let crescent = Date(timeIntervalSince1970: 1_797_292_800)

    /// The six times over the sky, the current one lit.
    private var times: some View {
        ZStack {
            SettingsSkyPicture(prayer: "Asr", style: nil, ground: 1)
            HStack(spacing: s(3)) {
                ForEach(Array(["sunrise", "sunrise.fill", "sun.max.fill", "sun.min.fill", "sunset.fill", "moon.fill"].enumerated()), id: \.offset) { index, name in
                    VStack(spacing: s(5)) {
                        bar(11, 2.5, .white.opacity(0.7))
                        symbol(name, 11, .white).frame(height: s(13))
                        bar(14, 3, .white)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, s(6))
                    .background(RoundedRectangle(cornerRadius: s(7), style: .continuous).fill(Color.white.opacity(index == 3 ? 0.32 : 0)))
                }
            }
            .frame(maxWidth: s(190))
            .padding(.horizontal, s(7))
        }
    }

    /// The sun below the horizon at dawn, by the angle a method goes by.
    private var angles: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let eye = CGPoint(x: w * 0.62, y: h * 0.42)
            let far = w * 0.44, turn = CGFloat(18.0 * .pi / 180)
            let sun = CGPoint(x: eye.x - far * cos(turn), y: eye.y + far * sin(turn))
            ZStack {
                Rectangle().fill(LinearGradient(colors: [tint.opacity(0.05), tint.opacity(0.35)], startPoint: .top, endPoint: .bottom))
                    .frame(height: eye.y).frame(maxHeight: .infinity, alignment: .top)
                Path { path in
                    path.move(to: eye)
                    path.addArc(center: eye, radius: far * 0.72, startAngle: .degrees(162), endAngle: .degrees(180), clockwise: false)
                    path.closeSubpath()
                }
                .fill(ink.opacity(0.3))
                Path { path in
                    path.move(to: CGPoint(x: 0, y: eye.y)); path.addLine(to: CGPoint(x: w, y: eye.y))
                }
                .stroke(Color.primary.opacity(0.5), lineWidth: s(1.5))
                Path { path in path.move(to: eye); path.addLine(to: sun) }
                    .stroke(ink, style: StrokeStyle(lineWidth: s(1.5), lineCap: .round, dash: [s(3), s(3)]))
                symbol("sun.max.fill", 17, SettingsTint.sky).position(sun)
                words("18°".localizedDigits, 15, ink, weight: .bold).position(x: eye.x + s(24), y: h * 0.72)
                symbol("figure.stand", 13, .primary.opacity(0.75)).position(x: eye.x, y: eye.y - s(8))
            }
        }
    }

    /// Streets, and the house on them.
    private var map: some View {
        ZStack {
            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                Path { path in
                    for (from, to) in [((0.0, 0.3), (1.0, 0.12)), ((0.0, 0.78), (1.0, 0.62)), ((0.22, 0.0), (0.3, 1.0)), ((0.74, 0.0), (0.66, 1.0))] {
                        path.move(to: CGPoint(x: w * from.0, y: h * from.1)); path.addLine(to: CGPoint(x: w * to.0, y: h * to.1))
                    }
                }
                .stroke(paper, style: StrokeStyle(lineWidth: s(6), lineCap: .round))
            }
            Circle().fill(ink.opacity(0.16)).frame(width: s(54), height: s(54))
            disc(30, filled: true) { symbol("house.fill", 14, onInk) }
        }
    }

    /// Three weeks of a month, the days fasted filled in, and the white days ringed.
    private var fasting: some View {
        VStack(spacing: s(5)) {
            ForEach(0..<3, id: \.self) { week in
                HStack(spacing: s(5)) {
                    ForEach(1..<8, id: \.self) { column in
                        let day = week * 7 + column, white = (13...15).contains(day)
                        disc(15, filled: white || [2, 5, 9, 12].contains(day)) {
                            symbol(white ? "moon.fill" : "checkmark", 7, white || [2, 5, 9, 12].contains(day) ? onInk : .clear)
                        }
                    }
                }
            }
        }
    }

    /// The adhan, the minutes to the iqamah, and the row that stands for it.
    private var iqamah: some View {
        HStack(spacing: s(8)) {
            disc(32) { symbol("speaker.wave.2.fill", 13) }
            VStack(spacing: s(4)) {
                words("9:41".localizedDigits, 17, weight: .bold)
                ZStack(alignment: .leading) { bar(38, 4, ink.opacity(0.3)); bar(16, 4, ink) }
            }
            disc(32, filled: true) { symbol("person.3.fill", 12, onInk) }
        }
    }

    /// The whole adhan, a short part of it, a tone.
    private var sounds: some View {
        VStack(spacing: s(6)) {
            ForEach(Array([26, 13, 3].enumerated()), id: \.offset) { row, count in
                HStack(spacing: s(5)) {
                    symbol(["sunrise.fill", "sun.max.fill", "bell.fill"][row], 9).frame(width: s(14))
                    wave(count, height: 13, played: count)
                    Spacer(minLength: 0)
                }
            }
        }
        .frame(maxWidth: s(150))
        .padding(.horizontal, s(10))
    }

    private var renamed: some View {
        HStack(spacing: s(7)) {
            Text(verbatim: "Dhuhr".prayerDisplay).strikethrough().font(.system(size: s(12), weight: .medium)).foregroundColor(.secondary)
                .lineLimit(1).minimumScaleFactor(0.5)
            symbol("arrow.right", 9)
            card(8, padding: 7) {
                HStack(spacing: s(2)) {
                    words("Zuhr", 15)
                    Capsule().fill(ink).frame(width: s(1.75), height: s(18))
                }
            }
        }
        .padding(.horizontal, s(8))
    }

    private var offsets: some View {
        HStack(spacing: s(10)) {
            disc(24) { symbol("minus", 11) }
            VStack(spacing: s(1)) {
                words("1:18".localizedDigits, 20, weight: .bold)
                words("+3".localizedDigits, 11, ink, weight: .bold)
            }
            disc(24, filled: true) { symbol("plus", 11, onInk) }
        }
    }

    private var marks: some View {
        HStack(spacing: s(3)) {
            ForEach(Array(["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"].enumerated()), id: \.offset) { index, prayer in
                VStack(spacing: s(5)) {
                    disc(23, filled: index < 4) { symbol("checkmark", 10, index < 4 ? onInk : .clear) }
                    words(prayer.prayerDisplay, 7.5, .secondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: s(170))
        .padding(.horizontal, s(5))
    }

    /// A week with three days paused in it, and no break in the row.
    private var paused: some View {
        HStack(spacing: s(3)) {
            ForEach(0..<7, id: \.self) { day in
                let off = (2...4).contains(day)
                RoundedRectangle(cornerRadius: s(5), style: .continuous)
                    .fill(off ? ink.opacity(0.28) : paper)
                    .frame(width: s(17), height: s(34))
                    .overlay(symbol(off ? "pause.fill" : "checkmark", 9))
            }
        }
    }

    /// The date turning at Fajr: the night on the left, the dawn on the right.
    private var dayBegins: some View {
        HStack(spacing: 0) {
            ForEach(Array(["Isha", "Fajr"].enumerated()), id: \.offset) { index, prayer in
                ZStack {
                    SettingsSkyPicture(prayer: prayer, style: nil, ground: 1)
                    card(7, padding: 0) {
                        VStack(spacing: 0) {
                            symbol(index == 0 ? "moon.fill" : "sunrise.fill", 8, .white)
                                .frame(width: s(32), height: s(13))
                                .background(index == 0 ? Color.indigo : SettingsTint.sky)
                            words("\(21 + index)".localizedDigits, 16, weight: .bold).frame(height: s(24))
                        }
                        .clipShape(RoundedRectangle(cornerRadius: s(7), style: .continuous))
                    }
                }
                .clipped()
            }
        }
        .overlay(symbol("arrow.right", 13, .white).shadow(color: .black.opacity(0.4), radius: s(2)))
    }

    /// Two, four, four, three, four.
    private var rakahs: some View {
        HStack(alignment: .bottom, spacing: s(6)) {
            ForEach(Array([2, 4, 4, 3, 4].enumerated()), id: \.offset) { index, count in
                VStack(spacing: s(3)) {
                    ForEach(0..<count, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: s(2.5), style: .continuous).fill(ink.opacity(0.85)).frame(width: s(18), height: s(8))
                    }
                    words("\(count)".localizedDigits, 9, .secondary)
                }
            }
        }
    }

    /// Today, in both calendars.
    private var dates: some View {
        HStack(spacing: s(9)) {
            leaf("moon.fill", day: Calendar(identifier: .islamicUmmAlQura).component(.day, from: Date()), color: ink)
            symbol("equal", 10, .secondary)
            leaf("sun.max.fill", day: Calendar(identifier: .gregorian).component(.day, from: Date()), color: SettingsTint.sky)
        }
    }

    private func leaf(_ name: String, day: Int, color: Color) -> some View {
        card(8, padding: 0) {
            VStack(spacing: 0) {
                symbol(name, 9, .white).frame(width: s(42), height: s(15)).background(color)
                words("\(day)".localizedDigits, 20, weight: .bold).frame(height: s(32))
            }
            .clipShape(RoundedRectangle(cornerRadius: s(8), style: .continuous))
        }
    }

    private var widgets: some View {
        HStack(spacing: s(8)) {
            ZStack {
                SettingsSkyPicture(prayer: "Maghrib", style: .pyramidsMosque, ground: 0.8, sunSize: s(6))
                words("2:10".localizedDigits, 13, .white, weight: .bold).shadow(color: .black.opacity(0.4), radius: s(2)).offset(y: -s(6))
            }
            .frame(width: s(48), height: s(48))
            .clipShape(RoundedRectangle(cornerRadius: s(12), style: .continuous))
            card(12, padding: 7) {
                VStack(alignment: .leading, spacing: s(6)) {
                    HStack(spacing: s(4)) { symbol("moon.stars.fill", 9); bar(26, 3.5, ink) }
                    bar(56, 3); bar(44, 3)
                }
                .frame(width: s(66), height: s(34), alignment: .leading)
            }
        }
    }

    private var watch: some View {
        ZStack {
            RoundedRectangle(cornerRadius: s(4), style: .continuous).fill(ink.opacity(0.45)).frame(width: s(26), height: s(68))
            RoundedRectangle(cornerRadius: s(13), style: .continuous).fill(Color(white: 0.16)).frame(width: s(44), height: s(52))
                .overlay(alignment: .trailing) { Capsule().fill(Color(white: 0.4)).frame(width: s(3), height: s(10)).offset(x: s(2), y: -s(8)) }
            Circle().stroke(Color.white.opacity(0.2), lineWidth: s(3.5)).frame(width: s(32), height: s(32))
            Circle().trim(from: 0, to: 0.68).stroke(tint, style: StrokeStyle(lineWidth: s(3.5), lineCap: .round)).rotationEffect(.degrees(-90))
                .frame(width: s(32), height: s(32))
            words("2:10".localizedDigits, 9, .white, weight: .bold).frame(width: s(24))
        }
    }
    #endif

    // MARK: Quran

    /// A line of sound, `played` of its bars lit.
    private func wave(_ count: Int, height: CGFloat, played: Int) -> some View {
        HStack(spacing: s(2)) {
            ForEach(0..<count, id: \.self) { index in
                let tall = 0.35 + 0.65 * abs(sin(Double(index) * 0.9) * cos(Double(index) * 0.37))
                Capsule().fill(index < played ? ink : quiet).frame(width: s(2.25), height: s(height * tall))
            }
        }
        .frame(height: s(height))
    }

    #if HAS_QURAN
    @ViewBuilder private var quran: some View {
        switch art {
        case .words: wordStudy
        case .readings: readings
        case .spacing: spacing
        case .latin: latin
        case .tajweed: tajweed
        case .testMode: hidden
        case .themes: themes
        case .listOrPages: listOrPages
        case .moving: moving
        case .gestures: gestures
        case .listen: listen
        case .reciters: reciters
        case .sunnah: friday
        case .planner: khatm
        case .similar: similar
        case .madds: madds
        case .khatmRings: khatmRings
        default: sharedAyah
        }
    }

    private static let ikhlas = QuranSample.ikhlas.split(separator: " ").map(String.init)
    private static let hamd = QuranSample.hamd.split(separator: " ").map(String.init)

    /// Al-Ikhlas 1 with its last word lit, and that word's root under it.
    private var wordStudy: some View {
        VStack(spacing: s(5)) {
            HStack(spacing: s(5)) {
                ForEach(Array(Self.ikhlas.enumerated()), id: \.offset) { index, word in
                    let lit = index == Self.ikhlas.count - 1
                    arabic(word, 19)
                        .foregroundColor(lit ? ink : .primary)
                        .padding(.horizontal, lit ? s(5) : 0)
                        .background(RoundedRectangle(cornerRadius: s(7), style: .continuous).fill(tint.opacity(lit ? 0.24 : 0)))
                }
            }
            HStack(spacing: s(4)) {
                ForEach(["أ", "ح", "د"], id: \.self) { letter in
                    words(letter, 11, ink, weight: .bold)
                        .frame(width: s(18), height: s(17))
                        .background(RoundedRectangle(cornerRadius: s(5), style: .continuous).fill(paper))
                }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .padding(.horizontal, s(6))
    }

    /// Al-Fatihah 4: four of the ten imams read the first with a long a (Asim, al-Kisai, Yaqub and Khalaf), six the
    /// second. A dot for each.
    private var readings: some View {
        HStack(spacing: s(8)) {
            reading("مَٰلِكِ", imams: 4, color: ink)
            reading("مَلِكِ", imams: 6, color: .orange)
        }
        .frame(maxWidth: s(170))
        .padding(.horizontal, s(8))
    }

    private func reading(_ word: String, imams: Int, color: Color) -> some View {
        VStack(spacing: s(5)) {
            arabic(word, 21).foregroundColor(color)
            HStack(spacing: s(3)) {
                ForEach(0..<imams, id: \.self) { _ in Circle().fill(color).frame(width: s(5), height: s(5)) }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: s(54))
        .background(RoundedRectangle(cornerRadius: s(9), style: .continuous).fill(paper))
    }

    /// A word as it is written, and as Arabic Beginner Mode spaces it.
    private var spacing: some View {
        let word = Self.hamd.first ?? ""
        return HStack(spacing: s(8)) {
            arabic(word, 18).foregroundColor(.secondary)
            symbol("arrow.left", 9)
            card(8, padding: 5) { arabic(word.beginnerSpaced, 23).foregroundColor(ink).padding(.horizontal, s(3)) }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .padding(.horizontal, s(7))
    }

    private var latin: some View {
        VStack(spacing: s(3)) {
            arabic(Self.hamd.prefix(2).joined(separator: " "), 23)
            words(QuranSample.hamdInLatin, 12.5, ink)
        }
        .padding(.horizontal, s(8))
    }

    /// The basmala as the reader paints it, with every rule showing, over the rules' own colors.
    private var tajweed: some View {
        VStack(spacing: s(6)) {
            Group {
                if let painted = TajweedStore.legendExamples.attributedText(surah: 1, ayah: 1, text: QuranSample.basmala, removeArabicDots: false) {
                    Text(painted)
                } else {
                    Text(verbatim: QuranSample.basmala)
                }
            }
            .font(Font.arabic(Settings.hafsUthmaniFontName, size: s(20)))
            .arabicFontDesign(custom: true)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .environment(\.layoutDirection, .rightToLeft)
            HStack(spacing: s(5)) {
                ForEach([TajweedLegendCategory.lamShamsiyah, .generalGhunnah, .qalqalah, .tafkhim, .maddNatural, .maddSeparated]) { rule in
                    let picked = rule == .maddNatural
                    Circle().fill(rule.color).frame(width: s(12), height: s(12))
                        .overlay(Circle().strokeBorder(picked ? Color.primary : .clear, lineWidth: s(1.5)).padding(-s(2.5)))
                        .overlay { if picked { symbol("eyedropper.halffull", 13, .primary).offset(x: s(7), y: -s(8)) } }
                }
            }
        }
        .padding(.horizontal, s(8))
    }

    /// The text put away, and the one ayah tapped.
    private var hidden: some View {
        VStack(spacing: s(6)) {
            veil
            arabic(QuranSample.samad, 18)
                .frame(maxWidth: .infinity)
                .frame(height: s(25))
                .background(RoundedRectangle(cornerRadius: s(6), style: .continuous).fill(paper))
                .overlay(RoundedRectangle(cornerRadius: s(6), style: .continuous).strokeBorder(ink, lineWidth: s(1.5)))
                .overlay(alignment: .bottomLeading) { symbol("hand.tap.fill", 15).offset(x: s(7), y: s(9)) }
            veil
        }
        .frame(maxWidth: s(150))
        .padding(.horizontal, s(12))
    }

    private var veil: some View {
        RoundedRectangle(cornerRadius: s(4), style: .continuous).fill(Color.primary.opacity(0.13)).frame(height: s(9))
    }

    /// Three passages, each in the color of what it speaks about.
    private var themes: some View {
        VStack(spacing: s(3)) {
            ForEach(Array([ThemeWashColor.signs, .stories, .afterlife].enumerated()), id: \.offset) { index, theme in
                HStack(spacing: s(5)) {
                    symbol(theme.symbol, 8, theme.color)
                    Spacer(minLength: 0)
                    bar([84, 64, 74][index], 4, .primary.opacity(0.5))
                }
                .padding(.horizontal, s(8))
                .frame(height: s(17))
                .background(theme.color.opacity(scheme == .dark ? 0.36 : 0.26))
            }
        }
        .background(paper)
        .clipShape(RoundedRectangle(cornerRadius: s(7), style: .continuous))
        .frame(maxWidth: s(150))
        .padding(.horizontal, s(10))
    }

    private var listOrPages: some View {
        HStack(spacing: s(8)) {
            card(6, padding: 5) {
                VStack(spacing: s(6)) {
                    ForEach([34, 26, 30], id: \.self) { width in
                        VStack(spacing: s(2.5)) {
                            bar(CGFloat(width), 3.5, .primary.opacity(0.6)).frame(maxWidth: .infinity, alignment: .trailing)
                            bar(CGFloat(width) - 6, 2).frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                .frame(width: s(42), height: s(42))
            }
            symbol("arrow.left.arrow.right", 10)
            card(6, padding: 4) {
                VStack(spacing: s(3.5)) {
                    RoundedRectangle(cornerRadius: s(2), style: .continuous).fill(ink.opacity(0.35)).frame(height: s(6))
                    ForEach(0..<5, id: \.self) { _ in bar(nil, 2.75, .primary.opacity(0.55)) }
                }
                .padding(s(4))
                .overlay(RoundedRectangle(cornerRadius: s(3), style: .continuous).strokeBorder(ink, lineWidth: s(1.25)))
                .frame(width: s(42), height: s(44))
            }
        }
    }

    /// The surah between its neighbors, and the slider through the pages.
    private var moving: some View {
        VStack(spacing: s(9)) {
            HStack(spacing: s(6)) {
                disc(22) { symbol("chevron.left", 9) }
                card(11, padding: 5) { words(QuranData.shared.surah(1)?.nameTransliteration ?? "Al-Fatihah", 11).padding(.horizontal, s(7)) }
                disc(22) { symbol("chevron.right", 9) }
            }
            ZStack(alignment: .leading) {
                bar(110, 4, ink.opacity(0.3))
                bar(42, 4, ink)
                Circle().fill(paper).frame(width: s(12), height: s(12)).overlay(Circle().strokeBorder(ink, lineWidth: s(2))).offset(x: s(36))
            }
        }
    }

    /// Once, twice, and held.
    private var gestures: some View {
        HStack(spacing: s(16)) {
            ForEach(0..<3, id: \.self) { index in
                VStack(spacing: s(6)) {
                    symbol("hand.tap.fill", 23)
                    HStack(spacing: s(3)) {
                        if index == 2 {
                            bar(20, 5, ink)
                        } else {
                            ForEach(0...index, id: \.self) { _ in Circle().fill(ink).frame(width: s(5), height: s(5)) }
                        }
                    }
                }
            }
        }
    }

    private var listen: some View {
        HStack(spacing: s(9)) {
            disc(34, filled: true) { symbol("play.fill", 14, onInk) }
            wave(19, height: 34, played: 8)
        }
    }

    private var reciters: some View {
        HStack(spacing: -s(5)) {
            disc(34) { symbol("person.fill", 14) }
            disc(46, filled: true) { symbol("headphones", 20, onInk) }.zIndex(1)
            disc(34) { symbol("person.fill", 14) }
        }
        .overlay(alignment: .bottomTrailing) { symbol("arrow.down.circle.fill", 15).background(Circle().fill(paper)).offset(x: s(4), y: s(2)) }
    }

    /// Al-Kahf, on Friday.
    private var friday: some View {
        let days = Calendar.current.veryShortStandaloneWeekdaySymbols
        return VStack(spacing: s(7)) {
            card(9, padding: 5) {
                HStack(spacing: s(5)) {
                    symbol("bell.badge.fill", 11)
                    words(QuranData.shared.surah(18)?.nameTransliteration ?? "Al-Kahf", 11)
                }
                .padding(.horizontal, s(4))
            }
            HStack(spacing: s(3)) {
                ForEach(days.indices, id: \.self) { day in
                    let on = day == 5
                    words(days[day], 9, on ? onInk : .secondary)
                        .frame(width: s(17), height: s(20))
                        .background(RoundedRectangle(cornerRadius: s(5), style: .continuous).fill(on ? ink : paper))
                }
            }
        }
    }

    /// Thirty ajza, twelve of them read, and today's part.
    private var khatm: some View {
        HStack(spacing: s(13)) {
            ZStack {
                ForEach(0..<30, id: \.self) { part in
                    Capsule().fill(part < 12 ? ink : ink.opacity(0.22)).frame(width: s(3), height: s(8))
                        .offset(y: -s(23)).rotationEffect(.degrees(Double(part) * 12 + 6))
                }
                words("12".localizedDigits, 14, weight: .bold)
            }
            .frame(width: s(54), height: s(54))
            VStack(alignment: .leading, spacing: s(7)) {
                ForEach(0..<3, id: \.self) { row in
                    HStack(spacing: s(5)) {
                        symbol(row < 2 ? "checkmark.circle.fill" : "circle", 11)
                        bar([38, 28, 34][row], 4)
                    }
                }
            }
        }
    }

    /// The first four surahs, their rings filled as far as they are read.
    private var khatmRings: some View {
        HStack(spacing: s(6)) {
            ForEach(1..<5, id: \.self) { number in
                KhatmRing(fraction: [1, 0.6, 0.25, 0][number - 1], color: ink, size: s(30), lineWidth: s(3.5)) {
                    words("\(number)".localizedDigits, 12, number == 1 ? onInk : ink, weight: .bold)
                }
                .background { Circle().fill(number == 1 ? ink : paper) }
            }
        }
    }

    /// Two ayahs that share a phrase.
    private var similar: some View {
        VStack(spacing: s(12)) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: s(4)) {
                    bar(row == 0 ? 20 : 34, 5)
                    bar(44, 9, ink)
                    bar(row == 0 ? 36 : 22, 5)
                }
                .padding(.horizontal, s(8))
                .frame(height: s(21))
                .background(RoundedRectangle(cornerRadius: s(7), style: .continuous).fill(paper))
            }
        }
        .overlay(Line(vertical: true).stroke(ink, style: StrokeStyle(lineWidth: s(1.75), lineCap: .round, dash: [s(2), s(3)])).frame(width: s(2), height: s(20)))
    }

    /// Two counts, four, six.
    private var madds: some View {
        VStack(alignment: .leading, spacing: s(6)) {
            ForEach([2, 4, 6], id: \.self) { counts in
                HStack(spacing: s(3)) {
                    words("\(counts)".localizedDigits, 10, ink, weight: .bold).frame(width: s(12))
                    ForEach(0..<counts, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: s(3), style: .continuous).fill(ink.opacity(0.35 + Double(counts) * 0.1)).frame(width: s(15), height: s(11))
                    }
                }
            }
        }
    }

    private var sharedAyah: some View {
        arabic(QuranSample.samad, 19)
            .foregroundColor(.white)
            .padding(.horizontal, s(14))
            .frame(height: s(50))
            .background(RoundedRectangle(cornerRadius: s(11), style: .continuous).fill(LinearGradient(colors: [tint, tint.opacity(0.62)], startPoint: .topLeading, endPoint: .bottomTrailing)))
            .background(RoundedRectangle(cornerRadius: s(11), style: .continuous).fill(Color.black))
            .overlay(alignment: .bottomTrailing) { disc(23) { symbol("square.and.arrow.up", 10) }.offset(x: s(9), y: s(6)) }
    }
    #endif

    // MARK: Hadith

    @ViewBuilder private var narration: some View {
        switch art {
        case .chain: chain
        case .grades: grades
        case .books: books
        case .hadith: hadith
        case .languages: languages
        case .allahRed: inRed
        case .textSize: sizes
        case .crossLanguage: bothLit
        default: kept
        }
    }

    /// From the book back to the Prophet ﷺ, a narrator at a time.
    private var chain: some View {
        ZStack {
            Capsule().fill(ink.opacity(0.45)).frame(height: s(2.5)).padding(.horizontal, s(12))
            HStack(spacing: 0) {
                disc(22) { symbol("book.closed.fill", 11) }
                ForEach(0..<3, id: \.self) { _ in
                    Spacer(minLength: 0)
                    disc(22) { symbol("person.fill", 10) }
                }
                Spacer(minLength: 0)
                Text(verbatim: "ﷺ").font(.system(size: s(21))).foregroundColor(onInk)
                    .frame(width: s(34), height: s(34)).background(Circle().fill(ink))
            }
        }
        .frame(maxWidth: s(180))
        .padding(.horizontal, s(8))
    }

    private var grades: some View {
        HStack(spacing: s(6)) {
            #if HAS_HADITH
            ForEach([HadithVerdictTier.sahih, .hasan, .daif], id: \.rawValue) { grade in
                VStack(spacing: s(5)) {
                    symbol(grade == .daif ? "xmark.seal.fill" : "checkmark.seal.fill", 21, grade.color)
                    words(grade.title, 10)
                }
                .frame(maxWidth: .infinity)
                .frame(height: s(52))
                .background(RoundedRectangle(cornerRadius: s(8), style: .continuous).fill(paper))
            }
            #endif
        }
        .frame(maxWidth: s(170))
        .padding(.horizontal, s(8))
    }

    private var books: some View {
        HStack(alignment: .bottom, spacing: s(3)) {
            ForEach(Array([44, 38, 48, 41, 46, 36, 43].enumerated()), id: \.offset) { index, tall in
                let out = index == 2
                RoundedRectangle(cornerRadius: s(2.5), style: .continuous)
                    .fill(out ? ink : ink.opacity([0.5, 0.32, 1, 0.42, 0.6, 0.35, 0.5][index]))
                    .frame(width: s(14), height: s(CGFloat(tall)))
                    .overlay(alignment: .top) { bar(8, 2, paper.opacity(0.85)).padding(.top, s(7)) }
                    .overlay(alignment: .bottom) { bar(8, 2, paper.opacity(0.85)).padding(.bottom, s(6)) }
                    .offset(y: out ? -s(5) : 0)
            }
        }
        .padding(.bottom, s(3))
        .overlay(alignment: .bottom) { bar(132, 3, .primary.opacity(0.4)) }
    }

    /// A narration's own row: its number, the Arabic, the narrator and the English, its grade.
    private var hadith: some View {
        card(9, padding: 7) {
            VStack(spacing: s(5)) {
                HStack {
                    words("13".localizedDigits, 8.5, ink, weight: .bold).padding(.horizontal, s(6)).padding(.vertical, s(2.5)).background(Capsule().fill(tint.opacity(0.2)))
                    Spacer(minLength: 0)
                    symbol("checkmark.seal.fill", 10)
                }
                bar(92, 4.5, .primary.opacity(0.6)).frame(maxWidth: .infinity, alignment: .trailing)
                bar(48, 3.5, ink.opacity(0.7)).frame(maxWidth: .infinity, alignment: .leading)
                bar(104, 3.5).frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(width: s(122))
        }
    }

    private var languages: some View {
        HStack(spacing: s(8)) {
            ForEach(Array(["ع", "A"].enumerated()), id: \.offset) { index, letter in
                VStack(spacing: s(4)) {
                    words(letter, 21, index == 0 ? ink : .secondary, weight: .bold).frame(height: s(26))
                    symbol(index == 0 ? "checkmark.circle.fill" : "circle", 12)
                }
                .frame(width: s(56), height: s(52))
                .background(RoundedRectangle(cornerRadius: s(9), style: .continuous).fill(paper))
                .overlay(RoundedRectangle(cornerRadius: s(9), style: .continuous).strokeBorder(index == 0 ? ink : .clear, lineWidth: s(1.5)))
            }
        }
    }

    private var inRed: some View {
        VStack(spacing: s(7)) {
            HStack(spacing: s(5)) { bar(34, 4.5, .primary.opacity(0.5)); arabic("ٱللَّه", 22).foregroundColor(.red); bar(40, 4.5, .primary.opacity(0.5)) }
            HStack(spacing: s(5)) { bar(40, 4); words("Allah", 12, .red, weight: .bold); bar(28, 4) }
        }
    }

    private var sizes: some View {
        HStack(alignment: .lastTextBaseline, spacing: s(13)) {
            ForEach(Array([15, 23, 32, 43].enumerated()), id: \.offset) { index, size in
                Text(verbatim: "ع").font(.system(size: s(CGFloat(size)), weight: .bold)).foregroundColor(ink.opacity(0.4 + Double(index) * 0.2))
            }
        }
        .offset(y: -s(6))
    }

    /// A word found in one language, lit in the other.
    private var bothLit: some View {
        VStack(spacing: s(6)) {
            HStack(spacing: s(5)) { bar(30, 4.5, .primary.opacity(0.45)); lit { arabic("رَحۡمَة", 17) }; bar(28, 4.5, .primary.opacity(0.45)) }
            HStack(spacing: s(5)) { bar(26, 4); lit { words("mercy", 12) }; bar(36, 4) }
        }
    }

    private func lit<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content().padding(.horizontal, s(5)).padding(.vertical, s(1.5))
            .background(RoundedRectangle(cornerRadius: s(5), style: .continuous).fill(Color.yellow.opacity(scheme == .dark ? 0.45 : 0.6)))
    }

    private var kept: some View {
        HStack(spacing: s(8)) {
            ForEach(["bookmark.fill", "note.text", "star.fill"], id: \.self) { name in
                symbol(name, 19)
                    .frame(width: s(38), height: s(44))
                    .background(RoundedRectangle(cornerRadius: s(9), style: .continuous).fill(paper))
            }
        }
    }

    // MARK: Islam

    @ViewBuilder private var islam: some View {
        switch art {
        case .startHere: steps
        case .library: library
        case .favorites: starred
        case .pillars: pillars
        case .letters: letters
        case .tasbih: beads
        case .beautifulNames: name
        case .course: quiz
        case .askAI: answer
        case .inheritance: estate
        case .zakah: fortieth
        case .mosques: mosques
        case .hajj: site(.hajj)
        default: faces
        }
    }

    private var steps: some View {
        ZStack {
            Capsule().fill(ink.opacity(0.35)).frame(height: s(3)).padding(.horizontal, s(14))
            HStack(spacing: 0) {
                ForEach(0..<4, id: \.self) { step in
                    if step > 0 { Spacer(minLength: 0) }
                    disc(step == 3 ? 32 : 25, filled: step < 2 || step == 3) {
                        if step < 2 { symbol("checkmark", 11, onInk) } else if step == 2 { words("3".localizedDigits, 12, ink, weight: .bold) } else { symbol("flag.fill", 13, onInk) }
                    }
                }
            }
        }
        .frame(maxWidth: s(160))
        .padding(.horizontal, s(10))
    }

    private var library: some View {
        VStack(spacing: s(5)) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: s(5)) {
                    ForEach(0..<4, id: \.self) { column in
                        symbol(Self.shelf[row * 4 + column], 12)
                            .frame(width: s(29), height: s(25))
                            .background(RoundedRectangle(cornerRadius: s(7), style: .continuous).fill(paper))
                    }
                }
            }
        }
    }
    private static let shelf = ["book.fill", "moon.stars.fill", "building.columns.fill", "heart.fill", "play.fill", "bookmark.fill", "calendar", "magnifyingglass"]

    private var starred: some View {
        HStack(spacing: s(7)) {
            ForEach(Array(["book.fill", "heart.fill", "building.columns.fill"].enumerated()), id: \.offset) { index, name in
                let on = index == 1
                symbol(name, on ? 19 : 15, on ? ink : .secondary)
                    .frame(width: s(on ? 46 : 38), height: s(on ? 50 : 42))
                    .background(RoundedRectangle(cornerRadius: s(10), style: .continuous).fill(paper))
                    .overlay(alignment: .topTrailing) { if on { symbol("star.fill", 14, .yellow).shadow(color: .black.opacity(0.25), radius: s(1.5)).offset(x: s(5), y: -s(4)) } }
            }
        }
    }

    /// Five, under one roof.
    private var pillars: some View {
        VStack(spacing: s(3)) {
            Roof().fill(ink).frame(width: s(112), height: s(13))
            HStack(spacing: s(12)) {
                ForEach(0..<5, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: s(2), style: .continuous).fill(ink.opacity(0.7)).frame(width: s(10), height: s(29))
                }
            }
            RoundedRectangle(cornerRadius: s(2), style: .continuous).fill(ink).frame(width: s(116), height: s(5))
        }
    }

    private var letters: some View {
        HStack(spacing: s(6)) {
            ForEach(Array(["ا", "ب", "ت"].enumerated()), id: \.offset) { index, letter in
                let on = index == 1
                arabic(letter, 25).foregroundColor(on ? ink : .primary)
                    .frame(width: s(38), height: s(44))
                    .background(RoundedRectangle(cornerRadius: s(9), style: .continuous).fill(paper))
                    .overlay(RoundedRectangle(cornerRadius: s(9), style: .continuous).strokeBorder(on ? ink : .clear, lineWidth: s(1.5)))
                    .overlay(alignment: .bottom) { if on { symbol("speaker.wave.2.fill", 9).padding(s(3)).background(Capsule().fill(paper)).offset(y: s(7)) } }
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
    }

    /// Thirty-three beads, twelve counted.
    private var beads: some View {
        HStack(spacing: s(12)) {
            ZStack {
                ForEach(0..<33, id: \.self) { bead in
                    Circle().fill(bead < 12 ? ink : ink.opacity(0.28)).frame(width: s(4.75), height: s(4.75))
                        .offset(y: -s(26)).rotationEffect(.degrees(Double(bead) * 360 / 33))
                }
                words("12".localizedDigits, 16, weight: .bold)
            }
            .frame(width: s(58), height: s(58))
            arabic("سُبۡحَانَ ٱللَّهِ", 17).foregroundColor(ink)
        }
        .padding(.horizontal, s(6))
    }

    private var name: some View {
        ZStack {
            ForEach(0..<2, id: \.self) { turn in
                RoundedRectangle(cornerRadius: s(6), style: .continuous).fill(ink.opacity(0.13))
                    .overlay(RoundedRectangle(cornerRadius: s(6), style: .continuous).strokeBorder(ink.opacity(0.45), lineWidth: s(1.25)))
                    .frame(width: s(46), height: s(46)).rotationEffect(.degrees(Double(turn) * 45))
            }
            arabic("ٱلرَّحۡمَٰنُ", 19).foregroundColor(ink)
        }
    }

    private var quiz: some View {
        HStack(spacing: s(11)) {
            disc(38, filled: true) { symbol("graduationcap.fill", 16, onInk) }
            VStack(alignment: .leading, spacing: s(4)) {
                ForEach(0..<3, id: \.self) { choice in
                    let right = choice == 1
                    HStack(spacing: s(5)) {
                        symbol(right ? "checkmark.circle.fill" : "circle", 10, right ? ink : .secondary)
                        bar([44, 34, 40][choice], 4, right ? ink : nil)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, s(5))
                    .frame(width: s(78), height: s(16))
                    .background(RoundedRectangle(cornerRadius: s(5), style: .continuous).fill(paper))
                }
            }
        }
    }

    /// A question, and an answer with its sources.
    private var answer: some View {
        VStack(spacing: s(5)) {
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                bar(48, 4, onInk.opacity(0.9)).padding(.horizontal, s(8)).frame(height: s(16)).background(Capsule().fill(ink))
            }
            card(9, padding: 6) {
                HStack(alignment: .top, spacing: s(6)) {
                    symbol("sparkles", 12)
                    VStack(alignment: .leading, spacing: s(4)) {
                        bar(74, 3.5); bar(60, 3.5)
                        HStack(spacing: s(3)) {
                            ForEach([1, 2], id: \.self) { source in
                                words("\(source)".localizedDigits, 7, ink, weight: .bold).frame(width: s(14), height: s(10)).background(Capsule().fill(tint.opacity(0.22)))
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: s(130))
    }

    /// A wife, a mother and a son: an eighth, a sixth, and the rest.
    private var estate: some View {
        let shares: [(from: Double, to: Double, name: String)] = [(0, 3, "1/8"), (3, 7, "1/6"), (7, 24, "17/24")]
        return HStack(spacing: s(13)) {
            ZStack {
                ForEach(Array(shares.enumerated()), id: \.offset) { index, share in
                    Circle().trim(from: share.from / 24 + 0.008, to: share.to / 24 - 0.008)
                        .stroke(ink.opacity([1, 0.6, 0.3][index]), lineWidth: s(12)).rotationEffect(.degrees(-90))
                }
            }
            .frame(width: s(42), height: s(42))
            VStack(alignment: .leading, spacing: s(4)) {
                ForEach(Array(shares.enumerated()), id: \.offset) { index, share in
                    HStack(spacing: s(5)) {
                        Circle().fill(ink.opacity([1, 0.6, 0.3][index])).frame(width: s(7), height: s(7))
                        words(share.name.localizedDigits, 11)
                    }
                }
            }
        }
    }

    /// One coin in forty.
    private var fortieth: some View {
        HStack(spacing: s(10)) {
            VStack(spacing: s(3)) {
                ForEach(0..<4, id: \.self) { row in
                    HStack(spacing: s(3)) {
                        ForEach(0..<10, id: \.self) { column in
                            Circle().fill(row == 0 && column == 0 ? ink : ink.opacity(0.24)).frame(width: s(6.5), height: s(6.5))
                        }
                    }
                }
            }
            words("2.5%".localizedDigits, 15, ink, weight: .bold)
        }
        .padding(.horizontal, s(5))
    }

    private var mosques: some View {
        HStack(spacing: s(1.5)) {
            ForEach(HolySite.mosques) { site($0) }
        }
    }

    private func site(_ site: HolySite) -> some View {
        Color.clear.overlay(SitePicture.whole(site).resizable().scaledToFill()).clipped()
    }

    /// One word in four hands.
    private var faces: some View {
        HStack(spacing: s(5)) {
            ForEach([Settings.hafsUthmaniFontName, Settings.indopakFontName, Settings.hijaziFontName, Settings.kufiFontName], id: \.self) { face in
                arabic("بسم", 17, face: face)
                    .frame(width: s(33), height: s(42))
                    .background(RoundedRectangle(cornerRadius: s(8), style: .continuous).fill(paper))
            }
        }
    }

    // MARK: The app

    @ViewBuilder private var app: some View {
        switch art {
        case .search: search
        case .menu: menu
        case .simple: lessOnScreen
        case .aboutYou: you
        case .appThemes: pages
        case .icloud: devices
        case .stats: chart
        case .questions: question
        case .tips: tipLines
        case .multicolor: tabs
        case .carPlay: carPlay
        default: again
        }
    }

    /// Every tab in its own color.
    private var tabs: some View {
        HStack(spacing: s(5)) {
            ForEach(Array(Self.tabColors.enumerated()), id: \.offset) { _, tab in
                RoundedRectangle(cornerRadius: s(9), style: .continuous)
                    .fill(LinearGradient(colors: [tab.color, tab.color.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                    .frame(width: s(31), height: s(44))
                    .overlay(symbol(tab.symbol, 14, .white))
            }
        }
    }
    private static let tabColors: [(symbol: String, color: Color)] = [
        (NewerSymbol.named("sun.horizon.fill"), SettingsTint.prayer), ("book.fill", SettingsTint.quran),
        ("books.vertical.fill", SettingsTint.hadith), ("moon.stars.fill", SettingsTint.islam),
    ]

    /// The car's own screen: its apps down the side, and the recitation playing.
    private var carPlay: some View {
        card(10, padding: 7) {
            HStack(spacing: s(8)) {
                VStack(spacing: s(5)) {
                    ForEach(0..<3, id: \.self) { app in
                        RoundedRectangle(cornerRadius: s(3), style: .continuous)
                            .fill(app == 0 ? ink : quiet)
                            .frame(width: s(10), height: s(10))
                    }
                }
                bar(1.5, 38, Color.primary.opacity(0.12))
                disc(28, filled: true) { symbol("play.fill", 11, onInk) }
                VStack(alignment: .leading, spacing: s(6)) {
                    wave(11, height: 18, played: 5)
                    ZStack(alignment: .leading) { bar(44, 4, ink.opacity(0.3)); bar(19, 4, ink) }
                }
            }
        }
    }

    private var search: some View {
        VStack(spacing: s(6)) {
            card(11, padding: 6) {
                HStack(spacing: s(5)) {
                    symbol("magnifyingglass", 10, .secondary)
                    bar(32, 4.5, .primary.opacity(0.6))
                    Capsule().fill(ink).frame(width: s(1.75), height: s(12))
                    Spacer(minLength: 0)
                }
                .frame(width: s(120))
            }
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: s(4)) {
                    bar(row == 0 ? 26 : 48, 4)
                    bar(32, 8, .yellow.opacity(scheme == .dark ? 0.6 : 0.8))
                    bar(row == 0 ? 50 : 28, 4)
                }
            }
        }
    }

    private var menu: some View {
        HStack(alignment: .top, spacing: s(7)) {
            disc(26, filled: true) { symbol("ellipsis", 12, onInk) }
            card(9, padding: 7) {
                VStack(alignment: .leading, spacing: s(6)) {
                    ForEach(Array(["bookmark.fill", "note.text", "square.and.arrow.up"].enumerated()), id: \.offset) { index, name in
                        HStack(spacing: s(6)) { symbol(name, 9).frame(width: s(12)); bar([42, 34, 50][index], 4) }
                    }
                }
                .frame(width: s(74), alignment: .leading)
            }
        }
    }

    /// The same screen, before and after.
    private var lessOnScreen: some View {
        HStack(spacing: s(10)) {
            phone { VStack(spacing: s(2.5)) { ForEach(0..<7, id: \.self) { row in HStack(spacing: s(2)) { bar(row % 2 == 0 ? 9 : 14, 3.5, ink.opacity(0.5)); bar(row % 2 == 0 ? 13 : 8, 3.5) } } } }
            symbol("arrow.right", 11)
            phone { VStack(spacing: s(5)) { ForEach(0..<3, id: \.self) { _ in RoundedRectangle(cornerRadius: s(3), style: .continuous).fill(ink.opacity(0.45)).frame(width: s(25), height: s(10)) } } }
        }
    }

    private func phone<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content().frame(width: s(34), height: s(54))
            .background(RoundedRectangle(cornerRadius: s(8), style: .continuous).fill(paper))
            .overlay(RoundedRectangle(cornerRadius: s(8), style: .continuous).strokeBorder(Color.primary.opacity(0.4), lineWidth: s(1.5)))
    }

    /// About You's four, by their own symbols.
    private var you: some View {
        HStack(spacing: s(6)) {
            ForEach(Array(["house.fill", "heart.fill", "leaf.fill", "book.fill"].enumerated()), id: \.offset) { index, name in
                disc(index == 2 ? 36 : 28, filled: index == 2) { symbol(name, index == 2 ? 16 : 12, index == 2 ? onInk : nil) }
            }
        }
    }

    /// Light, Sepia, Gray and Dark, in their own colors.
    private var pages: some View {
        HStack(spacing: s(6)) {
            ForEach(["light", "sepia", "gray", "dark"], id: \.self) { theme in
                let dark = theme == "gray" || theme == "dark"
                let colors = Settings.readingThemeColors(theme) ?? (ground: dark ? Color.black : Color(white: 0.95), row: dark ? Color(white: 0.12) : .white)
                VStack(spacing: s(4)) {
                    bar(14, 3, dark ? .white.opacity(0.7) : .black.opacity(0.6))
                    ForEach(0..<2, id: \.self) { row in
                        RoundedRectangle(cornerRadius: s(3), style: .continuous).fill(colors.row).frame(height: s(14))
                            .overlay(alignment: .leading) { bar(row == 0 ? 15 : 10, 3, (dark ? Color.white : .black).opacity(0.45)).padding(.leading, s(4)) }
                    }
                }
                .padding(s(4))
                .frame(width: s(31), height: s(50))
                .background(RoundedRectangle(cornerRadius: s(7), style: .continuous).fill(colors.ground))
                .overlay(RoundedRectangle(cornerRadius: s(7), style: .continuous).strokeBorder(Color.primary.opacity(0.2), lineWidth: 0.75))
            }
        }
    }

    private var devices: some View {
        HStack(spacing: s(7)) {
            symbol("iphone", 26)
            Line().stroke(ink.opacity(0.7), style: StrokeStyle(lineWidth: s(1.75), lineCap: .round, dash: [s(2), s(4)])).frame(width: s(15), height: s(2))
            symbol("icloud.fill", 30)
            Line().stroke(ink.opacity(0.7), style: StrokeStyle(lineWidth: s(1.75), lineCap: .round, dash: [s(2), s(4)])).frame(width: s(15), height: s(2))
            symbol("laptopcomputer", 26)
        }
    }

    private var chart: some View {
        HStack(alignment: .bottom, spacing: s(5)) {
            ForEach(Array([18, 27, 22, 36, 30, 48, 40].enumerated()), id: \.offset) { index, tall in
                RoundedRectangle(cornerRadius: s(3), style: .continuous).fill(index == 5 ? ink : ink.opacity(0.4)).frame(width: s(12), height: s(CGFloat(tall)))
            }
        }
        .padding(.bottom, s(3))
        .overlay(alignment: .bottom) { bar(122, 2, .primary.opacity(0.35)) }
    }

    private var question: some View {
        HStack(spacing: s(9)) {
            disc(38, filled: true) { words("?", 22, onInk, weight: .bold) }
            VStack(alignment: .leading, spacing: s(5)) {
                ForEach(0..<2, id: \.self) { row in
                    HStack(spacing: s(5)) { bar(row == 0 ? 48 : 38, 4); Spacer(minLength: 0); symbol("chevron.right", 8) }
                        .padding(.horizontal, s(8)).frame(width: s(80), height: s(22))
                        .background(Capsule().fill(paper))
                }
            }
        }
    }

    private var tipLines: some View {
        HStack(spacing: s(12)) {
            symbol("lightbulb.fill", 32)
            VStack(alignment: .leading, spacing: s(7)) {
                ForEach([56, 44, 62], id: \.self) { width in
                    HStack(spacing: s(5)) { Circle().fill(ink).frame(width: s(5), height: s(5)); bar(CGFloat(width), 4) }
                }
            }
        }
    }

    private var again: some View {
        HStack(alignment: .top, spacing: s(7)) {
            disc(26) { symbol("ellipsis", 12) }
            card(9, padding: 6) {
                VStack(alignment: .leading, spacing: s(5)) {
                    HStack(spacing: s(6)) { symbol("graduationcap.fill", 11, onInk); bar(40, 4.5, onInk.opacity(0.9)); Spacer(minLength: 0) }
                        .padding(.horizontal, s(6)).frame(height: s(19))
                        .background(RoundedRectangle(cornerRadius: s(6), style: .continuous).fill(ink))
                    HStack(spacing: s(6)) { symbol("info.circle.fill", 10, .secondary); bar(34, 4) }.padding(.horizontal, s(6)).frame(height: s(14))
                }
                .frame(width: s(82))
            }
        }
    }
}

#if HAS_QURAN
/// The ayahs the pictures write. Here and not read from the Quran's own file, which a new reader's first launch may not
/// have opened yet when the welcome shows them; `FeaturePictureTests` holds them to it, letter for letter.
enum QuranSample {
    /// Al-Fatihah 1 and 2, al-Ikhlas 1 and 2.
    static let basmala = "بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ"
    static let hamd = "ٱلۡحَمۡدُ لِلَّهِ رَبِّ ٱلۡعَٰلَمِينَ"
    static let ikhlas = "قُلۡ هُوَ ٱللَّهُ أَحَدٌ"
    static let samad = "ٱللَّهُ ٱلصَّمَدُ"
    /// The first two words of al-Fatihah 2.
    static let hamdInLatin = "Al-ḥamdu li-llāhi"
}
#endif

// MARK: - Shapes

private struct Line: Shape {
    var vertical = false
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: vertical ? CGPoint(x: rect.midX, y: rect.minY) : CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: vertical ? CGPoint(x: rect.midX, y: rect.maxY) : CGPoint(x: rect.maxX, y: rect.midY))
        }
    }
}

private struct Roof: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

/// The four corners of a viewfinder.
private struct Finder: Shape {
    let arm: CGFloat
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for (x, y, dx, dy) in [(rect.minX, rect.minY, arm, arm), (rect.maxX, rect.minY, -arm, arm),
                               (rect.minX, rect.maxY, arm, -arm), (rect.maxX, rect.maxY, -arm, -arm)] {
            path.move(to: CGPoint(x: x + dx, y: y))
            path.addLine(to: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: x, y: y + dy))
        }
        return path
    }
}
#endif
