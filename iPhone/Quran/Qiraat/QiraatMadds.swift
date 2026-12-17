import Foundation

// The madds of an ayah, found in each reading's own words by the classical rule, for the Qiraat Explorer
// and the Madds of the Ten. Nothing here colours the text: it names the word, the kind of madd, and who
// has it. How long each reader holds it is `QiraatMaddLengths`.

/// The madds the readings part over, in the order the page teaches them.
enum QiraatMaddKind: String, CaseIterable, Hashable {
    /// A long vowel and a hamzah in one word: جَآءَ.
    case muttasil
    /// A long vowel that ends a word, and a hamzah that opens the next: بِمَآ أُنزِلَ.
    case munfasil
    /// A long vowel before a letter that is always resting or doubled: ٱلضَّآلِّينَ, and the opening letters.
    case lazim
    /// A hamzah and then its long vowel, ءَامَنُواْ. Held longer by Warsh alone.
    case badal
    /// A resting waw or ya after a fathah, before a hamzah in its word: شَيۡءٖ. Warsh alone.
    case lin
}

/// One madd in a reading's text: the words it stands in, as indices of that text's own words.
struct QiraatMadd: Hashable {
    let kind: QiraatMaddKind
    let words: ClosedRange<Int>
}

enum QiraatMaddFinder {
    // MARK: - A word as it sounds

    /// A letter with its marks, or a long vowel written small (the dagger alif, the small waw and ya).
    private struct Sound {
        enum Vowel { case none, a, i, u, tanwin, resting }
        var letter: Unicode.Scalar
        var vowel = Vowel.none
        var doubled = false
        var hamzah = false
        var maddah = false
        /// Written and never said when reading on: the alif of ءَامَنُواْ, the waw of أُوْلَٰٓئِكَ.
        var silent = false
        /// The dot that marks a hamzah eased, or the vowel a joining alif begins with.
        var eased = false
        /// Written small above the line rather than as a letter.
        var small = false
        var long = false
    }

    private static let alif: Unicode.Scalar = "\u{0627}", waw: Unicode.Scalar = "\u{0648}"
    private static let ya: Unicode.Scalar = "\u{064A}", maqsurah: Unicode.Scalar = "\u{0649}"
    private static let tatweel: Unicode.Scalar = "\u{0640}"

    private static func sounds(_ word: String) -> [Sound] {
        var out: [Sound] = []
        for scalar in word.unicodeScalars {
            switch scalar.value {
            case 0x0621, 0x0623...0x0626:
                out.append(Sound(letter: scalar, hamzah: true))
            case 0x0622:
                out.append(Sound(letter: "\u{0621}", vowel: .a, hamzah: true))
                out.append(Sound(letter: alif))
            case 0x0627, 0x0628...0x064A, 0x0671, 0x066E, 0x06CC:
                out.append(Sound(letter: scalar))
            case 0x0670:
                // Over a ya or a waw that carries no vowel the dagger says that letter is read as an alif.
                if let last = out.last, last.vowel == .none, !last.hamzah, !last.small, last.letter == maqsurah || last.letter == waw || last.letter == ya,
                   out.count > 1 {
                    out[out.count - 1].letter = maqsurah
                } else {
                    out.append(Sound(letter: alif, small: true))
                }
            case 0x06E5: out.append(Sound(letter: waw, small: true))
            case 0x06E6, 0x06E7: out.append(Sound(letter: ya, small: true))
            default:
                guard !out.isEmpty else { continue }
                let last = out.count - 1
                switch scalar.value {
                case 0x064E: out[last].vowel = .a
                case 0x0650: out[last].vowel = .i
                case 0x064F: out[last].vowel = .u
                case 0x064B, 0x064C, 0x064D, 0x0656, 0x0657, 0x065E, 0x08F0, 0x08F1, 0x08F2: out[last].vowel = .tanwin
                case 0x06E1: out[last].vowel = .resting
                case 0x0651: out[last].doubled = true
                case 0x0652, 0x06E0, 0x06DF: out[last].silent = true
                case 0x0653:
                    // Hafs's ٱلۡأٓخِرَةِ: the sign over the hamzah is its long alif.
                    if out[last].letter.value == 0x0623, out[last].vowel == .none {
                        out[last].vowel = .a
                        out.append(Sound(letter: alif))
                    } else {
                        out[last].maddah = true
                    }
                case 0x0654, 0x0655:
                    // A hamzah written on a letter that is already finished is a letter of its own: شَيۡٔٗا.
                    let seat = out[last]
                    if seat.letter != tatweel, seat.vowel != .none || seat.maddah || seat.silent {
                        out.append(Sound(letter: "\u{0621}", hamzah: true))
                    } else {
                        out[last].hamzah = true
                    }
                case 0x06EC: out[last].eased = true
                // The tilted vowel, slight or full, stands where the fathah would.
                case 0x06EA, 0x065C: if out[last].vowel == .none { out[last].vowel = .a }
                default: break
                }
            }
        }
        silence(&out)
        for index in out.indices.dropFirst() {
            let sound = out[index]
            guard sound.vowel == .none, !sound.doubled, !sound.hamzah, !sound.silent, !sound.eased else { continue }
            let before = out[..<index].last { !$0.silent }?.vowel
            switch sound.letter {
            case alif where !sound.small:
                // The reader's texts come without the mark on a silent alif, so its place says it is one:
                // after a vowel not its own (قَالُوا, جِايٓءَ), or before a resting letter (تَايۡـَٔسُوا), where
                // a long vowel would carry the madd sign.
                let next = index + 1 < out.count ? out[index + 1] : nil
                if before == .a, !(next?.vowel == .resting && !sound.maddah && next?.doubled == false) {
                    out[index].long = true
                } else {
                    out[index].silent = true
                }
            case alif: out[index].long = true
            case maqsurah: out[index].long = before == .a || before == .i
            case waw: out[index].long = before == .u || sound.small
            case ya, "\u{06CC}": out[index].long = before == .i || sound.small
            default: break
            }
        }
        return out.filter { !$0.silent }
    }

