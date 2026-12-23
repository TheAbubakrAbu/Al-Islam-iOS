import Foundation
import Combine
import NaturalLanguage
import Accelerate
import SwiftUI

#if os(iOS)

/// On-device semantic ("AI") search: meaning-based matching over a corpus of texts, fully local and
/// private - no network, no keys. "Patience in hardship" finds ayahs about sabr whether or not either
/// word appears.
///
/// HOW IT SCORES - measured, not assumed: Apple's *sentence* embedding turned out to rank this corpus
/// almost randomly (the lashing verse outscored the patience verse for "patience in hardship"), so the
/// engine uses **word-embedding MaxSim** instead: every corpus word gets its NLEmbedding word vector,
/// and a query scores each text as the mean over query words of the best-matching text word. On real
/// verses that separates related (0.42-0.70) from unrelated (0.27-0.41) cleanly.
///
/// Corpora are registered by id ("quran-en", "hadith-<slug>"); vectors build once per corpus off the
/// main thread (with published progress), persist to Caches, and load instantly forever after.
@MainActor
final class SemanticSearchEngine: ObservableObject {
    static let shared = SemanticSearchEngine()

    private init() {
        ObjectPublishCounter.attach(self, label: "SemanticSearchEngine")
        #if os(iOS)
        // Up to 3 resident corpora × ~10-25MB of vectors is the app's largest droppable allocation.
        // Under a real memory warning, shed everything but the most recently used corpus - the evicted
        // ones reload from disk in one read on their next search (a latency blip, not a rebuild).
        NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                SemanticSearchEngine.shared.trimForMemoryPressure()
            }
        }
        #endif
    }

    /// Keep only the most recently used corpus (Ask AI's `onDisappear`; Phase 6 step 5).
    func releaseIdleCorpora() {
        trimForMemoryPressure()
    }

    private func trimForMemoryPressure() {
        while lruOrder.count > 1, let oldest = lruOrder.first {
            lruOrder.removeFirst()
            corpora.removeValue(forKey: oldest)
            readyCorpora.remove(oldest)
            SemanticBuildProgress.shared.set(oldest, nil)
        }
    }

    /// Corpus build state, 1.0 == ready. Lives in `SemanticBuildProgress` - its own publisher - so a
    /// build's per-chunk ticks re-render only the status row, never the List observing this engine.
    var buildProgress: [String: Double] { SemanticBuildProgress.shared.progress }
    /// Ids whose vectors are loaded in memory and queryable right now.
    @Published private(set) var readyCorpora: Set<String> = []
    /// A build that failed (embedding unavailable, disk write failure) - the UI stays keyword-only.
    @Published private(set) var failedCorpora: Set<String> = []

    /// Whether this device can embed English words at all (the word embedding ships with the OS; on the
    /// rare configuration without it, AI search hides itself instead of showing a dead section).
    ///
    /// Resolved through `embedQueue`, REUSING the one shared embedder - the old `static let` loaded the
    /// model a second time just to discard it, and its first touch happened on the MAIN thread (from
    /// `aiQueryEligible` / corpus prep during the launch window): a disk-backed model load as a body
    /// side-effect. `prewarmOffMain()` pays it on the serial lane at startup; after that this is a
    /// lock-free Bool read (the unsynchronized fast path is a set-once word-sized value - the same
    /// `nonisolated(unsafe)` discipline as `embedder`, whose safety invariant is the queue).
    nonisolated(unsafe) private static var supportedResolved: Bool?
    nonisolated static var isSupported: Bool {
        if let resolved = supportedResolved { return resolved }
        return embedQueue.sync {
            if let resolved = supportedResolved { return resolved }
            if embedder == nil { embedder = NLEmbedding.wordEmbedding(for: .english) }
            let supported = embedder != nil
            supportedResolved = supported
            return supported
        }
    }

    /// `isSupported` when the probe has already run, nil when reading it would load the model here.
    nonisolated static var isSupportedIfResolved: Bool? { supportedResolved }

    /// The English word embedding's revision on this device: the stamp a shipped pack must match
    /// (`SemanticCorpus.loadBundled`). Apple revises the model between OS releases, and a pack's
    /// vectors are only comparable with query vectors from the same revision.
    nonisolated static var embeddingRevision: Int {
        NLEmbedding.currentRevision(for: .english)
    }

    /// Forces the `isSupported` model load onto the serial lane from a background context. Called from
    /// the Quran data load, so the first body that reads `isSupported` gets a cached Bool, not a model load.
    nonisolated static func prewarmOffMain() {
        _ = isSupported
    }

    private var corpora: [String: SemanticCorpus] = [:]
    private var buildsInFlight: Set<String> = []
    /// Bundled packs that failed validation this launch (another embedding revision, other source
    /// texts, unreadable): tried once, then the on-device build owns the id, and its Caches file
    /// serves every later launch.
    private var rejectedBundledPacks: Set<String> = []
    /// Disk loads in progress, by corpus id: `prepare` reads a persisted corpus in a detached task
    /// (a 22 MB file parsed on the main actor was a 100-300 ms stall on every search-field focus).
    private var loadsInFlight: [String: Task<SemanticCorpus?, Never>] = [:]
    /// Most-recently-used corpus ids, newest last - memory cap: a corpus's vocab matrix is ~10-25MB of
    /// Float32s, so only the few the user is actively searching stay resident.
    private var lruOrder: [String] = []
    private static let maxResidentCorpora = 3

    /// One shared word embedder, confined to `embedQueue` (NLEmbedding's thread-safety is undocumented,
    /// so every touch - corpus build and query alike - goes through the same serial lane).
    nonisolated(unsafe) private static var embedder: NLEmbedding?
    nonisolated private static let embedQueue = DispatchQueue(label: "semantic.embed", qos: .userInitiated)

    // MARK: Tokenization (ONE rule for corpus build and queries, or scores are meaningless)

    /// Filler words that would let "the/and/of" dominate the max-similarity scores.
    nonisolated private static let stopwords: Set<String> = [
        "the", "and", "for", "you", "your", "yours", "them", "they", "their", "with", "that", "this",
        "these", "those", "have", "has", "had", "not", "are", "was", "were", "will", "shall", "who",
        "whom", "whose", "then", "than", "him", "her", "his", "hers", "its", "one", "all", "any",
        "but", "from", "into", "unto", "upon", "over", "under", "about", "there", "here", "when",
        "what", "which", "while", "been", "being", "does", "did", "doing", "can", "could", "would",
        "should", "may", "might", "must", "let", "each", "every", "some", "such", "own", "same",
        "say", "said", "says", "indeed", "verily", "surely"
    ]

    /// Lowercased alphanumeric words, 3+ letters, minus stopwords, deduped in order. Marks come off first, in
    /// the text and in the query alike: Apple's embedding knows "ramadan", never "ramaḍān".
    nonisolated static func tokens(of text: String) -> [String] {
        var seen = Set<String>()
        return text.foldingLatinDiacritics.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count > 2 && !stopwords.contains($0) && seen.insert($0).inserted }
    }

    nonisolated private static func normalized(_ vector: [Double]) -> [Float] {
        var floats = vector.map { Float($0) }
        var norm: Float = 0
        vDSP_svesq(floats, 1, &norm, vDSP_Length(floats.count))
        norm = sqrt(norm)
        if norm > 0 {
            var divisor = norm
            vDSP_vsdiv(floats, 1, &divisor, &floats, 1, vDSP_Length(floats.count))
        }
        return floats
    }

    /// Normalized word vector via the serial lane. `nil` for out-of-vocabulary words.
    nonisolated private static func wordVector(_ word: String) -> [Float]? {
        embedQueue.sync {
            if embedder == nil { embedder = NLEmbedding.wordEmbedding(for: .english) }
            guard let embedder, let vector = embedder.vector(for: word) else { return nil }
            return normalized(vector)
        }
    }

    /// A whole CHUNK of words in one queue hop - the per-word `sync` overhead was most of the build
    /// time for a large vocabulary (tens of thousands of hops collapsed into a few dozen).
    nonisolated private static func wordVectors(for words: ArraySlice<String>) -> [[Float]?] {
        embedQueue.sync {
            if embedder == nil { embedder = NLEmbedding.wordEmbedding(for: .english) }
            guard let embedder else { return Array(repeating: nil, count: words.count) }
            return words.map { word in
                embedder.vector(for: word).map { normalized($0) }
            }
        }
    }

    /// Normalized word vectors for a few words, nil for a word the embedding does not know (or
    /// when the device has no English word embedding): for a caller outside the corpus search
    /// (Ask AI's theme pick), through the same serial lane.
    nonisolated static func vectors(forWords words: [String]) -> [[Float]?] { wordVectors(for: words[...]) }

    func isReady(_ corpusID: String) -> Bool { readyCorpora.contains(corpusID) }
    /// True while the corpus is being built OR loaded from disk - either way a `prepare` would be a
    /// duplicate, and the UI shows the preparing row.
    func isBuilding(_ corpusID: String) -> Bool {
        buildsInFlight.contains(corpusID) || loadsInFlight[corpusID] != nil
    }
    func progress(_ corpusID: String) -> Double { buildProgress[corpusID] ?? 0 }

    /// Waits for an in-flight DISK LOAD of this corpus to land (or fail over to a build). Callers
    /// that used to read the corpus in the same turn as `prepare` await this instead.
    func awaitDiskLoad(_ corpusID: String) async {
        while let load = loadsInFlight[corpusID] {
            _ = await load.value
            // The load's own continuation stores the corpus on the main actor; let it run first.
            await Task.yield()
        }
    }

    /// The loaded corpus, for callers that need its per-item keys (the all-books hadith corpus maps
    /// positional results back to "slug|idInBook" through them).
    func corpus(_ corpusID: String) -> SemanticCorpus? {
        corpora[corpusID]
    }

    #if DEBUG
    /// For the pack export: these corpora will be BUILT from their texts, never loaded from a Caches
    /// build or from the shipped pack. False when one is already loaded (the export then refuses).
    ///
    /// A Caches build is keyed by the corpus version, and the all-books hadith version names the books,
    /// not their text. The export of 2026-11-23 loaded a Caches build made before an OCR pass over
    /// Muslim and at-Tirmidhi and shipped its vectors under the new packs' fingerprint: 11 hadiths
    /// carried the old words, and nothing could tell.
    func buildFromTextsOnly(_ ids: [String]) -> Bool {
        guard ids.allSatisfy({ corpora[$0] == nil && !isBuilding($0) }) else { return false }
        SemanticCorpus.removeCachedBuilds()
        rejectedBundledPacks.formUnion(ids)
        return true
    }
    #endif

    /// Load-or-build the corpus. Safe to call repeatedly - it no-ops when ready or already building.
    /// `texts` is resolved ON MAIN by the caller and copied into the build task. `keys`, when given,
    /// are persisted positional identifiers (one per text) that survive across launches - how a
    /// cross-book corpus knows which book+hadith each row is without re-decoding every book.
    /// `fingerprint` names the source texts without reading them (evaluated off the main actor): with
    /// it, a pack shipped in the bundle (`<id>.svec`) answers before any build, provided its recorded
    /// fingerprint and NLEmbedding revision match this app on this OS (`SemanticCorpus.loadBundled`).
    func prepare(corpusID: String, version: String, fingerprint: (@Sendable () -> String)? = nil,
                 texts: @escaping @autoclosure () -> [String], keys: [String]? = nil) {
        guard Self.isSupported else { return }
        guard corpora[corpusID] == nil, !buildsInFlight.contains(corpusID), loadsInFlight[corpusID] == nil else { return }
        failedCorpora.remove(corpusID)

        // Disk first: a corpus built in ANY earlier session loads in one read - OFF the main actor
        // (Performance Guide, Phase 7 step 2). `isBuilding` is true meanwhile, so a second caller
        // neither duplicates the load nor gathers texts it will not need.
        if SemanticCorpus.exists(id: corpusID, version: version) {
            let load = Task.detached(priority: .userInitiated) {
                SemanticCorpus.load(id: corpusID, version: version)
            }
            loadsInFlight[corpusID] = load
            Task { @MainActor [weak self] in
                let loaded = await load.value
                guard let self else { return }
                self.loadsInFlight[corpusID] = nil
                if let loaded {
                    self.store(loaded, id: corpusID)
                } else {
                    // Unreadable or stale file: build from the texts as if it never existed.
                    self.startBuild(corpusID: corpusID, version: version, texts: texts(), keys: keys)
                }
            }
            return
        }

        // No build of this version in Caches. A pack shipped in the bundle is next, when the caller
        // can name what it was built from: loaded off the main actor like the Caches file, used only
        // when its embedding revision and source fingerprint match this app on this OS, and
        // otherwise rejected once per launch in favour of the on-device build below.
        if let fingerprint, !rejectedBundledPacks.contains(corpusID),
           let bundled = SemanticCorpus.bundledURL(id: corpusID) {
            let load = Task.detached(priority: .userInitiated) {
                SemanticCorpus.loadBundled(url: bundled, id: corpusID, version: version,
                                           expectedFingerprint: fingerprint())
            }
            loadsInFlight[corpusID] = load
            Task { @MainActor [weak self] in
                let loaded = await load.value
                guard let self else { return }
                self.loadsInFlight[corpusID] = nil
                if let loaded {
                    #if DEBUG
                    NSLog("SEMANTIC PACK %@ loaded from the bundle (%ld words, %ld items)",
                          corpusID, loaded.vocabWords.count, loaded.itemCount)
                    #endif
                    self.store(loaded, id: corpusID)
                } else {
                    #if DEBUG
                    NSLog("SEMANTIC PACK %@ rejected (embedding revision or source fingerprint differ, or unreadable): building on device", corpusID)
                    #endif
                    self.rejectedBundledPacks.insert(corpusID)
                    self.startBuild(corpusID: corpusID, version: version, texts: texts(), keys: keys)
                }
            }
            return
        }
        startBuild(corpusID: corpusID, version: version, texts: texts(), keys: keys)
    }

    private func startBuild(corpusID: String, version: String, texts list: [String], keys: [String]?) {
        guard corpora[corpusID] == nil, !buildsInFlight.contains(corpusID) else { return }
        let itemKeys = keys
        guard !list.isEmpty, itemKeys == nil || itemKeys?.count == list.count else { return }
        buildsInFlight.insert(corpusID)
        SemanticBuildProgress.shared.set(corpusID, 0)

        // A build reports progress after its first 512 words, seconds in at most, even for the
        // all-books hadith corpus. One that has reported nothing after this long is stuck below the
        // word embedding (a simulator without the language asset sat on "Preparing AI search... 0%"
        // for ever, 2026-09-27): the row falls back to the keyword-only note while the build is left
        // to finish if it ever does, at which point `store` puts the corpus back in service.
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.buildStallTimeout) { [weak self] in
            guard let self, self.buildsInFlight.contains(corpusID), self.corpora[corpusID] == nil,
                  SemanticBuildProgress.shared.progress[corpusID] == 0 else { return }
            self.failedCorpora.insert(corpusID)
            SemanticBuildProgress.shared.set(corpusID, nil)
        }

        // userInitiated: the user is literally watching the progress row. Every build is behind a
        // typed query or a search-field focus (nothing builds speculatively any more); on the reduced
        // tier it still runs, at utility, so a 51k-hadith embedding never competes with the taps
        // that asked for it (Performance Guide, Phase 6 step 6).
        let priority: TaskPriority = AppPerformance.shouldAvoidBroadPrewarm ? .utility : .userInitiated
        Task.detached(priority: priority) {
            // Pass 1: tokenize every text and collect the vocabulary.
            var itemTokens: [[String]] = []
            itemTokens.reserveCapacity(list.count)
            var vocabIndex: [String: Int32] = [:]
            var vocabWords: [String] = []
            for text in list {
                let toks = Self.tokens(of: text)
                itemTokens.append(toks)
                for tok in toks where vocabIndex[tok] == nil {
                    vocabIndex[tok] = Int32(vocabWords.count)
                    vocabWords.append(tok)
                }
            }

            // Pass 2: embed the vocabulary (the expensive part - thousands of words, not thousands of
            // sentences), CHUNKED so the serial-queue overhead is paid dozens of times, not per word.
            var vectors: [Float] = []
            var dim = 0
            var kept: [String: Int32] = [:]      // word -> index into the KEPT matrix (OOV dropped)
            var keptWords: [String] = []
            let chunkSize = 512
            var position = 0
            while position < vocabWords.count {
                let end = min(position + chunkSize, vocabWords.count)
                let chunk = Self.wordVectors(for: vocabWords[position..<end])
                for (offset, maybeVector) in chunk.enumerated() {
                    guard let vector = maybeVector else { continue }
                    if dim == 0 {
                        dim = vector.count
                        vectors.reserveCapacity(dim * vocabWords.count)
                    }
                    kept[vocabWords[position + offset]] = Int32(keptWords.count)
                    keptWords.append(vocabWords[position + offset])
                    vectors.append(contentsOf: vector)
                }
                position = end
                let fraction = Double(position) / Double(max(vocabWords.count, 1))
                await MainActor.run { SemanticBuildProgress.shared.set(corpusID, fraction) }
            }

            guard dim > 0, !keptWords.isEmpty else {
                await MainActor.run {
                    let engine = SemanticSearchEngine.shared
                    engine.buildsInFlight.remove(corpusID)
                    SemanticBuildProgress.shared.set(corpusID, nil)
                    engine.failedCorpora.insert(corpusID)
                }
                return
            }

            // Pass 3: each item as its kept-word indices (positional - item i is texts[i]).
            var itemWordIndices: [[Int32]] = []
            itemWordIndices.reserveCapacity(itemTokens.count)
            for toks in itemTokens {
                itemWordIndices.append(toks.compactMap { kept[$0] })
            }

            let corpus = SemanticCorpus(
                id: corpusID, version: version, dimension: dim,
                vocabWords: keptWords, vocabVectors: vectors, itemWordIndices: itemWordIndices,
                itemKeys: itemKeys
            )
            corpus.persist()

            await MainActor.run {
                let engine = SemanticSearchEngine.shared
                engine.buildsInFlight.remove(corpusID)
                engine.store(corpus, id: corpusID)
            }
        }
    }

    /// How long a build may go without its first progress tick before the UI gives up on it.
    private static let buildStallTimeout: TimeInterval = 30

    private func store(_ corpus: SemanticCorpus, id: String) {
        corpora[id] = corpus
        failedCorpora.remove(id)
        SemanticBuildProgress.shared.set(id, 1)
        readyCorpora.insert(id)
        lruOrder.removeAll { $0 == id }
        lruOrder.append(id)
        while lruOrder.count > Self.maxResidentCorpora, let oldest = lruOrder.first {
            lruOrder.removeFirst()
            corpora.removeValue(forKey: oldest)
            readyCorpora.remove(oldest)
            SemanticBuildProgress.shared.set(oldest, nil)
        }
    }

    /// Top matches: (positional index into the corpus texts, score). MaxSim with a DATA-CALIBRATED
    /// relative floor - `max(0.38, best × 0.85)` - measured so related verses pass and near-miss
    /// unrelated ones don't. The scan runs detached on the corpus's immutable tables.
    func search(corpusID: String, query: String, limit: Int = 20) async -> [(index: Int, score: Float)] {
        guard let corpus = corpora[corpusID] else { return [] }
        lruOrder.removeAll { $0 == corpusID }
        lruOrder.append(corpusID)

        let queryTokens = Self.tokens(of: query)
        guard !queryTokens.isEmpty else { return [] }

        // Bridge cancellation into the DETACHED scan (same fix as the keyword scans in QuranView):
        // detached tasks don't inherit it, so `topMatches`' Task.isCancelled poll never fired and an
        // abandoned query's scan always ran to completion - proportionally worst for the
        // tens-of-thousands-item all-books hadith corpus.
        let scan = Task.detached(priority: .userInitiated) {
            let queryVectors = queryTokens.compactMap { Self.wordVector($0) }
            guard !queryVectors.isEmpty else { return [(index: Int, score: Float)]() }
            return corpus.topMatches(queryVectors: queryVectors, limit: limit)
        }
        return await withTaskCancellationHandler {
            await scan.value
        } onCancel: {
            scan.cancel()
        }
    }
}

