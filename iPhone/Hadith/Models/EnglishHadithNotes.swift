import Foundation

/// The translators' and editors' footnotes in the English hadiths (2026-12-25, Abu: "could we add footnotes for
/// clear Quran and saheeh international and maybe Hadiths if they are supported?"). Mishkat al-Masabih, Sunan
/// an-Nasa'i and a few others came to us with the notes run into the narration; `HadithNotes.json` says where they
/// stand (`Scripts/build_hadith_notes.py`), and a reading row draws the narration by itself, a raised number where
/// each mark was, the notes behind the Footnotes button.
///
/// Drawing only: the stored text, search, the shared pictures and the copied text keep the notes where they were.
/// Places are counted in words, which outlive a rewrite of the packs' letters. An entry whose word counts no longer
/// fit is ignored, and the hadith is drawn as it is stored.
enum EnglishHadithNotes {
    /// What is left of a stored text once the marks and the notes are taken out of it.
    struct Line: Equatable {
        struct Piece: Equatable {
            /// A stretch of the stored text, and where it stands in `text`, in UTF-16 units.
            let stored: NSRange
            let place: Int
        }

        let text: String
        var marks: [FootnoteMark] = []
        let pieces: [Piece]

        /// Spans found in the stored text, moved here. What lay in the words taken out is dropped.
        func spans(_ stored: [NSRange]) -> [NSRange] {
            stored.flatMap { span in
                pieces.compactMap { piece in
                    let shared = NSIntersectionRange(span, piece.stored)
                    guard shared.length > 0 else { return nil }
                    return NSRange(location: piece.place + shared.location - piece.stored.location, length: shared.length)
                }
            }
        }
    }

    final class Parts {
        let narrator: Line
        let text: Line
        let notes: [Footnote]
        /// The notes as lines, for the spans a search found in them.
        let noteLines: [Line]
        /// A caution the reader must not miss, not a footnote: open until it is closed.
        let startsOpen: Bool

        init(narrator: Line, text: Line, notes: [Footnote], noteLines: [Line], startsOpen: Bool) {
            (self.narrator, self.text, self.notes, self.noteLines, self.startsOpen) = (narrator, text, notes, noteLines, startsOpen)
        }
    }

    // MARK: The file

    struct Entry {
        struct Mark {
            let line: Int
            let word: Int
            let sign: String
        }

        struct Note {
            let words: Range<Int>
            let marks: [Mark]
        }

        let wordCounts: [Int]
        let notes: [Note]
        /// Marks whose note the source lost.
        let orphans: [Mark]
        /// Words printed twice.
        let dropped: [Range<Int>]
        let startsOpen: Bool

        init?(_ json: [String: Any]) {
            guard let counts = json["w"] as? [Int], counts.count == 2 else { return nil }
            func marks(_ list: ArraySlice<Any>) -> [Mark]? {
                let list = Array(list)
                guard list.count % 3 == 0 else { return nil }
                var out: [Mark] = []
                for at in stride(from: 0, to: list.count, by: 3) {
                    guard let line = list[at] as? Int, let word = list[at + 1] as? Int, let sign = list[at + 2] as? String,
                          counts.indices.contains(line), (0..<counts[line]).contains(word) else { return nil }
                    out.append(Mark(line: line, word: word, sign: sign))
                }
                return out
            }
            func words(_ first: Any, _ count: Any) -> Range<Int>? {
                guard let first = first as? Int, let count = count as? Int, first >= 0, count > 0, first + count <= counts[1] else { return nil }
                return first..<(first + count)
            }
            var notes: [Note] = []
            for list in json["n"] as? [[Any]] ?? [] {
                guard list.count >= 2, let place = words(list[0], list[1]), let marks = marks(list.dropFirst(2)) else { return nil }
                notes.append(Note(words: place, marks: marks))
            }
            guard let orphans = marks((json["x"] as? [Any] ?? [])[...]) else { return nil }
            let twice = json["d"] as? [Any] ?? []
            guard twice.count % 2 == 0 else { return nil }
            let dropped = stride(from: 0, to: twice.count, by: 2).compactMap { words(twice[$0], twice[$0 + 1]) }
            guard dropped.count * 2 == twice.count else { return nil }
            (wordCounts, self.notes, self.orphans, self.dropped) = (counts, notes, orphans, dropped)
            startsOpen = json["o"] as? Int == 1
        }
    }