    // MARK: - The rule

    /// The words whose waw or ya is written and never said, told by their spelling: the reader's texts of
    /// the other riwayat come without the small circle that says so in Hafs's.
    private static func silence(_ word: inout [Sound]) {
        let letters = word.map(\.letter.value)
        let lam: UInt32 = 0x0644, waw: UInt32 = 0x0648, ya: UInt32 = 0x064A
        for index in word.indices.dropFirst() where word[index].vowel == .none && !word[index].hamzah && !word[index].small {
            let after = Array(letters[(index + 1)...])
            let hamzah = word[index - 1].hamzah || [0x0627].contains(letters[index - 1])
            if letters[index] == waw, hamzah, after.first == lam, after.count > 1, [0x0627, waw, ya].contains(after[1]) {
                // أُوْلَٰٓئِكَ, أُوْلُواْ, أُوْلِي, أُوْلَآءِ. Not أُولَىٰ, whose lam has a ya for its alif.
                word[index].silent = true
            } else if letters[index] == waw, hamzah, after.prefix(3) == [0x0631, ya, 0x0643] {
                word[index].silent = true // سَأُوْرِيكُمۡ
            } else if letters[index] == ya, word[index - 1].hamzah, index >= 2,
                      (letters[index - 2] == lam && after.first == 0x0647) || (letters[index - 2] == 0x0641 && after == [0x0646]) {
                word[index].silent = true // مَلَإِيْهِۦ, أَفَإِيْن
            }
        }
        // وَنَبۡلُوَاْ: the alif after a waw that ends its verb with a fathah.
        if word.count > 2, let last = word.last, last.letter == alif, !last.small, !last.maddah, !last.hamzah, last.vowel == .none,
           word[word.count - 2].letter.value == waw, word[word.count - 2].vowel == .a, !word[word.count - 2].doubled {
            word[word.count - 1].silent = true
        }
    }

    /// The opening letters that hold a madd of six, as bare letters. طه has none, and no word of the
    /// Quran is written with these letters under a madd sign otherwise.
    private static let openings: Set<String> = [
        "الم", "المص", "الر", "المر", "كهيعص", "طسم", "طس", "يس", "ص", "حم", "عسق", "ق", "ن",
    ]

    /// Some prints write them bare (الٓمٓ), some with the vowels of their names (أَلَٓمِّٓ).
    private static func isOpening(_ word: String) -> Bool {
        guard word.unicodeScalars.contains("\u{0653}") else { return false }
        let bare = word.unicodeScalars.filter { (0x0621...0x064A).contains($0.value) }.map { $0.value == 0x0623 ? alif : $0 }
        return bare.count <= 5 && openings.contains(String(String.UnicodeScalarView(bare)))
    }

