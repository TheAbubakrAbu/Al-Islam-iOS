#if os(iOS)
import Foundation

// The rules of a reading in one ayah, set out as its madds are: the words, and who says them how (Abu, 2026-12-29:
// "I like the mudud stuff can we do that with other things too"). A madd is one habit of a reader among many. The
// others are what he does with a hamzah, a vowel that leans, the meem and the haa of a pronoun, a letter that goes
// into the next, a raa or a laam said light or heavy, a breath held. They run through a whole reading and change no
// word's meaning.
//
// Nothing here is told from memory. Each is read off the reader's own text of the ayah: its signs (a dot under a
// letter that leans, a small waw after a meem, a shaddah where a letter went in) set beside Hafs's words, and, where
// no sign says it, the colour his printed mushaf gives the word (`QiraatChange.riwayahRuleKeys`). The one thing added
// is Qalun's meem, which his mushaf prints resting and is transmitted both ways (`QiraahOwnWay` says so too).

enum QiraatRuleKind: String, CaseIterable, Identifiable {
    case hamzah, moved, added
    case lean, lips
    case meem, pronoun, dammah
    case merging, noHum, doubled, hum
    case sad, raa, laam
    case sakt
    case openYaa, addedYaa

    var id: String { rawValue }

    var name: String {
        switch self {
        case .hamzah: return String(localized: "Easing a Hamzah")
        case .moved: return String(localized: "Moving Its Vowel")
        case .added: return String(localized: "Sounding a Hamzah")
        case .lean: return String(localized: "Leaning a Vowel")
        case .lips: return String(localized: "Rounding the Lips")
        case .meem: return String(localized: "Joining the Meem")
        case .pronoun: return String(localized: "Joining the Haa")
        case .dammah: return String(localized: "A Dammah on the Haa")
        case .merging: return String(localized: "Merging Two Letters")
        case .noHum: return String(localized: "Merging With No Hum")
        case .doubled: return String(localized: "Doubling a Taa")
        case .hum: return String(localized: "Keeping the Hum")
        case .sad: return String(localized: "Blending the Saad")
        case .raa: return String(localized: "A Light Raa")
        case .laam: return String(localized: "A Heavy Laam")
        case .sakt: return String(localized: "Holding the Breath")
        case .openYaa: return String(localized: "An Open Yaa")
        case .addedYaa: return String(localized: "An Added Yaa")
        }
    }

    /// The legend's key for it, whose color its letters wear, or the prints' "differs from Hafs" where no legend names it.
    func legendKey(_ way: QiraatRuleWay = .plain) -> String {
        switch self {
        case .lean: return way == .slight ? "taqlil" : "imalah"
        case .meem: return "silah_meem"
        case .pronoun, .dammah: return "ha_dhamir"
        case .merging, .noHum: return "idgham"
        case .doubled: return "tashdid_ta"
        case .hum: return "ghunnah_kha_ghayn"
        case .sad: return "ishmam_sad"
        case .raa: return "raa_muraqqaqah"
        case .laam: return "lam_mughallazah"
        case .sakt: return "sakt"
        case .hamzah, .moved, .added, .lips, .openYaa, .addedYaa: return QiraatTint.unnamedRule
        }
    }

    /// The teachers' word for it, where a student will meet one.
    var term: String? {
        switch self {
        case .hamzah: return String(localized: "takhfif")
        case .moved: return String(localized: "naql")
        case .lean: return String(localized: "imalah and taqlil")
        case .lips: return String(localized: "ishmam")
        case .meem, .pronoun: return String(localized: "silah")
        case .merging, .noHum: return String(localized: "idgham")
        case .hum: return String(localized: "ghunnah")
        case .sad: return String(localized: "ishmam")
        case .raa: return String(localized: "tarqiq")
        case .laam: return String(localized: "taghlidh")
        case .sakt: return String(localized: "sakt")
        case .added, .dammah, .doubled, .openYaa, .addedYaa: return nil
        }
    }

    /// What is heard, in one line.
    var meaning: String {
        switch self {
        case .hamzah: return String(localized: "The catch in the throat is softened, turned into a long vowel, or dropped.")
        case .moved: return String(localized: "The resting letter before a hamzah takes its vowel, and the hamzah goes.")
        case .added: return String(localized: "A hamzah is said where others have a waw, a ya or nothing.")
        case .lean: return String(localized: "The aa tilts toward ee: fully, or only a little.")
        case .lips: return String(localized: "The lips round for a dammah while another sound is said.")
        case .meem: return String(localized: "The meem of \"you\" and \"them\" is joined to the next word with a long oo.")
        case .pronoun: return String(localized: "The haa of \"him\" is joined with a long oo or ee.")
        case .dammah: return String(localized: "The haa after a ya or a kasrah is said hu, not hi.")
        case .merging: return String(localized: "The first letter is not said: the second is doubled in its place.")
        case .noHum: return String(localized: "A noon goes into a waw or a ya with nothing through the nose.")
        case .doubled: return String(localized: "The taa that opens a word is doubled after the word before it.")
        case .hum: return String(localized: "A noon before خ or غ is hidden with a hum, not said clearly.")
        case .sad: return String(localized: "The saad is said with a touch of zay.")
        case .raa: return String(localized: "The raa is said thin where others say it full.")
        case .laam: return String(localized: "The laam is said full, as in the name of Allah.")
        case .sakt: return String(localized: "A short pause without a breath, then on.")
        case .openYaa: return String(localized: "The ya of \"me\" or \"my\" takes a fathah instead of being held long.")
        case .addedYaa: return String(localized: "A long ee is said at the end, where the page of others has only a kasrah.")
        }
    }
}