/// The build-progress publisher, split out of the engine: the engine's `objectWillChange` is
/// observed by whole search screens (their `readyCorpora` onChange needs it), and a 51k-hadith
/// build used to publish 60-120 times through it - each a full List rebuild. Only
/// `AISearchStatusRow` observes this object, and it publishes at most every 100 ms.
@MainActor
final class SemanticBuildProgress: ObservableObject {
    static let shared = SemanticBuildProgress()

    @Published private(set) var progress: [String: Double] = [:]
    private var lastPublish: [String: CFAbsoluteTime] = [:]

    /// nil clears the entry; 1.0 (ready) and nil always publish, intermediate ticks are throttled.
    func set(_ corpusID: String, _ value: Double?) {
        guard let value else {
            lastPublish[corpusID] = nil
            if progress[corpusID] != nil { progress[corpusID] = nil }
            return
        }
        let now = CFAbsoluteTimeGetCurrent()
        if value < 1, let last = lastPublish[corpusID], now - last < 0.1 { return }
        lastPublish[corpusID] = now
        progress[corpusID] = value
    }
}

/// One corpus's immutable MaxSim tables - safe to hand to any thread.
/// `vocabVectors` is the row-major (vocab × dim) matrix of normalized word vectors; each item is the
/// list of its words' rows. Scoring: mean over query words of the best per-word similarity in the item.
///
/// The per-item word rows are stored FLAT (`itemWords` + `itemOffsets`, CSR-style) rather than as
/// `[[Int32]]`: the all-books hadith corpus has 50,884 items, and one heap array each was 50,884
/// allocations on every load plus a `subdata` copy apiece (performance plan, Phase 7 step 2).
final class SemanticCorpus: @unchecked Sendable {
    let id: String
    let version: String
    let dimension: Int
    let vocabWords: [String]
    let vocabVectors: [Float]
    /// Item i's word rows are `itemWords[itemOffsets[i]..<itemOffsets[i + 1]]`.
    let itemWords: [Int32]
    let itemOffsets: [Int32]
    /// Optional positional identifiers ("slug|idInBook"), persisted - lets the all-books corpus map a
    /// result row back to its book without re-decoding anything.
    let itemKeys: [String]?

