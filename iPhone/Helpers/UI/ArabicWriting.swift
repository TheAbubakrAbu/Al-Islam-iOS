import Foundation

/// How the Arabic outside the Quran is written on the screen: its punctuation set right, and its sukoon and madd in
/// the mushaf's writing (Abu, 2026-12-25: "Punctuation is weird for Hadith and islam", "normal sukoon becomes Quranic
/// sukoon for Hadith and Islam", "Same thing with madd signs outside of Quran آ", "so it matches Quran").
///
/// DISPLAY only, applied by the doors every text already passes through (`HadithTashkeel` for the narrations,
/// `IslamTashkeel` for the rest). The stored texts stay as their books have them: the chains, the quotations and the
/// search all point into those by position, so spans worked out over a stored text are moved onto the written one.
/// What is copied or shared is never respelled either.
///
/// - `signs`: 55 of every 100 hadiths came with a space before the comma, spaces inside the quotes, or an English
///   comma. For everyone, no switch.
/// - `typing`: slips of the typing, for everyone, no switch. It is apart from `signs` because an English sentence keeps its
///   commas and still has its Arabic set right. A word with the mushaf's own signs is left alone:
///   - a vowel typed after its alif (لاَ, إِلاَّ, رَجُلاً, seven of the hadith books) goes back to its letter: لَا, إِلَّا, رَجُلًا;
///   - a vowel typed after a space (مُسْلِم ٌ, most of them in Bulugh al-Maram) goes back to its word;
///   - عَلَيهِ and عَنهُ get their sukoon in a text that writes its others: the blessings were voweled without one;
///   - the stroke that only stretches a word (الـمُنْقَلَب, in the explanations) goes, and a mark typed twice (قَوْلِهِِ) is written once;
///   - a yaa typed without its dots (رَضِىَ, شَىْءٍ, أَبِى) gets them: `isYaa` says how it is told from the alif of هُدَى.
/// - `sukoon`: ْ becomes ۡ (`Settings.quranicSukoon`). In the mushaf the two are not two looks of one mark: ۡ says the
///   letter has no vowel, ْ says the letter is not read. So the ْ of a silent letter stays (كَفَرُواْ, أُوْلَئِكَ), and
///   the few on a long vowel (فِيْ, قُوْلُوا) go, since the mushaf writes nothing there.
/// - `madd`: آ becomes what the mushaf writes, which has no آ at all (`Settings.quranicMadd`): ءَامَنَ, ٱلۡأٓخِرَة,
///   بِـَٔايَة. The mushaf does have a madd sign over an alif (مَآ أُنزِلَ, جَآءَ, ٱلضَّآلِّينَ). It is typed with the same
///   characters as a hadith's آ once that is taken apart (`decomposingAlefMadda`), and it stays.
///
/// With `signs` goes one thing more, for the one book that has it: the editor's footnotes in Bulugh al-Maram. The number
/// in the hadith is raised (أَحْمَدُ¹) and each note begins a line (`Notes`); the reading row draws them apart (`HadithNotes`).
///
/// An ayah comes out of all this exactly as it went in, which `ArabicWritingTests` checks for every ayah of every
/// reading. The rules, with the counts behind them: Docs/Quran/Quran Spelling and Letter Colors.md, section 6.
enum ArabicWriting {
    struct Style: OptionSet {
        let rawValue: Int
        static let signs = Style(rawValue: 1)
        static let sukoon = Style(rawValue: 2)
        static let madd = Style(rawValue: 4)
        static let typing = Style(rawValue: 8)
        /// What every text outside the Quran gets, whatever the switches say.
        static let always: Style = [.signs, .typing]
    }

    /// How much of a text is being written, which decides what its quotes can say. A preview is the opening of a longer
    /// one, where a quote may open and not close; a search's window is a passage from the middle, where the first quote
    /// may be a closing one, so they keep their marks there.
    enum Extent { case whole, opening, passage }

    static func written(_ text: String, _ style: Style, extent: Extent = .whole) -> String {
        guard needsWriting(text, style) else { return text }
        var writer = Writer(Array(text.utf16), style: style, extent: extent)
        writer.run()
        return writer.changes.isEmpty ? text : String(decoding: writer.out, as: UTF16.self)
    }

    /// The same, with `spans` (UTF-16, over `text`) moved onto what comes out.
    static func written(_ text: String, spans: [NSRange], _ style: Style, extent: Extent = .whole) -> (text: String, spans: [NSRange]) {
        guard needsWriting(text, style) else { return (text, spans) }
        var writer = Writer(Array(text.utf16), style: style, extent: extent)
        writer.run()
        guard !writer.changes.isEmpty else { return (text, spans) }
        return (String(decoding: writer.out, as: UTF16.self), spans.compactMap(writer.moved))
    }

    /// Where an editor's notes begin in a narration's text, in UTF-16; nil where it has none.
    static func notesStart(in text: String) -> Int? {
        guard text.utf8.contains(0xE2) else { return nil }
        return Notes(Array(text.utf16)).start
    }

    /// Whether any of this can apply: most labels are English, or a title with neither a sign nor a sukoon in it.
    private static func needsWriting(_ text: String, _ style: Style) -> Bool {
        guard !style.isEmpty else { return false }
        // Every Arabic letter and mark this looks at is two UTF-8 bytes that begin with D8 to DB.
        return text.utf8.contains { (0xD8...0xDB).contains($0) }
    }
}

// MARK: - A yaa typed without its dots

