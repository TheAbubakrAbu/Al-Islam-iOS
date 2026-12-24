import Foundation
import Accelerate
#if canImport(FoundationModels)
import FoundationModels
#endif

// Ask AI's theme pick: the question the app could not place by its words, filed under one of the
// hand-written themes by the on-device model.
//
// The Theme Atlas (ThemeAtlas.swift) finds a question's subject by the words it shares with a
// theme's names. "People talk about me behind my back" shares none with Backbiting, so the Atlas
// stays quiet and the answer is built from whatever shares the question's words. This is the step
// that reads the MEANING, in two parts (Docs/Product/Ask AI Themes Plan.md, Phase 3):
//
//   1. A shortlist, no model: every theme's names (its title, each alias, each part of its scope
//      note) set beside the question by word vectors, the twenty nearest kept.
//   2. One pick: the model is shown those twenty headings, each with a few words on what it covers,
//      and files the question under one of them, or under "None of these".
//
// The pick is a tool call whose one argument can only be a listed heading, and the tool hangs up at
// the first call. Measured on the Mac before it was built (2026-12-22, the 22 answer-key questions
// the Atlas is unsure of): a two-step pick (an area, then a theme) was right for 23%; one pick from
// twenty bare titles 68%; the same with each heading's scope beside it 77%, in about 1.7 seconds,
// with no refusal. Left to browse freely the model loops, so it never gets more than this one call.
//
// What it returns is a shelf of the Atlas and nothing else: the passages are the theme's own key
// evidence, written and fact-checked ahead of time. The model chooses where to look; it adds no
// passage and no ruling of its own.

#if os(iOS)

enum AskAIThemeResolver {
    /// How many headings the model chooses among.
    static let shortlistSize = 20
    /// A picked theme's lanes weigh this much of a theme the app placed by its own words: the pick
    /// is right about three times in four, so its passages join the search's and do not bury it.
    static let pickedWeight = 0.75
    /// The pick is given up on after this long, and the search goes on without it.
    static var timeLimit: Double {
        #if DEBUG
        // "-askAIThemePickLimit 12": a longer wait, so a run on a busy Mac measures the pick and
        // not the Mac.
        let arguments = ProcessInfo.processInfo.arguments
        if let at = arguments.firstIndex(of: "-askAIThemePickLimit"), arguments.indices.contains(at + 1),
           let seconds = Double(arguments[at + 1]), seconds > 0 { return seconds }
        #endif
        return 4
    }

    #if DEBUG
    /// "-askAINoThemePick": the search without the model's pick, to score the same build both ways.
    static let isOff = ProcessInfo.processInfo.arguments.contains("-askAINoThemePick")
    #else
    static let isOff = false
    #endif

    /// The kinds of question the model files under a theme. A story, a dua and a reference have lanes of
    /// their own, and a wrong theme beside them is worse than none. (A story that names its theme opens
    /// it without being asked about: AskAIRetriever.)
    static func asks(_ intent: AskAIIntent) -> Bool {
        switch intent {
        case .general, .ruling, .howTo, .scripture, .hadith, .define: return true
        default: return false
        }
    }

    // MARK: The shortlist (word vectors, no model)

    /// The themes' names as word vectors, built once: about two thousand words.
    private struct Vocabulary {
        /// The authored themes' shelves, in the pack's order.
        var shelves: [Int] = []
        /// Per theme, per name, the name's words as indices into `words`.
        var names: [[[Int]]] = []
        var index: [String: Int] = [:]
        var count = 0
        var dimension = 0
        /// `count` rows of `dimension`, unit length; a word the embedding does not know is zeros.
        var matrix: [Float] = []
    }

    private static let lock = NSLock()
    nonisolated(unsafe) private static var vocabulary: Vocabulary?
    nonisolated(unsafe) private static var didBuild = false

    private static func loadedVocabulary() -> Vocabulary? {
        lock.lock()
        defer { lock.unlock() }
        if !didBuild {
            didBuild = true
            vocabulary = buildVocabulary()
        }
        return vocabulary
    }

    private static func buildVocabulary() -> Vocabulary? {
        let atlas = ThemeAtlas.shared
        var built = Vocabulary()
        var words: [String] = []
        for shelf in atlas.authoredShelves {
            guard let theme = atlas.shelf(shelf), !theme.names.isEmpty else { continue }
            built.shelves.append(shelf)
            built.names.append(theme.names.map { name in
                name.map { word -> Int in
                    if let known = built.index[word] { return known }
                    built.index[word] = words.count
                    words.append(word)
                    return words.count - 1
                }
            })
        }
        guard !built.shelves.isEmpty, SemanticSearchEngine.isSupported else { return nil }
        let vectors = SemanticSearchEngine.vectors(forWords: words)
        guard let dimension = vectors.lazy.compactMap({ $0?.count }).first, dimension > 0 else { return nil }
        built.count = words.count
        built.dimension = dimension
        built.matrix = [Float](repeating: 0, count: words.count * dimension)
        for (row, vector) in vectors.enumerated() {
            guard let vector, vector.count == dimension else { continue }
            built.matrix.replaceSubrange((row * dimension)..<((row + 1) * dimension), with: vector)
        }
        return built
    }