    var itemCount: Int { max(itemOffsets.count - 1, 0) }

    convenience init(id: String, version: String, dimension: Int,
         vocabWords: [String], vocabVectors: [Float], itemWordIndices: [[Int32]],
         itemKeys: [String]? = nil) {
        var words: [Int32] = []
        var offsets: [Int32] = [0]
        words.reserveCapacity(itemWordIndices.reduce(0) { $0 + $1.count })
        offsets.reserveCapacity(itemWordIndices.count + 1)
        for indices in itemWordIndices {
            words.append(contentsOf: indices)
            offsets.append(Int32(words.count))
        }
        self.init(id: id, version: version, dimension: dimension, vocabWords: vocabWords,
                  vocabVectors: vocabVectors, itemWords: words, itemOffsets: offsets, itemKeys: itemKeys)
    }

    init(id: String, version: String, dimension: Int,
         vocabWords: [String], vocabVectors: [Float], itemWords: [Int32], itemOffsets: [Int32],
         itemKeys: [String]? = nil) {
        self.id = id
        self.version = version
        self.dimension = dimension
        self.vocabWords = vocabWords
        self.vocabVectors = vocabVectors
        self.itemWords = itemWords
        self.itemOffsets = itemOffsets
        self.itemKeys = itemKeys
    }

