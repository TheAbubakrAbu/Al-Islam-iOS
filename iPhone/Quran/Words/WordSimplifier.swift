#if os(iOS)
import SwiftUI

// MARK: - The word made simple

/// A Quran word rewritten the way it is read, for a learner (Abu, 2026-12-09: "Add a simplified word tab
/// for when I double tap a word so it will simplify everything: small vowels letters like Alif sagheera
/// become full words shaddah gets turned to sukoon then the next letter, tanween turns into nuun etc etc
/// and then u can customize how simple u want it to be").
///
/// Works on the Hafs text's own marks: U+06E1 is the sukoon, U+0652 marks a letter that is never read,
/// U+06E0 an alif read only at a stop, U+0657 U+065E U+0656 the tanween that merges or hides into the
/// next word (the stacked ones, U+064B U+064C U+064D, are read clearly), and a bare laam before a
/// letter with a shaddah is the laam of al- before a sun letter. Each step is an option; the pause
/// signs always go. The word is read on its own, so a shaddah on its FIRST letter (رَّبِّهِمۡ after مِن),
/// which comes from the word before merging into it, is dropped rather than written twice.
struct WordSimplifier {
    struct Options: Equatable {
        var smallLetters = true
        var shaddah = true
        var tanween = true
        var silent = true
        var waslAlif = true
        var printMarks = false
    }

    /// Where the word sits in the reading (Abu, 2026-12-09: "if taa marbuutah have there be 2: one if u keep
    /// going (taa) and one if u stop (haa)"). Stopped on, the last letter loses its vowel: a taa marbuuTah
    /// is an h, a tanween fath a long aa, any other tanween goes.
    ///
    /// A word never starts on a bare alif or a sukoon (Abu, 2026-12-09: "no such thing as alif as beginning
    /// of a word its a vowel"), so the connecting alif it opens on is written as a hamza with the vowel it
    /// is started with, `waslVowel`: the engine's precomputed dot-notation codes (`WaslSignStore.startVowel`).
    struct Context: Hashable {
        /// The opening connecting alif's vowel: U+064E, U+0650 or U+064F; nil: none, or no single one.
        var waslVowel: UInt32? = nil
        var stopping = false

        static func keepGoing(_ vowel: UInt32? = nil) -> Context { Context(waslVowel: vowel) }
        static func stop(_ vowel: UInt32? = nil) -> Context { Context(waslVowel: vowel, stopping: true) }
    }

    struct Change: Hashable, Identifiable {
        enum Kind: Int, CaseIterable {
            case wasl, waslSilent, smallLetter, shaddah, firstShaddah, tanween, silent, sunLaam, taa
            case stopTaa, stopTanweenFath, stopTanween, stopVowel, stopSilah, stopAlif, printMarks
        }
        let kind: Kind
        let before: String
        let after: String
        var id: String { "\(kind.rawValue)|\(before)|\(after)" }
    }

    struct Result: Equatable {
        let text: String
        let changes: [Change]
    }

    private struct Unit {
        var base: UnicodeScalar
        var marks: [UnicodeScalar]
        /// The word's first letter as written, before anything is left out.
        var leading = false
        var text: String { String(String.UnicodeScalarView([base] + marks)) }
        func has(_ scalars: UInt32...) -> Bool { marks.contains { scalars.contains($0.value) } }
        mutating func remove(_ scalars: UInt32...) { marks.removeAll { scalars.contains($0.value) } }
    }

    // The marks, by code point.
    private static let fatha: UInt32 = 0x064E, damma: UInt32 = 0x064F, kasra: UInt32 = 0x0650
    private static let shadda: UInt32 = 0x0651, silentMark: UInt32 = 0x0652, sukoon: UInt32 = 0x06E1
    private static let fathatan: UInt32 = 0x064B, dammatan: UInt32 = 0x064C, kasratan: UInt32 = 0x064D
    private static let openFathatan: UInt32 = 0x0657, openDammatan: UInt32 = 0x065E, openKasratan: UInt32 = 0x0656
    private static let maddah: UInt32 = 0x0653, dagger: UInt32 = 0x0670
    private static let smallWaw: UInt32 = 0x06E5, smallYaa: UInt32 = 0x06E6, smallHighYaa: UInt32 = 0x06E7
    private static let smallHighNoon: UInt32 = 0x06E8, smallHighMeem: UInt32 = 0x06E2, smallLowMeem: UInt32 = 0x06ED
    private static let roundZero: UInt32 = 0x06DF, uprightZero: UInt32 = 0x06E0, tatweel: UInt32 = 0x0640
    private static let wasl: UInt32 = 0x0671

    private static func scalar(_ value: UInt32) -> UnicodeScalar { UnicodeScalar(value)! }

    private static func isMark(_ scalar: UnicodeScalar) -> Bool {
        switch scalar.properties.generalCategory {
        case .nonspacingMark, .spacingMark, .enclosingMark: return true
        default: return false
        }
    }

    /// The word as letters with their marks; the pause signs and ornaments left off.
    private static func units(of word: String) -> [Unit] {
        var out: [Unit] = []
        for scalar in word.unicodeScalars {
            let value = scalar.value
            if (0x06D6...0x06DB).contains(value) || value == 0x06DE || value == 0x06E9 || value == 0x200E || value == 0x200F {
                continue
            }
            if isMark(scalar), !out.isEmpty {
                out[out.count - 1].marks.append(scalar)
            } else if !scalar.properties.isWhitespace {
                out.append(Unit(base: scalar, marks: [], leading: out.isEmpty))
            }
        }
        return out
    }

    private static func isLetter(_ unit: Unit) -> Bool {
        unit.base.value != tatweel && unit.base.properties.generalCategory == .otherLetter
    }