/// Some of the books type ى for ي: رَضِىَ, شَىْءٍ, أَبِى. The writer gives it its dots, and the searches read it as the yaa it is
/// (every search fold makes a ى an alif, for هُدَى, so شَىْءٍ was found under شا and رضي الله missed 5,821 hadiths).
/// `HadithFold.arabic` has the same rule in its own words, since the packs' search text is built with that file alone;
/// `DotlessYaaTests` holds the two together.
extension ArabicWriting {
    /// `text` with every ى that is certainly a yaa written ي. One character for one, of the same size in memory, so every
    /// position in the text is what it was.
    static func dottingYaas(_ text: String) -> String {
        guard hasDotlessYaa(text) else { return text }
        var units = Array(text.utf16)
        let yaas = units.indices.filter { units[$0] == Unit.dotlessYaa && isYaa($0, in: units) }
        guard !yaas.isEmpty else { return text }
        for index in yaas { units[index] = Unit.yaa }
        return String(decoding: units, as: UTF16.self)
    }

    /// Whether a text has a ى at all: its two bytes, looked for without reading the text as characters.
    static func hasDotlessYaa(_ text: String) -> Bool {
        text.utf8.withContiguousStorageIfAvailable { bytes in
            guard let base = bytes.baseAddress else { return false }
            return memmem(base, bytes.count, [0xD9, 0x89] as [UInt8], 2) != nil
        } ?? text.utf16.contains(Unit.dotlessYaa)
    }

    /// Whether the ى at `index` is a yaa: it carries a vowel of its own (رَضِىَ, شَىْءٍ, عَلَىَّ), it lengthens a kasra (أَبِى, فِى),
    /// or a hamza stands after it (امرىء). Not where the vowel is a slip on a real alif maqsurah (عَلَىَ, يَحْيَىِ, حَتَّىَّ), not in
    /// هُدىً, whose fathatan is the letter's before it, and never in a word with a sign only the mushaf has.
    static func isYaa(_ index: Int, in units: [UInt16]) -> Bool {
        var end = index + 1
        while end < units.count, Unit.isVowelMark(units[end]) { end += 1 }
        let own = units[index + 1..<end], next = end < units.count ? units[end] : Unit.space
        guard !Unit.isMark(next) else { return false }
        var start = index
        while start > 0, Unit.isMark(units[start - 1]) || units[start - 1] == Unit.tatweel { start -= 1 }
        let before = units[start..<index]
        guard !before.contains(where: { $0 == Unit.smallAlif || Unit.isQuranOnly($0) }) else { return false }
        guard own.contains(where: { $0 != Unit.fathatan }) else {
            return before.contains(Unit.kasra) || (own.isEmpty && next == Unit.hamza)
        }
        // After an alif it is always a yaa (مَوْلاَىَ, خَطَايَاىَ), whatever that alif was given.
        guard start > 0, Unit.isLetter(units[start - 1]), !Unit.isAlif(units[start - 1]), before.contains(Unit.fatha) else { return true }
        let letter = units[start - 1]
        if own.contains(Unit.shaddah) { return letter != Unit.taa || !before.contains(Unit.shaddah) }
        return !own.contains(Unit.fatha) && !(own.contains(Unit.kasra) && letter == Unit.yaa)
    }

    /// The other ways to read what a reader typed with a ى that nothing says is a yaa: رضى is رضا and, on many keyboards,
    /// رضي. Empty for the words that only ever end in an alif (على, صلى, موسى), and past three such words.
    static func yaaSpellings(of typed: String) -> [String] {
        guard hasDotlessYaa(typed) else { return [] }
        let text = dottingYaas(typed)
        var spellings = [text]
        var open = 0
        for word in text.split(whereSeparator: { $0.isWhitespace }) where hasDotlessYaa(String(word)) && open < 3 {
            let letters = String(String.UnicodeScalarView(word.unicodeScalars.filter { Unit.isLetter(UInt16(truncatingIfNeeded: $0.value)) }))
            guard letters.hasSuffix("ى"), !alwaysAlif.contains(letters),
                  !(letters.hasPrefix("و") || letters.hasPrefix("ف")) || !alwaysAlif.contains(String(letters.dropFirst())) else { continue }
            open += 1
            let offset = text.unicodeScalars.distance(from: text.startIndex, to: word.unicodeScalars.lastIndex(of: "ى")!)
            spellings += spellings.map { spelling in
                var scalars = Array(spelling.unicodeScalars)
                scalars[offset] = "ي"
                return String(String.UnicodeScalarView(scalars))
            }
        }
        return Array(spellings.dropFirst())
    }

    private static let alwaysAlif: Set<String> = [
        "على", "إلى", "الى", "حتى", "صلى", "تعالى", "موسى", "عيسى", "يحيى", "نهى", "مولى", "أتى", "اتى", "رأى", "راى", "بلى",
        "قضى", "روى", "أرى", "ارى", "ترى", "يرى", "متى", "معنى", "أخرى", "اخرى", "المثنى", "يعلى", "الأعلى", "الاعلى",
    ]
}

