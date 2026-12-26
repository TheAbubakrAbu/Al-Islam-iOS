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

/// One long vowel of a text, as a painter needs it.
struct QiraatMaddLetter: Hashable {
    enum Kind: Hashable {
        /// Two counts, written as a letter: قَالَ.
        case natural
        /// Two counts, written small: the dagger alif, the small waw and ya.
        case tiny
        case muttasil, munfasil, lazim
    }
    /// Which of the text's words it is in.
    let word: Int
    /// Its letters in that word, in UTF-16 units.
    let range: Range<Int>
    let kind: Kind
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
        /// The dot that marks a hamzah eased, the vowel a joining alif begins with, or the ishmam of ق۬يلَ.
        var eased = false
        /// Written small above the line rather than as a letter.
        var small = false
        var long = false
        /// Where it is written in its word, in UTF-16 units: the letter and the marks on it.
        var from = 0, to = 0
        /// The small alif over a ya or a waw that is read as an alif, when that is what makes it one.
        var dagger: Int?
        /// Its vowel is the tilted one (imalah or taqlil), written as a dot or a ring under the letter.
        var tilted = false
    }

    private static let alif: Unicode.Scalar = "\u{0627}", waw: Unicode.Scalar = "\u{0648}"
    private static let ya: Unicode.Scalar = "\u{064A}", maqsurah: Unicode.Scalar = "\u{0649}"
    private static let tatweel: Unicode.Scalar = "\u{0640}"

    private static func sounds(_ word: String) -> [Sound] {
        var out: [Sound] = []
        var offset = 0
        for scalar in word.unicodeScalars {
            let at = offset
            offset += scalar.utf16.count
            switch scalar.value {
            case 0x0621, 0x0623...0x0626:
                out.append(Sound(letter: scalar, hamzah: true, from: at, to: offset))
            case 0x0622:
                out.append(Sound(letter: "\u{0621}", vowel: .a, hamzah: true, from: at, to: offset))
                out.append(Sound(letter: alif, from: at, to: offset))
            case 0x0627, 0x0628...0x064A, 0x0671, 0x066E, 0x06CC:
                out.append(Sound(letter: scalar, from: at, to: offset))
            case 0x0670:
                // Over a ya or a waw that carries no vowel the dagger says that letter is read as an alif.
                if let last = out.last, last.vowel == .none, !last.hamzah, !last.small, last.letter == maqsurah || last.letter == waw || last.letter == ya,
                   out.count > 1 {
                    out[out.count - 1].letter = maqsurah
                    out[out.count - 1].dagger = at
                    out[out.count - 1].to = offset
                } else {
                    out.append(Sound(letter: alif, small: true, from: at, to: offset))
                }
            case 0x06E5: out.append(Sound(letter: waw, small: true, from: at, to: offset))
            case 0x06E6, 0x06E7: out.append(Sound(letter: ya, small: true, from: at, to: offset))
            default:
                guard !out.isEmpty else { continue }
                let last = out.count - 1
                // A pause sign rides on the last letter and is no part of it.
                if !(0x06D6...0x06DB).contains(scalar.value), scalar.value != 0x06DE, scalar.value != 0x06E9 { out[last].to = offset }
                switch scalar.value {
                case 0x064E: out[last].vowel = .a
                case 0x0650: out[last].vowel = .i
                case 0x064F: out[last].vowel = .u
                case 0x064B, 0x064C, 0x064D, 0x0656, 0x0657, 0x065E, 0x08F0, 0x08F1, 0x08F2: out[last].vowel = .tanwin
                case 0x06E1: out[last].vowel = .resting
                case 0x0651: out[last].doubled = true
                case 0x0652, 0x06E0: out[last].silent = true
                case 0x06DF:
                    // The dot at mid-height of the Madani and Basri pages. After a hamzah, the alif set
                    // between two hamzahs, or a long alif under the madd sign, it is a hamzah eased or
                    // dropped, a letter of its own: أَ۟نَّكَ, أَٰ۟نَّكُمۡ, إِسۡرَآ۟يلَ, هَٰؤُلَآ۟. On a joining alif
                    // that already has the vowel it is joined by, it is the dammah that alif begins with:
                    // اُ۟عۡبُدُواْ. Alone on an alif, the hamzah is gone to the letter before: ا۟وْلَٰٓئِكَ.
                    let seat = out[last]
                    if (seat.hamzah && seat.vowel != .none) || seat.small || (seat.letter == alif && seat.maddah) {
                        out[last].to = at
                        out.append(Sound(letter: "\u{0621}", hamzah: true, eased: true, from: at, to: offset))
                    } else if seat.letter == alif, seat.vowel != .none {
                        out[last].eased = true
                    } else {
                        out[last].silent = true
                    }
                case 0x0653:
                    // Hafs's ٱلۡأٓخِرَةِ: the sign over the hamzah is its long alif.
                    if out[last].letter.value == 0x0623, out[last].vowel == .none {
                        out[last].vowel = .a
                        out.append(Sound(letter: alif, from: out[last].from, to: offset))
                    } else {
                        out[last].maddah = true
                    }
                case 0x0654, 0x0655:
                    // A hamzah written on a letter that is already finished is a letter of its own: شَيۡٔٗا.
                    let seat = out[last]
                    let seated = scalar.value == 0x0655 && seat.vowel == .i && (seat.letter == ya || seat.letter == maqsurah)
                    if seat.letter != tatweel, !seated, seat.vowel != .none || seat.maddah || seat.silent {
                        out[last].to = at
                        out.append(Sound(letter: "\u{0621}", hamzah: true, from: at, to: offset))
                    } else {
                        out[last].hamzah = true
                    }
                // The small meem that turns a tanween: the letter keeps the one vowel that is written.
                case 0x06E2, 0x06ED:
                    // The Madani pages type it after the alif the tanween sits on: سَمِيعاَۢ for سَمِيعَۢا.
                    if out[last].letter == alif, out[last].vowel == .a, !out[last].small, last > 0, out[last - 1].vowel == .none,
                       !out[last - 1].hamzah || out[last - 1].letter.value != 0x0627 {
                        out[last - 1].vowel = .tanwin
                        out[last].vowel = .none
                    } else if out[last].vowel != .none {
                        out[last].vowel = .tanwin
                    }
                case 0x06EC: out[last].eased = true
                // The tilted vowel, slight or full, stands where the fathah would.
                case 0x06EA, 0x065C:
                    if out[last].vowel == .none {
                        out[last].vowel = .a
                        out[last].tilted = true
                    }
                default: break
                }
            }
        }
        silence(&out)
        // A small alif straight before a resting hamzah only seats it: فَٱدَّٰرَٰءۡتُمۡ is read raʾ, for no long
        // vowel stands before a resting hamzah inside a word.
        for index in out.indices.dropLast() where out[index].small && out[index].letter == alif && !out[index].maddah {
            let next = out[index + 1]
            if next.hamzah, next.vowel == .resting, next.letter.value == 0x0621 { out[index].silent = true }
        }
        // A ya under the dot or the ring, with no long vowel after it to tilt, is a hamzah eased and
        // written on its seat: أَى۪مَّةَ, وَكَآى۪ن, ٱلَّٰٓيٜ.
        for index in out.indices where out[index].tilted && (out[index].letter == ya || out[index].letter == maqsurah) {
            let next = index + 1 < out.count ? out[index + 1] : nil
            let carries = next.map { $0.vowel == .none && !$0.hamzah && ($0.letter == alif || $0.letter == maqsurah || $0.letter == ya) } ?? false
            if !carries {
                out[index].hamzah = true
                out[index].eased = true
                out[index].vowel = .i
            }
        }
        for index in out.indices.dropFirst() {
            let sound = out[index]
            guard sound.vowel == .none, !sound.doubled, !sound.hamzah, !sound.silent, !sound.eased else { continue }
            let prior = out[..<index].last { !$0.silent }
            let before = prior?.vowel
            // The dot over a letter that carries no vowel is the ishmam of ق۬يلَ and س۬يٓءَ: its kasrah begins
            // with the lips rounded, and the ya after it is as long as after any kasrah.
            let rounded = prior.map { $0.eased && $0.vowel == .none && !$0.hamzah && $0.letter != alif } ?? false
            switch sound.letter {
            case alif where !sound.small:
                // The reader's texts come without the mark on a silent alif, so its place says it is one:
                // after a vowel not its own (قَالُوا, جِايٓءَ), or before a resting letter (تَايۡـَٔسُوا), where
                // a long vowel would carry the madd sign.
                let next = index + 1 < out.count ? out[index + 1] : nil
                // Without the madd sign no long alif stands before a letter that rests or is doubled in
                // its own word, and a letter left bare before another is resting (فَانفَجَرَتۡ, اَ۬لَانفُسُ).
                var blocked = false
                if let next, !sound.maddah, !next.hamzah, !next.small {
                    let plain = next.vowel == .none && index + 2 < out.count && !next.silent
                        && next.letter != alif && next.letter != waw && next.letter != ya && next.letter != maqsurah
                    blocked = next.doubled || next.vowel == .resting || plain
                }
                if before == .a, !blocked, !joinsArticle(out, index), !isBareSeat(out, index) {
                    out[index].long = true
                } else {
                    out[index].silent = true
                }
            case alif: out[index].long = true
            case maqsurah: out[index].long = before == .a || before == .i
            case waw: out[index].long = before == .u || sound.small
            case ya, "\u{06CC}": out[index].long = before == .i || rounded || sound.small
            default: break
            }
        }
        return out.filter { !$0.silent }
    }

    /// The joining alif of an article whose lam took a hamzah's vowel, as Warsh reads: وَالَارۡضِ,
    /// بِالَاخِرَةِ, فَالَٰنَ. Only the one-letter words stand before it; وَالِدٖ and فَالِقُ have a long alif.
    private static func joinsArticle(_ word: [Sound], _ index: Int) -> Bool {
        guard index + 2 < word.count, index <= 3, !word[index].maddah else { return false }
        let lam = word[index + 1], after = word[index + 2]
        guard lam.letter.value == 0x0644, !lam.doubled, lam.vowel == .a || lam.vowel == .i || lam.vowel == .u,
              after.letter == alif, after.vowel == .none, !after.hamzah else { return false }
        return word[..<index].allSatisfy {
            [0x0648, 0x0641, 0x0628, 0x0643, 0x0644, 0x062A, 0x0623].contains($0.letter.value) && !$0.doubled
                && ($0.vowel == .a || $0.vowel == .i || $0.vowel == .u)
        }
    }

    /// The words that open with a hamzah and its long alif and are read with the article: ٱلۡأٓخِرَةِ,
    /// ٱلۡأٓيَٰتِ. As bare letters from that alif on; every one in the Quran, and no word that opens with
    /// a short hamzah (ٱلۡأَذَىٰ, ٱلۡأَلِيمَ) is spelled like any of them (`QiraahReadingRulesTests`).
    static let longAfterArticle: Set<String> = [
        "اخرة", "ايت", "اخر", "اخرين", "اصال", "ازفة", "اثمين", "افلين", "امرون", "اكلين", "امنين", "الهة", "افاق", "ان", "اية",
    ]

    /// Where Warsh passes a hamzah's fathah to the lam of the article, its alif is left on the page,
    /// and it looks the same whether the hamzah had a long vowel (اَ۬لَاخِرَةِ, al-akhirah) or not
    /// (اَ۬لَاذ۪ىٰ, al-adha). True for the second: a seat with nothing to say.
    private static func isBareSeat(_ word: [Sound], _ index: Int) -> Bool {
        guard index >= 2, index + 1 < word.count, !word[index].maddah else { return false }
        let lam = word[index - 1], article = word[index - 2]
        guard lam.letter.value == 0x0644, lam.vowel == .a, !lam.doubled else { return false }
        let joining = (article.letter == alif || article.letter.value == 0x0671) && !article.long && !article.hamzah
        guard article.letter.value == 0x0644 || joining else { return false }
        let letters = word[index...].filter { !$0.small && $0.letter != tatweel }.map(\.letter)
        return !longAfterArticle.contains(String(String.UnicodeScalarView(letters)))
    }

    // MARK: - The rule

    /// The words whose waw or ya is written and never said, told by their spelling: the reader's texts of
    /// the other riwayat come without the small circle that says so in Hafs's.
    private static func silence(_ word: inout [Sound]) {
        let letters = word.map(\.letter.value)
        let lam: UInt32 = 0x0644, waw: UInt32 = 0x0648, ya: UInt32 = 0x064A
        for index in word.indices.dropFirst() where word[index].vowel == .none && !word[index].hamzah && !word[index].small {
            let after = Array(letters[(index + 1)...])
            // The hamzah on its own seat: مَسۡـُٔولٗا has a long waw after a hamzah on the line.
            let hamzah = (word[index - 1].hamzah && letters[index - 1] != 0x0640) || [0x0627].contains(letters[index - 1])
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
        // وَنَبۡلُوَاْ: the alif after a waw that ends its verb with a fathah. The waw is the verb's own
        // long vowel opened, so a dammah stands before it; ذَوَا and دَعَوَا are two, and their alif is read.
        if word.count > 2, let last = word.last, last.letter == alif, !last.small, !last.maddah, !last.hamzah, last.vowel == .none,
           word[word.count - 2].letter.value == waw, word[word.count - 2].vowel == .a, !word[word.count - 2].doubled,
           word[word.count - 3].vowel == .u {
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
        return index == 1 || (index == 2 && (word[0].letter == waw || word[0].letter == "\u{0641}" || word[0].hamzah))
    }

    /// Whether the letter at `index` carries no vowel of its own. The prints leave a resting letter bare
    /// when the one after it hides or swallows it: the lam of ءَآلذَّكَرَيۡنِ, the nun of ءَآنذَرۡتَهُمۡ.
    private static func rests(_ word: [Sound], _ index: Int) -> Bool {
        let letter = word[index]
        if letter.vowel == .resting { return !letter.long }
        return letter.vowel == .none && !letter.long && !letter.hamzah && !letter.eased && index + 1 < word.count
    }

    /// Where one long vowel of a text stands: which madd its place makes it, if any, whether the page
    /// writes the madd sign over it, and the last word its cause reaches.
    private struct Found {
        let word: Int
        let sound: Sound
        /// The joined, the separated or the necessary madd; nil for a vowel nothing stretches.
        let kind: QiraatMaddKind?
        /// The word that holds its cause, when that is a later one: بِمَآ أُنزِلَ.
        let reach: Int
        /// It is not said at all when the reader goes on: the ya of فِي ٱلۡأَرۡضِ.
        var dropped = false
    }

    /// Every long vowel of `words`, placed. `unplaced` takes the words whose madd sign no rule accounts
    /// for. Every print writes the madd sign over the joined and the necessary madd; the separated one
    /// only where its reader lengthens it, so that one is known by its place.
    private static func found(in words: [String], following: [Sound] = [], unplaced: inout [Int]) -> [Found] {
        let heard = words.map(sounds)
        var out: [Found] = []
        for (at, word) in heard.enumerated() where !word.isEmpty {
            if isOpening(words[at]) {
                for sound in word where sound.maddah { out.append(Found(word: at, sound: sound, kind: .lazim, reach: at)) }
                continue
            }
            let after = heard.indices.first(where: { $0 > at && !heard[$0].isEmpty })
            let ahead = after.map { heard[$0] } ?? following
            let reach = after ?? at
            for index in word.indices {
                let sound = word[index]
                guard sound.long else {
                    // A madd sign on a letter that is no long vowel: nothing here knows it.
                    if sound.maddah, !sound.hamzah { unplaced.append(at) }
                    continue
                }
                if index + 1 < word.count {
                    let next = word[index + 1]
                    if next.hamzah || isEasedOnAlif(next) {
                        if isParticle(word, index) {
                            out.append(Found(word: at, sound: sound, kind: .munfasil, reach: at))
                        } else {
                            out.append(Found(word: at, sound: sound, kind: sound.maddah ? .muttasil : nil, reach: at))
                        }
                    } else if !sound.maddah {
                        out.append(Found(word: at, sound: sound, kind: nil, reach: at))
                    } else if next.letter == ya, next.vowel == .none, isIsrail(word, easing: true) {
                        // Abu Jafar eases the hamzah of إِسۡرَآءِيلَ; a print that writes only the ya after it.
                        out.append(Found(word: at, sound: sound, kind: .muttasil, reach: at))
                    } else if next.doubled || rests(word, index + 1) || isAlAn(word) {
                        out.append(Found(word: at, sound: sound, kind: .lazim, reach: at))
                    } else if index + 2 == word.count, next.vowel == .none, !next.long, ahead.first?.doubled == true {
                        // The last letter merges into the next word: وَٱلصَّٰٓفَّٰٓت صَّفّٗا.
                        out.append(Found(word: at, sound: sound, kind: .lazim, reach: reach))
                    } else {
                        unplaced.append(at)
                        out.append(Found(word: at, sound: sound, kind: nil, reach: at))
                    }
                } else if let first = ahead.first {
                    if isAna(word), !sound.maddah, !(first.hamzah && (first.vowel == .a || first.vowel == .u)) {
                        // The alif of أَنَا is dropped when read on. Nafi and Abu Jafar keep it before a
                        // hamzah with a fathah or a dammah, and their pages leave it bare there, as the
                        // pages of the readers who drop it never do: those put the upright zero on it.
                        out.append(Found(word: at, sound: sound, kind: nil, reach: at, dropped: true))
                    } else if first.hamzah {
                        out.append(Found(word: at, sound: sound, kind: .munfasil, reach: reach))
                    } else if sound.maddah, first.doubled || first.vowel == .resting {
                        // Al-Bazzi's doubled ta, وَلَا تَّيَمَّمُواْ, and Abu Jafar's ٱثۡنَآ عۡشَرَ.
                        out.append(Found(word: at, sound: sound, kind: .lazim, reach: reach))
                    } else {
                        if sound.maddah { unplaced.append(at) }
                        out.append(Found(word: at, sound: sound, kind: nil, reach: at, dropped: joins(ahead)))
                    }
                } else {
                    // The last word of what was given: stopped on, its vowel is two counts whatever sign
                    // looks to the word after.
                    out.append(Found(word: at, sound: sound, kind: nil, reach: at))
                }
            }
        }
        return out
    }

    /// The joined, the separated and the necessary madds of a text, by the words they stand in.
    static func madds(in words: [String]) -> [QiraatMadd] {
        var unplaced: [Int] = []
        return unique(found(in: words, unplaced: &unplaced).compactMap { place in
            // The last word alone cannot say its vowel is a separated madd.
            guard let kind = place.kind, !(kind == .munfasil && place.reach == place.word && !isParticleMadd(place, words)) else { return nil }
            return QiraatMadd(kind: kind, words: place.word...place.reach)
        })
    }

    /// A separated madd inside one written word is the particle's (يَٰٓأَيُّهَا); at a word's end it needs
    /// the word after it.
    private static func isParticleMadd(_ place: Found, _ words: [String]) -> Bool {
        let word = sounds(words[place.word])
        guard let index = word.firstIndex(where: { $0.from == place.sound.from && $0.small == place.sound.small }) else { return false }
        return index + 1 < word.count
    }

    // MARK: - Letter by letter

    /// Every long vowel of a text, each with the madd it is and the letters it is written in: what a
    /// painter needs. One rule with `madds(in:)`, read more closely: a long vowel is a separated madd
    /// only where the page writes the madd sign over it, so the separated madd of a reader who keeps it
    /// at two counts is, as his page has it, a two-count madd.
    ///
    /// `next` is the word read on into after the last one, when there is one. `unplaced` lists the words
    /// whose madd sign no rule here accounts for: a check on the text, and on these rules.
    static func letters(in words: [String], next: String? = nil) -> (letters: [QiraatMaddLetter], unplaced: [Int]) {
        var unplaced: [Int] = []
        let places = found(in: words, following: next.map(sounds) ?? [], unplaced: &unplaced)
        let letters = places.compactMap { place -> QiraatMaddLetter? in
            let sound = place.sound
            guard !place.dropped else { return nil }
            let kind: QiraatMaddLetter.Kind
            switch place.kind {
            case .muttasil: kind = .muttasil
            case .lazim: kind = .lazim
            case .munfasil where sound.maddah: kind = .munfasil
            default: kind = sound.small || sound.dagger != nil ? .tiny : .natural
            }
            return QiraatMaddLetter(word: place.word, range: (sound.dagger ?? sound.from)..<sound.to, kind: kind)
        }
        return (letters, unplaced)
    }

    /// أَنَا, وَأَنَا, فَأَنَا: the pronoun, whose alif is written and read only when stopped on.
    private static func isAna(_ word: [Sound]) -> Bool {
        var letters = word[...]
        if letters.count == 4, let lead = letters.first, lead.letter == waw || lead.letter == "\u{0641}", lead.vowel == .a { letters = letters.dropFirst() }
        guard letters.count == 3 else { return false }
        let hamzah = letters[letters.startIndex], noon = letters[letters.startIndex + 1], last = letters[letters.startIndex + 2]
        return hamzah.letter.value == 0x0623 && hamzah.vowel == .a && noon.letter.value == 0x0646 && noon.vowel == .a && !noon.doubled
            && last.letter == alif && !last.small
    }

    /// The second of two hamzahs eased and written as an alif under the dot: ءَا۬نذَرۡتَهُمۡ, هَٰٓا۬نتُمۡ.
    private static func isEasedOnAlif(_ sound: Sound) -> Bool {
        sound.eased && sound.letter == alif && sound.vowel == .none && !sound.small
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
        guard first.letter == alif, !first.long, word.count > 1 else { return false }
        if word[1].doubled || word[1].vowel == .resting || word[1].vowel == .none { return true }
        // Warsh's article whose lam took a hamzah's vowel (فِي اِ۬لَارۡضِ, وَأَلۡقَى اَ۬لَالۡوَاحَ): that vowel is not
        // the lam's own, so the long vowel before the word drops as it does before any article.
        return first.eased && first.vowel != .none && word[1].letter.value == 0x0644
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