    /// The word written the way it is read where `context` puts it: by default read on, the next word
    /// following.
    static func simplify(_ word: String, options: Options, context: Context = .keepGoing()) -> Result {
        var units = Self.units(of: word)
        var changes: [Change] = []
        func note(_ kind: Change.Kind, _ before: String, _ after: String) {
            let change = Change(kind: kind, before: before, after: after)
            if !changes.contains(change) { changes.append(change) }
        }

        if context.stopping { stop(&units, note: note) }

        // The connecting alif the word opens on, as a hamza with the vowel it is started with.
        if options.waslAlif, let vowel = context.waslVowel, let index = units.firstIndex(where: \.leading),
           units[index].base.value == wasl {
            let before = units[index].text
            units[index].base = vowel == kasra ? "\u{0625}" : "\u{0623}"
            units[index].marks = [scalar(vowel)]
            note(.wasl, before, units[index].text)
        }

        // Letters that are not read.
        if options.silent {
            var kept: [Unit] = []
            for (index, unit) in units.enumerated() {
                // A connecting alif after a prefix (وَٱلصَّلَوٰةِ) is never started on, so never heard.
                if unit.base.value == wasl, !unit.leading {
                    note(.waslSilent, unit.text, "")
                    continue
                }
                if unit.has(silentMark, roundZero, uprightZero) {
                    note(.silent, unit.text, "")
                    continue
                }
                // The laam of al- before a sun letter: bare, and the letter after it doubled.
                if unit.base == "ل", unit.marks.isEmpty, index > 0, index + 1 < units.count, units[index + 1].has(shadda) {
                    note(.sunLaam, unit.text, "")
                    continue
                }
                kept.append(unit)
            }
            units = kept
        }

        // The small letters, written in full.
        if options.smallLetters {
            var out: [Unit] = []
            for (index, original) in units.enumerated() {
                var unit = original
                let isLast = !units[(index + 1)...].contains(where: isLetter)
                switch unit.base.value {
                case smallWaw:
                    unit.base = "و"
                    note(.smallLetter, original.text, unit.text)
                    out.append(unit)
                    continue
                case smallYaa:
                    unit.base = "ي"
                    note(.smallLetter, original.text, unit.text)
                    out.append(unit)
                    continue
                case tatweel:
                    if unit.has(dagger) {
                        unit.base = "ا"
                        unit.remove(dagger)
                        note(.smallLetter, original.text, unit.text)
                        out.append(unit)
                    } else if unit.has(smallHighYaa) {
                        unit.base = "ي"
                        unit.remove(smallHighYaa)
                        note(.smallLetter, original.text, unit.text)
                        out.append(unit)
                    } else if !unit.marks.isEmpty {
                        out.append(unit)
                    }
                    // A bare tatweel only stretches the line.
                    continue
                default:
                    break
                }
                if unit.has(dagger) {
                    let voweled = unit.has(fatha, damma, kasra, shadda, fathatan, dammatan, kasratan,
                                           openFathatan, openDammatan, openKasratan)
                    if unit.base == "و", !voweled {
                        // ٱلصَّلَوٰةَ: the waw is only the seat of the aa.
                        unit.base = "ا"
                        unit.remove(dagger)
                        note(.smallLetter, original.text, unit.text)
                        out.append(unit)
                    } else if unit.base == "ى" {
                        // عَلَىٰ keeps its alif maqSoorah at the end of a word, as print does; inside
                        // one (هَدَىٰهُمۡ) it is a plain alif.
                        unit.remove(dagger)
                        if !isLast { unit.base = "ا" }
                        note(.smallLetter, original.text, unit.text)
                        out.append(unit)
                    } else {
                        let carriesMaddah = unit.has(maddah)
                        unit.remove(dagger, maddah)
                        let alif = Unit(base: "ا", marks: carriesMaddah ? [scalar(maddah)] : [])
                        note(.smallLetter, original.text, unit.text + alif.text)
                        out.append(unit)
                        out.append(alif)
                    }
                    continue
                }
                if unit.has(smallHighYaa) {
                    unit.remove(smallHighYaa)
                    let yaa = Unit(base: "ي", marks: [])
                    note(.smallLetter, original.text, unit.text + yaa.text)
                    out.append(unit)
                    out.append(yaa)
                    continue
                }
                if unit.has(smallHighNoon) {
                    unit.remove(smallHighNoon)
                    let noon = Unit(base: "ن", marks: [scalar(sukoon)])
                    note(.smallLetter, original.text, unit.text + noon.text)
                    out.append(unit)
                    out.append(noon)
                    continue
                }
                out.append(unit)
            }
            units = out
        }

        // The shaddah as the letter twice.
        if options.shaddah {
            var out: [Unit] = []
            for original in units {
                guard original.has(shadda) else { out.append(original); continue }
                var unit = original
                unit.remove(shadda)
                // Only the word's own first letter: the sun letter after a silent ٱل keeps its two.
                if original.leading {
                    note(.firstShaddah, original.text, unit.text)
                    out.append(unit)
                } else {
                    let doubled = Unit(base: unit.base, marks: [scalar(sukoon)])
                    note(.shaddah, original.text, doubled.text + unit.text)
                    out.append(doubled)
                    out.append(unit)
                }
            }
            units = out
        }

        // The tanween as a vowel and a noon.
        if options.tanween {
            var out: [Unit] = []
            var skipSeat = false
            for original in units {
                if skipSeat {
                    skipSeat = false
                    if (original.base == "ا" || original.base == "ى"), original.marks.isEmpty { continue }
                }
                var unit = original
                var vowel: UInt32?
                if unit.has(fathatan, openFathatan) { vowel = fatha }
                else if unit.has(dammatan, openDammatan) { vowel = damma }
                else if unit.has(kasratan, openKasratan) { vowel = kasra }
                else if unit.base != "ن", unit.has(smallHighMeem, smallLowMeem), unit.has(fatha, damma, kasra) {
                    // The tanween written as a vowel and a small meem (سَمِيعُۢ): read -um before a baa.
                    vowel = unit.has(fatha) ? fatha : unit.has(damma) ? damma : kasra
                }
                guard let vowel else { out.append(unit); continue }
                unit.remove(fathatan, openFathatan, dammatan, openDammatan, kasratan, openKasratan,
                            smallHighMeem, smallLowMeem, fatha, damma, kasra)
                unit.marks.append(scalar(vowel))
                let noon = Unit(base: "ن", marks: [scalar(sukoon)])
                note(.tanween, original.text, unit.text + noon.text)
                out.append(unit)
                out.append(noon)
                skipSeat = vowel == fatha
            }
            units = out
        }

        // Read on, a taa marbuuTah is a t (stopped on, `stop` has made it an h).
        for index in units.indices where units[index].base == "ة" {
            let before = units[index].text
            units[index].base = "ت"
            note(.taa, before, units[index].text)
        }

        if options.printMarks {
            var changed = false
            for index in units.indices {
                var marks: [UnicodeScalar] = []
                for mark in units[index].marks {
                    switch mark.value {
                    case silentMark: marks.append(scalar(roundZero))
                    case sukoon: marks.append(scalar(silentMark))
                    case openFathatan: marks.append(scalar(fathatan))
                    case openDammatan: marks.append(scalar(dammatan))
                    case openKasratan: marks.append(scalar(kasratan))
                    case smallHighMeem, smallLowMeem, 0x06EA, 0x06EB, 0x06EC: continue
                    default: marks.append(mark)
                    }
                }
                if marks != units[index].marks {
                    changed = true
                    units[index].marks = marks
                }
            }
            if changed { note(.printMarks, "\u{06E1}", "\u{0652}") }
        }

        let text = String(String.UnicodeScalarView(units.flatMap { [$0.base] + $0.marks }))
        return Result(text: text, changes: changes.sorted { $0.kind.rawValue < $1.kind.rawValue })
    }

