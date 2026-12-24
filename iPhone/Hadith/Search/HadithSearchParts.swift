import Foundation
import Compression
import SwiftUI

/// Which part of a hadith a search reads: the search filters' Search In (Abu, 2026-12-14: "allow me
/// to search by just chain or by text like if I search عزير maybe I just wanna see the chain and maybe
/// I just wanna see the matn but by default show both").
enum HadithTextPart: String, CaseIterable, Identifiable, Sendable {
    case whole, chain, text
    var id: String { rawValue }

    var title: String {
        switch self {
        case .whole: return String(localized: "Chain and Text")
        case .chain: return String(localized: "Chain Only")
        case .text: return String(localized: "Text Only")
        }
    }

    /// Its name in the row under "Search In": one word, so the lit one holds it.
    var menuTitle: String {
        switch self {
        case .whole: return String(localized: "Both")
        case .chain: return String(localized: "Chain")
        case .text: return String(localized: "Text")
        }
    }

    var detail: String {
        switch self {
        case .whole: return String(localized: "The narrators and the words of the hadith")
        case .chain: return String(localized: "Only the chain of narrators, the Companion included: who narrated it")
        case .text: return String(localized: "Only the words of the hadith, its matn, after the chain")
        }
    }

    var systemImage: String {
        switch self {
        case .whole: return "text.alignleft"
        case .chain: return "link"
        case .text: return "text.quote"
        }
    }
}

/// Where each hadith's chain ends inside its search text (Resources/Data/Hadith/HadithSearchParts.bin,
/// written by Scripts/build_hadith_search_parts.py, which has how each end is found). Per book, three
/// columns a row long: the Arabic chain's end as a byte offset into the row's Arabic fold, the same end
/// as the index of the display text's first word after the chain, and the words of an opening chain at
/// the start of an English text that has no narrator line of its own. A book is inflated the first time
/// a search in a part reaches it (about 25 KB a book), and kept.
final class HadithSearchParts: @unchecked Sendable {
    static let shared = HadithSearchParts()

    struct Book: Sendable {
        let arabicBytes: [UInt16]
        let arabicWords: [UInt16]
        let englishWords: [UInt16]
        var rows: Int { arabicBytes.count }
    }

    /// `englishWords`: the whole English speaks of chains (Muslim's "This hadith has been transmitted
    /// on the authority of ... through another chain").
    static let wholeEnglish: UInt16 = 0xFFFF

    private let lock = NSLock()
    private var opened: [String: Book] = [:]
    private var entries: [String: (rows: Int, offset: Int, length: Int, rawLength: Int)]?
    private var data: Data?

    /// The book's cuts, or nil when the file has none for it, or none for a book of `rows` rows (a pack
    /// rebuilt since: its rows, and so its folds, are not the ones the cuts were measured on).
    func book(_ slug: String, rows: Int) -> Book? {
        lock.lock()
        defer { lock.unlock() }
        if let book = opened[slug] { return book.rows == rows ? book : nil }
        loadEntries()
        guard let data, let entry = entries?[slug], entry.rows == rows,
              entry.offset >= 0, entry.length > 0, entry.offset + entry.length <= data.count,
              entry.rawLength == entry.rows * 6 else { return nil }
        var raw = [UInt8](repeating: 0, count: entry.rawLength)
        let written = data.withUnsafeBytes { source -> Int in
            guard let base = source.baseAddress else { return 0 }
            return raw.withUnsafeMutableBufferPointer { destination in
                compression_decode_buffer(destination.baseAddress!, entry.rawLength,
                                          base.advanced(by: entry.offset).assumingMemoryBound(to: UInt8.self), entry.length,
                                          nil, COMPRESSION_LZFSE)
            }
        }
        guard written == entry.rawLength else { return nil }
        func column(_ index: Int) -> [UInt16] {
            let start = index * entry.rows * 2
            return (0..<entry.rows).map { row in
                UInt16(raw[start + row * 2]) | UInt16(raw[start + row * 2 + 1]) << 8
            }
        }
        let book = Book(arabicBytes: column(0), arabicWords: column(1), englishWords: column(2))
        opened[slug] = book
        return book
    }

    /// The header: "HSPT", version 1, the book count, then per book its slug, rows, offset, compressed
    /// and raw lengths. Read once; a file that is missing or malformed leaves every book without cuts.
    private func loadEntries() {
        guard entries == nil else { return }
        entries = [:]
        guard let url = Bundle.main.url(forResource: "HadithSearchParts", withExtension: "bin"),
              let file = try? Data(contentsOf: url, options: .alwaysMapped), file.count >= 8,
              file.prefix(4) == Data("HSPT".utf8) else { return }
        let bytes = [UInt8](file.prefix(min(file.count, 4096)))
        func u16(_ at: Int) -> Int { Int(bytes[at]) | Int(bytes[at + 1]) << 8 }
        func u32(_ at: Int) -> Int { u16(at) | u16(at + 2) << 16 }
        guard u16(4) == 1 else { return }
        var cursor = 8
        var found: [String: (rows: Int, offset: Int, length: Int, rawLength: Int)] = [:]
        for _ in 0..<u16(6) {
            guard cursor < bytes.count else { return }
            let size = Int(bytes[cursor])
            guard cursor + 1 + size + 16 <= bytes.count,
                  let slug = String(bytes: bytes[(cursor + 1)..<(cursor + 1 + size)], encoding: .utf8) else { return }
            cursor += 1 + size
            found[slug] = (u32(cursor), u32(cursor + 4), u32(cursor + 8), u32(cursor + 12))
            cursor += 16
        }
        entries = found
        data = file
    }