private extension ArabicWriting {
    enum Unit {
        static let space: UInt16 = 0x20, newline: UInt16 = 0x0A, tatweel: UInt16 = 0x0640
        static let fathatan: UInt16 = 0x064B, fatha: UInt16 = 0x064E, damma: UInt16 = 0x064F, kasra: UInt16 = 0x0650, shaddah: UInt16 = 0x0651
        static let sukoon: UInt16 = 0x0652, quranicSukoon: UInt16 = 0x06E1
        static let smallAlif: UInt16 = 0x0670
        static let madda: UInt16 = 0x0653, hamzaAbove: UInt16 = 0x0654
        static let hamza: UInt16 = 0x0621, alifMadda: UInt16 = 0x0622, alifHamza: UInt16 = 0x0623
        static let taa: UInt16 = 0x062A, ayn: UInt16 = 0x0639, faa: UInt16 = 0x0641, noon: UInt16 = 0x0646, haa: UInt16 = 0x0647
        static let alif: UInt16 = 0x0627, laam: UInt16 = 0x0644, waw: UInt16 = 0x0648, wasla: UInt16 = 0x0671
        static let hamzaUnder: UInt16 = 0x0625, hamzaBelow: UInt16 = 0x0655
        static let yaa: UInt16 = 0x064A, dotlessYaa: UInt16 = 0x0649
        static let opening: UInt16 = 0x00AB, closing: UInt16 = 0x00BB
        static let comma: UInt16 = 0x060C, semicolon: UInt16 = 0x061B, question: UInt16 = 0x061F
        static let colon: UInt16 = 0x3A, period: UInt16 = 0x2E, hyphen: UInt16 = 0x2D

        static func isLetter(_ u: UInt16) -> Bool {
            switch u {
            case 0x0621...0x063A, 0x0641...0x064A, 0x066E, 0x066F, 0x0671...0x06D3, 0x06D5, 0x06EE, 0x06EF, 0x06FA...0x06FF: return true
            default: return false
            }
        }

        static func isMark(_ u: UInt16) -> Bool {
            switch u {
            case 0x064B...0x065F, 0x0670, 0x06D6...0x06DC, 0x06DF...0x06E8, 0x06EA...0x06ED, 0x08D3...0x08FF: return true
            default: return false
            }
        }

        /// The marks every book types: the tanweens, the vowels, the shaddah and the sukoon.
        static func isVowelMark(_ u: UInt16) -> Bool { (0x064B...0x0652).contains(u) }

        /// A sign only the mushaf's writing has: the word is an ayah's already, and stays as it is.
        static func isQuranOnly(_ u: UInt16) -> Bool {
            switch u {
            case 0x06D6...0x06ED, 0x0656, 0x0657, 0x065E, 0x08F0...0x08F2: return true
            default: return false
            }
        }

        static func isWord(_ u: UInt16) -> Bool { isLetter(u) || isMark(u) || u == tatweel }
        static func isHamza(_ u: UInt16) -> Bool { (0x0621...0x0626).contains(u) && u != 0x0622 }
        static func isAlif(_ u: UInt16) -> Bool { u == alif || u == wasla }
        /// The letters that stand before a word as words of their own: وَ فَ بِ لِ كَ, and the article's two.
        static func isPrefix(_ u: UInt16) -> Bool { [0x0648, 0x0641, 0x0628, 0x0644, 0x0643, alif, wasla].contains(u) }
        static func isDigit(_ u: UInt16) -> Bool { (0x30...0x39).contains(u) || (0x0660...0x0669).contains(u) || (0x06F0...0x06F9).contains(u) }

        /// The letters nothing joins after: the hamza of a آ behind one of these stands by itself.
        static func joinsNext(_ u: UInt16) -> Bool {
            switch u {
            case 0x0621...0x0625, 0x0627, 0x0629, 0x062F...0x0632, 0x0648, 0x0649, 0x0671...0x0673, 0x0675...0x0677, 0x0688...0x0699, 0x06C0,
                 0x06C3...0x06CB, 0x06CF, 0x06D2, 0x06D3, 0x06D5: return false
            default: return true
            }
        }

        /// Marks of direction, which take no room and which the texts put around their signs.
        static let rightToLeft: UInt16 = 0x200F
        static func isDirection(_ u: UInt16) -> Bool { u == 0x200E || u == 0x200F || u == 0x061C }
        static func isSpace(_ u: UInt16) -> Bool { u == space || u == 0xA0 }
        static func isQuote(_ u: UInt16) -> Bool { u == 0x22 || u == 0x201C || u == 0x201D }
        static func isDash(_ u: UInt16) -> Bool { u == hyphen || u == 0x2013 }
        static func opensBracket(_ u: UInt16) -> Bool { u == 0x28 || u == 0x5B || u == 0x7B || u == opening || u == 0xFD3F }
        static func closesBracket(_ u: UInt16) -> Bool { u == 0x29 || u == 0x5D || u == 0x7D || u == closing || u == 0xFD3E }
        /// ¹ for 1: the number of a footnote.
        static func raised(_ digit: UInt16) -> UInt16 {
            switch digit {
            case 0x31: return 0xB9
            case 0x32, 0x33: return 0xB2 + (digit - 0x32)
            default: return 0x2070 + (digit - 0x30)
            }
        }
        static func isRaised(_ u: UInt16) -> Bool { u == 0xB9 || u == 0xB2 || u == 0xB3 || (0x2070...0x2079).contains(u) }

        /// The signs that lean on the word before them.
        static func isStop(_ u: UInt16) -> Bool {
            switch u {
            case comma, semicolon, question, colon, period, 0x2C, 0x3B, 0x3F, 0x21, 0x2026: return true
            default: return false
            }
        }
    }

    /// An editor's notes in a narration's own text (Bulugh al-Maram, 1,728 of its 1,767 hadiths): "رَوَاهُ أَحْمَدُ 1 ." in the
    /// hadith and, run on behind it, "1 - صحيح. رواه ...". Both are told by the marks of direction they were typed with.
    struct Notes {
        struct Opener { let number: Range<Int>, end: Int }
        /// The digits that send the reader to a note.
        private(set) var marks: Set<Int> = []
        /// The notes, by where the air before each begins.
        private(set) var openers: [Int: Opener] = [:]
        /// Where the first note's number stands.
        private(set) var start: Int?

