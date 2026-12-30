import SwiftUI

/// Where a footnote's number stands in a text, in UTF-16 units: the raised number is drawn there (`Footnotes.swift`).
struct FootnoteMark: Hashable, Sendable {
    let offset: Int
    let number: Int
}

/// A number that is in the text already, as its publisher or its editor set it: "[1]" in the other languages'
/// translations, ¹ in Bulugh al-Maram. It is painted where it stands and opens its note.
struct FootnoteNumber: Hashable, Sendable {
    let range: NSRange
    let number: Int
}

/// A note a translator or an editor wrote on a text. The number is nil when no mark in the text leads to it.
struct Footnote: Hashable, Sendable {
    var number: Int?
    let text: String
    /// How the publisher writes the number, where that has to stay ("[1]").
    var mark: String? = nil
}

/// The footnotes of a translation or a hadith, one look everywhere (2026-12-25): a small raised number in the text
/// in the accent color, which opens its note on a card, and all the notes beneath, behind the Footnotes button
/// (`FootnoteViews.swift`). Used by the Quran's translations (`AyahRow`, `OtherTranslationLine`, the ayah sheet's
/// card) and the hadiths (`HadithRow`).
enum FootnoteStyle {
    #if DEBUG
    /// `-footnotesOpen`: every note opened, for a screenshot (a tap cannot be scripted in the simulator).
    static let opensAll = ProcessInfo.processInfo.arguments.contains("-footnotesOpen")
    #else
    static let opensAll = false
    #endif

    /// The address of a number that opens its note where it stands (`TafsirNotes`): "alislam-note:12".
    static let linkScheme = "alislam-note"

    /// A number that was tapped, and where it stands in the drawn text, in UTF-16: its card points there.
    struct Tapped: Hashable {
        let number: Int
        let place: Int
    }

    static func link(_ number: Int, at place: Int) -> URL? { URL(string: "\(linkScheme):\(number)?at=\(place)") }

    static func tapped(_ url: URL) -> Tapped? {
        guard url.scheme == linkScheme else { return nil }
        let parts = url.absoluteString.dropFirst(linkScheme.count + 1).components(separatedBy: "?at=")
        guard let number = parts.first.flatMap({ Int($0) }) else { return nil }
        return Tapped(number: number, place: parts.count > 1 ? Int(parts[1]) ?? 0 : 0)
    }

    /// ¹ ² ³: the type's own raised numbers, as the editor's marks in Bulugh al-Maram are drawn.
    static func raised(_ number: Int) -> String {
        String(String(number).compactMap { $0.wholeNumberValue.map { digits[$0] } })
    }

    private static let digits = Array("\u{2070}\u{00B9}\u{00B2}\u{00B3}\u{2074}\u{2075}\u{2076}\u{2077}\u{2078}\u{2079}")
    private static let digitUnits = Set(digits.flatMap(\.utf16))

    /// Where raised numbers already stand in a text (Bulugh al-Maram's Arabic), to be painted as these are.
    static func numbers(in text: String) -> [NSRange] {
        var out: [NSRange] = []
        for (index, unit) in text.utf16.enumerated() where digitUnits.contains(unit) {
            if let last = out.last, NSMaxRange(last) == index { out[out.count - 1].length += 1 } else { out.append(NSRange(location: index, length: 1)) }
        }
        return out
    }

    /// The raised numbers of a text whose notes are numbered in it.
    static func raisedNumbers(in text: String) -> [FootnoteNumber] {
        let ns = text as NSString
        return numbers(in: text).map { range in
            FootnoteNumber(range: range, number: ns.substring(with: range).unicodeScalars.reduce(0) { value, scalar in
                value * 10 + (digits.firstIndex(of: Character(scalar)) ?? 0)
            })
        }
    }

    private static let bracketed = try? NSRegularExpression(pattern: "\\[([0-9]{1,3})\\]")

    /// The "[1]" marks of a translation, as QuranEnc publishes them.
    static func bracketedNumbers(in text: String) -> [FootnoteNumber] {
        guard text.utf8.contains(UInt8(ascii: "[")), let bracketed else { return [] }
        let ns = text as NSString
        return bracketed.matches(in: text, range: NSRange(location: 0, length: ns.length)).compactMap { match in
            Int(ns.substring(with: match.range(at: 1))).map { FootnoteNumber(range: match.range, number: $0) }
        }
    }

