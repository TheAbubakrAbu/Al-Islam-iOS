import Foundation

// The pattern (wazn, الميزان الصرفي) of one word of the Quran: the word with its root letters written
// as ف ع ل (a fourth as a second ل) and every added letter kept as it is, so آخِرَة (root ء خ ر) is on
// فَاعِلَة. Asked for by Abu on 2026-12-13 ("Can we do that please for wazn").
//
// INPUT: the word's stem and suffixes as the corpus cuts them (WordGrammar), without its prefixes (the
// conjunction, the preposition, the article: separate words, never weighed), its root, and the stem's
// part of speech and features (the verb form, PERF/IMPF/IMPV, ACT/PASS, PCPL, VN, mood).
//
// THE CLASSICAL RULES IT FOLLOWS
//   * A root letter that changed into another letter keeps its place (قَالَ from ق و ل is فَعَلَ,
//     مِيزَان from و ز ن is مِفۡعَال, ٱصۡطَبِرۡ is ٱفۡتَعِلۡ, سَمَآء from س م و is فَعَال).
//   * A root letter that dropped out drops from the pattern too (قُلۡ is فُلۡ, يَعِدُ is يَعِلُ,
//     ٱسۡم is ٱفۡع).
//   * A root letter's vowel that moved onto the letter before it moves back (يَقُولُ is يَفۡعُلُ,
//     مُقِيم is مُفۡعِل, مَقَام is مَفۡعَل, يَمُدُّ is يَفۡعُلُ).
//   * Two identical root letters written once with a shaddah are weighed as two (رَبّ is فَعۡل).
//
// IT GIVES NIL whenever the pattern is not certain: a Form I past verb whose middle vowel the text no
// longer shows (مَدَّ; a hollow verb outside the lists below), the passive of a hollow verb (قِيلَ),
// Forms V and VI with their ت merged (يَذَّكَّرُ, ٱدَّارَكُواْ), two root letters gone at once (قِ, يَرَوۡنَ),
// words the grammarians weigh differently (مَدِين, النَّاس, ءَايَة), the name of Allah, and any word whose
// letters do not line up with its root under these rules. Checked against every rooted word of the
// Quran, reviewed kind by kind (2026-12-13): close to nine in ten get a pattern.

struct WordPattern: Equatable {
    /// One letter as shown, and which root letter it is (0-3) or nil for an added letter.
    struct Letter: Equatable {
        let text: String
        let root: Int?
    }

    /// Why a root letter does not look like itself in the word.
    enum Note: Equatable {
        /// The root letter is written as another letter here (و as ا in قَالَ, ء as ي in إِيمَان).
        case changed(radical: String, written: String)
        /// The root letter dropped out of this word (the و of قُلۡ).
        case dropped(radical: String, patternLetter: String)
        /// The root's two identical letters are written once with a shaddah (رَبّ).
        case merged(radical: String)
        /// Form VIII's added ت is written ط or د next to the first root letter (ٱصۡطَبَرَ).
        case infix(written: String)
        /// The first root letter merged with Form VIII's ت into one ت with a shaddah (ٱتَّخَذَ, ٱتَّبَعَ).
        case firstIntoTa(radical: String)
        /// A root و or ي merged with an added ي or و into one letter with a shaddah (سَيِّد, وَلِيّ).
        case mergedWithAdded(radical: String, written: String)
    }

    /// The word without its prefixes, letter by letter.
    let word: [Letter]
    /// The pattern, letter by letter: the root letters are ف ع ل (ل).
    let pattern: [Letter]
    let notes: [Note]

    var wordText: String { word.map(\.text).joined() }
    var patternText: String { pattern.map(\.text).joined() }

    static let rootLetters = ["\u{0641}", "\u{0639}", "\u{0644}", "\u{0644}"]  // ف ع ل ل

    // MARK: Entry

    /// The pattern of a word, or nil when it cannot be given with certainty.
    /// - Parameters:
    ///   - stem: the stem's letters (the corpus's stem segment), with its marks.
    ///   - suffix: the suffixes after it run together (pronouns), weighed as added letters.
    ///   - root: the root letters with spaces, a hamza as ء ("ء خ ر").
    ///   - tag: the stem's corpus part of speech (N, ADJ, V, PN, ...).
    ///   - features: the stem's corpus features ("PERF", "(IV)", "PCPL", "PASS", ...).
    ///   - lemma: the dictionary form, for the few words a rule names.
    static func derive(stem: String, suffix: String, root: String, tag: String, features: [String],
                       lemma: String) -> WordPattern? {
        let radicals = root.split(separator: " ").map(String.init)
        guard (3...4).contains(radicals.count), radicals.allSatisfy({ $0.count == 1 }) else { return nil }
        // Nouns, adjectives, verbs and the time and place adverbs (قَبۡلَ, بَيۡنَ, عِندَ); never the
        // built words (كَيۡفَ, أَنَّىٰ), which no pattern weighs.
        guard ["N", "ADJ", "V", "PN", "IMPN", "T", "LOC"].contains(tag) else { return nil }
        let bareLemma = String(String.UnicodeScalarView(lemma.unicodeScalars.filter { isBase($0) }))
        guard !excludedLemmas.contains(bareLemma) else { return nil }
        // وَلِـِّۧيَ (7:196): the small yaa on a tatweel spells two yaa at once; not weighed.
        if stem.unicodeScalars.contains("\u{06E7}") { return nil }
        // يَوۡمَئِذٖ, حِينَئِذٖ: a noun joined to إِذۡ, two words written as one.
        let bareStem = String(String.UnicodeScalarView(stem.unicodeScalars.filter { isBase($0) }))
        if bareStem.hasSuffix("\u{0626}\u{0630}"), radicals.last != "\u{0630}" { return nil }

        var units = parse(stem, inStem: true)
        let stemCount = units.count
        guard stemCount >= 2 else { return nil }
        units += parse(suffix, inStem: false)
        // A shaddah on the stem's first letter comes from outside the word (the article's laam, or a
        // noon or tanween merged into it), never from its pattern.
        units[0].marks.removeAll { $0 == shadda }
        // A stem that opens on a sukun leans on a prefix for its vowel (أَصۡطَفَى): not weighed alone.
        if units[0].marks.contains(sukun) { return nil }

        let info = Info(tag: tag, features: features, lemma: bareLemma, root: radicals)
        if info.form == "(XI)" || info.form == "(XII)" { return nil }

        var best: Candidate?
        for candidate in alignments(units: units, stemCount: stemCount, info: info) {
            guard structureOK(candidate, units: units, stemCount: stemCount, info: info) else { continue }
            if best == nil || candidate.score.lexicographicallyPrecedes(best!.score) { best = candidate }
        }
        guard let chosen = best else { return nil }
        // A dagger alif in the stem can be the long vowel a root letter became (أَصَٰبَ, أَحۡيَٰكُمۡ,
        // أَسۡمَٰٓئِهِۦ): the alignment only sees written letters, so when it had to drop one to fit, the
        // dropped letter may be the one the dagger stands for. Declined.
        if chosen.matches.contains(where: { $0.unit < 0 }),
           units[..<stemCount].contains(where: { $0.marks.contains(dagger) }) { return nil }
        return build(chosen, units: units, info: info)
    }

