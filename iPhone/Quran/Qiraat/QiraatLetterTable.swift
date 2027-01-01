#if os(iOS)
import SwiftUI

// Letter by Letter (Abu, 2026-12-15: "more diagrams and charts and helpful stuff ... for qiraat explorer
// too"): a word the riwayat read differently, set out as a table. A column is one letter of the word, a row
// is one way it is read, and the letters that change are boxed and named in words: kasrah, sukoon, a
// shaddah, a taa for a yaa. It is for the reader who sees that two words differ and cannot yet say where.
//
// The nineteen prints do not write alike. One marks a resting letter with a circle and another with a
// small kha, one sets a long alef on the line and another above it, and the Maghribi prints write the alef
// of "al" with a dot. `Letter.key` is the letter as it SOUNDS, with all of that folded away, so a box means
// the reading changes and never only the print.

// MARK: - A word taken apart

enum QiraatLetters {
    struct Letter: Equatable {
        /// As the print writes it, its marks with it.
        var raw: String
        /// The first letter of a word.
        let opensWord: Bool
        /// A letter written above the line, standing in a column of its own.
        var raised: Unicode.Scalar? = nil
        /// What its dot says, where it has one (`Sign`).
        var dot: UInt32? = nil
        /// Where it stands in the text, its marks with it, in UTF-16 units.
        var span = NSRange(location: 0, length: 0)
    }

    /// A letter as it sounds: who it is, and what rides on it.
    struct Key: Hashable {
        var base: Unicode.Scalar
        var marks: Set<UInt32>
    }

    /// What a mark says. Most are the mark's own scalar; the dots of the prints are named by what they do,
    /// since one dot does several things.
    enum Sign {
        static let fathah: UInt32 = 0x064E, dammah: UInt32 = 0x064F, kasrah: UInt32 = 0x0650
        static let shaddah: UInt32 = 0x0651, sukoon: UInt32 = 0x0652
        static let smallWaw: UInt32 = 0x06E5, smallYaa: UInt32 = 0x06E6
        /// A fathah inclined toward "eh": fully (imalah) or slightly (taqlil).
        static let lean: UInt32 = 1, slightLean: UInt32 = 2
        /// A hamzah said between itself and a long vowel (tashil).
        static let softened: UInt32 = 3
        /// A vowel passed over quickly (ikhtilas).
        static let clipped: UInt32 = 4
        /// The lips rounded for a dammah that is not said (ishmam).
        static let rounded: UInt32 = 5
        /// A saad read as a seen.
        static let asSeen: UInt32 = 6
        /// The small seen of ٱلۡمُصَۜيۡطِرُونَ, where the prints mean more than one thing by it.
        static let smallSeen: UInt32 = 7
        /// A breath held for a moment before going on (sakt).
        static let held: UInt32 = 8
        /// Written, and read only by one who stops there: the alef of أَنَا۠.
        static let silent: UInt32 = 9
        /// A tanween whose noon is given a dammah to reach the next word (مَّحۡظُورًا ٱنظُرۡ).
        static let joined: UInt32 = 10
        /// A tanween that takes the vowel of the hamzah after it (naql).
        static let carried: UInt32 = 11
    }

    static func isLetter(_ scalar: Unicode.Scalar) -> Bool {
        ((0x0621...0x064A).contains(scalar.value) && scalar.value != 0x0640) || scalar.value == 0x0671
    }

    static func letters(of text: String) -> [Letter] {
        var letters: [Letter] = []
        let scalars = Array(text.unicodeScalars)
        var opens = true
        var offset = 0
        func raise(_ scalar: Unicode.Scalar, as letter: Unicode.Scalar) {
            letters.append(Letter(raw: "\u{0640}" + String(scalar), opensWord: false, raised: letter, span: NSRange(location: offset, length: 1)))
        }
        for at in scalars.indices {
            let scalar = scalars[at]
            defer { offset += UTF16.width(scalar) }
            if scalar.properties.isWhitespace {
                opens = true
            } else if isLetter(scalar) {
                letters.append(Letter(raw: String(scalar), opensWord: opens, span: NSRange(location: offset, length: 1)))
                opens = false
            } else if scalar.value == 0x0640 {
                // A stroke that only carries a hamzah is the hamzah's seat: a letter of its own.
                let marks = scalars[(at + 1)...].prefix { !isLetter($0) && $0.value != 0x0640 && !$0.properties.isWhitespace }
                if marks.contains(where: { $0.value == 0x0654 || $0.value == 0x0655 }) {
                    letters.append(Letter(raw: String(scalar), opensWord: opens, span: NSRange(location: offset, length: 1)))
                    opens = false
                }
            } else if let last = letters.last {
                switch scalar.value {
                // A letter the copies leave out, written small above the line: the long alef, and the ya and
                // the noon of إِبۡرَٰهِـۧمَ and نُـۨجِي.
                case 0x0670 where !carriesAlef(last, after: letters.dropLast().last): raise(scalar, as: "ا")
                case 0x06E7: raise(scalar, as: "ي")
                case 0x06E8: raise(scalar, as: "ن")
                // A softened hamzah the print writes as a dot alone: the second of two (أَ۟ذَا, أَٰ۟نَّكَ), or one
                // after a long alef (ٱلسَّمَآ۟).
                case 0x06DF where last.raised == "ا" || (hasHamzah(last) && hasVowel(last))
                    || (last.raw.unicodeScalars.first == "ا" && !last.opensWord && !hasVowel(last)): raise(scalar, as: "ء")
                default:
                    guard !TajweedRules.stopSignScalars.contains(scalar.value) || scalar.value == 0x06DC else { continue }
                    // A leaning dot written after the raised alef is the letter's before it: طُغۡيٰٜنِهِمۡ.
                    let holder = last.raised == "ا" && isLow(scalar) && letters.count > 1 ? letters.count - 2 : letters.count - 1
                    letters[holder].raw.unicodeScalars.append(scalar)
                    letters[holder].span.length = offset + 1 - letters[holder].span.location
                }
            }
        }
        for index in letters.indices { letters[index].dot = dot(index, in: letters) }
        return letters
    }