    /// يَٰٓ and هَٰٓ are words of their own written onto the next one, so what follows them is the separated
    /// madd: يَٰٓأَيُّهَا, هَٰٓؤُلَآءِ. True when the long vowel at `index` is theirs.
    private static func isParticle(_ word: [Sound], _ index: Int) -> Bool {
        guard word[index].small, index >= 1, word[index - 1].letter == ya || word[index - 1].letter == "\u{0647}" else { return false }
        return index == 1 || (index == 2 && (word[0].letter == waw || word[0].letter == "\u{0641}"))
    }

    /// Whether the letter at `index` carries no vowel of its own. The prints leave a resting letter bare
    /// when the one after it hides or swallows it: the lam of ءَآلذَّكَرَيۡنِ, the nun of ءَآنذَرۡتَهُمۡ.
    private static func rests(_ word: [Sound], _ index: Int) -> Bool {
        let letter = word[index]
        if letter.vowel == .resting { return !letter.long }
        return letter.vowel == .none && !letter.long && !letter.hamzah && !letter.eased && index + 1 < word.count
    }

    /// The joined, the separated and the necessary madds of a text. Every print writes the madd sign over
    /// the joined and the necessary; the separated one only where its reader lengthens it, so that one is
    /// known by its place.
    static func madds(in words: [String]) -> [QiraatMadd] {
        let heard = words.map(sounds)
        var out: [QiraatMadd] = []
        for (at, word) in heard.enumerated() where !word.isEmpty {
            if isOpening(words[at]) { out.append(QiraatMadd(kind: .lazim, words: at...at)); continue }
            for index in word.indices where word[index].long {
                if index + 1 < word.count {
                    let next = word[index + 1]
                    if next.hamzah {
                        if isParticle(word, index) {
                            out.append(QiraatMadd(kind: .munfasil, words: at...at))
                        } else if word[index].maddah {
                            out.append(QiraatMadd(kind: .muttasil, words: at...at))
                        }
                    } else if word[index].maddah, next.letter == ya, next.vowel == .none, isIsrail(word, easing: true) {
                        // Abu Jafar eases the hamzah of إِسۡرَآءِيلَ and the print writes only the ya after it.
                        out.append(QiraatMadd(kind: .muttasil, words: at...at))
                    } else if word[index].maddah, next.doubled || rests(word, index + 1) || isAlAn(word) {
                        out.append(QiraatMadd(kind: .lazim, words: at...at))
                    }
                } else if let after = heard.indices.first(where: { $0 > at && !heard[$0].isEmpty }), let first = heard[after].first {
                    if first.hamzah {
                        out.append(QiraatMadd(kind: .munfasil, words: at...after))
                    } else if first.letter == "\u{062A}", first.doubled, word[index].maddah {
                        // Al-Bazzi's doubled ta: وَلَا تَّيَمَّمُواْ.
                        out.append(QiraatMadd(kind: .lazim, words: at...after))
                    }
                }
            }
        }
        return unique(out)
    }

    private static func unique(_ madds: [QiraatMadd]) -> [QiraatMadd] {
        var seen = Set<QiraatMadd>()
        return madds.filter { seen.insert($0).inserted }
    }

    /// Whether a word holds a hamzah whose long vowel is not stretched by what comes after it, and
    /// whether that hamzah opens the word (after the article, if it has one).
    private static func badal(_ words: [[Sound]], _ at: Int) -> (found: Bool, opens: Bool) {
        let word = words[at]
        for index in word.indices.dropLast() where word[index + 1].long && !word[index + 1].maddah {
            // An alif with the dot after a hamzah is the second hamzah, eased: ءَاٰ۬مَنتُم.
            let softened = index > 0 && word[index].eased && word[index].letter == alif && word[index - 1].hamzah
            guard word[index].hamzah || softened else { continue }
            if index + 2 < word.count {
                let next = word[index + 2]
                if next.hamzah || next.doubled || (next.vowel == .resting && !next.long) { continue }
            } else if let after = words.indices.first(where: { $0 > at && !words[$0].isEmpty }), let first = words[after].first {
                // Before a hamzah it is the separated madd. Before a joining alif (رَءَا اَ۬لۡقَمَرَ) it is
                // not said at all unless he stops there.
                if first.hamzah || joins(words[after]) { continue }
            }
            // After a sound resting letter of its own word the vowel stays at two: قُرۡءَان, مَسۡـُٔولٗا.
            let before = index > 0 ? word[index - 1] : nil
            let article = before?.letter == "\u{0644}" && before?.vowel == .resting
            if let before, before.vowel == .resting, !article, before.letter != waw, before.letter != ya { continue }
            return (true, index == 0 || article)
        }
        return (false, false)
    }