    func topMatches(queryVectors: [[Float]], limit: Int) -> [(index: Int, score: Float)] {
        let vocabCount = vocabWords.count
        let itemCount = self.itemCount
        guard vocabCount > 0, itemCount > 0 else { return [] }

        // One sgemv per query word: its similarity against the WHOLE vocabulary at once.
        var similarityTables: [[Float]] = []
        similarityTables.reserveCapacity(queryVectors.count)
        for queryVector in queryVectors where queryVector.count == dimension {
            var table = [Float](repeating: 0, count: vocabCount)
            vocabVectors.withUnsafeBufferPointer { matrix in
                queryVector.withUnsafeBufferPointer { q in
                    table.withUnsafeMutableBufferPointer { out in
                        cblas_sgemv(CblasRowMajor, CblasNoTrans, Int32(vocabCount), Int32(dimension),
                                    1, matrix.baseAddress, Int32(dimension),
                                    q.baseAddress, 1, 0, out.baseAddress, 1)
                    }
                }
            }
            similarityTables.append(table)
        }
        guard !similarityTables.isEmpty else { return [] }

        // MaxSim per item: mean over query words of the best table value among the item's words.
        var scored: [(index: Int, score: Float)] = []
        scored.reserveCapacity(min(limit * 4, itemCount))
        var best: Float = 0
        var cancelled = false
        let tableCount = Float(similarityTables.count)
        itemWords.withUnsafeBufferPointer { words in
            itemOffsets.withUnsafeBufferPointer { offsets in
                for index in 0..<itemCount {
                    // Abandoned query (the debounce task was cancelled after this scan started): stop
                    // burning CPU. Cheap flag check, meaningful for the 51k-item all-books corpus.
                    if index & 0x3FF == 0, Task.isCancelled { cancelled = true; return }
                    let start = Int(offsets[index]), end = Int(offsets[index + 1])
                    guard end > start else { continue }
                    var total: Float = 0
                    for table in similarityTables {
                        var maxSim: Float = -1
                        for position in start..<end {
                            let sim = table[Int(words[position])]
                            if sim > maxSim { maxSim = sim }
                        }
                        total += maxSim
                    }
                    let score = total / tableCount
                    if score > best { best = score }
                    if score >= 0.30 {   // coarse pre-filter; the calibrated floor below does the real gating
                        scored.append((index, score))
                    }
                }
            }
        }
        if cancelled { return [] }

        // The calibrated floor: absolute 0.38 (below it nothing is a real match), tightened toward the
        // best hit so a strong result set sheds its weak tail.
        let floor = max(0.38, best * 0.85)
        return scored
            .filter { $0.score >= floor }
            .sorted { $0.score > $1.score }
            .prefix(limit)
            .map { $0 }
    }

