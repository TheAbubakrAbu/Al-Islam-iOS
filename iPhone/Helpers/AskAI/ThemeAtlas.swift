import Foundation

// The Theme Atlas: every label the app already ships, joined so a question can open a SUBJECT
// instead of collecting whatever shares its words.
//
// Abu, 2026-12-22: "Ask AI still sucks ... it gets X amount of verses and Hadiths or whatever and
// bases it only on that. We also need the ai to be able to browse by theme and if I ask a question
// about mercy it can go see that." Docs/Product/Ask AI Themes Plan.md is the plan.
//
// A SHELF is one curated label with the passages filed under it: a Quran theme (Browse by Theme),
// a Quran topic, a titled run of verses, a chapter heading of a hadith collection, a whole book of
// one, a subject of the Hadith Encyclopedia, or a theme written by hand (the ways a subject is
// asked for, and its key evidence in labelled groups). Scripts/build_theme_atlas.py builds the
// pack offline: it ranks each shelf's members by what the app's own data says of them (the
// collection's standing, how widely a narration is recorded, whether the passage says the shelf's
// own words) and writes the stem index a question is matched on.
//
// `resolve` is Scripts/askai_atlas.py's `Resolver.resolve`, rule for rule, and the stems on both
// sides are `AskAIWords.stems` (the builder reads that stemmer's tables out of the Swift source),
// so a question meets a shelf here exactly where the offline scorer says it does. Change one side
// and the other must follow: UnitTests/ThemeAtlasTests.swift holds the two to the same answers.
//
// The Atlas holds references and labels. It holds no ruling and no prose.

#if os(iOS)

final class ThemeAtlas: @unchecked Sendable {
    static let shared = ThemeAtlas()

    enum Kind: Int {
        case theme, topic, passage, chapter, kitab, subject, authored
    }

    /// A verse or a narration, by where it sits in the packs.
    enum Passage: Hashable {
        case verse(surah: Int, ayah: Int)
        /// `slug` is the collection and `row` the narration's place in it (`HadithBookData.Hadith.row`).
        case narration(slug: String, row: Int)
    }

    struct Member {
        let passage: Passage
        /// The best-standing copy of the same narration on the shelf (itself for a verse): two
        /// members with one `same` are one narration told twice.
        let same: Passage
    }

    struct Facet {
        let label: String
        /// Indices into the shelf's `members`.
        let members: [Int]
    }

    struct Shelf {
        let kind: Kind
        /// "" for a chapter: its title is read from the headings pack (`title(of:)`).
        let title: String
        /// The collection, for a chapter or a book of one.
        let slug: String?
        /// Its place in its own store: the Quran theme's index, the topic's id, the heading's
        /// index in its collection, the book's chapter id, the Encyclopedia topic's id.
        let ref: Int
        /// How many passages the label holds in all; `members` are its best few, best first.
        let total: Int
        let members: [Member]
        let standing: Double
        /// An authored theme's labelled groups; empty for every other kind.
        let facets: [Facet]
        /// An authored theme's id ("kindness-to-parents").
        let key: String
        /// An authored theme's scope note, a few words on what it covers ("" for every other kind).
        let scope: String
        /// An authored theme's names (its title, each alias, each part of its scope) as plain
        /// words, for the word vectors of the theme pick (`AskAIThemeResolver`).
        let names: [[String]]
        /// An authored theme's long passages whose point lies past their opening: per member (its
        /// index in `members`), the words the model's window starts at.
        let starts: [Int: String]
        /// An authored theme that is handed over by itself when it is the best match: the themes a
        /// person in distress may be reading (harm in a marriage, wishing to be dead), where
        /// another shelf merged in would put its texts in front of that reader.
        let standsAlone: Bool
        /// An authored theme's neighbours, as shelves: the subjects a reader may want next.
        let related: [Int]
    }

    struct Match {
        let shelf: Int
        let score: Double
        /// How much of the question's subject words the shelf's name carries (0...1).
        let coverage: Double
    }

    struct Resolution {
        var matches: [Match] = []
        /// The question and a shelf's name account for each other: the app is sure of the subject.
        var isConfident = false
        var terms: [String] = []
        /// The sections of one theme that answer the question, best first
        /// (`AskAIThemeResolver.sections(of:for:)`): their passages come before the theme's others.
        var lead: Lead?
    }

