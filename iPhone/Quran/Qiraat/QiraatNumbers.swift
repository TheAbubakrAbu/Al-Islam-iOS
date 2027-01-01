#if os(iOS)
import SwiftUI

// What Qiraat Stats draws (Abu, 2026-12-15: "artwork and graphics and diagrams and charts for
// everything regarding qiraat"), counted from what the app already ships and nothing else:
// - the readings table (`QiraatVariantsStore`): the 1,636 places where the ten part, every way each is
//   read and who reads it so;
// - the place index (`QiraatPlacesStore`): the ayahs where each printed text has another word than Hafs;
// - the prints' colour codes (`QiraahTajweedStore`): what each marks, and how it counts its ayahs;
// - the imams' and narrators' pages (`QiraatProfiles`) and their chains (`QiraatIsnad`).
// The one thing not in a pack is Ibn al-Jazari's own figures, read in an-Nashr itself (`QiraatNashr`).
//
// Every share here is OF THE PLACES WHERE THE TEN PART, never of the Quran: outside those places the ten
// read alike, and the notes under the pictures say so.

// MARK: - The twenty

/// The ten imams and their twenty narrators as the pictures line them up: the classical order of the ten,
/// each imam's narrators in the app's own order.
enum QiraatRoster {
    struct Imam: Identifiable, Hashable {
        /// `Settings.Riwayah.*Teacher`.
        let id: String
        let index: Int
        let name: String
        /// His city's place in `QiraatCity.all`: the colour he and his narrators wear on every picture.
        let city: Int

        var color: Color { DataPalette.categorical(city) }
        var voices: [Voice] { QiraatRoster.voices.filter { $0.imam == index } }
    }

    struct Voice: Identifiable, Hashable {
        /// The riwayah's tag; Hafs is "".
        let tag: String
        let index: Int
        let imam: Int
        /// "Hafs", "ad-Duri".
        let name: String
        /// "ad-Duri (Abu Amr)" where another narrator has the name.
        let fullName: String

        var id: String { tag.isEmpty ? "Hafs" : tag }
        var color: Color { QiraatRoster.imams[imam].color }
    }

    static let imams: [Imam] = QiraatReaderNames.classicalTeacherOrder.enumerated().map { index, teacher in
        Imam(id: teacher, index: index, name: teacher.localizedDisplay,
             city: QiraatCity.all.firstIndex { $0.imams.contains(teacher) } ?? 0)
    }

    static let voices: [Voice] = {
        let every = Set(Settings.Riwayah.allOptions.map(\.tag))
        var voices: [Voice] = []
        for (imam, teacher) in QiraatReaderNames.classicalTeacherOrder.enumerated() {
            for option in Settings.Riwayah.allOptions.filter({ $0.teacher == teacher }).sorted(by: { $0.order < $1.order }) {
                voices.append(Voice(tag: option.tag, index: voices.count, imam: imam,
                                    name: QiraatProfiles.shortName(of: option.tag).localizedDisplay,
                                    fullName: QiraatReaderNames.narratorName(option.tag, compared: every, display: true)))
            }
        }
        return voices
    }()

    /// A reader's color: his city's, wherever he is drawn. The riwayah picker wears it too (Abu, 2026-12-30: "each qiraah
    /// city or each qiraah gets a unique color. How do we do it for the branches let's do that").
    static func color(ofReader teacher: String) -> Color {
        imams.first { $0.id == teacher }?.color ?? Color(.systemGray)
    }

    /// Words on that color: at least 4.5 to 1, light and dark. White on its light blue is 4.1, so it is bold there.
    static func ink(onReader teacher: String) -> Color {
        let city = imams.first { $0.id == teacher }?.city ?? 0
        // Madinah's blue and Baghdad's green are deep enough in light for white; every other step takes black.
        let takesWhite = [0, 5].contains(city)
        return Color(UIColor { $0.userInterfaceStyle == .light && takesWhite ? .white : .black })
    }

    static func voice(_ tag: String) -> Voice? {
        let canonical = Settings.Riwayah.canonicalTag(tag)
        return voices.first { $0.tag == canonical }
    }

    /// Who reads a way, shortly: an imam where both his narrators do, else the narrator alone
    /// ("Asim, Warsh and ad-Duri (Abu Amr)"), every name in the app's language.
    static func readers(_ tags: [String]) -> String {
        QiraatReaderNames.list(QiraatReaderNames.qiraat(tags).flatMap { reading in
            reading.whole ? [reading.teacher.localizedDisplay] : reading.tags.compactMap { voice($0)?.fullName }
        })
    }

    /// The cities' names and colours, for a legend.
    static var cities: [(name: String, color: Color)] {
        QiraatCity.all.indices.map { (QiraatCity.all[$0].name.localizedDisplay, DataPalette.categorical($0)) }
    }
}