    /// Per book, per number in the book. Read once, on the first hadith drawn (15 KB, a millisecond or two).
    static let entries: [String: [Int: Entry]] = {
        guard let url = ShippedFile.url("HadithNotes", "json", subdirectories: ["Hadith", "Data/Hadith", nil]),
              let data = ShippedFile.data(at: url),
              let books = try? JSONSerialization.jsonObject(with: data) as? [String: [String: [String: Any]]] else { return [:] }
        return books.mapValues { book in
            var out: [Int: Entry] = [:]
            for (id, json) in book {
                if let id = Int(id), let entry = Entry(json) { out[id] = entry }
            }
            return out
        }
    }()

    // MARK: A hadith

    private static let cache: NSCache<NSString, Parts> = {
        let cache = NSCache<NSString, Parts>()
        cache.countLimit = 60
        return cache
    }()

    /// The hadith's narration and notes, or nil where it has neither a note nor a mark to leave out.
    static func parts(slug: String, idInBook: Int, narrator: String, text: String) -> Parts? {
        guard let entry = entries[slug]?[idInBook] else { return nil }
        let key = "\(slug):\(idInBook):\(narrator.utf16.count):\(text.utf16.count)" as NSString
        if let known = cache.object(forKey: key) { return known }
        guard let parts = parts(entry, narrator: narrator, text: text) else { return nil }
        cache.setObject(parts, forKey: key)
        return parts
    }

    static func parts(_ entry: Entry, narrator: String, text: String) -> Parts? {
        let stored = [narrator as NSString, text as NSString]
        let words = stored.map(words(of:))
        guard words.map(\.count) == entry.wordCounts else { return nil }

        // Numbered where a mark leads to a note, in the text or in the chapter's heading over it (`HeadingNoteMarks`):
        // a note there begins with a number of its own.
        var numbered = entry.notes.contains { !$0.marks.isEmpty }
        var marks: [(mark: Entry.Mark, number: Int?)] = entry.orphans.map { ($0, nil) }
        for (index, note) in entry.notes.enumerated() { marks += note.marks.map { ($0, index + 1) } }

        var lines: [Line] = []
        for line in 0...1 {
            guard let drawn = Self.line(stored[line], words: words[line],
                                        without: line == 1 ? entry.notes.map(\.words) + entry.dropped : [],
                                        marks: marks.filter { $0.mark.line == line }) else { return nil }
            lines.append(drawn)
        }

        var noteLines: [Line] = []
        for note in entry.notes {
            var place = NSRange(location: words[1][note.words.lowerBound].location, length: 0)
            place.length = NSMaxRange(words[1][note.words.upperBound - 1]) - place.location
            // Its own star or number, which the raised one replaces.
            let sign = leadingSign.rangeOfFirstMatch(in: text, options: .anchored, range: place)
            if sign.location != NSNotFound, sign.length < place.length {
                numbered = numbered || stored[1].rangeOfCharacter(from: .decimalDigits, options: [], range: sign).location != NSNotFound
                place = NSRange(location: NSMaxRange(sign), length: NSMaxRange(place) - NSMaxRange(sign))
            }
            noteLines.append(Line(text: stored[1].substring(with: place), pieces: [.init(stored: place, place: 0)]))
        }
        let notes = noteLines.enumerated().map { Footnote(number: numbered ? $0.offset + 1 : nil, text: $0.element.text) }
        return Parts(narrator: lines[0], text: lines[1], notes: notes, noteLines: noteLines, startsOpen: entry.startsOpen)
    }