    // MARK: Disk persistence (Caches - rebuildable data)
    // [magic][dim][vocabCount][itemCount][vocab blob len][vocab words \n][keys blob len (0 = none)]
    // [keys \n][vectors][per-item counts][indices]

    private static let magic: UInt32 = 0x53454D33   // "SEM3" - older cache formats are ignored

    private static func fileURL(id: String, version: String) -> URL? {
        guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return nil }
        let dir = caches.appendingPathComponent("SemanticVectors", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let safe = "\(id)-\(version)".replacingOccurrences(of: "/", with: "_")
        return dir.appendingPathComponent("\(safe).vec3")
    }

    #if DEBUG
    /// Every Caches build, removed (`SemanticSearchEngine.buildFromTextsOnly`).
    static func removeCachedBuilds() {
        guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return }
        let directory = caches.appendingPathComponent("SemanticVectors", isDirectory: true)
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.pathExtension == "vec3" {
            try? FileManager.default.removeItem(at: file)
        }
    }
    #endif

    func persist() {
        guard let url = Self.fileURL(id: id, version: version) else { return }
        var data = Data()
        func appendU32(_ value: UInt32) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        let wordsBlob = Data(vocabWords.joined(separator: "\n").utf8)
        let keysBlob = itemKeys.map { Data($0.joined(separator: "\n").utf8) }
        appendU32(Self.magic)
        appendU32(UInt32(dimension))
        appendU32(UInt32(vocabWords.count))
        appendU32(UInt32(itemCount))
        appendU32(UInt32(wordsBlob.count))
        data.append(wordsBlob)
        appendU32(UInt32(keysBlob?.count ?? 0))
        if let keysBlob { data.append(keysBlob) }
        vocabVectors.withUnsafeBufferPointer { data.append(Data(buffer: $0)) }
        itemWords.withUnsafeBufferPointer { words in
            for index in 0..<itemCount {
                let start = Int(itemOffsets[index]), end = Int(itemOffsets[index + 1])
                appendU32(UInt32(end - start))
                if end > start {
                    data.append(Data(buffer: UnsafeBufferPointer(rebasing: words[start..<end])))
                }
            }
        }
        try? data.write(to: url, options: .atomic)
        // Older versions of the SAME corpus are dead weight from here on: the Quran corpus folds the
        // bundled source's stamp into its version, so every app update (and every dev rebuild) left
        // one more 8 MB file behind - six of them on the dev simulator. One id, one file.
        let prefix = "\(id)-"
        let keep = url.lastPathComponent
        if let files = try? FileManager.default.contentsOfDirectory(at: url.deletingLastPathComponent(),
                                                                    includingPropertiesForKeys: nil) {
            for file in files where file.pathExtension == "vec3" {
                let name = file.lastPathComponent
                guard name != keep, name.hasPrefix(prefix) else { continue }
                // "quran-en-…" must not match "quran-en-extra-…": the version follows the id directly,
                // and no other corpus id starts with this id plus a dash today; kept exact by prefix.
                try? FileManager.default.removeItem(at: file)
            }
        }
    }

    /// Whether a persisted build exists for this id + version - the cheap check `prepare` makes on
    /// the main actor before starting the (detached) load.
    static func exists(id: String, version: String) -> Bool {
        guard let url = fileURL(id: id, version: version) else { return false }
        return FileManager.default.fileExists(atPath: url.path)
    }

    /// Parse a persisted corpus. Runs OFF the main actor (see `SemanticSearchEngine.prepare`): the
    /// file is mapped, every table is copied out with one `memcpy` per table - no `subdata` per
    /// item - and the item rows land in the flat CSR arrays directly.
    static func load(id: String, version: String) -> SemanticCorpus? {
        guard let url = fileURL(id: id, version: version),
              let data = try? Data(contentsOf: url, options: [.mappedIfSafe]), data.count > 24 else { return nil }

        return data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> SemanticCorpus? in
            guard let base = raw.baseAddress else { return nil }
            let total = raw.count
            var offset = 0
            func readU32() -> UInt32? {
                guard offset + 4 <= total else { return nil }
                let value = UInt32(littleEndian: base.loadUnaligned(fromByteOffset: offset, as: UInt32.self))
                offset += 4
                return value
            }
            func readBlob(_ length: Int) -> String? {
                guard length >= 0, offset + length <= total else { return nil }
                defer { offset += length }
                let bytes = UnsafeRawBufferPointer(rebasing: raw[offset..<(offset + length)])
                return String(decoding: bytes, as: UTF8.self)
            }

            guard readU32() == magic,
                  let dim32 = readU32(), let vocabCount32 = readU32(),
                  let itemCount32 = readU32(), let blobLen32 = readU32() else { return nil }
            let dim = Int(dim32), vocabCount = Int(vocabCount32)
            let itemCount = Int(itemCount32)

            // Counts bounded by the file's own size before any multiply or reserve: a corrupted cache
            // could otherwise overflow `vocabCount * dim` or reserve gigabytes.
            guard dim > 0, vocabCount > 0, vocabCount <= total / 4 / dim, itemCount <= total / 4,
                  let wordsString = readBlob(Int(blobLen32)) else { return nil }
            let words = wordsString.components(separatedBy: "\n")
            guard words.count == vocabCount else { return nil }

            guard let keysLen32 = readU32() else { return nil }
            var keys: [String]?
            if keysLen32 > 0 {
                guard let keysString = readBlob(Int(keysLen32)) else { return nil }
                let parsed = keysString.components(separatedBy: "\n")
                guard parsed.count == itemCount else { return nil }
                keys = parsed
            }

            let vectorCount = vocabCount * dim
            let vectorBytes = vectorCount * 4
            guard offset + vectorBytes <= total else { return nil }
            let vectorStart = offset
            let vectors = [Float](unsafeUninitializedCapacity: vectorCount) { buffer, initialized in
                memcpy(buffer.baseAddress!, base + vectorStart, vectorBytes)
                initialized = vectorCount
            }
            offset += vectorBytes

            // Every remaining byte past the per-item counts is a word row: an upper bound that lets
            // the flat array reserve once.
            var itemWords: [Int32] = []
            itemWords.reserveCapacity(max(0, (total - offset) / 4 - itemCount))
            var itemOffsets: [Int32] = [0]
            itemOffsets.reserveCapacity(itemCount + 1)
            for _ in 0..<itemCount {
                guard let count32 = readU32() else { return nil }
                let count = Int(count32)
                let bytes = count * 4
                guard offset + bytes <= total else { return nil }
                let start = offset
                let previous = itemWords.count
                itemWords.append(contentsOf: [Int32](unsafeUninitializedCapacity: count) { buffer, initialized in
                    if count > 0 { memcpy(buffer.baseAddress!, base + start, bytes) }
                    initialized = count
                })
                for position in previous..<itemWords.count where Int(itemWords[position]) >= vocabCount {
                    return nil
                }
                offset += bytes
                itemOffsets.append(Int32(itemWords.count))
            }

            return SemanticCorpus(id: id, version: version, dimension: dim,
                                  vocabWords: words, vocabVectors: vectors,
                                  itemWords: itemWords, itemOffsets: itemOffsets, itemKeys: keys)
        }
    }
}