// MARK: - Ibn al-Jazari's figures

/// What Ibn al-Jazari (d. 833 AH) writes in an-Nashr, volume 1, read page by page in the printed text.
enum QiraatNashr {
    /// The routes he gathers from each narrator, as he totals them at the end of each one's chains
    /// (pp. 106 to 190). They add up to 982; the sum he gives at the end is 980 (p. 190).
    static let routes: [String: Int] = [
        Settings.Riwayah.qaloon: 83, Settings.Riwayah.warsh: 61,
        Settings.Riwayah.buzzi: 41, Settings.Riwayah.qunbul: 32,
        Settings.Riwayah.duri: 126, Settings.Riwayah.susi: 28,
        Settings.Riwayah.hisham: 51, Settings.Riwayah.ibnDhakwan: 79,
        Settings.Riwayah.shubah: 76, Settings.Riwayah.hafsTag: 52,
        Settings.Riwayah.khalaf: 53, Settings.Riwayah.khallad: 68,
        Settings.Riwayah.abuHarith: 40, Settings.Riwayah.duriKisai: 24,
        Settings.Riwayah.ibnWardan: 40, Settings.Riwayah.ibnJammaz: 12,
        Settings.Riwayah.ruways: 41, Settings.Riwayah.rawh: 44,
        Settings.Riwayah.ishaq: 22, Settings.Riwayah.idris: 9,
    ]
    static let total = 980

    /// A book of the readings: how many readers it kept, and the year its author died. From his list of
    /// the first who wrote them down (pp. 34 to 35), with his own ten last.
    struct Book: Identifiable {
        let author: String
        let readers: Int
        /// "Twenty-odd" for at-Tabari: at least this many.
        var atLeast = false
        let died: Int
        let note: String
        var id: Int { died * 100 + readers }
    }

    static let books: [Book] = [
        Book(author: String(localized: "Abu Ubayd"), readers: 25, died: 224,
             note: String(localized: "The first imam to gather the readings in one book: about 25 readers, the seven among them.")),
        Book(author: String(localized: "Ibn Jubayr"), readers: 5, died: 258,
             note: String(localized: "One reader from each city.")),
        Book(author: String(localized: "Isma‘il al-Qadi"), readers: 20, died: 282,
             note: String(localized: "Twenty imams.")),
        Book(author: String(localized: "at-Tabari"), readers: 20, atLeast: true, died: 310,
             note: String(localized: "Twenty-odd readings, in his book al-Jami‘.")),
        Book(author: String(localized: "Ibn Mujahid"), readers: 7, died: 324,
             note: String(localized: "The first to keep to these seven alone.")),
        Book(author: String(localized: "al-Hudhali"), readers: 50, died: 465,
             note: String(localized: "Fifty readings in al-Kamil, the widest net of all.")),
        Book(author: String(localized: "Ibn al-Jazari"), readers: 10, died: 833,
             note: String(localized: "An-Nashr: the ten that are recited and taught to this day.")),
    ]
}

// MARK: - The words