        init(_ units: [UInt16]) {
            guard units.contains(Unit.rightToLeft) else { return }
            func unit(_ i: Int) -> UInt16? { units.indices.contains(i) ? units[i] : nil }
            func isAir(_ i: Int) -> Bool { unit(i).map { Unit.isSpace($0) || Unit.isDirection($0) } == true }
            var depth = 0, i = 0
            while i < units.count {
                guard Unit.isDigit(units[i]) else {
                    if Unit.opensBracket(units[i]) { depth += 1 } else if Unit.closesBracket(units[i]) { depth = max(0, depth - 1) }
                    i += 1
                    continue
                }
                var end = i + 1
                while end < units.count, Unit.isDigit(units[end]) { end += 1 }
                defer { i = end }
                guard end - i <= 2, units[i..<end].allSatisfy({ $0 < 0x80 }) else { continue }
                if i == 0 || (unit(i - 1) == Unit.rightToLeft && (start != nil || unit(i - 2) == Unit.rightToLeft)),
                   unit(end) == Unit.space, unit(end + 1) == Unit.rightToLeft, unit(end + 2) == Unit.hyphen {
                    var air = i, close = end + 3
                    while isAir(air - 1) { air -= 1 }
                    while isAir(close) { close += 1 }
                    // "1 - . صحيح": a full stop typed before the note's first word.
                    if unit(close) == Unit.period, isAir(close + 1) {
                        close += 1
                        while isAir(close) { close += 1 }
                    }
                    openers[air] = Opener(number: i..<end, end: close)
                    if start == nil { start = i }
                } else if start == nil, depth == 0, i > 0, unit(end) == Unit.rightToLeft,
                          unit(end + 1).map({ Unit.isSpace($0) || Unit.isDirection($0) || Unit.isStop($0) || Unit.isDash($0) || $0 == Unit.newline }) ?? true {
                    marks.formUnion(i..<end)
                }
            }
        }
    }

    /// One pass over the text: words, the gaps between them, and the signs. Every change is noted, so a span can follow.
    struct Writer {
        struct Change { let start: Int, end: Int, outStart: Int, outEnd: Int }

        let units: [UInt16]
        let style: Style
        /// Off where the text has Latin letters: an English sentence keeps its own commas.
        private let writesSigns: Bool
        /// Whether this text's straight quotes pair up, so each is known to open or to close.
        private let quotesPair: Bool
        private(set) var out: [UInt16] = []
        private(set) var changes: [Change] = []
        private var quotesSeen = 0
        /// The last sign or letter written, past marks of direction; nil at the start of a line. `spaced` is whether a
        /// space has been written since.
        private var last: UInt16?
        private var spaced = false
        /// Letters in the word just written.
        private var lettersBefore = 0
        private let notes: Notes

        init(_ units: [UInt16], style: Style, extent: Extent) {
            self.units = units
            self.style = style
            let latin = units.contains { (0x41...0x5A).contains($0) || (0x61...0x7A).contains($0) }
            writesSigns = style.contains(.signs) && !latin
            quotesPair = writesSigns && Self.quotesPair(units, extent: extent)
            notes = writesSigns ? Notes(units) : Notes([])
            out.reserveCapacity(units.count + 16)
        }

        mutating func run() {
            var i = 0
            while i < units.count {
                let unit = units[i]
                if Unit.isWord(unit) {
                    var end = i + 1
                    while end < units.count, Unit.isWord(units[end]) { end += 1 }
                    if unit == Unit.tatweel, end == i + 1, isLoneTatweel(at: i) {
                        dash(at: i, as: Unit.hyphen)
                    } else {
                        word(i..<end)
                    }
                    i = end
                } else if !writesSigns {
                    if Unit.isSpace(unit), let rejoined = floatingMark(after: i..<i + 1) {
                        i = rejoined
                    } else {
                        out.append(unit)
                        i += 1
                    }
                } else if let note = notes.openers[i] {
                    let number = units[note.number].map(Unit.raised)
                    replace(i..<note.end, with: (out.isEmpty ? [] : [Unit.newline]) + number + [Unit.space])
                    (last, spaced) = (number.last, true)
                    i = note.end
                } else if notes.marks.contains(i) {
                    put(Unit.raised(unit), for: i, after: false)
                    i += 1
                } else if Unit.isSpace(unit) || Unit.isDirection(unit) {
                    var end = i + 1
                    while end < units.count, Unit.isSpace(units[end]) || Unit.isDirection(units[end]) { end += 1 }
                    if let rejoined = floatingMark(after: i..<end) {
                        i = rejoined
                    } else {
                        gap(i..<end)
                        i = end
                    }
                } else {
                    sign(at: i)
                    i += 1
                }
            }
        }

        // MARK: Spans

        /// `span` over the text as it lies over what came out; nil when nothing is left of it.
        func moved(_ span: NSRange) -> NSRange? {
            guard span.location >= 0, NSMaxRange(span) <= units.count else { return nil }
            var start = span.location, end = NSMaxRange(span)
            for change in changes {
                let shift = (change.outEnd - change.outStart) - (change.end - change.start)
                if change.end <= span.location {
                    start += shift
                } else if change.start < span.location {
                    start -= span.location - change.start
                }
                if change.start >= NSMaxRange(span) { break }
                if change.end <= NSMaxRange(span) {
                    end += shift
                } else {
                    end += (change.outEnd - change.outStart) - (NSMaxRange(span) - change.start)
                }
            }
            return end > start ? NSRange(location: start, length: end - start) : nil
        }

