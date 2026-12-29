import Foundation

/// The other ways a reader types a word this app writes with marks.
///
/// Every Arabic word in the app's English is written one way: ṣaḥīḥ, ʿaqīdah, ḥāfiẓ, Ramaḍān. People type
/// saheeh, sahih, aqeedah, haafidh and Ramadhan. Dropping the marks (`foldingLatinDiacritics`) answers
/// "sahih" and "aqidah"; this answers the rest: a typed "ee" for ī, "aa" for ā, "oo" or "ou" for ū, "dh"
/// for ẓ or ḍ, "z" for dh, "ai" and "au" for ay and aw, and a last h left out ("Huraira" is Hurayrah).
///
/// The hadith books used to write each name their own way, and readers still do: "bin" for ibn, "Abdur
/// Rahman" and "Abdurrahman" for ʿAbd ar-Raḥmān, "al-Zuhri" for az-Zuhrī. Those forms are read in a fold
/// that drops the hyphen, the hadiths' own (`hyphensDropped`).
///
/// A typed word is respelled only when it is the whole or the start of a word the app really writes with
/// those letters (`MarkedWords`), so an English word is left alone: "book" is not read as "buk" and does
/// not find al-Bukhārī. English words that do open an Arabic one ("moon") are listed apart and never
/// respelled. The typed spelling is always searched too, and always comes first.
enum LatinSpelling {
    /// `query`, folded for a search, and then the same query in the app's own spelling when that differs.
    /// Both are lower case, without accents, ʿ or ʾ.
    ///
    /// `hyphensDropped`: the text searched has lost its hyphens as well ("az-Zuhrī" is "azzuhri" there), as in
    /// the hadiths' fold and the highlighter's. Names of several parts are then respelled too, and a query
    /// that opens with "Abu" is read with "Abi" as well, the way the name stands after "ibn".
    static func alternatives(of query: String, hyphensDropped: Bool = false) -> [String] {
        let typed = query.foldedForLatinSearch
        guard typed.utf8.count >= 2, typed.utf8.contains(where: { $0 >= 0x61 && $0 <= 0x7A }) else { return [typed] }
        let key = hyphensDropped ? "-" + typed : typed
        lock.lock()
        if let hit = cache[key] { lock.unlock(); return hit }
        lock.unlock()

        var out = [typed]
        if hyphensDropped {
            for other in names(in: typed) where !out.contains(other) { out.append(other) }
        } else {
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
        }

        lock.lock()
        if cache.count >= 512 { cache.removeAll(keepingCapacity: true) }
        cache[key] = out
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
        // "Huraira's": the word, and its s.
        let owned = word.hasSuffix("s") ? String(word.dropLast()) : nil
        if let owned, let fixed = others[owned] { return fixed + "s" }
        if let found = lettersRespelled(word) { return found }
        guard let owned, word.utf8.count >= 5, !englishWords.contains(word), !isKnown(word) else { return nil }
        return lettersRespelled(owned).map { $0 + "s" }
    }

