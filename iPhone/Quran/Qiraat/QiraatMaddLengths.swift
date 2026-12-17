#if os(iOS)
import Foundation

// How long each of the twenty holds each madd, and the madds of one ayah reader by reader (Abu,
// 2026-12-15: "I want you to put the mudud for all the qiraat, do research, make sure it's all right").
//
// The measures are ash-Shatibi's and, for the last three imams, ad-Durrah's, as Abd al-Fattah al-Qadi sets
// them out: al-Wafi pp. 73 to 83 (the seven) and al-Budur az-Zahirah 1/16 to 20 (the ten). Ash-Shatibi
// taught two lengths for the joined madd, 6 and 4. Asim is also taught at 5, ad-Dani's measure for him, and
// the app's own tajweed lessons give both.

/// A length in counts: one, or those transmitted to choose from, shortest first.
struct QiraatMaddLength: Hashable {
    let counts: [Int]

    init(_ counts: Int...) { self.counts = counts }

    var longest: Int { counts.last ?? 0 }
    var shortest: Int { counts.first ?? 0 }

    /// "6", "2·4·6": for a box of a table. Arabic's zero is a dot, so there the numbers stand apart by its
    /// comma (and a mark that keeps the shortest on the right).
    var short: String {
        counts.map { $0.formatted() }.joined(separator: AppLanguage.isArabicScript ? "،\u{200F}" : "·")
    }

    /// "6 counts", "4 or 5 counts", "2, 4 or 6 counts".
    var label: String {
        switch counts.count {
        case 3: return String(localized: "\(counts[0]), \(counts[1]) or \(counts[2]) counts long")
        case 2: return String(localized: "\(counts[0]) or \(counts[1]) counts long")
        // "long" keeps it a key of its own: "%lld counts" is how many times a dhikr is said.
        default: return String(localized: "\(longest) counts long")
        }
    }
}

extension QiraatMaddKind {
    /// The name a student learns it by.
    var name: String {
        switch self {
        case .muttasil: return String(localized: "madd.muttasil", defaultValue: "Muttasil")
        case .munfasil: return String(localized: "madd.munfasil", defaultValue: "Munfasil")
        case .lazim: return String(localized: "madd.lazim", defaultValue: "Laazim")
        case .badal: return String(localized: "madd.badal", defaultValue: "Badal")
        case .lin: return String(localized: "madd.lin", defaultValue: "Leen")
        }
    }

    /// What the name means.
    var meaning: String {
        switch self {
        case .muttasil: return String(localized: "madd.muttasil.meaning", defaultValue: "the joined")
        case .munfasil: return String(localized: "madd.munfasil.meaning", defaultValue: "the separated")
        case .lazim: return String(localized: "madd.lazim.meaning", defaultValue: "the necessary")
        case .badal: return String(localized: "madd.badal.meaning", defaultValue: "hamzah first")
        case .lin: return String(localized: "madd.lin.meaning", defaultValue: "a soft letter")
        }
    }

    /// The word that shows it best.
    var example: String {
        switch self {
        case .muttasil: return "جَآءَ"
        case .munfasil: return "بِمَآ أُنزِلَ"
        case .lazim: return "ٱلضَّآلِّينَ"
        case .badal: return "ءَامَنُواْ"
        case .lin: return "شَيۡءٖ"
        }
    }
}

enum QiraatMaddLengths {
    private typealias Riwayah = Settings.Riwayah

    private static let longest: Set<String> = [Riwayah.warsh, Riwayah.khalaf, Riwayah.khallad]
    private static let asim: Set<String> = [Riwayah.hafsTag, Riwayah.shubah]
    /// Those who keep the separated madd at two. Qalun and ad-Duri (of Abu Amr) have both.
    private static let kept: Set<String> = [
        Riwayah.buzzi, Riwayah.qunbul, Riwayah.susi, Riwayah.ibnWardan, Riwayah.ibnJammaz, Riwayah.ruways, Riwayah.rawh,
    ]
    private static let both: Set<String> = [Riwayah.qaloon, Riwayah.duri]

    /// How long `tag` holds it, reading on. Nil where he has no madd at all: the soft letter, for all but Warsh.
    static func length(_ kind: QiraatMaddKind, _ tag: String) -> QiraatMaddLength? {
        switch kind {
        case .muttasil:
            return longest.contains(tag) ? .init(6) : asim.contains(tag) ? .init(4, 5) : .init(4)
        case .munfasil:
            if longest.contains(tag) { return .init(6) }
            if asim.contains(tag) { return .init(4, 5) }
            return kept.contains(tag) ? .init(2) : both.contains(tag) ? .init(2, 4) : .init(4)
        case .lazim:
            return .init(6)
        case .badal:
            return tag == Riwayah.warsh ? .init(2, 4, 6) : .init(2)
        case .lin:
            return tag == Riwayah.warsh ? .init(4, 6) : nil
        }
    }