/// How a rule is done, where a rule is done more ways than one.
enum QiraatRuleWay: Int, Comparable {
    case plain, full, slight, softened, turned, joined, either

    static func < (one: Self, other: Self) -> Bool { one.rawValue < other.rawValue }

    /// Nil where doing it at all is the whole of it.
    var label: String? {
        switch self {
        case .plain: return nil
        case .full: return String(localized: "Fully")
        case .slight: return String(localized: "Slightly")
        case .softened: return String(localized: "Softened")
        case .turned: return String(localized: "Turned or dropped")
        case .joined: return String(localized: "Joined")
        case .either: return String(localized: "Either way")
        }
    }
}

/// One rule at one place of an ayah, in one reader's text.
struct QiraatRuleSpot: Equatable {
    let kind: QiraatRuleKind
    let way: QiraatRuleWay
    /// The Hafs word it begins in, and how many more words it runs over.
    let word: Int
    let over: Int
    /// As his own text writes it.
    let text: String
    /// The Hafs word whose hamzah it is: the second of the two where its vowel goes to the word before.
    var bearer: Int? = nil
    /// The letters of `text` his print colours for the rule, and Hafs's own words, which tell them where it colours none.
    var letters: [NSRange] = []
    var beside = ""

    /// The letters of `text` the rule is about.
    var marked: [NSRange] {
        guard letters.isEmpty else { return letters }
        if kind == .lean {
            return QiraatLetters.letters(of: text).filter { $0.dot == QiraatLetters.Sign.lean || $0.dot == QiraatLetters.Sign.slightLean }.map(\.span)
        }
        return beside.isEmpty ? [] : QiraatLetters.parting(beside, text).other
    }

    var place: Int { word * 4 + min(over, 3) }
    var words: ClosedRange<Int> { word...(word + over) }
}

/// Everything one reader's text says of the rules in an ayah.
struct QiraatRuleSpots: Equatable {
    var spots: [QiraatRuleSpot] = []
    /// The places where he plainly does the other thing: a yaa he holds long, a haa he does not join, a letter he does
    /// not merge. Hafs has some of each himself, and they are only news where someone does not do it. A letter that is
    /// gone into the next word's (as-Susi's فِيهِ هُدٗى) is neither.
    var against: [QiraatRuleKind: Set<Int>] = [:]

    func at(_ words: Set<Int>) -> QiraatRuleSpots {
        QiraatRuleSpots(spots: spots.filter { spot in words.contains(where: spot.words.contains) }, against: against)
    }
}

/// The rules of one kind in an ayah, the words gathered by who says them how.
struct QiraatRuleEntry: Identifiable, Equatable {
    struct Word: Identifiable, Equatable {
        let id: Int
        let text: String
        /// Whose text it is set from, for its face.
        let fontTag: String
        /// The letters the rule is about, in its color.
        var tint = QiraatTint.Spec()
    }

    struct Row: Identifiable, Equatable {
        let way: QiraatRuleWay
        let tags: [String]
        var id: Int { way.rawValue }
    }

    struct Group: Identifiable, Equatable {
        let rows: [Row]
        var words: [Word]
        var id: Int { words.first?.id ?? 0 }
    }

    let kind: QiraatRuleKind
    let groups: [Group]

    var id: QiraatRuleKind { kind }
    var count: Int { groups.reduce(0) { $0 + $1.words.count } }

    /// `spots` by reader, gathered for the readers asked about, in their order. What all of them do alike is left out.
    static func entries(_ spots: [String: QiraatRuleSpots], tags: [String]) -> [QiraatRuleEntry] {
        let available = tags.filter { spots[$0] != nil }
        guard available.count > 1 else { return [] }
        return QiraatRuleKind.allCases.compactMap { kind in
            var found: [Int: (texts: [QiraatRuleWay: Word], ways: [QiraatRuleWay: [String]])] = [:]
            for tag in available {
                for spot in spots[tag]?.spots ?? [] where spot.kind == kind {
                    var here = found[spot.place] ?? ([:], [:])
                    guard !here.ways.values.contains(where: { $0.contains(tag) }) else { continue }
                    here.ways[spot.way, default: []].append(tag)
                    if here.texts[spot.way] == nil {
                        let key = kind.legendKey(spot.way)
                        here.texts[spot.way] = Word(id: spot.place, text: spot.text, fontTag: tag,
                                                    tint: QiraatTint.Spec(rules: spot.marked.map { QiraatTint.Rule(range: $0, key: key, tag: tag) }))
                    }
                    found[spot.place] = here
                }
            }
            if kind == .openYaa || kind == .pronoun {
                found = found.filter { place, _ in available.contains { spots[$0]?.against[kind]?.contains(place) ?? false } }
            }
            if kind == .meem, available.contains(Settings.Riwayah.qaloon) {
                // Warsh joins it only before a hamzah: Qalun's choice is before any letter with a vowel, as the four join it.
                let four: Set<String> = [Settings.Riwayah.buzzi, Settings.Riwayah.qunbul, Settings.Riwayah.ibnWardan, Settings.Riwayah.ibnJammaz, Settings.Riwayah.warsh]
                for place in found.keys where found[place]?.ways[.joined]?.contains(where: four.contains) ?? false {
                    found[place]?.ways[.either] = [Settings.Riwayah.qaloon]
                }
            }
            var groups: [Group] = []
            for (_, entry) in found.sorted(by: { $0.key < $1.key }) {
                let rows = entry.ways.sorted { $0.key < $1.key }.map { Row(way: $0.key, tags: $0.value) }
                // The word as the first row's readers have it.
                guard rows.count > 1 || rows.first?.tags.count != available.count, let word = rows.lazy.compactMap({ entry.texts[$0.way] }).first else { continue }
                if let index = groups.firstIndex(where: { $0.rows == rows }) {
                    groups[index].words.append(word)
                } else {
                    groups.append(Group(rows: rows, words: [word]))
                }
            }
            return groups.isEmpty ? nil : QiraatRuleEntry(kind: kind, groups: groups)
        }
    }
}

