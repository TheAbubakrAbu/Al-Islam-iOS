#if os(iOS)
import Foundation

/// How each riwayah's text stands beside Hafs's, word by word: how many of his words it says otherwise and
/// why, how many it writes with other letters once the marks are off, and where a word read differently has
/// its English. Counted ahead of time from the app's twenty texts (Scripts/build_qiraat_word_counts.py, which
/// also names the source of every place the letters part at); the pages only add up and draw.
struct QiraatWordCounts: Sendable {
    /// How many of Hafs's words, one count a word for how it is said and one for how it is written.
    struct Counts: Sendable, Equatable {
        /// Said as another word or another form of it: another vowel, letter, or build.
        var word = 0
        /// A vowel leaned towards another (imalah, taqlil, ishmam).
        var lean = 0
        /// A hamzah eased, dropped, or moved.
        var hamzah = 0
        /// Merged into the next word, or joined to it on another vowel.
        var joining = 0
        /// The ending of a pronoun: a joined meem, a drawn-out haa, the speaker's yaa.
        var ending = 0
        /// Only the length of a vowel.
        var length = 0
        /// The same letters under other dots.
        var dots = 0
        /// Letters the copies ʿUthman sent to the cities have in some and not in others.
        var city = 0
        /// The same letters, divided into words or joined another way.
        var joined = 0
        /// A long vowel written as a letter in one and as a small sign in the other.
        var long = 0

        init() {}

        init(_ row: [Int]) {
            guard row.count == 10 else { return }
            word = row[0]; lean = row[1]; hamzah = row[2]; joining = row[3]; ending = row[4]; length = row[5]
            dots = row[6]; city = row[7]; joined = row[8]; long = row[9]
        }

        /// Words said by one of the reader's own rules and otherwise the same.
        var rules: Int { lean + hamzah + joining + ending + length }
        /// Words said otherwise in any way.
        var said: Int { word + rules }
        /// Words whose bare letters, without a dot or a mark, are other than Hafs's.
        var bare: Int { city + joined + long }
        /// Words whose letters differ, dots included.
        var letters: Int { bare + dots }

        static func + (a: Self, b: Self) -> Self {
            var sum = Self()
            sum.word = a.word + b.word; sum.lean = a.lean + b.lean; sum.hamzah = a.hamzah + b.hamzah
            sum.joining = a.joining + b.joining; sum.ending = a.ending + b.ending; sum.length = a.length + b.length
            sum.dots = a.dots + b.dots; sum.city = a.city + b.city; sum.joined = a.joined + b.joined; sum.long = a.long + b.long
            return sum
        }
    }

    struct Riwayah: Sendable, Identifiable {
        let tag: String
        /// The words of its whole text.
        let words: Int
        /// By surah, 1 first.
        let surahs: [Counts]
        let total: Counts
        var id: String { tag }
    }

    /// A place where the bare letters part, spelling aside.
    struct Place: Sendable, Identifiable, Hashable {
        enum Kind: String, Sendable { case city, joined }

        let id: Int
        let surah: Int
        let ayah: Int
        let kind: Kind
        /// Hafs's form and the other one, each as Hafs's print writes it.
        let hafs: String
        let other: String
        let hafsEnglish: String
        let otherEnglish: String
        /// Who reads the other form.
        let readers: [String]
        /// The cities whose copies have the other form (`QiraatCopyCity`), and the page of al-Muqniʿ that says so.
        let cities: [QiraatCopyCity]
        let page: Int?

        var reference: String { "\(surah):\(ayah)" }
        var oneMeaning: Bool { hafsEnglish == otherEnglish }
    }

    /// Two readings of a word that the table of readings explains at another ayah.
    struct Alike: Sendable {
        /// The word of the Hafs ayah, by its tokens.
        let token: Int
        let surah: Int
        let ayah: Int
        /// Which of that ayah's rows, and which of the row's readings are Hafs's and the other.
        let row: Int
        let hafs: Int
        let other: Int
        let tags: Set<String>
    }

    /// An imam's two narrators beside each other.
    struct Pair: Sendable, Identifiable {
        let first: String
        let second: String
        /// Words the two say differently, and how many of those are another word or form.
        let said: Int
        let word: Int
        var id: String { first }
    }

    /// Where the words read differently have their English: a row of their own, another ayah's row, or Hafs's
    /// own meaning, the word being only said another way.
    struct Meanings: Sendable {
        let words: Int
        let row: Int
        let elsewhere: Int
        let same: Int
    }

    let hafsWords: Int
    let hafsSurahs: [Int]
    /// Every riwayah but Hafs, imam by imam.
    let riwayat: [Riwayah]
    let places: [Place]
    let pairs: [Pair]
    let meanings: Meanings
    private let alike: [String: [Alike]]
    private let quoted: [String: [[Int]]]
    private let own: [String: [Int]]

    /// Read once, on whichever thread asks first (a few milliseconds); nil without the pack.
    static let shared: QiraatWordCounts? = load()

    func riwayah(_ tag: String) -> Riwayah? {
        let tag = Settings.Riwayah.canonicalTag(tag)
        return riwayat.first { $0.tag == tag }
    }

    func alike(surah: Int, ayah: Int) -> [Alike] { alike["\(surah):\(ayah)"] ?? [] }

    /// The ayah's own row that quotes this word among several, where the row's place names only its first.
    func quotingRow(surah: Int, ayah: Int, token: Int) -> Int? {
        quoted["\(surah):\(ayah)"]?.first { $0.count == 2 && $0[0] == token }?[1]
    }