/// What changes between the ways a word is read.
enum QiraatChangeKind: Int, CaseIterable, Identifiable {
    /// Plainest first, as the picture stacks them; `weight` says which names a word that changes in more
    /// ways than one.
    case vowel, dots, doubling, alef, letter, hamzah

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .vowel: return String(localized: "A vowel")
        case .dots: return String(localized: "The dots")
        case .doubling: return String(localized: "A doubled letter")
        case .alef: return String(localized: "A long alef")
        case .letter: return String(localized: "A letter")
        case .hamzah: return String(localized: "A hamzah")
        }
    }

    /// What the early copies, written without dots or vowels, make of it.
    var detail: String {
        switch self {
        case .vowel: return String(localized: "The same letters, voweled another way.")
        case .dots: return String(localized: "One shape, dotted another way. The first copies had no dots.")
        case .doubling: return String(localized: "The same letter said once or held.")
        case .alef: return String(localized: "An alef the early spelling often leaves out.")
        case .letter: return String(localized: "Another letter, or one more or one less.")
        case .hamzah: return String(localized: "A hamzah sounded or dropped.")
        }
    }

    /// The biggest change wins where a word changes in several ways.
    private var weight: Int {
        switch self {
        case .letter: return 0
        case .dots: return 1
        case .alef: return 2
        case .hamzah: return 3
        case .doubling: return 4
        case .vowel: return 5
        }
    }

    static func between(_ texts: [String]) -> QiraatChangeKind {
        let forms = texts.map(Form.init)
        var found = QiraatChangeKind.vowel
        for first in forms.indices {
            for second in forms.indices where second > first {
                let kind = between(forms[first], forms[second])
                if kind.weight < found.weight { found = kind }
            }
        }
        return found
    }

    /// A reading taken apart: its letters with their dots, the same without an alef, the shapes alone, its
    /// hamzahs and its doubled letters, and the letters it sounds.
    ///
    /// The table writes these words as the mushaf does, so its signs are read the way a reader reads them: a small
    /// alef over a ya or over a waw with no vowel only says how that letter is read (مُوَلَّىٰهَا), an alif with a
    /// circle or after a tanween is silent (ثَمُودَاْ), a hamzah's seat is not a letter of its own, and a shaddah that
    /// joins two words (مُتِمّٞ نُّورَهُۥ) doubles nothing. Al-Bazzi's held ta (لَآ تَّكَلَّمُ) does.
    private struct Form {
        private(set) var letters: [Unicode.Scalar] = []
        private(set) var noAlef: [Unicode.Scalar] = []
        private(set) var shapes: [Unicode.Scalar] = []
        private(set) var hamzahs = 0
        private(set) var shaddahs = 0
        /// Its letters as sounded, every hamzah a "ء" whatever it sits on.
        private(set) var sounded: [Unicode.Scalar] = []

        init(_ text: String) {
            var base: Unicode.Scalar?
            var inWord = 0, voweled = false, tanween = false
            for scalar in text.unicodeScalars {
                switch scalar.value {
                case 0x64E, 0x64F, 0x650: voweled = true
                case 0x64B, 0x657, 0x6E2: tanween = true
                case 0x651: if inWord > 1 || !Self.joining.contains(base ?? " ") { shaddahs += 1 }
                case 0x652: if sounded.last == "ا" { sounded.removeLast() }
                case 0x654, 0x655:
                    hamzahs += 1
                    if let base, Self.seats.contains(base), sounded.last == Self.folded[base] ?? base { sounded.removeLast() }
                    sounded.append("ء")
                case 0x621:
                    hamzahs += 1
                    inWord += 1
                    sounded.append("ء")
                case 0x640: base = scalar
                case 0x670 where base == "ى" || (base == "و" && !voweled): break
                case 0x622...0x64A, 0x670, 0x671, 0x6E7, 0x6E8:
                    let plain = Self.folded[scalar] ?? scalar
                    if Self.seated.contains(scalar) {
                        hamzahs += 1
                        sounded.append("ء")
                    } else if !(scalar == "ا" && tanween) {
                        sounded.append(plain)
                    }
                    if scalar.value != 0x670 { (base, inWord, voweled, tanween) = (scalar, inWord + 1, false, false) }
                    letters.append(plain)
                    guard plain != "ا" else { continue }
                    noAlef.append(plain)
                    shapes.append(Self.shape[plain] ?? plain)
                default:
                    // A space, or the dash or dots between two words of one reading.
                    let category = scalar.properties.generalCategory
                    if category != .nonspacingMark, category != .modifierLetter { (base, inWord) = (nil, 0) }
                }
            }
        }

        /// The sounded letters without the hamzahs, and without the long alefs too.
        var unhamzahed: [Unicode.Scalar] { sounded.filter { $0 != "ء" } }
        var bare: [Unicode.Scalar] { sounded.filter { $0 != "ء" && $0 != "ا" } }

        private static let joining: Set<Unicode.Scalar> = ["ن", "م", "ر", "ل", "و", "ي"]
        private static let seats: Set<Unicode.Scalar> = ["ا", "و", "ى", "ي"]
        /// Not U+0622: the mushaf writes a hamzah before a long alef (ءَا), so there it is only an alef under its madd.
        private static let seated: Set<Unicode.Scalar> = ["أ", "إ", "ؤ", "ئ"]
        /// A hamzah's seat for the hamzah, a dagger alef for the alef.
        private static let folded: [Unicode.Scalar: Unicode.Scalar] = [
            "أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا", "ؤ": "و", "ئ": "ى", "\u{0670}": "ا", "ي": "ى",
            "\u{06E7}": "ى", "\u{06E8}": "ن",
        ]
        private static let shape: [Unicode.Scalar: Unicode.Scalar] = [
            "ب": "x", "ت": "x", "ث": "x", "ن": "x", "ى": "x", "ج": "h", "ح": "h", "خ": "h", "د": "d", "ذ": "d",
            "ر": "r", "ز": "r", "س": "s", "ش": "s", "ص": "c", "ض": "c", "ط": "t", "ظ": "t", "ع": "e", "غ": "e",
            "ف": "f", "ق": "f", "ة": "ه",
        ]
    }

    private static func between(_ a: Form, _ b: Form) -> QiraatChangeKind {
        if a.shapes != b.shapes { return .letter }
        if a.noAlef != b.noAlef { return .dots }
        if a.letters != b.letters { return .alef }
        if a.hamzahs != b.hamzahs { return .hamzah }
        // The same letters written: a long alef on one side alone (فَأۡذَنُواْ / فَـَٔاذِنُواْ), or a hamzah that moves (وَنَـَٔا / وَنَآءَ).
        if a.unhamzahed != b.unhamzahed { if a.bare == b.bare { return .alef } } else if a.sounded != b.sounded { return .hamzah }
        return a.shaddahs != b.shaddahs ? .doubling : .vowel
    }
}