    private static func isLow(_ scalar: Unicode.Scalar) -> Bool { scalar.value == 0x065C || scalar.value == 0x06EA }
    private static func hasVowel(_ letter: Letter) -> Bool { letter.raw.unicodeScalars.contains { (0x064E...0x0650).contains($0.value) } }
    static func hasHamzah(_ letter: Letter) -> Bool {
        letter.raw.decomposedStringWithCanonicalMapping.unicodeScalars.contains { $0.value == 0x0621 || $0.value == 0x0654 || $0.value == 0x0655 }
    }

    /// A ya or a waw that is only the seat of a raised alef ("ىٰ", "وٰ"): the two are one long vowel, after a
    /// letter that has a fathah, or leans in its place. After a resting letter the ya is a ya of its own.
    static func carriesAlef(_ letter: Letter, after before: Letter?) -> Bool {
        let scalars = letter.raw.unicodeScalars
        guard let base = scalars.first?.value, base == 0x0649 || base == 0x064A || base == 0x0648 else { return false }
        guard !scalars.contains(where: { (0x064B...0x0651).contains($0.value) || $0.value == 0x06E1 }) else { return false }
        return before?.raw.unicodeScalars.contains { $0.value == 0x064E || isLow($0) } ?? false
    }

    /// What a dot on a letter, or a small seen, says.
    private static func dot(_ index: Int, in letters: [Letter]) -> UInt32? {
        let letter = letters[index]
        if letter.raised == "ء" { return Sign.softened }
        let values = Set(letter.raw.unicodeScalars.map(\.value))
        if letter.raised != nil { return values.contains(0x06EC) ? Sign.softened : nil }
        let next = letters.indices.contains(index + 1) ? letters[index + 1] : nil
        guard let base = letter.raw.unicodeScalars.first(where: isLetter) else {
            // A hamzah on a stroke of its own that leans while the noon before it does not: وَنَـٜٔا (17:83).
            guard hasHamzah(letter), !hasVowel(letter), next.map(pairing) == "ا" else { return nil }
            return values.contains(0x065C) ? Sign.lean : values.contains(0x06EA) ? Sign.slightLean : nil
        }
        if values.contains(0x06DC) {
            guard base == "ص" else { return Sign.held }
            return letters.dropFirst(index + 1).prefix(4).map(pairing) == ["ي", "ط", "ر", "و"] ? Sign.smallSeen : Sign.asSeen
        }
        let low = values.contains(0x065C) || values.contains(0x06EA), high = values.contains(0x06EC)
        let long: Set<Unicode.Scalar> = ["ا", "ى", "ي", "و"]
        if base == "ا" || base == "ٱ" {
            // With a vowel of its own it is the start of a joined word (اِ۪شۡتَر۪يٰهُ). Without one the dot stands
            // for a hamzah, unless a long vowel follows: then too it is the joined start, as in ا۪ىٰتِنَا.
            guard low || high || values.contains(0x06DF), !hasVowel(letter) else { return nil }
            let joined = low && next.map { $0.raised == nil && !hasVowel($0) && long.contains(pairing($0)) } ?? false
            return joined ? nil : Sign.softened
        }
        if hasVowel(letter) {
            // On a waw it is the hamzah the waw stands for (يُوَ۬اخِذُ); on تَأۡمَ۬نَّا, the lips rounded.
            return high && !long.contains(base) ? Sign.rounded : nil
        }
        guard low || high else { return nil }
        if low {
            let beforeAlef = next.map { next in
                next.raised == "ا" || (!next.opensWord && !hasVowel(next) && !hasHamzah(next)
                    && next.raw.unicodeScalars.first.map(long.contains) ?? false)
            } ?? false
            // The ra of رٜءٜا leans with its hamzah; and the letters that open some surahs (طٜه) are written
            // without vowels, and lean as they stand.
            let leansOn = next.map { hasHamzah($0) && !hasVowel($0) && $0.raw.unicodeScalars.contains(where: isLow) } ?? false
            // Before a joined word the ra of رَءَا leans alone (رٜءَا ٱلۡقَمَرَ).
            let leansAlone = base == "ر" && next.map(hasHamzah) ?? false
            if beforeAlef || leansOn || leansAlone || !letters.contains(where: hasVowel) { return values.contains(0x065C) ? Sign.lean : Sign.slightLean }
        }
        if long.contains(base) { return Sign.softened }
        // Before a doubled letter a vowel passed over (يَه۬دِّي); elsewhere the lips rounded (س۬يٓءَ, لَّد۬نِهِۦ).
        if high, let next, !next.raw.unicodeScalars.contains(where: { $0.value == 0x0651 }) { return Sign.rounded }
        return Sign.clipped
    }