    /// Reads the Atlas and builds the themes' word vectors ahead of the first question (Ask AI
    /// opening), off the main thread.
    static func prewarm() {
        DispatchQueue.global(qos: .utility).async {
            guard ThemeAtlas.shared.isAvailable, !ThemeAtlas.isOff, !isOff else { return }
            _ = loadedVocabulary()
            #if HAS_HADITH
            // The chapters' headings unpack to Caches on their first use after an update: not on the
            // main thread, in the middle of an answer.
            _ = HadithChapterHeadingIndex.shared
            #endif
        }
    }

    /// The themes nearest the question by word vectors, nearest first, as Atlas shelves. A name
    /// answers a question by how well it covers the question's words (two thirds) and how much of
    /// the name the question accounts for (one third), a word standing for itself even where the
    /// embedding does not know it; a theme answers by its best name. Empty when the question has no
    /// word to go on, or the device has no English word vectors.
    static func shortlist(for question: String, limit: Int = shortlistSize) -> [Int] {
        let asked = ThemeAtlas.shared.nearWords(of: question)
        guard !asked.isEmpty, let vocabulary = loadedVocabulary() else { return [] }
        let count = vocabulary.count, dimension = vocabulary.dimension
        // nearness[q * count + w]: how near the question's word q is to the vocabulary's word w.
        var nearness = [Float](repeating: 0, count: asked.count * count)
        let askedVectors = SemanticSearchEngine.vectors(forWords: asked)
        var row = [Float](repeating: 0, count: count)
        for (q, word) in asked.enumerated() {
            if let vector = askedVectors[q], vector.count == dimension {
                vDSP_mmul(vocabulary.matrix, 1, vector, 1, &row, 1, vDSP_Length(count), 1, vDSP_Length(dimension))
                for w in 0..<count { nearness[q * count + w] = max(0, row[w]) }
            }
            if let same = vocabulary.index[word] { nearness[q * count + same] = 1 }
        }
        var ranked: [(shelf: Int, score: Float)] = []
        ranked.reserveCapacity(vocabulary.shelves.count)
        for (theme, names) in vocabulary.names.enumerated() {
            var best: Float = 0
            for name in names where !name.isEmpty {
                var covered: Float = 0
                for q in asked.indices {
                    var nearest: Float = 0
                    for w in name { nearest = max(nearest, nearness[q * count + w]) }
                    covered += nearest
                }
                var accounted: Float = 0
                for w in name {
                    var nearest: Float = 0
                    for q in asked.indices { nearest = max(nearest, nearness[q * count + w]) }
                    accounted += nearest
                }
                best = max(best, 0.67 * covered / Float(asked.count) + 0.33 * accounted / Float(name.count))
            }
            ranked.append((vocabulary.shelves[theme], best))
        }
        guard let top = ranked.map(\.score).max(), top > 0 else { return [] }
        // Nearest first; equal scores in the pack's order.
        return ranked.enumerated().sorted { a, b in
            a.element.score != b.element.score ? a.element.score > b.element.score : a.offset < b.offset
        }.prefix(limit).map(\.element.shelf)
    }

    // MARK: The pick (one call of the on-device model)

    struct Pick: Sendable {
        /// The theme's shelf in the Atlas, or nil when the model filed the question under none.
        let shelf: Int?
        let seconds: Double
        /// Why there is no shelf ("none", "timeout", an error's first words), for the debug log.
        let note: String
    }

    /// The headings as the model reads them: one line each, the title and what it covers, without the
    /// marks of the app's own spelling ("Zakat", not "Zakāt"): the names a model has met most.
    static func headings(_ shortlist: [Int]) -> [(shelf: Int, title: String, line: String)] {
        let atlas = ThemeAtlas.shared
        var seen = Set<String>()
        return shortlist.compactMap { shelf in
            guard let theme = atlas.shelf(shelf), !theme.title.isEmpty else { return nil }
            let title = theme.title.foldingLatinDiacritics
            guard seen.insert(title).inserted else { return nil }
            return (shelf, title, theme.scope.isEmpty ? "- \(title)" : "- \(title): \(theme.scope)")
        }
    }