    /// Lemmas never weighed, by their bare letters as the corpus spells the dictionary form.
    /// اللَّه: whether the name is derived at all is a difference among the scholars. النَّاس: they differ
    /// on its root (أُنَاس, so ء ن س, or ن و س), so on its pattern, and on ءَايَة's (أَيَيَة, أَوَيَة or
    /// ءَايِيَة). أَيّ and يَٰٓأَيُّهَا: words of asking and calling, built on no pattern. أَب and أَخ: in
    /// أَبُوهُ, أَخَاهُ, أَبِيهِ the long vowel is the case ending of the five nouns and the root's و has
    /// gone, which the text cannot tell from a root letter.
    static let excludedLemmas: Set<String> = ["ٱلله", "ناس", "ءاية", "أي", "أيها", "أيتها", "أب", "أخ"]

    // MARK: Units

    struct Unit {
        /// The letter as the analysis reads it: a hamza in any seat is ء or its seat (أ إ ؤ ئ).
        var base: Character
        var marks: [Unicode.Scalar]
        /// The letter exactly as the mushaf writes it, for display.
        var display: String
        let inStem: Bool
    }

    static let fatha: Unicode.Scalar = "\u{064E}"
    static let damma: Unicode.Scalar = "\u{064F}"
    static let kasra: Unicode.Scalar = "\u{0650}"
    static let shadda: Unicode.Scalar = "\u{0651}"
    static let sukun: Unicode.Scalar = "\u{06E1}"
    static let dagger: Unicode.Scalar = "\u{0670}"
    /// The text's tanween: the plain three and the open forms the KFGQPC text uses (ٗ ٞ ٖ).
    static let tanween: Set<Unicode.Scalar> = ["\u{064B}", "\u{064C}", "\u{064D}", "\u{0657}", "\u{065E}", "\u{0656}"]
    /// Marks on a letter that is not read: the round sukun (U+0652) and the zeros.
    static let silentMarks: Set<Unicode.Scalar> = ["\u{0652}", "\u{06DF}", "\u{06E0}"]
    static let hamzaSeats: Set<Character> = ["\u{0621}", "\u{0623}", "\u{0625}", "\u{0624}", "\u{0626}"]
    static let hamza = "\u{0621}"
    static let waw = "\u{0648}"
    static let yaa = "\u{064A}"
    static let weak: Set<String> = [waw, yaa]