// MARK: - Finding them

enum QiraatRuleFinder {
    private typealias Letters = QiraatLetters
    private typealias Sign = QiraatLetters.Sign

    /// A word taken apart once: what it sounds like, and the word as it is shown.
    private struct Word {
        let keys: [QiraatLetters.Key]
        let shown: String

        init(_ text: String) {
            // Ibn Kathir's print gives an eased hamzah a seat with no dots of its own (أَٮ۪نَّكُمُۥ, 6:19).
            keys = QiraatLetters.sound(String(String.UnicodeScalarView(text.unicodeScalars.map { $0.value == 0x066E ? "\u{0649}" : $0 })))
            // The stop signs go; the small seen of a held breath stays, being the rule itself.
            shown = String(String.UnicodeScalarView(text.unicodeScalars.filter { $0.value == 0x06DC || !TajweedRules.stopSignScalars.contains($0.value) }))
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }

        /// The hamzahs said in full.
        var hamzahs: Int { keys.reduce(0) { $0 + (QiraatRuleFinder.isFull($1) ? 1 : 0) } }
        /// The letters a hamzah can turn into left out.
        var frame: [Unicode.Scalar] { keys.map(\.base).filter { !["ء", "ا", "و", "ي"].contains($0) } }

        /// Near enough for a hamzah to be compared: the same consonants, but for one that is another, more or less
        /// (يُؤۡخَذُ, تُوخَذُ).
        func isNear(_ other: Word) -> Bool {
            let a = frame, b = other.frame
            if a.count == b.count { return zip(a, b).filter { $0 != $1 }.count <= 1 }
            let long = a.count > b.count ? a : b, short = a.count > b.count ? b : a
            return long.count == short.count + 1 && long.indices.contains { at in Array(long[..<at] + long[(at + 1)...]) == short }
        }

        /// The one with fewer hamzahs is the other with a hamzah dropped, softened or turned into a long letter, and
        /// nothing else: حُسۡنًا is no إِحۡسَٰنًا with its hamzah gone, but a word of its own.
        func isWithFewerHamzahs(than more: Word) -> Bool {
            let more = more.keys, fewer = keys
            func nearHamzah(_ i: Int) -> Bool { (i > 0 && isFull(more[i - 1])) || (i + 1 < more.count && isFull(more[i + 1])) }
            func vowel(_ key: QiraatLetters.Key) -> Set<UInt32> {
                let leans = key.marks.contains(Sign.lean) || key.marks.contains(Sign.slightLean)
                return key.marks.intersection(vowels.union(tanweens)).union(leans ? [Sign.fathah] : [])
            }
            func alike(_ i: Int, _ j: Int) -> Bool {
                let a = more[i], b = fewer[j]
                guard a.base == b.base else { return false }
                // Doubled for one and single for the other: another form of the verb (وَصَّىٰ, أَوۡصَىٰ), unless it is doubled for
                // the hamzah that followed it (جُزّٗا).
                let forHamzah = i + 1 < more.count && isFull(more[i + 1]) && b.marks.contains(Sign.shaddah)
                if i > 0, !forHamzah, i < more.count - 1, a.base != "ي", a.base != "ل", a.marks.contains(Sign.shaddah) != b.marks.contains(Sign.shaddah) { return false }
                // The meem and the haa of a pronoun, and a letter that goes into the next word, have rules of their own.
                if nearHamzah(i) || a.base == "ه" || (a.base == "م" && rests(a)) || isBare(a) || isBare(b) { return true }
                if i == more.count - 1, rests(a) || rests(b) { return rests(a) }
                return vowel(a) == vowel(b)
            }
            func match(_ i: Int, _ j: Int) -> Bool {
                let drawn = { (rest: ArraySlice<QiraatLetters.Key>) in rest.isEmpty || (rest.count == 1 && ["و", "ي"].contains(rest.first!.base) && isBare(rest.first!)) }
                if i == more.count { return drawn(fewer[j...]) }
                if isFull(more[i]) {
                    if j < fewer.count {
                        if ["ء", "ا", "و", "ي"].contains(fewer[j].base), match(i + 1, j + 1) { return true }
                        // A long alif held between two hamzahs: أَا۬نذَرۡتَهُمۡ.
                        if fewer[j].base == "ا", j + 1 < fewer.count, fewer[j + 1].base == "ء", match(i + 1, j + 2) { return true }
                    }
                    return match(i + 1, j)
                }
                if j < fewer.count, alike(i, j), match(i + 1, j + 1) { return true }
                // The two have changed places before the hamzah went: ٱسۡتَيۡـَٔسُواْ, ٱسۡتَٰيَسُواْ.
                if more[i].base == "ي", i + 1 < more.count, isFull(more[i + 1]), j + 1 < fewer.count, fewer[j].base == "ا", fewer[j + 1].base == "ي",
                   match(i + 2, j + 2) { return true }
                return j == fewer.count && drawn(more[i...])
            }
            return match(0, 0)
        }
    }