        private mutating func replace(_ range: Range<Int>, with new: [UInt16]) {
            let start = out.count
            out.append(contentsOf: new)
            changes.append(Change(start: range.lowerBound, end: range.upperBound, outStart: start, outEnd: out.count))
        }

        // MARK: Signs

        /// The next thing written after `index`, past spaces and marks of direction, and whether a space stands before it.
        private func next(after index: Int) -> (unit: UInt16, spaced: Bool)? {
            var i = index + 1, spaced = false
            while i < units.count {
                let unit = units[i]
                if Unit.isSpace(unit) { spaced = true } else if !Unit.isDirection(unit) { return unit == Unit.newline ? nil : (unit, spaced) }
                i += 1
            }
            return nil
        }

        /// The spaces and marks of direction in a row: one space or none, by what stands on each side.
        private mutating func gap(_ range: Range<Int>) {
            guard let first = units[range].firstIndex(where: Unit.isSpace) else {
                out.append(contentsOf: units[range])
                return
            }
            let wanted: Bool
            if let last, let next = next(after: range.upperBound - 1)?.unit {
                wanted = keepsSpace(from: last, to: next, at: range.upperBound)
            } else {
                wanted = false
            }
            var i = range.lowerBound
            while i < range.upperBound {
                if !Unit.isSpace(units[i]) || (wanted && i == first) {
                    out.append(units[i])
                } else {
                    replace(i..<i + 1, with: [])
                }
                i += 1
            }
            if wanted { spaced = true }
        }

        private func keepsSpace(from last: UInt16, to next: UInt16, at index: Int) -> Bool {
            if Unit.opensBracket(last) || Unit.closesBracket(next) || notes.marks.contains(index) { return false }
            if Unit.isQuote(next) { return !(quotesPair && quotesSeen % 2 == 1) }
            guard Unit.isStop(next) else { return true }
            // "..." stands off the word it follows, and "2 : 255" is a reference.
            if next == Unit.period, index + 1 < units.count, units[index + 1] == Unit.period || Unit.isDigit(units[index + 1]) { return true }
            if Unit.isDigit(last) { return next == Unit.colon }
            return !(Unit.isWord(last) || Unit.closesBracket(last) || Unit.isStop(last) || Unit.isQuote(last) || Unit.isDash(last) || Unit.isRaised(last))
        }

        private mutating func sign(at i: Int) {
            let unit = units[i]
            if unit == Unit.newline || unit == 0x0D || unit == 0x2028 || unit == 0x2029 {
                out.append(unit)
                (last, spaced) = (nil, false)
                return
            }
            if Unit.isDash(unit) { return dash(at: i, as: unit) }

            var written = unit
            if Unit.isQuote(unit) {
                quotesSeen += 1
                if quotesPair { written = quotesSeen % 2 == 1 ? Unit.opening : Unit.closing }
            } else if let last, Unit.isWord(last) || next(after: i).map({ Unit.isLetter($0.unit) }) == true {
                switch unit {
                case 0x2C: written = Unit.comma
                case 0x3B: written = Unit.semicolon
                case 0x3F: written = Unit.question
                default: break
                }
            }
            // قَالَ:«مَنْ and قَالَ«مَنْ: a quote opens after a space.
            let needsSpace = written == Unit.opening && !spaced && last.map { Unit.isWord($0) || Unit.isStop($0) || Unit.closesBracket($0) } == true
            put(written, for: i, after: needsSpace)
        }

        private mutating func put(_ unit: UInt16, for i: Int, after space: Bool) {
            if space {
                replace(i..<i + 1, with: [Unit.space, unit])
            } else if unit != units[i] {
                replace(i..<i + 1, with: [unit])
            } else {
                out.append(unit)
            }
            (last, spaced) = (unit, false)
        }

        /// A dash with a space on one side only gets one on the other: "وَسَلَّمَ -فِي" is a closing dash. Before a stop it
        /// has one in front of it and none behind.
        private mutating func dash(at i: Int, as unit: UInt16) {
            let next = next(after: i)
            let before = spaced, after = next?.spaced == true
            guard let last, let next, !Unit.isDigit(last), !Unit.isDigit(next.unit), !Unit.opensBracket(last), !Unit.isDash(next.unit) else {
                return put(unit, for: i, after: false)
            }
            let leans = Unit.isStop(next.unit) || Unit.closesBracket(next.unit) || (quotesPair && Unit.isQuote(next.unit) && quotesSeen % 2 == 1)
            guard leans ? !before : before != after else { return put(unit, for: i, after: false) }
            if before {
                replace(i..<i + 1, with: [unit, Unit.space])
                (self.last, spaced) = (unit, true)
            } else {
                put(unit, for: i, after: true)
            }
        }

        /// al-Bukhari's text sets a long stroke of the pen for a dash: ـ رَضِيَ اللَّهُ عَنْهُ ـ.
        private func isLoneTatweel(at i: Int) -> Bool {
            guard writesSigns, last != nil else { return false }
            let before = i == 0 ? Unit.space : units[i - 1], after = i + 1 < units.count ? units[i + 1] : Unit.space
            return (Unit.isSpace(before) || Unit.isDirection(before) || Unit.isStop(before)) && (Unit.isSpace(after) || Unit.isDirection(after) || Unit.isStop(after))
        }