// MARK: - Bundled packs (Resources/Data/Semantic/<id>.svec, shipped read-only)

extension SemanticCorpus {
    // A corpus's first build on a device took minutes (the all-books hadith corpus embeds 14,700
    // words and first opens all 17 books), so the two corpora ship prebuilt, at a quarter of the Caches
    // format's vector size: one signed byte per component and one Float32 scale per word, and
    // 16-bit word rows while the vocabulary fits (both do; the writer widens past 65,535 words).
    //
    // A word's bytes are its vector divided by (largest component / 127) and rounded; its scale is
    // (the vector's length / the bytes' length), so bytes x scale has exactly the length the vector had
    // and only the direction is rounded. Measured on both corpora: every word keeps a cosine of 0.9999
    // or more with its Float32 vector (mean 0.99997), against floors of 0.38 and 0.85 x best. Until
    // 2026-11-23 the vectors were Float16 ("SEM4", twice the bytes, and Float16 barely compresses).
    //
    // GUARDED, never trusted: the header records the NLEmbedding revision the vectors came from and
    // a fingerprint of the source texts; `loadBundled` refuses the pack when either differs from the
    // running app, and the engine then builds on device exactly as before. Apple can change the
    // embedding between OS releases (which is what `NLEmbedding.currentRevision(for:)` reports), and
    // a pack built against last month's translations must not answer for this month's.
    //
    // [magic "SEM5"][dim][embedding revision][fingerprint len][fingerprint][vocabCount][itemCount]
    // [vocab blob len][vocab words \n][keys blob len (0 = none)][keys \n][index width 2|4]
    // [scales: vocab x Float32][vectors: vocab x dim Int8][per item: u32 count, count x index]
    //
    // Export: "-exportSemanticPacks" (DEBUG, `SemanticPackExport`) writes both packs to the app
    // container's Documents/semantic-packs; copy them into Resources/Data/Semantic and run
    // `Scripts/compress_shipped.py --all` (they ship as .svec.lzfse). "-auditSemanticPacks" says whether
    // the shipped packs still match the bundled sources.

    private static let bundledMagic: UInt32 = 0x53454D35   // "SEM5": a SEM4 pack is refused and rebuilt on device

    struct BundledHeader {
        let dimension: Int
        let embeddingRevision: Int
        let fingerprint: String
        let vocabCount: Int
        let itemCount: Int
    }

    /// The shipped pack for a corpus id, wherever Xcode put it in the bundle. Ships as `<id>.svec.lzfse`
    /// since 2026-11-23: LZFSE and not xz, because the pack is unpacked on the first AI search of every
    /// launch and LZFSE does that about ten times faster for a few percent more bytes.
    static func bundledURL(id: String) -> URL? {
        ShippedFile.url(id, "svec", subdirectories: [nil, "Semantic", "Data/Semantic"])
    }

    private struct PackReader {
        let raw: UnsafeRawBufferPointer
        var offset = 0

        init(_ raw: UnsafeRawBufferPointer) { self.raw = raw }

        var remaining: Int { raw.count - offset }

        mutating func u32() -> UInt32? {
            guard let base = raw.baseAddress, offset + 4 <= raw.count else { return nil }
            let value = UInt32(littleEndian: base.loadUnaligned(fromByteOffset: offset, as: UInt32.self))
            offset += 4
            return value
        }

        mutating func string(_ length: Int) -> String? {
            guard let bytes = bytes(length) else { return nil }
            return String(decoding: bytes, as: UTF8.self)
        }

        /// The next `count` bytes, unparsed; nil when the file is short.
        mutating func bytes(_ count: Int) -> UnsafeRawBufferPointer? {
            guard count >= 0, offset + count <= raw.count else { return nil }
            defer { offset += count }
            return UnsafeRawBufferPointer(rebasing: raw[offset..<(offset + count)])
        }
    }

    private static func readBundledHeader(_ reader: inout PackReader) -> BundledHeader? {
        guard reader.u32() == bundledMagic,
              let dim = reader.u32(), let revision = reader.u32(),
              let fingerprintLength = reader.u32(), let fingerprint = reader.string(Int(fingerprintLength)),
              let vocabCount = reader.u32(), let itemCount = reader.u32(),
              dim > 0, vocabCount > 0 else { return nil }
        return BundledHeader(dimension: Int(dim), embeddingRevision: Int(revision), fingerprint: fingerprint,
                             vocabCount: Int(vocabCount), itemCount: Int(itemCount))
    }