    private static let vowels: Set<UInt32> = [Sign.fathah, Sign.dammah, Sign.kasrah]
    private static let tanweens: Set<UInt32> = [0x064B, 0x064C, 0x064D]

    private static func isFull(_ key: Letters.Key) -> Bool { key.base == "ء" && !key.marks.contains(Sign.softened) }
    private static func isVowelled(_ key: Letters.Key) -> Bool { !key.marks.isDisjoint(with: vowels) }
    private static func hasTanween(_ key: Letters.Key) -> Bool { !key.marks.isDisjoint(with: tanweens) }
    private static func rests(_ key: Letters.Key) -> Bool { key.marks.contains(Sign.sukoon) }
    /// Neither a vowel nor a rest on it: a letter written and not said, or a long vowel.
    private static func isBare(_ key: Letters.Key) -> Bool { !isVowelled(key) && !hasTanween(key) && !rests(key) && !key.marks.contains(Sign.shaddah) }
    /// The noon of the word's end, written or as a tanween.
    private static func endsInNoon(_ word: Word) -> Bool {
        guard let last = word.keys.last else { return false }
        if last.base == "ن", !isVowelled(last) { return true }
        // The alif a tanween is written on comes after it.
        return word.keys.suffix(2).contains(where: hasTanween)
    }

    /// An open yaa that is not "me" or "my": the end of a verb read another way.
    private static let verbsInYaa: Set<String> = ["فنجي", "ءخفي", "فيوحي"]

