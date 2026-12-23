import Foundation
import FoundationModels
import NaturalLanguage

// A Mac probe for Ask AI's theme pick: given a question the app could not place by its words,
// which hand-written theme does the on-device model file it under, and how fast.
//
//   swiftc -O -parse-as-library pick.swift -o pick
//   ./pick <input.json> <vectors|one|tree|flat> [limit]
//
// input.json (written by pick_data.py): {"groups": [{"title", "themes": [index]}],
//   "themes": [{"key", "title", "names": [title and aliases]}], "questions": [{"id", "q"}]}
//
//   vectors   no model: the nearest theme by word vectors (the app's existing kind of matching)
//   one       word vectors shortlist `limit` themes (default 20), the model picks one
//   gloss     the same, and the prompt lists each heading with a few words on what it covers
//   two       as gloss, and the model also names the next best heading (`second` in the output)
//   sentence  no model: the nearest theme by Apple's sentence vectors (NLEmbedding.sentenceEmbedding)
//   context   no model: the nearest theme by Apple's contextual vectors (NLContextualEmbedding, mean of tokens)
//   sgloss / cgloss   as gloss, with the short list from the sentence or the contextual vectors
//   given <limit> <rows.jsonl>   as gloss, with each question's short list read from another run's
//             rows (their "shortlist"), to try a list built outside this probe
//   tree      the model picks a group, then a theme inside it (two picks)
//   flat      the model picks from every theme of the group the vectors rank first (one pick)
//
// One JSON object per question on stdout: id, mode, pick (a theme key, "none" or null), seconds,
// shortlist, error. The pick is a tool call whose argument must be one of the listed names; the
// tool hangs up at the first call, so the model cannot browse.

struct Theme: Decodable { var key: String; var title: String; var names: [String]; var gloss: String? }
struct Group: Decodable { var title: String; var themes: [Int] }
struct Question: Decodable { var id: String; var q: String }
struct Input: Decodable { var groups: [Group]; var themes: [Theme]; var questions: [Question] }

final class Box: @unchecked Sendable {
    private let lock = NSLock()
    private var value: String?
    private var other: String?
    func set(_ new: String, second: String? = nil) { lock.lock(); if value == nil { value = new; other = second }; lock.unlock() }
    func get() -> String? { lock.lock(); defer { lock.unlock() }; return value }
    func second() -> String? { lock.lock(); defer { lock.unlock() }; return other }
}

struct Picked: Error {}

struct OpenSubject: Tool {
    let name = "openSubject"
    let description = "Opens the one subject heading in the library that the reader's question belongs under."
    let parameters: GenerationSchema
    let box: Box
    func call(arguments: GeneratedContent) async throws -> String {
        box.set((try? arguments.value(String.self, forProperty: "subject")) ?? "",
                second: try? arguments.value(String.self, forProperty: "second"))
        throw Picked()
    }
}

let noneOfThese = "None of these"
/// The second heading of the last two-heading pick (the probe asks one question at a time).
nonisolated(unsafe) var lastSecond: String?
let model = SystemLanguageModel(guardrails: .permissiveContentTransformations)

/// One pick from `names` (plus "None of these"): the name, nil on a timeout, a refusal or no call.
func pick(_ question: String, among names: [String], what: String, list: String? = nil, limit: Double = 8,
          two: Bool = false) async -> (String?, String?) {
    let subject = DynamicGenerationSchema(name: "subject", description: "The \(what) the question belongs under", anyOf: names + [noneOfThese])
    let next = DynamicGenerationSchema(name: "second", description: "The next best \(what) for the question, a different one", anyOf: names + [noneOfThese])
    let root = DynamicGenerationSchema(name: "Arguments", properties: two
        ? [.init(name: "subject", schema: subject), .init(name: "second", schema: next)]
        : [.init(name: "subject", schema: subject)])
    guard let schema = try? GenerationSchema(root: root, dependencies: []) else { return (nil, "schema") }
    let box = Box()
    defer { lastSecond = box.second() }
    let session = LanguageModelSession(model: model, tools: [OpenSubject(parameters: schema, box: box)],
        instructions: two
            ? "You file a reader's question about Islam under the \(what) that fits it best, and you name the next best \(what) as a second. Call openSubject once with both. If none fits, call it with \"\(noneOfThese)\"."
            : "You file a reader's question about Islam under the one \(what) that fits it best. Call openSubject once with that \(what). If none fits, call it with \"\(noneOfThese)\".")
    let work = Task { () -> String? in
        do {
            let prompt = list.map { "SUBJECT HEADINGS\n\($0)\n\nQUESTION: \(question)" } ?? "QUESTION: \(question)"
            _ = try await session.respond(to: prompt, options: GenerationOptions(temperature: 0, maximumResponseTokens: 60))
            return nil
        } catch is CancellationError {
            return "cancelled"
        } catch {
            return box.get() == nil ? String(String(describing: error).prefix(120)) : nil
        }
    }
    let timer = Task { try? await Task.sleep(nanoseconds: UInt64(limit * 1_000_000_000)); work.cancel() }
    let failure = await work.value
    timer.cancel()
    if let picked = box.get() { return (picked, nil) }
    return (nil, failure ?? "no call")
}

