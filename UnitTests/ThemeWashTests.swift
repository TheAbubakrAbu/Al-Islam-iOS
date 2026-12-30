import SwiftUI
import XCTest
@testable import iPhone

/// The theme washes (`ThemeWashColor.washPaint`), measured the way the 2026-10-10 rework was: in OKLab,
/// where equal distances look equal. Abu's report was both halves of the problem at once ("if its too
/// strong its too strong but if its too weak then i cant differentiate yellow and green"), so these pin
/// both: no two of the seven washes may sit close enough to be mistaken for each other, on every page
/// the reader can show, and none may get heavy. The old opacity washes failed the first with a closest
/// pair 0.013 apart on white and on black.
final class ThemeWashTests: XCTestCase {
    private typealias Lab = (L: Double, a: Double, b: Double)

    private let white = WashRGB(r: 1, g: 1, b: 1)
    private let black = WashRGB(r: 0, g: 0, b: 0)
    private let sepia = WashRGB(r: 0.90, g: 0.83, b: 0.69)
    private let sepiaRow = WashRGB(r: 0.93, g: 0.90, b: 0.82)
    private let gray = WashRGB(r: 0.13, g: 0.13, b: 0.14)
    private let darkRow = WashRGB(r: 28 / 255, g: 28 / 255, b: 30 / 255)

    /// The wash as it lands on `ground`: its paint laid at `washOpacity`, as Core Graphics blends it.
    private func landed(_ color: ThemeWashColor, on ground: WashRGB, dark: Bool, increaseContrast: Bool = false) -> Lab {
        let paint = color.washPaint(dark: dark, ground: dark ? nil : ground, increaseContrast: increaseContrast)
        let alpha = ThemeWashColor.washOpacity
        return WashOKLab.lab(WashRGB(r: paint.r * alpha + ground.r * (1 - alpha),
                                     g: paint.g * alpha + ground.g * (1 - alpha),
                                     b: paint.b * alpha + ground.b * (1 - alpha)))
    }

    private func distance(_ x: Lab, _ y: Lab) -> Double {
        ((x.L - y.L) * (x.L - y.L) + (x.a - y.a) * (x.a - y.a) + (x.b - y.b) * (x.b - y.b)).squareRoot()
    }

    /// The hue of the step a wash takes away from its page, in degrees.
    private func hue(_ wash: Lab, from page: Lab) -> Double {
        let degrees = atan2(wash.b - page.b, wash.a - page.a) * 180 / .pi
        return degrees < 0 ? degrees + 360 : degrees
    }

    private func closestPair(on ground: WashRGB, dark: Bool, increaseContrast: Bool = false) -> (Double, String) {
        let washes = ThemeWashColor.allCases.map { ($0, landed($0, on: ground, dark: dark, increaseContrast: increaseContrast)) }
        var best = (Double.infinity, "")
        for i in washes.indices {
            for j in washes.indices where j > i {
                let d = distance(washes[i].1, washes[j].1)
                if d < best.0 { best = (d, "\(washes[i].0.name)/\(washes[j].0.name)") }
            }
        }
        return best
    }

    func testNoTwoWashesRunTogether() {
        // Measured 0.021 on every light page and 0.039 to 0.040 on the dark ones.
        for (name, ground) in [("white", white), ("Sepia", sepia), ("a Sepia row", sepiaRow)] {
            let (d, pair) = closestPair(on: ground, dark: false)
            XCTAssertGreaterThanOrEqual(d, 0.019, "\(pair) on \(name)")
        }
        for (name, ground) in [("black", black), ("Gray", gray), ("a dark row", darkRow)] {
            let (d, pair) = closestPair(on: ground, dark: true)
            XCTAssertGreaterThanOrEqual(d, 0.035, "\(pair) on \(name)")
        }
    }

    func testYellowIsNotGreen() {
        // On black a faint yellow turns olive, which is where yellow met green: gold, then, and a whole
        // hue band away from the green.
        for (ground, dark) in [(white, false), (black, true), (sepia, false), (gray, true)] {
            let page = WashOKLab.lab(ground)
            let yellow = hue(landed(.stories, on: ground, dark: dark), from: page)
            let green = hue(landed(.prophets, on: ground, dark: dark), from: page)
            XCTAssertLessThanOrEqual(yellow, 100, "yellow drifted toward olive")
            XCTAssertGreaterThanOrEqual(green - yellow, 50, "yellow \(yellow) and green \(green) are one hue band")
        }
    }