/// Whether the readings of a place mean different things, as the Quran.com reference marks each of its places
/// (its category code): never worked out here.
enum QiraatSense: Int, CaseIterable, Identifiable {
    case changes, same, unmarked

    var id: Int { rawValue }

    init(category: String) {
        switch category.first {
        case "A": self = .changes
        case "B": self = .same
        default: self = .unmarked
        }
    }

    var title: String {
        switch self {
        case .changes: return String(localized: "The meaning changes")
        case .same: return String(localized: "The meaning stays")
        case .unmarked: return String(localized: "Not marked")
        }
    }
}

/// Every place where the ten part, counted: how many ways, what changes, who stands with whom.
struct QiraatWordNumbers {
    struct Place: Identifiable {
        let id: Int
        let surah: Int
        let ayah: Int
        let kind: QiraatChangeKind
        let sense: QiraatSense
        let readings: [String]
        /// Each of the twenty's readings here, a bit each (`QiraatRoster.voices` order).
        let masks: [UInt16]
        /// What each reading means, in the reference's English; empty where it gives none.
        let english: [String]

        /// What they all mean, where it is one thing: every rendering alike, or one sense the reference words two ways.
        var oneMeaning: String? {
            guard let first = english.first(where: { !$0.isEmpty }) else { return nil }
            return sense == .same || Set(english).count == 1 ? first : nil
        }

        /// "2:285".
        var reference: String { "\(surah):\(ayah)".localizedDigits }
        /// Who reads the reading at `index`.
        func voices(_ index: Int) -> [Int] { masks.indices.filter { masks[$0] & (1 << UInt16(index)) != 0 } }
        /// The same, as riwayah tags (Hafs is "").
        func tags(_ index: Int) -> [String] { voices(index).map { QiraatRoster.voices[$0].tag } }

        /// Where the word is read two ways and the table names all twenty: how many stand on the smaller side.
        var split: Int? {
            guard readings.count == 2, masks.allSatisfy({ $0 == 1 || $0 == 2 }) else { return nil }
            let first = masks.filter { $0 == 1 }.count
            let fewer = min(first, masks.count - first)
            return fewer > 0 ? fewer : nil
        }

        /// The readings here that one narrator reads and no other of the twenty.
        func aloneReadings(voice: Int) -> [Int] {
            readings.indices.filter { voices($0) == [voice] }
        }

        /// The readings here that one imam reads, both his narrators with him, and no other of the ten.
        func aloneReadings(imam: Int) -> [Int] {
            readings.indices.filter { reading in
                let readers = voices(reading)
                return readers.count == 2 && readers.allSatisfy { QiraatRoster.voices[$0].imam == imam }
            }
        }

        /// Whether two of the twenty, both named here, read it differently.
        func parts(_ a: Int, _ b: Int) -> Bool {
            masks[a] != 0 && masks[b] != 0 && masks[a] & masks[b] == 0
        }
    }

    private(set) var places: [Place] = []
    /// Ayahs that carry one or more of them.
    private(set) var ayahs = 0
    /// For two of the twenty, the places where they read alike; and where the table names both.
    private(set) var alike: [[Int]] = []
    private(set) var named: [[Int]] = []
    /// Places by how many ways they are read.
    private(set) var ways: [Int: Int] = [:]
    /// Of the places read two ways, how many set 1, 2 ... 10 of the twenty against the rest.
    private(set) var splits: [Int] = []
    /// Places a narrator reads alone among the twenty; and an imam alone among the ten, both his narrators with him.
    private(set) var aloneVoice: [Int] = []
    private(set) var aloneImam: [Int] = []
    /// The twenty laid out so that the closer two read, the closer they stand.
    private(set) var sky: [CGPoint] = []

    func share(_ a: Int, _ b: Int) -> Double {
        guard a != b else { return 1 }
        return named[a][b] > 0 ? Double(alike[a][b]) / Double(named[a][b]) : 0
    }

    /// Two imams' share: the mean over their narrators.
    func imamShare(_ a: Int, _ b: Int) -> Double {
        guard a != b else { return 1 }
        let first = QiraatRoster.imams[a].voices, second = QiraatRoster.imams[b].voices
        let shares = first.flatMap { one in second.map { share(one.index, $0.index) } }
        return shares.isEmpty ? 0 : shares.reduce(0, +) / Double(shares.count)
    }