    /// The word stopped on: its last sounded letter loses its vowel.
    private static func stop(_ units: inout [Unit], note: (Change.Kind, String, String) -> Void) {
        // The last letter that is read at a stop: a letter written but never read is passed over, the
        // alif read only at a stop (أَنَا۠) is not.
        guard let last = units.lastIndex(where: { isLetter($0) && !$0.has(silentMark, roundZero) }) else { return }
        // The small waaw or yaa after a haa (بِهِۦ) is not read at a stop.
        let trailing = units.indices.filter { $0 > last && [smallWaw, smallYaa].contains(units[$0].base.value) }
        if !trailing.isEmpty {
            note(.stopSilah, units[last].text + trailing.map { units[$0].text }.joined(), units[last].text)
            for index in trailing.reversed() { units.remove(at: index) }
        }
        let tanweenFath: [UInt32] = [fathatan, openFathatan]
        var unit = units[last]
        let before = unit.text

        if unit.has(uprightZero) {
            unit.remove(uprightZero)
            units[last] = unit
            note(.stopAlif, before, unit.text)
            return
        }
        // A bare alif or alif maqSoorah only carrying a tanween fath: the tanween is a long aa.
        if (unit.base == "ا" || unit.base == "ى"), unit.marks.isEmpty, last > 0 {
            var carrier = units[last - 1]
            let iqlab = carrier.base != "ن" && carrier.has(smallHighMeem, smallLowMeem) && carrier.has(fatha)
            if carrier.has(fathatan, openFathatan) || iqlab {
                let carrierBefore = carrier.text
                carrier.remove(fathatan, openFathatan, smallHighMeem, smallLowMeem, fatha)
                carrier.marks.append(scalar(fatha))
                units[last - 1] = carrier
                note(.stopTanweenFath, carrierBefore + before, carrier.text + unit.text)
            }
            return
        }
        if unit.base == "ة" {
            unit.base = "ه"
            unit.marks = [scalar(sukoon)]
            units[last] = unit
            note(.stopTaa, before, unit.text)
            return
        }
        // A tanween fath with no alif after it (دُعَآءٗ): the alif is heard all the same.
        if tanweenFath.contains(where: { unit.has($0) }) {
            unit.remove(fathatan, openFathatan)
            unit.marks.append(scalar(fatha))
            units[last] = unit
            let alif = Unit(base: "ا", marks: [])
            units.insert(alif, at: last + 1)
            note(.stopTanweenFath, before, unit.text + alif.text)
            return
        }
        let wasTanween = unit.has(dammatan, kasratan, openDammatan, openKasratan)
            || (unit.base != "ن" && unit.has(smallHighMeem, smallLowMeem))
        let hadVowel = unit.has(fatha, damma, kasra)
        guard wasTanween || hadVowel else { return }
        unit.remove(fatha, damma, kasra, dammatan, kasratan, openDammatan, openKasratan)
        if unit.base != "ن" { unit.remove(smallHighMeem, smallLowMeem) }
        if !unit.has(sukoon) { unit.marks.append(scalar(sukoon)) }
        units[last] = unit
        note(wasTanween ? .stopTanween : .stopVowel, before, unit.text)
    }

    // MARK: Beats

    /// One beat of the word sounded out (`beats`).
    struct Beat: Hashable, Identifiable {
        let id: Int
        /// The beat as written, with a tatweel where it joins the beat before or after, so its letters keep
        /// the shapes they take in the word.
        let arabic: String
        let latin: String
    }

    /// Joined only to the letter before: alif and its hamza seats, daal, dhaal, raa, zaay, waaw, taa marbuuTah.
    private static let rightJoining: Set<UInt32> = [0x0627, 0x0623, 0x0625, 0x0622, 0x0671, 0x062F, 0x0630,
                                                    0x0631, 0x0632, 0x0648, 0x0624, 0x0629]
    private static let hamzas: Set<UInt32> = [0x0621, 0x0623, 0x0625, 0x0624, 0x0626, 0x0622]

    private static func joinsForward(_ unit: Unit) -> Bool {
        isLetter(unit) && !rightJoining.contains(unit.base.value) && unit.base.value != 0x0621
    }

    /// The letters in the app's own spelling of Arabic sounds: a capital for the heavy S D T Dh and the
    /// deep H, ʾ for the hamza and ʿ for the 'ayn.
    private static func consonant(_ base: UnicodeScalar) -> String {
        switch base.value {
        case 0x0621, 0x0623, 0x0625, 0x0624, 0x0626: return "ʾ"
        case 0x0622: return "ʾaa"
        case 0x0628: return "b"
        case 0x062A, 0x0629: return "t"
        case 0x062B: return "th"
        case 0x062C: return "j"
        case 0x062D: return "H"
        case 0x062E: return "kh"
        case 0x062F: return "d"
        case 0x0630: return "dh"
        case 0x0631: return "r"
        case 0x0632: return "z"
        case 0x0633: return "s"
        case 0x0634: return "sh"
        case 0x0635: return "S"
        case 0x0636: return "D"
        case 0x0637: return "T"
        case 0x0638: return "Dh"
        case 0x0639: return "ʿ"
        case 0x063A: return "gh"
        case 0x0641: return "f"
        case 0x0642: return "q"
        case 0x0643: return "k"
        case 0x0644: return "l"
        case 0x0645: return "m"
        case 0x0646: return "n"
        case 0x0647: return "h"
        case 0x0648: return "w"
        case 0x064A, 0x0649: return "y"
        default: return ""
        }
    }

    /// A bare alif, waaw or yaa after the vowel it stretches.
    private static func longVowel(_ base: UnicodeScalar, after vowel: UInt32?) -> String? {
        let value = base.value
        if vowel == fatha, value == 0x0627 || value == 0x0649 { return "a" }
        if vowel == damma, value == 0x0648 { return "u" }
        if vowel == kasra, value == 0x064A || value == 0x0649 { return "i" }
        return nil
    }

    /// The word on its own (started on, then stopped on), every switch on, a beat at a time: a letter with
    /// a vowel opens a beat, and a long vowel letter or a letter with a sukoon closes the beat it follows.
    static func beats(_ word: String, startVowel: UInt32?) -> [Beat] {
        let simple = simplify(word, options: Options(), context: .stop(startVowel)).text
        var groups: [[Unit]] = []
        for unit in units(of: simple) {
            if unit.has(fatha, damma, kasra) || groups.isEmpty {
                groups.append([unit])
            } else {
                groups[groups.count - 1].append(unit)
            }
        }
        var beats: [Beat] = []
        var lastVowel: UInt32?
        var atStart = true
        for (index, group) in groups.enumerated() {
            var latin = ""
            for unit in group {
                let vowel = [fatha, kasra, damma].first { unit.has($0) }
                if vowel == nil, unit.marks.allSatisfy({ $0.value == maddah }),
                   let long = longVowel(unit.base, after: lastVowel) {
                    latin += long
                    lastVowel = nil
                    atStart = false
                    continue
                }
                // A word's opening hamza is not written in the spelling.
                if !(atStart && hamzas.contains(unit.base.value) && unit.base.value != 0x0622) {
                    latin += consonant(unit.base)
                }
                atStart = false
                if let vowel {
                    latin += vowel == fatha ? "a" : vowel == kasra ? "i" : "u"
                }
                lastVowel = vowel
            }
            var arabic = group.map(\.text).joined()
            if index > 0, let before = groups[index - 1].last, joinsForward(before) { arabic = "\u{0640}" + arabic }
            if index + 1 < groups.count, let last = group.last, joinsForward(last) { arabic += "\u{0640}" }
            beats.append(Beat(id: index, arabic: arabic, latin: latin))
        }
        return beats
    }
}