    /// Those who hold it alike.
    struct Hold: Identifiable, Equatable {
        let length: QiraatMaddLength
        let tags: [String]
        /// Most of those asked about: "Everyone else", not a list of fifteen names.
        var isTheRest = false
        var id: [Int] { length.counts }

        var readers: String { isTheRest ? String(localized: "Everyone else") : QiraatRoster.readers(tags) }
    }

    /// `tags` by how long they hold it, the longest first and "everyone else" last.
    static func holds(_ kind: QiraatMaddKind, _ tags: [String]) -> [Hold] {
        var groups: [QiraatMaddLength: [String]] = [:]
        for tag in tags { if let length = length(kind, tag) { groups[length, default: []].append(tag) } }
        var holds = groups.map { Hold(length: $0.key, tags: $0.value) }
            .sorted { ($0.length.longest, $0.length.shortest) > ($1.length.longest, $1.length.shortest) }
        if holds.count > 1, let most = holds.indices.max(by: { holds[$0].tags.count < holds[$1].tags.count }),
           holds[most].tags.count >= 4, holds[most].tags.count * 2 > tags.count {
            var rest = holds.remove(at: most)
            rest.isTheRest = true
            holds.append(rest)
        }
        return holds
    }

    /// A row of the table: an imam where his two narrators hold every madd alike, else each on his own.
    struct Row: Identifiable, Equatable {
        let tags: [String]
        let name: String
        let imam: Int
        /// The imam's id, or the narrator's tag.
        let door: QiraatNumbersDoor
        var id: String { tags.joined(separator: "|") }
    }

    static let rows: [Row] = QiraatRoster.imams.flatMap { imam -> [Row] in
        let voices = imam.voices
        let alike = Set(voices.map { voice in QiraatMaddKind.allCases.map { length($0, voice.tag) } }).count == 1
        if alike { return [Row(tags: voices.map(\.tag), name: imam.name, imam: imam.index, door: .imam(imam.id))] }
        return voices.map { Row(tags: [$0.tag], name: $0.fullName, imam: imam.index, door: .narrator($0.tag)) }
    }

    /// How many words of the Quran hold each: the first three in Hafs's text, the last two in Warsh's.
    /// Counted by `QiraatMaddFinder` and pinned by `QiraatMaddTests`.
    static let words: [QiraatMaddKind: Int] = [.munfasil: 3_216, .muttasil: 1_949, .badal: 1_777, .lin: 302, .lazim: 132]
}

// MARK: - The madds of one ayah

/// One madd in one reader's text of an ayah, by the Hafs word it stands at.
struct QiraatMaddSpot: Equatable {
    let kind: QiraatMaddKind
    /// The Hafs word it begins in, and how many more words it runs over.
    let word: Int
    let over: Int
    /// As his own text writes it.
    let text: String

    fileprivate var place: Int { word * 4 + min(over, 3) }
}

/// The madds of one kind in an ayah, the words gathered by who reads them so.
struct QiraatMaddEntry: Identifiable, Equatable {
    struct Word: Identifiable, Equatable {
        let id: Int
        let text: String
        /// Whose text it is set from, for its face.
        let fontTag: String
    }

    struct Group: Identifiable, Equatable {
        let tags: [String]
        /// Every reader compared has these madds.
        let isEveryone: Bool
        var words: [Word]
        var id: Int { words.first?.id ?? 0 }
    }

    let kind: QiraatMaddKind
    let groups: [Group]
    /// Those of the compared who have a madd of this kind here.
    let readers: [String]
    /// Those who drop or soften the hamzah that made a joined madd here, so that it became a separated one
    /// (جَآ أَجَلُهُمۡ): for them it may be 2 or keep its length.
    var dropped: [String] = []

    var id: QiraatMaddKind { kind }
    var count: Int { groups.reduce(0) { $0 + $1.words.count } }