    static func key(_ letter: Letter) -> Key {
        let scalars = Array(letter.raw.decomposedStringWithCanonicalMapping.unicodeScalars)
        let values = Set(scalars.map(\.value))
        var marks = Set(values.compactMap { Self.marks[$0] })
        if let dot = letter.dot { marks.insert(dot) }
        // Before a ba the prints write a tanween as its vowel with a small meem beside it: مَوَدَّةَۢ بَيۡنَكُمۡ.
        if values.contains(0x06E2) || values.contains(0x06ED) {
            for (vowel, tanween) in [(Sign.fathah, UInt32(0x064B)), (Sign.dammah, 0x064C), (Sign.kasrah, 0x064D)] where marks.remove(vowel) != nil {
                marks.insert(tanween)
            }
        }
        // A raised alef may carry a hamzah (يَسۡتَٰٔذِنُكَ), and is then only its seat.
        if let raised = letter.raised {
            return Key(base: values.contains(0x0654) || values.contains(0x0655) || marks.contains(Sign.softened) ? "ء" : raised, marks: marks)
        }
        var base = scalars.first { isLetter($0) } ?? "ء"
        if values.contains(0x0654) || values.contains(0x0655) { base = "ء" }
        if base == "ى" { base = "ي" }
        if values.contains(0x0670), base == "ي" || base == "و" { base = "ا" }
        // The alef of "al" is silent mid-speech: a bare one, one with the wasl sign, and one written with
        // its starting vowel and a dot are the same letter.
        if base == "ٱ" || (base == "ا" && hasVowel(letter)) { return Key(base: "ا", marks: []) }
        // A softened hamzah is a hamzah, whether its print sets the dot on an alef, a ya or a waw.
        if marks.contains(Sign.softened) { base = "ء" }
        return Key(base: base, marks: marks)
    }

    /// The marks that change how a letter is said, each under one sign whichever way its print writes it.
    /// The madd sign is left out (how long each reader holds has its own place on the page), as are the
    /// signs for a silent letter (these texts write U+0652 for that, and U+06E1 for a resting one) and for
    /// the sound of a noon before the next word.
    private static let marks: [UInt32: UInt32] = [
        0x064E: Sign.fathah, 0x064F: Sign.dammah, 0x0650: Sign.kasrah, 0x0651: Sign.shaddah, 0x06E1: Sign.sukoon,
        0x064B: 0x064B, 0x064C: 0x064C, 0x064D: 0x064D, 0x08F0: 0x064B, 0x08F1: 0x064C, 0x08F2: 0x064D,
        0x0657: 0x064B, 0x065E: 0x064C, 0x0656: 0x064D, 0x06E5: Sign.smallWaw, 0x06E6: Sign.smallYaa,
        0x06EB: Sign.rounded, 0x06E0: Sign.silent,
    ]

    /// The words as they sound: two texts with one `sound` are one reading, however their prints write it
    /// (a joining alef with its vowel or the wasl sign, a ya with or without its dots, أَوَ لَا in one word or two).
    static func sound(_ text: String) -> [Key] { letters(of: text).map(key) }

    /// The same word but for how far its vowels lean: a lean runs through a whole reading (imalah, taqlil), so
    /// it makes no place of the word.
    static func sameButForALean(_ one: String, _ other: String) -> Bool {
        func level(_ text: String) -> [Key] {
            sound(text).map { key in
                guard key.marks.contains(Sign.lean) || key.marks.contains(Sign.slightLean) else { return key }
                return Key(base: key.base, marks: key.marks.subtracting([Sign.lean, Sign.slightLean]).union([Sign.fathah]))
            }
        }
        return level(one) == level(other)
    }

    // MARK: The same text, another tajweed

    /// Whether two spellings are one word, its letters and its vowels, said by another rule of tajweed: a vowel that
    /// leans or is passed over quickly, a hamzah softened, the lips rounded, a breath held. Where a print signs one of
    /// these it leaves the letter's own vowel out, so the two are not asked to agree on it there.
    static func sameButForTajweed(_ one: String, _ other: String) -> Bool {
        let a = sound(one), b = sound(other)
        guard a.count == b.count, a != b else { return false }
        let leaning: Set<UInt32> = [Sign.lean, Sign.slightLean], unvowelled: Set<UInt32> = [Sign.softened, Sign.clipped, Sign.rounded]
        let unheard: Set<UInt32> = [Sign.held, Sign.silent, Sign.joined, Sign.carried], vowels: Set<UInt32> = [Sign.fathah, Sign.dammah, Sign.kasrah]
        return zip(a, b).allSatisfy { x, y in
            guard x.base == y.base else { return false }
            func level(_ marks: Set<UInt32>) -> Set<UInt32> {
                let own = marks.subtracting(unheard)
                return own.isDisjoint(with: leaning) ? own : own.subtracting(leaning).union([Sign.fathah])
            }
            let p = level(x.marks), q = level(y.marks)
            guard !p.union(q).isDisjoint(with: unvowelled) else { return p == q }
            return p.subtracting(unvowelled).subtracting(vowels) == q.subtracting(unvowelled).subtracting(vowels)
        }
    }

    /// The letters two words part on, as ranges of each: those the table sets in a column that changes. A letter only
    /// one of them has is marked there, and in the other on the letter it would follow.
    static func parting(_ one: String, _ other: String) -> (one: [NSRange], other: [NSRange]) {
        let words = [letters(of: one), letters(of: other)]
        guard let columns = QiraatLetterTable.columns(words) else { return ([], []) }
        let keys = words.map { $0.map(key) }
        var marked: [Set<Int>] = [[], []]
        for at in columns.indices {
            let here = columns[at]
            if let a = here[0], let b = here[1] {
                if keys[0][a] != keys[1][b] { marked[0].insert(a); marked[1].insert(b) }
                continue
            }
            for side in 0...1 {
                if let own = here[side] {
                    marked[side].insert(own)
                } else if let near = columns[..<at].reversed().lazy.compactMap({ $0[side] }).first ?? columns[(at + 1)...].lazy.compactMap({ $0[side] }).first {
                    marked[side].insert(near)
                }
            }
        }
        func ranges(_ side: Int) -> [NSRange] {
            marked[side].sorted().map { index in
                let letter = words[side][index]
                // A letter written small above the line is lit with the one that carries it.
                return letter.raised != nil && index > 0 ? NSUnionRange(words[side][index - 1].span, letter.span) : letter.span
            }
        }
        return (ranges(0), ranges(1))
    }

    // MARK: Heard alone