    /// Tilawa's base letter (WordGrammarStore.isBaseLetter): a consonant or long vowel.
    static func isBase(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x0621...0x063A, 0x0641...0x064A, 0x0671, 0x066E, 0x066F, 0x06CC: return true
        default: return false
        }
    }

    /// Pause and sajdah signs: not part of any word.
    static func isPauseSign(_ scalar: Unicode.Scalar) -> Bool {
        (0x06D6...0x06DE).contains(scalar.value) || scalar.value == 0x06E9
    }

    static func parse(_ text: String, inStem: Bool) -> [Unit] {
        var units: [Unit] = []
        // A tatweel and the marks after it, waiting to see whether a hamza sits on it (ـَٔ).
        var pendingTatweel: [Unicode.Scalar]?
        for scalar in text.unicodeScalars {
            if isPauseSign(scalar) || CharacterSet.whitespacesAndNewlines.contains(scalar) { continue }
            if scalar.value == 0x0640 {
                pendingTatweel = [scalar]
                continue
            }
            if isBase(scalar) {
                if let held = pendingTatweel, let last = units.indices.last {
                    units[last].display.unicodeScalars.append(contentsOf: held)
                    units[last].marks.append(contentsOf: held.dropFirst())
                }
                pendingTatweel = nil
                if scalar.value == 0x0622 {
                    // آ: a hamza with a fatha, then a long alif.
                    units.append(Unit(base: "\u{0621}", marks: [fatha], display: "\u{0621}\u{064E}", inStem: inStem))
                    units.append(Unit(base: "\u{0627}", marks: [], display: "\u{0627}", inStem: inStem))
                } else {
                    units.append(Unit(base: Character(scalar), marks: [], display: String(Character(scalar)), inStem: inStem))
                }
                continue
            }
            // A mark.
            if var held = pendingTatweel {
                if scalar.value == 0x0654 || scalar.value == 0x0655 {
                    // ـٔ: a hamza on a tatweel seat, a letter of its own, with the marks held for it.
                    held.append(scalar)
                    units.append(Unit(base: "\u{0621}", marks: held.filter { $0.value != 0x0640 && $0.value != 0x0654 && $0.value != 0x0655 },
                                      display: String(String.UnicodeScalarView(held)), inStem: inStem))
                    pendingTatweel = nil
                    continue
                }
                held.append(scalar)
                pendingTatweel = held
                continue
            }
            guard let last = units.indices.last else { continue }
            if scalar.value == 0x06E5 || scalar.value == 0x06E6, units[last].base != "\u{0647}" {
                // A small و or ي after any letter but the pronoun's ه is a long vowel the mushaf
                // writes small (مَوۡءُۥدَة, يُحۡيِۦ, إِۦلَٰفِهِمۡ): a letter of its own.
                units.append(Unit(base: scalar.value == 0x06E5 ? "\u{0648}" : "\u{064A}", marks: [],
                                  display: String(Character(scalar)), inStem: inStem))
                continue
            }
            units[last].display.unicodeScalars.append(scalar)
            if scalar.value == 0x0654 || scalar.value == 0x0655 {
                // A hamza above or below a seat letter (يِٕ, the KFGQPC spelling of ئ).
                switch units[last].base {
                case "\u{0627}": units[last].base = scalar.value == 0x0655 ? "\u{0625}" : "\u{0623}"
                case "\u{0648}": units[last].base = "\u{0624}"
                default: units[last].base = "\u{0626}"
                }
                continue
            }
            units[last].marks.append(scalar)
        }
        if let held = pendingTatweel, let last = units.indices.last {
            // A tatweel that seated no hamza: its marks ride on the letter before (ـٰ).
            units[last].display.unicodeScalars.append(contentsOf: held)
            units[last].marks.append(contentsOf: held.dropFirst())
        }
        // A hamza seat with a madda (أٓ) is a hamza with a fatha, then a long alif.
        var expanded: [Unit] = []
        for unit in units {
            if unit.base == "\u{0623}", unit.marks.contains("\u{0653}") {
                var hamzaUnit = unit
                hamzaUnit.base = "\u{0621}"
                hamzaUnit.marks = unit.marks.filter { $0.value != 0x0653 }
                if !hamzaUnit.marks.contains(fatha) { hamzaUnit.marks.insert(fatha, at: 0) }
                hamzaUnit.display = "\u{0621}" + String(String.UnicodeScalarView(hamzaUnit.marks))
                expanded.append(hamzaUnit)
                expanded.append(Unit(base: "\u{0627}", marks: [], display: "\u{0627}", inStem: unit.inStem))
            } else {
                expanded.append(unit)
            }
        }
        return expanded
    }

    // MARK: Reading a unit

    static func vowel(_ unit: Unit) -> Unicode.Scalar? {
        unit.marks.first { $0 == fatha || $0 == damma || $0 == kasra }
    }

    static func hasTanween(_ unit: Unit) -> Bool { unit.marks.contains { tanween.contains($0) } }
    static func hasShadda(_ unit: Unit) -> Bool { unit.marks.contains(shadda) }
    static func isSilent(_ unit: Unit) -> Bool { unit.marks.contains { silentMarks.contains($0) } }

    /// Carries a vowel, a tanween, a sukun or a shaddah: read as a consonant.
    static func isConsonantal(_ unit: Unit) -> Bool {
        vowel(unit) != nil || hasTanween(unit) || hasShadda(unit) || unit.marks.contains(sukun)
    }

    /// An unmarked و or ي after its own short vowel (ُو, ِي, ِى): a long vowel.
    static func isMadd(_ units: [Unit], _ index: Int) -> Bool {
        let unit = units[index]
        guard index > 0, !isConsonantal(unit), !isSilent(unit), !unit.marks.contains(dagger) else { return false }
        let before = vowel(units[index - 1])
        switch unit.base {
        case "\u{0648}": return before == damma
        case "\u{064A}", "\u{0649}": return before == kasra
        default: return false
        }
    }

    /// A long alif written for a root letter: ا or ى after a fatha, or the Uthmani و/ي carrying a
    /// dagger alif (صَلَوٰة, حَيَوٰة).
    static func isAlifSeat(_ units: [Unit], _ index: Int) -> Bool {
        let unit = units[index]
        guard index > 0, vowel(unit) == nil, !hasShadda(unit), !unit.marks.contains(sukun), !isSilent(unit) else { return false }
        let before = units[index - 1]
        switch unit.base {
        case "\u{0627}": return vowel(before) == fatha
        case "\u{0649}": return vowel(before) == fatha || before.marks.contains("\u{0657}") || before.marks.contains("\u{064B}")
        case "\u{0648}", "\u{064A}": return unit.marks.contains(dagger) && vowel(before) == fatha
        default: return false
        }
    }

    // MARK: Word facts

    struct Info {
        let tag: String
        let features: [String]
        let lemma: String
        let root: [String]
        var form: String? { features.first { ["(I)", "(II)", "(III)", "(IV)", "(V)", "(VI)", "(VII)", "(VIII)", "(IX)", "(X)", "(XI)", "(XII)"].contains($0) } }
        var isVerb: Bool { tag == "V" }
        var isPerfect: Bool { features.contains("PERF") }
        var isImperfect: Bool { features.contains("IMPF") }
        var isImperative: Bool { features.contains("IMPV") }
        var isPassive: Bool { features.contains("PASS") }
        var isParticiple: Bool { features.contains("PCPL") }
        var isVerbalNoun: Bool { features.contains("VN") }
        var isFormOne: Bool { form == nil || form == "(I)" }
        var isJussive: Bool { features.contains("MOOD:JUS") }
        var isSubjunctive: Bool { features.contains("MOOD:SUBJ") }
        /// A noun's case ending, the vowel the text cannot show on a final alif (مَأۡوَىٰهُ: مَفۡعَلُهُ).
        var caseVowel: Unicode.Scalar? {
            features.contains("NOM") ? damma : features.contains("ACC") ? fatha : features.contains("GEN") ? kasra : nil
        }
        /// A dual noun ("MD", "FD", "D"): its alif is the dual's (يَدَاكَ), not a root letter.
        var isDual: Bool { features.contains { $0 == "D" || $0 == "MD" || $0 == "FD" } }
        /// An imperfect verb's first letter is its person prefix (ي ت أ ن), never a root letter.
        var firstPossibleRoot: Int { isVerb && isImperfect ? 1 : 0 }

        /// The vowel a derived form's template gives its middle root letter where the word no longer
        /// shows it (an alif or a merged pair took its place): يَخۡتَارُ is يَفۡتَعِلُ, ٱخۡتَارَ is
        /// ٱفۡتَعَلَ, مُضَآرّ is مُفَاعِل. Nil where the template does not fix it (Form I verbs).
        var hiddenMiddleVowel: Unicode.Scalar? {
            if isParticiple { return isPassive ? WordPattern.fatha : WordPattern.kasra }
            if isVerb {
                if isPassive { return isPerfect ? WordPattern.kasra : WordPattern.fatha }
                if isPerfect { return isFormOne ? nil : WordPattern.fatha }
                if isFormOne { return nil }
                return form == "(V)" || form == "(VI)" ? WordPattern.fatha : WordPattern.kasra
            }
            return nil
        }
    }

    // MARK: Alignment

    enum Kind: Equatable {
        case consonant
        /// A root و/ي/ء written as a long vowel letter.
        case madd
        /// A root و/ي/ء written as a long alif.
        case alif
        /// Two identical root letters written once with a shaddah (this and the next radical).
        case merged
        /// A root و/ي merged with the added ي of فَيۡعِل into يّ (سَيِّد, طَيِّب).
        case faylMerge
        /// A last root و/ي merged with the added ي or و of فَعِيل, فَعُول, مَفۡعُول (وَلِيّ, عَدُوّ, مَرۡجُوّ).
        case faeelMerge
        /// Form VIII: the first root letter (و ي ء ت) merged with the form's ت into تّ.
        case taMerge
        /// A root و/ي written as a hamza after an added alif: قَآئِل (فَاعِل), سَمَآء (فَعَال).
        case hamzaForWeak
        /// The root letter is not in the word at all (قُلۡ, يَعِدُ, ٱدۡعُ).
        case dropped
    }

    struct Match: Equatable {
        let unit: Int  // -1 for a dropped root letter
        let kind: Kind
    }

    struct Candidate {
        /// One per radical (a merged pair shares its unit).
        let matches: [Match]
        /// Fewer dropped letters, then fewer changed ones, then fewer merges, then the earliest letters.
        var score: [Int] {
            let dropped = matches.filter { $0.kind == .dropped }.count
            let odd = matches.filter { $0.kind != .consonant }.count
            let merges = matches.filter { $0.kind == .merged }.count
            // A dropped letter counts as the latest: of two like letters the later one is the one gone
            // (يَسۡتَحۡيُونَ, يُحۡيِ: the last ي).
            return [dropped, odd, merges] + matches.map { $0.unit < 0 ? 1_000 : $0.unit }
        }
    }

    static func alignments(units: [Unit], stemCount: Int, info: Info) -> [Candidate] {
        let radicals = info.root
        var results: [Candidate] = []
        let start = info.firstPossibleRoot
        let last = radicals.count - 1

        /// A last root letter written as a long vowel (يَدۡعُو, يُجَلِّي, هَادِي, دَاعِي) ends a verb's stem,
        /// or is a ي ending a noun's: a long و before a noun's ending is the plural's (صَالُواْ,
        /// مُهۡتَدِينَ: the root letter itself fell away).
        func lastMaddOK(_ index: Int, _ r: Int) -> Bool {
            guard r == last else { return true }
            let letter = units[index].base == "\u{0649}" ? yaa : String(units[index].base)
            return info.isVerb || (index == stemCount - 1 && letter == yaa)
        }

        /// A last root letter written as an alif ends the stem (هَدَىٰ, ٱلۡهُدَىٰ) or comes before the
        /// feminine ة (صَلَوٰة); an alif with more letters after it in the stem is an added one
        /// (ءَابَآء, أَدَآء), and a dual noun's alif is the dual's (يَدَاكَ).
        func lastAlifOK(_ index: Int, _ r: Int) -> Bool {
            guard r == last else { return true }
            if info.isDual && !info.isVerb { return false }
            guard index + 1 < stemCount else { return true }
            return index + 1 == stemCount - 1 && units[index + 1].base == "\u{0629}"
        }

        func kinds(_ index: Int, radical r: Int) -> [Kind] {
            let unit = units[index]
            let radical = radicals[r]
            var out: [Kind] = []
            if radical == hamza {
                if hamzaSeats.contains(unit.base) { out.append(.consonant) }
                if unit.base == "\u{0648}" || unit.base == "\u{064A}" || unit.base == "\u{0649}", isMadd(units, index), r < last {
                    out.append(.madd)  // إِيمَٰن, يُوقِنُ's kin: the hamza as a long vowel
                }
                // ءَامَنَ: the form's hamza, then the root's hamza as a long alif.
                if r == 0, unit.base == "\u{0627}", index > 0, units[index - 1].base == "\u{0621}", isAlifSeat(units, index) {
                    out.append(.alif)
                }
                return out
            }
            if weak.contains(radical) {
                if unit.base == "\u{0648}" || unit.base == "\u{064A}" {
                    // A last root و/ي with a shaddah after its own vowel (عَدُوّ, وَلِيّ, مَرۡجُوّ) is two
                    // letters merged, an added long vowel and the root letter, never a doubled root letter.
                    let mergedLast = r == last && hasShadda(unit) && index > 0
                        && ((unit.base == "\u{064A}" && vowel(units[index - 1]) == kasra)
                            || (unit.base == "\u{0648}" && vowel(units[index - 1]) == damma))
                    if isConsonantal(unit), !(unit.marks.contains(dagger) && vowel(unit) == nil), !mergedLast {
                        if String(unit.base) == radical {
                            out.append(.consonant)
                        } else if r > 0, !hasShadda(unit), info.isVerb || vowel(unit) != nil || hasTanween(unit) {
                            // و written ي (قِيَٰمَة, رَضِيَ, دُنۡيَا): a consonant all the same. Not a
                            // sakin one in a noun: that is the ي of a plural or dual (مُصۡطَفَيۡنَ).
                            out.append(.consonant)
                        }
                    }
                    if isMadd(units, index), lastMaddOK(index, r) { out.append(.madd) }
                }
                if unit.base == "\u{0649}", isMadd(units, index), lastMaddOK(index, r) { out.append(.madd) }
                if r > 0, isAlifSeat(units, index), lastAlifOK(index, r) { out.append(.alif) }
                if r > 0, hamzaSeats.contains(unit.base), index > 0, units[index - 1].base == "\u{0627}",
                   !isConsonantal(units[index - 1]) {
                    out.append(.hamzaForWeak)
                }
                if r == 1, info.isFormOne, ["N", "ADJ"].contains(info.tag), !info.isParticiple,
                   unit.base == "\u{064A}", hasShadda(unit), index > 0,
                   vowel(units[index - 1]) == fatha, vowel(unit) == kasra || vowel(unit) == damma {
                    out.append(.faylMerge)
                }
                if r == last, r > 0, info.isFormOne, !info.isParticiple || info.isPassive, hasShadda(unit), index > 1,
                   (unit.base == "\u{064A}" && vowel(units[index - 1]) == kasra)
                    || (unit.base == "\u{0648}" && vowel(units[index - 1]) == damma) {
                    out.append(.faeelMerge)
                }
                return out
            }
            if String(unit.base) == radical { out.append(.consonant) }
            return out
        }

        /// Which root letter may be missing from the word: a و or ي (قُلۡ, يَعِدُ, ٱدۡعُ, ٱسۡم), and a
        /// hamza only where the language drops it (خُذۡ, كُلۡ, مُرۡ, سَلۡ, and رَأَى's يَرَى, أَرِنَا).
        func canDrop(_ r: Int) -> Bool {
            let radical = radicals[r]
            if weak.contains(radical) {
                if r == 0 { return info.isFormOne }
                if r == 1, r < last { return info.isFormOne || ["(IV)", "(VII)", "(VIII)", "(X)"].contains(info.form ?? "") }
                return true
            }
            if radical == hamza {
                if r == 0 { return info.isImperative && ["أخذ", "أكل", "أمر"].contains(info.lemma) }
                if r == 1, radicals.count == 3 {
                    let rootText = radicals.joined()
                    return rootText == "رءي" || (rootText == "سءل" && info.isImperative)
                }
            }
            return false
        }

        var acc: [Match] = []
        func walk(_ r: Int, _ from: Int, dropped: Bool) {
            if r == radicals.count {
                results.append(Candidate(matches: acc))
                return
            }
            if from < stemCount {
                for index in from..<stemCount {
                    for kind in kinds(index, radical: r) {
                        acc.append(Match(unit: index, kind: kind))
                        walk(r + 1, index + 1, dropped: dropped)
                        acc.removeLast()
                    }
                    // Two identical root letters written once with a shaddah.
                    let unit = units[index]
                    let same = radicals[r] == hamza ? hamzaSeats.contains(unit.base) : String(unit.base) == radicals[r]
                    if r < last, radicals[r] == radicals[r + 1], hasShadda(unit), same {
                        acc.append(Match(unit: index, kind: .merged))
                        acc.append(Match(unit: index, kind: .merged))
                        walk(r + 2, index + 1, dropped: dropped)
                        acc.removeLast(2)
                    }
                }
            }
            if !dropped, canDrop(r) {
                acc.append(Match(unit: -1, kind: .dropped))
                walk(r + 1, from, dropped: true)
                acc.removeLast()
            }
        }
        walk(0, start, dropped: false)

        // Form VIII from a root whose first letter is و, ي, ء or ت: ٱتَّخَذَ, مُتَّقِين, ٱتَّبَعَ. The
        // form's ت carries a shaddah where the first root letter was.
        if info.form == "(VIII)", let first = radicals.first, first == hamza || weak.contains(first) || first == "\u{062A}" {
            for index in start..<stemCount where units[index].base == "\u{062A}" && hasShadda(units[index]) {
                acc = [Match(unit: index, kind: .taMerge)]
                walk(1, index + 1, dropped: false)
            }
        }
        return results
    }

    /// The letters a pattern may put before the first root letter, between the first and second, or
    /// between later ones; anything else means the alignment is wrong.
    static let beforeFirst: Set<Character> = ["\u{0623}", "\u{0625}", "\u{0621}", "\u{0627}", "\u{0671}", "\u{062A}",
                                              "\u{064A}", "\u{0646}", "\u{0645}", "\u{0633}"]
    static let betweenFirstAndSecond: Set<Character> = ["\u{0627}", "\u{062A}", "\u{0637}", "\u{062F}", "\u{0648}", "\u{064A}"]
    static let betweenLater: Set<Character> = ["\u{0627}", "\u{0648}", "\u{064A}", "\u{0649}"]

    static func structureOK(_ candidate: Candidate, units: [Unit], stemCount: Int, info: Info) -> Bool {
        let matches = candidate.matches
        let kinds = matches.map(\.kind)
        let present = matches.enumerated().filter { $0.element.kind != .dropped }
        guard let firstPresent = present.first else { return false }

        // Before the first root letter: the imperfect's person letter, then the form's letters.
        for index in info.firstPossibleRoot..<firstPresent.element.unit where !beforeFirst.contains(units[index].base) {
            return false
        }
        // Between root letters: only the long vowels and Form VIII's ت a pattern puts there; around a
        // dropped letter the two neighbours touch (قُلۡ).
        for k in 1..<present.count {
            let (ra, a) = (present[k - 1].offset, present[k - 1].element.unit)
            let (rb, b) = (present[k].offset, present[k].element.unit)
            if a == b { continue }
            if rb > ra + 1, kinds[ra + 1] != .merged {
                if b != a + 1 { return false }
                continue
            }
            let allowed = rb == 1 ? betweenFirstAndSecond : betweenLater
            for index in (a + 1)..<b where !allowed.contains(units[index].base) { return false }
        }
        // A first root letter dropped (يَعِدُ, عِدَة): the second opens the word, after a verb's person
        // letter, and is itself written (أَيَّام is not one).
        if kinds[0] == .dropped {
            guard matches[1].unit == info.firstPossibleRoot, kinds[1] == .consonant else { return false }
        }
        // A last root letter dropped where the word still writes an alif for it (هُدٗى): not dropped.
        if kinds.last == .dropped, let lastPresent = present.last?.element.unit,
           lastPresent + 1 < units.count, units[lastPresent + 1].base == "\u{0649}" {
            return false
        }

        let p0 = matches[0].unit
        let p1 = matches[1].unit
        // A shaddah on the first root letter inside the word is a merged ت (Forms V, VI and VIII:
        // يَذَّكَّرُ, ٱدَّارَكُواْ): declined.
        if kinds[0] == .consonant, p0 > 0, hasShadda(units[p0]) { return false }
        // قَآئِل: the hamza for a root و/ي only right after the alif of فَاعِل.
        if kinds[1] == .hamzaForWeak, p0 < 0 || p1 != p0 + 2 { return false }

        func added(_ index: Int) -> Character? {
            guard index >= 0, index < stemCount, !matches.contains(where: { $0.unit == index }) else { return nil }
            return units[index].base
        }
        let r1Sakin = p0 >= 0 && vowel(units[p0]) == nil && !hasTanween(units[p0])
        let r1LongA = p0 >= 0 && units[p0].marks.contains(dagger)

        switch info.form {
        case "(II)":
            guard p0 >= 0, p1 >= 0 else { return false }
            if info.isVerbalNoun { return added(p0 - 1) == "\u{062A}" || hasShadda(units[p1]) }
            return kinds[1] == .consonant && hasShadda(units[p1])
        case "(III)":
            guard p0 >= 0 else { return false }
            if added(p0 + 1) == "\u{0627}" || r1LongA { return true }
            return info.isVerbalNoun && p1 >= 0 && (added(p1 + 1) == "\u{0627}" || units[p1].marks.contains(dagger))
        case "(IV)":
            guard p0 >= 0 else { return false }
            return kinds[0] == .madd || kinds[0] == .alif || r1Sakin
                || [.madd, .alif, .merged, .dropped].contains(kinds[1])
        case "(V)":
            guard p0 >= 0, p1 >= 0 else { return false }
            return added(p0 - 1) == "\u{062A}" && kinds[1] == .consonant && hasShadda(units[p1])
        case "(VI)":
            guard p0 >= 0 else { return false }
            return added(p0 - 1) == "\u{062A}" && (added(p0 + 1) == "\u{0627}" || r1LongA)
        case "(VII)":
            guard p0 >= 0 else { return false }
            return added(p0 - 1) == "\u{0646}"
        case "(VIII)":
            if kinds[0] == .taMerge { return true }
            guard p0 >= 0, let infix = added(p0 + 1), ["\u{062A}", "\u{0637}", "\u{062F}"].contains(infix) else { return false }
            let next = p1 >= 0 ? p1 : (matches.count > 2 ? matches[2].unit : -1)
            return next == p0 + 2
        case "(IX)":
            return matches.count == 3 && matches[2].unit >= 0 && hasShadda(units[matches[2].unit])
        case "(X)":
            guard p0 >= 0 else { return false }
            return added(p0 - 1) == "\u{062A}" && added(p0 - 2) == "\u{0633}"
        default:
            // Form I: no form letters. A verb's first root letter right after its person letter, or
            // after the imperative's wasl alif; anything more is a form the corpus did not mark.
            if info.isVerb {
                let lead = info.firstPossibleRoot + (info.isImperative && units[0].base == "\u{0671}" ? 1 : 0)
                if firstPresent.element.unit != lead { return false }
            }
            if info.isParticiple && info.isPassive {
                // مَفۡعُول: the م before the first root letter. مَدِين (د ي ن), its long vowel changed,
                // is مَفۡعِل to some grammarians and مَفِيل to others: declined.
                return p0 >= 0 && added(p0 - 1) == "\u{0645}" && ![.madd, .alif, .merged, .dropped].contains(kinds[1])
            }
            if !info.isVerb, units.count > 1, units[0].base == "\u{0621}", units[1].base == "\u{0627}", p1 >= 0 {
                // A noun opening on ءَا: فَاعِل when the next root letter has a kasra (ءَاخِرَة,
                // ءَامِنِين); أَفۡعَل or أَفۡعَال, the alif being the root's hamza, when it has a fatha
                // (ءَاخَر, ءَابَآء, ءَاذَان).
                let fathaNext = vowel(units[p1]) == fatha
                if kinds[0] == .consonant, p0 == 0, p1 != 1 { return !fathaNext }
                if kinds[0] == .alif { return fathaNext }
            }
            return true
        }
    }

    // MARK: Building

    /// Form I hollow verbs whose past tense is فَعِلَ (the middle root letter carried a kasra: خَوِفَ),
    /// read off their present tense in the Quran, where the long vowel is an alif (يَخَافُ, يَشَآءُ,
    /// يَكَادُ, لَا يَزَالُ). By bare letters as the corpus spells the dictionary form.
    static let hollowFaila: Set<String> = ["شاء", "كاد", "خاف", "زالت"]
    /// Hollow Form I past verbs on فَعَلَ: their present tense in the Quran shows و or ي (يَقُولُ,
    /// يَزِيدُ), and for the ones with no present tense in it, the lexicons' (جَآءَ يَجِيٓءُ, دَامَ يَدُومُ,
    /// طَابَ يَطِيبُ, كَالَ يَكِيلُ). One outside both lists is declined.
    static let hollowFaala: Set<String> = [
        "قال", "كان", "تاب", "زاد", "مات", "حاق", "قام", "باء", "ذاق", "ضاق", "عاد", "زاغ", "فاء", "فاز",
        "خان", "فار", "خاض", "حال", "سار", "زال", "طاف",
        "جاء", "ساء", "هاد", "خاب", "فات", "دام", "راغ", "طاب", "سالت", "جاس", "كال", "ران", "جاب",
    ]
    /// طَالَ: طَوُلَ, the middle root letter with a damma (طُلۡتُ).
    static let hollowFaula: Set<String> = ["طال"]

    static func build(_ candidate: Candidate, units: [Unit], info: Info) -> WordPattern? {
        let radicals = info.root
        let matches = candidate.matches
        var roleOf: [Int: Int] = [:]
        var kindOf: [Int: Kind] = [:]
        var mergedAt: Int?
        for (r, match) in matches.enumerated() where match.unit >= 0 {
            if match.kind == .merged {
                if mergedAt == nil { mergedAt = r; roleOf[match.unit] = r; kindOf[match.unit] = .merged }
            } else {
                roleOf[match.unit] = r
                kindOf[match.unit] = match.kind
            }
        }
        let p0 = matches[0].unit

        // Output marks: the vowels, sukun, shaddah and dagger alif, an open tanween as a plain one, and
        // a vowel with the small meem of iqlab (خَبِيرَۢا, فَاسِقُۢ) as the tanween it is.
        func written(_ marks: [Unicode.Scalar]) -> [Unicode.Scalar] {
            let iqlab = marks.contains("\u{06E2}") || marks.contains("\u{06ED}")
            return marks.compactMap { mark -> Unicode.Scalar? in
                switch mark.value {
                case 0x064E: return iqlab ? "\u{064B}" : mark
                case 0x064F: return iqlab ? "\u{064C}" : mark
                case 0x0650: return iqlab ? "\u{064D}" : mark
                case 0x0651, 0x06E1, 0x0670, 0x064B, 0x064C, 0x064D: return mark
                case 0x0657: return "\u{064B}"
                case 0x065E: return "\u{064C}"
                case 0x0656: return "\u{064D}"
                default: return nil
                }
            }
        }
        func text(_ letter: String, _ marks: [Unicode.Scalar]) -> String {
            letter + String(String.UnicodeScalarView(marks))
        }
        /// A consonant written without a mark before another letter is sakin (the mushaf leaves the
        /// sukun off a noon or meem that merges or is hidden): the pattern writes the sukun.
        func withSukun(_ marks: [Unicode.Scalar], index: Int) -> [Unicode.Scalar] {
            let out = written(marks)
            let voweled = out.contains { [fatha, damma, kasra, sukun, shadda, "\u{064B}", "\u{064C}", "\u{064D}"].contains($0) }
            let unit = units[index]
            let longVowel = ["\u{0627}", "\u{0649}", "\u{0671}"].contains(unit.base) || isMadd(units, index)
                || isSilent(unit) || unit.marks.contains(dagger)
            if !voweled, !longVowel, index < units.count - 1 { return out + [sukun] }
            return out
        }

        let r1Vowel = p0 >= 0 ? vowel(units[p0]) : nil
        let p1 = matches[1].unit
        let r1Adjacent = p0 >= 0 && p1 == p0 + 1
        // The vowel moves back: a second root letter written as a long vowel, an alif or a merged pair
        // right after a first root letter that follows an added letter (يَقُولُ, مُقِيم, مَقَام, أَشَدّ).
        // Only where the form's first root letter is sakin (Form I's prefixed words, IV, X): Form VII's
        // has its own fatha (ٱنشَقَّتۡ is ٱنۡفَعَلَتۡ, ٱنۡهَارَ is ٱنۡفَعَلَ).
        let firstSakinForm = info.isFormOne || info.form == "(IV)" || info.form == "(X)"
        let transfer = firstSakinForm && r1Adjacent && p0 > 0
            && [.madd, .alif, .merged].contains(matches[1].kind) && r1Vowel != nil

        var notes: [Note] = []
        for (r, match) in matches.enumerated() where match.kind == .dropped {
            notes.append(.dropped(radical: radicals[r], patternLetter: rootLetters[r]))
        }
        var word: [Letter] = []
        var pattern: [Letter] = []

        for (index, unit) in units.enumerated() {
            // A word cut from after a prefix may open on a hamza's tatweel seat (فَـَٔامَنَ): shown as ء.
            let shown = index == 0 && unit.display.hasPrefix("\u{0640}")
                ? "\u{0621}" + String(String.UnicodeScalarView(unit.marks)) : unit.display
            word.append(Letter(text: shown, root: roleOf[index]))
            guard let r = roleOf[index], let kind = kindOf[index] else {
                // An added letter.
                var letter = String(unit.base)
                var marks = withSukun(unit.marks, index: index)
                if isSilent(unit) {
                    // The alif the mushaf writes after a hamza's و seat (يُنَشَّؤُاْ) is spelling only:
                    // the pattern has no hamza there to need it. The plural's alif (قَالُواْ) stays.
                    if index > 0, roleOf[index - 1] != nil { continue }
                    marks = []
                }
                if hasShadda(unit), index > 0, roleOf[index - 1] != nil,
                   written(units[index - 1].marks).isEmpty, !isMadd(units, index - 1) {
                    // A root letter merged into this one (تَوَاعَدتُّمۡ): ل does not merge, so no shaddah.
                    marks.removeAll { $0 == shadda }
                }
                if unit.base == "\u{0621}", index == 0, let v = vowel(unit) {
                    // ءَ before the root's alif (ءَامَنَ) takes a seat in the pattern: أَفۡعَلَ.
                    letter = v == kasra ? "\u{0625}" : "\u{0623}"
                }
                if info.form == "(VIII)", index == p0 + 1, matches[0].kind != .taMerge,
                   ["\u{0637}", "\u{062F}"].contains(unit.base) {
                    notes.append(.infix(written: String(unit.base)))
                    letter = "\u{062A}"
                }
                pattern.append(Letter(text: text(letter, marks), root: nil))
                continue
            }
            let letter = rootLetters[r]
            let isLast = r == radicals.count - 1
            switch kind {
            case .consonant:
                var marks = withSukun(unit.marks, index: index)
                if r == 0, transfer { marks = [sukun] }
                if String(unit.base) != radicals[r], !(radicals[r] == hamza && hamzaSeats.contains(unit.base)) {
                    notes.append(.changed(radical: radicals[r], written: String(unit.base)))
                }
                pattern.append(Letter(text: text(letter, marks), root: r))
            case .madd:
                var marks: [Unicode.Scalar] = [sukun]
                if r == 1, transfer, let moved = r1Vowel {
                    marks = [moved]
                } else if r == 1, info.isVerb, info.isPerfect {
                    // قِيلَ, سِيقَ: the passive of a hollow verb hides the vowel it had (قُوِلَ).
                    return nil
                }
                if isLast {
                    // A last root letter written as a long vowel: its own vowel fell away.
                    if info.isVerb {
                        if info.isPerfect {
                            marks = [sukun]  // نَسِينَا: نَسِيۡنَا
                        } else if info.isImperfect, !info.isJussive {
                            marks = [info.isSubjunctive ? fatha : damma]
                        } else {
                            return nil
                        }
                    } else {
                        marks = []
                    }
                }
                let writtenAs = unit.base == "\u{0649}" ? yaa : String(unit.base)
                if writtenAs != radicals[r] { notes.append(.changed(radical: radicals[r], written: writtenAs)) }
                pattern.append(Letter(text: text(letter, marks), root: r))
            case .alif:
                var v: Unicode.Scalar = fatha
                if r == 0 {
                    v = sukun  // ءَامَنَ: the root's hamza, sakin after the form's.
                } else if r == 1, transfer, let moved = r1Vowel {
                    v = moved
                } else if r == 1, info.isVerb, info.isPerfect, info.isFormOne {
                    if info.isPassive { return nil }
                    // The dictionary form, or with none on file the past tense spelled from the root
                    // (ك ا ن), which is how the lists spell it.
                    let spelled = radicals[0] + "\u{0627}" + radicals[2]
                    let keys = info.lemma.isEmpty ? [spelled, spelled + "\u{062A}"] : [info.lemma]
                    if keys.contains(where: hollowFaila.contains) { v = kasra }
                    else if keys.contains(where: hollowFaula.contains) { v = damma }
                    else if !keys.contains(where: hollowFaala.contains) { return nil }
                } else if r == 1, !info.isFormOne || info.isParticiple {
                    guard let hidden = info.hiddenMiddleVowel else { return nil }
                    v = hidden
                }
                var marks: [Unicode.Scalar] = [v]
                if isLast {
                    if units.indices.contains(index + 1), isSilent(units[index + 1]) { return nil }
                    let followed = units.indices.contains(index + 1)
                    if info.isVerb {
                        if info.isImperfect { marks = [info.isSubjunctive ? fatha : damma] }
                        else if info.isImperative || info.isJussive { return nil }
                    } else if !followed {
                        // A noun's last root letter as an alif: no ending to show (ٱلۡهُدَىٰ, أَدۡنَىٰ);
                        // after a tanween (هُدٗى) the text has moved the ending: declined.
                        if hasTanween(units[index - 1]) { return nil }
                        marks = []
                    } else if let ending = info.caseVowel {
                        marks = [ending]  // مَأۡوَىٰهُ: مَفۡعَلُهُ, the hidden case ending before the pronoun
                    }
                }
                notes.append(.changed(radical: radicals[r], written: "\u{0627}"))
                pattern.append(Letter(text: text(letter, marks), root: r))
            case .merged:
                // Two root letters in one: the first sakin (فَعۡل), or with the vowel that moved back,
                // or with the vowel the form gives it.
                guard let r0 = mergedAt, r0 == 1 else { return nil }
                let rest = written(unit.marks).filter { $0 != shadda }
                let afterAddedAlif = index > 0 && units[index - 1].base == "\u{0627}" && roleOf[index - 1] == nil
                let firstMarks: [Unicode.Scalar]
                if transfer, let moved = r1Vowel {
                    firstMarks = [moved]
                } else if p0 == 0, r1Adjacent, !info.isVerb, !info.isParticiple {
                    firstMarks = [sukun]  // رَبّ, ظِلّ, جَنَّة: فَعۡل
                } else if afterAddedAlif, info.isFormOne, !info.isVerb, !info.isVerbalNoun {
                    // After an added alif a noun's doubled letter had a kasra: دَآبَّة فَاعِلَة, ضَآلّ فَاعِل,
                    // صَوَآفّ فَوَاعِل.
                    firstMarks = [info.isParticiple && info.isPassive ? fatha : kasra]
                } else if !info.isFormOne || info.isParticiple, let hidden = info.hiddenMiddleVowel {
                    firstMarks = [hidden]
                } else {
                    return nil
                }
                notes.append(.merged(radical: radicals[r0]))
                pattern.append(Letter(text: text(rootLetters[r0], firstMarks), root: r0))
                pattern.append(Letter(text: text(rootLetters[r0 + 1], rest), root: r0 + 1))
            case .faylMerge:
                // فَيۡعِل: an added ي, then the root letter with the word's vowel.
                let rest = written(unit.marks).filter { $0 != shadda }
                notes.append(.mergedWithAdded(radical: radicals[r], written: yaa))
                pattern.append(Letter(text: text(yaa, [sukun]), root: nil))
                pattern.append(Letter(text: text(letter, rest), root: r))
            case .faeelMerge:
                // فَعِيل / فَعُول / مَفۡعُول: the added long vowel, then the root letter.
                guard let previous = pattern.last, previous.root == r - 1 else { return nil }
                let rest = written(unit.marks).filter { $0 != shadda }
                var addedVowel = unit.base == "\u{064A}" ? yaa : waw
                if info.isParticiple {
                    // مَفۡعُول: مَرۡجُوّ, and مَبۡنِيَّة whose و turned ي (مَبۡنُويَة).
                    addedVowel = waw
                    pattern[pattern.count - 1] = Letter(text: rootLetters[r - 1] + "\u{064F}", root: r - 1)
                } else if p0 < 0 || vowel(units[p0]) != fatha {
                    return nil  // جِثِيّ, بُكِيّ: plurals on فُعُول, not فَعِيل
                }
                notes.append(.mergedWithAdded(radical: radicals[r], written: String(unit.base)))
                pattern.append(Letter(text: addedVowel, root: nil))
                pattern.append(Letter(text: text(letter, rest), root: r))
            case .taMerge:
                notes.append(.firstIntoTa(radical: radicals[0]))
                pattern.append(Letter(text: text(letter, [sukun]), root: 0))
                let rest = written(unit.marks).filter { $0 != shadda }
                pattern.append(Letter(text: text("\u{062A}", rest), root: nil))
            case .hamzaForWeak:
                notes.append(.changed(radical: radicals[r], written: hamza))
                pattern.append(Letter(text: text(letter, withSukun(unit.marks, index: index)), root: r))
            case .dropped:
                break
            }
        }

        // Every root letter in the word appears in the pattern exactly once.
        let expected = Set(matches.enumerated().filter { $0.element.kind != .dropped }.map(\.offset))
        guard Set(pattern.compactMap(\.root)) == expected else { return nil }
        // دُنۡيَا: the feminine alif after a ي is written ا only to spare two yaa; the pattern writes ى.
        if !info.isVerb, let lastLetter = pattern.last, lastLetter.root == nil, lastLetter.text == "\u{0627}",
           pattern.count >= 2, pattern[pattern.count - 2].root == radicals.count - 1,
           units.last?.base == "\u{0627}", units.count >= 2, units[units.count - 2].base == "\u{064A}",
           vowel(units[units.count - 2]) == fatha, !hasShadda(units[units.count - 2]), !hasTanween(units[units.count - 2]) {
            pattern[pattern.count - 1] = Letter(text: "\u{0649}", root: nil)
        }
        // A last root letter standing where the word has a hamza with fathatan (دُعَآءٗ, سَوَآءٗ): the
        // pattern's ل takes the alif a fathatan takes on any other letter (فُعَالًا).
        if let lastLetter = pattern.last, lastLetter.root != nil, lastLetter.text.unicodeScalars.last == "\u{064B}",
           let lastUnit = units.last, hamzaSeats.contains(lastUnit.base) {
            pattern.append(Letter(text: "\u{0627}", root: nil))
        }
        var seen = Set<String>()
        notes = notes.filter { seen.insert("\($0)").inserted }
        return WordPattern(word: word, pattern: pattern, notes: notes)
    }
}