    /// Whether a word opens with a joining alif, so a long vowel before it drops: ٱلۡقَمَرَ, اَ۬لۡقَمَرَ.
    private static func joins(_ word: [Sound]) -> Bool {
        guard let first = word.first, !first.hamzah else { return false }
        if first.letter.value == 0x0671 { return true }
        return first.letter == alif && !first.long && word.count > 1 && (word[1].doubled || word[1].vowel == .resting || word[1].vowel == .none)
    }

    private static func isIsrail(_ word: [Sound], easing: Bool = false) -> Bool {
        let letters = word.filter { !$0.small && !$0.long }.map(\.letter)
        guard let sin = letters.firstIndex(of: "\u{0633}"), sin + 1 < letters.count else { return false }
        return letters[sin + 1] == "\u{0631}" && letters.last == "\u{0644}" && (easing || word.contains { $0.hamzah })
            && word.first?.letter != "\u{0633}"
    }

    /// ءَآلۡـَٰٔنَ (10:51, 10:91) where Nafi passes the hamzah's vowel to the lam: ءَآلَٰنَ. The madd stays.
    private static func isAlAn(_ word: [Sound]) -> Bool {
        word.map(\.letter) == ["\u{0621}", alif, "\u{0644}", alif, "\u{0646}"]
    }

    /// Warsh's two: the vowel after a hamzah, and the soft waw or ya before one.
    /// `hafs` is the Hafs text and `pairs` its words against Warsh's: where he passes a hamzah's vowel back
    /// and drops it (وَبِالَاخِرَةِ) or softens it, only Hafs's word still shows that a hamzah stood there.
    static func warsh(in words: [String], hafs: [String], pairs: [Int: Int]) -> [QiraatMadd] {
        let heard = words.map(sounds), reference = hafs.map(sounds)
        var out: [QiraatMadd] = []
        var held = Set<Int>()
        for (at, word) in heard.enumerated() where !word.isEmpty {
            if badal(heard, at).found, !isIsrail(word) {
                held.insert(at)
                // ءَامِنتُم and ءَالِدُ: there the alif is his second hamzah softened, not a vowel after one.
                if let theirs = pairs.first(where: { $0.value == at })?.key, reference.indices.contains(theirs) {
                    let word = reference[theirs]
                    if word.count > 2, word[0].hamzah, word[1].hamzah, !word[2].long { continue }
                }
                out.append(QiraatMadd(kind: .badal, words: at...at))
            }
            for index in word.indices.dropFirst().dropLast() {
                let soft = word[index]
                guard soft.letter == waw || soft.letter == ya, soft.vowel == .resting, !soft.hamzah,
                      word[index - 1].vowel == .a, word[index + 1].hamzah else { continue }
                // مَوۡئِلٗا and ٱلۡمَوۡءُۥدَةُ, which every road from him leaves unstretched.
                if word[index - 1].letter == "\u{0645}" { continue }
                out.append(QiraatMadd(kind: .lin, words: at...at))
            }
        }
        for (theirs, his) in pairs where reference.indices.contains(theirs) && heard.indices.contains(his) && !held.contains(his) {
            let found = badal(reference, theirs)
            // Only where he dropped or softened it. Where his word keeps its hamzah it speaks for itself: in
            // 30:50 he reads أَثَرِ, with nothing long, where Hafs reads ءَاثَٰرِ.
            guard found.found, found.opens, !heard[his].prefix(3).contains(where: \.hamzah) else { continue }
            out.append(QiraatMadd(kind: .badal, words: his...his))
        }
        return unique(out).sorted { $0.words.lowerBound < $1.words.lowerBound }
    }
}