    // What makes a difference real (Abu, 2026-12-29: "for no real changes it doesn't consider hamza a real change
    // like mu'minun versus muuminun what do you think?"): the word is said differently on its own. What only the
    // word before or after it makes (a hamzah that gives its vowel away, a meem drawn out, a letter merged in) and
    // how a print writes the joining alef are left to Every Difference.

    /// Whether a word is heard to differ when it is said on its own, begun with and stopped at.
    static func isHeardApart(_ word: String, from hafs: String) -> Bool {
        guard var a = alone(hafs), var b = alone(word) else { return false }
        guard a != b, let firstA = a.first, let firstB = b.first else { return a != b }
        // A hamzah a word opens with is lost or eased only after another word; begun with, it is said.
        let opened: (Key, Key) -> Bool = { full, other in
            full.base == "ء" && !full.marks.contains(Sign.softened) && (other.base == "ا" && other.marks.isEmpty || other.marks.contains(Sign.softened))
        }
        if opened(firstA, firstB) || opened(firstB, firstA) { a.removeFirst(); b.removeFirst() }
        if a == b { return false }
        // The hamzah a word ends in goes only before a hamzah that opens the next: جَآءَ أَمۡرُنَا.
        if let last = a.last, last.base == "ء", Array(a.dropLast()) == b { return false }
        // The meem and the haa of a pronoun, drawn out with a full letter where the copies write one.
        func drawn(_ long: [Key], _ short: [Key]) -> Bool {
            guard long.count == short.count + 1, let end = long.last, end.base == "و" || end.base == "ي", end.marks.isEmpty,
                  let held = short.last, held.base == "م" || held.base == "ه" else { return false }
            return Array(long.dropLast()) == short
        }
        return !drawn(a, b) && !drawn(b, a)
    }

    /// Whether two words end on different vowels, each written with one (كَيۡدِ, كَيۡدَ; دَرَجَٰتٖ, دَرَجَٰتِ): heard by whoever
    /// reads on, and no word before or after them makes it.
    static func endsOtherwise(_ word: String, than hafs: String) -> Bool {
        // The closed tanween and the open one are one vowel: which is written is the next word's doing.
        let vowels: [UInt32: UInt32] = [0x064B: 0x064B, 0x064C: 0x064C, 0x064D: 0x064D, 0x064E: 0x064E, 0x064F: 0x064F, 0x0650: 0x0650,
                                        0x08F0: 0x064B, 0x08F1: 0x064C, 0x08F2: 0x064D, 0x0657: 0x064B, 0x065E: 0x064C, 0x0656: 0x064D]
        func closing(_ text: String) -> UInt32? { letters(of: text).last?.raw.unicodeScalars.compactMap { vowels[$0.value] }.first }
        guard let a = closing(hafs), let b = closing(word) else { return false }
        return a != b
    }

    /// The word's sounds as it is said alone, or, `joined`, where it stands between its neighbours. Nil for the letters
    /// that open some surahs: they are said by name.
    private static func alone(_ text: String, joined: Bool = false) -> [Key]? {
        let letters = letters(of: text)
        guard letters.contains(where: hasVowel) else { return nil }
        var keys: [Key] = []
        for (at, letter) in letters.enumerated() {
            let scalars = letter.raw.unicodeScalars
            var key = key(letter)
            // Written and never read (جِاْيٓءَ, the alef after a plural's waw), or only the seat of a resting hamzah
            // (فَٱدَّٰرَٰءۡتُمۡ).
            if key.base == "ا", scalars.contains(where: { $0.value == 0x0652 }) { continue }
            if letter.raised == "ا", letters.indices.contains(at + 1), hasHamzah(letters[at + 1]), letters[at + 1].raw.unicodeScalars.contains(where: { $0.value == 0x06E1 }) { continue }
            let low = !hasVowel(letter) && !softens.contains(key.base) && scalars.contains(where: isLow)
            if joined {
                // The long alef it may be written over is no vowel of its own.
                if key.base == "ي", key.marks.isEmpty, let before = keys.last?.marks, !before.isDisjoint(with: [Sign.fathah, Sign.lean, Sign.slightLean]) { key.base = "ا" }
                key.marks.remove(Sign.silent)
            } else if key.marks.remove(Sign.lean) != nil || key.marks.remove(Sign.slightLean) != nil || low {
                // A vowel leaned is still that vowel.
                key.marks.remove(Sign.clipped)
                key.marks.insert(Sign.fathah)
            }
            // A long alef written as a ya: جَنَى, جَنَا.
            if key.base == "ي", key.marks.isEmpty, keys.last?.marks.contains(Sign.fathah) ?? false { key.base = "ا" }
            // A resting letter rests with its sign or without it; and what only joining makes (a breath held, an
            // alef read by one who stops) is not heard alone.
            if !joined { key.marks.subtract([Sign.sukoon, Sign.held, Sign.silent, Sign.joined, Sign.carried]) }
            if key.base == "ة" { key.base = "ت" }
            // A long ya or waw written small inside a word (إِۦلَٰفِهِمۡ) is the long vowel written large.
            let small: Unicode.Scalar? = key.marks.contains(Sign.smallYaa) ? "ي" : key.marks.contains(Sign.smallWaw) ? "و" : nil
            if !joined || at + 1 < letters.count { key.marks.subtract([Sign.smallYaa, Sign.smallWaw]) }
            keys.append(key)
            if let small, at + 1 < letters.count { keys.append(Key(base: small, marks: [])) }
        }
        // Stopped at, a tanween after a fathah is a long alef: قَوۡمَۢا and قَوۡماَۢ.
        if keys.count > 2, keys.last == Key(base: "ا", marks: []) {
            let before = keys.count - 2
            if keys[before].marks.remove(0x064B) != nil || keys[before].marks.isSubset(of: [Sign.shaddah]) { keys[before].marks.insert(joined ? 0x064B : Sign.fathah) }
        } else if joined, keys.count > 2, keys.last == Key(base: "ا", marks: [0x064B]) {
            keys[keys.count - 2].marks.insert(0x064B)
            keys[keys.count - 1].marks = []
        }
        // Begun with, a hamzah resting after a joining alef is a long vowel for everyone: ٱئۡتِنَا.
        if !joined, keys.count > 1, keys[0] == Key(base: "ا", marks: []), keys[1].marks.isEmpty, ["ء", "ي", "و"].contains(keys[1].base) { keys[1].base = "ي" }
        // The held lam of ٱللَّهِ and ٱلَّذِينَ, which some prints leave bare.
        for at in keys.indices.dropFirst() where keys[at] == Key(base: "ل", marks: [Sign.shaddah, Sign.fathah]) {
            if keys[at - 1].base == "ل" || keys[at - 1] == Key(base: "ا", marks: []) || at == 1 && keys[0].base == "ء" { keys[at].marks = [] }
        }
        if joined { return keys }
        // A shaddah on the first letter is the word before it, merged in; and a word stopped at loses the vowel
        // of its last letter.
        if let first = keys.indices.first { keys[first].marks.remove(Sign.shaddah) }
        if let last = keys.indices.last { keys[last].marks.formIntersection([Sign.shaddah]) }
        return keys
    }

