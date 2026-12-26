import Foundation

// A quoted narration as a REFERENCE into the app's own shelf, not a copy. The Islam tab's articles
// and the Dua screen used to carry each quoted hadith as Swift string literals, the Arabic and the
// English, and 598 of the article quotes were word-for-word what the bundled collection already
// holds. A reference cannot drift and costs nothing to ship: the words are read out of the .hpk
// the Hadith tab reads (`HadithQuoteSource`) when the quote renders, so the article shows exactly
// what the reader finds when they open the same narration on the shelf.
//
// The link names the row the way the reminder pack does: "bukhari:6306", "muslim:1163a" (the
// collection's slug and its sunnah.com citation). Word ranges are 0-based inclusive ranges of the
// row's whitespace tokens, the Arabic's counted with its chain of narrators, the English's over the
// translation alone: `arabic: 22...58` is the matn, `english: 4...61` the quoted sentence. The
// citation the reader sees is carried as written ("Sahih al-Bukhari 6306, Sahih Muslim 2705").

/// The standard citation split for a lookup: "6306" -> (6306, nil); "1163a" -> (1163, "a");
/// "1211aa" -> (1211, "aa"), the two-letter run sunnah.com uses past "z" on two Sahih Muslim
/// numbers. Every parser of a stored citation goes through here so none of them stops at one letter.
enum HadithCitation {
    static func parts(_ citation: String) -> (number: Int, suffix: String?) {
        let letters = String(citation.reversed().prefix { $0.isLetter }.reversed())
        let digits = String(citation.dropLast(letters.count))
        return (Int(digits) ?? 0, letters.isEmpty ? nil : letters)
    }
}

/// One narration on the shelf: its collection and its citation ("6306", "1163a"), or, where a
/// citation string names more than one row of the book (Tirmidhi and Bulugh carry duplicates;
/// Muslim's Muqaddimah shares its numbers with the main book's lettered variants), its number in
/// the book ("#7393", what `HadithBookData.hadith(numbered:)` takes).
struct HadithQuoteReference: Hashable {
    let slug: String
    let citation: String

    /// Parses "slug:citation" and "slug:#number"; nil for anything else.
    init?(_ link: String) {
        let parts = link.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count == 2, !parts[0].isEmpty, let first = parts[1].first,
              first.isNumber || (first == "#" && parts[1].dropFirst().allSatisfy(\.isNumber) && parts[1].count > 1) else { return nil }
        slug = parts[0].lowercased()
        citation = parts[1]
    }

    /// The row's number in the book, for a "#7393" reference.
    var numbered: Int? { citation.first == "#" ? Int(citation.dropFirst()) : nil }

    /// "6306" -> (6306, nil); "1163a" -> (1163, "a"): what `HadithBookData.hadith(referenced:suffix:)` takes.
    var parts: (number: Int, suffix: String?) { HadithCitation.parts(citation) }

    var link: String { "\(slug):\(citation)" }
}

/// The narration's texts as the pack has them: the Arabic with its chain, the narrator line and
/// the translation. Callers slice these by the word ranges the reference carries.
struct HadithQuoteText: Equatable {
    let arabic: String
    let narrator: String
    let text: String
}

/// Whitespace tokens sliced by 0-based inclusive ranges: the one convention every pack's word
/// range uses (`DailyReminderStore.resolveReferences` slices the same way).
enum WordRange {
    static func words(_ text: String, _ range: ClosedRange<Int>) -> String {
        let tokens = text.split(whereSeparator: \.isWhitespace)
        guard range.lowerBound >= 0, range.lowerBound < tokens.count else { return "" }
        let slice = tokens[range.lowerBound...min(range.upperBound, tokens.count - 1)].joined(separator: " ")
        return trimmingQuotes(slice)
    }

    /// The shelf's translations often open a quoted saying with a straight quote glued to the first
    /// word, e.g. `"Zaid took over the flag...`. `ScriptureQuote` wraps the span in its own curly
    /// quotes, so the raw slice rendered with a doubled mark. Trimmed here, once, rather than by
    /// nudging every range past the quote - the mark has no space after it, so moving the range
    /// would eat the first WORD with it.
    private static func trimmingQuotes(_ text: String) -> String {
        var out = text
        let marks: Set<Character> = ["\"", "\u{201C}", "\u{201D}", "\u{2018}", "\u{2019}"]
        while let first = out.first, marks.contains(first) { out.removeFirst() }
        while let last = out.last, marks.contains(last) { out.removeLast() }
        return out
    }

