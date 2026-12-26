import Foundation

/// The translators' own notes on the two English translations in the app (2026-12-25, Abu: "could we add footnotes
/// for clear Quran and saheeh international"), their words as published. Saheeh International's are from
/// QuranEnc.com's copy of the publisher's text (`Scripts/build_translation_notes.py`), the Clear Quran's from the
/// publisher's ebook, with permission (`Scripts/build_clear_quran.py`); each script tells how its marks were placed.
///
/// A file, little endian: "XSN1", the version (8 bytes), the ayah and the mark counts (u32); per noted
/// ayah its ordinal, its first mark and its text's length (u16 each); a u16 place per mark; where each note starts
/// in the texts, and the end (u32); the texts, UTF-8. A place of 0xFFFF is a note no mark leads to: the Clear Quran's
/// on a passage as a whole, listed first and without a number. Not in the watch app, which has no room for a note.
struct TranslationFootnotes {
    static let saheeh = TranslationFootnotes(file: "SaheehNotes")
    static let clearQuran = TranslationFootnotes(file: "ClearQuranNotes")

    struct Ayah: Equatable {
        let marks: [FootnoteMark]
        let notes: [Footnote]
    }

    private static let noMark = 0xFFFF

    private struct Pack {
        let data: Data
        let version: String
        let ayahCount: Int
        let markCount: Int
        var marksStart: Int { 20 + 6 * ayahCount }
        var startsStart: Int { marksStart + 2 * markCount }
        var textsStart: Int { startsStart + 4 * (markCount + 1) }

        func u16(_ offset: Int) -> Int {
            let base = data.startIndex + offset
            return Int(data[base]) | Int(data[base + 1]) << 8
        }

        func u32(_ offset: Int) -> Int { u16(offset) | u16(offset + 2) << 16 }
    }

    private let pack: Pack?

    /// Unpacked once, when a page first draws that translation (70 KB, under a millisecond), from whichever thread asks.
    private init(file: String) { pack = Self.read(file) }

    private static func read(_ file: String) -> Pack? {
        guard let url = ShippedFile.url(file, "bin", subdirectories: ["Quran", "Data/Quran", nil]),
              let data = ShippedFile.data(at: url), data.count > 20, data.prefix(4) == Data("XSN1".utf8) else { return nil }
        let head = Pack(data: data, version: "", ayahCount: 0, markCount: 0)
        let version = String(decoding: data.dropFirst(4).prefix(8).prefix { $0 != 0 }, as: UTF8.self)
        let pack = Pack(data: data, version: version, ayahCount: head.u32(12), markCount: head.u32(16))
        guard pack.textsStart <= data.count,
              pack.textsStart + pack.u32(pack.startsStart + 4 * pack.markCount) == data.count else { return nil }
        return pack
    }

    /// "1.1.2" for Saheeh International, which QuranEnc asks to be named with the text (Credits); the book has none.
    var version: String? { pack?.version }
    var counts: (ayahs: Int, notes: Int) { (pack?.ayahCount ?? 0, pack?.markCount ?? 0) }

    /// The ayah's notes, or nil. `text` is the translation on screen: of another length than the one the marks were
    /// placed in, the notes are listed and no number is drawn, so none can stand in the wrong place.
    func notes(surah: Int, ayah: Int, text: String) -> Ayah? {
        guard let pack, let ordinal = QuranAyahIndex.index(surah: surah, ayah: ayah) else { return nil }
        var low = 0, high = pack.ayahCount
        while low < high {
            let middle = (low + high) / 2
            if pack.u16(20 + 6 * middle) < ordinal { low = middle + 1 } else { high = middle }
        }
        guard low < pack.ayahCount, pack.u16(20 + 6 * low) == ordinal else { return nil }
        let first = pack.u16(20 + 6 * low + 2)
        let end = low + 1 < pack.ayahCount ? pack.u16(20 + 6 * (low + 1) + 2) : pack.markCount
        let fits = pack.u16(20 + 6 * low + 4) == text.utf16.count
        var marks: [FootnoteMark] = [], notes: [Footnote] = []
        for index in first..<end {
            let place = pack.u16(pack.marksStart + 2 * index)
            let number = fits && place != Self.noMark ? marks.count + 1 : nil
            let base = pack.data.startIndex + pack.textsStart
            let words = pack.data[(base + pack.u32(pack.startsStart + 4 * index))..<(base + pack.u32(pack.startsStart + 4 * index + 4))]
            notes.append(Footnote(number: number, text: String(decoding: words, as: UTF8.self)))
            if let number { marks.append(FootnoteMark(offset: place, number: number)) }
        }
        return Ayah(marks: marks, notes: notes)
    }
}