    /// Whether a word is said otherwise where it stands in the ayah: everything `isHeardApart` hears, and what reading
    /// on makes of it, a vowel that leans, a letter merged into the next word, a noon hidden (Abu, 2027-01-01:
    /// "normalize so they're both the same then compare ... like an imaalah dot or jam al meem is still shown").
    /// `before` and `after` are Hafs's words on its two sides; `drawn`, that the riwayah draws out the meem before it,
    /// whose merging into this word is then gone with it; `plain`, that it merges a noon into a waw or a yaa without
    /// the sound of the nose (Khalaf), which its print writes as others write the merging Hafs has too.
    static func isSaidOtherwise(_ word: String, from hafs: String, before: String?, after: String?, drawn: Bool, plain: Bool) -> Bool {
        guard word != hafs else { return false }
        guard var a = alone(hafs, joined: true) else {
            // The letters that open a surah: only how their vowels lean is a reading.
            func leans(_ text: String) -> Set<Key> {
                Set(sound(text).filter { !$0.marks.isDisjoint(with: [Sign.lean, Sign.slightLean]) }.map { Key(base: $0.base, marks: $0.marks.intersection([Sign.lean, Sign.slightLean])) })
            }
            return leans(word) != leans(hafs)
        }
        guard var b = alone(word, joined: true), a != b else { return a != alone(word, joined: true) }
        let glides: Set<Unicode.Scalar> = ["ي", "و"]
        // مَن يَقُولُ and مَنۡ يَّقُولُ are one merging, written two ways.
        if let noon = a.last, noon == Key(base: "ن", marks: []), b.last == Key(base: "ن", marks: [Sign.sukoon]),
           let next = after.flatMap({ sound($0).first?.base }), glides.contains(next) { b[b.count - 1].marks = [] }
        if let first = a.first, let other = b.first, first.base == other.base, first.marks.contains(Sign.shaddah) != other.marks.contains(Sign.shaddah) {
            let merged = before.map { word in
                guard let last = sound(word).last(where: { $0.base != "ا" || !$0.marks.isEmpty }) else { return false }
                return last == Key(base: "ن", marks: []) || !last.marks.isDisjoint(with: [0x064B, 0x064C, 0x064D])
            } ?? false
            if other.marks.contains(Sign.shaddah) ? !plain && merged && glides.contains(first.base) : drawn {
                a[0].marks.remove(Sign.shaddah)
                b[0].marks.remove(Sign.shaddah)
            }
        }
        return a != b
    }

    /// The letters a low dot softens (a hamzah's seat), where on any other it leans.
    private static let softens: Set<Unicode.Scalar> = ["ا", "ٱ", "ي", "ى", "و"]

    // MARK: What a print only colours

    /// A sound the letters do not show: the print writes the word as Hafs does and colours it.
    enum Unwritten: String {
        /// The first letter's kasrah begun with a touch of dammah: قِيلَ and its sisters. The texts type the
        /// print's own dot for it (ق۬يلَ, read by `dot`) since 2026-12-25, so this answers only for a word that is
        /// still written with its kasrah.
        case ishmam = "unwritten_ishmam"
        /// The second of two hamzahs softened: أَئِمَّةٗ, أَئِنَّكُمۡ.
        case softened = "unwritten_softened"
        /// The noon of a tanween given a dammah before a word begun with one: مَّحۡظُورًا ٱنظُرۡ.
        case joined = "unwritten_joined"
        /// The noon of a tanween that ends an ayah given the vowel of the hamzah that opens the next, when the
        /// two are joined: Warsh's naql. Within an ayah his text writes it, on the word after.
        case carried = "unwritten_carried"

        /// The seven verbs the ishmam is read in, as their letters sound.
        private static let verbs: Set<String> = ["قيل", "غيض", "جايء", "جيء", "حيل", "سيق", "سيء", "سيءت"]