    /// The identity fields alone, for the audit (the file is unpacked whole to read them; DEBUG only).
    static func bundledHeader(at url: URL) -> BundledHeader? {
        guard let data = ShippedFile.data(at: url) else { return nil }
        return data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> BundledHeader? in
            var reader = PackReader(raw)
            return readBundledHeader(&reader)
        }
    }

    /// Parse a shipped pack, or nil when it is unreadable, built by another embedding revision, or
    /// built from other texts than `expectedFingerprint` names. Runs off the main actor: the file is
    /// unpacked, the bytes widen to Float32 in one vDSP pass and each word's row takes its scale, and
    /// the word rows land in the flat CSR arrays directly.
    static func loadBundled(url: URL, id: String, version: String, expectedFingerprint: String) -> SemanticCorpus? {
        guard let data = ShippedFile.data(at: url) else { return nil }
        let revision = SemanticSearchEngine.embeddingRevision
        return data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> SemanticCorpus? in
            var reader = PackReader(raw)
            guard let header = readBundledHeader(&reader),
                  header.embeddingRevision == revision,
                  header.fingerprint == expectedFingerprint else { return nil }
            let dim = header.dimension, vocabCount = header.vocabCount, itemCount = header.itemCount

            guard let wordsLength = reader.u32(), let wordsString = reader.string(Int(wordsLength)) else { return nil }
            let words = wordsString.components(separatedBy: "\n")
            guard words.count == vocabCount else { return nil }

            guard let keysLength = reader.u32() else { return nil }
            var keys: [String]?
            if keysLength > 0 {
                guard let keysString = reader.string(Int(keysLength)) else { return nil }
                let parsed = keysString.components(separatedBy: "\n")
                guard parsed.count == itemCount else { return nil }
                keys = parsed
            }
            guard let width32 = reader.u32(), width32 == 2 || width32 == 4 else { return nil }
            let indexWidth = Int(width32)

            let vectorCount = vocabCount * dim
            guard let scales = reader.bytes(vocabCount * 4),
                  let quantized = reader.bytes(vectorCount), let quantizedBase = quantized.baseAddress else { return nil }
            var vectors = [Float](repeating: 0, count: vectorCount)
            vectors.withUnsafeMutableBufferPointer { out in
                guard let outBase = out.baseAddress else { return }
                vDSP_vflt8(quantizedBase.assumingMemoryBound(to: Int8.self), 1, outBase, 1, vDSP_Length(vectorCount))
                for word in 0..<vocabCount {
                    var scale = Float(bitPattern: UInt32(littleEndian: scales.loadUnaligned(fromByteOffset: word * 4, as: UInt32.self)))
                    let row = outBase + word * dim
                    vDSP_vsmul(row, 1, &scale, row, 1, vDSP_Length(dim))
                }
            }

            var itemWords: [Int32] = []
            itemWords.reserveCapacity(max(0, reader.remaining / indexWidth))
            var itemOffsets: [Int32] = [0]
            itemOffsets.reserveCapacity(itemCount + 1)
            for _ in 0..<itemCount {
                guard let count32 = reader.u32(), let rows = reader.bytes(Int(count32) * indexWidth) else { return nil }
                let count = Int(count32)
                if indexWidth == 2 {
                    for position in 0..<count {
                        let index = Int32(UInt16(littleEndian: rows.loadUnaligned(fromByteOffset: position * 2, as: UInt16.self)))
                        guard Int(index) < vocabCount else { return nil }
                        itemWords.append(index)
                    }
                } else {
                    for position in 0..<count {
                        let index = Int32(littleEndian: rows.loadUnaligned(fromByteOffset: position * 4, as: Int32.self))
                        guard index >= 0, Int(index) < vocabCount else { return nil }
                        itemWords.append(index)
                    }
                }
                itemOffsets.append(Int32(itemWords.count))
            }
            return SemanticCorpus(id: id, version: version, dimension: dim,
                                  vocabWords: words, vocabVectors: vectors,
                                  itemWords: itemWords, itemOffsets: itemOffsets, itemKeys: keys)
        }
    }

    /// This corpus in the bundled form (the DEBUG export, `SemanticPackExport`).
    func writeBundledPack(to url: URL, fingerprint: String, embeddingRevision: Int) throws {
        guard !vocabWords.isEmpty, vocabVectors.count == vocabWords.count * dimension else {
            throw CocoaError(.fileWriteUnknown)
        }
        var data = Data()
        func appendU32(_ value: UInt32) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        let fingerprintBlob = Data(fingerprint.utf8)
        let wordsBlob = Data(vocabWords.joined(separator: "\n").utf8)
        let keysBlob = itemKeys.map { Data($0.joined(separator: "\n").utf8) }
        let wide = vocabWords.count > 65_535
        appendU32(Self.bundledMagic)
        appendU32(UInt32(dimension))
        appendU32(UInt32(embeddingRevision))
        appendU32(UInt32(fingerprintBlob.count))
        data.append(fingerprintBlob)
        appendU32(UInt32(vocabWords.count))
        appendU32(UInt32(itemCount))
        appendU32(UInt32(wordsBlob.count))
        data.append(wordsBlob)
        appendU32(UInt32(keysBlob?.count ?? 0))
        if let keysBlob { data.append(keysBlob) }
        appendU32(wide ? 4 : 2)

        // One byte per component: the row over (its largest component / 127), rounded. The scale that
        // goes with it is (row length / byte-row length), so the reader's bytes x scale is as long as
        // the row was. A row of zeros (no such word ships, but the format allows it) keeps scale 0.
        var quantized = [Int8](repeating: 0, count: vocabVectors.count)
        var scales = [Float](repeating: 0, count: vocabWords.count)
        vocabVectors.withUnsafeBufferPointer { source in
            guard let base = source.baseAddress else { return }
            for word in 0..<vocabWords.count {
                let row = base + word * dimension
                var largest: Float = 0
                vDSP_maxmgv(row, 1, &largest, vDSP_Length(dimension))
                guard largest > 0, largest.isFinite else { continue }
                let step = largest / 127
                var rowSquares: Float = 0, byteSquares: Float = 0
                for component in 0..<dimension {
                    let value = row[component]
                    let byte = max(-127, min(127, (value / step).rounded()))
                    quantized[word * dimension + component] = Int8(byte)
                    rowSquares += value * value
                    byteSquares += byte * byte
                }
                scales[word] = byteSquares > 0 ? (rowSquares / byteSquares).squareRoot() : 0
            }
        }
        for scale in scales { appendU32(scale.bitPattern) }
        quantized.withUnsafeBufferPointer { data.append(Data(buffer: $0)) }

        for index in 0..<itemCount {
            let start = Int(itemOffsets[index]), end = Int(itemOffsets[index + 1])
            appendU32(UInt32(end - start))
            for position in start..<end {
                if wide {
                    appendU32(UInt32(itemWords[position]))
                } else {
                    withUnsafeBytes(of: UInt16(itemWords[position]).littleEndian) { data.append(contentsOf: $0) }
                }
            }
        }
        try data.write(to: url, options: .atomic)
    }
}

#if DEBUG
/// "-exportSemanticPacks": the shipped vector packs come out of the app itself, so the tokenizer,
/// the texts and the embedding are exactly the runtime's. Run it in the iPhone simulator (the
/// simulator's vectors matched iOS 18.6's and iOS 26's byte for byte; NLEmbedding's English word
/// model is revision 1 on all three), wait for "SEMANTIC EXPORT done" in the log, then copy the
/// container's Documents/semantic-packs/*.svec over Resources/Data/Semantic/ and run
/// `Scripts/compress_shipped.py --all`. Re-run after quran.qpk or any .hpk changes; "-auditSemanticPacks"
/// (`audit`) says whether the shipped packs still match. The export always embeds the texts afresh
/// (about 15 seconds in the simulator): it removes the Caches builds and skips the shipped pack.
enum SemanticPackExport {
    static let ids = [QuranSemanticCorpus.id, HadithSemanticCorpus.id]