// Word vectors: a question scores a name as the mean, over the question's words, of the nearest
// word of the name; a theme takes its best name.
let stop: Set<String> = ["the", "a", "an", "is", "it", "to", "of", "in", "on", "and", "or", "i", "my", "me", "do", "does", "did",
                         "what", "how", "why", "when", "who", "can", "should", "about", "for", "with", "that", "this", "be", "are",
                         "was", "have", "has", "not", "if", "they", "there", "at", "so", "we", "you", "am", "from", "say", "says", "islam", "allah", "quran"]
func words(_ text: String) -> [String] {
    text.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init).filter { $0.count > 1 && !stop.contains($0) }
}
let embedder = NLEmbedding.wordEmbedding(for: .english)
var vectorCache: [String: [Double]?] = [:]
func vector(_ word: String) -> [Double]? {
    if let cached = vectorCache[word] { return cached }
    let found = embedder?.vector(for: word)
    vectorCache[word] = found
    return found
}
func cosine(_ a: [Double], _ b: [Double]) -> Double {
    var dot = 0.0, na = 0.0, nb = 0.0
    for i in 0..<min(a.count, b.count) { dot += a[i] * b[i]; na += a[i] * a[i]; nb += b[i] * b[i] }
    return na > 0 && nb > 0 ? dot / (na.squareRoot() * nb.squareRoot()) : 0
}
func score(_ question: [String], _ name: [String]) -> Double {
    guard !question.isEmpty, !name.isEmpty else { return 0 }
    var total = 0.0
    for q in question {
        var best = 0.0
        for n in name {
            if n == q { best = 1; break }
            if let a = vector(q), let b = vector(n) { best = max(best, cosine(a, b)) }
        }
        total += best
    }
    // A long name that covers the question is as good as a short one; a name the question only
    // touches is not, so the name's own words count for a third.
    var back = 0.0
    for n in name {
        var best = 0.0
        for q in question {
            if n == q { best = 1; break }
            if let a = vector(q), let b = vector(n) { best = max(best, cosine(a, b)) }
        }
        back += best
    }
    return 0.67 * total / Double(question.count) + 0.33 * back / Double(name.count)
}

// Whole-sentence vectors, for the modes that rank themes by them.
let sentenceEmbedder = NLEmbedding.sentenceEmbedding(for: .english)
var contextual: NLContextualEmbedding?
var sentenceCache: [String: [Double]] = [:]
func sentenceVector(_ text: String, contextualModel: Bool) -> [Double]? {
    let key = (contextualModel ? "c:" : "s:") + text
    if let cached = sentenceCache[key] { return cached }
    var found: [Double]?
    if contextualModel {
        guard let model = contextual, let result = try? model.embeddingResult(for: text, language: .english) else { return nil }
        var sum = [Double](repeating: 0, count: model.dimension)
        var count = 0
        result.enumerateTokenVectors(in: text.startIndex..<text.endIndex) { vector, _ in
            for i in 0..<min(sum.count, vector.count) { sum[i] += vector[i] }
            count += 1
            return true
        }
        found = count > 0 ? sum.map { $0 / Double(count) } : nil
    } else {
        found = sentenceEmbedder?.vector(for: text)
    }
    if let found { sentenceCache[key] = found }
    return found
}