    func testWashesStayLight() {
        // The other half of the report: no wash may darken a light page, or lift a black one, much past
        // where the old ones did (0.052 and 0.274 at the most).
        for color in ThemeWashColor.allCases {
            let onWhite = landed(color, on: white, dark: false)
            XCTAssertLessThanOrEqual(1 - onWhite.L, 0.07, "\(color.name) darkens a white page too far")
            let onBlack = landed(color, on: black, dark: true)
            XCTAssertLessThanOrEqual(onBlack.L, 0.27, "\(color.name) lifts a black page too far")
        }
    }

    func testSepiaGetsTheSameStepAsWhite() {
        // A light wash is a step from its own page, so brown no longer vanishes into Sepia's own tan.
        let page = WashOKLab.lab(sepia)
        let paper = WashOKLab.lab(white)
        for color in ThemeWashColor.allCases {
            let onSepia = distance(landed(color, on: sepia, dark: false), page)
            let onWhite = distance(landed(color, on: white, dark: false), paper)
            XCTAssertEqual(onSepia, onWhite, accuracy: 0.004, "\(color.name) on Sepia")
        }
    }

    func testIncreaseContrastWidensTheGap() {
        XCTAssertGreaterThan(closestPair(on: white, dark: false, increaseContrast: true).0,
                             closestPair(on: white, dark: false).0)
        XCTAssertGreaterThan(closestPair(on: black, dark: true, increaseContrast: true).0,
                             closestPair(on: black, dark: true).0)
    }

    func testPaintsAreRealColours() {
        for color in ThemeWashColor.allCases {
            for dark in [false, true] {
                for increased in [false, true] {
                    for ground in [white, sepia, sepiaRow] {
                        let paint = color.washPaint(dark: dark, ground: dark ? nil : ground, increaseContrast: increased)
                        for channel in [paint.r, paint.g, paint.b] {
                            XCTAssertTrue((0...1).contains(channel), "\(color.name) dark=\(dark) contrast=\(increased)")
                        }
                    }
                }
            }
        }
    }
}

/// Multicolor (2026-12-22): one accent that answers with the tab it is drawn on (`AccentPlace`).
@available(iOS 17.0, *)
final class MulticolorTests: XCTestCase {
    private typealias RGB = (r: Double, g: Double, b: Double)

    private func traits(dark: Bool) -> UITraitCollection {
        UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
    }

    private func rgb(_ color: UIColor) -> RGB {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (Double(r), Double(g), Double(b))
    }

    private func color(_ place: AccentPlace, dark: Bool) -> RGB {
        rgb(AccentColor.multicolor.fixedColor(at: place, with: traits(dark: dark)))
    }