extension WordSimplifier.Change.Kind {
    var title: String {
        switch self {
        case .waslSilent: return String(localized: "A connecting alif after a prefix is never started on, so it is not read")
        case .stopTaa: return String(localized: "Stopping on it, the taa marbuuTah is read as h, with no vowel")
        case .stopTanweenFath: return String(localized: "Stopping on a tanween fath: a long aa, with no noon")
        case .stopTanween: return String(localized: "Stopping on a tanween: the vowel and its noon are dropped")
        case .stopVowel: return String(localized: "Stopping on it, the last vowel is dropped: a sukoon")
        case .stopSilah: return String(localized: "Stopping on it, the small waaw or yaa after the haa is not read")
        case .stopAlif: return String(localized: "The alif read only at a stop is read here")
        case .smallLetter: return String(localized: "Small letter written in full")
        case .shaddah: return String(localized: "Shaddah: the letter twice, the first with a sukoon")
        case .firstShaddah: return String(localized: "The shaddah on the first letter comes from the word before; on its own the word starts plain")
        case .tanween: return String(localized: "Tanween: the vowel, then a noon with a sukoon")
        case .silent: return String(localized: "Written but not read, so left out")
        case .sunLaam: return String(localized: "The laam of al- before a sun letter is not read")
        case .wasl: return String(localized: "Connecting alif written as a hamza with the vowel you start on. Reading on from the word before, it is not heard")
        case .taa: return String(localized: "Reading on, the taa marbuuTah is read as t, with its vowel")
        case .printMarks: return String(localized: "Sukoon as a circle, as in everyday print")
        }
    }
}

// MARK: - The word's letters

/// The letters of a tapped word, each in the shape it takes there, and what is worth knowing about them
/// (Abu, 2026-12-09: "explain taa marbutah if it's there ... say is it pronounced taa and haa", "say if it
/// is yaa or alif maqsuurah and break down بح shapes and whatnot").
enum WordLetterBreakdown {
    struct Letter: Identifiable, Hashable {
        enum Position { case alone, start, middle, end }
        let id: Int
        /// The letter with its marks, with tatweels where it joins, so it takes its shape in the word.
        let shown: String
        let name: String
        let position: Position
    }

    struct Fact: Identifiable, Hashable {
        enum Link { case baaHaa, laamAlif }
        let id: String
        /// The letter or letters it is about, as the word writes them.
        let letters: String
        let title: String
        let detail: String
        var link: Link? = nil
        /// The word cut where it is read, for a laam alif: ٱلۡ + ءَا + خِرَةِ.
        var pieces: [Piece] = []
    }

    /// One piece of a word as a laam alif fact cuts it (Abu, 2026-12-10: "الأرض is الـ أ رض While الأخرة
    /// is ال ءا خرة"): the word up to its laam, what the alif is read as, and the rest.
    struct Piece: Hashable {
        let text: String
        /// How the alif's piece sounds.
        var reading: String? = nil
        var isLit = false
        /// The word's letters it is cut from, by place, for their tajweed colors.
        var units: Range<Int> = 0..<0
    }

    private struct Unit {
        var base: Character
        var text: String
        var marks: Set<UInt32>
    }

    /// Joined only to the letter before (or to none).
    private static let rightJoining: Set<Character> = ["ا", "أ", "إ", "آ", "ٱ", "د", "ذ", "ر", "ز", "و", "ؤ", "ة"]
    private static let nonJoining: Set<Character> = ["ء"]
    private static let baaShaped: Set<Character> = ["ب", "ت", "ث", "ن", "ي", "ئ"]
    private static let haaShaped: Set<Character> = ["ج", "ح", "خ"]
    private static let alifs: Set<Character> = ["ا", "أ", "إ", "آ", "ٱ"]

    private static func units(of word: String) -> [Unit] {
        var out: [Unit] = []
        for character in word {
            guard let first = character.unicodeScalars.first else { continue }
            let value = first.value
            if value == 0x06DE || value == 0x06E9 || first.properties.isWhitespace { continue }
            let shown = String(String.UnicodeScalarView(character.unicodeScalars.filter {
                !(0x06D6...0x06DB).contains($0.value)
            }))
            let marks = Set(character.unicodeScalars.dropFirst().map(\.value))
            // A tatweel carrying marks, a small waw or yaa: part of the letter before.
            if value == 0x0640 || value == 0x06E5 || value == 0x06E6, !out.isEmpty {
                out[out.count - 1].text += shown
                out[out.count - 1].marks.formUnion(marks)
                continue
            }
            out.append(Unit(base: Character(first), text: shown, marks: marks))
        }
        return out
    }

    static func name(of letter: Character) -> String {
        // An Arabic or Urdu interface names the letter in Arabic (هَمزَة عَلَى أَلِف), as the alphabet pages
        // do; the 28 letters fall through to TajweedRuleCause, which does the same.
        if AppLanguage.isArabicScript, let special = otherArabicLetters.first(where: { $0.letter == String(letter) }) {
            return special.name
        }
        switch letter {
        case "أ": return "hamza on alif"
        case "إ": return "hamza under alif"
        case "آ": return "alif maddah"
        case "ٱ": return "hamzatul waSl"
        case "ء": return "hamza"
        case "ؤ": return "hamza on waaw"
        case "ئ": return "hamza on yaa"
        case "ى": return "alif maqSoorah"
        default: return TajweedRuleCause.name(of: letter)
        }
    }

    private static func joinsNext(_ units: [Unit], _ index: Int) -> Bool {
        let base = units[index].base
        guard !rightJoining.contains(base), !nonJoining.contains(base), index + 1 < units.count else { return false }
        return !nonJoining.contains(units[index + 1].base)
    }

    private static func joinsPrevious(_ units: [Unit], _ index: Int) -> Bool {
        index > 0 && !nonJoining.contains(units[index].base) && joinsNext(units, index - 1)
    }

    static func letters(of word: String) -> [Letter] {
        let units = Self.units(of: word)
        return units.indices.map { index in
            let before = joinsPrevious(units, index), after = joinsNext(units, index)
            let position: Letter.Position = before ? (after ? .middle : .end) : (after ? .start : .alone)
            let shown = (before ? "\u{0640}" : "") + units[index].text + (after ? "\u{0640}" : "")
            return Letter(id: index, shown: shown, name: name(of: units[index].base), position: position)
        }
    }