        /// What the colour on `word` says, where the rules of the readings settle it; `next` is the word after,
        /// and `opensAyah` whether an ayah begins with it.
        init?(word: String, next: String?, opensAyah: Bool = false) {
            let keys = QiraatLetters.sound(word)
            var letters = String(String.UnicodeScalarView(keys.map(\.base)))
            if letters.count > 3, letters.hasPrefix("و") { letters.removeFirst() }
            if Self.verbs.contains(letters) {
                self = .ishmam
            } else if keys.count > 2, keys[0].base == "ء", keys[1].base == "ء", keys[1].marks.contains(Sign.kasrah) {
                self = .softened
            } else if let last = keys.last(where: { $0.base != "ا" || !$0.marks.isEmpty }), !last.marks.isDisjoint(with: Self.tanween),
                      let first = next?.precomposedStringWithCanonicalMapping.unicodeScalars.first {
                if first == "ٱ" || first == "ا", !last.marks.contains(0x064C) {
                    self = .joined
                } else if opensAyah, "ءأإآ".unicodeScalars.contains(first) {
                    self = .carried
                } else {
                    return nil
                }
            } else {
                return nil
            }
        }

        private static let tanween: Set<UInt32> = [0x064B, 0x064C, 0x064D]

        /// The word's letters as they sound, with what the colour says put back on its letter.
        func sound(_ word: String) -> [Key] {
            var keys = QiraatLetters.sound(word)
            switch self {
            case .ishmam:
                if let at = keys.firstIndex(where: { $0.marks.contains(Sign.kasrah) }) { keys[at].marks.insert(Sign.rounded) }
            case .softened:
                keys[1].marks = [Sign.softened]
            case .joined, .carried:
                if let at = keys.lastIndex(where: { !$0.marks.isDisjoint(with: Self.tanween) }) {
                    keys[at].marks.insert(self == .joined ? Sign.joined : Sign.carried)
                }
            }
            return keys
        }

        var text: String {
            switch self {
            case .ishmam: String(localized: "Its kasrah begins with a touch of dammah (ishmam)")
            case .softened: String(localized: "Second hamzah softened")
            case .joined: String(localized: "Its tanween joins the next word with a dammah")
            case .carried: String(localized: "Joined to the next ayah, its tanween takes the vowel of the hamzah there (naql)")
            }
        }
    }

    /// What pairs a letter of one reading with a letter of another: the letter without its hamzah.
    static func pairing(_ letter: Letter) -> Unicode.Scalar {
        if let raised = letter.raised { return raised }
        let scalars = letter.raw.decomposedStringWithCanonicalMapping.unicodeScalars
        guard let base = scalars.first(where: { isLetter($0) }) else { return "ي" }
        switch base {
        case "ٱ": return "ا"
        case "ى": return "ي"
        default: return base
        }
    }

    // MARK: Words for them

    static func name(of key: Key) -> String {
        let letter = String(key.base)
        let name = (standardArabicLetters + otherArabicLetters).first { $0.letter == letter }?.displayName ?? letter
        return name.capitalizingFirstLetter
    }

    /// The marks in words, a shaddah before its vowel.
    static func names(of marks: Set<UInt32>) -> [String] {
        order.compactMap { entry in marks.contains(entry.mark) ? entry.name : nil }
    }

    private static var order: [(mark: UInt32, name: String)] {
        [
            (Sign.shaddah, String(localized: "Shaddah")), (Sign.fathah, String(localized: "Fathah")), (Sign.dammah, String(localized: "Dammah")),
            (Sign.kasrah, String(localized: "Kasrah")), (Sign.sukoon, String(localized: "qiraat.mark.sukoon", defaultValue: "Sukoon")),
            (0x064B, String(localized: "Fathatayn")), (0x064C, String(localized: "Dammatayn")), (0x064D, String(localized: "Kasratayn")),
            (Sign.smallWaw, String(localized: "Small waaw")), (Sign.smallYaa, String(localized: "Small yaa")),
            (Sign.lean, String(localized: "Imalah")), (Sign.slightLean, String(localized: "Taqlil")),
            (Sign.softened, String(localized: "qiraat.mark.softened", defaultValue: "Softened")), (Sign.clipped, String(localized: "Ikhtilas")),
            (Sign.rounded, String(localized: "Ishmam")), (Sign.asSeen, String(localized: "Read as seen")),
            (Sign.smallSeen, String(localized: "Small seen")), (Sign.held, String(localized: "qiraat.mark.pause", defaultValue: "Pause")),
            (Sign.silent, String(localized: "qiraat.mark.silent", defaultValue: "Silent")), (Sign.joined, String(localized: "Then dammah")),
            (Sign.carried, String(localized: "Naql")),
        ]
    }

    // MARK: Letters as they stand in the word

    private static let joiner = "\u{200D}"
    private static func joinsNext(_ letter: Letter) -> Bool {
        if letter.raised != nil { return true }
        guard let base = letter.raw.decomposedStringWithCanonicalMapping.unicodeScalars.first else { return false }
        return !["ا", "ٱ", "د", "ذ", "ر", "ز", "و", "ء", "ة", "ى"].contains(base)
    }

    /// Each letter in the shape it has inside its word.
    static func shaped(_ letters: [Letter]) -> [String] {
        letters.indices.map { index in
            let letter = letters[index]
            if letter.raised != nil { return letter.raw }
            var before = index - 1
            while before >= 0, letters[before].raised != nil { before -= 1 }
            let joined = !letter.opensWord && before >= 0 && joinsNext(letters[before]) && letter.raw.unicodeScalars.first != "ء"
            var after = index + 1
            while after < letters.count, letters[after].raised != nil { after += 1 }
            let joins = after < letters.count && !letters[after].opensWord && joinsNext(letter) && letters[after].raw.unicodeScalars.first != "ء"
            return (joined ? joiner : "") + letter.raw + (joins ? joiner : "")
        }
    }
}

// MARK: - The table

struct QiraatLetterTable: Equatable {
    struct Cell: Equatable {
        let text: String
        let key: QiraatLetters.Key
        /// What the cell is, in words, where its column changes.
        var notes: [String] = []
    }

    struct Row: Equatable {
        let names: String
        let voices: Int
        let face: String
        /// A cell for each column; nil where this reading has no such letter.
        var cells: [Cell?]
    }

