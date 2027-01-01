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
        /// A taa marbuuTah read on, written as the t it is read as.
        var taa = true
        /// A letter that merges into the one after it, or a noon turned into a meem, written as it is read.
        var merged = true

        /// The word as the mushaf writes it: only its pause signs go, and what a stop drops.
        static let asWritten = Options(smallLetters: false, shaddah: false, tanween: false, silent: false,
                                       waslAlif: false, printMarks: false, taa: false, merged: false)

        /// The word card's own switches (How Simple), for a page that respells words and has none of its own:
        /// one choice of how simple, everywhere.
        static var chosen: Options {
            let defaults = UserDefaults.standard
            func isOn(_ key: String, _ fallback: Bool) -> Bool { defaults.object(forKey: key) as? Bool ?? fallback }
            return Options(smallLetters: isOn("wordSimpleSmallLetters", true), shaddah: isOn("wordSimpleShaddah", true),
                           tanween: isOn("wordSimpleTanween", true), silent: isOn("wordSimpleSilent", true),
                           waslAlif: isOn("wordSimpleWasl", true), printMarks: isOn("wordSimplePrintMarks", false),
                           merged: isOn("wordSimpleMerged", true))
        }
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
        /// The word read into, which settles how this one ends (Abu, 2026-12-21: "if a vowel letter then a
        /// hamzatul wasl it's no longer silent right make sure to take all those factors in account"): the
        /// yaa of فِي is not read before ٱلۡأَرۡضِ and is a long vowel at a stop. Nil: not known, and the end
        /// is left as written.
        var next: String? = nil
        /// How the word is come to, when it is the one read into; nil: on its own, or started on.
        var entry: Entry? = nil

        enum Entry {
            /// Its connecting alif, if it opens on one, is not heard.
            case joined
            /// And the word before has merged into its first letter, whose shaddah that is.
            case merged
        }

        static func keepGoing(_ vowel: UInt32? = nil, into next: String? = nil) -> Context {
            Context(waslVowel: vowel, next: next)
        }
        static func stop(_ vowel: UInt32? = nil) -> Context { Context(waslVowel: vowel, stopping: true) }
        static func readInto(_ entry: Entry) -> Context { Context(entry: entry) }
    }

    struct Change: Hashable, Identifiable {
        enum Kind: Int, CaseIterable {
            case wasl, waslSilent, smallLetter, hamzaAlif, shaddah, firstShaddah, tanween, silent, sunLaam, taa
            case longDropped, tanweenWasl, tanweenMerge, tanweenMeem, merge, mergedInside, noonMeem
            case stopTaa, stopTanweenFath, stopTanween, stopVowel, stopSilah, stopAlif, stopMadd, stopClear
            case stopLongVowel, stopYaa, printMarks
        }
        let kind: Kind
        let before: String
        let after: String
        /// Where the letter stands in the word as written: the changes are listed in the order the word is
        /// read (Abu, 2026-12-21: "shouldn't the laam come before the sa?"; they were grouped by kind).
        var place = 0
        var id: String { "\(kind.rawValue)|\(before)|\(after)" }

        static func readingOrder(_ a: Change, _ b: Change) -> Bool {
            a.place != b.place ? a.place < b.place : a.kind.rawValue < b.kind.rawValue
        }
    }

    /// What a written sign of the result stands for in the word it came from, for its tajweed color: the
    /// reader paints the word as the mushaf writes it, and each sign here wears what its source wears.
    struct Origin: Hashable {
        enum Takes: Hashable {
            /// The source's rule, whatever it is.
            case any
            /// The letter under a tanween written out: its own rules, not the noon's (that has its own letter).
            case letterOnly
            /// The noon of a tanween written out: only what is done to a noon.
            case noonOnly
            /// A first letter whose doubling came from the word before: only how heavy it is.
            case weightOnly
            /// A long vowel only a stop makes: the aa of a tanween fath with no alif to it, the uu of هُوَ.
            case longVowel
            /// A letter read as the one it merges into: no longer a silent letter.
            case sounded
        }
        /// UTF-16 offset in the source word.
        let slot: Int
        var takes: Takes = .any

        /// The rule this sign wears, out of who paints each UTF-16 unit of the source word
        /// (`TajweedStore.wordPainters`). `longVowel` is the rule of a plain long vowel, nil when it is switched
        /// off.
        func rule(in painters: [TajweedWordRule?], longVowel: TajweedWordRule?) -> TajweedWordRule? {
            guard painters.indices.contains(slot) else { return nil }
            if takes == .longVowel { return longVowel }
            guard let rule = painters[slot] else { return nil }
            switch takes {
            case .any: return rule
            case .letterOnly: return Self.noonRules.contains(rule.category) ? nil : rule
            case .noonOnly: return Self.noonRules.contains(rule.category) ? rule : nil
            case .weightOnly: return rule.category == .tafkhim ? rule : nil
            case .longVowel: return longVowel
            case .sounded: return rule.category == .droppedLetter ? nil : rule
            }
        }

        private static let noonRules: Set<TajweedLegendCategory> =
            [.idghamGhunnah, .idghamBilaGhunnah, .generalGhunnah, .ikhfaaLight, .ikhfaaHeavy, .iqlaab]
    }

    struct Result: Equatable {
        let text: String
        let changes: [Change]
        /// One for each UTF-16 unit of `text`; nil is a sign with nothing behind it (the hamza a word is
        /// started on).
        var origins: [Origin?] = []
    }

    private struct Sign {
        var scalar: UnicodeScalar
        var origin: Origin?
        var value: UInt32 { scalar.value }
    }

    private struct Unit {
        var base: UnicodeScalar
        var origin: Origin?
        var marks: [Sign]
        /// The word's first letter as written, before anything is left out.
        var leading = false
        /// Where it stands in the word as written.
        var place = 0
        var text: String { String(String.UnicodeScalarView([base] + marks.map(\.scalar))) }
        func has(_ scalars: UInt32...) -> Bool { marks.contains { scalars.contains($0.value) } }
        func origin(of scalars: UInt32...) -> Origin? { marks.first { scalars.contains($0.value) }?.origin }
        mutating func remove(_ scalars: UInt32...) { marks.removeAll { scalars.contains($0.value) } }
        /// Adds a mark that goes with the letter.
        mutating func add(_ value: UInt32) { marks.append(Sign(scalar: WordSimplifier.scalar(value), origin: origin)) }
        mutating func take(_ takes: Origin.Takes) {
            origin?.takes = takes
            for index in marks.indices { marks[index].origin?.takes = takes }
        }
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
    /// The dot under the raa of مَجۡر۪ىٰهَا (11:41), its aa leaning to an ee.
    private static let imaalah: UInt32 = 0x06EA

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
        var slot = 0
        for scalar in word.unicodeScalars {
            let value = scalar.value
            let origin = Origin(slot: slot)
            slot += UTF16.width(scalar)
            // U+06E4 is the line over the words of a sajdah.
            if (0x06D6...0x06DB).contains(value) || value == 0x06DE || value == 0x06E4 || value == 0x06E9
                || value == 0x200E || value == 0x200F {
                continue
            }
            if isMark(scalar), !out.isEmpty {
                out[out.count - 1].marks.append(Sign(scalar: scalar, origin: origin))
            } else if !scalar.properties.isWhitespace {
                out.append(Unit(base: scalar, origin: origin, marks: [], leading: out.isEmpty, place: origin.slot))
            }
        }
        return out
    }

    private static func isLetter(_ unit: Unit) -> Bool {
        unit.base.value != tatweel && unit.base.properties.generalCategory == .otherLetter
    }

    private static let longLetters: Set<UInt32> = [0x0627, 0x0648, 0x064A, 0x0649]

    private static func hasTanween(_ unit: Unit) -> Bool {
        unit.has(fathatan, dammatan, kasratan, openFathatan, openDammatan, openKasratan)
            // Written as a vowel and a small meem before a baa (سَمِيعُۢ, عَوَانُۢ). A noon with no vowel under that
            // meem is the noon itself (مِنۢ).
            || (unit.has(smallHighMeem, smallLowMeem) && unit.has(fatha, damma, kasra))
    }

    /// The letters that open a surah (طه, الٓر) carry no vowels at all, and follow none of the rules below.
    private static func isVoweled(_ units: [Unit]) -> Bool {
        units.contains { $0.has(fatha, damma, kasra, shadda, sukoon) || hasTanween($0) }
    }

    /// The last letter that is read: a letter written but never read is passed over, the alif read only at a
    /// stop (أَنَا۠) is not.
    private static func lastRead(_ units: [Unit]) -> Int? {
        units.lastIndex { isLetter($0) && !$0.has(silentMark, roundZero) }
    }

    /// What reading on does to the end of a word, by the letter that opens the next one.
    private enum Reach: Equatable {
        /// A connecting alif: a long vowel before it is dropped, and a tanween's noon takes a kasra.
        case wasl
        /// The last consonant, or a tanween's noon, is read as this letter.
        case merge(UnicodeScalar)
        /// A noon before a baa is read as a meem.
        case meem
    }

    /// Read off the mushaf's own spelling, which marks it: a letter that merges is left bare, a tanween that
    /// merges is staggered, and a small meem stands for the noon that turns into one.
    private static func reach(_ units: [Unit], into next: String?) -> Reach? {
        guard let next, let opening = Self.units(of: next).first(where: isLetter), isVoweled(units),
              let last = lastRead(units) else { return nil }
        if opening.base.value == wasl { return .wasl }
        var unit = units[last]
        let carriesTanween = longLetters.contains(unit.base.value) && unit.marks.isEmpty && last > 0 && hasTanween(units[last - 1])
        if carriesTanween { unit = units[last - 1] }
        let merging: Set<UInt32> = [0x0631, 0x0644, 0x0645, 0x0646, 0x0648, 0x064A]
        if hasTanween(unit) {
            if unit.has(smallHighMeem, smallLowMeem) { return .meem }
            guard unit.has(openFathatan, openDammatan, openKasratan), merging.contains(opening.base.value),
                  opening.base != "ن" else { return nil }
            return .merge(opening.base)
        }
        if unit.base == "ن", unit.marks.count == 1, unit.has(smallHighMeem) { return .meem }
        guard unit.marks.isEmpty else { return nil }
        if unit.base == "ن" { return merging.contains(opening.base.value) ? .merge(opening.base) : nil }
        // A bare waaw after a fatha is a letter (عَصَواْ وَّكَانُواْ); any other bare alif, waaw or yaa is a long
        // vowel.
        if longLetters.contains(unit.base.value), !isSoft(units, last) { return nil }
        return opening.has(shadda) || opening.base == unit.base ? .merge(opening.base) : nil
    }

    /// A waaw or yaa after a fatha: a letter of its own, not the vowel's length.
    private static func isSoft(_ units: [Unit], _ index: Int) -> Bool {
        guard units[index].base == "و" || units[index].base == "ي", index > 0 else { return false }
        return units[index - 1].has(fatha) && !units[index - 1].has(dagger)
    }

    /// The word written the way it is read where `context` puts it: by default read on, the next word
    /// following.
    static func simplify(_ word: String, options: Options, context: Context = .keepGoing()) -> Result {
        var units = Self.units(of: word)
        var changes: [Change] = []
        func note(_ kind: Change.Kind, _ before: String, _ after: String, _ place: Int) {
            let change = Change(kind: kind, before: before, after: after, place: place)
            if !changes.contains(where: { $0.id == change.id }) { changes.append(change) }
        }

        if context.stopping { stop(&units, note: note) }
        let reach = context.stopping ? nil : Self.reach(units, into: context.next)

        // Reading on: a long vowel is dropped before a connecting alif, since two letters with no vowel would
        // meet (فِي ٱلۡأَرۡضِ).
        if options.silent, reach == .wasl, let last = lastRead(units), longLetters.contains(units[last].base.value),
           !units[last].has(fatha, damma, kasra, sukoon, shadda, uprightZero), !isSoft(units, last),
           last == 0 || !hasTanween(units[last - 1]) {
            note(.longDropped, units[last].text, "", units[last].place)
            units.remove(at: last)
        }

        if options.merged {
            // The last consonant, read as the letter it merges into (مِن رَّبِّهِمۡ, قَد تَّبَيَّنَ).
            if case .merge(let letter) = reach, let last = lastRead(units), units[last].marks.isEmpty, last == 0 || !hasTanween(units[last - 1]) {
                let before = units[last].text
                if units[last].base != "ن" { units[last].take(.sounded) }
                units[last].base = letter
                units[last].add(sukoon)
                note(.merge, before, units[last].text, units[last].place)
            }
            // A noon before a baa, read as a meem: at the word's end only while reading on (`stop` has taken
            // its small meem away), inside the word always (أَنۢبِئۡهُم).
            for index in units.indices where units[index].base == "ن" && units[index].has(smallHighMeem)
                && !units[index].has(fatha, damma, kasra, shadda) {
                let before = units[index].text
                units[index].base = "م"
                units[index].remove(smallHighMeem)
                units[index].add(sukoon)
                note(.noonMeem, before, units[index].text, units[index].place)
            }
        }

        // The connecting alif the word opens on, as a hamza with the vowel it is started with.
        if options.waslAlif, let vowel = context.waslVowel, let index = units.firstIndex(where: \.leading),
           units[index].base.value == wasl {
            let before = units[index].text
            // Heard here and only here, so it has no color of its own to bring along.
            units[index].base = vowel == kasra ? "\u{0625}" : "\u{0623}"
            units[index].origin = nil
            units[index].marks = [Sign(scalar: scalar(vowel), origin: nil)]
            note(.wasl, before, units[index].text, units[index].place)
        }

        // Letters that are not read.
        if options.silent {
            var kept: [Unit] = []
            for (index, unit) in units.enumerated() {
                // A connecting alif after a prefix (وَٱلصَّلَوٰةِ) is never started on, so never heard.
                if unit.base.value == wasl, !unit.leading || context.entry != nil {
                    note(.waslSilent, unit.text, "", unit.place)
                    continue
                }
                if unit.has(silentMark, roundZero, uprightZero) {
                    note(.silent, unit.text, "", unit.place)
                    continue
                }
                // The laam of al- before a sun letter: bare, and the letter after it doubled.
                if unit.base == "ل", unit.marks.isEmpty, index > 0, index + 1 < units.count, units[index + 1].has(shadda) {
                    note(.sunLaam, unit.text, "", unit.place)
                    continue
                }
                // Another letter merged into the one after it (أَرَدتُّمۡ, نَخۡلُقكُّم): bare, and the next doubled.
                if unit.marks.isEmpty, isLetter(unit), index > 0, !longLetters.contains(unit.base.value), unit.base.value != wasl,
                   index + 1 < units.count, units[index + 1].has(shadda) {
                    note(.mergedInside, unit.text, "", unit.place)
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
                // فَٱدَّٰرَٰءۡتُمۡ (2:72): this small alif only seats the hamza after it (رَأۡ), since no long vowel comes
                // before a hamza with a sukoon inside a word.
                if index > 0, unit.base == "ء", unit.has(sukoon), units[index - 1].has(dagger),
                   units[(index + 1)...].contains(where: isLetter) {
                    unit.base = "أ"
                    note(.smallLetter, "\u{0640}\u{0670}" + original.text, unit.text, unit.place)
                    out[out.count - 1].remove(dagger)
                    if out[out.count - 1].base == "ا", out[out.count - 1].marks.isEmpty { out.removeLast() }
                    out.append(unit)
                    continue
                }
                let isLast = !units[(index + 1)...].contains(where: isLetter)
                switch unit.base.value {
                case smallWaw:
                    unit.base = "و"
                    note(.smallLetter, original.text, unit.text, unit.place)
                    out.append(unit)
                    continue
                case smallYaa:
                    unit.base = "ي"
                    note(.smallLetter, original.text, unit.text, unit.place)
                    out.append(unit)
                    continue
                case tatweel:
                    if unit.has(dagger), unit.has(0x0654), unit.has(fatha) {
                        // ٱلۡـَٰٔنَ: a hamza on the line with its fatha, and the small alif after it.
                        var hamza = Unit(base: "ء", origin: unit.origin(of: 0x0654), marks: [], place: unit.place)
                        hamza.add(fatha)
                        let alif = Unit(base: "ا", origin: unit.origin(of: dagger), marks: [], place: unit.place)
                        note(.smallLetter, original.text, hamza.text + alif.text, unit.place)
                        out.append(hamza)
                        out.append(alif)
                    } else if unit.has(dagger) {
                        unit.base = "ا"
                        unit.origin = unit.origin(of: dagger)
                        unit.remove(dagger)
                        note(.smallLetter, original.text, unit.text, unit.place)
                        out.append(unit)
                    } else if unit.has(smallHighYaa) {
                        unit.base = "ي"
                        unit.origin = unit.origin(of: smallHighYaa)
                        unit.remove(smallHighYaa)
                        note(.smallLetter, original.text, unit.text, unit.place)
                        out.append(unit)
                    } else if unit.has(smallHighNoon) {
                        // نُـۨجِي (21:88).
                        unit.base = "ن"
                        unit.origin = unit.origin(of: smallHighNoon)
                        unit.remove(smallHighNoon)
                        unit.add(sukoon)
                        note(.smallLetter, original.text, unit.text, unit.place)
                        out.append(unit)
                    } else if index > 0, unit.has(0x0654), unit.has(damma), units[index - 1].has(damma) {
                        // لِيَسُـُٔواْ (17:7): read with a long uu before the hamza, which prints of the mushaf add as a small
                        // waaw and this text leaves out.
                        // The tatweel's own color is that waaw's (`TajweedStore`).
                        let waaw = Unit(base: "و", origin: unit.origin, marks: [Sign(scalar: scalar(maddah), origin: unit.origin)], place: unit.place)
                        unit.base = "ء"
                        unit.origin = unit.origin(of: 0x0654)
                        unit.remove(0x0654)
                        note(.smallLetter, original.text, waaw.text + unit.text, unit.place)
                        out.append(waaw)
                        out.append(unit)
                    } else if !unit.marks.isEmpty {
                        out.append(unit)
                    }
                    // A bare tatweel only stretches the line.
                    continue
                case 0x0623 where unit.has(maddah) && !unit.has(fatha, damma, kasra):
                    // ٱلۡأٓخِرَةِ: a laam alif has room for one alif, so the mushaf writes ءَا on it (277 places).
                    let stretch = unit.marks.filter { $0.value != maddah }
                    var hamza = Unit(base: "ء", origin: unit.origin, marks: [], leading: unit.leading, place: unit.place)
                    hamza.add(fatha)
                    hamza.take(.weightOnly)
                    let alif = Unit(base: "ا", origin: unit.origin, marks: stretch, place: unit.place)
                    note(.hamzaAlif, original.text, hamza.text + alif.text, unit.place)
                    out.append(hamza)
                    out.append(alif)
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
                        unit.origin = unit.origin(of: dagger)
                        unit.remove(dagger)
                        note(.smallLetter, original.text, unit.text, unit.place)
                        out.append(unit)
                    } else if unit.base == "ى" {
                        // عَلَىٰ keeps its alif maqSoorah at the end of a word, as print does; inside
                        // one (هَدَىٰهُمۡ) it is a plain alif.
                        unit.origin = unit.origin(of: dagger)
                        unit.remove(dagger)
                        if !isLast { unit.base = "ا" }
                        note(.smallLetter, original.text, unit.text, unit.place)
                        out.append(unit)
                    } else {
                        let small = unit.origin(of: dagger)
                        let stretch = unit.marks.first { $0.value == maddah }
                        unit.remove(dagger, maddah)
                        let alif = Unit(base: "ا", origin: small, marks: stretch.map { [$0] } ?? [], place: unit.place)
                        note(.smallLetter, original.text, unit.text + alif.text, unit.place)
                        out.append(unit)
                        out.append(alif)
                    }
                    continue
                }
                if unit.has(smallHighYaa) {
                    let small = unit.origin(of: smallHighYaa)
                    unit.remove(smallHighYaa)
                    let yaa = Unit(base: "ي", origin: small, marks: [], place: unit.place)
                    note(.smallLetter, original.text, unit.text + yaa.text, unit.place)
                    out.append(unit)
                    out.append(yaa)
                    continue
                }
                if unit.has(smallHighNoon) {
                    let small = unit.origin(of: smallHighNoon)
                    unit.remove(smallHighNoon)
                    let noon = Unit(base: "ن", origin: small, marks: [Sign(scalar: scalar(sukoon), origin: small)],
                                    place: unit.place)
                    note(.smallLetter, original.text, unit.text + noon.text, unit.place)
                    out.append(unit)
                    out.append(noon)
                    continue
                }
                out.append(unit)
            }
            units = out
        }

        // The doubling a merge gave the word's first letter is written in the word before.
        if context.entry == .merged, let first = units.firstIndex(where: \.leading), units[first].has(shadda) {
            units[first].remove(shadda)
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
                    if context.entry != nil { out.append(original); continue }
                    unit.take(.weightOnly)
                    note(.firstShaddah, original.text, unit.text, unit.place)
                    out.append(unit)
                } else {
                    var doubled = Unit(base: unit.base, origin: unit.origin, marks: [], place: unit.place)
                    doubled.add(sukoon)
                    note(.shaddah, original.text, doubled.text + unit.text, unit.place)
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
                else if unit.has(smallHighMeem, smallLowMeem), unit.has(fatha, damma, kasra) {
                    // The tanween written as a vowel and a small meem (سَمِيعُۢ): read -um before a baa.
                    vowel = unit.has(fatha) ? fatha : unit.has(damma) ? damma : kasra
                }
                guard let vowel else { out.append(unit); continue }
                var sound = unit.origin(of: smallHighMeem, smallLowMeem)
                    ?? unit.origin(of: fathatan, openFathatan, dammatan, openDammatan, kasratan, openKasratan)
                sound?.takes = .noonOnly
                unit.remove(fathatan, openFathatan, dammatan, openDammatan, kasratan, openKasratan,
                            smallHighMeem, smallLowMeem, fatha, damma, kasra)
                unit.take(.letterOnly)
                unit.add(vowel)
                var noon = Unit(base: "ن", origin: sound, marks: [Sign(scalar: scalar(sukoon), origin: sound)],
                                place: unit.place)
                var kind = Change.Kind.tanween
                switch reach {
                case .wasl:
                    // خَيۡرًا ٱلۡوَصِيَّةُ: the noon reaches the next word on a kasra.
                    noon.marks = [Sign(scalar: scalar(kasra), origin: sound)]
                    kind = .tanweenWasl
                case .merge(let letter) where options.merged:
                    noon.base = letter
                    kind = .tanweenMerge
                case .meem where options.merged:
                    noon.base = "م"
                    kind = .tanweenMeem
                default:
                    break
                }
                note(kind, original.text, unit.text + noon.text, unit.place)
                out.append(unit)
                out.append(noon)
                skipSeat = vowel == fatha
            }
            units = out
        }

        // Read on, a taa marbuuTah is a t (stopped on, `stop` has made it an h).
        if options.taa {
            for index in units.indices where units[index].base == "ة" {
                let before = units[index].text
                units[index].base = "ت"
                note(.taa, before, units[index].text, units[index].place)
            }
        }

        if options.printMarks {
            var changed = false
            for index in units.indices {
                var marks: [Sign] = []
                for mark in units[index].marks {
                    var printed = mark
                    switch mark.value {
                    case silentMark: printed.scalar = scalar(roundZero)
                    case sukoon: printed.scalar = scalar(silentMark)
                    case openFathatan: printed.scalar = scalar(fathatan)
                    case openDammatan: printed.scalar = scalar(dammatan)
                    case openKasratan: printed.scalar = scalar(kasratan)
                    case smallHighMeem, smallLowMeem, 0x06EA, 0x06EB, 0x06EC: continue
                    default: break
                    }
                    marks.append(printed)
                }
                if marks.map(\.scalar) != units[index].marks.map(\.scalar) {
                    changed = true
                    units[index].marks = marks
                }
            }
            // A note on the whole word, after its letters.
            if changed { note(.printMarks, "\u{06E1}", "\u{0652}", .max) }
        }

        var text = String.UnicodeScalarView()
        var origins: [Origin?] = []
        for sign in units.flatMap({ [Sign(scalar: $0.base, origin: $0.origin)] + $0.marks }) {
            text.append(sign.scalar)
            origins += Array(repeating: sign.origin, count: UTF16.width(sign.scalar))
        }
        return Result(text: String(text), changes: changes.sorted(by: Change.readingOrder), origins: origins)
    }

    /// The word stopped on: its last sounded letter loses its vowel.
    private static func stop(_ units: inout [Unit], note: (Change.Kind, String, String, Int) -> Void) {
        guard let last = lastRead(units) else { return }
        // The small seen of a short pause (مَنۡۜ رَاقٖ) is for reading on.
        if units[last].base != "ص" { units[last].remove(0x06DC) }
        let small = units.indices.filter { $0 > last && [smallWaw, smallYaa].contains(units[$0].base.value) }
        if let end = small.last {
            let before = units[last].text + small.map { units[$0].text }.joined()
            if units[last].base == "ه" {
                // The small waaw or yaa after a haa (بِهِۦ) is not read at a stop, and the haa loses its vowel.
                note(.stopSilah, before, units[last].text, units[last].place)
                for index in small.reversed() { units.remove(at: index) }
            } else {
                // Any other is a letter of the word the mushaf leaves out of its line, a long vowel at a stop
                // (يُحۡيِۦ, تَلۡوُۥٓاْ). ءَاتَىٰنِۦَ (27:36) is read with its yaa here or without it; with it is given.
                let stretched = units[end].has(maddah), voweled = units[end].has(fatha, damma, kasra)
                units[end].marks = []
                units[end].take(.longVowel)
                if stretched || voweled {
                    note(stretched ? .stopMadd : .stopLongVowel, before,
                         units[last].text + small.map { units[$0].text }.joined(), units[last].place)
                }
                return
            }
        }
        let tanweenFath: [UInt32] = [fathatan, openFathatan]
        var unit = units[last]
        let before = unit.text

        if unit.has(uprightZero) {
            unit.remove(uprightZero)
            unit.take(.longVowel)
            units[last] = unit
            note(.stopAlif, before, unit.text, unit.place)
            return
        }
        // A bare alif or alif maqSoorah only carrying a tanween fath: the tanween is a long aa.
        if (unit.base == "ا" || unit.base == "ى"), unit.marks.isEmpty, last > 0 {
            var carrier = units[last - 1]
            let iqlab = carrier.has(smallHighMeem, smallLowMeem) && carrier.has(fatha)
            if carrier.has(fathatan, openFathatan) || iqlab {
                let carrierBefore = carrier.text
                carrier.remove(fathatan, openFathatan, smallHighMeem, smallLowMeem, fatha)
                carrier.add(fatha)
                units[last - 1] = carrier
                note(.stopTanweenFath, carrierBefore + before, carrier.text + unit.text, carrier.place)
            }
            return
        }
        if unit.base == "ة" {
            unit.base = "ه"
            unit.marks = []
            unit.add(sukoon)
            units[last] = unit
            note(.stopTaa, before, unit.text, unit.place)
            return
        }
        // A tanween fath with no alif after it (دُعَآءٗ): the alif is heard all the same.
        if tanweenFath.contains(where: { unit.has($0) }) {
            let mark = unit.origin(of: fathatan, openFathatan)
            unit.remove(fathatan, openFathatan)
            unit.add(fatha)
            units[last] = unit
            let alif = Unit(base: "ا", origin: mark.map { Origin(slot: $0.slot, takes: .longVowel) }, marks: [], place: unit.place)
            units.insert(alif, at: last + 1)
            note(.stopTanweenFath, before, unit.text + alif.text, unit.place)
            return
        }
        // A long vowel stretched for the hamza that opens the next word (قَالُوٓاْ إِنَّا): stopped on, there
        // is no hamza to reach and it is the plain two counts.
        if longLetters.contains(unit.base.value), unit.has(maddah) {
            unit.remove(maddah)
            units[last] = unit
            note(.stopMadd, before, unit.text, unit.place)
            return
        }
        // A yaa the spelling leaves out because two would stand together, dropped before a connecting alif and
        // read at a stop: يُحۡيِ ٱلۡأَرۡضَ stops on يُحۡيِي (an-Nashr, of every word of this root). The other yaas left out
        // of the line (يُؤۡتِ ٱللَّهُ) stay out at a stop in Hafs.
        if unit.base == "ي", unit.marks.map(\.value) == [kasra], last > 1, units[last - 1].base == "ح",
           units[last - 1].has(sukoon), units[last - 2].has(damma) {
            let yaa = Unit(base: scalar(smallYaa), origin: unit.origin.map { Origin(slot: $0.slot, takes: .longVowel) },
                           marks: [], place: unit.place)
            units.insert(yaa, at: last + 1)
            note(.stopYaa, before, unit.text + yaa.text, unit.place)
            return
        }
        // A waaw after a damma or a yaa after a kasra, its vowel gone, is that vowel's length: هُوَ is huu, هِيَ is
        // hii. Not a hamza seated on one (تِلۡقَآيِٕ), nor a doubled one (ٱلۡعَدُوُّ).
        if unit.base == "و" || unit.base == "ي", unit.has(fatha, damma, kasra), !unit.has(shadda, 0x0654, 0x0655),
           last > 0, units[last - 1].has(unit.base == "و" ? damma : kasra) {
            unit.marks = []
            unit.take(.longVowel)
            units[last] = unit
            note(.stopLongVowel, before, unit.text, unit.place)
            return
        }
        let wasTanween = hasTanween(unit)
        let hadVowel = unit.has(fatha, damma, kasra)
        guard wasTanween || hadVowel else {
            // A bare letter merges into the next word or hides before it (مِن رَّبِّهِمۡ, عَصَواْ وَّكَانُواْ), and a noon
            // under a small meem turns into one (مِنۢ بَعۡدِ). Stopped on, it is only itself.
            guard isVoweled(units), !longLetters.contains(unit.base.value) || isSoft(units, last),
                  !unit.has(sukoon, shadda, maddah, dagger) else { return }
            unit.remove(smallHighMeem, smallLowMeem)
            unit.add(sukoon)
            units[last] = unit
            note(.stopClear, before, unit.text, unit.place)
            return
        }
        unit.remove(fatha, damma, kasra, dammatan, kasratan, openDammatan, openKasratan)
        unit.remove(smallHighMeem, smallLowMeem)
        if !unit.has(sukoon) { unit.add(sukoon) }
        units[last] = unit
        note(wasTanween ? .stopTanween : .stopVowel, before, unit.text, unit.place)
    }

    // MARK: Alone, and into the next word

    /// The word with its own ending, before another word touches it: خَيۡرٌ where the mushaf prints خَيۡرٞ before
    /// لَّكُمۡ, مِنۡ where it prints مِن or مِنۢ, قَالُواْ with no stretch for a hamza that follows (Abu, 2026-12-22: "show what it
    /// looks like word alone if u keep going compared to word when u actually keep going ... khayrul and
    /// khayrun"). Written as the mushaf writes a word nothing is done to; its pause signs left off.
    static func alone(_ word: String) -> String {
        var units = Self.units(of: word)
        if isVoweled(units), let last = lastRead(units) {
            for index in units.indices where index > last { units[index].remove(maddah) }
            let carriesTanween = longLetters.contains(units[last].base.value) && units[last].marks.isEmpty
                && last > 0 && hasTanween(units[last - 1])
            let end = carriesTanween ? last - 1 : last
            var unit = units[end]
            if unit.base != "ص" { unit.remove(0x06DC) }
            if hasTanween(unit) {
                let mark = unit.has(fathatan, openFathatan, fatha) ? fathatan
                    : unit.has(dammatan, openDammatan, damma) ? dammatan : kasratan
                unit.remove(fathatan, dammatan, kasratan, openFathatan, openDammatan, openKasratan,
                            smallHighMeem, smallLowMeem, fatha, damma, kasra)
                unit.add(mark)
            } else if !unit.has(fatha, damma, kasra, shadda) {
                unit.remove(maddah)
                if !longLetters.contains(unit.base.value) || isSoft(units, end), !unit.has(sukoon, dagger) {
                    unit.remove(smallHighMeem, smallLowMeem)
                    unit.add(sukoon)
                }
            }
            units[end] = unit
        }
        return units.map(\.text).joined()
    }

    /// A word that does nothing to the end of `word` when it follows it: it opens on a throat letter, which
    /// neither hides a noon nor stretches a vowel, and never on the letter `word` ends on.
    static func neutralNext(after word: String) -> String {
        units(of: word).last(where: isLetter)?.base == "ه" ? "عَلَىٰ" : "هُوَ"
    }

    /// What reading on into the next word does to the end of this one.
    enum Juncture: CaseIterable {
        case plain, longDropped, kasra, merges, meem, hidesNoon, hidesMeem, stretches, pauses
    }

    static func juncture(_ word: String, into next: String?) -> Juncture {
        let units = Self.units(of: word)
        guard let next, let opening = Self.units(of: next).first(where: isLetter), isVoweled(units),
              let last = lastRead(units) else { return .plain }
        if units[last].base != "ص", units[last].has(0x06DC) { return .pauses }
        let carriesTanween = longLetters.contains(units[last].base.value) && units[last].marks.isEmpty
            && last > 0 && hasTanween(units[last - 1])
        let unit = carriesTanween ? units[last - 1] : units[last]
        switch reach(units, into: next) {
        case .wasl:
            if hasTanween(unit) { return .kasra }
            let isLong = longLetters.contains(unit.base.value) && !isSoft(units, last)
                && !unit.has(fatha, damma, kasra, sukoon, shadda, uprightZero)
            return isLong ? .longDropped : .plain
        case .merge: return .merges
        case .meem: return .meem
        case nil: break
        }
        if units[last...].contains(where: { $0.has(maddah) }) { return .stretches }
        let isHiding = hidingLetters.contains(opening.base.value)
        if hasTanween(unit) {
            // A noon merging into a noon is spelled the same, and held with a ghunnah (حِطَّةٞ نَّغۡفِرۡ).
            if opening.base == "ن", opening.has(shadda) { return .merges }
            return isHiding ? .hidesNoon : .plain
        }
        guard unit.marks.isEmpty else { return .plain }
        if unit.base == "ن", isHiding { return .hidesNoon }
        return unit.base == "م" && opening.base == "ب" ? .hidesMeem : .plain
    }

    /// Whether `next` opens on a connecting alif. The word before it is then read straight into it and that alif
    /// is not said, even where the word before does not change at all, which is all `juncture` answers for
    /// (Abu, 2026-12-29, of نَبَأَ ٱبۡنَيۡ in 5:27: "next word I believe is with a hamzatul wasl but not shown").
    static func opensOnWasl(_ next: String?) -> Bool {
        guard let next, let opening = units(of: next).first(where: isLetter) else { return false }
        return opening.base.value == wasl
    }

    /// The fifteen letters a noon with no vowel, or a tanween's, is hidden before (ikhfaa).
    private static let hidingLetters: Set<UInt32> = [0x062A, 0x062B, 0x062C, 0x062F, 0x0630, 0x0632, 0x0633, 0x0634,
                                                     0x0635, 0x0636, 0x0637, 0x0638, 0x0641, 0x0642, 0x0643]

    // MARK: Normal and simple, the same

    /// Whether the two spellings of a word look the same on the page. The mushaf's face draws a last yaa with
    /// no dots; where the simple word's face gives them (`givesLastYaaDots`), فِي is seen to differ though its
    /// letters do not.
    static func isDrawnAlike(_ written: String, _ simple: String, givesLastYaaDots: Bool) -> Bool {
        guard written == simple else { return false }
        return !givesLastYaaDots || Self.units(of: simple).last(where: isLetter)?.base != "ي"
    }

    // MARK: What the simple word writes differently

    /// A result's letters, each with its marks: where it stands in the text, the place in the word as written
    /// of the letter it came from (nil: from nothing there), and its spelling.
    private static func letters(of result: Result) -> [(range: NSRange, slot: Int?, text: String)] {
        var out: [(range: NSRange, slot: Int?, text: String)] = []
        var offset = 0
        for scalar in result.text.unicodeScalars {
            let width = UTF16.width(scalar)
            if isMark(scalar), let last = out.indices.last {
                out[last].range.length += width
                out[last].text.unicodeScalars.append(scalar)
            } else {
                let slot = result.origins.indices.contains(offset) ? result.origins[offset]?.slot : nil
                out.append((NSRange(location: offset, length: width), slot, String(scalar)))
            }
            offset += width
        }
        return out
    }

    /// Which letters of the simple word are not the written word's (Abu, 2026-12-25: "Underline what changes
    /// for simple"): one answer for each letter of `simple`, in order. Asked the other way round (the written
    /// word's letters against the simple word) it also answers for a letter the simple word leaves out. A letter counts whole, with its marks,
    /// and has changed when the written word has no letter in its place spelled the same: a shaddah's two
    /// letters, a tanween's vowel and its noon, a small alif written in full and the letter it sat on. A letter
    /// left out leaves nothing to mark.
    static func changedLetters(in simple: Result, from written: Result) -> [Bool] {
        var spelled: [Int: String] = [:]
        for letter in letters(of: written) {
            if let slot = letter.slot { spelled[slot] = letter.text }
        }
        return letters(of: simple).map { letter in
            guard let slot = letter.slot else { return true }
            return spelled[slot] != letter.text
        }
    }

    /// Where one word read two ways parts, as ranges of each (Abu, 2026-12-30: "more underline for simple mode, like
    /// difference between stop here and keep going"): the letters one way has and the other has not, or spells another
    /// way. Where one way only leaves something out, its last letter stands for it, so both words show the place.
    static func parted(_ one: Result, _ other: Result) -> (one: [NSRange], other: [NSRange]) {
        func changed(_ result: Result, from second: Result) -> [NSRange] {
            zip(letters(of: result), changedLetters(in: result, from: second)).compactMap { $1 ? $0.range : nil }
        }
        let first = changed(one, from: other), second = changed(other, from: one)
        guard first.isEmpty != second.isEmpty else { return (first, second) }
        func last(_ result: Result) -> [NSRange] { letters(of: result).last.map { [$0.range] } ?? [] }
        return (first.isEmpty ? last(one) : first, second.isEmpty ? last(other) : second)
    }

    /// Where each letter of `text` stands in it, its marks included, in UTF-16 units.
    static func letterRanges(in text: String) -> [NSRange] {
        letters(of: Result(text: text, changes: [])).map(\.range)
    }

    // MARK: A run of words, as read

    /// A run of an ayah's words written the way they are read (Abu, 2026-12-25: "Would be cool to use stuff
    /// from simple in Arabic and tajweed stuff"): a tajweed example's words, under the words themselves.
    struct Phrase: Equatable {
        /// The words in the simple spelling, a space between them.
        let text: String
        /// The letters the mushaf spells another way, as ranges of `text`.
        let changed: [NSRange]
        /// The same words as the mushaf writes them, read the same way: their pause signs gone.
        let written: String
        /// The mushaf's letters the simple spelling writes another way or leaves out, as ranges of `written`
        /// (Abu, 2026-12-29: "underline on both before and after and sometimes there is no underlining at
        /// all": a letter the simple word leaves out has nothing there to underline, only here).
        var writtenChanged: [NSRange] = []
        /// Whether the simple spelling says anything the mushaf's own does not.
        var differs: Bool { text != written }
    }

    /// The signs the simple spelling has no letters for: the leaning aa (U+06EA), the rounded lips and the
    /// softened hamza (U+06EB, U+06EC), and the small seen of a short pause or of a saad read as a seen
    /// (U+06DC, U+06E3). A run that carries one is not respelled, since the spelling would say it wrong.
    private static let unspellable: Set<UInt32> = [0x06EA, 0x06EB, 0x06EC, 0x06DC, 0x06E3]

    /// The words of `tokens` (an ayah's words in order) at `span`, started on at the run's first word and read
    /// on from there: each into the word after it, the one after the run included, and the ayah's last word
    /// stopped on. `startVowel` is the vowel the first word's connecting alif is started with, when it opens on
    /// one (`WaslSignStore.hafsStartVowel`). Nil when the span is outside the ayah, holds no word, or carries a
    /// sign the spelling cannot say.
    static func phrase(_ tokens: [String], span: ClosedRange<Int>, options: Options = Options(),
                       startVowel: UInt32? = nil) -> Phrase? {
        guard span.lowerBound >= 0, span.upperBound < tokens.count else { return nil }
        func isWord(_ token: String) -> Bool { units(of: token).contains(where: isLetter) }
        var text = "", written = ""
        var changed: [NSRange] = [], writtenChanged: [NSRange] = []
        var first = true
        for index in span where isWord(tokens[index]) {
            let word = tokens[index]
            guard !word.unicodeScalars.contains(where: { unspellable.contains($0.value) }) else { return nil }
            let before = first ? nil : tokens[..<index].last(where: isWord)
            let after = tokens[(index + 1)...].first(where: isWord)
            let context = Context(waslVowel: first ? startVowel : nil, stopping: after == nil, next: after,
                                  entry: before.map { juncture($0, into: word) == .merges ? .merged : .joined })
            let normal = simplify(word, options: .asWritten, context: context)
            let simple = simplify(word, options: options, context: context)
            if !first {
                text += " "
                written += " "
            }
            let offset = text.utf16.count
            for (letter, isChanged) in zip(letters(of: simple), changedLetters(in: simple, from: normal)) where isChanged {
                changed.append(NSRange(location: offset + letter.range.location, length: letter.range.length))
            }
            let writtenOffset = written.utf16.count
            for (letter, isChanged) in zip(letters(of: normal), changedLetters(in: normal, from: simple)) where isChanged {
                writtenChanged.append(NSRange(location: writtenOffset + letter.range.location, length: letter.range.length))
            }
            text += simple.text
            written += normal.text
            first = false
        }
        return text.isEmpty ? nil : Phrase(text: text, changed: changed, written: written, writtenChanged: writtenChanged)
    }

    /// The face the simple spelling is set in. The Hafs face writes a word's last yaa without dots; the simple
    /// word is written as print writes it, so it takes the same face with the dots (`UthmaniProse.ttf`). Any
    /// other face as it is.
    static func simpleFaceName(for fontName: String) -> String {
        Settings.dottedUthmaniFontName(for: fontName)
    }

    // MARK: Held at a stop

    /// What a stop holds before the letter it falls on: 2, 4 or 6 counts either way.
    enum Held { case longVowel, softLetter }

    /// The long vowel (madd 'aarid, ٱلۡعَٰلَمِينَ) or the soft waaw or yaa (madd leen, خَوۡفٖ) before a letter that a stop
    /// leaves with no vowel; nil when there is none, or when its length is its own (ٱلسَّمَآءِ).
    static func held(atStopOf word: String) -> Held? {
        var units = Self.units(of: word).filter { !$0.has(silentMark, roundZero) }
        guard let end = lastRead(units), units[end].base == "ة" || hasTanween(units[end]) || units[end].has(fatha, damma, kasra) else { return nil }
        stop(&units) { _, _, _, _ in }
        guard let last = lastRead(units), units[last].has(sukoon), !units[last].has(shadda), last > 0 else { return nil }
        let before = last - 1, unit = units[before]
        // The long aa of Allah's name is read and never written.
        if let laam = laamOfAllah(in: word), unit.place == laam { return .longVowel }
        guard !unit.has(maddah) else { return nil }
        if isSoft(units, before), unit.has(sukoon) { return .softLetter }
        if unit.has(dagger, smallHighYaa) || [smallWaw, smallYaa].contains(unit.base.value) { return .longVowel }
        guard longLetters.contains(unit.base.value), unit.marks.isEmpty, before > 0, !isSoft(units, before) else { return nil }
        return .longVowel
    }

    // MARK: Beats

    /// One beat of the word sounded out (`beats`).
    struct Beat: Hashable, Identifiable {
        let id: Int
        /// The beat as written, with a tatweel where it joins the beat before or after, so its letters keep
        /// the shapes they take in the word.
        let arabic: String
        let latin: String
        /// One for each UTF-16 unit of `arabic` (`Result.origins`).
        var origins: [Origin?] = []
    }

    /// Joined only to the letter before: alif and its hamza seats, daal, dhaal, raa, zaay, waaw, taa marbuuTah.
    private static let rightJoining: Set<UInt32> = [0x0627, 0x0623, 0x0625, 0x0622, 0x0671, 0x062F, 0x0630,
                                                    0x0631, 0x0632, 0x0648, 0x0624, 0x0629]
    private static let hamzas: Set<UInt32> = [0x0621, 0x0623, 0x0625, 0x0624, 0x0626, 0x0622]

    private static func joinsForward(_ unit: Unit) -> Bool {
        isLetter(unit) && !rightJoining.contains(unit.base.value) && unit.base.value != 0x0621
    }

    /// The letters in the app's spelling of Arabic sounds, the word card's and the ayah line's (Library of Congress:
    /// ḥ ṣ ḍ ṭ ẓ ʿ ʾ). `Text` leaves the marks off for a reader who turned them off.
    private static func consonant(_ base: UnicodeScalar) -> String {
        switch base.value {
        case 0x0621, 0x0623, 0x0625, 0x0624, 0x0626: return "ʾ"
        case 0x0622: return "ʾā"
        case 0x0628: return "b"
        case 0x062A, 0x0629: return "t"
        case 0x062B: return "th"
        case 0x062C: return "j"
        case 0x062D: return "ḥ"
        case 0x062E: return "kh"
        case 0x062F: return "d"
        case 0x0630: return "dh"
        case 0x0631: return "r"
        case 0x0632: return "z"
        case 0x0633: return "s"
        case 0x0634: return "sh"
        case 0x0635: return "ṣ"
        case 0x0636: return "ḍ"
        case 0x0637: return "ṭ"
        case 0x0638: return "ẓ"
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

    /// The long vowel a bare alif, waaw or yaa makes of the short one before it.
    private static func longVowel(_ base: UnicodeScalar, after vowel: UInt32?) -> Character? {
        let value = base.value
        if vowel == fatha, value == 0x0627 || value == 0x0649 { return "ā" }
        if vowel == imaalah, value == 0x0627 || value == 0x0649 { return "ē" }
        if vowel == damma, value == 0x0648 { return "ū" }
        if vowel == kasra, value == 0x064A || value == 0x0649 { return "ī" }
        return nil
    }

    /// The second laam of Allah's name in the word (ٱللَّهِ, لِلَّهِ, ٱللَّهُمَّ), by its place there: a laam, a doubled
    /// laam with a fatha, and a haa that ends the word or goes on to the meem of ٱللَّهُمَّ (ٱللَّهۡوِ is not it).
    private static func laamOfAllah(in word: String) -> Int? {
        let letters = units(of: word).filter(isLetter)
        guard letters.count >= 3 else { return nil }
        for index in 0..<(letters.count - 2)
        where letters[index].base == "ل" && letters[index + 1].base == "ل" && letters[index + 2].base == "ه" {
            guard letters[index + 1].has(shadda), letters[index + 1].has(fatha) else { continue }
            let after = letters.dropFirst(index + 3).first
            if after == nil || (after?.base == "م" && after?.has(shadda) == true) { return letters[index + 1].place }
        }
        return nil
    }

    /// The word on its own (started on, then stopped on), every switch on, a beat at a time: a letter with
    /// a vowel opens a beat, and a long vowel letter or a letter with a sukoon closes the beat it follows.
    static func beats(_ word: String, startVowel: UInt32?) -> [Beat] {
        beats(word, context: .stop(startVowel))
    }

    /// How the word sounds where `context` puts it, in the app's spelling: khayrun, khayrul, khayr. Nil for the
    /// letters that open a surah, which are read by their names.
    static func latin(_ word: String, context: Context) -> String? {
        guard isVoweled(units(of: word)) else { return nil }
        return beats(word, context: context).map(\.latin).joined()
    }

    private static func beats(_ word: String, context: Context) -> [Beat] {
        let simple = simplify(word, options: Options(), context: context)
        /// A unit of the simple word, by its place there, back to where it came from in the word.
        func source(_ origin: Origin?) -> Origin? {
            origin.flatMap { simple.origins.indices.contains($0.slot) ? simple.origins[$0.slot] : nil }
        }
        var groups: [[Unit]] = []
        for unit in units(of: simple.text) {
            if unit.has(fatha, damma, kasra, imaalah) || groups.isEmpty {
                groups.append([unit])
            } else {
                groups[groups.count - 1].append(unit)
            }
        }
        let longLaam = laamOfAllah(in: word)
        var beats: [Beat] = []
        var lastVowel: UInt32?
        var atStart = true
        for (index, group) in groups.enumerated() {
            var latin = ""
            for unit in group {
                let vowel = [fatha, kasra, damma, imaalah].first { unit.has($0) }
                if vowel == nil, unit.marks.allSatisfy({ $0.value == maddah }),
                   let long = longVowel(unit.base, after: lastVowel) {
                    // A bare letter never opens a beat, so the short vowel it stretches is the last thing written.
                    latin.removeLast()
                    latin.append(long)
                    lastVowel = nil
                    atStart = false
                    continue
                }
                // A word's opening hamza is not written in the spelling.
                if !(atStart && hamzas.contains(unit.base.value) && unit.base.value != 0x0622) {
                    // A hamza over or under another letter, or on the line, is what is read there (يَسۡـَٔلُونَكَ, تِلۡقَآيِٕ).
                    latin += unit.has(0x0654, 0x0655) ? "ʾ" : consonant(unit.base)
                }
                atStart = false
                if let vowel {
                    // The long aa of Allah's name is read and never written: al · lāh, not "al · lah".
                    let isLongLaam = vowel == fatha && longLaam != nil && source(unit.origin)?.slot == longLaam
                    latin += isLongLaam ? "ā" : vowel == fatha ? "a" : vowel == kasra ? "i" : vowel == damma ? "u" : "e"
                }
                lastVowel = vowel
            }
            var arabic = group.map(\.text).joined()
            var origins = group.flatMap { unit in ([unit.origin] + unit.marks.map(\.origin)).map(source) }
            if index > 0, let before = groups[index - 1].last, joinsForward(before), group.first?.base != "ء" {
                arabic = "\u{0640}" + arabic
                origins.insert(nil, at: 0)
            }
            // A hamza on the line joins to nothing (شَيۡءٌ).
            if index + 1 < groups.count, let last = group.last, joinsForward(last), groups[index + 1].first?.base != "ء" {
                arabic += "\u{0640}"
                origins.append(nil)
            }
            beats.append(Beat(id: index, arabic: arabic, latin: latin, origins: origins))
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
        case .stopMadd: return String(localized: "Stopping on it, the long vowel is a plain two counts: the hamza it stretched for is in the next word")
        case .stopClear: return String(localized: "Stopping on it, the last letter is read plainly, with a sukoon: it only blends into the next word when you read on")
        case .longDropped: return String(localized: "Reading on, this long vowel is not read: the next word opens on a connecting alif. Stop here and it is read")
        case .tanweenWasl: return String(localized: "Tanween before a connecting alif: the vowel, then a noon with a kasra to reach the next word")
        case .tanweenMerge: return String(localized: "Tanween: the vowel, then its noon, read as the letter that opens the next word")
        case .tanweenMeem: return String(localized: "Tanween before a baa: the vowel, then its noon read as a meem")
        case .merge: return String(localized: "Reading on, it merges: it is read as the letter that opens the next word")
        case .mergedInside: return String(localized: "Merged into the letter after it, so it is not read on its own")
        case .noonMeem: return String(localized: "A noon before a baa is read as a meem")
        case .stopLongVowel: return String(localized: "Stopping on it, its vowel is dropped and it is a long vowel, two counts")
        case .stopYaa: return String(localized: "Stopping on it, the word ends on a long ii: its second yaa is left out of the spelling and dropped before the connecting alif")
        case .smallLetter: return String(localized: "Small letter written in full")
        case .hamzaAlif: return String(localized: "A Hamza, Then a Long Alif")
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
        case "أ": return "hamzah on alif"
        case "إ": return "hamzah under alif"
        case "آ": return "alif maddah"
        case "ٱ": return "hamzat al-waṣl"
        case "ء": return "hamzah"
        case "ؤ": return "hamzah on wāw"
        case "ئ": return "hamzah on yāʾ"
        case "ى": return "alif maqṣūrah"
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
            reading = "\u{02BE}ā"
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
            reading = "ā"
        } else {
            title = String(localized: "Laam Alif")
            detail = String(localized: "Two letters in one shape, لا: read the laam with its fatha, then the alif draws it out to a long laa. Before a word that starts with a connecting alif, as in وَلَا ٱلضَّآلِّينَ, the alif is dropped and the laam stays short.")
            reading = "ā"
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
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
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
            NavigationLink { LazyDestination { BaaHaaShapesView() } } label: { row.contentShape(Rectangle()) }
                .buttonStyle(.plain)
        case .laamAlif:
            NavigationLink { LazyDestination { LaamAlifShapesView() } } label: { row.contentShape(Rectangle()) }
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
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared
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

/// The word card's Simple page: the word as written and rewritten the way it is read, alone, read into the next
/// word and stopped on, in their tajweed colors; sounded out a beat at a time; what was changed; and the switches
/// that set how far.
struct WordSimplePage: View {
    @ObservedObject private var appearanceSettings = AppearanceSettings.shared
    @ObservedObject private var quranDisplay = QuranDisplay.shared

    /// The word's place in the reader's text, for its tajweed colors.
    struct Passage {
        let surah: Int
        let ayah: Int
        let text: String
        let range: NSRange
    }

    @Environment(\.layoutDirection) private var layoutDirection
    private let settings = Settings.shared
    let word: String
    /// How the word card spells it, for the letters that open a surah; every other word is spelled here.
    let transliteration: String?
    /// The reader's Quran face.
    let fontName: String
    /// The vowel the word's opening connecting alif is started with (`WaslSignStore.startVowel`); nil: no
    /// connecting alif, or no single vowel to give.
    var startVowel: UInt32? = nil
    var passage: Passage? = nil
    /// The word it is read into, for a word with no `passage`: another riwayah's, which Hafs's tajweed says nothing of.
    var readInto: TajweedStore.NextWord? = nil
    /// A word of another riwayah, as its own print writes it: `word` is then the same word in Hafs's signs.
    var print: Print? = nil

    struct Print {
        /// "Qalun".
        let name: String
        let word: String
        let fontName: String
        /// The sounds no letter shows (`QiraatLetters.Sign`), which a line of their own says.
        let signs: [UInt32]
    }

    @AppStorage("wordSimpleSmallLetters") private var smallLetters = true
    @AppStorage("wordSimpleShaddah") private var shaddah = true
    @AppStorage("wordSimpleTanween") private var tanween = true
    @AppStorage("wordSimpleSilent") private var silent = true
    @AppStorage("wordSimpleWasl") private var waslAlif = true
    @AppStorage("wordSimplePrintMarks") private var printMarks = false
    @AppStorage("wordSimpleMerged") private var merged = true
    /// Tajweed colors on this page: "" as the reader has them, "on" or "off" once switched here.
    @AppStorage("wordSimpleTajweed") private var tajweedChoice = ""
    /// The simple word's letters a space apart: "" as Arabic Beginner Mode has the reader, "on" or "off" once
    /// switched here (Abu, 2026-12-29: "Incorporate Arabic beginner mode in simple?").
    @AppStorage("wordSimpleLettersApart") private var apartChoice = ""
    /// The page's LETTER BY LETTER card, folded until Start or a letter opens it. The word card owns the flag,
    /// as it does the Tajweed tab's, so the walk stays open from word to word.
    var lettersOpen: Binding<Bool> = .constant(false)

    private var options: WordSimplifier.Options {
        WordSimplifier.Options(smallLetters: smallLetters, shaddah: shaddah, tanween: tanween, silent: silent,
                               waslAlif: waslAlif, printMarks: printMarks, merged: merged)
    }

    private var accent: Color { settings.accentColor.color }

    /// The colors are the Hafs reading's, as everywhere.
    private var offersTajweed: Bool {
        guard let passage else { return false }
        return settings.isHafsDisplay && passage.range.length == word.utf16.count
    }

    private var showsTajweed: Bool {
        offersTajweed && (tajweedChoice.isEmpty ? settings.showTajweedColors : tajweedChoice == "on")
    }

    /// Set back to what the reader has, the page follows the reader again.
    private var tajweedSwitch: Binding<Bool> {
        Binding(get: { showsTajweed },
                set: { tajweedChoice = $0 == settings.showTajweedColors ? "" : ($0 ? "on" : "off") })
    }

    private var simpleFontName: String { WordSimplifier.simpleFaceName(for: fontName) }

    private var lettersApart: Bool {
        apartChoice.isEmpty ? settings.beginnerMode : apartChoice == "on"
    }

    /// Set back to what Beginner Mode has, the page follows it again.
    private var apartSwitch: Binding<Bool> {
        Binding(get: { lettersApart },
                set: { apartChoice = $0 == settings.beginnerMode ? "" : ($0 ? "on" : "off") })
    }

    /// A word with a space between its letters, as Arabic Beginner Mode writes the reader's
    /// (`String.beginnerSpaced`: a letter gap is one space, so the gap between two words comes out as three).
    /// Each letter keeps its color and its underline; the gaps wear neither.
    static func lettersApart(_ text: AttributedString) -> AttributedString {
        var out = AttributedString()
        var index = text.startIndex
        while index < text.endIndex {
            let next = text.characters.index(after: index)
            if index != text.startIndex { out += AttributedString(" ") }
            out += AttributedString(text[index..<next])
            index = next
        }
        return out
    }

    // MARK: The ways it is read

    private enum Spelling: CaseIterable {
        case written, simple
        var title: String {
            switch self {
            case .written: return String(localized: "Normal")
            case .simple: return String(localized: "Simple")
            }
        }
    }

    private enum Reading: CaseIterable {
        /// With its own ending, no other word touching it.
        case alone
        /// Read into the word after it.
        case keepGoing
        case stop
        var title: String {
            switch self {
            case .alone: return String(localized: "Word Alone")
            case .keepGoing: return String(localized: "Keep Going")
            case .stop: return String(localized: "Stop Here")
            }
        }
    }

    /// The word in one spelling, read one way. Normal and Simple each way (Abu, 2026-12-21: "Normal word (start
    /// and stop) and simple (start and stop)"), and the word alone where the next one changes it (2026-12-22:
    /// "khayrul and khayrun").
    private struct Form: Identifiable {
        let spelling: Spelling
        let reading: Reading
        /// The word, and dimmed after it the word it is read into where that one changes it.
        var text: AttributedString
        let fontName: String
        /// The rules it is colored for, in the word's order, and why each is there.
        var rules: [TajweedWordRule] = []
        var causes: [TajweedWordRule: TajweedRuleCause] = [:]
        /// The simple word came out exactly as the normal one, so this one stands for both.
        var standsForBoth = false
        var id: String { "\(spelling)|\(reading)" }
        var title: String { standsForBoth ? String(localized: "Normal and Simple") : spelling.title }
    }

    /// One way of reading, or two that come out the same (Abu, 2026-12-22, of folding Keep Going and Stop Here
    /// where they match: "Yes").
    private struct Row: Identifiable {
        let readings: [Reading]
        var forms: [Form] = []
        var caption = ""
        /// How it sounds, and the word it is read into.
        var latin: (word: String, next: String?)?
        /// Keep Going or Stop Here, where letters of its words wear that way's own underline.
        var way: Reading?
        /// What the mushaf says of stopping here, or of pausing.
        var signs: [StopSignInfo] = []
        var hasNoSign = false
        var id: String { readings.map { "\($0)" }.joined(separator: "|") }

        var title: String {
            switch (readings.first, readings.count) {
            case (.keepGoing?, 2): return String(localized: "Keep Going or Stop Here")
            case (.alone?, 2): return String(localized: "Word Alone or Stop Here")
            default: return readings.first?.title ?? ""
            }
        }
    }

    /// Everything the page draws, worked out once per pass.
    private struct Content {
        var rows: [Row] = []
        var changes: [WordSimplifier.Change] = []
        var beats: [(beat: WordSimplifier.Beat, text: AttributedString)] = []
        /// A simple word on the page has letters underlined, so the line that says what the underline means is shown.
        var underlines = false
        /// The ways of reading whose own letters are underlined, for their lines of the key.
        var ways: [Reading] { rows.compactMap(\.way) }
        /// The simple word with its own ending, for LETTER BY LETTER.
        var spelled = ""

        var forms: [Form] { rows.flatMap(\.forms) }
        func forms(_ reading: Reading) -> [Form] { rows.first { $0.readings.contains(reading) }?.forms ?? [] }
    }

    /// One spelling of one way of reading, before it is known which of them are the same.
    private struct Draft: Equatable {
        let text: String
        var worn: [TajweedWordRule?] = []
        /// The letters the other spelling does not have as they are here, as ranges of `text`: the simple word's
        /// that are not the normal word's, and the normal word's the simple one changes or leaves out.
        var changed: [NSRange] = []
    }

    private func content() -> Content {
        var out = Content()
        let next = passage.map {
            TajweedStore.shared.wordReadInto(surah: $0.surah, ayah: $0.ayah, text: $0.text, from: NSMaxRange($0.range))
        } ?? readInto
        let aloneWord = WordSimplifier.alone(word)
        let contexts: [Reading: WordSimplifier.Context] = [
            .alone: .keepGoing(startVowel), .keepGoing: .keepGoing(startVowel, into: next?.text), .stop: .stop(startVowel)
        ]
        let longVowel = settings.isTajweedCategoryVisible(.maddNatural) ? TajweedWordRule(category: .maddNatural, alias: nil) : nil
        var stopPainters: [TajweedWordRule?] = []
        var drafts: [Reading: [Spelling: Draft]] = [:]
        var causes: [Reading: [Spelling: [TajweedWordRule: TajweedRuleCause]]] = [:]
        var changes: [Reading: [WordSimplifier.Change]] = [:]
        var results: [Reading: [Spelling: WordSimplifier.Result]] = [:]

        for reading in Reading.allCases {
            let source = reading == .alone ? aloneWord : word
            let place = reading == .alone ? passage.map { alonePassage($0, aloneWord) } : passage
            var written: WordSimplifier.Result?
            for spelling in Spelling.allCases {
                let context = contexts[reading] ?? .keepGoing()
                let result = WordSimplifier.simplify(source, options: spelling == .written ? .asWritten : options,
                                                     context: context)
                if spelling == .simple { changes[reading] = result.changes } else { written = result }
                results[reading, default: [:]][spelling] = result
                var draft = Draft(text: result.text)
                if spelling == .simple, let written {
                    let marked = changedLetters(of: result, from: written, source: source, context: context)
                    draft.changed = marked.simple
                    drafts[reading]?[.written]?.changed = marked.written
                }
                if showsTajweed, let place {
                    // The simple word opens on the hamza it is started with, so nothing before it is read.
                    let startingHere = spelling == .simple && startVowel != nil && waslAlif
                    let painters = TajweedStore.shared.wordPainters(
                        surah: place.surah, ayah: place.ayah, text: place.text, wordRange: place.range,
                        stopping: reading == .stop, startingHere: startingHere)
                    if spelling == .simple, reading == .stop { stopPainters = painters }
                    draft.worn = result.origins.map { $0?.rule(in: painters, longVowel: longVowel) }
                    causes[reading, default: [:]][spelling] = TajweedStore.shared.wordCauses(
                        surah: place.surah, ayah: place.ayah, text: place.text, wordRange: place.range,
                        stopping: reading == .stop, startingHere: startingHere)
                }
                drafts[reading, default: [:]][spelling] = draft
            }
        }

        // Which of the three are the same: the letters, and the colors while they are on. What the next word does
        // is heard even where the switches and the colors leave it unwritten.
        let nextChangesIt = WordSimplifier.juncture(word, into: next?.text) != .plain || drafts[.alone] != drafts[.keepGoing]
        // A next word that opens on a connecting alif is shown even when it leaves this word as it is: the two
        // are read joined and that alif is not said, which only the pair of them shows.
        let joinsNext = WordSimplifier.opensOnWasl(next?.text)
        let rows: [[Reading]]
        if !nextChangesIt {
            rows = drafts[.keepGoing] == drafts[.stop] && !joinsNext ? [[.keepGoing, .stop]] : [[.keepGoing], [.stop]]
        } else if drafts[.alone] == drafts[.stop] {
            rows = [[.keepGoing], [.alone, .stop]]
        } else {
            rows = [[.alone], [.keepGoing], [.stop]]
        }

        // What each way of reading has that the other has not, underlined in a color of its own.
        var parted: [Reading: [Spelling: [NSRange]]] = [:]
        if !rows.contains([.keepGoing, .stop]) {
            for spelling in Spelling.allCases {
                guard let on = results[.keepGoing]?[spelling], let stop = results[.stop]?[spelling] else { continue }
                let marks = WordSimplifier.parted(on, stop)
                parted[.keepGoing, default: [:]][spelling] = marks.one
                parted[.stop, default: [:]][spelling] = marks.other
            }
        }

        let captions = self.captions(into: next)
        for readings in rows {
            guard let reading = readings.last else { continue }
            var row = Row(readings: readings)
            let ways = parted[reading] ?? [:], wayColor = color(of: reading)
            if ways.values.contains(where: { !$0.isEmpty }) { row.way = reading }
            let shown = (nextChangesIt || joinsNext) && reading == .keepGoing ? next?.text : nil
            let nextMarks = shown.map(nextWordMarks)
            // What the colors do not say while they are off: the letters this way of reading has of its own.
            let other: Reading = reading == .keepGoing ? (nextChangesIt ? .alone : .stop) : .keepGoing
            for spelling in Spelling.allCases {
                guard let draft = drafts[reading]?[spelling] else { continue }
                let font = spelling == .written ? fontName : simpleFontName
                let after = shown.map { nextWord($0, spelling) }
                // Letters set apart are never drawn as the mushaf's joined word is.
                if spelling == .simple, !lettersApart, let normal = drafts[reading]?[.written], normal.worn == draft.worn,
                   shown.map({ nextWord($0, .written) }) == after,
                   WordSimplifier.isDrawnAlike(normal.text, draft.text, givesLastYaaDots: font != fontName) {
                    // One word for the two of them when they are drawn alike (Abu, 2026-12-21: "if simple and normal
                    // are the exact same (if tajweed is on then tajweed and text else just text) just show one").
                    row.forms[0].standsForBoth = true
                    continue
                }
                var text = showsTajweed
                    ? TajweedStore.shared.paintedWord(draft.text, painters: draft.worn, fontName: font)
                    : lit(draft.text, against: drafts[other]?[spelling]?.text ?? draft.text, in: wayColor)
                if spelling == .simple {
                    if !draft.changed.isEmpty {
                        underline(&text, draft.changed)
                        out.underlines = true
                    }
                    // The mushaf's word over it wears the same underline on its side of every difference, a
                    // letter the simple word leaves out included. Its ranges are the word's own, which stands
                    // first in the form's text.
                    if let normal = drafts[reading]?[.written], !normal.changed.isEmpty,
                       let first = row.forms.indices.first, row.forms[first].spelling == .written {
                        underline(&row.forms[first].text, normal.changed)
                        out.underlines = true
                    }
                    underline(&text, ways[.simple] ?? [], in: wayColor)
                    // The word read into, on the mushaf's side: it stands after the word and a space.
                    if let marks = nextMarks?.written, !marks.isEmpty, let normal = drafts[reading]?[.written],
                       let first = row.forms.indices.first, row.forms[first].spelling == .written {
                        let start = (normal.text as NSString).length + 1
                        underline(&row.forms[first].text, marks.map { NSRange(location: $0.location + start, length: $0.length) })
                        out.underlines = true
                    }
                }
                if let after {
                    var dimmed = AttributedString(" " + after)
                    dimmed.foregroundColor = Self.nextWordColor
                    if spelling == .simple, let marks = nextMarks?.simple, !marks.isEmpty {
                        underline(&dimmed, marks.map { NSRange(location: $0.location + 1, length: $0.length) })
                        out.underlines = true
                    }
                    text += dimmed
                }
                if spelling == .simple, lettersApart { text = Self.lettersApart(text) }
                var seen = Set<TajweedWordRule>()
                row.forms.append(Form(spelling: spelling, reading: reading, text: text, fontName: font,
                                      rules: draft.worn.compactMap { $0 }.filter { seen.insert($0).inserted },
                                      causes: causes[reading]?[spelling] ?? [:]))
            }
            // Over the accent's underline: on one letter the way it is read says more.
            if row.forms.first?.spelling == .written { underline(&row.forms[0].text, ways[.written] ?? [], in: wayColor) }
            row.caption = readings == [.keepGoing, .stop] ? captions.both : captions.each[reading] ?? ""
            let sound = WordSimplifier.latin(reading == .alone ? aloneWord : word, context: contexts[reading] ?? .keepGoing())
            row.latin = (sound ?? transliteration).map { word in
                (word, shown.flatMap { WordSimplifier.latin($0, context: .readInto(mergesIntoNext($0) ? .merged : .joined)) })
            }
            addSigns(to: &row)
            out.rows.append(row)
        }

        var seen = Set<String>()
        out.changes = Reading.allCases.flatMap { changes[$0] ?? [] }
            .filter { seen.insert($0.id).inserted }
            .sorted(by: WordSimplifier.Change.readingOrder)
        out.beats = WordSimplifier.beats(word, startVowel: startVowel).map { beat in
            guard showsTajweed else { return (beat, AttributedString(beat.arabic)) }
            let worn = beat.origins.map { $0?.rule(in: stopPainters, longVowel: longVowel) }
            return (beat, TajweedStore.shared.paintedWord(beat.arabic, painters: worn, fontName: simpleFontName))
        }
        out.spelled = drafts[.alone]?[.simple]?.text ?? ""
        return out
    }

    /// The letters of the simple word that the normal word spells another way, as ranges of the simple word's
    /// text (Abu, 2026-12-25: "Underline what changes for simple"). Everyday Print Marks redraws the same
    /// letters in another print's signs, all through the word, so the letters are compared without it and the
    /// answers laid on the word as it is shown: only what is read differently is marked.
    ///
    /// `written`: the same for the normal word, its letters the simple word changes or leaves out, as ranges of
    /// its own text (Abu, 2026-12-29: "underline on both before and after and sometimes there is no underlining
    /// at all": a letter left out has nothing under it in the simple word, so it is marked where it is written).
    private func changedLetters(of simple: WordSimplifier.Result, from written: WordSimplifier.Result,
                                source: String, context: WordSimplifier.Context) -> (simple: [NSRange], written: [NSRange]) {
        var compared = simple
        if printMarks {
            var plain = options
            plain.printMarks = false
            compared = WordSimplifier.simplify(source, options: plain, context: context)
        }
        func marked(_ text: String, _ flags: [Bool]) -> [NSRange] {
            let ranges = WordSimplifier.letterRanges(in: text)
            guard flags.count == ranges.count else { return [] }
            return zip(ranges, flags).compactMap { $1 ? $0 : nil }
        }
        return (marked(simple.text, WordSimplifier.changedLetters(in: compared, from: written)),
                marked(written.text, WordSimplifier.changedLetters(in: written, from: compared)))
    }

    /// The underline, in the accent over whatever color the letters wear, or in `color`.
    private func underline(_ text: inout AttributedString, _ ranges: [NSRange], in color: Color? = nil) {
        for range in ranges {
            guard let place = Range(range, in: text) else { continue }
            text[place].underlineStyle = Text.LineStyle(pattern: .solid, color: color ?? accent)
        }
    }

    /// What is the reader's own on Keep Going and on Stop Here: green and red, as a road says it, or blue and orange
    /// where the accent, which marks what Simple changes, is a green or a red itself.
    private func color(of reading: Reading) -> Color {
        switch reading {
        case .alone: return accent
        case .keepGoing: return Self.wayColors(beside: accent).keepGoing
        case .stop: return Self.wayColors(beside: accent).stop
        }
    }

    static func wayColors(beside accent: Color) -> (keepGoing: Color, stop: Color) {
        var hue: CGFloat = 0, saturation: CGFloat = 0, brightness: CGFloat = 0, alpha: CGFloat = 0
        UIColor(accent).getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        func dynamic(_ light: UIColor, _ dark: UIColor) -> Color { Color(UIColor { $0.userInterfaceStyle == .dark ? dark : light }) }
        let isColored = saturation > 0.15
        let green = dynamic(UIColor(red: 0.05, green: 0.50, blue: 0.25, alpha: 1), UIColor(red: 0.32, green: 0.85, blue: 0.48, alpha: 1))
        let blue = dynamic(UIColor(red: 0.05, green: 0.40, blue: 0.85, alpha: 1), UIColor(red: 0.42, green: 0.69, blue: 1, alpha: 1))
        let red = dynamic(UIColor(red: 0.80, green: 0.10, blue: 0.12, alpha: 1), UIColor(red: 1, green: 0.42, blue: 0.40, alpha: 1))
        let orange = dynamic(UIColor(red: 0.72, green: 0.34, blue: 0, alpha: 1), UIColor(red: 1, green: 0.64, blue: 0.26, alpha: 1))
        return (isColored && (0.22...0.48).contains(hue) ? blue : green, isColored && (hue < 0.06 || hue > 0.9) ? orange : red)
    }

    /// The place of the word alone, for its colors: the same words before it, and after it one that does
    /// nothing to it.
    private func alonePassage(_ passage: Passage, _ aloneWord: String) -> Passage {
        let before = (passage.text as NSString).substring(to: passage.range.location)
        return Passage(surah: passage.surah, ayah: passage.ayah,
                       text: before + aloneWord + " " + WordSimplifier.neutralNext(after: aloneWord),
                       range: NSRange(location: passage.range.location, length: aloneWord.utf16.count))
    }

    private func mergesIntoNext(_ next: String) -> Bool {
        WordSimplifier.juncture(word, into: next) == .merges
    }

    /// The word read into, in the spelling of the word before it.
    private func nextWord(_ next: String, _ spelling: Spelling) -> String {
        guard spelling == .simple else { return WordSimplifier.simplify(next, options: .asWritten).text }
        return WordSimplifier.simplify(next, options: options,
                                       context: .readInto(merged && mergesIntoNext(next) ? .merged : .joined)).text
    }

    /// The letters of the word read into that its two spellings write differently, as ranges of each: a
    /// connecting alif that is not said, a shaddah the word before merged into.
    private func nextWordMarks(_ next: String) -> (simple: [NSRange], written: [NSRange]) {
        let context = WordSimplifier.Context.readInto(merged && mergesIntoNext(next) ? .merged : .joined)
        return changedLetters(of: WordSimplifier.simplify(next, options: options, context: context),
                              from: WordSimplifier.simplify(next, options: .asWritten), source: next, context: context)
    }

    /// Behind the word, and still 3:1 on its card in light and dark.
    private static let nextWordColor = Color.primary.opacity(0.45)

    /// The mushaf's own word on stopping here (Abu, 2026-12-22, of saying whether a stop is all right: "Yes"): its
    /// pause sign, the end of the ayah, or that it prints none. A short pause (سكت) belongs to reading on.
    private func addSigns(to row: inout Row) {
        guard let passage else { return }
        let ranges = WordTokens.ranges(in: passage.text)
        guard let index = ranges.firstIndex(where: { $0.location == passage.range.location }) else { return }
        let tokens = ranges.map { (passage.text as NSString).substring(with: $0) }
        let printed = WordSigns.signs(tokens: tokens, index: index).filter { !["sujood", "hizb"].contains($0.key) }
        let endsAyah = !tokens[(index + 1)...].contains { $0.contains(where: \.isLetter) }
        if row.readings.contains(.keepGoing) { row.signs += printed.filter { $0.key == "shortPause" } }
        if row.readings.contains(.stop) {
            row.signs += printed.filter { $0.key != "shortPause" }
            if endsAyah { row.signs += StopSignInfo.all.filter { $0.key == "ayahEnd" } }
            row.hasNoSign = printed.isEmpty && !endsAyah
        }
    }

    /// What each way of reading does to the word's end, whatever the switches write of it.
    private func captions(into next: TajweedStore.NextWord?) -> (each: [Reading: String], both: String) {
        guard WordSimplifier.latin(word, context: .stop()) != nil else {
            // الٓمٓ ٱللَّهُ (3:1): the one opening the next ayah changes.
            let joins = next.map { $0.text.unicodeScalars.first?.value == 0x0671 } ?? false
            let names = String(localized: "Each letter is read by its name")
            let on = joins ? names + "\n" + String(localized: "Reading on, its last meem takes a fatha: miimal-laahu") : names
            return ([.alone: names, .keepGoing: on, .stop: names], on)
        }
        let stopping = Set(WordSimplifier.simplify(word, options: .init(), context: .stop(startVowel)).changes.map(\.kind))
        let hasTaa = word.unicodeScalars.contains { $0 == "\u{0629}" }
        let taa = String(localized: "Taa marbuuTah read as t")
        let juncture = WordSimplifier.juncture(word, into: next?.text)

        let on: String?
        switch juncture {
        case .longDropped: on = String(localized: "The long vowel is not read")
        case .kasra: on = String(localized: "The tanween's noon takes a kasra")
        case .merges: on = String(localized: "The end merges into the next word")
        case .meem: on = String(localized: "A noon before a baa is read as a meem")
        case .hidesNoon: on = String(localized: "The noon is hidden before the next word")
        case .hidesMeem: on = String(localized: "The meem is hidden before the next word")
        case .stretches: on = String(localized: "The long vowel is stretched for the next word’s hamza")
        // Its sign, under this line, says it.
        case .pauses: on = nil
        case .plain:
            // Nothing happens to this word, but the two are read as one when the next opens on a connecting alif.
            let joined = WordSimplifier.opensOnWasl(next?.text)
                ? String(localized: "Read straight into the next word: its connecting alif is not said") : nil
            on = hasTaa ? [taa, joined].compactMap { $0 }.joined(separator: "\n")
                : joined ?? String(localized: "The next word does not change it")
        }
        let into: String?
        switch next?.place {
        case .nextAyah?: into = String(localized: "Into the next ayah")
        case .basmalah?: into = String(localized: "Into the basmalah, and on into the next surah")
        case .nextSurah?: into = String(localized: "Into the next surah, which has no basmalah")
        case .sameAyah?, nil: into = nil
        }

        var stop: String
        if hasTaa {
            stop = String(localized: "Taa marbuuTah read as h")
        } else if juncture == .longDropped {
            stop = String(localized: "The long vowel is read, two counts")
        } else if !stopping.isDisjoint(with: [.stopLongVowel, .stopYaa]) {
            stop = String(localized: "The word ends on a long vowel")
        } else if stopping.contains(.stopTanweenFath) {
            stop = String(localized: "The tanween read as a long aa")
        } else if stopping.contains(.stopTanween) {
            stop = String(localized: "The tanween dropped")
        } else if stopping.contains(.stopMadd) {
            stop = String(localized: "The long vowel at two counts")
        } else if stopping.contains(.stopClear) {
            stop = String(localized: "The last letter read plainly")
        } else if stopping.contains(.stopAlif) {
            stop = String(localized: "The last alif is read")
        } else if !stopping.isDisjoint(with: [.stopVowel, .stopSilah]) {
            stop = String(localized: "The last vowel dropped")
        } else {
            stop = String(localized: "Read the same")
        }
        switch WordSimplifier.held(atStopOf: word) {
        case .longVowel: stop += "\n" + String(localized: "Long vowel before it: 2, 4 or 6 counts")
        case .softLetter: stop += "\n" + String(localized: "Soft letter before it: 2, 4 or 6 counts")
        case nil: break
        }
        let alone = String(localized: "Its own ending, before the next word changes it")
        return ([.alone: hasTaa ? alone + "\n" + taa : alone, .keepGoing: [on, into].compactMap { $0 }.joined(separator: "\n"), .stop: stop],
                String(localized: "Read the same either way"))
    }

    // MARK: Body

    var body: some View {
        let content = self.content()

        VStack(alignment: .leading, spacing: 14) {
            StudyCard(title: String(localized: "THE WORD, SIMPLIFIED")) {
                VStack(spacing: 14) {
                    if let print { printed(print) }
                    readings(content)
                    if content.underlines || !content.ways.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            if content.ways.contains(.keepGoing) {
                                underlineKey(color(of: .keepGoing), Text("What changes when you keep going"))
                            }
                            if content.ways.contains(.stop) {
                                underlineKey(color(of: .stop), Text("What changes when you stop here"))
                            }
                            if content.underlines {
                                underlineKey(accent, Text("Underlined in both: the letters Simple writes differently or leaves out."))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if offersTajweed {
                        Divider()
                        SettingsToggle(String(localized: "Tajweed Colors"), isOn: tajweedSwitch)
                        // Under its switch: over it, the key took the switch from under the finger as it went.
                        if showsTajweed { ruleKey(content) }
                    }
                }
            }

            if content.beats.count > 1 {
                StudyCard(title: String(localized: "SOUND IT OUT")) {
                    VStack(alignment: .leading, spacing: 10) {
                        WrappingHStack(spacing: 6, lineSpacing: 6, alignment: .leading) {
                            ForEach(content.beats, id: \.beat.id) { beat, text in
                                VStack(spacing: 2) {
                                    Text(text)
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

                        Text(content.beats.map(\.beat.latin).joined(separator: " · "))
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity)
                        Text("The word on its own, started on and stopped on, a beat at a time: each beat opens on a letter with a vowel.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            // The simple word a letter at a time, as the Tajweed tab walks the mushaf's (Abu, 2026-12-29: "maybe
            // something similar for simple mode"): each letter's shape, its sound, where it is said and its marks,
            // and the letter opens its page. No rule is painted on a simple word, so the card speaks of none.
            if !content.spelled.isEmpty {
                WordLetterWalkthrough(
                    steps: TajweedStore.shared.wordSteps(surah: 0, ayah: 0, text: content.spelled,
                                                         wordRange: NSRange(location: 0, length: content.spelled.utf16.count),
                                                         painted: false),
                    causes: [:], notes: [], weights: [], endsAyah: false,
                    fontName: simpleFontName,
                    isOpen: lettersOpen,
                    plain: true
                )
            }

            if !content.changes.isEmpty {
                StudyCard(title: String(localized: "WHAT CHANGED")) {
                    // Columns, so the arrows stand under each other whatever the letters' widths.
                    Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 10) {
                        ForEach(content.changes) { change in
                            changeRow(change)
                        }
                    }
                }
            }

            if let print, !print.signs.isEmpty {
                StudyCard(title: String(localized: "WHAT NO LETTER SHOWS")) {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(print.signs, id: \.self) { sign in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(QiraatLetters.names(of: [sign]).first ?? "")
                                    .font(.subheadline.weight(.medium))
                                Text(QiraatLetters.explained(sign))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }

            StudyCard(title: String(localized: "HOW SIMPLE")) {
                VStack(alignment: .leading, spacing: 4) {
                    SettingsToggle(String(localized: "Letters apart"),
                                   caption: String(localized: "A space between the letters, as Arabic Beginner Mode writes them"),
                                   isOn: apartSwitch)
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
                    SettingsToggle(String(localized: "Merged letters as read"),
                                   caption: "\u{200E}" + String(localized: "مِن رَّبِّ written مِرۡ رَبِّ"), isOn: $merged)
                    SettingsToggle(String(localized: "Connecting alif as a hamza"),
                                   caption: String(localized: "Written as a hamza with the vowel you start the word on"), isOn: $waslAlif)
                    SettingsToggle(String(localized: "Everyday print marks"),
                                   caption: String(localized: "A round sukoon and the usual tanween, as books print them"),
                                   isOn: $printMarks)
                }
            }
        }
    }

    /// The word as its own print has it, over the same word in the signs the rows below are written in.
    private func printed(_ print: Print) -> some View {
        VStack(spacing: 4) {
            Text("In \(print.name)'s print")
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
            Text(print.word)
                .font(.custom(print.fontName, size: 30))
                .arabicFontDesign(custom: true)
                .fixedSize(horizontal: false, vertical: true)
            Text("Below it is the same word in the signs of Hafs's print, which a beginner learns first.")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    // MARK: The rows

    private enum Arrangement {
        /// Normal and Simple side by side.
        case beside
        /// Side by side, but for the row that shows two words.
        case nextWordUnder
        /// One under the other.
        case under
    }

    /// A row for each way of reading. Every card on the page is as tall as the tallest word needs, and the words
    /// share one size, the largest at which they fit (Abu, 2026-12-22: "why are these different heights? I
    /// thought we said never to do that", of one card as tall as the two beside it).
    private func readings(_ content: Content) -> some View {
        let size = CGFloat(settings.fontArabicSize)
        return ViewThatFits(in: .horizontal) {
            rows(content, size: size + 6, .beside)
            rows(content, size: size, .beside)
            rows(content, size: size, .nextWordUnder)
            rows(content, size: max(size - 6, 20), .nextWordUnder)
            rows(content, size: size, .under)
        }
    }

    private func rows(_ content: Content, size: CGFloat, _ arrangement: Arrangement) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(content.rows) { row in
                VStack(alignment: .leading, spacing: 6) {
                    // The words decide what fits, not the lines over them.
                    rowHeading(row).frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, alignment: .leading)
                    if arrangement == .under || (arrangement == .nextWordUnder && row.latin?.next != nil) {
                        ForEach(row.forms) { form in
                            tile(form, beside: arrangement == .under ? [] : [form], all: content.forms, size: size)
                        }
                    } else {
                        HStack(spacing: 8) {
                            ForEach(row.forms) { form in
                                tile(form, beside: row.forms, all: content.forms, size: size)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func rowHeading(_ row: Row) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    rowTitle(row).fixedSize()
                    Spacer(minLength: 0)
                    rowLatin(row).fixedSize()
                }
                VStack(alignment: .leading, spacing: 2) {
                    rowTitle(row)
                    rowLatin(row)
                }
            }
            if !row.caption.isEmpty {
                QuotedArabicText(row.caption, .caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !row.signs.isEmpty {
                WrappingHStack(spacing: 6, lineSpacing: 6, alignment: .leading) {
                    ForEach(row.signs) { sign in
                        ExplainButton(term: .sign(sign.key)) { signPill(sign) }
                    }
                }
            } else if row.hasNoSign {
                Text("No stop sign here: read on if you can")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// One line of what the underlines say: the underline itself, then its words.
    private func underlineKey(_ color: Color, _ words: Text) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Capsule().fill(color).frame(width: 16, height: 3)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 3 }
                .accessibilityHidden(true)
            words
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func rowTitle(_ row: Row) -> some View {
        HStack(spacing: 6) {
            // The color its own letters are underlined in.
            if let way = row.way {
                Circle().fill(color(of: way)).frame(width: 8, height: 8)
                    .accessibilityHidden(true)
            }
            Text(row.title.localizedUppercase)
                .font(.caption.weight(.semibold))
                .tracking(AppLanguage.letterSpacing(0.5))
                .foregroundStyle(.primary)
        }
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private func rowLatin(_ row: Row) -> some View {
        if let latin = row.latin {
            (Text(latin.word).foregroundColor(.primary) + Text(latin.next.map { " " + $0 } ?? "").foregroundColor(.secondary))
                .font(.subheadline.italic())
                .environment(\.layoutDirection, .leftToRight)
        }
    }

    /// The sign and what it asks, as the Legend words it; a tap raises its card.
    private func signPill(_ sign: StopSignInfo) -> some View {
        HStack(spacing: 6) {
            StopSignGlyph(sign: sign, size: 15, fallback: .caption.weight(.semibold), accent: accent)
                .frame(minWidth: 16, maxHeight: 18)
            Text(sign.gist)
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(minHeight: 30)
        .background(ChipShape(.caption).fill(accent.opacity(0.14)))
        .accessibilityElement(children: .combine)
    }

    /// One word on its card, named under it. Each card is as tall as the tallest word of the page (`all`), and
    /// the ones side by side as wide as the widest of them (`beside`; none: the word shrinks to its card).
    private func tile(_ form: Form, beside: [Form], all: [Form], size: CGFloat) -> some View {
        VStack(spacing: 2) {
            ZStack {
                ForEach(all) { other in
                    wordText(other, size: size).fixedSize().frame(width: 0).hidden().accessibilityHidden(true)
                }
                ForEach(beside) { other in
                    wordText(other, size: size).fixedSize().hidden().accessibilityHidden(true)
                }
                if beside.isEmpty {
                    wordText(form, size: size).minimumScaleFactor(0.5).textSelection(.enabled)
                } else {
                    wordText(form, size: size).fixedSize().textSelection(.enabled)
                }
            }
            ZStack {
                // A name shrunk to fit is shorter, and would make its card shorter.
                formTitle(form).fixedSize().frame(width: 0).hidden().accessibilityHidden(true)
                formTitle(form).minimumScaleFactor(0.6)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(tileGround)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(form.title))
        .accessibilityValue(Text(String(form.text.characters)))
    }

    private func formTitle(_ form: Form) -> some View {
        Text(form.title)
            .font(.caption2.weight(.medium))
            .foregroundStyle(.secondary)
            .lineLimit(1)
    }

    private func wordText(_ form: Form, size: CGFloat) -> some View {
        Text(form.text)
            .font(Font.arabic(form.fontName, size: size))
            .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
            .lineLimit(1)
    }

    private var tileGround: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.secondary.opacity(0.08))
    }

    // MARK: The colors' key

    /// The rules on the page, each once, with the way of reading it belongs to when it is only in one. A tap
    /// raises the Legend's card for it, as everywhere.
    @ViewBuilder
    private func ruleKey(_ content: Content) -> some View {
        let going = keyEntries(content, .keepGoing), stopping = keyEntries(content, .stop)
        var seen = Set<String>()
        let entries = (going + stopping + keyEntries(content, .alone)).filter { seen.insert($0.title).inserted }
        if !entries.isEmpty {
            WrappingHStack(spacing: 6, lineSpacing: 6, alignment: .center) {
                ForEach(entries) { entry in
                    let inGoing = going.contains { $0.title == entry.title }
                    let inStopping = stopping.contains { $0.title == entry.title }
                    let only: Reading? = inGoing && inStopping ? nil : inGoing ? .keepGoing : inStopping ? .stop : .alone
                    if let id = entry.legendRuleID {
                        ExplainButton(term: .rule(id), lessonID: entry.rule.lessonID) { rulePill(entry, only: only) }
                    } else {
                        rulePill(entry, only: only)
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private struct KeyEntry: Identifiable {
        let rule: TajweedWordRule
        let title: String
        let legendRuleID: String?
        var id: String { title }
    }

    /// The rules of one way of reading, each with the Legend card of what set it off here. A soft letter held
    /// at a stop shares the ending madd's color and has its own name (Abu, 2026-12-21: "even madd leen").
    private func keyEntries(_ content: Content, _ reading: Reading) -> [KeyEntry] {
        content.forms(reading).flatMap { form in
            form.rules.map { rule in
                let cause = form.causes[rule]
                let named = cause?.kind == .leenStop ? cause?.named : nil
                let title = AppLanguage.isArabicScript ? named?.arabic : named?.name
                return KeyEntry(rule: rule, title: title ?? rule.englishTitle, legendRuleID: rule.legendRuleID(cause: cause))
            }
        }
    }

    private func rulePill(_ entry: KeyEntry, only: Reading?) -> some View {
        HStack(spacing: 5) {
            Circle().fill(entry.rule.color).frame(width: 8, height: 8)
            Text(entry.title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
            if let only {
                Text(only.title)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(minHeight: 30)
        .background(ChipShape(.caption2).fill(Color.secondary.opacity(0.10)))
        .accessibilityElement(children: .combine)
    }

    /// `text` with what differs from `other` in `color`, whole letters at a time: how the two ways of
    /// reading are told apart while the tajweed colors are off.
    private func lit(_ text: String, against other: String, in color: Color) -> AttributedString {
        guard text != other else { return AttributedString(text) }
        let a = Array(text), b = Array(other)
        var prefix = 0
        while prefix < a.count, prefix < b.count, a[prefix] == b[prefix] { prefix += 1 }
        var suffix = 0
        while suffix < a.count - prefix, suffix < b.count - prefix, a[a.count - 1 - suffix] == b[b.count - 1 - suffix] {
            suffix += 1
        }
        var out = AttributedString(String(a[..<prefix]))
        var middle = AttributedString(String(a[prefix..<(a.count - suffix)]))
        middle.foregroundColor = color
        out += middle
        out += AttributedString(String(a[(a.count - suffix)...]))
        return out
    }

    @ViewBuilder
    private func changeRow(_ change: WordSimplifier.Change) -> some View {
        let words = QuotedArabicText(change.kind.title, .caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        let arrow = Image(systemName: "arrow.left")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.tertiary)
            .accessibilityHidden(true)
        // The letters change from right to left in either interface.
        GridRow(alignment: .center) {
            if layoutDirection == .rightToLeft {
                chip(change, \.before)
                arrow
                chip(change, \.after)
                words
            } else {
                chip(change, \.after)
                arrow
                chip(change, \.before)
                words
            }
        }
    }

    @ViewBuilder
    private func chip(_ change: WordSimplifier.Change, _ side: KeyPath<WordSimplifier.Change, String>) -> some View {
        let isAfter = side == \.after
        Group {
            if change[keyPath: side].isEmpty {
                Text("left out")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ZStack {
                    // Two fonts with lines of their own heights: the pair share the taller one's.
                    chipText(change.before, fontName).frame(width: 0).hidden().accessibilityHidden(true)
                    chipText(change.after, simpleFontName).frame(width: 0).hidden().accessibilityHidden(true)
                    chipText(change[keyPath: side], isAfter ? simpleFontName : fontName)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 1)
                .background(ChipShape(.caption).fill((isAfter ? accent : Color.secondary).opacity(0.13)))
            }
        }
        .gridColumnAlignment(.center)
    }

    private func chipText(_ text: String, _ font: String) -> some View {
        Text(text)
            .font(Font.arabic(font, size: 20))
            .arabicFontDesign(custom: settings.quranUsesCustomArabicFace)
            .fixedSize()
    }
}
#endif