    /// The taa marbuuTah, every alif maqSoorah and a final yaa, the letters stacked over a haa, and laam
    /// alif. `endsAyah`: the word is the last of its ayah, where most stop.
    static func facts(of word: String, endsAyah: Bool) -> [Fact] {
        let units = Self.units(of: word)
        var facts: [Fact] = []
        let lastLetter = units.lastIndex { $0.base != "\u{0640}" }
        let tanweenFath: Set<UInt32> = [0x064B, 0x0657]
        let vowels: Set<UInt32> = [0x064E, 0x064F, 0x0650, 0x0651, 0x064B, 0x064C, 0x064D, 0x0657, 0x065E, 0x0656]

        for (index, unit) in units.enumerated() {
            let previous = index > 0 ? units[index - 1] : nil
            switch unit.base {
            case "ة":
                let tanween = !unit.marks.isDisjoint(with: [0x064B, 0x064C, 0x064D, 0x0657, 0x065E, 0x0656])
                var detail = tanween
                    ? String(localized: "Read as a t while you read on: -tan, -tin or -tun. Stop on it and it is read as an h, with no vowel.")
                    : String(localized: "Read as a t while you read on, with its vowel. Stop on it and it is read as an h, with no vowel.")
                if endsAyah {
                    detail += " " + String(localized: "This word ends the ayah, so stopping here, it is an h.")
                }
                facts.append(Fact(id: "taa\(index)", letters: unit.text, title: String(localized: "Taa MarbuuTah: t, or h at a Stop"), detail: detail))
            case "ى":
                let detail: String
                if unit.marks.contains(0x0670) {
                    detail = String(localized: "Shaped like a yaa with no dots, but it is an alif: the small alif on it says it is read as a long aa.")
                } else if let previous, !previous.marks.isDisjoint(with: tanweenFath) {
                    detail = String(localized: "It only carries the tanween before it. Reading on it is silent and you read -an; stop on the word and it is a long aa.")
                } else {
                    detail = String(localized: "Shaped like a yaa with no dots, but read as a long aa.")
                }
                facts.append(Fact(id: "maqsoorah\(index)", letters: unit.text, title: String(localized: "Alif MaqSoorah, Not a Yaa"), detail: detail))
            case "ي" where index == lastLetter:
                let detail: String
                if unit.marks.contains(0x0652) {
                    detail = String(localized: "The mushaf draws a word's last yaa without its two dots. This one is written but not read.")
                } else if unit.marks.contains(0x0653) {
                    detail = String(localized: "The mushaf draws a word's last yaa without its two dots. Here it is a long ii, held longer for the madd sign on it.")
                } else if !unit.marks.isDisjoint(with: vowels) {
                    detail = String(localized: "The mushaf draws a word's last yaa without its two dots. It carries a vowel here, so it is a y sound.")
                } else if unit.marks.contains(0x06E1) {
                    detail = String(localized: "The mushaf draws a word's last yaa without its two dots. With a sukoon after a fatha it is the soft ay of leen.")
                } else {
                    detail = String(localized: "The mushaf draws a word's last yaa without its two dots. With no vowel after a kasra it is a long ii, two counts.")
                }
                facts.append(Fact(id: "yaa\(index)", letters: unit.text, title: String(localized: "Yaa, Not an Alif MaqSoorah"), detail: detail))
            default:
                break
            }
            // A baa-shaped letter riding a jeem, Haa or khaa.
            if baaShaped.contains(unit.base), index + 1 < units.count, haaShaped.contains(units[index + 1].base),
               joinsNext(units, index) {
                let first = name(of: unit.base), second = name(of: units[index + 1].base)
                facts.append(Fact(
                    id: "stack\(index)", letters: "\(unit.text)\(units[index + 1].text)\u{0640}",
                    title: String(localized: "Two Letters, One Shape"),
                    detail: String(localized: "The \(first) sits on top of the \(second) here: in the mushaf's hand, a letter shaped like a baa rides above a jeem, Haa or khaa. Read the \(first) first, then the \(second)."),
                    link: .baaHaa))
            }
            // Laam and alif, always one shape: what its alif is doing here.
            if unit.base == "ل", index + 1 < units.count, alifs.contains(units[index + 1].base) {
                facts.append(laamAlifFact(units, at: index))
            }
        }
        return facts
    }

    /// The word cut where its letters stop joining: ٱلۡأَرۡضِ is ٱ, لۡأَ, رۡ, ضِ. A letter that never joins the
    /// next (an alif, daal, raa, waaw...) closes its piece.
    static func joinedPieces(of word: String) -> [String] {
        let units = Self.units(of: word)
        var pieces: [String] = []
        var current = ""
        for index in units.indices {
            current += units[index].text
            if !joinsNext(units, index) {
                pieces.append(current)
                current = ""
            }
        }
        if !current.isEmpty { pieces.append(current) }
        return pieces
    }

