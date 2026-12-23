import Foundation

/// The other ways a reader types a word this app writes with marks.
///
/// Every Arabic word in the app's English is written one way: ṣaḥīḥ, ʿaqīdah, ḥāfiẓ, Ramaḍān. People type
/// saheeh, sahih, aqeedah, haafidh and Ramadhan. Dropping the marks (`foldingLatinDiacritics`) answers
/// "sahih" and "aqidah"; this answers the rest: a typed "ee" for ī, "aa" for ā, "oo" or "ou" for ū, "dh"
/// for ẓ or ḍ, "z" for dh.
///
/// A typed word is respelled only when it is the whole or the start of a word the app really writes with
/// those letters (`MarkedWords`), so an English word is left alone: "book" is not read as "buk" and does
/// not find al-Bukhārī. English words that do open an Arabic one ("moon") are listed apart and never
/// respelled. The typed spelling is always searched too, and always comes first.
enum LatinSpelling {
    /// `query`, folded for a search, and then the same query in the app's own spelling when that differs.
    /// Both are lower case, without accents, ʿ or ʾ.
    static func alternatives(of query: String) -> [String] {
        let typed = query.foldedForLatinSearch
        guard typed.utf8.count >= 2, typed.utf8.contains(where: { $0 >= 0x61 && $0 <= 0x7A }) else { return [typed] }
        lock.lock()
        if let hit = cache[typed] { lock.unlock(); return hit }
        lock.unlock()

        var out = [typed]
        var respelled = ""
        var word = ""
        var changed = false
        func close() {
            guard !word.isEmpty else { return }
            if let other = respelling(ofFolded: word) { respelled += other; changed = true } else { respelled += word }
            word = ""
        }
        for character in typed {
            if character.isLetter { word.append(character) } else { close(); respelled.append(character) }
        }
        close()
        if changed { out.append(respelled) }

        lock.lock()
        if cache.count >= 512 { cache.removeAll(keepingCapacity: true) }
        cache[typed] = out
        lock.unlock()
        return out
    }

    /// The words of a query, each with its spellings: what a search that asks for every word reads.
    static func terms(of query: String) -> [[String]] {
        query.foldedForLatinSearch.split(whereSeparator: \.isWhitespace).map { alternatives(of: String($0)) }
    }

    /// `query` with the apostrophe taken out of a word this app writes with ʿ or ʾ ("du'a", "Jumu'ah"), for a
    /// fold that reads an apostrophe as the end of a word. "Allah's" and "don't" keep theirs.
    static func joiningApostrophes(in query: String) -> String {
        guard query.unicodeScalars.contains(where: apostrophes.contains) else { return query }
        return query.split(separator: " ", omittingEmptySubsequences: false).map { word -> String in
            guard word.unicodeScalars.contains(where: apostrophes.contains) else { return String(word) }
            let joined = String(word).foldedForLatinSearch
            return startsMarkedWord(joined) ? joined : String(word)
        }.joined(separator: " ")
    }

    private static let apostrophes: Set<Unicode.Scalar> = ["'", "\u{2019}", "\u{2018}", "`"]

    /// Whether a folded word is the start of one this app writes with marks, in either spelling.
    private static func startsMarkedWord(_ word: String) -> Bool {
        if word.hasPrefix("quran") || respelling(ofFolded: word) != nil { return true }
        let key = Array(word.utf8)
        guard key.count >= 3 else { return false }
        let at = firstEntry(notBefore: key)
        return at < vocabulary.count && vocabulary[at].plain.starts(with: key)
    }

    private static func firstEntry(notBefore key: [UInt8]) -> Int {
        let entries = vocabulary
        var low = 0, high = entries.count
        while low < high {
            let middle = (low + high) / 2
            if entries[middle].plain.lexicographicallyPrecedes(key) { low = middle + 1 } else { high = middle }
        }
        return low
    }

    /// The app's plain spelling of one typed word ("saheeh" gives "sahih", "dhuhr" gives "zuhr"), or nil
    /// when it is already that, or is not the start of any marked word.
    static func respelling(ofFolded word: String) -> String? {
        if let fixed = others[word] { return fixed }
        let typed = Array(word.utf8)
        guard typed.count >= 3, typed.allSatisfy({ $0 >= 0x61 && $0 <= 0x7A }), mayDiffer(typed),
              !englishWords.contains(word) else { return nil }
        for key in keys(of: typed) {
            let entries = vocabulary
            var low = firstEntry(notBefore: key)
            var best: [UInt8]?
            while low < entries.count, entries[low].plain.starts(with: key) {
                if let length = reach(of: typed, in: entries[low]) {
                    // A whole word beats the start of a longer one.
                    if length == entries[low].plain.count { best = entries[low].plain; break }
                    if best == nil { best = Array(entries[low].plain[0..<length]) }
                }
                low += 1
            }
            if let best, best != typed { return String(decoding: best, as: UTF8.self) }
        }
        return nil
    }

