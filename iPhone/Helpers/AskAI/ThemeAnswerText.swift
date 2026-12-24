#if os(iOS)
import Foundation

// The written words of the hand-written themes: what each section of a theme says, in one to three
// sentences, every sentence with the passages it rests on, and the few words of each passage that
// carry the section's point. Written and checked ahead of time (Scripts/theme_atlas/sentences,
// packed by Scripts/build_theme_answers.py into Resources/Data/Islam/ThemeAnswers.xz).
//
// Why they exist: asked to explain passages it had been handed, the on-device model said something
// they do not say in more than half of its answers, and named the wrong speaker in a third of them
// (Docs/Product/Ask AI Themes Plan.md, section 11). It finds the theme and the section; these are the words.

struct ThemeAnswerText {
    struct Sentence {
        let text: String
        /// The passages it rests on, most important first. Empty when the sentence gives only what
        /// scholars say, which no passage of the theme does.
        let passages: [ThemeAtlas.Passage]
        /// Where a view or an explanation of scholars is set out in full: an answer on IslamQA, by its
        /// place there ("249", "articles/60"). Every sentence without a passage has one, but for the lines
        /// that keep punishment from private people and the themes someone in danger or despair opens
        /// (Scripts/build_theme_answers.py): those lead nowhere.
        let explained: String?
    }

    struct Section {
        let sentences: [Sentence]
        /// Every passage of the section, in the theme's order, with its own key words.
        let words: [(passage: ThemeAtlas.Passage, text: String)]
    }

    let opening: [Sentence]
    /// In the order of the theme's facets.
    let sections: [Section]

    /// The words of the theme with this id, or nil when it has none. Inflates the file (1.4 MB, a few
    /// hundredths of a second) and reads one line of it: call it off the main thread.
    static func load(key: String) -> ThemeAnswerText? {
        guard !key.isEmpty, let raw = body() else { return nil }
        guard let head = raw.firstIndex(of: 0x0A),
              let header = try? JSONSerialization.jsonObject(with: raw[raw.startIndex..<head]) as? [String: Any],
              let books = header["books"] as? [String],
              let mark = raw.range(of: Data("\n\(key)\t".utf8)) else { return nil }
        let rest = raw[mark.upperBound...]
        let line = rest[rest.startIndex..<(rest.firstIndex(of: 0x0A) ?? rest.endIndex)]
        guard let json = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { return nil }
        return ThemeAnswerText(json: json, books: books)
    }

    /// Every theme that has words, for the tests.
    static func keys() -> [String] {
        guard let raw = body(), let text = String(data: raw, encoding: .utf8) else { return [] }
        return text.split(separator: "\n").dropFirst().compactMap { $0.split(separator: "\t", maxSplits: 1).first.map(String.init) }
    }

    private static func body() -> Data? {
        guard let url = Bundle.main.url(forResource: "ThemeAnswers", withExtension: "xz", subdirectory: "Data/Islam")
                ?? Bundle.main.url(forResource: "ThemeAnswers", withExtension: "xz", subdirectory: "Islam")
                ?? Bundle.main.url(forResource: "ThemeAnswers", withExtension: "xz"),
              let packed = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
        return SolidPack.xzDecompress(packed)
    }

    private init?(json: [String: Any], books: [String]) {
        guard let codes = json["p"] as? [Int], let opening = json["o"] as? [[Any]], let sections = json["s"] as? [[Any]] else { return nil }
        // A verse is surah * 1000 + ayah; a narration is minus its code, minus one.
        let passages = codes.map { code -> ThemeAtlas.Passage? in
            if code >= 0 { return .verse(surah: code / 1_000, ayah: code % 1_000) }
            let narration = -code - 1
            guard books.indices.contains(narration / 100_000) else { return nil }
            return .narration(slug: books[narration / 100_000], row: narration % 100_000)
        }
        // A passage that cannot be read fails the theme: a sentence must never lose a number in silence.
        guard !passages.contains(where: { $0 == nil }) else { return nil }
        let all = passages.compactMap { $0 }
        func sentences(_ rows: [[Any]]) -> [Sentence]? {
            var out: [Sentence] = []
            for row in rows {
                guard (2...3).contains(row.count), let text = row[0] as? String, let places = row[1] as? [Int],
                      places.allSatisfy({ all.indices.contains($0) }) else { return nil }
                out.append(Sentence(text: text, passages: places.map { all[$0] }, explained: row.count == 3 ? row[2] as? String : nil))
            }
            return out
        }
        guard let first = sentences(opening) else { return nil }
        var parts: [Section] = []
        for section in sections {
            guard section.count == 2, let rows = section[0] as? [[Any]], let said = sentences(rows),
                  let words = section[1] as? [[Any]] else { return nil }
            var lines: [(passage: ThemeAtlas.Passage, text: String)] = []
            for pair in words {
                guard pair.count == 2, let place = pair[0] as? Int, all.indices.contains(place), let text = pair[1] as? String else { return nil }
                lines.append((all[place], text))
            }
            parts.append(Section(sentences: said, words: lines))
        }
        self.opening = first
        self.sections = parts
    }
}
#endif