    /// A laam alif, said for what its alif does: a seat for a hamza (ٱلۡأَرۡضِ), a hamza AND a long alif
    /// on the one alif (ٱلۡأٓخِرَةِ, which the mushaf writes أٓ only after a laam), silent (لِٱبۡنِهِۦ), a
    /// tanween's carrier (مَثَلٗا), read only at a stop (ٱلرَّسُولَا۠), or the plain long aa. The pieces cut the
    /// word around it the way Abu wrote it out: ٱلۡ + أَ + رۡضِ, ٱلۡ + ءَا + خِرَةِ.
    private static func laamAlifFact(_ units: [Unit], at index: Int) -> Fact {
        let laam = units[index], alif = units[index + 1]
        let fatha: UInt32 = 0x064E, kasra: UInt32 = 0x0650, damma: UInt32 = 0x064F
        let marks = alif.marks
        func carries(_ values: UInt32...) -> Bool { !marks.isDisjoint(with: values) }

        var middle = alif.text
        let title: String, detail: String, reading: String?
        if alif.base == "ٱ" {
            title = String(localized: "Laam Alif: a Silent Alif")
            detail = String(localized: "This alif is a connecting alif, never read in the middle of speech: the laam's vowel runs straight on into the next letter.")
            reading = String(localized: "silent")
        } else if alif.base == "آ" || (alif.base == "أ" && carries(0x0653)) {
            // ءَا, written out as the reader hears it. The card draws no madd sign here, so its words name
            // none (Abu, 2026-12-20: "it says madd sign but we removed it so no more madd sign").
            middle = "\u{0621}\u{064E}\u{0627}"
            title = String(localized: "Laam Alif: a Hamza, Then a Long Alif")
            detail = String(localized: "Two letters on the one alif: ءَا, a hamza with a fatha and then a long alif, as قرآن is read قرءان. Read ʾaa, two counts (madd badal). Elsewhere the mushaf writes ءَا itself; a laam alif has room for one alif only, so the hamza sits on it.")
            reading = "\u{02BE}aa"
        } else if alif.base == "أ" || alif.base == "إ" {
            title = String(localized: "Laam Alif: the Alif Is a Seat")
            if carries(fatha) {
                detail = String(localized: "The alif only carries the hamza. Read the laam, then the hamza with its fatha, a short ʾa: one count, and the alif adds no length.")
                reading = "\u{02BE}a"
            } else if carries(kasra) {
                detail = String(localized: "The alif only carries the hamza, written under it. Read the laam, then the hamza with its kasra, a short ʾi: one count, and the alif adds no length.")
                reading = "\u{02BE}i"
            } else if carries(damma) {
                detail = String(localized: "The alif only carries the hamza. Read the laam, then the hamza with its damma, a short ʾu: one count, and the alif adds no length.")
                reading = "\u{02BE}u"
            } else if carries(0x06E1) {
                detail = String(localized: "The alif only carries the hamza, and the hamza has no vowel: the laam's vowel stops on a catch in the throat. The alif adds no length.")
                reading = "\u{02BE}"
            } else {
                detail = String(localized: "The alif only carries the hamza: read the hamza with its marks. The alif adds no length.")
                reading = nil
            }
        } else if carries(0x06E0) {
            title = String(localized: "Laam Alif: Read Only at a Stop")
            detail = String(localized: "The upright oval says this alif is read only when you stop on the word, a long aa. Reading on, it is silent and the laam keeps its short vowel.")
            reading = String(localized: "at a stop")
        } else if carries(0x0652, 0x06DF) {
            title = String(localized: "Laam Alif: the Alif Is Not Read")
            detail = String(localized: "The small circle says this alif is written but not read while you read on: the laam keeps its short vowel.")
            reading = String(localized: "silent")
        } else if !laam.marks.isDisjoint(with: [0x064B, 0x0657]) {
            title = String(localized: "Laam Alif: the Alif Holds the Tanween")
            detail = String(localized: "The alif only carries the tanween on the laam. Reading on it is silent and you read -lan; stop on the word and it is a long -laa.")
            reading = String(localized: "silent")
        } else if carries(0x0653) {
            title = String(localized: "Laam Alif, Held Long")
            detail = String(localized: "Two letters in one shape: read the laam with its fatha, then the alif draws it out. The madd sign on the alif says to hold it longer than two counts, because a hamza or a sukoon comes after it.")
            reading = "aa"
        } else {
            title = String(localized: "Laam Alif")
            detail = String(localized: "Two letters in one shape, لا: read the laam with its fatha, then the alif draws it out to a long laa. Before a word that starts with a connecting alif, as in وَلَا ٱلضَّآلِّينَ, the alif is dropped and the laam stays short.")
            reading = "aa"
        }

        let before = units[..<index].map(\.text).joined() + laam.text
        let after = units[(index + 2)...].map(\.text).joined()
        var pieces = [Piece(text: before, units: 0..<(index + 1)),
                      Piece(text: middle, reading: reading, isLit: true, units: (index + 1)..<(index + 2))]
        if !after.isEmpty { pieces.append(Piece(text: after, units: (index + 2)..<units.count)) }
        return Fact(id: "laamAlif\(index)", letters: "\(laam.text)\(alif.text)", title: title, detail: detail,
                    link: .laamAlif, pieces: pieces)
    }
}

extension WordLetterBreakdown.Letter.Position {
    var label: String {
        switch self {
        case .alone: return String(localized: "Alone")
        case .start: return String(localized: "Start")
        case .middle: return String(localized: "Middle")
        case .end: return String(localized: "End")
        }
    }
}

// MARK: - Views

/// The word card's LETTERS IN THIS WORD: each letter in the shape it takes in the word, right to left
/// as it is read, then the facts worth knowing about them.
struct WordLettersCard: View {
    private let settings = Settings.shared
    let word: String
    let endsAyah: Bool
    let fontName: String
    /// The word's letters and who paints them, for the colors of a word cut into pieces.
    var steps: TajweedWordSteps? = nil

    var body: some View {
        let letters = WordLetterBreakdown.letters(of: word)
        let facts = WordLetterBreakdown.facts(of: word, endsAyah: endsAyah)
        if !letters.isEmpty {
            StudyCard(title: String(localized: "LETTERS IN THIS WORD")) {
                VStack(alignment: .leading, spacing: 12) {
                    WrappingHStack(spacing: 6, lineSpacing: 6, alignment: .leading) {
                        ForEach(letters) { letter in
                            VStack(spacing: 1) {
                                Text(letter.shown)
                                    .font(Font.arabic(fontName, size: 26))
                                    .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                                    .frame(minWidth: 40, minHeight: 40)
                                Text(letter.name)
                                    .font(.caption2.weight(.medium))
                                    .lineLimit(1)
                                Text(letter.position.label)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.secondary.opacity(0.1)))
                            .environment(\.layoutDirection, .leftToRight)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    // Right to left, as the word is read.
                    .environment(\.layoutDirection, .rightToLeft)
                    .frame(maxWidth: .infinity, alignment: .trailing)

                    piecesRow(letters)

                    ForEach(facts) { fact in
                        factRow(fact)
                    }
                }
            }
        }
    }

    /// The pieces the word is written in, and what the tiles' Start, Middle and End mean (Abu, 2026-12-10,
    /// on ٱلۡأَرۡضِ: "what it means to be in the middle compared to at the end"): the hamza seat there is
    /// labelled End in the middle of the word, because an alif closes its piece.
    @ViewBuilder
    private func piecesRow(_ letters: [WordLetterBreakdown.Letter]) -> some View {
        let pieces = WordLetterBreakdown.joinedPieces(of: word)
        if pieces.count > 1 {
            let lastIndex = letters.count - 1
            // A label that could be read as a place in the word and is not one.
            let misleading = letters.contains { letter in
                (letter.position == .end || letter.position == .alone) && letter.id != lastIndex
                    || letter.position == .start && letter.id != 0
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "puzzlepiece")
                        .accessibilityHidden(true)
                    Text(String(localized: "WRITTEN IN \("\(pieces.count)".localizedDigits) PIECES"))
                        .tracking(AppLanguage.letterSpacing(0.5))
                }
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)

                WrappingHStack(spacing: 6, lineSpacing: 6, alignment: .leading) {
                    ForEach(Array(pieces.enumerated()), id: \.offset) { _, piece in
                        Text(piece)
                            .font(Font.arabic(fontName, size: 22))
                            .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 36)
                            .background(Capsule().fill(settings.accentColor.color.opacity(0.10)))
                    }
                }
                .environment(\.layoutDirection, .rightToLeft)
                .frame(maxWidth: .infinity, alignment: .trailing)