        /// An even number of quotes, none of which stands the wrong way round for its turn. In the other texts (1 in
        /// 56) one is missing, and guessing where would put a saying's end in the wrong place: they keep their marks.
        private static func quotesPair(_ units: [UInt16], extent: Extent) -> Bool {
            guard extent != .passage else { return false }
            var count = 0
            for (i, unit) in units.enumerated() where Unit.isQuote(unit) {
                count += 1
                var before = i - 1, after = i + 1
                while before >= 0, Unit.isDirection(units[before]) { before -= 1 }
                while after < units.count, Unit.isDirection(units[after]) { after += 1 }
                let leansBack = before >= 0 && !Unit.isSpace(units[before]) && units[before] != Unit.newline && !Unit.isStop(units[before])
                    && !Unit.opensBracket(units[before]) && !Unit.isDash(units[before])
                let leansOn = after < units.count && Unit.isWord(units[after])
                // Leaning on the word before it, a mark closes; on the word after it, it opens.
                if leansBack != leansOn, count % 2 == 1 ? leansBack : leansOn { return false }
            }
            return count > 0 && (count % 2 == 0 || extent == .opening)
        }

        // MARK: Words

        /// مُسْلِم ٌ: a mark typed after a space, where it floats beside the word. It joins the word's last letter, or goes where
        /// that letter has its vowel. Answers where to go on from; nil where `gap` is only a gap.
        private mutating func floatingMark(after gap: Range<Int>) -> Int? {
            guard style.contains(.typing), gap.upperBound < units.count, Unit.isVowelMark(units[gap.upperBound]), gap.lowerBound > 0,
                  units[gap].allSatisfy(Unit.isSpace) else { return nil }
            var letter = gap.lowerBound - 1
            while letter > 0, Unit.isVowelMark(units[letter]) { letter -= 1 }
            guard Unit.isLetter(units[letter]) else { return nil }
            var end = gap.upperBound
            while end < units.count, Unit.isVowelMark(units[end]) { end += 1 }

            // خَادِمًا َ: an alif that only lengthens has no vowel, and the letter before it has its own.
            let isLong = (units[letter] == Unit.alif || units[letter] == Unit.dotlessYaa) && letter > 0 && Unit.isVowelMark(units[letter - 1])
            let own = isLong ? units[letter - 1..<letter] : units[letter + 1..<gap.lowerBound]
            var joined: [UInt16] = []
            for mark in units[gap.upperBound..<end] where !own.contains(mark) && !joined.contains(mark) {
                if mark == Unit.shaddah || !(own + joined).contains(where: { $0 != Unit.shaddah }) { joined.append(mark) }
            }
            let start = out.count
            out.append(contentsOf: joined.map { $0 == Unit.sukoon && style.contains(.sukoon) ? Unit.quranicSukoon : $0 })
            // One change with the letter before it, so a span over the word takes the mark too.
            if let before = changes.last, before.end == gap.lowerBound {
                changes[changes.count - 1] = Change(start: before.start, end: end, outStart: before.outStart, outEnd: out.count)
            } else {
                changes.append(Change(start: gap.lowerBound - 1, end: end, outStart: start - 1, outEnd: out.count))
            }
            // أَنَّ رَسُول َاللَّهِ: the space was the one between the two words.
            if end < units.count, Unit.isLetter(units[end]) {
                replace(end..<end, with: [Unit.space])
                spaced = true
            }
            return end
        }

        /// امرىء, هَانِىءٍ: a ى that only carries the hamza after it (امرئ in today's spelling). The searches read it as a yaa, as they
        /// do ئ, but dots would misspell it. شَىء is not one: its yaa is a letter of its own.
        private func isHamzaSeat(_ index: Int, in range: Range<Int>) -> Bool {
            index > range.lowerBound && index + 1 < range.upperBound && units[index + 1] == Unit.hamza && units[index - 1] != Unit.fatha
        }

        /// Whether this text writes its sukoons at all. Riyad as-Salihin has none, so none is added there.
        private lazy var writesSukoon = units.contains { $0 == Unit.sukoon || $0 == Unit.quranicSukoon }

        /// The yaa of عَلَيهِ or the noon of عَنهُ at `index`, with nothing on it: وَعَلَيهِمَا and عَنهَا too.
        private func isBareOnHim(_ index: Int, in range: Range<Int>) -> Bool {
            let stem = units[index] == Unit.noon ? [Unit.ayn, Unit.fatha] : [Unit.ayn, Unit.fatha, Unit.laam, Unit.fatha]
            let start = index - stem.count
            guard start >= range.lowerBound, units[start..<index].elementsEqual(stem) else { return false }
            let before = units[range.lowerBound..<start]
            return before.isEmpty || before.elementsEqual([Unit.waw, Unit.fatha]) || before.elementsEqual([Unit.faa, Unit.fatha])
        }