    /// Spellings no letter rule gives.
    private static let others = [
        "eid": "id", "eed": "id", "eids": "id", "moslem": "muslim", "koran": "quran", "mecca": "makkah", "medina": "madinah",
        "mohammed": "muhammad", "mohammad": "muhammad", "muhammed": "muhammad", "ramzan": "ramadan", "namaz": "salah",
        "wudhu": "wudu", "wuzu": "wudu", "azaan": "adhan", "azan": "adhan", "hadeeth": "hadith", "koranic": "quranic",
        "aisha": "aishah", "ayesha": "aishah", "aysha": "aishah", "shia": "shiah", "sheea": "shiah", "sufyaan": "sufyan",
        // the prayers, which this app writes the everyday way
        "zuhr": "dhuhr", "zuh": "dhuh", "zuhur": "dhuhr", "dhuhur": "dhuhr", "zohr": "dhuhr", "zuhar": "dhuhr", "duhr": "dhuhr", "thuhr": "dhuhr",
        "shuruq": "shurooq", "shuru": "shuroo", "shurouq": "shurooq", "shuruk": "shurooq", "ishaa": "isha", "esha": "isha", "duhaa": "duha",
        "jummah": "jumuah", "jumma": "jumuah", "jumah": "jumuah", "juma": "jumuah",
    ]

    // MARK: Recited lines

    /// The way people type a recited line, from the way this app writes one: long vowels doubled, and the
    /// article's letter said with the word before it. "bismi llāhi r-raḥmāni r-raḥīm" gives "bismil laahir
    /// rahmaanir raheem", "wa-l-ʿaṣri" gives "wal 'asri", "wa-iyyāka" gives "wa iyyaaka". What the ayah
    /// search indexes, so that a line is found however it is typed; never shown.
    static func recited(_ line: String) -> String {
        guard line.unicodeScalars.contains(where: { $0.value > 0x7F || $0 == "-" }) else { return line }
        var words: [String] = []
        for word in line.split(whereSeparator: { $0 == " " || $0 == "\n" }) {
            var parts = word.split(separator: "-", omittingEmptySubsequences: true).map { spelledOut(String($0)) }
            // The article's letter alone ("r-", "sh-") closes the word before it.
            if parts.count > 1, isArticleLetter(parts[0]), !words.isEmpty {
                words[words.count - 1] += parts.removeFirst()
            } else if parts.count == 1, parts[0].hasPrefix("ll"), !words.isEmpty {
                // Allah's name after a vowel: "bismi llāhi" is typed "bismil laahi".
                words[words.count - 1] += "l"
                parts[0].removeFirst()
            }
            var index = 1
            while index < parts.count {
                // "wa-l-ʿaṣri": the letter closes the prefix instead. "li-llāhi" and "al-ḥamdu" are typed
                // as one word.
                let joins = index < parts.count - 1 && isArticleLetter(parts[index]) || parts[index].hasPrefix("ll")
                    || articles.contains(parts[index - 1].lowercased())
                if joins { parts[index - 1] += parts.remove(at: index) } else { index += 1 }
            }
            words += parts
        }
        return words.joined(separator: " ")
    }

    private static let articles: Set<String> = ["al", "ar", "as", "ash", "at", "ath", "ad", "adh", "an", "az"]

    private static func isArticleLetter(_ part: String) -> Bool {
        part.count == 1 || part == "sh" || part == "th" || part == "dh"
    }

    private static func spelledOut(_ word: String) -> String {
        var out = ""
        for scalar in word.unicodeScalars {
            switch scalar.value {
            case 0x0101: out += "aa"
            case 0x0100: out += "Aa"
            case 0x012B: out += "ee"
            case 0x012A: out += "Ee"
            case 0x016B: out += "oo"
            case 0x016A: out += "Oo"
            case 0x02BE, 0x02BF: out += "'"
            default:
                if LatinFold.isDropped(scalar) { continue }
                out.unicodeScalars.append(LatinFold.base(scalar) ?? scalar)
            }
        }
        return out
    }