    private static let lock = NSLock()
    nonisolated(unsafe) private static var counted: QiraatWordNumbers?

    /// The numbers where they are already counted, for a page that opens after one that counted them. Nil
    /// while they are being counted too: the caller's own task waits for them, the main thread does not.
    static var ifMade: QiraatWordNumbers? {
        guard lock.try() else { return nil }
        defer { lock.unlock() }
        return counted
    }

    /// Counted once, off the main thread.
    static func make() -> QiraatWordNumbers {
        lock.lock(); defer { lock.unlock() }
        if let counted { return counted }
        let numbers = count()
        counted = numbers
        return numbers
    }

    private static func count() -> QiraatWordNumbers {
        let voices = QiraatRoster.voices
        let count = voices.count
        var numbers = QiraatWordNumbers()
        var alike = [[Int]](repeating: [Int](repeating: 0, count: count), count: count)
        var named = alike
        var splits = [Int](repeating: 0, count: count / 2)
        var aloneVoice = [Int](repeating: 0, count: count)
        var aloneImam = [Int](repeating: 0, count: QiraatRoster.imams.count)
        var ayahs = Set<Int>()

        QiraatVariantsStore.shared.walk { surah, ayah, juncture, readings in
            let masks = voices.map { readings[$0.tag] ?? 0 }
            let texts = juncture.readings.map(\.text)
            numbers.places.append(Place(id: numbers.places.count, surah: surah, ayah: ayah,
                                        kind: .between(texts), sense: QiraatSense(category: juncture.category),
                                        readings: texts, masks: masks, english: juncture.readings.map(\.english)))
            ayahs.insert(surah * 1_000 + ayah)
            numbers.ways[texts.count, default: 0] += 1

            for a in 0..<count where masks[a] != 0 {
                for b in 0..<count where b != a && masks[b] != 0 {
                    named[a][b] += 1
                    if masks[a] & masks[b] != 0 { alike[a][b] += 1 }
                }
            }
            for reading in texts.indices {
                let readers = masks.indices.filter { masks[$0] & (1 << UInt16(reading)) != 0 }
                if readers.count == 1 {
                    aloneVoice[readers[0]] += 1
                } else if readers.count == 2, voices[readers[0]].imam == voices[readers[1]].imam {
                    aloneImam[voices[readers[0]].imam] += 1
                }
            }
            if texts.count == 2, masks.allSatisfy({ $0 == 1 || $0 == 2 }) {
                let first = masks.filter { $0 == 1 }.count
                let fewer = min(first, count - first)
                if fewer > 0 { splits[fewer - 1] += 1 }
            }
        }
        numbers.ayahs = ayahs.count
        numbers.alike = alike
        numbers.named = named
        numbers.splits = splits
        numbers.aloneVoice = aloneVoice
        numbers.aloneImam = aloneImam
        numbers.sky = numbers.layOut()
        return numbers
    }

    /// The twenty on a plane, the distance between two as near as it can be to how often they part
    /// (stress majorization, from a start that stands them roughly where they end), then any two that
    /// would cover each other moved apart.
    private func layOut() -> [CGPoint] {
        let count = QiraatRoster.voices.count
        guard !places.isEmpty else { return [] }
        let start: [String: (Double, Double)] = [
            Settings.Riwayah.nafiTeacher: (-0.07, -0.17), Settings.Riwayah.ibnKathirTeacher: (0.12, -0.24),
            Settings.Riwayah.abiAmrTeacher: (0.16, -0.13), Settings.Riwayah.ibnAmirTeacher: (-0.25, -0.06),
            Settings.Riwayah.asimTeacher: (-0.14, 0.1), Settings.Riwayah.hamzahTeacher: (-0.03, 0.31),
            Settings.Riwayah.kisaiTeacher: (0.09, 0.28), Settings.Riwayah.abiJafarTeacher: (-0.19, -0.25),
            Settings.Riwayah.yaqubTeacher: (0.28, -0.06), Settings.Riwayah.khalafAshirTeacher: (0.03, 0.22),
        ]
        var points = QiraatRoster.voices.map { voice -> (x: Double, y: Double) in
            let home = start[QiraatRoster.imams[voice.imam].id] ?? (0, 0)
            return (home.0 + (voice.index.isMultiple(of: 2) ? -0.01 : 0.01), home.1)
        }
        for _ in 0..<400 {
            var next = points
            for a in 0..<count {
                var x = 0.0, y = 0.0
                for b in 0..<count where b != a {
                    let dx = points[a].x - points[b].x, dy = points[a].y - points[b].y
                    let distance = max((dx * dx + dy * dy).squareRoot(), 1e-9)
                    let pull = (1 - share(a, b)) / distance
                    x += points[b].x + pull * dx
                    y += points[b].y + pull * dy
                }
                next[a] = (x / Double(count - 1), y / Double(count - 1))
            }
            points = next
        }
        let least = 0.062
        for _ in 0..<60 {
            for a in 0..<count {
                for b in 0..<count where b > a {
                    let dx = points[b].x - points[a].x, dy = points[b].y - points[a].y
                    let distance = (dx * dx + dy * dy).squareRoot()
                    guard distance < least else { continue }
                    // Two that read alike everywhere stand on one spot: side by side, then.
                    let way = distance < 1e-4 ? (x: 1.0, y: 0.0) : (x: dx / distance, y: dy / distance)
                    let push = (least - distance) / 2
                    points[a].x -= way.x * push
                    points[a].y -= way.y * push
                    points[b].x += way.x * push
                    points[b].y += way.y * push
                }
            }
        }
        return points.map { CGPoint(x: $0.x, y: $0.y) }
    }
}