    static let noneOfThese = "None of these"
    static let instructions = "You file a reader's question about Islam under the one subject heading that fits it best. "
        + "Call openSubject once with that subject heading. If none fits, call it with \"\(noneOfThese)\"."

    static func prompt(question: String, headings: [(shelf: Int, title: String, line: String)]) -> String {
        "SUBJECT HEADINGS\n" + headings.map(\.line).joined(separator: "\n") + "\n\nQUESTION: " + question
    }

    /// The theme the on-device model files `question` under, or nil when there is no model to ask
    /// (below iOS 26, Apple Intelligence off, the pick switched off) or no theme near the question.
    static func pick(for question: String) async -> Pick? {
        #if canImport(FoundationModels)
        guard !isOff, #available(iOS 26.0, *), OnDeviceAsk.isAvailable else { return nil }
        // The word vectors sit behind a lock and a serial queue that a library being indexed can hold
        // for seconds, and an embedder has been seen to hang for good on a simulator: waited for,
        // but not for ever. The thread is a detached task's, so the turn goes on without it.
        let near = await AskAITimeLimit.value(within: shortlistTimeLimit) {
            await Task.detached(priority: .userInitiated) { shortlist(for: question) }.value
        } ?? []
        let listed = headings(near)
        guard listed.count > 1 else { return nil }
        let started = CFAbsoluteTimeGetCurrent()
        let (title, failure) = await choose(question: question, headings: listed, limit: timeLimit)
        let seconds = CFAbsoluteTimeGetCurrent() - started
        guard let title else { return Pick(shelf: nil, seconds: seconds, note: failure ?? "no call") }
        guard let match = listed.first(where: { $0.title == title }) else { return Pick(shelf: nil, seconds: seconds, note: "none") }
        return Pick(shelf: match.shelf, seconds: seconds, note: "")
        #else
        return nil
        #endif
    }

    // MARK: The sections of a theme

    #if DEBUG
    /// "-askAINoSectionPick": a theme's passages in its own order, to score the same build both ways.
    static let sectionsAreOff = ProcessInfo.processInfo.arguments.contains("-askAINoSectionPick")
    #else
    static let sectionsAreOff = false
    #endif

    /// The places (from 0) a reply names among `count` sections, or nil when it cannot be read as a
    /// choice.
    static func places(in reply: String, count: Int) -> [Int]? {
        var places: [Int] = []
        for run in reply.split(whereSeparator: { !$0.isASCII || !$0.isNumber }) {
            guard let number = Int(run), number >= 1, number <= count, !places.contains(number - 1) else { continue }
            places.append(number - 1)
        }
        return places.isEmpty ? nil : places
    }

    static let sectionInstructions = "A chapter in a book about Islam has numbered sections. A reader asks a question. Choose "
        + "the sections that answer it, best first, at most two. Write only their numbers, separated by commas. If the question "
        + "is about the whole chapter, write ALL."

    static func sectionPrompt(question: String, theme: ThemeAtlas.Shelf) -> String {
        "CHAPTER: \(theme.title.foldingLatinDiacritics)\nSECTIONS\n"
            + theme.facets.enumerated().map { "[\($0.offset + 1)] \($0.element.label.foldingLatinDiacritics)" }.joined(separator: "\n")
            + "\n\nQUESTION: \(question)"
    }

    /// The sections of `shelf` that answer a specific question, best first, or [] when they all do,
    /// when there is no model to ask and when it does not answer in time. A theme's own order takes
    /// one passage from each of its sections in turn, which is right for "What does Islam say about
    /// mosques?" and wrong for "Can women go to the mosque?", whose section has all of the answer.
    /// Measured before it was built (2026-12-23, the answer key's questions no theme was tuned on):
    /// the share of a ruling's key passages among the first eight went from 63% to 76% and from 46%
    /// to 56%, in a third of a second. Matching the question's words to the headings did far less.
    static func sections(of shelf: Int, for question: String) async -> [Int] {
        #if canImport(FoundationModels)
        guard !sectionsAreOff, #available(iOS 26.0, *), OnDeviceAsk.isAvailable,
              let theme = ThemeAtlas.shared.shelf(shelf), theme.kind == .authored, !theme.standsAlone,
              theme.facets.count > 2 else { return [] }
        let session = LanguageModelSession(model: AskAIEngine.onDeviceModel, instructions: sectionInstructions)
        let request = sectionPrompt(question: question, theme: theme)
        let reply = await AskAITimeLimit.value(within: min(timeLimit, sectionTimeLimit)) { () -> String? in
            try? await session.respond(to: request, options: GenerationOptions(temperature: 0, maximumResponseTokens: 20)).content
        } ?? nil
        return Array((reply.flatMap { places(in: $0, count: theme.facets.count) } ?? []).prefix(2))
        #else
        return []
        #endif
    }