    /// Where a recited line, folded, holds the typed words with the spaces between them left out: a line
    /// is typed joined in as many ways as there are readers. Nil under seven letters (too little to be
    /// sure of) and for a line this app does not write with marks.
    static func recitedRange(of typed: String, inFolded folded: String, of source: String) -> Range<String.Index>? {
        guard source.unicodeScalars.contains(where: { $0.value == 0x0101 || $0.value == 0x012B || $0.value == 0x016B }) else { return nil }
        let wanted = tight(typed)
        guard wanted.count >= 7 else { return nil }
        var letters: [UInt8] = [], places: [String.Index] = []
        letters.reserveCapacity(folded.utf8.count)
        for index in folded.unicodeScalars.indices {
            let value = folded.unicodeScalars[index].value
            guard (0x61...0x7A).contains(value) else { continue }
            letters.append(UInt8(value))
            places.append(index)
        }
        guard letters.count >= wanted.count else { return nil }
        for start in 0...(letters.count - wanted.count) where letters[start] == wanted[0] {
            var end = start, at = 0
            while at < wanted.count, end < letters.count, letters[end] == wanted[at] { at += 1; end += 1 }
            if at == wanted.count {
                return places[start]..<folded.unicodeScalars.index(after: places[end - 1])
            }
        }
        return nil
    }

    /// Letters only, long vowels single: "Bismillaahir Rahmaanir" and "bismi llāhi r-raḥmāni r" agree.
    static func tight(_ typed: String) -> [UInt8] {
        var out: [UInt8] = []
        let letters = typed.foldedForLatinSearch.utf8.filter { (0x61...0x7A).contains($0) }
        var index = 0
        while index < letters.count {
            let byte = letters[index], next = index + 1 < letters.count ? letters[index + 1] : 0
            if byte == next, isVowel(byte) {
                out.append(byte == UInt8(ascii: "e") ? UInt8(ascii: "i") : byte == UInt8(ascii: "o") ? UInt8(ascii: "u") : byte)
                index += 2
            } else {
                out.append(byte)
                index += 1
            }
        }
        return out
    }

    // MARK: Matching

    private struct Entry {
        /// The word without its marks.
        let plain: [UInt8]
        /// The letters of `plain` that can be typed another way, by place.
        let marks: [UInt8]
    }

    private static let long: UInt8 = 1, dotted: UInt8 = 2

    /// Only a doubled vowel, "ou", "dh" or a z can be another spelling of a marked word.
    private static func mayDiffer(_ typed: [UInt8]) -> Bool {
        for (index, byte) in typed.enumerated() {
            if byte == UInt8(ascii: "z") { return true }
            guard index > 0 else { continue }
            let before = typed[index - 1]
            if byte == before, isVowel(byte) { return true }
            if before == UInt8(ascii: "o"), byte == UInt8(ascii: "u") { return true }
            if before == UInt8(ascii: "d"), byte == UInt8(ascii: "h") { return true }
        }
        return false
    }

    private static func isVowel(_ byte: UInt8) -> Bool {
        switch byte {
        case UInt8(ascii: "a"), UInt8(ascii: "e"), UInt8(ascii: "i"), UInt8(ascii: "o"), UInt8(ascii: "u"): return true
        default: return false
        }
    }

    /// The plain spellings a typed word could stand for: its long vowels single, its dh and z read each way.
    private static func keys(of typed: [UInt8]) -> [[UInt8]] {
        var keys: [[UInt8]] = [[]]
        var index = 0
        func append(_ options: [String]) {
            var next: [[UInt8]] = []
            for key in keys { for option in options { next.append(key + Array(option.utf8)) } }
            keys = Array(next.prefix(16))
        }
        while index < typed.count {
            let byte = typed[index]
            let following = index + 1 < typed.count ? typed[index + 1] : 0
            switch (byte, following) {
            case (UInt8(ascii: "a"), UInt8(ascii: "a")): append(["a"]); index += 2
            case (UInt8(ascii: "e"), UInt8(ascii: "e")), (UInt8(ascii: "i"), UInt8(ascii: "i")): append(["i"]); index += 2
            case (UInt8(ascii: "o"), UInt8(ascii: "o")), (UInt8(ascii: "u"), UInt8(ascii: "u")),
                 (UInt8(ascii: "o"), UInt8(ascii: "u")): append(["u"]); index += 2
            case (UInt8(ascii: "d"), UInt8(ascii: "h")): append(["dh", "z", "d"]); index += 2
            case (UInt8(ascii: "z"), UInt8(ascii: "h")): append(["zh", "z"]); index += 2
            case (UInt8(ascii: "z"), _): append(["z", "dh"]); index += 1
            default: append([String(UnicodeScalar(byte))]); index += 1
            }
        }
        return keys
    }