// MARK: - The places behind a count

/// A set of the places where the ten part: what a figure on Qiraat Stats counts, as a list to read
/// (Abu, 2026-12-22: "x amount of ayahs have 5 different readings ... but let me actually see it").
enum QiraatPlaceSet: Hashable {
    /// Every place, or those read so many ways, with one kind of change, or whose meaning changes or stays:
    /// the list's own three filters.
    case browse(ways: Int?, kind: QiraatChangeKind?, sense: QiraatSense? = nil)
    /// Read two ways, with this many of the twenty on the smaller side.
    case split(Int)
    /// A reading one imam has to himself, both his narrators with him (`QiraatRoster.imams`).
    case aloneImam(Int)
    /// A reading one narrator has to himself (`QiraatRoster.voices`).
    case aloneVoice(Int)
    /// Where two of the twenty part.
    case part(Int, Int)
    /// One surah's, from its Qiraah Stats (About this Surah): all of them, or those whose meaning changes or stays.
    case surah(Int, sense: QiraatSense? = nil)

    static let all = QiraatPlaceSet.browse(ways: nil, kind: nil)

    func holds(_ place: QiraatWordNumbers.Place) -> Bool {
        switch self {
        case let .browse(ways, kind, sense):
            return (ways == nil || place.readings.count == ways) && (kind == nil || place.kind == kind)
                && (sense == nil || place.sense == sense)
        case let .split(fewer): return place.split == fewer
        case let .aloneImam(imam): return !place.aloneReadings(imam: imam).isEmpty
        case let .aloneVoice(voice): return !place.aloneReadings(voice: voice).isEmpty
        case let .part(a, b): return place.parts(a, b)
        case let .surah(surah, sense): return place.surah == surah && (sense == nil || place.sense == sense)
        }
    }

    func places(in numbers: QiraatWordNumbers) -> [QiraatWordNumbers.Place] {
        numbers.places.filter(holds)
    }

    /// The readings of a place this set is about, to set in the accent: the one read alone. Nil leaves
    /// the accent to every reading that is not Hafs's.
    func marked(in place: QiraatWordNumbers.Place) -> [Int]? {
        switch self {
        case let .aloneImam(imam): return place.aloneReadings(imam: imam)
        case let .aloneVoice(voice): return place.aloneReadings(voice: voice)
        default: return nil
        }
    }

    var title: String {
        switch self {
        case .browse: return String(localized: "Where the Ten Part")
        case let .split(fewer): return String(localized: "\(fewer) Against \(20 - fewer)")
        case let .aloneImam(imam): return String(localized: "\(QiraatRoster.imams[imam].name) Alone")
        case let .aloneVoice(voice): return String(localized: "\(QiraatRoster.voices[voice].fullName) Alone")
        case let .part(a, b): return String(localized: "\(QiraatRoster.voices[a].name) and \(QiraatRoster.voices[b].name)")
        case let .surah(surah, _): return QiraatPrintNumbers.surahName(surah)
        }
    }