        private mutating func word(_ range: Range<Int>) {
            // قَالَ،ثُمَّ: a word after a stop begins after a space. An abbreviation (ا.هـ) is one letter and its stop.
            if writesSigns, !spaced, let last, Unit.isLetter(units[range.lowerBound]),
               last == Unit.closing || last == 0x7D || (Unit.isStop(last) && last != 0x2026 && lettersBefore > 1) {
                replace(range.lowerBound..<range.lowerBound, with: [Unit.space])
            }
            var letters = 0, hasSukoon = false, hasMadda = false, hasSlip = false, isAyah = false, isVoweled = false
            for i in range {
                let unit = units[i]
                if Unit.isLetter(unit) { letters += 1 }
                if unit == Unit.sukoon { hasSukoon = true }
                if unit == Unit.alifMadda || unit == Unit.madda { hasMadda = true }
                // Only the mushaf sets a madd over anything but an alif.
                if Unit.isQuranOnly(unit) || (unit == Unit.madda && units[max(i - 1, range.lowerBound)] != Unit.alif) { isAyah = true }
                let before = i > range.lowerBound ? units[i - 1] : 0
                if Unit.isVowelMark(unit) {
                    isVoweled = true
                    if before == 0 || before == unit || before == Unit.alif || before == Unit.dotlessYaa { hasSlip = true }
                } else if before == Unit.tatweel || (unit == Unit.haa && (before == Unit.noon || before == Unit.yaa))
                            || (unit == Unit.dotlessYaa && before != Unit.fatha) || (unit == Unit.hamza && before == Unit.dotlessYaa) {
                    hasSlip = true
                }
            }
            (last, spaced, lettersBefore) = (units[range.upperBound - 1], false, letters)
            // A letter by itself with its mark is the mark being shown.
            let sukoon = hasSukoon && style.contains(.sukoon), madd = hasMadda && style.contains(.madd)
            let typing = hasSlip && style.contains(.typing)
            guard letters > 1, !isAyah, sukoon || madd || typing else {
                out.append(contentsOf: units[range])
                return
            }
            var i = range.lowerBound, start = i
            while i < range.upperBound {
                let unit = units[i]
                if sukoon, unit == Unit.sukoon, !(typing && (i == start || units[i - 1] == unit)) {
                    switch self.sukoon(at: i, in: range) {
                    case .silent: out.append(unit)
                    case .longVowel: replace(i..<i + 1, with: [])
                    case .noVowel: replace(i..<i + 1, with: [Unit.quranicSukoon])
                    }
                    i += 1
                } else if madd, unit == Unit.alifMadda || (unit == Unit.alif && i + 1 < range.upperBound && units[i + 1] == Unit.madda) {
                    let end = i + (unit == Unit.alifMadda ? 1 : 2)
                    i = self.madd(i..<end, in: range, isVoweled: isVoweled)
                } else if typing, Unit.isVowelMark(unit), i == start || unit == units[i - 1] {
                    // Typed twice, or before the word's first letter, where nothing carries it: "ابْن، ٍوَابْنِ".
                    replace(i..<i + 1, with: [])
                    if i == start { start += 1 }
                    i += 1
                } else if typing, unit == Unit.tatweel, i > range.lowerBound, isVoweled, let next = pastTatweel(from: i, in: range) {
                    replace(i..<next, with: [])
                    i = next
                } else if typing, unit == Unit.dotlessYaa, ArabicWriting.isYaa(i, in: units), !isHamzaSeat(i, in: range) {
                    replace(i..<i + 1, with: [Unit.yaa])
                    i += 1
                } else if typing, unit == Unit.noon || unit == Unit.yaa, i + 1 < range.upperBound, units[i + 1] == Unit.haa,
                          isBareOnHim(i, in: range), writesSukoon {
                    replace(i..<i + 1, with: [unit, style.contains(.sukoon) ? Unit.quranicSukoon : Unit.sukoon])
                    i += 1
                } else if typing, let late = lateVowel(of: i, in: range) {
                    // One change over the letter, its vowel and the alif, so a span that ends among them takes all three:
                    // a laam and its alif are drawn as one shape.
                    replace(i..<late.end, with: late.written)
                    i = late.end
                } else {
                    out.append(unit)
                    i += 1
                }
            }
        }

        /// The letter at `index`, its vowel and its alif as the mushaf orders them, where the vowel was typed after the alif:
        /// لاَ, إِلاَّ, رَجُلاً, هُدىً. Only for a letter left with no vowel of its own. Nil for خَطَايَاىَ, whose yaa is the letter
        /// that has the fatha, and for a waw before a fatha (ادْعُواَ), which is a long vowel and has none.
        private func lateVowel(of index: Int, in range: Range<Int>) -> (end: Int, written: [UInt16])? {
            let letter = units[index]
            guard Unit.isLetter(letter), !Unit.isAlif(letter), letter != Unit.alifMadda else { return nil }
            var alif = index + 1, vowel: UInt16?
            var isDoubled = false
            if alif < range.upperBound, units[alif] == Unit.shaddah { (isDoubled, alif) = (true, alif + 1) }
            guard alif < range.upperBound, units[alif] == Unit.alif || units[alif] == Unit.dotlessYaa else { return nil }
            var end = alif + 1
            while end < range.upperBound, Unit.isMark(units[end]) {
                switch units[end] {
                case Unit.shaddah: isDoubled = true
                case Unit.fatha where vowel == nil, Unit.fathatan where vowel == nil: vowel = units[end]
                default: return nil
                }
                end += 1
            }
            guard let vowel, vowel == Unit.fathatan || (units[alif] == Unit.alif && letter != Unit.waw) else { return nil }
            return (end, [letter] + (isDoubled ? [Unit.shaddah] : []) + [vowel, units[alif]])
        }

        /// Where the strokes at `index` end, if a letter follows them. Before a mark they carry it: بِـَٔايَةٍ, and the mushaf's كـَلَّا.
        /// Only asked in a word with vowels: a bare بـبـب shows the shapes of a letter.
        private func pastTatweel(from index: Int, in range: Range<Int>) -> Int? {
            guard let next = units[index..<range.upperBound].firstIndex(where: { $0 != Unit.tatweel }), Unit.isLetter(units[next]) else { return nil }
            return next
        }

        private enum Sukoon { case noVowel, silent, longVowel }