    private(set) var rows: [Row]
    /// The columns that change, and those a new word starts at.
    let changed: Set<Int>
    let opens: Set<Int>
    var columns: Int { rows.first?.cells.count ?? 0 }

    /// A table as wide as a phone can show: past this many letters the cells are too small to read.
    static let most = 13

    /// Nil where there is nothing to set out: readings of too many letters, or that differ only in what the
    /// table does not show (the length of a madd).
    init?(_ readings: [QiraatSiteReading], names: (QiraatSiteReading) -> String, face: (QiraatSiteReading) -> String) {
        let given = readings.filter { !$0.text.isEmpty }
        guard given.count > 1 else { return nil }
        let words = given.map { QiraatLetters.letters(of: $0.text) }
        guard let columns = Self.columns(words), columns.count <= Self.most else { return nil }

        var rows = given.indices.map { index in
            let shaped = QiraatLetters.shaped(words[index])
            // As the reading was grouped, with what its print only colours; else as its letters stand.
            let own = given[index].sound, keys = own.count == words[index].count ? own : words[index].map(QiraatLetters.key)
            return Row(names: names(given[index]), voices: given[index].tags.count, face: face(given[index]), cells: columns.map { column in
                column[index].map { Cell(text: shaped[$0], key: keys[$0]) }
            })
        }
        var changed = Set<Int>(), opens = Set<Int>()
        for column in columns.indices {
            if columns[column].indices.contains(where: { row in columns[column][row].map { words[row][$0].opensWord } ?? false }) { opens.insert(column) }
            let keys = rows.map { $0.cells[column]?.key }
            guard Set(keys).count > 1 else { continue }
            changed.insert(column)
            let bases = Set(keys.compactMap { $0?.base }), marks = Set(keys.compactMap { $0?.marks })
            // A letter only some of them have is named by itself.
            let named = bases.count > 1 || keys.contains(nil)
            for row in rows.indices {
                guard let key = rows[row].cells[column]?.key else { continue }
                var notes = named ? [QiraatLetters.name(of: key)] : []
                if marks.count > 1 || (named && bases.count == 1) { notes += QiraatLetters.names(of: key.marks) }
                rows[row].cells[column]?.notes = notes
            }
        }
        guard !changed.isEmpty else { return nil }
        self.rows = rows
        self.changed = changed
        self.opens = opens.subtracting([0])
    }

    /// The readings' letters lined up: for each column, each reading's letter there. Every reading is paired
    /// with the first on the letters both have; what stands between two pairs is paired in order, and what
    /// is left over takes a column of its own.
    static func columns(_ words: [[QiraatLetters.Letter]]) -> [[Int?]]? {
        guard let first = words.first, !first.isEmpty else { return nil }
        var columns: [[Int?]] = first.indices.map { [$0] }
        for (row, word) in words.enumerated().dropFirst() {
            let spine = columns.map { column -> Unicode.Scalar in
                let holder = column.indices.first { column[$0] != nil } ?? 0
                return QiraatLetters.pairing(words[holder][column[holder] ?? 0])
            }
            let pairs = QiraatLetterDiff.lcsPairs(spine, word.map(QiraatLetters.pairing), equal: ==) + [(columns.count, word.count)]
            var next: [[Int?]] = []
            var column = 0, letter = 0
            for (toColumn, toLetter) in pairs {
                while column < toColumn || letter < toLetter {
                    let blank: [Int?] = Array(repeating: nil, count: row)
                    let mine: Int? = letter < toLetter ? letter : nil
                    next.append((column < toColumn ? columns[column] : blank) + [mine])
                    if column < toColumn { column += 1 }
                    if letter < toLetter { letter += 1 }
                }
                if toColumn < columns.count {
                    next.append(columns[toColumn] + [toLetter])
                    column = toColumn + 1
                    letter = toLetter + 1
                }
            }
            columns = next
        }
        return columns
    }
}

// MARK: - The picture