    /// `spots` by reader, gathered for the readers asked about, in their order (the first is whose words are shown).
    static func entries(_ spots: [String: [QiraatMaddSpot]], tags: [String]) -> [QiraatMaddEntry] {
        let available = tags.filter { spots[$0] != nil }
        func joined(_ tag: String) -> Set<Int> { Set((spots[tag] ?? []).filter { $0.kind == .muttasil }.map(\.word)) }
        let hafs = joined(Settings.Riwayah.hafsTag)
        return QiraatMaddKind.allCases.compactMap { kind in
            var words: [Int: (word: Word, tags: [String])] = [:]
            for tag in available {
                for spot in spots[tag] ?? [] where spot.kind == kind {
                    if words[spot.place] == nil {
                        words[spot.place] = (Word(id: spot.place, text: spot.text, fontTag: tag), [tag])
                    } else if words[spot.place]?.tags.last != tag {
                        words[spot.place]?.tags.append(tag)
                    }
                }
            }
            guard !words.isEmpty else { return nil }
            var groups: [Group] = []
            for (_, entry) in words.sorted(by: { $0.key < $1.key }) {
                if let index = groups.firstIndex(where: { $0.tags == entry.tags }) {
                    groups[index].words.append(entry.word)
                } else {
                    groups.append(Group(tags: entry.tags, isEveryone: entry.tags.count == available.count, words: [entry.word]))
                }
            }
            // What everyone has comes first; the rest keep the ayah's order.
            let ordered = groups.filter(\.isEveryone) + groups.filter { !$0.isEveryone }
            let has = Set(groups.flatMap(\.tags))
            let dropped = kind != .munfasil ? [] : available.filter { tag in
                let lost = hafs.subtracting(joined(tag))
                return (spots[tag] ?? []).contains { $0.kind == .munfasil && $0.over > 0 && lost.contains($0.word) }
            }
            return QiraatMaddEntry(kind: kind, groups: ordered, readers: available.filter(has.contains), dropped: dropped)
        }
    }
}

extension QiraatMaddSpot {
    /// Every madd of the place, reader by reader, each found in his own text. Hafs is "".
    static func spots(hafsTokens: [QiraatWordDiff.Token], sides: [QiraatPlaceSide]) -> [String: [QiraatMaddSpot]] {
        let hafs = hafsTokens.map(\.text)
        var out: [String: [QiraatMaddSpot]] = [
            Settings.Riwayah.hafsTag: spots(QiraatMaddFinder.madds(in: hafs), words: hafs, owner: Array(hafs.indices), count: hafs.count),
        ]
        for side in sides {
            guard let change = side.change else { continue }
            let words = change.diff.riwayah.map(\.text)
            // Which Hafs word each of his stands at, and back.
            var owner = [Int](repeating: -1, count: words.count)
            var pairs: [Int: Int] = [:]
            for unit in QiraatAlignment.units(of: change, everyDifference: true) {
                for (step, word) in unit.riwayah.enumerated() where owner.indices.contains(word) {
                    let at = unit.hafs.isEmpty ? unit.hafs.lowerBound : min(unit.hafs.lowerBound + step, unit.hafs.upperBound - 1)
                    owner[word] = at - side.hafsBase
                    if !unit.hafs.isEmpty, pairs[at] == nil { pairs[at] = word }
                }
            }
            var madds = QiraatMaddFinder.madds(in: words)
            if side.tag == Settings.Riwayah.warsh {
                madds += QiraatMaddFinder.warsh(in: words, hafs: change.diff.hafs.map(\.text), pairs: pairs)
            }
            // Qunbul reads 75:1 لَأُقۡسِمُ: the alif is written and not said, and his text here has no mark for it.
            if side.tag == Settings.Riwayah.qunbul, hafs.count > 2, hafs[0].hasPrefix("لَآ"), hafs[2].hasPrefix("بِيَوۡمِ") {
                madds.removeAll { $0.words.lowerBound == 0 }
            }
            out[side.tag] = spots(madds, words: words, owner: owner, count: hafs.count)
        }
        return out
    }

    private static func spots(_ madds: [QiraatMadd], words: [String], owner: [Int], count: Int) -> [QiraatMaddSpot] {
        madds.compactMap { madd in
            // A text that runs two of Hafs's ayahs together keeps the words of this one.
            let at = owner[madd.words.lowerBound], end = owner[madd.words.upperBound]
            guard (0..<count).contains(at), (0..<count).contains(end) else { return nil }
            let text = madd.words.map { QiraatTint.withoutStopSigns(words[$0]).trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }.joined(separator: " ")
            return QiraatMaddSpot(kind: madd.kind, word: at, over: madd.words.count - 1, text: text)
        }
    }
}
#endif