                if misleading {
                    Text("Start, middle and end are each letter's joined shape, not its place in the word. A letter that never joins the next one, like an alif, closes its piece, and the letter after it starts a new one.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder
    private func factRow(_ fact: WordLetterBreakdown.Fact) -> some View {
        let row = HStack(alignment: .top, spacing: 12) {
            Text(fact.letters)
                .font(Font.arabic(fontName, size: 24))
                .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                .frame(minWidth: 44)
                .padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(settings.accentColor.color.opacity(fact.pieces.isEmpty ? 0.08 : 0.14)))
            VStack(alignment: .leading, spacing: 2) {
                Text(fact.title)
                    .font(.subheadline.weight(.medium))
                QuotedArabicText(fact.detail, .caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if !fact.pieces.isEmpty {
                    WordPiecesSplit(pieces: fact.pieces, fontName: fontName, steps: steps)
                        .padding(.top, 6)
                }
            }
            Spacer(minLength: 0)
            if fact.link != nil {
                Image(systemName: "chevron.forward")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .accessibilityElement(children: .combine)
        switch fact.link {
        case .baaHaa:
            NavigationLink { BaaHaaShapesView() } label: { row.contentShape(Rectangle()) }
                .buttonStyle(.plain)
        case .laamAlif:
            NavigationLink { LaamAlifShapesView() } label: { row.contentShape(Rectangle()) }
                .buttonStyle(.plain)
        case nil:
            row
        }
    }
}

/// A word cut where it is read around its laam alif, ٱلۡ + ءَا + خِرَةِ, right to left, the alif's piece in a
/// tinted box with its sound under it, and every letter in its tajweed color (Abu, 2026-12-20: "Also give it
/// tajweed coloring too"). Shared by the letters card and the letter by letter walkthrough.
struct WordPiecesSplit: View {
    private let settings = Settings.shared
    let pieces: [WordLetterBreakdown.Piece]
    let fontName: String
    /// Who paints each letter; nil leaves them plain.
    var steps: TajweedWordSteps? = nil

    /// A piece in the colors the reader paints its letters in. A letter keeps only its own color here, not
    /// the one it shares while a laam and its alif are drawn as one glyph.
    private func colored(_ piece: WordLetterBreakdown.Piece) -> Text {
        // ءَا, written out for أٓ: the hamza plain, the madd's color on the alif alone (Abu, 2026-12-13:
        // "don't color the Hamza only the Alif").
        if piece.isLit, piece.text.unicodeScalars.first?.value == 0x0621, let alif = piece.text.last {
            return Text(verbatim: String(piece.text.dropLast()))
                + Text(verbatim: String(alif)).foregroundColor(TajweedLegendCategory.maddNatural.color)
        }
        guard let steps, piece.units.upperBound <= steps.letters.count,
              steps.painters.count == steps.word.utf16.count else { return Text(verbatim: piece.text) }
        let letters = steps.letters[piece.units]
        guard letters.map(\.text).joined() == piece.text else { return Text(verbatim: piece.text) }
        let word = steps.word as NSString
        let text = NSMutableAttributedString()
        for slot in letters.flatMap(\.range) where !(0x06D6...0x06DB).contains(word.character(at: slot)) {
            let color = steps.painters[slot].map { UIColor($0.color) } ?? .label
            text.append(NSAttributedString(string: word.substring(with: NSRange(location: slot, length: 1)),
                                           attributes: [.foregroundColor: color]))
        }
        return Text(AttributedString(text))
    }

    var body: some View {
        let accent = settings.accentColor.color
        HStack(alignment: .top, spacing: 5) {
            ForEach(Array(pieces.enumerated()), id: \.offset) { index, piece in
                if index > 0 {
                    Text("+")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                        .frame(minHeight: 36)
                        .accessibilityHidden(true)
                }
                VStack(spacing: 2) {
                    colored(piece)
                        .font(Font.arabic(fontName, size: 22))
                        .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 8)
                        .frame(minHeight: 36)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(piece.isLit ? accent.opacity(0.16) : Color.secondary.opacity(0.10)))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(piece.isLit ? accent.opacity(0.5) : .clear, lineWidth: 1))
                    if let reading = piece.reading {
                        Text(reading)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(accent)
                    }
                }
                .environment(\.layoutDirection, .leftToRight)
            }
        }
        // Right to left, as the word is read.
        .environment(\.layoutDirection, .rightToLeft)
        .accessibilityElement(children: .combine)
    }
}

/// The word card's Simple page: the word rewritten the way it is read, kept going and stopped on, sounded
/// out a beat at a time, with the switches that set how far, and what was changed.
struct WordSimplePage: View {
    private let settings = Settings.shared
    let word: String
    let transliteration: String?
    /// The reader's Quran face.
    let fontName: String
    /// The vowel the word's opening connecting alif is started with (`WaslSignStore.startVowel`); nil: no
    /// connecting alif, or no single vowel to give.
    var startVowel: UInt32? = nil

    @AppStorage("wordSimpleSmallLetters") private var smallLetters = true
    @AppStorage("wordSimpleShaddah") private var shaddah = true
    @AppStorage("wordSimpleTanween") private var tanween = true
    @AppStorage("wordSimpleSilent") private var silent = true
    @AppStorage("wordSimpleWasl") private var waslAlif = true
    @AppStorage("wordSimplePrintMarks") private var printMarks = false

    private var options: WordSimplifier.Options {
        WordSimplifier.Options(smallLetters: smallLetters, shaddah: shaddah, tanween: tanween, silent: silent,
                               waslAlif: waslAlif, printMarks: printMarks)
    }

    private var accent: Color { settings.accentColor.color }

    /// The Hafs face writes a word's last yaa without dots; the simple word is written as print writes
    /// it, so it takes the same face with the dots (`UthmaniProse.ttf`). Any other face as it is.
    private var simpleFontName: String {
        fontName == Settings.hafsUthmaniFontName
            ? Settings.drawableArabicFontName(Settings.hafsUthmaniProseFontName)
            : fontName
    }

    /// One way the word is read, its difference from reading on lit.
    private struct Form: Identifiable {
        let id: String
        let label: String
        let caption: String
        let text: AttributedString
    }