    /// The rules of the place, reader by reader. Hafs is "". `sites` are its words that are read differently, with what
    /// the reference says of their meaning.
    static func spots(hafsTokens: [QiraatWordDiff.Token], sides: [QiraatPlaceSide], sites: [QiraatSite]) -> [String: QiraatRuleSpots] {
        let hafs = hafsTokens.map { Word($0.text) }
        var out: [String: QiraatRuleSpots] = [:]
        var texts: [String: [Int: Word]] = ["": Dictionary(uniqueKeysWithValues: hafs.enumerated().map { ($0.offset, $0.element) })]
        // Where Hafs merges and someone does not: `Place` is the word and how many more it runs over.
        var hafsMerges = Set<[Int]>()
        // The words each reader has with a hamzah more or less, and nothing else.
        var certain: [String: Set<Int>] = [:]
        // Those where some print signs the easing itself: no other word, whatever English the readings are given.
        var signed: Set<Int> = []

        for side in sides {
            guard let change = side.change else { continue }
            let own = change.diff.riwayah.map { Word($0.text) }
            let theirs = change.diff.hafs.map { Word($0.text) }
            var found = QiraatRuleSpots()
            func add(_ kind: QiraatRuleKind, _ way: QiraatRuleWay = .plain, at h: Int, _ words: ClosedRange<Int>, bearer: Int? = nil) {
                let word = h - side.hafsBase, over = words.count - 1
                guard hafs.indices.contains(word), hafs.indices.contains(word + over), words.allSatisfy(own.indices.contains) else { return }
                var letters: [NSRange] = [], at = 0
                for i in words {
                    if let extents = change.riwayahRuleLetters[i]?[kind.legendKey(way)] {
                        letters += QiraatLetterDiff.ownLetterRanges(word: own[i].shown, extents: extents).map { NSRange(location: at + $0.location, length: $0.length) }
                    }
                    at += own[i].shown.utf16.count + 1
                }
                found.spots.append(QiraatRuleSpot(kind: kind, way: way, word: word, over: over, text: words.map { own[$0].shown }.joined(separator: " "),
                                                  bearer: bearer.map { $0 - side.hafsBase }, letters: letters,
                                                  beside: (h...(h + over)).compactMap { theirs.indices.contains($0) ? theirs[$0].shown : nil }.joined(separator: " ")))
            }
            var mine: [Int: Word] = [:]
            // A word beside one his print writes joined (بَعۡدَمَا) is paired by its letters alone.
            var pairs = change.letterPairs
            let used = Set(pairs.values)
            for (h, i) in change.diff.pairs where pairs[h] == nil && !used.contains(i) { pairs[h] = i }
            for h in theirs.indices.dropFirst() where pairs[h] == nil {
                if let last = pairs[h - 1], own.indices.contains(last + 1), !pairs.values.contains(last + 1), own[last + 1].frame == theirs[h].frame { pairs[h] = last + 1 }
            }
            for (h, i) in pairs.sorted(by: { $0.key < $1.key }) {
                guard theirs.indices.contains(h), own.indices.contains(i), !own[i].keys.isEmpty, !theirs[h].keys.isEmpty else { continue }
                if hafs.indices.contains(h - side.hafsBase) { mine[h - side.hafsBase] = own[i] }
                let nextIsNext = pairs[h + 1] == i + 1 && own.indices.contains(i + 1) && theirs.indices.contains(h + 1)
                    && !own[i + 1].keys.isEmpty && !theirs[h + 1].keys.isEmpty
                let lastIsLast = h > 0 && pairs[h - 1] == i - 1 && i > 0 && !own[i - 1].keys.isEmpty && !theirs[h - 1].keys.isEmpty

                hamzah(own[i], theirs[h], before: h > 0 ? theirs[h - 1] : nil, ownBefore: i > 0 ? own[i - 1] : nil,
                       after: nextIsNext ? theirs[h + 1] : nil) { kind, way, reach, proof in
                    // The word before can be the last of Hafs's ayah before this one, where he ends none (18:24, 29:2).
                    let within = { (word: Int) in hafs.indices.contains(word - side.hafsBase) }
                    switch reach {
                    case .before where lastIsLast && within(h - 1): add(kind, way, at: h - 1, (i - 1)...i, bearer: h)
                    case .after where nextIsNext && within(h + 1): add(kind, way, at: h, i...(i + 1), bearer: h)
                    default: add(kind, way, at: h, i...i, bearer: h)
                    }
                    if proof != .none { certain[side.tag, default: []].insert(h - side.hafsBase) }
                    if proof == .sign { signed.insert(h - side.hafsBase) }
                }
                signs(own[i], beside: theirs[h], tag: side.tag) { kind, way in add(kind, way, at: h, i...i) }
                if let kind = endsPlain(own[i], before: own.indices.contains(i + 1) ? own[i + 1] : nil) {
                    found.against[kind, default: []].insert((h - side.hafsBase) * 4)
                }

                // A letter gone into the next, inside a word.
                if own[i].keys.map(\.base) == theirs[h].keys.map(\.base) {
                    for j in own[i].keys.indices.dropLast() {
                        let a = own[i].keys[j], b = own[i].keys[j + 1], ha = theirs[h].keys[j], hb = theirs[h].keys[j + 1]
                        if isBare(a), b.marks.contains(Sign.shaddah), rests(ha), !hb.marks.contains(Sign.shaddah) { add(.merging, at: h, i...i) }
                        if isBare(ha), hb.marks.contains(Sign.shaddah), rests(a), !b.marks.contains(Sign.shaddah) {
                            hafsMerges.insert([h - side.hafsBase, 0])
                            found.against[.merging, default: []].insert((h - side.hafsBase) * 4)
                        }
                    }
                }
                // And from one word to the next. A noon into a waw or a yaa is everyone's merge, with a hum for all but one:
                // Warsh's, Qalun's and Abu Jafar's prints double the letter as his does, but leave the noon its sukoon.
                if nextIsNext, endsInNoon(own[i]), let b = own[i + 1].keys.first, b.base == "و" || b.base == "ي" {
                    if b.marks.contains(Sign.shaddah), !rests(own[i].keys[own[i].keys.count - 1]) { add(.noHum, at: h, i...(i + 1)) }
                } else if nextIsNext, let a = own[i].keys.last, let b = own[i + 1].keys.first, let ha = theirs[h].keys.last, let hb = theirs[h + 1].keys.first,
                   a.base == ha.base, b.base == hb.base, !ha.marks.contains(Sign.shaddah), own[i].isNear(theirs[h]) {
                    let doubled = b.marks.contains(Sign.shaddah), hafsDoubled = hb.marks.contains(Sign.shaddah)
                    if doubled, !hafsDoubled {
                        if isBare(a), !isBare(ha), !hasTanween(ha) {
                            add(.merging, at: h, i...(i + 1))
                        } else if b.base == "ت" {
                            add(.doubled, at: h, i...(i + 1))
                        }
                    }
                    if hafsDoubled, !doubled, isBare(ha), rests(a), !endsInNoon(theirs[h]) {
                        hafsMerges.insert([h - side.hafsBase, 1])
                        found.against[.merging, default: []].insert((h - side.hafsBase) * 4 + 1)
                    }
                }
                // What only his printed mushaf's colours say.
                for key in change.riwayahRuleKeys[i] ?? [] {
                    switch key {
                    case "ishmam_sad": add(.sad, at: h, i...i)
                    case "raa_muraqqaqah": add(.raa, at: h, i...i)
                    case "lam_mughallazah": add(.laam, at: h, i...i)
                    case "tashdid_ta":
                        // One inside a word, or one that opens an ayah, has no word before it to be found by.
                        if (i == 0 && own[i].keys[0].base == "ت")
                            || zip(own[i].keys, theirs[h].keys).dropFirst().contains(where: { $0.base == "ت" && $0.marks.contains(Sign.shaddah) && !$1.marks.contains(Sign.shaddah) }) {
                            add(.doubled, at: h, i...i)
                        }
                    case "ghunnah_kha_ghayn":
                        // The print colours the noon's word or the one after it.
                        let light: Set<Unicode.Scalar> = ["خ", "غ"]
                        if nextIsNext, endsInNoon(own[i]), light.contains(own[i + 1].keys[0].base) {
                            add(.hum, at: h, i...(i + 1))
                        } else if lastIsLast, endsInNoon(own[i - 1]), light.contains(own[i].keys[0].base) {
                            add(.hum, at: h - 1, (i - 1)...i)
                        } else {
                            add(.hum, at: h, i...i)
                        }
                    case "sakt":
                        let last = own[i].keys.last
                        let runsOn = nextIsNext && own[i + 1].keys[0].base == "ء" && (last.map(rests) ?? false || endsInNoon(own[i]) || last.map(isBare) ?? false)
                        add(.sakt, at: h, i...(runsOn ? i + 1 : i))
                    default: break
                    }
                }
            }
            texts[side.tag] = mine
            out[side.tag] = found
        }

        var own = QiraatRuleSpots()
        for (h, word) in hafs.enumerated() where !word.keys.isEmpty {
            signs(word, beside: word, tag: Settings.Riwayah.hafsTag) { kind, way in
                own.spots.append(QiraatRuleSpot(kind: kind, way: way, word: h, over: 0, text: word.shown))
            }
            // His four pauses. The one after the haa of مَالِيَهۡۜ (69:28) is not his alone: others have the choice of it too.
            if word.keys.contains(where: { $0.marks.contains(Sign.held) && $0.base != "ه" }) {
                own.spots.append(QiraatRuleSpot(kind: .sakt, way: .plain, word: h, over: 0, text: word.shown))
            }
            if let kind = endsPlain(word, before: hafs.indices.contains(h + 1) ? hafs[h + 1] : nil) { own.against[kind, default: []].insert(h * 4) }
        }
        out[Settings.Riwayah.hafsTag] = own

        // A hamzah more or less counts where one reader has that and nothing else, and where not all of them mean
        // something else by it (لِيَهَبَ for لِأَهَبَ).
        let ofHamzah: Set<QiraatRuleKind> = [.hamzah, .moved, .added]
        func means(_ tag: String, otherwiseAt word: Int) -> Bool {
            guard let site = sites.first(where: { $0.range.contains(word) }), site.category?.first == "A",
                  let hafs = site.reading(of: Settings.Riwayah.hafsTag), let his = site.reading(of: tag) else { return false }
            return his.id != hafs.id && his.english != hafs.english
        }
        // Whoever has another word there, and one with another meaning (لَنُثۡوِيَنَّهُم for لَنُبَوِّئَنَّهُم), eases nothing.
        for tag in Array(out.keys) {
            out[tag]?.spots.removeAll {
                let word = $0.bearer ?? $0.word
                return ofHamzah.contains($0.kind) && !(certain[tag]?.contains(word) ?? false) && means(tag, otherwiseAt: word)
            }
        }
        let another = Set(hafs.indices).filter { word in
            let who = out.filter { $0.value.spots.contains { ofHamzah.contains($0.kind) && ($0.bearer ?? $0.word) == word } }.keys
            return !who.isEmpty && !signed.contains(word) && (!certain.values.contains { $0.contains(word) } || who.allSatisfy { means($0, otherwiseAt: word) })
        }
        if !another.isEmpty {
            for tag in Array(out.keys) { out[tag]?.spots.removeAll { ofHamzah.contains($0.kind) && another.contains($0.bearer ?? $0.word) } }
        }

        // Khalaf holds his breath wherever Khallad does; his print leaves one such word plain (54:12).
        if let his = out[Settings.Riwayah.khallad], out[Settings.Riwayah.khalaf] != nil {
            for spot in his.spots where spot.kind == .sakt && !(out[Settings.Riwayah.khalaf]?.spots.contains { $0.kind == .sakt && $0.word == spot.word } ?? true) {
                guard let text = texts[Settings.Riwayah.khalaf]?[spot.word]?.shown else { continue }
                out[Settings.Riwayah.khalaf]?.spots.append(QiraatRuleSpot(kind: .sakt, way: spot.way, word: spot.word, over: 0, text: text))
            }
        }

        // Where Hafs merges and another does not, whoever has a text here and is not one of those merges with him.
        for place in hafsMerges {
            let id = place[0] * 4 + place[1], words = place[0]...(place[0] + place[1])
            for tag in Array(out.keys) where !(out[tag]?.against[.merging]?.contains(id) ?? false) {
                let text = words.compactMap { texts[tag]?[$0]?.shown }
                guard text.count == words.count else { continue }
                out[tag]?.spots.append(QiraatRuleSpot(kind: .merging, way: .plain, word: place[0], over: place[1], text: text.joined(separator: " ")))
            }
        }
        return out
    }