    struct Lead: Equatable {
        let shelf: Int
        /// Indices into the shelf's `facets`.
        let facets: [Int]
    }

    struct Candidate {
        /// The copy to show: the one a hand-written theme lists (chosen for its wording), else the
        /// narration's best-standing copy.
        let passage: Passage
        /// The shelf it was first found under (its best one).
        let shelf: Int
        let worth: Double
        /// The words the model's window starts at, when the theme that lists it says so.
        var start: String? = nil
    }

    // MARK: Tuning (Scripts/askai_atlas.py `Resolver` carries the same numbers)

    private static let contextWeight = 0.45
    private static let keepShare = 0.5
    private static let minCoverage = 0.34
    private static let confident = 0.6
    /// One matched word must carry this much of the question to be its subject.
    private static let sureCoverage = 0.7
    /// ... and be the whole of the name it matched (its share of the name's weight).
    private static let wholeName = 0.999
    /// How fast a member's worth falls with its place on a hand-written theme, and on a source label.
    private static let authoredDecay = 0.15
    private static let labelDecay = 0.45
    /// How many places the rest of a theme stands behind the sections that lead it.
    private static let leadGap = 3
    /// Derivational endings, longest first where one holds another (`ENDINGS` in the builder).
    private static let endings = ["fulness", "ness", "ful", "ment", "ation", "ition", "ion", "ity", "er", "or", "ous",
                                  "al", "ive", "abl", "ibl"]

    // MARK: The pack

    private struct Pack {
        var shelves: [Shelf] = []
        var books: [String] = []
        /// Per name (a shelf's title, or one alias of an authored theme), the shelf it names.
        var owner: [Int] = []
        var titleTerms: [String: [Int]] = [:]
        var contextTerms: [String: [Int]] = [:]
        var roots: [String: String] = [:]
        var soft: Set<String> = []
        /// Words that are read as other words when they stand together ("show off" as "showing
        /// off"), longest first: the builder's words.txt phrase rows.
        var phrases: [(words: [String], replacement: String)] = []
        var idf: [String: Double] = [:]
        var defaultIDF = 0.0
        /// Per name, what its stems weigh together.
        var titleWeight: [Double] = []
        var authoredByKey: [String: Int] = [:]
        /// The authored themes' shelves, in the pack's order.
        var authored: [Int] = []
        /// Words that say nothing about a subject, left out before the word vectors are asked.
        var nearStop: Set<String> = []
        /// What a name means when it is all a question asks about (names.txt), to its theme's shelf.
        var plain: [String: Int] = [:]
        #if DEBUG
        /// The builder's own answers to a few questions (`CHECK_QUESTIONS`), for `selfCheck`.
        var check: [[Any]] = []
        #endif
    }

    private let lock = NSLock()
    private var loaded: Pack?
    private var didLoad = false

    /// The pack, parsed once (about 2 MB of JSON, off the main thread on first use). Nil when the
    /// file is missing or unreadable: every lane that asks then simply finds nothing.
    private var pack: Pack? {
        lock.lock()
        defer { lock.unlock() }
        if !didLoad {
            didLoad = true
            loaded = Self.load()
        }
        return loaded
    }

    /// Parse ahead of the first question (Ask AI opening), on a background queue.
    func prewarm() {
        DispatchQueue.global(qos: .utility).async { _ = self.pack }
    }

    var isAvailable: Bool { pack != nil }
    var shelfCount: Int { pack?.shelves.count ?? 0 }

    func shelf(_ index: Int) -> Shelf? {
        guard let pack, pack.shelves.indices.contains(index) else { return nil }
        return pack.shelves[index]
    }

    /// The authored theme with this id, as its shelf index.
    func authoredShelf(key: String) -> Int? { pack?.authoredByKey[key] }

    /// Every authored theme's shelf index, in the pack's order.
    var authoredShelves: [Int] { pack?.authored ?? [] }