@main
struct PickProbe {
    static func main() async {
        let arguments = CommandLine.arguments
        guard arguments.count > 2, let data = FileManager.default.contents(atPath: arguments[1]),
              let input = try? JSONDecoder().decode(Input.self, from: data) else {
            print("usage: pick <input.json> <vectors|one|tree|flat> [limit]")
            return
        }
        let mode = arguments[2]
        let limit = arguments.count > 3 ? Int(arguments[3]) ?? 20 : 20
        let nameWords = input.themes.map { $0.names.map(words) }
        let groupOf: [Int: Int] = Dictionary(uniqueKeysWithValues: input.groups.enumerated().flatMap { g, group in group.themes.map { ($0, g) } })
        var givenLists: [String: [String]] = [:]
        if mode == "given", arguments.count > 4, let text = try? String(contentsOfFile: arguments[4], encoding: .utf8) {
            for line in text.split(separator: "\n") {
                if let row = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                   let id = row["id"] as? String, let list = row["shortlist"] as? [String] { givenLists[id] = list }
            }
        }
        let indexOfKey = Dictionary(uniqueKeysWithValues: input.themes.enumerated().map { ($1.key, $0) })
        let wholeSentences = ["sentence", "context", "sgloss", "cgloss"].contains(mode)
        let usesContext = mode == "context" || mode == "cgloss"
        if usesContext {
            guard let model = NLContextualEmbedding(language: .english) else { print("no contextual embedding for English"); return }
            if !model.hasAvailableAssets {
                let result = try? await model.requestAssets()
                guard result == .available else { print("the contextual embedding's assets are not on this Mac"); return }
            }
            do { try model.load() } catch { print("the contextual embedding did not load: \(error)"); return }
            contextual = model
        }
        for question in input.questions {
            let started = Date()
            let asked = words(question.q)
            var ranked: [(Int, Double)] = []
            for index in input.themes.indices {
                var best = 0.0
                if wholeSentences {
                    // A theme is as near as its nearest name: its title, an alias, or its title with its gloss.
                    let theme = input.themes[index]
                    let names = theme.names + [(theme.gloss ?? "").isEmpty ? theme.title : "\(theme.title): \(theme.gloss ?? "")"]
                    if let q = sentenceVector(question.q, contextualModel: usesContext) {
                        for name in names {
                            if let n = sentenceVector(name, contextualModel: usesContext) { best = max(best, cosine(q, n)) }
                        }
                    }
                } else {
                    for name in nameWords[index] { best = max(best, score(asked, name)) }
                }
                ranked.append((index, best))
            }
            ranked.sort { (a: (Int, Double), b: (Int, Double)) -> Bool in a.1 != b.1 ? a.1 > b.1 : a.0 < b.0 }
            var picked: String?
            var secondPick: String?
            var failure: String?
            var shortlist: [Int] = []
            switch mode {
            case "vectors":
                picked = ranked.first.map { input.themes[$0.0].key }
                shortlist = ranked.prefix(5).map { $0.0 }
            case "sentence", "context":
                picked = ranked.first.map { input.themes[$0.0].key }
                shortlist = ranked.prefix(limit).map { $0.0 }
            case "one", "gloss", "two", "sgloss", "cgloss", "given":
                shortlist = mode == "given"
                    ? (givenLists[question.id] ?? []).prefix(limit).compactMap { indexOfKey[$0] }
                    : ranked.prefix(limit).map { $0.0 }
                let list = mode != "one" ? shortlist.map { index -> String in
                    let theme = input.themes[index]
                    return (theme.gloss ?? "").isEmpty ? "- \(theme.title)" : "- \(theme.title): \(theme.gloss ?? "")"
                }.joined(separator: "\n") : nil
                let (name, error) = await pick(question.q, among: shortlist.map { input.themes[$0].title }, what: "subject heading", list: list,
                                               two: mode == "two")
                let other = mode == "two" ? lastSecond : nil
                failure = error
                picked = name.map { name in shortlist.first { input.themes[$0].title == name }.map { input.themes[$0].key } ?? "none" }
                secondPick = other.flatMap { name in shortlist.first { input.themes[$0].title == name }.map { input.themes[$0].key } }
            case "tree", "flat":
                var group: Int?
                if mode == "tree" {
                    let (name, error) = await pick(question.q, among: input.groups.map(\.title), what: "area")
                    failure = error
                    group = name.flatMap { name in input.groups.firstIndex { $0.title == name } }
                    if name != nil && group == nil { picked = "none" }
                } else {
                    group = ranked.first.flatMap { groupOf[$0.0] }
                }
                if let group {
                    shortlist = input.groups[group].themes
                    let (name, error) = await pick(question.q, among: shortlist.map { input.themes[$0].title }, what: "subject heading")
                    failure = error
                    picked = name.map { name in shortlist.first { input.themes[$0].title == name }.map { input.themes[$0].key } ?? "none" }
                }
            default:
                print("unknown mode \(mode)")
                return
            }
            let row: [String: Any] = ["id": question.id, "mode": mode, "pick": picked ?? NSNull(),
                                      "second": secondPick ?? NSNull(),
                                      "seconds": (Date().timeIntervalSince(started) * 100).rounded() / 100,
                                      "shortlist": shortlist.map { input.themes[$0].key }, "error": failure ?? NSNull()]
            if let line = try? JSONSerialization.data(withJSONObject: row, options: [.sortedKeys]) {
                print(String(decoding: line, as: UTF8.self))
                fflush(stdout)
            }
        }
    }
}