    /// The ayah's words, by token, that some riwayah says another way and the meaning stays.
    func sameWords(surah: Int, ayah: Int) -> [Int] { own["\(surah):\(ayah)"] ?? [] }

    private static func load() -> QiraatWordCounts? {
        guard let root = ThemesPack.json("QiraatWordCounts") as? [String: Any],
              let hafs = root["hafs"] as? [String: Any], let hafsWords = hafs["w"] as? Int,
              let hafsSurahs = hafs["s"] as? [Int],
              let rawRiwayat = root["riwayat"] as? [String: [String: Any]],
              let rawPlaces = root["places"] as? [[String: Any]],
              let rawPairs = root["pairs"] as? [[String: Any]],
              let meanings = root["meanings"] as? [String: Int] else { return nil }

        let riwayat = QiraatRoster.voices.compactMap { voice -> Riwayah? in
            guard let raw = rawRiwayat[voice.tag], let words = raw["w"] as? Int, let rows = raw["s"] as? [[Int]] else { return nil }
            let surahs = rows.map(Counts.init)
            return Riwayah(tag: voice.tag, words: words, surahs: surahs, total: surahs.reduce(Counts(), +))
        }
        let places = rawPlaces.enumerated().compactMap { index, raw -> Place? in
            guard let surah = raw["s"] as? Int, let ayah = raw["a"] as? Int,
                  let kind = (raw["k"] as? String).flatMap(Place.Kind.init),
                  let hafs = raw["h"] as? String, let other = raw["o"] as? String else { return nil }
            return Place(id: index, surah: surah, ayah: ayah, kind: kind, hafs: hafs, other: other,
                         hafsEnglish: bareQuotes(raw["he"] as? String ?? ""), otherEnglish: bareQuotes(raw["oe"] as? String ?? ""),
                         readers: raw["r"] as? [String] ?? [],
                         cities: (raw["c"] as? [String] ?? []).compactMap(QiraatCopyCity.init),
                         page: raw["p"] as? Int)
        }
        let pairs = rawPairs.compactMap { raw -> Pair? in
            guard let a = raw["a"] as? String, let b = raw["b"] as? String,
                  let said = raw["said"] as? Int, let word = raw["word"] as? Int else { return nil }
            return Pair(first: a, second: b, said: said, word: word)
        }
        // The pack's bits follow its own order of the riwayat, which is the order its pairs and rows are built in.
        let order = root["order"] as? [String] ?? []
        var alike: [String: [Alike]] = [:]
        for (key, rows) in root["alike"] as? [String: [[Any]]] ?? [:] {
            alike[key] = rows.compactMap { row -> Alike? in
                guard row.count == 6, let token = row[0] as? Int, let place = row[1] as? String, let number = row[2] as? Int,
                      let hafs = row[3] as? Int, let other = row[4] as? Int, let bits = row[5] as? Int else { return nil }
                let parts = place.split(separator: ":").compactMap { Int($0) }
                guard parts.count == 2 else { return nil }
                return Alike(token: token, surah: parts[0], ayah: parts[1], row: number, hafs: hafs, other: other,
                             tags: Set(order.indices.filter { bits & (1 << $0) != 0 }.map { order[$0] }))
            }
        }
        return QiraatWordCounts(
            hafsWords: hafsWords, hafsSurahs: hafsSurahs, riwayat: riwayat, places: places, pairs: pairs,
            meanings: Meanings(words: meanings["words"] ?? 0, row: meanings["row"] ?? 0,
                               elsewhere: meanings["elsewhere"] ?? 0, same: meanings["same"] ?? 0),
            alike: alike, quoted: root["quoted"] as? [String: [[Int]]] ?? [:], own: root["own"] as? [String: [Int]] ?? [:])
    }

    /// The table's English without the quotation marks it stands in.
    private static func bareQuotes(_ text: String) -> String {
        text.trimmingCharacters(in: CharacterSet(charactersIn: "“”\" "))
    }
}

/// The cities whose copies of the mushaf ad-Dani describes in al-Muqniʿ.
enum QiraatCopyCity: String, CaseIterable, Sendable, Identifiable {
    case madinah = "Madinah", makkah = "Makkah", kufah = "Kufah", basrah = "Basrah", sham = "Sham"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .madinah: return String(localized: "Madinah")
        case .makkah: return String(localized: "Makkah")
        case .kufah: return String(localized: "Kufah")
        case .basrah: return String(localized: "Basrah")
        case .sham: return String(localized: "Sham")
        }
    }

    /// The city an imam taught in, whose copy his reading is held beside.
    static func of(teacher: String) -> QiraatCopyCity? {
        switch teacher {
        case Settings.Riwayah.nafiTeacher, Settings.Riwayah.abiJafarTeacher: return .madinah
        case Settings.Riwayah.ibnKathirTeacher: return .makkah
        case Settings.Riwayah.abiAmrTeacher, Settings.Riwayah.yaqubTeacher: return .basrah
        case Settings.Riwayah.ibnAmirTeacher: return .sham
        case Settings.Riwayah.asimTeacher, Settings.Riwayah.hamzahTeacher, Settings.Riwayah.kisaiTeacher,
             Settings.Riwayah.khalafAshirTeacher: return .kufah
        default: return nil
        }
    }
}
#endif