    /// "*", "**:", "[*]", "[1]", "(1)", "1.", "1:", "1-", or a lone "1", at a note's head.
    private static let leadingSign = try! NSRegularExpression(
        pattern: #"(?:\[\*\]|\*+:?|\[\d\]|\(\d\)|\d(?:[.,:]|-|(?=\s)))\.?\s*"#)

    /// The words of a text, whitespace between them, as the script counts them.
    static func words(of text: NSString) -> [NSRange] {
        var out: [NSRange] = [], start: Int?
        for index in 0..<text.length {
            // Every whitespace character is one UTF-16 unit; half of a pair is none.
            let isSpace = Unicode.Scalar(text.character(at: index))?.properties.isWhitespace ?? false
            if isSpace {
                if let first = start { out.append(NSRange(location: first, length: index - first)) }
                start = nil
            } else if start == nil {
                start = index
            }
        }
        if let first = start { out.append(NSRange(location: first, length: text.length - first)) }
        return out
    }

    /// A stored text with whole words (`without`) and marks taken out. Nil when a mark is not where it should be.
    private static func line(_ stored: NSString, words: [NSRange], without: [Range<Int>],
                             marks: [(mark: Entry.Mark, number: Int?)]) -> Line? {
        // What goes, and what stands there instead: a space where a mark was all that kept two words apart.
        var cuts: [(range: NSRange, instead: String)] = []
        var numbers: [(at: Int, number: Int)] = []

        var blocks: [Range<Int>] = []
        for block in without.sorted(by: { $0.lowerBound < $1.lowerBound }) {
            if let last = blocks.last, block.lowerBound <= last.upperBound {
                blocks[blocks.count - 1] = last.lowerBound..<max(last.upperBound, block.upperBound)
            } else {
                blocks.append(block)
            }
        }
        for block in blocks {
            var from = words[block.lowerBound].location
            var to = NSMaxRange(words[block.upperBound - 1])
            if block.upperBound == words.count {
                from = block.lowerBound == 0 ? 0 : NSMaxRange(words[block.lowerBound - 1])
                to = stored.length
            } else if block.lowerBound == 0 {
                (from, to) = (0, words[block.upperBound].location)
            } else {
                // One of the two gaps stays: the one that begins a new line, where either does.
                let before = NSRange(location: NSMaxRange(words[block.lowerBound - 1]), length: from - NSMaxRange(words[block.lowerBound - 1]))
                if stored.rangeOfCharacter(from: .newlines, options: [], range: before).location == NSNotFound {
                    from = before.location
                } else {
                    to = words[block.upperBound].location
                }
            }
            cuts.append((NSRange(location: from, length: to - from), ""))
        }

        for (mark, number) in marks {
            guard !blocks.contains(where: { $0.contains(mark.word) }) else { continue }
            let word = words[mark.word]
            let sign = stored.range(of: mark.sign, options: [.backwards, .literal], range: word)
            guard sign.location != NSNotFound else { return nil }
            // A sign with a space before it and nothing after it, or only "." or ",", takes the space with it.
            let closes = NSMaxRange(sign) == NSMaxRange(word) || ".,;:".utf16.contains(stored.character(at: NSMaxRange(sign)))
            if sign.location == word.location, closes, mark.word > 0 {
                let end = NSMaxRange(words[mark.word - 1])
                cuts.append((NSRange(location: end, length: NSMaxRange(sign) - end), ""))
                if let number { numbers.append((end, number)) }
            } else if sign == word, words.count > 1 {
                // It opens the text, and takes the space after it.
                cuts.append((NSRange(location: 0, length: words[1].location), ""))
                if let number { numbers.append((0, number)) }
            } else {
                let joins = sign.location > word.location && NSMaxRange(sign) < NSMaxRange(word)
                    && isLetter(stored, sign.location - 1) && isLetter(stored, NSMaxRange(sign))
                cuts.append((sign, joins ? " " : ""))
                if let number { numbers.append((sign.location, number)) }
            }
        }

        var text = "", place = 0, from = 0
        var pieces: [Line.Piece] = []
        func keep(upTo end: Int) {
            guard end > from else { return }
            pieces.append(.init(stored: NSRange(location: from, length: end - from), place: place))
            text += stored.substring(with: NSRange(location: from, length: end - from))
            place += end - from
        }
        for cut in cuts.sorted(by: { $0.range.location < $1.range.location }) {
            keep(upTo: cut.range.location)
            if cut.range.location >= from { text += cut.instead; place += cut.instead.utf16.count }
            from = max(from, NSMaxRange(cut.range))
        }
        keep(upTo: stored.length)

        // A number stands where the last kept letter before its mark ends.
        let drawn = numbers.map { number -> FootnoteMark in
            let piece = pieces.last { $0.stored.location < number.at }
            return FootnoteMark(offset: piece.map { $0.place + min(number.at, NSMaxRange($0.stored)) - $0.stored.location } ?? 0,
                                number: number.number)
        }
        return Line(text: text, marks: drawn.sorted { ($0.offset, $0.number) < ($1.offset, $1.number) }, pieces: pieces)
    }

    private static func isLetter(_ text: NSString, _ index: Int) -> Bool {
        Unicode.Scalar(text.character(at: index)).map { CharacterSet.alphanumerics.contains($0) } ?? false
    }
}
