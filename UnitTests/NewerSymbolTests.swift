import XCTest
@testable import iPhone

/// Every SF Symbol the app names exists back to its floor (iOS 16.0, watchOS 9.0), or goes through
/// `NewerSymbol`, whose stand-in is drawn there. A name the system does not know draws nothing: Fajr,
/// Today and the duas were blank on iOS 16, and Arabic Text in Settings on iOS 16 and 17 (2026-12-21).
final class NewerSymbolTests: XCTestCase {

    /// The versions as Apple writes them in its list.
    private static let floor = (iOS: "16.0", watchOS: "9.0")
    private static let arrival: [NewerSymbol.Since: (iOS: String, watchOS: String)] = [
        .iOS16_1: ("16.1", "9.1"), .iOS17: ("17.0", "10.0"), .iOS18: ("18.0", "11.0"),
    ]

    /// Names the scan finds bare that may stay bare: each only ever drawn inside an iOS 18 check that the
    /// scan cannot see from its own line.
    private static let gated: [String: Set<String>] = [
        "ControlWidgets.swift": ["mecca"],   // control widgets are iOS 18's
        "Al-IslamApp.swift": ["mecca"],      // the iOS 18 `Tab` bar
    ]

    // MARK: - The table

    func testEachStandInIsOlderThanTheFloorAndEachNameIsNewer() throws {
        let list = try Self.availability()
        for (name, entry) in NewerSymbol.standIns {
            let arrived = try XCTUnwrap(list.versions(of: name), "\(name) is not in Apple's list")
            let expected = try XCTUnwrap(Self.arrival[entry.since])
            XCTAssertEqual(arrived.iOS, expected.iOS, "\(name) arrived in iOS \(arrived.iOS)")
            XCTAssertEqual(arrived.watchOS, expected.watchOS, "\(name) arrived in watchOS \(arrived.watchOS)")

            let standIn = try XCTUnwrap(list.versions(of: entry.standIn), "\(entry.standIn) is not in Apple's list")
            XCTAssertTrue(Self.isAtOrBelowFloor(standIn), "\(name)'s stand-in \(entry.standIn) arrived in iOS \(standIn.iOS)")
            XCTAssertNotNil(UIImage(systemName: entry.standIn), entry.standIn)
            // This simulator is newer than every entry, so it draws the name itself.
            XCTAssertEqual(NewerSymbol.named(name), name)
        }
        XCTAssertEqual(NewerSymbol.named("star.fill"), "star.fill")
    }

    // MARK: - The app's source

    func testNoNewerSymbolIsWrittenBare() throws {
        let list = try Self.availability()
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        var symbols = 0
        for folder in ["iPhone", "Widget", "Complication", "Apple Watch"] {
            let files = try XCTUnwrap(FileManager.default.enumerator(at: root.appendingPathComponent(folder),
                                                                    includingPropertiesForKeys: nil))
            for case let file as URL in files where file.pathExtension == "swift" {
                let source = try String(contentsOf: file, encoding: .utf8)
                let found = Self.bareNewerSymbols(in: source, file: file.lastPathComponent, list: list)
                symbols += found.symbols
                for offender in found.bare {
                    XCTFail("\(file.lastPathComponent):\(offender.line) names \"\(offender.name)\", which iOS 16 does not have. Write NewerSymbol.named(\"\(offender.name)\") and give it a stand-in in NewerSymbol.standIns.")
                }
            }
        }
        // Guards the scan itself: a scan that matched nothing would pass.
        XCTAssertGreaterThan(symbols, 1000)
    }

    /// A name no system knows is blank on every iPhone, not only on old ones: the four stories of The
    /// Last of Bani Israa'eel (Zakariyya, Yahya, Maryam, Isa) showed an empty chip from 4.6.7 on, under
    /// "star.and.crescent", which SF Symbols does not have (2026-12-22).
    func testEverySymbolTheAppNamesExists() throws {
        let list = try Self.availability()
        let words = Set(list.years.keys.flatMap { $0.split(separator: ".").map(String.init) })
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        var checked = 0
        for folder in ["iPhone", "Widget", "Complication", "Apple Watch"] {
            let files = try XCTUnwrap(FileManager.default.enumerator(at: root.appendingPathComponent(folder),
                                                                    includingPropertiesForKeys: nil))
            for case let file as URL in files where file.pathExtension == "swift" {
                let source = try String(contentsOf: file, encoding: .utf8)
                let found = Self.unknownSymbols(in: source, list: list, words: words)
                checked += found.checked
                for offender in found.unknown {
                    XCTFail("\(file.lastPathComponent):\(offender.line) names \"\(offender.name)\", which is no SF Symbol and no image in the app, so it draws nothing. Pick a name from the SF Symbols app.")
                }
            }
        }
        XCTAssertGreaterThan(checked, 3000)
    }