    /// A text's words as the theme pick sets them beside the themes' names: lower case, letters
    /// only, the empty words dropped (the builder's `near_words`).
    func nearWords(of text: String) -> [String] {
        guard let pack else { return [] }
        return text.foldingLatinDiacritics.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init)
            .filter { $0.count > 1 && !pack.nearStop.contains($0) }
    }

    /// A reading of the question that opens exactly one shelf: what the theme pick hands the lanes.
    func resolution(opening shelf: Int) -> Resolution {
        guard let pack, pack.shelves.indices.contains(shelf) else { return Resolution() }
        var resolution = Resolution()
        resolution.matches = [Match(shelf: shelf, score: 1, coverage: 1)]
        resolution.isConfident = true
        return resolution
    }

    /// A shelf's name as a reader sees it. A chapter's is read from the headings pack.
    func title(of index: Int) -> String {
        guard let shelf = shelf(index) else { return "" }
        if shelf.kind == .chapter, let slug = shelf.slug {
            #if HAS_HADITH
            return HadithChapterHeadingIndex.shared.heading(slug: slug, index: shelf.ref)?.english ?? ""
            #else
            return ""
            #endif
        }
        return shelf.title
    }

    private static func url() -> URL? {
        Bundle.main.url(forResource: "ThemeAtlas", withExtension: "json.xz", subdirectory: "Data/Islam")
            ?? Bundle.main.url(forResource: "ThemeAtlas", withExtension: "json.xz", subdirectory: "Islam")
            ?? Bundle.main.url(forResource: "ThemeAtlas", withExtension: "json.xz")
    }

    private static func load() -> Pack? {
        guard let url = url(), let packed = try? Data(contentsOf: url, options: .mappedIfSafe),
              let raw = SolidPack.xzDecompress(packed),
              let json = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
              let books = json["books"] as? [String],
              let rows = json["shelves"] as? [[Any]],
              let standing = json["standing"] as? [Double] ?? (json["standing"] as? [NSNumber])?.map(\.doubleValue),
              let owner = json["entries"] as? [Int],
              let terms = json["terms"] as? [String: [Int]],
              let context = json["context"] as? [String: [Int]],
              // Every name must belong to a shelf that is there: a pack built wrong is no pack.
              owner.allSatisfy({ rows.indices.contains($0) }) else { return nil }
        var pack = Pack()
        pack.books = books
        pack.owner = owner
        pack.titleTerms = terms
        pack.contextTerms = context
        pack.roots = json["roots"] as? [String: String] ?? [:]
        pack.soft = Set(json["soft"] as? [String] ?? [])
        pack.nearStop = Set(json["nearStop"] as? [String] ?? [])
        for row in json["phrases"] as? [[Any]] ?? [] {
            guard row.count == 2, let words = row[0] as? [String], let replacement = row[1] as? String, !words.isEmpty else { continue }
            pack.phrases.append((words, replacement))
        }

        func narration(_ code: Int) -> Passage? {
            let book = code / 100_000
            guard books.indices.contains(book) else { return nil }
            return .narration(slug: books[book], row: code % 100_000)
        }
        func verse(_ code: Int) -> Passage { .verse(surah: code / 1_000, ayah: code % 1_000) }

        pack.shelves.reserveCapacity(rows.count)
        for (index, row) in rows.enumerated() {
            guard row.count >= 6, let kindCode = row[0] as? Int, let kind = Kind(rawValue: kindCode),
                  let title = row[1] as? String, let book = row[2] as? Int, let ref = row[3] as? Int,
                  let total = row[4] as? Int else { return nil }
            var members: [Member] = []
            var facets: [Facet] = []
            var key = ""
            var scope = ""
            var names: [[String]] = []
            var starts: [Int: String] = [:]
            var standsAlone = false
            var related: [Int] = []
            switch kind {
            case .theme, .topic, .passage:
                members = (row[5] as? [Int] ?? []).map { Member(passage: verse($0), same: verse($0)) }
            case .chapter, .kitab:
                // Pairs: the narration, then the best copy of it.
                let codes = row[5] as? [Int] ?? []
                var at = 0
                while at + 1 < codes.count {
                    if let passage = narration(codes[at]), let same = narration(codes[at + 1]) {
                        members.append(Member(passage: passage, same: same))
                    }
                    at += 2
                }
            case .subject:
                // The Encyclopedia's own narrations: named by the encyclopedia lane, not from here.
                break
            case .authored:
                // A verse is [code]; a narration is [-(code) - 1, -(its best copy's code) - 1].
                for entry in row[5] as? [[Int]] ?? [] {
                    guard let first = entry.first else { continue }
                    if first >= 0 {
                        members.append(Member(passage: verse(first), same: verse(first)))
                    } else if entry.count > 1, let passage = narration(-first - 1), let same = narration(-entry[1] - 1) {
                        members.append(Member(passage: passage, same: same))
                    }
                }
                if row.count > 6 {
                    for facet in row[6] as? [[Any]] ?? [] {
                        guard facet.count == 2, let label = facet[0] as? String, let group = facet[1] as? [Int] else { continue }
                        facets.append(Facet(label: label, members: group.filter { members.indices.contains($0) }))
                    }
                }
                if row.count > 7 { key = row[7] as? String ?? "" }
                if row.count > 8 { scope = row[8] as? String ?? "" }
                if row.count > 9 { names = row[9] as? [[String]] ?? [] }
                if row.count > 10 {
                    for pair in row[10] as? [[Any]] ?? [] {
                        guard pair.count == 2, let member = pair[0] as? Int, let words = pair[1] as? String else { continue }
                        starts[member] = words
                    }
                }
                if row.count > 11 { standsAlone = (row[11] as? Int ?? 0) == 1 }
                if row.count > 12 { related = (row[12] as? [Int] ?? []).filter { rows.indices.contains($0) } }
            }
            pack.shelves.append(Shelf(kind: kind, title: title, slug: books.indices.contains(book) ? books[book] : nil,
                                      ref: ref, total: total, members: members,
                                      standing: standing.indices.contains(index) ? standing[index] : 1,
                                      facets: facets, key: key, scope: scope, names: names, starts: starts,
                                      standsAlone: standsAlone, related: related))
            if !key.isEmpty { pack.authoredByKey[key] = index }
            if kind == .authored { pack.authored.append(index) }
        }
        for (name, key) in json["plain"] as? [String: String] ?? [:] {
            pack.plain[Self.plainForm(name)] = pack.authoredByKey[key]
        }
        // What a word is worth: rare in the names, worth more.
        let names = Double(owner.count)
        pack.defaultIDF = log(1 + names)
        pack.titleWeight = [Double](repeating: 0, count: owner.count)
        pack.idf.reserveCapacity(terms.count)
        // In the stems' sorted order, as the builder sums them: the same arithmetic on both sides.
        for stem in terms.keys.sorted() {
            let entries = terms[stem] ?? []
            let weight = log(1 + names / Double(max(1, entries.count)))
            pack.idf[stem] = weight
            for entry in entries where pack.titleWeight.indices.contains(entry) { pack.titleWeight[entry] += weight }
        }
        #if DEBUG
        pack.check = json["check"] as? [[Any]] ?? []
        #endif
        return pack
    }

    /// To six decimals, as Python's `round(x, 6)` gives it (ties to even, like `rint`).
    private static func rounded(_ value: Double) -> Double { (value * 1_000_000).rounded(.toNearestOrEven) / 1_000_000 }

    // MARK: The question's words

    /// The shorter known word `stem` derives from ("kindness" from "kind"), or nil.
    private static func derived(_ stem: String, known: (String) -> Bool) -> String? {
        for ending in endings {
            guard stem.count - ending.count >= 3, stem.hasSuffix(ending) else { continue }
            let base = String(stem.dropLast(ending.count))
            var candidates: [String] = [base, base + "e"]
            if base.hasSuffix("i") { candidates.append(String(base.dropLast()) + "y") }
            let letters = Array(base)
            if letters.count > 3, letters[letters.count - 1] == letters[letters.count - 2] {
                candidates.append(String(base.dropLast()))
            }
            if ending == "ion" || ending == "ive" { candidates.append(base + "t") }
            for candidate in candidates where candidate != stem && known(candidate) { return candidate }
        }
        // "patience" and "patient", "obedience" and "obedient".
        if stem.hasSuffix("nc") {
            let other = String(stem.dropLast()) + "t"
            if known(other) { return other }
        }
        return nil
    }

    /// A question's stem as the Atlas files it: its family's word, and for a word the Atlas has
    /// never seen, the longer word of the same family that it has ("music" for "musical"). An
    /// asking word stays itself ("since" is not "sincere").
    private static func knownForm(_ raw: String, in pack: Pack) -> String {
        func isKnown(_ stem: String) -> Bool { pack.titleTerms[stem] != nil || pack.contextTerms[stem] != nil }
        let stem = pack.roots[raw] ?? raw
        if isKnown(stem) || pack.soft.contains(stem) { return stem }
        if let root = derived(stem, known: isKnown) { return pack.roots[root] ?? root }
        for ending in endings {
            let longer = stem + ending
            if pack.roots[longer] != nil || isKnown(longer) { return pack.roots[longer] ?? longer }
        }
        return stem
    }

    private static let edgePunctuation = Set<Character>("!\"#$%&()*+,-./:;<=>?@[\\]^_{|}~'\u{201C}\u{201D}\u{2026}")
    private static let apostrophes = Set<Character>("\u{2019}\u{2018}`\u{02BC}")

    /// A word of a text as the phrase rows are matched: lower case, without the app's own marks, one
    /// kind of apostrophe, no punctuation at its ends.
    private static func cleanToken(_ token: Substring) -> String {
        var characters = String(token).foldingLatinDiacritics.lowercased().map { apostrophes.contains($0) ? "'" : $0 }
        while let first = characters.first, edgePunctuation.contains(first) { characters.removeFirst() }
        while let last = characters.last, edgePunctuation.contains(last) { characters.removeLast() }
        return String(characters)
    }

    /// `text` with each phrase of the pack read as the words it stands for; a text with no phrase
    /// in it comes back untouched. The builder's `Atlas.rewrite`, step for step.
    private static func rewrite(_ text: String, in pack: Pack) -> String {
        guard !pack.phrases.isEmpty else { return text }
        let tokens = text.split(whereSeparator: { $0.isWhitespace })
        let cleaned = tokens.map(cleanToken)
        var out: [String] = []
        var index = 0
        var changed = false
        while index < tokens.count {
            var matched = false
            for phrase in pack.phrases where index + phrase.words.count <= tokens.count
                && Array(cleaned[index..<(index + phrase.words.count)]) == phrase.words {
                out.append(phrase.replacement)
                index += phrase.words.count
                changed = true
                matched = true
                break
            }
            if !matched {
                out.append(String(tokens[index]))
                index += 1
            }
        }
        return changed ? out.joined(separator: " ") : text
    }

    /// The question's stems as the Atlas files them, each once, in order.
    func terms(of question: String) -> [String] {
        guard let pack else { return [] }
        var seen = Set<String>()
        var out: [String] = []
        for stem in AskAIWords.stems(Self.rewrite(question, in: pack), dropping: AskAIWords.questionWords) {
            let form = Self.knownForm(stem, in: pack)
            if seen.insert(form).inserted { out.append(form) }
        }
        return out
    }

    // MARK: Finding the shelves

    /// The question's shelves, best first, and whether the app is sure of the subject: the theme a
    /// plain name belongs to, when the question asks about nothing else, else what its words match.
    func resolve(_ question: String, limit: Int = 40) -> Resolution {
        var resolution = resolveByWords(question, limit: limit)
        guard let shelf = plainShelf(for: question), !(resolution.isConfident && resolution.matches.first?.shelf == shelf) else {
            return resolution
        }
        let score = resolution.matches.first?.score ?? 1
        resolution.matches.removeAll { $0.shelf == shelf }
        resolution.matches.insert(Match(shelf: shelf, score: score, coverage: 1), at: 0)
        if self.shelf(shelf)?.standsAlone == true { resolution.matches = [resolution.matches[0]] }
        resolution.isConfident = true
        return resolution
    }

    // MARK: A plain name

    /// The theme a question is about when it asks about one plain name and nothing else ("What does
    /// Islam say about women?", "Who was Jesus?"). The word scores cannot tell there: "women" is in
    /// the names of a dozen themes, and "Allah" is left out as a word that is everywhere.
    func plainShelf(for question: String) -> Int? {
        guard let pack, !pack.plain.isEmpty, question.count <= 90 else { return nil }
        var name = Self.plainForm(question)
        if let shelf = pack.plain[name] { return shelf }
        // "Tell me about the life of Umar in Islam": the asking words come off one layer at a time.
        for _ in 0..<3 {
            let whole = NSRange(location: 0, length: (name as NSString).length)
            let bare = Self.askingAround.stringByReplacingMatches(in: name, range: whole, withTemplate: "").trimmingCharacters(in: .whitespaces)
            guard !bare.isEmpty, bare != name else { return nil }
            name = bare
            if let shelf = pack.plain[name] { return shelf }
        }
        return nil
    }

    /// The names of names.txt, for the tests.
    var plainNames: [String: Int] { pack?.plain ?? [:] }

    private static func plainForm(_ text: String) -> String {
        AskAILexicon.fold(text).split(separator: " ").joined(separator: " ")
    }

    /// The words around the one thing a question asks about, at its start or its end.
    private static let askingAround: NSRegularExpression = {
        let source = "(islam|the (holy |noble )?quran( and (the )?(sunnah|hadith))?|(holy |noble )?quran|allah|god|the (holy )?prophet( muhammad)?|prophet muhammad|(the )?hadiths?|the sunnah|muslims)"
        let starts = [
            "what (does|do|did|has|have) \(source) (say|says|said|teach|teaches|mention|mentions|think|believe) (about|on|of|regarding)",
            "(can you |could you |please )*(tell|teach) me (more )?about", "(can you |could you |please )*(explain|describe)", "(please )?talk about",
            "i (want|would like|need) to (know|learn)( more)? about", "(who|what) (is|are|was|were)", "(whos|whats)",
            "(tell me |teach me )?(the )?(story|stories|history|biography) of", "what happened to",
            "(the )?(islam|islamic|quranic)( view| views| teaching| teachings| perspective)? (on|of|about)", "(the )?quran on",
            "the", "a", "an", "prophet", "nabi", "hazrat", "sayyiduna",
        ]
        return try! NSRegularExpression(pattern: "^(\(starts.joined(separator: "|"))) (?=\\S)|(?<=\\S) (in|according to) \(source)$")
    }()

    /// `resolve` by the names' words alone: what the builder measures, and what the pack's check
    /// questions hold the two sides to.
    func resolveByWords(_ question: String, limit: Int = 40) -> Resolution {
        guard let pack else { return Resolution() }
        var resolution = Resolution()
        let terms = terms(of: question)
        resolution.terms = terms
        let hard = terms.filter { !pack.soft.contains($0) }
        guard !hard.isEmpty else { return resolution }
        var weights: [String: Double] = [:]
        for term in terms { weights[term] = pack.idf[term] ?? pack.defaultIDF }
        let hardMass = hard.reduce(0) { $0 + (weights[$1] ?? 0) }
        guard hardMass > 0 else { return resolution }

        // Per name, per question term (by its place in `terms`): how strongly it matched, and
        // whether in the name itself (not only in the label's context).
        struct Hit { var strength: Double; var inTitle: Bool }
        var matched: [Int: [Int: Hit]] = [:]
        for (position, term) in terms.enumerated() {
            for entry in pack.titleTerms[term] ?? [] {
                matched[entry, default: [:]][position] = Hit(strength: 1, inTitle: true)
            }
            for entry in pack.contextTerms[term] ?? [] where matched[entry]?[position] == nil {
                matched[entry, default: [:]][position] = Hit(strength: Self.contextWeight, inTitle: false)
            }
        }
        let hardPositions = terms.indices.filter { !pack.soft.contains(terms[$0]) }

        struct Scored { var score: Double; var coverage: Double; var share: Double; var named: Int; var entry: Int }
        var bestOf: [Int: Scored] = [:]
        for (entry, slot) in matched {
            // A shelf must carry one of the question's own subject words in its NAME.
            guard hardPositions.contains(where: { slot[$0]?.inTitle == true }) else { continue }
            // Every sum runs in the question's word order, so this arithmetic is the builder's.
            var mass = 0.0, softBonus = 0.0, titled = 0.0
            var named = 0
            for position in terms.indices {
                guard let hit = slot[position] else { continue }
                let weight = weights[terms[position]] ?? 0
                if pack.soft.contains(terms[position]) {
                    softBonus += weight * hit.strength
                } else {
                    mass += weight * hit.strength
                    if hit.inTitle { named += 1 }
                }
                if hit.inTitle { titled += weight }
            }
            let coverage = mass / hardMass
            guard coverage >= Self.minCoverage, pack.owner.indices.contains(entry) else { continue }
            let nameWeight = pack.titleWeight.indices.contains(entry) ? pack.titleWeight[entry] : 0
            let share = nameWeight > 0 ? min(1, titled / nameWeight) : 0
            let shelf = pack.owner[entry]
            // Rounded, so two shelves that score the same to the eye are a tie the shelf order settles.
            let score = Self.rounded((mass + 0.15 * softBonus) * coverage * (0.55 + 0.45 * share) * pack.shelves[shelf].standing)
            // A shelf answers by its best name; of two equally good names, the earlier one, so the
            // answer never depends on a dictionary's order.
            if let held = bestOf[shelf], !(score > held.score || (score == held.score && entry < held.entry)) { continue }
            bestOf[shelf] = Scored(score: score, coverage: coverage, share: share, named: named, entry: entry)
        }
        guard !bestOf.isEmpty else { return resolution }
        // Best first; equal scores in the shelves' own order, so the order never depends on a
        // dictionary's.
        let ranked = bestOf.sorted { a, b in a.value.score != b.value.score ? a.value.score > b.value.score : a.key < b.key }
        let best = ranked[0].value.score
        resolution.matches = ranked.prefix { $0.value.score >= best * Self.keepShare }.prefix(limit)
            .map { Match(shelf: $0.key, score: $0.value.score, coverage: $0.value.coverage) }
        // A theme marked to stand alone is handed over by itself when it is the best match.
        if let first = resolution.matches.first, pack.shelves[first.shelf].standsAlone {
            resolution.matches = [first]
        }
        // Sure when the question and a shelf's name account for each other. One word of a two-word
        // question is not its subject ("change" in "change the reciter"), unless that word carries
        // most of the question and is the whole of the name it matched: one word out of a longer
        // name ("hungry" out of "hungry while praying") is not that name's subject, and being sure
        // on it sent "hungry while fasting" to the prayer.
        resolution.isConfident = ranked.prefix(3).contains {
            $0.value.coverage * (0.3 + 0.7 * $0.value.share) >= Self.confident
                && ($0.value.named >= 2 || ($0.value.coverage >= Self.sureCoverage && $0.value.share >= Self.wholeName))
        }
        return resolution
    }

    /// The theme lanes' candidates: the best shelves' key evidence. A passage is worth what its
    /// best shelf gives it plus half of the next and a quarter of the one after (the labels
    /// agreeing is the strongest sign there is), and a narration recorded in several collections
    /// is told once: in the copy a hand-written theme lists, else by its best-standing copy.
    func candidates(for resolution: Resolution, verses verseLimit: Int = 12, narrations narrationLimit: Int = 12)
        -> (verses: [Candidate], narrations: [Candidate]) {
        guard let pack else { return ([], []) }
        var worths: [Passage: [Double]] = [:]
        var home: [Passage: Int] = [:]
        var order: [Passage] = []
        // Per narration (by its best copy): the copy the first hand-written theme lists, and where
        // that theme starts its window.
        var shown: [Passage: Passage] = [:]
        var starts: [Passage: String] = [:]
        let best = resolution.matches.first?.score ?? 1
        for match in resolution.matches {
            let shelf = pack.shelves[match.shelf]
            // A shelf speaks as loudly as it is close to the best match, and a hand-written theme's
            // list is all key evidence, so it falls away slowly; a source label's own order is a
            // mechanical ranking, trusted for its first few.
            let ratio = match.score / best
            let weight = match.score * ratio * ratio
            let decay = shelf.kind == .authored ? Self.authoredDecay : Self.labelDecay
            let places = resolution.lead?.shelf == match.shelf ? Self.places(in: shelf, leading: resolution.lead?.facets ?? []) : nil
            for (rank, member) in shelf.members.enumerated() {
                let worth = weight / (1 + decay * Double(places?[rank] ?? rank))
                if worths[member.same] == nil {
                    order.append(member.same)
                    home[member.same] = match.shelf
                }
                worths[member.same, default: []].append(worth)
                if shelf.kind == .authored, shown[member.same] == nil {
                    shown[member.same] = member.passage
                    starts[member.same] = shelf.starts[rank]
                }
            }
        }
        var verses: [Candidate] = []
        var narrations: [Candidate] = []
        for passage in order {
            var total = 0.0
            var share = 1.0
            for worth in (worths[passage] ?? []).sorted(by: >) {
                total += worth * share
                share *= 0.5
            }
            let candidate = Candidate(passage: shown[passage] ?? passage, shelf: home[passage] ?? 0,
                                      worth: Self.rounded(total), start: starts[passage])
            if case .verse = passage { verses.append(candidate) } else { narrations.append(candidate) }
        }
        // Stable: equal worths keep the order they were found in.
        func ranked(_ list: [Candidate], _ limit: Int) -> [Candidate] {
            Array(list.enumerated().sorted { a, b in
                a.element.worth != b.element.worth ? a.element.worth > b.element.worth : a.offset < b.offset
            }.map(\.element).prefix(limit))
        }
        return (ranked(verses, verseLimit), ranked(narrations, narrationLimit))
    }

    /// Each member's place when `facets` lead the shelf: the first passage of each of them, then the
    /// second of each, and a little behind them the others in the theme's own order.
    private static func places(in shelf: Shelf, leading facets: [Int]) -> [Int]? {
        let groups = facets.filter(shelf.facets.indices.contains).map { shelf.facets[$0].members }
        guard let deepest = groups.map(\.count).max(), deepest > 0 else { return nil }
        var places = [Int?](repeating: nil, count: shelf.members.count)
        var next = 0
        for depth in 0..<deepest {
            for group in groups where depth < group.count && places.indices.contains(group[depth]) && places[group[depth]] == nil {
                places[group[depth]] = next
                next += 1
            }
        }
        next += leadGap
        return places.map { place in
            if let place { return place }
            defer { next += 1 }
            return next
        }
    }

    #if DEBUG
    /// Every way this resolver answers one of the pack's check questions differently from the
    /// builder's reference (Scripts/askai_atlas.py), one line each. Empty when the two agree.
    func selfCheck() -> [String] {
        guard let pack else { return ["the Theme Atlas pack did not load"] }
        guard !pack.check.isEmpty else { return ["the pack carries no check questions"] }
        var problems: [String] = []
        for row in pack.check {
            guard row.count == 6, let question = row[0] as? String, let sure = row[1] as? Int,
                  let terms = row[2] as? [String], let shelves = row[3] as? [Int],
                  let verses = row[4] as? [Int], let narrations = row[5] as? [Int] else {
                problems.append("a check row is malformed")
                continue
            }
            let resolution = resolveByWords(question)
            if resolution.terms != terms { problems.append("\(question): terms \(resolution.terms), the builder has \(terms)") }
            if resolution.isConfident != (sure == 1) { problems.append("\(question): sure \(resolution.isConfident), the builder has \(sure == 1)") }
            let mine = resolution.matches.prefix(6).map(\.shelf)
            if mine != shelves { problems.append("\(question): shelves \(mine), the builder has \(shelves)") }
            let found = candidates(for: resolution, verses: 8, narrations: 8)
            let myVerses = found.verses.compactMap { candidate -> Int? in
                if case .verse(let surah, let ayah) = candidate.passage { return surah * 1_000 + ayah }
                return nil
            }
            if myVerses != verses { problems.append("\(question): verses \(myVerses), the builder has \(verses)") }
            let myNarrations = found.narrations.compactMap { candidate -> Int? in
                guard case .narration(let slug, let row) = candidate.passage, let book = pack.books.firstIndex(of: slug) else { return nil }
                return book * 100_000 + row
            }
            if myNarrations != narrations { problems.append("\(question): narrations \(myNarrations), the builder has \(narrations)") }
        }
        return problems
    }

    /// "-askAINoThemes": the search without the Atlas, to score the same build with and without it.
    static let isOff = ProcessInfo.processInfo.arguments.contains("-askAINoThemes")
    #else
    static let isOff = false
    #endif

    /// Whether this app holds what a theme points at. Al-Adhan has Ask AI without the Quran or the
    /// hadith books: asking the model for a theme there would cost seconds and open nothing.
    #if HAS_QURAN || HAS_HADITH
    static let hasPassages = true
    #else
    static let hasPassages = false
    #endif
}

#endif