    @MainActor
    private static func expectedFingerprints() -> [String: String] {
        [
            QuranSemanticCorpus.id: QuranSemanticCorpus.fingerprint(
                texts: QuranSemanticCorpus.texts(quranData: QuranData.shared)),
            HadithSemanticCorpus.id: HadithSemanticCorpus.fingerprint,
        ]
    }

    @MainActor
    static func run() async {
        let engine = SemanticSearchEngine.shared
        let quranData = QuranData.shared
        let store = HadithStore.shared
        // From the texts as they are now, every time (see `buildFromTextsOnly` for what happened otherwise).
        guard engine.buildFromTextsOnly(ids) else {
            NSLog("SEMANTIC EXPORT refused: a corpus was loaded before the export began. Launch with -exportSemanticPacks and no search argument.")
            return
        }
        let deadline = Date().addingTimeInterval(30 * 60)
        var lastKick = Date.distantPast
        while !ids.allSatisfy({ engine.isReady($0) }), Date() < deadline {
            // Both no-op while building or loading; the hadith gather is the slow start.
            if Date().timeIntervalSince(lastKick) > 5 {
                lastKick = Date()
                if !engine.isReady(QuranSemanticCorpus.id) {
                    QuranSemanticCorpus.prepare(quranData: quranData, engine: engine)
                }
                if !engine.isReady(HadithSemanticCorpus.id) {
                    await HadithSemanticCorpus.prepare(engine: engine, store: store)
                }
            }
            try? await Task.sleep(nanoseconds: 500_000_000)
        }
        guard let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let directory = documents.appendingPathComponent("semantic-packs", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let revision = SemanticSearchEngine.embeddingRevision
        let fingerprints = expectedFingerprints()

        for id in ids {
            guard let corpus = engine.corpus(id), let fingerprint = fingerprints[id] else {
                NSLog("SEMANTIC EXPORT %@ not ready, skipped", id)
                continue
            }
            let url = directory.appendingPathComponent("\(id).svec")
            do {
                try corpus.writeBundledPack(to: url, fingerprint: fingerprint, embeddingRevision: revision)
            } catch {
                NSLog("SEMANTIC EXPORT %@ FAILED: %@", id, "\(error)")
                continue
            }
            let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? UInt64) ?? 0
            // Round trip through the reader: what ships is what loads, and how far one byte per
            // component turned each word (the worst word's cosine with its Float32 vector).
            guard let loaded = SemanticCorpus.loadBundled(url: url, id: id, version: corpus.version,
                                                          expectedFingerprint: fingerprint) else {
                NSLog("SEMANTIC EXPORT %@ wrote %llu bytes but the pack DOES NOT LOAD BACK", id, size)
                continue
            }
            var worstCosine: Float = 1, worstLength: Float = 0
            if loaded.vocabVectors.count == corpus.vocabVectors.count {
                let dimension = corpus.dimension
                for word in 0..<corpus.vocabWords.count {
                    var dot: Float = 0, original: Float = 0, shipped: Float = 0
                    for component in (word * dimension)..<((word + 1) * dimension) {
                        let a = corpus.vocabVectors[component], b = loaded.vocabVectors[component]
                        dot += a * b
                        original += a * a
                        shipped += b * b
                    }
                    guard original > 0, shipped > 0 else { continue }
                    worstCosine = min(worstCosine, dot / (original * shipped).squareRoot())
                    worstLength = max(worstLength, abs(shipped.squareRoot() - original.squareRoot()))
                }
            } else {
                worstCosine = -1
            }
            let sameRows = loaded.itemWords == corpus.itemWords && loaded.itemOffsets == corpus.itemOffsets
                && loaded.vocabWords == corpus.vocabWords && loaded.itemKeys == corpus.itemKeys
            NSLog("SEMANTIC EXPORT %@ -> %@ (%llu bytes; %ld words, %ld items, dim %ld, revision %ld; rows %@; worst word cosine %.6f, worst length change %.2e; %@)",
                  id, url.path, size, corpus.vocabWords.count, corpus.itemCount, corpus.dimension, revision,
                  sameRows ? "identical" : "DIFFER", worstCosine, worstLength, fingerprint)
        }
        NSLog("SEMANTIC EXPORT done")
    }

    /// "-auditSemanticPacks": VALID or STALE for each shipped pack against this build's sources.
    @MainActor
    static func audit() {
        let revision = SemanticSearchEngine.embeddingRevision
        let fingerprints = expectedFingerprints()
        for id in ids {
            let expected = fingerprints[id] ?? ""
            guard let url = SemanticCorpus.bundledURL(id: id) else {
                NSLog("SEMANTIC PACK %@: NOT BUNDLED (expected %@, revision %ld)", id, expected, revision)
                continue
            }
            guard let header = SemanticCorpus.bundledHeader(at: url) else {
                NSLog("SEMANTIC PACK %@: UNREADABLE at %@", id, url.path)
                continue
            }
            let valid = header.embeddingRevision == revision && header.fingerprint == expected
            NSLog("SEMANTIC PACK %@: %@ (pack revision %ld, device %ld; %ld words, %ld items, dim %ld; pack %@; expected %@)",
                  id, valid ? "VALID" : "STALE", header.embeddingRevision, revision,
                  header.vocabCount, header.itemCount, header.dimension, header.fingerprint, expected)
        }
    }
}
#endif

// MARK: - Shared UI: the build-progress row
// (AI results appear automatically alongside keyword results - there is deliberately no mode toggle.)

/// The one-time build state row: progress while vectors build, a plain note when unsupported/failed.
/// It observes `SemanticBuildProgress` ITSELF, so a build's ticks re-render this row alone and not
/// the search screen hosting it.
struct AISearchStatusRow: View {
    @ObservedObject private var build = SemanticBuildProgress.shared

    let corpusID: String
    let failed: Bool

    private var progress: Double { build.progress[corpusID] ?? 0 }

    var body: some View {
        HStack(spacing: 10) {
            if failed {
                Image(systemName: "exclamationmark.triangle")
                    .foregroundStyle(.secondary)
                Text("AI search couldn't prepare on this device, so keyword results are shown.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ProgressView(value: progress)
                    .frame(maxWidth: 120)
                Text("Preparing AI search… \(Int(progress * 100))%")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.vertical, 6)
    }
}

#endif