    // MARK: A hamzah

    private enum Reach { case alone, before, after }
    /// What says a hamzah is eased and not left out of another word: nothing yet, the letters (the hamzah is all that
    /// differs), or the print's own sign for it, which settles it whatever else the word has of its own.
    private enum Proof { case none, letters, sign }

    /// `found` is told the rule, how it is done, which words it takes, and what says so.
    private static func hamzah(_ own: Word, _ hafs: Word, before: Word?, ownBefore: Word?, after: Word?,
                               found: (QiraatRuleKind, QiraatRuleWay, Reach, Proof) -> Void) {
        let mine = own.hamzahs, theirs = hafs.hamzahs
        // Qalun at 53:50 (اَ۬لُّؤۡلَىٰ): the vowel is moved to the laam of "al", and a hamzah of his own follows.
        if mine == theirs, own.keys.count > 2, hafs.keys.count > 2, own.keys[0].base == "ا", hafs.keys[0].base == "ا",
           own.keys[1].base == "ل", isVowelled(own.keys[1]), hafs.keys[1].base == "ل", rests(hafs.keys[1]), isFull(hafs.keys[2]) {
            return found(.moved, .plain, .alone, .sign)
        }
        guard mine != theirs, own.isNear(hafs), let first = own.keys.first, let hafsFirst = hafs.keys.first else { return }
        guard mine < theirs else {
            // At the start of a word a joining alif is no hamzah left out, and a second hamzah there is a question.
            guard !(isFull(first) && hafsFirst.base == "ا"),
                  !(isFull(first) && hafsFirst.base == "ء" && own.keys.dropFirst().prefix(2).contains { $0.base == "ء" }) else { return }
            return found(.added, .plain, .alone, hafs.isWithFewerHamzahs(than: own) ? .letters : .none)
        }
        // Qunbul joining a question to the word before it: the hamzah is a waw, written small (7:123) or as an alif with a
        // dot at the start of an ayah (67:16).
        let opening = own.shown.unicodeScalars.prefix(2).map(\.value)
        if isFull(hafsFirst), own.frame == hafs.frame,
           opening.first == 0x06E5 || (before == nil && opening == [0x0627, 0x06EC] && hafs.keys.count > 1 && isFull(hafs.keys[1])) {
            return found(.hamzah, .turned, .alone, .sign)
        }
        // A question to Hafs (أَءِذَا) and a statement to him (إِذَا): another word, and no easing.
        if hafs.keys.count > 1, own.keys.count > 1, hafs.keys[0].base == "ء", hafs.keys[1].base == "ء", first.base == "ء",
           own.keys[1].base != "ا", own.keys[1].base != "ء" { return }
        let certain: Proof = own.isWithFewerHamzahs(than: hafs) ? .letters : .none

        if isFull(hafsFirst), !isFull(first) {
            // The hamzah a word opens with goes only for the word before it, or for the end of the ayah before.
            // Said with a joining alif by him, it is another word (ٱلۡيَاسَ for إِلۡيَاسَ).
            let start = own.shown.unicodeScalars.prefix(3).map(\.value), dotted = start.contains(0x06EC) || start.contains(0x06EA)
            guard start.first != 0x0671 else { return }
            // Another vowel further on (اَيَحۡسِبُ, 90:5) says nothing of the hamzah it opens with. An alif with a dot or a
            // circle is one a print begins a joining alif with (اَ۪تَّبَعَ for أَتۡبَعَ), and that is another word.
            // أُسِّسَ (9:109) keeps the circle for its dammah, and no joining alif stands before a doubled seen.
            let cut = own.keys.count > 1 && own.keys[1].base != "ت" && own.keys[1].marks.contains(Sign.shaddah)
            let isCut = start.first == 0x0627 && own.frame == hafs.frame && (cut || !start.contains { (0x06DF...0x06EC).contains($0) })
            let certain: Proof = isCut ? .sign : certain
            guard let before, let end = before.keys.last else {
                guard dotted else { return found(.moved, .plain, .alone, certain) }
                // A dot there: the ayah before ends in a hamzah too (يَشَآءُ أَلَمۡ, زَكَرِيَّآءَ إِذۡ). One under a fathah is where a
                // joining alif is begun with a kasrah (ٱصۡطَفَى).
                let opens = hafsFirst.marks.contains(Sign.fathah)
                if opens, start.contains(0x06EA) { return }
                return found(.hamzah, opens ? .turned : .softened, .alone, certain)
            }
            let ending = ownBefore?.keys.last
            if !endsInNoon(before), end.base == "ء" || ending?.base == "ء" {
                // Two hamzahs meet. One with a fathah after another vowel becomes a waw or a yaa; the rest are softened.
                let turns = hafsFirst.marks.contains(Sign.fathah) && !end.marks.contains(Sign.fathah)
                return found(.hamzah, turns ? .turned : .softened, .before, own.frame == hafs.frame ? .sign : certain)
            }
            if rests(end) || endsInNoon(before) || (ownBefore.map(endsInNoon) ?? false) || (isBare(end) && end.base != "ا") {
                // The letter before takes the hamzah's own vowel. Where it has another, the word opens with a joining
                // alif to him (أَنِ ٱسۡرِ for أَنۡ أَسۡرِ).
                // A tanween's noon is not written, and neither is the vowel of a letter that opens a surah (الٓمٓ أَحَسِبَ).
                let unwritten = hasTanween(end) || (ending.map(hasTanween) ?? false) || before.keys.allSatisfy(isBare)
                let given = unwritten ? [] : (ending.map { $0.marks.intersection(vowels) } ?? [])
                let same = (ending?.base == end.base || ownBefore.map(endsInNoon) ?? false) && (given.isEmpty || cut || given == hafsFirst.marks.intersection(vowels))
                return found(.moved, .plain, .before, same ? certain : .none)
            }
            return found(.hamzah, first.marks.contains(Sign.softened) ? .softened : .turned, .alone, certain)
        }
        let softened = own.keys.filter { $0.marks.contains(Sign.softened) }.count > hafs.keys.filter { $0.marks.contains(Sign.softened) }.count
        if softened { return found(.hamzah, .softened, .alone, .sign) }
        // A resting hamzah that is a long letter to him: يَأۡمُرَكُمۡ and يَامُرُكُم (3:80), whatever vowel the raa has.
        for j in hafs.keys.indices.dropFirst() where isFull(hafs.keys[j]) && rests(hafs.keys[j]) && own.keys.indices.contains(j) {
            if ["ا", "و", "ي"].contains(own.keys[j].base), isBare(own.keys[j]),
               own.keys[..<j].map(\.base) == hafs.keys[..<j].map(\.base), own.keys[(j + 1)...].map(\.base) == hafs.keys[(j + 1)...].map(\.base) {
                return found(.hamzah, .turned, .alone, .sign)
            }
        }
        for j in hafs.keys.indices.dropFirst() where isFull(hafs.keys[j]) {
            // The letter before it rested, and now has its vowel. One that is doubled for it (كَهَيَّةِ, جُزّٗا), or a yaa that has
            // changed places with it (تَايَسُواْ, where the silent alif is said), is a hamzah turned.
            if rests(hafs.keys[j - 1]), own.keys.indices.contains(j - 1) {
                let letter = own.keys[j - 1], silent = j > 1 && hafs.keys[j - 2].base == "ا" && isBare(own.keys[j - 2]) && letter.base == "ي"
                if letter.base == hafs.keys[j - 1].base, letter.base != "ل", letter.marks.contains(Sign.shaddah), own.frame == hafs.frame {
                    return found(.hamzah, .turned, .alone, .sign)
                }
                if letter.base == hafs.keys[j - 1].base, isVowelled(letter) || hasTanween(letter), letter.base == "ل" || !letter.marks.contains(Sign.shaddah), !silent {
                    return found(.moved, .plain, .alone, certain)
                }
            }
            // A joining alif where Hafs has a hamzah (فَٱسۡرِ for فَأَسۡرِ): a vowelled one is held long before a resting
            // letter only with a madd (أَرَآيۡتَ).
            if j + 1 < hafs.keys.count, isVowelled(hafs.keys[j]), rests(hafs.keys[j + 1]), own.keys.count == hafs.keys.count, own.keys[j].base == "ا",
               !own.shown.unicodeScalars.contains(where: { $0.value == 0x0653 }), hafs.keys[j - 1].base != "ء", hafs.keys[j - 1].base != "ل" { return }
        }
        // The hamzah a word ends in, dropped before one that opens the next (جَا أَحَدٞ).
        if let end = hafs.keys.last, end.base == "ء", own.keys.last?.base != "ء", let after, let next = after.keys.first, isFull(next) {
            return found(.hamzah, .turned, .after, certain)
        }
        found(.hamzah, .turned, .alone, certain)
    }