    private func luminance(_ c: RGB) -> Double {
        func line(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * line(c.r) + 0.7152 * line(c.g) + 0.0722 * line(c.b)
    }

    private func contrast(_ x: RGB, _ y: RGB) -> Double {
        let (a, b) = (luminance(x), luminance(y))
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    func testEachTabAnswersWithItsOwnColor() {
        for dark in [true, false] {
            let adhan = color(.adhan, dark: dark), quran = color(.quran, dark: dark), hadith = color(.hadith, dark: dark)
            let islam = color(.islam, dark: dark)
            XCTAssertGreaterThan(adhan.r, adhan.b + 0.2, "Adhan is gold")
            XCTAssertGreaterThan(quran.g, max(quran.r, quran.b) + 0.15, "Quran is green")
            XCTAssertGreaterThan(hadith.b, max(hadith.r, hadith.g) + 0.15, "Hadith is blue")
            XCTAssertGreaterThan(islam.r, max(islam.g, islam.b) + 0.15, "Islam is red")
            XCTAssertTrue(color(.app, dark: dark) == quran, "Settings and the launch screen wear the app's green")
        }
    }

    /// The accent is read as words and marks, so every tab's color has to stand off the page.
    func testEachColorReadsOnItsPage() {
        for place in [AccentPlace.adhan, .quran, .hadith, .islam, .app] {
            XCTAssertGreaterThan(contrast(color(place, dark: true), (0, 0, 0)), 4.5, "\(place) on black")
            XCTAssertGreaterThan(contrast(color(place, dark: false), (1, 1, 1)), 3, "\(place) on white")
        }
    }

    /// A sheet is outside every tab's own traits: it wears the tab the reader is on.
    func testASheetWearsTheTabItWasOpenedFrom() {
        let stored = AccentPlace.current
        defer { AccentPlace.current = stored }
        AccentPlace.current = .hadith
        XCTAssertTrue(color(.here, dark: true) == color(.hadith, dark: true))
        AccentPlace.current = .adhan
        XCTAssertTrue(color(.here, dark: true) == color(.adhan, dark: true))
    }

    /// A `Text` asks for its color through the SwiftUI environment, and has to be told the tab it stands in, not the
    /// tab that happens to be on screen. Until 2026-12-25 it never was: `accentPlace` was read and written through
    /// the plain subscript, which leaves the UIKit trait alone. A hadith opened as the app launched was drawn again
    /// while the launch walked the other tabs, and stayed green on the blue tab.
    func testATextWearsItsOwnTabWhateverTabIsOnScreen() throws {
        guard #available(iOS 17.0, *) else { throw XCTSkip("Multicolor needs iOS 17") }
        let stored = AccentPlace.current
        defer { AccentPlace.current = stored }
        AccentPlace.current = .quran
        var values = EnvironmentValues()
        values.accentPlace = .hadith
        let hadith = AccentColor.multicolor.color.resolve(in: values)
        XCTAssertGreaterThan(hadith.blue, max(hadith.red, hadith.green) + 0.15, "a hadith's text took the Quran's green")
        values.accentPlace = .adhan
        let adhan = AccentColor.multicolor.color.resolve(in: values)
        XCTAssertGreaterThan(adhan.red, adhan.blue + 0.2, "an Adhan text took the Quran's green")
    }

    func testOneAccentIsTheSameOnEveryTab() {
        let places = [AccentPlace.here, .app, .adhan, .quran, .hadith, .islam]
        for place in places {
            XCTAssertTrue(rgb(AccentColor.red.fixedColor(at: place, with: traits(dark: true)))
                          == rgb(AccentColor.red.fixedColor(at: .app, with: traits(dark: true))))
        }
    }

    func testMulticolorIsTheDefaultAndNotASwatch() {
        XCTAssertEqual(AppIdentifiers.defaultAccent, .multicolor)
        XCTAssertFalse(accentColors.contains(.multicolor), "it has its own row over the colors")
        XCTAssertTrue(AccentColor.multicolor.isAppsOwn, "the glow belongs to it")
        XCTAssertFalse(AccentColor.red.isAppsOwn)
    }
}

/// The shape behind a chip of words (`ChipShape`): round while they take one line, a rounded rectangle once they
/// wrap, so no letter of the first or last line runs into a curve.
final class ChipShapeTests: XCTestCase {
    private let nearTheCorner = CGPoint(x: 5, y: 5)

    private func rect(_ height: CGFloat) -> CGRect { CGRect(x: 0, y: 0, width: 160, height: height) }

    func testOneLineIsRound() {
        for (style, height) in [(.caption2, 26), (.caption, 30), (.footnote, 34), (.subheadline, 42), (.headline, 50)] as [(Font.TextStyle, CGFloat)] {
            XCTAssertEqual(ChipShape(style).path(in: rect(height)).contains(CGPoint(x: 3, y: 3)), false, "\(style) at \(height) points is square")
        }
    }

    func testTwoLinesAreARectangle() {
        for (style, height) in [(.caption2, 40), (.caption, 46), (.footnote, 50), (.subheadline, 62), (.headline, 70)] as [(Font.TextStyle, CGFloat)] {
            XCTAssertTrue(ChipShape(style).path(in: rect(height)).contains(nearTheCorner), "\(style) at \(height) points has round ends")
            XCTAssertFalse(Capsule().path(in: rect(height)).contains(nearTheCorner))
        }
    }

    /// A lit theme is colored from its topic at every launch: from its saved name alone, more than half of the
    /// themes came back in another meaning's color.
    @MainActor func testALitThemeIsColoredFromItsOwnTopic() throws {
        let topics = ThematicTopicsStore.shared.topics()
        XCTAssertGreaterThan(topics.count, 300)
        for topic in topics.prefix(40) {
            XCTAssertEqual(ThemeHighlights.savedTopic(id: topic.id)?.name, topic.name)
        }
        let second = try XCTUnwrap(QuranTopicsStore.shared.topics().first { !$0.ayahs.isEmpty })
        XCTAssertEqual(ThemeHighlights.savedTopic(id: "qul-\(second.id)")?.name, second.name)
        XCTAssertNil(ThemeHighlights.savedTopic(id: "no such theme"))
    }

    // MARK: One topic, one name

    private var topicsOnAnAyah: [String: [ThemeTopic]] {
        var table: [String: [ThemeTopic]] = [:]
        for key in Set(ThematicTopicsStore.shared.topics().flatMap(\.ayahs) + QuranTopicsStore.shared.topics().flatMap(\.ayahs)) {
            let parts = key.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2 else { continue }
            table[key] = TopicLibrary.shared.topics(forSurah: parts[0], ayah: parts[1])
        }
        return table
    }

    /// Abu's screenshot of 11:81 listed Lūṭ twice and Lot once (2026-12-29).
    func testLutIsOneTopicWithTheAyahsOfEveryEntry() throws {
        let shown = TopicLibrary.shared.topics(forSurah: 11, ayah: 81)
        let lut = try XCTUnwrap(shown.first { $0.name == "Lūṭ (Lot)" })
        XCTAssertEqual(shown.filter { TopicNames.fold($0.name) == "lut" || TopicNames.fold($0.name) == "lot" }.count, 1)
        let entries = [try XCTUnwrap(ThematicTopicsStore.shared.topics().first { $0.id == "lut" }).ayahs]
            + QuranTopicsStore.shared.topics().filter { ["Lūṭ", "Lot"].contains($0.name) }.map(\.ayahs)
        XCTAssertEqual(entries.count, 3)
        XCTAssertEqual(Set(lut.ayahs), Set(entries.joined()))
        XCTAssertEqual(lut.ayahs.count, Set(lut.ayahs).count)
        XCTAssertEqual(TopicLibrary.shared.topic(id: "lut")?.id, lut.id)
        XCTAssertEqual(lut.arabicName.isEmpty, false)
    }

    /// No ayah's list says one name twice, and every name in the table of
    /// names stands for something in the libraries.
    func testNoAyahListsATopicTwice() throws {
        for (key, topics) in topicsOnAnAyah {
            let names = topics.map { $0.name.foldingLatinDiacritics.lowercased() }
            XCTAssertEqual(names.count, Set(names).count, "\(key): \(names.sorted())")
        }
        let folds = Set((ThematicTopicsStore.shared.topics().map(\.name) + QuranTopicsStore.shared.topics().map(\.name)).map(TopicNames.fold))
        var used: [String: String] = [:]
        for entry in TopicNames.sameTopic {
            XCTAssertFalse(folds.isDisjoint(with: entry.names.map(TopicNames.fold)) && entry.names != ["Qisas"], "\(entry.name) names nothing")
            for name in entry.names {
                XCTAssertNil(used[TopicNames.fold(name)], "\(name) is under two topics")
                used[TopicNames.fold(name)] = entry.name
            }
        }
    }

    /// Two topics that only look alike stay apart, and a sub-entry that is half a phrase says what it is about.
    func testTopicsThatOnlyLookAlikeStayApart() throws {
        func shown(_ id: String) throws -> ThemeTopic { try XCTUnwrap(TopicLibrary.shared.topic(id: id)) }
        XCTAssertNotEqual(try shown("retribution").id, try shown("qul-1705").id)
        XCTAssertNotEqual(try shown("faith").id, try shown("qul-1013").id)
        XCTAssertNotEqual(try shown("qul-752").id, try shown("qul-910").id)
        XCTAssertEqual(try shown("qul-910").name, "Adultery: punishment for")
        XCTAssertEqual(try shown("qul-1217").id, try shown("qul-1345").id)
    }

    /// Both libraries as one lose nothing: every ayah an entry names is under the topic it is shown as.
    func testMergedTopicsKeepEveryAyah() {
        let library = TopicLibrary.shared
        for topic in ThematicTopicsStore.shared.topics() + QuranTopicsStore.shared.topics().map({ $0.asThemeTopic(parentName: nil) }) {
            guard let shown = library.topic(id: topic.id) else { XCTFail("\(topic.name) is shown nowhere"); continue }
            XCTAssertTrue(Set(topic.ayahs).isSubset(of: shown.ayahs), topic.name)
            if !topic.arabicName.isEmpty { XCTAssertFalse(shown.arabicName.isEmpty, topic.name) }
        }
        XCTAssertLessThan(library.sections(for: .index).flatMap(\.topics).count,
                          QuranTopicsStore.shared.sections(for: .index).flatMap(\.topics).count)
    }

    /// A theme lit under one name and again under the other is one lit theme.
    @MainActor func testLitThemesOfOneTopicAreOne() throws {
        let twice = ["lut", "qul-900"].map { ThemeHighlights.LitTheme(id: $0, name: $0, color: .signs, ayahs: ["11:81"]) }
        let one = ThemeHighlights.asOneTopic(twice)
        XCTAssertEqual(one.count, 1)
        XCTAssertEqual(one.first?.name, "Lūṭ (Lot)")
        XCTAssertGreaterThan(one.first?.ayahs.count ?? 0, 27)
    }

    /// `strokeBorder` draws inside the fill's own edge.
    func testAnInsetShapeStaysInside() {
        XCTAssertEqual(ChipShape(.caption).inset(by: 2).path(in: rect(50)).boundingRect, rect(50).insetBy(dx: 2, dy: 2))
    }
}