struct QiraatLetterGrid: View, Equatable {
    let table: QiraatLetterTable
    let accent: Color
    /// The color of the columns that change, where it is not the accent.
    var mark: Color? = nil

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.table == rhs.table && lhs.accent == rhs.accent && lhs.mark == rhs.mark }

    @ScaledMetric(relativeTo: .footnote) private var scaled: CGFloat = 1

    fileprivate struct Plot: Equatable {
        let width: CGFloat
        let scale: CGFloat
        let cell: CGFloat
        let gap: CGFloat = 8
        let starts: [CGFloat]
        /// What stands under each cell, by row and column.
        let labels: [[Label]]
        let notes: CGFloat
        let rows: Int

        struct Label: Equatable {
            var lines: [String] = []
            var room: CGFloat = 0
        }

        init(_ table: QiraatLetterTable, width: CGFloat, scale: CGFloat) {
            self.width = width
            self.scale = scale
            rows = table.rows.count
            let gaps = CGFloat(table.opens.count) * gap
            let cell = min(46 * scale, (width - gaps) / CGFloat(max(table.columns, 1)))
            self.cell = cell
            // A word is laid out from the right, as it is written, in every language.
            var starts: [CGFloat] = [], at = width
            for column in 0..<table.columns {
                if table.opens.contains(column) { at -= gap }
                at -= cell
                starts.append(at)
            }
            self.starts = starts
            labels = table.rows.map { row in
                row.cells.indices.map { column in
                    guard let notes = row.cells[column]?.notes, !notes.isEmpty else { return Label() }
                    // A name may reach under a neighbour that has none of its own, as far on one side as on the other.
                    func reach(_ neighbour: Int) -> CGFloat {
                        guard row.cells.indices.contains(neighbour) else { return neighbour < 0 ? 0 : max(starts[column], 0) }
                        return row.cells[neighbour]?.notes.isEmpty ?? true ? cell * 0.45 : 0
                    }
                    let room = cell - 1 + 2 * min(reach(column - 1), reach(column + 1))
                    // One of two words breaks in two before it shrinks.
                    return Label(lines: notes.flatMap { note in
                        DataTextWidth.widest([note], size: Self.points * scale, weight: .medium) <= room
                            ? [note] : note.split(separator: " ").map(String.init)
                    }, room: room)
                }
            }
            notes = CGFloat(labels.joined().map(\.lines.count).max() ?? 0)
        }

        /// The size of the names under the cells, before the text size.
        static let points: CGFloat = 10

        var head: CGFloat { 20 * scale }
        var box: CGFloat { 44 * scale }
        var foot: CGFloat { notes * 12 * scale + 4 }
        var row: CGFloat { head + box + foot + 8 }
        var height: CGFloat { CGFloat(rows) * row - 4 }

        func rect(_ row: Int, _ column: Int) -> CGRect {
            CGRect(x: starts[column], y: CGFloat(row) * self.row + head, width: cell, height: box).insetBy(dx: 1.5, dy: 0)
        }
    }

    private func plot(_ width: CGFloat) -> Plot { Plot(table, width: max(width, 1), scale: min(max(scaled, 1), 1.5)) }

    var body: some View {
        HeightFromWidth(height: { plot($0).height }) {
            ScrubPicture(
                ink: { size in QiraatLetterGridInk(table: table, plot: plot(size.width), accent: accent, mark: mark ?? accent).equatable() },
                find: { point, size -> Int? in
                    let plot = plot(size.width)
                    return plot.starts.indices.min { abs(plot.starts[$0] + plot.cell / 2 - point.x) < abs(plot.starts[$1] + plot.cell / 2 - point.x) }
                },
                mark: { spot, size in
                    if let spot {
                        let plot = plot(size.width)
                        ForEach(0..<table.rows.count, id: \.self) { row in
                            Path(roundedRect: plot.rect(row, spot), cornerRadius: 8, style: .continuous).stroke(Color.primary, lineWidth: 1.6)
                        }
                        .allowsHitTesting(false)
                    }
                },
                anchor: { spot, size in
                    let box = plot(size.width).rect(0, spot)
                    return CGPoint(x: box.midX, y: box.minY)
                },
                callout: { spot in callout(spot) }
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Letter by Letter"))
        .accessibilityValue(spoken)
    }

    private func callout(_ column: Int) -> DataCallout {
        var lines = table.rows.map { row in
            DataCallout.Line(label: String(localized: "\(row.voices) riwayat"), value: Self.words(row.cells[column]))
        }
        if !table.changed.contains(column) { lines = [DataCallout.Line(value: Self.words(table.rows[0].cells[column]))] }
        return DataCallout(String(localized: "Letter \(column + 1) of \(table.columns)"), lines: lines)
    }

    /// "yaa, kasrah".
    private static func words(_ cell: QiraatLetterTable.Cell?) -> String {
        guard let cell else { return String(localized: "Not read") }
        return ([QiraatLetters.name(of: cell.key)] + QiraatLetters.names(of: cell.key.marks)).formatted(.list(type: .and, width: .narrow))
    }

    private var spoken: String {
        table.changed.sorted().map { column in
            String(localized: "Letter \(column + 1) of \(table.columns)") + ": "
                + table.rows.map { "\(Self.words($0.cells[column])) (\($0.names))" }.joined(separator: "; ")
        }.joined(separator: ". ")
    }
}

private struct QiraatLetterGridInk: View, Equatable {
    let table: QiraatLetterTable
    let plot: QiraatLetterGrid.Plot
    let accent: Color
    let mark: Color

    var body: some View {
        Canvas { context, size in
            let rightToLeft = AppLanguage.isRightToLeft
            for (row, reading) in table.rows.enumerated() {
                // Everyone's name where the line holds them, else how many they are: the card above names them.
                let named = context.fitted(reading.names, size: 11 * plot.scale, least: 9 * plot.scale, weight: .medium, color: .secondary, width: size.width)
                if named.size.width <= size.width {
                    context.draw(named.text, in: CGRect(x: rightToLeft ? max(size.width - named.size.width, 0) : 0, y: CGFloat(row) * plot.row,
                                                        width: min(named.size.width + 1, size.width), height: plot.head))
                } else {
                    context.countPill(String(localized: "\(reading.voices) riwayat"), at: CGPoint(x: rightToLeft ? size.width : 0, y: CGFloat(row) * plot.row),
                                      anchor: rightToLeft ? .topTrailing : .topLeading, size: 11 * plot.scale, accent: accent)
                }
                for column in 0..<table.columns {
                    let box = plot.rect(row, column)
                    let shape = Path(roundedRect: box, cornerRadius: 8, style: .continuous)
                    let changes = table.changed.contains(column)
                    guard let cell = reading.cells[column] else {
                        context.stroke(shape, with: .color(.primary.opacity(0.3)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        continue
                    }
                    context.fill(shape, with: .color(changes ? mark.opacity(0.16) : .primary.opacity(0.05)))
                    if changes { context.stroke(shape, with: .color(mark.opacity(0.55)), lineWidth: 1) }
                    let points = min(24 * plot.scale, plot.cell * 0.68)
                    context.draw(context.mushafWord(cell.text, face: reading.face, size: points), at: CGPoint(x: box.midX, y: box.midY), anchor: .center)
                    let label = plot.labels[row][column]
                    for (line, note) in label.lines.enumerated() {
                        let word = context.fitted(note, size: QiraatLetterGrid.Plot.points * plot.scale, weight: .medium, color: .primary, width: label.room)
                        context.draw(word.text, at: CGPoint(x: box.midX, y: box.maxY + 4 + (CGFloat(line) + 0.5) * 12 * plot.scale), anchor: .center)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}
#endif