    // MARK: What the signs of a word say

    /// A yaa or a haa at the word's end that is held long or left short, where others open it or join it.
    private static func endsPlain(_ word: Word, before next: Word?) -> QiraatRuleKind? {
        guard let last = word.keys.last, last.base == "ي" || last.base == "ه" else { return nil }
        // Gone into the letter after it: neither.
        if let next = next?.keys.first, next.base == last.base, next.marks.contains(Sign.shaddah), isBare(last) { return nil }
        if last.base == "ي" { return isVowelled(last) ? nil : .openYaa }
        return last.marks.contains(Sign.smallWaw) || last.marks.contains(Sign.smallYaa) ? nil : .pronoun
    }

    /// The rules written on the word itself. `hafs` is the word of Hafs it stands beside: itself, for his own.
    private static func signs(_ word: Word, beside hafs: Word, tag: String, found: (QiraatRuleKind, QiraatRuleWay) -> Void) {
        let marks = word.keys.reduce(into: Set<UInt32>()) { $0.formUnion($1.marks) }
        if marks.contains(Sign.lean) {
            found(.lean, .full)
        } else if marks.contains(Sign.slightLean) {
            // Hafs's one lean (مَجۡر۪ىٰهَا) is a full one, whatever dot his copies write.
            found(.lean, tag == Settings.Riwayah.hafsTag ? .full : .slight)
        }
        if marks.contains(Sign.rounded) { found(.lips, .plain) }

        guard let last = word.keys.last else { return }
        // Some prints write the waw or the yaa of a joined pronoun, and an added yaa, as a full letter. One with the sign
        // of a silent letter over it (تِلۡقَآءِيْ) is only written.
        let full = word.shown.unicodeScalars.last?.value != 0x0652 && word.keys.count == hafs.keys.count + 1 && isBare(last) && (last.base == "و" || last.base == "ي")
            && Array(word.keys.dropLast().map(\.base)) == hafs.keys.map(\.base)
        let end = full ? word.keys[word.keys.count - 2] : last
        let drawn = full || end.marks.contains(Sign.smallWaw) || end.marks.contains(Sign.smallYaa)
        if drawn {
            switch end.base {
            case "م": found(.meem, .joined)
            case "ه": found(.pronoun, .plain)
            case "ي", "و", "ا": break
            default: if full ? last.base == "ي" : end.marks.contains(Sign.smallYaa) { found(.addedYaa, .plain) }
            }
        }
        for j in word.keys.indices.suffix(3) where j > 0 && word.keys[j].base == "ه" && word.keys[j].marks.contains(Sign.dammah) {
            let before = word.keys[j - 1]
            if before.marks.contains(Sign.kasrah) || (before.base == "ي" && !isVowelled(before)) { found(.dammah, .plain); break }
        }
        if last.base == "ي", last.marks == [Sign.fathah], !verbsInYaa.contains(word.keys.map { String($0.base) }.joined()) { found(.openYaa, .plain) }
    }
}
#endif