    /// A slice of a translation, tidied to stand on its own (the Dua screen's rows, the Reminder of the
    /// Day's cards and headlines): the slice is cut out of a
    /// sentence, so it can open on a stray quote mark, end on the comma that led back into the
    /// narration, or sit inside the parentheses the translator put around a rendering that follows
    /// a transliteration. Words are never changed.
    static func tidiedSentence(_ text: String) -> String {
        let marks: Set<Character> = ["\"", "'", "\u{201C}", "\u{201D}", "\u{2018}", "\u{2019}"]
        var chars = Array(text.trimmingCharacters(in: .whitespaces))
        // A closing mark whose opening mark is inside the slice belongs to it ("saying, 'Love him.'").
        func opens(_ closing: Character) -> Bool {
            let openers: [Character] = closing == "\u{201D}" || closing == "\"" ? ["\u{201C}", "\""] : ["\u{2018}", "'"]
            return zip(chars, chars.dropFirst()).contains { $0 == " " && openers.contains($1) }
        }
        var changed = true
        while changed {
            changed = false
            while let first = chars.first, marks.contains(first) { chars.removeFirst(); changed = true }
            while let last = chars.last, (marks.contains(last) && !opens(last)) || ",;:".contains(last) {
                chars.removeLast(); changed = true
            }
            // `Thee".` : a closing mark left in front of the final stop.
            if chars.count > 1, let last = chars.last, ".!".contains(last), marks.contains(chars[chars.count - 2]),
               !opens(chars[chars.count - 2]) {
                chars.remove(at: chars.count - 2)
                changed = true
            }
        }
        // "(O Allah, ... deeds)." : one pair of parentheses around the whole slice comes off.
        var body = chars
        var tail: [Character] = []
        while let last = body.last, ".!".contains(last) { tail.insert(last, at: 0); body.removeLast() }
        if body.first == "(", body.last == ")" {
            var depth = 0
            var wraps = true
            for (index, character) in body.enumerated() {
                if character == "(" { depth += 1 } else if character == ")" { depth -= 1 }
                if depth == 0 && index < body.count - 1 { wraps = false; break }
            }
            if wraps { chars = Array(body.dropFirst().dropLast()) + tail }
        } else if body.first == "(", !body.contains(")") {
            chars.removeFirst()                 // "(O Allah, ..." cut before its closing parenthesis
        } else if body.last == ")", !body.contains("(") {
            chars = Array(body.dropLast()) + tail
        }
        // A slice that starts mid-sentence ("he who treads the path...") opens with a capital.
        if let first = chars.first, first.isLowercase { chars[0] = Character(first.uppercased()) }
        return String(chars).trimmingCharacters(in: .whitespaces)
    }

    /// Several ranges read in order, joined by an ellipsis: a quote that skips part of the narration.
    static func words(_ text: String, _ ranges: [ClosedRange<Int>]) -> String {
        ranges.map { words(text, $0) }.filter { !$0.isEmpty }.joined(separator: " \u{2026} ")
    }

    /// A narrator's aside inside a dua, set in parentheses. The shelf's Arabic marks the aside a
    /// narrator puts in the middle of a dua ("or he said: in the near and the far of my affair") with
    /// a standalone tatweel on each side, the way an English printer uses dashes:
    /// `أَمْرِي ـ أَوْ قَالَ عَاجِلِ أَمْرِي وَآجِلِهِ ـ فَاقْدُرْهُ`. On a dua row the reader recites from the page,
    /// and a dash does not tell them the aside is not theirs to say; parentheses do, and they are how
    /// Hisn al-Muslim prints the same aside (Abu, 2026-10-25: "put it in parentheses so they know not
    /// to say that"). A leading "or he said" / "he said" gets the colon that book gives it. Not a word
    /// is changed or dropped; a dash without a partner (an aside the range cut in half) is left alone.
    static func parenthesizingAsides(_ text: String) -> String {
        let tokens = text.split(whereSeparator: \.isWhitespace).map(String.init)
        var dashes = tokens.indices.filter { tokens[$0] == "\u{0640}" }
        guard dashes.count >= 2 else { return text }
        var out: [String] = []
        var index = 0
        while index < tokens.count {
            guard dashes.count >= 2, index == dashes[0] else {
                out.append(tokens[index])
                index += 1
                continue
            }
            let close = dashes[1]
            dashes.removeFirst(2)
            var inner = Array(tokens[(index + 1)..<close])
            index = close + 1
            guard !inner.isEmpty else { continue }
            if inner.count > 2, bare(inner[0]) == "أو", bare(inner[1]) == "قال" {
                inner[1] += ":"
            } else if inner.count > 1, bare(inner[0]) == "قال" {
                inner[0] += ":"
            }
            out.append("(" + inner.joined(separator: " ") + ")")
        }
        return out.joined(separator: " ")
    }

    /// The token without its vowel marks, for matching a word of the narration.
    private static func bare(_ token: String) -> String {
        String(String.UnicodeScalarView(token.unicodeScalars.filter {
            !(0x064B...0x065F).contains($0.value) && $0.value != 0x0670
        }))
    }
}

#if os(watchOS) || !HAS_HADITH
/// Where a referenced narration gets its words on the Watch, which compiles the article files and
/// the Dua screen but bundles no shelf, and in an app without the hadith shelf (HAS_HADITH off, so
/// no `HadithPack` code to open one): `HadithQuotes.json.deflate`, the referenced rows alone, cut
/// from the shelf at build time by Scripts/build_hadith_quotes_pack.py (the companions' copy by
/// Scripts/build_sibling_quote_packs.py) and gated byte-identical to a fresh build by
/// Scripts/verify_islam_corpus.py. Al-Islam's phone never bundles it.
enum HadithQuoteSource {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var rows: [String: HadithQuoteText]?