    /// Notes that came as one text, each on a line that opens with its number, taken apart. `keepsMark` leaves the number
    /// as it is written. One note without a number where no line opens with one.
    static func apart(_ text: String, numbers: [FootnoteNumber], keepsMark: Bool) -> [Footnote] {
        let ns = text as NSString
        let openers = numbers.filter { number in
            var before = number.range.location - 1
            while before >= 0, let scalar = Unicode.Scalar(ns.character(at: before)), scalar.properties.isWhitespace && scalar != "\n" || scalar.value == 0x200F {
                before -= 1
            }
            return before < 0 || ns.character(at: before) == 0x0A
        }
        guard let first = openers.first else { return [Footnote(number: nil, text: text.trimmingCharacters(in: .whitespacesAndNewlines))] }
        var notes: [Footnote] = []
        let lead = ns.substring(to: first.range.location).trimmingCharacters(in: .whitespacesAndNewlines)
        if !lead.isEmpty { notes.append(Footnote(number: nil, text: lead)) }
        for (index, opener) in openers.enumerated() {
            let start = NSMaxRange(opener.range), end = index + 1 < openers.count ? openers[index + 1].range.location : ns.length
            notes.append(Footnote(number: opener.number,
                                  text: ns.substring(with: NSRange(location: start, length: end - start)).trimmingCharacters(in: .whitespacesAndNewlines),
                                  mark: keepsMark ? ns.substring(with: opener.range) : nil))
        }
        return notes
    }

    /// `text`, drawn from `source`, with the numbers it already has painted, and each a link to its note. A number is too
    /// small for a finger, so the word before it is part of the link and keeps its own color.
    static func linking(_ text: AttributedString, source: String, numbers: [FootnoteNumber], accent: Color) -> AttributedString {
        guard !numbers.isEmpty else { return text }
        var out = text
        for number in numbers {
            guard let place = Range(number.range, in: source),
                  let from = AttributedString.Index(place.lowerBound, within: out),
                  let to = AttributedString.Index(place.upperBound, within: out) else { continue }
            out[from..<to].foregroundColor = accent
            out[wordStart(before: from, in: out)..<to].link = link(number.number, at: number.range.location)
        }
        return out
    }

    private static func wordStart(before index: AttributedString.Index, in text: AttributedString) -> AttributedString.Index {
        var start = index
        while start > text.startIndex {
            let before = text.index(beforeCharacter: start)
            guard !text.characters[before].isWhitespace, text.runs[before].link == nil else { break }
            start = before
        }
        return start
    }

    /// `text`, drawn from `source`, with its marks set in. Last, after every highlight: the paint is counted in the
    /// source's own letters. A word joiner keeps a number on its word's line. `opensNotes` makes each a link to its note
    /// (`opensFootnotes`), and `ink` is the color of words that have none of their own: a link would draw them in the tint.
    static func marked(_ text: AttributedString, source: String, marks: [FootnoteMark], accent: Color,
                       opensNotes: Bool = false, ink: Color = .primary) -> AttributedString {
        guard !marks.isEmpty else { return text }
        var out = AttributedString()
        var from = text.startIndex
        for mark in marks.sorted(by: { $0.offset < $1.offset }) {
            guard let place = Range(NSRange(location: mark.offset, length: 0), in: source)?.lowerBound,
                  let at = AttributedString.Index(place, within: text), at >= from else { continue }
            out.append(text[from..<at])
            var number = AttributedString("\u{2060}" + raised(mark.number))
            number.foregroundColor = accent
            if opensNotes {
                let wordStart = wordStart(before: out.endIndex, in: out)
                let url = link(mark.number, at: String(out.characters).utf16.count + 1)
                number.link = url
                for run in out[wordStart...].runs where run.foregroundColor == nil { out[run.range].foregroundColor = ink }
                out[wordStart...].link = url
            }
            out.append(number)
            from = at
        }
        out.append(text[from...])
        return out
    }
}