        /// The letter before `index` in the word, past its marks, and where it is.
        private func letter(before index: Int, in range: Range<Int>) -> Int? {
            var i = index - 1
            while i >= range.lowerBound { if Unit.isLetter(units[i]) { return i }; i -= 1 }
            return nil
        }

        private func has(_ mark: UInt16, on letter: Int, in range: Range<Int>) -> Bool {
            var i = letter + 1
            while i < range.upperBound, !Unit.isLetter(units[i]) { if units[i] == mark { return true }; i += 1 }
            return false
        }

        private func letter(after index: Int, in range: Range<Int>) -> Int? {
            units[index..<range.upperBound].firstIndex(where: Unit.isLetter)
        }

        private func sukoon(at index: Int, in range: Range<Int>) -> Sukoon {
            guard let base = letter(before: index, in: range) else { return .silent }
            let unit = units[base]
            if Unit.isAlif(unit) { return .silent }
            guard unit == Unit.waw || unit == Unit.yaa || unit == Unit.dotlessYaa, let previous = letter(before: base, in: range) else { return .noVowel }
            guard has(unit == Unit.waw ? Unit.damma : Unit.kasra, on: previous, in: range) else { return .noVowel }
            return isSilent(unit, after: previous, at: index, in: range) ? .silent : .longVowel
        }

        /// A waw or yaa the mushaf writes and does not read: أُوْلَئِكَ, أُوْلُو, أُوْلِي (الأُوْلَى, the first, is another
        /// word), and the yaa after a hamza inside a word: نَبَإِيْ, أَفَإِيْن (إِيْمَان begins with its hamza). Beside a small
        /// alif it is an ayah's: لِإِيْلَٰفِ.
        private func isSilent(_ unit: UInt16, after previous: Int, at index: Int, in range: Range<Int>) -> Bool {
            if unit == Unit.waw {
                guard units[previous] == Unit.alifHamza, let laam = letter(after: index, in: range), units[laam] == Unit.laam,
                      let after = letter(after: laam + 1, in: range) else { return false }
                return has(Unit.damma, on: laam, in: range) || has(Unit.kasra, on: laam, in: range) || has(Unit.smallAlif, on: laam, in: range)
                    || Unit.isAlif(units[after]) || Unit.isHamza(units[after]) || units[after] == Unit.alifMadda
            }
            // وَإِيتَآءِيْ, as Warsh and Qaloon are written.
            if units[previous] == Unit.hamza { return true }
            guard units[previous] == Unit.hamzaUnder else { return false }
            return units[range].contains(Unit.smallAlif) || units[range.lowerBound..<previous].contains { Unit.isLetter($0) && !Unit.isPrefix($0) }
        }

        /// The laam of آللَّهِ and آلذَّكَرَيْنِ, read into the letter after it and so typed with no mark of its own.
        private func isBareArticle(at laam: Int, in range: Range<Int>) -> Bool {
            guard units[laam] == Unit.laam, laam + 1 < range.upperBound, Unit.isLetter(units[laam + 1]) else { return false }
            return units[laam + 1] == Unit.laam || has(Unit.shaddah, on: laam + 1, in: range)
        }

        /// Writes the آ at `alif` and answers where to go on from.
        private mutating func madd(_ alif: Range<Int>, in range: Range<Int>, isVoweled: Bool) -> Int {
            // Some type the fatha of the hamza after it: الآَخَرَانِ.
            var end = alif.upperBound
            if end < range.upperBound, units[end] == Unit.fatha { end += 1 }
            let previous = letter(before: alif.lowerBound, in: range)
            func keep() -> Int { out.append(contentsOf: units[alif]); return alif.upperBound }

            guard end == range.upperBound || !Unit.isMark(units[end]) else { return keep() }
            // مَآ and لَآ: at the end of a word this is the madd sign.
            guard let next = letter(after: alif.upperBound, in: range) else { return keep() }
            let vowel = isVoweled ? [Unit.fatha] : []
            // جَآءَ, ٱلضَّآلِّينَ: before a hamza or a doubled letter it is the madd sign too, except where the word begins
            // with it (آللَّهِ, "by Allah?", and آلْآنَ, "now?", which the mushaf writes ءَآللَّهُ and ءَآلۡـَٰٔنَ) or the article
            // stands before it (الآمَّة).
            let isDoubled = has(Unit.shaddah, on: next, in: range)
            let isHamza = Unit.isHamza(units[next]) || has(Unit.hamzaBelow, on: next, in: range) || has(Unit.hamzaAbove, on: next, in: range)
            guard let previous else {
                let asks = isDoubled || isHamza || has(Unit.sukoon, on: next, in: range) || isBareArticle(at: next, in: range)
                let sign = asks ? [Unit.madda] : []
                replace(alif.lowerBound..<end, with: [Unit.hamza] + vowel + [Unit.alif] + sign)
                return end
            }
            let isArticle = units[previous] == Unit.laam && !has(Unit.fatha, on: previous, in: range)
            if isHamza || (isDoubled && !isArticle) || Unit.isHamza(units[previous]) { return keep() }

            if units[previous] == Unit.laam {
                replace(alif.lowerBound..<end, with: [Unit.alifHamza, Unit.madda])
            } else if Unit.joinsNext(units[previous]) {
                replace(alif.lowerBound..<end, with: [Unit.tatweel, Unit.hamzaAbove] + vowel + [Unit.alif])
            } else {
                replace(alif.lowerBound..<end, with: [Unit.hamza] + vowel + [Unit.alif])
            }
            return end
        }
    }
}