    // MARK: The part of a fold

    /// The bytes of one row's fold (`range` into `haystack`) that a search in `part` reads.
    ///
    /// Arabic: the chain is the fold up to the stored cut, the text the rest. A cut lands just after a
    /// space, or at the very end; anywhere else it was measured on other folds, and the row is read as
    /// having no chain. English: the fold is the text, a line break, then the narrator line, so with a
    /// narrator the chain is what follows the last line break; without one it is the stored opening
    /// words. A row with no chain read has an empty chain, and its text is all of it.
    static func narrow(_ range: Range<Int>, to part: HadithTextPart, row: Int, isArabic: Bool,
                       book: Book?, in haystack: UnsafeBufferPointer<UInt8>) -> Range<Int> {
        guard part != .whole, range.lowerBound >= 0, range.upperBound <= haystack.count else { return range }
        let lower = range.lowerBound, upper = range.upperBound
        var split = lower
        if isArabic {
            let cut = book.map { row >= 0 && row < $0.rows ? Int($0.arabicBytes[row]) : 0 } ?? 0
            if cut > 0, cut <= range.count, cut == range.count || haystack[lower + cut - 1] == 0x20 {
                split = lower + cut
            }
        } else {
            var lastBreak: Int?
            var index = upper - 1
            while index >= lower {
                if haystack[index] == 0x0A { lastBreak = index; break }
                index -= 1
            }
            if let lastBreak, lastBreak + 1 < upper {
                return part == .chain ? (lastBreak + 1)..<upper : lower..<lastBreak
            }
            let words = book.map { row >= 0 && row < $0.rows ? $0.englishWords[row] : 0 } ?? 0
            if words == wholeEnglish {
                split = upper
            } else if words > 0 {
                var seen = 0
                var at = lower
                while at < upper {
                    if haystack[at] == 0x20 {
                        seen += 1
                        if seen == Int(words) { split = at + 1; break }
                    }
                    at += 1
                }
            }
        }
        return part == .chain ? lower..<split : split..<upper
    }

    // MARK: The part of a display text

    /// The UTF-16 range of a row's Arabic display text (`HadithChainDecoder.tokens` words) that `part`
    /// covers, for a result's highlight and excerpt; nil for the whole text or a book without cuts.
    func arabicDisplayRange(of part: HadithTextPart, slug: String, rows: Int, row: Int, arabic: String) -> NSRange? {
        guard part != .whole, let book = book(slug, rows: rows), row >= 0, row < book.rows else { return nil }
        let words = Int(book.arabicWords[row])
        let length = (arabic as NSString).length
        var split = 0
        if words > 0 {
            let ranges = HadithChainDecoder.tokenRanges(arabic)
            split = words < ranges.count ? ranges[words].location : length
        }
        return part == .chain ? NSRange(location: 0, length: split) : NSRange(location: split, length: length - split)
    }

    /// The same for the English text of a row with no narrator line, whose chain opens the text. A row
    /// with one keeps its chain on that line, so its text is all text. Nil for the whole text.
    func englishDisplayRange(of part: HadithTextPart, slug: String, rows: Int, row: Int, text: String, hasNarrator: Bool) -> NSRange? {
        guard part != .whole else { return nil }
        let length = (text as NSString).length
        var split = 0
        if !hasNarrator, let book = book(slug, rows: rows), row >= 0, row < book.rows {
            let words = book.englishWords[row]
            if words == Self.wholeEnglish {
                split = length
            } else if words > 0 {
                let units = Array(text.utf16)
                var seen = 0
                for (index, unit) in units.enumerated() where unit == 0x20 {
                    seen += 1
                    if seen == Int(words) { split = index + 1; break }
                }
            }
        }
        return part == .chain ? NSRange(location: 0, length: split) : NSRange(location: split, length: length - split)
    }

    /// Spans kept to a part: those wholly inside `range`; all of them when there is no range.
    static func keep(_ spans: [NSRange], in range: NSRange?) -> [NSRange] {
        guard let range else { return spans }
        return spans.filter { $0.location >= range.location && NSMaxRange($0) <= NSMaxRange(range) }
    }
}

/// The part a list of search results was found in, so each row's excerpt and highlight keep to it.
private struct HadithSearchPartKey: EnvironmentKey {
    static let defaultValue: HadithTextPart = .whole
}

extension EnvironmentValues {
    var hadithSearchPart: HadithTextPart {
        get { self[HadithSearchPartKey.self] }
        set { self[HadithSearchPartKey.self] = newValue }
    }
}