    /// How many letters of the entry `typed` spells, or nil when it spells something else: a doubled vowel
    /// only ever stands for a long one, so "book" does not reach the short u of Bukhārī.
    private static func reach(of typed: [UInt8], in entry: Entry) -> Int? {
        func walk(_ t: Int, _ e: Int) -> Int? {
            if t == typed.count { return e }
            guard e < entry.plain.count else { return nil }
            let letter = entry.plain[e], mark = entry.marks[e], byte = typed[t]
            let next = t + 1 < typed.count ? typed[t + 1] : 0
            if mark == long {
                let doubled: Bool
                switch letter {
                case UInt8(ascii: "a"): doubled = byte == letter && next == letter
                case UInt8(ascii: "i"): doubled = next == byte && (byte == UInt8(ascii: "e") || byte == letter)
                default: doubled = (next == byte && (byte == UInt8(ascii: "o") || byte == letter))
                    || (byte == UInt8(ascii: "o") && next == UInt8(ascii: "u"))
                }
                if doubled, let end = walk(t + 2, e + 1) { return end }
            }
            if mark == dotted, byte == UInt8(ascii: "d"), next == UInt8(ascii: "h"), let end = walk(t + 2, e + 1) { return end }
            if mark == dotted, letter == UInt8(ascii: "z"), byte == letter, next == UInt8(ascii: "h"),
               let end = walk(t + 2, e + 1) { return end }
            if letter == UInt8(ascii: "d"), e + 1 < entry.plain.count, entry.plain[e + 1] == UInt8(ascii: "h"),
               byte == UInt8(ascii: "z"), let end = walk(t + 1, e + 2) { return end }
            return byte == letter ? walk(t + 1, e + 1) : nil
        }
        return walk(0, 0)
    }

    /// The marked words, sorted by their plain spelling. Read once, on the first search that needs it.
    private static let vocabulary: [Entry] = {
        var entries: [Entry] = []
        entries.reserveCapacity(6_000)
        for word in MarkedWords.text.split(whereSeparator: \.isWhitespace) {
            var plain: [UInt8] = [], marks: [UInt8] = []
            for scalar in word.unicodeScalars where !LatinFold.isDropped(scalar) {
                let base = LatinFold.base(scalar) ?? scalar
                guard base.value < 0x80 else { continue }
                plain.append(UInt8(base.value))
                switch scalar.value {
                case 0x0101, 0x012B, 0x016B: marks.append(long)     // ā ī ū
                case 0x1E0D, 0x1E93: marks.append(dotted)           // ḍ ẓ
                default: marks.append(0)
                }
            }
            entries.append(Entry(plain: plain, marks: marks))
        }
        return entries.sorted { $0.plain.lexicographicallyPrecedes($1.plain) }
    }()

    /// English words that spell the start of an Arabic one ("moon", "food"): never respelled.
    private static let englishWords = Set(MarkedWords.english.split(whereSeparator: \.isWhitespace).map(String.init))

    private static let lock = NSLock()
    nonisolated(unsafe) private static var cache: [String: [String]] = [:]
}

extension String {
    /// Lower case, without accents, and without apostrophes or the ʿ and ʾ that no keyboard has ("du'a" and
    /// "duʿāʾ" are both "dua"): what both sides of an English search are compared in. Arabic letters stay.
    var foldedForLatinSearch: String {
        let marks: Set<Unicode.Scalar> = ["'", "\u{2019}", "\u{2018}", "`", "\u{00B4}"]
        var plain = foldingLatinDiacritics
        if plain.unicodeScalars.contains(where: marks.contains) {
            plain = String(String.UnicodeScalarView(plain.unicodeScalars.filter { !marks.contains($0) }))
        }
        return plain.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                             locale: Locale(identifier: "en_US_POSIX"))
    }

    /// With its first letter capital, past the ʿ or ʾ a name may open with ("ʿayn" gives "ʿAyn").
    var capitalizingFirstLetter: String {
        guard let index = firstIndex(where: { $0 != "\u{02BF}" && $0 != "\u{02BE}" }) else { return self }
        return self[..<index] + self[index].uppercased() + self[self.index(after: index)...]
    }

    /// Whether a text already folded with `foldedForLatinSearch` holds the query in any of its spellings.
    func containsAny(of spellings: [String]) -> Bool {
        spellings.contains { contains($0) }
    }
}