    var body: some View {
        let keepGoing = WordSimplifier.simplify(word, options: options, context: .keepGoing(startVowel))
        let stopped = WordSimplifier.simplify(word, options: options, context: .stop(startVowel))
        let forms = self.forms(keepGoing: keepGoing, stopped: stopped)
        var seen = Set<String>()
        let changes = ([keepGoing.changes, stopped.changes].flatMap { $0 })
            .filter { seen.insert($0.id).inserted }
            .sorted { $0.kind.rawValue < $1.kind.rawValue }
        let beats = WordSimplifier.beats(word, startVowel: startVowel)

        VStack(alignment: .leading, spacing: 14) {
            StudyCard(title: String(localized: "THE WORD, SIMPLIFIED")) {
                VStack(spacing: 10) {
                    if forms.count == 1, let only = forms.first {
                        Text(only.text)
                            .font(Font.arabic(simpleFontName, size: CGFloat(settings.fontArabicSize) + 14))
                            .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .textSelection(.enabled)
                    } else {
                        ViewThatFits(in: .horizontal) {
                            // Both columns as tall as the taller, whichever caption wraps.
                            HStack(alignment: .top, spacing: 8) {
                                ForEach(forms) { formColumn($0) }
                            }
                            .fixedSize(horizontal: false, vertical: true)
                            VStack(spacing: 8) {
                                ForEach(forms) { formColumn($0) }
                            }
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    HStack(spacing: 10) {
                        Text(word)
                            .font(Font.arabic(fontName, size: 22))
                            .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                            .foregroundStyle(.secondary)
                        if let transliteration, !transliteration.isEmpty {
                            Text(transliteration)
                                .font(.subheadline.italic())
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    Text("As the mushaf writes it, and how it sounds")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                .accessibilityElement(children: .combine)
            }

            if beats.count > 1 {
                StudyCard(title: String(localized: "SOUND IT OUT")) {
                    VStack(alignment: .leading, spacing: 10) {
                        WrappingHStack(spacing: 6, lineSpacing: 6, alignment: .leading) {
                            ForEach(beats) { beat in
                                VStack(spacing: 2) {
                                    Text(beat.arabic)
                                        .font(Font.arabic(simpleFontName, size: 26))
                                        .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                                        .frame(minWidth: 40, minHeight: 40)
                                    Text(beat.latin)
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(accent.opacity(0.10)))
                                .environment(\.layoutDirection, .leftToRight)
                                .accessibilityElement(children: .combine)
                            }
                        }
                        // Right to left, as the word is read.
                        .environment(\.layoutDirection, .rightToLeft)
                        .frame(maxWidth: .infinity, alignment: .trailing)

                        Text(beats.map(\.latin).joined(separator: " · "))
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity)
                        Text("The word on its own, started on and stopped on, a beat at a time: each beat opens on a letter with a vowel.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if !changes.isEmpty {
                StudyCard(title: String(localized: "WHAT CHANGED")) {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(changes) { change in
                            changeRow(change)
                        }
                    }
                }
            }

            StudyCard(title: String(localized: "HOW SIMPLE")) {
                VStack(alignment: .leading, spacing: 4) {
                    SettingsToggle(String(localized: "Small letters in full"),
                                   caption: String(localized: "A small alif, waaw or yaa written as a full letter"),
                                   isOn: $smallLetters)
                    SettingsToggle(String(localized: "Shaddah as two letters"),
                                   caption: "\u{200E}" + String(localized: "رَبِّ written رَبۡبِ"), isOn: $shaddah)
                    SettingsToggle(String(localized: "Tanween as a noon"),
                                   caption: "\u{200E}" + String(localized: "بٌ written بُنۡ"), isOn: $tanween)
                    SettingsToggle(String(localized: "Leave out silent letters"),
                                   caption: String(localized: "Letters written but not read, and the laam before a sun letter"),
                                   isOn: $silent)
                    SettingsToggle(String(localized: "Connecting alif as a hamza"),
                                   caption: String(localized: "Written as a hamza with the vowel you start the word on"), isOn: $waslAlif)
                    SettingsToggle(String(localized: "Everyday print marks"),
                                   caption: String(localized: "A round sukoon and the usual tanween, as books print them"),
                                   isOn: $printMarks)
                }
            }
        }
    }

    /// Keep Going, and Stop Here when stopping changes the word.
    private func forms(keepGoing: WordSimplifier.Result, stopped: WordSimplifier.Result) -> [Form] {
        let hasTaa = word.unicodeScalars.contains { $0 == "\u{0629}" }
        var forms: [Form] = []
        let stops = stopped.text != keepGoing.text
        forms.append(Form(
            id: "keepGoing", label: String(localized: "Keep Going"),
            caption: hasTaa ? String(localized: "Taa marbuuTah read as t") : String(localized: "Reading on to the next word"),
            text: stops ? lit(keepGoing.text, against: stopped.text) : AttributedString(keepGoing.text)))
        if stops {
            let caption: String
            if hasTaa {
                caption = String(localized: "Taa marbuuTah read as h")
            } else if stopped.changes.contains(where: { $0.kind == .stopTanweenFath }) {
                caption = String(localized: "The tanween read as a long aa")
            } else if stopped.changes.contains(where: { $0.kind == .stopTanween }) {
                caption = String(localized: "The tanween dropped")
            } else {
                caption = String(localized: "The last vowel dropped")
            }
            forms.append(Form(id: "stop", label: String(localized: "Stop Here"), caption: caption,
                              text: lit(stopped.text, against: keepGoing.text)))
        }
        return forms
    }

    /// `text` with what differs from `other` in the accent, whole letters at a time.
    private func lit(_ text: String, against other: String) -> AttributedString {
        let a = Array(text), b = Array(other)
        var prefix = 0
        while prefix < a.count, prefix < b.count, a[prefix] == b[prefix] { prefix += 1 }
        var suffix = 0
        while suffix < a.count - prefix, suffix < b.count - prefix, a[a.count - 1 - suffix] == b[b.count - 1 - suffix] {
            suffix += 1
        }
        var out = AttributedString(String(a[..<prefix]))
        var middle = AttributedString(String(a[prefix..<(a.count - suffix)]))
        middle.foregroundColor = accent
        out += middle
        out += AttributedString(String(a[(a.count - suffix)...]))
        return out
    }

    private func formColumn(_ form: Form) -> some View {
        VStack(spacing: 4) {
            Text(form.label.uppercased())
                .font(.caption2.weight(.semibold))
                .tracking(AppLanguage.letterSpacing(0.5))
                .foregroundStyle(.secondary)
            Text(form.text)
                .font(Font.arabic(simpleFontName, size: CGFloat(settings.fontArabicSize) + 6))
                .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
                .lineLimit(1)
                .fixedSize()
                .textSelection(.enabled)
            QuotedArabicText(form.caption, .caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                // The caption wraps to the column: it does not decide whether the columns fit side by side.
                .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.vertical, 10)
        .padding(.horizontal, 6)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondary.opacity(0.08)))
    }

    private func changeRow(_ change: WordSimplifier.Change) -> some View {
        HStack(alignment: .center, spacing: 10) {
            HStack(spacing: 6) {
                if change.after.isEmpty {
                    Text("left out")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    chip(change.after, font: simpleFontName, highlighted: true)
                }
                Image(systemName: "arrow.left")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
                chip(change.before, font: fontName, highlighted: false)
            }
            .fixedSize(horizontal: false, vertical: true)
            .environment(\.layoutDirection, .leftToRight)
            QuotedArabicText(change.kind.title, .caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private func chip(_ text: String, font: String, highlighted: Bool) -> some View {
        Text(text)
            .font(Font.arabic(font, size: 20))
            .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
            .padding(.horizontal, 8)
            .padding(.vertical, 1)
            // Two fonts with lines of their own heights: the pair share the taller one's.
            .frame(maxHeight: .infinity)
            .background(Capsule().fill((highlighted ? settings.accentColor.color : Color.secondary).opacity(0.13)))
    }
}
#endif