    /// The shortlist is given up on after this long. Built ahead of the first question (`prewarm`), it
    /// takes a few hundredths of a second.
    private static let shortlistTimeLimit = 2.0

    /// The theme's own order serves when the sections are not chosen by then.
    private static var sectionTimeLimit: Double {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-askAIThemePickLimit") { return timeLimit }
        #endif
        return 1.5
    }

    #if canImport(FoundationModels)
    /// The first heading the model names, kept across the hang-up.
    private final class Answer: @unchecked Sendable {
        private let lock = NSLock()
        private var value: String?
        func set(_ new: String) {
            lock.lock()
            if value == nil { value = new }
            lock.unlock()
        }
        func get() -> String? {
            lock.lock()
            defer { lock.unlock() }
            return value
        }
    }

    /// Thrown by the tool to end the turn at the first call: the heading is all that was wanted.
    private struct Picked: Error {}

    @available(iOS 26.0, *)
    private struct OpenSubject: Tool {
        let name = "openSubject"
        let description = "Opens the one subject heading in the library that the reader's question belongs under."
        let parameters: GenerationSchema
        let answer: Answer

        func call(arguments: GeneratedContent) async throws -> String {
            answer.set((try? arguments.value(String.self, forProperty: "subject")) ?? "")
            throw Picked()
        }
    }

    /// One pick among `headings` (and "None of these"): the heading's title, or nil and why.
    @available(iOS 26.0, *)
    private static func choose(question: String, headings: [(shelf: Int, title: String, line: String)],
                               limit: Double) async -> (String?, String?) {
        let subject = DynamicGenerationSchema(name: "subject", description: "The subject heading the question belongs under",
                                              anyOf: headings.map(\.title) + [noneOfThese])
        let root = DynamicGenerationSchema(name: "Arguments", properties: [.init(name: "subject", schema: subject)])
        guard let schema = try? GenerationSchema(root: root, dependencies: []) else { return (nil, "schema") }
        let answer = Answer()
        let session = LanguageModelSession(model: AskAIEngine.onDeviceModel,
                                           tools: [OpenSubject(parameters: schema, answer: answer)],
                                           instructions: instructions)
        let request = prompt(question: question, headings: headings)
        let failure = await AskAITimeLimit.value(within: limit) { () -> String? in
            do {
                _ = try await session.respond(to: request, options: GenerationOptions(temperature: 0, maximumResponseTokens: 60))
                return nil
            } catch {
                // The tool's own hang-up arrives here too: the answer is already kept.
                return answer.get() == nil ? String(String(describing: error).prefix(80)) : nil
            }
        }
        if let picked = answer.get() { return (picked, nil) }
        guard let failure else { return (nil, Task.isCancelled ? "cancelled" : "timeout") }
        return (nil, failure ?? "no call")
    }
    #endif
}

/// A wait with an end. Cancelling a call to the on-device model asks it to stop, and it does not
/// always: a turn that then waited for the call to return could sit there for good (two of nine
/// long replays stopped this way, 2026-12-22). So the wait ends at the limit whatever the work does, and what the work
/// brings afterwards is dropped.
enum AskAITimeLimit {
    private final class Gate<Value: Sendable>: @unchecked Sendable {
        private let lock = NSLock()
        private var waiting: CheckedContinuation<Value?, Never>?
        private var result: Value??

        func wait(_ continuation: CheckedContinuation<Value?, Never>) {
            lock.lock()
            guard let result else { waiting = continuation; lock.unlock(); return }
            lock.unlock()
            continuation.resume(returning: result)
        }

        /// The first call decides; later ones do nothing.
        func finish(_ value: Value?) {
            lock.lock()
            guard result == nil else { lock.unlock(); return }
            result = .some(value)
            let continuation = waiting
            waiting = nil
            lock.unlock()
            continuation?.resume(returning: value)
        }
    }

    /// What `work` returns, or nil when `seconds` pass, or the turn is stopped, first.
    static func value<Value: Sendable>(within seconds: Double, _ work: @escaping @Sendable () async -> Value) async -> Value? {
        let gate = Gate<Value>()
        let task = Task { gate.finish(await work()) }
        let timer = Task {
            try? await Task.sleep(nanoseconds: UInt64(max(0, seconds) * 1_000_000_000))
            guard !Task.isCancelled else { return }
            task.cancel()
            gate.finish(nil)
        }
        let value = await withTaskCancellationHandler {
            await withCheckedContinuation { gate.wait($0) }
        } onCancel: {
            task.cancel()
            gate.finish(nil)
        }
        timer.cancel()
        return value
    }
}

#endif