    /// `respelling` by the letter rules alone.
    private static func lettersRespelled(_ word: String) -> String? {
        let typed = Array(word.utf8)
        guard typed.count >= 3, typed.allSatisfy({ $0 >= 0x61 && $0 <= 0x7A }), mayDiffer(typed),
              !englishWords.contains(word) else { return nil }
        let a = UInt8(ascii: "a"), h = UInt8(ascii: "h")
        if typed.last == a, isWhole(typed + [h]) { return word + "h" }
        // The word itself, and three letters are too few to read "sai" as the start of "sayf".
        if isWhole(typed) || typed.count == 3 && typed.last != a && hasDiphthong(typed) { return nil }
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

    private static func isWhole(_ word: [UInt8]) -> Bool {
        let at = firstEntry(notBefore: word)
        return at < vocabulary.count && vocabulary[at].plain == word
    }

    /// Whether a folded word is the start of one this app writes as an Arabic word.
    private static func isKnown(_ word: String) -> Bool {
        let key = Array(word.utf8), at = firstEntry(notBefore: key)
        return at < vocabulary.count && vocabulary[at].plain.starts(with: key)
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
        // names the hadith books wrote their own way
        "abdallah": "abdullah", "abdillah": "abdullah", "ubaidallah": "ubaydullah", "ubaydallah": "ubaydullah",
        "eisa": "isa", "zaid": "zayd", "auf": "awf", "aun": "awn", "aus": "aws", "almadinah": "madinah",
        "almadina": "madinah", "almedina": "madinah", "shaikh": "shaykh", "sheikh": "shaykh", "shaikhs": "shaykhs",
        "sheikhs": "shaykhs", "hussain": "husayn", "hussein": "husayn", "mariam": "maryam", "owais": "uways",
        "uwais": "uways", "ayub": "ayyub", "ayoub": "ayyub", "ahmed": "ahmad", "amro": "amr", "hudaifa": "hudhayfah",
        "hudaifah": "hudhayfah", "meccan": "makkan", "omar": "umar", "othman": "uthman", "osman": "uthman",
        "usman": "uthman", "umaiyya": "umayyah", "umaiyyah": "umayyah", "daud": "dawud", "kaaba": "kabah",
        "kabaa": "kabah", "khadeeja": "khadijah", "yousuf": "yusuf", "yousef": "yusuf", "suleiman": "sulayman",
        "jibreel": "jibril", "fatema": "fatimah", "fathima": "fatimah", "zakariya": "zakariyya", "quraan": "quran",
        "hadis": "hadith", "ikramah": "ikrimah",
        "bait": "bayt", "hadi": "hady", "fai": "fay", "adiyy": "adi", "ukasha": "ukkashah", "ukashah": "ukkashah", "labayk": "labbayk",
        "labaik": "labbayk", "ubai": "ubayy", "ubay": "ubayy", "luai": "luayy", "huyai": "huyayy", "huyay": "huyayy",
        "musailama": "musaylimah", "musailamah": "musaylimah", "attahiyatu": "attahiyyatu",
    ]

    // MARK: Names

    /// The letters the article takes on ("ar-Raḥmān").
    private static let sunLetters = ["sh", "th", "dh", "t", "d", "r", "z", "s", "l", "n"]
    /// What an article written onto the word before it can end in: "Abdul", "Abdur", "Abdus".
    private static let articleEnds: Set<String> = ["l", "r", "s", "sh", "n", "z", "d", "dh", "t", "th"]
    private static let writtenOntoArticle: [(typed: String, plain: String)] = [
        ("abul", "abu"), ("abil", "abi"), ("ummul", "umm"), ("baitul", "bayt"), ("baytul", "bayt"), ("masjidul", "masjid"),
        ("ahlul", "ahl"), ("darul", "dar"), ("kitabul", "kitab"), ("babul", "bab"), ("fathul", "fath"), ("yaumul", "yawm"),
        ("yawmul", "yawm"),
    ]

    private static func sunLetter<S: StringProtocol>(opening word: S) -> String? { sunLetters.first { word.hasPrefix($0) } }

    private static func isVowel(_ letter: Character) -> Bool { "aeiou".contains(letter) }

    /// The article as this app writes it before a name, joined to it: "alaziz", "arrahman".
    private static func withArticle(_ name: String) -> String {
        sunLetter(opening: name).map { "a" + $0 + name } ?? "al" + name
    }

    /// A name without its article, in this app's spelling, or nil when it is not one.
    private static func name<S: StringProtocol>(_ word: S) -> String? {
        let word = String(word)
        guard word.utf8.count >= 3, !englishWords.contains(word) else { return nil }
        if let fixed = others[word] { return fixed }
        return isKnown(word) ? word : respelling(ofFolded: word)
    }

    /// "alzuhri", "azzubair", "almughira": the article and the name it is written onto.
    private static func articleAndName(_ word: String) -> String? {
        if word.hasPrefix("al") || word.hasPrefix("el") { return name(word.dropFirst(2)).map(withArticle) }
        guard word.hasPrefix("a"), let sun = sunLetter(opening: word.dropFirst()) else { return nil }
        let rest = word.dropFirst(1 + sun.count)
        return rest.hasPrefix(sun) ? name(rest).map(withArticle) : nil
    }

    /// One typed word as this app writes it, joined names taken apart ("abdurrahman"), or the word itself.
    private static func one(_ word: String) -> String {
        if englishWords.contains(word) { return word }
        if let fixed = others[word] { return fixed }
        if let found = articleAndName(word) { return found }
        let letters = Array(word)
        if word.hasPrefix("abd"), !word.hasPrefix("abdull"), letters.count > 7, isVowel(letters[3]) {
            var rest = ""
            if letters[4] == "l", letters[5] != "l" {
                rest = String(letters[5...])
            } else if let sun = sunLetter(opening: word.dropFirst(4)), word.dropFirst(4 + sun.count).hasPrefix(sun) {
                rest = String(word.dropFirst(4 + sun.count))
            }
            if let name = name(rest) ?? (rest.count > 3 ? rest : nil) { return "abd " + withArticle(name) }
        }
        for (typed, plain) in writtenOntoArticle where word.hasPrefix(typed) {
            if let name = name(word.dropFirst(typed.count)) { return plain + " " + withArticle(name) }
        }
        if let joined = feminineJoined(letters), name(joined.first) != nil || name(joined.rest) != nil {
            return (name(joined.first) ?? joined.first) + " " + withArticle(name(joined.rest) ?? joined.rest)
        }
        if word.hasPrefix("abu"), letters.count > 7, letters[3] == letters[4], sunLetter(opening: word.dropFirst(3)) != nil,
           let name = name(word.dropFirst(4)) {
            return "abu " + withArticle(name)
        }
        for opening in ["abu", "umm", "ibn"] where word.hasPrefix(opening) && letters.count > 6 {
            let typed = String(word.dropFirst(3)), rest = name(typed) ?? one(typed)
            if rest != typed || isKnown(rest) { return opening + " " + rest }
        }
        for opening in ["dhul", "zul"] where word.hasPrefix(opening) {
            if let name = name(word.dropFirst(opening.count)) { return "dhul" + name }
        }
        return respelling(ofFolded: word) ?? word
    }

    /// "lailatul" (Qadr): "lailat", when the word ends that way. Any other letter than the l is the next word's own.
    private static func feminine(_ word: String, before next: String) -> String? {
        for length in 1...2 {
            let end = String(word.suffix(length)), stem = word.dropLast(length)
            guard articleEnds.contains(end), stem.hasSuffix("atu"), stem.count >= 5 else { continue }
            let word = String(stem.dropLast())
            return end == "l" || next.hasPrefix(end) && name(word) != nil ? word : nil         // "status" is no name
        }
        return nil
    }

    /// "lailatulqadr": "lailat" and "qadr".
    private static func feminineJoined(_ letters: [Character]) -> (first: String, rest: String)? {
        guard letters.count >= 9 else { return nil }
        for end in 4..<(letters.count - 4) where letters[end - 2] == "a" && letters[end - 1] == "t" && "aiu".contains(letters[end]) {
            let first = String(letters[..<end]), after = String(letters[(end + 1)...])
            if after.hasPrefix("l") {
                let rest = String(after.dropFirst())
                if !rest.hasPrefix("l"), rest.count >= 3 { return (first, rest) }
            } else if let sun = sunLetter(opening: after), after.dropFirst(sun.count).hasPrefix(sun), after.count >= sun.count + 3 {
                return (first, String(after.dropFirst(sun.count)))
            }
        }
        return nil
    }

    private static func isOntoArticle(_ word: String, stem: String, vowels: String) -> Bool {
        guard word.hasPrefix(stem), let vowel = word.dropFirst(stem.count).first, vowels.contains(vowel) else { return false }
        return articleEnds.contains(String(word.dropFirst(stem.count + 1)))
    }

    /// The query with every name in it as this app writes it ("abdur rahman bin auf" gives "abd arrahman ibn
    /// awf"): one way, or two when it opens with Abū (Abī after the "ibn" the reader left out).
    private static func names(in query: String) -> [String] {
        let typed = query.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        var out: [String] = []
        var at = 0
        while at < typed.count {
            let word = typed[at], after = at + 1 < typed.count ? typed[at + 1] : ""
            let before = out.last.map { String($0.split(separator: " ").last ?? "") } ?? ""
            let ofFather = before == "ibn" || before == "bint"
            at += 1
            let isAbd = isOntoArticle(word, stem: "abd", vowels: "aeiu")
            let onto = writtenOntoArticle.first { $0.typed == word }?.plain
            let feminine = feminine(word, before: after)
            if word == "bin" && !(after.isEmpty && before.isEmpty) || word == "b" && !before.isEmpty && !after.isEmpty {
                out.append("ibn")
            } else if (word == "binte" || word == "binti") && !after.isEmpty {
                out.append("bint")
            } else if word == "um", !after.isEmpty {
                out.append("umm")
            } else if word == "abu", ofFather {
                out.append("abi")
            } else if word == "abi", !after.isEmpty, !ofFather, !["umm", "sunan", "bani", "banu"].contains(before) {
                out.append("abu")
            } else if (word == "banu" || word == "bani") && !after.isEmpty {
                if after.hasPrefix("isra") {
                    out += ["bani", after == "israel" || after == "israeel" ? "israil" : after]
                    at += 1
                } else {
                    out.append("banu")
                }
            } else if word == "sai", !(after.isEmpty && before.isEmpty) {
                out.append("say")       // Saʿy: alone it would find every "say"
            } else if !after.isEmpty, word != "abul", isOntoArticle(word, stem: "ab", vowels: "u"), after.hasPrefix(word.dropFirst(3)) {
                out += [ofFather ? "abi" : "abu", withArticle(name(after) ?? after)]
                at += 1
            } else if ["abd", "ubaid", "ubayd"].contains(word), after == "allah" || after == "allaah" {
                out.append(word == "abd" ? "abdullah" : "ubaydullah")
                at += 1
            } else if isAbd || onto != nil || feminine != nil {
                let first = isAbd ? "abd" : onto ?? feminine.map { name($0) ?? $0 } ?? word
                out.append(ofFather && first == "abu" ? "abi" : first)
                if !after.isEmpty {
                    out.append(withArticle(name(after) ?? after))
                    at += 1
                }
            } else if !after.isEmpty, ["dhul", "zul", "dhil", "zil"].contains(word), let name = name(after) {
                out.append("dhul" + name)
                at += 1
            } else if ["dhu", "dhi", "zu"].contains(word), after.hasPrefix("al") {
                at += 1
                var rest = String(after.dropFirst(2))       // "dhu alhijjah", or "dhu al hijjah"
                if rest.isEmpty, at < typed.count { rest = typed[at]; at += 1 }
                out.append("dhul" + (name(rest) ?? rest))
            } else if !after.isEmpty, word == "al" || word == "el" {
                out.append(["madina", "madinah", "medina"].contains(after) ? "madinah" : withArticle(name(after) ?? after))
                at += 1
            } else if !after.isEmpty, articles.contains(word), after.hasPrefix(word.dropFirst()), let name = name(after) {
                out.append(withArticle(name))
                at += 1
            } else {
                let one = one(word)
                out.append(ofFather && one.hasPrefix("abu ") ? "abi" + one.dropFirst(3) : one)
            }
        }
        let said = out.joined(separator: " ")
        if said.hasPrefix("abu ") { return [said, "abi " + said.dropFirst(4)] }
        if said.hasPrefix("abi ") { return [said, "abu " + said.dropFirst(4)] }
        return [said]
    }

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

    /// Only a doubled vowel, "ou", "dh", a z, "ai" or "au", a doubled y or a last "a" can be another spelling
    /// of a marked word.
    private static func mayDiffer(_ typed: [UInt8]) -> Bool {
        if typed.last == UInt8(ascii: "a") || hasDiphthong(typed) { return true }
        for (index, byte) in typed.enumerated() {
            if byte == UInt8(ascii: "z") { return true }
            guard index > 0 else { continue }
            let before = typed[index - 1]
            if byte == before, isVowel(byte) || byte == UInt8(ascii: "y") { return true }
            if before == UInt8(ascii: "o"), byte == UInt8(ascii: "u") { return true }
            if before == UInt8(ascii: "d"), byte == UInt8(ascii: "h") { return true }
        }
        return false
    }

    /// "ai", "ei", "ey" or "au": ay and aw as most readers type them.
    private static func hasDiphthong(_ typed: [UInt8]) -> Bool {
        zip(typed, typed.dropFirst()).contains { isAy($0, $1) || isAw($0, $1) }
    }

    private static func isAy(_ first: UInt8, _ second: UInt8) -> Bool {
        second == UInt8(ascii: "i") && (first == UInt8(ascii: "a") || first == UInt8(ascii: "e"))
            || first == UInt8(ascii: "e") && second == UInt8(ascii: "y")
    }

    private static func isAw(_ first: UInt8, _ second: UInt8) -> Bool {
        first == UInt8(ascii: "a") && second == UInt8(ascii: "u")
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
            if byte == UInt8(ascii: "i"), following == UInt8(ascii: "y") {
                let doubled = index + 2 < typed.count && typed[index + 2] == UInt8(ascii: "y")
                append(doubled ? ["iyy", "iy"] : ["iy", "iyy"])
                index += doubled ? 3 : 2
                continue
            }
            switch (byte, following) {
            case (UInt8(ascii: "a"), UInt8(ascii: "i")): append(["ai", "ay"]); index += 2
            case (UInt8(ascii: "e"), UInt8(ascii: "i")), (UInt8(ascii: "e"), UInt8(ascii: "y")): append(["ay"]); index += 2
            case (UInt8(ascii: "a"), UInt8(ascii: "u")): append(["au", "aw"]); index += 2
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
    /// only ever stands for a long one, so "book" does not reach the short u of Bukhārī. A last "a" reaches
    /// the h after it: "huraira" is the whole of Hurayrah.
    private static func reach(of typed: [UInt8], in entry: Entry) -> Int? {
        func walk(_ t: Int, _ e: Int) -> Int? {
            if t == typed.count {
                let isSilentH = typed.last == UInt8(ascii: "a") && e == entry.plain.count - 1 && entry.plain[e] == UInt8(ascii: "h")
                return isSilentH ? e + 1 : e
            }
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
            let after = e + 1 < entry.plain.count ? entry.plain[e + 1] : 0
            if letter == UInt8(ascii: "a"), after == UInt8(ascii: "y") && isAy(byte, next) || after == UInt8(ascii: "w") && isAw(byte, next),
               let end = walk(t + 2, e + 2) { return end }
            // One y or two: "safiya", "hudaibiyya".
            if letter == UInt8(ascii: "y"), byte == letter, e > 0, entry.plain[e - 1] == UInt8(ascii: "i"),
               (next == letter) != (after == letter), let end = walk(t + (next == letter ? 2 : 1), e + (after == letter ? 2 : 1)) { return end }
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

/// What `foldedForLatinSearch` needs on every call, made once: it runs for each row a search looks at (2026-12-28).
private enum LatinSearchFold {
    static let marks: Set<Unicode.Scalar> = ["'", "\u{2019}", "\u{2018}", "`", "\u{00B4}"]
    static let locale = Locale(identifier: "en_US_POSIX")
}

extension String {
    /// Lower case, without accents, and without apostrophes or the ʿ and ʾ that no keyboard has ("du'a" and
    /// "duʿāʾ" are both "dua"): what both sides of an English search are compared in. Arabic letters stay.
    var foldedForLatinSearch: String {
        var plain = foldingLatinDiacritics
        if plain.unicodeScalars.contains(where: LatinSearchFold.marks.contains) {
            plain = String(String.UnicodeScalarView(plain.unicodeScalars.filter { !LatinSearchFold.marks.contains($0) }))
        }
        return plain.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                             locale: LatinSearchFold.locale)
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