    func testTheScanFindsABareNameAndPassesAWrappedOne() throws {
        let list = try Self.availability()
        func bare(_ source: String, file: String = "X.swift") -> [String] {
            Self.bareNewerSymbols(in: source, file: file, list: list).bare.map(\.name)
        }
        XCTAssertEqual(bare(#"row("Pressure", systemImage: "gauge.with.dots.needle.33percent")"#),
                       ["gauge.with.dots.needle.33percent"])
        XCTAssertEqual(bare(#"case .jumps: return "book.pages""#), ["book.pages"])
        XCTAssertEqual(bare(#"Label("Compare", systemImage: "flask")"#), ["flask"])
        XCTAssertEqual(bare(#"Label("Compare", systemImage: NewerSymbol.named("flask"))"#), [])
        XCTAssertEqual(bare(#"if #available(iOS 17.0, *) { return "sun.horizon" }"#), [])
        // A plain word that happens to be a symbol's name, outside any symbol: search aliases.
        XCTAssertEqual(bare(#"("kaaba", ["qibla", "makkah", "mecca"]),"#), [])
        // What's New draws its chip through NewerSymbol, so a note may name one that has a stand-in.
        XCTAssertEqual(bare(#"symbol: "sun.horizon","#, file: "WhatsNewNotes.swift"), [])
        XCTAssertEqual(bare(#"symbol: "house.slash","#, file: "WhatsNewNotes.swift"), ["house.slash"])

        // A name that exists nowhere: handed to a symbol, or returned from an icon's switch.
        let words = Set(list.years.keys.flatMap { $0.split(separator: ".").map(String.init) })
        func unknown(_ source: String) -> [String] {
            Self.unknownSymbols(in: source, list: list, words: words).unknown.map(\.name)
        }
        XCTAssertEqual(unknown(#"case "THE LAST OF BANI ISRAA’EEL": return "star.and.crescent""#), ["star.and.crescent"])
        XCTAssertEqual(unknown(#"Image(systemName: "bok.fill")"#), ["bok.fill"])
        XCTAssertEqual(unknown(#"Label("Hajj", systemImage: "kaba")"#), ["kaba"])
        XCTAssertEqual(unknown(#"Label("Sign", systemImage: "makkah")"#), [])   // the app's own symbol
        XCTAssertEqual(unknown(#"case .stories: return "sunset""#), [])
        XCTAssertEqual(unknown(#"Label("Load", systemImage: NewerSymbol.named("flask"))"#), [])
        // Dotted text that is no symbol: a version, a settings key.
        XCTAssertEqual(unknown(#"let version = "4.7.0"; let key = "quran.reader.font""#), [])
    }

    // MARK: - Helpers

    private static let literal = try! NSRegularExpression(pattern: #""([a-z0-9]+(?:\.[a-z0-9]+)*)""#)
    /// A line that hands a word to a symbol. A dotted name is a symbol wherever it stands; a plain word
    /// ("flask", "mecca") only on such a line, since the same words fill the app's search aliases.
    private static let symbolContext = try! NSRegularExpression(
        pattern: #"systemImage|systemName|symbol|icon|Image\(|img:|image:|chip|glyph"#, options: .caseInsensitive)
    private static let tableLine = try! NSRegularExpression(pattern: #"^\s*"[^"]+": \(\.iOS"#)

    private static func bareNewerSymbols(in source: String, file: String,
                                         list: Availability) -> (symbols: Int, bare: [(name: String, line: Int)]) {
        var symbols = 0
        var bare: [(name: String, line: Int)] = []
        for (index, line) in source.components(separatedBy: "\n").enumerated() where line.contains("\"") {
            let text = line as NSString
            let whole = NSRange(location: 0, length: text.length)
            if line.trimmingCharacters(in: .whitespaces).hasPrefix("//")
                || tableLine.firstMatch(in: line, range: whole) != nil { continue }
            let isSymbolLine = symbolContext.firstMatch(in: line, range: whole) != nil
            for match in literal.matches(in: line, range: whole) {
                let name = text.substring(with: match.range(at: 1))
                guard let versions = list.versions(of: name), name.contains(".") || isSymbolLine else { continue }
                symbols += 1
                if isAtOrBelowFloor(versions) || line.contains("#available")
                    || line.contains("NewerSymbol.named(\"\(name)\")")
                    || gated[file]?.contains(name) == true
                    || (file == "WhatsNewNotes.swift" && NewerSymbol.standIns[name] != nil) { continue }
                bare.append((name, index + 1))
            }
        }
        return (symbols, bare)
    }

    /// A name handed straight to a symbol, one word or dotted.
    private static let handed = try! NSRegularExpression(
        pattern: #"(?:systemName|systemImage|systemImageName|systemSymbolName)\s*:\s*(?:NewerSymbol\.named\()?"([^"\\]+)""#)
    /// The last words of most symbols' names. A dotted literal anywhere else counts as a symbol when
    /// every word of it is a word of some symbol and it ends in one of these, or has three or more words.
    private static let endings: Set<String> = ["fill", "circle", "square", "slash", "badge", "rectangle",
                                               "plus", "minus", "checkmark", "xmark", "2", "3"]
    private static let versionLike = try! NSRegularExpression(pattern: #"\d\.\d"#)

    private static func unknownSymbols(in source: String, list: Availability,
                                       words: Set<String>) -> (checked: Int, unknown: [(name: String, line: Int)]) {
        var checked = 0
        var unknown: [(name: String, line: Int)] = []
        for (index, line) in source.components(separatedBy: "\n").enumerated() where line.contains("\"") {
            if line.trimmingCharacters(in: .whitespaces).hasPrefix("//") { continue }
            let text = line as NSString
            let whole = NSRange(location: 0, length: text.length)
            var names = handed.matches(in: line, range: whole).map { text.substring(with: $0.range(at: 1)) }
            for match in literal.matches(in: line, range: whole) {
                let name = text.substring(with: match.range(at: 1))
                let pieces = name.split(separator: ".").map(String.init)
                guard pieces.count >= 2, pieces.allSatisfy(words.contains),
                      pieces.count >= 3 || endings.contains(pieces[pieces.count - 1]),
                      versionLike.firstMatch(in: name, range: NSRange(location: 0, length: (name as NSString).length)) == nil,
                      !names.contains(name) else { continue }
                names.append(name)
            }
            for name in names {
                checked += 1
                if list.years[name] == nil, UIImage(systemName: name) == nil, UIImage(named: name) == nil {
                    unknown.append((name, index + 1))
                }
            }
        }
        return (checked, unknown)
    }

    private static func isAtOrBelowFloor(_ versions: (iOS: String, watchOS: String)) -> Bool {
        compare(versions.iOS, floor.iOS) != .orderedDescending && compare(versions.watchOS, floor.watchOS) != .orderedDescending
    }

    private static func compare(_ a: String, _ b: String) -> ComparisonResult {
        a.compare(b, options: .numeric)
    }

    /// Apple's list of when each symbol arrived, from the system's own symbol bundle: a name to a year,
    /// a year to the version of each system.
    private struct Availability {
        let years: [String: String]
        let releases: [String: [String: String]]

        func versions(of name: String) -> (iOS: String, watchOS: String)? {
            guard let year = years[name], let release = releases[year],
                  let iOS = release["iOS"], let watchOS = release["watchOS"] else { return nil }
            return (iOS, watchOS)
        }
    }

    private static func availability() throws -> Availability {
        let path = "/System/Library/CoreServices/CoreGlyphs.bundle/Contents/Resources/name_availability.plist"
        let roots = [ProcessInfo.processInfo.environment["IPHONE_SIMULATOR_ROOT"], ""].compactMap { $0 }
        let url = try XCTUnwrap(roots.map { URL(fileURLWithPath: $0 + path) }
            .first { FileManager.default.fileExists(atPath: $0.path) }, "Apple's symbol list is not on this system")
        let plist = try XCTUnwrap(PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil)
            as? [String: Any])
        return Availability(years: try XCTUnwrap(plist["symbols"] as? [String: String]),
                            releases: try XCTUnwrap(plist["year_to_release"] as? [String: [String: String]]))
    }
}