    /// What the list holds, in a sentence over it.
    func note(_ numbers: QiraatWordNumbers) -> String {
        switch self {
        case .browse:
            return String(localized: "Every word the ten read in more than one way, in the order of the mushaf, with who reads each way. Tap a place to open it in the Qiraat Explorer.")
        case let .split(fewer):
            return String(localized: "The words read two ways where \(fewer) of the twenty narrators read one way and \(20 - fewer) the other.")
        case let .aloneImam(imam):
            let name = QiraatRoster.imams[imam].name
            return String(localized: "The readings \(name) has to himself among the ten, both his narrators with him, set in color. Each is mass-transmitted and recited as the Quran.")
        case let .aloneVoice(voice):
            let name = QiraatRoster.voices[voice].fullName
            return String(localized: "The readings \(name) has to himself among the twenty narrators, set in color. Each is mass-transmitted and recited as the Quran.")
        case let .part(a, b):
            let alike = numbers.alike[a][b], named = numbers.named[a][b]
            return String(localized: "The two are both named at \(named.formatted()) of the places where the ten part, and read alike at \(alike.formatted()) of them. These are the rest. Tap a place to set the two side by side.")
        case let .surah(_, sense):
            switch sense {
            case .changes?:
                return String(localized: "The words of this surah whose readings differ in meaning, with who reads each way. Tap a place to open it in the Qiraat Explorer.")
            case .same?:
                return String(localized: "The words of this surah the ten read in more than one way with one meaning. Tap a place to open it in the Qiraat Explorer.")
            default:
                return String(localized: "Every word of this surah the ten read in more than one way, with who reads each way. Tap a place to open it in the Qiraat Explorer.")
            }
        }
    }
}

// MARK: - The prints

/// What each of the nineteen prints marks against Hafs, and how each counts its ayahs.
struct QiraatPrintNumbers {
    /// The Quran end to end for one riwayah: the ayahs, numbered through the whole Quran, where it has
    /// another word than Hafs.
    struct Strip {
        let voice: QiraatRoster.Voice
        let ayahs: [Int]
    }

    static let quranAyahs = ScriptureCitations.ayahCounts.reduce(0, +)
    /// The Quran's ayah number where each surah starts (Hafs's count).
    static let surahStarts: [Int] = {
        var starts: [Int] = [], at = 0
        for count in ScriptureCitations.ayahCounts {
            starts.append(at)
            at += count
        }
        return starts
    }()

    static func surahName(_ surah: Int) -> String {
        QuranData.shared.surah(surah)?.displayName ?? String(localized: "Surah \(surah)")
    }

    static func place(_ global: Int) -> (surah: Int, ayah: Int) {
        let surah = (surahStarts.lastIndex { $0 <= global } ?? 0)
        return (surah + 1, global - surahStarts[surah] + 1)
    }

    static func strips() -> [Strip] {
        guard QiraatPlacesStore.isBundled else { return [] }
        let store = QiraatPlacesStore.shared
        return QiraatRoster.voices.filter { !$0.tag.isEmpty }.map { voice in
            var ayahs: [Int] = []
            for surah in 1...114 {
                for (ayah, words) in store.placesOffMain(surah: surah, tag: voice.tag)
                where QiraatPlacesStore.counts(words, everyDifference: false) {
                    ayahs.append(surahStarts[surah - 1] + ayah - 1)
                }
            }
            return Strip(voice: voice, ayahs: ayahs.sorted())
        }
    }
}

/// How a vowel leans in each print: wholly toward "eh" (imalah) or slightly (taqlil), in words.
struct QiraatLean: Identifiable {
    let voice: QiraatRoster.Voice
    let full: Int
    let slight: Int
    var id: String { voice.id }
}

/// One print's colour code as a window: a pane for each thing it marks, as large as the words it marks.
struct QiraatWindow: Identifiable {
    struct Pane: Equatable {
        let key: String
        let name: String
        let words: Int
        let color: Color
    }

    let voice: QiraatRoster.Voice
    let panes: [Pane]
    var id: String { voice.id }
    var words: Int { panes.reduce(0) { $0 + $1.words } }
}

struct QiraatSoundNumbers {
    let leans: [QiraatLean]
    let windows: [QiraatWindow]

    static func make() -> QiraatSoundNumbers {
        let store = QiraahTajweedStore.shared
        var leans: [QiraatLean] = []
        var windows: [QiraatWindow] = []
        for voice in QiraatRoster.voices {
            let marks = leanMarks[voice.tag] ?? (full: 0, slight: 0)
            leans.append(QiraatLean(voice: voice, full: marks.full, slight: marks.slight))
            // Hafs's print has no colour code: the others are marked against him.
            guard !voice.tag.isEmpty else { continue }
            let counts = store.ruleWordCounts(for: voice.tag)
            let panes = store.legend(for: voice.tag).compactMap { entry -> QiraatWindow.Pane? in
                guard let words = counts[entry.key], words > 0 else { return nil }
                return QiraatWindow.Pane(key: entry.key, name: entry.english.localizedDisplay, words: words, color: entry.color)
            }
            .sorted { $0.words > $1.words }
            windows.append(QiraatWindow(voice: voice, panes: panes))
        }
        return QiraatSoundNumbers(leans: leans, windows: windows)
    }