    /// The row's texts once the pack has been read (a lock, no I/O): safe on the main actor.
    static func cached(_ reference: HadithQuoteReference) -> HadithQuoteText? {
        lock.lock(); defer { lock.unlock() }
        return rows?[reference.link]
    }

    /// The row's texts, the pack inflated off the main actor on the first ask.
    static func resolve(_ reference: HadithQuoteReference) async -> HadithQuoteText? {
        if let hit = cached(reference) { return hit }
        return await Task.detached(priority: .userInitiated) { read(reference) }.value
    }

    /// The same read, synchronously, for callers already off the main actor.
    static func read(_ reference: HadithQuoteReference) -> HadithQuoteText? {
        if let hit = cached(reference) { return hit }
        let loaded = load()
        lock.lock()
        if rows == nil { rows = loaded }
        let hit = rows?[reference.link]
        lock.unlock()
        return hit
    }

    private static func load() -> [String: HadithQuoteText] {
        guard let url = Bundle.main.url(forResource: "HadithQuotes", withExtension: "json.deflate")
                ?? Bundle.main.url(forResource: "HadithQuotes", withExtension: "json.deflate", subdirectory: "Data/Islam")
                ?? Bundle.main.url(forResource: "HadithQuotes", withExtension: "json.deflate", subdirectory: "Islam"),
              let compressed = try? Data(contentsOf: url),
              let json = IslamArticles.inflate(compressed),
              let root = try? JSONSerialization.jsonObject(with: json) as? [String: Any],
              root["version"] as? Int == 1,
              let packed = root["rows"] as? [String: [String]] else { return [:] }
        var out: [String: HadithQuoteText] = [:]
        for (link, strings) in packed where strings.count == 3 {
            out[link] = HadithQuoteText(arabic: strings[0], narrator: strings[1], text: strings[2])
        }
        return out
    }
}
#else
/// Where a referenced narration gets its words: the bundled .hpk of its collection, opened once
/// per book and read off the main actor, every row read kept, so a page of forty quotes decodes each
/// text block once and a row shown again renders without a hop.
enum HadithQuoteSource {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var books: [String: HadithBookData] = [:]
    nonisolated(unsafe) private static var texts: [String: HadithQuoteText] = [:]

    /// Dropped on a memory warning (`MemoryTrim`, 2026-12-26): the books opened here and every row read,
    /// which nothing else ever let go. A quote shown again reads its row once more, off the main actor.
    static func purge() {
        lock.lock()
        books.removeAll()
        texts.removeAll()
        lock.unlock()
    }

    /// The row's texts if they have been read already (a lock, no I/O): safe on the main actor,
    /// what a quote renders with when its row is warm.
    static func cached(_ reference: HadithQuoteReference) -> HadithQuoteText? {
        lock.lock(); defer { lock.unlock() }
        return texts[reference.link]
    }

    /// The row's texts, read off the main actor (the pack decompresses a block); nil when the
    /// collection is not bundled or the citation is not in it.
    static func resolve(_ reference: HadithQuoteReference) async -> HadithQuoteText? {
        if let hit = cached(reference) { return hit }
        return await Task.detached(priority: .userInitiated) { read(reference) }.value
    }

    /// The same read, synchronously, for callers already off the main actor (a store resolving a
    /// whole screen's references at once).
    static func read(_ reference: HadithQuoteReference) -> HadithQuoteText? {
        if let hit = cached(reference) { return hit }
        guard let hadith = hadith(reference) else { return nil }
        let all = hadith.allText
        let text = HadithQuoteText(arabic: all.arabic, narrator: all.narrator, text: all.text)
        lock.lock(); texts[reference.link] = text; lock.unlock()
        return text
    }

    private static func hadith(_ reference: HadithQuoteReference) -> HadithBookData.Hadith? {
        guard let book = book(reference.slug) else { return nil }
        if let number = reference.numbered { return book.hadith(numbered: number) }
        // The row whose citation is exactly this string first ("26" is the Muqaddimah's 26, not
        // 26a), then the book's own rule for a bare base number (its first variant).
        let parts = reference.parts
        return book.hadiths(citing: parts.number).first { $0.citation == reference.citation }
            ?? book.hadith(referenced: parts.number, suffix: parts.suffix)
    }

    /// Every grader's verdict on the row, empty where the book carries none; nil when the row is not on the
    /// shelf. For callers off the main actor.
    static func grades(_ reference: HadithQuoteReference) -> [(name: String, grade: String)]? {
        hadith(reference)?.grades
    }

    private static func book(_ slug: String) -> HadithBookData? {
        lock.lock()
        if let open = books[slug] { lock.unlock(); return open }
        lock.unlock()
        // Opened outside the lock (it maps the file and parses the eager section); two first
        // readers of one book at the same moment both open it and one copy wins, harmlessly.
        guard let url = HadithPack.bundledURL(slug), let pack = HadithPack(slug: slug, url: url) else { return nil }
        let data = HadithBookData(pack: pack)
        lock.lock()
        let kept = books[slug] ?? data
        books[slug] = kept
        lock.unlock()
        return kept
    }
}
#endif