    /// The filled dots (the full tilt) and the hollow ones (the slight) counted in each riwayah's text,
    /// as Riwaayaat on the Page lists them. Hafs's one is مَجۡر۪ىٰهَا (11:41).
    static let leanMarks: [String: (full: Int, slight: Int)] = [
        Settings.Riwayah.duriKisai: (1956, 0), Settings.Riwayah.khalaf: (1922, 0), Settings.Riwayah.khallad: (1911, 0),
        Settings.Riwayah.warsh: (0, 1877), Settings.Riwayah.idris: (1871, 0), Settings.Riwayah.ishaq: (1871, 0),
        Settings.Riwayah.abuHarith: (1608, 0), Settings.Riwayah.duri: (748, 626), Settings.Riwayah.susi: (620, 593),
        Settings.Riwayah.ibnDhakwan: (374, 0), Settings.Riwayah.ruways: (92, 0), Settings.Riwayah.shubah: (79, 0),
        Settings.Riwayah.qunbul: (0, 15), Settings.Riwayah.buzzi: (0, 15), Settings.Riwayah.hisham: (13, 0),
        Settings.Riwayah.ibnJammaz: (4, 0), Settings.Riwayah.ibnWardan: (4, 0), Settings.Riwayah.qaloon: (1, 3),
        Settings.Riwayah.rawh: (3, 0), Settings.Riwayah.hafsTag: (1, 0),
    ]
}

/// How each text counts its ayahs, surah by surah, against the Kufan count Hafs is printed by.
struct QiraatCountNumbers {
    struct Line: Identifiable {
        let id: String
        /// Those who count so, as the callout names them.
        let names: String
        let voices: [Int]
        let total: Int
        /// The count less the Kufan one, running, after each surah.
        let drift: [Int]
        let perSurah: [Int]
        let color: Color
    }

    let lines: [Line]
    /// For each surah, its fewest and most ayahs among the texts.
    let range: [ClosedRange<Int>]
    /// Words and ayahs of each of the twenty texts.
    let texts: [(voice: QiraatRoster.Voice, words: Int, ayahs: Int)]

    var surahsAlike: Int { range.filter { $0.lowerBound == $0.upperBound }.count }

    /// `QiraatTextAnalysis.rows`, by riwayah.
    static let rowTags: [String] = [
        Settings.Riwayah.qaloon, Settings.Riwayah.warsh, Settings.Riwayah.buzzi, Settings.Riwayah.qunbul,
        Settings.Riwayah.duri, Settings.Riwayah.susi, Settings.Riwayah.hisham, Settings.Riwayah.ibnDhakwan,
        Settings.Riwayah.shubah, Settings.Riwayah.hafsTag, Settings.Riwayah.khalaf, Settings.Riwayah.khallad,
        Settings.Riwayah.abuHarith, Settings.Riwayah.duriKisai, Settings.Riwayah.ibnWardan, Settings.Riwayah.ibnJammaz,
        Settings.Riwayah.ruways, Settings.Riwayah.rawh, Settings.Riwayah.ishaq, Settings.Riwayah.idris,
    ]

    static func make() -> QiraatCountNumbers {
        let kufan = ScriptureCitations.ayahCounts
        var groups: [[Int]: [QiraatRoster.Voice]] = [:]
        var tables: [[Int]] = []
        for voice in QiraatRoster.voices {
            let pages = voice.tag.isEmpty ? nil : QiraahTajweedStore.shared.pageTable(for: voice.tag)
            let table = pages.map { pages in (1...114).map { pages[$0]?.count ?? kufan[$0 - 1] } } ?? kufan
            groups[table, default: []].append(voice)
            tables.append(table)
        }
        var lines: [Line] = []
        for (table, voices) in groups {
            var running = 0
            var drift: [Int] = []
            for surah in table.indices {
                running += table[surah] - kufan[surah]
                drift.append(running)
            }
            lines.append(Line(id: voices[0].id, names: QiraatRoster.readers(voices.map(\.tag)), voices: voices.map(\.index),
                              total: table.reduce(0, +), drift: drift, perSurah: table, color: voices[0].color))
        }
        lines.sort { (a: Line, b: Line) -> Bool in a.total == b.total ? a.voices[0] < b.voices[0] : a.total > b.total }
        let range = kufan.indices.map { surah -> ClosedRange<Int> in
            let counts = tables.map { $0[surah] }
            return (counts.min() ?? 0)...(counts.max() ?? 0)
        }
        let texts = QiraatRoster.voices.compactMap { voice -> (voice: QiraatRoster.Voice, words: Int, ayahs: Int)? in
            guard let at = rowTags.firstIndex(of: voice.tag) else { return nil }
            let row = QiraatTextAnalysis.rows[at]
            return (voice, row.words, row.ayahs)
        }
        return QiraatCountNumbers(lines: lines, range: range, texts: texts)
    }
}
#endif
